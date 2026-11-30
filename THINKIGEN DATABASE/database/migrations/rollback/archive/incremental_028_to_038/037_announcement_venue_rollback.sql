/* Module migration: 037_announcement_venue_rollback (management domain) */
/*
    Rollback:  037_announcement_venue_rollback
    Purpose:   Reverts changes made by migration 037:
               - Drops index IX_announcement_branch_venue.
               - Drops column venue from management_schema.announcement.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 037: Announcement Venue Tracking...';
PRINT N'========================================================================';

-- 1. Drop filtered index
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_venue'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Dropping index IX_announcement_branch_venue...';
    DROP INDEX IX_announcement_branch_venue ON management_schema.announcement;
END;
GO

-- 2. Drop column venue
IF COL_LENGTH(N'management_schema.announcement', N'venue') IS NOT NULL
BEGIN
    PRINT N'Dropping column venue from management_schema.announcement...';
    ALTER TABLE management_schema.announcement
        DROP COLUMN venue;
END;
GO

PRINT N'Rollback 037 completed successfully.';
GO
