-- ============================================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- Step 3: Create Silver Tables (DDL) and Metadata
-- Purpose: Inspect Bronze schemas, create Silver tables, verify structures.
-- Prerequisite: bronze and silver schemas already exist.
-- Scope: DDL and read-only verification only; no data loading or deletion.
-- Metadata: dwh_create_date defaults to CURRENT_TIMESTAMP on insertion.
-- ============================================================================

-- ============================================================================
-- 3.1 | silver.crm_customer_master
-- Customer identifier is the primary key; customer code is unique.
-- ============================================================================

-- 3.1.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_customer_master'
ORDER BY ordinal_position;

-- 3.1.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.crm_customer_master (
    customer_id           INTEGER PRIMARY KEY,
    customer_code         VARCHAR NOT NULL UNIQUE,
    first_name            VARCHAR,
    last_name             VARCHAR,
    marital_status        VARCHAR,
    gender                VARCHAR,
    customer_create_date  DATE,
    dwh_create_date       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.1.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'crm_customer_master'
ORDER BY ordinal_position;

-- 3.1.4 | Verify primary key and unique constraints
SELECT
    constraint_name,
    constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'silver'
  AND table_name = 'crm_customer_master'
  AND constraint_type IN ('PRIMARY KEY', 'UNIQUE');

-- ============================================================================
-- 3.2 | silver.crm_product_master
-- Preserve historical product records; product codes may repeat.
-- ============================================================================

-- 3.2.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_product_master'
ORDER BY ordinal_position;

-- 3.2.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.crm_product_master (
    product_id          INTEGER PRIMARY KEY,
    category_code       VARCHAR NOT NULL,
    product_code        VARCHAR NOT NULL,
    product_name        VARCHAR,
    product_cost        INTEGER,
    product_line        VARCHAR,
    product_start_date  DATE,
    product_end_date    DATE,
    dwh_create_date     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.2.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'crm_product_master'
ORDER BY ordinal_position;

-- ============================================================================
-- 3.3 | silver.crm_sales_transactions
-- Order-line granularity; dates use DATE and monetary values use NUMERIC.
-- ============================================================================

-- 3.3.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_sales_transactions'
ORDER BY ordinal_position;

-- 3.3.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.crm_sales_transactions (
    order_number     VARCHAR NOT NULL,
    product_code     VARCHAR NOT NULL,
    customer_id      INTEGER NOT NULL,
    order_date       DATE,
    ship_date        DATE,
    due_date         DATE,
    sales_amount     NUMERIC,
    quantity         INTEGER,
    unit_price       NUMERIC,
    dwh_create_date  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.3.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'crm_sales_transactions'
ORDER BY ordinal_position;

-- ============================================================================
-- 3.4 | silver.customer_demographics
-- Customer code is the primary key; unknown birth dates may remain NULL.
-- ============================================================================

-- 3.4.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'customer_demographics'
ORDER BY ordinal_position;

-- 3.4.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.customer_demographics (
    customer_code    VARCHAR PRIMARY KEY,
    birth_date       DATE,
    gender           VARCHAR NOT NULL,
    dwh_create_date  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.4.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'customer_demographics'
ORDER BY ordinal_position;

-- ============================================================================
-- 3.5 | silver.customer_location
-- Customer code is the primary key; country is required.
-- ============================================================================

-- 3.5.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'customer_location'
ORDER BY ordinal_position;

-- 3.5.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.customer_location (
    customer_code    VARCHAR PRIMARY KEY,
    country          VARCHAR NOT NULL,
    dwh_create_date  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.5.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'customer_location'
ORDER BY ordinal_position;

-- ============================================================================
-- 3.6 | silver.product_category
-- Product code identifies a product family; status remains VARCHAR.
-- ============================================================================

-- 3.6.1 | Inspect Bronze column structure
SELECT
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'product_category'
ORDER BY ordinal_position;

-- 3.6.2 | Create Silver table
CREATE TABLE IF NOT EXISTS silver.product_category (
    product_code        VARCHAR PRIMARY KEY,
    category            VARCHAR NOT NULL,
    subcategory         VARCHAR NOT NULL,
    maintenance_status  VARCHAR NOT NULL,
    dwh_create_date     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.6.3 | Verify Silver column structure
SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'silver'
  AND table_name = 'product_category'
ORDER BY ordinal_position;

-- ============================================================================
-- END OF STEP 3 | Next: Step 4 - Load & Transform
-- ============================================================================
