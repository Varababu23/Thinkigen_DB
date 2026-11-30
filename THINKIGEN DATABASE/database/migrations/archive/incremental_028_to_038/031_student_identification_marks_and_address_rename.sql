/* Module migration: 031_student_identification_marks_and_address_rename.sql */
/*
    Migration: 031_student_identification_marks_and_address_rename
    Purpose:   1. Add identification_marks column (NVARCHAR(MAX) NULL) with ISJSON()
                  constraint to student_schema.student to store up to two marks.
               2. Rename address_line_1 -> temporary_address_line_1 using sp_rename.
               3. Rename address_line_2 -> permanent_address_line_1 using sp_rename.
    
    Design notes:
    - identification_marks: NVARCHAR(MAX) NULL
      * Stores up to 2 student identification marks in JSON format: e.g. ["Mole on right cheek", "Scar on forehead"]
      * Check constraint: CHECK (identification_marks IS NULL OR ISJSON(identification_marks) = 1)
      * Maximum of 2 entries enforced at the application / FastAPI schema layer.
    - Column Renaming:
      * address_line_1 -> temporary_address_line_1
      * address_line_2 -> permanent_address_line_1
      * Preserves existing data, nullability, constraints, and all other address fields.

    Rollback:
    - See database/migrations/rollback/031_student_identification_marks_and_address_rename_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 031: Student Identification Marks & Address Rename...';
PRINT N'========================================================================';

-- 1. Add identification_marks column
IF COL_LENGTH(N'student_schema.student', N'identification_marks') IS NULL
BEGIN
    PRINT N'Adding column identification_marks to student_schema.student...';
    ALTER TABLE student_schema.student
        ADD identification_marks NVARCHAR(MAX) NULL;
END;
GO

-- 2. Add ISJSON() check constraint
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_student_identification_marks_json' 
      AND parent_object_id = OBJECT_ID(N'student_schema.student')
)
BEGIN
    PRINT N'Adding check constraint CK_student_identification_marks_json...';
    ALTER TABLE student_schema.student WITH CHECK
        ADD CONSTRAINT CK_student_identification_marks_json 
        CHECK (identification_marks IS NULL OR ISJSON(identification_marks) = 1);

    ALTER TABLE student_schema.student CHECK CONSTRAINT CK_student_identification_marks_json;
END;
GO

-- 3. Rename address_line_1 -> temporary_address_line_1
IF COL_LENGTH(N'student_schema.student', N'address_line_1') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'temporary_address_line_1') IS NULL
BEGIN
    PRINT N'Renaming address_line_1 to temporary_address_line_1...';
    EXEC sp_rename N'student_schema.student.address_line_1', N'temporary_address_line_1', N'COLUMN';
END;
GO

-- 4. Rename address_line_2 -> permanent_address_line_1
IF COL_LENGTH(N'student_schema.student', N'address_line_2') IS NOT NULL 
   AND COL_LENGTH(N'student_schema.student', N'permanent_address_line_1') IS NULL
BEGIN
    PRINT N'Renaming address_line_2 to permanent_address_line_1...';
    EXEC sp_rename N'student_schema.student.address_line_2', N'permanent_address_line_1', N'COLUMN';
END;
GO

PRINT N'Migration 031 applied successfully.';
GO
