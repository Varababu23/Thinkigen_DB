/*
 * ==============================================================================
 * MongoDB Migration Script: 042_add_syllabus_document_metadata.js
 * Target Collection       : class_subject_syllabus
 *
 * Purpose:
 *   1. Backfill existing class_subject_syllabus documents with upload_status,
 *      file, and storage fields before enabling strict schema validation.
 *   2. Upgrade class_subject_syllabus $jsonSchema validator via collMod to enforce:
 *        - upload_status enum: ["uploaded", "pending"]
 *        - file object: original_name, extension, mime_type, size_bytes, checksum_sha256
 *        - storage object: provider, bucket, object_key
 *        - cross-field invariant:
 *            * "uploaded" => non-null file & storage objects required
 *            * "pending"  => file & storage must be null (or omitted)
 *   3. Create index ix_syllabus_upload_status for fast upload triage queries.
 *   4. Verify valid/invalid transitions and print an audit report.
 *
 * Usage:
 *   mongosh "mongodb://<connection_string>/<db_name>" 042_add_syllabus_document_metadata.js
 * ==============================================================================
 */

(function () {
    "use strict";

    var colName = "class_subject_syllabus";
    print("\n==============================================================================");
    print("MIGRATION 042: Add upload_status, file, and storage to " + colName);
    print("Database: " + db.getName());
    print("==============================================================================\n");

    if (!db.getCollectionNames().includes(colName)) {
        print("Notice: " + colName + " does not exist yet. Run 004_class_subject_syllabus.js directly.");
        return;
    }

    var col = db.getCollection(colName);

    var scopeIdSchema = {
        bsonType: ["string", "int", "long"],
        minLength: 1,
        maxLength: 128,
        minimum: 1
    };
    var actorSchema = {
        bsonType: ["string", "int", "long", "null"],
        maxLength: 128,
        minimum: 1
    };

    var validator = {
        $jsonSchema: {
            bsonType: "object",
            required: [
                "school_id",
                "branch_id",
                "academic_year_id",
                "class_id",
                "subject_id",
                "syllabus_version",
                "upload_status",
                "chapters",
                "is_active",
                "created_at",
                "updated_at"
            ],
            additionalProperties: false,
            properties: {
                _id: { bsonType: "objectId" },
                school_id: scopeIdSchema,
                branch_id: scopeIdSchema,
                academic_year_id: scopeIdSchema,
                class_id: scopeIdSchema,
                subject_id: scopeIdSchema,
                syllabus_version: { bsonType: ["int", "long"], minimum: 1 },
                upload_status: {
                    bsonType: "string",
                    enum: ["uploaded", "pending"]
                },
                file: {
                    bsonType: ["object", "null"],
                    required: [
                        "original_name",
                        "extension",
                        "mime_type",
                        "size_bytes",
                        "checksum_sha256"
                    ],
                    additionalProperties: false,
                    properties: {
                        original_name: {
                            bsonType: "string",
                            minLength: 1,
                            maxLength: 255
                        },
                        extension: {
                            bsonType: "string",
                            pattern: "^\\.?[a-z0-9]{1,16}$"
                        },
                        mime_type: {
                            bsonType: "string",
                            pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                            minLength: 3,
                            maxLength: 200
                        },
                        size_bytes: {
                            bsonType: ["int", "long"],
                            minimum: 1
                        },
                        checksum_sha256: {
                            bsonType: "string",
                            pattern: "^[a-f0-9]{64}$"
                        }
                    }
                },
                storage: {
                    bsonType: ["object", "null"],
                    required: ["provider", "bucket", "object_key"],
                    additionalProperties: false,
                    properties: {
                        provider: {
                            bsonType: "string",
                            enum: ["AWS_S3"]
                        },
                        bucket: {
                            bsonType: "string",
                            minLength: 3,
                            maxLength: 63
                        },
                        object_key: {
                            bsonType: "string",
                            minLength: 1,
                            maxLength: 1024
                        }
                    }
                },
                chapters: {
                    bsonType: "array",
                    minItems: 0,
                    items: {
                        bsonType: "object",
                        required: ["chapter_id", "title", "display_order", "is_locked", "topics"],
                        additionalProperties: false,
                        properties: {
                            chapter_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                            title: { bsonType: "string", minLength: 1, maxLength: 200 },
                            display_order: { bsonType: ["int", "long"], minimum: 1 },
                            is_locked: { bsonType: "bool" },
                            topics: {
                                bsonType: "array",
                                minItems: 0,
                                items: {
                                    bsonType: "object",
                                    required: ["topic_id", "number", "title", "display_order"],
                                    additionalProperties: false,
                                    properties: {
                                        topic_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                                        number: { bsonType: "string", minLength: 1, maxLength: 20 },
                                        title: { bsonType: "string", minLength: 1, maxLength: 200 },
                                        description: { bsonType: ["string", "null"], maxLength: 4000 },
                                        learning_objective: { bsonType: ["string", "null"], maxLength: 2000 },
                                        display_order: { bsonType: ["int", "long"], minimum: 1 }
                                    }
                                }
                            }
                        }
                    }
                },
                is_active: { bsonType: "bool" },
                created_at: { bsonType: "date" },
                updated_at: { bsonType: "date" },
                created_by: actorSchema,
                updated_by: actorSchema
            },
            anyOf: [
                {
                    properties: {
                        upload_status: { enum: ["uploaded"] },
                        file: { bsonType: "object" },
                        storage: { bsonType: "object" }
                    },
                    required: ["file", "storage"]
                },
                {
                    properties: {
                        upload_status: { enum: ["pending"] },
                        file: { bsonType: "null" },
                        storage: { bsonType: "null" }
                    }
                }
            ]
        }
    };

    // 1. Apply new validator in MODERATE mode first so existing documents missing new fields can be backfilled cleanly
    var moderateCollModResult = db.runCommand({
        collMod: colName,
        validator: validator,
        validationLevel: "moderate",
        validationAction: "error"
    });
    if (!moderateCollModResult.ok) {
        throw new Error("Moderate collMod failed on " + colName + ": " + tojson(moderateCollModResult));
    }
    print("Stage 1: Applied updated validator with validationLevel='moderate'.");

    // 2. Backfill existing documents now that upload_status, file, and storage are allowed
    var backfillRes = col.updateMany(
        {
            $or: [
                { upload_status: { $exists: false } },
                { upload_status: null }
            ]
        },
        [
            {
                $set: {
                    upload_status: {
                        $cond: [
                            {
                                $and: [
                                    { $eq: [{ $type: "$file" }, "object"] },
                                    { $eq: [{ $type: "$storage" }, "object"] }
                                ]
                            },
                            "uploaded",
                            "pending"
                        ]
                    },
                    file: {
                        $cond: [
                            {
                                $and: [
                                    { $eq: [{ $type: "$file" }, "object"] },
                                    { $eq: [{ $type: "$storage" }, "object"] }
                                ]
                            },
                            "$file",
                            null
                        ]
                    },
                    storage: {
                        $cond: [
                            {
                                $and: [
                                    { $eq: [{ $type: "$file" }, "object"] },
                                    { $eq: [{ $type: "$storage" }, "object"] }
                                ]
                            },
                            "$storage",
                            null
                        ]
                    }
                }
            }
        ]
    );
    print("Stage 2: Backfilled existing documents -> matched: " + backfillRes.matchedCount + ", modified: " + backfillRes.modifiedCount);

    // 3. Re-enable STRICT validation after all documents are backfilled
    var strictCollModResult = db.runCommand({
        collMod: colName,
        validator: validator,
        validationLevel: "strict",
        validationAction: "error"
    });
    if (!strictCollModResult.ok) {
        throw new Error("Strict collMod failed on " + colName + ": " + tojson(strictCollModResult));
    }
    print("Stage 3: Applied strict $jsonSchema validator via collMod.");

    if (!col.getIndexes().some(function (idx) { return idx.name === "ix_syllabus_upload_status"; })) {
        col.createIndex(
            {
                school_id: 1,
                branch_id: 1,
                academic_year_id: 1,
                upload_status: 1,
                is_active: 1
            },
            { name: "ix_syllabus_upload_status" }
        );
        print("Created index ix_syllabus_upload_status.");
    } else {
        print("Index ix_syllabus_upload_status already exists.");
    }

    // Verification via $jsonSchema query assertions
    var invalidUploadedCount = col.countDocuments({
        upload_status: "uploaded",
        $or: [
            { file: null },
            { storage: null },
            { file: { $exists: false } },
            { storage: { $exists: false } }
        ]
    });
    if (invalidUploadedCount > 0) {
        throw new Error("Verification FAILED: " + invalidUploadedCount + " uploaded docs missing file/storage.");
    }

    var invalidPendingCount = col.countDocuments({
        upload_status: "pending",
        $or: [
            { file: { $ne: null } },
            { storage: { $ne: null } }
        ]
    });
    if (invalidPendingCount > 0) {
        throw new Error("Verification FAILED: " + invalidPendingCount + " pending docs have non-null file/storage.");
    }

    var statusCounts = col.aggregate([
        { $group: { _id: "$upload_status", count: { $sum: 1 } } },
        { $sort: { _id: 1 } }
    ]).toArray();

    print("\nVERIFICATION PASSED. Current syllabus upload_status breakdown:");
    printjson(statusCounts);
})();
