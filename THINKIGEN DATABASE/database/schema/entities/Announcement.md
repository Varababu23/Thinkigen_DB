# Entity: management_schema.announcement

## Purpose

School/branch-level announcements for Student Overview: **EVENT**, **ACADEMIC**, **NOTICE**.

Categories and Sub-categories mapping:
- **ACADEMIC**: `EXAMS`, `SYLLABUS`, `TIMETABLE`
- **NOTICE**: `STUDENT_INSTRUCTIONS`, `OTHER`
- **EVENT**: `SPORTS`, `CULTURAL`, `ALUMNI_EVENTS`

Used for unexpected or ad-hoc communications (exams, syllabus, notices, sports, cultural/alumni events) with on-campus **venue** location tracking and **priority level** categorization (`LOW`, `MEDIUM`, `HIGH`, `URGENT`).  
For fixed planned non-working days, use `management_schema.holiday` (branch calendar master).

## Academic scope

`school_id` → `branch_id` → `academic_year_id`

**Not** class, section, or student (all students in the branch see published announcements).

## Columns

| Column | Type | Null | Default | Notes |
|--------|------|------|---------|-------|
| announcement_id | BIGINT | NO | IDENTITY | PK clustered |
| school_id | BIGINT | NO | — | FK → school |
| branch_id | BIGINT | NO | — | FK → branch |
| academic_year_id | BIGINT | NO | — | FK → academic_year |
| announcement_type | NVARCHAR(20) | NO | — | EVENT / ACADEMIC / NOTICE |
| sub_category | NVARCHAR(50) | NO | 'STUDENT_INSTRUCTIONS' | Mapped to category (ACADEMIC: EXAMS, SYLLABUS, TIMETABLE; NOTICE: STUDENT_INSTRUCTIONS, OTHER; EVENT: SPORTS, CULTURAL, ALUMNI_EVENTS) |
| title | NVARCHAR(200) | NO | — | Title |
| description | NVARCHAR(MAX) | YES | — | Body text |
| target_audience | NVARCHAR(100) | NO | 'ALL' | Target audience (ALL, STUDENTS, TEACHERS, PARENTS, etc.) |
| venue | NVARCHAR(200) | YES | NULL | Physical assembly hall, auditorium, sports field, or event venue location |
| priority_level | NVARCHAR(20) | NO | 'MEDIUM' | Broadcast urgency level (LOW, MEDIUM, HIGH, URGENT) |
| registration_url | NVARCHAR(2048) | YES | — | Optional HTTPS registration URL |
| start_date | DATE | YES | — | Event/holiday start |
| end_date | DATE | YES | — | Event/holiday end |
| publish_at | DATETIME2(0) | NO | — | Visibility datetime UTC |
| status | NVARCHAR(20) | NO | — | DRAFT / PUBLISHED / COMPLETED |
| is_active | BIT | NO | 1 | Soft active |
| created_at | DATETIME2(0) | NO | SYSUTCDATETIME() | |
| created_by | BIGINT | NO | — | FK → users |
| updated_at | DATETIME2(0) | NO | SYSUTCDATETIME() | |
| updated_by | BIGINT | YES | — | FK → users |

## Constraints

| Name | Rule |
|------|------|
| CK_announcement_type | EVENT, ACADEMIC, NOTICE |
| CK_announcement_sub_category | Enforces mapping per category: ACADEMIC (EXAMS, SYLLABUS, TIMETABLE), NOTICE (STUDENT_INSTRUCTIONS, OTHER), EVENT (SPORTS, CULTURAL, ALUMNI_EVENTS) |
| CK_announcement_priority_level | priority_level IN ('LOW', 'MEDIUM', 'HIGH', 'URGENT') |
| CK_announcement_registration_url | registration_url IS NULL OR registration_url LIKE 'https://%' |
| CK_announcement_status | DRAFT, PUBLISHED, COMPLETED |
| CK_announcement_date_range | end_date >= start_date when both set |

## Indexes

| Name | Columns | Purpose |
|------|---------|---------|
| IX_announcement_branch_status_publish | school_id, branch_id, status, publish_at | Student feed |
| IX_announcement_branch_date | branch_id, start_date, end_date | Current/upcoming |
| IX_announcement_type_date | branch_id, announcement_type, start_date | Type filter |
| IX_announcement_academic_year | academic_year_id, branch_id, announcement_type | Year reports |
| IX_announcement_type_sub_category | branch_id, announcement_type, sub_category, publish_at | Sub-category feeds |
| IX_announcement_branch_venue | branch_id, venue, start_date (WHERE venue IS NOT NULL) | Campus venue utilization and event calendars |
| IX_announcement_branch_priority_publish | school_id, branch_id, priority_level, publish_at | Priority feed ordering & urgent alert pinning |

## Attachments

MongoDB + Blob Storage only. No SQL attachment table or `blob_id` on this table.

## Not used

- No `row_version` (per approved doc)
- No recipient table
- No separate event/holiday/notice tables

## Student query pattern

Match student's `school_id`, `branch_id`, `academic_year_id`; `status = PUBLISHED`; `publish_at <= UTC now`; `is_active = 1`.
Feed query sorting pattern:
```sql
ORDER BY 
    CASE priority_level 
        WHEN 'URGENT' THEN 1 
        WHEN 'HIGH'   THEN 2 
        WHEN 'MEDIUM' THEN 3 
        ELSE 4 
    END ASC,
    publish_at DESC;
```
Venue queries filter by `branch_id`, `venue IS NOT NULL`, and `is_active = 1`.

## Status Definitions

Only 3 statuses are permitted (`ARCHIVED` is not used); runtime transition logic is implemented by the backend API team:
- `DRAFT`: Announcement planned for future dates (not yet sent).
- `PUBLISHED`: Announcement sent and currently active.
- `COMPLETED`: Announcement deadline completed.
