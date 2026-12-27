#!/usr/bin/env bash
# KIT-CLASS: KIT — read a card's column and QA Verdict on the trunk. See process/EXTRACTION.md.
# Print where a card sits on <remote>/<trunk> and what its '## QA Verdict' table says — each row's
# AC id and verdict — and whether the landing gate would accept that table. READ-ONLY.
#
# The verdict is what the trunk's committed table says, not what a leg's reply says: run this before promoting any QA
# reply to a board move, direct-to-trunk cards included. A landed PASS sits in 'qa_complete/' with no FAIL row; a
# deferred landing sits in 'dev_complete/'.
#
# It reads the trunk ref as last fetched (never fetches; `git fetch <remote> <trunk>` first for the live tip). The rows
# come from lib/qa-gate.sh's own reader, then comes kit_qa_verdict_check's own verdict on that card at that tip — the
# verdict half of what a move to qa_complete/ runs (the move then also runs the AC-drift check, which this does not):
# one 'landing gate:' line, and on a REFUSE up to three lines of the gate's message; each HUMAN_NEEDED row adds a
# 'waiting on a human:' line naming the question it cites, since that REFUSE is a wait, not a defect. A card whose
# REFUSE is an evidence pointer or quote that does not resolve on the trunk, and whose `branch:` resolves
# (lib/branch-rev.sh) and is not merged into the trunk tip, also gets a note. The table is read a second time as the
# landing reads it (lib/qa-gate.sh _qav_ptr_rev): accepted there, the REFUSE is expected until the landing merges;
# refused there too, the note says so and names --branch. A merged branch, or none, gets no note, nor does a landed card
# whose branch was kept (in qa_complete/ or done/, or its squash is on the trunk); a card in 'dev_complete/' whose
# branch does not resolve here gets one that says it could not be read.
# It writes no board change, in either mode. The gate's would-REFUSE writes no record, with or without --check; the
# script's own refusals (exit 1) leave the usual refusal record.
#
# Exit 0 when it printed, whatever the gate said: a caller that parses the output reads ACCEPT from REFUSE there. It
# refuses (exit 1) when it cannot read: the card is on no trunk column, more than one file claims the id, the card has
# no '## QA Verdict' table, the trunk's files cannot be read (`trunk-unreadable`), or scripts/config.sh does not load
# (`config-seam-unloadable`). A usage error exits 2 (finish-pr.sh: 1 for a missing or surplus id).
#
# --check is for a caller that reads the status. It prints exactly what it prints without it, and then exits 3 when the
# gate would REFUSE the table (a status answer, not a refusal: one stderr line names the rule and nothing is recorded);
# an ACCEPT still exits 0, and every other status above is unchanged. A deferred landing's expected REFUSE exits 3 too.
#
# --branch [<ref>] reads the table as the landing will: code at the branch tip, records at the trunk tip (or the branch's own change)
# (finish-pr.sh's read, lib/qa-gate.sh _qav_ptr_rev), and refuses code or a document that changed after the verdict (kit_verdict_code_check). With no <ref> it is the card's `branch:` as a LOCAL
# branch only, exactly as finish-pr.sh resolves it (lib/branch-rev.sh, kit_card_branch_rev with `-`): a branch
# only the remote has refuses (exit 1, `read-verdict-branch-unresolved`), as the landing would, and its Next names
# both routes: create the local branch from the remote, or read the pushed tip explicitly with `--branch <remote>/<b>`.
# A <ref> is any revision git names (the next word, unless it starts with '-' or is shaped like an issue id, or
# `--branch=<ref>`; an id-shaped <ref> needs `--branch=<ref>`); an empty one (`--branch=`, `--branch ''`) is a usage
# error (exit 2). The output then says `read at <branch>@<sha>`, and the deferred-landing notes are not printed,
# since the branch is read. A <ref> that resolves to no commit refuses the same way. It fetches nothing.
# Without --branch the 'landing gate:' line and the --check status are the trunk's alone; only the notes above read the branch.
#
# Usage:   ./scripts/read-verdict.sh [--check] [--branch [<ref>]] <id>
# Example: ./scripts/read-verdict.sh <PREFIX>-012
#          ./scripts/read-verdict.sh --branch <PREFIX>-012

set -uo pipefail
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
# shellcheck source=lib/refuse.sh
. "$ROOT/scripts/lib/refuse.sh"
# shellcheck source=lib/usage.sh
. "$ROOT/scripts/lib/usage.sh"
# shellcheck source=lib/exit-trap.sh
. "$ROOT/scripts/lib/exit-trap.sh"

# Arguments are read first: a usage request always succeeds, in any position.
for _a in "$@"; do
  case "$_a" in -h|--help) kit_usage "${BASH_SOURCE[0]}"; exit 0 ;; esac
done
# --check and --branch are taken out of the arguments wherever they stand; the id and the unknown-option test below read the rest.
# --branch takes the next word as its <ref> unless that word starts with '-' or is shaped like an issue id (then it is the id).
RV_ID_RE='^[A-Za-z][A-Za-z0-9]*-[0-9]+(-s[0-9]+)?$'
CHECK=0; BRANCH_MODE=0; BRANCH_REF=""; BRANCH_GIVEN=0; _n=$#
while [ "$_n" -gt 0 ]; do
  _a="$1"; shift; _n=$((_n - 1))
  case "$_a" in
    --check) CHECK=1 ;;
    --branch=*) BRANCH_MODE=1; BRANCH_GIVEN=1; BRANCH_REF="${_a#--branch=}" ;;
    --branch)
      BRANCH_MODE=1
      if [ "$_n" -gt 0 ]; then
        case "$1" in
          -*) : ;;
          *) if ! printf '%s' "$1" | grep -qE "$RV_ID_RE"; then BRANCH_GIVEN=1; BRANCH_REF="$1"; shift; _n=$((_n - 1)); fi ;;
        esac
      fi ;;
    *) set -- "$@" "$_a" ;;
  esac
done
for _a in "$@"; do
  case "$_a" in -*) echo "Error: unknown option: $_a" >&2; kit_usage "${BASH_SOURCE[0]}" >&2; exit 2 ;; esac   # exit-class: usage
done
# An empty <ref> is refused, never read as no <ref>: the caller named a revision and it was lost (an unset variable, a quoting slip).
if [ "$BRANCH_GIVEN" -eq 1 ] && [ -z "$BRANCH_REF" ]; then
  echo "Error: --branch was given an empty <ref>. Name the revision (--branch=<ref>), or pass --branch alone to read the card's branch: line." >&2
  kit_usage "${BASH_SOURCE[0]}" >&2; exit 2   # exit-class: usage
fi
# Two words left after --branch: the first was shaped like an issue id, so it was not taken as the <ref>.
if [ "$BRANCH_MODE" -eq 1 ] && [ "$BRANCH_GIVEN" -eq 0 ] && [ "$#" -eq 2 ]; then
  echo "Error: two arguments where one id is expected: after --branch a word shaped like an issue id is read as the id, not the <ref>. Pass an id-shaped <ref> as --branch=<ref>." >&2
  kit_usage "${BASH_SOURCE[0]}" >&2; exit 2   # exit-class: usage
fi
ID="${1:-}"
# The id is tested whole: `grep` reads lines, so `SBX-001<newline>x` would pass on its first line.
if [ "$#" -ne 1 ] || { case "$ID" in *$'\n'*) true ;; *) false ;; esac; } || ! printf '%s' "$ID" | grep -qE "$RV_ID_RE"; then
  kit_usage "${BASH_SOURCE[0]}" >&2
  exit 2   # exit-class: usage
fi

kit_config_loads "$ROOT/scripts/config.sh"
# shellcheck source=config.sh
. "$ROOT/scripts/config.sh" || { echo "read-verdict: scripts/config.sh would not source." >&2; exit 1; }   # exit-class: internal
# shellcheck source=lib/qa-gate.sh
. "$ROOT/scripts/lib/qa-gate.sh"
# shellcheck source=lib/branch-rev.sh
. "$ROOT/scripts/lib/branch-rev.sh"
# shellcheck source=lib/push-retry.sh
. "$ROOT/scripts/lib/push-retry.sh"
# shellcheck source=lib/hold-output.sh
. "$ROOT/scripts/lib/hold-output.sh" && kwt_hold_output   # a reader that stops early (`| head -3`) gets its lines and no write error

rc=0; TRUNK_REF="$(kit_trunk_ref "$ROOT")" || rc=$?
if [ "$rc" -ne 0 ]; then
  # kit-route: git remote set-branches => the operator's act, named so in this Next:
  # kit-route: git remote set-head => the operator's act, named so in this Next:
  kit_refuse 1 trunk-unreadable \
    "Error: ${ID}'s card cannot be read: no remote-tracking trunk ref resolves in this repository." \
    "Next: run it from inside the project's git checkout, after  git fetch ${KWT_REMOTE:-origin} +<your-trunk>:refs/remotes/${KWT_REMOTE:-origin}/<your-trunk> && git remote set-branches --add ${KWT_REMOTE:-origin} <your-trunk>  (the operator's act; the remote is '${KWT_REMOTE:-origin}'; KWT_REMOTE in the environment names another). If the remote then has no HEAD here, setting the trunk once (git remote set-head ${KWT_REMOTE:-origin} <your-trunk>) is the operator's act too: file it through ./scripts/ask.sh and carry on; then re-run."
fi
TIP="$(git -C "$ROOT" rev-parse --verify --quiet "refs/remotes/${TRUNK_REF}^{commit}")"  # card-read-exempt: the trunk, not a card branch

# The card: a column folder directly under progress/, or a slice's own column under
# progress/subtasks/<parent>/. A parent's id does not claim its slices' files.
PATHS="$(git -C "$ROOT" -c core.quotePath=off ls-tree -r --name-only "$TIP" -- progress 2>/dev/null \
  | { grep -E "^progress/(subtasks/[^/]+/)?[^/]+/${ID}-[^/]*\\.md\$" || true; })"
case "$ID" in *-s[0-9]*) : ;; *) PATHS="$(printf '%s\n' "$PATHS" | { grep -vE "/${ID}-s[0-9]+-[^/]*\\.md\$" || true; })" ;; esac
N="$(printf '%s\n' "$PATHS" | grep -c . || true)"
if [ "$N" -eq 0 ]; then
  kit_refuse 1 card-not-on-trunk \
    "Error: ${ID} is in no progress/ column on ${TRUNK_REF} @ $(git -C "$ROOT" rev-parse --short "$TIP") (as last fetched)." \
    "Next: git fetch the trunk and re-run; a card that is only on a branch or in a local commit has no verdict yet — commit it to the trunk with ./scripts/register-commit.sh or finish the landing, then re-run."
elif [ "$N" -gt 1 ]; then
  kit_refuse 1 card-ambiguous \
    "Error: more than one file on ${TRUNK_REF} claims ${ID}:" \
    "$(printf '%s\n' "$PATHS" | sed 's/^/    /')" \
    "Next: two cards sharing an id is a board defect — run ./scripts/check-board.sh, and re-run this with the right card's id."
fi
CARD_PATH="$PATHS"
COLUMN="$(basename "$(dirname "$CARD_PATH")")"

SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/read-verdict.XXXXXX")" || { echo "read-verdict: could not make a scratch directory." >&2; exit 1; }   # exit-class: internal
kit_on_exit 'rm -rf "$SCRATCH"'
CARD="$SCRATCH/card.md"
git -C "$ROOT" show "${TIP}:${CARD_PATH}" > "$CARD" \
  || { echo "read-verdict: git could not read ${CARD_PATH} at ${TIP}." >&2; exit 1; }   # exit-class: internal

echo "${ID} on ${TRUNK_REF} @ $(git -C "$ROOT" rev-parse --short "$TIP") (as last fetched, not fetched now)"
echo "column: ${COLUMN}"
echo "path:   ${CARD_PATH}"

if ! grep -qE '^## QA Verdict[[:space:]]*$' "$CARD"; then
  kit_refuse 1 card-has-no-verdict-table \
    "Error: ${ID} sits in ${COLUMN}/ on ${TRUNK_REF} and has no '## QA Verdict' table — there is no verdict to read." \
    "Next: the verdict is the committed table; until QA has written one to the trunk the reply decides nothing. Re-dispatch the review or wait for the QA leg to commit its table."
fi

# --branch: the revision the landing would read code at, resolved as the landing resolves it (lib/branch-rev.sh), or the <ref> given.
READ_REV="$TIP"
if [ "$BRANCH_MODE" -eq 1 ]; then
  if [ -n "$BRANCH_REF" ]; then
    _rv_name="$BRANCH_REF"
    READ_REV="$(git -C "$ROOT" rev-parse --verify --quiet "${BRANCH_REF}^{commit}" 2>/dev/null || true)"
  else
    _rv_name="$(kit_card_field "$CARD" branch)"; READ_REV=""
    if _rv_ref="$(kit_card_branch_rev "$ROOT" "$_rv_name" -)"; then
      READ_REV="$(git -C "$ROOT" rev-parse --verify --quiet "${_rv_ref}^{commit}" 2>/dev/null || true)"
    fi
  fi
  if [ -z "$READ_REV" ] && [ -n "$BRANCH_REF" ]; then
    kit_refuse 1 read-verdict-branch-unresolved \
      "Error: --branch: '${_rv_name}' (the <ref> given) names no commit in this repository, so there is no branch tip to read ${ID}'s table at. Nothing was read." \
      "Next: git fetch ${TRUNK_REF%%/*} and re-run, or name another revision: ./scripts/read-verdict.sh --branch=<ref> ${ID}. Without --branch it reads the trunk alone."
  elif [ -z "$READ_REV" ]; then
    kit_refuse 1 read-verdict-branch-unresolved \
      "Error: --branch: ${ID}'s branch: line names '${_rv_name:-}', and no local branch of that name exists here. The landing reads the local branch only (finish-pr.sh refuses branch-not-found), so there is nothing to read as it would. Nothing was read." \
      "Next: create the local branch from the remote and re-run:  git fetch ${TRUNK_REF%%/*} '${_rv_name:-<branch>}:${_rv_name:-<branch>}'  or read the pushed tip explicitly: ./scripts/read-verdict.sh --branch ${TRUNK_REF%%/*}/${_rv_name:-<branch>} ${ID}. Without --branch it reads the trunk alone."
  fi
  echo "read at ${_rv_name}@$(git -C "$ROOT" rev-parse --short "$READ_REV") for code, ${TRUNK_REF} @ $(git -C "$ROOT" rev-parse --short "$TIP") for records, or the branch for one it changed and the trunk does not show (as the landing reads them; not fetched now)"
fi

echo "verdicts:"
ROWS="$(kit_qa_verdict_rows "$CARD")"
while IFS= read -r row; do
  [ -n "$row" ] || continue
  v="$(kit_md_row_cell "$row" 2 | tr -d '`*')"
  printf '  %-14s %s\n' "$(kit_md_row_cell "$row" 1)" "${v:-(blank)}"
done <<< "$ROWS"

# _rv_landing <rev> — the landing's own read of this table with the branch at <rev>: the table, then whether the branch's code and documents are the ones the verdict saw. A slice has no landing of its own.
_rv_landing() {
  kit_qa_verdict_check "$CARD" "$ID" "$ROOT" "$1" "$TIP" || return   # return-class: relay
  case "$CARD_PATH" in progress/subtasks/*) return 0 ;; esac
  kit_verdict_code_check "$ROOT" "$TRUNK_REF" "$ID" "$CARD_PATH" "$(kit_card_field "$CARD" branch)" "$1" "${TRUNK_REF%%/*}" QA
}
# The landing gate's own verdict on this table at this tip. The gate records its refusal through
# kit_refuse; that record goes to the scratch directory, so the project's own is untouched.
GATE_OUT="$( KIT_PROGRESS_DIR="$SCRATCH/rec"
  if [ "$BRANCH_MODE" -eq 1 ]; then _rv_landing "$READ_REV"; else kit_qa_verdict_check "$CARD" "$ID" "$ROOT" "$READ_REV" "$TIP"; fi 2>&1 )"; GATE_RC=$?
if [ "$GATE_RC" -eq 0 ]; then
  echo "landing gate: would ACCEPT this table"
else
  rule="$(sed -n 's/.*refusal=\([a-z0-9-]*\).*/\1/p' "$SCRATCH"/rec/*.tsv 2>/dev/null | sed -n '1p')"
  echo "landing gate: would REFUSE this table (${rule:-exit $GATE_RC})"
  # One class: its first three lines. Several (the gate's head line, `… has <n> problems: <rule ids>.`): the head and each class's Error: line.
  several=0
  case "$GATE_OUT" in *"'s QA Verdict table has "*" problems: qa-verdict-"*) several=1 ;; esac
  if [ "$several" -eq 1 ]; then
    printf '%s\n' "$GATE_OUT" | awk '/^Error: .*QA Verdict table has [0-9]+ problems: qa-verdict-/{h=1} h && /^Error: /' | sed 's/^/  /'
  else
    printf '%s\n' "$GATE_OUT" | sed -n '1,3p' | sed 's/^/  /'
  fi
  # a HUMAN_NEEDED row's way out is its Next (the line the cut above drops): the question is the human's to answer. The rule is the
  # first class the gate names, so its Next: block is the first, ending where a further class's Error: line begins.
  case "$rule" in qa-verdict-human-needed) printf '%s\n' "$GATE_OUT" | awk '/^Next:/{p=1} p && /^Error: /{exit} p' | sed '/NOTHING WAS CHANGED/d' | sed 's/^/  /' ;; esac
  # A HUMAN_NEEDED row is a question waiting on a person, not a defect in the work: each one names the question it cites (the
  # row's `artifact` pointer, .claude/roles/qa.md § Definition of Pass vs Fail), so the REFUSE above reads as the wait it is.
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    [ "$(kit_md_row_cell "$row" 2 | tr -d '`*')" = HUMAN_NEEDED ] || continue
    _rv_ac="$(kit_md_row_cell "$row" 1)"; _rv_q=""
    case "$(kit_md_row_cell "$row" 3 | tr -d '`*')" in artifact) _rv_q="$(kit_md_row_cell "$row" 4 | tr -d '`' | awk '{print $1; exit}')" ;; esac
    if [ -n "$_rv_q" ]; then
      echo "waiting on a human: ${_rv_q} (${_rv_ac})"
    else
      echo "waiting on a human: ${_rv_ac} cites no question; ./scripts/ask.sh writes one, cited as the row's artifact pointer (.claude/roles/qa.md § Definition of Pass vs Fail)."
    fi
  done <<< "$ROWS"
  # the note explains a refusal that is only the deferred evidence: with several classes it is given only when every class named is one
  # of those two, since beside any other class there is a real defect
  case "$rule" in qa-verdict-pointer-unresolved|qa-verdict-quote-not-found) deferred_rule=1 ;; *) deferred_rule=0 ;; esac
  # Under --branch the branch was read, so a refusal is not the deferred evidence the notes below explain.
  [ "$BRANCH_MODE" -eq 0 ] || deferred_rule=0
  if [ "$several" -eq 1 ]; then
    for cls in $(printf '%s\n' "$GATE_OUT" | sed -n "s/^Error: .*QA Verdict table has [0-9]* problems: \(qa-verdict-.*\)\.\$/\1/p" | sed -n '1p' | tr -d ','); do
      case "$cls" in qa-verdict-pointer-unresolved|qa-verdict-quote-not-found) ;; *) deferred_rule=0 ;; esac
    done
  fi
  if [ "$deferred_rule" -eq 1 ]; then
    # The REFUSE is the wait for a merge only when the landing's own read of this table (code at the branch, a record at the
    # trunk or where the branch changed it) accepts it: a record neither holds, or a line the branch does not have, is refused there too.
    _rv_branch="$(kit_card_field "$CARD" branch)"
    if _rv_ref="$(kit_card_branch_rev "$ROOT" "$_rv_branch" "${TRUNK_REF%%/*}")"; then
      if git -C "$ROOT" merge-base --is-ancestor "$_rv_ref" "$TIP" 2>/dev/null \
         || [ "${CARD_PATH%/*}" = progress/qa_complete ] || [ "${CARD_PATH%/*}" = progress/done ] || kit_landed_squash "$ROOT" "$TIP" "$ID" "$CARD_PATH" "$_rv_branch" >/dev/null; then
        :   # merged (or no commit of its own), or landed by a squash and the branch kept: nothing is waiting, the REFUSE is real
      elif ( KIT_PROGRESS_DIR="$SCRATCH/rec-landing" _rv_landing "$(git -C "$ROOT" rev-parse "${_rv_ref}^{commit}")" ) >/dev/null 2>&1; then
        echo "note: ${ID} is in ${COLUMN}/ and its branch ${_rv_branch} is not merged into ${TRUNK_REF}. What its rows cite is on its branch, and read as the landing reads it the table is accepted, so this REFUSE is expected until the landing merges."
      else
        _rv_show="${_rv_ref#refs/heads/}"; _rv_show="${_rv_show#refs/remotes/}"
        echo "note: ${ID} is in ${COLUMN}/ and its branch ${_rv_branch} is not merged into ${TRUNK_REF}, but the landing would refuse this table too: it reads code at the branch, and every other path (evidence, a doc) at the trunk, or at the branch where the branch changed it. See why with  ./scripts/read-verdict.sh --branch=${_rv_show} ${ID}"
      fi
    elif [ "$COLUMN" = "dev_complete" ]; then
      case "$_rv_branch" in ''|n/a|null) ;; *)
        echo "note: ${ID} is in dev_complete/ and its branch ${_rv_branch} is in no local or fetched ref here, so whether the landing would accept this table was not read: git fetch ${TRUNK_REF%%/*} and re-run." ;;
      esac
    fi
  fi
  if [ "$CHECK" -eq 1 ]; then
    echo "read-verdict: --check: the landing gate would REFUSE ${ID}'s table (${rule:-gate status $GATE_RC}); status 3 is that answer, not a refusal, and nothing is recorded." >&2
    exit 3   # exit-class: predicate (the answer --check asks for: no state of the caller's forbids anything, so no refusal record)
  fi
fi
exit 0
