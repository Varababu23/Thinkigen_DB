/* Module migration: 003_management.sql */
/*
    Migration: 003_management_masters
    Purpose:   Institutional master data required by student_schema.student foreign keys
*/

IF OBJECT_ID(N'management_schema.school', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.school
    (
        school_id          BIGINT          NOT NULL IDENTITY(1, 1),
        school_code        NVARCHAR(50)    NOT NULL,
        school_name        NVARCHAR(150)   NOT NULL,
        is_active          BIT             NOT NULL CONSTRAINT DF_school_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_school_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_school_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_school PRIMARY KEY CLUSTERED (school_id),
        CONSTRAINT UQ_school_code UNIQUE NONCLUSTERED (school_code),
        CONSTRAINT FK_school_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_school_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.branch', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.branch
    (
        branch_id          BIGINT          NOT NULL IDENTITY(1, 1),
        school_id          BIGINT          NOT NULL,
        branch_code        NVARCHAR(50)    NOT NULL,
        branch_name        NVARCHAR(150)   NOT NULL,
        is_active          BIT             NOT NULL CONSTRAINT DF_branch_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_branch_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_branch_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_branch PRIMARY KEY CLUSTERED (branch_id),
        CONSTRAINT UQ_branch_school_code UNIQUE NONCLUSTERED (school_id, branch_code),
        CONSTRAINT FK_branch_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_branch_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_branch_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.branch', N'U') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.indexes
       WHERE name = N'UQ_branch_school_scope'
         AND object_id = OBJECT_ID(N'management_schema.branch')
   )
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope
        ON management_schema.branch (school_id, branch_id);
END;
GO

IF OBJECT_ID(N'management_schema.academic_year', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.academic_year
    (
        academic_year_id   BIGINT          NOT NULL IDENTITY(1, 1),
        school_id          BIGINT          NOT NULL,
        year_name          NVARCHAR(50)    NOT NULL,
        start_date         DATE            NOT NULL,
        end_date           DATE            NOT NULL,
        is_current         BIT             NOT NULL CONSTRAINT DF_academic_year_is_current DEFAULT (0),
        is_active          BIT             NOT NULL CONSTRAINT DF_academic_year_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_academic_year_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_academic_year_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_academic_year PRIMARY KEY CLUSTERED (academic_year_id),
        CONSTRAINT UQ_academic_year_school_name UNIQUE NONCLUSTERED (school_id, year_name),
        CONSTRAINT CK_academic_year_dates CHECK (end_date >= start_date),
        CONSTRAINT FK_academic_year_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_academic_year_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_academic_year_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.school_class
    (
        class_id           BIGINT          NOT NULL IDENTITY(1, 1),
        school_id          BIGINT          NOT NULL,
        branch_id          BIGINT          NOT NULL,
        class_name         NVARCHAR(150)   NOT NULL,
        display_order      INT             NULL,
        is_active          BIT             NOT NULL CONSTRAINT DF_school_class_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_school_class_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_school_class_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_school_class PRIMARY KEY CLUSTERED (class_id),
        CONSTRAINT UQ_school_class_branch_name UNIQUE NONCLUSTERED (school_id, branch_id, class_name),
        CONSTRAINT FK_school_class_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_school_class_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_school_class_branch_scope FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_school_class_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_school_class_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.school_class', N'branch_id') IS NULL
BEGIN
    ALTER TABLE management_schema.school_class
        ADD branch_id BIGINT NULL;
END;
GO

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.school_class', N'branch_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM management_schema.school_class WHERE branch_id IS NULL)
BEGIN
    CREATE TABLE #sc_branch_hint (
        class_id  BIGINT NOT NULL,
        branch_id BIGINT NOT NULL
    );

    IF OBJECT_ID(N'management_schema.class_subject', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT cs.class_id, cs.branch_id
            FROM management_schema.class_subject cs
            WHERE cs.branch_id IS NOT NULL;';

    IF OBJECT_ID(N'student_schema.student', N'U') IS NOT NULL
        EXEC sp_executesql N'
            INSERT INTO #sc_branch_hint (class_id, branch_id)
            SELECT st.class_id, st.branch_id
            FROM student_schema.student st
            WHERE st.branch_id IS NOT NULL AND st.class_id IS NOT NULL;';

    ;WITH RankedHint AS (
        SELECT
            class_id,
            branch_id,
            ROW_NUMBER() OVER (PARTITION BY class_id ORDER BY COUNT(*) DESC, branch_id ASC) AS rn
        FROM #sc_branch_hint
        GROUP BY class_id, branch_id
    ),
    InferredBranch AS (
        SELECT
            sc.class_id,
            COALESCE(
                CASE
                    WHEN sc.class_name LIKE N'% - Central' THEN (SELECT TOP 1 b.branch_id FROM management_schema.branch b WHERE b.school_id = sc.school_id AND (b.branch_code = N'BR-01' OR b.branch_name LIKE N'Central%') ORDER BY b.branch_id)
                    WHEN sc.class_name LIKE N'% - North'   THEN (SELECT TOP 1 b.branch_id FROM management_schema.branch b WHERE b.school_id = sc.school_id AND (b.branch_code = N'BR-02' OR b.branch_name LIKE N'North%') ORDER BY b.branch_id)
                    WHEN sc.class_name LIKE N'% - City'    THEN (SELECT TOP 1 b.branch_id FROM management_schema.branch b WHERE b.school_id = sc.school_id AND b.branch_name LIKE N'City%' ORDER BY b.branch_id)
                    WHEN sc.class_name LIKE N'% - Lake'    THEN (SELECT TOP 1 b.branch_id FROM management_schema.branch b WHERE b.school_id = sc.school_id AND b.branch_name LIKE N'Lake%' ORDER BY b.branch_id)
                END,
                (SELECT rh.branch_id FROM RankedHint rh WHERE rh.class_id = sc.class_id AND rh.rn = 1),
                (SELECT TOP 1 b.branch_id FROM management_schema.branch b WHERE b.school_id = sc.school_id ORDER BY b.branch_id ASC)
            ) AS target_branch_id
        FROM management_schema.school_class sc
        WHERE sc.branch_id IS NULL
    )
    UPDATE sc
    SET sc.branch_id = ib.target_branch_id
    FROM management_schema.school_class sc
    INNER JOIN InferredBranch ib ON ib.class_id = sc.class_id
    WHERE sc.branch_id IS NULL
      AND ib.target_branch_id IS NOT NULL;

    DROP TABLE #sc_branch_hint;
END;
GO

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NOT NULL
BEGIN
    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'management_schema.school_class')
          AND name = N'branch_id'
          AND is_nullable = 1
    )
       AND NOT EXISTS (SELECT 1 FROM management_schema.school_class WHERE branch_id IS NULL)
    BEGIN
        ALTER TABLE management_schema.school_class
            ALTER COLUMN branch_id BIGINT NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_school_class_branch'
          AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
    )
    BEGIN
        ALTER TABLE management_schema.school_class
            ADD CONSTRAINT FK_school_class_branch
            FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_school_class_branch_scope'
          AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
    )
       AND EXISTS (
           SELECT 1 FROM sys.indexes
           WHERE name = N'UQ_branch_school_scope'
             AND object_id = OBJECT_ID(N'management_schema.branch')
       )
    BEGIN
        ALTER TABLE management_schema.school_class
            ADD CONSTRAINT FK_school_class_branch_scope
            FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id);
    END;

    IF EXISTS (
        SELECT 1 FROM sys.key_constraints
        WHERE name = N'UQ_school_class_school_name'
          AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
    )
    BEGIN
        ALTER TABLE management_schema.school_class
            DROP CONSTRAINT UQ_school_class_school_name;
    END;
    ELSE IF EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = N'UQ_school_class_school_name'
          AND object_id = OBJECT_ID(N'management_schema.school_class')
    )
    BEGIN
        DROP INDEX UQ_school_class_school_name ON management_schema.school_class;
    END;

    ;WITH Renamed AS (
        SELECT
            sc.class_id,
            sc.school_id,
            sc.branch_id,
            CASE
                WHEN sc.class_name LIKE N'Class [0-9]% - %'
                    THEN RTRIM(LEFT(sc.class_name, CHARINDEX(N' - ', sc.class_name) - 1))
                ELSE sc.class_name
            END AS clean_name
        FROM management_schema.school_class sc
    )
    UPDATE sc
    SET sc.class_name = r.clean_name,
        sc.updated_at = SYSUTCDATETIME()
    FROM management_schema.school_class sc
    INNER JOIN Renamed r ON r.class_id = sc.class_id
    WHERE r.clean_name <> sc.class_name
      AND NOT EXISTS (
          SELECT 1 FROM management_schema.school_class dup
          WHERE dup.school_id = sc.school_id
            AND dup.branch_id = sc.branch_id
            AND dup.class_name = r.clean_name
            AND dup.class_id <> sc.class_id
      );

    IF NOT EXISTS (
        SELECT 1 FROM sys.key_constraints
        WHERE name = N'UQ_school_class_branch_name'
          AND parent_object_id = OBJECT_ID(N'management_schema.school_class')
    )
       AND NOT EXISTS (
           SELECT 1 FROM sys.indexes
           WHERE name = N'UQ_school_class_branch_name'
             AND object_id = OBJECT_ID(N'management_schema.school_class')
       )
    BEGIN
        ALTER TABLE management_schema.school_class
            ADD CONSTRAINT UQ_school_class_branch_name UNIQUE NONCLUSTERED (school_id, branch_id, class_name);
    END;
END;
GO

IF OBJECT_ID(N'management_schema.section', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.section
    (
        section_id         BIGINT          NOT NULL IDENTITY(1, 1),
        class_id           BIGINT          NOT NULL,
        section_name       NVARCHAR(50)    NOT NULL,
        room_number        NVARCHAR(50)    NULL,
        capacity           INT             NOT NULL CONSTRAINT DF_section_capacity DEFAULT (40),
        is_active          BIT             NOT NULL CONSTRAINT DF_section_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_section_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_section_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_section PRIMARY KEY CLUSTERED (section_id),
        CONSTRAINT UQ_section_class_name UNIQUE NONCLUSTERED (class_id, section_name),
        CONSTRAINT CK_section_capacity CHECK (capacity > 0 AND capacity <= 150),
        CONSTRAINT FK_section_class FOREIGN KEY (class_id) REFERENCES management_schema.school_class (class_id),
        CONSTRAINT FK_section_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_section_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.section', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    IF COL_LENGTH(N'management_schema.section', N'room_number') IS NULL
    BEGIN
        ALTER TABLE management_schema.section
            ADD room_number NVARCHAR(50) NULL;
    END;

    IF COL_LENGTH(N'management_schema.section', N'capacity') IS NULL
    BEGIN
        ALTER TABLE management_schema.section
            ADD capacity INT NULL;
    END;
END;
GO

IF OBJECT_ID(N'management_schema.section', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM management_schema.section WHERE capacity IS NULL OR room_number IS NULL)
BEGIN
    UPDATE management_schema.section
    SET capacity = 40
    WHERE capacity IS NULL;

    UPDATE management_schema.section
    SET room_number = CASE
        WHEN section_id BETWEEN 1 AND 10  THEN CAST(100 + section_id AS NVARCHAR(50))
        WHEN section_id BETWEEN 11 AND 20 THEN CAST(200 + (section_id - 10) AS NVARCHAR(50))
        WHEN section_id BETWEEN 21 AND 30 THEN CAST(300 + (section_id - 20) AS NVARCHAR(50))
        WHEN section_id BETWEEN 31 AND 40 THEN CAST(400 + (section_id - 30) AS NVARCHAR(50))
        ELSE CAST(100 + section_id AS NVARCHAR(50))
    END
    WHERE room_number IS NULL;
END;
GO

IF OBJECT_ID(N'management_schema.section', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints
        WHERE name = N'DF_section_capacity'
          AND parent_object_id = OBJECT_ID(N'management_schema.section')
    )
    BEGIN
        ALTER TABLE management_schema.section
            ADD CONSTRAINT DF_section_capacity DEFAULT (40) FOR capacity;
    END;

    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'management_schema.section')
          AND name = N'capacity'
          AND is_nullable = 1
    )
    BEGIN
        ALTER TABLE management_schema.section
            ALTER COLUMN capacity INT NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_section_capacity'
          AND parent_object_id = OBJECT_ID(N'management_schema.section')
    )
    BEGIN
        ALTER TABLE management_schema.section
            WITH CHECK ADD CONSTRAINT CK_section_capacity
            CHECK (capacity > 0 AND capacity <= 150);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = N'IX_section_room_number'
          AND object_id = OBJECT_ID(N'management_schema.section')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_section_room_number
            ON management_schema.section (room_number)
            WHERE room_number IS NOT NULL;
    END;
END;
GO

IF OBJECT_ID(N'management_schema.subject', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.subject
    (
        subject_id         BIGINT          NOT NULL IDENTITY(1, 1),
        school_id          BIGINT          NOT NULL,
        subject_code       NVARCHAR(50)    NOT NULL,
        subject_name       NVARCHAR(150)   NOT NULL,
        is_active          BIT             NOT NULL CONSTRAINT DF_subject_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_subject PRIMARY KEY CLUSTERED (subject_id),
        CONSTRAINT UQ_subject_school_code UNIQUE NONCLUSTERED (school_id, subject_code),
        CONSTRAINT FK_subject_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_subject_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

/*
    Migration: 020_class_subject_teacher_assignment
    Purpose:   Class-wise subject curriculum and section-level teacher assignment

    Design notes:
    - management_schema.class_subject = which subjects a class offers (school/branch/year/class)
    - teachers_schema.teacher_subject_assignment = which teacher teaches each subject per section
    - UI assigns master subjects (management_schema.subject) to classes, then assigns teachers per section
    - Students inherit subjects from class/section scope (student.class_id + student.section_id)
    - Course completion % is NOT stored here â€” syllabus in MongoDB; progress via timetable + API

    Rollback:
    - DROP TABLE teachers_schema.teacher_subject_assignment;
    - DROP TABLE management_schema.class_subject;
*/

/* -------------------------------------------------------------------------- */
/* management_schema.class_subject                                            */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.class_subject', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.class_subject
    (
        class_subject_id       BIGINT          NOT NULL IDENTITY(1, 1),
        school_id              BIGINT          NOT NULL,
        branch_id              BIGINT          NOT NULL,
        academic_year_id       BIGINT          NOT NULL,
        class_id               BIGINT          NOT NULL,
        subject_id             BIGINT          NOT NULL,
        is_active              BIT             NOT NULL CONSTRAINT DF_class_subject_is_active DEFAULT (1),
        created_at             DATETIME2(0)    NOT NULL CONSTRAINT DF_class_subject_created_at DEFAULT (SYSUTCDATETIME()),
        created_by             BIGINT          NOT NULL,
        updated_at             DATETIME2(0)    NOT NULL CONSTRAINT DF_class_subject_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by             BIGINT          NULL,
        row_version            ROWVERSION      NOT NULL,
        CONSTRAINT PK_class_subject PRIMARY KEY CLUSTERED (class_subject_id),
        CONSTRAINT UQ_class_subject_scope UNIQUE NONCLUSTERED
            (school_id, branch_id, academic_year_id, class_id, subject_id),
        CONSTRAINT FK_class_subject_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_class_subject_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_class_subject_academic_year FOREIGN KEY (academic_year_id) REFERENCES management_schema.academic_year (academic_year_id),
        CONSTRAINT FK_class_subject_class FOREIGN KEY (class_id) REFERENCES management_schema.school_class (class_id),
        CONSTRAINT FK_class_subject_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_class_subject_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_class_subject_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_class_subject_class_active'
      AND object_id = OBJECT_ID(N'management_schema.class_subject')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_class_subject_class_active
        ON management_schema.class_subject
        (school_id, branch_id, academic_year_id, class_id, is_active)
        INCLUDE (subject_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_class_subject_subject_active'
      AND object_id = OBJECT_ID(N'management_schema.class_subject')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_class_subject_subject_active
        ON management_schema.class_subject (subject_id, is_active)
        INCLUDE (school_id, branch_id, academic_year_id, class_id);
END;
GO

/* Scope composite unique keys (enable child composite FK enforcement) */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_branch_school_scope' AND object_id = OBJECT_ID(N'management_schema.branch'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope ON management_schema.branch (school_id, branch_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_academic_year_school_scope' AND object_id = OBJECT_ID(N'management_schema.academic_year'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_academic_year_school_scope ON management_schema.academic_year (school_id, academic_year_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_school_class_school_scope' AND object_id = OBJECT_ID(N'management_schema.school_class'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_school_class_school_scope ON management_schema.school_class (school_id, class_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_school_class_branch_scope' AND object_id = OBJECT_ID(N'management_schema.school_class'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_school_class_branch_scope ON management_schema.school_class (school_id, branch_id, class_id);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_school_class_branch_active' AND object_id = OBJECT_ID(N'management_schema.school_class'))
    CREATE NONCLUSTERED INDEX IX_school_class_branch_active
        ON management_schema.school_class (school_id, branch_id, is_active, display_order)
        INCLUDE (class_id, class_name);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_section_class_scope' AND object_id = OBJECT_ID(N'management_schema.section'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_section_class_scope ON management_schema.section (class_id, section_id);
GO

/* -------------------------------------------------------------------------- */
/* management_schema.subject_department                                       */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.subject_department
    (
        subject_department_id   BIGINT          NOT NULL IDENTITY(1, 1),
        school_id               BIGINT          NOT NULL,
        branch_id               BIGINT          NOT NULL,
        subject_id              BIGINT          NOT NULL,
        subject_department_code NVARCHAR(50)    NOT NULL,
        subject_department_name NVARCHAR(150)   NOT NULL,
        hod_teacher_id        BIGINT          NULL,
        hod_user_id           BIGINT          NULL,
        teacher_ids           NVARCHAR(MAX)   NULL,
        user_ids              NVARCHAR(MAX)   NULL,
        teacher_names         NVARCHAR(MAX)   NULL,
        is_active             BIT             NOT NULL CONSTRAINT DF_subject_department_is_active DEFAULT (1),
        created_at            DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_created_at DEFAULT (SYSUTCDATETIME()),
        created_by            BIGINT          NULL,
        updated_at            DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by            BIGINT          NULL,
        row_version           ROWVERSION      NOT NULL,
        CONSTRAINT PK_subject_department PRIMARY KEY CLUSTERED (subject_department_id),
        CONSTRAINT UQ_subject_department_scope UNIQUE NONCLUSTERED (school_id, branch_id, subject_id),
        CONSTRAINT UQ_subject_department_branch_code UNIQUE NONCLUSTERED (school_id, branch_id, subject_department_code),
        CONSTRAINT FK_subject_department_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_subject_department_branch FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_subject_department_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_subject_department_hod_user FOREIGN KEY (hod_user_id) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT CK_subject_department_teacher_ids_json CHECK (teacher_ids IS NULL OR ISJSON(teacher_ids) = 1),
        CONSTRAINT CK_subject_department_user_ids_json CHECK (user_ids IS NULL OR ISJSON(user_ids) = 1),
        CONSTRAINT CK_subject_department_teacher_names_json CHECK (teacher_names IS NULL OR ISJSON(teacher_names) = 1)
    );
END;
GO

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'department_id') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'subject_department_id') IS NULL
BEGIN
    EXEC sp_rename N'management_schema.subject_department.department_id', N'subject_department_id', N'COLUMN';
END;
GO

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'department_code') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'subject_department_code') IS NULL
BEGIN
    EXEC sp_rename N'management_schema.subject_department.department_code', N'subject_department_code', N'COLUMN';
END;
GO

IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'department_name') IS NOT NULL
   AND COL_LENGTH(N'management_schema.subject_department', N'subject_department_name') IS NULL
BEGIN
    EXEC sp_rename N'management_schema.subject_department.department_name', N'subject_department_name', N'COLUMN';
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_subject_department_branch_active' AND object_id = OBJECT_ID(N'management_schema.subject_department'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_subject_department_branch_active 
        ON management_schema.subject_department (branch_id, is_active) 
        INCLUDE (subject_id, subject_department_name);
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_subject_department_subject_active' AND object_id = OBJECT_ID(N'management_schema.subject_department'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_subject_department_subject_active 
        ON management_schema.subject_department (subject_id, is_active) 
        INCLUDE (branch_id, subject_department_name);
END;
GO

/* -------------------------------------------------------------------------- */
/* management_schema.department (Single Institutional Department Master)      */
/* -------------------------------------------------------------------------- */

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
END;
GO

IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'department_id') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'role_department_id') IS NULL
BEGIN
    EXEC sp_rename N'management_schema.department.department_id', N'role_department_id', N'COLUMN';
END;
GO

IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'department_code') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'role_department_code') IS NULL
BEGIN
    DECLARE @DropDeptCodeChecks NVARCHAR(MAX) = N'';
    SELECT @DropDeptCodeChecks = @DropDeptCodeChecks
        + N'ALTER TABLE management_schema.department DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';' + CHAR(10)
    FROM sys.check_constraints cc
    WHERE cc.parent_object_id = OBJECT_ID(N'management_schema.department')
      AND (cc.name = N'CK_department_code_upper' OR cc.definition LIKE N'%department_code%');
    IF LEN(@DropDeptCodeChecks) > 0
        EXEC sp_executesql @DropDeptCodeChecks;

    EXEC sp_rename N'management_schema.department.department_code', N'role_department_code', N'COLUMN';
END;
GO

IF OBJECT_ID(N'management_schema.department', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'department_name') IS NOT NULL
   AND COL_LENGTH(N'management_schema.department', N'role_department_name') IS NULL
BEGIN
    DECLARE @DropDeptNameChecks NVARCHAR(MAX) = N'';
    SELECT @DropDeptNameChecks = @DropDeptNameChecks
        + N'ALTER TABLE management_schema.department DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';' + CHAR(10)
    FROM sys.check_constraints cc
    WHERE cc.parent_object_id = OBJECT_ID(N'management_schema.department')
      AND (cc.name = N'CK_department_name_not_blank' OR cc.definition LIKE N'%department_name%');
    IF LEN(@DropDeptNameChecks) > 0
        EXEC sp_executesql @DropDeptNameChecks;

    EXEC sp_rename N'management_schema.department.department_name', N'role_department_name', N'COLUMN';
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
GO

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

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_department_scope_active' AND object_id = OBJECT_ID(N'management_schema.department'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_department_scope_active
        ON management_schema.department (school_id, branch_id, is_active)
        INCLUDE (role_department_id, role_department_code, role_department_name, role);
END;
GO

/* -------------------------------------------------------------------------- */
/* management_schema.management_staff                                         */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.management_staff
    (
        management_staff_id BIGINT          NOT NULL IDENTITY(1, 1),
        user_id             BIGINT          NULL,
        school_id           BIGINT          NOT NULL,
        branch_id           BIGINT          NULL,
        role_department_id  BIGINT          NOT NULL,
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
        CONSTRAINT FK_management_staff_role_department FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id),
        CONSTRAINT FK_management_staff_role_department_scope FOREIGN KEY (school_id, role_department_id) REFERENCES management_schema.department (school_id, role_department_id),
        CONSTRAINT FK_management_staff_role_department_branch_scope FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id),
        CONSTRAINT FK_management_staff_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_management_staff_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.management_staff', N'department_id') IS NOT NULL
   AND COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NULL
BEGIN
    EXEC sp_rename N'management_schema.management_staff.department_id', N'role_department_id', N'COLUMN';
END;
GO

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NULL
BEGIN
    ALTER TABLE management_schema.management_staff
        ADD role_department_id BIGINT NULL;
END;
GO

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.management_staff', N'role_department_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM management_schema.management_staff WHERE role_department_id IS NULL)
BEGIN
    -- Seed canonical departments for any existing schools & branches missing them
    INSERT INTO management_schema.department (school_id, branch_id, role_department_code, role_department_name, role)
    SELECT s.school_id, NULL, CONCAT(N'S', s.school_id, N'-IT'), N'Information Technology', N'SUPER_ADMIN'
    FROM management_schema.school s
    WHERE NOT EXISTS (
        SELECT 1 FROM management_schema.department d
        WHERE d.school_id = s.school_id AND d.branch_id IS NULL AND d.role_department_name = N'Information Technology'
    );

    INSERT INTO management_schema.department (school_id, branch_id, role_department_code, role_department_name, role)
    SELECT b.school_id, b.branch_id, CONCAT(N'B', b.branch_id, N'-', tpl.code_suffix), tpl.role_department_name, tpl.role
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
        SELECT 1 FROM management_schema.department d
        WHERE d.school_id = b.school_id AND d.branch_id = b.branch_id AND d.role_department_name = tpl.role_department_name
    );

    UPDATE ms
    SET ms.role_department_id = d.role_department_id,
        ms.department = d.role_department_name
    FROM management_schema.management_staff ms
    INNER JOIN management_schema.department d
        ON d.school_id = ms.school_id
       AND ((ms.branch_id IS NULL AND d.branch_id IS NULL) OR (ms.branch_id = d.branch_id))
       AND d.role_department_name = CASE
           WHEN ms.branch_id IS NULL AND ms.role_name = N'SUPER_ADMIN' THEN N'Information Technology'
           WHEN ms.role_name IN (N'SUPER_ADMIN', N'IT_ADMIN') THEN N'Information Technology'
           WHEN ms.role_name IN (N'PRINCIPAL', N'VICE_PRINCIPAL', N'BRANCH_HEAD', N'ACADEMIC_COORDINATOR', N'EXAM_CONTROLLER', N'CHAIRMAN', N'DIRECTOR', N'TRUSTEE', N'SPORTS_OFFICER') THEN N'Academic Administration'
           WHEN ms.role_name = N'TRANSPORT_MANAGER' THEN N'Transportation'
           WHEN ms.role_name = N'FINANCE_OFFICER' THEN N'Finance & Accounts'
           WHEN ms.role_name = N'LIBRARIAN' THEN N'Library Services'
           ELSE N'General Administration'
       END
    WHERE ms.role_department_id IS NULL;
END;
GO

IF OBJECT_ID(N'management_schema.management_staff', N'U') IS NOT NULL
BEGIN
    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'management_schema.management_staff')
          AND name = N'role_department_id'
          AND is_nullable = 1
    )
       AND NOT EXISTS (SELECT 1 FROM management_schema.management_staff WHERE role_department_id IS NULL)
    BEGIN
        ALTER TABLE management_schema.management_staff
            ALTER COLUMN role_department_id BIGINT NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_management_staff_role_department'
          AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
    )
    BEGIN
        ALTER TABLE management_schema.management_staff
            ADD CONSTRAINT FK_management_staff_role_department
            FOREIGN KEY (role_department_id) REFERENCES management_schema.department (role_department_id);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_management_staff_role_department_scope'
          AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
    )
    BEGIN
        ALTER TABLE management_schema.management_staff
            ADD CONSTRAINT FK_management_staff_role_department_scope
            FOREIGN KEY (school_id, role_department_id) REFERENCES management_schema.department (school_id, role_department_id);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = N'FK_management_staff_role_department_branch_scope'
          AND parent_object_id = OBJECT_ID(N'management_schema.management_staff')
    )
    BEGIN
        ALTER TABLE management_schema.management_staff
            ADD CONSTRAINT FK_management_staff_role_department_branch_scope
            FOREIGN KEY (school_id, branch_id, role_department_id) REFERENCES management_schema.department (school_id, branch_id, role_department_id);
    END;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_management_staff_role_department_active'
      AND object_id = OBJECT_ID(N'management_schema.management_staff')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_management_staff_role_department_active
        ON management_schema.management_staff (school_id, branch_id, role_department_id, is_active)
        INCLUDE (management_staff_id, role_name, employee_code, first_name, last_name);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_management_staff_scope_role'
      AND object_id = OBJECT_ID(N'management_schema.management_staff')
)
BEGIN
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
    CREATE NONCLUSTERED INDEX IX_management_staff_email
        ON management_schema.management_staff (email_address)
        WHERE email_address IS NOT NULL;
END;
GO


