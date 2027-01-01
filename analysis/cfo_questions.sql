-- Most numbers in docs/cfo_memo.md; the rest come from analysis/marketing_bridge.sql and
-- checks/remove_one_fix.py. Run with: python query.py analysis/cfo_questions.sql

INSTALL excel;
LOAD excel;

-- Sales on order date and refunds on return date, stacked so one date join serves both.
CREATE OR REPLACE TEMP VIEW movements AS
SELECT 'sale' AS kind, order_key, order_date AS date, order_date, product_key,
       region_key, channel, quantity, net_sales_inr AS amount
FROM rpt.fact_sales
UNION ALL
SELECT 'refund', order_key, return_date, order_date, product_key,
       region_key, channel, quantity, refund_inr
FROM rpt.fact_refunds;

CREATE OR REPLACE TEMP TABLE targets AS
WITH original AS (
    UNPIVOT (
        SELECT * EXCLUDE ("FY Total")
        FROM read_xlsx('data/raw/targets_FY26.xlsx', sheet = 'FY26 Targets', range = 'A5:N8', header = true)
    )
    ON COLUMNS(* EXCLUDE (Region)) INTO NAME month_label VALUE lakhs
),

revised AS (
    SELECT Region, "Month" AS month_label, "Revised (₹ lakhs)" AS lakhs
    FROM read_xlsx('data/raw/targets_FY26.xlsx', sheet = 'Revisions', header = true)
)

SELECT
    CASE o.Region WHEN 'United Kingdom' THEN 'UK' WHEN 'USA' THEN 'US' ELSE o.Region END
                                        AS region_key,
    o.month_label,
    coalesce(r.lakhs, o.lakhs)          AS target_lakh
FROM original AS o
LEFT JOIN revised AS r USING (Region, month_label);

-- Q1. Net Revenue against target, in lakhs
WITH monthly AS (
    SELECT
        region_key,
        month_label,
        sum(if(kind = 'sale', amount, -amount)) / 100000 AS net_revenue_lakh
    FROM movements
    JOIN rpt.dim_date USING (date)
    WHERE fiscal_year = 'FY26'
    GROUP BY ALL
)

SELECT
    coalesce(region_key, 'Total')                                       AS region,
    round(sum(net_revenue_lakh), 1)                                     AS net_revenue_lakh,
    round(sum(target_lakh), 1)                                          AS target_lakh,
    round(sum(net_revenue_lakh) - sum(target_lakh), 1)                  AS gap_lakh,
    round(100 * sum(net_revenue_lakh) / sum(target_lakh), 1)            AS attainment_pct,
    count(*) FILTER (WHERE net_revenue_lakh >= target_lakh)             AS region_months_on_target
FROM monthly
JOIN targets USING (region_key, month_label)
GROUP BY ROLLUP (region_key)
ORDER BY region_key NULLS LAST;

-- Q2. FY26 against FY25, by region and by channel
WITH yearly AS (
    SELECT
        region_key,
        channel,
        order_key,
        fiscal_year,
        kind,
        if(kind = 'sale', amount, -amount) / 100000                     AS lakh
    FROM movements
    JOIN rpt.dim_date USING (date)
)

SELECT
    coalesce(region_key, 'All')                                         AS region,
    coalesce(channel, 'All')                                            AS channel,
    round(sum(lakh) FILTER (WHERE fiscal_year = 'FY25'), 1)             AS fy25_lakh,
    round(sum(lakh) FILTER (WHERE fiscal_year = 'FY26'), 1)             AS fy26_lakh,
    round(100 * (sum(lakh) FILTER (WHERE fiscal_year = 'FY26')
               / sum(lakh) FILTER (WHERE fiscal_year = 'FY25') - 1), 1) AS growth_pct,
    count(DISTINCT order_key) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY25')
                                                                        AS fy25_orders,
    count(DISTINCT order_key) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY26')
                                                                        AS fy26_orders,
    round(100000 * sum(lakh) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY25')
        / count(DISTINCT order_key) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY25'))
                                                                        AS fy25_aov,
    round(100000 * sum(lakh) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY26')
        / count(DISTINCT order_key) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY26'))
                                                                        AS fy26_aov
FROM yearly
GROUP BY CUBE (region_key, channel)
ORDER BY region_key NULLS FIRST, channel NULLS FIRST;

-- Q2. US orders before and after August, first orders against repeat orders
WITH us_orders AS (
    SELECT DISTINCT
        order_key,
        customer_key,
        order_date,
        order_date = min(order_date) OVER (PARTITION BY customer_key)   AS is_first_order
    FROM rpt.fact_sales
    WHERE region_key = 'US'
)

SELECT
    fiscal_year,
    if(fy_month_number <= 4, 'Apr-Jul', 'Aug-Mar')                      AS period,
    count(*)                                                            AS orders,
    count(*) FILTER (WHERE is_first_order)                              AS first_orders,
    count(*) FILTER (WHERE NOT is_first_order)                          AS repeat_orders,
    count(DISTINCT customer_key)                                        AS active_customers
FROM us_orders
JOIN rpt.dim_date ON date = order_date
GROUP BY ALL
ORDER BY period, fiscal_year;

-- Q2. UK and US Net Sales in their own currency, to take the exchange rate out
SELECT
    o.currency,
    d.fiscal_year,
    round(sum(l.quantity * l.unit_price - l.line_discount))             AS net_sales_local,
    round(sum(f.net_sales_inr) / sum(l.quantity * l.unit_price - l.line_discount), 2)
                                                                        AS average_rate
FROM rpt.fact_sales AS f
JOIN stg.order_lines AS l USING (line_id)
JOIN stg.orders AS o ON o.order_key = f.order_key
JOIN rpt.dim_date AS d ON d.date = f.order_date
WHERE o.currency <> 'INR'
  AND d.fiscal_year <> 'FY27'
GROUP BY ALL
ORDER BY ALL;

-- Q3. Return rate by category, then the five highest products
SELECT
    coalesce(category, 'All')                                           AS category,
    round(100 * sum(amount) FILTER (WHERE kind = 'refund' AND fiscal_year = 'FY25')
              / sum(amount) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY25'), 1)
                                                                        AS fy25_rate_pct,
    round(100 * sum(amount) FILTER (WHERE kind = 'refund' AND fiscal_year = 'FY26')
              / sum(amount) FILTER (WHERE kind = 'sale' AND fiscal_year = 'FY26'), 1)
                                                                        AS fy26_rate_pct,
    round(sum(amount) FILTER (WHERE kind = 'refund' AND fiscal_year = 'FY26'))
                                                                        AS fy26_refunds_inr
FROM movements
JOIN rpt.dim_date USING (date)
JOIN rpt.dim_product USING (product_key)
GROUP BY ROLLUP (category)
ORDER BY fy26_rate_pct DESC;

SELECT
    product_name,
    round(100 * sum(amount) FILTER (WHERE kind = 'refund')
              / sum(amount) FILTER (WHERE kind = 'sale'), 1)            AS fy26_rate_pct,
    sum(quantity) FILTER (WHERE kind = 'refund')                        AS units_returned,
    sum(quantity) FILTER (WHERE kind = 'sale')                          AS units_sold,
    round(sum(amount) FILTER (WHERE kind = 'refund'))                   AS refunds_inr
FROM movements
JOIN rpt.dim_date USING (date)
JOIN rpt.dim_product USING (product_key)
WHERE fiscal_year = 'FY26'
GROUP BY ALL
ORDER BY fy26_rate_pct DESC
LIMIT 5;

-- Q3. Burr Grinder Pro by when it was sold. The "burr misalignment" returns all come
-- from units sold between 4 October and 8 December 2025.
SELECT
    CASE
        WHEN order_date < DATE '2025-10-04'  THEN '1. before 4 Oct 2025'
        WHEN order_date <= DATE '2025-12-08' THEN '2. 4 Oct to 8 Dec 2025'
        ELSE '3. after 8 Dec 2025'
    END                                                                 AS sold_in,
    sum(quantity) FILTER (WHERE kind = 'sale')                          AS units_sold,
    sum(quantity) FILTER (WHERE kind = 'refund')                        AS units_returned,
    round(sum(amount) FILTER (WHERE kind = 'refund'))                   AS refunds_inr
FROM movements
WHERE product_key = 'BC-EQ-03'
GROUP BY ALL
ORDER BY sold_in;

SELECT reason, count(*) AS returns, round(sum(refund_inr)) AS refunds_inr,
       min(order_date) AS first_sold, max(order_date) AS last_sold, min(return_date) AS first_returned
FROM rpt.fact_refunds
WHERE product_key = 'BC-EQ-03'
GROUP BY reason
ORDER BY returns DESC;
