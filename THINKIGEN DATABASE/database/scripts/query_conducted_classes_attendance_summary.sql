-- =============================================================================
-- SCRIPT: query_conducted_classes_attendance_summary.sql
-- PURPOSE: Comprehensive Conducted Classes & Attendance Analytics
-- SCOPE:   Class = 1, Section = 1 up to yesterday (2026-11-24)
-- DATABASE: Thinkigen (SQL Server 2019+ / SSMS)
-- =============================================================================

USE Thinkigen;
GO

DECLARE @ClassId    BIGINT = 1; 
DECLARE @SectionId  BIGINT = 1;
DECLARE @CutoffDate DATE   = '2026-11-24';
DECLARE @StudentId  BIGINT = 1;

-- =============================================================================
-- 1. SECTION 1 EXECUTIVE ATTENDANCE SUMMARY (Class = 1, Section = 1)
--    Gives the total unique class periods conducted, total student attendance
--    instances, total present, total absent, and section attendance percentage.
-- =============================================================================
SELECT
    c.class_name,
    sec.section_name,
    COUNT(DISTINCT sa.timetable_period_id) AS unique_class_periods_conducted,
    COUNT(*) AS total_student_attendance_records,
    SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1 ELSE 0 END) AS total_present_classes,
    SUM(CASE WHEN sa.attendance_status = N'ABSENT'  THEN 1 ELSE 0 END) AS total_absent_classes,
    CAST(ROUND(SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1.0 ELSE 0.0 END) * 100.0 
         / NULLIF(COUNT(*), 0), 2) AS DECIMAL(5,2)) AS overall_section_attendance_pct
FROM student_schema.student_attendance sa
INNER JOIN management_schema.school_class c 
    ON c.class_id = sa.class_id
INNER JOIN management_schema.section sec 
    ON sec.section_id = sa.section_id
WHERE sa.class_id = @ClassId
  AND sa.section_id = @SectionId
  AND sa.attendance_date <= @CutoffDate
  AND sa.is_active = 1
GROUP BY c.class_name, sec.section_name;


-- =============================================================================
-- 2. STUDENT-BY-STUDENT ATTENDANCE BREAKDOWN IN SECTION 1
--    Shows every enrolled student in Class 1 - Section A with their individual
--    classes conducted, attended (present), missed (absent), and attendance %.
-- =============================================================================
SELECT 
    st.student_id,
    st.admission_number,
    st.roll_number,
    CONCAT(st.first_name, N' ', st.last_name) AS student_name,
    COUNT(*) AS classes_conducted,
    SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1 ELSE 0 END) AS present_classes,
    SUM(CASE WHEN sa.attendance_status = N'ABSENT'  THEN 1 ELSE 0 END) AS absent_classes,
    CAST(ROUND(SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1.0 ELSE 0.0 END) * 100.0 
         / NULLIF(COUNT(*), 0), 2) AS DECIMAL(5,2)) AS student_attendance_pct
FROM student_schema.student_attendance sa
INNER JOIN student_schema.student st 
    ON st.student_id = sa.student_id
WHERE sa.class_id = @ClassId
  AND sa.section_id = @SectionId
  AND sa.attendance_date <= @CutoffDate
  AND sa.is_active = 1
GROUP BY 
    st.student_id, st.admission_number, st.roll_number, st.first_name, st.last_name
ORDER BY 
    TRY_CAST(SUBSTRING(st.roll_number, 3, 10) AS INT), st.student_id;


-- =============================================================================
-- 3. SUBJECT-WISE BREAKDOWN IN SECTION 1 (All Subjects Taught in Section 1)
--    Shows periods conducted, total student attendances, present, and absent per subject.
-- =============================================================================
SELECT 
    COALESCE(s.subject_code, N'ALL') AS subject_code,
    COALESCE(s.subject_name, N'All Subjects (Section Grand Total)') AS subject_name,
    COUNT(DISTINCT sa.timetable_period_id) AS unique_periods_conducted,
    COUNT(*) AS total_student_attendances,
    SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1 ELSE 0 END) AS present_classes,
    SUM(CASE WHEN sa.attendance_status = N'ABSENT'  THEN 1 ELSE 0 END) AS absent_classes,
    CAST(ROUND(SUM(CASE WHEN sa.attendance_status = N'PRESENT' THEN 1.0 ELSE 0.0 END) * 100.0 
         / NULLIF(COUNT(*), 0), 2) AS DECIMAL(5,2)) AS subject_attendance_pct
FROM student_schema.student_attendance sa
INNER JOIN management_schema.subject s 
    ON s.subject_id = sa.subject_id
WHERE sa.class_id = @ClassId
  AND sa.section_id = @SectionId
  AND sa.attendance_date <= @CutoffDate
  AND sa.is_active = 1
GROUP BY GROUPING SETS (
    (s.subject_code, s.subject_name),
    () -- Grand Total
)
ORDER BY GROUPING(s.subject_code) ASC, s.subject_name ASC;


-- =============================================================================
-- 4. TIMETABLE SCHEDULE VERIFICATION (Direct from Timetable Schema)
--    Confirms the physical number of instructional CLASS periods scheduled
--    in the section's master timetable up to yesterday.
-- =============================================================================
SELECT 
    tt.timetable_id,
    c.class_name,
    sec.section_name,
    COUNT(*) AS scheduled_class_periods,
    MIN(tp.period_date) AS earliest_conducted_date,
    MAX(tp.period_date) AS latest_conducted_date
FROM management_schema.timetable_period tp
INNER JOIN management_schema.timetable tt 
    ON tt.timetable_id = tp.timetable_id
INNER JOIN management_schema.school_class c 
    ON c.class_id = tt.class_id
INNER JOIN management_schema.section sec 
    ON sec.section_id = tt.section_id
WHERE tt.class_id = @ClassId
  AND tt.section_id = @SectionId
  AND tp.period_type = N'CLASS'
  AND tp.period_date <= @CutoffDate
  AND tp.is_active = 1
GROUP BY tt.timetable_id, c.class_name, sec.section_name;
GO
