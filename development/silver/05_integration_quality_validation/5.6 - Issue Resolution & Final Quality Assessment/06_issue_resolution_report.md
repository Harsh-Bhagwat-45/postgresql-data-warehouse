# PostgreSQL Data Warehouse — Silver Layer
## Step 5.6 — Issue Resolution and Final Quality Assessment

| Field | Detail |
|---|---|
| Date | 23 December 2026 |
| Companion script | [06_issue_resolution.sql](../scripts/06_issue_resolution.sql) |
| Scope | Findings from Steps 5.1–5.5 across six Silver tables |
| Status | Issue review complete; Silver corrections implemented and validated |
| Pending implementation | Step 6 defensive date validation and consolidated load procedure; Gold reconciliation and historical product mapping |
| Evidence | Recorded SQL execution results and validation reports from Steps 5.1–5.5 |

> This report documents the identified data quality issues, root-cause analysis, implemented corrections, validation results, and remaining limitations. Historical results are retained as pre-correction snapshots. Deferred transformations and expected outcomes are distinguished from implemented changes and observed results.

> The companion SQL script contains the read-only checks and commented reload/reference sections. The approved corrections and deferred logic remain documented below. Reload sections are intentionally disabled to prevent accidental execution.

## 1. Objective & Methodology

Steps 5.1–5.5 identified data quality defects, inconsistencies between transformation rules and implementation, unusual values, and validation limitations. Step 5.6 addresses these findings through targeted Silver corrections, reconciliation of transformation policies, and documented handling of unresolved limitations in the Gold layer.

```mermaid
flowchart TD
    A["Review validation findings"] --> B["Inspect evidence"]
    B --> C{"Type of finding?"}
    C --> D["Correct Silver transformation"]
    C --> E["Accept or reconcile policy"]
    C --> F["Approve Gold handling"]
    C --> G["Document or defer limitation"]
    D --> H["Reload and revalidate"]
    E --> I["Record final decision"]
    F --> I
    G --> I
    H --> I
```

**Principle:** Preserve source meaning, fix reusable transformation logic rather than one-off target values, and avoid inventing missing information.

## 2. Consolidated Issue Register

| ID | Origin | Finding | Final disposition | Status |
|---|---|---|---|---|
| DQ-01 | 5.1, 5.3, 5.5 | Two unknown costs represented as zero | Preserve NULL; correct load and reload | Implemented, validated |
| DQ-02 | 5.1 | M/F vs Male/Female policy mismatch | Keep descriptive values | Approved; Step 2 documentation update pending |
| DQ-03 | 5.1, 5.3 | Product line short codes vs descriptions | Keep descriptive values | Approved; Step 2 documentation update pending |
| OBS-01 | 5.1, 5.2 | CRM NULL vs ERP Unknown gender | Preserve source values; reconcile in Gold | Reviewed; linked to DQ-04 |
| OBS-02 | 5.1, 5.5 | Missing birth and order dates | Retain 16 invalid birth dates as NULL; recover 16 order dates; retain 3 unresolved | Implemented/accepted |
| OBS-03 | 5.1 | Customer age 110 | Accept plausible outliers | Reviewed |
| LIM-01 | 5.1 | Calendar parsing and time-dependent rules | Add defensive date check in Step 6; accept CURRENT_DATE behaviour | Deferred improvement |
| LIM-02 | 5.1 | One-directional reconciliation | Accept existing checks; document coverage limitation | Reviewed |
| LIM-03 | 5.1 | Implementation replay ≠ business correctness | Accept Step 5.5 business checks as complementary evidence | Reviewed |
| LIM-04 | 5.1 | Metadata completeness not previously checked | Check NULL metadata in all six tables | Passed |
| DQ-04 | 5.2 | 57 CRM/ERP gender conflicts | CRM-first Gold policy; retain conflict evidence | Approved; Gold pending |
| DQ-05 | 5.4 | Product history does not cover all sales dates | Preserve sales; unknown version reference in Gold | Approved; Gold pending |
| DQ-06 | 5.4, 5.5 | 19 missing order dates | Same resolution as OBS-02 Case B | Implemented, validated |
| DQ-07 | 5.5 | Customer creation date semantics | Preserve dates; document ambiguity | Accepted |

DQ-05–DQ-07 are tracking identifiers assigned during Step 5.6. OBS-02 and DQ-06 describe the same order-date correction, not separate changes.

---

## 3. Step 5.1 — Table-Level Findings

### 3.1 DQ-01 — Missing Product Cost

#### Problem and impact

Two raw missing product costs were converted to zero despite the original policy to preserve NULL. Zero implies a known zero cost; NULL represents unavailable cost. Standard SQL aggregates already handle NULL: SUM and AVG ignore NULL inputs (SUM returns NULL when no non-NULL input exists); COUNT(column) counts non-NULL values. Substituting zero affects AVG, MIN, cost completeness and profit calculations.

#### Query 01 — Inspect affected records

```sql
SELECT
    b.product_id,
    b.product_name,
    b.product_cost AS bronze_cost,
    s.product_cost AS silver_cost
FROM bronze.crm_product_master AS b
INNER JOIN silver.crm_product_master AS s
    ON b.product_id = s.product_id
WHERE b.product_cost IS NULL;
```

| Product ID | Bronze cost | Silver cost (before) |
|---:|---|---:|
| 210 | NULL | 0 |
| 211 | NULL | 0 |

#### Resolution and transformation change

Missing costs are retained as NULL to preserve their original business meaning. The nullable Silver column is `product_cost INTEGER`. The final load SELECT uses the raw `product_cost` directly instead of a COALESCE-to-zero expression.

```sql
-- Previous behaviour: represent missing costs as zero
COALESCE(product_cost, 0) AS product_cost

-- Approved replacement
product_cost
```

The first expression illustrates the previously documented zero-substitution behaviour. The corrected transformation preserves the original cost without replacing missing values. All other transformation rules remain unchanged.

#### Corrected product load SQL

The corrected INSERT is shown with the recommended transactional refresh pattern. The existing table definition is preserved without a DROP operation.

```sql
BEGIN;

TRUNCATE TABLE silver.crm_product_master;

INSERT INTO silver.crm_product_master (
    product_id,
    category_code,
    product_code,
    product_name,
    product_cost,
    product_line,
    product_start_date,
    product_end_date
)
SELECT
    product_id,
    REPLACE(SUBSTRING(product_code FROM 1 FOR 5), '-', '_')
        AS category_code,
    SUBSTRING(product_code FROM 7) AS product_code,
    product_name,
    product_cost,
    CASE
        WHEN TRIM(product_line) = 'R' THEN 'Road'
        WHEN TRIM(product_line) = 'M' THEN 'Mountain'
        WHEN TRIM(product_line) = 'S' THEN 'Standard'
        WHEN TRIM(product_line) = 'T' THEN 'Touring'
        ELSE TRIM(product_line)
    END AS product_line,
    product_start_date,
    LEAD(product_start_date) OVER (
        PARTITION BY product_code
        ORDER BY product_start_date
    ) - 1 AS product_end_date
FROM bronze.crm_product_master;

-- Run the following validations in the same transaction if refreshing again.
-- COMMIT only if they pass; otherwise ROLLBACK.
```

#### Query 02 — Inspect missing costs (detail check)

```sql
SELECT
    product_id,
    product_name,
    product_cost
FROM silver.crm_product_master
WHERE product_cost IS NULL;
```

Expected affected product IDs: 210 and 211. The detail output was not separately recorded; the aggregate and reconciliation checks below establish the corrected cost results.

#### Query 03 — Record count and cost quality

```sql
SELECT
    COUNT(*) AS total_records,
    COUNT(product_cost) AS known_costs,
    COUNT(*) FILTER (WHERE product_cost IS NULL) AS missing_costs,
    COUNT(*) FILTER (WHERE product_cost = 0) AS zero_costs,
    COUNT(*) FILTER (WHERE product_cost < 0) AS negative_costs
FROM silver.crm_product_master;
```

| Metric | Before | After |
|---|---:|---:|
| Product versions | 397 | 397 |
| Known costs | 397 | 395 |
| Missing costs | 0 | 2 |
| Zero costs | 2 | 0 |
| Negative costs | 0 | 0 |

#### Query 04 — Cost reconciliation

```sql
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
```

**Result:** 0 rows. FULL OUTER JOIN checks both directions, and IS DISTINCT FROM compares values safely including NULL. The product-cost correction is closed.

### 3.2 DQ-02 — Customer Gender Standardization

The original short-code policy differed from the implemented descriptive values. The existing descriptive-value transformation is retained as the final policy.

#### Query 05 — Inspect gender distribution (prior validation results)

```sql
SELECT
    gender,
    COUNT(*) AS total_customers
FROM silver.crm_customer_master
GROUP BY gender
ORDER BY total_customers DESC;
```

| Gender | Prior validated count |
|---|---:|
| Male | 7,067 |
| Female | 6,848 |
| NULL | 4,569 |

**Decision:** M → Male, F → Female, missing → NULL. No reload or SQL change. Reconcile Step 2 documentation. The distribution is based on the preceding validation snapshot; no new execution result was recorded.

### 3.3 DQ-03 — Product Line Standardization

| Source | Approved Silver value |
|---|---|
| R | Road |
| M | Mountain |
| S | Standard |
| T | Touring |
| NULL | NULL |

The approved CASE expression is already included in the corrected product load SQL in §3.1. No additional query, transformation modification or reload was required for this policy decision. Update Step 2 documentation to match implementation.

### 3.4 OBS-01 — Gender Completeness

CRM has 4,569 NULL genders and ERP has 1,476 Unknown genders. Each representation follows its source-specific policy. Step 5.2 already established the cross-source classification. Retain both Silver source attributes; do not overwrite either. Consolidation belongs to Gold (see DQ-04 in §4).

### 3.5 OBS-02 Case A — Missing Birth Dates

#### Query 06 — Compare source and target

```sql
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
```

An INNER JOIN would include only matched source and target records. A Silver-driven LEFT JOIN preserves all affected target rows, including any without a source match.

| Finding | Actual count |
|---|---:|
| Silver missing birth dates | 16 |
| Matching Bronze records | 16 |
| Bronze future dates | 16 |
| Bronze NULL dates in affected rows | 0 |
| Valid source dates lost in affected rows | 0 |

Sample original invalid birth years: 2038, 2050, 2066, 2980 and 9999.

Existing transformation:

```sql
CASE
    WHEN birth_date > CURRENT_DATE THEN NULL
    ELSE birth_date
END AS birth_date
```

**Decision:** All 16 NULLs are intentional results of cleaning invalid future birth dates; retain NULL. No new correction or reload.

### 3.6 OBS-02 Case B / DQ-06 — Missing Order Dates

#### Problem and evidence-based recovery

One order can contain several product lines. Some lines may have a missing date while other lines within the same order provide an unambiguous date.

```mermaid
flowchart LR
    A["19 missing order dates"] --> B["Same-order evidence"]
    B --> C["16 recoverable lines / 13 orders"]
    B --> D["3 unresolved lines / 2 orders"]
    C --> E["Validate against ship and due dates"]
    E --> F["Recover date in reusable load"]
    D --> G["Retain NULL"]
```

#### Query 07 — Inspect recovery candidates and unresolved records

```sql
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
```

Actual candidate groups:

| Order | Recoverable lines | Derived date |
|---|---:|---|
| SO64338 | 1 | 2013-08-16 |
| SO64340 | 2 | 2013-08-16 |
| SO64377 | 2 | 2013-08-17 |
| SO64379 | 1 | 2013-08-17 |
| SO64381 | 1 | 2013-08-17 |
| SO64623 | 1 | 2013-08-20 |
| SO64624 | 1 | 2013-08-20 |
| SO64625 | 1 | 2013-08-20 |
| SO64743 | 1 | 2013-08-22 |
| SO64744 | 1 | 2013-08-22 |
| SO65337 | 1 | 2013-08-29 |
| SO65338 | 1 | 2013-08-29 |
| SO69215 | 2 | 2013-10-26 |
| **Total** | **16** | |

| Unresolved order | Product code |
|---|---|
| SO64339 | TI-R628 |
| SO64339 | TT-R982 |
| SO65340 | TT-T092 |

**Decision:** Preserve existing dates; recover missing dates only from one consistent known date in the same order, with consistent customer identity and valid candidate chronology. Keep the other three NULL. No date is invented from shipping or due dates.

#### Updated transformation flow

```mermaid
flowchart TD
    A["Bronze sales"] --> B["cleaned_transactions: dates and unit price"]
    B --> C["order_dates: group by order, one known date and customer"]
    B --> D["final_transactions"]
    C -->|"LEFT JOIN"| D
    D --> E["Recover missing order date; correct sales amount"]
    E --> F["INSERT into Silver sales"]
```

#### Final reload script (committed)

The transactional reload includes an automatic validation guard for the current dataset snapshot. The final INSERT is essential: TRUNCATE followed by a SELECT alone would leave the target empty on COMMIT. The guard is for the current dataset only; future general-purpose loads should use appropriate dynamic quality rules, not fixed snapshot counts.

```sql
BEGIN;

TRUNCATE TABLE silver.crm_sales_transactions;

INSERT INTO silver.crm_sales_transactions (
    order_number,
    product_code,
    customer_id,
    order_date,
    ship_date,
    due_date,
    sales_amount,
    quantity,
    unit_price
)

WITH cleaned_transactions AS (
    SELECT
        order_number,
        product_code,
        customer_id,

        CASE
            WHEN order_date = 0
                OR LENGTH(order_date::TEXT) <> 8
            THEN NULL
            ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
        END AS order_date,

        CASE
            WHEN ship_date = 0
                OR LENGTH(ship_date::TEXT) <> 8
            THEN NULL
            ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
        END AS ship_date,

        CASE
            WHEN due_date = 0
                OR LENGTH(due_date::TEXT) <> 8
            THEN NULL
            ELSE TO_DATE(due_date::TEXT, 'YYYYMMDD')
        END AS due_date,

        sales_amount,
        quantity,

        CASE
            WHEN unit_price IS NULL OR unit_price = 0
            THEN sales_amount::NUMERIC / NULLIF(quantity, 0)
            WHEN unit_price < 0
            THEN ABS(unit_price)
            ELSE unit_price
        END AS cleaned_unit_price

    FROM bronze.crm_sales_transactions
),

order_dates AS (
    SELECT
        order_number,
        MIN(order_date) AS derived_order_date
    FROM cleaned_transactions
    GROUP BY order_number
    HAVING COUNT(DISTINCT order_date) = 1
       AND COUNT(DISTINCT customer_id) = 1
),

final_transactions AS (
    SELECT
        c.order_number,
        c.product_code,
        c.customer_id,

        CASE
            WHEN c.order_date IS NULL
                AND o.derived_order_date <= c.ship_date
                AND o.derived_order_date <= c.due_date
            THEN o.derived_order_date
            ELSE c.order_date
        END AS order_date,

        c.ship_date,
        c.due_date,

        CASE
            WHEN c.sales_amount IS NULL
                OR c.sales_amount <= 0
                OR c.sales_amount IS DISTINCT FROM
                   c.quantity * c.cleaned_unit_price
            THEN c.quantity * c.cleaned_unit_price
            ELSE c.sales_amount
        END AS sales_amount,

        c.quantity,
        c.cleaned_unit_price AS unit_price

    FROM cleaned_transactions AS c
    LEFT JOIN order_dates AS o
        ON c.order_number = o.order_number
)

SELECT
    order_number,
    product_code,
    customer_id,
    order_date,
    ship_date,
    due_date,
    sales_amount,
    quantity,
    unit_price
FROM final_transactions;

-- Validate the current snapshot before committing
DO $$
BEGIN
    IF (
        SELECT COUNT(*) FROM silver.crm_sales_transactions
    ) <> 60398
    OR (
        SELECT COUNT(*)
        FROM silver.crm_sales_transactions
        WHERE order_date IS NULL
    ) <> 3
    OR (
        SELECT SUM(sales_amount)
        FROM silver.crm_sales_transactions
    ) IS DISTINCT FROM 29356250
    THEN
        RAISE EXCEPTION 'Validation failed. Reload aborted.';
    END IF;
END $$;

COMMIT;
```

The read-only preview uses the same three CTEs without TRUNCATE or INSERT and aggregates `final_transactions`. No separate preview output was recorded. The reload was committed, followed by the revalidation below. PostgreSQL transaction rollback protects the old target if the guard fails before commit. The existing date parser is retained until LIM-01 is implemented.

#### Post-correction revalidation

```sql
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
```

| Metric | Before | After | Assessment |
|---|---:|---:|---|
| Sales lines | 60,398 | 60,398 | Pass |
| Missing order dates | 19 | 3 | Improved |
| Invalid date sequences | 0 | 0 | Pass |
| Sales amount | 29,356,250 | 29,356,250 | Pass |
| Quantity | 60,423 | 60,423 | Pass |
| Arithmetic mismatches | 0 | 0 | Pass |

Recovery rate: 16 / 19 = **84.21%**. Order-date completeness rose from 99.9685% to 99.9950%.

The aggregate checks confirm preservation of tested totals and date/arithmetic rules; they are not a full independent row-by-row audit. Final temporal product coverage must be recomputed using the recovered dates.

### 3.7 OBS-03 — Unusual Age

#### Query 08 — Inspect ages of at least 100

```sql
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
```

| Age | Count |
|---:|---:|
| 100 | 3 |
| 101 | 2 |
| 102 | 2 |
| 103 | 3 |
| 104 | 3 |
| 106 | 1 |
| 107 | 2 |
| 108 | 2 |
| 109 | 3 |
| 110 | 1 |
| **Total** | **22** |

All 22 compared birth dates matched Bronze (0 mismatches). Age was calculated at execution date, not at the time of sale. The 100-year threshold was investigative, not a validity rule.

**Decision:** Unusual does not mean invalid. Preserve all birth dates; source correctness is not independently verified.

### 3.8 LIM-01 — Date Conversion & Reproducibility

#### Part A — Defensive calendar validation

Existing parsing checks zero and length. Eight digits alone do not establish a valid calendar date.

**Query 09 — Database version:**

```sql
SHOW server_version;
```

Result: PostgreSQL 18.3.

**Query 10 — Function test:**

```sql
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
```

| Raw date | Valid? |
|---|---|
| 20130816 | True |
| 20130230 | False |
| 20131315 | False |
| 20130431 | False |
| 20240229 | True |
| 20230229 | False |

**Query 11 — Inspect eight-character source dates:**

```sql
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
```

Result: 0, 0, 0. No additional invalid eight-character calendar dates were found in this snapshot.

**Approved deferred replacement — Step 6 (not yet implemented):**

```sql
CASE
    WHEN order_date = 0
        OR LENGTH(order_date::TEXT) <> 8
        OR NOT pg_input_is_valid(order_date::TEXT, 'date')
    THEN NULL
    ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
END AS order_date
```

Apply equivalent checks to ship_date and due_date. The demonstrated guard works for the tested YYYYMMDD values; future inputs with unexpected formats should also be checked as part of the load contract. No immediate reload was required.

#### Part B — CURRENT_DATE dependency

The birth date validation uses CURRENT_DATE. Reprocessing identical raw data on different dates can therefore change results. The existing behaviour is retained for the current batch-processing project.

A future optional alternative, not executed:

```sql
CASE
    WHEN birth_date > p_reference_date THEN NULL
    ELSE birth_date
END AS birth_date
```

A controlled processing date and load-date record would improve reproducibility for historical replay. No additional parameter or procedure was created at this stage.

### 3.9 LIM-02 — Bidirectional Reconciliation

A source-to-target LEFT JOIN can find missing/changed target records but cannot alone find target-only rows. Prior row counts and uniqueness checks provided supporting evidence. The cost reconciliation in Query 04 already used a FULL OUTER JOIN. A complete bidirectional audit of all six tables is outside the current validation scope and remains deferred.

No additional SQL was executed for this limitation. Full bidirectional coverage has not been established.

### 3.10 LIM-03 — Transformation Verification

Replaying the implemented transformation tests implementation agreement, not the correctness of the business policy. Step 5.5 independently checked business rules such as sales arithmetic and date consistency. These checks and the Step 5.6 decisions are complementary.

No additional SQL executed; existing evidence accepted.

### 3.11 LIM-04 — Metadata Completeness

#### Query 12 — Check DWH creation metadata

```sql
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
```

**Result:** 0 missing metadata values in each of the six tables. This is a completeness check, not an audit of timestamp accuracy or freshness.

---

## 4. Step 5.2 — Customer Integration | DQ-04

The three customer tables had already passed key matching, referential integrity and cardinality checks. The preceding reconciliation results establish the basis for the final customer integration policy.

| Source combination | Customers | Approved Gold result |
|---|---:|---|
| Both known and consistent | 12,397 | CRM / agreed value |
| CRM missing; ERP known | 4,554 | ERP |
| ERP Unknown; CRM known | 1,461 | CRM |
| Both known and conflicting | 57 | CRM; retain conflict evidence |
| Both missing | 15 | Unknown |
| **Total** | **18,484** | |

Conflict evidence: 17 CRM Male/ERP Female and 40 CRM Female/ERP Male. CRM-first precedence is adopted as a project design assumption based on the reference architecture; the actual authoritative source has not been established.

### Approved Gold transformation (proposed, not executed)

```sql
CASE
    WHEN c.gender IN ('Male', 'Female') THEN c.gender
    WHEN d.gender IN ('Male', 'Female') THEN d.gender
    ELSE 'Unknown'
END AS gender
```

Suggested explicit conflict flag for preserving the approved policy's evidence (implementation deferred to Gold):

```sql
CASE
    WHEN c.gender IN ('Male', 'Female')
     AND d.gender IN ('Male', 'Female')
     AND c.gender <> d.gender
    THEN TRUE
    ELSE FALSE
END AS gender_conflict_flag
```

Here c is `silver.crm_customer_master`, d is `silver.customer_demographics`, joined on customer_code. Preserve both original source attributes in Silver.

| Metric | CRM actual | Gold expected |
|---|---:|---:|
| Customers | 18,484 | 18,484 |
| Known gender | 13,915 | 18,469 |
| Missing/Unknown | 4,569 | 15 |
| Completeness | 75.28% | 99.92% |

Completeness is not proof of the correct gender for the 57 conflicting customers. Gold values and flag have not yet been materialized. Retain 337 Unknown countries and 16 intentional NULL birth dates. No Silver modification or reload for DQ-04.

## 5. Step 5.3 — Product Integration

| Observation | Records | Resolution |
|---|---:|---|
| Missing product line | 17 | Preserve NULL |
| Open product versions | 295 | Expected; NULL end date is not a defect |
| Two zero costs | 2 before correction | Resolved under DQ-01 |

Prior integration established 397 product versions, 295 product identities, 102 closed versions, 295 open versions and full category mapping, with no detected overlaps, invalid ranges or gaps under the chosen project date rule. The cost correction did not change the historical date transformation. No additional product integration changes were required.

## 6. Step 5.4 — Sales Integration | DQ-05 & DQ-06

### Historical product version coverage

Original Step 5.4 results (before date recovery):

| Metric | Rows |
|---|---:|
| Sales lines | 60,398 |
| Direct product-code join rows (fan-out) | 89,818 |
| Historical version matches | 41,969 |
| Unmatched historical versions | 18,429 |
| Known-date sales before product history | 18,410 |
| Missing order dates | 19 |

18,410 known-date lines across 119 product codes had sales amount 8,649,691. That is a historical coverage limitation, not actual lost revenue.

Previously used temporal join (reference from 5.4; not rerun here):

```sql
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code
   AND s.order_date >= p.product_start_date
   AND (
       s.order_date <= p.product_end_date
       OR p.product_end_date IS NULL
   )
```

The prior root-cause query established sales before earliest available history:

```sql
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
```

**Approved solution — Option 4:** retain every sale, preserve dates and avoid assigning fabricated historical cost or attributes. In Gold, use a designated unknown product-version member with key -1, preserve original product code and track mapping status. The exact dimension design is deferred to Gold.

```mermaid
flowchart TD
    A["Sales line"] --> B{"Date-aware product match?"}
    B -->|Yes| C["Actual product surrogate key"]
    B -->|No| D["Unknown version key -1"]
    C --> E["Preserve fact row"]
    D --> E
```

Proposed expression after a temporal LEFT JOIN to the future dimension (not executed):

```sql
COALESCE(p.product_key, -1) AS product_key
```

A single unknown member does not provide product-level attributes for unmatched history. Preserve the source product code for code-level analysis; historical cost/profit measures should remain unknown when the true cost is unavailable. Avoid treating unknown costs as zero.

**DQ-06:** Order-date recovery already implemented under OBS-02 Case B. Three dates remain NULL. Historical match counts must be recomputed now that 16 dates have been recovered; no updated temporal result was measured here. No additional Silver modification for DQ-05.

## 7. Step 5.5 — Business Rules | DQ-07

### Customer creation date semantics

The earlier Step 5.5 queries compared sales order dates with customer creation dates and birth dates.

Previously executed queries (reused evidence; not rerun in 5.6):

```sql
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
```

```sql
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
```

| Date type | Earliest | Latest |
|---|---|---|
| Sales order | 2010-12-29 | 2014-01-28 |
| Customer creation | 2025-10-06 | 2026-01-27 |

Original validation: 60,379 known-date sales preceded customer creation; 19 sales dates were missing; 0 evaluated sales-before-birth violations. The ranges are disjoint. After date recovery, 60,395 is the expected count of sales before customer creation, not a re-executed result.

A CRM record creation/migration date is a plausible explanation, not a verified fact. **Decision:** preserve original dates; document ambiguous semantics; do not use customer_create_date as a verified registration date or silently modify dates. No reload required.

Other Step 5.5 observations were handled in preceding sections, including order recovery, cost policy, gender conflicts and missing product history.

---

## 8. Final Quality Assessment

### Measured improvements and preservation

| Metric | Before | After / present status |
|---|---:|---|
| Silver product versions | 397 | 397 |
| Incorrect zero costs | 2 | 0 |
| Missing product costs | 0 | 2 (unknown costs retained) |
| Sales lines | 60,398 | 60,398 |
| Missing order dates | 19 | 3 |
| Sales amount | 29,356,250 | 29,356,250 |
| Sales quantity | 60,423 | 60,423 |
| Sales arithmetic mismatches | 0 | 0 |
| Invalid sales date sequences | 0 | 0 |
| Missing birth dates | 16 | 16 intentionally retained |
| Missing DWH metadata | Not checked | 0 per table |
| Cross-source gender conflicts | 57 | Preserved; Gold policy approved |
| Historical product coverage | Incomplete | Revalidate with recovered dates in Gold |

**Important:** Retaining NULL for unknown costs improves semantic correctness, even though completeness decreases. The date recovery improves completeness without inventing data. The tested counts and totals confirm no loss on those measures, not a full row-level audit.

### Remaining implementation work

- [x] Review all five validation reports and all ten Step 5.1 findings.
- [x] Correct product cost handling and confirm source-to-target reconciliation.
- [x] Integrate evidence-based order-date recovery into the load; reload and verify results.
- [x] Agree policy for source gender and historical product version handling.
- [x] Accept and document known observations and validation limitations.
- [ ] Reconcile Step 2 documents for descriptive gender and product line policies.
- [ ] Step 6: integrate the defensive calendar-date check and create the consolidated Silver load procedure. It was not yet created at the time of this report.
- [ ] Step 6: run appropriate final load checks; avoid hardcoding snapshot counts in a general-purpose procedure.
- [ ] Gold: implement CRM-first gender resolution with conflict evidence.
- [ ] Gold: implement temporal product mapping with unknown-version handling and recheck actual mapping coverage.

## 9. Technical Learnings

| Learning | Practical application |
|---|---|
| NULL vs zero | Preserve unknown costs; avoid misleading profit and average cost |
| LEFT JOIN selection | Preserve every affected Silver row during root-cause inspection |
| FULL OUTER JOIN + IS DISTINCT FROM | Detect missing, extra and changed costs safely |
| Evidence-based imputation | Recover 16 order dates only from consistent same-order evidence |
| GROUP BY + HAVING | Verify one known date and one distinct customer per order |
| CTE chaining | Separate initial cleaning, order-level evidence and final transformation |
| Transactional refresh | TRUNCATE + INSERT, validate, then COMMIT or ROLLBACK |
| Outlier vs invalid | Preserve plausible ages rather than delete unusual values |
| Defensive loading | Validate calendar input, not only length |
| Data semantics | Understand what dates and attributes mean before correcting them |
| Temporal joins | Preserve fact grain without historical fan-out |
| Unknown dimension member | Preserve legitimate sales without inventing historical attributes |
| Scope control | Correct necessary issues; document limitations and defer enhancements |

## 10. Related Validation Reports

- Step 5.1 — Table-Level Data Quality Validation
- Step 5.2 — Customer Integration Validation
- Step 5.3 — Product Integration Validation
- Step 5.4 — Sales Integration Validation
- Step 5.5 — Business Rule and Consistency Validation (21 December 2026)
- Step 5.6 — Issue-resolution SQL scripts, recorded validation results, and documented transformation policies.

**Conclusion:** Step 5.6 has addressed all findings within the defined Silver validation scope. Required data corrections have been implemented, and the corresponding validation checks passed. Remaining limitations and deferred transformations are documented for Silver finalization and Gold implementation.
