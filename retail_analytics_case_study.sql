-- ============================================================================
-- PROJECT: Coding Ninjas Retail Analytics Case Study (MySQL Workbench)
-- GOAL:    Clean raw retail data safely (preserving raw tables), run EDA,
--          and answer Product Performance, Customer Segmentation, and
--          Customer Behaviour questions.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- PHASE 1: DATABASE & TABLE SETUP (RUN ONCE / VERIFY FIRST)
-- ----------------------------------------------------------------------------

-- Step 1: Create the database if it does not already exist
CREATE DATABASE IF NOT EXISTS retail_analysis_case_study;

-- Step 2: Select the project database so all following queries run inside it
USE retail_analysis_case_study;

-- Step 3: List tables in the database to confirm what currently exists
SHOW TABLES;

-- Step 4: Inspect structure of the raw customer table
DESCRIBE customer_profiles;

-- Step 5: Inspect structure of the raw product table
DESCRIBE product_inventory;

-- Step 6: Inspect structure of the raw sales table
DESCRIBE sales_transactions;

-- Step 7: Fix UTF-8 BOM column names ONLY IF your table still has `ï»¿` prefix
-- (Verify with DESCRIBE first; skip if the column is already named CustomerID)
-- ALTER TABLE customer_profiles CHANGE COLUMN `ï»¿CustomerID` CustomerID INT;

-- Step 8: Fix UTF-8 BOM column names ONLY IF `ï»¿ProductID` or `ï»¿TransactionID` exist
-- (Verify with DESCRIBE / Step 9 first; leave commented if already clean)
-- ALTER TABLE product_inventory CHANGE COLUMN `ï»¿ProductID` ProductID INT;
-- ALTER TABLE sales_transactions CHANGE COLUMN `ï»¿TransactionID` TransactionID INT;

-- Step 9: Verify column names of sales_transactions (do NOT assume BOM)
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'retail_analysis_case_study'
  AND TABLE_NAME = 'sales_transactions'
ORDER BY ORDINAL_POSITION;

-- Step 10: Check raw row counts across all three tables
-- Expected in CSVs: customer_profiles = 1000, product_inventory = 200, sales_transactions = 5002
SELECT 'customer_profiles' AS table_name, COUNT(*) AS row_count FROM customer_profiles
UNION ALL
SELECT 'product_inventory', COUNT(*) FROM product_inventory
UNION ALL
SELECT 'sales_transactions', COUNT(*) FROM sales_transactions;

-- Step 11: Preview sample rows from customer_profiles
SELECT * FROM customer_profiles LIMIT 10;

-- Step 12: Preview sample rows from product_inventory
SELECT * FROM product_inventory LIMIT 10;

-- Step 13: Preview sample rows from sales_transactions
SELECT * FROM sales_transactions LIMIT 10;


-- ----------------------------------------------------------------------------
-- PHASE 2: DATA QUALITY & ANOMALY CHECKS (RAW DATA)
-- ----------------------------------------------------------------------------

-- Step 14: Check for NULL or blank values in customer_profiles
-- Expected in CSV: 13 rows with NULL/blank Location
SELECT
    SUM(CASE WHEN CustomerID IS NULL THEN 1 ELSE 0 END) AS null_customer_id,
    SUM(CASE WHEN Age IS NULL THEN 1 ELSE 0 END) AS null_age,
    SUM(CASE WHEN Gender IS NULL OR TRIM(Gender) = '' THEN 1 ELSE 0 END) AS missing_gender,
    SUM(CASE WHEN Location IS NULL OR TRIM(Location) = '' THEN 1 ELSE 0 END) AS missing_location,
    SUM(CASE WHEN JoinDate IS NULL OR TRIM(JoinDate) = '' THEN 1 ELSE 0 END) AS missing_join_date
FROM customer_profiles;

-- Step 15: Inspect the customer rows with missing Location
SELECT *
FROM customer_profiles
WHERE Location IS NULL OR TRIM(Location) = '';

-- Step 16: Check for invalid or outlier customer ages (e.g., <= 0 or > 100)
-- Expected in CSV: 1 row (CustomerID 668 with Age = 131)
SELECT *
FROM customer_profiles
WHERE Age IS NULL OR Age <= 0 OR Age > 100;

-- Step 17: Check for duplicate CustomerIDs in customer_profiles
SELECT CustomerID, COUNT(*) AS cnt
FROM customer_profiles
GROUP BY CustomerID
HAVING COUNT(*) > 1;

-- Step 18: Check for NULLs, non-positive stock/prices, or duplicate ProductIDs
-- Expected in CSV: ProductID 93 has StockLevel = 0; 0 negative prices; 0 duplicates
SELECT *
FROM product_inventory
WHERE ProductID IS NULL
   OR ProductName IS NULL OR TRIM(ProductName) = ''
   OR Category IS NULL OR TRIM(Category) = ''
   OR StockLevel IS NULL OR StockLevel <= 0
   OR Price IS NULL OR Price <= 0;

-- Check for duplicate ProductID values in product_inventory
SELECT ProductID, COUNT(*) AS cnt
FROM product_inventory
GROUP BY ProductID
HAVING COUNT(*) > 1;

-- Step 19: Check for NULLs or non-positive quantities/prices in sales_transactions
-- Expected in CSV: 0 NULLs, 0 non-positive quantities/prices
SELECT *
FROM sales_transactions
WHERE TransactionID IS NULL
   OR CustomerID IS NULL
   OR ProductID IS NULL
   OR QuantityPurchased IS NULL OR QuantityPurchased <= 0
   OR Price IS NULL OR Price <= 0
   OR TransactionDate IS NULL OR TRIM(TransactionDate) = '';

-- Step 20: Find duplicate TransactionIDs / exact duplicate rows in sales_transactions
-- Expected in CSV: TransactionID 4999 and 5000 each appear twice (2 extra rows)
SELECT TransactionID, CustomerID, ProductID, QuantityPurchased, TransactionDate, Price,
       COUNT(*) AS occurrences
FROM sales_transactions
GROUP BY TransactionID, CustomerID, ProductID, QuantityPurchased, TransactionDate, Price
HAVING COUNT(*) > 1;

-- Step 21: Compare sales_transactions Price against product_inventory Price
-- Expected in CSV: 20 rows for ProductID 51 where sales Price is 9312.00 vs inventory 93.12
SELECT s.TransactionID, s.ProductID, p.ProductName,
       s.QuantityPurchased, s.Price AS sale_price, p.Price AS inventory_price,
       s.TransactionDate
FROM sales_transactions s
JOIN product_inventory p ON s.ProductID = p.ProductID
WHERE s.Price <> p.Price;

-- Step 22: Check for orphan foreign keys (sales referencing missing customers or products)
-- Expected in CSV: 0 rows returned
SELECT s.*
FROM sales_transactions s
LEFT JOIN customer_profiles c ON s.CustomerID = c.CustomerID
LEFT JOIN product_inventory p ON s.ProductID = p.ProductID
WHERE c.CustomerID IS NULL OR p.ProductID IS NULL;


-- ----------------------------------------------------------------------------
-- PHASE 3: SAFE DATA CLEANING INTO WORKING TABLES (RAW TABLES PRESERVED)
-- ----------------------------------------------------------------------------

-- Step 23: Create clean customer staging table
-- Standardizes blank/NULL Location to 'Unknown' and converts DD/MM/YY text to DATE
DROP TABLE IF EXISTS stg_customer_profiles;
CREATE TABLE stg_customer_profiles AS
SELECT
    CustomerID,
    Age,
    CASE WHEN Age < 0 OR Age > 100 THEN 1 ELSE 0 END AS is_age_outlier,
    TRIM(Gender) AS Gender,
    CASE
        WHEN Location IS NULL OR TRIM(Location) = '' THEN 'Unknown'
        ELSE TRIM(Location)
    END AS Location,
    STR_TO_DATE(TRIM(JoinDate), '%d/%m/%y') AS JoinDate_clean,
    JoinDate AS JoinDate_raw
FROM customer_profiles;

-- Step 24: Create clean product staging table
DROP TABLE IF EXISTS stg_product_inventory;
CREATE TABLE stg_product_inventory AS
SELECT
    ProductID,
    TRIM(ProductName) AS ProductName,
    TRIM(Category) AS Category,
    StockLevel,
    CASE WHEN StockLevel = 0 THEN 'Out of Stock' ELSE 'In Stock' END AS stock_status,
    Price
FROM product_inventory;

-- Step 25: Create clean sales staging table
-- Removes exact duplicate rows (keeping the lowest internal row / distinct transaction)
-- and aligns Price with inventory catalog Price where a 100x typo occurred (ProductID 51)
DROP TABLE IF EXISTS stg_sales_transactions;
CREATE TABLE stg_sales_transactions AS
WITH deduped_sales AS (
    SELECT
        TransactionID,
        CustomerID,
        ProductID,
        QuantityPurchased,
        TransactionDate,
        Price,
        ROW_NUMBER() OVER (
            PARTITION BY TransactionID, CustomerID, ProductID, QuantityPurchased, TransactionDate, Price
            ORDER BY TransactionID
        ) AS rn
    FROM sales_transactions
)
SELECT
    d.TransactionID,
    d.CustomerID,
    d.ProductID,
    d.QuantityPurchased,
    STR_TO_DATE(TRIM(d.TransactionDate), '%d/%m/%y') AS TransactionDate_clean,
    d.TransactionDate AS TransactionDate_raw,
    p.Price AS Clean_Unit_Price,
    d.Price AS Raw_Sale_Price,
    ROUND(d.QuantityPurchased * p.Price, 2) AS Line_Revenue
FROM deduped_sales d
JOIN stg_product_inventory p ON d.ProductID = p.ProductID
WHERE d.rn = 1;

-- Step 26: Verify row counts and total revenue in cleaned staging tables
-- Expected: 1000 customers, 200 products, 5000 sales transactions, total revenue = 702003.62
SELECT
    (SELECT COUNT(*) FROM stg_customer_profiles) AS clean_customers,
    (SELECT COUNT(*) FROM stg_product_inventory) AS clean_products,
    (SELECT COUNT(*) FROM stg_sales_transactions) AS clean_transactions,
    (SELECT ROUND(SUM(Line_Revenue), 2) FROM stg_sales_transactions) AS total_clean_revenue;


-- ----------------------------------------------------------------------------
-- PHASE 4: EXPLORATORY DATA ANALYSIS (EDA)
-- ----------------------------------------------------------------------------

-- Step 27: Customer distribution by Gender and Location
SELECT
    Gender,
    Location,
    COUNT(*) AS customer_count
FROM stg_customer_profiles
GROUP BY Gender, Location
ORDER BY customer_count DESC;

-- Step 28: Customer age summary (min, average, max, excluding flagged outlier)
SELECT
    COUNT(*) AS valid_age_customers,
    MIN(Age) AS min_age,
    ROUND(AVG(Age), 1) AS avg_age,
    MAX(Age) AS max_age
FROM stg_customer_profiles
WHERE is_age_outlier = 0;

-- Step 29: Product count, stock units, and revenue by Category
SELECT
    p.Category,
    COUNT(DISTINCT p.ProductID) AS product_count,
    SUM(p.StockLevel) AS total_stock_units,
    COALESCE(SUM(s.QuantityPurchased), 0) AS total_units_sold,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_revenue
FROM stg_product_inventory p
LEFT JOIN stg_sales_transactions s ON p.ProductID = s.ProductID
GROUP BY p.Category
ORDER BY total_revenue DESC;

-- Step 30: Monthly sales trend (by transaction month)
SELECT
    DATE_FORMAT(TransactionDate_clean, '%Y-%m') AS sales_month,
    COUNT(*) AS transaction_count,
    SUM(QuantityPurchased) AS units_sold,
    ROUND(SUM(Line_Revenue), 2) AS monthly_revenue
FROM stg_sales_transactions
GROUP BY DATE_FORMAT(TransactionDate_clean, '%Y-%m')
ORDER BY sales_month;


-- ----------------------------------------------------------------------------
-- PHASE 5: PRODUCT PERFORMANCE VARIABILITY
-- ----------------------------------------------------------------------------

-- Step 31: Full product performance table (units sold and revenue per product)
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.Price AS unit_price,
    p.StockLevel AS current_stock,
    COALESCE(SUM(s.QuantityPurchased), 0) AS units_sold,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_revenue
FROM stg_product_inventory p
LEFT JOIN stg_sales_transactions s ON p.ProductID = s.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.Price, p.StockLevel
ORDER BY total_revenue DESC;

-- Step 32: Top 10 highest-revenue products
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.Price AS unit_price,
    p.StockLevel AS current_stock,
    COALESCE(SUM(s.QuantityPurchased), 0) AS units_sold,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_revenue
FROM stg_product_inventory p
LEFT JOIN stg_sales_transactions s ON p.ProductID = s.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.Price, p.StockLevel
ORDER BY total_revenue DESC
LIMIT 10;

-- Step 33: Bottom 10 lowest-revenue products
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.Price AS unit_price,
    p.StockLevel AS current_stock,
    COALESCE(SUM(s.QuantityPurchased), 0) AS units_sold,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_revenue
FROM stg_product_inventory p
LEFT JOIN stg_sales_transactions s ON p.ProductID = s.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.Price, p.StockLevel
ORDER BY total_revenue ASC
LIMIT 10;

-- Step 34: High stock with relatively low unit sales (potential overstock / slow movers)
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.StockLevel AS current_stock,
    COALESCE(SUM(s.QuantityPurchased), 0) AS units_sold,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_revenue
FROM stg_product_inventory p
LEFT JOIN stg_sales_transactions s ON p.ProductID = s.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.StockLevel
ORDER BY p.StockLevel DESC, units_sold ASC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- PHASE 6: CUSTOMER SEGMENTATION (BY TOTAL QUANTITY PURCHASED)
-- ----------------------------------------------------------------------------

-- Step 35: Customer-level total quantity purchased and segment assignment
-- Uses the case study tiers: 0 = No Orders, 1-10 = Low, >10 to 30 = Mid, >30 = High Value
SELECT
    c.CustomerID,
    c.Gender,
    c.Location,
    COALESCE(SUM(s.QuantityPurchased), 0) AS total_quantity_purchased,
    ROUND(COALESCE(SUM(s.Line_Revenue), 0), 2) AS total_spend,
    CASE
        WHEN COALESCE(SUM(s.QuantityPurchased), 0) = 0 THEN 'No Orders'
        WHEN COALESCE(SUM(s.QuantityPurchased), 0) BETWEEN 1 AND 10 THEN 'Low'
        WHEN COALESCE(SUM(s.QuantityPurchased), 0) BETWEEN 11 AND 30 THEN 'Mid'
        ELSE 'High Value'
    END AS customer_segment
FROM stg_customer_profiles c
LEFT JOIN stg_sales_transactions s ON c.CustomerID = s.CustomerID
GROUP BY c.CustomerID, c.Gender, c.Location
ORDER BY total_quantity_purchased DESC;

-- Step 36: Summary count, average spend, and total revenue by Customer Segment
WITH customer_totals AS (
    SELECT
        c.CustomerID,
        COALESCE(SUM(s.QuantityPurchased), 0) AS total_qty,
        COALESCE(SUM(s.Line_Revenue), 0) AS total_spend
    FROM stg_customer_profiles c
    LEFT JOIN stg_sales_transactions s ON c.CustomerID = s.CustomerID
    GROUP BY c.CustomerID
),
segmented AS (
    SELECT
        CustomerID,
        total_qty,
        total_spend,
        CASE
            WHEN total_qty = 0 THEN 'No Orders'
            WHEN total_qty BETWEEN 1 AND 10 THEN 'Low'
            WHEN total_qty BETWEEN 11 AND 30 THEN 'Mid'
            ELSE 'High Value'
        END AS customer_segment
    FROM customer_totals
)
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(total_qty), 1) AS avg_quantity_per_customer,
    ROUND(AVG(total_spend), 2) AS avg_spend_per_customer,
    ROUND(SUM(total_spend), 2) AS segment_total_revenue
FROM segmented
GROUP BY customer_segment
ORDER BY segment_total_revenue DESC;


-- ----------------------------------------------------------------------------
-- PHASE 7: CUSTOMER BEHAVIOUR, REPEAT PURCHASES & LOYALTY
-- ----------------------------------------------------------------------------

-- Step 37: Repeat purchase breakdown (one-time vs repeat vs zero-order customers)
WITH order_counts AS (
    SELECT
        c.CustomerID,
        COUNT(s.TransactionID) AS num_transactions,
        COALESCE(SUM(s.QuantityPurchased), 0) AS total_units,
        COALESCE(SUM(s.Line_Revenue), 0) AS total_spend
    FROM stg_customer_profiles c
    LEFT JOIN stg_sales_transactions s ON c.CustomerID = s.CustomerID
    GROUP BY c.CustomerID
)
SELECT
    CASE
        WHEN num_transactions = 0 THEN '0 Purchases (Inactive)'
        WHEN num_transactions = 1 THEN '1 Purchase (One-Time)'
        ELSE '2+ Purchases (Repeat Buyer)'
    END AS loyalty_status,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM order_counts), 2) AS pct_of_customers,
    ROUND(AVG(total_spend), 2) AS avg_spend_per_customer
FROM order_counts
GROUP BY loyalty_status
ORDER BY customer_count DESC;

-- Step 38: Top 15 customers by number of transactions and total spend
SELECT
    c.CustomerID,
    c.Gender,
    c.Location,
    COUNT(s.TransactionID) AS order_count,
    SUM(s.QuantityPurchased) AS total_units_purchased,
    ROUND(SUM(s.Line_Revenue), 2) AS total_spend
FROM stg_customer_profiles c
JOIN stg_sales_transactions s ON c.CustomerID = s.CustomerID
GROUP BY c.CustomerID, c.Gender, c.Location
ORDER BY order_count DESC, total_spend DESC
LIMIT 15;