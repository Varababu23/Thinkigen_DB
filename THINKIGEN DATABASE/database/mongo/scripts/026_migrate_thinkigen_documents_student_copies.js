/*
    Migration Script: 026_migrate_thinkigen_documents_student_copies.js
    Module:           Thinkigen Documents (MongoDB - Student Documents Only)
    Purpose:
      1. Safely migrate existing STUDENT documents (owner.entity_type === "STUDENT") from
         top-level file/storage into copies.softcopy + copies.hardcopy without touching any
         non-student documents (TEACHER, ANNOUNCEMENT, ASSIGNMENT, HOMEWORK, LEAVE, GRIEVANCE,
         COMMUNICATION, COMMUNITY_POST, TEACHER_LEAVE_APPLICATION, TEACHER_GRIEVANCE).
      2. Preserve document_id, document_no, tenant, academic_scope, owner, classification,
         details, previous_versions, preview, security, lifecycle, uploaded_by,
         uploaded_by_name, updated_by, processing, storage_cleanup, created_at, updated_at.
      3. Rebuild uq_thinkigen_documents_s3_object as a partial unique index so STUDENT records
         without top-level storage never collide, and add partial indexes for copies.softcopy.
      4. Enforce the updated conditional JSON Schema validator via collMod (strict/error).

    BACKUP REQUIREMENT BEFORE RUNNING IN PRODUCTION:
      Run mongodump or export STUDENT documents via MongoDB Compass before executing:
      mongodump --uri="<URI>" --db=<DB> --collection=thinkigen_documents --out=./backup_pre_026
*/

var COLLECTION_NAME = "thinkigen_documents";
var coll = db.getCollection(COLLECTION_NAME);

var finalValidator = {
    $and: [
        {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "document_id",
                    "tenant",
                    "owner",
                    "classification",
                    "security",
                    "lifecycle",
                    "uploaded_by",
                    "created_at",
                    "updated_at"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    document_id: {
                        bsonType: "string",
                        pattern: "^DOC-[A-Z0-9]+(?:-[A-Z0-9]+)*$",
                        minLength: 7,
                        maxLength: 128
                    },
                    document_no: {
                        bsonType: ["string", "null"],
                        maxLength: 128
                    },
                    tenant: {
                        bsonType: "object",
                        required: ["school_id"],
                        additionalProperties: false,
                        properties: {
                            school_id: { bsonType: ["int", "long"], minimum: 1 },
                            branch_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                            academic_year_id: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    academic_scope: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                additionalProperties: false,
                                properties: {
                                    class_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                                    section_id: { bsonType: ["int", "long", "null"], minimum: 1 }
                                }
                            }
                        ]
                    },
                    owner: {
                        bsonType: "object",
                        required: ["entity_type", "entity_id"],
                        additionalProperties: false,
                        properties: {
                            entity_type: {
                                bsonType: "string",
                                enum: [
                                    "STUDENT",
                                    "TEACHER",
                                    "ANNOUNCEMENT",
                                    "ASSIGNMENT",
                                    "HOMEWORK",
                                    "LEAVE",
                                    "GRIEVANCE",
                                    "COMMUNICATION",
                                    "COMMUNITY_POST",
                                    "TEACHER_LEAVE_APPLICATION",
                                    "TEACHER_GRIEVANCE"
                                ]
                            },
                            entity_id: {
                                oneOf: [
                                    { bsonType: ["int", "long"], minimum: 1 },
                                    {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128,
                                        pattern: "^[A-Za-z0-9_-]+$"
                                    }
                                ]
                            }
                        }
                    },
                    classification: {
                        bsonType: "object",
                        required: ["category", "attachment_type"],
                        additionalProperties: false,
                        properties: {
                            category: {
                                bsonType: "string",
                                enum: [
                                    "STUDENT_DOCUMENT",
                                    "TEACHER_DOCUMENT",
                                    "ANNOUNCEMENT",
                                    "ASSIGNMENT",
                                    "HOMEWORK",
                                    "STUDENT_LEAVE",
                                    "GRIEVANCE",
                                    "COMMUNICATION",
                                    "COMMUNITY",
                                    "TEACHER_LEAVE",
                                    "TEACHER_GRIEVANCE"
                                ]
                            },
                            sub_category: { bsonType: ["string", "null"], maxLength: 100 },
                            attachment_type: {
                                bsonType: "string",
                                enum: [
                                    "ATTACHMENT",
                                    "EVIDENCE",
                                    "SUPPORTING_DOCUMENT",
                                    "CERTIFICATE",
                                    "PROFILE_IMAGE",
                                    "REFERENCE",
                                    "RESOURCE",
                                    "MEDIA"
                                ]
                            }
                        }
                    },
                    details: {
                        oneOf: [
                            { bsonType: "null" },
                            { bsonType: "string", maxLength: 5000 },
                            {
                                bsonType: "object",
                                additionalProperties: true
                            }
                        ]
                    },
                    communication: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["conversation_id", "message_id", "sender_user_id"],
                                additionalProperties: false,
                                properties: {
                                    conversation_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                                    message_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                                    sender_user_id: { bsonType: ["int", "long"], minimum: 1 }
                                }
                            }
                        ]
                    },
                    community: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["community_id"],
                                additionalProperties: false,
                                properties: {
                                    community_id: { bsonType: ["int", "long"], minimum: 1 }
                                }
                            }
                        ]
                    },
                    file: {
                        bsonType: "object",
                        required: ["original_name", "extension", "mime_type", "size_bytes", "checksum_sha256"],
                        additionalProperties: false,
                        properties: {
                            original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                            extension: { bsonType: "string", pattern: "^\\.?[a-zA-Z0-9]{1,15}$" },
                            mime_type: {
                                bsonType: "string",
                                pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                minLength: 3,
                                maxLength: 200
                            },
                            size_bytes: { bsonType: ["int", "long"], minimum: 1 },
                            checksum_sha256: { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                        }
                    },
                    storage: {
                        bsonType: "object",
                        required: ["provider", "bucket", "object_key"],
                        additionalProperties: false,
                        properties: {
                            provider: { bsonType: "string", enum: ["AWS_S3"] },
                            bucket: { bsonType: "string", minLength: 1, maxLength: 255 },
                            object_key: { bsonType: "string", minLength: 1, maxLength: 2048 },
                            version_id: { bsonType: ["string", "null"], minLength: 1, maxLength: 512 }
                        }
                    },
                    copies: {
                        bsonType: "object",
                        required: ["softcopy", "hardcopy"],
                        additionalProperties: false,
                        properties: {
                            softcopy: {
                                oneOf: [
                                    { bsonType: "null" },
                                    {
                                        bsonType: "object",
                                        required: ["status", "file", "storage"],
                                        additionalProperties: false,
                                        properties: {
                                            status: {
                                                bsonType: "string",
                                                enum: ["AVAILABLE", "MISSING", "PROCESSING", "FAILED"]
                                            },
                                            file: {
                                                bsonType: "object",
                                                required: ["original_name", "extension", "mime_type", "size_bytes", "checksum_sha256"],
                                                additionalProperties: false,
                                                properties: {
                                                    original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                                                    extension: { bsonType: "string", pattern: "^\\.?[a-zA-Z0-9]{1,15}$" },
                                                    mime_type: {
                                                        bsonType: "string",
                                                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                                        minLength: 3,
                                                        maxLength: 200
                                                    },
                                                    size_bytes: { bsonType: ["int", "long"], minimum: 1 },
                                                    checksum_sha256: { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                                }
                                            },
                                            storage: {
                                                bsonType: "object",
                                                required: ["provider", "bucket", "object_key"],
                                                additionalProperties: false,
                                                properties: {
                                                    provider: { bsonType: "string", enum: ["AWS_S3"] },
                                                    bucket: { bsonType: "string", minLength: 1, maxLength: 255 },
                                                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 },
                                                    version_id: { bsonType: ["string", "null"], minLength: 1, maxLength: 512 }
                                                }
                                            }
                                        }
                                    }
                                ]
                            },
                            hardcopy: {
                                bsonType: "object",
                                required: ["status"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["SUBMITTED", "NOT_SUBMITTED"]
                                    }
                                }
                            }
                        }
                    },
                    previous_versions: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "array",
                                items: {
                                    bsonType: "object",
                                    additionalProperties: true
                                }
                            }
                        ]
                    },
                    security: {
                        bsonType: "object",
                        required: ["visibility"],
                        additionalProperties: false,
                        properties: {
                            visibility: { bsonType: "string", enum: ["PRIVATE", "RESTRICTED", "PUBLIC"] }
                        }
                    },
                    lifecycle: {
                        bsonType: "object",
                        required: ["status"],
                        additionalProperties: false,
                        properties: {
                            status: {
                                bsonType: "string",
                                enum: ["UPLOADING", "ACTIVE", "FAILED", "DELETED", "QUARANTINED"]
                            },
                            deleted_at: { bsonType: ["date", "null"] },
                            deleted_by: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    uploaded_by: { bsonType: ["int", "long"], minimum: 1 },
                    uploaded_by_name: { bsonType: ["string", "null"], maxLength: 200 },
                    updated_by: { bsonType: ["int", "long", "null"], minimum: 1 },
                    preview: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["available", "object_key", "mime_type"],
                                additionalProperties: false,
                                properties: {
                                    available: { bsonType: "bool", enum: [true] },
                                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 },
                                    mime_type: {
                                        bsonType: "string",
                                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                        minLength: 3,
                                        maxLength: 200
                                    }
                                }
                            }
                        ]
                    },
                    processing: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["NOT_REQUIRED", "PENDING", "PROCESSING", "COMPLETED", "FAILED"]
                                    },
                                    processed_at: { bsonType: ["date", "null"] },
                                    processor_version: { bsonType: ["string", "null"], maxLength: 100 },
                                    error_code: { bsonType: ["string", "null"], maxLength: 100 }
                                }
                            }
                        ]
                    },
                    storage_cleanup: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status", "attempts"],
                                additionalProperties: false,
                                properties: {
                                    status: { bsonType: "string", enum: ["PENDING", "COMPLETED", "FAILED"] },
                                    attempts: { bsonType: ["int", "long"], minimum: 0 },
                                    last_attempt_at: { bsonType: ["date", "null"] },
                                    last_error: { bsonType: ["string", "null"], maxLength: 2000 }
                                }
                            }
                        ]
                    },
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" }
                }
            }
        },
        {
            $or: [
                { "owner.entity_type": "STUDENT", "classification.category": "STUDENT_DOCUMENT" },
                { "owner.entity_type": "TEACHER", "classification.category": "TEACHER_DOCUMENT" },
                { "owner.entity_type": "ANNOUNCEMENT", "classification.category": "ANNOUNCEMENT" },
                { "owner.entity_type": "ASSIGNMENT", "classification.category": "ASSIGNMENT" },
                { "owner.entity_type": "HOMEWORK", "classification.category": "HOMEWORK" },
                { "owner.entity_type": "LEAVE", "classification.category": "STUDENT_LEAVE" },
                { "owner.entity_type": "GRIEVANCE", "classification.category": "GRIEVANCE" },
                { "owner.entity_type": "COMMUNICATION", "classification.category": "COMMUNICATION" },
                { "owner.entity_type": "COMMUNITY_POST", "classification.category": "COMMUNITY" },
                {
                    "owner.entity_type": "TEACHER_LEAVE_APPLICATION",
                    "classification.category": "TEACHER_LEAVE",
                    "classification.attachment_type": "SUPPORTING_DOCUMENT"
                },
                {
                    "owner.entity_type": "TEACHER_GRIEVANCE",
                    "classification.category": "TEACHER_GRIEVANCE",
                    "classification.attachment_type": "EVIDENCE"
                }
            ]
        },
        {
            $or: [
                {
                    "owner.entity_type": { $ne: "STUDENT" },
                    "file": { $type: "object" },
                    "storage.provider": "AWS_S3",
                    "storage.bucket": { $type: "string" }
                },
                {
                    "owner.entity_type": "STUDENT",
                    "copies": { $type: "object" }
                }
            ]
        },
        {
            $or: [
                { "owner.entity_type": "STUDENT" },
                { "copies": { $exists: false } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                { "file": { $exists: false }, "storage": { $exists: false } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                { "copies.softcopy.status": "AVAILABLE" },
                { "copies.hardcopy.status": "SUBMITTED" }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                { "copies.softcopy": null },
                {
                    "copies.softcopy.storage.provider": "AWS_S3",
                    "copies.softcopy.storage.bucket": { $type: "string" }
                }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "COMMUNICATION" } },
                { "communication": { $type: "object" } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "COMMUNITY_POST" } },
                { "community": { $type: "object" } }
            ]
        },
        {
            $or: [
                {
                    "lifecycle.status": { $ne: "DELETED" },
                    "lifecycle.deleted_at": null,
                    "lifecycle.deleted_by": null
                },
                {
                    "lifecycle.status": "DELETED",
                    "lifecycle.deleted_at": { $type: "date" },
                    "lifecycle.deleted_by": { $type: ["int", "long"] }
                }
            ]
        }
    ]
};

print("========================================================================");
print("Migrating thinkigen_documents: STUDENT Softcopy & Hardcopy Support");
print("Target DB: " + db.getName());
print("========================================================================");

if (!db.getCollectionNames().includes(COLLECTION_NAME)) {
    print("Collection does not exist yet; creating with updated validator...");
    db.createCollection(COLLECTION_NAME, {
        validator: finalValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
} else {
    var totalStudents = coll.countDocuments({ "owner.entity_type": "STUDENT" });
    var totalNonStudents = coll.countDocuments({ "owner.entity_type": { $ne: "STUDENT" } });
    var legacyStudents = coll.find({
        "owner.entity_type": "STUDENT",
        $or: [
            { copies: { $exists: false } },
            { file: { $exists: true } },
            { storage: { $exists: true } }
        ]
    }).toArray();

    print("Preflight counts -> STUDENT: " + totalStudents + " (needs migration: " + legacyStudents.length + "), Non-STUDENT (untouched): " + totalNonStudents);

    // Step 1: Temporarily relax validation while migrating STUDENT documents cleanly
    var relaxRes = db.runCommand({
        collMod: COLLECTION_NAME,
        validationLevel: "off"
    });
    if (relaxRes.ok !== 1) {
        throw new Error("Failed to pause validation prior to STUDENT migration: " + JSON.stringify(relaxRes));
    }

    // Step 2: Reconcile indexes BEFORE data rewrite so unique partial filters are in place
    var requiredIndexes = [
        [
            { document_id: 1 },
            { unique: true, name: "uq_thinkigen_documents_document_id" }
        ],
        [
            {
                "storage.provider": 1,
                "storage.bucket": 1,
                "storage.object_key": 1
            },
            {
                unique: true,
                name: "uq_thinkigen_documents_s3_object",
                partialFilterExpression: { "storage.object_key": { $type: "string" } }
            }
        ],
        [
            {
                "copies.softcopy.storage.provider": 1,
                "copies.softcopy.storage.bucket": 1,
                "copies.softcopy.storage.object_key": 1
            },
            {
                unique: true,
                name: "uq_thinkigen_documents_student_softcopy_s3_object",
                partialFilterExpression: { "copies.softcopy.storage.object_key": { $type: "string" } }
            }
        ],
        [
            { "tenant.school_id": 1, "file.checksum_sha256": 1 },
            { name: "ix_thinkigen_documents_tenant_checksum" }
        ],
        [
            { "tenant.school_id": 1, "copies.softcopy.file.checksum_sha256": 1 },
            {
                name: "ix_thinkigen_documents_student_softcopy_checksum",
                partialFilterExpression: { "copies.softcopy.file.checksum_sha256": { $type: "string" } }
            }
        ]
    ];

    requiredIndexes.forEach(function (def) {
        var existing = coll.getIndexes().find(function (idx) { return idx.name === def[1].name; });
        if (existing) {
            var existingPartial = existing.partialFilterExpression ? JSON.stringify(existing.partialFilterExpression) : null;
            var targetPartial = def[1].partialFilterExpression ? JSON.stringify(def[1].partialFilterExpression) : null;
            if (JSON.stringify(existing.key) !== JSON.stringify(def[0]) ||
                (existing.unique === true) !== (def[1].unique === true) ||
                existingPartial !== targetPartial) {
                print("Recreating index: " + def[1].name);
                coll.dropIndex(def[1].name);
                coll.createIndex(def[0], def[1]);
            }
        } else {
            print("Creating index: " + def[1].name);
            coll.createIndex(def[0], def[1]);
        }
    });

    // Step 3: Migrate STUDENT records (preserve preview & all non-file/storage fields)
    var migratedCount = 0;
    var skippedErrors = [];

    legacyStudents.forEach(function (doc) {
        var hasValidSoftcopy = Boolean(
            doc.file &&
            typeof doc.file === "object" &&
            doc.storage &&
            typeof doc.storage === "object" &&
            doc.storage.provider === "AWS_S3" &&
            typeof doc.storage.bucket === "string" &&
            typeof doc.storage.object_key === "string"
        );

        var targetCopies = doc.copies && typeof doc.copies === "object"
            ? doc.copies
            : {
                softcopy: hasValidSoftcopy
                    ? {
                        status: "AVAILABLE",
                        file: doc.file,
                        storage: Object.assign(
                            {
                                provider: doc.storage.provider,
                                bucket: doc.storage.bucket,
                                object_key: doc.storage.object_key
                            },
                            doc.storage.version_id !== undefined ? { version_id: doc.storage.version_id } : {}
                        )
                    }
                    : null,
                hardcopy: { status: "NOT_SUBMITTED" }
            };

        if (!targetCopies.hardcopy || !targetCopies.hardcopy.status) {
            targetCopies.hardcopy = { status: "NOT_SUBMITTED" };
        }

        var isValidStudentState =
            (targetCopies.softcopy && targetCopies.softcopy.status === "AVAILABLE") ||
            (targetCopies.hardcopy && targetCopies.hardcopy.status === "SUBMITTED");

        if (!isValidStudentState) {
            skippedErrors.push(doc.document_id + " (missing valid file/storage and hardcopy is NOT_SUBMITTED)");
            return;
        }

        coll.updateOne(
            { _id: doc._id, "owner.entity_type": "STUDENT" },
            {
                $set: {
                    copies: targetCopies,
                    updated_at: new Date()
                },
                $unset: {
                    file: "",
                    storage: ""
                }
            }
        );
        migratedCount++;
    });

    print("Migrated STUDENT records: " + migratedCount);
    if (skippedErrors.length > 0) {
        throw new Error("Aborted before enforcing strict validation due to unmigratable STUDENT docs: " + JSON.stringify(skippedErrors));
    }

    // Step 4: Enforce final strict conditional validator via collMod
    var modRes = db.runCommand({
        collMod: COLLECTION_NAME,
        validator: finalValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
    if (modRes.ok !== 1) {
        throw new Error("collMod failed: " + JSON.stringify(modRes));
    }
}

print("Migration 026_migrate_thinkigen_documents_student_copies completed successfully!");
