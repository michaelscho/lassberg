#!/usr/bin/env python3
"""Keep <correspContext> in the letter files in step with the letter references in the text.

A letter that names another letter marks the passage as
<rs type="letter" key="../register/lassberg-letters.xml#lassberg-letter-NNNN"> (docs/TEI.md,
"Verweise auf andere Briefe"). This script mirrors these references into the header, as
<correspContext> directly after <note type="mentioned"> inside <correspDesc>:

    <ref type="replyTo"   target="...#lassberg-letter-1786">Sender an Empfänger, Datum</ref>
    <ref type="repliedBy" target="...#lassberg-letter-1787">...</ref>
    <ref type="mentioned" target="...#lassberg-letter-1785">...</ref>

- "replyTo" is an editorial statement and is never derived. The script keeps every existing
  replyTo and only refreshes its label. Set it by hand (or with --reply).
- "repliedBy" is derived from the replyTo entries of all other letter files.
- "mentioned" is derived from the rs keys in the transcription that are neither replyTo nor
  repliedBy.

Labels come from data/register/lassberg-letters.xml. Files are edited as text, so that the
formatting of the rest of the file stays as it is. The script is idempotent.

Usage:
    python scripts/sync_corresp_context.py                 # all letter files
    python scripts/sync_corresp_context.py 1786 1787       # only these (repliedBy still global)
    python scripts/sync_corresp_context.py --check         # report, write nothing
    python scripts/sync_corresp_context.py --reply 1787=1786   # 1787 answers 1786
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LETTERS = ROOT / 'data' / 'letters'
REGISTER = ROOT / 'data' / 'register' / 'lassberg-letters.xml'
PREFIX = '../register/lassberg-letters.xml#'
MONTHS = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September',
          'Oktober', 'November', 'Dezember']

CTX_RE = re.compile(r'[ \t]*<correspContext>.*?</correspContext>[ \t]*\n?', re.S)
REF_RE = re.compile(r'<ref type="(\w+)" target="[^"#]*#(lassberg-letter-\d+)"')
DIV_RE = re.compile(r'<div type="(?:original|print)".*?</div>', re.S)
RS_RE = re.compile(r'<rs\b[^>]*type="letter"[^>]*>')


def labels():
    text = REGISTER.read_text(encoding='utf8')
    out = {}
    for m in re.finditer(r'<correspDesc\b[^>]*key="(lassberg-letter-\d+)".*?</correspDesc>', text, re.S):
        e = m.group(0)
        names = [re.sub(r'\s+', ' ', n).strip() for n in re.findall(r'<persName[^>]*>([^<]*)</persName>', e)]
        when = re.search(r'<date[^>]*when="([^"]+)"', e)
        date = ''
        if when:
            q = when.group(1).split('-')
            if len(q) == 3:
                date = f'{int(q[2])}. {MONTHS[int(q[1]) - 1]} {q[0]}'
            elif len(q) == 2:
                date = f'{MONTHS[int(q[1]) - 1]} {q[0]}'
            else:
                date = q[0]
        # alternative date of a possibly misdated letter (register: note type="dating" with a date)
        alt = re.search(r'<note type="dating"[^>]*>.*?<date[^>]*when="(\d{4})-(\d\d)-(\d\d)"', e, re.S)
        if alt and date:
            date += f' (möglicherweise {int(alt.group(3))}. {MONTHS[int(alt.group(2)) - 1]} {alt.group(1)})'
        label = (names[0] if names else 'Unbekannt') + ' an ' + (names[1] if len(names) > 1 else 'Unbekannt')
        out[m.group(1)] = label + (', ' + date if date else '')
    return out


def read(path):
    text = path.read_text(encoding='utf8')
    ctx = CTX_RE.search(text)
    reply = [k for (t, k) in (REF_RE.findall(ctx.group(0)) if ctx else []) if t == 'replyTo']
    mentioned = []
    div = DIV_RE.search(text)
    if div:
        for rs in RS_RE.findall(div.group(0)):
            key = re.search(r'key="([^"]*)"', rs)
            for k in (key.group(1).split() if key else []):
                k = k.split('#')[-1]
                if k.startswith('lassberg-letter-') and k not in mentioned:
                    mentioned.append(k)
    return text, reply, mentioned


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('ids', nargs='*', help='letter numbers (default: all files)')
    ap.add_argument('--check', action='store_true', help='report changes, write nothing')
    ap.add_argument('--reply', action='append', default=[], metavar='A=B',
                    help='record that letter A answers letter B')
    args = ap.parse_args()

    lab = labels()
    files = {p.stem: p for p in sorted(LETTERS.glob('lassberg-letter-*.xml'))}
    state = {k: read(p) for k, p in files.items()}
    reply = {k: list(v[1]) for k, v in state.items()}
    for pair in args.reply:
        a, b = (f'lassberg-letter-{int(x):04d}' for x in pair.split('='))
        if a not in files:
            sys.exit(f'{a}: no letter file')
        if b not in reply[a]:
            reply[a].append(b)
    replied_by = {}
    for a, targets in reply.items():
        for b in targets:
            replied_by.setdefault(b, []).append(a)

    only = {f'lassberg-letter-{int(x):04d}' for x in args.ids}
    touched = only | {b for a in only for b in reply.get(a, [])} if only else set(files)
    changed = 0
    for key in sorted(touched):
        if key not in files:
            print(f'{key}: no letter file', file=sys.stderr)
            continue
        text, _, mentioned = state[key]
        refs = [('replyTo', k) for k in reply[key]]
        refs += [('repliedBy', k) for k in sorted(replied_by.get(key, []))]
        seen = {k for _, k in refs}
        refs += [('mentioned', k) for k in mentioned if k not in seen]
        missing = [k for _, k in refs if k not in lab]
        if missing:
            print(f'{key}: not in the register: {", ".join(missing)}', file=sys.stderr)
            refs = [r for r in refs if r[1] in lab]
        new = CTX_RE.sub('', text)
        if refs:
            block = '                <correspContext>\n' + ''.join(
                f'                    <ref type="{t}" target="{PREFIX}{k}">{lab[k]}</ref>\n' for t, k in refs
            ) + '                </correspContext>\n'
            end = new.find('</correspDesc>')
            if end < 0:
                print(f'{key}: no </correspDesc>, skipped', file=sys.stderr)
                continue
            line_start = new.rfind('\n', 0, end) + 1
            if new[line_start:end].strip():      # </correspDesc> does not stand on a line of its own
                new = new[:end] + '\n' + block + '            ' + new[end:]
            else:
                new = new[:line_start] + block + new[line_start:]
        if new != text:
            changed += 1
            print(f'{key}: {len(refs)} references' + (' (would change)' if args.check else ''))
            if not args.check:
                files[key].write_text(new, encoding='utf8')
    print(f'{changed} files {"would change" if args.check else "changed"}')


if __name__ == '__main__':
    main()
