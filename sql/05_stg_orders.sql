-- 05_stg_orders: one row per order across both channels, whatever its status.
--
-- Key: order_key = source system + order number. Every marketplace order number
-- also exists in the web store for a different order, so the number alone is unsafe.

CREATE OR REPLACE TABLE stg.orders AS
WITH web AS (
    -- 150 web orders were exported twice, identical in every column.
    SELECT DISTINCT
        'WEB-' || order_id                          AS order_key,
        'Web'                                       AS channel,
        order_id::INTEGER                           AS order_number,
        customer_id,
        order_ts::TIMESTAMP                         AS order_ts_utc,
        country_code,
        currency,
        lower(trim(status))                         AS raw_status,
        subtotal::DECIMAL(18, 2)                    AS subtotal,
        discount::DECIMAL(18, 2)                    AS discount,
        shipping::DECIMAL(18, 2)                    AS shipping,
        order_total::DECIMAL(18, 2)                 AS order_total
    FROM raw.orders_web
),

-- Ten web orders are dated 1900 or November 2026. Web order numbers are issued in
-- time order, so the order just before gives the date to within a few hours.
web_dated AS (
    SELECT
        *,
        order_ts_utc NOT BETWEEN '2024-03-31' AND '2026-04-01 06:00:00'
                                                    AS date_is_estimated,
        CASE
            WHEN order_ts_utc BETWEEN '2024-03-31' AND '2026-04-01 06:00:00'
            THEN order_ts_utc
        END                                         AS usable_ts
    FROM web
),

web_final AS (
    SELECT
        order_key,
        channel,
        customer_id,
        -- UTC to India time. This moves 80 orders into the next month.
        (last_value(usable_ts IGNORE NULLS) OVER (ORDER BY order_number)
            + INTERVAL '5 hours 30 minutes')::DATE  AS order_date,
        date_is_estimated,
        country_code,
        raw_status,
        subtotal,
        discount,
        shipping,
        order_total,
        false                                       AS header_was_in_pence
    FROM web_dated
),

-- 40 marketplace orders appear in two snapshots: PROCESSING, then COMPLETED.
marketplace AS (
    SELECT *
    FROM raw.orders_marketplace
    QUALIFY row_number() OVER (
        PARTITION BY OrderNo
        ORDER BY ExtractedAt::TIMESTAMP DESC
    ) = 1
),

marketplace_lines AS (
    SELECT
        order_id                                    AS OrderNo,
        sum(abs(quantity::INTEGER) * unit_price::DECIMAL(18, 2))
                                                    AS lines_total
    FROM (SELECT DISTINCT * FROM raw.order_items)
    WHERE upper(source_system) <> 'WEB'
    GROUP BY order_id
),

-- 30 GBP headers were sent in pence. Their own lines are in pounds and give them away.
marketplace_scaled AS (
    SELECT
        m.*,
        coalesce(m.GrossAmount::DECIMAL(18, 2) > 50 * l.lines_total, false)
                                                    AS in_pence
    FROM marketplace AS m
    LEFT JOIN marketplace_lines AS l USING (OrderNo)
),

marketplace_final AS (
    SELECT
        'MKT-' || OrderNo                           AS order_key,
        'Marketplace'                               AS channel,
        CustomerRef                                 AS customer_id,
        -- Already India time. Two date formats in the one column.
        coalesce(
            try_strptime(OrderDate, '%d-%m-%Y'),
            try_strptime(OrderDate, '%Y/%m/%d')
        )::DATE                                     AS order_date,
        false                                       AS date_is_estimated,
        -- No country in this feed. IT confirms it only sells in India and the UK.
        CASE Ccy WHEN 'INR' THEN 'IN' WHEN 'GBP' THEN 'GB' END
                                                    AS country_code,
        lower(trim(OrderStatus))                    AS raw_status,
        (GrossAmount::DECIMAL(18, 2) / if(in_pence, 100, 1))::DECIMAL(18, 2)
                                                    AS subtotal,
        (Discount::DECIMAL(18, 2) / if(in_pence, 100, 1))::DECIMAL(18, 2)
                                                    AS discount,
        (ShippingFee::DECIMAL(18, 2) / if(in_pence, 100, 1))::DECIMAL(18, 2)
                                                    AS shipping,
        (NetAmount::DECIMAL(18, 2) / if(in_pence, 100, 1))::DECIMAL(18, 2)
                                                    AS order_total,
        in_pence                                    AS header_was_in_pence
    FROM marketplace_scaled
),

combined AS (
    SELECT * FROM web_final
    UNION ALL BY NAME
    SELECT * FROM marketplace_final
),

standardised AS (
    SELECT
        *,
        CASE country_code
            WHEN 'IN' THEN 'India'
            WHEN 'GB' THEN 'UK'
            WHEN 'US' THEN 'US'
        END                                         AS region_key,
        -- Currency always follows shipping country, so this also fills the
        -- 30 web orders where it was blank.
        CASE country_code
            WHEN 'IN' THEN 'INR'
            WHEN 'GB' THEN 'GBP'
            WHEN 'US' THEN 'USD'
        END                                         AS currency,
        CASE raw_status
            WHEN 'delivered'  THEN 'Delivered'
            WHEN 'completed'  THEN 'Delivered'
            WHEN 'shipped'    THEN 'Shipped'
            WHEN 'in_transit' THEN 'Shipped'
            WHEN 'returned'   THEN 'Returned'
            WHEN 'cancelled'  THEN 'Cancelled'
            WHEN 'canceled'   THEN 'Cancelled'
            WHEN 'pending'    THEN 'Pending'
            WHEN 'processing' THEN 'Pending'
        END                                         AS order_status
    FROM combined
)

SELECT
    o.order_key,
    o.channel,
    o.customer_id,
    -- 25 orders belong to customers the CRM has never heard of. The sale is
    -- still real, so keep it under the id on the order.
    coalesce(c.customer_key, o.customer_id)         AS customer_key,
    o.order_date,
    o.date_is_estimated,
    o.region_key,
    o.currency,
    o.order_status,
    o.subtotal,
    o.discount,
    o.shipping,
    o.order_total,
    -- 40 web totals were stored without taking the discount off.
    o.subtotal - o.discount + o.shipping            AS expected_total,
    o.header_was_in_pence,
    coalesce(c.is_test_account, false)              AS is_test_account,
    o.order_status IN ('Delivered', 'Shipped', 'Returned')
        AND NOT coalesce(c.is_test_account, false)  AS is_valid_order
FROM standardised AS o
LEFT JOIN stg.customers AS c USING (customer_id);
