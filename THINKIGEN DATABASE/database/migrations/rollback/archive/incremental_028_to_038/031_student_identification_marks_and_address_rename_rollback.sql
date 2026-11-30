/* Module: 031_student_identification_marks_and_address_rename_rollback (student domain) */
/*
    Rollback:  031_student_identification_marks_and_address_rename_rollback
    Purpose:   1. Reverts temporary_address_line_1 back to address_line_1 via sp_rename.
               2. Reverts permanent_address_line_1 back to address_line_2 via sp_rename.
               3. Drops constraint CK_student_identification_marks_json.
               4. Drops column identification_marks from student_schema.student.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 031: Student Identification Marks & Address Rename...';
PRINT N'========================================================================';

-- 1. Revert temporary_address_line_1 -> address_line_1
IF COL_LENGTH(N'student_schema.student', N'temporary_address_line_1') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'address_line_1') IS NULL
BEGIN
    PRINT N'Reverting temporary_address_line_1 to address_line_1...';
    EXEC sp_rename N'student_schema.student.temporary_address_line_1', N'address_line_1', N'COLUMN';
END;
GO

-- 2. Revert permanent_address_line_1 -> address_line_2
IF COL_LENGTH(N'student_schema.student', N'permanent_address_line_1') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'address_line_2') IS NULL
BEGIN
    PRINT N'Reverting permanent_address_line_1 to address_line_2...';
    EXEC sp_rename N'student_schema.student.permanent_address_line_1', N'address_line_2', N'COLUMN';
END;
GO

-- 3. Drop check constraint
IF EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_student_identification_marks_json' 
      AND parent_object_id = OBJECT_ID(N'student_schema.student')
)
BEGIN
    PRINT N'Dropping constraint CK_student_identification_marks_json...';
    ALTER TABLE student_schema.student DROP CONSTRAINT CK_student_identification_marks_json;
END;
GO

-- 4. Drop identification_marks column
IF COL_LENGTH(N'student_schema.student', N'identification_marks') IS NOT NULL
BEGIN
    PRINT N'Dropping column identification_marks...';
    ALTER TABLE student_schema.student DROP COLUMN identification_marks;
END;
GO

PRINT N'Rollback 031 completed successfully.';
GO
