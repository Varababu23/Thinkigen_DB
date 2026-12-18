/* ==============================================================================
   SCRIPT: 069_add_library_borrow_fine_and_finance_sync.sql
   TARGET: Microsoft SQL Server (SSMS) / Azure SQL - Database: Thinkigen / ThinkigenOrg
   DATE:   2026-12-17

   PURPOSE:
   1. Add fine_amount and fine_status columns, constraints, and filtered index
      to library_schema.library_book_borrow (reusing existing remarks,
      updated_at, and updated_by columns — zero new tables).
   2. Add borrow_id (nullable FK to library_schema.library_book_borrow), CHECK
      constraint (borrow_id IS NULL OR fee_type = N'OTHER'), and filtered index to
      finance_schema.fee_payment_transaction for fine payment history tracking.
   3. Deploy transactional stored procedures:
      - library_schema.usp_assess_library_borrow_fine
        (assesses/updates/waives OVERDUE or LOST fines using remarks/updated_at/
        updated_by and syncs the delta into finance_schema.student_fee_record
        OTHER fee + overall totals)
      - finance_schema.usp_pay_student_library_fine
        (records a PAYMENT row in finance_schema.fee_payment_transaction with
        fee_type = OTHER and borrow_id, updates student_fee_record OTHER paid &
        totals, and marks library_book_borrow.fine_status = PAID)
   4. Assign fines on existing OVERDUE (100.00) and LOST (450.00) mock borrows
      that currently have fine_amount = 0.00 and sync them to student OTHER fees.

   IDEMPOTENCY:
   Safe to execute multiple times in SSMS without dropping tables or double-charging.
============================================================================== */

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT N'================================================================================';
PRINT N'STARTING: Add Library Borrow Fines & Finance OTHER Fee Sync';
PRINT N'Target Database: ' + DB_NAME();
PRINT N'UTC Timestamp:   ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================================';
GO

-- ============================================================================
-- BATCH 1: PRE-FLIGHT CHECKS & ADD COLUMNS
-- ============================================================================
IF OBJECT_ID(N'library_schema.library_book_borrow', N'U') IS NULL
    THROW 50001, N'Required table library_schema.library_book_borrow does not exist.', 1;

IF OBJECT_ID(N'finance_schema.student_fee_record', N'U') IS NULL
    THROW 50002, N'Required table finance_schema.student_fee_record does not exist.', 1;

IF OBJECT_ID(N'finance_schema.fee_payment_transaction', N'U') IS NULL
    THROW 50003, N'Required table finance_schema.fee_payment_transaction does not exist.', 1;

-- Clean up extra fine audit columns/constraints if an earlier draft was executed in SSMS
IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_remarks') IS NOT NULL
BEGIN
    EXEC sp_executesql N'
        UPDATE library_schema.library_book_borrow
        SET remarks = COALESCE(remarks, fine_remarks)
        WHERE fine_remarks IS NOT NULL
          AND (remarks IS NULL OR LTRIM(RTRIM(remarks)) = N'''');';
END;

IF EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_library_book_borrow_fine_assessed_by'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        DROP CONSTRAINT FK_library_book_borrow_fine_assessed_by;
    PRINT N'Dropped FK_library_book_borrow_fine_assessed_by.';
END;

IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_borrow_fine_consistency'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
      AND (
          OBJECT_DEFINITION(object_id) LIKE N'%fine_assessed_at%'
          OR OBJECT_DEFINITION(object_id) LIKE N'%fine_assessed_by%'
      )
)
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        DROP CONSTRAINT CK_library_book_borrow_fine_consistency;
    PRINT N'Dropped legacy CK_library_book_borrow_fine_consistency referencing fine_assessed_at/by.';
END;

IF EXISTS (
    SELECT 1
    FROM sys.indexes AS i
    INNER JOIN sys.index_columns AS ic
        ON ic.object_id = i.object_id AND ic.index_id = i.index_id
    INNER JOIN sys.columns AS c
        ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE i.object_id = OBJECT_ID(N'library_schema.library_book_borrow')
      AND i.name = N'IX_library_book_borrow_fine_status'
      AND c.name = N'fine_assessed_at'
)
BEGIN
    DROP INDEX IX_library_book_borrow_fine_status ON library_schema.library_book_borrow;
    PRINT N'Dropped legacy IX_library_book_borrow_fine_status referencing fine_assessed_at.';
END;

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_remarks') IS NOT NULL
BEGIN
    EXEC(N'ALTER TABLE library_schema.library_book_borrow DROP COLUMN fine_remarks;');
    PRINT N'Dropped unnecessary column library_schema.library_book_borrow.fine_remarks.';
END;

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_assessed_at') IS NOT NULL
BEGIN
    EXEC(N'ALTER TABLE library_schema.library_book_borrow DROP COLUMN fine_assessed_at;');
    PRINT N'Dropped unnecessary column library_schema.library_book_borrow.fine_assessed_at.';
END;

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_assessed_by') IS NOT NULL
BEGIN
    EXEC(N'ALTER TABLE library_schema.library_book_borrow DROP COLUMN fine_assessed_by;');
    PRINT N'Dropped unnecessary column library_schema.library_book_borrow.fine_assessed_by.';
END;

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_amount') IS NULL
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        ADD fine_amount DECIMAL(12,2) NOT NULL
            CONSTRAINT DF_library_book_borrow_fine_amount DEFAULT (0.00);
    PRINT N'Added column library_schema.library_book_borrow.fine_amount.';
END;

IF COL_LENGTH(N'library_schema.library_book_borrow', N'fine_status') IS NULL
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        ADD fine_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_library_book_borrow_fine_status DEFAULT (N'NONE');
    PRINT N'Added column library_schema.library_book_borrow.fine_status.';
END;

IF COL_LENGTH(N'finance_schema.fee_payment_transaction', N'borrow_id') IS NULL
BEGIN
    ALTER TABLE finance_schema.fee_payment_transaction
        ADD borrow_id BIGINT NULL;
    PRINT N'Added column finance_schema.fee_payment_transaction.borrow_id.';
END;
GO

-- ============================================================================
-- BATCH 2: ADD CONSTRAINTS, FOREIGN KEYS & INDEXES
-- ============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_borrow_fine_amount'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        WITH CHECK ADD CONSTRAINT CK_library_book_borrow_fine_amount
        CHECK (fine_amount >= 0.00);
    PRINT N'Added CK_library_book_borrow_fine_amount.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_borrow_fine_status'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        WITH CHECK ADD CONSTRAINT CK_library_book_borrow_fine_status
        CHECK (fine_status IN (N'NONE', N'PENDING', N'PAID', N'WAIVED'));
    PRINT N'Added CK_library_book_borrow_fine_status.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_library_book_borrow_fine_consistency'
      AND parent_object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
BEGIN
    ALTER TABLE library_schema.library_book_borrow
        WITH CHECK ADD CONSTRAINT CK_library_book_borrow_fine_consistency
        CHECK (
            (fine_amount = 0.00 AND fine_status = N'NONE')
            OR
            (
                fine_amount > 0.00
                AND fine_status IN (N'PENDING', N'PAID', N'WAIVED')
                AND borrow_status IN (N'OVERDUE', N'LOST', N'RETURNED')
            )
        );
    PRINT N'Added CK_library_book_borrow_fine_consistency.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_library_book_borrow_fine_status'
      AND object_id = OBJECT_ID(N'library_schema.library_book_borrow')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_library_book_borrow_fine_status
        ON library_schema.library_book_borrow (school_id, branch_id, academic_year_id, student_id, fine_status)
        INCLUDE (borrow_status, fine_amount, book_id, book_copy_id, updated_at)
        WHERE fine_amount > 0.00;
    PRINT N'Created IX_library_book_borrow_fine_status.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_fee_payment_transaction_library_borrow'
      AND parent_object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    ALTER TABLE finance_schema.fee_payment_transaction
        WITH CHECK ADD CONSTRAINT CK_fee_payment_transaction_library_borrow
        CHECK (borrow_id IS NULL OR fee_type = N'OTHER');
    PRINT N'Added CK_fee_payment_transaction_library_borrow.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_fee_payment_transaction_library_borrow'
      AND parent_object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    ALTER TABLE finance_schema.fee_payment_transaction
        ADD CONSTRAINT FK_fee_payment_transaction_library_borrow
        FOREIGN KEY (borrow_id) REFERENCES library_schema.library_book_borrow (borrow_id);
    PRINT N'Added FK_fee_payment_transaction_library_borrow.';
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_borrow_id'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_borrow_id
        ON finance_schema.fee_payment_transaction (borrow_id, status)
        WHERE borrow_id IS NOT NULL;
    PRINT N'Created IX_fee_payment_transaction_borrow_id.';
END;
GO

-- ============================================================================
-- BATCH 3: STORED PROCEDURE — ASSESS / UPDATE / WAIVE FINE & SYNC OTHER FEE
-- ============================================================================
CREATE OR ALTER PROCEDURE library_schema.usp_assess_library_borrow_fine
    @borrow_id      BIGINT,
    @borrow_status  NVARCHAR(20),
    @fine_amount    DECIMAL(12,2),
    @remarks        NVARCHAR(500) = NULL,
    @updated_by     BIGINT,
    @waive_fine     BIT = 0,
    @returned_to    BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @borrow_status NOT IN (N'OVERDUE', N'LOST', N'RETURNED')
        THROW 51001, N'Fines may only be assessed or updated for OVERDUE, LOST, or RETURNED borrows.', 1;

    IF @fine_amount < 0.00
        THROW 51002, N'fine_amount must be greater than or equal to 0.00.', 1;

    BEGIN TRANSACTION;

    DECLARE
        @school_id          BIGINT,
        @branch_id          BIGINT,
        @academic_year_id   BIGINT,
        @student_id         BIGINT,
        @book_id            BIGINT,
        @book_copy_id       BIGINT,
        @cur_borrow_status  NVARCHAR(20),
        @cur_fine_amount    DECIMAL(12,2),
        @cur_fine_status    NVARCHAR(20);

    SELECT
        @school_id         = bb.school_id,
        @branch_id         = bb.branch_id,
        @academic_year_id  = bb.academic_year_id,
        @student_id        = bb.student_id,
        @book_id           = bb.book_id,
        @book_copy_id      = bb.book_copy_id,
        @cur_borrow_status = bb.borrow_status,
        @cur_fine_amount   = bb.fine_amount,
        @cur_fine_status   = bb.fine_status
    FROM library_schema.library_book_borrow AS bb WITH (UPDLOCK, HOLDLOCK)
    WHERE bb.borrow_id = @borrow_id;

    IF @school_id IS NULL
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51003, N'library_book_borrow record not found.', 1;
    END;

    IF @cur_fine_status = N'PAID' AND (@fine_amount <> @cur_fine_amount OR @waive_fine = 1)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51004, N'Cannot modify or waive an already PAID library fine.', 1;
    END;

    DECLARE @old_charge DECIMAL(12,2) = CASE
        WHEN @cur_fine_status IN (N'PENDING', N'PAID') THEN @cur_fine_amount
        ELSE CAST(0.00 AS DECIMAL(12,2))
    END;

    DECLARE @target_fine_amount DECIMAL(12,2);
    DECLARE @target_fine_status NVARCHAR(20);
    DECLARE @new_charge DECIMAL(12,2);

    IF @waive_fine = 1
    BEGIN
        SET @target_fine_amount = CASE WHEN @fine_amount > 0.00 THEN @fine_amount ELSE @cur_fine_amount END;
        IF @target_fine_amount <= 0.00
        BEGIN
            ROLLBACK TRANSACTION;
            THROW 51005, N'Cannot waive a zero library fine.', 1;
        END;
        SET @target_fine_status = N'WAIVED';
        SET @new_charge = CAST(0.00 AS DECIMAL(12,2));
    END
    ELSE IF @fine_amount = 0.00
    BEGIN
        SET @target_fine_amount = CAST(0.00 AS DECIMAL(12,2));
        SET @target_fine_status = N'NONE';
        SET @new_charge = CAST(0.00 AS DECIMAL(12,2));
    END
    ELSE
    BEGIN
        SET @target_fine_amount = @fine_amount;
        SET @target_fine_status = CASE WHEN @cur_fine_status = N'PAID' THEN N'PAID' ELSE N'PENDING' END;
        SET @new_charge = @fine_amount;
    END;

    DECLARE @charge_delta DECIMAL(12,2) = @new_charge - @old_charge;

    UPDATE library_schema.library_book_borrow
    SET
        borrow_status    = @borrow_status,
        returned_at      = CASE WHEN @borrow_status = N'RETURNED' THEN COALESCE(returned_at, SYSUTCDATETIME()) ELSE NULL END,
        returned_to      = CASE WHEN @borrow_status = N'RETURNED' THEN COALESCE(returned_to, @returned_to, @updated_by) ELSE NULL END,
        fine_amount      = @target_fine_amount,
        fine_status      = @target_fine_status,
        remarks          = COALESCE(@remarks, remarks),
        updated_at       = SYSUTCDATETIME(),
        updated_by       = @updated_by
    WHERE borrow_id = @borrow_id;

    DECLARE @old_copy_status NVARCHAR(20);
    DECLARE @new_copy_status NVARCHAR(20) = CASE
        WHEN @borrow_status = N'OVERDUE'  THEN N'OVERDUE'
        WHEN @borrow_status = N'LOST'     THEN N'LOST'
        ELSE N'AVAILABLE'
    END;

    SELECT @old_copy_status = bc.copy_status
    FROM library_schema.library_book_copy AS bc WITH (UPDLOCK, HOLDLOCK)
    WHERE bc.book_copy_id = @book_copy_id;

    IF @old_copy_status IS NOT NULL AND @old_copy_status <> @new_copy_status
    BEGIN
        UPDATE library_schema.library_book_copy
        SET
            copy_status = @new_copy_status,
            updated_at  = SYSUTCDATETIME(),
            updated_by  = @updated_by
        WHERE book_copy_id = @book_copy_id;

        UPDATE b
        SET
            b.available_copies = ISNULL((
                SELECT COUNT(*)
                FROM library_schema.library_book_copy AS c
                WHERE c.book_id = b.book_id
                  AND c.is_active = 1
                  AND c.copy_status = N'AVAILABLE'
            ), 0),
            b.updated_at = SYSUTCDATETIME(),
            b.updated_by = @updated_by
        FROM library_schema.library_book AS b
        WHERE b.book_id = @book_id;
    END;

    IF @charge_delta <> 0.00
    BEGIN
        DECLARE
            @student_fee_record_id BIGINT,
            @other_fee_amount      DECIMAL(12,2),
            @other_fee_paid        DECIMAL(12,2),
            @term1_total_amount    DECIMAL(12,2),
            @term2_total_amount    DECIMAL(12,2),
            @term3_total_amount    DECIMAL(12,2),
            @scholarship_amount    DECIMAL(12,2),
            @total_paid_amount     DECIMAL(12,2);

        SELECT
            @student_fee_record_id = sfr.student_fee_record_id,
            @other_fee_amount      = sfr.other_fee_amount,
            @other_fee_paid        = sfr.other_fee_paid,
            @term1_total_amount    = sfr.term1_total_amount,
            @term2_total_amount    = sfr.term2_total_amount,
            @term3_total_amount    = sfr.term3_total_amount,
            @scholarship_amount    = sfr.scholarship_amount,
            @total_paid_amount     = sfr.total_paid_amount
        FROM finance_schema.student_fee_record AS sfr WITH (UPDLOCK, HOLDLOCK)
        WHERE sfr.school_id = @school_id
          AND sfr.branch_id = @branch_id
          AND sfr.academic_year_id = @academic_year_id
          AND sfr.student_id = @student_id;

        IF @student_fee_record_id IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            THROW 51006, N'No finance_schema.student_fee_record exists for the student in this school, branch, and academic year.', 1;
        END;

        DECLARE @new_other_amount DECIMAL(12,2) = @other_fee_amount + @charge_delta;
        IF @new_other_amount < @other_fee_paid
        BEGIN
            ROLLBACK TRANSACTION;
            THROW 51007, N'Cannot reduce OTHER fee below already paid amount.', 1;
        END;

        DECLARE @new_other_balance DECIMAL(12,2) = @new_other_amount - @other_fee_paid;
        DECLARE @new_other_status NVARCHAR(20) = CASE
            WHEN @new_other_amount = 0.00 AND @other_fee_paid = 0.00 THEN N'NOT_APPLICABLE'
            WHEN @other_fee_paid = 0.00 THEN N'PENDING'
            WHEN @other_fee_paid < @new_other_amount THEN N'PARTIAL'
            ELSE N'PAID'
        END;

        DECLARE @new_total_fee DECIMAL(12,2) = (@term1_total_amount + @term2_total_amount + @term3_total_amount + @new_other_amount) - @scholarship_amount;
        DECLARE @new_total_balance DECIMAL(12,2) = @new_total_fee - @total_paid_amount;
        DECLARE @new_overall_status NVARCHAR(20) = CASE
            WHEN @new_total_fee = 0.00 AND @total_paid_amount = 0.00 THEN N'PAID'
            WHEN @total_paid_amount = 0.00 THEN N'PENDING'
            WHEN @total_paid_amount >= @new_total_fee THEN N'PAID'
            ELSE N'PARTIAL'
        END;

        UPDATE finance_schema.student_fee_record
        SET
            other_fee_amount     = @new_other_amount,
            other_fee_balance    = @new_other_balance,
            other_fee_status     = @new_other_status,
            total_fee_amount     = @new_total_fee,
            total_balance_amount = @new_total_balance,
            overall_status       = @new_overall_status,
            updated_at           = SYSUTCDATETIME(),
            updated_by           = @updated_by
        WHERE student_fee_record_id = @student_fee_record_id;
    END;

    COMMIT TRANSACTION;
END;
GO

-- ============================================================================
-- BATCH 4: STORED PROCEDURE — PAY FINE -> PAYMENT HISTORY + FEE RECORD SYNC
-- ============================================================================
CREATE OR ALTER PROCEDURE finance_schema.usp_pay_student_library_fine
    @borrow_id                        BIGINT,
    @payment_method                   NVARCHAR(20),
    @collected_by                     BIGINT,
    @amount                           DECIMAL(12,2) = NULL,
    @payment_gateway                  NVARCHAR(50) = NULL,
    @gateway_transaction_id           NVARCHAR(100) = NULL,
    @transaction_reference            NVARCHAR(100) = NULL,
    @receipt_number                   NVARCHAR(20) = NULL,
    @remarks                          NVARCHAR(500) = NULL,
    @new_fee_payment_transaction_id   BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @payment_method NOT IN (N'CASH', N'CARD', N'UPI', N'BANK_TRANSFER', N'CHEQUE', N'ONLINE')
        THROW 51010, N'Invalid payment_method.', 1;

    BEGIN TRANSACTION;

    DECLARE
        @school_id        BIGINT,
        @branch_id        BIGINT,
        @academic_year_id BIGINT,
        @student_id       BIGINT,
        @borrow_status    NVARCHAR(20),
        @fine_amount      DECIMAL(12,2),
        @fine_status      NVARCHAR(20);

    SELECT
        @school_id        = bb.school_id,
        @branch_id        = bb.branch_id,
        @academic_year_id = bb.academic_year_id,
        @student_id       = bb.student_id,
        @borrow_status    = bb.borrow_status,
        @fine_amount      = bb.fine_amount,
        @fine_status      = bb.fine_status
    FROM library_schema.library_book_borrow AS bb WITH (UPDLOCK, HOLDLOCK)
    WHERE bb.borrow_id = @borrow_id;

    IF @school_id IS NULL
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51011, N'library_book_borrow record not found.', 1;
    END;

    IF @fine_status <> N'PENDING' OR @fine_amount <= 0.00
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51012, N'Only library borrows with a positive PENDING fine can be settled.', 1;
    END;

    DECLARE @pay_amount DECIMAL(12,2) = COALESCE(@amount, @fine_amount);
    IF @pay_amount <> @fine_amount
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51013, N'Payment amount must match the assessed fine_amount to settle this fine.', 1;
    END;

    DECLARE
        @student_fee_record_id BIGINT,
        @class_id              BIGINT,
        @section_id            BIGINT,
        @other_fee_amount      DECIMAL(12,2),
        @other_fee_paid        DECIMAL(12,2),
        @other_fee_balance     DECIMAL(12,2),
        @total_fee_amount      DECIMAL(12,2),
        @total_paid_amount     DECIMAL(12,2);

    SELECT
        @student_fee_record_id = sfr.student_fee_record_id,
        @class_id              = sfr.class_id,
        @section_id            = sfr.section_id,
        @other_fee_amount      = sfr.other_fee_amount,
        @other_fee_paid        = sfr.other_fee_paid,
        @other_fee_balance     = sfr.other_fee_balance,
        @total_fee_amount      = sfr.total_fee_amount,
        @total_paid_amount     = sfr.total_paid_amount
    FROM finance_schema.student_fee_record AS sfr WITH (UPDLOCK, HOLDLOCK)
    WHERE sfr.school_id = @school_id
      AND sfr.branch_id = @branch_id
      AND sfr.academic_year_id = @academic_year_id
      AND sfr.student_id = @student_id;

    IF @student_fee_record_id IS NULL
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51014, N'Matching finance_schema.student_fee_record not found.', 1;
    END;

    IF @other_fee_balance < @pay_amount
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51015, N'student_fee_record.other_fee_balance is smaller than the library fine amount.', 1;
    END;

    IF @receipt_number IS NULL
    BEGIN
        DECLARE @year_str NCHAR(4) = CAST(YEAR(SYSUTCDATETIME()) AS NCHAR(4));
        DECLARE @next_seq INT;

        SELECT @next_seq = ISNULL(MAX(TRY_CAST(RIGHT(fpt.receipt_number, 6) AS INT)), 0) + 1
        FROM finance_schema.fee_payment_transaction AS fpt WITH (UPDLOCK, HOLDLOCK)
        WHERE fpt.receipt_number LIKE CONCAT(N'FEE-', @year_str, N'-%');

        SET @receipt_number = CONCAT(N'FEE-', @year_str, N'-', RIGHT(CONCAT(N'000000', CAST(@next_seq AS NVARCHAR(10))), 6));
    END;

    DECLARE @final_remarks NVARCHAR(500) = COALESCE(
        @remarks,
        CONCAT(N'Library fine payment for borrow #', CAST(@borrow_id AS NVARCHAR(20)), N' (', @borrow_status, N')')
    );

    INSERT INTO finance_schema.fee_payment_transaction
    (
        student_fee_record_id, school_id, branch_id, academic_year_id,
        student_id, class_id, section_id,
        fee_type, term_number, transaction_type, status,
        amount, receipt_number, payment_method,
        payment_gateway, gateway_transaction_id, transaction_reference,
        parent_transaction_id, borrow_id, remarks, paid_at, created_by
    )
    VALUES
    (
        @student_fee_record_id, @school_id, @branch_id, @academic_year_id,
        @student_id, @class_id, @section_id,
        N'OTHER', NULL, N'PAYMENT', N'SUCCESS',
        @pay_amount, @receipt_number, @payment_method,
        @payment_gateway, @gateway_transaction_id, @transaction_reference,
        NULL, @borrow_id, @final_remarks, SYSUTCDATETIME(), @collected_by
    );

    SET @new_fee_payment_transaction_id = SCOPE_IDENTITY();

    DECLARE @new_other_paid DECIMAL(12,2) = @other_fee_paid + @pay_amount;
    DECLARE @new_other_balance DECIMAL(12,2) = @other_fee_amount - @new_other_paid;
    DECLARE @new_other_status NVARCHAR(20) = CASE
        WHEN @new_other_paid < @other_fee_amount THEN N'PARTIAL'
        ELSE N'PAID'
    END;

    DECLARE @new_total_paid DECIMAL(12,2) = @total_paid_amount + @pay_amount;
    DECLARE @new_total_balance DECIMAL(12,2) = @total_fee_amount - @new_total_paid;
    DECLARE @new_overall_status NVARCHAR(20) = CASE
        WHEN @new_total_paid >= @total_fee_amount THEN N'PAID'
        ELSE N'PARTIAL'
    END;

    UPDATE finance_schema.student_fee_record
    SET
        other_fee_paid       = @new_other_paid,
        other_fee_balance    = @new_other_balance,
        other_fee_status     = @new_other_status,
        total_paid_amount    = @new_total_paid,
        total_balance_amount = @new_total_balance,
        overall_status       = @new_overall_status,
        updated_at           = SYSUTCDATETIME(),
        updated_by           = @collected_by
    WHERE student_fee_record_id = @student_fee_record_id;

    UPDATE library_schema.library_book_borrow
    SET
        fine_status  = N'PAID',
        remarks      = COALESCE(@remarks, remarks),
        updated_at   = SYSUTCDATETIME(),
        updated_by   = @collected_by
    WHERE borrow_id = @borrow_id;

    COMMIT TRANSACTION;
END;
GO

-- ============================================================================
-- BATCH 5: UPDATE EXISTING OVERDUE & LOST MOCK BORROWS & SYNC STUDENT OTHER FEE
-- ============================================================================
BEGIN TRANSACTION;

DECLARE @AssessedFines TABLE (
    borrow_id         BIGINT NOT NULL,
    school_id         BIGINT NOT NULL,
    branch_id         BIGINT NOT NULL,
    academic_year_id  BIGINT NOT NULL,
    student_id        BIGINT NOT NULL,
    borrow_status     NVARCHAR(20) NOT NULL,
    fine_amount       DECIMAL(12,2) NOT NULL
);

INSERT INTO @AssessedFines (borrow_id, school_id, branch_id, academic_year_id, student_id, borrow_status, fine_amount)
SELECT
    bb.borrow_id,
    bb.school_id,
    bb.branch_id,
    bb.academic_year_id,
    bb.student_id,
    bb.borrow_status,
    CASE
        WHEN bb.borrow_status = N'LOST' THEN CAST(450.00 AS DECIMAL(12,2))
        ELSE CAST(100.00 AS DECIMAL(12,2))
    END
FROM library_schema.library_book_borrow AS bb WITH (UPDLOCK, HOLDLOCK)
WHERE bb.borrow_status IN (N'OVERDUE', N'LOST')
  AND bb.fine_amount = 0.00
  AND bb.fine_status = N'NONE';

IF EXISTS (SELECT 1 FROM @AssessedFines)
BEGIN
    UPDATE bb
    SET
        bb.fine_amount = af.fine_amount,
        bb.fine_status = N'PENDING',
        bb.remarks     = CASE
            WHEN af.borrow_status = N'LOST'
                THEN CASE
                    WHEN bb.remarks IS NULL OR LTRIM(RTRIM(bb.remarks)) = N''
                        THEN N'Lost book replacement fine assessed and added to OTHER fee.'
                    ELSE LEFT(CONCAT(bb.remarks, N' | Lost book fine: 450.00'), 500)
                END
            ELSE CASE
                WHEN bb.remarks IS NULL OR LTRIM(RTRIM(bb.remarks)) = N''
                    THEN N'Overdue book return fine assessed and added to OTHER fee.'
                ELSE LEFT(CONCAT(bb.remarks, N' | Overdue fine: 100.00'), 500)
            END
        END,
        bb.updated_at  = SYSUTCDATETIME(),
        bb.updated_by  = COALESCE(bb.updated_by, bb.issued_by)
    FROM library_schema.library_book_borrow AS bb
    INNER JOIN @AssessedFines AS af
        ON af.borrow_id = bb.borrow_id;

    DECLARE @FinedCount INT = @@ROWCOUNT;
    PRINT N'Updated ' + CAST(@FinedCount AS NVARCHAR(20)) + N' OVERDUE/LOST mock borrow row(s) with PENDING fines.';

    ;WITH StudentFineDelta AS (
        SELECT
            school_id,
            branch_id,
            academic_year_id,
            student_id,
            SUM(fine_amount) AS added_fine
        FROM @AssessedFines
        GROUP BY school_id, branch_id, academic_year_id, student_id
    )
    UPDATE sfr
    SET
        sfr.other_fee_amount     = sfr.other_fee_amount + sfd.added_fine,
        sfr.other_fee_balance    = (sfr.other_fee_amount + sfd.added_fine) - sfr.other_fee_paid,
        sfr.other_fee_status     = CASE
            WHEN sfr.other_fee_paid = 0.00 THEN N'PENDING'
            WHEN sfr.other_fee_paid < (sfr.other_fee_amount + sfd.added_fine) THEN N'PARTIAL'
            ELSE N'PAID'
        END,
        sfr.total_fee_amount     = (sfr.term1_total_amount + sfr.term2_total_amount + sfr.term3_total_amount + (sfr.other_fee_amount + sfd.added_fine)) - sfr.scholarship_amount,
        sfr.total_balance_amount = ((sfr.term1_total_amount + sfr.term2_total_amount + sfr.term3_total_amount + (sfr.other_fee_amount + sfd.added_fine)) - sfr.scholarship_amount) - sfr.total_paid_amount,
        sfr.overall_status       = CASE
            WHEN sfr.total_paid_amount = 0.00 THEN N'PENDING'
            WHEN sfr.total_paid_amount >= ((sfr.term1_total_amount + sfr.term2_total_amount + sfr.term3_total_amount + (sfr.other_fee_amount + sfd.added_fine)) - sfr.scholarship_amount) THEN N'PAID'
            ELSE N'PARTIAL'
        END,
        sfr.updated_at           = SYSUTCDATETIME()
    FROM finance_schema.student_fee_record AS sfr
    INNER JOIN StudentFineDelta AS sfd
        ON sfd.school_id = sfr.school_id
       AND sfd.branch_id = sfr.branch_id
       AND sfd.academic_year_id = sfr.academic_year_id
       AND sfd.student_id = sfr.student_id;

    DECLARE @SyncedFeeCount INT = @@ROWCOUNT;
    PRINT N'Synchronized OTHER fee totals on ' + CAST(@SyncedFeeCount AS NVARCHAR(20)) + N' student_fee_record row(s).';
END
ELSE
BEGIN
    PRINT N'No un-fined OVERDUE or LOST borrow rows remaining to update.';
END;

COMMIT TRANSACTION;
GO

-- ============================================================================
-- BATCH 6: VERIFICATION SUMMARY
-- ============================================================================
SELECT
    bb.borrow_id,
    bb.student_id,
    bb.borrow_status,
    bb.fine_amount,
    bb.fine_status,
    bb.remarks,
    bb.updated_at,
    bb.updated_by,
    sfr.other_fee_amount,
    sfr.other_fee_paid,
    sfr.other_fee_balance,
    sfr.other_fee_status
FROM library_schema.library_book_borrow AS bb
LEFT JOIN finance_schema.student_fee_record AS sfr
    ON sfr.school_id = bb.school_id
   AND sfr.branch_id = bb.branch_id
   AND sfr.academic_year_id = bb.academic_year_id
   AND sfr.student_id = bb.student_id
WHERE bb.borrow_status IN (N'OVERDUE', N'LOST')
   OR bb.fine_amount > 0.00
ORDER BY bb.borrow_id;
GO
