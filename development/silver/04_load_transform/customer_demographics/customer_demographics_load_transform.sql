-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- Step 4.4 - Customer Demographics
-- Source: bronze.customer_demographics
-- Target: silver.customer_demographics
-- Status: Completed (user-confirmed execution)
-- Purpose: First-time load into empty target only. Repeated INSERT causes primary key conflicts. Refresh belongs to Step 6.
-- Rules: Step 2 cleaning and transformation documentation
-- ============================================================

-- ------------------------------------------------------------
-- 4.4.5 - Load into Silver
-- Expected INSERT 0 18484; metadata uses table default.
-- ------------------------------------------------------------
INSERT INTO silver.customer_demographics (
    customer_code,
    birth_date,
    gender
)

SELECT
    CASE
        WHEN customer_code LIKE 'NAS%'
        THEN SUBSTRING(customer_code, 4)
        ELSE customer_code
    END AS customer_code,

    CASE
        WHEN birth_date > CURRENT_DATE
        THEN NULL
        ELSE birth_date
    END AS birth_date,

    CASE
        WHEN TRIM(gender) IN ('Male', 'M')
        THEN 'Male'

        WHEN TRIM(gender) IN ('Female', 'F')
        THEN 'Female'

        ELSE 'Unknown'
    END AS gender

FROM bronze.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.6a - Record count
-- Confirmed 18,484 rows.
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_records
FROM silver.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.6b - Inspect loaded records
-- Inspect transformed columns and metadata.
-- ------------------------------------------------------------
SELECT *
FROM silver.customer_demographics
ORDER BY customer_code
LIMIT 10;

-- ------------------------------------------------------------
-- 4.4.6c - Customer code validation
-- Confirmed 18,484 total, non-null and unique; zero NAS prefixes.
-- ------------------------------------------------------------
SELECT
    COUNT(*) AS total_records,
    COUNT(customer_code) AS non_null_codes,
    COUNT(DISTINCT customer_code) AS unique_codes,

    COUNT(*) FILTER (
        WHERE customer_code LIKE 'NAS%'
    ) AS invalid_prefixes

FROM silver.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.6d - Birth date validation
-- Confirmed 18,468 non-null, 16 NULL, zero future dates.
-- ------------------------------------------------------------
SELECT
    COUNT(birth_date) AS non_null_birth_dates,

    COUNT(*) FILTER (
        WHERE birth_date IS NULL
    ) AS null_birth_dates,

    COUNT(*) FILTER (
        WHERE birth_date > CURRENT_DATE
    ) AS future_birth_dates

FROM silver.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.6e - Gender distribution
-- Confirmed Male 8,612; Female 8,396; Unknown 1,476.
-- ------------------------------------------------------------
SELECT
    gender,
    COUNT(*) AS total_records
FROM silver.customer_demographics
GROUP BY gender
ORDER BY total_records DESC;

-- ------------------------------------------------------------
-- 4.4.6f - Allowed gender values
-- Confirmed zero invalid rows. Cross-table validation belongs to Step 5.
-- ------------------------------------------------------------
SELECT *
FROM silver.customer_demographics
WHERE gender NOT IN ('Male', 'Female', 'Unknown')
   OR gender IS NULL;
