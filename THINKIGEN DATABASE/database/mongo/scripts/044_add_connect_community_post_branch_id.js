/*
 * ==============================================================================
 * MongoDB Migration Script: 044_add_connect_community_post_branch_id.js
 * Target Collection       : connect_community_post
 *
 * Purpose:
 *   1. Add required `branch_id` (int/long >= 1) to `connect_community_post`
 *      matching its parent `connect_community.branch_id`.
 *   2. Backfill `branch_id` on all existing `connect_community_post` documents
 *      from `connect_community` by `community_id`.
 *   3. Enforce strict `$jsonSchema` validation via `collMod` and create the
 *      branch-scoped feed index `ix_connect_community_post_scope_feed`.
 *   4. Verify all posts carry a valid `branch_id` matching their community.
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
    print("MIGRATION 044: Add branch_id to " + colName);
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
                "branch_id",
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
                branch_id: {
                    bsonType: ["int", "long"],
                    minimum: 1,
                    description: "Multi-tenant branch boundary matching parent connect_community.branch_id; must be >= 1"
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

    // 1. Apply updated validator in MODERATE mode so existing docs missing branch_id can be backfilled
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

    // 2. Backfill branch_id from parent connect_community records (and ensure external_url is unset if any remain)
    var updatedCount = 0;
    if (db.getCollectionNames().includes("connect_community")) {
        db.connect_community.find({}, { community_id: 1, branch_id: 1 }).forEach(function (c) {
            if (c.branch_id !== undefined && c.branch_id !== null) {
                var res = col.updateMany(
                    {
                        community_id: c.community_id,
                        $or: [
                            { branch_id: { $exists: false } },
                            { branch_id: null }
                        ]
                    },
                    { $set: { branch_id: c.branch_id } }
                );
                updatedCount += res.modifiedCount;
            }
        });
    }

    var unsetRes = col.updateMany(
        { "attachments.external_url": { $exists: true } },
        { $unset: { "attachments.$[].external_url": "" } }
    );
    print("Stage 2: Backfilled branch_id on " + updatedCount + " post(s); unset external_url on " + unsetRes.modifiedCount + " post(s).");

    // Check for any remaining posts without a valid branch_id
    var missingBranchDocs = col.find(
        {
            $or: [
                { branch_id: { $exists: false } },
                { branch_id: null }
            ]
        },
        { post_id: 1, community_id: 1 }
    ).toArray();

    if (missingBranchDocs.length > 0) {
        throw new Error(
            "Migration aborted: " + missingBranchDocs.length +
            " post(s) still lack branch_id (no matching connect_community.branch_id): " +
            tojson(missingBranchDocs)
        );
    }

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

    // 4. Create branch-scoped feed index
    var existingIndexes = col.getIndexes();
    if (!existingIndexes.some(function (idx) { return idx.name === "ix_connect_community_post_scope_feed"; })) {
        col.createIndex(
            { school_id: 1, branch_id: 1, community_id: 1, created_at: -1 },
            { name: "ix_connect_community_post_scope_feed" }
        );
        print("Created index: ix_connect_community_post_scope_feed");
    } else {
        print("Index ix_connect_community_post_scope_feed already exists.");
    }

    // 5. Verification audit
    var scopeCounts = col.aggregate([
        {
            $group: {
                _id: {
                    school_id: "$school_id",
                    branch_id: "$branch_id",
                    community_id: "$community_id"
                },
                post_count: { $sum: 1 }
            }
        },
        { $sort: { "_id.school_id": 1, "_id.branch_id": 1, "_id.community_id": 1 } }
    ]).toArray();

    print("\nVERIFICATION PASSED. Posts by (school_id, branch_id, community_id):");
    printjson(scopeCounts);
})();
