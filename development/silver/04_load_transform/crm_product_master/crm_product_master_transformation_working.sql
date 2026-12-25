-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- STEP 4.2 | CRM PRODUCT MASTER
-- ============================================================
-- Source: bronze.crm_product_master
-- Target: silver.crm_product_master
-- Purpose: Read-only transformation development
-- Status: Completed (user-confirmed execution and checks)
-- Execute each SELECT independently. Bronze and Silver remain unchanged.
-- Derived dates assume product-version validity periods, not recovered source dates.
-- ============================================================

-- ------------------------------------------------------------
-- 4.2.1 | Split product and category codes
-- 397 records retained.
-- ------------------------------------------------------------

SELECT
    product_id,
    REPLACE(
        SUBSTRING(product_code FROM 1 FOR 5),
        '-',
        '_'
    ) AS category_code,
    SUBSTRING(product_code FROM 7) AS product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master;

-- ------------------------------------------------------------
-- 4.2.2a | Replace missing product costs
-- NULL costs become 0; zero represents unavailable cost.
-- ------------------------------------------------------------

SELECT
    product_id,
    REPLACE(
        SUBSTRING(product_code FROM 1 FOR 5),
        '-',
        '_'
    ) AS category_code,
    SUBSTRING(product_code FROM 7) AS product_code,
    product_name,
    COALESCE(product_cost, 0) AS product_cost,
    product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master;

-- ------------------------------------------------------------
-- 4.2.2b | Standardize product lines
-- Trim and expand codes; preserve NULL and unexpected codes.
-- ------------------------------------------------------------

SELECT
    product_id,
    REPLACE(
        SUBSTRING(product_code FROM 1 FOR 5),
        '-',
        '_'
    ) AS category_code,
    SUBSTRING(product_code FROM 7) AS product_code,
    product_name,
   COALESCE(product_cost, 0) AS product_cost,
    CASE
        WHEN TRIM(product_line) = 'R' THEN 'Road'
        WHEN TRIM(product_line) = 'M' THEN 'Mountain'
        WHEN TRIM(product_line) = 'S' THEN 'Standard'
        WHEN TRIM(product_line) = 'T' THEN 'Touring'
        ELSE TRIM(product_line)
    END AS product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master;

-- ------------------------------------------------------------
-- 4.2.3a | Check duplicate start dates
-- Precondition: no duplicate start dates within a full product code.
-- ------------------------------------------------------------

SELECT
    product_code,
    product_start_date,
    COUNT(*) AS total_records
FROM bronze.crm_product_master
GROUP BY
    product_code,
    product_start_date
HAVING COUNT(*) > 1;

-- ------------------------------------------------------------
-- 4.2.3b | Derive product end dates
-- Use original full product code; latest observed version remains open-ended.
-- ------------------------------------------------------------

SELECT
    product_id,
    product_code,
    product_name,
    product_start_date,
    product_end_date AS original_end_date,

    LEAD(product_start_date) OVER (
        PARTITION BY product_code
        ORDER BY product_start_date
    ) - 1 AS cleaned_end_date

FROM bronze.crm_product_master
ORDER BY
    product_code,
    product_start_date;

-- ------------------------------------------------------------
-- 4.2.4 | Combined transformation query
-- User confirmed expected output: 397 records.
-- ------------------------------------------------------------

SELECT
    product_id,

    REPLACE(
        SUBSTRING(product_code FROM 1 FOR 5),
        '-',
        '_'
    ) AS category_code,

    SUBSTRING(product_code FROM 7) AS product_code,

    product_name,

    COALESCE(product_cost, 0) AS product_cost,

    CASE
        WHEN TRIM(product_line) = 'R' THEN 'Road'
        WHEN TRIM(product_line) = 'M' THEN 'Mountain'
        WHEN TRIM(product_line) = 'S' THEN 'Standard'
        WHEN TRIM(product_line) = 'T' THEN 'Touring'
        ELSE TRIM(product_line)
    END AS product_line,

    product_start_date,

    LEAD(product_start_date) OVER (
        PARTITION BY product_code
        ORDER BY product_start_date
    ) - 1 AS product_end_date

FROM bronze.crm_product_master;

-- End of Step 4.2 | Detailed quality validation: Step 5.
