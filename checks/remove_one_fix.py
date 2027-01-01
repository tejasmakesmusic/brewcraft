"""What does each data fix protect, and would the tests notice if it went missing?

    python checks/remove_one_fix.py

Takes one fix out of a temporary copy of the repo, rebuilds, and reports how far
Net Revenue moves and which tests fail. The impact column in
docs/data_quality_log.md comes from here.
"""

import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import duckdb

ROOT = Path(__file__).parents[1]

# (what goes wrong, script, text to replace, replacement)
FIXES = [
    ("pounds and dollars added as rupees", "09_rpt_facts.sql",
     "fx.inr_per_unit", "1"),
    ("marketplace status words not mapped", "05_stg_orders.sql",
     "WHEN 'completed'  THEN 'Delivered'", ""),
    ("orders joined on number only", "09_rpt_facts.sql",
     "USING (order_key)", "ON split_part(o.order_key, '-', 2) = split_part({alias}.order_key, '-', 2)"),
    ("web status variants not matched", "05_stg_orders.sql",
     "lower(trim(status)) ", "if(status IN ('Delivered', 'Shipped', 'Returned'), lower(status), 'cancelled') "),
    ("only WEB and MKT spellings matched", "06_stg_order_lines.sql",
     "CASE upper(source_system) WHEN 'WEB' THEN 'WEB-' ELSE 'MKT-' END",
     "CASE source_system WHEN 'WEB' THEN 'WEB-' WHEN 'MKT' THEN 'MKT-' END"),
    ("prices 100x too high", "06_stg_order_lines.sql",
     "WHEN l.raw_price > 20 * u.usual_price THEN l.raw_price / 100", "WHEN false THEN NULL"),
    ("GBP rates upside down", "02_stg_fx.sql",
     "round(1 / raw_rate, 6)", "raw_rate"),
    ("USD rates of zero", "02_stg_fx.sql",
     "WHERE raw_rate > 0", "WHERE raw_rate > 0 OR currency = 'USD'"),
    ("08:00 rates used, not the 16:00 correction", "02_stg_fx.sql",
     "ORDER BY published_at DESC", "ORDER BY published_at"),
    ("yyyy/mm/dd marketplace dates not read", "05_stg_orders.sql",
     "try_strptime(OrderDate, '%Y/%m/%d')", "NULL"),
    ("1900 and future dates kept", "05_stg_orders.sql",
     "last_value(usable_ts IGNORE NULLS) OVER (ORDER BY order_number)", "order_ts_utc"),
    ("UTC not moved to India time", "05_stg_orders.sql",
     "INTERVAL '5 hours 30 minutes'", "INTERVAL '0 hours'"),
    ("web orders exported twice", "05_stg_orders.sql",
     "SELECT DISTINCT\n        'WEB-'", "SELECT\n        'WEB-'"),
    ("old marketplace snapshot kept", "05_stg_orders.sql",
     "ORDER BY ExtractedAt::TIMESTAMP DESC", "ORDER BY ExtractedAt::TIMESTAMP"),
    ("lines exported twice", "06_stg_order_lines.sql",
     "SELECT DISTINCT\n        line_id", "SELECT\n        line_id"),
    ("missing prices counted as zero", "06_stg_order_lines.sql",
     "(header_subtotal - sum(quantity * unit_price) OVER (PARTITION BY order_key)) / quantity,\n        header_subtotal / quantity", "0"),
    ("negative quantities kept", "06_stg_order_lines.sql",
     "abs(l.raw_quantity) ", "l.raw_quantity "),
    ("zero-quantity lines kept", "06_stg_order_lines.sql",
     "WHERE l.raw_quantity <> 0", ""),
    ("test accounts counted", "05_stg_orders.sql",
     "AND NOT coalesce(c.is_test_account, false)", ""),
    ("cancelled and pending counted", "05_stg_orders.sql",
     "'Shipped', 'Returned')", "'Shipped', 'Returned', 'Cancelled', 'Pending')"),
    ("orders without a CRM customer dropped", "05_stg_orders.sql",
     "LEFT JOIN stg.customers AS c", "JOIN stg.customers AS c"),
    ("uncatalogued products dropped", "09_rpt_facts.sql",
     "WHERE o.is_valid_order;", "WHERE o.is_valid_order AND l.product_sku IN (SELECT product_sku FROM raw.products);"),
    ("returns exported twice", "07_stg_returns.sql",
     "SELECT DISTINCT\n        return_id", "SELECT\n        return_id"),
    ("refunds 10x too high", "07_stg_returns.sql",
     "THEN m.raw_refund / 10", "THEN m.raw_refund"),
    ("refunds on cancelled orders counted", "09_rpt_facts.sql",
     "WHERE r.is_on_valid_order", "WHERE NOT o.is_test_account"),
]


def net_revenue(db_file):
    with duckdb.connect(str(db_file), read_only=True) as con:
        return dict(con.execute("""
            SELECT fiscal_year, sum(amount)::DOUBLE
            FROM (
                SELECT order_date AS date, net_sales_inr AS amount FROM rpt.fact_sales
                UNION ALL
                SELECT return_date, -refund_inr FROM rpt.fact_refunds
            )
            JOIN rpt.dim_date USING (date)
            GROUP BY fiscal_year
        """).fetchall())


def build(fix=None):
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder, "repo")
        shutil.copytree(ROOT, copy, ignore=shutil.ignore_patterns(".venv", ".git", "*.duckdb", "powerbi", "docs"))
        if fix:
            _, script, old, new = fix
            path = copy / "sql" / script
            sql = path.read_text(encoding="utf-8")
            if old not in sql:
                sys.exit(f"{script} no longer contains: {old}")
            if "{alias}" in new:
                # sales join from l, refunds join from r
                sales, refunds = sql.split("-- Grain: one row per returned line")
                sql = (sales.replace(old, new.format(alias="l"))
                       + "-- Grain: one row per returned line"
                       + refunds.replace(old, new.format(alias="r")))
            path.write_text(sql.replace(old, new), encoding="utf-8")
        (copy / "sql" / "10_export_powerbi.sql").unlink()  # not needed here, and slow
        run = subprocess.run([sys.executable, str(copy / "build.py")], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if "pass" not in run.stdout and "FAIL" not in run.stdout:
            return None, ["build stops"]
        failed = [line.split()[1][:2] for line in run.stdout.splitlines() if line.strip().startswith("FAIL")]
        return net_revenue(copy / "brewcraft.duckdb"), failed


if __name__ == "__main__":
    with ThreadPoolExecutor(8) as pool:
        correct, *results = pool.map(build, [None, *FIXES])
    print(f"{'change in Net Revenue, INR':<46}{'FY26':>14}{'FY25':>14}  failing tests")
    for (name, *_), (totals, failed) in zip(FIXES, results):
        change = [f"{totals.get(fy, 0) - correct[0][fy]:>14,.0f}" if totals else f"{'-':>14}" for fy in ("FY26", "FY25")]
        print(f"{name:<46}{''.join(change)}  {' '.join(failed) or 'NONE'}")
