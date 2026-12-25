---
title: "Silver Layer — Step 2: Cleaning & Transformation Rules"
table: "bronze.product_category"
status: "Transformations tested and validated in SELECT queries; Silver loading pending"
---

# SILVER LAYER — STAGE 2
## Cleaning and Transformation Rules
### Table: `bronze.product_category`

## Purpose

Document Step 1 findings, Step 2 investigations, evidence-based transformation decisions and confirmed validation results.

**Note:** All transformations were tested using read-only SELECT queries. Results are based on the user's PostgreSQL outputs and confirmations, not independent database execution. Permanent Silver loading remains pending.

---

## 1. `product_code` — Product-Family Identifier / Master Relationship

### Findings
- Total, non-NULL and distinct codes: **37** each.
- NULL and duplicate codes: **0** each.
- All codes have length 5, with prefixes CO (14), AC (12), CL (8) and BI (3).
- Exact full-code matching against the Bronze product master returned zero matches.
- Family-level matching using the first five master-code characters and separator normalization matched **36 of 37** category codes (97.30%).
- Unmatched family code: `CO_PD`.
- The master contains 397 records, including repeated product codes; family keys represent a different granularity from full product identifiers.

### Step 2 investigation

The unmatched record was inspected:

| product_code | category | subcategory | maintenance_status |
|---|---|---|---|
| CO_PD | Components | Pedals | No |

Inspecting distinct component master codes (`LIKE 'CO-%'`) revealed the `CO-PE-PD-...` pattern. Product names were then inspected using `LIKE 'CO-PE%'`.

| Distinct master product code | Product name |
|---|---|
| CO-PE-PD-M282 | LL Mountain Pedal |
| CO-PE-PD-M340 | ML Mountain Pedal |
| CO-PE-PD-M562 | HL Mountain Pedal |
| CO-PE-PD-R347 | LL Road Pedal |
| CO-PE-PD-R563 | ML Road Pedal |
| CO-PE-PD-R853 | HL Road Pedal |
| CO-PE-PD-T852 | Touring Pedal |

All seven distinct codes represent Pedals. Extracting the first five characters produces `CO-PE`; replacing the hyphen with an underscore produces `CO_PE`.

A collision check using `WHERE product_code IN ('CO_PD', 'CO_PE')` returned only the original `CO_PD` record. The proposed target key did not already exist.

### Interpretation

The evidence supports a family-key representation inconsistency rather than a missing Pedals family. The category table is at family level; the master is at product level. One family may correspond to multiple master records.

### Cleaning / transformation rule

Replace only the exact value `CO_PD` with `CO_PE`. Retain every other code unchanged.

```sql
CASE
    WHEN product_code = 'CO_PD' THEN 'CO_PE'
    ELSE product_code
END AS product_code
```

### Validation results

| Metric | Before | After |
|---|---:|---:|
| Total records | 37 | 37 |
| Non-NULL codes | 37 | 37 |
| Distinct codes | 37 | 37 |
| NULL codes | 0 | 0 |
| Duplicate codes | 0 | 0 |
| Minimum length | 5 | 5 |
| Maximum length | 5 | 5 |
| Matched family codes | 36 | 37 |
| Unmatched family codes | 1 | 0 |
| Family mapping coverage | 97.30% | 100% |

The user confirmed the aggregate validation returned the expected results. The `NOT EXISTS` query returned **0** unmatched category codes using the normalized master family key:

```sql
REPLACE(LEFT(p.product_code, 5), '-', '_')
```

This establishes that every cleaned category key exists among Bronze master family keys. It does not independently establish reverse coverage (every master family has a category), or validate the final Silver relationship.

### Justification

Changing one category key avoids special-case family extraction logic in the product master and preserves all 37 records. Alternatives discussed were deriving a special master family key or maintaining an explicit mapping. The selected rule keeps the underscore separator and leaves the original Bronze source unchanged. No product name or classification is modified.

### Learning / implementation notes
- The first attempt used `LIKE 'CO_PD'`. In a LIKE pattern, `_` matches any single character; `%` matches zero or more characters. Use `= 'CO_PD'` for exact matching.
- Inspect business attributes such as product names before deciding whether an unmatched identifier is invalid.
- Check for collisions before changing a unique key.
- Validate transformed aliases using `COUNT(*)`, `COUNT(column)`, `COUNT(DISTINCT column)`, `MIN(LENGTH(...))` and `MAX(LENGTH(...))`.
- `NOT EXISTS` checks key existence without multiplying rows in a one-to-many relationship.
- Seven distinct product codes does not necessarily mean seven master rows.

---

## 2. `category` — Category Labels

### Findings
- Non-NULL values: **37**; NULL: **0**.
- Four distinct categories were observed.

| Category | Records |
|---|---:|
| Components | 14 |
| Accessories | 12 |
| Clothing | 8 |
| Bikes | 3 |

### Step 2 investigation
The descriptive columns were checked together for leading/trailing spaces (`column <> TRIM(column)`) and empty or space-only values (`TRIM(column) = ''`). The user replied `0` after both queries were presented; the subsequent discussion treated this as zero rows for both checks. Separate outputs were not supplied.

### Cleaning / transformation rule
Retain `category` unchanged. No unexpected label or supported need for normalization was identified.

### Justification
Preserve valid source labels rather than introduce unnecessary transformations.

---

## 3. `subcategory` — Subcategory Labels

### Findings
- Non-NULL and distinct values: **37** each; NULL: **0**.
- Inspected values appeared normal during Step 1.

### Step 2 investigation
Included in the shared descriptive-column whitespace and empty-string checks described in Section 2.

### Cleaning / transformation rule
Retain `subcategory` unchanged, including `Pedals` for the corrected family key.

### Justification
No evidence supports changing the labels. Current uniqueness alone does not establish that subcategory is a business key.

---

## 4. `maintenance_status` — Status Labels

### Findings
- Non-NULL values: **37**; NULL: **0**.
- Two distinct values: `Yes` (20) and `No` (17).

### Step 2 investigation
Included in the shared descriptive-column whitespace and empty-string checks described in Section 2.

### Cleaning / transformation rule
Retain `maintenance_status` unchanged. No Boolean conversion or additional mapping was adopted.

### Justification
The observed status labels are consistent and complete. No business requirement for a different representation was established.

---

## 5. Combined Transformation and Final Table-Level Validation

### Final projection

```sql
SELECT
    CASE
        WHEN product_code = 'CO_PD' THEN 'CO_PE'
        ELSE product_code
    END AS product_code,
    category,
    subcategory,
    maintenance_status
FROM bronze.product_category;
```

### Validation summary

| Metric | Result | Basis |
|---|---:|---|
| Total records | 37 | Confirmed key validation |
| Unique family keys | 37 | Confirmed key validation |
| NULL family keys | 0 | Confirmed key validation |
| Unmatched category keys against Bronze master | 0 | Confirmed anti-join count |
| Descriptive columns retained | 3 | Final projection |
| Records with changed key | 1 | Inferred from unique source key and exact CASE rule |
| Deleted records | 0 | No filtering in final projection |

The final projection was reviewed and accepted. A separate consolidated validation query was not executed. The shared descriptive-column checks have the confirmation limitation noted in Section 2. Reverse relationship coverage and integration against the cleaned Silver master remain pending.

---

## Final Step 2 Summary

| Column | Issue | Rule / Decision |
|---|---|---|
| `product_code` | CO_PD unmatched under family-key mapping | Map CO_PD to CO_PE; retain other codes |
| `category` | No issue identified | Retain unchanged |
| `subcategory` | No issue identified | Retain unchanged |
| `maintenance_status` | No issue identified | Retain Yes / No unchanged |

**Step 2 status:** Investigation, transformation decisions and key validation completed. Descriptive-column checks were treated as passed subject to the shared confirmation noted above. Permanent Silver table creation, loading and integration validation remain pending.
