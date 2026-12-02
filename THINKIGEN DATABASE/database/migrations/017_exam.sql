/* Module: 017_exam (management domain — runs after teacher) */
/*
    Migration: 007_exam
    Purpose:   Exam master, subject schedule, and per-student results

    Hierarchy on every table:
    school_id -> branch_id -> academic_year_id -> class_id -> section_id -> student_id (exam_result only)

    Design notes:
    - No term column on exams (terms are fee-only).
    - exam_category: ANNUAL, HALF_YEARLY, QUARTERLY, UNIT_TEST, etc.
    - percentage is computed in application/queries, not stored.
    - marks_obtained <= exam_schedule.max_marks enforced in application layer.

    Rollback:
    - DROP TABLE student_schema.exam_result;
    - DROP TABLE management_schema.exam_schedule;
    - DROP TABLE management_schema.exam;
*/

/* -------------------------------------------------------------------------- */
/* management_schema.exam                                                     */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.exam', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.exam
    (
        exam_id            BIGINT          NOT NULL IDENTITY(1, 1),
        school_id          BIGINT          NOT NULL,
        branch_id          BIGINT          NOT NULL,
        academic_year_id   BIGINT          NOT NULL,
        class_id           BIGINT          NOT NULL,
        section_id         BIGINT          NOT NULL,
        exam_name          NVARCHAR(150)   NOT NULL,
        exam_category      NVARCHAR(50)    NOT NULL,
        start_date         DATE            NOT NULL,
        end_date           DATE            NOT NULL,
        status             NVARCHAR(20)    NOT NULL,
        current_stage      NVARCHAR(30)    NOT NULL CONSTRAINT DF_exam_current_stage DEFAULT (N'CREATE_AND_CONFIGURE'),
        stage_updated_at   DATETIME2(0)    NULL CONSTRAINT DF_exam_stage_updated_at DEFAULT (SYSUTCDATETIME()),
        is_active          BIT             NOT NULL CONSTRAINT DF_exam_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_exam_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NOT NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_exam_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_exam PRIMARY KEY CLUSTERED (exam_id),
        CONSTRAINT UQ_exam_section_name UNIQUE NONCLUSTERED
            (school_id, branch_id, academic_year_id, class_id, section_id, exam_name),
        CONSTRAINT CK_exam_date_range CHECK (end_date >= start_date),
        CONSTRAINT CK_exam_status CHECK
            (status IN (N'DRAFT', N'PUBLISHED', N'COMPLETED', N'CANCELLED')),
        CONSTRAINT CK_exam_current_stage CHECK
            (current_stage IN (
                N'CREATE_AND_CONFIGURE',
                N'SCHEDULE_AND_ANNOUNCE',
                N'EVALUATION',
                N'PUBLISHED_RESULTS'
            )),
        CONSTRAINT FK_exam_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_exam_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_exam_academic_year FOREIGN KEY (academic_year_id) REFERENCES management_schema.academic_year (academic_year_id),
        CONSTRAINT FK_exam_class FOREIGN KEY (class_id) REFERENCES management_schema.school_class (class_id),
        CONSTRAINT FK_exam_section FOREIGN KEY (section_id) REFERENCES management_schema.section (section_id),
        CONSTRAINT FK_exam_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_exam_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF OBJECT_ID(N'management_schema.exam', N'U') IS NOT NULL
BEGIN
    SET XACT_ABORT ON;

    IF COL_LENGTH(N'management_schema.exam', N'current_stage') IS NULL
    BEGIN
        ALTER TABLE management_schema.exam
            ADD current_stage NVARCHAR(30) NULL;
    END;

    IF COL_LENGTH(N'management_schema.exam', N'stage_updated_at') IS NULL
    BEGIN
        ALTER TABLE management_schema.exam
            ADD stage_updated_at DATETIME2(0) NULL;
    END;
END;
GO

IF OBJECT_ID(N'management_schema.exam', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM management_schema.exam WHERE current_stage IS NULL)
BEGIN
    UPDATE management_schema.exam
    SET 
        current_stage = CASE
            WHEN status = N'COMPLETED' THEN N'PUBLISHED_RESULTS'
            WHEN status = N'PUBLISHED' THEN N'SCHEDULE_AND_ANNOUNCE'
            ELSE N'CREATE_AND_CONFIGURE'
        END,
        stage_updated_at = COALESCE(updated_at, created_at, SYSUTCDATETIME())
    WHERE current_stage IS NULL;
END;
GO

IF OBJECT_ID(N'management_schema.exam', N'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints
        WHERE name = N'DF_exam_current_stage'
          AND parent_object_id = OBJECT_ID(N'management_schema.exam')
    )
    BEGIN
        ALTER TABLE management_schema.exam
            ADD CONSTRAINT DF_exam_current_stage DEFAULT (N'CREATE_AND_CONFIGURE') FOR current_stage;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints
        WHERE name = N'DF_exam_stage_updated_at'
          AND parent_object_id = OBJECT_ID(N'management_schema.exam')
    )
    BEGIN
        ALTER TABLE management_schema.exam
            ADD CONSTRAINT DF_exam_stage_updated_at DEFAULT (SYSUTCDATETIME()) FOR stage_updated_at;
    END;

    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'management_schema.exam')
          AND name = N'current_stage'
          AND is_nullable = 1
    )
    BEGIN
        ALTER TABLE management_schema.exam
            ALTER COLUMN current_stage NVARCHAR(30) NOT NULL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_exam_current_stage'
          AND parent_object_id = OBJECT_ID(N'management_schema.exam')
    )
    BEGIN
        ALTER TABLE management_schema.exam
            WITH CHECK ADD CONSTRAINT CK_exam_current_stage
            CHECK (current_stage IN (
                N'CREATE_AND_CONFIGURE',
                N'SCHEDULE_AND_ANNOUNCE',
                N'EVALUATION',
                N'PUBLISHED_RESULTS'
            ));
    END;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_scope_status'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_academic_scope_status
        ON management_schema.exam
        (school_id, branch_id, academic_year_id, class_id, section_id, status, start_date)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_academic_stage'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_academic_stage
        ON management_schema.exam (school_id, branch_id, academic_year_id, current_stage)
        INCLUDE (class_id, section_id, exam_name, status, start_date, end_date)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_category_scope'
      AND object_id = OBJECT_ID(N'management_schema.exam')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_category_scope
        ON management_schema.exam
        (school_id, branch_id, academic_year_id, exam_category, start_date)
        WHERE is_active = 1;
END;
GO

/* -------------------------------------------------------------------------- */
/* management_schema.exam_schedule                                            */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NULL
BEGIN
    CREATE TABLE management_schema.exam_schedule
    (
        exam_schedule_id   BIGINT          NOT NULL IDENTITY(1, 1),
        exam_id            BIGINT          NOT NULL,
        school_id          BIGINT          NOT NULL,
        branch_id          BIGINT          NOT NULL,
        academic_year_id   BIGINT          NOT NULL,
        class_id           BIGINT          NOT NULL,
        section_id         BIGINT          NOT NULL,
        subject_id         BIGINT          NOT NULL,
        teacher_id         BIGINT          NOT NULL,
        exam_date          DATE            NOT NULL,
        start_time         TIME(0)         NOT NULL,
        end_time           TIME(0)         NOT NULL,
        max_marks          DECIMAL(6, 2)   NOT NULL,
        pass_marks         DECIMAL(6, 2)   NULL,
        evaluation_start_date DATE         NULL,
        evaluation_end_date   DATE         NULL,
        evaluated_by          BIGINT       NULL,
        status             NVARCHAR(20)    NOT NULL,
        is_active          BIT             NOT NULL CONSTRAINT DF_exam_schedule_is_active DEFAULT (1),
        created_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_exam_schedule_created_at DEFAULT (SYSUTCDATETIME()),
        created_by         BIGINT          NOT NULL,
        updated_at         DATETIME2(0)    NOT NULL CONSTRAINT DF_exam_schedule_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by         BIGINT          NULL,
        row_version        ROWVERSION      NOT NULL,
        CONSTRAINT PK_exam_schedule PRIMARY KEY CLUSTERED (exam_schedule_id),
        CONSTRAINT UQ_exam_schedule_exam_subject UNIQUE NONCLUSTERED (exam_id, subject_id),
        CONSTRAINT CK_exam_schedule_time CHECK (end_time > start_time),
        CONSTRAINT CK_exam_schedule_max_marks CHECK (max_marks > 0),
        CONSTRAINT CK_exam_schedule_pass_marks CHECK
            (pass_marks IS NULL OR (pass_marks >= 0 AND pass_marks <= max_marks)),
        CONSTRAINT CK_exam_schedule_evaluation_dates CHECK
            (evaluation_end_date IS NULL OR evaluation_start_date IS NULL OR evaluation_end_date >= evaluation_start_date),
        CONSTRAINT CK_exam_schedule_evaluation_start_date CHECK
            (evaluation_start_date IS NULL OR evaluation_start_date >= exam_date),
        CONSTRAINT CK_exam_schedule_status CHECK
            (status IN (N'SCHEDULED', N'COMPLETED', N'CANCELLED')),
        CONSTRAINT FK_exam_schedule_exam FOREIGN KEY (exam_id) REFERENCES management_schema.exam (exam_id),
        CONSTRAINT FK_exam_schedule_school FOREIGN KEY (school_id) REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_exam_schedule_branch FOREIGN KEY (branch_id) REFERENCES management_schema.branch (branch_id),
        CONSTRAINT FK_exam_schedule_academic_year FOREIGN KEY (academic_year_id) REFERENCES management_schema.academic_year (academic_year_id),
        CONSTRAINT FK_exam_schedule_class FOREIGN KEY (class_id) REFERENCES management_schema.school_class (class_id),
        CONSTRAINT FK_exam_schedule_section FOREIGN KEY (section_id) REFERENCES management_schema.section (section_id),
        CONSTRAINT FK_exam_schedule_subject FOREIGN KEY (subject_id) REFERENCES management_schema.subject (subject_id),
        CONSTRAINT FK_exam_schedule_teacher FOREIGN KEY (teacher_id) REFERENCES teachers_schema.teacher (teacher_id),
        CONSTRAINT FK_exam_schedule_evaluated_by FOREIGN KEY (evaluated_by) REFERENCES teachers_schema.teacher (teacher_id),
        CONSTRAINT FK_exam_schedule_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_exam_schedule_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_academic_scope'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_academic_scope
        ON management_schema.exam_schedule
        (school_id, branch_id, academic_year_id, class_id, section_id, exam_date, status)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_teacher_date'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_teacher_date
        ON management_schema.exam_schedule (teacher_id, exam_date, start_time)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_exam_date'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_exam_date
        ON management_schema.exam_schedule (exam_id, exam_date, start_time)
        WHERE is_active = 1;
END;
GO

IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluation_start_date') IS NULL
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD evaluation_start_date DATE NULL;
END;
GO

IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluation_end_date') IS NULL
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD evaluation_end_date DATE NULL;
END;
GO

-- Backfill evaluation dates for any existing rows before enabling constraints
UPDATE es
SET 
    evaluation_start_date = DATEADD(DAY, 1, es.exam_date),
    evaluation_end_date   = DATEADD(DAY, 6, es.exam_date),
    updated_at            = SYSUTCDATETIME()
FROM management_schema.exam_schedule es
WHERE es.evaluation_start_date IS NULL OR es.evaluation_end_date IS NULL;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_schedule_evaluation_dates'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD CONSTRAINT CK_exam_schedule_evaluation_dates
        CHECK (evaluation_end_date IS NULL OR evaluation_start_date IS NULL OR evaluation_end_date >= evaluation_start_date);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_exam_schedule_evaluation_start_date'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD CONSTRAINT CK_exam_schedule_evaluation_start_date
        CHECK (evaluation_start_date IS NULL OR evaluation_start_date >= exam_date);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_teacher_evaluation'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_teacher_evaluation
        ON management_schema.exam_schedule (teacher_id, evaluation_end_date, evaluation_start_date)
        WHERE is_active = 1;
END;
GO

IF COL_LENGTH(N'management_schema.exam_schedule', N'evaluated_by') IS NULL
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD evaluated_by BIGINT NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_exam_schedule_evaluated_by'
      AND parent_object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    ALTER TABLE management_schema.exam_schedule
        ADD CONSTRAINT FK_exam_schedule_evaluated_by
        FOREIGN KEY (evaluated_by) REFERENCES teachers_schema.teacher (teacher_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_exam_schedule_evaluated_by'
      AND object_id = OBJECT_ID(N'management_schema.exam_schedule')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_exam_schedule_evaluated_by
        ON management_schema.exam_schedule (evaluated_by, evaluation_end_date)
        WHERE evaluated_by IS NOT NULL AND is_active = 1;
END;
GO

-- Populate evaluated_by for existing schedules in EVALUATION / PUBLISHED_RESULTS / COMPLETED state
IF OBJECT_ID(N'management_schema.exam_schedule', N'U') IS NOT NULL
   AND COL_LENGTH(N'management_schema.exam_schedule', N'evaluated_by') IS NOT NULL
BEGIN
    UPDATE es
    SET
        es.evaluated_by = COALESCE(tsa.teacher_id, es.teacher_id),
        es.updated_at   = SYSUTCDATETIME()
    FROM management_schema.exam_schedule es
    INNER JOIN management_schema.exam e
        ON e.exam_id = es.exam_id
    LEFT JOIN teachers_schema.teacher_subject_assignment tsa
        ON tsa.section_id = es.section_id
       AND tsa.subject_id = es.subject_id
       AND tsa.is_active = 1
    WHERE es.evaluated_by IS NULL
      AND (
          es.status = N'COMPLETED'
          OR e.current_stage IN (N'EVALUATION', N'PUBLISHED_RESULTS')
      );
END;
GO

/* -------------------------------------------------------------------------- */
/* Diagnostic View: management_schema.vw_exam_stage_details                   */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'management_schema.vw_exam_stage_details', N'V') IS NOT NULL
BEGIN
    DROP VIEW management_schema.vw_exam_stage_details;
END;
GO

CREATE VIEW management_schema.vw_exam_stage_details
AS
SELECT
    e.exam_id,
    e.school_id,
    e.branch_id,
    e.academic_year_id,
    e.class_id,
    sc.class_name,
    e.section_id,
    sec.section_name,
    e.exam_name,
    e.exam_category,
    e.start_date,
    e.end_date,
    e.status,
    e.current_stage,
    e.stage_updated_at,
    ISNULL(sched.scheduled_papers_count, 0) AS scheduled_papers_count,
    ISNULL(res.results_recorded_count, 0)   AS results_recorded_count,
    ISNULL(res.results_published_count, 0)  AS results_published_count,
    CASE
        WHEN ISNULL(res.results_published_count, 0) > 0 AND e.status = N'COMPLETED'
            THEN N'PUBLISHED_RESULTS'
        WHEN ISNULL(res.results_recorded_count, 0) > 0 OR CAST(SYSUTCDATETIME() AS DATE) >= e.start_date
            THEN N'EVALUATION'
        WHEN ISNULL(sched.scheduled_papers_count, 0) > 0
            THEN N'SCHEDULE_AND_ANNOUNCE'
        ELSE N'CREATE_AND_CONFIGURE'
    END AS computed_stage,
    CASE
        WHEN e.current_stage = CASE
            WHEN ISNULL(res.results_published_count, 0) > 0 AND e.status = N'COMPLETED'
                THEN N'PUBLISHED_RESULTS'
            WHEN ISNULL(res.results_recorded_count, 0) > 0 OR CAST(SYSUTCDATETIME() AS DATE) >= e.start_date
                THEN N'EVALUATION'
            WHEN ISNULL(sched.scheduled_papers_count, 0) > 0
                THEN N'SCHEDULE_AND_ANNOUNCE'
            ELSE N'CREATE_AND_CONFIGURE'
        END THEN CAST(1 AS BIT)
        ELSE CAST(0 AS BIT)
    END AS is_stage_synchronized,
    e.is_active
FROM management_schema.exam e
INNER JOIN management_schema.school_class sc
    ON sc.class_id = e.class_id
INNER JOIN management_schema.section sec
    ON sec.section_id = e.section_id
LEFT JOIN (
    SELECT exam_id, COUNT(1) AS scheduled_papers_count
    FROM management_schema.exam_schedule
    WHERE is_active = 1
    GROUP BY exam_id
) sched
    ON sched.exam_id = e.exam_id
LEFT JOIN (
    SELECT
        es.exam_id,
        COUNT(er.exam_result_id) AS results_recorded_count,
        SUM(CASE WHEN er.published_at IS NOT NULL THEN 1 ELSE 0 END) AS results_published_count
    FROM management_schema.exam_schedule es
    INNER JOIN student_schema.exam_result er
        ON er.exam_schedule_id = es.exam_schedule_id
    WHERE es.is_active = 1 AND er.is_active = 1
    GROUP BY es.exam_id
) res
    ON res.exam_id = e.exam_id;
GO


