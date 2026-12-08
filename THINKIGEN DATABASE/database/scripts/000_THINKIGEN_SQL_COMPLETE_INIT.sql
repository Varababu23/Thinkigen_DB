/* ============================================================================
   THINKIGEN ERP — Complete SQL Database Initialization
   Database: SQL Server / Azure SQL

   Total Tables: 67
   Total Schemas: 9
   Migrations: 001–027

   Usage:
   - Run in SQL Server Management Studio (SSMS) in SQLCMD mode
   - Execute this master script to initialize all tables across 9 schemas
   - Or execute scripts/001_THINKIGEN_SSMS_FULL_SCHEMA.sql without SQLCMD mode
   ============================================================================ */

PRINT N'=================================================================';
PRINT N'THINKIGEN ERP — COMPLETE DATABASE INITIALIZATION';
PRINT N'=================================================================';
PRINT N'';
PRINT N'Database: ' + DB_NAME();
PRINT N'Server: ' + @@SERVERNAME;
PRINT N'Timestamp: ' + CONVERT(NVARCHAR(20), SYSUTCDATETIME(), 120) + N' UTC';
PRINT N'';

PRINT N'Step 1/27: Creating schemas...';
:r "migrations/001_schemas.sql"
PRINT N'✓ Schemas created';
PRINT N'';

PRINT N'Step 2/27: Configuring security...';
:r "migrations/002_security.sql"
PRINT N'✓ Security tables created';
PRINT N'';

PRINT N'Step 3/27: Setting up management...';
:r "migrations/003_management.sql"
PRINT N'✓ Management tables created';
PRINT N'';

PRINT N'Step 4/27: Configuring teachers...';
:r "migrations/004_teacher.sql"
PRINT N'✓ Teacher tables created';
PRINT N'';

PRINT N'Step 5/27: Setting up exams (before student exam_result FK)...';
:r "migrations/017_exam.sql"
PRINT N'✓ Exam tables created';
PRINT N'';

PRINT N'Step 6/27: Setting up students...';
:r "migrations/005_student.sql"
PRINT N'✓ Student tables created';
PRINT N'';

PRINT N'Step 7/27: Configuring assessments...';
:r "migrations/006_assessment.sql"
PRINT N'✓ Assessment tables created';
PRINT N'';

PRINT N'Step 8/27: Setting up announcements...';
:r "migrations/007_announcement.sql"
PRINT N'✓ Announcement tables created';
PRINT N'';

PRINT N'Step 9/27: Configuring timetable...';
:r "migrations/008_timetable.sql"
PRINT N'✓ Timetable tables created';
PRINT N'';

PRINT N'Step 10/27: Setting up homework...';
:r "migrations/009_homework.sql"
PRINT N'✓ Homework tables created';
PRINT N'';

PRINT N'Step 11/27: Configuring attendance...';
:r "migrations/010_attendance.sql"
PRINT N'✓ Attendance tables created';
PRINT N'';

PRINT N'Step 12/27: Setting up leave...';
:r "migrations/011_leave.sql"
PRINT N'✓ Leave tables created';
PRINT N'';

PRINT N'Step 13/27: Configuring holidays...';
:r "migrations/012_holidays.sql"
PRINT N'✓ Holiday tables created';
PRINT N'';

PRINT N'Step 14/27: Setting up grievance...';
:r "migrations/013_grievance.sql"
PRINT N'✓ Grievance tables created';
PRINT N'';

PRINT N'Step 15/27: Configuring library...';
:r "migrations/014_library.sql"
PRINT N'✓ Library tables created';
PRINT N'';

PRINT N'Step 16/27: Setting up transport...';
:r "migrations/015_transport.sql"
PRINT N'✓ Transport tables created';
PRINT N'';

PRINT N'Step 17/27: Configuring finance...';
:r "migrations/016_finance.sql"
PRINT N'✓ Finance tables created';
PRINT N'';

PRINT N'Step 18/27: Configuring achievements...';
:r "migrations/018_student_achievements.sql"
PRINT N'✓ Achievement tables created';
PRINT N'';

PRINT N'Step 19/27: Configuring student residency & section class teacher...';
:r "migrations/019_student_residency_and_section_class_teacher.sql"
PRINT N'✓ Residency & section class teacher applied';
PRINT N'';

PRINT N'Step 20/27: Setting up alumni...';
:r "migrations/020_alumni.sql"
PRINT N'✓ Alumni tables created';
PRINT N'';

PRINT N'Step 21/27: Setting up student exam performance...';
:r "migrations/021_student_exam_performance.sql"
PRINT N'✓ Student exam performance table created';
PRINT N'';

PRINT N'Step 22/27: Setting up personal development...';
:r "migrations/022_personal_development.sql"
PRINT N'✓ Personal development tables created';
PRINT N'';

PRINT N'Step 23/27: Setting up cultural participation...';
:r "migrations/023_cultural_participation.sql"
PRINT N'✓ Cultural participation table created';
PRINT N'';

PRINT N'Step 24/27: Configuring teacher designation...';
:r "migrations/024_teacher_designation.sql"
PRINT N'✓ Teacher designation applied';
PRINT N'';

PRINT N'Step 25/27: Setting up sports & grievance department...';
:r "migrations/025_sports_and_grievance_department.sql"
PRINT N'✓ Sports & grievance department tables created';
PRINT N'';

PRINT N'Step 26/27: Setting up teacher leave & grievance...';
:r "migrations/026_teacher_leave_and_grievance.sql"
PRINT N'✓ Teacher leave & grievance tables created';
PRINT N'';

PRINT N'Step 27/27: Setting up teacher attendance...';
:r "migrations/027_teacher_attendance.sql"
PRINT N'✓ Teacher attendance table created';
PRINT N'';

-- Verification Report
PRINT N'=================================================================';
PRINT N'DATABASE INITIALIZATION COMPLETE';
PRINT N'=================================================================';
PRINT N'';

DECLARE @SchemaTableCount TABLE (SchemaName NVARCHAR(128), TableCount INT);

INSERT INTO @SchemaTableCount
SELECT
    s.name AS SchemaName,
    COUNT(*) AS TableCount
FROM sys.tables AS t
INNER JOIN sys.schemas AS s ON s.schema_id = t.schema_id
WHERE s.name IN (
    N'security_schema', N'management_schema', N'student_schema',
    N'teachers_schema', N'finance_schema', N'library_schema',
    N'transport_schema', N'alumni_schema', N'sports_schema'
)
GROUP BY s.name
ORDER BY s.name;

PRINT N'Schema Summary:';
PRINT N'───────────────────────────────────────';

DECLARE @Msg NVARCHAR(MAX) = N'';
SELECT @Msg = @Msg
         + CASE WHEN @Msg = N'' THEN N'' ELSE CHAR(13) + CHAR(10) END
         + SchemaName + REPLICATE(N' ', CASE WHEN 30 - LEN(SchemaName) > 1 THEN 30 - LEN(SchemaName) ELSE 1 END)
         + CAST(TableCount AS NVARCHAR(10)) + N' tables'
FROM @SchemaTableCount;

PRINT @Msg;

DECLARE @TotalTables INT = (
    SELECT COUNT(*)
    FROM sys.tables AS t
    INNER JOIN sys.schemas AS s ON s.schema_id = t.schema_id
    WHERE s.name IN (
        N'security_schema', N'management_schema', N'student_schema',
        N'teachers_schema', N'finance_schema', N'library_schema',
        N'transport_schema', N'alumni_schema', N'sports_schema'
    )
);

PRINT N'';
PRINT N'Total Tables: ' + CAST(@TotalTables AS NVARCHAR(10)) + N' (expected: 67 across 9 schemas)';
PRINT N'Total Indexes: ' + CAST((SELECT COUNT(*) FROM sys.indexes WHERE type > 0) AS NVARCHAR(10));
GO
