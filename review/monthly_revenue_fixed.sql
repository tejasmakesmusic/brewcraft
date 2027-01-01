-- Monthly revenue by region, corrected. Reads the reporting layer, where duplicates,
-- test accounts, status spellings, currencies and dates are already dealt with.
--
-- Sales and refunds are added up separately and only then joined. Joining the rows
-- first is what multiplied the original.

WITH sales AS (
    SELECT
        date_trunc('month', order_date)::DATE       AS month,
        region_key,
        sum(net_sales_inr)                          AS net_sales_inr,
        count(DISTINCT order_key)                   AS orders
    FROM rpt.fact_sales
    GROUP BY ALL
),

refunds AS (
    SELECT
        date_trunc('month', return_date)::DATE      AS month,
        region_key,
        sum(refund_inr)                             AS refunds_inr
    FROM rpt.fact_refunds
    GROUP BY ALL
)

SELECT
    month,
    region_key                                      AS region,
    round(coalesce(net_sales_inr, 0), 2)            AS net_sales_inr,
    round(coalesce(refunds_inr, 0), 2)              AS refunds_inr,
    round(coalesce(net_sales_inr, 0) - coalesce(refunds_inr, 0), 2)
                                                    AS net_revenue_inr,
    coalesce(orders, 0)                             AS orders,
    round(net_sales_inr / orders, 2)                AS aov_inr
FROM sales
-- A month can have refunds and no sales, so neither side may drop rows.
FULL JOIN refunds USING (month, region_key)
WHERE month >= DATE '2025-04-01'
  AND month <  DATE '2026-04-01'
ORDER BY month, region;
