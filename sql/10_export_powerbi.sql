-- 10_export_powerbi: CSV copies of the reporting layer. Power BI has no built-in
-- DuckDB connector, and this way nobody needs a driver to refresh the report.

COPY (SELECT * FROM rpt.dim_date     ORDER BY date)         TO 'powerbi/data/dim_date.csv'     (HEADER);
COPY (SELECT * FROM rpt.dim_region   ORDER BY sort_order)   TO 'powerbi/data/dim_region.csv'   (HEADER);
COPY (SELECT * FROM rpt.dim_channel  ORDER BY sort_order)   TO 'powerbi/data/dim_channel.csv'  (HEADER);
COPY (SELECT * FROM rpt.dim_product  ORDER BY product_key)  TO 'powerbi/data/dim_product.csv'  (HEADER);
COPY (SELECT * FROM rpt.dim_customer ORDER BY customer_key) TO 'powerbi/data/dim_customer.csv' (HEADER);
COPY (SELECT * FROM rpt.fact_sales   ORDER BY line_id)      TO 'powerbi/data/fact_sales.csv'   (HEADER);
COPY (SELECT * FROM rpt.fact_refunds ORDER BY return_id)    TO 'powerbi/data/fact_refunds.csv' (HEADER);
