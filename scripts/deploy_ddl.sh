#!/bin/bash
# ============================================================================
# Banking Data Warehouse - DDL Deployment Script
# ============================================================================
# This script deploys all DDL files to a PostgreSQL database in the correct order.
#
# Usage:
#   ./deploy_ddl.sh [host] [port] [database] [user]
#
# Example:
#   ./deploy_ddl.sh localhost 5432 banking_dw dw_admin
#
# Environment Variables:
#   PGPASSWORD: PostgreSQL password (required)
#
# ============================================================================

set -e  # Exit on error

# Configuration
DB_HOST="${1:-localhost}"
DB_PORT="${2:-5432}"
DB_NAME="${3:-banking_dw}"
DB_USER="${4:-dw_admin}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DDL_DIR="${SCRIPT_DIR}/../sql/ddl"

echo "=============================================="
echo "Banking Data Warehouse - DDL Deployment"
echo "=============================================="
echo ""
echo "Target Database:"
echo "  Host:     ${DB_HOST}"
echo "  Port:     ${DB_PORT}"
echo "  Database: ${DB_NAME}"
echo "  User:     ${DB_USER}"
echo ""

# Check for password
if [ -z "${PGPASSWORD}" ]; then
    echo -e "${YELLOW}Warning: PGPASSWORD not set. You will be prompted for password.${NC}"
fi

# Check if DDL directory exists
if [ ! -d "${DDL_DIR}" ]; then
    echo -e "${RED}Error: DDL directory not found: ${DDL_DIR}${NC}"
    exit 1
fi

# DDL files in execution order
DDL_FILES=(
    "01_create_schema.sql"
    "02_dim_date.sql"
    "03_dim_customer.sql"
    "05_dim_product.sql"
    "06_dim_branch.sql"
    "07_dim_channel.sql"
    "08_dim_transaction_type.sql"
    "04_dim_account.sql"
    "09_fact_transaction.sql"
    "10_fact_daily_account_snapshot.sql"
    "11_fact_monthly_account_summary.sql"
)

echo "Deploying DDL files..."
echo ""

# Execute each DDL file
for ddl_file in "${DDL_FILES[@]}"; do
    file_path="${DDL_DIR}/${ddl_file}"
    
    if [ -f "${file_path}" ]; then
        echo -n "  Executing ${ddl_file}... "
        
        if psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" -f "${file_path}" > /dev/null 2>&1; then
            echo -e "${GREEN}OK${NC}"
        else
            echo -e "${RED}FAILED${NC}"
            echo ""
            echo "Error executing ${ddl_file}. Running with verbose output:"
            psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" -f "${file_path}"
            exit 1
        fi
    else
        echo -e "  ${YELLOW}Skipping ${ddl_file} (not found)${NC}"
    fi
done

echo ""
echo "=============================================="
echo -e "${GREEN}DDL Deployment Complete!${NC}"
echo "=============================================="
echo ""

# Verification
echo "Verifying deployment..."
echo ""

psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" <<EOF
-- List all tables in banking_dw schema
SELECT 
    table_name,
    CASE 
        WHEN table_name LIKE 'dim_%' THEN 'Dimension'
        WHEN table_name LIKE 'fact_%' THEN 'Fact'
        ELSE 'Other'
    END AS table_type
FROM information_schema.tables
WHERE table_schema = 'banking_dw'
ORDER BY table_type, table_name;
EOF

echo ""
echo "Deployment verification complete."

