# Gold Layer — Dimensional Modeling

## 1. Objective

The objective of dimensional modeling is to organize Silver Layer data into dimensions and facts that are easy to understand, query, and use for business analysis.

The model is designed to support SQL analytics and Power BI reporting.

## 2. Data Model Selection

A Star Schema is selected for the Gold Layer.

The model consists of two dimensions and one fact:

- Customer Dimension
- Product Dimension
- Sales Fact

### Why Star Schema?

- Simple structure and relationships.
- Easy to understand and query.
- Fewer joins during business analysis.
- Suitable for SQL analytics and Power BI reporting.
- Clear separation between descriptive information and sales measures.

## 3. Dimension and Fact Design

| Gold View | Object Type | Grain |
|---|---|---|
| `gold.dim_customers` | Dimension | One row per customer |
| `gold.dim_products` | Dimension | One row per product code |
| `gold.fact_sales` | Transactional Fact | One row per sales transaction line |

### 3.1 Customer Dimension

The customer dimension combines customer information from CRM and ERP sources.

It contains customer identifiers, names, country, demographic information, and customer creation date.

### 3.2 Product Dimension

The product dimension combines product master and product category information.

It contains product identifiers, names, categories, product lines, current product costs, and other product details.

Only the latest version of each product code is included.

### 3.3 Sales Fact

The sales fact contains transaction-level sales data.

It connects sales transactions with the customer and product dimensions through dimension keys.

| Attribute Type | Columns |
|---|---|
| Dimension Keys | `customer_key`, `product_key` |
| Degenerate Dimension | `order_number` |
| Date Attributes | `order_date`, `ship_date`, `due_date` |
| Sales Measures | `sales_amount`, `quantity`, `unit_price` |

The sales amount and quantity can be summed for business analysis. Unit price represents the price per unit and should not be summed as a business measure.

## 4. Data Integration Design

### 4.1 Customer Integration

**Target View:** `gold.dim_customers`

**Base Table:** `silver.crm_customer_master`

| Joined Table | Join Condition | Join Type |
|---|---|---|
| `silver.customer_demographics` | Customer code = Customer code | LEFT JOIN |
| `silver.customer_location` | Customer code = Customer code | LEFT JOIN |

The CRM customer master is used as the base table to preserve all customer records.

### 4.2 Product Integration

**Target View:** `gold.dim_products`

**Base Table:** `silver.crm_product_master`

| Joined Table | Join Condition | Join Type |
|---|---|---|
| `silver.product_category` | CRM category code = ERP product code | LEFT JOIN |

The latest product version is selected using:

`product_end_date IS NULL`

This provides one current record per product code while historical product versions remain available in the Silver Layer.

### 4.3 Sales Integration

**Target View:** `gold.fact_sales`

**Base Table:** `silver.crm_sales_transactions`

| Joined View | Join Condition | Join Type |
|---|---|---|
| `gold.dim_customers` | Customer ID = Customer ID | LEFT JOIN |
| `gold.dim_products` | Product code = Product code | LEFT JOIN |

Dimension keys are obtained from the Gold dimensions.

LEFT JOIN is used to preserve all sales transactions, including transactions that may not have a matching dimension record.

## 5. Applied Business Rules

| Business Rule | Implementation |
|---|---|
| Customer gender resolution | Use CRM gender when available and valid. Otherwise, use valid ERP gender. If neither is available, use Unknown. |
| Gender conflicts | CRM gender takes priority when CRM and ERP values are different. |
| Latest product version | Include only the latest record for each product code. |
| Product cost | Rename `product_cost` to `current_product_cost` to clearly represent its meaning. |
| Missing product cost | Preserve NULL values instead of replacing them with zero. |
| Sales preservation | Preserve all sales transaction lines without applying additional filters. |

These rules provide consistent data for downstream analytics.

## 6. Key Strategy

Source-derived keys are used in both dimensions.

| Dimension | Key | Source Column |
|---|---|---|
| Customer | `customer_key` | `customer_id` |
| Product | `product_key` | `product_id` |

### Why Source-Derived Keys?

- Selected source identifiers are unique within their respective dimensions.
- No additional key generation is required.
- Adding unrelated records does not change existing keys when source IDs remain unchanged.
- Keys can be obtained directly through dimension joins.

`ROW_NUMBER()` is not used because adding or removing records can change previously generated key values.

The selected keys are source-derived dimension keys, not independently generated and stored surrogate keys.

## 7. Dimension and Fact Relationships

| Dimension | Logical Primary Key | Fact Foreign Key | Relationship |
|---|---|---|---|
| `dim_customers` | `customer_key` | `customer_key` | One-to-many |
| `dim_products` | `product_key` | `product_key` | One-to-many |

A customer can have multiple sales transactions.

A product can appear in multiple sales transactions.

These relationships allow sales data to be analyzed using customer and product attributes.

## 8. Implementation Strategy

The Gold Layer is implemented using PostgreSQL views instead of physical tables.

### Why Views?

- Avoid storing additional copies of Silver data.
- Keep transformation and integration logic in SQL.
- Reflect changes in the underlying Silver tables when queried.
- Provide a simple implementation for the current project scope.

The Gold Layer contains three views:

- `gold.dim_customers`
- `gold.dim_products`
- `gold.fact_sales`

## 9. Design Considerations

### 9.1 Source-Derived Keys

Dimension keys depend on source identifiers.

If a new version of an existing product has a different product ID, its product key can change. The sales fact view obtains the current product key through the product code.

### 9.2 Logical Relationships

Primary and foreign key relationships are logical because the Gold Layer uses views.

PostgreSQL does not enforce primary and foreign key constraints directly on these views. Data quality and relationship checks are used to verify data integrity.

### 9.3 Historical Product Information

The Gold Layer uses the latest product details for all sales transactions.

Since only the current product cost is available in Gold, historical profit cannot be calculated reliably.

### 9.4 Date Dimension

A separate date dimension is not included in the current Gold Layer.

The sales fact provides order, shipping, and due dates. A date dimension can be created during Power BI development if required.

## 10. Final Design Summary

| Design Component | Selected Approach |
|---|---|
| Data Model | Star Schema |
| Dimensions | Customer and Product |
| Fact | Transactional Sales Fact |
| Storage | PostgreSQL Views |
| Key Strategy | Source-Derived Keys |
| Integration | LEFT JOIN |
| Product Version | Latest Version |
| Relationships | Logical One-to-Many |
| Downstream Use | SQL Analytics and Power BI |

The selected design provides a simple and consistent dimensional model aligned with the business requirements and current project scope.