-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 4.6
-- Product Category | Load Transform
-- Source: bronze.product_category
-- Target: silver.product_category
-- First-time load only: target must be empty. Repeated insertion causes primary key conflicts.
-- Results based on user execution confirmation.
-- Cross-table validation: Step 5; repeatable loading: Step 6.
-- ============================================================

-- ------------------------------------------------------------
-- 4.6.3 Load into Silver
-- Expected INSERT 0 37; metadata uses table default.
-- ------------------------------------------------------------
INSERT INTO silver.product_category (
    product_code,
    category,
    subcategory,
    maintenance_status
)

SELECT
    CASE
        WHEN product_code = 'CO_PD'
        THEN 'CO_PE'
        ELSE product_code
    END AS product_code,

    category,
    subcategory,
    maintenance_status

FROM bronze.product_category;

-- ------------------------------------------------------------
-- 4.6.4a Record count verification
-- Expected: 37.
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_records
FROM silver.product_category;

-- ------------------------------------------------------------
-- 4.6.4b Loaded records inspection
-- Inspect corrected code and generated metadata.
-- ------------------------------------------------------------
SELECT *
FROM silver.product_category
ORDER BY product_code;

-- ------------------------------------------------------------
-- 4.6.4c Product code validation
-- Expected: 37, 37, 37, 0, 1, 5, 5.
-- ------------------------------------------------------------
SELECT
    COUNT(*) AS total_records,
    COUNT(product_code) AS non_null_codes,
    COUNT(DISTINCT product_code) AS unique_codes,

    COUNT(*) FILTER (
        WHERE product_code = 'CO_PD'
    ) AS incorrect_codes,

    COUNT(*) FILTER (
        WHERE product_code = 'CO_PE'
    ) AS corrected_codes,

    MIN(LENGTH(product_code)) AS min_length,
    MAX(LENGTH(product_code)) AS max_length

FROM silver.product_category;

-- ------------------------------------------------------------
-- 4.6.4d Category distribution
-- Expected: Components 14, Accessories 12, Clothing 8, Bikes 3.
-- ------------------------------------------------------------
SELECT
    category,
    COUNT(*) AS total_records
FROM silver.product_category
GROUP BY category
ORDER BY total_records DESC;

-- ------------------------------------------------------------
-- 4.6.4e Subcategory validation
-- Expected: 37 total, 37 non-null, 37 distinct.
-- ------------------------------------------------------------
SELECT
    COUNT(*) AS total_records,
    COUNT(subcategory) AS non_null_subcategories,
    COUNT(DISTINCT subcategory) AS unique_subcategories
FROM silver.product_category;

-- ------------------------------------------------------------
-- 4.6.4f Maintenance status verification
-- Expected: Yes 20, No 17.
-- ------------------------------------------------------------
SELECT
    maintenance_status,
    COUNT(*) AS total_records
FROM silver.product_category
GROUP BY maintenance_status
ORDER BY total_records DESC;

-- ------------------------------------------------------------
-- 4.6.4g Basic data quality validation
-- Expected: zero rows.
-- ------------------------------------------------------------
SELECT *
FROM silver.product_category
WHERE category IS NULL
   OR TRIM(category) = ''
   OR subcategory IS NULL
   OR TRIM(subcategory) = ''
   OR maintenance_status IS NULL
   OR maintenance_status NOT IN ('Yes', 'No');

-- End of file
