"""
Unit tests for Examination Management Pydantic schemas.
Verifies stage enum values, display labels, date constraints, and stage transition requests.
"""

from datetime import date, datetime
import pytest
from pydantic import ValidationError

from app.schemas.exam import (
    ExamStage,
    ExamStatus,
    ExamBase,
    ExamCreate,
    ExamUpdate,
    ExamStageTransitionRequest,
    ExamResponse,
    ExamStageDetailsView,
)


def test_exam_stage_enum_catalog_values():
    assert ExamStage.CREATE_AND_CONFIGURE.value == "CREATE_AND_CONFIGURE"
    assert ExamStage.SCHEDULE_AND_ANNOUNCE.value == "SCHEDULE_AND_ANNOUNCE"
    assert ExamStage.EVALUATION.value == "EVALUATION"
    assert ExamStage.PUBLISHED_RESULTS.value == "PUBLISHED_RESULTS"


def test_exam_stage_display_labels_and_numbers():
    assert ExamStage.CREATE_AND_CONFIGURE.display_label == "1. Create and Configure"
    assert ExamStage.CREATE_AND_CONFIGURE.step_number == 1

    assert ExamStage.SCHEDULE_AND_ANNOUNCE.display_label == "2. Schedule and Announce"
    assert ExamStage.SCHEDULE_AND_ANNOUNCE.step_number == 2

    assert ExamStage.EVALUATION.display_label == "3. Evaluation"
    assert ExamStage.EVALUATION.step_number == 3

    assert ExamStage.PUBLISHED_RESULTS.display_label == "4. Published Results"
    assert ExamStage.PUBLISHED_RESULTS.step_number == 4


def test_exam_create_defaults():
    exam = ExamCreate(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        class_id=1,
        section_id=1,
        exam_name="Mid Term Assessment 2026",
        exam_category="MID_TERM",
        start_date=date(2026, 8, 10),
        end_date=date(2026, 8, 16),
    )
    assert exam.status == ExamStatus.DRAFT
    assert exam.current_stage == ExamStage.CREATE_AND_CONFIGURE
    assert exam.is_active is True


def test_exam_create_explicit_stage():
    exam = ExamCreate(
        school_id=1,
        branch_id=1,
        academic_year_id=1,
        class_id=1,
        section_id=1,
        exam_name="Mid Term Assessment 2026",
        exam_category="MID_TERM",
        start_date=date(2026, 8, 10),
        end_date=date(2026, 8, 16),
        status=ExamStatus.COMPLETED,
        current_stage=ExamStage.PUBLISHED_RESULTS,
    )
    assert exam.status == ExamStatus.COMPLETED
    assert exam.current_stage == ExamStage.PUBLISHED_RESULTS


def test_exam_invalid_date_order():
    with pytest.raises(ValidationError) as exc_info:
        ExamCreate(
            school_id=1,
            branch_id=1,
            academic_year_id=1,
            class_id=1,
            section_id=1,
            exam_name="Periodic Test 1",
            exam_category="PERIODIC_TEST",
            start_date=date(2026, 8, 20),
            end_date=date(2026, 8, 15),
        )
    assert "end_date must be on or after start_date" in str(exc_info.value)


def test_exam_stage_transition_request():
    req = ExamStageTransitionRequest(
        target_stage=ExamStage.EVALUATION,
        transition_note="Exams completed, teachers beginning evaluation.",
    )
    assert req.target_stage == ExamStage.EVALUATION
    assert req.transition_note == "Exams completed, teachers beginning evaluation."


def test_exam_stage_details_view_serialization():
    view_data = {
        "exam_id": 1,
        "school_id": 1,
        "branch_id": 1,
        "academic_year_id": 1,
        "class_id": 1,
        "class_name": "Class 1 - Central",
        "section_id": 1,
        "section_name": "A",
        "exam_name": "Mid Term Assessment 2026",
        "exam_category": "MID_TERM",
        "start_date": date(2026, 8, 10),
        "end_date": date(2026, 8, 16),
        "status": ExamStatus.COMPLETED,
        "current_stage": ExamStage.PUBLISHED_RESULTS,
        "stage_updated_at": datetime(2026, 8, 25, 10, 0, 0),
        "scheduled_papers_count": 6,
        "results_recorded_count": 60,
        "results_published_count": 60,
        "computed_stage": ExamStage.PUBLISHED_RESULTS,
        "is_stage_synchronized": True,
        "is_active": True,
    }
    view = ExamStageDetailsView(**view_data)
    assert view.current_stage == ExamStage.PUBLISHED_RESULTS
    assert view.is_stage_synchronized is True
    assert view.scheduled_papers_count == 6
