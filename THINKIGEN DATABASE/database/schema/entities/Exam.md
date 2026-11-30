# Entity: management_schema.exam

## Purpose

Exam master for one section scope. Category examples: `ANNUAL`, `HALF_YEARLY`, `QUARTERLY`, `UNIT_TEST`.

## Academic hierarchy (on every exam table)

`school_id` → `branch_id` → `academic_year_id` → `class_id` → `section_id`

## Key columns

| Column | Type | Null | Notes |
|--------|------|------|-------|
| exam_id | BIGINT | NO | PK |
| school_id … section_id | BIGINT | NO | Full scope FKs |
| exam_name | NVARCHAR(150) | NO | Display name |
| exam_category | NVARCHAR(50) | NO | ANNUAL, HALF_YEARLY, MID_TERM, PERIODIC_TEST, etc. |
| start_date, end_date | DATE | NO | Exam period |
| status | NVARCHAR(20) | NO | DRAFT / PUBLISHED / COMPLETED / CANCELLED |
| current_stage | NVARCHAR(30) | NO | Stepper stage: CREATE_AND_CONFIGURE, SCHEDULE_AND_ANNOUNCE, EVALUATION, PUBLISHED_RESULTS |
| stage_updated_at | DATETIME2(0) | YES | UTC timestamp of last stage transition |
| is_active | BIT | NO | Active status flag (default 1) |
| created_at, updated_at | DATETIME2(0) | NO | Audit timestamps |
| created_by, updated_by | BIGINT | YES | Audit user FKs |
| row_version | ROWVERSION | NO | Concurrency |

No `term` column (fees only).

## Workflow Stages & Constraints

- `CONSTRAINT CK_exam_current_stage`: Restricts `current_stage` strictly to:
  1. `CREATE_AND_CONFIGURE` (1. Create and Configure)
  2. `SCHEDULE_AND_ANNOUNCE` (2. Schedule and Announce)
  3. `EVALUATION` (3. Evaluation)
  4. `PUBLISHED_RESULTS` (4. Published Results)
- `CONSTRAINT DF_exam_current_stage`: Defaults to `CREATE_AND_CONFIGURE`.
- `CONSTRAINT DF_exam_stage_updated_at`: Defaults to `SYSUTCDATETIME()`.
- `INDEX IX_exam_academic_stage`: Filtered index on `(school_id, branch_id, academic_year_id, current_stage) WHERE is_active = 1`.

## Diagnostic View

- `management_schema.vw_exam_stage_details`: Joins `exam`, `exam_schedule`, and `exam_result` to compare stored `current_stage` against live operational data (`scheduled_papers_count`, `results_recorded_count`, `results_published_count`, `is_stage_synchronized`).

## Child tables

- `management_schema.exam_schedule` — subject papers
- `student_schema.exam_result` — student marks (via schedule)
