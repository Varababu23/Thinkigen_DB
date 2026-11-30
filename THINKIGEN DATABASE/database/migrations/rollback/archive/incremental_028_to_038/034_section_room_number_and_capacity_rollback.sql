/* Module: 034_section_room_number_and_capacity_rollback (management domain) */
/*
    Rollback:  034_section_room_number_and_capacity_rollback
    Purpose:   Reverts changes made by migration 034:
               - Drops index IX_section_room_number.
               - Drops check constraint CK_section_capacity.
               - Drops default constraint DF_section_capacity.
               - Drops columns capacity and room_number.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'========================================================================';
PRINT N'Rolling back Migration 034: Section Room Number and Capacity...';
PRINT N'========================================================================';

-- 1. Drop index IX_section_room_number
IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_section_room_number'
      AND object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Dropping index IX_section_room_number...';
    DROP INDEX IX_section_room_number ON management_schema.section;
END;
GO

-- 2. Drop check constraint CK_section_capacity
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Dropping constraint CK_section_capacity...';
    ALTER TABLE management_schema.section
        DROP CONSTRAINT CK_section_capacity;
END;
GO

-- 3. Drop default constraint DF_section_capacity
IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE name = N'DF_section_capacity'
      AND parent_object_id = OBJECT_ID(N'management_schema.section')
)
BEGIN
    PRINT N'Dropping constraint DF_section_capacity...';
    ALTER TABLE management_schema.section
        DROP CONSTRAINT DF_section_capacity;
END;
GO

-- 4. Drop column capacity
IF COL_LENGTH(N'management_schema.section', N'capacity') IS NOT NULL
BEGIN
    PRINT N'Dropping column capacity...';
    ALTER TABLE management_schema.section
        DROP COLUMN capacity;
END;
GO

-- 5. Drop column room_number
IF COL_LENGTH(N'management_schema.section', N'room_number') IS NOT NULL
BEGIN
    PRINT N'Dropping column room_number...';
    ALTER TABLE management_schema.section
        DROP COLUMN room_number;
END;
GO

PRINT N'Rollback 034 completed successfully.';
GO
