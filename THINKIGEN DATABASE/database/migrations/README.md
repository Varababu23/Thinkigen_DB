# Thinkigen Database Migrations

## Module layout (one SQL file per domain)

All domain tables and schema modifications are organized cleanly by domain in canonical migration files `001` through `027`. Incremental deltas previously introduced in `028` through `038` have been consolidated into their respective domain modules and archived in `database/migrations/archive/incremental_028_to_038/`.

| File | Domain | Tables & Key Features |
|------|--------|-----------------------|
| `001_schemas.sql` | All schemas | 9 database schemas |
| `002_security.sql` | Identity & auth | users (credentials, registration status & steps), user_login_attempt, schema_version |
| `003_management.sql` | School structure | school, branch, academic_year, school_class, section (room_number, capacity), subject, class_subject, subject_department |
| `004_teacher.sql` | Teachers | teacher (subject_department_id, HOD linkage), teacher_subject_assignment (effective_from, effective_to) |
| `005_student.sql` | Students | student (identification_marks JSON, temporary/permanent addresses), student_guardian, exam_result, student_medical |
| `006_assessment.sql` | Assignments | assignment, assignment_status |
| `007_announcement.sql` | Announcements | announcement (venue, priority_level, DRAFT/PUBLISHED/COMPLETED status) |
| `008_timetable.sql` | Timetable | timetable, timetable_period |
| `009_homework.sql` | Homework | homework, homework_status |
| `010_attendance.sql` | Attendance | student_attendance |
| `011_leave.sql` | Leave | student_leave |
| `012_holidays.sql` | Holidays | holiday (calendar) |
| `013_grievance.sql` | Grievances | grievance (3-status), grievance_history (one-to-one lifecycle) |
| `014_library.sql` | Library | library_book (isbn, publisher, publication_year, location), library_book_copy, library_book_borrow, library_book_reservation, library_bookmark |
| `015_transport.sql` | Transport | vehicle, staff, vehicle_route, trip, trip_stop, speed_measurement, transport_assignment, transport_change_request |
| `016_finance.sql` | Finance | fee_structure_term, fee_structure_other, student_term_fee_record, student_other_fee_record, term_fee_payment_transaction, other_fee_payment_transaction |
| `017_exam.sql` | Exams (management) | exam (current_stage, stage_updated_at), exam_schedule (evaluation_start_date, evaluation_end_date), vw_exam_stage_details |
| `018_student_achievements.sql` | Achievements | student_achievement |
| `019_student_residency_and_section_class_teacher.sql` | Residency & Class Teacher | student_residency, section_class_teacher |
| `020_alumni.sql` | Alumni | alumni_profile, alumni_story |
| `021_student_exam_performance.sql` | Student Performance | student_exam_performance (backend-calculated summary metrics) |
| `022_personal_development.sql` | Personal Development | student_personality_development, student_personality_development_review |
| `023_cultural_participation.sql` | Cultural Participation | student_cultural_participation |
| `024_teacher_designation.sql` | Teachers | teacher_designation |
| `025_sports_and_grievance_department.sql` | Sports & Grievance | grievance_department, student_sport_history |
| `026_teacher_leave_and_grievance.sql` | Teacher Leave & Grievance | teacher_leave, teacher_grievance |
| `027_teacher_attendance.sql` | Teacher Attendance | teacher_attendance, teacher_punch_log |

## Historical Archive

Historical incremental scripts (`028` to `038`) and their rollbacks are archived for reference:
- Migration deltas: `database/migrations/archive/incremental_028_to_038/`
- Rollback deltas: `database/migrations/rollback/archive/incremental_028_to_038/`

## Run (local)

```bash
sqlcmd -S localhost -d ThinkigenOrg -E -i database/migrations/000_run_all.sql
```

Includes dev seed (`database/seeds/001_dev_seed.sql`) and integrity tests (`database/tests/001_schema_integrity.sql`).

## Dev admin login

- Email: `admin@thinkigen.local`
- Password: `Admin@123` (in `password_plain_dev` — hash before production)

## Auth storage

| Item | Store |
|------|-------|
| Password hash | SQL `users.password_hash` |
| Login attempt audit | SQL `user_login_attempt` (append-only; `user_id` NOT NULL) |
| Access + refresh token hashes | MongoDB `user_jwt_token` |
| Authorization | `user_type` + FastAPI domain rules (student/teacher placement) |
| Migration tracking | SQL `schema_version` |
