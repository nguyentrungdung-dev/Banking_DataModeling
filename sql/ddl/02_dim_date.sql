-- ============================================================================
-- Banking Data Warehouse - Date Dimension
-- Target: PostgreSQL on AWS RDS
-- ============================================================================
-- Purpose: Provides consistent temporal attributes for all date-based analysis
-- Grain: One row per calendar date
-- SCD Type: Static (pre-populated)
-- ============================================================================

SET search_path TO banking_dw, public;

-- Drop table if exists (for idempotent deployment)
DROP TABLE IF EXISTS banking_dw.dim_date CASCADE;

-- ============================================================================
-- Create Date Dimension Table
-- ============================================================================
CREATE TABLE banking_dw.dim_date (
    -- Primary Key
    date_key                INTEGER         NOT NULL,
    
    -- Actual Date Value
    full_date               DATE            NOT NULL,
    
    -- Day Attributes
    day_of_week             SMALLINT        NOT NULL,
    day_of_week_name        VARCHAR(10)     NOT NULL,
    day_of_week_short       CHAR(3)         NOT NULL,
    day_of_month            SMALLINT        NOT NULL,
    day_of_year             SMALLINT        NOT NULL,
    
    -- Week Attributes
    week_of_year            SMALLINT        NOT NULL,
    week_start_date         DATE            NOT NULL,
    week_end_date           DATE            NOT NULL,
    
    -- Month Attributes
    month_number            SMALLINT        NOT NULL,
    month_name              VARCHAR(10)     NOT NULL,
    month_short             CHAR(3)         NOT NULL,
    month_start_date        DATE            NOT NULL,
    month_end_date          DATE            NOT NULL,
    
    -- Quarter Attributes
    quarter_number          SMALLINT        NOT NULL,
    quarter_name            VARCHAR(10)     NOT NULL,
    quarter_start_date      DATE            NOT NULL,
    quarter_end_date        DATE            NOT NULL,
    
    -- Year Attributes
    year_number             INTEGER         NOT NULL,
    year_start_date         DATE            NOT NULL,
    year_end_date           DATE            NOT NULL,
    
    -- Fiscal Calendar (assuming fiscal year = calendar year; adjust as needed)
    fiscal_year             INTEGER         NOT NULL,
    fiscal_quarter          SMALLINT        NOT NULL,
    fiscal_period           SMALLINT        NOT NULL,
    
    -- Day Flags
    is_weekend              BOOLEAN         NOT NULL,
    is_holiday              BOOLEAN         NOT NULL DEFAULT FALSE,
    is_business_day         BOOLEAN         NOT NULL,
    
    -- Period End Flags
    is_month_end            BOOLEAN         NOT NULL,
    is_quarter_end          BOOLEAN         NOT NULL,
    is_year_end             BOOLEAN         NOT NULL,
    
    -- Constraints
    CONSTRAINT pk_dim_date PRIMARY KEY (date_key),
    CONSTRAINT uq_dim_date_full_date UNIQUE (full_date),
    CONSTRAINT ck_dim_date_day_of_week CHECK (day_of_week BETWEEN 1 AND 7),
    CONSTRAINT ck_dim_date_day_of_month CHECK (day_of_month BETWEEN 1 AND 31),
    CONSTRAINT ck_dim_date_month CHECK (month_number BETWEEN 1 AND 12),
    CONSTRAINT ck_dim_date_quarter CHECK (quarter_number BETWEEN 1 AND 4)
);

-- ============================================================================
-- Indexes
-- ============================================================================
CREATE INDEX idx_dim_date_year_month ON banking_dw.dim_date (year_number, month_number);
CREATE INDEX idx_dim_date_fiscal ON banking_dw.dim_date (fiscal_year, fiscal_quarter);
CREATE INDEX idx_dim_date_month_end ON banking_dw.dim_date (is_month_end) WHERE is_month_end = TRUE;

-- ============================================================================
-- Table and Column Comments
-- ============================================================================
COMMENT ON TABLE banking_dw.dim_date IS 'Date dimension providing calendar and fiscal attributes for time-based analysis';

COMMENT ON COLUMN banking_dw.dim_date.date_key IS 'Surrogate key in YYYYMMDD format';
COMMENT ON COLUMN banking_dw.dim_date.full_date IS 'Actual calendar date';
COMMENT ON COLUMN banking_dw.dim_date.day_of_week IS 'ISO day of week (1=Monday, 7=Sunday)';
COMMENT ON COLUMN banking_dw.dim_date.is_business_day IS 'TRUE if not weekend and not holiday';
COMMENT ON COLUMN banking_dw.dim_date.fiscal_year IS 'Fiscal year (may differ from calendar year based on configuration)';
COMMENT ON COLUMN banking_dw.dim_date.fiscal_period IS 'Fiscal period within fiscal year (typically 1-12)';

-- ============================================================================
-- Special Rows
-- ============================================================================
-- Insert unknown date row (for handling NULL dates in facts)
INSERT INTO banking_dw.dim_date (
    date_key, full_date, day_of_week, day_of_week_name, day_of_week_short,
    day_of_month, day_of_year, week_of_year, week_start_date, week_end_date,
    month_number, month_name, month_short, month_start_date, month_end_date,
    quarter_number, quarter_name, quarter_start_date, quarter_end_date,
    year_number, year_start_date, year_end_date,
    fiscal_year, fiscal_quarter, fiscal_period,
    is_weekend, is_holiday, is_business_day,
    is_month_end, is_quarter_end, is_year_end
) VALUES (
    -1, '1900-01-01', 1, 'Unknown', 'Unk',
    1, 1, 1, '1900-01-01', '1900-01-07',
    1, 'Unknown', 'Unk', '1900-01-01', '1900-01-31',
    1, 'Q0', '1900-01-01', '1900-03-31',
    1900, '1900-01-01', '1900-12-31',
    1900, 1, 1,
    FALSE, FALSE, FALSE,
    FALSE, FALSE, FALSE
);

-- ============================================================================
-- Date Generation Function
-- ============================================================================
-- This function populates the date dimension for a given date range
CREATE OR REPLACE FUNCTION banking_dw.populate_dim_date(
    p_start_date DATE,
    p_end_date DATE
)
RETURNS INTEGER AS $$
DECLARE
    v_current_date DATE;
    v_row_count INTEGER := 0;
BEGIN
    v_current_date := p_start_date;
    
    WHILE v_current_date <= p_end_date LOOP
        INSERT INTO banking_dw.dim_date (
            date_key,
            full_date,
            day_of_week,
            day_of_week_name,
            day_of_week_short,
            day_of_month,
            day_of_year,
            week_of_year,
            week_start_date,
            week_end_date,
            month_number,
            month_name,
            month_short,
            month_start_date,
            month_end_date,
            quarter_number,
            quarter_name,
            quarter_start_date,
            quarter_end_date,
            year_number,
            year_start_date,
            year_end_date,
            fiscal_year,
            fiscal_quarter,
            fiscal_period,
            is_weekend,
            is_holiday,
            is_business_day,
            is_month_end,
            is_quarter_end,
            is_year_end
        )
        SELECT
            TO_CHAR(v_current_date, 'YYYYMMDD')::INTEGER,
            v_current_date,
            EXTRACT(ISODOW FROM v_current_date)::SMALLINT,
            TO_CHAR(v_current_date, 'Day'),
            TO_CHAR(v_current_date, 'Dy'),
            EXTRACT(DAY FROM v_current_date)::SMALLINT,
            EXTRACT(DOY FROM v_current_date)::SMALLINT,
            EXTRACT(WEEK FROM v_current_date)::SMALLINT,
            DATE_TRUNC('week', v_current_date)::DATE,
            (DATE_TRUNC('week', v_current_date) + INTERVAL '6 days')::DATE,
            EXTRACT(MONTH FROM v_current_date)::SMALLINT,
            TO_CHAR(v_current_date, 'Month'),
            TO_CHAR(v_current_date, 'Mon'),
            DATE_TRUNC('month', v_current_date)::DATE,
            (DATE_TRUNC('month', v_current_date) + INTERVAL '1 month - 1 day')::DATE,
            EXTRACT(QUARTER FROM v_current_date)::SMALLINT,
            'Q' || EXTRACT(QUARTER FROM v_current_date)::TEXT,
            DATE_TRUNC('quarter', v_current_date)::DATE,
            (DATE_TRUNC('quarter', v_current_date) + INTERVAL '3 months - 1 day')::DATE,
            EXTRACT(YEAR FROM v_current_date)::INTEGER,
            DATE_TRUNC('year', v_current_date)::DATE,
            (DATE_TRUNC('year', v_current_date) + INTERVAL '1 year - 1 day')::DATE,
            -- Fiscal year = Calendar year (adjust this logic if fiscal year differs)
            EXTRACT(YEAR FROM v_current_date)::INTEGER,
            EXTRACT(QUARTER FROM v_current_date)::SMALLINT,
            EXTRACT(MONTH FROM v_current_date)::SMALLINT,
            -- Weekend check
            EXTRACT(ISODOW FROM v_current_date) IN (6, 7),
            FALSE, -- Holiday flag (to be updated separately)
            -- Business day (not weekend, holiday handled separately)
            EXTRACT(ISODOW FROM v_current_date) NOT IN (6, 7),
            -- Month end
            v_current_date = (DATE_TRUNC('month', v_current_date) + INTERVAL '1 month - 1 day')::DATE,
            -- Quarter end
            v_current_date = (DATE_TRUNC('quarter', v_current_date) + INTERVAL '3 months - 1 day')::DATE,
            -- Year end
            v_current_date = (DATE_TRUNC('year', v_current_date) + INTERVAL '1 year - 1 day')::DATE
        ON CONFLICT (date_key) DO NOTHING;
        
        v_current_date := v_current_date + INTERVAL '1 day';
        v_row_count := v_row_count + 1;
    END LOOP;
    
    RETURN v_row_count;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION banking_dw.populate_dim_date IS 'Populates the date dimension for a given date range';

-- ============================================================================
-- Populate dates for 2015-2030 (adjust range as needed)
-- ============================================================================
SELECT banking_dw.populate_dim_date('2015-01-01'::DATE, '2030-12-31'::DATE);

