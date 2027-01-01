"""Rebuild the Brewcraft model from the raw files, then run the tests.

    python build.py

Each file in sql/ is one step and runs in name order. Each file in tests/ is a
query that should return no rows; any row it returns is a failure.
"""

import os
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).parent
DB_FILE = ROOT / "brewcraft.duckdb"


def run_steps(con):
    for script in sorted((ROOT / "sql").glob("*.sql")):
        con.execute(script.read_text(encoding="utf-8"))
        print(f"  built  {script.name}")


def run_tests(con):
    failures = 0
    for test in sorted((ROOT / "tests").glob("*.sql")):
        bad_rows = con.sql(test.read_text(encoding="utf-8"))
        count = len(bad_rows.fetchall())
        print(f"  {'FAIL' if count else 'pass'}   {test.name}")
        if count:
            failures += 1
            print(bad_rows.limit(10))
    return failures


if __name__ == "__main__":
    # Windows consoles can't print DuckDB's table borders by default, and the crash
    # used to hide every failure after the first.
    sys.stdout.reconfigure(encoding="utf-8")
    os.chdir(ROOT)  # the SQL uses paths relative to the repo

    # Start from nothing, so a pass never depends on leftovers from an old run.
    DB_FILE.unlink(missing_ok=True)
    with duckdb.connect(str(DB_FILE)) as con:
        run_steps(con)
        failed = run_tests(con)
    sys.exit(1 if failed else 0)
