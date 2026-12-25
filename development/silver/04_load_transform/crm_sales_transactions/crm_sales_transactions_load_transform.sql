-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- Step 4.3 - CRM Sales Transactions
-- Source: bronze.crm_sales_transactions
-- Target: silver.crm_sales_transactions
-- Status: Completed (user-confirmed results)
-- First-time empty target only. Repeated INSERT can silently duplicate rows. Refresh reserved for Step 6.
-- ============================================================

-- ------------------------------------------------------------
-- 4.3.6 Load into Silver | 60,398 rows; metadata default.
-- ------------------------------------------------------------

INSERT INTO silver.crm_sales_transactions (
    order_number,
    product_code,
    customer_id,
    order_date,
    ship_date,
    due_date,
    sales_amount,
    quantity,
    unit_price
)

WITH cleaned_transactions AS (
    SELECT
        order_number,
        product_code,
        customer_id,

        CASE
            WHEN order_date = 0
                OR LENGTH(order_date::TEXT) <> 8
                OR NOT pg_input_is_valid(order_date::TEXT, 'date')
            THEN NULL
            ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
        END AS order_date,

        CASE
            WHEN ship_date = 0
                OR LENGTH(ship_date::TEXT) <> 8
                OR NOT pg_input_is_valid(ship_date::TEXT, 'date')
            THEN NULL
            ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
        END AS ship_date,

        CASE
            WHEN due_date = 0
                OR LENGTH(due_date::TEXT) <> 8
                OR NOT pg_input_is_valid(due_date::TEXT, 'date')
            THEN NULL
            ELSE TO_DATE(due_date::TEXT, 'YYYYMMDD')
        END AS due_date,

        sales_amount,
        quantity,

        CASE
            WHEN unit_price IS NULL OR unit_price = 0
            THEN sales_amount::NUMERIC / NULLIF(quantity, 0)

            WHEN unit_price < 0
            THEN ABS(unit_price)

            ELSE unit_price
        END AS cleaned_unit_price

    FROM bronze.crm_sales_transactions
),

order_dates AS (
    SELECT
        order_number,
        MIN(order_date) AS derived_order_date
    FROM cleaned_transactions
    GROUP BY order_number
    HAVING COUNT(DISTINCT order_date) = 1
       AND COUNT(DISTINCT customer_id) = 1
),

final_transactions AS (
    SELECT
        c.order_number,
        c.product_code,
        c.customer_id,

        CASE
            WHEN c.order_date IS NULL
                AND o.derived_order_date <= c.ship_date
                AND o.derived_order_date <= c.due_date
            THEN o.derived_order_date
            ELSE c.order_date
        END AS order_date,

        c.ship_date,
        c.due_date,

        CASE
            WHEN c.sales_amount IS NULL
                OR c.sales_amount <= 0
                OR c.sales_amount IS DISTINCT FROM
                   c.quantity * c.cleaned_unit_price
            THEN c.quantity * c.cleaned_unit_price
            ELSE c.sales_amount
        END AS sales_amount,

        c.quantity,
        c.cleaned_unit_price AS unit_price

    FROM cleaned_transactions AS c
    LEFT JOIN order_dates AS o
        ON c.order_number = o.order_number
)

SELECT
    order_number,
    product_code,
    customer_id,
    order_date,
    ship_date,
    due_date,
    sales_amount,
    quantity,
    unit_price
FROM final_transactions;

-- ------------------------------------------------------------
-- 4.3.7a Record count | 60,398.
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_records
FROM silver.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.7b Inspect records and metadata
-- ------------------------------------------------------------
SELECT *
FROM silver.crm_sales_transactions
ORDER BY order_number, product_code
LIMIT 10;

-- ------------------------------------------------------------
-- 4.3.7c Identifier counts | 27,659 orders; 130 products; 18,484 customers.
-- ------------------------------------------------------------
SELECT
    COUNT(DISTINCT order_number) AS distinct_orders,
    COUNT(DISTINCT product_code) AS distinct_products,
    COUNT(DISTINCT customer_id) AS distinct_customers
FROM silver.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.7d Date validation | Expected: 3, 0, 0, 0 after Step 5.6; defensive parser pending execution.
-- ------------------------------------------------------------
SELECT
    COUNT(*) FILTER (
        WHERE order_date IS NULL
    ) AS null_order_dates,

    COUNT(*) FILTER (
        WHERE ship_date IS NULL
    ) AS null_ship_dates,

    COUNT(*) FILTER (
        WHERE due_date IS NULL
    ) AS null_due_dates,

    COUNT(*) FILTER (
        WHERE order_date > ship_date
           OR ship_date > due_date
    ) AS invalid_date_sequences

FROM silver.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.7e Financial validation | 0, 0, 0, 0; internal consistency only.
-- ------------------------------------------------------------
SELECT
    COUNT(*) FILTER (
        WHERE quantity IS NULL OR quantity <= 0
    ) AS invalid_quantities,

    COUNT(*) FILTER (
        WHERE unit_price IS NULL OR unit_price <= 0
    ) AS invalid_unit_prices,

    COUNT(*) FILTER (
        WHERE sales_amount IS NULL OR sales_amount <= 0
    ) AS invalid_sales_amounts,

    COUNT(*) FILTER (
        WHERE sales_amount IS DISTINCT FROM
              quantity * unit_price
    ) AS formula_mismatches

FROM silver.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.7f Duplicate order-product combinations | 0 rows. Integration checks reserved for Step 5.
-- ------------------------------------------------------------
SELECT
    order_number,
    product_code,
    COUNT(*) AS total_records
FROM silver.crm_sales_transactions
GROUP BY order_number, product_code
HAVING COUNT(*) > 1;

