# Code review: `review/monthly_revenue.sql`

**Request changes.** The query drops most orders, counts the rest more than once, and adds three currencies together. Corrected version: [monthly_revenue_fixed.sql](../review/monthly_revenue_fixed.sql).

**First question for the author:** is this the version that runs on the dashboard? As written it returns ₹7.85 lakh of FY26 revenue from 90 orders. Marketing's dashboard says ₹1,40,30,048, which I can rebuild a different way ([bridge](../analysis/marketing_bridge.sql)).

## Must fix

| # | Problem | Why it matters | Fix |
|---|---|---|---|
| 1 | `r.reason <> 'Changed mind'` is in the `WHERE` of a `LEFT JOIN` | Orders with no return have a NULL reason, and NULL fails the test. 3,337 orders shrink to 90 | Don't filter refunds by reason at all. "Changed mind" refunds are real money: ₹2.5 lakh in FY26 |
| 2 | Joins orders to lines and to returns, then sums `order_total` | The total repeats for every line. Without problem 1, revenue would read 2.2 times too high. `COUNT(o.order_id)` counts lines, so AOV is wrong too | Add up sales and refunds separately, then join the totals. Count distinct orders |
| 3 | Joins on `order_id` alone | The marketplace uses the same order numbers, so its lines and returns attach to unrelated web orders | Join on source system + order number |
| 4 | Adds INR, GBP and USD together | A £100 order counts as ₹100. This is the biggest error in Marketing's number: ₹116.9 lakh | Convert at Treasury's latest rate on or before the date |
| 5 | Reads `orders_web` only | Misses the marketplace: ₹58.4 lakh of FY26 Net Revenue, and the fastest-growing part | Include both channels |
| 6 | `status = 'Delivered'` | Finance also counts Shipped and Returned. It misses "delivered", "DELIVERED" and "Delivered " too. 563 valid web orders are lost in FY26 | Clean the status, then use Finance's three |
| 7 | `order_total` used as revenue | It includes shipping, and 40 totals ignore the discount | Quantity × price - line discount |

## Should fix

| # | Problem | Why it matters | Fix |
|---|---|---|---|
| 8 | Region is the customer's CRM country | Finance uses the shipping country. The CRM spells three countries 16 ways, so the result has 15 "regions". The inner join also drops 15 orders whose customer is not in the CRM | Use the order's shipping country |
| 9 | `BETWEEN '2025-04-01' AND '2026-03-31'` on a timestamp | Stops at midnight as 31 March begins, so that day is lost | `>= '2025-04-01' AND < '2026-04-01'` |
| 10 | Months are cut in UTC | 80 web orders belong to the next month in India | Convert to India time first |
| 11 | Refunds are grouped by order month, not converted, and not deducted | Finance counts refunds on the return date and takes them off revenue | Separate refunds total, by return date, in INR |
| 12 | Reads raw tables | 150 orders are in the extract twice, and test accounts are included | Read the reporting layer |

## How I checked the fix

It returns 36 rows (12 months × 3 regions) that add up to ₹2,16,41,554 and 5,470 orders, the same as the model and the Power BI report.
