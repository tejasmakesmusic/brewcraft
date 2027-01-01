-- Web timestamps are UTC. Anything ordered after 18:30 UTC belongs to the next day
-- in India, and 80 of those fall in the next month. Recomputed here from seconds.
SELECT DISTINCT
    w.order_id,
    w.order_ts,
    o.order_date
FROM raw.orders_web AS w
JOIN stg.orders AS o
    ON o.order_key = 'WEB-' || w.order_id
WHERE NOT o.date_is_estimated
  AND o.order_date <> make_timestamp(
        (epoch(w.order_ts::TIMESTAMP)::BIGINT + 19800) * 1000000
      )::DATE;
