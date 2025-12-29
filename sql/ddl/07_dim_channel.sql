-- ============================================================================
-- Banking Data Warehouse - Channel Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Categorizes transaction channels for digital transformation analysis
-- Grain: One row per channel
-- SCD Type: Type 1 (static reference data)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_channel CASCADE;

-- ============================================================================
-- Create Channel Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_channel (
    -- Surrogate Key
    channel_key             SERIAL          NOT NULL,
    
    -- Business Key
    channel_code            VARCHAR(20)     NOT NULL,
    
    -- Channel Identification
    channel_name            VARCHAR(50)     NOT NULL,
    
    -- Channel Classification
    channel_category        VARCHAR(20)     NOT NULL,
    channel_subcategory     VARCHAR(30)     NULL,
    
    -- Channel Characteristics
    is_self_service         BOOLEAN         NOT NULL DEFAULT FALSE,
    is_digital              BOOLEAN         NOT NULL DEFAULT FALSE,
    is_automated            BOOLEAN         NOT NULL DEFAULT FALSE,
    
    -- Operating Details
    operating_hours         VARCHAR(50)     NULL,
    
    -- Display Configuration
    sort_order              INTEGER         NULL,
    is_active               BOOLEAN         NOT NULL DEFAULT TRUE,
    
    -- Audit Columns
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Constraints
    CONSTRAINT pk_dim_channel PRIMARY KEY (channel_key),
    CONSTRAINT uq_dim_channel_code UNIQUE (channel_code),
    CONSTRAINT ck_dim_channel_category CHECK (channel_category IN ('Physical', 'Digital', 'Internal', 'Unknown'))
);

-- ============================================================================
-- Indexes
-- ============================================================================
CREATE INDEX idx_dim_channel_category ON banking_dw.dim_channel (channel_category);
CREATE INDEX idx_dim_channel_digital ON banking_dw.dim_channel (is_digital);

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_channel IS 'Channel dimension for transaction channel analysis and digital transformation tracking';

COMMENT ON COLUMN banking_dw.dim_channel.channel_key IS 'Surrogate key for channel';
COMMENT ON COLUMN banking_dw.dim_channel.channel_code IS 'Business key - unique channel identifier';
COMMENT ON COLUMN banking_dw.dim_channel.channel_category IS 'Primary classification: Physical, Digital, Internal';
COMMENT ON COLUMN banking_dw.dim_channel.is_self_service IS 'TRUE if customer-initiated without staff assistance';
COMMENT ON COLUMN banking_dw.dim_channel.is_digital IS 'TRUE if transaction occurs via digital platform';
COMMENT ON COLUMN banking_dw.dim_channel.is_automated IS 'TRUE if fully automated without human intervention';

-- ============================================================================
-- Reference Data - Channel Dimension
-- ============================================================================
INSERT INTO banking_dw.dim_channel (
    channel_key, channel_code, channel_name, channel_category, channel_subcategory,
    is_self_service, is_digital, is_automated, operating_hours, sort_order, is_active
) VALUES
-- Special rows
(-1, 'UNKNOWN', 'Unknown Channel', 'Unknown', NULL,
 FALSE, FALSE, FALSE, NULL, 999, FALSE),

-- Physical Channels
(1, 'BRANCH_TELLER', 'Branch Teller', 'Physical', 'In-Person',
 FALSE, FALSE, FALSE, 'Mon-Fri 9am-5pm, Sat 9am-1pm', 10, TRUE),
(2, 'BRANCH_KIOSK', 'Branch Self-Service Kiosk', 'Physical', 'In-Person',
 TRUE, FALSE, TRUE, 'Branch operating hours', 20, TRUE),
(3, 'ATM', 'ATM', 'Physical', 'Self-Service',
 TRUE, FALSE, TRUE, '24/7', 30, TRUE),
(4, 'DRIVE_THROUGH', 'Drive-Through', 'Physical', 'In-Person',
 FALSE, FALSE, FALSE, 'Branch operating hours', 40, TRUE),

-- Digital Channels
(5, 'ONLINE', 'Online Banking', 'Digital', 'Web',
 TRUE, TRUE, TRUE, '24/7', 50, TRUE),
(6, 'MOBILE', 'Mobile App', 'Digital', 'Mobile',
 TRUE, TRUE, TRUE, '24/7', 60, TRUE),
(7, 'PHONE_IVR', 'Phone Banking (IVR)', 'Digital', 'Phone',
 TRUE, TRUE, TRUE, '24/7', 70, TRUE),
(8, 'PHONE_AGENT', 'Phone Banking (Agent)', 'Digital', 'Phone',
 FALSE, FALSE, FALSE, 'Mon-Fri 8am-8pm, Sat 9am-5pm', 80, TRUE),

-- Internal Channels
(9, 'INTERNAL', 'Internal Transfer', 'Internal', 'System',
 TRUE, FALSE, TRUE, '24/7', 90, TRUE),
(10, 'BATCH', 'Batch Processing', 'Internal', 'System',
 TRUE, FALSE, TRUE, 'Scheduled', 100, TRUE),
(11, 'ACH', 'ACH Network', 'Internal', 'Network',
 TRUE, FALSE, TRUE, 'Business days', 110, TRUE),
(12, 'WIRE', 'Wire Transfer Network', 'Internal', 'Network',
 FALSE, FALSE, TRUE, 'Business days', 120, TRUE);

-- Reset sequence to continue after manual inserts
ALTER SEQUENCE banking_dw.dim_channel_channel_key_seq RESTART WITH 13;

