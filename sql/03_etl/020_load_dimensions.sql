/*
    AlbaGame DW - dimension loads
    ---------------------------------------------------------------------------
    Each dimension has
      * a transform view (etl.v_<entity>) that shapes source rows into the
        dimension's layout, and
      * a load procedure that applies it as a type 1 upsert: changed rows are
        overwritten, new rows are inserted, nothing is deleted.

    Change detection uses EXISTS (SELECT source EXCEPT SELECT target), which
    treats NULLs as equal and so needs no ISNULL() gymnastics.

    Every procedure is safe to run repeatedly.
*/
USE AlbaGameDW;
GO

-- dim_date -------------------------------------------------------------------
-- Day and month names are produced with CHOOSE() rather than DATENAME(), and the
-- weekday is derived from a day count rather than DATEPART(WEEKDAY), so the
-- result does not depend on the session's language or DATEFIRST setting.
CREATE OR ALTER PROCEDURE etl.load_dim_date
    @from_date     DATE = NULL,
    @to_date       DATE = NULL,
    @rows_inserted INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Default range: every whole calendar year touched by an order.
    IF @from_date IS NULL
        SET @from_date = (SELECT DATEFROMPARTS(YEAR(MIN(o.order_date)), 1, 1) FROM src.sales_order AS o);

    IF @to_date IS NULL
        SET @to_date = (SELECT DATEFROMPARTS(YEAR(MAX(o.order_date)), 12, 31) FROM src.sales_order AS o);

    SET @rows_inserted = 0;

    IF @from_date IS NULL OR @to_date IS NULL OR @from_date > @to_date
        RETURN;

    WITH digits AS (
        SELECT v.d
        FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS v (d)
    ),

    numbers AS (
        SELECT d1.d + 10 * d2.d + 100 * d3.d + 1000 * d4.d + 10000 * d5.d AS n
        FROM digits AS d1
        CROSS JOIN digits AS d2
        CROSS JOIN digits AS d3
        CROSS JOIN digits AS d4
        CROSS JOIN digits AS d5
    ),

    calendar AS (
        SELECT
            c.full_date,
            DATEDIFF(DAY, '19000101', c.full_date) % 7 + 1 AS day_of_week   -- 1900-01-01 was a Monday
        FROM (
            SELECT DATEADD(DAY, n.n, @from_date) AS full_date
            FROM numbers AS n
            WHERE n.n <= DATEDIFF(DAY, @from_date, @to_date)
        ) AS c
    )

    INSERT INTO dw.dim_date
        (
            date_key, full_date, day_of_month, day_of_week, day_name, is_weekend,
            iso_week, month_number, month_name, quarter_number, year_number, year_month
        )
    SELECT
        YEAR(c.full_date) * 10000 + MONTH(c.full_date) * 100 + DAY(c.full_date),
        c.full_date,
        DAY(c.full_date),
        c.day_of_week,
        CHOOSE(c.day_of_week, 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'),
        CASE WHEN c.day_of_week >= 6 THEN 1 ELSE 0 END,
        DATEPART(ISO_WEEK, c.full_date),
        MONTH(c.full_date),
        CHOOSE(
            MONTH(c.full_date),
            'January', 'February', 'March', 'April', 'May', 'June',
            'July', 'August', 'September', 'October', 'November', 'December'
        ),
        (MONTH(c.full_date) + 2) / 3,
        YEAR(c.full_date),
        CONVERT(CHAR(7), c.full_date, 126)
    FROM calendar AS c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dw.dim_date AS d
        WHERE d.full_date = c.full_date
    );

    SET @rows_inserted = @@ROWCOUNT;
END;
GO

-- dim_customer ---------------------------------------------------------------
CREATE OR ALTER VIEW etl.v_customer
AS
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    CAST(CONCAT(c.first_name, N' ', c.last_name) AS NVARCHAR(101)) AS full_name,
    c.email,
    c.phone,
    c.address,
    c.postal_code,
    c.city_id,
    ci.city_name,
    c.registered_on
FROM src.customer AS c
INNER JOIN src.city AS ci
    ON ci.city_id = c.city_id;
GO

CREATE OR ALTER PROCEDURE etl.load_dim_customer
    @rows_inserted INT = NULL OUTPUT,
    @rows_updated  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    UPDATE d
    SET
        d.first_name = s.first_name,
        d.last_name = s.last_name,
        d.full_name = s.full_name,
        d.email = s.email,
        d.phone = s.phone,
        d.address = s.address,
        d.postal_code = s.postal_code,
        d.city_id = s.city_id,
        d.city_name = s.city_name,
        d.registered_on = s.registered_on,
        d.updated_at = SYSUTCDATETIME()
    FROM dw.dim_customer AS d
    INNER JOIN etl.v_customer AS s
        ON s.customer_id = d.customer_id
    WHERE EXISTS (
        SELECT
            s.first_name, s.last_name, s.full_name, s.email, s.phone,
            s.address, s.postal_code, s.city_id, s.city_name, s.registered_on
        EXCEPT
        SELECT
            d.first_name, d.last_name, d.full_name, d.email, d.phone,
            d.address, d.postal_code, d.city_id, d.city_name, d.registered_on
    );

    SET @rows_updated = @@ROWCOUNT;

    INSERT INTO dw.dim_customer
        (
            customer_id, first_name, last_name, full_name, email, phone,
            address, postal_code, city_id, city_name, registered_on
        )
    SELECT
        s.customer_id, s.first_name, s.last_name, s.full_name, s.email, s.phone,
        s.address, s.postal_code, s.city_id, s.city_name, s.registered_on
    FROM etl.v_customer AS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM dw.dim_customer AS d
        WHERE d.customer_id = s.customer_id
    );

    SET @rows_inserted = @@ROWCOUNT;

    COMMIT TRANSACTION;
END;
GO

-- dim_store ------------------------------------------------------------------
CREATE OR ALTER VIEW etl.v_store
AS
SELECT
    s.store_id,
    s.store_name,
    s.address,
    s.phone,
    s.branch_id,
    b.branch_name,
    b.branch_type
FROM src.store AS s
INNER JOIN src.branch AS b
    ON b.branch_id = s.branch_id;
GO

CREATE OR ALTER PROCEDURE etl.load_dim_store
    @rows_inserted INT = NULL OUTPUT,
    @rows_updated  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    UPDATE d
    SET
        d.store_name = s.store_name,
        d.address = s.address,
        d.phone = s.phone,
        d.branch_id = s.branch_id,
        d.branch_name = s.branch_name,
        d.branch_type = s.branch_type,
        d.updated_at = SYSUTCDATETIME()
    FROM dw.dim_store AS d
    INNER JOIN etl.v_store AS s
        ON s.store_id = d.store_id
    WHERE EXISTS (
        SELECT s.store_name, s.address, s.phone, s.branch_id, s.branch_name, s.branch_type
        EXCEPT
        SELECT d.store_name, d.address, d.phone, d.branch_id, d.branch_name, d.branch_type
    );

    SET @rows_updated = @@ROWCOUNT;

    INSERT INTO dw.dim_store
        (store_id, store_name, address, phone, branch_id, branch_name, branch_type)
    SELECT
        s.store_id, s.store_name, s.address, s.phone, s.branch_id, s.branch_name, s.branch_type
    FROM etl.v_store AS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM dw.dim_store AS d
        WHERE d.store_id = s.store_id
    );

    SET @rows_inserted = @@ROWCOUNT;

    COMMIT TRANSACTION;
END;
GO

-- dim_product ----------------------------------------------------------------
CREATE OR ALTER VIEW etl.v_product
AS
SELECT
    p.product_id,
    p.product_name,
    p.description,
    p.list_price,
    p.is_active,
    p.category_id,
    c.category_name,
    c.department,
    p.supplier_id,
    s.supplier_name,
    s.brand,
    co.country_name AS supplier_country
FROM src.product AS p
INNER JOIN src.category AS c
    ON c.category_id = p.category_id
INNER JOIN src.supplier AS s
    ON s.supplier_id = p.supplier_id
INNER JOIN src.country AS co
    ON co.country_id = s.country_id;
GO

CREATE OR ALTER PROCEDURE etl.load_dim_product
    @rows_inserted INT = NULL OUTPUT,
    @rows_updated  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    UPDATE d
    SET
        d.product_name = s.product_name,
        d.description = s.description,
        d.list_price = s.list_price,
        d.is_active = s.is_active,
        d.category_id = s.category_id,
        d.category_name = s.category_name,
        d.department = s.department,
        d.supplier_id = s.supplier_id,
        d.supplier_name = s.supplier_name,
        d.brand = s.brand,
        d.supplier_country = s.supplier_country,
        d.updated_at = SYSUTCDATETIME()
    FROM dw.dim_product AS d
    INNER JOIN etl.v_product AS s
        ON s.product_id = d.product_id
    WHERE EXISTS (
        SELECT
            s.product_name, s.description, s.list_price, s.is_active, s.category_id, s.category_name,
            s.department, s.supplier_id, s.supplier_name, s.brand, s.supplier_country
        EXCEPT
        SELECT
            d.product_name, d.description, d.list_price, d.is_active, d.category_id, d.category_name,
            d.department, d.supplier_id, d.supplier_name, d.brand, d.supplier_country
    );

    SET @rows_updated = @@ROWCOUNT;

    INSERT INTO dw.dim_product
        (
            product_id, product_name, description, list_price, is_active, category_id, category_name,
            department, supplier_id, supplier_name, brand, supplier_country
        )
    SELECT
        s.product_id, s.product_name, s.description, s.list_price, s.is_active, s.category_id, s.category_name,
        s.department, s.supplier_id, s.supplier_name, s.brand, s.supplier_country
    FROM etl.v_product AS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM dw.dim_product AS d
        WHERE d.product_id = s.product_id
    );

    SET @rows_inserted = @@ROWCOUNT;

    COMMIT TRANSACTION;
END;
GO
