"""Compare the open Power BI report with the SQL model, then try each security role.

    python build.py
    python checks/report_matches_sql.py      (Windows, with powerbi/Brewcraft.pbix open)

Compares sales, refunds and orders for every month, region and channel, and the target
for every month and region. Then connects as each role and lists what it can see.
"""

import json
import subprocess
import sys
import tempfile
from pathlib import Path

import duckdb

ROOT = Path(__file__).parents[1]

# Power BI Desktop runs a local Analysis Services engine on a random port.
# One PowerShell process answers every query, because starting it is the slow part.
RUN_DAX = r"""
param($JobFile)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
try { Add-Type -Path "$env:ProgramFiles\Microsoft Power BI Desktop\bin\Microsoft.PowerBI.AdomdClient.dll" } catch {}
$ErrorActionPreference = 'Stop'
$engine = Get-Process msmdsrv | Sort-Object StartTime | Select-Object -Last 1
$port = (Get-NetTCPConnection -OwningProcess $engine.Id -State Listen | Select-Object -First 1).LocalPort
$jobs = Get-Content -Raw -Encoding UTF8 $JobFile | ConvertFrom-Json
foreach ($job in $jobs) {
    $connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$port;$($job.role)")
    $connection.Open()
    $command = $connection.CreateCommand()
    $command.CommandText = $job.query
    $reader = $command.ExecuteReader()
    $rows = @(while ($reader.Read()) {
        , @(0..($reader.FieldCount - 1) | ForEach-Object { if ($reader.IsDBNull($_)) { $null } else { $reader.GetValue($_) } })
    })
    $connection.Close()
    ConvertTo-Json -Compress -Depth 3 -InputObject $rows
}
"""


def run_dax(jobs):
    """Takes (query, role) pairs and returns one list of rows for each."""
    with tempfile.TemporaryDirectory() as folder:
        script, job_file = Path(folder, "run.ps1"), Path(folder, "jobs.json")
        script.write_text(RUN_DAX, encoding="utf-8-sig")
        job_file.write_text(json.dumps([{"query": q, "role": r} for q, r in jobs]), encoding="utf-8-sig")
        run = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(script), str(job_file)],
            capture_output=True, encoding="utf-8",
        )
    if run.returncode:
        sys.exit(f"Could not query Power BI Desktop. Is the report open?\n{run.stderr}")
    return [json.loads(line) for line in run.stdout.splitlines()]


SALES_DAX = """
EVALUATE SUMMARIZECOLUMNS (
    'Date'[year_month], Region[region_key], Channel[channel],
    "sales", [Net Sales], "refunds", [Refunds Value], "orders", [Orders]
)"""

TARGET_DAX = """
EVALUATE SUMMARIZECOLUMNS ( 'Date'[year_month], Region[region_key], "target", [Target] )"""

ROLE_DAX = """
EVALUATE CALCULATETABLE (
    SUMMARIZECOLUMNS ( Region[region_key], "net_revenue", [Net Revenue], "target", [Target] ),
    'Date'[fiscal_year] = "FY26"
)"""

SALES_SQL = """
    SELECT year_month, region_key, channel,
           coalesce(sum(sales), 0)::DOUBLE, coalesce(sum(refunds), 0)::DOUBLE, count(DISTINCT order_key)
    FROM (
        SELECT order_date AS date, region_key, channel, order_key, net_sales_inr AS sales, NULL AS refunds
        FROM rpt.fact_sales
        UNION ALL
        SELECT return_date, region_key, channel, NULL, NULL, refund_inr
        FROM rpt.fact_refunds
    )
    JOIN rpt.dim_date USING (date)
    GROUP BY ALL"""

# The workbook as Finance wrote it, with the January revision to the US applied by hand,
# so this doesn't repeat the Power Query logic it is checking.
TARGETS_LAKH = {
    "India": [8.25, 8.25, 6.75, 9, 9, 9.25, 14, 12.25, 9.75, 9, 8.75, 8],
    "UK": [5.25, 5.75, 5, 5.5, 4.75, 5.5, 5.25, 5.5, 7, 4.75, 4.25, 6.25],
    "US": [4.75, 6, 6, 5.75, 2.75, 3.25, 3.5, 2.25, 4, 3, 3.5, 2.25],
}
FY26_MONTHS = [*range(202504, 202513), 202601, 202602, 202603]


def compare(name, report, expected):
    gaps = [
        key for key in report.keys() | expected.keys()
        if any(abs((a or 0) - (b or 0)) > 0.01 for a, b in zip(report.get(key, [0] * 3), expected.get(key, [0] * 3)))
    ]
    print(f"{name}: {len(expected)} cells compared, {len(gaps)} differ {gaps[:5] or ''}")
    return len(gaps)


if __name__ == "__main__":
    with duckdb.connect(str(ROOT / "brewcraft.duckdb"), read_only=True) as con:
        sql_sales = {tuple(row[:3]): row[3:] for row in con.execute(SALES_SQL).fetchall()}
    sql_targets = {
        (month, region): [lakhs * 100000]
        for region, year in TARGETS_LAKH.items()
        for month, lakhs in zip(FY26_MONTHS, year)
    }

    roles = ("India", "UK", "US")
    sales, targets, *seen_by_role = run_dax(
        [(SALES_DAX, ""), (TARGET_DAX, ""), *((ROLE_DAX, f"Roles={role}") for role in roles)]
    )

    problems = compare("sales, refunds, orders", {tuple(r[:3]): r[3:] for r in sales}, sql_sales)
    problems += compare("targets", {tuple(r[:2]): r[2:] for r in targets}, sql_targets)

    for role, visible in zip(roles, seen_by_role):
        print(f"role {role} sees:", ", ".join(f"{r[0]} {r[1] / 1e5:.2f} lakh, target {r[2] / 1e5:.2f}" for r in visible))
        problems += [r[0] for r in visible] != [role]
    sys.exit(1 if problems else 0)
