# PostgreSQL Data Warehouse — Silver Layer
## Step 6 — Consolidated Load Procedure & Execution Validation

| Field | Detail |
|---|---|
| Date | 23 December 2026 |
| Companion script | `load_silver.sql` |
| Procedure | `silver.load_silver()` |
| Load strategy | Full refresh — TRUNCATE + INSERT |
| Scope | Six CRM and ERP tables |
| Status | Implemented; execution and selected quality checks passed |

## 1. Objective

Consolidate the six Step 4 load and transformation scripts into a reusable PostgreSQL stored procedure, incorporating the approved corrections from Step 5.6. The procedure refreshes the Silver layer in a single call, records execution information and propagates loading failures to the caller.

## 2. Procedure Design

```mermaid
flowchart TD
    A[CALL silver.load_silver] --> B[Start batch timer]
    B --> C[Load three CRM tables]
    C --> D[Load three ERP tables]
    D --> E[Report total duration]
    E --> F[Separate quality verification]
    C -. Error .-> G[Log error and re-raise]
    D -. Error .-> G
```

| Component | Implementation |
|---|---|
| Source | Bronze tables |
| Target | Silver tables |
| Transformation | Existing Step 4 logic and Step 5.6 corrections |
| Load scope | Full refresh |
| Write strategy | TRUNCATE followed by INSERT |
| Logging | RAISE NOTICE |
| Timing | CLOCK_TIMESTAMP() |
| Row count | GET DIAGNOSTICS ... ROW_COUNT |
| Error handling | WHEN OTHERS, SQLERRM, SQLSTATE, RAISE |

### 2.1 Loading sequence

| Order | Source | Target |
|---:|---|---|
| 1 | `bronze.crm_customer_master` | `silver.crm_customer_master` |
| 2 | `bronze.crm_product_master` | `silver.crm_product_master` |
| 3 | `bronze.crm_sales_transactions` | `silver.crm_sales_transactions` |
| 4 | `bronze.customer_demographics` | `silver.customer_demographics` |
| 5 | `bronze.customer_location` | `silver.customer_location` |
| 6 | `bronze.product_category` | `silver.product_category` |

### 2.2 Transformation integration

The procedure consolidates the existing transformation logic rather than introducing a new transformation stage. The approved Step 5.6 policies include preserving unknown product costs as NULL and recovering missing order dates only where consistent same-order evidence supports the recovery.

The deferred defensive date validation is implemented for `order_date`, `ship_date` and `due_date`. Example from the procedure:

```sql
CASE
    WHEN order_date = 0
        OR LENGTH(order_date::TEXT) <> 8
        OR NOT pg_input_is_valid(order_date::TEXT, 'date')
    THEN NULL
    ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
END AS order_date
```

The full transformation statements are maintained in `load_silver.sql`; they are not duplicated in this report.

## 3. Execution Logging and Error Handling

### 3.1 Timing and loaded rows

After each INSERT, the procedure captures the number of affected rows and calculates elapsed time:

```sql
GET DIAGNOSTICS loaded_rows = ROW_COUNT;
end_time := CLOCK_TIMESTAMP();
RAISE NOTICE '>> Rows loaded: %', loaded_rows;
RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
```

- `ROW_COUNT` captures the preceding INSERT's affected rows without a separate count query.
- `CLOCK_TIMESTAMP()` measures actual elapsed time rather than a fixed transaction-start timestamp.
- The batch timer covers all six table loads and associated procedure overhead.

### 3.2 Exception handling

```sql
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'ERROR OCCURRED WHILE LOADING SILVER LAYER';
        RAISE NOTICE 'ERROR MESSAGE: %', SQLERRM;
        RAISE NOTICE 'ERROR STATE: %', SQLSTATE;
        RAISE;
```

The final `RAISE` propagates the error rather than silently reporting success. The procedure has no internal commits; a loading error caught by this exception block rolls back the changes within the block. Failure handling was inspected in the script but was not tested by deliberately inducing an error.

## 4. Initial Execution

After creating the procedure using `load_silver.sql`, execute:

```sql
CALL silver.load_silver();
```

| Table | Expected rows | Loaded rows | Duration (s) | Result |
|---|---:|---:|---:|---|
| crm_customer_master | 18,484 | 18,484 | 0.289707 | Pass |
| crm_product_master | 397 | 397 | 0.017373 | Pass |
| crm_sales_transactions | 60,398 | 60,398 | 0.986333 | Pass |
| customer_demographics | 18,484 | 18,484 | 0.285917 | Pass |
| customer_location | 18,484 | 18,484 | 0.219114 | Pass |
| product_category | 37 | 37 | 0.042577 | Pass |
| **Total** | **116,284** | **116,284** | **1.846112** | **Pass** |

```text
NOTICE: LOADING SILVER LAYER IS COMPLETED
NOTICE: >> TOTAL LOAD DURATION: 1.846112 seconds
CALL
Query returned successfully in 2 secs 44 msec.
```

The batch duration is the procedure's measured time; the pgAdmin query duration is reported separately. Expected counts describe the current dataset and are not hardcoded into the procedure.

## 5. Post-Load Quality Verification

### 5.1 Product cost preservation

```sql
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (
        WHERE product_cost IS NULL
    ) AS null_costs,
    COUNT(*) FILTER (
        WHERE product_cost = 0
    ) AS zero_costs
FROM silver.crm_product_master;
```

| Metric | Expected | Observed |
|---|---:|---:|
| Total records | 397 | 397 |
| NULL costs | 2 | 2 |
| Zero costs | 0 | 0 |

**Result:** Pass — unknown costs remain NULL instead of being represented as zero.

### 5.2 Sales transformation verification

```sql
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (
        WHERE order_date IS NULL
    ) AS missing_order_dates,
    SUM(sales_amount) AS total_sales,
    SUM(quantity) AS total_quantity,
    COUNT(*) FILTER (
        WHERE sales_amount IS DISTINCT FROM
              quantity * unit_price
    ) AS formula_mismatches
FROM silver.crm_sales_transactions;
```

| Metric | Expected | Observed |
|---|---:|---:|
| Total records | 60,398 | 60,398 |
| Missing order dates | 3 | 3 |
| Total sales | 29,356,250 | 29,356,250 |
| Total quantity | 60,423 | 60,423 |
| Formula mismatches | 0 | 0 |

**Result:** Pass — selected sales quality metrics match the approved Step 5.6 outcomes. The three unresolved order dates remain NULL.

## 6. Repeatability Test

Execute the same procedure again against the current Bronze dataset:

```sql
CALL silver.load_silver();
```

| Table | First load rows | Second load rows | Second duration (s) |
|---|---:|---:|---:|
| crm_customer_master | 18,484 | 18,484 | 0.258609 |
| crm_product_master | 397 | 397 | 0.013777 |
| crm_sales_transactions | 60,398 | 60,398 | 0.860342 |
| customer_demographics | 18,484 | 18,484 | 0.188195 |
| customer_location | 18,484 | 18,484 | 0.217069 |
| product_category | 37 | 37 | 0.009128 |
| **Total** | **116,284** | **116,284** | **1.548913** |

```text
NOTICE: LOADING SILVER LAYER IS COMPLETED
NOTICE: >> TOTAL LOAD DURATION: 1.548913 seconds
CALL
Query returned successfully in 1 secs 707 msec.
```

Both executions completed successfully with identical loaded row counts. This confirms repeatable full-refresh loading at the row-count level, with no observed accumulation of rows between executions. The second execution was faster, but two runs are insufficient to establish a performance benchmark.

## 7. Final Assessment

| Check | Status |
|---|---|
| Consolidated procedure implemented | Pass |
| All six tables loaded successfully | Pass |
| Defensive date validation integrated | Implemented |
| Expected loaded row counts | Pass |
| Product cost verification | Pass |
| Sales quality verification | Pass |
| Repeat load row counts | Pass |
| Error propagation | Implemented; failure injection not performed |

### Validation boundaries

- The two quality-query results were confirmed before the reported second execution; a separate post-second-load result was not recorded.
- Repeatability was verified through loaded row counts, not a complete row-by-row comparison.
- The current dataset does not establish behavior for every possible future malformed date.
- Gold-layer customer reconciliation and historical product mapping remain outside this procedure's scope.

## 8. Conclusion

Step 6 consolidates the Silver transformations into a reusable full-refresh procedure. Both recorded executions successfully loaded 116,284 records across six tables, and the selected post-load quality checks matched the expected results.

The Silver loading implementation and planned execution checks are complete within the documented validation scope. The next project stage is Gold-layer design and implementation.
