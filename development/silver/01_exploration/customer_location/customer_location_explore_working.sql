-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.customer_location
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
FROM bronze.customer_location
LIMIT 10;

-- Table structure
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'customer_location'
ORDER BY ordinal_position;

-- Total records
SELECT COUNT(*)
FROM bronze.customer_location;

-- ============================================================
-- Exploring customer_code
-- ============================================================

SELECT
    COUNT(customer_code) AS NOT_NULL_customer_code,
    COUNT(DISTINCT customer_code) AS unique_customer_code
FROM bronze.customer_location;

SELECT
    LEFT(customer_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.customer_location
GROUP BY LEFT(customer_code, 2)
ORDER BY record_count DESC;

SELECT
    LENGTH(customer_code) AS code_length,
    COUNT(*) AS record_count
FROM bronze.customer_location
GROUP BY LENGTH(customer_code)
ORDER BY record_count DESC;

-- ============================================================
-- Exploring country
-- ============================================================

SELECT
    COUNT(country) AS not_null_country,
    COUNT(DISTINCT country) AS unique_country
FROM bronze.customer_location;

SELECT
    country,
    COUNT(*) AS occurance_count
FROM bronze.customer_location
GROUP BY country
ORDER BY occurance_count DESC;

SELECT
    customer_code,
    country
FROM bronze.customer_location
WHERE country IS NULL;

SELECT
    country,
    COUNT(*) AS occurance_count,
    LENGTH(country) AS orignal_country_lenth,
    LENGTH(TRIM(country)) AS clean_country_length
FROM bronze.customer_location
GROUP BY country
ORDER BY occurance_count DESC;

-- ============================================================
-- customer_code relationship with customer_master
-- ============================================================

SELECT
    COUNT(*) AS Total_customer_code_records,
    COUNT(c.customer_code) AS matched_customers,
    COUNT(*) - COUNT(c.customer_code) AS unmatched_customers
FROM bronze.customer_location AS d
LEFT JOIN bronze.crm_customer_master AS c
    ON d.customer_code = c.customer_code;

SELECT
    LEFT(customer_code, 2) AS code_prefix,
    LENGTH(customer_code) AS code_length,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY
    LEFT(customer_code, 2),
    LENGTH(customer_code)
ORDER BY record_count DESC;

-- ============================================================