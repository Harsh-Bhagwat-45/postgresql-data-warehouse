---
title: "Silver Layer — Step 2: Cleaning & Transformation Rules"
table: "bronze.crm_sales_transactions"
status: "Step 2 rules revised after verified Step 4.3 implementation"
---

# SILVER LAYER — STAGE 2
## Cleaning and Transformation Rules
### Table: `bronze.crm_sales_transactions`

## Purpose

Document the Step 1 findings, Step 2 investigations, and evidence-based cleaning/transformation decisions.

**Note:** No Silver table was created and no cleaning or transformation was applied during Step 2. The SQL working file contains investigation queries only. The original findings are preserved below; revised rules and implementation evidence from Step 4.3 are explicitly identified. Step 4.3 execution and validation results were confirmed by the user.

---

## 1. `order_number` — Order Identifier

### Findings
- Total rows: **60,398**
- Non-NULL order numbers: **60,398**
- Distinct order numbers: **27,659**
- Excess appearances due to repeated order numbers: **32,739**
- **17,991** order numbers contain more than one transaction row.
- No repeated `(order_number, product_code)` combination was found.
- All order numbers have length **7**.
- All values match the pattern `SO` followed by five digits (`SO[0-9]{5}`).
- No leading or trailing whitespace was found.

Examples of orders with multiple transaction rows include `SO70714` and `SO58845`, each having 8 rows.

### Interpretation
Repeated `order_number` values represent orders containing multiple product transaction rows. Repetition of the order number alone is not evidence of duplicate transaction records.

### Cleaning rule
**Retain `order_number` as it is. Do not deduplicate Sales records based on `order_number`. No cleaning or transformation is required.**

### Justification
The order-number format is consistent, all values are populated, and no repeated order/product combination was found in the investigation.

---

## 2. `product_code` — Sales-to-Product-Master Mapping

### Findings
- Total Sales records: **60,398**
- Non-NULL sales product codes: **60,398**
- Distinct sales product codes: **130**
- Code lengths observed: **7, 9, and 10** characters.
- Hyphen counts observed: **1 or 2**.
- No leading or trailing whitespace was found.
- All 130 distinct sales product codes matched Product Master codes using suffix matching:
  `p.product_code LIKE '%' || s.product_code`.
- Each sales product code matched **one distinct** Product Master `product_code`; no ambiguous distinct-code mappings were found.
- No sales product code matched multiple distinct Product Master product names.
- Suffix validation query returned **177 mapping rows**, **177 suffix matches**, and **0 suffix mismatches**. The mapping-row count exceeds 130 because the join includes repeated/historical Product Master rows; the uniqueness check was based on distinct master product codes.

Examples:

| Sales product code | Product Master code | Extracted suffix |
|---|---|---|
| `BC-M005` | `AC-BC-BC-M005` | `BC-M005` |
| `BC-R205` | `AC-BC-BC-R205` | `BC-R205` |
| `BK-M18B-40` | `BI-MB-BK-M18B-40` | `BK-M18B-40` |
| `BK-M18B-42` | `BI-MB-BK-M18B-42` | `BK-M18B-42` |

### Interpretation
The sales product code is represented as a suffix of the full Product Master code. The investigated suffix mapping is unique at the distinct master-code level and consistent in the validation result.

### Cleaning / transformation rule
Retain Sales `product_code` unchanged during Step 4.3. Use suffix-based mapping for later integration validation; Product Master already stores the extracted suffix in Silver. No join is performed during the Sales load.

The investigated suffix extraction expression is:

```sql
SUBSTRING(product_code FROM 7)
```

**No trimming or deduplication of Sales records is required based on the current findings.**

### Justification
The suffix validation returned no mismatches. The mapping preserves the relationship between the Sales code and the corresponding full Product Master code. Historical Product Master versions can multiply Sales rows in a direct join. Cross-table mapping validation is reserved for Step 5.

---

## 3. `customer_id` — Customer Identifier / Master Relationship

### Findings
- Non-NULL customer IDs: **60,398**
- Distinct Sales customer IDs: **18,484**
- All **18,484** distinct Sales customer IDs exist in `bronze.crm_customer_master`.
- Customer ID values have a consistent length of **5 digits**.
- The Customer Master contains repeated `customer_id` values.
- A direct Sales-to-Customer-Master `LEFT JOIN` returned **60,407** rows instead of the original **60,398** rows because repeated master IDs multiply matching Sales rows.

### Interpretation
The Sales customer identifiers are complete, consistently formatted, and refer to IDs present in Customer Master. The extra rows observed in a direct join are caused by duplicate customer IDs in the master table, not by extra Sales records.

### Cleaning rule
**Retain Sales `customer_id` as it is. No cleaning or transformation is required.**

Step 4.3 loads Sales without a Customer Master join. Validate the relationship against Silver Customer Master in Step 5. Do not deduplicate Sales rows by `customer_id`.

### Justification
All distinct Sales customer IDs matched the master. Five-digit format and non-null completeness were confirmed. Duplicate master keys must be considered in join design so row counts are not unintentionally multiplied.

---

## 4. `order_date` — Order Date Placeholder and Data Type

### Findings
- Non-NULL values: **60,398**
- Distinct values: **1,127**
- Minimum value: **0**
- Maximum value: **20140128**
- `order_date = 0`: **17 records**.
- For all 17 placeholder records, `ship_date` and `due_date` were populated.
- The source column is stored as an integer date value.

### Step 4.3 investigation — additional malformed dates
The initial `TO_DATE(NULLIF(order_date, 0)::TEXT, 'YYYYMMDD')` conversion failed with SQLSTATE `22007` (source string too short for MM). A length check excluding zero values revealed two additional records:

| Order number | Raw order date | Ship date | Due date |
|---|---:|---:|---:|
| SO69215 | 32154 | 20131102 | 20131107 |
| SO69215 | 5489 | 20131102 | 20131107 |

Total invalid order dates: **19** (17 zero placeholders + 2 malformed non-zero values).

### Interpretation
Neither zero placeholders nor malformed values establish a reliable order date. Ship and due dates do not justify imputing the missing date.

### Revised cleaning / transformation rules
1. Replace zero values and values whose text length is not eight with NULL.
2. Convert remaining integer dates to PostgreSQL `DATE`.
3. Do not impute dates from shipping or due dates.

```sql
CASE
    WHEN order_date = 0 OR LENGTH(order_date::TEXT) <> 8
    THEN NULL
    ELSE TO_DATE(order_date::TEXT, 'YYYYMMDD')
END AS order_date
```

### Validation and justification
Step 4.3 confirmed 19 NULL order dates, 60,379 populated dates and 60,398 retained records. The revised expression handles observed malformed lengths, but eight digits alone do not guarantee a valid calendar date. Comprehensive calendar-date validation is not established by this rule.

---

## 5. `ship_date` — Shipping Date

### Findings
- Non-NULL values: **60,398**
- Distinct values: **1,124**
- Minimum: **20110105**
- Maximum: **20140204**
- `ship_date = 0`: **0 records**.
- No violations of `ship_date <= due_date` were found.

### Cleaning / transformation rules
1. Convert the integer date value to PostgreSQL **`DATE`** type.
2. No actual zero-to-NULL cleaning is required based on the observed data.
3. Apply the same defensive zero and length checks as `order_date`.

```sql
CASE
    WHEN ship_date = 0 OR LENGTH(ship_date::TEXT) <> 8
    THEN NULL
    ELSE TO_DATE(ship_date::TEXT, 'YYYYMMDD')
END AS ship_date
```

Step 4.3 confirmed zero NULL values after conversion.

### Justification
All ship dates are populated and no zero placeholder was observed. The date conversion standardizes the column's data type.

---

## 6. `due_date` — Due Date

### Findings
- Non-NULL values: **60,398**
- Distinct values: **1,124**
- Minimum: **20110110**
- Maximum: **20140209**

### Observed date sequence

```text
order_date <= ship_date <= due_date

CASE
    WHEN due_date = 0
        OR LENGTH(due_date::TEXT) <> 8
    THEN NULL
    ELSE TO_DATE(due_date::TEXT, 'YYYYMMDD')
END AS due_date
```

The observed sequence held for records with a valid order date. Step 4.3 post-load checks confirmed zero known-date ordering violations; missing order dates were counted separately.

### Cleaning / transformation rules
1. Convert the integer date value to PostgreSQL **`DATE`** type.
2. No actual zero-to-NULL cleaning is required based on the observed data.
3. Retain the proposed defensive zero handling using `NULLIF(due_date, 0)` for consistency with date-column processing.

### Justification
The due-date values are populated and the observed date ordering is consistent with the business sequence.

---

## 7. `sales_amount` — Sales Amount Business Rule

### Business rule
The intended relationship is:

```text
sales_amount = quantity * unit_price
```

### Findings
- Non-NULL values: **60,390**
- NULL values: **8**
- Distinct values: **48**
- Minimum: **-54**
- Maximum: **3578**
- Negative values: **3**
- The Step 1 comparison identified **20 records** where `sales_amount <> quantity * unit_price` (the comparison does not itself include NULL comparisons).

### Step 4.3 investigation — remaining inconsistencies
After cleaning unit prices, the NULL-safe comparison identified **23** affected sales amounts: 8 NULL, 3 negative, 2 zero and 10 positive but inconsistent values. These counts describe the post-price-cleaning investigation, not the original Step 1 comparison.

| Original amount | Quantity | Cleaned unit price | Corrected amount |
|---:|---:|---:|---:|
| NULL | 1 | 9 | 9 |
| -18 | 1 | 9 | 9 |
| 0 | 1 | 10 | 10 |
| 35 | 2 | 35 | 70 |
| 64 | 4 | 64 | 256 |
| 40 | 1 | 2 | 2 |

### Revised cleaning / transformation rules
Clean `unit_price` first in a CTE. Recalculate sales amounts that are NULL, non-positive or inconsistent with quantity multiplied by cleaned unit price. Otherwise retain the original amount.

```sql
CASE
    WHEN sales_amount IS NULL
        OR sales_amount <= 0
        OR sales_amount IS DISTINCT FROM quantity * cleaned_unit_price
    THEN quantity * cleaned_unit_price
    ELSE sales_amount
END AS sales_amount
```

### Validation and justification
All 23 remaining affected amounts were corrected. Consolidated validation and post-load checks confirmed zero invalid quantities, unit prices, sales amounts and formula mismatches across 60,398 records.

The implementation treats quantity and cleaned unit price as authoritative. This establishes internal consistency, not independent accuracy of original transactions or proof that negative amounts never represent returns. Missing or unusable inputs may prevent reliable derivation in future data.

---

## 8. `quantity` — Transaction Quantity

### Findings
- Non-NULL values: **60,398**
- Distinct values: **6**
- Range: **1–10**
- **60,387** records have `quantity = 1`; **11** records have quantity greater than 1.
- No NULL or negative quantity values were observed.
- A zero-quantity check first returned 1, but the later check and record inspection returned **0 records**. The latest confirmed finding is that no zero-quantity record exists.

### Cleaning rule
**Retain `quantity` as it is. No actual cleaning or transformation is required based on the latest confirmed investigation.**

For defensive handling in the future unit-price calculation, treat `quantity = 0` as NULL before division if such a value appears:

```sql
NULLIF(quantity, 0)
```

### Justification
The latest investigation confirms quantities are populated and positive. Defensive handling is retained only to prevent division by zero during derivation of `unit_price`.

---

## 9. `unit_price` — Unit Price Business Rule

### Findings
- Non-NULL values: **60,391**
- NULL values: **7**
- Distinct values: **46**
- Minimum: **-1701**
- Maximum: **3578**
- Negative values: **5**
- No zero unit-price values were observed in Step 1.

### Cleaning / transformation rules — User decision
1. If `unit_price` is **zero or NULL**, derive it using:

   ```sql
   sales_amount::NUMERIC / NULLIF(quantity, 0)
   ```

2. If `quantity = 0`, replace it with NULL before division to avoid division by zero. The latest investigation found no zero quantity in the current data.
3. If `unit_price` is **negative**, convert it to positive.
4. If a negative unit price is converted to positive, recalculate `sales_amount` using:

   ```sql
   quantity * unit_price
   ```

### Implemented expression and validation

```sql
CASE
    WHEN unit_price IS NULL OR unit_price = 0
    THEN sales_amount::NUMERIC / NULLIF(quantity, 0)
    WHEN unit_price < 0 THEN ABS(unit_price)
    ELSE unit_price
END AS cleaned_unit_price
```

NUMERIC casting avoids integer division truncation. Step 4.3 confirmed seven missing prices derived and five negative prices corrected; zero invalid unit prices remained. Sales amount is evaluated after this transformation using the cleaned price.

### Important implementation consideration
When deriving `unit_price`, the formula requires a usable `sales_amount` and non-zero `quantity`. Where those inputs are unavailable, the derivation may remain NULL and should be validated rather than imputed without evidence.

### Justification
The user selected the amount-divided-by-quantity rule for missing/zero unit price, and selected positive unit prices with sales-amount recalculation for negative prices.

---

## Final Step 2 Summary

| Column | Issue | Rule / Decision |
|---|---|---|
| `order_number` | Repeated order numbers across transaction rows | Retain as-is; no Sales deduplication |
| `product_code` | Sales code is a suffix of Product Master code | Retain Sales code; validate suffix mapping in Step 5; no join during load |
| `customer_id` | Customer Master contains repeated IDs, causing join row multiplication | Retain Sales ID; no join during load; validate in Step 5 |
| `order_date` | 17 zero placeholders and 2 malformed values | Replace zero or non-eight-digit-length values with NULL; convert to `DATE` |
| `ship_date` | Integer date type; no zero values | Convert to `DATE`; defensive zero and length checks |
| `due_date` | Integer date type; observed date sequence consistent | Convert to `DATE`; defensive zero and length checks |
| `sales_amount` | 23 remaining invalid or inconsistent amounts after price cleaning | Recalculate NULL, non-positive or mismatched amounts using `quantity * cleaned_unit_price` |
| `quantity` | No NULL/negative values; latest check found no zeros | Retain as-is; defensive zero-to-NULL before division |
| `unit_price` | 7 NULLs, 5 negatives | Derive zero/NULL using NUMERIC division and NULLIF; convert negative to positive; then validate sales amount |

## Step 4.3 — Implementation confirmation

| Check | User-confirmed result |
|---|---:|
| Silver rows | 60,398 |
| Distinct orders | 27,659 |
| Distinct products | 130 |
| Distinct customers | 18,484 |
| NULL order dates | 19 |
| NULL ship / due dates | 0 / 0 |
| Known-date sequence violations | 0 |
| Invalid quantities / prices / amounts | 0 / 0 / 0 |
| Financial formula mismatches | 0 |
| Duplicate order-product combinations | 0 |

**Status:** Step 2 rules revised to reflect completed Step 4.3. Detailed cross-table integration and quality validation remain reserved for Step 5. Bronze data was not modified.
