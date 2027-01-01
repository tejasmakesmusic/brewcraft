-- The orders in the facts are exactly the valid ones, no more and no fewer.
-- Goes back to the raw status and email, not our own is_valid_order flag,
-- so a mistake in that flag can't hide itself.
WITH raw_orders AS (
    SELECT 'WEB-' || order_id AS order_key, customer_id, lower(trim(status)) AS status
    FROM raw.orders_web
    UNION
    SELECT 'MKT-' || OrderNo, CustomerRef, lower(arg_max(OrderStatus, ExtractedAt))
    FROM raw.orders_marketplace
    GROUP BY OrderNo, CustomerRef
),

should_count AS (
    SELECT order_key
    FROM raw_orders
    LEFT JOIN raw.customers USING (customer_id)
    WHERE status IN ('delivered', 'completed', 'shipped', 'in_transit', 'returned')
      AND coalesce(email, '') NOT ILIKE '%brewcraft.test%'
),

counted AS (
    SELECT DISTINCT order_key FROM rpt.fact_sales
)

SELECT order_key, 'counted but not valid' AS problem FROM counted      ANTI JOIN should_count USING (order_key)
UNION ALL
SELECT order_key, 'valid but not counted'            FROM should_count ANTI JOIN counted      USING (order_key)
UNION ALL
SELECT order_key, 'refund on an order not counted'   FROM rpt.fact_refunds ANTI JOIN should_count USING (order_key);
