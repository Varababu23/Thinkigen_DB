/* Module migration: 016_finance.sql */
/*
    ================================================================================
    THINKIGEN FINANCE DATABASE — MASTER SCHEMA
    ================================================================================

    MIGRATION STRATEGY:
    - Target Environment: SQL Server 2022+ / Azure SQL Database.
    - Scope: Institutional Finance Module (3-table authoritative architecture).
    - Data-Safety Strategy:
        1. Safely cleans up the deprecated 6-table / category-based finance models.
        2. Drops superseded draft objects containing legacy columns (e.g., net_amount, student_type).
        3. Deploys tables, constraints, composite scope keys, and operational indexes
           in dependency-safe order (Master -> Student Record -> Transactions).
        4. Completely idempotent for subsequent safe executions.

    APPROVED ARCHITECTURE (EXACTLY THREE TABLES):
      1. finance_schema.fee_structure_term       Class-level annual fee master & term due dates
      2. finance_schema.student_fee_record       Frozen annual financial state per student
      3. finance_schema.fee_payment_transaction  Unified immutable payment & refund transaction history

    CRITICAL BUSINESS RULES IMPLEMENTED:
      - Unified Residency: term1/2/3 residency_* fields snapshot hostel charges for HOSTELLER,
        transport charges for DAY_SCHOLAR with active transport, or 0 for DAY_SCHOLAR without transport.
      - Single Scholarship: Exactly one scholarship_amount column; subtracted from overall total_fee_amount.
      - Zero Net Amount: No column containing net_amount anywhere in the schema.
      - Transaction Types: PAYMENT and REFUND only (NO scholarship transaction type).
      - Controlled Statuses: PENDING / PARTIAL / PAID (+ NOT_APPLICABLE for non-applicable components).
      - Composite Scope Enforcement: Prevents cross-school, cross-branch, cross-year, or cross-class data drift.
      - Refund Lineage: Refund transactions must reference a valid parent payment.
      - Concurrency & Audit: Full rowversion and auditable created/updated fields on all tables.

    Rollback Order:
      DROP TABLE IF EXISTS finance_schema.fee_payment_transaction;
      DROP TABLE IF EXISTS finance_schema.student_fee_record;
      DROP TABLE IF EXISTS finance_schema.fee_structure_term;
    ================================================================================
*/

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* -------------------------------------------------------------------------- */
/* 1. SCHEMA CREATION                                                         */
/* -------------------------------------------------------------------------- */

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'finance_schema')
    EXEC(N'CREATE SCHEMA finance_schema AUTHORIZATION dbo;');
GO

/* -------------------------------------------------------------------------- */
/* 2. SUPERSEDED OBJECT CLEANUP                                               */
/* -------------------------------------------------------------------------- */

/* Remove legacy six-table architecture objects if they exist */
IF OBJECT_ID(N'finance_schema.other_fee_payment_transaction', N'U') IS NOT NULL DROP TABLE finance_schema.other_fee_payment_transaction;
IF OBJECT_ID(N'finance_schema.term_fee_payment_transaction', N'U') IS NOT NULL DROP TABLE finance_schema.term_fee_payment_transaction;
IF OBJECT_ID(N'finance_schema.student_other_fee_record', N'U') IS NOT NULL DROP TABLE finance_schema.student_other_fee_record;
IF OBJECT_ID(N'finance_schema.student_term_fee_record', N'U') IS NOT NULL DROP TABLE finance_schema.student_term_fee_record;
IF OBJECT_ID(N'finance_schema.fee_structure_other', N'U') IS NOT NULL DROP TABLE finance_schema.fee_structure_other;

/* Remove superseded fee_structure_term if legacy category column exists */
IF COL_LENGTH(N'finance_schema.fee_structure_term', N'fee_category_code') IS NOT NULL
    DROP TABLE finance_schema.fee_structure_term;

/* Remove superseded student_fee_record and transactions if legacy forbidden columns exist */
IF COL_LENGTH(N'finance_schema.student_fee_record', N'total_net_amount') IS NOT NULL
    OR COL_LENGTH(N'finance_schema.student_fee_record', N'student_type') IS NOT NULL
BEGIN
    IF OBJECT_ID(N'finance_schema.fee_payment_transaction', N'U') IS NOT NULL
        DROP TABLE finance_schema.fee_payment_transaction;
    DROP TABLE finance_schema.student_fee_record;
END;

/* Align fee_payment_transaction column name to 'status' if previously deployed with 'transaction_status' */
IF COL_LENGTH(N'finance_schema.fee_payment_transaction', N'transaction_status') IS NOT NULL
   AND COL_LENGTH(N'finance_schema.fee_payment_transaction', N'status') IS NULL
BEGIN
    -- 1. Drop CHECK constraint that references transaction_status
    IF OBJECT_ID(N'finance_schema.CK_fee_payment_transaction_status', N'C') IS NOT NULL
        ALTER TABLE finance_schema.fee_payment_transaction DROP CONSTRAINT CK_fee_payment_transaction_status;

    -- 2. Drop DEFAULT constraint that references transaction_status if present
    DECLARE @df_sql NVARCHAR(500);
    SELECT @df_sql = N'ALTER TABLE finance_schema.fee_payment_transaction DROP CONSTRAINT ' + QUOTENAME(d.name) + N';'
    FROM sys.default_constraints d 
    JOIN sys.columns c ON c.object_id = d.parent_object_id AND c.column_id = d.parent_column_id
    WHERE d.parent_object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
      AND c.name = N'transaction_status';

    IF @df_sql IS NOT NULL
        EXEC sp_executesql @df_sql;

    -- 3. Rename the column to 'status'
    EXEC sp_rename N'finance_schema.fee_payment_transaction.transaction_status', N'status', N'COLUMN';

    -- 4. Re-create DEFAULT and CHECK constraints on 'status' via dynamic SQL (avoids compile-time binding error Msg 207)
    EXEC(N'ALTER TABLE finance_schema.fee_payment_transaction ADD CONSTRAINT DF_fee_payment_transaction_status DEFAULT (N''SUCCESS'') FOR status;');
    EXEC(N'ALTER TABLE finance_schema.fee_payment_transaction ADD CONSTRAINT CK_fee_payment_transaction_status CHECK (status IN (N''PENDING'', N''SUCCESS'', N''FAILED'', N''CANCELLED''));');
END;
GO

/* -------------------------------------------------------------------------- */
/* 3. TABLE 1: finance_schema.fee_structure_term                              */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'finance_schema.fee_structure_term', N'U') IS NULL
BEGIN
    CREATE TABLE finance_schema.fee_structure_term
    (
        fee_structure_term_id BIGINT IDENTITY(1,1) NOT NULL,
        school_id             BIGINT NOT NULL,
        branch_id             BIGINT NOT NULL,
        academic_year_id      BIGINT NOT NULL,
        class_id              BIGINT NOT NULL,
        total_amount          DECIMAL(12,2) NOT NULL,
        term1_amount          DECIMAL(12,2) NOT NULL,
        term1_due_date        DATE NOT NULL,
        term2_amount          DECIMAL(12,2) NOT NULL,
        term2_due_date        DATE NOT NULL,
        term3_amount          DECIMAL(12,2) NOT NULL,
        term3_due_date        DATE NOT NULL,
        status                NVARCHAR(20) NOT NULL CONSTRAINT DF_fee_structure_term_status DEFAULT (N'DRAFT'),
        is_active             BIT NOT NULL CONSTRAINT DF_fee_structure_term_is_active DEFAULT (1),
        created_at            DATETIME2(0) NOT NULL CONSTRAINT DF_fee_structure_term_created_at DEFAULT (SYSUTCDATETIME()),
        created_by            BIGINT NOT NULL,
        updated_at            DATETIME2(0) NULL,
        updated_by            BIGINT NULL,
        row_version           ROWVERSION NOT NULL,

        CONSTRAINT PK_fee_structure_term PRIMARY KEY CLUSTERED (fee_structure_term_id),
        CONSTRAINT UQ_fee_structure_term_scope UNIQUE NONCLUSTERED (fee_structure_term_id, school_id, branch_id, academic_year_id, class_id),

        /* Financial value integrity */
        CONSTRAINT CK_fee_structure_term_amounts CHECK (
            total_amount >= 0 AND term1_amount >= 0 AND term2_amount >= 0 AND term3_amount >= 0
            AND total_amount = term1_amount + term2_amount + term3_amount
        ),
        CONSTRAINT CK_fee_structure_term_status CHECK (status IN (N'DRAFT', N'ACTIVE', N'INACTIVE')),
        CONSTRAINT CK_fee_structure_term_due_dates CHECK (term2_due_date >= term1_due_date AND term3_due_date >= term2_due_date),

        /* Institutional Master Relationships */
        CONSTRAINT FK_fee_structure_term_school FOREIGN KEY (school_id)
            REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_fee_structure_term_branch_scope FOREIGN KEY (school_id, branch_id)
            REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_fee_structure_term_year_scope FOREIGN KEY (school_id, academic_year_id)
            REFERENCES management_schema.academic_year (school_id, academic_year_id),
        CONSTRAINT FK_fee_structure_term_class_scope FOREIGN KEY (school_id, class_id)
            REFERENCES management_schema.school_class (school_id, class_id),
        CONSTRAINT FK_fee_structure_term_created_by FOREIGN KEY (created_by)
            REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_fee_structure_term_updated_by FOREIGN KEY (updated_by)
            REFERENCES security_schema.users (user_id)
    );
END;
GO

/* -------------------------------------------------------------------------- */
/* 4. TABLE 2: finance_schema.student_fee_record                              */
/* -------------------------------------------------------------------------- */

/* 4A. MIGRATION OF EXISTING student_fee_record TO UNIFIED RESIDENCY FIELDS */
IF OBJECT_ID(N'finance_schema.student_fee_record', N'U') IS NOT NULL
   AND COL_LENGTH(N'finance_schema.student_fee_record', N'term1_hostel_amount') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;

    -- 1. Drop obsolete check constraints referencing hostel/transport/totals before modifying data
    IF OBJECT_ID(N'finance_schema.CK_student_fee_record_hostel_residency', N'C') IS NOT NULL
        ALTER TABLE finance_schema.student_fee_record DROP CONSTRAINT CK_student_fee_record_hostel_residency;
    IF OBJECT_ID(N'finance_schema.CK_student_fee_record_transport', N'C') IS NOT NULL
        ALTER TABLE finance_schema.student_fee_record DROP CONSTRAINT CK_student_fee_record_transport;
    IF OBJECT_ID(N'finance_schema.CK_student_fee_record_term_totals', N'C') IS NOT NULL
        ALTER TABLE finance_schema.student_fee_record DROP CONSTRAINT CK_student_fee_record_term_totals;
    IF OBJECT_ID(N'finance_schema.CK_student_fee_record_overall_totals', N'C') IS NOT NULL
        ALTER TABLE finance_schema.student_fee_record DROP CONSTRAINT CK_student_fee_record_overall_totals;

    -- 2. Add new unified residency columns if not present
    IF COL_LENGTH(N'finance_schema.student_fee_record', N'term1_residency_amount') IS NULL
    BEGIN
        ALTER TABLE finance_schema.student_fee_record ADD
            term1_residency_amount  DECIMAL(12,2) NULL,
            term1_residency_paid    DECIMAL(12,2) NULL,
            term1_residency_balance DECIMAL(12,2) NULL,
            term1_residency_status  NVARCHAR(20) NULL,
            term2_residency_amount  DECIMAL(12,2) NULL,
            term2_residency_paid    DECIMAL(12,2) NULL,
            term2_residency_balance DECIMAL(12,2) NULL,
            term2_residency_status  NVARCHAR(20) NULL,
            term3_residency_amount  DECIMAL(12,2) NULL,
            term3_residency_paid    DECIMAL(12,2) NULL,
            term3_residency_balance DECIMAL(12,2) NULL,
            term3_residency_status  NVARCHAR(20) NULL;
    END;

    -- 2. Migrate existing values based on residency_type:
    --    HOSTELLER: residency_* <- hostel_*
    --    DAY_SCHOLAR: residency_* <- transport_* when applicable, otherwise 0
    EXEC(N'
    UPDATE finance_schema.student_fee_record
    SET
        term1_residency_amount = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term1_hostel_amount, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term1_transport_amount, 0)
            ELSE 0 END,
        term1_residency_paid = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term1_hostel_paid, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term1_transport_paid, 0)
            ELSE 0 END,
        term2_residency_amount = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term2_hostel_amount, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term2_transport_amount, 0)
            ELSE 0 END,
        term2_residency_paid = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term2_hostel_paid, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term2_transport_paid, 0)
            ELSE 0 END,
        term3_residency_amount = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term3_hostel_amount, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term3_transport_amount, 0)
            ELSE 0 END,
        term3_residency_paid = CASE 
            WHEN residency_type = N''HOSTELLER'' THEN ISNULL(term3_hostel_paid, 0)
            WHEN residency_type = N''DAY_SCHOLAR'' THEN ISNULL(term3_transport_paid, 0)
            ELSE 0 END;
    ');

    -- 3. Recalculate residency balances & status
    EXEC(N'
    UPDATE finance_schema.student_fee_record
    SET
        term1_residency_balance = term1_residency_amount - term1_residency_paid,
        term1_residency_status = CASE 
            WHEN term1_residency_amount = 0 AND term1_residency_paid = 0 THEN N''NOT_APPLICABLE''
            WHEN term1_residency_amount > 0 AND term1_residency_paid = 0 THEN N''PENDING''
            WHEN term1_residency_paid > 0 AND term1_residency_paid < term1_residency_amount THEN N''PARTIAL''
            ELSE N''PAID'' END,
        term2_residency_balance = term2_residency_amount - term2_residency_paid,
        term2_residency_status = CASE 
            WHEN term2_residency_amount = 0 AND term2_residency_paid = 0 THEN N''NOT_APPLICABLE''
            WHEN term2_residency_amount > 0 AND term2_residency_paid = 0 THEN N''PENDING''
            WHEN term2_residency_paid > 0 AND term2_residency_paid < term2_residency_amount THEN N''PARTIAL''
            ELSE N''PAID'' END,
        term3_residency_balance = term3_residency_amount - term3_residency_paid,
        term3_residency_status = CASE 
            WHEN term3_residency_amount = 0 AND term3_residency_paid = 0 THEN N''NOT_APPLICABLE''
            WHEN term3_residency_amount > 0 AND term3_residency_paid = 0 THEN N''PENDING''
            WHEN term3_residency_paid > 0 AND term3_residency_paid < term3_residency_amount THEN N''PARTIAL''
            ELSE N''PAID'' END;
    ');

    -- 4. Recalculate term totals
    EXEC(N'
    UPDATE finance_schema.student_fee_record
    SET
        term1_total_amount = term1_tuition_amount + term1_residency_amount,
        term1_total_paid = term1_tuition_paid + term1_residency_paid,
        term1_total_balance = (term1_tuition_amount + term1_residency_amount) - (term1_tuition_paid + term1_residency_paid),
        term1_status = CASE 
            WHEN (term1_tuition_paid + term1_residency_paid) = 0 AND (term1_tuition_amount + term1_residency_amount) > 0 THEN N''PENDING''
            WHEN (term1_tuition_paid + term1_residency_paid) > 0 AND (term1_tuition_paid + term1_residency_paid) < (term1_tuition_amount + term1_residency_amount) THEN N''PARTIAL''
            ELSE N''PAID'' END,
        term2_total_amount = term2_tuition_amount + term2_residency_amount,
        term2_total_paid = term2_tuition_paid + term2_residency_paid,
        term2_total_balance = (term2_tuition_amount + term2_residency_amount) - (term2_tuition_paid + term2_residency_paid),
        term2_status = CASE 
            WHEN (term2_tuition_paid + term2_residency_paid) = 0 AND (term2_tuition_amount + term2_residency_amount) > 0 THEN N''PENDING''
            WHEN (term2_tuition_paid + term2_residency_paid) > 0 AND (term2_tuition_paid + term2_residency_paid) < (term2_tuition_amount + term2_residency_amount) THEN N''PARTIAL''
            ELSE N''PAID'' END,
        term3_total_amount = term3_tuition_amount + term3_residency_amount,
        term3_total_paid = term3_tuition_paid + term3_residency_paid,
        term3_total_balance = (term3_tuition_amount + term3_residency_amount) - (term3_tuition_paid + term3_residency_paid),
        term3_status = CASE 
            WHEN (term3_tuition_paid + term3_residency_paid) = 0 AND (term3_tuition_amount + term3_residency_amount) > 0 THEN N''PENDING''
            WHEN (term3_tuition_paid + term3_residency_paid) > 0 AND (term3_tuition_paid + term3_residency_paid) < (term3_tuition_amount + term3_residency_amount) THEN N''PARTIAL''
            ELSE N''PAID'' END;
    ');

    -- 5. Recalculate overall totals
    EXEC(N'
    UPDATE finance_schema.student_fee_record
    SET
        total_fee_amount = (term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount,
        total_paid_amount = term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid,
        total_balance_amount = ((term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount) - (term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid),
        overall_status = CASE 
            WHEN (term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid) = 0 AND ((term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount) > 0 THEN N''PENDING''
            WHEN (term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid) > 0 AND (term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid) < ((term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount) THEN N''PARTIAL''
            ELSE N''PAID'' END;
    ');

    -- 6. Enforce NOT NULL on residency columns
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term1_residency_amount DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term1_residency_paid DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term1_residency_balance DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term1_residency_status NVARCHAR(20) NOT NULL;

    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term2_residency_amount DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term2_residency_paid DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term2_residency_balance DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term2_residency_status NVARCHAR(20) NOT NULL;

    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term3_residency_amount DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term3_residency_paid DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term3_residency_balance DECIMAL(12,2) NOT NULL;
    ALTER TABLE finance_schema.student_fee_record ALTER COLUMN term3_residency_status NVARCHAR(20) NOT NULL;

    -- Add default constraints on residency columns if not present
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term1_residency_amount', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term1_residency_amount DEFAULT (0) FOR term1_residency_amount;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term1_residency_paid', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term1_residency_paid DEFAULT (0) FOR term1_residency_paid;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term1_residency_balance', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term1_residency_balance DEFAULT (0) FOR term1_residency_balance;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term1_residency_status', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term1_residency_status DEFAULT (N'NOT_APPLICABLE') FOR term1_residency_status;

    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term2_residency_amount', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term2_residency_amount DEFAULT (0) FOR term2_residency_amount;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term2_residency_paid', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term2_residency_paid DEFAULT (0) FOR term2_residency_paid;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term2_residency_balance', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term2_residency_balance DEFAULT (0) FOR term2_residency_balance;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term2_residency_status', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term2_residency_status DEFAULT (N'NOT_APPLICABLE') FOR term2_residency_status;

    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term3_residency_amount', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term3_residency_amount DEFAULT (0) FOR term3_residency_amount;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term3_residency_paid', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term3_residency_paid DEFAULT (0) FOR term3_residency_paid;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term3_residency_balance', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term3_residency_balance DEFAULT (0) FOR term3_residency_balance;
    IF OBJECT_ID(N'finance_schema.DF_student_fee_record_term3_residency_status', N'D') IS NULL
        ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT DF_student_fee_record_term3_residency_status DEFAULT (N'NOT_APPLICABLE') FOR term3_residency_status;

    -- 7. Drop default constraints on old columns
    DECLARE @drop_df NVARCHAR(MAX) = N'';
    SELECT @drop_df = @drop_df + N'ALTER TABLE finance_schema.student_fee_record DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(13)
    FROM sys.default_constraints d
    JOIN sys.columns c ON c.object_id = d.parent_object_id AND c.column_id = d.parent_column_id
    WHERE d.parent_object_id = OBJECT_ID(N'finance_schema.student_fee_record')
      AND c.name IN (
        N'term1_hostel_amount', N'term1_hostel_paid', N'term1_hostel_balance', N'term1_hostel_status',
        N'term1_transport_amount', N'term1_transport_paid', N'term1_transport_balance', N'term1_transport_status',
        N'term2_hostel_amount', N'term2_hostel_paid', N'term2_hostel_balance', N'term2_hostel_status',
        N'term2_transport_amount', N'term2_transport_paid', N'term2_transport_balance', N'term2_transport_status',
        N'term3_hostel_amount', N'term3_hostel_paid', N'term3_hostel_balance', N'term3_hostel_status',
        N'term3_transport_amount', N'term3_transport_paid', N'term3_transport_balance', N'term3_transport_status'
      );
    IF @drop_df <> N'' EXEC sp_executesql @drop_df;

    -- 8. Drop the 24 obsolete hostel/transport columns
    ALTER TABLE finance_schema.student_fee_record DROP COLUMN
        term1_hostel_amount, term1_hostel_paid, term1_hostel_balance, term1_hostel_status,
        term1_transport_amount, term1_transport_paid, term1_transport_balance, term1_transport_status,
        term2_hostel_amount, term2_hostel_paid, term2_hostel_balance, term2_hostel_status,
        term2_transport_amount, term2_transport_paid, term2_transport_balance, term2_transport_status,
        term3_hostel_amount, term3_hostel_paid, term3_hostel_balance, term3_hostel_status,
        term3_transport_amount, term3_transport_paid, term3_transport_balance, term3_transport_status;

    -- 9. Recreate updated check constraints via dynamic SQL
    EXEC(N'
    ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT CK_student_fee_record_residency CHECK (
        term1_residency_amount >= 0 AND term1_residency_paid >= 0 AND term1_residency_balance >= 0
        AND term1_residency_paid <= term1_residency_amount
        AND term1_residency_balance = term1_residency_amount - term1_residency_paid
        AND term1_residency_status IN (N''NOT_APPLICABLE'', N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term1_residency_amount = 0 AND term1_residency_paid = 0 AND term1_residency_status = N''NOT_APPLICABLE'')
            OR (term1_residency_amount > 0 AND term1_residency_paid = 0 AND term1_residency_status = N''PENDING'')
            OR (term1_residency_paid > 0 AND term1_residency_paid < term1_residency_amount AND term1_residency_status = N''PARTIAL'')
            OR (term1_residency_paid = term1_residency_amount AND term1_residency_amount > 0 AND term1_residency_status = N''PAID'')
        )
        AND term2_residency_amount >= 0 AND term2_residency_paid >= 0 AND term2_residency_balance >= 0
        AND term2_residency_paid <= term2_residency_amount
        AND term2_residency_balance = term2_residency_amount - term2_residency_paid
        AND term2_residency_status IN (N''NOT_APPLICABLE'', N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term2_residency_amount = 0 AND term2_residency_paid = 0 AND term2_residency_status = N''NOT_APPLICABLE'')
            OR (term2_residency_amount > 0 AND term2_residency_paid = 0 AND term2_residency_status = N''PENDING'')
            OR (term2_residency_paid > 0 AND term2_residency_paid < term2_residency_amount AND term2_residency_status = N''PARTIAL'')
            OR (term2_residency_paid = term2_residency_amount AND term2_residency_amount > 0 AND term2_residency_status = N''PAID'')
        )
        AND term3_residency_amount >= 0 AND term3_residency_paid >= 0 AND term3_residency_balance >= 0
        AND term3_residency_paid <= term3_residency_amount
        AND term3_residency_balance = term3_residency_amount - term3_residency_paid
        AND term3_residency_status IN (N''NOT_APPLICABLE'', N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term3_residency_amount = 0 AND term3_residency_paid = 0 AND term3_residency_status = N''NOT_APPLICABLE'')
            OR (term3_residency_amount > 0 AND term3_residency_paid = 0 AND term3_residency_status = N''PENDING'')
            OR (term3_residency_paid > 0 AND term3_residency_paid < term3_residency_amount AND term3_residency_status = N''PARTIAL'')
            OR (term3_residency_paid = term3_residency_amount AND term3_residency_amount > 0 AND term3_residency_status = N''PAID'')
        )
    );
    ');

    EXEC(N'
    ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT CK_student_fee_record_term_totals CHECK (
        term1_total_amount = term1_tuition_amount + term1_residency_amount
        AND term1_total_paid = term1_tuition_paid + term1_residency_paid
        AND term1_total_balance = term1_total_amount - term1_total_paid
        AND term1_total_amount >= 0 AND term1_total_paid >= 0 AND term1_total_balance >= 0
        AND term1_total_paid <= term1_total_amount
        AND term1_status IN (N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term1_status = N''PENDING'' AND term1_total_paid = 0 AND term1_total_amount > 0)
            OR (term1_status = N''PARTIAL'' AND term1_total_paid > 0 AND term1_total_paid < term1_total_amount)
            OR (term1_status = N''PAID'' AND term1_total_paid = term1_total_amount)
        )
        AND term2_total_amount = term2_tuition_amount + term2_residency_amount
        AND term2_total_paid = term2_tuition_paid + term2_residency_paid
        AND term2_total_balance = term2_total_amount - term2_total_paid
        AND term2_total_amount >= 0 AND term2_total_paid >= 0 AND term2_total_balance >= 0
        AND term2_total_paid <= term2_total_amount
        AND term2_status IN (N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term2_status = N''PENDING'' AND term2_total_paid = 0 AND term2_total_amount > 0)
            OR (term2_status = N''PARTIAL'' AND term2_total_paid > 0 AND term2_total_paid < term2_total_amount)
            OR (term2_status = N''PAID'' AND term2_total_paid = term2_total_amount)
        )
        AND term3_total_amount = term3_tuition_amount + term3_residency_amount
        AND term3_total_paid = term3_tuition_paid + term3_residency_paid
        AND term3_total_balance = term3_total_amount - term3_total_paid
        AND term3_total_amount >= 0 AND term3_total_paid >= 0 AND term3_total_balance >= 0
        AND term3_total_paid <= term3_total_amount
        AND term3_status IN (N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (term3_status = N''PENDING'' AND term3_total_paid = 0 AND term3_total_amount > 0)
            OR (term3_status = N''PARTIAL'' AND term3_total_paid > 0 AND term3_total_paid < term3_total_amount)
            OR (term3_status = N''PAID'' AND term3_total_paid = term3_total_amount)
        )
    );
    ');

    EXEC(N'
    ALTER TABLE finance_schema.student_fee_record ADD CONSTRAINT CK_student_fee_record_overall_totals CHECK (
        total_fee_amount = (term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount
        AND total_paid_amount = term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid
        AND scholarship_amount >= 0
        AND scholarship_amount <= (term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount)
        AND total_paid_amount <= total_fee_amount
        AND total_balance_amount = total_fee_amount - total_paid_amount
        AND total_fee_amount >= 0 AND total_paid_amount >= 0 AND total_balance_amount >= 0
        AND overall_status IN (N''PENDING'', N''PARTIAL'', N''PAID'')
        AND (
            (overall_status = N''PENDING'' AND total_paid_amount = 0 AND total_fee_amount > 0)
            OR (overall_status = N''PARTIAL'' AND total_paid_amount > 0 AND total_paid_amount < total_fee_amount)
            OR (overall_status = N''PAID'' AND total_paid_amount = total_fee_amount)
        )
    );
    ');

    COMMIT TRANSACTION;
END;
GO

/* 4B. CREATE TABLE IF NOT EXISTS */
IF OBJECT_ID(N'finance_schema.student_fee_record', N'U') IS NULL
BEGIN
    CREATE TABLE finance_schema.student_fee_record
    (
        student_fee_record_id   BIGINT IDENTITY(1,1) NOT NULL,
        fee_structure_term_id   BIGINT NOT NULL,
        school_id               BIGINT NOT NULL,
        branch_id               BIGINT NOT NULL,
        academic_year_id        BIGINT NOT NULL,
        class_id                BIGINT NOT NULL,
        section_id              BIGINT NOT NULL,
        student_id              BIGINT NOT NULL,
        residency_type          NVARCHAR(20) NOT NULL,

        /* Term 1 Financial State */
        term1_tuition_amount    DECIMAL(12,2) NOT NULL,
        term1_tuition_paid      DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term1_tuition_paid DEFAULT (0),
        term1_tuition_balance   DECIMAL(12,2) NOT NULL,
        term1_tuition_status    NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term1_tuition_status DEFAULT (N'PENDING'),
        term1_residency_amount  DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term1_residency_amount DEFAULT (0),
        term1_residency_paid    DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term1_residency_paid DEFAULT (0),
        term1_residency_balance DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term1_residency_balance DEFAULT (0),
        term1_residency_status  NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term1_residency_status DEFAULT (N'NOT_APPLICABLE'),
        term1_total_amount      DECIMAL(12,2) NOT NULL,
        term1_total_paid        DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term1_total_paid DEFAULT (0),
        term1_total_balance     DECIMAL(12,2) NOT NULL,
        term1_status            NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term1_status DEFAULT (N'PENDING'),

        /* Term 2 Financial State */
        term2_tuition_amount    DECIMAL(12,2) NOT NULL,
        term2_tuition_paid      DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term2_tuition_paid DEFAULT (0),
        term2_tuition_balance   DECIMAL(12,2) NOT NULL,
        term2_tuition_status    NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term2_tuition_status DEFAULT (N'PENDING'),
        term2_residency_amount  DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term2_residency_amount DEFAULT (0),
        term2_residency_paid    DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term2_residency_paid DEFAULT (0),
        term2_residency_balance DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term2_residency_balance DEFAULT (0),
        term2_residency_status  NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term2_residency_status DEFAULT (N'NOT_APPLICABLE'),
        term2_total_amount      DECIMAL(12,2) NOT NULL,
        term2_total_paid        DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term2_total_paid DEFAULT (0),
        term2_total_balance     DECIMAL(12,2) NOT NULL,
        term2_status            NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term2_status DEFAULT (N'PENDING'),

        /* Term 3 Financial State */
        term3_tuition_amount    DECIMAL(12,2) NOT NULL,
        term3_tuition_paid      DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term3_tuition_paid DEFAULT (0),
        term3_tuition_balance   DECIMAL(12,2) NOT NULL,
        term3_tuition_status    NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term3_tuition_status DEFAULT (N'PENDING'),
        term3_residency_amount  DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term3_residency_amount DEFAULT (0),
        term3_residency_paid    DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term3_residency_paid DEFAULT (0),
        term3_residency_balance DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term3_residency_balance DEFAULT (0),
        term3_residency_status  NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term3_residency_status DEFAULT (N'NOT_APPLICABLE'),
        term3_total_amount      DECIMAL(12,2) NOT NULL,
        term3_total_paid        DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_term3_total_paid DEFAULT (0),
        term3_total_balance     DECIMAL(12,2) NOT NULL,
        term3_status            NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_term3_status DEFAULT (N'PENDING'),

        /* Other Fee Financial State */
        other_fee_amount        DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_other_amount DEFAULT (0),
        other_fee_paid          DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_other_paid DEFAULT (0),
        other_fee_balance       DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_other_balance DEFAULT (0),
        other_fee_status        NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_other_status DEFAULT (N'NOT_APPLICABLE'),

        /* Overall Financial Totals & Single Scholarship Column */
        scholarship_amount      DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_scholarship_amount DEFAULT (0),
        total_fee_amount        DECIMAL(12,2) NOT NULL,
        total_paid_amount       DECIMAL(12,2) NOT NULL CONSTRAINT DF_student_fee_record_total_paid_amount DEFAULT (0),
        total_balance_amount    DECIMAL(12,2) NOT NULL,
        overall_status          NVARCHAR(20) NOT NULL CONSTRAINT DF_student_fee_record_overall_status DEFAULT (N'PENDING'),

        /* Concurrency & Audit */
        is_active               BIT NOT NULL CONSTRAINT DF_student_fee_record_is_active DEFAULT (1),
        created_at              DATETIME2(0) NOT NULL CONSTRAINT DF_student_fee_record_created_at DEFAULT (SYSUTCDATETIME()),
        created_by              BIGINT NOT NULL,
        updated_at              DATETIME2(0) NULL,
        updated_by              BIGINT NULL,
        row_version             ROWVERSION NOT NULL,

        /* Primary & Unique Scope Constraints */
        CONSTRAINT PK_student_fee_record PRIMARY KEY CLUSTERED (student_fee_record_id),
        CONSTRAINT UQ_student_fee_record_scope UNIQUE NONCLUSTERED (school_id, branch_id, academic_year_id, student_id),
        CONSTRAINT UQ_student_fee_record_hierarchy UNIQUE NONCLUSTERED (student_fee_record_id, school_id, branch_id, academic_year_id, student_id, class_id, section_id),

        /* Residency Type Validation */
        CONSTRAINT CK_student_fee_record_residency_type CHECK (residency_type IN (N'DAY_SCHOLAR', N'HOSTELLER')),

        /* Residency Component Integrity */
        CONSTRAINT CK_student_fee_record_residency CHECK (
            term1_residency_amount >= 0 AND term1_residency_paid >= 0 AND term1_residency_balance >= 0
            AND term1_residency_paid <= term1_residency_amount
            AND term1_residency_balance = term1_residency_amount - term1_residency_paid
            AND term1_residency_status IN (N'NOT_APPLICABLE', N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term1_residency_amount = 0 AND term1_residency_paid = 0 AND term1_residency_status = N'NOT_APPLICABLE')
                OR (term1_residency_amount > 0 AND term1_residency_paid = 0 AND term1_residency_status = N'PENDING')
                OR (term1_residency_paid > 0 AND term1_residency_paid < term1_residency_amount AND term1_residency_status = N'PARTIAL')
                OR (term1_residency_paid = term1_residency_amount AND term1_residency_amount > 0 AND term1_residency_status = N'PAID')
            )
            AND term2_residency_amount >= 0 AND term2_residency_paid >= 0 AND term2_residency_balance >= 0
            AND term2_residency_paid <= term2_residency_amount
            AND term2_residency_balance = term2_residency_amount - term2_residency_paid
            AND term2_residency_status IN (N'NOT_APPLICABLE', N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term2_residency_amount = 0 AND term2_residency_paid = 0 AND term2_residency_status = N'NOT_APPLICABLE')
                OR (term2_residency_amount > 0 AND term2_residency_paid = 0 AND term2_residency_status = N'PENDING')
                OR (term2_residency_paid > 0 AND term2_residency_paid < term2_residency_amount AND term2_residency_status = N'PARTIAL')
                OR (term2_residency_paid = term2_residency_amount AND term2_residency_amount > 0 AND term2_residency_status = N'PAID')
            )
            AND term3_residency_amount >= 0 AND term3_residency_paid >= 0 AND term3_residency_balance >= 0
            AND term3_residency_paid <= term3_residency_amount
            AND term3_residency_balance = term3_residency_amount - term3_residency_paid
            AND term3_residency_status IN (N'NOT_APPLICABLE', N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term3_residency_amount = 0 AND term3_residency_paid = 0 AND term3_residency_status = N'NOT_APPLICABLE')
                OR (term3_residency_amount > 0 AND term3_residency_paid = 0 AND term3_residency_status = N'PENDING')
                OR (term3_residency_paid > 0 AND term3_residency_paid < term3_residency_amount AND term3_residency_status = N'PARTIAL')
                OR (term3_residency_paid = term3_residency_amount AND term3_residency_amount > 0 AND term3_residency_status = N'PAID')
            )
        ),

        /* Tuition Component Integrity */
        CONSTRAINT CK_student_fee_record_tuition CHECK (
            term1_tuition_amount >= 0 AND term1_tuition_paid >= 0 AND term1_tuition_balance >= 0
            AND term1_tuition_paid <= term1_tuition_amount
            AND term1_tuition_balance = term1_tuition_amount - term1_tuition_paid
            AND term1_tuition_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term1_tuition_status = N'PENDING' AND term1_tuition_paid = 0 AND term1_tuition_amount > 0)
                OR (term1_tuition_status = N'PARTIAL' AND term1_tuition_paid > 0 AND term1_tuition_paid < term1_tuition_amount)
                OR (term1_tuition_status = N'PAID' AND term1_tuition_paid = term1_tuition_amount)
            )
            AND term2_tuition_amount >= 0 AND term2_tuition_paid >= 0 AND term2_tuition_balance >= 0
            AND term2_tuition_paid <= term2_tuition_amount
            AND term2_tuition_balance = term2_tuition_amount - term2_tuition_paid
            AND term2_tuition_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term2_tuition_status = N'PENDING' AND term2_tuition_paid = 0 AND term2_tuition_amount > 0)
                OR (term2_tuition_status = N'PARTIAL' AND term2_tuition_paid > 0 AND term2_tuition_paid < term2_tuition_amount)
                OR (term2_tuition_status = N'PAID' AND term2_tuition_paid = term2_tuition_amount)
            )
            AND term3_tuition_amount >= 0 AND term3_tuition_paid >= 0 AND term3_tuition_balance >= 0
            AND term3_tuition_paid <= term3_tuition_amount
            AND term3_tuition_balance = term3_tuition_amount - term3_tuition_paid
            AND term3_tuition_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term3_tuition_status = N'PENDING' AND term3_tuition_paid = 0 AND term3_tuition_amount > 0)
                OR (term3_tuition_status = N'PARTIAL' AND term3_tuition_paid > 0 AND term3_tuition_paid < term3_tuition_amount)
                OR (term3_tuition_status = N'PAID' AND term3_tuition_paid = term3_tuition_amount)
            )
        ),

        /* Other Fee Component Integrity */
        CONSTRAINT CK_student_fee_record_other_fee CHECK (
            other_fee_amount >= 0 AND other_fee_paid >= 0 AND other_fee_balance >= 0
            AND other_fee_paid <= other_fee_amount
            AND other_fee_balance = other_fee_amount - other_fee_paid
            AND (
                (other_fee_status = N'NOT_APPLICABLE' AND other_fee_amount = 0 AND other_fee_paid = 0 AND other_fee_balance = 0)
                OR (other_fee_status = N'PENDING' AND other_fee_paid = 0 AND other_fee_amount > 0)
                OR (other_fee_status = N'PARTIAL' AND other_fee_paid > 0 AND other_fee_paid < other_fee_amount)
                OR (other_fee_status = N'PAID' AND other_fee_paid = other_fee_amount)
            )
        ),

        /* Term Totals Reconciliation */
        CONSTRAINT CK_student_fee_record_term_totals CHECK (
            term1_total_amount = term1_tuition_amount + term1_residency_amount
            AND term1_total_paid = term1_tuition_paid + term1_residency_paid
            AND term1_total_balance = term1_total_amount - term1_total_paid
            AND term1_total_amount >= 0 AND term1_total_paid >= 0 AND term1_total_balance >= 0
            AND term1_total_paid <= term1_total_amount
            AND term1_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term1_status = N'PENDING' AND term1_total_paid = 0 AND term1_total_amount > 0)
                OR (term1_status = N'PARTIAL' AND term1_total_paid > 0 AND term1_total_paid < term1_total_amount)
                OR (term1_status = N'PAID' AND term1_total_paid = term1_total_amount)
            )
            AND term2_total_amount = term2_tuition_amount + term2_residency_amount
            AND term2_total_paid = term2_tuition_paid + term2_residency_paid
            AND term2_total_balance = term2_total_amount - term2_total_paid
            AND term2_total_amount >= 0 AND term2_total_paid >= 0 AND term2_total_balance >= 0
            AND term2_total_paid <= term2_total_amount
            AND term2_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term2_status = N'PENDING' AND term2_total_paid = 0 AND term2_total_amount > 0)
                OR (term2_status = N'PARTIAL' AND term2_total_paid > 0 AND term2_total_paid < term2_total_amount)
                OR (term2_status = N'PAID' AND term2_total_paid = term2_total_amount)
            )
            AND term3_total_amount = term3_tuition_amount + term3_residency_amount
            AND term3_total_paid = term3_tuition_paid + term3_residency_paid
            AND term3_total_balance = term3_total_amount - term3_total_paid
            AND term3_total_amount >= 0 AND term3_total_paid >= 0 AND term3_total_balance >= 0
            AND term3_total_paid <= term3_total_amount
            AND term3_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (term3_status = N'PENDING' AND term3_total_paid = 0 AND term3_total_amount > 0)
                OR (term3_status = N'PARTIAL' AND term3_total_paid > 0 AND term3_total_paid < term3_total_amount)
                OR (term3_status = N'PAID' AND term3_total_paid = term3_total_amount)
            )
        ),

        /* Overall Financial Totals Reconciliation */
        CONSTRAINT CK_student_fee_record_overall_totals CHECK (
            total_fee_amount = (term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount) - scholarship_amount
            AND total_paid_amount = term1_total_paid + term2_total_paid + term3_total_paid + other_fee_paid
            AND scholarship_amount >= 0
            AND scholarship_amount <= (term1_total_amount + term2_total_amount + term3_total_amount + other_fee_amount)
            AND total_paid_amount <= total_fee_amount
            AND total_balance_amount = total_fee_amount - total_paid_amount
            AND total_fee_amount >= 0 AND total_paid_amount >= 0 AND total_balance_amount >= 0
            AND overall_status IN (N'PENDING', N'PARTIAL', N'PAID')
            AND (
                (overall_status = N'PENDING' AND total_paid_amount = 0 AND total_fee_amount > 0)
                OR (overall_status = N'PARTIAL' AND total_paid_amount > 0 AND total_paid_amount < total_fee_amount)
                OR (overall_status = N'PAID' AND total_paid_amount = total_fee_amount)
            )
        ),

        /* Composite Scope FK to Fee Structure Term */
        CONSTRAINT FK_student_fee_record_structure FOREIGN KEY (fee_structure_term_id, school_id, branch_id, academic_year_id, class_id)
            REFERENCES finance_schema.fee_structure_term (fee_structure_term_id, school_id, branch_id, academic_year_id, class_id),

        /* Institutional Master Relationships */
        CONSTRAINT FK_student_fee_record_school FOREIGN KEY (school_id)
            REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_student_fee_record_branch_scope FOREIGN KEY (school_id, branch_id)
            REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_student_fee_record_year_scope FOREIGN KEY (school_id, academic_year_id)
            REFERENCES management_schema.academic_year (school_id, academic_year_id),
        CONSTRAINT FK_student_fee_record_class_scope FOREIGN KEY (school_id, class_id)
            REFERENCES management_schema.school_class (school_id, class_id),
        CONSTRAINT FK_student_fee_record_section_scope FOREIGN KEY (class_id, section_id)
            REFERENCES management_schema.section (class_id, section_id),
        CONSTRAINT FK_student_fee_record_student FOREIGN KEY (student_id)
            REFERENCES student_schema.student (student_id),
        CONSTRAINT FK_student_fee_record_created_by FOREIGN KEY (created_by)
            REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_student_fee_record_updated_by FOREIGN KEY (updated_by)
            REFERENCES security_schema.users (user_id)
    );
END;
GO

/* -------------------------------------------------------------------------- */
/* 5. TABLE 3: finance_schema.fee_payment_transaction                         */
/* -------------------------------------------------------------------------- */

IF OBJECT_ID(N'finance_schema.fee_payment_transaction', N'U') IS NULL
BEGIN
    CREATE TABLE finance_schema.fee_payment_transaction
    (
        fee_payment_transaction_id BIGINT IDENTITY(1,1) NOT NULL,
        student_fee_record_id      BIGINT NOT NULL,
        school_id                  BIGINT NOT NULL,
        branch_id                  BIGINT NOT NULL,
        academic_year_id           BIGINT NOT NULL,
        student_id                 BIGINT NOT NULL,
        class_id                   BIGINT NOT NULL,
        section_id                 BIGINT NOT NULL,
        fee_type                   NVARCHAR(20) NOT NULL,
        term_number                TINYINT NULL,
        transaction_type           NVARCHAR(20) NOT NULL CONSTRAINT DF_fee_payment_transaction_type DEFAULT (N'PAYMENT'),
        status                     NVARCHAR(20) NOT NULL CONSTRAINT DF_fee_payment_transaction_status DEFAULT (N'SUCCESS'),
        amount                     DECIMAL(12,2) NOT NULL,
        receipt_number             NVARCHAR(20) NOT NULL,
        payment_method             NVARCHAR(20) NOT NULL,
        payment_gateway            NVARCHAR(50) NULL,
        gateway_transaction_id     NVARCHAR(100) NULL,
        transaction_reference      NVARCHAR(100) NULL,
        parent_transaction_id      BIGINT NULL,
        borrow_id                  BIGINT NULL,
        remarks                    NVARCHAR(500) NULL,
        paid_at                    DATETIME2(0) NOT NULL CONSTRAINT DF_fee_payment_transaction_paid_at DEFAULT (SYSUTCDATETIME()),
        created_at                 DATETIME2(0) NOT NULL CONSTRAINT DF_fee_payment_transaction_created_at DEFAULT (SYSUTCDATETIME()),
        created_by                 BIGINT NOT NULL,
        updated_at                 DATETIME2(0) NULL,
        updated_by                 BIGINT NULL,
        row_version                ROWVERSION NOT NULL,

        CONSTRAINT PK_fee_payment_transaction PRIMARY KEY CLUSTERED (fee_payment_transaction_id),

        /* Transaction Values and Types */
        CONSTRAINT CK_fee_payment_transaction_amount CHECK (amount > 0),
        CONSTRAINT CK_fee_payment_transaction_fee_type CHECK (fee_type IN (N'TUITION', N'HOSTEL', N'TRANSPORT', N'OTHER')),
        CONSTRAINT CK_fee_payment_transaction_term CHECK (
            (fee_type IN (N'TUITION', N'HOSTEL', N'TRANSPORT') AND term_number IN (1, 2, 3))
            OR (fee_type = N'OTHER' AND term_number IS NULL)
        ),
        CONSTRAINT CK_fee_payment_transaction_type CHECK (transaction_type IN (N'PAYMENT', N'REFUND')),
        CONSTRAINT CK_fee_payment_transaction_status CHECK (status IN (N'PENDING', N'SUCCESS', N'FAILED', N'CANCELLED')),
        CONSTRAINT CK_fee_payment_transaction_method CHECK (payment_method IN (N'CASH', N'CARD', N'UPI', N'BANK_TRANSFER', N'CHEQUE', N'ONLINE')),

        /* Receipt Format: FEE-YYYY-NNNNNN for PAYMENT; REF-YYYY-NNNNNN for REFUND */
        CONSTRAINT CK_fee_payment_transaction_receipt CHECK (
            (transaction_type = N'PAYMENT' AND receipt_number LIKE N'FEE-[0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]')
            OR (transaction_type = N'REFUND' AND receipt_number LIKE N'REF-[0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]')
        ),

        /* Refund Parent Relationship: REFUND MUST have parent_transaction_id; PAYMENT must NOT */
        CONSTRAINT CK_fee_payment_transaction_refund_parent CHECK (
            (transaction_type = N'REFUND' AND parent_transaction_id IS NOT NULL)
            OR (transaction_type = N'PAYMENT' AND parent_transaction_id IS NULL)
        ),

        /* Library Borrow Link: borrow_id is only allowed when fee_type = OTHER */
        CONSTRAINT CK_fee_payment_transaction_library_borrow CHECK (
            borrow_id IS NULL OR fee_type = N'OTHER'
        ),

        /* Parent Transaction Self-Reference */
        CONSTRAINT FK_fee_payment_transaction_parent FOREIGN KEY (parent_transaction_id)
            REFERENCES finance_schema.fee_payment_transaction (fee_payment_transaction_id),

        /* Composite Scope FK to Student Fee Record Hierarchy */
        CONSTRAINT FK_fee_payment_transaction_record FOREIGN KEY (
            student_fee_record_id, school_id, branch_id, academic_year_id, student_id, class_id, section_id
        ) REFERENCES finance_schema.student_fee_record (
            student_fee_record_id, school_id, branch_id, academic_year_id, student_id, class_id, section_id
        ),

        /* Institutional Master Relationships */
        CONSTRAINT FK_fee_payment_transaction_school FOREIGN KEY (school_id)
            REFERENCES management_schema.school (school_id),
        CONSTRAINT FK_fee_payment_transaction_branch_scope FOREIGN KEY (school_id, branch_id)
            REFERENCES management_schema.branch (school_id, branch_id),
        CONSTRAINT FK_fee_payment_transaction_year_scope FOREIGN KEY (school_id, academic_year_id)
            REFERENCES management_schema.academic_year (school_id, academic_year_id),
        CONSTRAINT FK_fee_payment_transaction_class_scope FOREIGN KEY (school_id, class_id)
            REFERENCES management_schema.school_class (school_id, class_id),
        CONSTRAINT FK_fee_payment_transaction_section_scope FOREIGN KEY (class_id, section_id)
            REFERENCES management_schema.section (class_id, section_id),
        CONSTRAINT FK_fee_payment_transaction_student FOREIGN KEY (student_id)
            REFERENCES student_schema.student (student_id),
        CONSTRAINT FK_fee_payment_transaction_created_by FOREIGN KEY (created_by)
            REFERENCES security_schema.users (user_id),
        CONSTRAINT FK_fee_payment_transaction_updated_by FOREIGN KEY (updated_by)
            REFERENCES security_schema.users (user_id)
    );
END;
GO

/* -------------------------------------------------------------------------- */
/* 6. OPERATIONAL INDEXES                                                     */
/* -------------------------------------------------------------------------- */

/* Fee Structure: Single active structure per class per academic year within branch scope */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_fee_structure_term_active_scope'
      AND object_id = OBJECT_ID(N'finance_schema.fee_structure_term')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UX_fee_structure_term_active_scope
        ON finance_schema.fee_structure_term (school_id, branch_id, academic_year_id, class_id)
        WHERE is_active = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_structure_term_active_lookup'
      AND object_id = OBJECT_ID(N'finance_schema.fee_structure_term')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_structure_term_active_lookup
        ON finance_schema.fee_structure_term (school_id, branch_id, academic_year_id, is_active, class_id);
END;
GO

/* Student Fee Record: Student + Academic Year lookup */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_fee_record_student_year'
      AND object_id = OBJECT_ID(N'finance_schema.student_fee_record')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_student_fee_record_student_year
        ON finance_schema.student_fee_record (student_id, academic_year_id);
END;
GO

/* Student Fee Record: Class/Section scope batch lookup */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_fee_record_scope'
      AND object_id = OBJECT_ID(N'finance_schema.student_fee_record')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_student_fee_record_scope
        ON finance_schema.student_fee_record (school_id, branch_id, academic_year_id, class_id, section_id);
END;
GO

/* Student Fee Record: Outstanding balance / collection tracking */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_student_fee_record_outstanding'
      AND object_id = OBJECT_ID(N'finance_schema.student_fee_record')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_student_fee_record_outstanding
        ON finance_schema.student_fee_record (school_id, branch_id, academic_year_id, overall_status)
        INCLUDE (total_balance_amount);
END;
GO

/* Fee Payment Transaction: School/Year receipt uniqueness */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_fee_payment_transaction_receipt'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UX_fee_payment_transaction_receipt
        ON finance_schema.fee_payment_transaction (school_id, academic_year_id, receipt_number);
END;
GO

/* Fee Payment Transaction: Student transaction ledger access */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_student_created'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_student_created
        ON finance_schema.fee_payment_transaction (student_id, academic_year_id, created_at DESC);
END;
GO

/* Fee Payment Transaction: Student Fee Record ledger access */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_record_created'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_record_created
        ON finance_schema.fee_payment_transaction (student_fee_record_id, created_at DESC);
END;
GO

/* Fee Payment Transaction: Fee type & term slice queries */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_type'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_type
        ON finance_schema.fee_payment_transaction (school_id, branch_id, academic_year_id, fee_type, term_number);
END;
GO

/* Fee Payment Transaction: Payment gateway reconciliation (Filtered) */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_gateway'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_gateway
        ON finance_schema.fee_payment_transaction (gateway_transaction_id)
        WHERE gateway_transaction_id IS NOT NULL;
END;
GO

/* Fee Payment Transaction: Parent transaction refund audit trail (Filtered) */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_parent'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_parent
        ON finance_schema.fee_payment_transaction (parent_transaction_id)
        WHERE parent_transaction_id IS NOT NULL;
END;
GO

/* Library Borrow FK & Lookup Index on fee_payment_transaction */
IF OBJECT_ID(N'finance_schema.fee_payment_transaction', N'U') IS NOT NULL
   AND COL_LENGTH(N'finance_schema.fee_payment_transaction', N'borrow_id') IS NOT NULL
   AND OBJECT_ID(N'library_schema.library_book_borrow', N'U') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.foreign_keys
       WHERE name = N'FK_fee_payment_transaction_library_borrow'
         AND parent_object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
   )
BEGIN
    ALTER TABLE finance_schema.fee_payment_transaction
        ADD CONSTRAINT FK_fee_payment_transaction_library_borrow
        FOREIGN KEY (borrow_id) REFERENCES library_schema.library_book_borrow (borrow_id);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_fee_payment_transaction_borrow_id'
      AND object_id = OBJECT_ID(N'finance_schema.fee_payment_transaction')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_fee_payment_transaction_borrow_id
        ON finance_schema.fee_payment_transaction (borrow_id, status)
        WHERE borrow_id IS NOT NULL;
END;
GO

/* -------------------------------------------------------------------------- */
/* 7. TRANSACTIONAL LIBRARY FINE <-> STUDENT OTHER FEE SYNC PROCEDURES        */
/* -------------------------------------------------------------------------- */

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

    -- Keep physical copy status & book inventory synced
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