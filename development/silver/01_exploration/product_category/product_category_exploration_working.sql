-- ============================================================
-- SILVER LAYER - STAGE 1
-- Explore & Understand Data
-- Table: bronze.product_category
-- ============================================================
-- Purpose:
-- Explore structure, completeness, uniqueness, distributions,
-- and relationship with bronze.crm_product_master.
--
-- Note:
-- This script contains the actual exploration queries used during
-- investigation. No cleaning/transformation rules are applied here.
-- ============================================================

-- sample data 
SELECT * 
FROM bronze.product_category;

-- Table structure 
SELECT 
      column_name,
	  Data_type
FROM information_schema.columns 
WHERE table_schema = 'bronze'
AND table_name = 'product_category'
ORDER BY ordinal_position ;

--Total_Records

SELECT 
count(*) AS Total_records 
FROM bronze.product_category;

-- ============================================================
-- Exploring product_code 
-- ============================================================

SELECT
     COUNT (product_code) AS not_null_product_code ,
	 COUNT (DISTINCT product_code) AS unique_product_code 
FROM bronze.product_category ;


SELECT
    LEFT(product_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.product_category 
GROUP BY LEFT(product_code, 2)
ORDER BY record_count DESC;

SELECT
    LENGTH(product_code) AS code_Length,
    COUNT(*) AS record_count
FROM bronze.product_category 
GROUP BY LENGTH(product_code) 
ORDER BY record_count DESC;

-- ============================================================
-- Exploring category 
-- ============================================================

SELECT
      COUNT (category) AS not_null_category,
	  COUNT (DISTINCT category) AS Unique_category
FROM bronze.product_category ;


SELECT
       category ,
	   COUNT(*) AS occurance_count
FROM bronze.product_category 
GROUP BY 
        category 
ORDER BY occurance_count desc ;

-- ============================================================
-- Exploring Subcategory
-- ============================================================

SELECT
      COUNT (subcategory) AS not_null_subcategory,
	  COUNT (DISTINCT subcategory) AS Unique_subcategory
FROM bronze.product_category ;

SELECT subcategory 
FROM  bronze.product_category ; 

-- ============================================================
-- Exploring Maintenance_status
-- ============================================================

SELECT 
      COUNT (maintenance_status) AS not_null_maintenance_status,
	  COUNT (DISTINCT maintenance_status) AS unique_maintenance_status
FROM bronze.product_category;


SELECT 
      maintenance_status, 
	  COUNT(*) AS occurance_count
FROM bronze.product_category 
GROUP BY 
        maintenance_status 
ORDER BY occurance_count DESC ;

-- ============================================================
-- product_code relationship with crm_product_master
-- ============================================================

SELECT * 
FROM bronze.crm_product_master ;


SELECT 
       COUNT (*) AS total_records_product_code,
       COUNT(s.product_code) AS matched_product_code,
	   COUNT (*) - COUNT (s.product_code)  AS unmatched_product_code
FROM bronze.product_category AS p
LEFT JOIN bronze.crm_product_master AS s
ON p.product_code = s.product_code ;


SELECT
    LEFT(product_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY LEFT(product_code, 2)
ORDER BY record_count DESC;


SELECT
     LEFT(product_code, 2) AS code_prefix,
     LENGTH(product_code) AS code_Length,
     COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY   LEFT(product_code, 2),
LENGTH(product_code) 
ORDER BY record_count DESC ;


SELECT
    p.product_code AS category_code
FROM bronze.product_category AS p
ORDER BY p.product_code;


SELECT
    s.product_code AS master_product_code
FROM bronze.crm_product_master AS s
ORDER BY s.product_code
LIMIT 50;


SELECT
    p.product_code AS category_code,
    s.product_code AS master_product_code
FROM bronze.product_category AS p
JOIN bronze.crm_product_master AS s
    ON s.product_code LIKE '%' || p.product_code || '%'
LIMIT 20;


SELECT
    p.product_code AS category_code,
    COUNT(s.product_code) AS product_count
FROM bronze.product_category AS p
LEFT JOIN bronze.crm_product_master AS s
    ON REPLACE(p.product_code, '_', '-') =
       LEFT(s.product_code, 5)
GROUP BY p.product_code
ORDER BY product_count DESC;


WITH product_mapping AS (
    SELECT
        p.product_code AS category_code,
        COUNT(s.product_code) AS product_count
    FROM bronze.product_category AS p
    LEFT JOIN bronze.crm_product_master AS s
        ON REPLACE(p.product_code, '_', '-') = LEFT(s.product_code, 5)
    GROUP BY p.product_code
)
SELECT
    COUNT(*) AS total_category_codes,
    COUNT(*) FILTER (WHERE product_count > 0) AS matched_category_codes,
    COUNT(*) FILTER (WHERE product_count = 0) AS unmatched_category_codes,
    ROUND(
        COUNT(*) FILTER (WHERE product_count > 0) * 100.0
        / COUNT(*),
        2
    ) AS match_percentage
FROM product_mapping ;

-- ============================================================