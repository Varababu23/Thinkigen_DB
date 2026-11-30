/*
================================================================================
SCRIPT:        042_realign_timetable_period_names_with_subjects.sql
MODULE:        Management Portal - Timetable & Scheduling
DATABASE:      Thinkigen (SQL Server 2019+ / SSMS)
PURPOSE:
Realignd and corrects the mock data mapping for `management_schema.timetable_period`.
Specifically rectifies `period_name` so that:
  1. For instructional periods (period_type = 'CLASS'):
     `period_name` strictly equals `s.subject_name` matching `tp.subject_id`
     (e.g., subject_id = 2 -> period_name = 'Mathematics', subject_id = 1 -> 'English').
  2. For break periods (period_type = 'BREAK' / 'LUNCH'):
     `period_name` is normalized to 'Morning Break', 'Lunch Break', or 'Afternoon Break'
     with corresponding activity_name alignment.
  3. All generic strings ('Period 1', 'Period 2', etc.) or numeric entries in period_name
     are replaced with 100% semantic accuracy.

EXECUTION INSTRUCTIONS:
Open this script in SSMS and execute (F5). Fully transactional and idempotent.
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: 042_realign_timetable_period_names_with_subjects.sql';
PRINT CONCAT(N'Target Database:       ', DB_NAME());
PRINT CONCAT(N'Timestamp:             ', CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126));
PRINT N'================================================================================';

-- -----------------------------------------------------------------------------
-- 1. PRE-FLIGHT CHECKS
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'management_schema.timetable_period', N'U') IS NULL
BEGIN
    RAISERROR(N'[FATAL ERROR] Table management_schema.timetable_period does not exist. Aborting.', 16, 1);
    RETURN;
END;

IF OBJECT_ID(N'management_schema.subject', N'U') IS NULL
BEGIN
    RAISERROR(N'[FATAL ERROR] Table management_schema.subject does not exist. Aborting.', 16, 1);
    RETURN;
END;

DECLARE @TotalPeriods INT;
DECLARE @ClassPeriods INT;
DECLARE @BreakPeriods INT;
DECLARE @LunchPeriods INT;
DECLARE @MisalignedClass INT;
DECLARE @GenericPeriodNames INT;

SELECT @TotalPeriods = COUNT(*) FROM management_schema.timetable_period;
SELECT @ClassPeriods = COUNT(*) FROM management_schema.timetable_period WHERE period_type = N'CLASS';
SELECT @BreakPeriods = COUNT(*) FROM management_schema.timetable_period WHERE period_type = N'BREAK';
SELECT @LunchPeriods = COUNT(*) FROM management_schema.timetable_period WHERE period_type = N'LUNCH';

SELECT @MisalignedClass = COUNT(*)
FROM management_schema.timetable_period tp
INNER JOIN management_schema.subject s ON s.subject_id = tp.subject_id
WHERE tp.period_type = N'CLASS'
  AND (tp.period_name IS NULL OR tp.period_name <> s.subject_name);

SELECT @GenericPeriodNames = COUNT(*)
FROM management_schema.timetable_period
WHERE period_name LIKE N'Period %' OR ISNUMERIC(period_name) = 1;

PRINT CONCAT(N'[PREFLIGHT] Total timetable periods:          ', @TotalPeriods);
PRINT CONCAT(N'[PREFLIGHT] CLASS periods:                   ', @ClassPeriods);
PRINT CONCAT(N'[PREFLIGHT] BREAK periods:                   ', @BreakPeriods);
PRINT CONCAT(N'[PREFLIGHT] LUNCH periods:                   ', @LunchPeriods);
PRINT CONCAT(N'[PREFLIGHT] Class periods requiring update:   ', @MisalignedClass);
PRINT CONCAT(N'[PREFLIGHT] Generic/Numeric period_names:    ', @GenericPeriodNames);
PRINT N'--------------------------------------------------------------------------------';

BEGIN TRANSACTION;

BEGIN TRY
    -- -------------------------------------------------------------------------
    -- 2. UPDATE CLASS PERIODS WITH ACCURATE SUBJECT NAMES
    -- -------------------------------------------------------------------------
    PRINT N'-- Step 1: Updating CLASS periods with canonical Subject Names...';

    DECLARE @UpdatedClassCount INT = 0;

    UPDATE tp
    SET tp.period_name = s.subject_name,
        tp.updated_at = SYSUTCDATETIME()
    FROM management_schema.timetable_period tp
    INNER JOIN management_schema.subject s ON s.subject_id = tp.subject_id
    WHERE tp.period_type = N'CLASS'
      AND (tp.period_name IS NULL OR tp.period_name <> s.subject_name);

    SET @UpdatedClassCount = @@ROWCOUNT;
    PRINT CONCAT(N'  ✔ Updated CLASS period_name to subject_name: ', @UpdatedClassCount, N' rows.');

    -- -------------------------------------------------------------------------
    -- 3. NORMALIZE BREAK AND LUNCH PERIOD NAMES & ACTIVITIES
    -- -------------------------------------------------------------------------
    PRINT N'-- Step 2: Normalizing BREAK and LUNCH periods...';

    DECLARE @UpdatedBreakCount INT = 0;

    UPDATE tp
    SET tp.period_name = CASE 
            WHEN tp.period_type = N'LUNCH' THEN N'Lunch Break'
            WHEN tp.period_number <= 4 THEN N'Morning Break'
            ELSE N'Afternoon Break'
        END,
        tp.activity_name = CASE 
            WHEN tp.period_type = N'LUNCH' THEN N'Lunch Break'
            WHEN tp.period_number <= 4 THEN N'Morning Break'
            ELSE N'Afternoon Break'
        END,
        tp.updated_at = SYSUTCDATETIME()
    FROM management_schema.timetable_period tp
    WHERE tp.period_type IN (N'BREAK', N'LUNCH')
      AND (
          tp.period_name IS NULL 
          OR tp.period_name LIKE N'Period %'
          OR ISNUMERIC(tp.period_name) = 1
          OR (tp.period_type = N'LUNCH' AND tp.period_name <> N'Lunch Break')
          OR (tp.period_type = N'BREAK' AND tp.period_number <= 4 AND tp.period_name <> N'Morning Break')
          OR (tp.period_type = N'BREAK' AND tp.period_number > 4 AND tp.period_name <> N'Afternoon Break')
      );

    SET @UpdatedBreakCount = @@ROWCOUNT;
    PRINT CONCAT(N'  ✔ Normalized BREAK and LUNCH periods:         ', @UpdatedBreakCount, N' rows.');

    -- -------------------------------------------------------------------------
    -- 4. FINAL VERIFICATION ASSERTIONS
    -- -------------------------------------------------------------------------
    PRINT N'-- Step 3: Running verification assertions...';

    DECLARE @RemainingMisaligned INT = 0;
    SELECT @RemainingMisaligned = COUNT(*)
    FROM management_schema.timetable_period tp
    INNER JOIN management_schema.subject s ON s.subject_id = tp.subject_id
    WHERE tp.period_type = N'CLASS'
      AND tp.period_name <> s.subject_name;

    IF @RemainingMisaligned > 0
    BEGIN
        RAISERROR(N'[ASSERTION FAILED] %d CLASS records still have mismatched period_name!', 16, 1, @RemainingMisaligned);
    END;

    DECLARE @RemainingGeneric INT = 0;
    SELECT @RemainingGeneric = COUNT(*)
    FROM management_schema.timetable_period
    WHERE period_name LIKE N'Period %' OR ISNUMERIC(period_name) = 1;

    IF @RemainingGeneric > 0
    BEGIN
        RAISERROR(N'[ASSERTION FAILED] %d records still have generic/numeric period_name!', 16, 1, @RemainingGeneric);
    END;

    PRINT N'  ✔ All assertions passed with 100% precision.';

    COMMIT TRANSACTION;

    PRINT N'================================================================================';
    PRINT N'SUCCESS: TIMETABLE PERIOD MAPPINGS REALIGNED WITH COMPLETE ACCURACY!';
    PRINT N'================================================================================';

    -- Display breakdown summary
    PRINT N'--- Summary of Period Names and Subjects in Database ---';
    SELECT 
        tp.period_type,
        tp.period_name,
        COALESCE(s.subject_name, N'[Break / Recess]') AS canonical_subject,
        COUNT(*) AS total_slots
    FROM management_schema.timetable_period tp
    LEFT JOIN management_schema.subject s ON s.subject_id = tp.subject_id
    GROUP BY tp.period_type, tp.period_name, s.subject_name
    ORDER BY tp.period_type, tp.period_name;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT N'================================================================================';
    PRINT CONCAT(N'[ERROR] EXECUTION FAILED AT LINE: ', ERROR_LINE());
    PRINT CONCAT(N'[ERROR] ', ERROR_MESSAGE());
    PRINT N'================================================================================';

    THROW;
END CATCH;
GO
