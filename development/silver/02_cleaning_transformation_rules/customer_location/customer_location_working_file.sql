-- ============================================================
-- SILVER LAYER - STAGE 2
-- Cleaning and Transformation Rules
-- Table: bronze.customer_location
-- ============================================================
-- Purpose: Investigate, transform and validate before Silver loading.
-- All queries are read-only SELECT statements.
-- No permanent Silver table was created or loaded.
-- See customer_location_cleaning_transformation_rules_actual.md.
-- ============================================================

-- ============================================================
-- customer_code — Investigation and validation
-- ============================================================

-- Inspect location customer codes
SELECT customer_code
FROM bronze.customer_location
LIMIT 10;

-- Inspect normal AW master codes
SELECT customer_code
FROM bronze.crm_customer_master
WHERE customer_code LIKE 'AW%'
  AND LENGTH(customer_code) = 10
LIMIT 10;

-- Test hyphen removal
SELECT REPLACE(customer_code, '-', '') AS customer_code
FROM bronze.customer_location;

-- Validate cleaned code completeness, uniqueness and length
SELECT 
    COUNT(*) AS total_records,
    COUNT(cleaned_customer_code) AS non_null_customer_code,
    COUNT(DISTINCT cleaned_customer_code) AS unique_customer_code,
    MIN(LENGTH(cleaned_customer_code)) AS min_code_length,
    MAX(LENGTH(cleaned_customer_code)) AS max_code_length
FROM 
(
    SELECT
        customer_code,
        REPLACE(customer_code, '-', '') AS cleaned_customer_code
    FROM bronze.customer_location
) AS cleaned;

-- Check unmatched codes using NOT EXISTS
SELECT COUNT(*) AS unmatched_customer_codes
FROM bronze.customer_location AS l
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.crm_customer_master AS c
    WHERE REPLACE(l.customer_code, '-', '') = c.customer_code
);

-- ============================================================
-- country — Investigation and validation
-- ============================================================

-- Inspect distinct source country values
SELECT DISTINCT country 
FROM  bronze.customer_location;

-- Test country standardization
SELECT country,
    CASE
        WHEN TRIM(country) = '' OR country IS NULL
            THEN 'Unknown'
        WHEN TRIM(country) IN ('US', 'USA')
            THEN 'United States'
        WHEN TRIM(country) = 'DE'
            THEN 'Germany'
        ELSE TRIM(country)
    END AS cleaned_country
FROM bronze.customer_location;

-- Validate original-to-cleaned category mapping
SELECT DISTINCT country AS old_country ,
    CASE
        WHEN TRIM(country) = '' OR country IS NULL
            THEN 'Unknown'
        WHEN TRIM(country) IN ('US', 'USA')
            THEN 'United States'
        WHEN TRIM(country) = 'DE'
            THEN 'Germany'
        ELSE TRIM(country)
    END AS cleaned_country
FROM bronze.customer_location;

-- Validate standardized country distribution
SELECT
    cleaned_country,
    COUNT(*) AS total_records
FROM
(
    SELECT
        CASE
            WHEN TRIM(country) = '' OR country IS NULL
                THEN 'Unknown'
            WHEN TRIM(country) IN ('US', 'USA')
                THEN 'United States'
            WHEN TRIM(country) = 'DE'
                THEN 'Germany'
            ELSE TRIM(country)
        END AS cleaned_country
    FROM bronze.customer_location
) AS cleaned
GROUP BY cleaned_country
ORDER BY total_records DESC;

-- ============================================================
-- Combined transformation
-- ============================================================

-- Final two-column transformation projection
SELECT
    REPLACE(customer_code, '-', '') AS customer_code,
    CASE
        WHEN TRIM(country) = '' OR country IS NULL
            THEN 'Unknown'
        WHEN TRIM(country) IN ('US', 'USA')
            THEN 'United States'
        WHEN TRIM(country) = 'DE'
            THEN 'Germany'
        ELSE TRIM(country)
    END AS country
FROM bronze.customer_location;

-- ============================================================
-- End of Step 2 working file
-- ============================================================
