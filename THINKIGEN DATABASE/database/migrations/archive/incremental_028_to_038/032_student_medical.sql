/* Module migration: 032_student_medical.sql */
/*
    Migration: 032_student_medical
    Purpose:   Create student_schema.student_medical table to manage student
               clinical profiles, allergies, chronic conditions, medications,
               emergency action protocols, dietary restrictions, pediatricians,
               and health insurance verification status.

    Design notes:
    - Enforces 1:1 authoritative health profile per student via UQ_student_medical_student.
    - Check constraints validate finite clinical & administrative domains:
      blood_group, allergy_severity, alert_severity, insurance_verification_status.
    - Filtered index IX_student_medical_alert_severity accelerates high/critical
      emergency alert lookups for infirmary, classroom rosters, and cafeteria staff.
    - Includes standard Thinkigen audit fields (is_active, created_at, created_by,
      updated_at, updated_by, row_version) alongside all 19 requested medical columns.

    Rollback:
    - See database/migrations/rollback/032_student_medical_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 032: Student Medical Table...';
PRINT N'========================================================================';

-- 1. Create table student_schema.student_medical
IF OBJECT_ID(N'student_schema.student_medical', N'U') IS NULL
BEGIN
    PRINT N'Creating table student_schema.student_medical...';
    CREATE TABLE student_schema.student_medical
    (
        medical_id                     BIGINT          NOT NULL IDENTITY(1, 1),
        student_id                     BIGINT          NOT NULL,
        blood_group                    NVARCHAR(10)    NULL,
        chronic_conditions             NVARCHAR(500)   NULL,
        regular_medications            NVARCHAR(500)   NULL,
        medication_dosage              NVARCHAR(300)   NULL,
        allergies                      NVARCHAR(500)   NULL,
        allergy_severity               NVARCHAR(30)    NULL,
        reaction_symptoms              NVARCHAR(500)   NULL,
        alert_severity                 NVARCHAR(30)    NOT NULL CONSTRAINT DF_student_medical_alert_severity DEFAULT (N'NONE'),
        emergency_action_protocol      NVARCHAR(1000)  NULL,
        dietary_restrictions           NVARCHAR(500)   NULL,
        doctor_name                    NVARCHAR(150)   NULL,
        doctor_phone                   NVARCHAR(20)    NULL,
        clinic_name                    NVARCHAR(200)   NULL,
        insurance_provider             NVARCHAR(150)   NULL,
        insurance_policy_number        NVARCHAR(100)   NULL,
        insurance_verification_status  NVARCHAR(30)    NOT NULL CONSTRAINT DF_student_medical_ins_status DEFAULT (N'PENDING'),
        is_active                      BIT             NOT NULL CONSTRAINT DF_student_medical_is_active DEFAULT (1),
        created_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_student_medical_created_at DEFAULT (SYSUTCDATETIME()),
        created_by                     BIGINT          NULL,
        updated_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_student_medical_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by                     BIGINT          NULL,
        row_version                    ROWVERSION      NOT NULL,
        CONSTRAINT PK_student_medical PRIMARY KEY CLUSTERED (medical_id),
        CONSTRAINT UQ_student_medical_student UNIQUE NONCLUSTERED (student_id),
        CONSTRAINT FK_student_medical_student FOREIGN KEY (student_id) REFERENCES student_schema.student (student_id),
        CONSTRAINT FK_student_medical_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_student_medical_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT CK_student_medical_blood_group CHECK
            (blood_group IS NULL OR blood_group IN (N'A+', N'A-', N'B+', N'B-', N'AB+', N'AB-', N'O+', N'O-', N'UNKNOWN', N'NOT_SPECIFIED')),
        CONSTRAINT CK_student_medical_allergy_severity CHECK
            (allergy_severity IS NULL OR allergy_severity IN (N'MILD', N'MODERATE', N'SEVERE', N'LIFE_THREATENING')),
        CONSTRAINT CK_student_medical_alert_severity CHECK
            (alert_severity IN (N'NONE', N'LOW', N'MEDIUM', N'HIGH', N'CRITICAL')),
        CONSTRAINT CK_student_medical_insurance_status CHECK
            (insurance_verification_status IN (N'PENDING', N'VERIFIED', N'REJECTED', N'EXPIRED', N'NOT_APPLICABLE'))
    );
END;
GO

-- 2. Create filtered index for urgent emergency alert triage
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_alert_severity'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'Creating index IX_student_medical_alert_severity...';
    CREATE NONCLUSTERED INDEX IX_student_medical_alert_severity
        ON student_schema.student_medical (alert_severity)
        INCLUDE (student_id, allergies, chronic_conditions, emergency_action_protocol)
        WHERE alert_severity IN (N'HIGH', N'CRITICAL') AND is_active = 1;
END;
GO

-- 3. Create index for administrative insurance verification workflows
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_insurance_status'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'Creating index IX_student_medical_insurance_status...';
    CREATE NONCLUSTERED INDEX IX_student_medical_insurance_status
        ON student_schema.student_medical (insurance_verification_status)
        INCLUDE (student_id, insurance_provider, insurance_policy_number);
END;
GO

PRINT N'Migration 032 applied successfully.';
GO
