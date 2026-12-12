#!/usr/bin/env python3
"""Imports the machine transcriptions of the production HTR run (Kraken line segmentation +
gemini-4-argon text recognition, 2026-11-28) as letter files for register letters that have no
letter file yet, and marks them as unchecked.

Input: data/Transkriptionen_Production.zip (gitignored), containing
  letters/<doc>.txt        one text per letter, pages separated by "=== <doc>_<NNN> ===" (Gemini
                           reading order, one manuscript line per text line)
  pagexml.zip              <doc>/<doc>_<NNN>.xml, Kraken line polygons with the Gemini text aligned
  alignment_audit.csv      per-page alignment metrics and qa_flag
  SUMMARY.md               lists the handwritten pages for which Gemini returned no text

For every `lassberg-letter-NNNN` document whose register entry has no letter file, the script
  1. writes data/letters/<ID>.xml: header from the register, <div type="original"
     resp="#kraken #gemini"> with <pb>/<lb> per page/line, one revisionDesc entry status="draft";
     no normalized/translation/summary div, no <rs> markup
  2. copies the aligned PageXML to data/pagexml/<ID>/ and links <pb corresp> to the file and
     <lb corresp> to the TextLine id wherever the text line equals a PageXML line
  3. writes <note type="transcription" subtype="own" ana="unchecked"> into the register entry and
     sets <note type="scan">none</note> to internal (a scan must exist)
  4. writes build/htr/import_report.tsv (QA flags, missing pages, date plausibility per letter)

Never touched: letter files that this script did not write (they lack resp="#kraken #gemini"),
register entries with an `own` transcription note of quality gt, documents without a register ID.
Afterwards run `python scripts/sync_letter_status.py --write` (register @change becomes
preview_transcription) and rebuild the website.

Usage:
  python scripts/htr/import_production.py                 # dry run, report only
  python scripts/htr/import_production.py --write         # write files and register
  python scripts/htr/import_production.py --write --only lassberg-letter-0079 [...]
  python scripts/htr/import_production.py --write --force # regenerate files this script wrote
"""
from __future__ import annotations

import argparse
import collections
import csv
import datetime
import io
import re
import sys
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape, quoteattr

from lxml import etree

REPO = Path(__file__).resolve().parent.parent.parent
REGISTER = REPO / "data/register/lassberg-letters.xml"
LETTERS_DIR = REPO / "data/letters"
PAGEXML_DIR = REPO / "data/pagexml"
REPORT = REPO / "build/htr/import_report.tsv"
DEFAULT_ZIP = REPO / "data/Transkriptionen_Production.zip"
TEI = "http://www.tei-c.org/ns/1.0"
NS = {"t": TEI}

RUN_DATE = "2026-11-28"  # date of the production run (SUMMARY.md)
MARKER = 'resp="#kraken #gemini"'  # identifies letter files written by this script
QUALITY = "unchecked"
NOTE_TEXT = (f"Maschinelle Transkription der Edition (Kraken + gemini-4-argon, {RUN_DATE}), "
             "nicht am Scan geprüft")
PAGE_RX = re.compile(r"^=== (.+?) ===\n(.*?)(?=^=== |\Z)", re.M | re.S)


# --------------------------------------------------------------------------- archive

class Archive:
    def __init__(self, path: Path):
        self.zf = zipfile.ZipFile(path)
        names = self.zf.namelist()
        self.root = names[0].split("/")[0] + "/"
        self.letter_names = {Path(n).stem: n for n in names
                             if n.startswith(self.root + "letters/") and n.endswith(".txt")}
        self.px = zipfile.ZipFile(io.BytesIO(self.zf.read(self.root + "pagexml.zip")))
        self.px_names = set(self.px.namelist())
        self.audit = collections.defaultdict(dict)
        with self.zf.open(self.root + "alignment_audit.csv") as fh:
            for row in csv.DictReader(io.TextIOWrapper(fh, encoding="utf-8")):
                self.audit[row["doc_id"]][row["page_stem"]] = row
        # handwritten pages without Gemini output: SUMMARY.md table rows "| `doc` | `stem` | `OTHER` |"
        self.blocked = collections.defaultdict(list)
        summary = self.zf.read(self.root + "SUMMARY.md").decode("utf-8")
        for doc, stem in re.findall(r"^\| `([^`]+)` \| `([^`]+)` \| `OTHER` \|", summary, re.M):
            self.blocked[doc].append(stem)

    def pages(self, doc: str) -> list[tuple[str, list[str]]]:
        """[(page stem, [text lines])] in the order of the letter file"""
        text = self.zf.read(self.letter_names[doc]).decode("utf-8")
        return [(stem, [l.strip() for l in body.split("\n") if l.strip()])
                for stem, body in PAGE_RX.findall(text)]

    def pagexml(self, doc: str, stem: str) -> bytes | None:
        name = f"{doc}/{stem}.xml"
        return self.px.read(name) if name in self.px_names else None


def pagexml_lines(data: bytes) -> dict[str, list[str]]:
    """line text -> [TextLine ids] in document order"""
    out = collections.defaultdict(list)
    for tl in etree.fromstring(data).iter("{*}TextLine"):
        uni = tl.find("{*}TextEquiv/{*}Unicode")
        if uni is not None and (uni.text or "").strip():
            out[uni.text.strip()].append(tl.get("id"))
    return out


def page_no(stem: str) -> int:
    return int(stem.rsplit("_", 1)[1])


# --------------------------------------------------------------------------- register

def load_register() -> dict[str, etree._Element]:
    return {cd.get("key"): cd for cd in etree.parse(str(REGISTER)).iterfind(".//t:correspDesc", NS)}


def note(cd, typ: str, subtype: str | None = None):
    for n in cd.iterfind("t:note", NS):
        if n.get("type") == typ and (subtype is None or n.get("subtype") == subtype):
            return n
    return None


def note_text(cd, typ: str) -> str:
    n = note(cd, typ)
    return " ".join((n.text or "").split()) if n is not None else ""


def display_date(when: str) -> str:
    m = re.fullmatch(r"(\d{4})-(\d{2})-(\d{2})", when or "")
    if m:
        return f"{m.group(3)}.{m.group(2)}.{m.group(1)}"
    m = re.fullmatch(r"(\d{4})-(\d{2})", when or "")
    if m:
        return f"{m.group(2)}.{m.group(1)}"
    return when if re.fullmatch(r"\d{4}", when or "") else "undatiert"


_ROMAN = re.compile(r"^m{0,3}(cm|cd|d?c{0,3})(xc|xl|l?x{0,3})(ix|iv|v?i{0,3})$")
_ROMAN_VAL = {"i": 1, "v": 5, "x": 10, "l": 50, "c": 100, "d": 500, "m": 1000}


def _roman(word: str) -> int | None:
    """Value of a Roman numeral as the letters write it (MDcccxxj, XVI), else None."""
    w = word.lower().replace("j", "i")
    if len(w) < 2 or not _ROMAN.match(w):
        return None
    vals = [_ROMAN_VAL[c] for c in w]
    return sum(-v if i + 1 < len(vals) and v < vals[i + 1] else v for i, v in enumerate(vals))


def date_check(when: str, text: str) -> str:
    """Does the register date appear in the text? date = year and day close together,
    year = only the year, none = neither, undated = register has no usable date.

    The letters write the year in several ways: 1825, 825, 25 (Bern d 30.t 7br 24), split by the
    recognition (1 806) or in Roman numerals (XVI Martii. MDcccxxj). A short year counts only
    next to the day, because a two-digit number alone says nothing. The month is not checked."""
    m = re.match(r"(\d{4})(?:-(\d{2}))?(?:-(\d{2}))?", when or "")
    if not m:
        return "undated"
    year, day = int(m.group(1)), int(m.group(3)) if m.group(3) else None
    text = re.sub(rf"(?<!\d){str(year)[0]}\s{str(year)[1:]}(?!\d)", str(year), text)  # 1 806
    tokens = []  # (start, end, value, written with four digits)
    for t in re.finditer(r"\d+|[A-Za-z]+", text):
        value = int(t.group()) if t.group().isdigit() else _roman(t.group())
        if value is not None:
            tokens.append((t.start(), t.end(), value, t.group().isdigit() and len(t.group()) == 4))
    full = any(v == year for _, _, v, _ in tokens)
    if day is None:
        return "year" if full else "none"
    for i, (start, end, value, _) in enumerate(tokens):
        if value not in (year, year % 1000, year % 100):
            continue
        for j, (s2, e2, v2, four) in enumerate(tokens):
            if j != i and v2 == day and not four and s2 < end + 60 and e2 > start - 60:
                return "date"
    return "year" if full else "none"


# --------------------------------------------------------------------------- TEI

def corresp_action(ca) -> str:
    rows = []
    for el in ca:
        tag = etree.QName(el).localname
        text = escape(" ".join((el.text or "").split()))
        if tag == "persName":
            key = el.get("key") or ""
            attrs = f' key={quoteattr("../register/lassberg-persons.xml#" + key if key else "")}'
        elif tag == "placeName":
            key = el.get("key") or ""
            attrs = f' key={quoteattr("../register/lassberg-places.xml#" + key if key else "")}'
        elif tag == "date":
            attrs = f' when={quoteattr(el.get("when") or "")}'
            text = escape(display_date(el.get("when") or ""))
        else:
            continue
        if tag != "date" and el.get("ref"):
            attrs += f' ref={quoteattr(el.get("ref"))}'
        rows.append(f"                    <{tag}{attrs}>{text}</{tag}>")
    return (f'                <correspAction type="{ca.get("type")}">\n' + "\n".join(rows)
            + "\n                </correspAction>")


def build_body(arc: Archive, doc: str) -> tuple[str, dict]:
    pages = arc.pages(doc)
    blocked = {page_no(s): s for s in arc.blocked.get(doc, [])}
    stats = {"pages": len(pages), "lines": 0, "linked": 0, "chars": 0, "pagexml": {}}
    items = [(page_no(stem), stem, lines) for stem, lines in pages]
    items += [(n, stem, None) for n, stem in blocked.items() if n not in {i[0] for i in items}]
    out = []
    for n, stem, lines in sorted(items, key=lambda i: i[0]):
        if lines is None:  # handwritten page, Gemini returned no text
            out.append(f'                <p><pb n="{n}"/><gap reason="not-transcribed" unit="page" '
                       f'quantity="1"/></p>')
            continue
        px = arc.pagexml(doc, stem)
        ids = pagexml_lines(px) if px else {}
        if px:
            stats["pagexml"][stem] = px
        corresp = f' corresp="../pagexml/{doc}/{stem}.xml"' if px else ""
        rows = [f'                <p><pb n="{n}"{corresp}/>']
        for i, line in enumerate(lines, 1):
            lid = ids[line].pop(0) if ids.get(line) else None
            stats["lines"] += 1
            stats["linked"] += bool(lid)
            stats["chars"] += len(line)
            rows.append(f'                    <lb xml:id="{doc}-{n}-{i}" n="{i}"'
                        + (f" corresp={quoteattr(lid)}" if lid else "") + f"/>{escape(line)}")
        rows[-1] += "</p>"
        out.append("\n".join(rows))
    return "\n".join(out), stats


def build_letter(doc: str, cd, body: str, missing: list[int]) -> str:
    sent = cd.find("t:correspAction[@type='sent']", NS)
    recv = cd.find("t:correspAction[@type='received']", NS)
    names = lambda ca: " und ".join(" ".join((p.text or "").split()) for p in ca.iterfind("t:persName", NS))
    when = sent.find("t:date", NS).get("when") if sent.find("t:date", NS) is not None else ""
    title = f"Brief von {names(sent)} an {names(recv)} ({display_date(when)})."
    pub = note(cd, "published_in")
    pub_text = " ".join((pub.text or "").split()) if pub is not None else ""
    pub_ref = f"<ref>{escape(pub.get('target'))}</ref>" if pub is not None and pub.get("target") else ""
    missing_txt = (f" Seite {', '.join(map(str, missing))} wurde von der Texterkennung nicht "
                   f"erfasst und fehlt." if missing else "")
    today = datetime.date.today().isoformat()
    return f"""<?xml version="1.0" encoding="utf-8"?>
<?xml-model href="http://www.tei-c.org/release/xml/tei/custom/schema/relaxng/tei_all.rng" type="application/xml" schematypens="http://relaxng.org/ns/structure/1.0"?>
<TEI xmlns="http://www.tei-c.org/ns/1.0" xml:id="{doc}">
    <teiHeader>
        <fileDesc>
            <titleStmt>
                <title>{escape(title)}</title>
                <respStmt xml:id="MiS">
                    <resp>Automated conversion to TEI</resp>
                    <name>Michael Schonhardt</name>
                </respStmt>
                <respStmt xml:id="kraken">
                    <resp>Line segmentation and draft text recognition</resp>
                    <name>Kraken (author-routed recognition models)</name>
                </respStmt>
                <respStmt xml:id="gemini">
                    <resp>Text recognition</resp>
                    <name>gemini-4-argon (Batch API)</name>
                </respStmt>
            </titleStmt>
            <publicationStmt>
                <authority>Bridging the Gap: Die Laßberg-Korrespondenz</authority>
                <availability>
                    <licence target="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</licence>
                </availability>
            </publicationStmt>
            <notesStmt>
                <note type="edition">Maschinelle Transkription der Handschrift (Zeilensegmentierung mit Kraken,
                    Texterkennung mit gemini-4-argon, Lauf vom {RUN_DATE}). Der Text wurde nicht am
                    Scan geprüft, nicht korrigiert und nicht annotiert.{missing_txt}</note>
            </notesStmt>
            <sourceDesc>
                <msDesc>
                    <msIdentifier>
                        <settlement>{escape(note_text(cd, "aufbewahrungsort"))}</settlement>
                        <repository>{escape(note_text(cd, "aufbewahrungsinstitution"))}</repository>
                        <idno type="signature">{escape(note_text(cd, "signatur"))}</idno>
                        <idno type="register-harris">{escape(note_text(cd, "nummer_harris"))}</idno>
                        <idno type="register-lassberg">{escape(note_text(cd, "journalnummer"))}</idno>
                    </msIdentifier>
                    <additional>
                        <surrogates>
                            <bibl type="printed">{escape(pub_text)}{pub_ref}</bibl>
                        </surrogates>
                    </additional>
                </msDesc>
            </sourceDesc>
        </fileDesc>
        <profileDesc>
            <!-- Description of correspondence, based on https://correspsearch.net/de/dokumentation.html -->
            <correspDesc xml:id="correspDesc-{doc}">
{corresp_action(sent)}
{corresp_action(recv)}
                <!-- modelled using https://encoding-correspondence.bbaw.de/v1/CMIF.html as reference -->
                <note type="mentioned">
                    <!--<ref type="cmif:mentionsPerson" target="../register/lassberg-persons.xml#lassberg-correspondent-{{PERS_NUMBER}}"><rs>{{ORIGINAL_STRING_MENTION}}</rs></ref>-->
                </note>
            </correspDesc>
        </profileDesc>
        <revisionDesc>
            <listChange>
                <change when="{RUN_DATE}" who="#kraken #gemini" status="draft">Machine transcription (Kraken line segmentation, gemini-4-argon text recognition), not checked against the scan</change>
                <change when="{today}" who="#MiS" status="draft">Imported into TEI by scripts/htr/import_production.py, text unchanged and unchecked</change>
            </listChange>
        </revisionDesc>
    </teiHeader>
    <text>
        <body>
            <div type="original" {MARKER}>
{body}
            </div>
        </body>
    </text>
</TEI>
"""


# --------------------------------------------------------------------------- register edit

def update_register(text: str, doc: str, missing: list[int]) -> tuple[str, bool]:
    m = re.search(rf'<correspDesc key="{re.escape(doc)}"[^>]*>.*?</correspDesc>', text, re.S)
    block = m.group(0)
    value = NOTE_TEXT + (f". Seite {', '.join(map(str, missing))} fehlt (von der Texterkennung "
                         f"nicht erfasst)" if missing else "")
    new = re.sub(r'<note type="scan">none</note>', '<note type="scan">internal</note>', block)
    line = f'<note type="transcription" subtype="own" ana="{QUALITY}">{escape(value)}</note>'
    own = re.search(r'<note type="transcription" subtype="own"[^>]*>.*?</note>', new, re.S)
    if own:
        new = new[:own.start()] + line + new[own.end():]
    else:
        anchors = list(re.finditer(
            r'(?P<ind>[ \t]*)<note type="(?:scan|iiif_manifest|iiif_canvas|transcription)"[^>]*>.*?</note>',
            new, re.S))
        a = anchors[-1]
        new = new[:a.end()] + f'\n{a.group("ind")}{line}' + new[a.end():]
    return text[:m.start()] + new + text[m.end():], new != block


# --------------------------------------------------------------------------- main

def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--zip", type=Path, default=DEFAULT_ZIP)
    ap.add_argument("--write", action="store_true", help="write letter files, PageXML and register (default: dry run)")
    ap.add_argument("--force", action="store_true", help="regenerate letter files written by this script")
    ap.add_argument("--only", nargs="+", metavar="ID", help="restrict to these letter IDs")
    args = ap.parse_args()
    if not args.zip.exists():
        sys.exit(f"ERROR: {args.zip} not found")

    arc = Archive(args.zip)
    register = load_register()
    reg_text = REGISTER.read_text(encoding="utf-8")
    counts = collections.Counter()
    rows = []
    for doc in sorted(arc.letter_names):
        if args.only and doc not in args.only:
            continue
        if not doc.startswith("lassberg-letter-"):
            counts["skipped: no register ID"] += 1
            continue
        cd = register.get(doc)
        if cd is None:
            counts["skipped: ID not in register"] += 1
            continue
        path = LETTERS_DIR / f"{doc}.xml"
        if path.exists():
            existing = path.read_text(encoding="utf-8")
            if MARKER not in existing:
                counts["skipped: letter file exists (not machine-made)"] += 1
                continue
            if "<rs " in existing:  # annotated by hand since the import, also with --force
                counts["skipped: machine transcription has been annotated"] += 1
                continue
            if not args.force:
                counts["skipped: already imported"] += 1
                continue
        own = note(cd, "transcription", "own")
        if own is not None and own.get("ana") != QUALITY:
            counts[f"skipped: register has own transcription ana={own.get('ana')}"] += 1
            continue

        body, stats = build_body(arc, doc)
        if not stats["lines"]:
            counts["skipped: no text"] += 1
            continue
        missing = sorted(page_no(s) for s in arc.blocked.get(doc, []))
        audit = arc.audit.get(doc, {})
        flags = collections.Counter(f for r in audit.values() for f in r["qa_flag"].split("|"))
        when = cd.find("t:correspAction[@type='sent']/t:date", NS).get("when") or ""
        plain = "\n".join(l for _, ls in arc.pages(doc) for l in ls)
        rows.append({
            "letter": doc,
            "archive": next(iter(audit.values()))["archive"] if audit else "",
            "register_date": when,
            "date_in_text": date_check(when, plain),
            "pages": stats["pages"],
            "pages_missing": ",".join(map(str, missing)),
            "lines": stats["lines"],
            "lines_linked_to_pagexml": stats["linked"],
            "chars": stats["chars"],
            "pages_qa_ok": flags.get("OK", 0),
            "pages_check_layout": flags.get("CHECK_LAYOUT", 0),
            "pages_check_alignment": flags.get("CHECK_ALIGNMENT", 0),
        })
        counts["imported"] += 1
        if args.write:
            xml = build_letter(doc, cd, body, missing)
            etree.fromstring(xml.encode("utf-8"))  # well-formedness gate before anything is written
            path.write_text(xml, encoding="utf-8")
            target = PAGEXML_DIR / doc
            target.mkdir(parents=True, exist_ok=True)
            for stem, data in stats["pagexml"].items():
                (target / f"{stem}.xml").write_bytes(data)
            reg_text, changed = update_register(reg_text, doc, missing)
            counts["register entries changed"] += changed

    if args.write:
        REGISTER.write_text(reg_text, encoding="utf-8")
    if rows:
        REPORT.parent.mkdir(parents=True, exist_ok=True)
        with REPORT.open("w", encoding="utf-8", newline="") as fh:
            w = csv.DictWriter(fh, fieldnames=list(rows[0]), delimiter="\t")
            w.writeheader()
            w.writerows(rows)

    print("DRY RUN (nothing written except the report)" if not args.write else "WRITTEN")
    for k, v in sorted(counts.items()):
        print(f"  {v:5d}  {k}")
    if rows:
        dc = collections.Counter(r["date_in_text"] for r in rows)
        print(f"  date check: {dict(dc)}")
        print(f"  lines: {sum(r['lines'] for r in rows)}, linked to PageXML: "
              f"{sum(r['lines_linked_to_pagexml'] for r in rows)}")
        print(f"  letters with missing pages: {sum(1 for r in rows if r['pages_missing'])}")
        print(f"  report: {REPORT.relative_to(REPO)}")


if __name__ == "__main__":
    main()
