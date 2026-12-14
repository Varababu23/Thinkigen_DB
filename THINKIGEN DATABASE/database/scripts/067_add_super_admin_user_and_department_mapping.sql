/* ==============================================================================
   SCRIPT: 067_add_super_admin_user_and_department_mapping.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-14

   PURPOSE:
   1. Add new mock Super Admin login data into security_schema.users
      (email_address = N'sup_1222@schoolname.edu', user_type = N'SUPER_ADMIN').
   2. Map that login to management_schema.department where role = N'SUPER_ADMIN'
      (Information Technology, S{school_id}-IT, branch_id = NULL) via
      management_schema.management_staff (role_name = N'SUPER_ADMIN',
      employee_code = N'SUP-0001').
   3. Preserve existing users 1..2 (MANAGEMENT) and all other rows.

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Add SUPER_ADMIN user login & map to department (role = SUPER_ADMIN)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT CHECKS & RESOLVE SUPER_ADMIN DEPARTMENT
-- ============================================================================
IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
    THROW 50001, N'Required table security_schema.users does not exist.', 1;

IF OBJECT_ID(N'management_schema.department', N'U') IS NULL
    THROW 50002, N'Required table management_schema.department does not exist.', 1;

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
    THROW 50003, N'Required table management_schema.management_staff does not exist.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM management_schema.department
    WHERE role = N'SUPER_ADMIN' AND is_active = 1
)
    THROW 50004, N'No active management_schema.department row found with role = SUPER_ADMIN.', 1;
GO

-- ============================================================================
-- BATCH 2: INSERT SUPER_ADMIN USER & MAP VIA management_staff
-- ============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @SuperAdminDeptId   BIGINT;
    DECLARE @SuperAdminSchoolId BIGINT;
    DECLARE @SuperAdminBranchId BIGINT;
    DECLARE @SuperAdminDeptName NVARCHAR(150);
    DECLARE @SuperAdminUserId   BIGINT;
    DECLARE @CreatedByUserId    BIGINT = (SELECT TOP 1 user_id FROM security_schema.users ORDER BY user_id ASC);

    SELECT TOP 1
        @SuperAdminDeptId   = d.role_department_id,
        @SuperAdminSchoolId = d.school_id,
        @SuperAdminBranchId = d.branch_id,
        @SuperAdminDeptName = d.role_department_name
    FROM management_schema.department d
    WHERE d.role = N'SUPER_ADMIN'
      AND d.is_active = 1
    ORDER BY d.school_id ASC, d.role_department_id ASC;

    -- 2.1 Insert / verify Super Admin login in security_schema.users
    SELECT @SuperAdminUserId = user_id
    FROM security_schema.users
    WHERE email_address = N'sup_1222@schoolname.edu';

    IF @SuperAdminUserId IS NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM security_schema.users WHERE user_id = 22)
        BEGIN
            SET IDENTITY_INSERT security_schema.users ON;
            INSERT INTO security_schema.users
            (
                user_id, email_address, user_type, is_active,
                password_hash, password_plain_dev, password_set_at,
                failed_login_count, locked_until, last_login_at,
                registration_step, registration_status, registration_completed_at,
                created_by
            )
            VALUES
            (
                22, N'sup_1222@schoolname.edu', N'SUPER_ADMIN', 1,
                NULL, N'Test@12345', '2026-04-01T08:00:00',
                0, NULL, NULL,
                N'ENROLLED', N'COMPLETED', '2026-04-01T08:00:00',
                @CreatedByUserId
            );
            SET IDENTITY_INSERT security_schema.users OFF;
            SET @SuperAdminUserId = 22;
        END
        ELSE
        BEGIN
            INSERT INTO security_schema.users
            (
                email_address, user_type, is_active,
                password_hash, password_plain_dev, password_set_at,
                failed_login_count, locked_until, last_login_at,
                registration_step, registration_status, registration_completed_at,
                created_by
            )
            VALUES
            (
                N'sup_1222@schoolname.edu', N'SUPER_ADMIN', 1,
                NULL, N'Test@12345', '2026-04-01T08:00:00',
                0, NULL, NULL,
                N'ENROLLED', N'COMPLETED', '2026-04-01T08:00:00',
                @CreatedByUserId
            );
            SET @SuperAdminUserId = SCOPE_IDENTITY();
        END;

        PRINT N'  Inserted new SUPER_ADMIN user in security_schema.users (user_id = '
            + CAST(@SuperAdminUserId AS NVARCHAR(20)) + N').';
    END
    ELSE
    BEGIN
        UPDATE security_schema.users
        SET user_type  = N'SUPER_ADMIN',
            is_active  = 1,
            updated_at = SYSUTCDATETIME()
        WHERE user_id = @SuperAdminUserId
          AND (user_type <> N'SUPER_ADMIN' OR is_active <> 1);

        PRINT N'  SUPER_ADMIN user already exists (user_id = '
            + CAST(@SuperAdminUserId AS NVARCHAR(20)) + N').';
    END;

    -- 2.2 Map SUPER_ADMIN user to management_schema.department (role = N'SUPER_ADMIN')
    IF NOT EXISTS (
        SELECT 1
        FROM management_schema.management_staff
        WHERE user_id = @SuperAdminUserId
    )
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM management_schema.management_staff WHERE management_staff_id = 14)
        BEGIN
            SET IDENTITY_INSERT management_schema.management_staff ON;
            INSERT INTO management_schema.management_staff
            (
                management_staff_id, user_id, school_id, branch_id, role_department_id,
                role_name, employee_code, first_name, middle_name, last_name,
                designation, department, email_address, mobile_number, emergency_contact,
                gender, date_of_joining, qualification, office_room_number,
                status, is_active, created_by
            )
            VALUES
            (
                14, @SuperAdminUserId, @SuperAdminSchoolId, @SuperAdminBranchId, @SuperAdminDeptId,
                N'SUPER_ADMIN', N'SUP-0001', N'Vikramaditya', NULL, N'Chakravarthy',
                N'Trust Super Administrator', @SuperAdminDeptName, N'sup_1222@schoolname.edu',
                N'+91 98450 11022', N'+91 98450 11922', N'MALE', '2017-04-01',
                N'M.Tech, MBA (Systems Management)', N'Trust Executive Suite EX-01',
                N'ACTIVE', 1, @CreatedByUserId
            );
            SET IDENTITY_INSERT management_schema.management_staff OFF;
        END
        ELSE
        BEGIN
            INSERT INTO management_schema.management_staff
            (
                user_id, school_id, branch_id, role_department_id,
                role_name, employee_code, first_name, middle_name, last_name,
                designation, department, email_address, mobile_number, emergency_contact,
                gender, date_of_joining, qualification, office_room_number,
                status, is_active, created_by
            )
            VALUES
            (
                @SuperAdminUserId, @SuperAdminSchoolId, @SuperAdminBranchId, @SuperAdminDeptId,
                N'SUPER_ADMIN', N'SUP-0001', N'Vikramaditya', NULL, N'Chakravarthy',
                N'Trust Super Administrator', @SuperAdminDeptName, N'sup_1222@schoolname.edu',
                N'+91 98450 11022', N'+91 98450 11922', N'MALE', '2017-04-01',
                N'M.Tech, MBA (Systems Management)', N'Trust Executive Suite EX-01',
                N'ACTIVE', 1, @CreatedByUserId
            );
        END;

        PRINT N'  Mapped SUPER_ADMIN user to management_schema.department (role_department_id = '
            + CAST(@SuperAdminDeptId AS NVARCHAR(20)) + N').';
    END
    ELSE
    BEGIN
        UPDATE management_schema.management_staff
        SET school_id          = @SuperAdminSchoolId,
            branch_id          = @SuperAdminBranchId,
            role_department_id = @SuperAdminDeptId,
            role_name          = N'SUPER_ADMIN',
            department         = @SuperAdminDeptName,
            email_address      = N'sup_1222@schoolname.edu',
            status             = N'ACTIVE',
            is_active          = 1,
            updated_at         = SYSUTCDATETIME()
        WHERE user_id = @SuperAdminUserId;

        PRINT N'  Updated existing management_staff mapping for SUPER_ADMIN user.';
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- BATCH 3: VERIFICATION & JOINED MAPPING OUTPUT
-- ============================================================================
IF NOT EXISTS (
    SELECT 1
    FROM security_schema.users u
    INNER JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
    INNER JOIN management_schema.department d ON d.role_department_id = ms.role_department_id
    WHERE u.email_address = N'sup_1222@schoolname.edu'
      AND u.user_type = N'SUPER_ADMIN'
      AND ms.role_name = N'SUPER_ADMIN'
      AND d.role = N'SUPER_ADMIN'
)
    THROW 51050, N'Assertion Failed: sup_1222@schoolname.edu is not mapped to department role = SUPER_ADMIN.', 1;

SELECT
    u.user_id,
    u.email_address,
    u.user_type,
    u.password_plain_dev,
    ms.management_staff_id,
    ms.employee_code,
    ms.role_name,
    d.role_department_id,
    d.role_department_code,
    d.role_department_name,
    d.role AS department_role,
    d.school_id,
    d.branch_id
FROM security_schema.users u
INNER JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
INNER JOIN management_schema.department d ON d.role_department_id = ms.role_department_id
WHERE u.user_type = N'SUPER_ADMIN'
ORDER BY u.user_id;
GO
