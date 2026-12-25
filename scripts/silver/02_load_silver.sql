-- PostgreSQL Data Warehouse | Silver Layer | Step 6
-- Full refresh: TRUNCATE + INSERT from Bronze.
-- All six loads are atomic; errors are propagated to the caller.
-- Detailed quality checks are executed separately.

CREATE OR REPLACE PROCEDURE silver.load_silver()
LANGUAGE plpgsql
AS $$
DECLARE
    start_time TIMESTAMPTZ;
    end_time TIMESTAMPTZ;
    batch_start_time TIMESTAMPTZ;
    batch_end_time TIMESTAMPTZ;
    loaded_rows BIGINT;
BEGIN
    batch_start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '=====================================';
    RAISE NOTICE 'Loading Silver Layer...';
    RAISE NOTICE '=====================================';

    RAISE NOTICE 'Loading CRM tables...';

    -- 01. crm_customer_master
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.crm_customer_master';
    TRUNCATE TABLE silver.crm_customer_master;
    RAISE NOTICE 'Inserting Data Into: silver.crm_customer_master';

    INSERT INTO silver.crm_customer_master (
        customer_id,
        customer_code,
        first_name,
        last_name,
        marital_status,
        gender,
        customer_create_date
    )

    WITH ranked_customers AS (
        SELECT
            customer_id,
            customer_code,
            first_name,
            last_name,
            marital_status,
            gender,
            customer_create_date,
            ROW_NUMBER() OVER (
                PARTITION BY customer_id
                ORDER BY customer_create_date DESC NULLS LAST
            ) AS rn
        FROM bronze.crm_customer_master
        WHERE customer_id IS NOT NULL
    )

    SELECT
        customer_id,
        customer_code,
        TRIM(first_name) AS first_name,
        TRIM(last_name) AS last_name,
        CASE
            WHEN marital_status = 'M' THEN 'Married'
            WHEN marital_status = 'S' THEN 'Single'
            ELSE marital_status
        END AS marital_status,
        CASE
            WHEN gender = 'M' THEN 'Male'
            WHEN gender = 'F' THEN 'Female'
            ELSE gender
        END AS gender,
        customer_create_date
    FROM ranked_customers
    WHERE rn = 1;

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    -- 02. crm_product_master
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.crm_product_master';
    TRUNCATE TABLE silver.crm_product_master;
    RAISE NOTICE 'Inserting Data Into: silver.crm_product_master';

    INSERT INTO silver.crm_product_master (
        product_id,
        category_code,
        product_code,
        product_name,
        product_cost,
        product_line,
        product_start_date,
        product_end_date
    )
    SELECT
        product_id,

        REPLACE(
            SUBSTRING(product_code FROM 1 FOR 5),
            '-',
            '_'
        ) AS category_code,

        SUBSTRING(product_code FROM 7) AS product_code,

        product_name,
        product_cost,
        CASE
            WHEN TRIM(product_line) = 'R' THEN 'Road'
            WHEN TRIM(product_line) = 'M' THEN 'Mountain'
            WHEN TRIM(product_line) = 'S' THEN 'Standard'
            WHEN TRIM(product_line) = 'T' THEN 'Touring'
            ELSE TRIM(product_line)
        END AS product_line,

        product_start_date,

        LEAD(product_start_date) OVER (
            PARTITION BY product_code
            ORDER BY product_start_date
        ) - 1 AS product_end_date

    FROM bronze.crm_product_master;

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    -- 03. crm_sales_transactions
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.crm_sales_transactions';
    TRUNCATE TABLE silver.crm_sales_transactions;
    RAISE NOTICE 'Inserting Data Into: silver.crm_sales_transactions';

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

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    RAISE NOTICE 'Loading ERP tables...';

    -- 04. customer_demographics
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.customer_demographics';
    TRUNCATE TABLE silver.customer_demographics;
    RAISE NOTICE 'Inserting Data Into: silver.customer_demographics';

    INSERT INTO silver.customer_demographics (
        customer_code,
        birth_date,
        gender
    )

    SELECT
        CASE
            WHEN customer_code LIKE 'NAS%'
            THEN SUBSTRING(customer_code, 4)
            ELSE customer_code
        END AS customer_code,

        CASE
            WHEN birth_date > CURRENT_DATE
            THEN NULL
            ELSE birth_date
        END AS birth_date,

        CASE
            WHEN TRIM(gender) IN ('Male', 'M')
            THEN 'Male'

            WHEN TRIM(gender) IN ('Female', 'F')
            THEN 'Female'

            ELSE 'Unknown'
        END AS gender

    FROM bronze.customer_demographics;

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    -- 05. customer_location
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.customer_location';
    TRUNCATE TABLE silver.customer_location;
    RAISE NOTICE 'Inserting Data Into: silver.customer_location';

    INSERT INTO silver.customer_location (
        customer_code,
        country
    )

    SELECT
        REPLACE(customer_code, '-', '') AS customer_code,

        CASE
            WHEN country IS NULL OR TRIM(country) = ''
            THEN 'Unknown'

            WHEN TRIM(country) IN ('US', 'USA')
            THEN 'United States'

            WHEN TRIM(country) = 'DE'
            THEN 'Germany'

            ELSE TRIM(country)
        END AS country

    FROM bronze.customer_location;

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    -- 06. product_category
    start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE 'Truncating Table: silver.product_category';
    TRUNCATE TABLE silver.product_category;
    RAISE NOTICE 'Inserting Data Into: silver.product_category';

    INSERT INTO silver.product_category (
        product_code,
        category,
        subcategory,
        maintenance_status
    )

    SELECT
        CASE
            WHEN product_code = 'CO_PD'
            THEN 'CO_PE'
            ELSE product_code
        END AS product_code,

        category,
        subcategory,
        maintenance_status

    FROM bronze.product_category;

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '>> Rows loaded: %', loaded_rows;
    RAISE NOTICE '>> Load Duration: % seconds',
        EXTRACT(EPOCH FROM (end_time - start_time));
    RAISE NOTICE '-------------';

    batch_end_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '=====================================';
    RAISE NOTICE 'LOADING SILVER LAYER IS COMPLETED';
    RAISE NOTICE '>> TOTAL LOAD DURATION: % seconds',
        EXTRACT(EPOCH FROM (batch_end_time - batch_start_time));
    RAISE NOTICE '=====================================';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'ERROR OCCURRED WHILE LOADING SILVER LAYER';
        RAISE NOTICE 'ERROR MESSAGE: %', SQLERRM;
        RAISE NOTICE 'ERROR STATE: %', SQLSTATE;
        RAISE;
END;
$$;

-- Execute separately when ready to refresh all six tables:
-- CALL silver.load_silver();
