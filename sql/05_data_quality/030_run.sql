/*
    AlbaGame DW - run the data-quality checks
    ---------------------------------------------------------------------------
    Runs all four checks and prints the number of findings per check, followed
    by the prices that the three deterministic checks consider suspect.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

EXEC dq.run_all;
GO

SELECT
    f.check_name,
    COUNT(*) AS findings
FROM dq.finding AS f
GROUP BY f.check_name
ORDER BY f.check_name;
GO

SELECT
    v.check_name,
    v.order_id,
    v.order_date,
    v.store_name,
    v.product_name,
    v.list_price,
    v.observed_value,
    v.reference_value,
    v.suggested_value
FROM dq.v_finding AS v
WHERE v.check_name IN ('range', 'peer', 'spike')
ORDER BY
    v.check_name,
    v.order_id;
GO
