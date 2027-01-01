# Power BI report

Open `Brewcraft.pbix`. The data is stored inside, so there is nothing to set up. Use Ctrl + click for the page tabs and region buttons.

- **Net Revenue:** the gap to target by month and region, and growth by region and channel.
- **Returns:** return rate by category and product, and the Burr Grinder Pro batch.

## Model

- Sales and refunds are separate facts, because each counts on its own date. Both share the date, product, customer, region and channel tables.
- `Date` is marked as the date table and runs April to March. FY26 ends in March 2026.
- The targets workbook comes in through Power Query, which unpivots the months, turns lakhs into rupees and applies the January 2026 revision to the US.
- Targets exist only by month and region, so Target is blank when a product or channel is selected. A blank is better than a wrong comparison.

The main measures are in the `Metrics` table: Net Sales, Refunds Value, Net Revenue, Orders, AOV, Return Rate, Net Revenue YoY %, Target and Target Attainment.

## Row-level security

One role each for India, UK and US. Each filters the `Region` table, which filters sales, refunds and targets.

Tested with `checks/report_matches_sql.py`, which connects to the open report as each role and lists what it can see.
Each role saw only its own region: India ₹120.1 lakh, UK ₹58.5 lakh, US ₹37.8 lakh. Not tested in the Power BI service.

## Refresh it

`Brewcraft.pbip` is the same report saved as text, so changes can be read in Git.

1. Run `python build.py`, which writes `powerbi/data`.
2. In Power BI: Transform data > Edit parameters. Set `RepoFolder` to the folder where you cloned this repo.
3. Refresh.

The saved `.pbix` still has the old folder in it, so set the parameter there too.
