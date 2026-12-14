/* ==============================================================================
   SCRIPT: 060_create_and_link_department_master.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-12-08

   PURPOSE:
   1. Create single master table management_schema.department supporting multi-school
      and branch-isolated departments (branch_id NULL for Trust-wide SUPER_ADMIN;
      branch_id NOT NULL for every campus branch), with primary key role_department_id.
   2. Enforce unique role_department_id, school-unique role_department_code (S{school_id}-IT,
      B{branch_id}-ADM, ACAD, TRN, FIN, LIB, TCH, STU), branch-unique
      role_department_name, and composite scope keys (school_id, role_department_id) and
      (school_id, branch_id, role_department_id).
   3. Dynamically seed isolated department rows for EVERY existing school and branch.
   4. Add role_department_id (BIGINT NOT NULL) and composite branch-scoped foreign keys to:
      - management_schema.management_staff (keeps department NVARCHAR(100) synced)
      - teachers_schema.teacher            (keeps subject_department_id intact)
      - student_schema.student
      - transport_schema.staff
   5. Backfill all existing mock/live records deterministically with perfect ID &
      (school_id, branch_id) alignment, enforce NOT NULL & FKs, and print audits.

   IDEMPOTENCY:
   Safe to execute repeatedly in SSMS.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: management_schema.department (role_department_id) & FKs';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION & BRANCH SCOPE KEY
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
    THROW 50001, N'Required schema management_schema does not exist.', 1;

IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
    THROW 50002, N'Required table management_schema.school does not exist.', 1;

IF OBJECT_ID(N'management_schema.branch', N'U') IS NULL
    THROW 50003, N'Required table management_schema.branch does not exist.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_branch_school_scope'
      AND object_id = OBJECT_ID(N'management_schema.branch')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope
        ON management_schema.branch (school_id, branch_id);
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: CREATE SINGLE MASTER TABLE management_schema.department
-- ============================================================================
PRINT N'-- Batch 2: Creating / normalizing management_schema.department...';

IF OBJECT_ID(N'management_schema.department', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.department
    (
        role_department_id   BIGINT          NOT NULL IDENTITY(1, 1),
        school_id            BIGINT          NOT NULL,
        branch_id            BIGINT          NULL,
        role_department_code NVARCHAR(30)    NOT NULL,
        role_department_name NVARCHAR(150)   NOT NULL,
        role                 NVARCHAR(100)   NOT NULL,
        is_active            BIT             NOT NULL CONSTRAINT DF_department_is_active DEFAULT (1),
        created_at           DATETIME2(0)    NOT NULL CONSTRAINT DF_department_created_at DEFAULT (SYSUTCDATETIME()),
        created_by           BIGINT          NULL,
        updated_at           DATETIME2(0)    NOT NULL CONSTRAINT DF_department_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by           BIGINT          NULL,
        row_version          ROWVERSION      NOT NULL,
        CONSTRAINT PK_department PRIMARY KEY CLUSTERED (role_department_id),
        CONSTRAINT UQ_department_school_code UNIQUE NONCLUSTERED (school_id, role_department_code),
        CONSTRAINT UQ_department_branch_name UNIQUE NONCLUSTERED (school_id, branch_id, role_department_name),
        CONSTRAINT UQ_department_school_scope UNIQUE NONCLUSTERED (school_id, role_department_id),
        CONSTRAINT UQ_department_branch_scope UNIQUE NONCLUSTERED (school_id, branch_id, role_department_id),
        CONSTRAINT CK_department_code_upper CHECK
            (role_department_code = UPPER(LTRIM(RTRIM(role_department_code))) AND LEN(LTRIM(RTRIM(role_department_code))) >= 2),
        CONSTRAINT CK_department_name_not_blank CHECK (LEN(LTRIM(RTRIM(role_department_name))) > 0),
        CONSTRAINT CK_department_role_not_blank CHECK (LEN(LTRIM(RTRIM(role))) > 0),
        CONSTRAINT FK_department_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_department_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_department_branch_scope FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_department_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_department_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
    PRINT N'Created table management_schema.department.';
END
ELSE
BEGIN
    IF COL_LENGTH(N'management_schema.department', N'department_id') IS NOT NULL
       AND COL_LENGTH(N'management_schema.department', N'role_department_id') IS NULL
    BEGIN
        EXEC sp_rename N'management_schema.department.department_id', N'role_department_id', N'COLUMN';
        PRINT N'Renamed management_schema.department.department_id -> role_department_id.';
    END;
    IF COL_LENGTH(N'management_schema.department', N'department_code') IS NOT NULL
       AND COL_LENGTH(N'management_schema.department', N'role_department_code') IS NULL
    BEGIN
        DECLARE @DropCodeChecks NVARCHAR(MAX) = N'';
        SELECT @DropCodeChecks = @DropCodeChecks
            + N'ALTER TABLE management_schema.department DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';' + CHAR(10)
        FROM sys.check_constraints cc
        WHERE cc.parent_object_id = OBJECT_ID(N'management_schema.department')
          AND (cc.name = N'CK_department_code_upper' OR cc.definition LIKE N'%department_code%');
        IF LEN(@DropCodeChecks) > 0
            EXEC sp_executesql @DropCodeChecks;

        EXEC sp_rename N'management_schema.department.department_code', N'role_department_code', N'COLUMN';
        PRINT N'Renamed management_schema.department.department_code -> role_department_code.';
    END;
    IF COL_LENGTH(N'management_schema.department', N'department_name') IS NOT NULL
       AND COL_LENGTH(N'management_schema.department', N'role_department_name') IS NULL
    BEGIN
        DECLARE @DropNameChecks NVARCHAR(MAX) = N'';
        SELECT @DropNameChecks = @DropNameChecks
            + N'ALTER TABLE management_schema.department DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';' + CHAR(10)
        FROM sys.check_constraints cc
        WHERE cc.parent_object_id = OBJECT_ID(N'management_schema.department')
          AND (cc.name = N'CK_department_name_not_blank' OR cc.definition LIKE N'%department_name%');
        IF LEN(@DropNameChecks) > 0
            EXEC sp_executesql @DropNameChecks;

        EXEC sp_rename N'management_schema.department.department_name', N'role_department_name', N'COLUMN';
        PRINT N'Renamed management_schema.department.department_name -> role_department_name.';
    END;
END;
GO

IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'role_department_code') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.check_constraints
       WHERE name = N'CK_department_code_upper'
         AND parent_object_id = OBJECT_ID(N'management_schema.department')
   )
BEGIN
    ALTER TABLE management_schema.department WITH CHECK
        ADD CONSTRAINT CK_department_code_upper CHECK
            (role_department_code = UPPER(LTRIM(RTRIM(role_department_code))) AND LEN(LTRIM(RTRIM(role_department_code))) >= 2);
END;

IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'role_department_name') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.check_constraints
       WHERE name = N'CK_department_name_not_blank'
         AND parent_object_id = OBJECT_ID(N'management_schema.department')
   )
BEGIN
    ALTER TABLE management_schema.department WITH CHECK
        ADD CONSTRAINT CK_department_name_not_blank CHECK (LEN(LTRIM(RTRIM(role_department_name))) > 0);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_department_scope_active'
      AND object_id = OBJECT_ID(N'management_schema.department')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_department_scope_active
        ON management_schema.department (school_id, branch_id, is_active)
        INCLUDE (role_department_id, role_department_code, role_department_name, role);
END;
GO

-- ============================================================================
-- BATCH 3: SEED DEPARTMENTS FOR ALL SCHOOLS & ALL BRANCHES
-- ============================================================================
PRINT N'-- Batch 3: Seeding canonical departments across all schools & branches...';

DECLARE @AdminUserId BIGINT = (SELECT TOP 1 user_id FROM security_schema.users ORDER BY user_id ASC);

BEGIN TRANSACTION;

-- 3.1 Trust-wide IT department per school (SUPER_ADMIN)
INSERT INTO management_schema.department
    (school_id, branch_id, role_department_code, role_department_name, role, is_active, created_by, updated_by)
SELECT
    s.school_id,
    NULL,
    CONCAT(N'S', s.school_id, N'-IT'),
    N'Information Technology',
    N'SUPER_ADMIN',
    1,
    @AdminUserId,
    @AdminUserId
FROM management_schema.school s
WHERE NOT EXISTS (
    SELECT 1
    FROM management_schema.department d
    WHERE d.school_id = s.school_id
      AND d.branch_id IS NULL
      AND d.role_department_name = N'Information Technology'
);

-- 3.2 Branch-isolated departments for EVERY branch of EVERY school
INSERT INTO management_schema.department
    (school_id, branch_id, role_department_code, role_department_name, role, is_active, created_by, updated_by)
SELECT
    b.school_id,
    b.branch_id,
    CONCAT(N'B', b.branch_id, N'-', tpl.code_suffix),
    tpl.role_department_name,
    tpl.role,
    1,
    @AdminUserId,
    @AdminUserId
FROM management_schema.branch b
CROSS JOIN (
    VALUES
        (N'ADM',  N'General Administration',  N'MANAGEMENT'),
        (N'ACAD', N'Academic Administration', N'PRINCIPAL, VICE_PRINCIPAL'),
        (N'TRN',  N'Transportation',          N'TRANSPORT_MANAGER, TRANSPORT_STAFF'),
        (N'FIN',  N'Finance & Accounts',      N'FINANCE'),
        (N'LIB',  N'Library Services',        N'LIBRARIAN'),
        (N'TCH',  N'Teaching Faculty',        N'TEACHER'),
        (N'STU',  N'Student Affairs',         N'STUDENT')
) AS tpl(code_suffix, role_department_name, role)
WHERE NOT EXISTS (
    SELECT 1
    FROM management_schema.department d
    WHERE d.school_id = b.school_id
      AND d.branch_id = b.branch_id
      AND d.role_department_name = tpl.role_department_name
);

COMMIT TRANSACTION;
PRINT N'Canonical school/branch departments synchronized.';
GO

-- ============================================================================
-- BATCH 4: RENAME OR ADD role_department_id COLUMN ON TARGET TABLES
-- ============================================================================
PRINT N'-- Batch 4: Adding or renaming role_department_id on staff, teacher, student & transport_staff...';

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'management_schema.management_staff', N'department_id') IS NOT NULL
       AND COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NULL
        EXEC sp_rename N'management_schema.management_staff.department_id', N'role_department_id', N'COLUMN';
    ELSE IF COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NULL
        ALTER TABLE management_schema.management_staff ADD role_department_id BIGINT NULL;
END;

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'teachers_schema.teacher', N'department_id') IS NOT NULL
       AND COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NULL
        EXEC sp_rename N'teachers_schema.teacher.department_id', N'role_department_id', N'COLUMN';
    ELSE IF COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NULL
        ALTER TABLE teachers_schema.teacher ADD role_department_id BIGINT NULL;
END;

IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'student_schema.student', N'department_id') IS NOT NULL
       AND COL_LENGTH(N'student_schema.student', N'role_department_id') IS NULL
        EXEC sp_rename N'student_schema.student.department_id', N'role_department_id', N'COLUMN';
    ELSE IF COL_LENGTH(N'student_schema.student', N'role_department_id') IS NULL
        ALTER TABLE student_schema.student ADD role_department_id BIGINT NULL;
END;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'transport_schema.staff', N'department_id') IS NOT NULL
       AND COL_LENGTH(N'transport_schema.staff', N'role_department_id') IS NULL
        EXEC sp_rename N'transport_schema.staff.department_id', N'role_department_id', N'COLUMN';
    ELSE IF COL_LENGTH(N'transport_schema.staff', N'role_department_id') IS NULL
        ALTER TABLE transport_schema.staff ADD role_department_id BIGINT NULL;
END;
GO

-- ============================================================================
-- BATCH 5: BACKFILL role_department_id WITH PERFECT SCHOOL + BRANCH MAPPING
-- ============================================================================
PRINT N'-- Batch 5: Backfilling role_department_id across all existing records...';

BEGIN TRANSACTION;

-- 5.1 management_schema.management_staff
IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
BEGIN
    UPDATE ms
    SET ms.role_department_id = d.role_department_id,
        ms.department         = d.role_department_name,
        ms.updated_at         = SYSUTCDATETIME()
    FROM management_schema.management_staff ms
    INNER JOIN management_schema.department d
        ON d.school_id = ms.school_id
       AND ((ms.branch_id IS NULL AND d.branch_id IS NULL) OR (ms.branch_id = d.branch_id))
       AND d.role_department_name = CASE
           WHEN ms.branch_id IS NULL AND ms.role_name = N'SUPER_ADMIN' THEN N'Information Technology'
           WHEN ms.department = N'Information Technology' AND ms.branch_id IS NULL THEN N'Information Technology'
           WHEN ms.role_name IN (N'PRINCIPAL', N'VICE_PRINCIPAL', N'BRANCH_HEAD', N'ACADEMIC_COORDINATOR', N'EXAM_CONTROLLER', N'CHAIRMAN', N'DIRECTOR', N'TRUSTEE', N'SPORTS_OFFICER') THEN N'Academic Administration'
           WHEN ms.role_name = N'TRANSPORT_MANAGER' THEN N'Transportation'
           WHEN ms.role_name = N'FINANCE_OFFICER' THEN N'Finance & Accounts'
           WHEN ms.role_name = N'LIBRARIAN' THEN N'Library Services'
           ELSE N'General Administration'
       END
    WHERE ms.role_department_id IS NULL
       OR ms.role_department_id <> d.role_department_id
       OR ISNULL(ms.department, N'') <> d.role_department_name;

    PRINT CONCAT(N'Synchronized management_schema.management_staff rows: ', @@ROWCOUNT);
END;

-- 5.2 teachers_schema.teacher
IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    UPDATE t
    SET t.role_department_id = d.role_department_id,
        t.updated_at         = SYSUTCDATETIME()
    FROM teachers_schema.teacher t
    INNER JOIN management_schema.department d
        ON d.school_id = t.school_id
       AND d.branch_id = t.branch_id
       AND d.role_department_name = N'Teaching Faculty'
    WHERE t.role_department_id IS NULL
       OR t.role_department_id <> d.role_department_id;

    PRINT CONCAT(N'Synchronized teachers_schema.teacher rows: ', @@ROWCOUNT);
END;

-- 5.3 student_schema.student
IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
BEGIN
    UPDATE st
    SET st.role_department_id = d.role_department_id,
        st.updated_at         = SYSUTCDATETIME()
    FROM student_schema.student st
    INNER JOIN management_schema.department d
        ON d.school_id = st.school_id
       AND d.branch_id = st.branch_id
       AND d.role_department_name = N'Student Affairs'
    WHERE st.role_department_id IS NULL
       OR st.role_department_id <> d.role_department_id;

    PRINT CONCAT(N'Synchronized student_schema.student rows: ', @@ROWCOUNT);
END;

-- 5.4 transport_schema.staff
IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
BEGIN
    UPDATE ts
    SET ts.role_department_id = d.role_department_id,
        ts.updated_at         = SYSUTCDATETIME()
    FROM transport_schema.staff ts
    INNER JOIN management_schema.department d
        ON d.school_id = ts.school_id
       AND d.branch_id = ts.branch_id
       AND d.role_department_name = N'Transportation'
    WHERE ts.role_department_id IS NULL
       OR ts.role_department_id <> d.role_department_id;

    PRINT CONCAT(N'Synchronized transport_schema.staff rows: ', @@ROWCOUNT);
END;

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BATCH 6: ENFORCE NOT NULL, COMPOSITE BRANCH-SCOPED FKs & INDEXES
-- ============================================================================
PRINT N'-- Batch 6: Enforcing NOT NULL, composite branch-scoped foreign keys & indexes...';

-- 6.1 management_staff
IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM management_schema.management_staff WHERE role_department_id IS NULL)
        THROW 50004, N'Cannot set NOT NULL: management_schema.management_staff has NULL role_department_id rows.', 1;

    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'management_schema.management_staff') AND name = N'role_department_id' AND is_nullable = 1)
        ALTER TABLE management_schema.management_staff ALTER COLUMN role_department_id BIGINT NOT NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_role_department' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_department' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
        ALTER TABLE management_schema.management_staff ADD CONSTRAINT FK_management_staff_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_role_department_scope' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_department_scope' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
        ALTER TABLE management_schema.management_staff ADD CONSTRAINT FK_management_staff_role_department_scope
            FOREIGN KEY (school_id, role_department_id) REFERENCES management_schema.department (school_id, role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_role_department_branch_scope' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_management_staff_department_branch_scope' AND parent_object_id = OBJECT_ID(N'management_schema.management_staff'))
        ALTER TABLE management_schema.management_staff ADD CONSTRAINT FK_management_staff_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_management_staff_role_department_active' AND object_id = OBJECT_ID(N'management_schema.management_staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_management_staff_department_active' AND object_id = OBJECT_ID(N'management_schema.management_staff'))
        CREATE NONCLUSTERED INDEX IX_management_staff_role_department_active
            ON management_schema.management_staff (school_id, branch_id, role_department_id, is_active)
            INCLUDE (management_staff_id, role_name, employee_code, first_name, last_name);
END;

-- 6.2 teachers_schema.teacher
IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM teachers_schema.teacher WHERE role_department_id IS NULL)
        THROW 50005, N'Cannot set NOT NULL: teachers_schema.teacher has NULL role_department_id rows.', 1;

    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'teachers_schema.teacher') AND name = N'role_department_id' AND is_nullable = 1)
        ALTER TABLE teachers_schema.teacher ALTER COLUMN role_department_id BIGINT NOT NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_teacher_role_department' AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_teacher_department' AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher'))
        ALTER TABLE teachers_schema.teacher ADD CONSTRAINT FK_teacher_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_teacher_role_department_branch_scope' AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_teacher_department_branch_scope' AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher'))
        ALTER TABLE teachers_schema.teacher ADD CONSTRAINT FK_teacher_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_teacher_role_department' AND object_id = OBJECT_ID(N'teachers_schema.teacher'))
       AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_teacher_department' AND object_id = OBJECT_ID(N'teachers_schema.teacher'))
        CREATE NONCLUSTERED INDEX IX_teacher_role_department
            ON teachers_schema.teacher (school_id, branch_id, role_department_id, is_active);
END;

-- 6.3 student_schema.student
IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM student_schema.student WHERE role_department_id IS NULL)
        THROW 50006, N'Cannot set NOT NULL: student_schema.student has NULL role_department_id rows.', 1;

    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'student_schema.student') AND name = N'role_department_id' AND is_nullable = 1)
        ALTER TABLE student_schema.student ALTER COLUMN role_department_id BIGINT NOT NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_student_role_department' AND parent_object_id = OBJECT_ID(N'student_schema.student'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_student_department' AND parent_object_id = OBJECT_ID(N'student_schema.student'))
        ALTER TABLE student_schema.student ADD CONSTRAINT FK_student_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_student_role_department_branch_scope' AND parent_object_id = OBJECT_ID(N'student_schema.student'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_student_department_branch_scope' AND parent_object_id = OBJECT_ID(N'student_schema.student'))
        ALTER TABLE student_schema.student ADD CONSTRAINT FK_student_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_student_role_department' AND object_id = OBJECT_ID(N'student_schema.student'))
       AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_student_department' AND object_id = OBJECT_ID(N'student_schema.student'))
        CREATE NONCLUSTERED INDEX IX_student_role_department
            ON student_schema.student (school_id, branch_id, role_department_id, is_active);
END;

-- 6.4 transport_schema.staff
IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM transport_schema.staff WHERE role_department_id IS NULL)
        THROW 50007, N'Cannot set NOT NULL: transport_schema.staff has NULL role_department_id rows.', 1;

    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'transport_schema.staff') AND name = N'role_department_id' AND is_nullable = 1)
        ALTER TABLE transport_schema.staff ALTER COLUMN role_department_id BIGINT NOT NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_transport_staff_role_department' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_transport_staff_department' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
        ALTER TABLE transport_schema.staff ADD CONSTRAINT FK_transport_staff_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_transport_staff_role_department_branch_scope' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_transport_staff_department_branch_scope' AND parent_object_id = OBJECT_ID(N'transport_schema.staff'))
        ALTER TABLE transport_schema.staff ADD CONSTRAINT FK_transport_staff_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_transport_staff_role_department' AND object_id = OBJECT_ID(N'transport_schema.staff'))
       AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_transport_staff_department' AND object_id = OBJECT_ID(N'transport_schema.staff'))
        CREATE NONCLUSTERED INDEX IX_transport_staff_role_department
            ON transport_schema.staff (school_id, branch_id, role_department_id, is_active);
END;
GO

-- ============================================================================
-- BATCH 7: VERIFICATION ASSERTIONS & AUDIT REPORTS
-- ============================================================================
PRINT N'-- Batch 7: Running verification assertions...';

IF OBJECT_ID(N'management_schema.department', N'U') IS NULL
    THROW 50008, N'Verification FAILED: management_schema.department missing.', 1;

IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN management_schema.department d ON d.role_department_id = ms.role_department_id
    WHERE ms.school_id <> d.school_id
       OR ISNULL(ms.branch_id, -1) <> ISNULL(d.branch_id, -1)
)
    THROW 50009, N'Verification FAILED: management_staff contains cross-school or cross-branch role_department_id.', 1;

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
   AND EXISTS (
       SELECT 1
       FROM teachers_schema.teacher t
       INNER JOIN management_schema.department d ON d.role_department_id = t.role_department_id
       WHERE t.school_id <> d.school_id OR t.branch_id <> d.branch_id
   )
    THROW 50010, N'Verification FAILED: teacher contains cross-school or cross-branch role_department_id.', 1;

IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
   AND EXISTS (
       SELECT 1
       FROM student_schema.student st
       INNER JOIN management_schema.department d ON d.role_department_id = st.role_department_id
       WHERE st.school_id <> d.school_id OR st.branch_id <> d.branch_id
   )
    THROW 50011, N'Verification FAILED: student contains cross-school or cross-branch role_department_id.', 1;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
   AND EXISTS (
       SELECT 1
       FROM transport_schema.staff ts
       INNER JOIN management_schema.department d ON d.role_department_id = ts.role_department_id
       WHERE ts.school_id <> d.school_id OR ts.branch_id <> d.branch_id
   )
    THROW 50012, N'Verification FAILED: transport_schema.staff contains cross-school or cross-branch role_department_id.', 1;

PRINT N'ALL VERIFICATION ASSERTIONS PASSED.';
PRINT N'';
PRINT N'=== AUDIT 1: management_schema.department CATALOG & HEADCOUNT PER BRANCH ===';

SELECT
    d.role_department_id,
    d.school_id,
    d.branch_id,
    ISNULL(b.branch_name, N'-- TRUST WIDE --') AS branch_name,
    d.role_department_code,
    d.role_department_name,
    d.role,
    (SELECT COUNT(*) FROM management_schema.management_staff ms WHERE ms.role_department_id = d.role_department_id) AS management_staff_count,
    (SELECT COUNT(*) FROM teachers_schema.teacher t WHERE t.role_department_id = d.role_department_id) AS teacher_count,
    (SELECT COUNT(*) FROM student_schema.student st WHERE st.role_department_id = d.role_department_id) AS student_count,
    (SELECT COUNT(*) FROM transport_schema.staff ts WHERE ts.role_department_id = d.role_department_id) AS transport_staff_count
FROM management_schema.department d
LEFT JOIN management_schema.branch b
    ON b.school_id = d.school_id
   AND b.branch_id = d.branch_id
ORDER BY d.school_id, ISNULL(d.branch_id, 0), d.role_department_id;
GO
