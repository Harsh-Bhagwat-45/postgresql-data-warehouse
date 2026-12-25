# Silver Layer — Step 1: Explore & Understand Data
## Table: `bronze.customer_location`

### Objective
Explore the source data and understand its structure, completeness, patterns, and relationship with the customer master before deciding any Silver-layer cleaning or transformation rules.

---

## 1. Initial Table Understanding

- Total records: **18,484**
- Columns:
  - `customer_code`
  - `country`
- Both columns are `character varying`.

The actual working SQL used for the sample, structure, and row count is included in the accompanying `.sql` file.

---

## 2. `customer_code`

### Completeness and Uniqueness

- Non-null `customer_code`: **18,484**
- Unique `customer_code`: **18,484**
- NULL values: **0**
- Duplicate customer codes: **0**

### Prefix Pattern

| Prefix | Records |
|---|---:|
| `AW` | 18,484 |

### Code Length

| Length | Records |
|---:|
| 11 | 18,484 |

### Observation

All `customer_code` values in this table follow the same observed pattern:

- Prefix: `AW`
- Length: **11**
- All values are non-null and unique.

No cleaning or transformation rule was decided at this stage.

The working checks for completeness, prefix, and length are included in the SQL file.

---

## 3. `country`

### Completeness and Uniqueness

- Non-null `country`: **18,152**
- NULL `country`: **332**
- Distinct non-null country values: **12**

### Observed Country Values

The exploration found these meaningful representations:

- `Australia`
- `United States`
- `USA`
- `United Kingdom`
- `France`
- `Canada`
- `US`
- `Germany`
- `DE`

There were also:
- **332 NULL** values
- **5 whitespace-only values**

The actual country distribution and NULL inspection queries are included in the working SQL.

### Whitespace Check

The length comparison showed that the last three grouped values were whitespace-only:

- 1 space → **2 records**
- 2 spaces → **2 records**
- 3 spaces → **1 record**

Total whitespace-only records: **5**

No leading/trailing whitespace was found in the meaningful country values.

The actual length/TRIM check is included in the working SQL.

### Representation Observation

Potential representation inconsistencies were identified:

```text
United States
USA
US
```

and:

```text
Germany
DE
```

These appear to be different representations that may refer to the same countries. This is recorded as a **Step 1 observation only**.

No country-standardization rule was finalized here.

---

## 4. `customer_code` Relationship with `crm_customer_master`

An exact `LEFT JOIN` was performed between `customer_location.customer_code` and `crm_customer_master.customer_code`.

### Exact Join Result

- Total location customer-code records: **18,484**
- Exact matches: **0**
- Unmatched: **18,484**

The relationship query is included in the working SQL.

### Investigation of the Mismatch

The location table has:

```text
AW → length 11 → 18,484
```

The normal `AW` group in `crm_customer_master` has:

```text
AW → length 10 → 18,490
```

Other abnormal master-code groups were also present in the master table, but they were already identified during the earlier `crm_customer_master` exploration.

### Relationship Observation

The exact join returns zero matches because the two tables use different `customer_code` formats:

- `customer_location`: **11-character `AW` codes**
- `crm_customer_master`: normal `AW` codes are **10 characters**

This explains the failed exact key match.

No key transformation or mapping rule was finalized during Step 1.

The customer-master format comparison query is included in the working SQL.

---

## 5. Data Quality Summary

| Area | Finding |
|---|---|
| Total rows | 18,484 |
| `customer_code` NULL | 0 |
| Duplicate `customer_code` | 0 |
| `customer_code` prefix | `AW` for all |
| `customer_code` length | 11 for all |
| `country` NULL | 332 |
| Distinct non-null country values | 12 |
| Whitespace-only country | 5 |
| Representation issue | `United States` / `USA` / `US`; `Germany` / `DE` |
| Exact customer-master matches | 0 |
| Main key-format finding | Location `AW` codes length 11 vs master `AW` codes length 10 |

---

## 6. Step 1 Conclusion

`bronze.customer_location` contains **18,484 records**.

The `customer_code` column is complete, unique, and consistent within this table, with all codes using the `AW` prefix and length 11.

The `country` column has:
- **332 NULL values**
- **5 whitespace-only values**
- Multiple representations for some countries.

The exact relationship with `crm_customer_master` does not match because the customer-code formats differ between the two tables.

**Silver Layer — Step 1: Explore & Understand Data for `customer_location` — Completed.**

No cleaning or transformation rules were finalized. Those decisions belong to the next Silver stage.
