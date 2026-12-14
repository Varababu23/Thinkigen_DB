/* ==============================================================================
   SCRIPT: 048_create_and_seed_student_medical.sql
   TARGET: Microsoft SQL Server (SSMS) - Database: Thinkigen / ThinkigenOrg
   AUTHOR: Thinkigen Data Architecture Team
   DATE:   2026-11-27
   
   PURPOSE:
   1. Create table student_schema.student_medical with all 19 requested medical
      columns, strict CHECK constraints, unique 1:1 student mapping, and
      emergency-alert / insurance verification indexes.
   2. Seed authentic, clinically coherent medical profiles for EVERY existing
      student in student_schema.student, covering:
      - CRITICAL emergency alerts (e.g., severe peanut/nut anaphylaxis + EpiPen)
      - HIGH emergency alerts (Type 1 Diabetes + Insulin, Epilepsy + Rescue protocol)
      - MEDIUM alerts (Bronchial Asthma + Inhaler, Shellfish/Penicillin Allergy)
      - LOW alerts (Lactose Intolerance, Seasonal Rhinitis / Eczema)
      - NONE alerts (Healthy baseline, including cultural/dietary preferences)
      - Diverse Indian pediatricians/clinics mapped by campus branch
      - Indian health insurance policies with VERIFIED / PENDING / EXPIRED / REJECTED / NOT_APPLICABLE
   3. Execute validation assertions and print diagnostic summary reports.

   IDEMPOTENCY:
   Safe to run multiple times. Creates objects only if missing and performs a
   safe set-based MERGE/INSERT for students lacking medical profiles.
============================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING EXECUTION: Student Medical DDL & Authentic Clinical Mock Data Seeding';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'Timestamp:       ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PREREQUISITES & DDL CREATION
-- ============================================================================
PRINT N'-- Batch 1: Verifying prerequisites and creating student_schema.student_medical...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'student_schema')
BEGIN
    THROW 50001, N'Required schema student_schema does not exist.', 1;
END;

IF OBJECT_ID(N'student_schema.student', N'U') IS NULL
BEGIN
    THROW 50002, N'Required table student_schema.student does not exist.', 1;
END;

IF OBJECT_ID(N'student_schema.student_medical', N'U') IS NULL
BEGIN
    PRINT N'  Creating table student_schema.student_medical...';
    CREATE TABLE student_schema.student_medical
    (
        medical_id                     BIGINT          NOT NULL IDENTITY(1, 1),
        student_id                     BIGINT          NOT NULL,
        blood_group                    NVARCHAR(10)    NULL,
        chronic_conditions             NVARCHAR(500)   NULL,
        regular_medications            NVARCHAR(500)   NULL,
        medication_dosage              NVARCHAR(300)   NULL,
        allergies                      NVARCHAR(500)   NULL,
        allergy_severity               NVARCHAR(30)    NULL,
        reaction_symptoms              NVARCHAR(500)   NULL,
        alert_severity                 NVARCHAR(30)    NOT NULL CONSTRAINT DF_student_medical_alert_severity DEFAULT (N'NONE'),
        emergency_action_protocol      NVARCHAR(1000)  NULL,
        dietary_restrictions           NVARCHAR(500)   NULL,
        doctor_name                    NVARCHAR(150)   NULL,
        doctor_phone                   NVARCHAR(20)    NULL,
        clinic_name                    NVARCHAR(200)   NULL,
        insurance_provider             NVARCHAR(150)   NULL,
        insurance_policy_number        NVARCHAR(100)   NULL,
        insurance_verification_status  NVARCHAR(30)    NOT NULL CONSTRAINT DF_student_medical_ins_status DEFAULT (N'PENDING'),
        is_active                      BIT             NOT NULL CONSTRAINT DF_student_medical_is_active DEFAULT (1),
        created_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_student_medical_created_at DEFAULT (SYSUTCDATETIME()),
        created_by                     BIGINT          NULL,
        updated_at                     DATETIME2(0)    NOT NULL CONSTRAINT DF_student_medical_updated_at DEFAULT (SYSUTCDATETIME()),
        updated_by                     BIGINT          NULL,
        row_version                    ROWVERSION      NOT NULL,
        CONSTRAINT PK_student_medical PRIMARY KEY CLUSTERED (medical_id),
        CONSTRAINT UQ_student_medical_student UNIQUE NONCLUSTERED (student_id),
        CONSTRAINT FK_student_medical_student FOREIGN KEY (student_id) REFERENCES student_schema.student (student_id),
        CONSTRAINT FK_student_medical_created_by FOREIGN KEY (created_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_student_medical_updated_by FOREIGN KEY (updated_by) REFERENCES security_schema.users (user_id),
        CONSTRAINT CK_student_medical_blood_group CHECK
            (blood_group IS NULL OR blood_group IN (N'A+', N'A-', N'B+', N'B-', N'AB+', N'AB-', N'O+', N'O-', N'UNKNOWN', N'NOT_SPECIFIED')),
        CONSTRAINT CK_student_medical_allergy_severity CHECK
            (allergy_severity IS NULL OR allergy_severity IN (N'MILD', N'MODERATE', N'SEVERE', N'LIFE_THREATENING')),
        CONSTRAINT CK_student_medical_alert_severity CHECK
            (alert_severity IN (N'NONE', N'LOW', N'MEDIUM', N'HIGH', N'CRITICAL')),
        CONSTRAINT CK_student_medical_insurance_status CHECK
            (insurance_verification_status IN (N'PENDING', N'VERIFIED', N'REJECTED', N'EXPIRED', N'NOT_APPLICABLE'))
    );
    PRINT N'  ✔ Table student_schema.student_medical created successfully.';
END
ELSE
BEGIN
    PRINT N'  ✔ Table student_schema.student_medical already exists.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_alert_severity'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'  Creating filtered index IX_student_medical_alert_severity...';
    CREATE NONCLUSTERED INDEX IX_student_medical_alert_severity
        ON student_schema.student_medical (alert_severity)
        INCLUDE (student_id, allergies, chronic_conditions, emergency_action_protocol)
        WHERE alert_severity IN (N'HIGH', N'CRITICAL') AND is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_medical_insurance_status'
      AND object_id = OBJECT_ID(N'student_schema.student_medical')
)
BEGIN
    PRINT N'  Creating index IX_student_medical_insurance_status...';
    CREATE NONCLUSTERED INDEX IX_student_medical_insurance_status
        ON student_schema.student_medical (insurance_verification_status)
        INCLUDE (student_id, insurance_provider, insurance_policy_number);
END;
GO

-- ============================================================================
-- BATCH 2: SEEDING AUTHENTIC CLINICAL MOCK DATA FOR EXISTING STUDENTS
-- ============================================================================
PRINT N'-- Batch 2: Seeding realistic medical profiles for existing students...';

DECLARE @AdminUserId BIGINT = (SELECT TOP 1 user_id FROM security_schema.users WHERE user_type = N'MANAGEMENT' ORDER BY user_id ASC);

;WITH MedicalProfiles AS (
    SELECT
        s.student_id,
        CASE
            WHEN s.blood_group IN (N'A+', N'A-', N'B+', N'B-', N'AB+', N'AB-', N'O+', N'O-', N'UNKNOWN', N'NOT_SPECIFIED')
                THEN s.blood_group
            ELSE N'UNKNOWN'
        END AS blood_group,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'Severe IgE-Mediated Food Allergy (Anaphylactic Risk)'
            WHEN s.student_id % 19 = 4  THEN N'Type 1 Diabetes Mellitus (Juvenile Insulin-Dependent)'
            WHEN s.student_id % 19 = 7  THEN N'Mild Pediatric Epilepsy (Absence Seizures)'
            WHEN s.student_id % 19 = 10 THEN N'Mild Persistent Bronchial Asthma'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Atopic Dermatitis (Eczema) & Allergic Rhinitis'
            WHEN s.student_id % 19 = 16 THEN N'Lactose Intolerance'
            ELSE NULL
        END AS chronic_conditions,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'Epinephrine Auto-Injector (EpiPen Jr 0.15 mg)'
            WHEN s.student_id % 19 = 4  THEN N'Insulin Aspart (NovoRapid) & Insulin Glargine (Lantus)'
            WHEN s.student_id % 19 = 7  THEN N'Levetiracetam (Keppra) Oral Solution'
            WHEN s.student_id % 19 = 10 THEN N'Salbutamol (Asthalin) 100 mcg HFA Inhaler'
            WHEN s.student_id % 19 = 13 THEN N'Cetirizine 5 mg Oral Solution (PRN Rescue)'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Loratadine 5 mg Syrup & Hypoallergenic Emollient'
            WHEN s.student_id % 19 = 16 THEN N'Lactase Enzyme Chewable Tablet (Optional)'
            ELSE NULL
        END AS regular_medications,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'0.15 mg IM stat into outer mid-thigh; repeat after 5-15 mins if symptoms persist'
            WHEN s.student_id % 19 = 4  THEN N'1 IU per 15g carbohydrates before meals; 6 IU basal SC once daily at 09:00 PM'
            WHEN s.student_id % 19 = 7  THEN N'250 mg (2.5 mL) orally twice daily at 08:00 AM and 08:00 PM'
            WHEN s.student_id % 19 = 10 THEN N'2 puffs via metered-dose spacer PRN wheezing or 15 mins prior to vigorous sports'
            WHEN s.student_id % 19 = 13 THEN N'5 mL orally stat upon mild allergic hives; immediate infirmary monitoring'
            WHEN s.student_id % 19 IN (2, 8) THEN N'5 mL orally once daily during high pollen months; apply topical cream BD'
            WHEN s.student_id % 19 = 16 THEN N'1 chewable tablet immediately prior to incidental dairy consumption'
            ELSE NULL
        END AS medication_dosage,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'Peanuts, Tree Nuts (Cashew, Walnut, Almond)'
            WHEN s.student_id % 19 = 7  THEN N'Sulfonamide Antibiotics (Sulfa Drugs)'
            WHEN s.student_id % 19 = 10 THEN N'House Dust Mites, Grass Pollen'
            WHEN s.student_id % 19 = 13 THEN N'Penicillin (Amoxicillin), Shellfish'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Ragweed Pollen, Synthetic Fragrance Soaps'
            WHEN s.student_id % 19 = 16 THEN N'Cow''s Milk Protein / Lactose'
            ELSE NULL
        END AS allergies,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'LIFE_THREATENING'
            WHEN s.student_id % 19 = 13 THEN N'SEVERE'
            WHEN s.student_id % 19 IN (7, 10) THEN N'MODERATE'
            WHEN s.student_id % 19 IN (2, 8, 16) THEN N'MILD'
            ELSE NULL
        END AS allergy_severity,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'Generalized urticaria (hives), facial/lip angioedema, stridor, wheezing, acute anaphylaxis'
            WHEN s.student_id % 19 = 4  THEN N'Hypoglycemia markers: tremors, cold sweat, dizziness, irritability, confusion'
            WHEN s.student_id % 19 = 7  THEN N'Transient staring episodes (10-15 sec), eyelid fluttering; drug hypersensitivity rash'
            WHEN s.student_id % 19 = 10 THEN N'Expiratory wheezing, persistent dry cough, chest tightness, exertional dyspnea'
            WHEN s.student_id % 19 = 13 THEN N'Widespread pruritic hives, periorbital puffiness, mild abdominal nausea'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Sneezing, watery eyes, nasal congestion, dry pruritic skin patches'
            WHEN s.student_id % 19 = 16 THEN N'Abdominal bloating, mild gastric cramping, nausea'
            ELSE NULL
        END AS reaction_symptoms,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'CRITICAL'
            WHEN s.student_id % 19 IN (4, 7) THEN N'HIGH'
            WHEN s.student_id % 19 IN (10, 13) THEN N'MEDIUM'
            WHEN s.student_id % 19 IN (2, 8, 16) THEN N'LOW'
            ELSE N'NONE'
        END AS alert_severity,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'1. Administer EpiPen Jr (0.15 mg) IM into outer mid-thigh immediately. 2. Call 108 ambulance without delay. 3. Keep child lying flat with elevated legs unless vomiting/dyspneic. 4. Notify parents and school nurse urgently.'
            WHEN s.student_id % 19 = 4  THEN N'1. Test capillary blood glucose immediately via nurse glucometer. 2. If < 70 mg/dL & alert, administer 15g fast-acting glucose tablets or 120mL fruit juice; recheck in 15 mins. 3. If unresponsive, place in recovery position & call 108 + parents immediately.'
            WHEN s.student_id % 19 = 7  THEN N'1. Stay calm, time episode, and clear nearby hard furniture. 2. Do NOT restrain movements or insert anything in mouth. 3. Place in lateral recovery position if convulsive. 4. Notify parents; call 108 if episode exceeds 5 minutes.'
            WHEN s.student_id % 19 = 10 THEN N'1. Sit student upright and promote slow breathing. 2. Administer 2 puffs Salbutamol inhaler via spacer. 3. Escort to infirmary and monitor SpO2; repeat 2 puffs after 20 mins if wheezing persists.'
            WHEN s.student_id % 19 = 13 THEN N'1. Discontinue suspected food or medication trigger immediately. 2. Transfer to infirmary for vital assessment. 3. Administer Cetirizine rescue dose if approved and contact parents; escalate to hospital if airway symptoms appear.'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Wash face/hands with plain water after outdoor PE; allow indoor rest during peak pollen hours and use approved topical emollient.'
            WHEN s.student_id % 19 = 16 THEN N'Provide warm water and rest in infirmary for 20-30 mins; ensure cafeteria serves strictly lactose-free milk substitutes.'
            ELSE N'Standard school first-aid protocol and routine guardian notification.'
        END AS emergency_action_protocol,
        CASE
            WHEN s.student_id % 19 = 1  THEN N'Strict Peanut-Free & Tree Nut-Free Diet (Zero Cross-Contamination)'
            WHEN s.student_id % 19 = 4  THEN N'Controlled Carbohydrate Diet (Low GI, No Added Refined Sugar)'
            WHEN s.student_id % 19 = 7  THEN N'Avoid Excessive Caffeine & Energy Beverages'
            WHEN s.student_id % 19 = 10 THEN N'Avoid Chilled/Iced Beverages During Cold Weather'
            WHEN s.student_id % 19 = 13 THEN N'Strict Shellfish & Crustacean-Free Diet'
            WHEN s.student_id % 19 IN (2, 8) THEN N'Avoid Artificial Food Colorants & Preservatives'
            WHEN s.student_id % 19 = 16 THEN N'Strict Lactose-Free Diet (Soy/Oat/Almond Alternatives)'
            WHEN s.student_id % 19 IN (5, 11, 14) THEN
                CASE
                    WHEN s.student_id % 3 = 0 THEN N'Pure Vegetarian (No Eggs / Meat / Fish)'
                    WHEN s.student_id % 3 = 1 THEN N'Jain Vegetarian Diet (No Onion, Garlic, or Root Vegetables)'
                    ELSE N'Gluten-Sensitive / Low-Wheat Diet'
                END
            WHEN s.student_id % 4 = 0 THEN N'Pure Vegetarian'
            ELSE NULL
        END AS dietary_restrictions,
        -- Branch-mapped Pediatrician Name, Phone, and Clinic
        CASE
            WHEN s.branch_id = 1 THEN
                CASE s.student_id % 3
                    WHEN 0 THEN N'Dr. Rajeshwar Sharma, MD (Pediatrics)'
                    WHEN 1 THEN N'Dr. Priya Narayanan, MD'
                    ELSE N'Dr. Arvind Deshmukh, DCH'
                END
            ELSE
                CASE s.student_id % 3
                    WHEN 0 THEN N'Dr. Sunitha Reddy, MD (Pediatrics)'
                    WHEN 1 THEN N'Dr. Vivek Kulkarni, MD'
                    ELSE N'Dr. Meenakshi Rao, DNB'
                END
        END AS doctor_name,
        CASE
            WHEN s.branch_id = 1 THEN
                CASE s.student_id % 3
                    WHEN 0 THEN N'919849011001'
                    WHEN 1 THEN N'919849011002'
                    ELSE N'919849011003'
                END
            ELSE
                CASE s.student_id % 3
                    WHEN 0 THEN N'919849022001'
                    WHEN 1 THEN N'919849022002'
                    ELSE N'919849022003'
                END
        END AS doctor_phone,
        CASE
            WHEN s.branch_id = 1 THEN
                CASE s.student_id % 3
                    WHEN 0 THEN N'Rainbow Children''s Hospital, Banjara Hills'
                    WHEN 1 THEN N'Apollo Children''s Clinic, Jubilee Hills'
                    ELSE N'KIMS Cuddles Mother & Child Centre, Kondapur'
                END
            ELSE
                CASE s.student_id % 3
                    WHEN 0 THEN N'Ankura Hospital for Women & Children, Kompally'
                    WHEN 1 THEN N'Yashoda Pediatric Care Clinic, Secunderabad'
                    ELSE N'Srikara Children''s Health Centre, Alwal'
                END
        END AS clinic_name,
        -- Insurance Provider, Policy Number, Verification Status
        CASE
            WHEN s.student_id % 20 = 19 THEN NULL
            WHEN s.student_id % 5 = 0 THEN N'Star Health & Allied Insurance Co. Ltd.'
            WHEN s.student_id % 5 = 1 THEN N'HDFC ERGO General Insurance'
            WHEN s.student_id % 5 = 2 THEN N'Care Health Insurance'
            WHEN s.student_id % 5 = 3 THEN N'ICICI Lombard General Insurance'
            ELSE N'Bajaj Allianz General Insurance'
        END AS insurance_provider,
        CASE
            WHEN s.student_id % 20 = 19 THEN NULL
            ELSE CONCAT(
                CASE s.student_id % 5
                    WHEN 0 THEN N'POL-STH-2026-'
                    WHEN 1 THEN N'HDFC-HLTH-26-'
                    WHEN 2 THEN N'CARE-MED-2026-'
                    WHEN 3 THEN N'ICICI-FAM-26-'
                    ELSE N'BAJ-HEALTH-26-'
                END,
                FORMAT(10000 + s.student_id, '00000')
            )
        END AS insurance_policy_number,
        CASE
            WHEN s.student_id % 20 = 19 THEN N'NOT_APPLICABLE'
            WHEN s.student_id % 20 = 18 THEN N'EXPIRED'
            WHEN s.student_id % 20 = 17 THEN N'REJECTED'
            WHEN s.student_id % 20 IN (3, 9, 15) THEN N'PENDING'
            ELSE N'VERIFIED'
        END AS insurance_verification_status
    FROM student_schema.student s
)
INSERT INTO student_schema.student_medical
(
    student_id, blood_group, chronic_conditions, regular_medications, medication_dosage,
    allergies, allergy_severity, reaction_symptoms, alert_severity, emergency_action_protocol,
    dietary_restrictions, doctor_name, doctor_phone, clinic_name,
    insurance_provider, insurance_policy_number, insurance_verification_status,
    is_active, created_at, created_by, updated_at, updated_by
)
SELECT
    mp.student_id, mp.blood_group, mp.chronic_conditions, mp.regular_medications, mp.medication_dosage,
    mp.allergies, mp.allergy_severity, mp.reaction_symptoms, mp.alert_severity, mp.emergency_action_protocol,
    mp.dietary_restrictions, mp.doctor_name, mp.doctor_phone, mp.clinic_name,
    mp.insurance_provider, mp.insurance_policy_number, mp.insurance_verification_status,
    1, SYSUTCDATETIME(), @AdminUserId, SYSUTCDATETIME(), @AdminUserId
FROM MedicalProfiles mp
WHERE NOT EXISTS (
    SELECT 1
    FROM student_schema.student_medical existing
    WHERE existing.student_id = mp.student_id
);

DECLARE @InsertedCount INT = @@ROWCOUNT;
PRINT N'  ✔ Inserted ' + CAST(@InsertedCount AS NVARCHAR(10)) + N' new student medical profiles.';
GO

-- ============================================================================
-- BATCH 3: VERIFICATION ASSERTIONS
-- ============================================================================
PRINT N'-- Batch 3: Running schema & clinical data consistency assertions...';

-- 1. Verify table and key columns exist
IF OBJECT_ID(N'student_schema.student_medical', N'U') IS NULL
    THROW 50010, N'Assertion Failed: Table student_schema.student_medical missing.', 1;

IF COL_LENGTH(N'student_schema.student_medical', N'medical_id') IS NULL
   OR COL_LENGTH(N'student_schema.student_medical', N'student_id') IS NULL
   OR COL_LENGTH(N'student_schema.student_medical', N'alert_severity') IS NULL
   OR COL_LENGTH(N'student_schema.student_medical', N'insurance_verification_status') IS NULL
   OR COL_LENGTH(N'student_schema.student_medical', N'updated_at') IS NULL
    THROW 50011, N'Assertion Failed: Required columns missing on student_schema.student_medical.', 1;

-- 2. Verify all existing students have a medical profile
IF EXISTS (
    SELECT 1
    FROM student_schema.student s
    LEFT JOIN student_schema.student_medical sm ON sm.student_id = s.student_id
    WHERE sm.medical_id IS NULL
)
    THROW 50012, N'Assertion Failed: Some students are missing a corresponding student_medical record.', 1;

-- 3. Verify 1:1 uniqueness per student
IF EXISTS (
    SELECT student_id
    FROM student_schema.student_medical
    GROUP BY student_id
    HAVING COUNT(*) > 1
)
    THROW 50013, N'Assertion Failed: Duplicate medical records detected for a student_id.', 1;

-- 4. Verify CRITICAL & HIGH alert rows always have an emergency_action_protocol
IF EXISTS (
    SELECT 1
    FROM student_schema.student_medical
    WHERE alert_severity IN (N'HIGH', N'CRITICAL')
      AND (emergency_action_protocol IS NULL OR LTRIM(RTRIM(emergency_action_protocol)) = N'')
)
    THROW 50014, N'Assertion Failed: HIGH/CRITICAL medical alert missing emergency_action_protocol.', 1;

-- 5. Verify allergy_severity consistency: whenever allergies IS NOT NULL, allergy_severity IS NOT NULL
IF EXISTS (
    SELECT 1
    FROM student_schema.student_medical
    WHERE allergies IS NOT NULL AND allergy_severity IS NULL
)
    THROW 50015, N'Assertion Failed: Allergy record missing allergy_severity.', 1;

PRINT N'  ✔ All clinical and schema integrity assertions passed!';
GO

-- ============================================================================
-- BATCH 4: DIAGNOSTIC SUMMARY REPORTS
-- ============================================================================
PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 1: MEDICAL ALERT SEVERITY DISTRIBUTION';
PRINT N'================================================================================';

SELECT
    alert_severity,
    COUNT(*) AS student_count,
    CAST(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0) AS DECIMAL(5, 2)) AS percentage_share
FROM student_schema.student_medical
GROUP BY alert_severity
ORDER BY
    CASE alert_severity
        WHEN N'CRITICAL' THEN 1
        WHEN N'HIGH'     THEN 2
        WHEN N'MEDIUM'   THEN 3
        WHEN N'LOW'      THEN 4
        ELSE 5
    END;

PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 2: HEALTH INSURANCE VERIFICATION STATUS BREAKDOWN';
PRINT N'================================================================================';

SELECT
    insurance_verification_status,
    COUNT(*) AS policy_count
FROM student_schema.student_medical
GROUP BY insurance_verification_status
ORDER BY policy_count DESC;

PRINT N'';
PRINT N'================================================================================';
PRINT N'REPORT 3: CRITICAL & HIGH-ALERT STUDENT EMERGENCY ROSTER (TOP 15)';
PRINT N'================================================================================';

SELECT TOP 15
    sm.medical_id,
    s.student_id,
    s.admission_number,
    CONCAT(s.first_name, N' ', s.last_name) AS student_name,
    b.branch_name,
    c.class_name,
    sec.section_name,
    sm.blood_group,
    sm.alert_severity,
    sm.chronic_conditions,
    sm.allergies,
    sm.allergy_severity,
    sm.doctor_name,
    sm.doctor_phone,
    LEFT(sm.emergency_action_protocol, 80) + N'...' AS emergency_protocol_preview
FROM student_schema.student_medical sm
INNER JOIN student_schema.student s ON s.student_id = sm.student_id
INNER JOIN management_schema.branch b ON b.branch_id = s.branch_id
INNER JOIN management_schema.school_class c ON c.class_id = s.class_id
INNER JOIN management_schema.section sec ON sec.section_id = s.section_id
WHERE sm.alert_severity IN (N'CRITICAL', N'HIGH')
ORDER BY
    CASE sm.alert_severity WHEN N'CRITICAL' THEN 1 ELSE 2 END,
    s.student_id ASC;
GO
