-- ============================================================================
-- Banking Data Warehouse - Product Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Categorizes banking products with hierarchical structure
-- Grain: One row per product
-- SCD Type: Type 1 (overwrite changes)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_product CASCADE;

-- ============================================================================
-- Create Product Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_product (
    -- Surrogate Key
    product_key             SERIAL          NOT NULL,
    
    -- Business Key
    product_code            VARCHAR(20)     NOT NULL,
    
    -- Product Identification
    product_name            VARCHAR(100)    NOT NULL,
    product_description     VARCHAR(500)    NULL,
    
    -- Product Hierarchy
    product_category        VARCHAR(50)     NOT NULL,
    product_subcategory     VARCHAR(50)     NOT NULL,
    product_group           VARCHAR(50)     NULL,
    
    -- Product Characteristics
    is_interest_bearing     BOOLEAN         NOT NULL DEFAULT FALSE,
    is_fee_based            BOOLEAN         NOT NULL DEFAULT FALSE,
    is_active               BOOLEAN         NOT NULL DEFAULT TRUE,
    
    -- Financial Terms
    minimum_opening_balance DECIMAL(15,2)   NULL,
    monthly_fee             DECIMAL(10,2)   NULL,
    
    -- Product Lifecycle
    launch_date             DATE            NULL,
    retirement_date         DATE            NULL,
    
    -- Regulatory Classification
    regulatory_category     VARCHAR(50)     NULL,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_product PRIMARY KEY (product_key),
    CONSTRAINT uq_dim_product_code UNIQUE (product_code),
    CONSTRAINT ck_dim_product_category CHECK (product_category IN ('Deposit', 'Loan', 'Card', 'Investment', 'Service', 'Unknown')),
    CONSTRAINT ck_dim_product_lifecycle CHECK (retirement_date IS NULL OR retirement_date >= launch_date)
);

-- ============================================================================
-- Indexes
-- ============================================================================
CREATE INDEX idx_dim_product_category ON banking_dw.dim_product (product_category);
CREATE INDEX idx_dim_product_subcategory ON banking_dw.dim_product (product_subcategory);
CREATE INDEX idx_dim_product_active ON banking_dw.dim_product (is_active) WHERE is_active = TRUE;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_product IS 'Product dimension containing banking product attributes and hierarchy';

COMMENT ON COLUMN banking_dw.dim_product.product_key IS 'Surrogate key for product';
COMMENT ON COLUMN banking_dw.dim_product.product_code IS 'Business key - unique product identifier';
COMMENT ON COLUMN banking_dw.dim_product.product_category IS 'Top-level product classification: Deposit, Loan, Card, Investment, Service';
COMMENT ON COLUMN banking_dw.dim_product.product_subcategory IS 'Second-level classification within category';
COMMENT ON COLUMN banking_dw.dim_product.product_group IS 'Optional third-level grouping';
COMMENT ON COLUMN banking_dw.dim_product.is_interest_bearing IS 'TRUE if product earns or charges interest';
COMMENT ON COLUMN banking_dw.dim_product.is_fee_based IS 'TRUE if product has associated fees';
COMMENT ON COLUMN banking_dw.dim_product.is_active IS 'TRUE if product is currently offered to customers';
COMMENT ON COLUMN banking_dw.dim_product.regulatory_category IS 'Regulatory classification for compliance reporting';

-- ============================================================================
-- Special Rows
-- ============================================================================
INSERT INTO banking_dw.dim_product (
    product_key, product_code, product_name, product_category, product_subcategory,
    is_interest_bearing, is_fee_based, is_active
) VALUES (
    -1, 'UNKNOWN', 'Unknown Product', 'Unknown', 'Unknown',
    FALSE, FALSE, FALSE
);

-- Reset sequence
ALTER SEQUENCE banking_dw.dim_product_product_key_seq RESTART WITH 1;

-- ============================================================================
-- Reference Data - Standard Banking Products
-- ============================================================================
INSERT INTO banking_dw.dim_product (
    product_code, product_name, product_description, 
    product_category, product_subcategory, product_group,
    is_interest_bearing, is_fee_based, is_active,
    minimum_opening_balance, monthly_fee, launch_date
) VALUES
-- Deposit Products - Checking
('CHK-BASIC', 'Basic Checking', 'Standard checking account with no minimum balance', 
 'Deposit', 'Checking', 'Consumer', FALSE, TRUE, TRUE, 0.00, 5.00, '2015-01-01'),
('CHK-PREMIUM', 'Premium Checking', 'Interest-bearing checking with premium features', 
 'Deposit', 'Checking', 'Consumer', TRUE, TRUE, TRUE, 1000.00, 12.00, '2015-01-01'),
('CHK-BUSINESS', 'Business Checking', 'Checking account for small businesses', 
 'Deposit', 'Checking', 'Business', FALSE, TRUE, TRUE, 500.00, 15.00, '2015-01-01'),

-- Deposit Products - Savings
('SAV-REGULAR', 'Regular Savings', 'Standard savings account', 
 'Deposit', 'Savings', 'Consumer', TRUE, FALSE, TRUE, 25.00, 0.00, '2015-01-01'),
('SAV-PREMIUM', 'Premium Savings', 'Higher rate savings for larger balances', 
 'Deposit', 'Savings', 'Consumer', TRUE, FALSE, TRUE, 5000.00, 0.00, '2015-01-01'),
('SAV-MONEY-MKT', 'Money Market Account', 'Tiered rate money market account', 
 'Deposit', 'Money Market', 'Consumer', TRUE, FALSE, TRUE, 2500.00, 0.00, '2015-01-01'),

-- Deposit Products - Certificates
('CD-6MO', '6-Month CD', 'Certificate of Deposit - 6 month term', 
 'Deposit', 'Certificate of Deposit', 'Consumer', TRUE, FALSE, TRUE, 1000.00, 0.00, '2015-01-01'),
('CD-12MO', '12-Month CD', 'Certificate of Deposit - 12 month term', 
 'Deposit', 'Certificate of Deposit', 'Consumer', TRUE, FALSE, TRUE, 1000.00, 0.00, '2015-01-01'),
('CD-24MO', '24-Month CD', 'Certificate of Deposit - 24 month term', 
 'Deposit', 'Certificate of Deposit', 'Consumer', TRUE, FALSE, TRUE, 1000.00, 0.00, '2015-01-01'),

-- Loan Products
('LOAN-PERSONAL', 'Personal Loan', 'Unsecured personal installment loan', 
 'Loan', 'Personal Loan', 'Consumer', TRUE, TRUE, TRUE, NULL, NULL, '2015-01-01'),
('LOAN-AUTO', 'Auto Loan', 'Secured vehicle financing', 
 'Loan', 'Auto Loan', 'Consumer', TRUE, TRUE, TRUE, NULL, NULL, '2015-01-01'),
('LOAN-MORTGAGE-FX', 'Fixed Rate Mortgage', '30-year fixed rate home loan', 
 'Loan', 'Mortgage', 'Consumer', TRUE, TRUE, TRUE, NULL, NULL, '2015-01-01'),
('LOAN-MORTGAGE-ADJ', 'Adjustable Rate Mortgage', '5/1 ARM home loan', 
 'Loan', 'Mortgage', 'Consumer', TRUE, TRUE, TRUE, NULL, NULL, '2015-01-01'),
('LOAN-HELOC', 'Home Equity Line of Credit', 'Revolving home equity credit line', 
 'Loan', 'HELOC', 'Consumer', TRUE, TRUE, TRUE, NULL, NULL, '2015-01-01'),

-- Card Products
('CARD-STANDARD', 'Standard Credit Card', 'Basic credit card with no annual fee', 
 'Card', 'Credit Card', 'Consumer', TRUE, FALSE, TRUE, NULL, 0.00, '2015-01-01'),
('CARD-REWARDS', 'Rewards Credit Card', 'Credit card with cash back rewards', 
 'Card', 'Credit Card', 'Consumer', TRUE, TRUE, TRUE, NULL, 8.25, '2015-01-01'),
('CARD-PREMIUM', 'Premium Credit Card', 'Premium card with travel benefits', 
 'Card', 'Credit Card', 'Consumer', TRUE, TRUE, TRUE, NULL, 24.99, '2015-01-01');

