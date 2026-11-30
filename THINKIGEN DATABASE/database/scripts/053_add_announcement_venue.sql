/* ==============================================================================
   SCRIPT: 053_add_announcement_venue.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-28
   
   PURPOSE:
   1. Add physical venue tracking column to management_schema.announcement:
      - venue (NVARCHAR(200) NULL)
   2. Create performance-optimized filtered index:
      - IX_announcement_branch_venue on (branch_id, venue, start_date)
        WHERE venue IS NOT NULL AND is_active = 1
   3. Idempotently backfill realistic campus venue locations for all existing
      physical events (cultural galas, sports tournaments, assemblies, alumni
      reunions, and parent-teacher meetings).
   4. Provide verification assertions and ready-to-run queries reporting on
      upcoming campus event calendars and venue scheduling.

   IDEMPOTENCY:
   Safe to execute repeatedly. All operations check for object / column existence
   before applying DDL changes.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Announcement Venue Tracking (DDL & Backfill)';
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

IF OBJECT_ID(N'management_schema.announcement', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table management_schema.announcement does not exist.', 1;
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD COLUMN IF MISSING
-- ============================================================================
PRINT N'-- Batch 2: Adding column venue if missing...';

IF COL_LENGTH(N'management_schema.announcement', N'venue') IS NULL
BEGIN
    PRINT N'Adding column venue (NVARCHAR(200) NULL)...';
    ALTER TABLE management_schema.announcement
        ADD venue NVARCHAR(200) NULL;
    PRINT N'Column venue added successfully.';
END
ELSE
BEGIN
    PRINT N'Column venue already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL REALISTIC VENUES FOR EXISTING ANNOUNCEMENTS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling realistic venues for existing physical events...';

IF EXISTS (
    SELECT 1 FROM management_schema.announcement
    WHERE venue IS NULL AND announcement_type = N'EVENT'
)
BEGIN
    PRINT N'Backfilling realistic venues...';

    UPDATE management_schema.announcement
    SET venue = CASE
        -- Cultural & Arts Events
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Assembly%' THEN N'Central Campus Main Grounds & Auditorium'
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Science%' THEN N'North Campus STEM Pavilion & Labs'
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Dance%' THEN N'Main Auditorium & Cultural Stage'
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Music%' THEN N'Performing Arts Studio & Auditorium'
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Art%' THEN N'Fine Arts Gallery, 2nd Floor'
        WHEN sub_category = N'CULTURAL' AND title LIKE N'%Theatre%' THEN N'Open Air Amphitheatre'
        WHEN sub_category = N'CULTURAL' THEN N'Main Auditorium'

        -- Sports Events
        WHEN sub_category = N'SPORTS' AND title LIKE N'%Cricket%' THEN N'School Sports Field - Cricket Oval'
        WHEN sub_category = N'SPORTS' AND title LIKE N'%Athletics%' THEN N'Central Campus Athletic Track'
        WHEN sub_category = N'SPORTS' AND title LIKE N'%Kabaddi%' THEN N'North Campus Sports Complex'
        WHEN sub_category = N'SPORTS' AND title LIKE N'%Basketball%' THEN N'Outdoor Sports Courts 1 & 2'
        WHEN sub_category = N'SPORTS' THEN N'School Sports Ground'

        -- Alumni Events
        WHEN sub_category = N'ALUMNI_EVENTS' AND title LIKE N'%Homecoming%' THEN N'Grand Alumni Banquet Hall'
        WHEN sub_category = N'ALUMNI_EVENTS' AND title LIKE N'%Mentorship%' THEN N'Central Library Audio-Visual Hall'
        WHEN sub_category = N'ALUMNI_EVENTS' AND title LIKE N'%Reunion%' THEN N'Campus Convention Center'
        WHEN sub_category = N'ALUMNI_EVENTS' THEN N'Alumni Center Seminar Room'

        -- Academic Notices with physical room requirements
        WHEN sub_category = N'EXAMS' THEN N'Assigned Examination Halls'
        WHEN sub_category = N'STUDENT_INSTRUCTIONS' AND title LIKE N'%Parent%' THEN N'Classrooms (Rooms 101-210)'
        
        ELSE NULL
    END
    WHERE venue IS NULL;

    PRINT N'Backfill completed successfully.';
END
ELSE
BEGIN
    PRINT N'Venue backfill not required (no physical events with NULL venue).';
END;
GO

-- ============================================================================
-- BATCH 4: CREATE FILTERED INDEX
-- ============================================================================
PRINT N'-- Batch 4: Creating filtered index IX_announcement_branch_venue...';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_venue'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Creating index IX_announcement_branch_venue...';
    CREATE NONCLUSTERED INDEX IX_announcement_branch_venue
        ON management_schema.announcement (branch_id, venue, start_date)
        WHERE venue IS NOT NULL AND is_active = 1;
    PRINT N'Index IX_announcement_branch_venue created successfully.';
END
ELSE
BEGIN
    PRINT N'Index IX_announcement_branch_venue already exists.';
END;
GO

-- ============================================================================
-- BATCH 5: EXECUTE VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 5: Executing verification assertions...';

-- Assertion 1: venue column exists
IF COL_LENGTH(N'management_schema.announcement', N'venue') IS NULL
    THROW 50010, N'ASSERTION FAILED: Column venue does not exist.', 1;

-- Assertion 2: venue column has correct data type (nvarchar) and length (200 characters = 400 bytes)
IF NOT EXISTS (
    SELECT 1 
    FROM sys.columns c
    JOIN sys.types t ON c.user_type_id = t.user_type_id
    WHERE c.object_id = OBJECT_ID(N'management_schema.announcement')
      AND c.name = N'venue'
      AND t.name = N'nvarchar'
      AND c.max_length = 400
)
    THROW 50011, N'ASSERTION FAILED: Column venue is not NVARCHAR(200).', 1;

-- Assertion 3: venue column is nullable
IF NOT EXISTS (
    SELECT 1 
    FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'management_schema.announcement')
      AND name = N'venue'
      AND is_nullable = 1
)
    THROW 50012, N'ASSERTION FAILED: Column venue must be NULLable.', 1;

-- Assertion 4: Index IX_announcement_branch_venue exists and is filtered
IF NOT EXISTS (
    SELECT 1 
    FROM sys.indexes 
    WHERE name = N'IX_announcement_branch_venue'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
      AND has_filter = 1
)
    THROW 50013, N'ASSERTION FAILED: Filtered index IX_announcement_branch_venue does not exist.', 1;

-- Assertion 5: Event announcements have populated venues
IF EXISTS (
    SELECT 1 
    FROM management_schema.announcement
    WHERE announcement_type = N'EVENT' 
      AND is_active = 1 
      AND venue IS NULL
)
    THROW 50014, N'ASSERTION FAILED: Active EVENT announcements found with NULL venue.', 1;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 6: VERIFICATION & SCHEDULE REPORTING QUERIES
-- ============================================================================
PRINT N'-- Batch 6: Verification queries & calendar schedule...';

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 1: Active Campus Events with Respective Venues & Dates';
PRINT N'--------------------------------------------------------------------------------';
SELECT TOP 15
    a.announcement_id,
    b.branch_name,
    a.announcement_type,
    a.sub_category,
    a.title,
    a.venue,
    a.start_date,
    a.end_date,
    a.target_audience,
    a.status
FROM management_schema.announcement a
JOIN management_schema.branch b ON a.branch_id = b.branch_id
WHERE a.is_active = 1
  AND a.venue IS NOT NULL
ORDER BY a.start_date DESC, a.announcement_id ASC;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 2: Venue Utilization Count by Campus Branch';
PRINT N'--------------------------------------------------------------------------------';
SELECT 
    b.branch_name,
    a.venue,
    COUNT(*) AS total_scheduled_events,
    MIN(a.start_date) AS earliest_event_date,
    MAX(a.end_date) AS latest_event_date
FROM management_schema.announcement a
JOIN management_schema.branch b ON a.branch_id = b.branch_id
WHERE a.is_active = 1
  AND a.venue IS NOT NULL
GROUP BY b.branch_name, a.venue
ORDER BY b.branch_name ASC, total_scheduled_events DESC;

PRINT N'================================================================================';
PRINT N'SCRIPT 053 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
