-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 5.1
-- TABLE-LEVEL DATA QUALITY VALIDATION | WORKING SQL
-- Validation session: 2026-12-20 | Read-only SELECT statements
-- Source: uploaded 5.1table_level.sql and confirmed chat results.
-- PASS refers only to the tested scope; rule discrepancies remain open.
-- Execute each statement independently. No data is modified.
-- Exact outputs are distinguished from completion confirmations.
-- Business columns only; dwh_create_date metadata not tested.
-- ============================================================


-- ============================================================
-- 5.1.1 | Row Count Validation
-- ============================================================

-- CRM customer master: Bronze 18494, Silver 18484, difference 10; reconciled below.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.crm_customer_master
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.crm_customer_master
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;



-- Customer reduction: 18494 total, 18490 non-null IDs, 18484 distinct IDs, 4 NULL IDs, 6 excess duplicate rows. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(customer_id) AS non_null_customer_id,
    COUNT(DISTINCT customer_id) AS unique_customer_id,

    -- NULL records
    COUNT(*) - COUNT(customer_id) AS null_records,

    -- Additional duplicate records
    COUNT(customer_id) - COUNT(DISTINCT customer_id)
        AS additional_duplicate_records

FROM bronze.crm_customer_master;



-- CRM product master: 397, 397, 0. PASS.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.crm_product_master
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.crm_product_master
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;




-- CRM sales transactions: 60398, 60398, 0. PASS.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.crm_sales_transactions
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.crm_sales_transactions
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;



-- Customer demographics: 18484, 18484, 0. PASS.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.customer_demographics
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.customer_demographics
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;




-- Customer location: 18484, 18484, 0. PASS.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.customer_location
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.customer_location
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;



-- Product category: 37, 37, 0. PASS.
WITH bronze_count AS (
    SELECT COUNT(*) AS bronze_count
    FROM bronze.product_category
),
silver_count AS (
    SELECT COUNT(*) AS silver_count
    FROM silver.product_category
)
SELECT
    bronze_count,
    silver_count,
    bronze_count - silver_count AS difference
FROM bronze_count
CROSS JOIN silver_count;



-- ============================================================
-- 5.1.2 | NULL Validation
-- ============================================================

-- Customer master: 18484 rows; gender NULL 4569; other tested columns 0. PASS.
SELECT COUNT(*) AS total_records ,
       COUNT(customer_id) AS non_null_customer_id ,
       COUNT(customer_code) AS non_null_customer_code,
       COUNT(first_name) AS non_null_first_name,
       COUNT(last_name) AS non_null_last_name,
       COUNT(marital_status) AS non_null_marital_status,
       COUNT(gender) AS non_null_gender,
       COUNT(customer_create_date) AS non_null_customer_create_date,
       COUNT(*) - COUNT(customer_id) AS cid_null_count,
       COUNT(*) - COUNT(customer_code) AS ccode_null_count,
       COUNT(*) - COUNT(first_name) AS fname_null_count,
       COUNT(*) - COUNT(last_name) AS lname_null_count,
       COUNT(*) - COUNT(marital_status) AS marital_sta_null_count,
       COUNT(*) - COUNT(gender) AS gender_null_count,
       COUNT(*) - COUNT(customer_create_date) AS customer_create_date_null_count
FROM silver.crm_customer_master ;



-- Bronze gender distribution: NULL 4578; M 7068; F 6848.
SELECT COUNT(*) AS occurance_count ,
       gender
FROM bronze.crm_customer_master
GROUP BY  gender ;


-- Silver gender distribution: NULL 4569; Male 7067; Female 6848. PASS for NULL preservation.
SELECT COUNT(*) AS occurance_count ,
       gender
FROM silver.crm_customer_master
GROUP BY  gender ;



-- Product master inspection; no separate output captured.
SELECT * FROM
silver.crm_product_master;


-- Product master: 397 rows; product_line NULL 17; end_date NULL 295; all other tested columns 0. Matches Step 4; cost rule pending review.
SELECT COUNT(*) AS total_records ,
       COUNT(product_id) AS non_null_product_id ,
       COUNT(category_code) AS non_null_category_code,
       COUNT(product_code) AS non_null_product_code,
       COUNT(product_name) AS non_null_product_name,
       COUNT(product_cost) AS non_null_product_cost,
       COUNT(product_line) AS non_null_product_line,
       COUNT(product_start_date) AS non_null_product_start_date,
       COUNT(product_end_date) AS non_null_product_end_date,

       COUNT(*) - COUNT(product_id) AS pid_null_count,
       COUNT(*) - COUNT(category_code) AS ccode_null_count,
       COUNT(*) - COUNT(product_code) AS pcode_null_count,
       COUNT(*) - COUNT(product_name) AS pname_null_count,
       COUNT(*) - COUNT(product_cost)  AS pcost_null_count,
       COUNT(*) - COUNT(product_line) AS pline_null_count,
       COUNT(*) - COUNT(product_start_date) AS product_start_date_null_count,
       COUNT(*) - COUNT(product_end_date) AS product_end_date_null_count
FROM silver.crm_product_master ;



-- Sales: 60398 rows; order_date NULL 19; other tested columns 0. PASS.
SELECT
    COUNT(*) AS total_records,

    COUNT(*) - COUNT(order_number) AS order_number_null_count,
    COUNT(*) - COUNT(product_code) AS product_code_null_count,
    COUNT(*) - COUNT(customer_id) AS customer_id_null_count,
    COUNT(*) - COUNT(order_date) AS order_date_null_count,
    COUNT(*) - COUNT(ship_date) AS ship_date_null_count,
    COUNT(*) - COUNT(due_date) AS due_date_null_count,
    COUNT(*) - COUNT(sales_amount) AS sales_amount_null_count,
    COUNT(*) - COUNT(quantity) AS quantity_null_count,
    COUNT(*) - COUNT(unit_price) AS unit_price_null_count

FROM silver.crm_sales_transactions;



-- Demographics: 18484 rows; birth_date NULL 16; other tested columns 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(customer_code) AS customer_code_null_count,
    COUNT(*) - COUNT(birth_date) AS birth_date_null_count,
    COUNT(*) - COUNT(gender) AS gender_null_count
FROM silver.customer_demographics;


-- Location: 18484 rows; tested NULL counts 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(customer_code) AS customer_code_null_count,
    COUNT(*) - COUNT(country) AS country_null_count
FROM silver.customer_location;


-- Category: 37 rows; tested NULL counts 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(product_code) AS product_code_null_count,
    COUNT(*) - COUNT(category) AS category_null_count,
    COUNT(*) - COUNT(subcategory) AS subcategory_null_count,
    COUNT(*) - COUNT(maintenance_status) AS maintenance_null_count
FROM silver.product_category;



-- ============================================================
-- 5.1.3 | Uniqueness Validation
-- ============================================================

-- Customer master: 18484 total, 18484 distinct IDs, 18484 distinct codes, 0, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    COUNT(DISTINCT customer_code) AS unique_customer_codes,
    COUNT(customer_id) - COUNT(DISTINCT customer_id)
        AS duplicate_customer_ids,
    COUNT(customer_code) - COUNT(DISTINCT customer_code)
        AS duplicate_customer_codes
FROM silver.crm_customer_master;



-- Product master: 397, 397, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id) AS unique_product_ids,
    COUNT(product_id) - COUNT(DISTINCT product_id)
        AS duplicate_product_ids
FROM silver.crm_product_master;



-- Demographics: 18484, 18484, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT customer_code) AS unique_customer_codes,
    COUNT(customer_code) - COUNT(DISTINCT customer_code)
        AS duplicate_customer_codes
FROM silver.customer_demographics;



-- Location: 18484, 18484, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT customer_code) AS unique_customer_codes,
    COUNT(customer_code) - COUNT(DISTINCT customer_code)
        AS duplicate_customer_codes
FROM silver.customer_location;



-- Category: 37, 37, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_code) AS unique_product_codes,
    COUNT(product_code) - COUNT(DISTINCT product_code)
        AS duplicate_product_codes
FROM silver.product_category;



-- Sales grain: 60398 rows; 27659 orders; 60398 order-product pairs; 0 excess pairs. PASS for current data.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT order_number) AS unique_orders,
    COUNT(DISTINCT (order_number, product_code))
        AS unique_order_product_combinations,
    COUNT(*) - COUNT(DISTINCT (order_number, product_code))
        AS additional_duplicate_combinations
FROM silver.crm_sales_transactions;



-- Product version grain: 397, 397, 0. PASS.
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT (
        category_code,
        product_code,
        product_start_date
    )) AS unique_product_versions,
    COUNT(*) - COUNT(DISTINCT (
        category_code,
        product_code,
        product_start_date
    )) AS duplicate_product_versions
FROM silver.crm_product_master;




-- ============================================================
-- 5.1.4 | Standardization Validation
-- ============================================================

-- Customer gender: NULL 4569; Male 7067; Female 6848. Matches Step 4.
SELECT gender, COUNT(*) AS total_records
FROM silver.crm_customer_master
GROUP BY gender;



-- Marital status: Married 10011; Single 8473. PASS.
SELECT marital_status, COUNT(*) AS total_records
FROM silver.crm_customer_master
GROUP BY marital_status;



-- Customer whitespace: 0, 0, 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE first_name <> TRIM(first_name)
    ) AS invalid_first_names,
    COUNT(*) FILTER (
        WHERE last_name <> TRIM(last_name)
    ) AS invalid_last_names,
    COUNT(*) FILTER (
        WHERE customer_code <> TRIM(customer_code)
    ) AS invalid_customer_codes
FROM silver.crm_customer_master;



-- Product lines: Standard 54, Road 162, Mountain 112, Touring 52, NULL 17. Matches Step 4.
SELECT product_line, COUNT(*) AS total_records
FROM silver.crm_product_master
GROUP BY product_line;



-- Product format and whitespace: 0, 0, 0, 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE category_code !~ '^[A-Z]{2}_[A-Z]{2}$'
    ) AS invalid_category_codes,
    COUNT(*) FILTER (
        WHERE product_code <> TRIM(product_code)
    ) AS invalid_product_codes,
    COUNT(*) FILTER (
        WHERE product_name <> TRIM(product_name)
    ) AS invalid_product_names,
    COUNT(*) FILTER (
        WHERE product_line <> TRIM(product_line)
    ) AS invalid_product_lines
FROM silver.crm_product_master;



-- Sales whitespace: user confirmed expected 0, 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE order_number <> TRIM(order_number)
    ) AS invalid_order_numbers,
    COUNT(*) FILTER (
        WHERE product_code <> TRIM(product_code)
    ) AS invalid_product_codes
FROM silver.crm_sales_transactions;



-- Demographics gender: Unknown 1476, Male 8612, Female 8396. PASS.
SELECT gender, COUNT(*) AS total_records
FROM silver.customer_demographics
GROUP BY gender;



-- Demographics code format: 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE customer_code !~ '^AW[0-9]{8}$'
    ) AS invalid_customer_codes
FROM silver.customer_demographics;



-- Country counts: US 7482, Australia 3591, UK 1913, France 1810, Germany 1780, Canada 1571, Unknown 337.
SELECT country, COUNT(*) AS total_records
FROM silver.customer_location
GROUP BY country
ORDER BY total_records DESC;



-- Location code and country whitespace: 0, 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE customer_code !~ '^AW[0-9]{8}$'
    ) AS invalid_customer_codes,
    COUNT(*) FILTER (
        WHERE country <> TRIM(country)
    ) AS invalid_country_names
FROM silver.customer_location;



-- Categories: Bikes, Accessories, Clothing, Components. PASS.
SELECT DISTINCT category
FROM silver.product_category;


-- Maintenance status: No, Yes. PASS.
SELECT DISTINCT maintenance_status
FROM silver.product_category;


-- Category format, whitespace, obsolete code: 0, 0, 0, 0, 0. PASS.
SELECT
    COUNT(*) FILTER (
        WHERE product_code !~ '^[A-Z]{2}_[A-Z]{2}$'
    ) AS invalid_product_codes,
    COUNT(*) FILTER (
        WHERE category <> TRIM(category)
    ) AS invalid_categories,
    COUNT(*) FILTER (
        WHERE subcategory <> TRIM(subcategory)
    ) AS invalid_subcategories,
    COUNT(*) FILTER (
        WHERE maintenance_status <> TRIM(maintenance_status)
    ) AS invalid_maintenance_values,
    COUNT(*) FILTER (
        WHERE product_code = 'CO_PD'
    ) AS uncorrected_pedal_codes
FROM silver.product_category;



-- ============================================================
-- 5.1.5 | Range Validation
-- ============================================================

-- Customer IDs 11000..29483; dates 2025-10-06..2026-01-27; 0 invalid IDs, 0 future dates. PASS.
SELECT
    MIN(customer_id) AS min_customer_id,
    MAX(customer_id) AS max_customer_id,
    MIN(customer_create_date) AS earliest_create_date,
    MAX(customer_create_date) AS latest_create_date,
    COUNT(*) FILTER (
        WHERE customer_id <= 0
    ) AS invalid_customer_ids,
    COUNT(*) FILTER (
        WHERE customer_create_date > CURRENT_DATE
    ) AS future_create_dates
FROM silver.crm_customer_master;



-- Product cost 0..2171; negative 0, zero 2, invalid date ranges 0, future starts 0. Cost decision open.
SELECT
    MIN(product_cost) AS min_product_cost,
    MAX(product_cost) AS max_product_cost,
    COUNT(*) FILTER (
        WHERE product_cost < 0
    ) AS negative_product_costs,
    COUNT(*) FILTER (
        WHERE product_cost = 0
    ) AS zero_product_costs,
    COUNT(*) FILTER (
        WHERE product_end_date < product_start_date
    ) AS invalid_date_ranges,
    COUNT(*) FILTER (
        WHERE product_start_date > CURRENT_DATE
    ) AS future_start_dates
FROM silver.crm_product_master;



-- Sales amount 2..3578; quantity 1..10; price 2..3578; non-positive counts 0, 0, 0. PASS.
SELECT
    MIN(sales_amount) AS min_sales_amount,
    MAX(sales_amount) AS max_sales_amount,
    MIN(quantity) AS min_quantity,
    MAX(quantity) AS max_quantity,
    MIN(unit_price) AS min_unit_price,
    MAX(unit_price) AS max_unit_price,
    COUNT(*) FILTER (
        WHERE sales_amount <= 0
    ) AS invalid_sales_amounts,
    COUNT(*) FILTER (
        WHERE quantity <= 0
    ) AS invalid_quantities,
    COUNT(*) FILTER (
        WHERE unit_price <= 0
    ) AS invalid_unit_prices
FROM silver.crm_sales_transactions;




-- Order: 2010-12-29..2014-01-28; ship: 2011-01-05..2014-02-04; due: 2011-01-10..2014-02-09; future counts 0, 0, 0.
SELECT
    MIN(order_date) AS earliest_order_date,
    MAX(order_date) AS latest_order_date,
    MIN(ship_date) AS earliest_ship_date,
    MAX(ship_date) AS latest_ship_date,
    MIN(due_date) AS earliest_due_date,
    MAX(due_date) AS latest_due_date,
    COUNT(*) FILTER (
        WHERE order_date > CURRENT_DATE
    ) AS future_order_dates,
    COUNT(*) FILTER (
        WHERE ship_date > CURRENT_DATE
    ) AS future_ship_dates,
    COUNT(*) FILTER (
        WHERE due_date > CURRENT_DATE
    ) AS future_due_dates
FROM silver.crm_sales_transactions;



-- Birth 1916-02-10..1986-06-25; age 40..110 at execution; future 0, age above 120: 0. Unusual age is not confirmed invalid.
SELECT
    MIN(birth_date) AS earliest_birth_date,
    MAX(birth_date) AS latest_birth_date,
    MIN(EXTRACT(YEAR FROM AGE(birth_date))) AS min_age,
    MAX(EXTRACT(YEAR FROM AGE(birth_date))) AS max_age,
    COUNT(*) FILTER (
        WHERE birth_date > CURRENT_DATE
    ) AS future_birth_dates,
    COUNT(*) FILTER (
        WHERE EXTRACT(YEAR FROM AGE(birth_date)) > 120
    ) AS unusually_high_ages
FROM silver.customer_demographics;



-- ============================================================
-- 5.1.6 | Transformation Verification
-- ============================================================

-- Customer identity/latest date: user confirmed expected 18484, 0, 0. PASS.
WITH expected_customers AS (
    SELECT
        customer_id,
        MAX(customer_create_date) AS latest_create_date
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.customer_id IS NULL
    ) AS missing_customers,

    COUNT(*) FILTER (
        WHERE s.customer_id IS NOT NULL
          AND s.customer_create_date IS DISTINCT FROM
              e.latest_create_date
    ) AS incorrect_customer_versions

FROM expected_customers AS e
LEFT JOIN silver.crm_customer_master AS s
    ON e.customer_id = s.customer_id;




-- Customer attribute comparison: user confirmed expected 18484, 0, 0, 0, 0, 0. PASS.
WITH ranked_customers AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC NULLS LAST
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.customer_code IS DISTINCT FROM b.customer_code
    ) AS customer_code_mismatches,

    COUNT(*) FILTER (
        WHERE s.first_name IS DISTINCT FROM TRIM(b.first_name)
    ) AS first_name_mismatches,

    COUNT(*) FILTER (
        WHERE s.last_name IS DISTINCT FROM TRIM(b.last_name)
    ) AS last_name_mismatches,

    COUNT(*) FILTER (
        WHERE s.marital_status IS DISTINCT FROM
            CASE
                WHEN b.marital_status = 'M' THEN 'Married'
                WHEN b.marital_status = 'S' THEN 'Single'
                ELSE b.marital_status
            END
    ) AS marital_status_mismatches,

    COUNT(*) FILTER (
        WHERE s.gender IS DISTINCT FROM
            CASE
                WHEN b.gender = 'M' THEN 'Male'
                WHEN b.gender = 'F' THEN 'Female'
                ELSE b.gender
            END
    ) AS gender_mismatches

FROM ranked_customers AS b
INNER JOIN silver.crm_customer_master AS s
    ON b.customer_id = s.customer_id
WHERE b.rn = 1;



-- Latest-date ties: user confirmed expected zero returned rows. PASS.
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_create_date,
        DENSE_RANK() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC NULLS LAST
        ) AS date_rank
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_id,
    customer_create_date,
    COUNT(*) AS tied_records
FROM ranked_customers
WHERE date_rank = 1
GROUP BY customer_id, customer_create_date
HAVING COUNT(*) > 1;



-- Product identity and code split: actual 397, 0, 0, 0. PASS.
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.product_id IS NULL
    ) AS missing_products,

    COUNT(*) FILTER (
        WHERE s.product_id IS NOT NULL
          AND s.category_code IS DISTINCT FROM
              REPLACE(
                  SUBSTRING(b.product_code FROM 1 FOR 5),
                  '-', '_'
              )
    ) AS category_code_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_id IS NOT NULL
          AND s.product_code IS DISTINCT FROM
              SUBSTRING(b.product_code FROM 7)
    ) AS product_code_mismatches

FROM bronze.crm_product_master AS b
LEFT JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id;




-- Product attributes: user confirmed completion; expected 397, 0, 0, 0. Matches Step 4; cost policy open.
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.product_name IS DISTINCT FROM
              b.product_name
    ) AS product_name_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_cost IS DISTINCT FROM
              COALESCE(b.product_cost, 0)
    ) AS product_cost_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_line IS DISTINCT FROM
            CASE
                WHEN TRIM(b.product_line) = 'R' THEN 'Road'
                WHEN TRIM(b.product_line) = 'M' THEN 'Mountain'
                WHEN TRIM(b.product_line) = 'S' THEN 'Standard'
                WHEN TRIM(b.product_line) = 'T' THEN 'Touring'
                ELSE TRIM(b.product_line)
            END
    ) AS product_line_mismatches

FROM bronze.crm_product_master AS b
INNER JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id;




-- Product validity dates: user confirmed completion; expected 397, 0, 0.
WITH expected_product_dates AS (
    SELECT
        product_id,
        product_start_date,

        LEAD(product_start_date) OVER (
            PARTITION BY product_code
            ORDER BY product_start_date
        ) - 1 AS cleaned_end_date

    FROM bronze.crm_product_master
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.product_start_date IS DISTINCT FROM
              b.product_start_date
    ) AS start_date_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_end_date IS DISTINCT FROM
              b.cleaned_end_date
    ) AS end_date_mismatches

FROM expected_product_dates AS b
INNER JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id;



-- Sales identity: user confirmed expected result 60398, 0, 0.
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.order_number IS NULL
    ) AS missing_transactions,

    COUNT(*) FILTER (
        WHERE s.order_number IS NOT NULL
          AND s.customer_id IS DISTINCT FROM b.customer_id
    ) AS customer_id_mismatches

FROM bronze.crm_sales_transactions AS b
LEFT JOIN silver.crm_sales_transactions AS s
    ON b.order_number = s.order_number
    AND b.product_code = s.product_code;



-- Sales dates: user confirmed completion; expected 60398, 0, 0, 0.
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.order_date IS DISTINCT FROM
            CASE
                WHEN b.order_date = 0
                  OR LENGTH(b.order_date::TEXT) <> 8
                THEN NULL
                ELSE TO_DATE(b.order_date::TEXT, 'YYYYMMDD')
            END
    ) AS order_date_mismatches,

    COUNT(*) FILTER (
        WHERE s.ship_date IS DISTINCT FROM
            CASE
                WHEN b.ship_date = 0
                  OR LENGTH(b.ship_date::TEXT) <> 8
                THEN NULL
                ELSE TO_DATE(b.ship_date::TEXT, 'YYYYMMDD')
            END
    ) AS ship_date_mismatches,

    COUNT(*) FILTER (
        WHERE s.due_date IS DISTINCT FROM
            CASE
                WHEN b.due_date = 0
                  OR LENGTH(b.due_date::TEXT) <> 8
                THEN NULL
                ELSE TO_DATE(b.due_date::TEXT, 'YYYYMMDD')
            END
    ) AS due_date_mismatches

FROM bronze.crm_sales_transactions AS b
INNER JOIN silver.crm_sales_transactions AS s
    ON b.order_number = s.order_number
    AND b.product_code = s.product_code;



-- Sales quantity and price: user confirmed completion; expected 60398, 0, 0.
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.quantity IS DISTINCT FROM b.quantity
    ) AS quantity_mismatches,

    COUNT(*) FILTER (
        WHERE s.unit_price IS DISTINCT FROM
            CASE
                WHEN b.unit_price IS NULL
                  OR b.unit_price = 0
                THEN b.sales_amount::NUMERIC /
                     NULLIF(b.quantity, 0)

                WHEN b.unit_price < 0
                THEN ABS(b.unit_price)

                ELSE b.unit_price
            END
    ) AS unit_price_mismatches

FROM bronze.crm_sales_transactions AS b
INNER JOIN silver.crm_sales_transactions AS s
    ON b.order_number = s.order_number
    AND b.product_code = s.product_code;



-- Sales amount: user confirmed completion; expected 60398, 0.
WITH expected_transactions AS (
    SELECT
        order_number,
        product_code,
        sales_amount,
        quantity,

        CASE
            WHEN unit_price IS NULL OR unit_price = 0
            THEN sales_amount::NUMERIC /
                 NULLIF(quantity, 0)

            WHEN unit_price < 0
            THEN ABS(unit_price)

            ELSE unit_price
        END AS cleaned_unit_price

    FROM bronze.crm_sales_transactions
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.sales_amount IS DISTINCT FROM
            CASE
                WHEN b.sales_amount IS NULL
                  OR b.sales_amount <= 0
                  OR b.sales_amount IS DISTINCT FROM
                     b.quantity * b.cleaned_unit_price

                THEN b.quantity * b.cleaned_unit_price

                ELSE b.sales_amount
            END
    ) AS sales_amount_mismatches

FROM expected_transactions AS b
INNER JOIN silver.crm_sales_transactions AS s
    ON b.order_number = s.order_number
    AND b.product_code = s.product_code;



-- Demographics: user confirmed completion; expected 18484, 0, 0, 0.
WITH expected_demographics AS (
    SELECT
        CASE
            WHEN customer_code LIKE 'NAS%'
            THEN SUBSTRING(customer_code, 4)
            ELSE customer_code
        END AS cleaned_customer_code,

        CASE
            WHEN birth_date > CURRENT_DATE
            THEN NULL
            ELSE birth_date
        END AS cleaned_birth_date,

        CASE
            WHEN TRIM(gender) IN ('Male', 'M')
            THEN 'Male'

            WHEN TRIM(gender) IN ('Female', 'F')
            THEN 'Female'

            ELSE 'Unknown'
        END AS cleaned_gender

    FROM bronze.customer_demographics
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.customer_code IS NULL
    ) AS missing_customer_codes,

    COUNT(*) FILTER (
        WHERE s.customer_code IS NOT NULL
          AND s.birth_date IS DISTINCT FROM
              b.cleaned_birth_date
    ) AS birth_date_mismatches,

    COUNT(*) FILTER (
        WHERE s.customer_code IS NOT NULL
          AND s.gender IS DISTINCT FROM
              b.cleaned_gender
    ) AS gender_mismatches

FROM expected_demographics AS b
LEFT JOIN silver.customer_demographics AS s
    ON b.cleaned_customer_code = s.customer_code;



-- Customer Location: restored from the executed chat query omitted in the upload.
-- User confirmed completion; expected 18484, 0, 0.
WITH expected_location AS (
    SELECT
        REPLACE(customer_code, '-', '') AS cleaned_customer_code,
        CASE
            WHEN country IS NULL OR TRIM(country) = '' THEN 'Unknown'
            WHEN TRIM(country) IN ('US', 'USA') THEN 'United States'
            WHEN TRIM(country) = 'DE' THEN 'Germany'
            ELSE TRIM(country)
        END AS cleaned_country
    FROM bronze.customer_location
)
SELECT
    COUNT(*) AS total_compared_records,
    COUNT(*) FILTER (WHERE s.customer_code IS NULL) AS missing_customer_codes,
    COUNT(*) FILTER (
        WHERE s.customer_code IS NOT NULL
          AND s.country IS DISTINCT FROM b.cleaned_country
    ) AS country_mismatches
FROM expected_location AS b
LEFT JOIN silver.customer_location AS s
    ON b.cleaned_customer_code = s.customer_code;



-- Category: user confirmed completion; expected 37, 0, 0, 0, 0.
WITH expected_category AS (
    SELECT
        CASE
            WHEN product_code = 'CO_PD'
            THEN 'CO_PE'
            ELSE product_code
        END AS cleaned_product_code,

        category,
        subcategory,
        maintenance_status

    FROM bronze.product_category
)
SELECT
    COUNT(*) AS total_compared_records,

    COUNT(*) FILTER (
        WHERE s.product_code IS NULL
    ) AS missing_product_codes,

    COUNT(*) FILTER (
        WHERE s.product_code IS NOT NULL
          AND s.category IS DISTINCT FROM b.category
    ) AS category_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_code IS NOT NULL
          AND s.subcategory IS DISTINCT FROM b.subcategory
    ) AS subcategory_mismatches,

    COUNT(*) FILTER (
        WHERE s.product_code IS NOT NULL
          AND s.maintenance_status IS DISTINCT FROM
              b.maintenance_status
    ) AS maintenance_status_mismatches

FROM expected_category AS b
LEFT JOIN silver.product_category AS s
    ON b.cleaned_product_code = s.product_code;
