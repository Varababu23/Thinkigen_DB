"""
Unit tests for Management Staff Master Profile Pydantic Schemas.
Tests validation, branch scoping (trust-wide vs branch), all 19 roles,
date ordering, email/phone formatting, and update models.
"""

from datetime import date, datetime, timezone
import pytest
from pydantic import ValidationError

from app.schemas.management_staff import (
    ManagementRole,
    ManagementStaffStatus,
    Gender,
    ManagementStaffCreate,
    ManagementStaffUpdate,
    ManagementStaffResponse,
)


def test_valid_super_admin_trust_wide_creation():
    """Verify trust-wide executive role with branch_id = None is valid."""
    data = {
        "user_id": 1,
        "school_id": 1,
        "branch_id": None,
        "role_name": "SUPER_ADMIN",
        "employee_code": "MGT-2026-001",
        "first_name": "Rajesh",
        "middle_name": "Kumar",
        "last_name": "Varma",
        "designation": "Chief Systems Administrator",
        "department": "Information Technology",
        "email_address": "MGT_1201@SchoolName.EDU",
        "mobile_number": "+91 98450 11001",
        "gender": "MALE",
        "date_of_birth": date(1980, 5, 12),
        "date_of_joining": date(2018, 6, 1),
        "qualification": "M.Tech, B.Tech Computer Science",
        "office_room_number": "Admin Block Tech-01",
        "status": "ACTIVE",
    }
    staff = ManagementStaffCreate(**data)
    assert staff.school_id == 1
    assert staff.branch_id is None
    assert staff.role_name == ManagementRole.SUPER_ADMIN
    assert staff.employee_code == "MGT-2026-001"
    assert staff.first_name == "Rajesh"
    assert staff.email_address == "mgt_1201@schoolname.edu"  # Lowercased
    assert staff.status == ManagementStaffStatus.ACTIVE
    assert staff.is_active is True


def test_valid_campus_principal_creation():
    """Verify branch-level leadership role with branch_id integer is valid."""
    data = {
        "user_id": 3,
        "school_id": 1,
        "branch_id": 1,
        "role_name": "PRINCIPAL",
        "employee_code": "MGT-2026-003",
        "first_name": "Anand",
        "last_name": "Sharma",
        "designation": "Senior Principal",
        "department": "Academic Administration",
        "email_address": "mgt_1203@schoolname.edu",
        "mobile_number": "+91 98450 11003",
        "office_room_number": "Principal Cabin P-01",
    }
    staff = ManagementStaffCreate(**data)
    assert staff.branch_id == 1
    assert staff.role_name == ManagementRole.PRINCIPAL
    assert staff.designation == "Senior Principal"


def test_all_19_management_roles_accepted():
    """Verify that all 19 defined management roles are accepted by the schema."""
    expected_roles = [
        "SUPER_ADMIN",
        "CHAIRMAN",
        "DIRECTOR",
        "TRUSTEE",
        "PRINCIPAL",
        "VICE_PRINCIPAL",
        "BRANCH_HEAD",
        "ACADEMIC_COORDINATOR",
        "EXAM_CONTROLLER",
        "ADMISSION_COUNSELOR",
        "ADMIN_OFFICER",
        "GRIEVANCE_OFFICER",
        "FINANCE_OFFICER",
        "HR_ADMIN",
        "LIBRARIAN",
        "TRANSPORT_MANAGER",
        "TRANSPORT_STAFF",
        "SPORTS_OFFICER",
        "FACILITIES_MANAGER",
        "IT_ADMIN",
    ]
    assert len(expected_roles) == 20
    assert len(ManagementRole) == 20

    for role_code in expected_roles:
        payload = {
            "school_id": 1,
            "role_name": role_code,
            "employee_code": f"EMP-{role_code}",
            "first_name": "Staff",
            "last_name": "Member",
            "designation": f"Official {role_code}",
        }
        staff = ManagementStaffCreate(**payload)
        assert staff.role_name.value == role_code


def test_invalid_role_rejected():
    """Verify that an undefined role raises ValidationError."""
    payload = {
        "school_id": 1,
        "role_name": "INVALID_ROLE_XYZ",
        "employee_code": "EMP-001",
        "first_name": "Invalid",
        "designation": "Test",
    }
    with pytest.raises(ValidationError) as exc_info:
        ManagementStaffCreate(**payload)
    assert "role_name" in str(exc_info.value)


def test_phone_number_cleaning_and_validation():
    """Test mobile and emergency contact phone digit length rules."""
    base_data = {
        "school_id": 1,
        "role_name": "ADMIN_OFFICER",
        "employee_code": "MGT-PHONE",
        "first_name": "Suresh",
        "designation": "Officer",
        "mobile_number": " +91 98450-11002 ",
        "emergency_contact": "080-23456789",
    }
    staff = ManagementStaffCreate(**base_data)
    assert staff.mobile_number == "+91 98450-11002"
    assert staff.emergency_contact == "080-23456789"

    # Too short phone
    with pytest.raises(ValidationError) as exc_info:
        ManagementStaffCreate(**{**base_data, "mobile_number": "123"})
    assert "Phone number must contain between 7 and 15 digits" in str(exc_info.value)


def test_email_cleaning_and_validation():
    """Test email formatting and malformed email rejection."""
    base_data = {
        "school_id": 1,
        "role_name": "FINANCE_OFFICER",
        "employee_code": "MGT-FIN",
        "first_name": "Lakshmi",
        "designation": "CFO",
    }
    # Valid
    staff = ManagementStaffCreate(**{**base_data, "email_address": " FINANCE@SCHOOL.ORG "})
    assert staff.email_address == "finance@school.org"

    # Invalid
    with pytest.raises(ValidationError) as exc_info:
        ManagementStaffCreate(**{**base_data, "email_address": "not-an-email"})
    assert "Invalid email address format" in str(exc_info.value)


def test_date_of_joining_before_birth_rejected():
    """Verify joining date cannot precede date of birth."""
    payload = {
        "school_id": 1,
        "role_name": "LIBRARIAN",
        "employee_code": "MGT-LIB",
        "first_name": "Omkar",
        "designation": "Librarian",
        "date_of_birth": date(2000, 1, 1),
        "date_of_joining": date(1995, 1, 1),
    }
    with pytest.raises(ValidationError) as exc_info:
        ManagementStaffCreate(**payload)
    assert "date_of_joining must be strictly after date_of_birth" in str(exc_info.value)


def test_management_staff_update_partial():
    """Verify partial updates allow updating specific fields."""
    update = ManagementStaffUpdate(
        designation="Executive Principal & Academic Director",
        office_room_number="Admin Suite 101",
        mobile_number="+91 98450 99999",
        status=ManagementStaffStatus.ON_LEAVE,
    )
    dump = update.model_dump(exclude_unset=True)
    assert dump == {
        "designation": "Executive Principal & Academic Director",
        "office_room_number": "Admin Suite 101",
        "mobile_number": "+91 98450 99999",
        "status": ManagementStaffStatus.ON_LEAVE,
    }
    assert "first_name" not in dump


def test_management_staff_response_from_attributes():
    """Verify conversion to response schema with audit fields."""
    now = datetime.now(timezone.utc)
    mock_db_row = {
        "management_staff_id": 1,
        "user_id": 1,
        "school_id": 1,
        "branch_id": None,
        "role_name": ManagementRole.SUPER_ADMIN,
        "employee_code": "MGT-2026-001",
        "first_name": "Rajesh",
        "middle_name": "Kumar",
        "last_name": "Varma",
        "designation": "Chief Systems Administrator",
        "department": "Information Technology",
        "email_address": "mgt_1201@schoolname.edu",
        "mobile_number": "+91 98450 11001",
        "emergency_contact": None,
        "gender": Gender.MALE,
        "date_of_birth": date(1980, 5, 12),
        "date_of_joining": date(2018, 6, 1),
        "qualification": "M.Tech",
        "address_line_1": "Campus Quarters",
        "city": "Bengaluru",
        "state": "Karnataka",
        "postal_code": "560001",
        "office_room_number": "Tech-01",
        "status": ManagementStaffStatus.ACTIVE,
        "is_active": True,
        "created_at": now,
        "created_by": 1,
        "updated_at": now,
        "updated_by": None,
    }
    resp = ManagementStaffResponse.model_validate(mock_db_row)
    assert resp.management_staff_id == 1
    assert resp.user_id == 1
    assert resp.created_at == now
