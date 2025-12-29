# Business Requirements Document
## Cloud Data Warehouse for Banking Analytics

---

## 1. Executive Summary

This document defines the business requirements for a Cloud Data Warehouse designed to support analytical reporting for a retail banking institution. The warehouse enables data-driven decision-making across customer behavior analysis, account management, transaction monitoring, and product performance evaluation.

**Target Platform:** AWS RDS (PostgreSQL)  
**Architecture:** Star Schema  
**Primary Users:** Business Analysts, Data Analysts, Finance Teams, Risk Management

---

## 2. Business Context

### 2.1 Organization Profile

The data warehouse serves a retail bank with the following operational characteristics:
- Multiple branch locations across geographic regions
- Diverse product portfolio (checking accounts, savings accounts, loans, credit cards, certificates of deposit)
- Customer base spanning individual consumers and small businesses
- Multi-channel interactions (branch, ATM, online banking, mobile banking)

### 2.2 Current State Challenges

| Challenge | Business Impact |
|-----------|-----------------|
| Fragmented customer data across operational systems | Inability to create unified customer view |
| No historical tracking of account attribute changes | Cannot analyze customer lifecycle patterns |
| Transaction data locked in OLTP systems | Slow, resource-intensive ad-hoc queries |
| Inconsistent date/time handling | Unreliable time-based aggregations |
| No standardized dimensional model | Each report requires custom logic |

### 2.3 Strategic Objectives

1. **Unified Analytics Platform:** Consolidate banking data into a single source of truth
2. **Historical Intelligence:** Track changes over time for trend analysis and regulatory compliance
3. **Query Performance:** Enable sub-second response times for standard analytical queries
4. **Scalability:** Design for growth without architectural rework
5. **Auditability:** Maintain complete lineage for regulatory requirements (Basel III, SOX)

---

## 3. Analytical Use Cases

### 3.1 Customer Analytics

| Use Case ID | Use Case Name | Business Question | Priority |
|-------------|---------------|-------------------|----------|
| CA-001 | Customer Segmentation | How are customers distributed across segments (mass market, affluent, high net worth) over time? | High |
| CA-002 | Customer Lifetime Value | What is the total revenue contribution per customer across all products? | High |
| CA-003 | Geographic Distribution | How does customer density vary by region, branch, and demographic? | Medium |
| CA-004 | Customer Acquisition Trends | What are monthly/quarterly customer acquisition rates by channel? | Medium |
| CA-005 | Customer Churn Analysis | Which customer segments show declining engagement patterns? | High |

### 3.2 Account Analytics

| Use Case ID | Use Case Name | Business Question | Priority |
|-------------|---------------|-------------------|----------|
| AC-001 | Account Balance Trends | How do average account balances trend over time by product type? | High |
| AC-002 | Dormant Account Detection | Which accounts have shown no activity for 90+ days? | Medium |
| AC-003 | Account Product Mix | What is the distribution of accounts across product types? | Medium |
| AC-004 | Account Status Changes | How many accounts transitioned between statuses (active/dormant/closed) per period? | Medium |
| AC-005 | Multi-Account Relationships | How many products does each customer hold on average? | High |

### 3.3 Transaction Analytics

| Use Case ID | Use Case Name | Business Question | Priority |
|-------------|---------------|-------------------|----------|
| TX-001 | Transaction Volume Analysis | What are daily/weekly/monthly transaction volumes by type? | High |
| TX-002 | Transaction Value Distribution | What is the distribution of transaction amounts by category? | High |
| TX-003 | Channel Performance | How do transaction patterns differ across channels (branch, ATM, online, mobile)? | High |
| TX-004 | Peak Activity Periods | What are the busiest hours/days for transaction processing? | Medium |
| TX-005 | Fee Revenue Analysis | What are fee revenues by transaction type and customer segment? | High |

### 3.4 Product Performance

| Use Case ID | Use Case Name | Business Question | Priority |
|-------------|---------------|-------------------|----------|
| PP-001 | Product Profitability | Which products generate the highest net interest income? | High |
| PP-002 | Product Adoption Rates | What is the adoption rate trend for each product category? | Medium |
| PP-003 | Cross-Sell Effectiveness | Which product combinations are most common among customers? | High |
| PP-004 | Loan Portfolio Health | What is the distribution of loan accounts by status (current, delinquent, default)? | High |
| PP-005 | Interest Rate Impact | How do rate changes affect product balances and customer behavior? | Medium |

### 3.5 Time-Based Financial Metrics

| Use Case ID | Use Case Name | Business Question | Priority |
|-------------|---------------|-------------------|----------|
| TM-001 | Month-End Balances | What are month-end balances for all accounts? | High |
| TM-002 | Year-over-Year Comparison | How do key metrics compare to the same period last year? | High |
| TM-003 | Quarterly Reporting | What are aggregated metrics for regulatory quarterly reports? | High |
| TM-004 | Seasonal Patterns | What seasonal patterns exist in customer behavior and transaction volumes? | Medium |
| TM-005 | Fiscal Period Analysis | How do metrics align with fiscal calendar periods? | Medium |

---

## 4. Fact Table Definitions

### 4.1 Fact: Daily Account Snapshot (`fact_daily_account_snapshot`)

**Grain:** One row per account per day

**Business Purpose:** Enables balance trending, dormancy detection, and point-in-time account analysis. This is a periodic snapshot fact table that captures the state of each account at end-of-day.

| Measure | Description | Additivity |
|---------|-------------|------------|
| `balance_amount` | End-of-day account balance | Semi-additive (additive across all dimensions except date) |
| `available_balance_amount` | Available balance after holds | Semi-additive |
| `hold_amount` | Total held funds | Semi-additive |
| `accrued_interest_amount` | Interest accrued but not posted | Semi-additive |
| `transaction_count` | Number of transactions on this day | Additive |
| `debit_count` | Number of debit transactions | Additive |
| `credit_count` | Number of credit transactions | Additive |
| `debit_amount` | Total debit amount for the day | Additive |
| `credit_amount` | Total credit amount for the day | Additive |

**Dimensional References:**
- `date_key` → `dim_date`
- `account_key` → `dim_account`
- `customer_key` → `dim_customer`
- `product_key` → `dim_product`
- `branch_key` → `dim_branch`

### 4.2 Fact: Transaction (`fact_transaction`)

**Grain:** One row per individual transaction

**Business Purpose:** Supports transaction volume analysis, channel performance, fee revenue analysis, and detailed transaction-level investigation.

| Measure | Description | Additivity |
|---------|-------------|------------|
| `transaction_amount` | Transaction value (absolute) | Additive |
| `fee_amount` | Associated fee charged | Additive |
| `running_balance_amount` | Balance after transaction | Non-additive |

**Dimensional References:**
- `transaction_date_key` → `dim_date`
- `transaction_time_key` → `dim_time` (optional, for intraday analysis)
- `account_key` → `dim_account`
- `customer_key` → `dim_customer`
- `product_key` → `dim_product`
- `branch_key` → `dim_branch`
- `channel_key` → `dim_channel`
- `transaction_type_key` → `dim_transaction_type`

### 4.3 Fact: Monthly Account Summary (`fact_monthly_account_summary`)

**Grain:** One row per account per month

**Business Purpose:** Pre-aggregated monthly metrics for performance reporting, trend analysis, and regulatory submissions. Reduces query complexity for common monthly aggregations.

| Measure | Description | Additivity |
|---------|-------------|------------|
| `opening_balance_amount` | Balance at month start | Semi-additive |
| `closing_balance_amount` | Balance at month end | Semi-additive |
| `average_daily_balance_amount` | Average of daily balances | Semi-additive |
| `minimum_balance_amount` | Lowest balance during month | Non-additive |
| `maximum_balance_amount` | Highest balance during month | Non-additive |
| `total_debit_amount` | Sum of all debits | Additive |
| `total_credit_amount` | Sum of all credits | Additive |
| `total_transaction_count` | Count of all transactions | Additive |
| `total_fee_amount` | Sum of all fees charged | Additive |
| `interest_earned_amount` | Interest credited during month | Additive |
| `interest_paid_amount` | Interest paid (for loans) | Additive |
| `days_with_activity` | Days with at least one transaction | Additive |

**Dimensional References:**
- `month_key` → `dim_date` (first day of month)
- `account_key` → `dim_account`
- `customer_key` → `dim_customer`
- `product_key` → `dim_product`
- `branch_key` → `dim_branch`

---

## 5. Dimension Definitions

### 5.1 Dimension: Date (`dim_date`)

**Type:** Conformed, Role-Playing

**Purpose:** Enables all time-based analysis. This is a pre-populated dimension covering the analytical range (typically 10+ years past and 2+ years future).

**Key Attributes:**
- Calendar hierarchy (year, quarter, month, week, day)
- Fiscal hierarchy (fiscal year, fiscal quarter, fiscal period)
- Day characteristics (weekday/weekend, holiday flag)
- Relative flags (is_current_month, is_last_30_days)

### 5.2 Dimension: Customer (`dim_customer`)

**Type:** SCD Type 2

**Purpose:** Tracks customer attributes with full historical changes. Essential for analyzing how customer segment changes impact behavior.

**Key Attributes:**
- Customer demographics (age band, gender, income band)
- Geographic attributes (city, state, region, country)
- Relationship attributes (acquisition date, acquisition channel)
- Segmentation (customer segment, risk rating)
- Status (active, inactive, deceased, closed)

**SCD Type 2 Implementation:**
- `effective_date` / `expiration_date` for version validity
- `is_current_flag` for current record identification
- `customer_business_key` remains constant; `customer_key` (surrogate) changes per version

### 5.3 Dimension: Account (`dim_account`)

**Type:** SCD Type 2

**Purpose:** Tracks account attributes with historical changes. Supports analysis of how account status transitions affect balances.

**Key Attributes:**
- Account identification (account number - business key)
- Account status (active, dormant, closed, frozen)
- Account characteristics (opening date, closing date, interest rate tier)
- Ownership (primary holder, joint account flag)

### 5.4 Dimension: Product (`dim_product`)

**Type:** SCD Type 1 (with effective dates for major changes)

**Purpose:** Categorizes banking products and their hierarchies.

**Key Attributes:**
- Product hierarchy (category, subcategory, product name)
- Product characteristics (interest-bearing flag, fee structure type)
- Regulatory classification

### 5.5 Dimension: Branch (`dim_branch`)

**Type:** SCD Type 1

**Purpose:** Identifies physical branch locations for geographic analysis.

**Key Attributes:**
- Branch identification (branch code, branch name)
- Geographic hierarchy (region, district, city, state)
- Branch characteristics (size tier, ATM count)

### 5.6 Dimension: Channel (`dim_channel`)

**Type:** Static/SCD Type 1

**Purpose:** Categorizes transaction channels for channel performance analysis.

**Key Attributes:**
- Channel type (branch, ATM, online, mobile, phone)
- Channel category (physical, digital)
- Self-service flag

### 5.7 Dimension: Transaction Type (`dim_transaction_type`)

**Type:** Static/SCD Type 1

**Purpose:** Categorizes transactions for volume and value analysis.

**Key Attributes:**
- Transaction type code and description
- Transaction category (deposit, withdrawal, transfer, payment, fee)
- Direction (debit, credit)
- Fee-generating flag

---

## 6. Data Quality Requirements

| Requirement | Description | Validation Rule |
|-------------|-------------|-----------------|
| Referential Integrity | All fact foreign keys must match dimension keys | FK constraint enforcement |
| Date Completeness | No gaps in date dimension within analytical range | Daily date existence check |
| Balance Consistency | Daily snapshot balances must reconcile with transaction history | Sum of transactions = balance change |
| Surrogate Key Uniqueness | All surrogate keys must be unique within their table | PK constraint enforcement |
| SCD Version Integrity | No overlapping date ranges for same business key | Non-overlapping date range check |
| Null Handling | Measures must not be NULL (use 0 for missing numeric) | NOT NULL constraints on measures |

---

## 7. Reporting Requirements

### 7.1 Standard Reports

| Report Name | Frequency | Primary Fact Table | Key Metrics |
|-------------|-----------|-------------------|-------------|
| Daily Balance Summary | Daily | fact_daily_account_snapshot | Total balances by product |
| Transaction Volume Report | Daily | fact_transaction | Transaction counts, amounts by channel |
| Monthly Performance Dashboard | Monthly | fact_monthly_account_summary | MoM growth, average balances |
| Customer Segment Analysis | Monthly | fact_daily_account_snapshot | Balances by segment |
| Product Profitability | Quarterly | fact_monthly_account_summary | Net interest, fee revenue |

### 7.2 Ad-Hoc Query Patterns

1. **Point-in-time balance queries** using daily snapshots
2. **Rolling window aggregations** (7-day, 30-day, 90-day)
3. **Year-over-year comparisons** using date dimension fiscal attributes
4. **Customer cohort analysis** using SCD Type 2 effective dates
5. **Channel shift analysis** comparing digital vs. physical transactions

---

## 8. Non-Functional Requirements

| Requirement | Specification |
|-------------|---------------|
| Query Response Time | < 10 seconds for standard reports; < 30 seconds for complex ad-hoc |
| Data Freshness | T+1 for most data; same-day for critical metrics |
| Historical Retention | 7 years minimum for regulatory compliance |
| Concurrent Users | Support 50 concurrent analytical sessions |
| Availability | 99.5% uptime during business hours |

---

## 9. Assumptions and Constraints

### 9.1 Assumptions

1. Source system data quality is validated before warehouse loading
2. Customer and account data is available with consistent business keys
3. Transaction data includes channel and type classification
4. Fiscal calendar aligns with standard calendar year (adjustable)
5. Currency is single (no multi-currency requirements at this stage)

### 9.2 Constraints

1. PostgreSQL compatibility required (no vendor-specific extensions)
2. Docker containerization for all data processing
3. Environment-based configuration (no hardcoded credentials)
4. Star schema architecture (no snowflaking of dimensions)

---

## 10. Success Criteria

| Criterion | Measurement | Target |
|-----------|-------------|--------|
| Schema Implementation | All tables created and validated | 100% DDL deployed |
| Data Model Coverage | Business questions answerable | All Priority High use cases |
| Query Performance | Response time for standard queries | < 10 seconds |
| Documentation Completeness | All artifacts present | Full GitHub-ready package |
| Interview Readiness | Can explain design decisions | Clear rationale documented |

---

*Document Version: 1.0*  
*Last Updated: December 2024*

