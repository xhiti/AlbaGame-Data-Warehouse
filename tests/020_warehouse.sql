/*
    Tests - warehouse reconciliation
    ---------------------------------------------------------------------------
    The warehouse must agree with the source it was loaded from: same number of
    order lines, same units, same amount, and no fact row left pointing at an
    Unknown dimension member.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

PRINT N'Warehouse reconciliation';

DECLARE @expected DECIMAL(38, 4);
DECLARE @actual   DECIMAL(38, 4);

-- Dimensions: one row per source row, plus the Unknown member
SELECT @actual = COUNT(*) FROM dw.dim_customer;
EXEC test.assert_equal N'dim_customer: 25 customers + Unknown', 26, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_store;
EXEC test.assert_equal N'dim_store: 4 stores + Unknown', 5, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_product;
EXEC test.assert_equal N'dim_product: 29 products + Unknown', 30, @actual;

SELECT @actual = COUNT(*)
FROM dw.dim_customer AS c
WHERE c.customer_id = 9 AND c.full_name = N'Besnik Çela' AND c.city_name = N'Korçë';
EXEC test.assert_equal N'dim_customer: names and cities are denormalised correctly', 1, @actual;

SELECT @actual = COUNT(*)
FROM dw.dim_product AS p
WHERE
    p.product_id = 23
    AND p.category_name = N'Building Sets'
    AND p.department = N'Hobby & Toys'
    AND p.supplier_name = N'LEGO Group'
    AND p.supplier_country = N'Denmark';
EXEC test.assert_equal N'dim_product: both hierarchies are denormalised correctly', 1, @actual;

-- Date dimension
SELECT @actual = COUNT(*) FROM dw.dim_date;
EXEC test.assert_equal N'dim_date: 731 days (2020 is a leap year)', 731, @actual;

SELECT @actual = DATEDIFF(DAY, MIN(d.full_date), MAX(d.full_date)) + 1 FROM dw.dim_date AS d;
EXEC test.assert_equal N'dim_date: no gaps between first and last day', 731, @actual;

SELECT @actual = COUNT(*)
FROM dw.dim_date AS d
WHERE
    d.date_key = 20200101
    AND d.day_of_week = 3
    AND d.day_name = 'Wednesday'
    AND d.iso_week = 1
    AND d.quarter_number = 1
    AND d.year_month = '2020-01';
EXEC test.assert_equal N'dim_date: 2020-01-01 is a Wednesday in ISO week 1', 1, @actual;

SELECT @actual = COUNT(*)
FROM dw.dim_date AS d
WHERE d.date_key = 20210103 AND d.day_name = 'Sunday' AND d.iso_week = 53 AND d.is_weekend = 1;
EXEC test.assert_equal N'dim_date: 2021-01-03 is a Sunday in ISO week 53 of 2020', 1, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_date AS d WHERE d.is_weekend = 1;
EXEC test.assert_equal N'dim_date: 208 weekend days in 2020-2021', 208, @actual;

-- Facts against the source
SELECT @expected = COUNT(*) FROM src.sales_order_line;
SELECT @actual = COUNT(*) FROM dw.fact_sales;
EXEC test.assert_equal N'fact_sales: one row per source order line', @expected, @actual;

SELECT @expected = SUM(l.quantity) FROM src.sales_order_line AS l;
SELECT @actual = SUM(f.quantity) FROM dw.fact_sales AS f;
EXEC test.assert_equal N'fact_sales: units reconcile with the source', @expected, @actual;

SELECT @expected = SUM(l.quantity * l.unit_price) FROM src.sales_order_line AS l;
SELECT @actual = SUM(f.sales_amount) FROM dw.fact_sales AS f;
EXEC test.assert_equal N'fact_sales: amount reconciles with the source', @expected, @actual;

SELECT @actual = COUNT(*)
FROM dw.fact_sales AS f
WHERE f.customer_key = -1 OR f.store_key = -1 OR f.product_key = -1;
EXEC test.assert_equal N'fact_sales: no row falls back to an Unknown member', 0, @actual;

SELECT @actual = COUNT(*)
FROM dw.fact_sales AS f
INNER JOIN src.sales_order AS o
    ON o.order_id = f.order_id
INNER JOIN dw.dim_customer AS c
    ON c.customer_key = f.customer_key
INNER JOIN dw.dim_store AS s
    ON s.store_key = f.store_key
INNER JOIN dw.dim_date AS d
    ON d.date_key = f.date_key
WHERE
    c.customer_id <> o.customer_id
    OR s.store_id <> o.store_id
    OR d.full_date <> o.order_date;
EXEC test.assert_equal N'fact_sales: every row carries the right customer, store and date', 0, @actual;

-- Daily aggregate against the atomic fact
SELECT @expected = SUM(f.sales_amount) FROM dw.fact_sales AS f;
SELECT @actual = SUM(a.sales_amount) FROM dw.fact_sales_daily AS a;
EXEC test.assert_equal N'fact_sales_daily: amount equals fact_sales', @expected, @actual;

SELECT @expected = COUNT(DISTINCT f.order_id) FROM dw.fact_sales AS f;
SELECT @actual = SUM(a.order_count) FROM dw.fact_sales_daily AS a;
EXEC test.assert_equal N'fact_sales_daily: order count equals fact_sales', @expected, @actual;

-- Views
SELECT @expected = COUNT(*) FROM dw.fact_sales;
SELECT @actual = COUNT(*) FROM dw.v_sales;
EXEC test.assert_equal N'v_sales: the joins neither drop nor duplicate rows', @expected, @actual;

SELECT @expected = SUM(f.sales_amount) FROM dw.fact_sales AS f;
SELECT @actual = SUM(v.sales_amount) FROM dw.v_sales_by_product_day AS v;
EXEC test.assert_equal N'v_sales_by_product_day: amount equals fact_sales', @expected, @actual;

-- Run log
SELECT @actual = COUNT(*)
FROM etl.run_log AS l
WHERE
    l.status = 'succeeded'
    AND l.run_id = (
        SELECT TOP (1) first_run.run_id
        FROM etl.run_log AS first_run
        ORDER BY first_run.run_log_id
    );
EXEC test.assert_equal N'run log: the initial load recorded six successful steps', 6, @actual;

SELECT @actual = COUNT(*) FROM etl.run_log AS l WHERE l.status = 'failed';
EXEC test.assert_equal N'run log: no failed steps', 0, @actual;
GO
