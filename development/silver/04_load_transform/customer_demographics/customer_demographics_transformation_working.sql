-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER
-- Step 4.4 - Customer Demographics
-- Source: bronze.customer_demographics
-- Target: silver.customer_demographics
-- Status: Completed (user-confirmed execution)
-- Purpose: Read-only development; no data modified.
-- Rules: Step 2 cleaning and transformation documentation
-- ============================================================

-- ------------------------------------------------------------
-- 4.4.1 - Customer code transformation
-- Remove NAS prefix; 11,042 corrected, 18,484 unique codes.
-- ------------------------------------------------------------
SELECT
    customer_code AS original_customer_code,

    CASE
        WHEN customer_code LIKE 'NAS%'
        THEN SUBSTRING(customer_code, 4)
        ELSE customer_code
    END AS cleaned_customer_code

FROM bronze.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.2 - Birth date transformation
-- Future dates become NULL; 16 observed. Counts depend on CURRENT_DATE.
-- ------------------------------------------------------------
SELECT
    customer_code,
    birth_date AS original_birth_date,

    CASE
        WHEN birth_date > CURRENT_DATE
        THEN NULL
        ELSE birth_date
    END AS cleaned_birth_date

FROM bronze.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.3 - Gender standardization
-- Trim and map to Male, Female or Unknown; case-sensitive mapping.
-- ------------------------------------------------------------
SELECT
    customer_code,
    gender AS original_gender,

    CASE
        WHEN TRIM(gender) IN ('Male', 'M')
        THEN 'Male'

        WHEN TRIM(gender) IN ('Female', 'F')
        THEN 'Female'

        ELSE 'Unknown'
    END AS cleaned_gender

FROM bronze.customer_demographics;

-- ------------------------------------------------------------
-- 4.4.4 - Combined transformation query
-- Preserve all 18,484 records.
-- ------------------------------------------------------------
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
