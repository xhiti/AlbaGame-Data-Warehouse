/*
    AlbaGame DW - sample analytical queries
    ---------------------------------------------------------------------------
    The questions the warehouse was built to answer. Each query runs against the
    star schema as loaded by the build; none of them changes any data.

      1. How is revenue developing month by month?
      2. How does each store contribute, quarter by quarter?
      3. Which products lead each department?
      4. What is the department and category mix, with subtotals?
      5. How do suppliers perform, and how deep are their discounts?
      6. Who are the most valuable customers?
      7. How much do the suspect prices distort reported revenue?
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

-- 1. Monthly revenue, change against the previous month, year-to-date total ---
WITH monthly AS (
    SELECT
        d.year_number,
        d.year_month,
        COUNT(DISTINCT f.order_id) AS orders,
        SUM(f.quantity) AS units,
        SUM(f.sales_amount) AS revenue
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_date AS d
        ON d.date_key = f.date_key
    GROUP BY
        d.year_number,
        d.year_month
)

SELECT
    m.year_month,
    m.orders,
    m.units,
    m.revenue,
    m.revenue - LAG(m.revenue) OVER (ORDER BY m.year_month) AS change_on_previous_month,
    CAST(
        100.0 * (m.revenue - LAG(m.revenue) OVER (ORDER BY m.year_month))
        / NULLIF(LAG(m.revenue) OVER (ORDER BY m.year_month), 0)
        AS DECIMAL(7, 1)
    ) AS change_pct,
    SUM(m.revenue) OVER (
        PARTITION BY m.year_number
        ORDER BY m.year_month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS revenue_year_to_date
FROM monthly AS m
ORDER BY m.year_month;
GO

-- 2. Revenue by store and quarter, with each store's share of the quarter -----
SELECT
    d.year_number,
    d.quarter_number,
    s.store_name,
    s.branch_type,
    SUM(f.sales_amount) AS revenue,
    CAST(
        100.0 * SUM(f.sales_amount)
        / SUM(SUM(f.sales_amount)) OVER (PARTITION BY d.year_number, d.quarter_number)
        AS DECIMAL(5, 1)
    ) AS share_of_quarter_pct
FROM dw.fact_sales AS f
INNER JOIN dw.dim_date AS d
    ON d.date_key = f.date_key
INNER JOIN dw.dim_store AS s
    ON s.store_key = f.store_key
GROUP BY
    d.year_number,
    d.quarter_number,
    s.store_name,
    s.branch_type
ORDER BY
    d.year_number,
    d.quarter_number,
    revenue DESC;
GO

-- 3. Top three products by revenue in each department -------------------------
WITH product_sales AS (
    SELECT
        p.department,
        p.category_name,
        p.product_name,
        SUM(f.quantity) AS units,
        SUM(f.sales_amount) AS revenue
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_product AS p
        ON p.product_key = f.product_key
    GROUP BY
        p.department,
        p.category_name,
        p.product_name
),

ranked AS (
    SELECT
        ps.department,
        ps.category_name,
        ps.product_name,
        ps.units,
        ps.revenue,
        RANK() OVER (PARTITION BY ps.department ORDER BY ps.revenue DESC) AS rank_in_department
    FROM product_sales AS ps
)

SELECT
    r.department,
    r.rank_in_department,
    r.product_name,
    r.category_name,
    r.units,
    r.revenue
FROM ranked AS r
WHERE r.rank_in_department <= 3
ORDER BY
    r.department,
    r.rank_in_department;
GO

-- 4. Department and category mix with subtotals and a grand total -------------
SELECT
    CASE WHEN GROUPING(p.department) = 1 THEN N'All departments' ELSE p.department END AS department,
    CASE WHEN GROUPING(p.category_name) = 1 THEN N'All categories' ELSE p.category_name END AS category_name,
    SUM(f.quantity) AS units,
    SUM(f.sales_amount) AS revenue
FROM dw.fact_sales AS f
INNER JOIN dw.dim_product AS p
    ON p.product_key = f.product_key
GROUP BY ROLLUP (p.department, p.category_name)
ORDER BY
    GROUPING(p.department),
    p.department,
    GROUPING(p.category_name),
    revenue DESC;
GO

-- 5. Supplier performance: volume, realised price and discount depth ----------
SELECT
    p.supplier_country,
    p.supplier_name,
    COUNT(DISTINCT p.product_key) AS products_sold,
    SUM(f.quantity) AS units,
    SUM(f.sales_amount) AS revenue,
    CAST(SUM(f.sales_amount) / NULLIF(SUM(f.quantity), 0) AS DECIMAL(10, 2)) AS avg_selling_price,
    CAST(
        100.0 * (1 - SUM(f.sales_amount) / NULLIF(SUM(f.quantity * p.list_price), 0))
        AS DECIMAL(6, 1)
    ) AS avg_discount_pct
FROM dw.fact_sales AS f
INNER JOIN dw.dim_product AS p
    ON p.product_key = f.product_key
GROUP BY
    p.supplier_country,
    p.supplier_name
ORDER BY revenue DESC;
GO

-- 6. Ten most valuable customers ----------------------------------------------
WITH customer_sales AS (
    SELECT
        c.customer_key,
        c.full_name,
        c.city_name,
        COUNT(DISTINCT f.order_id) AS orders,
        SUM(f.sales_amount) AS revenue,
        MAX(d.full_date) AS last_order_date
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_customer AS c
        ON c.customer_key = f.customer_key
    INNER JOIN dw.dim_date AS d
        ON d.date_key = f.date_key
    GROUP BY
        c.customer_key,
        c.full_name,
        c.city_name
)

SELECT TOP (10)
    cs.full_name,
    cs.city_name,
    cs.orders,
    cs.revenue,
    CAST(cs.revenue / cs.orders AS DECIMAL(10, 2)) AS avg_order_value,
    cs.last_order_date,
    NTILE(4) OVER (ORDER BY cs.revenue DESC) AS revenue_quartile
FROM customer_sales AS cs
ORDER BY cs.revenue DESC;
GO

-- 7. Effect of the suspect prices on reported revenue -------------------------
-- A line counts as suspect when one of the three deterministic checks flags it.
WITH suspect AS (
    SELECT DISTINCT
        q.order_id,
        q.order_line_number
    FROM dq.finding AS q
    WHERE q.check_name IN ('range', 'peer', 'spike')
)

SELECT
    COUNT(*) AS order_lines,
    COUNT(s.order_id) AS suspect_lines,
    SUM(f.sales_amount) AS reported_revenue,
    SUM(CASE WHEN s.order_id IS NULL THEN f.sales_amount ELSE 0 END) AS revenue_without_suspect_lines
FROM dw.fact_sales AS f
LEFT JOIN suspect AS s
    ON
        s.order_id = f.order_id
        AND s.order_line_number = f.order_line_number;
GO
