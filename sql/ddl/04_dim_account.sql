-- ============================================================================
-- Banking Data Warehouse - Account Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Stores account attributes with SCD Type 2 for status/rate tracking
-- Grain: One row per account per version
-- SCD Type: Type 2 (full history preservation)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_account CASCADE;

-- ============================================================================
-- Create Account Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_account (
    -- Surrogate Key
    account_key             SERIAL          NOT NULL,
    
    -- Business Key (Natural Key)
    account_number          VARCHAR(20)     NOT NULL,
    
    -- Account Identification
    account_name            VARCHAR(100)    NULL,
    
    -- Account Status
    account_status          VARCHAR(20)     NOT NULL,
    account_type            VARCHAR(30)     NOT NULL,
    
    -- Key Dates
    opening_date            DATE            NOT NULL,
    closing_date            DATE            NULL,
    last_activity_date      DATE            NULL,
    
    -- Interest and Limits
    interest_rate           DECIMAL(7,5)    NULL,
    interest_rate_tier      VARCHAR(20)     NULL,
    credit_limit            DECIMAL(15,2)   NULL,
    overdraft_limit         DECIMAL(15,2)   NULL,
    minimum_balance         DECIMAL(15,2)   NULL,
    
    -- Account Flags
    is_joint_account        BOOLEAN         NOT NULL DEFAULT FALSE,
    is_primary_account      BOOLEAN         NOT NULL DEFAULT FALSE,
    
    -- Statement Configuration
    statement_frequency     VARCHAR(20)     NULL,
    
    -- Foreign Key References (denormalized for query performance)
    product_key             INTEGER         NOT NULL,
    branch_key              INTEGER         NOT NULL,
    primary_customer_key    INTEGER         NOT NULL,
    
    -- SCD Type 2 Control Columns
    effective_date          DATE            NOT NULL,
    expiration_date         DATE            NOT NULL,
    is_current              BOOLEAN         NOT NULL,
    
    -- Audit Columns
    record_source           VARCHAR(50)     NOT NULL,
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_account PRIMARY KEY (account_key),
    CONSTRAINT ck_dim_account_status CHECK (account_status IN ('Active', 'Dormant', 'Closed', 'Frozen', 'Pending', 'Unknown')),
    CONSTRAINT ck_dim_account_type CHECK (account_type IN ('Checking', 'Savings', 'Money Market', 'CD', 'Personal Loan', 'Auto Loan', 'Mortgage', 'Credit Card', 'HELOC', 'Unknown')),
    CONSTRAINT ck_dim_account_statement CHECK (statement_frequency IN ('Monthly', 'Quarterly', 'Annual', 'None') OR statement_frequency IS NULL),
    CONSTRAINT ck_dim_account_dates CHECK (expiration_date >= effective_date),
    CONSTRAINT ck_dim_account_closing CHECK (closing_date IS NULL OR closing_date >= opening_date),
    CONSTRAINT ck_dim_account_interest CHECK (interest_rate IS NULL OR interest_rate >= 0)
);

-- ============================================================================
-- Indexes
-- ============================================================================
-- Business key lookup
CREATE INDEX idx_dim_account_business_key ON banking_dw.dim_account (account_number);

-- Current record lookup
CREATE INDEX idx_dim_account_current ON banking_dw.dim_account (account_number, is_current) 
    WHERE is_current = TRUE;

-- Point-in-time lookup
CREATE INDEX idx_dim_account_effective ON banking_dw.dim_account (account_number, effective_date, expiration_date);

-- Status analysis
CREATE INDEX idx_dim_account_status ON banking_dw.dim_account (account_status) 
    WHERE is_current = TRUE;

-- Product relationship
CREATE INDEX idx_dim_account_product ON banking_dw.dim_account (product_key) 
    WHERE is_current = TRUE;

-- Customer relationship
CREATE INDEX idx_dim_account_customer ON banking_dw.dim_account (primary_customer_key) 
    WHERE is_current = TRUE;

-- Branch relationship
CREATE INDEX idx_dim_account_branch ON banking_dw.dim_account (branch_key) 
    WHERE is_current = TRUE;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_account IS 'Account dimension with SCD Type 2 for tracking status and rate changes over time';

COMMENT ON COLUMN banking_dw.dim_account.account_key IS 'Surrogate key - unique for each version of an account record';
COMMENT ON COLUMN banking_dw.dim_account.account_number IS 'Business key - natural identifier, constant across versions';
COMMENT ON COLUMN banking_dw.dim_account.account_status IS 'Current account status: Active, Dormant, Closed, Frozen, Pending';
COMMENT ON COLUMN banking_dw.dim_account.account_type IS 'Account classification: Checking, Savings, Money Market, CD, Loan types';
COMMENT ON COLUMN banking_dw.dim_account.interest_rate IS 'Current applicable interest rate as decimal (e.g., 0.05 = 5%)';
COMMENT ON COLUMN banking_dw.dim_account.interest_rate_tier IS 'Rate tier classification for tiered interest products';
COMMENT ON COLUMN banking_dw.dim_account.credit_limit IS 'Maximum credit available (for credit products)';
COMMENT ON COLUMN banking_dw.dim_account.overdraft_limit IS 'Overdraft protection limit amount';
COMMENT ON COLUMN banking_dw.dim_account.is_joint_account IS 'TRUE if account has multiple owners';
COMMENT ON COLUMN banking_dw.dim_account.is_primary_account IS 'TRUE if this is the customers designated primary account';
COMMENT ON COLUMN banking_dw.dim_account.product_key IS 'Reference to dim_product for product attributes';
COMMENT ON COLUMN banking_dw.dim_account.branch_key IS 'Reference to dim_branch for home branch';
COMMENT ON COLUMN banking_dw.dim_account.primary_customer_key IS 'Reference to dim_customer for primary account holder';
COMMENT ON COLUMN banking_dw.dim_account.effective_date IS 'SCD2: Date from which this version is valid';
COMMENT ON COLUMN banking_dw.dim_account.expiration_date IS 'SCD2: Date until which this version is valid';
COMMENT ON COLUMN banking_dw.dim_account.is_current IS 'SCD2: TRUE for current active version';

-- ============================================================================
-- Special Rows
-- ============================================================================
-- Insert unknown account row
INSERT INTO banking_dw.dim_account (
    account_key, account_number, account_status, account_type, opening_date,
    product_key, branch_key, primary_customer_key,
    effective_date, expiration_date, is_current, record_source
) VALUES (
    -1, 'UNKNOWN', 'Unknown', 'Unknown', '1900-01-01',
    -1, -1, -1,
    '1900-01-01', '9999-12-31', TRUE, 'SYSTEM'
);

-- Reset sequence
ALTER SEQUENCE banking_dw.dim_account_account_key_seq RESTART WITH 1;

