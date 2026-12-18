/*
    Test: 001_schema_integrity
    Purpose: Post-migration validation — objects exist, constraints, seed data

    Run after 000_run_all.sql on LOCAL / DEV only.
*/

SET NOCOUNT ON;

IF OBJECT_ID(N'tempdb..#schema_test_failures') IS NOT NULL
    DROP TABLE #schema_test_failures;

CREATE TABLE #schema_test_failures
(
    test_name NVARCHAR(200) NOT NULL,
    detail    NVARCHAR(500) NOT NULL
);

/* Expected: 67 tables across 9 schemas */
DECLARE @table_count INT;
SELECT @table_count = COUNT(*)
FROM sys.tables t
INNER JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name IN (
    N'security_schema', N'management_schema', N'student_schema', N'teachers_schema',
    N'finance_schema', N'library_schema', N'transport_schema', N'alumni_schema', N'sports_schema'
);

IF @table_count < 67
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'table_count', CONCAT(N'Expected >= 67 tables, found ', @table_count));

IF NOT EXISTS (SELECT 1 FROM security_schema.users WHERE email_address = N'admin@thinkigen.local')
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'admin_user', N'admin user missing from seed');

IF NOT EXISTS (
    SELECT 1
    FROM security_schema.users u
    WHERE u.email_address = N'admin@thinkigen.local'
      AND u.password_plain_dev IS NOT NULL
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'admin_credential', N'admin password_plain_dev missing on users row');

IF COL_LENGTH(N'security_schema.users', N'username') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_username', N'users.username must not exist');

IF OBJECT_ID(N'security_schema.user_credential', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_user_credential', N'user_credential must not exist');

IF OBJECT_ID(N'security_schema.user_refresh_token', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_refresh_token', N'user_refresh_token must not exist');

IF OBJECT_ID(N'security_schema.role', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_role', N'role table must not exist');

IF OBJECT_ID(N'security_schema.permission', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_permission', N'permission table must not exist');

IF OBJECT_ID(N'security_schema.user_scope', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_user_scope', N'user_scope must not exist');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_branch_school_scope'
      AND object_id = OBJECT_ID(N'management_schema.branch')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'scope_index_branch', N'UQ_branch_school_scope missing');

IF COL_LENGTH(N'management_schema.school_class', N'branch_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'school_class_branch_id_exists', N'branch_id column missing from management_schema.school_class');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'school_class_branch_fk', N'FK_school_class_branch foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_school_class_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'school_class_branch_scope_fk', N'FK_school_class_branch_scope composite foreign key missing');

IF EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = N'UQ_school_class_school_name'
      AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'school_class_legacy_unique', N'Legacy UQ_school_class_school_name must be replaced by UQ_school_class_branch_name');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_branch_name'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'school_class_branch_name_uq', N'UQ_school_class_branch_name unique constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_school_class_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.school_class')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'scope_index_school_class_branch', N'UQ_school_class_branch_scope missing');

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'subject_department_table', N'management_schema.subject_department table missing');

IF COL_LENGTH(N'management_schema.subject_department', N'subject_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'subject_department_pk_name', N'subject_department_id missing on management_schema.subject_department');

IF COL_LENGTH(N'management_schema.subject_department', N'subject_department_code') IS NULL
   OR COL_LENGTH(N'management_schema.subject_department', N'subject_department_name') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'subject_department_code_name', N'subject_department_code or subject_department_name missing on management_schema.subject_department');

IF OBJECT_ID(N'management_schema.department', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_table', N'management_schema.department table missing');

IF COL_LENGTH(N'management_schema.department', N'role_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_pk_name', N'role_department_id missing on management_schema.department');

IF COL_LENGTH(N'management_schema.department', N'role_department_code') IS NULL
   OR COL_LENGTH(N'management_schema.department', N'role_department_name') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_code_name', N'role_department_code or role_department_name missing on management_schema.department');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_department_school_code'
      AND object_id = OBJECT_ID(N'management_schema.department')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_school_code_uq', N'UQ_department_school_code missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_department_branch_name'
      AND object_id = OBJECT_ID(N'management_schema.department')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_branch_name_uq', N'UQ_department_branch_name missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_department_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.department')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'scope_index_department_branch', N'UQ_department_branch_scope missing');

IF COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'management_staff_role_department_id', N'role_department_id missing on management_schema.management_staff');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_management_staff_role_department_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'management_staff_role_department_fk', N'FK_management_staff_role_department_branch_scope missing');

IF COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_role_department_id', N'role_department_id missing on teachers_schema.teacher');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_teacher_role_department_branch_scope'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_role_department_fk', N'FK_teacher_role_department_branch_scope missing');

IF COL_LENGTH(N'student_schema.student', N'role_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_role_department_id', N'role_department_id missing on student_schema.student');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_student_role_department_branch_scope'
      AND parent_object_id = OBJECT_ID(N'student_schema.student')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_role_department_fk', N'FK_student_role_department_branch_scope missing');

IF COL_LENGTH(N'transport_schema.staff', N'role_department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_role_department_id', N'role_department_id missing on transport_schema.staff');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_transport_staff_role_department_branch_scope'
      AND parent_object_id = OBJECT_ID(N'transport_schema.staff')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_role_department_fk', N'FK_transport_staff_role_department_branch_scope missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_transport_staff_user_id'
      AND object_id = OBJECT_ID(N'transport_schema.staff')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_user_id_uq', N'UQ_transport_staff_user_id filtered unique index missing on transport_schema.staff');

IF COL_LENGTH(N'transport_schema.staff', N'staff_id') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_legacy_staff_id', N'Legacy column staff_id must be renamed/replaced with management_staff_id on transport_schema.staff');

IF COL_LENGTH(N'transport_schema.staff', N'management_staff_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_management_staff_id', N'management_staff_id missing on transport_schema.staff');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_transport_staff_management_staff'
      AND parent_object_id = OBJECT_ID(N'transport_schema.staff')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_management_staff_fk', N'FK_transport_staff_management_staff missing on transport_schema.staff');

IF EXISTS (
    SELECT 1
    FROM transport_schema.staff ts
    LEFT JOIN management_schema.management_staff ms ON ms.management_staff_id = ts.management_staff_id
    WHERE ms.management_staff_id IS NULL
       OR ms.role_name <> N'TRANSPORT_STAFF'
       OR ISNULL(ms.user_id, -1) <> ISNULL(ts.user_id, -1)
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_management_staff_parity', N'transport_schema.staff must map 1:1 to management_schema.management_staff (TRANSPORT_STAFF)');

IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE ms.role_name = N'TRANSPORT_MANAGER'
      AND u.user_type <> N'TRANSPORT_MANAGER'
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_manager_user_type_mismatch', N'management_staff TRANSPORT_MANAGER must map to users.user_type = TRANSPORT_MANAGER');

IF EXISTS (
    SELECT 1
    FROM transport_schema.staff ts
    INNER JOIN security_schema.users u ON u.user_id = ts.user_id
    WHERE ts.staff_type IN (N'DRIVER', N'ATTENDANT')
      AND u.user_type <> N'TRANSPORT_STAFF'
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_user_type_mismatch', N'transport_schema.staff DRIVER/ATTENDANT must map to users.user_type = TRANSPORT_STAFF');

IF EXISTS (
    SELECT 1
    FROM security_schema.users
    WHERE user_type = N'TRANSPORT'
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_transport_user_type', N'Legacy generic users.user_type = TRANSPORT is not permitted');

IF EXISTS (
    SELECT 1
    FROM management_schema.management_staff ms
    INNER JOIN security_schema.users u ON u.user_id = ms.user_id
    WHERE (ms.role_name IN (N'ADMIN_OFFICER', N'HR_ADMIN', N'IT_ADMIN') AND u.user_type <> N'MANAGEMENT')
       OR (ms.role_name = N'SUPER_ADMIN' AND u.user_type NOT IN (N'MANAGEMENT', N'SUPER_ADMIN'))
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'management_user_type_mismatch', N'management_staff administrative roles must map to users.user_type = MANAGEMENT or SUPER_ADMIN');

IF EXISTS (
    SELECT 1
    FROM security_schema.users u
    LEFT JOIN management_schema.management_staff ms ON ms.user_id = u.user_id
    LEFT JOIN management_schema.department d ON d.role_department_id = ms.role_department_id
    WHERE u.user_type = N'SUPER_ADMIN'
      AND (ms.management_staff_id IS NULL OR d.role <> N'SUPER_ADMIN')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'super_admin_department_mapping', N'users.user_type = SUPER_ADMIN must map via management_staff to department with role = SUPER_ADMIN');

IF EXISTS (
    SELECT 1
    FROM security_schema.users
    WHERE user_type = N'ADMIN'
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_admin_user_type', N'Legacy users.user_type = ADMIN is not permitted; must be MANAGEMENT');

IF EXISTS (
    SELECT 1
    FROM management_schema.department
    WHERE role IN (N'ADMIN', N'TRANSPORT')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'department_legacy_role', N'management_schema.department.role must align with users.user_type (MANAGEMENT / TRANSPORT_MANAGER, TRANSPORT_STAFF)');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_student_branch_scope'
      AND parent_object_id = OBJECT_ID(N'student_schema.student')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_scope_fk', N'FK_student_branch_scope missing');

IF OBJECT_ID(N'security_schema.user_login_attempt', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'login_attempt_table', N'user_login_attempt table missing');

IF OBJECT_ID(N'teachers_schema.assessment', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'assessment_table', N'teachers_schema.assessment table missing');

IF OBJECT_ID(N'student_schema.assessment_result', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'assessment_result_table', N'student_schema.assessment_result table missing');

IF OBJECT_ID(N'finance_schema.fee_structure_term', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'fee_structure_term', N'finance_schema.fee_structure_term table missing');

IF OBJECT_ID(N'finance_schema.student_fee_record', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_fee_record', N'finance_schema.student_fee_record table missing');

IF OBJECT_ID(N'finance_schema.fee_payment_transaction', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'fee_payment_transaction', N'finance_schema.fee_payment_transaction table missing');

IF OBJECT_ID(N'finance_schema.fee_structure_other', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_fee_structure_other', N'legacy fee_structure_other must not exist');

IF OBJECT_ID(N'finance_schema.student_term_fee_record', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_student_term_fee_record', N'legacy student_term_fee_record must not exist');

IF OBJECT_ID(N'finance_schema.student_other_fee_record', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_student_other_fee_record', N'legacy student_other_fee_record must not exist');

IF OBJECT_ID(N'finance_schema.term_fee_payment_transaction', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_term_fee_payment_transaction', N'legacy term_fee_payment_transaction must not exist');

IF OBJECT_ID(N'finance_schema.other_fee_payment_transaction', N'U') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'legacy_other_fee_payment_transaction', N'legacy other_fee_payment_transaction must not exist');

IF NOT EXISTS (SELECT 1 FROM security_schema.schema_version WHERE migration_name IN (N'002_security', N'002_security.sql'))
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'schema_version', N'schema_version not populated for 002_security');

IF OBJECT_ID(N'student_schema.grievance_history', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_history_table', N'student_schema.grievance_history table missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_grievance_status'
      AND parent_object_id = OBJECT_ID(N'student_schema.grievance')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_status_constraint', N'CK_grievance_status missing from student_schema.grievance');

IF EXISTS (
    SELECT 1 FROM student_schema.grievance
    WHERE status NOT IN (N'SUBMITTED', N'UNDER_REVIEW', N'RESOLVED')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_illegal_status', N'student_schema.grievance contains rows with disallowed status values');

IF COL_LENGTH(N'student_schema.grievance', N'department_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_department_id', N'department_id column missing from student_schema.grievance');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_grievance_history_grievance_id'
      AND object_id = OBJECT_ID(N'student_schema.grievance_history')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_history_unique', N'UQ_grievance_history_grievance_id missing');

IF NOT EXISTS (
    SELECT 1 FROM security_schema.schema_version
    WHERE migration_name IN (N'013_grievance', N'013_grievance.sql')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_migration_version', N'013_grievance not recorded in schema_version');

IF COL_LENGTH(N'management_schema.timetable_period', N'subject_topic') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'timetable_period_subject_topic', N'subject_topic column missing from management_schema.timetable_period');

IF OBJECT_ID(N'alumni_schema.alumni_profile', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'alumni_profile_table', N'alumni_schema.alumni_profile table missing');

IF COL_LENGTH(N'management_schema.announcement', N'sub_category') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_sub_category', N'management_schema.announcement sub_category column missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_sub_category'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_sub_category_check', N'CK_announcement_sub_category check constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_type'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_type_check', N'CK_announcement_type check constraint missing');

IF OBJECT_ID(N'alumni_schema.alumni_story', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'alumni_story_table', N'alumni_schema.alumni_story table missing');

IF COL_LENGTH(N'teachers_schema.homework', N'allow_late_submission') IS NOT NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'homework_allow_late_submission_dropped', N'allow_late_submission column still exists in teachers_schema.homework');

IF COL_LENGTH(N'student_schema.homework_status', N'submission_timing') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'homework_status_submission_timing_exists', N'submission_timing column missing from student_schema.homework_status');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_homework_status_submission_timing'
      AND parent_object_id = OBJECT_ID(N'student_schema.homework_status')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'homework_status_submission_timing_check', N'CK_homework_status_submission_timing constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_homework_type'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.homework')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'homework_type_check', N'CK_homework_type constraint missing');

IF COL_LENGTH(N'teachers_schema.teacher', N'designation') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_designation_exists', N'designation column missing from teachers_schema.teacher');

IF OBJECT_ID(N'student_schema.student_medical', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_medical_table', N'student_schema.student_medical table missing');

IF EXISTS (
    SELECT 1
    FROM sys.columns
    WHERE object_id = OBJECT_ID(N'teachers_schema.teacher')
      AND name = N'designation'
      AND is_nullable = 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_designation_not_null', N'designation column must be NOT NULL');

IF EXISTS (
    SELECT 1
    FROM teachers_schema.teacher t
    LEFT JOIN management_schema.subject s ON s.subject_id = t.subject_id
    WHERE t.designation IS NULL
       OR t.designation <> CONCAT(s.subject_name, ' Teacher')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_designation_match', N'teacher designation must match <subject_name> Teacher');

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'tsa_effective_from_exists', N'effective_from column missing from teachers_schema.teacher_subject_assignment');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
      AND name = N'effective_from'
      AND is_nullable = 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'tsa_effective_from_not_null', N'effective_from must be NOT NULL');

IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'tsa_effective_to_exists', N'effective_to column missing from teachers_schema.teacher_subject_assignment');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_subject_assignment_dates'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'tsa_dates_check_constraint', N'CK_teacher_subject_assignment_dates constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'tsa_active_scope_index', N'UX_teacher_subject_assignment_active_scope filtered index missing');

IF COL_LENGTH(N'management_schema.section', N'school_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_school_id_exists', N'school_id column missing from management_schema.section');

IF COL_LENGTH(N'management_schema.section', N'branch_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_id_exists', N'branch_id column missing from management_schema.section');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name IN (N'school_id', N'branch_id')
      AND is_nullable = 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_scope_not_null', N'school_id and branch_id on management_schema.section must be NOT NULL');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_school'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_school_fk', N'FK_section_school foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_branch'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_fk', N'FK_section_branch foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_scope_fk', N'FK_section_branch_scope composite foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_section_class_branch_scope'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_class_branch_scope_fk', N'FK_section_class_branch_scope composite foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_section_branch_class_name'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_class_name_uq', N'UQ_section_branch_class_name unique key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UQ_section_branch_scope'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_scope_index', N'UQ_section_branch_scope index missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_branch_active'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_branch_active_index', N'IX_section_branch_active index missing');

IF EXISTS (
    SELECT 1
    FROM management_schema.section s
    INNER JOIN management_schema.school_class sc ON sc.class_id = s.class_id
    WHERE s.school_id <> sc.school_id OR s.branch_id <> sc.branch_id
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_school_class_parity', N'management_schema.section has rows whose (school_id, branch_id) differs from school_class');

IF COL_LENGTH(N'management_schema.section', N'room_number') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_room_number_exists', N'room_number column missing from management_schema.section');

IF COL_LENGTH(N'management_schema.section', N'capacity') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_capacity_exists', N'capacity column missing from management_schema.section');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name = N'capacity'
      AND is_nullable = 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_capacity_not_null', N'capacity on management_schema.section must be NOT NULL');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_capacity_check', N'CK_section_capacity constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_room_number'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_room_number_index', N'IX_section_room_number index missing');

IF EXISTS (
    SELECT 1 FROM management_schema.section
    WHERE capacity <= 0 OR capacity > 150
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'section_capacity_valid', N'management_schema.section contains rows with invalid capacity');

IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_current_stage_exists', N'current_stage column missing from management_schema.exam');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.exam')
      AND name = N'current_stage'
      AND is_nullable = 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_current_stage_not_null', N'current_stage on management_schema.exam must be NOT NULL');

IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_stage_updated_at_exists', N'stage_updated_at column missing from management_schema.exam');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_current_stage'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_current_stage_check', N'CK_exam_current_stage constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_stage_index', N'IX_exam_academic_stage index missing');

IF EXISTS (
    SELECT 1 FROM management_schema.exam
    WHERE current_stage NOT IN (
        N'CREATE_AND_CONFIGURE',
        N'SCHEDULE_AND_ANNOUNCE',
        N'EVALUATION',
        N'PUBLISHED_RESULTS'
    )
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_current_stage_valid', N'management_schema.exam contains rows with invalid current_stage');

IF COL_LENGTH(N'library_schema.library_book', N'isbn') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_isbn_exists', N'isbn column missing from library_schema.library_book');

IF COL_LENGTH(N'library_schema.library_book', N'publisher') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_publisher_exists', N'publisher column missing from library_schema.library_book');

IF COL_LENGTH(N'library_schema.library_book', N'publication_year') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_pub_year_exists', N'publication_year column missing from library_schema.library_book');

IF COL_LENGTH(N'library_schema.library_book', N'location') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_location_exists', N'location column missing from library_schema.library_book');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_publication_year'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_pub_year_check', N'CK_library_book_publication_year constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_isbn'
      AND object_id = OBJECT_ID(N'library_schema.library_book')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_isbn_index', N'IX_library_book_isbn index missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_location'
      AND object_id = OBJECT_ID(N'library_schema.library_book')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_location_index', N'IX_library_book_location index missing');

IF EXISTS (
    SELECT 1 FROM library_schema.library_book
    WHERE publication_year < 1500 OR publication_year > YEAR(SYSUTCDATETIME()) + 1
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_book_pub_year_valid', N'library_schema.library_book contains rows with invalid publication_year');

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_amount') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_borrow_fine_amount_exists', N'fine_amount column missing from library_schema.library_book_borrow');

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_status') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_borrow_fine_status_exists', N'fine_status column missing from library_schema.library_book_borrow');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_borrow_fine_consistency'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_borrow_fine_consistency_check', N'CK_library_book_borrow_fine_consistency constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_borrow_fine_status'
      AND object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_borrow_fine_status_index', N'IX_library_book_borrow_fine_status index missing');

IF COL_LENGTH(N'finance_schema.fee_payment_transaction', N'borrow_id') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'fee_payment_transaction_borrow_id_exists', N'borrow_id column missing from finance_schema.fee_payment_transaction');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_fee_payment_transaction_library_borrow'
      AND parent_object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'fee_payment_transaction_borrow_fk', N'FK_fee_payment_transaction_library_borrow foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_borrow_id'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'fee_payment_transaction_borrow_index', N'IX_fee_payment_transaction_borrow_id index missing');

IF OBJECT_ID(N'library_schema.usp_assess_library_borrow_fine', N'P') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_assess_fine_sp_exists', N'library_schema.usp_assess_library_borrow_fine stored procedure missing');

IF OBJECT_ID(N'finance_schema.usp_pay_student_library_fine', N'P') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'finance_pay_library_fine_sp_exists', N'finance_schema.usp_pay_student_library_fine stored procedure missing');

IF EXISTS (
    SELECT 1
    FROM library_schema.library_book_borrow AS bb
    WHERE bb.fine_status = N'PAID'
      AND bb.fine_amount > 0.00
      AND NOT EXISTS (
          SELECT 1
          FROM finance_schema.fee_payment_transaction AS fpt
          WHERE fpt.borrow_id = bb.borrow_id
            AND fpt.fee_type = N'OTHER'
            AND fpt.transaction_type = N'PAYMENT'
            AND fpt.status = N'SUCCESS'
      )
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'library_paid_fine_payment_history_parity', N'PAID library fine exists without matching OTHER fee payment transaction row');

IF COL_LENGTH(N'management_schema.announcement', N'venue') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_venue_exists', N'venue column missing from management_schema.announcement');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_venue'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_venue_index', N'IX_announcement_branch_venue index missing');

IF COL_LENGTH(N'management_schema.announcement', N'priority_level') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_priority_exists', N'priority_level column missing from management_schema.announcement');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_priority_level'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_priority_check', N'CK_announcement_priority_level constraint missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_announcement_branch_priority_publish'
      AND object_id = OBJECT_ID(N'management_schema.announcement')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_priority_index', N'IX_announcement_branch_priority_publish index missing');

IF EXISTS (
    SELECT 1 FROM management_schema.announcement
    WHERE priority_level NOT IN (N'LOW', N'MEDIUM', N'HIGH', N'URGENT')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_priority_valid', N'management_schema.announcement contains rows with invalid priority_level');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_announcement_status'
      AND parent_object_id = OBJECT_ID(N'management_schema.announcement')
      AND definition LIKE N'%DRAFT%'
      AND definition LIKE N'%PUBLISHED%'
      AND definition LIKE N'%COMPLETED%'
      AND definition NOT LIKE N'%ARCHIVED%'
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_status_check', N'CK_announcement_status must allow only DRAFT, PUBLISHED, COMPLETED');

IF EXISTS (
    SELECT 1 FROM management_schema.announcement
    WHERE status NOT IN (N'DRAFT', N'PUBLISHED', N'COMPLETED')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'announcement_status_valid', N'management_schema.announcement contains rows with invalid status');

IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluated_by') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_schedule_evaluated_by_exists', N'evaluated_by column missing from management_schema.exam_schedule');

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_exam_schedule_evaluated_by'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_schedule_evaluated_by_fk', N'FK_exam_schedule_evaluated_by foreign key missing');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_evaluated_by'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_schedule_evaluated_by_index', N'IX_exam_schedule_evaluated_by index missing');

IF EXISTS (
    SELECT 1
    FROM management_schema.exam_schedule es
    LEFT JOIN teachers_schema.teacher t ON t.teacher_id = es.evaluated_by
    WHERE es.evaluated_by IS NOT NULL
      AND t.teacher_id IS NULL
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'exam_schedule_evaluated_by_valid', N'management_schema.exam_schedule contains invalid evaluated_by teacher_id');

/* Verify tables from modules 015 and 021-027 */
IF OBJECT_ID(N'transport_schema.vehicle', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_vehicle_table', N'transport_schema.vehicle table missing');

IF OBJECT_ID(N'transport_schema.staff', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_staff_table', N'transport_schema.staff table missing');

IF OBJECT_ID(N'transport_schema.vehicle_route', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_vehicle_route_table', N'transport_schema.vehicle_route table missing');

IF OBJECT_ID(N'transport_schema.vehicle_route_stop', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_vehicle_route_stop_table', N'transport_schema.vehicle_route_stop table missing');

IF OBJECT_ID(N'transport_schema.trip', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_trip_table', N'transport_schema.trip table missing');

IF OBJECT_ID(N'student_schema.transport_assignment', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'transport_assignment_table', N'student_schema.transport_assignment table missing');

IF OBJECT_ID(N'student_schema.student_exam_performance', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_exam_performance_table', N'student_schema.student_exam_performance table missing');

IF OBJECT_ID(N'student_schema.student_personality_development', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_personality_development_table', N'student_schema.student_personality_development table missing');

IF OBJECT_ID(N'student_schema.student_cultural_participation', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_cultural_participation_table', N'student_schema.student_cultural_participation table missing');

IF OBJECT_ID(N'management_schema.grievance_department', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'grievance_department_table', N'management_schema.grievance_department table missing');

IF OBJECT_ID(N'sports_schema.student_sport_history', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'student_sport_history_table', N'sports_schema.student_sport_history table missing');

IF OBJECT_ID(N'teachers_schema.teacher_leave_application', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_leave_application_table', N'teachers_schema.teacher_leave_application table missing');

IF COL_LENGTH(N'teachers_schema.teacher_leave_application', N'half_day_session') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_leave_application_half_day_session', N'half_day_session column missing on teachers_schema.teacher_leave_application');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_teacher_leave_application_half_day_session'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_leave_application')
)
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_leave_application_half_day_session_ck', N'CK_teacher_leave_application_half_day_session constraint missing');

IF OBJECT_ID(N'teachers_schema.teacher_grievance', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_grievance_table', N'teachers_schema.teacher_grievance table missing');

IF OBJECT_ID(N'teachers_schema.teacher_attendance', N'U') IS NULL
    INSERT INTO #schema_test_failures (test_name, detail)
    VALUES (N'teacher_attendance_table', N'teachers_schema.teacher_attendance table missing');

IF EXISTS (SELECT 1 FROM #schema_test_failures)
BEGIN
    SELECT test_name, detail FROM #schema_test_failures;
    DROP TABLE #schema_test_failures;
    THROW 50001, N'Schema integrity tests FAILED. See result set above.', 1;
END;

DROP TABLE #schema_test_failures;
PRINT N'Schema integrity tests PASSED (67 tables across 9 schemas, simplified security, finance 3-table model, grievance 2-table refactor, alumni, sports, teacher modules, seeds).';
GO
