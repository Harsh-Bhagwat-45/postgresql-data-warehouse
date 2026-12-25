-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.crm_sales_transactions
-- ============================================================
-- Purpose:
-- Explore structure, completeness, uniqueness, distributions,
-- data-quality patterns, and relationships with master tables.
--
-- Note:
-- This script contains the actual exploration queries used during
-- investigation. No cleaning/transformation rules are applied here.
-- ============================================================

-- Sample data 
SELECT *
FROM bronze.crm_sales_transactions 
LIMIT 10 ;

-- Table structure 
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_sales_transactions'
ORDER BY ordinal_position;

-- Total records
SELECT COUNT(*) AS total_rows
FROM bronze.crm_sales_transactions;

-- ============================================================
-- Exploring order_number
-- ============================================================

SELECT
    COUNT (order_number) AS order_number_not_null,
	COUNT (order_number) AS unique_order_number ,
    COUNT (product_code) AS product_code_not_null,
    COUNT (DISTINCT product_code) AS unique_product_codes
FROM bronze.crm_sales_transactions ;
 
SELECT
    product_code,
    COUNT(*) AS occurrence_count
FROM bronze.crm_sales_transactions
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;

SELECT
    product_code,
    COUNT(DISTINCT order_number) AS unique_orders
FROM bronze.crm_sales_transactions
GROUP BY product_code
ORDER BY unique_orders DESC;

-- ============================================================
-- Exploring customer_id
-- ============================================================

SELECT 
      COUNT (customer_id) AS customer_id_not_null,
	  COUNT (DISTINCT customer_id) AS unique_customer_ids
FROM bronze.crm_sales_transactions;

SELECT
    customer_id,
    COUNT(*) AS transaction_count
FROM bronze.crm_sales_transactions
GROUP BY customer_id
ORDER BY transaction_count DESC;

SELECT
    customer_id,
    order_number,
    COUNT(*) AS row_count
FROM bronze.crm_sales_transactions
GROUP BY customer_id, order_number
HAVING COUNT(*) > 1
ORDER BY row_count DESC;

-- ============================================================
-- Exploring order_date
-- ============================================================

SELECT
    COUNT(order_date) AS order_date_not_null,
    COUNT(DISTINCT order_date) AS unique_order_dates,
    MIN(order_date) AS min_order_date,
    MAX (order_date) AS max_order_date
FROM bronze.crm_sales_transactions ;

SELECT * 
FROM bronze.crm_sales_transactions 
WHERE order_date = 0 ;

SELECT
    order_number,
    customer_id,
    order_date,
    ship_date,
    due_date
FROM bronze.crm_sales_transactions
WHERE order_date = 0
ORDER BY order_number;

-- ============================================================
-- Exploring ship_date
-- ============================================================

SELECT
    COUNT(ship_date) AS ship_date_not_null,
    COUNT(DISTINCT ship_date) AS unique_ship_dates,
    MIN(ship_date) AS min_ship_date,
    MAX (ship_date) AS max_ship_date
FROM bronze.crm_sales_transactions ;


SELECT *
FROM bronze.crm_sales_transactions
WHERE order_date <> 0
  AND order_date > ship_date;


SELECT *
FROM bronze.crm_sales_transactions
WHERE ship_date > due_date;

-- ============================================================
-- Exploring due_date
-- ============================================================

SELECT
    COUNT(due_date) AS due_date_not_null,
    COUNT(DISTINCT due_date) AS unique_due_dates,
    MIN(due_date) AS min_due_date,
    MAX (due_date) AS max_due_date
FROM bronze.crm_sales_transactions ;

SELECT *
FROM bronze.crm_sales_transactions
WHERE due_date > ship_date;

-- ============================================================
-- Exploring sales_amount
-- ============================================================

SELECT 
      COUNT (sales_amount) AS sales_amount_not_null,
	  COUNT (DISTINCT sales_amount) AS unique_sales_amount,
	  MIN (sales_amount) AS min_sales_amount,
	  MAX (sales_amount) AS max_sales_amount
FROM bronze.crm_sales_transactions ;	  

SELECT *
FROM bronze.crm_sales_transactions
WHERE sales_amount < 0;

SELECT *
FROM bronze.crm_sales_transactions
WHERE sales_amount IS NULL ;


SELECT
    order_number,
    product_code,
    quantity,
    unit_price,
    quantity * unit_price AS calculated_sales_amount
FROM bronze.crm_sales_transactions
WHERE sales_amount IS NULL;

-- ============================================================
-- Exploring quantity
-- ============================================================

SELECT 
      COUNT (quantity) AS quantity_not_null,
	  COUNT (DISTINCT quantity) AS unique_quantity,
	  MIN (quantity) AS min_quantity,
	  MAX (quantity) AS max_quantity
FROM bronze.crm_sales_transactions ;	  

SELECT 
      quantity,
	  count(*)  AS occurance_count
FROM bronze.crm_sales_transactions 
GROUP BY quantity
ORDER BY quantity ASC;		  

SELECT
    order_number,
    product_code,
    quantity,
    unit_price,
    sales_amount,
    quantity * unit_price AS calculated_sales_amount
FROM bronze.crm_sales_transactions
WHERE sales_amount <> quantity * unit_price;

-- ============================================================
-- Exploring unit_price
-- ============================================================

SELECT 
      COUNT (unit_price) AS unit_price_not_null,
	  COUNT (DISTINCT unit_price) AS unit_price_quantity,
	  MIN (unit_price) AS min_unit_price,
	  MAX (unit_price) AS max_unit_price
FROM bronze.crm_sales_transactions ;	  

SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price < 0;

SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price = 0;

SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price IS NULL;

SELECT
    order_number,
    product_code,
    quantity,
    sales_amount,
    sales_amount / quantity AS calculated_unit_price
FROM bronze.crm_sales_transactions
WHERE unit_price IS NULL;

-- ============================================================
-- Customer Relationship with Customer Master
-- ============================================================

SELECT
    s.customer_id
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_customer_master c
    ON s.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- ============================================================
-- Product Code Relationship with Product Master
-- ============================================================

SELECT 
    s.product_code
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_product_master p
    ON s.product_code = p.product_code
WHERE p.product_code IS NULL;


SELECT
    COUNT(DISTINCT s.product_code) AS unmatched_product_codes
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_product_master p
    ON s.product_code = p.product_code
WHERE p.product_code IS NULL;


SELECT DISTINCT
    s.product_code
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_product_master p
    ON s.product_code = p.product_code
WHERE p.product_code IS NULL
LIMIT 20;


SELECT *
FROM bronze.crm_product_master
WHERE product_code LIKE '%BC-M005%';


SELECT DISTINCT
    s.product_code AS sales_product_code,
    p.product_code AS master_product_code
FROM bronze.crm_sales_transactions s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code
LIMIT 20;


SELECT
    COUNT(DISTINCT s.product_code) AS total_sales_product_codes,
    COUNT(DISTINCT CASE
        WHEN p.product_code IS NOT NULL
        THEN s.product_code
    END) AS matched_product_codes
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
LEFT JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code;
    
-- ============================================================