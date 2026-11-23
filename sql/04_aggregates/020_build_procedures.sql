/*
    AlbaGame DW - aggregate builds
    ---------------------------------------------------------------------------
    Each procedure empties its tables and rebuilds them from dw.fact_sales inside
    one transaction, so readers see either the old aggregate or the new one.

    Only additive measures (quantity, amount) and min / max are stored. An
    average selling price is always amount / quantity at whatever grain the
    query asks for; a stored average could not be rolled up further.
*/
USE AlbaGameDW;
GO

-- Customer rolled up to city -------------------------------------------------
CREATE OR ALTER PROCEDURE agg.build_sales_by_city
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    TRUNCATE TABLE agg.fact_sales_by_city;

    /* tsqllint-disable delete-where */
    DELETE FROM agg.dim_city;
    /* tsqllint-enable delete-where */

    INSERT INTO agg.dim_city (city_id, city_name)
    SELECT DISTINCT
        c.city_id,
        c.city_name
    FROM dw.dim_customer AS c;

    INSERT INTO agg.fact_sales_by_city
        (date_key, city_id, store_key, product_key, quantity, sales_amount, min_unit_price, max_unit_price)
    SELECT
        f.date_key,
        c.city_id,
        f.store_key,
        f.product_key,
        SUM(f.quantity),
        SUM(f.sales_amount),
        MIN(f.unit_price),
        MAX(f.unit_price)
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_customer AS c
        ON c.customer_key = f.customer_key
    GROUP BY
        f.date_key,
        c.city_id,
        f.store_key,
        f.product_key;

    COMMIT TRANSACTION;
END;
GO

-- Product rolled up along both hierarchies -----------------------------------
CREATE OR ALTER PROCEDURE agg.build_sales_by_category_supplier
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    TRUNCATE TABLE agg.fact_sales_by_category_supplier;

    /* tsqllint-disable delete-where */
    DELETE FROM agg.dim_category;
    DELETE FROM agg.dim_supplier;
    /* tsqllint-enable delete-where */

    INSERT INTO agg.dim_category (category_id, category_name, department)
    SELECT DISTINCT
        p.category_id,
        p.category_name,
        p.department
    FROM dw.dim_product AS p;

    INSERT INTO agg.dim_supplier (supplier_id, supplier_name, brand, supplier_country)
    SELECT DISTINCT
        p.supplier_id,
        p.supplier_name,
        p.brand,
        p.supplier_country
    FROM dw.dim_product AS p;

    INSERT INTO agg.fact_sales_by_category_supplier
        (
            date_key, customer_key, store_key, category_id, supplier_id,
            quantity, sales_amount, min_unit_price, max_unit_price
        )
    SELECT
        f.date_key,
        f.customer_key,
        f.store_key,
        p.category_id,
        p.supplier_id,
        SUM(f.quantity),
        SUM(f.sales_amount),
        MIN(f.unit_price),
        MAX(f.unit_price)
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_product AS p
        ON p.product_key = f.product_key
    GROUP BY
        f.date_key,
        f.customer_key,
        f.store_key,
        p.category_id,
        p.supplier_id;

    COMMIT TRANSACTION;
END;
GO

-- Date dimension removed -----------------------------------------------------
CREATE OR ALTER PROCEDURE agg.build_sales_lifetime
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    TRUNCATE TABLE agg.fact_sales_lifetime;

    INSERT INTO agg.fact_sales_lifetime
        (customer_key, store_key, product_key, first_date_key, last_date_key, order_count, quantity, sales_amount)
    SELECT
        f.customer_key,
        f.store_key,
        f.product_key,
        MIN(f.date_key),
        MAX(f.date_key),
        COUNT(DISTINCT f.order_id),
        SUM(f.quantity),
        SUM(f.sales_amount)
    FROM dw.fact_sales AS f
    GROUP BY
        f.customer_key,
        f.store_key,
        f.product_key;

    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE agg.build_all
AS
BEGIN
    SET NOCOUNT ON;

    EXEC agg.build_sales_by_city;
    EXEC agg.build_sales_by_category_supplier;
    EXEC agg.build_sales_lifetime;
END;
GO
