/*
    Script:    025_insert_sample_student_and_admin_documents.js
    Module:    Thinkigen Documents (MongoDB - Student Documents)
    Purpose:   Insert idempotent sample STUDENT document records covering all 3 copy scenarios:
               - Scenario A: Both softcopy (AVAILABLE) and hardcopy (SUBMITTED)
               - Scenario B: Softcopy only (AVAILABLE + hardcopy NOT_SUBMITTED)
               - Scenario C: Hardcopy only (softcopy null + hardcopy SUBMITTED)
*/

const targetDb = typeof db !== "undefined" ? db.getSiblingDB(db.getName() === "test" ? "thinkigen" : db.getName()) : null;

// Scenario A: Both softcopy and hardcopy available
const studentScenarioA = {
    document_id: "DOC-STU-2026-000001",
    document_no: "TC-2026-00412",
    tenant: {
        school_id: NumberInt(1),
        branch_id: NumberInt(1),
        academic_year_id: NumberInt(1)
    },
    academic_scope: {
        class_id: NumberInt(1),
        section_id: NumberInt(1)
    },
    owner: {
        entity_type: "STUDENT",
        entity_id: NumberLong(5001)
    },
    classification: {
        category: "STUDENT_DOCUMENT",
        sub_category: "TRANSFER_CERTIFICATE",
        attachment_type: "CERTIFICATE"
    },
    details: {
        title: "Transfer Certificate - Previous School",
        issued_by: "State Board High School",
        remarks: "Verified original stamped copy and uploaded scan."
    },
    copies: {
        softcopy: {
            status: "AVAILABLE",
            file: {
                original_name: "transfer_certificate.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberLong(245678),
                checksum_sha256: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-private-documents",
                object_key: "school/1/branches/1/students/5001/DOC-STU-2026-000001/v2/transfer_certificate.pdf",
                version_id: null
            }
        },
        hardcopy: {
            status: "SUBMITTED"
        }
    },
    previous_versions: [
        {
            version: 1,
            document_no: "TC-2026-00412-DRAFT",
            object_key: "school/1/branches/1/students/5001/DOC-STU-2026-000001/v1/transfer_certificate_scan.pdf",
            original_name: "transfer_certificate_scan.pdf",
            mime_type: "application/pdf",
            size_bytes: NumberLong(198400),
            uploaded_by: NumberInt(1),
            uploaded_by_name: "Dev Admin",
            uploaded_at: new Date("2026-06-10T09:30:00Z")
        }
    ],
    security: {
        visibility: "PRIVATE"
    },
    lifecycle: {
        status: "ACTIVE",
        deleted_at: null,
        deleted_by: null
    },
    uploaded_by: NumberInt(1),
    uploaded_by_name: "Dev Admin",
    updated_by: NumberInt(1),
    preview: null,
    processing: {
        status: "COMPLETED",
        processed_at: new Date("2026-06-15T10:00:05Z"),
        processor_version: "1.0",
        error_code: null
    },
    storage_cleanup: null,
    created_at: new Date("2026-06-15T09:59:00Z"),
    updated_at: new Date("2026-06-15T10:00:05Z")
};

// Scenario B: Only softcopy available (hardcopy NOT_SUBMITTED)
const studentScenarioB = {
    document_id: "DOC-STU-2026-000002",
    document_no: "BC-998120",
    tenant: {
        school_id: NumberInt(1),
        branch_id: NumberInt(1),
        academic_year_id: null
    },
    academic_scope: null,
    owner: {
        entity_type: "STUDENT",
        entity_id: NumberLong(5001)
    },
    classification: {
        category: "STUDENT_DOCUMENT",
        sub_category: "BIRTH_CERTIFICATE",
        attachment_type: "CERTIFICATE"
    },
    details: {
        title: "Municipal Birth Certificate",
        remarks: "Digital PDF uploaded; physical copy pending submission."
    },
    copies: {
        softcopy: {
            status: "AVAILABLE",
            file: {
                original_name: "birth_certificate.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberLong(184320),
                checksum_sha256: "abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-private-documents",
                object_key: "school/1/branches/1/students/5001/DOC-STU-2026-000002/v1/birth_certificate.pdf",
                version_id: null
            }
        },
        hardcopy: {
            status: "NOT_SUBMITTED"
        }
    },
    previous_versions: [],
    security: {
        visibility: "PRIVATE"
    },
    lifecycle: {
        status: "ACTIVE",
        deleted_at: null,
        deleted_by: null
    },
    uploaded_by: NumberInt(1),
    uploaded_by_name: "Dev Admin",
    updated_by: null,
    preview: null,
    processing: null,
    storage_cleanup: null,
    created_at: new Date(),
    updated_at: new Date()
};

// Scenario C: Only hardcopy available (softcopy is null)
const studentScenarioC = {
    document_id: "DOC-STU-2026-000003",
    document_no: "MC-2026-0019",
    tenant: {
        school_id: NumberInt(1),
        branch_id: NumberInt(1),
        academic_year_id: NumberInt(1)
    },
    academic_scope: {
        class_id: NumberInt(1),
        section_id: NumberInt(1)
    },
    owner: {
        entity_type: "STUDENT",
        entity_id: NumberLong(5001)
    },
    classification: {
        category: "STUDENT_DOCUMENT",
        sub_category: "MEDICAL_FITNESS_CERTIFICATE",
        attachment_type: "SUPPORTING_DOCUMENT"
    },
    details: {
        title: "Physical Medical Fitness Certificate",
        remarks: "Hardcopy submitted at admission desk; scan not uploaded yet."
    },
    copies: {
        softcopy: null,
        hardcopy: {
            status: "SUBMITTED"
        }
    },
    previous_versions: null,
    security: {
        visibility: "PRIVATE"
    },
    lifecycle: {
        status: "ACTIVE",
        deleted_at: null,
        deleted_by: null
    },
    uploaded_by: NumberInt(1),
    uploaded_by_name: "Dev Admin",
    updated_by: null,
    preview: null,
    processing: null,
    storage_cleanup: null,
    created_at: new Date(),
    updated_at: new Date()
};

targetDb.thinkigen_documents.deleteMany({
    document_id: {
        $in: [
            studentScenarioA.document_id,
            studentScenarioB.document_id,
            studentScenarioC.document_id
        ]
    }
});

targetDb.thinkigen_documents.insertMany([
    studentScenarioA,
    studentScenarioB,
    studentScenarioC
]);
print("Inserted sample Student Documents (Scenarios A, B, and C) into thinkigen_documents.");
