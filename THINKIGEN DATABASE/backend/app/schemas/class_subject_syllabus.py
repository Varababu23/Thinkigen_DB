"""
Pydantic schemas for Class Subject Syllabus in Thinkigen ERP.
Maps to MongoDB collection: class_subject_syllabus (004_class_subject_syllabus.js)
"""

from __future__ import annotations

from datetime import datetime
from enum import Enum
import re
from typing import List, Optional, Union
from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class SyllabusUploadStatus(str, Enum):
    uploaded = "uploaded"
    pending = "pending"


class SyllabusFileMetadata(BaseModel):
    model_config = ConfigDict(extra="forbid")

    original_name: str = Field(..., min_length=1, max_length=255)
    extension: str = Field(..., min_length=1, max_length=16)
    mime_type: str = Field(..., min_length=3, max_length=200)
    size_bytes: int = Field(..., ge=1)
    checksum_sha256: str = Field(..., min_length=64, max_length=64)

    @field_validator("original_name")
    @classmethod
    def strip_original_name(cls, v: str) -> str:
        clean = v.strip()
        if not clean:
            raise ValueError("original_name cannot be empty or whitespace")
        return clean

    @field_validator("extension")
    @classmethod
    def normalize_extension(cls, v: str) -> str:
        clean = v.strip().lstrip(".").lower()
        if not re.match(r"^[a-z0-9]{1,16}$", clean):
            raise ValueError(f"Invalid lowercase extension format: '{v}'")
        return clean

    @field_validator("mime_type")
    @classmethod
    def validate_mime_type(cls, v: str) -> str:
        clean = v.strip().lower()
        if not re.match(r"^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$", clean):
            raise ValueError(f"Invalid MIME type format: '{v}'")
        return clean

    @field_validator("checksum_sha256")
    @classmethod
    def validate_checksum(cls, v: str) -> str:
        clean = v.strip().lower()
        if not re.match(r"^[a-f0-9]{64}$", clean):
            raise ValueError("checksum_sha256 must be exactly 64 hexadecimal characters.")
        return clean


class SyllabusStorageMetadata(BaseModel):
    model_config = ConfigDict(extra="forbid")

    provider: str = Field("AWS_S3", pattern="^AWS_S3$")
    bucket: str = Field(..., min_length=3, max_length=63)
    object_key: str = Field(..., min_length=1, max_length=1024)

    @field_validator("bucket", "object_key")
    @classmethod
    def strip_non_empty(cls, v: str) -> str:
        clean = v.strip()
        if not clean:
            raise ValueError("Storage field cannot be empty or whitespace")
        return clean


class SyllabusTopicSchema(BaseModel):
    model_config = ConfigDict(extra="forbid")

    topic_id: str = Field(..., min_length=1, max_length=128)
    number: str = Field(..., min_length=1, max_length=20)
    title: str = Field(..., min_length=1, max_length=200)
    description: Optional[str] = Field(None, max_length=4000)
    learning_objective: Optional[str] = Field(None, max_length=2000)
    display_order: int = Field(..., ge=1)


class SyllabusChapterSchema(BaseModel):
    model_config = ConfigDict(extra="forbid")

    chapter_id: str = Field(..., min_length=1, max_length=128)
    title: str = Field(..., min_length=1, max_length=200)
    display_order: int = Field(..., ge=1)
    is_locked: bool = Field(False)
    topics: List[SyllabusTopicSchema] = Field(default_factory=list)


class ClassSubjectSyllabusBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: Union[str, int] = Field(...)
    branch_id: Union[str, int] = Field(...)
    academic_year_id: Union[str, int] = Field(...)
    class_id: Union[str, int] = Field(...)
    subject_id: Union[str, int] = Field(...)
    syllabus_version: int = Field(..., ge=1)
    upload_status: SyllabusUploadStatus = Field(SyllabusUploadStatus.pending)
    file: Optional[SyllabusFileMetadata] = Field(None)
    storage: Optional[SyllabusStorageMetadata] = Field(None)
    chapters: List[SyllabusChapterSchema] = Field(default_factory=list)
    is_active: bool = Field(True)

    @model_validator(mode="after")
    def validate_upload_state_invariants(self) -> ClassSubjectSyllabusBase:
        """Enforce strict file/storage parity with upload_status."""
        if self.upload_status == SyllabusUploadStatus.uploaded:
            if self.file is None or self.storage is None:
                raise ValueError(
                    "upload_status='uploaded' requires both 'file' and 'storage' metadata objects."
                )
        elif self.upload_status == SyllabusUploadStatus.pending:
            if self.file is not None or self.storage is not None:
                raise ValueError(
                    "upload_status='pending' requires 'file' and 'storage' to be null."
                )
        return self


class ClassSubjectSyllabusCreate(ClassSubjectSyllabusBase):
    created_by: Optional[Union[str, int]] = Field(None)


class ClassSubjectSyllabusUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    upload_status: Optional[SyllabusUploadStatus] = Field(None)
    file: Optional[SyllabusFileMetadata] = Field(None)
    storage: Optional[SyllabusStorageMetadata] = Field(None)
    chapters: Optional[List[SyllabusChapterSchema]] = Field(None)
    is_active: Optional[bool] = Field(None)
    updated_by: Optional[Union[str, int]] = Field(None)

    @model_validator(mode="after")
    def validate_partial_upload_update(self) -> ClassSubjectSyllabusUpdate:
        if self.upload_status == SyllabusUploadStatus.uploaded:
            if self.file is None or self.storage is None:
                raise ValueError(
                    "Transitioning upload_status to 'uploaded' requires both 'file' and 'storage'."
                )
        elif self.upload_status == SyllabusUploadStatus.pending:
            if self.file is not None or self.storage is not None:
                raise ValueError(
                    "Setting upload_status to 'pending' requires 'file' and 'storage' to be null."
                )
        elif (self.file is not None or self.storage is not None) and self.upload_status is None:
            raise ValueError(
                "Updating 'file' or 'storage' requires explicitly setting upload_status."
            )
        return self


class ClassSubjectSyllabusResponse(ClassSubjectSyllabusBase):
    model_config = ConfigDict(from_attributes=True, extra="ignore")

    created_at: datetime
    updated_at: datetime
    created_by: Optional[Union[str, int]] = Field(None)
    updated_by: Optional[Union[str, int]] = Field(None)
