# Brewcraft Coffee Co.: FY26 revenue

**FY26 Net Revenue is ₹2,16,41,554**, ₹7.6 lakh short of target and 11.4% up on FY25. Marketing's ₹1,40,30,048 is too low, mainly because it adds pounds and dollars as if they were rupees.

| Part | Where |
|---|---|
| A. Data quality log | [docs/data_quality_log.md](docs/data_quality_log.md) |
| B. SQL model and tests | [sql](sql), [tests](tests) |
| C. Power BI report | [powerbi/Brewcraft.pbix](powerbi/Brewcraft.pbix), [notes](powerbi/README.md) |
| D. Code review | [docs/code_review.md](docs/code_review.md), [corrected query](review/monthly_revenue_fixed.sql) |
| D. CFO memo | [docs/cfo_memo.pdf](docs/cfo_memo.pdf), [as text](docs/cfo_memo.md) |
| D. AI log | [docs/ai_log.md](docs/ai_log.md) |

## Why Marketing's number is different

![Bridge from Marketing's number to FY26 Net Revenue](docs/images/marketing_bridge.svg)

The size of each step depends a little on the order you do them in. The full version, one correction at a time, is in [analysis/marketing_bridge.sql](analysis/marketing_bridge.sql).

## The report

![Net Revenue page](docs/images/net_revenue.png)

India beat its target every month, and the UK and US missed theirs every month.

![Returns page](docs/images/returns.png)

The Burr Grinder Pro is the odd one. 14 of the 32 sold between 4 October and 8 December 2025 came back.

## Rebuild it

Needs Python 3.12 or later. The database is DuckDB, so there is no server to install.

```
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
python build.py
```

`build.py` deletes the old database, runs each script in `sql/` in order, then runs the nine tests. It takes a few seconds.

To see the numbers behind the documents:

```
python query.py analysis/cfo_questions.sql
python query.py analysis/marketing_bridge.sql
python query.py analysis/data_quality_counts.sql
```

The bridge chart above is drawn from the SQL:

```
python docs/build_bridge_chart.py
```

The memo PDF is a print of `docs/cfo_memo.md`:

```
python docs/build_memo_pdf.py
```

## The checks

- `python build.py` ends with the nine tests, run from an empty database.
- The impact column of the [data quality log](docs/data_quality_log.md) comes from `python checks/remove_one_fix.py`, except the rows marked †: it takes each fix out in a throwaway copy and rebuilds, and the tests have to notice.
- `checks/report_matches_sql.py` needs the report open in Power BI Desktop. It compares every month, region and channel with the SQL, then connects as each security role.

## The model

```mermaid
flowchart LR
    files[Client files] --> raw --> stg --> rpt
    rpt --> csv[CSV exports] --> pbi[Power BI report]
    targets[Targets workbook] --> pbi
    tests{{Nine tests}} -.check.-> stg
    tests -.check.-> rpt
```

| Layer | What it holds |
|---|---|
| `raw` | The files as received, all text |
| `stg` | Cleaned, with a flag on every repaired row. Cancelled orders and test accounts are still here |
| `rpt` | `fact_sales`, `fact_refunds`, and date, product, customer, region and channel tables. Valid orders only, in INR |

**Grain of the sales fact:** one row per order line of a valid order.

**Orders join on** `order_key`, which is the source system plus the order number (`WEB-100146`, `MKT-100146`). All 2,782 marketplace order numbers are also used by the web store for different orders, so the number alone joins the wrong sales.

## Choices I made

- **DuckDB.** Anyone can rebuild it from a clone in seconds. The cost is that Power BI has no built-in connector for it, so the report reads CSV exports.
- **Repair a value only when a second source proves it, otherwise leave it out and ask.** This kept real sales in. It took longer than deleting bad rows.
- **Net Sales comes from order lines, not order totals.** That is Finance's definition, and it leaves the totals free as an independent check.
- **Sales to customers and products missing from the master files stay in**, shown as unknown. Dropping them would lose about ₹9.5 lakh of FY26 revenue to keep a lookup tidy.
- **Ten refunds of exactly ten times the price paid are divided by ten.** If the client says they are real, FY26 falls by ₹1.7 lakh.

## Assumptions

- Marketplace `COMPLETED` means Delivered, `IN_TRANSIT` means Shipped and `PROCESSING` means Pending.
- Marketplace orders in INR ship to India, and those in GBP to the UK, as IT's notes say.
- Treasury's rate date, and return dates, are already in India time.
- Ten web orders with impossible dates take the date of the order number just before them.
- The US target for January to March 2026 is the one on the Revisions sheet.

## What I would do next

1. Get answers from the client on the ten large refunds, eight refunds on cancelled orders, six returns with no order, two products missing from the catalogue, and the US target note that says 10% when the sheet says 7.9%.
2. Ask the US team what changed in August 2025, and look at who stopped reordering.
3. Get Finance's budget exchange rates, to split the UK and US target gaps into sales and currency.
4. Publish to the Power BI service and test the roles there with real accounts.
5. Connect the report to a database in place of CSV files, and run the tests on every new extract.
6. Point Marketing's dashboard at the reporting tables, so there is one number.
