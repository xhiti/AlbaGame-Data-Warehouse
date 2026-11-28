/*
    AlbaGame DW - aggregate facts and shrunken dimensions
    ---------------------------------------------------------------------------
    Three pre-aggregated versions of fact_sales, each one answering "what happens
    to the fact table when a level or a whole dimension is taken away?":

      fact_sales_by_city               customer rolled up to city
      fact_sales_by_category_supplier  product rolled up along both of its
                                       hierarchies (category and supplier)
      fact_sales_lifetime              the date dimension removed altogether

    A rolled-up fact needs a dimension at the same grain. Those "shrunken"
    dimensions (dim_city, dim_category, dim_supplier) are strict subsets of the
    base dimensions and are rebuilt together with their facts.

    Every table here is derived data: it can be dropped and rebuilt from
    dw.fact_sales at any time. See docs/aggregates.md.
*/
USE AlbaGameDW;
GO

CREATE TABLE agg.dim_city
(
    city_id   INT          NOT NULL,
    city_name NVARCHAR(50) NOT NULL,
    CONSTRAINT pk_agg_dim_city PRIMARY KEY CLUSTERED (city_id)
);
GO

CREATE TABLE agg.dim_category
(
    category_id   INT          NOT NULL,
    category_name NVARCHAR(50) NOT NULL,
    department    NVARCHAR(50) NOT NULL,
    CONSTRAINT pk_agg_dim_category PRIMARY KEY CLUSTERED (category_id)
);
GO

CREATE TABLE agg.dim_supplier
(
    supplier_id      INT           NOT NULL,
    supplier_name    NVARCHAR(100) NOT NULL,
    brand            NVARCHAR(50)  NOT NULL,
    supplier_country NVARCHAR(100) NOT NULL,
    CONSTRAINT pk_agg_dim_supplier PRIMARY KEY CLUSTERED (supplier_id)
);
GO

CREATE TABLE agg.fact_sales_by_city
(
    date_key       INT            NOT NULL,
    city_id        INT            NOT NULL,
    store_key      INT            NOT NULL,
    product_key    INT            NOT NULL,
    quantity       INT            NOT NULL,
    sales_amount   DECIMAL(14, 2) NOT NULL,
    min_unit_price DECIMAL(10, 2) NOT NULL,
    max_unit_price DECIMAL(10, 2) NOT NULL,
    CONSTRAINT pk_agg_fact_sales_by_city PRIMARY KEY CLUSTERED (date_key, city_id, store_key, product_key),
    CONSTRAINT fk_agg_fact_sales_by_city_date FOREIGN KEY (date_key) REFERENCES dw.dim_date (date_key),
    CONSTRAINT fk_agg_fact_sales_by_city_city FOREIGN KEY (city_id) REFERENCES agg.dim_city (city_id),
    CONSTRAINT fk_agg_fact_sales_by_city_store FOREIGN KEY (store_key) REFERENCES dw.dim_store (store_key),
    CONSTRAINT fk_agg_fact_sales_by_city_product FOREIGN KEY (product_key) REFERENCES dw.dim_product (product_key)
);
GO

CREATE TABLE agg.fact_sales_by_category_supplier
(
    date_key       INT            NOT NULL,
    customer_key   INT            NOT NULL,
    store_key      INT            NOT NULL,
    category_id    INT            NOT NULL,
    supplier_id    INT            NOT NULL,
    quantity       INT            NOT NULL,
    sales_amount   DECIMAL(14, 2) NOT NULL,
    min_unit_price DECIMAL(10, 2) NOT NULL,
    max_unit_price DECIMAL(10, 2) NOT NULL,
    CONSTRAINT pk_agg_fact_sales_by_category_supplier
        PRIMARY KEY CLUSTERED (date_key, customer_key, store_key, category_id, supplier_id),
    CONSTRAINT fk_agg_fact_sales_by_category_supplier_date
        FOREIGN KEY (date_key) REFERENCES dw.dim_date (date_key),
    CONSTRAINT fk_agg_fact_sales_by_category_supplier_customer
        FOREIGN KEY (customer_key) REFERENCES dw.dim_customer (customer_key),
    CONSTRAINT fk_agg_fact_sales_by_category_supplier_store
        FOREIGN KEY (store_key) REFERENCES dw.dim_store (store_key),
    CONSTRAINT fk_agg_fact_sales_by_category_supplier_category
        FOREIGN KEY (category_id) REFERENCES agg.dim_category (category_id),
    CONSTRAINT fk_agg_fact_sales_by_category_supplier_supplier
        FOREIGN KEY (supplier_id) REFERENCES agg.dim_supplier (supplier_id)
);
GO

CREATE TABLE agg.fact_sales_lifetime
(
    customer_key   INT            NOT NULL,
    store_key      INT            NOT NULL,
    product_key    INT            NOT NULL,
    first_date_key INT            NOT NULL,
    last_date_key  INT            NOT NULL,
    order_count    INT            NOT NULL,
    quantity       INT            NOT NULL,
    sales_amount   DECIMAL(14, 2) NOT NULL,
    CONSTRAINT pk_agg_fact_sales_lifetime PRIMARY KEY CLUSTERED (customer_key, store_key, product_key),
    CONSTRAINT fk_agg_fact_sales_lifetime_customer FOREIGN KEY (customer_key) REFERENCES dw.dim_customer (customer_key),
    CONSTRAINT fk_agg_fact_sales_lifetime_store FOREIGN KEY (store_key) REFERENCES dw.dim_store (store_key),
    CONSTRAINT fk_agg_fact_sales_lifetime_product FOREIGN KEY (product_key) REFERENCES dw.dim_product (product_key)
);
GO
