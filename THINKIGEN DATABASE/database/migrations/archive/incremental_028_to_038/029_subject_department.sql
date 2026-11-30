/* Module migration: 029_subject_department.sql */
/*
    Migration: 029_subject_department
    Purpose:   Subject-wise departmental organization per school & branch
               with JSON teacher/user tracking and bidirectional teacher link.
    
    Hierarchy:
    school_id -> branch_id -> subject_department (subject_id) -> teacher (members & HOD)
    
    Design notes:
    - management_schema.subject_department:
      * department_id BIGINT IDENTITY PK
      * Scoped strictly by (school_id, branch_id, subject_id) via UQ_subject_department_scope
      * department_code unique per branch via UQ_subject_department_branch_code (e.g. B1-ENG-DEPT)
      * JSON array columns: teacher_ids, user_ids, teacher_names
      * Strict ISJSON() check constraints ensure valid JSON array payloads
      * hod_teacher_id & hod_user_id track department leadership
    - teachers_schema.teacher:
      * Added subject_department_id BIGINT NULL with FK_teacher_subject_department
      * Index IX_teacher_subject_department for fast relational lookups without OPENJSON

    Rollback:
    - See database/migrations/rollback/029_subject_department_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 029: Subject Department and Teacher Mapping...';
PRINT N'========================================================================';

-- -----------------------------------------------------------------------------
-- 1. Ensure composite unique scope exists on management_schema.branch(school_id, branch_id)
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_branch_school_scope' AND object_id = OBJECT_ID(N'management_schema.branch'))
BEGIN
    PRINT N'Creating unique index UQ_branch_school_scope on management_schema.branch...';
    CREATE UNIQUE NONCLUSTERED INDEX UQ_branch_school_scope 
        ON management_schema.branch (school_id, branch_id);
END;
GO

-- -----------------------------------------------------------------------------
-- 2. TABLE: management_schema.subject_department
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'management_schema.subject_department', N'U') IS NULL
BEGIN
    PRINT N'Creating table management_schema.subject_department...';
    CREATE TABLE management_schema.subject_department
    (
        department_id       BIGINT          NOT NULL IDENTITY(1, 1),
        school_id           BIGINT          NOT NULL,
        branch_id           BIGINT          NOT NULL,
        subject_id          BIGINT          NOT NULL,
        department_code     NVARCHAR(50)    NOT NULL,
        department_name     NVARCHAR(150)   NOT NULL,
        hod_teacher_id      BIGINT          NULL,
        hod_user_id         BIGINT          NULL,
        teacher_ids         NVARCHAR(MAX)   NULL,
        user_ids            NVARCHAR(MAX)   NULL,
        teacher_names       NVARCHAR(MAX)   NULL,
        is_active           BIT             NOT NULL CONSTRAINT DF_subject_department_is_active DEFAULT (1),
        created_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_created_at DEFAULT (SYSUTCDATETIME()),
        created_by          BIGINT          NULL,
        updated_at          DATETIME2(0)    NOT NULL CONSTRAINT DF_subject_department_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by          BIGINT          NULL,
        row_version         ROWVERSION      NOT NULL,
        CONSTRAINT PK_subject_department PRIMARY KEY CLUSTERED (department_id),
        CONSTRAINT UQ_subject_department_scope UNIQUE NONCLUSTERED (school_id, branch_id, subject_id),
        CONSTRAINT UQ_subject_department_branch_code UNIQUE NONCLUSTERED (school_id, branch_id, department_code),
        CONSTRAINT FK_subject_department_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_subject_department_branch FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_subject_department_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_subject_department_hod_teacher FOREIGN KEY (hod_teacher_id) REFERENCES teachers_schema.teacher (teacher_id),
        CONSTRAINT FK_subject_department_hod_user FOREIGN KEY (hod_user_id) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_subject_department_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT CK_subject_department_teacher_ids_json CHECK (teacher_ids IS NULL OR ISJSON(teacher_ids) = 1),
        CONSTRAINT CK_subject_department_user_ids_json CHECK (user_ids IS NULL OR ISJSON(user_ids) = 1),
        CONSTRAINT CK_subject_department_teacher_names_json CHECK (teacher_names IS NULL OR ISJSON(teacher_names) = 1)
    );
END;
GO

-- Indexes on subject_department
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_subject_department_branch_active' AND object_id = OBJECT_ID(N'management_schema.subject_department'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_subject_department_branch_active 
        ON management_schema.subject_department (branch_id, is_active) 
        INCLUDE (subject_id, department_name);
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_subject_department_subject_active' AND object_id = OBJECT_ID(N'management_schema.subject_department'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_subject_department_subject_active 
        ON management_schema.subject_department (subject_id, is_active) 
        INCLUDE (branch_id, department_name);
END;
GO

-- -----------------------------------------------------------------------------
-- 3. COLUMN & FK on teachers_schema.teacher: subject_department_id
-- -----------------------------------------------------------------------------
IF COL_LENGTH(N'teachers_schema.teacher', N'subject_department_id') IS NULL
BEGIN
    PRINT N'Adding column subject_department_id to teachers_schema.teacher...';
    ALTER TABLE teachers_schema.teacher
        ADD subject_department_id BIGINT NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys 
    WHERE name = N'FK_teacher_subject_department' 
      AND parent_object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    PRINT N'Adding foreign key FK_teacher_subject_department...';
    ALTER TABLE teachers_schema.teacher WITH CHECK
        ADD CONSTRAINT FK_teacher_subject_department 
        FOREIGN KEY (subject_department_id) 
        REFERENCES management_schema.subject_department (department_id);

    ALTER TABLE teachers_schema.teacher CHECK CONSTRAINT FK_teacher_subject_department;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_teacher_subject_department' 
      AND object_id = OBJECT_ID(N'teachers_schema.teacher')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_teacher_subject_department 
        ON teachers_schema.teacher (subject_department_id, is_active);
END;
GO

PRINT N'Migration 029 applied successfully.';
GO
