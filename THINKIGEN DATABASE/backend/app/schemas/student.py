"""
Pydantic schemas for student profile management in Thinkigen ERP.
Enforces business rules such as maximum of 2 identification marks.
"""

from typing import Optional, List
from datetime import date, datetime
from pydantic import BaseModel, Field, field_validator, ConfigDict


class StudentBase(BaseModel):
    admission_number: str = Field(..., max_length=50)
    roll_number: Optional[str] = Field(None, max_length=30)
    first_name: str = Field(..., min_length=1, max_length=100)
    middle_name: Optional[str] = Field(None, max_length=100)
    last_name: Optional[str] = Field(None, max_length=100)
    date_of_birth: date
    gender: str = Field(..., max_length=30)
    blood_group: Optional[str] = Field(None, max_length=10)
    nationality: Optional[str] = Field(None, max_length=100)
    mother_tongue: Optional[str] = Field(None, max_length=100)
    religion: Optional[str] = Field(None, max_length=100)
    student_category: Optional[str] = Field(None, max_length=100)
    residency_type: str = Field(default="DAY_SCHOLAR", max_length=20)
    admission_date: date
    student_status: str = Field(default="ACTIVE", max_length=30)
    mobile_number: Optional[str] = Field(None, max_length=20)
    email_address: Optional[str] = Field(None, max_length=254)
    temporary_address_line_1: Optional[str] = Field(None, max_length=200, description="Temporary / current address line 1")
    permanent_address_line_1: Optional[str] = Field(None, max_length=200, description="Permanent address line 1")
    landmark: Optional[str] = Field(None, max_length=150)
    city: Optional[str] = Field(None, max_length=100)
    district: Optional[str] = Field(None, max_length=100)
    state: Optional[str] = Field(None, max_length=100)
    postal_code: Optional[str] = Field(None, max_length=20)
    country: Optional[str] = Field(None, max_length=100)
    identification_marks: Optional[List[str]] = Field(
        None,
        description="Stores up to two student identification marks in JSON format",
        max_length=2
    )

    @field_validator("identification_marks")
    @classmethod
    def validate_max_two_identification_marks(cls, v: Optional[List[str]]) -> Optional[List[str]]:
        if v is not None:
            if len(v) > 2:
                raise ValueError("A student can have a maximum of 2 identification marks")
            # Filter and strip empty marks
            cleaned = [mark.strip() for mark in v if mark and mark.strip()]
            if len(cleaned) > 2:
                raise ValueError("A student can have a maximum of 2 identification marks")
            return cleaned
        return v


class StudentCreate(StudentBase):
    school_id: int = Field(..., ge=1)
    branch_id: int = Field(..., ge=1)
    role_department_id: Optional[int] = Field(None, ge=1)
    academic_year_id: int = Field(..., ge=1)
    class_id: int = Field(..., ge=1)
    section_id: int = Field(..., ge=1)
    user_id: Optional[int] = Field(None, ge=1)


class StudentUpdate(BaseModel):
    temporary_address_line_1: Optional[str] = Field(None, max_length=200)
    permanent_address_line_1: Optional[str] = Field(None, max_length=200)
    landmark: Optional[str] = Field(None, max_length=150)
    city: Optional[str] = Field(None, max_length=100)
    district: Optional[str] = Field(None, max_length=100)
    state: Optional[str] = Field(None, max_length=100)
    postal_code: Optional[str] = Field(None, max_length=20)
    country: Optional[str] = Field(None, max_length=100)
    mobile_number: Optional[str] = Field(None, max_length=20)
    email_address: Optional[str] = Field(None, max_length=254)
    identification_marks: Optional[List[str]] = Field(
        None,
        description="Stores up to two student identification marks",
        max_length=2
    )

    @field_validator("identification_marks")
    @classmethod
    def validate_max_two_identification_marks(cls, v: Optional[List[str]]) -> Optional[List[str]]:
        if v is not None:
            if len(v) > 2:
                raise ValueError("A student can have a maximum of 2 identification marks")
            cleaned = [mark.strip() for mark in v if mark and mark.strip()]
            if len(cleaned) > 2:
                raise ValueError("A student can have a maximum of 2 identification marks")
            return cleaned
        return v


class StudentResponse(StudentBase):
    student_id: int
    school_id: int
    branch_id: int
    role_department_id: Optional[int] = Field(None, ge=1)
    academic_year_id: int
    class_id: int
    section_id: int
    user_id: Optional[int] = None
    is_active: bool
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)
