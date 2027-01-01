-- Every fact row must find its date, product, customer, region and channel,
-- and must have been converted to rupees.
WITH facts AS (
    SELECT 'sale' AS kind, line_id AS id, order_date AS date, product_key, customer_key,
           region_key, channel, net_sales_inr AS amount
    FROM rpt.fact_sales
    UNION ALL
    SELECT 'refund', return_id, return_date, product_key, customer_key,
           region_key, channel, refund_inr
    FROM rpt.fact_refunds
)

SELECT f.*
FROM facts AS f
LEFT JOIN rpt.dim_date     AS d USING (date)
LEFT JOIN rpt.dim_product  AS p USING (product_key)
LEFT JOIN rpt.dim_customer AS c USING (customer_key)
LEFT JOIN rpt.dim_region   AS r USING (region_key)
LEFT JOIN rpt.dim_channel  AS h USING (channel)
WHERE d.date IS NULL
   OR p.product_key IS NULL
   OR c.customer_key IS NULL
   OR r.region_key IS NULL
   OR h.channel IS NULL
   OR f.amount IS NULL;
