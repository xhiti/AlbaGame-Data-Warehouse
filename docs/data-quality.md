# Data-quality checks

The fourth part of the original coursework asked for four tests on a time series built from the
warehouse, each producing a list of suspect values: a limit test, two "spatial" tests and a dispersion
test. The tests come from quality control of measurement series, where a *variable* is observed at
several *stations* over time. This document describes how they are implemented here.

## The series

| Concept | In this warehouse |
| --- | --- |
| Variable | Product |
| Station | Store |
| Time | Order date, then order and line number |
| Value | Selling price per unit |

`dq.build_price_observations` copies every price from `dw.fact_sales` into `dq.price_observation` and
numbers the rows within each product x store series (`sequence_number`). With 29 products and 4 stores
that gives 116 series.

## The planted errors

The seed data contains four order lines with a wrong price. They are ordinary rows in the source
system, with nothing marking them as wrong; they exist so that the checks can be shown to work.

| Order | Product | Price | List price | Kind of mistake |
| --- | --- | --- | --- | --- |
| 6001 | PlayStation 5 Console | 5080.00 | 508.00 | Decimal point misplaced |
| 6002 | Razer BlackWidow V3 Mechanical Keyboard | 0.00 | 151.00 | No price captured |
| 6003 | Nintendo Switch Console Mario Red & Blue Edition | 39.70 | 397.00 | A factor of ten too low |
| 6004 | Xbox Wireless Controller with USB-C Cable | 154.00 | 77.00 | Double the list price |

Every other generated price lies between 90 % and 100 % of the product's list price.

## The four checks

All four are single set-based statements. None uses a cursor or a loop.

### 1. Range (`dq.check_range`) - the limit test

A price is suspect if it lies outside fixed business limits.

```text
price < @min_price  OR  price > @max_price          defaults: 0.01 and 1000.00
```

The simplest check and the cheapest. It catches impossible values (orders 6001 and 6002) but is blind
to anything wrong inside the limits: 39.70 is a perfectly valid price for *some* product.

### 2. Peer consistency (`dq.check_peer`) - spatial test no. 1

A price is suspect if it is far from what the same product sold for across all stores in the same
calendar month.

```text
| price - median | > @tolerance * median            default tolerance: 0.30
```

The reference is the **median** of the peer group, not the mean. With a mean, a single extreme value
pulls the reference towards itself; the 5080.00 console would raise the monthly mean far enough for
its honest peers to be flagged instead. The median does not move. Groups with fewer than `@min_peers`
observations (default 5) are skipped, because a reference built from two or three prices is not one.

### 3. Spike (`dq.check_spike`) - spatial test no. 2, with interpolation

A price is suspect if it jumps away from **both** its neighbours in the same product x store series,
while those neighbours agree with each other.

```text
| price - previous | > @tolerance * previous
| price - next     | > @tolerance * next
| previous - next  | <= @tolerance * previous       default tolerance: 0.30
```

The third condition is what separates a spike from a step: if the price level really changed, the
neighbours on either side disagree and nothing is flagged. For a spike, the check proposes the mean of
the two neighbours as `suggested_value`. This is the interpolation step of the original test, with one
difference: the suggestion is recorded, not applied.

### 4. Dispersion (`dq.check_dispersion`) - the dispersion test

A price is suspect if it falls outside the 95 % prediction interval implied by the previous `@window`
prices of its series (default 30).

```text
| price - mean | > t * s * sqrt(1 + 1/n)
```

where `mean` and `s` are the mean and sample standard deviation of the previous `n` prices and `t` is
the two-sided 95 % Student-t value for `n - 1` degrees of freedom (2.045 for `n = 30`). The first
`@window` observations of every series cannot be tested.

Unlike the other three, this check adapts to each series: a product whose price hardly moves gets a
tight interval, a volatile one a wide interval. The price of that is false alarms. A 95 % interval is
*expected* to reject some honest values, so its findings are candidates for review, not errors.

The window is implemented as a self-join on `sequence_number` rather than a
`ROWS BETWEEN 30 PRECEDING AND 1 PRECEDING` frame, because T-SQL does not allow a window frame to be
sized by a variable and the window length should be a parameter.

## Results on the seed data

| Check | Order 6001 | Order 6002 | Order 6003 | Order 6004 | Other findings |
| --- | --- | --- | --- | --- | --- |
| Range | found | found | - | - | none |
| Peer | found | found | found | found | none |
| Spike | found | found | found | found | none |
| Dispersion | found | found | found | found | 40 of 11,920 prices (0.3 %) |

The spike check suggests 488.95, 141.57, 382.12 and 70.27 as replacements, each inside the normal
discount band of its product.

`tests/050_data_quality.sql` asserts this table; for the dispersion check it asserts that all four
errors are found and that fewer than 2 % of all prices are flagged. Run the checks and inspect the
findings with:

```sql
EXEC dq.run_all;

SELECT check_name, order_id, order_date, store_name, product_name,
       list_price, observed_value, reference_value, suggested_value
FROM dq.v_finding
ORDER BY check_name, order_id;
```

## What the checks do not do

- **They do not change data.** Findings are written to `dq.finding` and nothing else is touched. The
  2021 version overwrote the suspect value in its working table; whether a price is corrected is a
  decision for whoever owns the source system, and the warehouse should then receive the correction
  through the ETL.
- **They test prices only.** Quantities, missing dimension members and late-arriving rows are covered
  by constraints, the Unknown members and the reconciliation tests, not by this module.
- **They assume the neighbours are sound.** Two wrong prices next to each other in one series can hide
  each other from the spike check, and a wrong price inflates the dispersion window that follows it.
  Running several independent checks is the defence: a value that slips past one is usually caught by
  another.

## Differences from the 2021 implementation

| 2021 | Now |
| --- | --- |
| Row-by-row loops and nested cursors. | One set-based statement per check. |
| "Spatial" tests compared rows that happened to be adjacent in the table. | Peer check compares across stores; spike check compares true neighbours in time within one series. |
| Dispersion threshold computed two different ways in the same procedure, one of them losing its `sqrt(31/30)` factor to integer division. | One formula, stated above, using decimal arithmetic. |
| Suspect values overwritten in the working table. | Suggested value recorded; data untouched. |
| 25 order lines: too few for the dispersion test, which needs 30 consecutive values, ever to run. | Two years of orders, four planted errors, and assertions that they are found. |
EOF