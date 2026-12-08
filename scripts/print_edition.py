#!/usr/bin/env python3
"""Reading edition (HTML for print, then PDF) of the correspondence between Joseph von Laßberg
and one correspondent, built from data/letters/ and data/register/.

    .venv/bin/python scripts/print_edition.py [--correspondent lassberg-correspondent-0367]
                                              [--out build/edition/lassberg-wackernagel]

Writes <out>.html. The PDF is printed from it with headless Chromium (see the end of this file).
Layout of a letter: number and head, source line, summary, reading text (line breaks removed,
divided words joined, page breaks as |n|), then the commentary with one note per annotated
entity whose wording does not already give the register name, and the editorial comments.
Indexes of persons, places, works and manuscripts follow at the end.
"""
import argparse
import html
import json
import re
import unicodedata
from collections import defaultdict
from datetime import date
from pathlib import Path

from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
T = "{http://www.tei-c.org/ns/1.0}"
XID = "{http://www.w3.org/XML/1998/namespace}id"
NS = {"t": "http://www.tei-c.org/ns/1.0"}
LB = ""
MONTHS = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September",
          "Oktober", "November", "Dezember"]
LASSBERG = "lassberg-correspondent-0373"


def ws(s):
    return re.sub(r"\s+", " ", s or "").strip()


def esc(s):
    return html.escape(s or "", quote=False)


def de_date(when):
    if not re.match(r"^\d{4}(-\d\d){0,2}$", when or ""):
        return "o. D."
    p = when.split("-")
    if len(p) == 3:
        return f"{int(p[2])}. {MONTHS[int(p[1]) - 1]} {p[0]}"
    if len(p) == 2:
        return f"{MONTHS[int(p[1]) - 1]} {p[0]}"
    return p[0]


def tokens(s, n):
    s = unicodedata.normalize("NFKD", s.lower())
    s = "".join(c for c in s if not unicodedata.combining(c)).replace("ß", "ss")
    s = s.replace("y", "i").replace("th", "t").replace("c", "k")
    return {w[:n] for w in re.findall(r"[a-z]{3,}", s)}


# ---------------------------------------------------------------- registers

def load_registers():
    reg = {}
    r = etree.parse(ROOT / "data/register/lassberg-persons.xml").getroot()
    for p in r.iter(T + "person", T + "personGrp", T + "org"):
        i = p.get(XID)
        if not i:
            continue
        name = ws("".join(p.find("t:persName", NS).itertext())) if p.find("t:persName", NS) is not None \
            else ws("".join((p.find("t:orgName", NS) if p.find("t:orgName", NS) is not None else p).itertext()))[:80]
        b, d = p.find("t:birth", NS), p.find("t:death", NS)
        by = (b.get("when") or "")[:4] if b is not None else ""
        dy = (d.get("when") or "")[:4] if d is not None else ""
        # death years are mostly missing in the register: take them from the cached GND record
        gnd = ROOT / "data/gnd" / ((p.get("ref") or "").rsplit("/", 1)[-1] + ".json")
        if "d-nb.info/gnd/" in (p.get("ref") or "") and gnd.exists():
            rec = json.loads(gnd.read_text(encoding="utf-8"))
            yr = lambda v: (re.search(r"-?\d{3,4}", (v or [""])[0]) or [""])[0]
            by, dy = by or yr(rec.get("dateOfBirth")), dy or yr(rec.get("dateOfDeath"))
        by, dy = by.lstrip("0"), dy.lstrip("0")
        life = f"{by}–{dy}" if by and dy else (f"geb. {by}" if by else (f"gest. {dy}" if dy else ""))
        occ = [ws(o.text) for o in p.findall("t:occupation", NS) if ws(o.text)][:2]
        label = name + (f" ({life})" if life else "") + (", " + ", ".join(occ) if occ else "")
        reg[i] = {"kind": "person", "name": name, "label": label}
    r = etree.parse(ROOT / "data/register/lassberg-places.xml").getroot()
    for p in r.iter(T + "place"):
        n = p.find("t:placeName", NS)
        if p.get(XID) and n is not None:
            reg[p.get(XID)] = {"kind": "place", "name": ws(n.text), "label": ws(n.text)}
    r = etree.parse(ROOT / "data/register/lassberg-literature.xml").getroot()
    for b in r.iter(T + "bibl"):
        if not b.get(XID):
            continue
        au = [ws(a.text) for a in b.findall("t:author", NS) if ws(a.text) and ws(a.text) != "Unbekannt"]
        au += [ws(a.text) + " (Hrsg.)" for a in b.findall("t:editor", NS) if ws(a.text)]
        ti = ws("".join(b.find("t:title", NS).itertext())) if b.find("t:title", NS) is not None else ""
        pl, dt = b.find("t:pubPlace", NS), b.find("t:date", NS)
        imp = " ".join(x for x in (ws(pl.text) if pl is not None else "", ws(dt.text) if dt is not None else "") if x)
        name = (", ".join(au) + ": " if au else "") + ti
        reg[b.get(XID)] = {"kind": "work", "name": name, "label": name + (f" ({imp})" if imp else "")}
    r = etree.parse(ROOT / "data/register/lassberg-manuscripts.xml").getroot()
    for m in r.iter(T + "msDesc"):
        mi = m.find("t:msIdentifier", NS)
        if not m.get(XID) or mi is None:
            continue
        g = lambda tag: ws(mi.find(tag, NS).text) if mi.find(tag, NS) is not None else ""
        sig = ", ".join(x for x in (g("t:settlement"), g("t:repository"), g("t:idno")) if x)
        nm = g("t:msName")
        reg[m.get(XID)] = {"kind": "ms", "name": (nm + " " + sig).strip(),
                           "label": sig + (f" ({nm})" if nm else "")}
    return reg


# ---------------------------------------------------------------- one letter

class Letter:
    def __init__(self, cd, reg, number):
        self.reg, self.no = reg, number
        self.key = cd.get("key")
        self.id = self.key[-4:]
        sent = cd.find("t:correspAction[@type='sent']", NS)
        recv = cd.find("t:correspAction[@type='received']", NS)
        self.sender = ws(sent.find("t:persName", NS).text)
        self.recipient = ws(recv.find("t:persName", NS).text) if recv is not None else ""
        self.sender_id = sent.find("t:persName", NS).get("key")
        pl = ws(sent.find("t:placeName", NS).text) if sent.find("t:placeName", NS) is not None else ""
        self.place = "o. O." if pl in ("", "Unbekannt") else pl
        self.when = sent.find("t:date", NS).get("when") or ""
        if not re.match(r"^\d{4}", self.when):
            self.when = ""
        note = lambda t: ws("".join(cd.find(f"t:note[@type='{t}']", NS).itertext())) \
            if cd.find(f"t:note[@type='{t}']", NS) is not None else ""
        dating = cd.find("t:note[@type='dating']", NS)
        self.alt = dating.find("t:date", NS).get("when") if dating is not None and dating.find("t:date", NS) is not None else ""
        self.dating = ws("".join(dating.itertext())) if dating is not None else ""
        self.source = ", ".join(x for x in (note("aufbewahrungsort"), note("aufbewahrungsinstitution"), note("signatur")) if x)
        self.harris, self.printed = note("nummer_harris"), note("published_in")
        self.notes, self.seen, self.mentions = [], set(), set()
        doc = etree.parse(ROOT / f"data/letters/{self.key}.xml").getroot()
        div = [d for d in doc.iter(T + "div") if d.get("type") in ("original", "print")][0]
        summ = [d for d in doc.iter(T + "div") if d.get("type") == "summary"]
        self.summary = ws("".join(summ[0].itertext())) if summ else ""
        self.body = self.blocks(div)

    # --- notes
    def add_note(self, lemma, text):
        self.notes.append((lemma, text))
        return f'<sup class="fn">{len(self.notes)}</sup>'

    def lemma(self, el):
        s = ws("".join(t for t in el.itertext() if True))
        s = ws(re.sub(r"\s*[=⸗¬-]\s*" + LB + r"\s*", "", s.replace(LB, " ")))
        w = s.split()
        return s if len(w) <= 6 else " ".join(w[:3]) + " … " + w[-1]

    def rs(self, el, in_signed):
        inner = self.inline(el, in_signed)
        ids = [k.split("#")[-1] for k in (el.get("key") or "").split()]
        ids = [i for i in ids if i in self.reg]
        nxt = el.getnext()
        comment = ""
        if nxt is not None and nxt.tag == T + "note" and nxt.get("type") == "commentary" and not ws(el.tail):
            comment = ws("".join(nxt.itertext()))
            nxt.set("done", "1")
        for i in ids:
            self.mentions.add(i)
        if not ids:
            return inner + (self.add_note(self.lemma(el), esc(comment)) if comment else "")
        surface = ws("".join(el.itertext()))
        low = el.get("cert") == "low"
        own = in_signed or all(i in (self.sender_id, LASSBERG) and not comment for i in ids)
        first = tuple(ids) not in self.seen
        self.seen.add(tuple(ids))
        need = False
        for i in ids:
            e = self.reg[i]
            n = 3 if e["kind"] == "place" else 5
            if not tokens(e["name"], n) <= tokens(surface, n):
                need = True
        if comment or low or (first and need and not own):
            ident = " und ".join(esc(self.reg[i]["label"]) for i in ids) if len(ids) < 3 else \
                "; ".join(esc(self.reg[i]["label"]) for i in ids)
            txt = ("Wahrscheinlich " if low else "") + ident + "."
            if comment:
                txt += " " + esc(comment)
            return inner + self.add_note(self.lemma(el), txt)
        return inner

    # --- inline content
    def inline(self, el, in_signed=False):
        out = [esc(el.text)]
        for c in el:
            if not isinstance(c.tag, str):
                out.append(esc(c.tail))
                continue
            t = c.tag.replace(T, "")
            if t == "lb":
                out.append("" if c.get("break") == "no" else LB)
            elif t == "pb":
                if c.get("n") not in (None, "1"):
                    out.append(f'{LB}<span class="pb">|{esc(c.get("n"))}|</span>{LB}')
            elif t == "rs":
                out.append(self.rs(c, in_signed))
            elif t == "note":
                if c.get("type") == "commentary" and not c.get("done"):
                    out.append(self.add_note("", esc(ws("".join(c.itertext())))))
            elif t == "fw":
                if c.get("type") == "docket":
                    out.append(f'<span class="docket">[Vermerk: {ws(self.inline(c)).replace(LB, " ")}]</span> ')
            elif t == "corr":
                pass
            elif t == "del":
                out.append(f"<s>{self.inline(c, in_signed)}</s>")
            elif t == "add":
                out.append(f"⌈{self.inline(c, in_signed)}⌉")
            elif t == "unclear":
                x = self.inline(c, in_signed)
                out.append("[…]" if ws(x) in ("", "...", "…") else f"⟨{x}⟩")
            elif t in ("dateline", "salute", "signed"):
                out.append(f'</p><p class="{t}">{self.inline(c, t == "signed")}</p><p class="cont">')
            else:
                out.append(self.inline(c, in_signed))
            out.append(esc(c.tail))
        return "".join(out)

    def blocks(self, div):
        res = []
        for c in div:
            if not isinstance(c.tag, str):
                continue
            t = c.tag.replace(T, "")
            if t in ("pb", "lb"):
                continue
            if t == "fw":
                if c.get("type") == "docket":
                    res.append(f'<p class="docket">[Vermerk: {self.inline(c)}]</p>')
                continue
            res.append(f'<p class="{t}">{self.inline(c)}</p>')
        s = "\n".join(res)
        # divided words at line ends, then the remaining line breaks
        tag = r"(?:</?(?:span|sup|s)[^>]*>|\d+)*?"
        s = re.sub(r" ?[=⸗¬-]\s*((?:</span>|<sup class=\"fn\">\d+</sup>)*)\s*" + LB + r"(?:\s|" + LB + r")*((?:<span class=\"pb\">[^<]*</span>)?)(?:\s|" + LB + r")*[=⸗]?(?=[a-zäöüß])",
                   lambda m: "\u0001" + m.group(1) + "\u0002" + m.group(2), s)
        # move a page marker that fell inside a divided word behind the word
        s = re.sub(r"\u0001(.*?)\u0002(<span class=\"pb\">[^<]*</span>)([a-zäöüß]+)", r"\1\3 \2", s)
        s = s.replace("\u0001", "").replace("\u0002", "")
        s = re.sub(r"(\w) ?[=⸗¬]\s*" + LB + r"\s*=?(?=[A-ZÄÖÜ])", r"\1-", s)
        s = s.replace(LB, " ")
        s = re.sub(r"(\w) ?[=⸗¬] ?(?=\w)", r"\1-", s)
        s = re.sub(r"[ \t]+", " ", s)
        s = re.sub(r"(\w|\)|</sup>) ([,;:!?.])(?=\s|<|$)", r"\1\2", s)
        s = re.sub(r'<p class="(?:cont|opener|closer|p)">\s*</p>', "", s)
        s = re.sub(r"<p([^>]*)>\s+", r"<p\1>", s)
        return s

    def html(self):
        short = lambda n: "Laßberg" if "Laßberg" in n else n.split()[-1]
        head = f"{short(self.sender)} an {short(self.recipient)}"
        dateline = f"{esc(self.place)}, {de_date(self.when)}"
        if self.alt:
            dateline += f" (möglicherweise {de_date(self.alt)})"
        src = [f"Überlieferung: {esc(self.source)}." if self.source else "",
               f"Harris 1991, Nr. {esc(self.harris)}." if self.harris else "",
               f"Druck: {esc(self.printed)}." if self.printed else "",
               f"Edition Nr. {self.id}."]
        out = [f'<section class="letter" id="l{self.no}">',
               f'<h2><span class="no">{self.no}.</span> {esc(head)}</h2>',
               f'<p class="when">{dateline}</p>',
               f'<p class="source">{" ".join(x for x in src if x)}</p>']
        if self.dating:
            out.append(f'<p class="source">Zur Datierung: {esc(self.dating)}</p>')
        if self.summary:
            out.append(f'<p class="regest">{esc(self.summary)}</p>')
        out.append(f'<div class="text">{self.body}</div>')
        if self.notes:
            out.append('<div class="notes">')
            for n, (lemma, text) in enumerate(self.notes, 1):
                lem = f'<span class="lemma">{esc(lemma)}]</span> ' if lemma else ""
                out.append(f'<p><span class="n">{n}</span> {lem}{text}</p>')
            out.append("</div>")
        out.append("</section>")
        return "\n".join(out)


# ---------------------------------------------------------------- whole book

CSS = """
@font-face { font-family: Gentium; src: url('../../fonts/Gentium-Regular.woff2'); }
@font-face { font-family: Gentium; font-style: italic; src: url('../../fonts/Gentium-Italic.woff2'); }
@font-face { font-family: Gentium; font-weight: bold; src: url('../../fonts/Gentium-SemiBold.woff2'); }
@page { size: 170mm 240mm; margin: 22mm 22mm 24mm 22mm;
        @bottom-center { content: counter(page); font-family: Gentium; font-size: 9pt; } }
@page :first { @bottom-center { content: none; } }
html { font-family: Gentium, serif; font-size: 10.5pt; line-height: 1.38; color: #000; }
body { margin: 0; hyphens: auto; }
p { margin: 0; text-align: justify; orphans: 2; widows: 2; }
h1 { font-size: 22pt; font-weight: normal; line-height: 1.2; margin: 45mm 0 6mm; }
.title p { text-align: left; } .title .sub { font-size: 13pt; } .title .imprint { margin-top: 60mm; font-size: 9.5pt; }
.front, .index, .letters-start { break-before: page; }
h2.sec { font-size: 15pt; font-weight: normal; margin: 0 0 6mm; }
.front > p + p { text-indent: 1.3em; }
.toc { margin-top: 2mm; font-size: 9.5pt; line-height: 1.3; columns: 2; column-gap: 8mm; }
.toc p { text-align: left; break-inside: avoid; padding-left: 2.2em; text-indent: -2.2em; hyphens: none; }
.letter { margin-top: 11mm; } .letters-start .letter:first-of-type { margin-top: 0; }
.letter h2 { font-size: 12.5pt; font-weight: normal; margin: 0; break-after: avoid; text-align: center; }
.letter h2 .no { font-weight: bold; }
.when { text-align: center; font-style: italic; break-after: avoid; }
.source { font-size: 8.5pt; line-height: 1.3; margin-top: 2mm; text-align: left; break-after: avoid; }
.regest { font-size: 9pt; line-height: 1.32; font-style: italic; margin: 1.5mm 0 3.5mm; }
.text p { text-indent: 1.3em; }
.text p.opener, .text p.closer, .text p.cont, .text p.docket, .text p.salute { text-indent: 0; }
.text p.dateline { text-align: right; text-indent: 0; margin-bottom: 1.5mm; }
.text p.salute { margin: 1mm 0; }
.text p.signed { text-align: right; text-indent: 0; margin-top: 1mm; }
.text p.postscript { margin-top: 2mm; text-indent: 0; }
.docket { font-size: 8.5pt; font-style: italic; }
.pb { font-size: 8pt; color: #555; }
sup.fn { font-size: 6.8pt; line-height: 0; vertical-align: super; padding-left: .5pt; }
.notes { margin-top: 3.5mm; padding-top: 2mm; border-top: .4pt solid #000; font-size: 8.5pt; line-height: 1.3; }
.notes p { text-align: left; padding-left: 1.6em; text-indent: -1.6em; hyphens: auto; }
.notes .n { display: inline-block; width: 1.6em; text-indent: 0; }
.notes .lemma { font-style: italic; }
.index h3 { font-size: 11.5pt; font-weight: normal; font-style: italic; margin: 6mm 0 2mm; break-after: avoid; }
.index .cols { columns: 2; column-gap: 8mm; font-size: 8.5pt; line-height: 1.3; }
.index .cols p { text-align: left; padding-left: 1.2em; text-indent: -1.2em; break-inside: avoid; }
"""


def build(correspondent, out):
    reg = load_registers()
    r = etree.parse(ROOT / "data/register/lassberg-letters.xml").getroot()
    cds = [cd for cd in r.iter(T + "correspDesc")
           if correspondent in etree.tostring(cd, encoding="unicode")
           and (ROOT / f"data/letters/{cd.get('key')}.xml").exists()]
    def sort_key(cd):
        w = cd.find("t:correspAction[@type='sent']/t:date", NS).get("when") or ""
        return (w if re.match(r"^\d{4}", w) else "9999", cd.get("key"))
    cds.sort(key=sort_key)
    letters = [Letter(cd, reg, n) for n, cd in enumerate(cds, 1)]
    other = reg[correspondent]["name"]
    years = [l.when[:4] for l in letters if l.when]
    first, last = min(years), max(years)
    undated = sum(1 for l in letters if not l.when)
    n_l = sum(1 for l in letters if l.sender_id == LASSBERG)
    notes_total = sum(len(l.notes) for l in letters)

    idx = defaultdict(lambda: defaultdict(set))
    for l in letters:
        for i in l.mentions:
            idx[reg[i]["kind"]][i].add(l.no)

    def index(kind, title):
        rows = sorted(idx[kind].items(), key=lambda kv: unicodedata.normalize("NFKD", reg[kv[0]]["label"].lower()))
        ps = "".join(f"<p>{esc(reg[i]['label'])} <b>{', '.join(str(x) for x in sorted(nos))}</b></p>" for i, nos in rows)
        return f"<h3>{title}</h3><div class=\"cols\">{ps}</div>"

    today = date.today()
    toc = "".join(f"<p>{l.no}. {'Laßberg' if l.sender_id == LASSBERG else esc(other.split()[-1])}, "
                  f"{esc(l.place)}, {de_date(l.when)}</p>" for l in letters)
    front = f"""
<section class="title">
<h1>Der Briefwechsel zwischen Joseph von Laßberg und {esc(other)}</h1>
<p class="sub">{first} bis {last}</p>
<p class="imprint">Leseausgabe aus der digitalen Edition „The Laßberg Letters“<br/>
Forschungsprojekt „Bridging the Gap“<br/>
Vorläufige Fassung, erzeugt am {today.day}. {MONTHS[today.month - 1]} {today.year} aus den TEI-Dateien der Edition</p>
</section>
<section class="front">
<h2 class="sec">Zu dieser Ausgabe</h2>
<p>Die Ausgabe enthält {len(letters)} Briefe aus den Jahren {first} bis {last}, von denen {n_l} von Laßberg
und {len(letters) - n_l} von {esc(other.split()[-1])} stammen. Sie stehen in zeitlicher Folge und sind durchgezählt,
die Nummer der digitalen Edition und die Nummer im Verzeichnis von Harris (1991) stehen in der Zeile zur Überlieferung.
{"Undatierte Briefe stehen am Ende." if undated else ""}</p>
<p>Der Text folgt der zeilengenauen Transkription der digitalen Edition, gibt sie aber als Lesetext wieder.
Die Zeilenumbrüche der Vorlage sind aufgehoben, und am Zeilenende getrennte Wörter sind zusammengezogen.
Ein Seitenwechsel der Vorlage erscheint als |2|. Schreibung und Zeichensetzung der Briefe bleiben unverändert.
Unleserliche Stellen stehen als […], unsichere Lesungen in ⟨ ⟩, Zusätze über der Zeile in ⌈ ⌉, und Vermerke des Empfängers
sind in eckigen Klammern kursiv wiedergegeben.</p>
<p>Unter jedem Brief stehen die Erläuterungen, insgesamt {notes_total}. Eine Erläuterung nennt die Person, den Ort, das Werk oder
die Handschrift, auf die sich die Stelle nach den Registern der Edition bezieht. Sie steht bei der ersten Erwähnung
im Brief und nur dort, wo der Wortlaut den Registernamen nicht schon vollständig nennt. Alle Erwähnungen verzeichnen
die Register am Ende, die auf die Briefnummern verweisen. Mit „Wahrscheinlich“ beginnen Zuordnungen, die die Edition als unsicher
auszeichnet. Die Regesten vor den Brieftexten und ein Teil der Erläuterungen sind maschinell erzeugt und redaktionell geprüft.</p>
<h2 class="sec" style="margin-top:9mm">Verzeichnis der Briefe</h2>
<div class="toc">{toc}</div>
</section>"""
    body = front + '<div class="letters-start">' + "\n".join(l.html() for l in letters) + "</div>"
    body += ('<section class="index"><h2 class="sec">Register</h2><p>Die Zahlen verweisen auf die Briefnummern.</p>'
             + index("person", "Personen") + index("place", "Orte") + index("work", "Werke")
             + index("ms", "Handschriften und Exemplare") + "</section>")
    doc = (f'<!DOCTYPE html><html lang="de"><head><meta charset="utf-8"/><title>Briefwechsel Laßberg – {esc(other)}'
           f"</title><style>{CSS}</style></head><body>{body}</body></html>")
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.with_suffix(".html").write_text(doc, encoding="utf-8")
    print(f"{len(letters)} letters, {notes_total} notes -> {out.with_suffix('.html')}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--correspondent", default="lassberg-correspondent-0367")
    ap.add_argument("--out", default=str(ROOT / "build/edition/lassberg-wackernagel"))
    a = ap.parse_args()
    build(a.correspondent, a.out)
    # PDF: chrome-headless-shell --no-pdf-header-footer --print-to-pdf=<out>.pdf file://<out>.html
