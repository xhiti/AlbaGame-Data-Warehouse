/*
    AlbaGame OLTP - transactions
    ---------------------------------------------------------------------------
    Generates two years of orders (2020-01-01 to 2021-12-31).

    The generator is deterministic: it uses an integer hash instead of RAND(),
    NEWID() or an external sample database, so every build produces exactly the
    same rows and the tests can make exact assertions.

    Four deliberate data-entry errors are appended at the end. They exist so the
    data-quality checks in sql/05_data_quality have something real to find.
*/
USE AlbaGameOLTP;
GO

SET NOCOUNT ON;
GO

-- Integer mixing hash (multiply / xor-shift rounds on a 31-bit state).
-- Returns a well-spread value in [0, 2^31) for a given (n, salt) pair.
CREATE OR ALTER FUNCTION dbo.seed_hash (@n BIGINT, @salt BIGINT)
RETURNS BIGINT
AS
BEGIN
    DECLARE @modulus BIGINT = 2147483648;
    DECLARE @x BIGINT = (@n * 1103515245 + @salt * 12345 + 1) % @modulus;

    SET @x = @x ^ (@x / 65536);
    SET @x = (@x * 1664525 + 1013904223) % @modulus;
    SET @x = @x ^ (@x / 8192);
    SET @x = (@x * 22695477 + 1) % @modulus;
    SET @x = @x ^ (@x / 32768);

    RETURN @x;
END;
GO

DECLARE @order_count    INT  = 6000;
DECLARE @first_day      DATE = '20200101';
DECLARE @day_count      INT  = 731;
DECLARE @customer_count INT  = (SELECT COUNT(*) FROM dbo.customer);
DECLARE @product_count  INT  = (SELECT COUNT(*) FROM dbo.product);

-- Orders: spread evenly over the period, weighted towards the two full outlets.
SET IDENTITY_INSERT dbo.sales_order ON;

WITH digits AS (
    SELECT v.d
    FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS v (d)
),

numbers AS (
    SELECT d1.d + 10 * d2.d + 100 * d3.d + 1000 * d4.d + 1 AS n
    FROM digits AS d1
    CROSS JOIN digits AS d2
    CROSS JOIN digits AS d3
    CROSS JOIN digits AS d4
)

INSERT INTO dbo.sales_order (order_id, customer_id, store_id, order_date)
SELECT
    n.n,
    1 + CAST(dbo.seed_hash(n.n, 1) % @customer_count AS INT),
    CASE
        WHEN dbo.seed_hash(n.n, 2) % 10 < 4 THEN 2   -- TEG, 40 %
        WHEN dbo.seed_hash(n.n, 2) % 10 < 7 THEN 3   -- Blloku, 30 %
        WHEN dbo.seed_hash(n.n, 2) % 10 < 9 THEN 1   -- Selvia, 20 %
        ELSE 4                                       -- Rruga e Kavajës, 10 %
    END,
    DATEADD(DAY, (n.n - 1) * @day_count / @order_count, @first_day)
FROM numbers AS n
WHERE n.n <= @order_count;

SET IDENTITY_INSERT dbo.sales_order OFF;

-- Order lines: one to three distinct products per order, one to three units each,
-- sold at list price less a discount of 0, 2.5, 5, 7.5 or 10 %.
INSERT INTO dbo.sales_order_line (order_id, line_number, product_id, quantity, unit_price)
SELECT
    o.order_id,
    l.line_number,
    p.product_id,
    1 + CAST(dbo.seed_hash(o.order_id * 4 + l.line_number, 5) % 3 AS INT),
    CAST(
        ROUND(p.list_price * (1 - 0.025 * (dbo.seed_hash(o.order_id * 4 + l.line_number, 6) % 5)), 2)
        AS DECIMAL(10, 2)
    )
FROM dbo.sales_order AS o
INNER JOIN (VALUES (1), (2), (3)) AS l (line_number)
    ON l.line_number <= 1 + dbo.seed_hash(o.order_id, 3) % 3
INNER JOIN dbo.product AS p
    ON p.product_id = 1 + CAST((dbo.seed_hash(o.order_id, 4) + (l.line_number - 1) * 7) % @product_count AS INT);

-- Deliberate data-entry errors (see the header comment).
SET IDENTITY_INSERT dbo.sales_order ON;

INSERT INTO dbo.sales_order (order_id, customer_id, store_id, order_date)
VALUES
    (6001, 3, 2, '20201120'),
    (6002, 8, 3, '20210210'),
    (6003, 14, 1, '20210322'),
    (6004, 21, 2, '20210805');

SET IDENTITY_INSERT dbo.sales_order OFF;

INSERT INTO dbo.sales_order_line (order_id, line_number, product_id, quantity, unit_price)
VALUES
    (6001, 1, 25, 1, 5080.00),  -- PlayStation 5 keyed with a misplaced decimal point (list 508.00)
    (6002, 1, 4, 1, 0.00),      -- keyboard sold with no price captured (list 151.00)
    (6003, 1, 1, 1, 39.70),     -- Switch console keyed a factor of ten too low (list 397.00)
    (6004, 1, 15, 2, 154.00);   -- controller charged at double its list price (list 77.00)
GO

-- The hash is only needed while seeding.
DROP FUNCTION dbo.seed_hash;
GO
