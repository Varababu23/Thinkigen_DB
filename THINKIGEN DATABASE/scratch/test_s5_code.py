import sys

# Block 1: Section 5 - Exams, Schedules & Results
s5_code = """    /* ============================================================
       5. EXAMS, SCHEDULES & RESULTS (PAST COMPLETED + UPCOMING SCHEDULED)
       Past Completed Exams:
         1. Mid Term Assessment 2026 (Aug 10-16, 2026) - All 40 Sections (COMPLETED)
         2. Periodic Assessment 2 - 2026 (Oct 8-14, 2026) - All 40 Sections (COMPLETED)
       Upcoming Future Exams:
         3. Periodic Assessment 3 - 2026 (Dec 14-19, 2026) - All 40 Sections (PUBLISHED / SCHEDULED)
         4. Term 2 Pre-Board Examination 2027 (Jan 18-23, 2027) - All 40 Sections (PUBLISHED / SCHEDULED)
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
    -- 5A. Completed Mid Term Assessment 2026 (All 40 Sections, August 2026)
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

    -- 5B. Completed Periodic Assessment 2 - 2026 (All 40 Sections, October 2026)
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

    -- 5C. Upcoming Periodic Assessment 3 - 2026 (All 40 Sections, December 2026)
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

    -- 5D. Upcoming Term 2 Pre-Board Examination 2027 (All 40 Sections, January 2027)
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
    SET IDENTITY_INSERT student_schema.exam_result OFF;
"""

print("Section 5 code block prepared. Length:", len(s5_code))
