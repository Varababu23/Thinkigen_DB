/* Module migration: 034_section_room_number_and_capacity.sql */
/*
    Migration: 034_section_room_number_and_capacity
    Purpose:   Add room_number (NVARCHAR(50) NULL) and capacity (INT NOT NULL DEFAULT 40)
               to management_schema.section to support physical homeroom/classroom allocation
               and section seating capacity tracking.

    Design notes:
    - room_number: Stores alphanumeric physical room identifier (e.g., '101', '102', '201', '202', 'LAB-1').
    - capacity: INT NOT NULL with default constraint DF_section_capacity DEFAULT (40).
    - CK_section_capacity ensures positive capacity: (capacity > 0 AND capacity <= 150).
    - IX_section_room_number filtered index on (room_number) WHERE room_number IS NOT NULL
      for fast room allocation and collision check queries.
    - Idempotent backfill maps existing sections to systematic campus floor rooms:
      Central Campus (Class 1-10, Sections 1-20): Rooms 101-110, 201-210, Capacity 40.
      North Campus (Class 1-10, Sections 21-40): Rooms 301-310, 401-410, Capacity 40.

    Rollback:
    - See database/migrations/rollback/034_section_room_number_and_capacity_rollback.sql
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Applying Migration 034: Section Room Number and Capacity...';
PRINT N'========================================================================';

-- 1. Add column room_number
IF COL_LENGTH(N'management_schema.section', N'room_number') IS NULL
BEGIN
    PRINT N'Adding column room_number to management_schema.section...';
    ALTER TABLE management_schema.section
        ADD room_number NVARCHAR(50) NULL;
END;
GO

-- 2. Add column capacity (nullable initially for safe backfill)
IF COL_LENGTH(N'management_schema.section', N'capacity') IS NULL
BEGIN
    PRINT N'Adding column capacity to management_schema.section...';
    ALTER TABLE management_schema.section
        ADD capacity INT NULL;
END;
GO

-- 3. Backfill existing records with systematic room numbers and default capacity
IF EXISTS (
    SELECT 1 FROM management_schema.section
    WHERE capacity IS NULL OR room_number IS NULL
)
BEGIN
    PRINT N'Backfilling room_number and capacity for existing sections...';
    
    -- Set default capacity 40 where null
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
END;
GO

-- 4. Apply DEFAULT constraint and make capacity NOT NULL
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

-- 5. Add check constraint for valid capacity range
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Adding constraint CK_section_capacity...';
    ALTER TABLE management_schema.section
        WITH CHECK ADD CONSTRAINT CK_section_capacity
        CHECK (capacity > 0 AND capacity <= 150);
END;
GO

-- 6. Add index on room_number for room allocation queries
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_room_number'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Creating index IX_section_room_number...';
    CREATE NONCLUSTERED INDEX IX_section_room_number
        ON management_schema.section (room_number)
        WHERE room_number IS NOT NULL;
END;
GO

PRINT N'Migration 034 completed successfully.';
GO
