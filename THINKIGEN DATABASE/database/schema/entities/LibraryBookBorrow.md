# Entity: library_schema.library_book_borrow

## Purpose

Student book loan — current borrows (My Borrowed Books) and history (View History).

## Key columns

| Column | Type | Notes |
|--------|------|-------|
| borrow_status | NVARCHAR(20) | `ACTIVE`, `OVERDUE`, `RETURNED`, `LOST` |
| borrowed_at | DATETIME2(0) | When borrowed (UTC) |
| due_date | DATE | Return due date (`YYYY-MM-DD`) |
| returned_at | DATETIME2(0) | When returned (UTC) |
| remarks | NVARCHAR(500) | Checkout, overdue/lost fine, or settlement remarks |
| fine_amount | DECIMAL(12,2) | Library fine amount (`>= 0.00`, default `0.00`) |
| fine_status | NVARCHAR(20) | `NONE` / `PENDING` / `PAID` / `WAIVED` |
| updated_at | DATETIME2(0) | UTC timestamp of last status/fine update |
| updated_by | BIGINT | Staff `user_id` who last updated borrow/fine status |

## Fine & Finance Integration Rules

- **Allowed Statuses for Fines:** Fines (`fine_amount > 0.00`) are enforced via `CK_library_book_borrow_fine_consistency` for `OVERDUE` or `LOST` borrows (or `RETURNED` borrows carrying a late fine). Plain `ACTIVE` loans must have `fine_amount = 0.00` and `fine_status = N'NONE'`.
- **OTHER Fee Sync (`library_schema.usp_assess_library_borrow_fine`):** Assessing, modifying, or waiving a fine atomically adjusts `finance_schema.student_fee_record.other_fee_amount`, `other_fee_balance`, `other_fee_status`, `total_fee_amount`, `total_balance_amount`, and `overall_status` for the matching `(school_id, branch_id, academic_year_id, student_id)`.
- **Payment History Sync (`finance_schema.usp_pay_student_library_fine`):** Paying a fine inserts a `PAYMENT` record into `finance_schema.fee_payment_transaction` with `fee_type = N'OTHER'`, `term_number = NULL`, and `borrow_id` linked back to `library_book_borrow`, updates `student_fee_record`, and sets `fine_status = N'PAID'`.

## UI labels (API)

- DUE IN N DAYS — from `due_date`
- OVERDUE — `due_date < today` and ACTIVE
