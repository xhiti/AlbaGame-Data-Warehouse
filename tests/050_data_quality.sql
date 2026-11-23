/*
    Tests - data-quality checks
    ---------------------------------------------------------------------------
    The seed plants four wrong prices (orders 6001 to 6004). The checks have to
    find all of them, and the three deterministic checks must flag nothing else.

        order  product               price     list     what went wrong
        6001   PlayStation 5        5080.00   508.00    decimal point misplaced
        6002   Razer keyboard          0.00   151.00    no price captured
        6003   Nintendo Switch        39.70   397.00    a factor of ten too low
        6004   Xbox controller       154.00    77.00    double the list price
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

PRINT N'Data quality';

DECLARE @expected DECIMAL(38, 4);
DECLARE @actual   DECIMAL(38, 4);

SELECT @expected = COUNT(*) FROM dw.fact_sales;
SELECT @actual = COUNT(*) FROM dq.price_observation;
EXEC test.assert_equal N'one observation per fact row', @expected, @actual;

SELECT @actual = COUNT(DISTINCT CONCAT(o.product_key, N'-', o.store_key)) FROM dq.price_observation AS o;
EXEC test.assert_equal N'116 series (29 products x 4 stores)', 116, @actual;

-- Range: only the two prices outside 0.01 - 1000.00
SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'range';
EXEC test.assert_equal N'range: two findings', 2, @actual;

SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'range' AND f.order_id IN (6001, 6002);
EXEC test.assert_equal N'range: they are orders 6001 and 6002', 2, @actual;

-- Peer consistency: all four, and nothing else
SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'peer';
EXEC test.assert_equal N'peer: four findings', 4, @actual;

SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'peer' AND f.order_id BETWEEN 6001 AND 6004;
EXEC test.assert_equal N'peer: they are the four planted errors', 4, @actual;

-- Spike: all four, nothing else, each with a sensible suggested replacement
SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'spike';
EXEC test.assert_equal N'spike: four findings', 4, @actual;

SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'spike' AND f.order_id BETWEEN 6001 AND 6004;
EXEC test.assert_equal N'spike: they are the four planted errors', 4, @actual;

SELECT @actual = COUNT(*)
FROM dq.v_finding AS v
WHERE
    v.check_name = 'spike'
    AND v.suggested_value BETWEEN v.list_price * 0.9 AND v.list_price;
EXEC test.assert_equal N'spike: every suggested price lies in the normal discount band', 4, @actual;

-- Dispersion: a 95 % interval also flags honest tail values, so only recall and
-- a ceiling on the alarm rate are asserted.
SELECT @actual = COUNT(*) FROM dq.finding AS f WHERE f.check_name = 'dispersion' AND f.order_id BETWEEN 6001 AND 6004;
EXEC test.assert_equal N'dispersion: all four planted errors are caught', 4, @actual;

SELECT @actual = CASE WHEN COUNT(*) * 50 < (SELECT COUNT(*) FROM dq.price_observation) THEN 1 ELSE 0 END
FROM dq.finding AS f
WHERE f.check_name = 'dispersion';
EXEC test.assert_equal N'dispersion: fewer than 2 % of prices are flagged', 1, @actual;

-- The checks report; they never touch the facts
SELECT @actual = COUNT(*) FROM dw.fact_sales AS f WHERE f.order_id = 6001 AND f.unit_price = 5080.00;
EXEC test.assert_equal N'fact data is left unchanged', 1, @actual;

-- Re-running replaces the findings instead of piling them up
SELECT @expected = COUNT(*) FROM dq.finding;
EXEC dq.run_all;
SELECT @actual = COUNT(*) FROM dq.finding;
EXEC test.assert_equal N're-running the checks gives the same findings', @expected, @actual;
GO
