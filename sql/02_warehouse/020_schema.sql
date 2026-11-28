/*
    AlbaGame DW - schemas, source synonyms, dimensions and facts
    ---------------------------------------------------------------------------
    Star schema (Kimball style):

        dim_date ----+
        dim_customer-+--> fact_sales        grain: one row per order line
        dim_store ---+--> fact_sales_daily  grain: customer x store x day
        dim_product -+

    Conventions
      * <dimension>_key is a warehouse surrogate key; <entity>_id is the
        business key carried over from the source system.
      * Every dimension has an "Unknown" member with key -1, so a fact row never
        needs a NULL foreign key.
      * Facts store additive measures only. Averages are derived at query time.
*/
USE AlbaGameDW;
GO

-- Schemas --------------------------------------------------------------------
CREATE SCHEMA src AUTHORIZATION dbo;    -- synonyms pointing at the source system
GO
CREATE SCHEMA dw AUTHORIZATION dbo;     -- dimensions, facts and reporting views
GO
CREATE SCHEMA etl AUTHORIZATION dbo;    -- load procedures and the run log
GO
CREATE SCHEMA agg AUTHORIZATION dbo;    -- aggregate facts and shrunken dimensions
GO
CREATE SCHEMA dq AUTHORIZATION dbo;     -- data-quality observations and findings
GO

-- Source synonyms --------------------------------------------------------------
-- The ETL only ever refers to src.<table>. Pointing the warehouse at another
-- source database means re-creating these ten synonyms and nothing else.
CREATE SYNONYM src.country FOR AlbaGameOLTP.dbo.country;
CREATE SYNONYM src.city FOR AlbaGameOLTP.dbo.city;
CREATE SYNONYM src.branch FOR AlbaGameOLTP.dbo.branch;
CREATE SYNONYM src.store FOR AlbaGameOLTP.dbo.store;
CREATE SYNONYM src.category FOR AlbaGameOLTP.dbo.category;
CREATE SYNONYM src.supplier FOR AlbaGameOLTP.dbo.supplier;
CREATE SYNONYM src.product FOR AlbaGameOLTP.dbo.product;
CREATE SYNONYM src.customer FOR AlbaGameOLTP.dbo.customer;
CREATE SYNONYM src.sales_order FOR AlbaGameOLTP.dbo.sales_order;
CREATE SYNONYM src.sales_order_line FOR AlbaGameOLTP.dbo.sales_order_line;
GO

-- dim_date -------------------------------------------------------------------
-- Hierarchy: year > quarter > month > day. The key is the date as YYYYMMDD.
CREATE TABLE dw.dim_date
(
    date_key       INT         NOT NULL,
    full_date      DATE        NOT NULL,
    day_of_month   TINYINT     NOT NULL,
    day_of_week    TINYINT     NOT NULL,   -- ISO: 1 = Monday ... 7 = Sunday
    day_name       VARCHAR(9)  NOT NULL,
    is_weekend     BIT         NOT NULL,
    iso_week       TINYINT     NOT NULL,
    month_number   TINYINT     NOT NULL,
    month_name     VARCHAR(9)  NOT NULL,
    quarter_number TINYINT     NOT NULL,
    year_number    SMALLINT    NOT NULL,
    year_month     CHAR(7)     NOT NULL,   -- YYYY-MM
    CONSTRAINT pk_dim_date PRIMARY KEY CLUSTERED (date_key),
    CONSTRAINT uq_dim_date_full_date UNIQUE (full_date)
);
GO

-- dim_customer ---------------------------------------------------------------
-- Hierarchy: city > customer. Slowly changing dimension, type 1 (overwrite).
CREATE TABLE dw.dim_customer
(
    customer_key  INT IDENTITY(1, 1) NOT NULL,
    customer_id   INT                NOT NULL,
    first_name    NVARCHAR(50)       NOT NULL,
    last_name     NVARCHAR(50)       NOT NULL,
    full_name     NVARCHAR(101)      NOT NULL,
    email         NVARCHAR(100)      NULL,
    phone         VARCHAR(20)        NULL,
    address       NVARCHAR(150)      NULL,
    postal_code   VARCHAR(10)        NULL,
    city_id       INT                NOT NULL,
    city_name     NVARCHAR(50)       NOT NULL,
    registered_on DATE               NULL,
    inserted_at   DATETIME2(3)       NOT NULL CONSTRAINT df_dim_customer_inserted_at DEFAULT (SYSUTCDATETIME()),
    updated_at    DATETIME2(3)       NOT NULL CONSTRAINT df_dim_customer_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_dim_customer PRIMARY KEY CLUSTERED (customer_key),
    CONSTRAINT uq_dim_customer_customer_id UNIQUE (customer_id)
);
GO

-- dim_store ------------------------------------------------------------------
-- Hierarchy: branch > store. Type 1.
CREATE TABLE dw.dim_store
(
    store_key   INT IDENTITY(1, 1) NOT NULL,
    store_id    INT                NOT NULL,
    store_name  NVARCHAR(100)      NOT NULL,
    address     NVARCHAR(150)      NULL,
    phone       VARCHAR(20)        NULL,
    branch_id   INT                NOT NULL,
    branch_name NVARCHAR(100)      NOT NULL,
    branch_type VARCHAR(20)        NOT NULL,
    inserted_at DATETIME2(3)       NOT NULL CONSTRAINT df_dim_store_inserted_at DEFAULT (SYSUTCDATETIME()),
    updated_at  DATETIME2(3)       NOT NULL CONSTRAINT df_dim_store_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_dim_store PRIMARY KEY CLUSTERED (store_key),
    CONSTRAINT uq_dim_store_store_id UNIQUE (store_id)
);
GO

-- dim_product ----------------------------------------------------------------
-- Two hierarchies: department > category > product
--                  supplier country > supplier > product. Type 1.
CREATE TABLE dw.dim_product
(
    product_key      INT IDENTITY(1, 1) NOT NULL,
    product_id       INT                NOT NULL,
    product_name     NVARCHAR(100)      NOT NULL,
    description      NVARCHAR(200)      NULL,
    list_price       DECIMAL(10, 2)     NOT NULL,
    is_active        BIT                NOT NULL,
    category_id      INT                NOT NULL,
    category_name    NVARCHAR(50)       NOT NULL,
    department       NVARCHAR(50)       NOT NULL,
    supplier_id      INT                NOT NULL,
    supplier_name    NVARCHAR(100)      NOT NULL,
    brand            NVARCHAR(50)       NOT NULL,
    supplier_country NVARCHAR(100)      NOT NULL,
    inserted_at      DATETIME2(3)       NOT NULL CONSTRAINT df_dim_product_inserted_at DEFAULT (SYSUTCDATETIME()),
    updated_at       DATETIME2(3)       NOT NULL CONSTRAINT df_dim_product_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_dim_product PRIMARY KEY CLUSTERED (product_key),
    CONSTRAINT uq_dim_product_product_id UNIQUE (product_id)
);
GO

-- Unknown members ------------------------------------------------------------
SET IDENTITY_INSERT dw.dim_customer ON;

INSERT INTO dw.dim_customer (customer_key, customer_id, first_name, last_name, full_name, city_id, city_name)
VALUES (-1, -1, N'Unknown', N'Unknown', N'Unknown', -1, N'Unknown');

SET IDENTITY_INSERT dw.dim_customer OFF;
GO

SET IDENTITY_INSERT dw.dim_store ON;

INSERT INTO dw.dim_store (store_key, store_id, store_name, branch_id, branch_name, branch_type)
VALUES (-1, -1, N'Unknown', -1, N'Unknown', 'Unknown');

SET IDENTITY_INSERT dw.dim_store OFF;
GO

SET IDENTITY_INSERT dw.dim_product ON;

INSERT INTO dw.dim_product
    (
        product_key, product_id, product_name, list_price, is_active,
        category_id, category_name, department,
        supplier_id, supplier_name, brand, supplier_country
    )
VALUES (-1, -1, N'Unknown', 0, 0, -1, N'Unknown', N'Unknown', -1, N'Unknown', N'Unknown', N'Unknown');

SET IDENTITY_INSERT dw.dim_product OFF;
GO

-- fact_sales -----------------------------------------------------------------
-- Atomic grain: one row per order line. order_id and order_line_number are
-- degenerate dimensions and double as the natural key that keeps loads
-- idempotent.
CREATE TABLE dw.fact_sales
(
    order_id          INT            NOT NULL,
    order_line_number SMALLINT       NOT NULL,
    date_key          INT            NOT NULL,
    customer_key      INT            NOT NULL,
    store_key         INT            NOT NULL,
    product_key       INT            NOT NULL,
    quantity          INT            NOT NULL,
    unit_price        DECIMAL(10, 2) NOT NULL,
    sales_amount      DECIMAL(12, 2) NOT NULL,
    loaded_at         DATETIME2(3)   NOT NULL CONSTRAINT df_fact_sales_loaded_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_fact_sales PRIMARY KEY CLUSTERED (order_id, order_line_number),
    CONSTRAINT fk_fact_sales_date FOREIGN KEY (date_key) REFERENCES dw.dim_date (date_key),
    CONSTRAINT fk_fact_sales_customer FOREIGN KEY (customer_key) REFERENCES dw.dim_customer (customer_key),
    CONSTRAINT fk_fact_sales_store FOREIGN KEY (store_key) REFERENCES dw.dim_store (store_key),
    CONSTRAINT fk_fact_sales_product FOREIGN KEY (product_key) REFERENCES dw.dim_product (product_key)
);
GO

CREATE NONCLUSTERED INDEX ix_fact_sales_date ON dw.fact_sales (date_key) INCLUDE (quantity, sales_amount);
CREATE NONCLUSTERED INDEX ix_fact_sales_customer ON dw.fact_sales (customer_key);
CREATE NONCLUSTERED INDEX ix_fact_sales_store ON dw.fact_sales (store_key);
CREATE NONCLUSTERED INDEX ix_fact_sales_product ON dw.fact_sales (product_key);
GO

-- fact_sales_daily -----------------------------------------------------------
-- Aggregate grain: customer x store x day. Rebuilt from fact_sales.
CREATE TABLE dw.fact_sales_daily
(
    date_key     INT            NOT NULL,
    customer_key INT            NOT NULL,
    store_key    INT            NOT NULL,
    order_count  INT            NOT NULL,
    quantity     INT            NOT NULL,
    sales_amount DECIMAL(14, 2) NOT NULL,
    CONSTRAINT pk_fact_sales_daily PRIMARY KEY CLUSTERED (date_key, customer_key, store_key),
    CONSTRAINT fk_fact_sales_daily_date FOREIGN KEY (date_key) REFERENCES dw.dim_date (date_key),
    CONSTRAINT fk_fact_sales_daily_customer FOREIGN KEY (customer_key) REFERENCES dw.dim_customer (customer_key),
    CONSTRAINT fk_fact_sales_daily_store FOREIGN KEY (store_key) REFERENCES dw.dim_store (store_key)
);
GO
