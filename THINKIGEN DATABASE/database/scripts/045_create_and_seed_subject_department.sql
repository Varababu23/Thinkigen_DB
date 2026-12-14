/* ==============================================================================
   SCRIPT: 045_create_and_seed_subject_department.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-27
   
   PURPOSE:
   1. Create table management_schema.subject_department with strict relational
      constraints, composite uniqueness, and ISJSON() checks.
   2. Alter teachers_schema.teacher to introduce subject_department_id (bidirectional FK).
   3. Seed authentic, perfect mock data for all 12 Subject Departments across
      Central Campus (Branch 1) and North Campus (Branch 2):
      - English Department (B1-ENG-DEPT / B2-ENG-DEPT)
      - Mathematics Department (B1-MAT-DEPT / B2-MAT-DEPT)
      - Science Department (B1-SCI-DEPT / B2-SCI-DEPT)
      - Social Science Department (B1-SST-DEPT / B2-SST-DEPT)
      - Computer Science Department (B1-CSC-DEPT / B2-CSC-DEPT)
      - Physical Education Department (B1-PE-DEPT / B2-PE-DEPT)
   4. Aggregate all 80 branch teachers and users into exact JSON array columns:
      - teacher_ids:   [1, 2, 3, 4, 5, 6, 7]
      - user_ids:      [101, 102, 103, 104, 105, 106, 107]
      - teacher_names: ["Keshav Kulkarni", "Radhika Pillai", ...]
   5. Explicitly assign authentic Heads of Department (HOD) for each discipline.
   6. Backfill teachers_schema.teacher.subject_department_id for all 80 teachers.
   7. Execute validation assertions and output formatted diagnostic reports.

   IDEMPOTENCY:
   Safe to execute multiple times. If tables/columns exist, updates/merges safely.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Subject Department DDL & Authentic Mock Data Seeding';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: SCHEMA PREREQUISITES & DDL CREATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying schemas and composite index prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
BEGIN
    THROW 50001, N'Required schema management_schema does not exist.', 1;
END;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'teachers_schema')
BEGIN
    THROW 50002, N'Required schema teachers_schema does not exist.', 1;
END;

-- Ensure composite uniqueness exists on branch(school_id, branch_id) for foreign key scoping
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'UQ_branch_school_scope' 
      AND object_id = OBJECT_ID(N'management_schema.branch')
)
BEGIN
    PRINT N'  Creating unique nonclustered index UQ_branch_school_scope on management_schema.branch...';
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope 
        ON management_schema.branch (school_id, branch_id);
END;
GO

PRINT N'-- Batch 2: Creating management_schema.subject_department table if not exists...';

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NULL
BEGIN
    PRINT N'  Creating table management_schema.subject_department...';
    CREATE TABLE management_schema.subject_department
    (
        subject_department_id   BIGINT          NOT NULL IDENTITY(1, 1),
        school_id               BIGINT          NOT NULL,
        branch_id               BIGINT          NOT NULL,
        subject_id              BIGINT          NOT NULL,
        subject_department_code NVARCHAR(50)    NOT NULL,
        subject_department_name NVARCHAR(150)   NOT NULL,
        hod_teacher_id      BIGINT          NULL,
        hod_user_id         BIGINT          NULL,
        teacher_ids         NVARCHAR(MAX)   NULL,
        user_ids            NVARCHAR(MAX)   NULL,
        teacher_names       NVARCHAR(MAX)   NULL,
        is_active           BIT             NOT NULL CONSTRAINT DF_subject_department_is_active DEFAULT (1),
        created_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_created_at DEFAULT (SYSUTCDATETIME()),
        created_by          BIGINT          NULL,
        updated_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by          BIGINT          NULL,
        row_version         ROWVERSION      NOT NULL,
        CONSTRAINT PK_subject_department PRIMARY KEY CLUSTERED (subject_department_id),
        CONSTRAINT UQ_subject_department_scope UNIQUE NONCLUSTERED (school_id, branch_id, subject_id),
        CONSTRAINT UQ_subject_department_branch_code UNIQUE NONCLUSTERED (school_id, branch_id, subject_department_code),
        CONSTRAINT FK_subject_department_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_subject_department_branch FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_subject_department_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_subject_department_hod_teacher FOREIGN KEY (hod_teacher_id) REFERENCES teachers_schema.teacher (teacher_id),
        CONSTRAINT FK_subject_department_hod_user FOREIGN KEY (hod_user_id) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT CK_subject_department_teacher_ids_json CHECK (teacher_ids IS NULL OR ISJSON(teacher_ids) = 1),
        CONSTRAINT CK_subject_department_user_ids_json CHECK (user_ids IS NULL OR ISJSON(user_ids) = 1),
        CONSTRAINT CK_subject_department_teacher_names_json CHECK (teacher_names IS NULL OR ISJSON(teacher_names) = 1)
    );
    PRINT N'  ✔ Table management_schema.subject_department created successfully.';
END
ELSE
BEGIN
    PRINT N'  ✔ Table management_schema.subject_department already exists.';
END;
GO

-- Department Indexes
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_subject_department_branch_active' 
      AND object_id = OBJECT_ID(N'management_schema.subject_department')
)
BEGIN
    PRINT N'  Creating index IX_subject_department_branch_active...';
    CREATE NONCLUSTERED INDEX IX_subject_department_branch_active 
        ON management_schema.subject_department (branch_id, is_active) 
        INCLUDE (subject_id, subject_department_name);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_subject_department_subject_active' 
      AND object_id = OBJECT_ID(N'management_schema.subject_department')
)
BEGIN
    PRINT N'  Creating index IX_subject_department_subject_active...';
    CREATE NONCLUSTERED INDEX IX_subject_department_subject_active 
        ON management_schema.subject_department (subject_id, is_active) 
        INCLUDE (branch_id, subject_department_name);
END;
GO

-- ============================================================================
-- BATCH 2: EXTENDING teachers_schema.teacher WITH subject_department_id
-- ============================================================================
PRINT N'-- Batch 3: Adding subject_department_id column and foreign key to teachers_schema.teacher...';

IF COL_LENGTH(N'teachers_schema.teacher', N'subject_department_id') IS NULL
BEGIN
    PRINT N'  Adding column subject_department_id to teachers_schema.teacher...';
    ALTER TABLE teachers_schema.teacher
        ADD subject_department_id BIGINT NULL;
    PRINT N'  ✔ Column added.';
END
ELSE
BEGIN
    PRINT N'  ✔ Column subject_department_id already exists on teachers_schema.teacher.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys 
    WHERE name = N'FK_teacher_subject_department' 
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    PRINT N'  Adding foreign key constraint FK_teacher_subject_department...';
    ALTER TABLE teachers_schema.teacher WITH CHECK
        ADD CONSTRAINT FK_teacher_subject_department 
        FOREIGN KEY (subject_department_id) 
        REFERENCES management_schema.subject_department (subject_department_id);

    ALTER TABLE teachers_schema.teacher CHECK CONSTRAINT FK_teacher_subject_department;
    PRINT N'  ✔ Foreign key constraint added and verified.';
END
ELSE
BEGIN
    PRINT N'  ✔ Foreign key constraint FK_teacher_subject_department already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_teacher_subject_department' 
      AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    PRINT N'  Creating index IX_teacher_subject_department on teachers_schema.teacher...';
    CREATE NONCLUSTERED INDEX IX_teacher_subject_department 
        ON teachers_schema.teacher (subject_department_id, is_active);
END;
GO

-- ============================================================================
-- BATCH 3: SEEDING PERFECT AUTHENTIC MOCK DATA FOR ALL 12 DEPARTMENTS
-- ============================================================================
PRINT N'-- Batch 4: Seeding all 12 authentic Subject Departments with full JSON arrays...';

DECLARE @AdminUserId BIGINT = (SELECT TOP 1 user_id FROM security_schema.users WHERE user_type = N'MANAGEMENT' ORDER BY user_id ASC);
IF @AdminUserId IS NULL SET @AdminUserId = 1;

;WITH ExplicitDepartments AS (
    SELECT * FROM (
        VALUES
            -- ====================================================================
            -- CENTRAL CAMPUS (Branch 1) - 6 Subject Departments (Teachers 1..40)
            -- ====================================================================
            (1, 1, 1, 1, N'B1-ENG-DEPT', N'Central Campus English Department', 1, 101,
             N'[1,2,3,4,5,6,7]',
             N'[101,102,103,104,105,106,107]',
             N'["Keshav Kulkarni","Radhika Pillai","Mayank Mukherjee","Tara Mishra","Om Tiwari","Veda Menon","Raghav Shetty"]'),

            (2, 1, 1, 2, N'B1-MAT-DEPT', N'Central Campus Mathematics Department', 8, 108,
             N'[8,9,10,11,12,13,14]',
             N'[108,109,110,111,112,113,114]',
             N'["Zara Pai","Utkarsh Mishra","Barkha Tiwari","Wahid Dubey","Damini Pathak","Zayan Jha","Harini Chauhan"]'),

            (3, 1, 1, 3, N'B1-SCI-DEPT', N'Central Campus Science Department', 15, 115,
             N'[15,16,17,18,19,20,21]',
             N'[115,116,117,118,119,120,121]',
             N'["Bhuvan Solanki","Juhi Rajput","Devesh Saini","Leela Malik","Gautam Dhillon","Nidhi Sidhu","Indrajit Bajwa"]'),

            (4, 1, 1, 4, N'B1-SST-DEPT', N'Central Campus Social Science Department', 22, 122,
             N'[22,23,24,25,26,27,28]',
             N'[122,123,124,125,126,127,128]',
             N'["Rashmi Chopra","Kushagra Kapoor","Tripti Grover","Mohit Tandon","Vandana Kohli","Ojas Bhatia","Aastha Sachdeva"]'),

            (5, 1, 1, 5, N'B1-CSC-DEPT', N'Central Campus Computer Science Department', 29, 129,
             N'[29,30,31,32,33,34]',
             N'[129,130,131,132,133,134]',
             N'["Raghunath Mathur","Chitra Nigam","Tarun Kulshrestha","Ekta Agarwal","Veer Mittal","Hema Bansal"]'),

            (6, 1, 1, 6, N'B1-PE-DEPT', N'Central Campus Physical Education Department', 35, 135,
             N'[35,36,37,38,39,40]',
             N'[135,136,137,138,139,140]',
             N'["Abhiram Kansal","Jaya Khatri","Chandan Talwar","Lata Chawla","Eashan Sodhi","Neha Lamba"]'),

            -- ====================================================================
            -- NORTH CAMPUS (Branch 2) - 6 Subject Departments (Teachers 41..80)
            -- ====================================================================
            (7, 1, 2, 1, N'B2-ENG-DEPT', N'North Campus English Department', 41, 141,
             N'[41,42,43,44,45,46,47]',
             N'[141,142,143,144,145,146,147]',
             N'["Hemant Mehra","Rekha Madan","Jagdish Munjal","Tulsi Gowda","Lalit Chowdary","Vani Venkatesh","Naveen Subramanian"]'),

            (8, 1, 2, 2, N'B2-MAT-DEPT', N'North Campus Mathematics Department', 48, 148,
             N'[48,49,50,51,52,53,54]',
             N'[148,149,150,151,152,153,154]',
             N'["Archana Krishnan","Rajesh Narayanan","Asha Srinivasan","Abhay Venkataraman","Beena Ananthakrishnan","Amrit Swaminathan","Chhaya Kaushik"]'),

            (9, 1, 2, 3, N'B2-SCI-DEPT', N'North Campus Science Department', 55, 155,
             N'[55,56,57,58,59,60,61]',
             N'[155,156,157,158,159,160,161]',
             N'["Ansh Gautam","Deepika Awasthi","Ashish Vaidya","Geetika Somayaji","Bharat Bhattacharya","Kamla Ganguly","Devendra Majumdar"]'),

            (10, 1, 2, 4, N'B2-SST-DEPT', N'North Campus Social Science Department', 62, 162,
             N'[62,63,64,65,66,67,68]',
             N'[162,163,164,165,166,167,168]',
             N'["Kiran Sanyal","Girish Bhowmick","Kusum Varma","Harish Patel","Madhu Kumar","Jitendra Rao","Manju Iyer"]'),

            (11, 1, 2, 5, N'B2-CSC-DEPT', N'North Campus Computer Science Department', 69, 169,
             N'[69,70,71,72,73,74]',
             N'[169,170,171,172,173,174]',
             N'["Karan Joshi","Meena Sen","Kishore Kulkarni","Mohini Pillai","Manish Mukherjee","Nalini Bose"]'),

            (12, 1, 2, 6, N'B2-PE-DEPT', N'North Campus Physical Education Department', 75, 175,
             N'[75,76,77,78,79,80]',
             N'[175,176,177,178,179,180]',
             N'["Mukul Ghosh","Neelam Menon","Nitin Shetty","Nirmala Pai","Pradeep Mishra","Pallavi Tiwari"]')
    ) AS v(subject_department_id, school_id, branch_id, subject_id, subject_department_code, subject_department_name, hod_teacher_id, hod_user_id, teacher_ids, user_ids, teacher_names)
)
MERGE INTO management_schema.subject_department AS target
USING ExplicitDepartments AS source
ON (target.school_id = source.school_id 
    AND target.branch_id = source.branch_id 
    AND target.subject_id = source.subject_id)
WHEN MATCHED THEN
    UPDATE SET 
        target.subject_department_code = source.subject_department_code,
        target.subject_department_name = source.subject_department_name,
        target.hod_teacher_id  = source.hod_teacher_id,
        target.hod_user_id     = source.hod_user_id,
        target.teacher_ids     = source.teacher_ids,
        target.user_ids        = source.user_ids,
        target.teacher_names   = source.teacher_names,
        target.is_active       = 1,
        target.updated_at      = SYSUTCDATETIME()
WHEN NOT MATCHED THEN
    INSERT (
        school_id, branch_id, subject_id,
        subject_department_code, subject_department_name,
        hod_teacher_id, hod_user_id,
        teacher_ids, user_ids, teacher_names,
        is_active, created_at, created_by, updated_at
    )
    VALUES (
        source.school_id, source.branch_id, source.subject_id,
        source.subject_department_code, source.subject_department_name,
        source.hod_teacher_id, source.hod_user_id,
        source.teacher_ids, source.user_ids, source.teacher_names,
        1, SYSUTCDATETIME(), @AdminUserId, SYSUTCDATETIME()
    );

DECLARE @ExplicitCount INT = @@ROWCOUNT;
PRINT N'  ✔ Subject departments seeded/synchronized. Rows affected: ' + CAST(@ExplicitCount AS NVARCHAR(10));
GO

-- ============================================================================
-- BATCH 4: DYNAMIC RE-SYNCHRONIZATION (For any existing live teacher variations)
-- ============================================================================
PRINT N'-- Batch 5: Performing dynamic synchronization with active teacher records...';

;WITH DistinctTeacherScope AS (
    SELECT DISTINCT
        t.school_id,
        COALESCE(tsa.branch_id, t.branch_id) AS branch_id,
        COALESCE(tsa.subject_id, t.subject_id) AS subject_id,
        t.teacher_id,
        t.user_id,
        t.first_name,
        t.last_name,
        t.designation
    FROM teachers_schema.teacher t
    LEFT JOIN teachers_schema.teacher_subject_assignment tsa
        ON tsa.teacher_id = t.teacher_id 
       AND tsa.is_active = 1
    WHERE t.is_active = 1 
      AND (t.subject_id IS NOT NULL OR tsa.subject_id IS NOT NULL)
),
TeacherAggregation AS (
    SELECT 
        d.school_id,
        d.branch_id,
        d.subject_id,
        COUNT(*) AS teacher_count,
        STRING_AGG(CAST(d.teacher_id AS NVARCHAR(20)), N',') WITHIN GROUP (ORDER BY d.teacher_id) AS teacher_ids_csv,
        STRING_AGG(COALESCE(CAST(d.user_id AS NVARCHAR(20)), N'null'), N',') WITHIN GROUP (ORDER BY d.teacher_id) AS user_ids_csv,
        STRING_AGG(REPLACE(CONCAT(d.first_name, N' ', d.last_name), N'"', N'\"'), N'","') WITHIN GROUP (ORDER BY d.teacher_id) AS teacher_names_csv
    FROM DistinctTeacherScope d
    GROUP BY d.school_id, d.branch_id, d.subject_id
)
UPDATE sd
SET 
    sd.teacher_ids   = CONCAT(N'[', ta.teacher_ids_csv, N']'),
    sd.user_ids      = CONCAT(N'[', ta.user_ids_csv, N']'),
    sd.teacher_names = CONCAT(N'["', ta.teacher_names_csv, N'"]'),
    sd.updated_at    = SYSUTCDATETIME()
FROM management_schema.subject_department sd
INNER JOIN TeacherAggregation ta
    ON ta.school_id = sd.school_id
   AND ta.branch_id = sd.branch_id
   AND ta.subject_id = sd.subject_id
WHERE ta.teacher_count > 0;

PRINT N'  ✔ Dynamic JSON arrays updated to match live teacher master data.';
GO

-- ============================================================================
-- BATCH 5: BACKFILLING teachers_schema.teacher.subject_department_id
-- ============================================================================
PRINT N'-- Batch 6: Backfilling subject_department_id on teachers_schema.teacher...';

UPDATE t
SET 
    t.subject_department_id = sd.subject_department_id,
    t.updated_at            = SYSUTCDATETIME()
FROM teachers_schema.teacher t
INNER JOIN management_schema.subject_department sd
    ON sd.school_id = t.school_id
   AND sd.branch_id = t.branch_id
   AND sd.subject_id = t.subject_id
WHERE t.subject_department_id IS NULL 
   OR t.subject_department_id <> sd.subject_department_id;

DECLARE @BackfilledTeachers INT = @@ROWCOUNT;
PRINT N'  ✔ Successfully updated subject_department_id on ' + CAST(@BackfilledTeachers AS NVARCHAR(10)) + N' teacher records.';
GO

-- ============================================================================
-- BATCH 6: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 7: Running validation assertions...';

-- Assertion 1: Table exists and has at least 12 departments
DECLARE @TotalDepts INT = (SELECT COUNT(*) FROM management_schema.subject_department);
IF @TotalDepts < 12
    THROW 50010, N'Assertion Failed: Less than 12 subject departments found.', 1;

-- Assertion 2: All JSON arrays pass ISJSON() = 1
IF EXISTS (
    SELECT 1 FROM management_schema.subject_department
    WHERE ISJSON(teacher_ids) <> 1
       OR ISJSON(user_ids) <> 1
       OR ISJSON(teacher_names) <> 1
)
    THROW 50011, N'Assertion Failed: Invalid JSON array detected in subject_department table.', 1;

-- Assertion 3: Verify array element length parity
IF EXISTS (
    SELECT 1 
    FROM management_schema.subject_department sd
    CROSS APPLY (SELECT COUNT(*) AS t_count FROM OPENJSON(sd.teacher_ids)) tc
    CROSS APPLY (SELECT COUNT(*) AS u_count FROM OPENJSON(sd.user_ids)) uc
    CROSS APPLY (SELECT COUNT(*) AS n_count FROM OPENJSON(sd.teacher_names)) nc
    WHERE tc.t_count <> uc.u_count OR tc.t_count <> nc.n_count
)
    THROW 50012, N'Assertion Failed: Array length mismatch in subject_department JSON columns.', 1;

-- Assertion 4: Verify 100% of active teachers with subjects are linked
DECLARE @UnassignedCount INT;
SELECT @UnassignedCount = COUNT(*)
FROM teachers_schema.teacher t
WHERE t.is_active = 1 
  AND t.subject_id IS NOT NULL 
  AND t.subject_department_id IS NULL;

IF @UnassignedCount > 0
    THROW 50013, N'Assertion Failed: Active teachers exist without subject_department_id.', 1;

PRINT N'  ✔ All verification assertions passed successfully!';
GO

-- ============================================================================
-- BATCH 7: DIAGNOSTIC SUMMARY REPORTS
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 1: ALL 12 SUBJECT DEPARTMENTS (CENTRAL & NORTH CAMPUSES)';
PRINT N'================================================================================';

SELECT 
    sd.subject_department_id,
    b.branch_name,
    s.subject_code,
    s.subject_name,
    sd.subject_department_code,
    sd.subject_department_name,
    CONCAT(hod.first_name, N' ', hod.last_name, N' (TCHR', FORMAT(hod.teacher_id, '000'), N')') AS hod_name,
    (SELECT COUNT(*) FROM teachers_schema.teacher t WHERE t.subject_department_id = sd.subject_department_id) AS enrolled_teachers_count,
    sd.teacher_ids,
    sd.user_ids,
    CASE 
        WHEN LEN(sd.teacher_names) > 55 THEN CONCAT(LEFT(sd.teacher_names, 52), N'...]')
        ELSE sd.teacher_names 
    END AS teacher_names_preview
FROM management_schema.subject_department sd
INNER JOIN management_schema.school sch ON sch.school_id = sd.school_id
INNER JOIN management_schema.branch b ON b.school_id = sd.school_id AND b.branch_id = sd.branch_id
INNER JOIN management_schema.subject s ON s.subject_id = sd.subject_id
LEFT JOIN teachers_schema.teacher hod ON hod.teacher_id = sd.hod_teacher_id
ORDER BY sd.school_id, sd.branch_id, sd.subject_id;

PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 2: EXPANDED ROSTER OF CENTRAL CAMPUS ENGLISH DEPARTMENT VIA OPENJSON';
PRINT N'================================================================================';

SELECT 
    sd.subject_department_name,
    j.teacher_index,
    j.teacher_id,
    j.user_id,
    j.teacher_name,
    t.employee_code,
    t.designation,
    t.email_address,
    CASE WHEN sd.hod_teacher_id = j.teacher_id THEN N'YES (HOD)' ELSE N'Faculty Member' END AS role_in_department
FROM management_schema.subject_department sd
CROSS APPLY (
    SELECT 
        CAST(t_ids.[key] AS INT) AS teacher_index,
        CAST(t_ids.[value] AS BIGINT) AS teacher_id,
        CAST(u_ids.[value] AS BIGINT) AS user_id,
        n_names.[value] AS teacher_name
    FROM OPENJSON(sd.teacher_ids) t_ids
    INNER JOIN OPENJSON(sd.user_ids) u_ids ON t_ids.[key] = u_ids.[key]
    INNER JOIN OPENJSON(sd.teacher_names) n_names ON t_ids.[key] = n_names.[key]
) j
LEFT JOIN teachers_schema.teacher t ON t.teacher_id = j.teacher_id
WHERE sd.subject_department_id = 1
ORDER BY j.teacher_index;
GO
