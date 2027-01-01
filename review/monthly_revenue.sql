-- monthly_revenue.sql
-- Written by a teammate. Feeds the Marketing "Revenue Overview" dashboard.
-- Runs nightly against the raw tables loaded 1:1 from the CSV extracts.
-- TASK: review this as you would a pull request. Do NOT just rewrite it —
--       list each problem, why it matters, and the fix.

SELECT
    DATE_TRUNC('month', o.order_ts)            AS month,
    c.country                                  AS region,
    SUM(o.order_total)                         AS revenue,
    COUNT(o.order_id)                          AS orders,
    SUM(o.order_total) / COUNT(o.order_id)     AS aov,
    SUM(r.refund_amount)                       AS refunds
FROM orders_web o
JOIN customers c      ON c.customer_id = o.customer_id
JOIN order_items i    ON i.order_id    = o.order_id
LEFT JOIN returns r   ON r.order_id    = o.order_id
WHERE o.status = 'Delivered'
  AND o.order_ts BETWEEN '2025-04-01' AND '2026-03-31'
  AND r.reason <> 'Changed mind'
GROUP BY 1, 2
ORDER BY 1;
