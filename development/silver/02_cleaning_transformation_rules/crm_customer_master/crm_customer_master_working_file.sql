-- ============================================================
-- SILVER LAYER - STAGE 2
-- cleaning And Transformation_rules
-- Table: bronze.crm_customer_master
-- ============================================================
-- Purpose:
-- Investigate the data-quality issues identified during Step 1 .
-- collect evidence for possible Silver-layer cleaning and transformation rules.
--
-- Note:
-- This is the investigation log. 
-- No Silver table was created and no cleaning/transformation was applied during Step 2.
-- ============================================================

-- customer_id — Duplicate investigation

-- Identify duplicate non-NULL customer IDs
SELECT
    customer_id,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY record_count DESC;


--Inspect the duplicate records
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM bronze.crm_customer_master
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483)
ORDER BY
    customer_id,
    customer_create_date;


-- Rank duplicate records by latest date
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date,
ROW_NUMBER () OVER (PARTITION BY customer_id ORDER BY customer_create_date DESC) AS Latest_record_rank
FROM bronze.crm_customer_master
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483);



--Inspect ranked records for the duplicate customers
--Is the information in the latest record complete?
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
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT *
FROM ranked_customers
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483)
ORDER BY customer_id, rn;



-- Latest record for each non-null customer ID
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
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT *
FROM ranked_customers
WHERE rn = 1;


-- Checking NULL counts in the latest records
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
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    COUNT(*) AS latest_customer_count,

    COUNT(*) FILTER (
        WHERE first_name IS NULL
    ) AS null_first_name,

    COUNT(*) FILTER (
        WHERE last_name IS NULL
    ) AS null_last_name,

    COUNT(*) FILTER (
        WHERE marital_status IS NULL
    ) AS null_marital_status,

    COUNT(*) FILTER (
        WHERE gender IS NULL
    ) AS null_gender

FROM ranked_customers
WHERE rn = 1;



--Check ties on the latest date
--Are there multiple records for the same customer with the same latest date?
WITH latest_dates AS (
    SELECT
        customer_id,
        MAX(customer_create_date) AS latest_date
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    c.customer_id,
    c.customer_create_date,
    COUNT(*) AS records_on_latest_date
FROM bronze.crm_customer_master AS c
JOIN latest_dates AS l
    ON c.customer_id = l.customer_id
   AND c.customer_create_date = l.latest_date
GROUP BY
    c.customer_id,
    c.customer_create_date
HAVING COUNT(*) > 1
ORDER BY c.customer_id;

 

--Confirm one latest record per customer
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    COUNT(*) AS latest_record_count,
    COUNT(DISTINCT customer_id) AS unique_customer_count
FROM ranked_customers
WHERE rn = 1;


-- ============================================================
-- customer_id investigation
-- ============================================================

-- Missing customer_id records inspect 
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM bronze.crm_customer_master
WHERE customer_id IS NULL;

-- ============================================================
-- customer_code Investigation
-- ============================================================

-- Duplicate customer codes
SELECT
    customer_code,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY customer_code
HAVING COUNT(*) > 1
ORDER BY record_count DESC;



-- After selecting the latest record, is the customer_code unique?
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        customer_create_date,

        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_code,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY customer_code
HAVING COUNT(*) > 1
ORDER BY record_count DESC;

-- ============================================================
-- first_name and last_name Investigation
-- ============================================================


-- NULL first name or last name records
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM bronze.crm_customer_master
WHERE first_name IS NULL
   OR last_name IS NULL
ORDER BY customer_id;


-- Checking for missing names after selecting the latest records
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
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT *
FROM ranked_customers
WHERE rn = 1
  AND (
      first_name IS NULL
      OR last_name IS NULL
  )
ORDER BY customer_id;


-- Checking for whitespaces after selecting the latest records
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        first_name,
        last_name,
        customer_create_date,

        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT *
FROM ranked_customers
WHERE rn = 1
  AND (
      first_name <> TRIM(first_name)
      OR last_name <> TRIM(last_name)
  )
ORDER BY customer_id;


-- validate whitespaces using Length()
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        first_name,
        last_name,
        customer_create_date,

        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_id,

    first_name,
    LENGTH(first_name) AS first_name_original_length,
    LENGTH(TRIM(first_name)) AS first_name_trimmed_length,

    last_name,
    LENGTH(last_name) AS last_name_original_length,
    LENGTH(TRIM(last_name)) AS last_name_trimmed_length

FROM ranked_customers
WHERE rn = 1

  AND (
      first_name <> TRIM(first_name)
      OR last_name <> TRIM(last_name)
  )
ORDER BY customer_id;

-- ============================================================
-- marital_status investigation 
-- ============================================================


-- marital_status values in the latest records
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
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    marital_status,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY marital_status
ORDER BY record_count DESC;


-- check in marital_status have a whitespaces ?
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        marital_status,
        customer_create_date,

        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn

    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_id,
    customer_code,
    marital_status,
    LENGTH(marital_status) AS original_length,
    LENGTH(TRIM(marital_status)) AS trimmed_length
FROM ranked_customers
WHERE rn = 1
  AND marital_status <> TRIM(marital_status)
ORDER BY customer_id;

-- ============================================================
-- gender investigation
-- ============================================================

-- Latest records gender distribution
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        gender,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    gender,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY gender
ORDER BY record_count DESC;


-- Latest records with NULL gender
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
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM ranked_customers
WHERE rn = 1
  AND gender IS NULL
ORDER BY customer_id
LIMIT 20;


-- Check older records for these customers
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        gender,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
),
null_gender_customers AS (
    SELECT customer_id
    FROM ranked_customers
    WHERE rn = 1
      AND gender IS NULL
)
SELECT
    b.customer_id,
    b.customer_code,
    b.gender,
    b.customer_create_date
FROM bronze.crm_customer_master b
JOIN null_gender_customers n
    ON b.customer_id = n.customer_id
ORDER BY b.customer_id, b.customer_create_date;


-- To count how many of the 4,569 latest customers with a NULL gender 
-- value also have a gender value in their older records:
WITH ranked_customers AS (
    SELECT
        customer_id,
        gender,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
),
null_gender_customers AS (
    SELECT customer_id
    FROM ranked_customers
    WHERE rn = 1
      AND gender IS NULL
)
SELECT
    COUNT(DISTINCT n.customer_id) AS customers_with_latest_null_gender,
    COUNT(DISTINCT n.customer_id) FILTER (
        WHERE b.gender IS NOT NULL
    ) AS customers_with_older_gender,
    COUNT(DISTINCT n.customer_id) FILTER (
        WHERE b.gender IS NULL
    ) AS customers_with_all_gender_null
FROM null_gender_customers n
JOIN bronze.crm_customer_master b
    ON b.customer_id = n.customer_id;

-- ============================================================
-- customer_create_date investigate 
-- ============================================================


-- Latest records missing dates
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    COUNT(*) AS total_latest_records,
    COUNT(customer_create_date) AS non_null_dates,
    COUNT(*) - COUNT(customer_create_date) AS null_dates
FROM ranked_customers
WHERE rn = 1;


--Now check whether these dates fall within a reasonable range 
--and identify the minimum and maximum dates.
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    MIN(customer_create_date) AS earliest_date,
    MAX(customer_create_date) AS latest_date,
    COUNT(DISTINCT customer_create_date) AS distinct_dates
FROM ranked_customers
WHERE rn = 1;


-- Check whether any customer has multiple records with the same latest date
WITH latest_dates AS (
    SELECT
        customer_id,
        MAX(customer_create_date) AS latest_date
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    b.customer_id,
    b.customer_create_date,
    COUNT(*) AS records_on_latest_date
FROM bronze.crm_customer_master b
JOIN latest_dates l
    ON b.customer_id = l.customer_id
   AND b.customer_create_date = l.latest_date
GROUP BY
    b.customer_id,
    b.customer_create_date
HAVING COUNT(*) > 1;



-- Confirm the latest-record selection returns one row per customer
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    COUNT(*) AS latest_record_count,
    COUNT(DISTINCT customer_id) AS unique_customer_count
FROM ranked_customers
WHERE rn = 1;

-- ============================================================
-- ============================================================