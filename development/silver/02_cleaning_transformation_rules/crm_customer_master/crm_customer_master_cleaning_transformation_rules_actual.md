# Silver Layer — Step 2: Cleaning & Transformation Rules

## Table: `bronze.crm_customer_master` → `silver.crm_customer_master`

## Purpose and scope

This document records the **investigation evidence and proposed cleaning/transformation rules** for `crm_customer_master`.

- The SQL working file contains the investigation queries only.
- This document contains the relevant query, observed result, interpretation, and proposed rule.
- These rules are **proposed/documented only**. No Silver table has been created and no transformation has been implemented yet.
- Original Bronze data remains unchanged.

---

## 1. `customer_id` — Duplicate customer records

### Investigation question
Are non-NULL customer IDs repeated in Bronze, and do repeated records represent different versions of the same customer?

### Query used — identify duplicate IDs

```sql
SELECT
    customer_id,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY record_count DESC;
```

### Result
- Bronze total rows: **18,494**
- Non-NULL `customer_id` values: **18,490**
- Distinct non-NULL `customer_id` values: **18,484**
- Duplicate customer IDs: **5 IDs**
- Duplicate occurrences beyond one row per ID: **6**
- IDs observed:
  - `29466` → 3 records
  - `29473`, `29449`, `29433`, `29483` → 2 records each

### Observation
Repeated customer IDs have multiple records. Inspection showed the records are not identical; later records generally contain more complete customer information.

### Problem
Keeping all Bronze versions would create multiple rows for the same customer in the Silver customer master.

### Query used — select the latest record per customer

```sql
ROW_NUMBER() OVER (
    PARTITION BY customer_id
    ORDER BY customer_create_date DESC
) AS rn
```

The investigation filters to non-NULL IDs and retains `rn = 1`.

### Result
- Latest records: **18,484**
- Distinct customer IDs among latest records: **18,484**
- Latest-date tie check: **0 rows returned**

### Proposed rule
For each non-NULL `customer_id`, retain the record with the latest `customer_create_date`. Use `rn = 1`.

For a more defensive implementation, specify `ORDER BY customer_create_date DESC NULLS LAST`. If the source later contains ties on the latest date, add a reliable secondary ordering column rather than choosing arbitrarily.

---

## 2. `customer_id` — Missing IDs

### Investigation question
What information is present in rows where `customer_id` is NULL?

### Query used

```sql
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM bronze.crm_customer_master
WHERE customer_id IS NULL;
```

### Result
- **4 records** have NULL `customer_id`.
- These rows have abnormal `customer_code` values: `SF566`, `P025`, `13451235`, `A01Ass`.
- The other inspected customer attributes are NULL.

### Observation
These records do not contain enough customer information to identify a customer reliably.

### Problem
A customer master record without a customer identifier and with no meaningful customer attributes cannot be reliably deduplicated or linked.

### Proposed rule
Exclude these **4 NULL-ID, highly incomplete records** from `silver.crm_customer_master`. Keep them unchanged in Bronze for traceability. Do not delete them from Bronze.

---

## 3. `customer_code` — Duplicate codes

### Investigation question
Are customer codes duplicated in Bronze, and do duplicates remain after selecting one latest record per customer?

### Query used — raw Bronze duplicates

```sql
SELECT
    customer_code,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY customer_code
HAVING COUNT(*) > 1
ORDER BY record_count DESC;
```

### Observation
Raw duplicate customer codes correspond to repeated versions of customer records.

### Query used — check after latest-record selection

```sql
WITH ranked_customers AS (
    SELECT
        customer_id,
        customer_code,
        customer_create_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY customer_create_date DESC
        ) AS rn
    FROM bronze.crm_customer_master
    WHERE customer_id IS NOT NULL
)
SELECT
    customer_code,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY customer_code
HAVING COUNT(*) > 1
ORDER BY record_count DESC;
```

### Result
- `customer_code` has no NULL values in Bronze.
- After latest-record selection, the duplicate-code query returned **0 rows**.

### Problem
Raw Bronze duplicates could be mistaken for independent customer-code conflicts even though they arise from multiple versions of the same customer.

### Proposed rule
Retain `customer_code` from the selected latest customer record. Do not independently deduplicate by `customer_code`. Validate its uniqueness after customer-level latest-record selection.

---

## 4. `first_name` and `last_name` — Missing values

### Investigation question
Are names missing in Bronze, and do missing names remain in the selected latest customer records?

### Query used — inspect missing names in Bronze

```sql
SELECT
    customer_id,
    customer_code,
    first_name,
    last_name,
    marital_status,
    gender,
    customer_create_date
FROM bronze.crm_customer_master
WHERE first_name IS NULL
   OR last_name IS NULL
ORDER BY customer_id;
```

### Result
- Bronze `first_name` NULL count: **8**
- Bronze `last_name` NULL count: **7**
- Records with either name missing: **9**
- These include **4 highly incomplete NULL-ID records** and **5 identifiable customers with incomplete names**.

### Query used — check latest records

```sql
-- Within the ranked customer CTE, retain rn = 1 and check:
WHERE rn = 1
  AND (
      first_name IS NULL
      OR last_name IS NULL
  );
```

### Result
The latest-record missing-name check returned **0 rows**.

### Observation
The selected latest record has both names populated for every retained customer in the current dataset.

### Proposed rule
Do not invent or infer names. Retain names from the selected latest record. If missing names occur in future data, preserve NULL unless a confirmed business rule says otherwise.

---

## 5. `first_name` and `last_name` — Leading/trailing whitespace

### Investigation question
Do selected latest customer names contain leading or trailing whitespace?

### Query used

```sql
-- Within the ranked customer CTE, retain rn = 1 and check:
WHERE rn = 1
  AND (
      first_name <> TRIM(first_name)
      OR last_name <> TRIM(last_name)
  );
```

### Result
**29 latest records** contain leading/trailing whitespace in `first_name` or `last_name`.

### Observation
Whitespace is present around names and can affect display, matching, grouping, or joins.

### Problem
Names that differ only by surrounding whitespace may be treated as different values by downstream operations.

### Proposed rule
Apply `TRIM()` to both name columns:

```sql
TRIM(first_name) AS first_name,
TRIM(last_name) AS last_name
```

Do not change internal spaces or alter name spelling.

---

## 6. `marital_status` — Source-code standardization

### Investigation question
What values occur in the selected latest records, and are there whitespace cases?

### Query used — latest-record distribution

```sql
SELECT
    marital_status,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY marital_status
ORDER BY record_count DESC;
```

### Result
| Source value | Count |
|---|---:|
| `M` | 10,011 |
| `S` | 8,473 |
| NULL / unexpected values | 0 |

The whitespace check returned **0 rows**.

### Observation
The current latest records contain only the expected source codes `M` and `S`, with no NULL or whitespace cases.

### Problem
Single-letter source codes are less readable for business-facing Silver data.

### Proposed rule
Convert source codes into readable values:

```sql
CASE
    WHEN marital_status = 'M' THEN 'Married'
    WHEN marital_status = 'S' THEN 'Single'
    ELSE marital_status
END AS marital_status
```

Retain unexpected values rather than silently converting them to NULL. No separate trimming or NULL replacement is supported by the current findings.

---

## 7. `gender` — Missing values

### Investigation question
What gender values occur in the selected latest records, and can missing values be recovered from older records?

### Query used — latest-record distribution

```sql
SELECT
    gender,
    COUNT(*) AS record_count
FROM ranked_customers
WHERE rn = 1
GROUP BY gender
ORDER BY record_count DESC;
```

### Result
| Source value | Count |
|---|---:|
| `M` | 7,067 |
| `F` | 6,848 |
| NULL | 4,569 |

### Query used — check older records for customers whose latest gender is NULL

The working SQL identifies latest-NULL-gender customers and checks all their Bronze versions for non-NULL gender values.

### Result
- Latest records with NULL gender: **4,569**
- Customers with an older non-NULL gender value: **0**
- Customers whose gender is NULL in all versions: **4,569**

### Observation
The missing gender values cannot be recovered from the available older records.

### Problem
Replacing missing gender with a guessed value would introduce unsupported personal data.

### Proposed rule
- Retain source values `M` and `F`.
- Preserve NULL gender as NULL.
- Do not infer gender from names or other attributes.
- Do not replace NULL with `Unknown` unless a future business requirement explicitly requests it.

---

## 8. `customer_create_date` — Completeness and observed range

### Investigation question
Are selected latest records missing `customer_create_date`, and what date range is present?

### Query used — missing-date count

```sql
SELECT
    COUNT(*) AS total_latest_records,
    COUNT(customer_create_date) AS non_null_dates,
    COUNT(*) - COUNT(customer_create_date) AS null_dates
FROM ranked_customers
WHERE rn = 1;
```

### Result
- Latest records: **18,484**
- Non-NULL dates: **18,484**
- NULL dates: **0**

### Query used — observed date range

```sql
SELECT
    MIN(customer_create_date) AS earliest_date,
    MAX(customer_create_date) AS latest_date,
    COUNT(DISTINCT customer_create_date) AS distinct_dates
FROM ranked_customers
WHERE rn = 1;
```

### Result
- Earliest date: **2025-10-06**
- Latest date: **2026-01-27**
- Distinct dates: **114**
- Latest-date tie check: **0 rows returned**

### Observation
All selected latest records have a date. The query establishes the observed range; it does not independently establish a business-approved date range.

### Proposed rule
Retain `customer_create_date` from the selected latest record. No NULL replacement or date correction is supported by the current investigation. Validate completeness and any future business-defined date constraints during Step 5.

---

## 9. Proposed Silver transformation summary

| Column / issue | Proposed rule | Evidence |
|---|---|---|
| Duplicate customer records | Keep latest record per non-NULL `customer_id` | 18,484 latest rows; 18,484 distinct IDs |
| NULL `customer_id` | Exclude 4 highly incomplete rows from Silver; preserve Bronze | 4 NULL-ID rows with abnormal codes and other attributes NULL |
| `customer_code` | Keep from latest record; no independent deduplication; validate uniqueness | Post-selection duplicate check returned 0 rows |
| `first_name` | Apply `TRIM()` | 29 latest records had name whitespace; latest missing-name check returned 0 |
| `last_name` | Apply `TRIM()` | Same whitespace and missing-name investigation |
| `marital_status` | `M` → `Married`; `S` → `Single`; retain unexpected values | Latest distribution: 10,011 `M`, 8,473 `S`; no NULL/unexpected or whitespace cases |
| `gender` |  `Male`/`Female`; preserve NULL; do not infer or replace | 4,569 latest NULLs; no older non-NULL values |
| `customer_create_date` | Retain latest record's date; no current correction | 18,484 non-NULL dates; observed range 2025-10-06 to 2026-01-27 |

---

## 10. Status

- [x] Step 2 investigation evidence documented
- [x] Proposed cleaning/transformation rules documented
- [ ] Rules implemented in Silver
- [ ] Silver validation completed

**Next workflow:** Step 3 — Create Silver Tables (DDL), after Step 2 rules are reviewed and confirmed.
