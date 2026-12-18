/*
    Live Integration Test: test_student_admin_documents_integration.js
    Target: MongoDB collection thinkigen_documents
    Tests:
      1. Scenario A: Student document with BOTH softcopy (AVAILABLE) and hardcopy (SUBMITTED)
      2. Scenario B: Student document with softcopy ONLY (AVAILABLE + NOT_SUBMITTED)
      3. Scenario C: Student document with hardcopy ONLY (softcopy: null + SUBMITTED), including multiple nulls
      4. Rejection (Error 121): Both copies unavailable (softcopy: null + NOT_SUBMITTED)
      5. Rejection (Error 121): Both copies unavailable (softcopy.status: "MISSING" + NOT_SUBMITTED)
      6. Rejection (Error 121): Additional fields disallowed inside hardcopy (e.g., remarks, verified)
      7. Independent copy update: updating hardcopy preserves softcopy; updating softcopy preserves hardcopy
      8. Uniqueness (Error 11000): Duplicate copies.softcopy.storage object_key rejected
      9. Scope lock: Non-student documents with copies rejected (Error 121); non-student top-level file+storage works unchanged
*/

const coll = db.thinkigen_documents;

print("========================================================================");
print("Running Live Integration Tests: Student Copies (Softcopy & Hardcopy)");
print("========================================================================");

let testsPassed = 0;

function assert(condition, message) {
    if (condition) {
        print("  [PASS] " + message);
        testsPassed++;
    } else {
        print("  [FAIL] " + message);
        throw new Error("Assertion failed: " + message);
    }
}

coll.deleteMany({ document_id: { $regex: "^DOC-TEST-ADM-" } });

try {
    // 1. Scenario A: Both softcopy and hardcopy available
    coll.insertOne({
        document_id: "DOC-TEST-ADM-SCEN-A",
        document_no: "TC-2026-9001",
        tenant: { school_id: NumberLong(1), branch_id: NumberLong(1), academic_year_id: NumberLong(1) },
        academic_scope: { class_id: NumberInt(1), section_id: null },
        owner: { entity_type: "STUDENT", entity_id: NumberLong(5001) },
        classification: { category: "STUDENT_DOCUMENT", sub_category: "TRANSFER_CERTIFICATE", attachment_type: "CERTIFICATE" },
        details: { title: "Transfer Certificate", remarks: "Uploaded via Admin Documents" },
        copies: {
            softcopy: {
                status: "AVAILABLE",
                file: {
                    original_name: "tc.pdf",
                    extension: "pdf",
                    mime_type: "application/pdf",
                    size_bytes: NumberLong(102400),
                    checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
                },
                storage: {
                    provider: "AWS_S3",
                    bucket: "thinkigen-private-documents",
                    object_key: "school/1/students/5001/DOC-TEST-ADM-SCEN-A/tc.pdf",
                    version_id: null
                }
            },
            hardcopy: { status: "SUBMITTED" }
        },
        previous_versions: [],
        security: { visibility: "PRIVATE" },
        lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
        uploaded_by: NumberLong(1),
        uploaded_by_name: "System Admin",
        updated_by: null,
        created_at: new Date(),
        updated_at: new Date()
    });
    assert(coll.findOne({ document_id: "DOC-TEST-ADM-SCEN-A" }) !== null, "Test 1 (Scenario A): Student doc with both softcopy & hardcopy inserted.");

    // 2. Scenario B: Softcopy only (hardcopy NOT_SUBMITTED)
    coll.insertOne({
        document_id: "DOC-TEST-ADM-SCEN-B",
        document_no: "BC-2026-9002",
        tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: null },
        academic_scope: null,
        owner: { entity_type: "STUDENT", entity_id: NumberInt(5001) },
        classification: { category: "STUDENT_DOCUMENT", sub_category: "BIRTH_CERTIFICATE", attachment_type: "CERTIFICATE" },
        details: "Digital birth certificate uploaded.",
        copies: {
            softcopy: {
                status: "AVAILABLE",
                file: {
                    original_name: "birth_cert.pdf",
                    extension: ".pdf",
                    mime_type: "application/pdf",
                    size_bytes: NumberLong(204800),
                    checksum_sha256: "cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce"
                },
                storage: {
                    provider: "AWS_S3",
                    bucket: "thinkigen-private-documents",
                    object_key: "school/1/students/5001/DOC-TEST-ADM-SCEN-B/birth_cert.pdf",
                    version_id: "v1-etag"
                }
            },
            hardcopy: { status: "NOT_SUBMITTED" }
        },
        previous_versions: null,
        security: { visibility: "PRIVATE" },
        lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
        uploaded_by: NumberInt(1),
        uploaded_by_name: "System Admin",
        updated_by: NumberInt(1),
        created_at: new Date(),
        updated_at: new Date()
    });
    assert(coll.findOne({ document_id: "DOC-TEST-ADM-SCEN-B" }).copies.hardcopy.status === "NOT_SUBMITTED", "Test 2 (Scenario B): Student doc with softcopy-only inserted.");

    // 3. Scenario C: Hardcopy only (two distinct records with softcopy: null -> partial unique index must NOT collide)
    ["DOC-TEST-ADM-SCEN-C1", "DOC-TEST-ADM-SCEN-C2"].forEach((docId) => {
        coll.insertOne({
            document_id: docId,
            tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5002) },
            classification: { category: "STUDENT_DOCUMENT", sub_category: "MEDICAL_CERTIFICATE", attachment_type: "SUPPORTING_DOCUMENT" },
            copies: {
                softcopy: null,
                hardcopy: { status: "SUBMITTED" }
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    });
    assert(coll.countDocuments({ document_id: { $in: ["DOC-TEST-ADM-SCEN-C1", "DOC-TEST-ADM-SCEN-C2"] } }) === 2, "Test 3 (Scenario C): Multiple hardcopy-only Student docs (softcopy: null) inserted without E11000 conflict.");

    // 4. Reject both copies unavailable (softcopy: null + hardcopy: NOT_SUBMITTED)
    let bothNullRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-01",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5001) },
            classification: { category: "STUDENT_DOCUMENT", attachment_type: "CERTIFICATE" },
            copies: { softcopy: null, hardcopy: { status: "NOT_SUBMITTED" } },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { bothNullRejected = (e.code === 121); }
    assert(bothNullRejected, "Test 4: Both copies unavailable (softcopy=null, hardcopy=NOT_SUBMITTED) rejected with Error 121.");

    // 5. Reject both copies unavailable (softcopy.status: "MISSING" + hardcopy: NOT_SUBMITTED)
    let missingSoftRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-02",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5001) },
            classification: { category: "STUDENT_DOCUMENT", attachment_type: "CERTIFICATE" },
            copies: {
                softcopy: {
                    status: "MISSING",
                    file: {
                        original_name: "a.pdf", extension: "pdf", mime_type: "application/pdf",
                        size_bytes: NumberInt(10), checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
                    },
                    storage: { provider: "AWS_S3", bucket: "b", object_key: "k-missing" }
                },
                hardcopy: { status: "NOT_SUBMITTED" }
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { missingSoftRejected = (e.code === 121); }
    assert(missingSoftRejected, "Test 5: Unavailable softcopy (MISSING) + NOT_SUBMITTED hardcopy rejected with Error 121.");

    // 6. Reject extra fields on hardcopy (e.g. verified / remarks)
    let extraHardcopyRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-03",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5001) },
            classification: { category: "STUDENT_DOCUMENT", attachment_type: "CERTIFICATE" },
            copies: {
                softcopy: null,
                hardcopy: { status: "SUBMITTED", remarks: "should fail" }
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { extraHardcopyRejected = (e.code === 121); }
    assert(extraHardcopyRejected, "Test 6: Extra field inside copies.hardcopy rejected with Error 121.");

    // 7. Independent updates preserve the untouched copy
    coll.updateOne(
        { document_id: "DOC-TEST-ADM-SCEN-B" },
        { $set: { "copies.hardcopy.status": "SUBMITTED", updated_at: new Date() } }
    );
    const updatedB = coll.findOne({ document_id: "DOC-TEST-ADM-SCEN-B" });
    assert(updatedB.copies.hardcopy.status === "SUBMITTED" && updatedB.copies.softcopy.status === "AVAILABLE", "Test 7a: Updating hardcopy status preserves copies.softcopy.");

    coll.updateOne(
        { document_id: "DOC-TEST-ADM-SCEN-C1" },
        {
            $set: {
                "copies.softcopy": {
                    status: "AVAILABLE",
                    file: {
                        original_name: "med.pdf", extension: "pdf", mime_type: "application/pdf",
                        size_bytes: NumberLong(4096), checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
                    },
                    storage: {
                        provider: "AWS_S3", bucket: "thinkigen-private-documents",
                        object_key: "school/1/students/5002/DOC-TEST-ADM-SCEN-C1/med.pdf", version_id: null
                    }
                },
                updated_at: new Date()
            }
        }
    );
    const updatedC1 = coll.findOne({ document_id: "DOC-TEST-ADM-SCEN-C1" });
    assert(updatedC1.copies.softcopy.status === "AVAILABLE" && updatedC1.copies.hardcopy.status === "SUBMITTED", "Test 7b: Adding softcopy later preserves copies.hardcopy.");

    // 8. Duplicate Student S3 object_key rejected (Error 11000)
    let dupStudentS3Rejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-04",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5003) },
            classification: { category: "STUDENT_DOCUMENT", attachment_type: "CERTIFICATE" },
            copies: {
                softcopy: {
                    status: "AVAILABLE",
                    file: {
                        original_name: "tc.pdf", extension: "pdf", mime_type: "application/pdf",
                        size_bytes: NumberInt(100), checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
                    },
                    storage: {
                        provider: "AWS_S3", bucket: "thinkigen-private-documents",
                        object_key: "school/1/students/5001/DOC-TEST-ADM-SCEN-A/tc.pdf", version_id: null
                    }
                },
                hardcopy: { status: "NOT_SUBMITTED" }
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { dupStudentS3Rejected = (e.code === 11000); }
    assert(dupStudentS3Rejected, "Test 8: Duplicate copies.softcopy.storage key rejected by partial unique index.");

    // 9. Non-student workflow remains intact (top-level file + storage works, copies rejected)
    coll.insertOne({
        document_id: "DOC-TEST-ADM-NONSTU-01",
        tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: null },
        owner: { entity_type: "ANNOUNCEMENT", entity_id: NumberInt(9001) },
        classification: { category: "ANNOUNCEMENT", attachment_type: "ATTACHMENT" },
        file: {
            original_name: "circular.pdf", extension: "pdf", mime_type: "application/pdf",
            size_bytes: NumberLong(12345), checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        },
        storage: {
            provider: "AWS_S3", bucket: "thinkigen-private-documents",
            object_key: "school/1/announcements/9001/circular.pdf", version_id: null
        },
        security: { visibility: "PUBLIC" },
        lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
        uploaded_by: NumberInt(1),
        created_at: new Date(),
        updated_at: new Date()
    });
    assert(coll.findOne({ document_id: "DOC-TEST-ADM-NONSTU-01" }) !== null, "Test 9a: Non-student (ANNOUNCEMENT) top-level file+storage works unchanged.");

    let nonStudentCopiesRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-05",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "HOMEWORK", entity_id: NumberInt(9002) },
            classification: { category: "HOMEWORK", attachment_type: "ATTACHMENT" },
            file: {
                original_name: "hw.pdf", extension: "pdf", mime_type: "application/pdf",
                size_bytes: NumberInt(100), checksum_sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
            },
            storage: { provider: "AWS_S3", bucket: "b", object_key: "hw/1.pdf" },
            copies: { softcopy: null, hardcopy: { status: "SUBMITTED" } },
            security: { visibility: "RESTRICTED" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { nonStudentCopiesRejected = (e.code === 121); }
    assert(nonStudentCopiesRejected, "Test 9b: Non-student record cannot use copies (Error 121).");

    // 10. Pending Student upload via POST /admin/me/document (UPLOADING + PROCESSING + NOT_SUBMITTED, no checksum)
    coll.insertOne({
        document_id: "DOC-TEST-ADM-PENDING-01",
        tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
        owner: { entity_type: "STUDENT", entity_id: NumberInt(5004) },
        classification: { category: "STUDENT_DOCUMENT", sub_category: "AADHAAR", attachment_type: "SUPPORTING_DOCUMENT" },
        copies: {
            softcopy: {
                status: "PROCESSING",
                file: {
                    original_name: "aadhaar.pdf",
                    extension: "pdf",
                    mime_type: "application/pdf",
                    size_bytes: NumberInt(51200)
                },
                storage: {
                    provider: "AWS_S3",
                    bucket: "thinkigen-private-documents",
                    object_key: "school/1/students/5004/DOC-TEST-ADM-PENDING-01/aadhaar.pdf",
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
    assert(coll.findOne({ document_id: "DOC-TEST-ADM-PENDING-01" }) !== null, "Test 10a: Pending upload (UPLOADING + PROCESSING + NOT_SUBMITTED, no checksum_sha256) accepted.");

    // Transition pending upload to completed upload (ACTIVE + AVAILABLE) with valid SHA-256
    coll.updateOne(
        { document_id: "DOC-TEST-ADM-PENDING-01" },
        {
            $set: {
                "lifecycle.status": "ACTIVE",
                "copies.softcopy.status": "AVAILABLE",
                "copies.softcopy.file.checksum_sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                updated_at: new Date()
            }
        }
    );
    const completedPending = coll.findOne({ document_id: "DOC-TEST-ADM-PENDING-01" });
    assert(completedPending.lifecycle.status === "ACTIVE" && completedPending.copies.softcopy.status === "AVAILABLE", "Test 10b: Completed upload (ACTIVE + AVAILABLE + valid SHA-256) accepted.");

    // Reject invalid checksum_sha256 format when supplied
    let invalidChecksumRejected = false;
    try {
        coll.updateOne(
            { document_id: "DOC-TEST-ADM-PENDING-01" },
            { $set: { "copies.softcopy.file.checksum_sha256": "bad-checksum-value" } }
        );
    } catch (e) { invalidChecksumRejected = (e.code === 121); }
    assert(invalidChecksumRejected, "Test 10c: Invalid checksum_sha256 rejected with Error 121.");

    // Reject invalid state mismatch (ACTIVE + PROCESSING + NOT_SUBMITTED)
    let activeProcessingRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-06",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "STUDENT", entity_id: NumberInt(5005) },
            classification: { category: "STUDENT_DOCUMENT", attachment_type: "CERTIFICATE" },
            copies: {
                softcopy: {
                    status: "PROCESSING",
                    file: { original_name: "x.pdf", extension: "pdf", mime_type: "application/pdf", size_bytes: NumberInt(100) },
                    storage: { provider: "AWS_S3", bucket: "b", object_key: "k-active-proc" }
                },
                hardcopy: { status: "NOT_SUBMITTED" }
            },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { activeProcessingRejected = (e.code === 121); }
    assert(activeProcessingRejected, "Test 10d: Invalid ACTIVE + PROCESSING + NOT_SUBMITTED rejected with Error 121.");

    // 11. Role-specific staff profile documents (ADMIN, MANAGEMENT, FINANCE, TRANSPORT, PRINCIPAL, VICE_PRINCIPAL, LIBRARY) + mismatch checks
    [
        { et: "ADMIN", cat: "ADMIN_DOCUMENT", id: 2, key: "school/1/branches/1/admins/2/DOC-TEST-ADM-ROLE-1/id.pdf" },
        { et: "MANAGEMENT", cat: "MANAGEMENT_DOCUMENT", id: 1, key: "school/1/branches/1/management/1/DOC-TEST-ADM-ROLE-2/letter.pdf" },
        { et: "FINANCE", cat: "FINANCE_DOCUMENT", id: 7, key: "school/1/branches/1/finance/7/DOC-TEST-ADM-ROLE-3/cert.pdf" },
        { et: "TRANSPORT", cat: "TRANSPORT_DOCUMENT", id: 15, key: "school/1/branches/1/transport/15/DOC-TEST-ADM-ROLE-4/license.pdf" },
        { et: "PRINCIPAL", cat: "PRINCIPAL_DOCUMENT", id: 3, key: "school/1/branches/1/principals/3/DOC-TEST-ADM-ROLE-5/order.pdf" },
        { et: "VICE_PRINCIPAL", cat: "VICE_PRINCIPAL_DOCUMENT", id: 5, key: "school/1/branches/1/vice-principals/5/DOC-TEST-ADM-ROLE-6/order.pdf" },
        { et: "LIBRARY", cat: "LIBRARY_DOCUMENT", id: 10, key: "school/1/branches/1/library/10/DOC-TEST-ADM-ROLE-7/cert.pdf" }
    ].forEach((tc, idx) => {
        const docId = "DOC-TEST-ADM-ROLE-" + (idx + 1);
        coll.insertOne({
            document_id: docId,
            tenant: { school_id: NumberInt(1), branch_id: NumberInt(1), academic_year_id: NumberInt(1) },
            owner: { entity_type: tc.et, entity_id: NumberInt(tc.id) },
            classification: { category: tc.cat, sub_category: "PROFILE_ID", attachment_type: "CERTIFICATE" },
            file: {
                original_name: "profile_doc.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(24576),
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
        assert(coll.findOne({ document_id: docId }) !== null, "Test 11" + String.fromCharCode(97 + idx) + ": " + tc.et + " / " + tc.cat + " profile document inserted.");
    });

    let mismatchedRoleRejected = false;
    try {
        coll.insertOne({
            document_id: "DOC-TEST-ADM-ERR-07",
            tenant: { school_id: NumberInt(1) },
            owner: { entity_type: "FINANCE", entity_id: NumberInt(15) },
            classification: { category: "ADMIN_DOCUMENT", attachment_type: "CERTIFICATE" },
            file: { original_name: "bad.pdf", extension: "pdf", mime_type: "application/pdf", size_bytes: NumberInt(100) },
            storage: { provider: "AWS_S3", bucket: "b", object_key: "school/1/k-mismatch" },
            security: { visibility: "PRIVATE" },
            lifecycle: { status: "ACTIVE", deleted_at: null, deleted_by: null },
            uploaded_by: NumberInt(1),
            created_at: new Date(),
            updated_at: new Date()
        });
    } catch (e) { mismatchedRoleRejected = (e.code === 121); }
    assert(mismatchedRoleRejected, "Test 11e: Mismatched role/category (FINANCE + ADMIN_DOCUMENT) rejected with Error 121.");

    coll.deleteMany({ document_id: { $regex: "^DOC-TEST-ADM-" } });
    assert(coll.countDocuments({ document_id: { $regex: "^DOC-TEST-ADM-" } }) === 0, "Test 12: Cleanup completed.");

    print("========================================================================");
    print("ALL " + testsPassed + " STUDENT COPIES INTEGRATION TESTS PASSED!");
    print("========================================================================");
} catch (err) {
    coll.deleteMany({ document_id: { $regex: "^DOC-TEST-ADM-" } });
    throw err;
}
