/*
===============================================================================
Script: 01_create_gold_views.sql
Purpose: Create dimension and fact views in the Gold Layer.

Description:
    This script integrates cleaned Silver Layer data into a Star Schema
    consisting of two dimension views and one fact view.

    Views:
        1. gold.dim_customers
        2. gold.dim_products
        3. gold.fact_sales

    The Gold Layer provides analysis-ready data for SQL analytics
    and Power BI reporting.

===============================================================================
*/


-- =============================================================================
-- 1. Customer Dimension (gold.dim_customers)
-- Grain: One row per customer
-- =============================================================================

CREATE OR REPLACE VIEW gold.dim_customers AS
SELECT
    c.customer_id AS customer_key,
    c.customer_id,
    c.customer_code,
    c.first_name,
    c.last_name,
    l.country,
    c.marital_status,

    -- Prioritize valid CRM gender, followed by ERP gender.
    CASE
        WHEN c.gender IN ('Male', 'Female')
            THEN c.gender
        WHEN d.gender IN ('Male', 'Female')
            THEN d.gender
        ELSE 'Unknown'
    END AS gender,

    d.birth_date,
    c.customer_create_date
FROM silver.crm_customer_master AS c
LEFT JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code
LEFT JOIN silver.customer_location AS l
    ON c.customer_code = l.customer_code;


-- =============================================================================
-- 2. Product Dimension (gold.dim_products)
-- Grain: One row per product code
-- =============================================================================

CREATE OR REPLACE VIEW gold.dim_products AS
SELECT
    p.product_id AS product_key,
    p.product_id,
    p.product_code,
    p.product_name,
    p.category_code,
    c.category,
    c.subcategory,
    p.product_cost AS current_product_cost,
    p.product_line,
    c.maintenance_status,
    p.product_start_date
FROM silver.crm_product_master AS p
LEFT JOIN silver.product_category AS c
    ON p.category_code = c.product_code

-- Include only the latest product version.
WHERE p.product_end_date IS NULL;


-- =============================================================================
-- 3. Sales Fact (gold.fact_sales)
-- Grain: One row per sales transaction line
-- =============================================================================

CREATE OR REPLACE VIEW gold.fact_sales AS
SELECT
    s.order_number,
    p.product_key,
    c.customer_key,
    s.order_date,
    s.ship_date,
    s.due_date,
    s.sales_amount,
    s.quantity,
    s.unit_price
FROM silver.crm_sales_transactions AS s

-- Obtain dimension keys while preserving all sales transactions.
LEFT JOIN gold.dim_products AS p
    ON s.product_code = p.product_code
LEFT JOIN gold.dim_customers AS c
    ON s.customer_id = c.customer_id;