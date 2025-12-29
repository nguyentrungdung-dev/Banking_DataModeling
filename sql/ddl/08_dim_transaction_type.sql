-- ============================================================================
-- Banking Data Warehouse - Transaction Type Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Categorizes transactions for volume and revenue analysis
-- Grain: One row per transaction type
-- SCD Type: Type 1 (static reference data)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_transaction_type CASCADE;

-- ============================================================================
-- Create Transaction Type Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_transaction_type (
    -- Surrogate Key
    transaction_type_key    SERIAL          NOT NULL,
    
    -- Business Key
    transaction_type_code   VARCHAR(20)     NOT NULL,
    
    -- Transaction Type Identification
    transaction_type_name   VARCHAR(50)     NOT NULL,
    
    -- Classification
    transaction_category    VARCHAR(30)     NOT NULL,
    transaction_subcategory VARCHAR(30)     NULL,
    
    -- Transaction Characteristics
    direction               CHAR(1)         NOT NULL,
    affects_balance         BOOLEAN         NOT NULL DEFAULT TRUE,
    is_fee_generating       BOOLEAN         NOT NULL DEFAULT FALSE,
    is_interest_related     BOOLEAN         NOT NULL DEFAULT FALSE,
    requires_approval       BOOLEAN         NOT NULL DEFAULT FALSE,
    
    -- GL Mapping
    gl_account_code         VARCHAR(20)     NULL,
    
    -- Display Configuration
    sort_order              INTEGER         NULL,
    is_active               BOOLEAN         NOT NULL DEFAULT TRUE,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_transaction_type PRIMARY KEY (transaction_type_key),
    CONSTRAINT uq_dim_transaction_type_code UNIQUE (transaction_type_code),
    CONSTRAINT ck_dim_transaction_type_direction CHECK (direction IN ('D', 'C')),
    CONSTRAINT ck_dim_transaction_type_category CHECK (transaction_category IN (
        'Deposit', 'Withdrawal', 'Transfer', 'Payment', 'Fee', 'Interest', 
        'Adjustment', 'Card', 'Loan', 'Unknown'
    ))
);

-- ============================================================================
-- Indexes
-- ============================================================================
CREATE INDEX idx_dim_transaction_type_category ON banking_dw.dim_transaction_type (transaction_category);
CREATE INDEX idx_dim_transaction_type_direction ON banking_dw.dim_transaction_type (direction);
CREATE INDEX idx_dim_transaction_type_fee ON banking_dw.dim_transaction_type (is_fee_generating) 
    WHERE is_fee_generating = TRUE;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_transaction_type IS 'Transaction type dimension for categorizing banking transactions';

COMMENT ON COLUMN banking_dw.dim_transaction_type.transaction_type_key IS 'Surrogate key for transaction type';
COMMENT ON COLUMN banking_dw.dim_transaction_type.transaction_type_code IS 'Business key - unique type identifier';
COMMENT ON COLUMN banking_dw.dim_transaction_type.transaction_category IS 'High-level category: Deposit, Withdrawal, Transfer, Payment, Fee, Interest, Adjustment';
COMMENT ON COLUMN banking_dw.dim_transaction_type.direction IS 'D=Debit (decreases balance), C=Credit (increases balance)';
COMMENT ON COLUMN banking_dw.dim_transaction_type.affects_balance IS 'TRUE if transaction changes account balance';
COMMENT ON COLUMN banking_dw.dim_transaction_type.is_fee_generating IS 'TRUE if transaction may incur fees';
COMMENT ON COLUMN banking_dw.dim_transaction_type.is_interest_related IS 'TRUE if transaction is interest posting';
COMMENT ON COLUMN banking_dw.dim_transaction_type.gl_account_code IS 'General ledger account mapping for financial reporting';

-- ============================================================================
-- Reference Data - Transaction Types
-- ============================================================================
INSERT INTO banking_dw.dim_transaction_type (
    transaction_type_key, transaction_type_code, transaction_type_name,
    transaction_category, transaction_subcategory, direction,
    affects_balance, is_fee_generating, is_interest_related, requires_approval,
    gl_account_code, sort_order, is_active
) VALUES
-- Special rows
(-1, 'UNKNOWN', 'Unknown Transaction', 'Unknown', NULL, 'D',
 TRUE, FALSE, FALSE, FALSE, NULL, 999, FALSE),

-- Deposit Transactions
(1, 'CASH_DEP', 'Cash Deposit', 'Deposit', 'Cash', 'C',
 TRUE, FALSE, FALSE, FALSE, '1001', 10, TRUE),
(2, 'CHECK_DEP', 'Check Deposit', 'Deposit', 'Check', 'C',
 TRUE, FALSE, FALSE, FALSE, '1002', 20, TRUE),
(3, 'DIRECT_DEP', 'Direct Deposit', 'Deposit', 'Electronic', 'C',
 TRUE, FALSE, FALSE, FALSE, '1003', 30, TRUE),
(4, 'MOBILE_DEP', 'Mobile Check Deposit', 'Deposit', 'Check', 'C',
 TRUE, FALSE, FALSE, FALSE, '1004', 40, TRUE),

-- Withdrawal Transactions
(5, 'CASH_WD', 'Cash Withdrawal', 'Withdrawal', 'Cash', 'D',
 TRUE, FALSE, FALSE, FALSE, '2001', 50, TRUE),
(6, 'ATM_WD', 'ATM Withdrawal', 'Withdrawal', 'ATM', 'D',
 TRUE, TRUE, FALSE, FALSE, '2002', 60, TRUE),
(7, 'CHECK_WD', 'Check Written', 'Withdrawal', 'Check', 'D',
 TRUE, FALSE, FALSE, FALSE, '2003', 70, TRUE),

-- Transfer Transactions
(8, 'WIRE_IN', 'Incoming Wire Transfer', 'Transfer', 'Wire', 'C',
 TRUE, TRUE, FALSE, FALSE, '3001', 80, TRUE),
(9, 'WIRE_OUT', 'Outgoing Wire Transfer', 'Transfer', 'Wire', 'D',
 TRUE, TRUE, FALSE, TRUE, '3002', 90, TRUE),
(10, 'ACH_IN', 'ACH Credit', 'Transfer', 'ACH', 'C',
 TRUE, FALSE, FALSE, FALSE, '3003', 100, TRUE),
(11, 'ACH_OUT', 'ACH Debit', 'Transfer', 'ACH', 'D',
 TRUE, FALSE, FALSE, FALSE, '3004', 110, TRUE),
(12, 'TRANSFER_IN', 'Internal Transfer In', 'Transfer', 'Internal', 'C',
 TRUE, FALSE, FALSE, FALSE, '3005', 120, TRUE),
(13, 'TRANSFER_OUT', 'Internal Transfer Out', 'Transfer', 'Internal', 'D',
 TRUE, FALSE, FALSE, FALSE, '3006', 130, TRUE),
(14, 'ZELLE_IN', 'Zelle Payment Received', 'Transfer', 'P2P', 'C',
 TRUE, FALSE, FALSE, FALSE, '3007', 140, TRUE),
(15, 'ZELLE_OUT', 'Zelle Payment Sent', 'Transfer', 'P2P', 'D',
 TRUE, FALSE, FALSE, FALSE, '3008', 150, TRUE),

-- Payment Transactions
(16, 'BILL_PAY', 'Bill Payment', 'Payment', 'Bill Pay', 'D',
 TRUE, FALSE, FALSE, FALSE, '4001', 160, TRUE),
(17, 'POS', 'Point of Sale Purchase', 'Payment', 'Card', 'D',
 TRUE, FALSE, FALSE, FALSE, '4002', 170, TRUE),
(18, 'ONLINE_PUR', 'Online Purchase', 'Payment', 'Card', 'D',
 TRUE, FALSE, FALSE, FALSE, '4003', 180, TRUE),
(19, 'LOAN_PMT', 'Loan Payment', 'Payment', 'Loan', 'D',
 TRUE, FALSE, FALSE, FALSE, '4004', 190, TRUE),
(20, 'MORTGAGE_PMT', 'Mortgage Payment', 'Payment', 'Loan', 'D',
 TRUE, FALSE, FALSE, FALSE, '4005', 200, TRUE),

-- Fee Transactions
(21, 'MONTHLY_FEE', 'Monthly Maintenance Fee', 'Fee', 'Account Fee', 'D',
 TRUE, FALSE, FALSE, FALSE, '5001', 210, TRUE),
(22, 'OVERDRAFT_FEE', 'Overdraft Fee', 'Fee', 'Penalty', 'D',
 TRUE, FALSE, FALSE, FALSE, '5002', 220, TRUE),
(23, 'NSF_FEE', 'NSF Fee', 'Fee', 'Penalty', 'D',
 TRUE, FALSE, FALSE, FALSE, '5003', 230, TRUE),
(24, 'ATM_FEE', 'ATM Fee', 'Fee', 'Transaction Fee', 'D',
 TRUE, FALSE, FALSE, FALSE, '5004', 240, TRUE),
(25, 'WIRE_FEE', 'Wire Transfer Fee', 'Fee', 'Transaction Fee', 'D',
 TRUE, FALSE, FALSE, FALSE, '5005', 250, TRUE),
(26, 'FEE_REFUND', 'Fee Refund', 'Fee', 'Refund', 'C',
 TRUE, FALSE, FALSE, TRUE, '5006', 260, TRUE),

-- Interest Transactions
(27, 'INT_CREDIT', 'Interest Credit', 'Interest', 'Earned', 'C',
 TRUE, FALSE, TRUE, FALSE, '6001', 270, TRUE),
(28, 'INT_DEBIT', 'Interest Charge', 'Interest', 'Charged', 'D',
 TRUE, FALSE, TRUE, FALSE, '6002', 280, TRUE),

-- Adjustment Transactions
(29, 'ADJUSTMENT_CR', 'Credit Adjustment', 'Adjustment', 'Correction', 'C',
 TRUE, FALSE, FALSE, TRUE, '7001', 290, TRUE),
(30, 'ADJUSTMENT_DR', 'Debit Adjustment', 'Adjustment', 'Correction', 'D',
 TRUE, FALSE, FALSE, TRUE, '7002', 300, TRUE),
(31, 'REVERSAL', 'Transaction Reversal', 'Adjustment', 'Reversal', 'C',
 TRUE, FALSE, FALSE, TRUE, '7003', 310, TRUE);

-- Reset sequence
ALTER SEQUENCE banking_dw.dim_transaction_type_transaction_type_key_seq RESTART WITH 32;

