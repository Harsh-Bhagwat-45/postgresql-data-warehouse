-- ============================================================
-- SILVER LAYER - STAGE 2
-- Cleaning and Transformation Rules
-- Table: bronze.customer_demographics
-- ============================================================
-- Purpose:
-- Investigate Step 1 data-quality issues, test transformation
-- expressions and validate the results before Silver loading.
--
-- Note:
-- All queries are read-only SELECT statements. Transformations
-- were tested in query results; no permanent Silver table was
-- created or loaded during this step.
-- Findings and decisions are documented separately in
-- customer_demographics_cleaning_transformation_rules_actual.md.
-- ============================================================


-- ============================================================
-- Initial table review
-- ============================================================

-- Review source records
SELECT *
FROM bronze.customer_demographics;


-- ============================================================
-- customer_code — Investigation and validation
-- ============================================================

-- Inspect NA-prefixed customer codes
SELECT customer_code
FROM bronze.customer_demographics
WHERE customer_code LIKE 'NA%'
LIMIT 10;

-- Inspect AW-prefixed customer codes
SELECT customer_code
FROM bronze.customer_demographics
WHERE customer_code LIKE 'AW%'
LIMIT 10;

-- Test removal of the NAS prefix; compare original and cleaned codes
SELECT customer_code,
    CASE
        WHEN customer_code LIKE 'NAS%'
        THEN SUBSTRING(customer_code, 4)
        ELSE customer_code
    END AS cleaned_customer_code
FROM bronze.customer_demographics;

-- Validate completeness and uniqueness after prefix removal
SELECT
    COUNT(*) AS total_records,
    COUNT(cleaned_customer_code) AS non_null_codes,
    COUNT(DISTINCT cleaned_customer_code) AS unique_codes
FROM (
    SELECT
        CASE
            WHEN customer_code LIKE 'NAS%'
            THEN SUBSTRING(customer_code, 4)
            ELSE customer_code
        END AS cleaned_customer_code
    FROM bronze.customer_demographics
) AS cleaned_data;

-- Identify unmatched transformed codes using the LEFT JOIN anti-join pattern
SELECT c.cleaned_customer_code
FROM (
    SELECT
        CASE
            WHEN customer_code LIKE 'NAS%'
            THEN SUBSTRING(customer_code, 4)
            ELSE customer_code
        END AS cleaned_customer_code
    FROM bronze.customer_demographics
) AS c

LEFT JOIN bronze.crm_customer_master AS m
    ON c.cleaned_customer_code = m.customer_code

WHERE m.customer_code IS NULL;


-- ============================================================
-- birth_date — Investigation and validation
-- ============================================================

-- Inspect future birth dates in descending order
SELECT birth_date
FROM bronze.customer_demographics
WHERE birth_date > CURRENT_DATE
ORDER BY birth_date DESC;

-- Test replacement of future dates with NULL
SELECT
    birth_date,
    CASE
        WHEN birth_date > CURRENT_DATE THEN NULL
        ELSE birth_date
    END AS cleaned_birth_date
FROM bronze.customer_demographics;

-- Validate row preservation, NULL counts and remaining future dates
SELECT
    COUNT(*) AS total_records,
    COUNT(cleaned_birth_date) AS non_null_dates,
    COUNT(*) - COUNT(cleaned_birth_date) AS null_dates,
    COUNT(
        CASE
            WHEN cleaned_birth_date > CURRENT_DATE
            THEN 1
        END
    ) AS future_dates
FROM (
    SELECT
        CASE
            WHEN birth_date > CURRENT_DATE
            THEN NULL
            ELSE birth_date
        END AS cleaned_birth_date
    FROM bronze.customer_demographics
) AS cleaned_data;


-- ============================================================
-- gender — Investigation and validation
-- ============================================================

-- Inspect gender distribution after trimming spaces
SELECT
    TRIM(gender) AS trimmed_gender,
    COUNT(*) AS occurrence_count
FROM bronze.customer_demographics
GROUP BY TRIM(gender);

-- Test standardization of gender categories
SELECT gender,
    CASE
        WHEN TRIM(gender) IN ('Male', 'M')
            THEN 'Male'
        WHEN TRIM(gender) IN ('Female', 'F')
            THEN 'Female'
        ELSE 'Unknown'
    END AS cleaned_gender
FROM bronze.customer_demographics;

-- Validate the standardized gender distribution
SELECT
    cleaned_gender,
    COUNT(*) AS occurrence_count
FROM (
    SELECT
        CASE
            WHEN TRIM(gender) IN ('Male', 'M')
                THEN 'Male'
            WHEN TRIM(gender) IN ('Female', 'F')
                THEN 'Female'
            ELSE 'Unknown'
        END AS cleaned_gender
    FROM bronze.customer_demographics
) AS cleaned_data
GROUP BY cleaned_gender;


-- ============================================================
-- Combined transformation and final validation
-- ============================================================

-- Compare original and cleaned values for all three columns
SELECT
    customer_code,
    CASE
        WHEN customer_code LIKE 'NAS%' THEN SUBSTRING(customer_code, 4)
        ELSE customer_code
    END AS cleaned_customer_code,
    birth_date,
    CASE
        WHEN birth_date > CURRENT_DATE THEN NULL
        ELSE birth_date
    END AS cleaned_birth_date,
    gender,
    CASE
        WHEN TRIM(gender) IN ('Male', 'M') THEN 'Male'
        WHEN TRIM(gender) IN ('Female', 'F') THEN 'Female'
        ELSE 'Unknown'
    END AS cleaned_gender
FROM bronze.customer_demographics;

-- Produce the final three-column transformation projection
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

-- Validate the combined transformation at table level
SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT customer_code) AS unique_customer_codes,

    COUNT(*) - COUNT(customer_code) AS null_customer_codes,

    COUNT(*) - COUNT(birth_date) AS null_birth_dates,

    COUNT(
        CASE WHEN birth_date > CURRENT_DATE THEN 1 END
    ) AS invalid_birth_dates,

    COUNT(*) - COUNT(gender) AS null_gender,

    COUNT(
        CASE
            WHEN gender NOT IN ('Male', 'Female', 'Unknown')
            THEN 1
        END
    ) AS invalid_gender

FROM (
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

    FROM bronze.customer_demographics
) AS cleaned_data;


-- ============================================================
-- End of Step 2 working file
-- ============================================================
