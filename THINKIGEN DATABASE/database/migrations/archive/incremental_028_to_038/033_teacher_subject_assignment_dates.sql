/* Module migration: 033_teacher_subject_assignment_dates.sql */
/*
    Migration: 033_teacher_subject_assignment_dates
    Purpose:   Add effective_from and effective_to date tracking to
               teachers_schema.teacher_subject_assignment for the
               "Class/Section - Assign Subject Teacher" screen.

    Design notes:
    - effective_from: DATE NOT NULL (defaulted to SYSUTCDATETIME() as DATE).
    - effective_to:   DATE NULL (nullable for ongoing assignments or specified for term/handover end).
    - CK_teacher_subject_assignment_dates ensures effective_to IS NULL OR effective_to >= effective_from.
    - Drops UQ_teacher_subject_assignment_scope and creates UX_teacher_subject_assignment_active_scope
      filtered WHERE is_active = 1, supporting assignment handover history while guaranteeing
      at most one active teacher per subject per section at any time.
    - IX_teacher_subject_assignment_dates provides fast lookups for class/section subject teacher queries.
    - Safe idempotent backfill pulls academic year bounds (start_date, end_date) from management_schema.academic_year.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 033: Teacher Subject Assignment Effective Dates...';
PRINT N'========================================================================';

-- 1. Add column effective_from (nullable initially for safe backfill)
IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NULL
BEGIN
    PRINT N'Adding column effective_from to teachers_schema.teacher_subject_assignment...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD effective_from DATE NULL;
END;
GO

-- 2. Add column effective_to
IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NULL
BEGIN
    PRINT N'Adding column effective_to to teachers_schema.teacher_subject_assignment...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD effective_to DATE NULL;
END;
GO

-- 3. Backfill existing assignment records with academic year boundaries
IF EXISTS (
    SELECT 1 FROM teachers_schema.teacher_subject_assignment
    WHERE effective_from IS NULL
)
BEGIN
    PRINT N'Backfilling effective_from and effective_to from academic year dates...';
    UPDATE tsa
    SET tsa.effective_from = COALESCE(ay.start_date, CAST(tsa.created_at AS DATE)),
        tsa.effective_to   = ay.end_date
    FROM teachers_schema.teacher_subject_assignment tsa
    LEFT JOIN management_schema.academic_year ay
        ON ay.school_id = tsa.school_id
       AND ay.academic_year_id = tsa.academic_year_id
    WHERE tsa.effective_from IS NULL;
END;
GO

-- 4. Apply DEFAULT constraint and make effective_from NOT NULL
IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_teacher_subject_assignment_effective_from'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Adding default constraint DF_teacher_subject_assignment_effective_from...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ADD CONSTRAINT DF_teacher_subject_assignment_effective_from DEFAULT (CAST(SYSUTCDATETIME() AS DATE)) FOR effective_from;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
      AND name = N'effective_from'
      AND is_nullable = 1
)
BEGIN
    PRINT N'Altering effective_from to NOT NULL...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        ALTER COLUMN effective_from DATE NOT NULL;
END;
GO

-- 5. Add check constraint for valid date progression
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_subject_assignment_dates'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Adding constraint CK_teacher_subject_assignment_dates...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        WITH CHECK ADD CONSTRAINT CK_teacher_subject_assignment_dates
        CHECK (effective_to IS NULL OR effective_to >= effective_from);
END;
GO

-- 6. Transition from unconditional UNIQUE constraint to filtered active unique index
IF EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_teacher_subject_assignment_scope'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Dropping legacy UQ_teacher_subject_assignment_scope...';
    ALTER TABLE teachers_schema.teacher_subject_assignment
        DROP CONSTRAINT UQ_teacher_subject_assignment_scope;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Creating filtered unique index UX_teacher_subject_assignment_active_scope...';
    CREATE UNIQUE NONCLUSTERED INDEX UX_teacher_subject_assignment_active_scope
        ON teachers_schema.teacher_subject_assignment
        (school_id, branch_id, academic_year_id, class_id, section_id, subject_id)
        WHERE is_active = 1;
END;
GO

-- 7. Add index for class/section subject teacher query optimization
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_dates'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    PRINT N'Creating index IX_teacher_subject_assignment_dates...';
    CREATE NONCLUSTERED INDEX IX_teacher_subject_assignment_dates
        ON teachers_schema.teacher_subject_assignment
        (class_id, section_id, subject_id, effective_from, effective_to)
        INCLUDE (teacher_id, is_active);
END;
GO

PRINT N'Migration 033 completed successfully.';
GO
