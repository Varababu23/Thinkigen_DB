# Entity: security_schema.users

## Purpose

Central identity and authentication master for all individuals interacting with the Thinkigen ERP (System Administrators, Principals, Staff, Teachers, Students, and Prospective Applicants).

Every user account maintains:
1. Multi-tenant credentials and login audit tracking (`email_address`, `password_hash`, `failed_login_count`, `locked_until`, `last_login_at`).
2. High-level user authorization category (`user_type` e.g. `MANAGEMENT`, `SUPER_ADMIN`, `PRINCIPAL`, `VICE_PRINCIPAL`, `TEACHER`, `STUDENT`, `FINANCE`, `TRANSPORT_MANAGER`, `TRANSPORT_STAFF`, `LIBRARIAN`).
3. User registration and onboarding lifecycle tracking (`registration_step`, `registration_status`, `registration_completed_at`).

## Primary Key

- `user_id` — `BIGINT IDENTITY(1, 1)`, clustered

## Columns

| Column | Type | Null | Default | Description / Notes |
|--------|------|------|---------|---------------------|
| user_id | BIGINT | NO | IDENTITY | Primary key |
| email_address | NVARCHAR(254) | NO | — | Unique login email |
| user_type | NVARCHAR(30) | NO | — | User role: `MANAGEMENT`, `SUPER_ADMIN`, `PRINCIPAL`, `TEACHER`, `STUDENT`, etc. |
| is_active | BIT | NO | 1 | Account active flag |
| password_hash | NVARCHAR(255) | YES | NULL | Password hash (bcrypt/argon2 in FastAPI) |
| password_plain_dev | NVARCHAR(255) | YES | NULL | Dev-only plain password (remove in production) |
| password_set_at | DATETIME2(0) | YES | NULL | Timestamp when password was last set |
| failed_login_count | INT | NO | 0 | Failed login attempt counter |
| locked_until | DATETIME2(0) | YES | NULL | Account lock expiry timestamp |
| last_login_at | DATETIME2(0) | YES | NULL | Most recent successful login timestamp |
| registration_step | NVARCHAR(30) | NO | 'APPLIED' | Current registration stage: `APPLIED`, `DOCUMENT_VERIFICATION`, `ENROLLED` |
| registration_status | NVARCHAR(30) | NO | 'IN_PROGRESS' | Registration status: `IN_PROGRESS`, `COMPLETED`, `REJECTED`, `CANCELLED` |
| registration_completed_at | DATETIME2(0) | YES | NULL | UTC timestamp when registration was completed |
| created_at | DATETIME2(0) | NO | SYSUTCDATETIME() | Account creation timestamp |
| created_by | BIGINT | YES | NULL | User who created record |
| updated_at | DATETIME2(0) | NO | SYSUTCDATETIME() | Last update timestamp |
| updated_by | BIGINT | YES | NULL | User who last updated record |
| row_version | ROWVERSION | NO | — | Concurrency token |

## Uniqueness & Constraints

- `UQ_users_email_address`: `UNIQUE (email_address)`
- `CK_users_failed_login`: `CHECK (failed_login_count >= 0)`
- `CK_users_registration_step`: `CHECK (registration_step IN (N'APPLIED', N'DOCUMENT_VERIFICATION', N'ENROLLED'))`
- `CK_users_registration_status`: `CHECK (registration_status IN (N'IN_PROGRESS', N'COMPLETED', N'REJECTED', N'CANCELLED'))`

## Indexes

- `PK_users` on `(user_id)` (Clustered)
- `UQ_users_email_address` on `(email_address)` (Unique Nonclustered)
- `IX_users_user_type_active` on `(user_type, is_active)`
- `IX_users_registration` on `(registration_status, registration_step)` INCLUDE `(user_id, email_address, user_type, registration_completed_at)`

## Registration Lifecycle State Machine

| Stage (`registration_step`) | Status (`registration_status`) | `registration_completed_at` | Meaning |
|---|---|---|---|
| `APPLIED` | `IN_PROGRESS` | `NULL` | Application submitted; documents NOT uploaded yet |
| `DOCUMENT_VERIFICATION` | `IN_PROGRESS` | `NULL` | Documents uploaded; under review by administration |
| `ENROLLED` | `COMPLETED` | `NOT NULL` (Timestamp) | Registration approved and complete; student/teacher active |
| `DOCUMENT_VERIFICATION` | `REJECTED` | `NULL` | Application rejected during verification |
| `APPLIED` | `CANCELLED` | `NULL` | Application withdrawn or cancelled |

## Relationships

- `security_schema.users` (1) ── (0..1) `teachers_schema.teacher` (via `teacher.user_id`)
- `security_schema.users` (1) ── (0..1) `student_schema.student` (via `student.user_id`)
- `security_schema.users` (1) ── (0..N) `security_schema.user_login_attempt` (via `user_login_attempt.user_id`)
- Audit references (`created_by`, `updated_by`) across all schemas point to `security_schema.users(user_id)`.
