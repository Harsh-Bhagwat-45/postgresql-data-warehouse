# Gold Layer — Business Requirements

## 1. Business Objective

The objective of the Gold Layer is to provide reliable and integrated customer, product, and sales data to support business performance analysis, identify trends, and enable reporting.

The Gold Layer will serve as a common data foundation for SQL analytics and Power BI reporting.

## 2. Business Requirements

### 2.1 Customer Analysis

- Understand customer demographics and geographical distribution.
- Identify customers who contribute the most to revenue.
- Understand customer purchasing patterns.

### 2.2 Product Analysis

- Identify the best and least-performing products.
- Understand sales performance across product categories, subcategories, and product lines.
- Identify products with high and low sales volumes.

### 2.3 Sales Analysis

- Measure total revenue, sales quantity, and order count.
- Understand sales trends over time.
- Analyze sales performance across customers, products, and countries.
- Understand order processing and shipping duration.

## 3. Required Data

To support these business requirements, the Gold Layer must provide the following data:

| Business Object | Required Information | Gold View |
|---|---|---|
| Customer | Customer details, demographics, and country | `gold.dim_customers` |
| Product | Product details, categories, product lines, and current cost | `gold.dim_products` |
| Sales | Orders, transaction dates, sales amounts, quantities, and unit prices | `gold.fact_sales` |

## 4. Data Quality Requirements

- Customer and product information must be consistent.
- All sales transactions must be preserved.
- Sales transactions must be correctly linked to customers and products.
- Data integration must not introduce duplicate transactions.
- Sales values must remain consistent with the Silver Layer.

## 5. Project Scope

The scope of this project is to prepare and validate analysis-ready data.

The following activities will be completed as separate projects:

| Project | Purpose |
|---|---|
| Project 02 — SQL Analytics | Analyze business performance, identify trends, and generate insights. |
| Project 03 — Power BI Dashboard | Present business performance and insights through interactive dashboards. |

Historical profit analysis is outside the current scope because historical product costs are not available reliably in the Gold Layer.

## 6. Expected Outcome

A reliable and structured data foundation that supports customer, product, and sales analysis without repeated data cleaning or complex source-level joins.