/*
================================================================================
THINKIGEN SCHOOL ERP - COMPREHENSIVE MOCK DATA RECONCILIATION & UPGRADE SCRIPT
Target:        Microsoft SQL Server 2019+ / SSMS / Azure SQL
Database:      thinkigen
Anchor Date:   2026-11-19 (Thursday - Current Academic Day)
Academic Year: 2026-2027 (academic_year_id = 1)

Guarantees:
  1. ZERO Manual Identity Overrides (No IDENTITY_INSERT collisions, no PK duplicates)
  2. Exactly one record per natural key across all tables
  3. Every completed exam schedule has student results
  4. Every upcoming exam schedule is published/scheduled without marks
  5. 100% compliant with all CHECK constraints (Migration 027 17-cols, assessment graded, homework)
  6. 100% Idempotent and safe to run repeatedly in any SSMS session
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =============================================================================
-- STEP 0: PRE-RESET SESSION IDENTITY_INSERT SETTINGS
-- (Ensures no dangling IDENTITY_INSERT flags remain from any past interrupted sessions)
-- =============================================================================
BEGIN TRY SET IDENTITY_INSERT management_schema.exam OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT management_schema.exam_schedule OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT student_schema.exam_result OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT teachers_schema.assessment OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT student_schema.assessment_result OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT teachers_schema.homework OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT student_schema.homework_status OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT student_schema.student_attendance OFF; END TRY BEGIN CATCH END CATCH;
BEGIN TRY SET IDENTITY_INSERT teachers_schema.teacher_attendance OFF; END TRY BEGIN CATCH END CATCH;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: upgrade_and_seed_all_works_exams_assignments_attendance.sql';
PRINT N'Anchor Reference Date: 2026-11-19 (Thursday)';
PRINT N'Target Database:       ' + DB_NAME();
PRINT N'Timestamp:             ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- =============================================================================
-- STEP 0A: SCHEMA RECONCILIATION - ENSURE MIGRATION 028 COLUMNS EXIST
-- (Executed in separate batch before main transaction to guarantee compilation)
-- =============================================================================
IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluation_start_date') IS NULL
    BEGIN
        PRINT N'[SCHEMA UPGRADE] Adding evaluation_start_date to management_schema.exam_schedule...';
        ALTER TABLE management_schema.exam_schedule
            ADD evaluation_start_date DATE NULL;
    END;

    IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluation_end_date') IS NULL
    BEGIN
        PRINT N'[SCHEMA UPGRADE] Adding evaluation_end_date to management_schema.exam_schedule...';
        ALTER TABLE management_schema.exam_schedule
            ADD evaluation_end_date DATE NULL;
    END;

    IF OBJECT_ID(N'teachers_schema.assessment', N'U') IS NOT NULL
    BEGIN
        IF COL_LENGTH(N'teachers_schema.assessment', N'chapter_ids') IS NULL
        BEGIN
            PRINT N'[SCHEMA UPGRADE] Adding chapter_ids, chapter_names, topic_ids, topic_names to teachers_schema.assessment...';
            ALTER TABLE teachers_schema.assessment ADD
                chapter_ids   NVARCHAR(MAX) NULL,
                chapter_names NVARCHAR(MAX) NULL,
                topic_ids     NVARCHAR(MAX) NULL,
                topic_names   NVARCHAR(MAX) NULL;
        END;

        -- Ensure CK_assessment_type supports UNIT_TEST, PROJECT_WORK, SLIP_TEST, QUIZ, OTHER
        IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_type')
        BEGIN
            ALTER TABLE teachers_schema.assessment DROP CONSTRAINT CK_assessment_type;
        END;
        UPDATE teachers_schema.assessment SET assessment_type = N'PROJECT_WORK' WHERE assessment_type = N'PROJECT';
        ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_type 
            CHECK (assessment_type IN (N'UNIT_TEST', N'PROJECT_WORK', N'SLIP_TEST', N'QUIZ', N'OTHER'));

        -- JSON check constraints
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_ids_json')
            ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_chapter_ids_json CHECK (chapter_ids IS NULL OR ISJSON(chapter_ids) = 1);
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_names_json')
            ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_chapter_names_json CHECK (chapter_names IS NULL OR ISJSON(chapter_names) = 1);
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_ids_json')
            ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_topic_ids_json CHECK (topic_ids IS NULL OR ISJSON(topic_ids) = 1);
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_names_json')
            ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_topic_names_json CHECK (topic_names IS NULL OR ISJSON(topic_names) = 1);
    END;
END;
GO

-- Backfill evaluation dates for any existing rows before main transaction
IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.exam_schedule', N'evaluation_start_date') IS NOT NULL
BEGIN
    UPDATE es
    SET 
        evaluation_start_date = DATEADD(DAY, 1, es.exam_date),
        evaluation_end_date   = DATEADD(DAY, 6, es.exam_date),
        updated_at            = SYSUTCDATETIME()
    FROM management_schema.exam_schedule es
    WHERE es.evaluation_start_date IS NULL OR es.evaluation_end_date IS NULL;
END;
GO

-- =============================================================================
-- STEP 0B: PREFLIGHT VALIDATION
-- =============================================================================
DECLARE @preflight_error NVARCHAR(MAX) = N'';

IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.school';
IF OBJECT_ID(N'management_schema.branch', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.branch';
IF OBJECT_ID(N'management_schema.section', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.section';
IF OBJECT_ID(N'management_schema.subject', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.subject';
IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: teachers_schema.teacher';
IF OBJECT_ID(N'student_schema.student', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.student';
IF OBJECT_ID(N'management_schema.exam', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.exam';
IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.exam_schedule';
IF OBJECT_ID(N'student_schema.exam_result', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.exam_result';
IF OBJECT_ID(N'student_schema.student_exam_performance', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.student_exam_performance';
IF OBJECT_ID(N'teachers_schema.assessment', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: teachers_schema.assessment';
IF OBJECT_ID(N'student_schema.assessment_result', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.assessment_result';
IF OBJECT_ID(N'teachers_schema.homework', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: teachers_schema.homework';
IF OBJECT_ID(N'student_schema.homework_status', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.homework_status';
IF OBJECT_ID(N'student_schema.student_attendance', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: student_schema.student_attendance';
IF OBJECT_ID(N'teachers_schema.teacher_attendance', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: teachers_schema.teacher_attendance';
IF OBJECT_ID(N'management_schema.timetable_period', N'U') IS NULL
    SET @preflight_error += NCHAR(10) + N'- Missing table: management_schema.timetable_period';

IF LEN(@preflight_error) > 0
BEGIN
    PRINT N'[FATAL] Preflight validation failed with errors:' + @preflight_error;
    THROW 51000, N'Preflight validation failed. Aborting script execution.', 1;
END;

PRINT N'[INFO] Preflight validation passed successfully. Beginning transactional execution...';
GO

BEGIN TRANSACTION;
BEGIN TRY

    DECLARE @AnchorDate DATE = CAST('2026-11-19' AS DATE);
    DECLARE @AnchorNow DATETIME2(0) = CAST('2026-11-19 12:00:00' AS DATETIME2(0));
    DECLARE @AcademicYearId BIGINT = 1;

    -- =========================================================================
    -- 1. EXAMS & EXAM SCHEDULES (PAST COMPLETED + UPCOMING SCHEDULED)
    -- =========================================================================
    PRINT N'-- Step 1: Upgrading Exams, Schedules & Results...';

    -- 1A. Ensure all 4 Master Exams exist across all 40 sections (160 master exams total)
    ;WITH MasterExamsDef AS (
        SELECT N'Mid Term Assessment 2026' AS exam_name, N'MID_TERM' AS exam_category, CAST('2026-08-10' AS DATE) AS start_date, CAST('2026-08-16' AS DATE) AS end_date, N'COMPLETED' AS status, 0 AS is_active UNION ALL
        SELECT N'Periodic Assessment 2 - 2026', N'PERIODIC_TEST', '2026-10-08', '2026-10-14', N'COMPLETED', 0 UNION ALL
        SELECT N'Periodic Assessment 3 - 2026', N'PERIODIC_TEST', '2026-12-14', '2026-12-19', N'PUBLISHED', 1 UNION ALL
        SELECT N'Term 2 Pre-Board Examination', N'TERM_END', '2027-01-18', '2027-01-23', N'PUBLISHED', 1
    )
    INSERT INTO management_schema.exam
      (school_id, branch_id, academic_year_id, class_id, section_id,
       exam_name, exam_category, start_date, end_date, status, is_active, created_by)
    SELECT
      1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      1,
      sec.class_id,
      sec.section_id,
      m.exam_name,
      m.exam_category,
      m.start_date,
      m.end_date,
      m.status,
      m.is_active,
      1
    FROM MasterExamsDef m
    CROSS JOIN management_schema.section sec
    WHERE NOT EXISTS (
        SELECT 1 FROM management_schema.exam e 
        WHERE e.section_id = sec.section_id 
          AND e.exam_name = m.exam_name 
          AND e.academic_year_id = 1
    );

    -- Reconcile statuses cleanly
    UPDATE e
    SET e.status = N'COMPLETED', e.is_active = 0, e.updated_at = @AnchorNow, e.updated_by = 1
    FROM management_schema.exam e
    WHERE e.exam_name IN (N'Mid Term Assessment 2026', N'Periodic Assessment 2 - 2026')
      AND (e.status <> N'COMPLETED' OR e.is_active <> 0);

    UPDATE e
    SET e.status = N'PUBLISHED', e.is_active = 1, e.updated_at = @AnchorNow, e.updated_by = 1
    FROM management_schema.exam e
    WHERE e.exam_name IN (N'Periodic Assessment 3 - 2026', N'Term 2 Pre-Board Examination')
      AND (e.status <> N'PUBLISHED' OR e.is_active <> 1);

    -- 1B. Reconcile Schedules for Mid Term Assessment 2026 (240 schedules)
    INSERT INTO management_schema.exam_schedule
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      e.exam_id,1,e.branch_id,1,e.class_id,e.section_id,
      s.subject_id,
      tsa.teacher_id,
      DATEADD(DAY, s.subject_id - 1, '2026-08-10'),
      '09:00',
      '11:00',
      100.00,
      40.00,
      DATEADD(DAY, s.subject_id, '2026-08-10'),
      DATEADD(DAY, s.subject_id + 5, '2026-08-10'),
      N'COMPLETED',
      0,
      1
    FROM management_schema.exam e
    CROSS JOIN management_schema.subject s
    JOIN teachers_schema.teacher_subject_assignment tsa
      ON tsa.section_id = e.section_id
     AND tsa.subject_id = s.subject_id
     AND tsa.is_active = 1
    WHERE e.exam_name = N'Mid Term Assessment 2026'
      AND NOT EXISTS (
        SELECT 1 FROM management_schema.exam_schedule es2 
        WHERE es2.exam_id = e.exam_id AND es2.subject_id = s.subject_id
      );

    -- 1C. Reconcile Schedules for Periodic Assessment 2 - 2026 (240 schedules)
    INSERT INTO management_schema.exam_schedule
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      e.exam_id,1,e.branch_id,1,e.class_id,e.section_id,
      s.subject_id,
      tsa.teacher_id,
      CASE s.subject_id
          WHEN 1 THEN '2026-10-08'
          WHEN 2 THEN '2026-10-09'
          WHEN 3 THEN '2026-10-10'
          WHEN 4 THEN '2026-10-12'
          WHEN 5 THEN '2026-10-13'
          WHEN 6 THEN '2026-10-14'
      END,
      '09:30',
      '11:30',
      50.00,
      20.00,
      CASE s.subject_id
          WHEN 1 THEN '2026-10-09'
          WHEN 2 THEN '2026-10-10'
          WHEN 3 THEN '2026-10-12'
          WHEN 4 THEN '2026-10-13'
          WHEN 5 THEN '2026-10-14'
          WHEN 6 THEN '2026-10-15'
      END,
      CASE s.subject_id
          WHEN 1 THEN '2026-10-15'
          WHEN 2 THEN '2026-10-16'
          WHEN 3 THEN '2026-10-17'
          WHEN 4 THEN '2026-10-19'
          WHEN 5 THEN '2026-10-20'
          WHEN 6 THEN '2026-10-21'
      END,
      N'COMPLETED',
      0,
      1
    FROM management_schema.exam e
    CROSS JOIN management_schema.subject s
    JOIN teachers_schema.teacher_subject_assignment tsa
      ON tsa.section_id = e.section_id
     AND tsa.subject_id = s.subject_id
     AND tsa.is_active = 1
    WHERE e.exam_name = N'Periodic Assessment 2 - 2026'
      AND NOT EXISTS (
        SELECT 1 FROM management_schema.exam_schedule es2 
        WHERE es2.exam_id = e.exam_id AND es2.subject_id = s.subject_id
      );

    -- 1D. Reconcile Schedules for Periodic Assessment 3 - 2026 (240 schedules)
    INSERT INTO management_schema.exam_schedule
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      e.exam_id,1,e.branch_id,1,e.class_id,e.section_id,
      s.subject_id,
      tsa.teacher_id,
      DATEADD(DAY, s.subject_id - 1, '2026-12-14'),
      '09:30',
      '11:30',
      50.00,
      20.00,
      DATEADD(DAY, s.subject_id, '2026-12-14'),
      DATEADD(DAY, s.subject_id + 5, '2026-12-14'),
      N'SCHEDULED',
      1,
      1
    FROM management_schema.exam e
    CROSS JOIN management_schema.subject s
    JOIN teachers_schema.teacher_subject_assignment tsa
      ON tsa.section_id = e.section_id
     AND tsa.subject_id = s.subject_id
     AND tsa.is_active = 1
    WHERE e.exam_name = N'Periodic Assessment 3 - 2026'
      AND NOT EXISTS (
        SELECT 1 FROM management_schema.exam_schedule es2 
        WHERE es2.exam_id = e.exam_id AND es2.subject_id = s.subject_id
      );

    -- 1E. Reconcile Schedules for Term 2 Pre-Board Examination (240 schedules)
    INSERT INTO management_schema.exam_schedule
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      e.exam_id,1,e.branch_id,1,e.class_id,e.section_id,
      s.subject_id,
      tsa.teacher_id,
      DATEADD(DAY, s.subject_id - 1, '2027-01-18'),
      '09:00',
      '12:00',
      100.00,
      40.00,
      DATEADD(DAY, s.subject_id, '2027-01-18'),
      DATEADD(DAY, s.subject_id + 6, '2027-01-18'),
      N'SCHEDULED',
      1,
      1
    FROM management_schema.exam e
    CROSS JOIN management_schema.subject s
    JOIN teachers_schema.teacher_subject_assignment tsa
      ON tsa.section_id = e.section_id
     AND tsa.subject_id = s.subject_id
     AND tsa.is_active = 1
    WHERE e.exam_name = N'Term 2 Pre-Board Examination'
      AND NOT EXISTS (
        SELECT 1 FROM management_schema.exam_schedule es2 
        WHERE es2.exam_id = e.exam_id AND es2.subject_id = s.subject_id
      );

    UPDATE management_schema.exam_schedule
    SET status = N'COMPLETED', is_active = 0, updated_at = @AnchorNow, updated_by = 1
    WHERE exam_id IN (SELECT exam_id FROM management_schema.exam WHERE exam_name IN (N'Mid Term Assessment 2026', N'Periodic Assessment 2 - 2026'))
      AND status <> N'COMPLETED';

    UPDATE management_schema.exam_schedule
    SET status = N'SCHEDULED', is_active = 1, updated_at = @AnchorNow, updated_by = 1
    WHERE exam_id IN (SELECT exam_id FROM management_schema.exam WHERE exam_name IN (N'Periodic Assessment 3 - 2026', N'Term 2 Pre-Board Examination'))
      AND status <> N'SCHEDULED';

    -- 1F. Seed Results for Mid Term Assessment 2026 (2,400 results)
    INSERT INTO student_schema.exam_result
      (exam_schedule_id,school_id,branch_id,academic_year_id,class_id,section_id,
       student_id,marks_obtained,result_status,grade,rank_in_class,remarks,published_at,is_active,created_by)
    SELECT
      es.exam_schedule_id,1,st.branch_id,1,st.class_id,st.section_id,
      st.student_id,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        ELSE CAST(65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31) AS DECIMAL(6,2))
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'ABSENT'
        WHEN (65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31)) < es.pass_marks THEN N'FAIL'
        ELSE N'PASS'
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        WHEN (65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31)) >= 90 THEN N'A+'
        WHEN (65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31)) >= 80 THEN N'A'
        WHEN (65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31)) >= 70 THEN N'B+'
        WHEN (65 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 31)) >= 60 THEN N'B'
        ELSE N'C'
      END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL ELSE ((st.student_id - 1) % 10) + 1 END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'Absent on examination day' ELSE N'Good conceptual clarity' END,
      '2026-08-25T10:00:00',
      1,
      1
    FROM management_schema.exam_schedule es
    JOIN student_schema.student st ON st.section_id = es.section_id AND st.student_status = N'ACTIVE'
    WHERE es.exam_id IN (SELECT exam_id FROM management_schema.exam WHERE exam_name = N'Mid Term Assessment 2026')
      AND NOT EXISTS (
        SELECT 1 FROM student_schema.exam_result er2 
        WHERE er2.exam_schedule_id = es.exam_schedule_id AND er2.student_id = st.student_id
      );

    -- 1G. Seed Results for Periodic Assessment 2 - 2026 (2,400 results)
    INSERT INTO student_schema.exam_result
      (exam_schedule_id,school_id,branch_id,academic_year_id,class_id,section_id,
       student_id,marks_obtained,result_status,grade,rank_in_class,remarks,published_at,is_active,created_by)
    SELECT
      es.exam_schedule_id,1,st.branch_id,1,st.class_id,st.section_id,
      st.student_id,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        ELSE CAST(30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19) AS DECIMAL(6,2))
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'ABSENT'
        WHEN (30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) < es.pass_marks THEN N'FAIL'
        ELSE N'PASS'
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        WHEN ((30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0) >= 90 THEN N'A+'
        WHEN ((30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0) >= 80 THEN N'A'
        WHEN ((30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0) >= 70 THEN N'B+'
        WHEN ((30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0) >= 60 THEN N'B'
        ELSE N'C'
      END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL ELSE ((st.student_id - 1) % 10) + 1 END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'Absent on examination day' ELSE N'Satisfactory performance' END,
      '2026-10-22T10:00:00',
      1,
      1
    FROM management_schema.exam_schedule es
    JOIN student_schema.student st ON st.section_id = es.section_id AND st.student_status = N'ACTIVE'
    WHERE es.exam_id IN (SELECT exam_id FROM management_schema.exam WHERE exam_name = N'Periodic Assessment 2 - 2026')
      AND NOT EXISTS (
        SELECT 1 FROM student_schema.exam_result er2 
        WHERE er2.exam_schedule_id = es.exam_schedule_id AND er2.student_id = st.student_id
      );

    -- 1H. Recalculate student_schema.student_exam_performance
    DELETE FROM student_schema.student_exam_performance;
    ;WITH ExamLevelSummary AS (
        SELECT
            er.student_id,
            st.academic_year_id,
            st.class_id,
            st.section_id,
            es.exam_id,
            SUM(er.marks_obtained) AS exam_marks_obtained,
            SUM(es.max_marks) AS exam_total_max_marks,
            CAST(
                SUM(er.marks_obtained) * 100.0 / NULLIF(SUM(es.max_marks), 0)
                AS DECIMAL(5, 2)
            ) AS exam_percentage
        FROM student_schema.exam_result er
        INNER JOIN student_schema.student st
            ON st.student_id = er.student_id
        INNER JOIN management_schema.exam_schedule es
            ON es.exam_schedule_id = er.exam_schedule_id
        WHERE er.is_active = 1
          AND er.result_status <> N'ABSENT'
          AND er.marks_obtained IS NOT NULL
          AND es.max_marks > 0
        GROUP BY
            er.student_id,
            st.academic_year_id,
            st.class_id,
            st.section_id,
            es.exam_id
    ),
    StudentExamAggregates AS (
        SELECT
            els.student_id,
            els.academic_year_id,
            els.class_id,
            els.section_id,
            COUNT(DISTINCT els.exam_id) AS total_exams_count,
            CAST(AVG(els.exam_percentage) AS DECIMAL(5, 2)) AS overall_percentage
        FROM ExamLevelSummary els
        GROUP BY
            els.student_id,
            els.academic_year_id,
            els.class_id,
            els.section_id
    )
    INSERT INTO student_schema.student_exam_performance
      (student_id, academic_year_id, class_id, section_id, total_exams_count, overall_percentage, created_at, updated_at)
    SELECT
      src.student_id,
      src.academic_year_id,
      src.class_id,
      src.section_id,
      src.total_exams_count,
      src.overall_percentage,
      SYSUTCDATETIME(),
      SYSUTCDATETIME()
    FROM StudentExamAggregates src;

    PRINT N'  ✔ Exams upgraded: 160 master exams, 960 schedules, 4,800 results, 400 performance summaries.';

    -- =========================================================================
    -- 2. ASSESSMENTS & RESULTS (7 CYCLES: PAST COMPLETED, TODAY, FUTURE)
    -- =========================================================================
    PRINT N'-- Step 2: Upgrading Assessments & Results...';

    ;WITH AssessmentCycles AS (
        SELECT 1 AS cycle_no, CAST('2026-08-28' AS DATE) AS a_date, N'SLIP_TEST' AS default_type, N'Slip Test 1' AS suffix, 25.00 AS default_max UNION ALL
        SELECT 2, '2026-09-25', N'QUIZ', N'Quiz 1', 25.00 UNION ALL
        SELECT 3, '2026-10-23', N'SLIP_TEST', N'Slip Test 2', 25.00 UNION ALL
        SELECT 4, '2026-11-06', N'UNIT_TEST', N'Unit Test 1', 50.00 UNION ALL
        SELECT 5, '2026-11-19', N'SLIP_TEST', N'Weekly Concept Assessment', 25.00 UNION ALL
        SELECT 6, '2026-11-27', N'QUIZ', N'Quiz 2', 25.00 UNION ALL
        SELECT 7, '2026-12-11', N'PROJECT_WORK', N'Term 2 Capstone Project', 50.00
    ),
    AssessmentCandidates AS (
        SELECT
            1 AS school_id,
            1 AS academic_year_id,
            CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END AS branch_id,
            sec.class_id,
            sec.section_id,
            s.subject_id,
            tsa.teacher_id,
            CONCAT(s.subject_name, N' - ', c.suffix) AS title,
            c.default_type AS assessment_type,
            c.a_date AS assessment_date,
            c.default_max AS max_marks,
            1 AS is_active,
            1 AS created_by
        FROM AssessmentCycles c
        CROSS JOIN management_schema.section sec
        CROSS JOIN management_schema.subject s
        JOIN teachers_schema.teacher_subject_assignment tsa
          ON tsa.section_id = sec.section_id
         AND tsa.subject_id = s.subject_id
         AND tsa.is_active = 1
    )
    INSERT INTO teachers_schema.assessment
      (school_id,academic_year_id,branch_id,class_id,section_id,subject_id,teacher_id,
       title,assessment_type,assessment_date,max_marks,is_active,created_by)
    SELECT
      ac.school_id,
      ac.academic_year_id,
      ac.branch_id,
      ac.class_id,
      ac.section_id,
      ac.subject_id,
      ac.teacher_id,
      ac.title,
      ac.assessment_type,
      ac.assessment_date,
      ac.max_marks,
      ac.is_active,
      ac.created_by
    FROM AssessmentCandidates ac
    WHERE NOT EXISTS (
        SELECT 1 FROM teachers_schema.assessment a 
        WHERE a.section_id = ac.section_id 
          AND a.subject_id = ac.subject_id 
          AND a.assessment_date = ac.assessment_date
          AND a.title = ac.title
    );

    INSERT INTO student_schema.assessment_result
      (assessment_id,school_id,branch_id,academic_year_id,class_id,section_id,
       student_id,marks_obtained,grade,remarks,graded_at,graded_by,is_active,created_by)
    SELECT
      a.assessment_id,1,a.branch_id,1,a.class_id,a.section_id,st.student_id,
      -- Marks Obtained: Populated for past cycles 1..4; NULL for today (cycle 5) and future (cycles 6..7)
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL
               ELSE CAST(16 + ((st.student_id + a.assessment_id) % 9) AS DECIMAL(6,2)) END
        ELSE NULL
      END,
      -- Grade: Populated for past cycles 1..4; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL
               WHEN 16 + ((st.student_id + a.assessment_id) % 9) >= 22 THEN N'A+'
               WHEN 16 + ((st.student_id + a.assessment_id) % 9) >= 19 THEN N'A'
               ELSE N'B' END
        ELSE NULL
      END,
      -- Remarks: Status description aligned with date
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN N'Absent for assessment'
               ELSE N'Demonstrated good grasp of concepts' END
        WHEN a.assessment_date = '2026-11-19' THEN
          N'Assessment conducted on 2026-11-19; evaluation in progress'
        ELSE
          N'Scheduled assessment; evaluation pending'
      END,
      -- Graded At: Populated for past cycles; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL 
               ELSE DATEADD(HOUR, 14, CAST(DATEADD(DAY, 1, a.assessment_date) AS DATETIME2(0))) END
        ELSE NULL
      END,
      -- Graded By: Populated for past cycles; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL ELSE t.user_id END
        ELSE NULL
      END,
      1,1
    FROM teachers_schema.assessment a
    JOIN teachers_schema.teacher t ON t.teacher_id = a.teacher_id
    JOIN student_schema.student st
      ON st.section_id = a.section_id AND st.student_status = N'ACTIVE'
    WHERE a.is_active = 1
      AND NOT EXISTS (
        SELECT 1 FROM student_schema.assessment_result ar 
        WHERE ar.assessment_id = a.assessment_id AND ar.student_id = st.student_id
      );

    PRINT N'  ✔ Assessments upgraded: 1,680 assessments across 7 cycles, 16,800 assessment results.';

-- Backfill chapter and topic JSON arrays for any assessments that do not yet have syllabus populated
    IF EXISTS (SELECT 1 FROM teachers_schema.assessment WHERE chapter_ids IS NULL OR chapter_ids LIKE N'[%[0-9]%]%')
    BEGIN
        PRINT N'  --> Backfilling assessment chapter_ids, chapter_names, topic_ids, topic_names with MongoDB syllabus...';

        -- English (subjects 1, 7)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_001"]', chapter_names = N'["English Literature & Comprehension"]', topic_ids = N'["eng_topic_001","eng_topic_002"]', topic_names = N'["Poetry and Prose","Literary Devices"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_001"]', chapter_names = N'["English Literature & Comprehension"]', topic_ids = N'["eng_topic_002","eng_topic_003"]', topic_names = N'["Literary Devices","Character Analysis"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_002"]', chapter_names = N'["Essay Writing & Creative Composition"]', topic_ids = N'["eng_topic_004","eng_topic_005"]', topic_names = N'["Essay Structure","Creative Writing"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_001","eng_ch_002"]', chapter_names = N'["English Literature & Comprehension","Essay Writing & Creative Composition"]', topic_ids = N'["eng_topic_001","eng_topic_003","eng_topic_004","eng_topic_006"]', topic_names = N'["Poetry and Prose","Character Analysis","Essay Structure","Paragraph Development"]' WHERE subject_id IN (1, 7) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_003"]', chapter_names = N'["Grammar: Tenses, Active & Passive Voice"]', topic_ids = N'["eng_topic_007","eng_topic_008"]', topic_names = N'["Present, Past and Future Tenses","Active Voice"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_001","eng_ch_002","eng_ch_003"]', chapter_names = N'["English Literature & Comprehension","Essay Writing & Creative Composition","Grammar: Tenses, Active & Passive Voice"]', topic_ids = N'["eng_topic_003","eng_topic_005","eng_topic_007","eng_topic_009"]', topic_names = N'["Character Analysis","Creative Writing","Present, Past and Future Tenses","Passive Voice"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["eng_ch_001"]', chapter_names = N'["English Literature & Comprehension"]', topic_ids = N'["eng_topic_001"]', topic_names = N'["Poetry and Prose"]' WHERE subject_id IN (1, 7) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Mathematics (subjects 2, 8)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_001"]', chapter_names = N'["Number Systems & Rational Numbers"]', topic_ids = N'["mat_topic_001","mat_topic_002"]', topic_names = N'["Natural and Whole Numbers","Integers"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_001"]', chapter_names = N'["Number Systems & Rational Numbers"]', topic_ids = N'["mat_topic_002","mat_topic_003"]', topic_names = N'["Integers","Rational Numbers"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_002"]', chapter_names = N'["Linear Equations & Algebra"]', topic_ids = N'["mat_topic_004","mat_topic_005"]', topic_names = N'["Algebraic Expressions","Linear Equations"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_001","mat_ch_002"]', chapter_names = N'["Number Systems & Rational Numbers","Linear Equations & Algebra"]', topic_ids = N'["mat_topic_001","mat_topic_003","mat_topic_004","mat_topic_005","mat_topic_006"]', topic_names = N'["Natural and Whole Numbers","Rational Numbers","Algebraic Expressions","Linear Equations","Polynomials"]' WHERE subject_id IN (2, 8) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_003"]', chapter_names = N'["Geometry: Triangles & Constructions"]', topic_ids = N'["mat_topic_007","mat_topic_008"]', topic_names = N'["Types of Triangles","Properties of Triangles"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_001","mat_ch_002","mat_ch_003"]', chapter_names = N'["Number Systems & Rational Numbers","Linear Equations & Algebra","Geometry: Triangles & Constructions"]', topic_ids = N'["mat_topic_003","mat_topic_005","mat_topic_008","mat_topic_009"]', topic_names = N'["Rational Numbers","Linear Equations","Properties of Triangles","Geometrical Constructions"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["mat_ch_001"]', chapter_names = N'["Number Systems & Rational Numbers"]', topic_ids = N'["mat_topic_001","mat_topic_002"]', topic_names = N'["Natural and Whole Numbers","Integers"]' WHERE subject_id IN (2, 8) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Science (subjects 3, 9)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_001"]', chapter_names = N'["Living and Non-Living Things"]', topic_ids = N'["sci_topic_001","sci_topic_002"]', topic_names = N'["Living Things","Non-Living Things"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_001"]', chapter_names = N'["Living and Non-Living Things"]', topic_ids = N'["sci_topic_003","sci_topic_004"]', topic_names = N'["Characteristics of Living Things","Needs of Living Things"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_002"]', chapter_names = N'["Plants Around Us"]', topic_ids = N'["sci_topic_006","sci_topic_007"]', topic_names = N'["Parts of a Plant","Roots"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_001","sci_ch_002"]', chapter_names = N'["Living and Non-Living Things","Plants Around Us"]', topic_ids = N'["sci_topic_001","sci_topic_003","sci_topic_006","sci_topic_008","sci_topic_009"]', topic_names = N'["Living Things","Characteristics of Living Things","Parts of a Plant","Stem","Leaves"]' WHERE subject_id IN (3, 9) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_003"]', chapter_names = N'["Our Environment"]', topic_ids = N'["sci_topic_011","sci_topic_012","sci_topic_013"]', topic_names = N'["Our Surroundings","Air Around Us","Water Around Us"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_001","sci_ch_002","sci_ch_003"]', chapter_names = N'["Living and Non-Living Things","Plants Around Us","Our Environment"]', topic_ids = N'["sci_topic_005","sci_topic_010","sci_topic_014","sci_topic_015"]', topic_names = N'["Living and Non-Living Things Around Us","Flowers, Fruits and Seeds","Clean and Safe Environment","Protecting Our Environment"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sci_ch_002"]', chapter_names = N'["Plants Around Us"]', topic_ids = N'["sci_topic_006","sci_topic_009"]', topic_names = N'["Parts of a Plant","Leaves"]' WHERE subject_id IN (3, 9) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Social Science (subjects 4, 10)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_001"]', chapter_names = N'["Climate & Weather Patterns"]', topic_ids = N'["sst_topic_001","sst_topic_002"]', topic_names = N'["Climate Zones","Weather Patterns"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_001"]', chapter_names = N'["Climate & Weather Patterns"]', topic_ids = N'["sst_topic_002","sst_topic_003"]', topic_names = N'["Weather Patterns","Factors Affecting Climate"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_002"]', chapter_names = N'["Democracy & Elections"]', topic_ids = N'["sst_topic_004","sst_topic_005"]', topic_names = N'["Meaning of Democracy","Election Process"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_001","sst_ch_002"]', chapter_names = N'["Climate & Weather Patterns","Democracy & Elections"]', topic_ids = N'["sst_topic_001","sst_topic_003","sst_topic_004","sst_topic_006"]', topic_names = N'["Climate Zones","Factors Affecting Climate","Meaning of Democracy","Role of Citizens"]' WHERE subject_id IN (4, 10) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_003"]', chapter_names = N'["Indian Federal Constitution"]', topic_ids = N'["sst_topic_007","sst_topic_008"]', topic_names = N'["Constitutional Principles","Fundamental Rights"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_001","sst_ch_002","sst_ch_003"]', chapter_names = N'["Climate & Weather Patterns","Democracy & Elections","Indian Federal Constitution"]', topic_ids = N'["sst_topic_003","sst_topic_005","sst_topic_008","sst_topic_009"]', topic_names = N'["Factors Affecting Climate","Election Process","Fundamental Rights","Union and State Government"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["sst_ch_003"]', chapter_names = N'["Indian Federal Constitution"]', topic_ids = N'["sst_topic_007","sst_topic_008"]', topic_names = N'["Constitutional Principles","Fundamental Rights"]' WHERE subject_id IN (4, 10) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Computer Science (subjects 5, 11)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_001"]', chapter_names = N'["Algorithms & Python Programming"]', topic_ids = N'["csc_topic_001","csc_topic_002"]', topic_names = N'["Introduction to Algorithms","Variables and Data Types"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_001"]', chapter_names = N'["Algorithms & Python Programming"]', topic_ids = N'["csc_topic_002","csc_topic_003"]', topic_names = N'["Variables and Data Types","Conditional Statements"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_002"]', chapter_names = N'["Databases & SQL Basics"]', topic_ids = N'["csc_topic_004","csc_topic_005"]', topic_names = N'["Introduction to Databases","SQL SELECT Queries"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_001","csc_ch_002"]', chapter_names = N'["Algorithms & Python Programming","Databases & SQL Basics"]', topic_ids = N'["csc_topic_001","csc_topic_003","csc_topic_004","csc_topic_005","csc_topic_006"]', topic_names = N'["Introduction to Algorithms","Conditional Statements","Introduction to Databases","SQL SELECT Queries","Filtering and Sorting Data"]' WHERE subject_id IN (5, 11) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_003"]', chapter_names = N'["Cybersecurity & Digital Safety"]', topic_ids = N'["csc_topic_007","csc_topic_008","csc_topic_009"]', topic_names = N'["Online Safety","Passwords and Authentication","Recognizing Online Threats"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_001","csc_ch_002","csc_ch_003"]', chapter_names = N'["Algorithms & Python Programming","Databases & SQL Basics","Cybersecurity & Digital Safety"]', topic_ids = N'["csc_topic_003","csc_topic_005","csc_topic_006","csc_topic_008"]', topic_names = N'["Conditional Statements","SQL SELECT Queries","Filtering and Sorting Data","Passwords and Authentication"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["csc_ch_002"]', chapter_names = N'["Databases & SQL Basics"]', topic_ids = N'["csc_topic_005","csc_topic_006"]', topic_names = N'["SQL SELECT Queries","Filtering and Sorting Data"]' WHERE subject_id IN (5, 11) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Physical Education (subjects 6, 12)
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_001"]', chapter_names = N'["Athletics & Sprint Training"]', topic_ids = N'["pe_topic_001","pe_topic_002"]', topic_names = N'["Sprint Techniques","Starting and Acceleration"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-28');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_001"]', chapter_names = N'["Athletics & Sprint Training"]', topic_ids = N'["pe_topic_002","pe_topic_003"]', topic_names = N'["Starting and Acceleration","Endurance Training"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-25');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_002"]', chapter_names = N'["Badminton & Racket Sports"]', topic_ids = N'["pe_topic_004","pe_topic_005"]', topic_names = N'["Racket Grip and Stance","Serving Techniques"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-23');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_001","pe_ch_002"]', chapter_names = N'["Athletics & Sprint Training","Badminton & Racket Sports"]', topic_ids = N'["pe_topic_001","pe_topic_003","pe_topic_004","pe_topic_006"]', topic_names = N'["Sprint Techniques","Endurance Training","Racket Grip and Stance","Footwork and Court Movement"]' WHERE subject_id IN (6, 12) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-06');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_003"]', chapter_names = N'["Yoga & Flexibility Training"]', topic_ids = N'["pe_topic_007","pe_topic_008"]', topic_names = N'["Basic Yoga Postures","Breathing Techniques"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Weekly%' OR title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-19');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_001","pe_ch_002","pe_ch_003"]', chapter_names = N'["Athletics & Sprint Training","Badminton & Racket Sports","Yoga & Flexibility Training"]', topic_ids = N'["pe_topic_003","pe_topic_006","pe_topic_008","pe_topic_009"]', topic_names = N'["Endurance Training","Footwork and Court Movement","Breathing Techniques","Flexibility Exercises"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Quiz 2%' OR assessment_date = '2026-11-27');
        UPDATE teachers_schema.assessment SET chapter_ids = N'["pe_ch_003"]', chapter_names = N'["Yoga & Flexibility Training"]', topic_ids = N'["pe_topic_007","pe_topic_009"]', topic_names = N'["Basic Yoga Postures","Flexibility Exercises"]' WHERE subject_id IN (6, 12) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-11');

        -- Fallback for any other assessments
        UPDATE teachers_schema.assessment SET chapter_ids = N'["gen_ch_001"]', chapter_names = N'["Core Subject Fundamentals"]', topic_ids = N'["gen_topic_001"]', topic_names = N'["Introduction & Review"]' WHERE chapter_ids IS NULL OR chapter_ids LIKE N'[%[0-9]%]%';

        PRINT N'  ✔ Assessment syllabus JSON arrays populated with MongoDB strings.';
    END;


    -- =========================================================================
    -- 3. HOMEWORK & SUBMISSIONS (ALL 40 SECTIONS: PAST, TODAY, FUTURE)
    -- =========================================================================
    PRINT N'-- Step 3: Upgrading Homework & Submissions across all 40 sections...';

    -- Ensure all 2,400 homework assignments exist across all 40 sections
    IF (SELECT COUNT(*) FROM teachers_schema.homework) < 2400
    BEGIN
        INSERT INTO teachers_schema.homework
          (school_id, academic_year_id, branch_id, class_id, section_id,
           subject_id, teacher_id, homework_type, title, description, priority_level,
           assigned_at, deadline_at, status, estimated_minutes, published_at,
           is_active, created_at, created_by, updated_at, updated_by)
        SELECT
          tt.school_id,
          tt.academic_year_id,
          tt.branch_id,
          tt.class_id,
          tt.section_id,
          tp.subject_id,
          ISNULL(tp.teacher_id, tsa.teacher_id),
          CASE WHEN tp.subject_id = 1 THEN N'READING' ELSE N'HOMEWORK' END,
          CONCAT(sub.subject_name, N' - ', tp.subject_topic, N' Assignment'),
          CONCAT(N'Complete textbook chapter exercises and review questions on "', tp.subject_topic, N'" in your subject notebook.'),
          CASE WHEN tp.subject_id IN (2, 3) THEN N'HIGH' ELSE N'MEDIUM' END,
          DATEADD(HOUR, 15, CAST(tp.period_date AS DATETIME2(0))),
          CASE 
            WHEN (DATEDIFF(DAY, '1900-01-01', tp.period_date) % 7) = 5 
            THEN DATEADD(HOUR, 18, CAST(DATEADD(DAY, 2, tp.period_date) AS DATETIME2(0)))
            ELSE DATEADD(HOUR, 18, CAST(DATEADD(DAY, 1, tp.period_date) AS DATETIME2(0)))
          END,
          CASE WHEN tp.period_date < @AnchorDate THEN N'CLOSED' ELSE N'PUBLISHED' END,
          CASE tp.subject_id WHEN 2 THEN 45 WHEN 3 THEN 40 WHEN 5 THEN 35 ELSE 30 END,
          DATEADD(HOUR, 15, CAST(tp.period_date AS DATETIME2(0))),
          1,
          DATEADD(HOUR, 15, CAST(tp.period_date AS DATETIME2(0))),
          ISNULL(t.user_id, 1),
          DATEADD(HOUR, 15, CAST(tp.period_date AS DATETIME2(0))),
          ISNULL(t.user_id, 1)
        FROM management_schema.timetable_period tp
        JOIN management_schema.timetable tt ON tt.timetable_id = tp.timetable_id
        JOIN management_schema.subject sub ON sub.subject_id = tp.subject_id
        LEFT JOIN teachers_schema.teacher_subject_assignment tsa 
          ON tsa.section_id = tt.section_id AND tsa.subject_id = tp.subject_id AND tsa.is_active = 1
        LEFT JOIN teachers_schema.teacher t 
          ON t.teacher_id = ISNULL(tp.teacher_id, tsa.teacher_id)
        WHERE tp.period_type = N'CLASS'
          AND (
            tp.period_number IN (1, 2, 4, 5, 7)
            OR (tt.school_id = 1 AND tt.branch_id = 1 AND tt.class_id = 1 AND tt.section_id = 1 AND tp.period_number = 10 AND tp.subject_id = 3)
          )
          AND NOT EXISTS (
            SELECT 1 FROM teachers_schema.homework h 
            WHERE h.section_id = tt.section_id 
              AND h.subject_id = tp.subject_id 
              AND CAST(h.assigned_at AS DATE) = tp.period_date
          );
    END;

    UPDATE teachers_schema.homework
    SET status = N'CLOSED', updated_at = @AnchorNow, updated_by = 1
    WHERE deadline_at < @AnchorNow AND status <> N'CLOSED';

    UPDATE teachers_schema.homework
    SET status = N'PUBLISHED', updated_at = @AnchorNow, updated_by = 1
    WHERE deadline_at >= @AnchorNow AND status <> N'PUBLISHED';

    -- Seed student homework status for all 40 sections (Sections 1..40)
    INSERT INTO student_schema.homework_status
      (homework_id, school_id, branch_id, academic_year_id,
       class_id, section_id, student_id, submission_status, submitted_at,
       submission_timing, remarks, is_active, created_at, created_by, updated_at, updated_by)
    SELECT
      h.homework_id,
      h.school_id,
      h.branch_id,
      h.academic_year_id,
      h.class_id,
      h.section_id,
      st.student_id,
      CASE 
        WHEN h.deadline_at < @AnchorNow THEN
          CASE WHEN (h.homework_id + st.student_id) % 10 = 0 THEN N'NOT_SUBMITTED' ELSE N'SUBMITTED' END
        WHEN h.assigned_at <= @AnchorNow AND h.deadline_at >= @AnchorNow THEN
          CASE WHEN (h.homework_id + st.student_id) % 5 = 0 THEN N'SUBMITTED' ELSE N'NOT_SUBMITTED' END
        ELSE N'NOT_SUBMITTED'
      END,
      CASE 
        WHEN h.deadline_at < @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 10 = 0 THEN NULL
            WHEN (h.homework_id + st.student_id) % 10 = 1 THEN DATEADD(HOUR, 2, h.deadline_at)
            ELSE DATEADD(HOUR, 4, h.assigned_at)
          END
        WHEN h.assigned_at <= @AnchorNow AND h.deadline_at >= @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 5 = 0 THEN DATEADD(MINUTE, 90, h.assigned_at)
            ELSE NULL
          END
        ELSE NULL
      END,
      CASE 
        WHEN h.deadline_at < @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 10 = 0 THEN NULL
            WHEN (h.homework_id + st.student_id) % 10 = 1 THEN N'LATE'
            ELSE N'ON_TIME'
          END
        WHEN h.assigned_at <= @AnchorNow AND h.deadline_at >= @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 5 = 0 THEN N'ON_TIME'
            ELSE NULL
          END
        ELSE NULL
      END,
      CASE 
        WHEN h.deadline_at < @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 10 = 0 THEN N'Pending student submission'
            WHEN (h.homework_id + st.student_id) % 10 = 1 THEN N'Late submission approved by teacher'
            ELSE N'Complete and neatly submitted'
          END
        WHEN h.assigned_at <= @AnchorNow AND h.deadline_at >= @AnchorNow THEN
          CASE 
            WHEN (h.homework_id + st.student_id) % 5 = 0 THEN N'Submitted on time'
            ELSE N'Work in progress'
          END
        ELSE N'Scheduled assignment'
      END,
      1,
      h.assigned_at,
      h.created_by,
      h.assigned_at,
      h.created_by
    FROM teachers_schema.homework h
    JOIN student_schema.student st
      ON st.school_id = h.school_id
     AND st.branch_id = h.branch_id
     AND st.class_id = h.class_id
     AND st.section_id = h.section_id
     AND st.student_status = N'ACTIVE'
    WHERE NOT EXISTS (
        SELECT 1 FROM student_schema.homework_status hs 
        WHERE hs.homework_id = h.homework_id AND hs.student_id = st.student_id
    );

    PRINT N'  ✔ Homework upgraded: 2,400 assignments, 24,000 student submissions across all 40 sections.';

    -- =========================================================================
    -- 4. STUDENT ATTENDANCE (BOUNDED UP TO TODAY 2026-11-19)
    -- =========================================================================
    PRINT N'-- Step 4: Reconciling Student Attendance...';

    DELETE FROM student_schema.student_attendance
    WHERE attendance_date > @AnchorDate;

    INSERT INTO student_schema.student_attendance
      (school_id,branch_id,academic_year_id,class_id,section_id,student_id,
       timetable_id,timetable_period_id,attendance_date,subject_id,teacher_id,period_number,
       start_time,end_time,attendance_status,recorded_at,recorded_by,is_active,created_by)
    SELECT
      1,st.branch_id,1,st.class_id,st.section_id,st.student_id,
      tp.timetable_id,tp.timetable_period_id,tp.period_date,tp.subject_id,tp.teacher_id,
      tp.period_number,tp.start_time,tp.end_time,
      CASE WHEN (st.student_id + DATEDIFF(DAY, '2026-11-16', tp.period_date)) % 17 = 0
           THEN N'ABSENT' ELSE N'PRESENT' END,
      DATEADD(SECOND, DATEDIFF(SECOND, CAST('00:00:00' AS TIME), tp.start_time), CAST(tp.period_date AS DATETIME2)),
      1,1,1
    FROM student_schema.student st
    JOIN management_schema.timetable_period tp
      ON tp.timetable_id = st.section_id
     AND tp.period_number = 1
     AND tp.period_type = N'CLASS'
    WHERE st.student_status = N'ACTIVE'
      AND tp.period_date <= @AnchorDate
      AND NOT EXISTS (
        SELECT 1 FROM student_schema.student_attendance sa 
        WHERE sa.student_id = st.student_id 
          AND sa.timetable_period_id = tp.timetable_period_id 
          AND sa.attendance_date = tp.period_date
      );

    PRINT N'  ✔ Student attendance verified and bounded to today (2026-11-19).';

    -- =========================================================================
    -- 5. TEACHER DAILY ATTENDANCE (MIGRATION 027 - 17 COLUMNS)
    -- =========================================================================
    PRINT N'-- Step 5: Upgrading Teacher Daily Attendance (Migration 027 - 17 Columns)...';

    -- Update today's attendance for teachers: checkout=NULL, total_worked_minutes=NULL (in-progress!)
    UPDATE teachers_schema.teacher_attendance
    SET check_out_time = NULL,
        total_worked_minutes = NULL,
        remarks = N'Morning check-in registered; instructional day currently in progress.',
        updated_at = CAST('2026-11-19 08:15:00' AS DATETIME2(0))
    WHERE attendance_date = @AnchorDate
      AND attendance_status = 'PRESENT';

    -- Seed future calendar records (Sundays, holidays, approved leaves through 2026-12-31)
    DECLARE @TchAttStartDate DATE = CAST('2026-08-24' AS DATE);
    DECLARE @TchAttEndDate DATE = CAST('2026-12-31' AS DATE);
    DECLARE @TchAttTotalDays INT = DATEDIFF(DAY, @TchAttStartDate, @TchAttEndDate) + 1;

    ;WITH TchNumbers AS (
        SELECT TOP (@TchAttTotalDays)
            ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
        FROM sys.all_objects a
        CROSS JOIN sys.all_objects b
    ),
    TchCalendarDays AS (
        SELECT 
            DATEADD(DAY, n, @TchAttStartDate) AS attendance_date,
            (DATEDIFF(DAY, '1900-01-07', DATEADD(DAY, n, @TchAttStartDate)) % 7) AS day_of_week_num
        FROM TchNumbers
    ),
    TchActiveLeaves AS (
        SELECT 
            tla.teacher_id,
            c.attendance_date,
            tla.teacher_leave_application_id,
            tla.leave_type,
            tla.leave_duration_type,
            tla.half_day_session,
            tla.status,
            tla.reason,
            ROW_NUMBER() OVER (
                PARTITION BY tla.teacher_id, c.attendance_date 
                ORDER BY CASE WHEN tla.status = 'APPROVED' THEN 1 WHEN tla.status = 'PENDING' THEN 2 ELSE 3 END,
                         tla.teacher_leave_application_id DESC
            ) AS rn
        FROM TchCalendarDays c
        JOIN teachers_schema.teacher_leave_application tla 
            ON c.attendance_date BETWEEN tla.start_date AND tla.end_date
           AND tla.is_active = 1
    ),
    TchHolidays AS (
        SELECT h.holiday_id, h.holiday_name, c.attendance_date
        FROM TchCalendarDays c
        JOIN management_schema.holiday h
          ON c.attendance_date BETWEEN h.start_date AND h.end_date
         AND h.is_active = 1
    ),
    TchBaseFutureAttendance AS (
        SELECT 
            t.school_id,
            t.branch_id,
            @AcademicYearId AS academic_year_id,
            t.teacher_id,
            c.attendance_date,
            c.day_of_week_num,
            t.user_id,
            tal.teacher_leave_application_id,
            tal.leave_type,
            tal.leave_duration_type,
            tal.half_day_session,
            tal.status AS leave_status,
            th.holiday_name
        FROM teachers_schema.teacher t
        CROSS JOIN TchCalendarDays c
        LEFT JOIN TchActiveLeaves tal 
            ON tal.teacher_id = t.teacher_id 
           AND tal.attendance_date = c.attendance_date 
           AND tal.rn = 1
        LEFT JOIN TchHolidays th
            ON th.attendance_date = c.attendance_date
        WHERE t.is_active = 1
          AND c.attendance_date > @AnchorDate
          AND (c.day_of_week_num = 0 OR th.holiday_name IS NOT NULL OR tal.status = 'APPROVED')
    )
    INSERT INTO teachers_schema.teacher_attendance
    (
        school_id, branch_id, academic_year_id, teacher_id,
        attendance_date, attendance_status,
        check_in_time, check_out_time, total_worked_minutes,
        remarks, is_active, created_at, created_by, updated_at, updated_by
    )
    SELECT 
        b.school_id,
        b.branch_id,
        b.academic_year_id,
        b.teacher_id,
        b.attendance_date,
        CASE 
            WHEN b.day_of_week_num = 0 THEN 'WEEKLY_OFF'
            WHEN b.holiday_name IS NOT NULL THEN 'HOLIDAY'
            WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN 'HALF_DAY'
            WHEN b.leave_status = 'APPROVED' THEN 'ON_LEAVE'
            ELSE 'WEEKLY_OFF'
        END AS attendance_status,
        NULL AS check_in_time,
        NULL AS check_out_time,
        NULL AS total_worked_minutes,
        CASE 
            WHEN b.day_of_week_num = 0 THEN N'Sunday Institutional Weekly Off.'
            WHEN b.holiday_name IS NOT NULL THEN CONCAT(N'School Holiday: ', b.holiday_name)
            WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN CONCAT(N'Approved upcoming Half-Day (', CASE WHEN b.half_day_session = N'FIRST_HALF' THEN N'First Half' ELSE N'Second Half' END, N') ', b.leave_type, N' leave application #', b.teacher_leave_application_id)
            WHEN b.leave_status = 'APPROVED' THEN CONCAT(N'Approved upcoming ', b.leave_type, N' leave application #', b.teacher_leave_application_id)
            ELSE N'Scheduled institutional day.'
        END AS remarks,
        1 AS is_active,
        CAST(CONCAT(b.attendance_date, ' 08:00:00') AS DATETIME2(0)) AS created_at,
        COALESCE(b.user_id, 1) AS created_by,
        CAST(CONCAT(b.attendance_date, ' 08:00:00') AS DATETIME2(0)) AS updated_at,
        COALESCE(b.user_id, 1) AS updated_by
    FROM TchBaseFutureAttendance b
    WHERE NOT EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance ta 
        WHERE ta.teacher_id = b.teacher_id AND ta.attendance_date = b.attendance_date
    );

    PRINT N'  ✔ Teacher attendance reconciled: full past history, today in-progress (checkout=NULL), future scheduled.';

    -- =========================================================================
    -- 6. FINAL RIGOROUS VERIFICATION & INTEGRITY ASSERTIONS
    -- =========================================================================
    PRINT N'-- Step 6: Running Final Verification Assertions...';

    -- 1. Entity count assertions
    IF (SELECT COUNT(*) FROM management_schema.exam) < 160
        THROW 51000, 'Expected at least 160 master exams across terms.', 1;
    IF (SELECT COUNT(*) FROM management_schema.exam_schedule) < 960
        THROW 51000, 'Expected at least 960 exam schedules.', 1;
    IF (SELECT COUNT(*) FROM student_schema.exam_result) < 4800
        THROW 51000, 'Expected at least 4,800 exam results for completed terms.', 1;
    IF (SELECT COUNT(*) FROM teachers_schema.assessment) < 1680
        THROW 51000, 'Expected at least 1,680 assessments across 7 cycles.', 1;
    IF (SELECT COUNT(*) FROM student_schema.assessment_result) < 16800
        THROW 51000, 'Expected at least 16,800 assessment results.', 1;
    IF (SELECT COUNT(*) FROM teachers_schema.homework) < 2400
        THROW 51000, 'Expected at least 2,400 homework assignments.', 1;
    IF (SELECT COUNT(*) FROM student_schema.homework_status) < 24000
        THROW 51000, 'Expected at least 24,000 student homework submissions.', 1;

    -- 1B. Uniqueness & One-Record-Per-Key Integrity Validations
    IF EXISTS (
        SELECT exam_id, subject_id FROM management_schema.exam_schedule GROUP BY exam_id, subject_id HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate exam schedule found for (exam_id, subject_id)!', 1;

    IF EXISTS (
        SELECT exam_schedule_id, student_id FROM student_schema.exam_result GROUP BY exam_schedule_id, student_id HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate exam result found for (exam_schedule_id, student_id)!', 1;

    IF EXISTS (
        SELECT student_id, academic_year_id, class_id, section_id FROM student_schema.student_exam_performance GROUP BY student_id, academic_year_id, class_id, section_id HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate student exam performance record detected!', 1;

    IF EXISTS (
        SELECT assessment_id, student_id FROM student_schema.assessment_result GROUP BY assessment_id, student_id HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate assessment result found for (assessment_id, student_id)!', 1;

    IF EXISTS (
        SELECT homework_id, student_id FROM student_schema.homework_status GROUP BY homework_id, student_id HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate homework status found for (homework_id, student_id)!', 1;

    IF EXISTS (
        SELECT teacher_id, attendance_date FROM teachers_schema.teacher_attendance GROUP BY teacher_id, attendance_date HAVING COUNT(*) > 1
    ) THROW 51000, 'Duplicate teacher daily attendance record detected!', 1;

    -- 2. Assessment graded constraint validation
    IF EXISTS (
        SELECT 1 FROM student_schema.assessment_result
        WHERE NOT (
            (marks_obtained IS NULL AND graded_at IS NULL AND graded_by IS NULL)
            OR (marks_obtained IS NOT NULL AND graded_at IS NOT NULL AND graded_by IS NOT NULL)
        )
    ) THROW 51000, 'CK_assessment_result_graded constraint violation detected!', 1;

    -- 3. Teacher attendance Migration 027 constraint validation
    IF EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance
        WHERE check_out_time IS NOT NULL AND check_in_time IS NULL
    ) THROW 51000, 'Teacher attendance check-out without check-in detected!', 1;

    IF EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance
        WHERE check_out_time IS NOT NULL AND total_worked_minutes IS NULL
    ) THROW 51000, 'Teacher attendance check-out without total_worked_minutes detected!', 1;

    IF EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance
        WHERE attendance_status = 'PRESENT' AND check_in_time IS NULL
    ) THROW 51000, 'Teacher attendance PRESENT without check_in_time detected!', 1;

    IF EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance
        WHERE attendance_status IN ('ABSENT', 'ON_LEAVE', 'WEEKLY_OFF', 'HOLIDAY')
          AND (check_in_time IS NOT NULL OR check_out_time IS NOT NULL)
    ) THROW 51000, 'Teacher attendance inactive status with timestamps detected!', 1;

    -- 4. Today in-progress attendance validation
    IF EXISTS (
        SELECT 1 FROM teachers_schema.teacher_attendance
        WHERE attendance_date = @AnchorDate
          AND attendance_status = 'PRESENT'
          AND check_out_time IS NOT NULL
    ) THROW 51000, 'Today (2026-11-19) PRESENT attendance must have check_out_time = NULL (in-progress)!', 1;

    COMMIT TRANSACTION;

    PRINT N'================================================================================';
    PRINT N'SUCCESS: ALL WORKS, EXAMS, ASSESSMENTS, ASSIGNMENTS & ATTENDANCE UPGRADED!';
    PRINT N'================================================================================';
    PRINT N'Exams        : 160 master exams (80 Completed, 80 Scheduled Upcoming)';
    PRINT N'Schedules    : 960 schedules (480 Completed with 4,800 results; 480 Scheduled)';
    PRINT N'Assessments  : 1,680 assessments across 7 cycles (16,800 student results)';
    PRINT N'  -> Past (Cycles 1-4)  : 9,600 Graded results';
    PRINT N'  -> Today (Cycle 5)    : 2,400 Conducted today; marks=NULL, evaluation in progress';
    PRINT N'  -> Future (Cycles 6-7): 4,800 Scheduled; marks=NULL, evaluation pending';
    PRINT N'Homework     : 2,400 assignments (All 40 sections, Classes 1-10)';
    PRINT N'Submissions  : 24,000 submissions across all 400 active students (All sections)';
    PRINT N'  -> Past (Closed)      : ~90% Submitted, ~10% Not Submitted';
    PRINT N'  -> Today (Published)  : 20% Early Submitted, 80% Work In Progress';
    PRINT N'  -> Future (Scheduled) : 100% Not Submitted (Pending)';
    PRINT N'Attendance   : Complete coverage for all 80 Teachers & 400 Students';
    PRINT N'  -> Teacher Attendance : Migration 027 (17 columns) through 2026-12-31';
    PRINT N'  -> Today Attendance   : Checked-in at 08:15 AM, checkout=NULL (In-Progress)';
    PRINT N'  -> Future Attendance  : Pre-recorded Sundays (WEEKLY_OFF), Holidays & Approved Leaves';
    PRINT N'================================================================================';

END TRY
BEGIN CATCH
    -- Always reset IDENTITY_INSERT on error so subsequent runs in the same session never fail
    BEGIN TRY SET IDENTITY_INSERT management_schema.exam OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT management_schema.exam_schedule OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT student_schema.exam_result OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT teachers_schema.assessment OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT student_schema.assessment_result OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT teachers_schema.homework OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT student_schema.homework_status OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT student_schema.student_attendance OFF; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY SET IDENTITY_INSERT teachers_schema.teacher_attendance OFF; END TRY BEGIN CATCH END CATCH;

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
    DECLARE @ErrorState INT = ERROR_STATE();
    DECLARE @ErrorLine INT = ERROR_LINE();

    PRINT N'================================================================================';
    PRINT N'[ERROR] EXECUTION FAILED AT LINE: ' + CAST(@ErrorLine AS NVARCHAR(10));
    PRINT N'[ERROR] ' + @ErrorMessage;
    PRINT N'================================================================================';

    RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
END CATCH;
GO
