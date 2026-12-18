# Entity: management_schema.section

## Purpose

Section master under school class — represents a distinct cohort of students within a grade/class (e.g., Section A, Section B), tracking physical homeroom/classroom allocation (`room_number`) and maximum seating capacity (`capacity`).

## Primary key

- `section_id` — `BIGINT IDENTITY`, clustered

## Key columns

| Column | Type | Null | Notes |
|--------|------|------|-------|
| school_id | BIGINT | NO | FK → management_schema.school (school_id) |
| branch_id | BIGINT | NO | FK → management_schema.branch (branch_id); composite FK → (school_id, branch_id) |
| class_id | BIGINT | NO | FK → management_schema.school_class (class_id); composite FK → (school_id, branch_id, class_id) |
| section_name | NVARCHAR(50) | NO | Section name (e.g., 'A', 'B') |
| room_number | NVARCHAR(50) | YES | Physical homeroom / classroom (e.g., '101', '201', '202') |
| capacity | INT | NO | Maximum student seating capacity (default 40, check 1-150) |
| is_active | BIT | NO | Active status flag (default 1) |
| created_at | DATETIME2(0) | NO | Creation audit timestamp |
| created_by | BIGINT | YES | FK → security_schema.users |
| updated_at | DATETIME2(0) | NO | Update audit timestamp |
| updated_by | BIGINT | YES | FK → security_schema.users |
| row_version | ROWVERSION | NO | Concurrency token |

## Constraints & Business Rules

1. **Section Name Uniqueness**:
   - `CONSTRAINT UQ_section_class_name UNIQUE NONCLUSTERED (class_id, section_name)`
   - `CONSTRAINT UQ_section_branch_class_name UNIQUE NONCLUSTERED (school_id, branch_id, class_id, section_name)`
   - Guarantees section names are unique within a given school, branch, and class.
2. **Branch-Class Scope Integrity**:
   - `CONSTRAINT FK_section_branch_scope FOREIGN KEY (school_id, branch_id) REFERENCES management_schema.branch (school_id, branch_id)`
   - `CONSTRAINT FK_section_class_branch_scope FOREIGN KEY (school_id, branch_id, class_id) REFERENCES management_schema.school_class (school_id, branch_id, class_id)`
   - Prevents assigning a section to a class belonging to a different school or branch.
3. **Seating Capacity Range**:
   - `CONSTRAINT CK_section_capacity CHECK (capacity > 0 AND capacity <= 150)`
   - Ensures realistic, positive seating limits for classroom capacity management.
4. **Default Seating Capacity**:
   - `CONSTRAINT DF_section_capacity DEFAULT (40)`

## Indexes

- `PK_section` — CLUSTERED on `(section_id)`
- `UQ_section_class_name` — UNIQUE NONCLUSTERED on `(class_id, section_name)`
- `UQ_section_branch_class_name` — UNIQUE NONCLUSTERED on `(school_id, branch_id, class_id, section_name)`
- `UQ_section_class_scope` — UNIQUE NONCLUSTERED on `(class_id, section_id)`
- `UQ_section_branch_scope` — UNIQUE NONCLUSTERED on `(school_id, branch_id, class_id, section_id)`
- `IX_section_branch_active` — NONCLUSTERED on `(school_id, branch_id, is_active) INCLUDE (section_id, class_id, section_name, room_number, capacity)`
- `IX_section_room_number` — NONCLUSTERED on `(room_number) WHERE room_number IS NOT NULL`

## Child Relationships

- `student_schema.student`: Enrolled students referencing `(class_id, section_id)`.
- `teachers_schema.teacher_subject_assignment`: Teachers assigned to teach specific subjects to the section.
- `teachers_schema.section_class_teacher_assignment`: Primary class teacher responsible for the section homeroom.
- `timetable_schema.timetable`: Master timetable schedules configured per section.
