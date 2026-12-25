-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.crm_product_master
-- ============================================================
-- Purpose:
-- Explore structure, completeness, uniqueness, distributions,
-- and data-quality patterns in the product master.
--
-- Note:
-- This script contains the actual exploration queries used during
-- investigation. No cleaning/transformation rules are applied here.
-- ============================================================

-- Sample data

SELECT *
FROM bronze.crm_product_master
LIMIT 10;

-- Table structure
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_product_master'
ORDER BY ordinal_position;

-- Total records
SELECT COUNT(*) AS total_rows
FROM bronze.crm_product_master;

-- ============================================================
-- Exploring product_id and product_code
-- ============================================================

SELECT
    COUNT(product_id) AS product_id_not_null,
    COUNT(DISTINCT product_id) AS unique_product_ids,
    COUNT(product_code) AS product_code_not_null,
    COUNT(DISTINCT product_code) AS unique_product_codes
FROM bronze.crm_product_master;


SELECT
    product_code,
    COUNT(*) AS occurrence_count
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;

-- ============================================================
-- Exploring product_name 
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(product_name) AS product_name_not_null,
    COUNT(DISTINCT product_name) AS unique_product_names
FROM bronze.crm_product_master;

SELECT
    product_code,
    COUNT(DISTINCT product_name) AS different_product_names
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(DISTINCT product_name) > 1
ORDER BY different_product_names DESC;

SELECT *
FROM bronze.crm_product_master
WHERE product_name <> TRIM(product_name);

-- ============================================================
-- Exploring Product_cost
-- ============================================================

SELECT
    COUNT(product_cost) AS cost_not_null,
    MIN(product_cost) AS min_cost,
    MAX(product_cost) AS max_cost,
    AVG(product_cost) AS avg_cost
FROM bronze.crm_product_master;

SELECT *
FROM bronze.crm_product_master
WHERE product_cost IS NULL;

SELECT *
FROM bronze.crm_product_master
WHERE product_cost < 0;

-- ============================================================
-- Exploring product_line
-- ============================================================

SELECT
    product_line,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_line
ORDER BY record_count DESC;

SELECT *
FROM bronze.crm_product_master
WHERE product_line IS NULL;

SELECT
    product_line,
    LENGTH(product_line) AS original_length,
    LENGTH(TRIM(product_line)) AS trimmed_length
FROM bronze.crm_product_master
WHERE product_line IS NOT NULL
  AND product_line <> TRIM(product_line);

-- ============================================================
-- Exploring product_start_date
-- ============================================================

SELECT
    COUNT(product_start_date) AS start_date_not_null,
    COUNT(DISTINCT product_start_date) AS unique_start_dates,
    MIN(product_start_date) AS min_start_date,
    MAX(product_start_date) AS max_start_date
FROM bronze.crm_product_master;

SELECT
    product_start_date,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_start_date
ORDER BY product_start_date;

-- ============================================================
-- Exploring product_end_date
-- ============================================================

SELECT
    COUNT(product_end_date) AS end_date_not_null,
    COUNT(DISTINCT product_end_date) AS unique_end_dates,
    MIN(product_end_date) AS min_end_date,
    MAX(product_end_date) AS max_end_date
FROM bronze.crm_product_master;

SELECT *
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
  AND product_start_date > product_end_date;


SELECT
    product_code,
    product_name,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
ORDER BY product_code, product_start_date;

-- ============================================================
