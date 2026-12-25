#!/usr/bin/env bash
# KIT-CLASS: KIT — qa_complete -> done sweep + ARCHIVE.md index. See process/EXTRACTION.md.
# Sweep progress/qa_complete/ off the active board: index each issue in
# ARCHIVE.md AND move the full issue file into progress/done/ (the permanent
# home for completed stories). Completed stories are PRESERVED — they are never
# removed, only moved out of the active board into done/.
# ARCHIVE.md stays the condensed, searchable index; done/ holds the full bodies.
# `declined/` is never swept: it is terminal, and its value is being browsable.
# A swept parent that was decomposed takes its whole subtask tree with it
# (progress/subtasks/<ID>/ -> progress/done/subtasks/); the sweep REFUSES, before any
# write, while such a parent has a subtask that is neither in qa_complete/ nor declined/.
#
# ALL git ops (the ARCHIVE.md edit, the `git mv`, the commit, the push) happen
# inside the STANDING detached `.kanban-wt/` worktree pinned to the trunk —
# NEVER the operator's current checkout — so a sweep run from a feature branch
# lands on the trunk and leaves the branch's tree clean. The sweep commits as
# the ARCHIVE_ROLE seat.
#
# Defaults to dry-run (prints what would be swept). Pass --apply to prepend
# one-line entries to ARCHIVE.md, `git mv` the issue files into progress/done/,
# commit, and push HEAD → the trunk.
#
# Usage:
#   ./scripts/archive.sh           # dry run (previews against the trunk)
#   ./scripts/archive.sh --dry-run # the same preview, spelled out; refused with --apply
#   ./scripts/archive.sh --apply   # apply: commit + push the sweep
#   ./scripts/archive.sh --apply --discard-dirty   # first reset the board worktree over a failed op's leftover (single operator only)
#
#   Exit status: 0 done, or nothing to sweep; 1 refused (the refusal names its Next:) or a surplus argument; 2 an unknown option, --apply with --dry-run, or --discard-dirty without --apply.
#
#   ARCHIVE_ROLE   the seat this sweep commits as (default: Orchestrator). The tag
#                  is CHECKED against your declared role set before anything moves.

set -euo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── A USAGE REQUEST IS ANSWERED BEFORE THE SEAM IS SOURCED ─────────────────────
# (process/contracts/issue-creation.md § 3: a usage request always succeeds), in any position,
# before any argument is interpreted. The seam still refuses every operation. This arm reads no
# seam: if this header ever renders a seam value, give it the creators' guarded read.
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh

for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"

# ── THE PREFIX HAS ONE AUTHORITY: scripts/config.sh — as new-issue.sh states; change one, change all.
# No fallback literal: under a guessed prefix the sweep finds no issue files and reports
# "nothing to sweep" on a full column.
CONFIG="$SCRIPT_DIR/config.sh"
kit_config_loads "$CONFIG"
if [ ! -f "$CONFIG" ] || ! . "$CONFIG"; then
  kit_refuse 1 config-seam-missing \
    "Error: scripts/config.sh is missing." \
    "       Looked for: $CONFIG" \
    "       It is the ONE authority for ISSUE_PREFIX (process/contracts/config-seam.md)." \
    "       This sweep REFUSES to guess: under a guessed prefix it would find no" \
    "       issue files at all and report 'nothing to sweep' on a full column." \
    "Next: restore it (git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/config.sh) -- scripts/config.sh) — the way back on a tree that HAD it." \
    "       ON A FRESH REPO, initialize the kit instead (it refuses one that has already lived; the operator's act: file it through ./scripts/ask.sh and carry on):" \
    "         ./scripts/kit-init.sh --prefix <P> --trunk <trunk>"
fi
if [ -z "${ISSUE_PREFIX:-}" ]; then
  kit_refuse 1 prefix-empty \
    "Error: scripts/config.sh was sourced but ISSUE_PREFIX is empty — set it there." \
    "Next: set ISSUE_PREFIX in scripts/config.sh to your project's prefix (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
fi

# shellcheck source=lib/kanban-worktree.sh
. "$SCRIPT_DIR/lib/kanban-worktree.sh"
# A reader that closes our output (`| head -1`) must not stop us between the commit and the push.
kwt_hold_output

# shellcheck source=lib/role-set.sh
. "$SCRIPT_DIR/lib/role-set.sh"
# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"
# shellcheck source=lib/addon-check.sh
. "$SCRIPT_DIR/lib/addon-check.sh"

DRY_RUN=true
# A loop, so no argument is silently discarded. The bare form stays legal and stays a preview
# (contracts/archive-sweep.md § 2).
SAW_APPLY=false; SAW_DRY=false
while [ $# -gt 0 ]; do
  case "$1" in
  --apply) DRY_RUN=false; SAW_APPLY=true; shift ;;
  --dry-run) DRY_RUN=true; SAW_DRY=true; shift ;;
  --discard-dirty) KWT_DISCARD_DIRTY=true; shift ;;
  "") shift ;;
  # An unrecognised option exits 2; a surplus positional exits 1 (issue-creation.md § 3).
  -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
  *) echo "Unknown arg: $1" >&2; usage >&2; exit 1 ;;
  esac
done
# A CONTRADICTION IS REFUSED, NOT RESOLVED. Last-flag-wins would still be a guess about
# which one the operator meant, and the two guesses differ by a push to the trunk.
if [ "$SAW_APPLY" = true ] && [ "$SAW_DRY" = true ]; then
  kit_refuse 2 apply-and-dry-run-contradict \
    "Error: --apply and --dry-run are contradictory — refusing rather than guessing which you meant." \
    "       --apply sweeps, commits and PUSHES to the trunk; --dry-run previews and changes nothing." \
    "       NOTHING WAS CHANGED." \
    "Next: run one of them. The bare form (no flag) is the preview."
fi
# --discard-dirty resets the board worktree, and a preview changes nothing, so it goes with --apply only; there the sync's dirty refusal names it.
if [ "$DRY_RUN" = true ] && [ "$KWT_DISCARD_DIRTY" = true ]; then
  kit_refuse 2 discard-dirty-needs-apply "Error: --discard-dirty resets the board worktree, and a preview changes nothing. NOTHING WAS CHANGED." \
    "Next: re-run as  ./scripts/archive.sh --apply --discard-dirty  (single-operator only), or preview without the flag."
fi
[ "$DRY_RUN" = true ] || KWT_TAKES_DISCARD=true

# THE SEAT THIS SCRIPT ACTS AS. [Orchestrator] means session-close housekeeping; it is
# a MEMBER of the role set, not the set itself, so it is a knob and never derived — a
# derived tag would write whichever role sorts first into history as the actor.
ROLE="${ARCHIVE_ROLE:-Orchestrator}"
# CHECKED BEFORE THE LOCK AND THE WORKTREE: past this point the git mv and the ARCHIVE.md edit
# have happened, and a hook that rejects the tag would leave them uncommitted.
# A preview commits nothing, so only --apply is held to the role set.
[ "$DRY_RUN" = true ] || kit_require_role "$SCRIPT_DIR/.." "$ROLE" ARCHIVE_ROLE

# Resolve repo root + trunk, take the lock, and route through the standing
# detached worktree synced to the trunk. The lock is trap-released on EXIT
# (armed inside kwt_lock).
kwt_resolve
# A trunk holding commits its remote lacks is refused BEFORE the lock, the bootstrap and the sync: a landing goes on
# the remote's tip beside them (lib/push-retry.sh's git_refuse_unpublished_trunk, the one check every lander shares).
git_refuse_unpublished_trunk "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH"

kwt_lock
kwt_bootstrap
kwt_sync
# THE COMMIT IS JUDGED BY THE HOOK IN $KWT, a copy of the trunk; the check above read this checkout's.
[ "$DRY_RUN" = true ] || kit_require_role_on_trunk "$KWT" "$ROLE" "${KWT_SYNCED:-false}" "$KWT_REMOTE/$DEFAULT_BRANCH" "the role tag '$ROLE'"

ARCHIVE="$KWT/ARCHIVE.md"
QA_DIR="$KWT/progress/qa_complete"
DONE_DIR="$KWT/progress/done"
SUBTASKS_DIR="$KWT/progress/subtasks"

[ -d "$QA_DIR" ] || kit_refuse 1 board-folder-missing \
  "Error: $QA_DIR does not exist." \
  "Next: restore the column on the trunk — add progress/qa_complete/.gitkeep, commit and push it — then re-run."
# THE RETIRED STORE IS REQUIRED, NEVER MANUFACTURED (archive-sweep.md § 3): the folder IS the
# status, so creating it would turn a mistyped column into a new column holding retired work.
# Checked before any write: a refusal after one leaves the board worktree dirty.
if [ ! -d "$DONE_DIR" ]; then
  kit_refuse 1 archive-store-missing \
    "Error: the retired store progress/done/ does not exist on the trunk." \
    "       Looked for: ${DONE_DIR#"$KWT"/}   (inside the kanban worktree at $KWT)" \
    "" \
    "  REFUSING rather than creating it. This script would otherwise invent a" \
    "  status folder, and the folder IS the status — so a renamed or mistyped" \
    "  column would silently become a new column holding retired work." \
    "" \
    "Next: if the board genuinely has no done/ column yet, create it deliberately" \
    "  and publish it, the way kit-init does — one .gitkeep per column, so it" \
    "  survives a clone:" \
    "    mkdir -p progress/done && : > progress/done/.gitkeep" \
    "    ./scripts/register-commit.sh --role PM --message 'board: add the done/ column' progress/done/.gitkeep"
fi

# A MISSING INDEX — the file, or its heading — refuses with the same listing and recipe: the
# refusal lists what the store holds, which archive-sweep.md § 3 requires as the proof. $DONE_DIR,
# not a hand-built path: the store is inside the kanban worktree.
if [ ! -f "$ARCHIVE" ] || ! grep -q '^## Archived$' "$ARCHIVE"; then
  _held="$(find "$DONE_DIR" -maxdepth 1 -name '*.md' 2>/dev/null | sort || true)"
  _n_held="$(printf '%s' "$_held" | grep -c . || true)"
  if [ -f "$ARCHIVE" ]; then
    _idx_what="Error: '## Archived' heading not found in $ARCHIVE.
ARCHIVE.md must have a line containing exactly '## Archived' so this script knows where to insert."
    _add="add the line '## Archived' to $ARCHIVE"
  else
    _idx_what="Error: the index $ARCHIVE does not exist at the repo root.
It must hold a line containing exactly '## Archived' so this script knows where to insert."
    _add="create $ARCHIVE holding the line '## Archived'"
  fi
  _idx_state=""
  if [ "${_n_held:-0}" -gt 0 ]; then
    _idx_state="
AND THE STORE IS NOT EMPTY — progress/done/ already holds ${_n_held} retired item(s):
$(printf '%s\n' "$_held" | sed 's|^.*/|      |')

  So this is a MISSING INDEX over real history, not a fresh board. Creating the heading
  now would publish an index that silently claims those ${_n_held} were never retired."
    _idx_next="Next: Backfill instead:
    1. ${_add}
    2. add one entry under it for each item listed above, reading its id, type and
       title out of the file itself
    3. re-run this script; it will index only what is still on the board"
  else
    _idx_next="Next: progress/done/ is empty, so nothing is being hidden: ${_add} and re-run.
  Note in it that the emptiness was true when written."
  fi
  kit_refuse 1 archive-index-missing "$_idx_what" ${_idx_state:+"$_idx_state"} "$_idx_next"
fi

# Collect issue files. Sort descending BY THE ID'S NUMBER so the highest IDs (newest) appear first
# in the prepended block: a name sort puts -999 above -1000, and an id widens past three digits
# (process/contracts/id-minting.md § 2). The key is the digits after "<prefix>-", the name breaks a tie.
FILES=()
while IFS= read -r f; do
  FILES+=("$f")
done < <(find "$QA_DIR" -maxdepth 1 -name "${ISSUE_PREFIX}-*.md" -type f | awk -v pfx="${ISSUE_PREFIX}-" -F/ '{ n = substr($NF, length(pfx) + 1); sub(/[^0-9].*$/, "", n); print n "\t" $0 }' | sort -t "$(printf '\t')" -k1,1nr -k2,2r | cut -f2-)

if [ ${#FILES[@]} -eq 0 ]; then
  echo "Nothing to sweep in progress/qa_complete/ (looking for ${ISSUE_PREFIX}-*.md)."
  exit 0
fi

# A NAME ALREADY RETIRED REFUSES HERE, before any write: its `git mv` would fail after the
# ARCHIVE.md rewrite and leave the board worktree dirty.
_taken=""
for f in "${FILES[@]}"; do
  if [ -e "$DONE_DIR/$(basename "$f")" ]; then _taken="$_taken $(basename "$f")"; fi
done
if [ -n "$_taken" ]; then
  kit_refuse 1 archive-name-taken \
    "Error: progress/done/ already holds:$_taken — refusing before any write." \
    "Next: resolve the duplicate by hand (rename or remove one of the cards), then re-run."
fi

echo "Found ${#FILES[@]} file(s) to sweep into progress/done/."
echo ""

# --- Completed-subtask-tree sweep ---
# A decomposition tree progress/subtasks/<parent>/ has its terminal home at
# progress/done/subtasks/<parent>/ once its PARENT issue reaches progress/done/.
# The parent reaches done/ either by already living there OR via THIS sweep (FILES).
SWEEP_PARENT_IDS=()
for f in "${FILES[@]}"; do
  SWEEP_PARENT_IDS+=("$(kit_card_field "$f" id)")
done
parent_reaches_done() {  # $1 = parent id
  local p="$1" s candidate
  # Test each filename form independently: `ls a b` fails when one is missing even if the
  # other matched. With nullglob off an unmatched glob stays literal, so `[ -e ]` is false.
  for candidate in "$DONE_DIR/${p}-"*.md "$DONE_DIR/${p}.md"; do
    [ -e "$candidate" ] && return 0
  done
  # Or reaching done/ via THIS sweep?
  for s in "${SWEEP_PARENT_IDS[@]:-}"; do [ "$s" = "$p" ] && return 0; done
  return 1
}
SUBTASK_TREES=()
if [ -d "$SUBTASKS_DIR" ]; then
  for ptree in "$SUBTASKS_DIR"/*/; do
    [ -d "$ptree" ] || continue
    parent="$(basename "$ptree")"
    parent_reaches_done "$parent" && SUBTASK_TREES+=("$parent")
  done
fi
# A TREE WITH AN OPEN SLICE IS NOT COMPLETED: retiring it would file unreviewed work as done
# (archive-sweep.md § 3). Refused before any write, naming every open card.
_open_all=""
for p in "${SUBTASK_TREES[@]:-}"; do
  [ -n "$p" ] || continue
  _open="$(kwt_open_subtasks "$p")"
  [ -z "$_open" ] || _open_all="${_open_all}${_open}"$'\n'
done
if [ -n "$_open_all" ]; then
  kit_refuse 1 subtasks-open \
    "Error: a parent being retired has subtask(s) neither in qa_complete/ nor declined — refusing before any write:" \
    "$(printf '%s' "$_open_all" | sed 's/^/    /')" \
    "       A parent is complete only when every subtask is reviewed or declined." \
    "Next: finish each subtask, or close one that will not be" \
    "       done with  ./scripts/subtask.sh move <id> declined --note \"why\"  — then re-run."
fi
# Likewise a tree: `git mv` onto an existing directory nests the tree inside it, silently.
for p in "${SUBTASK_TREES[@]:-}"; do
  if [ -n "$p" ] && [ -e "$DONE_DIR/subtasks/$p" ]; then
    kit_refuse 1 archive-subtask-tree-exists \
      "Error: progress/done/subtasks/$p/ already exists — refusing before any write rather than nest progress/subtasks/$p/ inside it." \
      "Next: merge the two trees by hand, then re-run."
  fi
done

# AN ADD-ON'S MOVE CHECKS for qa_complete -> done (scripts/move-check.d/done/, lib/addon-check.sh; the
# contract is process/contracts/board-mover.md § 3): the sweep is a mover, so each card it retires is
# judged as move-issue.sh would judge it, before anything is written. The first that refuses ends the
# sweep with nothing changed. A preview runs them too, so it never promises a sweep the apply would refuse.
for f in "${FILES[@]}"; do
  kit_move_checks "$MAIN_ROOT" "refs/remotes/${KWT_REMOTE}/${DEFAULT_BRANCH}" "$(kit_card_field "$f" id)" qa_complete done "$ROLE" "$f"
done

# Build entries.
ENTRIES=""; BLANK_TITLES=""
for f in "${FILES[@]}"; do
  ID="$(kit_card_field "$f" id)"
  TYPE="$(kit_card_field "$f" type)"
  # TITLE is free text (it may legitimately contain '#'), so take it verbatim.
  TITLE="$(kit_card_field "$f" title --raw)"
  # A title that is still a template blank would be indexed as that text, for good; the preview says so (a blank is also legal prose, so it warns, never refuses).
  case "$TITLE" in *'<'[a-z]*'>'*) BLANK_TITLES+="  ${ID}: ${TITLE}"$'\n' ;; esac
  # pr / stories template lines may carry an inline "# comment"; kit_card_field strips it so the
  # index isn't polluted.
  PR="$(kit_card_field "$f" pr)"
  PRD="$(kit_card_field "$f" prd)"
  STORIES="$(kit_card_field "$f" stories)"

  # THE RETIREMENT DATE IS REQUIRED (archive-sweep.md § 2). The id stays the FIRST token:
  # next-id.sh reads entries as `- <PREFIX>-NNN ...` to avoid re-minting an archived id.
  # Spelled `retired`, not archive-progress.sh's `Rotated`: different facts, and a grep for
  # either must not return both. Built once, so the preview and the applied entry agree.
  RETIRED_ON="$(date +%Y-%m-%d)"
  ENTRY="- ${ID} [${TYPE}] ${TITLE}"
  if [ -n "$PR" ] && [ "$PR" != "null" ]; then
    ENTRY="${ENTRY} (PR ${PR})"
  fi
  # Cite a PRD only when there is a real one (skip an unfilled template placeholder,
  # "n/a", empty). Cite stories only when real (skip a placeholder and the empty list).
  if [ -n "$PRD" ] && [ "$PRD" != "${PRD_PREFIX}-NNN" ] && [ "$PRD" != "n/a" ]; then
    if [ -n "$STORIES" ] && [ "$STORIES" != "[]" ] \
       && ! printf '%s' "$STORIES" | grep -q 'NNN'; then
      ENTRY="${ENTRY} — references ${PRD} ${STORIES}"
    else
      ENTRY="${ENTRY} — references ${PRD}"
    fi
  fi
  ENTRY="${ENTRY} — retired ${RETIRED_ON}"
  ENTRIES+="${ENTRY}"$'\n'
done

echo "Will prepend to ARCHIVE.md under '## Archived':"
echo ""
printf '%s' "$ENTRIES"
echo ""
echo "And move the ${#FILES[@]} full file(s) into progress/done/."
echo ""
if [ -n "$BLANK_TITLES" ]; then
  {
    echo "Warning: a title below still holds an <angle-bracket> blank, and the index line above carries it as it stands:"
    printf '%s' "$BLANK_TITLES"
    echo "  Fill the card's title (and commit it to the trunk) before --apply, or accept an index line with a placeholder in it. (Not a refusal.)"
  } >&2
  echo "" >&2
fi

if [ ${#SUBTASK_TREES[@]} -gt 0 ]; then
  echo "And sweep ${#SUBTASK_TREES[@]} completed subtask tree(s) (parent now in done/) → progress/done/subtasks/:"
  for p in "${SUBTASK_TREES[@]}"; do
    echo "  - progress/subtasks/$p/ → progress/done/subtasks/$p/"
  done
  echo ""
fi

if [ "$DRY_RUN" = "true" ]; then
  echo "(dry run — no changes made. Re-run with --apply to commit + push the sweep.)"
  exit 0
fi

# ── Apply, entirely inside the kanban worktree ($KWT). ──────────────────────
# Insert entries immediately after the "## Archived" line.
# Entries are passed via a tempfile rather than `awk -v entries=...`
# because BSD awk (the macOS default) rejects literal newlines in -v
# assignments. Reading via getline is portable across BSD and GNU awk.
ENTRIES_FILE=$(mktemp)
printf '%s' "$ENTRIES" > "$ENTRIES_FILE"
TMPFILE=$(mktemp)
awk -v entries_file="$ENTRIES_FILE" '
  found == 0 && /^## Archived$/ {
    print
    print ""
    while ((getline line < entries_file) > 0) print line
    close(entries_file)
    found = 1
    next
  }
  { print }
' "$ARCHIVE" > "$TMPFILE"
mv "$TMPFILE" "$ARCHIVE"
rm -f "$ENTRIES_FILE"

# Move the full files into progress/done/ (preserve, don't remove). Prefer
# `git mv` (tracks the rename); fall back to plain mv if untracked.
for f in "${FILES[@]}"; do
  dest="$DONE_DIR/$(basename "$f")"
  if git -C "$KWT" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
    git -C "$KWT" mv "$f" "$dest"
  else
    mv "$f" "$dest"
  fi
done

# Sweep completed subtask trees into progress/done/subtasks/<parent>/.
if [ ${#SUBTASK_TREES[@]} -gt 0 ]; then
  # This mkdir stays: done/subtasks/ is a sub-store inside the retired store, not a status
  # column, so creating it invents no status.
  mkdir -p "$DONE_DIR/subtasks"
  for p in "${SUBTASK_TREES[@]}"; do
    src="$SUBTASKS_DIR/$p"
    dest="$DONE_DIR/subtasks/$p"
    if git -C "$KWT" ls-files --error-unmatch "$src" >/dev/null 2>&1; then
      git -C "$KWT" mv "$src" "$dest"
    else
      mkdir -p "$(dirname "$dest")"
      mv "$src" "$dest"
    fi
  done
fi

git -C "$KWT" add "$ARCHIVE"

# Commit inside the worktree and push HEAD → the trunk. A push failure after the
# local commit is fatal — kwt_finalize prints the loud recovery text; abort nonzero.
SUBTASK_NOTE=""
[ ${#SUBTASK_TREES[@]} -gt 0 ] && SUBTASK_NOTE=" + ${#SUBTASK_TREES[@]} subtask tree(s)"
MSG="[$ROLE] archive: sweep ${#FILES[@]} issue(s) qa_complete/ → done/${SUBTASK_NOTE} + index in ARCHIVE.md"
kwt_commit "$MSG" "the sweep" "fix what the hook named (ARCHIVE_ROLE sets the sweep's role tag), then run archive.sh --apply again. Nothing was swept."
# This sha is taken before the push; a contested push rebases, so the landed sha is printed
# separately below (board-mover.md § 4: a reader can check each line).
SHA=$(git -C "$KWT" rev-parse --short HEAD)
echo "Commit: ${SHA} — made locally in the kanban worktree; publishing to the trunk next."

if ! kwt_finalize; then
  echo "Error: push failed after the archive commit — the sweep is committed LOCALLY in" >&2
  echo "       the kanban worktree but NOT on ${KWT_REMOTE}. See the recovery text above." >&2
  exit 1   # exit-class: internal
fi
# KWT_LANDED_SHA is read after the push and the ancestry check, so it names a trunk commit.
echo "Published: ${KWT_LANDED_SHA:-<unknown>} on ${DEFAULT_BRANCH} — \"${MSG}\""
# AN `if`, NOT AN `&&` CHAIN: the chain returns non-zero when the shas match (the normal case),
# and under `set -e` that aborts after a successful landing.
if [ -n "${KWT_LANDED_SHA:-}" ] && [ "${KWT_LANDED_SHA}" != "${SHA}" ]; then
  echo "  (the push rebased onto ${KWT_REMOTE}/${DEFAULT_BRANCH}; the landed commit is ${KWT_LANDED_SHA}, not ${SHA})"
fi

echo ""
echo "Done. Swept + pushed:"
echo "  - ${#FILES[@]} move(s): progress/qa_complete/ → progress/done/"
if [ ${#SUBTASK_TREES[@]} -gt 0 ]; then
  echo "  - ${#SUBTASK_TREES[@]} subtask-tree move(s): progress/subtasks/ → progress/done/subtasks/"
fi
echo "  - ARCHIVE.md index update"
exit 0
