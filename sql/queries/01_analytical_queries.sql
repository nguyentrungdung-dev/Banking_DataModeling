-- ============================================================================
-- Banking Data Warehouse - Analytical Query Examples
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- This file contains sample analytical queries demonstrating the Star Schema
-- capabilities. These queries address the business requirements defined in
-- the requirements document.
-- ============================================================================

SET search_path TO banking_dw, public;

-- ============================================================================
-- CUSTOMER ANALYTICS
-- ============================================================================

-- CA-001: Customer Segmentation - Distribution across segments over time
-- How are customers distributed across segments by acquisition month?
SELECT 
    d.year_number,
    d.month_number,
    c.customer_segment,
    COUNT(DISTINCT c.customer_id) AS customer_count,
    ROUND(COUNT(DISTINCT c.customer_id) * 100.0 / 
          SUM(COUNT(DISTINCT c.customer_id)) OVER (PARTITION BY d.year_number, d.month_number), 2) AS segment_pct
FROM banking_dw.dim_customer c
JOIN banking_dw.dim_date d ON c.acquisition_date = d.full_date
WHERE c.is_current = TRUE
GROUP BY d.year_number, d.month_number, c.customer_segment
ORDER BY d.year_number, d.month_number, customer_count DESC;


-- CA-002: Customer Lifetime Value - Total revenue per customer
-- What is the total fee revenue per customer across all accounts?
SELECT 
    c.customer_id,
    c.customer_full_name,
    c.customer_segment,
    SUM(t.fee_amount) AS total_fee_revenue,
    COUNT(DISTINCT t.account_key) AS account_count,
    COUNT(t.transaction_key) AS transaction_count,
    SUM(t.transaction_amount) AS total_transaction_volume
FROM banking_dw.dim_customer c
JOIN banking_dw.fact_transaction t ON c.customer_key = t.customer_key
WHERE c.is_current = TRUE
GROUP BY c.customer_id, c.customer_full_name, c.customer_segment
ORDER BY total_fee_revenue DESC
LIMIT 100;


-- CA-003: Geographic Distribution - Customer density by state
SELECT 
    c.state_province,
    c.customer_segment,
    COUNT(DISTINCT c.customer_id) AS customer_count,
    COUNT(DISTINCT a.account_key) AS account_count
FROM banking_dw.dim_customer c
LEFT JOIN banking_dw.dim_account a ON c.customer_key = a.primary_customer_key 
    AND a.is_current = TRUE
WHERE c.is_current = TRUE
    AND c.country = 'United States'
GROUP BY c.state_province, c.customer_segment
ORDER BY c.state_province, customer_count DESC;


-- ============================================================================
-- ACCOUNT ANALYTICS
-- ============================================================================

-- AC-001: Account Balance Trends - Average balances by product over time
SELECT 
    d.year_number,
    d.month_number,
    p.product_category,
    p.product_subcategory,
    COUNT(DISTINCT s.account_key) AS account_count,
    ROUND(AVG(s.balance_amount), 2) AS avg_balance,
    ROUND(SUM(s.balance_amount), 2) AS total_balances
FROM banking_dw.fact_daily_account_snapshot s
JOIN banking_dw.dim_date d ON s.date_key = d.date_key
JOIN banking_dw.dim_product p ON s.product_key = p.product_key
WHERE d.is_month_end = TRUE  -- Month-end snapshots only
GROUP BY d.year_number, d.month_number, p.product_category, p.product_subcategory
ORDER BY d.year_number, d.month_number, p.product_category;


-- AC-002: Dormant Account Detection - Accounts with no activity for 90+ days
SELECT 
    a.account_number,
    c.customer_full_name,
    p.product_name,
    b.branch_name,
    s.balance_amount,
    s.days_since_last_activity,
    a.last_activity_date
FROM banking_dw.fact_daily_account_snapshot s
JOIN banking_dw.dim_account a ON s.account_key = a.account_key
JOIN banking_dw.dim_customer c ON s.customer_key = c.customer_key
JOIN banking_dw.dim_product p ON s.product_key = p.product_key
JOIN banking_dw.dim_branch b ON s.branch_key = b.branch_key
JOIN banking_dw.dim_date d ON s.date_key = d.date_key
WHERE d.full_date = CURRENT_DATE - INTERVAL '1 day'  -- Latest snapshot
    AND s.days_since_last_activity >= 90
    AND a.account_status = 'Active'
    AND a.is_current = TRUE
ORDER BY s.balance_amount DESC;


-- AC-005: Multi-Account Relationships - Products per customer
SELECT 
    c.customer_segment,
    ROUND(AVG(product_count), 2) AS avg_products_per_customer,
    MAX(product_count) AS max_products,
    COUNT(*) AS customer_count
FROM (
    SELECT 
        a.primary_customer_key,
        COUNT(DISTINCT a.product_key) AS product_count
    FROM banking_dw.dim_account a
    WHERE a.is_current = TRUE
        AND a.account_status = 'Active'
    GROUP BY a.primary_customer_key
) accounts
JOIN banking_dw.dim_customer c ON accounts.primary_customer_key = c.customer_key
WHERE c.is_current = TRUE
GROUP BY c.customer_segment
ORDER BY avg_products_per_customer DESC;


-- ============================================================================
-- TRANSACTION ANALYTICS
-- ============================================================================

-- TX-001: Transaction Volume Analysis - Daily volumes by type
SELECT 
    d.full_date,
    d.day_of_week_name,
    tt.transaction_category,
    COUNT(t.transaction_key) AS transaction_count,
    SUM(t.transaction_amount) AS total_amount,
    ROUND(AVG(t.transaction_amount), 2) AS avg_amount
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
JOIN banking_dw.dim_transaction_type tt ON t.transaction_type_key = tt.transaction_type_key
WHERE d.year_number = 2024
    AND d.month_number = 12
GROUP BY d.full_date, d.day_of_week_name, tt.transaction_category
ORDER BY d.full_date, transaction_count DESC;


-- TX-003: Channel Performance - Transaction patterns by channel
SELECT 
    ch.channel_name,
    ch.channel_category,
    d.month_name,
    COUNT(t.transaction_key) AS transaction_count,
    SUM(t.transaction_amount) AS total_amount,
    ROUND(AVG(t.transaction_amount), 2) AS avg_amount,
    SUM(t.fee_amount) AS fee_revenue
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_channel ch ON t.channel_key = ch.channel_key
JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
WHERE d.year_number = 2024
GROUP BY ch.channel_name, ch.channel_category, d.month_number, d.month_name
ORDER BY d.month_number, transaction_count DESC;


-- TX-005: Fee Revenue Analysis - Fees by transaction type and segment
SELECT 
    c.customer_segment,
    tt.transaction_type_name,
    COUNT(t.transaction_key) AS transaction_count,
    SUM(t.fee_amount) AS total_fees,
    ROUND(AVG(t.fee_amount), 2) AS avg_fee
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_customer c ON t.customer_key = c.customer_key
JOIN banking_dw.dim_transaction_type tt ON t.transaction_type_key = tt.transaction_type_key
WHERE t.fee_amount > 0
GROUP BY c.customer_segment, tt.transaction_type_name
ORDER BY c.customer_segment, total_fees DESC;


-- Digital vs Physical Channel Analysis
SELECT 
    ch.channel_category,
    d.year_number,
    d.quarter_number,
    COUNT(t.transaction_key) AS transaction_count,
    SUM(t.transaction_amount) AS total_amount,
    ROUND(COUNT(t.transaction_key) * 100.0 / 
          SUM(COUNT(t.transaction_key)) OVER (PARTITION BY d.year_number, d.quarter_number), 2) AS channel_pct
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_channel ch ON t.channel_key = ch.channel_key
JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
WHERE ch.channel_category IN ('Physical', 'Digital')
GROUP BY ch.channel_category, d.year_number, d.quarter_number
ORDER BY d.year_number, d.quarter_number, channel_pct DESC;


-- ============================================================================
-- PRODUCT PERFORMANCE
-- ============================================================================

-- PP-001: Product Profitability - Fee and interest by product
SELECT 
    p.product_category,
    p.product_subcategory,
    p.product_name,
    COUNT(DISTINCT m.account_key) AS account_count,
    SUM(m.total_fee_amount) AS annual_fee_revenue,
    SUM(m.interest_earned_amount) AS annual_interest_paid,
    SUM(m.interest_paid_amount) AS annual_interest_earned,
    ROUND(AVG(m.average_daily_balance_amount), 2) AS avg_balance
FROM banking_dw.fact_monthly_account_summary m
JOIN banking_dw.dim_product p ON m.product_key = p.product_key
JOIN banking_dw.dim_date d ON m.month_key = d.date_key
WHERE d.year_number = 2024
GROUP BY p.product_category, p.product_subcategory, p.product_name
ORDER BY annual_fee_revenue DESC;


-- PP-003: Cross-Sell Analysis - Common product combinations
SELECT 
    p1.product_subcategory AS product_1,
    p2.product_subcategory AS product_2,
    COUNT(DISTINCT a1.primary_customer_key) AS customer_count
FROM banking_dw.dim_account a1
JOIN banking_dw.dim_account a2 ON a1.primary_customer_key = a2.primary_customer_key
    AND a1.account_key < a2.account_key  -- Avoid duplicates
JOIN banking_dw.dim_product p1 ON a1.product_key = p1.product_key
JOIN banking_dw.dim_product p2 ON a2.product_key = p2.product_key
WHERE a1.is_current = TRUE
    AND a2.is_current = TRUE
    AND a1.account_status = 'Active'
    AND a2.account_status = 'Active'
    AND p1.product_subcategory != p2.product_subcategory
GROUP BY p1.product_subcategory, p2.product_subcategory
HAVING COUNT(DISTINCT a1.primary_customer_key) >= 10
ORDER BY customer_count DESC
LIMIT 20;


-- ============================================================================
-- TIME-BASED FINANCIAL METRICS
-- ============================================================================

-- TM-001: Month-End Balances - Total deposits by product
SELECT 
    d.year_number,
    d.month_number,
    d.full_date AS month_end_date,
    p.product_category,
    SUM(s.balance_amount) AS total_balance,
    COUNT(DISTINCT s.account_key) AS account_count
FROM banking_dw.fact_daily_account_snapshot s
JOIN banking_dw.dim_date d ON s.date_key = d.date_key
JOIN banking_dw.dim_product p ON s.product_key = p.product_key
WHERE d.is_month_end = TRUE
    AND p.product_category = 'Deposit'
GROUP BY d.year_number, d.month_number, d.full_date, p.product_category
ORDER BY d.year_number, d.month_number;


-- TM-002: Year-over-Year Comparison
WITH monthly_metrics AS (
    SELECT 
        d.year_number,
        d.month_number,
        SUM(m.total_transaction_count) AS transaction_count,
        SUM(m.total_debit_amount + m.total_credit_amount) AS transaction_volume,
        SUM(m.total_fee_amount) AS fee_revenue
    FROM banking_dw.fact_monthly_account_summary m
    JOIN banking_dw.dim_date d ON m.month_key = d.date_key
    GROUP BY d.year_number, d.month_number
)
SELECT 
    curr.year_number AS current_year,
    curr.month_number,
    curr.transaction_count AS current_transactions,
    prev.transaction_count AS prior_year_transactions,
    ROUND((curr.transaction_count - prev.transaction_count) * 100.0 / 
          NULLIF(prev.transaction_count, 0), 2) AS yoy_change_pct,
    curr.fee_revenue AS current_fee_revenue,
    prev.fee_revenue AS prior_fee_revenue
FROM monthly_metrics curr
LEFT JOIN monthly_metrics prev 
    ON curr.month_number = prev.month_number 
    AND curr.year_number = prev.year_number + 1
WHERE curr.year_number = 2024
ORDER BY curr.month_number;


-- ============================================================================
-- BRANCH PERFORMANCE
-- ============================================================================

-- Branch Performance Summary
SELECT 
    b.region,
    b.branch_name,
    COUNT(DISTINCT a.account_key) AS accounts,
    COUNT(DISTINCT a.primary_customer_key) AS customers,
    SUM(CASE WHEN t.transaction_date_key IS NOT NULL THEN 1 ELSE 0 END) AS transactions,
    COALESCE(SUM(t.fee_amount), 0) AS fee_revenue
FROM banking_dw.dim_branch b
LEFT JOIN banking_dw.dim_account a ON b.branch_key = a.branch_key AND a.is_current = TRUE
LEFT JOIN banking_dw.fact_transaction t ON a.account_key = t.account_key
WHERE b.is_active = TRUE
GROUP BY b.region, b.branch_name
ORDER BY b.region, fee_revenue DESC;


-- ============================================================================
-- SCD TYPE 2 POINT-IN-TIME QUERIES
-- ============================================================================

-- Query customer segment as of a specific date
-- "What segment was customer CUS-2020-000001 in on 2023-06-15?"
SELECT 
    customer_id,
    customer_full_name,
    customer_segment,
    customer_status,
    effective_date,
    expiration_date
FROM banking_dw.dim_customer
WHERE customer_id = 'CUS-2020-000001'
    AND effective_date <= '2023-06-15'
    AND expiration_date >= '2023-06-15';


-- Customer segment history - all versions
SELECT 
    customer_id,
    customer_segment,
    effective_date,
    expiration_date,
    is_current
FROM banking_dw.dim_customer
WHERE customer_id = 'CUS-2020-000001'
ORDER BY effective_date;


-- ============================================================================
-- OPERATIONAL METRICS
-- ============================================================================

-- Daily transaction summary (for operational dashboard)
SELECT 
    d.full_date,
    ch.channel_category,
    tt.transaction_category,
    COUNT(*) AS txn_count,
    SUM(t.transaction_amount) AS total_amount,
    SUM(t.fee_amount) AS fee_amount,
    ROUND(AVG(t.transaction_amount), 2) AS avg_amount
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
JOIN banking_dw.dim_channel ch ON t.channel_key = ch.channel_key
JOIN banking_dw.dim_transaction_type tt ON t.transaction_type_key = tt.transaction_type_key
WHERE d.full_date >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY d.full_date, ch.channel_category, tt.transaction_category
ORDER BY d.full_date DESC, txn_count DESC;


-- ============================================================================
-- DATA QUALITY CHECKS
-- ============================================================================

-- Check for orphaned foreign keys in fact_transaction
SELECT 'Missing date_key' AS issue, COUNT(*) AS count
FROM banking_dw.fact_transaction t
LEFT JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
WHERE d.date_key IS NULL

UNION ALL

SELECT 'Missing account_key', COUNT(*)
FROM banking_dw.fact_transaction t
LEFT JOIN banking_dw.dim_account a ON t.account_key = a.account_key
WHERE a.account_key IS NULL

UNION ALL

SELECT 'Missing customer_key', COUNT(*)
FROM banking_dw.fact_transaction t
LEFT JOIN banking_dw.dim_customer c ON t.customer_key = c.customer_key
WHERE c.customer_key IS NULL;


-- Check date dimension completeness
SELECT 
    MIN(full_date) AS earliest_date,
    MAX(full_date) AS latest_date,
    COUNT(*) AS total_days,
    COUNT(*) - (MAX(full_date) - MIN(full_date) + 1) AS missing_days
FROM banking_dw.dim_date
WHERE date_key > 0;

