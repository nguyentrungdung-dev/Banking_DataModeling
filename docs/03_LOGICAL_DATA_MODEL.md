# Logical Data Model - Star Schema
## Cloud Data Warehouse for Banking Analytics

---

## 1. Star Schema Overview

### 1.1 Schema Architecture

The data warehouse implements a pure **Star Schema** architecture with:
- **3 Fact Tables:** Capturing different grains of banking activity
- **7 Dimension Tables:** Providing descriptive context for analysis
- **Conformed Dimensions:** Shared across multiple fact tables for consistent analysis

```
                              ┌─────────────────┐
                              │    dim_date     │
                              │   (Conformed)   │
                              └────────┬────────┘
                                       │
           ┌───────────────────────────┼───────────────────────────┐
           │                           │                           │
           ▼                           ▼                           ▼
┌─────────────────────┐   ┌─────────────────────┐   ┌─────────────────────┐
│   fact_transaction  │   │ fact_daily_account  │   │ fact_monthly_account│
│                     │   │     _snapshot       │   │     _summary        │
└─────────────────────┘   └─────────────────────┘   └─────────────────────┘
           │                           │                           │
           │      ┌────────────────────┼────────────────────┐      │
           │      │                    │                    │      │
           ▼      ▼                    ▼                    ▼      ▼
    ┌─────────────────┐         ┌─────────────┐      ┌─────────────────┐
    │  dim_customer   │         │ dim_account │      │   dim_product   │
    │    (SCD2)       │         │   (SCD2)    │      │     (SCD1)      │
    └─────────────────┘         └─────────────┘      └─────────────────┘
           │
           │
┌──────────┴──────────┬─────────────────┐
│                     │                 │
▼                     ▼                 ▼
┌─────────────┐ ┌─────────────┐ ┌─────────────────────┐
│ dim_channel │ │ dim_branch  │ │ dim_transaction_type│
│   (SCD1)    │ │   (SCD1)    │ │       (SCD1)        │
└─────────────┘ └─────────────┘ └─────────────────────┘
```

### 1.2 Naming Conventions

| Element | Convention | Example |
|---------|------------|---------|
| Schema | `banking_dw` | `banking_dw.dim_customer` |
| Dimension Tables | `dim_<entity>` | `dim_customer`, `dim_account` |
| Fact Tables | `fact_<business_process>` | `fact_transaction` |
| Surrogate Keys | `<entity>_key` | `customer_key`, `account_key` |
| Business Keys | `<entity>_id` or `<entity>_code` | `customer_id`, `branch_code` |
| Dates | `*_date` | `effective_date`, `opening_date` |
| Flags | `is_*` or `*_flag` | `is_current`, `is_active_flag` |
| Amounts | `*_amount` | `transaction_amount`, `balance_amount` |
| Counts | `*_count` | `transaction_count` |

---

## 2. Dimension Tables - Detailed Specifications

### 2.1 dim_date (Date Dimension)

**Purpose:** Provides consistent temporal attributes for all date-based analysis. Pre-populated for the analytical date range.

**Grain:** One row per calendar date

**SCD Type:** Static (pre-loaded)

**Role-Playing Usage:** This dimension is referenced multiple times in facts using different role names (transaction_date, effective_date, etc.)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `date_key` | INTEGER | NOT NULL | Surrogate key (YYYYMMDD format) |
| `full_date` | DATE | NOT NULL | Actual date value |
| `day_of_week` | SMALLINT | NOT NULL | Day number (1=Monday, 7=Sunday) |
| `day_of_week_name` | VARCHAR(10) | NOT NULL | Day name (Monday, Tuesday...) |
| `day_of_week_short` | CHAR(3) | NOT NULL | Short day name (Mon, Tue...) |
| `day_of_month` | SMALLINT | NOT NULL | Day number in month (1-31) |
| `day_of_year` | SMALLINT | NOT NULL | Day number in year (1-366) |
| `week_of_year` | SMALLINT | NOT NULL | ISO week number (1-53) |
| `week_start_date` | DATE | NOT NULL | First day of ISO week |
| `week_end_date` | DATE | NOT NULL | Last day of ISO week |
| `month_number` | SMALLINT | NOT NULL | Month number (1-12) |
| `month_name` | VARCHAR(10) | NOT NULL | Month name (January...) |
| `month_short` | CHAR(3) | NOT NULL | Short month name (Jan, Feb...) |
| `month_start_date` | DATE | NOT NULL | First day of month |
| `month_end_date` | DATE | NOT NULL | Last day of month |
| `quarter_number` | SMALLINT | NOT NULL | Quarter number (1-4) |
| `quarter_name` | VARCHAR(10) | NOT NULL | Quarter name (Q1, Q2...) |
| `quarter_start_date` | DATE | NOT NULL | First day of quarter |
| `quarter_end_date` | DATE | NOT NULL | Last day of quarter |
| `year_number` | INTEGER | NOT NULL | Calendar year (YYYY) |
| `year_start_date` | DATE | NOT NULL | First day of year |
| `year_end_date` | DATE | NOT NULL | Last day of year |
| `fiscal_year` | INTEGER | NOT NULL | Fiscal year number |
| `fiscal_quarter` | SMALLINT | NOT NULL | Fiscal quarter (1-4) |
| `fiscal_period` | SMALLINT | NOT NULL | Fiscal period (1-12) |
| `is_weekend` | BOOLEAN | NOT NULL | TRUE if Saturday or Sunday |
| `is_holiday` | BOOLEAN | NOT NULL | TRUE if bank holiday |
| `is_business_day` | BOOLEAN | NOT NULL | TRUE if regular business day |
| `is_month_end` | BOOLEAN | NOT NULL | TRUE if last day of month |
| `is_quarter_end` | BOOLEAN | NOT NULL | TRUE if last day of quarter |
| `is_year_end` | BOOLEAN | NOT NULL | TRUE if last day of year |

**Primary Key:** `date_key`

**Special Rows:**
- `date_key = -1`: Unknown date
- `date_key = 99991231`: Not applicable / far future

---

### 2.2 dim_customer (Customer Dimension)

**Purpose:** Stores customer attributes with full historical tracking via SCD Type 2.

**Grain:** One row per customer per version (attribute change creates new row)

**SCD Type:** Type 2 (full history preservation)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `customer_key` | INTEGER | NOT NULL | Surrogate key (auto-increment) |
| `customer_id` | VARCHAR(20) | NOT NULL | Business key (natural key) |
| `customer_full_name` | VARCHAR(200) | NOT NULL | Full legal name |
| `customer_first_name` | VARCHAR(100) | NULL | First name |
| `customer_last_name` | VARCHAR(100) | NULL | Last name |
| `customer_type` | VARCHAR(20) | NOT NULL | Individual / Business |
| `customer_segment` | VARCHAR(30) | NOT NULL | Mass Market / Affluent / High Net Worth |
| `customer_status` | VARCHAR(20) | NOT NULL | Active / Inactive / Closed |
| `gender` | CHAR(1) | NULL | M / F / O / NULL |
| `birth_date` | DATE | NULL | Date of birth (individuals) |
| `age_band` | VARCHAR(20) | NULL | Age range (18-25, 26-35, etc.) |
| `income_band` | VARCHAR(30) | NULL | Income range classification |
| `address_line_1` | VARCHAR(200) | NULL | Street address |
| `address_line_2` | VARCHAR(200) | NULL | Additional address |
| `city` | VARCHAR(100) | NULL | City |
| `state_province` | VARCHAR(50) | NULL | State or province |
| `postal_code` | VARCHAR(20) | NULL | Postal/ZIP code |
| `country` | VARCHAR(50) | NOT NULL | Country |
| `email_address` | VARCHAR(200) | NULL | Primary email |
| `phone_number` | VARCHAR(20) | NULL | Primary phone |
| `acquisition_date` | DATE | NOT NULL | Relationship start date |
| `acquisition_channel` | VARCHAR(30) | NULL | How customer was acquired |
| `risk_rating` | VARCHAR(10) | NULL | Credit risk classification |
| `effective_date` | DATE | NOT NULL | SCD2: Version start date |
| `expiration_date` | DATE | NOT NULL | SCD2: Version end date |
| `is_current` | BOOLEAN | NOT NULL | SCD2: TRUE if current version |
| `record_source` | VARCHAR(50) | NOT NULL | Source system identifier |
| `created_at` | TIMESTAMP | NOT NULL | ETL load timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `customer_key`

**Business Key:** `customer_id`

**SCD2 Implementation:**
- New records: `effective_date = load_date`, `expiration_date = '9999-12-31'`, `is_current = TRUE`
- Updated records: Close old version (`expiration_date = load_date - 1`, `is_current = FALSE`), insert new version
- Query current: `WHERE is_current = TRUE`
- Query point-in-time: `WHERE effective_date <= target_date AND expiration_date >= target_date`

**Special Rows:**
- `customer_key = -1`: Unknown customer

---

### 2.3 dim_account (Account Dimension)

**Purpose:** Stores account attributes with historical tracking for status and rate changes.

**Grain:** One row per account per version

**SCD Type:** Type 2

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `account_key` | INTEGER | NOT NULL | Surrogate key |
| `account_number` | VARCHAR(20) | NOT NULL | Business key |
| `account_name` | VARCHAR(100) | NULL | Account nickname/description |
| `account_status` | VARCHAR(20) | NOT NULL | Active / Dormant / Closed / Frozen |
| `account_type` | VARCHAR(30) | NOT NULL | Checking / Savings / Loan / CD |
| `opening_date` | DATE | NOT NULL | Account open date |
| `closing_date` | DATE | NULL | Account close date (if closed) |
| `last_activity_date` | DATE | NULL | Last transaction date |
| `interest_rate` | DECIMAL(7,5) | NULL | Current interest rate |
| `interest_rate_tier` | VARCHAR(20) | NULL | Rate tier classification |
| `credit_limit` | DECIMAL(15,2) | NULL | Credit limit (credit products) |
| `overdraft_limit` | DECIMAL(15,2) | NULL | Overdraft protection limit |
| `minimum_balance` | DECIMAL(15,2) | NULL | Required minimum balance |
| `is_joint_account` | BOOLEAN | NOT NULL | TRUE if multiple owners |
| `is_primary_account` | BOOLEAN | NOT NULL | TRUE if customer's primary |
| `statement_frequency` | VARCHAR(20) | NULL | Monthly / Quarterly |
| `product_key` | INTEGER | NOT NULL | FK to dim_product |
| `branch_key` | INTEGER | NOT NULL | FK to dim_branch (home branch) |
| `primary_customer_key` | INTEGER | NOT NULL | FK to dim_customer |
| `effective_date` | DATE | NOT NULL | SCD2: Version start date |
| `expiration_date` | DATE | NOT NULL | SCD2: Version end date |
| `is_current` | BOOLEAN | NOT NULL | SCD2: Current flag |
| `record_source` | VARCHAR(50) | NOT NULL | Source system |
| `created_at` | TIMESTAMP | NOT NULL | ETL load timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `account_key`

**Business Key:** `account_number`

**Special Rows:**
- `account_key = -1`: Unknown account

---

### 2.4 dim_product (Product Dimension)

**Purpose:** Categorizes banking products with hierarchical structure.

**Grain:** One row per product

**SCD Type:** Type 1 (overwrite changes)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `product_key` | INTEGER | NOT NULL | Surrogate key |
| `product_code` | VARCHAR(20) | NOT NULL | Business key |
| `product_name` | VARCHAR(100) | NOT NULL | Product marketing name |
| `product_description` | VARCHAR(500) | NULL | Detailed description |
| `product_category` | VARCHAR(50) | NOT NULL | Deposit / Loan / Card |
| `product_subcategory` | VARCHAR(50) | NOT NULL | Checking / Savings / Personal Loan / etc. |
| `product_group` | VARCHAR(50) | NULL | Additional grouping |
| `is_interest_bearing` | BOOLEAN | NOT NULL | Earns/charges interest |
| `is_fee_based` | BOOLEAN | NOT NULL | Has associated fees |
| `is_active` | BOOLEAN | NOT NULL | Currently offered |
| `minimum_opening_balance` | DECIMAL(15,2) | NULL | Required opening deposit |
| `monthly_fee` | DECIMAL(10,2) | NULL | Standard monthly fee |
| `launch_date` | DATE | NULL | Product launch date |
| `retirement_date` | DATE | NULL | Product discontinuation date |
| `regulatory_category` | VARCHAR(50) | NULL | Regulatory classification |
| `created_at` | TIMESTAMP | NOT NULL | Record creation timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `product_key`

**Business Key:** `product_code`

**Special Rows:**
- `product_key = -1`: Unknown product

---

### 2.5 dim_branch (Branch Dimension)

**Purpose:** Represents physical bank locations for geographic analysis.

**Grain:** One row per branch

**SCD Type:** Type 1

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `branch_key` | INTEGER | NOT NULL | Surrogate key |
| `branch_code` | VARCHAR(10) | NOT NULL | Business key |
| `branch_name` | VARCHAR(100) | NOT NULL | Official branch name |
| `branch_type` | VARCHAR(30) | NOT NULL | Full Service / Limited / ATM Only |
| `address_line_1` | VARCHAR(200) | NOT NULL | Street address |
| `address_line_2` | VARCHAR(200) | NULL | Additional address |
| `city` | VARCHAR(100) | NOT NULL | City |
| `state_province` | VARCHAR(50) | NOT NULL | State or province |
| `postal_code` | VARCHAR(20) | NOT NULL | Postal/ZIP code |
| `country` | VARCHAR(50) | NOT NULL | Country |
| `region` | VARCHAR(50) | NOT NULL | Geographic region |
| `district` | VARCHAR(50) | NOT NULL | Administrative district |
| `latitude` | DECIMAL(10,7) | NULL | Geographic latitude |
| `longitude` | DECIMAL(10,7) | NULL | Geographic longitude |
| `phone_number` | VARCHAR(20) | NULL | Branch phone |
| `manager_name` | VARCHAR(100) | NULL | Current manager |
| `employee_count` | INTEGER | NULL | Number of employees |
| `atm_count` | INTEGER | NULL | Number of ATMs |
| `size_tier` | VARCHAR(20) | NULL | Small / Medium / Large |
| `opening_date` | DATE | NOT NULL | Branch open date |
| `closing_date` | DATE | NULL | Branch close date |
| `is_active` | BOOLEAN | NOT NULL | Currently operating |
| `created_at` | TIMESTAMP | NOT NULL | Record creation timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `branch_key`

**Business Key:** `branch_code`

**Special Rows:**
- `branch_key = -1`: Unknown branch
- `branch_key = 0`: Not applicable (digital-only transactions)

---

### 2.6 dim_channel (Channel Dimension)

**Purpose:** Categorizes transaction channels for digital transformation analysis.

**Grain:** One row per channel

**SCD Type:** Type 1 (static reference data)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `channel_key` | INTEGER | NOT NULL | Surrogate key |
| `channel_code` | VARCHAR(20) | NOT NULL | Business key |
| `channel_name` | VARCHAR(50) | NOT NULL | Channel description |
| `channel_category` | VARCHAR(20) | NOT NULL | Physical / Digital |
| `channel_subcategory` | VARCHAR(30) | NULL | More specific grouping |
| `is_self_service` | BOOLEAN | NOT NULL | Customer-initiated |
| `is_digital` | BOOLEAN | NOT NULL | Online/mobile vs. in-person |
| `is_automated` | BOOLEAN | NOT NULL | Automated vs. human-assisted |
| `operating_hours` | VARCHAR(50) | NULL | Typical availability |
| `sort_order` | INTEGER | NULL | Display ordering |
| `is_active` | BOOLEAN | NOT NULL | Currently available |
| `created_at` | TIMESTAMP | NOT NULL | Record creation timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `channel_key`

**Business Key:** `channel_code`

**Reference Data:**

| channel_key | channel_code | channel_name | channel_category | is_self_service |
|-------------|--------------|--------------|------------------|-----------------|
| 1 | BRANCH_TELLER | Branch Teller | Physical | FALSE |
| 2 | BRANCH_KIOSK | Branch Self-Service Kiosk | Physical | TRUE |
| 3 | ATM | ATM | Physical | TRUE |
| 4 | ONLINE | Online Banking | Digital | TRUE |
| 5 | MOBILE | Mobile App | Digital | TRUE |
| 6 | PHONE_IVR | Phone Banking (IVR) | Digital | TRUE |
| 7 | PHONE_AGENT | Phone Banking (Agent) | Digital | FALSE |
| 8 | INTERNAL | Internal Transfer | Internal | TRUE |
| -1 | UNKNOWN | Unknown Channel | Unknown | FALSE |

---

### 2.7 dim_transaction_type (Transaction Type Dimension)

**Purpose:** Categorizes transactions for volume and revenue analysis.

**Grain:** One row per transaction type

**SCD Type:** Type 1 (static reference data)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `transaction_type_key` | INTEGER | NOT NULL | Surrogate key |
| `transaction_type_code` | VARCHAR(20) | NOT NULL | Business key |
| `transaction_type_name` | VARCHAR(50) | NOT NULL | Description |
| `transaction_category` | VARCHAR(30) | NOT NULL | High-level category |
| `transaction_subcategory` | VARCHAR(30) | NULL | More specific category |
| `direction` | CHAR(1) | NOT NULL | D=Debit, C=Credit |
| `affects_balance` | BOOLEAN | NOT NULL | Changes account balance |
| `is_fee_generating` | BOOLEAN | NOT NULL | May incur fees |
| `is_interest_related` | BOOLEAN | NOT NULL | Interest posting |
| `requires_approval` | BOOLEAN | NOT NULL | Needs authorization |
| `gl_account_code` | VARCHAR(20) | NULL | General ledger mapping |
| `sort_order` | INTEGER | NULL | Display ordering |
| `is_active` | BOOLEAN | NOT NULL | Currently used |
| `created_at` | TIMESTAMP | NOT NULL | Record creation timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |

**Primary Key:** `transaction_type_key`

**Business Key:** `transaction_type_code`

**Reference Data:**

| transaction_type_key | transaction_type_code | transaction_type_name | transaction_category | direction |
|---------------------|----------------------|----------------------|---------------------|-----------|
| 1 | CASH_DEP | Cash Deposit | Deposit | C |
| 2 | CHECK_DEP | Check Deposit | Deposit | C |
| 3 | DIRECT_DEP | Direct Deposit | Deposit | C |
| 4 | WIRE_IN | Incoming Wire | Transfer | C |
| 5 | CASH_WD | Cash Withdrawal | Withdrawal | D |
| 6 | ATM_WD | ATM Withdrawal | Withdrawal | D |
| 7 | CHECK_WD | Check Written | Withdrawal | D |
| 8 | WIRE_OUT | Outgoing Wire | Transfer | D |
| 9 | ACH_IN | ACH Credit | Transfer | C |
| 10 | ACH_OUT | ACH Debit | Transfer | D |
| 11 | TRANSFER_IN | Internal Transfer In | Transfer | C |
| 12 | TRANSFER_OUT | Internal Transfer Out | Transfer | D |
| 13 | INT_CREDIT | Interest Credit | Interest | C |
| 14 | INT_DEBIT | Interest Charge | Interest | D |
| 15 | FEE | Service Fee | Fee | D |
| 16 | FEE_REFUND | Fee Refund | Fee | C |
| 17 | BILL_PAY | Bill Payment | Payment | D |
| 18 | POS | Point of Sale | Payment | D |
| 19 | ADJUSTMENT | Adjustment | Adjustment | C/D |
| -1 | UNKNOWN | Unknown Transaction | Unknown | D |

---

## 3. Fact Tables - Detailed Specifications

### 3.1 fact_transaction (Transaction Fact)

**Purpose:** Captures individual financial transactions at the atomic level.

**Grain:** One row per transaction

**Fact Table Type:** Transaction (accumulating events)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `transaction_key` | BIGINT | NOT NULL | Surrogate key |
| `transaction_id` | VARCHAR(30) | NOT NULL | Business key (source system ID) |
| `transaction_date_key` | INTEGER | NOT NULL | FK to dim_date |
| `transaction_time` | TIME | NOT NULL | Time of transaction |
| `account_key` | INTEGER | NOT NULL | FK to dim_account |
| `customer_key` | INTEGER | NOT NULL | FK to dim_customer |
| `product_key` | INTEGER | NOT NULL | FK to dim_product |
| `branch_key` | INTEGER | NOT NULL | FK to dim_branch |
| `channel_key` | INTEGER | NOT NULL | FK to dim_channel |
| `transaction_type_key` | INTEGER | NOT NULL | FK to dim_transaction_type |
| `transaction_amount` | DECIMAL(15,2) | NOT NULL | Transaction value |
| `fee_amount` | DECIMAL(10,2) | NOT NULL | Associated fee (0 if none) |
| `running_balance_amount` | DECIMAL(15,2) | NULL | Balance after transaction |
| `transaction_description` | VARCHAR(200) | NULL | Transaction memo |
| `reference_number` | VARCHAR(50) | NULL | External reference |
| `created_at` | TIMESTAMP | NOT NULL | ETL load timestamp |

**Primary Key:** `transaction_key`

**Natural Key:** `transaction_id`

**Foreign Keys:**
- `transaction_date_key` → `dim_date(date_key)`
- `account_key` → `dim_account(account_key)`
- `customer_key` → `dim_customer(customer_key)`
- `product_key` → `dim_product(product_key)`
- `branch_key` → `dim_branch(branch_key)`
- `channel_key` → `dim_channel(channel_key)`
- `transaction_type_key` → `dim_transaction_type(transaction_type_key)`

**Indexes:**
- Primary key index on `transaction_key`
- Composite index on `transaction_date_key, account_key`
- Index on `customer_key`
- Index on `transaction_id` (for lookups)

**Measures Summary:**

| Measure | Additivity | Notes |
|---------|------------|-------|
| `transaction_amount` | Additive | Sum across all dimensions |
| `fee_amount` | Additive | Sum for fee revenue |
| `running_balance_amount` | Non-additive | Point-in-time only |

---

### 3.2 fact_daily_account_snapshot (Daily Account Snapshot Fact)

**Purpose:** Captures end-of-day account state for balance trending and point-in-time analysis.

**Grain:** One row per account per day

**Fact Table Type:** Periodic Snapshot

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `snapshot_key` | BIGINT | NOT NULL | Surrogate key |
| `date_key` | INTEGER | NOT NULL | FK to dim_date |
| `account_key` | INTEGER | NOT NULL | FK to dim_account |
| `customer_key` | INTEGER | NOT NULL | FK to dim_customer |
| `product_key` | INTEGER | NOT NULL | FK to dim_product |
| `branch_key` | INTEGER | NOT NULL | FK to dim_branch |
| `balance_amount` | DECIMAL(15,2) | NOT NULL | End-of-day balance |
| `available_balance_amount` | DECIMAL(15,2) | NOT NULL | Available after holds |
| `hold_amount` | DECIMAL(15,2) | NOT NULL | Held funds |
| `accrued_interest_amount` | DECIMAL(15,4) | NOT NULL | Accrued interest |
| `transaction_count` | INTEGER | NOT NULL | Transactions today |
| `debit_count` | INTEGER | NOT NULL | Debit count today |
| `credit_count` | INTEGER | NOT NULL | Credit count today |
| `debit_amount` | DECIMAL(15,2) | NOT NULL | Total debits today |
| `credit_amount` | DECIMAL(15,2) | NOT NULL | Total credits today |
| `account_status` | VARCHAR(20) | NOT NULL | Status as of snapshot |
| `days_since_last_activity` | INTEGER | NULL | Days since last txn |
| `created_at` | TIMESTAMP | NOT NULL | ETL load timestamp |

**Primary Key:** `snapshot_key`

**Natural Key:** `date_key, account_key` (composite)

**Foreign Keys:**
- `date_key` → `dim_date(date_key)`
- `account_key` → `dim_account(account_key)`
- `customer_key` → `dim_customer(customer_key)`
- `product_key` → `dim_product(product_key)`
- `branch_key` → `dim_branch(branch_key)`

**Indexes:**
- Primary key index on `snapshot_key`
- Unique index on `date_key, account_key`
- Index on `account_key, date_key` (for account history queries)
- Index on `customer_key`

**Measures Summary:**

| Measure | Additivity | Notes |
|---------|------------|-------|
| `balance_amount` | Semi-additive | Sum across accounts, not dates |
| `available_balance_amount` | Semi-additive | Sum across accounts, not dates |
| `hold_amount` | Semi-additive | Sum across accounts, not dates |
| `accrued_interest_amount` | Semi-additive | Sum across accounts, not dates |
| `transaction_count` | Additive | Sum across all dimensions |
| `debit_count` | Additive | Sum across all dimensions |
| `credit_count` | Additive | Sum across all dimensions |
| `debit_amount` | Additive | Sum across all dimensions |
| `credit_amount` | Additive | Sum across all dimensions |

---

### 3.3 fact_monthly_account_summary (Monthly Account Summary Fact)

**Purpose:** Pre-aggregated monthly metrics for common reporting patterns.

**Grain:** One row per account per month

**Fact Table Type:** Aggregate Fact (derived from daily snapshots)

| Column Name | Data Type | Nullable | Description |
|-------------|-----------|----------|-------------|
| `monthly_summary_key` | BIGINT | NOT NULL | Surrogate key |
| `month_key` | INTEGER | NOT NULL | FK to dim_date (first of month) |
| `month_end_date_key` | INTEGER | NOT NULL | FK to dim_date (last of month) |
| `account_key` | INTEGER | NOT NULL | FK to dim_account |
| `customer_key` | INTEGER | NOT NULL | FK to dim_customer |
| `product_key` | INTEGER | NOT NULL | FK to dim_product |
| `branch_key` | INTEGER | NOT NULL | FK to dim_branch |
| `opening_balance_amount` | DECIMAL(15,2) | NOT NULL | First day balance |
| `closing_balance_amount` | DECIMAL(15,2) | NOT NULL | Last day balance |
| `average_daily_balance_amount` | DECIMAL(15,2) | NOT NULL | Mean of daily balances |
| `minimum_balance_amount` | DECIMAL(15,2) | NOT NULL | Lowest balance |
| `maximum_balance_amount` | DECIMAL(15,2) | NOT NULL | Highest balance |
| `total_debit_amount` | DECIMAL(15,2) | NOT NULL | Sum of debits |
| `total_credit_amount` | DECIMAL(15,2) | NOT NULL | Sum of credits |
| `total_transaction_count` | INTEGER | NOT NULL | Total transactions |
| `total_debit_count` | INTEGER | NOT NULL | Debit transaction count |
| `total_credit_count` | INTEGER | NOT NULL | Credit transaction count |
| `total_fee_amount` | DECIMAL(15,2) | NOT NULL | Sum of fees charged |
| `interest_earned_amount` | DECIMAL(15,4) | NOT NULL | Interest credited |
| `interest_paid_amount` | DECIMAL(15,4) | NOT NULL | Interest charged |
| `days_with_activity` | INTEGER | NOT NULL | Days with transactions |
| `days_in_month` | INTEGER | NOT NULL | Calendar days |
| `account_status_start` | VARCHAR(20) | NOT NULL | Status at month start |
| `account_status_end` | VARCHAR(20) | NOT NULL | Status at month end |
| `created_at` | TIMESTAMP | NOT NULL | ETL load timestamp |

**Primary Key:** `monthly_summary_key`

**Natural Key:** `month_key, account_key` (composite)

**Foreign Keys:**
- `month_key` → `dim_date(date_key)`
- `month_end_date_key` → `dim_date(date_key)`
- `account_key` → `dim_account(account_key)`
- `customer_key` → `dim_customer(customer_key)`
- `product_key` → `dim_product(product_key)`
- `branch_key` → `dim_branch(branch_key)`

**Indexes:**
- Primary key index on `monthly_summary_key`
- Unique index on `month_key, account_key`
- Index on `account_key`
- Index on `customer_key`

**Measures Summary:**

| Measure | Additivity | Notes |
|---------|------------|-------|
| `opening_balance_amount` | Semi-additive | Point-in-time |
| `closing_balance_amount` | Semi-additive | Point-in-time |
| `average_daily_balance_amount` | Semi-additive | Cannot sum averages |
| `minimum_balance_amount` | Non-additive | Point-in-time minimum |
| `maximum_balance_amount` | Non-additive | Point-in-time maximum |
| `total_debit_amount` | Additive | Sum across all |
| `total_credit_amount` | Additive | Sum across all |
| `total_transaction_count` | Additive | Sum across all |
| `total_fee_amount` | Additive | Sum across all |
| `interest_earned_amount` | Additive | Sum across all |
| `days_with_activity` | Additive | Sum across accounts |

---

## 4. Conformed Dimensions Matrix

| Dimension | fact_transaction | fact_daily_account_snapshot | fact_monthly_account_summary |
|-----------|-----------------|---------------------------|----------------------------|
| dim_date | ✓ (transaction_date_key) | ✓ (date_key) | ✓ (month_key, month_end_date_key) |
| dim_customer | ✓ | ✓ | ✓ |
| dim_account | ✓ | ✓ | ✓ |
| dim_product | ✓ | ✓ | ✓ |
| dim_branch | ✓ | ✓ | ✓ |
| dim_channel | ✓ | - | - |
| dim_transaction_type | ✓ | - | - |

---

## 5. Design Decisions and Trade-offs

### 5.1 Why Star Schema Over Snowflake

| Consideration | Star Schema Choice | Rationale |
|---------------|-------------------|-----------|
| Query Performance | Fewer joins | Direct dimension-fact joins |
| Query Simplicity | Easier SQL | Business users can understand |
| ETL Complexity | Slightly higher | Dimension denormalization upfront |
| Storage | Higher (denormalization) | Acceptable trade-off for speed |
| Flexibility | High | Easy to add new dimensions |

### 5.2 SCD Type 2 Decisions

| Dimension | SCD Type | Rationale |
|-----------|----------|-----------|
| dim_customer | Type 2 | Segment changes affect historical analysis |
| dim_account | Type 2 | Status and rate changes need tracking |
| dim_product | Type 1 | Product changes are infrequent and minor |
| dim_branch | Type 1 | Location changes are rare |
| dim_channel | Type 1 | Static reference data |
| dim_transaction_type | Type 1 | Static reference data |

### 5.3 Grain Selection Rationale

| Fact Table | Grain | Why This Grain |
|------------|-------|----------------|
| fact_transaction | Atomic transaction | Enables any aggregation; maximum flexibility |
| fact_daily_account_snapshot | Account + Day | Enables balance trending; daily is standard banking granularity |
| fact_monthly_account_summary | Account + Month | Pre-aggregation for common monthly reports |

---

*Document Version: 1.0*  
*Last Updated: December 2024*

