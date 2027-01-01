-- 07_stg_returns: one row per return, flagged for whether it can count as a refund.

CREATE OR REPLACE TABLE stg.returns AS
WITH deduped AS (
    -- 15 returns were exported twice, identical in every column.
    SELECT DISTINCT
        return_id,
        source_system || '-' || order_id            AS order_key,
        product_sku,
        quantity::INTEGER                           AS quantity,
        return_date::DATE                           AS return_date,
        refund_amount::DECIMAL(18, 2)               AS raw_refund,
        currency,
        reason
    FROM raw.returns
),

matched AS (
    SELECT
        r.*,
        l.line_id,
        -- What the customer actually paid for the units sent back.
        (l.quantity * l.unit_price - l.line_discount) * r.quantity / l.quantity
                                                    AS paid_for_units
    FROM deduped AS r
    LEFT JOIN stg.order_lines AS l
        ON  l.order_key = r.order_key
        AND l.product_sku = r.product_sku
)

SELECT
    m.return_id,
    m.order_key,
    m.product_sku,
    m.quantity,
    m.return_date,
    m.currency,
    m.reason,
    -- Ten refunds are exactly ten times what was paid. Every other refund equals
    -- what was paid, so I read these as a slipped decimal point.
    CASE
        WHEN m.raw_refund > 5 * m.paid_for_units THEN m.raw_refund / 10
        ELSE m.raw_refund
    END::DECIMAL(18, 2)                             AS refund_amount,
    coalesce(m.raw_refund > 5 * m.paid_for_units, false)
                                                    AS refund_was_x10,
    m.paid_for_units,
    o.order_key IS NULL                             AS has_no_order,
    coalesce(o.is_valid_order, false)               AS is_on_valid_order
FROM matched AS m
LEFT JOIN stg.orders AS o USING (order_key);
