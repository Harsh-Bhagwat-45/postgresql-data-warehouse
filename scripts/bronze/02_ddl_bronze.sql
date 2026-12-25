-- Build Bronze Layer
-- Object Type = TABLE
-- Load Type = FULL LOAD (TRUNCATE & INSERT)

-- CRM Customer Master
DROP TABLE IF EXISTS bronze.crm_customer_master;

CREATE TABLE bronze.crm_customer_master (
    customer_id          INT,
    customer_code        VARCHAR(50),
    first_name           VARCHAR(50),
    last_name            VARCHAR(50),
    marital_status       VARCHAR(50),
    gender               VARCHAR(50),
    customer_create_date DATE
);

-- CRM Product Master
DROP TABLE IF EXISTS bronze.crm_product_master;

CREATE TABLE bronze.crm_product_master (
    product_id          INT,
    product_code        VARCHAR(50),
    product_name        VARCHAR(50),
    product_cost        INT,
    product_line        VARCHAR(50),
    product_start_date  DATE,
    product_end_date    DATE
);

-- CRM Sales Transactions
DROP TABLE IF EXISTS bronze.crm_sales_transactions;

CREATE TABLE bronze.crm_sales_transactions (
    order_number  VARCHAR(50),
    product_code  VARCHAR(50),
    customer_id   INT,
    order_date    INT,
    ship_date     INT,
    due_date      INT,
    sales_amount  INT,
    quantity      INT,
    unit_price    INT
);

-- Customer Location
DROP TABLE IF EXISTS bronze.customer_location;

CREATE TABLE bronze.customer_location (
    customer_code VARCHAR(50),
    country       VARCHAR(50)
);

-- Customer Demographics
DROP TABLE IF EXISTS bronze.customer_demographics;

CREATE TABLE bronze.customer_demographics (
    customer_code VARCHAR(50),
    birth_date    DATE,
    gender        VARCHAR(50)
);

-- Product Category
DROP TABLE IF EXISTS bronze.product_category;

CREATE TABLE bronze.product_category (
    product_code        VARCHAR(50),
    category            VARCHAR(50),
    subcategory         VARCHAR(50),
    maintenance_status  VARCHAR(50)
);