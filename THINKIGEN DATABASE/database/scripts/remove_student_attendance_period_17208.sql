/*
================================================================================
SCRIPT:        remove_student_attendance_period_17208.sql
MODULE:        Student Portal & Attendance
DATABASE:      Thinkigen (SQL Server 2019+ / SSMS)
PURPOSE:
Removes all student attendance records/statuses for timetable_period_id = 17208.

NOTE ON ATTENDANCE STATUS IN SCHEMA:
The column [attendance_status] in [student_schema].[student_attendance] is defined
as NVARCHAR(10) NOT NULL with a CHECK constraint ('PRESENT', 'ABSENT').
Therefore, in this database schema, "removing the status" is achieved by removing
(deleting) the marked attendance rows for that period, resetting the period back
to its default unconducted / pending attendance state.

EXECUTION INSTRUCTIONS:
Open this script in SSMS, select the target database, and execute (F5).
The script is wrapped in a safe transaction with pre- and post-verification.
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT N'================================================================================';
PRINT N'STARTING ATTENDANCE REMOVAL FOR TIMETABLE_PERIOD_ID = 17208';
PRINT CONCAT(N'Target Database: ', DB_NAME());
PRINT CONCAT(N'Timestamp:       ', CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126));
PRINT N'================================================================================';

-- -----------------------------------------------------------------------------
-- 1. PRE-CHECK: Inspect existing records for this period
-- -----------------------------------------------------------------------------
DECLARE @PeriodId BIGINT = 17208;
DECLARE @ExistingCount INT = 0;

SELECT @ExistingCount = COUNT(*)
FROM [student_schema].[student_attendance]
WHERE [timetable_period_id] = @PeriodId;

PRINT CONCAT(N'[PRE-CHECK] Found ', @ExistingCount, N' attendance record(s) for timetable_period_id = ', @PeriodId);

IF @ExistingCount = 0
BEGIN
    PRINT N'[INFO] No attendance records found for timetable_period_id = 17208. Nothing to delete.';
    RETURN;
END;

-- Display details of records to be removed
PRINT N'[INFO] Breakdown of records currently marked:';
SELECT 
    [attendance_status],
    COUNT(*) AS student_count,
    MIN([attendance_date]) AS attendance_date,
    MIN([subject_id]) AS subject_id,
    MIN([teacher_id]) AS teacher_id,
    MIN([period_number]) AS period_number
FROM [student_schema].[student_attendance]
WHERE [timetable_period_id] = @PeriodId
GROUP BY [attendance_status];

-- -----------------------------------------------------------------------------
-- 2. TRANSACTIONAL DELETION
-- -----------------------------------------------------------------------------
BEGIN TRANSACTION;

BEGIN TRY
    DECLARE @DeletedCount INT = 0;

    DELETE FROM [student_schema].[student_attendance]
    WHERE [timetable_period_id] = @PeriodId;

    SET @DeletedCount = @@ROWCOUNT;

    PRINT CONCAT(N'  ✔ Successfully deleted ', @DeletedCount, N' attendance record(s) for timetable_period_id = ', @PeriodId);

    -- -------------------------------------------------------------------------
    -- 3. POST-VERIFICATION ASSERTION
    -- -------------------------------------------------------------------------
    DECLARE @RemainingCount INT = 0;
    SELECT @RemainingCount = COUNT(*)
    FROM [student_schema].[student_attendance]
    WHERE [timetable_period_id] = @PeriodId;

    IF @RemainingCount > 0
    BEGIN
        RAISERROR(N'[ASSERTION FAILED] %d records still remain after deletion!', 16, 1, @RemainingCount);
    END;

    COMMIT TRANSACTION;

    PRINT N'================================================================================';
    PRINT N'SUCCESS: All attendance statuses for timetable_period_id = 17208 have been removed.';
    PRINT N'================================================================================';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT N'================================================================================';
    PRINT CONCAT(N'[ERROR] DELETION FAILED AT LINE: ', ERROR_LINE());
    PRINT CONCAT(N'[ERROR] ', ERROR_MESSAGE());
    PRINT N'================================================================================';

    THROW;
END CATCH;
GO
