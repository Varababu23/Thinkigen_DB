/*
    Seed: 001_dev_seed
    Purpose: Local development bootstrap — admin user only

    Default dev login:
      email:    admin@thinkigen.local
      password: Admin@123  (stored in password_plain_dev for local visibility;
                            hash with bcrypt in FastAPI before production)

    Authorization: user_type + FastAPI domain rules (no SQL RBAC tables).
    Tokens: MongoDB (access + refresh).
*/

SET NOCOUNT ON;
GO

/* Admin user */
IF NOT EXISTS (SELECT 1 FROM security_schema.users WHERE email_address = N'admin@thinkigen.local')
BEGIN
    INSERT INTO security_schema.users
    (
        email_address,
        user_type,
        password_plain_dev,
        password_set_at
    )
    VALUES
    (
        N'admin@thinkigen.local',
        N'MANAGEMENT',
        N'Admin@123',
        SYSUTCDATETIME()
    );
END;
GO

/* Management Staff Master Profile for Admin */
IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
BEGIN
    DECLARE @AdminUserId BIGINT = (SELECT user_id FROM security_schema.users WHERE email_address = N'admin@thinkigen.local');
    DECLARE @DevSchoolId BIGINT = (SELECT TOP 1 school_id FROM management_schema.school ORDER BY school_id);
    DECLARE @DevDeptId   BIGINT = NULL;

    IF @DevSchoolId IS NOT NULL AND OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
    BEGIN
        SELECT TOP 1 @DevDeptId = role_department_id
        FROM management_schema.department
        WHERE school_id = @DevSchoolId
          AND branch_id IS NULL
          AND role_department_name = N'Information Technology';

        IF @DevDeptId IS NULL
        BEGIN
            INSERT INTO management_schema.department
                (school_id, branch_id, role_department_code, role_department_name, role, is_active, created_by)
            VALUES
                (@DevSchoolId, NULL, CONCAT(N'S', @DevSchoolId, N'-IT'), N'Information Technology', N'SUPER_ADMIN', 1, @AdminUserId);
            SET @DevDeptId = SCOPE_IDENTITY();
        END;
    END;

    IF @AdminUserId IS NOT NULL AND @DevSchoolId IS NOT NULL AND @DevDeptId IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM management_schema.management_staff WHERE user_id = @AdminUserId)
    BEGIN
        INSERT INTO management_schema.management_staff
        (
            user_id,
            school_id,
            branch_id,
            role_department_id,
            role_name,
            employee_code,
            first_name,
            last_name,
            designation,
            department,
            email_address,
            status,
            is_active
        )
        VALUES
        (
            @AdminUserId,
            @DevSchoolId,
            NULL,
            @DevDeptId,
            N'SUPER_ADMIN',
            N'MGT-001',
            N'Dev',
            N'Admin',
            N'System Administrator',
            N'Information Technology',
            N'admin@thinkigen.local',
            N'ACTIVE',
            1
        );
    END;
END;
GO

/* Track applied modules */
DECLARE @modules TABLE (migration_name NVARCHAR(200));
INSERT INTO @modules (migration_name) VALUES
    (N'001_schemas'), (N'002_security'), (N'003_management'), (N'004_teacher'),
    (N'005_student'), (N'006_assessment'), (N'007_announcement'), (N'008_timetable'),
    (N'009_homework'), (N'010_attendance'), (N'011_leave'), (N'012_holidays'),
    (N'013_grievance'), (N'014_library'), (N'015_transport'), (N'016_finance'),
    (N'017_exam'), (N'018_student_achievements'),
    (N'019_student_residency_and_section_class_teacher'), (N'020_alumni'),
    (N'021_student_exam_performance'), (N'022_personal_development'),
    (N'023_cultural_participation'), (N'024_teacher_designation'),
    (N'025_sports_and_grievance_department'), (N'026_teacher_leave_and_grievance'),
    (N'027_teacher_attendance'), (N'001_dev_seed');

INSERT INTO security_schema.schema_version (migration_name)
SELECT m.migration_name
FROM @modules m
WHERE NOT EXISTS (
    SELECT 1 FROM security_schema.schema_version v WHERE v.migration_name = m.migration_name
);
GO
