/* Module: 036_library_book_metadata_rollback (library domain) */
/*
    Rollback:  036_library_book_metadata_rollback
    Purpose:   Reverts changes made by migration 036:
               - Drops index IX_library_book_publisher_year.
               - Drops index IX_library_book_location.
               - Drops index IX_library_book_isbn.
               - Drops check constraint CK_library_book_publication_year.
               - Drops columns location, publication_year, publisher, and isbn
                 from library_schema.library_book.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 036: Library Book Metadata...';
PRINT N'========================================================================';

-- 1. Drop indexes
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_publisher_year'
      AND object_id = OBJECT_ID(N'library_schema.library_book')
)
BEGIN
    PRINT N'Dropping index IX_library_book_publisher_year...';
    DROP INDEX IX_library_book_publisher_year ON library_schema.library_book;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_location'
      AND object_id = OBJECT_ID(N'library_schema.library_book')
)
BEGIN
    PRINT N'Dropping index IX_library_book_location...';
    DROP INDEX IX_library_book_location ON library_schema.library_book;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_isbn'
      AND object_id = OBJECT_ID(N'library_schema.library_book')
)
BEGIN
    PRINT N'Dropping index IX_library_book_isbn...';
    DROP INDEX IX_library_book_isbn ON library_schema.library_book;
END;
GO

-- 2. Drop check constraint
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_publication_year'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book')
)
BEGIN
    PRINT N'Dropping constraint CK_library_book_publication_year...';
    ALTER TABLE library_schema.library_book
        DROP CONSTRAINT CK_library_book_publication_year;
END;
GO

-- 3. Drop columns
IF COL_LENGTH(N'library_schema.library_book', N'location') IS NOT NULL
BEGIN
    PRINT N'Dropping column location...';
    ALTER TABLE library_schema.library_book
        DROP COLUMN location;
END;
GO

IF COL_LENGTH(N'library_schema.library_book', N'publication_year') IS NOT NULL
BEGIN
    PRINT N'Dropping column publication_year...';
    ALTER TABLE library_schema.library_book
        DROP COLUMN publication_year;
END;
GO

IF COL_LENGTH(N'library_schema.library_book', N'publisher') IS NOT NULL
BEGIN
    PRINT N'Dropping column publisher...';
    ALTER TABLE library_schema.library_book
        DROP COLUMN publisher;
END;
GO

IF COL_LENGTH(N'library_schema.library_book', N'isbn') IS NOT NULL
BEGIN
    PRINT N'Dropping column isbn...';
    ALTER TABLE library_schema.library_book
        DROP COLUMN isbn;
END;
GO

PRINT N'Rollback 036 completed successfully.';
GO
