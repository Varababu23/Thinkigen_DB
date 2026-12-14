/* ==============================================================================
   SCRIPT: 065_fix_admin_to_management_user_type.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-14

   PURPOSE:
   1. Update existing security_schema.users rows where user_type = N'ADMIN'
      to user_type = N'MANAGEMENT'.
   2. Preserve all user_ids, email_address values, management_schema.management_staff
      role_name values (e.g. SUPER_ADMIN, ADMIN_OFFICER), foreign keys, and all
      other user_types (PRINCIPAL, VICE_PRINCIPAL, TRANSPORT_MANAGER,
      TRANSPORT_STAFF, FINANCE, LIBRARIAN, TEACHER, STUDENT).
   3. Verify zero user_type = N'ADMIN' rows remain and zero orphaned MANAGEMENT
      users exist inside an atomic transaction (no extra tables created).

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Migrate security_schema.users.user_type ADMIN -> MANAGEMENT';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT PREREQUISITE CHECKS
-- ============================================================================
IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
    THROW 50001, N'Required table security_schema.users does not exist.', 1;

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
    THROW 50002, N'Required table management_schema.management_staff does not exist.', 1;
GO

-- ============================================================================
-- BATCH 2: ATOMIC UPDATE ON EXISTING security_schema.users
-- ============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE u
    SET u.user_type  = N'MANAGEMENT',
        u.updated_at = SYSUTCDATETIME()
    FROM security_schema.users u
    WHERE u.user_type = N'ADMIN';

    PRINT N'  Updated users.user_type rows (ADMIN -> MANAGEMENT): ' + CAST(@@ROWCOUNT AS NVARCHAR(10));

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- BATCH 3: POST-MIGRATION ASSERTIONS & SUMMARY
-- ============================================================================
IF EXISTS (
    SELECT 1
    FROM security_schema.users
    WHERE user_type = N'ADMIN'
)
    THROW 51030, N'Assertion Failed: Legacy user_type = ADMIN still exists in security_schema.users.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE (ms.role_name IN (N'ADMIN_OFFICER', N'HR_ADMIN', N'IT_ADMIN') AND u.user_type <> N'MANAGEMENT')
       OR (ms.role_name = N'SUPER_ADMIN' AND u.user_type NOT IN (N'MANAGEMENT', N'SUPER_ADMIN'))
)
    THROW 51031, N'Assertion Failed: management_staff administrative role has invalid user_type.', 1;

IF EXISTS (
    SELECT 1
    FROM security_schema.users u
    LEFT JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
    WHERE u.user_type = N'MANAGEMENT'
      AND ms.management_staff_id IS NULL
)
    THROW 51032, N'Assertion Failed: Orphaned MANAGEMENT user without corresponding management_staff record.', 1;

PRINT N'  ALL ADMIN -> MANAGEMENT USER_TYPE ASSERTIONS PASSED.';
PRINT N'';

SELECT
    user_type,
    COUNT(*) AS user_count
FROM security_schema.users
GROUP BY user_type
ORDER BY user_type;

SELECT
    u.user_id,
    u.email_address,
    u.user_type,
    ms.management_staff_id,
    ms.role_name,
    ms.employee_code
FROM security_schema.users u
INNER JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
WHERE u.user_type = N'MANAGEMENT'
ORDER BY u.user_id;
GO
