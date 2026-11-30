/* Module: 033_teacher_subject_assignment_dates_rollback (teachers domain) */
/*
    Rollback:  033_teacher_subject_assignment_dates_rollback
    Purpose:   Reverts changes made by migration 033:
               - Drops index IX_teacher_subject_assignment_dates.
               - Drops filtered unique index UX_teacher_subject_assignment_active_scope.
               - Recreates unconditional unique constraint UQ_teacher_subject_assignment_scope.
               - Drops check constraint CK_teacher_subject_assignment_dates.
               - Drops default constraint DF_teacher_subject_assignment_effective_from.
               - Drops columns effective_to and effective_from.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 033: Teacher Subject Assignment Dates...';
PRINT N'========================================================================';

-- 1. Drop index IX_teacher_subject_assignment_dates
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_dates'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping index IX_teacher_subject_assignment_dates...';
    DROP INDEX IX_teacher_subject_assignment_dates ON teachers_schema.teacher_subject_assignment;
END;
GO

-- 2. Drop filtered index UX_teacher_subject_assignment_active_scope
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping filtered index UX_teacher_subject_assignment_active_scope...';
    DROP INDEX UX_teacher_subject_assignment_active_scope ON teachers_schema.teacher_subject_assignment;
END;
GO

-- 3. Recreate UQ_teacher_subject_assignment_scope
IF NOT EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_teacher_subject_assignment_scope'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Recreating constraint UQ_teacher_subject_assignment_scope...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD CONSTRAINT UQ_teacher_subject_assignment_scope UNIQUE NONCLUSTERED
        (school_id, branch_id, academic_year_id, class_id, section_id, subject_id);
END;
GO

-- 4. Drop check constraint CK_teacher_subject_assignment_dates
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_subject_assignment_dates'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping constraint CK_teacher_subject_assignment_dates...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP CONSTRAINT CK_teacher_subject_assignment_dates;
END;
GO

-- 5. Drop default constraint DF_teacher_subject_assignment_effective_from
IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_teacher_subject_assignment_effective_from'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping constraint DF_teacher_subject_assignment_effective_from...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP CONSTRAINT DF_teacher_subject_assignment_effective_from;
END;
GO

-- 6. Drop column effective_to
IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NOT NULL
BEGIN
    PRINT N'Dropping column effective_to...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP COLUMN effective_to;
END;
GO

-- 7. Drop column effective_from
IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NOT NULL
BEGIN
    PRINT N'Dropping column effective_from...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP COLUMN effective_from;
END;
GO

PRINT N'Rollback 033 completed successfully.';
GO
