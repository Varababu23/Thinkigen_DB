/* ==============================================================================
   SCRIPT: 063_fix_management_and_transport_staff_classification.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-10

   PURPOSE:
   1. Safely separate Management Staff and Transport Staff classifications:
      - Management Staff (management_schema.management_staff): Transport Manager
        and other transport supervisory/managerial roles (e.g., TRANSPORT_MANAGER).
      - Transport Staff (transport_schema.staff): Operational Drivers and Attenders
        (staff_type IN ('DRIVER', 'ATTENDANT')).
   2. Remove any misclassified Driver/Attendant user_id mappings from
      management_schema.management_staff (preserving all valid TRANSPORT_MANAGER
      and non-transport management records and primary keys).
   3. Enforce 1:1 non-NULL user_id uniqueness on transport_schema.staff via
      filtered unique index UQ_transport_staff_user_id.
   4. Validate zero cross-table user_id overlap, zero duplicate user_ids, and
      zero orphaned references, then output diagnostic classification reports.

   ROLLBACK:
   Wrapped in an atomic transaction (XACT_ABORT ON) so any validation failure
   automatically rolls back all modifications without creating extra tables.

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Fix Management Staff vs Transport Staff Classification & User Mapping';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT PREREQUISITE & DUPLICATE CHECKS
-- ============================================================================
PRINT N'-- Batch 1: Running pre-flight checks...';

IF OBJECT_ID(N'security_schema.users', N'U') IS NULL
    THROW 50001, N'Required table security_schema.users does not exist.', 1;

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
    THROW 50002, N'Required table management_schema.management_staff does not exist.', 1;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NULL
    THROW 50003, N'Required table transport_schema.staff does not exist.', 1;

IF EXISTS (
    SELECT user_id
    FROM transport_schema.staff
    WHERE user_id IS NOT NULL
    GROUP BY user_id
    HAVING COUNT(*) > 1
)
BEGIN
    SELECT user_id, COUNT(*) AS duplicate_count
    FROM transport_schema.staff
    WHERE user_id IS NOT NULL
    GROUP BY user_id
    HAVING COUNT(*) > 1;

    THROW 50004, N'Duplicate non-NULL user_id rows detected in transport_schema.staff. Resolve duplicates before applying UQ_transport_staff_user_id.', 1;
END;

PRINT N'  Pre-flight checks passed.';
GO

-- ============================================================================
-- BATCH 2: CLEANUP OF MISCLASSIFIED RECORDS IN EXISTING TABLES
-- ============================================================================
PRINT N'-- Batch 2: Removing Driver/Attendant user mappings from management_staff...';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Remove only the overlapping Driver/Attendant user_id rows from management_staff
    DELETE ms
    FROM management_schema.management_staff ms
    INNER JOIN transport_schema.staff ts
        ON ts.user_id = ms.user_id
    WHERE ms.user_id IS NOT NULL
      AND ts.staff_type IN (N'DRIVER', N'ATTENDANT');

    PRINT N'  Removed misclassified Driver/Attendant user mappings from management_staff: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));

    -- Enforce filtered unique index on transport_schema.staff(user_id)
    IF NOT EXISTS (
        SELECT 1
        FROM sys.indexes
        WHERE name = N'UQ_transport_staff_user_id'
          AND object_id = OBJECT_ID(N'transport_schema.staff')
    )
    BEGIN
        CREATE UNIQUE NONCLUSTERED INDEX UQ_transport_staff_user_id
            ON transport_schema.staff (user_id)
            WHERE user_id IS NOT NULL;
        PRINT N'  Created filtered unique index UQ_transport_staff_user_id on transport_schema.staff(user_id).';
    END
    ELSE
    BEGIN
        PRINT N'  Filtered unique index UQ_transport_staff_user_id already exists.';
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
-- BATCH 3: POST-MIGRATION ASSERTIONS & CLASSIFICATION REPORT
-- ============================================================================
PRINT N'-- Batch 3: Running classification and integrity assertions...';

-- 1. Zero user_id overlap between management_staff and transport_schema.staff
IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN transport_schema.staff ts ON ts.user_id = ms.user_id
    WHERE ms.user_id IS NOT NULL
)
    THROW 51010, N'Assertion Failed: Overlapping user_id detected between management_schema.management_staff and transport_schema.staff.', 1;

-- 2. Zero duplicate user_ids in management_staff or transport_schema.staff
IF EXISTS (
    SELECT user_id FROM management_schema.management_staff WHERE user_id IS NOT NULL GROUP BY user_id HAVING COUNT(*) > 1
)
    THROW 51011, N'Assertion Failed: Duplicate user_id detected in management_schema.management_staff.', 1;

IF EXISTS (
    SELECT user_id FROM transport_schema.staff WHERE user_id IS NOT NULL GROUP BY user_id HAVING COUNT(*) > 1
)
    THROW 51012, N'Assertion Failed: Duplicate user_id detected in transport_schema.staff.', 1;

-- 3. Zero orphaned user references in transport_schema.staff
IF EXISTS (
    SELECT 1
    FROM transport_schema.staff ts
    LEFT JOIN security_schema.users u ON u.user_id = ts.user_id
    WHERE ts.user_id IS NOT NULL AND u.user_id IS NULL
)
    THROW 51013, N'Assertion Failed: Orphaned user_id found in transport_schema.staff.', 1;

-- 4. Verify UQ_transport_staff_user_id exists
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'UQ_transport_staff_user_id'
      AND object_id = OBJECT_ID(N'transport_schema.staff')
)
    THROW 51014, N'Assertion Failed: UQ_transport_staff_user_id index missing on transport_schema.staff.', 1;

PRINT N'  ALL CLASSIFICATION & INTEGRITY ASSERTIONS PASSED.';
PRINT N'';
PRINT N'=== TRANSPORT MANAGEMENT STAFF (management_schema.management_staff) ===';

SELECT
    ms.management_staff_id,
    ms.user_id,
    ms.school_id,
    ms.branch_id,
    ms.role_name,
    ms.employee_code,
    CONCAT(ms.first_name, N' ', ISNULL(ms.middle_name + N' ', N''), ms.last_name) AS full_name,
    ms.designation,
    ms.email_address,
    ms.status
FROM management_schema.management_staff ms
WHERE ms.role_name = N'TRANSPORT_MANAGER'
   OR ms.department = N'Transportation'
ORDER BY ms.user_id;

PRINT N'=== OPERATIONAL TRANSPORT STAFF (transport_schema.staff) ===';

SELECT
    ts.staff_id,
    ts.user_id,
    ts.school_id,
    ts.branch_id,
    ts.role_department_id,
    ts.staff_name,
    ts.staff_type,
    u.email_address,
    ts.status
FROM transport_schema.staff ts
LEFT JOIN security_schema.users u ON u.user_id = ts.user_id
ORDER BY ts.staff_id;

PRINT N'================================================================================';
PRINT N'Script 063 completed successfully.';
PRINT N'================================================================================';
GO
