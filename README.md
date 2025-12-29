# Cloud Data Warehouse for Banking Analytics

[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15+-316192?style=flat&logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![AWS RDS](https://img.shields.io/badge/AWS-RDS-FF9900?style=flat&logo=amazon-aws&logoColor=white)](https://aws.amazon.com/rds/)
[![Docker](https://img.shields.io/badge/Docker-Ready-2496ED?style=flat&logo=docker&logoColor=white)](https://www.docker.com/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

A production-grade **Star Schema Data Warehouse** designed for retail banking analytics. This project demonstrates enterprise-level data modeling, dimensional design, and cloud deployment practices suitable for professional portfolios and technical interviews.

---

## 📋 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Star Schema Design](#star-schema-design)
- [Quick Start](#quick-start)
- [Project Structure](#project-structure)
- [Documentation](#documentation)
- [Technical Highlights](#technical-highlights)
- [Sample Queries](#sample-queries)
- [Deployment](#deployment)
- [Interview Discussion Points](#interview-discussion-points)

---

## Overview

### Business Context

This data warehouse supports analytical reporting for a retail bank, enabling:

- **Customer Analytics:** Segmentation, lifetime value, churn analysis
- **Account Analytics:** Balance trends, dormancy detection, product mix
- **Transaction Analytics:** Volume analysis, channel performance, fee revenue
- **Product Performance:** Profitability, cross-sell effectiveness
- **Time-Based Metrics:** Month-end reporting, YoY comparisons

### Key Features

| Feature | Implementation |
|---------|---------------|
| **Data Model** | Star Schema with 3 fact tables, 7 dimensions |
| **Slowly Changing Dimensions** | SCD Type 2 for Customer and Account |
| **Target Platform** | AWS RDS PostgreSQL |
| **Containerization** | Docker for local development and ETL |
| **Documentation** | Complete business requirements, data models, design rationale |

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         SOURCE SYSTEMS (OLTP)                            │
│     Core Banking │ CRM │ Card Processing │ Transaction Systems          │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    ETL LAYER (Docker Containers)                         │
│              Extract → Transform → Load (Python/SQL)                     │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      AWS RDS (PostgreSQL 15+)                            │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                     BANKING_DW SCHEMA                            │    │
│  │                                                                   │    │
│  │  DIMENSIONS                        FACTS                         │    │
│  │  ├── dim_date                     ├── fact_transaction          │    │
│  │  ├── dim_customer (SCD2)          ├── fact_daily_account_snapshot│   │
│  │  ├── dim_account (SCD2)           └── fact_monthly_account_summary│  │
│  │  ├── dim_product                                                 │    │
│  │  ├── dim_branch                                                  │    │
│  │  ├── dim_channel                                                 │    │
│  │  └── dim_transaction_type                                        │    │
│  └─────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                       CONSUMPTION LAYER                                  │
│              BI Tools │ Ad-hoc SQL │ Reporting Systems                  │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## Star Schema Design

### Fact Tables

| Fact Table | Grain | Type | Primary Use Cases |
|------------|-------|------|-------------------|
| `fact_transaction` | One row per transaction | Transaction | Channel analysis, fee revenue, transaction patterns |
| `fact_daily_account_snapshot` | One row per account per day | Periodic Snapshot | Balance trending, dormancy detection, as-of queries |
| `fact_monthly_account_summary` | One row per account per month | Aggregate | Monthly reports, YoY comparison, profitability |

### Dimension Tables

| Dimension | SCD Type | Description |
|-----------|----------|-------------|
| `dim_date` | Static | Pre-populated calendar with fiscal attributes |
| `dim_customer` | Type 2 | Customer demographics, segment, status with history |
| `dim_account` | Type 2 | Account attributes, status, rates with history |
| `dim_product` | Type 1 | Product hierarchy and characteristics |
| `dim_branch` | Type 1 | Geographic hierarchy and branch attributes |
| `dim_channel` | Type 1 | Transaction channel classification |
| `dim_transaction_type` | Type 1 | Transaction categorization |

### Schema Diagram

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
           └───────────┬───────────────┼───────────────────────────┘
                       │               │
                       ▼               ▼
              ┌─────────────────┐ ┌─────────────┐
              │  dim_customer   │ │ dim_account │
              │    (SCD2)       │ │   (SCD2)    │
              └─────────────────┘ └─────────────┘
```

---

## Quick Start

### Prerequisites

- Docker and Docker Compose
- Git
- (Optional) psql client for direct database access

### Local Development Setup

```bash
# 1. Clone the repository
git clone https://github.com/yourusername/Data_Modeling_Banking.git
cd Data_Modeling_Banking

# 2. Configure environment
cd docker
cp env.example .env
# Edit .env and set POSTGRES_PASSWORD

# 3. Start the database
docker-compose up -d postgres

# 4. Wait for initialization (DDL scripts run automatically)
docker-compose logs -f postgres
# Wait until you see: "database system is ready to accept connections"

# 5. (Optional) Load sample data
docker-compose up data_loader

# 6. Connect to the database
docker exec -it banking_dw_postgres psql -U dw_admin -d banking_dw

# 7. Verify setup
\dt banking_dw.*
```

### Connect with SQL Client

```
Host: localhost
Port: 5432
Database: banking_dw
Schema: banking_dw
User: dw_admin
Password: (from your .env file)
```

---

## Project Structure

```
Data_Modeling_Banking/
│
├── README.md                           # This file
│
├── docs/                               # Documentation
│   ├── 01_BUSINESS_REQUIREMENTS.md     # Use cases, analytical questions
│   ├── 02_CONCEPTUAL_DATA_MODEL.md     # Entity relationships
│   ├── 03_LOGICAL_DATA_MODEL.md        # Star schema specification
│   ├── 04_ARCHITECTURE.md              # System architecture
│   └── 05_DESIGN_RATIONALE.md          # Design decisions explained
│
├── sql/
│   ├── ddl/                            # Data Definition Language
│   │   ├── 00_run_all_ddl.sql          # Master script
│   │   ├── 01_create_schema.sql        # Schema creation
│   │   ├── 02_dim_date.sql             # Date dimension
│   │   ├── 03_dim_customer.sql         # Customer dimension (SCD2)
│   │   ├── 04_dim_account.sql          # Account dimension (SCD2)
│   │   ├── 05_dim_product.sql          # Product dimension
│   │   ├── 06_dim_branch.sql           # Branch dimension
│   │   ├── 07_dim_channel.sql          # Channel dimension
│   │   ├── 08_dim_transaction_type.sql # Transaction type dimension
│   │   ├── 09_fact_transaction.sql     # Transaction fact
│   │   ├── 10_fact_daily_account_snapshot.sql  # Daily snapshot fact
│   │   └── 11_fact_monthly_account_summary.sql # Monthly summary fact
│   │
│   ├── dml/                            # Data Manipulation (ETL SQL)
│   └── queries/                        # Analytical query examples
│       └── 01_analytical_queries.sql
│
├── docker/
│   ├── Dockerfile                      # PostgreSQL image
│   ├── Dockerfile.loader               # Data loader image
│   ├── docker-compose.yml              # Service orchestration
│   ├── requirements.txt                # Python dependencies
│   └── env.example                     # Environment template
│
├── scripts/
│   └── generate_sample_data.py         # Sample data generator
│
├── data/
│   └── sample/                         # Sample data files
│
└── diagrams/                           # Visual documentation
```

---

## Documentation

| Document | Description |
|----------|-------------|
| [Business Requirements](docs/01_BUSINESS_REQUIREMENTS.md) | Use cases, analytical questions, fact grain definitions |
| [Conceptual Model](docs/02_CONCEPTUAL_DATA_MODEL.md) | High-level entity relationships |
| [Logical Model](docs/03_LOGICAL_DATA_MODEL.md) | Complete star schema specification |
| [Architecture](docs/04_ARCHITECTURE.md) | System architecture, Docker, AWS RDS |
| [Design Rationale](docs/05_DESIGN_RATIONALE.md) | Why decisions were made |

---

## Technical Highlights

### Dimensional Modeling

- **Pure Star Schema:** No snowflaking for optimal query performance
- **Conformed Dimensions:** Shared across all fact tables
- **SCD Type 2:** Full history tracking for customer and account dimensions
- **Multiple Fact Grains:** Atomic, daily snapshot, and monthly aggregate

### Data Quality

- **Referential Integrity:** Foreign key constraints on all dimension references
- **Check Constraints:** Valid values enforced at database level
- **Special Rows:** Unknown (-1) and N/A (0) dimension members for null handling

### Performance Optimization

- **Indexing Strategy:** B-tree indexes on foreign keys and common filter columns
- **Partial Indexes:** For current records (`WHERE is_current = TRUE`)
- **Partitioning Ready:** Comments indicate partition strategy for scale

### Enterprise Patterns

- **Surrogate Keys:** Integer keys for performance
- **Business Keys:** Preserved for source system traceability
- **Audit Columns:** created_at, updated_at on all tables
- **Documentation:** SQL comments on tables and columns

---

## Sample Queries

### Customer Segmentation Analysis

```sql
SELECT 
    c.customer_segment,
    COUNT(DISTINCT c.customer_id) AS customer_count,
    ROUND(AVG(s.balance_amount), 2) AS avg_balance
FROM banking_dw.dim_customer c
JOIN banking_dw.fact_daily_account_snapshot s 
    ON c.customer_key = s.customer_key
JOIN banking_dw.dim_date d ON s.date_key = d.date_key
WHERE c.is_current = TRUE
    AND d.is_month_end = TRUE
    AND d.year_number = 2024
GROUP BY c.customer_segment
ORDER BY avg_balance DESC;
```

### Channel Performance Trend

```sql
SELECT 
    ch.channel_category,
    d.quarter_name,
    COUNT(*) AS transaction_count,
    SUM(t.transaction_amount) AS total_volume,
    SUM(t.fee_amount) AS fee_revenue
FROM banking_dw.fact_transaction t
JOIN banking_dw.dim_channel ch ON t.channel_key = ch.channel_key
JOIN banking_dw.dim_date d ON t.transaction_date_key = d.date_key
WHERE d.year_number = 2024
GROUP BY ch.channel_category, d.quarter_number, d.quarter_name
ORDER BY d.quarter_number, transaction_count DESC;
```

### Point-in-Time Query (SCD2)

```sql
-- Customer segment as of June 15, 2023
SELECT customer_id, customer_segment, customer_status
FROM banking_dw.dim_customer
WHERE customer_id = 'CUS-2020-000001'
    AND effective_date <= '2023-06-15'
    AND expiration_date >= '2023-06-15';
```

See [analytical_queries.sql](sql/queries/01_analytical_queries.sql) for more examples.

---

## Deployment

### Local Development

```bash
cd docker
docker-compose up -d
```

### AWS RDS Production

```bash
# 1. Create RDS instance (PostgreSQL 15+)
# 2. Configure security groups and VPC
# 3. Execute DDL scripts in order:

for f in sql/ddl/0*.sql sql/ddl/1*.sql; do
    psql -h your-rds-endpoint.rds.amazonaws.com \
         -U dw_admin -d banking_dw -f "$f"
done
```

See [Architecture Documentation](docs/04_ARCHITECTURE.md) for detailed AWS configuration.

---

## Interview Discussion Points

When presenting this project in technical interviews:

### Data Modeling

- **"Why Star Schema over Snowflake?"** - Query performance, BI tool compatibility, simplicity
- **"Why SCD Type 2 for Customer?"** - Segment changes affect historical analysis
- **"Why three fact tables?"** - Different grains for different use cases

### Architecture

- **"Why PostgreSQL on RDS vs Redshift?"** - Cost efficiency for moderate volumes, skill portability
- **"How would this scale?"** - Partition facts, migrate to MPP if >1TB
- **"Why Docker?"** - Environment reproducibility, CI/CD integration

### Trade-offs

- **Storage vs Query Speed** - Chose speed (denormalized dimensions)
- **ETL Complexity vs Query Simplicity** - Chose query simplicity (pre-aggregated fact)
- **Flexibility vs Performance** - Balanced (atomic + aggregate facts)

---

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

## Author

**[Your Name]**  
Data Engineer / Data Architect

*This project demonstrates production-grade data warehouse design suitable for professional portfolios and technical interviews.*

