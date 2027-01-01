# Data quality log

One row per issue, biggest revenue impact first.

**Rows** come from [data_quality_counts.sql](../analysis/data_quality_counts.sql). **Impact** is how far Net Revenue would move, in ₹ lakh, if I had missed the issue. I measured most of these by taking the fix out and rebuilding ([remove_one_fix.py](../checks/remove_one_fix.py)). Rows marked † came from one-off checks that are not in the repo. Sorted on the larger of the two years.

For scale, FY26 Net Revenue is ₹216.4 lakh.

| # | File and column | What is wrong | Rows | How I found it | Decision | Impact FY26 | Impact FY25 |
|---|---|---|---:|---|---|---:|---:|
| 1 | `order_items`, `returns`: `order_id` | Every marketplace order number is also a web order number, for a different order | 2,782 orders | Intersected the two order lists | **Fix.** Join on source system + order number | +566.3 | +4,628.4 |
| 2 | `orders_web.order_total`, `orders_marketplace.NetAmount` | One amount column holds rupees, pounds and dollars | 4,745 | Counted rows by currency | **Fix.** Convert at Treasury's rate for the date | -95.4 | -103.2 |
| 3 | `orders_marketplace`: all amounts | Some GBP orders are in pence | 30 | Compared headers with their own lines: exactly 100 times | **Fix.** Divide by 100. I sum lines, so this only affects my control total | 0 (+70.5 if headers are summed †) | 0 (+80.9 †) |
| 4 | `orders_marketplace.OrderStatus` | Different words from the web store: COMPLETED, IN_TRANSIT, PROCESSING | 2,597 | Listed distinct statuses | **Fix.** Read as Delivered, Shipped, Pending | -57.1 | -37.8 |
| 5 | `products.product_sku` | Three SKUs appear twice, with an old and a new price. A plain join doubles their sales | 3 | Counted rows per SKU | **Fix.** Keep the latest `updated_at` | +28.0 † | +24.4 † |
| 6 | `orders_web.status` | Mixed case, trailing spaces, "Canceled" | 1,042 | Listed distinct statuses | **Fix.** Trim, lower-case, map | -19.7 | -20.1 |
| 7 | `order_items.source_system` | Six spellings of two systems | 1,537 | Lines did not find their orders | **Fix.** Map to WEB or MKT | -18.8 | -16.4 |
| 8 | `order_items.unit_price` | Price is 100 times too high | 15 | Compared with the usual selling price of the same SKU. The order header confirms every one | **Fix.** Divide by 100 | +14.4 | +4.3 |
| 9 | `products` | BC-ME-05 and BC-ME-06 are sold but not in the catalogue | 1,114 lines | Looked up every sold SKU | **Keep and flag, ask client** for the names. Category taken from the SKU prefix | -8.8 | -8.3 |
| 10 | `orders_web` | Whole orders exported twice | 150 | Total rows against distinct rows | **Fix.** Keep one copy | +8.6 | +6.4 |
| 11 | `fx_rates.rate` | GBP rates for January 2025 are upside down (0.008 in place of 125) | 25 | Min and max by currency | **Fix.** Use 1 ÷ rate | 0 | -5.6 |
| 12 | `orders_marketplace.OrderDate` | Two date formats: dd-mm-yyyy and yyyy/mm/dd | 147 | Counted date shapes | **Fix.** Read both | -3.6 | -2.2 |
| 13 | `returns.refund_amount` | Refund is exactly 10 times what was paid. All other refunds equal what was paid | 10 | Refund ÷ amount paid | **Fix, and ask client** to confirm | -1.7 | -1.2 |
| 14 | `customers`, both order files | Eight internal test accounts (`@brewcraft.test`) placed real-looking orders | 66 orders | Searched names and emails | **Exclude**, as Finance defines | +1.2 | +0.8 |
| 15 | `orders_marketplace.ExtractedAt` | Orders appear in two snapshots, PROCESSING then COMPLETED | 40 | Repeated order numbers | **Fix.** Keep the latest snapshot | -0.9 | -0.5 |
| 16 | `orders_web.customer_id`, `orders_marketplace.CustomerRef` | Customer is not in the CRM | 25 orders | Looked up every customer | **Keep and flag.** The sale is real; customer shown as Unknown | -0.7 | -0.5 |
| 17 | `order_items` | Lines exported twice | 60 | Repeated `line_id` | **Fix.** Keep one copy | +0.6 | +0.5 |
| 18 | `orders_web.currency` | Blank | 30 | Null count | **Fix.** Currency always follows the shipping country | -0.4 † | -0.5 † |
| 19 | `orders_web.order_ts` | Stored in UTC. In India time these orders fall in the next month | 80 | Compared both dates | **Fix.** Add 5:30 | -0.4 | +0.4 |
| 20 | `fx_rates.rate` | USD rate is 0 on 2 Apr 2024 and 19 Dec 2025 | 2 | Min and max by currency | **Exclude** the rate, so the previous business day applies | -0.3 † | 0.0 † |
| 21 | `orders_web.order_ts` | Dated 1900 or November 2026 | 10 | Min and max date | **Fix and flag.** Use the date of the order number just before it | -0.1 | -0.3 |
| 22 | `returns` | Exported twice | 15 | Repeated `return_id` | **Fix.** Keep one copy | -0.2 | -0.1 |
| 23 | `order_items.unit_price` | Blank | 30 | Null count | **Fix.** Order subtotal minus the other lines gives the price | -0.2 | -0.2 |
| 24 | `order_items.quantity` | Negative, but the order charged for them as normal sales | 12 | Lines did not match the header | **Fix.** Drop the minus sign | -0.1 | -0.2 |
| 25 | `returns` | Refunds on cancelled orders | 8 | Joined returns to order status | **Exclude, and ask client.** If the money was really paid out, Finance needs to know | -0.1 | -0.2 |
| 26 | `orders_web.order_total` | Total does not take the discount off | 40 | Recalculated IT's own formula | **Fix.** I sum lines, so this only affects my control total | 0 (+0.1 if headers are summed †) | 0 (+0.1 †) |
| 27 | `returns.order_id` | Return points to an order that does not exist (190001 to 190006) | 6 | Joined returns to orders | **Exclude, and ask client** | -0.1 † | 0 |
| 28 | `order_items.quantity` | Zero, and each repeats a real line on the same order, which doubles refunds joined to it | 25 | Counted quantities | **Exclude** | -0.1 | 0 |
| 29 | `fx_rates` | Two rates on one day: 08:00 is about 3% off, 16:00 corrects it | 12 | Repeated date and currency | **Fix.** Latest published wins, as Finance defines | 0.0 | 0.0 |
| 30 | `targets_FY26.xlsx` | The note says the Q4 US target was cut by 10%. The Revisions sheet cuts it by 7.9% | 3 months | Added up both | **Use the sheet, ask client.** At 10% the US target is ₹0.2 lakh lower | Target only | - |
| 31 | `orders_marketplace` | No country column | 2,822 | Read the headings | **Keep and flag.** IT says it sells only in India (INR) and the UK (GBP) | None | None |
| 32 | `customers.country` | 16 spellings of three countries, and 25 blanks | 575 | Listed distinct values | **Fix.** Region uses the shipping country, so no effect on revenue | None | None |
| 33 | `products.category` | Misspelled, mixed case, or blank | 11 | Listed distinct values | **Fix.** Take the category from the SKU prefix. Left alone, it splits return rates | None | None |
| 34 | `customers.email` | Second account for the same person (C90001 to C90080) | 80 | Matched cleaned emails | **Fix.** Point both at the older account. Blank emails are never matched | None | None |
| 35 | `customers.signup_date` | dd/mm/yyyy and Excel serial numbers mixed with ISO dates | 270 | Counted date shapes | **Fix.** Read all three | None | None |
| 36 | `customers.signup_date` | After the extract (1 April 2026), or after the customer's first order | 6 and 59 orders | Compared dates | **Keep and flag.** I don't use signup dates | None | None |
| 37 | `customers.email` | Blank | 30 | Null count | **Keep.** Not needed for any number | None | None |

## The check behind most of these

An order header and its lines are two records of the same sale. After the fixes above, the lines add up to the header subtotal and discount on **all 11,185 orders**, to the penny. That is why I was willing to repair prices and quantities instead of throwing them away.

The memo and the code review give the currency effect as ₹116.9 lakh. That is measured before cancelled orders are removed. Row 2 gives ₹95.4 lakh, the effect on Net Revenue.
