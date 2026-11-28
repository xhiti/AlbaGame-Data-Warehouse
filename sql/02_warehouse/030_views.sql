/*
    AlbaGame DW - reporting views
    ---------------------------------------------------------------------------
    v_sales                 the star flattened into one wide row per order line,
                            for ad-hoc queries and BI tools
    v_sales_by_product_day  customer x store x product x day with average,
                            minimum and maximum selling price
*/
USE AlbaGameDW;
GO

CREATE OR ALTER VIEW dw.v_sales
AS
SELECT
    f.order_id,
    f.order_line_number,
    d.full_date AS order_date,
    d.year_number,
    d.quarter_number,
    d.month_number,
    d.month_name,
    d.year_month,
    d.day_name,
    d.is_weekend,
    c.customer_id,
    c.full_name AS customer_name,
    c.city_name,
    s.store_id,
    s.store_name,
    s.branch_name,
    s.branch_type,
    p.product_id,
    p.product_name,
    p.category_name,
    p.department,
    p.supplier_name,
    p.brand,
    p.supplier_country,
    f.quantity,
    f.unit_price,
    f.sales_amount
FROM dw.fact_sales AS f
INNER JOIN dw.dim_date AS d
    ON d.date_key = f.date_key
INNER JOIN dw.dim_customer AS c
    ON c.customer_key = f.customer_key
INNER JOIN dw.dim_store AS s
    ON s.store_key = f.store_key
INNER JOIN dw.dim_product AS p
    ON p.product_key = f.product_key;
GO

-- The average is weighted by quantity (amount / units). It is derived here
-- rather than stored, because an average cannot be re-aggregated correctly.
CREATE OR ALTER VIEW dw.v_sales_by_product_day
AS
SELECT
    f.date_key,
    f.customer_key,
    f.store_key,
    f.product_key,
    SUM(f.quantity) AS quantity,
    SUM(f.sales_amount) AS sales_amount,
    CAST(SUM(f.sales_amount) / NULLIF(SUM(f.quantity), 0) AS DECIMAL(10, 2)) AS avg_unit_price,
    MIN(f.unit_price) AS min_unit_price,
    MAX(f.unit_price) AS max_unit_price
FROM dw.fact_sales AS f
GROUP BY
    f.date_key,
    f.customer_key,
    f.store_key,
    f.product_key;
GO
