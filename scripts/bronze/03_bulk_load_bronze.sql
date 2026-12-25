-- Before execution: replace C:/path/to/project/datasets with your actual dataset directory.
-- PostgreSQL server must have read access to these CSV files.

-- Build Bronze Layer  
-- load data in Bronze Table 
-- WE not use normal insert , instead we use Bulk Insert 
-- 1)
COPY bronze.crm_customer_master
FROM 'C:/path/to/project/datasets/source_sales/customer_master.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT *
FROM bronze.crm_customer_master
LIMIT 10;

SELECT COUNT(*)
FROM bronze.crm_customer_master;
-- 2)
COPY bronze.crm_product_master
FROM 'C:/path/to/project/datasets/source_sales/product_master.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT *
FROM  bronze.crm_product_master ;

SELECT COUNT(*)
FROM bronze.crm_product_master ; 
-- 3)
COPY bronze.crm_sales_transactions
FROM 'C:/path/to/project/datasets/source_sales/sales_transactions.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT * 
FROM bronze.crm_sales_transactions  ;

SELECT COUNT(*)
FROM bronze.crm_sales_transactions; 
-- 4)
COPY bronze.customer_demographics
FROM 'C:/path/to/project/datasets/source_operations/customer_demographics.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT * 
FROM bronze.customer_demographics;

SELECT COUNT(*)
FROM bronze.customer_demographics; 
-- 5)
COPY bronze.customer_location
FROM 'C:/path/to/project/datasets/source_operations/customer_location.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT * 
FROM bronze.customer_location;

SELECT COUNT(*)
FROM bronze.customer_location; 
-- 6)
COPY bronze.product_category
FROM 'C:/path/to/project/datasets/source_operations/product_category.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT * 
FROM bronze.product_category;

SELECT COUNT(*)
FROM bronze.product_category; 

-- Work Done
-- Loaded 6 CSV files into Bronze tables using COPY.
-- Checked sample records and row counts after loading.