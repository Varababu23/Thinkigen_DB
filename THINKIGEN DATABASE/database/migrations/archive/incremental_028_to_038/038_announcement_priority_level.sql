/* Module migration: 038_announcement_priority_level.sql */
/*
    Migration: 038_announcement_priority_level
    Purpose:   Add priority_level (NVARCHAR(20) NOT NULL DEFAULT 'MEDIUM') to management_schema.announcement
               to support announcement importance, urgency categorization, and pinned dashboard feeds.

    Design notes:
    - priority_level: Restricts priority to 'LOW', 'MEDIUM', 'HIGH', 'URGENT' via CK_announcement_priority_level.
    - DF_announcement_priority_level: Defaults to 'MEDIUM' for full backward compatibility.
    - IX_announcement_branch_priority_publish: Filtered nonclustered index on
      (school_id, branch_id, priority_level, publish_at) WHERE is_active = 1 for priority sorting.
    - Idempotent backfill assigns realistic priority levels to existing historical records.

    Rollback:
    - See database/migrations/rollback/038_announcement_priority_level_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 038: Announcement Priority Level...';
PRINT N'========================================================================';

-- 1. Add column priority_level with default constraint
IF COL_LENGTH(N'management_schema.announcement', N'priority_level') IS NULL
BEGIN
    PRINT N'Adding column priority_level to management_schema.announcement...';
    ALTER TABLE management_schema.announcement
        ADD priority_level NVARCHAR(20) NOT NULL
            CONSTRAINT DF_announcement_priority_level DEFAULT (N'MEDIUM');
END;
GO

-- 2. Add check constraint CK_announcement_priority_level
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Adding check constraint CK_announcement_priority_level...';
    ALTER TABLE management_schema.announcement
        ADD CONSTRAINT CK_announcement_priority_level
        CHECK (priority_level IN (N'LOW', N'MEDIUM', N'HIGH', N'URGENT'));
END;
GO

-- 3. Backfill realistic priority levels for existing announcements
PRINT N'Backfilling realistic priority levels for existing announcements...';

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
GO

-- 4. Create filtered index IX_announcement_branch_priority_publish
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
END;
GO

PRINT N'Migration 038 completed successfully.';
GO
