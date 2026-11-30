/* Module migration: 037_announcement_venue.sql */
/*
    Migration: 037_announcement_venue
    Purpose:   Add venue (NVARCHAR(200) NULL) to management_schema.announcement
               to support physical and event location tracking for campus events,
               parent-teacher conferences, sports tournaments, and cultural galas.

    Design notes:
    - venue: Optional physical venue or assembly hall location (e.g. 'Main Auditorium',
      'Sports Complex - Cricket Oval', 'STEM Pavilion'). Nullable for digital notices.
    - IX_announcement_branch_venue: Filtered nonclustered index on (branch_id, venue, start_date)
      WHERE venue IS NOT NULL AND is_active = 1 for venue utilization and event calendars.
    - Idempotent backfill maps existing physical events, conferences, and sports meets
      to realistic campus locations.

    Rollback:
    - See database/migrations/rollback/037_announcement_venue_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 037: Announcement Venue Tracking...';
PRINT N'========================================================================';

-- 1. Add column venue (nullable)
IF COL_LENGTH(N'management_schema.announcement', N'venue') IS NULL
BEGIN
    PRINT N'Adding column venue to management_schema.announcement...';
    ALTER TABLE management_schema.announcement
        ADD venue NVARCHAR(200) NULL;
END;
GO

-- 2. Backfill existing physical events and meetings with realistic venues
IF EXISTS (
    SELECT 1 FROM management_schema.announcement
    WHERE venue IS NULL AND announcement_type = N'EVENT'
)
BEGIN
    PRINT N'Backfilling realistic venues for existing announcements...';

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
END;
GO

-- 3. Create filtered index IX_announcement_branch_venue
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_venue'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
BEGIN
    PRINT N'Creating filtered index IX_announcement_branch_venue...';
    CREATE NONCLUSTERED INDEX IX_announcement_branch_venue
        ON management_schema.announcement (branch_id, venue, start_date)
        WHERE venue IS NOT NULL AND is_active = 1;
END;
GO

PRINT N'Migration 037 completed successfully.';
GO
