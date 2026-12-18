"""
Pydantic schemas for Library Management in Thinkigen ERP.
Maps to SQL Server table: library_schema.library_book and related entities.
"""

from __future__ import annotations

import re
from datetime import date, datetime
from decimal import Decimal
from enum import Enum
from typing import Literal, Optional
from pydantic import BaseModel, Field, ConfigDict, field_validator, model_validator


class LibraryBookBase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    school_id: int = Field(..., ge=1, description="School ID")
    branch_id: int = Field(..., ge=1, description="Campus branch ID")
    title: str = Field(..., min_length=1, max_length=200, description="Title of the book")
    author: str = Field(..., min_length=1, max_length=150, description="Author or authors")
    subject: Optional[str] = Field(None, max_length=100, description="Academic subject or domain")
    category: Optional[str] = Field(None, max_length=50, description="Genre or category (e.g. Textbook, Science, Literature)")
    language: Optional[str] = Field("English", max_length=50, description="Language of publication")
    edition: Optional[str] = Field(None, max_length=50, description="Edition details")
    isbn: Optional[str] = Field(None, max_length=20, description="ISBN-10 or ISBN-13 identifier")
    publisher: Optional[str] = Field(None, max_length=150, description="Publishing company or university press")
    publication_year: Optional[int] = Field(None, description="Year published (1500 to current year + 1)")
    location: Optional[str] = Field(None, max_length=100, description="Physical shelf/rack/bay location in library")
    description: Optional[str] = Field(None, max_length=1000, description="Brief synopsis or bibliographic notes")

    @field_validator("isbn")
    @classmethod
    def validate_isbn(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = re.sub(r"[-\s]", "", v).upper()
        if len(cleaned) not in (10, 13):
            raise ValueError("ISBN must be either 10 or 13 digits (excluding hyphens/spaces)")
        if len(cleaned) == 10:
            if not re.match(r"^\d{9}[\dX]$", cleaned):
                raise ValueError("ISBN-10 must contain 9 digits followed by a digit or 'X'")
        else:
            if not re.match(r"^\d{13}$", cleaned):
                raise ValueError("ISBN-13 must contain exactly 13 numeric digits")
        return v.strip()

    @field_validator("publication_year")
    @classmethod
    def validate_publication_year(cls, v: Optional[int]) -> Optional[int]:
        if v is None:
            return None
        max_year = datetime.now().year + 1
        if v < 1500 or v > max_year:
            raise ValueError(f"Publication year must be between 1500 and {max_year}")
        return v


class LibraryBookCreate(LibraryBookBase):
    total_copies: int = Field(0, ge=0, description="Total physical inventory copies initially registered")
    available_copies: int = Field(0, ge=0, description="Available circulating copies")


class LibraryBookUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Optional[str] = Field(None, min_length=1, max_length=200)
    author: Optional[str] = Field(None, min_length=1, max_length=150)
    subject: Optional[str] = Field(None, max_length=100)
    category: Optional[str] = Field(None, max_length=50)
    language: Optional[str] = Field(None, max_length=50)
    edition: Optional[str] = Field(None, max_length=50)
    isbn: Optional[str] = Field(None, max_length=20)
    publisher: Optional[str] = Field(None, max_length=150)
    publication_year: Optional[int] = None
    location: Optional[str] = Field(None, max_length=100)
    description: Optional[str] = Field(None, max_length=1000)
    is_active: Optional[bool] = None

    @field_validator("isbn")
    @classmethod
    def validate_isbn(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = re.sub(r"[-\s]", "", v).upper()
        if len(cleaned) not in (10, 13):
            raise ValueError("ISBN must be either 10 or 13 digits (excluding hyphens/spaces)")
        if len(cleaned) == 10:
            if not re.match(r"^\d{9}[\dX]$", cleaned):
                raise ValueError("ISBN-10 must contain 9 digits followed by a digit or 'X'")
        else:
            if not re.match(r"^\d{13}$", cleaned):
                raise ValueError("ISBN-13 must contain exactly 13 numeric digits")
        return v.strip()

    @field_validator("publication_year")
    @classmethod
    def validate_publication_year(cls, v: Optional[int]) -> Optional[int]:
        if v is None:
            return None
        max_year = datetime.now().year + 1
        if v < 1500 or v > max_year:
            raise ValueError(f"Publication year must be between 1500 and {max_year}")
        return v


class LibraryBookResponse(LibraryBookBase):
    book_id: int = Field(..., ge=1, description="Catalog Book ID")
    total_copies: int = Field(..., ge=0, description="Total physical inventory copies")
    available_copies: int = Field(..., ge=0, description="Available circulating copies")
    is_active: bool = Field(True, description="Active status")
    created_at: Optional[datetime] = None
    created_by: Optional[int] = None
    updated_at: Optional[datetime] = None
    updated_by: Optional[int] = None


class LibraryCatalogSearchItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    book_id: int
    school_id: int
    branch_id: int
    title: str
    author: str
    isbn: Optional[str] = None
    publisher: Optional[str] = None
    publication_year: Optional[int] = None
    location: Optional[str] = None
    subject: Optional[str] = None
    category: Optional[str] = None
    total_copies: int
    available_copies: int
    is_in_stock: bool


class BorrowStatusEnum(str, Enum):
    ACTIVE = "ACTIVE"
    OVERDUE = "OVERDUE"
    RETURNED = "RETURNED"
    LOST = "LOST"


class FineStatusEnum(str, Enum):
    NONE = "NONE"
    PENDING = "PENDING"
    PAID = "PAID"
    WAIVED = "WAIVED"


class FinePaymentMethodEnum(str, Enum):
    CASH = "CASH"
    CARD = "CARD"
    UPI = "UPI"
    BANK_TRANSFER = "BANK_TRANSFER"
    CHEQUE = "CHEQUE"
    ONLINE = "ONLINE"


def _strip_optional(v: Optional[str]) -> Optional[str]:
    if v is None:
        return None
    s = v.strip()
    return s if s else None


class LibraryBorrowAssessFineRequest(BaseModel):
    """Payload to assess, update, or waive an OVERDUE/LOST library borrow fine."""

    model_config = ConfigDict(extra="forbid")

    borrow_status: Literal["OVERDUE", "LOST", "RETURNED"] = Field(
        ..., description="Target borrow status allowing fine assessment (OVERDUE, LOST, or RETURNED)"
    )
    fine_amount: Decimal = Field(
        ..., ge=Decimal("0.00"), decimal_places=2, description="Library fine amount to sync into OTHER fee"
    )
    remarks: Optional[str] = Field(
        None, max_length=500, description="Reason or note stored in library_book_borrow.remarks"
    )
    updated_by: int = Field(..., ge=1, description="Staff user_id assessing or waiving the fine")
    waive_fine: bool = Field(False, description="Set true to waive an unpaid PENDING fine")
    returned_to: Optional[int] = Field(
        None, ge=1, description="Staff user_id receiving return if transitioning to RETURNED"
    )

    @field_validator("remarks", mode="before")
    @classmethod
    def clean_remarks(cls, v: Optional[str]) -> Optional[str]:
        return _strip_optional(v)

    @model_validator(mode="after")
    def validate_waiver_rules(self) -> "LibraryBorrowAssessFineRequest":
        if self.waive_fine and self.fine_amount <= Decimal("0.00"):
            raise ValueError("waive_fine requires a positive fine_amount")
        return self


class LibraryFinePaymentRequest(BaseModel):
    """Payload to settle a PENDING library fine and log an OTHER fee payment transaction."""

    model_config = ConfigDict(extra="forbid")

    payment_method: FinePaymentMethodEnum = Field(..., description="Finance payment method")
    collected_by: int = Field(..., ge=1, description="Finance/staff user_id recording payment")
    amount: Optional[Decimal] = Field(
        None, gt=Decimal("0.00"), decimal_places=2, description="Must match fine_amount when specified"
    )
    payment_gateway: Optional[str] = Field(None, max_length=50)
    gateway_transaction_id: Optional[str] = Field(None, max_length=100)
    transaction_reference: Optional[str] = Field(None, max_length=100)
    receipt_number: Optional[str] = Field(
        None, pattern=r"^FEE-\d{4}-\d{6}$", description="Optional FEE-YYYY-NNNNNN receipt"
    )
    remarks: Optional[str] = Field(None, max_length=500, description="Payment history remark")

    @field_validator("remarks", "payment_gateway", "gateway_transaction_id", "transaction_reference", mode="before")
    @classmethod
    def clean_strings(cls, v: Optional[str]) -> Optional[str]:
        return _strip_optional(v)


class LibraryBorrowFineResponse(BaseModel):
    """Response representation of a library_book_borrow row with fine audit fields."""

    model_config = ConfigDict(from_attributes=True, extra="ignore")

    borrow_id: int
    school_id: int
    branch_id: int
    academic_year_id: int
    student_id: int
    class_id: int
    section_id: int
    book_id: int
    book_copy_id: int
    borrow_status: BorrowStatusEnum
    borrowed_at: datetime
    due_date: date
    returned_at: Optional[datetime] = None
    remarks: Optional[str] = None
    fine_amount: Decimal = Decimal("0.00")
    fine_status: FineStatusEnum = FineStatusEnum.NONE
    updated_at: Optional[datetime] = None
    updated_by: Optional[int] = None
    is_active: bool = True

    @model_validator(mode="after")
    def validate_fine_consistency(self) -> "LibraryBorrowFineResponse":
        if self.fine_amount == Decimal("0.00") and self.fine_status != FineStatusEnum.NONE:
            raise ValueError("Zero fine_amount must have fine_status = NONE")
        if self.fine_amount > Decimal("0.00"):
            if self.fine_status == FineStatusEnum.NONE:
                raise ValueError("Positive fine_amount requires PENDING, PAID, or WAIVED fine_status")
            if self.borrow_status == BorrowStatusEnum.ACTIVE:
                raise ValueError("Fines cannot be assessed on ACTIVE borrows")
        return self
