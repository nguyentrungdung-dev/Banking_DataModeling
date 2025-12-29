-- ============================================================================
-- Banking Data Warehouse - Monthly Account Summary Fact Table
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Pre-aggregated monthly metrics for common reporting patterns
-- Grain: One row per account per month
-- Fact Type: Aggregate Fact (derived from daily snapshots and transactions)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.fact_monthly_account_summary CASCADE;

-- ============================================================================
-- Create Monthly Account Summary Fact Table
-- ============================================================================
CREATE TABLE banking_dw.fact_monthly_account_summary (
    -- Surrogate Key
    monthly_summary_key     BIGSERIAL       NOT NULL,
    
    -- Date Dimension Keys
    month_key               INTEGER         NOT NULL,       -- First day of month
    month_end_date_key      INTEGER         NOT NULL,       -- Last day of month
    
    -- Dimension Foreign Keys
    account_key             INTEGER         NOT NULL,
    customer_key            INTEGER         NOT NULL,
    product_key             INTEGER         NOT NULL,
    branch_key              INTEGER         NOT NULL,
    
    -- Balance Measures (Semi-Additive / Point-in-Time)
    opening_balance_amount  DECIMAL(15,2)   NOT NULL,
    closing_balance_amount  DECIMAL(15,2)   NOT NULL,
    average_daily_balance_amount DECIMAL(15,2) NOT NULL,
    minimum_balance_amount  DECIMAL(15,2)   NOT NULL,
    maximum_balance_amount  DECIMAL(15,2)   NOT NULL,
    
    -- Transaction Measures (Additive)
    total_debit_amount      DECIMAL(15,2)   NOT NULL DEFAULT 0,
    total_credit_amount     DECIMAL(15,2)   NOT NULL DEFAULT 0,
    total_transaction_count INTEGER         NOT NULL DEFAULT 0,
    total_debit_count       INTEGER         NOT NULL DEFAULT 0,
    total_credit_count      INTEGER         NOT NULL DEFAULT 0,
    
    -- Fee and Interest Measures (Additive)
    total_fee_amount        DECIMAL(15,2)   NOT NULL DEFAULT 0,
    interest_earned_amount  DECIMAL(15,4)   NOT NULL DEFAULT 0,
    interest_paid_amount    DECIMAL(15,4)   NOT NULL DEFAULT 0,
    
    -- Activity Measures
    days_with_activity      INTEGER         NOT NULL DEFAULT 0,
    days_in_month           INTEGER         NOT NULL,
    
    -- Status Tracking
    account_status_start    VARCHAR(20)     NOT NULL,
    account_status_end      VARCHAR(20)     NOT NULL,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_fact_monthly_account_summary PRIMARY KEY (monthly_summary_key),
    CONSTRAINT uq_fact_monthly_summary UNIQUE (month_key, account_key),
    CONSTRAINT fk_fact_monthly_summary_month FOREIGN KEY (month_key) 
        REFERENCES banking_dw.dim_date(date_key),
    CONSTRAINT fk_fact_monthly_summary_month_end FOREIGN KEY (month_end_date_key) 
        REFERENCES banking_dw.dim_date(date_key),
    CONSTRAINT fk_fact_monthly_summary_account FOREIGN KEY (account_key) 
        REFERENCES banking_dw.dim_account(account_key),
    CONSTRAINT fk_fact_monthly_summary_customer FOREIGN KEY (customer_key) 
        REFERENCES banking_dw.dim_customer(customer_key),
    CONSTRAINT fk_fact_monthly_summary_product FOREIGN KEY (product_key) 
        REFERENCES banking_dw.dim_product(product_key),
    CONSTRAINT fk_fact_monthly_summary_branch FOREIGN KEY (branch_key) 
        REFERENCES banking_dw.dim_branch(branch_key),
    CONSTRAINT ck_fact_monthly_summary_counts CHECK (
        total_transaction_count >= 0 AND
        total_debit_count >= 0 AND
        total_credit_count >= 0 AND
        days_with_activity >= 0 AND
        days_in_month > 0
    ),
    CONSTRAINT ck_fact_monthly_summary_amounts CHECK (
        total_debit_amount >= 0 AND
        total_credit_amount >= 0 AND
        total_fee_amount >= 0 AND
        interest_earned_amount >= 0 AND
        interest_paid_amount >= 0
    ),
    CONSTRAINT ck_fact_monthly_summary_balance_range CHECK (
        minimum_balance_amount <= maximum_balance_amount
    )
);

-- ============================================================================
-- Indexes
-- ============================================================================
-- Primary access pattern: by month
CREATE INDEX idx_fact_monthly_summary_month ON banking_dw.fact_monthly_account_summary (month_key);

-- Account history
CREATE INDEX idx_fact_monthly_summary_account ON banking_dw.fact_monthly_account_summary (account_key, month_key);

-- Customer analysis
CREATE INDEX idx_fact_monthly_summary_customer ON banking_dw.fact_monthly_account_summary (customer_key, month_key);

-- Product performance
CREATE INDEX idx_fact_monthly_summary_product ON banking_dw.fact_monthly_account_summary (product_key, month_key);

-- Branch performance
CREATE INDEX idx_fact_monthly_summary_branch ON banking_dw.fact_monthly_account_summary (branch_key, month_key);

-- Average balance queries (for profitability)
CREATE INDEX idx_fact_monthly_summary_avg_balance ON banking_dw.fact_monthly_account_summary (average_daily_balance_amount);

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.fact_monthly_account_summary IS 'Aggregate fact table with pre-calculated monthly metrics for common reporting patterns';

COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.monthly_summary_key IS 'Surrogate key for monthly summary record';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.month_key IS 'Foreign key to dim_date - first day of month';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.month_end_date_key IS 'Foreign key to dim_date - last day of month';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.account_key IS 'Foreign key to dim_account';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.customer_key IS 'Foreign key to dim_customer';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.product_key IS 'Foreign key to dim_product';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.branch_key IS 'Foreign key to dim_branch';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.opening_balance_amount IS 'Balance on first day of month (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.closing_balance_amount IS 'Balance on last day of month (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.average_daily_balance_amount IS 'Mean of daily balances - used for interest calculations (semi-additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.minimum_balance_amount IS 'Lowest balance during month (non-additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.maximum_balance_amount IS 'Highest balance during month (non-additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.total_debit_amount IS 'Sum of all debits in month (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.total_credit_amount IS 'Sum of all credits in month (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.total_transaction_count IS 'Count of all transactions (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.total_fee_amount IS 'Sum of fees charged (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.interest_earned_amount IS 'Interest credited for deposit accounts (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.interest_paid_amount IS 'Interest charged for loan accounts (additive)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.days_with_activity IS 'Number of days with at least one transaction (additive across accounts)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.days_in_month IS 'Calendar days in the month (28-31)';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.account_status_start IS 'Account status on first day of month';
COMMENT ON COLUMN banking_dw.fact_monthly_account_summary.account_status_end IS 'Account status on last day of month';

-- ============================================================================
-- Aggregation Stored Procedure
-- ============================================================================
-- This procedure aggregates daily snapshots into monthly summaries
CREATE OR REPLACE FUNCTION banking_dw.populate_monthly_summary(
    p_year INTEGER,
    p_month INTEGER
)
RETURNS INTEGER AS $$
DECLARE
    v_month_start DATE;
    v_month_end DATE;
    v_month_key INTEGER;
    v_month_end_key INTEGER;
    v_rows_inserted INTEGER;
BEGIN
    -- Calculate month boundaries
    v_month_start := MAKE_DATE(p_year, p_month, 1);
    v_month_end := (v_month_start + INTERVAL '1 month - 1 day')::DATE;
    v_month_key := TO_CHAR(v_month_start, 'YYYYMMDD')::INTEGER;
    v_month_end_key := TO_CHAR(v_month_end, 'YYYYMMDD')::INTEGER;
    
    -- Delete existing data for this month (idempotent)
    DELETE FROM banking_dw.fact_monthly_account_summary 
    WHERE month_key = v_month_key;
    
    -- Insert aggregated data
    INSERT INTO banking_dw.fact_monthly_account_summary (
        month_key,
        month_end_date_key,
        account_key,
        customer_key,
        product_key,
        branch_key,
        opening_balance_amount,
        closing_balance_amount,
        average_daily_balance_amount,
        minimum_balance_amount,
        maximum_balance_amount,
        total_debit_amount,
        total_credit_amount,
        total_transaction_count,
        total_debit_count,
        total_credit_count,
        total_fee_amount,
        interest_earned_amount,
        interest_paid_amount,
        days_with_activity,
        days_in_month,
        account_status_start,
        account_status_end
    )
    SELECT
        v_month_key,
        v_month_end_key,
        s.account_key,
        s.customer_key,
        s.product_key,
        s.branch_key,
        -- Opening balance (first day)
        FIRST_VALUE(s.balance_amount) OVER (
            PARTITION BY s.account_key 
            ORDER BY s.date_key
        ),
        -- Closing balance (last day)
        LAST_VALUE(s.balance_amount) OVER (
            PARTITION BY s.account_key 
            ORDER BY s.date_key
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ),
        AVG(s.balance_amount),
        MIN(s.balance_amount),
        MAX(s.balance_amount),
        SUM(s.debit_amount),
        SUM(s.credit_amount),
        SUM(s.transaction_count),
        SUM(s.debit_count),
        SUM(s.credit_count),
        0, -- Fee amount would need to be joined from transactions
        0, -- Interest earned would need separate calculation
        0, -- Interest paid would need separate calculation
        SUM(CASE WHEN s.transaction_count > 0 THEN 1 ELSE 0 END),
        v_month_end - v_month_start + 1,
        FIRST_VALUE(s.account_status) OVER (
            PARTITION BY s.account_key 
            ORDER BY s.date_key
        ),
        LAST_VALUE(s.account_status) OVER (
            PARTITION BY s.account_key 
            ORDER BY s.date_key
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        )
    FROM banking_dw.fact_daily_account_snapshot s
    JOIN banking_dw.dim_date d ON s.date_key = d.date_key
    WHERE d.full_date BETWEEN v_month_start AND v_month_end
    GROUP BY 
        s.account_key,
        s.customer_key,
        s.product_key,
        s.branch_key,
        s.balance_amount,
        s.account_status,
        s.date_key;
    
    GET DIAGNOSTICS v_rows_inserted = ROW_COUNT;
    
    RETURN v_rows_inserted;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION banking_dw.populate_monthly_summary IS 'Aggregates daily account snapshots into monthly summary for specified month';

