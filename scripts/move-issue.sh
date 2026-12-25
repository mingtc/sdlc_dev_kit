#!/usr/bin/env bash
# KIT-CLASS: KIT — the board move — the one way status changes. See process/EXTRACTION.md.
# Move an issue file between progress/* folders, append an Activity log
# entry, and commit on the trunk — the atomic status transition.
#
# All kanban git ops happen inside a STANDING worktree pinned to the trunk
# (`.kanban-wt/`, gitignored, bootstrapped on first use). The operator's
# current checkout is NEVER switched. The script:
#   0. Probes the TRUNK REF for the named card first (`git ls-tree` on <remote>/<trunk>,
#      no checkout), so a mistyped id refuses without leaving a worktree behind. The
#      probe may only REFUSE; it falls through whenever it cannot answer.
#   1. Takes a lock, bootstraps + syncs the kanban worktree to <remote>/<trunk>.
#   2. Moves the file (git mv) inside the worktree.
#   3. Appends `- DATE [ROLE] → TARGET: NOTE` to the end of the file (--note-only: `- DATE [ROLE] NOTE: <note>`).
#   4. Commits with `[ROLE] <ID> → TARGET: NOTE`, pushes HEAD → <trunk>.
#   5. Fast-forwards the main checkout IF it's clean-on-<trunk> (board view).
#
# There is no dirty-tree refusal and no detached-HEAD refusal — the kanban
# worktree is a separate working surface, so the current checkout's state is
# irrelevant, except that its scripts/ must be the trunk's committed copy (it refuses
# naming the files otherwise). Run this from anywhere else (the trunk, a feature
# worktree, or .kanban-wt).
#
# Usage:
#   ./scripts/move-issue.sh <ID> <target> --role <R> [--note "..."] [--discard-dirty] [--set-pr <val>] [--landed-at <sha> | --squash <sha>]
#   ./scripts/move-issue.sh <ID> --note-only --role <R> --note "..."   # record WITHOUT moving
#
#   Exit status: 0 done; 1 refused (the refusal names its Next:) or too few arguments; 2 a bad option, an option missing its value, or --role left out (a note that is required and missing is refused with 1).
#
#   <R> = @ROLE_SET@
#
# TWO OPERATIONS, and they are not a flag apart — they are different acts:
#   A MOVE changes the card's container, which IS its status, and records that it
#   did. A NOTE-ONLY APPEND records something on the card and changes no status.
#   Exactly one of them per invocation.
#
#   Use --note-only when a card must carry a record BEFORE the act it authorizes (a budget,
#   a ruling) while it already sits in the right column; the move refuses that as a no-op.
#
# Target folders: @TARGET_FOLDERS@
#   (done/ is the permanent home for completed stories, populated by archive.sh sweeping
#    qa_complete/; a move there from any other column is refused.)
#   (declined/ is for a card that was considered and REFUSED. Like blocked/, it
#    requires --note: the reason is the entire reason to keep the card. It is not
#    swept — its value is being browsable.)
#   (dev_complete/ refuses a card that still carries the card template's own title or acceptance line, or
#    whose `forks:` field the landing's own check would refuse, so the author meets it at hand-off; the card's `branch:` tip is read when it resolves.)
#   (qa_complete/ and done/ refuse a PARENT while any card under progress/subtasks/<ID>/
#    is outside qa_complete/ and declined/: a parent advances only when every subtask is reviewed
#    or declined.)
#   (qa_complete/ also refuses a card whose `## QA Verdict` table the landing would refuse, read on the
#    trunk's copy of the card and its pointers at the trunk tip: the direct-to-trunk route and a
#    by-hand landing meet the same check finish-pr.sh runs. A table filled in a local commit that is
#    not on the trunk is the template to this check; commit it to the trunk with
#    ./scripts/register-commit.sh first. It also refuses an AC bullet whose text changed after the
#    card left todo/ without a `[decision: D-NN]` on that bullet: the landing's AC-drift check. Without
#    --landed-at it then runs the trunk's `scripts/verify.sh --quick` on the trunk tip in a fresh worktree
#    and refuses on a red, a runner that did not run or a gate that could not run: a card no finish-pr.sh
#    landing gated does not reach qa_complete/ over a red trunk.)
#   (in_progress/ and dev_complete/ warn, never refuse, when a `blocked_by` card is not in
#    qa_complete/ or done/ on the trunk.)
#   (a move also runs each scripts/move-check.d/<target>/<NN>-<name>.sh the trunk holds, after the
#    checks above and before anything changes; one that refuses, or fails to answer, refuses the move
#    — process/contracts/board-mover.md § 3. finish-pr.sh runs them before its squash, so its
#    --landed-at move runs none.)
#
# Flags:
#   --note-only      Append an Activity entry and publish it WITHOUT moving the
#                    card. Takes no target; --note is REQUIRED (the note is the
#                    entire content). The entry is written so the drift report
#                    reads it as un-judgeable rather than as a status
#                    declaration, and a note that would read as one is refused.
#   --note "..."     Activity-log body. On a move it defaults to "git mv to
#                    <target>/." — except for blocked/, which requires a real one:
#                    a parked card whose blocker is not written down cannot be
#                    unparked by anyone but whoever parked it. A move to qa_complete/
#                    that checks the verdict itself ends the entry with
#                    " (verdict read at <sha>)", the revision the QA Verdict was read at.
#   --discard-dirty  If the kanban worktree holds uncommitted tracked changes (a
#                    half-applied move, a loose pr: edit), discard them instead of
#                    aborting. Without it, such state ABORTS the op rather than
#                    being silently reset --hard away.
#
#                    WAIT, NEVER DISCARD — process/contracts/board-mover.md § 2.
#                    The kanban worktree is SHARED between lanes, so uncommitted
#                    state in it may be ANOTHER lane's work-in-progress. The
#                    default on a collision is therefore to stop, print what was
#                    found and both ways out, and exit non-zero: wait and re-run,
#                    never clean up and proceed. Waiting costs a re-run;
#                    discarding costs someone else's session, and it succeeds
#                    silently.
#
#                    --discard-dirty is SINGLE-OPERATOR-ONLY. Use it when you know
#                    the dirty state is your own half-applied move. In any run with
#                    a second lane — a parallel worker, an orchestrated tranche, a
#                    background job that also moves cards — it can destroy work you
#                    never saw.
#   --landed-at <sha>  Normally passed by finish-pr.sh (by hand only in the recovery it prints after its checks), on a
#                    move to qa_complete: the squash commit it just
#                    landed after checking the branch. The `## QA Verdict` and AC-drift checks are skipped for
#                    that move (a refusal after the squash would leave the code merged with the card still
#                    in dev_complete/). <sha> must be one of that card's squash commits on the trunk later
#                    than its last move into the column it leaves, or the move is refused; the skip is
#                    printed and recorded. Without it, the one such squash is recorded and nothing is
#                    skipped, and two or more refuse (landed-at-ambiguous), naming each with --squash.
#   --squash <sha>   On a move to qa_complete: names which of the card's squash commits (as above) is its
#                    landing, where it has two or more. It is recorded, and every check still runs.
#   --set-pr <val>   Persist <val> into the moved file's `pr:` frontmatter, staged
#                    into the SAME commit as the rename + Activity append.
#                    Because the rewrite happens AFTER kwt_sync (in $KWT), it survives
#                    the sync's reset --hard. Idempotent: an already-correct `pr:` line
#                    is left byte-unchanged (no spurious diff). Any trailing comment on
#                    the line is dropped.
#
#                    WHO CALLS IT: nothing shipped does. A FORGE FLAVOUR would pass its
#                    PR/MR reference here (process/GIT-HOSTING.md); the shipped
#                    finish-pr.sh has none to pass.
#
# (There is deliberately no --no-commit: an uncommitted batch blocks every later board
#  operation. Each move commits + pushes.)
#
# Examples:
#   ./scripts/move-issue.sh <PREFIX>-001 in_progress --role Dev \
#     --note "Picked up. Branch: feature/<PREFIX>-001-<slug>."
#
#   ./scripts/move-issue.sh <PREFIX>-001 dev_complete --role Dev \
#     --note "Ready for review. Branch pushed; gates green."
#
#   ./scripts/move-issue.sh <PREFIX>-014 in_progress --role QA \
#     --note "Review — FAIL on AC. AC unmet: help text missing the example."
#
#   The `--role` value above IS AN EXAMPLE VALUE: this tree accepts the set rendered at `<R> =`,
#   which process/EXTRACTION.md § 2.4 locates. Substitute one of yours.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# THE TOOL THAT MOVES A CARD IS THE TRUNK'S COMMITTED COPY, as finish-pr.sh's is for a landing: a
# branch, or a local edit, may not rewrite the checks that judge a move. The comparison is plain shell
# and runs BEFORE any file below is sourced, so it leans on none of them; the trunk is resolved as
# lib/kanban-worktree.sh's kwt_resolve does. THE LIST IS DERIVED, never counted: every file this script
# sources, directly or through a library, plus the script it reads a declaration from. The self-test
# fails when a sourced file is missing from it.
_held_files="
check-board.sh
lib/addon-check.sh
lib/agent-form.sh
lib/agent-record.sh
lib/attrib-trailer.sh
lib/board-properties.sh
lib/branch-rev.sh
lib/card-field.sh
lib/decision-register.sh
lib/exit-trap.sh
lib/glob-array.sh
lib/hat-file.sh
lib/hold-output.sh
lib/kanban-worktree.sh
lib/mutants.sh
lib/pm-field.sh
lib/progress-record.sh
lib/push-retry.sh
lib/qa-gate.sh
lib/refuse.sh
lib/role-set.sh
lib/status-folders.sh
lib/usage.sh
move-issue.sh
"
_held_help=false
for _a in "$@"; do case "$_a" in -h|--help) _held_help=true ;; esac; done   # a usage request always succeeds
_held_rem="${KWT_REMOTE:-origin}"
_held_trunk="$(git symbolic-ref --short "refs/remotes/$_held_rem/HEAD" 2>/dev/null || true)"
_held_trunk="${_held_trunk#"$_held_rem"/}"
[ -n "$_held_trunk" ] || _held_trunk="$(git config --get init.defaultBranch 2>/dev/null || true)"
[ -n "$_held_trunk" ] || _held_trunk="${KWT_TRUNK_LAST_RESORT:-main}"
# git runs from the working directory, the repository this tool goes on to change, not the one this
# copy of scripts/ sits in. Its own fetch: the comparison cannot wait for kwt_sync. A failed fetch
# (offline) compares against the last one's ref.
[ "$_held_help" = true ] || git fetch "$_held_rem" "$_held_trunk" --quiet >/dev/null 2>&1 || true
_held_off=""; _held_noref=false
# With no trunk ref to read there is nothing to compare with, and that is not a pass: it is decided
# here, before anything is sourced, so nothing sourced can change it. It is a refusal whenever the
# repository holds a commit; with no commit at all, an empty repository, the bootstrap refuses it by name.
if [ "$_held_help" = true ]; then
  :
elif _held_c="$(git rev-parse --verify --quiet "$_held_rem/$_held_trunk^{commit}" 2>/dev/null)" && [ -n "$_held_c" ]; then
  # ONE LISTING OF ONE COMMIT JUDGES EVERY FILE, and one hash-object reads the files here as they are on disk (--no-filters: a checkout that converted line
  # endings differs, as it does byte by byte; a mode is not compared). The four GIT_*_PATHSPECS are off for the listing,
  # since ls-tree dies under some of them. A listing that fails names no file, so every file here is one the trunk lacks. A hash
  # that fails or comes back short is taken again file by file, and a file still without one differs: neither can pass.
  _held_nl=$'\n'; _held_tab=$'\t'; _held_ps=(); _held_at=(); _held_i=0
  for _f in $_held_files; do
    _held_ps+=("scripts/$_f")
    [ ! -e "$SCRIPT_DIR/$_f" ] || _held_at+=("$SCRIPT_DIR/$_f")
  done
  _held_ls="$(GIT_LITERAL_PATHSPECS=0 GIT_NOGLOB_PATHSPECS=0 GIT_GLOB_PATHSPECS=0 GIT_ICASE_PATHSPECS=0 git ls-tree --full-tree "$_held_c" "${_held_ps[@]}" 2>/dev/null)" || _held_ls=""
  _held_ls="$_held_nl$_held_ls$_held_nl"
  _held_h="$(git hash-object --no-filters ${_held_at[@]+"${_held_at[@]}"} 2>/dev/null)" || _held_h=""
  _held_h=($_held_h)
  if [ "${#_held_h[@]}" -ne "${#_held_at[@]}" ]; then
    _held_h=()
    for _f in ${_held_at[@]+"${_held_at[@]}"}; do
      _held_id="$(git hash-object --no-filters "$_f" 2>/dev/null)" || _held_id=""
      _held_h+=("${_held_id:-unread}")
    done
  fi
  for _f in $_held_files; do
    _held_id=""   # the trunk's, empty when it lacks the file
    case "$_held_ls" in *"${_held_tab}scripts/$_f$_held_nl"*) _held_id="${_held_ls%%"${_held_tab}scripts/$_f$_held_nl"*}"; _held_id="${_held_id##* }" ;; esac
    if [ "$SCRIPT_DIR/$_f" = "${_held_at[$_held_i]:-}" ]; then
      { [ -n "$_held_id" ] && [ "${_held_h[$_held_i]}" = "$_held_id" ]; } || _held_off="$_held_off scripts/$_f"
      _held_i=$((_held_i + 1))
    elif [ -n "$_held_id" ]; then   # on the trunk, and not here
      _held_off="$_held_off scripts/$_f"
    fi
  done
elif ! _held_rl="$(git rev-list -n 1 --all 2>/dev/null)" || [ -n "$_held_rl" ]; then   # a failing rev-list is not an empty one
  _held_noref=true
fi
if [ -n "$_held_off" ] || [ "$_held_noref" = true ]; then
  if [ "$_held_noref" = true ]; then
    _held_err="Error: cannot tell whether the tool that moves a card here is ${_held_trunk}'s committed copy: no ${_held_rem}/${_held_trunk} ref could be read
       (the fetch failed, or this directory is not a clone of the project). NOTHING WAS CHANGED. (lander-not-trunk-copy)"
    # kit-route: git remote set-head => the operator's act, named so in this Next:
    _held_next="Next: fetch the trunk (git fetch ${_held_rem} ${_held_trunk}); if ${_held_trunk} is not your trunk, setting it with
       git remote set-head ${_held_rem} <your-trunk> is the operator's act: file it through ./scripts/ask.sh and carry on; then re-run."
  else
    _held_err="Error: the tool that moves a card here is not ${_held_trunk}'s committed copy — these differ from
       ${_held_rem}/${_held_trunk} (changed on this branch or locally, or older than the trunk's):
      ${_held_off}
       A branch or a local edit may not change the tool that judges a move. NOTHING WAS CHANGED. (lander-not-trunk-copy)"
    _held_local="$( { git -C "$SCRIPT_DIR/.." diff --name-only --no-renames --diff-filter=MTD HEAD -- $_held_off 2>/dev/null || true; } | tr '\n' ' ')"
    _held_edit=""
    if [ -n "$_held_local" ]; then
      _held_edit="
       Uncommitted edits here (${_held_local%% }): to drop them, git checkout HEAD -- ${_held_local%% }
       to keep them, commit and land them through the trunk's copy, then re-run."
    fi
    _held_untr="$( { git -C "$SCRIPT_DIR/.." ls-files --others --exclude-standard -- $_held_off 2>/dev/null || true; } | tr '\n' ' ')"
    if [ -n "$_held_untr" ]; then
      _held_edit="${_held_edit}
       Untracked here (${_held_untr%% }): not part of the trunk's copy; commit and land it through the trunk's copy, or delete it (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
    fi
    _held_next="Next: bring the scripts here to the trunk's. A branch that is only behind them (it changed none of
       them) and not pushed is brought up to date in place:  git fetch ${_held_rem} && git rebase ${_held_rem}/${_held_trunk}
       Otherwise (a pushed branch, rebased, owes a force push, the operator's act) run the trunk's copy of this command, from the main checkout on ${_held_trunk}, freshly pulled:
         git switch ${_held_trunk} && git pull --ff-only && ./scripts/move-issue.sh <the same arguments>${_held_edit}
       If the trunk's copy cannot do this, ask the human: there is no override."
  fi
  # THE TOOL ACTS ON THE REPOSITORY OF THE WORKING DIRECTORY, not the one its own scripts/ sits in. Run by path from another repository, the trunk it cannot find
  # is that repository's, and a Next: that says to fetch it sends the reader the wrong way: say whose project each is.
  _held_mine="$(cd "$SCRIPT_DIR/.." 2>/dev/null && _gc="$(git rev-parse --git-common-dir 2>/dev/null)" && [ -n "$_gc" ] && cd "$_gc" 2>/dev/null && pwd -P || true)"
  _held_here="$(_gc="$(git rev-parse --git-common-dir 2>/dev/null)" && [ -n "$_gc" ] && cd "$_gc" 2>/dev/null && pwd -P || true)"
  if [ -n "$_held_mine" ] && [ "$_held_here" != "$_held_mine" ]; then
    if [ -n "$_held_here" ]; then _held_where="repository ${_held_here%/.git}"; else _held_where="which is not inside a git repository"; fi
    _held_err="$_held_err
       The working directory ($PWD, $_held_where) is not the project this copy of the tool belongs to (${_held_mine%/.git}): the tool acts on the repository it is run from."
    _held_next="Next: run it from inside ${_held_mine%/.git} (the directory a session starts in is the operator's to set: file it through ./scripts/ask.sh and carry on), or use the scripts/ of the repository you are in. If you meant this directory, the steps below apply.
       ${_held_next#Next: }"
  fi
  # NOTHING IS SOURCED HERE, not even the refusal helper: a library that has just failed the comparison
  # could redefine `exit`. So the refusal is printed in plain shell, and its progress record is not written.
  printf '%s\n%s\n' "$_held_err" "$_held_next" >&2
  exit 1   # exit-class: internal
fi
unset _held_files _held_help _held_rem _held_trunk _held_off _held_noref _held_rl _held_c _held_nl _held_tab _held_ps _held_at _held_i _held_ls _held_h _held_id _held_mine _held_here _held_where _a _f

# shellcheck source=lib/kanban-worktree.sh
. "$SCRIPT_DIR/lib/kanban-worktree.sh"
KWT_TAKES_DISCARD=true   # this command takes --discard-dirty, so the sync's dirty refusal names it
# A reader that closes our output (`| head -1`) must not stop us between the commit and the push.
kwt_hold_output

# --help renders this file's header block; scripts/lib/usage.sh states the window rule.
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"

# The `forks:` check a move to dev_complete runs: lib/qa-gate.sh's kit_forks_check, the one reader
# finish-pr.sh also calls at the landing.
# shellcheck source=lib/decision-register.sh
. "$SCRIPT_DIR/lib/decision-register.sh"
# shellcheck source=lib/qa-gate.sh
. "$SCRIPT_DIR/lib/qa-gate.sh"
# The static check on QA's mutant files, which a move to qa_complete/ runs and which runs nothing (lib/mutants.sh).
# shellcheck source=lib/mutants.sh
. "$SCRIPT_DIR/lib/mutants.sh"
# shellcheck source=lib/branch-rev.sh
. "$SCRIPT_DIR/lib/branch-rev.sh"
# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"
# THE ROLE SET IN THE HEADER IS A TOKEN, expanded at print time from the hook through
# scripts/lib/role-set.sh (process/EXTRACTION.md § 2.4), so there is no literal copy for
# `kit-init --roles` to miss. GUARDED: under `set -e` a missing library would abort the
# usage path, which must always succeed (issue-creation.md § 3).
# shellcheck source=lib/role-set.sh
[ -r "$SCRIPT_DIR/lib/role-set.sh" ] && . "$SCRIPT_DIR/lib/role-set.sh"

# ── THE PROGRESS RECORD — OPTIONAL (process/contracts/progress-record.md). This script is the
#    role-side consumer: the caller's --role and id assign the `<role>:<issue-id>` actor, so no
#    role doc reports it. Guarded like role-set.sh; absent, every call is a no-op.
#    lib/refuse.sh (sourced above) loads lib/progress-record.sh itself; this is only the fallback for a tree that lacks it.
command -v kit_progress >/dev/null 2>&1 || kit_progress() { :; }

# THE TARGETS THIS TOOL ACCEPTS are the board's status folders, from the one file that declares
# them; the header token, the refusal and the checks below read the variable.
# shellcheck source=lib/status-folders.sh
. "$SCRIPT_DIR/lib/status-folders.sh"
TARGET_FOLDERS="$KIT_STATUS_FOLDERS"

usage() {   # the path is an ARGUMENT — see lib/usage.sh
  local roles tok='@ROLE_SET@'
  if command -v kit_role_display >/dev/null 2>&1; then
    roles="$(kit_role_display "$SCRIPT_DIR/.." || true)"
  fi
  # EVERY DEGRADATION NAMES THE SEAM, never the shipped set: a guess that is right about the kit
  # and wrong about this project is the defect being removed, not a fallback from it.
  [ -n "${roles:-}" ] \
    || roles='as declared in scripts/githooks/commit-msg (ROLE_PREFIXES) — scripts/lib/role-set.sh is absent, so not listed'
  # SUBSTITUTED BY POSITION, NOT BY PATTERN: `sed` would read a `|`-bearing replacement through
  # its delimiter rules and awk's gsub would read a `&` as the whole match.
  kit_usage "${BASH_SOURCE[0]}" | ROLE_SET_DISPLAY="$roles" TARGETS_DISPLAY="${TARGET_FOLDERS//|/ | }" \
    LC_ALL=C awk -v t="$tok" -v t2='@TARGET_FOLDERS@' '
    function swap(s, tk, v,   i) { i = index(s, tk); return i ? substr(s, 1, i-1) v substr(s, i + length(tk)) : s }
    { print swap(swap($0, t, ENVIRON["ROLE_SET_DISPLAY"]), t2, ENVIRON["TARGETS_DISPLAY"]) }'
}

# --help ALWAYS SUCCEEDS, in any position, and is answered BEFORE any argument is interpreted:
# the arity check below would take a bare `--help`, and an option's value slot would publish it.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

# A DASH-LEADING FIRST TOKEN IS AN OPTION, NEVER AN ID, and is refused BEFORE the arity test,
# which would otherwise report it as a missing argument without naming it (issue-creation.md § 3).
case "${1:-}" in
  -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
esac

if [ $# -lt 2 ]; then usage >&2; exit 1; fi

ISSUE_ID="$1"; shift
kit_require_issue_id "$ISSUE_ID" "<issue-id>"

# THE TARGET IS POSITIONAL AND OPTIONAL, because --note-only is a DIFFERENT
# OPERATION rather than a move with a missing argument: it records without
# moving, so there is no target to name (contracts/board-mover.md § 2). A leading
# `--` therefore means "no positional target"; anything else is the target.
TARGET=""
case "${1:-}" in
  -*) ;;                              # `-*`, not `--*`: a single-dash token is an option
                                      # too, and taking it as the target renamed a typo
                                      # into a board column that does not exist.
  *)   TARGET="$1"; shift ;;
esac
ROLE=""; NOTE=""; SET_PR=""; NOTE_ONLY=0; LANDED_AT=""; SQUASH=""; QA_READ_NOTE=""
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}


while [ $# -gt 0 ]; do
  case "$1" in
    --role) need_val "$@"; ROLE="$2"; shift 2 ;;
    --note) need_val "$@"; NOTE="$2"; shift 2 ;;
    --note-only) NOTE_ONLY=1; shift ;;
    --set-pr) need_val "$@"; SET_PR="$2"; shift 2 ;;
    --landed-at) need_val "$@"; LANDED_AT="$2"; shift 2 ;;
    --squash) need_val "$@"; SQUASH="$2"; shift 2 ;;
    --discard-dirty) KWT_DISCARD_DIRTY=true; shift ;;
    # An unrecognised option exits 2; a surplus positional exits 1 (issue-creation.md § 3).
    -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) echo "Unknown arg: $1" >&2; usage >&2; exit 1 ;;
  esac
done

# EXACTLY ONE OF THE TWO OPERATIONS. Both, or neither, is a caller who does not
# know which one they wanted — and guessing between "move it" and "do not move
# it" is the one guess this tool must never make.
if [ "$NOTE_ONLY" -eq 1 ] && [ -n "$TARGET" ]; then
  kit_refuse 1 note-only-takes-no-target \
    "Error: --note-only records WITHOUT moving, so it takes no target (got '$TARGET')." \
    "Next: to move and record in one act:  $0 $ISSUE_ID $TARGET --role <R> --note \"…\"; to record without moving, drop '$TARGET'."
fi
if [ "$NOTE_ONLY" -eq 0 ] && [ -z "$TARGET" ]; then
  echo "Error: no target given. Name a target folder to MOVE, or pass --note-only to RECORD without moving." >&2
  usage >&2; exit 1
fi

if [ -n "$LANDED_AT" ] && { [ "$NOTE_ONLY" -eq 1 ] || [ "$TARGET" != "qa_complete" ]; }; then
  kit_refuse 1 landed-at-wrong-target \
    "Error: --landed-at belongs to a move to qa_complete (got '${TARGET:-no target}')." \
    "Next: re-run without --landed-at."
fi
if [ -n "$SQUASH" ] && { [ "$NOTE_ONLY" -eq 1 ] || [ "$TARGET" != "qa_complete" ]; }; then
  kit_refuse 1 squash-wrong-target \
    "Error: --squash belongs to a move to qa_complete (got '${TARGET:-no target}')." \
    "Next: re-run without --squash."
fi
if [ -n "$SQUASH" ] && [ -n "$LANDED_AT" ]; then
  kit_refuse 1 squash-with-landed-at \
    "Error: --squash and --landed-at both name a landing: --landed-at is finish-pr.sh's route and skips the checks, --squash runs them." \
    "Next: re-run with --squash <sha> alone (or with --landed-at alone where the recovery finish-pr.sh printed after its own checks gives it)."
fi

# A NOTE IS ONE LINE: it becomes ONE Activity bullet, and a second line of it was written as a second bullet (a forged entry under another role and date, or a
# heading) with the call returning 0. The commit subject is folded to one line already; the card's entry is refused rather than folded, because the caller who
# typed two lines meant two things.
case "$NOTE" in
  *$'\n'*)
    kit_refuse 1 note-holds-newline \
      "Error: --note holds a newline. A note is written as ONE Activity entry; a second line would be a second entry under another role and date. Nothing was changed." \
      "Next: re-run with the note on one line (say it in one sentence, or run --note-only once per entry)." ;;
esac

# A NOTE-ONLY APPEND WITHOUT A NOTE IS AN EMPTY RECORD. The move has a defensible
# default note ("git mv to <target>/.") because the move itself is the fact being
# recorded; a note-only append has no such fact — the note IS the whole content.
if [ "$NOTE_ONLY" -eq 1 ] && [ -z "$NOTE" ]; then
  kit_refuse 1 note-only-needs-note \
    "Error: --note-only requires --note \"…\" — the note is the entire content of the entry." \
    "Next: re-run with  --note \"<what to record>\"."
fi

# A NOTE-ONLY ENTRY MAY NOT EMIT A STATUS DECLARATION. check-board's folder-vs-Activity arm
# reads the first `→ <folder>` of the last Activity bullet that carries one (with none, a
# backticked `<folder>` in the last bullet) as the card's declared status. The formatter below emits none; this refuses one in the note itself.
if [ "$NOTE_ONLY" -eq 1 ]; then
  if grep -qE -- "(→[[:space:]]*($TARGET_FOLDERS))|(\`($TARGET_FOLDERS)/?\`)" <<< "$NOTE"; then
    kit_refuse 1 note-only-reads-as-status \
      "Error: this note would read as a STATUS DECLARATION, and a note-only entry declares no status." \
      "  It contains a transition arrow or a backticked status folder, which the drift report" \
      "  reads as 'this card's declared status is X' — on a card that has not moved." \
      "Next: rephrase without '→ <folder>' and without \`<folder>\`, or make it a real move."
  fi
fi

# The status folder set is declared once, in lib/status-folders.sh; process/EXTRACTION.md § 2.2 lists
# the files that name a column outside it.
if [ "$NOTE_ONLY" -eq 0 ]; then
  if ! [[ "$TARGET" =~ ^($TARGET_FOLDERS)$ ]]; then
    kit_refuse 1 unknown-target \
      "Error: target must be one of $TARGET_FOLDERS (got '$TARGET')" \
      "Next: re-run with one of those folders as the target."
  fi

  # A PARK WITH NO BLOCKER RECORDED IS NOT A PARK: the default note ("git mv to blocked/.")
  # records nothing about why, in the one column whose purpose is the reason.
  if [ "$TARGET" = "blocked" ] && [ -z "$NOTE" ]; then
    kit_refuse 1 blocked-needs-note \
      "Error: moving to blocked/ requires --note \"…\" naming the blocker." \
      "  A parked card whose blocker is not written down cannot be unparked by anyone" \
      "  but the person who parked it, and they will not remember either." \
      "Next: re-run with  --note \"<what blocks it and who can clear it>\"."
  fi

  # A DECLINE WITH NO RECORDED WHY IS A DELETION WITH EXTRA STEPS: the reasoning is all a
  # declined card still carries.
  if [ "$TARGET" = "declined" ] && [ -z "$NOTE" ]; then
    kit_refuse 1 declined-needs-note \
      "Error: moving to declined/ requires --note \"…\" naming WHY it was refused." \
      "  The reason is the entire value of a declined card. Without it this is a" \
      "  deletion with extra steps, and the next person to propose the same thing" \
      "  starts from zero." \
      "Next: re-run with  --note \"<why it was refused>\"."
  fi
fi

# Derived by lib/role-set.sh kit_role_resolve; this literal is only its shipped default (the project's set is process/ROLES; see there).
ROLE_SET_DEFAULT='PM|Dev|QA|Refactorer|UIDesigner|Orchestrator|Architect'
if command -v kit_role_resolve >/dev/null 2>&1; then
  kit_role_resolve "$SCRIPT_DIR/.." "$ROLE_SET_DEFAULT"
else
  # The library is the guarded source above, so it can be absent. Same policy, stated the same way.
  KIT_ROLE_SET="$ROLE_SET_DEFAULT"
  KIT_ROLE_SRC="THE KIT'S FALLBACK SET — scripts/lib/role-set.sh is absent, so this project's declared set could not be read"
  KIT_ROLE_DEFAULTED=1
fi
# NAMED, NOT SILENT, AND BEFORE ANYTHING IS ENFORCED: otherwise an acceptance or a refusal
# reads as being about this project's declared set when it is not.
[ -z "${KIT_ROLE_DEFAULTED:-}" ] \
  || echo "Note: --role is being checked against $KIT_ROLE_SRC" >&2
if [ -z "$ROLE" ]; then
  # The error and the ONE synopsis line (read from the header, so there is no second copy), not
  # the whole help text.
  echo "Error: --role is required ($KIT_ROLE_SET)." >&2
  usage | LC_ALL=C awk '/^Usage:/ { f = 1; next } f && !d { sub(/^ +/, ""); print "Usage: " $0 "   (--help lists the rest)"; d = 1 }' >&2
  exit 2   # exit-class: usage
fi
if ! kit_role_member "$KIT_ROLE_SET" "$ROLE"; then
  kit_refuse_role_not_declared "$ROLE"
fi

# ONE not-found refusal TEXT, TWO reads that can reach it (the probe below and the lookup
# after the sync); the argument names which tree was read. Every board this tool reads is
# the TRUNK's, so a card minted but not yet pushed does not exist to it.
issue_not_found() {   # <provenance — which tree was read>; refuses, so it does not return
  kit_refuse 1 card-not-found \
    "Error: no file matching ${ISSUE_ID}-*.md found under progress/." \
    "       ($1)" \
    "       Minted but not yet pushed? A new card is invisible here until it reaches the trunk." \
    "Next: if so, publish it:" \
    "         ./scripts/register-commit.sh --role ${ROLE:-<Role>} --message \"${ISSUE_ID}: mint\" progress/todo/${ISSUE_ID}-<slug>.md" \
    "       Otherwise check the id — ls progress/*/ | grep ${ISSUE_ID}"
}

# Resolve repo root + trunk (works from any worktree).
kwt_resolve

# ── THE PRE-BOOTSTRAP EXISTENCE PROBE, AND WHY IT MAY ONLY EVER REFUSE ────────
# The lookup below materialises .kanban-wt/, so a mistyped id would leave a worktree behind
# before refusing. This asks first, against the trunk's TREE OBJECT (`git ls-tree` on
# <remote>/<trunk>: no checkout, no worktree, no lock). Three rules keep it honest:
#   1. IT READS THE TRUNK REF, NEVER THE OPERATOR'S WORKING TREE — that is a different board.
#   2. IT MAY ONLY REFUSE, NEVER ACCEPT. The lookup after the sync still decides every
#      acceptance, the multiple-match refusal and the already-in-target refusal.
#   3. A PROBE THAT CANNOT ANSWER FALLS THROUGH SILENTLY: an unreadable ref, a trunk with no
#      progress/ tree, an id carrying glob metacharacters (which `find` expands and this does not).
# And a miss is CONFIRMED BY A FETCH before it may refuse: <remote>/<trunk> is a cached ref.
# A failed fetch is rule 3 again.
PROBE_REF="refs/remotes/$KWT_REMOTE/$DEFAULT_BRANCH"
PROBE_SEEN=0   # tracked paths seen under progress/ — 0 means "no board here", which is
PROBE_HIT=0    #   not the same fact as "the card is not on the board"
probe_board() {   # <tree-ish> → sets PROBE_SEEN/PROBE_HIT; non-zero if the ref is unreadable
  local listing p b
  listing="$(git -C "$MAIN_ROOT" -c core.quotePath=off ls-tree -r --name-only "$1" -- progress 2>/dev/null)" || return 1
  PROBE_SEEN=0; PROBE_HIT=0
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    PROBE_SEEN=$(( PROBE_SEEN + 1 ))
    b="${p##*/}"
    case "$b" in *.md) ;; *) continue ;; esac
    # LITERAL prefix test, deliberately: the id is data, not a pattern, here.
    [ "${b#"${ISSUE_ID}"-}" != "$b" ] && PROBE_HIT=$(( PROBE_HIT + 1 ))
  done <<PROBE_LISTING
$listing
PROBE_LISTING
  return 0
}

# ONE CHAIN, NOT NESTED ifs, so the refusal is unreachable unless every link held
# in order — including the fetch, which is deliberately INSIDE the condition: it
# runs only on a miss (the happy path pays nothing) and its failure is a
# fall-through, not a refusal. Do not hoist it out.
if probe_board "$PROBE_REF" && [ "$PROBE_SEEN" -gt 0 ] && [ "$PROBE_HIT" -eq 0 ] \
   && git -C "$MAIN_ROOT" fetch "$KWT_REMOTE" "$DEFAULT_BRANCH" --quiet 2>/dev/null \
   && probe_board "$PROBE_REF" && [ "$PROBE_SEEN" -gt 0 ] && [ "$PROBE_HIT" -eq 0 ]; then
  issue_not_found "read the TRUNK's board straight out of $KWT_REMOTE/$DEFAULT_BRANCH, freshly fetched — not your checkout; no kanban worktree was created"
fi

# A trunk holding commits its remote lacks is refused BEFORE the lock, the bootstrap and the sync: a landing goes on
# the remote's tip beside them (lib/push-retry.sh's git_refuse_unpublished_trunk, the one check every lander shares).
git_refuse_unpublished_trunk "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH"

# Acquire the lock BEFORE touching the worktree (never a half-applied move).
# trap-release is armed inside kwt_lock.
kwt_lock

# Bootstrap (idempotent) + sync the worktree to <remote>/<trunk>.
kwt_bootstrap
kwt_sync

# THE COMMIT BELOW IS JUDGED BY THE HOOK IN $KWT, a copy of the trunk, which reads the role layers
# from there; the --role check above read this checkout's. Ask the tree the hook will read, before
# anything is moved, so a role declared here and not yet pushed is refused while nothing has changed.
if command -v kit_require_role_on_trunk >/dev/null 2>&1; then
  kit_require_role_on_trunk "$KWT" "$ROLE" "${KWT_SYNCED:-false}" "$KWT_REMOTE/$DEFAULT_BRANCH" "--role $ROLE"
fi

# Find file by ID inside the kanban worktree. Depth 2 is progress/<column>/<card>: a
# parent's subtasks (<PARENT>-sM, under subtasks/ or done/subtasks/) share its prefix.
MATCHES=()
while IFS= read -r f; do
  MATCHES+=("$f")
done < <(find "$KWT/progress" -maxdepth 2 -name "${ISSUE_ID}-*.md" -type f 2>/dev/null | sort)

if [ ${#MATCHES[@]} -eq 0 ]; then
  # THE AUTHORITATIVE READ: reaching here means the probe fell through (rule 3) or the board
  # changed between the two reads.
  issue_not_found "searched the TRUNK's board inside the kanban worktree, not your checkout"
fi
if [ ${#MATCHES[@]} -gt 1 ]; then
  kit_refuse 1 card-id-ambiguous \
    "Error: multiple files match ${ISSUE_ID}-*.md:" \
    "$(printf '  %s\n' "${MATCHES[@]}")" \
    "Next: one id must name one card — keep the real card and renumber or remove the other on the trunk (./scripts/check-board.sh names duplicate ids), then re-run."
fi

SRC="${MATCHES[0]}"
SRC_FOLDER=$(basename "$(dirname "$SRC")")

if [ "$NOTE_ONLY" -eq 1 ]; then
  # THE CARD DOES NOT MOVE, so the destination IS the source, and status still lives in
  # exactly one place (contracts/board-mover.md § 2).
  DEST="$SRC"
else
  DEST_DIR="$KWT/progress/$TARGET"
  DEST="$DEST_DIR/$(basename "$SRC")"

  # THE NO-OP REFUSAL IS SCOPED TO A MOVE; a note-only append never moves anything.
  if [ "$SRC_FOLDER" = "$TARGET" ]; then
    kit_refuse 1 card-already-in-target \
      "Error: ${ISSUE_ID} is already in progress/${TARGET}/. Nothing to move." \
      "Next: to record something on this card WITHOUT moving it:" \
      "    $0 $ISSUE_ID --note-only --role $ROLE --note \"…\""
  fi

  # A PARENT ADVANCES ONLY WHEN EVERY SUBTASK IS REVIEWED OR DECLINED: qa_complete and done both claim the whole
  # issue reviewed, and archive.sh would retire an open slice with it.
  if [ "$TARGET" = "qa_complete" ] || [ "$TARGET" = "done" ]; then
    _open="$(kwt_open_subtasks "$ISSUE_ID")"
    if [ -n "$_open" ]; then
      kit_refuse 1 subtasks-open \
        "Error: ${ISSUE_ID} has subtask(s) neither in qa_complete/ nor declined, so it cannot move to ${TARGET}/:" \
        "$(printf '%s\n' "$_open" | sed 's/^/    /')" \
        "  A parent advances only when every subtask has, or is declined." \
        "Next: finish each subtask, or close one that will not be done with  ./scripts/subtask.sh move <id> declined --note \"why\". NOTHING WAS CHANGED."
    fi
  fi

  # A CARD REACHES done/ ONLY FROM qa_complete/. done/ is the retired store of reviewed work, written by
  # archive.sh's sweep of qa_complete/, and it counts as shipped for a dependent's blocked_by: a card moved
  # there from any other column was never reviewed, whoever moved it.
  if [ "$TARGET" = "done" ] && [ "$SRC_FOLDER" != "qa_complete" ]; then
    kit_refuse 1 done-needs-qa-complete \
      "Error: ${ISSUE_ID} is in progress/${SRC_FOLDER}/, not qa_complete/, so it cannot move to done/." \
      "       done/ is the retired store of REVIEWED work, written by archive.sh's sweep of qa_complete/; a card moved there from any other column skips the review, and done/ counts as shipped for a dependent's blocked_by." \
      "Next: take the card through review first (./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role ${ROLE}), then ./scripts/archive.sh sweeps it into done/. NOTHING WAS CHANGED."
  fi

  # A missing target folder ABORTS rather than being created: git does not track an
  # empty directory, so a board whose columns exist only as .gitkeep-less dirs does
  # not survive a clone. kit-init.sh writes one .gitkeep per column for exactly this.
  [ -d "$DEST_DIR" ] || kit_refuse 1 target-folder-missing \
    "Error: progress/$TARGET/ does not exist in the worktree." \
    "Next: restore the column on the trunk — add progress/$TARGET/.gitkeep, commit and push it — then re-run."

  # THE forks: CHECK AT HAND-OFF. The seat that can fix a missing fork cheaply is Dev, here, not QA at
  # the landing. It is the landing's own check (lib/qa-gate.sh kit_forks_check, no copy), read
  # against the same two revisions the landing reads: the trunk as just synced (the old side) and
  # the card's `branch:` tip (the new side), local ref first, then the remote's. The card is read
  # from the trunk, where it sits in in_progress/. A card whose branch resolves to neither is read
  # against the trunk twice, so the field and the citations on the card are checked and a fork
  # only the branch's diff would show is not; the landing's check still reads it.
  if [ "$TARGET" = "dev_complete" ]; then
    _mv_branch="$(kit_card_field "$SRC" branch)"
    _mv_trunk="${KWT_REMOTE}/${DEFAULT_BRANCH}"
    _mv_new_rev="$_mv_trunk"
    if _mv_rev="$(kit_card_branch_rev "$MAIN_ROOT" "$_mv_branch" "$KWT_REMOTE")"; then
      _mv_new_rev="$_mv_rev"
    else
      echo "Note: ${ISSUE_ID}'s branch ('${_mv_branch:-none declared}') is not a local or ${KWT_REMOTE} ref, so the forks: check" >&2
      echo "      read no branch diff: a fork only the branch shows is not derived here (the landing derives it)." >&2
    fi
    kit_forks_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "$_mv_trunk" "$_mv_new_rev" "$SCRIPT_DIR/check-board.sh"
    # A card that still carries the template's own title or acceptance bullet was never written (lib/qa-gate.sh kit_card_placeholder_check; the landing runs the same check).
    kit_card_placeholder_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "$_mv_trunk"
  fi

  # THE QA VERDICT CHECK AND THE AC-DRIFT CHECK AT qa_complete: the landing's own readers
  # (lib/qa-gate.sh), read on the trunk's copy of the card and at the trunk tip — a direct-to-trunk
  # card has no branch, and a code card landed by hand is on the trunk already. A table that exists only in a local commit is the
  # template here. The one caller exempt is finish-pr.sh, which checked the BRANCH before its squash
  # and passes the squash commit; a refusal now would leave the code merged and the card in
  # dev_complete/. The exemption is verified, not trusted: --landed-at must name one of this card's
  # squashes on the trunk later than its move into the column it leaves, and the skip is printed and
  # recorded. A bare move of a card that has such a squash records it and skips nothing; two refuse.
  _mv_landed_at=""
  if [ "$TARGET" = "qa_complete" ]; then
    _mv_trunk="${KWT_REMOTE}/${DEFAULT_BRANCH}"
    _mv_qa_check="verdict-checked"
    # The card's landings: every squash of it on the trunk since it entered the column it leaves (lib/branch-rev.sh).
    _mv_cands="$(kit_landed_squashes "$MAIN_ROOT" "$_mv_trunk" "$ISSUE_ID" "progress/${SRC_FOLDER}/$(basename "$SRC")" 2>/dev/null || true)"
    _mv_ncand=0
    [ -z "$_mv_cands" ] || _mv_ncand="$(printf '%s\n' "$_mv_cands" | awk 'END { print NR }')"
    # A shallow clone holds no history past its cut: a squash there is not read, and each route below says so.
    _mv_shallow=""
    [ "$(git -C "$MAIN_ROOT" rev-parse --is-shallow-repository 2>/dev/null)" != true ] \
      || _mv_shallow="       This clone is shallow, so a squash older than its history is not read: git fetch --deepen=<n> (or git fetch --unshallow), then re-run."
    if [ -z "$LANDED_AT" ] && [ -z "$SQUASH" ] && [ "$_mv_ncand" -gt 1 ]; then
      _mv_list=""; _mv_routes=()
      while IFS=$'\t' read -r _mv_h _mv_s; do
        _mv_list="${_mv_list:+${_mv_list}, }${_mv_h:0:12} ${_mv_s}"
        _mv_routes+=("         ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role ${ROLE} --squash ${_mv_h}")
      done <<< "$_mv_cands"
      kit_refuse 1 landed-at-ambiguous \
        "Error: ${ISSUE_ID} has ${_mv_ncand} squash commits on ${_mv_trunk} since it entered ${SRC_FOLDER}/: ${_mv_list}." \
        "Next: pick the landing that is this card's (git show --stat <sha> tells them apart) and re-run with it; every check still runs:" \
        "${_mv_routes[@]}" \
        "       NOTHING WAS CHANGED."
    fi
    if [ -z "$LANDED_AT" ]; then
      if [ -n "$SQUASH" ]; then
        # The landing a seat named from the refusal above: one of the card's own squashes, by its full sha, and every check still runs.
        _mv_h="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${SQUASH}^{commit}" 2>/dev/null || true)"
        _mv_s="$(awk -F'\t' -v h="$_mv_h" 'h != "" && $1 == h { print $2; exit }' <<< "$_mv_cands")"
        if [ -z "$_mv_s" ]; then
          _mv_err=("Error: --squash '${SQUASH}' is not one of ${ISSUE_ID}'s squash commits on ${_mv_trunk} since it entered ${SRC_FOLDER}/.")
          [ -z "$_mv_shallow" ] || _mv_err+=("$_mv_shallow")
          kit_refuse 1 squash-unverified "${_mv_err[@]}" \
            "Next: drop --squash to read the card's squash commits again (two or more are each printed with their --squash line), or name one of them. NOTHING WAS CHANGED."
        fi
        _mv_landed_at="chosen:${_mv_h:0:12}"
        echo "Note: ${ISSUE_ID}'s landing is ${_mv_h:0:12} (${_mv_s}), as --squash named; recording it, and running every check a bare move runs."
      elif [ "$_mv_ncand" -eq 1 ]; then
        IFS=$'\t' read -r _mv_h _mv_s <<< "$_mv_cands"
        _mv_landed_at="derived:${_mv_h:0:12}"
        echo "Note: found ${ISSUE_ID}'s squash ${_mv_h:0:12} (${_mv_s}); recording it, and running every check a bare move runs."
      elif [ -n "$_mv_shallow" ]; then
        echo "Note: no squash of ${ISSUE_ID} since it entered ${SRC_FOLDER}/ was found, and nothing is recorded."
        echo "$_mv_shallow"
      fi
      # The tip is resolved once: the check reads that commit and the Activity entry names it.
      _mv_read="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${_mv_trunk}^{commit}" 2>/dev/null || true)"
      kit_qa_verdict_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${_mv_read:-$_mv_trunk}"
      # QA's mutant files read for their format, nothing run (lib/mutants.sh kit_mutant_static): a malformed one is found here, not at the next landing.
      kit_mutant_static "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${_mv_read:-$_mv_trunk}"
      # The AC-drift half of the landing's forks: check: an AC amended after the card left todo/
      # (a PASS_AC_CORRECTED correction) needs [decision: D-NN] on its bullet on this route too.
      IFS=$'\t' read -r _mv_leave_c _mv_leave_p <<< "$(kit_card_leave_todo "$ISSUE_ID" "$MAIN_ROOT" "$_mv_trunk")"
      kit_ac_drift_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${_mv_leave_c:-}" "${_mv_leave_p:-}"
      [ -z "$_mv_read" ] || QA_READ_NOTE=" (verdict read at $(git -C "$MAIN_ROOT" rev-parse --short "$_mv_read" 2>/dev/null))"
      # The gate on the trunk tip: this move is the one route the landing's gate did not run for.
      kit_trunk_gate_check "$MAIN_ROOT" "${_mv_read:-$_mv_trunk}" "$KWT" "$ISSUE_ID" "$ROLE"
    else
      _mv_landed="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${LANDED_AT}^{commit}" 2>/dev/null || true)"
      # One of the card's landings above, by its full sha: an older landing of a re-cut card, another card's squash and a non-ancestor are not.
      if [ -z "$_mv_landed" ] || ! printf '%s\n' "$_mv_cands" | awk -F'\t' -v h="$_mv_landed" '$1 == h { f = 1 } END { exit !f }'; then
        _mv_err=("Error: --landed-at '${LANDED_AT}' is not one of ${ISSUE_ID}'s squash commits on ${_mv_trunk} since it entered ${SRC_FOLDER}/, so the QA Verdict check was not skipped." \
          "       --landed-at is finish-pr.sh's route (by hand only in the recovery it prints after its own checks); the sha is verified either way.")
        [ -z "$_mv_shallow" ] || _mv_err+=("$_mv_shallow")
        kit_refuse 1 landed-at-unverified "${_mv_err[@]}" \
          "Next: drop --landed-at: the move then finds the card's squash itself and runs every check (two or more are refused, each printed with its --squash line). If the table is not filled yet, fill it and commit it to the trunk with ./scripts/register-commit.sh first. NOTHING WAS CHANGED."
      fi
      _mv_qa_check="skipped-landed-at:${_mv_landed:0:12}"
      _mv_landed_at="given:${_mv_landed:0:12}"
      echo "QA Verdict check skipped: --landed-at says finish-pr.sh ran it before landing ${_mv_landed:0:12}. The AC-drift check and the trunk gate are not run again either."
    fi
  fi

  # PLACEHOLDER LINT AT THE DEV_COMPLETE BOUNDARY: unfilled `<angle-bracket>` text travels into
  # squash subjects and the archive index. WARNS, never refuses: an angle bracket is also legal
  # prose, and a refusal on valid input trains the operator to ignore it (instruments.md § A.8).
  if [ "$TARGET" = "dev_complete" ]; then
    # Skipped: `## QA Verdict` and `## Ablation` (the QA fills the first; the second is the Dev's template block and the
    # QA's to check), angle text inside code spans and indented code blocks (a blank line, then a line indented four
    # spaces that is no list item: the Activity section's example entry). A line is cut at 100 bytes.
    ph="$(awk '/^## /{ skip = ($0 ~ /^## (QA Verdict|Ablation)/) } { ind = ($0 ~ /^(    |\t)/ && $0 !~ /^[ \t]+([-*+]|[0-9]+[.)]) /); code = ind && (pb || pc); pb = ($0 ~ /^[ \t]*$/); pc = code } !skip && !code { l = $0; gsub(/`[^`]*`/, "", l) } !skip && !code && l ~ /<[a-z][a-z0-9 _|\/-]*>/ { print NR ":" substr($0, 1, 100) }' "$SRC" 2>/dev/null | head -5 || true)"
    if [ -n "$ph" ]; then
      {
        echo "Warning: ${ISSUE_ID} still carries unfilled <angle-bracket> template text:"
        printf '%s\n' "$ph" | sed 's/^/    /'
        echo "  These travel into the squash subject and the archive index. Fill them now if"
        echo "  they are placeholders; ignore this if they are prose. (Not a refusal.)"
      } >&2
    fi
  fi

  # A BLOCKER THAT HAS NOT LANDED: starting or handing off over a `blocked_by:` card that is not in
  # qa_complete/ or done/ on the trunk builds on an unlanded base. WARNS, never refuses: a blocker
  # may land within the hour. Reads the trunk, not the checkout.
  if [ "$TARGET" = "in_progress" ] || [ "$TARGET" = "dev_complete" ]; then
    _mv_bl="$(kit_card_list "$SRC" blocked_by)"
    if [ -n "$_mv_bl" ]; then
      _mv_tree="$(git -C "$MAIN_ROOT" ls-tree -r --name-only "${KWT_REMOTE}/${DEFAULT_BRANCH}" -- progress 2>/dev/null || true)"
      _mv_warned=0
      while IFS= read -r _mv_b; do
        [ -n "$_mv_b" ] || continue
        _mv_col="$(printf '%s\n' "$_mv_tree" | LC_ALL=C awk -F/ -v id="$_mv_b" '!done && NF == 3 && index($3, id "-") == 1 { print $2; done = 1 }')"
        case "$_mv_col" in qa_complete|done) continue ;; esac
        if [ -n "$_mv_col" ]; then _mv_where="found in ${_mv_col}/"; else _mv_where="not found on the trunk"; fi
        echo "Warning: ${ISSUE_ID} is blocked_by ${_mv_b}, which is not in qa_complete/ or done/ on ${KWT_REMOTE}/${DEFAULT_BRANCH} (${_mv_where})." >&2
        _mv_warned=1
      done <<< "$_mv_bl"
      [ "$_mv_warned" -eq 0 ] || echo "  Work started on an unlanded base becomes a stacked branch (process/GIT-HOSTING.md: No stacking unless you say so; the rebase rule is in .claude/roles/dev.md § Handoff to QA: procedure and template). Not a refusal." >&2
    fi
  fi

  # THE ADD-ON MOVE CHECKS (lib/addon-check.sh; process/contracts/board-mover.md § 3): each
  # scripts/move-check.d/<target>/<NN>-<name>.sh the TRUNK holds judges this transition, after every
  # check above and before the first change below. They are read at the trunk's commit, so a
  # checkout that has not pushed one, or has edited one, is not what judges the move. The one move
  # exempt is finish-pr.sh's, for the reason it is exempt from the QA Verdict check: it comes after
  # the squash, and a refusal then would leave the code merged and the card in dev_complete/.
  # finish-pr.sh runs the same checks (kit_move_checks) BEFORE its squash, so the skip below skips a
  # check that has already answered, not one that never runs.
  if [ -n "$LANDED_AT" ]; then
    echo "Move checks skipped: --landed-at says finish-pr.sh ran them before landing ${ISSUE_ID}. A refusal now would leave the code merged and the card in dev_complete/."
  else
    kit_move_checks "$MAIN_ROOT" "refs/remotes/$KWT_REMOTE/$DEFAULT_BRANCH" "$ISSUE_ID" "$SRC_FOLDER" "$TARGET" "$ROLE" "$SRC"
  fi

  # Move: prefer `git mv` (tracks rename); fall back to `mv` if untracked.
  if git -C "$KWT" ls-files --error-unmatch "$SRC" >/dev/null 2>&1; then
    git -C "$KWT" mv "$SRC" "$DEST"
  else
    mv "$SRC" "$DEST"
  fi
fi

# Append Activity entry at EOF (Activity must be the last section in the file).
# TWO SHAPES, AND THE DIFFERENCE IS LOAD-BEARING:
#   move:      - <date> [<role>] → <target>: <note>
#   note-only: - <date> [<role>] NOTE: <note>
# A move carries its target, so the drift report can hold the card's folder against its log.
# A note-only entry carries no arrow and no backticked folder, so the report skips it.
TODAY=$(date +%Y-%m-%d)
if [ "$NOTE_ONLY" -eq 1 ]; then
  ENTRY="- ${TODAY} [${ROLE}] NOTE: ${NOTE}"
else
  [ -z "$NOTE" ] && NOTE="git mv to ${TARGET}/."
  ENTRY="- ${TODAY} [${ROLE}] → ${TARGET}: ${NOTE}${QA_READ_NOTE:-}"
fi

if [ -n "$(tail -c1 "$DEST" 2>/dev/null)" ]; then
  printf '\n' >> "$DEST"
fi
printf '%s\n' "$ENTRY" >> "$DEST"

# --set-pr: persist the PR/MR reference into the moved file's `pr:` frontmatter, AFTER
# kwt_sync's reset --hard and inside $KWT, so it lands in the same commit. Idempotent; only
# the FIRST `^pr:` line is rewritten, and any trailing comment on it is dropped.
if [ -n "$SET_PR" ]; then
  if ! kit_card_has_field "$DEST" pr; then
    echo "Warning: --set-pr '${SET_PR}' given but no 'pr:' frontmatter line in $(basename "$DEST"); skipping write-back." >&2
  else
    DESIRED_LINE="pr: ${SET_PR}"
    CUR_PR="$(kit_card_field "$DEST" pr --raw)"   # raw: a trailing comment makes the line differ, and the rewrite drops it
    if [ "$CUR_PR" = "$SET_PR" ]; then
      echo "pr:    already '${SET_PR}' — left unchanged (idempotent)."
    else
      PR_TMP="$(mktemp)"
      KIT_PR_LINE="$DESIRED_LINE" LC_ALL=C awk 'BEGIN{done=0} done==0 && /^pr:/{print ENVIRON["KIT_PR_LINE"]; done=1; next} {print}' "$DEST" > "$PR_TMP"  # card-read-exempt: writes the pr: line; the read above goes through kit_card_field
      mv "$PR_TMP" "$DEST"
      echo "pr:    set to '${SET_PR}' (was: '${CUR_PR}')"
    fi
  fi
fi

# Stage the destination (git mv already staged the rename; this picks up the
# Activity-entry append + any --set-pr rewrite) and commit in the worktree.
git -C "$KWT" add "$DEST"
# THE SUBJECT SAYS WHICH OPERATION THIS WAS. `→ <target>` is the log's shorthand
# for a transition, and a note-only commit performed none — a subject claiming one
# would make `git log --grep='→ qa_complete'` count landings that never happened.
if [ "$NOTE_ONLY" -eq 1 ]; then
  MSG="[${ROLE}] ${ISSUE_ID} NOTE: ${NOTE}"
else
  MSG="[${ROLE}] ${ISSUE_ID} → ${TARGET}: ${NOTE}"
fi
kwt_commit "$MSG" "the move"
# REPORTED ONLY NOW: a commit the hook refuses is put back, and a line saying it happened would be false.
if [ "$NOTE_ONLY" -eq 1 ]; then
  # NO from→to LINE, because nothing moved. Printing one would be the tool
  # asserting a transition it did not perform (contracts/board-mover.md § 4).
  echo "Recorded (no move): ${ISSUE_ID} stays in progress/${SRC_FOLDER}/"
else
  echo "Moved: progress/${SRC_FOLDER}/ → progress/${TARGET}/"
fi
echo "File:  ${DEST#"$KWT"/}"
echo "Entry: ${ENTRY}"
# Local first; published after the push, whose rebase can replace this sha.
SHA=$(git -C "$KWT" rev-parse --short HEAD)
echo "Commit: ${SHA} — made locally in the kanban worktree; publishing to the trunk next."

# Push HEAD → <trunk> and keep the operator's view / local ref current.
# A push failure AFTER the local commit is FATAL — kwt_finalize prints the loud
# recovery text and returns nonzero; propagate it as a nonzero exit rather than
# reporting success on a commit that never reached the remote.
kwt_finalize || exit 1   # exit-class: internal
echo "Published: ${KWT_LANDED_SHA:-<unknown>} on ${DEFAULT_BRANCH} — \"${MSG}\""

# THE RECORD, AFTER THE PUSH: it can only describe something that reached the trunk. The two
# operations differ in wording and `event`, not in shape.
if [ "$NOTE_ONLY" -eq 1 ]; then
  kit_progress "${ROLE}:${ISSUE_ID}" info "noted on ${ISSUE_ID}: ${NOTE}" \
    "event=note" "issue=${ISSUE_ID}" "role=${ROLE}" "sha=${KWT_LANDED_SHA:-$SHA}"
else
  kit_progress "${ROLE}:${ISSUE_ID}" status "${ISSUE_ID} → ${TARGET}: ${NOTE}" \
    "event=move" "issue=${ISSUE_ID}" "role=${ROLE}" "to=${TARGET}" "sha=${KWT_LANDED_SHA:-$SHA}" \
    ${_mv_qa_check:+"qa_check=${_mv_qa_check}"} ${_mv_landed_at:+"landed_at=${_mv_landed_at}"}
  # archive.sh indexes only what it takes out of qa_complete/, so a card moved here by hand has no index line.
  if [ "$TARGET" = "done" ]; then
    echo "Note: this move wrote no line in ARCHIVE.md, and no later ./scripts/archive.sh does. Add this one under '## Archived', then run the command below it:"
    echo "    - ${ISSUE_ID} [$(kit_card_field "$DEST" type)] $(kit_card_field "$DEST" title --raw) — retired $(date +%Y-%m-%d)"
    echo "    ./scripts/register-commit.sh --role ${ROLE} --message \"${ISSUE_ID}: index it\" ARCHIVE.md"
  fi
fi
# AN `if`, NOT AN `&&` CHAIN: the chain returns non-zero when the shas match (the normal case),
# and under `set -e` that aborts after a successful landing.
if [ -n "${KWT_LANDED_SHA:-}" ] && [ "${KWT_LANDED_SHA}" != "${SHA}" ]; then
  echo "  (the push rebased onto ${KWT_REMOTE}/${DEFAULT_BRANCH}; the landed commit is ${KWT_LANDED_SHA}, not ${SHA})"
fi
exit 0
