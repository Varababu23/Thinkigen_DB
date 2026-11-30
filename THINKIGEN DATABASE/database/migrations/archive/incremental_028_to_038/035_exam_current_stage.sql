/* Module migration: 035_exam_current_stage.sql */
/*
    Migration: 035_exam_current_stage
    Purpose:   Add current_stage (NVARCHAR(30) NOT NULL DEFAULT 'CREATE_AND_CONFIGURE')
               and stage_updated_at (DATETIME2(0) NULL) to management_schema.exam to support
               the 4-step Examination Management lifecycle stepper:
               1. CREATE_AND_CONFIGURE
               2. SCHEDULE_AND_ANNOUNCE
               3. EVALUATION
               4. PUBLISHED_RESULTS

    Design notes:
    - current_stage: Active stepper stage on exam master.
    - stage_updated_at: Timestamp when exam transitioned into the current stage.
    - CK_exam_current_stage: Restricts stage to the 4 defined catalog values.
    - IX_exam_academic_stage: Accelerates exam dashboard filtering by active stage.
    - Idempotent backfill maps existing completed exams to PUBLISHED_RESULTS,
      published upcoming exams to SCHEDULE_AND_ANNOUNCE, and drafts to CREATE_AND_CONFIGURE.
    - Companion view: management_schema.vw_exam_stage_details compares stored stage
      against operational schedule & result metrics.

    Rollback:
    - See database/migrations/rollback/035_exam_current_stage_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 035: Examination Management Current Stage Tracking...';
PRINT N'========================================================================';

-- 1. Add column current_stage (nullable initially for safe backfill)
IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NULL
BEGIN
    PRINT N'Adding column current_stage to management_schema.exam...';
    ALTER TABLE management_schema.exam
        ADD current_stage NVARCHAR(30) NULL;
END;
GO

-- 2. Add column stage_updated_at
IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NULL
BEGIN
    PRINT N'Adding column stage_updated_at to management_schema.exam...';
    ALTER TABLE management_schema.exam
        ADD stage_updated_at DATETIME2(0) NULL;
END;
GO

-- 3. Backfill existing records based on operational status
IF EXISTS (
    SELECT 1 FROM management_schema.exam
    WHERE current_stage IS NULL
)
BEGIN
    PRINT N'Backfilling current_stage and stage_updated_at for existing exams...';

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
END;
GO

-- 4. Apply DEFAULT constraints and make current_stage NOT NULL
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

-- 5. Add check constraint for valid stage catalog values
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Adding constraint CK_exam_current_stage...';
    ALTER TABLE management_schema.exam
        WITH CHECK ADD CONSTRAINT CK_exam_current_stage
        CHECK (current_stage IN (
            N'CREATE_AND_CONFIGURE',
            N'SCHEDULE_AND_ANNOUNCE',
            N'EVALUATION',
            N'PUBLISHED_RESULTS'
        ));
END;
GO

-- 6. Add index on current_stage for dashboard filtering
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Creating index IX_exam_academic_stage...';
    CREATE NONCLUSTERED INDEX IX_exam_academic_stage
        ON management_schema.exam (school_id, branch_id, academic_year_id, current_stage)
        INCLUDE (class_id, section_id, exam_name, status, start_date, end_date)
        WHERE is_active = 1;
END;
GO

-- 7. Create or replace diagnostic view for examination stage verification
IF OBJECT_ID(N'management_schema.vw_exam_stage_details', N'V') IS NOT NULL
BEGIN
    DROP VIEW management_schema.vw_exam_stage_details;
END;
GO

PRINT N'Creating diagnostic view management_schema.vw_exam_stage_details...';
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

PRINT N'Migration 035 completed successfully.';
GO
