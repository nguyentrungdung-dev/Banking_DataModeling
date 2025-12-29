# Design Rationale
## Cloud Data Warehouse for Banking Analytics

---

## 1. Overview

This document explains the reasoning behind key design decisions in the banking data warehouse. Each decision is presented with context, alternatives considered, and justification for the chosen approach.

---

## 2. Architecture Decisions

### 2.1 Star Schema Over Snowflake Schema

**Decision:** Implement a pure Star Schema without normalizing dimensions.

**Alternatives Considered:**
- Snowflake Schema (normalized dimensions)
- Data Vault
- Flat/denormalized tables

**Rationale:**

| Factor | Star Schema Advantage |
|--------|----------------------|
| Query Performance | Fewer joins between facts and dimensions |
| Query Simplicity | Business users can understand the model easily |
| BI Tool Compatibility | Most BI tools optimize for star schemas |
| Aggregation Speed | Direct dimension-to-fact paths |

**Trade-offs Accepted:**
- Storage increase due to dimension denormalization: ~15-20% additional storage
- ETL complexity slightly higher for dimension updates
- Potential redundancy in dimension data

**Why This Trade-off Works:**
In analytical workloads, query performance dominates cost considerations. The storage overhead is minimal compared to fact table sizes, and modern columnar compression (available in PostgreSQL extensions) further reduces impact.

---

### 2.2 PostgreSQL on AWS RDS

**Decision:** Use AWS RDS PostgreSQL as the data warehouse platform.

**Alternatives Considered:**
- Amazon Redshift (MPP columnar)
- Snowflake (cloud DW)
- Self-managed PostgreSQL on EC2
- Azure Synapse

**Rationale:**

| Factor | PostgreSQL on RDS |
|--------|------------------|
| Cost Efficiency | Lower cost for moderate data volumes (<1TB) |
| SQL Compatibility | Standard SQL, no proprietary syntax |
| Operational Overhead | Managed service reduces DBA burden |
| Skill Availability | Wide PostgreSQL expertise in market |
| Feature Set | Full OLTP compatibility enables hybrid workloads |

**When to Reconsider:**
- Data volume exceeds 1TB: Consider Redshift or Snowflake
- Concurrent query users exceed 50: Consider MPP solutions
- Sub-second query requirements: Consider in-memory solutions

**Hybrid Approach:**
PostgreSQL can serve as a development and staging environment even if production moves to Redshift, as SQL is highly portable.

---

### 2.3 Docker for Environment Management

**Decision:** Containerize all data processing with Docker.

**Alternatives Considered:**
- Direct installation on development machines
- Virtual machines
- AWS Lambda for ETL

**Rationale:**

| Factor | Docker Advantage |
|--------|-----------------|
| Reproducibility | Identical environment across dev, test, and staging |
| Isolation | No dependency conflicts with host system |
| Portability | Works on Windows, Mac, Linux |
| CI/CD Integration | Easy to integrate with GitHub Actions, GitLab CI |
| Documentation | Dockerfile IS the environment specification |

**Security Consideration:**
Docker images are built with no embedded credentials. All secrets are injected via environment variables at runtime, following the twelve-factor app methodology.

---

## 3. Data Modeling Decisions

### 3.1 SCD Type 2 for Customer and Account Dimensions

**Decision:** Implement full SCD Type 2 for `dim_customer` and `dim_account`.

**Alternatives Considered:**
- SCD Type 1 (overwrite)
- SCD Type 3 (previous value column)
- SCD Type 4 (history table)
- SCD Type 6 (hybrid)

**Rationale:**

| Dimension | SCD Type | Justification |
|-----------|----------|---------------|
| dim_customer | Type 2 | Customer segment changes directly impact profitability analysis. Historical segment tracking is essential for cohort analysis. |
| dim_account | Type 2 | Account status transitions (Active → Dormant → Closed) and rate changes must be preserved for regulatory reporting and trend analysis. |
| dim_product | Type 1 | Products rarely change; when they do, changes apply retroactively. Historical product definitions are not analytically meaningful. |
| dim_branch | Type 1 | Branch attributes (name, manager) rarely change. Closure dates are tracked explicitly. |
| dim_channel | Type 1 | Static reference data. Channel definitions don't change. |
| dim_transaction_type | Type 1 | Static classification. Changes would indicate new transaction types, handled as inserts. |

**SCD Type 2 Implementation Pattern:**

```sql
-- Columns for SCD Type 2 tracking
effective_date      DATE NOT NULL,
expiration_date     DATE NOT NULL,  -- '9999-12-31' for current
is_current          BOOLEAN NOT NULL

-- Query current record
WHERE is_current = TRUE

-- Query as-of date (point-in-time)
WHERE effective_date <= @target_date 
  AND expiration_date >= @target_date
```

---

### 3.2 Three-Fact Table Design

**Decision:** Implement three fact tables with different grains.

| Fact Table | Grain | Purpose |
|------------|-------|---------|
| fact_transaction | One row per transaction | Atomic detail for any aggregation |
| fact_daily_account_snapshot | One row per account per day | Balance trending, dormancy detection |
| fact_monthly_account_summary | One row per account per month | Pre-aggregated monthly reporting |

**Why Three Tables:**

1. **fact_transaction** (Atomic Grain)
   - Enables any aggregation pattern
   - Complete audit trail
   - Maximum flexibility
   - Trade-off: Large volume, requires more compute

2. **fact_daily_account_snapshot** (Periodic Snapshot)
   - Balances are point-in-time; cannot be derived from transactions alone (need starting balance)
   - Enables "what was the balance on date X" queries
   - Trade-off: Grows by (accounts × days)

3. **fact_monthly_account_summary** (Aggregate)
   - Pre-calculates common monthly metrics
   - Reduces query time for standard reports
   - Trade-off: Some flexibility loss; must know needed aggregations in advance

**Query Pattern Guidance:**

| Query Type | Recommended Fact Table |
|------------|----------------------|
| Transaction detail, channel analysis | fact_transaction |
| Balance trends, as-of queries | fact_daily_account_snapshot |
| Monthly reports, MoM comparison | fact_monthly_account_summary |

---

### 3.3 Date Dimension Design

**Decision:** Pre-populated date dimension with extensive attributes.

**Key Design Elements:**

1. **Surrogate Key Format:** YYYYMMDD integer
   - Enables efficient range queries (BETWEEN 20240101 AND 20241231)
   - Human-readable
   - Smaller than DATE type in joins

2. **Pre-populated Range:** 2015-2030 (16 years)
   - Covers historical analysis needs
   - Extends into future for forecasting date references
   - ~5,840 rows (negligible storage)

3. **Fiscal Calendar Separate from Calendar:**
   - Fiscal year may differ from calendar year
   - Configurable in dimension (currently aligned with calendar)

4. **Business Day Logic:**
   - is_weekend: Saturday/Sunday
   - is_holiday: Populated separately (bank-specific holidays)
   - is_business_day: NOT (is_weekend OR is_holiday)

**Role-Playing Dimension:**
The date dimension is referenced multiple times with different role names:
- `transaction_date_key`
- `effective_date_key`
- `month_key`

This is a standard pattern and does not require separate tables.

---

### 3.4 Degenerate Dimensions

**Decision:** Store `transaction_id` in fact table as degenerate dimension.

**Rationale:**
- Transaction ID has no interesting attributes beyond itself
- One-to-one with fact rows
- Creating a dimension table would add no value
- Keeping in fact enables source system traceability

**Other Degenerate Dimensions:**
- `transaction_description`
- `reference_number` (check numbers, wire references)

---

## 4. Attribute Placement Decisions

### 4.1 Why Attributes Belong in Dimensions (Not Facts)

**Rule:** Facts contain only measures and foreign keys. Descriptions belong in dimensions.

**Example - Customer Segment:**

❌ **Wrong: Segment in Fact Table**
```sql
fact_daily_account_snapshot (
    ...,
    customer_segment VARCHAR(30),  -- NO! This is descriptive
    ...
)
```

✅ **Correct: Segment in Dimension**
```sql
dim_customer (
    customer_key,
    customer_segment VARCHAR(30),  -- YES! Attribute of customer
    ...
)
```

**Why This Matters:**
1. **Consistency:** Segment definition is in one place
2. **History:** SCD Type 2 tracks segment changes properly
3. **Query Simplicity:** No need to pick which segment to use from multiple rows
4. **Storage:** Segment stored once per customer, not once per transaction

---

### 4.2 Exception: Snapshot Status

**Decision:** Include `account_status` in `fact_daily_account_snapshot`.

**Rationale:**
This is intentional denormalization. While status exists in `dim_account`, including it in the snapshot:
- Captures status at that exact point in time without SCD2 lookup complexity
- Enables efficient status-based filtering on large fact tables
- Is a common query pattern (e.g., "show balances for Active accounts only")

This is a performance optimization for known query patterns.

---

## 5. Measure Additivity Decisions

### 5.1 Additive Measures

These can be summed across all dimensions:

| Measure | Example Aggregation |
|---------|-------------------|
| `transaction_amount` | Total transactions this month |
| `fee_amount` | Total fee revenue by branch |
| `debit_count` | Number of debits by channel |

### 5.2 Semi-Additive Measures

Can be summed across some dimensions, but NOT across time:

| Measure | Correct Usage | Incorrect Usage |
|---------|---------------|-----------------|
| `balance_amount` | SUM across accounts (total deposits) | SUM across dates (meaningless) |
| `average_daily_balance` | Average across accounts | SUM or AVG across months |

**Query Pattern:**
```sql
-- Correct: Sum balances for one date
SELECT SUM(balance_amount) 
FROM fact_daily_account_snapshot 
WHERE date_key = 20241231;

-- Correct: Average balance over time for one account
SELECT AVG(balance_amount)
FROM fact_daily_account_snapshot
WHERE account_key = 123;
```

### 5.3 Non-Additive Measures

Cannot be meaningfully summed:

| Measure | Correct Aggregation |
|---------|-------------------|
| `running_balance_amount` | LAST_VALUE, not SUM |
| `minimum_balance_amount` | MIN, not SUM |
| `maximum_balance_amount` | MAX, not SUM |

---

## 6. Trade-offs and Assumptions

### 6.1 Explicit Trade-offs

| Trade-off | Chosen Approach | Rationale |
|-----------|----------------|-----------|
| Storage vs. Query Speed | Favor query speed | Storage is cheap; analyst time is expensive |
| ETL Complexity vs. Query Simplicity | Favor query simplicity | ETL runs once; queries run many times |
| Flexibility vs. Performance | Balanced (atomic + aggregate facts) | Different tables for different needs |
| Normalization vs. Denormalization | Star (denormalized dimensions) | Optimized for analytical queries |

### 6.2 Key Assumptions

| Assumption | Impact if Wrong |
|------------|-----------------|
| Single currency | Need currency dimension if multi-currency required |
| Fiscal year = calendar year | Adjust dim_date population if fiscal year differs |
| No sub-day granularity needed | Transaction time stored but not dimensional |
| Source data is validated | Additional data quality checks needed in ETL |

---

## 7. Interview Discussion Points

When discussing this design in technical interviews, be prepared to address:

1. **"Why not use a data lake?"**
   - Structured analytical use cases benefit from schema enforcement
   - Star schema enables self-service BI
   - Data lake is complementary, not replacement

2. **"How would this scale to 100TB?"**
   - Migrate to Redshift/Snowflake for MPP
   - DDL is portable
   - Consider fact table partitioning first

3. **"Why not real-time?"**
   - Scope control: warehouses are for batch analytics
   - Real-time would add streaming complexity (Kafka, Kinesis)
   - T+1 latency is acceptable for stated use cases

4. **"How do you handle late-arriving data?"**
   - Daily snapshots regenerated if corrections needed
   - Transaction facts are immutable; corrections use adjustment records
   - SCD Type 2 handles dimension corrections

---

*Document Version: 1.0*  
*Last Updated: December 2024*

