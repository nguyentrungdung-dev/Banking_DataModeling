-- ============================================================================
-- Banking Data Warehouse - Transaction Fact Table
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Captures individual financial transactions at atomic level
-- Grain: One row per transaction
-- Fact Type: Transaction (accumulating events)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.fact_transaction CASCADE;

-- ============================================================================
-- Create Transaction Fact Table
-- ============================================================================
CREATE TABLE banking_dw.fact_transaction (
    -- Surrogate Key
    transaction_key         BIGSERIAL       NOT NULL,
    
    -- Business Key (Degenerate Dimension)
    transaction_id          VARCHAR(30)     NOT NULL,
    
    -- Date/Time Dimension Keys
    transaction_date_key    INTEGER         NOT NULL,
    transaction_time        TIME            NOT NULL,
    
    -- Dimension Foreign Keys
    account_key             INTEGER         NOT NULL,
    customer_key            INTEGER         NOT NULL,
    product_key             INTEGER         NOT NULL,
    branch_key              INTEGER         NOT NULL,
    channel_key             INTEGER         NOT NULL,
    transaction_type_key    INTEGER         NOT NULL,
    
    -- Measures (Additive)
    transaction_amount      DECIMAL(15,2)   NOT NULL,
    fee_amount              DECIMAL(10,2)   NOT NULL DEFAULT 0,
    
    -- Measures (Non-Additive)
    running_balance_amount  DECIMAL(15,2)   NULL,
    
    -- Degenerate Dimensions / Descriptive Attributes
    transaction_description VARCHAR(200)    NULL,
    reference_number        VARCHAR(50)     NULL,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_fact_transaction PRIMARY KEY (transaction_key),
    CONSTRAINT uq_fact_transaction_id UNIQUE (transaction_id),
    CONSTRAINT fk_fact_transaction_date FOREIGN KEY (transaction_date_key) 
        REFERENCES banking_dw.dim_date(date_key),
    CONSTRAINT fk_fact_transaction_account FOREIGN KEY (account_key) 
        REFERENCES banking_dw.dim_account(account_key),
    CONSTRAINT fk_fact_transaction_customer FOREIGN KEY (customer_key) 
        REFERENCES banking_dw.dim_customer(customer_key),
    CONSTRAINT fk_fact_transaction_product FOREIGN KEY (product_key) 
        REFERENCES banking_dw.dim_product(product_key),
    CONSTRAINT fk_fact_transaction_branch FOREIGN KEY (branch_key) 
        REFERENCES banking_dw.dim_branch(branch_key),
    CONSTRAINT fk_fact_transaction_channel FOREIGN KEY (channel_key) 
        REFERENCES banking_dw.dim_channel(channel_key),
    CONSTRAINT fk_fact_transaction_type FOREIGN KEY (transaction_type_key) 
        REFERENCES banking_dw.dim_transaction_type(transaction_type_key),
    CONSTRAINT ck_fact_transaction_amount CHECK (transaction_amount >= 0),
    CONSTRAINT ck_fact_transaction_fee CHECK (fee_amount >= 0)
);

-- ============================================================================
-- Indexes
-- ============================================================================
-- Primary access patterns
CREATE INDEX idx_fact_transaction_date ON banking_dw.fact_transaction (transaction_date_key);
CREATE INDEX idx_fact_transaction_date_account ON banking_dw.fact_transaction (transaction_date_key, account_key);

-- Account-centric queries
CREATE INDEX idx_fact_transaction_account ON banking_dw.fact_transaction (account_key);
CREATE INDEX idx_fact_transaction_account_date ON banking_dw.fact_transaction (account_key, transaction_date_key);

-- Customer-centric queries
CREATE INDEX idx_fact_transaction_customer ON banking_dw.fact_transaction (customer_key);

-- Channel analysis
CREATE INDEX idx_fact_transaction_channel ON banking_dw.fact_transaction (channel_key, transaction_date_key);

-- Transaction type analysis
CREATE INDEX idx_fact_transaction_type ON banking_dw.fact_transaction (transaction_type_key, transaction_date_key);

-- Branch analysis
CREATE INDEX idx_fact_transaction_branch ON banking_dw.fact_transaction (branch_key, transaction_date_key);

-- High-value transaction queries
CREATE INDEX idx_fact_transaction_high_value ON banking_dw.fact_transaction (transaction_amount) 
    WHERE transaction_amount >= 10000;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.fact_transaction IS 'Transaction fact table capturing individual banking transactions at atomic grain';

COMMENT ON COLUMN banking_dw.fact_transaction.transaction_key IS 'Surrogate key for transaction fact';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_id IS 'Business key - source system transaction identifier';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_date_key IS 'Foreign key to dim_date for transaction date';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_time IS 'Time of transaction (not dimensional due to high cardinality)';
COMMENT ON COLUMN banking_dw.fact_transaction.account_key IS 'Foreign key to dim_account (SCD2 - version at transaction time)';
COMMENT ON COLUMN banking_dw.fact_transaction.customer_key IS 'Foreign key to dim_customer (SCD2 - version at transaction time)';
COMMENT ON COLUMN banking_dw.fact_transaction.product_key IS 'Foreign key to dim_product';
COMMENT ON COLUMN banking_dw.fact_transaction.branch_key IS 'Foreign key to dim_branch (transaction location or home branch)';
COMMENT ON COLUMN banking_dw.fact_transaction.channel_key IS 'Foreign key to dim_channel';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_type_key IS 'Foreign key to dim_transaction_type';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_amount IS 'Transaction value (absolute, always positive)';
COMMENT ON COLUMN banking_dw.fact_transaction.fee_amount IS 'Associated fee amount (0 if no fee)';
COMMENT ON COLUMN banking_dw.fact_transaction.running_balance_amount IS 'Account balance after transaction (non-additive)';
COMMENT ON COLUMN banking_dw.fact_transaction.transaction_description IS 'Transaction memo or description';
COMMENT ON COLUMN banking_dw.fact_transaction.reference_number IS 'External reference (check number, wire reference, etc.)';

-- ============================================================================
-- Partitioning Consideration
-- ============================================================================
-- For production with large transaction volumes, consider partitioning by date:
--
-- CREATE TABLE banking_dw.fact_transaction (
--     ...
-- ) PARTITION BY RANGE (transaction_date_key);
--
-- CREATE TABLE banking_dw.fact_transaction_y2024 PARTITION OF banking_dw.fact_transaction
--     FOR VALUES FROM (20240101) TO (20250101);
--
-- This is commented out as partitioning strategy depends on data volume and 
-- query patterns. Implement based on actual requirements.

