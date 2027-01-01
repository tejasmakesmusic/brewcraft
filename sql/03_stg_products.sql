-- 03_stg_products: one row per SKU, including SKUs that were sold but never catalogued.

CREATE OR REPLACE TABLE stg.products AS
WITH current_version AS (
    -- Three SKUs appear twice with an old and a new price.
    SELECT *
    FROM raw.products
    QUALIFY row_number() OVER (
        PARTITION BY product_sku
        ORDER BY updated_at::TIMESTAMP DESC
    ) = 1
),

all_skus AS (
    SELECT product_sku FROM current_version
    UNION
    SELECT product_sku FROM raw.order_items
)

SELECT
    product_sku,
    coalesce(trim(p.product_name), 'Not in catalogue (' || product_sku || ')')
                                    AS product_name,
    -- The SKU prefix is the reliable category. The text column has typos,
    -- mixed case, short forms and one blank.
    CASE split_part(product_sku, '-', 2)
        WHEN 'BN' THEN 'Coffee Beans'
        WHEN 'GR' THEN 'Ground Coffee'
        WHEN 'EQ' THEN 'Equipment'
        WHEN 'ME' THEN 'Merchandise'
        WHEN 'SB' THEN 'Subscriptions'
    END                             AS category,
    p.product_sku IS NOT NULL       AS is_in_catalogue
FROM all_skus
LEFT JOIN current_version AS p USING (product_sku);
