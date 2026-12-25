# PostgreSQL Data Warehouse — Silver Layer
## Step 5.2 | Customer Integration Validation — Working Report

| Field | Detail |
|---|---|
| Validation session | 20 December 2026 |
| Scope | CRM Customer Master, Customer Demographics, Customer Location |
| Companion script | `02_customer_integration.sql` |
| Primary integration key | `customer_code` |
| Status | Validation completed; 57 cross-source conflicts unresolved |
| Evidence | Uploaded working SQL and user-reported execution results |
| Execution mode | Read-only validation; no changes to Silver |



## 1. Objective and validation approach

Step 5.1 validated individual tables. Step 5.2 checks their relationships, record preservation and cross-source agreement before the Gold customer dimension is designed.

Three Silver tables participate:

| Table | Rows from Step 5.1 | Role |
|---|---:|---|
| `silver.crm_customer_master` | 18,484 | Primary customer entity |
| `silver.customer_demographics` | 18,484 | Customer demographic attributes |
| `silver.customer_location` | 18,484 | Customer geographical attributes |

Each table's customer_code was previously verified as unique and non-NULL. Expected cardinality is one-to-one at the observed customer grain.

```mermaid
flowchart TD
    C["CRM Customer Master — 18,484"] ---|"customer_code · 1:1"| D["Customer Demographics — 18,484"]
    C ---|"customer_code · 1:1"| L["Customer Location — 18,484"]
```

Relationship validation does not itself establish source authority for conflicting attribute values.

## 2. 5.2.1 — Customer Key Matching

**Purpose:** Determine how many CRM customers match each ERP-related source using the standardized customer_code.

**Method:** INNER JOIN and COUNT(*) / COUNT(DISTINCT c.customer_code).

| Relationship | Expected matching rows | Expected distinct customers | Evidence / assessment |
|---|---:|---:|---|
| CRM → Demographics | 18,484 | 18,484 | User confirmed both checks safe |
| CRM → Location | 18,484 | 18,484 | User confirmed both checks safe; see source correction below |

The supplied working file accidentally repeats the demographics query in the second statement. The intended location query from the conversation has been restored in the organized copy; the uploaded file is unchanged. No standalone location output grid was provided. The zero missing locations and 18,484 unique customers in the later observed combined integration independently support the relationship result in this dataset.

## 3. 5.2.2 — Orphan & Missing Record Validation

**Purpose:** Verify coverage in both directions, including customers with no related record and records lacking a corresponding master customer.

| Check | Direction | Expected unmatched | Evidence |
|---|---|---:|---|
| Missing Demographics | CRM → Demographics | 0 | Completion confirmed |
| Orphan Demographics | Demographics → CRM | 0 | Completion confirmed |
| Missing Location | CRM → Location | 0 | Completion confirmed |
| Orphan Location | Location → CRM | 0 | Completion confirmed |

The user reported completion rather than pasting these four numeric outputs. Later integrated results explicitly confirmed zero missing demographics and locations. Together with the prior equal table counts and unique keys, this supports zero reverse orphans for the observed data, although standalone reverse output grids were not supplied.

### Learning — Orphan vs missing record

- Master exists but associated demographic/location row is absent: missing related record.
- Related row exists but its master customer is absent: orphan record.
- Orphans indicate a referential integrity gap when the master relationship is required.

```sql
SELECT d.*
FROM silver.customer_demographics AS d
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_customer_master AS c
    WHERE c.customer_code = d.customer_code
);
```

NOT EXISTS returns true when the correlated subquery finds no matching record. SELECT 1 is used because only existence matters, not the returned column values.

### Learning — UNION ALL

The working file groups the checks into two statements, each returning two labeled counts using UNION ALL.

- UNION ALL appends result rows vertically and preserves duplicates.
- UNION removes duplicate result rows.
- JOIN connects matching records across tables.
- Corresponding SELECT projections must have compatible data types and the same number of columns.
- Output column names come from the first SELECT.
- A literal such as 'Orphan Demographics' labels the validation metric, not a source column.

## 4. 5.2.3 — Relationship & Cardinality Validation

**Purpose:** Check whether combining both related tables with CRM multiplies customers.

| Metric | Expected | Evidence |
|---|---:|---|
| Total joined rows | 18,484 | Completion confirmed; later observed in 5.2.5 |
| Distinct customer IDs | 18,484 | Completion confirmed; later observed in 5.2.5 |
| Additional joined rows | 0 | Completion confirmed; derived from observed later counts |

**Assessment:** Expected one-to-one customer relationships hold for this dataset. No unwanted multiplication was found.

```sql
COUNT(*) - COUNT(DISTINCT customer_id) AS additional_records
```

The count difference is meaningful because customer_id is non-NULL and unique in the master, and the LEFT JOIN preserves the master rows. Equal counts should be interpreted together with the prior uniqueness and relationship coverage validation, not in isolation.

## 5. 5.2.4 — Cross-Source Attribute Consistency

### 5.2.4.1 Gender distribution matrix — observed

| CRM gender / ERP gender | Female | Male | Unknown | Row total |
|---|---:|---:|---:|---:|
| Female | 6,099 | 40 | 709 | 6,848 |
| Male | 17 | 6,298 | 752 | 7,067 |
| NULL | 2,280 | 2,274 | 15 | 4,569 |
| **Column total** | **8,396** | **8,612** | **1,476** | **18,484** |

The matrix reconciles with the earlier individual table distributions.

### 5.2.4.2 Automated classification — observed

The CTE classifies each matched customer with CASE and aggregates by consistency_status.

| Classification | Customers | % of all customers |
|---|---:|---:|
| Consistent (known values agree) | 12,397 | 67.07% |
| CRM Missing - ERP Available | 4,554 | 24.64% |
| ERP Unknown - CRM Available | 1,461 | 7.90% |
| Conflict (both known, disagree) | 57 | 0.31% |
| Both Missing (CRM NULL / ERP Unknown) | 15 | 0.08% |
| **Total** | **18,484** | **100.00%** |

No Unexpected Values group was returned.

Of 12,454 customers with known values in both sources, 12,397 agree: **99.54% agreement among jointly known records**. This is not the agreement rate over all 18,484 customers; the denominator excludes one-source and both-source missing cases.

There are **6,015 customers** with exactly one known source value. This creates an opportunity to supplement missing values through an approved reconciliation policy.

### 5.2.4.3 Conflict inspection — observed

The conflict query returned 57 records. The user supplied the actual rows.

| Observed ID cluster (inclusive min/max, not continuous) | CRM | ERP | Affected customers |
|---|---|---|---:|
| 11022–11060 | Male | Female | 17 |
| 18347–18399 | Female | Male | 24 |
| 20286–20309 | Female | Male | 16 |
| **Total** | | | **57** |

Conflicts are clustered within three observed ID ranges; this may warrant investigating source batches or extraction logic. Neither the root cause nor the authoritative source has been established. A name cannot provide reliable evidence of gender and must not be used to resolve conflicts.

### 5.2.4.4 Proposed gender reconciliation policy

The user identified the three missing-value cases and proposed taking available values from the other source.

| Case | Count | Proposed Gold result | Policy status |
|---|---:|---|---|
| Both known and consistent | 12,397 | Retain agreed gender | Proposed |
| CRM missing; ERP known | 4,554 | Derive from ERP | User-proposed |
| ERP Unknown; CRM known | 1,461 | Derive from CRM | User-proposed |
| Both missing | 15 | NULL or Unknown; recommend Unknown for Gold | Proposed |
| Both known and conflicting | 57 | Preserve conflict flag; recommend Unknown until credible resolution | Pending |

These are proposed Gold reconciliation rules only. Do not overwrite Silver source values. Final source precedence and conflict treatment are reserved for Step 5.6; business consumers should be able to distinguish unknown values from unresolved discrepancies.

**Potential known-gender coverage if proposed non-conflicting fallback rules are approved:** 12,397 + 4,554 + 1,461 = **18,412 / 18,484 (99.61%)**. The remaining 72 consist of 57 conflicts and 15 both-missing cases.

If all 57 conflicts were later verified and resolved, potential known coverage could reach 18,469 / 18,484 (99.92%). Neither amount is an observed result of an implemented consolidated gender transformation.

## 6. 5.2.5 — Combined Customer Integration

**Purpose:** Preview a read-only integrated dataset for future Gold customer dimension design, preserving both source gender fields separately.

### Integrated preview

User supplied the first 10 ordered records (customer IDs 11000–11009). The preview contained master identifiers, names, marital status, both gender columns, birth date, country, and create date. All ten preview rows had matching source genders and a populated location and birth date. This is a sample, not proof of full-dataset consistency.

### Consolidated integration metrics — observed

| Metric | Expected | Actual | Assessment |
|---|---:|---:|---|
| Total integrated rows | 18,484 | 18,484 | PASS |
| Unique customers | 18,484 | 18,484 | PASS |
| Missing demographics | 0 | 0 | PASS |
| Missing locations | 0 | 0 | PASS |
| Missing birth dates | 16 | 16 | Expected retained NULLs |
| Unknown countries | 337 | 337 | Expected standardized unknowns |
| Both genders missing | 15 | 15 | Expected from classification |

The output reconciles with the standalone checks and prior table validation. No row loss or multiplication is evident. Missing attributes are not missing relationship records: for instance, 16 customers have a related demographics row but lack a known birth date.

## 7. 5.2.6 — Final assessment & issue tracking

| Validation area | Assessment |
|---|---|
| Key matching | PASS for observed dataset (supported by combined results) |
| Referential integrity | PASS for tested coverage |
| Cardinality | PASS — one row per customer |
| Cross-source attribute agreement | Review required — 57 confirmed conflicts |
| Combined integration | PASS |
| Final gender policy | Pending Step 5.6 |

### DQ-04 — Cross-source gender inconsistency

- **Severity:** business attribute issue; impact depends on downstream use.
- **Affected:** 57 customers (0.31% of all customers).
- **Evidence:** 17 CRM Male/ERP Female and 40 CRM Female/ERP Male.
- **Current action:** retain both source attributes and record the conflicting cases.
- **Next action:** evaluate authoritative source evidence; explicitly agree on a fallback and conflict flag in Step 5.6. If no credible resolution exists, recommend Unknown plus a conflict flag for Gold.
- **Status:** Open.

### Other observations to carry forward

- 15 customers lack known gender in both systems.
- 16 birth dates remain intentionally NULL.
- 337 country values are intentionally standardized to Unknown.
- Existing Step 5.1 transformation policy discrepancies remain pending; Step 5.2 does not close them.

## 8. Learning & interview recall

| Concept | What was learned |
|---|---|
| INNER JOIN | Counts successfully matched records |
| LEFT JOIN | Preserves master population during enrichment |
| NOT EXISTS | Detects unmatched keys through correlated existence checks |
| Missing vs orphan | Parent with no related record vs related record with no parent |
| UNION ALL | Consolidates labeled validation outputs as rows |
| COUNT(DISTINCT) | Checks customer grain and supports fan-out detection |
| CASE WHEN + CTE | Separates consistency classification from aggregation |
| IS DISTINCT FROM | Null-safe comparison of attributes |
| Source reconciliation | Supplement missing values using known source fields only after policy approval |
| Conflict handling | Detect, preserve evidence, avoid arbitrary source precedence |

**Important distinction:** Structural integration success is not the same as semantic attribute consistency. The joins can be correct while 57 customers still have conflicting gender values.

## 9. Completion checklist

- [x] 5.2.1 Customer Key Matching
- [x] 5.2.2 Orphan & Missing Record Validation
- [x] 5.2.3 Relationship & Cardinality Validation
- [x] 5.2.4 Cross-Source Attribute Consistency
- [x] 5.2.5 Combined Customer Integration
- [x] 5.2.6 Assessment & Working Documentation

**Conclusion:** Customer integration validation is complete for the observed dataset. All 18,484 customers are preserved, with no missing related rows or multiplication. Source gender conflicts remain unresolved and will be reviewed in Step 5.6. No Gold table or consolidated gender field has been created.

**Next:** Step 5.3 — Product Integration Validation.


