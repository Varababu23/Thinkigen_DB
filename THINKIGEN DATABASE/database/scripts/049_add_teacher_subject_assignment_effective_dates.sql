/* ==============================================================================
   SCRIPT: 049_add_teacher_subject_assignment_effective_dates.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-27
   
   PURPOSE:
   1. Add effective date tracking columns to teachers_schema.teacher_subject_assignment:
      - effective_from (DATE NOT NULL)
      - effective_to   (DATE NULL)
   2. Establish strict date integrity via CHECK constraint:
      - CK_teacher_subject_assignment_dates (effective_to IS NULL OR effective_to >= effective_from)
   3. Transition uniqueness model:
      - Drop unconditional UQ_teacher_subject_assignment_scope
      - Create filtered unique index UX_teacher_subject_assignment_active_scope
        (WHERE is_active = 1) to enable assignment handover audit history while
        guaranteeing at most one active teacher per subject per section.
   4. Create performance-optimized index IX_teacher_subject_assignment_dates for the
      "Class/Section - Assign Subject Teacher" screen.
   5. Idempotently backfill existing records using academic year bounds from
      management_schema.academic_year (or created_at fallback).
   6. Provide verification assertions and ready-to-run queries simulating the
      "Class/Section - Assign Subject Teacher" administrative UI.

   IDEMPOTENCY:
   Safe to execute repeatedly. All operations check for object / column existence
   before applying DDL changes.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Teacher Subject Assignment Effective Dates (DDL & Backfill)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'teachers_schema')
BEGIN
    THROW 50001, N'Required schema teachers_schema does not exist.', 1;
END;

IF OBJECT_ID(N'teachers_schema.teacher_subject_assignment', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table teachers_schema.teacher_subject_assignment does not exist.', 1;
END;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
BEGIN
    THROW 50003, N'Required schema management_schema does not exist.', 1;
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD COLUMNS (NULLABLE INITIALLY FOR SAFE BACKFILL)
-- ============================================================================
PRINT N'-- Batch 2: Adding columns effective_from and effective_to if missing...';

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NULL
BEGIN
    PRINT N'Adding column effective_from...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD effective_from DATE NULL;
END
ELSE
BEGIN
    PRINT N'Column effective_from already exists.';
END;
GO

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NULL
BEGIN
    PRINT N'Adding column effective_to...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD effective_to DATE NULL;
END
ELSE
BEGIN
    PRINT N'Column effective_to already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL EXISTING RECORDS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling effective dates for existing assignments...';

DECLARE @RowsToUpdate INT;
SELECT @RowsToUpdate = COUNT(1)
FROM teachers_schema.teacher_subject_assignment
WHERE effective_from IS NULL;

IF @RowsToUpdate > 0
BEGIN
    PRINT N'Backfilling ' + CAST(@RowsToUpdate AS NVARCHAR(10)) + N' rows with academic year bounds...';
    
    UPDATE tsa
    SET tsa.effective_from = COALESCE(ay.start_date, CAST(tsa.created_at AS DATE)),
        tsa.effective_to   = ay.end_date
    FROM teachers_schema.teacher_subject_assignment tsa
    LEFT JOIN management_schema.academic_year ay
        ON ay.school_id = tsa.school_id
       AND ay.academic_year_id = tsa.academic_year_id
    WHERE tsa.effective_from IS NULL;

    PRINT N'Backfill completed successfully.';
END
ELSE
BEGIN
    PRINT N'No backfill needed (all rows have effective_from populated).';
END;
GO

-- ============================================================================
-- BATCH 4: APPLY DEFAULT CONSTRAINT AND ENFORCE NOT NULL ON effective_from
-- ============================================================================
PRINT N'-- Batch 4: Configuring default constraint and NOT NULL on effective_from...';

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_teacher_subject_assignment_effective_from'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Adding constraint DF_teacher_subject_assignment_effective_from...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD CONSTRAINT DF_teacher_subject_assignment_effective_from DEFAULT (CAST(SYSUTCDATETIME() AS DATE)) FOR effective_from;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
      AND name = N'effective_from'
      AND is_nullable = 1
)
BEGIN
    PRINT N'Altering effective_from to NOT NULL...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ALTER COLUMN effective_from DATE NOT NULL;
END;
GO

-- ============================================================================
-- BATCH 5: ADD CHECK CONSTRAINT FOR DATE ORDER
-- ============================================================================
PRINT N'-- Batch 5: Adding check constraint CK_teacher_subject_assignment_dates...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_subject_assignment_dates'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Adding CK_teacher_subject_assignment_dates (effective_to IS NULL OR effective_to >= effective_from)...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        WITH CHECK ADD CONSTRAINT CK_teacher_subject_assignment_dates
        CHECK (effective_to IS NULL OR effective_to >= effective_from);
END
ELSE
BEGIN
    PRINT N'Constraint CK_teacher_subject_assignment_dates already exists.';
END;
GO

-- ============================================================================
-- BATCH 6: TRANSITION UNIQUENESS MODEL TO FILTERED ACTIVE INDEX
-- ============================================================================
PRINT N'-- Batch 6: Transitioning uniqueness model to allow assignment handover history...';

IF EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_teacher_subject_assignment_scope'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping legacy UQ_teacher_subject_assignment_scope...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP CONSTRAINT UQ_teacher_subject_assignment_scope;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Creating filtered unique index UX_teacher_subject_assignment_active_scope (WHERE is_active = 1)...';
    CREATE UNIQUE NONCLUSTERED INDEX UX_teacher_subject_assignment_active_scope
        ON teachers_schema.teacher_subject_assignment
        (school_id, branch_id, academic_year_id, class_id, section_id, subject_id)
        WHERE is_active = 1;
END
ELSE
BEGIN
    PRINT N'Filtered index UX_teacher_subject_assignment_active_scope already exists.';
END;
GO

-- ============================================================================
-- BATCH 7: CREATE QUERY PERFORMANCE INDEX FOR CLASS/SECTION SCREEN
-- ============================================================================
PRINT N'-- Batch 7: Creating index IX_teacher_subject_assignment_dates...';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_dates'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Creating nonclustered index IX_teacher_subject_assignment_dates...';
    CREATE NONCLUSTERED INDEX IX_teacher_subject_assignment_dates
        ON teachers_schema.teacher_subject_assignment
        (class_id, section_id, subject_id, effective_from, effective_to)
        INCLUDE (teacher_id, is_active);
END
ELSE
BEGIN
    PRINT N'Index IX_teacher_subject_assignment_dates already exists.';
END;
GO

-- ============================================================================
-- BATCH 8: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 8: Executing verification assertions...';

DECLARE @Errors TABLE (ErrorMessage NVARCHAR(4000));

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NULL
    INSERT INTO @Errors VALUES (N'Column effective_from is missing.');

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NULL
    INSERT INTO @Errors VALUES (N'Column effective_to is missing.');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
      AND name = N'effective_from'
      AND is_nullable = 1
)
    INSERT INTO @Errors VALUES (N'Column effective_from is nullable, expected NOT NULL.');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_subject_assignment_dates'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
    INSERT INTO @Errors VALUES (N'Check constraint CK_teacher_subject_assignment_dates is missing.');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
    INSERT INTO @Errors VALUES (N'Filtered unique index UX_teacher_subject_assignment_active_scope is missing.');

IF EXISTS (
    SELECT 1 FROM teachers_schema.teacher_subject_assignment
    WHERE effective_to < effective_from
)
    INSERT INTO @Errors VALUES (N'Data integrity error: effective_to is earlier than effective_from in one or more rows.');

IF EXISTS (SELECT 1 FROM @Errors)
BEGIN
    SELECT ErrorMessage FROM @Errors;
    THROW 50004, N'Verification FAILED! Review errors above.', 1;
END;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 9: UI SCREEN SIMULATION & VERIFICATION QUERIES
-- ============================================================================
PRINT N'================================================================================';
PRINT N'UI SCREEN QUERY: "Class/Section - Assign Subject Teacher"';
PRINT N'Sample query for Class 1, Section A (class_id = 1, section_id = 1)';
PRINT N'================================================================================';

SELECT
    sc.class_name,
    sec.section_name,
    sub.subject_code,
    sub.subject_name,
    t.teacher_id,
    t.employee_code,
    CONCAT(t.first_name, ' ', COALESCE(t.last_name, '')) AS teacher_full_name,
    t.designation,
    tsa.effective_from,
    tsa.effective_to,
    tsa.is_active,
    CASE
        WHEN tsa.is_active = 1 AND (tsa.effective_to IS NULL OR tsa.effective_to >= CAST(SYSUTCDATETIME() AS DATE))
             AND tsa.effective_from <= CAST(SYSUTCDATETIME() AS DATE)
            THEN N'CURRENT ACTIVE'
        WHEN tsa.is_active = 1 AND tsa.effective_from > CAST(SYSUTCDATETIME() AS DATE)
            THEN N'UPCOMING SCHEDULED'
        WHEN tsa.is_active = 0 OR (tsa.effective_to IS NOT NULL AND tsa.effective_to < CAST(SYSUTCDATETIME() AS DATE))
            THEN N'COMPLETED / HISTORICAL'
        ELSE N'INACTIVE'
    END AS assignment_status
FROM management_schema.class_subject cs
INNER JOIN management_schema.school_class sc
    ON sc.class_id = cs.class_id
INNER JOIN management_schema.subject sub
    ON sub.subject_id = cs.subject_id
CROSS JOIN (
    SELECT section_id, section_name, class_id
    FROM management_schema.section
    WHERE section_id = 1
) sec
LEFT JOIN teachers_schema.teacher_subject_assignment tsa
    ON tsa.class_id = cs.class_id
   AND tsa.section_id = sec.section_id
   AND tsa.subject_id = cs.subject_id
   AND tsa.is_active = 1
LEFT JOIN teachers_schema.teacher t
    ON t.teacher_id = tsa.teacher_id
WHERE cs.class_id = 1
ORDER BY sub.subject_code;
GO

PRINT N'================================================================================';
PRINT N'SUMMARY STATISTICS: Teacher Subject Assignments with Effective Dates';
PRINT N'================================================================================';

SELECT
    ay.year_name AS academic_year_name,
    COUNT(1) AS total_assignments,
    SUM(CASE WHEN tsa.is_active = 1 THEN 1 ELSE 0 END) AS active_assignments,
    SUM(CASE WHEN tsa.is_active = 0 THEN 1 ELSE 0 END) AS historical_assignments,
    MIN(tsa.effective_from) AS earliest_effective_from,
    MAX(tsa.effective_from) AS latest_effective_from,
    MIN(tsa.effective_to) AS earliest_effective_to,
    MAX(tsa.effective_to) AS latest_effective_to
FROM teachers_schema.teacher_subject_assignment tsa
INNER JOIN management_schema.academic_year ay
    ON ay.school_id = tsa.school_id
   AND ay.academic_year_id = tsa.academic_year_id
GROUP BY ay.year_name;
GO

PRINT N'================================================================================';
PRINT N'SCRIPT 049 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
