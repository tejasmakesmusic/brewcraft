"""Draw the chart in the README: Marketing's number to FY26 Net Revenue.

    python build.py
    python docs/build_bridge_chart.py

The figures come from analysis/marketing_bridge.sql, so the chart cannot drift from the SQL.
"""

import os
from pathlib import Path

import duckdb

ROOT = Path(__file__).parents[1]
OUT = ROOT / "docs" / "images" / "marketing_bridge.svg"

# Steps of the bridge that get their own bar. The rest are added into one.
NAMED = {5: ("Pounds and dollars", "converted"),
         6: ("Cancelled and", "pending orders"),
         9: ("Refunds", "taken off")}


def read_steps():
    os.chdir(ROOT)
    sql = (ROOT / "analysis" / "marketing_bridge.sql").read_text(encoding="utf-8")
    with duckdb.connect("brewcraft.duckdb", read_only=True) as con:
        for statement in duckdb.extract_statements(sql):
            result = con.execute(statement)
            if result.description and result.description[0][0] == "step":
                return result.fetchall()
    raise SystemExit("marketing_bridge.sql returned no bridge")


def draw(steps):
    start, end = steps[0][3], steps[-1][3]
    changes = [(NAMED[s], change) for s, _, change, _ in steps if s in NAMED]
    other = end - start - sum(change for _, change in changes)
    bars = [(("Marketing's", "number"), 0, start, "#8a8fa8", f"{start / 1e5:.1f}")]
    running = start
    for label, change in changes + [(("Everything else,", "mostly shipping"), other)]:
        colour = "#5b4fe0" if change > 0 else "#d9534f"
        bars.append((label, running, running + change, colour, f"{change / 1e5:+.1f}"))
        running += change
    bars.append((("FY26 Net", "Revenue"), 0, end, "#25213f", f"{end / 1e5:.1f}"))

    top = max(max(a, b) for _, a, b, _, _ in bars)
    base, height = 340, 250
    y = lambda value: base - value / top * height
    svg = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 400" '
        'font-family="Segoe UI, Helvetica, Arial, sans-serif" fill="#25213f">',
        '<rect width="900" height="400" rx="8" fill="#ffffff"/>',
        "<title>From Marketing's number to FY26 Net Revenue, in lakh rupees</title>",
        '<text x="30" y="34" font-size="18" font-weight="600">'
        "From Marketing's number to FY26 Net Revenue</text>",
        '<text x="30" y="55" font-size="13" fill="#6b6f85">&#8377; lakh</text>',
        f'<line x1="30" y1="{base}" x2="870" y2="{base}" stroke="#c9cbd8"/>',
    ]
    for i, (label, a, b, colour, value) in enumerate(bars):
        x = 40 + i * 140
        upper = y(max(a, b))
        svg.append(f'<rect x="{x}" y="{upper:.1f}" width="120" height="{y(min(a, b)) - upper:.1f}" fill="{colour}"/>')
        svg.append(f'<text x="{x + 60}" y="{upper - 7:.1f}" font-size="14" font-weight="600" text-anchor="middle">{value}</text>')
        for line, words in enumerate(label):
            svg.append(f'<text x="{x + 60}" y="{base + 20 + line * 16}" font-size="12" text-anchor="middle">{words}</text>')
    OUT.write_text("\n".join(svg + ["</svg>"]) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    draw(read_steps())
