-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 4.6
-- Product Category | Transformation Working
-- Source: bronze.product_category
-- Target: silver.product_category
-- Read-only development; no permanent changes.
-- Results based on user execution confirmation.
-- Cross-table validation: Step 5; repeatable loading: Step 6.
-- ============================================================

-- ------------------------------------------------------------
-- 4.6.1 Product code correction
-- Correct CO_PD to CO_PE using exact equality.
-- ------------------------------------------------------------
SELECT
    product_code AS original_product_code,

    CASE
        WHEN product_code = 'CO_PD'
        THEN 'CO_PE'
        ELSE product_code
    END AS cleaned_product_code

FROM bronze.product_category;

-- ------------------------------------------------------------
-- 4.6.2 Combined transformation query
-- Retain other columns. Expected: 37 rows.
-- ------------------------------------------------------------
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

-- End of file
