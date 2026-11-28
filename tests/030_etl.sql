/*
    Tests - ETL behaviour
    ---------------------------------------------------------------------------
    1. Running the ETL again changes nothing (idempotent).
    2. A changed customer is overwritten in place (type 1) and a new order is
       picked up incrementally, including a date outside the loaded calendar.
    3. An order line whose product has not reached the dimension yet is loaded
       against the Unknown member instead of being dropped.

    Scenarios 2 and 3 modify the source inside a transaction that is rolled
    back, so the databases are left exactly as the build created them.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

-- 1. Idempotency -------------------------------------------------------------
PRINT N'ETL: re-running is a no-op';

DECLARE @expected DECIMAL(38, 4);
DECLARE @actual   DECIMAL(38, 4);
DECLARE @facts_before   DECIMAL(38, 4);
DECLARE @amount_before  DECIMAL(38, 4);
DECLARE @daily_before   DECIMAL(38, 4);
DECLARE @last_log_id    INT;

SELECT @facts_before = COUNT(*), @amount_before = SUM(f.sales_amount) FROM dw.fact_sales AS f;
SELECT @daily_before = COUNT(*) FROM dw.fact_sales_daily;
SELECT @last_log_id = MAX(l.run_log_id) FROM etl.run_log AS l;

EXEC etl.run_all;

SELECT @actual = COUNT(*) FROM dw.fact_sales;
EXEC test.assert_equal N'fact_sales row count is unchanged', @facts_before, @actual;

SELECT @actual = SUM(f.sales_amount) FROM dw.fact_sales AS f;
EXEC test.assert_equal N'fact_sales amount is unchanged', @amount_before, @actual;

SELECT @actual = COUNT(*) FROM dw.fact_sales_daily;
EXEC test.assert_equal N'fact_sales_daily row count is unchanged', @daily_before, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_customer;
EXEC test.assert_equal N'dim_customer row count is unchanged', 26, @actual;

SELECT @actual = COALESCE(SUM(COALESCE(l.rows_inserted, 0) + COALESCE(l.rows_updated, 0)), -1)
FROM etl.run_log AS l
WHERE
    l.run_log_id > @last_log_id
    AND l.step_name <> 'load_fact_sales_daily';
EXEC test.assert_equal N'the second run inserted and updated nothing', 0, @actual;
GO

-- 2. Type 1 change and incremental fact load ---------------------------------
PRINT N'ETL: changes in the source flow through';

DECLARE @actual        DECIMAL(38, 4);
DECLARE @facts_before  DECIMAL(38, 4);
DECLARE @facts_after   DECIMAL(38, 4);
DECLARE @new_order_id  INT;

SELECT @facts_before = COUNT(*) FROM dw.fact_sales;

BEGIN TRANSACTION;

-- Customer 1 moves from Tiranë to Durrës and places an order in a new year.
UPDATE src.customer
SET city_id = 3
WHERE customer_id = 1;

INSERT INTO src.sales_order (customer_id, store_id, order_date)
VALUES (1, 1, '20220115');

SET @new_order_id = SCOPE_IDENTITY();

INSERT INTO src.sales_order_line (order_id, line_number, product_id, quantity, unit_price)
VALUES (@new_order_id, 1, 5, 2, 28.00);

EXEC etl.run_all;

SELECT @actual = COUNT(*)
FROM dw.dim_customer AS c
WHERE c.customer_id = 1 AND c.city_id = 3 AND c.city_name = N'Durrës';
EXEC test.assert_equal N'type 1: the customer''s city is overwritten', 1, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_customer;
EXEC test.assert_equal N'type 1: no second row is created for the customer', 26, @actual;

SELECT @facts_after = COUNT(*) FROM dw.fact_sales;
SET @actual = @facts_after - @facts_before;
EXEC test.assert_equal N'incremental: exactly one new fact row is loaded', 1, @actual;

SELECT @actual = COUNT(*)
FROM dw.fact_sales AS f
WHERE
    f.order_id = @new_order_id
    AND f.date_key = 20220115
    AND f.quantity = 2
    AND f.sales_amount = 56.00;
EXEC test.assert_equal N'incremental: the new row has the right date and amount', 1, @actual;

SELECT @actual = COUNT(*) FROM dw.dim_date;
EXEC test.assert_equal N'dim_date grows to cover the new year (731 + 365 days)', 1096, @actual;

ROLLBACK TRANSACTION;

SELECT @actual = COUNT(*) FROM dw.fact_sales;
EXEC test.assert_equal N'the rollback restores the original fact table', @facts_before, @actual;
GO

-- 3. Late-arriving dimension member ------------------------------------------
PRINT N'ETL: a fact that arrives before its dimension row';

DECLARE @actual         DECIMAL(38, 4);
DECLARE @new_product_id INT;
DECLARE @new_order_id   INT;

BEGIN TRANSACTION;

INSERT INTO src.product (product_name, category_id, supplier_id, list_price, listed_on)
VALUES (N'Product the warehouse has not seen yet', 1, 2, 10.00, '20211201');

SET @new_product_id = SCOPE_IDENTITY();

INSERT INTO src.sales_order (customer_id, store_id, order_date)
VALUES (2, 2, '20211215');

SET @new_order_id = SCOPE_IDENTITY();

INSERT INTO src.sales_order_line (order_id, line_number, product_id, quantity, unit_price)
VALUES (@new_order_id, 1, @new_product_id, 1, 10.00);

-- Load facts only, deliberately skipping the dimension loads.
EXEC etl.load_fact_sales;

SELECT @actual = COUNT(*)
FROM dw.fact_sales AS f
WHERE f.order_id = @new_order_id AND f.product_key = -1 AND f.customer_key <> -1 AND f.store_key <> -1;
EXEC test.assert_equal N'the row is kept and attached to the Unknown product', 1, @actual;

ROLLBACK TRANSACTION;

SELECT @actual = COUNT(*) FROM dw.fact_sales AS f WHERE f.product_key = -1;
EXEC test.assert_equal N'the rollback leaves no Unknown rows behind', 0, @actual;
GO
