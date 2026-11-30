"""
Unit tests for StudentMedical Pydantic v2 schemas and clinical invariants.
"""

import pytest
from datetime import datetime, timezone
from pydantic import ValidationError

from app.schemas.student_medical import (
    BloodGroup,
    AllergySeverity,
    AlertSeverity,
    InsuranceVerificationStatus,
    StudentMedicalCreate,
    StudentMedicalUpdate,
    StudentMedicalResponse,
)


def test_create_valid_critical_medical_profile():
    payload = StudentMedicalCreate(
        student_id=1,
        blood_group=BloodGroup.B_POS,
        chronic_conditions="Severe IgE-Mediated Food Allergy",
        regular_medications="Epinephrine Auto-Injector (EpiPen Jr 0.15 mg)",
        medication_dosage="0.15 mg IM stat into outer mid-thigh",
        allergies="Peanuts, Tree Nuts",
        allergy_severity=AllergySeverity.LIFE_THREATENING,
        reaction_symptoms="Hives, angioedema, wheezing, anaphylaxis",
        alert_severity=AlertSeverity.CRITICAL,
        emergency_action_protocol="Administer EpiPen Jr immediately and call 108 ambulance.",
        dietary_restrictions="Strict Peanut-Free Diet",
        doctor_name="Dr. Rajeshwar Sharma",
        doctor_phone="+91-98490-11001",
        clinic_name="Rainbow Children's Hospital",
        insurance_provider="Star Health Insurance",
        insurance_policy_number="POL-STH-2026-10001",
        insurance_verification_status=InsuranceVerificationStatus.VERIFIED,
    )
    assert payload.student_id == 1
    assert payload.alert_severity == AlertSeverity.CRITICAL
    assert payload.allergy_severity == AllergySeverity.LIFE_THREATENING
    assert payload.blood_group == BloodGroup.B_POS
    assert payload.doctor_phone == "+91-98490-11001"


def test_create_healthy_minimal_medical_profile():
    payload = StudentMedicalCreate(
        student_id=2,
        blood_group="O+",
        alert_severity="NONE",
        insurance_verification_status="PENDING",
        allergies="   ",  # whitespace-only should clean to None
    )
    assert payload.allergies is None
    assert payload.allergy_severity is None
    assert payload.alert_severity == AlertSeverity.NONE
    assert payload.insurance_verification_status == InsuranceVerificationStatus.PENDING


def test_allergies_without_severity_fails_validation():
    with pytest.raises(ValidationError, match="allergy_severity must be provided"):
        StudentMedicalCreate(
            student_id=3,
            allergies="Peanuts",
            allergy_severity=None,
            alert_severity=AlertSeverity.LOW,
        )


def test_critical_alert_without_protocol_fails_validation():
    with pytest.raises(ValidationError, match="emergency_action_protocol is required"):
        StudentMedicalCreate(
            student_id=4,
            chronic_conditions="Type 1 Diabetes",
            alert_severity=AlertSeverity.HIGH,
            emergency_action_protocol=None,
        )


def test_invalid_blood_group_rejected():
    with pytest.raises(ValidationError):
        StudentMedicalCreate(
            student_id=5,
            blood_group="Z+",
        )


def test_invalid_doctor_phone_rejected():
    with pytest.raises(ValidationError, match="valid phone number"):
        StudentMedicalCreate(
            student_id=6,
            doctor_phone="abc-invalid-phone",
        )


def test_update_partial_medical_profile():
    update = StudentMedicalUpdate(
        insurance_verification_status=InsuranceVerificationStatus.VERIFIED,
        insurance_policy_number="  NEW-POL-999  ",
    )
    assert update.insurance_verification_status == InsuranceVerificationStatus.VERIFIED
    assert update.insurance_policy_number == "NEW-POL-999"
    assert update.alert_severity is None


def test_response_serialization():
    now = datetime.now(timezone.utc)
    resp = StudentMedicalResponse(
        medical_id=10,
        student_id=1,
        blood_group=BloodGroup.O_NEG,
        alert_severity=AlertSeverity.NONE,
        insurance_verification_status=InsuranceVerificationStatus.VERIFIED,
        is_active=True,
        created_at=now,
        created_by=1,
        updated_at=now,
        updated_by=1,
    )
    assert resp.medical_id == 10
    assert resp.is_active is True
