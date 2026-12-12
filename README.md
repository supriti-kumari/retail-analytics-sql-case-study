# Retail Analytics Case Study (MySQL)

## Project Overview
A retail company experiencing stagnant sales growth and declining customer engagement needed an end-to-end SQL analysis of its customer profiles, product catalog, and transaction history. Using **MySQL Workbench**, this project audits and cleans raw retail datasets into dedicated staging tables while keeping the original source tables intact, followed by exploratory data analysis (EDA), product performance evaluation, customer segmentation, and repeat-purchase / loyalty analysis.

All analytical queries are written in clean, readable, beginner-to-entry-level SQL (using `JOIN`s, `GROUP BY`, `HAVING`, `CASE` expressions, date functions, and simple subqueries without CTEs).

---

## Business Objectives
1. **Data Quality & Cleaning:** Audit raw records for missing values, duplicate transactions, invalid ages, and pricing discrepancies, and safely clean them into staging tables.
2. **Product Performance Variability:** Identify top- and bottom-performing products, category revenue contributions, and potential overstock / slow-moving inventory.
3. **Customer Segmentation:** Segment customers into actionable tiers based on total units purchased (`No Orders`, `Low`, `Mid`, `High Value`).
4. **Customer Behaviour & Loyalty:** Evaluate repeat-purchase rates, one-time vs. inactive customer shares, and join-year cohort performance to support retention strategies.

---

## Repository Structure
All files are organized in the root directory for straightforward reproduction:
* `README.md` — Project overview, data-cleaning documentation, key findings, and setup instructions.
* `retail_analytics_case_study.sql` — Complete 7-phase MySQL script covering database setup, raw data audits, staging table creation, EDA, product analysis, customer segmentation, and loyalty analysis.
* `customer_profiles-1-1714027410.csv` — Customer demographics table (`1,000` rows: `CustomerID`, `Age`, `Gender`, `Location`, `JoinDate`).
* `product_inventory-1-1714027438.csv` — Product catalog table (`200` rows: `ProductID`, `ProductName`, `Category`, `StockLevel`, `Price`).
* `sales_transaction-1714027462.csv` — Sales transaction table (`5,002` raw rows: `TransactionID`, `CustomerID`, `ProductID`, `QuantityPurchased`, `TransactionDate`, `Price`).

---

## Data Quality Findings & Cleaning Decisions
Rather than modifying raw tables directly, all transformations are written to staging tables (`stg_customer_profiles`, `stg_product_inventory`, `stg_sales_transactions`) with enforced `PRIMARY KEY` constraints:

1. **Exact Duplicate Transactions (`2` extra rows):**
   * `TransactionID` `4999` and `5000` each appeared twice across all columns.
   * Grouping on raw transaction fields deduplicated the table from `5,002` raw rows to **`5,000` unique transactions**.
2. **100x Unit Price Anomaly (`ProductID 51`):**
   * Cross-checking `sales_transactions.Price` against `product_inventory.Price` uncovered `20` transactions for `ProductID 51` recorded at `9312.00` instead of the catalog price `93.12` (a 100x decimal entry error).
   * `line_revenue` was standardized using `QuantityPurchased * clean_unit_price` (`p.Price`), yielding **`702,003.62`** in total cleaned revenue (compared to `1,209,149.30` if calculated from uncleaned raw records).
3. **Missing Locations & Age Outlier (`customer_profiles`):**
   * Standardized `13` blank/`NULL` `Location` values to `'Unknown'` and parsed `DD/MM/YY` text dates (`JoinDate`, `TransactionDate`) into proper `DATE` columns (`JoinDate_clean`, `TransactionDate_clean`).
   * Flagged `CustomerID 668` (`Age = 131`) with `is_age_outlier = 1`. Across the remaining `999` valid customers, ages range from **`18` to `69`** with an average age of **`43.8`**.
4. **Zero-Stock Product (`product_inventory`):**
   * Identified `Product_93` (`Clothing`) with `StockLevel = 0` and derived a `stock_status` flag (`Out of Stock` vs. `In Stock`).

---

## Key Analytical Findings

### 1. Overall Revenue & Category Performance
* **Total Cleaned Revenue:** **`702,003.62`** across `5,000` transactions and `12,325` total units sold.
* **Category Breakdown:**
  * **Home & Kitchen:** `58` products | `3,477` units sold | **`217,755.94`** revenue
  * **Electronics:** `47` products | `3,037` units sold | **`177,548.48`** revenue
  * **Clothing:** `45` products | `2,810` units sold | **`162,874.21`** revenue
  * **Beauty & Health:** `50` products | `3,001` units sold | **`143,824.99`** revenue
* **Top Revenue Products:** `Product_17` (`9,450.00`), `Product_87` (`7,817.24`), and `Product_179` (`7,388.26`).

### 2. Customer Segmentation (by Total Quantity Purchased)

| Customer Segment | Quantity Rule | Customer Count | Avg Units / Customer | Avg Spend / Customer | Total Segment Revenue |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Mid** | `11–30` units | `559` | `16.49` | `938.35` | **`524,535.08`** |
| **Low** | `1–10` units | `423` | `6.78` | `383.46` | **`162,203.08`** |
| **High Value** | `>30` units | `7` | `34.29` | `2,180.78` | **`15,265.46`** |
| **No Orders** | `0` units | `11` | `0.00` | `0.00` | **`0.00`** |

* **Takeaway:** The **Mid** segment (`11–30` units) drives **74.7% (`524,535.08`)** of total revenue, making targeted upsell campaigns to move `Low` buyers into `Mid` the highest-leverage growth opportunity.

### 3. Customer Behaviour, Repeat Purchases & Loyalty
* **Repeat Buyers (`2+` orders):** **`950` customers (`95.00%`)** with an average spend of **`733.20`**.
* **One-Time Buyers (`1` order):** **`39` customers (`3.90%`)** with an average spend of **`139.97`**.
* **Inactive (`0` orders):** **`11` customers (`1.10%`)** with `0.00` spend.
* **Join-Year Cohort Stability:** Repeat-purchase rates remain consistently high across acquisition years—**`93.71%`** (`313/334`) for `2020`, **`95.80%`** (`319/333`) for `2021`, and **`95.78%`** (`318/332`) for `2022`.

---

## SQL Skills Demonstrated
* **Database & Schema Inspection:** `CREATE DATABASE`, `USE`, `DESCRIBE`, `INFORMATION_SCHEMA.COLUMNS`, `ALTER TABLE ... ADD PRIMARY KEY`
* **Data Cleaning & Transformation:** `STR_TO_DATE`, `DATE_FORMAT`, `COALESCE`, `NULLIF`, `TRIM`, `ROUND`, `CASE WHEN`
* **Querying & Aggregation:** `INNER JOIN`, `LEFT JOIN`, `GROUP BY`, `HAVING`, `ORDER BY`, `LIMIT`, `UNION ALL`, and subqueries

---

## How to Reproduce
1. Open **MySQL Workbench** and connect to your local MySQL server.
2. Create the `retail_analysis_case_study` database and import the three CSV datasets using the **Table Data Import Wizard** as:
   * `customer_profiles`
   * `product_inventory`
   * `sales_transactions`
3. Open `retail_analytics_case_study.sql` and execute Phases 1 through 7 sequentially.
