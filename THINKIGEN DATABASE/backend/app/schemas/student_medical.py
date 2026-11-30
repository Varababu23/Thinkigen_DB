"""
Pydantic schemas for Student Medical profiles in Thinkigen ERP.
Maps to SQL Server table: student_schema.student_medical
"""

from __future__ import annotations

import re
from datetime import datetime
from enum import Enum
from typing import Optional
from pydantic import BaseModel, Field, field_validator, model_validator, ConfigDict


class BloodGroup(str, Enum):
    A_POS = "A+"
    A_NEG = "A-"
    B_POS = "B+"
    B_NEG = "B-"
    AB_POS = "AB+"
    AB_NEG = "AB-"
    O_POS = "O+"
    O_NEG = "O-"
    UNKNOWN = "UNKNOWN"
    NOT_SPECIFIED = "NOT_SPECIFIED"


class AllergySeverity(str, Enum):
    MILD = "MILD"
    MODERATE = "MODERATE"
    SEVERE = "SEVERE"
    LIFE_THREATENING = "LIFE_THREATENING"


class AlertSeverity(str, Enum):
    NONE = "NONE"
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    CRITICAL = "CRITICAL"


class InsuranceVerificationStatus(str, Enum):
    PENDING = "PENDING"
    VERIFIED = "VERIFIED"
    REJECTED = "REJECTED"
    EXPIRED = "EXPIRED"
    NOT_APPLICABLE = "NOT_APPLICABLE"


_PHONE_PATTERN = re.compile(r"^[+]?[\d\s\-()]{7,20}$")


def _clean_optional_text(value: Optional[str]) -> Optional[str]:
    if value is None:
        return None
    stripped = value.strip()
    return stripped if stripped else None


class StudentMedicalBase(BaseModel):
    blood_group: Optional[BloodGroup] = None
    chronic_conditions: Optional[str] = Field(None, max_length=500)
    regular_medications: Optional[str] = Field(None, max_length=500)
    medication_dosage: Optional[str] = Field(None, max_length=300)
    allergies: Optional[str] = Field(None, max_length=500)
    allergy_severity: Optional[AllergySeverity] = None
    reaction_symptoms: Optional[str] = Field(None, max_length=500)
    alert_severity: AlertSeverity = AlertSeverity.NONE
    emergency_action_protocol: Optional[str] = Field(None, max_length=1000)
    dietary_restrictions: Optional[str] = Field(None, max_length=500)
    doctor_name: Optional[str] = Field(None, max_length=150)
    doctor_phone: Optional[str] = Field(None, max_length=20)
    clinic_name: Optional[str] = Field(None, max_length=200)
    insurance_provider: Optional[str] = Field(None, max_length=150)
    insurance_policy_number: Optional[str] = Field(None, max_length=100)
    insurance_verification_status: InsuranceVerificationStatus = InsuranceVerificationStatus.PENDING

    @field_validator(
        "chronic_conditions",
        "regular_medications",
        "medication_dosage",
        "allergies",
        "reaction_symptoms",
        "emergency_action_protocol",
        "dietary_restrictions",
        "doctor_name",
        "clinic_name",
        "insurance_provider",
        "insurance_policy_number",
        mode="before",
    )
    @classmethod
    def normalize_optional_strings(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_text(v)

    @field_validator("doctor_phone", mode="before")
    @classmethod
    def validate_doctor_phone(cls, v: Optional[str]) -> Optional[str]:
        cleaned = _clean_optional_text(v)
        if cleaned is not None and not _PHONE_PATTERN.match(cleaned):
            raise ValueError("doctor_phone must be a valid phone number (7-20 digits/characters)")
        return cleaned


class StudentMedicalCreate(StudentMedicalBase):
    model_config = ConfigDict(extra="forbid")

    student_id: int = Field(..., ge=1)

    @model_validator(mode="after")
    def validate_clinical_consistency(self) -> "StudentMedicalCreate":
        if self.allergies is not None and self.allergy_severity is None:
            raise ValueError("allergy_severity must be provided when allergies are recorded")
        if self.alert_severity in {AlertSeverity.HIGH, AlertSeverity.CRITICAL} and not self.emergency_action_protocol:
            raise ValueError("emergency_action_protocol is required for HIGH or CRITICAL medical alerts")
        return self


class StudentMedicalUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    blood_group: Optional[BloodGroup] = None
    chronic_conditions: Optional[str] = Field(None, max_length=500)
    regular_medications: Optional[str] = Field(None, max_length=500)
    medication_dosage: Optional[str] = Field(None, max_length=300)
    allergies: Optional[str] = Field(None, max_length=500)
    allergy_severity: Optional[AllergySeverity] = None
    reaction_symptoms: Optional[str] = Field(None, max_length=500)
    alert_severity: Optional[AlertSeverity] = None
    emergency_action_protocol: Optional[str] = Field(None, max_length=1000)
    dietary_restrictions: Optional[str] = Field(None, max_length=500)
    doctor_name: Optional[str] = Field(None, max_length=150)
    doctor_phone: Optional[str] = Field(None, max_length=20)
    clinic_name: Optional[str] = Field(None, max_length=200)
    insurance_provider: Optional[str] = Field(None, max_length=150)
    insurance_policy_number: Optional[str] = Field(None, max_length=100)
    insurance_verification_status: Optional[InsuranceVerificationStatus] = None
    is_active: Optional[bool] = None

    @field_validator(
        "chronic_conditions",
        "regular_medications",
        "medication_dosage",
        "allergies",
        "reaction_symptoms",
        "emergency_action_protocol",
        "dietary_restrictions",
        "doctor_name",
        "clinic_name",
        "insurance_provider",
        "insurance_policy_number",
        mode="before",
    )
    @classmethod
    def normalize_optional_strings(cls, v: Optional[str]) -> Optional[str]:
        return _clean_optional_text(v)

    @field_validator("doctor_phone", mode="before")
    @classmethod
    def validate_doctor_phone(cls, v: Optional[str]) -> Optional[str]:
        cleaned = _clean_optional_text(v)
        if cleaned is not None and not _PHONE_PATTERN.match(cleaned):
            raise ValueError("doctor_phone must be a valid phone number (7-20 digits/characters)")
        return cleaned


class StudentMedicalResponse(StudentMedicalBase):
    medical_id: int
    student_id: int
    is_active: bool = True
    created_at: datetime
    created_by: Optional[int] = None
    updated_at: datetime
    updated_by: Optional[int] = None

    model_config = ConfigDict(from_attributes=True)
