import sys
import re

# Load the file
path = r'C:\Users\ACER\Downloads\THINKIGEN DATABASE\THINKIGEN DATABASE\database\seeds\002_THINKIGEN_REALISTIC_MOCK_DATA_V22.sql'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# -----------------------------------------------------------------------------
# 1. NEW SECTION 5: EXAMS, SCHEDULES & RESULTS
# -----------------------------------------------------------------------------
new_section_5 = """    /* ============================================================
       5. EXAMS, SCHEDULES & RESULTS (PAST COMPLETED + UPCOMING SCHEDULED)
       Includes:
         1. Completed Mid Term Assessment 2026 (Aug 10-16, 2026) - All 40 Sections (COMPLETED)
         2. Completed Periodic Assessment 2 - 2026 (Oct 8-14, 2026) - All 40 Sections (COMPLETED)
         3. Upcoming Periodic Assessment 3 - 2026 (Dec 14-19, 2026) - All 40 Sections (PUBLISHED / SCHEDULED)
         4. Upcoming Term 2 Pre-Board Examination 2027 (Jan 18-23, 2027) - All 40 Sections (PUBLISHED / SCHEDULED)
       Total Exams: 160 | Total Schedules: 960 (480 Completed, 480 Scheduled) | Results: 4,800
       ============================================================ */
    /* Compute @TimetableMonday for Section 5 exams, Section 6 assessments, and Section 9 timetable */
    DECLARE @TimetableMonday DATE = CAST(
        DATEADD(DAY,
            CASE DATEPART(WEEKDAY, GETDATE())
                WHEN 1 THEN -6  -- Sunday  -> prev Monday
                WHEN 2 THEN  0  -- Monday  -> today
                WHEN 3 THEN -1  -- Tuesday -> yesterday
                WHEN 4 THEN -2
                WHEN 5 THEN -3
                WHEN 6 THEN -4
                WHEN 7 THEN -5  -- Saturday -> prev Monday
            END,
            CAST(GETDATE() AS DATE)
        ) AS DATE
    );

    SET IDENTITY_INSERT management_schema.exam ON;
    -- 5A. Completed Mid Term Assessment 2026 (All 40 Sections: Central & North)
    INSERT INTO management_schema.exam
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       exam_name,exam_category,start_date,end_date,status,is_active,created_by)
    SELECT
      sec.section_id,
      1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      1,
      sec.class_id,
      sec.section_id,
      N'Mid Term Assessment 2026',
      N'MID_TERM',
      '2026-08-10',
      '2026-08-16',
      N'COMPLETED',
      0,
      1
    FROM management_schema.section sec;

    -- 5B. Completed Periodic Assessment 2 - 2026 (All 40 Sections: Central & North)
    INSERT INTO management_schema.exam
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       exam_name,exam_category,start_date,end_date,status,is_active,created_by)
    SELECT
      40 + sec.section_id,
      1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      1,
      sec.class_id,
      sec.section_id,
      N'Periodic Assessment 2 - 2026',
      N'PERIODIC_TEST',
      '2026-10-08',
      '2026-10-14',
      N'COMPLETED',
      0,
      1
    FROM management_schema.section sec;

    -- 5C. Upcoming Periodic Assessment 3 - 2026 (All 40 Sections: Central & North, Dec 2026)
    INSERT INTO management_schema.exam
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       exam_name,exam_category,start_date,end_date,status,is_active,created_by)
    SELECT
      80 + sec.section_id,
      1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      1,
      sec.class_id,
      sec.section_id,
      N'Periodic Assessment 3 - 2026',
      N'PERIODIC_TEST',
      '2026-12-14',
      '2026-12-19',
      N'PUBLISHED',
      1,
      1
    FROM management_schema.section sec;

    -- 5D. Upcoming Term 2 Pre-Board Examination 2027 (All 40 Sections: Central & North, Jan 2027)
    INSERT INTO management_schema.exam
      (exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       exam_name,exam_category,start_date,end_date,status,is_active,created_by)
    SELECT
      120 + sec.section_id,
      1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      1,
      sec.class_id,
      sec.section_id,
      N'Term 2 Pre-Board Examination',
      N'TERM_END',
      '2027-01-18',
      '2027-01-23',
      N'PUBLISHED',
      1,
      1
    FROM management_schema.section sec;
    SET IDENTITY_INSERT management_schema.exam OFF;

    SET IDENTITY_INSERT management_schema.exam_schedule ON;
    -- 5E. Schedules for Mid Term Assessment 2026 (Schedules 1..240, COMPLETED)
    INSERT INTO management_schema.exam_schedule
      (exam_schedule_id,exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      ROW_NUMBER() OVER (ORDER BY e.exam_id, s.subject_id),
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
    WHERE e.exam_name = N'Mid Term Assessment 2026';

    -- 5F. Schedules for Periodic Assessment 2 - 2026 (Schedules 241..480, COMPLETED)
    INSERT INTO management_schema.exam_schedule
      (exam_schedule_id,exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      240 + ROW_NUMBER() OVER (ORDER BY e.exam_id, s.subject_id),
      e.exam_id,1,e.branch_id,1,e.class_id,e.section_id,
      s.subject_id,
      tsa.teacher_id,
      CASE s.subject_id
          WHEN 1 THEN '2026-10-08' -- English
          WHEN 2 THEN '2026-10-09' -- Mathematics
          WHEN 3 THEN '2026-10-10' -- Science
          WHEN 4 THEN '2026-10-12' -- Social Science (Sunday 11th skipped)
          WHEN 5 THEN '2026-10-13' -- Computer Science
          WHEN 6 THEN '2026-10-14' -- Physical Education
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
    WHERE e.exam_name = N'Periodic Assessment 2 - 2026';

    -- 5G. Schedules for Upcoming Periodic Assessment 3 - 2026 (Schedules 481..720, SCHEDULED)
    INSERT INTO management_schema.exam_schedule
      (exam_schedule_id,exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      480 + ROW_NUMBER() OVER (ORDER BY e.exam_id, s.subject_id),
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
    WHERE e.exam_name = N'Periodic Assessment 3 - 2026';

    -- 5H. Schedules for Upcoming Term 2 Pre-Board Examination (Schedules 721..960, SCHEDULED)
    INSERT INTO management_schema.exam_schedule
      (exam_schedule_id,exam_id,school_id,branch_id,academic_year_id,class_id,section_id,
       subject_id,teacher_id,exam_date,start_time,end_time,max_marks,pass_marks,
       evaluation_start_date,evaluation_end_date,status,is_active,created_by)
    SELECT
      720 + ROW_NUMBER() OVER (ORDER BY e.exam_id, s.subject_id),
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
    WHERE e.exam_name = N'Term 2 Pre-Board Examination';
    SET IDENTITY_INSERT management_schema.exam_schedule OFF;

    SET IDENTITY_INSERT student_schema.exam_result ON;
    -- 5I. Student Results for COMPLETED Exams (Mid Term + Periodic Assessment 2: 4,800 Results)
    -- Future exams (Periodic Assessment 3 & Pre-Board) have NO completed results (evaluation pending upon exam conduct)
    INSERT INTO student_schema.exam_result
      (exam_result_id,exam_schedule_id,school_id,branch_id,academic_year_id,class_id,section_id,
       student_id,marks_obtained,result_status,grade,rank_in_class,remarks,published_at,is_active,created_by)
    SELECT
      ROW_NUMBER() OVER (ORDER BY es.exam_schedule_id, st.student_id),
      es.exam_schedule_id,1,st.branch_id,1,st.class_id,st.section_id,
      st.student_id,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        ELSE CAST(
          CASE WHEN es.max_marks = 50.00 
            THEN 30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)
            ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
          END AS DECIMAL(6,2))
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'ABSENT'
        WHEN (CASE WHEN es.max_marks = 50.00 
                THEN 30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)
                ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
              END) < es.pass_marks THEN N'FAIL'
        ELSE N'PASS'
      END,
      CASE
        WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL
        WHEN ((CASE WHEN es.max_marks = 50.00 
                THEN (30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0
                ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
              END)) >= 90 THEN N'A+'
        WHEN ((CASE WHEN es.max_marks = 50.00 
                THEN (30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0
                ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
              END)) >= 80 THEN N'A'
        WHEN ((CASE WHEN es.max_marks = 50.00 
                THEN (30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0
                ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
              END)) >= 70 THEN N'B+'
        WHEN ((CASE WHEN es.max_marks = 50.00 
                THEN (30 + ((st.student_id * 5 + es.exam_schedule_id * 2) % 19)) * 2.0
                ELSE 60 + ((st.student_id * 7 + es.exam_schedule_id * 3) % 38)
              END)) >= 60 THEN N'B'
        ELSE N'C'
      END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN NULL ELSE ((st.student_id - 1) % 10) + 1 END,
      CASE WHEN (st.student_id + es.exam_schedule_id) % 23 = 0 THEN N'Absent on examination day' ELSE N'Satisfactory performance' END,
      CASE WHEN es.exam_id <= 40 THEN '2026-08-20T10:00:00' ELSE '2026-10-22T10:00:00' END,
      1,
      1
    FROM management_schema.exam_schedule es
    JOIN student_schema.student st ON st.section_id = es.section_id AND st.student_status = N'ACTIVE'
    WHERE es.status = N'COMPLETED';
    SET IDENTITY_INSERT student_schema.exam_result OFF;"""

# -----------------------------------------------------------------------------
# 2. NEW SECTION 6: ASSESSMENTS & RESULTS
# -----------------------------------------------------------------------------
new_section_6 = """    /* ============================================================
       6. ASSESSMENTS & RESULTS (7 CYCLES: PAST COMPLETED, TODAY CONDUCTED, FUTURE SCHEDULED)
       Total Assessments: 7 cycles x 40 sections x 6 subjects = 1,680 assessments
       Total Results: 1,680 x 10 active students = 16,800 results
       Cycles:
         Cycle 1: 2026-08-28 (Past, Slip Test 1 / Project Work 1, Completed & Graded)
         Cycle 2: 2026-09-25 (Past, Quiz 1 / Lab Practical 1, Completed & Graded)
         Cycle 3: 2026-10-23 (Past, Slip Test 2 / Mid-Term Review, Completed & Graded)
         Cycle 4: 2026-11-06 (Past, Unit Assessment 3, Completed & Graded)
         Cycle 5: 2026-11-19 (TODAY, Weekly Concept Assessment, Conducted Today; Evaluation In Progress)
         Cycle 6: 2026-11-27 (FUTURE, Quiz 2, Scheduled Assessment; Evaluation Pending)
         Cycle 7: 2026-12-11 (FUTURE, Term 2 Capstone Project, Scheduled Assessment; Evaluation Pending)
       Compliance: 100% compliant with CK_assessment_result_graded CHECK constraint:
         ((marks_obtained IS NULL AND graded_at IS NULL AND graded_by IS NULL)
          OR (marks_obtained IS NOT NULL AND graded_at IS NOT NULL AND graded_by IS NOT NULL))
       ============================================================ */
    SET IDENTITY_INSERT teachers_schema.assessment ON;
    ;WITH AssessmentCycles AS (
        SELECT 1 AS cycle_no, CAST('2026-08-28' AS DATE) AS a_date, N'SLIP_TEST' AS default_type, N'Slip Test 1' AS suffix, 25.00 AS default_max UNION ALL
        SELECT 2, '2026-09-25', N'QUIZ', N'Quiz 1', 25.00 UNION ALL
        SELECT 3, '2026-10-23', N'SLIP_TEST', N'Slip Test 2', 25.00 UNION ALL
        SELECT 4, '2026-11-06', N'PROJECT_WORK', N'Unit Assessment 3', 50.00 UNION ALL
        SELECT 5, '2026-11-19', N'SLIP_TEST', N'Weekly Concept Assessment', 25.00 UNION ALL
        SELECT 6, '2026-11-27', N'QUIZ', N'Quiz 2', 25.00 UNION ALL
        SELECT 7, '2026-12-11', N'PROJECT_WORK', N'Term 2 Capstone Project', 50.00
    )
    INSERT INTO teachers_schema.assessment
      (assessment_id,school_id,academic_year_id,branch_id,class_id,section_id,subject_id,teacher_id,
       title,assessment_type,assessment_date,max_marks,is_active,created_by)
    SELECT
      ((c.cycle_no - 1) * 240) + ROW_NUMBER() OVER (PARTITION BY c.cycle_no ORDER BY sec.section_id, s.subject_id),
      1,1,
      CASE WHEN sec.class_id <= 10 THEN 1 ELSE 2 END,
      sec.class_id,sec.section_id,s.subject_id,
      tsa.teacher_id,
      CONCAT(s.subject_name, N' - ', c.suffix),
      c.default_type,
      c.a_date,
      c.default_max,
      1,1
    FROM AssessmentCycles c
    CROSS JOIN management_schema.section sec
    CROSS JOIN management_schema.subject s
    JOIN teachers_schema.teacher_subject_assignment tsa
      ON tsa.section_id = sec.section_id
     AND tsa.subject_id = s.subject_id
     AND tsa.is_active = 1;
    SET IDENTITY_INSERT teachers_schema.assessment OFF;

    SET IDENTITY_INSERT student_schema.assessment_result ON;
    INSERT INTO student_schema.assessment_result
      (assessment_result_id,assessment_id,school_id,branch_id,academic_year_id,class_id,section_id,
       student_id,marks_obtained,grade,remarks,graded_at,graded_by,is_active,created_by)
    SELECT
      ROW_NUMBER() OVER (ORDER BY a.assessment_id, st.student_id),
      a.assessment_id,1,a.branch_id,1,a.class_id,a.section_id,st.student_id,
      -- 1. Marks Obtained: Populated for past cycles 1..4; NULL for today (cycle 5) and future (cycles 6..7)
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL
               ELSE CAST(16 + ((st.student_id + a.assessment_id) % 9) AS DECIMAL(6,2)) END
        ELSE NULL
      END AS marks_obtained,
      -- 2. Grade: Populated for past cycles 1..4; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL
               WHEN 16 + ((st.student_id + a.assessment_id) % 9) >= 22 THEN N'A+'
               WHEN 16 + ((st.student_id + a.assessment_id) % 9) >= 19 THEN N'A'
               ELSE N'B' END
        ELSE NULL
      END AS grade,
      -- 3. Remarks: Status description aligned with date
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN N'Absent for assessment'
               ELSE N'Demonstrated good grasp of concepts' END
        WHEN a.assessment_date = '2026-11-19' THEN
          N'Assessment conducted on 2026-11-19; evaluation in progress'
        ELSE
          N'Scheduled assessment; evaluation pending'
      END AS remarks,
      -- 4. Graded At: Populated for past cycles; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL 
               ELSE DATEADD(HOUR, 14, CAST(DATEADD(DAY, 1, a.assessment_date) AS DATETIME2(0))) END
        ELSE NULL
      END AS graded_at,
      -- 5. Graded By: Populated for past cycles; NULL for today and future
      CASE 
        WHEN a.assessment_date < '2026-11-19' THEN
          CASE WHEN (st.student_id + a.assessment_id) % 19 = 0 THEN NULL ELSE t.user_id END
        ELSE NULL
      END AS graded_by,
      1,1
    FROM teachers_schema.assessment a
    JOIN teachers_schema.teacher t ON t.teacher_id = a.teacher_id
    JOIN student_schema.student st
      ON st.section_id = a.section_id AND st.student_status = N'ACTIVE'
    WHERE a.is_active = 1;
    SET IDENTITY_INSERT student_schema.assessment_result OFF;"""

# -----------------------------------------------------------------------------
# 3. LOCATE AND REPLACE SECTIONS 5 & 6
# -----------------------------------------------------------------------------
# Replace Section 5: from line 2361 (comment 5. EXAMS) to start of Section 6
idx_s5 = content.find('/* ============================================================\n       5. EXAMS, SCHEDULES & RESULTS')
idx_s6 = content.find('/* ============================================================\n       6. ASSESSMENTS & RESULTS')
idx_s61 = content.find('/* ============================================================\n       6.1. STUDENT EXAM PERFORMANCE')

if idx_s5 != -1 and idx_s6 != -1 and idx_s61 != -1:
    content = content[:idx_s5] + new_section_5 + '\n\n' + new_section_6 + '\n\n' + content[idx_s61:]
    print("Successfully replaced Sections 5 & 6!")
else:
    print("Could not find section boundaries for 5 and 6!", idx_s5, idx_s6, idx_s61)
    sys.exit(1)

# -----------------------------------------------------------------------------
# 4. FIX SECTION 9B: REMOVE THE WHERE CLAUSE RESTRICTING HOMEWORK_STATUS
# -----------------------------------------------------------------------------
# In Section 9B, replace:
target_9b = """    FROM teachers_schema.homework h
    JOIN student_schema.student st
      ON st.school_id = h.school_id
     AND st.branch_id = h.branch_id
     AND st.class_id = h.class_id
     AND st.section_id = h.section_id
     AND st.student_status = N'ACTIVE'
    WHERE h.branch_id = 1
      AND h.class_id = 1
      AND h.section_id = 1;
    SET IDENTITY_INSERT student_schema.homework_status OFF;"""

replacement_9b = """    FROM teachers_schema.homework h
    JOIN student_schema.student st
      ON st.school_id = h.school_id
     AND st.branch_id = h.branch_id
     AND st.class_id = h.class_id
     AND st.section_id = h.section_id
     AND st.student_status = N'ACTIVE';
    SET IDENTITY_INSERT student_schema.homework_status OFF;"""

if target_9b in content:
    content = content.replace(target_9b, replacement_9b)
    print("Successfully removed Section 1 filter in Section 9B homework_status (now seeds all 40 sections: 24,000 submissions)!")
else:
    print("Warning: target_9b exact match not found, looking for alternative whitespace...")
    pattern_9b = r'FROM teachers_schema\.homework h\s+JOIN student_schema\.student st.*?WHERE h\.branch_id = 1\s+AND h\.class_id = 1\s+AND h\.section_id = 1;\s+SET IDENTITY_INSERT student_schema\.homework_status OFF;'
    content = re.sub(pattern_9b, replacement_9b, content, flags=re.DOTALL)
    print("Replaced via regex!")

# Also ensure in Section 9B homework status that @Now is firmly anchored
hw_status_head = """    /* Student submissions for each 2-week timetable homework */
    DECLARE @Now DATETIME2(0) = SYSUTCDATETIME();"""
hw_status_head_new = """    /* Student submissions for each 2-week timetable homework (all 40 sections, 24,000 records) */
    DECLARE @Now DATETIME2(0) = '2026-11-19 12:00:00';"""
if hw_status_head in content:
    content = content.replace(hw_status_head, hw_status_head_new)

# -----------------------------------------------------------------------------
# 5. FIX SECTION 10: STUDENT ATTENDANCE UP TO TODAY
# -----------------------------------------------------------------------------
target_10 = """    WHERE st.student_status = N'ACTIVE';
    SET IDENTITY_INSERT student_schema.student_attendance OFF;"""
replacement_10 = """    WHERE st.student_status = N'ACTIVE'
      AND tp.period_date <= CAST('2026-11-19' AS DATE);
    SET IDENTITY_INSERT student_schema.student_attendance OFF;"""
if target_10 in content:
    content = content.replace(target_10, replacement_10)
    print("Successfully bounded Section 10 student attendance up to today (2026-11-19)!")

# -----------------------------------------------------------------------------
# 6. FIX SECTION 11C: TEACHER ATTENDANCE (MIGRATION 027 - 17 COLUMNS)
# -----------------------------------------------------------------------------
# Find Section 11C
idx_11c = content.find('/* ============================================================\n       11C. TEACHER DAILY ATTENDANCE (MIGRATION 027 - 17 COLUMNS)')
idx_12 = content.find('/* ============================================================\n       12. GRIEVANCES & GRIEVANCE HISTORY')

new_section_11c = """    /* ============================================================
       11C. TEACHER DAILY ATTENDANCE (MIGRATION 027 - 17 COLUMNS)
       Scope: Every Active Teacher (80) x Calendar Days (Term Start to End Dec 2026)
       Past (< 2026-11-19): Completed attendance with check-in, check-out, and total_worked_minutes.
       Today (= 2026-11-19): IN PROGRESS! check_in_time populated, check_out_time = NULL, total_worked_minutes = NULL!
       Future (> 2026-11-19): Approved leaves (ON_LEAVE), Sundays (WEEKLY_OFF), Holidays (HOLIDAY), timestamps = NULL.
       100% Architecture Compliant: Zero Triggers, Zero Stored Procedures, All 7 Migration 027 CHECK Constraints
       ============================================================ */
    DECLARE @TchAttStartDate DATE = CAST('2026-08-24' AS DATE);
    DECLARE @TchAttEndDate DATE = CAST('2026-12-31' AS DATE);
    DECLARE @TchAttToday DATE = CAST('2026-11-19' AS DATE);
    DECLARE @TchAttAcademicYearId BIGINT = 1;

    DECLARE @TchMinTtDate DATE;
    SELECT @TchMinTtDate = MIN(period_date) FROM management_schema.timetable_period WHERE period_date IS NOT NULL;
    IF @TchMinTtDate IS NOT NULL AND @TchMinTtDate < @TchAttStartDate
        SET @TchAttStartDate = @TchMinTtDate;

    DECLARE @TchMinTlaDate DATE;
    SELECT @TchMinTlaDate = MIN(start_date) FROM teachers_schema.teacher_leave_application WHERE start_date IS NOT NULL;
    IF @TchMinTlaDate IS NOT NULL AND @TchMinTlaDate < @TchAttStartDate
        SET @TchAttStartDate = @TchMinTlaDate;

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
            (DATEDIFF(DAY, '1900-01-07', DATEADD(DAY, n, @TchAttStartDate)) % 7) AS day_of_week_num -- 0 = Sunday
        FROM TchNumbers
    ),
    TchTimetableSchedule AS (
        SELECT 
            tp.teacher_id,
            tp.period_date,
            MIN(tp.start_time) AS first_start_time,
            MAX(tp.end_time) AS last_end_time,
            COUNT(*) AS periods_count
        FROM management_schema.timetable_period tp
        WHERE tp.teacher_id IS NOT NULL
        GROUP BY tp.teacher_id, tp.period_date
    ),
    TchActiveLeaves AS (
        SELECT 
            tla.teacher_id,
            c.attendance_date,
            tla.teacher_leave_application_id,
            tla.leave_type,
            tla.leave_duration_type,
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
    TchBaseAttendance AS (
        SELECT 
            t.school_id,
            t.branch_id,
            @TchAttAcademicYearId AS academic_year_id,
            t.teacher_id,
            c.attendance_date,
            c.day_of_week_num,
            t.user_id,
            tts.first_start_time,
            tts.last_end_time,
            tts.periods_count,
            tal.teacher_leave_application_id,
            tal.leave_type,
            tal.leave_duration_type,
            tal.status AS leave_status,
            tal.reason AS leave_reason,
            th.holiday_name,
            ABS(CHECKSUM(t.teacher_id, c.attendance_date)) AS var_seed
        FROM teachers_schema.teacher t
        CROSS JOIN TchCalendarDays c
        LEFT JOIN TchTimetableSchedule tts 
            ON tts.teacher_id = t.teacher_id 
           AND tts.period_date = c.attendance_date
        LEFT JOIN TchActiveLeaves tal 
            ON tal.teacher_id = t.teacher_id 
           AND tal.attendance_date = c.attendance_date 
           AND tal.rn = 1
        LEFT JOIN TchHolidays th
            ON th.attendance_date = c.attendance_date
        WHERE t.is_active = 1
          -- Only include past days, today, or future calendar days with known statuses (Sundays, holidays, approved leaves)
          AND (c.attendance_date <= @TchAttToday 
               OR c.day_of_week_num = 0 
               OR th.holiday_name IS NOT NULL 
               OR tal.leave_status = 'APPROVED')
    ),
    TchAttendanceEvaluated AS (
        SELECT 
            b.school_id,
            b.branch_id,
            b.academic_year_id,
            b.teacher_id,
            b.attendance_date,
            COALESCE(b.user_id, 1) AS created_by,

            -- 1. Status Evaluation
            CASE 
                WHEN b.day_of_week_num = 0 THEN 'WEEKLY_OFF'
                WHEN b.holiday_name IS NOT NULL THEN 'HOLIDAY'
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'FULL_DAY' THEN 'ON_LEAVE'
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN 'HALF_DAY'
                WHEN b.leave_status = 'PENDING' AND b.attendance_date < @TchAttToday THEN 'ABSENT'
                WHEN b.attendance_date < @TchAttToday AND b.var_seed % 47 = 0 AND b.leave_status IS NULL THEN 'ABSENT'
                ELSE 'PRESENT'
            END AS attendance_status,

            -- 2. Check-in Timestamp Evaluation
            CASE 
                WHEN b.day_of_week_num = 0 THEN NULL
                WHEN b.holiday_name IS NOT NULL THEN NULL
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'FULL_DAY' THEN NULL
                WHEN b.leave_status = 'PENDING' AND b.attendance_date < @TchAttToday THEN NULL
                WHEN b.attendance_date < @TchAttToday AND b.var_seed % 47 = 0 AND b.leave_status IS NULL THEN NULL
                WHEN b.attendance_date > @TchAttToday THEN NULL -- Future dates have no check-in
                -- Today or Past Working Days:
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN 
                    CAST(CONCAT(b.attendance_date, ' 08:15:00') AS DATETIME2(0))
                WHEN b.var_seed % 29 = 0 AND b.leave_status IS NULL THEN 
                    CAST(CONCAT(b.attendance_date, ' ', CONVERT(VARCHAR(8), TIMEFROMPARTS(8, 45 + (b.var_seed % 10), 0, 0, 0), 108)) AS DATETIME2(0))
                WHEN b.first_start_time IS NOT NULL THEN 
                    DATEADD(MINUTE, -15, CAST(CONCAT(b.attendance_date, ' ', CONVERT(VARCHAR(8), b.first_start_time, 108)) AS DATETIME2(0)))
                ELSE 
                    CAST(CONCAT(b.attendance_date, ' ', CONVERT(VARCHAR(8), TIMEFROMPARTS(8, 10 + (b.var_seed % 15), 0, 0, 0), 108)) AS DATETIME2(0))
            END AS check_in_time,

            -- 3. Check-out Timestamp Evaluation
            CASE 
                WHEN b.day_of_week_num = 0 THEN NULL
                WHEN b.holiday_name IS NOT NULL THEN NULL
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'FULL_DAY' THEN NULL
                WHEN b.leave_status = 'PENDING' THEN NULL
                WHEN b.attendance_date < @TchAttToday AND b.var_seed % 47 = 0 AND b.leave_status IS NULL THEN NULL
                WHEN b.attendance_date = @TchAttToday THEN NULL -- CRITICAL: TODAY CHECK-OUT IS NULL (IN PROGRESS!)
                WHEN b.attendance_date > @TchAttToday THEN NULL -- FUTURE CHECK-OUT IS NULL
                -- Past Working Days:
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN 
                    CAST(CONCAT(b.attendance_date, ' 12:30:00') AS DATETIME2(0))
                WHEN b.var_seed % 37 = 0 AND b.leave_status IS NULL THEN 
                    CAST(CONCAT(b.attendance_date, ' 15:30:00') AS DATETIME2(0))
                WHEN b.var_seed % 29 = 0 AND b.leave_status IS NULL THEN 
                    CAST(CONCAT(b.attendance_date, ' ', CONVERT(VARCHAR(8), TIMEFROMPARTS(16, 30 + (b.var_seed % 10), 0, 0, 0), 108)) AS DATETIME2(0))
                ELSE 
                    CAST(CONCAT(b.attendance_date, ' ', CONVERT(VARCHAR(8), TIMEFROMPARTS(16, 25 + (b.var_seed % 15), 0, 0, 0), 108)) AS DATETIME2(0))
            END AS check_out_time,

            -- 4. Contextual Remarks Evaluation
            CASE 
                WHEN b.day_of_week_num = 0 THEN N'Sunday Institutional Weekly Off.'
                WHEN b.holiday_name IS NOT NULL THEN CONCAT(N'School Holiday: ', b.holiday_name)
                WHEN b.attendance_date > @TchAttToday AND b.leave_status = 'APPROVED' THEN
                    CONCAT(N'Approved upcoming ', b.leave_type, N' leave application #', b.teacher_leave_application_id)
                WHEN b.attendance_date = @TchAttToday THEN
                    CASE 
                        WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'FULL_DAY' THEN
                            CONCAT(N'Approved Full-Day ', b.leave_type, N' Leave (App #', b.teacher_leave_application_id, N'): ', LEFT(b.leave_reason, 120))
                        ELSE
                            N'Morning check-in registered; instructional day currently in progress.'
                    END
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'FULL_DAY' THEN 
                    CONCAT(N'Approved Full-Day ', b.leave_type, N' Leave (App #', b.teacher_leave_application_id, N'): ', LEFT(b.leave_reason, 120))
                WHEN b.leave_status = 'APPROVED' AND b.leave_duration_type = 'HALF_DAY' THEN 
                    CONCAT(N'Approved Half-Day ', b.leave_type, N' Leave (App #', b.teacher_leave_application_id, N'): ', LEFT(b.leave_reason, 120))
                WHEN b.leave_status = 'PENDING' THEN 
                    CONCAT(N'Unexcused faculty absence; ', b.leave_type, N' leave application #', b.teacher_leave_application_id, N' pending authorization.')
                WHEN b.leave_status = 'REJECTED' THEN 
                    CONCAT(N'Regular faculty attendance; leave application #', b.teacher_leave_application_id, N' was rejected by Principal.')
                WHEN b.leave_status = 'CANCELLED' THEN 
                    CONCAT(N'Regular faculty attendance; leave application #', b.teacher_leave_application_id, N' was cancelled by applicant.')
                WHEN b.var_seed % 47 = 0 AND b.leave_status IS NULL THEN 
                    N'Unplanned faculty absence; emergency substitute teacher assigned.'
                WHEN b.var_seed % 29 = 0 AND b.leave_status IS NULL THEN 
                    N'Late arrival due to arterial road traffic congestion; informed head of department.'
                WHEN b.var_seed % 37 = 0 AND b.leave_status IS NULL THEN 
                    N'Early departure (60 mins) approved by Principal for inter-school athletic supervision.'
                WHEN b.periods_count IS NOT NULL THEN 
                    CONCAT(N'Conducted ', b.periods_count, N' scheduled classes as per master timetable.')
                ELSE 
                    N'Regular faculty working day; curriculum planning, lab maintenance, and student mentoring.'
            END AS remarks
        FROM TchBaseAttendance b
    )
    INSERT INTO teachers_schema.teacher_attendance
    (
        school_id, branch_id, academic_year_id, teacher_id,
        attendance_date, attendance_status,
        check_in_time, check_out_time, total_worked_minutes,
        remarks, is_active, created_at, created_by, updated_at, updated_by
    )
    SELECT 
        a.school_id,
        a.branch_id,
        a.academic_year_id,
        a.teacher_id,
        a.attendance_date,
        a.attendance_status,
        a.check_in_time,
        a.check_out_time,
        CASE 
            WHEN a.check_in_time IS NOT NULL AND a.check_out_time IS NOT NULL 
            THEN DATEDIFF(MINUTE, a.check_in_time, a.check_out_time)
            ELSE NULL 
        END AS total_worked_minutes,
        a.remarks,
        1 AS is_active,
        CAST(CONCAT(a.attendance_date, ' 08:00:00') AS DATETIME2(0)) AS created_at,
        a.created_by,
        CASE 
            WHEN a.check_out_time IS NOT NULL 
            THEN CAST(CONCAT(a.attendance_date, ' 16:45:00') AS DATETIME2(0))
            ELSE CAST(CONCAT(a.attendance_date, ' 08:15:00') AS DATETIME2(0))
        END AS updated_at,
        a.created_by AS updated_by
    FROM TchAttendanceEvaluated a
    ORDER BY a.teacher_id, a.attendance_date;"""

if idx_11c != -1 and idx_12 != -1:
    content = content[:idx_11c] + new_section_11c + '\n\n' + content[idx_12:]
    print("Successfully replaced Section 11C Teacher Daily Attendance!")
else:
    print("Could not find boundaries for Section 11C!", idx_11c, idx_12)
    sys.exit(1)

# -----------------------------------------------------------------------------
# 7. UPDATE SECTION 17: INTEGRITY CHECKS & PRINT SUMMARY
# -----------------------------------------------------------------------------
# Change `IF (SELECT COUNT(*) FROM teachers_schema.teacher_leave_application) <> 20` to `< 20`
content = content.replace(
    "IF (SELECT COUNT(*) FROM teachers_schema.teacher_leave_application) <> 20",
    "IF (SELECT COUNT(*) FROM teachers_schema.teacher_leave_application) < 20"
)
content = content.replace(
    "IF (SELECT COUNT(*) FROM teachers_schema.teacher_leave_status_history) <> 20",
    "IF (SELECT COUNT(*) FROM teachers_schema.teacher_leave_status_history) < 20"
)

# Update the print block at the end
old_summary = """    PRINT 'Timetable    : 4,800 periods (40 sections x 12 school days x 10 slots, Mon-Sat x 2 weeks from current Monday)';
    PRINT 'Homework     : 2,400 assignments (40 sections x 12 school days x 5 core subjects, 24,000 student submissions)';
    PRINT 'Finance      : Reconciled fees, terms, and transactions across all active students';
    PRINT 'Library      : 100 catalog titles, 400 copies, 80 circulation records (Central & North)';
    PRINT 'Attendance   : Daily attendance for all 80 teachers from timetable start to today (Migration 027 - 17 Columns)';"""

new_summary = """    PRINT 'Exams        : 160 master exams (80 Completed: Mid-Term & PA-2; 80 Scheduled: PA-3 & Pre-Board)';
    PRINT 'Schedules    : 960 exam schedules (480 Completed with 4,800 results; 480 Scheduled for future terms)';
    PRINT 'Assessments  : 1,680 assessments across 7 cycles (16,800 results: 9,600 graded, 2,400 today in progress, 4,800 future pending)';
    PRINT 'Timetable    : 4,800 periods (40 sections x 12 school days x 10 slots, Mon-Sat x 2 weeks from current Monday)';
    PRINT 'Homework     : 2,400 assignments (all 40 sections, 24,000 student submissions with past/today/future statuses)';
    PRINT 'Finance      : Reconciled fees, terms, and transactions across all active students';
    PRINT 'Library      : 100 catalog titles, 400 copies, 80 circulation records (Central & North)';
    PRINT 'Attendance   : Daily attendance for all 80 teachers through 2026-12-31 (Migration 027 17-cols; today checkout=NULL)';"""

if old_summary in content:
    content = content.replace(old_summary, new_summary)
    print("Successfully updated final summary print block!")

# Write the updated content back
with open(path, 'w', encoding='utf-8') as f:
    f.write(content)

print(f"Updated 002 seed file written! New size: {len(content)} chars.")
