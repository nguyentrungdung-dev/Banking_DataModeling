-- ============================================================================
-- Banking Data Warehouse - Schema Creation
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- This script creates the data warehouse schema and sets up basic configuration.
-- Run this script first before creating any tables.
-- ============================================================================

-- Create the data warehouse schema
CREATE SCHEMA IF NOT EXISTS banking_dw;

-- Set search path for subsequent operations
SET search_path TO banking_dw, public;

-- Add schema comment
COMMENT ON SCHEMA banking_dw IS 'Banking Analytics Data Warehouse - Star Schema implementation for retail banking analytics';

-- ============================================================================
-- Extension setup (if needed)
-- ============================================================================
-- Note: These may require superuser privileges on RDS
-- CREATE EXTENSION IF NOT EXISTS "uuid-ossp";  -- For UUID generation if needed

-- ============================================================================
-- Schema-level configuration comments
-- ============================================================================
-- Architecture: Star Schema
-- Fact Tables: fact_transaction, fact_daily_account_snapshot, fact_monthly_account_summary
-- Dimension Tables: dim_date, dim_customer, dim_account, dim_product, dim_branch, dim_channel, dim_transaction_type
-- SCD Implementation: Type 2 for dim_customer and dim_account; Type 1 for others
-- ============================================================================

