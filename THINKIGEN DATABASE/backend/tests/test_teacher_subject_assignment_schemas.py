"""
Unit tests for Teacher Subject Assignment Pydantic schemas.
Verifies date constraints, validation logic, and UI view models for
the screen "Class/Section - Assign Subject Teacher".
"""

from datetime import date, datetime
import pytest
from pydantic import ValidationError

from app.schemas.teacher_subject_assignment import (
    AssignmentLifecycleStatus,
    TeacherSubjectAssignmentBase,
    TeacherSubjectAssignmentCreate,
    TeacherSubjectAssignmentUpdate,
    TeacherSubjectAssignmentResponse,
    ClassSectionSubjectTeacherView,
)


def test_valid_teacher_subject_assignment_create():
    payload = {
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "section_id": 1,
        "class_subject_id": 1,
        "subject_id": 1,
        "teacher_id": 1,
        "effective_from": date(2026, 4, 1),
        "effective_to": date(2027, 3, 31),
        "is_active": True,
    }
    assignment = TeacherSubjectAssignmentCreate(**payload)
    assert assignment.school_id == 1
    assert assignment.effective_from == date(2026, 4, 1)
    assert assignment.effective_to == date(2027, 3, 31)
    assert assignment.is_active is True


def test_valid_ongoing_assignment_null_effective_to():
    payload = {
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "section_id": 1,
        "class_subject_id": 1,
        "subject_id": 1,
        "teacher_id": 1,
        "effective_from": date(2026, 4, 1),
        "effective_to": None,
    }
    assignment = TeacherSubjectAssignmentCreate(**payload)
    assert assignment.effective_to is None


def test_same_day_assignment():
    payload = {
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "section_id": 1,
        "class_subject_id": 1,
        "subject_id": 1,
        "teacher_id": 1,
        "effective_from": date(2026, 4, 1),
        "effective_to": date(2026, 4, 1),
    }
    assignment = TeacherSubjectAssignmentCreate(**payload)
    assert assignment.effective_from == assignment.effective_to


def test_invalid_date_order_effective_to_before_from():
    payload = {
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "section_id": 1,
        "class_subject_id": 1,
        "subject_id": 1,
        "teacher_id": 1,
        "effective_from": date(2026, 9, 1),
        "effective_to": date(2026, 8, 31),
    }
    with pytest.raises(ValidationError) as exc_info:
        TeacherSubjectAssignmentCreate(**payload)
    assert "effective_to must be on or after effective_from" in str(exc_info.value)


def test_update_schema_date_order_validation():
    # Invalid: effective_to before effective_from
    with pytest.raises(ValidationError) as exc_info:
        TeacherSubjectAssignmentUpdate(
            effective_from=date(2026, 10, 1),
            effective_to=date(2026, 9, 30),
        )
    assert "effective_to must be on or after effective_from" in str(exc_info.value)

    # Valid update
    update = TeacherSubjectAssignmentUpdate(
        effective_from=date(2026, 10, 1),
        effective_to=date(2026, 12, 31),
        is_active=False,
    )
    assert update.effective_from == date(2026, 10, 1)
    assert update.is_active is False


def test_response_schema_attributes():
    payload = {
        "teacher_subject_assignment_id": 101,
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "section_id": 1,
        "class_subject_id": 1,
        "subject_id": 1,
        "teacher_id": 5,
        "effective_from": date(2026, 4, 1),
        "effective_to": date(2027, 3, 31),
        "is_active": True,
        "created_at": datetime(2026, 4, 1, 9, 0, 0),
        "created_by": 1,
        "updated_at": datetime(2026, 4, 1, 9, 0, 0),
        "updated_by": None,
    }
    response = TeacherSubjectAssignmentResponse(**payload)
    assert response.teacher_subject_assignment_id == 101
    assert response.created_by == 1


def test_class_section_subject_teacher_view():
    view_data = {
        "class_id": 1,
        "class_name": "Class 1",
        "section_id": 1,
        "section_name": "A",
        "subject_id": 1,
        "subject_code": "ENG-01",
        "subject_name": "English",
        "teacher_id": 1,
        "employee_code": "EMP-001",
        "teacher_code": "EMP-001",
        "teacher_full_name": "Aarav Sharma",
        "designation": "English Teacher",
        "effective_from": date(2026, 4, 1),
        "effective_to": date(2027, 3, 31),
        "is_active": True,
        "assignment_status": AssignmentLifecycleStatus.CURRENT_ACTIVE,
    }
    view = ClassSectionSubjectTeacherView(**view_data)
    assert view.class_name == "Class 1"
    assert view.section_name == "A"
    assert view.subject_code == "ENG-01"
    assert view.assignment_status == AssignmentLifecycleStatus.CURRENT_ACTIVE
