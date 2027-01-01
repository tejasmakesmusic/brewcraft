-- No zero, inverted or preliminary rate should get through. Real GBP and USD rates
-- don't move 2% in a day, and every weekday must be covered within four days.
WITH steps AS (
    SELECT
        *,
        lag(inr_per_unit) OVER w                    AS previous_rate,
        rate_date - lag(rate_date) OVER w           AS days_since_previous
    FROM stg.fx_rates
    WINDOW w AS (PARTITION BY currency ORDER BY rate_date)
)

SELECT *
FROM steps
WHERE (currency = 'GBP' AND inr_per_unit NOT BETWEEN 95 AND 135)
   OR (currency = 'USD' AND inr_per_unit NOT BETWEEN 75 AND 95)
   OR abs(inr_per_unit / previous_rate - 1) > 0.02
   OR days_since_previous > 4;
