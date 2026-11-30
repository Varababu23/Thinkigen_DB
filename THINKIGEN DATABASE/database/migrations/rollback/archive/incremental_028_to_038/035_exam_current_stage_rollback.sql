/* Module: 035_exam_current_stage_rollback (management domain) */
/*
    Rollback:  035_exam_current_stage_rollback
    Purpose:   Reverts changes made by migration 035:
               - Drops view management_schema.vw_exam_stage_details.
               - Drops index IX_exam_academic_stage.
               - Drops check constraint CK_exam_current_stage.
               - Drops default constraint DF_exam_stage_updated_at.
               - Drops default constraint DF_exam_current_stage.
               - Drops columns stage_updated_at and current_stage.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 035: Exam Current Stage Tracking...';
PRINT N'========================================================================';

-- 1. Drop diagnostic view
IF OBJECT_ID(N'management_schema.vw_exam_stage_details', N'V') IS NOT NULL
BEGIN
    PRINT N'Dropping view management_schema.vw_exam_stage_details...';
    DROP VIEW management_schema.vw_exam_stage_details;
END;
GO

-- 2. Drop index IX_exam_academic_stage
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Dropping index IX_exam_academic_stage...';
    DROP INDEX IX_exam_academic_stage ON management_schema.exam;
END;
GO

-- 3. Drop check constraint CK_exam_current_stage
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Dropping constraint CK_exam_current_stage...';
    ALTER TABLE management_schema.exam
        DROP CONSTRAINT CK_exam_current_stage;
END;
GO

-- 4. Drop default constraints
IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_exam_stage_updated_at'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Dropping constraint DF_exam_stage_updated_at...';
    ALTER TABLE management_schema.exam
        DROP CONSTRAINT DF_exam_stage_updated_at;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    PRINT N'Dropping constraint DF_exam_current_stage...';
    ALTER TABLE management_schema.exam
        DROP CONSTRAINT DF_exam_current_stage;
END;
GO

-- 5. Drop column stage_updated_at
IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NOT NULL
BEGIN
    PRINT N'Dropping column stage_updated_at...';
    ALTER TABLE management_schema.exam
        DROP COLUMN stage_updated_at;
END;
GO

-- 6. Drop column current_stage
IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NOT NULL
BEGIN
    PRINT N'Dropping column current_stage...';
    ALTER TABLE management_schema.exam
        DROP COLUMN current_stage;
END;
GO

PRINT N'Rollback 035 completed successfully.';
GO
