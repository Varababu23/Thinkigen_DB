/* Module: 029_subject_department_rollback (management domain) */
/*
    Rollback:  029_subject_department_rollback
    Purpose:   Reverts management_schema.subject_department table, constraints,
               and teachers_schema.teacher.subject_department_id column and foreign key.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 029: Subject Department and Teacher Mapping...';
PRINT N'========================================================================';

-- 1. Drop index on teachers_schema.teacher
IF EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_teacher_subject_department' 
      AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    PRINT N'Dropping index IX_teacher_subject_department...';
    DROP INDEX IX_teacher_subject_department ON teachers_schema.teacher;
END;
GO

-- 2. Drop foreign key on teachers_schema.teacher
IF EXISTS (
    SELECT 1 FROM sys.foreign_keys 
    WHERE name = N'FK_teacher_subject_department' 
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    PRINT N'Dropping foreign key FK_teacher_subject_department...';
    ALTER TABLE teachers_schema.teacher 
        DROP CONSTRAINT FK_teacher_subject_department;
END;
GO

-- 3. Drop column subject_department_id on teachers_schema.teacher
IF COL_LENGTH(N'teachers_schema.teacher', N'subject_department_id') IS NOT NULL
BEGIN
    PRINT N'Dropping column subject_department_id from teachers_schema.teacher...';
    ALTER TABLE teachers_schema.teacher 
        DROP COLUMN subject_department_id;
END;
GO

-- 4. Drop table management_schema.subject_department
IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
BEGIN
    PRINT N'Dropping table management_schema.subject_department...';
    DROP TABLE management_schema.subject_department;
END;
GO

PRINT N'Rollback 029 completed successfully.';
GO
