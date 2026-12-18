/*
    Migration Script: 046_add_admin_staff_roles_to_thinkigen_documents.js
    Target Collection: thinkigen_documents
    Purpose:
      Resolve MongoDB Error 121 for all non-teaching staff profile document
      uploads by extending the live validator with role-specific entity types and
      paired classification categories (all using management_staff_id as owner.entity_id):
        - ADMIN          <-> ADMIN_DOCUMENT
        - MANAGEMENT     <-> MANAGEMENT_DOCUMENT
        - FINANCE        <-> FINANCE_DOCUMENT
        - TRANSPORT      <-> TRANSPORT_DOCUMENT
        - PRINCIPAL      <-> PRINCIPAL_DOCUMENT
        - VICE_PRINCIPAL <-> VICE_PRINCIPAL_DOCUMENT
        - LIBRARY        <-> LIBRARY_DOCUMENT
      Preserves:
        - Optional checksum_sha256 with strict 64-hex SHA-256 format when supplied
        - STUDENT copies.softcopy / copies.hardcopy and UPLOADING/ACTIVE/SUBMITTED rules
        - TEACHER / TEACHER_DOCUMENT & TEACHER_LEAVE / TEACHER_GRIEVANCE validation
        - Strict AWS_S3 storage metadata & partial unique object_key constraints
        - validationLevel: "strict", validationAction: "error"

    Run in MongoDB Compass (_mongosh) or via mongosh connected to Thinkigen.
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
                                    "ADMIN",
                                    "MANAGEMENT",
                                    "FINANCE",
                                    "TRANSPORT",
                                    "PRINCIPAL",
                                    "VICE_PRINCIPAL",
                                    "LIBRARY",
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
                                    "ADMIN_DOCUMENT",
                                    "MANAGEMENT_DOCUMENT",
                                    "FINANCE_DOCUMENT",
                                    "TRANSPORT_DOCUMENT",
                                    "PRINCIPAL_DOCUMENT",
                                    "VICE_PRINCIPAL_DOCUMENT",
                                    "LIBRARY_DOCUMENT",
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
                { "owner.entity_type": "ADMIN", "classification.category": "ADMIN_DOCUMENT" },
                { "owner.entity_type": "MANAGEMENT", "classification.category": "MANAGEMENT_DOCUMENT" },
                { "owner.entity_type": "FINANCE", "classification.category": "FINANCE_DOCUMENT" },
                { "owner.entity_type": "TRANSPORT", "classification.category": "TRANSPORT_DOCUMENT" },
                { "owner.entity_type": "PRINCIPAL", "classification.category": "PRINCIPAL_DOCUMENT" },
                { "owner.entity_type": "VICE_PRINCIPAL", "classification.category": "VICE_PRINCIPAL_DOCUMENT" },
                { "owner.entity_type": "LIBRARY", "classification.category": "LIBRARY_DOCUMENT" },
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
var liveEntityEnum = afterInfo.options.validator.$and[0].$jsonSchema.properties.owner.properties.entity_type.enum;
var liveCatEnum = afterInfo.options.validator.$and[0].$jsonSchema.properties.classification.properties.category.enum;
["ADMIN", "MANAGEMENT", "FINANCE", "TRANSPORT", "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY"].forEach(function (et) {
    if (liveEntityEnum.indexOf(et) === -1) {
        throw new Error("Verification failed: missing entity_type " + et + " in live validator.");
    }
});
["ADMIN_DOCUMENT", "MANAGEMENT_DOCUMENT", "FINANCE_DOCUMENT", "TRANSPORT_DOCUMENT", "PRINCIPAL_DOCUMENT", "VICE_PRINCIPAL_DOCUMENT", "LIBRARY_DOCUMENT"].forEach(function (cat) {
    if (liveCatEnum.indexOf(cat) === -1) {
        throw new Error("Verification failed: missing category " + cat + " in live validator.");
    }
});
print("Live validator verified: ADMIN, MANAGEMENT, FINANCE, TRANSPORT, PRINCIPAL, VICE_PRINCIPAL, LIBRARY entity_type & *_DOCUMENT categories active.");

// Smoke tests (cleaned up immediately after run)
var coll = db.getCollection(COLLECTION_NAME);
coll.deleteMany({ document_id: { $regex: "^DOC-TEST-046-" } });

try {
    var roleCases = [
        { et: "ADMIN", cat: "ADMIN_DOCUMENT", id: 2, key: "school/1/branches/1/admins/2/DOC-TEST-046-ADMIN/id.pdf" },
        { et: "MANAGEMENT", cat: "MANAGEMENT_DOCUMENT", id: 1, key: "school/1/branches/1/management/1/DOC-TEST-046-MGT/letter.pdf" },
        { et: "FINANCE", cat: "FINANCE_DOCUMENT", id: 7, key: "school/1/branches/1/finance/7/DOC-TEST-046-FIN/cert.pdf" },
        { et: "TRANSPORT", cat: "TRANSPORT_DOCUMENT", id: 15, key: "school/1/branches/1/transport/15/DOC-TEST-046-TRN/license.pdf" },
        { et: "PRINCIPAL", cat: "PRINCIPAL_DOCUMENT", id: 3, key: "school/1/branches/1/principals/3/DOC-TEST-046-PRN/order.pdf" },
        { et: "VICE_PRINCIPAL", cat: "VICE_PRINCIPAL_DOCUMENT", id: 5, key: "school/1/branches/1/vice-principals/5/DOC-TEST-046-VPR/order.pdf" },
        { et: "LIBRARY", cat: "LIBRARY_DOCUMENT", id: 10, key: "school/1/branches/1/library/10/DOC-TEST-046-LIB/cert.pdf" },
        { et: "TEACHER", cat: "TEACHER_DOCUMENT", id: 101, key: "school/1/branches/1/teachers/101/DOC-TEST-046-TCH/degree.pdf" }
    ];

    roleCases.forEach(function (tc, idx) {
        var docId = "DOC-TEST-046-" + tc.et.replace(/_/g, "-") + "-" + idx;
        coll.insertOne({
            document_id: docId,
            tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
            owner: { entity_type: tc.et, entity_id: NumberInt(tc.id) },
            classification: { category: tc.cat, sub_category: "PROFILE_ID", attachment_type: "CERTIFICATE" },
            file: {
                original_name: "doc.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(32768),
                checksum_sha256: null
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-private-documents",
                object_key: tc.key,
                version_id: null
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
        print("[PASS] Inserted " + tc.et + " / " + tc.cat + " document.");
    });

    // Negative check 1: Mismatched pair (FINANCE + TEACHER_DOCUMENT) rejected (Error 121)
    var mismatchRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-046-ERR-MISMATCH",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "FINANCE", entity_id: NumberInt(15) },
            classification: { category: "TEACHER_DOCUMENT", attachment_type: "CERTIFICATE" },
            file: { original_name: "bad.pdf", extension: "pdf", mime_type: "application/pdf", size_bytes: NumberInt(100) },
            storage: { provider: "AWS_S3", bucket: "thinkigen-private-documents", object_key: "school/1/bad-mismatch.pdf" },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) {
        mismatchRejected = (e.code === 121);
    }
    if (!mismatchRejected) {
        throw new Error("Expected Error 121 for FINANCE + TEACHER_DOCUMENT mismatch.");
    }
    print("[PASS] Mismatched pair (FINANCE + TEACHER_DOCUMENT) rejected with Error 121.");

    // Negative check 2: Non-student (ADMIN) cannot use student copies field (Error 121)
    var adminCopiesRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-046-ERR-COPIES",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "ADMIN", entity_id: NumberInt(1) },
            classification: { category: "ADMIN_DOCUMENT", attachment_type: "CERTIFICATE" },
            file: { original_name: "bad.pdf", extension: "pdf", mime_type: "application/pdf", size_bytes: NumberInt(100) },
            storage: { provider: "AWS_S3", bucket: "thinkigen-private-documents", object_key: "school/1/bad-copies.pdf" },
            copies: { softcopy: null, hardcopy: { status: "SUBMITTED" } },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) {
        adminCopiesRejected = (e.code === 121);
    }
    if (!adminCopiesRejected) {
        throw new Error("Expected Error 121 when ADMIN document includes copies.");
    }
    print("[PASS] ADMIN document with student copies rejected with Error 121.");
} finally {
    coll.deleteMany({ document_id: { $regex: "^DOC-TEST-046-" } });
}

print("Migration 046_add_admin_staff_roles_to_thinkigen_documents completed successfully!");
