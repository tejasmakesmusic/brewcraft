"""Build docs/cfo_memo.pdf from docs/cfo_memo.md, and check it still fits one page.

    python docs/build_memo_pdf.py
"""

import html
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import pypdf

DOCS = Path(__file__).parent
MD_FILE = DOCS / "cfo_memo.md"
PDF_FILE = DOCS / "cfo_memo.pdf"

# Headless Edge prints the page; every Windows machine I'd hand this to has it.
EDGE = shutil.which("msedge") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

STYLE = """
    @page { size: A4; margin: 14mm 15mm; }
    body { font: 9.5pt/1.4 "Segoe UI", sans-serif; color: #222; }
    h1 { font-size: 15pt; margin: 0 0 2.5mm; }
    h2 { font-size: 11pt; margin: 3.5mm 0 1.5mm; padding-bottom: 1mm; border-bottom: 0.7pt solid #bbb; }
    p { margin: 0 0 2.2mm; }
    table { border-collapse: collapse; width: 100%; margin: 0 0 2.5mm; font-size: 9pt; }
    th, td { padding: 1.1mm 2.5mm 1.1mm 0; border-bottom: 0.5pt solid #ccc; }
    th { border-bottom: 0.9pt solid #555; }
    th.right, td.right { text-align: right; }
    ol, ul { margin: 0 0 2.5mm; padding-left: 6mm; }
    li { margin-bottom: 1mm; }
"""


def inline(text):
    """**bold** is the only inline markup the memo uses."""
    parts = []
    for i, part in enumerate(text.split("**")):
        parts.append(f"<strong>{html.escape(part)}</strong>" if i % 2 else html.escape(part))
    return "".join(parts)


def table_html(rows):
    # The separator row decides alignment: |---:| means right-aligned.
    align = ["right" if cell.strip().endswith(":") else "left"
             for cell in rows[1].strip("|").split("|")]

    def cells(row, tag):
        return "".join(
            f'<{tag} class="{side}">{inline(cell.strip())}</{tag}>'
            for cell, side in zip(row.strip("|").split("|"), align))

    body = "".join(f"<tr>{cells(row, 'td')}</tr>" for row in rows[2:])
    return f"<table><tr>{cells(rows[0], 'th')}</tr>{body}</table>"


def to_html(markdown):
    """Cover the memo's markdown and nothing more: headings, tables, lists, bold."""
    lines = markdown.splitlines()
    blocks = []
    i = 0
    while i < len(lines):
        line = lines[i]
        if not line.strip():
            i += 1
        elif line.startswith("# "):
            blocks.append(f"<h1>{inline(line[2:].strip())}</h1>")
            i += 1
        elif line.startswith("## "):
            blocks.append(f"<h2>{inline(line[3:].strip())}</h2>")
            i += 1
        elif line.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(lines[i])
                i += 1
            blocks.append(table_html(rows))
        elif re.match(r"\d+\. ", line):
            items = []
            while i < len(lines) and re.match(r"\d+\. ", lines[i]):
                items.append(f"<li>{inline(re.sub(r'^\d+\. ', '', lines[i]).strip())}</li>")
                i += 1
            blocks.append(f"<ol>{''.join(items)}</ol>")
        elif line.startswith("- "):
            items = []
            while i < len(lines) and lines[i].startswith("- "):
                items.append(f"<li>{inline(lines[i][2:].strip())}</li>")
                i += 1
            blocks.append(f"<ul>{''.join(items)}</ul>")
        else:
            text = []
            while (i < len(lines) and lines[i].strip()
                   and not lines[i].startswith(("#", "|", "- "))
                   and not re.match(r"\d+\. ", lines[i])):
                text.append(lines[i].strip())
                i += 1
            blocks.append(f"<p>{inline(' '.join(text))}</p>")
    return "\n".join(blocks)


def print_pdf(html_file, pdf_file):
    pdf_file.unlink(missing_ok=True)  # so a failed run can't leave the last run's memo behind
    with tempfile.TemporaryDirectory() as work:
        # Headless Edge insists on a profile; give it a throwaway one.
        try:
            subprocess.run(
                [EDGE, "--headless=new", "--disable-gpu",
                 f"--user-data-dir={Path(work) / 'profile'}", "--no-pdf-header-footer",
                 f"--print-to-pdf={pdf_file}", html_file.as_uri()],
                capture_output=True, timeout=60,
            )
        except subprocess.TimeoutExpired:
            sys.exit("Edge did not finish printing within 60 seconds")


def strip_print_time(pdf_file, title):
    """Edge stamps the time of the print into the file, so two rebuilds would differ
    in bytes and git would report a change where there is none. Rewrite without the
    dates, and with the memo's own title rather than the temp file's name."""
    reader = pypdf.PdfReader(pdf_file)
    writer = pypdf.PdfWriter()
    writer.append(reader)
    writer.add_metadata({"/Title": title,
                         "/Producer": (reader.metadata or {}).get("/Producer", "")})
    with pdf_file.open("wb") as fh:
        writer.write(fh)


def main():
    # The memo is full of rupee signs, and Windows consoles print them badly.
    sys.stdout.reconfigure(encoding="utf-8")
    if not Path(EDGE).exists():
        sys.exit("could not find Edge, which prints the PDF")

    markdown = MD_FILE.read_text(encoding="utf-8")
    body = to_html(markdown)
    with tempfile.TemporaryDirectory() as work:
        page = Path(work) / "memo.html"
        page.write_text(
            f"<!doctype html><html><head><meta charset='utf-8'>"
            f"<style>{STYLE}</style></head><body>{body}</body></html>",
            encoding="utf-8")
        print_pdf(page, PDF_FILE)

    if not PDF_FILE.exists():
        sys.exit("Edge printed no PDF")
    strip_print_time(PDF_FILE, markdown.splitlines()[0].lstrip("# ").strip())
    pages = len(pypdf.PdfReader(PDF_FILE).pages)
    if pages != 1:
        sys.exit(f"the memo now spans {pages} pages")
    print("cfo_memo.pdf rebuilt, still one page")


if __name__ == "__main__":
    main()
