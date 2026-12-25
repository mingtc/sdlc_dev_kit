#!/usr/bin/env python3
# KIT-CLASS: KIT — design tool: pin-drift report, pinned artboards vs a later revision. A report, never a gate.
"""pin-drift.py -- for every card past todo/ that pins design states, say whether each pinned state still matches HEAD.

usage: pin-drift.py [--head REV] [--json] [--root DIR] [--design DIR] [--cards DIR] [CARD.md ...]

  no CARD   every <cards>/<shelf>/*.md (and slice, <cards>/subtasks/<parent>/<shelf>/*.md) except the shelves todo, done, declined and history: a card in todo/ is unpinned by
            rule, a landed card's pin is history (a later design change is new work), a declined card builds nothing
  --root    the git repository (default: the working directory);  --cards default `progress` (a path outside --root is
            allowed: a report may read a copy of the board);  --design default `requirements/design` (the registry files
            are <design>/<canvas>/CANVAS.md and the tokens <design>/tokens/*.tokens.json)
  --head    the revision to compare against (default HEAD)
  --json    one JSON object per pinned state instead of the table

A card's `design:` key lists  UX-NNN#state@<commit>  (or `none`). An item with no @<commit> on a card in blocked/ is skipped and named under `not pinned`: the card
was parked from todo/ and is pinned when it leaves.  For each pinned state:

  1. RESOLVE AT THE PIN. The registry (<design>/*/CANVAS.md) is read AT THE PIN, so the UX id gives the artboard
     path as it was then. The same id is resolved again in the registry at --head. A canvas directory that moved between
     the two is followed, never reported as a deletion.
  2. COMPARE BLOBS. Artboard bytes at the pin against the artboard at its HEAD path (git blob ids, so exact), and the
     values of the design tokens the artboard uses: every var(--name) in it names the token whose path, dots as hyphens,
     is `name` (`--color-primary` is `color.primary`), read from <design>/tokens/*.tokens.json at both revisions, aliases
     resolved across every token file. A var is used when the artboard reads it with var() (spaces and case do not matter) or
     declares it in its :root block. A token value changed or removed is drift; a token added is not. A `<ns>.wire.tokens.json` (a greyscale wireframe's) is left out: a change to it is no drift. A local file the
     artboard loads (<link href>, <script src>, <img src>, <dc-import name="N"> as N.dc.html, @import and url() in a style or a
     sheet, through sheets that import sheets and artboards that import artboards: check-design-links.py's `closure`, the one
     list the gate and the approvals use too; a leading `/` is read from the canvas's project directory) is compared by bytes:
     changed is drift. For a state of an artboard with data-state marks the closure and the tokens are those of the markup the
     state shows: its own branches and the markup outside every branch, so a screen imported only in another state's branch is no
     drift for this one. A sheet or script uploaded to the canvas (`/_blob/<id>`) cannot be read: `uncompared`, said on the line;
     put the sheet under project/ as a file. A file neither revision holds cannot have
     changed, so it is no gap (support.js is supplied by the host and is in no project; /_blob/ paths and {{template}} values
     are not files); check-design-links.py's MISSING_IS_A_GAP, one line, makes each of them `uncompared` instead. A remote or
     data: reference is not a gap either (a changed one changes the artboard's own bytes). A var() read in a file it loads
     counts as used.
  3. VERDICT per card per state:
       clean   same artboard bytes at the same path, and the tokens it uses unchanged. A difference confined to the root's
               data-stories attribute (the registry row's story ids, rewritten whenever a PRD adds a story to the screen) is
               bookkeeping and reads clean, flagged `meta_only`
               A difference confined to the spelling of a component script's data-props (a page save rewrites it to the `&quot;` form,
               or spaces it: no value moves) reads clean, flagged `respelled`; a changed value is drift
       moved   same artboard bytes at a new path (a canvas or file move), tokens unchanged
       drift   the artboard changed, or a token it uses changed or was removed; the element ids that changed are
               listed (+ added, - removed, ~ changed; `<script>` is the component script, `(document)` is markup
               outside every id)
     PER-STATE GRANULARITY. One artboard file holds every state of a screen, so a verdict per file reads `drift` for
     every state when one state's branch changed. The artboard can say which state a branch belongs to with
     `data-state="<state> [<state> ...]"` on the branch's root element (on the element the canvas renders, not on a
     `<sc-if>` wrapper). When a state is pinned, a changed element whose every version sits under a `data-state` that
     does not list the pinned state is set aside (`scoped_out` in --json; the verdict reads `clean`, noted). Shared
     markup, the component `<script>` and tokens count for every state. The comparison is simple: the pinned state's branches
     (serialized whole, children in order) must be identical, and so must everything outside every branch (its position kept);
     only then is a difference under other states set aside as `clean`. A new state is such a difference: a branch whose
     state the artboard did not have at the pin is set aside, and so is a change of the component script (and of its
     data-props) that only inserts text, the new state's flag and option; the line says `a new state`. A branch that carries a
     mark naming a state the row does not list is `uncompared` if it differs. An artboard with no `data-state` mark keeps the per-file verdict
     (`granularity: file`); the state cannot be derived from the markup alone, because a variant is computed by the
     component script. When in doubt it says `drift`.
       gone    the registry at --head has no row for the UX id, or the file is missing
       unresolved   the pin is not a commit, or the registry at the pin has no such row or file
       uncompared   something it could not compare, said on the line: a var() with no token at either revision, an alias that does
               not resolve, a tokens file that is not JSON, a state the registry row does not list at the pin or at --head, a
               data-state mark naming a state the row does not list (it cannot be set aside), more files loaded than are
               followed, a `design:` value that is not `none` or a list, a file it could not read, an artboard whose bytes differ where
               the text read shows nothing (invalid UTF-8). A pinned state that is `drift` stays drift;
               `uncompared` is never `clean`
     A line for a screen whose registry row is `superseded` at --head ends `(screen superseded). Next: re-pin to the row that replaces it`.
     One more column is evidence, not verdict: `render` says whether the committed render of THIS state
     (renders/<Stem>-<state>.png) is byte-identical at the pin and at --head. All states of one screen share one
     source file, so the verdict is the file's; `render: identical` beside `drift` means the change is in markup this
     state does not show, or is not visual (an attribute), and the reader decides.
Python 3 standard library only; reads git, writes nothing. Exit 0 once it has read the revision (and for --help, which prints this to standard output), 1 when --head is not a commit, 2 for an unknown option or an option with no value.
"""
import difflib, hashlib, importlib.util, json, posixpath, re, subprocess, sys
from html.parser import HTMLParser
from pathlib import Path

sys.dont_write_bytecode = True   # importing the sibling check must leave no __pycache__ in the project
HERE = Path(__file__).resolve().parent
ROOT = Path('.').resolve()
DESIGN = 'requirements/design'
CARDS = 'progress'
SKIP_SHELVES = ('todo', 'done', 'declined', 'history')
_spec = importlib.util.spec_from_file_location('check_design_links', HERE / 'check-design-links.py')
cdl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cdl)

VOID = {'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'source', 'track', 'wbr'}
P_CLOSERS = {'address', 'article', 'aside', 'blockquote', 'div', 'dl', 'fieldset', 'footer', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
             'header', 'hr', 'main', 'nav', 'ol', 'p', 'pre', 'section', 'table', 'ul'}   # a start tag that ends an open <p>


# An open cell, row, item, term, option or ruby text that the next one ends, as the HTML rules say: {start tag: (tags it ends, tags it may not look past)}.
LI_STOPS = ('ul', 'ol', 'menu', 'section', 'article', 'aside', 'nav', 'header', 'footer', 'main', 'table', 'td', 'th', 'blockquote', 'dl', 'form', 'fieldset', 'details')
IMPLIED = {'td': (('td', 'th'), ('tr', 'table')), 'th': (('td', 'th'), ('tr', 'table')), 'tr': (('tr',), ('table',)), 'li': (('li',), LI_STOPS),
           'dt': (('dt', 'dd'), ('dl',)), 'dd': (('dt', 'dd'), ('dl',)), 'option': (('option',), ('select', 'datalist', 'optgroup')),
           'rt': (('rt', 'rp'), ('ruby',)), 'rp': (('rt', 'rp'), ('ruby',))}


def implied_end(tag, open_tags):
    """The open tag a start tag `tag` ends by the HTML rules, or None; `open_tags` is the names of the open elements, innermost last."""
    if tag not in IMPLIED:
        return None
    ends, stops = IMPLIED[tag]
    for t in reversed(open_tags):
        if t in ends:
            return t
        if t in stops:
            return None
    return None


def git(*args, check=False):
    r = subprocess.run(['git', '-C', str(ROOT), '-c', 'core.quotePath=false', '-c', 'log.showSignature=false', *args], capture_output=True)
    if check and r.returncode:
        raise RuntimeError(r.stderr.decode())
    return r.returncode, r.stdout


def rev(r):
    rc, out = git('rev-parse', '--verify', '--quiet', f'{r}^{{commit}}')
    return out.decode().strip() if rc == 0 else None


def blob_id(r, path):
    rc, out = git('rev-parse', '--verify', '--quiet', f'{r}:{path}')
    return out.decode().strip() if rc == 0 else None


def show(r, path):
    rc, out = git('show', f'{r}:{path}')
    return out if rc == 0 else None


def tree_paths(r, under):
    """Every path under `under` at revision r, names unquoted (-z): a non-ASCII name is not read through git's quoting."""
    rc, out = git('ls-tree', '-r', '--name-only', '-z', r, '--', under)
    return [p for p in out.decode('utf-8', 'replace').split('\0') if p]


_reg_cache = {}


def registry_at(r):
    """{ux: row} from every requirements/design/*/CANVAS.md at revision r."""
    if r in _reg_cache:
        return _reg_cache[r]
    rows = {}
    for p in tree_paths(r, DESIGN):
        if p.endswith('/' + cdl.REGISTRY_NAME) and Path(p).parent.parent.as_posix() == DESIGN:
            text = show(r, p).decode('utf-8', 'replace')
            rr, _ = cdl.parse_registry(text, p, Path(p).parent)
            for row in rr:
                rows.setdefault(row['ux'], row)
    _reg_cache[r] = rows
    return rows


def artboard_path(row):
    return (row['canvas'] / cdl.PROJECT_SUBDIR / row['file']).as_posix()


# ---- element signatures: one per id, own markup and own text only (a nested id owns its own).
# An element carrying data-state="a b" (and no id) owns its own signature under a synthetic key; every owner records the
# state scope it sits under (None = shared by all states). A nested owner inherits the scope of its parent.
def _states(v):
    return frozenset(x for x in re.split(r'[\s,]+', v or '') if x)


class Sig(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.owner = ['(document)']
        self.scope = [None]
        self.sigs = {'(document)': []}
        self.scopes = {'(document)': None}
        self.stack = []          # (tag, pushed_owner)
        self.seen = {}

    def _name(self, i):
        n = self.seen.get(i, 0) + 1
        self.seen[i] = n
        return i if n == 1 else f'{i}#{n}'

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in P_CLOSERS and self.stack and self.stack[-1][0] == 'p':
            self.handle_endtag('p')
        end = implied_end(tag, [t for t, _ in self.stack])
        if end:
            self.handle_endtag(end)
        text = '<%s %s>' % (tag, ' '.join(f'{k}={v}' for k, v in sorted(attrs, key=lambda kv: (kv[0], kv[1] or ''))))
        pushed, sc = None, self.scope[-1]
        if a.get('data-state'):
            sc = _states(a['data-state'])
        if tag == 'script' and 'text/x-dc' in (a.get('type') or ''):
            pushed, sc = '<script>', None
        elif a.get('id'):
            pushed = self._name(a['id'])
        elif a.get('data-state'):
            pushed = self._name('(state %s)' % ','.join(sorted(sc)))
        if pushed:
            self.sigs.setdefault(pushed, [])
            self.scopes.setdefault(pushed, sc)
            self.owner.append(pushed)      # an element with an id owns its own open tag
            self.scope.append(sc)
        self.sigs[self.owner[-1]].append(text)
        if tag not in VOID:
            self.stack.append((tag, pushed))
        elif pushed:
            self.owner.pop()
            self.scope.pop()

    def handle_endtag(self, tag):
        while self.stack:
            t, pushed = self.stack.pop()
            if pushed:
                self.owner.pop()
                self.scope.pop()
            if t == tag:
                break

    def handle_data(self, data):
        d = ' '.join(data.split())
        if d:
            self.sigs[self.owner[-1]].append(d)


def element_sigs(html):
    """{key: (sha1, scope)} - scope is a frozenset of states or None."""
    p = Sig()
    p.feed(html)
    p.close()
    return {k: (hashlib.sha1('\n'.join(v).encode()).hexdigest(), p.scopes.get(k)) for k, v in p.sigs.items()
            if v or k != '(document)'}


def changed_ids(old_html, new_html):
    """[+id, -id, ~id]: the ids added, removed or changed between two artboards, for the line that names them."""
    a, b = element_sigs(old_html), element_sigs(new_html)
    return [f'-{i}' for i in a if i not in b] + [f'+{i}' for i in b if i not in a] + [f'~{i}' for i in a if i in b and a[i][0] != b[i][0]]


# ---- the artboard as a tree, and its projections for one pinned state
class Node:
    def __init__(self, tag, attrs):
        self.tag, self.attrs, self.kids = tag, tuple(sorted((k, v or '') for k, v in attrs)), []

    def get(self, name):
        return dict(self.attrs).get(name)


class Tree(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node('#root', [])
        self.stack = [self.root]

    def handle_starttag(self, tag, attrs):
        if tag in P_CLOSERS and self.stack[-1].tag == 'p':
            self.stack.pop()
        end = implied_end(tag, [n.tag for n in self.stack[1:]])
        if end:
            self.handle_endtag(end)
        n = Node(tag, attrs)
        self.stack[-1].kids.append(n)
        if tag not in VOID:
            self.stack.append(n)

    def handle_startendtag(self, tag, attrs):
        self.stack[-1].kids.append(Node(tag, attrs))

    def handle_endtag(self, tag):
        for i in range(len(self.stack) - 1, 0, -1):
            if self.stack[i].tag == tag:
                del self.stack[i:]
                return

    def handle_data(self, data):
        d = data if self.stack[-1].tag in ('script', 'style') else ' '.join(data.split())
        if d:
            self.stack[-1].kids.append(d)


def tree_of(html):
    t = Tree()
    t.feed(html)
    t.close()
    return t.root


def ser(n):
    if isinstance(n, str):
        return n
    return '<%s%s>%s</%s>' % (n.tag, ''.join(f' {k}={v}' for k, v in n.attrs), ''.join(ser(c) for c in n.kids), n.tag)


def _global_in(n, out):
    for c in n.kids:
        if not isinstance(c, str):
            if c.tag in ('style', 'link', 'script'):
                out.append(ser(c))
            _global_in(c, out)


SCRIPT_MARK = '\x00component-script\x00'


def project(root, state, known):
    """The artboard as lists for one pinned state: `outside` (everything outside every data-state branch, in order, a placeholder
    where the pinned branch sits, and the style, link and script elements inside other branches, which are global), `pinned`
    (the whole branches that list the state), `unknown` (branches naming a state the row does not list), `others`, and `names`
    (every state any branch names). An other state's branch leaves no placeholder: a state added or removed is not a change of
    the pinned one. The component script is kept whole, marked, so a check can tell an insertion from a change."""
    pinned, unknown, others, glob, names_all = [], [], [], [], set()

    def walk(n, out):
        for c in n.kids:
            if isinstance(c, str):
                out.append(c)
                continue
            ds = c.get('data-state')
            kids = [k for k in c.kids if not (isinstance(k, str) and not k.strip())]
            if not ds and kids and all(not isinstance(k, str) and k.get('data-state') and state not in _states(k.get('data-state')) for k in kids):
                # a wrapper (an <sc-if>) holding only other states' branches is part of them: adding a state adds one
                for k in kids:
                    names_all.update(_states(k.get('data-state')))
                bad = any(x not in known for k in kids for x in _states(k.get('data-state')))
                (unknown if bad else others).append(ser(c))
                _global_in(c, glob)
            elif ds:
                names = _states(ds)
                names_all.update(names)
                if state in names:
                    out.append('<PINNED/>')
                    pinned.append(ser(c))
                else:
                    bad = any(x not in known for x in names)
                    (unknown if bad else others).append(ser(c))
                    if c.tag in ('style', 'link', 'script'):
                        glob.append(ser(c))
                    _global_in(c, glob)
            elif c.tag == 'script' and 'text/x-dc' in (c.get('type') or ''):
                out.append(SCRIPT_MARK + ser(c))
            else:
                out.append('<%s%s>' % (c.tag, ''.join(f' {k}={v}' for k, v in c.attrs)))
                walk(c, out)
                out.append('</%s>' % c.tag)

    out = []
    walk(root, out)
    return {'outside': out + glob, 'pinned': pinned, 'unknown': unknown, 'others': others, 'names': names_all}


def insert_only(a, b):
    """True when b is a with text inserted and nothing removed or changed."""
    if len(a) + len(b) > 400000:
        return False
    return all(op[0] in ('equal', 'insert') for op in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes())


def outside_same(a, b, grew):
    """The markup outside every branch is the same; with `grew` (a state was added) the component script may also differ by
    insertions alone (its renderVals() flag and the option in its data-props)."""
    if a == b:
        return True
    if not grew or len(a) != len(b):
        return False
    return all(x == y or (x.startswith(SCRIPT_MARK) and y.startswith(SCRIPT_MARK) and insert_only(x, y)) for x, y in zip(a, b))


def qser(n):
    """HTML for a node, attributes quoted: what the reference reader expects."""
    if isinstance(n, str):
        return n
    attrs = ''.join(f' {k}="{v.replace(chr(34), "&quot;")}"' for k, v in n.attrs)
    return f'<{n.tag}{attrs}>' + ('' if n.tag in VOID else ''.join(qser(c) for c in n.kids) + f'</{n.tag}>')


def _globals(n):
    for c in n.kids:
        if not isinstance(c, str):
            if c.tag in ('style', 'link', 'script'):
                yield c
            else:
                yield from _globals(c)


def view_html(n, state, known):
    """The artboard as markup showing one state: the branches that list it and everything outside every branch; another state's
    branch is left out, but for the style, link and script elements in it, which are global. For the closure and the tokens a state
    uses (a screen imported only in another state's branch is not one this state loads)."""
    out = []
    for c in n.kids:
        if isinstance(c, str):
            out.append(c)
            continue
        ds = c.get('data-state')
        if ds and state not in _states(ds) and all(x in known for x in _states(ds)):
            out += [qser(g) for g in _globals(c)] if c.tag not in ('style', 'link', 'script') else [qser(c)]
            continue
        attrs = ''.join(f' {k}="{v.replace(chr(34), "&quot;")}"' for k, v in c.attrs)
        out.append(f'<{c.tag}{attrs}>')
        if c.tag not in VOID:
            out.append(view_html(c, state, known))
            out.append(f'</{c.tag}>')
    return ''.join(out)


def has_marks(n):
    return any(not isinstance(c, str) and (c.get('data-state') or has_marks(c)) for c in n.kids)


def refs_check(old_html, new_html, full, head, path_p, path_h):
    """-> ([files the artboard loads whose bytes differ between the revisions], [what could not be compared], [texts of the sheets and
    artboards it loads]). The closure is cdl.closure, the one list shared with the gate and the approvals."""
    fp, tp, wp = cdl.closure(lambda p: show(full, p), posixpath.dirname(path_p), old_html, top=cdl.project_top(path_p))
    fh, th, wh = cdl.closure(lambda p: show(head, p), posixpath.dirname(path_h), new_html, top=cdl.project_top(path_h))
    changed, missing = cdl.closure_diff(fp, fh)
    why = sorted(set(wp + wh)) + ([f'{k} is in neither revision' for k in missing] if cdl.MISSING_IS_A_GAP else [])
    return changed, why, list(tp.values()) + list(th.values())


def cards(paths):
    if paths:
        return [Path(p).resolve() for p in paths]
    out = []
    if (ROOT / CARDS).is_dir():
        for shelf in sorted((ROOT / CARDS).iterdir()):
            if shelf.is_dir() and shelf.name not in SKIP_SHELVES:
                out += sorted(shelf.glob('*.md'))
        sub = ROOT / CARDS / 'subtasks'
        for parent in sorted(d for d in sub.iterdir() if d.is_dir()) if sub.is_dir() else ():
            for shelf in sorted(d for d in parent.iterdir() if d.is_dir() and d.name not in SKIP_SHELVES):
                out += sorted(shelf.glob('*.md'))
    return out


def card_id(card):
    m = re.search(r'^id:\s*(\S+)', cdl.read(card), re.M)
    if m and re.match(r'^[A-Za-z0-9]+(-[A-Za-z0-9]+)*-\d+(-s\d+)?$', m.group(1)):    # a slice's id carries its -s<n>
        return m.group(1)
    m = re.match(r'(.+?-\d+(?:-s\d+)?)(?:-|\.md$)', card.name)
    return m.group(1) if m else card.stem


def check(card_id, ux, state, pin, head):
    base = {'card': card_id, 'ux': ux, 'state': state, 'pin': pin}
    if not pin:
        return {**base, 'verdict': 'unresolved', 'why': 'no @<commit> on a card past todo/'}
    full = rev(pin)
    if not full:
        return {**base, 'verdict': 'unresolved', 'why': f'{pin} is not a commit. Next: `git fetch --unshallow` if this clone is shallow, else write the sha of a commit this repository has'}
    row_p = registry_at(full).get(ux)
    if not row_p:
        return {**base, 'verdict': 'unresolved', 'why': f'no registry row {ux} at {pin}'}
    path_p = artboard_path(row_p)
    old = show(full, path_p)
    if old is None:
        return {**base, 'verdict': 'unresolved', 'why': f'{path_p} is not in {pin}'}
    row_h = registry_at(head).get(ux)
    if not row_h:
        return {**base, 'verdict': 'gone', 'why': f'no registry row {ux} at HEAD', 'path_pin': path_p}
    path_h = artboard_path(row_h)
    new = show(head, path_h)
    if new is None:
        return {**base, 'verdict': 'gone', 'why': f'{path_h} is not in HEAD', 'path_pin': path_p}
    old_html, new_html = old.decode('utf-8', 'replace'), new.decode('utf-8', 'replace')
    known = row_p['states'] | row_h['states']
    tp, th = tree_of(old_html), tree_of(new_html)
    scoped = has_marks(tp) or has_marks(th)
    # a state of a marked artboard loads what its own markup loads: another state's branch is not read for files or tokens
    vo, vn = (view_html(tp, state, known), view_html(th, state, known)) if state and scoped else (old_html, new_html)
    refs, why, sheet_texts = refs_check(vo, vn, full, head, path_p, path_h)
    toks, twhy = cdl.tokens_check(ROOT, vo, vn, full, head, sheet_texts)
    why = why + twhy
    same_bytes = blob_id(full, path_p) == blob_id(head, path_h)
    meta_only = spelled = False
    if not same_bytes and cdl.plain(old_html) == cdl.plain(new_html):
        if cdl.META_B.sub(b'', old) == cdl.META_B.sub(b'', new):
            same_bytes, meta_only = True, True  # only data-stories differs: registry bookkeeping, not the design
        elif cdl.valid_utf8(old, new):
            same_bytes, spelled = True, True    # only the spelling of data-props differs: a page save re-serialised it, no value moved
        else:
            same_bytes = True
            why.append('the bytes differ where the text read does not show it (invalid UTF-8). Next: open the artboard in the design tool and save it, or re-pin after a human has looked')
    ids_all = [] if same_bytes else changed_ids(old_html, new_html)
    drift_art, aside, added = False, [], []
    if not same_bytes:
        if not (state and scoped):
            drift_art = True
        else:
            P, H = project(tp, state, known), project(th, state, known)
            added = sorted(H['names'] - P['names'])
            if not outside_same(P['outside'], H['outside'], bool(added)) or P['pinned'] != H['pinned']:
                drift_art = True
            elif P['unknown'] != H['unknown']:
                why.append('a branch under a data-state naming no state of the row (' + ', '.join(ids_all[:4]) + ') differs and cannot be set aside')
            elif P['others'] != H['others']:
                aside = ids_all
            else:
                drift_art = True       # the bytes differ but no element does: a comment, a doctype, whitespace
    stem = Path(row_p['file']).name.replace('.dc.html', '')
    rp = f"{row_p['canvas'].as_posix()}/renders/{stem}-{state}.png" if state else None
    rh = f"{row_h['canvas'].as_posix()}/renders/{Path(row_h['file']).name.replace('.dc.html', '')}-{state}.png" if state else None
    if rp and blob_id(full, rp) and blob_id(head, rh):
        render = 'identical' if blob_id(full, rp) == blob_id(head, rh) else 'changed'
    else:
        render = 'n/a'
    if state and state not in row_p['states']:
        why.append(f'state {state} is not in the registry row at the pin')
    if state and state not in row_h['states']:
        why.append(f'state {state} is not in the registry row at HEAD')
    if drift_art or toks or refs:
        verdict = 'drift'
    elif why:
        verdict = 'uncompared'
    else:
        verdict = 'clean' if path_p == path_h else 'moved'
    commits = []
    if verdict == 'drift':
        rc, out = git('log', '--follow', '--format=%h %s', f'{full}..{head}', '--', path_h)
        commits = [l[:90] for l in out.decode().splitlines()]
    res = {**base, **({'superseded': True} if row_h.get('superseded') else {}), 'meta_only': meta_only, 'respelled': spelled, 'commits': commits, 'verdict': verdict, 'path_pin': path_p, 'path_head': path_h,
           'ids': ids_all if drift_art else [], 'scoped_out': aside, 'granularity': 'state' if scoped else 'file', 'new_states': added if aside else [], 'tokens': toks, 'refs': refs, 'render': render,
           'uncompared': why}
    if verdict == 'uncompared':
        res['why'] = '; '.join(why)
    return res


def main(argv):
    global ROOT, DESIGN, CARDS
    head_arg, as_json, paths, i = 'HEAD', False, [], 1
    if any(a in ('-h', '--help') for a in argv[1:]):   # a usage request always succeeds, in any position (issue-creation.md § 3)
        print(__doc__)
        return 0
    while i < len(argv):
        a = argv[i]
        if a in ('--head', '--root', '--design', '--cards') and i + 1 >= len(argv):
            print(f'pin-drift: {a} requires a value.', file=sys.stderr)
            return 2
        if a == '--head':
            head_arg = argv[i + 1]; i += 1
        elif a == '--json':
            as_json = True
        elif a in ('--root', '--design', '--cards'):
            v = argv[i + 1]; i += 1
            if a == '--root':
                ROOT = Path(v).resolve()
            elif a == '--design':
                DESIGN = v.strip('/')
            else:
                CARDS = v
        elif a.startswith('--'):
            print(f'pin-drift: unknown option: {a}', file=sys.stderr)
            print(__doc__, file=sys.stderr)
            return 2
        else:
            paths.append(a)
        i += 1
    cdl.DESIGN_REL = DESIGN
    head = rev(head_arg)
    if not head:
        sys.exit(f'pin-drift: {head_arg} is not a commit')
    results, skipped = [], []
    for card in cards(paths):
        cid = card_id(card)
        try:
            dv = cdl.design_value(cdl.read(card))
        except OSError as e:
            results.append({'card': cid, 'ux': 'card', 'state': None, 'pin': None, 'verdict': 'uncompared', 'why': f'could not read: {e}'})
            continue
        if dv['kind'] in ('absent', 'none'):
            skipped.append(f'{cid} (design: {dv["kind"]})')
            continue
        if dv['kind'] == 'bad':
            results.append({'card': cid, 'ux': 'design:', 'state': None, 'pin': None, 'verdict': 'uncompared',
                            'why': f'`{dv["raw"] or "empty"}` is not none or [UX-NNN#state@<commit>, ...]'})
            continue
        for ux, st, pin in dv['items']:
            if not pin and card.parent.name == 'blocked':     # parked from todo/, never pinned: it is pinned when it leaves blocked/
                skipped.append(f'{cid} ({ux}: parked in blocked/, not pinned)')
                continue
            try:
                results.append(check(cid, ux, st, pin, head))
            except Exception as e:   # one bad file costs one line, not the report
                results.append({'card': cid, 'ux': ux, 'state': st, 'pin': pin, 'verdict': 'uncompared',
                                'why': f'could not compare: {type(e).__name__}: {str(e)[:100]}'})
    if as_json:
        for r in results:
            print(json.dumps(r, sort_keys=True))
        return 0
    print(f'pin-drift against {head_arg} ({head[:7]})')
    for r in results:
        loc = r.get('path_head') or r.get('path_pin') or ''
        extra = ''
        if r['verdict'] == 'drift':
            none = '(none: tokens only)' if r['tokens'] and not r['refs'] else '(none: a file the artboard loads)' if r['refs'] else '(none: markup outside every id, such as a comment, a doctype, whitespace or element order)'
            extra = (' [per-file: no data-state marks]' if r.get('granularity') == 'file' and r.get('state') else '') + ' ids: ' + (' '.join(r['ids'][:10]) + (f' (+{len(r["ids"]) - 10} more)' if len(r['ids']) > 10 else '') if r['ids'] else none)
            if r['tokens']:
                extra += ' tokens: ' + ' '.join(r['tokens'])
            if r.get('refs'):
                extra += ' files: ' + ' '.join(r['refs'])
            if r.get('commits'):
                extra += ' | since the pin: ' + ' / '.join(c.split(' ', 1)[0] for c in r['commits'])
        elif r['verdict'] == 'clean' and r.get('scoped_out'):
            extra = f" (changed only under other states: {' '.join(r['scoped_out'][:6])})" + (f" - a new state: {' '.join(r['new_states'])}" if r.get('new_states') else '')
        elif r['verdict'] == 'clean' and r.get('meta_only'):
            extra = ' (only data-stories differs: registry bookkeeping)'
        elif r['verdict'] == 'clean' and r.get('respelled'):
            extra = ' (only the spelling of data-props differs: a page save re-serialised it, no value moved)'
        elif r['verdict'] == 'moved':
            extra = f" {r['path_pin']} -> {r['path_head']}"
        elif r.get('why'):
            extra = ' ' + r['why']
        print(f"{r['card']:9} {r['ux']}#{r.get('state') or '*'}@{(r['pin'] or '-')[:7]:8} {r['verdict']:10}" + (f" render:{r['render']}" if 'render' in r else '') + (f' {Path(loc).name}' if loc and r['verdict'] in ('clean', 'drift') else '') + extra + (' (screen superseded). Next: re-pin to the row that replaces it' if r.get('superseded') else ''))
    counts = {}
    for r in results:
        counts[r['verdict']] = counts.get(r['verdict'], 0) + 1
    print('pin-drift: ' + (', '.join(f'{v} {n}' for v, n in sorted(counts.items())) or 'no pinned states') +
          (f'; not pinned: {", ".join(skipped)}' if skipped else ''))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
