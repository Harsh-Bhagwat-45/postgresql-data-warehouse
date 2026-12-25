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