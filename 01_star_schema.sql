/* =====================================================================
   Restaurant Chain Analytics - Star Schema (SQL Server)
   Grain: one row per order line (item inside an order).

   ASSUMPTION: raw data is loaded into dbo.Staging_Sales with columns:
     order_id, branch_id, branch_name, city, item_id, item_name, category,
     sales_class, order_date, order_hour, season_period, promotion_status,
     quantity, unit_price, discount_pct, prep_time_min
   Adjust names to match your source tables.
   ===================================================================== */

-- ---------- Dimensions ----------
CREATE TABLE dbo.Dim_Branch (
    branch_key   INT IDENTITY(1,1) PRIMARY KEY,
    branch_id    VARCHAR(10)  NOT NULL UNIQUE,
    branch_name  VARCHAR(50)  NOT NULL,
    city         VARCHAR(50)  NOT NULL
);

CREATE TABLE dbo.Dim_Item (
    item_key     INT IDENTITY(1,1) PRIMARY KEY,
    item_id      VARCHAR(10)  NOT NULL UNIQUE,
    item_name    VARCHAR(100) NOT NULL,
    category     VARCHAR(50)  NOT NULL,
    sales_class  VARCHAR(20)  NULL
);

CREATE TABLE dbo.Dim_Date (
    date_key      INT PRIMARY KEY,            -- yyyymmdd
    full_date     DATE        NOT NULL,
    month_no      TINYINT     NOT NULL,
    month_name    VARCHAR(15) NOT NULL,
    year_no       SMALLINT    NOT NULL,
    season_period VARCHAR(20) NOT NULL        -- Regular / Summer / Ramadan / Eid
);

CREATE TABLE dbo.Dim_Time (
    time_key    INT IDENTITY(1,1) PRIMARY KEY,
    order_hour  TINYINT     NOT NULL UNIQUE,
    day_part    VARCHAR(20) NOT NULL
);

CREATE TABLE dbo.Dim_Promotion (
    promotion_key    INT IDENTITY(1,1) PRIMARY KEY,
    promotion_status VARCHAR(20) NOT NULL,    -- Promotion / No Promotion
    discount_band    VARCHAR(20) NOT NULL,    -- None / Low / Medium / High
    CONSTRAINT UQ_Dim_Promotion UNIQUE (promotion_status, discount_band)
);

-- ---------- Fact ----------
CREATE TABLE dbo.Fact_Sales (
    sales_key       BIGINT IDENTITY(1,1) PRIMARY KEY,
    branch_key      INT NOT NULL REFERENCES dbo.Dim_Branch(branch_key),
    item_key        INT NOT NULL REFERENCES dbo.Dim_Item(item_key),
    date_key        INT NOT NULL REFERENCES dbo.Dim_Date(date_key),
    time_key        INT NOT NULL REFERENCES dbo.Dim_Time(time_key),
    promotion_key   INT NOT NULL REFERENCES dbo.Dim_Promotion(promotion_key),
    order_id        VARCHAR(20) NOT NULL,     -- degenerate dimension
    quantity        INT           NOT NULL,   -- additive
    unit_price      DECIMAL(10,2) NOT NULL,   -- non-additive
    discount_pct    DECIMAL(5,2)  NOT NULL,   -- non-additive
    gross_amount    DECIMAL(12,2) NOT NULL,   -- additive, derived
    discount_amount DECIMAL(12,2) NOT NULL,   -- additive, derived
    net_sales_egp   DECIMAL(12,2) NOT NULL,   -- additive, derived
    prep_time_min   DECIMAL(6,2)  NULL        -- non-additive (use AVG)
);

CREATE INDEX IX_Fact_Sales_Branch ON dbo.Fact_Sales(branch_key);
CREATE INDEX IX_Fact_Sales_Item   ON dbo.Fact_Sales(item_key);
CREATE INDEX IX_Fact_Sales_Date   ON dbo.Fact_Sales(date_key);
CREATE INDEX IX_Fact_Sales_Time   ON dbo.Fact_Sales(time_key);
GO

-- ---------- Load dimensions ----------
INSERT INTO dbo.Dim_Branch (branch_id, branch_name, city)
SELECT DISTINCT branch_id, branch_name, city FROM dbo.Staging_Sales;

INSERT INTO dbo.Dim_Item (item_id, item_name, category, sales_class)
SELECT DISTINCT item_id, item_name, category, sales_class FROM dbo.Staging_Sales;

INSERT INTO dbo.Dim_Date (date_key, full_date, month_no, month_name, year_no, season_period)
SELECT DISTINCT
    CONVERT(INT, FORMAT(order_date, 'yyyyMMdd')),
    CAST(order_date AS DATE),
    MONTH(order_date),
    DATENAME(MONTH, order_date),
    YEAR(order_date),
    season_period
FROM dbo.Staging_Sales;

INSERT INTO dbo.Dim_Time (order_hour, day_part)
SELECT DISTINCT order_hour,
    CASE WHEN order_hour < 12 THEN 'Morning'
         WHEN order_hour < 17 THEN 'Afternoon'
         WHEN order_hour < 22 THEN 'Evening'
         ELSE 'Night' END
FROM dbo.Staging_Sales;

INSERT INTO dbo.Dim_Promotion (promotion_status, discount_band)
SELECT DISTINCT promotion_status,
    CASE WHEN discount_pct = 0  THEN 'None'
         WHEN discount_pct < 10 THEN 'Low'
         WHEN discount_pct < 20 THEN 'Medium'
         ELSE 'High' END
FROM dbo.Staging_Sales;
GO

-- ---------- Load fact ----------
INSERT INTO dbo.Fact_Sales
    (branch_key, item_key, date_key, time_key, promotion_key, order_id,
     quantity, unit_price, discount_pct, gross_amount, discount_amount, net_sales_egp, prep_time_min)
SELECT
    b.branch_key, i.item_key,
    CONVERT(INT, FORMAT(s.order_date, 'yyyyMMdd')),
    t.time_key, p.promotion_key, s.order_id,
    s.quantity, s.unit_price, s.discount_pct,
    s.quantity * s.unit_price,
    s.quantity * s.unit_price * s.discount_pct / 100.0,
    s.quantity * s.unit_price * (1 - s.discount_pct / 100.0),
    s.prep_time_min
FROM dbo.Staging_Sales s
JOIN dbo.Dim_Branch b ON b.branch_id = s.branch_id
JOIN dbo.Dim_Item   i ON i.item_id   = s.item_id
JOIN dbo.Dim_Time   t ON t.order_hour = s.order_hour
JOIN dbo.Dim_Promotion p
  ON p.promotion_status = s.promotion_status
 AND p.discount_band = CASE WHEN s.discount_pct = 0  THEN 'None'
                            WHEN s.discount_pct < 10 THEN 'Low'
                            WHEN s.discount_pct < 20 THEN 'Medium'
                            ELSE 'High' END;
GO

-- ---------- Example: Insight 1 (branch performance) on the Star Schema ----------
SELECT b.branch_name, b.city,
       COUNT(DISTINCT f.order_id)          AS orders_count,
       SUM(f.quantity)                     AS units_sold,
       SUM(f.net_sales_egp)                AS net_sales_egp,
       AVG(f.prep_time_min)                AS avg_prep_time_min,
       SUM(f.net_sales_egp) / COUNT(DISTINCT f.order_id) AS avg_order_value_egp
FROM dbo.Fact_Sales f
JOIN dbo.Dim_Branch b ON b.branch_key = f.branch_key
GROUP BY b.branch_name, b.city
ORDER BY net_sales_egp DESC;
