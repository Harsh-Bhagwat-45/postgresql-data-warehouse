---
title: "Silver Layer — Step 2: Cleaning & Transformation Rules"
table: "bronze.customer_location"
status: "Transformations tested and validated in SELECT queries; Silver loading pending"
---

# SILVER LAYER — STAGE 2
## Cleaning and Transformation Rules
### Table: `bronze.customer_location`

## Purpose

Document Step 1 findings, Step 2 investigations, evidence-based transformation decisions and confirmed validation results.

**Note:** All transformations were tested using read-only SELECT queries. Results are based on the user's PostgreSQL outputs and confirmations, not independent database execution. Permanent Silver loading remains pending.

---

## 1. `customer_code` — Customer Identifier / Master Relationship

### Findings
- Total, non-NULL and distinct codes: **18,484** each.
- NULL and duplicate codes: **0** each.
- All location codes have prefix `AW` and length 11.
- Normal AW codes in the Bronze CRM master have length 10.
- Initial exact matching: **0 matched**, **18,484 unmatched**.

### Step 2 investigation
Sample queries with LIMIT 10 confirmed an additional hyphen after AW in the location codes.

| Original code | Transformed code |
|---|---|
| `AW-00011000` | `AW00011000` |
| `AW-00011001` | `AW00011001` |
| `AW-00011009` | `AW00011009` |

### Interpretation
The extra hyphen explains the observed format mismatch. Full-data validation confirmed that removing hyphens preserves unique codes and resolves all unmatched codes against the Bronze master.

### Cleaning / transformation rule
Remove hyphens using `REPLACE()`; preserve the remaining characters.

```sql
REPLACE(customer_code, '-', '') AS customer_code
```

### Validation results
| Metric | Before | After |
|---|---:|---:|
| Total records | 18,484 | 18,484 |
| Non-NULL codes | 18,484 | 18,484 |
| Distinct codes | 18,484 | 18,484 |
| NULL codes | 0 | 0 |
| Duplicate codes | 0 | 0 |
| Minimum length | 11 | 10 |
| Maximum length | 11 | 10 |
| Matched location codes | 0 | 18,484 |
| Unmatched location codes | 18,484 | 0 |
| Match rate | 0% | 100% |

The NOT EXISTS query returned an unmatched count of **0**. This establishes key existence, not a one-to-one relationship, because the Bronze master contains repeated codes.

### Justification
No deletion or deduplication is required. The transformation preserves completeness and uniqueness while aligning the source key format with the master.

### Learning / implementation notes
- `REPLACE(customer_code, '-', ' ')` replaces a hyphen with a space; `''` removes it. The first attempt used a space and retained length 11.
- The first aggregate validation referenced the original `customer_code` instead of `cleaned_customer_code`. Validate the transformed alias in the outer query.
- `COUNT(*)`, `COUNT(column)` and `COUNT(DISTINCT column)` check row count, completeness and uniqueness respectively.
- `MIN(LENGTH(...))` and `MAX(LENGTH(...))` verify the resulting length range.
- `NOT EXISTS` detects unmatched keys without multiplying rows when the master contains duplicate codes. A join to distinct master keys is another existence-check approach discussed during Step 2.

---

## 2. `country` — Category Standardization

### Findings
- Total rows: **18,484**; non-NULL: **18,152**; NULL: **332**.
- Distinct non-NULL values: **12**, including three whitespace-only representations.
- One space: 2 records; two spaces: 2 records; three spaces: 1 record.
- No surrounding whitespace was found in meaningful country names.
- Inconsistent representations: United States / USA / US and Germany / DE.

### Step 2 investigation
The DISTINCT mapping query confirmed the following transformations across all observed source categories.

| Original value | Cleaned value |
|---|---|
| NULL | Unknown |
| 1, 2 or 3 spaces | Unknown |
| US, USA, United States | United States |
| DE, Germany | Germany |
| Australia | Australia |
| United Kingdom | United Kingdom |
| France | France |
| Canada | Canada |

### Interpretation
The abbreviations refer to existing country categories. Missing and whitespace-only values cannot be assigned a country reliably.

### Cleaning / transformation rules
1. Trim surrounding spaces.
2. Map NULL and empty trimmed strings to `Unknown`.
3. Map US and USA to `United States`.
4. Map DE to `Germany`.
5. Retain other meaningful country values after trimming.

```sql
CASE
    WHEN TRIM(country) = '' OR country IS NULL
        THEN 'Unknown'
    WHEN TRIM(country) IN ('US', 'USA')
        THEN 'United States'
    WHEN TRIM(country) = 'DE'
        THEN 'Germany'
    ELSE TRIM(country)
END AS country
```

### Validation results
| Final category | Actual records |
|---|---:|
| United States | 7,482 |
| Australia | 3,591 |
| United Kingdom | 1,913 |
| France | 1,810 |
| Germany | 1,780 |
| Canada | 1,571 |
| Unknown | 337 |
| **Total** | **18,484** |

Unknown count reconciles to 332 NULL + 5 whitespace-only records. The seven returned categories contain no NULL or empty values, and their counts sum to the original row count.

### Justification
Standardized names prevent fragmented analytical groups. Unknown preserves missing information without inventing a country. No records are removed.

### Learning / implementation notes
- `TRIM('   ')` returns an empty string; `TRIM(NULL)` returns NULL, so the explicit IS NULL condition is needed here.
- The first CASE attempt used `unknown` and misspelled `United States` as `United Stataes`. Both were corrected before validation.
- `SELECT DISTINCT country, ... AS cleaned_country` validates the mapping, not category counts.
- `GROUP BY cleaned_country` with `COUNT(*)` validates distribution and allows row-count reconciliation.
- `COUNT(DISTINCT column)` checks category cardinality.
- Mapping is case-sensitive; no broader case normalization or unknown-category fallback was adopted.

---

## 3. Combined Transformation and Final Table-Level Validation

### Final projection
The final query returns only the two cleaned columns under their original names for future Silver loading.

```sql
SELECT
    REPLACE(customer_code, '-', '') AS customer_code,
    CASE
        WHEN TRIM(country) = '' OR country IS NULL
            THEN 'Unknown'
        WHEN TRIM(country) IN ('US', 'USA')
            THEN 'United States'
        WHEN TRIM(country) = 'DE'
            THEN 'Germany'
        ELSE TRIM(country)
    END AS country
FROM bronze.customer_location;
```

### Final validation summary
The following results were established by individual transformation checks and country distribution reconciliation. The combined projection was reviewed and accepted; a separate consolidated validation query was not executed or reported.

| Metric | Before | After |
|---|---:|---:|
| Total records | 18,484 | 18,484 |
| Unique customer codes | 18,484 | 18,484 |
| NULL customer codes | 0 | 0 |
| Unmatched Bronze master codes | 18,484 | 0 |
| NULL countries | 332 | 0 |
| Whitespace-only countries | 5 | 0 |
| Distinct non-NULL countries | 12 | 7 |
| Unknown countries | 0 | 337 |

---

## Final Step 2 Summary

| Column | Issue | Rule / Decision |
|---|---|---|
| `customer_code` | Extra hyphen; 18,484 unmatched codes | Remove hyphens; preserve uniqueness and completeness; validate master key existence |
| `country` | Missing values, whitespace and abbreviations | Trim; map missing values to Unknown; standardize US/USA and DE; retain other names |

**Step 2 status:** Investigation, transformation decisions and individual read-only validation completed. Combined projection accepted. Permanent Silver creation/loading and relationship validation against the cleaned Silver customer master remain pending.
