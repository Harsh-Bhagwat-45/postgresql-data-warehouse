# Silver Layer --- Step 1: Explore & Understand Data

## Table: `bronze.crm_customer_master`

### Objective

Explore the Bronze customer data before applying any Silver-layer
cleaning or transformation.

> **No transformation was applied in this step. We only explored the
> data, identified data-quality issues, and documented observations.**

------------------------------------------------------------------------

## 1. Initial Sample

``` sql
SELECT *
FROM bronze.crm_customer_master
LIMIT 10;
```

Used to understand the raw columns, values, NULL representation, and
general data patterns.

------------------------------------------------------------------------
## 2. Table structure 

``` sql

SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_customer_master'
ORDER BY ordinal_position;
```

--------------------------------------------------------------------------

## 3. Customer Identifiers

### Query

``` sql
SELECT
    COUNT(*) AS total_rows,
    COUNT(customer_id) AS customer_id_not_null,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    COUNT(customer_code) AS customer_code_not_null,
    COUNT(DISTINCT customer_code) AS unique_customer_codes
FROM bronze.crm_customer_master;
```

### Findings

  Metric                       Result
  -------------------------- --------
  Total rows                   18,494
  Non-null `customer_id`       18,490
  Distinct `customer_id`       18,484
  Non-null `customer_code`     18,494
  Distinct `customer_code`     18,488

**Observations**

-   `customer_id`: 4 NULL records.
-   `customer_id`: 6 duplicate occurrences among non-NULL values.
-   `customer_code`: no NULL values.
-   `customer_code`: duplicate occurrences exist.

`COUNT(column)` counts non-NULL values, while `COUNT(DISTINCT column)`
counts different non-NULL values.

------------------------------------------------------------------------

## 4. Duplicate `customer_id` Investigation

``` sql
SELECT
    customer_id,
    COUNT(*) AS occurrence_count
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;
```

### Duplicate IDs found

    customer_id   occurrences
  ------------- -------------
          29466             3
          29473             2
          29449             2
          29433             2
          29483             2

The duplicate records were then inspected.

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE customer_id IN (29466, 29473, 29449, 29433, 29483)
ORDER BY customer_id, customer_create_date;
```

### Observation

These are not identical duplicate rows. The same customer appears on
different dates, and later records generally contain more complete
information.

This is an **observation only** at this stage; no deduplication rule has
been applied.

------------------------------------------------------------------------

## 5. NULL `customer_id` Investigation

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE customer_id IS NULL;
```

### Findings

There are **4 records** with NULL `customer_id`.

Their `customer_code` values are:

``` text
SF566
P025
13451235
A01Ass
```

The other customer attributes in these records are also NULL.

------------------------------------------------------------------------

## 6. `customer_code` Pattern Analysis

``` sql
SELECT
    LEFT(customer_code, 2) AS code_prefix,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
WHERE customer_code IS NOT NULL
GROUP BY LEFT(customer_code, 2)
ORDER BY record_count DESC;
```

### Findings

  Prefix     Records
  -------- ---------
  `AW`        18,490
  `13`             1
  `SF`             1
  `P0`             1
  `A0`             1

### Observation

-   `AW...` is the normal observed customer-code pattern.
-   The 4 different-prefix records are the same 4 records with NULL
    `customer_id`.
-   `customer_code` itself is never NULL.

------------------------------------------------------------------------

## 7. Name Completeness

``` sql
SELECT
    COUNT(*) AS total_rows,
    COUNT(first_name) AS first_name_not_null,
    COUNT(last_name) AS last_name_not_null
FROM bronze.crm_customer_master;
```

### Findings

  Metric                    Result
  ----------------------- --------
  Total rows                18,494
  Non-null `first_name`     18,486
  Non-null `last_name`      18,487
  NULL `first_name`              8
  NULL `last_name`               7

Affected records were inspected with:

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE first_name IS NULL
   OR last_name IS NULL;
```

This returned **9 records**.

-   4 are the previously identified highly incomplete records.
-   The remaining records are identifiable customers with incomplete
    name information.

------------------------------------------------------------------------

## 8. Name Whitespace

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE first_name <> TRIM(first_name)
   OR last_name <> TRIM(last_name);
```

### Finding

**29 records** contain leading/trailing whitespace in `first_name` or
`last_name`.

The issue was verified by comparing original and trimmed string lengths
using `LENGTH()`.

This identifies a future Silver cleaning requirement, but no cleaning
was applied during Step 1.

------------------------------------------------------------------------

## 9. `marital_status`

``` sql
SELECT
    marital_status,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY marital_status
ORDER BY record_count DESC;
```

### Findings

  Value     Records
  ------- ---------
  `M`        10,013
  `S`         8,474
  NULL            7

Total = **18,494**.

NULL records were inspected separately:

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE marital_status IS NULL;
```

### Observation

Only `M`, `S`, and NULL were observed. No additional unexpected status
values were found.

Of the 7 NULL records, 4 are the previously identified incomplete
records and 3 are otherwise identifiable customers with missing marital
status.

------------------------------------------------------------------------

## 10. `gender`

``` sql
SELECT
    gender,
    COUNT(*) AS record_count
FROM bronze.crm_customer_master
GROUP BY gender
ORDER BY record_count DESC;
```

### Findings

  Value     Records
  ------- ---------
  `M`         7,068
  `F`         6,848
  NULL        4,578

Total = **18,494**.

NULL records were inspected:

``` sql
SELECT *
FROM bronze.crm_customer_master
WHERE gender IS NULL;
```

### Observation

Missing gender is not limited to the four highly incomplete records.

Valid-looking customers with normal IDs, codes, names, and marital
status can also have NULL gender.

Therefore, missing gender is a broader independent data-quality issue.

------------------------------------------------------------------------

## 11. `customer_create_date`

``` sql
SELECT
    COUNT(*) AS total_rows,
    COUNT(customer_create_date) AS date_not_null,
    COUNT(DISTINCT customer_create_date) AS unique_dates,
    MIN(customer_create_date) AS min_date,
    MAX(customer_create_date) AS max_date
FROM bronze.crm_customer_master;
```

### Findings

  Metric                 Result
  ---------------- ------------
  Total rows             18,494
  Non-null dates         18,490
  NULL dates                  4
  Unique dates              114
  Minimum date       2025-10-06
  Maximum date       2026-01-27

The 4 NULL dates correspond to the previously identified incomplete
records.

------------------------------------------------------------------------

## 12. Duplicate Customer Date Analysis

``` sql
SELECT
    customer_id,
    COUNT(*) AS record_count,
    MIN(customer_create_date) AS first_date,
    MAX(customer_create_date) AS latest_date
FROM bronze.crm_customer_master
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY customer_id;
```

### Findings

    customer_id   records first date   latest date
  ------------- --------- ------------ -------------
          29433         2 2026-01-25   2026-01-27
          29449         2 2026-01-25   2026-01-26
          29466         3 2026-01-25   2026-01-27
          29473         2 2026-01-25   2026-01-26
          29483         2 2026-01-25   2026-01-27

The duplicated records were compared across `first_name`, `last_name`,
`marital_status`, and `gender`.

### Observation

Later-dated records generally contain more complete attributes than
earlier records.

This observation will be considered later when defining Silver
transformation rules.

------------------------------------------------------------------------

# 13. Data Quality Summary

  -----------------------------------------------------------------------
  Column                              Findings
  ----------------------------------- -----------------------------------
  `customer_id`                       4 NULL; duplicate IDs found

  `customer_code`                     0 NULL; duplicate occurrences; 4
                                      abnormal prefixes

  `first_name`                        8 NULL; whitespace issue in 29
                                      affected name records

  `last_name`                         7 NULL; whitespace issue in name
                                      records

  `marital_status`                    7 NULL; values `M`, `S`

  `gender`                            4,578 NULL; values `M`, `F`

  `customer_create_date`              4 NULL; 114 unique dates; range
                                      2025-10-06 to 2026-01-27
  -----------------------------------------------------------------------

------------------------------------------------------------------------

# 14. Key Relationships Observed

### Highly incomplete records

The same 4 records were repeatedly observed with:

-   NULL `customer_id`
-   abnormal `customer_code`
-   NULL names
-   NULL marital status
-   NULL gender
-   NULL `customer_create_date`

### Duplicate customer records

The 5 duplicated customer IDs have multiple records with different
dates. Later records generally contain more complete information.

### Missing gender

The 4,578 NULL gender records are not limited to the highly incomplete
records. Missing gender also occurs in otherwise valid-looking customer
records.

------------------------------------------------------------------------

# 15. Step 1 Conclusion

The Bronze table `bronze.crm_customer_master` has been fully explored
from a data-quality perspective.

The exploration covered:

-   Sample data
-   NULL values
-   Duplicate identifiers
-   Identifier patterns
-   Name completeness
-   Name whitespace
-   Marital-status distribution
-   Gender distribution
-   Date completeness
-   Date range
-   Duplicate-record relationships

### No transformation has been performed.

The next phase is:

``` text
Silver Layer — Step 2
Define Cleaning & Transformation Rules
```

