-- 02_stg_fx: one usable rate per currency per business day.

CREATE SCHEMA IF NOT EXISTS stg;

CREATE OR REPLACE TABLE stg.fx_rates AS
WITH typed AS (
    SELECT
        from_currency               AS currency,
        rate_date::DATE             AS rate_date,
        published_at::TIMESTAMP     AS published_at,
        rate::DECIMAL(18, 6)        AS raw_rate
    FROM raw.fx_rates
),

-- Twelve currency-days have an 08:00 rate about 3% off and a 16:00 correction.
-- The definition says "latest published", so the later one wins.
latest AS (
    SELECT *
    FROM typed
    QUALIFY row_number() OVER (
        PARTITION BY currency, rate_date
        ORDER BY published_at DESC
    ) = 1
)

SELECT
    currency,
    rate_date,
    -- GBP was published upside down (INR->GBP) through January 2025.
    CASE
        WHEN raw_rate < 1 THEN round(1 / raw_rate, 6)
        ELSE raw_rate
    END::DECIMAL(18, 6)             AS inr_per_unit,
    raw_rate < 1                    AS was_inverted
FROM latest
-- Two USD days were published as 0. Dropping them lets the "on or before"
-- join fall back to the previous business day by itself.
WHERE raw_rate > 0;
