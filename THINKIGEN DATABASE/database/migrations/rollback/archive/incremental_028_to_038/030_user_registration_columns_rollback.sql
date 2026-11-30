/* Module: 030_user_registration_columns_rollback (security domain) */
/*
    Rollback:  030_user_registration_columns_rollback
    Purpose:   Reverts registration_step, registration_status, and registration_completed_at
               columns, constraints, and indexes on security_schema.users.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 030: User Registration Columns...';
PRINT N'========================================================================';

-- 1. Drop index
IF EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_users_registration' 
      AND object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Dropping index IX_users_registration...';
    DROP INDEX IX_users_registration ON security_schema.users;
END;
GO

-- 2. Drop check constraints
IF EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_step' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Dropping constraint CK_users_registration_step...';
    ALTER TABLE security_schema.users DROP CONSTRAINT CK_users_registration_step;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.check_constraints 
    WHERE name = N'CK_users_registration_status' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Dropping constraint CK_users_registration_status...';
    ALTER TABLE security_schema.users DROP CONSTRAINT CK_users_registration_status;
END;
GO

-- 3. Drop default constraints & columns
IF EXISTS (
    SELECT 1 FROM sys.default_constraints 
    WHERE name = N'DF_users_registration_step' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Dropping default constraint DF_users_registration_step...';
    ALTER TABLE security_schema.users DROP CONSTRAINT DF_users_registration_step;
END;
GO

IF COL_LENGTH(N'security_schema.users', N'registration_step') IS NOT NULL
BEGIN
    PRINT N'Dropping column registration_step...';
    ALTER TABLE security_schema.users DROP COLUMN registration_step;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.default_constraints 
    WHERE name = N'DF_users_registration_status' 
      AND parent_object_id = OBJECT_ID(N'security_schema.users')
)
BEGIN
    PRINT N'Dropping default constraint DF_users_registration_status...';
    ALTER TABLE security_schema.users DROP CONSTRAINT DF_users_registration_status;
END;
GO

IF COL_LENGTH(N'security_schema.users', N'registration_status') IS NOT NULL
BEGIN
    PRINT N'Dropping column registration_status...';
    ALTER TABLE security_schema.users DROP COLUMN registration_status;
END;
GO

IF COL_LENGTH(N'security_schema.users', N'registration_completed_at') IS NOT NULL
BEGIN
    PRINT N'Dropping column registration_completed_at...';
    ALTER TABLE security_schema.users DROP COLUMN registration_completed_at;
END;
GO

PRINT N'Rollback 030 completed successfully.';
GO
