-- Row counts quoted in docs/data_quality_log.md, straight from the raw tables.

WITH web AS (
    SELECT DISTINCT * FROM raw.orders_web
),

web_orders_in_utc AS (
    SELECT order_ts::TIMESTAMP AS utc
    FROM web
    WHERE order_ts BETWEEN '2024-03-31' AND '2026-04-01T06:00:00Z'
),

issues (issue, rows_affected) AS (
    SELECT 'order numbers used by both systems', count(*)
    FROM web AS w
    SEMI JOIN raw.orders_marketplace AS m ON m.OrderNo = w.order_id

    UNION ALL
    SELECT 'order rows in GBP or USD',
           (SELECT count(*) FROM raw.orders_web WHERE currency IN ('GBP', 'USD'))
         + (SELECT count(*) FROM raw.orders_marketplace WHERE Ccy = 'GBP')

    UNION ALL
    SELECT 'marketplace headers in pence', count(*) FROM stg.orders WHERE header_was_in_pence

    UNION ALL
    SELECT 'marketplace status words that differ from web', count(*)
    FROM raw.orders_marketplace WHERE OrderStatus IN ('COMPLETED', 'IN_TRANSIT', 'PROCESSING')

    UNION ALL
    SELECT 'extra product versions', count(*) - count(DISTINCT product_sku) FROM raw.products

    UNION ALL
    SELECT 'web status typed another way', count(*)
    FROM raw.orders_web
    WHERE status NOT IN ('Delivered', 'Shipped', 'Returned', 'Cancelled', 'Pending')

    UNION ALL
    SELECT 'source_system not WEB or MKT', count(*)
    FROM raw.order_items WHERE source_system NOT IN ('WEB', 'MKT')

    UNION ALL
    SELECT 'prices 100x too high', count(*) FROM stg.order_lines WHERE price_was_x100

    UNION ALL
    SELECT 'lines for SKUs not in the catalogue', count(*)
    FROM raw.order_items WHERE product_sku NOT IN (SELECT product_sku FROM raw.products)

    UNION ALL
    SELECT 'extra copies of web orders', count(*) - count(DISTINCT order_id) FROM raw.orders_web

    UNION ALL
    SELECT 'GBP rates upside down', count(*) FROM raw.fx_rates WHERE rate::DOUBLE BETWEEN 0.0001 AND 1

    UNION ALL
    SELECT 'marketplace dates as yyyy/mm/dd', count(*)
    FROM raw.orders_marketplace WHERE OrderDate LIKE '____/__/__'

    UNION ALL
    SELECT 'refunds 10x too high', count(*) FROM stg.returns WHERE refund_was_x10

    UNION ALL
    SELECT 'orders by test accounts', count(*) FROM stg.orders WHERE is_test_account

    UNION ALL
    SELECT 'older marketplace snapshots', count(*) - count(DISTINCT OrderNo) FROM raw.orders_marketplace

    UNION ALL
    SELECT 'orders whose customer is not in the CRM', count(*)
    FROM stg.orders WHERE customer_id NOT IN (SELECT customer_id FROM raw.customers)

    UNION ALL
    SELECT 'extra copies of order lines', count(*) - count(DISTINCT line_id) FROM raw.order_items

    UNION ALL
    SELECT 'web orders with no currency', count(*) FROM web WHERE currency IS NULL

    UNION ALL
    SELECT 'web orders in a different month in India', count(*)
    FROM web_orders_in_utc
    WHERE date_trunc('month', utc) <> date_trunc('month', utc + INTERVAL '5 hours 30 minutes')

    UNION ALL
    SELECT 'USD rates of zero', count(*) FROM raw.fx_rates WHERE rate::DOUBLE = 0

    UNION ALL
    SELECT 'web orders dated 1900 or after the extract', count(*) FROM stg.orders WHERE date_is_estimated

    UNION ALL
    SELECT 'extra copies of returns', count(*) - count(DISTINCT return_id) FROM raw.returns

    UNION ALL
    SELECT 'lines with no price', count(*) FROM stg.order_lines WHERE price_was_missing

    UNION ALL
    SELECT 'lines with a negative quantity', count(*) FROM raw.order_items WHERE quantity::INTEGER < 0

    UNION ALL
    SELECT 'refunds on cancelled orders', count(*)
    FROM stg.returns JOIN stg.orders USING (order_key) WHERE order_status = 'Cancelled'

    UNION ALL
    SELECT 'web totals that ignore the discount', count(*)
    FROM stg.orders WHERE order_total <> expected_total

    UNION ALL
    SELECT 'returns for orders that do not exist', count(*) FROM stg.returns WHERE has_no_order

    UNION ALL
    SELECT 'lines with a quantity of zero', count(*) FROM raw.order_items WHERE quantity::INTEGER = 0

    UNION ALL
    SELECT 'currency-days with two rates', count(*) - count(DISTINCT (rate_date, from_currency))
    FROM raw.fx_rates

    UNION ALL
    SELECT 'customer countries not written IN, GB or US', count(*)
    FROM raw.customers WHERE coalesce(country, '') NOT IN ('IN', 'GB', 'US')

    UNION ALL
    SELECT 'product categories misspelled or blank', count(*)
    FROM raw.products
    WHERE coalesce(category, '') NOT IN ('Coffee Beans', 'Ground Coffee', 'Equipment', 'Merchandise', 'Subscriptions')

    UNION ALL
    SELECT 'duplicate customer accounts', count(*) FROM stg.customers WHERE customer_id <> customer_key

    UNION ALL
    SELECT 'signup dates not in ISO format', count(*)
    FROM raw.customers WHERE signup_date NOT LIKE '____-__-__'

    UNION ALL
    SELECT 'signup dates after the extract', count(*) FROM stg.customers WHERE has_future_signup

    UNION ALL
    SELECT 'orders placed before the customer signed up', count(*)
    FROM stg.orders AS o JOIN stg.customers AS c USING (customer_id) WHERE o.order_date < c.signup_date

    UNION ALL
    SELECT 'customers with no email', count(*) FROM stg.customers WHERE email IS NULL
)

SELECT * FROM issues;
