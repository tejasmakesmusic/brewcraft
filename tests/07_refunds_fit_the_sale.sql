-- Nobody gets back more than they paid, more units than they bought,
-- or a refund before they ordered.
SELECT
    r.return_id,
    r.order_key,
    r.refund_amount,
    r.paid_for_units,
    r.quantity          AS returned_quantity,
    l.quantity          AS sold_quantity,
    o.order_date,
    r.return_date
FROM stg.returns AS r
JOIN stg.orders AS o USING (order_key)
LEFT JOIN stg.order_lines AS l USING (order_key, product_sku)
WHERE r.refund_amount > r.paid_for_units + 0.01
   OR r.quantity > l.quantity
   OR l.line_id IS NULL
   OR r.return_date < o.order_date;
