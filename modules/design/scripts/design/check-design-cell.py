#!/usr/bin/env python3
# KIT-CLASS: KIT — design tool: judge the design rows of a QA verdict against the trunk's record.
"""check-design-cell.py -- is a design cell of a QA verdict well formed, does the trunk hold what it points at, and has every UI AC a row?

usage: check-design-cell.py REPO TRUNK CARD-ID AC-ID CELL       judge one PASS row of kind `design`
       check-design-cell.py --rows REPO TRUNK CARD-ID           judge that every (UI) AC has its design row

  REPO     the git repository;  TRUNK  the trunk commit (the card and the evidence images are read there, never from a branch or the
           working tree: both are committed to the trunk before landing)
  CARD-ID  the card whose verdict this is, a card or a slice (read at TRUNK, under progress/);  AC-ID  the row;  CELL  its pointer cell

A cell is one entry per pinned state, then the images:

  UX-NNN#state@<pin>: identical (image); dev/evidence/<CARD-ID>/UX-NNN-state-pin.png, dev/evidence/<CARD-ID>/UX-NNN-state-build.png

and is refused (exit 1, the reasons printed) unless, for every entry:
  * the verdict is `identical (image)` or `identical (structure)`, the word saying which comparison was made (the image comparison of
    the pin PNG with the build PNG, or the structural read of the pinned screen file against the source); a bare `identical` names
    neither and is refused, and `identical (structure)` is refused unless the pin's canvas is a wireframe canvas in effect at the pin
    (its Mode line and the register's ruling, as check-design-links.py reads them). The check runs on PASS rows, and a PASS row names no difference (a `diffs: <element ids>` entry is a
    FAIL_AC row);
  * <pin> resolves to a commit, and the card at TRUNK carries `UX-NNN#state@<pin>` in its `design:` key;
  * the cell names the entry's pin and build images, under dev/evidence/<CARD-ID>/, and TRUNK holds both, each a PNG (the signature
    and an IHDR with a size), the build image not the pin image;
  * the pin image is, byte for byte, the render the pin commit holds for THAT screen and state
    (the row's canvas, renders/<Screen>-state.png): a row with no image is not a PASS.
--rows: for every AC of the card tagged (UI) or citing [design: UX-NNN#state], the verdict table has a row of evidence kind `design`
whose one pointer cell (the fourth) holds one `UX-NNN#state@<pin>` entry per state the AC cites (any entry when it cites none), a further cell being read by nothing; and every `design:` entry
of the card has such an entry in some design row, whatever its ACs say (a card pinned to a screen cannot land without the proof), and
every pin is a commit TRUNK holds: the pin image is the render the pin commit holds, and a commit only a local branch has is no proof a landing can reproduce.
Exit 0 and a `design-cell: ok` or `design-rows: ok` line when the answer is yes; 1 when the record is wrong; 2 when it cannot answer
(the card is not at TRUNK, a bad revision). A caller reads no line as no answer: a check that cannot run is a refusal, never a pass.
Python 3 standard library only; reads git, writes nothing.
"""
import importlib.util, re, subprocess, sys
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location('check_design_links', HERE / 'check-design-links.py')
cdl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cdl)

ANCHOR = re.compile(r'(UX-\d+)#([A-Za-z0-9_-]+)@([0-9a-fA-F]{7,40}):')
COMPARISON = re.compile(r'identical(?:\s*\((image|structure)\))?')
IMAGE = re.compile(r'dev/evidence/[^\s,;]+?\.png')
PNG_SIGNATURE = b'\x89PNG\r\n\x1a\n'
# A pointer a row may end with, for the QA gate's own check: `path:line` or `path:a-b`, then its quotes. The gate reads it; these
# checks read the row without it, so a quote or a path in it can be neither an entry nor an image of the design cell.
POINTER = re.compile(r'[^\s`"(),;]+:\d+(?:-\d+)?(?:\s*"(?:[^"\\]|\\.)*")*')


def git(repo, *args):
    r = subprocess.run(['git', '-C', repo, '-c', 'core.quotePath=false', *args], capture_output=True)
    return r.returncode, r.stdout


def commit_of(repo, rev):
    rc, out = git(repo, 'rev-parse', '--verify', '--quiet', f'{rev}^{{commit}}')
    return out.decode().strip() if rc == 0 else None


def blob_at(repo, rev, path):
    rc, out = git(repo, 'rev-parse', '--verify', '--quiet', f'{rev}:{path}')
    return out.decode().strip() if rc == 0 else None


def bytes_at(repo, rev, path):
    rc, out = git(repo, 'show', f'{rev}:{path}')
    return out if rc == 0 else None


def png_problem(data):
    """None when data is a PNG (the signature, then an IHDR chunk with a width and a height), else what is wrong."""
    if data is None:
        return 'is not there'
    if len(data) < 33 or data[:8] != PNG_SIGNATURE or data[12:16] != b'IHDR':
        return f'is not a PNG ({len(data)} bytes)'
    if int.from_bytes(data[16:20], 'big') == 0 or int.from_bytes(data[20:24], 'big') == 0:
        return 'is a PNG with no size'
    return None


def text_of(data):
    """git's bytes as text, each line end a line feed, as the link check's read() gives a file: a CRLF card has its frontmatter here too."""
    return (data or b'').decode('utf-8', 'replace').replace('\r\n', '\n').replace('\r', '\n')


def card_text(repo, trunk, card_id):
    """The card, or the slice, named by card_id at trunk: progress/<shelf>/<file> or progress/subtasks/<parent>/<shelf>/<file>."""
    rc, out = git(repo, 'ls-tree', '-r', '--name-only', '-z', trunk, '--', 'progress')
    for p in out.decode('utf-8', 'replace').split('\0'):
        parts = p.split('/')
        if not (parts[0] == 'progress' and parts[-1].startswith(card_id + '-') and parts[-1].endswith('.md')):
            continue
        if len(parts) == 3 and parts[1] != 'history' or len(parts) == 5 and parts[1] == 'subtasks':
            rc, body = git(repo, 'show', f'{trunk}:{p}')
            if rc == 0:
                return text_of(body)
    return None


def split_cells(ln):
    cells = re.split(r'(?<!\\)\|', ln.strip())
    if cells and not cells[0].strip():
        cells = cells[1:]
    if cells and not cells[-1].strip():
        cells = cells[:-1]
    return [c.strip().replace('\\|', '|') for c in cells]


def tool_output_blanked(text):
    """The lines of text, with each `|` line of the QA Verdict section that is indented by one to three spaces left empty when it stands in a
    fence that opens and closes in the section and holds no `|` in column 1: tool output, not a row. None is from a tag, a number, an empty
    bullet or a line indented less than it right below a table on, where the cut's fences are not the page's (the core's rule, kit_qa_verdict_rows).
    A `## ` line in such a fence, or in a comment, that closes ends no section: it is left empty, and so is what follows it there."""
    lines, digit, on, live, held, table, lost, skip = text.split('\n'), {}, False, False, [], 0, False, None
    indent = lambda s: len(s) - len(s.lstrip(' \t>'))
    digit.update((n, 'c') for n in cdl.cut_comments(text, digit)[1])
    for n, ln in enumerate(lines, 1):
        d = digit.get(n)
        if d not in (3, 6, 7):
            if not ln.strip(' \t\r>'):
                table = 0
            elif table and (re.match(r'[ \t>]*([0-9<]|[-*+][ \t\r]*$)', ln) or (indent(ln) + 1 < table and not re.match(r'[ \t>]*[-*+][ \t]', ln))):
                lost = True
            elif re.fullmatch(r'[-|:> \t\r\v\f]*[|:][-|:> \t\r\v\f]*', ln):
                table = indent(ln.replace('\t', '    ')) + 1
        if re.match(r'^## QA Verdict\s*$', ln):
            on = True
            continue
        if d != skip:
            skip = None
        if on and skip is None and ln.startswith('## '):
            end = next((digit.get(m) for m in range(n + 1, len(lines) + (lines[-1] != '')) if digit.get(m) != d), d)
            if lost or not (d == 7 and end == 6 or d == 'c' != end):
                break
            skip = d
        if not on:
            continue
        if skip:
            lines[n - 1] = ''
        if d == 3:
            live, held = not lost, []
        elif d == 7:
            live = live and not ln.startswith('|')
            held += [n] if re.match(r' {1,3}\|', ln) else []
        else:
            for m in held if d == 6 and live else []:
                lines[m - 1] = ''
            live = False
    return lines


def verdict_rows(text):
    """[[cell, ...]] of the data rows of the card's `## QA Verdict` table."""
    # The rows lib/qa-gate.sh kit_qa_verdict_rows reads, by its rule: a `|` line indented by up to three spaces, and in a table a line
    # with a `|` it does not open with. A blank line, another block's start and a fence end the table. tool_output_blanked says which
    # indented lines a fence keeps from being rows; one in column 1 is read in a fence too, and starts a table there.
    out, on, table, fence = [], False, False, None
    for ln in tool_output_blanked(text):
        if re.match(r'^## QA Verdict\s*$', ln):
            on, table, fence = True, False, None
            continue
        if on and ln.startswith('## '):
            break
        bare = ln.replace('\\|', 'x')
        row = bool(re.match(r' {0,3}\|', ln))
        m = re.match(r' {0,3}(`{3,}|~{3,})(.*)$', ln)
        was = fence
        if fence:
            fence = None if m and m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence) and not m.group(2).strip() else fence
        elif m and not (m.group(1)[0] == '`' and '`' in m.group(2)):
            fence = m.group(1)
        if fence != was:
            table = False
        elif row or not fence and re.match(r' {0,3}:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)+\|?\s*$', bare):
            table = True
        elif not ln.strip() or re.match(r'    | {0,3}(\t|#+[ \t]|>|[-*+][ \t]|[0-9]+[.)][ \t])', ln) or cdl.HR.match(ln) or cdl.html_block(ln.lstrip(' '), True):
            table = False
        if on and (row or (table and '|' in bare)):
            cells = split_cells(ln)
            if cells and cells[0].lower() != 'ac id' and not all(re.fullmatch(r'(:?-+:?)?', c) for c in cells):
                out.append(cells)
    return out


def registry_at(repo, rev):
    """{UX id: row} from every requirements/design/*/CANVAS.md at rev."""
    rc, out = git(repo, 'ls-tree', '-r', '--name-only', '-z', rev, '--', cdl.DESIGN_REL)
    rows = {}
    for p in out.decode('utf-8', 'replace').split('\0'):
        if p.endswith('/' + cdl.REGISTRY_NAME) and Path(p).parent.parent.as_posix() == cdl.DESIGN_REL:
            body = bytes_at(repo, rev, p)
            rr, _ = cdl.parse_registry(text_of(body), p, Path(p).parent)
            for row in rr:
                rows.setdefault(row['ux'], row)
    return rows


def wireframe_problem(repo, rev, ux):
    """Why the canvas of UX at rev is not a wireframe canvas in effect (the link check's own reading of its Mode line and the register), else None."""
    row = registry_at(repo, rev).get(ux)
    if row is None:
        return f'the registry at the pin has no row {ux}'
    if row['mode'] != 'wireframe':
        return 'its CANVAS.md has no Mode line wireframe'
    body = bytes_at(repo, rev, f'{Path(cdl.DESIGN_REL).parent.as_posix()}/DECISIONS.md')
    register = None if body is None else cdl.register_from_text(text_of(body))
    return cdl.mode_problem(register, Path(cdl.DESIGN_REL).parent.as_posix(), row['mode_waivers'])


def without_pointers(cell):
    """The design cell as the QA gate hands it over (backticks gone) with any `path:line "quote"` pointer taken out: what the design checks judge."""
    return re.sub(r'(?:;\s*)+;', ';', re.sub(r'\s+', ' ', POINTER.sub(' ', cell.replace('`', '')))).strip(' ;,')


def judge_cell(repo, trunk, card_id, ac, cell, text):
    cell = without_pointers(cell)
    dv = cdl.design_value(text)
    why = []
    anchors = list(ANCHOR.finditer(cell))
    if not anchors:
        why.append('the design cell holds no `UX-NNN#state@<pin>: identical (image)` entry')
    images = IMAGE.findall(cell)
    for n, m in enumerate(anchors):
        ux, state, pin = m.group(1), m.group(2), m.group(3).lower()
        end = anchors[n + 1].start() if n + 1 < len(anchors) else len(cell)
        verdict = re.split(r'dev/evidence/', cell[m.end():end])[0].strip().rstrip(';,').strip()
        tag = f'{ux}#{state}@{pin[:7]}'
        said = COMPARISON.fullmatch(verdict)
        if not said:
            what = 'names differences' if verdict.startswith('diffs:') else f'reads `{verdict[:40]}`'
            why.append(f'{tag} {what}: a PASS row says `identical (image)` or `identical (structure)`; differences make the row FAIL_AC')
        elif not said.group(1):
            why.append(f'{tag}: `identical` names no comparison: write `identical (image)` or `identical (structure)`')
        full = commit_of(repo, pin)
        if not full:
            why.append(f'{tag}: the pin is not a commit of this repository')
        elif said and said.group(1) == 'structure':
            problem = wireframe_problem(repo, full, ux)
            if problem:
                why.append(f'{tag}: identical (structure) is for a pin to a wireframe canvas in effect at the pin; this canvas is not ({problem}), '
                           f'so compare the images (identical (image)) or write diffs: or ask')
        if not any(i[0] == ux and i[1] == state and i[2] and (i[2].startswith(pin) or pin.startswith(i[2])) for i in dv['items']):
            why.append(f'{tag}: the card carries no such entry in its design: key')
        pin_png = f'dev/evidence/{card_id}/{ux}-{state}-pin.png'
        build_png = f'dev/evidence/{card_id}/{ux}-{state}-build.png'
        blobs = {}
        for want in (pin_png, build_png):
            if want not in images:
                why.append(f'{tag}: the cell does not name {want}')
                continue
            data = bytes_at(repo, trunk, want)
            if data is None:
                why.append(f'{tag}: {want} is not committed on the trunk ({trunk[:7]}): commit the evidence there first (register-commit.sh)')
                continue
            bad = png_problem(data)
            if bad:
                why.append(f'{tag}: {want} {bad}')
            blobs[want] = blob_at(repo, trunk, want)
        if pin_png in blobs and build_png in blobs and blobs[pin_png] == blobs[build_png]:
            why.append(f'{tag}: the build image is the pin image, byte for byte: it shows nothing of the build')
        if full and pin_png in blobs:
            row = registry_at(repo, full).get(ux)
            if row is None:
                why.append(f'{tag}: the registry at the pin has no row {ux}')
            else:
                stem = Path(row['file']).name.replace('.dc.html', '')
                render = f"{row['canvas'].as_posix()}/renders/{stem}-{state}.png"
                held = blob_at(repo, full, render)
                if held is None:
                    why.append(f'{tag}: the pin commit holds no render {render}; a row with no image is not a PASS. Re-pin the card\'s entry to the commit that holds the render (the PM, on the trunk: the one allowed re-target)')
                elif blobs[pin_png] != held:
                    why.append(f'{tag}: {pin_png} is not the render {render} that the pin commit holds')
    return why


def pin_reach(repo, trunk, text):
    """[reason] for each pinned state of the card whose pin is on no commit the trunk holds: a commit only a local branch has, or one this
    clone cannot see. The design cell's pin image is read from the pin commit, so QA and the landing need the trunk to hold it."""
    out = []
    for ux, state, pin in cdl.design_value(text)['items']:
        if not (state and pin):
            continue
        full = commit_of(repo, pin)
        tag = f'{ux}#{state}@{pin[:7]}'
        if not full:
            if len(git(repo, 'rev-parse', f'--disambiguate={pin}')[1].split()) > 1:
                out.append(f'{tag}: the pin is on no commit the trunk holds ({trunk[:7]}): the short sha {pin} is ambiguous in this repository (write more of it)')
            else:
                out.append(f'{tag}: the pin is on no commit the trunk holds ({trunk[:7]}): it is not a commit of this repository (a shallow clone cannot see an older one: `git fetch --unshallow`)')
        elif git(repo, 'merge-base', '--is-ancestor', full, trunk)[0] != 0:
            if git(repo, 'rev-parse', '--is-shallow-repository')[1].strip() == b'true':
                why_ = "the history that would join it to the trunk is cut off (this clone is shallow: `git fetch --unshallow` first); if it still is not on the trunk, only a branch or a local checkout has it"
            else:
                why_ = 'only a branch or a local checkout has it'
            out.append(f'{tag}: the pin is on no commit the trunk holds ({trunk[:7]}): {why_}')
    return out


def judge_rows(text, repo=None, trunk=None):
    why = []
    acs, _ = cdl.card_facts(text)
    rows = verdict_rows(text)
    for ac, refs in acs:
        row = next((r for r in rows if r and r[0] == ac), None)
        if row is None:
            why.append(f'{ac} is tagged (UI) or cites a screen, and the verdict table has no row for it')
            continue
        kind = row[2].strip('`* ').lower() if len(row) > 2 else ''
        if kind != 'design':
            why.append(f'{ac}: its row is of evidence kind `{kind or "none"}`, not `design`')
            continue
        pointer = without_pointers(row[3]) if len(row) > 3 else ''   # the one cell the QA gate hands the cell check, without a pointer it ends with
        got = {(m.group(1), m.group(2)) for m in ANCHOR.finditer(pointer)}
        if not got:
            why.append(f'{ac}: its design row holds no `UX-NNN#state@<pin>` entry')
        for ux, state in refs:
            if (state is None and not any(g[0] == ux for g in got)) or (state is not None and (ux, state) not in got):
                why.append(f'{ac}: its design row has no entry for {ux}{"#" + state if state else ""}, which the AC cites')
    for ux, state, _ in cdl.design_value(text)['items']:
        if state and not any(r[2].strip('`* ').lower() == 'design' and (ux, state) in {(m.group(1), m.group(2)) for m in ANCHOR.finditer(without_pointers(r[3]))}
                             for r in rows if len(r) > 3):
            why.append(f'the card pins {ux}#{state}, and no design row of the verdict table holds an entry for it')
    if repo and trunk:
        why += pin_reach(repo, trunk, text)
    return why


def main(argv):
    args = argv[1:]
    if any(a in ('-h', '--help') for a in args):   # a usage request always succeeds (issue-creation.md § 3)
        print(__doc__)
        return 0
    rows_mode = bool(args) and args[0] == '--rows'
    if rows_mode:
        args = args[1:]
    if len(args) != (3 if rows_mode else 5):
        print(__doc__)
        return 2
    repo, trunk_arg, card_id = args[:3]
    trunk = commit_of(repo, trunk_arg)
    if not trunk:
        print(f'{trunk_arg} is not a commit of {repo}, so the design record cannot be checked.')
        return 2
    text = card_text(repo, trunk, card_id)
    if text is None:
        print(f'the card {card_id} is not under progress/ at {trunk[:7]}, so its design record cannot be read.')
        return 2
    if rows_mode:
        why = judge_rows(text, repo, trunk)
        head = f'{card_id}: the design rows are refused:'
    else:
        ac, cell = args[3], args[4]
        why = judge_cell(repo, trunk, card_id, ac, cell, text)
        head = f'{ac}: the design cell is refused:'
    if why:
        print(head)
        for w in why:
            print(f'  - {w}')
        return 1
    print('design-rows: ok' if rows_mode else 'design-cell: ok')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
