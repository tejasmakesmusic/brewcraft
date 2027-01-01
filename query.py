"""Print the result of every query in a file.

    python query.py analysis/cfo_questions.sql
"""

import os
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).parent

if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sql_file = Path(sys.argv[1]).resolve()
    os.chdir(ROOT)
    with duckdb.connect("brewcraft.duckdb", read_only=True) as con:
        for statement in duckdb.extract_statements(sql_file.read_text(encoding="utf-8")):
            result = con.execute(statement)
            if statement.type == duckdb.StatementType.SELECT:
                print(result.df().to_string(index=False), end="\n\n")
