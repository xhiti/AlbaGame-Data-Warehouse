# Data dictionary

All objects below live in the `AlbaGameDW` database. The seed data is synthetic; prices and amounts are
sample values with no currency attached.

## Presentation layer (`dw`)

### `dw.dim_date`

One row per calendar day. Loaded for every whole year in which an order exists.

| Column | Type | Description |
| --- | --- | --- |
| `date_key` | `INT` | Primary key. The date as `YYYYMMDD`. |
| `full_date` | `DATE` | The calendar date. Unique. |
| `day_of_month` | `TINYINT` | 1 to 31. |
| `day_of_week` | `TINYINT` | ISO weekday: 1 = Monday, 7 = Sunday. |
| `day_name` | `VARCHAR(9)` | English day name. |
| `is_weekend` | `BIT` | 1 for Saturday and Sunday. |
| `iso_week` | `TINYINT` | ISO 8601 week number, 1 to 53. |
| `month_number` | `TINYINT` | 1 to 12. |
| `month_name` | `VARCHAR(9)` | English month name. |
| `quarter_number` | `TINYINT` | 1 to 4. |
| `year_number` | `SMALLINT` | Calendar year. |
| `year_month` | `CHAR(7)` | `YYYY-MM`, convenient for grouping and sorting. |

### `dw.dim_customer`

One row per customer, plus the Unknown member (`customer_key = -1`). Type 1.

| Column | Type | Description |
| --- | --- | --- |
| `customer_key` | `INT` | Surrogate primary key. |
| `customer_id` | `INT` | Business key from `customer`. Unique. |
| `first_name`, `last_name` | `NVARCHAR(50)` | As in the source. |
| `full_name` | `NVARCHAR(101)` | First and last name joined with a space. |
| `email` | `NVARCHAR(100)` | |
| `phone` | `VARCHAR(20)` | |
| `address` | `NVARCHAR(150)` | Street address. |
| `postal_code` | `VARCHAR(10)` | |
| `city_id` | `INT` | Business key of the city. Parent level of the hierarchy. |
| `city_name` | `NVARCHAR(50)` | |
| `registered_on` | `DATE` | Date the customer registered. |
| `inserted_at`, `updated_at` | `DATETIME2(3)` | UTC audit timestamps maintained by the load. |

### `dw.dim_store`

One row per store, plus the Unknown member. Type 1.

| Column | Type | Description |
| --- | --- | --- |
| `store_key` | `INT` | Surrogate primary key. |
| `store_id` | `INT` | Business key from `store`. Unique. |
| `store_name` | `NVARCHAR(100)` | |
| `address` | `NVARCHAR(150)` | |
| `phone` | `VARCHAR(20)` | |
| `branch_id` | `INT` | Business key of the branch. Parent level of the hierarchy. |
| `branch_name` | `NVARCHAR(100)` | |
| `branch_type` | `VARCHAR(20)` | `Full outlet` or `Distributor`. |
| `inserted_at`, `updated_at` | `DATETIME2(3)` | UTC audit timestamps. |

### `dw.dim_product`

One row per product, plus the Unknown member. Type 1. Carries two hierarchies.

| Column | Type | Description |
| --- | --- | --- |
| `product_key` | `INT` | Surrogate primary key. |
| `product_id` | `INT` | Business key from `product`. Unique. |
| `product_name` | `NVARCHAR(100)` | |
| `description` | `NVARCHAR(200)` | |
| `list_price` | `DECIMAL(10,2)` | Current catalogue price. |
| `is_active` | `BIT` | Whether the product is still offered. |
| `category_id`, `category_name` | `INT`, `NVARCHAR(50)` | Category hierarchy, level above product. |
| `department` | `NVARCHAR(50)` | Category hierarchy, top level. |
| `supplier_id`, `supplier_name` | `INT`, `NVARCHAR(100)` | Supplier hierarchy, level above product. |
| `brand` | `NVARCHAR(50)` | Brand the supplier trades under. |
| `supplier_country` | `NVARCHAR(100)` | Supplier hierarchy, top level. |
| `inserted_at`, `updated_at` | `DATETIME2(3)` | UTC audit timestamps. |

### `dw.fact_sales`

Grain: one row per order line.

| Column | Type | Description |
| --- | --- | --- |
| `order_id` | `INT` | Degenerate dimension. Part of the primary key. |
| `order_line_number` | `SMALLINT` | Degenerate dimension. Part of the primary key. |
| `date_key` | `INT` | Order date. References `dim_date`. |
| `customer_key` | `INT` | References `dim_customer`. |
| `store_key` | `INT` | References `dim_store`. |
| `product_key` | `INT` | References `dim_product`. |
| `quantity` | `INT` | Units sold. Additive. |
| `unit_price` | `DECIMAL(10,2)` | Price charged per unit. Not additive. |
| `sales_amount` | `DECIMAL(12,2)` | `quantity * unit_price`. Additive. |
| `loaded_at` | `DATETIME2(3)` | UTC time the row was loaded. |

### `dw.fact_sales_daily`

Grain: customer x store x day. Rebuilt from `fact_sales` on every ETL run.

| Column | Type | Description |
| --- | --- | --- |
| `date_key`, `customer_key`, `store_key` | `INT` | Primary key; each references its dimension. |
| `order_count` | `INT` | Distinct orders. |
| `quantity` | `INT` | Units sold. |
| `sales_amount` | `DECIMAL(14,2)` | Revenue. |

### Views

| View | Grain | Purpose |
| --- | --- | --- |
| `dw.v_sales` | Order line | The star joined into one wide row, for ad-hoc queries and BI tools. |
| `dw.v_sales_by_product_day` | Customer x store x product x day | Quantity, amount, and average, minimum and maximum selling price. |

## Derived layer (`agg`)

| Table | Grain | Notes |
| --- | --- | --- |
| `agg.dim_city` | City | Shrunken from `dim_customer`. |
| `agg.dim_category` | Category | Shrunken from `dim_product`. |
| `agg.dim_supplier` | Supplier | Shrunken from `dim_product`. |
| `agg.fact_sales_by_city` | Day x city x store x product | Customer rolled up to city. |
| `agg.fact_sales_by_category_supplier` | Day x customer x store x category x supplier | Product rolled up along both hierarchies. |
| `agg.fact_sales_lifetime` | Customer x store x product | No date dimension; keeps first and last purchase date keys. |

The roll-ups store `quantity`, `sales_amount`, `min_unit_price` and `max_unit_price`. See
[aggregates.md](aggregates.md).

## Quality layer (`dq`)

| Object | Description |
| --- | --- |
| `dq.price_observation` | Every selling price in `fact_sales`, numbered within its product x store series. |
| `dq.finding` | One row per suspect price per check: observed value, reference value, bounds, suggested value. |
| `dq.v_finding` | Findings with order date, store and product names. |

See [data-quality.md](data-quality.md).

## Load layer (`etl`)

| Object | Description |
| --- | --- |
| `etl.v_customer`, `etl.v_store`, `etl.v_product` | Transform views: source rows shaped like their dimension. |
| `etl.load_dim_date`, `etl.load_dim_customer`, `etl.load_dim_store`, `etl.load_dim_product` | Dimension loads. |
| `etl.load_fact_sales`, `etl.load_fact_sales_daily` | Fact loads. |
| `etl.run_all` | Runs every load in order and logs each step. |
| `etl.run_log` | One row per step per run: status, row counts, start and finish time, error message. |

## Glossary: 2021 report to current names

The original report and its SQL listings use Albanian identifiers. This table maps them to the names
used in this repository.

### Source tables

| 2021 | Now | Meaning |
| --- | --- | --- |
| `QYTET` | `city` | City |
| `KLIENT` | `customer` | Customer |
| `DEGA` | `branch` | Branch |
| `DYQAN` | `store` | Store |
| `KATEGORI` | `category` | Category |
| `SHTET` | `country` | Country |
| `FURNITOR` | `supplier` | Supplier |
| `PRODUKT` | `product` | Product |
| `POROSI` | `sales_order` | Order |
| `DETAJE_POROSI` | `sales_order_line` | Order detail |

### Warehouse

| 2021 | Now | Notes |
| --- | --- | --- |
| `dim_klient` | `dw.dim_customer` | |
| `dim_dyqan` | `dw.dim_store` | |
| `dim_produkt` | `dw.dim_product` | |
| `dim_kohe` | `dw.dim_date` | Described in the report; its script was missing from the 2021 repository. |
| `fakt_shitjet` | `dw.fact_sales` | Now at order-line grain. The original grain and measures are available as `dw.v_sales_by_product_day`. |
| `fakt_shitjet2` | `dw.fact_sales_daily` | |
| `mbushKlienteFillestare`, `mbushDyqaneFillestare`, `mbushProdukteFillestare`, `mbushKohaFillestare` | `etl.load_dim_customer`, `etl.load_dim_store`, `etl.load_dim_product`, `etl.load_dim_date` | |
| `mbushShitjetFilestare`, `mbushShitjetFilestare2` | `etl.load_fact_sales`, `etl.load_fact_sales_daily` | |
| `mbushShitjet` | `etl.run_all` | |
| `eleminoDimensioninKlient` | `agg.build_sales_by_city` | |
| `eleminoDimensioninProdukt` | `agg.build_sales_by_category_supplier` | |
| `eleminoDimensioninKohe` | `agg.build_sales_lifetime` | |
| `seriteBruto` | `dq.price_observation` | |
| `testet`, `vleraTest` | `dq.finding` | |
| `gjenero_testet_limiteve` | `dq.check_range` | Limit test |
| `gjenero_testet_spaciale` | `dq.check_peer` | Spatial test no. 1 |
| `gjenero_testet_spaciale_2` | `dq.check_spike` | Spatial test no. 2 |
| `testiDispersionit` | `dq.check_dispersion` | Dispersion test |

### Common column words

| Albanian | English |
| --- | --- |
| `emri`, `mbiemri` | first name / name, last name |
| `adresa` | address |
| `nr_celulari` | phone number |
| `kodi_postar` | postal code |
| `data_regjistrimit` | registration date |
| `pershkrimi` | description |
| `marka` | brand |
| `tipi` | type |
| `cmimi` | price |
| `sasia` | quantity |
| `vlera` | amount |
| `totali` | total |
| `burim` | source (business key) |
