-- Every raw line and return is either in a fact or left out for a reason we can name.
WITH lines AS (
    SELECT DISTINCT
        'line'                                      AS kind,
        i.line_id                                   AS id,
        f.line_id IS NOT NULL                       AS in_fact,
        i.quantity::INTEGER = 0 OR NOT o.is_valid_order
                                                    AS has_reason
    FROM raw.order_items AS i
    LEFT JOIN rpt.fact_sales AS f USING (line_id)
    LEFT JOIN stg.orders AS o
        ON o.order_key = if(upper(i.source_system) = 'WEB', 'WEB-', 'MKT-') || i.order_id
),

refunds AS (
    SELECT DISTINCT
        'return'                                    AS kind,
        r.return_id                                 AS id,
        f.return_id IS NOT NULL                     AS in_fact,
        o.order_key IS NULL OR NOT o.is_valid_order AS has_reason
    FROM raw.returns AS r
    LEFT JOIN rpt.fact_refunds AS f USING (return_id)
    LEFT JOIN stg.orders AS o
        ON o.order_key = r.source_system || '-' || r.order_id
)

SELECT * FROM lines   WHERE in_fact IS NOT DISTINCT FROM has_reason OR has_reason IS NULL
UNION ALL
SELECT * FROM refunds WHERE in_fact IS NOT DISTINCT FROM has_reason OR has_reason IS NULL;
