# Entity: teachers_schema.teacher_subject_assignment

## Purpose

Section-level teaching assignment — which teacher teaches which subject to which class/section for an academic year, tracking duration from effective start date to end date for the administrative screen **"Class / Section - Assign Subject Teacher"**.

## Primary key

- `teacher_subject_assignment_id` — `BIGINT IDENTITY`, clustered

## Key columns

| Column | Type | Null | Notes |
|--------|------|------|-------|
| school_id … section_id | BIGINT | NO | Academic scope FKs |
| class_subject_id | BIGINT | NO | FK → class_subject |
| subject_id | BIGINT | NO | Subject FK |
| teacher_id | BIGINT | NO | Assigned teacher FK |
| effective_from | DATE | NO | Start date of teacher subject assignment |
| effective_to | DATE | YES | End date of teacher subject assignment (NULL if ongoing) |
| is_active | BIT | NO | Active flag (1 = active assignment, 0 = inactive/handover history) |
| created_at | DATETIME2(0) | NO | Creation audit timestamp |
| created_by | BIGINT | NO | FK → security_schema.users |
| updated_at | DATETIME2(0) | NO | Update audit timestamp |
| updated_by | BIGINT | YES | FK → security_schema.users |
| row_version | ROWVERSION | NO | Concurrency |

## Constraints & Business Rules

1. **Date Progression Integrity**:
   - `CONSTRAINT CK_teacher_subject_assignment_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)`
2. **Active Assignment Uniqueness**:
   - `UX_teacher_subject_assignment_active_scope` — UNIQUE NONCLUSTERED index on `(school_id, branch_id, academic_year_id, class_id, section_id, subject_id) WHERE is_active = 1`.
   - Replaced unconditional uniqueness to enable teacher reassignment and handover history audits while ensuring at most one active teacher teaches a subject in a section at any given time.

## Indexes

- `UX_teacher_subject_assignment_active_scope` — `(school_id, branch_id, academic_year_id, class_id, section_id, subject_id) WHERE is_active = 1`
- `IX_teacher_subject_assignment_dates` — `(class_id, section_id, subject_id, effective_from, effective_to) INCLUDE (teacher_id, is_active)`
- `IX_teacher_subject_assignment_teacher_active` — `(teacher_id, is_active) INCLUDE (...)`
- `IX_teacher_subject_assignment_section_active` — `(school_id, branch_id, academic_year_id, class_id, section_id, is_active) INCLUDE (subject_id, teacher_id)`

## Student subject list

Students inherit via `student.class_id` + `student.section_id` joined to `class_subject` and active `teacher_subject_assignment`.
