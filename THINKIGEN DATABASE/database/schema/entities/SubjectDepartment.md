# Entity: management_schema.subject_department

## Purpose

Defines branch-level subject departments (e.g. *Central Campus English Department*, *North Campus Mathematics Department*).

Each department provides:
1. Institutional hierarchy mapping subjects to specific school branches.
2. Direct tracking of the Head of Department (`hod_teacher_id`, `hod_user_id`).
3. Validated JSON array columns (`teacher_ids`, `user_ids`, `teacher_names`) capturing all active educators in that department for self-contained, low-latency API serialization.
4. Bidirectional referential integrity with `teachers_schema.teacher.subject_department_id`.

## Primary Key

- `subject_department_id` — `BIGINT IDENTITY(1, 1)`, clustered

## Columns

| Column | Type | Null | Default | Description / Notes |
|--------|------|------|---------|---------------------|
| subject_department_id | BIGINT | NO | IDENTITY | Primary key |
| school_id | BIGINT | NO | — | School FK → `management_schema.school` |
| branch_id | BIGINT | NO | — | Branch FK → `management_schema.branch(school_id, branch_id)` |
| subject_id | BIGINT | NO | — | Subject FK → `management_schema.subject(subject_id)` |
| subject_department_code | NVARCHAR(50) | NO | — | Unique branch code (e.g. `B1-ENG-DEPT`) |
| subject_department_name | NVARCHAR(150) | NO | — | Human-readable name (e.g. `Central Campus English Department`) |
| hod_teacher_id | BIGINT | YES | NULL | Head of Department FK → `teachers_schema.teacher(teacher_id)` |
| hod_user_id | BIGINT | YES | NULL | Head of Department Login FK → `security_schema.users(user_id)` |
| teacher_ids | NVARCHAR(MAX) | YES | NULL | JSON array of numeric teacher IDs: `[1, 2, 3]` |
| user_ids | NVARCHAR(MAX) | YES | NULL | JSON array of user IDs: `[101, 102, 103]` |
| teacher_names | NVARCHAR(MAX) | YES | NULL | JSON array of teacher full names: `["Keshav Kulkarni", "Radhika Pillai"]` |
| is_active | BIT | NO | 1 | Status indicator |
| created_at | DATETIME2(0) | NO | SYSUTCDATETIME() | UTC creation timestamp |
| created_by | BIGINT | YES | NULL | User who created record |
| updated_at | DATETIME2(0) | NO | SYSUTCDATETIME() | UTC last modified timestamp |
| updated_by | BIGINT | YES | NULL | User who last updated record |
| row_version | ROWVERSION | NO | — | Concurrency token |

## Uniqueness & Constraints

- `UQ_subject_department_scope`: `UNIQUE (school_id, branch_id, subject_id)`
- `UQ_subject_department_branch_code`: `UNIQUE (school_id, branch_id, subject_department_code)`
- `CK_subject_department_teacher_ids_json`: `CHECK (teacher_ids IS NULL OR ISJSON(teacher_ids) = 1)`
- `CK_subject_department_user_ids_json`: `CHECK (user_ids IS NULL OR ISJSON(user_ids) = 1)`
- `CK_subject_department_teacher_names_json`: `CHECK (teacher_names IS NULL OR ISJSON(teacher_names) = 1)`

## Indexes

- `PK_subject_department` on `(subject_department_id)` (Clustered)
- `UQ_subject_department_scope` on `(school_id, branch_id, subject_id)`
- `UQ_subject_department_branch_code` on `(school_id, branch_id, subject_department_code)`
- `IX_subject_department_branch_active` on `(branch_id, is_active)` INCLUDE `(subject_id, subject_department_name)`
- `IX_subject_department_subject_active` on `(subject_id, is_active)` INCLUDE `(branch_id, subject_department_name)`

## Relationships

- `management_schema.school` (1) ── (N) `subject_department`
- `management_schema.branch` (1) ── (N) `subject_department`
- `management_schema.subject` (1) ── (N) `subject_department`
- `teachers_schema.teacher` (HOD) (0..1) ── (1) `subject_department`
- `security_schema.users` (HOD User) (0..1) ── (1) `subject_department`
- `subject_department` (1) ── (0..N) `teachers_schema.teacher` (via `teacher.subject_department_id` and JSON `teacher_ids`)

## Query Examples

### 1. Relational Department Overview
```sql
SELECT 
    sd.subject_department_id,
    b.branch_name,
    s.subject_name,
    sd.subject_department_code,
    sd.subject_department_name,
    CONCAT(hod.first_name, ' ', hod.last_name) AS hod_name,
    (SELECT COUNT(*) FROM teachers_schema.teacher t WHERE t.subject_department_id = sd.subject_department_id) AS teacher_count
FROM management_schema.subject_department sd
INNER JOIN management_schema.branch b ON b.school_id = sd.school_id AND b.branch_id = sd.branch_id
INNER JOIN management_schema.subject s ON s.subject_id = sd.subject_id
LEFT JOIN teachers_schema.teacher hod ON hod.teacher_id = sd.hod_teacher_id
WHERE sd.is_active = 1
ORDER BY sd.school_id, sd.branch_id, sd.subject_id;
```

### 2. Expanding Department Teachers via OPENJSON
```sql
SELECT 
    sd.subject_department_name,
    j.teacher_id,
    j.user_id,
    j.teacher_name,
    t.designation,
    t.email_address
FROM management_schema.subject_department sd
CROSS APPLY (
    SELECT 
        CAST(t_ids.[value] AS BIGINT) AS teacher_id,
        CAST(u_ids.[value] AS BIGINT) AS user_id,
        n_names.[value] AS teacher_name
    FROM OPENJSON(sd.teacher_ids) t_ids
    INNER JOIN OPENJSON(sd.user_ids) u_ids ON t_ids.[key] = u_ids.[key]
    INNER JOIN OPENJSON(sd.teacher_names) n_names ON t_ids.[key] = n_names.[key]
) j
LEFT JOIN teachers_schema.teacher t ON t.teacher_id = j.teacher_id
WHERE sd.subject_department_id = 1;
```
