# Conceptual Data Model
## Cloud Data Warehouse for Banking Analytics

---

## 1. Overview

The conceptual data model defines the high-level entities and relationships required to support banking analytical use cases. This model is technology-agnostic and focuses on business concepts rather than implementation details.

---

## 2. Core Business Entities

### 2.1 Entity Relationship Summary

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         BANKING DATA WAREHOUSE                               │
│                         Conceptual Entity Model                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│    ┌──────────────┐         owns          ┌──────────────┐                  │
│    │   CUSTOMER   │◄────────────────────► │   ACCOUNT    │                  │
│    └──────────────┘                        └──────────────┘                  │
│           │                                       │                          │
│           │ belongs to                            │ is of type               │
│           ▼                                       ▼                          │
│    ┌──────────────┐                        ┌──────────────┐                  │
│    │   SEGMENT    │                        │   PRODUCT    │                  │
│    └──────────────┘                        └──────────────┘                  │
│                                                   │                          │
│                                                   │ categorizes              │
│    ┌──────────────┐                              ▼                          │
│    │    TIME      │◄───────────────────────┌──────────────┐                  │
│    └──────────────┘     occurs on          │ TRANSACTION  │                  │
│           ▲                                 └──────────────┘                  │
│           │                                       │                          │
│           │ snapshot at                           │ through                  │
│           │                                       ▼                          │
│    ┌──────────────┐                        ┌──────────────┐                  │
│    │   BALANCE    │                        │   CHANNEL    │                  │
│    └──────────────┘                        └──────────────┘                  │
│           │                                       │                          │
│           │ at                                    │ at                       │
│           ▼                                       ▼                          │
│    ┌──────────────┐                        ┌──────────────┐                  │
│    │    BRANCH    │◄───────────────────────│   LOCATION   │                  │
│    └──────────────┘     located in         └──────────────┘                  │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Entity Definitions

### 3.1 CUSTOMER

**Definition:** An individual or business entity that has a relationship with the bank.

**Business Rules:**
- A customer is uniquely identified by a customer ID assigned at account opening
- A customer may hold zero or more accounts (prospect vs. active customer)
- Customer attributes may change over time (address, segment, status)
- Customers are classified into segments based on relationship value

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Customer ID | Unique business identifier | CUS-2024-001234 |
| Full Name | Legal name of customer | John Michael Smith |
| Customer Type | Individual or Business | Individual |
| Segment | Value-based classification | Affluent |
| Status | Relationship status | Active |
| Acquisition Date | When relationship started | 2020-03-15 |

### 3.2 ACCOUNT

**Definition:** A financial account held by one or more customers at the bank.

**Business Rules:**
- An account is uniquely identified by an account number
- An account belongs to one primary customer (may have joint holders)
- An account is associated with exactly one product type
- Account status transitions: Active → Dormant → Closed (not reversible after closed)
- Account attributes (rate tier, status) may change over time

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Account Number | Unique account identifier | 1234567890 |
| Account Status | Current state | Active |
| Opening Date | When account was opened | 2021-06-20 |
| Closing Date | When account was closed | NULL (if active) |
| Interest Rate | Current applicable rate | 0.05 (5%) |

### 3.3 PRODUCT

**Definition:** A banking product or service offered by the bank.

**Business Rules:**
- Products are organized in a hierarchy (Category → Subcategory → Product)
- Each account is associated with exactly one product
- Products define interest calculation rules and fee structures
- Product attributes are relatively static (SCD Type 1 sufficient)

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Product Code | Unique product identifier | SAVINGS-PREM-001 |
| Product Name | Marketing name | Premium Savings Account |
| Product Category | High-level category | Deposit |
| Product Subcategory | More specific category | Savings |
| Interest Bearing | Whether interest is paid | Yes |

**Product Hierarchy Example:**
```
Deposit Products
├── Checking
│   ├── Basic Checking
│   ├── Premium Checking
│   └── Business Checking
├── Savings
│   ├── Regular Savings
│   ├── Premium Savings
│   └── Money Market
└── Certificates
    ├── 6-Month CD
    ├── 12-Month CD
    └── 24-Month CD

Loan Products
├── Consumer Loans
│   ├── Personal Loan
│   └── Auto Loan
├── Mortgages
│   ├── Fixed Rate Mortgage
│   └── Adjustable Rate Mortgage
└── Credit Cards
    ├── Standard Card
    ├── Rewards Card
    └── Premium Card
```

### 3.4 TRANSACTION

**Definition:** A financial movement or operation affecting an account balance.

**Business Rules:**
- Each transaction affects exactly one account
- Transactions have a direction: debit (decreases balance) or credit (increases balance)
- Transactions occur through a specific channel
- Transactions are classified by type (deposit, withdrawal, transfer, fee, interest)
- Transaction datetime is captured with full precision

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Transaction ID | Unique transaction identifier | TXN-20241201-001234567 |
| Transaction Amount | Value of transaction | 1500.00 |
| Transaction Type | Classification | Deposit |
| Direction | Debit or Credit | Credit |
| Channel | How transaction occurred | Mobile App |
| Transaction DateTime | When it occurred | 2024-12-01 14:30:45 |

### 3.5 BRANCH

**Definition:** A physical bank location where customers can conduct business.

**Business Rules:**
- Branches are organized geographically (Region → District → Branch)
- Each account is assigned a home branch
- Branches may open or close over time
- Branch attributes include size, services offered, staffing levels

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Branch Code | Unique branch identifier | BR-NYC-001 |
| Branch Name | Official name | Manhattan Main Branch |
| Region | Geographic region | Northeast |
| District | District within region | New York Metro |
| City | City location | New York |
| State | State/Province | NY |

### 3.6 CHANNEL

**Definition:** The medium through which a transaction is initiated.

**Business Rules:**
- Channels are categorized as physical or digital
- Self-service channels (ATM, Online, Mobile) vs. assisted (Branch, Phone)
- Channel mix analysis is critical for digital transformation tracking

**Key Attributes:**
| Attribute | Description | Example |
|-----------|-------------|---------|
| Channel Code | Unique channel identifier | CH-MOBILE |
| Channel Name | Descriptive name | Mobile Banking App |
| Channel Category | Physical or Digital | Digital |
| Is Self Service | Customer-initiated | Yes |

**Channel Taxonomy:**
```
Banking Channels
├── Physical
│   ├── Branch (Teller)
│   ├── Branch (Self-Service Kiosk)
│   └── ATM
└── Digital
    ├── Online Banking (Web)
    ├── Mobile App
    ├── Phone Banking (IVR)
    └── Phone Banking (Agent)
```

### 3.7 TIME

**Definition:** Temporal reference for analysis at various granularities.

**Business Rules:**
- The calendar provides consistent date attributes for all time-based analysis
- Fiscal periods may differ from calendar periods
- Business days exclude weekends and bank holidays
- Relative time flags support "as of" reporting

**Key Temporal Hierarchies:**

**Calendar Hierarchy:**
```
Year (2024)
└── Quarter (Q4 2024)
    └── Month (December 2024)
        └── Week (Week 49)
            └── Day (2024-12-01)
```

**Fiscal Hierarchy:**
```
Fiscal Year (FY2024)
└── Fiscal Quarter (FQ4)
    └── Fiscal Period (Period 12)
```

### 3.8 BALANCE (Business Event)

**Definition:** The state of an account's financial position at a point in time.

**Business Rules:**
- Balance is captured at end-of-day for all active accounts
- Historical balances must be preserved for trend analysis
- Balance includes: current balance, available balance, held funds
- Balance change must reconcile with transaction activity

**Key Measures:**
| Measure | Description | Business Use |
|---------|-------------|--------------|
| Current Balance | Book balance | Financial reporting |
| Available Balance | After holds | Customer service |
| Held Funds | Pending clearance | Risk management |
| Accrued Interest | Not yet posted | Interest calculations |

---

## 4. Key Relationships

### 4.1 Relationship Matrix

| Entity A | Relationship | Entity B | Cardinality | Description |
|----------|--------------|----------|-------------|-------------|
| Customer | owns | Account | 1:M | One customer may own many accounts |
| Account | is type of | Product | M:1 | Many accounts share one product type |
| Account | home branch is | Branch | M:1 | Many accounts assigned to one branch |
| Account | has | Transaction | 1:M | One account has many transactions |
| Transaction | occurs at | Time | M:1 | Many transactions on same date |
| Transaction | via | Channel | M:1 | Many transactions through same channel |
| Account | has | Balance (Daily) | 1:M | One account has one balance per day |
| Customer | belongs to | Segment | M:1 | Many customers in one segment |
| Branch | located in | Region | M:1 | Many branches in one region |

### 4.2 Relationship Diagram

```
                                    ┌─────────────┐
                                    │   dim_date  │
                                    │  (Calendar) │
                                    └──────┬──────┘
                                           │
                                           │ 1
                                           │
                                           ▼ M
┌─────────────┐     M     ┌─────────────┐     M     ┌─────────────┐
│dim_customer │◄──────────│fact_daily_  │──────────►│ dim_account │
│             │     1     │account_     │     1     │             │
└─────────────┘           │snapshot     │           └──────┬──────┘
      │                   └─────────────┘                  │
      │                          │                         │
      │                          │                         │ M
      │                          ▼                         │
      │                   ┌─────────────┐                  │ 1
      │                   │dim_product  │◄─────────────────┘
      │                   └─────────────┘
      │                          ▲
      │                          │ 1
      │                          │
      │                          │ M
      │                   ┌─────────────┐
      └──────────────────►│fact_        │
              1     M     │transaction  │
                          └──────┬──────┘
                                 │
                    ┌────────────┼────────────┐
                    │            │            │
                    ▼ 1          ▼ 1          ▼ 1
             ┌───────────┐ ┌───────────┐ ┌───────────┐
             │dim_channel│ │dim_branch │ │dim_txn_   │
             │           │ │           │ │type       │
             └───────────┘ └───────────┘ └───────────┘
```

---

## 5. Subject Area Groupings

### 5.1 Party Subject Area
- Customer (with demographic and segmentation)
- Customer-Account relationships

### 5.2 Product Subject Area
- Product hierarchy and attributes
- Product-Account relationships

### 5.3 Account Subject Area
- Account master attributes
- Account status lifecycle
- Account-Branch assignments

### 5.4 Transaction Subject Area
- Transaction details
- Channel classification
- Transaction type categorization

### 5.5 Location Subject Area
- Branch hierarchy
- Geographic attributes

### 5.6 Time Subject Area
- Calendar dimension
- Fiscal calendar
- Business day calculations

---

## 6. Temporal Considerations

### 6.1 Point-in-Time Requirements

| Entity | Historical Requirement | Approach |
|--------|----------------------|----------|
| Customer | Full history of attribute changes | SCD Type 2 |
| Account | Full history of status/rate changes | SCD Type 2 |
| Product | Current state sufficient | SCD Type 1 |
| Branch | Current state with closure date | SCD Type 1 |
| Channel | Static reference data | SCD Type 1 |
| Transaction Type | Static reference data | SCD Type 1 |

### 6.2 Snapshot vs. Transaction Grain

```
TRANSACTION GRAIN (fact_transaction)
────────────────────────────────────
Each row = one atomic transaction
- Supports detail-level analysis
- Complete transaction history
- Higher row counts, larger storage

PERIODIC SNAPSHOT (fact_daily_account_snapshot)
───────────────────────────────────────────────
Each row = account state at end of day
- Supports trend analysis
- Balance at any historical date
- Predictable row count (accounts × days)

AGGREGATE SNAPSHOT (fact_monthly_account_summary)
─────────────────────────────────────────────────
Each row = monthly aggregates per account
- Pre-calculated common metrics
- Fast monthly reporting
- Reduced row count (accounts × months)
```

---

## 7. Conceptual to Logical Mapping Preview

| Conceptual Entity | Star Schema Element | Type |
|------------------|---------------------|------|
| Customer | dim_customer | Dimension (SCD2) |
| Account | dim_account | Dimension (SCD2) |
| Product | dim_product | Dimension (SCD1) |
| Branch | dim_branch | Dimension (SCD1) |
| Channel | dim_channel | Dimension (SCD1) |
| Transaction Type | dim_transaction_type | Dimension (SCD1) |
| Time | dim_date | Dimension (Static) |
| Balance (Daily) | fact_daily_account_snapshot | Periodic Snapshot Fact |
| Transaction | fact_transaction | Transaction Fact |
| Monthly Summary | fact_monthly_account_summary | Aggregate Fact |

---

## 8. Design Principles Applied

1. **Separation of Concerns:** Dimensions describe context; facts measure events
2. **Conformed Dimensions:** Same customer/date dimension used across all facts
3. **Grain Clarity:** Each fact table has a clearly defined grain
4. **Historical Preservation:** SCD Type 2 where business requires history
5. **Aggregation Strategy:** Pre-aggregate common query patterns
6. **Referential Integrity:** All facts reference valid dimension members

---

*Document Version: 1.0*  
*Last Updated: December 2024*

