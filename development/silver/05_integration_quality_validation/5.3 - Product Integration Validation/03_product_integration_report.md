# Step 5.3 — Product Integration Validation

**Project:** PostgreSQL Data Warehouse | Silver Layer  
**Date:** 20 December 2026  
**Status:** Completed — passed with observations  
**Working SQL:** `03_product_integration.sql`

## 1. Objective

Validate the integration of the CRM product master and ERP product category reference before building the Gold product dimension. The focus is relationship integrity, join cardinality, historical version consistency and completeness of the combined dataset.

All checks are read-only. No Silver records were modified. Corrections, if necessary, belong in the transformation logic and will be reviewed in Step 5.6.

## 2. Integration Scope and Grain

| Silver table | Role | Records |
|---|---|---:|
| `silver.crm_product_master` | Product versions | 397 |
| `silver.product_category` | Category reference | 37 |


```mermaid
erDiagram
    CRM_PRODUCT_MASTER }o--|| PRODUCT_CATEGORY : "category_code = product_code"

    CRM_PRODUCT_MASTER {
        int product_id "Version identifier"
        varchar product_code "Product identifier"
        varchar category_code "Category reference"
        date product_start_date
        date product_end_date
    }

    PRODUCT_CATEGORY {
        varchar product_code "Category key"
        varchar category
        varchar subcategory
        varchar maintenance_status
    }
```


- Join key: `p.category_code = c.product_code`.
- Product version grain: one record per `product_id`.
- Product identity: `(category_code, product_code)`.
- Expected relationship: many product versions to one category reference.
- Sales integration and date-aware transaction matching are reserved for Step 5.4.
- Evidence: results supplied or confirmed by the user after executing the queries; no independent database execution was performed by the assistant.

```mermaid
flowchart TD
    A["CRM Product Master<br/>397 product versions<br/><b>category_code</b>"]
    B["Product Category<br/>37 category records<br/><b>product_code</b>"]

    A -->|"Expected Many-to-One (N:1)"| B

    style A fill:#062c28,stroke:#149e91,color:#ffffff
    style B fill:#18181b,stroke:#94a3b8,color:#ffffff
```

## 3. Sequential Validation

### 5.3.1 — Product-to-Category Matching

**Query 01:** Use an INNER JOIN and count matched versions, distinct product IDs and matched category codes.

| Metric | Result |
|---|---:|
| Matched product versions | 397 |
| Matched product IDs | 397 |
| Matched category codes | 37 |

**Status:** Pass. The user confirmed the check; these numeric values are inferred from the later zero-unmapped, zero-unused and cardinality results and the previously validated table counts, rather than a pasted Query 01 output.

### 5.3.2 — Referential Integrity and Orphan Detection

**Queries 02–04:** Use correlated `NOT EXISTS` in both directions. Combine counts with `UNION ALL`; use detail queries to identify individual exceptions.

| Check | Result | Status |
|---|---:|---|
| Unmapped product versions | 0 | Pass |
| Unused category reference records | 0 | Pass |
| Unmapped product details | 0 rows | Pass |
| Unused category details | 0 rows | Pass |

All product versions map to a category. All category reference records are used. An unused category is not inherently invalid, but none were present in this dataset.

### 5.3.3 — Relationship and Cardinality

**Query 05:** LEFT JOIN all product versions to category reference data, then compare joined record count against distinct product IDs.

| Joined records | Unique product IDs | Additional records |
|---:|---:|---:|
| 397 | 397 | 0 |

**Status:** Pass. Combined with the unique category key check from Step 5.1, the result supports the intended many-to-one relationship with no row multiplication or loss.

### 5.3.4 — Historical Product Version Validation

**Query 06:** Measure total product versions, distinct product identities, closed versions and open versions.

| Metric | Observed result |
|---|---:|
| Total product versions | 397 |
| Unique product identities | 295 |
| Closed versions | 102 |
| Open versions | 295 |

**Query 07:** Group by category_code and product_code, and use HAVING to detect identities that do not have exactly one open version.

**Result:** 0 exception rows.

**Why both checks?** Equal global totals alone cannot establish that each product identity has exactly one open version. Group-level validation establishes this invariant.

**Query 08:** Derive the next start date with LEAD, partitioned by product identity and ordered by start date. Compare each end date to the following version's start date minus one day.

| Check | User-confirmed result |
|---|---:|
| Versions inspected | 397 |
| Invalid date ranges | 0 |
| Overlapping versions | 0 |
| Gaps between versions | 0 |
| Incorrect end dates | 0 |

The user confirmed all results matched the expected values.

Example from the integrated preview:

| Product ID | Product code | Cost | Start date | End date |
|---:|---|---:|---|---|
| 212 | HL-U509-R | 12 | 2011-07-01 | 2012-06-30 |
| 213 | HL-U509-R | 14 | 2012-07-01 | 2013-06-30 |
| 214 | HL-U509-R | 13 | 2013-07-01 | NULL |

The historical sequence follows the chosen inclusive-date rule. NULL marks an open/latest observed version; it does not prove that the product is currently sold. Gap-free history is a project-specific transformation rule, not a universal requirement for temporal datasets.

### 5.3.5 — Combined Product Integration

**Query 09:** Preview 10 product records with category, subcategory, maintenance status, cost, line and historical dates using a LEFT JOIN.

The observed sample contains IDs 210–219. It verifies that the expected descriptive attributes are visible and demonstrates historical product versions (IDs 212–217) along with zero-cost records (IDs 210–211).

**Query 10:** Build an integrated CTE and calculate completeness, uniqueness and known quality observations.

| Metric | Observed | Assessment |
|---|---:|---|
| Total records | 397 | Pass |
| Unique product IDs | 397 | Pass |
| Unique product identities | 295 | Pass |
| Unmatched categories | 0 | Pass |
| Missing category | 0 | Pass |
| Missing subcategory | 0 | Pass |
| Missing maintenance status | 0 | Pass |
| Missing product line | 17 | Known missing values |
| Open versions | 295 | Expected |
| Zero product costs | 2 | Review required |

**Status:** Pass with observations. The joined dataset preserves product-version grain and has all category attributes populated.

## 4. Data Quality Observations and Resolution

| Observation | Records | Interpretation / action |
|---|---:|---|
| Missing product line | 17 | Retain NULL under the existing stated mapping policy; no invented classification. |
| Missing product end date | 295 | Expected open versions, one per product identity. Not a quality defect. |
| Zero product cost | 2 | IDs 210 and 211 originally had missing costs; review the Silver COALESCE-to-zero policy in Step 5.6 (existing DQ-01). |

Zero cost and unknown cost have different meanings. The review should reconcile the documented cleaning rule with the actual Silver transformation. No update or new imputation was performed in Step 5.3.

## 5. Final Assessment — 5.3.6

- [x] Product-to-category matching validated.
- [x] Referential integrity and orphan checks passed.
- [x] Relationship cardinality and fan-out checked.
- [x] Historical version distribution and group-level open-version rules validated.
- [x] Historical date continuity validated.
- [x] Combined product dataset validated.
- [x] Known observations recorded for later assessment.

**Conclusion:** Product integration passed with observations. The combined dataset is structurally suitable for preparing the Gold product dimension, subject to the outstanding cost-policy review and subsequent sales-to-product validation.

## 6. Next Step

**5.4 — Sales Integration Validation:** Validate customer and product references in sales, transaction-to-product-version date matching, missing dates, orphan transactions and join cardinality before proceeding to business-rule and final quality assessment.

