# Entity: student_schema.student_medical

## Purpose

Authoritative health, allergy, emergency action protocol, physician contact, and health insurance verification record linked 1:1 to a student in `student_schema.student`. Enables instant triage alerts for school infirmary nurses, teachers, transport supervisors, and cafeteria staff.

## Primary key

- `medical_id` — `BIGINT IDENTITY(1, 1)`, clustered

## Columns

| Column | Type | Null | Default | Description |
|--------|------|------|---------|-------------|
| medical_id | BIGINT | NO | IDENTITY | Medical profile identifier |
| student_id | BIGINT | NO | — | Student FK (`student_schema.student`) |
| blood_group | NVARCHAR(10) | YES | — | ABO/Rh blood group (`A+`, `O-`, `UNKNOWN`, etc.) |
| chronic_conditions | NVARCHAR(500) | YES | — | Ongoing chronic conditions (e.g. Asthma, Type 1 Diabetes) |
| regular_medications | NVARCHAR(500) | YES | — | Prescribed regular or rescue medications |
| medication_dosage | NVARCHAR(300) | YES | — | Dosage schedule and administration instructions |
| allergies | NVARCHAR(500) | YES | — | Known food, drug, or environmental allergies |
| allergy_severity | NVARCHAR(30) | YES | — | Severity (`MILD`, `MODERATE`, `SEVERE`, `LIFE_THREATENING`) |
| reaction_symptoms | NVARCHAR(500) | YES | — | Expected clinical symptoms on trigger exposure |
| alert_severity | NVARCHAR(30) | NO | `'NONE'` | Operational alert level (`NONE`, `LOW`, `MEDIUM`, `HIGH`, `CRITICAL`) |
| emergency_action_protocol | NVARCHAR(1000) | YES | — | Step-by-step first aid & emergency response protocol |
| dietary_restrictions | NVARCHAR(500) | YES | — | Cafeteria & nutrition restrictions (e.g. Nut-Free, Lactose-Free, Jain) |
| doctor_name | NVARCHAR(150) | YES | — | Primary pediatrician or family doctor name |
| doctor_phone | NVARCHAR(20) | YES | — | Doctor / clinic contact phone number |
| clinic_name | NVARCHAR(200) | YES | — | Associated pediatric clinic or hospital name |
| insurance_provider | NVARCHAR(150) | YES | — | Health insurance carrier name |
| insurance_policy_number | NVARCHAR(100) | YES | — | Student insurance policy or card identifier |
| insurance_verification_status | NVARCHAR(30) | NO | `'PENDING'` | Verification workflow (`PENDING`, `VERIFIED`, `REJECTED`, `EXPIRED`, `NOT_APPLICABLE`) |
| is_active | BIT | NO | `1` | Active record flag |
| created_at | DATETIME2(0) | NO | `SYSUTCDATETIME()` | Created timestamp (UTC) |
| created_by | BIGINT | YES | — | Creating user FK (`security_schema.users`) |
| updated_at | DATETIME2(0) | NO | `SYSUTCDATETIME()` | Last updated timestamp (UTC) |
| updated_by | BIGINT | YES | — | Last updating user FK (`security_schema.users`) |
| row_version | ROWVERSION | NO | — | Optimistic concurrency token |

## Constraints

| Name | Type | Definition |
|------|------|------------|
| PK_student_medical | PRIMARY KEY CLUSTERED | `medical_id` |
| UQ_student_medical_student | UNIQUE NONCLUSTERED | `student_id` (enforces 1:1 profile per student) |
| FK_student_medical_student | FOREIGN KEY | `student_id → student_schema.student(student_id)` |
| FK_student_medical_created_by | FOREIGN KEY | `created_by → security_schema.users(user_id)` |
| FK_student_medical_updated_by | FOREIGN KEY | `updated_by → security_schema.users(user_id)` |
| CK_student_medical_blood_group | CHECK | `blood_group IS NULL OR blood_group IN (N'A+', N'A-', N'B+', N'B-', N'AB+', N'AB-', N'O+', N'O-', N'UNKNOWN', N'NOT_SPECIFIED')` |
| CK_student_medical_allergy_severity | CHECK | `allergy_severity IS NULL OR allergy_severity IN (N'MILD', N'MODERATE', N'SEVERE', N'LIFE_THREATENING')` |
| CK_student_medical_alert_severity | CHECK | `alert_severity IN (N'NONE', N'LOW', N'MEDIUM', N'HIGH', N'CRITICAL')` |
| CK_student_medical_insurance_status | CHECK | `insurance_verification_status IN (N'PENDING', N'VERIFIED', N'REJECTED', N'EXPIRED', N'NOT_APPLICABLE')` |

## Indexes

| Name | Type | Columns | Purpose |
|------|------|---------|---------|
| PK_student_medical | Clustered | `medical_id` | Primary record access |
| UQ_student_medical_student | Unique Nonclustered | `student_id` | Fast student lookup & 1:1 uniqueness |
| IX_student_medical_alert_severity | Nonclustered filtered | `alert_severity` INCLUDE (`student_id`, `allergies`, `chronic_conditions`, `emergency_action_protocol`) WHERE `alert_severity IN ('HIGH', 'CRITICAL') AND is_active = 1` | Immediate nurse/teacher high-alert triage |
| IX_student_medical_insurance_status | Nonclustered | `insurance_verification_status` INCLUDE (`student_id`, `insurance_provider`, `insurance_policy_number`) | Administrative insurance verification queue |

## Business rules

- Exactly one medical record per student (`UQ_student_medical_student`), updated in-place as prescriptions or insurance status changes.
- Students with `HIGH` or `CRITICAL` medical alerts must maintain a clear `emergency_action_protocol`.
- When `allergies` are present, `allergy_severity` must be classified (`MILD` through `LIFE_THREATENING`).
- Delete behavior: `ON DELETE NO ACTION`; clinical profiles must never be silently cascade-deleted.

## Security

Sensitive PHI (Protected Health Information) & PII. Strictly restricted in FastAPI by role (Admin, School Nurse, Principal, Student's Class Teacher, and Student/Parent self-view). Insurance documents and prescriptions stored in Blob Storage / MongoDB when attached.
