"""
Validation script to check all mock data mappings and 3-letter email standardization.
Verifies consistency across:
- database/scripts/056_realign_management_and_users_mock_data.sql
- database/scripts/055_create_and_seed_management_master.sql
- database/seeds/002_THINKIGEN_REALISTIC_MOCK_DATA_V22.sql
"""

import re
from pathlib import Path

def test_mock_data_consistency():
    base_dir = Path(__file__).resolve().parent.parent
    
    file_056 = base_dir / "database" / "scripts" / "056_realign_management_and_users_mock_data.sql"
    file_055 = base_dir / "database" / "scripts" / "055_create_and_seed_management_master.sql"
    file_002 = base_dir / "database" / "seeds" / "002_THINKIGEN_REALISTIC_MOCK_DATA_V22.sql"
    file_transport = base_dir / "database" / "scripts" / "upgrade_transport_and_seed_mock_data.sql"
    
    assert file_056.exists(), f"Missing file {file_056}"
    assert file_055.exists(), f"Missing file {file_055}"
    assert file_002.exists(), f"Missing file {file_002}"
    assert file_transport.exists(), f"Missing file {file_transport}"
    
    content_056 = file_056.read_text(encoding="utf-8")
    content_055 = file_055.read_text(encoding="utf-8")
    content_002 = file_002.read_text(encoding="utf-8")
    content_transport = file_transport.read_text(encoding="utf-8")
    
    print("1. Checking for zero occurrences of legacy 'mgt_12' and 'applicant.' emails...")
    for name, content in [("056", content_056), ("055", content_055), ("002", content_002), ("transport", content_transport)]:
        matches = re.findall(r"mgt_12\d\d", content)
        assert len(matches) == 0, f"Found legacy mgt_12 in {name}: {matches}"
        applicant_matches = re.findall(r"applicant\.[a-z]+@", content)
        assert len(applicant_matches) == 0, f"Found applicant email in {name}: {applicant_matches}"
    print("   [PASS] 0 legacy 'mgt_12' and 0 'applicant.' occurrences found across all scripts.")

    print("\n2. Checking 3-letter role prefix patterns & staff classification (users 1..22)...")
    expected_management_prefixes = {
        1: ("adm_1201@schoolname.edu", "ADM-0001", "SUPER_ADMIN"),
        2: ("adm_1202@schoolname.edu", "ADM-0002", "ADMIN_OFFICER"),
        3: ("prn_1203@schoolname.edu", "PRN-0001", "PRINCIPAL"),
        4: ("prn_1204@schoolname.edu", "PRN-0002", "PRINCIPAL"),
        5: ("vpr_1205@schoolname.edu", "VPR-0001", "VICE_PRINCIPAL"),
        6: ("trn_1206@schoolname.edu", "TRN-0001", "TRANSPORT_MANAGER"),
        15: ("fin_1215@schoolname.edu", "FIN-0001", "FINANCE_OFFICER"),
        16: ("fin_1216@schoolname.edu", "FIN-0002", "FINANCE_OFFICER"),
        17: ("fin_1217@schoolname.edu", "FIN-0003", "FINANCE_OFFICER"),
        18: ("lib_1218@schoolname.edu", "LIB-0001", "LIBRARIAN"),
        19: ("lib_1219@schoolname.edu", "LIB-0002", "LIBRARIAN"),
        20: ("lib_1220@schoolname.edu", "LIB-0003", "LIBRARIAN"),
        21: ("lib_1221@schoolname.edu", "LIB-0004", "LIBRARIAN"),
        22: ("sup_1222@schoolname.edu", "SUP-0001", "SUPER_ADMIN"),
    }

    expected_transport_staff = {
        7: ("trn_1207@schoolname.edu", "Ravi Kumar", "DRIVER"),
        8: ("trn_1208@schoolname.edu", "Suresh Naidu", "DRIVER"),
        9: ("trn_1209@schoolname.edu", "Vijay Reddy", "DRIVER"),
        10: ("trn_1210@schoolname.edu", "Prakash Rao", "DRIVER"),
        11: ("trn_1211@schoolname.edu", "Mohan Rao", "ATTENDANT"),
        12: ("trn_1212@schoolname.edu", "Karthik Rao", "ATTENDANT"),
        13: ("trn_1213@schoolname.edu", "Imran Ali", "ATTENDANT"),
        14: ("trn_1214@schoolname.edu", "Anil Kumar", "ATTENDANT"),
    }

    # Verify scripts 056, 055, and 002 contain all 13 management staff profiles and NO TRN-0002..TRN-0009
    for name, content in [("056", content_056), ("055", content_055), ("002", content_002)]:
        for uid, (email, code, role) in expected_management_prefixes.items():
            assert email in content, f"Script {name} missing management email {email}"
            assert code in content, f"Script {name} missing management code {code}"
        for bad_idx in range(2, 10):
            bad_code = f"TRN-000{bad_idx}"
            assert bad_code not in content, f"Script {name} still contains misclassified code {bad_code}"
    print("   [PASS] Scripts 056, 055, and 002 have all 13 management staff records and zero TRN-0002..TRN-0009.")

    # Verify transport_schema.staff mappings for users 7..14
    for uid, (email, staff_name, staff_type) in expected_transport_staff.items():
        assert email in content_002 and email in content_056 and email in content_transport, f"Missing transport user email {email}"
        assert staff_name in content_002 and staff_name in content_transport, f"Missing transport staff {staff_name}"
        assert staff_type in content_002 and staff_type in content_transport, f"Missing transport staff_type {staff_type}"
    print("   [PASS] Drivers (7..10) and Attendants (11..14) verified in transport_schema.staff.")

    print("\n2B. Checking transport user_type classification (TRANSPORT_MANAGER vs TRANSPORT_STAFF)...")
    assert "N'trn_1206@schoolname.edu',N'TRANSPORT_MANAGER'" in content_002
    assert "N'trn_1206@schoolname.edu', N'TRANSPORT_MANAGER'" in content_transport
    assert "WHEN 6 THEN N'TRANSPORT_MANAGER'" in content_056
    for uid in range(7, 15):
        assert f"N'trn_12{uid:02d}@schoolname.edu',N'TRANSPORT_STAFF'" in content_002, f"002 missing TRANSPORT_STAFF for user {uid}"
        assert f"N'trn_12{uid:02d}@schoolname.edu', N'TRANSPORT_STAFF'" in content_transport, f"transport script missing TRANSPORT_STAFF for user {uid}"
        assert f"WHEN {uid} THEN N'TRANSPORT_STAFF'" in content_056, f"056 missing TRANSPORT_STAFF for user {uid}"
    for name, content in [("002", content_002), ("transport", content_transport)]:
        assert re.search(r"trn_12\d\d@schoolname\.edu'\s*,\s*N'TRANSPORT'", content) is None, f"Legacy N'TRANSPORT' user_type still found in {name}"
    assert re.search(r"WHEN\s+(?:6|7|8|9|10|11|12|13|14)\s+THEN\s+N'TRANSPORT'", content_056) is None, "Legacy N'TRANSPORT' user_type still found in 056"
    print("   [PASS] User 6 uses TRANSPORT_MANAGER and Users 7..14 use TRANSPORT_STAFF across 002, 056, and transport script.")

    print("\n2C. Checking MANAGEMENT & SUPER_ADMIN user_type classification (users 1..2, 22)...")
    for uid in (1, 2):
        assert f"N'adm_12{uid:02d}@schoolname.edu',N'MANAGEMENT'" in content_002, f"002 missing MANAGEMENT for user {uid}"
        assert f"WHEN {uid} THEN N'MANAGEMENT'" in content_056, f"056 missing MANAGEMENT for user {uid}"
    assert "N'sup_1222@schoolname.edu',N'SUPER_ADMIN'" in content_002, "002 missing SUPER_ADMIN for user 22"
    assert "WHEN 22 THEN N'SUPER_ADMIN'" in content_056, "056 missing SUPER_ADMIN for user 22"
    assert re.search(r"adm_12\d\d@schoolname\.edu'\s*,\s*N'ADMIN'", content_002) is None, "Legacy N'ADMIN' user_type still found in 002"
    assert re.search(r"WHEN\s+(?:1|2)\s+THEN\s+N'ADMIN'", content_056) is None, "Legacy N'ADMIN' user_type still found in 056"
    print("   [PASS] Users 1..2 use MANAGEMENT and User 22 uses SUPER_ADMIN across 002 and 056.")

    print("\n2D. Checking management_schema.department.role alignment with users.user_type...")
    for name, content in [("002", content_002), ("055", content_055), ("056", content_056)]:
        assert "N'General Administration',  N'MANAGEMENT'" in content, f"Script {name} missing MANAGEMENT role for General Administration"
        assert "N'Transportation',          N'TRANSPORT_MANAGER, TRANSPORT_STAFF'" in content, f"Script {name} missing TRANSPORT_MANAGER, TRANSPORT_STAFF for Transportation"
        assert "N'General Administration',  N'ADMIN'" not in content, f"Legacy ADMIN department role still found in {name}"
        assert "N'Transportation',          N'TRANSPORT'" not in content, f"Legacy TRANSPORT department role still found in {name}"
    assert "N'TRANSPORT_MANAGER, TRANSPORT_STAFF'" in content_transport, "transport script missing TRANSPORT_MANAGER, TRANSPORT_STAFF department role"
    print("   [PASS] management_schema.department roles align with users.user_type across 002, 055, 056, and transport script.")

    print("\n3. Checking user registration column updates and assertions...")
    assert "registration_step = N'ENROLLED'" in content_056
    assert "registration_status = N'COMPLETED'" in content_056
    assert "registration_step = N'ENROLLED'" in content_002
    assert "registration_status = N'COMPLETED'" in content_002
    print("   [PASS] User registration attributes backfilled in 056 and 002.")

    print("\n4. Checking student identification marks JSON array backfill...")
    assert "CK_student_identification_marks_json" in content_056 or "identification_marks" in content_056
    assert "identification_marks = CASE" in content_002
    print("   [PASS] Student identification marks JSON backfill present in 056 and 002.")

    print("\n5. Checking relational assertions in script 056 and script 002...")
    assert "WHERE ms.email_address <> u.email_address" in content_056
    assert "WHERE ms.email_address <> u.email_address" in content_002
    assert "WHERE t.email_address <> u.email_address" in content_056
    assert "WHERE t.email_address <> u.email_address" in content_002
    assert "JOIN transport_schema.staff ts ON ts.user_id = ms.user_id" in content_056
    assert "JOIN transport_schema.staff ts ON ts.user_id = ms.user_id" in content_002
    print("   [PASS] 1:1 user-to-domain email parity & cross-table exclusivity assertions strictly present.")

    print("\n========================================================")
    print("ALL MOCK DATA MAPPING INTEGRITY CHECKS PASSED (100% OK)!")
    print("========================================================")

if __name__ == "__main__":
    test_mock_data_consistency()
