# Brewcraft Coffee Co. — data extract (taken 1-Apr-2026, 06:00 UTC)

Brewcraft is a direct-to-consumer coffee brand selling in India, the UK and the US through its own
web store and (India and UK only) through a third-party marketplace. These files were exported by
Brewcraft's IT team "as is" from their systems. Nobody has checked them.

| File | Source system | Grain (as described by IT) |
|---|---|---|
| `customers.csv` | CRM | one row per customer |
| `products.csv` | Product catalogue | one row per product |
| `orders_web.csv` | Web store | one row per web order |
| `orders_marketplace.csv` | Marketplace partner feed | one row per marketplace order |
| `order_items.csv` | Order service (both channels) | one row per order line |
| `returns.csv` | Customer service tool | one row per returned line |
| `fx_rates.csv` | Treasury | daily GBP→INR and USD→INR rates |
| `targets_FY26.xlsx` | Finance | FY 2025-26 net revenue targets |
| `review/monthly_revenue.sql` | A teammate | code to review (Part D) |

## Column notes (from IT)

**orders_web.csv** — `order_ts` is the order timestamp in UTC. `country_code` is the shipping
country. Amounts are in the order `currency`. `order_total = subtotal - discount + shipping`.

**orders_marketplace.csv** — `OrderDate` is the order date in India time. `Ccy` is the currency;
the marketplace sells in India (INR) and the UK (GBP) only. `NetAmount = GrossAmount - Discount + ShippingFee`.
`ExtractedAt` is when the partner generated the row.

**order_items.csv** — `source_system` tells you which order system the line belongs to.
`unit_price` and `line_discount` are in the order's currency.

**returns.csv** — `refund_amount` is in `currency`. Refunds are issued on `return_date`.

**fx_rates.csv** — `rate` = INR per 1 unit of `from_currency`. Treasury publishes on business days.

**products.csv** — list prices per currency. `updated_at` is when the row was last changed.
