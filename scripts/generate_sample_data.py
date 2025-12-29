#!/usr/bin/env python3
"""
Banking Data Warehouse - Sample Data Generator
===============================================

This script generates realistic sample data for the banking data warehouse.
It populates dimension and fact tables with synthetic data suitable for
testing and demonstration purposes.

Usage:
    python generate_sample_data.py

Environment Variables:
    DB_HOST: Database host (default: localhost)
    DB_PORT: Database port (default: 5432)
    DB_NAME: Database name (default: banking_dw)
    DB_USER: Database user (default: dw_admin)
    DB_PASSWORD: Database password (required)
    SAMPLE_CUSTOMERS: Number of customers to generate (default: 1000)
    SAMPLE_ACCOUNTS: Number of accounts to generate (default: 2500)
    SAMPLE_TRANSACTIONS: Number of transactions to generate (default: 50000)
"""

import os
import sys
import random
from datetime import datetime, timedelta, date
from decimal import Decimal
import logging

# Third-party imports
try:
    import psycopg2
    from psycopg2.extras import execute_batch
    from faker import Faker
    from tqdm import tqdm
except ImportError as e:
    print(f"Missing required package: {e}")
    print("Install with: pip install psycopg2-binary faker tqdm")
    sys.exit(1)

# Configure logging
logging.basicConfig(
    level=os.getenv('LOG_LEVEL', 'INFO'),
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Initialize Faker
fake = Faker()
Faker.seed(42)  # Reproducible data
random.seed(42)

# Configuration
CONFIG = {
    'db_host': os.getenv('DB_HOST', 'localhost'),
    'db_port': os.getenv('DB_PORT', '5432'),
    'db_name': os.getenv('DB_NAME', 'banking_dw'),
    'db_user': os.getenv('DB_USER', 'dw_admin'),
    'db_password': os.getenv('DB_PASSWORD'),
    'sample_customers': int(os.getenv('SAMPLE_CUSTOMERS', 1000)),
    'sample_accounts': int(os.getenv('SAMPLE_ACCOUNTS', 2500)),
    'sample_transactions': int(os.getenv('SAMPLE_TRANSACTIONS', 50000)),
    'date_start': os.getenv('SAMPLE_DATE_START', '2023-01-01'),
    'date_end': os.getenv('SAMPLE_DATE_END', '2024-12-31'),
}

# Reference data
CUSTOMER_SEGMENTS = ['Mass Market', 'Affluent', 'High Net Worth', 'Premier']
CUSTOMER_SEGMENT_WEIGHTS = [0.60, 0.25, 0.10, 0.05]
INCOME_BANDS = ['<25K', '25K-50K', '50K-75K', '75K-100K', '100K-150K', '150K+']
AGE_BANDS = ['18-25', '26-35', '36-45', '46-55', '56-65', '65+']
ACQUISITION_CHANNELS = ['Branch', 'Online', 'Referral', 'Marketing Campaign', 'Partner']


def get_connection():
    """Establish database connection."""
    if not CONFIG['db_password']:
        raise ValueError("DB_PASSWORD environment variable is required")
    
    return psycopg2.connect(
        host=CONFIG['db_host'],
        port=CONFIG['db_port'],
        dbname=CONFIG['db_name'],
        user=CONFIG['db_user'],
        password=CONFIG['db_password']
    )


def generate_customers(conn, count: int) -> list:
    """Generate sample customer dimension data."""
    logger.info(f"Generating {count} customers...")
    
    customers = []
    for i in tqdm(range(count), desc="Customers"):
        customer_id = f"CUS-{2020 + (i // 1000):04d}-{i:06d}"
        
        # Generate realistic attributes
        gender = random.choice(['M', 'F', 'O']) if random.random() > 0.02 else None
        birth_year = random.randint(1945, 2005)
        age = datetime.now().year - birth_year
        
        # Determine age band
        if age < 26:
            age_band = '18-25'
        elif age < 36:
            age_band = '26-35'
        elif age < 46:
            age_band = '36-45'
        elif age < 56:
            age_band = '46-55'
        elif age < 66:
            age_band = '56-65'
        else:
            age_band = '65+'
        
        # Segment correlates with income
        segment = random.choices(CUSTOMER_SEGMENTS, weights=CUSTOMER_SEGMENT_WEIGHTS)[0]
        if segment == 'High Net Worth':
            income_band = random.choice(['100K-150K', '150K+'])
        elif segment == 'Affluent':
            income_band = random.choice(['75K-100K', '100K-150K', '150K+'])
        elif segment == 'Premier':
            income_band = random.choice(['100K-150K', '150K+'])
        else:
            income_band = random.choices(INCOME_BANDS, weights=[0.15, 0.30, 0.25, 0.15, 0.10, 0.05])[0]
        
        acquisition_date = fake.date_between(start_date='-10y', end_date='-30d')
        
        customers.append({
            'customer_id': customer_id,
            'customer_full_name': fake.name(),
            'customer_first_name': fake.first_name(),
            'customer_last_name': fake.last_name(),
            'customer_type': 'Individual' if random.random() > 0.1 else 'Business',
            'customer_segment': segment,
            'customer_status': random.choices(['Active', 'Inactive'], weights=[0.92, 0.08])[0],
            'gender': gender,
            'birth_date': date(birth_year, random.randint(1, 12), random.randint(1, 28)),
            'age_band': age_band,
            'income_band': income_band,
            'address_line_1': fake.street_address(),
            'city': fake.city(),
            'state_province': fake.state_abbr(),
            'postal_code': fake.zipcode(),
            'country': 'United States',
            'email_address': fake.email(),
            'phone_number': fake.phone_number()[:20],
            'acquisition_date': acquisition_date,
            'acquisition_channel': random.choice(ACQUISITION_CHANNELS),
            'risk_rating': random.choice(['Low', 'Medium', 'High']),
            'effective_date': acquisition_date,
            'expiration_date': date(9999, 12, 31),
            'is_current': True,
            'record_source': 'SAMPLE_GEN'
        })
    
    # Insert customers
    with conn.cursor() as cur:
        insert_sql = """
            INSERT INTO banking_dw.dim_customer (
                customer_id, customer_full_name, customer_first_name, customer_last_name,
                customer_type, customer_segment, customer_status, gender, birth_date,
                age_band, income_band, address_line_1, city, state_province, postal_code,
                country, email_address, phone_number, acquisition_date, acquisition_channel,
                risk_rating, effective_date, expiration_date, is_current, record_source
            ) VALUES (
                %(customer_id)s, %(customer_full_name)s, %(customer_first_name)s, %(customer_last_name)s,
                %(customer_type)s, %(customer_segment)s, %(customer_status)s, %(gender)s, %(birth_date)s,
                %(age_band)s, %(income_band)s, %(address_line_1)s, %(city)s, %(state_province)s, %(postal_code)s,
                %(country)s, %(email_address)s, %(phone_number)s, %(acquisition_date)s, %(acquisition_channel)s,
                %(risk_rating)s, %(effective_date)s, %(expiration_date)s, %(is_current)s, %(record_source)s
            ) RETURNING customer_key
        """
        
        customer_keys = []
        for customer in tqdm(customers, desc="Inserting customers"):
            cur.execute(insert_sql, customer)
            customer_keys.append(cur.fetchone()[0])
        
        conn.commit()
    
    logger.info(f"Inserted {len(customer_keys)} customers")
    return customer_keys


def get_reference_data(conn) -> dict:
    """Fetch reference data from dimension tables."""
    ref_data = {}
    
    with conn.cursor() as cur:
        # Get products
        cur.execute("SELECT product_key, product_code, product_category FROM banking_dw.dim_product WHERE product_key > 0")
        ref_data['products'] = cur.fetchall()
        
        # Get branches
        cur.execute("SELECT branch_key, branch_code FROM banking_dw.dim_branch WHERE branch_key > 0")
        ref_data['branches'] = cur.fetchall()
        
        # Get channels
        cur.execute("SELECT channel_key, channel_code FROM banking_dw.dim_channel WHERE channel_key > 0")
        ref_data['channels'] = cur.fetchall()
        
        # Get transaction types
        cur.execute("SELECT transaction_type_key, transaction_type_code, direction FROM banking_dw.dim_transaction_type WHERE transaction_type_key > 0")
        ref_data['transaction_types'] = cur.fetchall()
    
    return ref_data


def generate_accounts(conn, customer_keys: list, ref_data: dict, count: int) -> list:
    """Generate sample account dimension data."""
    logger.info(f"Generating {count} accounts...")
    
    products = ref_data['products']
    branches = ref_data['branches']
    
    accounts = []
    for i in tqdm(range(count), desc="Accounts"):
        customer_key = random.choice(customer_keys)
        product = random.choice(products)
        branch = random.choice(branches)
        
        opening_date = fake.date_between(start_date='-8y', end_date='-30d')
        
        # Determine account status
        status_roll = random.random()
        if status_roll > 0.95:
            account_status = 'Closed'
            closing_date = fake.date_between(start_date=opening_date, end_date='today')
        elif status_roll > 0.90:
            account_status = 'Dormant'
            closing_date = None
        else:
            account_status = 'Active'
            closing_date = None
        
        # Interest rate based on product category
        if product[2] == 'Deposit':
            interest_rate = round(random.uniform(0.001, 0.05), 5)
        elif product[2] == 'Loan':
            interest_rate = round(random.uniform(0.04, 0.15), 5)
        else:
            interest_rate = round(random.uniform(0.15, 0.25), 5)  # Cards
        
        accounts.append({
            'account_number': f"ACC-{i+1:010d}",
            'account_name': fake.bs()[:50] if random.random() > 0.7 else None,
            'account_status': account_status,
            'account_type': product[2].replace('Card', 'Credit Card'),
            'opening_date': opening_date,
            'closing_date': closing_date,
            'interest_rate': interest_rate,
            'is_joint_account': random.random() > 0.85,
            'is_primary_account': i < len(customer_keys),  # First account per customer is primary
            'product_key': product[0],
            'branch_key': branch[0],
            'primary_customer_key': customer_key,
            'effective_date': opening_date,
            'expiration_date': date(9999, 12, 31),
            'is_current': True,
            'record_source': 'SAMPLE_GEN'
        })
    
    # Insert accounts
    with conn.cursor() as cur:
        insert_sql = """
            INSERT INTO banking_dw.dim_account (
                account_number, account_name, account_status, account_type, opening_date,
                closing_date, interest_rate, is_joint_account, is_primary_account,
                product_key, branch_key, primary_customer_key,
                effective_date, expiration_date, is_current, record_source
            ) VALUES (
                %(account_number)s, %(account_name)s, %(account_status)s, %(account_type)s, %(opening_date)s,
                %(closing_date)s, %(interest_rate)s, %(is_joint_account)s, %(is_primary_account)s,
                %(product_key)s, %(branch_key)s, %(primary_customer_key)s,
                %(effective_date)s, %(expiration_date)s, %(is_current)s, %(record_source)s
            ) RETURNING account_key
        """
        
        account_keys = []
        for account in tqdm(accounts, desc="Inserting accounts"):
            cur.execute(insert_sql, account)
            account_keys.append(cur.fetchone()[0])
        
        conn.commit()
    
    logger.info(f"Inserted {len(account_keys)} accounts")
    return list(zip(account_keys, accounts))


def generate_transactions(conn, accounts_with_data: list, ref_data: dict, count: int):
    """Generate sample transaction fact data."""
    logger.info(f"Generating {count} transactions...")
    
    channels = ref_data['channels']
    transaction_types = ref_data['transaction_types']
    
    start_date = datetime.strptime(CONFIG['date_start'], '%Y-%m-%d').date()
    end_date = datetime.strptime(CONFIG['date_end'], '%Y-%m-%d').date()
    date_range = (end_date - start_date).days
    
    transactions = []
    for i in tqdm(range(count), desc="Transactions"):
        # Select random account
        account_key, account_data = random.choice(accounts_with_data)
        
        # Generate transaction date within range
        transaction_date = start_date + timedelta(days=random.randint(0, date_range))
        date_key = int(transaction_date.strftime('%Y%m%d'))
        
        # Generate transaction time
        hour = random.choices(
            range(24),
            weights=[1,1,1,1,1,2,3,5,8,10,12,12,10,10,12,12,10,8,6,4,3,2,2,1]
        )[0]
        transaction_time = f"{hour:02d}:{random.randint(0,59):02d}:{random.randint(0,59):02d}"
        
        # Select transaction type
        txn_type = random.choice(transaction_types)
        
        # Generate amount based on transaction type
        if 'FEE' in txn_type[1]:
            amount = round(random.uniform(5, 50), 2)
        elif 'INT' in txn_type[1]:
            amount = round(random.uniform(0.01, 500), 2)
        elif 'WIRE' in txn_type[1]:
            amount = round(random.uniform(500, 50000), 2)
        else:
            amount = round(random.uniform(10, 5000), 2)
        
        # Fee amount (some transactions have fees)
        fee_amount = round(random.uniform(0, 25), 2) if random.random() > 0.8 else 0
        
        # Select appropriate channel
        channel = random.choice(channels)
        
        transactions.append({
            'transaction_id': f"TXN-{transaction_date.strftime('%Y%m%d')}-{i+1:09d}",
            'transaction_date_key': date_key,
            'transaction_time': transaction_time,
            'account_key': account_key,
            'customer_key': account_data['primary_customer_key'],
            'product_key': account_data['product_key'],
            'branch_key': account_data['branch_key'],
            'channel_key': channel[0],
            'transaction_type_key': txn_type[0],
            'transaction_amount': amount,
            'fee_amount': fee_amount,
            'transaction_description': fake.sentence(nb_words=4)[:100]
        })
    
    # Batch insert transactions
    with conn.cursor() as cur:
        insert_sql = """
            INSERT INTO banking_dw.fact_transaction (
                transaction_id, transaction_date_key, transaction_time,
                account_key, customer_key, product_key, branch_key,
                channel_key, transaction_type_key,
                transaction_amount, fee_amount, transaction_description
            ) VALUES (
                %(transaction_id)s, %(transaction_date_key)s, %(transaction_time)s,
                %(account_key)s, %(customer_key)s, %(product_key)s, %(branch_key)s,
                %(channel_key)s, %(transaction_type_key)s,
                %(transaction_amount)s, %(fee_amount)s, %(transaction_description)s
            )
        """
        
        batch_size = 1000
        for batch_start in tqdm(range(0, len(transactions), batch_size), desc="Inserting transactions"):
            batch = transactions[batch_start:batch_start + batch_size]
            execute_batch(cur, insert_sql, batch, page_size=batch_size)
        
        conn.commit()
    
    logger.info(f"Inserted {len(transactions)} transactions")


def generate_daily_snapshots(conn, accounts_with_data: list):
    """Generate daily account snapshot data."""
    logger.info("Generating daily account snapshots...")
    
    start_date = datetime.strptime(CONFIG['date_start'], '%Y-%m-%d').date()
    end_date = datetime.strptime(CONFIG['date_end'], '%Y-%m-%d').date()
    
    # For demo purposes, generate snapshots for a subset of days
    # In production, this would be generated from actual transaction data
    sample_dates = []
    current = start_date
    while current <= end_date:
        sample_dates.append(current)
        current += timedelta(days=7)  # Weekly snapshots for demo
    
    snapshots = []
    for snapshot_date in tqdm(sample_dates, desc="Generating snapshots"):
        date_key = int(snapshot_date.strftime('%Y%m%d'))
        
        for account_key, account_data in accounts_with_data[:500]:  # Limit for demo
            if account_data['account_status'] == 'Closed':
                continue
            
            # Generate realistic balances
            base_balance = random.uniform(100, 50000)
            variance = random.uniform(-0.1, 0.1)
            balance = round(base_balance * (1 + variance), 2)
            
            snapshots.append({
                'date_key': date_key,
                'account_key': account_key,
                'customer_key': account_data['primary_customer_key'],
                'product_key': account_data['product_key'],
                'branch_key': account_data['branch_key'],
                'balance_amount': balance,
                'available_balance_amount': round(balance * 0.95, 2),
                'hold_amount': round(balance * 0.05, 2),
                'accrued_interest_amount': round(balance * 0.0001, 4),
                'transaction_count': random.randint(0, 10),
                'debit_count': random.randint(0, 5),
                'credit_count': random.randint(0, 5),
                'debit_amount': round(random.uniform(0, 2000), 2),
                'credit_amount': round(random.uniform(0, 2500), 2),
                'account_status': account_data['account_status'],
                'days_since_last_activity': random.randint(0, 30)
            })
    
    # Batch insert snapshots
    with conn.cursor() as cur:
        insert_sql = """
            INSERT INTO banking_dw.fact_daily_account_snapshot (
                date_key, account_key, customer_key, product_key, branch_key,
                balance_amount, available_balance_amount, hold_amount, accrued_interest_amount,
                transaction_count, debit_count, credit_count, debit_amount, credit_amount,
                account_status, days_since_last_activity
            ) VALUES (
                %(date_key)s, %(account_key)s, %(customer_key)s, %(product_key)s, %(branch_key)s,
                %(balance_amount)s, %(available_balance_amount)s, %(hold_amount)s, %(accrued_interest_amount)s,
                %(transaction_count)s, %(debit_count)s, %(credit_count)s, %(debit_amount)s, %(credit_amount)s,
                %(account_status)s, %(days_since_last_activity)s
            )
            ON CONFLICT (date_key, account_key) DO NOTHING
        """
        
        batch_size = 1000
        for batch_start in tqdm(range(0, len(snapshots), batch_size), desc="Inserting snapshots"):
            batch = snapshots[batch_start:batch_start + batch_size]
            execute_batch(cur, insert_sql, batch, page_size=batch_size)
        
        conn.commit()
    
    logger.info(f"Inserted {len(snapshots)} daily snapshots")


def main():
    """Main execution function."""
    logger.info("=" * 60)
    logger.info("Banking Data Warehouse - Sample Data Generator")
    logger.info("=" * 60)
    
    try:
        conn = get_connection()
        logger.info("Database connection established")
        
        # Get reference data
        ref_data = get_reference_data(conn)
        logger.info(f"Loaded reference data: {len(ref_data['products'])} products, "
                   f"{len(ref_data['branches'])} branches, "
                   f"{len(ref_data['channels'])} channels")
        
        # Generate data in order
        customer_keys = generate_customers(conn, CONFIG['sample_customers'])
        accounts_with_data = generate_accounts(conn, customer_keys, ref_data, CONFIG['sample_accounts'])
        generate_transactions(conn, accounts_with_data, ref_data, CONFIG['sample_transactions'])
        generate_daily_snapshots(conn, accounts_with_data)
        
        logger.info("=" * 60)
        logger.info("Sample data generation completed successfully!")
        logger.info("=" * 60)
        
    except Exception as e:
        logger.error(f"Error generating sample data: {e}")
        raise
    finally:
        if 'conn' in locals():
            conn.close()


if __name__ == '__main__':
    main()

