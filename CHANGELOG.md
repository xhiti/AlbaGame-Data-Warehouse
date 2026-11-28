# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-11-23

A rewrite from scratch. The business case and the four parts of the coursework are unchanged; every
script is new.

### Changed

- **Language.** All identifiers and comments are in English. The Albanian names used in the 2021 report
  are mapped in [`docs/data-dictionary.md`](docs/data-dictionary.md#glossary-2021-report-to-current-names).
- **Structure.** Six SQL files in the repository root became numbered folders under `sql/`, one per
  layer, plus `tests/`, `scripts/` and `docs/`.
- **Warehouse model.** Dimensions hold one row per member with the hierarchy as columns (a standard
  star schema) instead of one row per hierarchy level. `fact_sales` is now at order-line grain; the
  original grain is available as the view `dw.v_sales_by_product_day`.
- **Source model.** A product now references its supplier (the 2021 schema had the supplier
  referencing one product). Order date moved from the order line to the order. Money columns are
  `DECIMAL`. Every constraint is named.
- **Seed data.** 6,000 deterministic orders over two years replace 25 randomly generated ones. People
  are synthetic, e-mail addresses use `example.com`, phone numbers are placeholders, product-to-category
  assignments were corrected and a duplicated product was removed.
- **Level and dimension changes (part 3).** Implemented as aggregate fact tables with shrunken
  dimensions, built next to the atomic fact, instead of altering and then restoring the warehouse.
- **Data tests (part 4).** Four set-based checks replace the cursor-based procedures. Findings are
  recorded with a suggested value; data is never overwritten.

### Added

- ETL orchestration with a per-step run log, error capture and Unknown dimension members.
- Reporting views and seven sample analytical queries.
- Assertion tests for the seed, reconciliation, ETL behaviour, aggregates and data-quality checks.
- Docker Compose environment, runner script and Makefile.
- GitHub Actions workflow: T-SQL lint, then build and test on SQL Server 2019 and 2022.
- Architecture notes, data dictionary, design notes, MIT licence.

### Fixed

Problems in the 2021 scripts that prevented a clean build:

- The date dimension and its load procedure were referenced but not included.
- Each source table was dropped immediately after it was created, and `FURNITOR` referenced `PRODUKT`
  before that table existed.
- Seeding depended on the Northwind sample database and on `NEWID()`, so no two builds matched, and the
  order loops overwrote every existing row on each iteration.
- Non-ASCII characters were stored as mojibake.
- Procedures were not separated into batches, and the database settings targeted a database name that
  the scripts never created.
- Dimension loads used unintended cross joins, producing one row per customer at the city level.
- The limit test fetched from a cursor that was never declared, and the dispersion test lost part of
  its threshold to integer division.

### Removed

- `SQL_SERVER_BASICS.sql` and `ALBAGAME_RELATIONAL_DATABASE.sql`: practice queries and an early draft
  that were not part of the project.

## [1.0.0] - 2021-07-01

The coursework as submitted for the MSc course *Sisteme Përpunim Informacioni* (Information Processing
Systems), University of Tirana, in January and February 2021 and uploaded in July 2021: six SQL scripts
and the project report in Albanian.

[2.0.0]: https://github.com/xhiti/albagame-dw/compare/v1.0.0...v2.0.0
[1.0.0]: https://github.com/xhiti/albagame-dw/tree/v1.0.0
