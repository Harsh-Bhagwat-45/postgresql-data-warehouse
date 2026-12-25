/*
===============================================================================
Script: 04_gold_quality_validation.sql
Purpose: Validate data quality and integration in the Gold Layer.

Validation Checks:
    1. View Row Count Validation
    2. Dimension Key Validation
    3. Fact Relationship Validation
    4. Sales Row Count Reconciliation
    5. Sales Measure Reconciliation

===============================================================================
*/


-- =============================================================================
-- 1. View Row Count Validation
-- Purpose: Verify the total number of records in each Gold view.
-- =============================================================================

SELECT
    'dim_customers' AS view_name,
    COUNT(*) AS total_rows
FROM gold.dim_customers

UNION ALL

SELECT
    'dim_products',
    COUNT(*)
FROM gold.dim_products

UNION ALL

SELECT
    'fact_sales',
    COUNT(*)
FROM gold.fact_sales;


-- =============================================================================
-- 2. Dimension Key Validation
-- Purpose: Verify the uniqueness and completeness of dimension keys.
-- =============================================================================

SELECT
    'dim_customers' AS view_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_key) AS unique_keys,
    COUNT(*) - COUNT(customer_key) AS null_keys
FROM gold.dim_customers

UNION ALL

SELECT
    'dim_products',
    COUNT(*),
    COUNT(DISTINCT product_key),
    COUNT(*) - COUNT(product_key)
FROM gold.dim_products;


-- =============================================================================
-- 3. Fact Relationship Validation
-- Purpose: Identify sales records with missing dimension keys.
-- =============================================================================

SELECT
    COUNT(*) AS total_sales_records,
    COUNT(*) FILTER (
        WHERE customer_key IS NULL
    ) AS missing_customer_keys,
    COUNT(*) FILTER (
        WHERE product_key IS NULL
    ) AS missing_product_keys
FROM gold.fact_sales;


-- =============================================================================
-- 4. Sales Row Count Reconciliation
-- Purpose: Verify that all Silver sales records are preserved in Gold
--          without introducing additional records.
-- =============================================================================

SELECT
    'Silver' AS layer,
    COUNT(*) AS total_rows
FROM silver.crm_sales_transactions

UNION ALL

SELECT
    'Gold',
    COUNT(*)
FROM gold.fact_sales;


-- =============================================================================
-- 5. Sales Measure Reconciliation
-- Purpose: Verify that sales values remain consistent between Silver and Gold.
-- Note: SUM(unit_price) is used only as a technical reconciliation checksum,
--       not as a business performance measure.
-- =============================================================================

SELECT
    'Silver' AS layer,
    SUM(sales_amount) AS total_revenue,
    SUM(quantity) AS total_quantity,
    SUM(unit_price) AS unit_price_checksum
FROM silver.crm_sales_transactions

UNION ALL

SELECT
    'Gold',
    SUM(sales_amount),
    SUM(quantity),
    SUM(unit_price)
FROM gold.fact_sales;