-- 04_stg_customers: clean attributes, and point duplicate accounts at one customer.

CREATE OR REPLACE TABLE stg.customers AS
WITH cleaned AS (
    SELECT
        customer_id,
        trim(full_name)                     AS full_name,
        nullif(lower(trim(email)), '')      AS email,
        CASE lower(trim(country))
            WHEN 'in'             THEN 'India'
            WHEN 'ind'            THEN 'India'
            WHEN 'india'          THEN 'India'
            WHEN 'gb'             THEN 'UK'
            WHEN 'uk'             THEN 'UK'
            WHEN 'england'        THEN 'UK'
            WHEN 'united kingdom' THEN 'UK'
            WHEN 'us'             THEN 'US'
            WHEN 'usa'            THEN 'US'
            WHEN 'u.s.'           THEN 'US'
            WHEN 'united states'  THEN 'US'
        END                                 AS region,
        -- Three formats: ISO, dd/mm/yyyy, and Excel serial numbers.
        coalesce(
            try_strptime(signup_date, '%Y-%m-%d')::DATE,
            try_strptime(signup_date, '%d/%m/%Y')::DATE,
            DATE '1899-12-30' + try_cast(signup_date AS INTEGER)
        )                                   AS signup_date
    FROM raw.customers
)

SELECT
    customer_id,
    -- 80 C90xxx accounts share an email with an older account. Blank emails
    -- must not match each other, so those customers keep their own id.
    CASE
        WHEN email IS NULL THEN customer_id
        ELSE min(customer_id) OVER (PARTITION BY email)
    END                                     AS customer_key,
    full_name,
    email,
    -- 25 countries are blank. A duplicate account sometimes knows the answer.
    coalesce(
        region,
        CASE WHEN email IS NOT NULL THEN max(region) OVER (PARTITION BY email) END,
        'Unknown'
    )                                       AS crm_region,
    signup_date,
    -- The extract was taken on 1 April 2026.
    signup_date > DATE '2026-04-01'         AS has_future_signup,
    coalesce(email LIKE '%@brewcraft.test', false)
                                            AS is_test_account
FROM cleaned;
