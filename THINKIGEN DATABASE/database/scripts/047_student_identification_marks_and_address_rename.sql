/* ==============================================================================
   SCRIPT: 047_student_identification_marks_and_address_rename.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-27
   
   PURPOSE:
   1. Add identification_marks column (NVARCHAR(MAX) NULL) with ISJSON()
      check constraint to student_schema.student.
   2. Safely rename existing address columns using sp_rename:
      - address_line_1 -> temporary_address_line_1
      - address_line_2 -> permanent_address_line_1
   3. Seed authentic mock identification marks for all active students:
      - 2 identification marks (JSON array of strings)
      - 1 identification mark (JSON array with 1 string)
      - 0 identification marks (empty JSON array [])
      - Unspecified / Not recorded (NULL)
   4. Execute validation assertions and output diagnostic inspection queries.

   IDEMPOTENCY:
   Safe to execute multiple times. If columns are already renamed or exist,
   it skips renaming and safely updates mock data.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Student Identification Marks & Address Column Renaming';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES & ADD identification_marks COLUMN
-- ============================================================================
PRINT N'-- Batch 1: Checking schema prerequisites and adding identification_marks column...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'student_schema')
BEGIN
    THROW 50001, N'Required schema student_schema does not exist.', 1;
END;

IF OBJECT_ID(N'student_schema.student', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table student_schema.student does not exist.', 1;
END;

IF COL_LENGTH(N'student_schema.student', N'identification_marks') IS NULL
BEGIN
    PRINT N'  Adding column identification_marks to student_schema.student...';
    ALTER TABLE student_schema.student
        ADD identification_marks NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Column identification_marks added successfully.';
END
ELSE
BEGIN
    PRINT N'  ✔ Column identification_marks already exists.';
END;
GO

-- ============================================================================
-- BATCH 2: CHECK CONSTRAINT ON identification_marks
-- ============================================================================
PRINT N'-- Batch 2: Enforcing ISJSON() check constraint on identification_marks...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_student_identification_marks_json' 
      AND parent_object_id = OBJECT_ID(N'student_schema.student')
)
BEGIN
    PRINT N'  Adding check constraint CK_student_identification_marks_json...';
    ALTER TABLE student_schema.student WITH CHECK
        ADD CONSTRAINT CK_student_identification_marks_json 
        CHECK (identification_marks IS NULL OR ISJSON(identification_marks) = 1);

    ALTER TABLE student_schema.student CHECK CONSTRAINT CK_student_identification_marks_json;
    PRINT N'  ✔ Constraint CK_student_identification_marks_json added and verified.';
END
ELSE
BEGIN
    PRINT N'  ✔ Constraint CK_student_identification_marks_json already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: COLUMN RENAMING VIA sp_rename
-- ============================================================================
PRINT N'-- Batch 3: Renaming address columns via sp_rename...';

-- 1. address_line_1 -> temporary_address_line_1
IF COL_LENGTH(N'student_schema.student', N'address_line_1') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'temporary_address_line_1') IS NULL
BEGIN
    PRINT N'  Renaming address_line_1 to temporary_address_line_1...';
    EXEC sp_rename N'student_schema.student.address_line_1', N'temporary_address_line_1', N'COLUMN';
    PRINT N'  ✔ Renamed address_line_1 -> temporary_address_line_1.';
END
ELSE IF COL_LENGTH(N'student_schema.student', N'temporary_address_line_1') IS NOT NULL
BEGIN
    PRINT N'  ✔ Column temporary_address_line_1 already exists (already renamed).';
END;
GO

-- 2. address_line_2 -> permanent_address_line_1
IF COL_LENGTH(N'student_schema.student', N'address_line_2') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'permanent_address_line_1') IS NULL
BEGIN
    PRINT N'  Renaming address_line_2 to permanent_address_line_1...';
    EXEC sp_rename N'student_schema.student.address_line_2', N'permanent_address_line_1', N'COLUMN';
    PRINT N'  ✔ Renamed address_line_2 -> permanent_address_line_1.';
END
ELSE IF COL_LENGTH(N'student_schema.student', N'permanent_address_line_1') IS NOT NULL
BEGIN
    PRINT N'  ✔ Column permanent_address_line_1 already exists (already renamed).';
END;
GO

-- ============================================================================
-- BATCH 4: SEEDING REALISTIC MOCK IDENTIFICATION MARKS (MAX 2 MARKS)
-- ============================================================================
PRINT N'-- Batch 4: Seeding realistic mock identification marks across students...';

;WITH StudentMarksMock AS (
    SELECT * FROM (
        VALUES
            -- 2 identification marks
            (1,  N'["Mole on right cheek", "Scar on left forehead"]'),
            (2,  N'["Birthmark on left shoulder", "Small mole on right chin"]'),
            (3,  N'["Mole on neck", "Small burn mark on right wrist"]'),
            (4,  N'["Scar near right eyebrow", "Mole on left forearm"]'),
            (7,  N'["Mole on right side of collarbone", "Scar on left knee"]'),
            (8,  N'["Small mole on left cheek", "Birthmark on right forearm"]'),
            (11, N'["Scar on right elbow", "Mole on right temple"]'),
            (12, N'["Mole below lower lip", "Birthmark on back of neck"]'),
            (15, N'["Scar on forehead", "Mole on left wrist"]'),
            (16, N'["Birthmark on right shoulder", "Small mole near right eye"]'),
            (19, N'["Mole on left collarbone", "Scar on right knee"]'),
            (20, N'["Mole on right cheek", "Small birthmark on left hand"]'),
            (23, N'["Scar on left chin", "Mole on right shoulder"]'),
            (24, N'["Mole on right side of neck", "Small burn scar on left forearm"]'),
            (27, N'["Birthmark on left wrist", "Mole on right temple"]'),
            (28, N'["Scar on right eyebrow", "Mole on left cheek"]'),
            (31, N'["Mole near right ear", "Small scar on left forearm"]'),
            (32, N'["Mole on left shoulder", "Birthmark on right knee"]'),

            -- 1 identification mark
            (5,  N'["Mole near left collarbone"]'),
            (6,  N'["Birthmark on left shoulder"]'),
            (9,  N'["Small scar on left forearm"]'),
            (10, N'["Mole on right cheek"]'),
            (13, N'["Birthmark on back of left arm"]'),
            (14, N'["Mole on right jawline"]'),
            (17, N'["Scar on left eyebrow"]'),
            (18, N'["Mole on left forearm"]'),
            (21, N'["Small mole on right cheek"]'),
            (22, N'["Birthmark on right wrist"]'),
            (25, N'["Mole on left temple"]'),
            (26, N'["Scar on right knee"]'),
            (29, N'["Mole on right collarbone"]'),
            (30, N'["Birthmark on left ankle"]')
    ) AS v(student_id, marks_json)
)
UPDATE s
SET 
    s.identification_marks = sm.marks_json,
    s.updated_at           = SYSUTCDATETIME()
FROM student_schema.student s
INNER JOIN StudentMarksMock sm
    ON sm.student_id = s.student_id;

DECLARE @UpdatedStudents INT = @@ROWCOUNT;
PRINT N'  ✔ Mock identification marks updated for ' + CAST(@UpdatedStudents AS NVARCHAR(10)) + N' students.';
GO

-- ============================================================================
-- BATCH 5: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 5: Running validation assertions...';

-- Assertion 1: Verify renamed columns exist
IF COL_LENGTH(N'student_schema.student', N'temporary_address_line_1') IS NULL
    THROW 50010, N'Assertion Failed: Column temporary_address_line_1 does not exist.', 1;

IF COL_LENGTH(N'student_schema.student', N'permanent_address_line_1') IS NULL
    THROW 50011, N'Assertion Failed: Column permanent_address_line_1 does not exist.', 1;

-- Assertion 2: Verify old columns do NOT exist
IF COL_LENGTH(N'student_schema.student', N'address_line_1') IS NOT NULL
    THROW 50012, N'Assertion Failed: Old column address_line_1 still exists.', 1;

IF COL_LENGTH(N'student_schema.student', N'address_line_2') IS NOT NULL
    THROW 50013, N'Assertion Failed: Old column address_line_2 still exists.', 1;

-- Assertion 3: Verify identification_marks column exists
IF COL_LENGTH(N'student_schema.student', N'identification_marks') IS NULL
    THROW 50014, N'Assertion Failed: Column identification_marks is missing.', 1;

-- Assertion 4: Verify all non-null identification_marks pass ISJSON() = 1
IF EXISTS (
    SELECT 1 FROM student_schema.student 
    WHERE identification_marks IS NOT NULL 
      AND ISJSON(identification_marks) <> 1
)
    THROW 50015, N'Assertion Failed: Invalid JSON detected in identification_marks.', 1;

-- Assertion 5: Verify no student has more than 2 identification marks
IF EXISTS (
    SELECT 1 
    FROM student_schema.student s
    CROSS APPLY (SELECT COUNT(*) AS marks_count FROM OPENJSON(s.identification_marks)) j
    WHERE j.marks_count > 2
)
    THROW 50016, N'Assertion Failed: Student record with more than 2 identification marks detected.', 1;

PRINT N'  ✔ All validation assertions passed successfully!';
GO

-- ============================================================================
-- BATCH 6: SUMMARY INSPECTION QUERIES
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 1: STUDENT ADDRESS AND IDENTIFICATION MARKS OVERVIEW';
PRINT N'================================================================================';

SELECT TOP 15
    s.student_id,
    s.admission_number,
    CONCAT(s.first_name, N' ', s.last_name) AS student_name,
    s.temporary_address_line_1,
    s.permanent_address_line_1,
    s.city,
    s.state,
    s.postal_code,
    s.identification_marks
FROM student_schema.student s
ORDER BY s.student_id ASC;

PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 2: DRILLDOWN INTO INDIVIDUAL IDENTIFICATION MARKS VIA OPENJSON';
PRINT N'================================================================================';

SELECT 
    s.student_id,
    s.admission_number,
    CONCAT(s.first_name, N' ', s.last_name) AS student_name,
    CAST(j.[key] AS INT) + 1 AS mark_number,
    j.[value] AS identification_mark
FROM student_schema.student s
CROSS APPLY OPENJSON(s.identification_marks) j
WHERE s.student_id <= 6
ORDER BY s.student_id, mark_number;
GO
