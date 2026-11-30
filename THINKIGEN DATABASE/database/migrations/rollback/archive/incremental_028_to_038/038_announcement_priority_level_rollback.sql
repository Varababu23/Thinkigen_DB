/* Module migration: 038_announcement_priority_level_rollback (management domain) */
/*
    Rollback:  038_announcement_priority_level_rollback
    Purpose:   Reverts changes made by migration 038:
               - Drops index IX_announcement_branch_priority_publish.
               - Drops constraint CK_announcement_priority_level.
               - Drops constraint DF_announcement_priority_level.
               - Drops column priority_level from management_schema.announcement.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 038: Announcement Priority Level...';
PRINT N'========================================================================';

-- 1. Drop filtered index
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_priority_publish'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Dropping index IX_announcement_branch_priority_publish...';
    DROP INDEX IX_announcement_branch_priority_publish ON management_schema.announcement;
END;
GO

-- 2. Drop check constraint
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Dropping constraint CK_announcement_priority_level...';
    ALTER TABLE management_schema.announcement
        DROP CONSTRAINT CK_announcement_priority_level;
END;
GO

-- 3. Drop default constraint
IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Dropping constraint DF_announcement_priority_level...';
    ALTER TABLE management_schema.announcement
        DROP CONSTRAINT DF_announcement_priority_level;
END;
GO

-- 4. Drop column priority_level
IF COL_LENGTH(N'management_schema.announcement', N'priority_level') IS NOT NULL
BEGIN
    PRINT N'Dropping column priority_level from management_schema.announcement...';
    ALTER TABLE management_schema.announcement
        DROP COLUMN priority_level;
END;
GO

PRINT N'Rollback 038 completed successfully.';
GO
