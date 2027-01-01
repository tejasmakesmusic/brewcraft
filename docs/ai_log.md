# AI log

AI wrote most of the code and the first draft of every document here. I set the tools, the metric definitions, the structure and the scope, and I answer for the result.

This is my second build. The Power BI report comes from the first. I had the SQL written again from the raw files, so that comparing the two builds would be a real check.

| Where I used AI | What I kept | What was wrong | How it was caught and checked |
|---|---|---|---|
| Profiling every file | The 37 issues in the log | It compared prices with list price and found 13 that were 100 times too high. There are 15: two products have no list price | Switched to the usual selling price. Lines now match the order header on all 11,185 orders |
| Counting rows for the log | The queries | It said 2,829 orders share a number with the other channel. That counted exported duplicates. It is 2,782 | More than the number of marketplace orders, so it could not be right |
| SQL model | The three layers and the join key | One customer showed no region, although their duplicate account had one | Compared with my first build: same 18,048 sales lines and 551 refunds, ₹0.003 apart in total |
| Tests | Nine tests | The first seven all passed, but missed two of 13 bugs planted on purpose. Later, leaving pounds and dollars unconverted failed no test at all, and that is the biggest error in this project | Added two tests and tightened one. [remove_one_fix.py](../checks/remove_one_fix.py) takes out 25 fixes one at a time. Now each one fails a test or stops the build |
| Build script | The script | It crashed while printing the first failed test and hid the others | The same check listed different failures on two runs |
| Power BI report (first build) | The model, measures and roles | The file would not open, because Power BI reserves the table name "Measures". Two tables showed no numbers. One early chart hid that the UK and US missed every month | Opened in Power BI Desktop. [report_matches_sql.py](../checks/report_matches_sql.py) compares it with the SQL and connects as each role |
| Code review | The problem list | Nothing found | Ran the query as written. It returns 90 orders, so it cannot be the source of Marketing's number |
| CFO memo | The findings | Nothing found | Every number comes from [cfo_questions.sql](../analysis/cfo_questions.sql) or [marketing_bridge.sql](../analysis/marketing_bridge.sql) |
