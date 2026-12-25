-- =====================================================================
-- PostgreSQL Data Warehouse | Silver Layer
-- Step 5.6: Issue Resolution & Final Quality Assessment
-- Date: 2026-12-23
-- Companion report: 06_issue_resolution_report.md
-- =====================================================================
-- Purpose: retain the investigation, correction and revalidation SQL
-- from Step 5.6, together with relevant prior and deferred logic.
--
-- EXECUTION NOTES
-- Run read-only checks individually or as a batch against the project DB.
-- The active statements are read-only (SELECT, WITH ... SELECT, SHOW).
-- Reload statements and non-standalone/deferred expressions are commented
-- out intentionally. Do not uncomment them as part of a batch execution.
-- Recorded results are dataset snapshots, not assertions of future results.
-- Step 5.6 changes are already applied. No additional refresh is required.
-- This file is not the consolidated Silver load procedure.
-- =====================================================================

-- ---------------------------------------------------------------------
-- DQ-01 | Query 01 — Inspect affected product costs
-- Status: Read-only check
-- Pre-correction: IDs 210 and 211 had Bronze NULL and Silver zero. After
-- correction, both costs should be NULL.
-- ---------------------------------------------------------------------
SELECT
    b.product_id,
    b.product_name,
    b.product_cost AS bronze_cost,
    s.product_cost AS silver_cost
FROM bronze.crm_product_master AS b
INNER JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id
WHERE b.product_cost IS NULL;

-- ---------------------------------------------------------------------
-- DQ-01 | Transformation replacement
-- Status: Reference only (not standalone)
-- Previous versus approved product cost expression. Reference-only
-- fragments.
-- ---------------------------------------------------------------------
-- -- Previous behaviour: represent missing costs as zero
-- COALESCE(product_cost, 0) AS product_cost
--
-- -- Approved replacement
-- product_cost

-- ---------------------------------------------------------------------
-- DQ-01 | Corrected Silver product reload
-- Status: Manual reload only (disabled)
-- Optional controlled refresh only. Run this section in isolation if a
-- reload is needed. Validate with Queries 02–04 in the same transaction;
-- then COMMIT or ROLLBACK explicitly.
-- ---------------------------------------------------------------------
-- BEGIN;
--
-- TRUNCATE TABLE silver.crm_product_master;
--
-- INSERT INTO silver.crm_product_master (
--     product_id,
--     category_code,
--     product_code,
--     product_name,
--     product_cost,
--     product_line,
--     product_start_date,
--     product_end_date
-- )
-- SELECT
--     product_id,
--     REPLACE(SUBSTRING(product_code FROM 1 FOR 5), '-', '_')
--         AS category_code,
--     SUBSTRING(product_code FROM 7) AS product_code,
--     product_name,
--     product_cost,
--     CASE
--         WHEN TRIM(product_line) = 'R' THEN 'Road'
--         WHEN TRIM(product_line) = 'M' THEN 'Mountain'
--         WHEN TRIM(product_line) = 'S' THEN 'Standard'
--         WHEN TRIM(product_line) = 'T' THEN 'Touring'
--         ELSE TRIM(product_line)
--     END AS product_line,
--     product_start_date,
--     LEAD(product_start_date) OVER (
--         PARTITION BY product_code
--         ORDER BY product_start_date
--     ) - 1 AS product_end_date
-- FROM bronze.crm_product_master;
--
-- -- Run the following validations in the same transaction if refreshing again.
-- -- COMMIT only if they pass; otherwise ROLLBACK.

-- ---------------------------------------------------------------------
-- DQ-01 | Query 02 — Inspect NULL product costs
-- Status: Read-only check
-- Expected: product IDs 210 and 211. The detail output was not separately
-- recorded.
-- ---------------------------------------------------------------------
SELECT
    product_id,
    product_name,
    product_cost
FROM silver.crm_product_master
WHERE product_cost IS NULL;

-- ---------------------------------------------------------------------
-- DQ-01 | Query 03 — Product cost quality
-- Status: Read-only check
-- Recorded after correction: 397 total, 395 known, 2 NULL, 0 zero, 0
-- negative.
-- ---------------------------------------------------------------------
SELECT
    COUNT(*) AS total_records,
    COUNT(product_cost) AS known_costs,
    COUNT(*) FILTER (WHERE product_cost IS NULL) AS missing_costs,
    COUNT(*) FILTER (WHERE product_cost = 0) AS zero_costs,
    COUNT(*) FILTER (WHERE product_cost < 0) AS negative_costs
FROM silver.crm_product_master;

-- ---------------------------------------------------------------------
-- DQ-01 | Query 04 — Bronze–Silver cost reconciliation
-- Status: Read-only check
-- Recorded after correction: 0 rows.
-- ---------------------------------------------------------------------
SELECT
    b.product_id,
    b.product_cost AS bronze_cost,
    s.product_cost AS silver_cost
FROM bronze.crm_product_master AS b
FULL OUTER JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id
WHERE b.product_id IS NULL
   OR s.product_id IS NULL
   OR b.product_cost IS DISTINCT FROM s.product_cost;

-- ---------------------------------------------------------------------
-- DQ-02 | Query 05 — Gender distribution
-- Status: Read-only check
-- Prior validation: Male 7,067; Female 6,848; NULL 4,569. Existing
-- descriptive policy retained.
-- ---------------------------------------------------------------------
SELECT
    gender,
    COUNT(*) AS total_customers
FROM silver.crm_customer_master
GROUP BY gender
ORDER BY total_customers DESC;

-- ---------------------------------------------------------------------
-- OBS-02A | Query 06 — Compare missing birth dates with Bronze
-- Status: Read-only check
-- Recorded: 16 affected Silver records, all with matched future birth dates
-- in Bronze.
-- ---------------------------------------------------------------------
SELECT
    s.customer_code AS silver_customer_code,
    b.customer_code AS bronze_customer_code,
    b.birth_date AS bronze_birth_date,
    s.birth_date AS silver_birth_date
FROM silver.customer_demographics AS s
LEFT JOIN bronze.customer_demographics AS b
    ON s.customer_code =
        CASE
            WHEN b.customer_code LIKE 'NAS%'
                THEN SUBSTRING(b.customer_code, 4)
            ELSE b.customer_code
        END
WHERE s.birth_date IS NULL;

-- ---------------------------------------------------------------------
-- OBS-02A | Existing birth date rule
-- Status: Reference only (not standalone)
-- Retained transformation; no new reload required.
-- ---------------------------------------------------------------------
-- CASE
--     WHEN birth_date > CURRENT_DATE THEN NULL
--     ELSE birth_date
-- END AS birth_date

-- ---------------------------------------------------------------------
-- OBS-02B / DQ-06 | Query 07 — Order date recovery candidates
-- Status: Read-only check
-- Pre-correction: 16 recoverable, 3 unresolved. On corrected Silver,
-- expected: 3 remaining unresolved records.
-- ---------------------------------------------------------------------
WITH order_dates AS (
    SELECT
        order_number,
        MIN(order_date) AS derived_order_date
    FROM silver.crm_sales_transactions
    GROUP BY order_number
    HAVING COUNT(DISTINCT order_date) = 1
)
SELECT
    s.order_number,
    s.product_code,
    s.order_date AS current_order_date,
    o.derived_order_date,
    s.ship_date,
    s.due_date,
    CASE
        WHEN o.derived_order_date IS NULL
            THEN 'Unresolved'
        WHEN o.derived_order_date <= s.ship_date
         AND o.derived_order_date <= s.due_date
            THEN 'Recoverable'
        ELSE 'Needs Review'
    END AS recovery_status
FROM silver.crm_sales_transactions AS s
LEFT JOIN order_dates AS o
    ON s.order_number = o.order_number
WHERE s.order_date IS NULL
ORDER BY s.order_number;

-- ---------------------------------------------------------------------
-- OBS-02B / DQ-06 | Corrected Silver sales reload
-- Status: Manual reload only (disabled)
-- Committed during Step 5.6. Snapshot-specific guard checks 60,398 rows, 3
-- missing dates and total sales of 29,356,250. For an intentional refresh
-- only: review before executing separately.
-- ---------------------------------------------------------------------
-- BEGIN;
--
-- TRUNCATE TABLE silver.crm_sales_transactions;
--
-- INSERT INTO silver.crm_sales_transactions (
--     order_number,
--     product_code,
--     customer_id,
--     order_date,
--     ship_date,
--     due_date,
--     sales_amount,
--     quantity,
--     unit_price
-- )
--
-- WITH cleaned_transactions AS (
--     SELECT
--         order_number,
--         product_code,
--         customer_id,
--
--         CASE
--             WHEN order_date = 0
--                 OR LENGTH(order_date::TEXT) <> 8
--             THEN NULL
--             ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
--         END AS order_date,
--
--         CASE
--             WHEN ship_date = 0
--                 OR LENGTH(ship_date::TEXT) <> 8
--             THEN NULL
--             ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
--         END AS ship_date,
--
--         CASE
--             WHEN due_date = 0
--                 OR LENGTH(due_date::TEXT) <> 8
--             THEN NULL
--             ELSE TO_DATE(due_date::TEXT, 'YYYYMMDD')
--         END AS due_date,
--
--         sales_amount,
--         quantity,
--
--         CASE
--             WHEN unit_price IS NULL OR unit_price = 0
--             THEN sales_amount::NUMERIC / NULLIF(quantity, 0)
--             WHEN unit_price < 0
--             THEN ABS(unit_price)
--             ELSE unit_price
--         END AS cleaned_unit_price
--
--     FROM bronze.crm_sales_transactions
-- ),
--
-- order_dates AS (
--     SELECT
--         order_number,
--         MIN(order_date) AS derived_order_date
--     FROM cleaned_transactions
--     GROUP BY order_number
--     HAVING COUNT(DISTINCT order_date) = 1
--        AND COUNT(DISTINCT customer_id) = 1
-- ),
--
-- final_transactions AS (
--     SELECT
--         c.order_number,
--         c.product_code,
--         c.customer_id,
--
--         CASE
--             WHEN c.order_date IS NULL
--                 AND o.derived_order_date <= c.ship_date
--                 AND o.derived_order_date <= c.due_date
--             THEN o.derived_order_date
--             ELSE c.order_date
--         END AS order_date,
--
--         c.ship_date,
--         c.due_date,
--
--         CASE
--             WHEN c.sales_amount IS NULL
--                 OR c.sales_amount <= 0
--                 OR c.sales_amount IS DISTINCT FROM
--                    c.quantity * c.cleaned_unit_price
--             THEN c.quantity * c.cleaned_unit_price
--             ELSE c.sales_amount
--         END AS sales_amount,
--
--         c.quantity,
--         c.cleaned_unit_price AS unit_price
--
--     FROM cleaned_transactions AS c
--     LEFT JOIN order_dates AS o
--         ON c.order_number = o.order_number
-- )
--
-- SELECT
--     order_number,
--     product_code,
--     customer_id,
--     order_date,
--     ship_date,
--     due_date,
--     sales_amount,
--     quantity,
--     unit_price
-- FROM final_transactions;
--
-- -- Validate the current snapshot before committing
-- DO $$
-- BEGIN
--     IF (
--         SELECT COUNT(*) FROM silver.crm_sales_transactions
--     ) <> 60398
--     OR (
--         SELECT COUNT(*)
--         FROM silver.crm_sales_transactions
--         WHERE order_date IS NULL
--     ) <> 3
--     OR (
--         SELECT SUM(sales_amount)
--         FROM silver.crm_sales_transactions
--     ) IS DISTINCT FROM 29356250
--     THEN
--         RAISE EXCEPTION 'Validation failed. Reload aborted.';
--     END IF;
-- END $$;
--
-- COMMIT;

-- ---------------------------------------------------------------------
-- OBS-02B / DQ-06 | Post-correction sales validation
-- Status: Read-only check
-- Recorded: 60,398 rows; 3 missing dates; 0 date violations; amount
-- 29,356,250; quantity 60,423; 0 calculation mismatches.
-- ---------------------------------------------------------------------
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE order_date IS NULL) AS missing_order_dates,
    COUNT(*) FILTER (
        WHERE order_date > ship_date
           OR order_date > due_date
           OR ship_date > due_date
    ) AS invalid_date_sequences,
    SUM(sales_amount) AS total_sales_amount,
    SUM(quantity) AS total_quantity,
    COUNT(*) FILTER (
        WHERE sales_amount IS DISTINCT FROM
              quantity * unit_price
    ) AS calculation_mismatches
FROM silver.crm_sales_transactions;

-- ---------------------------------------------------------------------
-- OBS-03 | Query 08 — Ages of at least 100
-- Status: Read-only check
-- Recorded at validation date: 22 rows, 0 birth-date mismatches; max age
-- 110. Age changes with CURRENT_DATE.
-- ---------------------------------------------------------------------
SELECT
    s.customer_code,
    b.birth_date AS bronze_birth_date,
    s.birth_date AS silver_birth_date,
    EXTRACT(YEAR FROM AGE(CURRENT_DATE, s.birth_date)) AS customer_age
FROM silver.customer_demographics AS s
LEFT JOIN bronze.customer_demographics AS b
    ON s.customer_code =
        CASE
            WHEN b.customer_code LIKE 'NAS%'
                THEN SUBSTRING(b.customer_code, 4)
            ELSE b.customer_code
        END
WHERE EXTRACT(YEAR FROM AGE(CURRENT_DATE, s.birth_date)) >= 100
ORDER BY customer_age DESC;

-- ---------------------------------------------------------------------
-- LIM-01 | Query 09 — PostgreSQL version
-- Status: Read-only check
-- Recorded: PostgreSQL 18.3.
-- ---------------------------------------------------------------------
SHOW server_version;

-- ---------------------------------------------------------------------
-- LIM-01 | Query 10 — Calendar date validity function test
-- Status: Read-only check
-- Recorded: valid dates and leap-year example passed; invalid calendar
-- dates rejected. Requires pg_input_is_valid().
-- ---------------------------------------------------------------------
SELECT
    raw_date,
    LENGTH(raw_date) AS date_length,
    pg_input_is_valid(raw_date, 'date') AS is_valid_date
FROM (
    VALUES
        ('20130816'),
        ('20130230'),
        ('20131315'),
        ('20130431'),
        ('20240229'),
        ('20230229')
) AS test_dates(raw_date);

-- ---------------------------------------------------------------------
-- LIM-01 | Query 11 — Eight-character calendar date defects
-- Status: Read-only check
-- Recorded: 0 invalid order, ship and due dates.
-- ---------------------------------------------------------------------
SELECT
    COUNT(*) FILTER (
        WHERE LENGTH(order_date::TEXT) = 8
          AND NOT pg_input_is_valid(order_date::TEXT, 'date')
    ) AS invalid_order_dates,
    COUNT(*) FILTER (
        WHERE LENGTH(ship_date::TEXT) = 8
          AND NOT pg_input_is_valid(ship_date::TEXT, 'date')
    ) AS invalid_ship_dates,
    COUNT(*) FILTER (
        WHERE LENGTH(due_date::TEXT) = 8
          AND NOT pg_input_is_valid(due_date::TEXT, 'date')
    ) AS invalid_due_dates
FROM bronze.crm_sales_transactions;

-- ---------------------------------------------------------------------
-- LIM-01 | Deferred defensive date validation — Step 6
-- Status: Deferred / not implemented (disabled)
-- Approved for Step 6; not yet implemented. Apply to order_date, ship_date
-- and due_date in the final procedure.
-- ---------------------------------------------------------------------
-- CASE
--     WHEN order_date = 0
--         OR LENGTH(order_date::TEXT) <> 8
--         OR NOT pg_input_is_valid(order_date::TEXT, 'date')
--     THEN NULL
--     ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
-- END AS order_date

-- ---------------------------------------------------------------------
-- LIM-01 | Optional reproducibility enhancement
-- Status: Deferred / not implemented (disabled)
-- Future alternative only. Requires an explicit reference-date parameter.
-- ---------------------------------------------------------------------
-- CASE
--     WHEN birth_date > p_reference_date THEN NULL
--     ELSE birth_date
-- END AS birth_date

-- ---------------------------------------------------------------------
-- LIM-04 | Query 12 — Metadata completeness
-- Status: Read-only check
-- Recorded: 0 missing dwh_create_date values for each of the six Silver
-- tables.
-- ---------------------------------------------------------------------
SELECT 'crm_customer_master' AS table_name,
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL) AS missing_metadata
FROM silver.crm_customer_master
UNION ALL
SELECT 'crm_product_master',
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL)
FROM silver.crm_product_master
UNION ALL
SELECT 'crm_sales_transactions',
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL)
FROM silver.crm_sales_transactions
UNION ALL
SELECT 'customer_demographics',
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL)
FROM silver.customer_demographics
UNION ALL
SELECT 'customer_location',
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL)
FROM silver.customer_location
UNION ALL
SELECT 'product_category',
       COUNT(*) FILTER (WHERE dwh_create_date IS NULL)
FROM silver.product_category;

-- ---------------------------------------------------------------------
-- DQ-04 | Gold gender reconciliation expression
-- Status: Deferred / not implemented (disabled)
-- CRM-first policy approved as a design assumption; not implemented in
-- Silver or Gold.
-- ---------------------------------------------------------------------
-- CASE
--     WHEN c.gender IN ('Male', 'Female') THEN c.gender
--     WHEN d.gender IN ('Male', 'Female') THEN d.gender
--     ELSE 'Unknown'
-- END AS gender

-- ---------------------------------------------------------------------
-- DQ-04 | Gold gender conflict flag
-- Status: Deferred / not implemented (disabled)
-- Proposed Gold expression; preserve evidence of 57 conflicting source
-- values.
-- ---------------------------------------------------------------------
-- CASE
--     WHEN c.gender IN ('Male', 'Female')
--      AND d.gender IN ('Male', 'Female')
--      AND c.gender <> d.gender
--     THEN TRUE
--     ELSE FALSE
-- END AS gender_conflict_flag

-- ---------------------------------------------------------------------
-- DQ-05 | Temporal product join condition
-- Status: Reference only (not standalone)
-- Prior Step 5.4 join fragment. Do not join historical versions by
-- product_code alone.
-- ---------------------------------------------------------------------
-- LEFT JOIN silver.crm_product_master AS p
--     ON s.product_code = p.product_code
--    AND s.order_date >= p.product_start_date
--    AND (
--        s.order_date <= p.product_end_date
--        OR p.product_end_date IS NULL
--    )

-- ---------------------------------------------------------------------
-- DQ-05 | Sales before earliest product version
-- Status: Read-only check
-- Prior Step 5.4 result: 18,410 affected known-date sales lines. Recompute
-- for the corrected dataset; no new result recorded in Step 5.6.
-- ---------------------------------------------------------------------
WITH first_product_version AS (
    SELECT
        product_code,
        MIN(product_start_date) AS first_start_date
    FROM silver.crm_product_master
    GROUP BY product_code
)
SELECT COUNT(*) AS sales_before_product_start
FROM silver.crm_sales_transactions AS s
INNER JOIN first_product_version AS p
    ON s.product_code = p.product_code
WHERE s.order_date < p.first_start_date;

-- ---------------------------------------------------------------------
-- DQ-05 | Unknown product version key — Gold
-- Status: Deferred / not implemented (disabled)
-- Approved Gold design; not yet implemented. Requires the future product
-- dimension and temporal LEFT JOIN.
-- ---------------------------------------------------------------------
-- COALESCE(p.product_key, -1) AS product_key

-- ---------------------------------------------------------------------
-- DQ-07 | Customer and sales date consistency
-- Status: Read-only check
-- Prior Step 5.5 results: 0 sales before known birth dates, 60,379 sales
-- before customer creation. Post-recovery count 60,395 is expected, not
-- measured.
-- ---------------------------------------------------------------------
SELECT
    COUNT(*) AS total_sales_records,
    COUNT(*) FILTER (
        WHERE s.order_date < d.birth_date
    ) AS sales_before_customer_birth,
    COUNT(*) FILTER (
        WHERE s.order_date < c.customer_create_date
    ) AS sales_before_customer_creation
FROM silver.crm_sales_transactions AS s
LEFT JOIN silver.crm_customer_master AS c
    ON s.customer_id = c.customer_id
LEFT JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code;

-- ---------------------------------------------------------------------
-- DQ-07 | Customer creation and sales date ranges
-- Status: Read-only check
-- Previously observed: sales 2010-12-29 to 2014-01-28; customer creation
-- 2025-10-06 to 2026-01-27.
-- ---------------------------------------------------------------------
SELECT
    'Customer Creation Dates' AS date_type,
    MIN(customer_create_date) AS earliest_date,
    MAX(customer_create_date) AS latest_date
FROM silver.crm_customer_master
UNION ALL
SELECT
    'Sales Order Dates',
    MIN(order_date),
    MAX(order_date)
FROM silver.crm_sales_transactions;

