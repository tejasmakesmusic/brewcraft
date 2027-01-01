# AI log

AI wrote most of the code and the first draft of the documents in parts A, B and D. I built the Power BI report myself and used AI only to validate it at the end. I set the tools, the metric definitions, the structure and the scope, and I answer for the result.

| Where I used AI | What I kept | What was wrong | How it was caught and checked |
|---|---|---|---|
| [Profiling every file](data_quality_log.md) | The 37 issues in the log | It compared prices with list price and found 13 that were 100 times too high. There are 15: two products have no list price | Switched to the usual selling price. Lines now match the order header on all 11,185 orders |
| [Counting rows for the log](../analysis/data_quality_counts.sql) | The queries | It said 2,829 orders share a number with the other channel. That counted exported duplicates. It is 2,782 | More than the number of marketplace orders, so it could not be right |
| [SQL model](../sql/09_rpt_facts.sql) | The three layers and the join key | One customer showed no region, although their duplicate account had one | Compared with the report, built from the same files: same 18,048 sales lines and 551 refunds, ₹0.003 apart in total |
| [Tests](../tests) | Nine tests | The first seven all passed, but missed two of 13 bugs planted on purpose. Later, leaving pounds and dollars unconverted failed no test at all, and that is the biggest error in this project | Added two tests and tightened one. [remove_one_fix.py](../checks/remove_one_fix.py) takes out 25 fixes one at a time. Now each one fails a test or stops the build |
| [Build script](../build.py) | The script | It crashed while printing the first failed test and hid the others | The same check listed different failures on two runs |
| Power BI report | I built the report: the model, measures and roles. AI only for validation at the end | It miscounted the Burr Grinder chart, and one early chart hid that the UK and US missed every month | [report_matches_sql.py](../checks/report_matches_sql.py) compares it with the SQL and connects as each role. Counts checked against the data |
| [README diagram and bridge chart](build_bridge_chart.py) | The script and the diagram | Nothing found so far | The chart reads its figures from [marketing_bridge.sql](../analysis/marketing_bridge.sql), and they match the memo |
