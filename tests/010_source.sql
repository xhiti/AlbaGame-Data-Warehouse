/*
    Tests - source system
    ---------------------------------------------------------------------------
    The seed is deterministic, so its shape can be asserted exactly. If one of
    these fails, every downstream expectation is suspect.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

PRINT N'Source system';

DECLARE @actual DECIMAL(38, 4);

-- Reference data
SELECT @actual = COUNT(*) FROM src.country;
EXEC test.assert_equal N'10 countries', 10, @actual;

SELECT @actual = COUNT(*) FROM src.city;
EXEC test.assert_equal N'15 cities', 15, @actual;

SELECT @actual = COUNT(*) FROM src.branch;
EXEC test.assert_equal N'4 branches', 4, @actual;

SELECT @actual = COUNT(*) FROM src.store;
EXEC test.assert_equal N'4 stores', 4, @actual;

SELECT @actual = COUNT(*) FROM src.category;
EXEC test.assert_equal N'20 categories', 20, @actual;

SELECT @actual = COUNT(*) FROM src.supplier;
EXEC test.assert_equal N'17 suppliers', 17, @actual;

SELECT @actual = COUNT(*) FROM src.product;
EXEC test.assert_equal N'29 products', 29, @actual;

SELECT @actual = COUNT(*) FROM src.customer;
EXEC test.assert_equal N'25 customers', 25, @actual;

-- Non-ASCII text must survive the round trip through sqlcmd (ë is U+00EB).
SELECT @actual = COUNT(*)
FROM src.city AS c
WHERE
    c.city_name = N'Tiranë'
    AND LEN(c.city_name) = 6
    AND UNICODE(SUBSTRING(c.city_name, 6, 1)) = 235;
EXEC test.assert_equal N'Albanian characters are stored intact', 1, @actual;

-- Orders
SELECT @actual = COUNT(*) FROM src.sales_order;
EXEC test.assert_equal N'6,004 orders (6,000 generated + 4 planted errors)', 6004, @actual;

SELECT @actual = COUNT(*)
FROM src.sales_order AS o
WHERE o.order_date < '20200101' OR o.order_date > '20211231';
EXEC test.assert_equal N'every order falls in 2020-2021', 0, @actual;

SELECT @actual = COUNT(DISTINCT o.order_date) FROM src.sales_order AS o;
EXEC test.assert_equal N'there are orders on all 731 days', 731, @actual;

SELECT @actual = COUNT(*)
FROM src.sales_order AS o
WHERE (
    SELECT COUNT(*)
    FROM src.sales_order_line AS l
    WHERE l.order_id = o.order_id
) NOT BETWEEN 1 AND 3;
EXEC test.assert_equal N'every order has one to three lines', 0, @actual;

SELECT @actual = COUNT(*)
FROM (
    SELECT l.order_id
    FROM src.sales_order_line AS l
    GROUP BY
        l.order_id,
        l.product_id
    HAVING COUNT(*) > 1
) AS repeated;
EXEC test.assert_equal N'no product appears twice in one order', 0, @actual;

SELECT @actual = COUNT(*)
FROM src.sales_order_line AS l
INNER JOIN src.product AS p
    ON p.product_id = l.product_id
WHERE
    l.order_id <= 6000
    AND (l.unit_price > p.list_price OR l.unit_price < p.list_price * 0.9);
EXEC test.assert_equal N'generated prices sit within 10 % below list price', 0, @actual;

-- Fingerprint of the generated data: the generator must be reproducible.
SELECT @actual = COUNT(*) FROM src.sales_order_line;
EXEC test.assert_equal N'seed fingerprint: order lines', 11920, @actual;

SELECT @actual = SUM(l.quantity) FROM src.sales_order_line AS l;
EXEC test.assert_equal N'seed fingerprint: units', 23762, @actual;

SELECT @actual = SUM(l.quantity * l.unit_price) FROM src.sales_order_line AS l;
EXEC test.assert_equal N'seed fingerprint: amount', 2579219.78, @actual;

SELECT @actual = COUNT(*)
FROM AlbaGameOLTP.sys.objects AS o
WHERE o.name = N'seed_hash';
EXEC test.assert_equal N'the seeding helper function was dropped', 0, @actual;
GO
