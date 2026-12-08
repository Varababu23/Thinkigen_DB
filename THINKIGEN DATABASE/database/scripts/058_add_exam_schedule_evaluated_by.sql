/* ==============================================================================
   SCRIPT: 058_add_exam_schedule_evaluated_by.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-02

   PURPOSE:
   1. Add evaluated_by (BIGINT NULL) to management_schema.exam_schedule to store
      the teacher_id assigned during the Evaluation stage to evaluate papers
      for that class/section and subject.
   2. Add foreign key FK_exam_schedule_evaluated_by -> teachers_schema.teacher (teacher_id).
   3. Create filtered index IX_exam_schedule_evaluated_by for evaluation tracking.
   4. Backfill existing COMPLETED / EVALUATION / PUBLISHED_RESULTS schedules with
      the section+subject teacher (COALESCE(tsa.teacher_id, es.teacher_id)),
      leaving pre-evaluation SCHEDULED rows NULL.
      (Same-subject validation rule is enforced in the backend API.)
   5. Execute verification assertions and print audit reports.

   IDEMPOTENCY:
   Safe to execute repeatedly in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: exam_schedule.evaluated_by (DDL, Backfill & Verification)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
    THROW 50001, N'Required schema management_schema does not exist.', 1;

IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NULL
    THROW 50002, N'Required table management_schema.exam_schedule does not exist.', 1;

IF OBJECT_ID(N'management_schema.exam', N'U') IS NULL
    THROW 50003, N'Required table management_schema.exam does not exist.', 1;

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NULL
    THROW 50004, N'Required table teachers_schema.teacher does not exist.', 1;

IF OBJECT_ID(N'student_schema.exam_result', N'U') IS NULL
    THROW 50005, N'Required table student_schema.exam_result does not exist.', 1;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD COLUMN, FOREIGN KEY & FILTERED INDEX
-- ============================================================================
PRINT N'-- Batch 2: Adding evaluated_by column, FK, and index...';

IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluated_by') IS NULL
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD evaluated_by BIGINT NULL;
    PRINT N'Column evaluated_by (BIGINT NULL) added.';
END
ELSE
BEGIN
    PRINT N'Column evaluated_by already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_exam_schedule_evaluated_by'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD CONSTRAINT FK_exam_schedule_evaluated_by
        FOREIGN KEY (evaluated_by) REFERENCES teachers_schema.teacher (teacher_id);
    PRINT N'Foreign key FK_exam_schedule_evaluated_by created.';
END
ELSE
BEGIN
    PRINT N'Foreign key FK_exam_schedule_evaluated_by already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_exam_schedule_evaluated_by'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_evaluated_by
        ON management_schema.exam_schedule (evaluated_by, evaluation_end_date)
        WHERE evaluated_by IS NOT NULL AND is_active = 1;
    PRINT N'Filtered index IX_exam_schedule_evaluated_by created.';
END
ELSE
BEGIN
    PRINT N'Filtered index IX_exam_schedule_evaluated_by already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL EVALUATION / COMPLETED SCHEDULES
-- ============================================================================
PRINT N'-- Batch 3: Backfilling evaluated_by for EVALUATION / PUBLISHED_RESULTS / COMPLETED schedules...';

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE es
    SET
        es.evaluated_by = COALESCE(tsa.teacher_id, es.teacher_id),
        es.updated_at   = SYSUTCDATETIME()
    FROM management_schema.exam_schedule es
    INNER JOIN management_schema.exam e
        ON e.exam_id = es.exam_id
    OUTER APPLY (
        SELECT TOP 1 tsa.teacher_id
        FROM teachers_schema.teacher_subject_assignment tsa
        WHERE tsa.school_id = es.school_id
          AND tsa.branch_id = es.branch_id
          AND tsa.academic_year_id = es.academic_year_id
          AND tsa.section_id = es.section_id
          AND tsa.subject_id = es.subject_id
          AND tsa.is_active = 1
        ORDER BY tsa.teacher_subject_assignment_id DESC
    ) tsa
    WHERE es.evaluated_by IS NULL
      AND (
          es.status = N'COMPLETED'
          OR e.current_stage IN (N'EVALUATION', N'PUBLISHED_RESULTS')
          OR EXISTS (
              SELECT 1
              FROM student_schema.exam_result er
              WHERE er.exam_schedule_id = es.exam_schedule_id
                AND er.is_active = 1
          )
      );

    DECLARE @BackfilledCount INT = @@ROWCOUNT;
    PRINT CONCAT(N'Assigned evaluated_by on ', @BackfilledCount, N' evaluation/completed exam schedule row(s).');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @Batch3Err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @Batch3Sev INT = ERROR_SEVERITY();
    DECLARE @Batch3State INT = ERROR_STATE();
    RAISERROR(N'Batch 3 failed: %s', @Batch3Sev, @Batch3State, @Batch3Err);
END CATCH;
GO

-- ============================================================================
-- BATCH 4: EXECUTE VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 4: Executing verification assertions...';

-- Assertion 1: Column exists and is BIGINT NULL
IF NOT EXISTS (
    SELECT 1
    FROM sys.columns c
    INNER JOIN sys.types t ON t.user_type_id = c.user_type_id
    WHERE c.object_id = OBJECT_ID(N'management_schema.exam_schedule')
      AND c.name = N'evaluated_by'
      AND t.name = N'bigint'
      AND c.is_nullable = 1
)
    THROW 50010, N'ASSERTION FAILED: evaluated_by must be BIGINT NULL on management_schema.exam_schedule.', 1;

-- Assertion 2: Foreign key exists
IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_exam_schedule_evaluated_by'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
    THROW 50011, N'ASSERTION FAILED: FK_exam_schedule_evaluated_by is missing.', 1;

-- Assertion 3: Filtered index exists
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_exam_schedule_evaluated_by'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
    THROW 50012, N'ASSERTION FAILED: IX_exam_schedule_evaluated_by index is missing.', 1;

-- Assertion 4: Zero orphan evaluated_by teacher references
IF EXISTS (
    SELECT 1
    FROM management_schema.exam_schedule es
    LEFT JOIN teachers_schema.teacher t ON t.teacher_id = es.evaluated_by
    WHERE es.evaluated_by IS NOT NULL
      AND t.teacher_id IS NULL
)
    THROW 50013, N'ASSERTION FAILED: Orphan evaluated_by teacher_id values found.', 1;

-- Assertion 5: Zero COMPLETED / evaluation-stage / result-bearing rows missing evaluated_by
IF EXISTS (
    SELECT 1
    FROM management_schema.exam_schedule es
    INNER JOIN management_schema.exam e ON e.exam_id = es.exam_id
    WHERE es.evaluated_by IS NULL
      AND (
          es.status = N'COMPLETED'
          OR e.current_stage IN (N'EVALUATION', N'PUBLISHED_RESULTS')
          OR EXISTS (
              SELECT 1
              FROM student_schema.exam_result er
              WHERE er.exam_schedule_id = es.exam_schedule_id
                AND er.is_active = 1
          )
      )
)
    THROW 50014, N'ASSERTION FAILED: Found COMPLETED, evaluation-stage, or result-bearing exam_schedule rows with evaluated_by IS NULL.', 1;

-- Assertion 6: Zero active exam_result rows linked to an exam_schedule missing evaluated_by
IF EXISTS (
    SELECT 1
    FROM student_schema.exam_result er
    INNER JOIN management_schema.exam_schedule es
        ON es.exam_schedule_id = er.exam_schedule_id
    WHERE er.is_active = 1
      AND es.evaluated_by IS NULL
)
    THROW 50015, N'ASSERTION FAILED: Found active exam_result rows whose parent exam_schedule has evaluated_by IS NULL.', 1;

-- Assertion 7: Zero exam_result rows with scope mismatch against parent exam_schedule
IF EXISTS (
    SELECT 1
    FROM student_schema.exam_result er
    INNER JOIN management_schema.exam_schedule es
        ON es.exam_schedule_id = er.exam_schedule_id
    WHERE er.school_id <> es.school_id
       OR er.branch_id <> es.branch_id
       OR er.academic_year_id <> es.academic_year_id
       OR er.class_id <> es.class_id
       OR er.section_id <> es.section_id
)
    THROW 50016, N'ASSERTION FAILED: Found exam_result rows with school/branch/academic_year/class/section mismatch against parent exam_schedule.', 1;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 5: AUDIT REPORTS
-- ============================================================================
PRINT N'-- Batch 5: Exam schedule evaluated_by audit reports...';

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 1: Exam Schedule Evaluator Assignment Summary by Exam Stage & Status';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    e.current_stage                                                           AS [Exam Stage],
    es.status                                                                 AS [Schedule Status],
    COUNT(*)                                                                  AS [Total Schedules],
    SUM(CASE WHEN es.evaluated_by IS NOT NULL THEN 1 ELSE 0 END)              AS [Evaluator Assigned],
    SUM(CASE WHEN es.evaluated_by IS NULL THEN 1 ELSE 0 END)                  AS [Evaluator Pending (NULL)]
FROM management_schema.exam_schedule es
INNER JOIN management_schema.exam e ON e.exam_id = es.exam_id
GROUP BY e.current_stage, es.status
ORDER BY e.current_stage, es.status;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 2: Branch-Wise Evaluator Assignment Summary';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    b.branch_id                                                               AS [Branch ID],
    b.branch_name                                                             AS [Branch Name],
    COUNT(es.exam_schedule_id)                                                AS [Total Schedules],
    SUM(CASE WHEN es.evaluated_by IS NOT NULL THEN 1 ELSE 0 END)              AS [Evaluator Assigned],
    SUM(CASE WHEN es.evaluated_by IS NULL THEN 1 ELSE 0 END)                  AS [Evaluator Pending (NULL)]
FROM management_schema.branch b
LEFT JOIN management_schema.exam_schedule es ON es.branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_name
ORDER BY b.branch_id;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 3: Sample Exam Schedules with Subject & Evaluating Teacher';
PRINT N'--------------------------------------------------------------------------------';
SELECT TOP 15
    es.exam_schedule_id,
    e.exam_name,
    e.current_stage,
    es.class_id,
    es.section_id,
    sub.subject_name,
    es.teacher_id AS scheduled_teacher_id,
    es.evaluated_by AS evaluated_by_teacher_id,
    CONCAT(t.first_name, N' ', t.last_name) AS evaluator_name,
    es.exam_date,
    es.evaluation_start_date,
    es.evaluation_end_date,
    es.status
FROM management_schema.exam_schedule es
INNER JOIN management_schema.exam e ON e.exam_id = es.exam_id
INNER JOIN management_schema.subject sub ON sub.subject_id = es.subject_id
LEFT JOIN teachers_schema.teacher t ON t.teacher_id = es.evaluated_by
ORDER BY es.exam_schedule_id;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 4: Exam Schedule vs Exam Result Synchronization Breakdown';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    COUNT(DISTINCT es.exam_schedule_id) AS total_schedules,
    COUNT(DISTINCT CASE WHEN es.evaluated_by IS NOT NULL THEN es.exam_schedule_id END) AS evaluator_assigned_count,
    COUNT(er.exam_result_id) AS total_exam_results,
    SUM(CASE WHEN er.published_at IS NOT NULL THEN 1 ELSE 0 END) AS published_results_count,
    SUM(CASE WHEN er.exam_result_id IS NOT NULL AND es.evaluated_by IS NULL THEN 1 ELSE 0 END) AS results_missing_evaluator_count
FROM management_schema.exam_schedule es
LEFT JOIN student_schema.exam_result er
    ON er.exam_schedule_id = es.exam_schedule_id
   AND er.is_active = 1;

PRINT N'================================================================================';
PRINT N'SCRIPT 058 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
