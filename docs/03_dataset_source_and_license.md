# Dataset Source & License Review

## 1. Dataset Source

| Item | Details |
| --- | --- |
| Dataset provider | Data with Baraa |
| Repository author | Baraa Khatib Salkini |
| Original project | SQL Data Warehouse Project |
| Source systems | CRM and ERP |
| File format | CSV |
| Number of files | 6 |
| Purpose | Learning and portfolio development |

The source files are obtained from the original project's public GitHub repository.

## 2. Dataset Usage

The following files are used in this PostgreSQL data warehouse project. The filenames and folders below are those used in this project.

| Source system | File |
| --- | --- |
| CRM | `datasets/source_sales/customer_master.csv` |
| CRM | `datasets/source_sales/product_master.csv` |
| CRM | `datasets/source_sales/sales_transactions.csv` |
| ERP | `datasets/source_operations/customer_demographics.csv` |
| ERP | `datasets/source_operations/customer_location.csv` |
| ERP | `datasets/source_operations/product_category.csv` |

The raw data is loaded into Bronze, cleaned and validated in Silver, and integrated into business-ready views in Gold. The original project uses SQL Server; this implementation uses PostgreSQL.

## 3. License Review

The original repository is published under the MIT License, with copyright (c) 2024 Baraa Khatib Salkini.

The MIT License permits use, modification and redistribution of covered materials, including commercial use, provided the original copyright and permission notices are retained in copies or substantial portions.

The original license is referenced in this document and should be retained unchanged in [`datasets/LICENSE.txt`](../datasets/LICENSE.txt).

The repository-level license has been verified. A separate license for the CSV datasets and the rights of any underlying data provider have not been independently verified. Public availability alone does not establish unrestricted reuse rights for the data.

## 4. Data Privacy

The datasets include customer identifiers, names, birth dates, gender and country. Whether the data is synthetic, anonymized or based on real individuals has not been confirmed. No anonymization or privacy compliance assessment was performed as part of this project. Dataset redistribution and any further use should respect applicable privacy requirements and verified usage rights.

## 5. References

- [Original project repository — Data with Baraa](https://github.com/DataWithBaraa/sql-data-warehouse-project)
- [Original MIT License](https://github.com/DataWithBaraa/sql-data-warehouse-project/blob/main/LICENSE)

Reviewed on: 2026-12-27.
