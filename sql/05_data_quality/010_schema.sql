/*
    AlbaGame DW - data-quality tables
    ---------------------------------------------------------------------------
    price_observation  the series under test: every selling price in the fact
                       table, ordered within its product x store series
    finding            every value a check considered suspect, with the value it
                       was compared against and, where one exists, a suggested
                       replacement

    The checks only ever write to dq.finding. They never change fact data:
    whether to correct a price is a decision for whoever owns the source system.
    See docs/data-quality.md.
*/
USE AlbaGameDW;
GO

CREATE TABLE dq.price_observation
(
    observation_id    INT IDENTITY(1, 1) NOT NULL,
    product_key       INT                NOT NULL,
    store_key         INT                NOT NULL,
    date_key          INT                NOT NULL,
    order_id          INT                NOT NULL,
    order_line_number SMALLINT           NOT NULL,
    unit_price        DECIMAL(10, 2)     NOT NULL,
    sequence_number   INT                NOT NULL,   -- position within the product x store series
    CONSTRAINT pk_price_observation PRIMARY KEY CLUSTERED (observation_id),
    CONSTRAINT uq_price_observation_series UNIQUE (product_key, store_key, sequence_number),
    CONSTRAINT uq_price_observation_order_line UNIQUE (order_id, order_line_number)
);
GO

CREATE TABLE dq.finding
(
    finding_id        INT IDENTITY(1, 1) NOT NULL,
    check_name        VARCHAR(20)        NOT NULL,
    observation_id    INT                NOT NULL,
    order_id          INT                NOT NULL,
    order_line_number SMALLINT           NOT NULL,
    observed_value    DECIMAL(10, 2)     NOT NULL,
    reference_value   DECIMAL(12, 4)     NULL,
    lower_bound       DECIMAL(12, 4)     NULL,
    upper_bound       DECIMAL(12, 4)     NULL,
    suggested_value   DECIMAL(10, 2)     NULL,
    created_at        DATETIME2(3)       NOT NULL CONSTRAINT df_finding_created_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_finding PRIMARY KEY CLUSTERED (finding_id),
    CONSTRAINT uq_finding_check_observation UNIQUE (check_name, observation_id),
    CONSTRAINT ck_finding_check_name CHECK (check_name IN ('range', 'peer', 'spike', 'dispersion'))
);
GO

CREATE OR ALTER VIEW dq.v_finding
AS
SELECT
    f.finding_id,
    f.check_name,
    f.order_id,
    f.order_line_number,
    d.full_date AS order_date,
    s.store_name,
    p.product_name,
    p.list_price,
    f.observed_value,
    f.reference_value,
    f.lower_bound,
    f.upper_bound,
    f.suggested_value
FROM dq.finding AS f
INNER JOIN dq.price_observation AS o
    ON o.observation_id = f.observation_id
INNER JOIN dw.dim_date AS d
    ON d.date_key = o.date_key
INNER JOIN dw.dim_store AS s
    ON s.store_key = o.store_key
INNER JOIN dw.dim_product AS p
    ON p.product_key = o.product_key;
GO
