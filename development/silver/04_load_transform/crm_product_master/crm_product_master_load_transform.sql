-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- STEP 4.2 | CRM PRODUCT MASTER
-- ============================================================
-- Source: bronze.crm_product_master
-- Target: silver.crm_product_master
-- Purpose: Final DML and basic post-load verification
-- Status: Completed (user-confirmed execution and checks)
-- First-time load only: target must be empty. Repeatable refresh belongs to Step 6.
-- Derived dates assume product-version validity periods, not recovered source dates.
-- ============================================================

-- ------------------------------------------------------------
-- 4.2.5 | Insert transformed records into Silver
-- Confirmed: INSERT 0 397. Metadata populated by target default.
-- ------------------------------------------------------------

INSERT INTO silver.crm_product_master (
    product_id,
    category_code,
    product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
)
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

-- ------------------------------------------------------------
-- 4.2.6a | Verify row count
-- Confirmed: 397 rows.
-- ------------------------------------------------------------

SELECT COUNT(*) AS total_records
FROM silver.crm_product_master;

-- ------------------------------------------------------------
-- 4.2.6b | Inspect loaded sample
-- Confirmed: sample inspection passed.
-- ------------------------------------------------------------

SELECT *
FROM silver.crm_product_master
ORDER BY product_id
LIMIT 10;

-- ------------------------------------------------------------
-- 4.2.6c | Verify product costs
-- Confirmed: 2 NULL costs; 0 zero costs.
-- ------------------------------------------------------------

SELECT
    COUNT(*) FILTER (
        WHERE product_cost IS NULL
    ) AS null_costs,
    COUNT(*) FILTER (
        WHERE product_cost = 0
    ) AS zero_costs
FROM silver.crm_product_master;

-- ------------------------------------------------------------
-- 4.2.6d | Verify product line distribution
-- Confirmed: Road 162; Mountain 112; Standard 54; Touring 52; NULL 17.
-- ------------------------------------------------------------

SELECT
    product_line,
    COUNT(*) AS total_records
FROM silver.crm_product_master
GROUP BY product_line
ORDER BY total_records DESC;

-- ------------------------------------------------------------
-- 4.2.6e | Verify product validity dates
-- Confirmed: 397 rows; 102 closed; 295 open; 0 invalid ranges.
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS total_records,
    COUNT(product_end_date) AS closed_versions,
    COUNT(*) FILTER (
        WHERE product_end_date IS NULL
    ) AS open_versions,
    COUNT(*) FILTER (
        WHERE product_start_date > product_end_date
    ) AS invalid_date_ranges
FROM silver.crm_product_master;

-- End of Step 4.2 | Detailed quality validation: Step 5.
