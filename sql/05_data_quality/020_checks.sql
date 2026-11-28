/*
    AlbaGame DW - data-quality checks
    ---------------------------------------------------------------------------
    Four checks over the selling-price series, all set-based:

      check_range       is the price inside fixed business limits?
      check_peer        is it in line with what the same product sold for,
                        across all stores, in the same month?
      check_spike       does it jump away from both of its neighbours in the
                        same product x store series while they agree with each
                        other? If so, suggest their mean as a replacement.
      check_dispersion  is it outside the 95 % prediction interval implied by
                        the previous @window prices of the same series?

    Thresholds are parameters; the defaults are the ones used in the original
    coursework (0 to 1000, 30 %, window of 30).
*/
USE AlbaGameDW;
GO

-- Series under test ----------------------------------------------------------
CREATE OR ALTER PROCEDURE dq.build_price_observations
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    TRUNCATE TABLE dq.finding;
    TRUNCATE TABLE dq.price_observation;

    INSERT INTO dq.price_observation
        (product_key, store_key, date_key, order_id, order_line_number, unit_price, sequence_number)
    SELECT
        f.product_key,
        f.store_key,
        f.date_key,
        f.order_id,
        f.order_line_number,
        f.unit_price,
        ROW_NUMBER() OVER (
            PARTITION BY f.product_key, f.store_key
            ORDER BY f.date_key, f.order_id, f.order_line_number
        )
    FROM dw.fact_sales AS f;

    COMMIT TRANSACTION;
END;
GO

-- 1. Range -------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dq.check_range
    @min_price DECIMAL(10, 2) = 0.01,
    @max_price DECIMAL(10, 2) = 1000.00
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dq.finding
        (check_name, observation_id, order_id, order_line_number, observed_value, lower_bound, upper_bound)
    SELECT
        'range',
        o.observation_id,
        o.order_id,
        o.order_line_number,
        o.unit_price,
        @min_price,
        @max_price
    FROM dq.price_observation AS o
    WHERE
        o.unit_price < @min_price
        OR o.unit_price > @max_price;
END;
GO

-- 2. Peer consistency --------------------------------------------------------
-- The reference is the median, not the mean: one wild value must not be able to
-- drag the reference towards itself and make its honest peers look wrong.
CREATE OR ALTER PROCEDURE dq.check_peer
    @tolerance DECIMAL(5, 4) = 0.30,
    @min_peers INT = 5
AS
BEGIN
    SET NOCOUNT ON;

    WITH peers AS (
        SELECT
            o.observation_id,
            o.order_id,
            o.order_line_number,
            o.unit_price,
            PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY o.unit_price)
                OVER (PARTITION BY o.product_key, o.date_key / 100) AS peer_median,
            COUNT(*) OVER (PARTITION BY o.product_key, o.date_key / 100) AS peer_count
        FROM dq.price_observation AS o
    )

    INSERT INTO dq.finding
        (
            check_name, observation_id, order_id, order_line_number, observed_value,
            reference_value, lower_bound, upper_bound
        )
    SELECT
        'peer',
        p.observation_id,
        p.order_id,
        p.order_line_number,
        p.unit_price,
        p.peer_median,
        p.peer_median * (1 - @tolerance),
        p.peer_median * (1 + @tolerance)
    FROM peers AS p
    WHERE
        p.peer_count >= @min_peers
        AND ABS(p.unit_price - p.peer_median) > @tolerance * p.peer_median;
END;
GO

-- 3. Spike -------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dq.check_spike
    @tolerance DECIMAL(5, 4) = 0.30
AS
BEGIN
    SET NOCOUNT ON;

    WITH neighbours AS (
        SELECT
            o.observation_id,
            o.order_id,
            o.order_line_number,
            o.unit_price,
            LAG(o.unit_price) OVER (
                PARTITION BY o.product_key, o.store_key
                ORDER BY o.sequence_number
            ) AS previous_price,
            LEAD(o.unit_price) OVER (
                PARTITION BY o.product_key, o.store_key
                ORDER BY o.sequence_number
            ) AS next_price
        FROM dq.price_observation AS o
    )

    INSERT INTO dq.finding
        (
            check_name, observation_id, order_id, order_line_number, observed_value,
            reference_value, suggested_value
        )
    SELECT
        'spike',
        n.observation_id,
        n.order_id,
        n.order_line_number,
        n.unit_price,
        (n.previous_price + n.next_price) / 2,
        CAST(ROUND((n.previous_price + n.next_price) / 2, 2) AS DECIMAL(10, 2))
    FROM neighbours AS n
    WHERE
        ABS(n.unit_price - n.previous_price) > @tolerance * n.previous_price
        AND ABS(n.unit_price - n.next_price) > @tolerance * n.next_price
        AND ABS(n.previous_price - n.next_price) <= @tolerance * n.previous_price;
END;
GO

-- 4. Dispersion --------------------------------------------------------------
-- A price is suspect when |x - mean| > t * s * sqrt(1 + 1/n), where mean and s
-- are the mean and sample standard deviation of the previous n = @window prices
-- in the same series, and t is the two-sided 95 % Student-t value for n - 1
-- degrees of freedom (2.045 for n = 30).
--
-- The window is joined by sequence number instead of using a ROWS BETWEEN
-- frame, because a window frame cannot be sized by a parameter.
CREATE OR ALTER PROCEDURE dq.check_dispersion
    @window  INT = 30,
    @t_value DECIMAL(6, 3) = 2.045
AS
BEGIN
    SET NOCOUNT ON;

    WITH history AS (
        SELECT
            o.observation_id,
            COUNT(*) AS sample_size,
            AVG(CAST(h.unit_price AS FLOAT(53))) AS mean_price,
            STDEV(h.unit_price) AS std_dev
        FROM dq.price_observation AS o
        INNER JOIN dq.price_observation AS h
            ON
                h.product_key = o.product_key
                AND h.store_key = o.store_key
                AND h.sequence_number BETWEEN o.sequence_number - @window AND o.sequence_number - 1
        GROUP BY o.observation_id
        HAVING COUNT(*) = @window
    ),

    limits AS (
        SELECT
            hst.observation_id,
            hst.mean_price,
            @t_value * hst.std_dev * SQRT(1.0 + 1.0 / hst.sample_size) AS half_width
        FROM history AS hst
    )

    INSERT INTO dq.finding
        (
            check_name, observation_id, order_id, order_line_number, observed_value,
            reference_value, lower_bound, upper_bound
        )
    SELECT
        'dispersion',
        o.observation_id,
        o.order_id,
        o.order_line_number,
        o.unit_price,
        lim.mean_price,
        lim.mean_price - lim.half_width,
        lim.mean_price + lim.half_width
    FROM limits AS lim
    INNER JOIN dq.price_observation AS o
        ON o.observation_id = lim.observation_id
    WHERE ABS(o.unit_price - lim.mean_price) > lim.half_width;
END;
GO

-- Run everything -------------------------------------------------------------
CREATE OR ALTER PROCEDURE dq.run_all
AS
BEGIN
    SET NOCOUNT ON;

    EXEC dq.build_price_observations;
    EXEC dq.check_range;
    EXEC dq.check_peer;
    EXEC dq.check_spike;
    EXEC dq.check_dispersion;
END;
GO
