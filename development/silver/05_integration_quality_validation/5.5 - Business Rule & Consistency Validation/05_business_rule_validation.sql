/*

Project: PostgreSQL Data Warehouse — Silver Layer
Step 5.5: Business Rule & Consistency Validation
Date: 2026-12-21
Scope: customer master, demographics, product master, sales transactions.
Purpose: cross-column, group-level, cross-entity and arithmetic checks;
         investigate evidence-based recovery of missing order dates.
All queries are read-only. Earlier results (5.1–5.4) are reused.
Evidence: user-executed queries and supplied/confirmed results.
No independent database execution by the assistant.

*/
-- =====================================================================
-- Query 01 | 5.5.1 — Customer date consistency
--   result: 18484 total, 16 missing birth dates, 0 birth after creation, 0 future births, 0 future creation dates.
-- =====================================================================
SELECT
    COUNT(*) AS total_customers,

    COUNT(*) FILTER (
        WHERE d.birth_date IS NULL
    ) AS missing_birth_dates,

    COUNT(*) FILTER (
        WHERE d.birth_date > c.customer_create_date
    ) AS birth_date_after_creation,

    COUNT(*) FILTER (
        WHERE d.birth_date > CURRENT_DATE
    ) AS future_birth_dates,

    COUNT(*) FILTER (
        WHERE c.customer_create_date > CURRENT_DATE
    ) AS future_creation_dates

FROM silver.crm_customer_master AS c
LEFT JOIN silver.customer_demographics AS d
    ON c.customer_code = d.customer_code;

-- =====================================================================
-- Query 02 | 5.5.2 — Historical product attribute consistency
--  result: 0 rows with multiple non-NULL names or product lines. COUNT(DISTINCT) ignores NULL.
-- =====================================================================
SELECT
    category_code,
    product_code,
    COUNT(*) AS total_versions,
    COUNT(DISTINCT product_name) AS distinct_names,
    COUNT(DISTINCT product_line) AS distinct_product_lines
FROM silver.crm_product_master
GROUP BY
    category_code,
    product_code
HAVING
    COUNT(DISTINCT product_name) > 1
    OR COUNT(DISTINCT product_line) > 1;

-- =====================================================================
-- Query 03 | 5.5.3 — Sales arithmetic and date rules
-- result: 60398 total, 0 invalid quantity/price/amount, 0 calculation mismatches, 0 order-ship and ship-due violations, 19 missing order dates.
-- =====================================================================
SELECT
    COUNT(*) AS total_sales_records,

    COUNT(*) FILTER (
        WHERE quantity IS NULL OR quantity <= 0
    ) AS invalid_quantity,

    COUNT(*) FILTER (
        WHERE unit_price IS NULL OR unit_price <= 0
    ) AS invalid_unit_price,

    COUNT(*) FILTER (
        WHERE sales_amount IS NULL OR sales_amount <= 0
    ) AS invalid_sales_amount,

    COUNT(*) FILTER (
        WHERE sales_amount IS DISTINCT FROM
              quantity * unit_price
    ) AS calculation_mismatches,

    COUNT(*) FILTER (
        WHERE order_date > ship_date
    ) AS invalid_order_ship_dates,

    COUNT(*) FILTER (
        WHERE ship_date > due_date
    ) AS invalid_ship_due_dates,

    COUNT(*) FILTER (
        WHERE order_date IS NULL
    ) AS missing_order_dates

FROM silver.crm_sales_transactions;

-- =====================================================================
-- Query 04 | 5.5.4 — Order-level attribute consistency
--  result: 0 rows with conflicting non-NULL customer IDs or order/ship/due dates.
-- =====================================================================
SELECT
    order_number,
    COUNT(*) AS total_order_lines,
    COUNT(DISTINCT customer_id) AS distinct_customers,
    COUNT(DISTINCT order_date) AS distinct_order_dates,
    COUNT(DISTINCT ship_date) AS distinct_ship_dates,
    COUNT(DISTINCT due_date) AS distinct_due_dates
FROM silver.crm_sales_transactions
GROUP BY order_number
HAVING
    COUNT(DISTINCT customer_id) > 1
    OR COUNT(DISTINCT order_date) > 1
    OR COUNT(DISTINCT ship_date) > 1
    OR COUNT(DISTINCT due_date) > 1;

-- =====================================================================
-- Query 05 | 5.5.4 — Partially missing order dates
-- Observed: 13 orders containing 16 missing order-date lines with an available date; 3 of 19 missing dates remain unresolved.
-- =====================================================================
SELECT
    order_number,
    COUNT(*) AS total_order_lines,
    COUNT(order_date) AS available_order_dates,
    COUNT(*) - COUNT(order_date) AS missing_order_dates,
    MIN(order_date) AS available_order_date
FROM silver.crm_sales_transactions
GROUP BY order_number
HAVING
    COUNT(order_date) > 0
    AND COUNT(order_date) < COUNT(*);

-- =====================================================================
-- Query 06 | 5.5.4 — Validate candidate date recovery
--  result : 16 candidate records, 0 derived dates after ship date, 0 after due date. Proposal only; not an update.
-- =====================================================================
WITH order_dates AS (
    SELECT
        order_number,
        MIN(order_date) AS derived_order_date
    FROM silver.crm_sales_transactions
    GROUP BY order_number
    HAVING COUNT(DISTINCT order_date) = 1
)
SELECT
    COUNT(*) AS recoverable_records,

    COUNT(*) FILTER (
        WHERE o.derived_order_date > s.ship_date
    ) AS invalid_ship_dates,

    COUNT(*) FILTER (
        WHERE o.derived_order_date > s.due_date
    ) AS invalid_due_dates

FROM silver.crm_sales_transactions AS s
INNER JOIN order_dates AS o
    ON s.order_number = o.order_number
WHERE s.order_date IS NULL;

-- =====================================================================
-- Query 07 | 5.5.5 — Cross-entity dates
-- Observed: 60398 total, 0 sales before known birth date, 60379 sales before customer creation. NULL dates are excluded from comparisons.
-- =====================================================================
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

-- =====================================================================
-- Query 08 | 5.5.5 — Compare customer and sales date ranges
-- Observed: creation 2025-10-06 to 2026-01-27; sales 2010-12-29 to 2014-01-28. Non-overlapping date ranges; source semantics unverified.
-- =====================================================================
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

-- 5.5.6 — Consolidated assessment (see companion report)
-- Business rule checks passed for evaluated non-NULL data.
-- Outstanding: 57 gender conflicts, 2 zero-cost products, 17 missing
-- product lines, 16 missing birth dates, 337 unknown countries,
-- 15 customers missing usable gender in both sources.
-- 19 missing order dates: 16 candidates for recovery; 3 unresolved.
-- 18410 pre-history sales + 19 missing order dates = 18429 unmatched
-- historical versions at the current validation snapshot.
-- Customer creation semantics require review (60379 earlier sales).
-- Proposed date recovery and all final policies deferred to Step 5.6.
-- No Silver records were modified.
