-- 06_stg_order_lines: one row per real order line, with price and quantity repaired.
-- Every repair here is provable: afterwards the lines of each order must add up to
-- its header subtotal. tests/03_lines_match_headers.sql holds us to that.

CREATE OR REPLACE TABLE stg.order_lines AS
WITH deduped AS (
    -- 60 lines were exported twice, identical in every column.
    SELECT DISTINCT
        line_id,
        -- Six spellings of two systems: WEB, Web, web, MKT, mkt, Marketplace.
        CASE upper(source_system) WHEN 'WEB' THEN 'WEB-' ELSE 'MKT-' END || order_id
                                                    AS order_key,
        product_sku,
        quantity::INTEGER                           AS raw_quantity,
        unit_price::DECIMAL(18, 2)                  AS raw_price,
        line_discount::DECIMAL(18, 2)               AS line_discount
    FROM raw.order_items
),

-- What each SKU normally sells for. Two SKUs have no list price, so the
-- catalogue can't be the yardstick.
usual_price AS (
    SELECT
        l.product_sku,
        o.currency,
        median(l.raw_price)                         AS usual_price
    FROM deduped AS l
    JOIN stg.orders AS o USING (order_key)
    GROUP BY ALL
),

repaired AS (
    SELECT
        l.line_id,
        l.order_key,
        l.product_sku,
        -- 12 lines have a minus sign, but the header charged for them as normal sales.
        abs(l.raw_quantity)                         AS quantity,
        l.raw_quantity < 0                          AS quantity_was_negative,
        -- 15 prices are 100 times too high. Checking against list price finds only 13,
        -- because two of the SKUs have no list price.
        coalesce(l.raw_price > 20 * u.usual_price, false)
                                                    AS price_was_x100,
        CASE
            WHEN l.raw_price > 20 * u.usual_price THEN l.raw_price / 100
            ELSE l.raw_price
        END::DECIMAL(18, 2)                         AS unit_price,
        l.line_discount,
        o.subtotal                                  AS header_subtotal
    FROM deduped AS l
    JOIN stg.orders AS o USING (order_key)
    LEFT JOIN usual_price AS u
        ON  u.product_sku = l.product_sku
        AND u.currency = o.currency
    -- 25 zero-quantity lines each repeat a real line on the same order.
    -- They carry no value but would double up refunds joined on order + SKU.
    WHERE l.raw_quantity <> 0
)

SELECT
    line_id,
    order_key,
    product_sku,
    quantity,
    -- 30 prices are missing, never two on one order, so whatever the header has
    -- left over is the price. Better than list price: some lines sold at 10% off.
    coalesce(
        unit_price,
        (header_subtotal - sum(quantity * unit_price) OVER (PARTITION BY order_key)) / quantity,
        header_subtotal / quantity
    )::DECIMAL(18, 2)                               AS unit_price,
    line_discount,
    unit_price IS NULL                              AS price_was_missing,
    price_was_x100,
    quantity_was_negative
FROM repaired;
