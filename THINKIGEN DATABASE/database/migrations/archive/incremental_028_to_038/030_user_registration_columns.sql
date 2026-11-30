/* Module migration: 030_user_registration_columns.sql */
/*
    Migration: 030_user_registration_columns
    Purpose:   Add registration stage, status, and completion timestamp to security_schema.users.
    
    Design notes:
    - registration_step:       NVARCHAR(30) NOT NULL DEFAULT 'APPLIED'
                               Allowed: 'APPLIED', 'DOCUMENT_VERIFICATION', 'ENROLLED'
    - registration_status:     NVARCHAR(30) NOT NULL DEFAULT 'IN_PROGRESS'
                               Allowed: 'IN_PROGRESS', 'COMPLETED', 'REJECTED', 'CANCELLED'
    - registration_completed_at: DATETIME2(0) NULL DEFAULT NULL
                               Stores UTC timestamp when registration was completed.
    - Index:                   IX_users_registration on (registration_status, registration_step)
    - Backfill:                Existing active users (is_active = 1) are backfilled to
                               ENROLLED / COMPLETED with registration_completed_at = created_at.

    Rollback:
    - See database/migrations/rollback/030_user_registration_columns_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 030: User Registration Columns...';
PRINT N'========================================================================';

-- 1. Add registration_step column
IF COL_LENGTH(N'security_schema.users', N'registration_step') IS NULL
BEGIN
    PRINT N'Adding column registration_step to security_schema.users...';
    ALTER TABLE security_schema.users
        ADD registration_step NVARCHAR(30) NOT NULL 
            CONSTRAINT DF_users_registration_step DEFAULT (N'APPLIED') WITH VALUES;
END;
GO

-- 2. Add registration_status column
IF COL_LENGTH(N'security_schema.users', N'registration_status') IS NULL
BEGIN
    PRINT N'Adding column registration_status to security_schema.users...';
    ALTER TABLE security_schema.users
        ADD registration_status NVARCHAR(30) NOT NULL 
            CONSTRAINT DF_users_registration_status DEFAULT (N'IN_PROGRESS') WITH VALUES;
END;
GO

-- 3. Add registration_completed_at column
IF COL_LENGTH(N'security_schema.users', N'registration_completed_at') IS NULL
BEGIN
    PRINT N'Adding column registration_completed_at to security_schema.users...';
    ALTER TABLE security_schema.users
        ADD registration_completed_at DATETIME2(0) NULL;
END;
GO

-- 4. Check constraints
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_step' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Adding check constraint CK_users_registration_step...';
    ALTER TABLE security_schema.users WITH CHECK
        ADD CONSTRAINT CK_users_registration_step 
        CHECK (registration_step IN (N'APPLIED', N'DOCUMENT_VERIFICATION', N'ENROLLED'));

    ALTER TABLE security_schema.users CHECK CONSTRAINT CK_users_registration_step;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_status' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Adding check constraint CK_users_registration_status...';
    ALTER TABLE security_schema.users WITH CHECK
        ADD CONSTRAINT CK_users_registration_status 
        CHECK (registration_status IN (N'IN_PROGRESS', N'COMPLETED', N'REJECTED', N'CANCELLED'));

    ALTER TABLE security_schema.users CHECK CONSTRAINT CK_users_registration_status;
END;
GO

-- 5. Nonclustered Index
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_users_registration' 
      AND object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Creating index IX_users_registration...';
    CREATE NONCLUSTERED INDEX IX_users_registration
        ON security_schema.users (registration_status, registration_step)
        INCLUDE (user_id, email_address, user_type, registration_completed_at);
END;
GO

-- 6. Backfill existing active users to COMPLETED / ENROLLED
PRINT N'Backfilling existing active users to ENROLLED / COMPLETED...';
UPDATE security_schema.users
SET 
    registration_step = N'ENROLLED',
    registration_status = N'COMPLETED',
    registration_completed_at = COALESCE(created_at, SYSUTCDATETIME()),
    updated_at = SYSUTCDATETIME()
WHERE is_active = 1
  AND registration_status = N'IN_PROGRESS'
  AND registration_completed_at IS NULL;

PRINT N'Migration 030 applied successfully.';
GO
