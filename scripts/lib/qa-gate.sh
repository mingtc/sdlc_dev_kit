#!/usr/bin/env bash
# KIT-CLASS: KIT — the QA Verdict / forks: / Ablation landing checks, ONE parser shared by
# finish-pr.sh (a card in progress/dev_complete/), move-issue.sh (a move to qa_complete/, read at the
# trunk tip) and subtask.sh (a slice's own card, moving to qa_complete/ within
# progress/subtasks/<parent>/). See process/EXTRACTION.md.
#
# Extracted from finish-pr.sh so the same rules, the same rule ids and the same messages apply to
# a subtask's own card. A caller sources this, then calls, each against ONE card file, before any
# destructive step:
#
#   kit_qa_verdict_check <card-file> <card-id> <repo> <rev> [<trunk-rev>]
#     The QA Verdict table (.claude/roles/qa.md step 4): a '## QA Verdict' heading exists, every
#     row has usable evidence, every row's verdict is one of KIT_QAV_VERDICTS, no row is itself
#     FAIL_AC/FAIL_REGRESSION, the table's AC ids match the card's own '- [ ] <id> —'/'- [ ] <id> -'/'- [ ] <id>:' checklist bullets one for one, and
#     the fixed 'shadow-check' row is present and filled. <rev> is the revision being landed (read
#     in <repo> with `git cat-file`/`git show`) — a pointer into code is checked against IT, never
#     the caller's working tree; a pointer into any other path (a path the TRUNK's CODE_GLOBS does
#     not name: a record, a doc, QA's evidence) is checked at <trunk-rev>, where the code-vs-metadata
#     rule puts it, and at <rev> only where it does not hold there and the card's own branch changed that path, and with CODE_GLOBS undeclared every pointer is read at <rev> (_qav_ptr_rev).
#     An `artifact` row names a file committed on the trunk, so its
#     pointer (`<path> <full blob sha>`) resolves at <trunk-rev> instead, which defaults to <rev>:
#     a caller that lands a branch passes the trunk, because the branch's author controls the branch.
#     The evidence kinds are read at <trunk-rev> for the same reason (kit_qa_evidence_kinds).
#     A `file:line`/`test` row's pointer must resolve (the file exists
#     at <rev> and the line, or range, is within its length) and carry a short quote the gate finds
#     at that line, whitespace-normalised (`path:"test name"` stands for `path:line` when the name occurs
#     once in the file: the line is found, not written); every other kind in kit_qa_evidence_kinds is exempt from the
#     quote but not from a `path:line` token they do carry resolving. A row is read pointer by pointer: each
#     quote is checked against the `path:line` it follows, and every pointer of a `test`/`file:line`
#     row carries a quote of its own, of at least KIT_QAV_MIN_QUOTE characters. A table has one row
#     per AC id. At least one AC row must be an observed row (process/contracts/landing-gate.md § 3: a `test`/`file:line`
#     row, or a row of another kind with a resolving path:line and a quote found on it), so a table with none (nothing the
#     gate can re-read) is refused, whether or not a cell check (scripts/qa-cell.d/<kind>/) passed one of its rows. Refuses through
#     kit_refuse with:
#     qa-verdict-missing, qa-verdict-heading-duplicate, qa-verdict-evidence-missing, qa-verdict-token-invalid, qa-verdict-fail,
#     qa-verdict-ac-mismatch, qa-verdict-ac-duplicate, qa-verdict-shadow-missing,
#     qa-verdict-self-pointer, qa-verdict-pointer-unresolved, qa-verdict-quote-missing,
#     qa-verdict-quote-too-short, qa-verdict-quote-not-found, qa-verdict-no-observed.
#     A pointer to the card's own file (in any board column) is qa-verdict-self-pointer: the card records
#     the review, it is not the content reviewed, and its path changes at every board move.
#     A cell may contain a pipe written `\|` (kit_md_row_cell).
#
#   kit_trunk_gate_check <repo> <trunk-rev> <kanban worktree> <card-id> <role>
#     The trunk's committed `scripts/verify.sh --quick` on the trunk tip, in a fresh detached worktree: the gate
#     for a move to qa_complete/ that no finish-pr.sh landing vouches for. Refuses through kit_refuse with
#     qa-complete-gate-failed, qa-complete-gate-refused-to-run, qa-complete-gate-runner-absent, qa-complete-gate-could-not-run,
#     qa-complete-gate-prep-failed and qa-complete-gate-tree-unavailable.
#
#   kit_card_placeholder_check <card-file> <card-id> <repo> <rev>
#     A card whose `title:` line, or an acceptance bullet, IS a line of the trunk's own card templates (.claude/templates/{ISSUE,BUG,REFACTOR,SUBTASK}.template.md at <rev>: the
#     `title:` line and the `- [ ] ` bullets that carry a placeholder token, see _kit_template_literals) was never written; an exact-string compare, so no card that was written can match. Refuses through
#     kit_refuse with card-template-placeholder, naming each line. A trunk with none of the four templates is not judged. The move to dev_complete/ and the landing call it.
#
#   kit_qa_evidence_kinds <repo> <rev>
#     The evidence kinds a QA Verdict row may carry: the built-in ones plus the files under
#     process/evidence-kinds.d/ at <rev>. The one reader (declared below, where it is defined).
#
#   kit_qa_verdict_begun <card-file>
#     Whether QA has begun to fill the card's QA Verdict table: some row's verdict cell is not a
#     placeholder. Returns 0 or 1 and prints nothing; a caller that has no landing to judge (the
#     kit upgrade's re-check of open cards) judges the table only when it is begun.
#
#   kit_forks_check <card-file> <card-id> <repo> <old-rev> <new-rev> <check-board-path>
#     process/MANUAL.md § Execution discipline item 6: 'forks:' names every fork ruling the
#     branch resolved, or 'none'. A '[decision: D-NN]' citation counts as a fork resolved when it
#     is anywhere on the card except on an AC bullet unchanged since the card left 'todo/', or outside
#     the acceptance criteria and of an entry the register already held
#     then; one of those applies a ruling made elsewhere and does not. The live set a
#     'forks:' id is checked against is the register on <new-rev> and on <old-rev> (a ruling can
#     land on the trunk after the branch is cut). With no
#     'todo/' departure the whole card is read. <old-rev>/<new-rev> bound the diff a resolved-but-uncited fork
#     is derived from (finish-pr.sh: the trunk and the feature branch); <card-file> is read for
#     the field itself and is <new-rev>'s own copy.
#     ALSO: an AC bullet's own TEXT changed (separators/whitespace aside) after the card's own
#     history shows it leaving a 'todo/' column (a rename whose OLD path ends in '/todo/' —
#     'progress/todo/' or a subtask's own 'progress/subtasks/<parent>/todo/') needs a
#     '[decision: D-NN]' citation ON THAT BULLET — a ruling written straight into an AC, with no
#     register entry and no citation, is invisible to the derivation above. The bullet that is
#     compared is the AC's whole list item (_qav_ac_bullet_block: the checklist line and the lines that
#     belong under it); the citation is read from its checklist line alone, so a citation on a
#     continuation line, or elsewhere on the card (another AC, the Activity), never covers it.
#     The refusal names each changed, uncited bullet by AC id. An AC the card had then and has not
#     now (removed or renamed) is drift too, covered by a '[decision: D-NN]' on an '## Activity' line
#     that names it or on a struck bullet ('- [ ] ~~AC3 — …~~ [decision: D-NN]'). The population is read
#     first, on every route, even when the history shows no todo/ departure: a checklist line of
#     '## Acceptance Criteria' (a refactor card's '## Behaviors Preserved') that '_qav_ac_ids' would not read (another marker, an indent, an id with a
#     dot, no id) is refused by name (forks-ac-ungraded), and a card with no AC is refused (forks-ac-none).
#     A card whose
#     history never shows it leaving a 'todo/' column (minted straight into another one) makes
#     this half UNRUNNABLE, printed on stdout the same way kit_ablation_check reports an
#     undeclared TEST_GLOBS. This history is read from <old-rev> (the TRUNK), never <new-rev>:
#     move-issue.sh/subtask.sh commit every board move on the trunk inside their own kanban
#     worktree, so a branch cut before a later move never carries the card's later path at all.
#     <card-file> may be the CALLER's own worktree copy (finish-pr.sh's kanban worktree,
#     subtask.sh's subtask tree) rather than a path under <repo> — its 'progress/...' suffix is
#     what is read against <repo>'s history, never its full path.
#     ALSO: a register entry is metadata, committed to the trunk and published BEFORE the branch is
#     cut, so the branch diff never shows it. The entries ADDED on <old-rev> (heading absent at the
#     commit before the card left 'todo/', present at the window's end) are attributed by work-item
#     id: the entry's Provenance paragraph, read at the trunk tip, if it names a card on the trunk
#     (progress/**/<id>-*.md, any column), else the subject of the commit that added it. An
#     edit to an existing entry is not attributed here. A Provenance that names no card on the
#     trunk and carries 'no work item' attributes the entry to nobody. An entry attributed to this
#     card must be in 'forks:' (forks-contradicted); one no id attributes is forks-attribution-unclear, which names three
#     exits: 'forks:', the owner's id in Provenance, or 'no work item' in Provenance. The window
#     ends at the trunk tip, or — where the card already sits in 'dev_complete/' (the landing) —
#     at the commit that put it there; stdout says which. A card with no 'todo/' departure makes
#     this half UNRUNNABLE, printed on stdout.
#     Refuses through kit_refuse with: forks-missing, forks-malformed, forks-register-undeclared,
#     forks-register-unreadable, forks-unresolved, forks-contradicted, forks-attribution-unclear,
#     forks-ac-changed-uncited, forks-ac-ungraded, forks-ac-none.
#     The AC-drift half is kit_ac_drift_check <card-file> <card-id> <repo> <leave-commit>
#     <leave-path>, callable alone (move-issue.sh calls it at qa_complete); kit_card_leave_todo
#     <card-id> <repo> <old-rev> prints its last two operands, tab-separated, or nothing.
#
#   kit_ablation_check <card-file> <card-id> <repo> <old-rev> <new-rev>
#     process/doctrine/instruments.md § A.2: a diff touching a declared TEST_GLOBS path needs a
#     well-formed '## Ablation' section. TEST_GLOBS is read as the UNION of <old-rev>'s and
#     <new-rev>'s scripts/config.sh, by glob-array.sh's reader. UNDECLARED makes the check UNRUNNABLE —
#     printed on stdout as 'ABLATION_CHECK: did not run', never a silent pass; a `# DECLARED EMPTY`
#     array does too, but its line says the project chose that — same as an <old-rev>==<new-rev> (no
#     diff to read) or a <new-rev> that does not resolve, both printed as UNRUNNABLE by the same
#     line rather than treated as "touches nothing". Refuses through kit_refuse with:
#     ablation-config-unreadable, ablation-missing, ablation-malformed.
#
#   kit_board_property_check <repo> <old-rev> <new-rev> [<card-rel> <card-dest-rel>]
#     The board properties check-board.sh reports as arms [d] (frontmatter id integrity), [i]
#     (blocks:/blocked_by: symmetry), [l] (register citations resolve), [p]/[r] (CORPUS forward
#     and reverse coverage) and [q] (register entry shape), refused at the landing when THIS
#     branch introduces a finding. The checks are lib/board-properties.sh's — the same functions
#     check-board.sh runs — so the report and the refusal cannot disagree. THE RULES are read from
#     <old-rev>'s scripts/check-board.sh and scripts/config.sh (the trunk), never the branch's.
#     WHICH TREE: <old-rev> with <new-rev> squash-merged into it in a scratch worktree (the tree
#     the landing produces), then <card-rel> moved to <card-dest-rel> when both are given (the
#     landing's own board move). A merge that conflicts leaves the check UNRUNNABLE, printed on
#     stdout as 'BOARD_PROPERTY_CHECK: did not run' — the squash itself refuses a conflict.
#     WHICH ARMS RUN, from `git diff --no-renames --name-only <old-rev>...<new-rev>` plus the card
#     paths: [d] and [i] when a path is a card directly in a STATUS_FOLDERS column or a declared
#     register (for [d]); [l] when a path is a citing surface outside CITATION_EXCLUDE or a
#     register (a register change reads the whole tree, otherwise only the touched files); [p]
#     and [r] when a path is under requirements/, is CORPUS_FILE, matches PRD_SURFACE or is a
#     register; [q] when a path is a register. An arm whose property is untouched does not run.
#     WHAT IS REFUSED: a finding whose key the same arm does not already report on <old-rev>. A
#     defect already on the trunk is check-board.sh's to report, so a branch is never refused for
#     a defect it did not introduce. [p] does not read the SEED-step marker (it needs the
#     graduation arm, which a landing does not run).
#     Refuses through kit_refuse with: board-property-unreadable, board-id-integrity,
#     board-blocks-asymmetric, board-citation-unresolved, board-corpus-coverage,
#     board-register-shape.
#
# Every refusal's message carries a `Next:` line (lib/refuse.sh). A caller with no branch of its
# own for the card (a subtask slice not yet its own branch) passes <old-rev>/<new-rev> such that
# they resolve to the SAME revision (e.g. the trunk twice): the forks/ablation DIFF derivation
# then legitimately finds nothing, which is not the same claim as "no fork exists" or "no test
# path touched" — state that in the caller's own words, this file does not.

# shellcheck source=board-properties.sh
. "$(dirname "${BASH_SOURCE[0]}")/board-properties.sh" || return 1   # return-class: internal
# shellcheck source=card-field.sh
. "$(dirname "${BASH_SOURCE[0]}")/card-field.sh" || return 1   # return-class: internal
# shellcheck source=glob-array.sh
. "$(dirname "${BASH_SOURCE[0]}")/glob-array.sh" || return 1   # return-class: internal
# shellcheck source=pm-field.sh
. "$(dirname "${BASH_SOURCE[0]}")/pm-field.sh" || return 1   # return-class: internal
# shellcheck source=addon-check.sh
. "$(dirname "${BASH_SOURCE[0]}")/addon-check.sh" || return 1   # return-class: internal

# The whole-cell placeholder forms (an EMPTY cell is checked separately, with a plain shell
# string test — a leading empty alternative in the regex itself makes some greps refuse the
# pattern outright), refused regardless of evidence kind: compared case-insensitively after
# stripping backticks and leading/trailing whitespace from the cell. ONE list: any reader names this
# constant, not its own copy; qa.md does not list the forms.
KIT_QAV_PLACEHOLDER_RE='^(n/a|na|none|tbd|see above|see below|-|—|x|\.\.\.|\?|<[^>]*>)$'

# The verdict tokens a QA Verdict row may carry, exactly and case-sensitively — the set process/MANUAL.md
# step 6 ratifies. A cell outside it is refused (qa-verdict-token-invalid), never read as a pass.
KIT_QAV_VERDICTS='PASS PASS_AC_CORRECTED FAIL_AC FAIL_REGRESSION HUMAN_NEEDED'

# THE EVIDENCE KINDS a QA Verdict row's third cell may carry, exactly and case-sensitively: the
# built-in list below, plus one kind per line of every file under process/evidence-kinds.d/ (`#`
# starts a comment; the first word of a line is the kind). An add-on adds a kind by adding a file
# and withdraws it by removing the file; a project cannot drop a built-in one. kit_qa_evidence_kinds
# is the ONE reader: the kind check, both refusals that list the kinds and every prose surface that
# names them go through it or cite it. The row rules are process/contracts/landing-gate.md's.
# `test` and `file:line` are the two kinds whose pointers carry a verbatim quote, and `file:line`
# must carry a `path:line` token; an added kind is read like `gate-diff`. A kind is lowercase
# letters, digits, `:`, `_` or `-`, opening with a letter; any other line is skipped.
KIT_QAV_KINDS_BUILTIN='test file:line gate-diff fixture-diff artifact ruling'

# kit_qa_evidence_kinds <repo> <rev> — the accepted evidence kinds, space-separated, each once, never
# empty. The layers are read from <repo> AT <rev> (git ls-tree and git show), never from the working
# tree and never from beside this library, so a caller that runs a staged COPY of the library (the
# upgrade's landing pre-check) judges the project's own list. FALLBACK POLICY HERE: the built-in list
# alone whenever no layer can be read (no <rev>, an unresolvable <rev>, no directory): a gate that
# cannot read its layers must accept neither everything nor nothing.
kit_qa_evidence_kinds() {
  local repo="${1:-.}" rev="${2:-}" f k out="" extra="" body paths=""
  local pick='{ sub(/\r$/, ""); sub(/#.*/, ""); if (NF && $1 ~ /^[a-z][a-z0-9:_-]*$/) print $1 }'
  if [ -n "$rev" ]; then
    paths="$(git -C "$repo" -c core.quotePath=off ls-tree "$rev" process/evidence-kinds.d/ 2>/dev/null | LC_ALL=C awk -F'\t' '$1 ~ / blob / { print $2 }' || true)"
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      body="$(git -C "$repo" show "$rev:$f" 2>/dev/null)" || continue
      extra="${extra}${extra:+$'\n'}$(printf '%s\n' "$body" | LC_ALL=C awk "$pick" 2>/dev/null || true)"
    done <<PATHS_EOF
$paths
PATHS_EOF
  fi
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    case " $out " in *" $k "*) continue ;; esac
    out="${out:+$out }$k"
  done <<KINDS_EOF
$(printf '%s\n' $KIT_QAV_KINDS_BUILTIN)
$extra
KINDS_EOF
  printf '%s' "$out"
}

# _qav_kind_listed <kinds> <kind> — status 0 if <kind> is exactly one token of the space-separated
# <kinds>. A cell with whitespace in it is two words, not a kind: matching it as a substring of the
# padded list would accept `test file:line` and skip the quote rule that binds each of them.
_qav_kind_listed() {
  case "$2" in ''|*[[:space:]]*) return 1 ;; esac   # return-class: predicate
  case " $1 " in *" $2 "*) return 0 ;; esac
  return 1   # return-class: predicate
}

# The shortest quote a pointer may carry, in characters after whitespace is normalised: a shorter
# fragment is on almost any line, so finding it there shows nothing. A quote that is the cited
# range's whole text is exempt (a version stamp is a short line). qa.md step 4 states both.
KIT_QAV_MIN_QUOTE=8

# An AC checklist bullet ('- [ ] AC1 — text.') separates its id from its text with an em-dash,
# a hyphen or a colon — ONE fragment for every reader that must recognise a bullet, so a
# separator reformat reads the same way to all of them.
KIT_AC_SEP='[[:space:]]*(—|-|:)'

# The line shapes an AC checklist bullet may open with: '- [ ] ', a numbered '1. [ ] ' or a quoted
# '> - [ ] ' — ONE fragment for every reader, like KIT_AC_SEP. A bullet of any of these shapes that
# carries an id is graded; one without is refused (_qav_ac_stray_bullets).
KIT_AC_LEAD='(>[[:space:]]*)?(-|[0-9]+[.)]) \[[ xX]\] '

# THE FENCE RULE, once. A fence opens on a line of three or more backticks or tildes (a backtick fence's info
# string holding no backtick) indented by at most three columns past the container it sits in, a tab counting
# to the next multiple of four; it closes only on a line of the same character, at least as long as the opener,
# with nothing else on it. As awk source, so every reader pastes this one text. fence_skip(line, maxind) -> 1
# for a delimiter or a line inside a fence, 0 for any other line. fence_line(line) is what a reader that walks a
# whole card calls; it adds the containers CommonMark gives a fence: the YAML frontmatter (its lines are no
# fence and no body: isfm is set), a block quote (a run of '>' markers, each with one optional space after it)
# and the list items, kept as a stack of the column their text starts at. A line indented less than an item's
# text ends the item; a line with fewer '>' than a fence's quote, a blank line included, ends the quote. A thematic
# break ('- - -') is no item. What follows an item's marker on its own line is read as the item's first line, so
# it may open a quote, a nested item or a fence. A tab counts to the next multiple of four columns from the line's
# start, after a '>' or a marker too. A fence that its container ends before it closes is a fence never closed,
# and so is one the text ends on. The line that ends it is read again with no fence open, since a '>' past the fence's quote
# was text of the fence and is now a quote, which may hold a fence of its own. fence_unclosed() is the line it opened on, fence_unclosed_end() the line its
# container ended on (0 when the text did). A reader that sets fxs to the comment cut's flags for its text
# (_qav_cut_flags) keeps the containers but takes every fence from the cut, which alone reads HTML blocks and comments.
_QAV_FENCE_FN='
function fence_skip(ln, maxind,    ind, k, ch, s, c, n, rest, res) {
  sub(/\r$/, "", ln)
  ind = 0
  for (k = 1; k <= length(ln); k++) {
    ch = substr(ln, k, 1)
    if (ch == " ") ind++
    else if (ch == "\t") ind = ind + 4 - ind % 4
    else break
  }
  s = substr(ln, k); c = substr(s, 1, 1); n = 0; rest = ""
  if (ind <= maxind && (c == "`" || c == "~")) {
    while (substr(s, n + 1, 1) == c) n++
    rest = substr(s, n + 1)
  }
  res = 1
  if (fch == "") {
    res = 0
    if (n >= 3 && !(c == "`" && index(rest, "`"))) { fch = c; flen = n; res = 1 }
  } else if (n >= 3 && c == fch && n >= flen && rest ~ /^[ \t]*$/) { fch = ""; flen = 0 }
  return res
}
function detab(s,    o, i, c, n) {   # a tab is spaces to the next multiple of four columns
  if (!index(s, "\t")) return s
  o = ""
  for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c == "\t") { n = 4 - length(o) % 4; while (n-- > 0) o = o " " } else o = o c }
  return o
}
function is_hr(s) {   # a thematic break, which is no list item; no {n,m} intervals, mawk has none
  return (s ~ /^[ \t]*-[ \t]*-[ \t]*-[ \t]*(-[ \t]*)*$/ || s ~ /^[ \t]*\*[ \t]*\*[ \t]*\*[ \t]*(\*[ \t]*)*$/ || s ~ /^[ \t]*_[ \t]*_[ \t]*_[ \t]*(_[ \t]*)*$/)
}
function fence_parse(ln,    k, ch, s, ind, c, jp, base) {
  sub(/\r$/, "", ln); ln = detab(ln)
  s = ln; pd = 0; pj = 0
  while (fch == "" ? !qlim || pd < qlim - 1 : pd < fq) {   # in a fence, and in an HTML block (qlim), a further > is text
    ind = 0
    for (k = 1; k <= length(s); k++) {
      ch = substr(s, k, 1)
      if (ch == " ") ind++
      else if (ch == "\t") ind = ind + 4 - ind % 4
      else break
    }
    jp = pj
    for (c = pj + 1; c <= isp && iq[c] == pd; c++) { if (icol[c] <= ind) jp = c; else break }
    base = (jp > pj ? icol[jp] : 0)
    if (ind - base > 3 || substr(s, k, 1) != ">") break
    pd++; pj = jp; s = substr(s, k + 1)
    if (substr(s, 1, 1) == " ") s = substr(s, 2)
  }
  ps = s; pblank = (s ~ /^[ \t]*$/); pind = 0
  for (k = 1; k <= length(s); k++) {
    ch = substr(s, k, 1)
    if (ch == " ") pind++
    else if (ch == "\t") pind = pind + 4 - pind % 4
    else break
  }
}
function fence_end() {
  if (!uncl) { uncl = fopened; uend = NR }
  fch = ""; flen = 0; fdepth = 0
}
function fence_line(ln,    lim, was, res, lead, rest2, mlen, after, sp, top, qs, qdp, off, fv) {
  isfm = 0; fmid = (fch != "")
  if (NR == 1 && ln ~ /^---[ \t\r]*$/) { infm = 1; isfm = 1; return 0 }
  if (infm) { isfm = 1; if (ln ~ /^---[ \t\r]*$/) infm = 0; return 0 }
  if (fxs != "") { fv = substr(fxs, NR, 1) + 0; fch = (int(fv / 4) ? "`" : ""); flen = (fch != "" ? 3 : 0) }
  fence_parse(ln)
  qs = ps; qdp = pd
  if (!pblank) {
    top = isp; isp = pj
    while (isp < top && iq[isp + 1] == pd) isp++
    if (pd != qd) {
      if (fxs == "" && fch != "" && fq > pd) fence_end()
      qd = pd
    }
    while (isp > 0 && iq[isp] == pd && pind < icol[isp]) isp--
    if (fxs == "" && fch != "" && isp < fdepth) { fence_end(); isp = top; return fence_line(ln) }   # read again: a > was text of the fence
    fmid = (fch != "")
    if (fch == "" && pind < (isp > 0 && iq[isp] == pd ? icol[isp] : 0) + 4 && !is_hr(ps) && match(ps, /^[ \t]*([-*+]|[0-9]+[.)])([ \t]+|$)/)) {
      off = pind
      while (1) {   # a marker; what follows it on the line is the first line of the item: it may open a quote, another item or a fence
        match(qs, /^[ \t]*/); rest2 = substr(qs, RLENGTH + 1)
        match(rest2, /^([-*+]|[0-9]+[.)])/); mlen = RLENGTH
        after = substr(rest2, mlen + 1)
        match(after, /^[ \t]*/); sp = RLENGTH
        if (after ~ /^[ \t]*$/ || sp > 4) sp = 1
        isp++; icol[isp] = off + mlen + sp; iq[isp] = qdp; iser[isp] = ++iseq
        qs = substr(after, sp + 1); off = icol[isp]
        match(qs, /^ */); lead = RLENGTH
        while (lead < 4 && substr(qs, lead + 1, 1) == ">") {
          qdp++; qd = qdp; qs = substr(qs, lead + 2); off = 0
          if (substr(qs, 1, 1) == " ") qs = substr(qs, 2)
          match(qs, /^ */); lead = RLENGTH
        }
        if (lead >= 4 || is_hr(qs) || !match(qs, /^[ \t]*([-*+]|[0-9]+[.)])([ \t]+|$)/)) break
      }
      while (off-- > 0) qs = " " qs
    }
  } else {
    if (pd > 0) { top = isp; isp = pj; while (isp < top && iq[isp + 1] == pd) isp++ }
    if (fxs == "" && fch != "" && ((pd > 0 && isp < fdepth) || fq > pd)) fence_end()
    fmid = (fch != "")
  }
  fql = qs   # the line past its quote and item markers, at its own column; only the comment cut reads it
  if (fch == "") lim = (isp > 0 && iq[isp] == qdp ? icol[isp] : 0) + 3
  else lim = (fdepth > 0 ? icol[fdepth] : 0) + 3
  was = (fch != "")
  if (fxs != "") { res = int(fv / 2) % 2; fch = (fv % 2 ? "`" : ""); flen = (fch != "" ? 3 : 0) }
  else res = fence_skip(qs, lim)
  if (!was && fch != "") { fopened = NR; fdepth = isp; fq = qdp }
  return res
}
function fence_unclosed() { return uncl ? uncl : (fch != "" ? fopened : 0) }
function fence_unclosed_end() { return uncl ? uend : 0 }'

# _QAV_HTML_FN — html_start(line): 1 when <line> opens an HTML block that can interrupt a paragraph or a table (CommonMark start conditions
# 1 to 6, not 7). As awk source, like _QAV_FENCE_FN.
_QAV_HTML_FN='
function html_start(s,    l) {
  l = tolower(s); sub(/^[ \t]+/, "", l)
  return (l ~ /^<(script|pre|style|textarea)([ \t>]|$)/ || l ~ /^<!--/ || l ~ /^<\?/ || l ~ /^<![a-z]/ || l ~ /^<!\[cdata\[/ || l ~ /^<\/?(address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h1|h2|h3|h4|h5|h6|head|header|hr|html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul)([ \t]|\/?>|$)/)
}'

# _qav_cut_flags <body> — one digit per line of <body>, the comment cut's fences and comments (_qav_cut_comments flags): 4 when a
# fence is open once the line's containers are read, 2 when the line is fenced or frontmatter (an example in a fence
# is text, never a checklist bullet), 1 when a fence is open after it; or 'c', read as 0, when the line starts inside
# a comment an earlier line opened and no checklist line follows the comment on it (a commented-out draft is no checklist
# bullet either). A reader of _qav_cut_comments bullets takes its fences from these (fxs), and its checklist line from the
# lines that are neither fenced nor 'c'.
_qav_cut_flags() {
  printf '%s\n' "$1" | _qav_cut_comments flags | tr -d '\n'
}

# _qav_fence_flags — one line per stdin line: 1 when it is a fence delimiter or inside a fence, else 0. No script
# calls it: only case_qa_gate_fence_rule_shapes does, to pin the fence rule line by line.
_qav_fence_flags() {
  LC_ALL=C awk "$_QAV_FENCE_FN"' { print (fence_line($0) ? 1 : 0) }'
}

# _qav_unclosed_fence <body> — '<open>' or '<open> <end>': the line (1-based, in <body>) a fence opened on that
# nothing closes, and, when its list item ended it, the line the item ended on. Nothing when every fence closes.
# The fences are the comment cut's own (_qav_cut_comments unclosed), read from the lines as written.
_qav_unclosed_fence() {
  printf '%s\n' "$1" | _qav_cut_comments unclosed
}

# _qav_ac_idlines <body> — the id-shaped bullet lines of <body> outside a fenced block and an HTML comment
# (_qav_cut_comments unfenced, the cut every reader of the card shares), in order. An id directly followed by
# '-' and an alphanumeric ('AC-1', 'S1-AC1') is not one: the separator rule would read it as the id
# 'AC', and every such line would fold into one graded id.
_qav_ac_idlines() {
  { printf '%s\n' "$1" | _qav_cut_comments unfenced | grep -E "^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}" \
    | grep -vE "^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]"; } || true   # no match: empty, never an exit under pipefail
}

# _qav_ac_ids <body> — every AC id a checklist bullet declares, one per line, sorted and
# de-duplicated. The population kit_qa_verdict_check's table must match one for one.
_qav_ac_ids() {
  { _qav_ac_idlines "$1" | grep -oE "^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}" \
    | sed -E "s/^${KIT_AC_LEAD}//; s/${KIT_AC_SEP}\$//" | sort -u; } || true
}

# _qav_ac_ids_then <body> — the ids <body>'s acceptance-criteria section declares (_qav_ac_section_lines), read for the
# freeze: the same bullet shapes as _qav_ac_ids, but the id is the leading token with any '-alphanumeric'
# runs in it ('AC-1'), and a token counts only when the separator follows it ('Re-enable login' has no
# id; 'E-mail is sent' has none). The old copy and the new one are both read by this, so a hyphenated
# id still on the card is never read as removed, and one the card no longer lists is.
_qav_ac_ids_then() {
  { printf '%s\n' "$1" | _qav_ac_section_lines \
    | { grep -E "^${KIT_AC_LEAD}" || true; } | sed -E "s/^${KIT_AC_LEAD}//" \
    | LC_ALL=C awk '{ if (match($0, /^[A-Za-z][A-Za-z0-9]*(-[A-Za-z0-9]+)*/)) { t = substr($0, 1, RLENGTH); r = substr($0, RLENGTH + 1); if (r ~ /^[ \t]*(—|-|:)/) print t } }' \
    | sort -u; } || true
}

# _qav_cut_comments — stdin with the carriage returns stripped and every HTML comment cut out of its
# line (a trailing one, an inline one, one running over several lines); what is left of a line is kept. A '<!--'
# that opens its line (blanks only before it) and is never closed is an HTML block: to the end of its list item when
# it sits in one (a later non-blank line indented less than the item's text ends both; an HTML block has no lazy
# line), and to the end of the text when it sits in none. Opening its line means at most three columns past the
# text of the item that holds it (past column 0 outside any item), a tab counting to the next multiple of four;
# one indented further is indented code or a paragraph's continuation, literal text that hides nothing below it,
# and so is one with no '-->' after it that follows other text or a '-->' on its line (a line on which a comment
# closes ends any HTML block there). '<!-->' and '<!--->' are whole, empty comments, as CommonMark and a browser read
# them: each is cut where it stands, closes on its own line, and opens nothing. A comment closes at its first '-->' or
# '--!>' (a browser's close too, in the raw HTML CommonMark passes it); whether a '<!--' opens one is still decided by
# '-->', so a '--!>' in text CommonMark shows hides nothing. '<!--!>' and '<!---!>' hold a '--!>': a browser in a
# comment closes it there and one outside opens one, so the cut reads both as empty ones too. The gate never hides a
# line a reader sees (the owner's ruling on following CommonMark here, 2026-12-12). A fenced block (_QAV_FENCE_FN's
# rule) and the frontmatter pass unchanged, so a '<!--' in code opens no comment, and a fence inside a comment opens
# nothing. So does indented code, which a reader shows literally, comment and all: a line four columns past its
# container while no paragraph is open and no HTML block runs. A paragraph ends at a blank line, a heading, a break, a
# fence, a quote it is not in or a setext underline (a bare '-' is one; a lazy '===' or '--' is not, but text of the paragraph); a bare '*', '+' or '1.' continues it, as an
# empty item cannot interrupt one, unless the line is lazy (indented less than the paragraph's container, or outside
# its quote). A lazy line also ends it where it would open an HTML block, a heading, a break, a quote or a fence there; an HTML block of
# kinds 1-5 ends on the line holding its end, one of kinds 6 and 7 at a blank line (inside a comment too), and either
# ends with its quote, or with its item at a line indented less than the item's text; inside one no fence and no item
# opens, and a '>' past the block's own quote is text of it. A comment opened inside a kind 6 or 7 block runs on past the blank line that ends the block, as a browser reads
# it, and hides what it holds; but CommonMark reads the lines after that blank as Markdown, so their containers, fences and
# HTML blocks are read there while the comment hides them: a fence there is a fence, and one nothing closes is unclosed.
# The cut keeps the containers a reader keeps: an item's own line is read past its marker, an empty item or one
# not at 1 is no item where a paragraph is open (a bare '-' there is a setext underline), an empty item ends at a blank
# line, and a lazy line ends no item. A line read as code passes whole, and one read as a paragraph is cut as it was
# before code was read; keeping an item a lazy line holds cuts a line there as a reader hides it.
# _qav_cut_comments unfenced also drops the fenced lines and the frontmatter, _qav_cut_comments unclosed prints
# only what _qav_unclosed_fence says, and _qav_cut_comments flags prints _qav_cut_flags's digit for each line. Two modes
# print every line as written but for a comment: bullets prints what the cut leaves of a line where that, and not the line,
# begins '- [ ] <id> — ' ('<!-- c -->- [ ] AC1 — …'), so the readers of an AC's text find every AC the count finds, and
# cites prints what the cut leaves of a line that starts inside a comment. In every mode the
# fences are the ones the cut reads, from the lines as written. Reading them again, from the cut's output or from
# the lines without the cut's HTML blocks and comments, would find others: a line left after a comment is cut
# ('<!-- c --> ```'), one inside an HTML block, or one inside a comment can look like a fence there, and a fence
# would swallow the bullets below it.
_qav_cut_comments() {
  QAV_BRE="^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}" LC_ALL=C awk -v cutmode="${1:-}" "$_QAV_FENCE_FN"'
    function idlead(s) { return (match(s, bre) ? substr(s, 1, RLENGTH) : "") }
    function out(s,    b) {   # <s>: what the cut leaves of the line, which raw holds as written
      if (cutmode == "unclosed") return
      if (cutmode == "flags" || cutmode == "bullets") {
        b = idlead(s); if (b != "" && !inraw && b == idlead(raw)) b = ""
        if (cutmode == "bullets") print (b != "" ? s : raw)
        else print (inraw && b == "" ? "c" : fl)
      } else print (cutmode == "cites" && !inraw ? raw : s)
    }
    BEGIN { bre = ENVIRON["QAV_BRE"] }
    function lead(s) { s = detab(s); match(s, /^ */); return RLENGTH }
    function html_end(s) {   # the end, as a regex, of a CommonMark HTML block of kinds 1-5 opening <s>; "" for none
      if (tolower(s) ~ /^<(script|pre|style|textarea)([ \t>]|$)/) return "</(script|pre|style|textarea)>"
      if (substr(s, 1, 4) == "<!--") return "-->"
      if (substr(s, 1, 2) == "<?") return "[?]>"
      if (substr(s, 1, 9) == "<![CDATA[") return "]]>"
      return (s ~ /^<![A-Za-z]/ ? ">" : "")
    }
    function html6(s) {
      return (tolower(s) ~ /^<\/?(address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h[1-6]|head|header|hr|html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul)([ \t]|\/?>|$)/)
    }
    function html67(s, p) {   # <s> opens a block a blank line ends: kind 6, or kind 7 with no paragraph <p> open
      return (html6(s) || !p && (s ~ /^<[A-Za-z][A-Za-z0-9-]*([ \t][^<>]*)?\/?>[ \t]*$/ || s ~ /^<\/[A-Za-z][A-Za-z0-9-]*[ \t]*>[ \t]*$/))
    }
    function atx(s) { return (match(s, /^#+/) && RLENGTH <= 6 && substr(s, RLENGTH + 1, 1) ~ /^[ \t]?$/) }
    function interrupts(s) {   # a lazy line that ends the paragraph its container holds (a list item does not)
      return (html_end(s) != "" || html6(s) || atx(s) || is_hr(s) || s ~ /^(>|```|~~~)/)
    }
    function hopen() { hpd = pd; hisp = (isp > 0 && iq[isp] == pd ? isp : 0); hser = iser[hisp] }   # the block s container
    { sub(/\r$/, ""); raw = cl = $0; inraw = 0; co = ""; closed = 0; wasin = incom; endh = 0; inblk = 0; opened = 0; drop = 0; code = 0; pe = eitem; eitem = 0
      if (incom && cbound > 0 && cl !~ /^[ \t]*$/ && lead(cl) < cbound) { incom = 0; wasin = 0; inhtml = 0; in67 = 0; if (!past) para = 0 }
      if (!incom) past = 0
      if (inhtml || in67) {   # an HTML block ends with its quote, and with its item at a line indented less
        qlim = hpd + 1; fence_parse(cl); qlim = 0
        if (in67 && pblank) { in67 = 0; past = incom }   # in a comment too: the comment runs on past the block
        else if (!incom || past) {
          if (pd < hpd || !pblank && hisp > 0 && pd == hpd && (isp < hisp || iser[hisp] != hser || pind < icol[hisp])) { inhtml = 0; in67 = 0 }
          else inblk = 1   # a line inside one opens no fence and no item
        }
      }
      if (inhtml && tolower(cl) ~ hend) { inhtml = 0; endh = 1 }
      s0 = iseq; sisp = isp; wpara = para
      fr = 0; fl = (fch != "") * 5   # a line the fence rule does not read leaves the fence as it was
      inraw = incom   # the line starts inside a comment
      if ((!incom || past) && !inblk) { fr = (fence_line(cl) || isfm); if (fr || !incom) fl = fmid * 4 + fr * 2 + (fch != "") }
      if (fr && incom) { para = 0; if (cutmode == "unfenced") drop = 1 }   # past its block, a comment hides a fenced line and may close on it
      else if (fr) { para = 0; if (cutmode != "unfenced") out(cl); next }
      if ((!incom || past) && !fr) {
        base = (isp > 0 && iq[isp] == pd ? icol[isp] : 0); t = substr(ps, pind + 1); eind = pind
        if (pe && pblank && isp >= pe && iser[pe] == eser) { isp = pe - 1; base = (isp > 0 && iq[isp] == pd ? icol[isp] : 0) }   # an empty item ends at a blank
        if (para && !pblank && pd > ppd) para = 0   # a quote the paragraph is not in opens here
        if (!inblk && iseq > s0 && !pblank) {   # the line opened an item
          match(t, /^([-*+]|[0-9]+[.)])/); mt = substr(t, 1, RLENGTH)
          if (para && pind >= pbase && pd == ppd && (substr(t, RLENGTH + 1) ~ /^[ \t]*$/ || mt !~ /^([-*+]|0*1[.)])$/)) {
            while (isp > 0 && iser[isp] > s0) isp--   # an empty item or one not at 1 cannot interrupt a paragraph: no item
            base = (isp > 0 && iq[isp] == pd ? icol[isp] : 0)
          } else if (qd == pd) { para = 0; opened = 1; eind = lead(fql); t = substr(fql, eind + 1); base = icol[isp] }
        }
        if (pblank) { para = 0; in67 = 0 }
        else {
          if (para && pind < pbase && interrupts(t)) para = 0
          code = (!inhtml && !in67 && !endh && !para && eind - base > 3)
          if (code && !incom) { out(cl); next }   # in a comment that runs on past its block, code is no paragraph but is hidden
        }
        if (!inblk && !inhtml && !in67 && !endh && eind - base <= 3) {
          if ((hx = html_end(t)) != "") { if (tolower(cl) ~ hx) endh = 1; else { inhtml = 1; hend = hx; hopen() } }
          else if (html67(t, para)) { in67 = 1; hopen() }
        }
      }
      while (cl != "") {
        if (incom) { if (!match(cl, /--!?>/)) break; cl = substr(cl, RSTART + RLENGTH); incom = 0; closed = 1; continue }
        ci = index(cl, "<!--")
        if (!ci) { co = co cl; break }
        if (match(substr(cl, ci + 4), /^-?!?>/)) { co = co substr(cl, 1, ci - 1); cl = substr(cl, ci + 4 + RLENGTH); closed = 1; continue }
        cr = substr(cl, ci + 4); cp = substr(cl, 1, ci - 1)
        if (!index(cr, "-->")) {
          if (closed || cp !~ /^[ \t]*$/) { co = co cl; break }
          cbound = (isp > 0 && iq[isp] == 0 ? icol[isp] : 0)
          if (length(detab(cp)) - cbound > 3) { co = co cl; break }
        }
        co = co cp; cl = cr; incom = 1
      }
      if (wasin && !past || fr || code || endh || inhtml || in67) para = 0
      else if (!pblank) {
        if (opened && t ~ /^[ \t]*$/) { para = 0; eitem = isp; eser = iser[isp] }   # an empty item holds no paragraph
        else if (eind - base <= 3 && (atx(t) || is_hr(t) || para && pind >= pbase && pd >= ppd && t ~ /^(=+|-+)[ \t]*$/ || (!para || pind < pbase || pd < ppd) && t ~ /^([-*+]|[0-9]+[.)])[ \t]*$/)) para = 0
        else { if (!para) { pbase = base; ppd = pd }; para = 1 }
        if (wpara && para && iseq == s0 && (pind < pbase || pd < ppd)) isp = sisp   # a lazy line ends no item
      }
      if (!drop) out(co) }
    END { if (cutmode == "unclosed") { u = fence_unclosed(); e = fence_unclosed_end(); if (u) print (e ? u " " e : u) } }'
}

# _qav_section_lines <heading>... — stdin's lines under every '## ' heading whose text, lower-cased, is
# a <heading> or a <heading> then a space and '(' ('acceptance criteria' also reads a subtask card's
# 'Acceptance Criteria (sliced from the parent)', and not 'Acceptance Criteria notes'), read through
# _qav_cut_comments unfenced, which skips a fenced block (_QAV_FENCE_FN's rule, as the cut reads it).
_qav_section_lines() {
  local wants
  wants="$(printf '%s|' "$@")"
  _qav_cut_comments unfenced | LC_ALL=C awk -v wants="$wants" '
    BEGIN { nw = split(wants, W, "|") - 1 }
    /^##[ \t]/ { h = tolower($0); sub(/^##[ \t]+/, "", h); sub(/[ \t]+$/, "", h); sect = 0
      for (i = 1; i <= nw; i++) if (h == W[i] || index(h, W[i] " (") == 1) sect = 1
      next }
    sect { print }'
}

# _qav_ac_section_lines — stdin's lines under the card's acceptance criteria: '## Acceptance Criteria', and a
# refactor card's '## Behaviors Preserved', which that card's QA Verdict grades as its AC.
_qav_ac_section_lines() { _qav_section_lines 'acceptance criteria' 'behaviors preserved'; }

# _qav_ac_stray_bullets <body> — what in the acceptance-criteria section (_qav_ac_section_lines) the QA gate cannot grade one for one,
# one per line, trimmed: a checklist line (any marker, any indent) that is not id-shaped, an id directly
# followed by '-' and an alphanumeric, and an id two lines share ('<id> (on more than one line)').
# A bullet struck through completely ('- [ ] ~~AC3 — …~~', optionally ending '[decision: D-NN]') is a
# recorded removal, not a stray.
_qav_ac_stray_bullets() {
  local cand dup
  cand="$(printf '%s\n' "$1" | _qav_ac_section_lines \
    | { grep -E '^[[:space:]]*(>[[:space:]]*)*([-*+]|[0-9]+[.)])[[:space:]]+\[[ xX]\]' || true; } \
    | { grep -vE '\[[ xX]\][[:space:]]+~~([^~]|~[^~])*~~[[:space:]]*(\[decision:[^]]*\][[:space:]]*)?$' || true; })"
  dup="$(_qav_ac_idlines "$1" | sed -E "s/^${KIT_AC_LEAD}//; s/${KIT_AC_SEP}.*\$//" | sort | uniq -d)"
  {
    printf '%s\n' "$cand" | { grep -vE "^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}" || true; }
    printf '%s\n' "$cand" | { grep -E "^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]" || true; }
    [ -z "$dup" ] || printf '%s\n' "$dup" | sed 's/$/ (on more than one line)/'
  } | { grep . || true; } | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | cut -c1-80
}

# _qav_ac_removal_cited <card-file> <body> <id> <id-shape> <scratch> <old-card-file> — success when AC
# <id>, gone from <body>, has its removal cited: a '[decision: D-NN]' on a struck bullet of <body> that
# names it, or on a line of the card's '## Activity' that names it, in either case a line the card did
# NOT hold when it left 'todo/' (<old-card-file>). A citation elsewhere on the card, or one written
# before the removal, does not cover it.
_qav_ac_removal_cited() {
  local file="$1" body="$2" id="$3" shape="$4" scratch="$5" old="$6"
  [ -n "$scratch" ] && [ -f "$old" ] || return 1   # return-class: predicate
  {
    printf '%s\n' "$body" | tr -d '\r' | { grep -E "\[[ xX]\][[:space:]]+~~[[:space:]]*${id}([^A-Za-z0-9]|\$)" || true; }
    _qav_section_lines 'activity' < "$file" | { grep -E "(^|[^A-Za-z0-9])${id}([^A-Za-z0-9]|\$)" || true; }
  } | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//' | { grep -vxFf "$old" || true; } > "$scratch"
  [ -n "$(kit_decisions_cited "$scratch" "$shape")" ]   # return-class: predicate
}

# _qav_ac_bullet_text <body> <id> — the NORMALISED text of AC <id>'s own checklist LINE (the part after its
# separator), or empty if <id> has no bullet in <body> outside the cut's fences and comments (_qav_cut_flags). Normalised so a pure separator/whitespace reformat
# (em-dash <-> hyphen <-> colon, a run of spaces, trailing whitespace) compares equal. This is where a
# '[decision: D-NN]' must sit to answer a change; what is COMPARED is _qav_ac_bullet_block's.
_qav_ac_bullet_text() {
  local body="$1" id="$2" _line _text
  _line="$(printf '%s\n' "$body" | _qav_cut_comments bullets | KAB_FX="$(_qav_cut_flags "$body")" LC_ALL=C awk '{ v = substr(ENVIRON["KAB_FX"], NR, 1); if (v != "c" && int(v / 2) % 2 == 0) print }' \
    | grep -E "^${KIT_AC_LEAD}${id}${KIT_AC_SEP}" | head -1)"   # the lines the cut leaves unfenced and outside a comment
  [ -n "$_line" ] || return 0
  _text="$(printf '%s' "$_line" | sed -E "s/^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}[[:space:]]*//")"
  printf '%s' "$_text" | tr -s '[:space:]' ' ' | sed -E 's/^ //; s/ $//'
}

# _qav_ac_bullet_block <body> <id> — the NORMALISED text of AC <id>'s whole list item, which is what the freeze
# compares: its checklist line, then every line that belongs to the item as CommonMark holds them. A line is in
# the item while it is indented to the item's text, a blank line included when more such lines follow; nested
# items (a '- [ ] step' under it) and fences (the comment cut's, _qav_cut_flags, whatever their depth) belong to it; a quoted AC
# keeps the lines under the same '>' markers. A lazy line, one that is not indented that far, still belongs when
# it directly continues a paragraph and would not open anything on its own: a list item, a heading, a thematic
# break, a quote, an HTML block start (a comment block, '<div>', '<pre>'; '<span>' cannot interrupt) or a fence. A list item that interrupts is a bullet, a '1.' or '1)', or, under an ordered AC, a
# sibling of its own list (same delimiter, any number: it is the list's next item); any other numbered line is read
# as text of the item, so a change to it is a change to the AC. Whatever ends the item ends the
# text: a line indented less, a sibling item, a blank line followed by such a line. A carriage return is
# whitespace and an HTML comment under the checklist line is text, so adding one is a change; a checklist line that
# itself starts inside a comment begins no item (_qav_cut_flags's 'c'), and one a comment stands before is read from
# its '- [ ]' on. Empty if <id> has no bullet.
_qav_ac_bullet_block() { _qav_ac_bullet_read "$1" "$2" text; }

# _qav_ac_bullet_linenos <body> <id> — the line numbers of those lines, space-separated: the lines of <body> that
# _qav_ac_bullet_block reads, the checklist line first. Nothing if <id> has no bullet.
_qav_ac_bullet_linenos() { _qav_ac_bullet_read "$1" "$2" lines; }

_qav_ac_bullet_read() {
  local body="$1" id="$2" mode="$3"
  printf '%s\n' "$body" | _qav_cut_comments bullets | KAB_FX="$(_qav_cut_flags "$body")" KAB_MODE="$mode" KAB_START="^${KIT_AC_LEAD}${id}${KIT_AC_SEP}" KAB_LEAD="^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*${KIT_AC_SEP}[[:space:]]*" \
    LC_ALL=C awk "$_QAV_FENCE_FN$_QAV_HTML_FN"'
      function ordsib(s, d) {
        if (!match(s, /^[ \t]*[0-9]+[.)]/) || substr(s, RSTART + RLENGTH - 1, 1) != d) return 0
        return substr(s, RSTART + RLENGTH) ~ /^([ \t]|$)/
      }
      BEGIN { start = ENVIRON["KAB_START"]; lead = ENVIRON["KAB_LEAD"]; mode = ENVIRON["KAB_MODE"]; fxs = ENVIRON["KAB_FX"] }
      fin { next }
      { line = $0; sub(/\r$/, "", line) }
      !on {
        if (substr(fxs, NR, 1) == "c") next   # inside a comment: no bullet and no container
        if (fence_line(line)) next
        if (isfm) next
        if (line ~ start) { on = 1; base = isp; aid = iser[isp]; t = line; sub(lead, "", t); ln = NR; para = 1; adel = ""
          if (match(ps, /^[ \t]*[0-9]+[.)]/)) adel = substr(ps, RSTART + RLENGTH - 1, 1) }
        next }
      {
        fence_parse(line)
        if (pblank) { fence_line(line); pend = 1; next }
        if (fch == "" && !pend && para && pd <= qd && !(adel != "" && pd == qd && ordsib(ps, adel)) && (pd < qd || (isp > 0 && iq[isp] == pd && pind < icol[isp])) && (pind - (isp > 0 && iq[isp] == pd ? icol[isp] : 0) > 3 || !(ps ~ /^[ \t]*(#|>|[-*+]([ \t]|$)|1[.)]([ \t]|$)|```|~~~)/ || html_start(ps) || is_hr(ps)))) {
          t = t " " line; ln = ln " " NR; next }
        r = fence_line(line)
        if (isp < base || iser[base] != aid) { fin = 1; next }
        t = t " " line; ln = ln " " NR
        para = (r || is_hr(ps) || html_start(ps) || ps ~ /^[ \t]*(#+([ \t]|$)|=+[ \t]*$)/ ? 0 : 1); pend = 0 }
      END { if (on) print (mode == "lines" ? ln : t) }' \
    | tr -s '[:space:]' ' ' | sed -E 's/^ //; s/ $//'
}

# _qav_is_placeholder <normalised-cell> — true if <normalised-cell> (already lower-cased, with
# backticks and outer whitespace stripped) is empty or one of KIT_QAV_PLACEHOLDER_RE's forms.
_qav_is_placeholder() {
  [ -z "$1" ] && return 0
  printf '%s' "$1" | grep -qE "$KIT_QAV_PLACEHOLDER_RE"
}

# _qav_squeeze <text> — <text> whitespace-normalised: runs of whitespace collapsed to one space,
# outer whitespace trimmed. The one normalisation a quote is measured and matched under.
_qav_squeeze() {
  printf '%s' "$1" | tr -s '[:space:]' ' ' | sed -E 's/^ //; s/ $//'
}

# _qav_ptr_rev <path> <rev> <trunk-rev> <code globs> — sets _QAV_PTR_REV to the revision a verdict pointer into <path> is read at:
# <rev>, the branch being landed, when <path> matches one of <code globs> (one a line: the `E|` entries of the trunk's CODE_GLOBS),
# or when <code globs> is empty (CODE_GLOBS undeclared or declared empty: nothing tells code from a record, so every pointer is
# read at <rev>, as before); otherwise <trunk-rev>. A path with a `.` or `..` component is read at <trunk-rev> whatever it matches. The code-vs-metadata rule puts every path that is not code on the trunk, where QA commits its
# evidence after Dev's push, so a branch cut before that commit does not hold it. A record is read at the trunk first, always: one that
# does not hold there (its path, its line or a quote) is read at <rev> when the card's own branch changed that path (_qav_branch_shows),
# since metadata the code makes true rides the code commit (process/MANUAL.md § The code-vs-metadata rule). Matched
# with `case` against the path from the repository root, as the pre-commit hook matches it. Sets a variable, never prints: it runs
# once per pointer.
_qav_ptr_rev() {
  local _g
  _QAV_PTR_REV="$2"
  [ -n "$4" ] || return 0
  # A path spelled with a `.` or `..` component (`./src/x`, `docs/../src/x`) could match a code glob as written and name another
  # file as git resolves it: it is no path from the repository root, so it is read as a record, at the trunk.
  case "/$1/" in */./*|*/../*) _QAV_PTR_REV="$3"; return 0 ;; esac
  while IFS= read -r _g; do
    [ -n "$_g" ] || continue
    # shellcheck disable=SC2254 # the glob is the pattern
    case "$1" in $_g) return 0 ;; esac
  done <<< "$4"
  _QAV_PTR_REV="$3"
}

# _qav_branch_shows <repo> <path> <rev> <trunk-rev> <range, or N for a name> <pointer's quotes, one a line> — true if a record pointer that does
# not hold at <trunk-rev> holds at <rev>, and <rev>'s own commits (merge base to <rev>) changed <path>. A pointer holds when the path is a file,
# the range is in it (or the name, the first quote, occurs once) and every quote given is found there and is long enough or the whole range:
# _qav_cell_events gives a `test` or `file:line` row's quotes together, and in a row of another kind asks for each alone, then for none.
# <rev> given as `HEAD` is the pre-commit hook's check of a hand move, which lands no branch: never true.
_qav_ptr_holds() {   # <repo> <rev> <path> <range|N> <quotes>
  local _lo _hi _n _q _first=1
  [ "$(git -C "$1" cat-file -t "${2}:${3}" 2>/dev/null)" = blob ] || return 1   # return-class: predicate
  if [ "$4" != N ]; then
    _lo="${4%-*}"; _hi="${4#*-}"
    _n="$(git -C "$1" show "${2}:${3}" 2>/dev/null | LC_ALL=C awk 'END { print NR }')"
    { [ "$_lo" -ge 1 ] && [ "$_hi" -ge "$_lo" ] && [ "$_hi" -le "$_n" ]; } 2>/dev/null || return 1   # return-class: predicate
  fi
  while IFS= read -r _q; do
    [ -n "$_q" ] || continue
    if [ "$4" = N ] && [ "$_first" -eq 1 ]; then
      _n="$(_qav_name_lines "$1" "$2" "$3" "$_q")"; [ "${_n% *}" -eq 1 ] || return 1   # return-class: predicate
      _lo="${_n#* }"; _hi="$_lo"; _first=0
    fi
    _qav_quote_in_range "$1" "$2" "$3" "$_lo" "$_hi" "$_q" || return 1   # return-class: predicate
    _q="$(_qav_squeeze "$_q")"
    [ "${#_q}" -ge "$KIT_QAV_MIN_QUOTE" ] || [ "$(_qav_range_text "$1" "$2" "$3" "$_lo" "$_hi")" = "$_q" ] || return 1   # return-class: predicate
  done <<< "$5"
}
_qav_branch_shows() {
  local _base _rc=0
  [ "$3" != HEAD ] && [ "${_qav_hand:-0}" -eq 0 ] || return 1   # return-class: predicate
  ! _qav_ptr_holds "$1" "$4" "$2" "$5" "$6" || return 1   # return-class: predicate
  _base="$(git -C "$1" merge-base "$4" "$3" 2>/dev/null)" || return 1   # return-class: predicate
  GIT_LITERAL_PATHSPECS=1 git -C "$1" diff --quiet "$_base" "$3" -- "$2" >/dev/null 2>&1 || _rc=$?
  [ "$_rc" -eq 1 ] && _qav_ptr_holds "$1" "$3" "$2" "$5" "$6"
}

# _qav_cell_events <repo> <rev> <cell> [<kind> [<trunk-rev> <code globs>]] — <cell> read left to right, one event per line, in the order
# written: `P <path:line> OK <lo> <hi>` (`OKB` for a record read at <rev> by _qav_branch_shows) or `P <path:line> BAD <why>` for each path:line/path:a-b
# token outside double quotes (checked at the revision _qav_ptr_rev names for its path, <rev> when no <code globs> are given:
# git cat-file for existence, a line count for range), and `Q <text>` for each non-blank double-quoted string that is a pointer's quote: the first
# one after the pointer, then each that follows the previous quote with only whitespace or `;` between
# (`"a" "b"`, `"a"; "b"`). `\"` inside a quote is a double quote of the quoted text. Any other
# double-quoted string is prose and is not read. A quote belongs to
# the pointer before it; one before every pointer is kept, for the caller to refuse.
# In a `test` row (<kind>), a test named in place of a line, `path:"name"` (the quote right after the
# colon), is one pointer when it opens the cell or follows a `;`: the name must occur once in the file
# (_qav_name_lines). It is read as `P path:"name" OK <n> <n>` then `Q name`, so the quote checks run on
# it as on any other. In every other row, and anywhere else in a test row, `word:"` is prose as before.
_qav_cell_events() {
  local repo="$1" tip="$2" cell="$3" kind="${4:-}" trunk="${5:-$2}" globs="${6:-}" rev _nm=0 _kind _tok _path _range _lo _hi _nlines _name _tk _count _first _all _at=0 _ok _qs _q
  [ "$kind" != test ] || _nm=1
  # _qav_ev_rev <path> <range|N> [<name>] — sets rev and _ok for the pointer on line _at of _all, whose quotes are the Q lines right after it
  _qav_ev_rev() {
    _qav_ptr_rev "$1" "$tip" "$trunk" "$globs"; rev="$_QAV_PTR_REV"; _ok=OK
    [ "$rev" != "$tip" ] || return 0
    case "/$1/" in */./*|*/../*) return 0 ;; esac
    _qs="${3:-}${3:+$'\n'}$(printf '%s\n' "$_all" | LC_ALL=C awk -v n="$_at" 'NR > n { if (!/^Q /) exit; print substr($0, 3) }')"
    case "$kind" in
      test|file:line) if _qav_branch_shows "$repo" "$1" "$tip" "$trunk" "$2" "$_qs"; then rev="$tip"; _ok=OKB; fi; return 0 ;;
    esac
    # A row of another kind owes no quote, so one may be a note: the tip is asked for each quote alone (a line the gate re-read, for the
    # observed row), then for the path and the range alone.
    while IFS= read -r _q; do
      if _qav_branch_shows "$repo" "$1" "$tip" "$trunk" "$2" "$_q"; then rev="$tip"; _ok=OKB; break; fi
    done <<< "${_qs}${_qs:+$'\n'}"
    return 0
  }
  _all="$(printf '%s\n' "$cell" | LC_ALL=C awk -v nm="$_nm" '{
    gsub(/\\"/, "\001")
    n = split($0, part, "\"")
    ptr = 0; state = "fresh"; pend = ""
    for (i = 1; i <= n; i++) {
      if (i % 2 == 0 && i < n) {
        q = part[i]; gsub(/^[ \t]+|[ \t]+$/, "", q); gsub(/\001/, "\"", q)
        if (pend != "") { if (q != "") print "N " pend " " q; pend = ""; state = "quoted"; continue }
        if (!ptr) { if (q != "") print "Q " q; continue }
        if (state == "prose") continue
        if (q != "") { print "Q " q; state = "quoted" }
      } else {
        s = part[i]; found = 0
        while (match(s, /[^[:space:]`"(),]+:[0-9]+(-[0-9]+)?/)) {
          t = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
          # A URL is no pointer: a token that is exactly <scheme>://<host>:<port>, after any run of characters no path starts
          # with (<, [, a quote, *). A token runs to its last :digits, so anything glued to a URL makes the token something
          # else, which is read, and refused, never skipped with a pointer inside it: "src/x.js:99;http://h:1" starts with
          # a path, and in "http://h;src/x.js:3" the :3 is not the port of the host.
          if (t ~ /^[^A-Za-z0-9._\/-]*[A-Za-z][A-Za-z0-9+.-]*:\/\/([A-Za-z0-9._~%@:+-]*|\[[0-9A-Fa-f:.]*\]):[0-9]+(-[0-9]+)?$/) continue
          print "P " t
          found = 1
        }
        if (nm && i + 1 < n && match(s, /[^[:space:]`"(),]+:$/)) {
          pre = substr(s, 1, RSTART - 1)
          if (pre ~ /;[ \t]*$/ || (i == 1 && !found && pre ~ /^[ \t]*$/)) { pend = substr(s, RSTART, RLENGTH - 1); found = 1 }
        }
        if (found) { ptr = 1; state = "fresh" }
        else if (state == "quoted" && part[i] !~ /^[ \t;]*$/) state = "prose"
      }
    }
  }')"
  while IFS=' ' read -r _kind _tok; do
    _at=$((_at + 1))
    [ -n "$_kind" ] || continue
    if [ "$_kind" = Q ]; then
      printf 'Q %s\n' "$_tok"
      continue
    fi
    if [ "$_kind" = N ]; then
      _path="${_tok%% *}"; _name="$(_qav_squeeze "${_tok#* }")"
      _qav_ev_rev "$_path" N "$_name"
      _tk="${_name// /$'\001'}"   # the token carries no space; the reader of the event puts them back
      if ! git -C "$repo" cat-file -e "${rev}:${_path}" 2>/dev/null; then
        printf 'P %s:"%s" BAD %s\n' "$_path" "$_tk" "the test name's file does not exist at ${rev}"
        continue
      fi
      if [ "$(git -C "$repo" cat-file -t "${rev}:${_path}" 2>/dev/null)" != blob ]; then
        printf 'P %s:"%s" BAD %s\n' "$_path" "$_tk" "the test name's path is a directory, not a file, at ${rev}"
        continue
      fi
      read -r _count _first <<< "$(_qav_name_lines "$repo" "$rev" "$_path" "$_name")"
      if [ "$_count" -eq 1 ]; then
        printf 'P %s:"%s" %s %s %s\nQ %s\n' "$_path" "$_tk" "$_ok" "$_first" "$_first" "$_name"
      elif [ "$_count" -eq 0 ]; then
        printf 'P %s:"%s" BAD %s\n' "$_path" "$_tk" "the test name is not in ${_path} at ${rev}"
      else
        printf 'P %s:"%s" BAD %s\n' "$_path" "$_tk" "the test name is in ${_path} ${_count} times at ${rev}, and a name must occur exactly once"
      fi
      continue
    fi
    _path="${_tok%%:*}"
    _range="${_tok#*:}"
    _qav_ev_rev "$_path" "$_range"
    case "$_range" in
      *-*) _lo="${_range%-*}"; _hi="${_range#*-}" ;;
      *)   _lo="$_range"; _hi="$_range" ;;
    esac
    if ! git -C "$repo" cat-file -e "${rev}:${_path}" 2>/dev/null; then
      printf 'P %s BAD %s\n' "$_tok" "does not exist at ${rev}"
      continue
    fi
    if [ "$(git -C "$repo" cat-file -t "${rev}:${_path}" 2>/dev/null)" != blob ]; then
      printf 'P %s BAD %s\n' "$_tok" "${_path} is a directory, not a file, at ${rev}"
      continue
    fi
    # awk counts a last line with no final newline, as sed -n (which reads the quote's range) prints it.
    _nlines="$(git -C "$repo" show "${rev}:${_path}" 2>/dev/null | LC_ALL=C awk 'END { print NR }')"
    if [ -z "$_lo" ] || [ -z "$_hi" ] || ! [ "$_lo" -ge 1 ] 2>/dev/null || ! [ "$_hi" -ge "$_lo" ] 2>/dev/null; then
      printf 'P %s BAD %s\n' "$_tok" "malformed line range"
    elif [ "$_hi" -gt "$_nlines" ]; then
      printf 'P %s BAD %s\n' "$_tok" "line ${_hi} is past ${_path}'s ${_nlines} line(s) at ${rev}"
    else
      printf 'P %s %s %s %s\n' "$_tok" "$_ok" "$_lo" "$_hi"
    fi
  done <<< "$_all"
}

# _qav_artifact_events <repo> <trunk-rev> <card-id> <cell> — an `artifact` row's pointer cell, read as
# `<path> <full blob sha>` pairs (quoted prose, `path:line` tokens and `;`/`,` set aside: the other
# readers own those; _qav_artifact_toks is the one reading of them), each checked at <trunk-rev>. One event per line:
#   `MALFORMED <why>` the cell holds no pair, a path with no sha after it, or a sha that is not hex: <why> names the token;
#   `SELF <path>`    the path is the card's own file;
#   `BAD <why>`      the path is not a file at <trunk-rev>, or the sha is not that blob's full sha.
# Nothing is printed for a pair that resolves.
# A `\"` inside a quoted note is a double quote of the note, as in a pointer's quote (_qav_cell_events): it is held as
# \001 while the quotes are paired, so it neither ends the note nor shifts the pairing of the quotes after it, and one
# outside a note is put back as typed, so a token spelled with it is read as spelled (and refused), never as the path without it.
_qav_artifact_toks() {
  local re='^[^[:space:]]+:[0-9]+(-[0-9]+)?$' tok so=$'\001'
  local -a all=()
  read -ra all <<< "$(printf '%s' "$1" | LC_ALL=C sed -E 's/\\"/'"$so"'/g; s/"[^"]*"//g; s/'"$so"'/\\"/g' | tr ';,' '  ')"
  for tok in ${all[@]+"${all[@]}"}; do
    [[ "$tok" =~ $re ]] || printf '%s\n' "$tok"
  done
}
_qav_artifact_events() {
  local repo="$1" trunk="$2" id="$3" cell="$4"
  local tok i=0 n=0 path sha blob
  local -a toks=()
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    toks[n]="$tok"; n=$((n+1))
  done <<< "$(_qav_artifact_toks "$cell")"
  if [ "$n" -eq 0 ]; then printf "MALFORMED the cell holds no '<path> <full blob sha>' pair\n"; return 0; fi
  while [ "$i" -lt "$n" ]; do
    if [ $((i+1)) -ge "$n" ]; then printf "MALFORMED '%s' has no blob sha after it\n" "${toks[i]}"; return 0; fi
    sha="$(printf '%s' "${toks[i+1]}" | tr '[:upper:]' '[:lower:]')"
    case "$sha" in *[!0-9a-f]*) printf "MALFORMED '%s' (after '%s') is not a hex blob sha\n" "${toks[i+1]}" "${toks[i]}"; return 0 ;; esac
    i=$((i+2))
  done
  i=0
  while [ "$i" -lt "$n" ]; do
    path="${toks[i]}"; sha="$(printf '%s' "${toks[i+1]}" | tr '[:upper:]' '[:lower:]')"; i=$((i+2))
    if _qav_is_own_card "$path" "$id"; then printf 'SELF %s\n' "$path"; continue; fi
    case "$path" in
      /*|./*|../*|*/../*|*/..) printf 'BAD %s\n' "${path} is not a path from the repository root"; continue ;;
    esac
    blob="$(git -C "$repo" rev-parse --verify --quiet "${trunk}:${path}" 2>/dev/null || true)"
    if [ -z "$blob" ]; then
      printf 'BAD %s\n' "${path} does not exist at ${trunk}"
    elif [ "$(git -C "$repo" cat-file -t "$blob" 2>/dev/null)" != blob ]; then
      printf 'BAD %s\n' "${path} is not a file at ${trunk}"
    elif [ "$sha" = "$blob" ]; then
      :
    elif [ "${blob#"$sha"}" != "$blob" ]; then
      printf 'BAD %s\n' "${path}: the sha is not the full ${#blob}-character blob sha"
    else
      printf 'BAD %s\n' "${path}: the sha does not match the file at ${trunk}"
    fi
  done
}

# _qav_ruling_v2 <block file> — true when the block is a v2 question (process/contracts/ask.md § 5a), by lib/pm-field.sh's kit_question_is_v2, the test kit_answer_present makes. A v1 block is read by _qav_ruling_events' own path, as it always was.
_qav_ruling_v2() {
  command -v kit_question_is_v2 >/dev/null 2>&1 || return 2   # return-class: internal (kit_qa_verdict_check refuses a ruling row first, qa-verdict-library-mixed)
  kit_question_is_v2 "$1"
}

# _qav_ruling_v2_events <block file> <path> <card-id> — a v2 question read for the points THIS card parks. Prints `NOTMINE [<cards it parks>]` when no Parks line names the card,
# nothing when every point it parks is answered, and otherwise one `RBAD <kind> <text>` per point that is not (kind: open, habit, ambiguous, wrongid, unlisted).
# The Parks lines are read only above `**Question:**` (ask.sh writes them there, so one quoted in the question's text is no line), each `<card> [(P<n>)]`, compared whole; a card's
# points are the union of its lines, and a line with no `(P<n>)` parks on every point. Each point's state is kit_answer_state's, never re-derived here.
_qav_ruling_v2_events() {
  local blk="$1" path="$2" id="$3" plines pl pid ppt all="" want="" seen="" bad="" states st lbl qid hid nlab k
  plines="$(tr -d '\r' < "$blk" | LC_ALL=C awk '/^\*\*Question:\*\*/ { exit } /^\*\*Parks card:\*\*/ { s = $0; sub(/^\*\*Parks card:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s); print s }')"
  while IFS= read -r pl; do
    [ -n "$pl" ] || continue
    pid="${pl%%[[:space:]]*}"
    if [ "$pid" != "$id" ]; then seen="${seen:+$seen, }$pl"; continue; fi
    # after the card: nothing (every point) or exactly `(P<n>)`; anything else names no point this file can read, and is refused rather than read as none
    ppt="${pl#"$pid"}"; ppt="${ppt#"${ppt%%[![:space:]]*}"}"
    if [ -z "$ppt" ]; then all=1
    elif [[ "$ppt" =~ ^\((P[0-9]+)\)$ ]]; then want="${want}${want:+ }${BASH_REMATCH[1]}"
    else bad="${bad}${bad:+, }${ppt}"; fi
  done <<PARKS_EOF
$plines
PARKS_EOF
  if [ -n "$bad" ]; then printf 'RBAD malformed %s\n' "${path} parks ${id} on a point it cannot read: ${bad} is malformed (a Parks line names the card alone, for every point, or one point as (P<n>))"; return 0; fi
  if [ -z "$all$want" ]; then printf 'NOTMINE%s\n' "${seen:+ $seen}"; return 0; fi
  states="$(kit_answer_state "$blk")" || { printf 'RBAD open %s\n' "${path} could not be read as a question"; return 0; }
  nlab="$(printf '%s\n' "$states" | awk 'NF' | wc -l | tr -d ' ')"
  [ -z "$all" ] || want="$(printf '%s\n' "$states" | awk -F'\t' 'NF { printf "%s%s", (n++ ? " " : ""), $1 }')"
  # A block appended below the skeleton with no id (the v1 habit) leaves every point open: say so, rather than that the points are unanswered.
  qid="$(tr -d '\r' < "$blk" | LC_ALL=C awk '/^\*\*Question id:\*\*/ { s = $0; sub(/^\*\*Question id:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s); print s; exit }')"
  hid="$(tr -d '\r' < "$blk" | LC_ALL=C awk '/^\*\*To answer:\*\*/ { h = "" } /^\*\*Answer/ { h = $0 } END { print h }')"
  # each label is P<n> (validated above, or kit_answer_state's own); read one a line, never word-split, so nothing in it is globbed
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    st="$(printf '%s\n' "$states" | awk -F'\t' -v l="$k" '$1 == l { print $2; exit }')"
    case "$st" in
      answered) : ;;
      "") printf 'RBAD unlisted %s\n' "${path} parks ${id} on ${k}, which the question does not list (its points: $(printf '%s\n' "$states" | awk -F'\t' 'NF { printf "%s%s", (n++ ? ", " : ""), $1 }'))" ;;
      ambiguous) printf 'RBAD ambiguous %s\n' "${path} is ambiguous for ${k}, which parks ${id}: its answer block holds text on no point's line, and the question has ${nlab} points" ;;
      wrong-id) printf 'RBAD wrongid %s\n' "${path}'s answer block answers another question (its header does not name this file's id, ${qid}), so it rules nothing here" ;;
      *) case "${hid#\*\*Answer}" in
           *"**"*) case "$hid" in *" to ${qid}"*) printf 'RBAD open %s\n' "${path}: ${k} is open, and it parks ${id} (its line in the answer block is blank or still the placeholder)" ;;
                     *) printf 'RBAD habit %s\n' "${path}: its last **Answer block names no question id, so it is no answer to ${qid}, and ${k}, which parks ${id}, is open" ;; esac ;;
           *) printf 'RBAD open %s\n' "${path}: ${k} is open, and it parks ${id} (no closed answer block)" ;;
         esac ;;
    esac
  done <<WANT_EOF
$(printf '%s\n' "$want" | tr ' ' '\n')
WANT_EOF
}

# _qav_ruling_events <repo> <trunk-rev> <card-id> <cell> — a `ruling` row's pointer cell: `<question file> <full blob sha>` pairs, read as an artifact row's are (the file on the trunk, at that
# blob: a file only the branch holds, or an answered file edited after the row named its blob, is not read), and then each file is read for what makes it a ruling. One event per line,
# the artifact reader's `MALFORMED`, `SELF` and `BAD`, and `BAD` again for a file that:
#   is not in the question channel PROJECT.md declares (the directory scripts/ask.sh writes to), or is read where the project declares none or declares one FILE (answers are added at the end of
#   the file, so none can be tied to its question: the refusal names a directory channel as the route);
#   holds no `# Question from` heading (not the shape scripts/ask.sh writes, so no block can be told from another);
#   holds more than one `# Question from` block (ask.sh writes one to a file; an answer added at the end of a file is the last question's by position whichever it is for);
#   holds no question that parks THIS card on its own `**Parks card:**` line (compared whole: a card id that is a prefix of another is not the other);
#   holds, for this card, a question with no answer: the answer is the one below that question's own `**To answer:**` line (lib/pm-field.sh's kit_answer_present), closed
#   (`**Answer (<date>, <who>):**`), with text in it that is not a placeholder (kit_pm_blank: `<the answer>`, TBD).
# A file is split at its `# Question from` headings and the block read alone, so a `**Parks card:**` line inside an HTML comment is not read; a file of more than one block is refused before
# any is read.
# A v2 question (process/contracts/ask.md § 5a) is read by _qav_ruling_v2_events instead of the Parks and Answer reading here.
# The gate cannot see WHO typed an Answer block (seats land the principal's text); it reads that the question was asked for this card, answered, and committed on the trunk at the blob cited.
_qav_ruling_events() {
  local repo="$1" trunk="$2" id="$3" cell="$4" ev tok i=0 n=0 path body tmp pm line ctok chan_dir="" chan_file="" chan_bad="" why wrc kind blk parks mine seen text nq v2out
  local -a toks=()
  ev="$(_qav_artifact_events "$repo" "$trunk" "$id" "$cell")"
  if [ -n "$ev" ]; then printf '%s\n' "$ev"; return 0; fi
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    toks[n]="$tok"; n=$((n+1))
  done <<< "$(_qav_artifact_toks "$cell")"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/qav-ruling.XXXXXX" 2>/dev/null)" || { printf 'BAD %s\n' "a ruling row could not be read (no scratch directory); free disk space or make TMPDIR writable, then run it again"; return 0; }
  # THE CHANNEL: the line scripts/ask.sh and check-board.sh read, read here at the trunk, so a file this project's principal was never asked in is not a ruling
  git -C "$repo" show "${trunk}:PROJECT.md" > "$tmp/PROJECT.md" 2>/dev/null || : > "$tmp/PROJECT.md"
  line="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$tmp/PROJECT.md")"
  if ! kit_pm_blank "$line"; then
    ctok="$(kit_pm_channel_token "$line")"
    kind="$(git -C "$repo" cat-file -t "${trunk}:${ctok%/}" 2>/dev/null || true)"
    if [ -z "$kind" ]; then why="${ctok#./}"; if [ "$(git -C "$repo" cat-file -t "${trunk}:${why%%/*}" 2>/dev/null || true)" = tree ]; then kind=under; fi; fi
    wrc=0; why="$(kit_pm_channel_class "$ctok" "$kind")" || wrc=$?
    case "$wrc" in 0) chan_dir="$why" ;; 2) chan_file="$ctok" ;; *) chan_bad="$why" ;; esac
  fi
  while [ "$i" -lt "$n" ]; do
    path="${toks[i]}"; i=$((i+2))
    if [ -n "$chan_bad" ]; then
      printf 'BAD %s\n' "${path} cannot be read as a ruling: ${chan_bad} (PROJECT.md § Who answers when nobody is watching, \"Their channel\"), so no file is one this project's principal was asked in; the project's owner writes the line with one directory, ending in a slash: dev/questions/"; continue
    fi
    if [ -z "$chan_dir$chan_file" ]; then
      printf 'BAD %s\n' "${path} cannot be read as a ruling: PROJECT.md declares no question channel (§ Who answers when nobody is watching, \"Their channel\"), so no file is one this project's principal was asked in"; continue
    fi
    if [ -n "$chan_file" ]; then
      # A channel that is one file: every question's `**To answer:**` line says to add the answer at the very end of the file, so the answers of several questions all land in the last
      # question's block and none can be tied to its own (check-board.sh's answered-question arm says the same). Nothing is guessed: no ruling is read from such a channel.
      printf 'BAD %s\n' "${path} cannot be read as a ruling: the question channel PROJECT.md declares (${chan_file}) is one file, and an answer in it is added at the very end whichever question it is for, so no answer can be tied to a question; ask in a directory channel (dev/questions/, one file per question)"; continue
    fi
    case "$path" in "$chan_dir"/*) : ;; *) printf 'BAD %s\n' "${path} is not in the question channel PROJECT.md declares (${chan_dir}/): a ruling answers a question asked there"; continue ;; esac
    body="$(git -C "$repo" show "${trunk}:${path}" 2>/dev/null || true)"
    rm -f "$tmp"/q.* "$tmp/unclosed"
    # split at the heading scripts/ask.sh writes; a `<!-- -->` span is dropped first, so a Parks line quoted inside one is no line
    # ('<!-->' and '<!--->' are whole, empty comments: they close where they open; a comment closes at '-->' or '--!>').
    # A `<!--` with no `-->` or `--!>` after it would drop every line below it (the Answer block among them), where the board's answer reader
    # (kit_answer_state), which strips no comment, reads them: the file is refused by name instead (`unclosed`), so the two never disagree.
    printf '%s\n' "$body" | LC_ALL=C awk -v dir="$tmp" '
      { line = $0; out = ""
        while (1) {
          if (incom) { if (!match(line, /--!?>/)) { line = ""; break }; line = substr(line, RSTART + RLENGTH); incom = 0 }
          p = index(line, "<!--"); if (!p) { out = out line; break }
          out = out substr(line, 1, p - 1); line = substr(line, p + 4)
          if (line ~ /^-?>/) { line = substr(line, (substr(line, 1, 1) == ">") ? 2 : 3); continue }
          incom = 1 }
        line = out
        if (line ~ /^# Question from /) { nb++; f = dir "/q." nb }
        if (nb > 0) print line > f }
      END { if (incom) print "" > (dir "/unclosed") }'
    if [ -f "$tmp/unclosed" ]; then
      printf 'BAD %s\n' "${path} has a \`<!--\` with no \`-->\` or \`--!>\` after it, which would hide every line below it from the landing while the board still reads them: close the comment (or remove it), commit the file on the trunk, then cite its new blob"; continue
    fi
    if ! ls "$tmp"/q.* > /dev/null 2>&1; then
      printf 'BAD %s\n' "${path} has no \`# Question from\` heading, so it is not a question scripts/ask.sh wrote and no block of it can be read as the answer to this card's"; continue
    fi
    # ONE QUESTION A FILE: scripts/ask.sh writes one question to each file of a directory channel, and an answer is added at the very end of a file whichever question it is for, so
    # in a file of several none can be tied to its question (a hand-assembled file, or an old one-file channel moved into the directory). The per-block reader below stays the parser.
    nq="$(ls "$tmp"/q.* | wc -l | tr -d ' ')"
    if [ "$nq" -gt 1 ]; then
      printf 'BAD %s\n' "${path} holds ${nq} questions; scripts/ask.sh writes one question to a file, and an answer added at the end of a file is read as the last question's whichever it is for, so no answer can be tied to a question: split it, one question per file, each with its own answer below its own **To answer:** line, then cite the file for this card"; continue
    fi
    mine=0; seen=""
    for blk in "$tmp"/q.*; do
      if _qav_ruling_v2 "$blk"; then
        # v2 (process/contracts/ask.md § 5a): the points THIS card parks, read through kit_answer_state; mine/seen as below
        v2out="$(_qav_ruling_v2_events "$blk" "$path" "$id")"
        case "$v2out" in
          NOTMINE\ *) seen="${seen:+$seen, }${v2out#NOTMINE }" ;;
          NOTMINE) : ;;
          *) mine=$((mine+1)); [ -z "$v2out" ] || printf '%s\n' "$v2out" ;;
        esac
        continue
      fi
      parks="$(sed -n 's/^\*\*Parks card:\*\*[[:space:]]*//p' "$blk" | sed -n '1p' | tr -d '\r' | sed 's/[[:space:]]*$//')"
      if [ "$parks" != "$id" ]; then [ -z "$parks" ] || seen="${seen:+$seen, }$parks"; continue; fi
      mine=$((mine+1))
      # the answer is the block's last closed `**Answer (...)**` block below its own `**To answer:**` line, with text in it that is not a placeholder
      text=""
      if [ "$(kit_answer_present "$blk")" = 1 ]; then
        text="$(LC_ALL=C awk '
          /^\*\*To answer:\*\*/ { open = 1; on = 0; t = ""; next }
          open && /^\*\*Answer \([^)]*\)(:\*\*|\*\*:?)/ { on = 1; t = $0; sub(/^\*\*Answer \([^)]*\)(:\*\*|\*\*:?)/, "", t); next }
          open && /^\*\*Answer/ { on = 0; t = ""; next }
          on { t = t " " $0 }
          END { gsub(/[ \t\r]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t); print t }' "$blk")"
      fi
      if kit_pm_blank "$text"; then
        printf 'BAD %s\n' "${path} has no Answer block with an answer in it for the question that parks ${id} (a ruling is the principal's answer below that question's own **To answer:** line, closed, and not the template's placeholder; committed on the trunk)"
      fi
    done
    if [ "$mine" -eq 0 ]; then
      if [ -n "$seen" ]; then printf 'BAD %s\n' "${path} parks ${seen}, not this card ${id}: a ruling answers the question the card itself parked"
      else printf 'BAD %s\n' "${path} names no card on a **Parks card:** line, so it is not the answer to a question this card parked"; fi
    fi
  done
  rm -rf "$tmp"
}

# _qav_range_text <repo> <rev> <path> <lo> <hi> — <path>'s lines <lo>-<hi> at <rev>, whitespace-normalised
# and with backticks removed: the evidence cell is read without them, so the line must be too.
_qav_range_text() {
  _qav_squeeze "$(git -C "$1" show "${2}:${3}" 2>/dev/null | sed -n "${4},${5}p" | tr -d '`' | tr '\n' ' ')"
}

# _qav_quote_in_range <repo> <rev> <path> <lo> <hi> <quote> — true if <quote>, whitespace-
# normalised, is a substring of <path>'s lines <lo>-<hi> at <rev>, normalised the same way.
_qav_quote_in_range() {
  local _hay _needle
  _hay="$(_qav_range_text "$1" "$2" "$3" "$4" "$5")"
  _needle="$(_qav_squeeze "$6")"
  [ -n "$_needle" ] && case "$_hay" in *"$_needle"*) return 0 ;; esac
  return 1   # return-class: predicate
}

# _qav_name_lines <repo> <rev> <path> <text> — prints `<n> <line>`: how many times <text> occurs in <path>
# at <rev> (lines whitespace-normalised and backticks removed, as a quote is read; not across lines) and the
# first line it is on, 0 when it occurs nowhere. A test is named by <text> and found when n is 1.
_qav_name_lines() {
  git -C "$1" show "${2}:${3}" 2>/dev/null | tr -d '`' | NEEDLE="$4" LC_ALL=C awk '
    BEGIN { nd = ENVIRON["NEEDLE"]; gsub(/[[:space:]]+/, " ", nd); sub(/^ /, "", nd); sub(/ $/, "", nd) }
    nd != "" { s = $0; gsub(/[[:space:]]+/, " ", s)
      while ((p = index(s, nd)) > 0) { n++; if (n == 1) first = NR; s = substr(s, p + length(nd)) } }
    END { print n + 0, first + 0 }'
}

# _qav_is_own_card <path> <card-id> — true if <path> is the card's own file in any board column: a file
# under a progress/ directory named <card-id>-*.md. The card is found by its id, not by the caller's
# path, so a pointer is caught whichever column it was written in and whichever column the card is
# read from. A parent's id does not claim its slices' files.
_qav_is_own_card() {
  local _b="${1##*/}"
  case "$1" in progress/*|*/progress/*) : ;; *) return 1 ;; esac   # return-class: predicate
  case "$_b" in "${2}-"*.md) : ;; *) return 1 ;; esac   # return-class: predicate
  case "$2" in *-s[0-9]*) return 0 ;; esac
  case "$_b" in "${2}-s"[0-9]*-*) return 1 ;; esac   # return-class: predicate
  return 0
}

# kit_md_row_cell <row> <n> — the <n>th cell (1-based) of a markdown table row, outer whitespace
# trimmed. A pipe splits cells unless it is written `\|`, which is part of the cell and is
# returned as a plain `|`. The one reader of a verdict-table row's cells.
kit_md_row_cell() {
  printf '%s\n' "$1" | LC_ALL=C awk -v n="$2" '{
    k = 0; cur = ""; s = $0
    for (i = 1; i <= length(s); i++) {
      c = substr(s, i, 1)
      if (c == "\\" && substr(s, i + 1, 1) == "|") { cur = cur "|"; i++ }
      else if (c == "|") { cell[k++] = cur; cur = "" }
      else cur = cur c
    }
    cell[k] = cur
    v = cell[n]; gsub(/^[[:space:]]+|[[:space:]]+$/, "", v); print v
  }'
}

# kit_gate_run <repo> <tip> <kanban worktree> <tmp prefix> [options] — THE ONE MEASUREMENT of the quick gate: `scripts/verify.sh --quick` run in a
# fresh detached worktree at <tip>, prepared by the trunk's POST_MERGE_PREP, so an edit or an untracked file in the caller's checkout
# cannot green a red revision. Two callers state the question differently, the mover for the trunk tip at a move to qa_complete/ and the landing
# for the squash about to land, and each keeps its own refusal ids and texts; the measurement is this function's and nobody else's. The prep is
# read from the kanban worktree's HEAD, never its working tree: the landing has staged the branch's squash there, and a branch's own
# POST_MERGE_PREP must not prepare the tree that judges it.
#   --banner <text>         printed before the run; %TREE% is the worktree's path
#   --staged-banner <text>  printed (a line each, \n separated) instead when the trunk's runner judges the tip: where <tip> changes
#                           scripts/verify.sh, the kanban worktree's HEAD copy is staged beside it and runs in its place
#                           (a sibling file, because the runner roots itself at its own directory's parent). Without this option the tip's own runner runs.
#   --prep-line <text>      print this line before POST_MERGE_PREP runs, and let it and the runner print; otherwise both run quiet
#   --stub <cmd> <dir>      the test seam: <cmd> runs in <dir> in the runner's place, and nothing is measured (--stub-quiet silences it)
# It sets KIT_GATE_CLASS to pass, unavailable (no tree could be made), prep-failed (KIT_GATE_PREP_RC; the command in KIT_GATE_PREP_CMD and, for a
# quiet run, its last lines in KIT_GATE_PREP_TAIL), stage-failed, runner-absent (the tree
# holds no scripts/verify.sh, or one that is not executable: nothing ran, and the runner's own status is not read), refused (runner
# status 2), empty-table (exit 2, and `--list` says the table is empty), could-not-run (3) or failed (anything else), and KIT_GATE_RC. It
# returns 0 whatever the class, so the caller decides; the worktree and the staged runner are gone when it returns, and a TERM, HUP or INT
# while it runs removes them before the caller's own traps (saved here and put back) turn the signal into an exit.
# _kqg_gate_cleanup — remove the fresh worktree kit_gate_run made (its repository and directory are in _KQG_REPO and _KQG_TMP); nothing when none is made.
_kqg_gate_cleanup() {
  [ -n "${_KQG_TMP:-}" ] || return 0
  chmod -R u+w "$_KQG_TMP" 2>/dev/null || true
  git -C "$_KQG_REPO" worktree remove --force "$_KQG_TMP/tree" >/dev/null 2>&1 || true
  rm -rf "${_KQG_TMP:?}" 2>/dev/null || true
  _KQG_TMP=""
}
kit_gate_run() {
  local repo="$1" tip="$2" kwt="$3" prefix="$4" tmp="" tree prep runner="" staged="" list rc=0 _kq_t _kq_h _kq_i
  local banner="" sbanner="" preplabel="" stub="" stubdir="" stubquiet="" pout=""
  shift 4
  while [ $# -gt 0 ]; do
    case "$1" in
      --banner) banner="$2"; shift 2 ;;
      --staged-banner) sbanner="$2"; shift 2 ;;
      --prep-line) preplabel="$2"; shift 2 ;;
      --stub) stub="$2"; stubdir="$3"; shift 3 ;;
      --stub-quiet) stubquiet=1; shift ;;
      *) shift ;;
    esac
  done
  KIT_GATE_CLASS=""; KIT_GATE_RC=0; KIT_GATE_PREP_RC=0; KIT_GATE_PREP_CMD=""; KIT_GATE_PREP_TAIL=""
  if [ -n "$stub" ]; then
    if [ -n "$stubquiet" ]; then
      # shellcheck disable=SC2086  # the test seam's command is word-split on purpose
      ( cd "$stubdir" && ${stub} ) > /dev/null 2>&1 || rc=$?
    else
      # shellcheck disable=SC2086
      ( cd "$stubdir" && ${stub} ) || rc=$?
    fi
  else
    if [ -z "$tip" ] || ! tmp="$(mktemp -d "${TMPDIR:-/tmp}/${prefix}.XXXXXX" 2>/dev/null)" \
       || ! git -C "$repo" worktree add --detach --quiet "$tmp/tree" "$tip" > /dev/null 2>&1; then
      [ -z "$tmp" ] || rm -rf "$tmp"
      KIT_GATE_CLASS=unavailable; return 0
    fi
    tree="$tmp/tree"
    _KQG_REPO="$repo"; _KQG_TMP="$tmp"
    _kq_t="$(trap -p TERM)"; _kq_h="$(trap -p HUP)"; _kq_i="$(trap -p INT)"
    trap '_kqg_gate_cleanup; exit 143' TERM
    trap '_kqg_gate_cleanup; exit 129' HUP
    trap '_kqg_gate_cleanup; exit 130' INT
    prep=""
    if git -C "$kwt" cat-file -e HEAD:scripts/config.sh 2>/dev/null; then
      if ! git -C "$kwt" show HEAD:scripts/config.sh > "$tmp/trunk-config.sh" 2>/dev/null; then
        _kqg_gate_cleanup
        eval "${_kq_t:-trap - TERM}"; eval "${_kq_h:-trap - HUP}"; eval "${_kq_i:-trap - INT}"
        KIT_GATE_CLASS=unavailable; return 0
      fi
      prep="$(kit_declared_value "$tmp/trunk-config.sh" POST_MERGE_PREP 2>/dev/null || true)"
    fi
    if [ -n "$prep" ]; then
      [ -z "$preplabel" ] || echo "${preplabel}${prep}"
      if [ -n "$preplabel" ]; then ( cd "$tree" && sh -c "$prep" < /dev/null ) || KIT_GATE_PREP_RC=$?
      else
        # its output is kept for the refusal; where the file cannot be made (a full TMPDIR) it goes nowhere, so a failure is the prep's own
        pout="$tmp/prep.out"; : > "$pout" 2>/dev/null || pout=/dev/null
        ( cd "$tree" && sh -c "$prep" < /dev/null ) > "$pout" 2>&1 || KIT_GATE_PREP_RC=$?
      fi
      if [ "$KIT_GATE_PREP_RC" -ne 0 ]; then
        # a quiet run kept its output out of the caller's stream; its last lines are kept for the refusal, which names the command too
        KIT_GATE_PREP_CMD="$prep"
        [ -n "$preplabel" ] || [ "$pout" = /dev/null ] || KIT_GATE_PREP_TAIL="$(tail -n 5 "$pout" 2>/dev/null | cut -c1-300 | sed 's/^/         /' || true)"
        _kqg_gate_cleanup
        eval "${_kq_t:-trap - TERM}"; eval "${_kq_h:-trap - HUP}"; eval "${_kq_i:-trap - INT}"
        KIT_GATE_CLASS=prep-failed; return 0
      fi
    fi
    runner="$tree/scripts/verify.sh"
    if [ -n "$sbanner" ] && git -C "$kwt" cat-file -e HEAD:scripts/verify.sh 2>/dev/null \
       && ! git -C "$kwt" diff --quiet HEAD "$tip" -- scripts/verify.sh 2>/dev/null; then
      if ! { runner="$(mktemp "$tree/scripts/.verify-trunk.XXXXXX")" \
             && git -C "$kwt" show HEAD:scripts/verify.sh > "$runner" && chmod +x "$runner"; }; then
        [ -z "$runner" ] || rm -f "$runner"
        _kqg_gate_cleanup
        eval "${_kq_t:-trap - TERM}"; eval "${_kq_h:-trap - HUP}"; eval "${_kq_i:-trap - INT}"
        KIT_GATE_CLASS=stage-failed; return 0
      fi
      staged=1
    fi
    if [ -n "$staged" ]; then printf '%s\n' "${sbanner//%TREE%/$tree}"; else printf '%s\n' "${banner//%TREE%/$tree}"; fi
    if [ -x "$runner" ]; then ( cd "$tree" && "$runner" --quick ) || rc=$?; else rc=2; KIT_GATE_CLASS=runner-absent; fi
    if [ "$rc" -eq 2 ] && [ -x "$runner" ]; then
      list="$("$runner" --list 2>/dev/null || true)"
      case "$list" in *"the table is empty"*) KIT_GATE_CLASS=empty-table ;; esac
    fi
    _kqg_gate_cleanup
    eval "${_kq_t:-trap - TERM}"; eval "${_kq_h:-trap - HUP}"; eval "${_kq_i:-trap - INT}"
  fi
  KIT_GATE_RC="$rc"
  [ -n "$KIT_GATE_CLASS" ] && return 0
  case "$rc" in 0) KIT_GATE_CLASS=pass ;; 2) KIT_GATE_CLASS=refused ;; 3) KIT_GATE_CLASS=could-not-run ;; *) KIT_GATE_CLASS=failed ;; esac
  return 0
}

# kit_prep_hint <role> <trunk> <then> — the paragraph printed where a gate failed in the fresh tree kit_gate_run makes: that tree holds tracked
# files only, so a gate that passes in your checkout can fail there for want of installed dependencies. It names POST_MERGE_PREP, the declaration
# that prepares the tree, and the one command that lands it from a checkout of <trunk>; <then> says what follows (a re-run, for a refusal).
kit_prep_hint() {
  printf '%s\n' \
    "       If the gate is green in your checkout and fails only here, the tree it ran in is fresh: tracked files, with none of your installed" \
    "       dependencies or build output. POST_MERGE_PREP in scripts/config.sh on ${2} is the command that prepares it (an install step)." \
    "       From a checkout of ${2}, set it there and land that one file (the operator's act: file it through ./scripts/ask.sh and carry on):" \
    "         ./scripts/register-commit.sh --role ${1} --message \"declare POST_MERGE_PREP\" scripts/config.sh" \
    "       then ${3}."
}

# kit_prep_rc_hint <status> — printed beside a POST_MERGE_PREP that exited 127 or 126, the statuses the shell gives a command it could not find or
# could not execute; nothing for any other status. A command's own `exit 127` gives the same status, hence "usually". The value is a shell program run
# by a non-interactive `sh -c`, which reads no profile, so a toolchain a profile loads is not there unless the declaration loads it itself.
kit_prep_rc_hint() {
  local what
  case "$1" in
    127) what="the shell's 'command not found': a command in the declaration is not on PATH" ;;
    126) what="the shell's 'found but not executable': a command in the declaration is a file without its executable bit" ;;
    *) return 0 ;;
  esac
  printf '%s\n' \
    "       Exit ${1} is usually ${what}." \
    "       POST_MERGE_PREP runs in a non-interactive  sh -c, which loads no profile, so a toolchain your profile loads (nvm, for" \
    "       one) is not loaded there. The declaration may carry the load itself, as this line of scripts/config.sh does:" \
    "         POST_MERGE_PREP='. \"\$HOME/.nvm/nvm.sh\" && npm ci'"
}

# kit_trunk_gate_check <repo> <trunk-rev> <kanban worktree> <card-id> <role> — the gate on the trunk tip, for a move
# to qa_complete/ that no finish-pr.sh landing vouches for (a change squash-merged by hand, a direct-to-trunk close).
# It runs the measurement of kit_gate_run on <trunk-rev>. Exit 0 passes. 1 (or any other status) is a red, 2 a runner that did not
# run, 3 a gate that could not run: each is refused through kit_refuse with its own rule id, before the move changes anything.
# The test seam MOVE_ISSUE_GATE_CMD stands in for the runner only behind MOVE_ISSUE_TEST_ALLOW_STUB=1, and is then marked STUB.
kit_trunk_gate_check() {
  local repo="$1" rev="$2" kwt="$3" id="$4" role="$5" tip
  tip="$(git -C "$repo" rev-parse --verify --quiet "${rev}^{commit}" 2>/dev/null || true)"
  [ -n "$tip" ] || kit_refuse 1 qa-complete-gate-tree-unavailable \
    "Error: ${id} cannot move to qa_complete/: the trunk tip '${rev}' does not resolve, so there is no revision to run the gate on." \
    "Next: fetch the remote's trunk (git fetch <remote>), check the remote is reachable, then re-run the move. NOTHING WAS CHANGED."
  if [ "${MOVE_ISSUE_TEST_ALLOW_STUB:-}" = "1" ] && [ -n "${MOVE_ISSUE_GATE_CMD:-}" ]; then
    echo "Trunk gate: STUB — a test-only command ran in the gate's place; nothing was measured."
    kit_gate_run "$repo" "$tip" "$kwt" move-issue-gate --stub "${MOVE_ISSUE_GATE_CMD}" "$repo" --stub-quiet
  else
    kit_gate_run "$repo" "$tip" "$kwt" move-issue-gate --banner "Trunk gate (blocking): scripts/verify.sh --quick, run in a fresh worktree at ${tip:0:9}"
  fi
  local phint pshown
  phint="$(kit_prep_rc_hint "$KIT_GATE_PREP_RC")"
  pshown="       The last lines it printed: (none)"
  [ -z "$KIT_GATE_PREP_TAIL" ] || pshown="       The last lines it printed:
$KIT_GATE_PREP_TAIL"
  case "$KIT_GATE_CLASS" in
    pass) echo "Trunk gate: PASS at ${tip:0:9}"; return 0 ;;
    unavailable) kit_refuse 1 qa-complete-gate-tree-unavailable \
        "Error: ${id} cannot move to qa_complete/: could not make a fresh worktree at ${tip:0:9}, the trunk tip, to run the gate in." \
        "Next: free disk space or the temporary directory (TMPDIR=${TMPDIR:-/tmp}), then re-run the move. NOTHING WAS CHANGED." ;;
    prep-failed) kit_refuse 1 qa-complete-gate-prep-failed \
        "Error: POST_MERGE_PREP exited ${KIT_GATE_PREP_RC} in the fresh worktree at ${tip:0:9} — the gate did not run, so ${id} cannot move to qa_complete/." \
        "       The command, as scripts/config.sh on the trunk declares it: ${KIT_GATE_PREP_CMD}" \
        "$pshown" \
        ${phint:+"$phint"} \
        "Next: fix the POST_MERGE_PREP command in scripts/config.sh on the trunk (it prepares every fresh tree the gate runs in; the operator's act: file it through ./scripts/ask.sh and carry on), then re-run the move. NOTHING WAS CHANGED." ;;
    runner-absent) kit_refuse 1 qa-complete-gate-runner-absent \
        "Error: the trunk at ${tip:0:9} has no executable scripts/verify.sh, so the gate did not run and ${id} cannot move to qa_complete/." \
        "       Nothing about the trunk was measured: the runner is absent, or it is there without its executable bit (mode 100755)." \
        "Next: write scripts/verify.sh (the kit ships it as a frame with an EMPTY gate table; declare your gates in it) and commit it executable (mode 100755) on the trunk, or, on a fresh repository, generate one with kit-init.sh --gate-command (the operator's act: file it through ./scripts/ask.sh and carry on). Under core.fileMode=false a plain  git add  records a new file as 100644, so record the bit with  git add --chmod=+x scripts/verify.sh  and commit it; then re-run  ./scripts/move-issue.sh ${id} qa_complete --role ${role}. NOTHING WAS CHANGED." ;;
    refused|empty-table) kit_refuse 1 qa-complete-gate-refused-to-run \
         "Error: the trunk's quick gate REFUSED TO RUN (verify.sh status 2: an empty or malformed GATES table, or --quick over a table whose every gate is class full) — ${id} cannot move to qa_complete/." \
         "       Nothing about the trunk was measured: this is the gate's own configuration. A move that no finish-pr.sh landing vouches for needs a gate that runs." \
         "Next: declare at least one gate of class core or select in the GATES table of scripts/verify.sh on the trunk (./scripts/verify.sh --list prints the table; the runner's own refusal names anything else it needs) and land it with ./scripts/register-commit.sh, then re-run  ./scripts/move-issue.sh ${id} qa_complete --role ${role}. NOTHING WAS CHANGED." ;;
    could-not-run) kit_refuse 1 qa-complete-gate-could-not-run \
         "Error: the trunk's quick gate COULD NOT RUN (verify.sh exit 3: a gate never executed, and none failed) — ${id} cannot move to qa_complete/." \
         "       Nothing about the trunk was measured." \
         "Next: fix what the gate needs to start (its summary names it: a command it could not execute, the runner itself, or the trunk's POST_MERGE_PREP), then re-run  ./scripts/move-issue.sh ${id} qa_complete --role ${role}. NOTHING WAS CHANGED." ;;
    *) kit_refuse 1 qa-complete-gate-failed \
         "Error: the trunk's quick gate FAILED at ${tip:0:9} — ${id} cannot move to qa_complete/." \
         "       No finish-pr.sh landing gated this card (a change squash-merged by hand, or a commit made direct to the trunk), so the gate on the trunk tip is the measurement, and it is red: moving the card would record it as reviewed and landed over a red trunk." \
         "Next: fix the trunk (a corrective commit through ./scripts/register-commit.sh, or revert the change that turned it red), then re-run  ./scripts/move-issue.sh ${id} qa_complete --role ${role}. A branch that has not landed yet goes through ./scripts/finish-pr.sh ${id}, which gates it before the merge. NOTHING WAS CHANGED." \
         "$(kit_prep_hint "$role" "the trunk" "re-run  ./scripts/move-issue.sh ${id} qa_complete --role ${role}")" ;;
  esac
}

# kit_qa_verdict_rows <card-file> — the '## QA Verdict' table's data rows, one per line, each printed from its first '|': a row a
# reader of the rendered card sees as one is read. That is a '|' line indented by up to three spaces, and, in a table (below a '|'
# line or a separator row, up to a blank line, a line indented by four or a tab, or a heading, quote, list, thematic break, fence or HTML block), a
# line that holds a '|' and does not open with one, printed with the '|' it lacks. Without the header row (its first cell 'AC id', any case) and without a row whose EVERY cell is a
# separator (':?-+:?', so an aligned '|:---|:---:|' too) or blank. A row with anything else in it is a data row, its id cell
# a lone '-' included: a filter on the first cell alone dropped a FAIL row whose id was '-', unread. Empty when the card has
# no such section. The one extraction of those rows: the landing check and read-verdict.sh both read them here.
# A fence does not hide a row in column 1: one is read inside it too. A '|' line indented by one to three spaces is no row in a fence the
# comment cut reads (_qav_cut_flags, which knows quotes, lists, HTML blocks and comments), as tool output under a list item is, when that
# fence opens and closes in the section and holds no '|' in column 1. The cut takes a table for a paragraph, so it takes for its text what starts a
# block right below one on the page: a tag, a number, an empty bullet, or a line indented less than it that is no bullet. From there on, in the
# section or above it, no fence hides a row. Anything less certain is read: a FAIL row the page shows is never dropped.
kit_qa_verdict_rows() {
  local card
  card="$(cat "$1" || true)"
  printf '%s\n' "$card" | KQR_FX="$(_qav_cut_flags "$card")" LC_ALL=C awk '
      BEGIN { fx = ENVIRON["KQR_FX"] }
      { v = substr(fx, NR, 1) }   # 3 opens a fence, 7 is inside it, 6 closes it
      v !~ /[367]/ {
        if (/^[ \t\r>]*$/) table = 0
        else if (table && (/^[ \t>]*([0-9<]|[-*+][ \t\r]*$)/ || (match($0, /[^ \t>]/) < table && !/^[ \t>]*[-*+][ \t]/))) lost = 1
        else if (/^[-|:>[:space:]]*$/ && /[|:]/) { s = $0; gsub(/\t/, "    ", s); table = match(s, /[^ >]/) } }   # the row under the header, by its indent
      /^## QA Verdict[[:space:]]*$/ { f = 1; next }
      f && /^## / { over = 1 }   # and read on: an exit here ends the printf above by SIGPIPE on a card longer than a pipe, and the landing with it
      !f || over { next }
      { L[++n] = $0 }
      v == "3" { open = !lost; top = 0; nh = 0 }
      v == "7" { if (/^[|]/) top = 1; else if (/^ ? ? ?[|]/) H[++nh] = n }
      v == "6" { if (open && !top) for (i = 1; i <= nh; i++) L[H[i]] = "" }
      v != "3" && v != "7" { open = 0 }
      END { for (i = 1; i <= n; i++) print L[i] }' \
    | LC_ALL=C awk "$_QAV_FENCE_FN$_QAV_HTML_FN"'
      { b = $0; sub(/\r$/, "", b); gsub(/\\[|]/, "x", b); row = (b ~ /^ ? ? ?[|]/); fenced = fence_skip(b, 3); t = (row || t) && !fenced }
      !row && !fenced && b ~ /^ ? ? ?:?-+:?[ \t]*([|][ \t]*:?-+:?[ \t]*)+[|]?[ \t\r]*$/ { t = 1; next }
      !row && (fenced || /^[ \t\r]*$/ || /^(    | ? ? ?\t)/ || /^ ? ? ?(#+[ \t]|>|[-*+][ \t]|[0-9]+[.)][ \t])/ || is_hr(b) || html_start(b)) { t = 0 }
      !row && t && b ~ /[|]/ { row = 1; sub(/^ */, "| ") }
      row { sub(/^ +/, ""); print }' \
    | LC_ALL=C awk '{
        s = $0; gsub(/\\[|]/, "x", s); n = split(s, c, "|"); last = n
        if (c[n] ~ /^[[:space:]]*$/) last = n - 1
        h = tolower(c[2]); gsub(/^[[:space:]]+|[[:space:]]+$/, "", h)
        if (h == "ac id") next
        for (i = 2; i <= last; i++) if (c[i] !~ /^[[:space:]]*(:?-+:?)?[[:space:]]*$/) { print; next }
      }'
}

# kit_qa_verdict_begun <card-file> — true if QA has begun to fill the card's '## QA Verdict' table: some
# row's verdict cell is no longer empty or a placeholder (KIT_QAV_PLACEHOLDER_RE, as the tokens'
# backticks and bold are stripped). A card with no table, or the template's table, is not begun, so
# no verdict exists yet for kit_qa_verdict_check to judge. The one reader of that question.
kit_qa_verdict_begun() {
  local _row _cell
  while IFS= read -r _row; do
    [ -n "$_row" ] || continue
    _cell="$(kit_md_row_cell "$_row" 2 | tr -d '`*' | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    _qav_is_placeholder "$_cell" || return 0
  done <<< "$(kit_qa_verdict_rows "$1")"
  return 1   # return-class: predicate
}

# _qav_cell_head <verdict line> and _qav_cell_step <ac id> <verdict line> — the two halves of what
# _qav_cell_verdict printed after its status letter: the check's name and what it printed, and the
# check's own `Next: ` step (if it gave one) led by the row it belongs to.
_qav_cell_head() { local t=$'\t' x; x="${1#?"$t"}"; printf '%s' "${x%%"$t"*}"; }
_qav_cell_step() { local t=$'\t' x; x="${2#?"$t"}"; x="${x#*"$t"}"; [ -z "$x" ] || printf '%s: %s. ' "$1" "${x%.}"; return 0; }   # return-class: predicate

# _qav_cell_verdict <repo> <rev> <trunk-rev> <kind> <card-id> <ac-id> <cell> — run the cell checks of
# <kind> (scripts/qa-cell.d/<kind>/, lib/addon-check.sh) on one PASS row, stopping at the first that does
# not pass. Prints `K` when at least one check ran and all passed (the row is judged; that is not an observed
# row, which is a line the gate re-read: a test or file:line row, or a row of any kind that quotes a resolving path:line), nothing when the kind has no check, else one line: `R<TAB><check>: <what it printed>
# <TAB><its Next: step, or empty>` for a refusal (status 3) or `B<TAB>…` for a check that did not run to an
# answer. What it printed is every line but the `Next: ` one, whole (addon-check.sh `_kit_ac_message`). The check's code is read at
# <trunk-rev>; what it examines is <rev>, which it is given to read.
_qav_cell_verdict() {
  local repo="$1" rev="$2" trunk="$3" kind="$4" id="$5" ac="$6" cell="$7" k path rc msg nxt ran=0
  local listing
  listing="$(kit_addon_check_list "$repo" "$trunk" scripts/qa-cell.d "$kind")"
  while IFS=$'\t' read -r k path; do
    [ "$k" = run ] || continue
    rc=0
    kit_addon_check_run "$repo" "$trunk" "$path" "$id" "$ac" "$cell" "$repo" "$rev" "$trunk" || rc=$?
    [ "$rc" -ne 0 ] || { ran=1; continue; }
    _kit_ac_message "$KIT_ADDON_CHECK_OUT"
    msg="$(printf '%s' "$_KIT_AC_BODY" | tr '\t\r\n' '   ' | sed -E 's/  +/ /g; s/^ //; s/ $//')"
    nxt="$(printf '%s' "$_KIT_AC_NEXT" | tr '\t\r\n' '   ')"
    if [ "$rc" -eq 3 ]; then printf 'R\t%s: %s\t%s\n' "${path##*/}" "${msg:-no reason printed}" "$nxt"; else printf 'B\t%s (status %s): %s\t%s\n' "${path##*/}" "$rc" "$msg" "$nxt"; fi
    return 0   # return-class: predicate
  done <<CELL_EOF
$listing
CELL_EOF
  [ "$ran" -eq 0 ] || printf 'K\n'
  return 0   # return-class: predicate
}

# _qav_read_verdict <row label> <verdict cell> — the token check and the FAIL / HUMAN_NEEDED class of one row, added to
# kit_qa_verdict_check's lists (its locals, which this reads and writes). A cell is a token only when it EQUALS one word of
# KIT_QAV_VERDICTS: a substring test on the list read 'FAIL_AC FAIL_REGRESSION' as one, and that cell was then neither a FAIL row
# nor a bad token.
_qav_read_verdict() {
  local _t _ok=0
  for _t in $KIT_QAV_VERDICTS; do [ "$2" != "$_t" ] || _ok=1; done
  [ "$_ok" -eq 1 ] || _qav_token_bad="${_qav_token_bad}${_qav_token_bad:+, }$1 (verdict '$2')"
  case "$2" in
    FAIL_AC|FAIL_REGRESSION) _qav_fail_rows="${_qav_fail_rows}${_qav_fail_rows:+, }$1" ;;
    HUMAN_NEEDED) _qav_human_rows="${_qav_human_rows}${_qav_human_rows:+, }$1" ;;
  esac
}

# ── kit_qa_verdict_check <card-file> <card-id> <repo> <rev> [<trunk-rev>] ──────────────────────
kit_qa_verdict_check() {
  local src="$1" issue_id="$2" repo="$3" rev="$4" trunk_rev="${5:-$4}"
  local _qav_artifact_bad="" _qav_artifact_malformed="" _qav_name_bad="" _qav_dir_bad="" _qav_num_bad="" _qav_word_bad="" _qav_kinds _qav_ruling_bad="" _qav_ruling_malformed="" _qav_ruling_ambig="" _qav_ruling_wrongid="" _qav_ruling_habit="" _qav_ruling_unlisted="" _qav_ruling_open="" _qav_ruling_malformed_pt=""
  local _qav_body _qav_ac_ids _qav_rows _qav_unclosed
  local _qav_self="" _qav_table_ids="" _qav_evidence_bad="" _qav_fail_rows="" _qav_human_rows="" _qav_shadow_seen="" _qav_shadow_bad=""
  local _qav_noid=0 _qav_heads=""
  local _qav_token_bad="" _qav_unresolved="" _qav_quote_missing="" _qav_quote_short="" _qav_quote_not_found="" _qav_quoted_rows=0 _qav_unread=""
  local _qrow _qid _qverdict _qkind _qptr _qptr_stripped
  local _qav_lib_mixed="" _qav_cell_dir=0 _qav_cell_bad="" _qav_cell_broken="" _qav_cell_res _qav_cell_next="" _qav_cell_bnext=""

  if [ -z "$repo" ] || [ -z "$rev" ]; then
    echo "kit_qa_verdict_check: <repo> and <rev> are required — evidence pointers are read at the revision being landed." >&2
    exit 2   # exit-class: internal
  fi

  # HEAD is no card's branch (the pre-commit hook's hand move), and <rev> may be resolved to a commit below: asked before that.
  local _qav_hand=0
  [ "$rev" != HEAD ] || _qav_hand=1

  # The kinds come from the TRUNK's layers: a branch cannot widen the gate it is judged by, and a
  # branch cut before the trunk gained a kind is still judged by the trunk's list.
  _qav_kinds="$(kit_qa_evidence_kinds "$repo" "$trunk_rev")"

  # Cell checks come from the trunk too, and are called with the commits both revisions name. The
  # directory is probed once, so a project with none pays one git call.
  if git -C "$repo" cat-file -e "${trunk_rev}:scripts/qa-cell.d" 2>/dev/null; then
    _qav_cell_dir=1
    rev="$(_kit_ac_commit "$repo" "$rev")"
    trunk_rev="$(_kit_ac_commit "$repo" "$trunk_rev")"
  fi

  # WHERE A POINTER IS READ: a path the TRUNK's CODE_GLOBS names is code, read at <rev>; any other path is a record, read at
  # <trunk-rev>, then at <rev> if it does not hold there and the branch changed it (_qav_ptr_rev). The trunk's declaration, so a branch cannot move a path to the side it controls. Undeclared, or
  # a caller that reads one revision, reads every pointer at <rev> as before, and an unresolved pointer's Next says which.
  local _qav_code_globs="" _qav_globs_read="" _qav_split=0 _qav_cur_rev="" _qav_unres_trunk="" _qav_unres_tip="" _qav_quote_trunk=""
  if [ "$rev" != "$trunk_rev" ]; then
    _qav_split=1
    _qav_globs_read="$( { git -C "$repo" show "${trunk_rev}:scripts/config.sh" 2>/dev/null || true; } | kit_glob_array CODE_GLOBS -)" || _qav_globs_read=""
    _qav_code_globs="$(printf '%s\n' "$_qav_globs_read" | sed -n 's/^E|//p')"
  fi

  _qav_body="$(LC_ALL=C awk '/^## QA Verdict[[:space:]]*$/{exit} {print}' "$src")"
  # A fence nothing closes hides what follows it from the id reader below: refused first, by its line.
  _qav_unclosed="$(_qav_unclosed_fence "$_qav_body")"
  [ -z "$_qav_unclosed" ] || _qav_refuse_unclosed_fence "$issue_id" "$_qav_unclosed"
  _qav_ac_ids="$(_qav_ac_ids "$_qav_body" || true)"

  if ! grep -qE '^## QA Verdict[[:space:]]*$' "$src"; then
    kit_refuse 1 qa-verdict-missing \
      "Error: ${issue_id} has no '## QA Verdict' table." \
      "       QA fills one row per AC id plus the fixed 'shadow-check' row before a PASS lands." \
      "       (.claude/roles/qa.md step 4.)" \
      "Next: walk the AC (.claude/roles/qa.md step 4) and add the table to the card — one row per AC id plus the shadow-check row, each carrying the evidence you observed; commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  # ONE TABLE. Both readers take the first '## QA Verdict' and stop at a heading, so a second table was read in part or not at all,
  # whatever it said. Counted on the raw lines, as both readers read them: a fenced or commented heading counts too (fails closed).
  # A heading at any level whose text starts 'QA Verdict' counts ('### QA Verdict', '## QA Verdict (re-review)'). Under another `## `
  # heading the table went unread (the readers stop at that heading; lib/agent-record.sh's, before it read the exact heading too, could
  # take it for the section). A `### QA Verdict` nested in the section was read in full with the first table, and is refused now too:
  # fail-closed, and the Next says how to keep one table.
  _qav_heads="$(LC_ALL=C awk '/^#+[ \t]+QA Verdict/ { printf "%s%s", (n++ ? ", " : ""), NR }' "$src")"
  case "$_qav_heads" in
    *,*) kit_refuse 1 qa-verdict-heading-duplicate \
      "Error: ${issue_id} has more than one QA Verdict heading (lines ${_qav_heads}): the gate reads one table, under '## QA Verdict', and a second is read in part or not at all." \
      "       (.claude/roles/qa.md step 4.)" \
      "Next: keep one table: merge the rows into the '## QA Verdict' section, one row per AC id (a re-review rewrites its rows, it does not add a table), and remove the other heading. A heading at any level whose text starts 'QA Verdict' is counted, on every line, a fenced or commented one included ('### QA Verdict', '## QA Verdict (re-review)'): a card that quotes one writes it without the leading '#'s. Commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED." ;;
  esac

  _qav_rows="$(kit_qa_verdict_rows "$src")"

  while IFS= read -r _qrow; do
    [ -n "$_qrow" ] || continue
    _qid="$(kit_md_row_cell "$_qrow" 1)"
    _qverdict="$(kit_md_row_cell "$_qrow" 2)"
    _qkind="$(kit_md_row_cell "$_qrow" 3)"
    _qptr="$(kit_md_row_cell "$_qrow" 4)"
    _qverdict="$(printf '%s' "$_qverdict" | tr -d '`*')"   # the templates write the token in backticks
    _qkind="$(printf '%s' "$_qkind" | tr -d '`')"
    _qptr_stripped="$(printf '%s' "$_qptr" | tr -d '`')"

    if [ "$_qid" = "shadow-check" ]; then
      _qav_shadow_seen=1
      local _qav_shadow_norm
      _qav_shadow_norm="$(printf '%s' "$_qptr_stripped" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
      _qav_is_placeholder "$_qav_shadow_norm" && _qav_shadow_bad=1
      # The row's verdict cell is not required (the template's is `—`), but a FAIL token on it is a FAIL row.
      case "$_qverdict" in
        FAIL_AC|FAIL_REGRESSION) _qav_fail_rows="${_qav_fail_rows}${_qav_fail_rows:+, }${_qid}" ;;
      esac
      continue
    fi

    # A data row with no AC id (empty, '-' or '—') is no row of any AC: counted for the mismatch refusal, and its verdict read,
    # so a FAIL on it is refused as one. Its evidence is not read: the row is refused whatever it carries.
    case "$_qid" in
      ''|-|—) _qav_noid=$((_qav_noid+1)); _qav_read_verdict "(no id)" "$_qverdict"; continue ;;
    esac
    _qav_table_ids="${_qav_table_ids}${_qav_table_ids:+$'\n'}${_qid}"

    _qav_kind_listed "$_qav_kinds" "$_qkind" \
      || _qav_evidence_bad="${_qav_evidence_bad}${_qav_evidence_bad:+, }${_qid} (evidence kind '${_qkind}')"
    # A placeholder cell is refused whole, after stripping backticks/whitespace, case-insensitive
    # (one list: KIT_QAV_PLACEHOLDER_RE above).
    local _qav_ptr_norm
    _qav_ptr_norm="$(printf '%s' "$_qptr_stripped" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    if _qav_is_placeholder "$_qav_ptr_norm"; then
      _qav_evidence_bad="${_qav_evidence_bad}${_qav_evidence_bad:+, }${_qid} (empty or placeholder pointer)"
    else
      # Every path:line/path:a-b token in the cell must resolve AT $rev. A `file:line` row needs
      #    at least one such token; the other kinds are checked only on the tokens they do carry
      #    (a gate-diff/fixture-diff row naming a file:line is held to it; one naming none is not
      #    asked to invent one). An `artifact` row's `<path> <sha>` pair is read separately, at
      #    $trunk_rev, below.
      # In a file:line/test row every pointer carries a quote of its own, checked against the line
      #    range it follows. The other kinds are exempt from the quote (there is no single
      #    line to quote), but the token rule above still binds any path:line they carry.
      local _qav_events _qav_ev _qav_ev_kind _qav_ev_rest _qav_ev_detail
      local _qav_cur="" _qav_cur_state="" _qav_cur_lo="" _qav_cur_hi="" _qav_cur_quotes=0
      local _qav_tok_count=0 _qav_quote_count=0 _qav_orphans="" _qav_quote _qav_wants_quote="" _qav_read_line=""
      case "$_qkind" in
        file:line|test) _qav_wants_quote=1; _qav_quoted_rows=$((_qav_quoted_rows+1)) ;;
      esac
      _qav_events="$(_qav_cell_events "$repo" "$rev" "$_qptr_stripped" "$_qkind" "$trunk_rev" "$_qav_code_globs")"
      while IFS= read -r _qav_ev; do
        [ -n "$_qav_ev" ] || continue
        _qav_ev_kind="${_qav_ev%% *}"
        _qav_ev_rest="${_qav_ev#* }"
        # A new pointer (or the end of the cell) closes the one before it: a resolving pointer in a
        # file:line/test row that no quote followed has no quote of its own.
        if [ "$_qav_ev_kind" != Q ] && [ -n "$_qav_cur" ] && [ -n "$_qav_wants_quote" ] \
           && [ "$_qav_cur_state" = OK ] && [ "$_qav_cur_quotes" -eq 0 ]; then
          _qav_quote_missing="${_qav_quote_missing}${_qav_quote_missing:+, }${_qid} (${_qav_cur})"
        fi
        case "$_qav_ev_kind" in
          P)
            _qav_tok_count=$((_qav_tok_count+1))
            _qav_cur="${_qav_ev_rest%% *}"
            _qav_cur="${_qav_cur//$'\001'/ }"
            _qav_ev_rest="${_qav_ev_rest#* }"
            _qav_cur_state="${_qav_ev_rest%% *}"
            _qav_ev_detail="${_qav_ev_rest#* }"
            _qav_cur_quotes=0
            _qav_ptr_rev "${_qav_cur%%:*}" "$rev" "$trunk_rev" "$_qav_code_globs"; _qav_cur_rev="$_QAV_PTR_REV"
            [ "$_qav_cur_state" != OKB ] || { _qav_cur_state=OK; _qav_cur_rev="$rev"; }
            if _qav_is_own_card "${_qav_cur%%:*}" "$issue_id"; then
              _qav_cur_state=SELF
              _qav_self="${_qav_self}${_qav_self:+, }${_qid} (${_qav_cur})"
            elif [ "$_qav_cur_state" = OK ]; then
              _qav_cur_lo="${_qav_ev_detail% *}"
              _qav_cur_hi="${_qav_ev_detail#* }"
            else
              _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (${_qav_ev_detail}: ${_qav_cur})"
              # A number in the prose (below) is not a file at either revision: it gets its own Next, not a route.
              case "${_qav_cur%%:*}" in
                ''|*[!0-9.]*) if [ "$_qav_cur_rev" = "$rev" ]; then _qav_unres_tip=1; else _qav_unres_trunk=1; fi ;;
              esac
              case "$_qav_ev_detail" in *"is a directory"*) _qav_dir_bad=1 ;; "the test name"*) _qav_name_bad=1 ;; esac
              # A token whose path is only digits and dots (a ratio 6.02:1, a time 10:30) is a number in the prose, not a pointer.
              case "${_qav_cur%%:*}" in ''|*[!0-9.]*) : ;; *[0-9]*) _qav_num_bad=1 ;; esac
              # A word token whose path is a file at neither revision (a CSS bottom:172px reads bottom:172) is most often prose
              # outside double quotes: its Next names the cure beside the route.
              case "${_qav_cur%%:*}:${_qav_ev_detail}" in
                *[!0-9.]*:"does not exist at "*)
                  git -C "$repo" cat-file -e "${rev}:${_qav_cur%%:*}" 2>/dev/null \
                    || git -C "$repo" cat-file -e "${trunk_rev}:${_qav_cur%%:*}" 2>/dev/null \
                    || _qav_word_bad="${_qav_word_bad}${_qav_word_bad:+, }${_qav_cur}" ;;
              esac
            fi
            ;;
          Q)
            if [ -z "$_qav_wants_quote" ]; then
              # A row of another kind needs no quote, but one that follows a pointer that resolves and is on its
              # range, held to the floor of a file:line quote, is a line the gate re-read: the row is an observed row.
              # A quote that fails is not itself refused; it is listed if the table then has no observed row.
              if [ "$_qav_cur_state" = OK ]; then
                _qav_quote="$(_qav_squeeze "$_qav_ev_rest")"
                if [ "${#_qav_quote}" -lt "$KIT_QAV_MIN_QUOTE" ] \
                   && [ "$(_qav_range_text "$repo" "$_qav_cur_rev" "${_qav_cur%%:*}" "$_qav_cur_lo" "$_qav_cur_hi")" != "$_qav_quote" ]; then
                  _qav_unread="${_qav_unread}${_qav_unread:+, }${_qid} (${_qav_cur} \"${_qav_quote}\": shorter than ${KIT_QAV_MIN_QUOTE} characters)"
                elif _qav_quote_in_range "$repo" "$_qav_cur_rev" "${_qav_cur%%:*}" "$_qav_cur_lo" "$_qav_cur_hi" "$_qav_quote"; then
                  _qav_read_line=1
                else
                  _qav_unread="${_qav_unread}${_qav_unread:+, }${_qid} (${_qav_cur} \"${_qav_quote}\": not found at ${_qav_cur%%:*}:${_qav_cur_lo}-${_qav_cur_hi})"
                fi
              fi
              continue
            fi
            _qav_quote_count=$((_qav_quote_count+1))
            _qav_quote="$(_qav_squeeze "$_qav_ev_rest")"
            if [ -z "$_qav_cur" ]; then
              _qav_orphans="${_qav_orphans}${_qav_orphans:+, }\"${_qav_quote}\""
            else
              _qav_cur_quotes=$((_qav_cur_quotes+1))
              # A pointer that did not resolve is already reported; its quote is not read again.
              if [ "$_qav_cur_state" != OK ]; then
                :
              elif [ "${#_qav_quote}" -lt "$KIT_QAV_MIN_QUOTE" ] \
                   && [ "$(_qav_range_text "$repo" "$_qav_cur_rev" "${_qav_cur%%:*}" "$_qav_cur_lo" "$_qav_cur_hi")" != "$_qav_quote" ]; then
                _qav_quote_short="${_qav_quote_short}${_qav_quote_short:+, }${_qid} (${_qav_cur} \"${_qav_quote}\")"
              elif ! _qav_quote_in_range "$repo" "$_qav_cur_rev" "${_qav_cur%%:*}" "$_qav_cur_lo" "$_qav_cur_hi" "$_qav_quote"; then
                local _qav_now _qav_now_n _qav_now_line
                _qav_now="$(_qav_name_lines "$repo" "$_qav_cur_rev" "${_qav_cur%%:*}" "$_qav_quote")"
                _qav_now_n="${_qav_now% *}"; _qav_now_line="${_qav_now#* }"
                _qav_now=""
                [ "$_qav_now_n" -ne 1 ] || _qav_now="; it is at ${_qav_cur%%:*}:${_qav_now_line} now"
                [ "$_qav_cur_rev" = "$rev" ] || _qav_quote_trunk=1
                _qav_quote_not_found="${_qav_quote_not_found}${_qav_quote_not_found:+, }${_qid} (\"${_qav_quote}\" not found at ${_qav_cur%%:*}:${_qav_cur_lo}-${_qav_cur_hi}${_qav_now})"
              fi
            fi
            ;;
        esac
      done <<< "${_qav_events}${_qav_events:+$'\n'}END"
      if [ "$_qkind" = "artifact" ] || [ "$_qkind" = "ruling" ]; then
        local _qav_art_ev _qav_art_fn=_qav_artifact_events _qav_art_noun=artifact
        [ "$_qkind" != ruling ] || { _qav_art_fn=_qav_ruling_events; _qav_art_noun="ruling"; }
        # A ruling row reads a question through pm-field.sh's kit_question_is_v2: a pm-field.sh older than this file lacks it, and the row would read as v1 with "command not found". Refused below, by name.
        if [ "$_qkind" = ruling ] && ! command -v kit_question_is_v2 >/dev/null 2>&1; then _qav_lib_mixed=1; _qav_art_fn=:; fi
        while IFS= read -r _qav_art_ev; do
          [ -n "$_qav_art_ev" ] || continue
          case "$_qav_art_ev" in
            MALFORMED\ *) _qav_evidence_bad="${_qav_evidence_bad}${_qav_evidence_bad:+, }${_qid} (evidence pointer cell '${_qptr_stripped}': ${_qav_art_ev#MALFORMED }; a ${_qav_art_noun} pointer is '<path> <full blob sha>' pairs)"
                           if [ "$_qkind" = ruling ]; then _qav_ruling_malformed=1; else _qav_artifact_malformed=1; fi ;;
            SELF\ *)   _qav_self="${_qav_self}${_qav_self:+, }${_qid} (${_qav_art_ev#SELF })" ;;
            RBAD\ *)   _qav_art_ev="${_qav_art_ev#RBAD }"
                       case "${_qav_art_ev%% *}" in
                         ambiguous) _qav_ruling_ambig=1 ;; wrongid) _qav_ruling_wrongid=1 ;; habit) _qav_ruling_habit=1 ;; unlisted) _qav_ruling_unlisted=1 ;; malformed) _qav_ruling_malformed_pt=1 ;; *) _qav_ruling_open=1 ;;
                       esac
                       _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (${_qav_art_ev#* })"; _qav_ruling_bad=1 ;;
            BAD\ *)    _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (${_qav_art_ev#BAD })"
                       if [ "$_qkind" = ruling ]; then _qav_ruling_bad=1; else _qav_artifact_bad=1; fi ;;
          esac
        done <<< "$($_qav_art_fn "$repo" "$trunk_rev" "$issue_id" "$_qptr_stripped")"
      fi
      [ -z "$_qav_read_line" ] || _qav_quoted_rows=$((_qav_quoted_rows+1))
      if [ "$_qkind" = "file:line" ] && [ "$_qav_tok_count" -eq 0 ]; then
        _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (no path:line token in a file:line row)"
      fi
      if [ -n "$_qav_wants_quote" ]; then
        if [ "$_qav_tok_count" -eq 0 ]; then
          if [ "$_qav_quote_count" -eq 0 ]; then
            _qav_quote_missing="${_qav_quote_missing}${_qav_quote_missing:+, }${_qid}"
          else
            _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (no path:line token to check the quote against)"
          fi
        elif [ -n "$_qav_orphans" ]; then
          _qav_unresolved="${_qav_unresolved}${_qav_unresolved:+, }${_qid} (${_qav_orphans} comes before any path:line)"
        fi
      fi
      # An add-on's check of this kind of cell. Only a row the landing relies on is judged: a failing
      # row is refused whole below, with its own reason.
      if [ "$_qav_cell_dir" -eq 1 ]; then
        case "$_qverdict" in
          PASS|PASS_AC_CORRECTED)
            _qav_cell_res="$(_qav_cell_verdict "$repo" "$rev" "$trunk_rev" "$_qkind" "$issue_id" "$_qid" "$_qptr_stripped")"
            case "$_qav_cell_res" in
              R"$(printf '\t')"*)
                _qav_cell_bad="${_qav_cell_bad}${_qav_cell_bad:+, }${_qid} ($(_qav_cell_head "$_qav_cell_res"))"
                _qav_cell_next="${_qav_cell_next}$(_qav_cell_step "$_qid" "$_qav_cell_res")" ;;
              B"$(printf '\t')"*)
                _qav_cell_broken="${_qav_cell_broken}${_qav_cell_broken:+, }${_qid} ($(_qav_cell_head "$_qav_cell_res"))"
                _qav_cell_bnext="${_qav_cell_bnext}$(_qav_cell_step "$_qid" "$_qav_cell_res")" ;;
              K) : ;;   # a cell check passed: the row is judged, but the gate re-read no line, so it is not the observed row the landing needs
            esac ;;
        esac
      fi
    fi
    _qav_read_verdict "$_qid" "$_qverdict"
  done <<< "$_qav_rows"

  # A broken cell check refuses at once, before the row classes: a gate whose own check could not answer cannot be trusted to read the rest.
  if [ -n "$_qav_cell_broken" ]; then
    kit_refuse 1 qa-verdict-cell-check-broken \
      "Error: ${issue_id}'s QA Verdict table has row(s) whose cell check did not run to an answer: ${_qav_cell_broken}" \
      "       A cell check exits 0 to pass or 3 to refuse; any other status is a check that could not look," \
      "       and a gate that cannot answer does not pass the row." \
      "Next: ${_qav_cell_bnext}Read what the check printed and its code (git show <trunk>:scripts/qa-cell.d/<evidence kind>/<check>); a defective check is its owner to fix, and removing the file from the trunk lifts it. Then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  # A ruling row on a pm-field.sh that lacks kit_question_is_v2 refuses at once, like a broken cell check: no row of it can be read.
  if [ -n "$_qav_lib_mixed" ]; then
    kit_refuse 1 qa-verdict-library-mixed \
      "Error: ${issue_id}'s QA Verdict table has a ruling row, and scripts/lib/pm-field.sh has no kit_question_is_v2, which reads a question as v1 or v2: the kit's libraries are mixed (a pm-field.sh older than qa-gate.sh)." \
      "Next: merge the kit's copy of scripts/lib/pm-field.sh into the trunk (the release zip or version control holds it), or re-run ./scripts/kit-upgrade.sh, then re-run the command that refused. If those files were not yours to change, stop and hand off with this message in your report." \
      "       NOTHING WAS CHANGED."
  fi

  # EVERY ROW CLASS IN ONE REFUSAL. Each block below is a literal kit_refuse call, as the censuses read them; while the collector is
  # set they are kept rather than exiting, and kit_refuse_flush ends the check with one refusal naming every class found, the first
  # class's id on the record (lib/refuse.sh § COLLECTING SEVERAL REFUSALS INTO ONE). One class prints exactly as it always did.
  # A collected kit_refuse returns 1, which `set -e` in the calling script (finish-pr.sh, move-issue.sh, subtask.sh) would turn into a
  # silent exit at the first class: errexit is off for the window and restored before the flush.
  local _KIT_REFUSE_COLLECT _qav_collected _qav_errexit=""
  case "$-" in *e*) _qav_errexit=1; set +e ;; esac
  _qav_collected="$(mktemp "${TMPDIR:-/tmp}/kit-qa-verdict.XXXXXX" 2>/dev/null)" || _qav_collected=""
  _KIT_REFUSE_COLLECT="$_qav_collected"

  if [ -n "$_qav_evidence_bad" ]; then
    local _qav_malformed_next=""
    [ -z "$_qav_artifact_malformed" ] || _qav_malformed_next="for an artifact row, write each file as '<path> <full blob sha>' (git rev-parse ${KWT_REMOTE:-origin}/<trunk>:<path>) and put any note in double quotes, which the gate does not read; "
    [ -z "$_qav_ruling_malformed" ] || _qav_malformed_next="${_qav_malformed_next}for a ruling row, write the question file as '<question file> <full blob sha>' (git rev-parse ${KWT_REMOTE:-origin}/<trunk>:<path>); "
    kit_refuse 1 qa-verdict-evidence-missing \
      "Error: ${issue_id}'s QA Verdict table has row(s) with no usable evidence: ${_qav_evidence_bad}" \
      "       A PASS needs an evidence kind from ${_qav_kinds// /|}, and a real" \
      "       (non-placeholder) pointer, for every AC row. (.claude/roles/qa.md step 4.)" \
      "Next: ${_qav_malformed_next}re-walk the row(s) named above and record what you actually observed for each (a test you ran, a line you read, a diff) — a stock non-answer is not evidence; commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_self" ]; then
    kit_refuse 1 qa-verdict-self-pointer \
      "Error: ${issue_id}'s QA Verdict table has row(s) whose evidence pointer is the card itself: ${_qav_self}" \
      "       The card records the review; it is not the content under review, and its path changes at" \
      "       every board move. (.claude/roles/qa.md step 4.)" \
      "Next: cite the content the AC is about, not the card — the source, test, document or fixture line that shows the AC met, with a short verbatim quote of it; commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  # Judged at HEAD (the pre-commit hook's hand move), a record gets no reading at the branch. The hook carries the Error lines and
  # drops the Next:, so the route is said here.
  local _qav_hand_why=""
  [ "$_qav_hand" -eq 0 ] || _qav_hand_why=$'\n'"       This check read HEAD, not a card's branch, so a record (a path the trunk's CODE_GLOBS does not name) is read at the trunk alone:"$'\n'"       put the record there first (./scripts/register-commit.sh --role QA --message \"<message>\" <path>), or push the trunk if it is committed and not pushed."
  if [ -n "$_qav_unresolved" ]; then
    local _qav_artifact_next=""
    [ -z "$_qav_artifact_bad" ] || _qav_artifact_next="For an artifact row, commit the artefact on the trunk first (./scripts/register-commit.sh --role QA --message \"<message>\" <path>), then paste its blob sha from git rev-parse ${KWT_REMOTE:-origin}/<trunk>:<path>, all forty characters. "
    [ -z "$_qav_ruling_bad" ] || _qav_artifact_next="${_qav_artifact_next}A ruling row cites a question that is ON THE TRUNK, at the blob you name: the question is a file scripts/ask.sh wrote in the channel PROJECT.md declares, its \`**Parks card:**\` line names this card (a file holding several questions is read one block at a time), the principal's answer is the closed \`**Answer (<date>, <who>):**\` block below that question's own \`**To answer:**\` line, with text in it and not the placeholder, and the answered file is committed on the trunk (./scripts/register-commit.sh --role QA --message \"<message>\" <path>) before its sha is pasted from git rev-parse ${KWT_REMOTE:-origin}/<trunk>:<path>. A question only the branch holds, or one edited after the row named it, is not read; an unanswered question is not a ruling (the card stays in blocked/ until it is answered). A channel that is one file holds no ruling (every answer is added at the end of it, so none is tied to its question): the project's owner declares a directory in PROJECT.md (dev/questions/, one file per question). A file that holds more than one question is refused in any channel (an answer added at its end is read as the last question's): split it, one question per file, each with its own answer below its own \`**To answer:**\` line, then cite the file for this card. "
    # A v2 question (process/contracts/ask.md § 5a): each reason its own sentence, since each routes to a different act.
    [ -z "$_qav_ruling_open" ] || _qav_artifact_next="${_qav_artifact_next}A point a card parks is ruled by its own \`P<n>:\` line in the answer block ask.sh wrote at the end of the file: until the principal fills that line, the card stays in blocked/. "
    [ -z "$_qav_ruling_habit" ] || _qav_artifact_next="${_qav_artifact_next}The principal fills the answer block above, the one ask.sh wrote, whose header names the question's id; an appended block without the id is not read. Move the answer into that block's \`P<n>:\` lines, land the file, and cite its new sha. "
    [ -z "$_qav_ruling_ambig" ] || _qav_artifact_next="${_qav_artifact_next}An answer to a question of several points is read per point, so the principal must answer per point, one \`P<n>: <answer>\` line each, in place of text on no point's line. "
    [ -z "$_qav_ruling_wrongid" ] || _qav_artifact_next="${_qav_artifact_next}An answer block whose header names another question's id was pasted from that question: the principal answers this question in the block ask.sh wrote for it, whose header names this file's id. "
    [ -z "$_qav_ruling_malformed_pt" ] || _qav_artifact_next="${_qav_artifact_next}A \`**Parks card:**\` line names the card alone, to park it on every point, or the card and one point as \`<ID> (P<n>)\`: correct the line to one of those forms, land the file, and cite its new sha. "
    [ -z "$_qav_ruling_unlisted" ] || _qav_artifact_next="${_qav_artifact_next}A card parks only on points the question lists: correct its \`**Parks card:**\` line to one of them, or ask the point as a question of its own (./scripts/ask.sh). "
    local _qav_name_next="" _qav_dir_next="" _qav_num_next="" _qav_word_next=""
    [ -z "$_qav_dir_bad" ] || _qav_dir_next="A pointer names a file, not a directory: cite the file inside it that shows the claim. "
    [ -z "$_qav_num_bad" ] || _qav_num_next="A number written with a colon outside double quotes, such as a ratio 4.5:1 or a time 10:30, is read as a path:line token: write it without the bare colon (4.5 to 1). "
    [ -z "$_qav_word_bad" ] || _qav_word_next="Any word, a colon and digits outside double quotes is read as a path:line token, digits first (a CSS bottom:172px reads bottom:172), and ${_qav_word_bad} names a file at neither the revision landed nor the trunk: if it is prose, put it inside the row's double quotes or drop the colon (bottom 172px); if it is a pointer, correct its path. "
    # The route depends on where the pointer was read. Code missing from the branch is the branch's defect; a record read at the
    # trunk is QA's to commit there; with CODE_GLOBS undeclared everything was read at the tip, and a record committed to the trunk
    # after the branch was cut is absent there by the kit's own order, not by Dev's fault.
    local _qav_where_next="If the file is missing from the branch, that is a defect on the branch: send the card back to Dev. "
    if [ "$_qav_split" -eq 1 ] && [ -z "$_qav_code_globs" ]; then
      local _qav_globs_how="is undeclared in the trunk's scripts/config.sh"
      case "$_qav_globs_read" in D|D$'\n'*|*$'\n'D|*$'\n'D$'\n'*) _qav_globs_how="is declared empty on purpose in the trunk's scripts/config.sh (nothing there is code)" ;; esac
      _qav_where_next="CODE_GLOBS ${_qav_globs_how}, so every pointer was read at the branch tip, which does not hold a record (evidence, a doc, a note) committed to the trunk after the branch was cut: declare CODE_GLOBS on the trunk (a path it does not name is then read at the trunk), or cite such a file as an artifact row's '<path> <full blob sha>'. If the file is code missing from the branch, that is a defect on the branch: send the card back to Dev. "
    elif [ "$_qav_split" -eq 1 ]; then
      local _qav_where_tip=", and at the branch tip only where this branch's own commits changed the file and the trunk does not show the line (in a test or file:line row, with its quotes): read so, it resolves at neither"
      [ "$_qav_hand" -eq 0 ] || _qav_where_tip=""
      _qav_where_next=""
      [ -z "$_qav_unres_trunk" ] || _qav_where_next="A path the trunk's CODE_GLOBS does not name is a record, read at the trunk, where the code-vs-metadata rule puts it${_qav_where_tip}. Commit it to the trunk (./scripts/register-commit.sh --role QA --message \"<message>\" <path>), or push the trunk if it is committed and not pushed, and cite the line the trunk holds, or cite it as an artifact row's '<path> <full blob sha>'. "
      [ -z "$_qav_unres_tip" ] || _qav_where_next="${_qav_where_next}A path CODE_GLOBS names is code, read at the branch tip: if the file is missing from the branch, that is a defect on the branch: send the card back to Dev. "
    fi
    [ -z "$_qav_name_bad" ] || _qav_name_next="For a test named in a pointer (path:\"name\"), quote the name as the file spells it, enough of it that it occurs exactly once in the file, or cite its line as path:line; in a test row, prose that opens the cell or follows a ';' as word:\"...\" is read as a test name, so put a space after the colon. "
    kit_refuse 1 qa-verdict-pointer-unresolved \
      "Error: ${issue_id}'s QA Verdict table has row(s) whose evidence pointer does not resolve at the revision it is read at: ${_qav_unresolved}" \
      "       A file:line/path:a-b token must name a file that exists at the revision it is read at (code, a path the trunk's" \
      "       CODE_GLOBS names, at the revision being landed; any other path at the trunk, else at that revision if the branch changed it), at a line (or range) within its length, or a path:\"name\" whose name occurs once in the file; an artifact row's '<path> <full blob sha>'" \
      "       must name a file that exists on the trunk with exactly that blob sha. (.claude/roles/qa.md step 4.)${_qav_unres_trunk:+$_qav_hand_why}" \
      "Next: re-read the file each row cites and give the pointer that is actually there at the revision it is read at — a pointer edited to resolve without re-reading is not a fix. ${_qav_where_next}${_qav_artifact_next}${_qav_dir_next}${_qav_name_next}${_qav_num_next}${_qav_word_next}Otherwise commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_quote_missing" ]; then
    kit_refuse 1 qa-verdict-quote-missing \
      "Error: ${issue_id}'s QA Verdict table has test/file:line row(s) with a pointer that has no quote of its own: ${_qav_quote_missing}" \
      "       Each path:line (or path:a-b) in a test or file:line row is followed by its own short verbatim" \
      "       quote in double quotes, e.g. 'src/add.js:12 \"return a + b\"'; a quote is checked only against" \
      "       the pointer it follows. A pipe inside a quote is written \\| (a bare | ends the table cell, and the" \
      "       rest of the quote is then read as another cell, so the pointer has no quote). (.claude/roles/qa.md step 4.)" \
      "Next: read the line of each pointer named above and put the short verbatim quote you read there right after it. A line you cannot quote does not show the claim: cite the line that does, or the AC is not met (FAIL_AC, .claude/roles/qa.md § Definition of Pass vs Fail) — do not drop the pointer or its quote to pass. Commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_quote_short" ]; then
    kit_refuse 1 qa-verdict-quote-too-short \
      "Error: ${issue_id}'s QA Verdict table has quote(s) shorter than ${KIT_QAV_MIN_QUOTE} characters: ${_qav_quote_short}" \
      "       A quote is at least ${KIT_QAV_MIN_QUOTE} characters once whitespace is normalised: a shorter fragment" \
      "       is on almost any line, so finding it there shows nothing about the claim; a quote that is the" \
      "       cited line's whole text is exempt. (.claude/roles/qa.md step 4.)" \
      "Next: quote the part of each cited line that shows the claim, at least ${KIT_QAV_MIN_QUOTE} characters of it, verbatim (a cited line shorter than that is quoted whole). A line that holds a double quote is quoted either way: escape each inner \" as \\\" inside the quote, or quote a substring of the line with no double quote in it. If no ${KIT_QAV_MIN_QUOTE} characters of that line show the claim, it does not support it: cite the line that does, or the AC is not met (FAIL_AC, .claude/roles/qa.md § Definition of Pass vs Fail). Commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_quote_not_found" ]; then
    kit_refuse 1 qa-verdict-quote-not-found \
      "Error: ${issue_id}'s QA Verdict table has row(s) whose quote is not on the cited line: ${_qav_quote_not_found}" \
      "       The quote (surrounding whitespace normalised) must be a substring of the lines of the" \
      "       path:line/path:a-b it follows, at the revision it is read at (code at the revision being landed, any other path at" \
      "       the trunk, else at that revision if the branch changed it, when the trunk's CODE_GLOBS is declared). (.claude/roles/qa.md step 4.)${_qav_quote_trunk:+$_qav_hand_why}" \
      "Next: re-read the cited line at the revision it is read at and quote what it says, or cite where the code now is. If the code no longer shows what the AC needs, the row is a FAIL (.claude/roles/qa.md § Definition of Pass vs Fail), not a re-quote. Otherwise commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_cell_bad" ]; then
    kit_refuse 1 qa-verdict-cell-refused \
      "Error: ${issue_id}'s QA Verdict table has row(s) a cell check refused: ${_qav_cell_bad}" \
      "       A cell check is the trunk's own code (scripts/qa-cell.d/<evidence kind>/), run against the" \
      "       revision being landed; what it printed is quoted above. (.claude/roles/qa.md step 4.)" \
      "Next: ${_qav_cell_next}Read what each check printed and fix what the row cites, or re-walk the AC if the check is right — a pointer edited to satisfy a check without re-reading is not a fix; commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_table_ids" ] && [ "$_qav_quoted_rows" -eq 0 ] && [ -z "$_qav_fail_rows" ] && [ -z "$_qav_human_rows" ]; then   # a FAIL row is refused below as the reason this is no PASS landing
    local _qav_k _qav_unquoted=""
    for _qav_k in $_qav_kinds; do
      case "$_qav_k" in test|file:line) ;; *) _qav_unquoted="${_qav_unquoted}${_qav_unquoted:+|}${_qav_k}" ;; esac
    done
    kit_refuse 1 qa-verdict-no-observed \
      "Error: ${issue_id}'s QA Verdict table has no test/file:line row — every AC row is one of ${_qav_unquoted} — and no row quotes a path:line the gate could re-read." \
      "       Those kinds need no quote, so a table of them gives the gate no line to re-read unless a row ends with a path:line" \
      "       and its quote; a passing qa-cell check does not stand in for one." \
      "       Give an AC row a test or file:line pointer with a verbatim quote, or end a row of another kind with the path:line of the code that shows the AC met and a verbatim quote of it, e.g. 'src/add.js:12 \"return a + b\"'." \
      "       (.claude/roles/qa.md step 4.)" \
      ${_qav_unread:+"       Quoted pointers in rows of another kind that did not count: ${_qav_unread}."} \
      "Next: read the line that shows the behaviour of one AC and cite it, with a quote of the length qa.md step 4 gives, found on that line: as the pointer of a test or file:line row, or after the existing pointer of a row of another kind (the pointer cell may end '; <path>:<line> \"<quote>\"'); commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_token_bad" ]; then
    kit_refuse 1 qa-verdict-token-invalid \
      "Error: ${issue_id}'s QA Verdict table has row(s) whose verdict is not one of the ratified tokens: ${_qav_token_bad}" \
      "       A row's verdict is exactly one of ${KIT_QAV_VERDICTS// / | }," \
      "       spelled so (case-sensitive) and nothing else. (.claude/roles/qa.md § Definition of Pass vs Fail.)" \
      "Next: a line that is not a row goes after a blank line, and one that opens with a | goes, indented, in a closed fence below a blank line; set each row named above to the token its own evidence shows (a failing row is FAIL_AC or FAIL_REGRESSION, and then this is not a PASS landing — .claude/roles/qa.md § Definition of Pass vs Fail); commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_fail_rows" ]; then
    kit_refuse 1 qa-verdict-fail \
      "Error: ${issue_id}'s QA Verdict table has FAIL row(s) on a PASS landing: ${_qav_fail_rows}" \
      "       A row whose own verdict is FAIL_AC or FAIL_REGRESSION cannot ship under an overall PASS." \
      "       (.claude/roles/qa.md step 4, § Definition of Pass vs Fail.)" \
      "Next: this is not a PASS landing. Record the card's verdict as FAIL_AC or FAIL_REGRESSION and send it back to Dev (.claude/roles/qa.md § Definition of Pass vs Fail); do not change a row's verdict to make it land." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -n "$_qav_human_rows" ]; then
    kit_refuse 1 qa-verdict-human-needed \
      "Error: ${issue_id}'s QA Verdict table has HUMAN_NEEDED row(s): ${_qav_human_rows}" \
      "       QA could not verify these AC(s): the row is a question to a human, not a PASS, so this is not a PASS landing." \
      "       (.claude/roles/qa.md § Definition of Pass vs Fail.)" \
      "Next: the principal answers the question the row cites (./scripts/ask.sh wrote it; the Answer block ends the file), or the card waits in blocked/ with a --note naming the question. Then QA re-walks the AC with the answer and sets the row to PASS (the answer is the new evidence), FAIL_AC (back to Dev), or PASS_AC_CORRECTED with [decision: D-NN] on the AC bullet; commit the card with ./scripts/register-commit.sh and re-run." \
      "       NOTHING WAS CHANGED."
  fi

  local _qav_table_ids_sorted _qav_missing _qav_extra _qav_dups
  _qav_dups="$(printf '%s\n' "$_qav_table_ids" | grep -E '.' | sort | uniq -d | tr '\n' ' ' || true)"
  if [ -n "$_qav_dups" ]; then
    kit_refuse 1 qa-verdict-ac-duplicate \
      "Error: ${issue_id}'s QA Verdict table has more than one row for the same AC id: ${_qav_dups% }" \
      "       The table has exactly one row per AC id. An AC with several pieces of evidence is ONE row" \
      "       whose pointer cell lists them all, each pointer followed by its own quote. (.claude/roles/qa.md step 4.)" \
      "Next: merge the rows of each id named above into one row — the verdict its evidence shows, and every pointer with its own quote in the pointer cell, e.g. 'README.md:2 \"first quote\"; src/a.js:8 \"second quote\"'. Commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi
  _qav_table_ids_sorted="$(printf '%s\n' "$_qav_table_ids" | grep -E '.' | sort -u || true)"
  if [ "$_qav_table_ids_sorted" != "$_qav_ac_ids" ] || [ "$_qav_noid" -gt 0 ]; then
    local _qav_noid_txt="" _qav_noid_next=""
    _qav_missing="$(comm -23 <(printf '%s\n' "$_qav_ac_ids") <(printf '%s\n' "$_qav_table_ids_sorted") | tr '\n' ' ')"
    _qav_extra="$(comm -13 <(printf '%s\n' "$_qav_ac_ids") <(printf '%s\n' "$_qav_table_ids_sorted") | tr '\n' ' ')"
    if [ "$_qav_noid" -gt 0 ]; then
      _qav_noid_txt="; and ${_qav_noid} row(s) with no AC id (an empty, '-' or '—' id)"
      _qav_noid_next="give each row with no AC id the id it grades, or remove it; "
    fi
    kit_refuse 1 qa-verdict-ac-mismatch \
      "Error: ${issue_id}'s QA Verdict table's AC ids do not match its AC checklist one for one." \
      "       Missing from the table: ${_qav_missing:-none}. Extra in the table: ${_qav_extra:-none}${_qav_noid_txt}." \
      "       (.claude/roles/qa.md step 4.)" \
      "Next: walk each missing AC and add its row, remove each extra row (a line that is not a row goes after a blank line, and one that opens with a | goes, indented, in a closed fence below a blank line); ${_qav_noid_next}commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused. An id-shaped checklist bullet anywhere above the table ('- [ ] <word> — …', or with '-' or ':') is read as an AC id: a plan or task checklist goes below the table, as the template's '## Spec / Plan' is, or drops its box." \
      "       NOTHING WAS CHANGED."
  fi

  if [ -z "$_qav_shadow_seen" ] || [ -n "$_qav_shadow_bad" ]; then
    kit_refuse 1 qa-verdict-shadow-missing \
      "Error: ${issue_id}'s QA Verdict table has no filled 'shadow-check' row." \
      "       State 'assertions removed: none', or each removed/weakened assertion with its replacement." \
      "       (.claude/roles/qa.md step 4.)" \
      "Next: read the diff for removed or weakened assertions, fill the shadow-check row with what you found; commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  _KIT_REFUSE_COLLECT=""
  [ -z "$_qav_errexit" ] || set -e
  if [ -n "$_qav_collected" ]; then
    if command -v kit_refuse_flush >/dev/null 2>&1; then kit_refuse_flush "$_qav_collected" "Error: ${issue_id}'s QA Verdict table has <n> problems: <rule ids>."
    elif [ -s "$_qav_collected" ]; then
      # Only the kit_refuse that holds kit_refuse_flush collects, so this cannot happen with the kit's own refuse.sh; if it does, the
      # table was refused and nothing can print why, so the check fails closed rather than return 0.
      rm -f "$_qav_collected"
      printf '%s\n' "Error: ${issue_id}'s QA Verdict table was refused, and lib/refuse.sh has no kit_refuse_flush to say why: the kit's libraries are mixed. Restore scripts/lib from the trunk and re-run." >&2
      exit 1   # exit-class: internal
    else rm -f "$_qav_collected"; fi
  fi
}

# ── _forks_entry_ids <repo> <rev> <register-path> <heading-mark> <id-shape> ────────────────────
#   The ids of the entries <register-path> holds at <rev>, one per line, sorted; nothing when the
#   file is absent there. Only a heading whose id is the register's declared <id-shape>, followed
#   by a space or the end of the line (the boundary kit_decision_register_live uses), is an entry,
#   so a prose heading ('### Notes') is not one. A fenced example heading still is: the register is read by
#   its heading prefix, as its own readers read it, and a fence rule here would make this one disagree with them.
_forks_entry_ids() {
  local body
  body="$(kit_register_read "$1" "$2" "$3")" || { _kit_reg_note "git could not read ${2}:${3}"; return 0; }
  printf '%s\n' "$body" | LC_ALL=C awk -v m="$4" '
    index($0,m)==1 { id=substr($0,length(m)+1); sub(/[[:space:]].*$/,"",id); print id }' \
    | { grep -xE "${5}" || true; } | sort -u || true
}

# ── _forks_id_canon <text> ─────────────────────────────────────────────────────────────────────
#   <text> with the leading zeros of every number after a hyphen dropped: an id is its integer, so
#   X-8, X-008 and a slice's X-8-s01 and X-008-s1 are each one id.
_forks_id_canon() { printf '%s' "$1" | sed -E 's/(-s?)0+([0-9])/\1\2/g'; }

# ── _forks_cards_on <file-list> <ids> ──────────────────────────────────────────────────────────
#   Of the work-item ids in <ids> (whitespace-separated), those that name a card file in
#   <file-list> (git ls-tree paths): a '<id>-*.md' under progress/, in any column or a slice's
#   subtasks/ folder, the id and the file name compared as integers. One per line, each in
#   _forks_id_canon's spelling, sorted, unique.
_forks_cards_on() {
  local files t ct
  files="$(_forks_id_canon "$1")"
  for t in $2; do
    ct="$(_forks_id_canon "$t")"
    if [ "$(grep -cE "(^|/)${ct}-[^/]*\.md\$" <<< "$files" || true)" -gt 0 ]; then printf '%s\n' "$ct"; fi
  done | sort -u || true
}

# ── _forks_window_entries <repo> <card-id> <register-path> <heading-mark> <id-shape> <lo-commit> <hi-rev> <tip-rev> ─
#   The attribution half of kit_forks_check: which register entries ADDED on the trunk between
#   <lo-commit> (where the card left 'todo/') and <hi-rev> belong to THIS card — an entry whose
#   heading is absent at <lo-commit>'s parent and present at <hi-rev>; an edit to an existing
#   entry is not attributed here. One line per added entry, tab-separated:
#     MINE <TAB> <id>
#     UNATTRIBUTED <TAB> <id> <TAB> <sha> <TAB> <subject> (the commit that added it, else the last that touched it)
#   or, when the half could not run, the one line: SKIPPED <TAB> <reason>.
#   Attribution reads the entry's Provenance paragraph at <tip-rev> (the trunk tip), whatever
#   <hi-rev> is: a Provenance fix committed after the window's end still counts. The work-item ids
#   it names attribute it; a Provenance that names none and says 'no work item' (any case) attributes
#   the entry to nobody; with neither, the subject of the one window commit that ADDED the entry's
#   heading does (a later commit that edits it does not).
#   An id attributes only if it names a card file on <tip-rev> (progress/**/<id>-*.md, any column);
#   an id that names none counts as no id. An entry left with no id is UNATTRIBUTED, never silently
#   skipped. Work-item ids are '<PREFIX>-N' or a slice's '<PREFIX>-N-sM', the prefix taken from
#   the card's own id, and match as integers (X-8 is X-008) and whole: a slice id is not its parent. An entry attributed only
#   to other cards prints nothing.
_forks_window_entries() {
  local repo="$1" issue_id="$2" path="$3" mark="$4" shape="$5" lo="$6" hi="$7" tip="$8"
  local pre tokre added files tipcopy ctable="" c cids d prov last_c last_s add_c add_s sha_c cd kept subjects
  pre="${issue_id%%-[0-9]*}"
  if [ "$pre" = "$issue_id" ]; then
    printf 'SKIPPED\t%s\n' "${issue_id} is not a <PREFIX>-N work-item id, so no entry can be matched to it"
    return 0
  fi
  if ! git -C "$repo" rev-parse -q --verify "${lo}^" >/dev/null 2>&1; then
    printf 'SKIPPED\t%s\n' "the commit that moved ${issue_id} out of todo/ has no parent to start the window from"
    return 0
  fi
  tokre="\\b${pre}-[0-9]+(-s[0-9]+)?\\b"
  added="$(comm -13 <(_forks_entry_ids "$repo" "${lo}^" "$path" "$mark" "$shape") <(_forks_entry_ids "$repo" "$hi" "$path" "$mark" "$shape"))"
  [ -n "$added" ] || return 0
  files="$(git -C "$repo" -c core.quotePath=off ls-tree -r --name-only "$tip" -- progress 2>/dev/null || true)"
  tipcopy="$(kit_register_read "$repo" "$tip" "$path")" || { _kit_reg_note "git could not read ${tip}:${path}"; tipcopy=""; }
  for c in $(git -C "$repo" log --no-renames --reverse --format=%H "${lo}^..${hi}" -- "$path" 2>/dev/null || true); do
    cids="$(kit_decisions_touched_by_diff "$repo" "${c}^" "$c" "$path" "$mark")"
    for d in $cids; do ctable="${ctable}${c} ${d}"$'\n'; done
  done
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    prov="$(printf '%s\n' "$tipcopy" | LC_ALL=C awk -v m="$mark" -v d="$d" '
      fin { next }
      index($0,m)==1 { id=substr($0,length(m)+1); sub(/[[:space:]].*$/,"",id); if (f) { fin=1; next } f=(id==d); next }
      f && /^## / { fin=1; next }
      f && !p && /^\*\*Provenance\.\*\*/ { p=1; print; next }
      f && p { if ($0 ~ /^[[:space:]]*$/ || $0 ~ /^\*\*[^*]+\*\*/) { fin=1; next } print }')"
    kept="$(_forks_cards_on "$files" "$(grep -oE "$tokre" <<< "$prov" || true)")"
    if [ -z "$kept" ] && [ "$(grep -ciE 'no work item' <<< "$prov" || true)" -gt 0 ]; then continue; fi
    last_c=""; last_s=""; add_c=""; add_s=""; subjects=""
    while read -r sha_c cd; do
      [ "$cd" = "$d" ] || continue
      last_c="$sha_c"; last_s="$(git -C "$repo" log -1 --format=%s "$sha_c" 2>/dev/null || true)"
      if ! grep -qx -- "$d" <<< "$(_forks_entry_ids "$repo" "${sha_c}^" "$path" "$mark" "$shape")" \
         && grep -qx -- "$d" <<< "$(_forks_entry_ids "$repo" "$sha_c" "$path" "$mark" "$shape")"; then
        subjects="${last_s}"$'\n'; add_c="$sha_c"; add_s="$last_s"
      fi
    done <<< "$ctable"
    if [ -z "$kept" ]; then kept="$(_forks_cards_on "$files" "$(grep -oE "$tokre" <<< "$subjects" || true)")"; fi
    if [ -z "$kept" ]; then
      if [ -z "$last_c" ]; then last_c="$hi"; last_s="$(git -C "$repo" log -1 --format=%s "$hi" 2>/dev/null || true)"; fi
      # Name the commit that added the entry (the one whose subject was read); else the last that touched it.
      if [ -n "$add_c" ]; then last_c="$add_c"; last_s="$add_s"; fi
      printf 'UNATTRIBUTED\t%s\t%s\t%s\n' "$d" "$last_c" "$last_s"
    elif grep -qx "$(_forks_id_canon "$issue_id")" <<< "$kept"; then
      printf 'MINE\t%s\n' "$d"
    fi
  done <<< "$added"
  return 0
}

# ── _forks_sub_excl_for <card-id> ──────────────────────────────────────────────────────────────
#   The pathspec that keeps a PARENT card's globs off its slices' files (subtasks/<parent>/...),
#   whose names start with the parent's id; a slice's own card lives there, so its globs keep that
#   folder. Prints nothing for a slice.
_forks_sub_excl_for() {
  case "$1" in
    *-s[0-9]*) : ;;
    *) printf '%s\n' ":(exclude,glob)**/subtasks/**" ;;
  esac
}

# ── kit_card_leave_todo <card-id> <repo> <old-rev> ─────────────────────────────────────────────
#   Where the card's own history shows it leaving a 'todo/' column: prints "<commit><TAB><old path>"
#   or nothing (minted straight into another column). The card's identity is its ID, never its
#   content: card templates are mostly boilerplate, so a similarity-following history read
#   (log --follow) can report a new card as a copy of an earlier, similar one and continue down THAT
#   card's history. So this reads by the id-anchored path: the earliest <old-rev> commit that deleted
#   a 'todo/<id>-*.md' file, with --no-renames (a move out of todo/ is then a plain delete there); the
#   card's text as it stood in todo/ is that commit's parent's copy.
kit_card_leave_todo() {
  local issue_id="$1" repo="$2" old_rev="$3" log line commit="" lc="" lp="" excl
  local -a sub_excl=()
  excl="$(_forks_sub_excl_for "$issue_id")"
  [ -z "$excl" ] || sub_excl=("$excl")
  log="$(git -C "$repo" -c core.quotePath=off log --no-renames --diff-filter=D --name-only \
    --format='COMMIT %H' "$old_rev" -- ":(glob)**/todo/${issue_id}-*.md" ${sub_excl[@]+"${sub_excl[@]}"} 2>/dev/null || true)"
  while IFS= read -r line; do
    case "$line" in
      COMMIT*) commit="${line#COMMIT }"; continue ;;
      */todo/"${issue_id}"-*.md) lc="$commit"; lp="$line" ;;
    esac
  done <<< "$log"
  # git logs newest-first: the LAST assignment above (not the first) is the earliest commit —
  # a card can only leave todo/ once in the ordinary flow, but the loop runs to completion either
  # way so the oldest wins if it ever happened twice.
  [ -z "$lc" ] || printf '%s\t%s\n' "$lc" "$lp"
}

# ── _forks_reads_begin / _forks_reads_end <what> ──────────────────────────────────────────────
#   The register and citation readers record a failed read in KIT_BP_FAIL_FILE (lib/decision-register.sh);
#   a check that reads them with no file named takes a read that failed for "no register" or "nothing
#   cited". _begin names one and sets _forks_reads_own=1 in the caller (which declares it local) when it
#   did; _end, called by that owner after the reads, refuses forks-register-unreadable if any read failed.
_forks_reads_begin() {
  _forks_reads_own=0
  [ -z "${KIT_BP_FAIL_FILE:-}" ] || return 0
  KIT_BP_FAIL_FILE="$(mktemp "${TMPDIR:-/tmp}/forks-reads.XXXXXX" 2>/dev/null || true)"
  if [ -z "$KIT_BP_FAIL_FILE" ]; then
    kit_refuse 1 forks-register-unreadable \
      "Error: could not create a scratch file to watch the register and citation reads of the 'forks:' check — refusing rather than skipping it." \
      "Next: free disk space or make \$TMPDIR writable, then re-run the command that refused; if it still refuses, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  _forks_reads_own=1
}
_forks_reads_drop() {  # a refusal inside the window exits, so the file is removed first
  [ "${_forks_reads_own:-0}" = 1 ] && [ -n "${KIT_BP_FAIL_FILE:-}" ] && rm -f "$KIT_BP_FAIL_FILE"
  return 0
}
_forks_reads_end() {  # <what> — <what> names the check in the message
  local f="${KIT_BP_FAIL_FILE:-}" why nxt
  [ "${_forks_reads_own:-0}" = 1 ] || return 0
  KIT_BP_FAIL_FILE=""
  if [ -n "$f" ] && [ -s "$f" ]; then
    why="$(head -n 2 "$f" | tr '\n' ' ' | cut -c1-300)"
    rm -f "$f"
    nxt="Next: re-run the command that refused: a read of a local scratch copy that failed is a local fault, and a re-run clears it. If it refuses again and the line above names a file, not <rev>:<path>, restore that file from version control or the release zip, or fix the id shape declared in REGISTERS in scripts/check-board.sh; if <rev>:<path> keeps failing, run git fetch (git fetch --unshallow when the clone is shallow or partial) and re-run, and if it still fails stop and hand off."
    kit_refuse 1 forks-register-unreadable \
      "Error: a read the ${1} check makes failed (${why}) — it will not take an empty answer for 'no register' or 'nothing cited'." \
      "$nxt" \
      "       NOTHING WAS CHANGED."
  fi
  rm -f "$f"
}

# _qav_refuse_unclosed_fence <card-id> <open[ end]> — refuse a card whose fence nothing closes, naming the line it opened
# on (<open>) and, when its list item or quote ended it, the line that did (<end>): the Next differs, since a closer
# added after that line opens a fence of its own. Both landing routes (kit_ac_drift_check, kit_qa_verdict_check) call it.
_qav_refuse_unclosed_fence() {
  local issue_id="$1" uc_open uc_end
  read -r uc_open uc_end <<< "$2"
  if [ -n "$uc_end" ]; then
    kit_refuse 1 forks-ac-unclosed-fence \
      "Error: ${issue_id} has a code fence that opens on line ${uc_open} inside a list item or quote that ends on line ${uc_end}, before the fence closes: the unindented (or unquoted) line ends the item and its fence, so the fence's remaining lines are outside it." \
      "Next: indent every line of the fence, its content and its closing line, to the item's text (as far in as the opening line's text), or put them under the same '>' markers, so the whole fence sits inside the item; or close the fence on a line before line ${uc_end}. Then commit the card to the trunk with ./scripts/register-commit.sh and re-run the command that refused. NOTHING WAS CHANGED."
  fi
  kit_refuse 1 forks-ac-unclosed-fence \
    "Error: ${issue_id} has a code fence that opens on line ${uc_open} and is never closed above its '## QA Verdict', so everything after it reads as code." \
    "Next: close the fence on line ${uc_open}: add a line holding only its backticks or tildes (as many as it opened with) after its last line; if it is closed and quotes that heading, quote the heading without its leading '#'s. Then commit the card to the trunk with ./scripts/register-commit.sh and re-run the command that refused. NOTHING WAS CHANGED."
}

# ── kit_ac_drift_check <card-file> <card-id> <repo> <leave-commit> <leave-path> ────────────────
#   The AC-drift half of the forks check, callable on its own: move-issue.sh calls it at qa_complete
#   so a direct-to-trunk card is held to the rule the landing holds. <leave-commit> and <leave-path>
#   are kit_card_leave_todo's two fields (empty when the card never left a 'todo/' column, which
#   prints FORKS_AC_DRIFT_CHECK: did not run). A ruling written straight into an AC's own text never
#   touches the register and never adds a '[decision: D-NN]' citation, so the register derivation
#   cannot see it; the only trace is the AC TEXT itself changing after the card was underway, and
#   "underway" is the card's own file history, never a commit subject a hand edit could spoof.
#   Refuses through kit_refuse with forks-ac-unclosed-fence (a fence nothing closes, first), forks-ac-unread (an AC counted whose
#   text cannot be read, in either copy), forks-ac-changed-uncited, forks-ac-ungraded (a checklist line of
#   '## Acceptance Criteria', or a refactor card's '## Behaviors Preserved', the QA gate cannot grade one for one) and forks-ac-none (no AC at all).
kit_ac_drift_check() {
  local src="$1" issue_id="$2" repo="$3" leave_commit="$4" leave_path="$5"
  local new_body old_body ac_ids old_ids new_then_ids ac ac_old ac_new tpl_texts scratch old_card drift="" removed="" stray id_shape='D-[0-9]+' _forks_reads_own unclosed
  local old_pop unread="" unread_old=""
  local _kit_reg_label="$src (a scratch copy of its AC text)"

  new_body="$(LC_ALL=C awk '/^## QA Verdict[[:space:]]*$/{exit} {print}' "$src")"
  # A fence that does not close leaves what follows it read as code, or outside its list item: refused first, by its line.
  unclosed="$(_qav_unclosed_fence "$new_body")"
  [ -z "$unclosed" ] || _qav_refuse_unclosed_fence "$issue_id" "$unclosed"
  # The population next, on every route: a checklist line the QA gate's reader would drop is never
  # graded, and a card with no AC has nothing to grade — whether or not the card ever sat in todo/.
  stray="$(_qav_ac_stray_bullets "$new_body")"
  if [ -n "$stray" ]; then
    kit_refuse 1 forks-ac-ungraded \
      "Error: ${issue_id}'s '## Acceptance Criteria' (a refactor card's '## Behaviors Preserved') holds lines the QA gate cannot grade one for one, so no verdict row would ever cover them:" \
      "$(printf '%s\n' "$stray" | sed 's/^/         /')" \
      "       An AC is a line that starts '- [ ] <id> — ' (or '1. [ ] <id> — '): an id of letters and digits that is not followed by '-' and a letter or digit, then a dash, em-dash or colon. One id, one line." \
      "Next: rewrite each line above as '- [ ] <id> — <text>' (AC<n>; B<n> on a refactor card), one distinct id per line (or, if it is not a criterion, make it plain prose — not a checklist line), commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused. A criterion you are dropping stays on the card as '- [ ] ~~<id> — <text>~~ [decision: D-NN]'. NOTHING WAS CHANGED."
  fi
  if [ -z "$(_qav_ac_ids "$new_body")" ]; then
    kit_refuse 1 forks-ac-none \
      "Error: ${issue_id} has no acceptance criterion: no '- [ ] <id> — <text>' line before its QA Verdict, so there is nothing for QA to grade." \
      "       (the card template's '## Acceptance Criteria' section; a refactor card's '## Behaviors Preserved'.)" \
      "Next: add the card's acceptance criteria to '## Acceptance Criteria' (a refactor card's '## Behaviors Preserved') as '- [ ] AC1 — <text>' lines (B1 there), commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused. NOTHING WAS CHANGED."
  fi
  if [ -z "$leave_commit" ]; then
    echo "FORKS_AC_DRIFT_CHECK: did not run — ${issue_id}'s history shows no move out of a todo/ column (minted straight into another column)."
    return 0
  fi
  old_body="$(git -C "$repo" show "${leave_commit}^:${leave_path}" 2>/dev/null \
    | LC_ALL=C awk '/^## QA Verdict[[:space:]]*$/{stop=1} !stop{print}')"
  # A changed bullet answers for itself: the citation must be ON that bullet's checklist line
  # (the text _qav_ac_bullet_text reads; what changed is _qav_ac_bullet_block's), so a citation elsewhere on the card — in
  # another AC, in the Activity — never covers it. kit_decisions_cited reads a file, so the
  # bullet goes through a scratch file (with none, every changed bullet reads uncited: the landing
  # refuses, never passes).
  _forks_reads_begin
  scratch="$(mktemp "${TMPDIR:-/tmp}/forks-ac-bullet.XXXXXX")" || scratch=""
  old_card="$(mktemp "${TMPDIR:-/tmp}/forks-ac-old.XXXXXX")" || old_card=""
  [ -z "$old_card" ] || git -C "$repo" show "${leave_commit}^:${leave_path}" 2>/dev/null | _qav_cut_comments | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//' > "$old_card" || true
  ac_ids="$(_qav_ac_ids "$new_body")"
  # An AC that left todo/ as the template's own placeholder text was never a ruling: writing it, or deleting the placeholders the card does not use, is authoring and not drift. Without
  # this the printed route of card-template-placeholder (fill the line in) ran into forks-ac-changed-uncited, whose own Next asked to restore the placeholder. Only a line holding a
  # placeholder token is that text (_kit_template_literals): a template's fixed criterion whose `<` is prose, `latency < 200ms`, is a ruling once the card leaves todo/, like any other.
  tpl_texts="$(_kit_template_ac_texts "$repo" "${leave_commit}^")"
  old_pop="$(_qav_ac_ids "$old_body")"
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    ac_old="$(_qav_ac_bullet_block "$old_body" "$ac")"
    ac_new="$(_qav_ac_bullet_block "$new_body" "$ac")"
    # An id the count reads in a copy whose text the comparison cannot read there is never read as unchanged or as
    # new: refused (forks-ac-unread, below), so a reader that misses a bullet fails closed.
    if [ -z "$ac_new" ]; then unread="${unread}${unread:+, }$ac"; continue; fi
    if [ -z "$ac_old" ] && grep -qx -- "$ac" <<< "$old_pop"; then
      if [ -n "$scratch" ]; then
        _qav_ac_bullet_text "$new_body" "$ac" > "$scratch"
        [ -z "$(kit_decisions_cited "$scratch" "$id_shape")" ] || continue
      fi
      unread_old="${unread_old}${unread_old:+, }$ac"; continue
    fi
    # A bullet absent from the leave-todo revision (a new AC added after todo) is not a
    # TEXT CHANGE of an existing ruling — nothing to compare, so it is not drift.
    [ -n "$ac_old" ] || continue
    [ "$ac_old" != "$ac_new" ] || continue
    [ -z "$tpl_texts" ] || ! grep -qxF -- "$ac_old" <<< "$tpl_texts" || continue
    if [ -n "$scratch" ]; then
      _qav_ac_bullet_text "$new_body" "$ac" > "$scratch"
      [ -z "$(kit_decisions_cited "$scratch" "$id_shape")" ] || continue
    fi
    drift="${drift}${drift:+, }$ac"
  done <<< "$(printf '%s\n' "$ac_ids")"
  # An AC the card had when it left todo/ and no longer lists was removed or renamed: that is a
  # ruling too. Its bullet is gone, so the citation is read where text still exists on the card.
  old_ids="$(_qav_ac_ids_then "$old_body")"
  new_then_ids="$(_qav_ac_ids_then "$new_body")"
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    grep -qx -- "$ac" <<< "$new_then_ids" && continue
    ac_old="$(_qav_ac_bullet_block "$old_body" "$ac")"
    [ -z "$tpl_texts" ] || [ -z "$ac_old" ] || ! grep -qxF -- "$ac_old" <<< "$tpl_texts" || continue
    _qav_ac_removal_cited "$src" "$new_body" "$ac" "$id_shape" "$scratch" "$old_card" || removed="${removed}${removed:+, }$ac"
  done <<< "$old_ids"
  rm -f "$scratch" "$old_card"
  _forks_reads_end "AC-drift"

  if [ -n "$unread" ]; then
    kit_refuse 1 forks-ac-unread \
      "Error: ${issue_id} lists ${unread} among its acceptance criteria, but the checklist line of each cannot be read where it stands, so the landing cannot tell whether it changed after the card left its 'todo/' column (${leave_commit:0:9}). The two readings of the card disagree about that line." \
      "Next: begin each of those lines with its '- [ ] <id> — ', moving anything before it to a line of its own, commit the card to the trunk with ./scripts/register-commit.sh, then re-run the command that refused. NOTHING WAS CHANGED."
  fi
  if [ -n "$unread_old" ]; then
    kit_refuse 1 forks-ac-unread \
      "Error: ${issue_id} as it left its 'todo/' column (${leave_commit:0:9}) listed ${unread_old} among its acceptance criteria, but the checklist line of each cannot be read in that copy, so the landing cannot tell whether it has changed since, and that copy cannot be edited." \
      "Next: put the register id of the ruling each criterion stands on now on its checklist line (${unread_old}) as '[decision: D-NN]', and name that id in the card's 'forks:' ('forks: [D-NN]'). If no entry decided it, record the ruling in the register first (or ask for it: ./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\"). Then commit the card to the trunk with ./scripts/register-commit.sh and re-run the command that refused. NOTHING WAS CHANGED."
  fi
  if [ -n "$removed" ]; then
    kit_refuse 1 forks-ac-changed-uncited \
      "Error: ${issue_id}'s AC text changed after the card left its 'todo/' column (${leave_commit:0:9}): ${removed} was on the card then and is not now, and no '[decision: D-NN]' citation covers the removal." \
      "       Dropping or renaming an AC is a ruling as much as rewording one — the criterion is frozen once the card leaves 'todo/'." \
      "       (process/MANUAL.md § Execution discipline item 6.)" \
      "Next: cite the ruling that removed ${removed} in either form: a line in the card's '## Activity' that names it and carries '[decision: D-NN]', or keep the bullet on the card struck through — '- [ ] ~~AC<n> — <text>~~ [decision: D-NN]'. If no entry decided it, record the ruling in the register first (or ask for it: ./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\"), or restore the AC. Then commit the card to the trunk with ./scripts/register-commit.sh and re-run the command that refused. NOTHING WAS CHANGED."
  fi
  if [ -n "$drift" ]; then
    kit_refuse 1 forks-ac-changed-uncited \
      "Error: ${issue_id}'s AC text changed after the card left its 'todo/' column (${leave_commit:0:9}), and the changed bullet carries no '[decision: D-NN]' citation of its own: ${drift}" \
      "       A ruling written straight into an AC is still a fork — cite the id that decided it on the checklist line of the bullet that changed; a citation elsewhere on the card does not cover it. A bullet is its checklist line and the lines under it, so wording added there changed it." \
      "       (process/MANUAL.md § Execution discipline item 6.)" \
      "Next: put the register id that decided the change on the changed bullet itself (${drift}) as '[decision: D-NN]', on its checklist line, and name that id in the card's 'forks:' ('forks: [D-NN]'): a ruling written into an AC is a fork the field must carry. If no entry decided it, record the ruling in the register first (or ask for it: ./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\"), or restore the AC's earlier text." \
      "       NOTHING WAS CHANGED."
  fi
}

# ── _forks_cited_ids <card-file> <repo> <leave-commit> <leave-path> <id-shape> [<live-ids>] ────
#   The D-NN ids the card CITES, for the 'forks:' derivation: every '[decision: D-NN]' in the card
#   except those on an AC bullet unchanged since the card left 'todo/' — an AC that cites a ruling
#   made elsewhere applies it, it does not resolve it — and, on any line that is no AC bullet, those of a
#   ruling in <live-ids> (the entries the register held before the card
#   left 'todo/' and the window has not changed since, one per line): the register's format law writes a citation of a ruling already
#   made as '[decision: D-NN]', wherever the card says so. A citation on a bullet changed or added after
#   'todo/', or of an id not in <live-ids>, counts. With no leave-todo commit (or none of its bullets
#   readable) nothing is exempt. An AC bullet is the lines of an id-shaped checklist item (the QA gate's
#   reader, whatever heading it stands under); a citation on a line that starts inside a comment is no citation; the bullet reader is kit_ac_drift_check's, and so is the citation
#   reader (kit_decisions_cited), over scratch copies: the card minus the unchanged bullet lines and
#   every line that is no AC bullet, and that remainder alone.
_forks_cited_ids() {
  local src="$1" repo="$2" leave_commit="$3" leave_path="$4" id_shape="$5" live="${6:-}"
  local _kit_reg_label="$src (a scratch copy of its text)"
  local new_body old_body ac ac_old ac_new skipnos="" acnos="" scratch line in_body=1 lineno=0
  local sec_scratch="" sec_id core_ids sec_ids kept=""
  new_body="$(LC_ALL=C awk '/^## QA Verdict[[:space:]]*$/{exit} {print}' "$src")"
  if [ -n "$leave_commit" ]; then
    old_body="$(git -C "$repo" show "${leave_commit}^:${leave_path}" 2>/dev/null \
      | LC_ALL=C awk '/^## QA Verdict[[:space:]]*$/{over=1} !over{print}')"
  fi
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    acnos="${acnos} $(_qav_ac_bullet_linenos "$new_body" "$ac")"
    [ -n "$leave_commit" ] || continue
    ac_old="$(_qav_ac_bullet_block "$old_body" "$ac")"
    ac_new="$(_qav_ac_bullet_block "$new_body" "$ac")"
    [ -z "$ac_old" ] || [ "$ac_old" != "$ac_new" ] || skipnos="${skipnos} $(_qav_ac_bullet_linenos "$new_body" "$ac")"
  done <<< "$(_qav_ac_ids "$new_body")"
  # A scratch copy it cannot make is a card read whole: every bullet counts, and a citation inside a comment too, so the
  # check refuses more, never less.
  scratch="$(mktemp "${TMPDIR:-/tmp}/forks-cited.XXXXXX")" || scratch=""
  sec_scratch="$(mktemp "${TMPDIR:-/tmp}/forks-cited-sec.XXXXXX")" || sec_scratch=""
  if [ -z "$scratch" ] || [ -z "$sec_scratch" ]; then
    rm -f "$scratch" "$sec_scratch"
    _kit_reg_label="$src"
    kit_decisions_cited "$src" "$id_shape" | sort -u || true
    return 0
  fi
  : > "$scratch"; : > "$sec_scratch"
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    case "$line" in "## QA Verdict"*) in_body=0 ;; esac
    if [ "$in_body" = 1 ]; then
      # An unchanged AC applies a ruling made elsewhere: the whole of its item is skipped, wherever it wraps its citation.
      case " $skipnos " in *" $lineno "*) continue ;; esac
      # A line of an AC bullet is read whole, whatever heading it stands under.
      case " $acnos " in *" $lineno "*) printf '%s\n' "$line" >> "$scratch"; continue ;; esac
    fi
    # Any other line, a bullet struck through completely (a recorded removal) among them, may cite a ruling already made.
    printf '%s\n' "$line" >> "$sec_scratch"
  done < <(_qav_cut_comments cites < "$src")   # line for line; a line inside a comment an earlier line opened cites nothing
  core_ids="$(kit_decisions_cited "$scratch" "$id_shape" | sort -u || true)"
  sec_ids="$(kit_decisions_cited "$sec_scratch" "$id_shape" | sort -u || true)"
  rm -f "$scratch" "$sec_scratch"
  while IFS= read -r sec_id; do
    [ -n "$sec_id" ] || continue
    grep -qx -- "$sec_id" <<< "$live" || kept="${kept}${sec_id}"$'\n'
  done <<< "$sec_ids"
  printf '%s\n%s\n' "$core_ids" "$kept" | grep -E "^${id_shape}\$" | sort -u || true
}

# ── kit_forks_check <card-file> <card-id> <repo> <old-rev> <new-rev> <check-board-path> ────────
kit_forks_check() {
  local src="$1" issue_id="$2" repo="$3" old_rev="$4" new_rev="$5" check_board="$6"
  local _forks_line _forks_ids="" _forks_inner _forks_n_tokens _forks_n_ids
  local _forks_declared _forks_regs _forks_cited _forks_id_shape
  local _forks_live_all="" _forks_seen_all=""
  local _freg_path _freg_mark _freg_shape _forks_branch_reg _fr_retired _fr_trunk
  local _forks_bad="" _fid _forks_derived _forks_missing_ids="" _forks_live_before="" _fl_ids _fl_changed _fl_end _fl_bret _fl_bfile _kit_reg_label=""
  local _forks_leave_commit="" _forks_leave_path="" _forks_excl
  local _forks_win_end="" _forks_win_bound="" _fwe_line _fwe_commit="" _fwe_state="" _forks_win_log
  local _forks_win_mine="" _forks_win_unattr="" _fwk _fwi _fws _fwp _fwj _forks_win_out _forks_unattr_msg=""
  local _forks_unattr_first="" _forks_unattr_reg="" _forks_sub_excl=() _forks_win_skip="" _forks_win_mine_txt="" _forks_reads_own

  _forks_line="$(kit_card_field "$src" forks)"
  if [ -z "$_forks_line" ]; then
    kit_refuse 1 forks-missing \
      "Error: ${issue_id} has no 'forks:' field." \
      "       State the fork ids this card resolved ('forks: [D-NN, ...]') or 'forks: none' if it resolved none." \
      "       (process/MANUAL.md § Execution discipline item 6; requirements/DECISIONS.md § Which decisions live HERE.)" \
      "Next: add the 'forks:' field to the card — the D-NN ids of the register entries this card added or changed, or 'none' only if it resolved no fork — and commit the card, then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi
  case "$_forks_line" in
    none) : ;;
    \[*\])
      _forks_inner="${_forks_line#\[}"; _forks_inner="${_forks_inner%\]}"
      _forks_ids="$(printf '%s' "$_forks_inner" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -E '^D-[0-9]+$' || true)"
      _forks_n_tokens="$(printf '%s' "$_forks_inner" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -c . || true)"
      _forks_n_ids="$(printf '%s\n' "$_forks_ids" | grep -c . || true)"
      if [ -z "$_forks_inner" ] || [ "${_forks_n_tokens:-0}" -eq 0 ] || [ "${_forks_n_tokens:-0}" -ne "${_forks_n_ids:-0}" ] 2>/dev/null; then
        kit_refuse 1 forks-malformed \
          "Error: ${issue_id}'s 'forks:' field is not 'none' or a list of D-NN ids: forks: ${_forks_line}" \
          "       (process/MANUAL.md § Execution discipline item 6; requirements/DECISIONS.md § Which decisions live HERE.)" \
          "Next: rewrite the field as 'forks: none' or 'forks: [D-NN, ...]' and commit the card, then re-run the command that refused." \
          "       NOTHING WAS CHANGED."
      fi
      ;;
    *)
      kit_refuse 1 forks-malformed \
        "Error: ${issue_id}'s 'forks:' field is not 'none' or a list of D-NN ids: forks: ${_forks_line}" \
        "       (process/MANUAL.md § Execution discipline item 6; requirements/DECISIONS.md § Which decisions live HERE.)" \
        "Next: rewrite the field as 'forks: none' or 'forks: [D-NN, ...]' and commit the card, then re-run the command that refused." \
        "       NOTHING WAS CHANGED."
      ;;
  esac

  _forks_declared="$(kit_registers_declared "$check_board")" || _forks_declared=""
  if [ -z "$_forks_declared" ]; then
    kit_refuse 1 forks-register-undeclared \
      "Error: could not read a 'REGISTERS=' declaration from ${check_board#"$repo"/}." \
      "       The 'forks:' check derives its register set from check-board.sh's own declaration" \
      "       (the same one arm [l] resolves citations against) and never guesses a path." \
      "Next: restore the REGISTERS= declaration in scripts/check-board.sh from version control or the release zip; do not hard-code a register path anywhere else. If the file was not yours to change, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  _forks_reads_begin
  # Only registers declared with the D-NN shape are read here; arm [l] reads each declared register's own shape.
  _forks_regs="$(printf '%s\n' "$_forks_declared" | LC_ALL=C awk -F'|' '$3 == "D-[0-9]+" { print }')"
  # THE ONE READER: kit_decisions_cited (lib/decision-register.sh) — case-insensitive label,
  # spacing-tolerant, list- and range-aware — the same reader arm (l) and arm (r) read a citation
  # through. A second regex here would let one caller read a citation another cannot see. Called unconditionally, like kit_decision_register_live below:
  # both are sourced by every caller before this file, same as this file's own functions are.
  _forks_id_shape='D-[0-9]+'

  # The leave-todo commit (kit_card_leave_todo) starts three reads: the citations below, the
  # register window and the AC-drift half after it.
  # <old-rev> is the TRUNK, never <new-rev> (the feature branch): move-issue.sh and subtask.sh
  # commit every board move on the trunk, inside their own kanban worktree, so a branch cut
  # before a later move (the common case: cut right after todo -> in_progress, worked, then
  # moved to dev_complete on the trunk while the branch carries only code) never has the card at
  # its later path at all. The trunk, read fresh, already holds the move that put the card at
  # <card-file>'s own current path (that move is what made it landable).
  IFS=$'\t' read -r _forks_leave_commit _forks_leave_path <<< "$(kit_card_leave_todo "$issue_id" "$repo" "$old_rev")"
  _forks_excl="$(_forks_sub_excl_for "$issue_id")"
  [ -z "$_forks_excl" ] || _forks_sub_excl=("$_forks_excl")
  # THE REGISTER WINDOW'S END. A register entry is metadata, so it is committed to the trunk and
  # published BEFORE the branch is cut: it is in <old-rev> already, and the branch diff above shows
  # nothing. The window is therefore the trunk's own register changes from the leave-todo commit to
  # here. Where the card already sits in dev_complete/ (the landing), the window ends at the commit
  # that put it there, so an entry another card adds while this one waits for QA stays out; at the
  # hand-off, or after a bounce back out of dev_complete/, it ends at the trunk tip.
  _forks_win_end="$old_rev"; _forks_win_bound="the trunk tip"
  _forks_win_log="$(git -C "$repo" log --no-renames --diff-filter=AD --name-status \
    --format='COMMIT %H' "$old_rev" -- ":(glob)**/dev_complete/${issue_id}-*.md" ${_forks_sub_excl[@]+"${_forks_sub_excl[@]}"} 2>/dev/null || true)"
  while IFS= read -r _fwe_line; do
    case "$_fwe_line" in
      COMMIT*) _fwe_commit="${_fwe_line#COMMIT }" ;;
      A[[:space:]]*|D[[:space:]]*) _fwe_state="${_fwe_line%%[[:space:]]*}"; break ;;
    esac
  done <<< "$_forks_win_log"
  if [ "$_fwe_state" = A ] && [ -n "$_fwe_commit" ]; then
    _forks_win_end="$_fwe_commit"; _forks_win_bound="the commit that moved the card to dev_complete/"
  fi

  # The rulings already made when the card left 'todo/' and unchanged since, up to the window's end: a
  # bracketed citation of one outside the acceptance criteria applies it, so _forks_cited_ids does not
  # count it. An entry the window changed (this card amending it, or another card) is not "already made".
  # Nothing is live with no leave commit.
  _forks_live_before=""
  if [ -n "$_forks_leave_commit" ]; then
    while IFS='|' read -r _freg_path _freg_mark _freg_shape; do
      [ -n "$_freg_path" ] || continue
      _fl_ids="$(_forks_entry_ids "$repo" "${_forks_leave_commit}^" "$_freg_path" "$_freg_mark" "$_freg_shape")"
      _fl_changed="$(kit_decisions_touched_by_diff "$repo" "${_forks_leave_commit}^" "$_forks_win_end" "$_freg_path" "$_freg_mark" | sort -u || true)"
      # An entry the trunk has since withdrawn, or the branch retires, is not a ruling "already made" either.
      _fl_end="$(_forks_entry_ids "$repo" "$_forks_win_end" "$_freg_path" "$_freg_mark" "$_freg_shape" | sort -u || true)"
      _fl_bfile="$(mktemp "${TMPDIR:-/tmp}/forks-live-branch.XXXXXX" 2>/dev/null || true)"
      if [ -n "$_fl_bfile" ]; then
        kit_register_fetch "$repo" "$new_rev" "$_freg_path" "$_fl_bfile" || _kit_reg_note "git could not read ${new_rev}:${_freg_path}"
        _kit_reg_label="${new_rev}:${_freg_path}"
        _fl_bret="$(kit_decision_register_retired "$_fl_bfile" "$_freg_shape" | sort -u || true)"
        _kit_reg_label=""
        rm -f "$_fl_bfile"
        _fl_ids="$(comm -12 <(printf '%s\n' "$_fl_ids" | sort -u) <(printf '%s\n' "$_fl_end"))"
        _fl_ids="$(comm -23 <(printf '%s\n' "$_fl_ids" | sort -u) <(printf '%s\n' "$_fl_bret"))"
      else
        _fl_ids=""
      fi
      _forks_live_before="${_forks_live_before}$(comm -23 <(printf '%s\n' "$_fl_ids") <(printf '%s\n' "$_fl_changed"))"$'\n'
    done <<< "$(printf '%s\n' "$_forks_regs")"
  fi
  _forks_cited="$(_forks_cited_ids "$src" "$repo" "$_forks_leave_commit" "$_forks_leave_path" "$_forks_id_shape" "$_forks_live_before")"

  while IFS='|' read -r _freg_path _freg_mark _freg_shape; do
    [ -n "$_freg_path" ] || continue

    _forks_branch_reg="$(mktemp "${TMPDIR:-/tmp}/finish-pr-forks-reg.XXXXXX" 2>/dev/null || true)"
    if [ -z "$_forks_branch_reg" ]; then
      _forks_reads_drop
      kit_refuse 1 forks-register-unreadable \
        "Error: could not create a scratch file to read ${new_rev}'s copy of ${_freg_path} — refusing rather than skipping the 'forks:' check." \
        "Next: free disk space or make \$TMPDIR writable, then re-run the command that refused; if it still refuses, stop and hand off." \
        "       NOTHING WAS CHANGED."
    fi
    kit_register_fetch "$repo" "$new_rev" "$_freg_path" "$_forks_branch_reg" || _kit_reg_note "git could not read ${new_rev}:${_freg_path}"

    _kit_reg_label="${new_rev}:${_freg_path}"
    _forks_live_all="$_forks_live_all
$(kit_decision_register_live "$_forks_branch_reg" "$_freg_mark" 'D-[0-9]+')"
    # The trunk's copy is read too: a ruling can land there after the branch was cut. An id the
    # branch itself retired stays not live.
    _fr_retired="$(kit_decision_register_retired "$_forks_branch_reg" "$_freg_shape")"
    kit_register_fetch "$repo" "$old_rev" "$_freg_path" "$_forks_branch_reg" || _kit_reg_note "git could not read ${old_rev}:${_freg_path}"
    _kit_reg_label="${old_rev}:${_freg_path}"
    _fr_trunk="$(kit_decision_register_live "$_forks_branch_reg" "$_freg_mark" 'D-[0-9]+' | sort -u)"
    _kit_reg_label=""
    _forks_live_all="$_forks_live_all
$(comm -23 <(printf '%s\n' "$_fr_trunk") <(printf '%s\n' "$_fr_retired" | sort -u))"
    _forks_seen_all="$_forks_seen_all
$(kit_decisions_touched_by_diff "$repo" "$old_rev" "$new_rev" "$_freg_path" "$_freg_mark")"

    rm -f "$_forks_branch_reg"
    if [ -n "$_forks_leave_commit" ]; then
      _forks_win_out="$(_forks_window_entries "$repo" "$issue_id" "$_freg_path" "$_freg_mark" "$_freg_shape" "$_forks_leave_commit" "$_forks_win_end" "$old_rev")"
      while IFS=$'\t' read -r _fwk _fwi _fws _fwj; do
        case "$_fwk" in
          SKIPPED) _forks_win_skip="${_forks_win_skip:-$_fwi}" ;;
          MINE) _forks_win_mine="${_forks_win_mine}${_fwi}"$'\n' ;;
          UNATTRIBUTED) _forks_win_unattr="${_forks_win_unattr}${_fwi}"$'\t'"${_fws}"$'\t'"${_freg_path}"$'\t'"${_fwj}"$'\n' ;;
        esac
      done <<< "$_forks_win_out"
    fi
  done <<< "$(printf '%s\n' "$_forks_regs")"
  _forks_reads_end "forks:"
  _forks_live_all="$(printf '%s\n' "$_forks_live_all" | grep -E '^D-[0-9]+$' | sort -u || true)"
  _forks_seen_all="$(printf '%s\n' "$_forks_seen_all" | grep -E '^D-[0-9]+$' | sort -u || true)"
  _forks_win_mine="$(printf '%s\n' "$_forks_win_mine" | grep -E '^D-[0-9]+$' | sort -u || true)"
  _forks_win_mine_txt="$(printf '%s' "$_forks_win_mine" | tr '\n' ' ' | sed -E 's/ +$//')"
  if [ -z "$_forks_leave_commit" ]; then
    echo "FORKS_ATTRIBUTION_CHECK: did not run — ${issue_id}'s history shows no move out of a todo/ column (minted straight into another column), so the register window has no start."
  elif [ -n "$_forks_win_skip" ]; then
    echo "FORKS_ATTRIBUTION_CHECK: did not run — ${_forks_win_skip}."
  else
    echo "FORKS_ATTRIBUTION_CHECK: ran over ${_forks_leave_commit:0:9}..$(git -C "$repo" rev-parse --short=9 "$_forks_win_end" 2>/dev/null || echo "$_forks_win_end") (the window ends at ${_forks_win_bound}); register entries added in it and attributed to ${issue_id}: ${_forks_win_mine_txt:-none}."
  fi

  if [ -n "$_forks_ids" ]; then
    while IFS= read -r _fid; do
      [ -n "$_fid" ] || continue
      grep -qx -- "$_fid" <<< "$_forks_live_all" || _forks_bad="${_forks_bad}${_forks_bad:+, }$_fid"
    done <<< "$(printf '%s\n' "$_forks_ids")"
    if [ -n "$_forks_bad" ]; then
      _forks_prd="$(kit_prd_surface "$(dirname "$check_board")/config.sh" || true)"
      _forks_xc="$(kit_declared_value "$check_board" CROSS_CUTTING_MARKER || true)"
      kit_refuse 1 forks-unresolved \
        "Error: ${issue_id}'s 'forks:' names an id that is not a live entry in any declared D- register: ${_forks_bad}" \
        "       A NEW entry must also be cited by a PRD under ${_forks_prd:-the declared PRD surface} or marked ${_forks_xc//\\/}, or the landing's board-corpus-coverage check refuses it. That check reads only what the branch adds: an entry already on the trunk is reported by check-board.sh [r], never refused." \
        "Next: fix the id on the card (the check reads the register on the branch and on the trunk, so a ruling that landed on the trunk after the branch was cut needs no merge of the trunk), or add the ruling it names to the register in this same change. If the entry exists but its heading puts a character straight after the id ('### D-NN: …'), the id is not read: put a space after it. If that ruling is not yours to make, ask for it (./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\") and land under the recorded default." \
        "       NOTHING WAS CHANGED."
    fi
  fi

  _forks_derived="$(printf '%s\n%s\n%s\n' "$_forks_seen_all" "$_forks_cited" "$_forks_win_mine" | grep -E '^D-[0-9]+$' | sort -u || true)"
  while IFS= read -r _fid; do
    [ -n "$_fid" ] || continue
    grep -qx -- "$_fid" <<< "$_forks_ids" || _forks_missing_ids="${_forks_missing_ids}${_forks_missing_ids:+, }$_fid"
  done <<< "$(printf '%s\n' "$_forks_derived")"
  if [ -n "$_forks_missing_ids" ]; then
    kit_refuse 1 forks-contradicted \
      "Error: ${issue_id}'s branch ('${new_rev}') shows a fork 'forks:' does not name: ${_forks_missing_ids}" \
      "       (a register entry the branch's diff adds or changes, a '[decision: D-NN]' citation anywhere on the card except on an AC bullet unchanged since it left 'todo/' or, outside the acceptance criteria, one of a ruling the register held then and has not changed since, or an entry added on the trunk since then whose Provenance, else the subject of the commit that added it, names ${issue_id})." \
      "       'forks: ${_forks_line}' does not account for them." \
      "Next: if ${issue_id} made the ruling, add the id(s) to 'forks:' on the card and commit it. An entry added on the trunk after the branch was cut counts, and needs no merge of the trunk. A '[decision: D-NN]' on an AC bullet that was changed or added since the card left a todo/ column is a fork whichever ruling it names: keep the citation on the bullet and name the id in 'forks:' ('forks: [D-NN]', a live id, one on the branch or the trunk), which is the exit from this refusal and from forks-ac-changed-uncited. If it only APPLIES a ruling made elsewhere, do not list it: leave an unchanged AC's existing citation as it is; when the card left a todo/ column, a bracketed citation outside the acceptance criteria of a ruling the register held then, unchanged since, is already skipped, so write the id without brackets where it still stands (a bracketless mention is not a citation) — 'forks:' is for rulings this card made. Then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  # An entry added in the window that no work-item id attributes cannot be told from this card's
  # own, and a silent pass is how a fork reaches QA unnamed. There are three exits: 'forks:' naming
  # it, the owning card's id in its Provenance, or 'no work item' in its Provenance for an entry no
  # card owns.
  while IFS=$'\t' read -r _fwi _fws _fwp _fwj; do
    [ -n "$_fwi" ] || continue
    grep -qx -- "$_fwi" <<< "$_forks_ids" && continue
    _forks_unattr_msg="${_forks_unattr_msg}${_forks_unattr_msg:+; }${_fwi} (${_fws:0:9} \"${_fwj}\")"
    _forks_unattr_first="${_forks_unattr_first:-$_fwi}"; _forks_unattr_reg="${_forks_unattr_reg:-$_fwp}"
  done <<< "$_forks_win_unattr"
  if [ -n "$_forks_unattr_msg" ]; then
    kit_refuse 1 forks-attribution-unclear \
      "Error: ${issue_id}: a register entry added on the trunk since this card left 'todo/' is attributed to no work item — its Provenance names no card on the trunk and does not say 'no work item', and neither does the subject of the commit that added it: ${_forks_unattr_msg}" \
      "       'forks: ${_forks_line}' cannot say whether this card resolved it." \
      "Next: pick the exit that is true. (1) ${issue_id} resolved it: add the id to 'forks:' on the card and commit it. (2) Another card did: name that card's id in the entry's Provenance paragraph. (3) No card owns it (a recorded answer, an ask.sh edit): end its Provenance paragraph with 'no work item'. For (2) and (3), edit ${_forks_unattr_reg} in a checkout at the trunk tip and run ./scripts/register-commit.sh --role <role> --message \"attribute ${_forks_unattr_first}\" ${_forks_unattr_reg} from that checkout (it refuses a stale one). Then re-run the command that refused." \
      "       NOTHING WAS CHANGED."
  fi

  # The AC-drift half, over the same leave-todo commit.
  kit_ac_drift_check "$src" "$issue_id" "$repo" "$_forks_leave_commit" "$_forks_leave_path"
}

# ── kit_ablation_check <card-file> <card-id> <repo> <old-rev> <new-rev> ────────────────────────
kit_ablation_check() {
  local src="$1" issue_id="$2" repo="$3" old_rev="$4" new_rev="$5"
  local _abl_cfg_branch _abl_line _abl_test_globs=()
  local _abl_diff_paths _abl_touches_test="" _abl_path _abl_g
  local _abl_body _abl_broken _abl_red _abl_bad

  _abl_cfg_branch="$(mktemp "${TMPDIR:-/tmp}/finish-pr-test-globs.XXXXXX" 2>/dev/null || true)"
  if [ -z "$_abl_cfg_branch" ]; then
    kit_refuse 1 ablation-config-unreadable \
      "Error: could not create a scratch file to read scripts/config.sh — refusing rather than skipping the ablation check." \
      "Next: free disk space or make \$TMPDIR writable, then re-run the command that refused; if it still refuses, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  { git -C "$repo" show "${old_rev}:scripts/config.sh" 2>/dev/null || :
    git -C "$repo" show "${new_rev}:scripts/config.sh" 2>/dev/null || :; } > "$_abl_cfg_branch"

  local _abl_declared_empty=""
  while IFS= read -r _abl_line; do
    case "$_abl_line" in
      E\|*) _abl_test_globs+=("${_abl_line#E|}") ;;
      D)    _abl_declared_empty=1 ;;
    esac
  done < <(kit_glob_array TEST_GLOBS "$_abl_cfg_branch")
  rm -f "$_abl_cfg_branch"

  if [ ${#_abl_test_globs[@]} -eq 0 ] && [ -n "$_abl_declared_empty" ]; then
    echo "ABLATION_CHECK: did not run — TEST_GLOBS is declared empty in scripts/config.sh (a project's own \"none, on purpose\"): the ablation rule stays unenforced."
  elif [ ${#_abl_test_globs[@]} -eq 0 ]; then
    echo "ABLATION_CHECK: did not run — TEST_GLOBS is undeclared in scripts/config.sh (adopter action required)."
  else
    # --no-renames: a path RENAMED out of a declared glob must still surface under its OLD
    # name, or a weakened test moved out of TEST_GLOBS (e.g. test/*.test.js -> src/*.test.js)
    # shows only its new, undeclared path and the touched-test population silently excludes it.
    _abl_diff_paths="$(git -C "$repo" -c core.quotePath=off diff --no-renames --name-only "${old_rev}...${new_rev}" 2>/dev/null || true)"
    while IFS= read -r _abl_path; do
      [ -n "$_abl_path" ] || continue
      for _abl_g in "${_abl_test_globs[@]}"; do
        case "$_abl_path" in
          $_abl_g) _abl_touches_test="$_abl_touches_test$_abl_path"$'\n' ;;
        esac
      done
    done <<< "$_abl_diff_paths"

    if [ -n "$_abl_touches_test" ]; then
      if ! grep -qE '^## Ablation[[:space:]]*$' "$src"; then
        kit_refuse 1 ablation-missing \
          "Error: ${issue_id}'s branch ('${new_rev}') touches a declared test path but has no '## Ablation' section." \
          "       Touched test path(s): $(printf '%s' "$_abl_touches_test" | tr '\n' ' ')" \
          "       State what was broken and the red line it produced." \
          "       (process/doctrine/instruments.md § A.2; .claude/roles/dev.md Definition of Done.)" \
          "Next: break the behaviour the changed test covers, run the test and see it go red, restore it, then add the '## Ablation' section to the card with 'Broken:' and 'Red line:' from that run; commit the card and re-run the command that refused." \
          "       NOTHING WAS CHANGED."
      fi
      _abl_body="$(LC_ALL=C awk '/^## Ablation[[:space:]]*$/{f=1; next} f && /^## /{exit} f{print}' "$src")"
      _abl_broken="$(printf '%s\n' "$_abl_body" | sed -n 's/^Broken:[[:space:]]*//p' | head -1)"
      _abl_red="$(printf '%s\n' "$_abl_body" | sed -n 's/^Red line:[[:space:]]*//p' | head -1)"
      case "$_abl_broken" in ''|'<placeholder>') _abl_bad=1 ;; *) _abl_bad="" ;; esac
      case "$_abl_red" in ''|'<placeholder>') _abl_bad="${_abl_bad}1" ;; esac
      if [ -n "$_abl_bad" ]; then
        kit_refuse 1 ablation-malformed \
          "Error: ${issue_id}'s '## Ablation' section is not well formed." \
          "       It needs a non-empty 'Broken: <what>' line and a non-empty 'Red line: <the output>' line." \
          "       (process/doctrine/instruments.md § A.2; .claude/roles/dev.md Definition of Done.)" \
          "Next: fill both lines from an ablation you actually ran (what you broke, the red output it produced), commit the card, then re-run the command that refused." \
          "       NOTHING WAS CHANGED."
      fi
      echo "ABLATION_CHECK: PASS — '## Ablation' present and well formed for a diff touching a declared test path."
    else
      echo "ABLATION_CHECK: PASS — the branch diff touches no declared test path."
    fi
  fi
}

# ── kit_board_property_check <repo> <old-rev> <new-rev> [<card-rel> <card-dest-rel>] ───────────
# _bpc_run_arm <hits-file> <only-list> <function> <tree> [<arg>] — one arm, in a subshell with
# `set -e` off (the arms are written for a caller without it), its findings appended to <hits-file>.
# The arm reads byte-wise (LC_ALL=C), and it ANSWERED only if it ran to its end — the subshell writes
# <hits-file>.done after the function returns — and none of its awk calls failed (<hits-file>.fail,
# written by lib/board-properties.sh's _bp_awk and, for a card read, by lib/card-field.sh). An arm that did not answer is added to _BPC_DEAD:
# "found nothing" and "could not read" are not the same state, and only the first may pass.
_BPC_DEAD=""
_BPC_DEAD_WHY=""
_bpc_run_arm() {
  local out="$1" only="$2"
  shift 2
  : > "$out"; rm -f "$out.done" "$out.fail" "$out.err"
  ( set +e; export LC_ALL=C; KIT_BP_HITS_FILE="$out"; KIT_BP_FAIL_FILE="$out.fail"; KIT_CARD_FAIL_FILE="$out.fail"; KIT_BP_ONLY="$only"; "$@" >/dev/null 2>"$out.err"; : > "$out.done" ) || true
  if [ ! -f "$out.done" ] || [ -s "$out.fail" ]; then
    _BPC_DEAD="${_BPC_DEAD}${_BPC_DEAD:+ }${out##*/}"
    # the reader's own last words, which name the file, are kept: the scratch directory is gone by the refusal
    _BPC_DEAD_WHY="${_BPC_DEAD_WHY}${_BPC_DEAD_WHY:+$'\n'}       ${out##*/}: $( { cat "$out.fail" "$out.err" 2>/dev/null || true; } | tail -n 3 | tr '\n' ' ' | cut -c1-400)"
  fi
  return 0
}

# _bpc_new_findings <base-hits> <new-hits> — the text of each finding in <new-hits> that carries a
# key <base-hits> does not.
_bpc_new_findings() {
  LC_ALL=C awk -F'\t' -v US="$KIT_BP_US" -v bf="$1" '
    FILENAME == bf { n = split($1, k, US); for (i = 1; i <= n; i++) base[k[i]] = 1; next }
    { n = split($1, k, US); for (i = 1; i <= n; i++) if (!(k[i] in base)) { print $2; break } }
  ' "$1" "$2"
}

kit_board_property_check() {
  local repo="$1" old_rev="$2" new_rev="$3" card_rel="${4:-}" card_dest="${5:-}"
  local scratch tree decl cfgdecl sfdecl missing touched p col rest ex rpath rmark rshape reg_hit ex_hit
  local g_d=0 g_l=0 g_p=0 g_q=0 only="" reg_touched=0 cite_touched=0
  local old_sha new_sha arm base new first_rule="" msg=() ran="" skipped="" kept=0 n
  local -a cols

  _BPC_DEAD=""; _BPC_DEAD_WHY=""
  scratch="$(mktemp -d "${TMPDIR:-/tmp}/board-props.XXXXXX" 2>/dev/null || true)"
  if [ -z "$scratch" ]; then
    kit_refuse 1 board-property-unreadable \
      "Error: could not create a scratch directory for the board-property check — refusing rather than skipping it." \
      "Next: free disk space or make \$TMPDIR writable, then re-run the command that refused; if it still refuses, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  tree="$scratch/tree"
  _bpc_cleanup() {
    git -C "$repo" worktree remove --force "$tree" >/dev/null 2>&1 || true
    rm -rf "$scratch" 2>/dev/null || true
    git -C "$repo" worktree prune >/dev/null 2>&1 || true
  }
  # An arm that could not read refuses; which side it died on decides who owns the repair.
  _bpc_refuse_dead() {  # <base|new>
    local side="$1" why="$_BPC_DEAD_WHY" dead="$_BPC_DEAD" nxt
    _bpc_cleanup
    if grep -qF 'declared in REGISTERS' <<< "$why"; then
      nxt="Next: a reader was refused the id shape declared in REGISTERS in ${old_rev}'s scripts/check-board.sh (the line above), so no file is at fault: correct that declaration, land it on the trunk, then re-run the command that refused. If it names nothing, stop and hand off."
    elif [ "$side" = base ]; then
      nxt="Next: a reader failed on the TRUNK's own tree (${old_rev}), so nothing about the branch was judged: run ./scripts/check-board.sh, repair the file it (or the line above) names on the trunk, land that on the trunk, then re-run the command that refused. If it names nothing, stop and hand off."
    else
      nxt="Next: a reader failed on the tree this landing produces, so a file the BRANCH adds or changes is the likely cause and the line above names it: correct it in the branch's change, commit and push, then re-run the command that refused. If it names nothing, stop and hand off."
    fi
    kit_refuse 1 board-property-unreadable \
      "Error: the board-property check could not read the board for: ${dead} — it will not report PASS, or a finding, for an arm that did not answer." \
      "       base.<arm> is the trunk's tree and new.<arm> the landed one; d is [d], i [i], l [l], p [p], r [r], q [q] of check-board.sh. The reader's own last words:" \
      "${why}" \
      "$nxt" \
      "       NOTHING WAS CHANGED."
  }
  if ! command -v kit_bp_ready >/dev/null 2>&1 || ! kit_bp_ready; then
    _bpc_cleanup
    kit_refuse 1 board-property-unreadable \
      "Error: the board-property libraries are not ready (a function the arms call is not defined: ${KIT_BP_NOT_READY:-kit_bp_ready}) — a library stopped part way, and an arm that cannot run is not a clean one." \
      "Next: restore scripts/lib/board-properties.sh, card-field.sh and decision-register.sh (version control or the release zip hold the originals) and land that on the trunk, then re-run the command that refused. If those files were not yours to change, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi

  # THE RULES, from the trunk's own copies of check-board.sh and config.sh.
  decl="$scratch/check-board.sh"
  if ! git -C "$repo" show "${old_rev}:scripts/check-board.sh" > "$decl" 2>/dev/null; then
    _bpc_cleanup
    kit_refuse 1 board-property-unreadable \
      "Error: could not read ${old_rev}:scripts/check-board.sh — the board-property check takes its operands from the trunk's own declarations and never guesses them." \
      "Next: fetch the trunk (git fetch <remote>) and confirm ${old_rev} resolves and holds scripts/check-board.sh; then re-run the command that refused. If the file is not on the trunk, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  cfgdecl="$scratch/config.sh"
  if ! git -C "$repo" show "${old_rev}:scripts/config.sh" > "$cfgdecl" 2>/dev/null; then
    _bpc_cleanup
    kit_refuse 1 board-property-unreadable \
      "Error: could not read ${old_rev}:scripts/config.sh — the board-property check takes the PRD prefix from the trunk's own config.sh and never guesses it." \
      "Next: fetch the trunk (git fetch <remote>) and confirm ${old_rev} resolves and holds scripts/config.sh; then re-run the command that refused. If the file is not on the trunk, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi
  # The status folder set: the trunk's lib/status-folders.sh; a trunk older than that file has none,
  # and the loader then reads the set from the trunk's check-board.sh.
  sfdecl="$scratch/status-folders.sh"
  git -C "$repo" show "${old_rev}:scripts/lib/status-folders.sh" > "$sfdecl" 2>/dev/null || rm -f "$sfdecl"
  if ! kit_bp_load_declarations "$decl" "$cfgdecl" "$sfdecl"; then
    missing="$KIT_BP_MISSING"
    _bpc_cleanup
    kit_refuse 1 board-property-unreadable \
      "Error: ${old_rev}:scripts/check-board.sh, scripts/lib/status-folders.sh and scripts/config.sh do not declare: ${missing}" \
      "       The board-property check reads those operands from those files and never guesses them." \
      "Next: restore each missing declaration in the trunk (KIT_STATUS_FOLDERS in scripts/lib/status-folders.sh, PRD_PREFIX in scripts/config.sh, the rest in scripts/check-board.sh; version control or the release zip hold the original) and land that on the trunk (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run the command that refused. If those files were not yours to change, stop and hand off." \
      "       NOTHING WAS CHANGED."
  fi

  old_sha="$(git -C "$repo" rev-parse --verify --quiet "${old_rev}^{commit}" 2>/dev/null || true)"
  new_sha="$(git -C "$repo" rev-parse --verify --quiet "${new_rev}^{commit}" 2>/dev/null || true)"
  if [ -z "$old_sha" ] || [ -z "$new_sha" ]; then
    _bpc_cleanup
    echo "BOARD_PROPERTY_CHECK: did not run — ${old_rev} or ${new_rev} does not resolve to a commit, so there is no diff to read."
    return 0
  fi

  # WHICH PROPERTIES THE BRANCH TOUCHES.
  touched="$(git -C "$repo" -c core.quotePath=off diff --no-renames --name-only "${old_rev}...${new_rev}" 2>/dev/null || true)"
  [ -z "$card_rel" ] || touched="${touched}"$'\n'"${card_rel}"
  [ -z "$card_dest" ] || touched="${touched}"$'\n'"${card_dest}"
  IFS='|' read -r -a cols <<< "$STATUS_FOLDERS"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    for col in "${cols[@]}"; do
      case "$p" in
        progress/"$col"/*.md) g_d=1 ;;   # a card, or a slice card in a retired tree: progress/done/subtasks/<parent>/<col>/
      esac
    done
    case "$p" in progress/subtasks/*.md) g_d=1 ;; esac   # a slice card: [d] reads the slice tree too
    reg_hit=0
    while IFS='|' read -r rpath rmark rshape; do
      [ -n "$rpath" ] || continue
      if [ "$p" = "$rpath" ]; then reg_hit=1; fi
    done <<< "$(printf '%s\n' "$REGISTERS")"
    if [ "$reg_hit" -eq 1 ]; then g_d=1; g_q=1; g_p=1; reg_touched=1; fi
    case "$p" in requirements/*|"$CORPUS_FILE") g_p=1 ;; esac
    # shellcheck disable=SC2254  # PRD_SURFACE is a derived glob, matched as one
    case "$p" in $PRD_SURFACE) g_p=1 ;; esac
    ex_hit=0
    while IFS= read -r ex; do
      [ -n "$ex" ] || continue
      case "$p" in "$ex"*) ex_hit=1 ;; esac
    done <<< "$(printf '%s\n' "$CITATION_EXCLUDE")"
    if [ "$ex_hit" -eq 0 ]; then cite_touched=1; only="${only}${p}"$'\n'; fi
  done <<< "$touched"
  [ "$cite_touched" -eq 0 ] || g_l=1
  [ "$reg_touched" -eq 0 ] || { g_l=1; only=""; }

  # THE TREE THE LANDING PRODUCES, and the trunk's own tree beside it as the baseline.
  if ! git -C "$repo" -c core.hooksPath=/dev/null worktree add --detach --quiet "$tree" "$old_sha" >/dev/null 2>&1; then
    _bpc_cleanup
    echo "BOARD_PROPERTY_CHECK: did not run — a scratch worktree of ${old_rev} could not be made."
    return 0
  fi
  for arm in d i l p r q; do
    case "$arm" in
      d|i) [ "$g_d" -eq 1 ] || continue ;;
      l)   [ "$g_l" -eq 1 ] || continue ;;
      p|r) [ "$g_p" -eq 1 ] || continue ;;
      q)   [ "$g_q" -eq 1 ] || continue ;;
    esac
    case "$arm" in
      d) _bpc_run_arm "$scratch/base.d" "" kit_bp_ids "$tree" ;;
      i) _bpc_run_arm "$scratch/base.i" "" kit_bp_blocks "$tree" ;;
      l) _bpc_run_arm "$scratch/base.l" "$only" kit_bp_citations "$tree" ;;
      p) _bpc_run_arm "$scratch/base.p" "" kit_bp_corpus "$tree" "" ;;
      r) _bpc_run_arm "$scratch/base.r" "" kit_bp_reverse_coverage "$tree" ;;
      q) _bpc_run_arm "$scratch/base.q" "" kit_bp_register_shape "$tree" ;;
    esac
  done
  if [ -n "$_BPC_DEAD" ]; then _bpc_refuse_dead base; fi
  if [ "$old_sha" != "$new_sha" ] && ! git -C "$tree" merge --squash "$new_sha" >/dev/null 2>&1; then
    _bpc_cleanup
    echo "BOARD_PROPERTY_CHECK: did not run — ${new_rev} does not merge cleanly into ${old_rev}, so there is no landed tree to read; resolve the conflict on the branch."
    return 0
  fi
  if [ -n "$card_rel" ] && [ -n "$card_dest" ] && [ -f "$tree/$card_rel" ]; then
    if mkdir -p "$(dirname "$tree/$card_dest")"; then mv "$tree/$card_rel" "$tree/$card_dest" || true; fi
  fi

  for arm in d i l p r q; do
    case "$arm" in
      d|i) [ "$g_d" -eq 1 ] || { skipped="${skipped}${skipped:+ }$arm"; continue; } ;;
      l)   [ "$g_l" -eq 1 ] || { skipped="${skipped}${skipped:+ }$arm"; continue; } ;;
      p|r) [ "$g_p" -eq 1 ] || { skipped="${skipped}${skipped:+ }$arm"; continue; } ;;
      q)   [ "$g_q" -eq 1 ] || { skipped="${skipped}${skipped:+ }$arm"; continue; } ;;
    esac
    ran="${ran}${ran:+ }$arm"
    case "$arm" in
      d) _bpc_run_arm "$scratch/new.d" "" kit_bp_ids "$tree" ;;
      i) _bpc_run_arm "$scratch/new.i" "" kit_bp_blocks "$tree" ;;
      l) _bpc_run_arm "$scratch/new.l" "$only" kit_bp_citations "$tree" ;;
      p) _bpc_run_arm "$scratch/new.p" "" kit_bp_corpus "$tree" "" ;;
      r) _bpc_run_arm "$scratch/new.r" "" kit_bp_reverse_coverage "$tree" ;;
      q) _bpc_run_arm "$scratch/new.q" "" kit_bp_register_shape "$tree" ;;
    esac
    base="$scratch/base.$arm"; new="$scratch/new.$arm"
    n="$(_bpc_new_findings "$base" "$new")"
    if [ -n "$n" ]; then
      local rule label
      case "$arm" in
        d) rule=board-id-integrity;          label="frontmatter id integrity (check-board.sh [d])" ;;
        i) rule=board-blocks-asymmetric;     label="blocks:/blocked_by: symmetry (check-board.sh [i])" ;;
        l) rule=board-citation-unresolved;   label="register citations resolving (check-board.sh [l])" ;;
        p) rule=board-corpus-coverage;       label="CORPUS forward references (check-board.sh [p])" ;;
        r) rule=board-corpus-coverage;       label="reverse coverage of register entries by their PRD (check-board.sh [r])" ;;
        q) rule=board-register-shape;        label="register entry shape (check-board.sh [q])" ;;
      esac
      [ -n "$first_rule" ] || first_rule="$rule"
      msg+=("       ${label}:")
      while IFS= read -r p; do
        if [ -n "$p" ]; then msg+=("  $p"); fi
      done <<< "$n"
    fi
    kept=$((kept + $(wc -l < "$base" | tr -d ' ')))
  done
  _bpc_cleanup

  if [ -n "$first_rule" ]; then
    kit_refuse 1 "$first_rule" \
      "Error: landing '${new_rev}' onto ${old_rev} introduces a board-property finding that ${old_rev} does not have." \
      "${msg[@]}" \
      "       check-board.sh reports the same property; only a finding this landing introduces is refused," \
      "       and one already on ${old_rev} is not." \
      "Next: correct each finding above (the card, register or PRD it names): the Dev amends the branch's change, and QA hands the branch back rather than rewriting it; a register or PRD fix may instead land on the trunk with ./scripts/register-commit.sh --role <role> --message \"<message>\" <path>. Then re-run the command that refused. A finding that is a ruling nobody has made is not yours to invent: ask for it (./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\") and land under the recorded default." \
      "       NOTHING WAS CHANGED."
  fi
  if [ -n "$_BPC_DEAD" ]; then _bpc_refuse_dead new; fi
  echo "BOARD_PROPERTY_CHECK: PASS — ran: ${ran:-none}; property untouched, not run: ${skipped:-none}; finding(s) already on ${old_rev} and not refused: ${kept}."
  return 0
}

# _KIT_NORM_AWK — the one normalisation of a line for the template compare: carriage returns gone, runs of blanks one space, no leading or trailing blank. A card checked out
# with CRLF line ends, or saved with a trailing space, must read as the line it is, or the compare fails open.
_KIT_NORM_AWK='function norm(s) { gsub(/\r/, "", s); gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
'

# _kit_template_literals <repo> <rev> — the placeholder lines of the trunk's card templates at <rev> (.claude/templates/{ISSUE,BUG,REFACTOR,SUBTASK}.template.md: the `title:` line and
# the `- [ ] ` bullets that carry a placeholder token), normalised, one per line. Nothing when the trunk has no templates.
# A placeholder token is `<`, then a character that is not a space, a digit, `=`, `!`, `-`, `<` or `>`, then text holding no `<` or `>`, then `>`: `<one-line summary>`,
# `<story id>`, `AC<n>`, `<PREFIX>`, and a blank in any script or style, `<état>`, `<名前>`, `<…>`, `<...>`, `<_name_>`. The test is what prose looks like, not what a blank
# looks like: `latency < 200ms`, `<200ms`, `a < b > c`, `<=`, `<-`, `<!--` are not tokens, so a fixed line that holds only those is the project's own text, and a card that
# carries it word for word was written. The awk runs under LC_ALL=C, so a character outside ASCII is its bytes, none of them excluded. What the token still misreads is
# stated once, in process/contracts/landing-gate.md § 3. The release notes' Verify line for this check selects the same lines with the same token, byte for byte.
# KIT_TEMPLATE_TOKEN is that token, its one definition. Two readers that do not source this library carry it byte for byte, and the self-test holds them identical:
# kit-init.sh's self-check, which writes its scratch card over the same lines, and consumers/update_vendored.sh's UNFILLED_RE, which reads a seam's blank.
KIT_TEMPLATE_TOKEN='<[^<>[:space:][:digit:]=!-][^<>]*>'
_kit_template_literals() {
  local repo="$1" rev="$2" t
  for t in ISSUE BUG REFACTOR SUBTASK; do
    git -C "$repo" show "$rev:.claude/templates/$t.template.md" 2>/dev/null \
      | LC_ALL=C awk -v tok="$KIT_TEMPLATE_TOKEN" "$_KIT_NORM_AWK"'/^title:/ && $0 ~ tok { print norm($0) } /^- \[ \] / && $0 ~ tok { print norm($0) }' || true  # card-read-exempt: reads the template's own placeholder lines, not a card's key
  done
}

# _kit_template_ac_texts <repo> <rev> — the same acceptance bullets with their `- [ ] <id> — ` lead stripped and normalised, the form _qav_ac_bullet_block reads an AC's text in: what an AC
# that was never written reads as. kit_ac_drift_check treats the replacement of such text as authoring, never as a ruling. A template's id may itself hold a blank (SUBTASK's
# `AC<n>`), which a card's author numbers, so the lead's id is a letter, then letters and digits, then at most one blank (`AC<n>`, `AC1`); its text is then read as the card's is.
_kit_template_ac_texts() {
  _kit_template_literals "$1" "$2" | { grep -E '^- \[ \] ' || true; } \
    | sed -E "s/^${KIT_AC_LEAD}[A-Za-z][A-Za-z0-9]*(<[^<>]*>)?${KIT_AC_SEP}[[:space:]]*//; s/[[:space:]]+/ /g; s/^ //; s/ \$//"
}

# kit_card_placeholder_check <card-file> <card-id> <repo> <rev> — see the header.
kit_card_placeholder_check() {
  local card="$1" id="$2" repo="$3" rev="$4" lits hits
  # The template's lines reach the awk through its environment, not a temporary file: a check that needs a file it cannot make passed the card silently, and nothing said
  # it had not run. With no file to make, the check always runs.
  lits="$(_kit_template_literals "$repo" "$rev")"
  hits=""
  if [ -n "$lits" ]; then
    hits="$(KIT_TPL_LITS="$lits" LC_ALL=C awk "$_KIT_NORM_AWK"'BEGIN { n = split(ENVIRON["KIT_TPL_LITS"], l, "\n"); for (i = 1; i <= n; i++) if (l[i] != "") lit[l[i]] = 1 } (norm($0) in lit) { print FNR ": " norm($0) }' "$card" 2>/dev/null | cut -c1-160)"
  fi
  [ -n "$hits" ] || return 0   # return-class: predicate
  kit_refuse 1 card-template-placeholder \
    "Error: ${id} still carries the card template's own text, so it was never written:" \
    "$(printf '%s\n' "$hits" | sed 's/^/    line /')" \
    "Next: replace each line above with the card's own title and acceptance criteria (its author writes them; a Dev holding it parks it with a question, ./scripts/ask.sh), land the card with ./scripts/register-commit.sh, then run the same command again. NOTHING WAS CHANGED."
}

# ── kit_verdict_code_check <repo> <trunk-rev> <card-id> <card-path> <branch> <tip> <remote> <role> [<unchecked reason>] ──
#     THE CODE QA PASSED IS THE CODE THAT LANDS (process/contracts/landing-gate.md § 3, which states the rule and what it does not see). finish-pr.sh calls it; it needs
#     lib/agent-record.sh sourced beside this file, whose verdict-section reader finds the verdict commit here as it does there.
#     It compares the change <branch> makes to the code now with the one it made when the verdict was committed, by content, so a rebase, a squash, an amended message or a merge of
#     the trunk that leaves the change equal owes nothing. Prints `VERDICT_CODE_CHECK: PASS — …`, or `… did not run — …` where no CODE_GLOBS is declared. Refuses
#       qa-verdict-code-changed     the change is not the one the verdict was given on; no flag waives it
#       qa-verdict-code-unreadable  git cannot tell; <unchecked reason> lands it, and KIT_VERDICT_CODE_UNCHECKED_USED is then 1
kit_verdict_code_check() {
  local repo="$1" trunk="$2" id="$3" card="$4" branch="$5" tip="$6" remote="$7" role="$8" unchecked="${9:-}"
  local c new old v="" v_at="" v_on now mb r ref held="" held_all="" newer="" rewritten="" ct at p x own path n line how why
  local _VCC_CODE=()
  KIT_VERDICT_CODE_UNCHECKED_USED=""
  while IFS= read -r line; do
    case "$line" in E\|*) _VCC_CODE+=("${line#E|}") ;; esac
  done < <({ git -C "$repo" show "$trunk:scripts/config.sh" 2>/dev/null || :; git -C "$repo" show "$tip:scripts/config.sh" 2>/dev/null || :; } | kit_glob_array CODE_GLOBS -)
  if [ ${#_VCC_CODE[@]} -eq 0 ]; then
    echo "VERDICT_CODE_CHECK: did not run — CODE_GLOBS is undeclared or declared empty in scripts/config.sh, so nothing tells code committed after the verdict from a record."
    return 0
  fi
  while IFS= read -r line; do
    case "$line" in E\|*) _VCC_CODE+=("${line#E|}") ;; esac
  done < <({ git -C "$repo" show "$trunk:scripts/config.sh" 2>/dev/null || :; git -C "$repo" show "$tip:scripts/config.sh" 2>/dev/null || :; } | kit_glob_array TEST_GLOBS -)

  mb="$(git -C "$repo" merge-base "$trunk" "$tip" 2>/dev/null || true)"
  now=""; [ -z "$mb" ] || now="$(_vcc_change "$repo" "$mb" "$tip")" || now=""
  if [ "$now" = none ]; then
    echo "VERDICT_CODE_CHECK: PASS — '$branch' changes no code path."
    return 0
  fi

  # The verdict commit: the newest trunk commit that changed the card's section, as kit_agent_landing_check finds it. Its AUTHOR date: a replay after a lost push race keeps it.
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    new="$(_kit_agent_verdict_section "$repo" "$c" "$id" progress)"
    old="$(_kit_agent_verdict_section "$repo" "$c^" "$id" progress 2>/dev/null || true)"
    if [ -n "$new" ] && [ "$new" != "$old" ]; then v="$c"; break; fi
  done <<< "$(git -C "$repo" log --format=%H "$trunk" -- ":(glob)progress/*/${id}-*.md" 2>/dev/null)"
  [ -z "$v" ] || v_at="$(git -C "$repo" show -s --format=%at "$v" 2>/dev/null || true)"
  if [ -z "$v_at" ] || [ -z "$now" ]; then
    why="no commit on $trunk wrote ${id}'s ## QA Verdict section, so there is no point to compare the code with"
    [ -z "$v_at" ] || why="git could not read the change '$branch' (tip ${tip:0:9}) makes against $trunk"
    _vcc_unreadable "$why"
    return 0
  fi
  v_on="commit ${v:0:9}, $(git -C "$repo" show -s --format=%ad --date=iso "$v" 2>/dev/null || true)"

  # What the branch held then, from git's log of it in this clone: the branch, else what was last fetched of it.
  for ref in "refs/heads/$branch" "refs/remotes/$remote/$branch"; do
    r="$(git -C "$repo" log -g --date=unix --format='%gd %H' "$ref" -- 2>/dev/null \
         | LC_ALL=C awk -v t="$v_at" '{ s = $1; sub(/^.*@[{]/, "", s); sub(/[}]$/, "", s); if (!d && s ~ /^[0-9]+$/ && s + 0 <= t + 0) { print $2; d = 1 } }')" || r=""
    [ -n "$r" ] || continue
    if _vcc_same "$repo" "$trunk" "$r" "$now"; then
      echo "VERDICT_CODE_CHECK: PASS — '$branch' changes the code as it did (at ${r:0:9}) when the QA verdict was committed ($v_on)."
      return 0
    fi
    [ -n "$held" ] || held="$r"
    held_all="$held_all $r"
  done

  # Then the commits' own dates. A merge that only brings the trunk in is not the branch's code, unless its resolution holds lines of its own.
  while read -r c ct at p; do
    [ -n "$c" ] || continue
    [ "$ct" -gt "$v_at" ] || continue
    path=""
    case "$p" in
      *' '*)
        own=0
        for x in $p; do git -C "$repo" merge-base --is-ancestor "$x" "$trunk" 2>/dev/null || own=$((own + 1)); done
        if [ "$own" -ge 2 ]; then ! _vcc_touches "$repo" "$c^1" "$c" || path=1
        else
          while IFS= read -r x; do ! _vcc_is_code "$x" || path=1; done <<< "$(git -C "$repo" -c core.quotePath=off show --cc --no-color --no-ext-diff --no-textconv --format= "$c" 2>/dev/null | sed -n 's/^diff --cc //p')"
        fi ;;
      '') ! _vcc_touches "$repo" "$(git -C "$repo" hash-object -t tree --stdin < /dev/null)" "$c" || path=1 ;;
      *) ! _vcc_touches "$repo" "$p" "$c" || path=1 ;;
    esac
    [ -n "$path" ] || continue
    line="$(git -C "$repo" show -s --format='%h %s' "$c" 2>/dev/null || printf '%s' "${c:0:9}")"
    if [ "$at" -gt "$v_at" ]; then newer="${newer}${newer:+$'\n'}$line"; else rewritten="${rewritten}${rewritten:+$'\n'}$line"; fi
  done <<< "$(git -C "$repo" log --format='%H %ct %at %P' "$trunk..$tip" 2>/dev/null)"
  how="$newer${newer:+${rewritten:+$'\n'}}$rewritten"
  if [ -z "$how" ]; then
    # Nothing newer, and the branch still differs: only a tip moved BACK past commits it held then took reviewed code off it.
    x=""
    for r in $held_all; do ! git -C "$repo" merge-base --is-ancestor "$tip" "$r" 2>/dev/null || x="$r"; done
    if [ -z "$x" ]; then
      echo "VERDICT_CODE_CHECK: PASS — no code commit on '$branch' is newer than the QA verdict ($v_on)."
      return 0
    fi
    held="$x"; how="(the tip moved back from ${x:0:9}: commits the verdict was given on are gone)"
  fi
  if [ -z "$held" ] && [ -z "$newer" ]; then
    _vcc_unreadable "code commits of '$branch' were rewritten after the QA verdict ($v_on), and this clone does not know what the branch held then, so a harmless rebase cannot be told from a changed one"
    return 0
  fi
  n="$(printf '%s\n' "$how" | LC_ALL=C awk 'END { print NR }')"
  # What to read: from what the branch held then, where the tip only added to it; else the branch's whole change.
  x="git diff ${trunk}...${tip:0:9}"
  [ -z "$held" ] || ! git -C "$repo" merge-base --is-ancestor "$held" "$tip" 2>/dev/null || x="git diff ${held:0:9} ${tip:0:9}"
  kit_refuse 1 qa-verdict-code-changed \
    "Error: the code on '$branch' (tip ${tip:0:9}) is not the code QA's verdict on ${id} was given on ($v_on)." \
    "$(printf '%s\n' "$how" | LC_ALL=C awk 'NR <= 5 { print "         " $0 }')$([ "$n" -le 5 ] || printf '\n         and %s more' "$((n - 5))")" \
    "       A PASS covers the code that was read (process/contracts/landing-gate.md § 3). --unchecked does not waive this refusal." \
    "$(_vcc_next "$x")" \
    "       NOTHING WAS CHANGED."
}

# _vcc_next <reading command> — the route of both refusals, over the caller's id, card, branch, tip, trunk and role, followed to its landing.
_vcc_next() {
  printf '%s\n' "Next: the reviewing seat, never the one that wrote the code, reads the change and states its verdict again:
         1. read it:  $1
            run ./scripts/verify.sh on '$branch', and walk again each AC the change can touch.
         2. on ${trunk#"$remote"/}, freshly pulled, bring the ## QA Verdict rows of $card up to date, and below the table, after a blank line, add
              Re-read at ${tip:0:9}: <what changed, and what you checked again>
            ./scripts/register-commit.sh --role $role --message \"$id: verdict re-read at ${tip:0:9}\" $card
         3. land it:  ./scripts/finish-pr.sh $id
       If the change does not pass, send the card back:  ./scripts/move-issue.sh $id in_progress --role $role --note \"<what fails>\""
}

# _vcc_unreadable <why> — git cannot answer: refused, or, with the caller's <unchecked reason>, said and passed.
_vcc_unreadable() {
  echo "VERDICT_CODE_CHECK: UNRUNNABLE — $1."
  if [ -n "$unchecked" ]; then KIT_VERDICT_CODE_UNCHECKED_USED=1; echo "VERDICT_CODE_CHECK: UNCHECKED — $unchecked"; return 0; fi
  kit_refuse 1 qa-verdict-code-unreadable \
    "Error: VERDICT_CODE_CHECK: UNRUNNABLE — $1." \
    "       A landing this check cannot judge is refused (process/contracts/landing-gate.md § 3)." \
    "$(_vcc_next "git diff ${trunk}...${tip:0:9}")" \
    "       Where the reviewing seat knows the code is what it passed (it compared the old tip with the new), it lands with that as the reason:" \
    "         ./scripts/finish-pr.sh $id --unchecked \"<reason>\"" \
    "       The reason is written into the squash body and the card's Activity line. NOTHING WAS CHANGED."
}

# _vcc_is_code <path> — true if an entry of the caller's _VCC_CODE names it, matched as the pre-commit hook matches one.
_vcc_is_code() {
  local g
  for g in "${_VCC_CODE[@]}"; do
    # shellcheck disable=SC2254 # the glob is the pattern
    case "$1" in $g) return 0 ;; esac
  done
  return 1   # return-class: predicate
}

# _vcc_touches <repo> <from> <to> — true if a code path differs between the two.
_vcc_touches() {
  local f hit=1
  while IFS= read -r -d '' f; do ! _vcc_is_code "$f" || hit=0; done < <(git -C "$1" diff -z --name-only --no-renames --no-relative "$2" "$3" 2>/dev/null)
  return "$hit"   # return-class: predicate
}

# _vcc_change <repo> <from> <to> — one hash of what <from>..<to> changes in the code paths, or `none`. Every option states what a user's git config could change; hunk positions and
# blob ids are dropped, and there is no context, so the same lines changed on a newer base hash the same. Fails where git does.
_vcc_change() {
  local f paths=()
  while IFS= read -r -d '' f; do ! _vcc_is_code "$f" || paths+=("$f"); done < <(git -C "$1" diff -z --name-only --no-renames --no-relative "$2" "$3" 2>/dev/null)
  [ ${#paths[@]} -gt 0 ] || { echo none; return 0; }
  ( set -o pipefail
    GIT_LITERAL_PATHSPECS=1 git -C "$1" diff -U0 --inter-hunk-context=0 --binary --full-index --submodule=short --no-renames --no-relative --no-color --no-ext-diff --no-textconv "$2" "$3" -- "${paths[@]}" 2>/dev/null \
      | LC_ALL=C sed -e '/^index /d' -e '/^@@ /d' | git hash-object --stdin )
}

# _vcc_same <repo> <trunk-rev> <rev> <hash> — true if the branch at <rev> made the code change <hash>, or made it on top of a base that has since landed as one trunk commit.
_vcc_same() {
  local repo="$1" trunk="$2" r="$3" now="$4" mb c t base
  mb="$(git -C "$repo" merge-base "$trunk" "$r" 2>/dev/null || true)"
  [ -n "$mb" ] || return 1   # return-class: predicate
  [ "$(_vcc_change "$repo" "$mb" "$r")" != "$now" ] || return 0
  while IFS= read -r c; do
    { [ -n "$c" ] && [ "$(_vcc_change "$repo" "$c" "$r")" = "$now" ]; } || continue
    base="$(_vcc_change "$repo" "$mb" "$c")"
    while IFS= read -r t; do
      { [ -n "$t" ] && git -C "$repo" rev-parse -q --verify "$t^" >/dev/null 2>&1; } || continue
      [ "$(_vcc_change "$repo" "$t^" "$t")" != "$base" ] || return 0
    done <<< "$(git -C "$repo" rev-list "$mb..$trunk" 2>/dev/null)"
  done <<< "$(git -C "$repo" rev-list "$mb..$r" 2>/dev/null)"
  return 1   # return-class: predicate
}
