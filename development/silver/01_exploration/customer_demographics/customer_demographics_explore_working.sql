-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.customer_demographics
-- ============================================================
-- Purpose:
-- Explore structure, completeness, uniqueness, distributions,
-- and relationship with bronze.crm_customer_master.
--
-- Note:
-- This script contains the actual exploration queries used during
-- investigation. No cleaning/transformation rules are applied here.
-- ============================================================

-- Sample data
SELECT *
FROM bronze.customer_demographics
LIMIT 10;

-- Table structure
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'customer_demographics'
ORDER BY ordinal_position;

-- Total records
SELECT COUNT(*) AS total_rows
FROM bronze.customer_demographics;

-- ============================================================
-- Exploring customer_code
-- ============================================================

SELECT
    COUNT(customer_code) AS customer_code_not_null,
    COUNT(DISTINCT customer_code) AS unique_customer_codes
FROM bronze.customer_demographics;

SELECT
    LEFT(customer_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.customer_demographics
GROUP BY LEFT(customer_code, 2)
ORDER BY record_count DESC;

SELECT
    LENGTH(customer_code) AS code_length,
    COUNT(*) AS record_count
FROM bronze.customer_demographics
GROUP BY LENGTH(customer_code)
ORDER BY code_length;

-- ============================================================
-- Exploring birth_date
-- ============================================================

SELECT
    COUNT(birth_date) AS birth_date_not_null,
    COUNT(*) - COUNT(birth_date) AS birth_date_null,
    MIN(birth_date) AS earliest_birth_date,
    MAX(birth_date) AS latest_birth_date
FROM bronze.customer_demographics;

SELECT
    COUNT(*) AS future_birth_dates
FROM bronze.customer_demographics
WHERE birth_date > CURRENT_DATE;

SELECT
    customer_code,
    birth_date,
    gender
FROM bronze.customer_demographics
WHERE birth_date > CURRENT_DATE
ORDER BY birth_date;

-- ============================================================
-- Exploring gender
-- ============================================================

SELECT
    COUNT(gender) AS gender_not_null,
    COUNT(*) - COUNT(gender) AS gender_null,
    COUNT(DISTINCT gender) AS unique_gender_values
FROM bronze.customer_demographics;

SELECT
    gender,
    COUNT(*) AS record_count
FROM bronze.customer_demographics
GROUP BY gender
ORDER BY record_count DESC;

SELECT
    '[' || gender || ']' AS gender_visible,
    LENGTH(gender) AS gender_length,
    LENGTH(TRIM(gender)) AS trimmed_length,
    COUNT(*) AS record_count
FROM bronze.customer_demographics
WHERE gender IS NOT NULL
GROUP BY gender
ORDER BY record_count DESC;

-- ============================================================
-- customer_code relationship with customer_master
-- ============================================================

SELECT
    COUNT(*) AS total_demographic_records,
    COUNT(c.customer_code) AS matched_customers,
    COUNT(*) - COUNT(c.customer_code) AS unmatched_customers
FROM bronze.customer_demographics d
LEFT JOIN bronze.crm_customer_master c
    ON d.customer_code = c.customer_code;

SELECT
    COUNT(DISTINCT d.customer_code) AS demographic_customer_codes,
    COUNT(DISTINCT c.customer_code) AS matched_customer_codes
FROM bronze.customer_demographics d
INNER JOIN bronze.crm_customer_master c
    ON d.customer_code = c.customer_code;

SELECT
    LEFT(customer_code, 2) AS code_prefix,
    LENGTH(customer_code) AS code_length,
    COUNT(*) AS record_count
FROM bronze.customer_demographics
WHERE customer_code NOT IN (
    SELECT customer_code
    FROM bronze.crm_customer_master
)
GROUP BY
    LEFT(customer_code, 2),
    LENGTH(customer_code)
ORDER BY record_count DESC;

-- ============================================================