#!/usr/bin/env python3
"""Imports the results of a Gemini rerun (scripts/htr/gemini_rerun.py) into the edition.

Input: build/htr/rerun/<run>/
  pages.tsv            key, letter, scan of every page sent
  pages/<key>.txt      Gemini text (empty = page without writing of its own)
  images/<key>.xml     Kraken PageXML (segmentation + draft text, dh-unibe/kraken-german-xix-blb-v1)
                       on the JPEG derivative images/<key>.jpg

Per page the Gemini lines are aligned to the Kraken lines (monotone alignment by similarity), and a
PageXML with the Gemini text on the matched lines is written to data/pagexml/<letter>/<key>.xml.

Two cases:
  * letter without a letter file: a new letter file is written with the TEI skeleton of
    scripts/htr/import_production.py (resp="#kraken #gemini", status draft, no <rs>), and the
    register gets <note type="transcription" subtype="own" ana="unchecked">.
  * letter file written by import_production.py (resp="#kraken #gemini"): each new page is inserted
    as <p><pb n="N"/>…</p> at its place in the page order, and a <change> entry records the pages.
    Pages that the file already has are never replaced. Files without that marker are skipped.

Agreement check: a page is used only if its Gemini text reaches a similarity of MIN_AGREEMENT with
the Kraken or the German Genius draft (texts under 40 characters, e.g. a docket "No 1", pass
without it). Rejected pages of a new letter become
<gap reason="not-transcribed" unit="page">, in an existing letter they are left out.

Provenance: model and run date come from --model and --run-date, so the files do not claim to be
the production run of 2026-11-28. Without --write: dry run.

Usage:
  python scripts/htr/import_rerun.py --run 2026-12-18 --model gemini-4-carbon [--write] [--only ID ...]
Afterwards: python scripts/sync_letter_status.py --write, then rebuild the website.
"""
from __future__ import annotations

import argparse
import copy
import csv
import datetime
import re
import sys
from pathlib import Path
from xml.sax.saxutils import escape, quoteattr

from lxml import etree
from rapidfuzz import fuzz

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_production as ip  # noqa: E402

REPO = ip.REPO
PAGE_NS = "http://schema.primaresearch.org/PAGE/gts/pagecontent/2019-07-15"


def clean(text: str) -> list[str]:
    text = re.sub(r"^```\w*\n|```\s*$", "", text.strip())
    lines = [l.strip() for l in text.splitlines()]
    lines = [l for l in lines if l and l not in ("<<EMPTY>>",)]
    return lines


def agreement(wd: Path, key: str, lines: list[str]) -> tuple[float, str]:
    """Best similarity (0-100) of the Gemini page text with an independent draft: Kraken
    (images/<key>.xml) or Transkribus German Genius (gg/<key>.txt). A fluent text that no draft
    supports is usually invented on a page too faint to read."""
    norm = lambda t: re.sub(r"\s+", " ", t).strip()
    g = norm(" ".join(lines))
    best, src = 0.0, "no draft"
    kx = wd / "images" / f"{key}.xml"
    drafts = []
    if kx.exists():
        drafts.append(("kraken", " ".join(t for t in (
            (tl.findtext("./{*}TextEquiv/{*}Unicode") or "") for tl in etree.parse(str(kx)).iter("{*}TextLine")))))
    gg = wd / "gg" / f"{key}.txt"
    if gg.exists():
        drafts.append(("german-genius", gg.read_text(encoding="utf-8")))
    for name, d in drafts:
        d = norm(d)
        if d:
            s = fuzz.ratio(g, d)
            if s > best:
                best, src = s, name
    return best, src


MIN_AGREEMENT = 55


def sources(doc: str) -> list[str]:
    """Source folder of every page in Digitalisate_sortiert/<doc>/quelle.json, in page order.
    Pages from another source than page 1 are a second exemplar of the same letter."""
    import json
    q = REPO / "Digitalisate_sortiert" / doc / "quelle.json"
    if not q.exists():
        return []
    return [d.split("/")[0] for d in json.loads(q.read_text(encoding="utf-8")).get("dateien", [])]


def align(gem: list[str], kr: list[str]) -> list[int | None]:
    """Monotone alignment: for each Gemini line the index of its Kraken line or None."""
    n, m = len(gem), len(kr)
    sim = [[fuzz.ratio(g, k) for k in kr] for g in gem]
    score = [[0.0] * (m + 1) for _ in range(n + 1)]
    move = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            best, mv = score[i - 1][j], 1          # skip Gemini line
            if score[i][j - 1] > best:
                best, mv = score[i][j - 1], 2      # skip Kraken line
            s = sim[i - 1][j - 1]
            if s >= 40 and score[i - 1][j - 1] + s > best:
                best, mv = score[i - 1][j - 1] + s, 3
            score[i][j], move[i][j] = best, mv
    out: list[int | None] = [None] * n
    i, j = n, m
    while i and j:
        mv = move[i][j]
        if mv == 3:
            out[i - 1] = j - 1
            i, j = i - 1, j - 1
        elif mv == 1:
            i -= 1
        else:
            j -= 1
    return out


def page_xml(kraken_xml: Path, scan_name: str, gem: list[str], model: str, run_date: str):
    """PageXML with Gemini text on the aligned Kraken lines; returns (bytes, {gemini idx: line id})."""
    tree = etree.parse(str(kraken_xml))
    root = tree.getroot()
    lines = list(root.iter("{*}TextLine"))
    kr_text = []
    for tl in lines:
        u = tl.find("./{*}TextEquiv/{*}Unicode")
        kr_text.append((u.text or "").strip() if u is not None else "")
    mapping = align(gem, kr_text)
    ids = {}
    for tl in lines:  # drop Kraken word/glyph levels and its text
        for el in list(tl):
            if etree.QName(el).localname in ("Word", "TextEquiv"):
                tl.remove(el)
    for gi, kj in enumerate(mapping):
        if kj is None:
            continue
        tl = lines[kj]
        ns = etree.QName(tl).namespace
        te = etree.SubElement(tl, f"{{{ns}}}TextEquiv")
        etree.SubElement(te, f"{{{ns}}}Unicode").text = gem[gi]
        tl.set("custom", (tl.get("custom", "") + f" alignment {{method:dp_monotone; gemini_idx:{gi}; "
                          f"sim:{fuzz.ratio(gem[gi], kr_text[kj]) / 100:.3f};}}").strip())
        if not tl.get("id"):
            tl.set("id", f"l_{kj}")
        ids[gi] = tl.get("id")
    for reg in root.iter("{*}TextRegion"):  # region text of Kraken would be stale
        for te in reg.findall("./{*}TextEquiv"):
            reg.remove(te)
    page = root.find(".//{*}Page")
    page.set("imageFilename", scan_name)
    md = root.find("./{*}Metadata")
    if md is not None:
        cr = md.find("./{*}Creator")
        if cr is not None:
            cr.text = (f"lassberg rerun {run_date}: kraken segmentation (blla) + "
                       f"kraken-german-xix-blb-v1 draft, text {model}")
    return etree.tostring(tree, xml_declaration=True, encoding="utf-8"), ids


def page_block(doc: str, n: int, stem: str, lines: list[str], ids: dict[int, str]) -> str:
    rows = [f'                <p><pb n="{n}" corresp="../pagexml/{doc}/{stem}.xml"/>']
    for i, line in enumerate(lines, 1):
        lid = ids.get(i - 1)
        rows.append(f'                    <lb xml:id="{doc}-{n}-{i}" n="{i}"'
                    + (f" corresp={quoteattr(lid)}" if lid else "") + f"/>{escape(line)}")
    rows[-1] += "</p>"
    return "\n".join(rows)


def provenance(text: str, model: str, run_date: str) -> str:
    """Rewrite the production-run wording of import_production.build_letter for this run."""
    text = text.replace("<name>gemini-4-argon (Batch API)</name>",
                        f"<name>{model} (Batch API), with drafts by Kraken "
                        f"(kraken-german-xix-blb-v1) and Transkribus (German Genius)</name>")
    text = text.replace("<name>Kraken (author-routed recognition models)</name>",
                        "<name>Kraken (blla segmentation, kraken-german-xix-blb-v1)</name>")
    text = re.sub(r"Texterkennung mit gemini-4-argon,(\s+)Lauf vom (2026-11-28|" + re.escape(run_date) + ")",
                  lambda m: f"Texterkennung mit {model},{m.group(1)}Lauf vom {run_date}", text)
    text = text.replace("gemini-4-argon text recognition", f"{model} text recognition")
    return text


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--run-date", default=None, help="default: the run name")
    ap.add_argument("--only", nargs="+")
    ap.add_argument("--exclude", nargs="+", default=[], help="letters handled by another run")
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    run_date = a.run_date or a.run
    wd = REPO / "build/htr/rerun" / a.run
    rows = list(csv.DictReader((wd / "pages.tsv").open(encoding="utf-8"), delimiter="\t"))
    by_letter: dict[str, list[dict]] = {}
    for r in rows:
        if (not a.only or r["letter"] in a.only) and r["letter"] not in a.exclude:
            by_letter.setdefault(r["letter"], []).append(r)

    ip.RUN_DATE = run_date
    ip.NOTE_TEXT = (f"Maschinelle Transkription der Edition (Kraken + {a.model}, {run_date}), "
                    "nicht am Scan geprüft")
    register = ip.load_register()
    reg_text = ip.REGISTER.read_text(encoding="utf-8")
    reg_changed = False
    report = []
    today = datetime.date.today().isoformat()

    for doc, prow in sorted(by_letter.items()):
        pages = []  # (n, stem, lines, xml bytes, ids)
        gaps = []   # handwritten pages whose text was rejected
        origin = sources(doc)
        for r in sorted(prow, key=lambda r: r["key"]):
            n = ip.page_no(r["key"])
            if origin and n <= len(origin) and origin[n - 1] != origin[0]:
                report.append((doc, r["key"], f"skipped: second exemplar ({origin[n - 1]})"))
                continue
            txt = wd / "pages" / f"{r['key']}.txt"
            if not txt.exists():
                report.append((doc, r["key"], "no result"))
                continue
            lines = clean(txt.read_text(encoding="utf-8"))
            if not lines:
                report.append((doc, r["key"], "empty page"))
                continue
            agr, src = agreement(wd, r["key"], lines)
            if agr < MIN_AGREEMENT and len(" ".join(lines)) >= 40:
                gaps.append(ip.page_no(r["key"]))
                report.append((doc, r["key"], f"REJECTED: agreement {agr:.0f} with {src}"))
                continue
            xml, ids = page_xml(wd / "images" / f"{r['key']}.xml", f"{r['key']}{Path(r['scan']).suffix}", lines,
                                a.model, run_date)
            pages.append((ip.page_no(r["key"]), r["key"], lines, xml, ids))
            report.append((doc, r["key"], f"{len(lines)} lines, {len(ids)} linked, agreement {agr:.0f} ({src})"))
        if not pages and not gaps:
            continue
        letter = ip.LETTERS_DIR / f"{doc}.xml"
        if letter.exists():
            text = letter.read_text(encoding="utf-8")
            if ip.MARKER not in text:
                report.append((doc, "-", "SKIPPED: letter file not written by the machine import"))
                continue
            have = {int(n) for n in re.findall(r'<pb n="(\d+)"', text)}
            new = [p for p in pages if p[0] not in have]
            if not new:
                continue
            for n, stem, lines, _, ids in new:
                block = page_block(doc, n, stem, lines, ids)
                later = [m for m in re.finditer(r'[ \t]*<p><pb n="(\d+)"', text) if int(m.group(1)) > n]
                if later:
                    pos = later[0].start()
                    text = text[:pos] + block + "\n" + text[pos:]
                else:
                    end = text.index("            </div>", text.index(ip.MARKER))
                    text = text[:end] + block + "\n" + text[end:]
            nums = ", ".join(str(p[0]) for p in new)
            entry = (f'                <change when="{run_date}" who="#kraken #gemini" status="draft">'
                     f'Page{"s" if len(new) > 1 else ""} {nums} added from a second machine transcription '
                     f'({a.model} with Kraken and Transkribus drafts), not checked against the scan; '
                     f'the production run had left out {"these pages" if len(new) > 1 else "this page"}'
                     f'</change>\n')
            text = text.replace("            </listChange>", entry + "            </listChange>", 1)
            report.append((doc, "-", f"pages added: {nums}"))
        else:
            cd = register.get(doc)
            if cd is None:
                report.append((doc, "-", "SKIPPED: not in register"))
                continue
            new = pages
            blocks = [(n, page_block(doc, n, stem, lines, ids)) for n, stem, lines, _, ids in pages]
            blocks += [(n, f'                <p><pb n="{n}"/><gap reason="not-transcribed" unit="page" '
                           f'quantity="1"/></p>') for n in gaps]
            body = "\n".join(b for _, b in sorted(blocks))
            if not pages:
                report.append((doc, "-", "SKIPPED: no page passed the agreement check"))
                continue
            text = provenance(ip.build_letter(doc, cd, body, sorted(gaps)), a.model, run_date)
            reg_text, ch = ip.update_register(reg_text, doc, sorted(gaps))
            reg_changed |= ch
            report.append((doc, "-", f"new letter file, {len(pages)} pages"
                                     + (f", pages without text: {sorted(gaps)}" if gaps else "")))
        if a.write:
            letter.write_text(text, encoding="utf-8")
            pdir = ip.PAGEXML_DIR / doc
            pdir.mkdir(parents=True, exist_ok=True)
            for n, stem, _, xml, _ in new:
                (pdir / f"{stem}.xml").write_bytes(xml)

    if a.write and reg_changed:
        ip.REGISTER.write_text(reg_text, encoding="utf-8")
    out = REPO / "build/htr" / f"import_rerun_{a.run}.tsv"
    with out.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter="\t")
        w.writerow(["letter", "page", "result"])
        w.writerows(report)
    for r in report:
        if r[1] == "-":
            print("  ", *r)
    print(f"{'written' if a.write else 'dry run'}; report: {out.relative_to(REPO)}")


if __name__ == "__main__":
    main()
