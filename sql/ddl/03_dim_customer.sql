-- ============================================================================
-- Banking Data Warehouse - Customer Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Stores customer attributes with SCD Type 2 historical tracking
-- Grain: One row per customer per version (attribute change creates new row)
-- SCD Type: Type 2 (full history preservation)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_customer CASCADE;

-- ============================================================================
-- Create Customer Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_customer (
    -- Surrogate Key
    customer_key            SERIAL          NOT NULL,
    
    -- Business Key (Natural Key)
    customer_id             VARCHAR(20)     NOT NULL,
    
    -- Customer Identity
    customer_full_name      VARCHAR(200)    NOT NULL,
    customer_first_name     VARCHAR(100)    NULL,
    customer_last_name      VARCHAR(100)    NULL,
    
    -- Customer Classification
    customer_type           VARCHAR(20)     NOT NULL,
    customer_segment        VARCHAR(30)     NOT NULL,
    customer_status         VARCHAR(20)     NOT NULL,
    
    -- Demographics
    gender                  CHAR(1)         NULL,
    birth_date              DATE            NULL,
    age_band                VARCHAR(20)     NULL,
    income_band             VARCHAR(30)     NULL,
    
    -- Address Information
    address_line_1          VARCHAR(200)    NULL,
    address_line_2          VARCHAR(200)    NULL,
    city                    VARCHAR(100)    NULL,
    state_province          VARCHAR(50)     NULL,
    postal_code             VARCHAR(20)     NULL,
    country                 VARCHAR(50)     NOT NULL DEFAULT 'United States',
    
    -- Contact Information
    email_address           VARCHAR(200)    NULL,
    phone_number            VARCHAR(20)     NULL,
    
    -- Relationship Attributes
    acquisition_date        DATE            NOT NULL,
    acquisition_channel     VARCHAR(30)     NULL,
    
    -- Risk Classification
    risk_rating             VARCHAR(10)     NULL,
    
    -- SCD Type 2 Control Columns
    effective_date          DATE            NOT NULL,
    expiration_date         DATE            NOT NULL,
    is_current              BOOLEAN         NOT NULL,
    
    -- Audit Columns
    record_source           VARCHAR(50)     NOT NULL,
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_customer PRIMARY KEY (customer_key),
    CONSTRAINT ck_dim_customer_type CHECK (customer_type IN ('Individual', 'Business')),
    CONSTRAINT ck_dim_customer_segment CHECK (customer_segment IN ('Mass Market', 'Affluent', 'High Net Worth', 'Premier', 'Unknown')),
    CONSTRAINT ck_dim_customer_status CHECK (customer_status IN ('Active', 'Inactive', 'Closed', 'Deceased', 'Unknown')),
    CONSTRAINT ck_dim_customer_gender CHECK (gender IN ('M', 'F', 'O') OR gender IS NULL),
    CONSTRAINT ck_dim_customer_dates CHECK (expiration_date >= effective_date)
);

-- ============================================================================
-- Indexes
-- ============================================================================
-- Business key lookup (most common access pattern)
CREATE INDEX idx_dim_customer_business_key ON banking_dw.dim_customer (customer_id);

-- Current record lookup
CREATE INDEX idx_dim_customer_current ON banking_dw.dim_customer (customer_id, is_current) 
    WHERE is_current = TRUE;

-- Point-in-time lookup (for SCD2 queries)
CREATE INDEX idx_dim_customer_effective ON banking_dw.dim_customer (customer_id, effective_date, expiration_date);

-- Segment analysis
CREATE INDEX idx_dim_customer_segment ON banking_dw.dim_customer (customer_segment) 
    WHERE is_current = TRUE;

-- Geographic analysis
CREATE INDEX idx_dim_customer_geography ON banking_dw.dim_customer (country, state_province, city) 
    WHERE is_current = TRUE;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_customer IS 'Customer dimension with SCD Type 2 implementation for tracking historical changes';

COMMENT ON COLUMN banking_dw.dim_customer.customer_key IS 'Surrogate key - unique for each version of a customer record';
COMMENT ON COLUMN banking_dw.dim_customer.customer_id IS 'Business key - natural identifier from source system, constant across versions';
COMMENT ON COLUMN banking_dw.dim_customer.customer_segment IS 'Value-based customer classification: Mass Market, Affluent, High Net Worth, Premier';
COMMENT ON COLUMN banking_dw.dim_customer.age_band IS 'Derived age range: 18-25, 26-35, 36-45, 46-55, 56-65, 65+';
COMMENT ON COLUMN banking_dw.dim_customer.income_band IS 'Income classification: <25K, 25K-50K, 50K-75K, 75K-100K, 100K-150K, 150K+';
COMMENT ON COLUMN banking_dw.dim_customer.acquisition_channel IS 'Channel through which customer was acquired: Branch, Online, Referral, Marketing Campaign';
COMMENT ON COLUMN banking_dw.dim_customer.effective_date IS 'SCD2: Date from which this version of the record is valid';
COMMENT ON COLUMN banking_dw.dim_customer.expiration_date IS 'SCD2: Date until which this version is valid (9999-12-31 for current)';
COMMENT ON COLUMN banking_dw.dim_customer.is_current IS 'SCD2: TRUE indicates this is the current active version';
COMMENT ON COLUMN banking_dw.dim_customer.record_source IS 'Identifier of the source system providing this data';

-- ============================================================================
-- Special Rows
-- ============================================================================
-- Insert unknown customer row (for handling NULL/missing customer references)
INSERT INTO banking_dw.dim_customer (
    customer_key, customer_id, customer_full_name, customer_type, customer_segment,
    customer_status, country, acquisition_date, effective_date, expiration_date,
    is_current, record_source
) VALUES (
    -1, 'UNKNOWN', 'Unknown Customer', 'Individual', 'Unknown',
    'Unknown', 'Unknown', '1900-01-01', '1900-01-01', '9999-12-31',
    TRUE, 'SYSTEM'
);

-- Reset sequence to account for manually inserted row
ALTER SEQUENCE banking_dw.dim_customer_customer_key_seq RESTART WITH 1;

