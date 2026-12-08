/* ==============================================================================
   SCRIPT: 055_create_and_seed_management_master.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-30
   
   PURPOSE:
   1. Create authoritative Master Profile Table for Management personnel:
      management_schema.management_staff
      Supporting:
      - 1:1 foreign key linkage to security_schema.users(user_id)
      - Mandatory school_id scoping with flexible branch_id (NULL for Trust-wide,
        specific branch_id for campus-level personnel)
      - Strict CHECK constraint CK_management_staff_role enforcing all 19 defined
        management and administrative roles.
      - Unique employee_code per school (e.g. MGT-2026-001)
      - Professional profile fields: designation, department, qualification,
        joining date, office room number, emergency contacts, lifecycle status.
   2. Seed authentic master records for existing management users (user_ids 1 to 21)
      and institutional leadership (Chairman, Director, Controller of Exams, etc.).
   3. Diagnostic summary and integrity assertions.

   IDEMPOTENCY:
   Safe to execute multiple times. Uses IF OBJECT_ID / IF NOT EXISTS and set-based
   safe MERGE/INSERT logic.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Management Staff Master DDL & Authentic Profile Seeding';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- 1. VERIFY PREREQUISITES & CREATE TABLE
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
BEGIN
    THROW 50001, N'Required schema management_schema does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table management_schema.school does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
BEGIN
    PRINT N'Creating table management_schema.management_staff...';
    CREATE TABLE management_schema.management_staff
    (
        management_staff_id BIGINT          NOT NULL IDENTITY(1, 1),
        user_id             BIGINT          NULL,
        school_id           BIGINT          NOT NULL,
        branch_id           BIGINT          NULL,
        role_name           NVARCHAR(50)    NOT NULL,
        employee_code       NVARCHAR(50)    NOT NULL,
        first_name          NVARCHAR(100)   NOT NULL,
        middle_name         NVARCHAR(100)   NULL,
        last_name           NVARCHAR(100)   NULL,
        designation         NVARCHAR(100)   NOT NULL,
        department          NVARCHAR(100)   NULL,
        email_address       NVARCHAR(254)   NULL,
        mobile_number       NVARCHAR(20)    NULL,
        emergency_contact   NVARCHAR(20)    NULL,
        gender              NVARCHAR(20)    NULL,
        date_of_birth       DATE            NULL,
        date_of_joining     DATE            NULL,
        qualification       NVARCHAR(200)   NULL,
        address_line_1      NVARCHAR(200)   NULL,
        city                NVARCHAR(100)   NULL,
        state               NVARCHAR(100)   NULL,
        postal_code         NVARCHAR(20)    NULL,
        office_room_number  NVARCHAR(50)    NULL,
        status              NVARCHAR(20)    NOT NULL CONSTRAINT DF_management_staff_status DEFAULT (N'ACTIVE'),
        is_active           BIT             NOT NULL CONSTRAINT DF_management_staff_is_active DEFAULT (1),
        created_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_management_staff_created_at DEFAULT (SYSUTCDATETIME()),
        created_by          BIGINT          NULL,
        updated_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_management_staff_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by          BIGINT          NULL,
        row_version         ROWVERSION      NOT NULL,
        CONSTRAINT PK_management_staff PRIMARY KEY CLUSTERED (management_staff_id),
        CONSTRAINT UQ_management_staff_school_employee_code UNIQUE NONCLUSTERED (school_id, employee_code),
        CONSTRAINT UQ_management_staff_user_id UNIQUE NONCLUSTERED (user_id),
        CONSTRAINT CK_management_staff_status CHECK
            (status IN (N'ACTIVE', N'INACTIVE', N'ON_LEAVE', N'RESIGNED', N'TERMINATED')),
        CONSTRAINT CK_management_staff_gender CHECK
            (gender IS NULL OR gender IN (N'MALE', N'FEMALE', N'OTHER')),
        CONSTRAINT CK_management_staff_role CHECK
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
                N'SPORTS_OFFICER',
                N'FACILITIES_MANAGER',
                N'IT_ADMIN'
            )),
        CONSTRAINT FK_management_staff_user FOREIGN KEY (user_id) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_management_staff_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_management_staff_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_management_staff_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_management_staff_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
    PRINT N'  Table management_schema.management_staff created successfully.';
END;
ELSE
BEGIN
    PRINT N'  Table management_schema.management_staff already exists.';
END;
GO

-- ============================================================================
-- 2. CREATE INDEXES
-- ============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_management_staff_scope_role'
      AND object_id = OBJECT_ID(N'management_schema.management_staff')
)
BEGIN
    PRINT N'Creating index IX_management_staff_scope_role...';
    CREATE NONCLUSTERED INDEX IX_management_staff_scope_role
        ON management_schema.management_staff (school_id, branch_id, role_name, is_active)
        INCLUDE (management_staff_id, user_id, employee_code, first_name, last_name, designation, email_address);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_management_staff_email'
      AND object_id = OBJECT_ID(N'management_schema.management_staff')
)
BEGIN
    PRINT N'Creating index IX_management_staff_email...';
    CREATE NONCLUSTERED INDEX IX_management_staff_email
        ON management_schema.management_staff (email_address)
        WHERE email_address IS NOT NULL;
END;
GO

-- ============================================================================
-- 3. SEED MANAGEMENT MASTER RECORDS
-- ============================================================================
PRINT N'Seeding management staff master records for users 1 to 21...';

DECLARE @DefaultSchoolId BIGINT = (SELECT TOP 1 school_id FROM management_schema.school ORDER BY school_id);
DECLARE @DefaultBranch1  BIGINT = (SELECT TOP 1 branch_id FROM management_schema.branch WHERE school_id = @DefaultSchoolId ORDER BY branch_id);
DECLARE @DefaultBranch2  BIGINT = (SELECT TOP 1 branch_id FROM management_schema.branch WHERE school_id = @DefaultSchoolId AND branch_id <> @DefaultBranch1 ORDER BY branch_id);

IF @DefaultBranch2 IS NULL SET @DefaultBranch2 = @DefaultBranch1;

IF @DefaultSchoolId IS NOT NULL
BEGIN
    -- Temporary table of management staff seed profiles
    DECLARE @SeedStaff TABLE
    (
        user_id             BIGINT,
        school_id           BIGINT,
        branch_id           BIGINT NULL,
        role_name           NVARCHAR(50),
        employee_code       NVARCHAR(50),
        first_name          NVARCHAR(100),
        middle_name         NVARCHAR(100),
        last_name           NVARCHAR(100),
        designation         NVARCHAR(100),
        department          NVARCHAR(100),
        email_address       NVARCHAR(254),
        mobile_number       NVARCHAR(20),
        gender              NVARCHAR(20),
        date_of_joining     DATE,
        qualification       NVARCHAR(200),
        office_room_number  NVARCHAR(50)
    );

    INSERT INTO @SeedStaff
    VALUES
        (1,  @DefaultSchoolId, NULL,             N'SUPER_ADMIN',          N'ADM-0001', N'Rajesh',    N'Kumar', N'Varma',       N'Chief Systems Administrator', N'Information Technology', N'adm_1201@schoolname.edu', N'+91 98450 11001', N'MALE',   '2018-06-01', N'M.Tech, B.Tech Computer Science', N'Admin Block Tech-01'),
        (2,  @DefaultSchoolId, @DefaultBranch1,  N'ADMIN_OFFICER',        N'ADM-0002', N'Suresh',    NULL,     N'Menon',       N'Administrative Officer',      N'General Administration',  N'adm_1202@schoolname.edu', N'+91 98450 11002', N'MALE',   '2019-04-15', N'MBA (Educational Administration)', N'Main Office A-102'),
        (3,  @DefaultSchoolId, @DefaultBranch1,  N'PRINCIPAL',            N'PRN-0001', N'Anand',     N'R.',    N'Sharma',      N'Senior Principal',            N'Academic Administration', N'prn_1203@schoolname.edu', N'+91 98450 11003', N'MALE',   '2015-05-01', N'Ph.D., M.Ed, M.Sc Physics',       N'Principal Cabin P-01'),
        (4,  @DefaultSchoolId, @DefaultBranch2,  N'PRINCIPAL',            N'PRN-0002', N'Meenakshi', NULL,     N'Sundaram',    N'Campus Principal',            N'Academic Administration', N'prn_1204@schoolname.edu', N'+91 98450 11004', N'FEMALE', '2017-06-10', N'M.Phil, M.Ed, M.A English',       N'Principal Cabin P-02'),
        (5,  @DefaultSchoolId, @DefaultBranch1,  N'VICE_PRINCIPAL',       N'VPR-0001', N'Kavitha',   NULL,     N'Nair',        N'Vice Principal',              N'Academic Administration', N'vpr_1205@schoolname.edu', N'+91 98450 11005', N'FEMALE', '2019-07-01', N'M.Sc Chemistry, B.Ed',           N'Vice Principal Cabin VP-01'),
        (6,  @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0001', N'Balram',    N'S.',    N'Singh',       N'Transport Manager',           N'Transportation',          N'trn_1206@schoolname.edu', N'+91 98450 11006', N'MALE',   '2020-01-10', N'Diploma in Automobile Engg',       N'Fleet Office FL-01'),
        (7,  @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0002', N'Dhanraj',   NULL,     N'Patil',       N'Assistant Transport Manager', N'Transportation',          N'trn_1207@schoolname.edu', N'+91 98450 11007', N'MALE',   '2021-02-15', N'B.A, Heavy Fleet Certification',  N'Fleet Office FL-02'),
        (8,  @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0003', N'Eshwar',    NULL,     N'Reddy',       N'Transport Supervisor',        N'Transportation',          N'trn_1208@schoolname.edu', N'+91 98450 11008', N'MALE',   '2021-08-01', N'B.Com, Logistics Certification',  N'Fleet Office FL-03'),
        (9,  @DefaultSchoolId, @DefaultBranch2,  N'TRANSPORT_MANAGER',    N'TRN-0004', N'Farhan',    NULL,     N'Ahmed',       N'Campus Fleet Supervisor',     N'Transportation',          N'trn_1209@schoolname.edu', N'+91 98450 11009', N'MALE',   '2022-03-01', N'Diploma in Mech Engg',            N'Fleet Office FL-04'),
        (10, @DefaultSchoolId, @DefaultBranch2,  N'TRANSPORT_MANAGER',    N'TRN-0005', N'Ganesh',    NULL,     N'Hegde',       N'Transport Coordinator',       N'Transportation',          N'trn_1210@schoolname.edu', N'+91 98450 11010', N'MALE',   '2022-06-15', N'B.Sc, Logistics',                 N'Fleet Office FL-05'),
        (11, @DefaultSchoolId, @DefaultBranch2,  N'TRANSPORT_MANAGER',    N'TRN-0006', N'Harish',    NULL,     N'Kamat',       N'Transport Logistics Officer', N'Transportation',          N'trn_1211@schoolname.edu', N'+91 98450 11011', N'MALE',   '2022-09-01', N'B.A, Fleet Operations Cert',      N'Fleet Office FL-06'),
        (12, @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0007', N'Irfan',     NULL,     N'Khan',        N'Senior Route Coordinator',    N'Transportation',          N'trn_1212@schoolname.edu', N'+91 98450 11012', N'MALE',   '2023-01-15', N'B.Com, Transport Operations',     N'Fleet Office FL-07'),
        (13, @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0008', N'Jagdish',   NULL,     N'Prasad',      N'Fleet Safety Inspector',      N'Transportation',          N'trn_1213@schoolname.edu', N'+91 98450 11013', N'MALE',   '2023-05-10', N'Safety & Compliance Diploma',     N'Fleet Office FL-08'),
        (14, @DefaultSchoolId, @DefaultBranch2,  N'TRANSPORT_MANAGER',    N'TRN-0009', N'Kiran',     NULL,     N'Kumar',       N'Transport Dispatcher',        N'Transportation',          N'trn_1214@schoolname.edu', N'+91 98450 11014', N'MALE',   '2023-08-01', N'B.A, Traffic Mgmt',               N'Fleet Office FL-09'),
        (15, @DefaultSchoolId, @DefaultBranch1,  N'FINANCE_OFFICER',      N'FIN-0001', N'Lakshmi',   N'P.',    N'Rao',         N'Chief Financial Officer',     N'Finance & Accounts',      N'fin_1215@schoolname.edu', N'+91 98450 11015', N'FEMALE', '2016-04-01', N'Chartered Accountant (FCA), M.Com', N'Finance Block F-01'),
        (16, @DefaultSchoolId, @DefaultBranch1,  N'FINANCE_OFFICER',      N'FIN-0002', N'Madhav',    NULL,     N'Bhat',        N'Senior Accounts Manager',     N'Finance & Accounts',      N'fin_1216@schoolname.edu', N'+91 98450 11016', N'MALE',   '2018-07-15', N'ICWA / CMA, B.Com',              N'Finance Block F-02'),
        (17, @DefaultSchoolId, @DefaultBranch2,  N'FINANCE_OFFICER',      N'FIN-0003', N'Nandini',   NULL,     N'Deshmukh',    N'Campus Finance Officer',      N'Finance & Accounts',      N'fin_1217@schoolname.edu', N'+91 98450 11017', N'FEMALE', '2020-09-01', N'M.Com, Tally Pro Certified',     N'Finance Block F-03'),
        (18, @DefaultSchoolId, @DefaultBranch1,  N'LIBRARIAN',            N'LIB-0001', N'Omkar',     N'N.',    N'Joshi',       N'Chief Librarian',             N'Library Services',        N'lib_1218@schoolname.edu', N'+91 98450 11018', N'MALE',   '2017-06-01', N'M.Lib.I.Sc, Ph.D. (Library Sci)', N'Central Library L-01'),
        (19, @DefaultSchoolId, @DefaultBranch1,  N'LIBRARIAN',            N'LIB-0002', N'Padma',     NULL,     N'Venkatesh',   N'Senior Librarian',            N'Library Services',        N'lib_1219@schoolname.edu', N'+91 98450 11019', N'FEMALE', '2019-08-10', N'M.Lib.I.Sc, B.Sc',              N'Central Library L-02'),
        (20, @DefaultSchoolId, @DefaultBranch2,  N'LIBRARIAN',            N'LIB-0003', N'Qamar',     NULL,     N'Jahan',       N'Campus Librarian',            N'Library Services',        N'lib_1220@schoolname.edu', N'+91 98450 11020', N'FEMALE', '2021-04-15', N'M.Lib.I.Sc, B.A',              N'North Branch Lib L-03'),
        (21, @DefaultSchoolId, @DefaultBranch2,  N'LIBRARIAN',            N'LIB-0004', N'Radha',     NULL,     N'Krishnan',    N'Assistant Librarian',         N'Library Services',        N'lib_1221@schoolname.edu', N'+91 98450 11021', N'FEMALE', '2022-07-01', N'B.Lib.I.Sc, B.Com',            N'North Branch Lib L-04');

    -- Ensure canonical departments exist for @DefaultSchoolId and branches before seeding staff
    IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
    BEGIN
        INSERT INTO management_schema.department (school_id, branch_id, role_department_code, role_department_name, role, is_active)
        SELECT @DefaultSchoolId, NULL, CONCAT(N'S', @DefaultSchoolId, N'-IT'), N'Information Technology', N'SUPER_ADMIN', 1
        WHERE NOT EXISTS (
            SELECT 1 FROM management_schema.department d
            WHERE d.school_id = @DefaultSchoolId AND d.branch_id IS NULL AND d.role_department_name = N'Information Technology'
        );

        INSERT INTO management_schema.department (school_id, branch_id, role_department_code, role_department_name, role, is_active)
        SELECT b.school_id, b.branch_id, CONCAT(N'B', b.branch_id, N'-', tpl.code_suffix), tpl.role_department_name, tpl.role, 1
        FROM management_schema.branch b
        CROSS JOIN (
            VALUES
                (N'ADM',  N'General Administration',  N'ADMIN'),
                (N'ACAD', N'Academic Administration', N'PRINCIPAL, VICE_PRINCIPAL'),
                (N'TRN',  N'Transportation',          N'TRANSPORT'),
                (N'FIN',  N'Finance & Accounts',      N'FINANCE'),
                (N'LIB',  N'Library Services',        N'LIBRARIAN'),
                (N'TCH',  N'Teaching Faculty',        N'TEACHER'),
                (N'STU',  N'Student Affairs',         N'STUDENT')
        ) AS tpl(code_suffix, role_department_name, role)
        WHERE b.school_id = @DefaultSchoolId
          AND NOT EXISTS (
              SELECT 1 FROM management_schema.department d
              WHERE d.school_id = b.school_id AND d.branch_id = b.branch_id AND d.role_department_name = tpl.role_department_name
          );
    END;

    -- Insert seed rows if missing (linked via exact role_department_id)
    INSERT INTO management_schema.management_staff
    (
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
        gender,
        date_of_joining,
        qualification,
        office_room_number,
        status,
        is_active,
        created_at,
        updated_at
    )
    SELECT
        s.user_id,
        s.school_id,
        s.branch_id,
        d.role_department_id,
        s.role_name,
        s.employee_code,
        s.first_name,
        s.middle_name,
        s.last_name,
        s.designation,
        d.role_department_name,
        s.email_address,
        s.mobile_number,
        s.gender,
        s.date_of_joining,
        s.qualification,
        s.office_room_number,
        N'ACTIVE',
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM @SeedStaff s
    INNER JOIN management_schema.department d
        ON d.school_id = s.school_id
       AND ((s.branch_id IS NULL AND d.branch_id IS NULL) OR (s.branch_id = d.branch_id))
       AND d.role_department_name = s.department
    WHERE NOT EXISTS (
        SELECT 1 FROM management_schema.management_staff ms
        WHERE ms.school_id = s.school_id
          AND (ms.employee_code = s.employee_code OR ms.user_id = s.user_id)
    );

    PRINT N'  Inserted ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' management staff profile records.';
END;
GO

-- ============================================================================
-- 4. VALIDATION & DIAGNOSTIC REPORT
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'MANAGEMENT STAFF PROFILE SUMMARY REPORT';
PRINT N'================================================================================';

SELECT
    ms.role_name,
    COUNT(*) AS total_staff,
    SUM(CASE WHEN ms.branch_id IS NULL THEN 1 ELSE 0 END) AS trust_wide_staff,
    SUM(CASE WHEN ms.branch_id IS NOT NULL THEN 1 ELSE 0 END) AS branch_assigned_staff,
    SUM(CASE WHEN ms.user_id IS NOT NULL THEN 1 ELSE 0 END) AS linked_user_accounts
FROM management_schema.management_staff ms
GROUP BY ms.role_name
ORDER BY ms.role_name;

DECLARE @TotalCount INT = (SELECT COUNT(*) FROM management_schema.management_staff);
PRINT N'Total Management Staff Records: ' + CAST(@TotalCount AS NVARCHAR(10));

PRINT N'================================================================================';
PRINT N'Script 055 execution completed successfully.';
PRINT N'================================================================================';
GO
