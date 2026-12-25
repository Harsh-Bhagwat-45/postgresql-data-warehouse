-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- STEP 4.1 | CRM CUSTOMER MASTER
-- ============================================================
-- Source: bronze.crm_customer_master
-- Target: silver.crm_customer_master
-- Purpose: Final DML and basic post-load verification
-- Status: Completed (user-confirmed execution and checks)
-- First-time load only: target must be empty. Do not rerun INSERT on populated target. Repeatable refresh belongs to Step 6.
-- ============================================================

-- ------------------------------------------------------------
-- 4.1.5 | Insert transformed records into Silver
-- Confirmed: INSERT 0 18484. Metadata populated by target default.
-- ------------------------------------------------------------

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

-- ------------------------------------------------------------
-- 4.1.6a | Verify row count
-- Confirmed: 18,484 rows.
-- ------------------------------------------------------------

SELECT COUNT(*) AS total_records
FROM silver.crm_customer_master;

-- ------------------------------------------------------------
-- 4.1.6b | Inspect loaded sample
-- Confirmed: sample inspection passed.
-- ------------------------------------------------------------

SELECT *
FROM silver.crm_customer_master
ORDER BY customer_id
LIMIT 10;

-- ------------------------------------------------------------
-- 4.1.6c | Verify marital status distribution
-- Confirmed: Married 10,011; Single 8,473.
-- ------------------------------------------------------------

SELECT
    marital_status,
    COUNT(*) AS total_records
FROM silver.crm_customer_master
GROUP BY marital_status;

-- ------------------------------------------------------------
-- 4.1.6d | Verify gender distribution
-- Confirmed: Male 7,067; Female 6,848; NULL 4,569.
-- ------------------------------------------------------------

SELECT
    gender,
    COUNT(*) AS total_records
FROM silver.crm_customer_master
GROUP BY gender;

-- End of Step 4.1 | Detailed quality validation: Step 5.
