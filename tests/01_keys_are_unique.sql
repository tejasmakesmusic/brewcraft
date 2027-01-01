-- A repeated key means a join somewhere is double counting.
SELECT 'fact_sales.line_id' AS key_name, line_id AS key_value, count(*) AS copies
FROM rpt.fact_sales GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'fact_refunds.return_id', return_id, count(*)
FROM rpt.fact_refunds GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'stg.orders.order_key', order_key, count(*)
FROM stg.orders GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'dim_customer.customer_key', customer_key, count(*)
FROM rpt.dim_customer GROUP BY ALL HAVING count(*) > 1
UNION ALL
SELECT 'dim_product.product_key', product_key, count(*)
FROM rpt.dim_product GROUP BY ALL HAVING count(*) > 1;
