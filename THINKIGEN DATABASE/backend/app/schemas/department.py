"""
Pydantic schemas for Institutional Department Master in Thinkigen ERP.
Maps to SQL Server table: management_schema.department
"""

from __future__ import annotations

from datetime import datetime
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict, field_validator


class DepartmentBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="Associated school ID")
    branch_id: Optional[int] = Field(
        None,
        ge=1,
        description="Associated campus branch ID (NULL for trust-wide executive departments such as SUPER_ADMIN IT)",
    )
    role_department_code: str = Field(..., min_length=2, max_length=30, description="Unique role department code (uppercase)")
    role_department_name: str = Field(..., min_length=1, max_length=150, description="Official role department name")
    role: str = Field(..., min_length=1, max_length=100, description="Primary role(s) belonging to this department")
    is_active: bool = Field(True, description="Active status flag")

    @field_validator("role_department_code", mode="before")
    @classmethod
    def normalize_code(cls, v: str) -> str:
        if isinstance(v, str):
            v = v.strip().upper()
            if len(v) < 2:
                raise ValueError("role_department_code must be at least 2 non-whitespace characters")
        return v

    @field_validator("role_department_name", "role", mode="before")
    @classmethod
    def strip_required(cls, v: str) -> str:
        if isinstance(v, str):
            v = v.strip()
            if not v:
                raise ValueError("Field cannot be empty or whitespace")
        return v


class DepartmentCreate(DepartmentBase):
    pass


class DepartmentUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    branch_id: Optional[int] = Field(None, ge=1, description="Updated branch ID")
    role_department_name: Optional[str] = Field(None, min_length=1, max_length=150)
    role: Optional[str] = Field(None, min_length=1, max_length=100)
    is_active: Optional[bool] = Field(None)

    @field_validator("role_department_name", "role", mode="before")
    @classmethod
    def strip_optional(cls, v: Optional[str]) -> Optional[str]:
        if v is not None:
            v = v.strip()
            if not v:
                raise ValueError("Field cannot be empty or whitespace")
        return v


class DepartmentResponse(DepartmentBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    role_department_id: int = Field(..., description="Primary key identifier")
    created_at: datetime = Field(..., description="UTC creation timestamp")
    created_by: Optional[int] = Field(None, description="Creator user ID")
    updated_at: datetime = Field(..., description="UTC update timestamp")
    updated_by: Optional[int] = Field(None, description="Updater user ID")
