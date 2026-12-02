"""
Pydantic schemas for Examination Management in Thinkigen ERP.
Maps to SQL Server tables: management_schema.exam and management_schema.exam_schedule
"""

from __future__ import annotations

from datetime import date, datetime, time
from decimal import Decimal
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


class ExamScheduleStatus(str, Enum):
    SCHEDULED = "SCHEDULED"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"


def _validate_exam_schedule_invariants(
    *,
    exam_date: Optional[date],
    start_time: Optional[time],
    end_time: Optional[time],
    max_marks: Optional[Decimal],
    pass_marks: Optional[Decimal],
    evaluation_start_date: Optional[date],
    evaluation_end_date: Optional[date],
) -> None:
    if start_time is not None and end_time is not None and end_time <= start_time:
        raise ValueError("end_time must be after start_time")
    if pass_marks is not None and max_marks is not None and pass_marks > max_marks:
        raise ValueError("pass_marks cannot exceed max_marks")
    if evaluation_start_date is not None and exam_date is not None and evaluation_start_date < exam_date:
        raise ValueError("evaluation_start_date must be on or after exam_date")
    if evaluation_end_date is not None and evaluation_start_date is not None and evaluation_end_date < evaluation_start_date:
        raise ValueError("evaluation_end_date must be on or after evaluation_start_date")


class ExamScheduleBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    exam_id: int = Field(..., ge=1, description="Parent exam ID")
    school_id: int = Field(..., ge=1, description="School ID")
    branch_id: int = Field(..., ge=1, description="Campus branch ID")
    academic_year_id: int = Field(..., ge=1, description="Academic year ID")
    class_id: int = Field(..., ge=1, description="Class ID")
    section_id: int = Field(..., ge=1, description="Section ID")
    subject_id: int = Field(..., ge=1, description="Subject ID")
    teacher_id: int = Field(..., ge=1, description="Assigned subject/schedule teacher ID")
    exam_date: date = Field(..., description="Scheduled exam paper date")
    start_time: time = Field(..., description="Paper start time")
    end_time: time = Field(..., description="Paper end time")
    max_marks: Decimal = Field(..., gt=0, description="Maximum marks for this paper")
    pass_marks: Optional[Decimal] = Field(None, ge=0, description="Minimum passing marks")
    evaluation_start_date: Optional[date] = Field(None, description="Paper evaluation start date")
    evaluation_end_date: Optional[date] = Field(None, description="Paper evaluation deadline date")
    evaluated_by: Optional[int] = Field(
        None,
        ge=1,
        description="Teacher ID assigned during the evaluation stage to evaluate this subject paper for the section",
    )
    status: ExamScheduleStatus = Field(ExamScheduleStatus.SCHEDULED, description="Schedule status")
    is_active: bool = Field(True, description="Active status flag")

    @model_validator(mode="after")
    def validate_schedule_fields(self) -> "ExamScheduleBase":
        _validate_exam_schedule_invariants(
            exam_date=self.exam_date,
            start_time=self.start_time,
            end_time=self.end_time,
            max_marks=self.max_marks,
            pass_marks=self.pass_marks,
            evaluation_start_date=self.evaluation_start_date,
            evaluation_end_date=self.evaluation_end_date,
        )
        return self


class ExamScheduleCreate(ExamScheduleBase):
    pass


class ExamScheduleUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    teacher_id: Optional[int] = Field(None, ge=1)
    exam_date: Optional[date] = None
    start_time: Optional[time] = None
    end_time: Optional[time] = None
    max_marks: Optional[Decimal] = Field(None, gt=0)
    pass_marks: Optional[Decimal] = Field(None, ge=0)
    evaluation_start_date: Optional[date] = None
    evaluation_end_date: Optional[date] = None
    evaluated_by: Optional[int] = Field(
        None,
        ge=1,
        description="Teacher ID assigned during evaluation to evaluate this subject paper for the section",
    )
    status: Optional[ExamScheduleStatus] = None
    is_active: Optional[bool] = None

    @model_validator(mode="after")
    def validate_schedule_update(self) -> "ExamScheduleUpdate":
        _validate_exam_schedule_invariants(
            exam_date=self.exam_date,
            start_time=self.start_time,
            end_time=self.end_time,
            max_marks=self.max_marks,
            pass_marks=self.pass_marks,
            evaluation_start_date=self.evaluation_start_date,
            evaluation_end_date=self.evaluation_end_date,
        )
        return self


class ExamScheduleResponse(ExamScheduleBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    exam_schedule_id: int
    created_at: datetime
    created_by: int
    updated_at: datetime
    updated_by: Optional[int] = None
