-- =====================================================================
--Project: PostgreSQL Data Warehouse — Silver Layer
--Step 5.3: Product Integration Validation
--Date: 2026-12-20
--Purpose: Validate category mapping, referential integrity, join cardinality,
-- historical product versions and integrated product quality.
--Scope: silver.crm_product_master, silver.product_category.
--Join: crm_product_master.category_code = product_category.product_code.
--Grain: one product version per product_id; product identity is
--       (category_code, product_code).
-- Read-only: no data modifications.

-- =====================================================================
-- =====================================================================
-- Query 01 | 5.3.1 — Product-to-category matching
-- Expected/inferred: 397 matched versions, 397 unique IDs, 37 matched category codes. successful check.
-- =====================================================================
SELECT
    COUNT(*) AS matched_product_records,
    COUNT(DISTINCT p.product_id) AS matched_product_ids,
    COUNT(DISTINCT p.category_code) AS matched_category_codes
FROM silver.crm_product_master AS p
INNER JOIN silver.product_category AS c
    ON p.category_code = c.product_code;

-- =====================================================================
-- Query 02 | 5.3.2 — Unmapped product versions and unused categories
-- Observed: 0 unmapped product versions; 0 unused categories.
-- =====================================================================
SELECT
    'Unmapped Product Versions' AS validation_check,
    COUNT(*) AS total_records
FROM silver.crm_product_master AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.product_category AS c
    WHERE c.product_code = p.category_code
)

UNION ALL

SELECT
    'Unused Categories',
    COUNT(*)
FROM silver.product_category AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_product_master AS p
    WHERE p.category_code = c.product_code
);

-- =====================================================================
-- Query 03 | 5.3.2 — Detail: unmapped product versions
-- Observed: 0 rows.
-- =====================================================================
SELECT
    p.product_id,
    p.product_code,
    p.product_name,
    p.category_code
FROM silver.crm_product_master AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.product_category AS c
    WHERE c.product_code = p.category_code
);

-- =====================================================================
-- Query 04 | 5.3.2 — Detail: unused categories
-- Observed: 0 rows.
-- =====================================================================
SELECT
    c.product_code,
    c.category,
    c.subcategory
FROM silver.product_category AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_product_master AS p
    WHERE p.category_code = c.product_code
);

-- =====================================================================
-- Query 05 | 5.3.3 — Relationship cardinality and join fan-out
-- Observed: 397 joined rows, 397 unique IDs, 0 additional rows.
-- =====================================================================
WITH integrated_products AS (
    SELECT
        p.product_id,
        p.product_code,
        p.category_code
    FROM silver.crm_product_master AS p
    LEFT JOIN silver.product_category AS c
        ON p.category_code = c.product_code
)
SELECT
    COUNT(*) AS total_joined_records,

    COUNT(DISTINCT product_id) AS unique_product_ids,

    COUNT(*) - COUNT(DISTINCT product_id)
        AS additional_records

FROM integrated_products;

-- =====================================================================
-- Query 06 | 5.3.4 — Historical version distribution
-- Observed: 397 total versions, 295 unique product identities, 102 closed, 295 open.
-- =====================================================================
SELECT
    COUNT(*) AS total_product_versions,

    COUNT(DISTINCT (category_code, product_code))
        AS unique_products,

    COUNT(product_end_date) AS closed_versions,

    COUNT(*) FILTER (
        WHERE product_end_date IS NULL
    ) AS open_versions

FROM silver.crm_product_master;

-- =====================================================================
-- Query 07 | 5.3.4 — Exactly one open version per product identity
-- Observed: 0 rows violating the rule.
-- =====================================================================
SELECT
    category_code,
    product_code,
    COUNT(*) AS total_versions,

    COUNT(*) FILTER (
        WHERE product_end_date IS NULL
    ) AS open_versions

FROM silver.crm_product_master
GROUP BY
    category_code,
    product_code
HAVING COUNT(*) FILTER (
    WHERE product_end_date IS NULL
) <> 1;

-- =====================================================================
-- Query 08 | 5.3.4 — Historical date continuity
-- User confirmed expected output: 397 total, 0 invalid ranges, 0 overlaps, 0 gaps, 0 incorrect end dates.
-- =====================================================================
WITH product_versions AS (
    SELECT
        product_id,
        category_code,
        product_code,
        product_start_date,
        product_end_date,

        LEAD(product_start_date) OVER (
            PARTITION BY category_code, product_code
            ORDER BY product_start_date
        ) AS next_start_date

    FROM silver.crm_product_master
)
SELECT
    COUNT(*) AS total_versions,

    COUNT(*) FILTER (
        WHERE product_end_date < product_start_date
    ) AS invalid_date_ranges,

    COUNT(*) FILTER (
        WHERE product_end_date >= next_start_date
    ) AS overlapping_versions,

    COUNT(*) FILTER (
        WHERE product_end_date < next_start_date - 1
    ) AS gaps_between_versions,

    COUNT(*) FILTER (
        WHERE product_end_date IS DISTINCT FROM
              next_start_date - 1
    ) AS incorrect_end_dates

FROM product_versions;

-- =====================================================================
-- Query 09 | 5.3.5 — Integrated product preview
-- Observed: 10 rows, product IDs 210–219; includes historical versions and zero costs.
-- =====================================================================
SELECT
    p.product_id,
    p.product_code,
    p.product_name,
    p.category_code,
    c.category,
    c.subcategory,
    p.product_cost,
    p.product_line,
    c.maintenance_status,
    p.product_start_date,
    p.product_end_date
FROM silver.crm_product_master AS p
LEFT JOIN silver.product_category AS c
    ON p.category_code = c.product_code
ORDER BY p.product_id
LIMIT 10;

-- =====================================================================
-- Query 10 | 5.3.5 — Integrated product quality summary
-- Observed: 397, 397, 295, 0, 0, 0, 0, 17, 295, 2 (in SELECT order).
-- =====================================================================
WITH integrated_products AS (
    SELECT
        p.*,
        c.product_code AS matched_category_code,
        c.category,
        c.subcategory,
        c.maintenance_status
    FROM silver.crm_product_master AS p
    LEFT JOIN silver.product_category AS c
        ON p.category_code = c.product_code
)
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id) AS unique_product_ids,
    COUNT(DISTINCT (category_code, product_code)) AS unique_products,
    COUNT(*) FILTER (WHERE matched_category_code IS NULL) AS unmatched_categories,
    COUNT(*) FILTER (WHERE category IS NULL) AS missing_category,
    COUNT(*) FILTER (WHERE subcategory IS NULL) AS missing_subcategory,
    COUNT(*) FILTER (WHERE maintenance_status IS NULL) AS missing_maintenance_status,
    COUNT(*) FILTER (WHERE product_line IS NULL) AS missing_product_line,
    COUNT(*) FILTER (WHERE product_end_date IS NULL) AS open_versions,
    COUNT(*) FILTER (WHERE product_cost = 0) AS zero_cost_products
FROM integrated_products;

-- 5.3.6 — Final assessment
-- PASS with observations: 17 missing product_line values retained as NULL;
-- 295 NULL product_end_date values are expected for open versions;
-- 2 zero product costs (IDs 210 and 211) require policy review in Step 5.6.
-- Product integration is structurally sound for Gold dimension preparation.
-- Sales-to-product temporal matching is outside this scope (Step 5.4).
-- No Silver records were modified.
