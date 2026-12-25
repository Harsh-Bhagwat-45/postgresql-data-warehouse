-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 4.5
-- Customer Location | Load Transform
-- Source: bronze.customer_location
-- Target: silver.customer_location
-- Implementation and basic post-load verification.
-- Results based on user execution confirmation.
-- Step 5: cross-table validation; Step 6: repeatable loading.
-- ============================================================

-- ============================================================
-- 4.5.4 Load into Silver
-- First-time load only; target must be empty. Expected INSERT 0 18484. Metadata uses default.
-- ============================================================
INSERT INTO silver.customer_location (
    customer_code,
    country
)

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
-- 4.5.5a Record count verification
-- Expected: 18,484.
-- ============================================================
SELECT COUNT(*) AS total_records
FROM silver.customer_location;

-- ============================================================
-- 4.5.5b Loaded records inspection
-- Inspect cleaned codes, countries and metadata.
-- ============================================================
SELECT *
FROM silver.customer_location
ORDER BY customer_code
LIMIT 10;

-- ============================================================
-- 4.5.5c Customer code validation
-- Expected: 18484 total/non-null/unique; 0 hyphens; lengths 10/10.
-- ============================================================
SELECT
    COUNT(*) AS total_records,
    COUNT(customer_code) AS non_null_codes,
    COUNT(DISTINCT customer_code) AS unique_codes,

    COUNT(*) FILTER (
        WHERE customer_code LIKE '%-%'
    ) AS remaining_hyphens,

    MIN(LENGTH(customer_code)) AS min_length,
    MAX(LENGTH(customer_code)) AS max_length

FROM silver.customer_location;

-- ============================================================
-- 4.5.5d Country distribution verification
-- Expected: United States 7482; Australia 3591; United Kingdom 1913; France 1810; Germany 1780; Canada 1571; Unknown 337.
-- ============================================================
SELECT
    country,
    COUNT(*) AS total_records
FROM silver.customer_location
GROUP BY country
ORDER BY total_records DESC;

-- ============================================================
-- 4.5.5e Country quality validation
-- Expected: 0 rows for tested invalid values.
-- ============================================================
SELECT *
FROM silver.customer_location
WHERE country IS NULL
   OR TRIM(country) = ''
   OR country <> TRIM(country)
   OR country IN ('US', 'USA', 'DE');

-- ============================================================
-- End of file
-- ============================================================
