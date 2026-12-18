"""
Pydantic schemas for Section master in Thinkigen ERP.
Maps to SQL Server table: management_schema.section
"""

from __future__ import annotations

from datetime import datetime
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict, field_validator


def _clean_optional_string(v: Optional[str]) -> Optional[str]:
    if v is None:
        return None
    s = v.strip()
    return s if s else None


class SectionBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="School tenant ID")
    branch_id: int = Field(..., ge=1, description="Branch campus ID")
    class_id: int = Field(..., ge=1, description="Associated school class ID")
    section_name: str = Field(..., min_length=1, max_length=50, description="Section identifier (e.g., 'A', 'B')")
    room_number: Optional[str] = Field(None, max_length=50, description="Physical homeroom/classroom number (e.g., '201', '202')")
    capacity: int = Field(40, ge=1, le=150, description="Maximum student seating capacity")
    is_active: bool = Field(True, description="Active status flag")

    @field_validator("section_name", mode="before")
    @classmethod
    def clean_section_name(cls, v: str) -> str:
        if isinstance(v, str):
            v = v.strip()
            if not v:
                raise ValueError("section_name cannot be empty or whitespace")
        return v

    @field_validator("room_number", mode="before")
    @classmethod
    def clean_room_number(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_string(v)


class SectionCreate(SectionBase):
    pass


class SectionUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: Optional[int] = Field(None, ge=1)
    branch_id: Optional[int] = Field(None, ge=1)
    class_id: Optional[int] = Field(None, ge=1)
    section_name: Optional[str] = Field(None, min_length=1, max_length=50)
    room_number: Optional[str] = Field(None, max_length=50)
    capacity: Optional[int] = Field(None, ge=1, le=150)
    is_active: Optional[bool] = None

    @field_validator("section_name", mode="before")
    @classmethod
    def clean_section_name(cls, v: Optional[str]) -> Optional[str]:
        if v is not None and isinstance(v, str):
            v = v.strip()
            if not v:
                raise ValueError("section_name cannot be empty or whitespace")
        return v

    @field_validator("room_number", mode="before")
    @classmethod
    def clean_room_number(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_string(v)


class SectionResponse(SectionBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    section_id: int
    created_at: datetime
    created_by: Optional[int] = None
    updated_at: datetime
    updated_by: Optional[int] = None


class SectionRoomUtilizationView(BaseModel):
    """
    Reporting and administrative presentation model for section room occupancy.
    """
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    section_id: int
    school_id: int
    branch_id: int
    class_id: int
    class_name: str
    section_name: str
    room_number: Optional[str] = None
    capacity: int = 40
    enrolled_students: int = 0
    available_seats: int = 40
    utilization_pct: float = 0.0
    is_active: bool = True
