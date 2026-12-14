/* ==============================================================================
   SCRIPT: 066_fix_department_roles_based_on_users.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-14

   PURPOSE:
   1. Align management_schema.department.role values on existing branch
      departments with security_schema.users.user_type:
      - General Administration (role = N'ADMIN')     -> N'MANAGEMENT'
      - Transportation         (role = N'TRANSPORT') -> N'TRANSPORT_MANAGER, TRANSPORT_STAFF'
   2. Preserve Information Technology (S{school_id}-IT, branch_id IS NULL,
      role = N'SUPER_ADMIN'), all branch IDs, department codes, foreign keys,
      and all other departments (ACADEMIC, FINANCE, LIBRARIAN, TEACHER, STUDENT).
   3. Verify alignment inside an atomic transaction (no extra tables created).

   PREREQUISITE:
   Execute 064_fix_transport_user_types.sql and 065_fix_admin_to_management_user_type.sql
   first so security_schema.users.user_type is already updated.

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Align management_schema.department.role with users.user_type';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT CHECKS
-- ============================================================================
IF OBJECT_ID(N'management_schema.department', N'U') IS NULL
    THROW 50001, N'Required table management_schema.department does not exist.', 1;

IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
    THROW 50002, N'Required table security_schema.users does not exist.', 1;
GO

-- ============================================================================
-- BATCH 2: ATOMIC UPDATE ON EXISTING management_schema.department
-- ============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- 2.1 General Administration: ADMIN -> MANAGEMENT
    UPDATE d
    SET d.role       = N'MANAGEMENT',
        d.updated_at = SYSUTCDATETIME()
    FROM management_schema.department d
    WHERE d.role = N'ADMIN'
       OR (d.role_department_name = N'General Administration' AND d.role <> N'MANAGEMENT');

    PRINT N'  Updated General Administration department role rows (ADMIN -> MANAGEMENT): '
        + CAST(@@ROWCOUNT AS NVARCHAR(10));

    -- 2.2 Transportation: TRANSPORT -> TRANSPORT_MANAGER, TRANSPORT_STAFF
    UPDATE d
    SET d.role       = N'TRANSPORT_MANAGER, TRANSPORT_STAFF',
        d.updated_at = SYSUTCDATETIME()
    FROM management_schema.department d
    WHERE d.role = N'TRANSPORT'
       OR (d.role_department_name = N'Transportation' AND d.role <> N'TRANSPORT_MANAGER, TRANSPORT_STAFF');

    PRINT N'  Updated Transportation department role rows (TRANSPORT -> TRANSPORT_MANAGER, TRANSPORT_STAFF): '
        + CAST(@@ROWCOUNT AS NVARCHAR(10));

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
    FROM management_schema.department
    WHERE role IN (N'ADMIN', N'TRANSPORT')
)
    THROW 51040, N'Assertion Failed: Legacy department role ADMIN or TRANSPORT still exists in management_schema.department.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.department
    WHERE role_department_name = N'General Administration'
      AND role <> N'MANAGEMENT'
)
    THROW 51041, N'Assertion Failed: General Administration department must have role = MANAGEMENT.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.department
    WHERE role_department_name = N'Transportation'
      AND role <> N'TRANSPORT_MANAGER, TRANSPORT_STAFF'
)
    THROW 51042, N'Assertion Failed: Transportation department must have role = TRANSPORT_MANAGER, TRANSPORT_STAFF.', 1;

PRINT N'  ALL DEPARTMENT ROLE ASSERTIONS PASSED.';
PRINT N'';

SELECT
    d.role_department_id,
    d.school_id,
    d.branch_id,
    d.role_department_code,
    d.role_department_name,
    d.role AS department_role
FROM management_schema.department d
ORDER BY d.school_id, ISNULL(d.branch_id, 0), d.role_department_id;
GO
