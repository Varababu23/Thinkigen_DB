/* ==============================================================================
   SCRIPT: 057_update_announcement_completed_status.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-01

   PURPOSE:
   1. Update CK_announcement_status on management_schema.announcement to allow
      ONLY the 3 statuses:
      - DRAFT     (start_date > UTC today: planned for future dates)
      - PUBLISHED (start_date <= UTC today AND end_date >= UTC today: started & ongoing)
      - COMPLETED (COALESCE(end_date, start_date) < UTC today: deadline finished)
      (ARCHIVED is removed.)
   2. Align all existing mock data rows on management_schema.announcement to
      these exact 3 statuses based on start_date and end_date.
   3. Execute verification assertions and print status audit reports across
      all 3 statuses (DRAFT, PUBLISHED, COMPLETED).

   IDEMPOTENCY:
   Safe to execute repeatedly in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Announcement 3-Status Update (DRAFT, PUBLISHED, COMPLETED)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'UTC Date:        ' + CONVERT(NVARCHAR(10), CAST(SYSUTCDATETIME() AS DATE), 120);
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
-- BATCH 2: REMEDIATE LEGACY ARCHIVED ROWS & UPDATE CK_announcement_status
-- ============================================================================
PRINT N'-- Batch 2: Remediating legacy ARCHIVED rows & updating CK_announcement_status...';

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE management_schema.announcement
    SET status = N'COMPLETED',
        updated_at = SYSUTCDATETIME()
    WHERE status = N'ARCHIVED';

    DECLARE @LegacyArchivedCount INT = @@ROWCOUNT;
    PRINT CONCAT(N'Converted ', @LegacyArchivedCount, N' legacy ARCHIVED row(s) to COMPLETED.');

    IF EXISTS (
        SELECT 1
        FROM sys.check_constraints
        WHERE name = N'CK_announcement_status'
          AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
    )
    BEGIN
        ALTER TABLE management_schema.announcement
            DROP CONSTRAINT CK_announcement_status;
    END;

    ALTER TABLE management_schema.announcement
        WITH CHECK ADD CONSTRAINT CK_announcement_status
        CHECK (status IN (N'DRAFT', N'PUBLISHED', N'COMPLETED'));

    COMMIT TRANSACTION;
    PRINT N'Check constraint CK_announcement_status updated to allow ONLY DRAFT, PUBLISHED, COMPLETED.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @Batch2Err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @Batch2Sev INT = ERROR_SEVERITY();
    DECLARE @Batch2State INT = ERROR_STATE();
    RAISERROR(N'Batch 2 failed: %s', @Batch2Sev, @Batch2State, @Batch2Err);
END CATCH;
GO

-- ============================================================================
-- BATCH 3: ALIGN MOCK DATA TO DRAFT / PUBLISHED / COMPLETED BY START & END DATE
-- ============================================================================
PRINT N'-- Batch 3: Aligning mock data statuses by start_date and end_date...';

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @UtcNow DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @UtcToday DATE = CAST(@UtcNow AS DATE);

    UPDATE management_schema.announcement
    SET status = CASE
            WHEN start_date IS NOT NULL AND start_date > @UtcToday THEN N'DRAFT'
            WHEN COALESCE(end_date, start_date) IS NOT NULL AND COALESCE(end_date, start_date) < @UtcToday THEN N'COMPLETED'
            ELSE N'PUBLISHED'
        END,
        updated_at = @UtcNow
    WHERE status <> CASE
            WHEN start_date IS NOT NULL AND start_date > @UtcToday THEN N'DRAFT'
            WHEN COALESCE(end_date, start_date) IS NOT NULL AND COALESCE(end_date, start_date) < @UtcToday THEN N'COMPLETED'
            ELSE N'PUBLISHED'
        END;

    DECLARE @AlignedCount INT = @@ROWCOUNT;
    PRINT CONCAT(N'Aligned ', @AlignedCount, N' announcement row(s) to DRAFT / PUBLISHED / COMPLETED.');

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
-- BATCH 3B: SEED ADDITIONAL ONGOING PUBLISHED ANNOUNCEMENTS FOR BOTH BRANCHES
-- ============================================================================
PRINT N'-- Batch 3B: Seeding additional ongoing PUBLISHED announcements for Branch 1 & Branch 2...';

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @NowUtc DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @TodayUtc DATE = CAST(@NowUtc AS DATE);
    DECLARE @AdminId BIGINT = COALESCE(
        (SELECT TOP 1 user_id FROM security_schema.users WHERE user_type IN (N'MANAGEMENT', N'PRINCIPAL') ORDER BY user_id ASC),
        (SELECT TOP 1 user_id FROM security_schema.users ORDER BY user_id ASC)
    );

    IF @AdminId IS NOT NULL
    BEGIN
        DECLARE @PublishedSeed TABLE
        (
            branch_rank       INT NOT NULL,
            announcement_type NVARCHAR(20) NOT NULL,
            sub_category      NVARCHAR(50) NOT NULL,
            title             NVARCHAR(200) NOT NULL,
            description       NVARCHAR(MAX) NOT NULL,
            target_audience   NVARCHAR(100) NOT NULL,
            venue             NVARCHAR(200) NULL,
            priority_level    NVARCHAR(20) NOT NULL,
            registration_url  NVARCHAR(2048) NULL,
            start_offset_days INT NOT NULL,
            end_offset_days   INT NOT NULL
        );

        INSERT INTO @PublishedSeed
            (branch_rank, announcement_type, sub_category, title, description, target_audience, venue, priority_level, registration_url, start_offset_days, end_offset_days)
        VALUES
            -- Branch 1 (Central Campus) Ongoing PUBLISHED (8 items across all categories)
            (1, N'ACADEMIC', N'EXAMS',
             N'Central Campus Term-2 Practical Lab Viva & Internal Assessment Window',
             N'Ongoing science and computer laboratory practical evaluations for Classes 8-10 at Central Campus.',
             N'STUDENTS', N'Central Campus Science & Computer Labs', N'HIGH', NULL, -3, 10),
            (1, N'ACADEMIC', N'SYLLABUS',
             N'Central Campus Term-2 Revision Worksheets & Question Bank Portal Live',
             N'Chapter-wise practice sets and solved sample papers are active on the student portal through term completion.',
             N'STUDENTS', NULL, N'MEDIUM', NULL, -5, 25),
            (1, N'ACADEMIC', N'TIMETABLE',
             N'Central Campus Winter Coaching & Remedial Support Schedule Active',
             N'After-school remedial and Olympiad coaching slots are running across designated subject classrooms.',
             N'STUDENTS', N'Central Academic Block Rooms 101-110', N'MEDIUM', NULL, -4, 18),
            (1, N'NOTICE', N'STUDENT_INSTRUCTIONS',
             N'Central Campus Winter Uniform & Smart ID Card Compliance Drive',
             N'Mandatory winter uniform and visible RFID card verification active at all Central Campus entry gates.',
             N'ALL', N'Central Campus Main & East Gates', N'HIGH', NULL, -7, 30),
            (1, N'NOTICE', N'OTHER',
             N'Central Campus Book Fair & Digital Library Reading Week',
             N'Browse curated STEM, fiction, and competitive-exam collections at the Central Library Reading Hall.',
             N'ALL', N'Central Library Reading Hall', N'LOW', N'https://events.thinkigen.edu/central-book-fair', -2, 7),
            (1, N'EVENT', N'SPORTS',
             N'Central Campus Inter-House Winter Badminton & Table Tennis League',
             N'Daily knockout and league fixtures underway in the Central Indoor Sports Complex.',
             N'STUDENTS', N'Central Indoor Sports Complex', N'MEDIUM', N'https://events.thinkigen.edu/central-winter-sports', -2, 6),
            (1, N'EVENT', N'CULTURAL',
             N'Central Campus Winter Fine Arts & Photography Exhibition Open',
             N'Student paintings, photography entries, and craft installations on display all week.',
             N'ALL', N'Central Fine Arts Gallery', N'LOW', N'https://events.thinkigen.edu/central-arts-expo', -1, 8),
            (1, N'EVENT', N'ALUMNI_EVENTS',
             N'Central Campus Alumni Career Mentoring & Mock Interview Week',
             N'Live 1-on-1 mentoring and portfolio review sessions hosted by Central Campus alumni.',
             N'STUDENTS', N'Central Auditorium & Seminar Room', N'HIGH', N'https://events.thinkigen.edu/central-alumni-week', -1, 9),

            -- Branch 2 (North Campus) Ongoing PUBLISHED (8 items across all categories)
            (2, N'ACADEMIC', N'EXAMS',
             N'North Campus Term-2 Practical Assessment & Project Viva Schedule',
             N'Subject teachers are conducting practical and project viva assessments at North Campus laboratories.',
             N'STUDENTS', N'North Campus STEM Labs 1-4', N'HIGH', NULL, -3, 10),
            (2, N'ACADEMIC', N'SYLLABUS',
             N'North Campus Term-2 Unified Revision Modules & Mock Papers Active',
             N'Downloadable revision guides and topic checklists are live for all North Campus classes.',
             N'STUDENTS', NULL, N'MEDIUM', NULL, -5, 25),
            (2, N'ACADEMIC', N'TIMETABLE',
             N'North Campus Winter Assembly & Extended Lab Timetable Active',
             N'Updated morning assembly timings and extended practical lab blocks currently in effect at North Campus.',
             N'ALL', N'North Campus Academic Wing', N'HIGH', NULL, -6, 20),
            (2, N'NOTICE', N'STUDENT_INSTRUCTIONS',
             N'North Campus Transport Gate & RFID Boarding Verification Active',
             N'Students must scan RFID badges on boarding North Campus buses and entering morning classrooms.',
             N'ALL', N'North Campus Bus Bay & Main Gate', N'URGENT', NULL, -7, 30),
            (2, N'NOTICE', N'OTHER',
             N'North Campus Annual Health, Dental & Vision Screening Camp',
             N'Pediatric and vision screening booths open across this week for North Campus students.',
             N'ALL', N'North Campus Health & Wellness Center', N'HIGH', N'https://events.thinkigen.edu/north-health-camp', -2, 5),
            (2, N'EVENT', N'SPORTS',
             N'North Campus Inter-Section Football & Basketball Winter Cup',
             N'Afternoon league matches underway across North Campus turf grounds and basketball courts.',
             N'STUDENTS', N'North Campus Turf & Courts 1-2', N'MEDIUM', N'https://events.thinkigen.edu/north-winter-cup', -2, 7),
            (2, N'EVENT', N'CULTURAL',
             N'North Campus Performing Arts, Choir & Theatre Rehearsal Week',
             N'Active stage rehearsals and preliminary showcases for the North Campus cultural festival.',
             N'ALL', N'North Campus Performing Arts Auditorium', N'LOW', N'https://events.thinkigen.edu/north-cultural-week', -1, 8),
            (2, N'EVENT', N'ALUMNI_EVENTS',
             N'North Campus Alumni STEM & Startup Mentorship Sessions',
             N'Ongoing alumni workshops guiding North Campus senior students on engineering, biotech, and design.',
             N'STUDENTS', N'North Campus Innovation Seminar Hall', N'HIGH', N'https://events.thinkigen.edu/north-alumni-mentors', -1, 11);

        ;WITH TargetBranches AS (
            SELECT
                b.branch_id,
                b.school_id,
                COALESCE(
                    (SELECT TOP 1 ay.academic_year_id FROM management_schema.academic_year ay WHERE ay.school_id = b.school_id AND ay.is_current = 1 ORDER BY ay.academic_year_id DESC),
                    (SELECT TOP 1 ay.academic_year_id FROM management_schema.academic_year ay WHERE ay.school_id = b.school_id ORDER BY ay.academic_year_id DESC),
                    1
                ) AS academic_year_id,
                ROW_NUMBER() OVER (ORDER BY b.branch_id ASC) AS branch_rank
            FROM management_schema.branch b
            WHERE b.is_active = 1
        )
        INSERT INTO management_schema.announcement
        (
            school_id, branch_id, academic_year_id,
            announcement_type, sub_category, title, description,
            target_audience, venue, priority_level, registration_url,
            start_date, end_date, publish_at, status, is_active,
            created_at, created_by, updated_at, updated_by
        )
        SELECT
            tb.school_id,
            tb.branch_id,
            tb.academic_year_id,
            ps.announcement_type,
            ps.sub_category,
            ps.title,
            ps.description,
            ps.target_audience,
            ps.venue,
            ps.priority_level,
            ps.registration_url,
            DATEADD(DAY, ps.start_offset_days, @TodayUtc),
            DATEADD(DAY, ps.end_offset_days, @TodayUtc),
            DATEADD(DAY, ps.start_offset_days - 2, @NowUtc),
            N'PUBLISHED',
            1,
            @NowUtc,
            @AdminId,
            @NowUtc,
            @AdminId
        FROM @PublishedSeed ps
        INNER JOIN TargetBranches tb
            ON tb.branch_rank = ps.branch_rank
        WHERE NOT EXISTS (
            SELECT 1
            FROM management_schema.announcement existing
            WHERE existing.school_id = tb.school_id
              AND existing.branch_id = tb.branch_id
              AND existing.title = ps.title
        );

        DECLARE @SeededPublishedCount INT = @@ROWCOUNT;
        PRINT CONCAT(N'Seeded ', @SeededPublishedCount, N' new ongoing PUBLISHED announcement(s) across Branch 1 & Branch 2.');
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @Batch3BErr NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @Batch3BSev INT = ERROR_SEVERITY();
    DECLARE @Batch3BState INT = ERROR_STATE();
    RAISERROR(N'Batch 3B failed: %s', @Batch3BSev, @Batch3BState, @Batch3BErr);
END CATCH;
GO

-- ============================================================================
-- BATCH 4: EXECUTE VERIFICATION ASSERTIONS (ALL 3 STATUSES)
-- ============================================================================
PRINT N'-- Batch 4: Executing verification assertions...';

DECLARE @UtcTodayCheck DATE = CAST(SYSUTCDATETIME() AS DATE);

-- Assertion 1: CK_announcement_status exists, allows DRAFT/PUBLISHED/COMPLETED, and excludes ARCHIVED
IF NOT EXISTS (
    SELECT 1
    FROM sys.check_constraints
    WHERE name = N'CK_announcement_status'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
      AND definition LIKE N'%DRAFT%'
      AND definition LIKE N'%PUBLISHED%'
      AND definition LIKE N'%COMPLETED%'
      AND definition NOT LIKE N'%ARCHIVED%'
)
    THROW 50010, N'ASSERTION FAILED: CK_announcement_status is missing or does not strictly enforce (DRAFT, PUBLISHED, COMPLETED).', 1;

-- Assertion 2: No invalid or ARCHIVED status values exist in table
IF EXISTS (
    SELECT 1
    FROM management_schema.announcement
    WHERE status NOT IN (N'DRAFT', N'PUBLISHED', N'COMPLETED')
)
    THROW 50011, N'ASSERTION FAILED: Found row(s) with status outside (DRAFT, PUBLISHED, COMPLETED).', 1;

-- Assertion 3: Every DRAFT row has start_date in the future
IF EXISTS (
    SELECT 1
    FROM management_schema.announcement
    WHERE status = N'DRAFT'
      AND (start_date IS NULL OR start_date <= @UtcTodayCheck)
)
    THROW 50012, N'ASSERTION FAILED: Found DRAFT row whose start_date is not in the future.', 1;

-- Assertion 4: Every PUBLISHED row has started (start_date <= today) and not finished (end_date >= today)
IF EXISTS (
    SELECT 1
    FROM management_schema.announcement
    WHERE status = N'PUBLISHED'
      AND (
          (start_date IS NOT NULL AND start_date > @UtcTodayCheck)
          OR (COALESCE(end_date, start_date) IS NOT NULL AND COALESCE(end_date, start_date) < @UtcTodayCheck)
      )
)
    THROW 50013, N'ASSERTION FAILED: Found PUBLISHED row outside active [start_date, end_date] window.', 1;

-- Assertion 5: Every COMPLETED row has deadline < UTC today
IF EXISTS (
    SELECT 1
    FROM management_schema.announcement
    WHERE status = N'COMPLETED'
      AND (COALESCE(end_date, start_date) IS NULL OR COALESCE(end_date, start_date) >= @UtcTodayCheck)
)
    THROW 50014, N'ASSERTION FAILED: Found COMPLETED row whose deadline has not yet passed.', 1;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 5: STATUS AUDIT & VERIFICATION REPORTS
-- ============================================================================
PRINT N'-- Batch 5: Status audit & verification reports...';

DECLARE @UtcTodayReport DATE = CAST(SYSUTCDATETIME() AS DATE);

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 1: Announcement Status Summary (DRAFT, PUBLISHED, COMPLETED)';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    s.status_name                                                           AS [Status],
    COUNT(a.announcement_id)                                                AS [Total Rows],
    SUM(CASE WHEN a.is_active = 1 THEN 1 ELSE 0 END)                        AS [Active Rows],
    SUM(CASE WHEN a.announcement_id IS NOT NULL AND a.start_date > @UtcTodayReport
             THEN 1 ELSE 0 END)                                             AS [Future (start_date > UTC Today)],
    SUM(CASE WHEN a.announcement_id IS NOT NULL
                  AND (a.start_date IS NULL OR a.start_date <= @UtcTodayReport)
                  AND (COALESCE(a.end_date, a.start_date) IS NULL OR COALESCE(a.end_date, a.start_date) >= @UtcTodayReport)
             THEN 1 ELSE 0 END)                                             AS [Ongoing (Started & Not Finished)],
    SUM(CASE WHEN a.announcement_id IS NOT NULL
                  AND COALESCE(a.end_date, a.start_date) < @UtcTodayReport
             THEN 1 ELSE 0 END)                                             AS [Deadline Completed (< UTC Today)]
FROM (VALUES
    (N'DRAFT'),
    (N'PUBLISHED'),
    (N'COMPLETED')
) AS s(status_name)
LEFT JOIN management_schema.announcement a
    ON a.status = s.status_name
GROUP BY s.status_name
ORDER BY
    CASE s.status_name
        WHEN N'DRAFT' THEN 1
        WHEN N'PUBLISHED' THEN 2
        WHEN N'COMPLETED' THEN 3
    END;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 1B: Branch-Wise Status Summary (DRAFT, PUBLISHED, COMPLETED)';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    b.branch_id                                                      AS [Branch ID],
    b.branch_name                                                    AS [Branch Name],
    COUNT(a.announcement_id)                                         AS [Total],
    SUM(CASE WHEN a.status = N'DRAFT' THEN 1 ELSE 0 END)             AS [DRAFT],
    SUM(CASE WHEN a.status = N'PUBLISHED' THEN 1 ELSE 0 END)         AS [PUBLISHED],
    SUM(CASE WHEN a.status = N'COMPLETED' THEN 1 ELSE 0 END)         AS [COMPLETED]
FROM management_schema.branch b
LEFT JOIN management_schema.announcement a
    ON a.branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_name
ORDER BY b.branch_id;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 2: Status Distribution by Announcement Type & Sub-Category';
PRINT N'--------------------------------------------------------------------------------';
SELECT
    announcement_type                                                AS [Announcement Type],
    sub_category                                                     AS [Sub-Category],
    COUNT(*)                                                         AS [Total],
    SUM(CASE WHEN status = N'DRAFT' THEN 1 ELSE 0 END)               AS [DRAFT],
    SUM(CASE WHEN status = N'PUBLISHED' THEN 1 ELSE 0 END)           AS [PUBLISHED],
    SUM(CASE WHEN status = N'COMPLETED' THEN 1 ELSE 0 END)           AS [COMPLETED]
FROM management_schema.announcement
GROUP BY announcement_type, sub_category
ORDER BY announcement_type, sub_category;

PRINT N'--------------------------------------------------------------------------------';
PRINT N'REPORT 3: Sample Records Across All 3 Statuses';
PRINT N'--------------------------------------------------------------------------------';
;WITH RankedByStatus AS (
    SELECT
        announcement_id,
        announcement_type,
        sub_category,
        title,
        start_date,
        end_date,
        COALESCE(end_date, start_date) AS effective_deadline,
        publish_at,
        status,
        is_active,
        ROW_NUMBER() OVER (PARTITION BY status ORDER BY start_date ASC, announcement_id ASC) AS rn
    FROM management_schema.announcement
)
SELECT
    status,
    announcement_id,
    announcement_type,
    sub_category,
    title,
    start_date,
    end_date,
    effective_deadline,
    @UtcTodayReport AS utc_today,
    is_active
FROM RankedByStatus
WHERE rn <= 5
ORDER BY
    CASE status
        WHEN N'DRAFT' THEN 1
        WHEN N'PUBLISHED' THEN 2
        WHEN N'COMPLETED' THEN 3
    END,
    rn;

PRINT N'================================================================================';
PRINT N'SCRIPT 057 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
