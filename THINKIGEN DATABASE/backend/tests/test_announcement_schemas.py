"""
Unit tests for Announcement Pydantic Schemas.
Tests cover validation for:
  - Priority Level validation (LOW, MEDIUM, HIGH, URGENT, and default to MEDIUM)
  - Venue field validation (optional string, max length 200, whitespace trimming)
  - Category to Sub-category consistency (matching CK_announcement_sub_category)
  - Registration URL HTTPS validation (matching CK_announcement_registration_url)
  - Date range validation (matching CK_announcement_date_range)
  - CRUD schemas: Create, Update, Response, Feed Item
"""

import pytest
from datetime import date, datetime
from pydantic import ValidationError

from app.schemas.announcement import (
    AnnouncementType,
    AnnouncementSubCategory,
    AnnouncementStatus,
    PriorityLevel,
    AnnouncementPriority,
    AnnouncementBase,
    AnnouncementCreate,
    AnnouncementUpdate,
    AnnouncementResponse,
    AnnouncementEventFeedItem,
)


def test_announcement_base_with_venue_and_priority():
    ann = AnnouncementBase(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        announcement_type=AnnouncementType.EVENT,
        sub_category=AnnouncementSubCategory.SPORTS,
        title="Annual Inter-Branch Cricket Cup",
        description="Championship cricket match between campuses.",
        venue="Central Campus Main Sports Arena",
        priority_level=PriorityLevel.HIGH,
        registration_url="https://events.thinkigen.edu/cricket-2026",
        start_date=date(2026, 12, 10),
        end_date=date(2026, 12, 12),
        publish_at=datetime(2026, 11, 20, 9, 0, 0),
        status=AnnouncementStatus.PUBLISHED,
    )
    assert ann.venue == "Central Campus Main Sports Arena"
    assert ann.priority_level == PriorityLevel.HIGH
    assert ann.announcement_type == AnnouncementType.EVENT
    assert ann.sub_category == AnnouncementSubCategory.SPORTS
    assert ann.registration_url == "https://events.thinkigen.edu/cricket-2026"


def test_announcement_default_priority():
    # Omitting priority_level defaults to MEDIUM
    ann = AnnouncementBase(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        announcement_type=AnnouncementType.NOTICE,
        sub_category=AnnouncementSubCategory.STUDENT_INSTRUCTIONS,
        title="Term 1 Fee Payment Advisory",
        venue=None,
        publish_at=datetime(2026, 8, 1, 9, 0, 0),
        status=AnnouncementStatus.PUBLISHED,
    )
    assert ann.priority_level == PriorityLevel.MEDIUM
    assert ann.venue is None
    assert ann.sub_category == AnnouncementSubCategory.STUDENT_INSTRUCTIONS


def test_announcement_urgent_priority():
    # Urgent announcement (e.g. weather closure)
    ann = AnnouncementBase(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        announcement_type=AnnouncementType.NOTICE,
        sub_category=AnnouncementSubCategory.STUDENT_INSTRUCTIONS,
        title="Urgent: Severe Weather Campus Closure",
        priority_level=PriorityLevel.URGENT,
        publish_at=datetime(2026, 9, 1, 6, 0, 0),
        status=AnnouncementStatus.PUBLISHED,
    )
    assert ann.priority_level == PriorityLevel.URGENT
    assert ann.priority_level == AnnouncementPriority.URGENT


def test_announcement_invalid_priority():
    # Invalid priority string fails validation
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.ACADEMIC,
            sub_category=AnnouncementSubCategory.EXAMS,
            title="Exams",
            priority_level="CRITICAL",  # Invalid, only LOW, MEDIUM, HIGH, URGENT allowed
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "Input should be 'LOW', 'MEDIUM', 'HIGH' or 'URGENT'" in str(exc.value)


def test_announcement_venue_validation():
    # Empty string is converted to None
    ann = AnnouncementBase(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        announcement_type=AnnouncementType.ACADEMIC,
        sub_category=AnnouncementSubCategory.EXAMS,
        title="Mid-Term Exam Instructions",
        venue="   ",
        publish_at=datetime(2026, 9, 1, 9, 0, 0),
    )
    assert ann.venue is None

    # Venue exceeding 200 characters fails
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.EVENT,
            sub_category=AnnouncementSubCategory.CULTURAL,
            title="Cultural Gala",
            venue="A" * 201,
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "at most 200 characters" in str(exc.value) or "Venue cannot exceed 200 characters" in str(exc.value)


def test_announcement_category_subcategory_mapping():
    # Invalid: ACADEMIC cannot have SPORTS
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.ACADEMIC,
            sub_category=AnnouncementSubCategory.SPORTS,
            title="Invalid Combination",
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "is not valid for announcement type" in str(exc.value)

    # Invalid: NOTICE cannot have ALUMNI_EVENTS
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.NOTICE,
            sub_category=AnnouncementSubCategory.ALUMNI_EVENTS,
            title="Invalid Combination",
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "is not valid for announcement type" in str(exc.value)


def test_announcement_registration_url_https_check():
    # HTTP instead of HTTPS fails
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.EVENT,
            sub_category=AnnouncementSubCategory.CULTURAL,
            title="Music Fest",
            registration_url="http://insecure.events.com/rsvp",
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "Registration URL must be a valid HTTPS URL" in str(exc.value)


def test_announcement_date_range_validation():
    # end_date before start_date fails
    with pytest.raises(ValidationError) as exc:
        AnnouncementBase(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            announcement_type=AnnouncementType.EVENT,
            sub_category=AnnouncementSubCategory.SPORTS,
            title="Sports Week",
            start_date=date(2026, 10, 20),
            end_date=date(2026, 10, 15),
            publish_at=datetime(2026, 9, 1, 9, 0, 0),
        )
    assert "end_date cannot be earlier than start_date" in str(exc.value)


def test_announcement_update_and_feed_item():
    update_dto = AnnouncementUpdate(
        venue="Classrooms 201-205 & Science Wing",
        priority_level=PriorityLevel.URGENT,
        status=AnnouncementStatus.PUBLISHED,
    )
    assert update_dto.venue == "Classrooms 201-205 & Science Wing"
    assert update_dto.priority_level == PriorityLevel.URGENT
    assert update_dto.status == AnnouncementStatus.PUBLISHED

    feed = AnnouncementEventFeedItem(
        announcement_id=10,
        branch_id=1,
        announcement_type=AnnouncementType.EVENT,
        sub_category=AnnouncementSubCategory.ALUMNI_EVENTS,
        title="Alumni Gala Dinner",
        venue="Main Convention Hall",
        priority_level=PriorityLevel.HIGH,
        start_date=date(2026, 12, 24),
        end_date=date(2026, 12, 24),
        target_audience="ALL",
        status=AnnouncementStatus.PUBLISHED,
    )
    assert feed.venue == "Main Convention Hall"
    assert feed.priority_level == PriorityLevel.HIGH
    assert feed.sub_category == AnnouncementSubCategory.ALUMNI_EVENTS


def test_announcement_status_enum_allows_only_draft_published_completed():
    assert [s.value for s in AnnouncementStatus] == ["DRAFT", "PUBLISHED", "COMPLETED"]

    created = AnnouncementCreate(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        announcement_type=AnnouncementType.EVENT,
        sub_category=AnnouncementSubCategory.SPORTS,
        title="Completed Athletics Meet",
        start_date=date(2026, 11, 1),
        end_date=date(2026, 11, 2),
        publish_at=datetime(2026, 10, 20, 9, 0, 0),
        status=AnnouncementStatus.COMPLETED,
    )
    assert created.status == AnnouncementStatus.COMPLETED

    updated = AnnouncementUpdate(status=AnnouncementStatus.COMPLETED)
    assert updated.status == AnnouncementStatus.COMPLETED

    feed = AnnouncementEventFeedItem(
        announcement_id=11,
        branch_id=1,
        announcement_type=AnnouncementType.EVENT,
        sub_category=AnnouncementSubCategory.SPORTS,
        title="Completed Athletics Meet",
        target_audience="ALL",
        status=AnnouncementStatus.COMPLETED,
    )
    assert feed.status == AnnouncementStatus.COMPLETED

    with pytest.raises(ValidationError):
        AnnouncementUpdate(status="ARCHIVED")
