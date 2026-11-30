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

    print("\n2. Checking 3-letter role prefix patterns for management staff (users 1..21)...")
    expected_prefixes = {
        1: ("adm_1201@schoolname.edu", "ADM-0001", "SUPER_ADMIN"),
        2: ("adm_1202@schoolname.edu", "ADM-0002", "ADMIN_OFFICER"),
        3: ("prn_1203@schoolname.edu", "PRN-0001", "PRINCIPAL"),
        4: ("prn_1204@schoolname.edu", "PRN-0002", "PRINCIPAL"),
        5: ("vpr_1205@schoolname.edu", "VPR-0001", "VICE_PRINCIPAL"),
        6: ("trn_1206@schoolname.edu", "TRN-0001", "TRANSPORT_MANAGER"),
        7: ("trn_1207@schoolname.edu", "TRN-0002", "TRANSPORT_MANAGER"),
        8: ("trn_1208@schoolname.edu", "TRN-0003", "TRANSPORT_MANAGER"),
        9: ("trn_1209@schoolname.edu", "TRN-0004", "TRANSPORT_MANAGER"),
        10: ("trn_1210@schoolname.edu", "TRN-0005", "TRANSPORT_MANAGER"),
        11: ("trn_1211@schoolname.edu", "TRN-0006", "TRANSPORT_MANAGER"),
        12: ("trn_1212@schoolname.edu", "TRN-0007", "TRANSPORT_MANAGER"),
        13: ("trn_1213@schoolname.edu", "TRN-0008", "TRANSPORT_MANAGER"),
        14: ("trn_1214@schoolname.edu", "TRN-0009", "TRANSPORT_MANAGER"),
        15: ("fin_1215@schoolname.edu", "FIN-0001", "FINANCE_OFFICER"),
        16: ("fin_1216@schoolname.edu", "FIN-0002", "FINANCE_OFFICER"),
        17: ("fin_1217@schoolname.edu", "FIN-0003", "FINANCE_OFFICER"),
        18: ("lib_1218@schoolname.edu", "LIB-0001", "LIBRARIAN"),
        19: ("lib_1219@schoolname.edu", "LIB-0002", "LIBRARIAN"),
        20: ("lib_1220@schoolname.edu", "LIB-0003", "LIBRARIAN"),
        21: ("lib_1221@schoolname.edu", "LIB-0004", "LIBRARIAN"),
    }

    # Verify script 056 contains all expected email and code pairs
    for uid, (email, code, role) in expected_prefixes.items():
        assert email in content_056, f"Script 056 missing email {email}"
        assert code in content_056, f"Script 056 missing code {code}"
    print("   [PASS] Script 056 has all 21 standardized emails and employee codes.")

    # Verify script 055 contains all expected email and code pairs
    for uid, (email, code, role) in expected_prefixes.items():
        assert email in content_055, f"Script 055 missing email {email}"
        assert code in content_055, f"Script 055 missing code {code}"
    print("   [PASS] Script 055 has all 21 standardized emails and employee codes.")

    # Verify script 002 V22 contains all expected email and code pairs
    for uid, (email, code, role) in expected_prefixes.items():
        assert email in content_002, f"Script 002 missing email {email}"
        assert code in content_002, f"Script 002 missing code {code}"
    print("   [PASS] Script 002 has all 21 standardized emails and employee codes.")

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
    print("   [PASS] 1:1 user-to-domain email parity assertions strictly present.")

    print("\n========================================================")
    print("ALL MOCK DATA MAPPING INTEGRITY CHECKS PASSED (100% OK)!")
    print("========================================================")

if __name__ == "__main__":
    test_mock_data_consistency()
