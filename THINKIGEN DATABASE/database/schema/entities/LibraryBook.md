# Entity: library_schema.library_book

## Purpose

Library catalog master per branch — title, author, ISBN, publisher, publication year, physical shelf location, subject, category, and inventory summary counters.

Digital files and cover images: **MongoDB + Blob Storage**, not SQL.

## Scope

Composite candidate key: `school_id` + `branch_id` + `book_id`

## Columns & Definitions

| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| `book_id` | INT IDENTITY(1,1) | NO | - | Primary catalog identifier |
| `school_id` | INT | NO | - | Tenant school ID |
| `branch_id` | INT | NO | - | Campus branch ID |
| `title` | NVARCHAR(200) | NO | - | Title of the publication |
| `author` | NVARCHAR(150) | NO | - | Author(s) / editor(s) |
| `subject` | NVARCHAR(100) | YES | - | Academic subject classification |
| `category` | NVARCHAR(50) | YES | - | Genre / collection category (Textbook, Fiction, Reference) |
| `language` | NVARCHAR(50) | YES | 'English' | Primary text language |
| `edition` | NVARCHAR(50) | YES | - | Edition details (e.g., '11th Edition', 'Revised') |
| `isbn` | NVARCHAR(20) | YES | NULL | Standard International Standard Book Number (ISBN-10 or ISBN-13) |
| `publisher` | NVARCHAR(150) | YES | NULL | Publishing house or academic press |
| `publication_year` | INT | YES | NULL | Year of publication (constrained between 1500 and current year + 1) |
| `location` | NVARCHAR(100) | YES | NULL | Physical shelf/rack/stack location code in the library |
| `description` | NVARCHAR(1000)| YES | - | Synopsis or bibliographic notes |
| `total_copies` | INT | NO | 0 | Total physical inventory count registered |
| `available_copies` | INT | NO | 0 | Circulating copies currently on-shelf |
| `is_active` | BIT | NO | 1 | Active catalog record flag |
| `created_at` | DATETIME2 | NO | SYSUTCDATETIME() | Record creation timestamp |
| `created_by` | INT | NO | - | Creating user ID |
| `updated_at` | DATETIME2 | NO | SYSUTCDATETIME() | Last modification timestamp |
| `updated_by` | INT | YES | NULL | Modifying user ID |

## Constraints

- `PK_library_book`: Primary key on `(book_id)`.
- `UQ_library_book_scope`: Unique candidate key on `(school_id, branch_id, book_id)`.
- `CK_library_book_publication_year`: `CHECK (publication_year IS NULL OR (publication_year >= 1500 AND publication_year <= YEAR(SYSUTCDATETIME()) + 1))`
- `FK_library_book_school`: Foreign key to `core.school(school_id)`.
- `FK_library_book_branch`: Foreign key to `core.school_branch(branch_id)`.

## Indexes

- `IX_library_book_isbn`: Filtered nonclustered index on `(isbn) WHERE isbn IS NOT NULL` for instant barcode/ISBN scans.
- `IX_library_book_location`: Filtered nonclustered index on `(school_id, branch_id, location) WHERE location IS NOT NULL AND is_active = 1` for shelf-reading, rack audits, and inventory mapping.
- `IX_library_book_publisher_year`: Filtered nonclustered index on `(publisher, publication_year) WHERE is_active = 1` for publisher and year analytics.
- `IX_library_book_branch`: Nonclustered index on `(branch_id, is_active) INCLUDE (title, author, subject, category)`.

## Relationships

- **Physical Copies**: Child table `library_schema.library_book_copy` references `(school_id, branch_id, book_id)` via `FK_library_book_copy_book_scope`.
- **Circulation Transactions**: `library_schema.library_book_borrow` tracks loans against specific physical copies.

## KPIs & Inventory Synchronization

- **Total Inventory**: Synchronized with `COUNT(*)` in `library_schema.library_book_copy` where `is_active = 1`.
- **Available Inventory**: Synchronized with `COUNT(*)` in `library_schema.library_book_copy` where `copy_status = 'AVAILABLE'` and `is_active = 1`.
