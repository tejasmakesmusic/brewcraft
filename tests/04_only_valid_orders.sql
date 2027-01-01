-- Goes back to the raw status and email, not our own is_valid_order flag,
-- so a mistake in that flag can't hide itself.
WITH raw_orders AS (
    SELECT 'WEB-' || order_id AS order_key, customer_id, lower(trim(status)) AS status
    FROM raw.orders_web
    UNION ALL
    SELECT 'MKT-' || OrderNo, CustomerRef, lower(arg_max(OrderStatus, ExtractedAt))
    FROM raw.orders_marketplace
    GROUP BY OrderNo, CustomerRef
),

in_facts AS (
    SELECT order_key FROM rpt.fact_sales
    UNION
    SELECT order_key FROM rpt.fact_refunds
)

SELECT DISTINCT order_key, status, email
FROM in_facts
JOIN raw_orders USING (order_key)
LEFT JOIN raw.customers USING (customer_id)
WHERE status NOT IN ('delivered', 'completed', 'shipped', 'in_transit', 'returned')
   OR email ILIKE '%brewcraft.test%';
