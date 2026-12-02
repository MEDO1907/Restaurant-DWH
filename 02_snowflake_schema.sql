/* =====================================================================
   Restaurant Chain Analytics - Snowflake Schema (SQL Server)
   Same grain as the Star Schema; dimensions are normalized.
   Run in a separate schema/database from the Star version.
   ===================================================================== */

-- ---------- Sub-dimensions ----------
CREATE TABLE dbo.Dim_City (
    city_key  INT IDENTITY(1,1) PRIMARY KEY,
    city      VARCHAR(50) NOT NULL UNIQUE
);
CREATE TABLE dbo.Dim_Category (
    category_key INT IDENTITY(1,1) PRIMARY KEY,
    category     VARCHAR(50) NOT NULL UNIQUE
);
CREATE TABLE dbo.Dim_Season (
    season_key    INT IDENTITY(1,1) PRIMARY KEY,
    season_period VARCHAR(20) NOT NULL UNIQUE
);
CREATE TABLE dbo.Dim_DayPart (
    daypart_key INT IDENTITY(1,1) PRIMARY KEY,
    day_part    VARCHAR(20) NOT NULL UNIQUE
);
CREATE TABLE dbo.Dim_DiscountBand (
    band_key      INT IDENTITY(1,1) PRIMARY KEY,
    discount_band VARCHAR(20) NOT NULL UNIQUE
);

-- ---------- Dimensions (reference the sub-dimensions) ----------
CREATE TABLE dbo.Dim_Branch (
    branch_key  INT IDENTITY(1,1) PRIMARY KEY,
    branch_id   VARCHAR(10) NOT NULL UNIQUE,
    branch_name VARCHAR(50) NOT NULL,
    city_key    INT NOT NULL REFERENCES dbo.Dim_City(city_key)
);
CREATE TABLE dbo.Dim_Item (
    item_key     INT IDENTITY(1,1) PRIMARY KEY,
    item_id      VARCHAR(10)  NOT NULL UNIQUE,
    item_name    VARCHAR(100) NOT NULL,
    category_key INT NOT NULL REFERENCES dbo.Dim_Category(category_key),
    sales_class  VARCHAR(20) NULL
);
CREATE TABLE dbo.Dim_Date (
    date_key   INT PRIMARY KEY,
    full_date  DATE        NOT NULL,
    month_no   TINYINT     NOT NULL,
    month_name VARCHAR(15) NOT NULL,
    year_no    SMALLINT    NOT NULL,
    season_key INT NOT NULL REFERENCES dbo.Dim_Season(season_key)
);
CREATE TABLE dbo.Dim_Time (
    time_key    INT IDENTITY(1,1) PRIMARY KEY,
    order_hour  TINYINT NOT NULL UNIQUE,
    daypart_key INT NOT NULL REFERENCES dbo.Dim_DayPart(daypart_key)
);
CREATE TABLE dbo.Dim_Promotion (
    promotion_key    INT IDENTITY(1,1) PRIMARY KEY,
    promotion_status VARCHAR(20) NOT NULL,
    band_key         INT NOT NULL REFERENCES dbo.Dim_DiscountBand(band_key),
    CONSTRAINT UQ_Dim_Promotion UNIQUE (promotion_status, band_key)
);

-- ---------- Fact (identical to the Star version) ----------
CREATE TABLE dbo.Fact_Sales (
    sales_key       BIGINT IDENTITY(1,1) PRIMARY KEY,
    branch_key      INT NOT NULL REFERENCES dbo.Dim_Branch(branch_key),
    item_key        INT NOT NULL REFERENCES dbo.Dim_Item(item_key),
    date_key        INT NOT NULL REFERENCES dbo.Dim_Date(date_key),
    time_key        INT NOT NULL REFERENCES dbo.Dim_Time(time_key),
    promotion_key   INT NOT NULL REFERENCES dbo.Dim_Promotion(promotion_key),
    order_id        VARCHAR(20) NOT NULL,
    quantity        INT           NOT NULL,
    unit_price      DECIMAL(10,2) NOT NULL,
    discount_pct    DECIMAL(5,2)  NOT NULL,
    gross_amount    DECIMAL(12,2) NOT NULL,
    discount_amount DECIMAL(12,2) NOT NULL,
    net_sales_egp   DECIMAL(12,2) NOT NULL,
    prep_time_min   DECIMAL(6,2)  NULL
);
GO

-- ---------- Same Insight 1 query: note the extra join (Dim_City) ----------
SELECT b.branch_name, c.city,
       COUNT(DISTINCT f.order_id) AS orders_count,
       SUM(f.net_sales_egp)       AS net_sales_egp
FROM dbo.Fact_Sales f
JOIN dbo.Dim_Branch b ON b.branch_key = f.branch_key
JOIN dbo.Dim_City   c ON c.city_key   = b.city_key      -- extra join vs Star
GROUP BY b.branch_name, c.city
ORDER BY net_sales_egp DESC;
