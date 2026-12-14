"""Unit tests for Institutional Department master schemas (management_schema.department)."""

from datetime import datetime, timezone
import pytest
from pydantic import ValidationError

from app.schemas.department import (
    DepartmentCreate,
    DepartmentUpdate,
    DepartmentResponse,
)


def test_department_code_normalizes_to_uppercase():
    dept = DepartmentCreate(
        school_id=1,
        branch_id=1,
        role_department_code="  b1-adm  ",
        role_department_name=" General Administration ",
        role=" MANAGEMENT ",
    )
    assert dept.role_department_code == "B1-ADM"
    assert dept.role_department_name == "General Administration"
    assert dept.role == "MANAGEMENT"
    assert dept.is_active is True


def test_trust_wide_department_allows_null_branch():
    dept = DepartmentCreate(
        school_id=1,
        branch_id=None,
        role_department_code="S1-IT",
        role_department_name="Information Technology",
        role="SUPER_ADMIN",
    )
    assert dept.branch_id is None
    assert dept.role_department_code == "S1-IT"


def test_department_rejects_short_or_blank_fields():
    with pytest.raises(ValidationError):
        DepartmentCreate(
            school_id=1,
            branch_id=1,
            role_department_code="A",
            role_department_name="Test",
            role="MANAGEMENT",
        )

    with pytest.raises(ValidationError):
        DepartmentCreate(
            school_id=1,
            branch_id=1,
            role_department_code="B1-FIN",
            role_department_name="   ",
            role="FINANCE",
        )


def test_department_update_and_response():
    upd = DepartmentUpdate(role_department_name="  Library Services  ")
    assert upd.role_department_name == "Library Services"
    assert upd.role is None

    now = datetime.now(timezone.utc)
    resp = DepartmentResponse(
        role_department_id=6,
        school_id=1,
        branch_id=1,
        role_department_code="B1-LIB",
        role_department_name="Library Services",
        role="LIBRARIAN",
        is_active=True,
        created_at=now,
        created_by=1,
        updated_at=now,
        updated_by=1,
    )
    assert resp.role_department_id == 6
    assert resp.role_department_code == "B1-LIB"
