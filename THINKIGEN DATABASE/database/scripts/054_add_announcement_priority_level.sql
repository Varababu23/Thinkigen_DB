/* ==============================================================================
   SCRIPT: 054_add_announcement_priority_level.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-28
   
   PURPOSE:
   1. Add priority_level column to management_schema.announcement:
      - priority_level (NVARCHAR(20) NOT NULL DEFAULT 'MEDIUM')
   2. Establish priority level integrity via CHECK constraint:
      - CK_announcement_priority_level (priority_level IN ('LOW', 'MEDIUM', 'HIGH', 'URGENT'))
   3. Create performance-optimized index for priority feeds:
      - IX_announcement_branch_priority_publish on (school_id, branch_id, priority_level, publish_at)
        WHERE is_active = 1
   4. Idempotently backfill realistic priority levels across existing announcements.
   5. Provide verification assertions and ready-to-run queries reporting on
      priority distribution and pinned priority feed previews.

   IDEMPOTENCY:
   Safe to execute repeatedly. All operations check for object / column existence
   before applying DDL changes.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Announcement Priority Level (DDL & Backfill)';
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
PRINT N'-- Batch 2: Adding column priority_level if missing...';

IF COL_LENGTH(N'management_schema.announcement', N'priority_level') IS NULL
BEGIN
    PRINT N'Adding column priority_level (NVARCHAR(20) NOT NULL DEFAULT ''MEDIUM'')...';
    ALTER TABLE management_schema.announcement
        ADD priority_level NVARCHAR(20) NOT NULL
            CONSTRAINT DF_announcement_priority_level DEFAULT (N'MEDIUM');
    PRINT N'Column priority_level added successfully.';
END
ELSE
BEGIN
    PRINT N'Column priority_level already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: ADD CHECK CONSTRAINT
-- ============================================================================
PRINT N'-- Batch 3: Adding check constraint CK_announcement_priority_level...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Creating constraint CK_announcement_priority_level...';
    ALTER TABLE management_schema.announcement
        ADD CONSTRAINT CK_announcement_priority_level
        CHECK (priority_level IN (N'LOW', N'MEDIUM', N'HIGH', N'URGENT'));
    PRINT N'Check constraint CK_announcement_priority_level created successfully.';
END
ELSE
BEGIN
    PRINT N'Check constraint CK_announcement_priority_level already exists.';
END;
GO

-- ============================================================================
-- BATCH 4: BACKFILL REALISTIC PRIORITY LEVELS FOR EXISTING ANNOUNCEMENTS
-- ============================================================================
PRINT N'-- Batch 4: Backfilling realistic priority levels...';

UPDATE management_schema.announcement
SET priority_level = CASE
    -- High priority: Exams, code of conduct, parent teacher conferences, master timetable
    WHEN sub_category = N'EXAMS' THEN N'HIGH'
    WHEN sub_category = N'TIMETABLE' THEN N'HIGH'
    WHEN sub_category = N'STUDENT_INSTRUCTIONS' AND title LIKE N'%Parent%' THEN N'HIGH'
    WHEN sub_category = N'STUDENT_INSTRUCTIONS' AND title LIKE N'%Fee%' THEN N'HIGH'
    WHEN sub_category = N'STUDENT_INSTRUCTIONS' AND title LIKE N'%Safety%' THEN N'URGENT'
    
    -- Medium priority: Syllabi, assemblies, sports events, alumni flagship homecoming
    WHEN sub_category = N'SYLLABUS' THEN N'MEDIUM'
    WHEN sub_category = N'SPORTS' THEN N'MEDIUM'
    WHEN sub_category = N'ALUMNI_EVENTS' AND title LIKE N'%Homecoming%' THEN N'HIGH'
    WHEN sub_category = N'ALUMNI_EVENTS' THEN N'MEDIUM'
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Assembly%' THEN N'MEDIUM'
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Science%' THEN N'MEDIUM'

    -- Low priority: Elective arts, music, dance showcases, theatre
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Dance%' THEN N'LOW'
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Music%' THEN N'LOW'
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Art%' THEN N'LOW'
    WHEN sub_category = N'CULTURAL' AND title LIKE N'%Theatre%' THEN N'LOW'
    WHEN sub_category = N'OTHER' THEN N'LOW'

    ELSE N'MEDIUM'
END
WHERE priority_level = N'MEDIUM'
  AND (sub_category IN (N'EXAMS', N'TIMETABLE', N'CULTURAL', N'STUDENT_INSTRUCTIONS') OR title LIKE N'%Parent%');

PRINT N'Backfill completed successfully.';
GO

-- ============================================================================
-- BATCH 5: CREATE PERFORMANCE INDEX
-- ============================================================================
PRINT N'-- Batch 5: Creating index IX_announcement_branch_priority_publish...';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_priority_publish'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Creating index IX_announcement_branch_priority_publish...';
    CREATE NONCLUSTERED INDEX IX_announcement_branch_priority_publish
        ON management_schema.announcement (school_id, branch_id, priority_level, publish_at)
        WHERE is_active = 1;
    PRINT N'Index IX_announcement_branch_priority_publish created successfully.';
END
ELSE
BEGIN
    PRINT N'Index IX_announcement_branch_priority_publish already exists.';
END;
GO

-- ============================================================================
-- BATCH 6: EXECUTE VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 6: Executing verification assertions...';

-- Assertion 1: priority_level column exists
IF COL_LENGTH(N'management_schema.announcement', N'priority_level') IS NULL
    THROW 50010, N'ASSERTION FAILED: Column priority_level does not exist.', 1;

-- Assertion 2: priority_level column has correct data type (nvarchar) and length (20 characters = 40 bytes)
IF NOT EXISTS (
    SELECT 1 
    FROM sys.columns c
    JOIN sys.types t ON c.user_type_id = t.user_type_id
    WHERE c.object_id = OBJECT_ID(N'management_schema.announcement')
      AND c.name = N'priority_level'
      AND t.name = N'nvarchar'
      AND c.max_length = 40
)
    THROW 50011, N'ASSERTION FAILED: Column priority_level is not NVARCHAR(20).', 1;

-- Assertion 3: priority_level column is NOT NULL
IF NOT EXISTS (
    SELECT 1 
    FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'management_schema.announcement')
      AND name = N'priority_level'
      AND is_nullable = 0
)
    THROW 50012, N'ASSERTION FAILED: Column priority_level must be NOT NULL.', 1;

-- Assertion 4: Default constraint DF_announcement_priority_level exists
IF NOT EXISTS (
    SELECT 1 
    FROM sys.default_constraints 
    WHERE name = N'DF_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
    THROW 50013, N'ASSERTION FAILED: Default constraint DF_announcement_priority_level does not exist.', 1;

-- Assertion 5: Check constraint CK_announcement_priority_level exists
IF NOT EXISTS (
    SELECT 1 
    FROM sys.check_constraints 
    WHERE name = N'CK_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
    THROW 50014, N'ASSERTION FAILED: Check constraint CK_announcement_priority_level does not exist.', 1;

-- Assertion 6: Index IX_announcement_branch_priority_publish exists
IF NOT EXISTS (
    SELECT 1 
    FROM sys.indexes 
    WHERE name = N'IX_announcement_branch_priority_publish'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
    THROW 50015, N'ASSERTION FAILED: Index IX_announcement_branch_priority_publish does not exist.', 1;

-- Assertion 7: All records contain valid priority levels
IF EXISTS (
    SELECT 1 
    FROM management_schema.announcement
    WHERE priority_level NOT IN (N'LOW', N'MEDIUM', N'HIGH', N'URGENT')
)
    THROW 50016, N'ASSERTION FAILED: Invalid priority_level values found in table.', 1;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 7: VERIFICATION & FEED REPORTING QUERIES
-- ============================================================================
PRINT N'-- Batch 7: Verification queries & feed preview...';

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 1: Announcement Priority Breakdown by Category';
PRINT N'--------------------------------------------------------------------------------';
SELECT 
    announcement_type,
    sub_category,
    priority_level,
    COUNT(*) AS total_announcements,
    MIN(publish_at) AS earliest_published,
    MAX(publish_at) AS latest_published
FROM management_schema.announcement
WHERE is_active = 1
GROUP BY announcement_type, sub_category, priority_level
ORDER BY announcement_type, sub_category, priority_level;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 2: Pinned Priority Feed Preview (Urgent & High at Top)';
PRINT N'--------------------------------------------------------------------------------';
SELECT TOP 15
    a.announcement_id,
    b.branch_name,
    a.priority_level,
    a.announcement_type,
    a.sub_category,
    a.title,
    a.venue,
    a.start_date,
    a.publish_at,
    a.status
FROM management_schema.announcement a
JOIN management_schema.branch b ON a.branch_id = b.branch_id
WHERE a.is_active = 1
ORDER BY 
    CASE a.priority_level 
        WHEN N'URGENT' THEN 1 
        WHEN N'HIGH'   THEN 2 
        WHEN N'MEDIUM' THEN 3 
        ELSE 4 
    END ASC,
    a.publish_at DESC;

PRINT N'================================================================================';
PRINT N'SCRIPT 054 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
