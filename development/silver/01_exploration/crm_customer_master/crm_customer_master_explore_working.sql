-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.crm_customer_master
-- ============================================================
-- Purpose:
-- Explore structure, completeness, uniqueness, distributions,
-- and data-quality patterns in the customer master.
--
-- Note:
-- This script contains the actual exploration queries used during
-- investigation. No cleaning/transformation rules are applied here.
-- ============================================================

-- sample data
SELECT *
FROM bronze.crm_customer_master
LIMIT 10;

-- Table structure
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_customer_master'
ORDER BY ordinal_position;

-- Total records
SELECT COUNT(*) AS total_rows
FROM bronze.crm_customer_master;

-- ============================================================
-- Exploring customer_id and customer_code
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(customer_id) AS customer_id_not_null,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    COUNT(customer_code) AS customer_code_not_null,
    COUNT(DISTINCT customer_code) AS unique_customer_codes
FROM bronze.crm_customer_master;

-- ============================================================
-- Exploring customer_id
-- ============================================================

SELECT
    customer_id,
    COUNT(*) AS occurrence_count
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;

SELECT *
FROM bronze.crm_customer_master
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483)
ORDER BY customer_id;

SELECT *
FROM bronze.crm_customer_master
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483)
ORDER BY customer_id, customer_create_date;

SELECT *
FROM bronze.crm_customer_master
WHERE customer_id IS NULL;

-- ============================================================
-- Exploring customer_code
-- ============================================================

SELECT
    LEFT(customer_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
WHERE customer_code IS NOT NULL
GROUP BY LEFT(customer_code, 2)
ORDER BY record_count DESC;

-- ============================================================
-- Exploring First and last name
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(first_name) AS first_name_not_null,
    COUNT(last_name) AS last_name_not_null
FROM bronze.crm_customer_master;

SELECT *
FROM bronze.crm_customer_master
WHERE first_name IS NULL
   OR last_name IS NULL;

SELECT *
FROM bronze.crm_customer_master
WHERE first_name <> TRIM(first_name)
   OR last_name <> TRIM(last_name);

SELECT
    customer_id,
    first_name,
    LENGTH(first_name) AS first_name_length,
    LENGTH(TRIM(first_name)) AS trimmed_first_name_length,
    last_name,
    LENGTH(last_name) AS last_name_length,
    LENGTH(TRIM(last_name)) AS trimmed_last_name_length
FROM bronze.crm_customer_master
WHERE first_name <> TRIM(first_name)
   OR last_name <> TRIM(last_name);

-- ============================================================
-- Exploring Marital_status
-- ============================================================

SELECT
    marital_status,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY marital_status
ORDER BY record_count DESC;

SELECT *
FROM bronze.crm_customer_master
WHERE marital_status IS NULL;

-- ============================================================
-- Exploring gender
-- ============================================================

SELECT
    gender,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY gender
ORDER BY record_count DESC;

SELECT *
FROM bronze.crm_customer_master
WHERE gender IS NULL;

-- ============================================================
-- Exploring customer_create_date
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(customer_create_date) AS date_not_null,
    COUNT(DISTINCT customer_create_date) AS unique_dates,
    MIN(customer_create_date) AS min_date,
    MAX(customer_create_date) AS max_date
FROM bronze.crm_customer_master;

SELECT
    customer_id,
    COUNT(*) AS record_count,
    MIN(customer_create_date) AS first_date,
    MAX(customer_create_date) AS latest_date
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY customer_id;

SELECT
    customer_id,
    customer_create_date,
    first_name,
    last_name,
    marital_status,
    gender
FROM bronze.crm_customer_master
WHERE customer_id IN (29433, 29449, 29466, 29473, 29483)
ORDER BY customer_id, customer_create_date;

-- ============================================================
