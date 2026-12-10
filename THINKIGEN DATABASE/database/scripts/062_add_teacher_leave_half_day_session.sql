/* ==============================================================================
   SCRIPT: 062_add_teacher_leave_half_day_session.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-09

   PURPOSE:
   1. Add half_day_session NVARCHAR(20) NULL to
      teachers_schema.teacher_leave_application (matching
      student_schema.student_leave: FIRST_HALF | SECOND_HALF).
   2. Deterministically backfill half_day_session for existing HALF_DAY records
      (and ensure FULL_DAY records have half_day_session = NULL).
   3. Synchronize teachers_schema.teacher_attendance HALF_DAY check-in/out times
      and remarks with half_day_session:
        - FIRST_HALF  leave (morning off)   -> worked 12:30:00 .. 16:30:00 (240 mins)
        - SECOND_HALF leave (afternoon off) -> worked 08:15:00 .. 12:30:00 (255 mins)
   4. Enforce CK_teacher_leave_application_half_day_session,
      CK_teacher_leave_application_half_day, CK_teacher_leave_application_full_day,
      update covering reporting indexes, run assertions, and output audit report.

   IDEMPOTENCY:
   Safe to execute repeatedly in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Add half_day_session to teacher_leave_application';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRECHECK & ADD COLUMN half_day_session
-- ============================================================================
IF OBJECT_ID(N'teachers_schema.teacher_leave_application', N'U') IS NULL
    THROW 50001, N'Missing table teachers_schema.teacher_leave_application.', 1;

IF COL_LENGTH(N'teachers_schema.teacher_leave_application', N'half_day_session') IS NULL
BEGIN
    ALTER TABLE teachers_schema.teacher_leave_application
        ADD half_day_session NVARCHAR(20) NULL;
    PRINT N'Added column teachers_schema.teacher_leave_application.half_day_session.';
END
ELSE
BEGIN
    PRINT N'Column teachers_schema.teacher_leave_application.half_day_session already exists.';
END;
GO

-- ============================================================================
-- BATCH 2: BACKFILL half_day_session & SYNC teacher_attendance
-- ============================================================================
BEGIN TRANSACTION;

-- 2.1 Deterministic backfill for HALF_DAY and FULL_DAY leave rows
UPDATE tla
SET tla.half_day_session = CASE
        WHEN tla.leave_duration_type <> N'HALF_DAY' THEN NULL
        WHEN LOWER(tla.reason) LIKE N'%morning session%'
          OR LOWER(tla.reason) LIKE N'%first half%'
          OR LOWER(tla.reason) LIKE N'%morning half%'
          OR (LOWER(tla.reason) LIKE N'%morning%' AND LOWER(tla.reason) NOT LIKE N'%afternoon%')
        THEN N'FIRST_HALF'
        ELSE N'SECOND_HALF'
    END,
    tla.updated_at = SYSUTCDATETIME()
FROM teachers_schema.teacher_leave_application tla
WHERE (tla.leave_duration_type = N'HALF_DAY' AND tla.half_day_session IS NULL)
   OR (tla.leave_duration_type <> N'HALF_DAY' AND tla.half_day_session IS NOT NULL)
   OR (
       tla.leave_duration_type = N'HALF_DAY'
       AND tla.half_day_session <> CASE
           WHEN LOWER(tla.reason) LIKE N'%morning session%'
             OR LOWER(tla.reason) LIKE N'%first half%'
             OR LOWER(tla.reason) LIKE N'%morning half%'
             OR (LOWER(tla.reason) LIKE N'%morning%' AND LOWER(tla.reason) NOT LIKE N'%afternoon%')
           THEN N'FIRST_HALF'
           ELSE N'SECOND_HALF'
       END
   );

PRINT CONCAT(N'Backfilled/verified teacher_leave_application rows: ', @@ROWCOUNT);

-- 2.2 Synchronize teachers_schema.teacher_attendance HALF_DAY shifts & remarks
IF OBJECT_ID(N'teachers_schema.teacher_attendance', N'U') IS NOT NULL
BEGIN
    UPDATE ta
    SET ta.check_in_time = CASE
            WHEN ta.attendance_date > CAST(GETDATE() AS DATE) THEN NULL
            WHEN tla.half_day_session = N'FIRST_HALF'
                THEN CAST(CONCAT(ta.attendance_date, ' 12:30:00') AS DATETIME2(0))
            ELSE CAST(CONCAT(ta.attendance_date, ' 08:15:00') AS DATETIME2(0))
        END,
        ta.check_out_time = CASE
            WHEN ta.attendance_date >= CAST(GETDATE() AS DATE) THEN NULL
            WHEN tla.half_day_session = N'FIRST_HALF'
                THEN CAST(CONCAT(ta.attendance_date, ' 16:30:00') AS DATETIME2(0))
            ELSE CAST(CONCAT(ta.attendance_date, ' 12:30:00') AS DATETIME2(0))
        END,
        ta.total_worked_minutes = CASE
            WHEN ta.attendance_date >= CAST(GETDATE() AS DATE) THEN NULL
            WHEN tla.half_day_session = N'FIRST_HALF' THEN 240
            ELSE 255
        END,
        ta.remarks = CONCAT(
            N'Approved Half-Day (',
            CASE WHEN tla.half_day_session = N'FIRST_HALF' THEN N'First Half' ELSE N'Second Half' END,
            N') ',
            tla.leave_type,
            N' Leave (App #',
            tla.teacher_leave_application_id,
            N'): ',
            LEFT(tla.reason, 120)
        ),
        ta.updated_at = SYSUTCDATETIME()
    FROM teachers_schema.teacher_attendance ta
    INNER JOIN teachers_schema.teacher_leave_application tla
        ON tla.teacher_id = ta.teacher_id
       AND ta.attendance_date BETWEEN tla.start_date AND tla.end_date
       AND tla.is_active = 1
       AND tla.status = N'APPROVED'
       AND tla.leave_duration_type = N'HALF_DAY'
    WHERE ta.attendance_status = N'HALF_DAY';

    PRINT CONCAT(N'Synchronized teacher_attendance HALF_DAY rows: ', @@ROWCOUNT);
END;

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BATCH 3: CHECK CONSTRAINTS & COVERING REPORTING INDEXES
-- ============================================================================
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_leave_application_half_day_session'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
BEGIN
    ALTER TABLE teachers_schema.teacher_leave_application
        DROP CONSTRAINT CK_teacher_leave_application_half_day_session;
END;

ALTER TABLE teachers_schema.teacher_leave_application WITH CHECK
    ADD CONSTRAINT CK_teacher_leave_application_half_day_session CHECK
        ((leave_duration_type = N'HALF_DAY'
          AND half_day_session IN (N'FIRST_HALF', N'SECOND_HALF'))
         OR (leave_duration_type <> N'HALF_DAY' AND half_day_session IS NULL));

IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_leave_application_half_day'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
BEGIN
    ALTER TABLE teachers_schema.teacher_leave_application
        DROP CONSTRAINT CK_teacher_leave_application_half_day;
END;

ALTER TABLE teachers_schema.teacher_leave_application WITH CHECK
    ADD CONSTRAINT CK_teacher_leave_application_half_day CHECK
        (leave_duration_type <> N'HALF_DAY' OR (start_date = end_date AND total_days = 0.5 AND half_day_session IS NOT NULL));

IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_leave_application_full_day'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
BEGIN
    ALTER TABLE teachers_schema.teacher_leave_application
        DROP CONSTRAINT CK_teacher_leave_application_full_day;
END;

ALTER TABLE teachers_schema.teacher_leave_application WITH CHECK
    ADD CONSTRAINT CK_teacher_leave_application_full_day CHECK
        (leave_duration_type <> N'FULL_DAY' OR (total_days >= 1.0 AND half_day_session IS NULL));

-- Refresh covering indexes to include leave_duration_type & half_day_session
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_leave_application_teacher_year_status'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
BEGIN
    DROP INDEX IX_teacher_leave_application_teacher_year_status
        ON teachers_schema.teacher_leave_application;
END;

CREATE NONCLUSTERED INDEX IX_teacher_leave_application_teacher_year_status
    ON teachers_schema.teacher_leave_application (teacher_id, academic_year_id, status)
    INCLUDE (leave_type, leave_duration_type, half_day_session, start_date, end_date, total_days);

IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_leave_application_school_branch_dates'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
BEGIN
    DROP INDEX IX_teacher_leave_application_school_branch_dates
        ON teachers_schema.teacher_leave_application;
END;

CREATE NONCLUSTERED INDEX IX_teacher_leave_application_school_branch_dates
    ON teachers_schema.teacher_leave_application (school_id, branch_id, status, start_date, end_date)
    INCLUDE (teacher_id, leave_type, leave_duration_type, half_day_session, total_days);
GO

-- ============================================================================
-- BATCH 4: VERIFICATION ASSERTIONS & AUDIT REPORT
-- ============================================================================
IF COL_LENGTH(N'teachers_schema.teacher_leave_application', N'half_day_session') IS NULL
    THROW 50002, N'Verification FAILED: half_day_session column missing.', 1;

IF EXISTS (
    SELECT 1 FROM teachers_schema.teacher_leave_application
    WHERE (leave_duration_type = N'HALF_DAY' AND half_day_session NOT IN (N'FIRST_HALF', N'SECOND_HALF'))
       OR (leave_duration_type = N'HALF_DAY' AND half_day_session IS NULL)
       OR (leave_duration_type <> N'HALF_DAY' AND half_day_session IS NOT NULL)
)
    THROW 50003, N'Verification FAILED: Invalid half_day_session state detected.', 1;

PRINT N'ALL VERIFICATION ASSERTIONS PASSED.';
PRINT N'';
PRINT N'=== AUDIT: HALF_DAY Teacher Leave Applications & Attendance Sync ===';

SELECT
    tla.teacher_leave_application_id,
    tla.school_id,
    tla.branch_id,
    tla.teacher_id,
    tla.leave_type,
    tla.leave_duration_type,
    tla.half_day_session,
    tla.start_date,
    tla.total_days,
    tla.status,
    ta.attendance_status,
    ta.check_in_time,
    ta.check_out_time,
    ta.total_worked_minutes
FROM teachers_schema.teacher_leave_application tla
LEFT JOIN teachers_schema.teacher_attendance ta
    ON ta.teacher_id = tla.teacher_id
   AND ta.attendance_date = tla.start_date
WHERE tla.leave_duration_type = N'HALF_DAY'
ORDER BY tla.teacher_leave_application_id;
GO
