"""Unit tests for Class Subject Syllabus Pydantic schemas (class_subject_syllabus)."""

from datetime import datetime, timezone
import pytest
from pydantic import ValidationError

from app.schemas.class_subject_syllabus import (
    SyllabusUploadStatus,
    SyllabusFileMetadata,
    SyllabusStorageMetadata,
    SyllabusChapterSchema,
    SyllabusTopicSchema,
    ClassSubjectSyllabusCreate,
    ClassSubjectSyllabusUpdate,
    ClassSubjectSyllabusResponse,
)

VALID_SHA256 = "a1b2c3d4e5f60718293a4b5c6d7e8f90123456789abcdef0123456789abcdef1"


def _sample_chapter() -> SyllabusChapterSchema:
    return SyllabusChapterSchema(
        chapter_id="eng_ch_001",
        title="English Literature",
        display_order=1,
        is_locked=False,
        topics=[
            SyllabusTopicSchema(
                topic_id="eng_topic_001",
                number="1.1",
                title="Poetry and Prose",
                display_order=1,
            )
        ],
    )


def test_uploaded_syllabus_requires_and_normalizes_file_and_storage():
    payload = ClassSubjectSyllabusCreate(
        school_id="1",
        branch_id="1",
        academic_year_id="1",
        class_id="1",
        subject_id="1",
        syllabus_version=1,
        upload_status=SyllabusUploadStatus.uploaded,
        file=SyllabusFileMetadata(
            original_name="  class1_english_syllabus.pdf ",
            extension=".PDF",
            mime_type="Application/PDF",
            size_bytes=428160,
            checksum_sha256=VALID_SHA256.upper(),
        ),
        storage=SyllabusStorageMetadata(
            provider="AWS_S3",
            bucket="thinkigen",
            object_key="syllabus/1/1/1/1/1/v1/class1_english_syllabus.pdf",
        ),
        chapters=[_sample_chapter()],
    )
    assert payload.upload_status == SyllabusUploadStatus.uploaded
    assert payload.file.original_name == "class1_english_syllabus.pdf"
    assert payload.file.extension == "pdf"
    assert payload.file.mime_type == "application/pdf"
    assert payload.file.checksum_sha256 == VALID_SHA256
    assert payload.storage.provider == "AWS_S3"
    assert payload.storage.bucket == "thinkigen"


def test_pending_syllabus_accepts_null_file_and_storage():
    payload = ClassSubjectSyllabusCreate(
        school_id="1",
        branch_id="1",
        academic_year_id="1",
        class_id="1",
        subject_id="6",
        syllabus_version=1,
        upload_status=SyllabusUploadStatus.pending,
        file=None,
        storage=None,
        chapters=[],
    )
    assert payload.upload_status == SyllabusUploadStatus.pending
    assert payload.file is None
    assert payload.storage is None


def test_rejects_mismatched_upload_status_and_metadata():
    # uploaded without file/storage
    with pytest.raises(ValidationError):
        ClassSubjectSyllabusCreate(
            school_id="1",
            branch_id="1",
            academic_year_id="1",
            class_id="1",
            subject_id="1",
            syllabus_version=1,
            upload_status=SyllabusUploadStatus.uploaded,
            file=None,
            storage=None,
            chapters=[_sample_chapter()],
        )

    # pending with non-null storage
    with pytest.raises(ValidationError):
        ClassSubjectSyllabusCreate(
            school_id="1",
            branch_id="1",
            academic_year_id="1",
            class_id="1",
            subject_id="1",
            syllabus_version=1,
            upload_status=SyllabusUploadStatus.pending,
            file=None,
            storage=SyllabusStorageMetadata(
                provider="AWS_S3",
                bucket="thinkigen",
                object_key="syllabus/1/1/1/1/1/v1/doc.pdf",
            ),
            chapters=[],
        )

    # invalid enum
    with pytest.raises(ValidationError):
        ClassSubjectSyllabusCreate(
            school_id="1",
            branch_id="1",
            academic_year_id="1",
            class_id="1",
            subject_id="1",
            syllabus_version=1,
            upload_status="ARCHIVED",  # type: ignore[arg-type]
            chapters=[],
        )


def test_syllabus_update_and_response():
    upd = ClassSubjectSyllabusUpdate(
        upload_status=SyllabusUploadStatus.uploaded,
        file=SyllabusFileMetadata(
            original_name="syllabus.pdf",
            extension="pdf",
            mime_type="application/pdf",
            size_bytes=1024,
            checksum_sha256=VALID_SHA256,
        ),
        storage=SyllabusStorageMetadata(
            provider="AWS_S3",
            bucket="thinkigen",
            object_key="syllabus/1/1/1/1/2/v1/syllabus.pdf",
        ),
    )
    assert upd.upload_status == SyllabusUploadStatus.uploaded

    with pytest.raises(ValidationError):
        ClassSubjectSyllabusUpdate(
            storage=SyllabusStorageMetadata(
                provider="AWS_S3",
                bucket="thinkigen",
                object_key="syllabus/1/1/1/1/2/v1/syllabus.pdf",
            )
        )

    now = datetime.now(timezone.utc)
    resp = ClassSubjectSyllabusResponse(
        school_id="1",
        branch_id="1",
        academic_year_id="1",
        class_id="1",
        subject_id="1",
        syllabus_version=1,
        upload_status=SyllabusUploadStatus.pending,
        file=None,
        storage=None,
        chapters=[_sample_chapter()],
        is_active=True,
        created_at=now,
        updated_at=now,
    )
    assert resp.upload_status == SyllabusUploadStatus.pending
