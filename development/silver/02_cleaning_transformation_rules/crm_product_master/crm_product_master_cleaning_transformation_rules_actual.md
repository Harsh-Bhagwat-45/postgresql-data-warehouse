---
title: "Silver Layer — Step 2: Cleaning & Transformation Rules"
table: "bronze.crm_product_master"
status: "Investigation documented; no transformations applied"
---

# SILVER LAYER — STAGE 2
## Cleaning and Transformation Rules
### Table: `bronze.crm_product_master`

## Purpose

Document the Step 1 findings, Step 2 investigations, and evidence-based cleaning/transformation decisions.

**Note:** No Silver table was created and no cleaning or transformation was applied during Step 2. The SQL working file contains investigation queries only.

---

## 1. `product_id` — Unique Identifier

### Findings
- Total rows: **397**
- Non-NULL `product_id` values: **397**
- Unique `product_id` values: **397**
- All values are unique.

### Interpretation
No missing or duplicate product IDs were identified.

### Cleaning rule
**Retain `product_id` as it is. No cleaning or transformation is required.** Keep the column under review during Silver validation.

---

## 2. `product_code` — Repeated Product Codes and Code Split

### Findings
- Non-NULL product codes: **397**
- Distinct product codes: **295**
- Repeated product codes: **77**
- Excess appearances due to repetition: **102**
- For repeated codes, `product_name` and `product_line` remain consistent in the observed investigation; `product_cost` and `product_start_date` can differ.

Example: `CO-MF-FR-M94B-46` occurs across multiple records with the same name and product line, but different costs and start dates.

### Interpretation
Repeated product codes may represent the same product across different periods. The available evidence does not support deduplication.

### Cleaning / transformation rules
1. **Do not deduplicate records based on `product_code`.** Retain repeated records to avoid losing potentially historical information.
2. Split the source `product_code` into `category_code` and a product-code component as a planned Silver transformation.

PostgreSQL expression pattern:

```sql
REPLACE(SUBSTRING(product_code FROM 1 FOR 5), '-', '_') AS category_code,
SUBSTRING(product_code FROM 7) AS product_code
```

### Justification
Repeated records contain differing attributes and may carry period-related information. Deduplication could discard information. The split is a structural transformation based on the observed code format.

---

## 3. `product_name` — Product Name

### Findings
- Total rows: **397**
- Non-NULL product names: **397**
- Unique product names: **295**
- No `product_code` was found with multiple different `product_name` values.
- No leading or trailing whitespace was found.

### Interpretation
No missing names or whitespace issue was identified. Repeated names are consistent with repeated product-code records.

### Cleaning rule
**Retain `product_name` as it is. No cleaning or transformation is required.**

---

## 4. `product_cost` — Missing Cost Values

### Findings
- Non-NULL cost values: **395**
- NULL cost values: **2**
- Minimum cost: **1**
- Maximum cost: **2171**
- Average cost: **434.291**
- No negative product costs were found.
- NULL records:
  - `product_id = 210`, `product_code = CO-RF-FR-R92B-58`
  - `product_id = 211`, `product_code = CO-RF-FR-R92R-58`
- Both records contain other product information.
- Each code appears only once; no alternate non-NULL cost was found.

### Interpretation
The actual costs for these two products are unknown. The average or an assumed value is not evidence-based.

### Cleaning rule
**Retain the two NULL values in `product_cost`. Do not replace them with zero, the average, or an assumed cost.**

### Justification
There is no reliable evidence to determine the actual costs. NULL accurately represents an unknown cost.

---

## 5. `product_line` — Trailing Whitespace and Missing Values

### Findings

| Product line (raw values contain trailing space) | Records |
|---|---:|
| `R ` | 162 |
| `M ` | 112 |
| `S ` | 54 |
| `T ` | 52 |
| NULL | 17 |
| **Total** | **397** |

- 17 records have NULL `product_line`; other product information is available.
- Non-NULL values contain trailing whitespace.
- Example: raw `R ` length is 2; trimmed `R` length is 1.

### Data-quality issue names
- **Inconsistent formatting / trailing whitespace**
- **Missing values (NULLs)**

The categorical code meanings used for business understanding:

| Code | Meaning |
|---|---|
| `R` | Road |
| `M` | Mountain |
| `T` | Touring |
| `S` | Standard |

### Cleaning rules
1. Apply `TRIM()` to non-NULL `product_line` values.
2. Retain all 17 NULL values as NULL. Do not replace with `N/A` or infer the code without evidence.
3. Preserve the codes `R`, `M`, `S`, and `T`; do not expand them into full names as part of this cleaning step.

### Justification
Trimming fixes formatting without changing the code. The missing product-line values cannot be reliably derived from the available attributes.

---

## 6. `product_start_date` — Product Start Date

### Findings
- Non-NULL start dates: **397**
- Unique start dates: **4**
- Minimum: `2003-07-01`
- Maximum: `2013-07-01`

| Start date | Records |
|---|---:|
| `2003-07-01` | 2 |
| `2011-07-01` | 72 |
| `2012-07-01` | 128 |
| `2013-07-01` | 195 |
| **Total** | **397** |

### Interpretation
All start dates are populated. Four distinct date values alone do not establish a data-quality defect.

### Cleaning rule
**Retain `product_start_date` as it is. No cleaning or transformation is required based on current evidence.**

---

## 7. `product_end_date` — Date-Order Inconsistency

### Findings
- Non-NULL end dates: **200**
- NULL end dates: **197**
- Unique non-NULL end dates: **2**
- Minimum: `2007-12-28`
- Maximum: `2008-12-27`

Observed date combinations:

| Start date | End date | Records |
|---|---|---:|
| `2011-07-01` | `2007-12-28` | 72 |
| `2012-07-01` | `2008-12-27` | 128 |
| **Total** | | **200** |

### Finding — Date-order inconsistency
**200 records** have `product_start_date` later than `product_end_date`.

Example:

```text
product_start_date = 2011-07-01
product_end_date   = 2007-12-28
```

This is a **date-order inconsistency / potential invalid date range**. The same pattern appears in repeated and non-repeated product codes. The data itself does not confirm the exact business meaning of the fields or which date, if any, is wrong.

### Options considered

**Option 1 — Swap start date and end date**
- Considered during investigation.
- Not selected because swapping can create overlapping date ranges.

**Option 2 — Derive end date from the next record's start date**
- Proposed approach: `end_date = next record's start_date - 1 day`.
- The latest record would have a NULL end date.
- Illustrative PostgreSQL expression (not applied):

```sql
CAST(product_start_date AS DATE) AS product_start_date,
CAST(
    LEAD(product_start_date) OVER (
        PARTITION BY product_code
        ORDER BY product_start_date
    ) - 1
    AS DATE
) AS product_end_date
```

### Current decision / status
**No date transformation is finalized or applied yet.** The `LEAD()` derivation remains a proposal. Before approving it, the source-field business meaning and the correct partition key/date sequence need confirmation. For now, preserve the original date values and document the inconsistency.

### Justification
The pattern is systematic, but its source meaning is not yet established. Altering dates without confirmation could create incorrect validity periods.

---

## Final Step 2 Summary

| Column | Issue | Rule / Decision |
|---|---|---|
| `product_id` | None identified | Retain as-is; keep under review |
| `product_code` | Repeated codes | Do not deduplicate; retain repetitions; planned split into `category_code` and code component |
| `product_name` | None identified | Retain as-is |
| `product_cost` | 2 NULL values | Replace with 0 .|
| `product_line` | Trailing whitespace; 17 NULLs | `TRIM()` non-NULL values; retain NULLs; preserve codes |
| `product_start_date` | None identified | Retain as-is |
| `product_end_date` | 200 date-order inconsistencies; 197 NULLs | Preserve values for now; date derivation remains unfinalized |

**Step 2 status:** Investigation and decisions are documented. These rules have not been implemented in the Silver layer.
