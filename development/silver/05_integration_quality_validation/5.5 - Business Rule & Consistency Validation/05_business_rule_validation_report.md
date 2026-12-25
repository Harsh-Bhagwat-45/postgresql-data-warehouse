# Step 5.5 — Business Rule & Consistency Validation

**Project:** PostgreSQL Data Warehouse | Silver Layer  
**Date:** 21 December 2026  
**Status:** Validation completed — passed applicable checks; exceptions and proposed resolutions remain open  
**Working SQL:** `05_business_rule_validation.sql`

## 1. Objective and Approach

Check whether structurally clean and integrated Silver data follows the project's business rules.
Validate arithmetic, cross-column date relationships, consistency across historical product versions and order lines, and cross-entity date relationships. 
Investigate recoverable missing values without silently modifying data.

Previously validated findings from Steps 5.1–5.4 are reused rather than unnecessarily repeating all checks.

```mermaid
flowchart TD
    A["Define business rule"] --> B["Run read-only validation"]
    B --> C["Identify exceptions"]
    C --> D["Investigate cause and proposed resolution"]
    D --> E["Validate candidate correction"]
    E --> F["Document for Step 5.6"]
```


## 2. Sequential Validation

### 5.5.1 — Customer Business Rules (Query 01)

Join customer master to demographics using customer_code and compare birth dates with customer creation dates and the current date.

| Check | User-confirmed result | Assessment |
|---|---:|---|
| Total customers | 18,484 | Pass |
| Missing birth dates | 16 | Known exception |
| Birth date after customer creation | 0 | Pass for known dates |
| Future birth dates | 0 | Pass for known dates |
| Future customer creation dates | 0 | Pass at validation date |

The check demonstrates cross-column consistency: a value may be individually valid yet inconsistent with another date. NULL values cannot establish a valid chronology, so missing dates are tracked separately. Earlier gender comparison results (57 conflicts, 15 both missing, 4,554 CRM missing/ERP available, 1,461 ERP unknown/CRM available, 12,397 consistent) are reused from Step 5.2.

### 5.5.2 — Product Business Rules (Query 02)

Group historical versions by (category_code, product_code). Use HAVING and COUNT(DISTINCT) to detect multiple product names or product lines for one identity.

**Confirmed result:** 0 exception rows, based on the user's confirmation of expected outputs.

Product cost can legitimately vary between historical versions. Changed descriptive attributes would warrant investigation but are not necessarily errors. COUNT(DISTINCT) ignores NULL, so this check does not establish consistency between missing and populated values.

Earlier observations remain relevant:
- 17 NULL product lines.
- 2 zero costs (IDs 210 and 211), originating from missing Bronze values.
- 295 open product versions, an expected design condition.
- Historical date continuity and category mapping passed in Step 5.3.

### 5.5.3 — Sales Business Rules (Query 03)

Use consolidated conditional counts for the project's positive-sales and date-sequence rules.

| Check | User-confirmed result |
|---|---:|
| Sales records | 60,398 |
| Invalid/missing quantity | 0 |
| Invalid/missing unit price | 0 |
| Invalid/missing sales amount | 0 |
| Sales amount differs from quantity × unit price | 0 |
| Order date after ship date | 0 |
| Ship date after due date | 0 |
| Missing order dates | 19 |

**Assessment:** Arithmetic checks passed. No evaluated date-sequence violation was detected. The 19 missing order dates remain exceptions; NULL dates are not evaluated by ordinary comparisons. Positive amounts and order ≤ ship ≤ due are project-specific expectations, not universal rules for datasets containing returns, discounts or overdue deliveries.

### 5.5.4 — Order-Level Consistency

Sales grain: (order_number, product_code). Earlier profiling established 60,398 sales lines across 27,659 orders.

#### A. Attribute consistency (Query 04)

Group by order_number and detect orders with more than one distinct customer ID, order date, ship date or due date.

**User-confirmed result:** 0 exception rows.

Customer ID and order date should normally be consistent for one order. Ship and due dates could legitimately differ for split shipments in other scenarios. Distinct counts exclude NULL, so a supplementary check is required for partially populated orders.

#### B. Partially missing dates (Query 05)

```sql
HAVING COUNT(order_date) > 0
   AND COUNT(order_date) < COUNT(*)
```

Detect orders where at least one line has a known order date and at least one line has a missing order date.

| Order number | Lines | Known dates (non-NULL lines) | Missing dates | Available date |
|---|---:|---:|---:|---|
| SO64624 | 2 | 1 | 1 | 2013-08-20 |
| SO65337 | 3 | 2 | 1 | 2013-08-29 |
| SO64625 | 4 | 3 | 1 | 2013-08-20 |
| SO64381 | 2 | 1 | 1 | 2013-08-17 |
| SO65338 | 2 | 1 | 1 | 2013-08-29 |
| SO64743 | 3 | 2 | 1 | 2013-08-22 |
| SO64623 | 2 | 1 | 1 | 2013-08-20 |
| SO69215 | 4 | 2 | 2 | 2013-10-26 |
| SO64379 | 2 | 1 | 1 | 2013-08-17 |
| SO64340 | 3 | 1 | 2 | 2013-08-16 |
| SO64338 | 3 | 2 | 1 | 2013-08-16 |
| SO64377 | 4 | 2 | 2 | 2013-08-17 |
| SO64744 | 2 | 1 | 1 | 2013-08-22 |

**Observed:** 13 orders, 16 potentially recoverable missing dates and 3 remaining unresolved dates (19 − 16). Potential recovery rate: 84.21%.

#### C. Validate candidate recovery (Query 06)

Build an order-level CTE using MIN(order_date) and HAVING COUNT(DISTINCT order_date) = 1. Join it to sales lines with NULL order dates. Compare the candidate date with ship and due dates.

| Metric | User-confirmed result |
|---|---:|
| Candidate recoverable sales lines | 16 |
| Derived date after ship date | 0 |
| Derived date after due date | 0 |

Because each eligible order has one distinct known date, MIN and MAX would return the same date. The candidate dates satisfy the tested date rules. Earlier order-level checks found no conflicting customer IDs; future reusable transformation logic should explicitly guard customer consistency and known date/date-sequence validity before deriving a date.

```mermaid
flowchart TD
    A["19 missing order dates"] --> B["Find consistent date in same order"]
    B --> C["16 candidates across 13 orders"]
    B --> D["3 unresolved"]
    C --> E["Validate against ship and due dates"]
    E --> F["0 detected violations"]
    F --> G["Provisional recovery rule for Step 5.6"]
```

**Proposed rule:** Recover a missing order date from the same order only where the available date is unambiguous and the candidate passes the applicable consistency checks. Retain unresolved dates as NULL unless additional evidence is available. No dates have yet been recovered in Silver; the observed missing-date count remains 19.

After any approved transformation change, rerun historical matching to quantify actual coverage improvement. It is not yet known whether all 16 candidates will match product history.

### 5.5.5 — Cross-Entity Business Rules

#### A. Customer and sales date consistency (Query 07)

Join sales to customer master via customer_id, then demographics via customer_code. Count sales before birth and customer creation.

| Metric | Observed |
|---|---:|
| Sales records | 60,398 |
| Sales before known customer birth date | 0 |
| Sales before customer creation | 60,379 |
| Sales with missing order dates (from Query 03) | 19 |

All sales with a known order date predate customer creation. Zero detected birth-date violations do not imply complete birth-date coverage.

#### B. Date-range comparison (Query 08)

UNION ALL combines the minimum and maximum date summaries from the two tables.

| Date type | Earliest | Latest |
|---|---|---|
| Customer creation | 2025-10-06 | 2026-01-27 |
| Sales order | 2010-12-29 | 2014-01-28 |

The ranges do not overlap, confirming a systematic temporal pattern rather than isolated exceptions. Customer creation could represent CRM record creation/migration rather than original customer registration. This interpretation is a hypothesis, not verified source semantics.

**Proposed action:** Preserve dates and document the ambiguity. Do not classify 60,379 transactions as erroneous without validating the business meaning of customer_create_date.

Reused from Step 5.4: 18,410 pre-history sales and 19 missing order dates currently produce 18,429 unresolved temporal product matches. These exceptions remain open; no new temporal mapping result was measured in Step 5.5.

## 3. Consolidated Business Rule Assessment — 5.5.6

| Validation area | Finding | Classification |
|---|---|---|
| Customer date consistency | 0 detected chronology violations | Pass for evaluated dates |
| Customer gender conflict | 57 | Review |
| Historical product descriptive attributes | 0 conflicting non-NULL attributes | Pass |
| Zero cost | 2 | Review transformation policy |
| Sales arithmetic | 0 violations | Pass |
| Sales date sequence | 0 detected violations | Pass for evaluated dates |
| Order-level known attributes | 0 conflicts | Pass |
| Missing order dates | 19; 16 recovery candidates | Proposed correction |
| Temporal product mapping | 18,429 unmatched lines | Open exception |
| Sales before known birth date | 0 detected | Pass for evaluated dates |
| Sales before customer creation | 60,379 | Semantic review |

### Additional known observations from earlier steps

- Missing product line: 17; preserve NULL pending policy review.
- Open product versions: 295; expected, not a defect.
- Missing birth dates: 16; unknown rather than invented.
- Unknown country: 337.
- No usable gender in either source: 15; prior CRM/ERP fallback proposal remains pending.
- Product cost policy and any inconsistencies between stated and executed transformation rules need reconciliation.
- The historical product resolution (Option 4: preserve facts with unresolved version mapping) remains provisional from Step 5.4.

## 4. Learning 

- Individual column validity differs from cross-column business consistency.
- COUNT(*) includes every row; COUNT(column) counts non-NULL values; COUNT(DISTINCT column) counts unique non-NULL values.
- Group-level consistency can reveal evidence for missing-value recovery.
- Use MIN or MAX to retrieve the single available value only after validating uniqueness.
- Validate a proposed correction before applying it.
- Systematic temporal mismatches may indicate different source semantics, not corrupt records.
- A zero violation count does not establish completeness when NULL values are excluded.


**Next: Step 5.6 — Issue Resolution & Final Quality Assessment.** 
Review each unresolved observation and its evidence, approve or reject proposed policies, implement approved corrections in transformation logic rather than silent Silver updates, rerun affected validations, and consolidate final quality checks and reports.
