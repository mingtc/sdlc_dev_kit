#!/usr/bin/env python3
# KIT-CLASS: KIT — design tool: one SVG and its slice insets to a web border-image, an iOS image set and Android .9.png files, with the .9.png marker check. A report tool, never a gate.
"""slice-asset.py -- a stretchable asset: one SVG and its slice insets, written for the web, iOS and Android.

usage: slice-asset.py ASSET.svg [--record PATH] [--out DIR] [--densities LIST | --raster DENSITY=PNG ...] [--chrome PATH] [--timeout S]
       slice-asset.py --check FILE.9.png [--expect T,R,B,L@SCALE]

  ASSET.svg    the art, its size in its width and height, whole pixels (px or unitless): a viewBox alone is refused, because a browser
               fits an SVG with no size of its own to the element before it takes the slice. Its name, the file name without .svg, is
               the asset's name on every platform, so it is what Android allows: a lowercase letter, then lowercase letters, digits
               and underscores.
  --record     the asset's provenance record (default: ASSET.asset.json beside the SVG), a JSON object with a non-empty "prompt",
               "model", "seed" and "licence" (a hand-drawn SVG says "model": "none" and "seed": "none") and "slice": {"top", "right",
               "bottom", "left"}, whole pixels at 1x, the corner cells' size. requirements/design/README.md § Stretchable assets has the rule.
  --out        where the outputs go (default: a directory named for the asset beside the SVG):
                 web/<name>.css and web/<name>.svg       a border-image whose slice is the insets, with fill, stretched
                 ios/<name>.imageset/                    the SVG and a Contents.json holding the cap insets (9-part, the centre stretched)
                 android/drawable-<dpi>/<name>.9.png     the art at that density inside the one-pixel frame of nine-patch markers
                 <name>.slice.json                       what was written from what, and whether the decoration rule was checked
               A run replaces the files these names give and no others: a .9.png at one of them that it does not write is removed and named
               (REMOVED), so no output is left beside a record that no longer covers it, and any other file in the image set is kept
               and named (KEPT), because the Contents.json a run writes refers to <name>.svg alone.
  --densities  the Android densities Chrome rasterises: mdpi (1), hdpi (1.5), xhdpi (2), xxhdpi (3), xxxhdpi (4); default all five.
  --raster     DENSITY=PNG, repeatable: a raster you supply for that density (8-bit RGB or RGBA), used instead of Chrome. The densities
               written are then those given. Its size must be the art's at that density, each side rounded half up (RASTER-SIZE).
  --chrome     the Chrome or Chromium to rasterise with; else $CHROME, the usual names on PATH, or the macOS application.
  --timeout    seconds Chrome may take per density (default 60).

THE INSETS AT A DENSITY round outward: an inset of 3 at hdpi (4.5) is 5, so a corner is never stretched. The .9.png marks the stretch
span, the cells between the insets, on its top and left edges in opaque black; it writes no content-padding marks (bottom and right),
so Android pads to the stretch span.

THE DECORATION RULE (DECORATION-OUTSIDE-CORNERS): decoration sits only in the corner cells. On each raster, an edge cell must be the
same along its stretch axis (the top and bottom edges along x, the left and right along y) and the centre the same throughout, to
within 2 per channel (anti-aliasing); the one-pixel band either side of each slice line is skipped, because that is where resampling
bleeds across it. An edge or a centre with too little left to compare at a density (a span of two or three pixels, an edge one pixel thick) is named
as not compared there and recorded so in <name>.slice.json. The rule is read on a raster only: a run with no raster (no Chrome and no
--raster) writes the web and iOS outputs, says the rule was not checked, records it so in <name>.slice.json, and exits 3.

Refused, exit 2, nothing written: BAD-NAME, BAD-SVG, BAD-RECORD, PROVENANCE-INCOMPLETE, BAD-INSETS (not whole pixels, negative, or no
centre cell at a density), BAD-DENSITY, BAD-RASTER, RASTER-SIZE, DECORATION-OUTSIDE-CORNERS, INPUT-IN-OUTPUT (the SVG, its record or a
raster is a file the run would replace), an argument error. Exit 1: Chrome did not start or gave no raster of the art (RASTER-FAILED), nothing
written; or an output could not be written (WRITE-FAILED), which says what is left. Exit 3: everything a run could write is written, and
the rule was not checked: CHROME-ABSENT, as above, or DECORATION-UNCHECKED, a cell no density could compare. Exit 0: everything written,
each cell compared on one raster at least. A TERM, HUP or INT stops Chrome and removes the scratch directory.

--check reads a .9.png and holds its frame to what this tool writes, exit 1 on any finding: every frame pixel transparent or opaque
black (MARKER-NOT-BLACK), the four frame corners transparent (CORNER-SET), one run on the top edge and one on the left (RUN-MISSING,
RUN-SPLIT), at most one on the bottom and the right; with --expect, the 1x insets and the density's scale, the two runs are where the
outward-rounded insets put them (RUN-MISMATCH). Exit 2: not a PNG this tool reads.

NOT CHECKED HERE: the aapt2 compile of a .9.png, actool on the image set, and a Kotlin or Swift build that uses them. A .9.png is
written with one IDAT, no time or text chunk and zlib level 9, so two runs give the same bytes wherever Python's zlib is zlib itself
(a zlib-ng build can compress differently; the pixels are the same).
Python 3 standard library only; Chrome is needed only to rasterise.
"""
import argparse, hashlib, json, math, os, re, shutil, signal, struct, subprocess, sys, tempfile, zlib
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render import Signalled, find_chrome, kill_group, on_signal  # noqa: E402  (render.py sits beside this tool; both are placed together)

DENSITIES = [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]
SCALE = dict(DENSITIES)
TOL = 2
BLACK, CLEAR = (0, 0, 0, 255), (0, 0, 0, 0)
FIELDS = ('prompt', 'model', 'seed', 'licence')
SIDES = ('top', 'right', 'bottom', 'left')
RULE = '±2 per channel, the one-pixel band either side of each slice line skipped'
NOT_VERIFIED = 'the aapt2 compile of the .9.png files, actool on the image set, and a Kotlin or Swift build that uses them'


class Refused(Exception):
    pass


class WriteFailed(Exception):
    pass


def scaled(n, s):
    """The art's side at a density: rounded half up, as Chrome sizes a screenshot."""
    return int(math.floor(n * s + 0.5))


def outward(n, s):
    """An inset at a density: rounded up, so a corner cell never shrinks into the stretch span."""
    return int(math.ceil(round(n * s, 6)))


# ---- PNG, 8-bit, non-interlaced ------------------------------------------------------------------------------------------------

def png_read(path):
    try:
        with open(path, 'rb') as fh:
            d = fh.read()
    except OSError as e:
        raise Refused('BAD-RASTER %s: %s' % (path, e.strerror))
    if d[:8] != b'\x89PNG\r\n\x1a\n':
        raise Refused('BAD-RASTER %s: not a PNG' % path)
    pos, idat, ihdr = 8, b'', None
    while pos + 8 <= len(d):
        n, t = struct.unpack('>I4s', d[pos:pos + 8])
        body = d[pos + 8:pos + 8 + n]
        if t == b'IHDR':
            if len(body) < 13:
                raise Refused('BAD-RASTER %s: the IHDR chunk is short' % path)
            ihdr = struct.unpack('>IIBBBBB', body[:13])
        elif t == b'IDAT':
            idat += body
        elif t == b'IEND':
            break
        pos += 12 + n
    if not ihdr:
        raise Refused('BAD-RASTER %s: no IHDR chunk' % path)
    w, h, depth, ctype, _, _, inter = ihdr
    if depth != 8 or ctype not in (2, 6) or inter != 0:
        raise Refused('BAD-RASTER %s: bit depth %d, colour type %d, interlace %d; this tool reads 8-bit RGB or RGBA, not interlaced'
                      % (path, depth, ctype, inter))
    if not w or not h:
        raise Refused('BAD-RASTER %s: its size is %dx%d' % (path, w, h))
    bpp = 4 if ctype == 6 else 3
    stride = w * bpp
    try:
        raw = zlib.decompress(idat)
    except zlib.error as e:
        raise Refused('BAD-RASTER %s: %s' % (path, e))
    if len(raw) < h * (stride + 1):
        raise Refused('BAD-RASTER %s: the image data is short' % path)
    prev, px = bytearray(stride), []
    for row in range(h):
        f = raw[row * (stride + 1)]
        cur = bytearray(raw[row * (stride + 1) + 1:(row + 1) * (stride + 1)])
        if f > 4:
            raise Refused('BAD-RASTER %s: row %d has filter %d' % (path, row, f))
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            b = prev[i]
            if f == 1:
                cur[i] = (cur[i] + a) & 255
            elif f == 2:
                cur[i] = (cur[i] + b) & 255
            elif f == 3:
                cur[i] = (cur[i] + (a + b) // 2) & 255
            elif f == 4:
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                cur[i] = (cur[i] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        prev = cur
        if bpp == 4:
            px.append([tuple(cur[x * 4:x * 4 + 4]) for x in range(w)])
        else:
            px.append([tuple(cur[x * 3:x * 3 + 3]) + (255,) for x in range(w)])
    return w, h, px


def png_bytes(px):
    """RGBA rows to PNG bytes: IHDR, one IDAT, IEND; filter 0 on every row, zlib level 9; no time, text or colour-space chunk."""
    w, h = len(px[0]), len(px)
    raw = b''.join(b'\0' + bytes(v for p in row for v in p) for row in px)

    def chunk(t, body):
        return struct.pack('>I', len(body)) + t + body + struct.pack('>I', zlib.crc32(t + body) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


# ---- the rules ---------------------------------------------------------------------------------------------------------------

def svg_size(path, art):
    try:
        root = ET.fromstring(art)
    except (ET.ParseError, ValueError, LookupError) as e:
        raise Refused('BAD-SVG %s: %s' % (path, e))
    if root.tag != '{http://www.w3.org/2000/svg}svg':
        raise Refused('BAD-SVG %s: the root element is <%s>, not an <svg> with xmlns="http://www.w3.org/2000/svg", and a browser draws no other'
                      % (path, root.tag))

    def whole(v):
        v = (v or '').strip()
        if v.endswith('px'):
            v = v[:-2].strip()
        return int(float(v)) if re.match(r'^\+?[0-9]+(\.0*)?$', v) and float(v) > 0 else None
    w, h = whole(root.get('width')), whole(root.get('height'))
    if w is None or h is None:
        vb = [whole(v) for v in (root.get('viewBox') or '').replace(',', ' ').split()[2:]]
        said = ' and '.join('%s is %s' % (k, 'absent' if root.get(k) is None else '"%s"' % root.get(k)) for k in ('width', 'height'))
        raise Refused('BAD-SVG %s: %s. Give the <svg> both in whole pixels%s: with no size of its own a browser fits the art to the element '
                      'before it takes the slice.' % (path, said, ', as its viewBox has them: width="%d" height="%d"' % tuple(vb) if len(vb) == 2 and all(vb) else ''))
    return w, h


def read_record(path):
    try:
        with open(path, encoding='utf-8') as fh:
            rec = json.load(fh)
    except OSError as e:
        raise Refused('BAD-RECORD %s: %s. The provenance record sits beside the SVG as <name>.asset.json (or give --record).' % (path, e.strerror))
    except ValueError as e:
        raise Refused('BAD-RECORD %s: not JSON (%s)' % (path, e))
    if not isinstance(rec, dict):
        raise Refused('BAD-RECORD %s: not a JSON object' % path)
    missing = [k for k in FIELDS if isinstance(rec.get(k), bool) or not str(rec.get(k) if rec.get(k) is not None else '').strip()]
    if missing:
        raise Refused('PROVENANCE-INCOMPLETE %s: no %s. Every asset is committed with its prompt, model, seed and licence; a hand-drawn '
                      'one says "model": "none" and "seed": "none".' % (path, ', '.join(missing)))
    sl = rec.get('slice')
    if not isinstance(sl, dict):
        raise Refused('BAD-INSETS %s: no "slice" object holding top, right, bottom and left' % path)
    ins = {}
    for k in SIDES:
        v = sl.get(k)
        if isinstance(v, bool) or not isinstance(v, int) or v < 0:
            raise Refused('BAD-INSETS %s: slice.%s is %s, not a whole number of pixels at 1x, 0 or more' % (path, k, json.dumps(v)))
        ins[k] = v
    return rec, ins


def cells(w, h, s, ins):
    t, r, b, l = (outward(ins[k], s) for k in SIDES)
    return scaled(w, s), scaled(h, s), t, r, b, l


def decoration(px, w, h, t, r, b, l):
    """-> (the first pixel of each edge cell and of the centre that differs from its reference by more than TOL in a channel, the cells with
    nothing to compare). A cell one pixel long is the same along its axis whatever it holds, so it counts as compared."""
    def same(p, q):
        return (p[3] <= TOL and q[3] <= TOL) or all(abs(p[i] - q[i]) <= TOL for i in range(4))
    bandx, bandy = {l - 1, l, w - r - 1, w - r}, {t - 1, t, h - b - 1, h - b}
    cx = [x for x in range(l, w - r) if x not in bandx]
    cy = [y for y in range(t, h - b) if y not in bandy]
    found, bare = [], []
    for cell, n, rest, along, span in (('top', t, set(range(0, t)) - bandy, cx, w - l - r), ('bottom', b, set(range(h - b, h)) - bandy, cx, w - l - r),
                                       ('left', l, set(range(0, l)) - bandx, cy, h - t - b), ('right', r, set(range(w - r, w)) - bandx, cy, h - t - b)):
        if n and span > 1 and (not rest or len(along) < 2):
            bare.append(cell)
    if min(len(cx), len(cy)) < 2 and (w - l - r) * (h - t - b) > 1:      # it stretches both ways, so it is compared both ways or named
        bare.append('centre')
    for cell, rows in (('top', range(0, t)), ('bottom', range(h - b, h))):
        for y in rows:
            if y in bandy or len(cx) < 2:
                continue
            hit = next((x for x in cx[1:] if not same(px[y][x], px[y][cx[0]])), None)
            if hit is not None:
                found.append((cell, (hit, y), (cx[0], y)))
                break
    for cell, cols in (('left', range(0, l)), ('right', range(w - r, w))):
        for x in cols:
            if x in bandx or len(cy) < 2:
                continue
            hit = next((y for y in cy[1:] if not same(px[y][x], px[cy[0]][x])), None)
            if hit is not None:
                found.append((cell, (x, hit), (x, cy[0])))
                break
    if cx and cy:
        hit = next(((x, y) for y in cy for x in cx if not same(px[y][x], px[cy[0]][cx[0]])), None)
        if hit:
            found.append(('centre', hit, (cx[0], cy[0])))
    return [(c, a, px[a[1]][a[0]], ref, px[ref[1]][ref[0]]) for c, a, ref in found], bare


def drawn(px):
    return any(p[3] for row in px for p in row)


def ninepatch(px, w, h, t, r, b, l):
    rows = [[BLACK if 1 + l <= x < 1 + w - r else CLEAR for x in range(w + 2)]]
    for y in range(h):
        rows.append([BLACK if t <= y < h - b else CLEAR] + list(px[y]) + [CLEAR])
    rows.append([CLEAR] * (w + 2))
    return rows


# ---- Chrome ------------------------------------------------------------------------------------------------------------------

def chrome_raster(chrome, art, w, h, s, timeout):
    tmp, proc = tempfile.mkdtemp(prefix='slice-asset-'), None
    try:
        with open(os.path.join(tmp, 'a.svg'), 'wb') as fh:
            fh.write(art)
        page, shot = os.path.join(tmp, 'page.html'), os.path.join(tmp, 'shot.png')
        with open(page, 'w', encoding='utf-8') as fh:
            fh.write('<!doctype html><html><head><style>html,body{margin:0;padding:0;background:transparent;overflow:hidden}'
                     'img{display:block;width:%dpx;height:%dpx}</style></head><body><img src="a.svg" onerror="this.remove()"></body></html>' % (w, h))
        cmd = [chrome, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', '--no-default-browser-check',
               '--user-data-dir=' + os.path.join(tmp, 'profile'), '--force-device-scale-factor=%s' % s,
               '--default-background-color=00000000', '--screenshot=' + shot, '--window-size=%d,%d' % (w, h), 'file://' + page]
        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        except OSError as e:
            return None, '%s cannot be run: %s. Give another with --chrome, or a raster with --raster DENSITY=PNG' % (chrome, e.strerror)
        try:
            proc.wait(timeout)
        except subprocess.TimeoutExpired:
            return None, 'Chrome took longer than %ss' % timeout
        kill_group(proc)      # its helpers may still be writing
        if not os.path.isfile(shot):
            return None, 'Chrome wrote no PNG (exit %s)' % proc.returncode
        try:
            got = png_read(shot)
        except Refused as e:
            return None, str(e)
        if not drawn(got[2]):      # onerror took a picture that did not load out of the page
            return None, 'Chrome drew nothing: the SVG did not load, or it is transparent throughout'
        return got, None
    finally:
        if proc:
            kill_group(proc)
        shutil.rmtree(tmp, ignore_errors=True)


# ---- the outputs -------------------------------------------------------------------------------------------------------------

def css(name, ins):
    t, r, b, l = (ins[k] for k in SIDES)
    return ('/* %s: written by scripts/design/slice-asset.py from %s.svg and %s.asset.json; edit those and run it again. */\n'
            '.%s {\n  border-style: solid;\n  border-width: %dpx %dpx %dpx %dpx;\n  border-image-source: url("%s.svg");\n'
            '  border-image-slice: %d %d %d %d fill;\n  border-image-repeat: stretch;\n}\n'
            % (name, name, name, name, t, r, b, l, name, t, r, b, l))


def contents(name, w, h, ins):
    doc = {'images': [{'filename': name + '.svg', 'idiom': 'universal',
                       'resizing': {'mode': '9-part', 'center': {'mode': 'stretch', 'width': w - ins['left'] - ins['right'],
                                                                 'height': h - ins['top'] - ins['bottom']},
                                    'cap-insets': {k: ins[k] for k in SIDES}}}],
           'info': {'author': 'slice-asset.py', 'version': 1},
           'properties': {'preserves-vector-representation': True}}
    return json.dumps(doc, indent=2, sort_keys=True) + '\n'


def sha(path):
    with open(path, 'rb') as fh:
        return hashlib.sha256(fh.read()).hexdigest()


def imageset(out, name):
    return os.path.join(out, 'ios', name + '.imageset')


def own_paths(out, name):
    """This asset's files under OUT, existing or not: what a run replaces. Known by name alone, so a run that was cut short leaves none unknown."""
    p = [os.path.join(out, 'web', name + '.css'), os.path.join(out, 'web', name + '.svg'), os.path.join(imageset(out, name), name + '.svg'),
         os.path.join(imageset(out, name), 'Contents.json'), os.path.join(out, name + '.slice.json')]
    p += [os.path.join(out, 'android', 'drawable-' + d, name + '.9.png') for d, _ in DENSITIES]
    return p


def replaced(out, name, given):
    """The first of the GIVEN files that is one a run replaces, by the file itself: another spelling of its path, or a link to it, counts."""
    ids = {(st.st_dev, st.st_ino) for st in (os.lstat(p) for p in own_paths(out, name) if os.path.lexists(p))}
    return next((g for g in given for st in (os.lstat(g), os.stat(g)) if (st.st_dev, st.st_ino) in ids), None)


def clear_own(out, name):
    for p in own_paths(out, name):
        if os.path.lexists(p):
            os.remove(p)
    for d in [os.path.join(out, 'android', 'drawable-' + d) for d, _ in DENSITIES] + [imageset(out, name)] + [os.path.join(out, x) for x in ('android', 'web', 'ios')]:
        try:
            os.rmdir(d)
        except OSError:
            pass


def write(path, data):
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as fh:
            fh.write(data)
    except OSError as e:
        raise WriteFailed('%s: %s' % (path, e.strerror))
    print('WROTE ' + path)


# ---- main --------------------------------------------------------------------------------------------------------------------

def check(path, expect):
    try:
        w, h, px = png_read(path)
    except Refused as e:
        print(str(e).replace('BAD-RASTER', 'BAD-PNG', 1), file=sys.stderr)
        return 2
    found = []
    frame = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(1, h - 1)] + [(w - 1, y) for y in range(1, h - 1)]
    for x, y in frame:
        p = px[y][x]
        if p[3] != 0 and p != BLACK:
            found.append('MARKER-NOT-BLACK (%d,%d) is %s: a frame pixel is transparent or opaque black' % (x, y, '#%02x%02x%02x%02x' % p))
    for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        if px[y][x][3] != 0:
            found.append('CORNER-SET (%d,%d): a corner of the frame is transparent' % (x, y))

    def runs(seq):
        out, s = [], None
        for i, p in list(enumerate(seq, 1)) + [(len(seq) + 1, CLEAR)]:
            if p == BLACK and s is None:
                s = i
            elif p != BLACK and s is not None:
                out.append((s, i))
                s = None
        return out
    edge = {'top': runs(px[0][1:w - 1]), 'left': runs([px[y][0] for y in range(1, h - 1)]),
            'bottom': runs(px[h - 1][1:w - 1]), 'right': runs([px[y][w - 1] for y in range(1, h - 1)])}
    for k, rs in edge.items():
        if not rs and k in ('top', 'left'):
            found.append('RUN-MISSING %s: no stretch marker on the %s edge' % (k, k))
        elif len(rs) > 1:
            found.append('RUN-SPLIT %s: %s; this tool writes one run per edge' % (k, ', '.join('[%d,%d)' % r for r in rs)))
    if expect:
        m = re.match(r'^(\d+),(\d+),(\d+),(\d+)@([0-9]*\.?[0-9]+)$', expect)
        if not m:
            print('BAD-EXPECT %s: give T,R,B,L@SCALE, the 1x insets and the density\'s scale (1, 1.5, 2, 3 or 4)' % expect, file=sys.stderr)
            return 2
        ins = dict(zip(SIDES, (int(v) for v in m.groups()[:4])))
        s = float(m.group(5))
        t, r, b, l = (outward(ins[k], s) for k in SIDES)
        want = {'top': (1 + l, 1 + (w - 2) - r), 'left': (1 + t, 1 + (h - 2) - b)}
        for k, span in want.items():
            if len(edge[k]) == 1 and edge[k][0] != span:
                found.append('RUN-MISMATCH %s: [%d,%d), and the insets %s at %s put it at [%d,%d)' % (k, edge[k][0][0], edge[k][0][1], expect.split('@')[0], m.group(5), span[0], span[1]))
    for f in found:
        print(f)
    if found:
        return 1
    print('OK %s: top [%d,%d) left [%d,%d)' % ((path,) + edge['top'][0] + edge['left'][0]))
    return 0


def generate(a):
    svg = a.svg
    name = os.path.basename(svg)[:-4] if svg.endswith('.svg') else None
    if not name or not re.match(r'^[a-z][a-z0-9_]*$', name):
        raise Refused('BAD-NAME %s: the SVG is <name>.svg, the name a lowercase letter then lowercase letters, digits and underscores '
                      '(what Android allows a resource)' % svg)
    try:
        with open(svg, 'rb') as fh:
            art = fh.read()
    except OSError as e:
        raise Refused('BAD-SVG %s: %s' % (svg, e.strerror))
    w, h = svg_size(svg, art)
    rec_path = a.record or svg[:-4] + '.asset.json'
    rec, ins = read_record(rec_path)
    if ins['left'] + ins['right'] >= w or ins['top'] + ins['bottom'] >= h:
        raise Refused('BAD-INSETS %s: top %d, right %d, bottom %d, left %d leave no centre cell in %dx%d' % ((rec_path,) + tuple(ins[k] for k in SIDES) + (w, h)))
    rec_sha, out = sha(rec_path), a.out or os.path.join(os.path.dirname(svg) or '.', name)

    supplied = {}
    for r in a.raster:
        d, _, p = r.partition('=')
        if d not in SCALE or not p:
            raise Refused('BAD-DENSITY --raster %s: give DENSITY=PNG, the density one of %s' % (r, ', '.join(SCALE)))
        supplied[d] = p
    if supplied and a.densities:
        raise Refused('BAD-DENSITY: give --raster for each density you supply, or --densities for Chrome to rasterise, not both')
    if supplied:
        want = [d for d, _ in DENSITIES if d in supplied]
    else:
        want = [d.strip() for d in (a.densities or ','.join(d for d, _ in DENSITIES)).split(',') if d.strip()]
        bad = [d for d in want if d not in SCALE]
        if bad or not want:
            raise Refused('BAD-DENSITY --densities %s: each one of %s' % (a.densities, ', '.join(SCALE)))
    for d in want:
        sw, sh, t, r, b, l = cells(w, h, SCALE[d], ins)
        if sw - l - r < 1 or sh - t - b < 1:
            raise Refused('BAD-INSETS %s: at %s the insets round outward to %d %d %d %d and leave no centre cell in %dx%d' % (rec_path, d, t, r, b, l, sw, sh))

    rasters, source, chrome, absent = {}, {}, None, None
    for p in supplied.values():
        if not os.path.isfile(p):
            raise Refused('BAD-RASTER %s: no such file' % p)
    hit = replaced(out, name, [svg, rec_path] + list(supplied.values()))
    if hit:
        raise Refused('INPUT-IN-OUTPUT %s: this run would replace that file, and it is an input. Move it out of the output directory (%s), or give '
                      'another --out.' % (hit, out))
    if supplied:
        for d in want:
            sw, sh = scaled(w, SCALE[d]), scaled(h, SCALE[d])
            rw, rh, px = png_read(supplied[d])
            if (rw, rh) != (sw, sh):
                raise Refused('RASTER-SIZE %s: %dx%d, and the art at %s (%s) is %dx%d' % (supplied[d], rw, rh, d, SCALE[d], sw, sh))
            if not drawn(px):
                raise Refused('BAD-RASTER %s: every pixel is transparent. Give a raster of the art.' % supplied[d])
            rasters[d], source[d] = px, 'supplied'
    else:
        env = os.environ.get('CHROME')
        if a.chrome and not shutil.which(a.chrome):
            absent = '--chrome %s does not exist or is not executable' % a.chrome
        elif not a.chrome and env and not shutil.which(env):
            absent = '$CHROME is %s, which does not exist or is not executable' % env
        else:
            chrome = find_chrome(a.chrome)
            if not chrome:
                absent = 'no Chrome or Chromium found (--chrome, $CHROME, PATH, the macOS application)'
        failed = []
        for d in ([] if absent else want):
            sw, sh = scaled(w, SCALE[d]), scaled(h, SCALE[d])
            got, why = chrome_raster(chrome, art, w, h, SCALE[d], a.timeout)
            if got and (got[0], got[1]) != (sw, sh):
                got, why = None, 'Chrome wrote %dx%d, and the art at %s is %dx%d' % (got[0], got[1], d, sw, sh)
            if not got:
                failed.append('RASTER-FAILED %s: %s' % (d, why))
                continue
            rasters[d], source[d] = got[2], 'chrome'
        if failed:
            for f in failed:
                print(f, file=sys.stderr)
            print('Nothing was written.', file=sys.stderr)
            return 1

    found, bare = [], {}
    for d in want:
        if d not in rasters:
            continue
        sw, sh, t, r, b, l = cells(w, h, SCALE[d], ins)
        hits, bare[d] = decoration(rasters[d], sw, sh, t, r, b, l)
        for cell, at, p, ref, q in hits:
            found.append('DECORATION-OUTSIDE-CORNERS %s, the %s %s: (%d,%d) is #%02x%02x%02x%02x and (%d,%d) is #%02x%02x%02x%02x, more than '
                         '±2 per channel apart. Compared along the cell\'s stretch axis, the one-pixel band either side of each slice line '
                         'skipped. Decoration belongs in the corner cells: move it into one, or widen the insets to take it in.'
                         % ((d, cell, 'cell' if cell == 'centre' else 'edge') + at + p + ref + q))
    if found:
        raise Refused('\n'.join(found))

    old = [p for p in own_paths(out, name) if p.endswith('.9.png') and os.path.lexists(p)]
    try:
        clear_own(out, name)
    except OSError as e:
        raise WriteFailed('%s: %s' % (e.filename, e.strerror))
    write(os.path.join(out, 'web', name + '.css'), css(name, ins).encode('utf-8'))
    write(os.path.join(out, 'web', name + '.svg'), art)
    write(os.path.join(imageset(out, name), name + '.svg'), art)
    write(os.path.join(imageset(out, name), 'Contents.json'), contents(name, w, h, ins).encode('utf-8'))
    for f in sorted(set(os.listdir(imageset(out, name))) - {name + '.svg', 'Contents.json'}):
        print('KEPT %s (not written by this tool; the new Contents.json does not refer to it)' % os.path.join(imageset(out, name), f))
    android = {}
    for d in want:
        if d not in rasters:
            continue
        sw, sh, t, r, b, l = cells(w, h, SCALE[d], ins)
        write(os.path.join(out, 'android', 'drawable-' + d, name + '.9.png'), png_bytes(ninepatch(rasters[d], sw, sh, t, r, b, l)))
        android[d] = {'raster': source[d], 'size': [sw + 2, sh + 2], 'insets': {'top': t, 'right': r, 'bottom': b, 'left': l}}
    for p in old:
        if not os.path.lexists(p):
            print('REMOVED ' + p + ' (this run made no raster for it)')
    never = [c for c in ('top', 'bottom', 'left', 'right', 'centre') if android and all(c in bare[d] for d in android)]
    gaps = '; '.join('%s: %s' % (d, ', '.join(bare[d])) for d in android if bare[d])
    if not android:
        checked = 'unchecked: no raster'
    else:
        checked = '%s at %s (%s)' % ('unchecked for ' + ', '.join(never) if never else 'passed', ', '.join(android), RULE) + ('; not compared at ' + gaps if gaps else '')
    stamp = {'tool': 'scripts/design/slice-asset.py', 'name': name, 'size': [w, h], 'insets': ins,
             'svg_sha256': hashlib.sha256(art).hexdigest(), 'record_sha256': rec_sha,
             'android': android, 'decoration_check': checked, 'not_verified': NOT_VERIFIED}
    write(os.path.join(out, name + '.slice.json'), (json.dumps(stamp, indent=2, sort_keys=True, ensure_ascii=False) + '\n').encode('utf-8'))
    if absent:
        print('CHROME-ABSENT: %s; no .9.png was written.' % absent, file=sys.stderr)
        print('DECORATION-OUTSIDE-CORNERS not checked: no raster. Give --raster DENSITY=PNG, or install Chrome or Chromium, and run it again.', file=sys.stderr)
        return 3
    if gaps:
        print('Not compared (too little left between the skipped bands): %s.' % gaps)
    print('Not verified here: %s.' % NOT_VERIFIED)
    if never:
        print('DECORATION-UNCHECKED: no density could compare the %s. Add a larger density, or look at it by eye.' % ', '.join(never), file=sys.stderr)
        return 3
    print('DECORATION-OUTSIDE-CORNERS checked at %s: none (%s).' % (', '.join(android), RULE))
    return 0


def main(argv):
    for f in filter(None, (sys.stdout, sys.stderr)):      # a closed stream is None
        f.reconfigure(errors='replace')      # a terminal that cannot show a character shows a '?', and the exit status stands
    ap = argparse.ArgumentParser(prog='slice-asset.py', usage=__doc__.split('\n\n')[1].replace('usage: ', '', 1),
                                 description=__doc__.split('\n\n', 2)[2], formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('svg', nargs='?')
    ap.add_argument('--record')
    ap.add_argument('--out')
    ap.add_argument('--densities')
    ap.add_argument('--raster', action='append', default=[])
    ap.add_argument('--chrome')
    ap.add_argument('--timeout', type=float, default=60)
    ap.add_argument('--check')
    ap.add_argument('--expect')
    a = ap.parse_args(argv)
    if a.check:
        if a.svg:
            ap.error('--check takes a .9.png, not an SVG as well')
        return check(a.check, a.expect)
    if not a.svg:
        ap.error('give ASSET.svg, or --check FILE.9.png')
    if a.expect:
        ap.error('--expect goes with --check')
    try:
        return generate(a)
    except Refused as e:
        print(str(e), file=sys.stderr)
        print('Nothing was written.', file=sys.stderr)
        return 2
    except WriteFailed as e:
        print('WRITE-FAILED %s' % e, file=sys.stderr)
        print("This asset's earlier outputs may be gone, and only the files named WROTE above are new. Clear what stands in the way and run it again.", file=sys.stderr)
        return 1


if __name__ == '__main__':
    for sg in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT):
        signal.signal(sg, on_signal)
    try:
        sys.exit(main(sys.argv[1:]))
    except Signalled as e:
        sys.exit(128 + e.n)
