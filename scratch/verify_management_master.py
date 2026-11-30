"""
Verification script for Management Master Profile Table implementation.
Checks:
1. Presence of management_schema.management_staff in 003_management.sql
2. Presence in 001_THINKIGEN_SSMS_FULL_SCHEMA.sql
3. Standalone script 055_create_and_seed_management_master.sql
4. Dev seed and mock data updates
5. All 19 roles present across check constraints and schemas
"""

from pathlib import Path
import re

def verify_all():
    repo_root = Path(__file__).resolve().parent.parent / "THINKIGEN DATABASE"
    print(f"Verifying repository at: {repo_root}")

    # 1. Check 003_management.sql
    m003_path = repo_root / "database" / "migrations" / "003_management.sql"
    m003_sql = m003_path.read_text(encoding="utf-8")
    assert "management_schema.management_staff" in m003_sql, "management_staff missing in 003_management.sql"
    assert "CK_management_staff_role" in m003_sql, "CK_management_staff_role missing in 003_management.sql"
    assert "PK_management_staff" in m003_sql, "PK_management_staff missing in 003_management.sql"

    # 2. Check 001_THINKIGEN_SSMS_FULL_SCHEMA.sql
    full_schema_path = repo_root / "database" / "scripts" / "001_THINKIGEN_SSMS_FULL_SCHEMA.sql"
    full_sql = full_schema_path.read_text(encoding="utf-8")
    assert "management_schema.management_staff" in full_sql, "management_staff missing in 001_THINKIGEN_SSMS_FULL_SCHEMA.sql"

    # 3. Check standalone script 055
    s055_path = repo_root / "database" / "scripts" / "055_create_and_seed_management_master.sql"
    assert s055_path.exists(), "055_create_and_seed_management_master.sql does not exist"
    s055_sql = s055_path.read_text(encoding="utf-8")
    assert "management_schema.management_staff" in s055_sql, "management_staff missing in 055"

    # 4. Check dev_seed and mock data
    dev_seed_path = repo_root / "database" / "seeds" / "001_dev_seed.sql"
    dev_seed_sql = dev_seed_path.read_text(encoding="utf-8")
    assert "management_schema.management_staff" in dev_seed_sql, "management_staff missing in 001_dev_seed.sql"

    mock_data_path = repo_root / "database" / "seeds" / "002_THINKIGEN_REALISTIC_MOCK_DATA_V22.sql"
    mock_data_sql = mock_data_path.read_text(encoding="utf-8")
    assert "management_schema.management_staff" in mock_data_sql, "management_staff missing in 002_THINKIGEN_REALISTIC_MOCK_DATA_V22.sql"
    assert "MGT-0001" in mock_data_sql, "MGT-0001 missing in mock data"
    assert "MGT-0021" in mock_data_sql, "MGT-0021 missing in mock data"

    # 5. Check 19 roles in SQL check constraint
    expected_roles = [
        "SUPER_ADMIN", "CHAIRMAN", "DIRECTOR", "TRUSTEE",
        "PRINCIPAL", "VICE_PRINCIPAL", "BRANCH_HEAD",
        "ACADEMIC_COORDINATOR", "EXAM_CONTROLLER", "ADMISSION_COUNSELOR",
        "ADMIN_OFFICER", "GRIEVANCE_OFFICER", "FINANCE_OFFICER",
        "HR_ADMIN", "LIBRARIAN", "TRANSPORT_MANAGER",
        "SPORTS_OFFICER", "FACILITIES_MANAGER", "IT_ADMIN"
    ]
    for role in expected_roles:
        assert f"N'{role}'" in m003_sql, f"Role {role} missing in 003_management.sql"
        assert f"N'{role}'" in s055_sql, f"Role {role} missing in 055 script"

    print("ALL MANAGEMENT MASTER INTEGRITY VERIFICATIONS PASSED!")

if __name__ == "__main__":
    verify_all()
