# ============================================================================
# Banking Data Warehouse - Docker Configuration
# Purpose: Containerized environment for data warehouse deployment and loading
# ============================================================================

FROM postgres:15-alpine

# Labels for documentation
LABEL maintainer="Data Engineering Team"
LABEL project="Banking Data Warehouse"
LABEL version="1.0"

# Environment variables (defaults - override in docker-compose or .env)
ENV POSTGRES_DB=banking_dw
ENV POSTGRES_USER=dw_admin
# POSTGRES_PASSWORD should be set via environment variable, not hardcoded

# Install additional tools
RUN apk add --no-cache \
    python3 \
    py3-pip \
    bash \
    curl

# Create directories for scripts and data
RUN mkdir -p /docker-entrypoint-initdb.d \
    && mkdir -p /app/sql/ddl \
    && mkdir -p /app/sql/dml \
    && mkdir -p /app/scripts \
    && mkdir -p /app/data

# Copy SQL DDL scripts (executed automatically on container init)
COPY sql/ddl/*.sql /docker-entrypoint-initdb.d/

# Copy application scripts
COPY scripts/*.py /app/scripts/
COPY scripts/*.sh /app/scripts/

# Set permissions
RUN chmod +x /app/scripts/*.sh 2>/dev/null || true

# Working directory
WORKDIR /app

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB} || exit 1

# Expose PostgreSQL port
EXPOSE 5432

# Default command (inherited from postgres image)
CMD ["postgres"]

