-- 09_rpt_facts: sales and refunds, in INR, valid orders only.
--
-- Two facts rather than one, because a sale counts on its order date and a refund
-- on its return date. Each is converted at the rate for its own date.

-- Grain: one row per order line of a valid order.
CREATE OR REPLACE TABLE rpt.fact_sales AS
SELECT
    l.line_id,
    o.order_key,
    o.order_date,
    l.product_sku                                   AS product_key,
    o.customer_key,
    o.region_key,
    o.channel,
    o.order_status,
    l.quantity,
    (
        (l.quantity * l.unit_price - l.line_discount)
        * if(o.currency = 'INR', 1, fx.inr_per_unit)
    )::DECIMAL(18, 4)                               AS net_sales_inr
FROM stg.order_lines AS l
JOIN stg.orders AS o USING (order_key)
ASOF LEFT JOIN stg.fx_rates AS fx
    ON  fx.currency = o.currency
    AND fx.rate_date <= o.order_date
WHERE o.is_valid_order;

-- Grain: one row per returned line of a valid order.
CREATE OR REPLACE TABLE rpt.fact_refunds AS
SELECT
    r.return_id,
    o.order_key,
    r.return_date,
    o.order_date,
    r.product_sku                                   AS product_key,
    o.customer_key,
    o.region_key,
    o.channel,
    r.reason,
    r.quantity,
    (r.refund_amount * if(r.currency = 'INR', 1, fx.inr_per_unit))::DECIMAL(18, 4)
                                                    AS refund_inr
FROM stg.returns AS r
JOIN stg.orders AS o USING (order_key)
ASOF LEFT JOIN stg.fx_rates AS fx
    ON  fx.currency = r.currency
    AND fx.rate_date <= r.return_date
WHERE r.is_on_valid_order;
