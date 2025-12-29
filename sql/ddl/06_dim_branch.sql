-- ============================================================================
-- Banking Data Warehouse - Branch Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Represents physical bank locations for geographic analysis
-- Grain: One row per branch
-- SCD Type: Type 1 (current state with closure tracking)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_branch CASCADE;

-- ============================================================================
-- Create Branch Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_branch (
    -- Surrogate Key
    branch_key              SERIAL          NOT NULL,
    
    -- Business Key
    branch_code             VARCHAR(10)     NOT NULL,
    
    -- Branch Identification
    branch_name             VARCHAR(100)    NOT NULL,
    branch_type             VARCHAR(30)     NOT NULL,
    
    -- Address
    address_line_1          VARCHAR(200)    NOT NULL,
    address_line_2          VARCHAR(200)    NULL,
    city                    VARCHAR(100)    NOT NULL,
    state_province          VARCHAR(50)     NOT NULL,
    postal_code             VARCHAR(20)     NOT NULL,
    country                 VARCHAR(50)     NOT NULL DEFAULT 'United States',
    
    -- Geographic Hierarchy
    region                  VARCHAR(50)     NOT NULL,
    district                VARCHAR(50)     NOT NULL,
    
    -- Geographic Coordinates
    latitude                DECIMAL(10,7)   NULL,
    longitude               DECIMAL(10,7)   NULL,
    
    -- Contact Information
    phone_number            VARCHAR(20)     NULL,
    
    -- Branch Management
    manager_name            VARCHAR(100)    NULL,
    
    -- Branch Characteristics
    employee_count          INTEGER         NULL,
    atm_count               INTEGER         NULL,
    size_tier               VARCHAR(20)     NULL,
    
    -- Branch Lifecycle
    opening_date            DATE            NOT NULL,
    closing_date            DATE            NULL,
    is_active               BOOLEAN         NOT NULL DEFAULT TRUE,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_branch PRIMARY KEY (branch_key),
    CONSTRAINT uq_dim_branch_code UNIQUE (branch_code),
    CONSTRAINT ck_dim_branch_type CHECK (branch_type IN ('Full Service', 'Limited Service', 'ATM Only', 'Drive-Through', 'Unknown')),
    CONSTRAINT ck_dim_branch_size CHECK (size_tier IS NULL OR size_tier IN ('Small', 'Medium', 'Large', 'Flagship')),
    CONSTRAINT ck_dim_branch_closing CHECK (closing_date IS NULL OR closing_date >= opening_date)
);

-- ============================================================================
-- Indexes
-- ============================================================================
CREATE INDEX idx_dim_branch_region ON banking_dw.dim_branch (region);
CREATE INDEX idx_dim_branch_district ON banking_dw.dim_branch (district);
CREATE INDEX idx_dim_branch_city ON banking_dw.dim_branch (city, state_province);
CREATE INDEX idx_dim_branch_active ON banking_dw.dim_branch (is_active) WHERE is_active = TRUE;
CREATE INDEX idx_dim_branch_geo ON banking_dw.dim_branch (latitude, longitude) 
    WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_branch IS 'Branch dimension containing physical bank locations and geographic hierarchy';

COMMENT ON COLUMN banking_dw.dim_branch.branch_key IS 'Surrogate key for branch';
COMMENT ON COLUMN banking_dw.dim_branch.branch_code IS 'Business key - unique branch identifier';
COMMENT ON COLUMN banking_dw.dim_branch.branch_type IS 'Branch service level: Full Service, Limited Service, ATM Only, Drive-Through';
COMMENT ON COLUMN banking_dw.dim_branch.region IS 'Top-level geographic region';
COMMENT ON COLUMN banking_dw.dim_branch.district IS 'Administrative district within region';
COMMENT ON COLUMN banking_dw.dim_branch.size_tier IS 'Branch size classification: Small, Medium, Large, Flagship';
COMMENT ON COLUMN banking_dw.dim_branch.is_active IS 'TRUE if branch is currently operating';

-- ============================================================================
-- Special Rows
-- ============================================================================
-- Unknown branch (for missing references)
INSERT INTO banking_dw.dim_branch (
    branch_key, branch_code, branch_name, branch_type,
    address_line_1, city, state_province, postal_code, country,
    region, district, opening_date, is_active
) VALUES (
    -1, 'UNKNOWN', 'Unknown Branch', 'Unknown',
    'Unknown', 'Unknown', 'Unknown', '00000', 'Unknown',
    'Unknown', 'Unknown', '1900-01-01', FALSE
);

-- Not Applicable (for digital-only transactions)
INSERT INTO banking_dw.dim_branch (
    branch_key, branch_code, branch_name, branch_type,
    address_line_1, city, state_province, postal_code, country,
    region, district, opening_date, is_active
) VALUES (
    0, 'N/A', 'Not Applicable', 'Unknown',
    'N/A', 'N/A', 'N/A', '00000', 'N/A',
    'N/A', 'N/A', '1900-01-01', TRUE
);

-- Reset sequence
ALTER SEQUENCE banking_dw.dim_branch_branch_key_seq RESTART WITH 1;

-- ============================================================================
-- Reference Data - Sample Branches
-- ============================================================================
INSERT INTO banking_dw.dim_branch (
    branch_code, branch_name, branch_type,
    address_line_1, city, state_province, postal_code, country,
    region, district, latitude, longitude,
    employee_count, atm_count, size_tier, opening_date
) VALUES
-- Northeast Region
('BR-NYC-001', 'Manhattan Main Branch', 'Full Service',
 '350 Park Avenue', 'New York', 'NY', '10022', 'United States',
 'Northeast', 'New York Metro', 40.7614, -73.9718,
 45, 4, 'Flagship', '2010-01-15'),
('BR-NYC-002', 'Brooklyn Heights', 'Full Service',
 '155 Montague Street', 'Brooklyn', 'NY', '11201', 'United States',
 'Northeast', 'New York Metro', 40.6936, -73.9924,
 12, 2, 'Medium', '2012-03-20'),
('BR-BOS-001', 'Boston Financial District', 'Full Service',
 '100 Federal Street', 'Boston', 'MA', '02110', 'United States',
 'Northeast', 'Boston Metro', 42.3554, -71.0565,
 25, 3, 'Large', '2011-06-01'),

-- Southeast Region
('BR-MIA-001', 'Miami Downtown', 'Full Service',
 '200 Biscayne Blvd', 'Miami', 'FL', '33131', 'United States',
 'Southeast', 'South Florida', 25.7752, -80.1877,
 20, 2, 'Large', '2013-09-15'),
('BR-ATL-001', 'Atlanta Midtown', 'Full Service',
 '1100 Peachtree Street NE', 'Atlanta', 'GA', '30309', 'United States',
 'Southeast', 'Atlanta Metro', 33.7868, -84.3830,
 18, 2, 'Medium', '2014-02-01'),

-- Midwest Region
('BR-CHI-001', 'Chicago Loop', 'Full Service',
 '111 South Wacker Drive', 'Chicago', 'IL', '60606', 'United States',
 'Midwest', 'Chicago Metro', 41.8793, -87.6365,
 30, 3, 'Flagship', '2010-05-10'),
('BR-DET-001', 'Detroit Downtown', 'Full Service',
 '600 Woodward Avenue', 'Detroit', 'MI', '48226', 'United States',
 'Midwest', 'Michigan', 42.3320, -83.0477,
 15, 2, 'Medium', '2015-01-20'),

-- West Region
('BR-LAX-001', 'Los Angeles Downtown', 'Full Service',
 '333 South Grand Avenue', 'Los Angeles', 'CA', '90071', 'United States',
 'West', 'Southern California', 34.0524, -118.2539,
 35, 4, 'Flagship', '2010-08-01'),
('BR-SFO-001', 'San Francisco Financial', 'Full Service',
 '555 California Street', 'San Francisco', 'CA', '94104', 'United States',
 'West', 'Bay Area', 37.7923, -122.4038,
 28, 3, 'Large', '2011-03-15'),
('BR-SEA-001', 'Seattle Downtown', 'Full Service',
 '1301 Second Avenue', 'Seattle', 'WA', '98101', 'United States',
 'West', 'Pacific Northwest', 47.6080, -122.3356,
 22, 2, 'Large', '2012-11-01'),

-- Southwest Region
('BR-DAL-001', 'Dallas Downtown', 'Full Service',
 '1717 Main Street', 'Dallas', 'TX', '75201', 'United States',
 'Southwest', 'Texas', 32.7870, -96.7980,
 20, 2, 'Large', '2013-04-15'),
('BR-PHX-001', 'Phoenix Central', 'Full Service',
 '100 West Camelback Road', 'Phoenix', 'AZ', '85013', 'United States',
 'Southwest', 'Arizona', 33.5093, -112.0750,
 16, 2, 'Medium', '2014-07-01');

