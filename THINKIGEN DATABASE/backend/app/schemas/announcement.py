"""
Pydantic schemas for School & Branch Announcements in Thinkigen ERP.
Maps to SQL Server table: management_schema.announcement
"""

from __future__ import annotations

from datetime import date, datetime
from enum import Enum
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict, field_validator, model_validator


class AnnouncementType(str, Enum):
    EVENT = "EVENT"
    ACADEMIC = "ACADEMIC"
    NOTICE = "NOTICE"


class AnnouncementSubCategory(str, Enum):
    # ACADEMIC
    EXAMS = "EXAMS"
    SYLLABUS = "SYLLABUS"
    TIMETABLE = "TIMETABLE"
    # NOTICE
    STUDENT_INSTRUCTIONS = "STUDENT_INSTRUCTIONS"
    OTHER = "OTHER"
    # EVENT
    SPORTS = "SPORTS"
    CULTURAL = "CULTURAL"
    ALUMNI_EVENTS = "ALUMNI_EVENTS"


class AnnouncementStatus(str, Enum):
    DRAFT = "DRAFT"         # Planned for future dates (not yet sent)
    PUBLISHED = "PUBLISHED" # Sent and active
    COMPLETED = "COMPLETED" # Deadline completed


class PriorityLevel(str, Enum):
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    URGENT = "URGENT"


AnnouncementPriority = PriorityLevel


VALID_SUB_CATEGORIES = {
    AnnouncementType.ACADEMIC: {
        AnnouncementSubCategory.EXAMS,
        AnnouncementSubCategory.SYLLABUS,
        AnnouncementSubCategory.TIMETABLE,
    },
    AnnouncementType.NOTICE: {
        AnnouncementSubCategory.STUDENT_INSTRUCTIONS,
        AnnouncementSubCategory.OTHER,
    },
    AnnouncementType.EVENT: {
        AnnouncementSubCategory.SPORTS,
        AnnouncementSubCategory.CULTURAL,
        AnnouncementSubCategory.ALUMNI_EVENTS,
    },
}


class AnnouncementBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="Tenant school ID")
    branch_id: int = Field(..., ge=1, description="Campus branch ID")
    academic_year_id: int = Field(..., ge=1, description="Academic year ID")
    announcement_type: AnnouncementType = Field(..., description="High-level category: EVENT, ACADEMIC, or NOTICE")
    sub_category: AnnouncementSubCategory = Field(
        AnnouncementSubCategory.STUDENT_INSTRUCTIONS,
        description="Sub-category strictly mapped to announcement_type"
    )
    title: str = Field(..., min_length=2, max_length=200, description="Announcement title")
    description: Optional[str] = Field(None, description="Body content / details")
    target_audience: str = Field("ALL", max_length=100, description="Target audience (ALL, STUDENTS, TEACHERS, PARENTS)")
    venue: Optional[str] = Field(None, max_length=200, description="Physical venue or assembly hall location")
    priority_level: PriorityLevel = Field(
        PriorityLevel.MEDIUM,
        description="Urgency / importance priority level (LOW, MEDIUM, HIGH, URGENT)"
    )
    registration_url: Optional[str] = Field(None, max_length=2048, description="HTTPS registration or RSVP URL")
    start_date: Optional[date] = Field(None, description="Event or activity start date")
    end_date: Optional[date] = Field(None, description="Event or activity end date")
    publish_at: datetime = Field(..., description="Visibility release timestamp in UTC")
    status: AnnouncementStatus = Field(AnnouncementStatus.DRAFT, description="Publishing lifecycle status")

    @field_validator("venue")
    @classmethod
    def validate_venue(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if len(cleaned) > 200:
            raise ValueError("Venue cannot exceed 200 characters")
        return cleaned

    @field_validator("registration_url")
    @classmethod
    def validate_registration_url(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if not cleaned.startswith("https://"):
            raise ValueError("Registration URL must be a valid HTTPS URL (starting with https://)")
        return cleaned

    @model_validator(mode="after")
    def validate_category_and_dates(self) -> AnnouncementBase:
        # 1. Enforce category to sub-category mapping (mirrors CK_announcement_sub_category)
        allowed = VALID_SUB_CATEGORIES.get(self.announcement_type, set())
        if self.sub_category not in allowed:
            allowed_names = ", ".join(s.value for s in allowed)
            raise ValueError(
                f"Sub-category '{self.sub_category.value}' is not valid for announcement type "
                f"'{self.announcement_type.value}'. Allowed: [{allowed_names}]"
            )

        # 2. Enforce date range (mirrors CK_announcement_date_range)
        if self.start_date and self.end_date:
            if self.end_date < self.start_date:
                raise ValueError("end_date cannot be earlier than start_date")

        return self


class AnnouncementCreate(AnnouncementBase):
    pass


class AnnouncementUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    announcement_type: Optional[AnnouncementType] = None
    sub_category: Optional[AnnouncementSubCategory] = None
    title: Optional[str] = Field(None, min_length=2, max_length=200)
    description: Optional[str] = None
    target_audience: Optional[str] = Field(None, max_length=100)
    venue: Optional[str] = Field(None, max_length=200)
    priority_level: Optional[PriorityLevel] = None
    registration_url: Optional[str] = Field(None, max_length=2048)
    start_date: Optional[date] = None
    end_date: Optional[date] = None
    publish_at: Optional[datetime] = None
    status: Optional[AnnouncementStatus] = None
    is_active: Optional[bool] = None

    @field_validator("venue")
    @classmethod
    def validate_venue(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if len(cleaned) > 200:
            raise ValueError("Venue cannot exceed 200 characters")
        return cleaned

    @field_validator("registration_url")
    @classmethod
    def validate_registration_url(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if not cleaned.startswith("https://"):
            raise ValueError("Registration URL must be a valid HTTPS URL (starting with https://)")
        return cleaned

    @model_validator(mode="after")
    def validate_update(self) -> AnnouncementUpdate:
        if self.announcement_type and self.sub_category:
            allowed = VALID_SUB_CATEGORIES.get(self.announcement_type, set())
            if self.sub_category not in allowed:
                allowed_names = ", ".join(s.value for s in allowed)
                raise ValueError(
                    f"Sub-category '{self.sub_category.value}' is not valid for announcement type "
                    f"'{self.announcement_type.value}'. Allowed: [{allowed_names}]"
                )
        if self.start_date and self.end_date:
            if self.end_date < self.start_date:
                raise ValueError("end_date cannot be earlier than start_date")
        return self


class AnnouncementResponse(AnnouncementBase):
    announcement_id: int = Field(..., ge=1, description="Primary key identifier")
    is_active: bool = Field(True, description="Active status")
    created_at: datetime
    created_by: int
    updated_at: datetime
    updated_by: Optional[int] = None


class AnnouncementEventFeedItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    announcement_id: int
    branch_id: int
    announcement_type: AnnouncementType
    sub_category: AnnouncementSubCategory
    title: str
    venue: Optional[str] = None
    priority_level: PriorityLevel = PriorityLevel.MEDIUM
    start_date: Optional[date] = None
    end_date: Optional[date] = None
    target_audience: str
    status: AnnouncementStatus
