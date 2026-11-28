# Architecture

## Layers

| Layer | Database / schema | Contents | Owner of the data |
| --- | --- | --- | --- |
| Source | `AlbaGameOLTP.dbo` | Normalised operational tables | The business application |
| Access | `AlbaGameDW.src` | Synonyms, one per source table | - |
| Load | `AlbaGameDW.etl` | Transform views, load procedures, run log | The warehouse |
| Presentation | `AlbaGameDW.dw` | Dimensions, facts, reporting views | The warehouse |
| Derived | `AlbaGameDW.agg` | Roll-ups and shrunken dimensions | Rebuilt from `dw` |
| Quality | `AlbaGameDW.dq` | Price observations and findings | Rebuilt from `dw` |

The source and the warehouse are separate databases on purpose. A warehouse rarely owns the system it
reads from, and keeping them apart makes that boundary visible: the only place the warehouse names the
source database is `sql/02_warehouse/020_schema.sql`, where the `src` synonyms are created.

## Source model

```mermaid
erDiagram
    country ||--o{ supplier : "is based in"
    supplier ||--o{ product : "supplies"
    category ||--o{ product : "classifies"
    city ||--o{ customer : "lives in"
    branch ||--o{ store : "operates"
    customer ||--o{ sales_order : "places"
    store ||--o{ sales_order : "takes"
    sales_order ||--|{ sales_order_line : "contains"
    product ||--o{ sales_order_line : "is sold on"
```

The seed data covers 2020-01-01 to 2021-12-31: 25 customers in 15 cities, 4 stores, 29 products in 13
of the 20 categories from 17 suppliers, and 6,000 generated orders. Four more orders carry deliberate
price errors for the data-quality checks.

The order generator (`sql/01_source/040_seed_orders.sql`) derives every value from the order number
with an integer mixing hash. That keeps the data realistic enough to analyse (uneven store volumes,
varying baskets and discounts) while making every build produce exactly the same rows.

## Warehouse model

A Kimball star schema. Hierarchies are flattened into their dimension:

| Dimension | Hierarchies | Change handling |
| --- | --- | --- |
| `dim_date` | year > quarter > month > day | Generated; append-only |
| `dim_customer` | city > customer | Type 1 (overwrite) |
| `dim_store` | branch > store | Type 1 |
| `dim_product` | department > category > product; supplier country > supplier > product | Type 1 |

| Fact | Grain | Measures | Loaded |
| --- | --- | --- | --- |
| `fact_sales` | One row per order line | `quantity`, `unit_price`, `sales_amount` | Incrementally |
| `fact_sales_daily` | Customer x store x day | `order_count`, `quantity`, `sales_amount` | Rebuilt from `fact_sales` |

Conventions that hold everywhere:

- `<dimension>_key` is the warehouse's surrogate key. `<entity>_id` is the business key from the source.
- Every dimension except `dim_date` has an Unknown member with key `-1`.
- `date_key` is the date written as `YYYYMMDD`, which keeps fact rows readable and range filters simple.
- Money is `DECIMAL`, never `MONEY` or `FLOAT`.

## ETL

`etl.run_all` runs six steps in dependency order:

```mermaid
flowchart LR
    A[load_dim_date] --> B[load_dim_customer] --> C[load_dim_store] --> D[load_dim_product]
    D --> E[load_fact_sales] --> F[load_fact_sales_daily]
```

**Dimensions.** Each dimension has a transform view (`etl.v_customer`, `etl.v_store`, `etl.v_product`)
that joins and reshapes source rows into the dimension's layout. Its load procedure then updates rows
whose attributes differ and inserts rows whose business key is new, in one transaction. Differences
are detected with `EXISTS (SELECT <source columns> EXCEPT SELECT <target columns>)`, which compares
NULLs as equal without wrapping every column in `ISNULL`.

**Facts.** `load_fact_sales` inserts order lines that are not yet in the warehouse, looking up each
surrogate key by business key. A missing dimension row resolves to `-1` instead of dropping the line.
`load_fact_sales_daily` truncates and rebuilds the daily aggregate inside a transaction.

**Guarantees.**

- *Idempotent.* Any step, or the whole run, can be repeated without creating duplicates.
- *Atomic per step.* Every load procedure sets `XACT_ABORT ON`; a failed step leaves no partial writes.
- *Observable.* Each step writes a row to `etl.run_log` with its row counts and duration. A failure is
  logged with the error message and then re-thrown, so the caller sees a non-zero exit code.

```sql
SELECT step_name, status, rows_inserted, rows_updated,
       DATEDIFF(MILLISECOND, started_at, finished_at) AS duration_ms
FROM etl.run_log
ORDER BY run_log_id DESC;
```

**Scheduling.** There is no scheduler in this repository. In practice `EXEC etl.run_all;` would be a
SQL Server Agent job step or a `sqlcmd -b` call from whatever orchestrator is already in use.

## Known limits, and what would change at scale

This is a teaching-sized warehouse. It is deliberately simple in places where a production system of
real volume would not be:

| Today | At scale |
| --- | --- |
| Type 1 dimensions: history is overwritten. | Type 2 for attributes whose history matters (a customer's city, a product's category), with effective-date columns and a current-row flag. |
| Facts are insert-only: a corrected or cancelled order line in the source is not picked up. | Change tracking or CDC on the source, plus an update / soft-delete path in the fact load. |
| The ETL reads the source tables directly through synonyms. | A staging schema with truncate-and-load extracts, so the source is read once and transforms run on local data. |
| Row-store facts with a clustered primary key. | Clustered columnstore on the facts, partitioned by month for fast loads and archival. |
| Aggregates are rebuilt in full. | Incremental maintenance for the partitions that changed. |
| One login (`sa`) for everything. | Separate roles for the ETL and for readers; row-level security so a store manager sees only their own store. |

## Tooling

- **`scripts/sql.sh`** runs inside the SQL Server container, where `sqlcmd` is already installed. It
  executes the numbered scripts in order with `-b` (stop on the first error) and `-I` (quoted
  identifiers on, as SSMS does), and reads them as UTF-8.
- **`docker-compose.yml`** mounts the repository read-only into the container. Nothing is copied into
  the image and nothing needs installing on the host.
- **`.tsqllintrc`** configures the linter: schema-qualified names, no `SELECT *`, terminated
  statements, no unguarded `UPDATE` or `DELETE`, no cursors.
