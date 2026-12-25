/*

Project: PostgreSQL Data Warehouse — Silver Layer
Step 5.4: Sales Integration Validation
Date: 2026-12-20
Scope: silver.crm_sales_transactions, silver.crm_customer_master,
       silver.crm_product_master.
Sales grain: (order_number, product_code), validated in Step 5.1.
Join keys: customer_id; product_code plus order_date validity interval.
All queries are read-only. 

*/

-- =====================================================================
-- Query 01 | 5.4.1 — Sales-to-customer mapping
-- User confirmed: 60398 total, 60398 matched, 18484 distinct customers, 0 unmatched.
-- =====================================================================
SELECT
    COUNT(*) AS total_sales_records,
    COUNT(c.customer_id) AS matched_sales_records,
    COUNT(DISTINCT s.customer_id) AS unique_sales_customers,
    COUNT(*) FILTER (
        WHERE c.customer_id IS NULL
    ) AS unmatched_sales_records
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_customer_master AS c
    ON s.customer_id = c.customer_id;

-- =====================================================================
-- Query 02 | 5.4.1 — Customer orphan and unused-customer checks
-- User confirmed: 0 orphan sales, 0 customers without sales.
-- =====================================================================
SELECT
    'Orphan Sales Records' AS validation_check,
    COUNT(*) AS total_records
FROM silver.crm_sales_transactions AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_customer_master AS c
    WHERE c.customer_id = s.customer_id
)

UNION ALL

SELECT
    'Customers Without Sales',
    COUNT(*)
FROM silver.crm_customer_master AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_sales_transactions AS s
    WHERE s.customer_id = c.customer_id
);

-- =====================================================================
-- Query 03 | 5.4.2 — Sales-to-product code matching
-- Observed: 60398 total, 60398 matched, 130 distinct sales product codes, 0 unmatched.
-- =====================================================================
WITH unique_products AS (
    SELECT DISTINCT product_code
    FROM silver.crm_product_master
)
SELECT
    COUNT(*) AS total_sales_records,
    COUNT(p.product_code) AS matched_sales_records,
    COUNT(DISTINCT s.product_code) AS unique_sales_products,
    COUNT(*) FILTER (
        WHERE p.product_code IS NULL
    ) AS unmatched_sales_records
FROM silver.crm_sales_transactions AS s
LEFT JOIN unique_products AS p
    ON s.product_code = p.product_code;

-- =====================================================================
-- Query 04 | 5.4.2 — Product orphan and unused-product checks
-- Observed: 0 orphan sales, 165 distinct product codes without sales.
-- =====================================================================
SELECT
    'Orphan Sales Records' AS validation_check,
    COUNT(*) AS total_records
FROM silver.crm_sales_transactions AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_product_master AS p
    WHERE p.product_code = s.product_code
)

UNION ALL

SELECT
    'Product Codes Without Sales',
    COUNT(DISTINCT p.product_code)
FROM silver.crm_product_master AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_sales_transactions AS s
    WHERE s.product_code = p.product_code
);

-- =====================================================================
-- Query 05 | 5.4.3 — Direct join fan-out investigation
-- Observed: 89818 joined rows, 60398 unique sales lines, 29420 additional rows.
-- =====================================================================
SELECT
    COUNT(*) AS total_joined_records,
    COUNT(DISTINCT (s.order_number, s.product_code))
        AS unique_sales_records,
    COUNT(*) -
    COUNT(DISTINCT (s.order_number, s.product_code))
        AS additional_records
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code;

-- =====================================================================
-- Query 06 | 5.4.3 — Temporal product version matching
-- Observed: 60398 joined, 41969 matched, 18429 unmatched, 19 missing order dates.
-- =====================================================================
SELECT
    COUNT(*) AS total_joined_records,
    COUNT(p.product_id) AS matched_sales_records,
    COUNT(*) FILTER (
        WHERE p.product_id IS NULL
    ) AS unmatched_sales_records,
    COUNT(*) FILTER (
        WHERE s.order_date IS NULL
    ) AS missing_order_dates
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code
    AND s.order_date >= p.product_start_date
    AND (
        s.order_date <= p.product_end_date
        OR p.product_end_date IS NULL
    );

-- =====================================================================
-- Query 07 | 5.4.3 — Root cause: sales before earliest product version
-- User confirmed expected count: 18410.
-- =====================================================================
WITH first_product_version AS (
    SELECT
        product_code,
        MIN(product_start_date) AS first_start_date
    FROM silver.crm_product_master
    GROUP BY product_code
)
SELECT
    COUNT(*) AS sales_before_product_start
FROM silver.crm_sales_transactions AS s
INNER JOIN first_product_version AS p
    ON s.product_code = p.product_code
WHERE s.order_date < p.first_start_date;

-- =====================================================================
-- Query 08 | 5.4.3 — Root cause scope and sales amount impact
-- Observed: 18410 lines, 119 product codes, 2010-12-29 to 2013-06-30, 8649691 sales amount.
-- =====================================================================
WITH first_product_version AS (
    SELECT
        product_code,
        MIN(product_start_date) AS first_start_date
    FROM silver.crm_product_master
    GROUP BY product_code
)
SELECT
    COUNT(*) AS affected_sales_records,
    COUNT(DISTINCT s.product_code) AS affected_products,
    MIN(s.order_date) AS earliest_affected_order_date,
    MAX(s.order_date) AS latest_affected_order_date,
    SUM(s.sales_amount) AS affected_sales_amount
FROM silver.crm_sales_transactions AS s
INNER JOIN first_product_version AS p
    ON s.product_code = p.product_code
WHERE s.order_date < p.first_start_date;

-- =====================================================================
-- Query 09 | 5.4.3 — Top 10 affected product codes
-- Observed: all top 10 first start dates 2013-07-01, latest affected date 2013-06-30. See report for result table.
-- =====================================================================
WITH first_product_version AS (
    SELECT
        product_code,
        MIN(product_start_date) AS first_start_date
    FROM silver.crm_product_master
    GROUP BY product_code
)
SELECT
    s.product_code,
    p.first_start_date,
    MIN(s.order_date) AS earliest_sales_date,
    MAX(s.order_date) AS latest_affected_date,
    COUNT(*) AS affected_records,
    SUM(s.sales_amount) AS affected_sales_amount
FROM silver.crm_sales_transactions AS s
INNER JOIN first_product_version AS p
    ON s.product_code = p.product_code
WHERE s.order_date < p.first_start_date
GROUP BY
    s.product_code,
    p.first_start_date
ORDER BY affected_records DESC
LIMIT 10;

-- =====================================================================
-- Query 10 | 5.4.4 — Multiple historical matches per sales line
-- User confirmed: 0 exception rows.
-- =====================================================================
SELECT
    s.order_number,
    s.product_code,
    COUNT(p.product_id) AS matched_versions
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code
    AND s.order_date >= p.product_start_date
    AND (
        s.order_date <= p.product_end_date
        OR p.product_end_date IS NULL
    )
GROUP BY
    s.order_number,
    s.product_code
HAVING COUNT(p.product_id) > 1;

-- =====================================================================
-- Query 11 | 5.4.4 — Combined join cardinality
-- User confirmed: 60398 joined, 60398 unique lines, 0 additional rows.
-- =====================================================================
WITH integrated_sales AS (
    SELECT
        s.order_number,
        s.product_code,
        c.customer_id,
        p.product_id
    FROM silver.crm_sales_transactions AS s
    LEFT JOIN silver.crm_customer_master AS c
        ON s.customer_id = c.customer_id
    LEFT JOIN silver.crm_product_master AS p
        ON s.product_code = p.product_code
        AND s.order_date >= p.product_start_date
        AND (
            s.order_date <= p.product_end_date
            OR p.product_end_date IS NULL
        )
)
SELECT
    COUNT(*) AS total_joined_records,
    COUNT(DISTINCT (order_number, product_code))
        AS unique_sales_records,
    COUNT(*) -
    COUNT(DISTINCT (order_number, product_code))
        AS additional_records
FROM integrated_sales;

-- =====================================================================
-- Query 12 | 5.4.5 — Integrated sales preview
-- Observed: 10 early sales lines (2010-12-29 to 2010-12-31), customer attributes populated, product version attributes NULL.
-- =====================================================================
SELECT
    s.order_number,
    s.customer_id,
    c.customer_code,
    c.first_name,
    c.last_name,
    s.product_code,
    p.product_id,
    p.product_name,
    s.order_date,
    p.product_start_date,
    p.product_end_date,
    s.sales_amount,
    s.quantity,
    s.unit_price
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_customer_master AS c
    ON s.customer_id = c.customer_id
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code
    AND s.order_date >= p.product_start_date
    AND (
        s.order_date <= p.product_end_date
        OR p.product_end_date IS NULL
    )
ORDER BY s.order_number, s.product_code
LIMIT 10;

-- =====================================================================
-- Query 13 | 5.4.5 — Record and business measure reconciliation
-- Observed: 60398/60398/0 records; 29356250/29356250/0 sales; 60423/60423/0 quantity.
-- =====================================================================
WITH original_sales AS (
    SELECT
        COUNT(*) AS total_records,
        SUM(sales_amount) AS total_sales,
        SUM(quantity) AS total_quantity
    FROM silver.crm_sales_transactions
),
integrated_sales AS (
    SELECT
        COUNT(*) AS total_records,
        SUM(s.sales_amount) AS total_sales,
        SUM(s.quantity) AS total_quantity
    FROM silver.crm_sales_transactions AS s
    LEFT JOIN silver.crm_customer_master AS c
        ON s.customer_id = c.customer_id
    LEFT JOIN silver.crm_product_master AS p
        ON s.product_code = p.product_code
        AND s.order_date >= p.product_start_date
        AND (
            s.order_date <= p.product_end_date
            OR p.product_end_date IS NULL
        )
)
SELECT
    o.total_records AS original_records,
    i.total_records AS integrated_records,
    o.total_records - i.total_records AS record_difference,

    o.total_sales AS original_sales_amount,
    i.total_sales AS integrated_sales_amount,
    o.total_sales - i.total_sales AS sales_difference,

    o.total_quantity AS original_quantity,
    i.total_quantity AS integrated_quantity,
    o.total_quantity - i.total_quantity AS quantity_difference
FROM original_sales AS o
CROSS JOIN integrated_sales AS i;

-- 5.4.6 — Final assessment: passed structural/reconciliation checks;
-- historical product mapping remains incomplete.
-- All 60398 sales lines, 29356250 sales amount and 60423 units preserved.
-- 18410 sales predate earliest known product version (119 product codes).
-- 19 sales have missing order date; separate unresolved mapping issue.
-- Provisional Option 4: retain sales with unresolved historical mapping;
-- do not backdate or substitute versions without supporting evidence.
-- Final resolution is pending Step 5.6. No transformations were modified.
