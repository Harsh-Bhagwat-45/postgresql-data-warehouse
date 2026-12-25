-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- STEP 4.1 | CRM CUSTOMER MASTER
-- ============================================================
-- Source: bronze.crm_customer_master
-- Target: silver.crm_customer_master
-- Purpose: Read-only transformation development
-- Status: Completed (user-confirmed execution and checks)
-- Execute each SELECT independently. Bronze and Silver remain unchanged.
-- ============================================================

-- ------------------------------------------------------------
-- 4.1.1 | Latest valid customer records
-- Confirmed: 18,484 rows; exclude NULL IDs and older versions.
-- ------------------------------------------------------------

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
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM ranked_customers
WHERE rn = 1;

-- ------------------------------------------------------------
-- 4.1.2 | Clean customer names
-- Confirmed: name cleaning applied; 18,484 rows retained.
-- ------------------------------------------------------------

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
    marital_status,
    gender,
    customer_create_date
FROM ranked_customers
WHERE rn = 1;

-- ------------------------------------------------------------
-- 4.1.3–4.1.4 | Standardize marital status and gender; combined projection
-- Confirmed: combined projection accepted. M/F become Male/Female; NULL preserved.
-- ------------------------------------------------------------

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

-- End of Step 4.1 | Detailed quality validation: Step 5.
