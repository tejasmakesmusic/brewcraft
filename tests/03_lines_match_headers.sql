-- The header is a second record of the same sale. If our repaired lines don't add
-- up to it, to the penny, then a repair was a guess.
WITH line_totals AS (
    SELECT
        order_key,
        sum(quantity * unit_price)  AS subtotal,
        sum(line_discount)          AS discount
    FROM stg.order_lines
    GROUP BY order_key
)

SELECT o.order_key, o.subtotal, l.subtotal AS lines_subtotal, o.discount, l.discount AS lines_discount
FROM stg.orders AS o
LEFT JOIN line_totals AS l USING (order_key)
WHERE l.order_key IS NULL
   OR l.subtotal <> o.subtotal
   OR l.discount <> o.discount;
