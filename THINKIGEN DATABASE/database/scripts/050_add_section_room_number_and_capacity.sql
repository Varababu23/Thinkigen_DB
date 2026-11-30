/* ==============================================================================
   SCRIPT: 050_add_section_room_number_and_capacity.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-28
   
   PURPOSE:
   1. Add physical classroom and seating capacity columns to management_schema.section:
      - room_number (NVARCHAR(50) NULL)
      - capacity    (INT NOT NULL DEFAULT 40)
   2. Establish strict capacity integrity via CHECK constraint:
      - CK_section_capacity (capacity > 0 AND capacity <= 150)
   3. Create performance-optimized index IX_section_room_number for room allocation
      and room collision checking.
   4. Idempotently backfill existing records across both campuses:
      - Central Campus (Class 1-10, Sections 1-20): Rooms 101-110, 201-210, Capacity 40.
      - North Campus (Class 1-10, Sections 21-40): Rooms 301-310, 401-410, Capacity 40.
   5. Provide verification assertions and ready-to-run queries reporting on
      section room assignments, student enrollment counts, and seating utilization.

   IDEMPOTENCY:
   Safe to execute repeatedly. All operations check for object / column existence
   before applying DDL changes.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Section Room Number & Capacity (DDL & Backfill)';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES VALIDATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'management_schema')
BEGIN
    THROW 50001, N'Required schema management_schema does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.section', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table management_schema.section does not exist.', 1;
END;

IF OBJECT_ID(N'management_schema.school_class', N'U') IS NULL
BEGIN
    THROW 50003, N'Required table management_schema.school_class does not exist.', 1;
END;

PRINT N'Prerequisites verified successfully.';
GO

-- ============================================================================
-- BATCH 2: ADD COLUMNS (NULLABLE INITIALLY FOR SAFE BACKFILL)
-- ============================================================================
PRINT N'-- Batch 2: Adding columns room_number and capacity if missing...';

IF COL_LENGTH(N'management_schema.section', N'room_number') IS NULL
BEGIN
    PRINT N'Adding column room_number...';
    ALTER TABLE management_schema.section
        ADD room_number NVARCHAR(50) NULL;
END
ELSE
BEGIN
    PRINT N'Column room_number already exists.';
END;
GO

IF COL_LENGTH(N'management_schema.section', N'capacity') IS NULL
BEGIN
    PRINT N'Adding column capacity...';
    ALTER TABLE management_schema.section
        ADD capacity INT NULL;
END
ELSE
BEGIN
    PRINT N'Column capacity already exists.';
END;
GO

-- ============================================================================
-- BATCH 3: BACKFILL EXISTING RECORDS
-- ============================================================================
PRINT N'-- Batch 3: Backfilling room_number and capacity for existing sections...';

DECLARE @RowsNeedingUpdate INT;
SELECT @RowsNeedingUpdate = COUNT(1)
FROM management_schema.section
WHERE capacity IS NULL OR room_number IS NULL;

IF @RowsNeedingUpdate > 0
BEGIN
    PRINT N'Backfilling ' + CAST(@RowsNeedingUpdate AS NVARCHAR(10)) + N' rows with systematic campus rooms and default capacity 40...';

    -- Set default capacity 40
    UPDATE management_schema.section
    SET capacity = 40
    WHERE capacity IS NULL;

    -- Backfill room numbers systematically based on section_id (if not already assigned)
    -- Sections 1-10:  Rooms 101-110 (Central Campus, Floor 1)
    -- Sections 11-20: Rooms 201-210 (Central Campus, Floor 2)
    -- Sections 21-30: Rooms 301-310 (North Campus, Floor 3)
    -- Sections 31-40: Rooms 401-410 (North Campus, Floor 4)
    UPDATE management_schema.section
    SET room_number = CASE
        WHEN section_id BETWEEN 1 AND 10  THEN CAST(100 + section_id AS NVARCHAR(50))
        WHEN section_id BETWEEN 11 AND 20 THEN CAST(200 + (section_id - 10) AS NVARCHAR(50))
        WHEN section_id BETWEEN 21 AND 30 THEN CAST(300 + (section_id - 20) AS NVARCHAR(50))
        WHEN section_id BETWEEN 31 AND 40 THEN CAST(400 + (section_id - 30) AS NVARCHAR(50))
        ELSE CAST(100 + section_id AS NVARCHAR(50))
    END
    WHERE room_number IS NULL;

    PRINT N'Backfill completed successfully.';
END
ELSE
BEGIN
    PRINT N'No backfill needed (all rows already have capacity and room_number populated).';
END;
GO

-- ============================================================================
-- BATCH 4: CONFIGURE DEFAULT CONSTRAINT AND ENFORCE NOT NULL ON capacity
-- ============================================================================
PRINT N'-- Batch 4: Configuring default constraint and NOT NULL on capacity...';

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Adding constraint DF_section_capacity...';
    ALTER TABLE management_schema.section
        ADD CONSTRAINT DF_section_capacity DEFAULT (40) FOR capacity;
END;
GO

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name = N'capacity'
      AND is_nullable = 1
)
BEGIN
    PRINT N'Altering capacity to NOT NULL...';
    ALTER TABLE management_schema.section
        ALTER COLUMN capacity INT NOT NULL;
END;
GO

-- ============================================================================
-- BATCH 5: ADD CHECK CONSTRAINT FOR CAPACITY BOUNDS
-- ============================================================================
PRINT N'-- Batch 5: Adding check constraint CK_section_capacity...';

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Adding CK_section_capacity (capacity > 0 AND capacity <= 150)...';
    ALTER TABLE management_schema.section
        WITH CHECK ADD CONSTRAINT CK_section_capacity
        CHECK (capacity > 0 AND capacity <= 150);
END
ELSE
BEGIN
    PRINT N'Constraint CK_section_capacity already exists.';
END;
GO

-- ============================================================================
-- BATCH 6: CREATE INDEX ON room_number
-- ============================================================================
PRINT N'-- Batch 6: Creating index IX_section_room_number...';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_room_number'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Creating nonclustered index IX_section_room_number...';
    CREATE NONCLUSTERED INDEX IX_section_room_number
        ON management_schema.section (room_number)
        WHERE room_number IS NOT NULL;
END
ELSE
BEGIN
    PRINT N'Index IX_section_room_number already exists.';
END;
GO

-- ============================================================================
-- BATCH 7: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 7: Executing verification assertions...';

DECLARE @Errors TABLE (ErrorMessage NVARCHAR(4000));

IF COL_LENGTH(N'management_schema.section', N'room_number') IS NULL
    INSERT INTO @Errors VALUES (N'Column room_number is missing.');

IF COL_LENGTH(N'management_schema.section', N'capacity') IS NULL
    INSERT INTO @Errors VALUES (N'Column capacity is missing.');

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID(N'management_schema.section')
      AND name = N'capacity'
      AND is_nullable = 1
)
    INSERT INTO @Errors VALUES (N'Column capacity is nullable, expected NOT NULL.');

IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO @Errors VALUES (N'Default constraint DF_section_capacity is missing.');

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO @Errors VALUES (N'Check constraint CK_section_capacity is missing.');

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_room_number'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
    INSERT INTO @Errors VALUES (N'Index IX_section_room_number is missing.');

IF EXISTS (
    SELECT 1 FROM management_schema.section
    WHERE capacity <= 0 OR capacity > 150
)
    INSERT INTO @Errors VALUES (N'Data integrity error: capacity is out of range (1-150) in one or more rows.');

IF EXISTS (SELECT 1 FROM @Errors)
BEGIN
    SELECT ErrorMessage FROM @Errors;
    THROW 50004, N'Verification FAILED! Review errors above.', 1;
END;

PRINT N'All verification assertions PASSED.';
GO

-- ============================================================================
-- BATCH 8: SECTION ROOM ALLOCATION & SEATING UTILIZATION REPORT
-- ============================================================================
PRINT N'================================================================================';
PRINT N'REPORT: Section Room Assignments, Capacity & Enrollment Utilization';
PRINT N'================================================================================';

SELECT
    sec.section_id,
    sc.class_name,
    sec.section_name,
    sec.room_number,
    sec.capacity,
    ISNULL(stu.enrolled_count, 0) AS enrolled_students,
    sec.capacity - ISNULL(stu.enrolled_count, 0) AS available_seats,
    CAST(ROUND(CAST(ISNULL(stu.enrolled_count, 0) AS FLOAT) / CAST(sec.capacity AS FLOAT) * 100.0, 1) AS DECIMAL(5,1)) AS utilization_pct,
    sec.is_active
FROM management_schema.section sec
INNER JOIN management_schema.school_class sc
    ON sc.class_id = sec.class_id
LEFT JOIN (
    SELECT class_id, section_id, COUNT(1) AS enrolled_count
    FROM student_schema.student
    WHERE is_active = 1
    GROUP BY class_id, section_id
) stu
    ON stu.class_id = sec.class_id
   AND stu.section_id = sec.section_id
ORDER BY sec.section_id;
GO

PRINT N'================================================================================';
PRINT N'CAMPUS SUMMARY: Seating Capacity by Campus / Branch';
PRINT N'================================================================================';

SELECT
    CASE WHEN sec.class_id <= 10 THEN N'Central Campus (Branch 1)' ELSE N'North Campus (Branch 2)' END AS campus_name,
    COUNT(sec.section_id) AS total_sections,
    SUM(sec.capacity) AS total_capacity,
    SUM(ISNULL(stu.enrolled_count, 0)) AS total_enrolled,
    SUM(sec.capacity) - SUM(ISNULL(stu.enrolled_count, 0)) AS total_available_seats,
    CAST(ROUND(CAST(SUM(ISNULL(stu.enrolled_count, 0)) AS FLOAT) / CAST(SUM(sec.capacity) AS FLOAT) * 100.0, 1) AS DECIMAL(5,1)) AS overall_utilization_pct
FROM management_schema.section sec
INNER JOIN management_schema.school_class sc
    ON sc.class_id = sec.class_id
LEFT JOIN (
    SELECT class_id, section_id, COUNT(1) AS enrolled_count
    FROM student_schema.student
    WHERE is_active = 1
    GROUP BY class_id, section_id
) stu
    ON stu.class_id = sec.class_id
   AND stu.section_id = sec.section_id
GROUP BY CASE WHEN sec.class_id <= 10 THEN N'Central Campus (Branch 1)' ELSE N'North Campus (Branch 2)' END;
GO

PRINT N'================================================================================';
PRINT N'SCRIPT 050 COMPLETED SUCCESSFULLY';
PRINT N'================================================================================';
GO
