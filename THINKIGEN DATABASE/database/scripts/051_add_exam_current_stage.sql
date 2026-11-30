/* ==============================================================================
   SCRIPT: 051_add_exam_current_stage.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-28
   
   PURPOSE:
   1. Add lifecycle stepper stage tracking columns to management_schema.exam:
      - current_stage (NVARCHAR(30) NOT NULL DEFAULT 'CREATE_AND_CONFIGURE')
      - stage_updated_at (DATETIME2(0) NULL DEFAULT SYSUTCDATETIME())
   2. Establish strict stage domain integrity via CHECK constraint:
      - CK_exam_current_stage restricting values to:
        * 'CREATE_AND_CONFIGURE' (Step 1: Create and Configure)
        * 'SCHEDULE_AND_ANNOUNCE' (Step 2: Schedule and Announce)
        * 'EVALUATION'           (Step 3: Evaluation)
        * 'PUBLISHED_RESULTS'    (Step 4: Published Results)
   3. Create performance-optimized index IX_exam_academic_stage for dashboard stage filtering.
   4. Idempotently backfill existing records according to operational status:
      - COMPLETED exams -> 'PUBLISHED_RESULTS'
      - PUBLISHED upcoming exams -> 'SCHEDULE_AND_ANNOUNCE'
      - DRAFT exams -> 'CREATE_AND_CONFIGURE'
   5. Create companion view management_schema.vw_exam_stage_details comparing
      stored stage against transactional schedule/results data.
   6. Provide verification assertions and ready-to-run queries reporting on
      examination management stages across all campuses.

   IDEMPOTENCY:
   Safe to execute repeatedly. All operations check for object / column existence
   before applying DDL changes.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Examination Management Current Stage (DDL & Backfill)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
BEGIN
    THROW 50001, N'Required schema management_schema does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.exam', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table management_schema.exam does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NULL
BEGIN
    THROW 50003, N'Required table management_schema.exam_schedule does not exist.', 1;
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD COLUMNS (NULLABLE INITIALLY FOR SAFE BACKFILL)
-- ============================================================================
PRINT N'-- Batch 2: Adding columns current_stage and stage_updated_at if missing...';

IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NULL
BEGIN
    PRINT N'Adding column current_stage...';
    ALTER TABLE management_schema.exam
        ADD current_stage NVARCHAR(30) NULL;
END
ELSE
BEGIN
    PRINT N'Column current_stage already exists.';
END;
GO

IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NULL
BEGIN
    PRINT N'Adding column stage_updated_at...';
    ALTER TABLE management_schema.exam
        ADD stage_updated_at DATETIME2(0) NULL;
END
ELSE
BEGIN
    PRINT N'Column stage_updated_at already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL EXISTING RECORDS ACCORDING TO OPERATIONAL STATUS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling current_stage and stage_updated_at...';

DECLARE @RowsNeedingUpdate INT;
SELECT @RowsNeedingUpdate = COUNT(1)
FROM management_schema.exam
WHERE current_stage IS NULL;

IF @RowsNeedingUpdate > 0
BEGIN
    PRINT N'Backfilling ' + CAST(@RowsNeedingUpdate AS NVARCHAR(10)) + N' exam rows based on operational status...';

    UPDATE management_schema.exam
    SET 
        current_stage = CASE
            WHEN status = N'COMPLETED' THEN N'PUBLISHED_RESULTS'
            WHEN status = N'PUBLISHED' THEN N'SCHEDULE_AND_ANNOUNCE'
            ELSE N'CREATE_AND_CONFIGURE'
        END,
        stage_updated_at = COALESCE(updated_at, created_at, SYSUTCDATETIME())
    WHERE current_stage IS NULL;

    PRINT N'Backfill completed successfully.';
END
ELSE
BEGIN
    PRINT N'No backfill needed (all exam rows already have current_stage populated).';
END;
GO

-- ============================================================================
-- BATCH 4: CONFIGURE DEFAULT CONSTRAINTS AND ENFORCE NOT NULL ON current_stage
-- ============================================================================
PRINT N'-- Batch 4: Configuring default constraints and NOT NULL...';

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Adding constraint DF_exam_current_stage...';
    ALTER TABLE management_schema.exam
        ADD CONSTRAINT DF_exam_current_stage DEFAULT (N'CREATE_AND_CONFIGURE') FOR current_stage;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_exam_stage_updated_at'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Adding constraint DF_exam_stage_updated_at...';
    ALTER TABLE management_schema.exam
        ADD CONSTRAINT DF_exam_stage_updated_at DEFAULT (SYSUTCDATETIME()) FOR stage_updated_at;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.exam')
      AND name = N'current_stage'
      AND is_nullable = 1
)
BEGIN
    PRINT N'Altering current_stage to NOT NULL...';
    ALTER TABLE management_schema.exam
        ALTER COLUMN current_stage NVARCHAR(30) NOT NULL;
END;
GO

-- ============================================================================
-- BATCH 5: ADD CHECK CONSTRAINT FOR 4 VALID STAGES
-- ============================================================================
PRINT N'-- Batch 5: Adding check constraint CK_exam_current_stage...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Adding CK_exam_current_stage...';
    ALTER TABLE management_schema.exam
        WITH CHECK ADD CONSTRAINT CK_exam_current_stage
        CHECK (current_stage IN (
            N'CREATE_AND_CONFIGURE',
            N'SCHEDULE_AND_ANNOUNCE',
            N'EVALUATION',
            N'PUBLISHED_RESULTS'
        ));
END
ELSE
BEGIN
    PRINT N'Constraint CK_exam_current_stage already exists.';
END;
GO

-- ============================================================================
-- BATCH 6: CREATE INDEX ON current_stage
-- ============================================================================
PRINT N'-- Batch 6: Creating index IX_exam_academic_stage...';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Creating nonclustered index IX_exam_academic_stage...';
    CREATE NONCLUSTERED INDEX IX_exam_academic_stage
        ON management_schema.exam (school_id, branch_id, academic_year_id, current_stage)
        INCLUDE (class_id, section_id, exam_name, status, start_date, end_date)
        WHERE is_active = 1;
END
ELSE
BEGIN
    PRINT N'Index IX_exam_academic_stage already exists.';
END;
GO

-- ============================================================================
-- BATCH 7: CREATE OR REPLACE DIAGNOSTIC VIEW
-- ============================================================================
PRINT N'-- Batch 7: Creating diagnostic view management_schema.vw_exam_stage_details...';

IF OBJECT_ID(N'management_schema.vw_exam_stage_details', N'V') IS NOT NULL
BEGIN
    DROP VIEW management_schema.vw_exam_stage_details;
END;
GO

CREATE VIEW management_schema.vw_exam_stage_details
AS
SELECT
    e.exam_id,
    e.school_id,
    e.branch_id,
    e.academic_year_id,
    e.class_id,
    sc.class_name,
    e.section_id,
    sec.section_name,
    e.exam_name,
    e.exam_category,
    e.start_date,
    e.end_date,
    e.status,
    e.current_stage,
    e.stage_updated_at,
    ISNULL(sched.scheduled_papers_count, 0) AS scheduled_papers_count,
    ISNULL(res.results_recorded_count, 0)   AS results_recorded_count,
    ISNULL(res.results_published_count, 0)  AS results_published_count,
    CASE
        WHEN ISNULL(res.results_published_count, 0) > 0 AND e.status = N'COMPLETED'
            THEN N'PUBLISHED_RESULTS'
        WHEN ISNULL(res.results_recorded_count, 0) > 0 OR CAST(SYSUTCDATETIME() AS DATE) >= e.start_date
            THEN N'EVALUATION'
        WHEN ISNULL(sched.scheduled_papers_count, 0) > 0
            THEN N'SCHEDULE_AND_ANNOUNCE'
        ELSE N'CREATE_AND_CONFIGURE'
    END AS computed_stage,
    CASE
        WHEN e.current_stage = CASE
            WHEN ISNULL(res.results_published_count, 0) > 0 AND e.status = N'COMPLETED'
                THEN N'PUBLISHED_RESULTS'
            WHEN ISNULL(res.results_recorded_count, 0) > 0 OR CAST(SYSUTCDATETIME() AS DATE) >= e.start_date
                THEN N'EVALUATION'
            WHEN ISNULL(sched.scheduled_papers_count, 0) > 0
                THEN N'SCHEDULE_AND_ANNOUNCE'
            ELSE N'CREATE_AND_CONFIGURE'
        END THEN CAST(1 AS BIT)
        ELSE CAST(0 AS BIT)
    END AS is_stage_synchronized,
    e.is_active
FROM management_schema.exam e
INNER JOIN management_schema.school_class sc
    ON sc.class_id = e.class_id
INNER JOIN management_schema.section sec
    ON sec.section_id = e.section_id
LEFT JOIN (
    SELECT exam_id, COUNT(1) AS scheduled_papers_count
    FROM management_schema.exam_schedule
    WHERE is_active = 1
    GROUP BY exam_id
) sched
    ON sched.exam_id = e.exam_id
LEFT JOIN (
    SELECT
        es.exam_id,
        COUNT(er.exam_result_id) AS results_recorded_count,
        SUM(CASE WHEN er.published_at IS NOT NULL THEN 1 ELSE 0 END) AS results_published_count
    FROM management_schema.exam_schedule es
    INNER JOIN student_schema.exam_result er
        ON er.exam_schedule_id = es.exam_schedule_id
    WHERE es.is_active = 1 AND er.is_active = 1
    GROUP BY es.exam_id
) res
    ON res.exam_id = e.exam_id;
GO

-- ============================================================================
-- BATCH 8: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 8: Executing verification assertions...';

DECLARE @Errors TABLE (ErrorMessage NVARCHAR(4000));

IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NULL
    INSERT INTO @Errors VALUES (N'Column current_stage is missing.');

IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NULL
    INSERT INTO @Errors VALUES (N'Column stage_updated_at is missing.');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.exam')
      AND name = N'current_stage'
      AND is_nullable = 1
)
    INSERT INTO @Errors VALUES (N'Column current_stage is nullable, expected NOT NULL.');

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
    INSERT INTO @Errors VALUES (N'Default constraint DF_exam_current_stage is missing.');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
    INSERT INTO @Errors VALUES (N'Check constraint CK_exam_current_stage is missing.');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
    INSERT INTO @Errors VALUES (N'Index IX_exam_academic_stage is missing.');

IF OBJECT_ID(N'management_schema.vw_exam_stage_details', N'V') IS NULL
    INSERT INTO @Errors VALUES (N'View management_schema.vw_exam_stage_details is missing.');

IF EXISTS (
    SELECT 1 FROM management_schema.exam
    WHERE current_stage NOT IN (
        N'CREATE_AND_CONFIGURE',
        N'SCHEDULE_AND_ANNOUNCE',
        N'EVALUATION',
        N'PUBLISHED_RESULTS'
    )
)
    INSERT INTO @Errors VALUES (N'Data integrity error: current_stage contains disallowed values.');

IF EXISTS (SELECT 1 FROM @Errors)
BEGIN
    SELECT ErrorMessage FROM @Errors;
    THROW 50004, N'Verification FAILED! Review errors above.', 1;
END;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 9: STAGE BREAKDOWN & STEPPER SUMMARY REPORT
-- ============================================================================
PRINT N'================================================================================';
PRINT N'REPORT: Examination Stage Breakdown & Lifecycle Stepper Status';
PRINT N'================================================================================';

SELECT
    e.current_stage,
    CASE e.current_stage
        WHEN N'CREATE_AND_CONFIGURE' THEN N'Step 1: Create and Configure'
        WHEN N'SCHEDULE_AND_ANNOUNCE' THEN N'Step 2: Schedule and Announce'
        WHEN N'EVALUATION'           THEN N'Step 3: Evaluation'
        WHEN N'PUBLISHED_RESULTS'    THEN N'Step 4: Published Results'
    END AS stage_display_label,
    COUNT(1) AS total_exams,
    MIN(e.start_date) AS earliest_exam_start,
    MAX(e.end_date)   AS latest_exam_end
FROM management_schema.exam e
GROUP BY e.current_stage
ORDER BY 
    CASE e.current_stage
        WHEN N'CREATE_AND_CONFIGURE' THEN 1
        WHEN N'SCHEDULE_AND_ANNOUNCE' THEN 2
        WHEN N'EVALUATION'           THEN 3
        WHEN N'PUBLISHED_RESULTS'    THEN 4
    END;
GO

PRINT N'================================================================================';
PRINT N'SAMPLE QUERY: Active Examination Stepper Cards (e.g. Class 1, Section A)';
PRINT N'================================================================================';

SELECT
    v.exam_id,
    v.class_name,
    v.section_name,
    v.exam_name,
    v.exam_category,
    v.start_date,
    v.end_date,
    v.status,
    v.current_stage,
    v.stage_updated_at,
    v.scheduled_papers_count,
    v.results_recorded_count,
    v.results_published_count,
    v.computed_stage,
    v.is_stage_synchronized
FROM management_schema.vw_exam_stage_details v
WHERE v.class_id = 1 AND v.section_id = 1
ORDER BY v.start_date DESC;
GO

PRINT N'================================================================================';
PRINT N'SCRIPT 051 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
