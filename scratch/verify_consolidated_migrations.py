import re
from pathlib import Path

def test_consolidated_migrations():
    repo_root = Path(__file__).resolve().parent.parent / "THINKIGEN DATABASE"
    mig_dir = repo_root / "database" / "migrations"
    rb_dir = mig_dir / "rollback"
    arch_mig_dir = mig_dir / "archive" / "incremental_028_to_038"
    arch_rb_dir = rb_dir / "archive" / "incremental_028_to_038"
    full_schema_path = repo_root / "database" / "scripts" / "001_THINKIGEN_SSMS_FULL_SCHEMA.sql"
    run_all_path = mig_dir / "000_run_all.sql"

    print(f"Checking repo at: {repo_root}")

    # 1. Check active migration files
    active_migs = sorted([f.name for f in mig_dir.glob("*.sql")])
    print(f"Active migration count: {len(active_migs)}")
    assert len(active_migs) == 28, f"Expected 28 active migration files, found {len(active_migs)}: {active_migs}"
    assert active_migs[0] == "000_run_all.sql"
    assert active_migs[1] == "001_schemas.sql"
    assert active_migs[-1] == "027_teacher_attendance.sql"

    # Ensure no 028-038 in active mig_dir
    orphans = [name for name in active_migs if re.match(r"^0(2[89]|3[0-8])_", name)]
    assert len(orphans) == 0, f"Found orphan delta migrations in active dir: {orphans}"

    # 2. Check archived files
    archived_migs = sorted([f.name for f in arch_mig_dir.glob("*.sql")])
    print(f"Archived migration count: {len(archived_migs)}")
    assert len(archived_migs) == 11, f"Expected 11 archived migrations, found {len(archived_migs)}"

    archived_rbs = sorted([f.name for f in arch_rb_dir.glob("*.sql")])
    print(f"Archived rollback count: {len(archived_rbs)}")
    assert len(archived_rbs) == 11, f"Expected 11 archived rollbacks, found {len(archived_rbs)}"

    # 3. Check 000_run_all.sql
    run_all_content = run_all_path.read_text(encoding="utf-8")
    for num in range(28, 39):
        assert f"0{num}_" not in run_all_content, f"000_run_all.sql still references migration 0{num}"
    for num in range(1, 28):
        prefix = f"00{num}" if num < 10 else f"0{num}"
        assert f"{prefix}_" in run_all_content, f"000_run_all.sql missing migration {prefix}"

    # 4. Check 001_THINKIGEN_SSMS_FULL_SCHEMA.sql
    schema_content = full_schema_path.read_text(encoding="utf-8")
    expected_elements = [
        "management_schema.subject_department",
        "subject_department_id",
        "registration_step",
        "registration_status",
        "registration_completed_at",
        "identification_marks",
        "temporary_address_line_1",
        "permanent_address_line_1",
        "student_schema.student_medical",
        "effective_from",
        "effective_to",
        "room_number",
        "capacity",
        "current_stage",
        "stage_updated_at",
        "evaluation_start_date",
        "evaluation_end_date",
        "management_schema.vw_exam_stage_details",
        "isbn",
        "publisher",
        "publication_year",
        "location",
        "venue",
        "priority_level",
    ]

    for elem in expected_elements:
        assert elem in schema_content, f"Consolidated full schema missing key element: {elem}"

    print("ALL CONSOLIDATION INTEGRITY CHECKS PASSED SUCCESSFULLY!")

if __name__ == "__main__":
    test_consolidated_migrations()
