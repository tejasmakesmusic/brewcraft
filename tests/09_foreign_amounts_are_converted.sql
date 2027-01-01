-- Dividing each rupee amount by the original amount must give back Treasury's rate
-- for that day. Uses a plain "latest date not after" lookup instead of the ASOF join
-- the facts use, so the two have to agree.
WITH amounts AS (
    SELECT
        f.line_id                                       AS id,
        o.currency,
        f.order_date                                    AS date,
        l.quantity * l.unit_price - l.line_discount     AS original_amount,
        f.net_sales_inr                                 AS inr_amount
    FROM rpt.fact_sales AS f
    JOIN stg.order_lines AS l USING (line_id)
    JOIN stg.orders AS o ON o.order_key = f.order_key

    UNION ALL

    SELECT f.return_id, r.currency, f.return_date, r.refund_amount, f.refund_inr
    FROM rpt.fact_refunds AS f
    JOIN stg.returns AS r USING (return_id)
),

rate_dates AS (
    SELECT a.id, max(fx.rate_date) AS rate_date
    FROM amounts AS a
    JOIN stg.fx_rates AS fx
        ON  fx.currency = a.currency
        AND fx.rate_date <= a.date
    GROUP BY a.id
)

SELECT a.*, fx.inr_per_unit
FROM amounts AS a
LEFT JOIN rate_dates AS d USING (id)
LEFT JOIN stg.fx_rates AS fx
    ON  fx.currency = a.currency
    AND fx.rate_date = d.rate_date
WHERE abs(a.inr_amount - a.original_amount * if(a.currency = 'INR', 1, fx.inr_per_unit)) > 0.01
   OR (a.currency <> 'INR' AND fx.inr_per_unit IS NULL);
