# Product Category — Stage 1 Exploration

> **Table:** `bronze.product_category`  
> **Stage:** Silver Layer — Step 1: Explore & Understand Data  
> **Purpose:** Recall/relearn the actual profiling and investigation performed on the table.

---

## 1. Exploration Goal

The objective was to understand:

- table structure
- record volume
- column completeness
- uniqueness
- value distributions
- `product_code` format
- relationship with `bronze.crm_product_master`
- possible data-quality/relationship anomalies

No cleaning or transformation rule was decided during this stage.

---

## 2. Table Structure

### Columns

| Column | Data Type |
|---|---|
| `product_code` | `character varying` |
| `category` | `character varying` |
| `subcategory` | `character varying` |
| `maintenance_status` | `character varying` |

### Total Records

**37 records**

---

## 3. `product_code` Exploration

### Completeness & Uniqueness

Result:

```text
not_null_product_code = 37
unique_product_code   = 37
```

### Observation

- All 37 `product_code` values are non-null.
- All 37 values are distinct.

### Prefix Distribution

| Prefix | Records |
|---|---:|
| `CO` | 14 |
| `AC` | 12 |
| `CL` | 8 |
| `BI` | 3 |

### Code Length

All 37 `product_code` values have length **5**.

### Observation

The `product_code` values in `product_category` follow a short, fixed-length format with four observed prefixes.

Examples of the format observed:

```text
CO_RF
AC_HE
CL_SO
BI_RB
```

---

## 4. `category` Exploration

### Completeness & Distinct Values

Result:

```text
not_null_category = 37
unique_category   = 4
```

### Distribution

| Category | Records |
|---|---:|
| Components | 14 |
| Accessories | 12 |
| Clothing | 8 |
| Bikes | 3 |

### Observation

- No NULL category values.
- Four distinct category values were observed.
- The records are distributed across those four categories.
- No unexpected category value was observed during inspection.

---

## 5. `subcategory` Exploration

### Completeness & Distinct Values

Result:

```text
not_null_subcategory = 37
unique_subcategory   = 37
```

### Observation

- All 37 subcategory values are non-null.
- All 37 values are distinct in this table.
- The actual subcategory values were also inspected and appeared normal.

> **Important:** 37 distinct values does not automatically mean subcategory is a business key. It only describes the current data.

---

## 6. `maintenance_status` Exploration

### Completeness & Distinct Values

Result:

```text
not_null_maintenance_status = 37
unique_maintenance_status   = 2
```

### Distribution

| Maintenance Status | Records |
|---|---:|
| Yes | 20 |
| No | 17 |

### Observation

- No NULL values.
- Two distinct values were observed.
- The observed values are `Yes` and `No`.

---

# 7. Relationship Investigation with `crm_product_master`

## 7.1 Initial Exact-Key Join

Initial investigation attempted:

```sql
ON p.product_code = s.product_code
```

The result showed:

```text
total_records_product_code = 37
matched_product_code       = 0
unmatched_product_code     = 37
```

### Problem Identified

There was **no exact match** between the short `product_category.product_code` values and the longer `crm_product_master.product_code` values.

At this point, the relationship was not assumed. The key format was investigated further.

---

## 7.2 Compare Prefixes

`crm_product_master.product_code` showed the same four major prefixes:

| Prefix | Product Master Records |
|---|---:|
| CO | 189 |
| BI | 125 |
| CL | 48 |
| AC | 35 |
| **Total** | **397** |

### Observation

Both tables use the same product-family prefixes, but the number of records is very different:

```text
product_category     = 37
crm_product_master   = 397
```

The common prefixes suggested that the relationship might be based on a shortened product-family key rather than an exact product-level key.

---

## 7.3 Compare Product-Code Lengths

`crm_product_master.product_code` was found to have multiple lengths:

| Prefix | Length | Records |
|---|---:|---:|
| CO | 16 | 128 |
| BI | 16 | 125 |
| CO | 13 | 61 |
| CL | 15 | 45 |
| AC | 13 | 28 |
| AC | 15 | 6 |
| CL | 13 | 3 |
| AC | 16 | 1 |

### Observation

Unlike `product_category`, where all codes have length 5, `crm_product_master.product_code` contains longer codes of varying lengths.

This explained why the exact equality join did not work.

---

## 7.4 Inspect Actual Code Patterns

Actual values were compared between the two tables.

The investigation showed patterns such as:

```text
product_category
AC_HE

crm_product_master
AC-HE-HL-U509
AC-HE-HL-U509-R
...
```

and:

```text
product_category
CO_RF

crm_product_master
CO-RF-FR-R92B-58
CO-RF-FR-R92R-58
...
```

A containment check confirmed that the short category code appears within the corresponding longer master-code pattern.

### Key Insight

`product_category.product_code` is not an individual full product code.

It behaves as a **shortened product-family/group key**, while `crm_product_master.product_code` identifies the longer product-level codes.

---

# 8. Product-Family Mapping Investigation

The relationship was then tested by converting:

```text
AC_HE → AC-HE
CO_RF → CO-RF
```

and comparing this with the first five characters of `crm_product_master.product_code`.

This produced multiple products for many category codes.

Examples of mapping counts:

| Category Code | Matching Products |
|---|---:|
| `CO_RF` | 70 |
| `BI_RB` | 65 |
| `CO_MF` | 40 |
| `BI_MB` | 38 |
| `BI_TB` | 22 |
| `CO_TF` | 18 |
| `CL_JE` | 16 |
| `CO_WH` | 14 |
| `CO_HB` | 14 |
| `AC_TT` | 11 |
| `AC_HE` | 9 |
| `CO_SA` | 9 |
| `CL_GL` | 9 |
| `CL_SH` | 7 |
| `CL_SO` | 4 |

The full investigation found:

```text
Total category codes       = 37
Matched category codes     = 36
Unmatched category codes   = 1
Match percentage           = 97.30%
```

---

# 9. Relationship Finding

The relationship is therefore:

```text
product_category
----------------
product_code
     |
     | 1
     |
     |------< many
               |
               v
crm_product_master
product_code
```

### Interpretation

One `product_category.product_code` can correspond to **multiple** products in `crm_product_master`.

Therefore:

> `product_category.product_code` behaves as a product-family/group key rather than a full individual product key.

### Exception Found

One category code had no corresponding product:

```text
CO_PD → 0 matching products
```

So:

```text
37 total category codes
36 mapped to at least one master product
1 unmatched
97.30% mapped
```

This is a relationship/data-quality observation discovered during exploration.

**No decision was made yet about how `CO_PD` should be cleaned, removed, or transformed.**

---

# 10. Stage 1 Findings Summary

| Area | Finding |
|---|---|
| Total records | 37 |
| `product_code` NULLs | 0 |
| `product_code` distinct | 37 |
| `product_code` length | 5 for all records |
| Categories | 4 |
| Category NULLs | 0 |
| Subcategory NULLs | 0 |
| Distinct subcategories | 37 |
| Maintenance statuses | Yes / No |
| Maintenance status NULLs | 0 |
| Exact product-code match | 0 |
| Product-family mapping | 36/37 category codes mapped |
| Unmatched family code | `CO_PD` |
| Mapping coverage | 97.30% |

---

# 11. Problem-Solving Journey

```text
Result
  ↓
37 product_category records
  ↓
Observation
  ↓
All product_category codes are unique and length 5
  ↓
Problem
  ↓
Exact join with crm_product_master gives 0 matches
  ↓
Hypothesis
  ↓
The two tables may use different product-code formats
  ↓
SQL Investigation
  ↓
Compare prefixes → same product families
  ↓
Compare lengths → different code formats
  ↓
Inspect actual values → AC_HE ↔ AC-HE-...
  ↓
Test family-level mapping
  ↓
Result
  ↓
36/37 category codes map to one or more products
  ↓
Interpretation
  ↓
product_category uses a shortened product-family/group key
  ↓
Next question
  ↓
Why does CO_PD have no matching product?
```

---

# 12. Stage 1 Conclusion

`bronze.product_category` contains 37 unique product-family/category mapping records. All four columns were profiled for completeness and value patterns.

The most important finding was the relationship with `bronze.crm_product_master`: the `product_code` values are not directly equal. `product_category` uses a shortened five-character family-style key, while `crm_product_master` contains longer product-level codes. After investigating the format, 36 of 37 category codes were found to map to one or more master products.

The remaining `CO_PD` code has no matching product in the master table and should be investigated later during the appropriate cleaning/transformation stage.

> **Stage 1 complete — no cleaning or transformation performed.**
