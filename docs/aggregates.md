# Aggregates: removing a level or a dimension

The third part of the original coursework asked what has to happen to a warehouse when part of a
dimension is taken away:

1. remove the lowest level of a dimension that has one hierarchy,
2. remove the lowest level of a dimension that has two hierarchies,
3. remove a middle level of a dimension,
4. remove a whole dimension,
5. add a dimension back.

The 2021 solution answered these by altering the live warehouse in place: copying the fact into a
temporary table, deleting it, dropping columns and renaming tables, and then restoring a database
backup to undo it all. This version answers the same questions without destroying anything. Each one
turns out to be a standard dimensional-modelling operation.

## The idea

Removing the lowest level of a dimension **changes the grain of the fact table**. Rows that used to be
distinguished by that level now collapse together, so the fact must be re-aggregated. The result is an
*aggregate fact table*, and the coarser dimension it joins to is a *shrunken dimension*: a strict
subset of the rows and columns of the base dimension.

Nothing has to be deleted for this. The atomic fact stays as it is; the aggregate is built beside it.

## 1. Lowest level of a one-hierarchy dimension: customer to city

`dim_customer` has one hierarchy, city > customer. Without the customer level, sales are known per city.

| | Before | After |
| --- | --- | --- |
| Fact | `dw.fact_sales` | `agg.fact_sales_by_city` |
| Grain | order line | day x city x store x product |
| Dimension | `dw.dim_customer` | `agg.dim_city` (shrunken) |

Built by `agg.build_sales_by_city`.

## 2. Lowest level of a two-hierarchy dimension: product to category and supplier

`dim_product` carries two independent hierarchies that meet only at the product:

```text
department > category \
                        product
country    > supplier /
```

Take the product away and nothing connects the two branches any more, so one dimension becomes two.
The fact is re-aggregated to the combination of both.

| | Before | After |
| --- | --- | --- |
| Fact | `dw.fact_sales` | `agg.fact_sales_by_category_supplier` |
| Grain | order line | day x customer x store x category x supplier |
| Dimension | `dw.dim_product` | `agg.dim_category` and `agg.dim_supplier` (both shrunken) |

Built by `agg.build_sales_by_category_supplier`.

## 3. A middle level: branch

`dim_store` has the hierarchy branch > store. Removing *branch* does not change the grain: every fact
row still points at the same store. In a star schema, where each level is just a set of columns on the
dimension row, this is a change to the dimension only: stop exposing `branch_id`, `branch_name` and
`branch_type`. No fact table is touched and no aggregate is needed, so there is no script for it.

The 2021 solution rebuilt the fact table here as well. That was a consequence of its dimension layout,
which stored each hierarchy level as separate rows of the dimension table, so that removing a level
deleted rows that facts could reference.

## 4. A whole dimension: date

Without the date dimension the fact collapses to one row per remaining key combination.

| | Before | After |
| --- | --- | --- |
| Fact | `dw.fact_sales` | `agg.fact_sales_lifetime` |
| Grain | order line | customer x store x product |

`first_date_key` and `last_date_key` are kept as plain attributes, because "when did this customer
first and last buy this product here" remains a useful question even at this grain.

Built by `agg.build_sales_lifetime`.

## 5. Adding the dimension back

An aggregate cannot be disaggregated: once days are summed away they cannot be recovered from
`fact_sales_lifetime`. The detail has to come from somewhere that still has it. Here that is the
atomic fact, which was never altered, and behind it the source system, from which the whole warehouse
can be reloaded with `etl.run_all`.

This is the practical argument for the atomic grain: it is the only version of the fact from which
every other one can be produced.

## Rules the aggregates follow

**Store additive measures; derive the rest.** The roll-ups keep `quantity` and `sales_amount`, which
can be summed across any dimension, and `min_unit_price` / `max_unit_price`, which can be rolled up
further with `MIN` and `MAX`. They do not store an average price. The correct average at any grain is

```sql
SUM(sales_amount) / SUM(quantity)
```

whereas an average of stored averages weights a one-unit sale the same as a hundred-unit sale.

**Reconcile every aggregate.** `tests/040_aggregates.sql` asserts that each roll-up returns exactly the
same total units and amount as `dw.fact_sales`. An aggregate that disagrees with its base table is worse
than no aggregate.

**Rebuild atomically.** Each build procedure empties and refills its tables inside one transaction, so a
reader sees the old aggregate or the new one, never a half-built one.

## When an aggregate is worth having

An aggregate pays for itself only if it is much smaller than the table it summarises. That depends on
how dense the data is at the new grain, not on how many levels were removed. The build prints the row
count of every fact:

| Table | Rows | Share of the atomic fact |
| --- | ---: | ---: |
| `dw.fact_sales` | 11,920 | 100 % |
| `agg.fact_sales_by_category_supplier` | 11,861 | 99.5 % |
| `agg.fact_sales_by_city` | 11,799 | 99.0 % |
| `dw.fact_sales_daily` | 5,764 | 48.4 % |
| `agg.fact_sales_lifetime` | 2,716 | 22.8 % |

With this seed it is rare for two customers from the same city to buy the same product in the same
store on the same day, or for one customer to buy two products of the same category and supplier
there. Rolling customers up to cities or products up to categories therefore merges almost nothing,
and those two aggregates would not be worth keeping in production. Dropping the product or the date dimension is what compresses the data. On a real
retailer's volumes the numbers would differ; the method for deciding is the same.
