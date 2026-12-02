Restaurant Chain Analytics - Data Warehouse Design

Data warehousing assignment applied on the Restaurant Chain Analytics SQL Server project.

- 8 branches across Cairo, Giza, Alexandria, and Mansoura.
- Approximately 10,000 orders.
- Approximately EGP 1.51M net sales.

Source Project: https://github.com/MEDO1907/Restaurant-Chain-Analytics

Repository Structure

README.md
├── 01_star_schema.sql
├── 02_snowflake_schema.sql
└── 03_data_marts.sql

How to Run

1. Create a database, e.g. "RestaurantDW".
2. Load the raw data into "dbo.Staging_Sales".
3. Run "01_star_schema.sql".
4. Run "03_data_marts.sql".
5. Optionally, run "02_snowflake_schema.sql" in a separate database to compare both designs.

---

Part 1 - Star Schema Design

Grain

One row in "Fact_Sales" represents one item line inside one order, sold at one branch, on one date, and during one order hour.

This is the lowest level available, allowing analysis of branches, products, seasons, promotions, and peak hours.

Schema

erDiagram
    Fact_Sales }o--|| Dim_Branch : branch_key
    Fact_Sales }o--|| Dim_Item : item_key
    Fact_Sales }o--|| Dim_Date : date_key
    Fact_Sales }o--|| Dim_Time : time_key
    Fact_Sales }o--|| Dim_Promotion : promotion_key

    Fact_Sales {
        int sales_key PK
        int branch_key FK
        int item_key FK
        int date_key FK
        int time_key FK
        int promotion_key FK
        varchar order_id
        int quantity
        decimal unit_price
        decimal discount_pct
        decimal gross_amount
        decimal discount_amount
        decimal net_sales_egp
        decimal prep_time_min
    }

    Dim_Branch {
        int branch_key PK
        varchar branch_id
        varchar branch_name
        varchar city
    }

    Dim_Item {
        int item_key PK
        varchar item_id
        varchar item_name
        varchar category
        varchar sales_class
    }

    Dim_Date {
        int date_key PK
        date full_date
        int month_no
        varchar month_name
        int year_no
        varchar season_period
    }

    Dim_Time {
        int time_key PK
        int order_hour
        varchar day_part
    }

    Dim_Promotion {
        int promotion_key PK
        varchar promotion_status
        varchar discount_band
    }

Fact Table and Measure Types

Measure| Type| Description
quantity| Additive| Can be summed across all dimensions
gross_amount| Additive| quantity × unit_price
discount_amount| Additive| gross_amount - net_sales
net_sales_egp| Additive| Revenue after discounts
unit_price| Non-additive| Use AVG
discount_pct| Non-additive| Use weighted average
prep_time_min| Non-additive| Use AVG
orders_count| Distinct count| COUNT(DISTINCT order_id)
avg_order_value| Derived| net_sales / orders_count

Semi-additive measures: None in the current dataset because there are no balance or snapshot measures.

Dimensions

Dimension| Attributes| Business Purpose
Dim_Branch| branch_id, name, city| Branch comparison
Dim_Item| item_id, name, category, sales_class| Best-selling products
Dim_Date| date, month, year, season_period| Seasonal analysis
Dim_Time| order_hour, day_part| Peak-hour analysis
Dim_Promotion| promotion_status, discount_band| Promotion impact

"order_id" is stored in the fact table as a Degenerate Dimension.

Design Decisions

1. Lowest grain preserves detailed transaction-level analysis.
2. Surrogate keys isolate the warehouse from source key changes.
3. Derived measures are stored for faster reporting.
4. Season information is stored in Dim_Date.

---

Part 2 - Snowflake Schema and Comparison

Snowflaking the Dimensions

Star Dimension| Snowflake Structure
Dim_Branch| Dim_Branch → Dim_City
Dim_Item| Dim_Item → Dim_Category
Dim_Date| Dim_Date → Dim_Season
Dim_Time| Dim_Time → Dim_DayPart
Dim_Promotion| Dim_Promotion → Dim_DiscountBand

Comparison

Criterion| Star Schema| Snowflake Schema
Number of Tables| 6| 11
Maximum Joins| 5| 10
Redundancy| Higher| Lower
Storage| Slightly Larger| Slightly Smaller
Query Simplicity| Simple| More Complex
Performance| Faster| More Joins
Maintenance| Easier| More Complex

Which Schema Is Better?

Star Schema is the better choice for this dataset.

Reasons:

- Dimensions are relatively small.
- The fact table contains approximately 10,000 rows.
- Extra joins provide no significant benefit.
- Star Schema is easier to use with reporting tools such as Power BI and SSAS.
- Dimension redundancy has minimal impact.

Snowflake Schema would be more useful if dimensions contained large, complex hierarchies.

---

Part 3 - Data Mart Design

The warehouse is divided into subject-oriented Data Marts, each serving a specific business department.

All Data Marts use shared Conformed Dimensions to maintain consistent reporting.

Data Marts

Data Mart| Business Question| Key Measures
Sales| Which branches and products sell the most?| units_sold, net_sales, orders_count
Operations| When does the kitchen slow down?| avg_prep_time, orders_count
Marketing| Do promotions improve sales?| discount_amount, avg_discount_pct, net_sales
Finance| What are revenue and discount costs?| gross_amount, discount_amount, net_sales
Customers| Who orders and how often?| orders_count, net_sales

Note: The Customers Data Mart is optional because the current dataset does not contain customer attributes. It can be implemented when "customer_id" is added.

Shared Conformed Dimensions

Dimension| Shared By
Dim_Branch| Sales, Operations, Marketing, Finance, Customers
Dim_Date| All Data Marts
Dim_Item| Sales, Marketing, Finance
Dim_Time| Sales, Operations

Drill-Across Analysis

Shared dimensions allow different Data Marts to be analyzed together.

For example:

Comparing kitchen preparation time from the Operations Data Mart with net sales from the Sales Data Mart by branch and hour.

This provides a consistent view of business performance across departments.

---

Conclusion

This project demonstrates the design of a Data Warehouse using three approaches:

- Star Schema
- Snowflake Schema
- Data Marts

The Star Schema was selected as the most suitable design because of its simplicity, query performance, and suitability for the current dataset.
