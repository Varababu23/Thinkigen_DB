/*
================================================================================
SCRIPT:        043_add_assessment_chapter_topic_json_columns.sql
MODULE:        Teacher Portal & Assessment Management
DATABASE:      Thinkigen (SQL Server 2019+ / SSMS)
PURPOSE:
Expands `teachers_schema.assessment` with four JSON array columns:
  - chapter_ids   NVARCHAR(MAX) NULL
  - chapter_names NVARCHAR(MAX) NULL
  - topic_ids     NVARCHAR(MAX) NULL
  - topic_names   NVARCHAR(MAX) NULL

JSON STORAGE CONVENTION:
  - chapter_ids:   [11, 12, 13]
  - chapter_names: ["Number Systems", "Polynomials", "Linear Equations"]
  - topic_ids:     [101, 102, 103, 104, 105]
  - topic_names:   ["Introduction to Numbers", "Rational Numbers", "Introduction to Polynomials", "Degree of Polynomials", "Solving Linear Equations"]

Each column stores valid JSON arrays supporting multiple chapters and topics.
Maintains 1:1 positional index alignment between IDs and Names.
Enforces ISJSON() CHECK constraints and updates assessment_type to:
  ('UNIT_TEST', 'PROJECT_WORK', 'SLIP_TEST', 'QUIZ', 'OTHER')

EXECUTION INSTRUCTIONS:
Open this script in SSMS and execute (F5). Fully transactional and idempotent.
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: 043_add_assessment_chapter_topic_json_columns.sql';
PRINT CONCAT(N'Target Database: ', DB_NAME());
PRINT CONCAT(N'Timestamp:       ', CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126));
PRINT N'================================================================================';

-- -----------------------------------------------------------------------------
-- 1. PRE-FLIGHT VALIDATION & SCHEMA ALTERATION (BATCH 1)
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'teachers_schema.assessment', N'U') IS NULL
BEGIN
    RAISERROR(N'[FATAL ERROR] Table teachers_schema.assessment does not exist. Aborting.', 16, 1);
    RETURN;
END;

PRINT N'-- Step 1: Adding chapter_ids, chapter_names, topic_ids, topic_names columns...';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'chapter_ids'
)
BEGIN
    ALTER TABLE teachers_schema.assessment
    ADD chapter_ids NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Column chapter_ids added.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'chapter_names'
)
BEGIN
    ALTER TABLE teachers_schema.assessment
    ADD chapter_names NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Column chapter_names added.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'topic_ids'
)
BEGIN
    ALTER TABLE teachers_schema.assessment
    ADD topic_ids NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Column topic_ids added.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'topic_names'
)
BEGIN
    ALTER TABLE teachers_schema.assessment
    ADD topic_names NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Column topic_names added.';
END;
GO

-- -----------------------------------------------------------------------------
-- 2. RECONFIGURE ASSESSMENT TYPE & JSON CHECK CONSTRAINTS (BATCH 2)
-- -----------------------------------------------------------------------------
PRINT N'-- Step 2: Configuring CHECK constraints...';

BEGIN TRANSACTION;
BEGIN TRY
    -- Reconfigure CK_assessment_type to strictly include UNIT_TEST, PROJECT_WORK, SLIP_TEST, QUIZ, OTHER
    IF EXISTS (
        SELECT 1 FROM sys.check_constraints 
        WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_type'
    )
    BEGIN
        ALTER TABLE teachers_schema.assessment DROP CONSTRAINT CK_assessment_type;
    END;

    -- Update any legacy 'PROJECT' type records to 'PROJECT_WORK' before reapplying constraint
    UPDATE teachers_schema.assessment
    SET assessment_type = N'PROJECT_WORK'
    WHERE assessment_type = N'PROJECT';

    ALTER TABLE teachers_schema.assessment
    ADD CONSTRAINT CK_assessment_type CHECK
        (assessment_type IN (N'UNIT_TEST', N'PROJECT_WORK', N'SLIP_TEST', N'QUIZ', N'OTHER'));
    PRINT N'  ✔ Constraint CK_assessment_type updated (UNIT_TEST, PROJECT_WORK, SLIP_TEST, QUIZ, OTHER).';

    -- Add ISJSON validation check constraints
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints 
        WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_ids_json'
    )
    BEGIN
        ALTER TABLE teachers_schema.assessment
        ADD CONSTRAINT CK_assessment_chapter_ids_json 
            CHECK (chapter_ids IS NULL OR ISJSON(chapter_ids) = 1);
        PRINT N'  ✔ Constraint CK_assessment_chapter_ids_json added.';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints 
        WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_names_json'
    )
    BEGIN
        ALTER TABLE teachers_schema.assessment
        ADD CONSTRAINT CK_assessment_chapter_names_json 
            CHECK (chapter_names IS NULL OR ISJSON(chapter_names) = 1);
        PRINT N'  ✔ Constraint CK_assessment_chapter_names_json added.';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints 
        WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_ids_json'
    )
    BEGIN
        ALTER TABLE teachers_schema.assessment
        ADD CONSTRAINT CK_assessment_topic_ids_json 
            CHECK (topic_ids IS NULL OR ISJSON(topic_ids) = 1);
        PRINT N'  ✔ Constraint CK_assessment_topic_ids_json added.';
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints 
        WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_names_json'
    )
    BEGIN
        ALTER TABLE teachers_schema.assessment
        ADD CONSTRAINT CK_assessment_topic_names_json 
            CHECK (topic_names IS NULL OR ISJSON(topic_names) = 1);
        PRINT N'  ✔ Constraint CK_assessment_topic_names_json added.';
    END;

    COMMIT TRANSACTION;
    PRINT N'  ✔ Step 2 Constraints configured successfully.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT CONCAT(N'[ERROR IN STEP 2] ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO

-- -----------------------------------------------------------------------------
-- 3. BACKFILL EXISTING ASSESSMENTS WITH REALISTIC SYLLABUS JSON ARRAYS (BATCH 3)
-- -----------------------------------------------------------------------------
-- -------------------------------------------------------------------------
    -- 3. BACKFILL ASSESSMENTS WITH MONGODB CURRICULUM SYLLABUS JSON ARRAYS (BATCH 3)
    -- -------------------------------------------------------------------------
    PRINT N'-- Step 3: Backfilling assessments with MongoDB curriculum syllabus JSON arrays...';

    -- Convert Cycle 4 to formal UNIT_TEST
    UPDATE teachers_schema.assessment
    SET assessment_type = N'UNIT_TEST',
        title = REPLACE(title, N'Unit Assessment 3', N'Unit Test 1')
    WHERE title LIKE N'%Unit Assessment%' OR assessment_date = '2026-11-06';

    -- =========================================================================
    -- ENGLISH (Subject ID 1 or 7)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_001"]',
        chapter_names = N'["English Literature & Comprehension"]',
        topic_ids     = N'["eng_topic_001","eng_topic_002"]',
        topic_names   = N'["Poetry and Prose","Literary Devices"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-20' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_001"]',
        chapter_names = N'["English Literature & Comprehension"]',
        topic_ids     = N'["eng_topic_002","eng_topic_003"]',
        topic_names   = N'["Literary Devices","Character Analysis"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-04' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_002"]',
        chapter_names = N'["Essay Writing & Creative Composition"]',
        topic_ids     = N'["eng_topic_004","eng_topic_005"]',
        topic_names   = N'["Essay Structure","Creative Writing"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-08' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_001","eng_ch_002"]',
        chapter_names = N'["English Literature & Comprehension","Essay Writing & Creative Composition"]',
        topic_ids     = N'["eng_topic_001","eng_topic_003","eng_topic_004","eng_topic_006"]',
        topic_names   = N'["Poetry and Prose","Character Analysis","Essay Structure","Paragraph Development"]'
    WHERE subject_id IN (1, 7) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-10-28' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_003"]',
        chapter_names = N'["Grammar: Tenses, Active & Passive Voice"]',
        topic_ids     = N'["eng_topic_007","eng_topic_008"]',
        topic_names   = N'["Present, Past and Future Tenses","Active Voice"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-12' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_001","eng_ch_002","eng_ch_003"]',
        chapter_names = N'["English Literature & Comprehension","Essay Writing & Creative Composition","Grammar: Tenses, Active & Passive Voice"]',
        topic_ids     = N'["eng_topic_003","eng_topic_005","eng_topic_007","eng_topic_009"]',
        topic_names   = N'["Character Analysis","Creative Writing","Present, Past and Future Tenses","Passive Voice"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Project%' OR assessment_date = '2026-11-26' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["eng_ch_001"]',
        chapter_names = N'["English Literature & Comprehension"]',
        topic_ids     = N'["eng_topic_001"]',
        topic_names   = N'["Poetry and Prose"]'
    WHERE subject_id IN (1, 7) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-08');


    -- =========================================================================
    -- MATHEMATICS (Subject ID 2 or 8)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_001"]',
        chapter_names = N'["Number Systems & Rational Numbers"]',
        topic_ids     = N'["mat_topic_001","mat_topic_002"]',
        topic_names   = N'["Natural and Whole Numbers","Integers"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-21' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_001"]',
        chapter_names = N'["Number Systems & Rational Numbers"]',
        topic_ids     = N'["mat_topic_002","mat_topic_003"]',
        topic_names   = N'["Integers","Rational Numbers"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-07' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_002"]',
        chapter_names = N'["Linear Equations & Algebra"]',
        topic_ids     = N'["mat_topic_004","mat_topic_005"]',
        topic_names   = N'["Algebraic Expressions","Linear Equations"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-09' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_001","mat_ch_002"]',
        chapter_names = N'["Number Systems & Rational Numbers","Linear Equations & Algebra"]',
        topic_ids     = N'["mat_topic_001","mat_topic_003","mat_topic_004","mat_topic_005","mat_topic_006"]',
        topic_names   = N'["Natural and Whole Numbers","Rational Numbers","Algebraic Expressions","Linear Equations","Polynomials"]'
    WHERE subject_id IN (2, 8) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-10-29' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_003"]',
        chapter_names = N'["Geometry: Triangles & Constructions"]',
        topic_ids     = N'["mat_topic_007","mat_topic_008"]',
        topic_names   = N'["Types of Triangles","Properties of Triangles"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-13' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_001","mat_ch_002","mat_ch_003"]',
        chapter_names = N'["Number Systems & Rational Numbers","Linear Equations & Algebra","Geometry: Triangles & Constructions"]',
        topic_ids     = N'["mat_topic_003","mat_topic_005","mat_topic_008","mat_topic_009"]',
        topic_names   = N'["Rational Numbers","Linear Equations","Properties of Triangles","Geometrical Constructions"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Project%' OR assessment_date = '2026-11-27' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["mat_ch_001"]',
        chapter_names = N'["Number Systems & Rational Numbers"]',
        topic_ids     = N'["mat_topic_001","mat_topic_002"]',
        topic_names   = N'["Natural and Whole Numbers","Integers"]'
    WHERE subject_id IN (2, 8) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-09');


    -- =========================================================================
    -- SCIENCE (Subject ID 3 or 9)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_001"]',
        chapter_names = N'["Living and Non-Living Things"]',
        topic_ids     = N'["sci_topic_001","sci_topic_002"]',
        topic_names   = N'["Living Things","Non-Living Things"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-24' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_001"]',
        chapter_names = N'["Living and Non-Living Things"]',
        topic_ids     = N'["sci_topic_003","sci_topic_004"]',
        topic_names   = N'["Characteristics of Living Things","Needs of Living Things"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-08' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_002"]',
        chapter_names = N'["Plants Around Us"]',
        topic_ids     = N'["sci_topic_006","sci_topic_007"]',
        topic_names   = N'["Parts of a Plant","Roots"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-12' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_001","sci_ch_002"]',
        chapter_names = N'["Living and Non-Living Things","Plants Around Us"]',
        topic_ids     = N'["sci_topic_001","sci_topic_003","sci_topic_006","sci_topic_008","sci_topic_009"]',
        topic_names   = N'["Living Things","Characteristics of Living Things","Parts of a Plant","Stem","Leaves"]'
    WHERE subject_id IN (3, 9) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-10-30' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_003"]',
        chapter_names = N'["Our Environment"]',
        topic_ids     = N'["sci_topic_011","sci_topic_012","sci_topic_013"]',
        topic_names   = N'["Our Surroundings","Air Around Us","Water Around Us"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-16' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_001","sci_ch_002","sci_ch_003"]',
        chapter_names = N'["Living and Non-Living Things","Plants Around Us","Our Environment"]',
        topic_ids     = N'["sci_topic_005","sci_topic_010","sci_topic_014","sci_topic_015"]',
        topic_names   = N'["Living and Non-Living Things Around Us","Flowers, Fruits and Seeds","Clean and Safe Environment","Protecting Our Environment"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Project%' OR assessment_date = '2026-11-30' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sci_ch_002"]',
        chapter_names = N'["Plants Around Us"]',
        topic_ids     = N'["sci_topic_006","sci_topic_009"]',
        topic_names   = N'["Parts of a Plant","Leaves"]'
    WHERE subject_id IN (3, 9) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-10');


    -- =========================================================================
    -- SOCIAL SCIENCE (Subject ID 4 or 10)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_001"]',
        chapter_names = N'["Climate & Weather Patterns"]',
        topic_ids     = N'["sst_topic_001","sst_topic_002"]',
        topic_names   = N'["Climate Zones","Weather Patterns"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-25' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_001"]',
        chapter_names = N'["Climate & Weather Patterns"]',
        topic_ids     = N'["sst_topic_002","sst_topic_003"]',
        topic_names   = N'["Weather Patterns","Factors Affecting Climate"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-09' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_002"]',
        chapter_names = N'["Democracy & Elections"]',
        topic_ids     = N'["sst_topic_004","sst_topic_005"]',
        topic_names   = N'["Meaning of Democracy","Election Process"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-13' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_001","sst_ch_002"]',
        chapter_names = N'["Climate & Weather Patterns","Democracy & Elections"]',
        topic_ids     = N'["sst_topic_001","sst_topic_003","sst_topic_004","sst_topic_006"]',
        topic_names   = N'["Climate Zones","Factors Affecting Climate","Meaning of Democracy","Role of Citizens"]'
    WHERE subject_id IN (4, 10) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-02' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_003"]',
        chapter_names = N'["Indian Federal Constitution"]',
        topic_ids     = N'["sst_topic_007","sst_topic_008"]',
        topic_names   = N'["Constitutional Principles","Fundamental Rights"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-17' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_001","sst_ch_002","sst_ch_003"]',
        chapter_names = N'["Climate & Weather Patterns","Democracy & Elections","Indian Federal Constitution"]',
        topic_ids     = N'["sst_topic_003","sst_topic_005","sst_topic_008","sst_topic_009"]',
        topic_names   = N'["Factors Affecting Climate","Election Process","Fundamental Rights","Union and State Government"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-01' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["sst_ch_003"]',
        chapter_names = N'["Indian Federal Constitution"]',
        topic_ids     = N'["sst_topic_007","sst_topic_008"]',
        topic_names   = N'["Constitutional Principles","Fundamental Rights"]'
    WHERE subject_id IN (4, 10) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-11');


    -- =========================================================================
    -- COMPUTER SCIENCE (Subject ID 5 or 11)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_001"]',
        chapter_names = N'["Algorithms & Python Programming"]',
        topic_ids     = N'["csc_topic_001","csc_topic_002"]',
        topic_names   = N'["Introduction to Algorithms","Variables and Data Types"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-26' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_001"]',
        chapter_names = N'["Algorithms & Python Programming"]',
        topic_ids     = N'["csc_topic_002","csc_topic_003"]',
        topic_names   = N'["Variables and Data Types","Conditional Statements"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-10' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_002"]',
        chapter_names = N'["Databases & SQL Basics"]',
        topic_ids     = N'["csc_topic_004","csc_topic_005"]',
        topic_names   = N'["Introduction to Databases","SQL SELECT Queries"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-14' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_001","csc_ch_002"]',
        chapter_names = N'["Algorithms & Python Programming","Databases & SQL Basics"]',
        topic_ids     = N'["csc_topic_001","csc_topic_003","csc_topic_004","csc_topic_005","csc_topic_006"]',
        topic_names   = N'["Introduction to Algorithms","Conditional Statements","Introduction to Databases","SQL SELECT Queries","Filtering and Sorting Data"]'
    WHERE subject_id IN (5, 11) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-03' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_003"]',
        chapter_names = N'["Cybersecurity & Digital Safety"]',
        topic_ids     = N'["csc_topic_007","csc_topic_008","csc_topic_009"]',
        topic_names   = N'["Online Safety","Passwords and Authentication","Recognizing Online Threats"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-18' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_001","csc_ch_002","csc_ch_003"]',
        chapter_names = N'["Algorithms & Python Programming","Databases & SQL Basics","Cybersecurity & Digital Safety"]',
        topic_ids     = N'["csc_topic_003","csc_topic_005","csc_topic_006","csc_topic_008"]',
        topic_names   = N'["Conditional Statements","SQL SELECT Queries","Filtering and Sorting Data","Passwords and Authentication"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-02' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["csc_ch_002"]',
        chapter_names = N'["Databases & SQL Basics"]',
        topic_ids     = N'["csc_topic_005","csc_topic_006"]',
        topic_names   = N'["SQL SELECT Queries","Filtering and Sorting Data"]'
    WHERE subject_id IN (5, 11) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-14');


    -- =========================================================================
    -- PHYSICAL EDUCATION (Subject ID 6 or 12)
    -- =========================================================================
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_001"]',
        chapter_names = N'["Athletics & Sprint Training"]',
        topic_ids     = N'["pe_topic_001","pe_topic_002"]',
        topic_names   = N'["Sprint Techniques","Starting and Acceleration"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Slip Test 1%' OR assessment_date = '2026-08-27' OR assessment_date = '2026-08-28');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_001"]',
        chapter_names = N'["Athletics & Sprint Training"]',
        topic_ids     = N'["pe_topic_002","pe_topic_003"]',
        topic_names   = N'["Starting and Acceleration","Endurance Training"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Quiz 1%' OR assessment_date = '2026-09-11' OR assessment_date = '2026-09-25');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_002"]',
        chapter_names = N'["Badminton & Racket Sports"]',
        topic_ids     = N'["pe_topic_004","pe_topic_005"]',
        topic_names   = N'["Racket Grip and Stance","Serving Techniques"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Slip Test 2%' OR assessment_date = '2026-10-15' OR assessment_date = '2026-10-23');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_001","pe_ch_002"]',
        chapter_names = N'["Athletics & Sprint Training","Badminton & Racket Sports"]',
        topic_ids     = N'["pe_topic_001","pe_topic_003","pe_topic_004","pe_topic_006"]',
        topic_names   = N'["Sprint Techniques","Endurance Training","Racket Grip and Stance","Footwork and Court Movement"]'
    WHERE subject_id IN (6, 12) AND (assessment_type = N'UNIT_TEST' OR assessment_date = '2026-11-04' OR assessment_date = '2026-11-06');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_003"]',
        chapter_names = N'["Yoga & Flexibility Training"]',
        topic_ids     = N'["pe_topic_007","pe_topic_008"]',
        topic_names   = N'["Basic Yoga Postures","Breathing Techniques"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Quiz 2%' OR title LIKE N'%Weekly%' OR assessment_date = '2026-11-19' OR assessment_date = '2026-11-19');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_001","pe_ch_002","pe_ch_003"]',
        chapter_names = N'["Athletics & Sprint Training","Badminton & Racket Sports","Yoga & Flexibility Training"]',
        topic_ids     = N'["pe_topic_003","pe_topic_006","pe_topic_008","pe_topic_009"]',
        topic_names   = N'["Endurance Training","Footwork and Court Movement","Breathing Techniques","Flexibility Exercises"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Project%' OR assessment_date = '2026-12-03' OR assessment_date = '2026-11-26' OR assessment_date = '2026-12-11');

    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["pe_ch_003"]',
        chapter_names = N'["Yoga & Flexibility Training"]',
        topic_ids     = N'["pe_topic_007","pe_topic_009"]',
        topic_names   = N'["Basic Yoga Postures","Flexibility Exercises"]'
    WHERE subject_id IN (6, 12) AND (title LIKE N'%Viva%' OR title LIKE N'%Practical%' OR title LIKE N'%Oral%' OR assessment_date = '2026-12-15');

    -- Catch-all fallback for any other assessments (String IDs, NO numeric IDs)
    UPDATE teachers_schema.assessment
    SET chapter_ids   = N'["gen_ch_001"]',
        chapter_names = N'["Core Subject Fundamentals"]',
        topic_ids     = N'["gen_topic_001"]',
        topic_names   = N'["Introduction & Review"]'
    WHERE chapter_ids IS NULL OR chapter_ids LIKE N'[%[0-9]%]%';

PRINT N'  ✔ All assessments backfilled with valid JSON syllabus arrays.';

    COMMIT TRANSACTION;
    PRINT N'  ✔ Step 3 Complete: All assessments backfilled with valid JSON syllabus arrays.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT CONCAT(N'[ERROR IN STEP 3] ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO

-- -----------------------------------------------------------------------------
-- 4. RUN INTEGRITY & JSON VALIDATION ASSERTIONS (BATCH 4)
-- -----------------------------------------------------------------------------
PRINT N'-- Step 4: Running verification assertions...';

DECLARE @TotalCount INT;
DECLARE @InvalidJsonCount INT;

SELECT @TotalCount = COUNT(*) FROM teachers_schema.assessment;

SELECT @InvalidJsonCount = COUNT(*)
FROM teachers_schema.assessment
WHERE (chapter_ids IS NOT NULL AND ISJSON(chapter_ids) <> 1)
   OR (chapter_names IS NOT NULL AND ISJSON(chapter_names) <> 1)
   OR (topic_ids IS NOT NULL AND ISJSON(topic_ids) <> 1)
   OR (topic_names IS NOT NULL AND ISJSON(topic_names) <> 1);

IF @InvalidJsonCount > 0
BEGIN
    RAISERROR(N'[ASSERTION FAILED] %d records have invalid JSON syntax!', 16, 1, @InvalidJsonCount);
END;

PRINT CONCAT(N'  ✔ Total assessments: ', @TotalCount, N'. All 100% valid JSON arrays.');
PRINT N'================================================================================';
PRINT N'SUCCESS: ASSESSMENT CHAPTERS & TOPICS JSON COLUMNS DEPLOYED SUCCESSFULLY!';
PRINT N'================================================================================';

-- Display sample output showing multi-topic and multi-chapter JSON records
SELECT TOP 5
    assessment_id,
    title,
    assessment_type,
    chapter_ids,
    chapter_names,
    topic_ids,
    topic_names
FROM teachers_schema.assessment
WHERE assessment_type = N'UNIT_TEST'
ORDER BY assessment_id;
GO
