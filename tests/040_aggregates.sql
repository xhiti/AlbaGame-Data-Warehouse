/*
    Tests - aggregates
    ---------------------------------------------------------------------------
    Rolling a fact up must not create or lose anything: every aggregate has to
    return the same units and the same amount as the atomic fact table.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

PRINT N'Aggregates';

DECLARE @expected_units  DECIMAL(38, 4);
DECLARE @expected_amount DECIMAL(38, 4);
DECLARE @expected        DECIMAL(38, 4);
DECLARE @actual          DECIMAL(38, 4);

SELECT
    @expected_units = SUM(f.quantity),
    @expected_amount = SUM(f.sales_amount)
FROM dw.fact_sales AS f;

-- Customer rolled up to city
SELECT @actual = SUM(a.quantity) FROM agg.fact_sales_by_city AS a;
EXEC test.assert_equal N'by city: units equal fact_sales', @expected_units, @actual;

SELECT @actual = SUM(a.sales_amount) FROM agg.fact_sales_by_city AS a;
EXEC test.assert_equal N'by city: amount equals fact_sales', @expected_amount, @actual;

SELECT @expected = COUNT(DISTINCT c.city_id) FROM dw.dim_customer AS c;
SELECT @actual = COUNT(*) FROM agg.dim_city;
EXEC test.assert_equal N'dim_city: one row per city found in dim_customer', @expected, @actual;

SELECT @actual = COUNT(*) FROM agg.fact_sales_by_city AS a WHERE a.min_unit_price > a.max_unit_price;
EXEC test.assert_equal N'by city: minimum price never exceeds maximum price', 0, @actual;

-- Product rolled up along both hierarchies
SELECT @actual = SUM(a.quantity) FROM agg.fact_sales_by_category_supplier AS a;
EXEC test.assert_equal N'by category and supplier: units equal fact_sales', @expected_units, @actual;

SELECT @actual = SUM(a.sales_amount) FROM agg.fact_sales_by_category_supplier AS a;
EXEC test.assert_equal N'by category and supplier: amount equals fact_sales', @expected_amount, @actual;

SELECT @expected = COUNT(DISTINCT p.category_id) FROM dw.dim_product AS p;
SELECT @actual = COUNT(*) FROM agg.dim_category;
EXEC test.assert_equal N'dim_category: one row per category found in dim_product', @expected, @actual;

SELECT @expected = COUNT(DISTINCT p.supplier_id) FROM dw.dim_product AS p;
SELECT @actual = COUNT(*) FROM agg.dim_supplier;
EXEC test.assert_equal N'dim_supplier: one row per supplier found in dim_product', @expected, @actual;

-- Date dimension removed
SELECT @actual = SUM(a.quantity) FROM agg.fact_sales_lifetime AS a;
EXEC test.assert_equal N'lifetime: units equal fact_sales', @expected_units, @actual;

SELECT @actual = SUM(a.sales_amount) FROM agg.fact_sales_lifetime AS a;
EXEC test.assert_equal N'lifetime: amount equals fact_sales', @expected_amount, @actual;

SELECT @actual = COUNT(*) FROM agg.fact_sales_lifetime AS a WHERE a.first_date_key > a.last_date_key;
EXEC test.assert_equal N'lifetime: first purchase never comes after the last', 0, @actual;

-- Rebuilding is repeatable
SELECT @expected = COUNT(*) FROM agg.fact_sales_by_city;
EXEC agg.build_all;
SELECT @actual = COUNT(*) FROM agg.fact_sales_by_city;
EXEC test.assert_equal N'rebuilding the aggregates gives the same result', @expected, @actual;
GO
