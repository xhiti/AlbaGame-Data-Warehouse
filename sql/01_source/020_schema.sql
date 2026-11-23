/*
    AlbaGame OLTP - schema
    ---------------------------------------------------------------------------
    Normalised operational model of a video-game and electronics retailer:

        country  <- supplier <- product -> category
        city     <- customer <- sales_order -> store -> branch
                                sales_order <- sales_order_line -> product

    Conventions: snake_case, singular table names, <table>_id surrogate keys,
    every constraint named (pk_, fk_, uq_, ck_, df_).
*/
USE AlbaGameOLTP;
GO

CREATE TABLE dbo.country
(
    country_id   INT IDENTITY(1, 1) NOT NULL,
    country_name NVARCHAR(100)      NOT NULL,
    CONSTRAINT pk_country PRIMARY KEY CLUSTERED (country_id),
    CONSTRAINT uq_country_name UNIQUE (country_name)
);
GO

CREATE TABLE dbo.city
(
    city_id   INT IDENTITY(1, 1) NOT NULL,
    city_name NVARCHAR(50)       NOT NULL,
    CONSTRAINT pk_city PRIMARY KEY CLUSTERED (city_id),
    CONSTRAINT uq_city_name UNIQUE (city_name)
);
GO

CREATE TABLE dbo.branch
(
    branch_id   INT IDENTITY(1, 1) NOT NULL,
    branch_name NVARCHAR(100)      NOT NULL,
    branch_type VARCHAR(20)        NOT NULL,
    CONSTRAINT pk_branch PRIMARY KEY CLUSTERED (branch_id),
    CONSTRAINT uq_branch_name UNIQUE (branch_name),
    CONSTRAINT ck_branch_type CHECK (branch_type IN ('Full outlet', 'Distributor'))
);
GO

CREATE TABLE dbo.store
(
    store_id   INT IDENTITY(1, 1) NOT NULL,
    branch_id  INT                NOT NULL,
    store_name NVARCHAR(100)      NOT NULL,
    address    NVARCHAR(150)      NULL,
    phone      VARCHAR(20)        NULL,
    CONSTRAINT pk_store PRIMARY KEY CLUSTERED (store_id),
    CONSTRAINT uq_store_name UNIQUE (store_name),
    CONSTRAINT fk_store_branch FOREIGN KEY (branch_id) REFERENCES dbo.branch (branch_id)
);
GO

CREATE TABLE dbo.category
(
    category_id   INT IDENTITY(1, 1) NOT NULL,
    category_name NVARCHAR(50)       NOT NULL,
    department    NVARCHAR(50)       NOT NULL,
    CONSTRAINT pk_category PRIMARY KEY CLUSTERED (category_id),
    CONSTRAINT uq_category_name UNIQUE (category_name)
);
GO

CREATE TABLE dbo.supplier
(
    supplier_id   INT IDENTITY(1, 1) NOT NULL,
    supplier_name NVARCHAR(100)      NOT NULL,
    brand         NVARCHAR(50)       NOT NULL,
    country_id    INT                NOT NULL,
    CONSTRAINT pk_supplier PRIMARY KEY CLUSTERED (supplier_id),
    CONSTRAINT uq_supplier_name UNIQUE (supplier_name),
    CONSTRAINT fk_supplier_country FOREIGN KEY (country_id) REFERENCES dbo.country (country_id)
);
GO

CREATE TABLE dbo.product
(
    product_id     INT IDENTITY(1, 1) NOT NULL,
    product_name   NVARCHAR(100)      NOT NULL,
    description    NVARCHAR(200)      NULL,
    category_id    INT                NOT NULL,
    supplier_id    INT                NOT NULL,
    list_price     DECIMAL(10, 2)     NOT NULL,
    stock_quantity INT                NOT NULL CONSTRAINT df_product_stock_quantity DEFAULT (0),
    is_active      BIT                NOT NULL CONSTRAINT df_product_is_active DEFAULT (1),
    listed_on      DATE               NOT NULL,
    CONSTRAINT pk_product PRIMARY KEY CLUSTERED (product_id),
    CONSTRAINT uq_product_name UNIQUE (product_name),
    CONSTRAINT fk_product_category FOREIGN KEY (category_id) REFERENCES dbo.category (category_id),
    CONSTRAINT fk_product_supplier FOREIGN KEY (supplier_id) REFERENCES dbo.supplier (supplier_id),
    CONSTRAINT ck_product_list_price CHECK (list_price >= 0),
    CONSTRAINT ck_product_stock_quantity CHECK (stock_quantity >= 0)
);
GO

CREATE TABLE dbo.customer
(
    customer_id   INT IDENTITY(1, 1) NOT NULL,
    first_name    NVARCHAR(50)       NOT NULL,
    last_name     NVARCHAR(50)       NOT NULL,
    email         NVARCHAR(100)      NOT NULL,
    phone         VARCHAR(20)        NULL,
    address       NVARCHAR(150)      NULL,
    postal_code   VARCHAR(10)        NULL,
    city_id       INT                NOT NULL,
    registered_on DATE               NOT NULL,
    CONSTRAINT pk_customer PRIMARY KEY CLUSTERED (customer_id),
    CONSTRAINT uq_customer_email UNIQUE (email),
    CONSTRAINT fk_customer_city FOREIGN KEY (city_id) REFERENCES dbo.city (city_id)
);
GO

CREATE TABLE dbo.sales_order
(
    order_id    INT IDENTITY(1, 1) NOT NULL,
    customer_id INT                NOT NULL,
    store_id    INT                NOT NULL,
    order_date  DATE               NOT NULL,
    CONSTRAINT pk_sales_order PRIMARY KEY CLUSTERED (order_id),
    CONSTRAINT fk_sales_order_customer FOREIGN KEY (customer_id) REFERENCES dbo.customer (customer_id),
    CONSTRAINT fk_sales_order_store FOREIGN KEY (store_id) REFERENCES dbo.store (store_id)
);
GO

CREATE TABLE dbo.sales_order_line
(
    order_id    INT            NOT NULL,
    line_number SMALLINT       NOT NULL,
    product_id  INT            NOT NULL,
    quantity    INT            NOT NULL,
    unit_price  DECIMAL(10, 2) NOT NULL,
    CONSTRAINT pk_sales_order_line PRIMARY KEY CLUSTERED (order_id, line_number),
    CONSTRAINT fk_sales_order_line_order FOREIGN KEY (order_id) REFERENCES dbo.sales_order (order_id),
    CONSTRAINT fk_sales_order_line_product FOREIGN KEY (product_id) REFERENCES dbo.product (product_id),
    CONSTRAINT ck_sales_order_line_quantity CHECK (quantity > 0),
    CONSTRAINT ck_sales_order_line_unit_price CHECK (unit_price >= 0)
);
GO

-- Foreign keys are not indexed automatically in SQL Server.
CREATE NONCLUSTERED INDEX ix_store_branch ON dbo.store (branch_id);
CREATE NONCLUSTERED INDEX ix_supplier_country ON dbo.supplier (country_id);
CREATE NONCLUSTERED INDEX ix_product_category ON dbo.product (category_id);
CREATE NONCLUSTERED INDEX ix_product_supplier ON dbo.product (supplier_id);
CREATE NONCLUSTERED INDEX ix_customer_city ON dbo.customer (city_id);
CREATE NONCLUSTERED INDEX ix_sales_order_customer ON dbo.sales_order (customer_id);
CREATE NONCLUSTERED INDEX ix_sales_order_store ON dbo.sales_order (store_id);
CREATE NONCLUSTERED INDEX ix_sales_order_date ON dbo.sales_order (order_date);
CREATE NONCLUSTERED INDEX ix_sales_order_line_product ON dbo.sales_order_line (product_id);
GO
