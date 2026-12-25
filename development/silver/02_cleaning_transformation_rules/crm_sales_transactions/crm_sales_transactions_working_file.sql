-- ============================================================
-- SILVER LAYER - STAGE 2
-- Cleaning and Transformation Rules
-- Table: bronze.crm_sales_transactions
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
-- order_number — Investigation
-- ============================================================

-- Check completeness, distinct order numbers, and repeated appearances
SELECT
    COUNT(*) AS total_rows,
    COUNT(order_number) AS non_null_order_numbers,
    COUNT(DISTINCT order_number) AS unique_order_numbers,
    COUNT(order_number) - COUNT(DISTINCT order_number)
        AS duplicate_excess_count
FROM bronze.crm_sales_transactions;

-- Identify orders containing multiple transaction rows
SELECT
    order_number,
    COUNT(*) AS row_count
FROM bronze.crm_sales_transactions
GROUP BY order_number
HAVING COUNT(*) > 1
ORDER BY row_count DESC;

-- Check whether the same product code repeats within an order
SELECT
    order_number,
    product_code,
    COUNT(*) AS row_count
FROM bronze.crm_sales_transactions
GROUP BY
    order_number,
    product_code
HAVING COUNT(*) > 1
ORDER BY row_count DESC;

-- Check order-number length consistency
SELECT
    LENGTH(order_number) AS order_number_length,
    COUNT(*) AS occurrence_count
FROM bronze.crm_sales_transactions
GROUP BY LENGTH(order_number)
ORDER BY order_number_length;

-- Check order-number format: SO followed by five digits
SELECT
    COUNT(*) AS total_rows,
    COUNT(*) FILTER (
        WHERE order_number ~ '^SO[0-9]{5}$'
    ) AS matching_pattern,
    COUNT(*) FILTER (
        WHERE order_number !~ '^SO[0-9]{5}$'
    ) AS non_matching_pattern
FROM bronze.crm_sales_transactions;

-- Check leading/trailing whitespace
SELECT
    COUNT(*) AS total_rows,
    COUNT(*) FILTER (
        WHERE order_number <> TRIM(order_number)
    ) AS whitespace_records
FROM bronze.crm_sales_transactions;


-- ============================================================
-- product_code — Investigation
-- ============================================================

-- Check completeness and whitespace
SELECT
    COUNT(*) AS total_rows,
    COUNT(product_code) AS non_null_product_codes,
    COUNT(DISTINCT product_code) AS unique_product_codes,
    COUNT(*) FILTER (
        WHERE product_code <> TRIM(product_code)
    ) AS whitespace_records
FROM bronze.crm_sales_transactions;

-- Check code lengths
SELECT
    product_code,
    LENGTH(product_code) AS code_length
FROM bronze.crm_sales_transactions
GROUP BY product_code
ORDER BY code_length, product_code;

-- Check number of hyphens in each distinct code
SELECT
    product_code,
    LENGTH(product_code) AS code_length,
    LENGTH(product_code) - LENGTH(REPLACE(product_code, '-', ''))
        AS hyphen_count
FROM bronze.crm_sales_transactions
GROUP BY product_code
ORDER BY hyphen_count, product_code;

-- Check whether each sales product code maps to one distinct
-- Product Master product_code using suffix matching
SELECT
    s.product_code AS sales_product_code,
    COUNT(DISTINCT p.product_code) AS matching_master_codes
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code
GROUP BY s.product_code
ORDER BY matching_master_codes DESC;

-- Check whether any sales product code maps to multiple product names
SELECT
    s.product_code AS sales_product_code,
    COUNT(DISTINCT p.product_name) AS matching_product_names
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code
GROUP BY s.product_code
HAVING COUNT(DISTINCT p.product_name) > 1
ORDER BY matching_product_names DESC;

-- Inspect sales code, matched master code, and extracted master suffix
SELECT
    s.product_code AS sales_product_code,
    p.product_code AS master_product_code,
    SUBSTRING(p.product_code FROM 7) AS master_suffix
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code
ORDER BY s.product_code;

-- Validate the suffix extraction against sales product codes
SELECT
    COUNT(*) AS total_mappings,
    COUNT(*) FILTER (
        WHERE SUBSTRING(p.product_code FROM 7) = s.product_code
    ) AS suffix_matches,
    COUNT(*) FILTER (
        WHERE SUBSTRING(p.product_code FROM 7) <> s.product_code
    ) AS suffix_mismatches
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code;


-- ============================================================
-- customer_id — Investigation
-- ============================================================

-- Review Step 1 completeness and distinct-customer findings.
-- All 60,398 sales records had non-NULL customer_id values and
-- 18,484 distinct customer IDs were observed.

-- Check customer-master matching at distinct customer level.
-- EXISTS avoids multiplying Sales rows when the Customer Master
-- contains repeated customer_id values.
SELECT
    COUNT(DISTINCT s.customer_id) AS distinct_sales_customers,
    COUNT(DISTINCT s.customer_id) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM bronze.crm_customer_master c
            WHERE c.customer_id = s.customer_id
        )
    ) AS matched_customers
FROM bronze.crm_sales_transactions s;

-- Identify repeated customer IDs in Customer Master that can
-- multiply rows in a direct JOIN
SELECT
    customer_id,
    COUNT(*) AS customer_master_records
FROM bronze.crm_customer_master
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY customer_master_records DESC;

-- Check customer ID digit length
SELECT
    LENGTH(customer_id::TEXT) AS id_length,
    COUNT(DISTINCT customer_id) AS distinct_customers
FROM bronze.crm_sales_transactions
GROUP BY LENGTH(customer_id::TEXT)
ORDER BY id_length;


-- ============================================================
-- order_date — Investigation
-- ============================================================

-- Inspect records containing the zero placeholder
SELECT
    order_number,
    product_code,
    order_date,
    ship_date,
    due_date
FROM bronze.crm_sales_transactions
WHERE order_date = 0
ORDER BY order_number;

-- Check whether ship_date and due_date are populated for
-- records with order_date = 0
SELECT
    COUNT(*) AS invalid_order_date_records,
    COUNT(*) FILTER (
        WHERE ship_date IS NOT NULL
    ) AS ship_date_populated,
    COUNT(*) FILTER (
        WHERE due_date IS NOT NULL
    ) AS due_date_populated
FROM bronze.crm_sales_transactions
WHERE order_date = 0;

-- Check valid order dates that occur after ship dates
SELECT *
FROM bronze.crm_sales_transactions
WHERE order_date <> 0
  AND order_date > ship_date;

-- Review Step 1 profiling:
-- Non-NULL order_date values: 60,398
-- Distinct order_date values: 1,127
-- Minimum value: 0
-- Maximum value: 20140128
-- Zero placeholder records: 17


-- ============================================================
-- ship_date — Investigation
-- ============================================================

-- Review Step 1 profiling:
-- Non-NULL ship_date values: 60,398
-- Distinct ship_date values: 1,124
-- Minimum value: 20110105
-- Maximum value: 20140204
-- Zero values: 0

-- Check ship dates occurring after due dates
SELECT *
FROM bronze.crm_sales_transactions
WHERE ship_date > due_date;


-- ============================================================
-- due_date — Investigation
-- ============================================================

-- Review Step 1 profiling:
-- Non-NULL due_date values: 60,398
-- Distinct due_date values: 1,124
-- Minimum value: 20110110
-- Maximum value: 20140209

-- Observed date sequence:
-- order_date <= ship_date <= due_date
-- (order_date = 0 placeholder records excluded from order-date
-- sequence validation)


-- ============================================================
-- sales_amount — Investigation
-- ============================================================

-- Review exceptions to the amount/quantity/price business rule
-- and values that are NULL, zero, or negative
SELECT
    order_number,
    product_code,
    sales_amount,
    quantity,
    unit_price
FROM bronze.crm_sales_transactions
WHERE sales_amount <> quantity * unit_price
   OR sales_amount <= 0
   OR quantity <= 0
   OR unit_price <= 0
   OR sales_amount IS NULL
   OR quantity IS NULL
   OR unit_price IS NULL
ORDER BY sales_amount, quantity, unit_price;

-- Check records where both sales_amount and unit_price are NULL
SELECT
    order_number,
    product_code,
    sales_amount,
    quantity,
    unit_price
FROM bronze.crm_sales_transactions
WHERE sales_amount IS NULL
  AND unit_price IS NULL;


-- ============================================================
-- quantity — Investigation
-- ============================================================

-- Check for zero or NULL quantities
SELECT
    order_number,
    product_code,
    sales_amount,
    quantity,
    unit_price
FROM bronze.crm_sales_transactions
WHERE quantity = 0
   OR quantity IS NULL;

-- Step 1 findings:
-- Quantity is non-NULL in all 60,398 records.
-- Six distinct quantity values were observed, ranging from 1 to 10.
-- No negative quantity values were observed.


-- ============================================================
-- unit_price — Investigation
-- ============================================================

-- Unit-price exceptions are reviewed together with sales_amount
-- and quantity in the sales_amount investigation query above.
-- Step 1 findings:
-- 7 NULL unit_price values and 5 negative values were observed.
-- No zero unit_price values were observed in Step 1.


-- ============================================================
-- End of Step 2 investigation working file
-- ============================================================
