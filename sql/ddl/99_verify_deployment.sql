-- ============================================================================
-- Banking Data Warehouse - Master DDL Execution Script
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- This script executes all DDL scripts in the correct order.
-- 
-- Note: In PostgreSQL, you cannot use \i (include) in a transaction block
-- when running via psql. For production deployment, use a shell script
-- or run each file individually.
--
-- Execution Order:
-- 1. Schema creation
-- 2. Dimension tables (no dependencies first)
-- 3. Dimension tables (with references)
-- 4. Fact tables (depend on dimensions)
-- ============================================================================

-- When using psql, uncomment these lines:
-- \i 01_create_schema.sql
-- \i 02_dim_date.sql
-- \i 03_dim_customer.sql
-- \i 05_dim_product.sql
-- \i 06_dim_branch.sql
-- \i 07_dim_channel.sql
-- \i 08_dim_transaction_type.sql
-- \i 04_dim_account.sql
-- \i 09_fact_transaction.sql
-- \i 10_fact_daily_account_snapshot.sql
-- \i 11_fact_monthly_account_summary.sql

-- ============================================================================
-- Verification Queries
-- ============================================================================
-- Run these after DDL execution to verify table creation

-- Check all tables exist
SELECT 
    table_schema,
    table_name,
    table_type
FROM information_schema.tables
WHERE table_schema = 'banking_dw'
ORDER BY table_name;

-- Check table row counts
SELECT 'dim_date' as table_name, COUNT(*) as row_count FROM banking_dw.dim_date
UNION ALL
SELECT 'dim_customer', COUNT(*) FROM banking_dw.dim_customer
UNION ALL
SELECT 'dim_account', COUNT(*) FROM banking_dw.dim_account
UNION ALL
SELECT 'dim_product', COUNT(*) FROM banking_dw.dim_product
UNION ALL
SELECT 'dim_branch', COUNT(*) FROM banking_dw.dim_branch
UNION ALL
SELECT 'dim_channel', COUNT(*) FROM banking_dw.dim_channel
UNION ALL
SELECT 'dim_transaction_type', COUNT(*) FROM banking_dw.dim_transaction_type
UNION ALL
SELECT 'fact_transaction', COUNT(*) FROM banking_dw.fact_transaction
UNION ALL
SELECT 'fact_daily_account_snapshot', COUNT(*) FROM banking_dw.fact_daily_account_snapshot
UNION ALL
SELECT 'fact_monthly_account_summary', COUNT(*) FROM banking_dw.fact_monthly_account_summary;

-- Check foreign key constraints
SELECT
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_schema = 'banking_dw'
ORDER BY tc.table_name;

-- Check indexes
SELECT
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'banking_dw'
ORDER BY tablename, indexname;

