# Silver Layer — Step 1: Explore & Understand Data

## Table: `bronze.crm_product_master`

### Objective

Explore the Bronze product data before applying any Silver-layer cleaning or transformation.

**No transformation was applied in this step.**

---

## 1. Initial Sample

```sql
SELECT *
FROM bronze.crm_product_master
LIMIT 10;
```

Used to understand the product columns and raw values.

### Columns observed

- `product_id` — product identifier
- `product_code` — product code
- `product_name` — product name
- `product_cost` — product cost
- `product_line` — product line value
- `product_start_date` — product start date
- `product_end_date` — product end date

---

## 2. Table Structure and Total Records

```sql
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_product_master'
ORDER BY ordinal_position;

SELECT COUNT(*) AS total_rows
FROM bronze.crm_product_master;
```

### Findings

- Total records: **397**
- `product_id` → integer
- `product_code` → character varying
- `product_name` → character varying
- `product_cost` → integer
- `product_line` → character varying
- `product_start_date` → date
- `product_end_date` → date

---

## 3. Product ID and Product Code

```sql
SELECT
    COUNT(product_id) AS product_id_not_null,
    COUNT(DISTINCT product_id) AS unique_product_ids,
    COUNT(product_code) AS product_code_not_null,
    COUNT(DISTINCT product_code) AS unique_product_codes
FROM bronze.crm_product_master;
```

### Findings

- `product_id`: 397 non-null values.
- `product_id`: 397 unique values.
- `product_code`: 397 non-null values.
- `product_code`: 295 unique values.

### Observation

Each row has a unique `product_id`.

`product_code` is repeated across records.

There are **77 repeated product codes**, resulting in **102 extra occurrences**.

---

## 4. Duplicate `product_code` Investigation

```sql
SELECT
    product_code,
    COUNT(*) AS occurrence_count
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;
```

### Observation

Repeated `product_code` values were found.

The repeated codes were investigated to understand how often the same product code appears.

No deduplication rule was applied at this stage.

---

## 5. Product Name

```sql
SELECT
    COUNT(*) AS total_rows,
    COUNT(product_name) AS product_name_not_null,
    COUNT(DISTINCT product_name) AS unique_product_names
FROM bronze.crm_product_master;
```

### Findings

- Total rows: **397**
- Non-null product names: **397**
- Unique product names: **295**

### Product Code and Product Name Consistency

```sql
SELECT
    product_code,
    COUNT(DISTINCT product_name) AS different_product_names
FROM bronze.crm_product_master
GROUP BY product_code
HAVING COUNT(DISTINCT product_name) > 1
ORDER BY different_product_names DESC;
```

Result: **0 rows**

### Observation

No `product_code` was found with multiple different `product_name` values.

### Product Name Whitespace

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_name <> TRIM(product_name);
```

Result: **0 rows**

No leading or trailing whitespace was found in `product_name`.

---

## 6. Product Cost

```sql
SELECT
    COUNT(product_cost) AS cost_not_null,
    MIN(product_cost) AS min_cost,
    MAX(product_cost) AS max_cost,
    AVG(product_cost) AS avg_cost
FROM bronze.crm_product_master;
```

### Findings

- Non-null cost values: **395**
- NULL cost values: **2**
- Minimum cost: **1**
- Maximum cost: **2171**
- Average cost: **434.291**

### NULL Cost Records

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_cost IS NULL;
```

Two products have NULL `product_cost`:

- `product_id = 210`
- `product_id = 211`

Both records still contain other product information.

### Negative Cost Check

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_cost < 0;
```

Result: **0 rows**

No negative product costs were found.

---

## 7. Product Line

```sql
SELECT
    product_line,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_line
ORDER BY record_count DESC;
```

### Findings

| Product Line | Records |
|---|---:|
| `R ` | 162 |
| `M ` | 112 |
| `S ` | 54 |
| `T ` | 52 |
| NULL | 17 |

Total = **397**.

### NULL Product Line

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_line IS NULL;
```

**17 records** have NULL `product_line`.

The other product information is available in these records.

### Product Line Whitespace

```sql
SELECT
    product_line,
    LENGTH(product_line) AS original_length,
    LENGTH(TRIM(product_line)) AS trimmed_length
FROM bronze.crm_product_master
WHERE product_line IS NOT NULL
  AND product_line <> TRIM(product_line);
```

The non-null product-line values contain extra whitespace.

Example:

```text
R  → original length = 2
R  → trimmed length  = 1
```

---

## 8. Product Start Date

```sql
SELECT
    COUNT(product_start_date) AS start_date_not_null,
    COUNT(DISTINCT product_start_date) AS unique_start_dates,
    MIN(product_start_date) AS min_start_date,
    MAX(product_start_date) AS max_start_date
FROM bronze.crm_product_master;
```

### Findings

- Non-null start dates: **397**
- Unique start dates: **4**
- Minimum: `2003-07-01`
- Maximum: `2013-07-01`

### Start Date Distribution

```sql
SELECT
    product_start_date,
    COUNT(*) AS record_count
FROM bronze.crm_product_master
GROUP BY product_start_date
ORDER BY product_start_date;
```

| Start Date | Records |
|---|---:|
| `2003-07-01` | 2 |
| `2011-07-01` | 72 |
| `2012-07-01` | 128 |
| `2013-07-01` | 195 |

---

## 9. Product End Date

```sql
SELECT
    COUNT(product_end_date) AS end_date_not_null,
    COUNT(DISTINCT product_end_date) AS unique_end_dates,
    MIN(product_end_date) AS min_end_date,
    MAX(product_end_date) AS max_end_date
FROM bronze.crm_product_master;
```

### Findings

- Non-null end dates: **200**
- NULL end dates: **197**
- Unique end dates: **2**
- Minimum: `2007-12-28`
- Maximum: `2008-12-27`

---

## 10. Start Date and End Date Relationship

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
  AND product_start_date > product_end_date;
```

### Finding

**200 records** were returned.

In all these records, `product_start_date` is later than `product_end_date`.

Example:

```text
product_start_date = 2011-07-01
product_end_date   = 2007-12-28
```

This date pattern was observed and documented. No transformation was applied.

---

## 11. Repeated Product Code Date Analysis

```sql
SELECT
    product_code,
    product_name,
    product_start_date,
    product_end_date
FROM bronze.crm_product_master
WHERE product_end_date IS NOT NULL
ORDER BY product_code, product_start_date;
```

### Observation

Repeated product codes can have multiple records with different `product_start_date` values.

For example, the same product code can appear with:

```text
2011-07-01 → 2007-12-28
2012-07-01 → 2008-12-27
```

This pattern was observed for multiple product codes.

---

# 12. Data Quality Summary

| Column | Findings |
|---|---|
| `product_id` | 397 non-null; 397 unique |
| `product_code` | 397 non-null; 295 unique; 77 repeated codes |
| `product_name` | 397 non-null; 295 unique; no whitespace issue |
| `product_cost` | 2 NULL; no negative values |
| `product_line` | 17 NULL; extra whitespace in non-null values |
| `product_start_date` | 397 non-null; 4 unique dates |
| `product_end_date` | 200 non-null; 197 NULL; 2 unique dates |
| Date relationship | 200 records have start date later than end date |

---

# 13. Step 1 Conclusion

The Bronze table `bronze.crm_product_master` has been explored from a data-quality perspective.

The exploration covered:

- Sample data
- Table structure
- Record count
- Product identifiers
- Duplicate product codes
- Product names
- Product cost
- Product line
- Start dates
- End dates
- Date relationships

### No transformation has been performed.

The next phase is:

```text
Silver Layer — Step 2
Define Cleaning & Transformation Rules
```
