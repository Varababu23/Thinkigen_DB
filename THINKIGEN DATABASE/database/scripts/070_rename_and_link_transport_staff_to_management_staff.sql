/* =============================================================================
   Migration / Upgrade Script: 070_rename_and_link_transport_staff_to_management_staff.sql
   Target Database           : Thinkigen (SQL Server / SSMS)
   Purpose                   :
     1. Extend management_schema.management_staff (CK_management_staff_role) to
        allow N'TRANSPORT_STAFF' so operational transport staff (Drivers &
        Attendants) share the canonical management_staff master registry.
     2. Ensure every row in transport_schema.staff has a matching master row
        in management_schema.management_staff (matched by user_id when present,
        or inserted with N'TRANSPORT_STAFF' otherwise).
     3. Replace transport_schema.staff.staff_id (IDENTITY) with non-IDENTITY
        management_staff_id BIGINT NOT NULL referencing
        management_schema.management_staff (management_staff_id).
     4. Remap child FK references in transport_schema.trip (driver_id ->
        management_staff_id via FK_trip_driver).
     5. Recreate PK_transport_staff, UQ_transport_staff_role,
        UQ_transport_staff_scope, FK_transport_staff_management_staff, and
        FK_trip_driver, and run post-migration verification checks.
   Notes                     :
     - Safe & idempotent: can be re-run without duplicating rows or failing.
     - Dynamic SQL (sp_executesql) prevents SSMS batch compile-time Msg 207/1911
       when switching between legacy staff_id and management_staff_id.
     - Master table in management_schema is management_schema.management_staff.
   ============================================================================= */

USE [Thinkigen];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: 070 Rename transport_schema.staff.staff_id -> management_staff_id';
PRINT N'Target Database : ' + DB_NAME();
PRINT N'UTC Timestamp   : ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

/* -------------------------------------------------------------------------- */
/* BATCH 1: Pre-flight checks & extend CK_management_staff_role               */
/* -------------------------------------------------------------------------- */
IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
    THROW 50001, N'Required table management_schema.management_staff does not exist.', 1;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NULL
    THROW 50002, N'Required table transport_schema.staff does not exist.', 1;

IF OBJECT_ID(N'transport_schema.trip', N'U') IS NULL
    THROW 50003, N'Required table transport_schema.trip does not exist.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1
        FROM sys.check_constraints
        WHERE name = N'CK_management_staff_role'
          AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
          AND definition NOT LIKE N'%TRANSPORT_STAFF%'
    )
    BEGIN
        ALTER TABLE management_schema.management_staff
            DROP CONSTRAINT CK_management_staff_role;

        ALTER TABLE management_schema.management_staff
            ADD CONSTRAINT CK_management_staff_role CHECK
            (role_name IN (
                N'SUPER_ADMIN',
                N'CHAIRMAN',
                N'DIRECTOR',
                N'TRUSTEE',
                N'PRINCIPAL',
                N'VICE_PRINCIPAL',
                N'BRANCH_HEAD',
                N'ACADEMIC_COORDINATOR',
                N'EXAM_CONTROLLER',
                N'ADMISSION_COUNSELOR',
                N'ADMIN_OFFICER',
                N'GRIEVANCE_OFFICER',
                N'FINANCE_OFFICER',
                N'HR_ADMIN',
                N'LIBRARIAN',
                N'TRANSPORT_MANAGER',
                N'TRANSPORT_STAFF',
                N'SPORTS_OFFICER',
                N'FACILITIES_MANAGER',
                N'IT_ADMIN'
            ));

        PRINT N'Updated CK_management_staff_role to allow N''TRANSPORT_STAFF''.';
    END
    ELSE IF NOT EXISTS (
        SELECT 1
        FROM sys.check_constraints
        WHERE name = N'CK_management_staff_role'
          AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
    )
    BEGIN
        ALTER TABLE management_schema.management_staff
            ADD CONSTRAINT CK_management_staff_role CHECK
            (role_name IN (
                N'SUPER_ADMIN',
                N'CHAIRMAN',
                N'DIRECTOR',
                N'TRUSTEE',
                N'PRINCIPAL',
                N'VICE_PRINCIPAL',
                N'BRANCH_HEAD',
                N'ACADEMIC_COORDINATOR',
                N'EXAM_CONTROLLER',
                N'ADMISSION_COUNSELOR',
                N'ADMIN_OFFICER',
                N'GRIEVANCE_OFFICER',
                N'FINANCE_OFFICER',
                N'HR_ADMIN',
                N'LIBRARIAN',
                N'TRANSPORT_MANAGER',
                N'TRANSPORT_STAFF',
                N'SPORTS_OFFICER',
                N'FACILITIES_MANAGER',
                N'IT_ADMIN'
            ));

        PRINT N'Created CK_management_staff_role with N''TRANSPORT_STAFF''.';
    END
    ELSE
    BEGIN
        PRINT N'CK_management_staff_role already includes N''TRANSPORT_STAFF''.';
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

/* -------------------------------------------------------------------------- */
/* BATCH 2: Migrate transport_schema.staff.staff_id -> management_staff_id    */
/* -------------------------------------------------------------------------- */
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Ensure department.role metadata reflects TRANSPORT_STAFF if Transportation rows exist
    IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
    BEGIN
        UPDATE management_schema.department
        SET role = N'TRANSPORT_MANAGER, TRANSPORT_STAFF'
        WHERE role_department_name = N'Transportation'
          AND role = N'TRANSPORT_MANAGER';
    END;

    IF COL_LENGTH(N'transport_schema.staff', N'staff_id') IS NOT NULL
    BEGIN
        PRINT N'Migrating transport_schema.staff from legacy staff_id (IDENTITY) to management_staff_id...';

        -- 2.1 Ensure every transport_schema.staff row has a corresponding management_staff row
        CREATE TABLE #StaffIdMap
        (
            old_staff_id        BIGINT NOT NULL PRIMARY KEY,
            management_staff_id BIGINT NOT NULL UNIQUE
        );

        EXEC sp_executesql N'
            MERGE management_schema.management_staff AS tgt
            USING (
                SELECT
                    ts.staff_id,
                    ts.user_id,
                    ts.school_id,
                    ts.branch_id,
                    ts.role_department_id,
                    ts.staff_name,
                    ts.staff_type,
                    ts.mobile_number,
                    ts.status,
                    ts.is_active,
                    ts.created_by,
                    u.email_address,
                    CASE
                        WHEN CHARINDEX(N'' '', LTRIM(RTRIM(ts.staff_name))) > 0
                            THEN LEFT(LTRIM(RTRIM(ts.staff_name)), CHARINDEX(N'' '', LTRIM(RTRIM(ts.staff_name))) - 1)
                        ELSE LTRIM(RTRIM(ts.staff_name))
                    END AS first_name,
                    CASE
                        WHEN CHARINDEX(N'' '', LTRIM(RTRIM(ts.staff_name))) > 0
                            THEN LTRIM(SUBSTRING(LTRIM(RTRIM(ts.staff_name)), CHARINDEX(N'' '', LTRIM(RTRIM(ts.staff_name))) + 1, 100))
                        ELSE NULL
                    END AS last_name,
                    CASE
                        WHEN NOT EXISTS (
                            SELECT 1
                            FROM management_schema.management_staff ex
                            WHERE ex.school_id = ts.school_id
                              AND ex.employee_code = CONCAT(N''TRN-'', RIGHT(CONCAT(N''0000'', ts.staff_id + 1), 4))
                        )
                        THEN CONCAT(N''TRN-'', RIGHT(CONCAT(N''0000'', ts.staff_id + 1), 4))
                        ELSE CONCAT(N''TRN-MIG-'', ts.staff_id)
                    END AS gen_employee_code
                FROM transport_schema.staff ts
                LEFT JOIN security_schema.users u
                    ON u.user_id = ts.user_id
            ) AS src
            ON (src.user_id IS NOT NULL AND tgt.user_id = src.user_id)
            WHEN MATCHED THEN
                UPDATE SET
                    tgt.role_name = CASE
                        WHEN tgt.role_name IN (N''TRANSPORT_MANAGER'', N''TRANSPORT_STAFF'') THEN tgt.role_name
                        ELSE N''TRANSPORT_STAFF''
                    END,
                    tgt.role_department_id = src.role_department_id,
                    tgt.updated_at         = SYSUTCDATETIME()
            WHEN NOT MATCHED THEN
                INSERT (
                    user_id,
                    school_id,
                    branch_id,
                    role_department_id,
                    role_name,
                    employee_code,
                    first_name,
                    middle_name,
                    last_name,
                    designation,
                    department,
                    email_address,
                    mobile_number,
                    status,
                    is_active,
                    created_by
                )
                VALUES (
                    src.user_id,
                    src.school_id,
                    src.branch_id,
                    src.role_department_id,
                    N''TRANSPORT_STAFF'',
                    src.gen_employee_code,
                    src.first_name,
                    NULL,
                    src.last_name,
                    CASE
                        WHEN src.staff_type = N''DRIVER'' THEN N''School Bus Driver''
                        ELSE N''Bus Attendant''
                    END,
                    N''Transportation'',
                    src.email_address,
                    src.mobile_number,
                    src.status,
                    src.is_active,
                    src.created_by
                )
            OUTPUT src.staff_id, inserted.management_staff_id
            INTO #StaffIdMap (old_staff_id, management_staff_id);

            PRINT CONCAT(N''Mapped '', @@ROWCOUNT, N'' transport staff row(s) to management_schema.management_staff.'');
        ';

        -- 2.2 Add management_staff_id column and populate it via #StaffIdMap
        IF COL_LENGTH(N'transport_schema.staff', N'management_staff_id') IS NULL
        BEGIN
            ALTER TABLE transport_schema.staff
                ADD management_staff_id BIGINT NULL;
        END;

        EXEC sp_executesql N'
            UPDATE ts
            SET ts.management_staff_id = m.management_staff_id
            FROM transport_schema.staff ts
            INNER JOIN #StaffIdMap m
                ON m.old_staff_id = ts.staff_id;

            IF EXISTS (SELECT 1 FROM transport_schema.staff WHERE management_staff_id IS NULL)
                THROW 50004, N''Failed to populate management_staff_id for one or more transport_schema.staff rows.'', 1;
        ';

        -- 2.3 Drop child FK from transport_schema.trip before remapping driver_id
        IF EXISTS (
            SELECT 1
            FROM sys.foreign_keys
            WHERE name = N'FK_trip_driver'
              AND parent_object_id = OBJECT_ID(N'transport_schema.trip')
        )
        BEGIN
            ALTER TABLE transport_schema.trip
                DROP CONSTRAINT FK_trip_driver;
        END;

        UPDATE t
        SET t.driver_id = m.management_staff_id
        FROM transport_schema.trip t
        INNER JOIN #StaffIdMap m
            ON m.old_staff_id = t.driver_id;

        PRINT CONCAT(N'Remapped ', @@ROWCOUNT, N' transport_schema.trip row(s) to new driver_id (management_staff_id).');

        -- 2.4 Drop constraints/indexes on transport_schema.staff referencing staff_id
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE name = N'UQ_transport_staff_role'
              AND object_id = OBJECT_ID(N'transport_schema.staff')
        )
        BEGIN
            IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = N'UQ_transport_staff_role' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
                ALTER TABLE transport_schema.staff DROP CONSTRAINT UQ_transport_staff_role;
            ELSE
                DROP INDEX UQ_transport_staff_role ON transport_schema.staff;
        END;

        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE name = N'UQ_transport_staff_scope'
              AND object_id = OBJECT_ID(N'transport_schema.staff')
        )
        BEGIN
            IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = N'UQ_transport_staff_scope' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
                ALTER TABLE transport_schema.staff DROP CONSTRAINT UQ_transport_staff_scope;
            ELSE
                DROP INDEX UQ_transport_staff_scope ON transport_schema.staff;
        END;

        IF EXISTS (
            SELECT 1 FROM sys.key_constraints
            WHERE name = N'PK_transport_staff'
              AND parent_object_id = OBJECT_ID(N'transport_schema.staff')
        )
        BEGIN
            ALTER TABLE transport_schema.staff DROP CONSTRAINT PK_transport_staff;
        END;

        -- 2.5 Drop legacy IDENTITY column staff_id and enforce NOT NULL on management_staff_id
        ALTER TABLE transport_schema.staff
            DROP COLUMN staff_id;

        EXEC sp_executesql N'
            ALTER TABLE transport_schema.staff
                ALTER COLUMN management_staff_id BIGINT NOT NULL;
        ';

        PRINT N'Replaced transport_schema.staff.staff_id with management_staff_id (NOT NULL).';
    END
    ELSE
    BEGIN
        PRINT N'transport_schema.staff.staff_id already removed; verifying keys and foreign keys...';
    END;

    -- 2.6 Ensure PK, unique constraints, and FKs exist on management_staff_id
    IF NOT EXISTS (
        SELECT 1 FROM sys.key_constraints
        WHERE name = N'PK_transport_staff'
          AND parent_object_id = OBJECT_ID(N'transport_schema.staff')
    )
    BEGIN
        EXEC sp_executesql N'
            ALTER TABLE transport_schema.staff
                ADD CONSTRAINT PK_transport_staff PRIMARY KEY CLUSTERED (management_staff_id);
        ';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = N'UQ_transport_staff_role'
          AND object_id = OBJECT_ID(N'transport_schema.staff')
    )
    BEGIN
        EXEC sp_executesql N'
            ALTER TABLE transport_schema.staff
                ADD CONSTRAINT UQ_transport_staff_role UNIQUE NONCLUSTERED (management_staff_id, staff_type);
        ';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = N'UQ_transport_staff_scope'
          AND object_id = OBJECT_ID(N'transport_schema.staff')
    )
    BEGIN
        EXEC sp_executesql N'
            ALTER TABLE transport_schema.staff
                ADD CONSTRAINT UQ_transport_staff_scope UNIQUE NONCLUSTERED (school_id, branch_id, management_staff_id);
        ';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_transport_staff_management_staff'
          AND parent_object_id = OBJECT_ID(N'transport_schema.staff')
    )
    BEGIN
        EXEC sp_executesql N'
            ALTER TABLE transport_schema.staff WITH CHECK
                ADD CONSTRAINT FK_transport_staff_management_staff
                FOREIGN KEY (management_staff_id)
                REFERENCES management_schema.management_staff (management_staff_id);

            ALTER TABLE transport_schema.staff
                CHECK CONSTRAINT FK_transport_staff_management_staff;
        ';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_trip_driver'
          AND parent_object_id = OBJECT_ID(N'transport_schema.trip')
    )
    BEGIN
        EXEC sp_executesql N'
            ALTER TABLE transport_schema.trip WITH CHECK
                ADD CONSTRAINT FK_trip_driver
                FOREIGN KEY (driver_id, driver_type_enforcer)
                REFERENCES transport_schema.staff (management_staff_id, staff_type);

            ALTER TABLE transport_schema.trip
                CHECK CONSTRAINT FK_trip_driver;
        ';
    END;

    COMMIT TRANSACTION;
    PRINT N'Migration 070 committed successfully.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

/* -------------------------------------------------------------------------- */
/* BATCH 3: Verification                                                      */
/* -------------------------------------------------------------------------- */
SELECT
    ts.management_staff_id,
    ms.employee_code,
    ms.role_name,
    ts.staff_name,
    ts.staff_type,
    ts.user_id,
    ts.school_id,
    ts.branch_id,
    ts.role_department_id
FROM transport_schema.staff ts
INNER JOIN management_schema.management_staff ms
    ON ms.management_staff_id = ts.management_staff_id
ORDER BY ts.management_staff_id;

SELECT
    t.trip_id,
    t.driver_id AS mapped_management_staff_id,
    ts.staff_name,
    ts.staff_type,
    t.status
FROM transport_schema.trip t
INNER JOIN transport_schema.staff ts
    ON ts.management_staff_id = t.driver_id
ORDER BY t.trip_id;
GO
