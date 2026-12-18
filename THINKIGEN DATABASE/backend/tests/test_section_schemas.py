"""
Unit tests for Section Pydantic schemas.
Verifies room_number, capacity bounds, and room utilization view models.
"""

from datetime import datetime
import pytest
from pydantic import ValidationError

from app.schemas.section import (
    SectionBase,
    SectionCreate,
    SectionUpdate,
    SectionResponse,
    SectionRoomUtilizationView,
)


def test_section_create_with_defaults():
    section = SectionCreate(
        school_id=1,
        branch_id=1,
        class_id=1,
        section_name="A",
    )
    assert section.school_id == 1
    assert section.branch_id == 1
    assert section.class_id == 1
    assert section.section_name == "A"
    assert section.room_number is None
    assert section.capacity == 40
    assert section.is_active is True


def test_section_create_with_room_and_capacity():
    section = SectionCreate(
        school_id=1,
        branch_id=1,
        class_id=6,
        section_name="A",
        room_number="201",
        capacity=35,
    )
    assert section.room_number == "201"
    assert section.capacity == 35


def test_section_create_with_room_202():
    section = SectionCreate(
        school_id=1,
        branch_id=1,
        class_id=6,
        section_name="B",
        room_number="202",
        capacity=45,
    )
    assert section.room_number == "202"
    assert section.capacity == 45


def test_section_capacity_zero_or_negative_invalid():
    with pytest.raises(ValidationError):
        SectionCreate(
            school_id=1,
            branch_id=1,
            class_id=1,
            section_name="A",
            capacity=0,
        )

    with pytest.raises(ValidationError):
        SectionCreate(
            school_id=1,
            branch_id=1,
            class_id=1,
            section_name="A",
            capacity=-5,
        )


def test_section_capacity_exceeding_max_invalid():
    with pytest.raises(ValidationError):
        SectionCreate(
            school_id=1,
            branch_id=1,
            class_id=1,
            section_name="A",
            capacity=151,
        )


def test_section_school_or_branch_id_invalid():
    with pytest.raises(ValidationError):
        SectionCreate(
            school_id=0,
            branch_id=1,
            class_id=1,
            section_name="A",
        )

    with pytest.raises(ValidationError):
        SectionCreate(
            school_id=1,
            branch_id=0,
            class_id=1,
            section_name="A",
        )


def test_section_update_partial():
    update = SectionUpdate(
        room_number="201",
        capacity=50,
    )
    assert update.room_number == "201"
    assert update.capacity == 50
    assert update.section_name is None


def test_section_response_serialization():
    payload = {
        "section_id": 11,
        "school_id": 1,
        "branch_id": 1,
        "class_id": 6,
        "section_name": "A",
        "room_number": "201",
        "capacity": 40,
        "is_active": True,
        "created_at": datetime(2026, 4, 1, 8, 0, 0),
        "created_by": 1,
        "updated_at": datetime(2026, 4, 1, 8, 0, 0),
        "updated_by": None,
    }
    response = SectionResponse(**payload)
    assert response.section_id == 11
    assert response.room_number == "201"
    assert response.capacity == 40


def test_section_room_utilization_view():
    view = SectionRoomUtilizationView(
        section_id=11,
        school_id=1,
        branch_id=1,
        class_id=6,
        class_name="Class 6",
        section_name="A",
        room_number="201",
        capacity=40,
        enrolled_students=10,
        available_seats=30,
        utilization_pct=25.0,
    )
    assert view.room_number == "201"
    assert view.enrolled_students == 10
    assert view.available_seats == 30
    assert view.utilization_pct == 25.0
