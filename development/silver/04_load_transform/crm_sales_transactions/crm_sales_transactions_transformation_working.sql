-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- Step 4.3 - CRM Sales Transactions
-- Source: bronze.crm_sales_transactions
-- Target: silver.crm_sales_transactions
-- Status: Completed (user-confirmed results)
-- Read-only development; no data modified.
-- ============================================================

-- ------------------------------------------------------------
-- 4.3.1 Preserve identifiers | 60,398 rows; no joins or deduplication.
-- ------------------------------------------------------------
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
FROM bronze.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.2a Investigate date lengths | Initial conversion failed with SQLSTATE 22007.
-- ------------------------------------------------------------
SELECT
    order_number,
    order_date,
    ship_date,
    due_date
FROM bronze.crm_sales_transactions
WHERE
    LENGTH(order_date::TEXT) <> 8
    OR LENGTH(ship_date::TEXT) <> 8
    OR LENGTH(due_date::TEXT) <> 8;

-- ------------------------------------------------------------
-- 4.3.2b Isolate non-zero malformed dates | 32154 and 5489.
-- ------------------------------------------------------------
SELECT
    order_number,
    order_date,
    ship_date,
    due_date
FROM bronze.crm_sales_transactions
WHERE
    LENGTH(NULLIF(order_date, 0)::TEXT) <> 8
    OR LENGTH(NULLIF(ship_date, 0)::TEXT) <> 8
    OR LENGTH(NULLIF(due_date, 0)::TEXT) <> 8;

-- ------------------------------------------------------------
-- 4.3.2c Convert dates | 19 NULL order dates; 0 NULL ship/due dates. Length is not full calendar validation.
-- ------------------------------------------------------------
SELECT
    order_number,
    product_code,
    customer_id,

    CASE
        WHEN order_date = 0
            OR LENGTH(order_date::TEXT) <> 8
        THEN NULL
        ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
    END AS order_date,

    CASE
        WHEN ship_date = 0
            OR LENGTH(ship_date::TEXT) <> 8
        THEN NULL
        ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
    END AS ship_date,

    CASE
        WHEN due_date = 0
            OR LENGTH(due_date::TEXT) <> 8
        THEN NULL
        ELSE TO_DATE(due_date::TEXT, 'YYYYMMDD')
    END AS due_date,

    sales_amount,
    quantity,
    unit_price

FROM bronze.crm_sales_transactions;

-- ------------------------------------------------------------
-- 4.3.3 Clean unit prices | 7 missing and 5 negative prices corrected; NUMERIC avoids integer truncation.
-- ------------------------------------------------------------
SELECT
    order_number,
    product_code,
    sales_amount,
    quantity,
    unit_price AS original_unit_price,

    CASE
        WHEN unit_price IS NULL OR unit_price = 0
        THEN sales_amount::NUMERIC / NULLIF(quantity, 0)

        WHEN unit_price < 0
        THEN ABS(unit_price)

        ELSE unit_price
    END AS cleaned_unit_price

FROM bronze.crm_sales_transactions
WHERE unit_price IS NULL
   OR unit_price <= 0;

-- ------------------------------------------------------------
-- 4.3.4a Identify amount exceptions | 23: 8 NULL, 3 negative, 2 zero, 10 positive mismatches.
-- ------------------------------------------------------------
WITH cleaned_prices AS (
    SELECT
        order_number,
        product_code,
        sales_amount,
        quantity,
        unit_price,

        CASE
            WHEN unit_price IS NULL OR unit_price = 0
            THEN sales_amount::NUMERIC / NULLIF(quantity, 0)

            WHEN unit_price < 0
            THEN ABS(unit_price)

            ELSE unit_price
        END AS cleaned_unit_price

    FROM bronze.crm_sales_transactions
)

SELECT
    order_number,
    product_code,
    sales_amount AS original_sales_amount,
    quantity,
    unit_price AS original_unit_price,
    cleaned_unit_price,

    quantity * cleaned_unit_price AS expected_sales_amount

FROM cleaned_prices
WHERE sales_amount IS NULL
   OR sales_amount <= 0
   OR sales_amount IS DISTINCT FROM
      quantity * cleaned_unit_price;

-- ------------------------------------------------------------
-- 4.3.4b Correct sales amounts | Quantity and cleaned price treated as authoritative.
-- ------------------------------------------------------------
WITH cleaned_prices AS (
    SELECT
        order_number,
        product_code,
        sales_amount,
        quantity,
        unit_price,

        CASE
            WHEN unit_price IS NULL OR unit_price = 0
            THEN sales_amount::NUMERIC / NULLIF(quantity, 0)

            WHEN unit_price < 0
            THEN ABS(unit_price)

            ELSE unit_price
        END AS cleaned_unit_price

    FROM bronze.crm_sales_transactions
)

SELECT
    order_number,
    product_code,
    sales_amount AS original_sales_amount,
    quantity,
    unit_price AS original_unit_price,
    cleaned_unit_price,

    CASE
        WHEN sales_amount IS NULL
            OR sales_amount <= 0
            OR sales_amount IS DISTINCT FROM
               quantity * cleaned_unit_price

        THEN quantity * cleaned_unit_price

        ELSE sales_amount
    END AS cleaned_sales_amount

FROM cleaned_prices;

-- ------------------------------------------------------------
-- 4.3.4c Financial validation | 60398, 0, 0, 0, 0.
-- ------------------------------------------------------------
WITH cleaned_prices AS (
    SELECT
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

cleaned_sales AS (
    SELECT
        quantity,
        cleaned_unit_price,

        CASE
            WHEN sales_amount IS NULL
                OR sales_amount <= 0
                OR sales_amount IS DISTINCT FROM
                   quantity * cleaned_unit_price

            THEN quantity * cleaned_unit_price

            ELSE sales_amount
        END AS cleaned_sales_amount

    FROM cleaned_prices
)

SELECT
    COUNT(*) AS total_records,

    COUNT(*) FILTER (
        WHERE quantity IS NULL OR quantity <= 0
    ) AS invalid_quantities,

    COUNT(*) FILTER (
        WHERE cleaned_unit_price IS NULL
           OR cleaned_unit_price <= 0
    ) AS invalid_unit_prices,

    COUNT(*) FILTER (
        WHERE cleaned_sales_amount IS NULL
           OR cleaned_sales_amount <= 0
    ) AS invalid_sales_amounts,

    COUNT(*) FILTER (
        WHERE cleaned_sales_amount IS DISTINCT FROM
              quantity * cleaned_unit_price
    ) AS formula_mismatches

FROM cleaned_sales;

-- ------------------------------------------------------------
-- 4.3.5 Combined transformation | Target column order; 60,398 rows.
-- ------------------------------------------------------------
WITH cleaned_transactions AS (
    SELECT
        order_number,
        product_code,
        customer_id,

        CASE
            WHEN order_date = 0
                OR LENGTH(order_date::TEXT) <> 8
            THEN NULL
            ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
        END AS order_date,

        CASE
            WHEN ship_date = 0
                OR LENGTH(ship_date::TEXT) <> 8
            THEN NULL
            ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
        END AS ship_date,

        CASE
            WHEN due_date = 0
                OR LENGTH(due_date::TEXT) <> 8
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
)

SELECT
    order_number,
    product_code,
    customer_id,
    order_date,
    ship_date,
    due_date,

    CASE
        WHEN sales_amount IS NULL
            OR sales_amount <= 0
            OR sales_amount IS DISTINCT FROM
               quantity * cleaned_unit_price

        THEN quantity * cleaned_unit_price

        ELSE sales_amount
    END AS sales_amount,

    quantity,
    cleaned_unit_price AS unit_price

FROM cleaned_transactions;

