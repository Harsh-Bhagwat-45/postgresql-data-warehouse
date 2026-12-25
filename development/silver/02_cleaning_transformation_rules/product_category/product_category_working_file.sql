-- ============================================================
-- SILVER LAYER - STAGE 2
-- Cleaning and Transformation Rules
-- Table: bronze.product_category
-- ============================================================
-- Purpose: Investigate, transform and validate before Silver loading.
-- All queries are read-only SELECT statements.
-- No permanent Silver table was created or loaded.
-- See product_category_cleaning_transformation_rules_actual.md.
-- ============================================================

-- ============================================================
-- product_code — Investigation and validation
-- ============================================================

-- Inspect unmatched Pedals category
SELECT *
FROM bronze.product_category
WHERE product_code = 'CO_PD';

-- Inspect component product codes
SELECT DISTINCT product_code
FROM bronze.crm_product_master
WHERE product_code LIKE 'CO-%'
ORDER BY product_code;

-- Verify Pedals mapping using product names
SELECT DISTINCT
    product_code,
    product_name
FROM bronze.crm_product_master
WHERE product_code LIKE 'CO-PE%';

-- Check for collision with proposed CO_PE key
SELECT *
FROM bronze.product_category
WHERE product_code IN ('CO_PD', 'CO_PE');

-- Test exact-key transformation; compare original and cleaned codes
SELECT
    product_code,
    CASE
        WHEN product_code = 'CO_PD' THEN 'CO_PE'
        ELSE product_code
    END AS cleaned_product_code
FROM bronze.product_category;

-- Validate cleaned code completeness, uniqueness and length
SELECT
    COUNT(*) AS total_records,
    COUNT(cleaned_product_code) AS non_null_product_codes,
    COUNT(DISTINCT cleaned_product_code) AS unique_product_codes,
    MIN(LENGTH(cleaned_product_code)) AS min_code_length,
    MAX(LENGTH(cleaned_product_code)) AS max_code_length
FROM (
    SELECT
        CASE
            WHEN product_code = 'CO_PD' THEN 'CO_PE'
            ELSE product_code
        END AS cleaned_product_code
    FROM bronze.product_category
) AS cleaned;

-- Check unmatched family keys using NOT EXISTS
SELECT COUNT(*) AS unmatched_product_codes
FROM bronze.product_category AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.crm_product_master AS p
    WHERE REPLACE(LEFT(p.product_code, 5), '-', '_') =
        CASE
            WHEN c.product_code = 'CO_PD' THEN 'CO_PE'
            ELSE c.product_code
        END
);

-- ============================================================
-- category, subcategory, maintenance_status — Validation
-- ============================================================

-- Check leading and trailing spaces in descriptive columns
SELECT *
FROM bronze.product_category
WHERE category <> TRIM(category)
   OR subcategory <> TRIM(subcategory)
   OR maintenance_status <> TRIM(maintenance_status);

-- Check empty and whitespace-only descriptive values
SELECT *
FROM bronze.product_category
WHERE TRIM(category) = ''
   OR TRIM(subcategory) = ''
   OR TRIM(maintenance_status) = '';

-- ============================================================
-- Combined transformation — Final projection
-- ============================================================

-- Produce final four-column transformation projection
SELECT
    CASE
        WHEN product_code = 'CO_PD' THEN 'CO_PE'
        ELSE product_code
    END AS product_code,
    category,
    subcategory,
    maintenance_status
FROM bronze.product_category;

-- ============================================================
-- End of Step 2 working file
-- ============================================================
