-- ============================================================================
-- Banking Data Warehouse - Daily Account Snapshot Fact Table
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Captures end-of-day account state for balance trending
-- Grain: One row per account per day
-- Fact Type: Periodic Snapshot
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.fact_daily_account_snapshot CASCADE;

-- ============================================================================
-- Create Daily Account Snapshot Fact Table
-- ============================================================================
CREATE TABLE banking_dw.fact_daily_account_snapshot (
    -- Surrogate Key
    snapshot_key            BIGSERIAL       NOT NULL,
    
    -- Date Dimension Key
    date_key                INTEGER         NOT NULL,
    
    -- Dimension Foreign Keys
    account_key             INTEGER         NOT NULL,
    customer_key            INTEGER         NOT NULL,
    product_key             INTEGER         NOT NULL,
    branch_key              INTEGER         NOT NULL,
    
    -- Balance Measures (Semi-Additive)
    balance_amount          DECIMAL(15,2)   NOT NULL,
    available_balance_amount DECIMAL(15,2)  NOT NULL,
    hold_amount             DECIMAL(15,2)   NOT NULL DEFAULT 0,
    accrued_interest_amount DECIMAL(15,4)   NOT NULL DEFAULT 0,
    
    -- Activity Measures (Additive)
    transaction_count       INTEGER         NOT NULL DEFAULT 0,
    debit_count             INTEGER         NOT NULL DEFAULT 0,
    credit_count            INTEGER         NOT NULL DEFAULT 0,
    debit_amount            DECIMAL(15,2)   NOT NULL DEFAULT 0,
    credit_amount           DECIMAL(15,2)   NOT NULL DEFAULT 0,
    
    -- Status Snapshot
    account_status          VARCHAR(20)     NOT NULL,
    
    -- Derived Measures
    days_since_last_activity INTEGER        NULL,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_fact_daily_account_snapshot PRIMARY KEY (snapshot_key),
    CONSTRAINT uq_fact_daily_snapshot UNIQUE (date_key, account_key),
    CONSTRAINT fk_fact_daily_snapshot_date FOREIGN KEY (date_key) 
        REFERENCES banking_dw.dim_date(date_key),
    CONSTRAINT fk_fact_daily_snapshot_account FOREIGN KEY (account_key) 
        REFERENCES banking_dw.dim_account(account_key),
    CONSTRAINT fk_fact_daily_snapshot_customer FOREIGN KEY (customer_key) 
        REFERENCES banking_dw.dim_customer(customer_key),
    CONSTRAINT fk_fact_daily_snapshot_product FOREIGN KEY (product_key) 
        REFERENCES banking_dw.dim_product(product_key),
    CONSTRAINT fk_fact_daily_snapshot_branch FOREIGN KEY (branch_key) 
        REFERENCES banking_dw.dim_branch(branch_key),
    CONSTRAINT ck_fact_daily_snapshot_counts CHECK (
        transaction_count >= 0 AND 
        debit_count >= 0 AND 
        credit_count >= 0
    ),
    CONSTRAINT ck_fact_daily_snapshot_amounts CHECK (
        debit_amount >= 0 AND 
        credit_amount >= 0 AND
        hold_amount >= 0
    ),
    CONSTRAINT ck_fact_daily_snapshot_activity CHECK (
        days_since_last_activity IS NULL OR days_since_last_activity >= 0
    )
);

-- ============================================================================
-- Indexes
-- ============================================================================
-- Primary access pattern: by date
CREATE INDEX idx_fact_daily_snapshot_date ON banking_dw.fact_daily_account_snapshot (date_key);

-- Account history queries
CREATE INDEX idx_fact_daily_snapshot_account ON banking_dw.fact_daily_account_snapshot (account_key, date_key);

-- Customer queries
CREATE INDEX idx_fact_daily_snapshot_customer ON banking_dw.fact_daily_account_snapshot (customer_key, date_key);

-- Product analysis
CREATE INDEX idx_fact_daily_snapshot_product ON banking_dw.fact_daily_account_snapshot (product_key, date_key);

-- Branch analysis
CREATE INDEX idx_fact_daily_snapshot_branch ON banking_dw.fact_daily_account_snapshot (branch_key, date_key);

-- Status-based queries
CREATE INDEX idx_fact_daily_snapshot_status ON banking_dw.fact_daily_account_snapshot (account_status, date_key);

-- Balance-based queries (high/low balance accounts)
CREATE INDEX idx_fact_daily_snapshot_balance ON banking_dw.fact_daily_account_snapshot (balance_amount);

-- Dormancy detection
CREATE INDEX idx_fact_daily_snapshot_dormant ON banking_dw.fact_daily_account_snapshot (days_since_last_activity) 
    WHERE days_since_last_activity >= 90;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.fact_daily_account_snapshot IS 'Periodic snapshot fact capturing end-of-day account state for balance trending and point-in-time analysis';

COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.snapshot_key IS 'Surrogate key for snapshot record';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.date_key IS 'Foreign key to dim_date - snapshot date';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.account_key IS 'Foreign key to dim_account (SCD2 - version as of snapshot date)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.customer_key IS 'Foreign key to dim_customer (SCD2 - version as of snapshot date)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.product_key IS 'Foreign key to dim_product';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.branch_key IS 'Foreign key to dim_branch (home branch)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.balance_amount IS 'End-of-day book balance (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.available_balance_amount IS 'Balance available for use after holds (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.hold_amount IS 'Total held/pending funds (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.accrued_interest_amount IS 'Interest accrued but not yet posted (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.transaction_count IS 'Number of transactions on this day (additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.debit_count IS 'Number of debit transactions (additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.credit_count IS 'Number of credit transactions (additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.debit_amount IS 'Total debit amount for the day (additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.credit_amount IS 'Total credit amount for the day (additive)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.account_status IS 'Account status as of snapshot (denormalized for performance)';
COMMENT ON COLUMN banking_dw.fact_daily_account_snapshot.days_since_last_activity IS 'Days since last transaction for dormancy analysis';

-- ============================================================================
-- Partitioning Consideration
-- ============================================================================
-- For production, strongly consider partitioning by month or quarter:
--
-- CREATE TABLE banking_dw.fact_daily_account_snapshot (
--     ...
-- ) PARTITION BY RANGE (date_key);
--
-- CREATE TABLE banking_dw.fact_daily_snapshot_2024q1 PARTITION OF banking_dw.fact_daily_account_snapshot
--     FOR VALUES FROM (20240101) TO (20240401);
-- etc.
--
-- Daily snapshots grow rapidly: accounts × days. Partitioning is essential
-- for managing data volume and enabling partition pruning in queries.

