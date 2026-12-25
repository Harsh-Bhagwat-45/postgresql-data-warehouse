-- ============================================================
-- POSTGRESQL DATA WAREHOUSE | SILVER LAYER | STEP 5.2
-- CUSTOMER INTEGRATION VALIDATION | WORKING SQL
-- Validation session: 2026-12-20 | Read-only SELECT statements
-- Source: uploaded working SQL and chat execution evidence.
-- Execute statements independently; no Silver records are changed.
-- Actual numeric outputs and completion-only evidence distinguished.
-- ============================================================

-- ============================================================
-- 5.2.1 | CUSTOMER KEY MATCHING
-- ============================================================

-- CRM to demographics: expected 18484 matching rows and customers;  both checks safe.
SELECT
    COUNT(*) AS matched_records,
    COUNT(DISTINCT c.customer_code) AS matched_customers
FROM silver.crm_customer_master AS c
INNER JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code;

-- CRM to location: expected 18484 matching rows and customers;  both checks safe.

SELECT
    COUNT(*) AS matched_records,
    COUNT(DISTINCT c.customer_code) AS matched_customers
FROM silver.crm_customer_master AS c
INNER JOIN silver.customer_location AS l
    ON c.customer_code = l.customer_code;

-- ============================================================
-- 5.2.2 | ORPHAN AND MISSING RECORD VALIDATION
-- ============================================================

-- Demographics: expected Missing 0, Orphan 0;  completion without result grid.
SELECT
    'Missing Demographics' AS validation_check,
    COUNT(*) AS unmatched_records
FROM silver.crm_customer_master AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.customer_demographics AS d
    WHERE d.customer_code = c.customer_code
)

UNION ALL

SELECT
    'Orphan Demographics',
    COUNT(*)
FROM silver.customer_demographics AS d
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_customer_master AS c
    WHERE c.customer_code = d.customer_code
);

-- Location: expected Missing 0, Orphan 0; completion without result grid.
SELECT
    'Missing Location',
    COUNT(*)
FROM silver.crm_customer_master AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.customer_location AS l
    WHERE l.customer_code = c.customer_code
)

UNION ALL

SELECT
    'Orphan Location',
    COUNT(*)
FROM silver.customer_location AS l
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_customer_master AS c
    WHERE c.customer_code = l.customer_code
);

-- ============================================================
-- 5.2.3 | RELATIONSHIP AND CARDINALITY VALIDATION
-- ============================================================

-- Expected 18484 joined rows, 18484 unique customers, 0 additional rows; completion.
WITH integrated_customers AS (
    SELECT
        c.customer_id,
        c.customer_code
    FROM silver.crm_customer_master AS c
    LEFT JOIN silver.customer_demographics AS d
        ON c.customer_code = d.customer_code
    LEFT JOIN silver.customer_location AS l
        ON c.customer_code = l.customer_code
)
SELECT
    COUNT(*) AS total_joined_records,
    COUNT(DISTINCT customer_id) AS unique_customers,
    COUNT(*) - COUNT(DISTINCT customer_id)
        AS additional_records
FROM integrated_customers;

-- ============================================================
-- 5.2.4 | CROSS-SOURCE ATTRIBUTE CONSISTENCY
-- ============================================================

-- Observed gender combinations (CRM, ERP, count):
-- Female/Female 6099; Female/Male 40; Female/Unknown 709.
-- Male/Female 17; Male/Male 6298; Male/Unknown 752.
-- NULL/Female 2280; NULL/Male 2274; NULL/Unknown 15.
SELECT
    c.gender AS crm_gender,
    d.gender AS erp_gender,
    COUNT(*) AS total_customers
FROM silver.crm_customer_master AS c
INNER JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code
GROUP BY
    c.gender,
    d.gender
ORDER BY
    c.gender,
    d.gender;

-- Observed classification: Consistent 12397; CRM Missing - ERP Available 4554;
-- ERP Unknown - CRM Available 1461; Conflict 57; Both Missing 15.
-- Unexpected Values: no result group returned.
WITH gender_validation AS (
    SELECT
        c.customer_code,
        c.gender AS crm_gender,
        d.gender AS erp_gender,

        CASE
            WHEN c.gender IS NULL
              AND d.gender = 'Unknown'
            THEN 'Both Missing'

            WHEN c.gender IS NULL
              AND d.gender IN ('Male', 'Female')
            THEN 'CRM Missing - ERP Available'

            WHEN c.gender IN ('Male', 'Female')
              AND d.gender = 'Unknown'
            THEN 'ERP Unknown - CRM Available'

            WHEN c.gender IN ('Male', 'Female')
              AND c.gender = d.gender
            THEN 'Consistent'

            WHEN c.gender IN ('Male', 'Female')
              AND d.gender IN ('Male', 'Female')
              AND c.gender IS DISTINCT FROM d.gender
            THEN 'Conflict'

            ELSE 'Unexpected Values'
        END AS consistency_status

    FROM silver.crm_customer_master AS c
    INNER JOIN silver.customer_demographics AS d
        ON c.customer_code = d.customer_code
)
SELECT
    consistency_status,
    COUNT(*) AS total_customers
FROM gender_validation
GROUP BY consistency_status
ORDER BY total_customers DESC;

-- Observed: 57 conflict records (17 CRM Male/ERP Female, 40 reverse).
-- Clustered IDs: 11022-11060 (17), 18347-18399 (24), 20286-20309 (16).
-- DQ-04: no authoritative source established; retain conflict for Step 5.6.
SELECT
    c.customer_id,
    c.customer_code,
    c.gender AS crm_gender,
    d.gender AS erp_gender
FROM silver.crm_customer_master AS c
INNER JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code
WHERE c.gender IN ('Male', 'Female')
  AND d.gender IN ('Male', 'Female')
  AND c.gender IS DISTINCT FROM d.gender
ORDER BY c.customer_id;

-- ============================================================
-- 5.2.5 | COMBINED CUSTOMER INTEGRATION
-- ============================================================

-- Observed: 10 preview rows, sample IDs 11000 through 11009.
-- Keep CRM and ERP gender separate; no final gender derived.
SELECT
    c.customer_id,
    c.customer_code,
    c.first_name,
    c.last_name,
    c.marital_status,
    c.gender AS crm_gender,
    d.gender AS erp_gender,
    d.birth_date,
    l.country,
    c.customer_create_date
FROM silver.crm_customer_master AS c
LEFT JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code
LEFT JOIN silver.customer_location AS l
    ON c.customer_code = l.customer_code
ORDER BY c.customer_id
LIMIT 10;

-- Observed result: 18484 total, 18484 unique, 0 missing demographics,
-- 0 missing locations, 16 missing birth dates, 337 Unknown countries, 15 both genders missing.
WITH integrated_customers AS (
    SELECT
        c.customer_id,
        c.customer_code,
        d.customer_code AS demographics_code,
        l.customer_code AS location_code,
        c.gender AS crm_gender,
        d.gender AS erp_gender,
        d.birth_date,
        l.country
    FROM silver.crm_customer_master AS c
    LEFT JOIN silver.customer_demographics AS d
        ON c.customer_code = d.customer_code
    LEFT JOIN silver.customer_location AS l
        ON c.customer_code = l.customer_code
)
SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT customer_id) AS unique_customers,

    COUNT(*) FILTER (
        WHERE demographics_code IS NULL
    ) AS missing_demographics,

    COUNT(*) FILTER (
        WHERE location_code IS NULL
    ) AS missing_locations,

    COUNT(*) FILTER (
        WHERE birth_date IS NULL
    ) AS missing_birth_dates,

    COUNT(*) FILTER (
        WHERE country = 'Unknown'
    ) AS unknown_countries,

    COUNT(*) FILTER (
        WHERE crm_gender IS NULL
          AND erp_gender = 'Unknown'
    ) AS both_genders_missing

FROM integrated_customers;

-- ============================================================
-- 5.2.6 | ASSESSMENT AND DOCUMENTATION
-- Structural integration: PASS; cross-source conflicts unresolved.
-- Proposed Gold reconciliation: retain agreement; use known ERP when CRM
-- missing; use known CRM when ERP Unknown; both missing -> NULL/Unknown
-- (recommendation: Unknown for Gold); keep conflict flagged until approved.
-- All policy decisions remain pending Step 5.6. No data modified.
-- See 02_customer_integration_report.md.
-- ============================================================
