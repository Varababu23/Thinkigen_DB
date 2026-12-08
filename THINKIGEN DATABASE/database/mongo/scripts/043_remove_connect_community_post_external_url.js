/*
 * ==============================================================================
 * MongoDB Migration Script: 043_remove_connect_community_post_external_url.js
 * Target Collection       : connect_community_post
 *
 * Purpose:
 *   1. Remove the `external_url` field from all embedded `attachments[]` items in
 *      `connect_community_post`.
 *   2. Update the `$jsonSchema` validator via `collMod` to drop `external_url`
 *      and the legacy `oneOf`, requiring non-empty `object_key` for every
 *      attachment item.
 *   3. Verify zero remaining `attachments.external_url` fields and confirm all
 *      attachments carry a valid `object_key`.
 *
 * Usage (mongosh / MongoDB Compass _MONGOSH):
 *   use Thinkigen;
 *   // Paste and run this script
 * ==============================================================================
 */

(function () {
    "use strict";

    var colName = "connect_community_post";
    print("\n==============================================================================");
    print("MIGRATION 043: Remove external_url from " + colName + ".attachments");
    print("Database: " + db.getName());
    print("==============================================================================\n");

    if (!db.getCollectionNames().includes(colName)) {
        print("Notice: " + colName + " does not exist yet. Run 013_connect_community_post.js directly.");
        return;
    }

    var col = db.getCollection(colName);

    var postValidator = {
        $jsonSchema: {
            bsonType: "object",
            required: [
                "post_id",
                "community_id",
                "school_id",
                "author_user_id",
                "content",
                "like_count",
                "is_active",
                "created_at",
                "updated_at"
            ],
            additionalProperties: false,
            properties: {
                _id: {
                    bsonType: "objectId"
                },
                post_id: {
                    bsonType: ["int", "long"],
                    minimum: 1,
                    description: "Unique post identifier; must be an integer >= 1"
                },
                community_id: {
                    bsonType: ["int", "long"],
                    minimum: 1,
                    description: "Reference to connect_community.community_id; must be >= 1"
                },
                school_id: {
                    bsonType: ["int", "long"],
                    minimum: 1,
                    description: "Multi-tenant institutional boundary; must be >= 1"
                },
                author_user_id: {
                    bsonType: ["int", "long"],
                    minimum: 1,
                    description: "Reference to security_schema.users(user_id); must be >= 1"
                },
                content: {
                    bsonType: "string",
                    minLength: 1,
                    maxLength: 10000,
                    pattern: "\\S",
                    description: "Post body text; must contain non-whitespace characters (1-10,000 chars)"
                },
                attachments: {
                    bsonType: ["array", "null"],
                    description: "Unified post attachments list; each must reference object storage via object_key",
                    items: {
                        bsonType: "object",
                        required: ["attachment_id", "attachment_type", "file_name", "object_key"],
                        additionalProperties: false,
                        properties: {
                            attachment_id: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 80,
                                description: "Client or system-generated unique attachment token"
                            },
                            attachment_type: {
                                bsonType: "string",
                                enum: ["image", "document", "video"],
                                description: "Media classification enum"
                            },
                            file_name: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 255,
                                description: "Original filename with extension"
                            },
                            file_size_label: {
                                bsonType: ["string", "null"],
                                maxLength: 50,
                                description: "Human-readable file size (e.g. '2.4 MB')"
                            },
                            object_key: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 2048,
                                description: "S3/MinIO/GCS object storage bucket path"
                            },
                            alt: {
                                bsonType: ["string", "null"],
                                maxLength: 300,
                                description: "Accessibility / screen-reader text description"
                            }
                        }
                    }
                },
                like_count: {
                    bsonType: "int",
                    minimum: 0,
                    description: "Denormalized like counter; authoritative count in connect_community_post_like"
                },
                is_active: {
                    bsonType: "bool",
                    description: "Soft deletion indicator"
                },
                created_at: {
                    bsonType: "date",
                    description: "BSON UTC date when post was published"
                },
                updated_at: {
                    bsonType: ["date", "null"],
                    description: "BSON UTC date when post was edited; null on initial creation"
                }
            }
        }
    };

    // Check if any existing attachments lack a valid object_key before removing external_url
    var docsMissingKey = col.find(
        {
            attachments: {
                $elemMatch: {
                    $or: [
                        { object_key: null },
                        { object_key: "" },
                        { object_key: { $exists: false } }
                    ]
                }
            }
        },
        { post_id: 1 }
    ).toArray();

    if (docsMissingKey.length > 0) {
        var ids = docsMissingKey.map(function (d) { return d.post_id; });
        throw new Error(
            "Migration aborted: " + docsMissingKey.length +
            " post(s) have attachments without a valid object_key (post_id: " + ids.join(", ") + ")."
        );
    }

    // 1. Apply updated validator in MODERATE mode first so existing documents with external_url can be unset cleanly
    var modRes = db.runCommand({
        collMod: colName,
        validator: postValidator,
        validationLevel: "moderate",
        validationAction: "error"
    });
    if (!modRes.ok) {
        throw new Error("Moderate collMod failed on " + colName + ": " + tojson(modRes));
    }
    print("Stage 1: Applied updated validator with validationLevel='moderate'.");

    // 2. Unset external_url from all attachments array elements
    var unsetRes = col.updateMany(
        { "attachments.external_url": { $exists: true } },
        { $unset: { "attachments.$[].external_url": "" } }
    );
    print("Stage 2: Removed attachments.external_url -> matched: " + unsetRes.matchedCount + ", modified: " + unsetRes.modifiedCount);

    // 3. Re-enable STRICT validation
    var strictRes = db.runCommand({
        collMod: colName,
        validator: postValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
    if (!strictRes.ok) {
        throw new Error("Strict collMod failed on " + colName + ": " + tojson(strictRes));
    }
    print("Stage 3: Applied strict $jsonSchema validator via collMod.");

    // 4. Verification assertions
    var remainingExternalUrlCount = col.countDocuments({
        "attachments.external_url": { $exists: true }
    });
    if (remainingExternalUrlCount > 0) {
        throw new Error("Verification FAILED: " + remainingExternalUrlCount + " document(s) still contain attachments.external_url.");
    }

    var totalPosts = col.countDocuments({});
    var postsWithAttachments = col.countDocuments({ "attachments.0": { $exists: true } });

    print("\nVERIFICATION PASSED.");
    print("Total posts: " + totalPosts + " | Posts with attachments: " + postsWithAttachments + " | Remaining external_url docs: 0\n");
})();
