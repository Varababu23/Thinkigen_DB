/* Module migration: 004_teacher.sql */
/*
    Migration: 005_teacher_master
    Purpose:   Teacher master identity within school/branch scope

    Note:      subject_id is optional primary-subject reference only.
               Authoritative teaching scope: teachers_schema.teacher_subject_assignment.
               Do not duplicate subject name on this table.
*/

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NULL
BEGIN
    CREATE TABLE teachers_schema.teacher
    (
        teacher_id         BIGINT          NOT NULL IDENTITY(1, 1),
        user_id            BIGINT          NULL,
        school_id          BIGINT          NOT NULL,
        branch_id          BIGINT          NOT NULL,
        subject_id         BIGINT          NULL,
        subject_department_id BIGINT       NULL,
        role_department_id BIGINT          NOT NULL,
        designation        VARCHAR(100)    NOT NULL,
        employee_code      NVARCHAR(50)    NOT NULL,
        first_name         NVARCHAR(100)   NOT NULL,
        middle_name        NVARCHAR(100)   NULL,
        last_name          NVARCHAR(100)   NULL,
        mobile_number      NVARCHAR(20)    NULL,
        email_address      NVARCHAR(254)   NULL,
        status             NVARCHAR(20)    NOT NULL CONSTRAINT DF_teacher_status DEFAULT (N'ACTIVE'),
        is_active          BIT             NOT NULL CONSTRAINT DF_teacher_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_teacher_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_teacher_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_teacher PRIMARY KEY CLUSTERED (teacher_id),
        CONSTRAINT UQ_teacher_school_employee_code UNIQUE NONCLUSTERED (school_id, employee_code),
        CONSTRAINT UQ_teacher_user_id UNIQUE NONCLUSTERED (user_id),
        CONSTRAINT CK_teacher_status CHECK (status IN (N'ACTIVE', N'INACTIVE', N'ON_LEAVE')),
        CONSTRAINT FK_teacher_user FOREIGN KEY (user_id) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_teacher_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_teacher_branch_scope FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_teacher_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_teacher_subject_department FOREIGN KEY (subject_department_id) REFERENCES management_schema.subject_department (subject_department_id),
        CONSTRAINT FK_teacher_role_department FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id),
        CONSTRAINT FK_teacher_role_department_branch_scope FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id),
        CONSTRAINT FK_teacher_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_teacher_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_school_branch_active' AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_school_branch_active
        ON teachers_schema.teacher (school_id, branch_id, is_active);
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
   AND COL_LENGTH(N'teachers_schema.teacher', N'department_id') IS NOT NULL
   AND COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NULL
BEGIN
    EXEC sp_rename N'teachers_schema.teacher.department_id', N'role_department_id', N'COLUMN';
END;
GO

IF COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NULL
BEGIN
    ALTER TABLE teachers_schema.teacher
        ADD role_department_id BIGINT NULL;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
   AND OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'teachers_schema.teacher', N'role_department_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM teachers_schema.teacher WHERE role_department_id IS NULL)
BEGIN
    INSERT INTO management_schema.department (school_id, branch_id, role_department_code, role_department_name, role)
    SELECT DISTINCT t.school_id, t.branch_id, CONCAT(N'B', t.branch_id, N'-TCH'), N'Teaching Faculty', N'TEACHER'
    FROM teachers_schema.teacher t
    WHERE NOT EXISTS (
        SELECT 1 FROM management_schema.department d
        WHERE d.school_id = t.school_id AND d.branch_id = t.branch_id AND d.role_department_name = N'Teaching Faculty'
    );

    UPDATE t
    SET t.role_department_id = d.role_department_id
    FROM teachers_schema.teacher t
    INNER JOIN management_schema.department d
        ON d.school_id = t.school_id
       AND d.branch_id = t.branch_id
       AND d.role_department_name = N'Teaching Faculty'
    WHERE t.role_department_id IS NULL;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
   AND OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
BEGIN
    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'teachers_schema.teacher')
          AND name = N'role_department_id'
          AND is_nullable = 1
    )
       AND NOT EXISTS (SELECT 1 FROM teachers_schema.teacher WHERE role_department_id IS NULL)
    BEGIN
        ALTER TABLE teachers_schema.teacher
            ALTER COLUMN role_department_id BIGINT NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_teacher_role_department'
          AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher
            ADD CONSTRAINT FK_teacher_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_teacher_role_department_branch_scope'
          AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher
            ADD CONSTRAINT FK_teacher_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = N'IX_teacher_role_department'
          AND object_id = OBJECT_ID(N'teachers_schema.teacher')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_teacher_role_department
            ON teachers_schema.teacher (school_id, branch_id, role_department_id, is_active);
    END;
END;
GO

IF COL_LENGTH(N'teachers_schema.teacher', N'subject_department_id') IS NULL
BEGIN
    ALTER TABLE teachers_schema.teacher
        ADD subject_department_id BIGINT NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_teacher_subject_department'
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
)
   AND OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
BEGIN
    ALTER TABLE teachers_schema.teacher
        ADD CONSTRAINT FK_teacher_subject_department
        FOREIGN KEY (subject_department_id) REFERENCES management_schema.subject_department (subject_department_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_department'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_department
        ON teachers_schema.teacher (subject_department_id)
        WHERE subject_department_id IS NOT NULL;
END;
GO

-- Add FK from subject_department to teacher for HOD if missing
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_subject_department_hod_teacher'
      AND parent_object_id = OBJECT_ID(N'management_schema.subject_department')
)
   AND OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
BEGIN
    ALTER TABLE management_schema.subject_department
        ADD CONSTRAINT FK_subject_department_hod_teacher
        FOREIGN KEY (hod_teacher_id) REFERENCES teachers_schema.teacher (teacher_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_active' AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_active
        ON teachers_schema.teacher (subject_id, is_active)
        INCLUDE (school_id, branch_id, first_name, last_name);
END;
GO

/* -------------------------------------------------------------------------- */
/* Idempotent modification for existing teachers_schema.teacher table        */
/* -------------------------------------------------------------------------- */
IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    -- A. Detect if designation column is missing; add as VARCHAR(100) NULL first
    IF COL_LENGTH(N'teachers_schema.teacher', N'designation') IS NULL
    BEGIN
        ALTER TABLE teachers_schema.teacher
            ADD designation VARCHAR(100) NULL;
    END;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    -- B. Populate designation by mapping each teacher's subject_id -> subject_name + ' Teacher'
    UPDATE t
    SET t.designation = CONCAT(s.subject_name, ' Teacher')
    FROM teachers_schema.teacher t
    INNER JOIN management_schema.subject s
        ON s.subject_id = t.subject_id
    WHERE t.designation IS NULL
       OR t.designation <> CONCAT(s.subject_name, ' Teacher');
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    -- C. Enforce NOT NULL constraint once existing records are populated
    IF EXISTS (
        SELECT 1
        FROM sys.columns
        WHERE object_id = OBJECT_ID(N'teachers_schema.teacher')
          AND name = N'designation'
          AND is_nullable = 1
    )
    BEGIN
        IF EXISTS (SELECT 1 FROM teachers_schema.teacher WHERE designation IS NULL)
        BEGIN
            THROW 50001, N'Cannot alter designation to NOT NULL: unmapped teachers exist with NULL designation.', 1;
        END;

        ALTER TABLE teachers_schema.teacher
            ALTER COLUMN designation VARCHAR(100) NOT NULL;
    END;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    -- D. Validation: ensure every teacher has a non-NULL designation matching their subject_id mapping
    IF EXISTS (
        SELECT 1
        FROM teachers_schema.teacher t
        LEFT JOIN management_schema.subject s
            ON s.subject_id = t.subject_id
        WHERE t.designation IS NULL
           OR t.designation <> CONCAT(s.subject_name, ' Teacher')
    )
    BEGIN
        THROW 50002, N'Validation failed: One or more teachers have a NULL or mismatched designation.', 1;
    END;
END;
GO


/* -------------------------------------------------------------------------- */
/* teachers_schema.teacher_subject_assignment                                 */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'teachers_schema.teacher_subject_assignment', N'U') IS NULL
BEGIN
    CREATE TABLE teachers_schema.teacher_subject_assignment
    (
        teacher_subject_assignment_id  BIGINT          NOT NULL IDENTITY(1, 1),
        school_id                      BIGINT          NOT NULL,
        branch_id                      BIGINT          NOT NULL,
        academic_year_id               BIGINT          NOT NULL,
        class_id                       BIGINT          NOT NULL,
        section_id                     BIGINT          NOT NULL,
        class_subject_id               BIGINT          NOT NULL,
        subject_id                     BIGINT          NOT NULL,
        teacher_id                     BIGINT          NOT NULL,
        effective_from                 DATE            NOT NULL CONSTRAINT DF_teacher_subject_assignment_effective_from DEFAULT (CAST(SYSUTCDATETIME() AS DATE)),
        effective_to                   DATE            NULL,
        is_active                      BIT             NOT NULL CONSTRAINT DF_teacher_subject_assignment_is_active DEFAULT (1),
        created_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_teacher_subject_assignment_created_at DEFAULT (SYSUTCDATETIME()),
        created_by                     BIGINT          NOT NULL,
        updated_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_teacher_subject_assignment_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by                     BIGINT          NULL,
        row_version                    ROWVERSION      NOT NULL,
        CONSTRAINT PK_teacher_subject_assignment PRIMARY KEY CLUSTERED (teacher_subject_assignment_id),
        CONSTRAINT CK_teacher_subject_assignment_dates CHECK (effective_to IS NULL OR effective_to >= effective_from),
        CONSTRAINT FK_teacher_subject_assignment_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_teacher_subject_assignment_branch_scope FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_teacher_subject_assignment_academic_year_scope FOREIGN KEY (school_id, academic_year_id) REFERENCES management_schema.academic_year (school_id, academic_year_id),
        CONSTRAINT FK_teacher_subject_assignment_class_scope FOREIGN KEY (school_id, class_id) REFERENCES management_schema.school_class (school_id, class_id),
        CONSTRAINT FK_teacher_subject_assignment_section_scope FOREIGN KEY (class_id, section_id) REFERENCES management_schema.section (class_id, section_id),
        CONSTRAINT FK_teacher_subject_assignment_class_subject FOREIGN KEY (class_subject_id) REFERENCES management_schema.class_subject (class_subject_id),
        CONSTRAINT FK_teacher_subject_assignment_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_teacher_subject_assignment_teacher FOREIGN KEY (teacher_id) REFERENCES teachers_schema.teacher (teacher_id),
        CONSTRAINT FK_teacher_subject_assignment_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_teacher_subject_assignment_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher_subject_assignment', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_from') IS NULL
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            ADD effective_from DATE NULL;
    END;

    IF COL_LENGTH(N'teachers_schema.teacher_subject_assignment', N'effective_to') IS NULL
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            ADD effective_to DATE NULL;
    END;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher_subject_assignment', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM teachers_schema.teacher_subject_assignment WHERE effective_from IS NULL)
BEGIN
    UPDATE tsa
    SET tsa.effective_from = COALESCE(ay.start_date, CAST(tsa.created_at AS DATE)),
        tsa.effective_to   = ay.end_date
    FROM teachers_schema.teacher_subject_assignment tsa
    LEFT JOIN management_schema.academic_year ay
        ON ay.school_id = tsa.school_id
       AND ay.academic_year_id = tsa.academic_year_id
    WHERE tsa.effective_from IS NULL;
END;
GO

IF OBJECT_ID(N'teachers_schema.teacher_subject_assignment', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints
        WHERE name = N'DF_teacher_subject_assignment_effective_from'
          AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            ADD CONSTRAINT DF_teacher_subject_assignment_effective_from DEFAULT (CAST(SYSUTCDATETIME() AS DATE)) FOR effective_from;
    END;

    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
          AND name = N'effective_from'
          AND is_nullable = 1
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            ALTER COLUMN effective_from DATE NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_teacher_subject_assignment_dates'
          AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            WITH CHECK ADD CONSTRAINT CK_teacher_subject_assignment_dates
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END;

    IF EXISTS (
        SELECT 1 FROM sys.key_constraints
        WHERE name = N'UQ_teacher_subject_assignment_scope'
          AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
    )
    BEGIN
        ALTER TABLE teachers_schema.teacher_subject_assignment
            DROP CONSTRAINT UQ_teacher_subject_assignment_scope;
    END;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_teacher_subject_assignment_active_scope'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UX_teacher_subject_assignment_active_scope
        ON teachers_schema.teacher_subject_assignment
        (school_id, branch_id, academic_year_id, class_id, section_id, subject_id)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_dates'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_assignment_dates
        ON teachers_schema.teacher_subject_assignment
        (class_id, section_id, subject_id, effective_from, effective_to)
        INCLUDE (teacher_id, is_active);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_teacher_active'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_assignment_teacher_active
        ON teachers_schema.teacher_subject_assignment (teacher_id, is_active)
        INCLUDE (school_id, branch_id, academic_year_id, class_id, section_id, subject_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_teacher_subject_assignment_section_active'
      AND object_id = OBJECT_ID(N'teachers_schema.teacher_subject_assignment')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_assignment_section_active
        ON teachers_schema.teacher_subject_assignment
        (school_id, branch_id, academic_year_id, class_id, section_id, is_active)
        INCLUDE (subject_id, teacher_id);
END;
GO

