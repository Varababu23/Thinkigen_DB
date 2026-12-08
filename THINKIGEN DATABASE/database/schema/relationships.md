# Thinkigen Relationship Rules

## Required relationship behavior

1. Every FK must point to an existing approved parent entity.
2. Child rows must never reference a different logical school/academic context unless the business rule explicitly permits it.
3. Cross-Organization relationships do not exist.
4. Delete behavior must be explicit.
5. Do not use CASCADE DELETE on historical/transactional structures without explicit approval.
6. Historical records must remain resolvable after current placement changes.
7. Composite relationships must enforce the correct scope where a child can otherwise reference a valid but wrong parent from another school/branch/year.

## Student placement

The active student placement must be unique according to the approved lifecycle design.

Historical placement must remain queryable.

## Student medical profiles

- Every student has at most one active medical profile in `student_schema.student_medical` (enforced via `UQ_student_medical_student`).
- Foreign key `FK_student_medical_student` links `student_schema.student_medical(student_id)` to `student_schema.student(student_id)` with `ON DELETE NO ACTION` to protect clinical history.

## Subject mappings

Subject master is reused.

SchoolSubject controls school-level availability.

ClassSubject controls class-level assignment.

Do not create a new subject row merely to assign an existing subject to another class.

## Department mappings

- Institutional role departments (`management_schema.department`, PK `role_department_id`) are isolated per `(school_id, branch_id)` (with `branch_id = NULL` per school for Trust-wide `SUPER_ADMIN`) and referenced via `role_department_id` on `management_schema.management_staff`, `teachers_schema.teacher`, `student_schema.student`, and `transport_schema.staff`.
- Subject departments (`management_schema.subject_department`, PK `subject_department_id`) are institutional branch units scoped by `(school_id, branch_id, subject_id)`.
- Teachers are linked to their subject sub-department via `teachers_schema.teacher.subject_department_id` and their faculty role department via `teachers_schema.teacher.role_department_id`.
- The subject department maintains denormalized, validated JSON arrays (`teacher_ids`, `user_ids`, `teacher_names`) for high-performance self-contained API payloads.
- Head of Department (HOD) is designated via `hod_teacher_id` and `hod_user_id`.
