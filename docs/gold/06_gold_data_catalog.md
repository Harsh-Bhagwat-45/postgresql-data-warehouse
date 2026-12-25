# Gold Layer — Data Catalog

## Overview

The Gold Layer provides business-ready data for SQL analytics and Power BI reporting.

It consists of two dimension views and one fact view, organized using a Star Schema.

## 1. Customer Dimension — `gold.dim_customers`

**Purpose:** Provides customer information by combining CRM and ERP data.

**Grain:** One row per customer.

**Total Records:** 18,484

| Column Name | Data Type | Description |
|---|---|---|
| `customer_key` | INTEGER | Source-derived key that uniquely identifies each customer (Logical PK). |
| `customer_id` | INTEGER | Original customer ID from the CRM system. |
| `customer_code` | VARCHAR | Business identifier used to reference the customer across source systems. |
| `first_name` | VARCHAR | First name of the customer. |
| `last_name` | VARCHAR | Last name of the customer. |
| `country` | VARCHAR | Country associated with the customer. |
| `marital_status` | VARCHAR | Marital status of the customer. |
| `gender` | VARCHAR | Customer gender combined from CRM and ERP using CRM priority. |
| `birth_date` | DATE | Date of birth of the customer. |
| `customer_create_date` | DATE | Date when the customer record was created. |

## 2. Product Dimension — `gold.dim_products`

**Purpose:** Provides the latest product information, including category, cost, and product line.

**Grain:** One row per product code.

**Total Records:** 295

| Column Name | Data Type | Description |
|---|---|---|
| `product_key` | INTEGER | Source-derived key that uniquely identifies each product record (Logical PK). |
| `product_id` | INTEGER | Original ID of the latest product version from the CRM system. |
| `product_code` | VARCHAR | Business identifier used to reference the product. |
| `product_name` | VARCHAR | Name of the product. |
| `category_code` | VARCHAR | Code identifying the product category. |
| `category` | VARCHAR | Main classification of the product. |
| `subcategory` | VARCHAR | Detailed classification within the product category. |
| `current_product_cost` | INTEGER | Product cost from the latest product version. |
| `product_line` | VARCHAR | Product line, such as Road, Mountain, Standard, or Touring. |
| `maintenance_status` | VARCHAR | Indicates the maintenance information of the product category. |
| `product_start_date` | DATE | Start date of the latest product version. |

**Note:** Current product cost does not represent the historical cost at the time of sale.

## 3. Sales Fact — `gold.fact_sales`

**Purpose:** Provides sales transactions linked to customer and product dimensions for business analysis.

**Grain:** One row per sales transaction line.

**Total Records:** 60,398

| Column Name | Data Type | Description |
|---|---|---|
| `order_number` | VARCHAR | Identifier of the sales order. An order may contain multiple transaction lines. |
| `product_key` | INTEGER | Key linking the sales transaction to the product dimension (Logical FK). |
| `customer_key` | INTEGER | Key linking the sales transaction to the customer dimension (Logical FK). |
| `order_date` | DATE | Date when the order was placed. |
| `ship_date` | DATE | Date when the order was shipped. |
| `due_date` | DATE | Due date associated with the order. |
| `sales_amount` | NUMERIC | Total sales amount for the transaction line. |
| `quantity` | INTEGER | Number of product units sold in the transaction line. |
| `unit_price` | NUMERIC | Selling price per unit of the product. |

## 4. Data Catalog Summary

| Gold View | Object Type | Columns | Records |
|---|---|---:|---:|
| `gold.dim_customers` | Dimension View | 10 | 18,484 |
| `gold.dim_products` | Dimension View | 11 | 295 |
| `gold.fact_sales` | Fact View | 9 | 60,398 |
| **Total** | **3 Views** | **30** | **79,177** |

All column names and data types have been verified against the PostgreSQL Gold schema.