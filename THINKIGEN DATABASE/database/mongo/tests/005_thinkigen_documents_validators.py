"""Contract checks for thinkigen_documents Mongo validator (no live Mongo required)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "collections" / "023_thinkigen_documents.js"
MIG = ROOT / "scripts" / "023_update_thinkigen_documents_teacher_leave_grievance.js"
ROL = ROOT / "scripts" / "023_rollback_thinkigen_documents_teacher_leave_grievance.js"
ADMIN_MIG = ROOT / "scripts" / "023_update_thinkigen_documents_admin_student_fields.js"
ADMIN_ROL = ROOT / "scripts" / "023_rollback_thinkigen_documents_admin_student_fields.js"
COPIES_MIG = ROOT / "scripts" / "026_migrate_thinkigen_documents_student_copies.js"
COPIES_ROL = ROOT / "scripts" / "026_rollback_thinkigen_documents_student_copies.js"
FIX_045_MIG = ROOT / "scripts" / "045_fix_thinkigen_documents_pending_upload_and_checksum.js"
FIX_046_MIG = ROOT / "scripts" / "046_add_admin_staff_roles_to_thinkigen_documents.js"


def _read(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    if not text.strip():
        raise SystemExit(f"empty file: {path}")
    return text


def test_thinkigen_documents_contract() -> None:
    src = _read(DOC)
    
    # 1. Enums in entity_type
    required_entity_types = [
        '"STUDENT"',
        '"TEACHER"',
        '"ADMIN"',
        '"MANAGEMENT"',
        '"FINANCE"',
        '"TRANSPORT"',
        '"PRINCIPAL"',
        '"VICE_PRINCIPAL"',
        '"LIBRARY"',
        '"ANNOUNCEMENT"',
        '"ASSIGNMENT"',
        '"HOMEWORK"',
        '"LEAVE"',
        '"GRIEVANCE"',
        '"COMMUNICATION"',
        '"COMMUNITY_POST"',
        '"TEACHER_LEAVE_APPLICATION"',
        '"TEACHER_GRIEVANCE"',
    ]
    for et in required_entity_types:
        if et not in src:
            raise SystemExit(f"thinkigen_documents missing entity_type: {et}")

    # 2. Enums in classification.category
    required_categories = [
        '"STUDENT_DOCUMENT"',
        '"TEACHER_DOCUMENT"',
        '"ADMIN_DOCUMENT"',
        '"MANAGEMENT_DOCUMENT"',
        '"FINANCE_DOCUMENT"',
        '"TRANSPORT_DOCUMENT"',
        '"PRINCIPAL_DOCUMENT"',
        '"VICE_PRINCIPAL_DOCUMENT"',
        '"LIBRARY_DOCUMENT"',
        '"ANNOUNCEMENT"',
        '"ASSIGNMENT"',
        '"HOMEWORK"',
        '"STUDENT_LEAVE"',
        '"GRIEVANCE"',
        '"COMMUNICATION"',
        '"COMMUNITY"',
        '"TEACHER_LEAVE"',
        '"TEACHER_GRIEVANCE"',
    ]
    for cat in required_categories:
        if cat not in src:
            raise SystemExit(f"thinkigen_documents missing category: {cat}")

    # 3. Conditional validations for teacher leave and grievance
    required_conditionals = [
        '"owner.entity_type": "TEACHER_LEAVE_APPLICATION"',
        '"classification.category": "TEACHER_LEAVE"',
        '"classification.attachment_type": "SUPPORTING_DOCUMENT"',
        '"owner.entity_type": "TEACHER_GRIEVANCE"',
        '"classification.category": "TEACHER_GRIEVANCE"',
        '"classification.attachment_type": "EVIDENCE"',
        '{ "owner.entity_type": "ADMIN", "classification.category": "ADMIN_DOCUMENT" }',
        '{ "owner.entity_type": "MANAGEMENT", "classification.category": "MANAGEMENT_DOCUMENT" }',
        '{ "owner.entity_type": "FINANCE", "classification.category": "FINANCE_DOCUMENT" }',
        '{ "owner.entity_type": "TRANSPORT", "classification.category": "TRANSPORT_DOCUMENT" }',
        '{ "owner.entity_type": "PRINCIPAL", "classification.category": "PRINCIPAL_DOCUMENT" }',
        '{ "owner.entity_type": "VICE_PRINCIPAL", "classification.category": "VICE_PRINCIPAL_DOCUMENT" }',
        '{ "owner.entity_type": "LIBRARY", "classification.category": "LIBRARY_DOCUMENT" }',
    ]
    for cond in required_conditionals:
        if cond not in src:
            raise SystemExit(f"thinkigen_documents missing conditional rule: {cond}")

    # 4. Storage provider must be AWS S3
    if '"AWS_S3"' not in src:
        raise SystemExit("thinkigen_documents missing AWS_S3 storage provider")

    # 5. Indexes must include document_id uniqueness, tenant/owner status, tenant/owner newest,
    #    partial s3 object uniqueness (non-student + student softcopy), checksums, document_no, academic_scope
    required_indexes = [
        "uq_thinkigen_documents_document_id",
        "ix_thinkigen_documents_tenant_owner_status",
        "ix_thinkigen_documents_tenant_owner_newest",
        "uq_thinkigen_documents_s3_object",
        "uq_thinkigen_documents_student_softcopy_s3_object",
        "ix_thinkigen_documents_tenant_checksum",
        "ix_thinkigen_documents_student_softcopy_checksum",
        "ix_thinkigen_documents_tenant_document_no",
        "ix_thinkigen_documents_academic_scope",
    ]
    for idx in required_indexes:
        if idx not in src:
            raise SystemExit(f"thinkigen_documents missing index: {idx}")

    # 6. Admin / Student Documents fields and Student Softcopy/Hardcopy copies structure
    required_admin_tokens = [
        "document_no:",
        "details:",
        "previous_versions:",
        "uploaded_by_name:",
        "copies:",
        'enum: ["AVAILABLE", "MISSING", "PROCESSING", "FAILED"]',
        'enum: ["SUBMITTED", "NOT_SUBMITTED"]',
        '"copies.softcopy.status": "AVAILABLE"',
        '"copies.hardcopy.status": "SUBMITTED"',
        '"storage.object_key": { $type: "string" }',
        '"copies.softcopy.storage.object_key": { $type: "string" }',
        'required: ["provider", "bucket", "object_key"]',
        'version_id: {\n                                bsonType: ["string", "null"]',
        '"lifecycle.status": "UPLOADING"',
        '"copies.softcopy.status": "PROCESSING"',
        '"copies.hardcopy.status": "NOT_SUBMITTED"',
        '"lifecycle.status": "ACTIVE"',
        'pattern: "^[a-fA-F0-9]{64}$"',
    ]
    for token in required_admin_tokens:
        if token not in src:
            raise SystemExit(f"thinkigen_documents missing required Admin/Student contract token: {token}")

    # 7. checksum_sha256 must NOT appear inside any file.required array and must allow null or SHA-256 hex
    if '"size_bytes",\n                            "checksum_sha256"' in src or '"size_bytes",\n                                                    "checksum_sha256"' in src:
        raise SystemExit("thinkigen_documents must NOT require checksum_sha256 in root or nested file schemas")
    if src.count('pattern: "^[a-fA-F0-9]{64}$"') != 2:
        raise SystemExit("thinkigen_documents must validate checksum_sha256 format in both root file and nested softcopy.file")


def test_migration_and_rollback_scripts() -> None:
    mig_src = _read(MIG)
    rol_src = _read(ROL)
    admin_mig_src = _read(ADMIN_MIG)
    admin_rol_src = _read(ADMIN_ROL)
    copies_mig_src = _read(COPIES_MIG)
    copies_rol_src = _read(COPIES_ROL)

    if "TEACHER_LEAVE_APPLICATION" not in mig_src or "TEACHER_GRIEVANCE" not in mig_src:
        raise SystemExit("Migration script missing new teacher entity types")

    if "TEACHER_LEAVE_APPLICATION" in rol_src or "TEACHER_GRIEVANCE" in rol_src:
        raise SystemExit("Rollback script must NOT contain teacher leave or grievance in active validator")

    for field in ("document_no:", "details:", "previous_versions:", "uploaded_by_name:"):
        if field not in admin_mig_src:
            raise SystemExit(f"Admin/Student migration script missing field: {field}")
        if field in admin_rol_src:
            raise SystemExit(f"Admin/Student rollback script must NOT contain field: {field}")

    for token in (
        "copies:",
        "uq_thinkigen_documents_student_softcopy_s3_object",
        "ix_thinkigen_documents_student_softcopy_checksum",
        '"copies.hardcopy.status": "SUBMITTED"',
    ):
        if token not in copies_mig_src:
            raise SystemExit(f"Student copies migration script missing token: {token}")

    if "uq_thinkigen_documents_student_softcopy_s3_object" not in copies_rol_src:
        raise SystemExit("Student copies rollback script missing softcopy index cleanup")

    fix_045_src = _read(FIX_045_MIG)
    for token in (
        'collMod: COLLECTION_NAME',
        '"lifecycle.status": "UPLOADING"',
        '"copies.softcopy.status": "PROCESSING"',
        '"copies.hardcopy.status": "NOT_SUBMITTED"',
        'pattern: "^[a-fA-F0-9]{64}$"',
    ):
        if token not in fix_045_src:
            raise SystemExit(f"045 fix script missing token: {token}")

    fix_046_src = _read(FIX_046_MIG)
    for token in (
        'collMod: COLLECTION_NAME',
        '"ADMIN"',
        '"ADMIN_DOCUMENT"',
        '"MANAGEMENT"',
        '"MANAGEMENT_DOCUMENT"',
        '"FINANCE"',
        '"FINANCE_DOCUMENT"',
        '"TRANSPORT"',
        '"TRANSPORT_DOCUMENT"',
        '"PRINCIPAL"',
        '"PRINCIPAL_DOCUMENT"',
        '"VICE_PRINCIPAL"',
        '"VICE_PRINCIPAL_DOCUMENT"',
        '"LIBRARY"',
        '"LIBRARY_DOCUMENT"',
    ):
        if token not in fix_046_src:
            raise SystemExit(f"046 migration script missing token: {token}")


if __name__ == "__main__":
    test_thinkigen_documents_contract()
    test_migration_and_rollback_scripts()
    print("005_thinkigen_documents_validators: PASS")
