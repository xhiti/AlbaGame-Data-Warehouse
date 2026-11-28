/*
    AlbaGame DW - fact loads
    ---------------------------------------------------------------------------
    load_fact_sales        incremental: inserts order lines that are not in the
                           warehouse yet, identified by (order_id, line number)
    load_fact_sales_daily  full rebuild of the daily aggregate from fact_sales

    A source row whose customer, store or product is missing from its dimension
    is not dropped: it is loaded against the Unknown member (key -1) so totals
    still reconcile and the gap is visible.
*/
USE AlbaGameDW;
GO

CREATE OR ALTER PROCEDURE etl.load_fact_sales
    @rows_inserted INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    INSERT INTO dw.fact_sales
        (
            order_id, order_line_number, date_key, customer_key, store_key, product_key,
            quantity, unit_price, sales_amount
        )
    SELECT
        l.order_id,
        l.line_number,
        YEAR(o.order_date) * 10000 + MONTH(o.order_date) * 100 + DAY(o.order_date),
        COALESCE(dc.customer_key, -1),
        COALESCE(ds.store_key, -1),
        COALESCE(dp.product_key, -1),
        l.quantity,
        l.unit_price,
        l.quantity * l.unit_price
    FROM src.sales_order_line AS l
    INNER JOIN src.sales_order AS o
        ON o.order_id = l.order_id
    LEFT JOIN dw.dim_customer AS dc
        ON dc.customer_id = o.customer_id
    LEFT JOIN dw.dim_store AS ds
        ON ds.store_id = o.store_id
    LEFT JOIN dw.dim_product AS dp
        ON dp.product_id = l.product_id
    WHERE NOT EXISTS (
        SELECT 1
        FROM dw.fact_sales AS f
        WHERE
            f.order_id = l.order_id
            AND f.order_line_number = l.line_number
    );

    SET @rows_inserted = @@ROWCOUNT;
END;
GO

CREATE OR ALTER PROCEDURE etl.load_fact_sales_daily
    @rows_inserted INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    TRUNCATE TABLE dw.fact_sales_daily;

    INSERT INTO dw.fact_sales_daily
        (date_key, customer_key, store_key, order_count, quantity, sales_amount)
    SELECT
        f.date_key,
        f.customer_key,
        f.store_key,
        COUNT(DISTINCT f.order_id),
        SUM(f.quantity),
        SUM(f.sales_amount)
    FROM dw.fact_sales AS f
    GROUP BY
        f.date_key,
        f.customer_key,
        f.store_key;

    SET @rows_inserted = @@ROWCOUNT;

    COMMIT TRANSACTION;
END;
GO
