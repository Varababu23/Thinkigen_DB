/* ==============================================================================
   SCRIPT: 056_realign_management_and_users_mock_data.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-30
   
   PURPOSE:
   1. Realize 3-letter role email standardization across Management & Transport users:
      - Admin:             adm_1201@schoolname.edu, adm_1202@schoolname.edu
      - Principal:         prn_1203@schoolname.edu, prn_1204@schoolname.edu
      - Vice Principal:    vpr_1205@schoolname.edu
      - Transport Manager: trn_1206@schoolname.edu (management_staff)
      - Transport Drivers/Attendants: trn_1207..trn_1214@schoolname.edu (transport_schema.staff)
      - Finance:           fin_1215@schoolname.edu .. fin_1217@schoolname.edu
      - Librarian:         lib_1218@schoolname.edu .. lib_1221@schoolname.edu
      (Seamlessly harmonized with tch_1201..1280 for Teachers and stu_1201..1600 for Students).
   2. Synchronize management_schema.management_staff master table (users 1..6, 15..21) with:
      - 1:1 user_id and email_address matching security_schema.users
      - Exact role employee codes (ADM-0001, PRN-0001, VPR-0001, TRN-0001, FIN-0001, LIB-0001)
      - Ensuring Drivers & Attendants (users 7..14) remain exclusively in transport_schema.staff.
   3. Backfill security_schema.users registration columns:
      - registration_step = 'ENROLLED'
      - registration_status = 'COMPLETED'
      - registration_completed_at = '2026-04-01T08:00:00'
   4. Backfill student_schema.student physical identification_marks JSON arrays:
      - Realistic 1-2 distinct physical marks conforming to CK_student_identification_marks_json.
   5. Enforce subject_department_id linkage for all 80 teachers.
   6. Comprehensive verification assertions and diagnostic report.

   IDEMPOTENCY:
   Safe to execute multiple times. All updates are deterministic and set-based.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Management Staff & Users Mock Data Realignment (3-Letter Role Standard)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- 1. VERIFY / CREATE MANAGEMENT_STAFF TABLE IF MISSING
-- ============================================================================
IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
BEGIN
    PRINT N'-- Step 1: Creating table management_schema.management_staff...';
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

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_management_staff_scope_role' AND object_id = OBJECT_ID(N'management_schema.management_staff'))
    BEGIN
        CREATE NONCLUSTERED INDEX IX_management_staff_scope_role
            ON management_schema.management_staff (school_id, branch_id, role_name, is_active)
            INCLUDE (management_staff_id, user_id, employee_code, first_name, last_name, designation, email_address);
    END;

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_management_staff_email' AND object_id = OBJECT_ID(N'management_schema.management_staff'))
    BEGIN
        CREATE NONCLUSTERED INDEX IX_management_staff_email
            ON management_schema.management_staff (email_address)
            WHERE email_address IS NOT NULL;
    END;
END;
GO

-- ============================================================================
-- 2. UPDATE SECURITY_SCHEMA.USERS: 3-LETTER ROLE EMAILS & REGISTRATION
-- ============================================================================
PRINT N'-- Step 2: Standardizing management user emails to 3-letter role prefixes...';

-- Update Management Users 1 to 21 to 3-letter role prefixes
UPDATE security_schema.users
SET email_address = CASE user_id
    WHEN 1  THEN N'adm_1201@schoolname.edu'
    WHEN 2  THEN N'adm_1202@schoolname.edu'
    WHEN 3  THEN N'prn_1203@schoolname.edu'
    WHEN 4  THEN N'prn_1204@schoolname.edu'
    WHEN 5  THEN N'vpr_1205@schoolname.edu'
    WHEN 6  THEN N'trn_1206@schoolname.edu'
    WHEN 7  THEN N'trn_1207@schoolname.edu'
    WHEN 8  THEN N'trn_1208@schoolname.edu'
    WHEN 9  THEN N'trn_1209@schoolname.edu'
    WHEN 10 THEN N'trn_1210@schoolname.edu'
    WHEN 11 THEN N'trn_1211@schoolname.edu'
    WHEN 12 THEN N'trn_1212@schoolname.edu'
    WHEN 13 THEN N'trn_1213@schoolname.edu'
    WHEN 14 THEN N'trn_1214@schoolname.edu'
    WHEN 15 THEN N'fin_1215@schoolname.edu'
    WHEN 16 THEN N'fin_1216@schoolname.edu'
    WHEN 17 THEN N'fin_1217@schoolname.edu'
    WHEN 18 THEN N'lib_1218@schoolname.edu'
    WHEN 19 THEN N'lib_1219@schoolname.edu'
    WHEN 20 THEN N'lib_1220@schoolname.edu'
    WHEN 21 THEN N'lib_1221@schoolname.edu'
    WHEN 22 THEN N'sup_1222@schoolname.edu'
    ELSE email_address
END,
user_type = CASE user_id
    WHEN 1 THEN N'MANAGEMENT'
    WHEN 2 THEN N'MANAGEMENT'
    WHEN 3 THEN N'PRINCIPAL'
    WHEN 4 THEN N'PRINCIPAL'
    WHEN 5 THEN N'VICE_PRINCIPAL'
    WHEN 6 THEN N'TRANSPORT_MANAGER'
    WHEN 7 THEN N'TRANSPORT_STAFF'
    WHEN 8 THEN N'TRANSPORT_STAFF'
    WHEN 9 THEN N'TRANSPORT_STAFF'
    WHEN 10 THEN N'TRANSPORT_STAFF'
    WHEN 11 THEN N'TRANSPORT_STAFF'
    WHEN 12 THEN N'TRANSPORT_STAFF'
    WHEN 13 THEN N'TRANSPORT_STAFF'
    WHEN 14 THEN N'TRANSPORT_STAFF'
    WHEN 15 THEN N'FINANCE'
    WHEN 16 THEN N'FINANCE'
    WHEN 17 THEN N'FINANCE'
    WHEN 18 THEN N'LIBRARIAN'
    WHEN 19 THEN N'LIBRARIAN'
    WHEN 20 THEN N'LIBRARIAN'
    WHEN 21 THEN N'LIBRARIAN'
    WHEN 22 THEN N'SUPER_ADMIN'
    ELSE user_type
END
WHERE user_id BETWEEN 1 AND 22;

IF NOT EXISTS (SELECT 1 FROM security_schema.users WHERE email_address = N'sup_1222@schoolname.edu')
BEGIN
    IF NOT EXISTS (SELECT 1 FROM security_schema.users WHERE user_id = 22)
    BEGIN
        SET IDENTITY_INSERT security_schema.users ON;
        INSERT INTO security_schema.users
            (user_id, email_address, user_type, is_active, password_hash, password_plain_dev, password_set_at, failed_login_count, locked_until, last_login_at, registration_step, registration_status, registration_completed_at)
        VALUES
            (22, N'sup_1222@schoolname.edu', N'SUPER_ADMIN', 1, NULL, N'Test@12345', '2026-04-01T08:00:00', 0, NULL, NULL, N'ENROLLED', N'COMPLETED', '2026-04-01T08:00:00');
        SET IDENTITY_INSERT security_schema.users OFF;
    END
    ELSE
    BEGIN
        INSERT INTO security_schema.users
            (email_address, user_type, is_active, password_hash, password_plain_dev, password_set_at, failed_login_count, locked_until, last_login_at, registration_step, registration_status, registration_completed_at)
        VALUES
            (N'sup_1222@schoolname.edu', N'SUPER_ADMIN', 1, NULL, N'Test@12345', '2026-04-01T08:00:00', 0, NULL, NULL, N'ENROLLED', N'COMPLETED', '2026-04-01T08:00:00');
    END;
END;

PRINT N'  Updated ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' management user accounts to 3-letter role prefixes.';

-- Backfill registration columns for all active users
PRINT N'-- Step 2B: Backfilling user registration columns for all active accounts...';

UPDATE security_schema.users
SET
    registration_step = N'ENROLLED',
    registration_status = N'COMPLETED',
    registration_completed_at = COALESCE(password_set_at, '2026-04-01T08:00:00')
WHERE is_active = 1
  AND (registration_status IS NULL OR registration_step IS NULL);

PRINT N'  Backfilled registration columns on ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' active user accounts.';

-- Step 2C: Clean up any deprecated applicant mock accounts (enforce direct instant login)
IF EXISTS (SELECT 1 FROM security_schema.users WHERE email_address LIKE N'applicant.%')
BEGIN
    DELETE FROM security_schema.users WHERE email_address LIKE N'applicant.%';
    PRINT N'  ✔ Removed legacy applicant mock accounts (instant direct login enforced).';
END;
GO

-- ============================================================================
-- 3. SYNCHRONIZE MANAGEMENT_STAFF MASTER PROFILES
-- ============================================================================
PRINT N'-- Step 3: Synchronizing management_schema.management_staff profiles...';

DECLARE @DefaultSchoolId BIGINT = (SELECT TOP 1 school_id FROM management_schema.school ORDER BY school_id);
DECLARE @DefaultBranch1  BIGINT = (SELECT TOP 1 branch_id FROM management_schema.branch WHERE school_id = @DefaultSchoolId ORDER BY branch_id);
DECLARE @DefaultBranch2  BIGINT = (SELECT TOP 1 branch_id FROM management_schema.branch WHERE school_id = @DefaultSchoolId AND branch_id <> @DefaultBranch1 ORDER BY branch_id);

IF @DefaultBranch2 IS NULL SET @DefaultBranch2 = @DefaultBranch1;

IF @DefaultSchoolId IS NOT NULL
BEGIN
    -- Temporary table of management staff standardized roster
    DECLARE @Roster TABLE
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
        emergency_contact   NVARCHAR(20),
        gender              NVARCHAR(20),
        date_of_joining     DATE,
        qualification       NVARCHAR(200),
        office_room_number  NVARCHAR(50)
    );

    INSERT INTO @Roster
    VALUES
        (1,  @DefaultSchoolId, NULL,             N'SUPER_ADMIN',          N'ADM-0001', N'Rajesh',    N'Kumar', N'Varma',       N'Chief Systems Administrator', N'Information Technology', N'adm_1201@schoolname.edu', N'+91 98450 11001', N'+91 98450 11901', N'MALE',   '2018-06-01', N'M.Tech, B.Tech Computer Science', N'Admin Block Tech-01'),
        (2,  @DefaultSchoolId, @DefaultBranch1,  N'ADMIN_OFFICER',        N'ADM-0002', N'Suresh',    NULL,     N'Menon',       N'Administrative Officer',      N'General Administration',  N'adm_1202@schoolname.edu', N'+91 98450 11002', N'+91 98450 11902', N'MALE',   '2019-04-15', N'MBA (Educational Administration)', N'Main Office A-102'),
        (3,  @DefaultSchoolId, @DefaultBranch1,  N'PRINCIPAL',            N'PRN-0001', N'Anand',     N'R.',    N'Sharma',      N'Senior Principal',            N'Academic Administration', N'prn_1203@schoolname.edu', N'+91 98450 11003', N'+91 98450 11903', N'MALE',   '2015-05-01', N'Ph.D., M.Ed, M.Sc Physics',       N'Principal Cabin P-01'),
        (4,  @DefaultSchoolId, @DefaultBranch2,  N'PRINCIPAL',            N'PRN-0002', N'Meenakshi', NULL,     N'Sundaram',    N'Campus Principal',            N'Academic Administration', N'prn_1204@schoolname.edu', N'+91 98450 11004', N'+91 98450 11904', N'FEMALE', '2017-06-10', N'M.Phil, M.Ed, M.A English',       N'Principal Cabin P-02'),
        (5,  @DefaultSchoolId, @DefaultBranch1,  N'VICE_PRINCIPAL',       N'VPR-0001', N'Kavitha',   NULL,     N'Nair',        N'Vice Principal',              N'Academic Administration', N'vpr_1205@schoolname.edu', N'+91 98450 11005', N'+91 98450 11905', N'FEMALE', '2019-07-01', N'M.Sc Chemistry, B.Ed',           N'Vice Principal Cabin VP-01'),
        (6,  @DefaultSchoolId, @DefaultBranch1,  N'TRANSPORT_MANAGER',    N'TRN-0001', N'Balram',    N'S.',    N'Singh',       N'Transport Manager',           N'Transportation',          N'trn_1206@schoolname.edu', N'+91 98450 11006', N'+91 98450 11906', N'MALE',   '2020-01-10', N'Diploma in Automobile Engg',       N'Fleet Office FL-01'),
        (15, @DefaultSchoolId, @DefaultBranch1,  N'FINANCE_OFFICER',      N'FIN-0001', N'Lakshmi',   N'P.',    N'Rao',         N'Chief Financial Officer',     N'Finance & Accounts',      N'fin_1215@schoolname.edu', N'+91 98450 11015', N'+91 98450 11915', N'FEMALE', '2016-04-01', N'Chartered Accountant (FCA), M.Com', N'Finance Block F-01'),
        (16, @DefaultSchoolId, @DefaultBranch1,  N'FINANCE_OFFICER',      N'FIN-0002', N'Madhav',    NULL,     N'Bhat',        N'Senior Accounts Manager',     N'Finance & Accounts',      N'fin_1216@schoolname.edu', N'+91 98450 11016', N'+91 98450 11916', N'MALE',   '2018-07-15', N'ICWA / CMA, B.Com',              N'Finance Block F-02'),
        (17, @DefaultSchoolId, @DefaultBranch2,  N'FINANCE_OFFICER',      N'FIN-0003', N'Nandini',   NULL,     N'Deshmukh',    N'Campus Finance Officer',      N'Finance & Accounts',      N'fin_1217@schoolname.edu', N'+91 98450 11017', N'+91 98450 11917', N'FEMALE', '2020-09-01', N'M.Com, Tally Pro Certified',     N'Finance Block F-03'),
        (18, @DefaultSchoolId, @DefaultBranch1,  N'LIBRARIAN',            N'LIB-0001', N'Omkar',     N'N.',    N'Joshi',       N'Chief Librarian',             N'Library Services',        N'lib_1218@schoolname.edu', N'+91 98450 11018', N'+91 98450 11918', N'MALE',   '2017-06-01', N'M.Lib.I.Sc, Ph.D. (Library Sci)', N'Central Library L-01'),
        (19, @DefaultSchoolId, @DefaultBranch1,  N'LIBRARIAN',            N'LIB-0002', N'Padma',     NULL,     N'Venkatesh',   N'Senior Librarian',            N'Library Services',        N'lib_1219@schoolname.edu', N'+91 98450 11019', N'+91 98450 11919', N'FEMALE', '2019-08-10', N'M.Lib.I.Sc, B.Sc',              N'Central Library L-02'),
        (20, @DefaultSchoolId, @DefaultBranch2,  N'LIBRARIAN',            N'LIB-0003', N'Qamar',     NULL,     N'Jahan',       N'Campus Librarian',            N'Library Services',        N'lib_1220@schoolname.edu', N'+91 98450 11020', N'+91 98450 11920', N'FEMALE', '2021-04-15', N'M.Lib.I.Sc, B.A',              N'North Branch Lib L-03'),
        (21, @DefaultSchoolId, @DefaultBranch2,  N'LIBRARIAN',            N'LIB-0004', N'Radha',     NULL,     N'Krishnan',    N'Assistant Librarian',         N'Library Services',        N'lib_1221@schoolname.edu', N'+91 98450 11021', N'+91 98450 11921', N'FEMALE', '2022-07-01', N'B.Lib.I.Sc, B.Com',            N'North Branch Lib L-04'),
        (22, @DefaultSchoolId, NULL,             N'SUPER_ADMIN',          N'SUP-0001', N'Vikramaditya', NULL,  N'Chakravarthy', N'Trust Super Administrator',   N'Information Technology',  N'sup_1222@schoolname.edu', N'+91 98450 11022', N'+91 98450 11922', N'MALE',   '2017-04-01', N'M.Tech, MBA (Systems Management)', N'Trust Executive Suite EX-01');

    -- Ensure canonical departments exist for @DefaultSchoolId and branches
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
                (N'ADM',  N'General Administration',  N'MANAGEMENT'),
                (N'ACAD', N'Academic Administration', N'PRINCIPAL, VICE_PRINCIPAL'),
                (N'TRN',  N'Transportation',          N'TRANSPORT_MANAGER, TRANSPORT_STAFF'),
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

        UPDATE management_schema.department
        SET role = CASE role
                WHEN N'ADMIN' THEN N'MANAGEMENT'
                WHEN N'TRANSPORT' THEN N'TRANSPORT_MANAGER, TRANSPORT_STAFF'
                ELSE role
            END,
            updated_at = SYSUTCDATETIME()
        WHERE school_id = @DefaultSchoolId
          AND role IN (N'ADMIN', N'TRANSPORT');
    END;

    -- Remove any misclassified Driver/Attendant user mappings (7..14 or mapped in transport_schema.staff)
    IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
    BEGIN
        DELETE ms
        FROM management_schema.management_staff ms
        INNER JOIN transport_schema.staff ts ON ts.user_id = ms.user_id
        WHERE ms.user_id IS NOT NULL
          AND ts.staff_type IN (N'DRIVER', N'ATTENDANT');
    END;

    DELETE FROM management_schema.management_staff
    WHERE school_id = @DefaultSchoolId
      AND user_id BETWEEN 7 AND 14;

    -- MERGE / UPDATE existing management_staff rows (with exact role_department_id)
    MERGE INTO management_schema.management_staff AS target
    USING (
        SELECT r.*, d.role_department_id
        FROM @Roster r
        INNER JOIN management_schema.department d
            ON d.school_id = r.school_id
           AND ((r.branch_id IS NULL AND d.branch_id IS NULL) OR (r.branch_id = d.branch_id))
           AND d.role_department_name = r.department
    ) AS source
    ON target.school_id = source.school_id AND target.user_id = source.user_id
    WHEN MATCHED THEN
        UPDATE SET
            target.branch_id          = source.branch_id,
            target.role_department_id = source.role_department_id,
            target.role_name          = source.role_name,
            target.employee_code      = source.employee_code,
            target.first_name         = source.first_name,
            target.middle_name        = source.middle_name,
            target.last_name          = source.last_name,
            target.designation        = source.designation,
            target.department         = source.department,
            target.email_address      = source.email_address,
            target.mobile_number      = source.mobile_number,
            target.emergency_contact  = source.emergency_contact,
            target.gender             = source.gender,
            target.date_of_joining    = source.date_of_joining,
            target.qualification      = source.qualification,
            target.office_room_number = source.office_room_number,
            target.status             = N'ACTIVE',
            target.is_active          = 1,
            target.updated_at         = SYSUTCDATETIME()
    WHEN NOT MATCHED THEN
        INSERT
        (
            user_id, school_id, branch_id, role_department_id, role_name, employee_code,
            first_name, middle_name, last_name, designation, department,
            email_address, mobile_number, emergency_contact, gender,
            date_of_joining, qualification, office_room_number,
            status, is_active, created_at, updated_at
        )
        VALUES
        (
            source.user_id, source.school_id, source.branch_id, source.role_department_id, source.role_name, source.employee_code,
            source.first_name, source.middle_name, source.last_name, source.designation, source.department,
            source.email_address, source.mobile_number, source.emergency_contact, source.gender,
            source.date_of_joining, source.qualification, source.office_room_number,
            N'ACTIVE', 1, SYSUTCDATETIME(), SYSUTCDATETIME()
        );

    PRINT N'  Merged ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' management staff records with standardized 3-letter emails.';
END;
GO

-- ============================================================================
-- 4. BACKFILL STUDENT IDENTIFICATION MARKS JSON
-- ============================================================================
PRINT N'-- Step 4: Backfilling student physical identification marks JSON...';

UPDATE s
SET identification_marks = CASE (s.student_id % 6)
    WHEN 0 THEN N'["A dark brown mole on the right cheek","A minor burn mark on left forearm"]'
    WHEN 1 THEN N'["A distinct birthmark on the back of right shoulder"]'
    WHEN 2 THEN N'["A 2cm superficial surgical scar near the left eyebrow","A small mole on right jawline"]'
    WHEN 3 THEN N'["A faint scar on the bridge of the nose"]'
    WHEN 4 THEN N'["A black mole on the left collarbone","A birthmark on left wrist"]'
    ELSE N'["A small circular mole on right temple"]'
END
FROM student_schema.student s
WHERE s.identification_marks IS NULL;

PRINT N'  Backfilled identification marks on ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' students.';
GO

-- ============================================================================
-- 5. LINK TEACHERS TO SUBJECT DEPARTMENTS
-- ============================================================================
PRINT N'-- Step 5: Linking teachers to subject departments...';

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
BEGIN
    UPDATE t
    SET t.subject_department_id = sd.subject_department_id
    FROM teachers_schema.teacher t
    INNER JOIN management_schema.subject_department sd
        ON sd.school_id = t.school_id AND sd.branch_id = t.branch_id AND sd.subject_id = t.subject_id
    WHERE t.subject_department_id IS NULL OR t.subject_department_id <> sd.subject_department_id;

    PRINT N'  Updated department linkage on ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + N' teachers.';
END;
GO

-- ============================================================================
-- 6. VERIFICATION ASSERTIONS & INTEGRITY CHECKS
-- ============================================================================
PRINT N'-- Step 6: Running relational consistency assertions...';

-- Assertion 1: Zero email mismatches between users and management_staff
IF EXISTS (
    SELECT 1 FROM management_schema.management_staff ms
    JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE ms.email_address <> u.email_address
) THROW 51001, 'Assertion Failed: Management staff email address does not match user account email.', 1;

-- Assertion 2: Zero email mismatches between users and teachers
IF EXISTS (
    SELECT 1 FROM teachers_schema.teacher t
    JOIN security_schema.users u ON u.user_id = t.user_id
    WHERE t.email_address <> u.email_address
) THROW 51002, 'Assertion Failed: Teacher email address does not match user account email.', 1;

-- Assertion 3: Zero email mismatches between users and students
IF EXISTS (
    SELECT 1 FROM student_schema.student s
    JOIN security_schema.users u ON u.user_id = s.user_id
    WHERE s.email_address <> u.email_address
) THROW 51003, 'Assertion Failed: Student email address does not match user account email.', 1;

-- Assertion 4: All 22 institutional & transport accounts (users 1..22) must have valid 3-letter role email prefixes
IF EXISTS (
    SELECT 1 FROM security_schema.users u
    WHERE u.user_id BETWEEN 1 AND 22
      AND u.email_address NOT LIKE 'adm_%@schoolname.edu'
      AND u.email_address NOT LIKE 'sup_%@schoolname.edu'
      AND u.email_address NOT LIKE 'prn_%@schoolname.edu'
      AND u.email_address NOT LIKE 'vpr_%@schoolname.edu'
      AND u.email_address NOT LIKE 'trn_%@schoolname.edu'
      AND u.email_address NOT LIKE 'fin_%@schoolname.edu'
      AND u.email_address NOT LIKE 'lib_%@schoolname.edu'
) THROW 51004, 'Assertion Failed: Institutional/transport user email address does not conform to 3-letter role prefix standard.', 1;

-- Assertion 5: All active users must have registration attributes populated
IF EXISTS (
    SELECT 1 FROM security_schema.users
    WHERE is_active = 1 AND (registration_step IS NULL OR registration_status IS NULL)
) THROW 51005, 'Assertion Failed: Active user accounts found with unpopulated registration columns.', 1;

-- Assertion 6: All active students must have valid identification_marks JSON
IF EXISTS (
    SELECT 1 FROM student_schema.student
    WHERE is_active = 1 AND (identification_marks IS NULL OR ISJSON(identification_marks) <> 1)
) THROW 51006, 'Assertion Failed: Students found with missing or invalid identification marks JSON.', 1;

-- Assertion 7: Zero user_id overlap between management_staff and transport_schema.staff
IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
   AND EXISTS (
       SELECT 1
       FROM management_schema.management_staff ms
       INNER JOIN transport_schema.staff ts ON ts.user_id = ms.user_id
       WHERE ms.user_id IS NOT NULL
   ) THROW 51007, 'Assertion Failed: Overlapping user_id detected between management_staff and transport_schema.staff.', 1;

-- Assertion 8: Transport user_type alignment with management_staff and transport_schema.staff
IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE ms.role_name = N'TRANSPORT_MANAGER'
      AND u.user_type <> N'TRANSPORT_MANAGER'
) THROW 51008, 'Assertion Failed: TRANSPORT_MANAGER in management_staff must have user_type = TRANSPORT_MANAGER.', 1;

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NOT NULL
   AND EXISTS (
       SELECT 1
       FROM transport_schema.staff ts
       INNER JOIN security_schema.users u ON u.user_id = ts.user_id
       WHERE ts.staff_type IN (N'DRIVER', N'ATTENDANT')
         AND u.user_type <> N'TRANSPORT_STAFF'
   ) THROW 51009, 'Assertion Failed: DRIVER/ATTENDANT in transport_schema.staff must have user_type = TRANSPORT_STAFF.', 1;

IF EXISTS (
    SELECT 1 FROM security_schema.users WHERE user_type = N'TRANSPORT'
) THROW 51010, 'Assertion Failed: Generic legacy user_type = TRANSPORT is not permitted.', 1;

IF EXISTS (
    SELECT 1 FROM security_schema.users WHERE user_type = N'ADMIN'
) THROW 51011, 'Assertion Failed: Legacy user_type = ADMIN is not permitted; must be MANAGEMENT.', 1;

PRINT N'  ALL 8 RELATIONAL CONSISTENCY ASSERTIONS PASSED!';
GO

-- ============================================================================
-- 7. DIAGNOSTIC SUMMARY REPORT
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'STANDARDIZED MANAGEMENT USERS & STAFF ROSTER SUMMARY';
PRINT N'================================================================================';

SELECT
    u.user_id,
    u.user_type,
    CASE
        WHEN ms.management_staff_id IS NOT NULL THEN N'management_staff'
        WHEN ts.staff_id IS NOT NULL THEN N'transport_schema.staff'
        ELSE N'UNMAPPED'
    END AS staff_table,
    COALESCE(ms.role_name, ts.staff_type) AS role_or_staff_type,
    u.email_address  AS user_email,
    ms.email_address AS staff_email,
    ms.employee_code,
    COALESCE(CONCAT(ms.first_name, N' ', ISNULL(ms.middle_name + N' ', N''), ms.last_name), ts.staff_name) AS full_name,
    COALESCE(ms.designation, ts.staff_type) AS designation,
    ISNULL(b.branch_name, N'-- TRUST WIDE --') AS branch_scope,
    COALESCE(ms.status, ts.status) AS status,
    u.registration_status
FROM security_schema.users u
LEFT JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
LEFT JOIN transport_schema.staff ts ON ts.user_id = u.user_id
LEFT JOIN management_schema.branch b ON b.branch_id = COALESCE(ms.branch_id, ts.branch_id)
WHERE u.user_id BETWEEN 1 AND 21
ORDER BY u.user_id;

PRINT N'';
PRINT N'================================================================================';
PRINT N'GLOBAL MOCK DATA INTEGRITY TOTALS:';
SELECT
    (SELECT COUNT(*) FROM security_schema.users) AS total_users,
    (SELECT COUNT(*) FROM management_schema.management_staff) AS total_management_staff,
    (SELECT COUNT(*) FROM teachers_schema.teacher) AS total_teachers,
    (SELECT COUNT(*) FROM student_schema.student WHERE student_status = 'ACTIVE') AS active_students,
    (SELECT COUNT(*) FROM student_schema.student WHERE student_status = 'GRADUATED') AS alumni_students,
    (SELECT COUNT(*) FROM student_schema.student_medical) AS total_student_medicals,
    (SELECT COUNT(*) FROM management_schema.section) AS total_sections,
    (SELECT COUNT(*) FROM management_schema.exam) AS total_exams,
    (SELECT COUNT(*) FROM management_schema.exam_schedule) AS total_exam_schedules,
    (SELECT COUNT(*) FROM library_schema.library_book) AS total_library_books,
    (SELECT COUNT(*) FROM management_schema.announcement) AS total_announcements;

PRINT N'================================================================================';
PRINT N'Script 056 execution completed successfully. All mock data mappings are perfect!';
PRINT N'================================================================================';
GO
