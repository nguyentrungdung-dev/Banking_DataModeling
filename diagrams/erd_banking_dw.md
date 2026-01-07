# Banking Data Warehouse - Entity Relationship Diagram

## Star Schema Overview

```mermaid
erDiagram
    %% ============================================================
    %% DIMENSION TABLES
    %% ============================================================

    dim_date {
        INTEGER date_key PK "YYYYMMDD format"
        DATE full_date UK "Actual calendar date"
        SMALLINT day_of_week "1=Mon, 7=Sun"
        VARCHAR day_of_week_name "Monday, Tuesday..."
        SMALLINT day_of_month "1-31"
        SMALLINT week_of_year "1-53"
        SMALLINT month_number "1-12"
        VARCHAR month_name "January..."
        SMALLINT quarter_number "1-4"
        INTEGER year_number "2020, 2021..."
        INTEGER fiscal_year
        SMALLINT fiscal_quarter
        BOOLEAN is_weekend
        BOOLEAN is_holiday
        BOOLEAN is_business_day
        BOOLEAN is_month_end
        BOOLEAN is_quarter_end
        BOOLEAN is_year_end
    }

    dim_customer {
        SERIAL customer_key PK "Surrogate key"
        VARCHAR customer_id UK "Business key"
        VARCHAR customer_full_name
        VARCHAR customer_first_name
        VARCHAR customer_last_name
        VARCHAR customer_type "Individual/Business"
        VARCHAR customer_segment "Mass Market/Affluent/HNW/Premier"
        VARCHAR customer_status "Active/Inactive/Closed"
        CHAR gender "M/F/O"
        DATE birth_date
        VARCHAR age_band "18-25/26-35/..."
        VARCHAR income_band
        VARCHAR city
        VARCHAR state_province
        VARCHAR country
        DATE acquisition_date
        VARCHAR acquisition_channel
        VARCHAR risk_rating "Low/Medium/High"
        DATE effective_date "SCD2"
        DATE expiration_date "SCD2"
        BOOLEAN is_current "SCD2"
    }

    dim_account {
        SERIAL account_key PK "Surrogate key"
        VARCHAR account_number UK "Business key"
        VARCHAR account_name
        VARCHAR account_status "Active/Dormant/Closed/Frozen"
        VARCHAR account_type "Checking/Savings/CD/Loan..."
        DATE opening_date
        DATE closing_date
        DECIMAL interest_rate
        VARCHAR interest_rate_tier
        DECIMAL credit_limit
        DECIMAL overdraft_limit
        BOOLEAN is_joint_account
        BOOLEAN is_primary_account
        INTEGER product_key FK
        INTEGER branch_key FK
        INTEGER primary_customer_key FK
        DATE effective_date "SCD2"
        DATE expiration_date "SCD2"
        BOOLEAN is_current "SCD2"
    }

    dim_product {
        SERIAL product_key PK "Surrogate key"
        VARCHAR product_code UK "Business key"
        VARCHAR product_name
        VARCHAR product_description
        VARCHAR product_category "Deposit/Loan/Card/Investment"
        VARCHAR product_subcategory "Checking/Savings/CD..."
        VARCHAR product_group "Consumer/Business"
        BOOLEAN is_interest_bearing
        BOOLEAN is_fee_based
        BOOLEAN is_active
        DECIMAL minimum_opening_balance
        DECIMAL monthly_fee
        DATE launch_date
        DATE retirement_date
    }

    dim_branch {
        SERIAL branch_key PK "Surrogate key"
        VARCHAR branch_code UK "Business key"
        VARCHAR branch_name
        VARCHAR branch_type "Full Service/Limited/ATM Only"
        VARCHAR address_line_1
        VARCHAR city
        VARCHAR state_province
        VARCHAR country
        VARCHAR region "Northeast/Southeast/Midwest/West"
        VARCHAR district
        DECIMAL latitude
        DECIMAL longitude
        INTEGER employee_count
        INTEGER atm_count
        VARCHAR size_tier "Small/Medium/Large/Flagship"
        DATE opening_date
        DATE closing_date
        BOOLEAN is_active
    }

    dim_channel {
        SERIAL channel_key PK "Surrogate key"
        VARCHAR channel_code UK "Business key"
        VARCHAR channel_name
        VARCHAR channel_category "Physical/Digital/Internal"
        VARCHAR channel_subcategory
        BOOLEAN is_self_service
        BOOLEAN is_digital
        BOOLEAN is_automated
        VARCHAR operating_hours
        BOOLEAN is_active
    }

    dim_transaction_type {
        SERIAL transaction_type_key PK "Surrogate key"
        VARCHAR transaction_type_code UK "Business key"
        VARCHAR transaction_type_name
        VARCHAR transaction_category "Deposit/Withdrawal/Transfer/Fee..."
        VARCHAR transaction_subcategory
        CHAR direction "D=Debit/C=Credit"
        BOOLEAN affects_balance
        BOOLEAN is_fee_generating
        BOOLEAN is_interest_related
        BOOLEAN requires_approval
        VARCHAR gl_account_code
        BOOLEAN is_active
    }

    %% ============================================================
    %% FACT TABLES
    %% ============================================================

    fact_transaction {
        BIGSERIAL transaction_key PK "Surrogate key"
        VARCHAR transaction_id UK "Business key"
        INTEGER transaction_date_key FK
        TIME transaction_time
        INTEGER account_key FK
        INTEGER customer_key FK
        INTEGER product_key FK
        INTEGER branch_key FK
        INTEGER channel_key FK
        INTEGER transaction_type_key FK
        DECIMAL transaction_amount "Additive measure"
        DECIMAL fee_amount "Additive measure"
        DECIMAL running_balance_amount "Non-additive"
        VARCHAR transaction_description
        VARCHAR reference_number
    }

    fact_daily_account_snapshot {
        BIGSERIAL snapshot_key PK "Surrogate key"
        INTEGER date_key FK
        INTEGER account_key FK
        INTEGER customer_key FK
        INTEGER product_key FK
        INTEGER branch_key FK
        DECIMAL balance_amount "Semi-additive"
        DECIMAL available_balance_amount "Semi-additive"
        DECIMAL hold_amount "Semi-additive"
        DECIMAL accrued_interest_amount "Semi-additive"
        INTEGER transaction_count "Additive"
        INTEGER debit_count "Additive"
        INTEGER credit_count "Additive"
        DECIMAL debit_amount "Additive"
        DECIMAL credit_amount "Additive"
        VARCHAR account_status
        INTEGER days_since_last_activity
    }

    %% ============================================================
    %% RELATIONSHIPS
    %% ============================================================

    %% Fact Transaction relationships
    fact_transaction }o--|| dim_date : "transaction_date_key"
    fact_transaction }o--|| dim_account : "account_key"
    fact_transaction }o--|| dim_customer : "customer_key"
    fact_transaction }o--|| dim_product : "product_key"
    fact_transaction }o--|| dim_branch : "branch_key"
    fact_transaction }o--|| dim_channel : "channel_key"
    fact_transaction }o--|| dim_transaction_type : "transaction_type_key"

    %% Fact Daily Snapshot relationships
    fact_daily_account_snapshot }o--|| dim_date : "date_key"
    fact_daily_account_snapshot }o--|| dim_account : "account_key"
    fact_daily_account_snapshot }o--|| dim_customer : "customer_key"
    fact_daily_account_snapshot }o--|| dim_product : "product_key"
    fact_daily_account_snapshot }o--|| dim_branch : "branch_key"

    %% Dimension relationships (denormalized in account)
    dim_account }o--|| dim_product : "product_key"
    dim_account }o--|| dim_branch : "branch_key"
    dim_account }o--|| dim_customer : "primary_customer_key"
```

---

## Simplified Star Schema Diagram

```mermaid
graph TB
    subgraph "FACT TABLES"
        FT[🔴 fact_transaction<br/>Grain: 1 row per transaction]
        FS[🔴 fact_daily_account_snapshot<br/>Grain: 1 row per account per day]
    end

    subgraph "DIMENSION TABLES"
        DD[📅 dim_date<br/>Calendar & Fiscal attributes]
        DC[👤 dim_customer<br/>SCD Type 2]
        DA[🏦 dim_account<br/>SCD Type 2]
        DP[📦 dim_product<br/>Product hierarchy]
        DB[🏢 dim_branch<br/>Geographic hierarchy]
        DCH[📱 dim_channel<br/>Digital/Physical]
        DTT[💳 dim_transaction_type<br/>Transaction classification]
    end

    FT --> DD
    FT --> DC
    FT --> DA
    FT --> DP
    FT --> DB
    FT --> DCH
    FT --> DTT

    FS --> DD
    FS --> DC
    FS --> DA
    FS --> DP
    FS --> DB

    classDef fact fill:#ff6b6b,stroke:#c92a2a,color:#fff
    classDef dim fill:#4dabf7,stroke:#1971c2,color:#fff
    
    class FT,FS fact
    class DD,DC,DA,DP,DB,DCH,DTT dim
```

---

## Data Flow Diagram

```mermaid
flowchart LR
    subgraph Sources["📥 Source Systems"]
        CRM[CRM System]
        CORE[Core Banking]
        CARD[Card System]
        BRANCH[Branch System]
    end

    subgraph Staging["🔄 ETL/Staging"]
        ETL[ETL Process<br/>Extract-Transform-Load]
    end

    subgraph DW["📊 Data Warehouse"]
        subgraph Dims["Dimensions"]
            D1[dim_customer]
            D2[dim_account]
            D3[dim_product]
            D4[dim_branch]
            D5[dim_channel]
            D6[dim_transaction_type]
            D7[dim_date]
        end
        
        subgraph Facts["Facts"]
            F1[fact_transaction]
            F2[fact_daily_snapshot]
        end
    end

    subgraph Analytics["📈 Analytics"]
        BI[BI Dashboards]
        RPT[Reports]
        ML[ML Models]
    end

    CRM --> ETL
    CORE --> ETL
    CARD --> ETL
    BRANCH --> ETL
    
    ETL --> Dims
    ETL --> Facts
    
    Dims --> BI
    Facts --> BI
    Dims --> RPT
    Facts --> RPT
    Dims --> ML
    Facts --> ML
```

---

## Table Summary

| Table | Type | Grain | SCD Type | Key Columns |
|-------|------|-------|----------|-------------|
| `dim_date` | Dimension | 1 row per day | Static | date_key (PK) |
| `dim_customer` | Dimension | 1 row per customer version | Type 2 | customer_key (PK), customer_id (BK) |
| `dim_account` | Dimension | 1 row per account version | Type 2 | account_key (PK), account_number (BK) |
| `dim_product` | Dimension | 1 row per product | Type 1 | product_key (PK), product_code (BK) |
| `dim_branch` | Dimension | 1 row per branch | Type 1 | branch_key (PK), branch_code (BK) |
| `dim_channel` | Dimension | 1 row per channel | Type 1 | channel_key (PK), channel_code (BK) |
| `dim_transaction_type` | Dimension | 1 row per type | Type 1 | transaction_type_key (PK) |
| `fact_transaction` | Fact | 1 row per transaction | - | transaction_key (PK) |
| `fact_daily_account_snapshot` | Fact | 1 row per account per day | - | snapshot_key (PK) |

---

## Legend

- **PK**: Primary Key (Surrogate Key)
- **UK**: Unique Key
- **BK**: Business Key (Natural Key)
- **FK**: Foreign Key
- **SCD Type 2**: Slowly Changing Dimension with historical tracking
- **Additive**: Can be summed across all dimensions
- **Semi-additive**: Can be summed across some dimensions (not time)
- **Non-additive**: Cannot be summed

---

## How to View This Diagram

1. **VS Code**: Install "Markdown Preview Mermaid Support" extension
2. **GitHub**: Renders automatically when viewing the file
3. **Online**: Copy the Mermaid code to [mermaid.live](https://mermaid.live/)
4. **Export to PNG/SVG**: Use mermaid-cli: `npx @mermaid-js/mermaid-cli mmdc -i erd_banking_dw.md -o erd_banking_dw.png`

