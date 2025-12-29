# Architecture Documentation
## Cloud Data Warehouse for Banking Analytics

---

## 1. System Architecture Overview

### 1.1 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           DATA WAREHOUSE ARCHITECTURE                        │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                         SOURCE SYSTEMS                                  │ │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                  │ │
│  │  │Core Banking  │  │ CRM System   │  │ Card System  │  ...             │ │
│  │  │   (OLTP)     │  │              │  │              │                  │ │
│  │  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘                  │ │
│  └─────────┼─────────────────┼─────────────────┼──────────────────────────┘ │
│            │                 │                 │                            │
│            ▼                 ▼                 ▼                            │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                      ETL / DATA PIPELINE LAYER                          │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │                    Docker Container Environment                    │  │ │
│  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐               │  │ │
│  │  │  │  Extract    │  │  Transform  │  │    Load     │               │  │ │
│  │  │  │  Scripts    │──│  Logic      │──│  Procedures │               │  │ │
│  │  │  └─────────────┘  └─────────────┘  └─────────────┘               │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                    │                                        │
│                                    ▼                                        │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                      AWS RDS (PostgreSQL)                               │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │                     BANKING_DW SCHEMA                             │  │ │
│  │  │                                                                    │  │ │
│  │  │  ┌─────────────────────────────────────────────────────────────┐  │  │ │
│  │  │  │                    DIMENSION TABLES                          │  │  │ │
│  │  │  │  dim_date | dim_customer | dim_account | dim_product        │  │  │ │
│  │  │  │  dim_branch | dim_channel | dim_transaction_type            │  │  │ │
│  │  │  └─────────────────────────────────────────────────────────────┘  │  │ │
│  │  │                              │                                     │  │ │
│  │  │                              ▼                                     │  │ │
│  │  │  ┌─────────────────────────────────────────────────────────────┐  │  │ │
│  │  │  │                      FACT TABLES                             │  │  │ │
│  │  │  │  fact_transaction | fact_daily_account_snapshot             │  │  │ │
│  │  │  │  fact_monthly_account_summary                               │  │  │ │
│  │  │  └─────────────────────────────────────────────────────────────┘  │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                    │                                        │
│                                    ▼                                        │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                       CONSUMPTION LAYER                                 │ │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                  │ │
│  │  │ BI Tools     │  │ Ad-hoc SQL   │  │ Reporting    │                  │ │
│  │  │ (Tableau,    │  │ (pgAdmin,    │  │ Systems      │                  │ │
│  │  │  Power BI)   │  │  DBeaver)    │  │              │                  │ │
│  │  └──────────────┘  └──────────────┘  └──────────────┘                  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 1.2 Component Description

| Component | Technology | Purpose |
|-----------|------------|---------|
| Data Warehouse | AWS RDS PostgreSQL | Primary analytical data store |
| Schema | Star Schema | Optimized for analytical queries |
| Container Runtime | Docker | Environment reproducibility |
| Data Loading | Python + psycopg2 | ETL processing |
| Sample Data | Faker + custom scripts | Test data generation |

---

## 2. AWS RDS Configuration

### 2.1 Recommended RDS Instance Configuration

| Parameter | Development | Production |
|-----------|-------------|------------|
| Instance Class | db.t3.medium | db.r6g.large or higher |
| Storage | 100 GB gp3 | 500+ GB gp3 |
| Multi-AZ | No | Yes |
| Backup Retention | 7 days | 35 days |
| Performance Insights | Enabled | Enabled |
| Enhanced Monitoring | 60 seconds | 15 seconds |

### 2.2 PostgreSQL Parameter Group Settings

```sql
-- Recommended settings for analytical workloads
-- Set via RDS Parameter Group, not directly in PostgreSQL

-- Memory Settings
shared_buffers = '25% of instance memory'
effective_cache_size = '75% of instance memory'
work_mem = '256MB'  -- For complex queries
maintenance_work_mem = '1GB'

-- Query Planning
random_page_cost = 1.1  -- For SSD storage
effective_io_concurrency = 200

-- Parallel Query
max_parallel_workers_per_gather = 4
max_parallel_workers = 8
parallel_tuple_cost = 0.01
parallel_setup_cost = 100

-- Autovacuum (important for fact tables)
autovacuum_vacuum_scale_factor = 0.05
autovacuum_analyze_scale_factor = 0.02
```

### 2.3 Security Configuration

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           AWS SECURITY LAYERS                                │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  VPC: banking-analytics-vpc                                          │   │
│  │  CIDR: 10.0.0.0/16                                                   │   │
│  │                                                                       │   │
│  │  ┌────────────────────────────────────────────────────────────────┐  │   │
│  │  │  Private Subnet: 10.0.1.0/24                                    │  │   │
│  │  │                                                                  │  │   │
│  │  │  ┌──────────────────────────────────────────────────────────┐   │  │   │
│  │  │  │  RDS Security Group                                       │   │  │   │
│  │  │  │  - Inbound: Port 5432 from application security group    │   │  │   │
│  │  │  │  - Inbound: Port 5432 from VPN CIDR                      │   │  │   │
│  │  │  │  - Outbound: None required                               │   │  │   │
│  │  │  │                                                           │   │  │   │
│  │  │  │  ┌───────────────────────────────────────────────────┐   │   │  │   │
│  │  │  │  │  AWS RDS PostgreSQL                                │   │   │  │   │
│  │  │  │  │  - Encryption at rest (AWS KMS)                   │   │   │  │   │
│  │  │  │  │  - SSL/TLS for connections                        │   │   │  │   │
│  │  │  │  │  - IAM authentication enabled                     │   │   │  │   │
│  │  │  │  └───────────────────────────────────────────────────┘   │   │  │   │
│  │  │  └──────────────────────────────────────────────────────────┘   │  │   │
│  │  └────────────────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Docker Architecture

### 3.1 Container Strategy

Docker is used for:
1. **Local Development Environment:** Replicate RDS PostgreSQL locally
2. **ETL Pipeline Execution:** Containerized data loading processes
3. **Environment Reproducibility:** Consistent setup across environments
4. **CI/CD Integration:** Automated testing and deployment

### 3.2 Container Topology

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          DOCKER COMPOSE SERVICES                             │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │  postgres (Primary Database Service)                                    │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │  Image: postgres:15-alpine                                        │  │ │
│  │  │  Port: 5432 → 5432                                               │  │ │
│  │  │  Volume: postgres_data (persistent)                               │  │ │
│  │  │  Init Scripts: /docker-entrypoint-initdb.d/                       │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                    │                                        │
│                                    │ depends_on                             │
│                                    ▼                                        │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │  data_loader (ETL Service)                                             │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │  Image: python:3.11-slim (custom build)                          │  │ │
│  │  │  Command: python generate_sample_data.py                         │  │ │
│  │  │  Restart: no (run once)                                          │  │ │
│  │  │  Volume: scripts (read-only)                                     │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │  NETWORKS                                                               │ │
│  │  banking_dw_network (bridge) - Isolated network for services           │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │  VOLUMES                                                                │ │
│  │  postgres_data - Persistent storage for database files                 │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 3.3 Environment Configuration

**Critical Rule:** No credentials are hardcoded in Docker configurations.

```bash
# Environment variables are injected via:
# 1. docker-compose.yml environment section (references .env)
# 2. Docker secrets (for production)
# 3. AWS Secrets Manager (for AWS deployments)

# Required environment variables:
POSTGRES_PASSWORD=<secret>  # Required, no default
POSTGRES_USER=dw_admin      # Has default
POSTGRES_DB=banking_dw      # Has default
```

---

## 4. Data Flow Architecture

### 4.1 ETL Process Flow

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              ETL PIPELINE                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌─────────────┐      ┌─────────────┐      ┌─────────────┐                  │
│  │   EXTRACT   │ ───► │  TRANSFORM  │ ───► │    LOAD     │                  │
│  └─────────────┘      └─────────────┘      └─────────────┘                  │
│        │                    │                    │                          │
│        │                    │                    │                          │
│        ▼                    ▼                    ▼                          │
│  ┌─────────────┐      ┌─────────────┐      ┌─────────────┐                  │
│  │ • Read from │      │ • Data type │      │ • Dimension │                  │
│  │   source    │      │   conversion│      │   SCD logic │                  │
│  │   systems   │      │ • Business  │      │ • Fact table│                  │
│  │ • Validate  │      │   rules     │      │   loading   │                  │
│  │   schema    │      │ • Key lookup│      │ • Index     │                  │
│  │ • Handle    │      │ • Cleansing │      │   refresh   │                  │
│  │   deltas    │      │ • Surrogate │      │ • Statistics│                  │
│  │             │      │   key assign│      │   update    │                  │
│  └─────────────┘      └─────────────┘      └─────────────┘                  │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 SCD Type 2 Processing Logic

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                       SCD TYPE 2 PROCESSING                                  │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  Source Record ───────────────────────────────────────────┐                 │
│         │                                                  │                 │
│         ▼                                                  │                 │
│  ┌──────────────────┐                                     │                 │
│  │ Lookup by        │                                     │                 │
│  │ Business Key     │                                     │                 │
│  └────────┬─────────┘                                     │                 │
│           │                                               │                 │
│     ┌─────┴─────┐                                         │                 │
│     │           │                                         │                 │
│     ▼           ▼                                         │                 │
│  ┌───────┐  ┌───────────┐                                │                 │
│  │ NOT   │  │  FOUND    │                                │                 │
│  │ FOUND │  │           │                                │                 │
│  └───┬───┘  └─────┬─────┘                                │                 │
│      │            │                                       │                 │
│      │            ▼                                       │                 │
│      │     ┌──────────────────┐                          │                 │
│      │     │ Compare SCD2     │                          │                 │
│      │     │ tracked columns  │                          │                 │
│      │     └────────┬─────────┘                          │                 │
│      │              │                                     │                 │
│      │        ┌─────┴─────┐                              │                 │
│      │        │           │                              │                 │
│      │        ▼           ▼                              │                 │
│      │   ┌─────────┐ ┌─────────┐                         │                 │
│      │   │ NO      │ │ YES     │                         │                 │
│      │   │ CHANGE  │ │ CHANGE  │                         │                 │
│      │   └────┬────┘ └────┬────┘                         │                 │
│      │        │           │                              │                 │
│      │        ▼           ▼                              │                 │
│      │   ┌─────────┐ ┌───────────────────────────────┐  │                 │
│      │   │ Skip    │ │ 1. Close current record       │  │                 │
│      │   │         │ │    (expiration_date=today-1)  │  │                 │
│      │   │         │ │    (is_current=FALSE)         │  │                 │
│      │   │         │ │ 2. Insert new version         │  │                 │
│      │   │         │ │    (effective_date=today)     │  │                 │
│      │   │         │ │    (expiration_date=9999-12-31│  │                 │
│      │   │         │ │    (is_current=TRUE)          │  │                 │
│      │   └─────────┘ └───────────────────────────────┘  │                 │
│      │                                                    │                 │
│      ▼                                                    │                 │
│  ┌─────────────────────────────────┐                     │                 │
│  │ Insert new record               │                     │                 │
│  │ (effective_date=source_date)    │◄────────────────────┘                 │
│  │ (expiration_date=9999-12-31)    │                                       │
│  │ (is_current=TRUE)               │                                       │
│  └─────────────────────────────────┘                                       │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 5. Separation of Concerns

### 5.1 Layer Responsibilities

| Layer | Responsibility | Components |
|-------|---------------|------------|
| **Source Layer** | Operational systems | Core banking, CRM, card processing |
| **Integration Layer** | Data extraction and staging | Docker containers, Python scripts |
| **Transformation Layer** | Business logic, cleansing | Python transformations, SQL |
| **Warehouse Layer** | Analytical data storage | AWS RDS PostgreSQL, Star Schema |
| **Presentation Layer** | Data access | SQL queries, BI tool connections |

### 5.2 Code Organization

```
Data_Modeling_Banking/
│
├── docs/                    # Documentation layer
│   ├── 01_BUSINESS_REQUIREMENTS.md
│   ├── 02_CONCEPTUAL_DATA_MODEL.md
│   ├── 03_LOGICAL_DATA_MODEL.md
│   └── 04_ARCHITECTURE.md
│
├── sql/                     # Data definition layer
│   ├── ddl/                 # Schema definitions
│   │   ├── 01_create_schema.sql
│   │   ├── 02_dim_date.sql
│   │   └── ...
│   ├── dml/                 # Data manipulation (ETL SQL)
│   └── queries/             # Analytical queries
│
├── docker/                  # Infrastructure layer
│   ├── Dockerfile
│   ├── docker-compose.yml
│   └── requirements.txt
│
├── scripts/                 # Processing layer
│   └── generate_sample_data.py
│
├── data/                    # Data files (sample data)
│   └── sample/
│
└── diagrams/                # Visual documentation
```

---

## 6. Deployment Architecture

### 6.1 Local Development

```bash
# 1. Clone repository
git clone <repository-url>
cd Data_Modeling_Banking

# 2. Configure environment
cd docker
cp env.example .env
# Edit .env with your password

# 3. Start services
docker-compose up -d

# 4. Verify deployment
docker-compose logs -f postgres

# 5. Connect to database
psql -h localhost -U dw_admin -d banking_dw
```

### 6.2 AWS RDS Deployment

```bash
# 1. Create RDS instance via AWS Console or CLI
aws rds create-db-instance \
  --db-instance-identifier banking-dw-prod \
  --db-instance-class db.r6g.large \
  --engine postgres \
  --engine-version 15.4 \
  --master-username dw_admin \
  --master-user-password <password> \
  --allocated-storage 500 \
  --storage-type gp3 \
  --vpc-security-group-ids sg-xxxxxxxx \
  --db-subnet-group-name banking-db-subnet-group \
  --backup-retention-period 35 \
  --multi-az \
  --storage-encrypted \
  --kms-key-id alias/rds-key

# 2. Connect and execute DDL
psql -h banking-dw-prod.xxxxxxxx.region.rds.amazonaws.com \
     -U dw_admin -d banking_dw \
     -f sql/ddl/01_create_schema.sql

# 3. Execute remaining DDL files in order
for f in sql/ddl/0[2-9]*.sql sql/ddl/1*.sql; do
  psql -h <rds-endpoint> -U dw_admin -d banking_dw -f "$f"
done
```

---

## 7. Performance Considerations

### 7.1 Query Optimization

| Strategy | Implementation |
|----------|---------------|
| **Indexing** | B-tree indexes on dimension keys and common filter columns |
| **Partitioning** | Consider range partitioning on fact tables by date_key |
| **Statistics** | Regular ANALYZE to maintain query planner accuracy |
| **Materialized Views** | For frequently-used complex aggregations |

### 7.2 Recommended Indexes (Already in DDL)

- **Fact Tables:** Indexes on all foreign keys, composite indexes for common query patterns
- **Dimension Tables:** Indexes on business keys, partial indexes for current records (is_current = TRUE)

### 7.3 Monitoring

- AWS RDS Performance Insights for query analysis
- CloudWatch metrics for resource utilization
- pg_stat_statements for query performance tracking

---

## 8. Disaster Recovery

| Aspect | Strategy |
|--------|----------|
| **Backup** | RDS automated backups with 35-day retention |
| **Point-in-time Recovery** | Enabled via RDS (5-minute RPO) |
| **Cross-Region DR** | Consider read replica in secondary region |
| **DDL Version Control** | All schema changes in Git |

---

*Document Version: 1.0*  
*Last Updated: December 2024*

