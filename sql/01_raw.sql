-- 01_raw: load every extract exactly as received.
-- Everything lands as text so a bad date or number can't be silently coerced
-- or dropped here. Typing is staging's job.

CREATE SCHEMA IF NOT EXISTS raw;

CREATE OR REPLACE TABLE raw.customers AS
SELECT * FROM read_csv('data/raw/customers.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.products AS
SELECT * FROM read_csv('data/raw/products.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.orders_web AS
SELECT * FROM read_csv('data/raw/orders_web.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.orders_marketplace AS
SELECT * FROM read_csv('data/raw/orders_marketplace.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.order_items AS
SELECT * FROM read_csv('data/raw/order_items.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.returns AS
SELECT * FROM read_csv('data/raw/returns.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE raw.fx_rates AS
SELECT * FROM read_csv('data/raw/fx_rates.csv', header = true, all_varchar = true);
