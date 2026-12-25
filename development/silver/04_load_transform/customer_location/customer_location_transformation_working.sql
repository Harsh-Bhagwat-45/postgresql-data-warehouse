-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 4.5
-- Customer Location | Transformation Working
-- Source: bronze.customer_location
-- Target: silver.customer_location
-- Read-only development; no permanent changes.
-- Results based on user execution confirmation.
-- Step 5: cross-table validation; Step 6: repeatable loading.
-- ============================================================

-- ============================================================
-- 4.5.1 Customer code transformation
-- Remove hyphens; 18,484 unique codes, length 10.
-- ============================================================
SELECT
    customer_code AS original_customer_code,

    REPLACE(customer_code, '-', '') AS cleaned_customer_code

FROM bronze.customer_location;

-- ============================================================
-- 4.5.2 Country standardization
-- Map missing values to Unknown; standardize US/USA and DE.
-- ============================================================
SELECT
    customer_code,
    country AS original_country,

    CASE
        WHEN country IS NULL OR TRIM(country) = ''
        THEN 'Unknown'

        WHEN TRIM(country) IN ('US', 'USA')
        THEN 'United States'

        WHEN TRIM(country) = 'DE'
        THEN 'Germany'

        ELSE TRIM(country)
    END AS cleaned_country

FROM bronze.customer_location;

-- ============================================================
-- 4.5.3 Combined transformation query
-- Final read-only projection.
-- ============================================================
SELECT
    REPLACE(customer_code, '-', '') AS customer_code,

    CASE
        WHEN country IS NULL OR TRIM(country) = ''
        THEN 'Unknown'

        WHEN TRIM(country) IN ('US', 'USA')
        THEN 'United States'

        WHEN TRIM(country) = 'DE'
        THEN 'Germany'

        ELSE TRIM(country)
    END AS country

FROM bronze.customer_location;

-- ============================================================
-- End of file
-- ============================================================
