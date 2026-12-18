"""
Pydantic schemas for Management Staff Master Profiles in Thinkigen ERP.
Maps to SQL Server table: management_schema.management_staff
"""

from __future__ import annotations

import re
from datetime import date, datetime
from enum import Enum
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict, field_validator, model_validator


def _clean_optional_string(v: Optional[str]) -> Optional[str]:
    if v is None:
        return None
    s = v.strip()
    return s if s else None


class ManagementRole(str, Enum):
    # Executive & Governance
    SUPER_ADMIN = "SUPER_ADMIN"
    CHAIRMAN = "CHAIRMAN"
    DIRECTOR = "DIRECTOR"
    TRUSTEE = "TRUSTEE"
    
    # Campus & Academic Leadership
    PRINCIPAL = "PRINCIPAL"
    VICE_PRINCIPAL = "VICE_PRINCIPAL"
    BRANCH_HEAD = "BRANCH_HEAD"
    ACADEMIC_COORDINATOR = "ACADEMIC_COORDINATOR"
    EXAM_CONTROLLER = "EXAM_CONTROLLER"
    
    # Student Operations & Administration
    ADMISSION_COUNSELOR = "ADMISSION_COUNSELOR"
    ADMIN_OFFICER = "ADMIN_OFFICER"
    GRIEVANCE_OFFICER = "GRIEVANCE_OFFICER"
    
    # Functional Domain Officers
    FINANCE_OFFICER = "FINANCE_OFFICER"
    HR_ADMIN = "HR_ADMIN"
    LIBRARIAN = "LIBRARIAN"
    TRANSPORT_MANAGER = "TRANSPORT_MANAGER"
    TRANSPORT_STAFF = "TRANSPORT_STAFF"
    SPORTS_OFFICER = "SPORTS_OFFICER"
    FACILITIES_MANAGER = "FACILITIES_MANAGER"
    IT_ADMIN = "IT_ADMIN"


class ManagementStaffStatus(str, Enum):
    ACTIVE = "ACTIVE"
    INACTIVE = "INACTIVE"
    ON_LEAVE = "ON_LEAVE"
    RESIGNED = "RESIGNED"
    TERMINATED = "TERMINATED"


class Gender(str, Enum):
    MALE = "MALE"
    FEMALE = "FEMALE"
    OTHER = "OTHER"


class ManagementStaffBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="Associated school ID")
    branch_id: Optional[int] = Field(None, ge=1, description="Associated campus branch ID (NULL for trust-wide executive roles)")
    role_department_id: Optional[int] = Field(None, ge=1, description="Normalized role department master ID (management_schema.department)")
    role_name: ManagementRole = Field(..., description="Institutional management role code")
    employee_code: str = Field(..., min_length=1, max_length=50, description="Unique employee code (e.g. 'MGT-2026-001')")
    first_name: str = Field(..., min_length=1, max_length=100, description="First name")
    middle_name: Optional[str] = Field(None, max_length=100, description="Middle name")
    last_name: Optional[str] = Field(None, max_length=100, description="Last name")
    designation: str = Field(..., min_length=1, max_length=100, description="Descriptive job title (e.g. 'Senior Principal')")
    department: Optional[str] = Field(None, max_length=100, description="Department name (e.g. 'Academic Administration')")
    email_address: Optional[str] = Field(None, max_length=254, description="Official email address")
    mobile_number: Optional[str] = Field(None, max_length=20, description="Primary mobile phone number")
    emergency_contact: Optional[str] = Field(None, max_length=20, description="Emergency contact phone number")
    gender: Optional[Gender] = Field(None, description="Gender (MALE, FEMALE, OTHER)")
    date_of_birth: Optional[date] = Field(None, description="Date of birth")
    date_of_joining: Optional[date] = Field(None, description="Date of joining institution")
    qualification: Optional[str] = Field(None, max_length=200, description="Academic and professional qualifications")
    address_line_1: Optional[str] = Field(None, max_length=200, description="Residential or official postal address")
    city: Optional[str] = Field(None, max_length=100, description="City")
    state: Optional[str] = Field(None, max_length=100, description="State")
    postal_code: Optional[str] = Field(None, max_length=20, description="Postal / PIN code")
    office_room_number: Optional[str] = Field(None, max_length=50, description="Campus room/cabin number (e.g. 'P-01')")
    status: ManagementStaffStatus = Field(ManagementStaffStatus.ACTIVE, description="Lifecycle employment status")
    is_active: bool = Field(True, description="Active status flag")

    @field_validator("employee_code", "first_name", "designation", mode="before")
    @classmethod
    def clean_required_strings(cls, v: str) -> str:
        if isinstance(v, str):
            v = v.strip()
            if not v:
                raise ValueError("Field cannot be empty or whitespace")
        return v

    @field_validator("middle_name", "last_name", "department", "qualification",
                     "address_line_1", "city", "state", "postal_code", "office_room_number", mode="before")
    @classmethod
    def clean_optional_strings(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_string(v)

    @field_validator("email_address", mode="before")
    @classmethod
    def clean_email(cls, v: Optional[str]) -> Optional[str]:
        v = _clean_optional_string(v)
        if v is not None:
            v = v.lower()
            if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", v):
                raise ValueError("Invalid email address format")
        return v

    @field_validator("mobile_number", "emergency_contact", mode="before")
    @classmethod
    def clean_phone(cls, v: Optional[str]) -> Optional[str]:
        v = _clean_optional_string(v)
        if v is not None:
            digits = re.sub(r"[^\d]", "", v)
            if len(digits) < 7 or len(digits) > 15:
                raise ValueError("Phone number must contain between 7 and 15 digits")
        return v

    @model_validator(mode="after")
    def validate_dates(self) -> ManagementStaffBase:
        if self.date_of_birth and self.date_of_joining:
            if self.date_of_joining <= self.date_of_birth:
                raise ValueError("date_of_joining must be strictly after date_of_birth")
        return self


class ManagementStaffCreate(ManagementStaffBase):
    user_id: Optional[int] = Field(None, ge=1, description="Associated user ID in security_schema.users")


class ManagementStaffUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    branch_id: Optional[int] = Field(None, ge=1, description="Associated campus branch ID")
    role_department_id: Optional[int] = Field(None, ge=1, description="Updated normalized role department master ID")
    role_name: Optional[ManagementRole] = Field(None, description="Institutional management role code")
    first_name: Optional[str] = Field(None, min_length=1, max_length=100, description="First name")
    middle_name: Optional[str] = Field(None, max_length=100, description="Middle name")
    last_name: Optional[str] = Field(None, max_length=100, description="Last name")
    designation: Optional[str] = Field(None, min_length=1, max_length=100, description="Descriptive job title")
    department: Optional[str] = Field(None, max_length=100, description="Department name")
    email_address: Optional[str] = Field(None, max_length=254, description="Official email address")
    mobile_number: Optional[str] = Field(None, max_length=20, description="Primary mobile phone number")
    emergency_contact: Optional[str] = Field(None, max_length=20, description="Emergency contact phone number")
    gender: Optional[Gender] = Field(None, description="Gender")
    date_of_birth: Optional[date] = Field(None, description="Date of birth")
    date_of_joining: Optional[date] = Field(None, description="Date of joining institution")
    qualification: Optional[str] = Field(None, max_length=200, description="Qualifications")
    address_line_1: Optional[str] = Field(None, max_length=200, description="Address")
    city: Optional[str] = Field(None, max_length=100, description="City")
    state: Optional[str] = Field(None, max_length=100, description="State")
    postal_code: Optional[str] = Field(None, max_length=20, description="Postal code")
    office_room_number: Optional[str] = Field(None, max_length=50, description="Room/cabin number")
    status: Optional[ManagementStaffStatus] = Field(None, description="Lifecycle employment status")
    is_active: Optional[bool] = Field(None, description="Active status flag")

    @field_validator("first_name", "designation", mode="before")
    @classmethod
    def clean_required_strings(cls, v: Optional[str]) -> Optional[str]:
        if v is not None:
            v = v.strip()
            if not v:
                raise ValueError("Field cannot be empty or whitespace")
        return v

    @field_validator("middle_name", "last_name", "department", "qualification",
                     "address_line_1", "city", "state", "postal_code", "office_room_number", mode="before")
    @classmethod
    def clean_optional_strings(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_string(v)

    @field_validator("email_address", mode="before")
    @classmethod
    def clean_email(cls, v: Optional[str]) -> Optional[str]:
        v = _clean_optional_string(v)
        if v is not None:
            v = v.lower()
            if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", v):
                raise ValueError("Invalid email address format")
        return v

    @field_validator("mobile_number", "emergency_contact", mode="before")
    @classmethod
    def clean_phone(cls, v: Optional[str]) -> Optional[str]:
        v = _clean_optional_string(v)
        if v is not None:
            digits = re.sub(r"[^\d]", "", v)
            if len(digits) < 7 or len(digits) > 15:
                raise ValueError("Phone number must contain between 7 and 15 digits")
        return v


class ManagementStaffResponse(ManagementStaffBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    management_staff_id: int = Field(..., description="Primary key identifier")
    user_id: Optional[int] = Field(None, description="Linked user account ID")
    created_at: datetime = Field(..., description="UTC creation timestamp")
    created_by: Optional[int] = Field(None, description="Creator user ID")
    updated_at: datetime = Field(..., description="UTC update timestamp")
    updated_by: Optional[int] = Field(None, description="Updater user ID")
