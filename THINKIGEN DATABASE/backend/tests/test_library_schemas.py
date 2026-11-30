"""
Unit tests for Library Management Pydantic Schemas.
Tests cover validation for:
  - ISBN format (ISBN-10 and ISBN-13 with/without hyphens)
  - Publisher string constraints
  - Publication year range checks (1500 to current_year + 1)
  - Shelf/rack location string constraints
  - CRUD schemas: Create, Update, Response, Search Item
"""

import pytest
from datetime import datetime
from pydantic import ValidationError

from app.schemas.library import (
    LibraryBookBase,
    LibraryBookCreate,
    LibraryBookUpdate,
    LibraryBookResponse,
    LibraryCatalogSearchItem,
)


def test_library_book_base_valid():
    book = LibraryBookBase(
        school_id=1,
        branch_id=1,
        title="Concepts of Modern Physics",
        author="Arthur Beiser",
        subject="Physics",
        category="Science",
        isbn="978-0-07-244848-1",
        publisher="McGraw-Hill Education",
        publication_year=2003,
        location="Rack P-02, Shelf 3",
    )
    assert book.title == "Concepts of Modern Physics"
    assert book.isbn == "978-0-07-244848-1"
    assert book.publisher == "McGraw-Hill Education"
    assert book.publication_year == 2003
    assert book.location == "Rack P-02, Shelf 3"


def test_library_book_isbn_variants():
    # Valid 10-digit ISBN with hyphen
    b1 = LibraryBookBase(
        school_id=1,
        branch_id=1,
        title="Test Book 10",
        author="Author",
        isbn="0-306-40615-2",
    )
    assert b1.isbn == "0-306-40615-2"

    # Valid 10-digit ISBN ending with X
    b2 = LibraryBookBase(
        school_id=1,
        branch_id=1,
        title="Test Book 10X",
        author="Author",
        isbn="080442957X",
    )
    assert b2.isbn == "080442957X"

    # Valid 13-digit ISBN without hyphens
    b3 = LibraryBookBase(
        school_id=1,
        branch_id=1,
        title="Test Book 13",
        author="Author",
        isbn="9780132350884",
    )
    assert b3.isbn == "9780132350884"


def test_library_book_invalid_isbn():
    # Too short
    with pytest.raises(ValidationError) as exc:
        LibraryBookBase(
            school_id=1,
            branch_id=1,
            title="Short ISBN",
            author="Author",
            isbn="12345",
        )
    assert "ISBN must be either 10 or 13 digits" in str(exc.value)

    # Invalid characters in 13-digit ISBN
    with pytest.raises(ValidationError) as exc:
        LibraryBookBase(
            school_id=1,
            branch_id=1,
            title="Bad Char ISBN",
            author="Author",
            isbn="978013235088A",
        )
    assert "ISBN-13 must contain exactly 13 numeric digits" in str(exc.value)


def test_library_book_publication_year_validation():
    curr_year = datetime.now().year

    # Valid boundary years
    b_min = LibraryBookBase(
        school_id=1, branch_id=1, title="Ancient Book", author="Scholar", publication_year=1500
    )
    assert b_min.publication_year == 1500

    b_future = LibraryBookBase(
        school_id=1, branch_id=1, title="Forthcoming Book", author="Writer", publication_year=curr_year + 1
    )
    assert b_future.publication_year == curr_year + 1

    # Before 1500
    with pytest.raises(ValidationError) as exc:
        LibraryBookBase(
            school_id=1, branch_id=1, title="Too Old", author="Scholar", publication_year=1499
        )
    assert "Publication year must be between 1500 and" in str(exc.value)

    # Too far in future
    with pytest.raises(ValidationError) as exc:
        LibraryBookBase(
            school_id=1, branch_id=1, title="Too Far", author="Writer", publication_year=curr_year + 2
        )
    assert "Publication year must be between 1500 and" in str(exc.value)


def test_library_book_create_and_update():
    create_dto = LibraryBookCreate(
        school_id=1,
        branch_id=1,
        title="Introduction to Algorithms",
        author="Cormen, Leiserson, Rivest, Stein",
        isbn="978-0262033848",
        publisher="MIT Press",
        publication_year=2009,
        location="Rack CS-01, Shelf 2",
        total_copies=5,
        available_copies=5,
    )
    assert create_dto.total_copies == 5
    assert create_dto.available_copies == 5

    update_dto = LibraryBookUpdate(
        location="Rack CS-01, Shelf 4 (Relocated)",
        publication_year=2022,
    )
    assert update_dto.location == "Rack CS-01, Shelf 4 (Relocated)"
    assert update_dto.publication_year == 2022
    assert update_dto.title is None


def test_library_catalog_search_item():
    item = LibraryCatalogSearchItem(
        book_id=10,
        school_id=1,
        branch_id=1,
        title="Clean Code",
        author="Robert C. Martin",
        isbn="978-0132350884",
        publisher="Prentice Hall",
        publication_year=2008,
        location="Rack CS-02, Shelf 1",
        subject="Computer Science",
        category="Technology",
        total_copies=4,
        available_copies=2,
        is_in_stock=True,
    )
    assert item.is_in_stock is True
    assert item.available_copies == 2
