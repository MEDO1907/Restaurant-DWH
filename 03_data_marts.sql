/* =====================================================================
   Restaurant Chain Analytics - Data Marts (SQL Server)
   Each mart is a schema of views over the Star Schema.
   Shared (conformed) dimensions: Dim_Branch, Dim_Date, Dim_Item, Dim_Time.
   ===================================================================== */
CREATE SCHEMA mart_sales;      GO
CREATE SCHEMA mart_ops;        GO
CREATE SCHEMA mart_marketing;  GO
CREATE SCHEMA mart_finance;    GO

-- ---------- Sales Mart ----------
CREATE VIEW mart_sales.Fact_Sales AS
SELECT branch_key, item_key, date_key, time_key, promotion_key,
       order_id, quantity, net_sales_egp
FROM dbo.Fact_Sales;
GO

-- ---------- Operations Mart (kitchen performance) ----------
CREATE VIEW mart_ops.Fact_Kitchen AS
SELECT branch_key, date_key, time_key,
       COUNT(DISTINCT order_id) AS orders_count,
       AVG(prep_time_min)       AS avg_prep_time_min,
       MAX(prep_time_min)       AS max_prep_time_min
FROM dbo.Fact_Sales
GROUP BY branch_key, date_key, time_key;
GO

-- ---------- Marketing / Promotions Mart ----------
CREATE VIEW mart_marketing.Fact_Promotion AS
SELECT promotion_key, item_key, branch_key, date_key,
       COUNT(*)             AS item_rows,
       SUM(discount_amount) AS discount_amount,
       SUM(net_sales_egp)   AS net_sales_egp,
       SUM(discount_amount) * 100.0 / NULLIF(SUM(gross_amount), 0) AS effective_discount_pct
FROM dbo.Fact_Sales
GROUP BY promotion_key, item_key, branch_key, date_key;
GO

-- ---------- Finance Mart ----------
CREATE VIEW mart_finance.Fact_Revenue AS
SELECT branch_key, date_key, item_key,
       SUM(gross_amount)    AS gross_amount,
       SUM(discount_amount) AS discount_amount,
       SUM(net_sales_egp)   AS net_sales_egp
FROM dbo.Fact_Sales
GROUP BY branch_key, date_key, item_key;
GO

-- ---------- Customers Mart (OPTIONAL) ----------
-- Requires customer_id in the source data. Add Dim_Customer and a customer_key
-- column to Fact_Sales, then build Fact_CustomerOrders:
--   customer_key, date_key, branch_key, orders_count, net_sales_egp

-- ---------- Drill-across example (Operations + Sales share Branch and Time) ----------
SELECT b.branch_name, t.order_hour,
       k.avg_prep_time_min,
       SUM(s.net_sales_egp) AS net_sales_egp
FROM mart_ops.Fact_Kitchen k
JOIN dbo.Dim_Branch b ON b.branch_key = k.branch_key
JOIN dbo.Dim_Time   t ON t.time_key   = k.time_key
JOIN mart_sales.Fact_Sales s ON s.branch_key = k.branch_key
                            AND s.time_key   = k.time_key
                            AND s.date_key   = k.date_key
GROUP BY b.branch_name, t.order_hour, k.avg_prep_time_min
ORDER BY b.branch_name, t.order_hour;
