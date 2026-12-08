/* ==============================================================================
   SCRIPT: 059_add_school_class_branch_id_and_rename.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-07

   PURPOSE:
   1. Add branch_id (BIGINT NOT NULL) to management_schema.school_class so each
      class row is explicitly bound to its campus branch in management_schema.branch.
   2. Backfill branch_id on existing rows using suffix metadata, child-table
      usage (class_subject, student, exam, timetable), and branch fallback.
   3. Enforce referential integrity:
      - FK_school_class_branch       -> management_schema.branch (branch_id)
      - FK_school_class_branch_scope -> management_schema.branch (school_id, branch_id)
   4. Replace global school uniqueness UQ_school_class_school_name (school_id, class_name)
      with branch-scoped UQ_school_class_branch_name (school_id, branch_id, class_name)
      so every branch can independently have 'Class 1' through 'Class 10'.
   5. Preserve UQ_school_class_school_scope (school_id, class_id) for all child
      composite FKs, and add UQ_school_class_branch_scope + IX_school_class_branch_active.
   6. Rename existing class names such as 'Class 1 - Central' / 'Class 1 - North'
      to clean 'Class 1' .. 'Class 10' without campus suffixes.
   7. Execute verification assertions and print the final class-to-branch mapping.

   IDEMPOTENCY:
   Safe to execute repeatedly in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: school_class.branch_id, Branch FK & Clean Class Names';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION & BRANCH SCOPE KEY
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
    THROW 50001, N'Required schema management_schema does not exist.', 1;

IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
    THROW 50002, N'Required table management_schema.school does not exist.', 1;

IF OBJECT_ID(N'management_schema.branch', N'U') IS NULL
    THROW 50003, N'Required table management_schema.branch does not exist.', 1;

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NULL
    THROW 50004, N'Required table management_schema.school_class does not exist.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_branch_school_scope'
      AND object_id = OBJECT_ID(N'management_schema.branch')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope
        ON management_schema.branch (school_id, branch_id);
    PRINT N'Created scope index UQ_branch_school_scope on management_schema.branch.';
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD branch_id COLUMN (NULLABLE INITIALLY FOR SAFE BACKFILL)
-- ============================================================================
PRINT N'-- Batch 2: Adding branch_id column to management_schema.school_class...';

IF COL_LENGTH(N'management_schema.school_class', N'branch_id') IS NULL
BEGIN
    ALTER TABLE management_schema.school_class
        ADD branch_id BIGINT NULL;
    PRINT N'Column branch_id (BIGINT NULL) added to management_schema.school_class.';
END
ELSE
BEGIN
    PRINT N'Column branch_id already exists on management_schema.school_class.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL branch_id FOR EXISTING ROWS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling branch_id on existing school_class rows...';

IF EXISTS (SELECT 1 FROM management_schema.school_class WHERE branch_id IS NULL)
BEGIN
    BEGIN TRANSACTION;

    CREATE TABLE #sc_branch_hint (
        class_id  BIGINT NOT NULL,
        branch_id BIGINT NOT NULL
    );

    IF OBJECT_ID(N'management_schema.class_subject', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT cs.class_id, cs.branch_id
            FROM management_schema.class_subject cs
            WHERE cs.branch_id IS NOT NULL;';

    IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT st.class_id, st.branch_id
            FROM student_schema.student st
            WHERE st.branch_id IS NOT NULL AND st.class_id IS NOT NULL;';

    IF OBJECT_ID(N'management_schema.exam', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT ex.class_id, ex.branch_id
            FROM management_schema.exam ex
            WHERE ex.branch_id IS NOT NULL AND ex.class_id IS NOT NULL;';

    IF OBJECT_ID(N'management_schema.timetable', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT tt.class_id, tt.branch_id
            FROM management_schema.timetable tt
            WHERE tt.branch_id IS NOT NULL AND tt.class_id IS NOT NULL;';

    ;WITH RankedHint AS (
        SELECT
            h.class_id,
            h.branch_id,
            ROW_NUMBER() OVER (PARTITION BY h.class_id ORDER BY COUNT(*) DESC, h.branch_id ASC) AS rn
        FROM #sc_branch_hint h
        GROUP BY h.class_id, h.branch_id
    ),
    SchoolBranches AS (
        SELECT
            b.school_id,
            b.branch_id,
            b.branch_code,
            b.branch_name,
            ROW_NUMBER() OVER (PARTITION BY b.school_id ORDER BY b.branch_id ASC) AS branch_seq
        FROM management_schema.branch b
    ),
    Inferred AS (
        SELECT
            sc.class_id,
            COALESCE(
                -- 1. Match explicit legacy campus suffix inside class_name
                CASE
                    WHEN sc.class_name LIKE N'% - Central'
                        THEN (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND (sb.branch_code = N'BR-01' OR sb.branch_name LIKE N'Central%') ORDER BY sb.branch_id)
                    WHEN sc.class_name LIKE N'% - North'
                        THEN (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND (sb.branch_code = N'BR-02' OR sb.branch_name LIKE N'North%') ORDER BY sb.branch_id)
                    WHEN sc.class_name LIKE N'% - City'
                        THEN (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND sb.branch_name LIKE N'City%' ORDER BY sb.branch_id)
                    WHEN sc.class_name LIKE N'% - Lake'
                        THEN (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND sb.branch_name LIKE N'Lake%' ORDER BY sb.branch_id)
                END,
                -- 2. Majority branch observed in referencing child tables
                (SELECT rh.branch_id FROM RankedHint rh WHERE rh.class_id = sc.class_id AND rh.rn = 1),
                -- 3. Default mock-seed ID layout fallback (11..20 -> 2nd branch, else 1st branch)
                CASE
                    WHEN sc.class_id BETWEEN 11 AND 20
                        THEN COALESCE(
                            (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND sb.branch_seq = 2),
                            (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND sb.branch_seq = 1)
                        )
                    ELSE (SELECT TOP 1 sb.branch_id FROM SchoolBranches sb WHERE sb.school_id = sc.school_id AND sb.branch_seq = 1)
                END
            ) AS target_branch_id
        FROM management_schema.school_class sc
        WHERE sc.branch_id IS NULL
    )
    UPDATE sc
    SET sc.branch_id = i.target_branch_id,
        sc.updated_at = SYSUTCDATETIME()
    FROM management_schema.school_class sc
    INNER JOIN Inferred i ON i.class_id = sc.class_id
    WHERE sc.branch_id IS NULL
      AND i.target_branch_id IS NOT NULL;

    DECLARE @UpdatedBranchRows INT = @@ROWCOUNT;
    DROP TABLE #sc_branch_hint;

    COMMIT TRANSACTION;
    PRINT CONCAT(N'Backfilled branch_id on ', @UpdatedBranchRows, N' school_class row(s).');
END
ELSE
BEGIN
    PRINT N'All school_class rows already have branch_id populated.';
END;
GO

-- ============================================================================
-- BATCH 4: ENFORCE NOT NULL & BRANCH FOREIGN KEYS
-- ============================================================================
PRINT N'-- Batch 4: Enforcing NOT NULL and adding branch foreign keys...';

IF EXISTS (SELECT 1 FROM management_schema.school_class WHERE branch_id IS NULL)
    THROW 50005, N'Cannot set branch_id NOT NULL: some management_schema.school_class rows still have NULL branch_id.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.school_class sc
    LEFT JOIN management_schema.branch b
        ON b.school_id = sc.school_id
       AND b.branch_id = sc.branch_id
    WHERE b.branch_id IS NULL
)
    THROW 50006, N'Data integrity error: one or more school_class rows reference a branch_id that does not belong to the same school_id.', 1;

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.school_class')
      AND name = N'branch_id'
      AND is_nullable = 1
)
BEGIN
    ALTER TABLE management_schema.school_class
        ALTER COLUMN branch_id BIGINT NOT NULL;
    PRINT N'Altered management_schema.school_class.branch_id to BIGINT NOT NULL.';
END
ELSE
BEGIN
    PRINT N'Column branch_id is already NOT NULL.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    ALTER TABLE management_schema.school_class
        ADD CONSTRAINT FK_school_class_branch
        FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id);
    PRINT N'Foreign key FK_school_class_branch created.';
END
ELSE
BEGIN
    PRINT N'Foreign key FK_school_class_branch already exists.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    ALTER TABLE management_schema.school_class
        ADD CONSTRAINT FK_school_class_branch_scope
        FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id);
    PRINT N'Composite foreign key FK_school_class_branch_scope created.';
END
ELSE
BEGIN
    PRINT N'Composite foreign key FK_school_class_branch_scope already exists.';
END;
GO

-- ============================================================================
-- BATCH 5: DROP SCHOOL-WIDE NAME CONSTRAINT, RENAME CLASSES & ADD BRANCH UNIQUE KEY
-- ============================================================================
PRINT N'-- Batch 5: Dropping global class_name constraint, renaming classes, and applying branch-scoped uniqueness...';

BEGIN TRANSACTION;

-- 5.1 Drop old school-level unique constraint/index BEFORE stripping campus suffixes
IF EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_school_class_school_name'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    ALTER TABLE management_schema.school_class
        DROP CONSTRAINT UQ_school_class_school_name;
    PRINT N'Dropped old constraint UQ_school_class_school_name.';
END
ELSE IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_school_name'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    DROP INDEX UQ_school_class_school_name ON management_schema.school_class;
    PRINT N'Dropped old index UQ_school_class_school_name.';
END;

-- 5.2 Strip legacy campus suffixes (e.g., 'Class 1 - Central', 'Class 1 - North' -> 'Class 1')
;WITH Cleaned AS (
    SELECT
        sc.class_id,
        sc.school_id,
        sc.branch_id,
        sc.class_name,
        LTRIM(RTRIM(LEFT(sc.class_name, CHARINDEX(N' - ', sc.class_name) - 1))) AS new_class_name
    FROM management_schema.school_class sc
    WHERE sc.class_name LIKE N'Class [0-9]% - %'
      AND CHARINDEX(N' - ', sc.class_name) > 1
)
UPDATE sc
SET sc.class_name = c.new_class_name,
    sc.updated_at = SYSUTCDATETIME()
FROM management_schema.school_class sc
INNER JOIN Cleaned c ON c.class_id = sc.class_id
WHERE sc.class_name <> c.new_class_name
  AND NOT EXISTS (
      SELECT 1
      FROM management_schema.school_class existing
      WHERE existing.school_id = sc.school_id
        AND existing.branch_id = sc.branch_id
        AND existing.class_name = c.new_class_name
        AND existing.class_id <> sc.class_id
  );

DECLARE @RenamedRows INT = @@ROWCOUNT;
PRINT CONCAT(N'Renamed ', @RenamedRows, N' school_class row(s) to clean class names.');

IF EXISTS (
    SELECT 1
    FROM management_schema.school_class
    GROUP BY school_id, branch_id, class_name
    HAVING COUNT(*) > 1
)
BEGIN
    SELECT school_id, branch_id, class_name, COUNT(*) AS duplicate_count
    FROM management_schema.school_class
    GROUP BY school_id, branch_id, class_name
    HAVING COUNT(*) > 1;
    ROLLBACK TRANSACTION;
    THROW 50007, N'Duplicate (school_id, branch_id, class_name) values exist after rename. Resolve duplicates shown above before applying UQ_school_class_branch_name.', 1;
END;

-- 5.3 Create branch-scoped class_name unique constraint
IF NOT EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_school_class_branch_name'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
   AND NOT EXISTS (
       SELECT 1 FROM sys.indexes
       WHERE name = N'UQ_school_class_branch_name'
         AND object_id = OBJECT_ID(N'management_schema.school_class')
   )
BEGIN
    ALTER TABLE management_schema.school_class
        ADD CONSTRAINT UQ_school_class_branch_name UNIQUE NONCLUSTERED (school_id, branch_id, class_name);
    PRINT N'Created constraint UQ_school_class_branch_name (school_id, branch_id, class_name).';
END
ELSE
BEGIN
    PRINT N'Constraint UQ_school_class_branch_name already exists.';
END;

-- 5.4 Preserve school-scope key and add branch-scope key + covering index
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_school_scope'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_school_class_school_scope
        ON management_schema.school_class (school_id, class_id);
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_school_class_branch_scope
        ON management_schema.school_class (school_id, branch_id, class_id);
    PRINT N'Created index UQ_school_class_branch_scope (school_id, branch_id, class_id).';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_school_class_branch_active'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_school_class_branch_active
        ON management_schema.school_class (school_id, branch_id, is_active, display_order)
        INCLUDE (class_id, class_name);
    PRINT N'Created covering index IX_school_class_branch_active.';
END;

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BATCH 6: VERIFICATION ASSERTIONS & AUDIT REPORT
-- ============================================================================
PRINT N'-- Batch 6: Running verification assertions...';

IF COL_LENGTH(N'management_schema.school_class', N'branch_id') IS NULL
    THROW 50008, N'Verification FAILED: branch_id missing on management_schema.school_class.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    THROW 50009, N'Verification FAILED: FK_school_class_branch missing.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    THROW 50010, N'Verification FAILED: FK_school_class_branch_scope missing.', 1;

IF EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_school_class_school_name'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    THROW 50011, N'Verification FAILED: legacy UQ_school_class_school_name still exists.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_branch_name'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
    THROW 50012, N'Verification FAILED: UQ_school_class_branch_name missing.', 1;

IF EXISTS (
    SELECT 1 FROM management_schema.school_class
    WHERE class_name LIKE N'Class [0-9]% - %'
)
    THROW 50013, N'Verification FAILED: one or more school_class rows still retain a campus suffix.', 1;

PRINT N'ALL VERIFICATION ASSERTIONS PASSED.';
PRINT N'';
PRINT N'=== AUDIT: management_schema.school_class WITH BRANCH MAPPING ===';

SELECT
    sc.class_id,
    sc.school_id,
    sc.branch_id,
    b.branch_code,
    b.branch_name,
    sc.class_name,
    sc.display_order,
    sc.is_active
FROM management_schema.school_class sc
INNER JOIN management_schema.branch b
    ON b.school_id = sc.school_id
   AND b.branch_id = sc.branch_id
ORDER BY sc.school_id, sc.branch_id, sc.display_order, sc.class_id;
GO
