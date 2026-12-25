# Silver Layer — Step 1: Explore & Understand Data

## Table: `bronze.crm_sales_transactions`

### Objective

Explore the Bronze sales transaction data before applying any Silver-layer cleaning or transformation.

**No transformation was applied in this step.**

---

## 1. Initial Sample

```sql
SELECT *
FROM bronze.crm_sales_transactions
LIMIT 10;
```

### Columns observed

- `order_number` — order identifier
- `product_code` — product code used in sales transactions
- `customer_id` — customer identifier
- `order_date` — order date
- `ship_date` — shipment date
- `due_date` — due date
- `sales_amount` — sales amount
- `quantity` — quantity sold
- `unit_price` — unit price

---

## 2. Table Structure and Total Records

```sql
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'bronze'
  AND table_name = 'crm_sales_transactions'
ORDER BY ordinal_position;

SELECT COUNT(*) AS total_rows
FROM bronze.crm_sales_transactions;
```

### Findings

- Total records: **60,398**

---

## 3. Order Number and Product Code

```sql
SELECT
    COUNT(order_number) AS order_number_not_null,
    COUNT(order_number) AS unique_order_number,
    COUNT(product_code) AS product_code_not_null,
    COUNT(DISTINCT product_code) AS unique_product_codes
FROM bronze.crm_sales_transactions;
```

### Findings

- `order_number`: 60,398 non-null values.
- `product_code`: 60,398 non-null values.
- Distinct `product_code` values: **130**.

> Note: the query used `COUNT(order_number)` for `unique_order_number`, so it confirms the non-null count but does **not** prove that all order numbers are unique.

### Product Code Occurrence

```sql
SELECT
    product_code,
    COUNT(*) AS occurrence_count
FROM bronze.crm_sales_transactions
GROUP BY product_code
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC;
```

### Findings

All **130 product codes** appeared more than once.

Examples:
- `WB-H098` → 4,244 transactions
- `PK-7098` → 3,191 transactions
- `TT-M928` → 3,095 transactions

### Product Code and Order Relationship

```sql
SELECT
    product_code,
    COUNT(DISTINCT order_number) AS unique_orders
FROM bronze.crm_sales_transactions
GROUP BY product_code
ORDER BY unique_orders DESC;
```

### Observation

The `COUNT(*)` result and `COUNT(DISTINCT order_number)` result matched for the product-code checks.

This shows that the same `product_code` was not repeated within the same `order_number` in the observed data.

---

## 4. Customer ID

```sql
SELECT
    COUNT(customer_id) AS customer_id_not_null,
    COUNT(DISTINCT customer_id) AS unique_customer_ids
FROM bronze.crm_sales_transactions;
```

### Findings

- `customer_id`: 60,398 non-null values.
- Distinct customers: **18,484**.

### Customer Transaction Frequency

```sql
SELECT
    customer_id,
    COUNT(*) AS transaction_count
FROM bronze.crm_sales_transactions
GROUP BY customer_id
ORDER BY transaction_count DESC;
```

Examples:
- Customer `11185` → 68 transactions
- Customer `11300` → 67 transactions
- Customer `11277` → 65 transactions

Some customers have only one transaction.

### Customer and Order Relationship

```sql
SELECT
    customer_id,
    order_number,
    COUNT(*) AS row_count
FROM bronze.crm_sales_transactions
GROUP BY customer_id, order_number
HAVING COUNT(*) > 1
ORDER BY row_count DESC;
```

### Findings

- **17,991 customer-order groups** have more than one transaction row.
- Examples:
  - Customer `20046`, Order `SO58845` → 8 rows
  - Customer `16916`, Order `SO70714` → 8 rows

### Observation

```text
One customer
    ↓
Many orders

One order
    ↓
Many transaction rows / products
```

---

## 5. Order Date

```sql
SELECT
    COUNT(order_date) AS order_date_not_null,
    COUNT(DISTINCT order_date) AS unique_order_dates,
    MIN(order_date) AS min_order_date,
    MAX(order_date) AS max_order_date
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `order_date`: **60,398**
- Unique order dates: **1,127**
- Minimum value: **0**
- Maximum value: **20140128**

### Order Date = 0

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE order_date = 0;
```

### Finding

- `order_date = 0` → **17 records**.

The 17 records still contain `ship_date` and `due_date` values.

### Observation

`0` is being used as an invalid/missing placeholder in `order_date`.

No transformation was applied at this stage.

---

## 6. Ship Date

```sql
SELECT
    COUNT(ship_date) AS ship_date_not_null,
    COUNT(DISTINCT ship_date) AS unique_ship_dates,
    MIN(ship_date) AS min_ship_date,
    MAX(ship_date) AS max_ship_date
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `ship_date`: **60,398**
- Unique ship dates: **1,124**
- Minimum: **20110105**
- Maximum: **20140204**

### Ship Date = 0

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE ship_date = 0;
```

### Finding

- `ship_date = 0` → **0 records**.

### Ship Date Distribution

Multiple transactions occur on the same ship date.

Examples:
- `20131219` → 263 transactions
- `20131008` → 246 transactions
- `20130612` → 241 transactions

---

## 7. Date Relationship Checks

### Order Date vs Ship Date

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE order_date <> 0
  AND order_date > ship_date;
```

### Finding

- Result: **0 rows**.

For valid `order_date` values:

```text
order_date ≤ ship_date
```

### Ship Date vs Due Date

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE ship_date > due_date;
```

### Finding

- Result: **0 rows**.

The observed date sequence is:

```text
order_date ≤ ship_date ≤ due_date
```

---

## 8. Due Date

```sql
SELECT
    COUNT(due_date) AS due_date_not_null,
    COUNT(DISTINCT due_date) AS unique_due_dates,
    MIN(due_date) AS min_due_date,
    MAX(due_date) AS max_due_date
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `due_date`: **60,398**
- Unique due dates: **1,124**
- Minimum: **20110110**
- Maximum: **20140209**

---

## 9. Sales Amount

```sql
SELECT
    COUNT(sales_amount) AS sales_amount_not_null,
    COUNT(DISTINCT sales_amount) AS unique_sales_amount,
    MIN(sales_amount) AS min_sales_amount,
    MAX(sales_amount) AS max_sales_amount
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `sales_amount`: **60,390**
- NULL values: **8**
- Unique values: **48**
- Minimum: **-54**
- Maximum: **3578**

### Negative Sales Amount

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE sales_amount < 0;
```

### Finding

- Negative `sales_amount`: **3 records**
- Values: `-18`, `-54`, `-35`

### NULL Sales Amount

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE sales_amount IS NULL;
```

### Finding

- NULL `sales_amount`: **8 records**.

The 8 records still contain `quantity` and `unit_price`.

### Calculated Sales Amount for NULL Values

```sql
SELECT
    order_number,
    product_code,
    quantity,
    unit_price,
    quantity * unit_price AS calculated_sales_amount
FROM bronze.crm_sales_transactions
WHERE sales_amount IS NULL;
```

### Observation

For all 8 NULL `sales_amount` records, `quantity × unit_price` produced a calculated value.

No replacement rule was applied.

### Sales Amount vs Quantity × Unit Price

```sql
SELECT
    order_number,
    product_code,
    quantity,
    unit_price,
    sales_amount,
    quantity * unit_price AS calculated_sales_amount
FROM bronze.crm_sales_transactions
WHERE sales_amount <> quantity * unit_price;
```

### Finding

- **20 mismatch records** were returned.

The mismatches included:
- quantity greater than 1 while `sales_amount` did not equal `quantity × unit_price`
- negative `unit_price` values
- negative `sales_amount` values
- other value inconsistencies

### Observation

The raw dataset does **not** consistently follow:

```text
sales_amount = quantity × unit_price
```

No cleaning rule was decided in Step 1.

---

## 10. Quantity

```sql
SELECT
    COUNT(quantity) AS quantity_not_null,
    COUNT(DISTINCT quantity) AS unique_quantity,
    MIN(quantity) AS min_quantity,
    MAX(quantity) AS max_quantity
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `quantity`: **60,398**
- Unique quantities: **6**
- Minimum: **1**
- Maximum: **10**

### Quantity Distribution

```sql
SELECT
    quantity,
    COUNT(*) AS occurrence_count
FROM bronze.crm_sales_transactions
GROUP BY quantity
ORDER BY quantity ASC;
```

### Findings

| Quantity | Transactions |
|---:|---:|
| 1 | 60,387 |
| 2 | 7 |
| 3 | 1 |
| 4 | 1 |
| 5 | 1 |
| 10 | 1 |

### Observation

- 60,387 of 60,398 transactions have quantity = 1.
- Only 11 transactions have quantity greater than 1.
- No NULL, zero, or negative quantity was found from the observed range.

---

## 11. Unit Price

```sql
SELECT
    COUNT(unit_price) AS unit_price_not_null,
    COUNT(DISTINCT unit_price) AS unit_price_quantity,
    MIN(unit_price) AS min_unit_price,
    MAX(unit_price) AS max_unit_price
FROM bronze.crm_sales_transactions;
```

### Findings

- Non-null `unit_price`: **60,391**
- NULL values: **7**
- Unique values: **46**
- Minimum: **-1701**
- Maximum: **3578**

### Negative Unit Price

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price < 0;
```

### Finding

- Negative `unit_price`: **5 records**
- Values: `-769`, `-30`, `-22`, `-1701`, `-21`

### Unit Price = 0

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price = 0;
```

### Finding

- `unit_price = 0` → **0 records**.

### NULL Unit Price

```sql
SELECT *
FROM bronze.crm_sales_transactions
WHERE unit_price IS NULL;
```

### Finding

- NULL `unit_price`: **7 records**.

The 7 records still contain `sales_amount` and `quantity`.

### Calculated Unit Price for NULL Values

```sql
SELECT
    order_number,
    product_code,
    quantity,
    sales_amount,
    sales_amount / quantity AS calculated_unit_price
FROM bronze.crm_sales_transactions
WHERE unit_price IS NULL;
```

### Observation

For all 7 NULL `unit_price` records, `sales_amount ÷ quantity` produced a calculated unit price.

No replacement rule was applied.

---

## 12. Customer Relationship with Customer Master

```sql
SELECT
    s.customer_id
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_customer_master c
    ON s.customer_id = c.customer_id
WHERE c.customer_id IS NULL;
```

### Finding

- Result: **0 rows**

Every `customer_id` found in the sales transaction table has a matching `customer_id` in `bronze.crm_customer_master`.

---

## 13. Product Code Relationship with Product Master

### Exact Match Check

```sql
SELECT
    s.product_code
FROM bronze.crm_sales_transactions s
LEFT JOIN bronze.crm_product_master p
    ON s.product_code = p.product_code
WHERE p.product_code IS NULL;
```

### Findings

- **60,398 transaction rows** had no exact product-code match.
- Distinct unmatched sales product codes: **130**

This initially looked like a missing-product relationship.

### Investigating the Code Format

```sql
SELECT *
FROM bronze.crm_product_master
WHERE product_code LIKE '%BC-M005%';
```

Observed:

```text
Sales product_code:  BC-M005
Master product_code: AC-BC-BC-M005
```

### Suffix Pattern Check

```sql
SELECT DISTINCT
    s.product_code AS sales_product_code,
    p.product_code AS master_product_code
FROM bronze.crm_sales_transactions s
JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code
LIMIT 20;
```

Examples:

```text
BK-R89R-48   → BI-RB-BK-R89R-48
TI-M267      → AC-TI-TI-M267
PK-7098      → AC-TT-PK-7098
RA-H123      → AC-BR-RA-H123
```

### Quantifying the Pattern

```sql
SELECT
    COUNT(DISTINCT s.product_code) AS total_sales_product_codes,
    COUNT(DISTINCT CASE
        WHEN p.product_code IS NOT NULL
        THEN s.product_code
    END) AS matched_product_codes
FROM (
    SELECT DISTINCT product_code
    FROM bronze.crm_sales_transactions
) s
LEFT JOIN bronze.crm_product_master p
    ON p.product_code LIKE '%' || s.product_code;
```

### Findings

- Total distinct sales product codes: **130**
- Matched using the suffix pattern: **130**

### Observation

The sales and product-master systems use **different product-code formats**.

The sales code appears as a suffix inside the product-master code.

Therefore, exact equality does not work, but the observed suffix relationship matches all **130 distinct sales product codes**.

No transformation was applied in Step 1.

---

# 14. Data Quality Summary

| Column / Relationship | Findings |
|---|---|
| `order_number` | 60,398 non-null; uniqueness was not independently established by the query used |
| `product_code` | 60,398 non-null; 130 unique; all 130 repeated across transactions |
| `customer_id` | 60,398 non-null; 18,484 unique |
| `order_date` | 60,398 non-null; 17 records have value `0` |
| `ship_date` | 60,398 non-null; 1,124 unique; no `0` records |
| `due_date` | 60,398 non-null; 1,124 unique |
| Date relationship | Valid `order_date ≤ ship_date`; `ship_date ≤ due_date` in checked records |
| `sales_amount` | 8 NULL; 3 negative; 48 unique; 20 mismatches with `quantity × unit_price` |
| `quantity` | 60,398 non-null; range 1–10; 60,387 rows have quantity 1 |
| `unit_price` | 7 NULL; 5 negative; no zero values; 46 unique |
| Customer relationship | 0 unmatched customer IDs |
| Product relationship | Exact match fails, but all 130 sales product codes match the master using the observed suffix pattern |

---

# 15. Step 1 Conclusion

The Bronze table `bronze.crm_sales_transactions` has been explored from a data-quality and relationship perspective.

The exploration covered:

- Sample data
- Table structure
- Record count
- Order and product codes
- Customer IDs
- Customer/order relationship
- Order, ship and due dates
- Date relationships
- Sales amount
- Quantity
- Unit price
- Customer master relationship
- Product master relationship
- Product-code format mismatch

### Key observations

- The table contains **60,398 transaction rows**.
- One customer can have many orders.
- One order can contain multiple transaction rows/products.
- `order_date` contains **17 zero-value records**.
- `sales_amount` and `unit_price` contain NULL and negative values.
- `sales_amount = quantity × unit_price` is **not consistently true** in the raw data.
- Customer IDs match the customer master.
- Product codes do not match the product master through exact equality, but all 130 distinct sales product codes match through the observed suffix pattern.

### No transformation has been performed.

The next phase is:

```text
Silver Layer — Step 2
Define Cleaning & Transformation Rules
```
