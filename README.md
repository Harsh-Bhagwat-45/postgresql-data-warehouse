# PostgreSQL Data Warehouse

An end-to-end data warehouse built using PostgreSQL and Medallion Architecture.

This project converts raw CRM and ERP data into clean, reliable, and analytics-ready data. It covers data ingestion, ETL, data quality, data integration, and dimensional modeling.

## 1. Project Highlights

| Metric                 |  Result |
| ---------------------- | ------: |
| Source datasets        |       6 |
| Raw source records     | 116,294 |
| Cleaned Silver records | 116,284 |
| Sales transactions     |  60,398 |
| Architecture layers    |       3 |
| ETL stored procedures  |       2 |
| Dimension views        |       2 |
| Fact views             |       1 |

## 2. Data Architecture

The project follows Medallion Architecture with three layers: Bronze, Silver, and Gold.

| Layer  | Purpose                                   |
| ------ | ----------------------------------------- |
| Bronze | Store raw source data                     |
| Silver | Clean, transform, and validate data       |
| Gold   | Provide business-ready data for analytics |

### Data Flow

![Data Flow](docs/diagrams/07_data_flow.png)

## 3. Technology Stack

| Technology   | Usage                                            |
| ------------ | ------------------------------------------------ |
| PostgreSQL   | Data warehouse                                   |
| SQL          | Data exploration, transformation, and validation |
| PL/pgSQL     | ETL stored procedures                            |
| Draw.io     | Data flow and star schema diagrams               |
| Git & GitHub | Version control                                  |
| Markdown     | Technical documentation                          |

## 4. Data Engineering Implementation

### Bronze Layer — Data Ingestion

- Created the database and warehouse schemas.

- Created six raw source tables.

- Loaded CSV files using PostgreSQL `COPY`.

- Built a reusable full-load procedure.

- Preserved raw data without business transformations.

### Silver Layer — Data Cleansing and Transformation

- Explored and profiled all six source tables.

- Identified missing values, duplicates, and invalid records.

- Defined cleaning and transformation rules.

- Standardized data formats and categorical values.

- Integrated customer, product, and sales data.

- Built a reusable ETL procedure.

- Validated data quality and business rules.

### Gold Layer — Dimensional Modeling

- Identified business requirements and analytical objects.

- Defined the grain of dimensions and facts.

- Created two dimension views and one fact view.

- Validated dimension keys and fact relationships.

- Reconciled sales records and measures with the Silver layer.

## 5. Technical Challenges and Solutions

| Challenge                               | Solution                                                             |
| --------------------------------------- | -------------------------------------------------------------------- |
| Duplicate customer records              | Identified and removed duplicate records                             |
| Missing customer IDs                    | Excluded records with invalid customer identifiers                   |
| Inconsistent gender values              | Standardized values and defined source priority                      |
| Incorrect product validity dates        | Used the `LEAD()` window function to derive end dates                |
| Missing product costs                   | Preserved NULL values instead of assigning incorrect defaults        |
| Invalid sales dates                     | Corrected recoverable values and preserved unresolved values as NULL |
| Incorrect sales amounts and unit prices | Applied business rules to correct recoverable values                 |
| Inconsistent country names              | Standardized country codes and names                                 |
| Missing dimension relationships         | Checked customer and product relationships                           |

All major cleaning rules and data quality decisions are documented in the repository.

## 6. Dimensional Modeling and Data Quality

### Star Schema

![Star Schema](docs/diagrams/05_star_schema.png)

The Gold layer uses a star schema. It connects sales transactions with customer and product dimensions.

| View            | Type      | Grain                              |
| --------------- | --------- | ---------------------------------- |
| `dim_customers` | Dimension | One row per customer               |
| `dim_products`  | Dimension | One row per product code           |
| `fact_sales`    | Fact      | One row per sales transaction line |

### Data Quality Results

| Table                  | Bronze Rows | Silver Rows |
| ---------------------- | ----------: | ----------: |
| crm_customer_master    |      18,494 |      18,484 |
| crm_product_master     |         397 |         397 |
| crm_sales_transactions |      60,398 |      60,398 |
| customer_demographics  |      18,484 |      18,484 |
| customer_location      |      18,484 |      18,484 |
| product_category       |          37 |          37 |
| **Total**              | **116,294** | **116,284** |

- Removed 10 invalid or duplicate customer records.

- Preserved all 60,398 sales transaction records during Silver processing.

- Validated dimension key uniqueness and completeness.

- Checked customer and product relationships.

- Reconciled record counts, revenue, and quantity between Silver and Gold.

### Project Documentation

- [Data Exploration](development/silver/01_exploration/)

- [Cleaning and Transformation Rules](development/silver/02_cleaning_transformation_rules/)

- [Silver Data Quality Reports](development/silver/05_integration_quality_validation/)

- [Gold Business Requirements](docs/gold/01_gold_business_requirements.md)

- [Dimensional Modeling](docs/gold/02_gold_dimensional_modeling.md)

- [Gold Data Quality Report](docs/gold/04_gold_final_quality_report.md)

- [Data Catalog](docs/gold/06_gold_data_catalog.md)

## 7. Repository Structure

```text
postgresql-data-warehouse/
├── datasets/
│   ├── source_operations/
│   └── source_sales/
│
├── development/
│   └── silver/
│       ├── 01_exploration/
│       ├── 02_cleaning_transformation_rules/
│       ├── 04_load_transform/
│       ├── 05_integration_quality_validation/
│       └── 06_load_procedure/
│
├── docs/
│   ├── diagrams/
│   └── gold/
│
├── scripts/
│   ├── bronze/
│   ├── silver/
│   └── gold/
│
├── tests/
│   └── gold/
│
├── .gitignore
└── README.md
```

## 8. Setup and Execution Guide

### Prerequisites

- PostgreSQL 16 or later

- pgAdmin or psql

- Source CSV datasets

- Database and server-side file access permissions

### Execution Order

| Step                    | Script                                                                      |
| ----------------------- | --------------------------------------------------------------------------- |
| 1. Initialize database  | [01_init_database.sql](scripts/bronze/01_init_database.sql)                 |
| 2. Create Bronze tables | [02_ddl_bronze.sql](scripts/bronze/02_ddl_bronze.sql)                       |
| 3. Load Bronze data     | [04_load_bronze.sql](scripts/bronze/04_load_bronze.sql)                     |
| 4. Create Silver tables | [01_ddl_silver.sql](scripts/silver/01_ddl_silver.sql)                       |
| 5. Load Silver data     | [02_load_silver.sql](scripts/silver/02_load_silver.sql)                     |
| 6. Create Gold views    | [01_create_gold_views.sql](scripts/gold/01_create_gold_views.sql)           |
| 7. Validate Gold data   | [04_gold_quality_validation.sql](tests/gold/04_gold_quality_validation.sql) |

### Important Instructions

1. Connect to the newly created database after Step 1.

2. Update the CSV file paths in the Bronze loading scripts.

3. Make sure PostgreSQL has permission to read the CSV files.

4. Create the Bronze procedure and call it if the script does not already call it.

```sql
CALL bronze.load_bronze();
```

5. Create and execute the Silver load procedure.

```sql
CALL silver.load_silver();
```

6. Create the Gold views and run the validation queries.

The [standalone bulk load script](scripts/bronze/03_bulk_load_bronze.sql) is also available as an alternative to the Bronze load procedure.

## 9. Limitations and Future Improvements

### Current Limitations

- The ETL pipeline uses full loads.

- The Gold layer uses SQL views.

- The product dimension stores the latest product version.

- Historical product cost tracking is not implemented.

- Data quality checks are executed manually.

- Workflow orchestration is not implemented.

### Future Improvements

- Incremental data loading

- Workflow orchestration

- Automated data quality testing

- Historical dimension tracking

- Pipeline monitoring

- Power BI reporting

## Author

**Harshad Suresh Bhagwat**

B.E. Information Technology | Data Engineering & Analytics

## Acknowledgments

- [Data with Baraa](https://www.datawithbaraa.com/) — Source datasets.

- ChatGPT (OpenAI) — Technical guidance and documentation assistance.

The PostgreSQL implementation, data exploration, transformation

rules, ETL procedures, data integration, data quality validation,

dimensional modeling, and technical documentation were developed

as part of my practical learning in data engineering.
