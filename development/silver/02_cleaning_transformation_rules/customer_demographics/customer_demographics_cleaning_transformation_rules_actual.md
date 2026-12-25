---
title: "Silver Layer — Step 2: Cleaning & Transformation Rules"
table: "bronze.customer_demographics"
status: "Transformations tested and validated in SELECT queries; Silver loading pending"
---

# SILVER LAYER — STAGE 2
## Cleaning and Transformation Rules
### Table: `bronze.customer_demographics`

## Purpose

Document the Step 1 findings, Step 2 investigations, evidence-based cleaning/transformation decisions, and confirmed validation results.

**Note:** Transformation expressions were tested using read-only `SELECT` queries. No permanent Silver table was created or loaded during Step 2. Results below are based on the user's PostgreSQL outputs and confirmations, not an independent database execution.

---

## 1. `customer_code` — Customer Identifier / Master Relationship

### Findings
- Total rows: **18,484**.
- Non-NULL and distinct customer codes: **18,484** each.
- NULL values and duplicate codes: **0** each.
- `AW` group: **7,442** records, length 10; all matched the CRM customer master before transformation.
- `NA` group: **11,042** records, length 13; all unmatched before transformation.
- Initial Step 1 `LEFT JOIN` returned **18,490** rows because the Bronze CRM master contains repeated customer codes. Distinct-code matching was used to avoid treating joined rows as unique customers.

### Step 2 investigation
Sample queries using `LIKE 'NA%'` and `LIKE 'AW%'` with `LIMIT 10` revealed the additional `NAS` prefix in the sampled NA codes.

| Original code | Transformed code |
|---|---|
| `NASAW00011000` | `AW00011000` |
| `NASAW00011001` | `AW00011001` |
| `AW00022042` | `AW00022042` |

### Interpretation
The sampled NA codes contain an additional three-character prefix. Removing `NAS` aligns their format with CRM customer codes. The hypothesis was tested across the full dataset before the rule was finalized.

### Cleaning / transformation rule
Remove the first three characters only when the code starts with `NAS`. Retain other codes unchanged.

```sql
CASE
    WHEN customer_code LIKE 'NAS%' THEN SUBSTRING(customer_code, 4)
    ELSE customer_code
END AS customer_code
```

### Validation results
| Metric | Before | After |
|---|---:|---:|
| Total records | 18,484 | 18,484 |
| Non-NULL codes | 18,484 | 18,484 |
| Distinct codes | 18,484 | 18,484 |
| NULL codes | 0 | 0 |
| Duplicate codes | 0 | 0 |
| Matched distinct codes | 7,442 | 18,484 |
| Unmatched distinct codes | 11,042 | 0 |
| Match rate | 40.26% | 100% |

The post-transformation anti-join returned **zero rows**. All cleaned codes have a matching master code; this does not establish a one-to-one relationship because the Bronze master contains duplicates.

### Justification
The transformation preserves completeness and uniqueness while resolving all unmatched customer codes. No record deletion or deduplication is required for this source table.

### Learning / implementation notes
- `LIKE 'NA%'` is useful for exploring the broad group; `LIKE 'NAS%'` is the precise transformation condition.
- PostgreSQL string positions start at 1. `SUBSTRING(customer_code, 4)` extracts the remainder without requiring `LENGTH(customer_code)`.
- Use a distinct alias such as `cleaned_customer_code` when comparing original and transformed values.
- A subquery allows aggregation over transformed values. `COUNT(*)`, `COUNT(column)` and `COUNT(DISTINCT column)` test row count, completeness and uniqueness respectively.
- `LEFT JOIN` followed by `WHERE m.customer_code IS NULL` is the anti-join pattern used to detect unmatched keys without relying on the inflated total joined-row count.

---

## 2. `birth_date` — Future Date Anomalies

### Findings
- Total and non-NULL dates: **18,484**.
- NULL dates: **0**.
- Earliest date: **1916-02-10**.
- Latest date: **9999-11-20**.
- Future dates: **16** (at the time of investigation).

### Step 2 investigation
The future-date query used `birth_date > CURRENT_DATE` and descending date order. The returned dates were:

| Anomaly group | Records | Observed dates |
|---|---:|---|
| Year 9999 | 4 | 9999-11-20, 9999-09-13, 9999-09-11, 9999-05-10 |
| Year 2980 | 1 | 2980-03-09 |
| Years 2038–2080 | 11 | 2080-03-15, 2066-06-16, 2065-12-12, 2055-01-23, 2050-11-22, 2050-09-07, 2050-07-06, 2050-05-21, 2045-03-03, 2042-02-22, 2038-10-17 |

### Interpretation
Future dates cannot represent actual birth dates at the time of processing. There is insufficient evidence to infer the intended birth year, even for apparent typing errors such as 2980.

### Cleaning / transformation rules
1. Replace dates greater than `CURRENT_DATE` with NULL.
2. Retain all other birth dates unchanged.
3. Do not delete customer records, guess replacement years or impute average birth dates.

```sql
CASE
    WHEN birth_date > CURRENT_DATE THEN NULL
    ELSE birth_date
END AS birth_date
```

### Validation results
| Metric | Before | After |
|---|---:|---:|
| Total records | 18,484 | 18,484 |
| Non-NULL dates | 18,484 | 18,468 |
| NULL dates | 0 | 16 |
| Future dates | 16 | 0 |

### Justification
NULL represents unavailable birth-date information without inventing personal data. All records are preserved. No minimum-age or historical-date cutoff was established during this investigation.

### Learning / implementation notes
- `CURRENT_DATE` makes the check relative to the execution date; future-date counts can change when rerun later.
- `COUNT(*) - COUNT(column)` counts NULL values.
- `COUNT(CASE WHEN condition THEN 1 END)` counts only true conditions because the implicit ELSE is NULL and `COUNT(expression)` ignores NULLs.

---

## 3. `gender` — Category Standardization

### Findings
- Total rows: **18,484**.
- Non-NULL gender values: **17,012**.
- NULL gender values: **1,472**.
- Step 1 reported 8 distinct values; the observed categories and counts are listed below. Exact raw whitespace variants are not enumerated individually in the Step 1 document.

| Original value | Records |
|---|---:|
| `Male` | 8,608 |
| `Female` | 8,391 |
| `M` | 3 |
| `M ` (trailing space) | 1 |
| `F` | 4 |
| `F ` (trailing space) | 1 |
| Whitespace-only | 4 |
| NULL | 1,472 |

### Step 2 investigation
Grouping by `TRIM(gender)` returned the following confirmed distribution:

| Trimmed value | Records |
|---|---:|
| Male | 8,608 |
| Female | 8,391 |
| M | 4 |
| F | 5 |
| Empty string | 4 |
| NULL | 1,472 |

### Interpretation
The source uses full labels and abbreviations for the same categories. Trimming removes surrounding spaces but does not turn an empty string into NULL. Missing or unrecognized values cannot be assigned a gender reliably.

### Cleaning / transformation rules
1. Remove leading and trailing spaces with `TRIM()`.
2. Map `Male` and `M` to `Male`.
3. Map `Female` and `F` to `Female`.
4. Map NULL, empty strings and any other unrecognized values to `Unknown`.

```sql
CASE
    WHEN TRIM(gender) IN ('Male', 'M') THEN 'Male'
    WHEN TRIM(gender) IN ('Female', 'F') THEN 'Female'
    ELSE 'Unknown'
END AS gender
```

### Validation results
| Final category | Expected calculation | Actual |
|---|---|---:|
| Male | 8,608 + 4 | 8,612 |
| Female | 8,391 + 5 | 8,396 |
| Unknown | 1,472 + 4 | 1,476 |
| **Total** | **18,484** | **18,484** |

NULL and empty-string values after transformation: **0**. All output values belong to the three allowed categories.

### Justification
Standardized categories support consistent grouping and reporting. `Unknown` preserves missing or unrecognized information without assigning an unsupported gender.

### Learning / implementation notes
- `TRIM('   ')` returns an empty string; `TRIM(NULL)` returns NULL.
- `IN ('Male', 'M')` is a concise alternative to multiple equality conditions joined by OR.
- NULL does not satisfy either WHEN condition, so the ELSE branch handles it without an explicit `IS NULL` condition.
- The mapping is case-sensitive as written; no additional case normalization was investigated or adopted.

---

## 4. Combined Transformation and Final Table-Level Validation

### Working query vs. final projection
The six-column working query displays each original value beside its cleaned value for comparison. The final projection returns only the three cleaned columns under their original names for future Silver loading.

```sql
SELECT
    CASE
        WHEN customer_code LIKE 'NAS%' THEN SUBSTRING(customer_code, 4)
        ELSE customer_code
    END AS customer_code,
    CASE
        WHEN birth_date > CURRENT_DATE THEN NULL
        ELSE birth_date
    END AS birth_date,
    CASE
        WHEN TRIM(gender) IN ('Male', 'M') THEN 'Male'
        WHEN TRIM(gender) IN ('Female', 'F') THEN 'Female'
        ELSE 'Unknown'
    END AS gender
FROM bronze.customer_demographics;
```

### Final validation results
The user confirmed that the consolidated validation matched the expected results.

| Validation metric | Expected | Confirmed |
|---|---:|---:|
| Total records | 18,484 | 18,484 |
| Unique customer codes | 18,484 | 18,484 |
| NULL customer codes | 0 | 0 |
| NULL birth dates | 16 | 16 |
| Invalid future birth dates | 0 | 0 |
| NULL gender | 0 | 0 |
| Invalid gender | 0 | 0 |

`NOT IN ('Male', 'Female', 'Unknown')` detects non-NULL values outside the allowed categories. NULL values are checked separately.

---

## Final Step 2 Summary

| Column | Issue | Rule / Decision |
|---|---|---|
| `customer_code` | 11,042 unmatched codes; extra NAS prefix | Remove NAS prefix; preserve remaining codes; validate uniqueness and master matching |
| `birth_date` | 16 future dates | Replace future dates with NULL; retain other dates; no imputation |
| `gender` | Abbreviations, whitespace and missing values | Trim; standardize to Male, Female or Unknown |

**Step 2 status:** Investigation, cleaning/transformation decisions and read-only validation completed. Permanent Silver table creation and loading remain pending.
