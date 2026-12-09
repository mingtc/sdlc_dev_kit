#!/usr/bin/env python3
# KIT-CLASS: KIT — design tool: makes a pulled canvas's canvas.json and data-props compare byte for byte with what an agent writes.
"""normalise-canvas.py -- one spelling for the two things the canvas's editor re-serialises without changing a value.

usage: normalise-canvas.py PROJECT_DIR [--check]

  PROJECT_DIR  a pulled canvas's project/ folder (canvas.json and the *.dc.html boards)
  --check      write nothing; print what would change; exit 1 if anything would

  canvas.json   keys sorted, two-space indent, a final newline, and an empty "attachments": {} dropped (the editor adds it; absent is empty)
  *.dc.html     the data-props attribute of the board's <script type="text/x-dc" ...> becomes single-quoted compact JSON, key order kept,
                only & and ' escaped; every other byte of the file is left alone

The spelling is the one the design type's format rules ask for: the attribute single-quoted, & as &amp;, a literal ' as &#39;.
Why: a page save rewrote one line's quotes to &quot; and sorted canvas.json, and the drift checks and approvals then read a change where no
value moved. Run it on a pull before the files are compared or committed. It is idempotent. The pulled file's sha and the normalised file's
sha differ when it rewrote anything: the pull records both (see the design-pull skill).
Prints `normalised <path>` per file changed (`would normalise <path>` with --check). A file it cannot parse is named on stderr and left
untouched (`UNREAD <path>: <why>`), never passed as fine.
Exit 0 done or nothing to do (and --help); 1 --check found a file it would change; 2 a file could not be read, or bad usage.
Python 3 standard library only.
"""
import html, html.entities, json, re, sys
from pathlib import Path

# quote-aware: a `>` inside a quoted attribute value (a props value holding `Next >`) does not end the tag; the three branches start with
# distinct characters, so a tag is read one way only, and none consumes `<`, so a `<script` never closed ends at the next `<` and the read stays linear
TAG = re.compile(r'''<script\b(?=(?:"[^"]*"|'[^']*'|[^<>"'])*?\btype=["']text/x-dc["'])(?:"[^"]*"|'[^']*'|[^<>"'])*>''')
ATTR = re.compile(r'''(\bdata-props=)(?:"([^"]*)"|'([^']*)')''')


CHARREF = re.compile(r'&(?:#[0-9]+;?|#[xX][0-9a-fA-F]+;?|[A-Za-z][A-Za-z0-9]*;?)')


def attr_unescape(raw):
    """An attribute value's character references as a browser reads them. A numeric reference, and a named one ending in `;`, decode as
    html.unescape does. A named one with no `;` is the longest legacy name that starts the run of letters and digits, and it decodes only
    when the run does not continue and the next character is not `=` or an ASCII letter or digit: `?a=1&copy=2`, `&copyx`, `a&ampb`
    and `?x=1&notify&y=2` stay as written, since a browser keeps them so in an attribute."""
    def one(m):
        ref = m.group(0)
        if ref.startswith('&#') or (ref.endswith(';') and ref[1:] in html.entities.html5):
            return html.unescape(ref)
        run = ref[1:].rstrip(';')
        for n in range(len(run), 1, -1):
            if run[:n] in html.entities.html5:                    # a name without its `;`: only the legacy ones are keys
                after = run[n:n + 1] or raw[m.end():m.end() + 1]
                if after == '=' or (after.isascii() and after.isalnum()):
                    return ref
                return html.unescape('&' + run[:n]) + ref[1 + n:]
        return ref
    return CHARREF.sub(one, raw)


def canon_props(m):
    raw = m.group(2) if m.group(2) is not None else m.group(3)
    obj = json.loads(attr_unescape(raw))
    s = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).replace('&', '&amp;').replace("'", '&#39;')
    return m.group(1) + "'" + s + "'"


def norm_html(text):
    return TAG.sub(lambda t: ATTR.sub(canon_props, t.group(0)), text)


def norm_canvas(text):
    obj = json.loads(text)
    if not isinstance(obj, dict):
        raise ValueError('canvas.json is not a JSON object')
    if obj.get('attachments') == {}:
        del obj['attachments']
    return json.dumps(obj, indent=2, sort_keys=True, ensure_ascii=False) + '\n'


def main(argv):
    if len(argv) == 2 and argv[1] in ('-h', '--help'):
        print(__doc__)
        return 0
    args = [a for a in argv[1:] if a != '--check']
    check = len(args) != len(argv) - 1
    if len(args) != 1 or args[0].startswith('-'):
        print(__doc__)
        return 2
    d = Path(args[0])
    if not d.is_dir():
        print('normalise-canvas: %s is not a folder' % d, file=sys.stderr)
        return 2
    rc, changed = 0, 0
    todo = ([d / 'canvas.json'] if (d / 'canvas.json').is_file() else []) + sorted(d.rglob('*.dc.html'))
    for f in todo:
        try:
            with open(f, encoding='utf-8', newline='') as fh:
                old = fh.read()
            new = norm_canvas(old) if f.name == 'canvas.json' else norm_html(old)
        except (ValueError, OSError) as e:   # a UnicodeDecodeError is a ValueError; a dangling link or an unreadable file is an OSError
            print('UNREAD %s: %s' % (f, e), file=sys.stderr)
            rc = 2
            continue
        if new != old:
            changed += 1
            if not check:
                with open(f, 'w', encoding='utf-8', newline='') as fh:
                    fh.write(new)
            print(('would normalise %s' if check else 'normalised %s') % f.relative_to(d))
    return rc or (1 if check and changed else 0)


if __name__ == '__main__':
    sys.exit(main(sys.argv))
