/*
    AlbaGame DW - build the aggregates
    ---------------------------------------------------------------------------
    Builds all three aggregates and prints how far each one compresses the
    atomic fact table.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

EXEC agg.build_all;
GO

SELECT
    t.table_name,
    t.row_count
FROM (
    SELECT
        1 AS sort_order,
        'dw.fact_sales' AS table_name,
        COUNT(*) AS row_count
    FROM dw.fact_sales
    UNION ALL
    SELECT
        2,
        'dw.fact_sales_daily',
        COUNT(*)
    FROM dw.fact_sales_daily
    UNION ALL
    SELECT
        3,
        'agg.fact_sales_by_city',
        COUNT(*)
    FROM agg.fact_sales_by_city
    UNION ALL
    SELECT
        4,
        'agg.fact_sales_by_category_supplier',
        COUNT(*)
    FROM agg.fact_sales_by_category_supplier
    UNION ALL
    SELECT
        5,
        'agg.fact_sales_lifetime',
        COUNT(*)
    FROM agg.fact_sales_lifetime
) AS t
ORDER BY t.sort_order;
GO
