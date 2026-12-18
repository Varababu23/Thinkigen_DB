/*
    Migration Script: 045_fix_thinkigen_documents_pending_upload_and_checksum.js
    Target Collection: thinkigen_documents
    Purpose:
      Resolve MongoDB Error 121 during POST /admin/me/document student document creation:
      1. Inspect existing validator currently applied on thinkigen_documents.
      2. Make checksum_sha256 optional in both root-level `file` and nested `copies.softcopy.file`
         while retaining strict SHA-256 regex validation (`^[a-fA-F0-9]{64}$`) when provided
         (and accepting null if explicitly sent).
      3. Update STUDENT cross-field validation to accept pending uploads:
           lifecycle.status = "UPLOADING"
           copies.softcopy.status = "PROCESSING"
           copies.hardcopy.status = "NOT_SUBMITTED"
         and completed uploads:
           lifecycle.status = "ACTIVE"
           copies.softcopy.status = "AVAILABLE"
         while preserving hardcopy-only submissions, S3 storage metadata validation,
         and Teacher/Admin document validation.
      4. Apply via collMod (validationLevel: "strict", validationAction: "error"),
         verify live validator, and execute pending/completed/rejection test checks.

    Run in MongoDB Compass (_mongosh) or via mongosh connected to the target database (e.g. Thinkigen).
*/

var COLLECTION_NAME = "thinkigen_documents";
var dbName = db.getName();

print("========================================================================");
print("Target Database: " + dbName + " | Collection: " + COLLECTION_NAME);
print("========================================================================");

var beforeInfo = db.getCollectionInfos({ name: COLLECTION_NAME });
if (!beforeInfo || beforeInfo.length === 0) {
    throw new Error("Collection '" + COLLECTION_NAME + "' does not exist in database '" + dbName + "'. Run 023_thinkigen_documents.js first.");
}
print("Current validationLevel: " + beforeInfo[0].options.validationLevel +
      ", validationAction: " + beforeInfo[0].options.validationAction);

var validator = {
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
                        required: ["original_name", "extension", "mime_type", "size_bytes"],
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
                            checksum_sha256: {
                                oneOf: [
                                    { bsonType: "null" },
                                    { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                ]
                            }
                        }
                    },
                    details: {
                        oneOf: [
                            { bsonType: "null" },
                            { bsonType: "string", maxLength: 5000 },
                            { bsonType: "object", additionalProperties: true }
                        ]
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
                                                required: ["original_name", "extension", "mime_type", "size_bytes"],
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
                                                    checksum_sha256: {
                                                        oneOf: [
                                                            { bsonType: "null" },
                                                            { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                                        ]
                                                    }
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
                                    status: { bsonType: "string", enum: ["SUBMITTED", "NOT_SUBMITTED"] }
                                }
                            }
                        }
                    },
                    previous_versions: {
                        oneOf: [
                            { bsonType: "null" },
                            { bsonType: "array", items: { bsonType: "object", additionalProperties: true } }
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
                {
                    "lifecycle.status": "UPLOADING",
                    "copies.softcopy.status": "PROCESSING",
                    "copies.hardcopy.status": "NOT_SUBMITTED"
                },
                {
                    "lifecycle.status": "ACTIVE",
                    "copies.softcopy.status": "AVAILABLE"
                },
                {
                    "lifecycle.status": { $ne: "UPLOADING" },
                    "copies.softcopy.status": "AVAILABLE"
                },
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

var modRes = db.runCommand({
    collMod: COLLECTION_NAME,
    validator: validator,
    validationLevel: "strict",
    validationAction: "error"
});
print("collMod result: " + JSON.stringify(modRes));
if (modRes.ok !== 1) {
    throw new Error("collMod failed: " + JSON.stringify(modRes));
}

// Verify live validator applied on collection
var afterInfo = db.getCollectionInfos({ name: COLLECTION_NAME })[0];
var liveRootFileReq = afterInfo.options.validator.$and[0].$jsonSchema.properties.file.required;
var liveSoftFileReq = afterInfo.options.validator.$and[0].$jsonSchema.properties.copies.properties.softcopy.oneOf[1].properties.file.required;
if (liveRootFileReq.indexOf("checksum_sha256") !== -1 || liveSoftFileReq.indexOf("checksum_sha256") !== -1) {
    throw new Error("Verification failed: checksum_sha256 is still marked required in live validator.");
}
print("Live validator verified: checksum_sha256 optional; UPLOADING/PROCESSING/NOT_SUBMITTED & ACTIVE/AVAILABLE rules active.");

// Smoke tests (cleaned up immediately after run)
var coll = db.getCollection(COLLECTION_NAME);
coll.deleteMany({ document_id: { $regex: "^DOC-TEST-045-" } });

try {
    // Test 1: Pending upload (UPLOADING + PROCESSING + NOT_SUBMITTED, checksum omitted)
    coll.insertOne({
        document_id: "DOC-TEST-045-PENDING",
        tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
        owner: { entity_type: "STUDENT", entity_id: NumberInt(999001) },
        classification: { category: "STUDENT_DOCUMENT", sub_category: "ID_CARD", attachment_type: "CERTIFICATE" },
        copies: {
            softcopy: {
                status: "PROCESSING",
                file: {
                    original_name: "id_card.pdf",
                    extension: "pdf",
                    mime_type: "application/pdf",
                    size_bytes: NumberInt(45120)
                },
                storage: {
                    provider: "AWS_S3",
                    bucket: "thinkigen-private-documents",
                    object_key: "school/1/students/999001/DOC-TEST-045-PENDING/id_card.pdf",
                    version_id: null
                }
            },
            hardcopy: { status: "NOT_SUBMITTED" }
        },
        security: { visibility: "PRIVATE" },
        lifecycle: { status: "UPLOADING", deleted_at: null, deleted_by: null },
        uploaded_by: NumberInt(1),
        created_at: new Date(),
        updated_at: new Date()
    });
    print("[PASS] Pending upload test (UPLOADING + PROCESSING + NOT_SUBMITTED, no checksum_sha256) accepted.");

    // Test 2: Completed upload (ACTIVE + AVAILABLE, valid checksum_sha256)
    coll.updateOne(
        { document_id: "DOC-TEST-045-PENDING" },
        {
            $set: {
                "lifecycle.status": "ACTIVE",
                "copies.softcopy.status": "AVAILABLE",
                "copies.softcopy.file.checksum_sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                updated_at: new Date()
            }
        }
    );
    print("[PASS] Completed upload transition test (ACTIVE + AVAILABLE + valid SHA-256) accepted.");

    // Test 3: Invalid checksum format rejected (Code 121)
    var badShaRejected = false;
    try {
        coll.updateOne(
            { document_id: "DOC-TEST-045-PENDING" },
            { $set: { "copies.softcopy.file.checksum_sha256": "invalid-sha256" } }
        );
    } catch (e) {
        badShaRejected = (e.code === 121);
    }
    if (!badShaRejected) {
        throw new Error("Expected Error 121 for invalid checksum_sha256 string.");
    }
    print("[PASS] Invalid checksum_sha256 rejected with Error 121.");

    // Test 4: Non-student Teacher document (no checksum yet) still works & retains strict S3 checks
    coll.insertOne({
        document_id: "DOC-TEST-045-TEACHER",
        tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
        owner: { entity_type: "TEACHER", entity_id: NumberInt(501) },
        classification: { category: "TEACHER_DOCUMENT", sub_category: "DEGREE", attachment_type: "CERTIFICATE" },
        file: {
            original_name: "degree.pdf",
            extension: "pdf",
            mime_type: "application/pdf",
            size_bytes: NumberInt(80120),
            checksum_sha256: null
        },
        storage: {
            provider: "AWS_S3",
            bucket: "thinkigen-private-documents",
            object_key: "school/1/teachers/501/DOC-TEST-045-TEACHER/degree.pdf",
            version_id: null
        },
        security: { visibility: "PRIVATE" },
        lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
        uploaded_by: NumberInt(1),
        created_at: new Date(),
        updated_at: new Date()
    });
    print("[PASS] Teacher document validation preserved (checksum_sha256: null accepted).");
} finally {
    coll.deleteMany({ document_id: { $regex: "^DOC-TEST-045-" } });
}

print("Migration 045_fix_thinkigen_documents_pending_upload_and_checksum completed successfully!");
