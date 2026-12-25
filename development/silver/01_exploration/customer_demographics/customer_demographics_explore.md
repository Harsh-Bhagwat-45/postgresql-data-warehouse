# Silver Layer — Step 1: Explore & Understand Data
## Table: `bronze.customer_demographics`

### Objective
Explore the source data and understand its structure, completeness, patterns, and relationships before deciding any Silver-layer cleaning or transformation rules.

---

## 1. Initial Table Understanding

### Total Records
- Total rows: **18,484**
- Columns:
  - `customer_code`
  - `birth_date`
  - `gender`

The working SQL used for the sample, table structure, and row count is included in the accompanying `.sql` file.

---

## 2. `customer_code`

### Completeness and Uniqueness
- Non-null `customer_code`: **18,484**
- Unique `customer_code`: **18,484**
- NULL values: **0**
- Duplicate customer codes: **0**

### Code Prefix
| Prefix | Records |
|---|---:|
| `NA` | 11,042 |
| `AW` | 7,442 |

### Code Length
| Length | Records |
|---:|---:|
| 10 | 7,442 |
| 13 | 11,042 |

### Observation
`customer_code` contains two consistent groups:
- `AW` → 10 characters → 7,442 records
- `NA` → 13 characters → 11,042 records

No cleaning or validity rule was decided at this stage.

---

## 3. `birth_date`

### Basic Date Analysis
- Non-null birth dates: **18,484**
- NULL birth dates: **0**
- Earliest birth date: **1916-02-10**
- Latest birth date: **9999-11-20**

### Future Birth Dates
- Future birth dates: **16**

The 16 future dates were inspected individually.

### Observation
The future dates include values far beyond the current date, including dates in the 2000s/2000s+ range and extreme values such as years **2980** and **9999**.

These values are potential data anomalies/placeholders, but no Silver cleaning rule was decided during Step 1.

---

## 4. `gender`

### Completeness
- Non-null gender: **17,012**
- NULL gender: **1,472**
- Distinct gender values: **8**

### Observed Values
The exploration found:
- `Male` → **8,608**
- `Female` → **8,391**
- `M` → **3**
- `M ` → **1**
- `F` → **4**
- `F ` → **1**
- whitespace-only values → **4 records**
- NULL → **1,472**

The exact whitespace variants were inspected using brackets and `LENGTH()` / `LENGTH(TRIM())`.

### Observation
The table contains both full gender labels (`Male`, `Female`) and short forms (`M`, `F`), along with whitespace variants and NULL values.

No standardization or NULL-handling rule was decided during Step 1.

---

## 5. Relationship with `bronze.crm_customer_master`

An initial `LEFT JOIN` produced **18,490 joined rows**, because some `customer_code` values in `crm_customer_master` are duplicated. Therefore, the raw joined-row count was not used to determine the actual relationship.

A distinct-code comparison was then performed.

### Distinct Customer Code Match
- `customer_demographics` unique customer codes: **18,484**
- Matched unique customer codes in `crm_customer_master`: **7,442**
- Unmatched unique customer codes: **11,042**

### Unmatched Code Pattern
| Prefix | Length | Records |
|---|---:|---:|
| `NA` | 13 | 11,042 |

The matched group corresponds to:
- `AW` → 7,442 records

The unmatched group corresponds to:
- `NA` → 11,042 records

### Observation
The relationship shows two distinct customer-code groups:
- `AW` codes match `crm_customer_master`
- `NA` codes do not match `crm_customer_master`

This is recorded as an observation only. No key transformation or mapping rule was finalized in Step 1.

---

## 6. Data Quality Summary

| Area | Finding |
|---|---|
| Total rows | 18,484 |
| `customer_code` NULL | 0 |
| Duplicate `customer_code` | 0 |
| Code groups | `AW`, `NA` |
| Code lengths | 10, 13 |
| `birth_date` NULL | 0 |
| Future birth dates | 16 |
| `gender` NULL | 1,472 |
| Distinct gender values | 8 |
| Master code match | 7,442 |
| Master code unmatched | 11,042 |
| Unmatched code pattern | `NA`, length 13 |

---

## 7. Step 1 Conclusion

`bronze.customer_demographics` has **18,484 records** with a complete and unique `customer_code`.

The main observations are:
- Two customer-code formats/groups exist: `AW` and `NA`.
- All `AW` codes match the customer master, while all `NA` codes are unmatched.
- `birth_date` has no NULLs, but **16 future dates** were found, including extreme future values.
- `gender` contains NULLs, full labels, short labels, and whitespace variants.

**Step 1 — Explore & Understand Data: Completed for `customer_demographics`.**

No cleaning or transformation rules were finalized here. Those decisions belong to the next Silver step.
