-- 08_rpt_dimensions: the tables the report slices by.

CREATE SCHEMA IF NOT EXISTS rpt;

-- Whole financial years, because Power BI's time intelligence needs unbroken dates.
-- FY27 is here because one order falls on 1 April 2026 once it is in India time.
CREATE OR REPLACE TABLE rpt.dim_date AS
WITH days AS (
    SELECT unnest(generate_series(DATE '2024-04-01', DATE '2027-03-31', INTERVAL 1 DAY))::DATE AS date
),

fiscal AS (
    -- Shift back three months and April to March lines up with a calendar year.
    SELECT date, (date - INTERVAL 3 MONTH)::DATE AS shifted
    FROM days
)

SELECT
    date,
    'FY' || right((year(shifted) + 1)::VARCHAR, 2)  AS fiscal_year,
    year(shifted) + 1                               AS fy_number,
    'Q' || quarter(shifted)                         AS fiscal_quarter,
    (month(date) + 8) % 12 + 1                      AS fy_month_number,
    strftime(date, '%b')                            AS month_name,
    strftime(date, '%b-%y')                         AS month_label,
    date_trunc('month', date)::DATE                 AS month_start,
    year(date) * 100 + month(date)                  AS year_month
FROM fiscal;

CREATE OR REPLACE TABLE rpt.dim_region AS
SELECT *
FROM (
    VALUES
        ('India', 'India', 'IN', 'INR', 1),
        ('UK',    'UK',    'GB', 'GBP', 2),
        ('US',    'US',    'US', 'USD', 3)
) AS t (region_key, region_name, country_code, currency, sort_order);

CREATE OR REPLACE TABLE rpt.dim_channel AS
SELECT *
FROM (VALUES ('Web', 1), ('Marketplace', 2)) AS t (channel, sort_order);

CREATE OR REPLACE TABLE rpt.dim_product AS
SELECT
    product_sku                                     AS product_key,
    product_sku,
    product_name,
    category,
    is_in_catalogue
FROM stg.products;

-- No names or emails: the report doesn't need them, and region security
-- doesn't filter this table.
CREATE OR REPLACE TABLE rpt.dim_customer AS
SELECT
    customer_id                                     AS customer_key,
    crm_region,
    true                                            AS is_in_crm
FROM stg.customers
-- One row per merged customer: keep the account the duplicates point at.
WHERE customer_id = customer_key
  AND NOT is_test_account

UNION ALL

SELECT DISTINCT
    customer_id,
    'Unknown',
    false
FROM stg.orders
WHERE customer_id NOT IN (SELECT customer_id FROM stg.customers);
