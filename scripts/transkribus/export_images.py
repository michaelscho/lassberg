#!/usr/bin/env python3
"""Download the page images of Transkribus documents that have no scan on disk.

For every `done_` document in build/transkribus/done_documents.tsv (see sync_gt.py) whose register
key has no folder in unsorted_scans/Digitalisate/ or data/blb/, the original page images are
downloaded into unsorted_scans/Transkribus/<key>/<key>_NNN.<ext>. That folder is a normal delivery
folder for the scan pipeline (unsorted_scans/_pipeline/lassberg_scans.py): the ID folder name makes
the pages `bestehend`, so `run.sh sync` + `run.sh apply` copy them into Digitalisate/<key>/.

Needs src/config.py (Transkribus credentials, collection_id). Existing files are not re-downloaded.

Usage:  python scripts/transkribus/export_images.py [--doc DOCID ...] [--all] [--dry-run]
  --doc   only these document ids
  --all   every done_ document, even if a scan exists (second exemplar check)
"""
from __future__ import annotations

import argparse
import csv
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SNAPSHOT = REPO / "build" / "transkribus" / "done_documents.tsv"
OUT = REPO / "unsorted_scans" / "Transkribus"
DIGI = REPO / "unsorted_scans" / "Digitalisate"
BLB = REPO / "data" / "blb"
EXT = {"image/jpeg": ".jpg", "image/tiff": ".tif", "image/png": ".png", "image/jp2": ".jp2"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--doc", nargs="*", default=[])
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    with SNAPSHOT.open(encoding="utf-8") as f:
        docs = [d for d in csv.DictReader(f, delimiter="\t") if d["key"]]
    if a.doc:
        docs = [d for d in docs if d["docId"] in a.doc]
    elif not a.all:
        docs = [d for d in docs if not (DIGI / d["key"]).exists() and not (BLB / d["key"]).exists()]
    print(f"{len(docs)} Dokumente")
    if a.dry_run:
        for d in docs:
            print(f"  {d['docId']}\t{d['title']}\t{d['pages']} Seiten\t-> {OUT.relative_to(REPO) / d['key']}")
        return
    sys.path.insert(0, str(REPO / "src"))
    import config
    from file_selection import TranskribusClient
    c = TranskribusClient()
    n = 0
    for d in docs:
        r = c.session.get(f"{c.BASE}/collections/{config.collection_id}/{d['docId']}/fulldoc")
        r.raise_for_status()
        pages = sorted(r.json()["pageList"]["pages"], key=lambda p: p["pageNr"])
        target = OUT / d["key"]
        target.mkdir(parents=True, exist_ok=True)
        for p in pages:
            stem = target / f"{d['key']}_{p['pageNr']:03d}"
            if list(target.glob(stem.name + ".*")):
                continue
            # without fileType Transkribus serves the uploaded original; 'view' is the JPEG derivative
            img = c.session.get(f"https://files.transkribus.eu/Get?id={p['key']}", timeout=300)
            if img.status_code != 200 or not img.headers.get("content-type", "").startswith("image/"):
                img = c.session.get(p["url"], timeout=300)
                img.raise_for_status()
            ext = EXT.get(img.headers.get("content-type", "").split(";")[0].strip(), Path(p.get("imgFileName", "")).suffix.lower() or ".jpg")
            stem.with_suffix(ext).write_bytes(img.content)
            n += 1
        (target / "transkribus.txt").write_text(f"docId\t{d['docId']}\ntitle\t{d['title']}\n", encoding="utf-8")
        print(f"  {d['key']}: {len(pages)} Seiten (Dokument {d['docId']})")
    print(f"{n} Bilder nach {OUT}")


if __name__ == "__main__":
    main()
