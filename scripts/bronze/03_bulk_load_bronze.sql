-- Purpose: First-time manual bulk loading into Bronze tables.
-- Load Type: COPY (append). Run only on empty Bronze tables.
-- Replace C:/path/to/project/datasets with your actual dataset directory.
-- PostgreSQL must have permission to read the CSV files.
-- For repeated full refreshes, use 04_load_bronze.sql instead.

-- 01. CRM Customer Master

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

-- 02. CRM Product Master

COPY bronze.crm_product_master
FROM 'C:/path/to/project/datasets/source_sales/product_master.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT *
FROM bronze.crm_product_master;

SELECT COUNT(*)
FROM bronze.crm_product_master;

-- 03. CRM Sales Transactions

COPY bronze.crm_sales_transactions
FROM 'C:/path/to/project/datasets/source_sales/sales_transactions.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
);

SELECT *
FROM bronze.crm_sales_transactions;

SELECT COUNT(*)
FROM bronze.crm_sales_transactions;

-- 04. Customer Demographics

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

-- 05. Customer Location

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

-- 06. Product Category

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

-- After each COPY, sample records and row counts can be checked.
