# AlbaGame Data Warehouse

[![CI](https://github.com/xhiti/albagame-dw/actions/workflows/ci.yml/badge.svg)](https://github.com/xhiti/albagame-dw/actions/workflows/ci.yml)
[![SQL Server](https://img.shields.io/badge/SQL%20Server-2019%20%7C%202022-CC2927)](docker-compose.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A sales data warehouse for a video-game and electronics retailer, written in T-SQL for SQL Server:
a normalised source database, a Kimball star schema, an idempotent ETL, pre-aggregated roll-ups and
statistical data-quality checks. One command builds it from nothing; another proves it is correct.

> **Background.** This started in 2021 as coursework for an MSc in Informatics at the University of
> Tirana. It was rewritten from scratch in 2026: the business case and the exercises are the same, but
> the code is now in English, reproducible, tested and built in CI. The 2021 submission is preserved as
> tag [`v1.0.0`](https://github.com/xhiti/albagame-dw/tree/v1.0.0); the original report (in Albanian)
> is in [`docs/report`](docs/report). [`CHANGELOG.md`](CHANGELOG.md) lists what changed and why.

## Architecture

```mermaid
flowchart LR
    subgraph OLTP["AlbaGameOLTP - source system"]
        SRC["10 normalised tables<br/>customers, stores, products, orders"]
    end

    subgraph DWH["AlbaGameDW - warehouse"]
        ETL["etl<br/>type 1 upserts, incremental facts,<br/>run log"]
        STAR["dw<br/>4 dimensions, 2 facts,<br/>reporting views"]
        AGG["agg<br/>roll-ups and<br/>shrunken dimensions"]
        DQ["dq<br/>range, peer, spike and<br/>dispersion checks"]
    end

    SRC -- "src synonyms" --> ETL --> STAR
    STAR --> AGG
    STAR --> DQ
```

Two databases on one instance, as in a real estate where the warehouse does not own its source. The
warehouse reads the source only through ten synonyms in the `src` schema, so repointing it at another
database is a ten-line change.

### Star schema

```mermaid
erDiagram
    dim_date ||--o{ fact_sales : "date_key"
    dim_customer ||--o{ fact_sales : "customer_key"
    dim_store ||--o{ fact_sales : "store_key"
    dim_product ||--o{ fact_sales : "product_key"

    fact_sales {
        int order_id PK "degenerate dimension"
        smallint order_line_number PK "degenerate dimension"
        int date_key FK
        int customer_key FK
        int store_key FK
        int product_key FK
        int quantity
        decimal unit_price
        decimal sales_amount
    }
    dim_date {
        int date_key PK "YYYYMMDD"
        date full_date
        varchar day_name
        tinyint iso_week
        varchar month_name
        tinyint quarter_number
        smallint year_number
    }
    dim_customer {
        int customer_key PK
        int customer_id "business key"
        nvarchar full_name
        nvarchar city_name
    }
    dim_store {
        int store_key PK
        int store_id "business key"
        nvarchar store_name
        nvarchar branch_name
        varchar branch_type
    }
    dim_product {
        int product_key PK
        int product_id "business key"
        nvarchar product_name
        nvarchar category_name
        nvarchar department
        nvarchar supplier_name
        nvarchar supplier_country
    }
```

`fact_sales` holds one row per order line. `fact_sales_daily` (customer x store x day) and the three
roll-ups in the `agg` schema are derived from it and can be rebuilt at any time.

## Quick start

You need [Docker](https://docs.docker.com/get-docker/). Nothing else is installed on your machine.

```bash
git clone https://github.com/xhiti/albagame-dw.git
cd albagame-dw
cp .env.example .env

docker compose up -d
docker compose exec -T mssql bash /workspace/scripts/sql.sh wait    # until SQL Server is up
docker compose exec -T mssql bash /workspace/scripts/sql.sh build   # both databases, ETL, roll-ups, checks
docker compose exec -T mssql bash /workspace/scripts/sql.sh test    # assertions + sample queries
```

With `make` installed, the same thing is `make up build test`. Run `make help` for the other targets.

Then connect with SSMS, Azure Data Studio or any SQL client: server `localhost,1433`, login `sa`,
password from your `.env`. Starting the container accepts the SQL Server licence terms
(`ACCEPT_EULA=Y`, see the [image page](https://hub.docker.com/_/microsoft-mssql-server)); the Developer
edition is free for non-production use.

<details>
<summary>Without Docker</summary>

Run the scripts in `sql/01_source` to `sql/05_data_quality` in file-name order against any SQL Server
2019 or later, for example in SSMS, then the scripts in `tests/`. They are plain T-SQL with `GO`
separators and no `sqlcmd`-only syntax.

The build **drops and recreates** the databases `AlbaGameOLTP` and `AlbaGameDW`. Do not run it on an
instance where those names hold anything you want to keep.

</details>

## Repository layout

```text
sql/
  01_source/         AlbaGameOLTP: schema, reference data, deterministic order generator
  02_warehouse/      AlbaGameDW: schemas, source synonyms, dimensions, facts, views
  03_etl/            run log, dimension and fact loads, orchestration, initial load
  04_aggregates/     roll-ups of the fact table and their shrunken dimensions
  05_data_quality/   price observations, four checks, findings
  06_analytics/      sample analytical queries
tests/               assertion scripts, run in order
scripts/sql.sh       build and test runner (runs inside the container)
docs/                architecture, data dictionary, design notes, original report
.github/workflows/   CI: lint, then build and test on SQL Server 2019 and 2022
```

Files are numbered in steps of ten, so the run order is the sort order and there is room to insert one.

## What is in the box

| Area | What it does | Where |
| --- | --- | --- |
| Source system | Ten tables with named constraints. Two years of orders (6,000 orders, about 12,000 lines) generated with an integer hash, so every build yields identical data. | [`sql/01_source`](sql/01_source) |
| Star schema | Four dimensions and two facts. Surrogate keys, an Unknown member in every dimension, additive measures only. | [`sql/02_warehouse`](sql/02_warehouse) |
| ETL | Type 1 dimension upserts with NULL-safe change detection, incremental fact load, per-step run log with row counts and errors. Safe to re-run. | [`sql/03_etl`](sql/03_etl) |
| Roll-ups | The fact table re-grained three ways (customer to city, product to category and supplier, no date), each reconciled against the atomic fact. | [`sql/04_aggregates`](sql/04_aggregates), [notes](docs/aggregates.md) |
| Data quality | Four set-based checks on selling prices. The seed data contains four planted data-entry errors; the checks have to find all of them. | [`sql/05_data_quality`](sql/05_data_quality), [notes](docs/data-quality.md) |
| Analytics | Seven queries: monthly trend, store share, top products, category mix, supplier performance, best customers, cost of bad data. | [`sql/06_analytics`](sql/06_analytics) |

## Design decisions

- **Atomic grain.** `fact_sales` stores order lines, not daily totals. Every coarser view can be derived
  from it; the reverse is impossible.
- **Surrogate keys and Unknown members.** Facts join to dimensions on warehouse keys. A fact whose
  dimension row has not arrived yet is loaded against key `-1` rather than dropped, so totals always
  reconcile with the source.
- **Additive measures only.** Quantity and amount are stored; average price is always
  `amount / quantity` at query time, because a stored average cannot be rolled up.
- **Idempotent loads.** Dimensions are upserted, facts are inserted only if their
  `(order_id, order_line_number)` is new. Running the ETL twice changes nothing, and a test checks that.
- **Deterministic data.** No `RAND()`, `NEWID()` or dependency on a sample database. Tests can therefore
  assert exact row counts and totals.
- **No session-dependent behaviour.** Day and month names and the weekday number are computed without
  `DATENAME` or `DATEPART(WEEKDAY)`, so the date dimension is identical whatever the server language or
  `DATEFIRST` setting.
- **Checks report, they do not repair.** Data-quality findings go to a table with a suggested value;
  the facts are never changed behind the business's back.

More detail, including what would change at production scale, is in
[`docs/architecture.md`](docs/architecture.md).

## Example

Monthly revenue with the change against the previous month and a year-to-date total:

```sql
WITH monthly AS (
    SELECT d.year_number, d.year_month, SUM(f.sales_amount) AS revenue
    FROM dw.fact_sales AS f
    INNER JOIN dw.dim_date AS d ON d.date_key = f.date_key
    GROUP BY d.year_number, d.year_month
)
SELECT
    m.year_month,
    m.revenue,
    m.revenue - LAG(m.revenue) OVER (ORDER BY m.year_month) AS change_on_previous_month,
    SUM(m.revenue) OVER (PARTITION BY m.year_number ORDER BY m.year_month
                         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS revenue_year_to_date
FROM monthly AS m
ORDER BY m.year_month;
```

The rest are in [`sql/06_analytics/sample_queries.sql`](sql/06_analytics/sample_queries.sql).

### What the data-quality checks find

The seed hides four wrong prices among 11,920 order lines. This is the output of the build:

| Check | Findings | Planted errors among them |
| --- | ---: | ---: |
| Range | 2 | 2 |
| Peer consistency | 4 | 4 |
| Spike | 4 | 4 |
| Dispersion | 44 | 4 |

The three deterministic checks flag the planted errors and nothing else. The dispersion check is a 95 %
prediction interval, so it also flags 40 honest tail values (0.3 % of all prices) for review. Leaving
the four suspect lines out moves reported revenue from 2,579,219.78 to 2,573,792.08.

## Testing and CI

The tests are plain T-SQL: one small assertion procedure and 78 assertions that throw on the first
failure.

| Script | What it proves |
| --- | --- |
| [`010_source.sql`](tests/010_source.sql) | The seed has the expected shape and is reproducible; Albanian characters are stored intact. |
| [`020_warehouse.sql`](tests/020_warehouse.sql) | Row counts, units and amount in the warehouse equal the source; no fact row points at an Unknown member; the calendar is gap-free and correct. |
| [`030_etl.sql`](tests/030_etl.sql) | A second run is a no-op; a changed customer is overwritten; a new order is loaded incrementally; a fact that arrives before its dimension row is kept. |
| [`040_aggregates.sql`](tests/040_aggregates.sql) | Every roll-up returns the same units and amount as the atomic fact. |
| [`050_data_quality.sql`](tests/050_data_quality.sql) | All four planted errors are found, and the deterministic checks flag nothing else. |

On every push and pull request, [GitHub Actions](.github/workflows/ci.yml) lints all T-SQL with
[tsqllint](https://github.com/tsqllint/tsqllint), then builds and tests the whole project on
SQL Server 2019 and 2022.

## Documentation

- [Architecture](docs/architecture.md) - layers, source model, ETL behaviour, scaling notes
- [Data dictionary](docs/data-dictionary.md) - every warehouse table and column, plus an
  Albanian-to-English glossary for readers of the original report
- [Aggregates](docs/aggregates.md) - what happens to a fact table when a level or dimension is removed
- [Data quality](docs/data-quality.md) - the four checks, their formulas and their limits

## About the data

AlbaGame is the name of a real retailer in Tirana, which the coursework used as its business case. This
project is an independent academic exercise and is not affiliated with or endorsed by that company.
Every customer, order, price and phone number in the seed data is synthetic. Product and brand names
belong to their respective owners and appear only as sample catalogue entries.

## License

[MIT](LICENSE)
