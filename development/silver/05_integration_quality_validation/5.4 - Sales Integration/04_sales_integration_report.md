# Step 5.4 — Sales Integration Validation

**Project:** PostgreSQL Data Warehouse | Silver Layer  
**Date:** 20 December 2026  
**Status:** Validation completed — structural checks passed; historical mapping exceptions remain open  
**Working SQL:** `04_sales_integration.sql`

## 1. Objective

Validate sales relationships with the customer and product masters, detect join-induced duplication, evaluate historical product version coverage, investigate exceptions, and reconcile business measures before preparing Gold-layer facts.

This is a read-only validation stage. No Silver records or transformation rules were modified.

## 2. Scope and Grain

| Silver table | Role | Records |
|---|---|---:|
| `silver.crm_sales_transactions` | Sales transaction lines | 60,398 |
| `silver.crm_customer_master` | Customer reference | 18,484 |
| `silver.crm_product_master` | Historical product versions | 397 |

Sales grain: one line per `(order_number, product_code)`, as validated in Step 5.1. Product version grain: `product_id`. Product identity was validated in Step 5.3 as `(category_code, product_code)`.

```mermaid
flowchart TD
    S["crm_sales_transactions<br/>60,398 sales lines"]
    C["crm_customer_master<br/>18,484 customers"]
    P["crm_product_master<br/>397 product versions"]
    S -->|customer_id| C
    S -->|product_code and order_date| P
```

The sales source supplies product_code but not category_code. Code existence is checked separately from temporal version matching; actual query results establish no multiple temporal matches for these sales.

Evidence: pasted or explicitly confirmed results from the user's database; assistant did not independently execute the SQL.

## 3. Sequential Validation

### 5.4.1 — Sales–Customer Mapping

**Queries 01–02:** LEFT JOIN sales to customers; count matched sales lines and distinct customer IDs; use correlated NOT EXISTS in both directions.

| Metric | User-confirmed result |
|---|---:|
| Total sales records | 60,398 |
| Matched sales records | 60,398 |
| Unique sales customers | 18,484 |
| Unmatched sales records | 0 |
| Orphan sales | 0 |
| Customers without sales | 0 |

**Assessment:** Pass. The user confirmed the expected results without pasting a numeric output. A customer without sales is not necessarily a quality defect.

### 5.4.2 — Sales–Product Mapping

**Queries 03–04:** Create a CTE of distinct product codes to avoid joining sales to multiple historical versions. Check orphan sales and unused product codes with NOT EXISTS.

| Metric | Reported result |
|---|---:|
| Total sales lines | 60,398 |
| Matched sales lines by code | 60,398 |
| Unique sales product codes | 130 |
| Unmatched sales lines by code | 0 |
| Orphan sales by product code | 0 |
| Distinct product codes without sales | 165 |

Derived total distinct master product codes: 130 + 165 = 295. An unused product code is not inherently invalid.

**Assessment:** Pass at product-code level. A matching code alone does not establish a valid historical version.

### 5.4.3 — Historical Product Mapping

#### A. Direct JOIN fan-out (Query 05)

Join on product_code alone to inspect how multiple versions affect the sales grain.

| Metric | Observed |
|---|---:|
| Joined rows | 89,818 |
| Distinct sales lines | 60,398 |
| Additional rows | 29,420 |
| Increase in row count | 48.71% |

Example: a sale of 100 joined to three product versions produces three lines and an apparent sum of 300. The actual revenue inflation from the direct join was not measured; the increase in rows must not be interpreted as an equivalent revenue increase.

#### B. Temporal JOIN (Query 06)

```sql
LEFT JOIN silver.crm_product_master AS p
    ON s.product_code = p.product_code
    AND s.order_date >= p.product_start_date
    AND (
        s.order_date <= p.product_end_date
        OR p.product_end_date IS NULL
    )
```

The start and end dates are inclusive. A NULL end date represents the latest/open observed version. A NULL order date cannot satisfy this temporal join.

| Metric | Observed |
|---|---:|
| Total joined rows | 60,398 |
| Matched historical versions | 41,969 |
| Unmatched historical versions | 18,429 |
| Missing order dates | 19 |
| Unmatched with known order dates (derived) | 18,410 |

Temporal coverage: 69.49% of all sales lines. The LEFT JOIN preserves unmatched sales lines, but the version-specific attributes remain NULL.

#### C. Root Cause Investigation 1 — Earliest known product history (Query 07)

Hypothesis: some sales predate the first recorded product version.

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

User confirmed the expected result: **18,410**. Together with 19 missing order dates, this accounts for all 18,429 temporal non-matches. It establishes that the available product version intervals do not cover these sales dates, not that the sales dates are incorrect or that any specific historical cost is known.

#### D. Root Cause Investigation 2 — Scope and impact (Query 08)

| Metric | Observed result |
|---|---|
| Affected sales lines | 18,410 |
| Distinct affected product codes | 119 |
| Earliest affected order | 2010-12-29 |
| Latest affected order | 2013-06-30 |
| Affected sales amount | 8,649,691 |

Derived measures:

- Affected sales lines: 18,410 / 60,398 = 30.48%.
- Affected sold product codes: 119 / 130 = 91.54%.
- Affected sales amount: 8,649,691 / 29,356,250 = 29.46% of total sales amount.
- The 19 missing-order-date sales are excluded from these impact metrics.

This is not an actual revenue loss. It is the risk of excluding legitimate sales when requiring a historical match, or assigning inaccurate historical attributes.

#### E. Root Cause Investigation 3 — Product-level detail (Query 09)

Top 10 affected product codes by transaction count:

| Product code | First start date | Earliest affected sale | Latest affected sale | Affected lines | Affected sales amount |
|---|---|---|---|---:|---:|
| WB-H098 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 1,755 | 8,800 |
| PK-7098 | 2013-07-01 | 2012-12-30 | 2013-06-30 | 1,361 | 2,722 |
| TT-M928 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 1,319 | 6,595 |
| TT-R982 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 1,002 | 4,008 |
| FE-6654 | 2013-07-01 | 2012-12-29 | 2013-06-30 | 887 | 19,514 |
| BC-M005 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 829 | 8,380 |
| BC-R205 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 713 | 6,417 |
| TT-T092 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 593 | 2,965 |
| TI-M823 | 2013-07-01 | 2012-12-28 | 2013-06-30 | 581 | 20,370 |
| TI-M602 | 2013-07-01 | 2012-12-29 | 2013-06-30 | 503 | 15,090 |

The ten sampled products all begin their recorded history on 2013-07-01, but have sales recorded before that date. This sample shows a consistent pattern; it does not imply that all affected products share the same first start date.

#### F. Resolution alternatives discussed

| Option | Approach | Trade-off |
|---|---|---|
| 1 | Drop unmatched sales | Loses legitimate sales and measures |
| 2 | Use latest product version | Attributes may not reflect order-date history |
| 3 | Extend earliest version backward | Invents coverage without supporting source evidence |
| 4 | Preserve sales with unresolved historical mapping | Retains facts; historical attributes may remain unknown |

**User-selected provisional decision: Option 4.** Final decision explicitly deferred to Step 5.6. Preserve original dates and transaction grain, avoid assuming historical cost or other version-dependent values. A Gold-layer unknown-version reference and mapping status were proposed, not implemented or finalized. Known code-level attributes should only be used where their meaning and stability are supported.

### 5.4.4 — Relationship and Cardinality

**Query 10:** Group by the validated sales grain, count matched product IDs and use HAVING COUNT(p.product_id) > 1 to detect multiple historical matches.

Confirmed result: 0 exception rows.

**Query 11:** Join sales to both master tables; compare total joined rows against distinct sales-line keys.

| Metric | User-confirmed result |
|---|---:|
| Total joined rows | 60,398 |
| Distinct sales lines | 60,398 |
| Additional rows | 0 |

**Assessment:** Pass. All sales lines retained without fan-out in this dataset. Historical version coverage remains incomplete.

### 5.4.5 — Combined Sales Integration and Reconciliation

**Query 12:** Inspect 10 integrated rows. The pasted preview showed orders SO43697–SO43706 (2010-12-29 to 2010-12-31), with customer attributes present, sales measures retained and product version attributes NULL. Customer names are not reproduced here because they are unnecessary for the validation evidence.

**Query 13:** Use two aggregate CTEs (original and integrated sales), each returning one row. CROSS JOIN their summaries and subtract integrated measures from original measures.

| Measure | Before join | After join | Difference |
|---|---:|---:|---:|
| Sales lines | 60,398 | 60,398 | 0 |
| Sales amount | 29,356,250 | 29,356,250 | 0 |
| Quantity | 60,423 | 60,423 | 0 |

**Assessment:** Pass. Row count and aggregate sales measures are preserved. Aggregate reconciliation complements the grain and multiple-match checks; identical totals alone would not establish row-level accuracy.

## 4. Final Assessment — 5.4.6

| Check | Status |
|---|---|
| Customer referential integrity | Pass |
| Product code referential integrity | Pass |
| Direct join fan-out | Detected; avoid direct version join |
| Temporal join cardinality | Pass |
| Historical product version coverage | Exception — 18,410 pre-history sales, 19 missing order dates |
| Combined sales grain | Pass |
| Sales and quantity reconciliation | Pass |

### Open observations for Step 5.6

| Issue | Evidence | Proposed action | Status |
|---|---|---|---|
| Incomplete historical product coverage | 18,410 lines, 119 codes, 8,649,691 sales amount | Preserve sales, unresolved version mapping (Option 4) | Provisional; final decision pending |
| Missing order dates | 19 lines, no temporal match | Review existing date cleaning policy and Gold unknown-date/version handling | Open; separate from pre-history issue |

No Silver records were modified. The validation exercise is complete, but it does not establish full historical mapping readiness. Business rules and final issue resolution remain in Steps 5.5 and 5.6.

## 5. Learning

- Code-level existence and temporal version validity are separate checks.
- Direct historical joins can multiply fact rows and distort business metrics.
- Use the fact grain to inspect fan-out and detect multiple matches.
- Use temporal LEFT JOINs to retain sales where history is missing.
- Investigate hypothesis → scope → product-level details before choosing a fix.
- Unknown attributes are more defensible than invented historical values.
- Reconcile row counts and business measures, not just one metric.
- CROSS JOIN is appropriate for two one-row aggregate summaries.

## 6. Documentation and Next Step

All 13 queries from the uploaded working SQL are preserved in order; only section headers, evidence comments and a final assessment were added. Pasted and confirmed results are distinguished. The assistant did not execute the queries against PostgreSQL.

**Next:** 5.5 — Business Rule & Consistency Validation.
