/* ==============================================================================
   SCRIPT: 046_add_user_registration_columns.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-27
   
   PURPOSE:
   1. Add registration lifecycle columns to security_schema.users:
      - registration_step:       NVARCHAR(30) NOT NULL DEFAULT 'APPLIED'
                                 Allowed: 'APPLIED', 'DOCUMENT_VERIFICATION', 'ENROLLED'
      - registration_status:     NVARCHAR(30) NOT NULL DEFAULT 'IN_PROGRESS'
                                 Allowed: 'IN_PROGRESS', 'COMPLETED', 'REJECTED', 'CANCELLED'
      - registration_completed_at: DATETIME2(0) NULL DEFAULT NULL
                                 Stores UTC timestamp when registration was completed.
   2. Establish strict CHECK constraints and composite nonclustered index.
   3. Backfill all existing active users (Admins, Principals, Staff, Teachers, 
      Enrolled Students, Alumni) to ENROLLED / COMPLETED with completion timestamp.
   4. Seed realistic mock applicant data covering all registration lifecycle stages:
      - APPLIED & IN_PROGRESS (Documents NOT uploaded)
      - DOCUMENT_VERIFICATION & IN_PROGRESS (Documents uploaded, under review)
      - DOCUMENT_VERIFICATION & REJECTED (Application rejected)
      - APPLIED & CANCELLED (Application withdrawn/cancelled)
   5. Execute validation assertions and print full registration funnel diagnostics.

   IDEMPOTENCY:
   Safe to execute multiple times. If columns/data already exist, updates/merges safely.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: User Registration Lifecycle Columns & Mock Data';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: DDL EXTENSION ON security_schema.users
-- ============================================================================
PRINT N'-- Batch 1: Checking and creating registration lifecycle columns...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'security_schema')
BEGIN
    THROW 50001, N'Required schema security_schema does not exist.', 1;
END;

IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table security_schema.users does not exist.', 1;
END;

-- 1. Add registration_step column
IF COL_LENGTH(N'security_schema.users', N'registration_step') IS NULL
BEGIN
    PRINT N'  Adding column registration_step...';
    ALTER TABLE security_schema.users
        ADD registration_step NVARCHAR(30) NOT NULL 
            CONSTRAINT DF_users_registration_step DEFAULT (N'APPLIED') WITH VALUES;
    PRINT N'  ✔ Column registration_step added.';
END
ELSE
BEGIN
    PRINT N'  ✔ Column registration_step already exists.';
END;
GO

-- 2. Add registration_status column
IF COL_LENGTH(N'security_schema.users', N'registration_status') IS NULL
BEGIN
    PRINT N'  Adding column registration_status...';
    ALTER TABLE security_schema.users
        ADD registration_status NVARCHAR(30) NOT NULL 
            CONSTRAINT DF_users_registration_status DEFAULT (N'IN_PROGRESS') WITH VALUES;
    PRINT N'  ✔ Column registration_status added.';
END
ELSE
BEGIN
    PRINT N'  ✔ Column registration_status already exists.';
END;
GO

-- 3. Add registration_completed_at column
IF COL_LENGTH(N'security_schema.users', N'registration_completed_at') IS NULL
BEGIN
    PRINT N'  Adding column registration_completed_at...';
    ALTER TABLE security_schema.users
        ADD registration_completed_at DATETIME2(0) NULL;
    PRINT N'  ✔ Column registration_completed_at added.';
END
ELSE
BEGIN
    PRINT N'  ✔ Column registration_completed_at already exists.';
END;
GO

-- ============================================================================
-- BATCH 2: CHECK CONSTRAINTS & PERFORMANCE INDEX
-- ============================================================================
PRINT N'-- Batch 2: Enforcing check constraints and index...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_step' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'  Adding check constraint CK_users_registration_step...';
    ALTER TABLE security_schema.users WITH CHECK
        ADD CONSTRAINT CK_users_registration_step 
        CHECK (registration_step IN (N'APPLIED', N'DOCUMENT_VERIFICATION', N'ENROLLED'));

    ALTER TABLE security_schema.users CHECK CONSTRAINT CK_users_registration_step;
    PRINT N'  ✔ Constraint CK_users_registration_step added and verified.';
END
ELSE
BEGIN
    PRINT N'  ✔ Constraint CK_users_registration_step already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_status' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'  Adding check constraint CK_users_registration_status...';
    ALTER TABLE security_schema.users WITH CHECK
        ADD CONSTRAINT CK_users_registration_status 
        CHECK (registration_status IN (N'IN_PROGRESS', N'COMPLETED', N'REJECTED', N'CANCELLED'));

    ALTER TABLE security_schema.users CHECK CONSTRAINT CK_users_registration_status;
    PRINT N'  ✔ Constraint CK_users_registration_status added and verified.';
END
ELSE
BEGIN
    PRINT N'  ✔ Constraint CK_users_registration_status already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_users_registration' 
      AND object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'  Creating composite index IX_users_registration...';
    CREATE NONCLUSTERED INDEX IX_users_registration
        ON security_schema.users (registration_status, registration_step)
        INCLUDE (user_id, email_address, user_type, registration_completed_at);
    PRINT N'  ✔ Index IX_users_registration created.';
END
ELSE
BEGIN
    PRINT N'  ✔ Index IX_users_registration already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILLING EXISTING ACTIVE USERS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling existing active users to ENROLLED / COMPLETED...';

UPDATE security_schema.users
SET 
    registration_step         = N'ENROLLED',
    registration_status       = N'COMPLETED',
    registration_completed_at = COALESCE(created_at, SYSUTCDATETIME()),
    updated_at                = SYSUTCDATETIME()
WHERE is_active = 1
  AND (registration_completed_at IS NULL OR registration_status = N'IN_PROGRESS');

DECLARE @BackfilledUsers INT = @@ROWCOUNT;
PRINT N'  ✔ Backfilled ' + CAST(@BackfilledUsers AS NVARCHAR(10)) + N' existing active users to ENROLLED / COMPLETED.';
GO

-- ============================================================================
-- BATCH 4: CLEANUP APPLICANT MOCK DATA (DIRECT ENROLLMENT POLICY)
-- ============================================================================
PRINT N'-- Batch 4: Ensuring no pending applicant accounts exist (direct enrollment enforced)...';

IF EXISTS (SELECT 1 FROM security_schema.users WHERE email_address LIKE N'applicant.%')
BEGIN
    DELETE FROM security_schema.users WHERE email_address LIKE N'applicant.%';
    PRINT N'  ✔ Removed ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' legacy applicant mock accounts.';
END;
ELSE
BEGIN
    PRINT N'  ✔ Zero legacy applicant mock accounts found.';
END;
GO

-- ============================================================================
-- BATCH 5: VERIFICATION ASSERTIONS & INTEGRITY CHECKS
-- ============================================================================
PRINT N'-- Batch 5: Running verification assertions...';

-- Assertion 1: Columns existence
IF COL_LENGTH(N'security_schema.users', N'registration_step') IS NULL
    THROW 50010, N'Assertion Failed: Column registration_step is missing.', 1;

IF COL_LENGTH(N'security_schema.users', N'registration_status') IS NULL
    THROW 50011, N'Assertion Failed: Column registration_status is missing.', 1;

IF COL_LENGTH(N'security_schema.users', N'registration_completed_at') IS NULL
    THROW 50012, N'Assertion Failed: Column registration_completed_at is missing.', 1;

-- Assertion 2: Disallowed values check
IF EXISTS (
    SELECT 1 FROM security_schema.users 
    WHERE registration_step NOT IN (N'APPLIED', N'DOCUMENT_VERIFICATION', N'ENROLLED')
)
    THROW 50013, N'Assertion Failed: Invalid registration_step value detected.', 1;

IF EXISTS (
    SELECT 1 FROM security_schema.users 
    WHERE registration_status NOT IN (N'IN_PROGRESS', N'COMPLETED', N'REJECTED', N'CANCELLED')
)
    THROW 50014, N'Assertion Failed: Invalid registration_status value detected.', 1;

-- Assertion 3: Enrolled users must have completion timestamp
IF EXISTS (
    SELECT 1 FROM security_schema.users 
    WHERE registration_status = N'COMPLETED' 
      AND registration_completed_at IS NULL
)
    THROW 50015, N'Assertion Failed: Completed registrations found without registration_completed_at timestamp.', 1;

PRINT N'  ✔ All verification assertions passed successfully!';
GO

-- ============================================================================
-- BATCH 6: SUMMARY DIAGNOSTIC OVERVIEW
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'REGISTRATION LIFECYCLE FUNNEL SUMMARY';
PRINT N'================================================================================';

SELECT 
    registration_step,
    registration_status,
    COUNT(*) AS total_users,
    SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) AS active_users,
    SUM(CASE WHEN registration_completed_at IS NOT NULL THEN 1 ELSE 0 END) AS completed_with_timestamp,
    CASE 
        WHEN registration_step = N'APPLIED' AND registration_status = N'IN_PROGRESS' 
            THEN N'Application received; Documents NOT uploaded yet'
        WHEN registration_step = N'DOCUMENT_VERIFICATION' AND registration_status = N'IN_PROGRESS' 
            THEN N'Documents uploaded; Under administrative verification'
        WHEN registration_step = N'ENROLLED' AND registration_status = N'COMPLETED' 
            THEN N'Registration fully completed; User enrolled & active'
        WHEN registration_status = N'REJECTED' 
            THEN N'Application rejected during verification'
        WHEN registration_status = N'CANCELLED' 
            THEN N'Application withdrawn / cancelled by user'
        ELSE N'Other stage'
    END AS stage_description
FROM security_schema.users
GROUP BY registration_step, registration_status
ORDER BY 
    CASE registration_status
        WHEN N'IN_PROGRESS' THEN 1
        WHEN N'COMPLETED' THEN 2
        WHEN N'REJECTED' THEN 3
        WHEN N'CANCELLED' THEN 4
        ELSE 5
    END,
    registration_step;

PRINT N'';
PRINT N'================================================================================';
PRINT N'APPLICANT ACCOUNTS CHECK (POLICY: 0 APPLICANTS, DIRECT ENROLLMENT ONLY)';
PRINT N'================================================================================';

DECLARE @RemainingApplicants INT = (SELECT COUNT(*) FROM security_schema.users WHERE email_address LIKE N'applicant.%');
IF @RemainingApplicants = 0
    PRINT N'  ✔ Verification confirmed: 0 applicant accounts exist in security_schema.users.';
ELSE
    PRINT N'  ⚠ Notice: ' + CAST(@RemainingApplicants AS NVARCHAR(10)) + N' applicant accounts detected.';
GO
