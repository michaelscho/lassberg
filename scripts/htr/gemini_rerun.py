#!/usr/bin/env python3
"""Gemini rerun for letter pages that the production HTR run (2026-11-28) did not transcribe.

The production run used gemini-4-argon via the Batch API, but its prompt and pipeline live on the
cluster. This script repeats the Gemini step for selected pages with the same model and a prompt
rebuilt from the conventions of the production output (diplomatic, one manuscript line per text
line, no modernisation, abbreviations unexpanded, `[unlesbar]`).

Steps (work folder build/htr/rerun/<run>/, gitignored data stays out of the repo):
  prepare   pick pages, write JPEG derivatives of the scans in Digitalisate_sortiert/ and
            requests.jsonl (one request per page, key = <letter>_<NNN>)
  test KEY  send one page synchronously and print the text (sanity check of prompt and format)
  submit    upload requests.jsonl and start a batch job (Batch API, file input)
  status    show the job state
  fetch     download the results to results.jsonl and write pages/<key>.txt

Selection (`prepare`): every scan page (from Digitalisate_sortiert/, or with --scan-root from
<root>/<letter>/NNN.tif, e.g. the full-resolution TIFFs where Digitalisate_sortiert only has small JPEGs) of the letters given with --letters, plus with
--dropped-for-recipient every page listed in build/htr/dropped_pages.tsv for letters to that
correspondent key.
API key: environment variable GEMINI_API_KEY_UNI (university account). Nothing is sent before
`test` or `submit`.

Usage:
  python scripts/htr/gemini_rerun.py prepare --run 2026-12-18 --letters lassberg-letter-0084 ... \
         [--dropped-for-recipient lassberg-correspondent-0076]
  python scripts/htr/gemini_rerun.py test --run 2026-12-18 lassberg-letter-0084_001
  python scripts/htr/gemini_rerun.py submit|status|fetch --run 2026-12-18
"""
from __future__ import annotations

import argparse
import base64
import csv
import io
import json
import os
import re
import sys
import time
from pathlib import Path

import requests
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
SCANS = REPO / "Digitalisate_sortiert"
DROPPED = REPO / "build/htr/dropped_pages.tsv"
REGISTER = REPO / "data/register/lassberg-letters.xml"
API = "https://generativelanguage.googleapis.com"
MODEL = os.environ.get("GEMINI_RERUN_MODEL", "gemini-4-argon")
LONG_SIDE = 2400

Image.MAX_IMAGE_PIXELS = None

PROMPT = """You are transcribing one page of a handwritten German letter from the early 19th century \
(correspondence of Joseph von Laßberg, mostly in German Kurrent, sometimes French in Latin script).

Produce a strictly diplomatic transcription:
- One output line per manuscript line, in reading order. Do not join or split lines.
- Keep the spelling exactly as written. Do not modernise or correct: keep k instead of ck \
(Glük, zurük), th (Theil, thun), ey/ei, ß/ss/s, single or double consonants, umlauts and \
capitalisation exactly as on the page.
- Keep abbreviations as written, do not expand them (d., v., u., dß, ds, Hrr., E. D., Lbgr.). \
Write a superscript macron or tilde over a letter as the combining character (m̄, ñ, im̃er).
- Keep the word-division sign at the line end as written: "=" for a double hyphen, "-" for a \
single one.
- Keep punctuation as written, including the parenthesis signs /: ... :/ and dashes.
- Insertions above the line go into the line at the place where they belong. Leave out \
words that are struck through.
- Write [unlesbar] for a word you cannot read. Do not guess names: copy the letters you see.
- Include the writer's own numbers, dates and notes on the page, also in the margin.
- Leave out library stamps, shelfmarks and foliation in pencil by later hands, and the \
digitisation footer.
- Pale or faint ink is writing of this page and must be transcribed, however light it is. \
Output nothing only if the page is blank or shows nothing but mirror-inverted writing (ink showing \
through from the back or an offset from a facing page).

Output only the transcription text, without comments, headings or markup."""

DRAFT_NOTE = """Below the image you also get machine readings of this page by other HTR models. \
They are drafts with many errors, and their line division can differ. Use them only as a hint where \
the image is hard to read. The image is the only authority: never copy a draft reading that the \
image does not support, and never take spelling or line breaks from a draft."""


def line_texts(xml: Path) -> list[str]:
    from lxml import etree
    out = []
    for tl in etree.parse(str(xml)).iter("{*}TextLine"):
        u = tl.find("./{*}TextEquiv/{*}Unicode")
        if u is not None and (u.text or "").strip():
            out.append(u.text.strip())
    return out


def drafts_for(wd: Path, key: str) -> list[tuple[str, str]]:
    """(label, text) of the available drafts: Kraken (dh-unibe/kraken-german-xix-blb-v1) on
    images/<key>.xml, Transkribus German Genius in gg/<key>.txt."""
    d = []
    kx = wd / "images" / f"{key}.xml"
    if kx.exists():
        t = "\n".join(line_texts(kx))
        if t.strip():
            d.append(("Kraken, model kraken-german-xix-blb-v1 (fine-tuned on Laßberg letters)", t))
    gg = wd / "gg" / f"{key}.txt"
    if gg.exists() and gg.read_text(encoding="utf-8").strip():
        label = wd / "gg" / f"{key}.label"   # e.g. Transkribus Ground Truth instead of German Genius
        d.append((label.read_text(encoding="utf-8").strip() if label.exists() else "Transkribus, model German Genius",
                  gg.read_text(encoding="utf-8").strip()))
    return d


def workdir(run: str) -> Path:
    d = REPO / "build/htr/rerun" / run
    d.mkdir(parents=True, exist_ok=True)
    return d


def api_key() -> str:
    k = os.environ.get(os.environ.get("GEMINI_RERUN_KEYVAR", "GEMINI_API_KEY_UNI"))
    if not k:
        sys.exit("API key variable is not set")
    return k


SCAN_ROOT: Path | None = None  # --scan-root: <root>/<letter>/NNN.tif instead of Digitalisate_sortiert


def scan_pages(letter: str) -> list[Path]:
    if SCAN_ROOT is not None:
        return sorted(p for p in (SCAN_ROOT / letter).glob("*.*")
                      if re.fullmatch(r"\d{3}\.(tif|tiff|jpg|jpeg|png)", p.name, re.I))
    return sorted(p for p in (SCANS / letter).glob(f"{letter}_*.*")
                  if re.search(r"_\d{3}\.(tif|tiff|jpg|jpeg|png|jp2)$", p.name, re.I))


def page_key(letter: str, src: Path) -> str:
    return f"{letter}_{re.search(r'(\d{3})\.[^.]+$', src.name).group(1)}"


def letters_to(recipient: str) -> set[str]:
    from lxml import etree
    ns = {"t": "http://www.tei-c.org/ns/1.0"}
    out = set()
    for cd in etree.parse(str(REGISTER)).iterfind(".//t:correspDesc", ns):
        p = cd.find('t:correspAction[@type="received"]/t:persName', ns)
        if p is not None and p.get("key") == recipient:
            out.add(cd.get("key"))
    return out


def request_for(jpeg: bytes, drafts: list[tuple[str, str]] = ()) -> dict:
    prompt = PROMPT
    if drafts:
        prompt += "\n\n" + DRAFT_NOTE + "".join(
            f"\n\n--- Draft: {label} ---\n{text}\n--- end of draft ---" for label, text in drafts)
    return {
        "contents": [{"role": "user", "parts": [
            {"inline_data": {"mime_type": "image/jpeg", "data": base64.b64encode(jpeg).decode()}},
            {"text": prompt},
        ]}],
        "generationConfig": {"temperature": 0, "thinkingConfig": {"thinkingBudget": 0}},
    }


def prepare(a) -> None:
    wd = workdir(a.run)
    img_dir = wd / "images"
    img_dir.mkdir(exist_ok=True)
    pages: list[tuple[str, Path]] = []
    for letter in a.letters or []:
        files = scan_pages(letter)
        if not files:
            print(f"  no scans: {letter}")
        pages += [(letter, f) for f in files]
    if a.dropped_for_recipient:
        to = letters_to(a.dropped_for_recipient)
        with DROPPED.open(encoding="utf-8") as f:
            for r in csv.DictReader(f, delimiter="\t"):
                if r["letter"] in to:
                    n = int(r["dropped_page"])
                    pages += [(r["letter"], p) for p in scan_pages(r["letter"])
                              if int(re.search(r"_(\d{3})\.", p.name).group(1)) == n]
    seen = set()
    with (wd / "requests.jsonl").open("w", encoding="utf-8") as out, \
         (wd / "pages.tsv").open("w", encoding="utf-8") as tsv:
        tsv.write("key\tletter\tscan\n")
        for letter, src in pages:
            key = page_key(letter, src)
            if key in seen:
                continue
            seen.add(key)
            jpg = img_dir / f"{key}.jpg"
            if not jpg.exists():
                im = Image.open(src)
                im = im.convert("RGB")
                im.thumbnail((LONG_SIDE, LONG_SIDE))
                im.save(jpg, quality=90)
            out.write(json.dumps({"key": key, "request": request_for(jpg.read_bytes(), drafts_for(wd, key))}) + "\n")
            tsv.write(f"{key}\t{letter}\t{src.relative_to(REPO) if src.is_relative_to(REPO) else src}\n")
    print(f"{len(seen)} pages -> {wd / 'requests.jsonl'}")


def test(a) -> None:
    wd = workdir(a.run)
    jpg = wd / "images" / f"{a.key}.jpg"
    r = requests.post(f"{API}/v1beta/models/{MODEL}:generateContent", headers={"x-goog-api-key": api_key()},
                      json=request_for(jpg.read_bytes(), drafts_for(wd, a.key)), timeout=600)
    if not r.ok:
        sys.exit(f"{r.status_code} {r.text[:1000]}")
    j = r.json()
    print(text_of(j))
    print("usage:", j.get("usageMetadata"))


def text_of(resp: dict) -> str:
    c = (resp.get("candidates") or [{}])[0]
    return "".join(p.get("text", "") for p in c.get("content", {}).get("parts", [])).strip("\n")


def submit(a) -> None:
    wd = workdir(a.run)
    data = (wd / "requests.jsonl").read_bytes()
    h = {"x-goog-api-key": api_key()}
    start = requests.post(f"{API}/upload/v1beta/files", headers={
        **h, "X-Goog-Upload-Protocol": "resumable", "X-Goog-Upload-Command": "start",
        "X-Goog-Upload-Header-Content-Length": str(len(data)),
        "X-Goog-Upload-Header-Content-Type": "application/jsonl", "Content-Type": "application/json"},
        json={"file": {"display_name": f"lassberg-rerun-{a.run}"}}, timeout=60)
    start.raise_for_status()
    url = start.headers["X-Goog-Upload-URL"]
    up = requests.post(url, headers={"X-Goog-Upload-Offset": "0", "X-Goog-Upload-Command": "upload, finalize",
                                     "Content-Length": str(len(data))}, data=data, timeout=600)
    up.raise_for_status()
    fname = up.json()["file"]["name"]
    r = requests.post(f"{API}/v1beta/models/{MODEL}:batchGenerateContent", headers=h, json={
        "batch": {"display_name": f"lassberg-rerun-{a.run}", "input_config": {"file_name": fname}}}, timeout=60)
    if not r.ok:
        sys.exit(f"{r.status_code} {r.text[:1000]}")
    job = r.json()
    (wd / "batch.json").write_text(json.dumps(job, indent=1))
    print("batch:", job.get("name"), "input:", fname)


def job(a) -> dict:
    wd = workdir(a.run)
    name = json.loads((wd / "batch.json").read_text())["name"]
    r = requests.get(f"{API}/v1beta/{name}", headers={"x-goog-api-key": api_key()}, timeout=60)
    r.raise_for_status()
    return r.json()


def status(a) -> None:
    j = job(a)
    md = j.get("metadata", {})
    print(md.get("state"), json.dumps(md.get("batchStats", {})))


def fetch(a) -> None:
    wd = workdir(a.run)
    j = job(a)
    state = j.get("metadata", {}).get("state")
    if state != "BATCH_STATE_SUCCEEDED":
        sys.exit(f"not finished: {state}")
    resp = j.get("response") or j.get("metadata", {}).get("output", {})
    fname = resp.get("responsesFile")
    r = requests.get(f"{API}/download/v1beta/{fname}:download?alt=media",
                     headers={"x-goog-api-key": api_key()}, timeout=600)
    r.raise_for_status()
    (wd / "results.jsonl").write_bytes(r.content)
    pd = wd / "pages"
    pd.mkdir(exist_ok=True)
    n = err = 0
    for line in r.content.decode("utf-8").splitlines():
        rec = json.loads(line)
        if "error" in rec or "response" not in rec:
            err += 1
            print("  error:", rec.get("key"), str(rec.get("error"))[:200])
            continue
        (pd / f"{rec['key']}.txt").write_text(text_of(rec["response"]) + "\n", encoding="utf-8")
        n += 1
    print(f"{n} pages written to {pd}, {err} errors")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("step", choices=["prepare", "test", "submit", "status", "fetch"])
    ap.add_argument("key", nargs="?")
    ap.add_argument("--run", required=True)
    ap.add_argument("--letters", nargs="*")
    ap.add_argument("--dropped-for-recipient")
    ap.add_argument("--scan-root", type=Path, help="read scans from <root>/<letter>/NNN.tif")
    a = ap.parse_args()
    global SCAN_ROOT
    SCAN_ROOT = a.scan_root
    {"prepare": prepare, "test": test, "submit": submit, "status": status, "fetch": fetch}[a.step](a)


if __name__ == "__main__":
    main()
