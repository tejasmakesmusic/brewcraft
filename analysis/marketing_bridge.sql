-- From Marketing's Rs 1,40,30,048 to FY26 Net Revenue, one correction at a time.
--
-- Their number can be rebuilt to within a rupee: every web order_total by UTC date, plus
-- marketplace NetAmount for dd-mm-yyyy dates only, whatever the status or currency.
-- The size of a step depends a little on the order of the steps.

CREATE OR REPLACE TEMP TABLE headers AS
WITH web AS (
    SELECT
        'WEB-' || order_id                                          AS order_key,
        order_total::DECIMAL(18, 2)                                 AS amount,
        order_ts >= '2025-04-01' AND order_ts < '2026-04-01'        AS in_fy26_as_exported,
        false                                                       AS is_yyyymmdd,
        row_number() OVER (PARTITION BY order_id)                   AS copy
    FROM raw.orders_web
),

marketplace AS (
    SELECT
        'MKT-' || OrderNo                                           AS order_key,
        NetAmount::DECIMAL(18, 2)                                   AS amount,
        coalesce(try_strptime(OrderDate, '%d-%m-%Y'), try_strptime(OrderDate, '%Y/%m/%d'))
            BETWEEN DATE '2025-04-01' AND DATE '2026-03-31'         AS in_fy26_as_exported,
        OrderDate LIKE '____/__/__'                                 AS is_yyyymmdd,
        row_number() OVER (PARTITION BY OrderNo ORDER BY ExtractedAt DESC)
                                                                    AS copy
    FROM raw.orders_marketplace
)

SELECT * FROM web
UNION ALL
SELECT * FROM marketplace;

CREATE OR REPLACE TEMP TABLE clean_orders AS
SELECT
    o.*,
    o.order_date BETWEEN DATE '2025-04-01' AND DATE '2026-03-31'    AS in_fy26,
    if(o.currency = 'INR', 1, fx.inr_per_unit)                      AS inr_per_unit
FROM stg.orders AS o
ASOF LEFT JOIN stg.fx_rates AS fx
    ON  fx.currency = o.currency
    AND fx.rate_date <= o.order_date;

WITH steps (step, what_changes, total) AS (
    SELECT 0, 'Marketing''s number, rebuilt', sum(amount)
    FROM headers WHERE in_fy26_as_exported AND NOT is_yyyymmdd

    UNION ALL
    SELECT 1, 'Add marketplace orders dated yyyy/mm/dd', sum(amount)
    FROM headers WHERE in_fy26_as_exported

    UNION ALL
    SELECT 2, 'Remove orders exported twice', sum(amount)
    FROM headers WHERE in_fy26_as_exported AND copy = 1

    UNION ALL
    SELECT 3, 'Correct wrong totals (pence, missed discounts)', sum(o.expected_total)
    FROM headers AS h JOIN clean_orders AS o USING (order_key)
    WHERE h.in_fy26_as_exported AND h.copy = 1

    UNION ALL
    SELECT 4, 'Use India dates and repair impossible ones', sum(expected_total)
    FROM clean_orders WHERE in_fy26

    UNION ALL
    SELECT 5, 'Convert pounds and dollars to rupees', sum(expected_total * inr_per_unit)
    FROM clean_orders WHERE in_fy26

    UNION ALL
    SELECT 6, 'Remove cancelled and pending orders', sum(expected_total * inr_per_unit)
    FROM clean_orders WHERE in_fy26 AND order_status IN ('Delivered', 'Shipped', 'Returned')

    UNION ALL
    SELECT 7, 'Remove internal test accounts', sum(expected_total * inr_per_unit)
    FROM clean_orders WHERE in_fy26 AND is_valid_order

    UNION ALL
    SELECT 8, 'Remove shipping: this is Net Sales', sum(net_sales_inr)
    FROM rpt.fact_sales JOIN rpt.dim_date ON date = order_date WHERE fiscal_year = 'FY26'

    UNION ALL
    SELECT 9, 'Take off refunds: this is Net Revenue',
           (SELECT sum(net_sales_inr) FROM rpt.fact_sales JOIN rpt.dim_date ON date = order_date WHERE fiscal_year = 'FY26')
         - (SELECT sum(refund_inr) FROM rpt.fact_refunds JOIN rpt.dim_date ON date = return_date WHERE fiscal_year = 'FY26')
)

SELECT
    step,
    what_changes,
    round(total - lag(total) OVER (ORDER BY step))::BIGINT          AS change_inr,
    round(total)::BIGINT                                            AS total_inr
FROM steps
ORDER BY step;

-- Does the ranking survive if the currency step comes last instead?
SELECT
    round(sum(f.net_sales_inr) - sum(l.quantity * l.unit_price - l.line_discount))::BIGINT
                                                                    AS currency_effect_on_net_sales_alone
FROM rpt.fact_sales AS f
JOIN stg.order_lines AS l USING (line_id)
JOIN rpt.dim_date ON date = f.order_date
WHERE fiscal_year = 'FY26';
