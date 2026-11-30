/* Module: 032_student_medical_rollback (student domain) */
/*
    Rollback:  032_student_medical_rollback
    Purpose:   1. Drops indexes IX_student_medical_alert_severity and IX_student_medical_insurance_status.
               2. Drops table student_schema.student_medical.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 032: Student Medical Table...';
PRINT N'========================================================================';

-- 1. Drop indexes if exist
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_alert_severity'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'Dropping index IX_student_medical_alert_severity...';
    DROP INDEX IX_student_medical_alert_severity ON student_schema.student_medical;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_insurance_status'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'Dropping index IX_student_medical_insurance_status...';
    DROP INDEX IX_student_medical_insurance_status ON student_schema.student_medical;
END;
GO

-- 2. Drop student_schema.student_medical table
IF OBJECT_ID(N'student_schema.student_medical', N'U') IS NOT NULL
BEGIN
    PRINT N'Dropping table student_schema.student_medical...';
    DROP TABLE student_schema.student_medical;
END;
GO

PRINT N'Rollback 032 completed successfully.';
GO
