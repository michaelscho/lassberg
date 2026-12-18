#!/usr/bin/env python3
"""Puts the pages of machine-transcribed letters into reading order.

Some Donaueschingen letters to Elisabeth zu Fürstenberg were scanned out of reading order: a nested
bifolium was scanned inside the outer one (scans 1, 2, 7, 8 are sheet I, scans 3-6 sheet II), or
the second page came first. The page order was proposed per letter by a text-only Gemini request
(build/htr/page_order_elisabeth.json) and every join was checked by hand on 2026-12-18; only the
accepted orders are listed in ORDERS.

The script reorders the page blocks (<p><pb n="N" .../> ... </p>) inside <div type="original">
of the letter file and numbers pb/@n in reading order (1, 2, 3, ...). The scan of a page is named by
pb/@corresp (data/pagexml/<letter>/<letter>_NNN.xml, NNN = scan number), which is kept, so the link
to the image and the PageXML stays right; the PageXML files are not touched. The lb/@xml:id values
keep the scan number, they are identifiers only. A <change>
entry records the order. Letters already in the given order are left alone. Without --write: dry run.

Usage:  python scripts/htr/reorder_pages.py [--write]
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
NESTED = "the inner bifolium was scanned inside the outer one"
ORDERS: dict[str, tuple[list[int], str]] = {
    "lassberg-letter-0090": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0093": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0109": ([2, 1], "the second page was scanned first"),
    "lassberg-letter-0153": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0162": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0168": ([1, 2, 15, 16, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
                             "the second half of sheet I was scanned after the other sheets"),
    "lassberg-letter-0169": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0171": ([1, 2, 15, 16, 3, 4, 5, 6, 7, 8, 13, 14, 9, 10, 11, 12],
                             "the second halves of sheets I and III were scanned after the other sheets"),
    "lassberg-letter-0172": ([1, 2, 7, 8, 3, 4, 5], NESTED),
    "lassberg-letter-0174": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
    "lassberg-letter-0175": ([1, 2, 7, 8, 3, 4, 5], NESTED),
    "lassberg-letter-0177": ([1, 2, 19, 20, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18],
                             "the outer bifolium (sheet 1) wrapped sheets 2-5"),
    "lassberg-letter-3270": ([1, 2, 7, 8, 3, 4, 5, 6], NESTED),
}
DATE = "2026-12-18"


def reorder(text: str, order: list[int], why: str) -> str | None:
    start = text.index("<div type=\"original\"")
    start = text.index(">", start) + 1
    end = text.index("</div>", start)
    inner = text[start:end]
    heads = list(re.finditer(r'^[ \t]*<p><pb n="\d+" corresp="[^"]*_(\d{3})\.xml"', inner, re.M))
    if not heads:
        raise ValueError("no page blocks")
    lead, tail_end = inner[:heads[0].start()], inner.rstrip()
    blocks = {}
    for i, m in enumerate(heads):
        stop = heads[i + 1].start() if i + 1 < len(heads) else len(tail_end)
        blocks[int(m.group(1))] = inner[m.start():stop].rstrip("\n")
    current = [int(m.group(1)) for m in heads]
    if sorted(current) != sorted(order):
        raise ValueError(f"pages {current} do not match order {order}")
    numbered = [int(n) for n in re.findall(r'<pb n="(\d+)"', inner)]
    if current == order and numbered == list(range(1, len(order) + 1)):
        return None
    body = [re.sub(r'<pb n="\d+"', f'<pb n="{i}"', blocks[n], count=1) for i, n in enumerate(order, 1)]
    new_inner = lead + "\n".join(body) + "\n" + inner[len(tail_end):].lstrip("\n")
    text = text[:start] + new_inner + text[end:]
    entry = (f'                <change when="{DATE}" who="#MiS" status="draft">Pages put into reading order '
             f'(scans {", ".join(map(str, order))}): {why}. pb/@n counts the pages in reading order, pb/@corresp names the scan.</change>\n')
    return text.replace("            </listChange>", entry + "            </listChange>", 1)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    for doc, (order, why) in ORDERS.items():
        f = REPO / "data/letters" / f"{doc}.xml"
        new = reorder(f.read_text(encoding="utf-8"), order, why)
        if new is None:
            print(f"  {doc}: already in reading order")
            continue
        print(f"  {doc}: -> {order}")
        if a.write:
            f.write_text(new, encoding="utf-8")
    print("written" if a.write else "dry run")


if __name__ == "__main__":
    main()
