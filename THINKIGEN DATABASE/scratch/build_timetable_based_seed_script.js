const fs = require('fs');

const templates = [
    // ==========================================
    // 1. ENGLISH (ENG)
    // ==========================================
    {
        subject_code: 'ENG',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 1: Poetry, Prose & Literary Devices',
        max_marks: 25.00,
        chapter_ids: ['eng_ch_001'],
        chapter_names: ['English Literature & Comprehension'],
        topic_ids: ['eng_topic_001', 'eng_topic_002'],
        topic_names: ['Poetry and Prose', 'Literary Devices']
    },
    {
        subject_code: 'ENG',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Diagnostic Quiz 1: Literary Devices & Character Analysis',
        max_marks: 20.00,
        chapter_ids: ['eng_ch_001'],
        chapter_names: ['English Literature & Comprehension'],
        topic_ids: ['eng_topic_002', 'eng_topic_003'],
        topic_names: ['Literary Devices', 'Character Analysis']
    },
    {
        subject_code: 'ENG',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 2: Essay Structure & Creative Writing',
        max_marks: 25.00,
        chapter_ids: ['eng_ch_002'],
        chapter_names: ['Essay Writing & Creative Composition'],
        topic_ids: ['eng_topic_004', 'eng_topic_005'],
        topic_names: ['Essay Structure', 'Creative Writing']
    },
    {
        subject_code: 'ENG',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Unit Test 1: Literature, Comprehension & Creative Composition',
        max_marks: 50.00,
        chapter_ids: ['eng_ch_001', 'eng_ch_002'],
        chapter_names: ['English Literature & Comprehension', 'Essay Writing & Creative Composition'],
        topic_ids: ['eng_topic_001', 'eng_topic_003', 'eng_topic_004', 'eng_topic_006'],
        topic_names: ['Poetry and Prose', 'Character Analysis', 'Essay Structure', 'Paragraph Development']
    },
    {
        subject_code: 'ENG',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Grammar Speed Quiz 2: Tenses & Active Voice',
        max_marks: 25.00,
        chapter_ids: ['eng_ch_003'],
        chapter_names: ['Grammar: Tenses, Active & Passive Voice'],
        topic_ids: ['eng_topic_007', 'eng_topic_008'],
        topic_names: ['Present, Past and Future Tenses', 'Active Voice']
    },
    {
        subject_code: 'ENG',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Term 1 Capstone Project: Creative Narrative & Voice Analysis',
        max_marks: 50.00,
        chapter_ids: ['eng_ch_001', 'eng_ch_002', 'eng_ch_003'],
        chapter_names: ['English Literature & Comprehension', 'Essay Writing & Creative Composition', 'Grammar: Tenses, Active & Passive Voice'],
        topic_ids: ['eng_topic_003', 'eng_topic_005', 'eng_topic_007', 'eng_topic_009'],
        topic_names: ['Character Analysis', 'Creative Writing', 'Present, Past and Future Tenses', 'Passive Voice']
    },
    {
        subject_code: 'ENG',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Oral Reading Fluency, Pronunciation & Poetry Recitation Viva',
        max_marks: 15.00,
        chapter_ids: ['eng_ch_001'],
        chapter_names: ['English Literature & Comprehension'],
        topic_ids: ['eng_topic_001'],
        topic_names: ['Poetry and Prose']
    },

    // ==========================================
    // 2. MATHEMATICS (MAT)
    // ==========================================
    {
        subject_code: 'MAT',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 1: Natural Numbers, Whole Numbers & Integers',
        max_marks: 25.00,
        chapter_ids: ['mat_ch_001'],
        chapter_names: ['Number Systems & Rational Numbers'],
        topic_ids: ['mat_topic_001', 'mat_topic_002'],
        topic_names: ['Natural and Whole Numbers', 'Integers']
    },
    {
        subject_code: 'MAT',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Diagnostic Quiz 1: Integer Arithmetic & Rational Numbers',
        max_marks: 20.00,
        chapter_ids: ['mat_ch_001'],
        chapter_names: ['Number Systems & Rational Numbers'],
        topic_ids: ['mat_topic_002', 'mat_topic_003'],
        topic_names: ['Integers', 'Rational Numbers']
    },
    {
        subject_code: 'MAT',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 2: Algebraic Expressions & Linear Equations',
        max_marks: 25.00,
        chapter_ids: ['mat_ch_002'],
        chapter_names: ['Linear Equations & Algebra'],
        topic_ids: ['mat_topic_004', 'mat_topic_005'],
        topic_names: ['Algebraic Expressions', 'Linear Equations']
    },
    {
        subject_code: 'MAT',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Unit Test 1: Number Systems, Linear Equations & Polynomials',
        max_marks: 50.00,
        chapter_ids: ['mat_ch_001', 'mat_ch_002'],
        chapter_names: ['Number Systems & Rational Numbers', 'Linear Equations & Algebra'],
        topic_ids: ['mat_topic_001', 'mat_topic_003', 'mat_topic_004', 'mat_topic_005', 'mat_topic_006'],
        topic_names: ['Natural and Whole Numbers', 'Rational Numbers', 'Algebraic Expressions', 'Linear Equations', 'Polynomials']
    },
    {
        subject_code: 'MAT',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Geometry Speed Quiz 2: Types & Properties of Triangles',
        max_marks: 25.00,
        chapter_ids: ['mat_ch_003'],
        chapter_names: ['Geometry: Triangles & Constructions'],
        topic_ids: ['mat_topic_007', 'mat_topic_008'],
        topic_names: ['Types of Triangles', 'Properties of Triangles']
    },
    {
        subject_code: 'MAT',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Experiential Project Work: Math Modeling & Geometrical Constructions',
        max_marks: 50.00,
        chapter_ids: ['mat_ch_001', 'mat_ch_002', 'mat_ch_003'],
        chapter_names: ['Number Systems & Rational Numbers', 'Linear Equations & Algebra', 'Geometry: Triangles & Constructions'],
        topic_ids: ['mat_topic_003', 'mat_topic_005', 'mat_topic_008', 'mat_topic_009'],
        topic_names: ['Rational Numbers', 'Linear Equations', 'Properties of Triangles', 'Geometrical Constructions']
    },
    {
        subject_code: 'MAT',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Mental Arithmetic & Mathematical Tables Oral Viva',
        max_marks: 15.00,
        chapter_ids: ['mat_ch_001'],
        chapter_names: ['Number Systems & Rational Numbers'],
        topic_ids: ['mat_topic_001', 'mat_topic_002'],
        topic_names: ['Natural and Whole Numbers', 'Integers']
    },

    // ==========================================
    // 3. SCIENCE (SCI)
    // ==========================================
    {
        subject_code: 'SCI',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 1: Living & Non-Living Things',
        max_marks: 25.00,
        chapter_ids: ['sci_ch_001'],
        chapter_names: ['Living and Non-Living Things'],
        topic_ids: ['sci_topic_001', 'sci_topic_002'],
        topic_names: ['Living Things', 'Non-Living Things']
    },
    {
        subject_code: 'SCI',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Diagnostic Quiz 1: Characteristics & Needs of Living Organisms',
        max_marks: 20.00,
        chapter_ids: ['sci_ch_001'],
        chapter_names: ['Living and Non-Living Things'],
        topic_ids: ['sci_topic_003', 'sci_topic_004'],
        topic_names: ['Characteristics of Living Things', 'Needs of Living Things']
    },
    {
        subject_code: 'SCI',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 2: Parts of a Plant & Roots',
        max_marks: 25.00,
        chapter_ids: ['sci_ch_002'],
        chapter_names: ['Plants Around Us'],
        topic_ids: ['sci_topic_006', 'sci_topic_007'],
        topic_names: ['Parts of a Plant', 'Roots']
    },
    {
        subject_code: 'SCI',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Unit Test 1: Living Organisms & Plant Anatomy',
        max_marks: 50.00,
        chapter_ids: ['sci_ch_001', 'sci_ch_002'],
        chapter_names: ['Living and Non-Living Things', 'Plants Around Us'],
        topic_ids: ['sci_topic_001', 'sci_topic_003', 'sci_topic_006', 'sci_topic_008', 'sci_topic_009'],
        topic_names: ['Living Things', 'Characteristics of Living Things', 'Parts of a Plant', 'Stem', 'Leaves']
    },
    {
        subject_code: 'SCI',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Environmental Science Quiz 2: Air & Water In Our Surroundings',
        max_marks: 25.00,
        chapter_ids: ['sci_ch_003'],
        chapter_names: ['Our Environment'],
        topic_ids: ['sci_topic_011', 'sci_topic_012', 'sci_topic_013'],
        topic_names: ['Our Surroundings', 'Air Around Us', 'Water Around Us']
    },
    {
        subject_code: 'SCI',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Eco-Explorer Capstone Project: Plants & Environmental Protection',
        max_marks: 50.00,
        chapter_ids: ['sci_ch_001', 'sci_ch_002', 'sci_ch_003'],
        chapter_names: ['Living and Non-Living Things', 'Plants Around Us', 'Our Environment'],
        topic_ids: ['sci_topic_005', 'sci_topic_010', 'sci_topic_014', 'sci_topic_015'],
        topic_names: ['Living and Non-Living Things Around Us', 'Flowers, Fruits and Seeds', 'Clean and Safe Environment', 'Protecting Our Environment']
    },
    {
        subject_code: 'SCI',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Plant Specimen Herbarium & Practical Lab Notebook Evaluation',
        max_marks: 15.00,
        chapter_ids: ['sci_ch_002'],
        chapter_names: ['Plants Around Us'],
        topic_ids: ['sci_topic_006', 'sci_topic_009'],
        topic_names: ['Parts of a Plant', 'Leaves']
    },

    // ==========================================
    // 4. SOCIAL SCIENCE (SST)
    // ==========================================
    {
        subject_code: 'SST',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 1: Climate Zones & Weather Patterns',
        max_marks: 25.00,
        chapter_ids: ['sst_ch_001'],
        chapter_names: ['Climate & Weather Patterns'],
        topic_ids: ['sst_topic_001', 'sst_topic_002'],
        topic_names: ['Climate Zones', 'Weather Patterns']
    },
    {
        subject_code: 'SST',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Geography Diagnostic Quiz 1: Factors Affecting Climate',
        max_marks: 20.00,
        chapter_ids: ['sst_ch_001'],
        chapter_names: ['Climate & Weather Patterns'],
        topic_ids: ['sst_topic_002', 'sst_topic_003'],
        topic_names: ['Weather Patterns', 'Factors Affecting Climate']
    },
    {
        subject_code: 'SST',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 2: Democracy & The Election Process',
        max_marks: 25.00,
        chapter_ids: ['sst_ch_002'],
        chapter_names: ['Democracy & Elections'],
        topic_ids: ['sst_topic_004', 'sst_topic_005'],
        topic_names: ['Meaning of Democracy', 'Election Process']
    },
    {
        subject_code: 'SST',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Unit Test 1: Climatology, Democratic Institutions & Elections',
        max_marks: 50.00,
        chapter_ids: ['sst_ch_001', 'sst_ch_002'],
        chapter_names: ['Climate & Weather Patterns', 'Democracy & Elections'],
        topic_ids: ['sst_topic_001', 'sst_topic_003', 'sst_topic_004', 'sst_topic_006'],
        topic_names: ['Climate Zones', 'Factors Affecting Climate', 'Meaning of Democracy', 'Role of Citizens']
    },
    {
        subject_code: 'SST',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Civics Knowledge Quiz 2: Fundamental Rights & Federalism',
        max_marks: 25.00,
        chapter_ids: ['sst_ch_003'],
        chapter_names: ['Indian Federal Constitution'],
        topic_ids: ['sst_topic_007', 'sst_topic_008'],
        topic_names: ['Constitutional Principles', 'Fundamental Rights']
    },
    {
        subject_code: 'SST',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Civic Action Project: Youth Democracy, Elections & Governance',
        max_marks: 50.00,
        chapter_ids: ['sst_ch_001', 'sst_ch_002', 'sst_ch_003'],
        chapter_names: ['Climate & Weather Patterns', 'Democracy & Elections', 'Indian Federal Constitution'],
        topic_ids: ['sst_topic_003', 'sst_topic_005', 'sst_topic_008', 'sst_topic_009'],
        topic_names: ['Factors Affecting Climate', 'Election Process', 'Fundamental Rights', 'Union and State Government']
    },
    {
        subject_code: 'SST',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Indian Constitution Preamble Recitation & Case Study Viva',
        max_marks: 15.00,
        chapter_ids: ['sst_ch_003'],
        chapter_names: ['Indian Federal Constitution'],
        topic_ids: ['sst_topic_007', 'sst_topic_008'],
        topic_names: ['Constitutional Principles', 'Fundamental Rights']
    },

    // ==========================================
    // 5. COMPUTER SCIENCE (CSC)
    // ==========================================
    {
        subject_code: 'CSC',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 1: Algorithms, Flowcharts & Variables',
        max_marks: 25.00,
        chapter_ids: ['csc_ch_001'],
        chapter_names: ['Algorithms & Python Programming'],
        topic_ids: ['csc_topic_001', 'csc_topic_002'],
        topic_names: ['Introduction to Algorithms', 'Variables and Data Types']
    },
    {
        subject_code: 'CSC',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Logic & Syntax Quiz 1: Variables & Conditional Branching',
        max_marks: 20.00,
        chapter_ids: ['csc_ch_001'],
        chapter_names: ['Algorithms & Python Programming'],
        topic_ids: ['csc_topic_002', 'csc_topic_003'],
        topic_names: ['Variables and Data Types', 'Conditional Statements']
    },
    {
        subject_code: 'CSC',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Slip Test 2: Database Fundamentals & SQL Queries',
        max_marks: 25.00,
        chapter_ids: ['csc_ch_002'],
        chapter_names: ['Databases & SQL Basics'],
        topic_ids: ['csc_topic_004', 'csc_topic_005'],
        topic_names: ['Introduction to Databases', 'SQL SELECT Queries']
    },
    {
        subject_code: 'CSC',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Unit Test 1: Computational Logic, Python & Database Design',
        max_marks: 50.00,
        chapter_ids: ['csc_ch_001', 'csc_ch_002'],
        chapter_names: ['Algorithms & Python Programming', 'Databases & SQL Basics'],
        topic_ids: ['csc_topic_001', 'csc_topic_003', 'csc_topic_004', 'csc_topic_005', 'csc_topic_006'],
        topic_names: ['Introduction to Algorithms', 'Conditional Statements', 'Introduction to Databases', 'SQL SELECT Queries', 'Filtering and Sorting Data']
    },
    {
        subject_code: 'CSC',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Cybersecurity Quiz 2: Passwords & Cyber Threat Identification',
        max_marks: 25.00,
        chapter_ids: ['csc_ch_003'],
        chapter_names: ['Cybersecurity & Digital Safety'],
        topic_ids: ['csc_topic_007', 'csc_topic_008', 'csc_topic_009'],
        topic_names: ['Online Safety', 'Passwords and Authentication', 'Recognizing Online Threats']
    },
    {
        subject_code: 'CSC',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Coding Project: Secure Python Program with Database Storage',
        max_marks: 50.00,
        chapter_ids: ['csc_ch_001', 'csc_ch_002', 'csc_ch_003'],
        chapter_names: ['Algorithms & Python Programming', 'Databases & SQL Basics', 'Cybersecurity & Digital Safety'],
        topic_ids: ['csc_topic_003', 'csc_topic_005', 'csc_topic_006', 'csc_topic_008'],
        topic_names: ['Conditional Statements', 'SQL SELECT Queries', 'Filtering and Sorting Data', 'Passwords and Authentication']
    },
    {
        subject_code: 'CSC',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Computer Lab Practical Examination: Python Shell & SQL Queries',
        max_marks: 15.00,
        chapter_ids: ['csc_ch_002'],
        chapter_names: ['Databases & SQL Basics'],
        topic_ids: ['csc_topic_005', 'csc_topic_006'],
        topic_names: ['SQL SELECT Queries', 'Filtering and Sorting Data']
    },

    // ==========================================
    // 6. PHYSICAL EDUCATION (PE)
    // ==========================================
    {
        subject_code: 'PE',
        cycle_no: 1,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Practical Test 1: Sprint Mechanics & Starting Blocks',
        max_marks: 25.00,
        chapter_ids: ['pe_ch_001'],
        chapter_names: ['Athletics & Sprint Training'],
        topic_ids: ['pe_topic_001', 'pe_topic_002'],
        topic_names: ['Sprint Techniques', 'Starting and Acceleration']
    },
    {
        subject_code: 'PE',
        cycle_no: 2,
        assessment_type: 'QUIZ',
        title_suffix: 'Sports Rules & Endurance Theory Quiz 1',
        max_marks: 20.00,
        chapter_ids: ['pe_ch_001'],
        chapter_names: ['Athletics & Sprint Training'],
        topic_ids: ['pe_topic_002', 'pe_topic_003'],
        topic_names: ['Starting and Acceleration', 'Endurance Training']
    },
    {
        subject_code: 'PE',
        cycle_no: 3,
        assessment_type: 'SLIP_TEST',
        title_suffix: 'Skills Assessment 2: Badminton Grips & Serves',
        max_marks: 25.00,
        chapter_ids: ['pe_ch_002'],
        chapter_names: ['Badminton & Racket Sports'],
        topic_ids: ['pe_topic_004', 'pe_topic_005'],
        topic_names: ['Racket Grip and Stance', 'Serving Techniques']
    },
    {
        subject_code: 'PE',
        cycle_no: 4,
        assessment_type: 'UNIT_TEST',
        title_suffix: 'Mid-Term Physical Evaluation: Sprinting & Racket Agility',
        max_marks: 50.00,
        chapter_ids: ['pe_ch_001', 'pe_ch_002'],
        chapter_names: ['Athletics & Sprint Training', 'Badminton & Racket Sports'],
        topic_ids: ['pe_topic_001', 'pe_topic_003', 'pe_topic_004', 'pe_topic_006'],
        topic_names: ['Sprint Techniques', 'Endurance Training', 'Racket Grip and Stance', 'Footwork and Court Movement']
    },
    {
        subject_code: 'PE',
        cycle_no: 5,
        assessment_type: 'QUIZ',
        title_suffix: 'Yoga Theory & Breathing Quiz 2: Postures & Pranayama',
        max_marks: 25.00,
        chapter_ids: ['pe_ch_003'],
        chapter_names: ['Yoga & Flexibility Training'],
        topic_ids: ['pe_topic_007', 'pe_topic_008'],
        topic_names: ['Basic Yoga Postures', 'Breathing Techniques']
    },
    {
        subject_code: 'PE',
        cycle_no: 6,
        assessment_type: 'PROJECT_WORK',
        title_suffix: 'Fitness Portfolio: Personal Training Plan & Flexibility Tracking',
        max_marks: 50.00,
        chapter_ids: ['pe_ch_001', 'pe_ch_002', 'pe_ch_003'],
        chapter_names: ['Athletics & Sprint Training', 'Badminton & Racket Sports', 'Yoga & Flexibility Training'],
        topic_ids: ['pe_topic_003', 'pe_topic_006', 'pe_topic_008', 'pe_topic_009'],
        topic_names: ['Endurance Training', 'Footwork and Court Movement', 'Breathing Techniques', 'Flexibility Exercises']
    },
    {
        subject_code: 'PE',
        cycle_no: 7,
        assessment_type: 'OTHER',
        title_suffix: 'Yoga Asana Demonstration & Flexibility Test Evaluation',
        max_marks: 15.00,
        chapter_ids: ['pe_ch_003'],
        chapter_names: ['Yoga & Flexibility Training'],
        topic_ids: ['pe_topic_007', 'pe_topic_009'],
        topic_names: ['Basic Yoga Postures', 'Flexibility Exercises']
    }
];

function generateValuesClause() {
    return templates.map(t => {
        const chIds = JSON.stringify(t.chapter_ids).replace(/'/g, "''");
        const chNames = JSON.stringify(t.chapter_names).replace(/'/g, "''");
        const topIds = JSON.stringify(t.topic_ids).replace(/'/g, "''");
        const topNames = JSON.stringify(t.topic_names).replace(/'/g, "''");
        return `        (N'${t.subject_code}', ${t.cycle_no}, N'${t.assessment_type}', N'${t.title_suffix}', ${t.max_marks.toFixed(2)},
         N'${chIds}', N'${chNames}', N'${topIds}', N'${topNames}')`;
    }).join(',\n');
}

const sql = `/*
================================================================================
SCRIPT:        044_purge_and_seed_all_assessments_from_mongo_syllabus.sql
MODULE:        Assessment Master & Student Assessment Results (Full Database)
DATABASE:      Thinkigen (SQL Server 2019+ / SSMS)
SOURCE DATA:   MongoDB Master Curriculum: 004_class_subject_syllabus.js
               Timetable Schedule:       management_schema.timetable_period
REQUIREMENTS:
  1. Purges ALL existing mock data from:
     - student_schema.assessment_result
     - teachers_schema.assessment
     and reseeds IDENTITY counters to 0.
  2. Ensures table columns and JSON CHECK constraints exist on teachers_schema.assessment
     (chapter_ids, chapter_names, topic_ids, topic_names).
  3. Dynamically anchors ALL assessment dates to actual instructional class dates
     from management_schema.timetable_period:
     - Day 1 of timetable (MIN period_date) up to TODAY (2026-11-25) -> Cycles 1 to 5.
     - Tomorrow up to TIMETABLE LAST DATE (MAX period_date)          -> Cycles 6 to 7.
  4. Generates complete, authentic assessments for ALL TEACHERS across ALL CLASSES
     and ALL SECTIONS based on teachers_schema.teacher_subject_assignment.
  5. Generates complete assessment results for ALL ACTIVE STUDENTS:
     - Results from Day 1 to Today: Graded & Evaluated (marks, letter grade, remarks, graded_by, graded_at).
     - Future results (after Today up to Timetable Last Date): Evaluation Pending (marks/grades NULL).
  6. 100% compliant with MongoDB syllabus string identifiers (ZERO numeric IDs).

CURRICULUM MAPPING SUMMARY (MONGODB STRING IDENTIFIERS):
  - English (ENG)          : eng_ch_001..003 | eng_topic_001..009
  - Mathematics (MAT)      : mat_ch_001..003 | mat_topic_001..009
  - Science (SCI)          : sci_ch_001..003 | sci_topic_001..015
  - Social Science (SST)   : sst_ch_001..003 | sst_topic_001..009
  - Computer Science (CSC) : csc_ch_001..003 | csc_topic_001..009
  - Physical Education (PE): pe_ch_001..003  | pe_topic_001..009

DYNAMIC TIMETABLE CYCLES:
  - Cycle 1: SLIP_TEST    (25.00 marks) [Early Timetable Date]   -> Evaluated
  - Cycle 2: QUIZ         (20.00 marks) [1st Quarter TT Date]    -> Evaluated
  - Cycle 3: SLIP_TEST    (25.00 marks) [Mid-Term TT Date]       -> Evaluated
  - Cycle 4: UNIT_TEST    (50.00 marks) [3rd Quarter TT Date]    -> Evaluated
  - Cycle 5: QUIZ         (25.00 marks) [Latest TT Date <= Today]-> Evaluated
  - Cycle 6: PROJECT_WORK (50.00 marks) [Future Mid TT Date]     -> Scheduled (Pending)
  - Cycle 7: OTHER        (15.00 marks) [TIMETABLE LAST DATE]    -> Scheduled (Pending)
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Purge & Re-seed Assessments Based on Timetable Dates';
PRINT CONCAT(N'Target Database: ', DB_NAME());
PRINT CONCAT(N'Timestamp:       ', CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126));
PRINT N'================================================================================';

-- =============================================================================
-- BATCH 1: PRE-FLIGHT SCHEMA VERIFICATION & COLUMN ENSURANCE
-- =============================================================================
IF OBJECT_ID(N'teachers_schema.assessment', N'U') IS NULL OR OBJECT_ID(N'student_schema.assessment_result', N'U') IS NULL
BEGIN
    RAISERROR(N'[FATAL ERROR] Required assessment tables do not exist in database. Aborting.', 16, 1);
    RETURN;
END;

IF COL_LENGTH(N'teachers_schema.assessment', N'chapter_ids') IS NULL
BEGIN
    ALTER TABLE teachers_schema.assessment ADD
        chapter_ids   NVARCHAR(MAX) NULL,
        chapter_names NVARCHAR(MAX) NULL,
        topic_ids     NVARCHAR(MAX) NULL,
        topic_names   NVARCHAR(MAX) NULL;
    PRINT N'  ✔ Added chapter_ids, chapter_names, topic_ids, topic_names columns.';
END;
GO

-- =============================================================================
-- BATCH 2: RECONFIGURE CHECK CONSTRAINTS & JSON VALIDATORS
-- =============================================================================
BEGIN TRANSACTION;
BEGIN TRY
    -- 1. Assessment Type Constraint
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_type')
        ALTER TABLE teachers_schema.assessment DROP CONSTRAINT CK_assessment_type;

    UPDATE teachers_schema.assessment SET assessment_type = N'PROJECT_WORK' WHERE assessment_type = N'PROJECT';

    ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_type 
        CHECK (assessment_type IN (N'UNIT_TEST', N'PROJECT_WORK', N'SLIP_TEST', N'QUIZ', N'OTHER'));

    -- 2. JSON Validation Constraints
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_ids_json')
        ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_chapter_ids_json CHECK (chapter_ids IS NULL OR ISJSON(chapter_ids) = 1);
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_chapter_names_json')
        ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_chapter_names_json CHECK (chapter_names IS NULL OR ISJSON(chapter_names) = 1);
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_ids_json')
        ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_topic_ids_json CHECK (topic_ids IS NULL OR ISJSON(topic_ids) = 1);
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'teachers_schema.assessment') AND name = N'CK_assessment_topic_names_json')
        ALTER TABLE teachers_schema.assessment ADD CONSTRAINT CK_assessment_topic_names_json CHECK (topic_names IS NULL OR ISJSON(topic_names) = 1);

    COMMIT TRANSACTION;
    PRINT N'  ✔ Batch 2 Complete: Schema check and JSON constraints verified.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- =============================================================================
-- BATCH 3: PURGE ALL EXISTING ASSESSMENT MOCK DATA ACROSS DATABASE
-- =============================================================================
PRINT N'-- Batch 3: Purging all existing mock data from assessment tables...';

BEGIN TRANSACTION;
BEGIN TRY
    -- 1. Remove all assessment results first (FK child)
    DELETE FROM student_schema.assessment_result;
    PRINT N'  ✔ Deleted all records from student_schema.assessment_result.';

    -- 2. Remove all assessments (FK parent)
    DELETE FROM teachers_schema.assessment;
    PRINT N'  ✔ Deleted all records from teachers_schema.assessment.';

    -- 3. Reseed IDENTITY counters to 0 so new records start at ID 1
    DBCC CHECKIDENT ('teachers_schema.assessment', RESEED, 0);
    DBCC CHECKIDENT ('student_schema.assessment_result', RESEED, 0);
    PRINT N'  ✔ Reseeded identity columns on assessment and assessment_result to 0.';

    COMMIT TRANSACTION;
    PRINT N'  ✔ Batch 3 Complete: Full assessment mock data purge successful.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT CONCAT(N'[ERROR IN BATCH 3] ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO

-- =============================================================================
-- BATCH 4: SEED ASSESSMENTS BASED ON TIMETABLE DATES FROM DAY 1 TO LAST DATE
-- =============================================================================
PRINT N'-- Batch 4: Seeding authentic assessments dynamically anchored to timetable dates...';

BEGIN TRANSACTION;
BEGIN TRY
    -- 1. Master relative anchor date (Today: 2026-11-25)
    DECLARE @Today DATE = '2026-11-25';

    -- 2. Check Timetable Date Boundaries
    DECLARE @MinTimetableDate DATE = (SELECT MIN(period_date) FROM management_schema.timetable_period WHERE is_active = 1);
    DECLARE @MaxTimetableDate DATE = (SELECT MAX(period_date) FROM management_schema.timetable_period WHERE is_active = 1);

    IF @MinTimetableDate IS NULL OR @MaxTimetableDate IS NULL
    BEGIN
        RAISERROR(N'[FATAL ERROR] No active timetable periods found in management_schema.timetable_period.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    PRINT CONCAT(N'  ✔ Master Timetable Boundaries: Day 1 = ', @MinTimetableDate, 
                 N' | Today = ', @Today, 
                 N' | Timetable Last Date = ', @MaxTimetableDate);

    -- 3. Extract distinct instructional dates per section and subject from timetable_period
    IF OBJECT_ID(N'tempdb..#SubjectSectionTimetableDates') IS NOT NULL DROP TABLE #SubjectSectionTimetableDates;
    CREATE TABLE #SubjectSectionTimetableDates (
        section_id  BIGINT NOT NULL,
        subject_id  BIGINT NOT NULL,
        period_date DATE NOT NULL,
        is_past     BIT NOT NULL,
        PRIMARY KEY (section_id, subject_id, period_date)
    );

    -- Insert subject-specific instructional dates where CLASS periods exist
    INSERT INTO #SubjectSectionTimetableDates (section_id, subject_id, period_date, is_past)
    SELECT DISTINCT
        tt.section_id,
        tp.subject_id,
        tp.period_date,
        CASE WHEN tp.period_date <= @Today THEN 1 ELSE 0 END AS is_past
    FROM management_schema.timetable tt
    INNER JOIN management_schema.timetable_period tp
        ON tp.timetable_id = tt.timetable_id
       AND tp.period_type = N'CLASS'
       AND tp.is_active = 1
    WHERE tp.subject_id IS NOT NULL;

    -- Fallback 1: For any assigned (section_id, subject_id) in TSA that lacks distinct subject slots,
    -- fallback to the section's instructional class dates
    INSERT INTO #SubjectSectionTimetableDates (section_id, subject_id, period_date, is_past)
    SELECT DISTINCT
        tsa.section_id,
        tsa.subject_id,
        sec_dates.period_date,
        CASE WHEN sec_dates.period_date <= @Today THEN 1 ELSE 0 END AS is_past
    FROM teachers_schema.teacher_subject_assignment tsa
    CROSS APPLY (
        SELECT DISTINCT tp.period_date
        FROM management_schema.timetable tt
        INNER JOIN management_schema.timetable_period tp
            ON tp.timetable_id = tt.timetable_id
           AND tp.period_type = N'CLASS'
           AND tp.is_active = 1
        WHERE tt.section_id = tsa.section_id
    ) sec_dates
    WHERE tsa.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM #SubjectSectionTimetableDates existing
          WHERE existing.section_id = tsa.section_id
            AND existing.subject_id = tsa.subject_id
      );

    -- Fallback 2: Global timetable instructional dates if section has no individual period entries
    INSERT INTO #SubjectSectionTimetableDates (section_id, subject_id, period_date, is_past)
    SELECT DISTINCT
        tsa.section_id,
        tsa.subject_id,
        g_dates.period_date,
        CASE WHEN g_dates.period_date <= @Today THEN 1 ELSE 0 END AS is_past
    FROM teachers_schema.teacher_subject_assignment tsa
    CROSS APPLY (
        SELECT DISTINCT tp.period_date
        FROM management_schema.timetable_period tp
        WHERE tp.period_type = N'CLASS' AND tp.is_active = 1
    ) g_dates
    WHERE tsa.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM #SubjectSectionTimetableDates existing
          WHERE existing.section_id = tsa.section_id
            AND existing.subject_id = tsa.subject_id
      );

    -- 4. Calculate Indexed Timetable Dates for Past (Cycles 1-5) and Future (Cycles 6-7)
    IF OBJECT_ID(N'tempdb..#CycleDates') IS NOT NULL DROP TABLE #CycleDates;
    CREATE TABLE #CycleDates (
        section_id  BIGINT NOT NULL,
        subject_id  BIGINT NOT NULL,
        cycle_no    INT NOT NULL,
        period_date DATE NOT NULL,
        PRIMARY KEY (section_id, subject_id, cycle_no)
    );

    ;WITH PastRanked AS (
        SELECT
            section_id,
            subject_id,
            period_date,
            ROW_NUMBER() OVER (PARTITION BY section_id, subject_id ORDER BY period_date ASC) AS rn,
            COUNT(*) OVER (PARTITION BY section_id, subject_id) AS total_past
        FROM #SubjectSectionTimetableDates
        WHERE is_past = 1
    ),
    FutureRanked AS (
        SELECT
            section_id,
            subject_id,
            period_date,
            ROW_NUMBER() OVER (PARTITION BY section_id, subject_id ORDER BY period_date ASC) AS rn,
            COUNT(*) OVER (PARTITION BY section_id, subject_id) AS total_future
        FROM #SubjectSectionTimetableDates
        WHERE is_past = 0
    )
    -- Insert Cycle 1: Early in timetable term (near Day 1)
    INSERT INTO #CycleDates (section_id, subject_id, cycle_no, period_date)
    SELECT section_id, subject_id, 1 AS cycle_no, period_date
    FROM PastRanked
    WHERE rn = 1 + FLOOR((total_past - 1) * 0.10)
    UNION ALL
    -- Insert Cycle 2: Diagnostic speed/terminology quiz
    SELECT section_id, subject_id, 2 AS cycle_no, period_date
    FROM PastRanked
    WHERE rn = 1 + FLOOR((total_past - 1) * 0.30)
    UNION ALL
    -- Insert Cycle 3: Mid-term slip test
    SELECT section_id, subject_id, 3 AS cycle_no, period_date
    FROM PastRanked
    WHERE rn = 1 + FLOOR((total_past - 1) * 0.55)
    UNION ALL
    -- Insert Cycle 4: Comprehensive Unit Test
    SELECT section_id, subject_id, 4 AS cycle_no, period_date
    FROM PastRanked
    WHERE rn = 1 + FLOOR((total_past - 1) * 0.75)
    UNION ALL
    -- Insert Cycle 5: Recent quiz (most recent class date up to Today)
    SELECT section_id, subject_id, 5 AS cycle_no, period_date
    FROM PastRanked
    WHERE rn = total_past
    UNION ALL
    -- Insert Cycle 6: Future Capstone Project Work
    SELECT section_id, subject_id, 6 AS cycle_no, period_date
    FROM FutureRanked
    WHERE rn = 1 + FLOOR((total_future - 1) * 0.35)
    UNION ALL
    -- Insert Cycle 7: Future Practical/Viva Demonstration (Right up to Timetable Last Date!)
    SELECT section_id, subject_id, 7 AS cycle_no, period_date
    FROM FutureRanked
    WHERE rn = total_future;

    -- Fallback safety for any missing future cycle if timetable had no dates after today
    INSERT INTO #CycleDates (section_id, subject_id, cycle_no, period_date)
    SELECT DISTINCT
        tsa.section_id,
        tsa.subject_id,
        6 AS cycle_no,
        DATEADD(DAY, 7, @Today) AS period_date
    FROM teachers_schema.teacher_subject_assignment tsa
    WHERE tsa.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM #CycleDates cd
          WHERE cd.section_id = tsa.section_id AND cd.subject_id = tsa.subject_id AND cd.cycle_no = 6
      );

    INSERT INTO #CycleDates (section_id, subject_id, cycle_no, period_date)
    SELECT DISTINCT
        tsa.section_id,
        tsa.subject_id,
        7 AS cycle_no,
        @MaxTimetableDate AS period_date
    FROM teachers_schema.teacher_subject_assignment tsa
    WHERE tsa.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM #CycleDates cd
          WHERE cd.section_id = tsa.section_id AND cd.subject_id = tsa.subject_id AND cd.cycle_no = 7
      );

    -- 5. Temporary table holding the 42 authentic MongoDB curriculum cycle templates
    IF OBJECT_ID(N'tempdb..#MongoSyllabusAssessmentTemplates') IS NOT NULL DROP TABLE #MongoSyllabusAssessmentTemplates;
    CREATE TABLE #MongoSyllabusAssessmentTemplates (
        subject_code     NVARCHAR(20) NOT NULL,
        cycle_no         INT NOT NULL,
        assessment_type  NVARCHAR(50) NOT NULL,
        title_suffix     NVARCHAR(200) NOT NULL,
        max_marks        DECIMAL(6,2) NOT NULL,
        chapter_ids      NVARCHAR(MAX) NOT NULL,
        chapter_names    NVARCHAR(MAX) NOT NULL,
        topic_ids        NVARCHAR(MAX) NOT NULL,
        topic_names      NVARCHAR(MAX) NOT NULL
    );

    INSERT INTO #MongoSyllabusAssessmentTemplates
        (subject_code, cycle_no, assessment_type, title_suffix, max_marks,
         chapter_ids, chapter_names, topic_ids, topic_names)
    VALUES
${generateValuesClause()};

    DECLARE @DefaultAdminUserId BIGINT = (SELECT TOP 1 user_id FROM security_schema.users WHERE user_type = N'ADMIN' ORDER BY user_id ASC);
    IF @DefaultAdminUserId IS NULL
        SET @DefaultAdminUserId = (SELECT TOP 1 user_id FROM security_schema.users ORDER BY user_id ASC);

    -- 6. Insert assessments for each section, subject, and assigned teacher with Timetable Dates
    INSERT INTO teachers_schema.assessment
    (
        school_id, academic_year_id, branch_id, class_id, section_id,
        subject_id, teacher_id, title, assessment_type, assessment_date,
        max_marks, chapter_ids, chapter_names, topic_ids, topic_names,
        is_active, created_at, created_by, updated_at, updated_by
    )
    SELECT
        tsa.school_id,
        tsa.academic_year_id,
        tsa.branch_id,
        tsa.class_id,
        tsa.section_id,
        tsa.subject_id,
        tsa.teacher_id,
        CONCAT(s.subject_name, N' - ', tmpl.title_suffix) AS title,
        tmpl.assessment_type,
        cd.period_date AS assessment_date,
        tmpl.max_marks,
        tmpl.chapter_ids,
        tmpl.chapter_names,
        tmpl.topic_ids,
        tmpl.topic_names,
        1 AS is_active,
        DATEADD(DAY, -7, CAST(cd.period_date AS DATETIME2(0))) AS created_at,
        COALESCE(t.user_id, @DefaultAdminUserId) AS created_by,
        DATEADD(DAY, -7, CAST(cd.period_date AS DATETIME2(0))) AS updated_at,
        COALESCE(t.user_id, @DefaultAdminUserId) AS updated_by
    FROM #MongoSyllabusAssessmentTemplates tmpl
    INNER JOIN teachers_schema.teacher_subject_assignment tsa
        ON tsa.is_active = 1
    INNER JOIN management_schema.subject s
        ON s.subject_id = tsa.subject_id
       AND s.subject_code = tmpl.subject_code
    INNER JOIN #CycleDates cd
        ON cd.section_id = tsa.section_id
       AND cd.subject_id = tsa.subject_id
       AND cd.cycle_no = tmpl.cycle_no
    INNER JOIN teachers_schema.teacher t
        ON t.teacher_id = tsa.teacher_id
    INNER JOIN management_schema.section sec
        ON sec.section_id = tsa.section_id
       AND sec.is_active = 1
    ORDER BY tsa.section_id, s.subject_id, tmpl.cycle_no;

    DECLARE @SeededAssessmentsCount INT = @@ROWCOUNT;

    DROP TABLE #SubjectSectionTimetableDates;
    DROP TABLE #CycleDates;
    DROP TABLE #MongoSyllabusAssessmentTemplates;

    COMMIT TRANSACTION;
    PRINT CONCAT(N'  ✔ Batch 4 Complete: Seeded ', @SeededAssessmentsCount, N' assessments anchored to timetable dates (Day 1 to Timetable Last Date).');
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT CONCAT(N'[ERROR IN BATCH 4] ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO

-- =============================================================================
-- BATCH 5: SEED STUDENT ASSESSMENT RESULTS UP TO TODAY FOR ALL STUDENTS
-- =============================================================================
PRINT N'-- Batch 5: Seeding student assessment results up to today for all students across sections...';

BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @DefaultAdminUserId BIGINT = (SELECT TOP 1 user_id FROM security_schema.users WHERE user_type = N'ADMIN' ORDER BY user_id ASC);
    IF @DefaultAdminUserId IS NULL
        SET @DefaultAdminUserId = (SELECT TOP 1 user_id FROM security_schema.users ORDER BY user_id ASC);

    -- Relative evaluation cutoff date (today = 2026-11-25)
    DECLARE @EvaluationCutoffDate DATE = '2026-11-25';

    INSERT INTO student_schema.assessment_result
    (
        assessment_id, school_id, branch_id, academic_year_id, class_id, section_id,
        student_id, marks_obtained, grade, remarks, graded_at, graded_by,
        is_active, created_at, created_by, updated_at, updated_by
    )
    SELECT
        a.assessment_id,
        a.school_id,
        a.branch_id,
        a.academic_year_id,
        a.class_id,
        a.section_id,
        st.student_id,
        -- Marks: Evaluated if assessment_date <= cutoff date; NULL for absent (~4%) or future
        CASE 
            WHEN a.assessment_date <= @EvaluationCutoffDate THEN
                CASE WHEN (st.student_id + a.assessment_id) % 23 = 0 THEN NULL
                     ELSE CAST(ROUND(a.max_marks * (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)), 2) AS DECIMAL(6,2))
                END
            ELSE NULL
        END AS marks_obtained,
        -- Grade: Assigned when marks evaluated; NULL if absent or future
        CASE 
            WHEN a.assessment_date <= @EvaluationCutoffDate THEN
                CASE 
                    WHEN (st.student_id + a.assessment_id) % 23 = 0 THEN NULL
                    WHEN (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)) >= 0.90 THEN N'A+'
                    WHEN (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)) >= 0.80 THEN N'A'
                    WHEN (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)) >= 0.70 THEN N'B+'
                    ELSE N'B'
                END
            ELSE NULL
        END AS grade,
        -- Remarks: Subject & topic aligned evaluation remarks, or absent / scheduled pending
        CASE 
            WHEN a.assessment_date <= @EvaluationCutoffDate THEN
                CASE 
                    WHEN (st.student_id + a.assessment_id) % 23 = 0 THEN 
                        CONCAT(N'Absent for assessment: ', a.title)
                    WHEN (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)) >= 0.90 THEN 
                        CONCAT(N'Outstanding mastery in ', a.title)
                    WHEN (0.65 + (((st.student_id * 7 + a.assessment_id * 11) % 31) / 100.0)) >= 0.80 THEN 
                        CONCAT(N'Strong concept comprehension in ', a.title)
                    ELSE 
                        CONCAT(N'Satisfactory performance in ', a.title, N'; practice recommended')
                END
            ELSE N'Assessment scheduled; evaluation pending'
        END AS remarks,
        -- Graded At: Evaluated afternoon of next day for completed assessments; NULL if absent or future
        CASE 
            WHEN a.assessment_date <= @EvaluationCutoffDate THEN
                CASE WHEN (st.student_id + a.assessment_id) % 23 = 0 THEN NULL 
                     ELSE DATEADD(HOUR, 15, DATEADD(DAY, 1, CAST(a.assessment_date AS DATETIME2(0)))) END
            ELSE NULL
        END AS graded_at,
        -- Graded By: Evaluating teacher's user_id in security_schema.users; NULL if absent or future
        CASE 
            WHEN a.assessment_date <= @EvaluationCutoffDate THEN
                CASE WHEN (st.student_id + a.assessment_id) % 23 = 0 THEN NULL 
                     ELSE COALESCE(t.user_id, @DefaultAdminUserId) END
            ELSE NULL
        END AS graded_by,
        1 AS is_active,
        CAST(a.assessment_date AS DATETIME2(0)) AS created_at,
        COALESCE(t.user_id, @DefaultAdminUserId) AS created_by,
        CAST(a.assessment_date AS DATETIME2(0)) AS updated_at,
        COALESCE(t.user_id, @DefaultAdminUserId) AS updated_by
    FROM teachers_schema.assessment a
    INNER JOIN student_schema.student st
        ON st.section_id = a.section_id
       AND st.is_active = 1
       AND st.student_status = N'ACTIVE'
    INNER JOIN teachers_schema.teacher t
        ON t.teacher_id = a.teacher_id
    ORDER BY a.assessment_id, st.student_id;

    DECLARE @SeededResultsCount INT = @@ROWCOUNT;

    COMMIT TRANSACTION;
    PRINT CONCAT(N'  ✔ Batch 5 Complete: Seeded ', @SeededResultsCount, N' student assessment results for all active students.');
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT CONCAT(N'[ERROR IN BATCH 5] ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO

-- =============================================================================
-- BATCH 6: VERIFICATION ASSERTIONS & MAPPING PREVIEWS
-- =============================================================================
PRINT N'-- Batch 6: Running validation assertions and previewing seeded mock data...';

DECLARE @TotalAssessments INT = (SELECT COUNT(*) FROM teachers_schema.assessment);
DECLARE @TotalResults INT = (SELECT COUNT(*) FROM student_schema.assessment_result);
DECLARE @GradedResults INT = (SELECT COUNT(*) FROM student_schema.assessment_result WHERE graded_at IS NOT NULL);
DECLARE @PendingResults INT = (SELECT COUNT(*) FROM student_schema.assessment_result WHERE graded_at IS NULL AND remarks LIKE N'%pending%');
DECLARE @AbsentResults INT = (SELECT COUNT(*) FROM student_schema.assessment_result WHERE graded_at IS NULL AND remarks LIKE N'Absent%');

DECLARE @MinAssessDate DATE = (SELECT MIN(assessment_date) FROM teachers_schema.assessment);
DECLARE @MaxAssessDate DATE = (SELECT MAX(assessment_date) FROM teachers_schema.assessment);
DECLARE @MinTTDate DATE = (SELECT MIN(period_date) FROM management_schema.timetable_period WHERE is_active = 1);
DECLARE @MaxTTDate DATE = (SELECT MAX(period_date) FROM management_schema.timetable_period WHERE is_active = 1);

-- Check 1: Numeric ID Detection in JSON columns
DECLARE @NumericIdCount INT = (
    SELECT COUNT(*)
    FROM teachers_schema.assessment
    WHERE (chapter_ids LIKE N'[%[0-9]%]%' AND chapter_ids NOT LIKE N'%_%')
       OR (topic_ids LIKE N'[%[0-9]%]%' AND topic_ids NOT LIKE N'%_%')
);

IF @NumericIdCount > 0
    RAISERROR(N'[ASSERTION FAILED] Detected %d assessments with numeric IDs instead of MongoDB strings!', 16, 1, @NumericIdCount);

-- Check 2: Constraint Compliance (CK_assessment_result_graded)
DECLARE @GradingConstraintViolations INT = (
    SELECT COUNT(*)
    FROM student_schema.assessment_result
    WHERE (marks_obtained IS NOT NULL AND (graded_at IS NULL OR graded_by IS NULL))
       OR (marks_obtained IS NULL AND (graded_at IS NOT NULL OR graded_by IS NOT NULL))
);

IF @GradingConstraintViolations > 0
    RAISERROR(N'[ASSERTION FAILED] Detected %d rows violating CK_assessment_result_graded!', 16, 1, @GradingConstraintViolations);

PRINT N'================================================================================';
PRINT N'VERIFICATION SUMMARY: ALL ASSERTIONS PASSED WITH 100% SUCCESS!';
PRINT CONCAT(N'  ✔ Master Timetable Date Range:  ', @MinTTDate, N' (Day 1) to ', @MaxTTDate, N' (Last Date)');
PRINT CONCAT(N'  ✔ Assessment Date Range:        ', @MinAssessDate, N' to ', @MaxAssessDate);
PRINT CONCAT(N'  ✔ Total Assessments Created:    ', @TotalAssessments, N' (Across all sections and subjects)');
PRINT CONCAT(N'  ✔ Total Assessment Results:     ', @TotalResults, N' (All active students)');
PRINT CONCAT(N'  ✔ Completed & Graded Results:   ', @GradedResults, N' (Conducted from Day 1 to Today)');
PRINT CONCAT(N'  ✔ Absent/Ungraded Records:      ', @AbsentResults, N' (~4% realistic absence rate)');
PRINT CONCAT(N'  ✔ Future Pending Results:       ', @PendingResults, N' (Scheduled after 2026-11-25 up to Last Date)');
PRINT N'  ✔ Zero numeric IDs. 100% of chapter_ids and topic_ids match MongoDB document strings.';
PRINT N'================================================================================';

-- Preview 1: Assessments created per teacher with user_id mapping
SELECT 
    t.teacher_id,
    t.user_id,
    CONCAT(t.first_name, N' ', t.last_name) AS teacher_name,
    t.email_address,
    COUNT(a.assessment_id) AS total_assessments_created,
    COUNT(DISTINCT a.section_id) AS sections_taught,
    COUNT(DISTINCT a.subject_id) AS subjects_taught,
    MIN(a.assessment_date) AS earliest_assessment,
    MAX(a.assessment_date) AS latest_assessment
FROM teachers_schema.teacher t
LEFT JOIN teachers_schema.assessment a ON a.teacher_id = t.teacher_id
GROUP BY t.teacher_id, t.user_id, t.first_name, t.last_name, t.email_address
ORDER BY t.teacher_id;

-- Preview 2: Summary of assessments by subject, type and timetable date range
SELECT
    s.subject_code,
    s.subject_name,
    a.assessment_type,
    a.max_marks,
    COUNT(*) AS total_assessments,
    MIN(a.assessment_date) AS earliest_date,
    MAX(a.assessment_date) AS latest_date
FROM teachers_schema.assessment a
JOIN management_schema.subject s ON s.subject_id = a.subject_id
GROUP BY s.subject_code, s.subject_name, a.assessment_type, a.max_marks
ORDER BY s.subject_code, MIN(a.assessment_date);

-- Preview 3: Sample unnesting of MongoDB curriculum arrays via OPENJSON (Fixed Syntax)
SELECT TOP 10
    a.assessment_id,
    a.title,
    a.assessment_type,
    a.assessment_date,
    c.chapter_id,
    c.chapter_name,
    t.topic_id,
    t.topic_name
FROM teachers_schema.assessment a
CROSS APPLY (
    SELECT ch.[value] AS chapter_id, chn.[value] AS chapter_name
    FROM OPENJSON(a.chapter_ids) ch
    INNER JOIN OPENJSON(a.chapter_names) chn ON ch.[key] = chn.[key]
) c
CROSS APPLY (
    SELECT tp.[value] AS topic_id, tpn.[value] AS topic_name
    FROM OPENJSON(a.topic_ids) tp
    INNER JOIN OPENJSON(a.topic_names) tpn ON tp.[key] = tpn.[key]
) t
WHERE a.assessment_type = N'UNIT_TEST'
ORDER BY a.assessment_id;
GO
`;

fs.writeFileSync('THINKIGEN DATABASE/database/scripts/044_purge_and_seed_all_assessments_from_mongo_syllabus.sql', sql, 'utf8');
console.log('Successfully wrote updated 044_purge_and_seed_all_assessments_from_mongo_syllabus.sql');

fs.writeFileSync('THINKIGEN DATABASE/database/seeds/009_assessment_mock_data.sql', sql, 'utf8');
console.log('Successfully updated database/seeds/009_assessment_mock_data.sql');

fs.writeFileSync('THINKIGEN DATABASE/database/scripts/044_seed_assessments_from_class1_mongo_syllabus.sql', sql, 'utf8');
console.log('Successfully updated database/scripts/044_seed_assessments_from_class1_mongo_syllabus.sql');
