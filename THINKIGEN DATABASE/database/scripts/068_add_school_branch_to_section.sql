/* ==============================================================================
   SCRIPT: 068_add_school_branch_to_section.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   DATE:   2026-12-17

   PURPOSE:
   1. Add school_id and branch_id columns to management_schema.section.
   2. Ensure parent candidate keys (UQ_branch_school_scope and
      UQ_school_class_branch_scope) exist before composite FK creation.
   3. Backfill / synchronize school_id and branch_id on all existing mock data
      rows in management_schema.section from management_schema.school_class.
   4. Enforce NOT NULL, foreign keys (FK_section_school, FK_section_branch,
      FK_section_branch_scope, FK_section_class_branch_scope), unique constraints
      (UQ_section_branch_class_name, UQ_section_branch_scope), and index
      (IX_section_branch_active).

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS without dropping existing data.
============================================================================== */

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Add school_id & branch_id to management_schema.section';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT CHECKS, PARENT KEYS & ADD COLUMNS (NULLABLE FIRST)
-- ============================================================================
IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
    THROW 50001, N'Required table management_schema.school does not exist.', 1;

IF OBJECT_ID(N'management_schema.branch', N'U') IS NULL
    THROW 50002, N'Required table management_schema.branch does not exist.', 1;

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NULL
    THROW 50003, N'Required table management_schema.school_class does not exist.', 1;

IF OBJECT_ID(N'management_schema.section', N'U') IS NULL
    THROW 50004, N'Required table management_schema.section does not exist.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_branch_school_scope'
      AND object_id = OBJECT_ID(N'management_schema.branch')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope
        ON management_schema.branch (school_id, branch_id);
    PRINT N'Created index UQ_branch_school_scope on management_schema.branch.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_school_class_branch_scope
        ON management_schema.school_class (school_id, branch_id, class_id);
    PRINT N'Created index UQ_school_class_branch_scope on management_schema.school_class.';
END;

IF COL_LENGTH(N'management_schema.section', N'school_id') IS NULL
BEGIN
    ALTER TABLE management_schema.section
        ADD school_id BIGINT NULL;
    PRINT N'Added column management_schema.section.school_id (nullable for backfill).';
END
ELSE
BEGIN
    PRINT N'Column management_schema.section.school_id already exists.';
END;

IF COL_LENGTH(N'management_schema.section', N'branch_id') IS NULL
BEGIN
    ALTER TABLE management_schema.section
        ADD branch_id BIGINT NULL;
    PRINT N'Added column management_schema.section.branch_id (nullable for backfill).';
END
ELSE
BEGIN
    PRINT N'Column management_schema.section.branch_id already exists.';
END;
GO

-- ============================================================================
-- BATCH 2: BACKFILL / SYNC EXISTING MOCK DATA FROM school_class
-- ============================================================================
BEGIN TRANSACTION;

UPDATE s
SET
    s.school_id = sc.school_id,
    s.branch_id = sc.branch_id,
    s.updated_at = SYSUTCDATETIME()
FROM management_schema.section AS s
INNER JOIN management_schema.school_class AS sc
    ON sc.class_id = s.class_id
WHERE s.school_id IS NULL
   OR s.branch_id IS NULL
   OR s.school_id <> sc.school_id
   OR s.branch_id <> sc.branch_id;

DECLARE @UpdatedRows INT = @@ROWCOUNT;
PRINT N'Synchronized school_id and branch_id on ' + CAST(@UpdatedRows AS NVARCHAR(20)) + N' section row(s) from school_class.';

IF EXISTS (SELECT 1 FROM management_schema.section WHERE school_id IS NULL OR branch_id IS NULL)
BEGIN
    ROLLBACK TRANSACTION;
    THROW 50005, N'Backfill failed: orphan section row(s) without matching school_class still have NULL school_id or branch_id.', 1;
END;

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BATCH 3: ENFORCE NOT NULL, FOREIGN KEYS, UNIQUE CONSTRAINTS & INDEXES
-- ============================================================================
IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name = N'school_id'
      AND is_nullable = 1
)
BEGIN
    ALTER TABLE management_schema.section
        ALTER COLUMN school_id BIGINT NOT NULL;
    PRINT N'Altered management_schema.section.school_id to NOT NULL.';
END;

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name = N'branch_id'
      AND is_nullable = 1
)
BEGIN
    ALTER TABLE management_schema.section
        ALTER COLUMN branch_id BIGINT NOT NULL;
    PRINT N'Altered management_schema.section.branch_id to NOT NULL.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_school'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    ALTER TABLE management_schema.section
        ADD CONSTRAINT FK_section_school
        FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id);
    PRINT N'Added FK_section_school.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_branch'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    ALTER TABLE management_schema.section
        ADD CONSTRAINT FK_section_branch
        FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id);
    PRINT N'Added FK_section_branch.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    ALTER TABLE management_schema.section
        ADD CONSTRAINT FK_section_branch_scope
        FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id);
    PRINT N'Added FK_section_branch_scope.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_class_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    ALTER TABLE management_schema.section
        ADD CONSTRAINT FK_section_class_branch_scope
        FOREIGN KEY (school_id, branch_id, class_id) REFERENCES management_schema.school_class (school_id, branch_id, class_id);
    PRINT N'Added FK_section_class_branch_scope.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_section_branch_class_name'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
   AND NOT EXISTS (
       SELECT 1 FROM sys.indexes
       WHERE name = N'UQ_section_branch_class_name'
         AND object_id = OBJECT_ID(N'management_schema.section')
   )
BEGIN
    ALTER TABLE management_schema.section
        ADD CONSTRAINT UQ_section_branch_class_name
        UNIQUE NONCLUSTERED (school_id, branch_id, class_id, section_name);
    PRINT N'Added UQ_section_branch_class_name.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_section_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_section_branch_scope
        ON management_schema.section (school_id, branch_id, class_id, section_id);
    PRINT N'Created index UQ_section_branch_scope.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_branch_active'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_section_branch_active
        ON management_schema.section (school_id, branch_id, is_active)
        INCLUDE (section_id, class_id, section_name, room_number, capacity);
    PRINT N'Created index IX_section_branch_active.';
END;
GO

-- ============================================================================
-- BATCH 4: VERIFICATION OUTPUT
-- ============================================================================
SELECT
    s.section_id,
    s.school_id,
    s.branch_id,
    b.branch_name,
    s.class_id,
    sc.class_name,
    s.section_name,
    s.room_number,
    s.capacity,
    s.is_active
FROM management_schema.section AS s
INNER JOIN management_schema.school_class AS sc
    ON sc.school_id = s.school_id
   AND sc.branch_id = s.branch_id
   AND sc.class_id = s.class_id
INNER JOIN management_schema.branch AS b
    ON b.school_id = s.school_id
   AND b.branch_id = s.branch_id
ORDER BY s.school_id, s.branch_id, sc.display_order, s.class_id, s.section_name;
GO
