/*
    Collection: thinkigen_documents
    Purpose: Central metadata registry for files stored natively in AWS S3.

    SQL Server remains authoritative for business entities, relationships, and users.
    MongoDB stores metadata only; AWS S3 permanently stores all physical file bytes.
    Connect and Learning Hub resource collections retain their existing records.
    FastAPI owns tenant authorization, SQL owner validation, storage operations, and presigned URL generation.
*/

var COLLECTION_NAME = "thinkigen_documents";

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
                    // ============================================================
                    // MONGODB FIELD: _id
                    // PURPOSE: Internal MongoDB primary key; never expose as the API document ID.
                    // DATA TYPE: ObjectId | REQUIRED BY MONGODB | OWNER: MongoDB
                    // ============================================================
                    _id: { bsonType: "objectId" },
                    // ============================================================
                    // MONGODB FIELD: document_id
                    // PURPOSE: Immutable, globally unique application identifier used by APIs and logs.
                    // DATA TYPE: String | REQUIRED | EXAMPLE: "DOC-ANN-000001"
                    // OWNER: FastAPI generates it; MongoDB enforces uniqueness.
                    // ============================================================
                    document_id: {
                        bsonType: "string",
                        pattern: "^DOC-[A-Z0-9]+(?:-[A-Z0-9]+)*$",
                        minLength: 7,
                        maxLength: 128
                    },
                    // ============================================================
                    // MONGODB FIELD: document_no
                    // PURPOSE: Optional Admin/Certificate/Reference document number.
                    // DATA TYPE: String | NULLABLE | EXAMPLE: "DOC-STU-2026-0001"
                    // ============================================================
                    document_no: {
                        bsonType: ["string", "null"],
                        maxLength: 128
                    },
                    // ============================================================
                    // THINKIGEN SCOPE: All document-owning tabs
                    // MONGODB FIELD: tenant
                    // PURPOSE: Identifies the school and optional branch/academic-year scope.
                    // DATA TYPE: Object | REQUIRED | OWNER: SQL Server is authoritative.
                    // Tenant IDs accept BSON Int32 or Int64 (SQL BIGINT); FastAPI enforces isolation.
                    // ============================================================
                    tenant: {
                        bsonType: "object",
                        required: ["school_id"],
                        additionalProperties: false,
                        properties: {
                            // SQL ENTITY: school | SQL COLUMN: school_id
                            // PURPOSE: Required school owner of the metadata record.
                            school_id: { bsonType: ["int", "long"], minimum: 1 },
                            // SQL ENTITY: branch | SQL COLUMN: branch_id | NULLABLE: Yes
                            // PURPOSE: Optional branch scope; null means school-level scope.
                            branch_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                            // SQL ENTITY: academic year | SQL COLUMN: academic_year_id | NULLABLE: Yes
                            // PURPOSE: Optional academic-year scope for year-independent documents.
                            academic_year_id: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Student
                    // MONGODB FIELD: academic_scope
                    // PURPOSE: Optional context for student-owned academic documents.
                    // ============================================================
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
                    // ============================================================
                    // THINKIGEN TAB: Student, Announcements, Assignments, Homework,
                    //               Student Leave, Grievance, Connect Communication
                    // MONGODB FIELD: owner
                    // PURPOSE: Points to the exact SQL business entity owning this file.
                    // MongoDB does not enforce a foreign key; FastAPI validates SQL ownership.
                    // ============================================================
                    owner: {
                        bsonType: "object",
                        required: ["entity_type", "entity_id"],
                        additionalProperties: false,
                        properties: {
                            // EXAMPLES: "STUDENT", "TEACHER", "ADMIN", "MANAGEMENT", "FINANCE", "TRANSPORT",
                            //           "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY", "ANNOUNCEMENT", "ASSIGNMENT",
                            //           "HOMEWORK", "LEAVE", "GRIEVANCE", "COMMUNICATION", "COMMUNITY_POST",
                            //           "TEACHER_LEAVE_APPLICATION", "TEACHER_GRIEVANCE"
                            // NOTE: Non-teaching staff entity types ("ADMIN", "MANAGEMENT", "FINANCE",
                            //       "TRANSPORT", "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY") use
                            //       management_schema.management_staff.management_staff_id as owner.entity_id
                            //       (transport_schema.staff.management_staff_id shares the same ID 1:1).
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
                            // PURPOSE: Owning business entity identifier | REQUIRED.
                            // Non-teaching staff roles ("ADMIN", "MANAGEMENT", "FINANCE", "TRANSPORT",
                            // "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY") reference management_staff_id.
                            // Supports BSON Int32, BSON Int64, or an application-generated category-prefixed string.
                            entity_id: {
                                oneOf: [
                                    {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    },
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
                    // ============================================================
                    // THINKIGEN FIELD: Module-specific file classification
                    // MONGODB FIELD: classification
                    // PURPOSE: Describes the business meaning of the file.
                    // No classification.module exists; owner.entity_type is authoritative.
                    // Categories are validated by FastAPI per owning module, not globally here.
                    // ============================================================
                    classification: {
                        bsonType: "object",
                        required: ["category", "attachment_type"],
                        additionalProperties: false,
                        properties: {
                            // PURPOSE: Primary module-specific category | REQUIRED | EXAMPLE: "COMMUNICATION".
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
                            // PURPOSE: Optional module-specific refinement | NULLABLE | EXAMPLE: "CHAT_ATTACHMENT".
                            sub_category: { bsonType: ["string", "null"], maxLength: 100 },
                            attachment_type: {
                                // PURPOSE: Functional role of the file | REQUIRED.
                                // ALLOWED: ATTACHMENT, EVIDENCE, SUPPORTING_DOCUMENT, CERTIFICATE,
                                //          PROFILE_IMAGE, REFERENCE, RESOURCE, MEDIA.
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
                    // ============================================================
                    // THINKIGEN TAB: Connect Communication (1:1 and Group Chat Attachments)
                    // MONGODB FIELD: communication
                    // PURPOSE: Links file metadata to Connect conversation and message history (Parquet).
                    // ============================================================
                    communication: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: [
                                    "conversation_id",
                                    "message_id",
                                    "sender_user_id"
                                ],
                                additionalProperties: false,
                                properties: {
                                    conversation_id: {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128
                                    },
                                    message_id: {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128
                                    },
                                    sender_user_id: {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // THINKIGEN TAB: Connect Community
                    // MONGODB FIELD: community
                    // PURPOSE: Links file metadata to a specific community group/branch.
                    // ============================================================
                    community: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["community_id"],
                                additionalProperties: false,
                                properties: {
                                    community_id: {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // MONGODB FIELD: file
                    // PURPOSE: Describes the bytes stored in object storage.
                    // MongoDB stores metadata only; it never stores the binary payload.
                    // ============================================================
                    file: {
                        bsonType: "object",
                        required: [
                            "original_name",
                            "extension",
                            "mime_type",
                            "size_bytes"
                        ],
                        additionalProperties: false,
                        properties: {
                            // PURPOSE: User-provided name retained for display/audit; never a Blob/S3 key.
                            original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                            // PURPOSE: Lowercase extension validated by FastAPI against file content.
                            extension: {
                                bsonType: "string",
                                pattern: "^\\.?[a-zA-Z0-9]{1,15}$"
                            },
                            // PURPOSE: Server-detected/validated media type; do not trust client input.
                            mime_type: {
                                bsonType: "string",
                                pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                minLength: 3,
                                maxLength: 200
                            },
                            // PURPOSE: Actual byte length; must be greater than zero.
                            size_bytes: { bsonType: ["int", "long"], minimum: 1 },
                            // PURPOSE: Optional SHA-256 of actual file bytes; validated when non-null.
                            checksum_sha256: {
                                oneOf: [
                                    { bsonType: "null" },
                                    { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                ]
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Admin / Student Documents
                    // MONGODB FIELD: details
                    // PURPOSE: Optional module/admin-specific metadata payload or summary text
                    //          (e.g., verification info, remarks, issue/expiry metadata).
                    // ============================================================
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
                    // ============================================================
                    // STORAGE OWNER: AWS S3
                    // MONGODB FIELD: storage
                    // PURPOSE: Stable physical reference; no binary, permanent URL, presigned URL, or credential.
                    // ============================================================
                    storage: {
                        bsonType: "object",
                        required: ["provider", "bucket", "object_key"],
                        additionalProperties: false,
                        properties: {
                            // ALLOWED: AWS_S3 | REQUIRED
                            provider: {
                                bsonType: "string",
                                enum: ["AWS_S3"]
                            },
                            // PURPOSE: Private AWS S3 bucket name, not a URL.
                            bucket: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 255
                            },
                            // PURPOSE: Stable object path generated by FastAPI; never a presigned URL.
                            object_key: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 2048
                            },
                            // PURPOSE: Optional provider object version identifier.
                            version_id: {
                                bsonType: ["string", "null"],
                                minLength: 1,
                                maxLength: 512
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Student Documents Only (Softcopy & Hardcopy)
                    // MONGODB FIELD: copies
                    // PURPOSE: Tracks independent digital softcopy (AWS S3) and physical
                    //          hardcopy submission status strictly for owner.entity_type === "STUDENT".
                    // ============================================================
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
                                                required: [
                                                    "original_name",
                                                    "extension",
                                                    "mime_type",
                                                    "size_bytes"
                                                ],
                                                additionalProperties: false,
                                                properties: {
                                                    original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                                                    extension: {
                                                        bsonType: "string",
                                                        pattern: "^\\.?[a-zA-Z0-9]{1,15}$"
                                                    },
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
                                                    provider: {
                                                        bsonType: "string",
                                                        enum: ["AWS_S3"]
                                                    },
                                                    bucket: {
                                                        bsonType: "string",
                                                        minLength: 1,
                                                        maxLength: 255
                                                    },
                                                    object_key: {
                                                        bsonType: "string",
                                                        minLength: 1,
                                                        maxLength: 2048
                                                    },
                                                    version_id: {
                                                        bsonType: ["string", "null"],
                                                        minLength: 1,
                                                        maxLength: 512
                                                    }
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
                    // ============================================================
                    // THINKIGEN TAB: Admin / Student Documents
                    // MONGODB FIELD: previous_versions
                    // PURPOSE: Optional history of prior uploaded versions when a document is replaced.
                    // ============================================================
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
                    // ============================================================
                    // MONGODB FIELD: security
                    // PURPOSE: Metadata visibility hint; FastAPI still performs authorization.
                    // No per-document encryption metadata is stored.
                    // ============================================================
                    security: {
                        bsonType: "object",
                        required: ["visibility"],
                        additionalProperties: false,
                        properties: {
                            // ALLOWED: PRIVATE, RESTRICTED, PUBLIC. PUBLIC never bypasses FastAPI rules.
                            visibility: { bsonType: "string", enum: ["PRIVATE", "RESTRICTED", "PUBLIC"] }
                        }
                    },
                    // ============================================================
                    // MONGODB FIELD: lifecycle
                    // PURPOSE: Upload, serving, quarantine, and soft-delete state.
                    // FastAPI transitions state idempotently; deleted metadata is retained for audit.
                    // ============================================================
                    lifecycle: {
                        bsonType: "object",
                        required: ["status"],
                        additionalProperties: false,
                        properties: {
                            status: {
                                // ALLOWED: UPLOADING, ACTIVE, FAILED, DELETED, QUARANTINED.
                                bsonType: "string",
                                enum: ["UPLOADING", "ACTIVE", "FAILED", "DELETED", "QUARANTINED"]
                            },
                            // SQL FIELD: deletion timestamp | BSON Date UTC | NULLABLE.
                            deleted_at: { bsonType: ["date", "null"] },
                            // SQL FIELD: deleting user BIGINT | BSON Int32/Int64 | NULLABLE.
                            deleted_by: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    // ============================================================
                    // SQL ENTITY: security_schema.users
                    // MONGODB FIELD: uploaded_by
                    // PURPOSE: Records the SQL user who initiated upload; no user profile is copied.
                    // ============================================================
                    uploaded_by: { bsonType: ["int", "long"], minimum: 1 },
                    // MONGODB FIELD: uploaded_by_name
                    // PURPOSE: Optional denormalized display name of the uploader user/admin.
                    // ============================================================
                    uploaded_by_name: { bsonType: ["string", "null"], maxLength: 200 },
                    // SQL ENTITY: security_schema.users | SQL FIELD: user_id BIGINT | NULLABLE.
                    // PURPOSE: Records the user who last modified metadata.
                    updated_by: { bsonType: ["int", "long", "null"], minimum: 1 },
                    // ============================================================
                    // STORAGE OWNER: AWS S3
                    // MONGODB FIELD: preview
                    // PURPOSE: Optional pointer to preview bytes; preview binaries never enter MongoDB.
                    // ============================================================
                    preview: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["available", "object_key", "mime_type"],
                                additionalProperties: false,
                                properties: {
                                    // PURPOSE: Whether the preview object is available in storage.
                                    available: { bsonType: "bool", enum: [true] },
                                    // PURPOSE: Stable preview object key, never a URL.
                                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 },
                                    // PURPOSE: MIME type of the preview object.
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
                    // ============================================================
                    // MONGODB FIELD: processing
                    // PURPOSE: Optional asynchronous processing state for scanning, OCR, or previews.
                    // ============================================================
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
                    // ============================================================
                    // MONGODB FIELD: storage_cleanup
                    // PURPOSE: Optional retry state for asynchronous object deletion/archive.
                    // Use only when the backend implements cleanup workers.
                    // ============================================================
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
                    // BSON Date UTC; server-managed creation time, never trusted from the client.
                    created_at: { bsonType: "date" },
                    // BSON Date UTC; updated on every metadata modification.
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

if (!db.getCollectionNames().includes(COLLECTION_NAME)) {
    db.createCollection(COLLECTION_NAME, {
        validator: validator,
        validationLevel: "strict",
        validationAction: "error"
    });
} else {
    db.runCommand({
        collMod: COLLECTION_NAME,
        validator: validator,
        validationLevel: "strict",
        validationAction: "error"
    });
}

[
    [
        { document_id: 1 },
        { unique: true, name: "uq_thinkigen_documents_document_id" }
    ],
    [
        {
            "tenant.school_id": 1,
            "tenant.branch_id": 1,
            "owner.entity_type": 1,
            "owner.entity_id": 1,
            "lifecycle.status": 1
        },
        { name: "ix_thinkigen_documents_tenant_owner_status" }
    ],
    [
        {
            "tenant.school_id": 1,
            "tenant.branch_id": 1,
            "owner.entity_type": 1,
            "owner.entity_id": 1,
            created_at: -1
        },
        { name: "ix_thinkigen_documents_tenant_owner_newest" }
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
            partialFilterExpression: {
                "storage.object_key": { $type: "string" }
            }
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
            partialFilterExpression: {
                "copies.softcopy.storage.object_key": { $type: "string" }
            }
        }
    ],
    [
        {
            "communication.conversation_id": 1,
            "communication.message_id": 1,
            "lifecycle.status": 1,
            "created_at": 1
        },
        { name: "ix_thinkigen_documents_communication_message" }
    ],
    [
        {
            "communication.conversation_id": 1,
            "lifecycle.status": 1,
            "created_at": -1
        },
        { name: "ix_thinkigen_documents_communication_conversation" }
    ],
    [
        {
            "communication.message_id": 1,
            "lifecycle.status": 1
        },
        { name: "ix_thinkigen_documents_communication_message_id" }
    ],
    [
        {
            "community.community_id": 1,
            "lifecycle.status": 1,
            created_at: -1
        },
        { name: "ix_thinkigen_documents_community" }
    ],
    [
        { "tenant.school_id": 1, "file.checksum_sha256": 1 },
        { name: "ix_thinkigen_documents_tenant_checksum" }
    ],
    [
        { "tenant.school_id": 1, "copies.softcopy.file.checksum_sha256": 1 },
        {
            name: "ix_thinkigen_documents_student_softcopy_checksum",
            partialFilterExpression: {
                "copies.softcopy.file.checksum_sha256": { $type: "string" }
            }
        }
    ],
    [
        { "lifecycle.status": 1, created_at: 1 },
        {
            name: "ix_thinkigen_documents_lifecycle_cleanup",
            partialFilterExpression: {
                "lifecycle.status": {
                    $in: ["UPLOADING", "FAILED", "QUARANTINED"]
                }
            }
        }
    ],
    [
        { "tenant.school_id": 1, document_no: 1 },
        {
            name: "ix_thinkigen_documents_tenant_document_no",
            partialFilterExpression: {
                document_no: { $type: "string" }
            }
        }
    ],
    [
        {
            "tenant.school_id": 1,
            "tenant.branch_id": 1,
            "tenant.academic_year_id": 1,
            "academic_scope.class_id": 1,
            "academic_scope.section_id": 1,
            "owner.entity_type": 1,
            "lifecycle.status": 1
        },
        {
            name: "ix_thinkigen_documents_academic_scope",
            partialFilterExpression: {
                "academic_scope.class_id": { $exists: true }
            }
        }
    ]
].forEach(function (indexDefinition) {
    var existingIndexes = db.thinkigen_documents.getIndexes();
    var existing = existingIndexes.find(function (idx) {
        return idx.name === indexDefinition[1].name;
    });
    if (existing) {
        var existingPartial = existing.partialFilterExpression ? JSON.stringify(existing.partialFilterExpression) : null;
        var targetPartial = indexDefinition[1].partialFilterExpression ? JSON.stringify(indexDefinition[1].partialFilterExpression) : null;
        if (JSON.stringify(existing.key) !== JSON.stringify(indexDefinition[0]) ||
            (existing.unique === true) !== (indexDefinition[1].unique === true) ||
            existingPartial !== targetPartial) {
            db.thinkigen_documents.dropIndex(indexDefinition[1].name);
            db.thinkigen_documents.createIndex(indexDefinition[0], indexDefinition[1]);
        }
    } else {
        db.thinkigen_documents.createIndex(indexDefinition[0], indexDefinition[1]);
    }
});
