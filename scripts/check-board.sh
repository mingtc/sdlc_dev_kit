#!/usr/bin/env bash
# KIT-CLASS: KIT — board drift report, plus one day-one completeness arm; reads the status folders,
#   the log, recent history, the publication homes and the root scaffolding, each FROM A NAMED
#   SOURCE it prints. See process/EXTRACTION.md.
# Board-drift report: the mechanical checks of MANUAL § "Session close ritual", read-only.
# Contract: process/contracts/drift-report.md. The arms, one line each, in print order:
#   (a) folder vs last-Activity drift, every column in STATUS_FOLDERS but a named skip list, and the slice
#       cards under progress/subtasks/; a source with no declared column; paths under progress/ no arm reads
#       (advisory);
#   (b) qa_complete/ depth vs the archive.sh sweep threshold;
#   (c) progress.md § Log bytes vs the rotation threshold, plus the whole file (advisory), plus
#       the code commits made since progress.md was last touched (advisory);
#   (d) frontmatter id integrity across every column and the slice tree, plus the declared registers;
#   (e) [Role]-prefix scan of every trunk commit since the commit hook was added (the last ROLE_SCAN_N when
#       that start cannot be derived); a commit scripts/drift-ack.sh recorded is listed, not counted;
#   (e2) drift-acknowledged.tsv is edited only by scripts/drift-ack.sh;
#   (f) [f0] the main checkout's uncommitted and untracked paths (advisory); then, under its own header,
#       unpublished work in both homes the process writes to — [f1] trunk ref and [f2] .kanban-wt;
#       then, under a third, a remote branch ([f3]) and a linked worktree ([f4], clean or holding
#       changes) left by a card already in done/ or qa_complete/ (advisory); then, under a fourth, the
#       board worktree's uncommitted tracked changes ([f5]; under a header of its own, and setting the verdict, when one stands
#       outside progress/ and no running op holds the board lock) and the uncommitted work in the other linked
#       worktrees ([f6]) (advisory); then, under a fifth,
#       [f7] a card still in dev_complete/ whose squash commit is on the trunk (it sets the verdict);
#   (g) graduation — has day one finished, a `hooks: off` line while the agent's hook file (process/AGENT.md names it; Claude Code's with no form) wires none of the kit's, and whether
#       `core.hooksPath` reads back as `scripts/githooks`, and a `CLAUDE.md` or `CLAUDE.local.md` at the project root or
#       above it that holds no `@AGENTS.md` line, and whether process/KIT-FEEDBACK.md and process/LOCAL-PROCEDURES.md
#       exist (advisory), and whether scripts/agent-check.sh has passed for the agent the form names (a finding only while the form of a new project says that day one waits);
#   (h) generated-trailer scan of the same commits as (e), acknowledged ones listed the same way;
#   (i) blocks:/blocked_by: symmetry (advisory here; a landing refuses a finding it introduces);
#   (j) downtime-queue claim drift (advisory);
#   (k) declined/ depth, a count (advisory);
#   (l) declared reference integrity — every cited register id resolves;
#   (m) how many landed issues carry `prd: n/a`, and how many name neither a PRD nor a reason; and, for a PRD that keeps a
#       change trail (`pending_changes:` or `## Changes`), the tickets that disagree with it (advisory);
#   (n) whether the newest session entry ends with its `kit-feedback:` line (advisory);
#   (o) the kit upgrade: KIT-VERSION's form, and an open upgrade checklist's unmarked items (advisory).
#   (p) CORPUS.md forward-reference integrity — a dangling id, a landed id not flipped to present,
#       and a SEED-step marker once day one has closed.
#   (q) declared-register entry SHAPE — every `D-NN` entry is exactly three fields, and one
#       a later entry's `**Supersedes.**` line names is stamped or retired; under --full,
#       a commit that changed a Ruling carries a stamp; `## Findings` numbering does not collide
#       (advisory here; a landing that changes a register refuses a shape finding it introduces).
#   (r) declared reverse coverage — a live register entry that CONSTRAINS a PRD but that PRD never
#       cites; a `[cross-cutting]` entry, or one a `prd: n/a` card's `forks:` names, is exempt (advisory here; a landing that changes
#       `requirements/` refuses a finding it introduces).
#   (s) model pins vs the ladder — a leaf-worker pin that disagrees with its ladder cell, or, where
#       that cell is unfilled, with what scripts/set-models.sh last wrote; and a line counting the
#       ladder rows still `<fill in>` (advisory).
#   (t) answered, not reconciled — a question file in the project's question channel that carries an
#       answer (process/contracts/ask.md § 5a) that no register line has named since, with the card it parks; and one whose answer this checkout holds but the trunk does not (advisory).
#   (u) unquoted card titles that are not valid plain YAML — a `title:` holding `: ` or ` #`, ending
#       in `:`, or starting with a YAML indicator (advisory; never part of a landing's property check).
#   (v) scripts/ against process/KIT-MANIFEST — a listed file missing from the trunk, and a script the
#       manifest does not list (the project's own or a module's); presence only (advisory).
#   (w) PROJECT.md's Run it row against the unattended profile, where the project runs unattended — a run
#       command no rule covers, or a scripts/run-it.sh it cannot run (advisory).
# After the lettered arms, scripts/check-board.d/<NN>-<name>.sh run as `[+<name>]` arms (the contract
# is process/contracts/drift-report.md § 5, implemented at the loop below); they carry no letter, so
# the letter lists below stay exact. Any other file there but README.md and dot files is named as not run.
# Arms (d), (i), (l), (p), (q), (r) are lib/board-properties.sh's functions, the same ones
# lib/qa-gate.sh's kit_board_property_check runs at a landing, so the report and the refusal
# cannot disagree about a property.
# This list and the print order must hold the same letters, in the same order, once each:
#   grep -oE '^[[:space:]]*echo "\[[a-z][0-9]*\]' scripts/check-board.sh | grep -oE '\[[a-z][0-9]*\]' | uniq
#   grep -E '^#   \([a-z][0-9]*\)' scripts/check-board.sh | sed -E 's/^#   (\([a-z][0-9]*\)).*/\1/'
#
# EVERY ARM NAMES THE SOURCE IT READ, AND SAYS SO WHEN IT COULD NOT READ ONE. A trunk property is
# read from <remote>/<trunk> by name, never from the current checkout: from a branch, arm (d)
# cannot see a collision that exists only on the trunk, and would print ✓. Arm (f) is local by
# design and names each home it reads. With no <remote>/<trunk> ref the arms read the working
# tree and say so. NO FETCH: a hang at session start is worse than a dated answer, so the ref is
# read as it stands and labelled with its sha.
#
# PRESENTATION (process/contracts/drift-report.md § 4 item 6): by default the findings print first and
# the arms that found nothing fold into one named line; --full prints every arm in the order below, with
# each one's count and source, and alone walks a register's history (arm (q)). Both end on the same
# verdict line. --branch [<ref>] prints, in place of the report, what a landing of <ref> would refuse (--help).
# Callers: the SessionStart hook (scripts/hooks/session-start.sh); release.sh gate (d) and
# kit-init.sh self-check (3), which both key on its verdict line; a human at session close.
# Exit 0 whatever it finds (drift is in the output, not the exit status); 2 on a usage error.
# Read-only; it never mutates.
set -uo pipefail
# Every arm reads cards and registers byte-wise: an awk that fails on a byte its locale cannot decode
# prints nothing, and nothing reads as "no finding" (process/contracts/drift-report.md § 4 item 7).
# The caller's own LC_ALL is kept (set or not) and restored for a check-board.d arm, which is the
# project's own command and answers in the locale it was launched in.
if [ "${LC_ALL+x}" = x ]; then CB_CALLER_LC_SET=1; CB_CALLER_LC="$LC_ALL"; else CB_CALLER_LC_SET=0; CB_CALLER_LC=""; fi
export LC_ALL=C
# `git status` writes the index it refreshed, and that lock can refuse a commit another session is making in the worktree this report reads.
# The variable form of --no-optional-locks: a git older than the option ignores it, where the option itself would fail the read.
export GIT_OPTIONAL_LOCKS=0

# ── ARGUMENT SHAPE (process/contracts/issue-creation.md § 3): a usage request is answered first,
#    in any position; an unknown option exits 2 before any inspection. The exit-0 convention
#    covers what the report FOUND, not a mis-invocation.
CB_FULL=0
for _a in "$@"; do
  case "$_a" in
    -h|--help)
      echo "Usage: $(basename "$0") [--full | --branch [<ref>]]"
      echo ""
      echo "Reports board drift. The arms and their letters are printed as it runs."
      echo ""
      echo "By default the findings (⚠) print first, then any check that did not run, then ONE line"
      echo "naming every arm that found nothing, then the verdict. --full prints every arm in order,"
      echo "each with its count and the source it read."
      echo ""
      echo "--full also reads each declared register's git history for a changed Ruling with no stamp."
      echo ""
      echo "--branch [<ref>] prints, in place of the report, what a landing of <ref> would refuse: the board"
      echo "properties [d] [i] [l] [p] [q] [r] the trunk tip as last fetched lacks and the trunk with <ref> squash-merged"
      echo "into it has, by the landing's own comparison (lib/qa-gate.sh kit_board_property_check), at <ref>@<sha>."
      echo "<ref> defaults to the checkout's branch; a branch name is the LOCAL branch, as the landing reads it. It"
      echo "runs only from a copy of scripts/ that is the trunk's, as the landing does. Nothing is fetched. It exits 0."
      echo ""
      echo "Environment it reads: KWT_REMOTE (the remote, default origin), DQ_FILE (arm [j]'s queue),"
      echo "CORPUS_FILE (arm [p]'s manifest), KIT_UNATTENDED (1 turns arm [w] on), and CLAUDE_PROJECT_DIR (the project root, followed only"
      echo "when this script sits in no git repository; otherwise the report is about its own)."
      echo ""
      echo "Informational by convention: it exits 0 whatever it finds (2 only for a usage error), because drift belongs in the"
      echo "output and not in the exit status. Read-only — it inspects files and the repository's"
      echo "status, and never mutates."
      exit 0 ;;
  esac
done
# --branch takes the next word as its <ref> unless that word starts with '-'; an empty <ref> is a usage error.
CB_BRANCH=0; CB_BRANCH_REF=""; CB_BRANCH_GIVEN=0; _n=$#
while [ "$_n" -gt 0 ]; do
  _a="$1"; shift; _n=$((_n - 1))
  case "$_a" in
    --full) CB_FULL=1 ;;
    --branch=*) CB_BRANCH=1; CB_BRANCH_GIVEN=1; CB_BRANCH_REF="${_a#--branch=}" ;;
    --branch)
      CB_BRANCH=1
      if [ "$_n" -gt 0 ]; then case "$1" in -*) : ;; *) CB_BRANCH_GIVEN=1; CB_BRANCH_REF="$1"; shift; _n=$((_n - 1)) ;; esac; fi ;;
    *)
      echo "Error: unknown option: $_a" >&2
      echo "  $(basename "$0") takes one option, --full or --branch [<ref>] (and --help); run it with no arguments for the folded report." >&2
      exit 2 ;;   # exit-class: usage
  esac
done
if { [ "$CB_BRANCH_GIVEN" -eq 1 ] && [ -z "$CB_BRANCH_REF" ]; } || { [ "$CB_BRANCH" -eq 1 ] && [ "$CB_FULL" -eq 1 ]; }; then
  echo "Error: --branch was given an empty <ref>, or beside --full. Name the revision (--branch=<ref>), or pass --branch alone for the checkout's branch." >&2
  exit 2   # exit-class: usage
fi

# ── THE FOLDED REPORT (the default). The report below is written arm by arm, in letter order, and a
#    session that reads it through the SessionStart hook is cut at a byte budget, so what prints first
#    is what is read. The default therefore runs the full report as a child (--full) and prints it
#    reordered: the preamble, every arm holding a ⚠ line, every other arm in full, ONE line naming each
#    arm that was folded, then the verdict. WHAT FOLDS DEPENDS ON WHO WROTE THE ARM. The kit's own
#    lettered arms print a ⚠ for every finding and say so when they skip, so one folds when it holds
#    no ⚠ and no skipped / did-not-run / not-measured wording. A `[+name]` arm is a module's or an
#    adopter's, and signals a finding in words the kit does not control (the extension contract asks
#    for no glyph), so it folds only when POSITIVELY clean: no ⚠, no skip wording, at least one ✓,
#    every line under its heading a ✓ line, and no `status 3` line naming it (the arm loop below prints
#    one for any arm that returned 3, naming the arm, wherever the arm's own lines put it; a lettered
#    section that holds such a line is never folded either, whatever heading-shaped line the arm
#    printed above it). A section holding a `↳` line, something still to be done, is not folded either. The one
#    lettered exception is [g]: when it holds no ⚠ and reads graduation COMPLETE, its heading, its
#    `hooks:` line and its `→ graduation` verdict line print and the rest folds, because
#    process/MANUAL.md and the start skill send a session to those two lines. An arm that lists
#    an acknowledged commit (a `drift-acknowledged:` line) is printed in full and never folded, because
#    release.sh relays those lines from this report. Nothing is rewritten: every line printed is a line the child
#    printed. The child is the full report less arm [q]'s history walk (CB_FOLD_CHILD says so), the one reading
#    a session start does not pay for. With no verdict line to anchor on, the child's report
#    is printed as it came. The folded line names an arm by its heading (`[c: progress.md § Log SLICE]`)
#    when its letter heads more than one section, so no letter is both printed and called quiet.
#    scripts/hooks/session-start.sh keys on the folded line's lead, and keeps the lines above past its
#    byte budget.
if [ "$CB_FULL" -eq 0 ] && [ "$CB_BRANCH" -eq 0 ]; then
  cb_raw_rc=0
  export CB_FOLD_CHILD=1
  cb_raw="$("${BASH:-bash}" "${BASH_SOURCE[0]}" --full)" || cb_raw_rc=$?
  printf '%s\n' "$cb_raw" | LC_ALL=C awk '
    function cutat(s, p,   i) { i = index(s, p); return i > 0 ? substr(s, 1, i - 1) : s }
    { raw[++nraw] = $0 }
    /^── board-drift:/ { verdict = $0; next }
    verdict != "" { next }
    /^\[([a-z][0-9]*|\+[A-Za-z0-9._-]+)\]/ {
      n++; head[n] = $0; t = $0; sub(/\].*$/, "]", t); tag[n] = t; body[n] = $0; hd[n] = 1
      if ($0 ~ /⚠/) warn[n] = 1
      if ($0 ~ /✓/) ok[n] = 1
      if ($0 ~ /DID NOT RUN|did not run|skipped|not measured/) skip[n] = 1
      next
    }
    n == 0 { pre = pre $0 "\n"; next }
    {
      body[n] = body[n] "\n" $0
      if ($0 ~ /^[[:space:]]*$/) next
      if ($0 ~ /⚠/) warn[n] = 1
      if ($0 ~ /DID NOT RUN|did not run|skipped|not measured/) skip[n] = 1
      if ($0 ~ /✓/) ok[n] = 1; else other[n] = 1
      if ($0 ~ /^[[:space:]]*(⚠ )?↳ \[\+[^]]+\] status 3/) {
        sn = $0; sub(/^[[:space:]]*(⚠ )?↳ /, "", sn); sub(/\].*$/, "]", sn); st3[sn] = 1; hit3[n] = 1
      }
      if ($0 ~ /drift-acknowledged:/) ackl[n] = 1
      if ($0 ~ /^[[:space:]]*↳ /) todo[n] = 1
      if ($0 ~ /^[[:space:]]*hooks:/) hooksl[n] = $0
      if ($0 ~ /^[[:space:]]*→ graduation/) arrow[n] = $0
    }
    END {
      if (verdict == "") { for (i = 1; i <= nraw; i++) print raw[i]; exit }
      printf "%s", pre
      # A verdict that is not clean with no ⚠ anywhere was set by an arm that printed none (a lettered arm
      # must print a ⚠ before it sets `drift`): leave every deciding lettered arm in view, and say so.
      anywarn = 0
      for (i = 1; i <= n; i++) if (warn[i]) anywarn = 1
      unnamed = (verdict !~ /board-drift: clean/ && !anywarn)
      for (i = 1; i <= n; i++) {
        cls[i] = 2
        if (warn[i] || hit3[i] || (substr(tag[i], 1, 2) == "[+" && st3[tag[i]])) cls[i] = 1
        else if (ackl[i] || todo[i]) cls[i] = 2
        else if (tag[i] == "[g]" && arrow[i] ~ /graduation COMPLETE/ && !skip[i]) cls[i] = 3
        else if (substr(tag[i], 1, 2) == "[+") { if (ok[i] && !other[i] && !skip[i] && !st3[tag[i]]) cls[i] = 4 }
        else if (!skip[i] && !(unnamed && head[i] !~ /reports only/)) cls[i] = 4
      }
      for (i = 1; i <= n; i++) if (cls[i] == 1) { bb = body[i]; sub(/\n+$/, "", bb); print bb; print "" }
      for (i = 1; i <= n; i++) {
        if (cls[i] == 2) { bb = body[i]; sub(/\n+$/, "", bb); print bb; print "" }
        else if (cls[i] == 3) {
          print head[i]
          if (hooksl[i] != "") print hooksl[i]
          print arrow[i]; print ""
        }
      }
      for (i = 1; i <= n; i++) sections[tag[i]]++
      list = ""
      for (i = 1; i <= n; i++) if (cls[i] == 4) {
        lab = tag[i]
        if (sections[tag[i]] > 1) {
          s = head[i]; sub(/^\[[^]]*\][[:space:]]*/, "", s)
          s = cutat(s, ":"); s = cutat(s, " — "); s = cutat(s, " ("); s = cutat(s, " ✓")
          if (length(s) > 56) { s = substr(s, 1, 56); sub(/[[:space:]]+[^[:space:]]*$/, "", s); s = s "…" }
          lab = substr(tag[i], 1, length(tag[i]) - 1) ": " s "]"
        }
        seen[lab]++
        if (seen[lab] > 1) lab = substr(lab, 1, length(lab) - 1) " #" seen[lab] "]"
        list = list (list == "" ? "" : " ") lab
      }
      if (list != "") { print "── no findings, folded (./scripts/check-board.sh --full prints each one with its count and source, and reads each register\047s ruling history): " list; print "" }
      if (unnamed) { print "── the verdict below was set by an arm that printed no ⚠ line: the deciding arms above are shown in full, and ./scripts/check-board.sh --full prints all of it"; print "" }
      print verdict
    }'
  exit "$cb_raw_rc"   # exit-class: internal  (0 unless the full report itself died; nothing it finds sets it)
fi
# Set only by the default run above, on its child: a run somebody asked --full of reads the history too.
CB_DEFAULT_RUN="${CB_FOLD_CHILD:-}"; unset CB_FOLD_CHILD

# ── Greppable defaults: consumers and tests DERIVE these with sed. Never re-type them elsewhere.
# STATUS_FOLDERS is NOT declared here: scripts/lib/status-folders.sh is the one authority, loaded
# below, and a landing reads it from the trunk's copy of that file.
# QA_COMPLETE_THRESHOLD is NOT declared here: scripts/config.sh is the one authority
# (process/contracts/config-seam.md), and arm (b) reads it from $CB_TREE below, so a
# value an adopter declared there is honoured rather than shadowed by a second default.
KIT_QA_COMPLETE_THRESHOLD_DEFAULT=10
# § Log rotation trigger, in BYTES: a few long lines carry real token weight at a small line
# count. 32 KiB ≈ 8k tokens of session-start budget. Rotate with archive-progress.sh.
PROGRESS_LOG_BYTE_THRESHOLD=32768
# WHOLE-FILE size, a separate advisory threshold (10x the § Log one): the § Log arm stops where
# § Log ends (CB_LOG_DATED_H2, below) and cannot see the rest of the file. Reusing the § Log number would make this
# arm red forever, and so ignored. It never sets `drift`.
PROGRESS_WHOLE_FILE_BYTE_THRESHOLD=327680
# THE REPORT'S TIME BUDGET: REPORT_BUDGET_FILES more tracked files add at most REPORT_BUDGET_SECONDS
# seconds to the default report (the self-test measures it). Every session start runs the report, so an
# arm that reads the whole tree starts no process per file.
REPORT_BUDGET_FILES=2000
REPORT_BUDGET_SECONDS=20
ROLE_SCAN_N=20        # how many recent trunk commits the HISTORY ARMS scan when the rule's epoch cannot be derived — (e) and (h) share it: one idea, one number
# Check (d): the frontmatter key holding an issue's id, and the id SHAPE (a pattern, not the
# configured prefix, so a board mid-rename still parses).
ISSUE_ID_KEY='id'
ISSUE_ID_PATTERN='[A-Za-z]+-[0-9]+'
# Check (d)'s second identifier space, the registers (contracts/drift-report.md invariant 4).
# One record per register:  <path>|<heading mark>|<id shape>   (path repo-relative; an absent
# register SKIPS with its reason). Add a record per register you keep. Arm (l) resolves a citation
# against each record's own id shape. Which records a landing reads: process/contracts/landing-gate.md.
REGISTERS='requirements/DECISIONS.md|### |D-[0-9]+'
# ─── ARM (l)'s OPERANDS: declared reference integrity ────────────────────────
# Only text that DECLARES itself a citation is read. Never a bare id grep plus a comment strip: a
# bare id cannot tell a citation from a mention, and a comment stripper is a second parser that
# fails silently (a stray `<!--` in a shell string swallows everything up to the next `-->`, and
# the file then reads clean).
# The marker itself — case, spacing, list and range forms — is read by lib/decision-register.sh's
# kit_decisions_cited, the ONE reader of it, for every caller:
# a second copy of the marker regex here would let one reader see a citation another cannot.
# THE POPULATION: every tracked text file in this source, EXCEPT the paths below — named here so
# the arm's own printed line states its population, not just its verdict. Widened from a declared
# surface list (PRDs and cards only): a citation planted outside a declared surface (PROJECT.md, a
# dev record, a README) read clean, because "every citation resolves" only meant "every citation on
# a surface we named". Each exclusion below is a directory this project's own tooling ever writes,
# never the adopting project's own prose:
#   scripts/        — ids there are comments and fixtures, not a project's own citations.
#   .git/            — version-control internals, never project prose.
#   .claude/skills/  — vendored, upstream skill text (process/EXTRACTION.md's provenance table):
#                      never authored by the adopting project, so a citation inside one is not
#                      this project's to resolve.
# Add a path here only for a directory that is SHIPPED MACHINERY, never for a directory merely
# unlikely to cite — unlikely is not the same as cannot.
CITATION_EXCLUDE='scripts/
.git/
.claude/skills/'
# ─── ARM (r)'s OPERAND: declared reverse coverage ─────────────────────────────
# Where a PRD lives is not declared here: PRD_SURFACE is derived below from scripts/config.sh
# (PRD_PREFIX is declared there).
# The exemption token: format law lives in requirements/DECISIONS.md § "Which decisions live HERE"
# — at the HEAD of an entry's Ruling field, the same place the THIRD/FOURTH states put theirs, in
# the same three fields, never a fourth.
CROSS_CUTTING_MARKER='\[cross-cutting\]'
# How far into a file check (d) looks for the frontmatter's OPENING `---`. Not always line 1: a
# card minted from a template carries an HTML comment above it. The cap stops a `---` rule deep in
# a body being read as a fence.
FRONTMATTER_SCAN_LINES=25
# Arm [g]'s (g2) FILL class, the NON-MARKDOWN members: PROJECT.md's blanks are read by their
# <angle-bracket> shape (markdown), but these two ship the disposition in comment/ignore-file
# syntax and write their instruction as a `FILL ME.` sentinel line instead — so they are read by
# THAT shape, not the angle-bracket one.  One record per member:  <path>|<sentinel prefix>
GRADUATION_FILL_MEMBERS='.gitignore|# FILL ME.
.env.example|# FILL ME.'
# Arm [g]'s (g3) DELETE-IF-UNUSED class: the one file an adopter records a kept-on-purpose
# decision in, and the exact mechanical line process/SEED.md's step 8 mints it with (the form
# travels from there — this is a reader, not a second place that states it).
GRADUATION_LOCAL_PROCEDURES='process/LOCAL-PROCEDURES.md'
# Arm [g]'s (g6) ADAPTER BLANKS line: the template AGENTS.md is built from, whose own blanks are the operand.
GRADUATION_ADAPTER_TEMPLATE='process/templates/AGENTS-adapter.template.md'
GRADUATION_README_TEMPLATE='process/templates/README.template.md'

# Repo root: the repository this script sits in (scripts/..). An inherited CLAUDE_PROJECT_DIR may name
# another project, so it is followed only by a copy that sits in no repository.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." 2>/dev/null && pwd || true)"
if [ -n "${CLAUDE_PROJECT_DIR:-}" ] && { [ -z "$REPO_ROOT" ] || ! git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; }; then
  REPO_ROOT="$CLAUDE_PROJECT_DIR"
fi

# The upgrade staging directory, read from the one line that declares it (kit-upgrade.sh's
# STAGE_DIR). Its files are the NEW kit's copies awaiting a merge, not the project's own: arms [g]
# and [l] skip them and print how many. Empty when kit-upgrade.sh is absent: nothing is skipped.
CB_STAGE_DIR="$(sed -n "s/^STAGE_DIR='\([^']*\)'\$/\1/p" "$REPO_ROOT/scripts/kit-upgrade.sh" 2>/dev/null | sed -n '1p' || true)"
cb_staged() { [ -n "$CB_STAGE_DIR" ] || return 1; case "$1" in "$CB_STAGE_DIR"/*) return 0 ;; esac; return 1; }   # return-class: predicate

# The shared already-lived probe, resolved from THIS script's location (it ships beside this
# script; REPO_ROOT may name another tree). It also declares § Log's heading, which arms
# c and n read. A load failure is a recorded skip, never an
# exit (the one exit 2 is the usage error above).
# § Log ENDS, for arms c and n alike and at the same Log boundary as archive-progress.sh, at the next `## `
# heading that is not a dated entry: an entry written a level up (`## YYYY-MM-DD`) is still in the Log.
CB_LOG_DATED_H2='^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'

CB_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)/lib"
# shellcheck source=lib/hold-output.sh
[ ! -f "$CB_LIB_DIR/hold-output.sh" ] || { . "$CB_LIB_DIR/hold-output.sh"; kwt_hold_output; }   # a reader that stops early gets its lines and no write error
CB_LIVED_LIB_ERR=""
# shellcheck source=lib/lived-probe.sh
if [ ! -f "$CB_LIB_DIR/lived-probe.sh" ] || ! . "$CB_LIB_DIR/lived-probe.sh"; then
  CB_LIVED_LIB_ERR="scripts/lib/lived-probe.sh is missing (this check sees ABSENCE only — an unsourceable file aborts before it runs)"
elif ! command -v kit_lived_signals >/dev/null 2>&1; then
  CB_LIVED_LIB_ERR="scripts/lib/lived-probe.sh sourced, but kit_lived_signals is NOT DEFINED"
fi

# Which hook file is in force (arm [g]): the form's, or Claude Code's where there is no form.
# shellcheck source=lib/agent-form.sh
[ ! -f "$CB_LIB_DIR/agent-form.sh" ] || . "$CB_LIB_DIR/agent-form.sh"

# The one reader of a config.sh glob array (CODE_GLOBS, TEST_GLOBS), shared with the ablation
# check. Without it the arms that read those arrays cannot run: a recorded skip, never an exit
# and never a verdict read off an empty answer.
CB_GLOB_LIB_ERR=""
# shellcheck source=lib/glob-array.sh
if [ ! -f "$CB_LIB_DIR/glob-array.sh" ] || ! . "$CB_LIB_DIR/glob-array.sh" 2>/dev/null; then
  CB_GLOB_LIB_ERR="scripts/lib/glob-array.sh is missing or does not load"
elif ! command -v kit_glob_array >/dev/null 2>&1; then
  CB_GLOB_LIB_ERR="scripts/lib/glob-array.sh sourced, but kit_glob_array is NOT DEFINED"
fi

# The status folder set, from the one file that declares it. A load failure leaves STATUS_FOLDERS
# empty: arm (a) then reports that it checked nothing and sets the verdict to drift.
STATUS_FOLDERS=""
CB_STATUS_LIB_ERR=""
# shellcheck source=lib/status-folders.sh
if [ ! -f "$CB_LIB_DIR/status-folders.sh" ] || ! . "$CB_LIB_DIR/status-folders.sh" 2>/dev/null || [ -z "${KIT_STATUS_FOLDERS:-}" ]; then
  CB_STATUS_LIB_ERR="scripts/lib/status-folders.sh is missing or declares no KIT_STATUS_FOLDERS"
else
  STATUS_FOLDERS="$KIT_STATUS_FOLDERS"
fi

# The shared register parser (arm [l] reads the register through it, as a landing does). A load
# failure degrades arm [l] to its own "no register read" line — it already handles l_reg_read==0
# as absence — never an exit.
# shellcheck source=lib/decision-register.sh
[ -f "$CB_LIB_DIR/decision-register.sh" ] && . "$CB_LIB_DIR/decision-register.sh" 2>/dev/null || true

# The shared attribution-family reader (arm [h] and scripts/githooks/commit-msg's rule (2) read
# the SAME wording list and fold the SAME Unicode hyphens the SAME way). A load failure degrades
# arm [h] to its own narrower, un-normalized pair — never an exit.
# shellcheck source=lib/attrib-trailer.sh
[ -f "$CB_LIB_DIR/attrib-trailer.sh" ] && . "$CB_LIB_DIR/attrib-trailer.sh" 2>/dev/null || true

# The drift window and the acknowledgement record, one authoring site shared with scripts/drift-ack.sh.
# A load failure is announced in [e] and holds the verdict: a window nobody derived is not a clean one.
CB_DW_ERR=""
# shellcheck source=lib/drift-window.sh
if [ ! -f "$CB_LIB_DIR/drift-window.sh" ] || ! . "$CB_LIB_DIR/drift-window.sh" 2>/dev/null || ! command -v kit_drift_window >/dev/null 2>&1; then
  CB_DW_ERR="scripts/lib/drift-window.sh did not load"
fi

# The shared PROJECT.md marker-line reader (arm [g]'s (g2d) and scripts/ask.sh read the SAME
# `principal:`/channel lines the SAME way — a natural fill with no backticks is not unfilled).
# A load failure leaves (g2d) unmeasured, never read by a second parser — never an exit.
# shellcheck source=lib/pm-field.sh
[ -f "$CB_LIB_DIR/pm-field.sh" ] && . "$CB_LIB_DIR/pm-field.sh" 2>/dev/null || true

# The shared board-property checks (arms [d], [i], [l], [p], [q], [r] and the landing in
# lib/qa-gate.sh run the SAME functions). A load failure leaves each of those arms printing that it
# did not run, never reading clean — and never an exit.
# shellcheck source=lib/board-properties.sh
[ -f "$CB_LIB_DIR/board-properties.sh" ] && . "$CB_LIB_DIR/board-properties.sh" 2>/dev/null || true
# The shared card-field reader (arm [m] and every script that reads a card's frontmatter key use
# it). A load failure leaves [m] printing that it did not run.
# shellcheck source=lib/card-field.sh
[ -f "$CB_LIB_DIR/card-field.sh" ] && . "$CB_LIB_DIR/card-field.sh" 2>/dev/null || true
# The squash search finish-pr.sh's refusal for a gone branch runs too (arm [f7] names a landed card that was never moved);
# a load failure leaves [f7] printing that it did not run.
# shellcheck source=lib/branch-rev.sh
[ -f "$CB_LIB_DIR/branch-rev.sh" ] && . "$CB_LIB_DIR/branch-rev.sh" 2>/dev/null || true
# Loaded means EVERY function the arms call is defined, the dependency libraries' included
# (lib/board-properties.sh's kit_bp_ready, defined last): a library that stopped part way leaves some of
# them unset, and the rest would fail as "command not found" and read as clean.
cb_bp_loaded() { command -v kit_bp_ready >/dev/null 2>&1 && kit_bp_ready; }
# An arm that did not run is not a clean one: it prints a ⚠ line and sets `drift`, so the verdict never
# reads `clean` over a check nobody made.
cb_bp_missing() {
  echo "      ⚠ scripts/lib/board-properties.sh is missing or did not load completely — this arm DID NOT RUN, so the verdict below is not clean  (nothing was checked, which is not a pass)"
  drift=1
}
# cb_bp_run <function> <args…> — runs one arm. A reader inside it that failed (an awk that exited non-zero,
# recorded by lib/board-properties.sh in CB_BP_FAIL) means the arm did not answer: its "✓ none" lines are
# withheld and a ⚠ line says so, and `drift` is set. With no temp file to record in, nothing could be said
# about the readers, so the arm is not run and says so.
CB_BP_FAIL="$(mktemp 2>/dev/null || true)"
CB_BP_RUNF=""
cb_bp_run() {
  : > "${CB_BP_FAIL:-/dev/null}" 2>/dev/null
  KIT_BP_FAIL_FILE="$CB_BP_FAIL"
  KIT_CARD_FAIL_FILE="$CB_BP_FAIL"
  CB_BP_RUNF="$(mktemp 2>/dev/null || true)"
  if [ -z "$CB_BP_FAIL" ] || [ -z "$CB_BP_RUNF" ]; then
    echo "      ⚠ this arm DID NOT RUN — no temp file could be made to watch its readers with, so the verdict below is not clean  (nothing was checked, which is not a pass)"
    drift=1
    return 0
  fi
  "$@" > "$CB_BP_RUNF"
  if [ -s "$CB_BP_FAIL" ]; then
    grep -v '✓' "$CB_BP_RUNF"
    if grep -qF 'declared in REGISTERS' "$CB_BP_FAIL" 2>/dev/null; then
      echo "      ⚠ this arm DID NOT RUN to its end — a reader was refused the id shape declared in REGISTERS ($(head -1 "$CB_BP_FAIL")); correct that declaration in scripts/check-board.sh; what is printed above is not the whole answer, so the verdict below is not clean"
    else
      echo "      ⚠ this arm DID NOT RUN to its end — a reader failed on a file it could not read ($(head -1 "$CB_BP_FAIL")); what is printed above is not the whole answer, so the verdict below is not clean"
    fi
    drift=1
  else
    cat "$CB_BP_RUNF"
  fi
  rm -f "$CB_BP_RUNF"; CB_BP_RUNF=""
}

# The arms outside the board-property set read their files through cb_awk: an awk that exits non-zero
# (a file it cannot read, a byte it cannot decode) writes one line to CB_RD_FAIL, a file because a
# failure inside $( ) is otherwise unseen. An arm calls cb_rd_begin before its readers and cb_rd_dead
# after them: a dead arm withholds its "✓" and "nothing found" lines, says DID NOT RUN (cb_rd_say) and
# sets `drift`, because an arm that read nothing has not answered and an unknown is not a clean answer.
# With no temp file to record in, nothing can be said about a reader, so every such arm says so.
CB_RD_FAIL="$(mktemp 2>/dev/null || true)"
CB_RD_WHAT=""   # what the next cb_awk reads, when its own message would not say (a pipeline's stdin)
cb_awk() {
  local rc err
  { err="$(awk "$@" 2>&1 1>&3)"; rc=$?; } 3>&1
  if [ "$rc" -ne 0 ] && [ -n "${CB_RD_FAIL:-}" ]; then
    printf 'awk exited %s%s: %s\n' "$rc" "${CB_RD_WHAT:+ (reading $CB_RD_WHAT)}" "$(printf '%s' "$err" | tail -n 2 | tr '\n' ' ')" >> "$CB_RD_FAIL"
  fi
  return "$rc"   # return-class: internal
}
# cb_rd_note <text> — records a reader failure that was not an awk's (a library reader's own status).
cb_rd_note() { [ -z "${CB_RD_FAIL:-}" ] || printf '%s\n' "$1" >> "$CB_RD_FAIL"; }
cb_rd_begin() { [ -z "${CB_RD_FAIL:-}" ] || : > "$CB_RD_FAIL"; KIT_CARD_FAIL_FILE="${CB_RD_FAIL:-}"; }
cb_rd_dead() { [ -z "${CB_RD_FAIL:-}" ] || [ -s "$CB_RD_FAIL" ]; }
# cb_rd_say <indent> — the line that replaces an arm's answer when a reader failed.
cb_rd_say() {
  local why next
  if [ -z "${CB_RD_FAIL:-}" ]; then
    why="the temp file that records a reader's failure could not be made, so no reader could be watched"
    next="make TMPDIR writable (or free space there), then rerun ./scripts/check-board.sh"
  else
    why="a reader failed ($(head -1 "$CB_RD_FAIL" | cut -c1-200))"
    next="fix the file the failure names, then rerun ./scripts/check-board.sh"
  fi
  echo "${1}⚠ this check DID NOT RUN to its end — $why; nothing printed for it is a clean answer, so the verdict below is not clean  (nothing was checked, which is not a pass). Next: $next"
  drift=1
}


# The shared model-seam reader (arm [s] and scripts/set-models.sh read the SAME class table, ladder
# cells and pin frontmatter). A load failure leaves [s] printing that it did not run.
# shellcheck source=lib/model-pins.sh
[ -f "$CB_LIB_DIR/model-pins.sh" ] && . "$CB_LIB_DIR/model-pins.sh" 2>/dev/null || true

# ── THE SOURCE EVERY TRUNK-PROPERTY ARM ANSWERS ABOUT ────────────────────────
# Resolved as kwt_resolve does, and the last link is READ from that library, never re-typed.
CB_REMOTE="${KWT_REMOTE:-origin}"
# Every link below the first is labelled GUESSED in the output (CB_TRUNK_SRC): a clean report
# about a guessed branch name is worse than none.
CB_TRUNK_SRC=""
CB_TRUNK="$(git -C "$REPO_ROOT" symbolic-ref --short "refs/remotes/$CB_REMOTE/HEAD" 2>/dev/null | sed "s|^$CB_REMOTE/||" || true)"
if [ -n "$CB_TRUNK" ]; then
  CB_TRUNK_SRC="$CB_REMOTE/HEAD"
else
  CB_TRUNK="$(git -C "$REPO_ROOT" config --get init.defaultBranch 2>/dev/null || true)"
  if [ -n "$CB_TRUNK" ]; then
    CB_TRUNK_SRC="GUESSED from init.defaultBranch (step 2) — $CB_REMOTE/HEAD is unset"
  else
    CB_TRUNK="$(sed -n 's/^KWT_TRUNK_LAST_RESORT="\${KWT_TRUNK_LAST_RESORT:-\([^}]*\)}"/\1/p' \
                  "$REPO_ROOT/scripts/lib/kanban-worktree.sh" 2>/dev/null | head -1)"
    [ -n "$CB_TRUNK" ] \
      && CB_TRUNK_SRC="GUESSED from the kit's last-resort constant (step 3) — neither $CB_REMOTE/HEAD nor init.defaultBranch is set"
  fi
fi

# CB_SRC_KIND is `ref` or `worktree`; CB_SRC_LABEL is what every arm prints. With no
# <remote>/<trunk> ref (day one, a local-only clone) the arms read the working tree and SAY SO.
# cb_head_label <repo> — a branch prints as its quoted name, a detached HEAD as
# "a detached HEAD at <short sha>" (a bare DETACHED would read like a branch name).
cb_head_label() {
  local b h
  if b="$(git -C "$1" symbolic-ref -q --short HEAD 2>/dev/null)"; then printf "'%s'" "$b"; return; fi
  h="$(git -C "$1" rev-parse --short HEAD 2>/dev/null || true)"
  printf 'a detached HEAD at %s' "${h:-<no commit>}"
}

CB_REF=""
CB_REV=""   # the one commit CB_REF named when the report began: the cards and the PRDs' history are read from it, so a fetch meanwhile splits no answer
CB_SRC_KIND="worktree"
CB_SRC_LABEL=""
if [ -n "$CB_TRUNK" ] \
   && git -C "$REPO_ROOT" rev-parse --verify --quiet "refs/remotes/$CB_REMOTE/$CB_TRUNK" >/dev/null 2>&1; then  # card-read-exempt: the trunk, not a card branch
  CB_REF="$CB_REMOTE/$CB_TRUNK"
  CB_SRC_KIND="ref"
  CB_REV="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "$CB_REF^{commit}" 2>/dev/null || true)"
  CB_SRC_LABEL="$CB_REF @ $(git -C "$REPO_ROOT" rev-parse --short "${CB_REV:-$CB_REF}" 2>/dev/null || echo '?')"
else
  CB_SRC_LABEL="WORKING TREE on $(cb_head_label "$REPO_ROOT") (no $CB_REMOTE/${CB_TRUNK:-<unresolved trunk>} ref)"
fi


# ── --branch [<ref>]: THE LANDING'S OWN COMPARISON, before the landing, in place of the report. The function is
#    lib/qa-gate.sh's kit_board_property_check, called as finish-pr.sh calls it: the trunk tip is the baseline, <ref>
#    is squash-merged into it in a scratch worktree, and only a finding it adds is refused. Its answer is printed as
#    it came; a refusal is printed, not made (exit 0, and no refusal record: kit_progress is unset in the subshell).
#    A branch name is the LOCAL branch (lib/branch-rev.sh, `-`), as the landing reads it; any other revision is read
#    as git names it. No card is named, so the landing's own move of the card is not applied. It runs only from a copy
#    of scripts/ the landing would run from: every file the landing holds (finish-pr.sh's _held_files, read from the
#    trunk's copy, never restated here) must hold the bytes of the trunk ref's, as the landing's lander-not-trunk-copy
#    test asks. That test compares git's ids by one listing and this one the bytes file by file, so the two part only where
#    this clone holds a local `git replace` of such a file or lacks its object; otherwise this copy's answer is not the landing's, and it says so instead of answering.
# cbb_held_off — prints " scripts/<f>" for each held file that differs from $CB_REF's; returns 1 when the list
# cannot be read (or this copy's scripts/lib is not there to compare).
cbb_held_off() {
  local list f sd
  sd="$(cd "$CB_LIB_DIR/.." 2>/dev/null && pwd)" || return 1
  list="$(git -C "$REPO_ROOT" show "$CB_REF:scripts/finish-pr.sh" 2>/dev/null | awk '/^_held_files="$/ { f = 1; next } f && /^"$/ { exit } f { print }')"
  [ -n "$list" ] || return 1
  for f in $list; do
    if git -C "$REPO_ROOT" cat-file -e "$CB_REF:scripts/$f" 2>/dev/null; then
      [ -e "$sd/$f" ] && git -C "$REPO_ROOT" show "$CB_REF:scripts/$f" 2>/dev/null | cmp -s - "$sd/$f" 2>/dev/null \
        || printf ' scripts/%s' "$f"
    elif [ -e "$sd/$f" ]; then   # here, and not on the trunk
      printf ' scripts/%s' "$f"
    fi
  done
}
if [ "$CB_BRANCH" -eq 1 ]; then
  trap 'rm -f "${CB_BP_FAIL:-}" "${CB_RD_FAIL:-}" 2>/dev/null' EXIT   # made above, before cb_cleanup's trap is set
  cbb_name="${CB_BRANCH_REF:-$(git -C "$REPO_ROOT" symbolic-ref -q --short HEAD 2>/dev/null || true)}"
  cbb_sha=""; cbb_off=""
  if ! command -v kit_card_branch_rev >/dev/null 2>&1; then
    :   # said below: the landing resolves a branch name through lib/branch-rev.sh
  elif [ -n "$cbb_name" ] && cbb_ref="$(kit_card_branch_rev "$REPO_ROOT" "$cbb_name" -)"; then
    cbb_sha="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "${cbb_ref}^{commit}" 2>/dev/null || true)"
  elif [ -n "$CB_BRANCH_REF" ]; then
    cbb_sha="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "${CB_BRANCH_REF}^{commit}" 2>/dev/null || true)"
  fi
  echo "board at a branch — what a landing would refuse, by its own comparison (lib/qa-gate.sh kit_board_property_check); reports only, nothing is fetched or landed:"
  if [ -z "$cbb_name" ]; then
    echo "      ⚠ DID NOT RUN — the checkout is $(cb_head_label "$REPO_ROOT"), not a branch, and no <ref> was given. Next: ./scripts/check-board.sh --branch <branch>"
  elif ! command -v kit_card_branch_rev >/dev/null 2>&1; then
    echo "      ⚠ DID NOT RUN — scripts/lib/branch-rev.sh did not load, and the landing reads '${cbb_name}' through it"
  elif [ -z "$cbb_sha" ]; then
    echo "      ⚠ DID NOT RUN — '${cbb_name}' names no commit here; a branch name is read as the LOCAL branch, as the landing reads it. Next: git fetch ${CB_REMOTE} '${cbb_name}:${cbb_name}' and re-run, or read the pushed tip: ./scripts/check-board.sh --branch ${CB_REMOTE}/${cbb_name}"
  elif [ "$CB_SRC_KIND" != ref ]; then
    echo "      ⚠ DID NOT RUN — no ${CB_REMOTE}/${CB_TRUNK:-<trunk>} ref to compare with, and a landing compares with nothing else  (read from: $CB_SRC_LABEL)"
  elif ! cbb_off="$(cbb_held_off)"; then
    if [ ! -d "$CB_LIB_DIR" ]; then
      echo "      ⚠ DID NOT RUN — this copy's scripts/lib was not found, so it cannot be compared with ${CB_REF}'s, and the landing runs only from a copy that is the trunk's"
    else
      echo "      ⚠ DID NOT RUN — the landing's list of the files it holds could not be read from ${CB_REF}:scripts/finish-pr.sh, and this copy of scripts/ is held to it"
    fi
  elif [ -n "$cbb_off" ]; then
    echo "      ⚠ DID NOT RUN — this copy of scripts/ is not ${CB_TRUNK}'s: these differ from ${CB_REF} (changed on this branch or locally, or older than the trunk's):${cbb_off}"
    echo "        The landing refuses to run from such a copy (lander-not-trunk-copy), and this comparison is sourced from it, so its answer would not be the landing's."
    echo "        Next: run it from a checkout of ${CB_TRUNK}, freshly pulled: git switch ${CB_TRUNK} && git pull --ff-only && ./scripts/check-board.sh --branch ${cbb_name}"
  elif [ ! -f "$CB_LIB_DIR/qa-gate.sh" ] || [ ! -f "$CB_LIB_DIR/refuse.sh" ]; then
    echo "      ⚠ DID NOT RUN — scripts/lib/qa-gate.sh or refuse.sh is missing, and the comparison is theirs"
  else
    echo "      ${cbb_name}@$(git -C "$REPO_ROOT" rev-parse --short "$cbb_sha") onto $CB_SRC_LABEL (as last fetched)"
    case "$CB_TRUNK_SRC" in GUESSED*) echo "      trunk: $CB_TRUNK_SRC" ;; esac
    cbb_rc=0
    # NO TRACE: the function's scratch goes under a directory of this run's own (TMPDIR; made from a template,
    # since macOS mktemp -d without one ignores TMPDIR), which the EXIT trap reaps however the run ends: every
    # worktree registered under it is removed, then the directory. Bash runs that trap when TERM or HUP ends the
    # subshell too; an INT (Ctrl-C) may end only the step it lands in (bash 3.2 does), and the function runs on to its
    # own cleanup.
    # This reap removes its own registration by the path git lists, folder or none. The body is a function, called
    # inside the command substitution (the subshell its trap and exits belong to): bash 3.2 cannot parse a `case`
    # written inside $( ).
    cbb_compare() {
      cbb_tmp="$(mktemp -d "${TMPDIR:-/tmp}/check-board-branch.XXXXXX" 2>/dev/null)" || { echo "no scratch directory could be made"; exit 70; }   # exit-class: internal
      cbb_tmp="$(cd "$cbb_tmp" && pwd -P)"
      export TMPDIR="$cbb_tmp"   # before the trap: the reap takes only what is under this run's own directory
      cbb_reap() {
        local w
        rm -rf "$cbb_tmp" 2>/dev/null
        while IFS= read -r w; do
          case "$w" in "worktree $cbb_tmp"/*) git -C "$REPO_ROOT" worktree remove --force "${w#worktree }" >/dev/null 2>&1 || true ;; esac
        done < <(git -C "$REPO_ROOT" worktree list --porcelain 2>/dev/null)
      }
      trap cbb_reap EXIT
      { . "$CB_LIB_DIR/refuse.sh" && . "$CB_LIB_DIR/qa-gate.sh"; } || { echo "scripts/lib/refuse.sh or qa-gate.sh did not load"; exit 70; }   # exit-class: internal
      unset -f kit_progress; kit_board_property_check "$REPO_ROOT" "$CB_REF" "$cbb_sha"
    }
    cbb_out="$(cbb_compare 2>&1)" || cbb_rc=$?
    printf '%s\n' "$cbb_out" | sed 's/^/      /'
    if [ "$cbb_rc" -eq 1 ]; then
      echo "      ⚠ a landing of ${cbb_name}@$(git -C "$REPO_ROOT" rev-parse --short "$cbb_sha") would be REFUSED for what the lines above name"
    elif [ "$cbb_rc" -eq 0 ] && grep -q '^BOARD_PROPERTY_CHECK: PASS' <<< "$cbb_out"; then
      echo "      ✓ no board finding this branch adds"
    else
      echo "      ⚠ the comparison did not run, for what the lines above name, so this is not a pass"
    fi
  fi
  exit 0
fi

# CB_TREE is the directory the board-reading arms walk. For a ref, one checkout of the ref into a temp
# dir: a `git show` per file would break the time budget on a large board.
CB_TREE="$REPO_ROOT"
CB_TMP=""
CB_IDX=""
cb_cleanup() { [ -z "$CB_IDX" ] || rm -f "$CB_IDX" 2>/dev/null; [ -z "${CB_BP_FAIL:-}" ] || rm -f "$CB_BP_FAIL" 2>/dev/null; [ -z "${CB_BP_RUNF:-}" ] || rm -f "$CB_BP_RUNF" 2>/dev/null; [ -z "${CB_RD_FAIL:-}" ] || rm -f "$CB_RD_FAIL" 2>/dev/null; [ -n "$CB_TMP" ] && rm -rf "$CB_TMP" 2>/dev/null; }
trap cb_cleanup EXIT
# The signals are trapped so the cleanup waits for the checkout below: with EXIT alone, a
# TERM or HUP runs cb_cleanup mid-copy and tar re-creates part of the temp dir. Signals not listed
# here, and SIGKILL, still race.
trap 'exit 143' TERM
trap 'exit 129' HUP
trap 'exit 130' INT
if [ "$CB_SRC_KIND" = "ref" ]; then
  CB_TMP="$(mktemp -d 2>/dev/null || true)"
  # Not `git archive`: it honours a `.gitattributes` `export-ignore`, which would hide a card from
  # every arm while the label still names the ref as read. A throwaway index checked out whole reads all of it.
  CB_IDX="$(mktemp 2>/dev/null || true)"
  if [ -n "$CB_TMP" ] && [ -n "$CB_IDX" ] \
     && GIT_INDEX_FILE="$CB_IDX" git -C "$REPO_ROOT" read-tree "${CB_REV:-$CB_REF}" >/dev/null 2>&1 \
     && GIT_INDEX_FILE="$CB_IDX" git -C "$REPO_ROOT" checkout-index -a -f --prefix="$CB_TMP/" >/dev/null 2>&1; then
    CB_TREE="$CB_TMP"
  else
    # Checkout of the ref failed: degrade to the working tree and RELABEL, so no arm names a ref it did not read.
    CB_SRC_KIND="worktree"
    CB_SRC_LABEL="WORKING TREE on $(cb_head_label "$REPO_ROOT") (could not read $CB_REF — checkout of the ref failed)"
    CB_REF=""; CB_REV=""
    CB_TREE="$REPO_ROOT"
  fi
fi

# One helper so no arm can print a verdict without its operand beside it.
cb_src() {
  printf 'read from: %s' "$CB_SRC_LABEL"
  # A guessed trunk name rides with the source line: every trunk arm is then a guess.
  case "$CB_TRUNK_SRC" in GUESSED*) printf '\n   trunk: %s' "$CB_TRUNK_SRC" ;; esac
}

# ── Arm (b)'s operand: QA_COMPLETE_THRESHOLD, read from THIS SOURCE's scripts/config.sh —
# never a second default re-typed here (process/contracts/config-seam.md § 2). Extracted by
# its fixed declaration shape, never sourced: $CB_TREE may be an archived ref, not a tree this
# process should execute. Absent or unparseable falls back to the kit's own default and says so.
QA_COMPLETE_THRESHOLD="$KIT_QA_COMPLETE_THRESHOLD_DEFAULT"
QA_COMPLETE_THRESHOLD_SRC="the kit's own default (scripts/config.sh not found in this source)"
if [ -f "$CB_TREE/scripts/config.sh" ]; then
  _qct="$(sed -n 's/^QA_COMPLETE_THRESHOLD="\${QA_COMPLETE_THRESHOLD:-\([^}]*\)}"/\1/p' \
            "$CB_TREE/scripts/config.sh" | head -1)"
  if printf '%s' "$_qct" | grep -qE '^[0-9]+$'; then
    QA_COMPLETE_THRESHOLD="$_qct"
    QA_COMPLETE_THRESHOLD_SRC="scripts/config.sh in this source"
  else
    QA_COMPLETE_THRESHOLD_SRC="the kit's own default (scripts/config.sh in this source does not declare QA_COMPLETE_THRESHOLD in its shipped shape)"
  fi
  unset _qct
fi

# ── Arms [g] and [r]'s PRD surface: requirements/<PRD_PREFIX>-*.md, PRD_PREFIX read from THIS
# SOURCE's scripts/config.sh (never sourced). Empty when it cannot be read: each arm then says so.
PRD_SURFACE="$(kit_prd_surface "$CB_TREE/scripts/config.sh" 2>/dev/null || true)"

# EVERY LETTERED ARM THAT SETS `drift=1` PRINTS A ⚠ LINE FIRST. The default report folds a quiet lettered arm,
# and a ⚠-less finding would fold with it; a verdict that is not clean with no ⚠ anywhere is reported as
# set by an arm that printed none (the fold above), but the arm itself must name its finding.
drift=0
echo "── check-board.sh — board-drift report @ $(date +%Y-%m-%dT%H:%M:%S)"
echo "   repo: $REPO_ROOT"
CB_NO_REPO=0
git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  || { CB_NO_REPO=1; echo "   ⚠ NOT A GIT REPOSITORY: $REPO_ROOT holds none, so the arms below read this folder's files only: nothing about a trunk, a branch or a commit was read. Make one with git init (process/SEED.md step 1)."; }
echo "   $(cb_src)"
if [ "$CB_SRC_KIND" = "ref" ]; then
  echo "   (not fetched — this is the last known state of $CB_REF; refresh with: git fetch $CB_REMOTE $CB_TRUNK)"
else
  echo "   ⚠ NOT A TRUNK REPORT. The arms below describe this checkout, not $CB_REMOTE/${CB_TRUNK:-<trunk>}."
  echo "     A board report from a feature branch is a report about the past."
fi

# ---------------------------------------------------------------------------
# (a) Folder vs last-Activity drift, across every column in STATUS_FOLDERS except the skip list
#     (done/ only, for the time budget). The column list is DERIVED, so a new column is in by
#     default and a skip owes a reason here. declined/ is walked: a hand-move there is as
#     invisible as anywhere, and this is the only arm that can see one. The slice cards of
#     progress/subtasks/<parent>/<column>/ are read with their column; a slice is judged only by an
#     entry in the movers' shape, `[<Role>] → <folder>`: one subtask.sh wrote before it carried the
#     arrow declares nothing, whatever its note says.
#     The declared status comes from the last Activity bullet that carries a transition arrow
#     `→ <folder>` (a declaration, what the mover emits), so a later `--note-only` entry, which
#     carries none, does not hide a hand move; on that bullet the FIRST arrow is read, the
#     mover's own (`[<Role>] → <folder>: <note>`), since the note follows it and may quote one;
#     only when no bullet carries an arrow does a backticked `<folder>` in the last bullet count
#     (a mention). A card with neither is not
#     judgeable, and the arm counts it. A bare `<folder>/` substring is never read: it matches
#     incidental path mentions.
# ---------------------------------------------------------------------------
# done/ only. A column added here owes its reason in the header above.
A_SKIP_COLS='done'
echo
echo "[a] Folder vs last-Activity drift (every column in STATUS_FOLDERS except ${A_SKIP_COLS}/) — $(cb_src):"
a_hits=0
a_cols=0
a_judged=0
a_unjudged=0
a_noact=0
a_slices=0
a_any=0
IFS='|' read -r -a a_all_cols <<< "$STATUS_FOLDERS"
for folder in ${a_all_cols[@]+"${a_all_cols[@]}"}; do
  [ ! -d "$CB_TREE/progress/$folder" ] || a_any=1
done
a_cols_list=()
for folder in ${a_all_cols[@]+"${a_all_cols[@]}"}; do
  case "|$A_SKIP_COLS|" in *"|$folder|"*) continue ;; esac
  a_cols_list+=("$folder")
done
# An empty derivation would make this arm vacuously green, so it is reported.
if [ "${#a_cols_list[@]}" -eq 0 ]; then
  echo "    ⚠ (control) no column survived the STATUS_FOLDERS derivation — this arm checked NOTHING; STATUS_FOLDERS is '$STATUS_FOLDERS' and the skip list is '$A_SKIP_COLS'${CB_STATUS_LIB_ERR:+; $CB_STATUS_LIB_ERR}"
  drift=1
fi
cb_rd_begin
for folder in ${a_cols_list[@]+"${a_cols_list[@]}"}; do
  dir="$CB_TREE/progress/$folder"
  # A missing column is a SKIP, never a pass (contracts/drift-report.md § 2-3).
  if [ -d "$dir" ]; then
    a_cols=$((a_cols+1))
  else
    echo "    – progress/$folder/ absent in this source  (skipped)"
  fi
  for f in "$dir"/*.md "$CB_TREE"/progress/subtasks/*/"$folder"/*.md; do
    [ -e "$f" ] || continue
    a_name="${f#"$CB_TREE/progress/"}"; a_slice=""
    case "$a_name" in
      subtasks/*) a_slice=1; a_slices=$((a_slices+1)); a_name="progress/$a_name" ;;
      *) a_name="${f##*/}" ;;
    esac
    # The judged bullet: within the "## Activity" section, the last line that begins (after
    # optional space) with "- " and carries an arrow target; with no such line, the last bullet.
    a_re="→[[:space:]]*(${STATUS_FOLDERS})"
    [ -z "$a_slice" ] || a_re="^[[:space:]]*-[[:space:]][^]]*][[:space:]]*$a_re"
    last="$(cb_awk -v re="$a_re" '/^##[[:space:]]+Activity/{a=1; next} a && /^[[:space:]]*-[[:space:]]/{ if ($0 ~ re) { l=$0; arrow=1 } else if (!arrow) l=$0 } END{print l}' "$f")"
    if [ -z "$last" ]; then
      a_unjudged=$((a_unjudged+1))
      grep -qE '^##[[:space:]]+Activity' "$f" 2>/dev/null || a_noact=$((a_noact+1))
      continue
    fi
    # PRECEDENCE, NOT A WIDER PATTERN: the arrow first, a backtick only when there is no arrow, so
    # "→ dev_complete: see `blocked`" reads as dev_complete. This arm is the guarantee, not the
    # mover's refusal of status tokens in notes: it reads every card, hand-edited ones included.
    if [ -n "$a_slice" ] && ! printf '%s' "$last" | grep -E "$a_re" >/dev/null 2>&1; then last=""; fi
    declared="$(printf '%s' "$last" \
      | grep -oE "→[[:space:]]*(${STATUS_FOLDERS})" 2>/dev/null \
      | grep -oE "(${STATUS_FOLDERS})" 2>/dev/null | head -1 || true)"
    if [ -n "$a_slice" ]; then
      declared="$(printf '%s' "$last" | grep -oE "][[:space:]]*→[[:space:]]*(${STATUS_FOLDERS})" 2>/dev/null | head -1 | grep -oE "(${STATUS_FOLDERS})" 2>/dev/null || true)"
    elif [ -z "$declared" ]; then
      declared="$(printf '%s' "$last" \
        | grep -oE "\`(${STATUS_FOLDERS})/?\`" 2>/dev/null \
        | grep -oE "(${STATUS_FOLDERS})" 2>/dev/null | tail -1 || true)"
    fi
    if [ -z "$declared" ]; then a_unjudged=$((a_unjudged+1)); continue; fi
    a_judged=$((a_judged+1))
    if [ "$declared" != "$folder" ]; then
      a_next=""
      if [ -n "$a_slice" ]; then
        a_id="${f##*/}"; a_id="${a_id%.md}"; a_id_re="^(${ISSUE_ID_PATTERN}-s[0-9]+)"
        if [[ $a_id =~ $a_id_re ]]; then a_id="${BASH_REMATCH[1]}"; fi
        a_next=". Next: ./scripts/subtask.sh move $a_id $declared, or move the file back"
      fi
      echo "    ⚠ $a_name: in $folder/ but last Activity declares → $declared$a_next"
      a_hits=$((a_hits+1)); drift=1
    fi
  done
done
a_note=""
[ "$a_noact" -eq 0 ] || a_note=" ($a_noact with no Activity section)"
[ "$a_slices" -eq 0 ] || a_note="$a_note; $a_slices slice card(s) under progress/subtasks/ among them"
if [ $((a_cols + a_slices)) -gt 0 ] && cb_rd_dead; then
  cb_rd_say "    "
elif [ "$a_any" -eq 0 ] && [ "${#a_cols_list[@]}" -gt 0 ]; then
  echo "    ⚠ no declared column exists under progress/ — there is no board in this source, so nothing was checked and the verdict below is not clean. Next: restore the column folders (a .gitkeep in each keeps an empty one on the trunk), or commit and push the kit if day one has not"
  drift=1
elif [ "$a_cols" -eq 0 ]; then
  echo "    – none of the columns this arm reads exists in this source — nothing was checked  (skipped)"
elif [ "$a_hits" -eq 0 ]; then
  echo "    ✓ none across $a_cols column(s): $a_judged judged, $a_unjudged not judgeable$a_note (every judgeable last-Activity entry matches its folder)"
else
  echo "    $a_judged judged, $a_unjudged not judgeable$a_note"
fi

# The project's question channel, repo-relative (empty when PROJECT.md leaves it blank): arm [t] reads it.
cb_channel() {
  local l
  command -v kit_pm_field >/dev/null 2>&1 && command -v kit_pm_channel_token >/dev/null 2>&1 && [ -f "$CB_TREE/PROJECT.md" ] || return 0
  l="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$CB_TREE/PROJECT.md")"
  kit_pm_blank "$l" || kit_pm_channel_token "$l"
}
# A card in an undeclared folder, a nested one or beside the columns is read by no arm: name it. The read
# places are the columns, the slice trees, history/, the acknowledgement record and the question channel;
# a hidden file and a README.md are not cards.
echo
echo "[a] Paths under progress/ that no arm reads (reports only — never changes the verdict below) — $(cb_src):"
if ! cb_bp_loaded; then
  cb_bp_missing
elif [ ! -d "$CB_TREE/progress" ]; then
  echo "    – progress/ absent in this source  (skipped)"
else
  cb_rd_begin
  KIT_BP_FAIL_FILE="${CB_RD_FAIL:-}"
  KIT_BP_WORKTREE=""; [ "$CB_SRC_KIND" = ref ] || KIT_BP_WORKTREE=1
  a_unread="$(kit_bp_tree_files "$CB_TREE" progress | CB_CHANNEL="$(cb_channel)" cb_awk -v cols="$STATUS_FOLDERS" '
    BEGIN { n = split(cols, c, "|"); for (i = 1; i <= n; i++) col[c[i]] = 1; ch = ENVIRON["CB_CHANNEL"]; sub(/^\.\//, "", ch); sub(/\/$/, "", ch) }
    /(^|\/)\./ || /(^|\/)README\.md$/ || /^progress\/history\// || $0 == "progress/drift-acknowledged.tsv" { next }
    ch != "" && ($0 == ch || index($0, ch "/") == 1) { next }
    {
      k = split($0, part, "/"); md = ($0 ~ /\.md$/)
      if (md && k == 3 && (part[2] in col)) next
      if (md && k == 5 && part[2] == "subtasks" && (part[4] in col)) next
      if (md && k == 6 && part[2] == "done" && part[3] == "subtasks" && (part[5] in col)) next
      print
    }')"
  KIT_BP_WORKTREE=""; KIT_BP_FAIL_FILE=""
  if cb_rd_dead; then
    cb_rd_say "    "
  elif [ -z "$a_unread" ]; then
    echo "    ✓ none: every file under progress/ is where an arm reads it"
  else
    while IFS= read -r a_p; do
      [ -n "$a_p" ] || continue
      echo "    ⚠ $a_p: no arm reads it — a card is progress/<column>/<ID>-<slug>.md, a slice progress/subtasks/<parent>/<column>/<ID>-<slug>.md; move it there, or out of progress/"
    done <<< "$a_unread"
  fi
fi

# ---------------------------------------------------------------------------
# (b) qa_complete/ column depth vs the archive threshold.
#     An ABSENT column is skipped, not counted as 0-and-passing: "0 / 10 ✓" over a
#     directory that does not exist is a statement about nothing.
# ---------------------------------------------------------------------------
echo
if [ ! -d "$CB_TREE/progress/qa_complete" ]; then
  echo "[b] qa_complete/ depth: progress/qa_complete/ absent in this source  (skipped) — $(cb_src)"
else
  qc_count=0
  for f in "$CB_TREE"/progress/qa_complete/*.md; do
    [ -e "$f" ] && qc_count=$((qc_count+1))
  done
  if [ "$qc_count" -gt "$QA_COMPLETE_THRESHOLD" ]; then
    echo "[b] qa_complete/ depth: $qc_count / $QA_COMPLETE_THRESHOLD threshold  ⚠ over — run ./scripts/archive.sh --apply — $(cb_src); threshold: $QA_COMPLETE_THRESHOLD_SRC"
    drift=1
  else
    echo "[b] qa_complete/ depth: $qc_count / $QA_COMPLETE_THRESHOLD threshold  ✓ — $(cb_src); threshold: $QA_COMPLETE_THRESHOLD_SRC"
  fi
fi

# ---------------------------------------------------------------------------
# (c) progress.md size — two distinct readings, so a ✓ on one is never read as the other:
#       • § Log SLICE: bytes from "## Log" to the next undated "## " heading (or EOF); sets drift.
#       • WHOLE FILE: total bytes against its own threshold; advisory, never sets drift.
# ---------------------------------------------------------------------------
echo
pmd="$CB_TREE/progress.md"
if [ -f "$pmd" ]; then
  if [ -z "${KIT_LOG_HEADING_ERE:-}" ]; then
    # The heading is declared in scripts/lib/lived-probe.sh; without it there is no § Log to find.
    echo "[c] progress.md § Log SLICE: ⚠ THIS CHECK DID NOT RUN — ${CB_LIVED_LIB_ERR:-scripts/lib/lived-probe.sh declares no KIT_LOG_HEADING_ERE}, and that file declares the '## Log' heading, so the verdict below is not clean  (nothing was checked, which is not a pass) — $(cb_src)"
    drift=1
  elif grep -qE "$KIT_LOG_HEADING_ERE" "$pmd"; then
    cb_rd_begin
    logbytes="$(cb_awk -v re="$KIT_LOG_HEADING_ERE" -v dh="$CB_LOG_DATED_H2" '
      /^##[[:space:]]/ && $0 !~ dh { if (inlog) exit; if ($0 ~ re) inlog=1 }
      inlog { print }
    ' "$pmd" | wc -c | tr -d ' ')"
    if cb_rd_dead; then
      echo "[c] progress.md § Log SLICE: THIS CHECK DID NOT RUN — no byte count was taken, the reason follows  (not measured) — $(cb_src)"
      cb_rd_say "      "
    elif [ "$logbytes" -gt "$PROGRESS_LOG_BYTE_THRESHOLD" ]; then
      echo "[c] progress.md § Log SLICE: $logbytes / $PROGRESS_LOG_BYTE_THRESHOLD bytes  ⚠ over — run ./scripts/archive-progress.sh --milestone <name> --keep-last <N> --apply — $(cb_src)"
      drift=1
    else
      echo "[c] progress.md § Log SLICE: $logbytes / $PROGRESS_LOG_BYTE_THRESHOLD bytes  ✓ — $(cb_src)"
    fi
  else
    echo "[c] progress.md § Log SLICE: no '## Log' heading found  (skipped) — $(cb_src)"
  fi
  wholebytes="$(wc -c < "$pmd" | tr -d ' ')"
  if [ "$wholebytes" -gt "$PROGRESS_WHOLE_FILE_BYTE_THRESHOLD" ]; then
    # `reports only` is a machine contract (contracts/drift-report.md § 4): kit-init's
    # self-check drops advisory sections by that literal. Without it this ⚠ fails an install.
    echo "[c] progress.md WHOLE FILE: $wholebytes / $PROGRESS_WHOLE_FILE_BYTE_THRESHOLD bytes  ⚠ over (reports only — it never changes the verdict below) — a rotation is due: ./scripts/archive-progress.sh --milestone <name> --keep-last <N> --apply — $(cb_src)"
  else
    echo "[c] progress.md WHOLE FILE: $wholebytes / $PROGRESS_WHOLE_FILE_BYTE_THRESHOLD bytes  ✓ — $(cb_src)"
  fi
  # LAST ENTRY vs the last CODE commit. "Code" is the project's own CODE_GLOBS (the code-vs-metadata
  # rule's one definition): a board move, a register edit or a progress.md commit touches no code
  # path, so none counts. Without a declared CODE_GLOBS nothing separates code from metadata, and
  # the check says it did not run. The entry's time is the commit that last touched progress.md.
  c_ref="${CB_REF:-HEAD}"
  c_specs=()
  c_nglob=0
  c_decl=0
  if [ -f "$CB_TREE/scripts/config.sh" ] && [ -z "$CB_GLOB_LIB_ERR" ]; then
    while IFS= read -r c_tag; do
      case "$c_tag" in
        E\|*) c_specs+=(":(top)${c_tag#E|}"); c_nglob=$((c_nglob+1)) ;;
        D) c_decl=1 ;;
      esac
    done < <(kit_glob_array CODE_GLOBS "$CB_TREE/scripts/config.sh")
  fi
  c_pc="$(git -C "$REPO_ROOT" log -1 --format=%H "$c_ref" -- ':(top)progress.md' 2>/dev/null || true)"
  if [ -n "$CB_GLOB_LIB_ERR" ]; then
    echo "[c] progress.md LAST ENTRY: THIS CHECK DID NOT RUN — $CB_GLOB_LIB_ERR, and CODE_GLOBS cannot be read without it  (skipped) — $(cb_src)"
  elif [ "$c_nglob" -eq 0 ]; then
    echo "[c] progress.md LAST ENTRY: THIS CHECK DID NOT RUN — CODE_GLOBS in scripts/config.sh is $([ "$c_decl" -eq 1 ] && echo 'declared empty' || echo 'undeclared'), so nothing separates a code commit from a metadata one  (skipped) — $(cb_src)"
  elif [ -z "$c_pc" ]; then
    echo "[c] progress.md LAST ENTRY: no commit of $c_ref has touched progress.md  (skipped) — $(cb_src)"
  else
    c_all="$(git -C "$REPO_ROOT" rev-list --count "$c_pc..$c_ref" 2>/dev/null || echo 0)"
    c_code="$(git -C "$REPO_ROOT" rev-list --count "$c_pc..$c_ref" -- "${c_specs[@]}" 2>/dev/null || echo 0)"
    c_when="$(git -C "$REPO_ROOT" log -1 --format='%h %cs' "$c_pc" 2>/dev/null || true)"
    if [ "${c_code:-0}" -gt 0 ]; then
      c_newest="$(git -C "$REPO_ROOT" log -1 --format='%h %s' "$c_ref" -- "${c_specs[@]}" 2>/dev/null || true)"
      echo "[c] progress.md LAST ENTRY: $c_code of $c_all commit(s) since progress.md was last touched ($c_when) touch a CODE_GLOBS path  ⚠ newest: $c_newest — the close ritual's 'progress.md written' step does not cover them; add the entry (reports only — a close with no code change is legal, and it never changes the verdict below) — $(cb_src); code = $c_nglob CODE_GLOBS entry/entries"
    else
      echo "[c] progress.md LAST ENTRY: 0 of $c_all commit(s) since progress.md was last touched ($c_when) touch a CODE_GLOBS path  ✓ — $(cb_src); code = $c_nglob CODE_GLOBS entry/entries"
    fi
  fi
else
  echo "[c] progress.md: not found in this source  (skipped) — $(cb_src)"
fi

# BEGIN check (d)
# ---------------------------------------------------------------------------
# (d) Frontmatter id integrity across EVERY column in STATUS_FOLDERS (done/ included: a new mint
#     can collide with an archived issue), then the same invariant for the declared REGISTERS.
#     The check is lib/board-properties.sh's kit_bp_ids, the one implementation the landing
#     (finish-pr.sh, subtask.sh) also calls: this arm reports it and sets `drift`, and a landing
#     refuses a finding the branch introduces. It reports; it never renumbers.
# ---------------------------------------------------------------------------
echo
echo "[d] Frontmatter id integrity (every column in STATUS_FOLDERS) — $(cb_src):"
if cb_bp_loaded; then
  cb_bp_run kit_bp_ids "$CB_TREE"
  [ "$KIT_BP_NHITS" -eq 0 ] || drift=1
else
  cb_bp_missing
fi
# END check (d)

# ---------------------------------------------------------------------------
# (e) [Role]-prefix scan of every trunk commit since the rule's epoch (the last ROLE_SCAN_N when no
#     epoch can be derived). Plain history, never
#     --first-parent: a forge squash-merge puts the real `[Role] <ID> …` subject on PARENT 2 of a
#     merge commit, so a merge is judged by parent 2 and a non-merge by its own subject.
#     Git/host subjects (Merge/Revert/autosquash) are exempt by the ONE function commit-msg calls,
#     lib/attrib-trailer.sh's kit_subject_exemption: no second list. The prefixes and the subjects are
#     read from the same source.
# ---------------------------------------------------------------------------
echo
# The canonical read, byte-identical to scripts/lib/role-set.sh's _kit_role_base (the self-test
# holds every site identical). FALLBACK POLICY HERE: a hardcoded set, ANNOUNCED in the output.
ROLE_PREFIXES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$CB_TREE/scripts/githooks/commit-msg" 2>/dev/null | head -1)"
# The literal below is the fallback and the half that drifts: correct it, never replace the
# derivation with it.
role_src="derived from scripts/githooks/commit-msg"
if [ -z "$ROLE_PREFIXES" ]; then
  ROLE_PREFIXES='PM|Dev|QA|Refactorer|UIDesigner|Orchestrator|Architect'
  # Named in the output: a ✓ over the fallback set is not a ✓ over your project's roles.
  role_src="THE KIT'S FALLBACK SET — commit-msg was not readable in this source, so this is not your project's declared role set"
fi
# The layers on top of that line (process/ROLES, process/roles.d/*), read from THIS source by
# lib/role-set.sh's kit_role_extend, the one reader the hook and the --role checks use. A library
# that did not load leaves the base alone, and the output says only what it read.
if [ -r "$CB_LIB_DIR/role-set.sh" ] && . "$CB_LIB_DIR/role-set.sh" 2>/dev/null \
   && command -v kit_role_extend >/dev/null 2>&1; then
  _rp_ext="$(kit_role_extend "$CB_TREE" "$ROLE_PREFIXES")"
  if [ "$_rp_ext" != "$ROLE_PREFIXES" ]; then
    ROLE_PREFIXES="$_rp_ext"
    role_src="$role_src, extended by process/ROLES and process/roles.d/"
  fi
  unset _rp_ext
fi
# The revision walked is stated, not implied.
if [ -n "$CB_REF" ]; then
  CB_RULE_REV="$CB_REF"
else
  CB_RULE_REV="HEAD"
fi
# THE RULE'S EPOCH AND THE WINDOW the history arms walk — derived ONCE here, by lib/drift-window.sh (the
# one authoring site, shared with scripts/drift-ack.sh), and shared by every history arm; no arm
# re-derives either. The epoch is the commit that ADDED scripts/githooks/commit-msg, the rule's start:
# earlier commits predate it and are not read. The hook file, not the stamp receipt (a hand-copy adopter
# has none); wiring core.hooksPath leaves no commit to find. kit-init's attribution filter uses a later
# boundary on purpose (see its board self-check). On a SHALLOW clone the add resolves to the graft
# boundary, so no epoch is derived and nothing is excluded: it errs toward reporting. The window is every
# commit STRICTLY after the epoch (the day-one `init` commit adds the hook file itself and is unprefixed),
# else the last ROLE_SCAN_N, and a commit in it stays a finding until it is ACKNOWLEDGED in
# progress/drift-acknowledged.tsv by scripts/drift-ack.sh (listed by the arm, not counted). Later commits
# do not forgive it, and nothing short of that record does.
CB_RULE_EPOCH=""; CB_RULE_SHALLOW=""; role_why=""; CB_RULE_INSCOPE=""; CB_RULE_PRE=0
CB_RULE_LOG_ARGS=(-n "$ROLE_SCAN_N" "$CB_RULE_REV")
CB_ACK_ROWS=""
if [ -z "$CB_DW_ERR" ]; then
  kit_drift_window "$REPO_ROOT" "$CB_RULE_REV" "$ROLE_SCAN_N"
  CB_RULE_EPOCH="$KIT_DW_EPOCH"; CB_RULE_SHALLOW="$KIT_DW_SHALLOW"; CB_RULE_INSCOPE="$KIT_DW_INSCOPE"
  CB_RULE_PRE="$KIT_DW_PRE"; CB_RULE_LOG_ARGS=("${KIT_DW_LOG_ARGS[@]}")
  CB_ACK_ROWS="$(kit_drift_ack_read "$REPO_ROOT" "$CB_RULE_REV")"
fi
# cb_ack_note <arm> <sha>… — when an acknowledged row names one of the shas, prints the row's line (the
# commit is listed, not counted) and succeeds.
cb_ack_note() {
  local arm="$1" row; shift
  [ -z "$CB_DW_ERR" ] || return 1   # return-class: predicate
  row="$(kit_drift_ack_find "$CB_ACK_ROWS" "$@")"
  [ -n "$row" ] || return 1   # return-class: predicate
  kit_drift_ack_line "$arm" "$row"
}
# One renderer for the scope lines, used by every history arm.
cb_rule_scope_lines() {
  if [ -n "$CB_RULE_EPOCH" ]; then
    echo "    scope: every commit after ${CB_RULE_EPOCH:0:9}, which ADDED scripts/githooks/commit-msg — $CB_RULE_PRE earlier commit(s) not read, as predating the rule"
    echo "      a commit that cannot be rewritten is acknowledged, then listed and not counted: ./scripts/drift-ack.sh <sha> --role <Role> --reason \"<why>\""
  elif [ -n "$CB_RULE_SHALLOW" ]; then
    echo "    scope: ALL of the last $ROLE_SCAN_N — THIS IS A SHALLOW CLONE, so the rule's start cannot be derived and nothing was excluded; run the report on a full clone to narrow it"
  else
    echo "    scope: ALL of the last $ROLE_SCAN_N — no commit in $CB_RULE_REV adds scripts/githooks/commit-msg, so nothing was excluded; a commit older than your adoption of the kit is reported below as drift and is not"
  fi
}

# cb_revert_matches <sha> — true when <sha>'s own diff is the reverse of the commit its body names
# ("This reverts commit <sha>."), compared by patch-id so moved line numbers do not matter.
cb_revert_matches() {
  local sha="$1" named empty a b
  named="$(git -C "$REPO_ROOT" log -1 --format=%B "$sha" 2>/dev/null | sed -n 's/^This reverts commit \([0-9a-f]\{7,40\}\).*/\1/p' | sed -n '1p')"
  [ -n "$named" ] || return 1
  git -C "$REPO_ROOT" rev-parse --verify --quiet "$sha^1" >/dev/null 2>&1 || return 1
  git -C "$REPO_ROOT" rev-parse --verify --quiet "$named^{commit}" >/dev/null 2>&1 || return 1
  empty="$(git -C "$REPO_ROOT" hash-object -t tree /dev/null)"
  a="$(git -C "$REPO_ROOT" diff "$sha^1" "$sha" 2>/dev/null | git -C "$REPO_ROOT" patch-id --stable | cut -d' ' -f1)"
  if git -C "$REPO_ROOT" rev-parse --verify --quiet "$named^1" >/dev/null 2>&1; then
    b="$(git -C "$REPO_ROOT" diff "$named" "$named^1" 2>/dev/null | git -C "$REPO_ROOT" patch-id --stable | cut -d' ' -f1)"
  else
    b="$(git -C "$REPO_ROOT" diff "$named" "$empty" 2>/dev/null | git -C "$REPO_ROOT" patch-id --stable | cut -d' ' -f1)"
  fi
  [ -n "$a" ] && [ "$a" = "$b" ]
}
# cb_fixup_matches <sha> <subject> — true when the subject's `fixup! `/`squash! `/`amend! ` chain
# names an EARLIER commit by its subject and <sha> touches only files that commit touched.
cb_fixup_matches() {
  local sha="$1" tsubj="$2" cand cfiles ffiles f
  while :; do
    case "$tsubj" in
      "fixup! "*) tsubj="${tsubj#fixup! }" ;;
      "squash! "*) tsubj="${tsubj#squash! }" ;;
      "amend! "*) tsubj="${tsubj#amend! }" ;;
      *) break ;;
    esac
  done
  [ -n "$tsubj" ] || return 1
  git -C "$REPO_ROOT" rev-parse --verify --quiet "$sha^1" >/dev/null 2>&1 || return 1
  cand="$(git -C "$REPO_ROOT" log --no-color --format='%H|%s' --fixed-strings --grep="$tsubj" "$sha^1" 2>/dev/null \
            | awk -F'|' -v t="$tsubj" '{ s=$0; sub(/^[^|]*\|/, "", s); if (s == t) { print $1; exit } }')"
  [ -n "$cand" ] || return 1
  cfiles="$(git -C "$REPO_ROOT" diff-tree --no-commit-id --name-only -r --root "$cand" 2>/dev/null)"
  ffiles="$(git -C "$REPO_ROOT" diff-tree --no-commit-id --name-only -r "$sha" 2>/dev/null)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    printf '%s\n' "$cfiles" | grep -xF -- "$f" >/dev/null || return 1
  done <<< "$ffiles"
  return 0
}

command -v kit_subject_exemption >/dev/null 2>&1 || role_src="$role_src; scripts/lib/attrib-trailer.sh did not load, so no git-generated subject is exempt"
echo "[e] [Role]-prefix scan (commits of $CB_RULE_REV since the rule began, squash-aware) — prefixes $role_src:"
role_hits=0
role_scanned=0
role_exempt=0
role_acked=0
role_seen=" "   # a merge is judged by parent 2, which the walk also reaches: a commit is reported once
if [ -n "$CB_DW_ERR" ]; then
  echo "    ⚠ $CB_DW_ERR, so the window and the acknowledgements could not be read — this deciding arm did not run to a verdict"
  echo "      Next: restore scripts/lib/drift-window.sh from the kit release you run (./scripts/kit-upgrade.sh), then re-run ./scripts/check-board.sh."
  drift=1
fi
if git -C "$REPO_ROOT" rev-parse --verify --quiet "$CB_RULE_REV" >/dev/null 2>&1; then
  while IFS='|' read -r sha parents subj; do
    [ -z "$sha" ] && continue
    # shellcheck disable=SC2086
    set -- $parents                       # word-split the space-separated parent list
    if [ "$#" -ge 2 ]; then
      target="$2"                         # merge commit → parent 2 carries the squashed [Role] subject
      subj=""
    else
      target="$sha"                       # non-merge → its own subject
    fi
    # Out of scope is skipped, not scanned: a side-branch commit the epoch's range reaches but
    # that is not a descendant of it. Tested on $sha (the walked commit), not $target: a merge's
    # parent 2 lives on a side branch.
    if [ -n "$CB_RULE_EPOCH" ]; then
      case $'\n'"$CB_RULE_INSCOPE"$'\n' in *$'\n'"$sha"$'\n'*) ;; *) continue ;; esac
    fi
    [ -n "$subj" ] || subj="$(git -C "$REPO_ROOT" log -1 --format=%s "$target" 2>/dev/null || true)"
    role_scanned=$((role_scanned+1))
    case "$role_seen" in *" $target "*) role_scanned=$((role_scanned-1)); continue ;; esac
    if [ -z "$subj" ]; then
      role_seen="$role_seen$target "
      if cb_ack_note e "$target" "$sha"; then role_acked=$((role_acked+1)); continue; fi
      echo "    ⚠ ${target:0:9} has no subject, so it declares no [Role]"
      role_hits=$((role_hits+1)); drift=1
      continue
    fi
    # The subjects git and the host write come from the one function the commit hook calls; the class says what else to
    # check. With the library unread nothing is exempt, and the arm's heading says so.
    case "$(kit_subject_exemption "$subj" 2>/dev/null || true)" in
      merge) role_exempt=$((role_exempt+1)); continue ;;
      revert)
        # Exempt only when the diff undoes the commit the body names; the subject alone proves nothing.
        if cb_revert_matches "$target"; then role_exempt=$((role_exempt+1)); continue; fi
        role_why=" (a Revert whose diff does not undo a commit it names)" ;;
      fixup)
        # Exempt only when it names an earlier commit and touches nothing that commit did not.
        if cb_fixup_matches "$target" "$subj"; then role_exempt=$((role_exempt+1)); continue; fi
        role_why=" (a fixup!/squash!/amend! whose target is missing or whose diff leaves the target's files)" ;;
    esac
    if ! printf '%s' "$subj" | grep -qE "^\[(${ROLE_PREFIXES})\] "; then
      role_seen="$role_seen$target "
      if cb_ack_note e "$target" "$sha"; then
        role_acked=$((role_acked+1))
      else
        echo "    ⚠ ${target:0:9} subject lacks a [Role] prefix: $subj${role_why:-}"
        role_hits=$((role_hits+1)); drift=1
      fi
    fi
    role_why=""
  done < <(git -C "$REPO_ROOT" log --no-color --format='%H|%P|%s' "${CB_RULE_LOG_ARGS[@]}" 2>/dev/null)
else
  # No history is a SKIP, never a ✓ over zero subjects.
  echo "    – $CB_RULE_REV does not resolve — no history to scan  (skipped)"
  role_scanned=-1
fi
# The scope lines print on the clearing branch too (doctrine/instruments.md § A.4).
if [ "$role_scanned" -ge 0 ]; then
  cb_rule_scope_lines
fi
if [ "$role_scanned" -eq 0 ]; then
  echo "    – $CB_RULE_REV resolved but yielded no inspectable subject  (skipped)"
elif [ "$role_scanned" -gt 0 ] && [ "$role_hits" -eq 0 ]; then
  # TWO POPULATIONS, printed apart: role_scanned includes every exempted subject (git's own
  # merge/revert/squash/autosquash shapes), which were never held to the rule — "all N carry"
  # over a count that INCLUDES them is a sentence that claims more than this arm checked.
  role_ack_say=""
  [ "$role_acked" -eq 0 ] || role_ack_say="; $role_acked acknowledged in progress/drift-acknowledged.tsv, listed above"
  echo "    ✓ $((role_scanned - role_exempt - role_acked)) subject(s) carry a [Role] prefix; $role_exempt exempt (merge/revert/squash/autosquash) not held to it$role_ack_say"
fi

# ---------------------------------------------------------------------------
# [e2] THE ACKNOWLEDGEMENT RECORD (progress/drift-acknowledged.tsv) is written only by scripts/drift-ack.sh.
#      It is what lets [e] and [h] stop counting a commit nobody can rewrite, so a hand edit of it is a
#      finding of its own: every commit of the window that touched the file must be one drift-ack.sh made
#      (lib/drift-window.sh's kit_drift_ack_edits states the shape: the subject, the one file, the one
#      appended row). Decided from history, never from trust. A commit an acknowledged row names is listed,
#      not counted, as in [e]; so the finding has the same way out. A deciding arm: a silent hand edit is
#      the thing a record like this exists to refuse.
# ---------------------------------------------------------------------------
echo
echo "[e2] drift-acknowledged.tsv is written only by drift-ack.sh (commits of $CB_RULE_REV since the rule began):"
if [ -n "$CB_DW_ERR" ]; then
  echo "    ⚠ $CB_DW_ERR — this deciding arm did not run to a verdict"
  drift=1
elif ! git -C "$REPO_ROOT" rev-parse --verify --quiet "$CB_RULE_REV" >/dev/null 2>&1; then
  echo "    – $CB_RULE_REV does not resolve — no history to scan  (skipped)"
else
  e2_hits=0; e2_acked=0; e2_n=0
  while IFS=$'\t' read -r e2_sha e2_why; do
    [ -n "$e2_sha" ] || continue
    e2_n=$((e2_n+1))
    if cb_ack_note e2 "$e2_sha"; then e2_acked=$((e2_acked+1)); continue; fi
    echo "    ⚠ ${e2_sha:0:9} touched progress/drift-acknowledged.tsv without being a drift-ack.sh commit: $e2_why"
    e2_hits=$((e2_hits+1)); drift=1
  done < <(kit_drift_ack_edits "$REPO_ROOT" "$CB_RULE_REV" "$ROLE_PREFIXES")
  if [ "$e2_hits" -gt 0 ]; then
    echo "      Next: a commit that edited the record by hand stays recorded: acknowledge it with ./scripts/drift-ack.sh <sha> --role <Role> --reason \"<why>\", or stop editing the file by hand."
  else
    e2_rows="$(printf '%s' "$CB_ACK_ROWS" | awk 'END { print NR }')"
    echo "    ✓ no commit of the window edited the record by hand ($e2_rows acknowledged row(s) at $CB_RULE_REV; $e2_acked hand edit(s) acknowledged)"
  fi
fi

# ---------------------------------------------------------------------------
# (f) UNPUBLISHED WORK, in both homes the process writes to, each named separately:
#     [f1] the main checkout's LOCAL trunk ref, where every metadata commit lands, and
#     [f2] the board mover's .kanban-wt, whose commits the next board op publishes when an op recorded them, and only the seat that saw
#     them fail otherwise (lib/kanban-worktree.sh's witness rule). LOCAL BY DESIGN: the question is what never reached the
#     trunk, which the trunk cannot answer. kwt_sync already refuses to reset over an unpushed
#     commit; this arm surfaces one at session close.
#     Span: commits reachable from a ref. An orphaned commit (reachable from no ref) is outside
#     it and needs the reflog; the arm says so at its foot.
#     The main worktree is found through --git-common-dir, so the arm is correct from a linked
#     worktree. It skips, never warns, when .kanban-wt or the remote ref is absent. A .kanban-wt git does not know (the project
#     folder was renamed or moved), or a registered one whose folder is gone over an unpublished commit, was not read: a ⚠, and `drift`.
#     It never fetches: <remote>/<trunk> is read as last fetched, so a push the remote accepted after that (a client
#     killed before it wrote the tracking ref) still counts as ahead. [f2] says "as of the last fetch" and its Next
#     gives the fetch and the re-run; it cannot know the remote's tip offline, and a report does no network read.
# ---------------------------------------------------------------------------
echo
# The main worktree's root: the parent of the COMMON git dir, which is identical from
# every linked worktree. Falls back to $REPO_ROOT when git cannot say.
cb_common="$(git -C "$REPO_ROOT" rev-parse --git-common-dir 2>/dev/null || true)"
case "$cb_common" in
  "") kwt_main="$REPO_ROOT" ;;
  /*) kwt_main="$(cd "$cb_common/.." 2>/dev/null && pwd || echo "$REPO_ROOT")" ;;
  *)  kwt_main="$(cd "$REPO_ROOT/$cb_common/.." 2>/dev/null && pwd || echo "$REPO_ROOT")" ;;
esac
kwt_dir="$kwt_main/.kanban-wt"
remote="$CB_REMOTE"
def="$CB_TRUNK"
# The board worktree, as [f2] and [f5] both read it: `ok`, `none`, or `unlinked` (its folder is there and git does not list it, or git lists it at a
# folder that is gone, holding a commit no ref holds: lib/kanban-worktree.sh's kwt__lost_commit). `git -C` alone cannot tell: in a folder with no .git it answers for the main checkout.
kwt_state=none; kwt_unread=""
kwt_porc="$(git -C "$kwt_main" worktree list --porcelain 2>/dev/null || true)"
if [ -e "$kwt_dir" ]; then
  if [ "$(git -C "$kwt_dir" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$kwt_dir" 2>/dev/null && pwd -P)" ]; then kwt_state=ok
  else kwt_state=unlinked; kwt_unread="$kwt_dir is there and git does not know it as a worktree"; fi
fi
if [ "$kwt_state" != ok ]; then
  while read -r kwt_h kwt_p; do
    [ -n "$kwt_h" ] && [ -z "$(git -C "$kwt_main" for-each-ref --count=1 --contains "$kwt_h" 2>/dev/null)" ] || continue
    kwt_state=unlinked
    kwt_unread="${kwt_unread:+$kwt_unread; }git has it registered at $kwt_p, a folder that is gone, holding ${kwt_h:0:9}, a commit no branch or remote holds"
  done <<< "$(printf '%s\n' "$kwt_porc" | awk '/^worktree /{ w = substr($0, 10); h = "" } /^HEAD /{ h = $2 } /^prunable/ && h != "" && w ~ /\/\.kanban-wt$/ { print h, w }')"
fi
# cb_arm_reads_path <path> <question-channel prefix> — a path an arm below would read if it were committed: the board, requirements, PROJECT.md,
# a declared register, the question channel. [f0] and [f6] both ask it, so what counts as "where an arm reads" is stated once.
cb_arm_reads_path() {
  local p="$1" chan="$2" rp m s
  case "$p" in requirements/*|progress/*|PROJECT.md) return 0 ;; esac
  [ -z "$chan" ] || case "$p" in "$chan"*) return 0 ;; esac
  while IFS='|' read -r rp m s; do
    [ -z "$rp" ] || [ "$p" != "$rp" ] || return 0
  done <<CB_REGS
$REGISTERS
CB_REGS
  return 1
}
# cb_status_rows <dir> <untracked-files mode> — one "<XY><TAB><path>" row per changed path. -z, so a path git would quote is never split; a rename or
# copy carries its old path as the next record, which is skipped.
cb_status_rows() {
  git -C "$1" status --porcelain -z --untracked-files="$2" 2>/dev/null | tr '\0' '\n' \
    | LC_ALL=C awk '{ if (skip) { skip = 0; next } print substr($0, 1, 2) "\t" substr($0, 4); if (substr($0, 1, 2) ~ /[RC]/) skip = 1 }' || true
}
# ── [f0] THE MAIN CHECKOUT'S WORKING TREE ────────────────────────────────────
# BEGIN [f0]
# Its own header: [f]'s other one decides, and a ⚠ under it would read as a finding that moved the verdict.
# The arms read <remote>/<trunk> and [f1] compares refs, so an uncommitted or untracked path in the main
# checkout is read by none of them. Printed every run so a clean tree is a visible fact; a ⚠ only where a
# path sits in a place an arm reads (the board, requirements, PROJECT.md, a declared register, the question
# channel). Reports only: it never sets `drift`.
echo "[f] The main checkout's uncommitted and untracked paths (reports only — never changes the verdict below):"
# -z: git quotes a path with a space or a non-ASCII byte in the line form; the record form never does. A rename or copy carries its old path as the next record.
f0_porc="$(git -C "$kwt_main" status --porcelain -z --untracked-files=all 2>/dev/null | tr '\0' '\n' | LC_ALL=C awk '{ if (skip) { skip = 0; next } print substr($0, 4); if (substr($0, 1, 2) ~ /[RC]/) skip = 1 }' || true)"
if [ -z "$f0_porc" ]; then
  echo "      [f0] main checkout working tree (reports only): clean ✓ — no change here that an arm below does not see"
else
  f0_chan="$(cb_channel)"
  f0_n=0; f0_hot=0; f0_list=""; f0_hot_list=""
  while IFS= read -r f0_p; do
    [ -n "$f0_p" ] || continue
    f0_n=$((f0_n + 1))
    f0_is=""
    ! cb_arm_reads_path "$f0_p" "$f0_chan" || f0_is=1
    if [ -n "$f0_is" ]; then f0_hot=$((f0_hot + 1)); [ "$f0_hot" -gt 3 ] || f0_hot_list="${f0_hot_list:+$f0_hot_list, }$f0_p"; fi
    [ "$f0_n" -gt 3 ] || f0_list="${f0_list:+$f0_list, }$f0_p"
  done <<F0_PATHS
$f0_porc
F0_PATHS
  if [ "$CB_SRC_KIND" != "ref" ]; then
    echo "      [f0] main checkout working tree (reports only): $f0_n modified/untracked path(s) — the arms below read this working tree (no $remote/${def:-<unresolved trunk>} ref), so these are read: $f0_list$([ "$f0_n" -le 3 ] || echo " (+$((f0_n - 3)) more)")"
  elif [ "$f0_hot" -gt 0 ]; then
    echo "      [f0] main checkout working tree (reports only): $f0_n modified/untracked path(s), NOT read by any arm below  ⚠ $f0_hot sit where an arm would read them: $f0_hot_list$([ "$f0_hot" -le 3 ] || echo " (+$((f0_hot - 3)) more)")"
  else
    echo "      [f0] main checkout working tree (reports only): $f0_n modified/untracked path(s), NOT read by any arm below: $f0_list$([ "$f0_n" -le 3 ] || echo " (+$((f0_n - 3)) more)")"
  fi
fi
echo
# END [f0]
echo "[f] Unpublished work in the homes this process writes to — TWO homes, each named:"
if [ "$kwt_main" != "$REPO_ROOT" ]; then
  echo "      (this run is inside a linked worktree; both homes are resolved against the main checkout $kwt_main)"
fi
if [ -z "$def" ]; then
  echo "      the trunk is UNCONFIRMED ($remote/HEAD and init.defaultBranch are both unset, and the kit's last-resort constant was unreadable)"
  # kit-route: git remote set-head => the operator's act, named so on this line
  echo "      Settle it (the operator's act: file it through ./scripts/ask.sh and carry on): git remote set-head $remote <your-trunk>"
fi

# ── [f1] THE MAIN CHECKOUT'S TRUNK REF ───────────────────────────────────────
# The operand is the local trunk BRANCH, not HEAD: a leg legitimately holds the main checkout on a
# feature branch, and HEAD-vs-trunk would redden every normal run. HEAD is reported beside it.
f_main_ref="refs/heads/${def:-}"
if [ -z "$def" ]; then
  echo "      [f1] main checkout: trunk unresolved, so there is no ref to compare  (skipped) — inspected: $kwt_main"
elif ! git -C "$kwt_main" rev-parse --verify --quiet "$f_main_ref" >/dev/null 2>&1; then
  echo "      [f1] main checkout: no local '$def' branch exists yet  (skipped) — inspected: $kwt_main"
elif ! git -C "$kwt_main" rev-parse --verify --quiet "refs/remotes/$remote/$def" >/dev/null 2>&1; then  # card-read-exempt: the trunk, not a card branch
  echo "      [f1] main checkout: $remote/$def unavailable (never pushed? offline?)  (skipped) — inspected: $kwt_main"
else
  f_head="$(cb_head_label "$kwt_main")"
  f_ahead="$(git -C "$kwt_main" rev-list --count "$remote/$def..$f_main_ref" 2>/dev/null || echo 0)"
  f_behind="$(git -C "$kwt_main" rev-list --count "$f_main_ref..$remote/$def" 2>/dev/null || echo 0)"
  if [ "${f_ahead:-0}" -gt 0 ]; then
    echo "      [f1] main checkout: '$def' is $f_ahead commit(s) AHEAD of $remote/$def  ⚠ UNPUBLISHED — everything the process records as metadata lands here, so this is rulings/PRDs/board edits nobody else can see"
    # kit-route: git push $remote $def => the operator's act, named so on this line
    echo "           Fix: if you made them, pushing them is the operator's act (file the ask and carry on) — git push $remote $def (checked out here: $f_head); otherwise publish none and ask — ./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\""
    drift=1
  else
    echo "      [f1] main checkout: '$def' is 0 ahead / $f_behind behind $remote/$def  ✓ — read from: $f_main_ref in $kwt_main (checked out here: $f_head)"
    # "Behind" is reported, never refused: this arm does not fetch, so its view of the remote may
    # be stale. release.sh gate (a) fetches first, and does refuse. Do not make this one refuse.
    [ "${f_behind:-0}" -gt 0 ] && echo "           ($f_behind behind is a STALE VIEW, not lost work — pull when convenient. NOTE: release.sh gate (a) DOES refuse a cut from here; it fetches first, this arm does not.)"
  fi
fi

# ── [f2] THE BOARD MOVER'S PUBLICATION PATH. ─────────────────────────────────
if [ "$kwt_state" = ok ]; then
  if [ -n "$def" ] && git -C "$kwt_dir" rev-parse --verify --quiet "$remote/$def" >/dev/null 2>&1; then
    ahead="$(git -C "$kwt_dir" rev-list --count "$remote/$def..HEAD" 2>/dev/null || echo 0)"
    if [ "${ahead:-0}" -gt 0 ]; then
      echo "      [f2] .kanban-wt: HEAD is $ahead commit(s) AHEAD of $remote/$def as of the last fetch  ⚠ a board change (a move, a record, a landing's squash) committed and not on $remote/$def as this checkout last saw it — read from: WORKING TREE at $kwt_dir"
      echo "           Next: nothing by hand for a commit a board op made: the next board op publishes it as it was made, or refuses and says what it needs. This arm does not fetch, so a push the remote accepted after the last fetch (one whose client was killed before it recorded it, too) is not seen here: git fetch $remote $def, then re-run. If a board op refuses over them, or no op made them, read them (git log $remote/$def..$(git -C "$kwt_dir" rev-parse HEAD)). Publishing, discarding and replaying them are the operator's act: file it through ./scripts/ask.sh and carry on. The operator's criterion for publishing: an op of yours failed and named every one of them, so name that op in the ask, with the commands it printed; if you saw none fail, ask that none be published or discarded (./scripts/ask.sh --role <role> \"<question>\" --default \"leave them and stop\")."
      drift=1
    else
      echo "      [f2] .kanban-wt: 0 commit(s) ahead of $remote/$def  ✓ — read from: WORKING TREE at $kwt_dir"
    fi
  else
    echo "      [f2] .kanban-wt: $remote/${def:-<unresolved trunk>} unavailable (offline?)  (skipped) — inspected: $kwt_dir"
  fi
elif [ "$kwt_state" = unlinked ]; then
  echo "      [f2] .kanban-wt: ⚠ THIS CHECK DID NOT RUN — $kwt_unread (a renamed, moved or deleted folder), so no commit of it was compared with $remote/$def and the verdict below is not clean"
  echo "           Next: run no git worktree prune, which drops the commits it holds. The next board op links a renamed project's board worktree again and publishes what an op left there, or refuses (kanban-wt-unregistered) and says how to keep it."
  drift=1
else
  echo "      [f2] .kanban-wt: no registered worktree at $kwt_dir  (skipped)"
fi
echo "      (span, both homes: commits REACHABLE FROM A REF. A commit reachable from no ref at all — an orphaned sibling — is outside this measurement and would need the reflog.)"

# ── [f3] A REMOTE BRANCH LEFT BEHIND BY A CARD THAT HAS LANDED ───────────────
# Printed under its OWN `[f]` header carrying "reports only": the drift-report contract's machine
# reading drops an advisory section by that header, and [f]'s own header decides.
# A card's branch is `<kind>/<ID>-<slug>`; the landing deletes it, so one still on the remote
# after its card reached done/ or qa_complete/ is a re-cut or an aborted landing's leftover. Read
# from the remote-tracking refs as last fetched (no fetch), against the cards in THIS source's
# done/ and qa_complete/. A branch for a card still open or blocked is correctly left alone, and a closed `type: spike`
# card's is kept on purpose (process/MANUAL.md § The default path is lite), so it is counted apart, never as a leftover.
f3_ids=""; f3_spikes=""; f3_ran=1
command -v kit_card_id_of_path >/dev/null 2>&1 || f3_ran=""
for f3_col in done qa_complete; do
  [ -d "$CB_TREE/progress/$f3_col" ] || continue
  for f3_f in "$CB_TREE/progress/$f3_col"/*.md; do
    [ -f "$f3_f" ] || continue
    f3_id="$(kit_card_id_of_path "$f3_f" 2>/dev/null || true)"
    [ -n "$f3_id" ] && f3_ids="$f3_ids $f3_id "
    [ -n "$f3_id" ] && [ "$(kit_card_field "$f3_f" type 2>/dev/null | tr -d "\"'")" = spike ] && f3_spikes="$f3_spikes $f3_id "
  done
done
echo
echo "[f] remote branches and worktrees left by a landed card (reports only — never changes the verdict below):"
f3_refs="$(git -C "$REPO_ROOT" for-each-ref --format='%(refname:short)' "refs/remotes/$remote/" 2>/dev/null || true)"  # card-read-exempt: lists every remote branch to name leftovers; resolves none
if [ -z "$f3_ran" ]; then
  echo "      [f3] remote branches: THIS CHECK DID NOT RUN — scripts/lib/card-field.sh is missing or did not load  (skipped) — $(cb_src)"
elif [ -z "$f3_refs" ]; then
  echo "      [f3] remote branches: no $remote/* ref in this checkout  (skipped) — inspected: refs/remotes/$remote/ (as last fetched)"
else
  f3_n=0; f3_card=0; f3_stale=""; f3_kept=""
  while IFS= read -r f3_r; do
    f3_b="${f3_r#"$remote"/}"
    [ "$f3_b" = "HEAD" ] || [ "$f3_b" = "$remote" ] && continue
    f3_n=$((f3_n+1))
    f3_seg="${f3_b##*/}"
    f3_id="$(printf '%s\n' "$f3_seg" | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+)(-.*)?$/\1/p')"
    [ -n "$f3_id" ] || continue
    f3_card=$((f3_card+1))
    case "$f3_spikes" in *" $f3_id "*) f3_kept="$f3_kept $f3_b"; continue ;; esac
    case "$f3_ids" in *" $f3_id "*) f3_stale="${f3_stale}${f3_stale:+, }$f3_b" ;; esac
  done <<< "$f3_refs"
  [ -z "$f3_kept" ] || f3_kept="; kept, a closed spike's record:$f3_kept"
  f3_none="none for a card in done/ or qa_complete/"; [ -z "$f3_kept" ] || f3_none="none left over"
  if [ -n "$f3_stale" ]; then
    # kit-route: git push $remote --delete => the profile names this delete push as the operator's act
    echo "      [f3] remote branches: $f3_n read, $f3_card named for a card; these name a card already in done/ or qa_complete/  ⚠ $f3_stale — a leftover of a re-cut or an aborted landing, or a branch another clone has deleted since. Run git fetch --prune $remote first; then delete one that is still named, if nothing needs it (the operator's act: the unattended profile denies a delete push): git push $remote --delete <branch>$f3_kept — inspected: refs/remotes/$remote/ as last fetched; cards: $(cb_src)"
  else
    echo "      [f3] remote branches: $f3_n read, $f3_card named for a card, $f3_none  ✓$f3_kept — inspected: refs/remotes/$remote/ as last fetched; cards: $(cb_src)"
  fi
fi

# ── [f4] A LINKED WORKTREE LEFT BEHIND BY A CARD THAT HAS LANDED ─────────────
# Under the same `[f]` header, so the same "reports only" reading holds. The landing keeps a branch that a
# worktree holds ("NOT deleted — it is checked out in a worktree") and removes no worktree, so a landed
# card's checkout stays until somebody removes it. This arm NAMES it and says whether it holds changes; it
# removes nothing, because `git worktree remove` deletes ignored files too (installed dependencies, an env
# file), and a landing that did it could lose work the repository does not hold. A worktree's card is read
# off its branch (`<kind>/<ID>-<slug>`), or off its directory's name when it is detached. The population is
# every linked worktree but the standing kanban worktree. Cards: the same done/ and qa_complete/ ids as [f3].
if [ -z "$f3_ran" ]; then
  echo "      [f4] worktrees: THIS CHECK DID NOT RUN — scripts/lib/card-field.sh is missing or did not load  (skipped) — $(cb_src)"
else
  f4_porc="$(git -C "$REPO_ROOT" worktree list --porcelain 2>/dev/null || true)"  # card-read-exempt: lists the linked worktrees to name leftovers; resolves no card
  if [ -z "$f4_porc" ]; then
    echo "      [f4] worktrees: no worktree list from $REPO_ROOT  (skipped) — inspected: git worktree list"
  else
    f4_n=0; f4_card=0; f4_stale=""; f4_blk=0
    f4_path=""; f4_br=""; f4_locked=""
    while IFS= read -r f4_l || [ -n "$f4_l" ]; do
      case "$f4_l" in
        "worktree "*) f4_path="${f4_l#worktree }"; f4_br=""; f4_locked=""; continue ;;
        "branch "*)   f4_br="${f4_l#branch refs/heads/}"; continue ;;
        "locked"*)    f4_locked=" locked"; continue ;;
        "") ;;
        *) continue ;;
      esac
      [ -n "$f4_path" ] || continue
      f4_blk=$((f4_blk+1))
      if [ "$f4_blk" -eq 1 ]; then f4_path=""; continue; fi   # the main checkout
      case "$f4_path" in */.kanban-wt) f4_path=""; continue ;; esac
      f4_n=$((f4_n+1))
      f4_seg="${f4_br:+${f4_br##*/}}"; [ -n "$f4_seg" ] || f4_seg="${f4_path##*/}"
      f4_id="$(printf '%s\n' "$f4_seg" | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+)(-.*)?$/\1/p')"
      if [ -n "$f4_id" ]; then
        f4_card=$((f4_card+1))
        case "$f3_ids" in
          *" $f4_id "*)
            if [ -d "$f4_path" ]; then
              f4_dirty="$(git -C "$f4_path" status --porcelain 2>/dev/null | awk 'END { print NR }')"
              if [ "${f4_dirty:-0}" -eq 0 ]; then f4_state="clean"; else f4_state="$f4_dirty path(s) with uncommitted or untracked changes"; fi
            else
              f4_state="directory missing, git worktree remove clears it"
            fi
            f4_stale="${f4_stale}${f4_stale:+, }$f4_path (${f4_br:-detached}; $f4_state${f4_locked:+;$f4_locked})" ;;
        esac
      fi
      f4_path=""
    done <<< "$f4_porc"$'\n'
    if [ -n "$f4_stale" ]; then
      # kit-route: git branch -D => the operator's act, named so on this line
      echo "      [f4] worktrees: $f4_n read, $f4_card named for a card; these name a card already in done/ or qa_complete/  ⚠ $f4_stale — the landing removes no worktree; when nothing in one is needed: git worktree remove <path> (it refuses one with changes, and deletes ignored files such as installed dependencies and any worktree under its .worktrees/, so look first), then, for a branch it held, git branch -D <branch> (the operator's act: file it through ./scripts/ask.sh and carry on) — inspected: git worktree list; cards: $(cb_src)"
    else
      echo "      [f4] worktrees: $f4_n read, $f4_card named for a card, none for a card in done/ or qa_complete/  ✓ — inspected: git worktree list; cards: $(cb_src)"
    fi
  fi
fi

# ── [f5] [f6] UNCOMMITTED WORK IN THE OTHER CHECKOUTS ────────────────────────
# BEGIN [f5]
# Reports only, under its own header, like [f0], but for one shape of [f5] (below). [f2] reads the board worktree's COMMITS, so a mover killed between its `git mv` and its commit
# left tracked changes there that nothing named until the next board op refused (kanban-sync-dirty); [f0] reads the main checkout only, so a
# question file or a Dev's edits in a linked worktree were read by no arm. A ⚠ only where the rule [f0] uses finds a path an arm would read
# (cb_arm_reads_path); every other worktree holding changes is named without one, because a live lane's own work in progress reads the same.
# A landed card's worktree is [f4]'s and is left to it. Nothing is changed, fetched or removed.
# THE SHAPE THAT SETS THE VERDICT: a tracked change outside progress/ while no running op holds the board lock, what a finish-pr.sh or a
# register-commit.sh cut short leaves. No other arm names it, and every board op refuses until it is cleared. A running landing has the
# same change staged for as long as its gate runs, so the lock's own rule (kwt__lock_abandoned) is asked, and the tree is read twice: an op
# that ended or began between two readings is not a finding. A library that does not load leaves the finding standing.
cb_kwt_op_running() {
  [ -d "$kwt_main/.kanban-wt.lock" ] || return 1   # return-class: predicate
  [ "$( . "$CB_LIB_DIR/kanban-worktree.sh" >/dev/null 2>&1 || { echo yes; exit 0; }; KWT_LOCK="$kwt_main/.kanban-wt.lock"; kwt__lock_abandoned )" != yes ]
}
f5_rows=""; f5_live=0; f5_cut=0
if [ "$kwt_state" = ok ]; then
  for _ in 1 2; do
    f5_rows="$(cb_status_rows "$kwt_dir" no)"
    [ -n "$f5_rows" ] || break
    if cb_kwt_op_running; then f5_live=1; break; fi
  done
  [ "$f5_live" -eq 1 ] || f5_cut="$(printf '%s\n' "$f5_rows" | awk -F'\t' '$2 != "" && $2 !~ /^progress\// { n = 1 } END { print n + 0 }')"
fi
f5_hdr="[f] Uncommitted work in the board worktree and in the linked worktrees (reports only — never changes the verdict below):"
echo
if [ "$f5_cut" -eq 1 ]; then echo "[f] An uncommitted change outside progress/ in the board worktree, usually what a landing or a register-commit.sh cut short left:"; f5_ro=""; else echo "$f5_hdr"; f5_ro=" (reports only)"; fi
if [ "$kwt_state" = ok ]; then
  if [ -z "$f5_rows" ]; then
    echo "      [f5] .kanban-wt working tree (reports only): no tracked path uncommitted  ✓ — read from: WORKING TREE at $kwt_dir"
  else
    f5_n="$(printf '%s\n' "$f5_rows" | awk 'END { print NR }')"
    f5_list="$(printf '%s\n' "$f5_rows" | cut -f2 | sed -n '1,3p' | paste -sd, - | sed 's/,/, /g')"
    f5_list="$f5_list$([ "$f5_n" -le 3 ] || echo " (+$((f5_n - 3)) more)")"
    if [ "$f5_live" -eq 1 ]; then
      echo "      [f5] .kanban-wt working tree (reports only): $f5_n tracked path(s) uncommitted: $f5_list — a board op is running (it holds $kwt_main/.kanban-wt.lock) and these are its own; run this again when it has ended — read from: WORKING TREE at $kwt_dir"
    else
      echo "      [f5] .kanban-wt working tree$f5_ro: $f5_n tracked path(s) uncommitted  ⚠ $f5_list — a board op was killed or failed mid-write; the next board op refuses with kanban-sync-dirty, and that refusal's Next: says what to do with them (a path outside progress/ was left by a landing or a register-commit.sh cut short) — read from: WORKING TREE at $kwt_dir"
      if [ "$f5_cut" -eq 1 ]; then drift=1; echo; echo "$f5_hdr"; fi
    fi
  fi
elif [ "$kwt_state" = unlinked ]; then
  echo "      [f5] .kanban-wt working tree (reports only): ⚠ NOT READ — git does not know this folder as a worktree, or its folder is gone; [f2] above says which and what to do"
else
  echo "      [f5] .kanban-wt working tree: no registered worktree at $kwt_dir  (skipped)"
fi
f6_porc="$(git -C "$REPO_ROOT" worktree list --porcelain 2>/dev/null || true)"  # card-read-exempt: lists the linked worktrees to read their changes; resolves no card
if [ -z "$f6_porc" ]; then
  echo "      [f6] linked worktrees: no worktree list from $REPO_ROOT  (skipped) — inspected: git worktree list"
else
  f6_chan="$(cb_channel)"
  f6_n=0; f6_gone=""; f6_dirty=0; f6_hot=0; f6_list=""; f6_blk=0; f6_path=""; f6_br=""
  while IFS= read -r f6_l || [ -n "$f6_l" ]; do
    case "$f6_l" in
      "worktree "*) f6_path="${f6_l#worktree }"; f6_br=""; continue ;;
      "branch "*)   f6_br="${f6_l#branch refs/heads/}"; continue ;;
      "") ;;
      *) continue ;;
    esac
    [ -n "$f6_path" ] || continue
    f6_blk=$((f6_blk+1))
    if [ "$f6_blk" -eq 1 ]; then f6_path=""; continue; fi   # the main checkout is [f0]'s
    case "$f6_path" in */.kanban-wt) f6_path=""; continue ;; esac
    f6_n=$((f6_n+1))
    f6_seg="${f6_br:+${f6_br##*/}}"; [ -n "$f6_seg" ] || f6_seg="${f6_path##*/}"
    f6_id="$(printf '%s\n' "$f6_seg" | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+)(-.*)?$/\1/p')"
    if [ -n "$f6_id" ]; then case "${f3_ids:-}" in *" $f6_id "*) f6_path=""; continue ;; esac; fi   # a landed card's worktree: [f4]
    if [ ! -d "$f6_path" ]; then f6_n=$((f6_n-1)); f6_gone="${f6_gone}${f6_gone:+, }$f6_path"
    else
      f6_rows="$(cb_status_rows "$f6_path" all)"
      if [ -n "$f6_rows" ]; then
        f6_dirty=$((f6_dirty+1))
        f6_t="$(printf '%s\n' "$f6_rows" | awk -F'\t' '$1 != "??"' | awk 'END { print NR }')"
        f6_u="$(printf '%s\n' "$f6_rows" | awk -F'\t' '$1 == "??"' | awk 'END { print NR }')"
        f6_where=""
        while IFS=$'\t' read -r _f6_x f6_p; do
          [ -n "$f6_p" ] || continue
          if cb_arm_reads_path "$f6_p" "$f6_chan"; then f6_where="$f6_p"; f6_hot=$((f6_hot+1)); break; fi
        done <<F6_ROWS
$f6_rows
F6_ROWS
        [ "$f6_dirty" -gt 3 ] || f6_list="${f6_list}${f6_list:+, }$f6_path (${f6_br:-detached}; $f6_t tracked, $f6_u untracked${f6_where:+; where an arm reads: $f6_where})"
      fi
    fi
    f6_path=""
  done <<< "$f6_porc"$'\n'
  if [ "$f6_dirty" -eq 0 ]; then
    f6_ok="none holds uncommitted work  ✓"; [ -z "$f6_gone" ] || f6_ok="none of those holds uncommitted work"
    echo "      [f6] linked worktrees (reports only): $f6_n read, $f6_ok — inspected: git worktree list (a landed card's worktree is [f4]'s)"
  elif [ "$f6_hot" -gt 0 ]; then
    echo "      [f6] linked worktrees (reports only): $f6_n read, $f6_dirty hold uncommitted work  ⚠ $f6_list$([ "$f6_dirty" -le 3 ] || echo " (+$((f6_dirty - 3)) more)") — nothing in a worktree reaches the trunk until it is committed there; a metadata file (a question, a register): ./scripts/register-commit.sh --role <role> --message \"<what changed>\" <path>, run from that worktree"
  else
    echo "      [f6] linked worktrees (reports only): $f6_n read, $f6_dirty hold uncommitted work, none where an arm would read it: $f6_list$([ "$f6_dirty" -le 3 ] || echo " (+$((f6_dirty - 3)) more)") — a live lane's own work in progress reads the same"
  fi
  [ -z "$f6_gone" ] || echo "           ↳ NOT READ, no folder there: $f6_gone — moved with the project, it may hold uncommitted work:  git worktree repair <its path now>  (never in a copy whose original is still there: it takes the original's worktrees); deleted:  git worktree remove <that path>"
fi
# END [f5]

# ── [f7] A CARD THAT LANDED AND WAS NEVER MOVED OUT OF dev_complete/ ─────────
# A landing is two trunk commits: finish-pr.sh's squash, then the move to qa_complete/. Killed between them it leaves the squash on the
# trunk and the card in dev_complete/ (its branch still on the remote, or already deleted), which every arm above read as consistent: the
# only route was printed to a re-run of the script, and no successor re-ran it. This arm reads each card in dev_complete/ against
# <remote>/<trunk> AS LAST FETCHED (it never fetches), through the one squash search (lib/branch-rev.sh's kit_landed_squash): a squash
# commit of the card LATER than the card's last move into dev_complete/ (an earlier one belongs to a landing of a card since re-cut).
# IT SETS `drift`: the defect is a verdict that read clean on a landing that is not finished, so its header carries NO `reports only`
# token and its hit line is a ⚠ line. It prints the move that finishes the landing, with --squash: a squash on the trunk does not show that
# finish-pr.sh made it, so the move reads the verdict and the trunk gate. Where the card's branch is still on the remote it also prints the delete the
# landing never reached (the operator's act). A stale remote ref is the arm's
# one blind spot, so every line says when the remote ref was last read.
echo
echo "[f] A card that landed and is still in dev_complete/ (the trunk holds its squash commit; sets the verdict below):"
f7_ref="$remote/${def:-}"
f7_ran=1
command -v kit_landed_squash >/dev/null 2>&1 || f7_ran=""
command -v kit_card_id_of_path >/dev/null 2>&1 || f7_ran=""
if [ -z "$f7_ran" ]; then
  echo "      [f7] landed, not moved: ⚠ THIS CHECK DID NOT RUN — scripts/lib/branch-rev.sh or scripts/lib/card-field.sh is missing or did not load, so no card was read and the verdict below is not clean  (nothing was checked, which is not a pass)"
  drift=1
elif [ -z "$def" ] || ! git -C "$REPO_ROOT" rev-parse --verify --quiet "refs/remotes/$f7_ref" >/dev/null 2>&1; then  # card-read-exempt: the trunk, not a card branch
  echo "      [f7] landed, not moved: $remote/${def:-<unresolved trunk>} unavailable (never fetched? offline?)  (skipped) — inspected: refs/remotes/$remote/ as last fetched"
else
  # FETCH_HEAD is per worktree, and a board op fetches in .kanban-wt: the newer of the main checkout's and the board worktree's is when the remote ref was last read.
  # A fetch that fails empties the file and still stamps it: an empty one is a failed fetch, not a reading.
  f7_when="no fetch recorded in $kwt_main or $kwt_dir"; f7_best=0; f7_fail=0
  for f7_dir in "$kwt_main" "$kwt_dir"; do
    [ -d "$f7_dir" ] || continue
    f7_fh="$(git -C "$f7_dir" rev-parse --git-path FETCH_HEAD 2>/dev/null || true)"
    [ -n "$f7_fh" ] || continue
    case "$f7_fh" in /*) : ;; *) f7_fh="$f7_dir/$f7_fh" ;; esac
    [ -f "$f7_fh" ] || continue
    f7_m="$(stat -c %Y "$f7_fh" 2>/dev/null || stat -f %m "$f7_fh" 2>/dev/null || echo 0)"
    case "$f7_m" in ''|*[!0-9]*) f7_m=0 ;; esac
    if [ -s "$f7_fh" ]; then [ "$f7_m" -le "$f7_best" ] || f7_best="$f7_m"
    else [ "$f7_m" -le "$f7_fail" ] || f7_fail="$f7_m"; fi
  done
  if [ "$f7_fail" -gt 0 ] && [ "$f7_fail" -ge "$f7_best" ]; then
    f7_when="the last fetch, $(( ($(date +%s) - f7_fail) / 60 )) minute(s) ago, FAILED, so how old that reading is is not known"
  elif [ "$f7_best" -gt 0 ]; then
    f7_when="last fetched $(( ($(date +%s) - f7_best) / 60 )) minute(s) ago"
  fi
  f7_tip="$(git -C "$REPO_ROOT" log -1 --format='%h committed %cI' "refs/remotes/$f7_ref" 2>/dev/null || true)"
  f7_read="$f7_ref read as last fetched (tip $f7_tip; this checkout: $f7_when; the report never fetches, so a card landed since is not seen until it does)"
  f7_n=0; f7_hits=0
  # In a shallow clone, a card whose move into dev_complete/ is at or past the cut (the search finds it at a boundary commit) may have landed in
  # the history this clone lacks: it was not looked for, and is named.
  f7_cut=""; f7_sf="$(kit_shallow_file "$REPO_ROOT" 2>/dev/null || true)"; [ -s "$f7_sf" ] || f7_sf=""
  for f7_f in "$CB_TREE"/progress/dev_complete/*.md; do
    [ -f "$f7_f" ] || continue
    f7_id="$(kit_card_id_of_path "$f7_f" 2>/dev/null || true)"
    [ -n "$f7_id" ] || continue
    f7_n=$((f7_n+1))
    f7_hit="$(kit_landed_squash "$REPO_ROOT" "refs/remotes/$f7_ref" "$f7_id" "progress/dev_complete/$(basename "$f7_f")" 2>/dev/null || true)"
    if [ -z "$f7_hit" ]; then
      if [ -n "$f7_sf" ]; then
        f7_add="$(git -C "$REPO_ROOT" log -1 --no-renames --diff-filter=A --format=%H "refs/remotes/$f7_ref" -- ":(top)progress/dev_complete/$(basename "$f7_f")" 2>/dev/null || true)"
        [ -z "$f7_add" ] || ! grep -qxF -- "$f7_add" "$f7_sf" || f7_cut="${f7_cut:+$f7_cut, }$f7_id"
      fi
      continue
    fi
    f7_hits=$((f7_hits+1))
    f7_sha="${f7_hit%%$'\t'*}"; f7_subj="${f7_hit#*$'\t'}"
    f7_role="${f7_subj#\[}"; f7_role="${f7_role%%]*}"
    echo "      [f7] landed, not moved: $f7_id  ⚠ its squash commit ${f7_sha:0:9} ($f7_subj) is on $f7_ref and the card is still in dev_complete/ — a finish-pr.sh cut short after the squash, or a squash made by hand. Record the landing (the move reads the QA Verdict, AC drift, the trunk gate and the project's move checks, not who gave the verdict or on which code; run it from the main checkout):"
    echo "           ./scripts/move-issue.sh $f7_id qa_complete --role $f7_role --squash $f7_sha --note '<what the review found>'"
    # The branch is the one the squash subject names (finish-pr.sh --branch <other> lands a branch that is not the card's `branch:`).
    f7_br="${f7_subj##* (squash-merge }"; f7_br="${f7_br%)}"
    case "$f7_br" in ''|n/a|null) : ;; *)
      if git -C "$REPO_ROOT" rev-parse --verify --quiet "refs/remotes/$remote/$f7_br" >/dev/null 2>&1; then  # card-read-exempt: names the card's own branch to say it is left behind
        # kit-route: git push $remote --delete => the operator's act, named so on this line
        echo "           Its branch '$f7_br' is still on $remote as last fetched — the landing never reached the delete; once the move is made, and if it is still there, deleting it is the operator's act (file it through ./scripts/ask.sh and carry on): git push $remote --delete $f7_br"
      fi ;;
    esac
    drift=1
  done
  if [ -n "$f7_cut" ]; then
    echo "      [f7] landed, not moved: ⚠ THIS CHECK DID NOT RUN for $f7_cut — this clone is shallow and its history starts at or after the move into dev_complete/, so a squash commit there cannot be seen and the verdict below is not clean. Next: git fetch --unshallow $remote, then re-run — $f7_read"
    drift=1
  elif [ "$f7_hits" -eq 0 ]; then
    echo "      [f7] landed, not moved: $f7_n card(s) in dev_complete/ read, none with a squash commit on $f7_ref later than its move there  ✓ — $f7_read"
  else
    echo "           ($f7_n card(s) in dev_complete/ read, $f7_hits landed and not moved; $f7_read)"
  fi
fi

# ---------------------------------------------------------------------------
# (g) GRADUATION — has day one finished, and has the scaffolding been replaced?
#     Reads the trunk like the other trunk-property arms: its subjects are metadata-lane, and a
#     working-tree read could declare graduation on an unpushed edit and never re-ask.
#     It NEVER sets `drift`: the verdict line answers "is the board truthful?" and release.sh
#     gate (d) reads it; a tree one minute after kit-init has not graduated, and its board is
#     truthful. Making graduation block a release is a ruling for release.sh's own gate list.
#     It never goes silent: once satisfied it still prints one line naming what it read.
# ---------------------------------------------------------------------------
echo

# G_GRADUATION_COMPLETE: arm [p] below reuses THIS arm's own verdict rather than re-deriving
# "has day one closed" a second way. Set to 1 only in the COMPLETE branch; every other outcome
# (not-run, unmeasured, not-finished) leaves it 0, which [p] reads as "cannot say day one closed".
G_GRADUATION_COMPLETE=0

# The stamp receipt token, DERIVED from kit-init.sh (the fallback is the shipped literal).
g_stamp="$(sed -n "s/^STAMP_MARK='\(.*\)'/\1/p" "$CB_TREE/scripts/kit-init.sh" 2>/dev/null | head -1)"
[ -n "$g_stamp" ] || g_stamp='# Stamped by scripts/kit-init.sh'

# `reports only` below is a machine contract (contracts/drift-report.md § 4 item 5), read by
# kit-init's self-check. Change it here, there and in the contract together, or not at all.
echo "[g] Graduation — has day one finished?  (reports only; it never changes the verdict below —"
echo "      a repository one minute after kit-init has not graduated, and its board is truthful)"
# ENABLED WHEN THE REPOSITORY HAS LIVED, not only when kit-init ran: a project on SEED step 2
# branch B never runs kit-init. The signals come from scripts/lib/lived-probe.sh, shared with
# kit-init; a tree with no signal is not nagged.
# CAPTURE, THEN SLICE — never `kit_lived_signals … | head -1`: under pipefail, head's early close
# returns SIGPIPE as the status. The library emits the receipt first.
g_lived=""
if [ -z "$CB_LIVED_LIB_ERR" ]; then
  IFS='|' read -r -a g_cols <<< "$STATUS_FOLDERS"
  g_all="$(kit_lived_signals "$CB_TREE" "$g_stamp" ${g_cols[@]+"${g_cols[@]}"} 2>/dev/null || true)"
  g_rec="${g_all%%$'\n'*}"
  case "$g_rec" in
    stamp\|*)   g_lived="the initializer's stamp receipt in scripts/config.sh" ;;
    folder\|*)  g_f="${g_rec#folder|}"; g_lived="progress/${g_f%%|*}/ carries ${g_f##*|} issue file(s)" ;;
    log\|*)     g_lived="progress.md § Log holds ${g_rec#log|} line(s) of history" ;;
    archive\|*) g_lived="ARCHIVE.md indexes ${g_rec#archive|} archived line(s)" ;;
  esac
fi

if [ -n "$CB_LIVED_LIB_ERR" ]; then
  # A load failure is its own outcome, never the NOT-STARTED clearance below.
  echo "      THIS CHECK DID NOT RUN: $CB_LIVED_LIB_ERR — the already-lived probe this arm"
  echo "      shares with the initializer could not be loaded, so whether this repository has"
  echo "      STARTED was not measured. Nothing here is a statement that the tree is clean."
  echo "      Restore it:  git checkout -- scripts/lib/lived-probe.sh  (skipped)"
elif [ -z "$g_lived" ]; then
  # Not a pass, and worded so an unrun check cannot be read as a clean one.
  echo "      THIS CHECK DID NOT RUN: no sign this repository has started — no stamp receipt, no issue"
  echo "      files on the board, no history in progress.md § Log, nothing indexed in ARCHIVE.md."
  echo "      A fresh unpack is not nagged to finish. Nothing here is a statement that the tree is clean.  (skipped) — $(cb_src)"
else
  # Name the signal that enabled the check.
  echo "      (enabled by: $g_lived)"
  # A report line, never a finding: the hooks are the human's opt-in, so their absence changes no verdict.
  # The commit guard lives in scripts/githooks and runs only where core.hooksPath points at it; the
  # setting is per clone (.git/config is never committed), so a fresh clone has none until setup.sh runs.
  g_hp="$(git -C "$REPO_ROOT" config --get core.hooksPath 2>/dev/null || true)"
  case "$g_hp" in scripts/githooks|*/scripts/githooks) g_hp_ok=1 ;; *) g_hp_ok=0 ;; esac
  if ! command -v kit_aform_wired >/dev/null 2>&1; then
    echo "      hooks: not read — scripts/lib/agent-form.sh is missing. Restore it:  git checkout -- scripts/lib/agent-form.sh"
  elif g_odd="$(kit_aform_odd "$CB_TREE")" && [ -n "$g_odd" ]; then
    echo "      hooks: not read — the hook file line of $KIT_AFORM_REL reads \`$g_odd\`, which is neither one path nor \`none\`; write the one path there and nothing after it"
  elif ! kit_aform_wired "$CB_TREE"; then
    g_hf="$(kit_aform_hook_file "$CB_TREE")"
    if [ "$g_hf" = none ]; then g_hk="$KIT_AFORM_REL says this agent has none"
    elif [ -f "$CB_TREE/$g_hf" ]; then g_hk="\`$g_hf\` wires none of the kit's"
    else g_hk="\`$g_hf\` absent"; fi
    if [ -f "$CB_TREE/$KIT_AFORM_REL" ] && [ -z "$(kit_aform_get "$CB_TREE/$KIT_AFORM_REL" "hook file")" ]; then
      g_hk="the hook file line of $KIT_AFORM_REL is blank, so Claude Code's was read: $g_hk"
    fi
    echo "      hooks: off ($g_hk) — the editor-tool hat gate and the agent's own record do not run$( [ "$g_hp_ok" -eq 1 ] && printf ' (the git commit guard still does)' ); the act that turns them on is in process/MANUAL.md § The default path is lite"
  fi
  if [ "$g_hp_ok" -eq 1 ]; then
    echo "      git hooks: core.hooksPath = $g_hp  ✓ (the commit-message and pre-commit guards run) — read from: git config core.hooksPath"
  else
    # kit-route: git config core.hooksPath => a label naming what was read, not a step
    # kit-route: ./setup.sh --kit-only => the operator's act, named so on this line
    echo "      git hooks: core.hooksPath is ${g_hp:-unset}, not scripts/githooks  ⚠ the commit-message and pre-commit guards do not run in this clone, and nothing else here reads them. Next: ./setup.sh --kit-only (it sets core.hooksPath in the shared .git/config; the operator's act: file it through ./scripts/ask.sh and carry on) — read from: git config core.hooksPath"
  fi
  # A CLAUDE.md or CLAUDE.local.md at the project root or in any directory above it stops Claude Code reading AGENTS.md
  # unless it holds the line `@AGENTS.md`. A report line, never a finding: it changes no verdict.
  g_cd="$(cd "$REPO_ROOT" 2>/dev/null && pwd -P || true)"
  while [ -n "$g_cd" ]; do
    for g_cn in CLAUDE.md CLAUDE.local.md; do
      if [ -f "$g_cd/$g_cn" ] && ! grep -Eq '(^|[[:space:]])@AGENTS\.md([[:space:]]|$)' "$g_cd/$g_cn" 2>/dev/null; then
        echo "      $g_cd/$g_cn holds no @AGENTS.md line  ⚠ Claude Code reads AGENTS.md only when no CLAUDE.md or CLAUDE.local.md is in the working directory or above it, so this project's instructions are not read. Next: add the line @AGENTS.md to $g_cd/$g_cn (the operator's act: file it through ./scripts/ask.sh and carry on) — read from: the project root and each directory above it"
      fi
    done
    [ "$g_cd" = / ] && break
    g_cd="$(dirname "$g_cd")"
  done
  g_find=0
  # THE MEASURED POPULATION: incremented once per CLASS OR MEMBER this arm actually read (pass or
  # fail — an unread member counts as unmeasured, never as measured-and-clean). Printed before the
  # verdict, and the verdict REFUSES "COMPLETE" over zero: a report of nothing measured is not a
  # clean tree, and printing COMPLETE over it would be a false green.
  g_measured=0
  g_unmeasured=""
  g_skip=0

  # THE AGENT'S CHECK. A form (process/AGENT.md) says what holds the agent; scripts/agent-check.sh proves it and writes the result
  # there. ONLY A NEW PROJECT WAITS FOR IT: kit-init.sh gives its form a `day one` line, and a check that passes takes the line out. Without that line, or with
  # no form, all of this is said and changes no verdict, so a finished project stays finished whatever it adds. So is a result for another version of the agent.
  if ! command -v kit_aform_verdict >/dev/null 2>&1; then :   # the hooks line above has said that the library is missing
  elif [ ! -f "$CB_TREE/$KIT_AFORM_REL" ]; then
    echo "      agent check: none, for there is no $KIT_AFORM_REL (reported only) — $(cb_src)"
  else
    g_measured=$((g_measured+1)); g_af="$CB_TREE/$KIT_AFORM_REL"; g_aa="$(kit_aform_get "$g_af" agent)"; g_av="$(kit_aform_verdict "$g_af")"
    if [ -n "$(kit_aform_get "$g_af" "day one")" ]; then g_wait=1; g_only=""; g_no="; a project with no such agent takes the \`day one\` line out of that form"; else g_wait=0; g_no=""; g_only=" (reported only)"; fi
    case "$g_av" in
      passed)
        g_was="$(kit_aform_checked "$g_af" version)"; g_now="$(kit_aform_version "$g_aa")"
        if [ -n "$g_now" ] && [ "$g_now" != "$g_was" ]; then
          echo "      agent check: passed on $(kit_aform_checked "$g_af" date) with $g_aa $g_was; $g_now is installed here  ⚠ reported only: have a session of $g_aa run ./scripts/agent-check.sh again — $(cb_src)"
        else
          echo "      agent check: passed on $(kit_aform_checked "$g_af" date) with $g_aa $g_was  ✓ — $(cb_src)"
        fi ;;
      none)
        g_blank="$(kit_aform_blanks "$g_af" | tr '\n' ',' | sed -e 's/,$//' -e 's/,/, /g')"
        if [ -n "$g_blank" ]; then
          echo "      agent check: $KIT_AFORM_REL has blanks ($g_blank)  ⚠ Next: have the agent fill them, then a person runs ./scripts/agent-setup.sh ${g_aa:-with the name of the agent}$g_only — $(cb_src)"
        else echo "      agent check: $KIT_AFORM_REL holds no result for ${g_aa:-an agent it names}  ⚠ nothing has shown that the kit's guards hold it. Next: have a session of ${g_aa:-the agent} run ./scripts/agent-check.sh and do what it prints (one act is a person's: starting a second session${g_no})$g_only — $(cb_src)"; fi
        g_find=$((g_find+g_wait)) ;;
      *)
        echo "      agent check: not passed for $g_aa (check ${g_av#failed })  ⚠ $KIT_AFORM_REL § Last check says what was seen. Next: put that right, or take back the claim on the form, then have a session of $g_aa run ./scripts/agent-check.sh again$g_only — $(cb_src)"
        g_find=$((g_find+g_wait)) ;;
    esac
  fi

  # (g1) REPLACE class. The population is every tracked file whose HEADER BLOCK (first 12 lines)
  # declares `KIT-DISPOSITION: REPLACE` — process/EXTRACTION.md's derivation; a manual quoting the
  # marker further down is not a member. git grep reads the ref this report reads, or the tracked
  # files of the checkout. The test is the WHOLE shipped sentinel line, matched with `grep -qxF`:
  # a token match fires on prose that mentions it. A file whose marker and sentinel are both gone
  # has graduated. An empty population is reported, never passed.
  g_repl=""
  g_repl_pop=""
  g_decl='^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*REPLACE([^A-Za-z0-9_]|$)'
  while IFS= read -r -d '' f; do
    [ -n "$CB_REF" ] && f="${f#"$CB_REF":}"
    [ -f "$CB_TREE/$f" ] || continue
    sed -n '1,12p' "$CB_TREE/$f" | grep -E "$g_decl" >/dev/null || continue
    if cb_staged "$f"; then g_skip=$((g_skip+1)); continue; fi
    g_repl_pop="$g_repl_pop $f"
    LC_ALL=C tr -d '\r' < "$CB_TREE/$f" | grep -xF '<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->' >/dev/null && g_repl="$g_repl $f"
  done < <(git -C "$REPO_ROOT" grep -lzE "$g_decl" ${CB_REF:+"$CB_REF"} -- 2>/dev/null || true)
  # The output never quotes the sentinel string (that would be one more copy of it). The clearing line must NOT contain "still scaffolding": cases assert that
  # phrase only on the complaining branch.
  if [ -z "$g_repl_pop" ]; then
    # ZERO IS A READING, NOT A SKIP: the git grep above walked every tracked file (or the named
    # ref) looking for the declaration, and that walk completing with no match is the same
    # discharge REPLACE's own rule names — deletion and rewriting, which strips the marker along
    # with the sentinel (process/EXTRACTION.md § The marker and graduation). A tree that never
    # shipped a REPLACE-marked file would read identically; this arm cannot tell the two apart,
    # and says so rather than claiming more than the whole-tree scan supports.
    echo "      REPLACE: 0 file(s) in this tree declare KIT-DISPOSITION: REPLACE  ✓ (whole tree scanned; graduated and never-shipped are indistinguishable from here) — $(cb_src)"
    g_measured=$((g_measured+1))
  elif [ -n "$g_repl" ]; then
    g_why=""; [ "${g_repl/ README.md/}" = "$g_repl" ] || g_why=", README.md from $GRADUATION_README_TEMPLATE"
    echo "      REPLACE: still scaffolding —$g_repl  ⚠ replace (do not edit) with your own; the adapter is built from $GRADUATION_ADAPTER_TEMPLATE$g_why — $(cb_src)"
    g_find=1; g_measured=$((g_measured+1))
  else
    echo "      REPLACE:$g_repl_pop carry no scaffolding sentinel  ✓ — $(cb_src)"
    g_measured=$((g_measured+1))
  fi

  # (g2) FILL class — unfilled <angle-bracket> blanks, in PROJECT.md (README.md and CORPUS.md use its reader, below): the other FILL members
  # write blanks in shell or ignore-file syntax (the span line below says so).
  # Read when PROJECT.md declares `KIT-DISPOSITION: FILL` or declares nothing (its marker is
  # stripped at graduation, and rewrites drop it); not when it declares another disposition.
  # Not a blank:
  #   • anything inside an HTML comment — the kit's instructions are not the adopter's answers.
  #     Comment SPANS are stripped, not lines, so a real blank beside an inline note still counts;
  #   • a code sample. A code span counts only when its WHOLE content is one <angle-bracket> (the
  #     shipped blank shape); a fenced block never counts. Do NOT strip code spans wholesale:
  #     most real blanks in the shipped sheet sit inside them.
  # Limits: an adopter's own lone `<input.csv>` span still counts (the lone-span hint names it and
  # its two rewrites, since an adopted tree holds no pristine copy of the sheet to tell its blanks by); `<host>:<port>` in one span
  # does not. A blank wrapped over lines is one blank, as far as its paragraph, list item or quote goes
  # (a blank line, a heading, a table row, a fence or a new item ends it); one wrapped past that is not seen.
  # cb_blank_text <file> [nospan]: its text with comments, fences and code samples gone (nospan: every code span);
  # cb_blank_list: the blanks in such text, one a line.
  cb_blank_list() { LC_ALL=C tr -s ' \t' '  ' | LC_ALL=C grep -oE '<[a-z][^<>]*>' | grep -v '://' || true; }
  cb_blank_text() {
    awk "${KIT_MD_INLINE_COMMENT_AWK:-}"'
      # A span: a run of N backticks closed by the next run of EXACTLY N on the line.
      function run_at(s, n,   p, k, m) {
        p = 1
        while ((k = index(substr(s, p), "`")) > 0) {
          k = p + k - 1
          m = 0; while (substr(s, k + m, 1) == "`") m++
          if (m == n) return k
          p = k + m
        }
        return 0
      }
      # Keep a span only when its WHOLE content is one <angle-bracket> (the shipped blank).
      function spans(line,   out, rest, i, n, tick, after, j, c) {
        out = ""; rest = line
        while ((i = index(rest, "`")) > 0) {
          out = out substr(rest, 1, i - 1); rest = substr(rest, i)
          n = 0; while (substr(rest, n + 1, 1) == "`") n++
          tick = substr(rest, 1, n); after = substr(rest, n + 1)
          j = run_at(after, n)
          if (j == 0) { out = out tick; rest = after; continue }
          c = substr(after, 1, j - 1); rest = substr(after, j + n)
          gsub(/^[ \t]+/, "", c); gsub(/[ \t]+$/, "", c)
          # A one-word span is marked with \001, for the lone-span hint: it is also the shape of an HTML tag (<video>).
          if (!nospan && c ~ /^<[a-z][^<>]*>$/) out = out " " ((c ~ /^<[a-z][a-z0-9.-]*>$/) ? "\001" : "") c " "
          else out = out " "
        }
        return out rest
      }
      # A paragraph, a list item, a quote, a heading or a table row is read as one line, since a blank and a code span may
      # each be wrapped inside it, and neither runs past its end.
      function flush() { if (open) print spans(joined); open = 0; joined = "" }
      function emit(line,   one) {
        one = (line ~ /^[ \t]*#+[ \t]/ || line ~ /^[ \t]*[|]/)
        if (one || line ~ /^[ \t]*$/ || line ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/ || (line ~ /^ ? ? ?>/) != quoted) flush()
        if (open && quoted) sub(/^ ? ? ?>[ \t]?/, "", line)
        else if (!open) quoted = (line ~ /^ ? ? ?>/)
        joined = open ? joined " " line : line; open = 1
        if (one) flush()
      }
      # FENCES ARE MATCHED BY SHAPE, NEVER TOGGLED. An opener: up to 3 spaces, then 3+ of one
      # char; a backtick opener whose info string holds a backtick is an inline span instead.
      # A closer: the SAME char, AT LEAST as long, nothing after it. Anything else inside is code.
      function fence_open(line,   t, info) {
        if (!match(line, /^ ? ? ?(```+|~~~+)/)) return 0
        t = substr(line, RSTART, RLENGTH); sub(/^ +/, "", t)
        info = substr(line, RSTART + RLENGTH)
        if (substr(t, 1, 1) == "`" && index(info, "`") > 0) return 0
        fch = substr(t, 1, 1); flen = length(t); return 1
      }
      function fence_close(line,   t) {
        if (!match(line, /^ ? ? ?(```+|~~~+)[ \t]*$/)) return 0
        t = line; sub(/^ +/, "", t); sub(/[ \t]+$/, "", t)
        return substr(t, 1, 1) == fch && length(t) >= flen
      }
      {
        # HTML comments: every span goes, an unclosed one runs to the next --> or --!>, and a line wholly inside one is no
        # line. <!--> and <!---> are whole, empty comments. A <!-- with no close after it on its line opens one at the
        # start of its line (up to 3 spaces, no comment before it), as CommonMark opens an HTML block, or inline where a
        # close follows within its paragraph (KIT_MD_INLINE_COMMENT_AWK, lib/decision-register.sh); elsewhere it is text.
        line = ""; rest = $0; wasinc = inc; left = 0; op = 0; blk = (inc && incb) || (!inc && $0 ~ /^ ? ? ?<!--/)
        while (rest != "") {
          if (inc) { if (!match(rest, /--!?>/)) break; rest = substr(rest, RSTART + RLENGTH); inc = 0; left = 1; continue }
          cs = index(rest, "<!--"); if (!cs) { line = line rest; break }
          line = line substr(rest, 1, cs - 1); rest = substr(rest, cs + 4)
          if (rest ~ /^-?>/) { rest = substr(rest, (substr(rest, 1, 1) == ">") ? 2 : 3); op = 1; continue }
          if (!match(rest, /--!?>/)) {
            if (!wasinc && !op && line ~ /^ ? ? ?$/) incb = 1
            else if (!blk && kit_md_inline_closes($0)) incb = 0
            else { line = line "<!--" rest; break }
          }
          inc = 1; op = 1
        }
        if (wasinc && !left) next
        if (fence) { if (fence_close(line)) fence = 0; else held[++nh] = line; next }
        if (fence_open(line)) { flush(); fence = 1; nh = 0; next }
        emit(line)
      }
      # A FENCE STILL OPEN AT END OF FILE HIDES NOTHING: its lines are read as prose, so a
      # blank after a broken fence still counts. The error runs toward a red, never a clean.
      END { if (fence) for (k = 1; k <= nh; k++) emit(held[k]); flush()
      }' nospan="${2:-}" "$1" 2>/dev/null
  }
  g_pm="$CB_TREE/PROJECT.md"
  g_fill_state=""
  if [ ! -f "$g_pm" ]; then
    g_fill_state="absent"
  elif grep -qE '^[[:space:]]*(#|<!--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*FILL\b' "$g_pm" 2>/dev/null; then
    g_fill_state="declared"
  elif grep -qE '^[[:space:]]*(#|<!--)?[[:space:]]*KIT-DISPOSITION:' "$g_pm" 2>/dev/null; then
    g_fill_state="other"
  else
    g_fill_state="undeclared"
  fi
  if [ "$g_fill_state" = "declared" ] || [ "$g_fill_state" = "undeclared" ]; then
    g_text="$(cb_blank_text "$g_pm")" && g_read=ok || g_read=""
    # An unread sheet is not a clean one: the count is taken only from a reading that completed.
    g_blanks="$(printf '%s\n' "$g_text" | cb_blank_list | wc -l | tr -d ' ')"
    if [ "$g_fill_state" = "undeclared" ]; then
      g_why="PROJECT.md carries no KIT-DISPOSITION declaration (graduated, or the line was dropped in a rewrite) and"
    else
      g_why="PROJECT.md"
    fi
    if [ -z "$g_read" ]; then
      echo "      FILL: NOT COUNTED — the blank reader failed on PROJECT.md, so nothing was counted, and that is not a pass  ⚠ — $(cb_src)"
      g_find=1
      g_unmeasured="${g_unmeasured:+$g_unmeasured, }PROJECT.md (blank reader failed)"
    elif [ "${g_blanks:-0}" -gt 0 ]; then
      echo "      FILL: ${g_why} still holds ${g_blanks} <angle-bracket> blank(s)  ⚠ a FILL file is not done until no blank remains — $(cb_src)"
      g_find=1; g_measured=$((g_measured+1))
      g_lone="$(printf '%s\n' "$g_text" | grep -oE "$(printf '\001')<[a-z][a-z0-9.-]*>" | tr -d '\001' | awk '!s[$0]++ { printf "%s`%s`", (n++ ? " " : ""), $0 }')"
      [ -n "$g_lone" ] && echo "      (FILL, lone spans: $g_lone read as blanks, since a code span holding only one lowercase <word> has the shipped blank's shape. If one is an example, not a blank, put more in the same span (\`<video> element\`) or write it in capitals (\`<VIDEO>\`).)"
    else
      echo "      FILL: ${g_why} holds 0 <angle-bracket> blanks  ✓ — $(cb_src)"
      g_measured=$((g_measured+1))
    fi
  elif [ "$g_fill_state" = "other" ]; then
    echo "      FILL: PROJECT.md declares a KIT-DISPOSITION other than FILL  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }PROJECT.md (declares another disposition)"
  else
    echo "      FILL: no PROJECT.md to read  (skipped) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }PROJECT.md (absent)"
  fi
  echo "      (FILL span: PROJECT.md's own blanks are read by <angle-bracket> shape — HTML comments are stripped and code samples are not blanks: a code span counts only when its whole content is one <angle-bracket>, and fenced blocks never, so the kit's own instructions and the adopter's command usage are not the adopter's answers.)"

  # (g2b) FILL class, the NON-MARKDOWN MEMBERS (GRADUATION_FILL_MEMBERS): .gitignore's
  # build-artifact section and .env.example's project-credentials block declare the same
  # KIT-DISPOSITION: FILL, but write their instruction as a `FILL ME.` sentinel LINE rather than an
  # <angle-bracket> span (the span rule above cannot read shell/ignore-file comment syntax, and the
  # files' own optional settings legitimately keep <angle-bracket> examples that are NOT the
  # adopter's blank to fill — e.g. .env.example's `<e.g. …>` credential lines). So each member is read by ITS
  # OWN shape instead: the section is unfilled exactly while its `FILL ME.` sentinel line is still
  # present (an adopter clears the section by deleting that instruction, the same convention
  # REPLACE's own sentinel uses). A member the sentinel does not find in this source is UNMEASURED,
  # never counted clean.
  while IFS='|' read -r gf_path gf_sentinel; do
    [ -n "$gf_path" ] || continue
    gf_file="$CB_TREE/$gf_path"
    if [ ! -f "$gf_file" ]; then
      echo "      FILL ($gf_path): not present in this source  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
      g_unmeasured="${g_unmeasured:+$g_unmeasured, }$gf_path (absent)"
    elif grep -qF "$gf_sentinel" "$gf_file" 2>/dev/null; then
      echo "      FILL ($gf_path): still carries its '$gf_sentinel' instruction  ⚠ the section is not done until that line and the blank it introduces are replaced with this project's own — $(cb_src)"
      g_find=1; g_measured=$((g_measured+1))
    else
      echo "      FILL ($gf_path): no '$gf_sentinel' instruction remains  ✓ (read by its own sentinel-line shape, never the <angle-bracket> one — this member expresses its blank in comment/ignore-file syntax) — $(cb_src)"
      g_measured=$((g_measured+1))
    fi
  done <<< "$(printf '%s\n' "$GRADUATION_FILL_MEMBERS")"

  # (g2c) CODE_GLOBS / TEST_GLOBS, in scripts/config.sh — read by lib/glob-array.sh's kit_glob_array,
  # the reader the ablation check in scripts/lib/qa-gate.sh uses too (its header says what it reads):
  # never a second, divergent reader of the same array. Both ship EMPTY ON PURPOSE —
  # lib/config-lib.sh says so — and empty means UNDECLARED to both consumers, which means
  # UNENFORCED, not "this project has no code/tests". That is exactly the gap this member closes:
  # nothing before this arm told the adopter the seam exists, so an empty array read as silence.
  #
  # DELIBERATELY EMPTY: an adopter who has decided (not merely not-yet-decided) that a seam stays
  # empty says so with a `# DECLARED EMPTY —` comment line inside that array's parens — the one
  # mechanical form, the same shape for both arrays, documented once in lib/config-lib.sh. A
  # declaring line still reads that file's rule (empty means unenforced); it only stops THIS arm
  # from reporting the emptiness as an oversight.
  g_cfg="$CB_TREE/scripts/config.sh"
  if [ -n "$CB_GLOB_LIB_ERR" ]; then
    echo "      FILL (scripts/config.sh CODE_GLOBS): THIS CHECK DID NOT RUN — $CB_GLOB_LIB_ERR  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    echo "      FILL (scripts/config.sh TEST_GLOBS): THIS CHECK DID NOT RUN — $CB_GLOB_LIB_ERR  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }CODE_GLOBS ($CB_GLOB_LIB_ERR), TEST_GLOBS ($CB_GLOB_LIB_ERR)"
  elif [ ! -f "$g_cfg" ]; then
    echo "      FILL (scripts/config.sh CODE_GLOBS): not present in this source  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    echo "      FILL (scripts/config.sh TEST_GLOBS): not present in this source  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }CODE_GLOBS (scripts/config.sh absent), TEST_GLOBS (scripts/config.sh absent)"
  else
    for g_arr in CODE_GLOBS TEST_GLOBS; do
      g_arr_n=0
      g_arr_nn=0
      g_arr_none=""
      g_arr_decl=0
      g_arr_entries=""
      g_arr_bad=""
      # lib/glob-array.sh's kit_glob_array, the reader the ablation check uses too: an `E|` line per
      # real array entry, an `N|` line per entry its own line marks `# DECLARED NONE` (a decided
      # absence, counted apart and never matched against files), and a `D` line if, and only if, a
      # comment line inside the same parens is the whole-line `# DECLARED EMPTY …` sentinel (or every
      # entry is an `N`); a `U|` line per line the reader cannot read. The tag is the first character of the line so the shell loop below can
      # branch on it with a plain `case`.
      while IFS= read -r g_arr_tagged; do
        case "$g_arr_tagged" in
          E\|*) g_arr_n=$((g_arr_n+1)); g_arr_entries="${g_arr_entries}${g_arr_tagged#E|}"$'\n' ;;
          N\|*) g_arr_nn=$((g_arr_nn+1)); g_arr_none="${g_arr_none}${g_arr_tagged#N|}"$'\n' ;;
          U\|*) g_arr_bad="${g_arr_bad}${g_arr_bad:+; }${g_arr_tagged#U|}" ;;
          D) g_arr_decl=1 ;;
        esac
      done < <(kit_glob_array "$g_arr" "$g_cfg" 2>/dev/null)   # its stderr says what the finding below says
      # Marked entries that match a file (see the finding printed after the lines below).
      g_none_live=""
      if [ "$g_arr_nn" -gt 0 ]; then
        if [ -z "${g_paths+x}" ]; then
          if [ -n "$CB_REF" ]; then
            g_paths="$(git -C "$REPO_ROOT" -c core.quotePath=off ls-tree -r --name-only "$CB_REF" 2>/dev/null || true)"
          else
            g_paths="$(git -C "$REPO_ROOT" -c core.quotePath=off ls-files --cached --others --exclude-standard 2>/dev/null || true)"
          fi
        fi
        while IFS= read -r g_glob; do
          [ -n "$g_glob" ] || continue
          g_hit=""
          while IFS= read -r g_p; do
            # shellcheck disable=SC2254  # the entry is a declared glob, matched as one
            case "$g_p" in $g_glob) g_hit="$g_p"; break ;; esac
          done <<< "$g_paths"
          [ -z "$g_hit" ] || g_none_live="${g_none_live}${g_none_live:+, }$g_glob (matches $g_hit)"
        done <<< "$g_arr_none"
      fi
      g_arr_nnote=""
      if [ "$g_arr_nn" -gt 0 ]; then
        if [ -n "$g_none_live" ]; then g_arr_nnote=" (and $g_arr_nn marked '# DECLARED NONE', some of which match a file: see below)"
        else g_arr_nnote=" (and $g_arr_nn marked '# DECLARED NONE', which no file is asked to match)"; fi
      fi
      if [ "$g_arr_n" -gt 0 ]; then
        # A TEST_GLOBS entry no file matches guards nothing: the ablation rule it feeds never
        # sees a test path. Matched with `case` against repository-relative paths, exactly as its
        # consumers do; the path list is the source's own (the ref's tree, else tracked files).
        g_arr_dead=""
        if [ "$g_arr" = "TEST_GLOBS" ]; then
          if [ -z "${g_paths+x}" ]; then
            if [ -n "$CB_REF" ]; then
              g_paths="$(git -C "$REPO_ROOT" -c core.quotePath=off ls-tree -r --name-only "$CB_REF" 2>/dev/null || true)"
            else
              g_paths="$(git -C "$REPO_ROOT" -c core.quotePath=off ls-files --cached --others --exclude-standard 2>/dev/null || true)"
            fi
          fi
          while IFS= read -r g_glob; do
            [ -n "$g_glob" ] || continue
            g_hit=0
            while IFS= read -r g_p; do
              # shellcheck disable=SC2254  # the entry is a declared glob, matched as one
              case "$g_p" in $g_glob) g_hit=1; break ;; esac
            done <<< "$g_paths"
            [ "$g_hit" -eq 1 ] || g_arr_dead="${g_arr_dead}${g_arr_dead:+, }$g_glob"
          done <<< "$g_arr_entries"
        fi
        if [ -n "$g_arr_dead" ]; then
          echo "      FILL (scripts/config.sh $g_arr): declares $g_arr_n entry/entries$g_arr_nnote, and these match no file  ⚠ $g_arr_dead — a glob nothing matches enforces nothing; correct it, or add the first file it should match — $(cb_src)"
          g_measured=$((g_measured+1))   # reported, never a finding: a first day has no test file yet
        else
          echo "      FILL (scripts/config.sh $g_arr): declares $g_arr_n entry/entries$g_arr_nnote  ✓ (read by the same anchored array parse scripts/githooks/pre-commit and scripts/lib/qa-gate.sh use) — $(cb_src)"
          g_measured=$((g_measured+1))
        fi
        # The kit's own self-test lives under scripts/test/, and globs match from the repository
        # root, so a bare `test/*` misses it. Reported, never a finding: the shape of the
        # declaration is read, whether the project wants that tree ablation-checked is its call.
        if [ "$g_arr" = "TEST_GLOBS" ]; then
          g_st_n=0; g_st_miss=0; g_st_first=""
          while IFS= read -r g_p; do
            case "$g_p" in scripts/test/*) ;; *) continue ;; esac
            g_st_n=$((g_st_n+1)); g_hit=0
            while IFS= read -r g_glob; do
              [ -n "$g_glob" ] || continue
              # shellcheck disable=SC2254  # the entry is a declared glob, matched as one
              case "$g_p" in $g_glob) g_hit=1; break ;; esac
            done <<< "$g_arr_entries"
            if [ "$g_hit" -eq 0 ]; then
              g_st_miss=$((g_st_miss+1)); [ -n "$g_st_first" ] || g_st_first="$g_p"
            fi
          done <<< "$g_paths"
          if [ "$g_st_n" -eq 0 ]; then
            echo "      FILL (TEST_GLOBS vs scripts/test/**): no file under scripts/test/ in this source  (nothing to cover) — $(cb_src)"
          elif [ "$g_st_miss" -gt 0 ]; then
            echo "      FILL (TEST_GLOBS vs scripts/test/**): $g_st_miss of $g_st_n file(s) under scripts/test/ are covered by no declared entry  ⚠ e.g. $g_st_first — the kit's own self-test, not your tests: edits to it are not ablation-checked. Next: add \"scripts/test/*\" to TEST_GLOBS (globs match from the repository root) to check it, or leave this line; it never changes the verdict — $(cb_src)"
          else
            echo "      FILL (TEST_GLOBS vs scripts/test/**): all $g_st_n file(s) under scripts/test/ are covered by a declared entry  ✓ — $(cb_src)"
          fi
        fi
      elif [ -n "$g_arr_bad" ]; then
        g_measured=$((g_measured+1))   # the finding below is the line for this array
      elif [ "$g_arr_nn" -gt 0 ] && [ -n "$g_none_live" ]; then
        :   # the finding below is the line for this array, and it counts the array
      elif [ "$g_arr_nn" -gt 0 ]; then
        echo "      FILL (scripts/config.sh $g_arr): every one of its $g_arr_nn entry/entries is marked '# DECLARED NONE'  ✓ (an adopter's mechanical \"none, on purpose\" — the seam stays unenforced, on record rather than by omission) — $(cb_src)"
        g_measured=$((g_measured+1))
      elif [ "$g_arr_decl" -eq 1 ]; then
        echo "      FILL (scripts/config.sh $g_arr): empty, and declared DECLARED EMPTY  ✓ (an adopter's mechanical \"none, on purpose\" — the seam stays unenforced, on record rather than by omission) — $(cb_src)"
        g_measured=$((g_measured+1))
      else
        echo "      FILL (scripts/config.sh $g_arr): empty, and not declared deliberately empty  ⚠ SHIPPED EMPTY ON PURPOSE means UNDECLARED, which the consumer reads as UNENFORCED — fill it, or add a '# DECLARED EMPTY —' comment line inside its parens if that is this project's real answer — $(cb_src)"
        g_find=1; g_measured=$((g_measured+1))
      fi
      if [ -n "$g_arr_bad" ]; then
        echo "      FILL (scripts/config.sh $g_arr): holds a line that cannot be read, so nothing on that line is enforced  ⚠ $g_arr_bad — Next: write each entry as a plain quoted glob, for example 'src/*' — $(cb_src)"
        g_find=1
      fi
      # `# DECLARED NONE` says an entry matches nothing on purpose. An entry that matches a file is not
      # that: the marker would switch off enforcement over a path that exists. It is a finding, and it
      # holds graduation back until the marker or the files go. (g_none_live is computed above the lines
      # that call the marked entries answered, so those lines are not printed over this one.)
      if [ -n "$g_none_live" ]; then
        echo "      FILL (scripts/config.sh $g_arr): marked '# DECLARED NONE' and yet matching a file  ⚠ $g_none_live — the marker says nothing matches, and it turns enforcement off for a path that exists. Next: remove the marker, or remove the files — $(cb_src)"
        g_find=1
        [ "$g_arr_n" -gt 0 ] || g_measured=$((g_measured+1))   # counted once: the lines above count an array that has entries
      fi
    done
  fi

  # (g2d) `principal:`, in PROJECT.md — read the same way scripts/ask.sh reads it: the ONE
  # shared reader, lib/pm-field.sh's kit_pm_field (the backtick span the value opens with if there is
  # one, else the rest of the line with Markdown emphasis stripped — a natural fill with no
  # backticks is not unfilled), and judged blank by that same file's kit_pm_blank — the ONE
  # blank test, so this arm and ask.sh can never disagree. `"nobody"` is PROJECT.md's own
  # documented mechanical "none, on purpose" for this field (§ Who answers when nobody is
  # watching) — filling it with that literal already reads as filled here, same as it does to
  # ask.sh, so no second declared-empty form is needed for this member.
  if [ ! -f "$g_pm" ]; then
    echo "      FILL (PROJECT.md principal:): not present in this source  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }principal: (PROJECT.md absent)"
  elif ! command -v kit_pm_field >/dev/null 2>&1 || ! command -v kit_pm_blank >/dev/null 2>&1; then
    echo "      FILL (PROJECT.md principal:): not measured — scripts/lib/pm-field.sh, the reader it shares with ask.sh, did not load  (skipped) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }principal: (scripts/lib/pm-field.sh missing)"
  else
    g_principal="$(kit_pm_field '`principal:`' "$g_pm")"
    if kit_pm_blank "$g_principal"; then
      echo "      FILL (PROJECT.md principal:): missing or unfilled  ⚠ scripts/ask.sh refuses on this — § Who answers when nobody is watching's \`principal:\` line, filled with a name/role or the literal \"nobody\" — $(cb_src)"
      g_find=1; g_measured=$((g_measured+1))
    else
      echo "      FILL (PROJECT.md principal:): declared  ✓ (read the same way scripts/ask.sh reads it) — $(cb_src)"
      g_measured=$((g_measured+1))
    fi
  fi

  # (g2e) README.md, held to the exact blanks its template ships, so a usage line such as `tool <file>` is none of them; the template puts
  # none in a code span, so no span is one. One left keeps day one open. An absent README, or one with no text, is REPORTED ONLY, as are
  # CORPUS.md's blanks and setup.sh's box below: a project that finished day one before this was read must not become unfinished by upgrading.
  g_more=""
  if case " $g_repl " in *" README.md "*) false ;; esac; then
    g_text=""; [ ! -f "$CB_TREE/README.md" ] || g_text="$(LC_ALL=C cb_blank_text "$CB_TREE/README.md" nospan)" || g_text=unread
    g_left="$(awk 'NR == FNR { t[$0] = 1; next } ($0 in t) && !s[$0]++ && ++n <= 5 { printf "%s%s", (n > 1 ? ", " : ""), $0 } END { if (n > 5) printf ", and %d more", n - 5 }' \
      <(LC_ALL=C cb_blank_text "$CB_TREE/$GRADUATION_README_TEMPLATE" | cb_blank_list) <(printf '%s\n' "$g_text" | cb_blank_list))"
    if [ -n "$g_left" ]; then
      echo "      FILL (README.md): still holds blank(s) $GRADUATION_README_TEMPLATE ships: $g_left  ⚠ fill each with your project's answer (\"Nothing yet.\" is one) — $(cb_src)"
      g_find=1; g_measured=$((g_measured+1))
    elif [ ! -f "$CB_TREE/README.md" ] && [ -n "$(find "$CB_TREE/." -maxdepth 1 \( -iname readme -o -iname 'readme.*' \))" ]; then
      echo "      FILL (README.md): none, and your README has another name  ✓ — $(cb_src)"
      g_measured=$((g_measured+1))
    elif [ -z "${g_text//[[:space:]]/}" ]; then
      echo "      README.md: absent, or holds no text  ⚠ copy $GRADUATION_README_TEMPLATE over it and fill its blanks; reported only, it does not change the verdict below — $(cb_src)"
      g_more=README.md
    elif [ "$g_text" = unread ] || [ ! -f "$CB_TREE/$GRADUATION_README_TEMPLATE" ]; then
      echo "      FILL (README.md): not read — the reader failed on it, or this source has no $GRADUATION_README_TEMPLATE to read it against  (reported only) — $(cb_src)"
    else
      echo "      FILL (README.md): holds none of the blanks $GRADUATION_README_TEMPLATE ships  ✓ — $(cb_src)"
      g_measured=$((g_measured+1))
    fi
  fi
  g_corpus="${CORPUS_FILE:-requirements/CORPUS.md}"
  g_text=""; [ ! -f "$CB_TREE/$g_corpus" ] || g_text="$(LC_ALL=C cb_blank_text "$CB_TREE/$g_corpus" | cb_blank_list)"
  if [ -n "$g_text" ]; then
    case "$g_text" in *'<function>'*'<arg>'*'<doc>'*'<section>'*) g_why=" (\`<function>\`, \`<arg>\`, \`<doc>\` and \`<section>\` are an older copy's example, not yours to fill: take the kit's new line)" ;; *) g_why="" ;; esac
    echo "      CORPUS.md: $g_corpus still holds $(printf '%s\n' "$g_text" | wc -l | tr -d ' ') blank(s)  ⚠ fill each when you reach what it describes$g_why; reported only, it does not change the verdict below — $(cb_src)"
    g_more="${g_more:+$g_more and }CORPUS.md"
  fi
  if grep -q '^# │ FILL ME\.' "$CB_TREE/setup.sh" 2>/dev/null; then
    echo "      setup.sh: still holds its FILL ME box  ⚠ write its runtime half and delete the box; reported only, it does not change the verdict below — $(cb_src)"
    g_more="${g_more:+$g_more and }setup.sh"
  fi

  # (g3) DELETE-IF-UNUSED class. The population is every tracked file whose HEADER BLOCK (first
  # 12 lines) declares `KIT-DISPOSITION: DELETE-IF-UNUSED` — the SAME derivation g1 uses for
  # REPLACE, never a list typed into this script (process/EXTRACTION.md § The second axis names
  # the members; this reads their markers, not that table). A member discharges either way
  # EXTRACTION.md says it can: REMOVED (it is no longer a declaring file — indistinguishable from
  # "never shipped one", exactly as g1's zero-population reading above), or KEPT ON PURPOSE, which
  # is recorded as a real adopter decision in GRADUATION_LOCAL_PROCEDURES — the ONE mechanical
  # form process/SEED.md's step 8 states, matched EXACTLY (the declaring path inside backticks,
  # then the literal ` (DELETE-IF-UNUSED) kept, on purpose.`), never a basename grep or a mention
  # in free prose: a decision recorded under the wrong name is not findable by the next reader
  # either, which is the same failure this bullet exists to close.
  g_diu_decl='^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*DELETE-IF-UNUSED([^A-Za-z0-9_]|$)'
  g_diu_pop=""
  while IFS= read -r -d '' f; do
    [ -n "$CB_REF" ] && f="${f#"$CB_REF":}"
    [ -f "$CB_TREE/$f" ] || continue
    sed -n '1,12p' "$CB_TREE/$f" | grep -E "$g_diu_decl" >/dev/null || continue
    if cb_staged "$f"; then g_skip=$((g_skip+1)); continue; fi
    g_diu_pop="$g_diu_pop $f"
  done < <(git -C "$REPO_ROOT" grep -lzE "$g_diu_decl" ${CB_REF:+"$CB_REF"} -- 2>/dev/null || true)
  if [ -z "$g_diu_pop" ]; then
    # Same reading as g1's zero-population branch: the whole tree was scanned (every declaring
    # file would have matched), and none remains — removed on purpose or never shipped one,
    # which this arm cannot tell apart and does not claim to.
    echo "      DELETE-IF-UNUSED: 0 file(s) in this tree declare KIT-DISPOSITION: DELETE-IF-UNUSED  ✓ (the whole tree was scanned — each member is either removed on purpose or was never shipped here) — $(cb_src)"
    g_measured=$((g_measured+1))
  else
    g_diu_lp="$CB_TREE/$GRADUATION_LOCAL_PROCEDURES"
    g_diu_unfilled=""; g_diu_nonenote=""
    for f in $g_diu_pop; do
      g_diu_line="- **\`$f\` (DELETE-IF-UNUSED) kept, on purpose.**"
      if [ -f "$g_diu_lp" ] && grep -qF -- "$g_diu_line" "$g_diu_lp" 2>/dev/null; then
        g_measured=$((g_measured+1))
      else
        g_diu_unfilled="$g_diu_unfilled $f"
        # A member the project has no use for is removed; "DECLARED NONE" is no answer for it, and a
        # line saying so leaves the file in place, so it is named rather than counted.
        if [ -f "$g_diu_lp" ] && grep -F -- "\`$f\` (DELETE-IF-UNUSED) DECLARED NONE" "$g_diu_lp" >/dev/null 2>&1; then
          g_diu_nonenote="$g_diu_nonenote $f"
        fi
        g_find=1; g_measured=$((g_measured+1))
      fi
    done
    [ -z "$g_diu_nonenote" ] || g_diu_nonenote="  ⚠ \`DECLARED NONE\` is not an answer for a member ($g_diu_nonenote): a member with no use is deleted — remove the file, or record keeping it with the kept-on-purpose line"
    if [ -n "$g_diu_unfilled" ]; then
      echo "      DELETE-IF-UNUSED:$g_diu_unfilled  ⚠ no recorded decision in $GRADUATION_LOCAL_PROCEDURES — remove the member, or record keeping it with the exact line \`- **\`<path>\` (DELETE-IF-UNUSED) kept, on purpose.**\` (process/SEED.md step 8); a mention elsewhere, or by basename only, does not count$g_diu_nonenote — $(cb_src)"
    else
      echo "      DELETE-IF-UNUSED:$g_diu_pop carry a recorded kept-on-purpose decision in $GRADUATION_LOCAL_PROCEDURES  ✓ (population derived from KIT-DISPOSITION: DELETE-IF-UNUSED declarations, not a list typed into this script) — $(cb_src)"
    fi
  fi

  # (g4) DAY-ONE WORK class: SEED step 6's PRD and step 7's first card through the boundary. Filled
  # blanks alone are not a finished day one. A card in done/ counts (archive.sh sweeps landed cards
  # there). Read from the same source as the classes above, and measurable whenever that source's
  # config.sh yields a PRD_PREFIX; without one it lands in g_unmeasured.
  g_prd_n=0; g_card_n=0
  if [ -z "$PRD_SURFACE" ]; then
    echo "      DAY-ONE WORK: THIS CHECK DID NOT RUN — PRD_PREFIX is not readable in this source's scripts/config.sh, so there is no PRD surface to search  (skipped — nothing was checked, which is not a pass) — $(cb_src)"
    g_unmeasured="${g_unmeasured:+$g_unmeasured, }PRD surface (PRD_PREFIX unreadable)"
  else
    for f in "$CB_TREE"/$PRD_SURFACE; do [ -e "$f" ] && g_prd_n=$((g_prd_n+1)); done
    for f in "$CB_TREE"/progress/qa_complete/*-[0-9]*.md "$CB_TREE"/progress/done/*-[0-9]*.md; do
      [ -e "$f" ] && g_card_n=$((g_card_n+1))
    done
    g_measured=$((g_measured+1))
    if [ "$g_prd_n" -gt 0 ] && [ "$g_card_n" -gt 0 ]; then
      echo "      DAY-ONE WORK: $g_prd_n PRD file(s) matching $PRD_SURFACE and $g_card_n card(s) in progress/qa_complete/ or progress/done/  ✓ — $(cb_src)"
    else
      g_find=1
      g_dow_missing=""
      [ "$g_prd_n" -gt 0 ] || g_dow_missing="no PRD (nothing matches $PRD_SURFACE)"
      [ "$g_card_n" -gt 0 ] || g_dow_missing="${g_dow_missing:+$g_dow_missing; }no card has passed QA (none in progress/qa_complete/ or progress/done/)"
      echo "      DAY-ONE WORK: day one is not finished: $g_dow_missing  ⚠ process/SEED.md steps 6-7 — $(cb_src)"
    fi
  fi

  # (g5) DAY-ONE FILES: SEED § Day one is done when names process/KIT-FEEDBACK.md (step 4) and
  # process/LOCAL-PROCEDURES.md (step 8's closing act). REPORTED ONLY: an absence warns and never sets
  # g_find or counts as measured, so it moves no verdict: no false-positive count has been measured for
  # these, and a check nobody measured warns rather than refuses.
  g_dof_missing=""
  for f in process/KIT-FEEDBACK.md "$GRADUATION_LOCAL_PROCEDURES"; do
    [ -e "$CB_TREE/$f" ] || g_dof_missing="${g_dof_missing:+$g_dof_missing, }$f"
  done
  if [ -n "$g_dof_missing" ]; then
    echo "      DAY-ONE FILES: absent: $g_dof_missing  ⚠ process/SEED.md § Day one is done when names each; reported only, it does not change the verdict below — $(cb_src)"
  else
    echo "      DAY-ONE FILES: process/KIT-FEEDBACK.md and $GRADUATION_LOCAL_PROCEDURES exist  ✓ (reported only) — $(cb_src)"
  fi

  # (g6) ADAPTER BLANKS: AGENTS.md read against the template it is built from. The operand is the
  # template's own blanks, as this source holds it (a customised template is honoured), never a typed
  # list: every <angle-bracket> the template ships outside an HTML comment, a fence, indented code and a
  # longer code span, that is no HTML tag, autolink or generic type (List<Role>). AGENTS.md is read the
  # same way, and a token whose text (whitespace collapsed, case kept) is one of those is a blank left.
  # Unlike (g2) it sees a capital initial and a blank wrapped over up to three lines. It cannot see a blank
  # inside a longer code span, one the template never shipped, or one partly edited.
  # REPORTED ONLY, like (g5): it never sets g_find or counts as measured. Measured on the corpus it was
  # ported from: no hit on any real or filled adapter, and about four in five planted blanks found, with no
  # real adapter in the sample that left one, so it may warn and not refuse until adopter files exist.
  # Its not-read lines carry no ✓ and none of the fold's skip words: with nothing to read it has nothing to
  # report, and a [g] that is COMPLETE still folds.
  g_ab_warn=0
  if [ ! -f "$CB_TREE/AGENTS.md" ]; then
    echo "      ADAPTER BLANKS: not read — no AGENTS.md in this source  (reported only) — $(cb_src)"
  elif case " $g_repl " in *" AGENTS.md "*) true ;; *) false ;; esac; then
    echo "      ADAPTER BLANKS: not read — AGENTS.md is still the bootstrap stub, which REPLACE above reports  (reported only) — $(cb_src)"
  elif [ ! -f "$CB_TREE/$GRADUATION_ADAPTER_TEMPLATE" ]; then
    echo "      ADAPTER BLANKS: not read — this source has no $GRADUATION_ADAPTER_TEMPLATE to read AGENTS.md against  (reported only) — $(cb_src)"
  elif [ ! -s "$CB_TREE/$GRADUATION_ADAPTER_TEMPLATE" ]; then
    echo "      ADAPTER BLANKS: $GRADUATION_ADAPTER_TEMPLATE is empty, so it ships no blank to look for  (reported only) — $(cb_src)"
  else
    g_ab_out="$(LC_ALL=C awk "${KIT_MD_INLINE_COMMENT_AWK:-}"'
      # A span: a run of N backticks closed by the next run of EXACTLY N on the line.
      function run_at(s, n,   p, k, m) {
        p = 1
        while ((k = index(substr(s, p), "`")) > 0) {
          k = p + k - 1
          m = 0; while (substr(s, k + m, 1) == "`") m++
          if (m == n) return k
          p = k + m
        }
        return 0
      }
      # A span whose whole content is one <angle-bracket> keeps it; any other span is blanked.
      function spans(line,   out, rest, i, n, tick, after, j, c) {
        out = ""; rest = line
        while ((i = index(rest, "`")) > 0) {
          out = out substr(rest, 1, i - 1); rest = substr(rest, i)
          n = 0; while (substr(rest, n + 1, 1) == "`") n++
          tick = substr(rest, 1, n); after = substr(rest, n + 1)
          j = run_at(after, n)
          if (j <= 1) { out = out tick; rest = after; continue }
          c = substr(after, 1, j - 1); rest = substr(after, j + n)
          gsub(/^[ \t]+/, "", c); gsub(/[ \t]+$/, "", c)
          if (c ~ /^<[^<>]+>$/) out = out " " c " "; else out = out " "
        }
        return out rest
      }
      function norm(t) { t = substr(t, 2, length(t) - 2); gsub(/[ \t\n]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t); return t }
      # A blank is no autolink, no HTML tag and no generic type (a name right before it; AC<n> stays a blank).
      function blank(t, prev,   in_, nm) {
        in_ = substr(t, 2, length(t) - 2)
        if (in_ ~ /^(https?|mailto|ftp):/ || in_ ~ /^[^ \t@]+@[^ \t@]+\.[a-z]+$/) return 0
        if (in_ ~ /^\/?[A-Za-z][A-Za-z0-9]*([ \t][^>]*)?\/?$/) {
          nm = in_; sub(/^\//, "", nm); sub(/[ \t\/].*$/, "", nm)
          if (index(HTML, " " tolower(nm) " ")) return 0
        }
        if (prev ~ /[A-Za-z0-9_\])]/ && in_ !~ /^[a-z]$/) return 0
        return 1
      }
      function seen(t, prev, ln,   k) {
        if (!blank(t, prev)) return
        k = norm(t)
        if (FNR == NR) { if (!(k in S)) { S[k] = 1; ns++ } }
        else if (k in S) {
          if (length(k) > 60) { k = substr(k, 1, 60); sub(/ [^ ]*$/, "", k); k = k " …" }
          print "L" ln " <" k ">"
        }
      }
      BEGIN { HTML = " a abbr b blockquote br code dd del details div dl dt em h1 h2 h3 h4 h5 h6 hr i img ins kbd li ol p pre q s samp small span strong sub summary sup table tbody td tfoot th thead tr tt u ul var center font " }
      FNR == 1 { if (NR > 1) { print "S " ns + 0; said = 1 } inc = 0; fence = 0; pb = 0; pc = 0; pend = "" }
      END { if (!said) print "S " ns + 0 }
      {
        sub(/\r$/, ""); raw = $0; line = ""; rest = raw; wasinc = inc; op = 0; blk = (inc && incb) || (!inc && raw ~ /^ ? ? ?<!--/)
        # HTML comments: every span goes, and an unclosed one runs to the next --> or --!>. <!--> and <!---> are whole, empty
        # ones. A <!-- with no close after it on its line opens one as (g2) reads it.
        while (rest != "") {
          if (inc) { if (!match(rest, /--!?>/)) break; rest = substr(rest, RSTART + RLENGTH); inc = 0; line = line " "; continue }
          k = index(rest, "<!--"); if (!k) { line = line rest; break }
          line = line substr(rest, 1, k - 1); rest = substr(rest, k + 4)
          if (rest ~ /^-?>/) { rest = substr(rest, (substr(rest, 1, 1) == ">") ? 2 : 3); line = line " "; op = 1; continue }
          if (!match(rest, /--!?>/)) {
            if (!wasinc && !op && line ~ /^ ? ? ?$/) incb = 1
            else if (!blk && kit_md_inline_closes(raw)) incb = 0
            else { line = line "<!--" rest; break }
          }
          inc = 1; op = 1
        }
        # FENCES ARE MATCHED BY SHAPE: a closer is the opener char, at least as long, nothing else.
        isf = 0
        if (fence) {
          isf = 1; t = line; sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t)
          if (line ~ /^ ? ? ?(```+|~~~+)/ && length(t) >= flen && t ~ (fch == "`" ? "^`+$" : "^~+$")) fence = 0
        } else if (match(line, /^ ? ? ?(```+|~~~+)/)) {
          t = substr(line, RSTART, RLENGTH); sub(/^ +/, "", t); fch = substr(t, 1, 1); flen = length(t); fence = 1; isf = 1
        }
        # Indented code, the mover`s rule: a blank line, then 4 spaces or a tab on a line that is no list item.
        ind = (raw ~ /^(    |\t)/ && raw !~ /^[ \t]+([-*+]|[0-9]+[.)]) /)
        code = ind && (pb || pc); pb = (raw ~ /^[ \t]*$/); pc = code
        if (isf || code) { pend = ""; next }
        vis = spans(line)
        # A blank wrapped over at most three lines, no blank line inside.
        if (pend != "") {
          if (pb) pend = ""
          else {
            gt = index(vis, ">"); lt = index(vis, "<")
            if (gt && (!lt || gt < lt)) { seen(pend "\n" substr(vis, 1, gt), pprev, pline); pend = "" }
            else if (!lt && pn < 1) { pend = pend "\n" vis; pn++ }
            else pend = ""
          }
        }
        r = vis; off = 0
        while (match(r, /<[^<>]+>/)) {
          seen(substr(r, RSTART, RLENGTH), (off + RSTART > 1) ? substr(vis, off + RSTART - 1, 1) : "", FNR)
          off += RSTART + RLENGTH - 1; r = substr(r, RSTART + RLENGTH)
        }
        if (pend == "" && match(r, /<[^ \t<>][^<>]*$/)) { pend = substr(r, RSTART); pline = FNR; pn = 0; pprev = (off + RSTART > 1) ? substr(vis, off + RSTART - 1, 1) : "" }
      }' "$CB_TREE/$GRADUATION_ADAPTER_TEMPLATE" "$CB_TREE/AGENTS.md" 2>/dev/null)" && g_ab_read=ok || g_ab_read=""
    g_ab_set="$(printf '%s\n' "$g_ab_out" | sed -n 's/^S \([0-9][0-9]*\)$/\1/p')"
    g_ab_hits="$(printf '%s\n' "$g_ab_out" | grep '^L[0-9]' || true)"
    g_ab_n="$(printf '%s' "$g_ab_hits" | grep -c . || true)"
    if [ -z "$g_ab_read" ] || [ -z "$g_ab_set" ]; then
      echo "      ADAPTER BLANKS: the reader failed on AGENTS.md or $GRADUATION_ADAPTER_TEMPLATE, so no blank was looked for  ⚠ reported only, it does not change the verdict below — $(cb_src)"
      g_ab_warn=1
    elif [ "$g_ab_set" -eq 0 ]; then
      echo "      ADAPTER BLANKS: $GRADUATION_ADAPTER_TEMPLATE ships no blank to look for  (reported only) — $(cb_src)"
    elif [ "$g_ab_n" -gt 0 ]; then
      g_ab_list="$(printf '%s\n' "$g_ab_hits" | awk 'NR <= 5 { printf "%s%s", (NR > 1 ? ", " : ""), $0 }')"
      [ "$g_ab_n" -gt 5 ] && g_ab_list="$g_ab_list, and $((g_ab_n - 5)) more"
      echo "      ADAPTER BLANKS: AGENTS.md still holds $g_ab_n blank(s) that $GRADUATION_ADAPTER_TEMPLATE ships: $g_ab_list  ⚠ fill each with this project's answer; reported only, it does not change the verdict below — $(cb_src)"
      g_ab_warn=1
    else
      echo "      ADAPTER BLANKS: AGENTS.md holds none of the blanks $GRADUATION_ADAPTER_TEMPLATE ships  ✓ (reported only; a blank inside a longer code span, one shaped like an HTML tag such as <a …>, or one the template never shipped, is not seen) — $(cb_src)"
    fi
  fi

  # THE POPULATION LINE, always printed, before either verdict below: what this pass measured and
  # what it could not. "0 measured" is itself a finding, not silence.
  echo "      measured: $g_measured member(s)/class(es)$( [ -n "$g_unmeasured" ] && printf '; could not measure: %s' "$g_unmeasured" )$( [ "$g_skip" -gt 0 ] && printf '; skipped %s staged file(s) in %s/' "$g_skip" "$CB_STAGE_DIR" )"
  # STILL CANNOT CATCH: a blank filled with plausible nonsense reads as measured-and-clean here,
  # the same as a blank filled with the adopter's real answer — no mechanism here reads MEANING.
  echo "      (still cannot catch: a blank filled with plausible nonsense — this arm reads SHAPE, not truth)"
  if [ "$g_measured" -eq 0 ]; then
    # REFUSING COMPLETE OVER ZERO. A tree that is "lived" enough to
    # enable this check but where every class above came back unmeasured (an absent PROJECT.md AND
    # absent .gitignore/.env.example FILL members, say) must not read as graduated — it read as
    # NOTHING WAS MEASURED, which is not the same claim.
    echo "      → CANNOT SAY graduation is complete: nothing above was measured ($g_unmeasured) — this is not a clean tree, it is an unmeasured one."
  elif [ -n "$g_unmeasured" ]; then
    # COMPLETE REQUIRES EVERY CLASS MEASURED, not merely "something was". REPLACE and
    # DELETE-IF-UNUSED read as measured even at zero population (the whole-tree scan above is the
    # measurement); what still lands here is a class this run could not read at all — PROJECT.md
    # absent, scripts/config.sh absent, and the like — and COMPLETE must not be claimed over a
    # class nobody read, whether or not anything else came back clean.
    echo "      → day one is not finished: ${g_unmeasured} could not be measured, so COMPLETE cannot be claimed over it — same refusal as the zero-measured case, scoped to the classes this run could not read at all."
  elif [ "$g_find" -eq 0 ]; then
    g_rep=""
    [ -n "$g_dof_missing" ] && g_rep="DAY-ONE FILES"
    [ -n "$g_more" ] && g_rep="${g_rep:+$g_rep and }$g_more"
    [ "$g_ab_warn" -eq 1 ] && g_rep="${g_rep:+$g_rep and }ADAPTER BLANKS"
    if [ -n "$g_rep" ]; then
      case "$g_rep" in
        *" and "*) echo "      → graduation COMPLETE over the classes measured above; the $g_rep lines above are reported only, and are the things left to look at." ;;
        *)         echo "      → graduation COMPLETE over the classes measured above; the $g_rep line above is reported only, and is the one thing left to look at." ;;
      esac
    else
      echo "      → graduation COMPLETE over the classes measured above; this arm has nothing further to ask."
    fi
    G_GRADUATION_COMPLETE=1
  else
    echo "      → day one is not finished. The checklist is process/SEED.md § Day one is done when."
  fi
fi

# ---------------------------------------------------------------------------
# (h) GENERATED-TRAILER scan of the same window as (e), sharing its epoch (one hook file, one
#     epoch) and ROLE_SCAN_N. commit-msg's rule (2) stops the next commit; this reads history
#     (contracts/commit-attribution.md § 4). The wording family and the markers are BOTH derived
#     from the hook through lib/attrib-trailer.sh's kit_attrib_offender — the same reader the hook
#     itself calls — so this arm reports exactly what the hook refuses, Unicode hyphens (U+2010
#     through U+2015, U+2212) folded first in both. The fallback is named. Scope: commit MESSAGES
#     only, not specs, Activity entries or review notes.
# ---------------------------------------------------------------------------
echo
h_src="derived from scripts/githooks/commit-msg, via lib/attrib-trailer.sh"
if ! command -v kit_attrib_offender >/dev/null 2>&1; then
  h_src="THE KIT'S FALLBACK SET — scripts/lib/attrib-trailer.sh did not load, so this is not your project's declared wording family"
elif [ -z "$(kit_attrib_trailer_words "$CB_TREE" 2>/dev/null)" ]; then
  h_src="THE KIT'S FALLBACK SET — commit-msg was not readable in this source, so this is not your project's declared wording family"
elif ! command -v kit_tool_name_words >/dev/null 2>&1 || [ -z "$(kit_tool_name_words "$CB_TREE" 2>/dev/null)" ]; then
  h_src="DEGRADED — commit-msg declares no TOOL_NAME_WORDS in this source (an older hook beside a newer reader), so a name holding a marker word counts as a tool's"
fi
echo "[h] generated-trailer scan (commits of $CB_RULE_REV since the rule began, commit MESSAGES only) — wordings $h_src:"
h_hits=0
h_scanned=0
h_acked=0
if git -C "$REPO_ROOT" rev-parse --verify --quiet "$CB_RULE_REV" >/dev/null 2>&1; then
  # Every in-scope commit is COUNTED; only a message that could hold a trailer or a "generated/written"
  # line (a `by:` word or either verb, anywhere in it) is READ. The filter only narrows what the
  # anchored reader below sees: it never decides a hit.
  h_all="$(git -C "$REPO_ROOT" log --no-color --format='%H' "${CB_RULE_LOG_ARGS[@]}" 2>/dev/null || true)"
  h_cand="$(git -C "$REPO_ROOT" log --no-color --format='%H' -i -E --grep='by[[:space:]]*:|generated|written' "${CB_RULE_LOG_ARGS[@]}" 2>/dev/null || true)"
  if [ -n "$CB_RULE_EPOCH" ]; then
    h_all="$(printf '%s\n' "$h_all" | grep -xFf <(printf '%s\n' "$CB_RULE_INSCOPE") || true)"
    h_cand="$(printf '%s\n' "$h_cand" | grep -xFf <(printf '%s\n' "$CB_RULE_INSCOPE") || true)"
  fi
  h_scanned="$(printf '%s\n' "$h_all" | awk 'NF' | wc -l | tr -d ' ')"
  while IFS= read -r h_sha; do
    [ -z "$h_sha" ] && continue
    # The whole message: a trailer lives in the body. kit_attrib_offender is the reader the hook
    # calls, so "generated with" mid-sentence is prose, not a provenance line.
    h_body="$(git -C "$REPO_ROOT" log -1 --format=%B "$h_sha" 2>/dev/null || true)"
    h_bad=""
    if command -v kit_attrib_offender >/dev/null 2>&1; then
      h_bad="$(printf '%s\n' "$h_body" | kit_attrib_offender "$CB_TREE" 2>/dev/null || true)"
    fi
    if [ -n "$h_bad" ]; then
      if cb_ack_note h "$h_sha"; then
        h_acked=$((h_acked+1))
      else
        echo "    ⚠ ${h_sha:0:9} carries a generated trailer: $(printf '%s' "$h_bad" | sed 's/^[[:space:]]*//')"
        h_hits=$((h_hits+1)); drift=1
      fi
    fi
  done <<< "$h_cand"
else
  echo "    – $CB_RULE_REV does not resolve — no history to scan  (skipped)"
  h_scanned=-1
fi
if [ "$h_scanned" -ge 0 ]; then
  cb_rule_scope_lines
fi
if [ "$h_scanned" -eq 0 ]; then
  echo "    – $CB_RULE_REV resolved but yielded no in-scope commit  (skipped)"
elif [ "$h_scanned" -gt 0 ] && [ "$h_hits" -eq 0 ]; then
  if [ "$h_acked" -eq 0 ]; then
    echo "    ✓ none of the $h_scanned in-scope commit message(s) carries a generated trailer"
  else
    echo "    ✓ none of the $h_scanned in-scope commit message(s) carries an unacknowledged generated trailer ($h_acked acknowledged in progress/drift-acknowledged.tsv, listed above)"
  fi
fi

# ---------------------------------------------------------------------------
# (i) blocks: / blocked_by: SYMMETRY, in both directions; each asymmetric pair fires once and
#     names both cards (either may be the stray). Hand-maintained fields that
#     .claude/roles/orchestrator.md gates dispatch on. The check is lib/board-properties.sh's
#     kit_bp_blocks, the one implementation a landing also calls.
#     REPORTS ONLY here, because no mechanism writes or clears these fields: a deciding finding
#     would hold release.sh gate (d) shut on a hand-edit. The landing refuses a finding the
#     branch introduces, which is a different act on a different operand.
#     The header carries the literal `reports only` and the findings are indented
#     (contracts/drift-report.md § 4).
# ---------------------------------------------------------------------------
echo
echo "[i] blocks:/blocked_by: symmetry (every column in STATUS_FOLDERS; reports only — it never changes the verdict below; a landing refuses a finding it introduces) — $(cb_src):"
if cb_bp_loaded; then
  cb_bp_run kit_bp_blocks "$CB_TREE"
  # NO `drift=1` HERE, DELIBERATELY, AND DO NOT ADD ONE. See the ruling above.
else
  cb_bp_missing
fi

# ---------------------------------------------------------------------------
# [j] DOWNTIME-QUEUE CLAIM DRIFT — a row still `open (claimed by <PREFIX>-NNN)` whose claiming
#     issue has reached a landed column, before a duplicate issue is minted for shipped work.
#     Reports only: a gate over a record defect pressures a leg into striking a row to get green.
#     The Status cell is CLASSIFIED, not grepped: take the LAST cell, strip emphasis, and let a
#     trailing `Status:` declaration win.
#     Cannot see: a row paid by an issue that never claimed it, or a row written for work that
#     had already landed.
# ---------------------------------------------------------------------------
DQ_FILE="${DQ_FILE:-dev/downtime-queue.md}"   # relative to the repository root
echo
echo "[j] downtime-queue claim drift ($DQ_FILE; reports only — it never changes the verdict unless it could not run) — $(cb_src):"
if [ ! -f "$CB_TREE/$DQ_FILE" ]; then
  # A READING WHOSE SUBJECT IS ABSENT STILL PRINTS, naming what was absent.
  echo "      – $DQ_FILE not present  (skipped — no queue to read)"
elif ! cb_bp_loaded; then
  cb_bp_missing   # the row reader is lib/board-properties.sh's
else
  cb_rd_begin
  # The prefix this board mints ids by (read, never sourced): the one id a row may name without saying "claimed by".
  j_prefix="$(kit_config_scalar "$CB_TREE/scripts/config.sh" ISSUE_PREFIX 2>/dev/null || true)"
  grep -qE '^[A-Za-z][A-Za-z0-9]*$' <<< "$j_prefix" || j_prefix=""
  j_out="$(
    cb_awk -v folders="$STATUS_FOLDERS" -v prefix="$j_prefix" "$BP_AWK_CELLS"'
      /^\|/ {
        n = bp_cells($0, f)
        # Header, separator and the angle-bracket SHAPE row are not data.
        if ($0 ~ /^\|[[:space:]]*-+/) next
        if ($0 ~ /Wake condition/) next
        cell = f[n-1]
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", cell)
        if (cell ~ /^`?</) next
        # Strip markdown emphasis and backticks before classifying.
        gsub(/[*`_~]/, "", cell)
        # A trailing "Status:" declaration wins over the cell opening words.
        if (match(cell, /Status:[[:space:]]*/)) cell = substr(cell, RSTART + RLENGTH)
        if (cell !~ /^open/) next                 # struck or ruled dead: not our business
        # the id after "claimed by" (the cell prose may hold other word-N text first); with no such words, an id of the board prefix
        if (match(cell, /claimed by[[:space:]]+[A-Za-z][A-Za-z0-9]*-[0-9]+/)) {
          t = substr(cell, RSTART, RLENGTH); sub(/^claimed by[[:space:]]+/, "", t); print t
        } else if (prefix != "" && match(cell, "(^|[^A-Za-z0-9])" prefix "-[0-9]+")) {
          t = substr(cell, RSTART, RLENGTH); sub(/^[^A-Za-z0-9]/, "", t); print t
        }
      }' "$CB_TREE/$DQ_FILE" | sort -u | while IFS= read -r id; do
        [ -n "$id" ] || continue
        # Landed columns only. An id in todo/in_progress/blocked is a LIVE claim.
        landed=""
        for col in done qa_complete; do
          if ls "$CB_TREE/progress/$col"/${id}-*.md >/dev/null 2>&1; then landed="$col"; fi
        done
        [ -n "$landed" ] || continue
        echo "      ⚠ $id claims an OPEN row, but its card is in progress/$landed/ — strike the row or say why it is still open"
      done
  )"
  if [ -n "$j_out" ]; then
    printf '%s\n' "$j_out"
  fi
  if cb_rd_dead; then
    cb_rd_say "      "
  elif [ -z "$j_out" ]; then
    echo "      – no open row claims a landed issue ✓"
  fi
  # NO `drift=1` FOR A FINDING, DELIBERATELY. See the ruling in the header. A reader that failed is not a finding: it sets it.
fi

# ---------------------------------------------------------------------------
# (k) declined/ depth — a COUNT only: no threshold, and it never sets `drift` (a decline is a
#      recorded refusal, not unfinished work). Not swept: the column's value is being browsable.
#      An absent column is skipped, not reported as 0.
#      Lettered [k], never [b2]: kit-init's self-check resets its advisory flag only on
#      a `[x]` or `[+name]` header, so a [b2] header would inherit [b]'s NON-advisory state and fail installs.
# ---------------------------------------------------------------------------
echo
if [ ! -d "$CB_TREE/progress/declined" ]; then
  echo "[k] declined/ depth (reports only — a decline is not drift and never changes the verdict below): progress/declined/ absent in this source  (skipped) — $(cb_src)"
else
  dc_count=0
  for f in "$CB_TREE"/progress/declined/*.md; do
    [ -e "$f" ] && dc_count=$((dc_count+1))
  done
  echo "[k] declined/ depth (reports only — a decline is not drift and never changes the verdict below): $dc_count card(s) — $(cb_src)"
fi


# ---------------------------------------------------------------------------
# (l) DECLARED REFERENCE INTEGRITY (contracts/drift-report.md § 2) — every register id cited
#     ANYWHERE IN THIS TREE, outside CITATION_EXCLUDE, resolves to a live entry, and no RETIRED id
#     is cited. It sets `drift`, so it carries NO `reports only` token. The check is
#     lib/board-properties.sh's kit_bp_citations (the marker itself is read through
#     lib/decision-register.sh's kit_decisions_cited); CITATION_EXCLUDE is this file's own operand.
# ---------------------------------------------------------------------------
echo
if ! cb_bp_loaded; then
  echo "[l] Declared reference integrity — every cited register id resolves — $(cb_src):"
  echo "      ⚠ scripts/lib/board-properties.sh is missing or did not load completely — this arm DID NOT RUN, so no citation was resolved and the verdict below is not clean  (nothing was checked, which is not a pass)"
  drift=1
elif [ -z "$(kit_bp_registers_present "$CB_TREE")" ]; then
  echo "[l] Declared reference integrity — every cited register id resolves: no register was read (none of the declared ones is present in this source) — nothing to resolve citations against (skipped) — $(cb_src)"
else
  echo "[l] Declared reference integrity — every cited register id resolves to a live entry, and no retired id is cited — $(cb_src):"
  KIT_BP_SKIP_DIR="$CB_STAGE_DIR"
  KIT_BP_WORKTREE=""; [ "$CB_SRC_KIND" = ref ] || KIT_BP_WORKTREE=1
  cb_bp_run kit_bp_citations "$CB_TREE"
  KIT_BP_WORKTREE=""
  [ "$KIT_BP_NHITS" -eq 0 ] || drift=1
fi

# BEGIN prd-coverage arm
# ---------------------------------------------------------------------------
# (m) PRD COVERAGE — a COUNT only: of the landed issues (qa_complete/ and done/, top level), how
#      many carry `prd: n/a`, and how many of those give no `prd_reason:`. It never sets `drift`:
#      `prd: n/a` is legal, and a gate would be satisfied by PRDs written to satisfy it.
#      To read the reasons:  grep -h '^prd_reason:' progress/qa_complete/*.md progress/done/*.md
#      An empty reason (the template's unfilled line, or a card minted before the field) counts
#      as none. A card that names no PRD at all (no `prd:` value, or `none`) AND gives no reason is
#      counted and named separately: it is neither a PRD-covered card nor a reasoned n/a, and
#      would otherwise leave the count unseen. Under the count the PRD trail's findings print (the block
#      below says which), advisory like the count. The BEGIN/END markers let the self-test remove the
#      arm from a copy.
# ---------------------------------------------------------------------------
echo
m_total=0; m_na=0; m_noreason=0; m_cols=""; m_neither=0; m_neither_ids=""
# cb_col_cards <column> — sets CB_COL_CARDS to that column's card files.
cb_col_cards() {
  local f
  CB_COL_CARDS=()
  for f in "$CB_TREE/progress/$1"/*.md; do [ ! -e "$f" ] || CB_COL_CARDS+=("$f"); done
}
cb_rd_begin
m_read=""; command -v kit_card_field >/dev/null 2>&1 && m_read="qa_complete done"   # no reader loaded, no columns read
for col in $m_read; do
  [ -d "$CB_TREE/progress/$col" ] || continue
  m_cols="${m_cols}${m_cols:+ + }$col"
  m_i=0; cb_col_cards "$col"
  while IFS=$'\037' read -r m_prd m_why; do
    [ "$m_i" -lt "${#CB_COL_CARDS[@]}" ] || continue   # a column with no card
    f="${CB_COL_CARDS[$m_i]}"; m_i=$((m_i+1))
    m_total=$((m_total+1))
    # A card naming no PRD (no value, or `none`) and giving no reason is in neither population
    # below — it is counted on its own so it cannot drop out of the denominator unseen.
    case "$m_prd" in
      ""|none|None|NONE)
        if [ -z "$m_why" ]; then
          m_neither=$((m_neither+1)); m_neither_ids="${m_neither_ids}${m_neither_ids:+ }$(basename "$f" .md)"
        fi
        continue ;;
    esac
    [ "$m_prd" = "n/a" ] || continue
    m_na=$((m_na+1))
    [ -n "$m_why" ] || m_noreason=$((m_noreason+1))
  done <<< "$(kit_card_rows 'prd prd_reason' ${CB_COL_CARDS[@]+"${CB_COL_CARDS[@]}"}; printf .)"
done
# THE PRD TRAIL (advisory, part of this arm; never sets `drift`, and a read that fails here only drops the line it would
# have printed: it never turns the count above into DID NOT RUN). A PRD is on the trail once it lists a change ticket in
# `pending_changes:` or holds a line under `## Changes`; a PRD with neither draws nothing, and a ticket with no `prd_at:`
# draws a line only once its PRD is on the trail. Its findings, and one derived report:
#   a listed change ticket that has landed;  a listed id that names no card in any column;  an open `changes_prd:` ticket its PRD does not list;
#   an open implementing ticket whose `prd_at:` is behind the PRD's latest version;  one whose `prd_at:` names a commit that never changed the PRD's file;
#   an open one naming a PRD and no `prd_at:`;
#   and, not a finding, a change that has landed with no landed ticket checked against it yet ("not yet built").
# Cards are read from the source this report names; versions are read from the same ref's history. Each PRD is read ONCE
# into a table (id|file|on-trail|latest|latest-full|pending|changes|last-ticket|number), with the commits that touched it in m_hist[number], and each ticket looks its PRD up there.
m_trail=""
m_trail_add() { m_trail="${m_trail}${m_trail:+
}$1"; }
# Every card is read once with the others of its column (kit_card_rows), and git is asked once for each different commit or
# pair, never once a card: most cards of a board name the same few PRD commits. The two keep their answers here and are called directly, never in $( ).
# A pin may hold a tab, so \037, which no value of kit_card_rows holds, parts it from its answer.
# m_commit <rev> — sets m_c to the full id of a commit, to nothing when this repository has none.
m_nl=$'\n'; m_us=$'\037'; m_commits="$m_nl"; m_ancs="$m_nl"
m_commit() {
  case "$m_commits" in *"$m_nl$1$m_us"*) m_c="${m_commits#*"$m_nl$1$m_us"}"; m_c="${m_c%%"$m_nl"*}"; return 0 ;; esac
  m_c="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "$1^{commit}" 2>/dev/null || true)"
  m_commits="$m_commits$1$m_us$m_c$m_nl"
}
# m_is_ancestor <full id> <full id> — the first commit is in the history of the second.
m_is_ancestor() {
  local r=0
  case "$m_ancs" in *"$m_nl$1 $2 0$m_nl"*) return 0 ;; *"$m_nl$1 $2 1$m_nl"*) return 1 ;; esac   # return-class: predicate
  git -C "$REPO_ROOT" merge-base --is-ancestor "$1" "$2" 2>/dev/null || r=1
  m_ancs="$m_ancs$1 $2 $r$m_nl"
  return "$r"   # return-class: predicate
}
# m_row <PRD-id> — sets that PRD's row of the table, m_r and the names read from it, all empty when it has none.
m_row() {
  local r=""
  case "$m_nl$m_tab" in *"$m_nl$1|"*) r="$m_nl$m_tab"; r="${r#*"$m_nl$1|"}"; r="$1|${r%%"$m_nl"*}" ;; esac
  IFS='|' read -r m_rid m_rfile m_ron m_rlat m_rlatfull m_rpend m_rn m_rlast m_rk <<< "$r"
}
m_tab=""; m_landed=""; m_k=0; m_hist=()
# The columns the trail reads. A ticket that has landed or been refused sits in a landed column; every other column of the
# one declaration (lib/status-folders.sh, through STATUS_FOLDERS) is open, so a column added there is read without an edit here.
m_landed_cols="qa_complete done declined"; m_open_cols=""
for col in $(printf '%s' "$STATUS_FOLDERS" | tr '|' ' '); do
  case " $m_landed_cols " in *" $col "*) ;; *) m_open_cols="${m_open_cols}${m_open_cols:+ }$col" ;; esac
done
m_kcf_saved="${KIT_CARD_FAIL_FILE:-}"; KIT_CARD_FAIL_FILE=""   # the trail is outside the reader window (above): its failures are not the count's
if command -v kit_card_field >/dev/null 2>&1 && command -v kit_card_list >/dev/null 2>&1 && [ -d "$CB_TREE/requirements" ]; then
  m_commit "${CB_REV:-HEAD}"; m_rev="${m_c:-HEAD}"
  for pf in "$CB_TREE"/requirements/*.md; do
    [ -e "$pf" ] || continue
    # ONE LOOKUP: a PRD is found by its file name, <id>-<slug>.md, as the creating scripts find it (lib/card-head.sh kit_prd_file),
    # so a ticket's prd: or changes_prd: reaches the same file here as at its mint, whatever the file's own id: line says.
    m_pid="$(basename "$pf" .md | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+)-.*$/\1/p')"; [ -n "$m_pid" ] || continue
    m_pend="$(kit_card_list "$pf" pending_changes | tr '\n' ' ')"; m_pend="${m_pend% }"
    m_chg="$(awk '/^## Changes[ \t]*$/ { on = 1; next } /^## / { on = 0 } on && /^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / { n++; t = $3 } END { print n + 0, t }' "$pf" 2>/dev/null || true)"
    m_nchg="${m_chg%% *}"; m_last="${m_chg#* }"; [ "$m_last" != "$m_chg" ] || m_last=""
    case "$m_nchg" in ''|*[!0-9]*) m_nchg=0 ;; esac
    m_on=0; { [ -n "$m_pend" ] || [ "$m_nchg" -gt 0 ]; } && m_on=1
    m_lat=""; m_latfull=""
    if [ "$m_on" -eq 1 ]; then
      m_lat="$(kit_prd_version "$REPO_ROOT" "$m_rev" "requirements/${pf##*/}")"
      m_commit "$m_lat"; m_latfull="$m_c"
      m_hist[m_k]="$(kit_prd_commits "$REPO_ROOT" "$m_rev" "requirements/${pf##*/}")" || m_hist[m_k]=unread
    fi
    m_tab="${m_tab}${m_tab:+
}$m_pid|${pf##*/}|$m_on|$m_lat|$m_latfull|$m_pend|$m_nchg|$m_last|$m_k"
    m_k=$((m_k+1))
  done
  for col in $m_open_cols; do
    m_i=0; cb_col_cards "$col"
    while IFS=$'\037' read -r m_tid m_cp m_prd m_pin; do
      [ "$m_i" -lt "${#CB_COL_CARDS[@]}" ] || continue
      f="${CB_COL_CARDS[$m_i]}"; m_i=$((m_i+1))
      [ -n "$m_tid" ] || m_tid="$(basename "$f" .md)"
      if [ -n "$m_cp" ]; then
        m_row "$m_cp"
        if [ -n "$m_rid" ]; then
          case " $m_rpend " in *" $m_tid "*) ;; *) m_trail_add "      ⚠ $m_tid is an open change ticket against $m_cp, which does not list it in pending_changes: — add it there ($m_rfile)" ;; esac
        fi
        continue
      fi
      case "$m_prd" in ""|none|None|NONE|n/a) continue ;; esac
      m_row "$m_prd"
      [ "${m_ron:-0}" = 1 ] && [ -n "$m_rlat" ] || continue
      m_pinfull=""; [ -z "$m_pin" ] || { m_commit "$m_pin"; m_pinfull="$m_c"; }
      if [ -z "$m_pin" ]; then
        m_trail_add "      ⚠ $m_tid names $m_prd and no prd_at: — set it to the PRD commit its ACs are checked against (now $m_rlat)"
      elif [ -z "$m_pinfull" ]; then
        if [ -s "$(kit_shallow_file "$REPO_ROOT")" ]; then
          m_trail_add "      ⚠ $m_tid's prd_at: $m_pin is not a commit this clone has, and the clone is shallow, so it may be older than the history here — deepen it (git fetch --unshallow) or set it to a PRD commit ($m_prd is at $m_rlat)"
        else
          m_trail_add "      ⚠ $m_tid's prd_at: $m_pin is not a commit this repository has — set it to a PRD commit ($m_prd is at $m_rlat)"
        fi
      else
        m_orphan=1; case "$m_nl${m_hist[m_rk]}$m_nl" in *"$m_nl$m_pinfull$m_nl"*|"${m_nl}unread$m_nl") m_orphan=0 ;; esac   # a history git could not read accuses no pin
        if [ "$m_orphan" -eq 1 ]; then
          m_trail_add "      ⚠ $m_tid's prd_at: $m_pin is a commit that never changed $m_rfile — set it to the PRD commit its ACs are checked against ($m_prd is at $m_rlat)"
        elif [ "$m_pinfull" != "$m_rlatfull" ] && m_is_ancestor "$m_pinfull" "$m_rlatfull"; then
          m_trail_add "      ⚠ $m_tid is checked against $m_prd at $m_pin, behind the PRD's latest version $m_rlat — read the ACs at $m_rlat and move prd_at:, or say why the change does not touch it"
        fi
      fi
    done <<< "$(kit_card_rows 'id changes_prd prd prd_at' ${CB_COL_CARDS[@]+"${CB_COL_CARDS[@]}"}; printf .)"
  done
  while IFS='|' read -r m_rid m_rfile m_ron m_rlat m_rlatfull m_rpend m_rn m_rlast m_rk; do
    [ -n "$m_rid" ] || continue
    for m_tid in $m_rpend; do
      m_seen=0
      for col in $m_open_cols $m_landed_cols; do
        for f in "$CB_TREE/progress/$col/$m_tid".md "$CB_TREE/progress/$col/$m_tid"-*.md; do
          [ -e "$f" ] || continue
          m_seen=1
          case " $m_landed_cols " in *" $col "*) m_trail_add "      ⚠ $m_rid lists $m_tid in pending_changes:, but that ticket is in $col/ — remove it there; if it landed, add its line under ## Changes" ;; esac
        done
      done
      [ "$m_seen" -eq 1 ] || m_trail_add "      ⚠ $m_rid lists $m_tid in pending_changes:, but no card of that id is in any column — remove it there, or find the card it named"
    done
    # not yet built: the last change has landed, and no landed ticket's pin is at or after the PRD's latest commit
    [ "$m_rn" -gt 0 ] && [ -n "$m_rlast" ] && [ -n "$m_rlatfull" ] || continue
    if [ -z "$m_landed" ]; then   # the landed cards' (PRD, pin) pairs, read once, and only when some PRD has a landed change
      m_landed="-"
      for col in qa_complete done; do
        cb_col_cards "$col"
        while IFS=$'\037' read -r m_prd m_pin; do
          [ -n "$m_pin" ] || continue
          m_commit "$m_pin"
          case "$m_nl$m_landed$m_nl" in *"$m_nl$m_prd|$m_c$m_nl"*) ;; *) m_landed="$m_landed$m_nl$m_prd|$m_c" ;; esac
        done <<< "$(kit_card_rows 'prd prd_at' ${CB_COL_CARDS[@]+"${CB_COL_CARDS[@]}"})"
      done
    fi
    m_built=0
    while IFS='|' read -r m_lp m_lc; do
      [ "$m_lp" = "$m_rid" ] && [ -n "$m_lc" ] || continue
      { [ "$m_lc" = "$m_rlatfull" ] || m_is_ancestor "$m_rlatfull" "$m_lc"; } && m_built=1
    done <<< "$m_landed"
    [ "$m_built" -eq 1 ] || m_trail_add "      · $m_rid: change $m_rlast landed (PRD at $m_rlat); no landed ticket is checked against it yet — not yet built"
  done <<< "$m_tab"
fi
KIT_CARD_FAIL_FILE="$m_kcf_saved"
if ! command -v kit_card_field >/dev/null 2>&1; then
  echo "[m] PRD coverage (reports only — a card without a PRD is legal and never changes the verdict below unless it could not run): THIS CHECK DID NOT RUN — scripts/lib/card-field.sh is missing or did not load  (skipped) — $(cb_src)"
elif [ -n "$m_cols" ] && cb_rd_dead; then
  echo "[m] PRD coverage (reports only — a card without a PRD is legal and never changes the verdict below unless it could not run): THIS CHECK DID NOT RUN — no count was taken, the reason follows  (not measured) — $(cb_src)"
  cb_rd_say "      "
elif [ -z "$m_cols" ]; then
  echo "[m] PRD coverage (reports only — a card without a PRD is legal and never changes the verdict below unless it could not run): no landed column in this source  (skipped) — $(cb_src)"
else
  echo "[m] PRD coverage (reports only — a card without a PRD is legal and never changes the verdict below unless it could not run): $m_na of $m_total landed issue(s) carry prd: n/a; $m_noreason of those give no prd_reason; $m_neither give neither a prd: nor a prd_reason: ($m_cols) — $(cb_src)"
  if [ "$m_neither" -gt 0 ]; then
    echo "      ⚠ $m_neither landed issue(s) name no PRD and give no reason: $m_neither_ids"
  fi
fi
[ -z "$m_trail" ] || printf '%s\n' "$m_trail"
# END prd-coverage arm

# BEGIN kit-feedback arm — `process/MANUAL.md` § Kit feedback
# ---------------------------------------------------------------------------
# (n) KIT-FEEDBACK LINE — under `kit-feedback: auto` (a missing setting reads as auto), whether the
#      NEWEST dated `## Log` entry (the last `### ` or `## ` dated heading before § Log ends; its line is
#      printed, and dated headings left after an undated `## ` are named) ends with a `kit-feedback:` OR a `kit-finding:` line — a
#      dispatched leg's own entry correctly carries only the latter (MANUAL § Kit feedback, M1;
#      the orchestrator writes `kit-feedback:` at M4). Reported, never refused: the line records
#      that the questions were asked, not that the answers are true, so a gate would only teach
#      seats to write it. `manual` and `off` write no line, so there is nothing to check.
#      Removable: delete this block, BEGIN to END, with the rest of that section's lines.
# ---------------------------------------------------------------------------
echo
echo "[n] kit-feedback line (reports only — a missing line is reported, never refused, and never changes the verdict below unless it could not run) — $(cb_src):"
n_set=""
cb_rd_begin
[ -f "$CB_TREE/PROJECT.md" ] && n_set="$(cb_awk 'match($0, /^[[:space:]]*[-*+][[:space:]]*[`"*_]*kit-feedback[`"*_]*:[`"*_[:space:]]*[A-Za-z]+/) {
    v = substr($0, RSTART, RLENGTH); sub(/.*:[^A-Za-z]*/, "", v); print tolower(v); exit }' "$CB_TREE/PROJECT.md" 2>/dev/null || true)"
if cb_rd_dead; then
  cb_rd_say "      "
else
case "$n_set" in
  manual|off)
    echo "      kit-feedback: $n_set — not checked (no capture moment fires, and no line is written, under $n_set)" ;;
  auto|"")
    [ -n "$n_set" ] || echo "      kit-feedback: none declared in PROJECT.md — read as auto"
    if [ ! -f "$CB_TREE/progress.md" ]; then
      echo "      no progress.md in this source  (skipped — nothing to check)"
    elif [ -z "${KIT_LOG_HEADING_ERE:-}" ]; then
      echo "      ⚠ THIS CHECK DID NOT RUN — ${CB_LIVED_LIB_ERR:-scripts/lib/lived-probe.sh declares no KIT_LOG_HEADING_ERE}, and that file declares the '## Log' heading, so the verdict below is not clean  (nothing was checked, which is not a pass)"
      drift=1
    else
      # The NEWEST dated entry: the last dated `### ` (or `## `) block in § Log (entries are appended). The first
      # line out is <its line>|<dated headings after § Log ends>|<the last of them>|<the ending line>|<its text>.
      n_entry="$(cb_awk -v re="$KIT_LOG_HEADING_ERE" -v dh="$CB_LOG_DATED_H2" '
          function dated() { return $0 ~ /^###[[:space:]]+[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ || $0 ~ dh }
          !inlog && !done && $0 ~ re { inlog = 1; next }
          inlog && /^##[[:space:]]/ && $0 !~ dh { inlog = 0; done = 1; endl = NR; endh = $0; next }
          inlog && dated() { buf = ""; have = 1; at = NR }
          inlog && have { buf = buf $0 "\n" }
          done && dated() { after++; last = NR }
          END { printf "%d|%d|%d|%d|%s\n%s", at, after, last, endl, endh, buf }' "$CB_TREE/progress.md" 2>/dev/null || true)"
      IFS='|' read -r n_at n_after n_last n_endl n_endh <<< "${n_entry%%$'\n'*}"
      case "$n_entry" in *$'\n'*) n_entry="${n_entry#*$'\n'}" ;; *) n_entry="" ;; esac
      if cb_rd_dead; then
        cb_rd_say "      "
      elif [ -z "$n_entry" ]; then
        echo "      no session entry yet — nothing to check"
      else
        n_head="$(printf '%s\n' "$n_entry" | sed -n '1s/^###*[[:space:]]*//p')"
        # A DISPATCHED LEG'S OWN ENTRY correctly carries `kit-finding:`, never `kit-feedback:`
        # (MANUAL § Kit feedback, M1: "A dispatched leg writes no entry. It puts one
        # `kit-finding: …` line…"; the ORCHESTRATOR writes `kit-feedback:` at M4). Either line
        # shape on the newest entry answers this check — a leg's `kit-finding:`-only entry is not
        # a missing line, it is the documented shape for that seat.
        n_line="$(printf '%s\n' "$n_entry" | grep -E '^[[:space:]]*([-*][[:space:]]+)?`?(kit-feedback|kit-finding):' | tail -n 1 || true)"
        if [ -n "$n_line" ]; then
          n_line="$(printf '%s' "$n_line" | sed -E 's/^[[:space:]]*([-*][[:space:]]+)?`?//; s/`[[:space:]]*$//')"
          echo "      newest entry at progress.md:$n_at ($n_head): $n_line"
        else
          echo "      ⚠ the newest session entry at progress.md:$n_at ($n_head) has no kit-feedback: (or, from a dispatched leg, kit-finding:) line — the session-close questions (MANUAL § Kit feedback, M2) end with one"
        fi
      fi
      if ! cb_rd_dead && [ "${n_after:-0}" -gt 0 ]; then
        echo "      note: $n_after dated heading(s) after '$n_endh' at progress.md:$n_endl (the last at progress.md:$n_last) are outside § Log, which ends at that undated '## ' heading here, in [c] and at the same Log boundary as ./scripts/archive-progress.sh; if they are session entries, move that section below them"
      fi
    fi ;;
  *)
    echo "      ⚠ kit-feedback: '$n_set' in PROJECT.md is not auto, manual or off — not checked" ;;
esac
fi
# END kit-feedback arm

# BEGIN kit-upgrade arm — `process/KIT-RELEASE-NOTES.md` § How to upgrade an adopted project
# ---------------------------------------------------------------------------
# (o) KIT UPGRADE — the tree's process/KIT-VERSION and its form, and, while the upgrade checklist
#      exists, how many of its items are unmarked. Reported, never refused: deferring an upgrade
#      while a leg is in flight is legal, and the checklist is the deferral's record. Its path is
#      read from scripts/kit-upgrade.sh, which writes it. With none on the trunk it says an absent
#      checklist is not an absent duty, and that it reads the trunk, so an upgrade not yet landed is
#      unseen here ([f1] lists it).
#      Removable: delete this block, BEGIN to END, with the rest of that section's lines.
# ---------------------------------------------------------------------------
echo
echo "[o] kit upgrade (reports only; never changes the verdict below) — $(cb_src):"
o_v="$(sed -n '1{s/[[:space:]]*$//;p;}' "$CB_TREE/process/KIT-VERSION" 2>/dev/null || true)"
if [ -z "$o_v" ]; then
  echo "      process/KIT-VERSION absent in this source  (skipped)"
elif [[ "$o_v" =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9a-f]+$ ]]; then
  echo "      KIT-VERSION: $o_v — a build between releases, after ${o_v%%+*} (process/KIT-RELEASE-NOTES.md § How versions work)"
elif [[ "$o_v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "      KIT-VERSION: $o_v — a release"
else
  echo "      ⚠ KIT-VERSION: '$o_v' is neither X.Y.Z nor X.Y.Z+<tree> (process/KIT-RELEASE-NOTES.md § How versions work)"
fi
o_cl="$(sed -n "/^UPGRADE_CHECKLIST='[^']*'\$/{s/^UPGRADE_CHECKLIST='\([^']*\)'\$/\1/p;q;}" "$REPO_ROOT/scripts/kit-upgrade.sh" 2>/dev/null || true)"
if [ -z "$o_cl" ]; then
  echo "      THE CHECKLIST PART DID NOT RUN — scripts/kit-upgrade.sh is absent or declares no UPGRADE_CHECKLIST, and that line names the checklist  (skipped)"
elif [ ! -f "$CB_TREE/$o_cl" ]; then
  echo "      $o_cl: none on the trunk — no checklist does not mean no duty: a release you hold that is newer than KIT-VERSION is applied now (process/contracts/kit-upgrade.md § 2). An upgrade committed locally and not pushed is not seen here; [f1] lists it."
  # An upgrade staged in THIS checkout and not on the trunk: the staging directory is the new kit's copies awaiting the checklist, the checklist
  # is written last (a run killed before it is finished by running the new kit's script again), and neither is the trunk's to show.
  o_wt_cl="$REPO_ROOT/$o_cl"
  if [ -f "$o_wt_cl" ]; then
    o_wt_open="$(grep -c '^- \[ \]' "$o_wt_cl" 2>/dev/null || true)"; o_wt_done="$(grep -c '^- \[[xXk]\]' "$o_wt_cl" 2>/dev/null || true)"
    echo "      ⚠ an upgrade is staged in THIS checkout and is not on the trunk: $o_cl has ${o_wt_open:-0} of $(( ${o_wt_open:-0} + ${o_wt_done:-0} )) item(s) unmarked — mark each, then ./scripts/kit-upgrade.sh --finish --into . ; a session with no operator cannot run kit-upgrade.sh (the unattended profile does not allow it): file the ask rather than skip it"
  elif [ -n "$CB_STAGE_DIR" ] && [ -d "$REPO_ROOT/$CB_STAGE_DIR" ]; then
    echo "      ⚠ an upgrade is staged in THIS checkout ($CB_STAGE_DIR/) and is not on the trunk, with no checklist written: a first run was killed before it wrote one — run the NEW kit's scripts/kit-upgrade.sh --into . again and it finishes itself; a session with no operator cannot run it (the unattended profile does not allow it): file the ask rather than skip it"
  fi
else
  o_t="$(sed -n '/^target:/{s/^target:[[:space:]]*//;p;q;}' "$CB_TREE/$o_cl" 2>/dev/null || true)"
  o_open="$(grep -c '^- \[ \]' "$CB_TREE/$o_cl" 2>/dev/null || true)"
  o_done="$(grep -c '^- \[[xXk]\]' "$CB_TREE/$o_cl" 2>/dev/null || true)"   # [k] is an item kept as it is, on purpose (kit-upgrade.sh --finish)
  o_all=$(( ${o_open:-0} + ${o_done:-0} ))
  if [ "${o_open:-0}" -gt 0 ]; then
    echo "      ⚠ $o_cl: the upgrade to ${o_t:-<no target line>} is open — ${o_open} of $o_all item(s) unmarked; do each and mark it \`- [x]\` (\`- [k]\`: a merge item whose file you keep as it is), then ./scripts/kit-upgrade.sh --finish --into ."
  else
    echo "      ↳ $o_cl: the upgrade to ${o_t:-<no target line>} has every item marked ($o_all) — finish it: ./scripts/kit-upgrade.sh --finish --into ."
  fi
fi
# END kit-upgrade arm

# ---------------------------------------------------------------------------
# (p) CORPUS FORWARD-REFERENCE INTEGRITY — requirements/CORPUS.md's manifest `Status` column.
#     It DECIDES the verdict, on the same footing as [l]: each finding is single-ended (the
#     marker or the row is wrong, no second party). The check is lib/board-properties.sh's
#     kit_bp_corpus, the one implementation a landing also calls; it names its three findings.
#     "Day one has closed" is NOT re-derived: it is arm [g]'s own G_GRADUATION_COMPLETE, set only
#     in [g]'s COMPLETE branch, passed in so this arm and [g] can never disagree.
# ---------------------------------------------------------------------------
CORPUS_FILE="${CORPUS_FILE:-requirements/CORPUS.md}"   # relative to the repository root
echo
echo "[p] CORPUS forward-reference integrity ($CORPUS_FILE) — $(cb_src):"
if cb_bp_loaded; then
  cb_bp_run kit_bp_corpus "$CB_TREE" "$G_GRADUATION_COMPLETE"
  [ "$KIT_BP_NHITS" -eq 0 ] || drift=1
else
  cb_bp_missing
fi
# END corpus forward-reference arm

# ---------------------------------------------------------------------------
# (q) DECLARED-REGISTER ENTRY SHAPE (requirements/DECISIONS.md's own rule, "Every entry is exactly
#     three things"): a SHAPE lint, not an amendment-count threshold. The check is
#     lib/board-properties.sh's kit_bp_register_shape, the one implementation a landing also
#     calls. Reports only here — it never changes the verdict below, the same footing as
#     [k]/[m]/[n]/[o]: a judgement about wording, and a project may have a good reason for a shape
#     this arm has not seen. A landing that changes a register refuses a SHAPE finding it
#     introduces. The two readings that need history or judgement — a Ruling changed with no stamp,
#     a Findings list that collided — are named here, over the same window as [e], and are never
#     refused at a landing: a changed ruling is not a defect until a reader says the change was
#     substantive, and nothing keys such a finding to a line a branch introduced.
# ---------------------------------------------------------------------------
echo
echo "[q] Declared-register entry shape (reports only; a landing refuses a shape finding it introduces) — $(cb_src):"
if cb_bp_loaded; then
  if [ -n "$CB_DEFAULT_RUN" ]; then
    KIT_BP_HIST_NOTE="Ruling changes are not read here: ./scripts/check-board.sh --full reads each register's history"
  else
    KIT_BP_HIST_REPO="$REPO_ROOT"
    if [ -n "$CB_RULE_EPOCH" ]; then KIT_BP_HIST_RANGE="$CB_RULE_EPOCH..$CB_RULE_REV"; else KIT_BP_HIST_RANGE="$CB_RULE_REV"; fi
  fi
  cb_bp_run kit_bp_register_shape "$CB_TREE"
  KIT_BP_HIST_REPO=""; KIT_BP_HIST_RANGE=""; KIT_BP_HIST_NOTE=""
else
  cb_bp_missing
fi
# END register-shape arm

# ---------------------------------------------------------------------------
# (r) DECLARED REVERSE COVERAGE — arm (l) walks FROM a citing surface TO the register; this walks
#     the other way: a LIVE register entry that CONSTRAINS a PRD but that PRD never cites
#     (`pm.md`'s fork/fact rule). Keyed as "cited BY THE PRD it constrains", not "cited anywhere".
#     An entry marked CROSS_CUTTING_MARKER (`[cross-cutting]`, at the head of its Ruling field) is
#     exempt, and one named in the `forks:` of a card whose `prd:` is `n/a` is anchored there. The check is lib/board-properties.sh's kit_bp_reverse_coverage, the one
#     implementation a landing also calls.
#     REPORT ONLY here, like (k)/(m)/(n)/(o)/(q): this arm cannot tell "not this PRD's domain"
#     from "missed" for an entry that is neither cited, nor marked exempt, nor anchored, so it never sets
#     `drift`. A landing that changes `requirements/` refuses an entry it newly leaves uncited.
# ---------------------------------------------------------------------------
echo
echo "[r] Declared reverse coverage — a PRD cites the entry that constrains it, it is \`[cross-cutting]\`, or a lite card's forks: names it (reports only; a landing refuses a finding it introduces) — $(cb_src):"
if cb_bp_loaded && [ -z "$PRD_SURFACE" ]; then
  echo "      – PRD_PREFIX is not readable in this source's scripts/config.sh, so there is no PRD surface to read — this arm did not run  (skipped)"
elif cb_bp_loaded; then
  cb_bp_run kit_bp_reverse_coverage "$CB_TREE"
else
  cb_bp_missing
fi
# END reverse-coverage arm

# ---------------------------------------------------------------------------
# (s) MODEL PINS VS THE LADDER — each leaf-worker pin's model and effort against its class's
#     ladder cell, or, where that cell is unfilled, against scripts/set-models.sh's record of what
#     it last wrote (.claude/model-pins.record). The check is lib/model-pins.sh's kit_model_drift.
#     Reports only, like [k]/[m]/[n]/[o]/[q]/[r]: a project may pin a class apart from its ladder
#     row on purpose. Cannot see: a model set by a launch flag or a session toggle, which no file
#     shows; or a hand edit on a tree where the ladder is unfilled and set-models.sh never ran.
# ---------------------------------------------------------------------------
echo
echo "[s] Model pins vs the ladder, or vs set-models.sh's record (reports only) — $(cb_src):"
if ! command -v kit_model_drift >/dev/null 2>&1; then
  echo "      – scripts/lib/model-pins.sh is missing or did not load — this arm did not run  (skipped)"
elif ! kit_model_drift "$CB_TREE"; then
  echo "      – no .claude/ with roles/orchestrator.md in this source  (skipped)"
else
  kit_model_blank_rows "$CB_TREE"
fi
# END model-pins arm

# ---------------------------------------------------------------------------
# (t) ANSWERED QUESTIONS NOT RECONCILED — a question file in the channel PROJECT.md declares
#     (lib/pm-field.sh's kit_pm_channel_token, the reader scripts/ask.sh writes through) that carries
#     an `**Answer` block below its own `**To answer:**` line (lib/pm-field.sh's kit_answer_present; an
#     `**Answer` line inside the question's text is no answer) and whose path no register file cites AFTER the answer: a register commit
#     that wrote a line naming the path (a line it ADDED, so moving the path between fields of one
#     entry counts and only deleting it does not) must descend from (or be) the commit that added the
#     `**Answer` block, compared by ancestry, never by timestamp. A ruling that named the file before it
#     was answered does not reconcile it, and an answer whose commit is not in history counts as
#     unreconciled.
#     History is read from the same ref as the rest of the arm; where none is readable (a tree with no
#     commit, or the ref missing) any citation counts and the arm says so. Each finding names the card the
#     question parks (its `**Parks card:**` line), else says none is named. A v2 question (process/contracts/ask.md
#     § 5a) is read per point: each answered point is listed as `<path>#P<n>` with the cards parked on it, and is
#     reconciled by a register line citing `<path>#P<n>` (the bare path when it has one point) at or after the
#     commit that answered that point; an ambiguous answer, a header naming another id, a block appended with
#     no id and a point answered `<…>` (read as an unfilled placeholder) are named for the principal to fix. A v1 file (no id) is read as above. Reports only, like
#     [k]/[m]/[n]/[o]/[q]/[r]/[s]: the owner is the Orchestrator's PM-hat leg, not this report. A
#     channel that is one file holds several questions and no answer can be tied to one of them: the
#     arm says so and lists nothing. Findings are single `⚠` lines so they survive the session-start
#     hook's byte budget.
#     Removable: delete this block, BEGIN to END.
# ---------------------------------------------------------------------------
echo
echo "[t] Answered, not reconciled (reports only; never changes the verdict below unless it could not run) — $(cb_src):"
t_pm="$CB_TREE/PROJECT.md"
t_line=""; t_tok=""; t_dir=""; t_skip=""; t_dead=""; t_nolib=""
cb_rd_begin
if ! command -v kit_pm_field >/dev/null 2>&1 || ! command -v kit_pm_channel_token >/dev/null 2>&1 || ! command -v kit_pm_channel_dir >/dev/null 2>&1 || ! command -v kit_answer_present >/dev/null 2>&1 || ! command -v kit_question_is_v2 >/dev/null 2>&1; then
  t_nolib=1
elif [ ! -f "$t_pm" ]; then
  t_skip="no PROJECT.md in this source, so no channel is declared"
else
  t_line="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$t_pm")" || cb_rd_note "the reader of $t_pm exited non-zero"
  if cb_rd_dead; then
    t_dead=1
  elif kit_pm_blank "$t_line"; then
    t_skip="PROJECT.md declares no channel"
  else
    t_tok="$(kit_pm_channel_token "$t_line")"
    t_rc=0; t_why="$(kit_pm_channel_dir "$CB_TREE" "$t_tok")" || t_rc=$?
    if [ "$t_rc" -eq 0 ]; then t_dir="$t_why"; else t_skip="$t_why"; fi
  fi
fi
if [ -n "$t_nolib" ]; then
  echo "      ⚠ THIS CHECK DID NOT RUN — scripts/lib/pm-field.sh, the reader it shares with ask.sh, did not load, so no question was read and the verdict below is not clean  (nothing was checked, which is not a pass)"
  drift=1
elif [ -n "$t_dead" ]; then
  cb_rd_say "      "
elif [ -n "$t_skip" ]; then
  echo "      – $t_skip  (skipped)"
else
  t_regs=""; t_reg_names=""
  while IFS='|' read -r t_rpath _t_mark _t_shape; do
    [ -n "$t_rpath" ] || continue
    t_reg_names="${t_reg_names:+$t_reg_names, }$t_rpath"
    [ -f "$CB_TREE/$t_rpath" ] && t_regs="${t_regs:+$t_regs$'\n'}$t_rpath"
  done <<T_REGS
$REGISTERS
T_REGS
  t_href=""
  if [ -n "$CB_REF" ]; then t_href="$CB_REF"
  elif git -C "$REPO_ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then t_href="HEAD"; fi
  [ -n "$t_href" ] || echo "      – no commit history is readable in this source: a register citation counts wherever it sits, including one written before the answer"
  # A v2 question (process/contracts/ask.md § 5a) is read by kit_question_is_v2, the test kit_answer_present makes.
  t_v2() { kit_question_is_v2; }
  # The points a question's text (stdin) answers, one a line: a v2 file's answered P<n> (kit_answer_state), a v1 file's `1` (kit_answer_present, as before).
  t_aset() {
    local in; in="$(cat)"
    if printf '%s\n' "$in" | t_v2; then printf '%s\n' "$in" | kit_answer_state | awk -F'\t' '$2 == "answered" { print $1 }'
    else printf '%s\n' "$in" | kit_answer_present; fi
  }
  # t_more <set> <set>: 0 when the first holds a point the second does not.
  t_more() {
    local x
    while IFS= read -r x; do
      [ -n "$x" ] || continue
      case $'\n'"$2"$'\n' in *$'\n'"$x"$'\n'*) ;; *) return 0 ;; esac
    done <<T_SET
$1
T_SET
    return 1
  }
  # hit(): a line naming p; with d=1, p not followed by a digit, so `<path>#P1` is no citation of `<path>#P12`.
  T_HIT='function hit(s,   i, r) { if (!d) return index(s, p); while ((i = index(s, p)) > 0) { r = substr(s, i + length(p), 1); if (r !~ /[0-9]/) return 1; s = substr(s, i + length(p)) } return 0 }'
  # t_cites <token> <d> <answer commit>: 0 when a register cites <token> in a line that a commit which is, or descends from, the answer's commit added.
  t_cites() {
    local tok="$1" d="$2" t_ans="$3" t_rpath t_c t_re
    t_re="$(printf '%s' "$tok" | sed 's/[][\\.*^$+?(){}|]/\\&/g')"
    while IFS= read -r t_rpath; do
      [ -n "$t_rpath" ] || continue
      if [ "$d" = 1 ]; then LC_ALL=C awk -v p="$tok" -v d=1 "$T_HIT"' hit($0) { f = 1; exit } END { exit !f }' "$CB_TREE/$t_rpath" 2>/dev/null || continue
      else grep -qF -- "$tok" "$CB_TREE/$t_rpath" 2>/dev/null || continue; fi
      [ -n "$t_href" ] || return 0
      [ -n "$t_ans" ] || continue
      while IFS= read -r t_c; do
        [ -n "$t_c" ] || continue
        if git -C "$REPO_ROOT" merge-base --is-ancestor "$t_ans" "$t_c" 2>/dev/null; then return 0; fi
      done <<T_COMMITS
$(git -C "$REPO_ROOT" log -G"$t_re" -p -U0 --no-color --format='commit %H' "$t_href" -- "$t_rpath" 2>/dev/null \
    | CB_RD_WHAT="the history of $t_rpath for $tok" cb_awk -v p="$tok" -v d="$d" -v hdr="+++ b/$t_rpath" "$T_HIT"' /^commit [0-9a-f]+$/ { h = $2; next } $0 == hdr { next } /^\+/ && index($0, p) && hit($0) { print h }' | sort -u)
T_COMMITS
    done <<T_CITES
$t_regs
T_CITES
    return 1
  }
  # t_parks <file, or - for stdin> [P<n>]: the cards its `**Parks card:**` lines above `**Question:**` park on that point (every line, with no point given), comma-joined.
  t_parks() {
    { if [ "$1" = - ]; then cat; else cat -- "$1"; fi; } | tr -d '\r' | LC_ALL=C awk -v k="${2:-}" '/^\*\*Question:\*\*/ { exit } /^\*\*Parks card:\*\*/ { s = $0; sub(/^\*\*Parks card:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s)
      c = s; sub(/[ \t].*/, "", c); r = substr(s, length(c) + 1); gsub(/^[ \t]+/, "", r)
      if (k == "" || r == "" || r == "(" k ")") o = o (o == "" ? "" : ", ") (k == "" || r != "(" k ")" && r != "" ? s : c) } END { print o }'
  }
  # A v2 question, read per point: each answered point is reconciled by a register line citing `<path>#P<n>` (the bare path when it has one point) at or after
  # the commit that answered THAT point; an ambiguous answer, a header naming another id and a block appended with no id are named, for the principal to fix.
  t_v2_report() {
    local f="$1" rel="$2" st k s n qid hid cards amb="" open=0 ans=0 tok d cm k2
    st="$(kit_answer_state "$f" 2>/dev/null)" || { cb_rd_note "the answer reader exited non-zero on $rel"; return 0; }
    n="$(printf '%s\n' "$st" | awk 'NF' | wc -l | tr -d ' ')"
    qid="$(tr -d '\r' < "$f" | LC_ALL=C awk '/^\*\*Question id:\*\*/ { s = $0; sub(/^\*\*Question id:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s); print s; exit }')"
    hid="$(tr -d '\r' < "$f" | LC_ALL=C awk '/^\*\*To answer:\*\*/ { h = "" } /^\*\*Answer/ { h = $0 } END { print h }')"
    cards="$(t_parks "$f")"
    case $'\n'"$st" in *$'\t'wrong-id*)
      echo "      ⚠ $rel — card: ${cards:-no card named} — its answer block answers another question (its header does not name this file's id, $qid), so it answers nothing here: the principal fills the block whose header ends \`to $qid\`"
      t_fix=$((t_fix + 1)); return 0 ;;
    esac
    while IFS=$'\t' read -r k s; do
      case "$s" in ambiguous) amb="${amb:+$amb, }$k" ;; answered) ans=$((ans + 1)) ;; open) open=$((open + 1)) ;; esac
    done <<T_ST
$st
T_ST
    # An open point whose line holds a `<…>` other than the block's own `<yes | no | your words>`: a lowercase one is the blank's
    # shape (kit_pm_blank), so `P1: <no>` reads open where its writer meant an answer. Named for the principal; never read as answered.
    while IFS=$'\t' read -r k s; do
      [ -n "$k" ] || continue
      case $'\n'"$st"$'\n' in *$'\n'"$k"$'\t'open$'\n'*) ;; *) continue ;; esac
      if [ "$n" -eq 1 ]; then tok="$rel"; k2="$cards"; else tok="$rel#$k"; k2="$(t_parks "$f" "$k")"; fi
      echo "      ⚠ $tok — card: ${k2:-no card named} — its answer \`$s\` is read as an unfilled placeholder (a lowercase \`<…>\` is the blank's shape), so the point is open: the principal writes the answer without the angle brackets"
      t_fix=$((t_fix + 1))
    done <<T_PH
$(tr -d '\r' < "$f" | LC_ALL=C awk '/^\*\*To answer:\*\*/ { h = 0; o = "" } /^\*\*Answer/ { h = 1; o = ""; next } h && match($0, /^[ \t]*P[0-9]+:[ \t]*/) { k = substr($0, 1, RLENGTH); gsub(/[ \t:]/, "", k); s = substr($0, RLENGTH + 1); sub(/[ \t]+$/, "", s); if (s ~ /^<.*>$/ && s != "<yes | no | your words>") o = o k "\t" s "\n" } END { printf "%s", o }')
T_PH
    if [ "$ans" -eq 0 ] && [ -z "$amb" ]; then
      case "${hid#\*\*Answer}" in *"**"*)
        case "$hid" in *" to $qid"*) : ;; *)
          echo "      ⚠ $rel — card: ${cards:-no card named} — its last **Answer block names no question id, so it is not read and every point is open: the principal fills the answer block above, the one ask.sh wrote, whose header names the question's id, moving the answer into its \`P<n>:\` lines"
          t_fix=$((t_fix + 1)) ;;
        esac ;;
      esac
      return 0
    fi
    if [ -n "$amb" ]; then
      echo "      ⚠ $rel — card: ${cards:-no card named} — ambiguous for $amb: its answer block holds text on no point's line, and the question has $n points; the principal must answer per point, one \`P<n>:\` line each"
      t_fix=$((t_fix + 1))
    fi
    # The commit that answered each point: the first, oldest first, whose copy answers it (every commit of the file: filling a point's line changes no `**Answer` line).
    local firsts=""
    if [ -n "$t_href" ]; then
      while IFS= read -r cm; do
        [ -n "$cm" ] || continue
        while IFS= read -r k2; do
          [ -n "$k2" ] || continue
          case $'\n'"$firsts" in *$'\n'"$k2 "*) ;; *) firsts="$firsts"$'\n'"$k2 $cm" ;; esac
        done <<T_PTS
$(git -C "$REPO_ROOT" show "$cm:$rel" 2>/dev/null | kit_answer_state | awk -F'\t' '$2 == "answered" { print $1 }')
T_PTS
      done <<T_ANSC
$(git -C "$REPO_ROOT" log --reverse --format=%H "$t_href" -- "$rel" 2>/dev/null)
T_ANSC
    fi
    while IFS=$'\t' read -r k s; do
      [ "$s" = answered ] || continue
      if [ "$n" -eq 1 ]; then tok="$rel"; d=0; else tok="$rel#$k"; d=1; fi
      cm="$(printf '%s\n' "$firsts" | awk -v k="$k" '$1 == k { print $2; exit }')"
      t_cites "$tok" "$d" "$cm" && continue
      if [ "$n" -eq 1 ]; then
        echo "      ⚠ $rel — card: ${cards:-no card named} — answered, ${t_reg_names} does not cite it since the answer"
      else
        k2="$(t_parks "$f" "$k")"
        echo "      ⚠ $tok — card: ${k2:-no card named} — answered, ${t_reg_names} does not cite $tok since the answer"
      fi
      t_found=$((t_found + 1))
    done <<T_ST
$st
T_ST
  }
  t_read=0; t_found=0; t_fix=0
  for t_f in "$CB_TREE/$t_dir"/*-ask.md; do
    [ -f "$t_f" ] || continue
    t_read=$((t_read + 1))
    t_rel="$t_dir/${t_f##*/}"
    if t_v2 < "$t_f"; then t_v2_report "$t_f" "$t_rel"; continue; fi
    t_has="$(kit_answer_present "$t_f" 2>/dev/null)" || cb_rd_note "the answer reader exited non-zero on $t_rel"
    [ -n "$t_has" ] || continue
    t_ans=""
    # The answer's commit is the first whose copy of the file holds an answer by the same reader: a line
    # of the question's own that opens `**Answer` makes no commit the answer's.
    if [ -n "$t_href" ]; then
      while IFS= read -r t_cm; do
        [ -n "$t_cm" ] || continue
        [ -n "$(git -C "$REPO_ROOT" show "$t_cm:$t_rel" 2>/dev/null | kit_answer_present)" ] || continue
        t_ans="$t_cm"; break
      done <<T_ANSC
$(git -C "$REPO_ROOT" log --reverse -G'^\*\*Answer' --format=%H "$t_href" -- "$t_rel" 2>/dev/null)
T_ANSC
    fi
    t_cites "$t_rel" 0 "$t_ans" && continue
    t_card="$(cb_awk '/^\*\*Parks card:\*\*/ { sub(/^\*\*Parks card:\*\*[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }' "$t_f" 2>/dev/null)" || t_card="unread: its reader failed"
    echo "      ⚠ $t_rel — card: ${t_card:-no card named} — answered, ${t_reg_names} does not cite it since the answer"
    t_found=$((t_found + 1))
  done
  # BEGIN local-answer scan
  # An answer this checkout holds and the trunk does not is read by nothing above: the loop reads
  # <remote>/<trunk> only. Names each, uncommitted or committed-but-unpushed, in this working tree and
  # the local trunk ref; with no such ref the arm already read the working tree.
  t_local=0; t_local_push=""; t_local_land=""
  if [ -n "$CB_REF" ]; then
    t_lref="refs/heads/$CB_TRUNK"
    t_names="$( { for t_f in "$REPO_ROOT/$t_dir"/*-ask.md; do [ -f "$t_f" ] && echo "${t_f##*/}"; done
                  git -C "$REPO_ROOT" -c core.quotePath=off ls-tree --name-only "$t_lref" -- "$t_dir/" 2>/dev/null | sed 's|.*/||' | grep -E -- '-ask\.md$' || true
                } | sort -u )"
    while IFS= read -r t_n; do
      [ -n "$t_n" ] || continue
      t_rel="$t_dir/$t_n"
      t_remote_blob="$(git -C "$REPO_ROOT" show "$CB_REF:$t_rel" 2>/dev/null || true)"
      t_rset="$(printf '%s\n' "$t_remote_blob" | t_aset)"
      t_lref_blob="$(git -C "$REPO_ROOT" show "$t_lref:$t_rel" 2>/dev/null || true)"
      t_wt_blob="$(cat "$REPO_ROOT/$t_rel" 2>/dev/null || true)"
      if t_more "$(printf '%s\n' "$t_lref_blob" | t_aset)" "$t_rset"; then t_state="committed, unpushed"
      elif t_more "$(printf '%s\n' "$t_wt_blob" | t_aset)" "$t_rset"; then
        if [ -n "$(git -C "$REPO_ROOT" status --porcelain -- "$t_rel" 2>/dev/null)" ]; then t_state="uncommitted"
        else t_state="committed on a branch other than $CB_TRUNK"; fi
      else continue; fi
      t_blob="$t_wt_blob"; [ "$t_state" != "committed, unpushed" ] || t_blob="$t_lref_blob"
      CB_RD_WHAT="the Parks card of $t_rel"
      t_card="$(printf '%s\n' "$t_wt_blob$t_lref_blob" | cb_awk '/^\*\*Parks card:\*\*/ { sub(/^\*\*Parks card:\*\*[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }')" || t_card="unread: its reader failed"
      CB_RD_WHAT=""
      # A v2 question parks a card on a point: the cards named are those of the points answered here and not on the trunk.
      if printf '%s\n' "$t_blob" | t_v2; then
        t_card=""
        while IFS= read -r t_pt; do
          [ -n "$t_pt" ] || continue
          case $'\n'"$t_rset"$'\n' in *$'\n'"$t_pt"$'\n'*) continue ;; esac
          t_card="${t_card:+$t_card, }$(printf '%s\n' "$t_blob" | t_parks - "$t_pt")"
        done <<T_PTL
$(printf '%s\n' "$t_blob" | t_aset)
T_PTL
        t_card="$(printf '%s\n' "$t_card" | awk '{ n = split($0, c, ", "); for (i = 1; i <= n; i++) if (c[i] != "" && !s[c[i]]++) o = o (o == "" ? "" : ", ") c[i]; print o }')"
      fi
      echo "      ⚠ $t_rel — card: ${t_card:-no card named} — answered but not on $CB_REF ($t_state)"
      t_local=$((t_local + 1))
      [ "$t_state" = "committed, unpushed" ] && t_local_push=1 || t_local_land=1
    done <<T_NAMES
$t_names
T_NAMES
  fi
  # END local-answer scan
  if [ -n "$t_local_land" ]; then
    echo "      Land each question file listed above (uncommitted or on another branch) as it stands before anything cites it: ./scripts/register-commit.sh --role <your role> --message \"answer recorded: <file>\" <file> (.claude/roles/orchestrator.md § An answered question is ready work)."
  fi
  if [ -n "$t_local_push" ]; then
    echo "      Push the committed ones (the operator's act: file it through ./scripts/ask.sh and carry on): git push $remote $def ([f1] above names the checkout)."
  fi
  if cb_rd_dead; then
    cb_rd_say "      "   # a dead reader makes the list above unreliable: no dispatch line over it
  elif [ "$t_found" -gt 0 ]; then
    echo "      The Orchestrator dispatches the PM-hat leg for each (.claude/roles/orchestrator.md § An answered question is ready work)."
  elif [ "$t_local" -eq 0 ] && [ "$t_fix" -eq 0 ]; then
    echo "      ✓ none: $t_read question file(s) read in $t_dir/"
  fi
fi
# END answered-question arm

# ---------------------------------------------------------------------------
# (u) UNQUOTED CARD TITLES THAT ARE NOT VALID PLAIN YAML — every card in STATUS_FOLDERS whose
#     `title:` is unquoted and holds `: ` or ` #`, ends in `:`, or starts with a YAML
#     indicator (`[ { * & ! | > % @`, a backtick, `#`, `,`, `]`, `}`, or `-` or `?` before a space).
#     The kit's own readers (lib/card-field.sh) take the line verbatim, so nothing here breaks; a tool
#     that parses a card's frontmatter as YAML would. Reports only: it is not a drift invariant, and
#     it is deliberately NOT a lib/board-properties.sh function, which a landing also runs and would
#     refuse on. Removable: delete this block, BEGIN to END.
# ---------------------------------------------------------------------------
echo
echo "[u] Card titles that are not valid plain YAML (reports only; never changes the verdict below unless it could not run) — $(cb_src):"
# BEGIN unquoted-title arm
u_found=0; u_read=0
cb_rd_begin
IFS='|' read -r -a u_cols <<< "$STATUS_FOLDERS"
for folder in ${u_cols[@]+"${u_cols[@]}"}; do
  [ -d "$CB_TREE/progress/$folder" ] || continue
  for f in "$CB_TREE/progress/$folder"/*.md; do
    [ -e "$f" ] || continue
    u_read=$((u_read + 1))
    u_why="$(cb_awk '
      /^---[[:space:]]*$/ { n++; if (n == 2) exit; next }
      n == 1 && index($0, "title:") == 1 {
        v = $0; sub(/^title:[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v)   # card-read-exempt: judges the stored text, which the quote-stripping of the reader would hide
        if (v == "" || substr(v, 1, 1) == "\"" || substr(v, 1, 1) == "\047") exit
        if (index(v, ": ") > 0) { print "contains \": \""; exit }
        if (index(v, " #") > 0) { print "contains \" #\""; exit }
        if (substr(v, length(v)) == ":") { print "ends in \":\""; exit }
        c = substr(v, 1, 1)
        if (index("[{*&!|>%@`#,]}", c) > 0 || ((c == "-" || c == "?") && (length(v) == 1 || substr(v, 2, 1) == " "))) { print "starts with \"" c "\""; exit }
        exit
      }' "$f" 2>/dev/null || true)"
    [ -n "$u_why" ] || continue
    echo "      ⚠ progress/$folder/${f##*/} — title: is not valid plain YAML ($u_why); quote it"
    u_found=$((u_found + 1))
  done
done
if cb_rd_dead; then
  cb_rd_say "      "
elif [ "$u_found" -eq 0 ]; then
  echo "      ✓ none: $u_read card(s) read"
fi
# END unquoted-title arm

# ── [v] scripts/ against process/KIT-MANIFEST: presence only, never a hash. A project's own scripts are
#    expected in the difference, so an unlisted file is named, not a ⚠; a listed file that is gone is the
#    finding, unless the manifest marks it DELETE-IF-UNUSED, which a project may delete. A member of a listed
#    pack is the kit's own whether or not it is unpacked: it is neither a finding when absent nor the project's when present.
echo
echo "[v] scripts/ against process/KIT-MANIFEST (reports only; its findings never change the verdict below unless it could not run) — $(cb_src):"
# BEGIN scripts-manifest arm
v_man="$CB_TREE/process/KIT-MANIFEST"
if [ ! -f "$v_man" ]; then
  echo "      – no process/KIT-MANIFEST in this source, so scripts/ was not compared with it  (skipped; a clone of the kit has none: ./scripts/kit-manifest.sh writes it in an unmodified clone)"
else
  cb_rd_begin
  v_listed="$(cb_awk -F'  ' -v pfx=scripts/ '!/^#/ && NF >= 2 && index($2, pfx) == 1 { print $2 "\t" (NF >= 4 ? $4 : "-") }' "$v_man" 2>/dev/null || true)"
  v_disk=""; v_on="in the working tree"; [ "$CB_SRC_KIND" != ref ] || v_on="on the trunk"
  if [ -d "$CB_TREE/scripts" ]; then
    if [ "$CB_SRC_KIND" = ref ] || [ "$CB_NO_REPO" -eq 1 ]; then
      # a checkout of the trunk, where every file and symlink is the project's, or a folder in no repository, where git has no list
      v_disk="$(cd "$CB_TREE" && find scripts \( -type f -o -type l \) 2>/dev/null)" || cb_rd_note "find exited non-zero reading scripts/"
    else
      # the working tree: git's own list (tracked, and untracked but not ignored), so a build leftover is not "the project's own"
      # -z: git quotes a name with a non-ASCII byte in the line form, and the quoted name is no path on disk
      # read as NUL records, so a name holding a newline stays one name (shown with the newline as \n)
      v_disk="$(git -C "$CB_TREE" ls-files -z --cached --others --exclude-standard -- scripts 2>/dev/null | while IFS= read -r -d '' v_p; do
        if [ -e "$CB_TREE/$v_p" ] || [ -L "$CB_TREE/$v_p" ]; then printf '%s\n' "${v_p//$'\n'/\\n}"; fi
      done)" || cb_rd_note "git ls-files exited non-zero reading scripts/"
    fi
  fi
  # The manifest holds one row per pack and none per member. A pack's members under scripts/ are the kit's own, on disk or
  # not (a project unpacks them or does not), so they are read from the pack; a pack that cannot be read is a failed reader.
  v_packed=""
  if [ -f "$CB_TREE/scripts/lib/kitpack.sh" ]; then
    read -r v_pkd v_pke <<< "$( . "$CB_TREE/scripts/lib/kitpack.sh" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
    if [ -n "${v_pkd:-}" ] && [ -n "${v_pke:-}" ]; then
      while IFS= read -r v_pk; do
        [ -n "$v_pk" ] && [ -f "$CB_TREE/$v_pk" ] || continue
        v_pn="${v_pk##*/}"; v_pn="${v_pn%."$v_pke"}"   # a pack is read under its own file's name, as pack.sh reads it
        if v_mem="$(KITPACK_EXPECT_NAME="$v_pn" sh "$CB_TREE/scripts/lib/kitpack.sh" ls "$CB_TREE/$v_pk" 2>&1 </dev/null)"; then
          v_packed="$v_packed$(printf '%s\n' "$v_mem" | sed -n 's|^[0-9]* \(scripts/.*\)$|\1|p')"$'\n'
        else
          cb_rd_note "could not read $v_pk ($(printf '%s' "$v_mem" | head -1 | cut -c1-120))"
        fi
      done <<< "$(cb_awk -F'  ' -v pfx="$v_pkd/" -v ext=".$v_pke" '!/^#/ && NF >= 2 && index($2, pfx) == 1 && substr($2, length($2) - length(ext) + 1) == ext { print $2 }' "$v_man" 2>/dev/null || true)"
    fi
  fi
  if cb_rd_dead; then
    cb_rd_say "      "
  else
    v_paths="$(printf '%s\n' "$v_listed" | cut -f1 | LC_ALL=C sort)"
    v_disk="$(printf '%s\n' "$v_disk" | LC_ALL=C sort)"
    v_packed="$(printf '%s' "$v_packed" | LC_ALL=C sort -u)"
    v_gone=0; v_unused=0; v_extra=0
    while IFS= read -r v_p; do
      [ -n "$v_p" ] || continue
      v_d="$(printf '%s\n' "$v_listed" | cb_awk -F'\t' -v p="$v_p" '$1 == p { print $2; exit }' 2>/dev/null || true)"
      if [ "$v_d" = DELETE-IF-UNUSED ]; then
        echo "      – $v_p — listed, absent, marked DELETE-IF-UNUSED (deleted as unused: allowed)"
        v_unused=$((v_unused + 1))
      else
        echo "      ⚠ $v_p — listed in process/KIT-MANIFEST but not $v_on; restore it from the kit's zip, or accept its removal"
        v_gone=$((v_gone + 1))
      fi
    done <<< "$(comm -23 <(printf '%s\n' "$v_paths") <(printf '%s\n' "$v_disk"))"
    while IFS= read -r v_p; do
      [ -n "$v_p" ] || continue
      echo "      – $v_p — not in the manifest (the project's own, or placed by an enabled module)"
      v_extra=$((v_extra + 1))
    done <<< "$(comm -13 <(printf '%s\n' "$v_paths") <(printf '%s\n' "$v_disk") | comm -23 - <(printf '%s\n' "$v_packed"))"
    v_inpack=""
    if [ -n "$v_packed" ]; then
      v_inpack=", $(printf '%s\n' "$v_packed" | grep -c . || true) in packs ($(comm -12 <(printf '%s\n' "$v_packed") <(printf '%s\n' "$v_disk") | grep -c . || true) of them $v_on)"
    fi
    if cb_rd_dead; then
      cb_rd_say "      "
    elif [ "$v_gone" -eq 0 ]; then
      echo "      ✓ none missing: $(printf '%s\n' "$v_paths" | grep -c . || true) listed, $(printf '%s\n' "$v_disk" | grep -c . || true) $v_on, $v_unused deleted as unused, $v_extra not in the manifest$v_inpack"
    fi
  fi
fi
# END scripts-manifest arm

# ── [w] PROJECT.md's Run it row against the unattended profile. A live run has one spelling the shipped profile
#    allows, ./scripts/run-it.sh: starting a service with its settings takes `env`, a `VAR=` prefix or a background
#    process, which no exact rule allows without allowing every command. So a project that runs unattended and names
#    another run command, with no rule for it, parks every card whose binding gate is that run, mid-night. Read only
#    where the project runs unattended: its own copy of the profile exists, or this run is under KIT_UNATTENDED=1
#    (the profile sets it, so the start of an unattended session reads it). The profile read is the copy, else the
#    shipped example; a rule covers the command when it is `Bash(<it>)` or a `Bash(<prefix>:*)` it starts with.
#    LIMITS (it reports only, so each is a false line, never a refusal): the profile is read one rule per line,
#    up to the allow list's first `]`; a mid-pattern `*` and the deny list are not read; a `|` inside the row's
#    code span splits the row. Removable: delete this block, BEGIN to END.
echo
echo "[w] The Run it row against the unattended profile (reports only; never changes the verdict below unless it could not run) — $(cb_src):"
# BEGIN run-it arm
w_prof="$CB_TREE/.claude/settings.unattended.json"
[ -f "$w_prof" ] || w_prof=""
if [ -z "$w_prof" ] && [ "${KIT_UNATTENDED:-}" != 1 ]; then
  echo "      – not read: no .claude/settings.unattended.json, and KIT_UNATTENDED is not 1, so this project is not read as running unattended  (skipped)"
elif w_agent="$(kit_aform_get "$CB_TREE/$KIT_AFORM_REL" agent 2>/dev/null)"; [ -n "$w_agent" ] && [ "$w_agent" != claude ]; then
  echo "      – not compared: only Claude Code reads the profile's allow list; $w_agent is held by its deny list, through the hooks, and a call $w_agent itself refused is not seen  (skipped)"
else
  [ -n "$w_prof" ] || w_prof="$CB_TREE/.claude/settings.unattended.json.example"
  w_pn="${w_prof#"$CB_TREE"/}"
  if [ ! -f "$w_prof" ] || [ ! -f "$CB_TREE/PROJECT.md" ]; then
    echo "      – no $w_pn or no PROJECT.md in this source, so nothing was compared  (skipped)"
  else
    cb_rd_begin
    # the row's command: ./scripts/run-it.sh when any code span of its second cell names it (the template's shape,
    # `<run command>`; unattended: `./scripts/run-it.sh`), else the cell's first code span, else the cell's own words
    # up to a semicolon or a parenthesis. The label may be bold. "None" and "N/A", in a span or not, are none.
    w_cmd="$(cb_awk -F'|' '$2 ~ /^[ \t*_]*Run it[ \t*_]*$/ { c = $3; f = ""; b = c
      gsub(/[*]/, "", b); sub(/[;(].*$/, "", b); gsub(/^[ \t_]+/, "", b); gsub(/[ \t_]+$/, "", b)
      while (match(c, /`[^`]+`/)) { s = substr(c, RSTART + 1, RLENGTH - 2); c = substr(c, RSTART + RLENGTH); if (f == "") f = s; if (s == "./scripts/run-it.sh") { f = s; break } }
      if (f == "") f = b
      if (tolower(f) ~ /^(none|n\/a|-|—)([^A-Za-z0-9].*)?$/) f = "none"
      print f; exit }' "$CB_TREE/PROJECT.md")"
    # w_allows <command>: prints yes when an allow rule of the profile covers it (an awk that exits non-zero is a failed reader)
    w_allows() {
      cb_awk -v c="$1" '
        /"allow"[ \t]*:/ { f = 1; next }
        f && /\]/ { exit }
        f && match($0, /"Bash\([^"]*\)"/) {
          r = substr($0, RSTART + 6, RLENGTH - 8)
          if (r == c) { hit = 1; exit }
          if (r ~ /:\*$/) { p = substr(r, 1, length(r) - 2); if (c == p || index(c, p " ") == 1) { hit = 1; exit } }
        }
        END { if (hit) print "yes" }' "$w_prof"
    }
    w_find=""; w_ok=""
    if [ -e "$CB_TREE/scripts/run-it.sh" ]; then
      if [ ! -x "$CB_TREE/scripts/run-it.sh" ]; then
        # kit-route: chmod +x scripts/run-it.sh => the operator's act, named so on this line
        w_find="scripts/run-it.sh is not executable, so the profile's ./scripts/run-it.sh cannot run it. Next: the operator's act (the unattended profile allows no chmod and no edit of this script): chmod +x scripts/run-it.sh and commit the mode"
      elif [ "$(w_allows ./scripts/run-it.sh)" != yes ]; then
        w_find="$w_pn does not allow ./scripts/run-it.sh. Next: add \"Bash(./scripts/run-it.sh)\" to its allow list and \"Edit(scripts/run-it.sh)\" and \"Edit(scripts/run-it.probes)\" to its deny list, as the shipped .claude/settings.unattended.json.example holds them"
      else
        case "$w_cmd" in
          ''|'<'*|none|./scripts/run-it.sh) w_ok="scripts/run-it.sh is there and executable, and $w_pn allows ./scripts/run-it.sh" ;;
          *) if [ "$(w_allows "$w_cmd")" = yes ]; then w_ok="scripts/run-it.sh is there and executable, and $w_pn allows it and Run it's \`$w_cmd\`"
             else w_find="Run it is \`$w_cmd\`, which $w_pn does not allow, though scripts/run-it.sh is there: a session that types the row is refused. Next: name ./scripts/run-it.sh in PROJECT.md's Run it row"; fi ;;
        esac
      fi
    else
      case "$w_cmd" in
        ''|'<'*|none) w_ok="" ;;
        ./scripts/run-it.sh) w_find="the Run it row names ./scripts/run-it.sh, which is not in this source. Next: write it (PROJECT.md § The binding gate), or, when the binding gate is no live run, set the Run it row to none" ;;
        *) if [ "$(w_allows "$w_cmd")" = yes ]; then w_ok="Run it is \`$w_cmd\`, which $w_pn allows"
           else w_find="Run it is \`$w_cmd\`, which $w_pn does not allow, so an unattended Dev parks every card whose binding gate is this run. Next: write the run as scripts/run-it.sh (PROJECT.md § The binding gate)"; fi ;;
      esac
    fi
    if cb_rd_dead; then
      cb_rd_say "      "
    elif [ -n "$w_find" ]; then
      echo "      ⚠ $w_find"
    elif [ -n "$w_ok" ]; then
      echo "      ✓ $w_ok"
    else
      echo "      – the Run it row names no command and scripts/run-it.sh is absent: no live run to read  (skipped)"
    fi
    unset -f w_allows
  fi
fi
# END run-it arm

# ---------------------------------------------------------------------------
# [+<name>] ARMS — scripts/check-board.d/<NN>-<name>.sh, run in file-name order after the lettered
#     arms. THE CONTRACT IS process/contracts/drift-report.md § 5, stated once; this loop implements
#     it. An arm is read from beside THIS script and never from $CB_TREE (which may be an archived
#     ref this process should not execute), and it is SOURCED IN A SUBSHELL: an `exit` ends the arm,
#     not this script, and it cannot set `drift`. No arm's status changes this script's exit (0).
# ---------------------------------------------------------------------------
CB_ARM_DIR="$CB_LIB_DIR/../check-board.d"
cb_adv=0   # the advisory arms that reported a finding: the verdict says so, since a bare `clean ✓` under a finding reads as nothing to look at
for cb_arm in "$CB_ARM_DIR"/[0-9][0-9]-*.sh; do
  [ -f "$cb_arm" ] || continue
  cb_arm_file="${cb_arm##*/}"; cb_arm_name="${cb_arm_file%.sh}"; cb_arm_name="${cb_arm_name#[0-9][0-9]-}"
  cb_arm_kind="$(awk '/^# check-board-arm:/ { sub(/^# check-board-arm:[ \t]*/, ""); sub(/[ \t\r]+$/, ""); print; exit }' "$cb_arm" 2>/dev/null || true)"
  echo
  case "$cb_arm_name" in
    ''|*[!A-Za-z0-9._-]*)
      # kit-init.sh and the session-start hook key on a `[+name]` header of this shape, so the header
      # names a cleaned copy of the name; the finding line below carries the real file name.
      cb_arm_hdr="$(printf '%s' "$cb_arm_name" | tr -c 'A-Za-z0-9._-' '_')"; [ -n "$cb_arm_hdr" ] || cb_arm_hdr="_"
      case "$cb_arm_kind" in
        advisory)
          echo "[+${cb_arm_hdr}] arm (scripts/check-board.d/${cb_arm_file}; reports only — it never changes the verdict below) — $(cb_src):"
          echo "      – scripts/check-board.d/${cb_arm_file} is named outside letters, digits, '.', '_' and '-' — this arm did not run  (skipped)"
          echo "      Next: rename it to <NN>-<name>.sh with such a name (process/contracts/drift-report.md § 5), then re-run." ;;
        *)
          # A DECIDING ARM, OR ONE WHOSE KIND CANNOT BE READ, THAT DID NOT RUN MUST NOT LEAVE THE BOARD CLEAN.
          drift=1
          echo "[+${cb_arm_hdr}] arm (scripts/check-board.d/${cb_arm_file}) — $(cb_src):"
          echo "      ⚠ scripts/check-board.d/${cb_arm_file} is named outside letters, digits, '.', '_' and '-' — this arm did not run, so the board is not called clean"
          echo "      Next: rename it to <NN>-<name>.sh with such a name (process/contracts/drift-report.md § 5), then re-run ./scripts/check-board.sh." ;;
      esac
      continue ;;
  esac
  case "$cb_arm_kind" in
    advisory) echo "[+${cb_arm_name}] arm (scripts/check-board.d/${cb_arm_file}; reports only — it never changes the verdict below) — $(cb_src):" ;;
    deciding) echo "[+${cb_arm_name}] arm (scripts/check-board.d/${cb_arm_file}) — $(cb_src):" ;;
    *)
      # The kind is unknown, so the arm cannot be called advisory: it fails closed.
      drift=1
      echo "[+${cb_arm_name}] arm (scripts/check-board.d/${cb_arm_file}) — $(cb_src):"
      echo "      ⚠ scripts/check-board.d/${cb_arm_file} declares neither \`# check-board-arm: advisory\` nor \`# check-board-arm: deciding\` (spelled exactly) — this arm did not run, so the board is not called clean"
      echo "      Next: add or correct that line in the arm (process/contracts/drift-report.md § 5), then re-run ./scripts/check-board.sh."
      continue ;;
  esac
  cb_arm_rc=0
  ( if [ "$CB_CALLER_LC_SET" = 1 ]; then export LC_ALL="$CB_CALLER_LC"; else unset LC_ALL; fi; . "$cb_arm" ) </dev/null || cb_arm_rc=$?
  case "$cb_arm_rc" in
    0) : ;;
    3) # The arm found something. It may print that without a ⚠ (§ 5 asks for none), so say it here, in
       # words the folded report cannot mistake for a ✓ line.
       if [ "$cb_arm_kind" = deciding ]; then
         echo "      ⚠ ↳ [+${cb_arm_name}] status 3: this deciding arm reported a finding above"
         drift=1
       else
         echo "      ↳ [+${cb_arm_name}] status 3: this arm reported a finding above"
         cb_adv=$((cb_adv + 1))
       fi ;;
    *)
      if [ "$cb_arm_kind" = deciding ]; then
        # A GATE THAT CANNOT ANSWER MUST NOT READ AS ARMED: the verdict is not clean. On a ⚠ line so the
        # release gate's refusal, which prints only those, names the arm.
        drift=1
        echo "      ⚠ scripts/check-board.d/${cb_arm_file} exited $cb_arm_rc — this deciding arm did not run to a verdict, so the board is not called clean"
        echo "      Next: read scripts/check-board.d/${cb_arm_file} and what it printed above (the report sources it with REPO_ROOT, CB_TREE and CB_LIB_DIR set, so run it through ./scripts/check-board.sh, not by hand), make it end 0 (found nothing) or 3 (found something), then re-run ./scripts/check-board.sh; or declare it advisory if it should only report."
      else
        echo "      – scripts/check-board.d/${cb_arm_file} exited $cb_arm_rc — this arm did not run to a verdict  (skipped; findings are status 3, so a status of 1 or any other is a failure of the arm, not a finding)"
      fi ;;
  esac
done
# A FILE HERE THAT THE LOOP ABOVE DID NOT TAKE IS NAMED, never passed over in silence (the contract, § 5). README.md is the kit's
# own page, and a dot file is no arm. A helper beside the arms is legal, so a file that declares nothing only reports; one that
# declares any kind but advisory, or cannot be read, would have decided, so the verdict is not clean.
for cb_arm in "$CB_ARM_DIR"/*; do
  [ -f "$cb_arm" ] || continue
  cb_arm_file="${cb_arm##*/}"
  case "$cb_arm_file" in [0-9][0-9]-*.sh|README.md) continue ;; esac
  cb_arm_hdr="$(printf '%s' "$cb_arm_file" | tr -c 'A-Za-z0-9._-' '_')"
  if [ -r "$cb_arm" ]; then
    cb_arm_kind="$(awk '/^#[ \t]*check-board-arm[ \t]*:/ { sub(/^[^:]*:[ \t]*/, ""); sub(/[ \t\r]+$/, ""); print "=" $0; exit }' "$cb_arm" 2>/dev/null || true)"
  else
    cb_arm_kind="=unreadable"
  fi
  echo
  case "$cb_arm_kind" in
    ''|=advisory)
      echo "[+${cb_arm_hdr}] arm (scripts/check-board.d/${cb_arm_file}; reports only — it never changes the verdict below) — $(cb_src):"
      echo "      – scripts/check-board.d/${cb_arm_file}: the name does not match the arm pattern <NN>-<name>.sh, so it did not run  (skipped)"
      echo "      Next: if it is an arm, rename it to <NN>-<name>.sh (process/contracts/drift-report.md § 5); a helper stays as it is." ;;
    *)
      drift=1
      echo "[+${cb_arm_hdr}] arm (scripts/check-board.d/${cb_arm_file}) — $(cb_src):"
      echo "      ⚠ scripts/check-board.d/${cb_arm_file}: the name does not match the arm pattern <NN>-<name>.sh, so it did not run; it is not declared advisory, so the board is not called clean"
      echo "      Next: rename it to <NN>-<name>.sh (process/contracts/drift-report.md § 5), then re-run ./scripts/check-board.sh." ;;
  esac
done
unset cb_arm cb_arm_file cb_arm_name cb_arm_kind cb_arm_rc cb_arm_hdr

echo
if [ "$drift" -eq 0 ] && [ "$cb_adv" -gt 0 ]; then
  echo "── board-drift: clean (${cb_adv} advisory)"
elif [ "$drift" -eq 0 ]; then
  echo "── board-drift: clean ✓"
else
  echo "── board-drift: findings above ⚠ (informational; exit 0 by convention)"
fi
exit 0
