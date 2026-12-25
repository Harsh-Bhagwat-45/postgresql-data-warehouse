# PostgreSQL Data Warehouse — Silver Layer
## Step 5.1 | Table-Level Data Quality Validation — Working Report

| Field | Detail |
|---|---|
| Validation date | 20 December 2026 |
| Scope | Six Silver tables; business columns |
| Companion script | `01_table_level_validation.sql` |
| Status | Planned checks completed; policy discrepancies pending Step 5.6 |
| Evidence | Uploaded working SQL and results/confirmations reported during the validation session |
| Execution mode | Read-only queries; no data changes |

> This is a working validation report, not the final Silver quality certification. Numeric outputs explicitly supplied by the user are recorded as observed. Where the user confirmed completion without pasting the result grid, expected outputs are labeled as such. No database queries were independently executed while preparing this document.

## 1. Objective and methodology

Validate each table independently before checking relationships across Silver tables.

1. Reconcile Bronze and Silver record counts.
2. Check completeness and intentional NULL values.
3. Verify unique identifiers and observed composite grains.
4. Validate categories, formatting and surrounding whitespace.
5. Inspect numeric and date ranges.
6. Recalculate expected transformed values from Bronze and compare with Silver.

A PASS denotes the particular check, not proof that all business requirements are satisfied.

## 2. 5.1.1 — Row Count Validation

| Table | Bronze | Silver | Difference (B − S) | Status |
|---|---:|---:|---:|---|
| crm_customer_master | 18,494 | 18,484 | 10 | PASS — explained |
| crm_product_master | 397 | 397 | 0 | PASS |
| crm_sales_transactions | 60,398 | 60,398 | 0 | PASS |
| customer_demographics | 18,484 | 18,484 | 0 | PASS |
| customer_location | 18,484 | 18,484 | 0 | PASS |
| product_category | 37 | 37 | 0 | PASS |
| **Total** | **116,294** | **116,284** | **10** | **PASS** |

### Customer reduction reconciliation

| Metric | Count |
|---|---:|
| Bronze total | 18,494 |
| Non-NULL customer IDs | 18,490 |
| Distinct non-NULL customer IDs | 18,484 |
| NULL customer IDs excluded | 4 |
| Extra records from duplicate IDs | 6 |
| Expected Silver | 18,484 |
| Actual Silver | 18,484 |
| Unexplained count difference | 0 |

The 10-record reduction reconciles with the Step 4 filtering and latest-record selection policy. Aggregate retention is approximately 99.9914%; this is record retention, not a data-quality score. Latest-record selection was checked separately in 5.1.6.

**Technique:** Calculate both counts in one-row CTEs and use CROSS JOIN; joining individual source records is unnecessary.

```sql
COUNT(*) - COUNT(customer_id) AS null_records,
COUNT(customer_id) - COUNT(DISTINCT customer_id) AS additional_duplicate_records
```

## 3. 5.1.2 — NULL Validation

| Silver table | Total rows | Nonzero NULL counts | Other tested business columns | Status |
|---|---:|---|---|---|
| crm_customer_master | 18,484 | gender: 4,569 | 0 | PASS |
| crm_product_master | 397 | product_line: 17; product_end_date: 295 | 0 | PASS against Step 4; cost policy open |
| crm_sales_transactions | 60,398 | order_date: 19 | 0 | PASS |
| customer_demographics | 18,484 | birth_date: 16 | 0 | PASS |
| customer_location | 18,484 | None | 0 | PASS |
| product_category | 37 | None | 0 | PASS |

### Findings and interpretation

- Customer master: all tested business columns except gender are populated. Gender is 13,915 non-NULL (75.28%) and 4,569 NULL (24.72%). Step 2 explicitly preserved missing gender.
- Product master: all 397 identifiers, names, costs and start dates populated. Product line: 380 populated, 17 NULL. End date: 102 closed versions, 295 open versions. NULL end date represents absence of a next observed version; it does not itself prove a product is currently sold.
- Product cost: Step 2 planned to retain two unknown costs as NULL, whereas Step 4 used COALESCE(product_cost, 0). Actual 0 NULL is consistent with implemented logic, not the original policy.
- Sales: 17 zero date placeholders and two malformed nonzero date values became NULL; 60,379 order dates populated. Ship and due dates remain populated. No dates imputed.
- Demographics: 16 future birth dates became NULL, 18,468 populated; no imputation.
- Location and category: all tested columns populated.

### Customer gender distribution reconciliation

| Category | Bronze | Silver | Reduction |
|---|---:|---:|---:|
| M → Male | 7,068 | 7,067 | 1 |
| F → Female | 6,848 | 6,848 | 0 |
| NULL | 4,578 | 4,569 | 9 |
| Total | 18,494 | 18,484 | 10 |

The aggregate reduction agrees with row count reconciliation. The source-to-target check verifies the mapping for retained records.

**Technique:** COUNT(*) counts rows, COUNT(column) ignores NULL, and their difference counts NULLs. Optional or intentionally unknown attributes must be evaluated against rules rather than automatically treated as failures.

## 4. 5.1.3 — Uniqueness Validation

| Table | Tested key | Total | Distinct | Excess duplicate occurrences | Status |
|---|---|---:|---:|---:|---|
| Customer master | customer_id | 18,484 | 18,484 | 0 | PASS |
| Customer master | customer_code | 18,484 | 18,484 | 0 | PASS |
| Product master | product_id | 397 | 397 | 0 | PASS |
| Product master | (category_code, product_code, product_start_date) | 397 | 397 | 0 | PASS |
| Sales | (order_number, product_code) | 60,398 | 60,398 | 0 | PASS |
| Demographics | customer_code | 18,484 | 18,484 | 0 | PASS |
| Location | customer_code | 18,484 | 18,484 | 0 | PASS |
| Category | product_code | 37 | 37 | 0 | PASS |

Sales contains 27,659 distinct order numbers. Multiple products per order are expected; the order-product pair is unique in this dataset. This is observed grain, not an independently guaranteed source contract.

Product codes may repeat across historical versions. Do not deduplicate solely on product_code.

```sql
COUNT(DISTINCT (order_number, product_code))
```

NULL completeness was validated separately. A composite key prevents incorrect matches only when its uniqueness and intended grain have been established.

## 5. 5.1.4 — Standardization Validation

### Categorical distributions

| Table / attribute | Observed values and counts |
|---|---|
| CRM customer gender | Male 7,067; Female 6,848; NULL 4,569 |
| CRM marital status | Married 10,011; Single 8,473 |
| Product line | Road 162; Mountain 112; Standard 54; Touring 52; NULL 17 |
| Demographics gender | Male 8,612; Female 8,396; Unknown 1,476 |
| Product category | Bikes, Accessories, Clothing, Components (distinct values) |
| Maintenance status | Yes, No (distinct values) |

| Country | Records |
|---|---:|
| United States | 7,482 |
| Australia | 3,591 |
| United Kingdom | 1,913 |
| France | 1,810 |
| Germany | 1,780 |
| Canada | 1,571 |
| Unknown | 337 |
| **Total** | **18,484** |

### Format and whitespace checks

| Table | Checks | Result |
|---|---|---|
| Customer master | First name, last name, customer code whitespace | 0, 0, 0 |
| Product master | Category format; product code, name and line whitespace | 0, 0, 0, 0 |
| Sales | Order number and product code whitespace | Expected 0, 0 — confirmed |
| Demographics | Customer code format | 0 |
| Location | Customer code format and country whitespace | 0, 0 |
| Category | Product code format; category/subcategory/maintenance whitespace; obsolete CO_PD | 0, 0, 0, 0, 0 |

All tested checks pass against Step 4 implementation. Step 2 planned short gender/product-line codes; Step 4 expanded them. This policy/documentation difference remains open.

**SQL techniques:** TRIM for surrounding spaces, GROUP BY for distributions, DISTINCT for allowed category inspection, and PostgreSQL `!~` for nonmatching regex patterns. Tested patterns: `^AW[0-9]{8}$` and `^[A-Z]{2}_[A-Z]{2}$`. These are inferred formats, not proof of identifier correctness. NULL is checked separately.

## 6. 5.1.5 — Range Validation

### Numeric ranges

| Table / attribute | Minimum | Maximum | Observations |
|---|---:|---:|---|
| Customer ID | 11,000 | 29,483 | 0 nonpositive |
| Product cost | 0 | 2,171 | 0 negative; 2 zero (policy open) |
| Sales amount | 2 | 3,578 | 0 nonpositive |
| Quantity | 1 | 10 | 0 nonpositive |
| Unit price | 2 | 3,578 | 0 nonpositive |
| Customer age | 40 | 110 | 0 above exploratory threshold 120 |

### Date ranges

| Attribute | Earliest | Latest | Future dates |
|---|---|---|---:|
| Customer create date | 2025-10-06 | 2026-01-27 | 0 |
| Order date | 2010-12-29 | 2014-01-28 | 0 |
| Ship date | 2011-01-05 | 2014-02-04 | 0 |
| Due date | 2011-01-10 | 2014-02-09 | 0 |
| Birth date | 1916-02-10 | 1986-06-25 | 0 |

Product end dates before start dates: **0**. Future product start dates: **0**.

Age 110 is unusual, but does not violate an approved rule. AGE and CURRENT_DATE are execution-date dependent. The 120-year threshold is exploratory only.

Customer Location and Product Category: no business numeric/date columns; this check was not applicable. Metadata was not tested.

Status: PASS for tested ranges, with cost and unusual age observations. Sales date sequence and sales arithmetic business checks remain for 5.5.

## 7. 5.1.6 — Transformation Verification

**Approach:** Build an expected result from Bronze using the implemented transformation policy. Match the source/target using the appropriate identifier, count missing records and compare columns with NULL-safe IS DISTINCT FROM.

### Results ledger

Evidence labels: **Observed** = numeric output pasted; **Confirmed** = user reported expected results or completion without pasting numeric output. All listed expected counts are as specified during the session; confirmation-only results are not independently measured here.

| Check | Output in SELECT order / expected | Evidence | Assessment |
|---|---|---|---|
| 5.1.6.1 Customer latest record | 18,484; 0 missing; 0 incorrect dates | Confirmed same as expected | PASS |
| Customer attributes | 18,484; 0 code; 0 first name; 0 last name; 0 marital; 0 gender mismatches | Confirmed same as expected | PASS |
| Latest rank ties | 0 rows | Confirmed same as expected | PASS |
| 5.1.6.2 Product identity/codes | 397; 0 missing; 0 category; 0 product code mismatches | Observed | PASS |
| Product attributes | 397; 0 name; 0 cost; 0 line mismatches | Confirmed completion | PASS against Step 4 |
| Product validity dates | 397; 0 start; 0 end mismatches | Confirmed completion | PASS |
| 5.1.6.3 Sales identity | 60,398; 0 missing; 0 customer mismatches | Confirmed | PASS |
| Sales date conversion | 60,398; 0 order; 0 ship; 0 due mismatches | Confirmed completion | PASS |
| Sales quantity and unit price | 60,398; 0 quantity; 0 price mismatches | Confirmed completion | PASS |
| Sales amount | 60,398; 0 amount mismatches | Confirmed completion | PASS |
| 5.1.6.4 Demographics | 18,484; 0 missing; 0 birth; 0 gender mismatches | Confirmed completion | PASS |
| 5.1.6.5 Location | 18,484; 0 missing; 0 country mismatches | Confirmed completion | PASS |
| 5.1.6.6 Category | 37; 0 missing; 0 category; 0 subcategory; 0 maintenance mismatches | Confirmed completion | PASS |

### Transformation coverage

- **Customer master:** latest row for non-NULL customer IDs; no latest-date ties; original code and dates retained; first/last names trimmed; marital mapping; gender expansion and NULL retention.
- **Product master:** all IDs preserved; category and product code split; name unchanged; missing cost converted to zero; line labels expanded and trimmed with NULL preservation; original start dates; end dates derived with LEAD(next start) minus one day using full Bronze product code.
- **Sales:** order-product grain and customer ID retained; integer dates converted with zero/length safeguards; quantity unchanged; price recovered from amount/quantity for missing/zero values or made positive for negative values; amount recalculated where needed.
- **Demographics:** remove NAS prefix; future birth dates → NULL; normalize gender to Male, Female or Unknown.
- **Location:** remove hyphens; normalize country labels; blank/NULL → Unknown.
- **Category:** CO_PD → CO_PE; category, subcategory and maintenance_status retained.

### Derived expected data pattern — key learning from the session

```sql
WITH expected_data AS (
    SELECT
        business_key,
        -- Apply the expected transformation here
        transformed_column
    FROM bronze.source_table
)
SELECT
    COUNT(*) AS total_compared_records,
    COUNT(*) FILTER (
        WHERE s.business_key IS NULL
    ) AS missing_records,
    COUNT(*) FILTER (
        WHERE s.business_key IS NOT NULL
          AND s.transformed_column IS DISTINCT FROM b.transformed_column
    ) AS value_mismatches
FROM expected_data AS b
LEFT JOIN silver.target_table AS s
    ON b.business_key = s.business_key;
```

The user identified that separating expected Bronze transformations into a CTE makes complex comparisons easier to read and reuse. Example: calculate LEAD once in a CTE, then compare its alias in the outer query. Window functions cannot be placed directly inside the aggregate FILTER used here.

| Practice | Why it matters |
|---|---|
| Expected Bronze vs actual Silver | Avoid comparison in the wrong direction |
| LEFT JOIN | Find expected rows missing from target |
| INNER JOIN after coverage check | Compare matched attributes without counting missing rows twice |
| IS DISTINCT FROM | Detect differences even when one side is NULL |
| Table aliases | Avoid ambiguous column references |
| CASE expression inside FILTER | Put the CASE result on the comparison side; no alias or trailing comma inside the expression |
| Transformed join key | Clean source keys before matching target keys |
| Composite join keys | Match at the correct transaction grain |
| NULLIF(quantity, 0) | Avoid division-by-zero when reconstructing price |
| CTE + window functions | Separate expected period calculations from comparison aggregates |

## 8. Pending issues and limitations

| ID | Finding | Status / follow-up |
|---|---|---|
| DQ-01 | Two missing product costs became 0 although Step 2 proposed preserving NULL. Unknown cost is not a genuine zero cost; downstream profit may be overstated. | Open — decide policy in 5.6; correct reusable load logic and revalidate if changed. |
| DQ-02 | Customer gender expanded M/F to Male/Female, differing from Step 2 short-code plan. | Open — reconcile documented policy and implementation in 5.6. |
| DQ-03 | Product line expanded R/M/S/T, differing from Step 2 short-code plan. | Open — reconcile documented policy and implementation in 5.6. |
| OBS-01 | 4,569 CRM gender NULLs vs 1,476 demographic Unknowns. Each is consistent with own source rule. | Cross-source gender agreement and precedence remain for integration review. |
| OBS-02 | 19 order dates and 16 birth dates missing by design. | Preserve unless approved rule supports correction. Evaluate downstream impact during integration. |
| OBS-03 | Age 110, unusual but not confirmed invalid. | Retain observation; no arbitrary modification. |
| LIM-01 | Date conversion checks zero/length; eight digits alone do not guarantee valid calendar dates. CURRENT_DATE-dependent rules may differ when rerun. | Review defensive loading and use original load date for historical reproducibility. |
| LIM-02 | Source-to-target LEFT JOIN alone does not detect extra target rows; equal row counts and uniqueness checks provide supporting evidence for this dataset. | For stronger independent reconciliation use reverse anti-join, FULL OUTER JOIN or bidirectional EXCEPT ALL with explicit business columns. |
| LIM-03 | Replaying Step 4 logic tests implementation agreement, not whether policy is right. | Business-rule verification follows in 5.5; decisions in 5.6. |
| LIM-04 | dwh_create_date metadata not included in the executed business-column checks; no final metadata validation result. | Optional additional operational quality check before final sign-off. |

No data was edited in this working documentation step.

## 9. Completion and next stage

- [x] 5.1.1 Row Count Validation
- [x] 5.1.2 NULL Validation
- [x] 5.1.3 Uniqueness Validation
- [x] 5.1.4 Standardization Validation
- [x] 5.1.5 Range Validation
- [x] 5.1.6 Transformation Verification

**Conclusion:** The planned table-level checks have been completed for six Silver tables and 116,284 target rows, based on the user's supplied outputs and execution confirmations. The tested transformations agree with actual Step 4 implementation. Remaining policy discrepancies and validation limitations must not be interpreted as resolved.

**Next:** Step 5.2 — Customer Integration Validation, then product integration, sales integration, business rule checks and issue resolution.

