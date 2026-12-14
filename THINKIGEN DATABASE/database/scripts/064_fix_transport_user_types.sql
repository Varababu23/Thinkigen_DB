/* ==============================================================================
   SCRIPT: 064_fix_transport_user_types.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-10

   PURPOSE:
   1. Correct security_schema.users.user_type classification for transport personnel:
      - Transport Manager and transport superiors (management_schema.management_staff
        with role_name = N'TRANSPORT_MANAGER' or department = N'Transportation')
        -> user_type = N'TRANSPORT_MANAGER'
      - Operational Drivers and Attendants (transport_schema.staff with
        staff_type IN (N'DRIVER', N'ATTENDANT'))
        -> user_type = N'TRANSPORT_STAFF'
   2. Preserve all unrelated user_types (MANAGEMENT, PRINCIPAL, VICE_PRINCIPAL, FINANCE,
      LIBRARIAN, TEACHER, STUDENT, etc.), user_ids, and foreign keys.
   3. Verify zero legacy N'TRANSPORT' rows, zero mismatched staff associations, and
      zero orphaned records inside an atomic transaction (no extra tables created).

   PREREQUISITE:
   Execute 063_fix_management_and_transport_staff_classification.sql first so no
   user_id overlaps between management_schema.management_staff and transport_schema.staff.

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Align security_schema.users.user_type (TRANSPORT_MANAGER / TRANSPORT_STAFF)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT PREREQUISITE & OVERLAP CHECKS
-- ============================================================================
PRINT N'-- Batch 1: Running pre-flight checks...';

IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
    THROW 50001, N'Required table security_schema.users does not exist.', 1;

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
    THROW 50002, N'Required table management_schema.management_staff does not exist.', 1;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NULL
    THROW 50003, N'Required table transport_schema.staff does not exist.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN transport_schema.staff ts ON ts.user_id = ms.user_id
    WHERE ms.user_id IS NOT NULL
)
    THROW 50004, N'Cross-table user_id overlap detected between management_staff and transport_schema.staff. Run 063_fix_management_and_transport_staff_classification.sql first.', 1;

PRINT N'  Pre-flight checks passed.';
GO

-- ============================================================================
-- BATCH 2: SET-BASED USER_TYPE REMEDIATION ON EXISTING security_schema.users
-- ============================================================================
PRINT N'-- Batch 2: Updating transport user_types in security_schema.users...';

BEGIN TRY
    BEGIN TRANSACTION;

    -- 2.1 Update Transport Managers / transport superiors in management_staff -> TRANSPORT_MANAGER
    UPDATE u
    SET u.user_type  = N'TRANSPORT_MANAGER',
        u.updated_at = SYSUTCDATETIME()
    FROM security_schema.users u
    INNER JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
    WHERE (ms.role_name = N'TRANSPORT_MANAGER' OR ms.department = N'Transportation')
      AND u.user_type <> N'TRANSPORT_MANAGER';

    PRINT N'  Updated Transport Manager user_type rows: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));

    -- 2.2 Update operational Drivers and Attendants in transport_schema.staff -> TRANSPORT_STAFF
    UPDATE u
    SET u.user_type  = N'TRANSPORT_STAFF',
        u.updated_at = SYSUTCDATETIME()
    FROM security_schema.users u
    INNER JOIN transport_schema.staff ts ON ts.user_id = u.user_id
    WHERE ts.staff_type IN (N'DRIVER', N'ATTENDANT')
      AND u.user_type <> N'TRANSPORT_STAFF';

    PRINT N'  Updated Transport Staff (Driver/Attendant) user_type rows: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- BATCH 3: POST-MIGRATION ASSERTIONS & SUMMARY REPORT
-- ============================================================================
PRINT N'-- Batch 3: Running user_type classification assertions...';

-- 1. All management_staff Transport Managers must have user_type = N'TRANSPORT_MANAGER'
IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE (ms.role_name = N'TRANSPORT_MANAGER' OR ms.department = N'Transportation')
      AND u.user_type <> N'TRANSPORT_MANAGER'
)
    THROW 51020, N'Assertion Failed: management_staff transport manager has user_type <> TRANSPORT_MANAGER.', 1;

-- 2. All transport_schema.staff Drivers and Attendants must have user_type = N'TRANSPORT_STAFF'
IF EXISTS (
    SELECT 1
    FROM transport_schema.staff ts
    INNER JOIN security_schema.users u ON u.user_id = ts.user_id
    WHERE ts.staff_type IN (N'DRIVER', N'ATTENDANT')
      AND u.user_type <> N'TRANSPORT_STAFF'
)
    THROW 51021, N'Assertion Failed: transport_schema.staff Driver/Attendant has user_type <> TRANSPORT_STAFF.', 1;

-- 3. Zero users remaining with generic legacy user_type = N'TRANSPORT'
IF EXISTS (
    SELECT 1
    FROM security_schema.users
    WHERE user_type = N'TRANSPORT'
)
    THROW 51022, N'Assertion Failed: Legacy user_type = TRANSPORT still exists in security_schema.users.', 1;

-- 4. Zero orphaned TRANSPORT_MANAGER or TRANSPORT_STAFF users
IF EXISTS (
    SELECT 1
    FROM security_schema.users u
    LEFT JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
    LEFT JOIN transport_schema.staff ts ON ts.user_id = u.user_id
    WHERE (u.user_type = N'TRANSPORT_MANAGER' AND ms.management_staff_id IS NULL)
       OR (u.user_type = N'TRANSPORT_STAFF' AND ts.staff_id IS NULL)
)
    THROW 51023, N'Assertion Failed: Orphaned TRANSPORT_MANAGER or TRANSPORT_STAFF user without corresponding domain record.', 1;

PRINT N'  ALL USER_TYPE CLASSIFICATION ASSERTIONS PASSED.';
PRINT N'';
PRINT N'=== USER TYPE DISTRIBUTION SUMMARY ===';

SELECT
    user_type,
    COUNT(*) AS user_count
FROM security_schema.users
GROUP BY user_type
ORDER BY user_type;

PRINT N'=== TRANSPORT USER CLASSIFICATION MAPPING ===';

SELECT
    u.user_id,
    u.email_address,
    u.user_type,
    CASE
        WHEN ms.management_staff_id IS NOT NULL THEN N'management_schema.management_staff'
        WHEN ts.staff_id IS NOT NULL THEN N'transport_schema.staff'
        ELSE N'UNMAPPED'
    END AS associated_table,
    COALESCE(ms.role_name, ts.staff_type) AS staff_role
FROM security_schema.users u
LEFT JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
LEFT JOIN transport_schema.staff ts ON ts.user_id = u.user_id
WHERE u.user_type IN (N'TRANSPORT_MANAGER', N'TRANSPORT_STAFF')
ORDER BY u.user_id;

PRINT N'================================================================================';
PRINT N'Script 064 completed successfully.';
PRINT N'================================================================================';
GO
