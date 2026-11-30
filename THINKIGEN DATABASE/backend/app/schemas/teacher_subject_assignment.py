"""
Pydantic schemas for Teacher Subject Assignment in Thinkigen ERP.
Maps to SQL Server table: teachers_schema.teacher_subject_assignment
Screen: "Class/Section - Assign Subject Teacher"
"""

from __future__ import annotations

from datetime import date, datetime
from enum import Enum
from typing import Optional
from pydantic import BaseModel, Field, model_validator, ConfigDict


class AssignmentLifecycleStatus(str, Enum):
    CURRENT_ACTIVE = "CURRENT ACTIVE"
    UPCOMING_SCHEDULED = "UPCOMING SCHEDULED"
    COMPLETED_HISTORICAL = "COMPLETED / HISTORICAL"
    INACTIVE = "INACTIVE"


class TeacherSubjectAssignmentBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="School ID")
    branch_id: int = Field(..., ge=1, description="Campus branch ID")
    academic_year_id: int = Field(..., ge=1, description="Academic year ID")
    class_id: int = Field(..., ge=1, description="Class ID")
    section_id: int = Field(..., ge=1, description="Section ID")
    class_subject_id: int = Field(..., ge=1, description="Class-subject mapping ID")
    subject_id: int = Field(..., ge=1, description="Subject ID")
    teacher_id: int = Field(..., ge=1, description="Assigned teacher ID")
    effective_from: date = Field(..., description="Date assignment becomes effective")
    effective_to: Optional[date] = Field(None, description="Date assignment terminates (NULL if ongoing)")
    is_active: bool = Field(True, description="Active status flag")

    @model_validator(mode="after")
    def validate_effective_date_order(self) -> "TeacherSubjectAssignmentBase":
        if self.effective_to is not None and self.effective_to < self.effective_from:
            raise ValueError("effective_to must be on or after effective_from")
        return self


class TeacherSubjectAssignmentCreate(TeacherSubjectAssignmentBase):
    pass


class TeacherSubjectAssignmentUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    teacher_id: Optional[int] = Field(None, ge=1)
    effective_from: Optional[date] = None
    effective_to: Optional[date] = None
    is_active: Optional[bool] = None

    @model_validator(mode="after")
    def validate_effective_date_order(self) -> "TeacherSubjectAssignmentUpdate":
        if self.effective_from is not None and self.effective_to is not None:
            if self.effective_to < self.effective_from:
                raise ValueError("effective_to must be on or after effective_from")
        return self


class TeacherSubjectAssignmentResponse(TeacherSubjectAssignmentBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    teacher_subject_assignment_id: int
    created_at: datetime
    created_by: int
    updated_at: datetime
    updated_by: Optional[int] = None


class ClassSectionSubjectTeacherView(BaseModel):
    """
    Representation for UI screen: "Class/Section - Assign Subject Teacher"
    """
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    class_id: int
    class_name: str
    section_id: int
    section_name: str
    subject_id: int
    subject_code: str
    subject_name: str
    teacher_id: Optional[int] = None
    employee_code: Optional[str] = None
    teacher_code: Optional[str] = None
    teacher_full_name: Optional[str] = None
    designation: Optional[str] = None
    effective_from: Optional[date] = None
    effective_to: Optional[date] = None
    is_active: bool = False
    assignment_status: AssignmentLifecycleStatus = AssignmentLifecycleStatus.INACTIVE
