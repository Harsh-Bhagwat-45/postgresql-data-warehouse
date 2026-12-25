-- ============================================================
-- SILVER LAYER - STAGE 2
-- Cleaning and Transformation Rules
-- Table: bronze.crm_product_master
-- ============================================================
-- Purpose:
-- Investigate data-quality issues identified during Step 1 and
-- collect evidence for possible Silver-layer cleaning and
-- transformation rules.
--
-- Note:
-- This working file contains investigation queries only.
-- No Silver table was created and no cleaning/transformation
-- was applied during Step 2.
-- Findings, results, observations, and decisions are documented
-- separately in the cleaning_transformation_rules_actual.md file.
-- ============================================================

-- ============================================================
-- product_id — Investigation
-- ============================================================

-- Check non-NULL and distinct product_id counts
SELECT
    COUNT(product_id) AS product_id_non_null,
    COUNT(DISTINCT product_id) AS unique_product_ids
FROM bronze.crm_product_master;


-- ============================================================
-- product_code — Investigation
-- ============================================================

-- Check completeness and distinct product_code count
SELECT
    COUNT(product_code) AS product_code_non_null,
    COUNT(DISTINCT product_code) AS unique_product_codes
FROM bronze.crm_product_master;

-- Identify repeated product codes
SELECT
    product_code,
    COUNT(*) AS occurrence_count
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC, product_code;

-- Inspect one repeated product code
SELECT
    product_id,
    product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_code = 'CO-MF-FR-M94B-46'
ORDER BY product_start_date;

-- Compare repeated codes across attributes
SELECT
    product_code,
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_name) AS different_names,
    COUNT(DISTINCT product_line) AS different_product_lines,
    COUNT(DISTINCT product_cost) AS different_costs,
    COUNT(DISTINCT product_start_date) AS different_start_dates
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY product_code;


-- ============================================================
-- product_name — Investigation
-- ============================================================

-- Step 1 findings were reviewed. No further query was required:
-- product_name values are all non-NULL; repeated product codes
-- have consistent names; no leading/trailing whitespace found.


-- ============================================================
-- product_cost — Investigation
-- ============================================================

-- Inspect the two NULL product_cost records
SELECT
    product_id,
    product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_id IN (210, 211);

-- Check whether these product codes appear in other records
SELECT
    product_id,
    product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_code IN (
    'CO-RF-FR-R92B-58',
    'CO-RF-FR-R92R-58'
)
ORDER BY product_code, product_start_date;


-- ============================================================
-- product_line — Investigation
-- ============================================================

-- Review product_line distribution, including NULL
SELECT
    product_line,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_line
ORDER BY record_count DESC;

-- Inspect records with NULL product_line
SELECT
    product_id,
    product_code,
    product_name,
    product_cost,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_line IS NULL
ORDER BY product_id;

-- Compare original and trimmed lengths to investigate whitespace
SELECT
    product_line,
    LENGTH(product_line) AS original_length,
    LENGTH(TRIM(product_line)) AS trimmed_length,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
WHERE product_line IS NOT NULL
GROUP BY
    product_line,
    LENGTH(product_line),
    LENGTH(TRIM(product_line))
ORDER BY product_line;


-- ============================================================
-- product_start_date — Investigation
-- ============================================================

-- Review start-date distribution
SELECT
    product_start_date,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_start_date
ORDER BY product_start_date;

-- Check completeness, range, and distinct start dates
SELECT
    COUNT(product_start_date) AS non_null_start_dates,
    COUNT(DISTINCT product_start_date) AS unique_start_dates,
    MIN(product_start_date) AS minimum_start_date,
    MAX(product_start_date) AS maximum_start_date
FROM bronze.crm_product_master;


-- ============================================================
-- product_end_date — Investigation
-- ============================================================

-- Check completeness, range, and distinct end dates
SELECT
    COUNT(product_end_date) AS non_null_end_dates,
    COUNT(*) FILTER (WHERE product_end_date IS NULL) AS null_end_dates,
    COUNT(DISTINCT product_end_date) AS unique_end_dates,
    MIN(product_end_date) AS minimum_end_date,
    MAX(product_end_date) AS maximum_end_date
FROM bronze.crm_product_master;

-- Review end-date distribution
SELECT
    product_end_date,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_end_date
ORDER BY product_end_date NULLS LAST;

-- Identify records where end date is earlier than start date
SELECT
    product_id,
    product_code,
    product_name,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
  AND product_end_date < product_start_date
ORDER BY product_code, product_start_date;

-- Inspect start/end date combinations for non-NULL end dates
SELECT
    product_start_date,
    product_end_date,
    COUNT(*) AS total_records
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
GROUP BY
    product_start_date,
    product_end_date
ORDER BY
    product_start_date,
    product_end_date;

-- Inspect records with non-NULL end dates in product-code/date order
SELECT
    product_id,
    product_code,
    product_name,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
ORDER BY product_code, product_start_date
LIMIT 20;

-- ============================================================
-- End of Step 2 investigation working file
-- ============================================================
