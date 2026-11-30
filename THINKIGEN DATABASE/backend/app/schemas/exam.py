"""
Pydantic schemas for Examination Management in Thinkigen ERP.
Maps to SQL Server table: management_schema.exam
"""

from __future__ import annotations

from datetime import date, datetime
from enum import Enum
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict, model_validator


class ExamStage(str, Enum):
    CREATE_AND_CONFIGURE = "CREATE_AND_CONFIGURE"
    SCHEDULE_AND_ANNOUNCE = "SCHEDULE_AND_ANNOUNCE"
    EVALUATION = "EVALUATION"
    PUBLISHED_RESULTS = "PUBLISHED_RESULTS"

    @property
    def display_label(self) -> str:
        labels = {
            ExamStage.CREATE_AND_CONFIGURE: "1. Create and Configure",
            ExamStage.SCHEDULE_AND_ANNOUNCE: "2. Schedule and Announce",
            ExamStage.EVALUATION: "3. Evaluation",
            ExamStage.PUBLISHED_RESULTS: "4. Published Results",
        }
        return labels[self]

    @property
    def step_number(self) -> int:
        numbers = {
            ExamStage.CREATE_AND_CONFIGURE: 1,
            ExamStage.SCHEDULE_AND_ANNOUNCE: 2,
            ExamStage.EVALUATION: 3,
            ExamStage.PUBLISHED_RESULTS: 4,
        }
        return numbers[self]


class ExamStatus(str, Enum):
    DRAFT = "DRAFT"
    PUBLISHED = "PUBLISHED"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"


class ExamBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="School ID")
    branch_id: int = Field(..., ge=1, description="Campus branch ID")
    academic_year_id: int = Field(..., ge=1, description="Academic year ID")
    class_id: int = Field(..., ge=1, description="Class ID")
    section_id: int = Field(..., ge=1, description="Section ID")
    exam_name: str = Field(..., min_length=2, max_length=150, description="Display title of the examination")
    exam_category: str = Field(..., min_length=2, max_length=50, description="Category (e.g., ANNUAL, MID_TERM, PERIODIC_TEST)")
    start_date: date = Field(..., description="Exam period start date")
    end_date: date = Field(..., description="Exam period end date")
    status: ExamStatus = Field(ExamStatus.DRAFT, description="High-level operational status")
    current_stage: ExamStage = Field(ExamStage.CREATE_AND_CONFIGURE, description="Active 4-step workflow stepper stage")
    stage_updated_at: Optional[datetime] = Field(None, description="Timestamp of latest stage progression")
    is_active: bool = Field(True, description="Active status flag")

    @model_validator(mode="after")
    def validate_exam_dates(self) -> "ExamBase":
        if self.end_date < self.start_date:
            raise ValueError("end_date must be on or after start_date")
        return self


class ExamCreate(ExamBase):
    pass


class ExamUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    exam_name: Optional[str] = Field(None, min_length=2, max_length=150)
    exam_category: Optional[str] = Field(None, min_length=2, max_length=50)
    start_date: Optional[date] = None
    end_date: Optional[date] = None
    status: Optional[ExamStatus] = None
    current_stage: Optional[ExamStage] = None
    stage_updated_at: Optional[datetime] = None
    is_active: Optional[bool] = None

    @model_validator(mode="after")
    def validate_exam_dates(self) -> "ExamUpdate":
        if self.start_date is not None and self.end_date is not None:
            if self.end_date < self.start_date:
                raise ValueError("end_date must be on or after start_date")
        return self


class ExamStageTransitionRequest(BaseModel):
    """
    Administrative stage progression request (e.g., clicking 'Next' on stepper).
    """
    model_config = ConfigDict(extra="forbid")

    target_stage: ExamStage
    transition_note: Optional[str] = Field(None, max_length=500)


class ExamResponse(ExamBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    exam_id: int
    created_at: datetime
    created_by: int
    updated_at: datetime
    updated_by: Optional[int] = None


class ExamStageDetailsView(BaseModel):
    """
    UI model corresponding to management_schema.vw_exam_stage_details.
    """
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    exam_id: int
    school_id: int
    branch_id: int
    academic_year_id: int
    class_id: int
    class_name: str
    section_id: int
    section_name: str
    exam_name: str
    exam_category: str
    start_date: date
    end_date: date
    status: ExamStatus
    current_stage: ExamStage
    stage_updated_at: Optional[datetime] = None
    scheduled_papers_count: int = 0
    results_recorded_count: int = 0
    results_published_count: int = 0
    computed_stage: ExamStage = ExamStage.CREATE_AND_CONFIGURE
    is_stage_synchronized: bool = True
    is_active: bool = True
