#!/usr/bin/env bash
# KIT-CLASS: KIT — forge-agnostic squash-merge landing; pure git. See process/EXTRACTION.md.
# QA's PASS ritual in one command — FORGE-AGNOSTIC, pure git (no forge CLI, no forge API).
#
# Squash-merges the issue's feature branch into the TRUNK locally, pushes the trunk, deletes the
# branch (local unless a worktree holds it, and remote), and advances the issue file from progress/dev_complete/ →
# progress/qa_complete/. QA's verdict and per-AC evidence live in the issue file's `## QA Verdict` table, not in a
# PR/MR, so this works against any remote, including a bare repo with no forge
# (see process/GIT-HOSTING.md).
#
# The default Activity note is composed AFTER the branch delete, from what it did, and the remote
# delete is confirmed by re-reading the remote. A branch that survives is reported loudly and
# NON-fatally: the merge has already landed.
#
# ── EXIT CODES: "IS IT SAFE TO RUN ME AGAIN?", NOT "DID IT LAND?" ──────────────
#   0  Everything the landing gate calls green: re-check passed, one squash commit,
#      published, board advanced, and the branch retired or its survivor named as residue.
#      See process/contracts/landing-gate.md § 4.
#   1  Refused or failed WITH NOTHING LANDED (a missing <ID> or a surplus argument
#      included; read-verdict.sh exits 2 for those). Safe to fix the cause and re-run.
#   2  Usage error: an unknown option, a missing option value, or a required option left out.
#      Nothing was changed. (The trunk-copy comparison ran first, before any option is read, so where
#      it refuses, a bad option exits 1 with its `lander-not-trunk-copy` refusal.)
#   3  LANDED BUT NOT FINISHED. The squash IS on the trunk; a follow-up step did
#      not complete. **Do NOT re-run this script** — run the recovery it printed.
#
#   FINISH_PR_ROLE   the seat this landing commits as (default: QA). The tag is
#                    CHECKED against your declared role set before anything moves.
#                    `--role <R>` says the same and wins over it, as it does on move-issue.sh.
#
# A RED POST-MERGE GATE IS NOT A NON-ZERO EXIT: it is a fact about the trunk, not about this
# landing. It is printed as `POST_MERGE_GATE: PASS|FAIL|UNRUNNABLE|STUB` for an automation to key on
# (UNRUNNABLE: nothing could be measured). It reads the LANDED COMMIT, and its human line names
# the sha it read.
#
# A LOST PUSH RACE REFUSES (landing-push-raced): the trunk moved after the squash the pre-merge gate read, so the squash is
# dropped, nothing is pushed, and the re-run gates what lands on the trunk as it now is. Nothing rebases a landing. A commit whose
# tree is not the one gated (a hook staged a file while it was made) is dropped the same way and refused (landing-commit-tree-changed).
# A squash left unpublished (an unreachable remote, a run ended before its push) is recorded as a landing: the next board op publishes it
# only as the fast-forward gated here, and if the trunk has moved it drops it and names the re-run (lib/kanban-worktree.sh, kwt__publish_recorded).
#
# No COMMIT is made in your checkout: trunk git ops run in the standing detached `.kanban-wt/`
# worktree (scripts/lib/kanban-worktree.sh), and a checkout sitting clean on the trunk is
# fast-forwarded. TWO STEPS DO MOVE A CHECKOUT, and each says so when it does:
#   1. a main checkout sitting clean ON THE BRANCH BY NAME is switched to the trunk
#      before the branch is deleted ("Switched the main checkout to <trunk>");
#   2. after the landing, the post-merge reading DETACHES THE GATE CHECKOUT (the main
#      one, or --worktree's) to the landed commit — before the branch delete, if it holds
#      the branch — unless it is already on the trunk containing it (no move), or has
#      uncommitted tracked changes (not moved; a fresh worktree is read instead, prepared by POST_MERGE_PREP when config.sh declares one).
#
# Equivalent to running by hand:
#   git -C .kanban-wt merge --squash feature/<ID>-<slug>
#   # the quick gate, in a fresh worktree of the tree just staged
#   git -C .kanban-wt commit -m "[QA] <ID>: <title> (squash-merge …)"
#   git -C .kanban-wt push <remote> HEAD:<trunk>
#   git branch -D feature/<ID>-<slug>   &&   git push <remote> --delete feature/<ID>-<slug>
#   ./scripts/move-issue.sh <ID> qa_complete --role QA --note "Review — PASS. Squash-merged."
#
#   The `--role` value above IS AN EXAMPLE VALUE: the roles move-issue.sh accepts are the ones its
#   own `--help` lists (process/EXTRACTION.md § 2.4 locates the set). Substitute one of yours.
#
# FORGE-PR FLAVOR (an extension, not the default): a team that wants MR/PR ceremony can add a
# branch here that opens and merges via a forge CLI instead of the local squash, and pass the
# resulting number to move-issue.sh --set-pr. The [Role] prefix on the squash commit is the audit
# trail either way.
#
# Usage:
#   ./scripts/finish-pr.sh <ID> [--branch <name>] [--worktree <path>] [--note "..."] [--role <R>] [--unchecked "<reason>"] [--dry-run] [--discard-dirty]
#
# Without --branch, the branch is read from the issue file's `branch:`
# frontmatter in progress/dev_complete/.
# --note "...": the Activity entry's body; omitted, it is composed from what the run did. A note you
#   pass keeps its words and gets ` (verdict read at <sha>)` appended, the revision the QA Verdict
#   was read at, unless it already says "verdict read at".
# --worktree <path>: the checkout that must hold a committed, unmodified scripts/verify.sh, a genuine
#   git worktree of THIS repo, instead of the main checkout — needed when the main
#   checkout belongs to a parallel leg. The gate ALWAYS runs the trunk's committed
#   scripts/verify.sh --quick, in a fresh detached worktree of the squash of the branch onto the trunk tip, the tree that lands (prepared by
#   POST_MERGE_PREP when config.sh declares one), so nothing uncommitted or untracked in the gate
#   checkout can green it: the caller names a LOCATION, never a command.
#   After the landing that worktree is left DETACHED AT THE
#   LANDED COMMIT, where the post-merge check reads the trunk; if it has uncommitted tracked
#   changes it is not moved, and a fresh worktree is read instead (prepared by POST_MERGE_PREP when config.sh declares one).
# --role <R>: the seat the landing commits as; it wins over FINISH_PR_ROLE (above).
# --unchecked "<reason>": land although the same-agent check (AGENT_CHECK), or the check that the verdict saw this code (VERDICT_CODE_CHECK), could not run: each prints UNRUNNABLE and refuses otherwise. It needs
#   a reason (exit 2 without one), writes `<check>: UNCHECKED — <reason>` into the squash body and the card's Activity line so the ledger separates checked from unchecked landings, applies to
#   UNRUNNABLE only and never waives a same-agent refusal (qa-verdict-same-agent) or code that changed, passes both checks only where the reason names VERDICT_CODE_CHECK, and is a flag, never an environment variable.
# --discard-dirty: if the kanban worktree has uncommitted tracked changes, discard
#   them instead of aborting the sync — propagated to the move sub-step. Read move-issue.sh's warning first:
#   the worktree is shared between lanes (single operator only).
# --dry-run and --discard-dirty cannot be combined (exit 2): a dry run changes nothing, and the discard resets the board worktree.
# --dry-run: print the plan (what would be squashed, pushed, deleted and moved) and exit 0
#   before the blocking pre-merge gate runs, so a clean dry run does not predict that the gate,
#   or the landing, will pass. Over commits an earlier op recorded and could not publish, which a real run's sync
#   publishes first, it lists them and stops there, exit 0, publishing nothing. The plan ends with a conflict check of the branch against the trunk (a three-way merge into a tree
#   object, git 2.38 or later): a branch the squash would refuse as squash-conflict is named there, with its conflicting paths.
#
# The gate checkout (the main one, or --worktree's) must hold a committed, unmodified scripts/verify.sh, and need not be
# on the branch: the gate reads a fresh tree of the squash being landed. A decomposed
# issue's subtasks (progress/subtasks/<ID>/) must all be in qa_complete/ or declined/; and this
# script, the mover it runs, every library either sources, check-board.sh, and every hook under scripts/githooks/
# and scripts/hooks/ must be byte-identical to <trunk>'s committed copy (the list is `_held_files` in this script), with no override (a branch that changes one, or
# was forked before <trunk>'s copy last changed, lands from the main checkout on <trunk>, with
# --worktree). Otherwise this refuses before anything moves.
#
# Examples:
#   ./scripts/finish-pr.sh <PREFIX>-001
#   ./scripts/finish-pr.sh <PREFIX>-001 --branch feature/<PREFIX>-001-my-slug
#   ./scripts/finish-pr.sh <PREFIX>-001 --worktree /tmp/wt-qa-001   # gate the QA's checkout
#   ./scripts/finish-pr.sh <PREFIX>-001 --dry-run

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# THE LANDING TOOL IS THE TRUNK'S COMMITTED COPY. A branch, or a local edit, may not change the
# script that lands it, nor a library or script it runs: one that could would judge its own landing.
# No override: a change to the tool lands when the trunk's copy lands it, and anything else is the
# human's call. The comparison is plain shell and runs BEFORE any file below is sourced, so it
# leans on none of them; the trunk is resolved as lib/kanban-worktree.sh's kwt_resolve does.
# THE LIST IS DERIVED, never counted: every file this script, or the mover it runs, sources, directly
# or through a library, plus the scripts it runs or reads a declaration from. The self-test fails
# when a sourced file is missing from it.
# It also names every guard hook, each file under scripts/githooks/ (git runs them) and scripts/hooks/ (the harness runs them): nothing here sources them, and one that a branch edited would judge its
# own landing. The self-test fails when a file under either directory is missing from it. scripts/config.sh is not held: a Dev edits it legitimately (CODE_GLOBS).
_held_files="
check-board.sh
finish-pr.sh
githooks/applypatch-msg
githooks/commit-msg
githooks/post-commit
githooks/post-merge
githooks/pre-commit
githooks/prepare-commit-msg
hooks/agent-message.sh
hooks/agent-record.sh
hooks/require-role.sh
hooks/session-start.sh
hooks/stop-ask.sh
hooks/unattended-rules.sh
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
lib/hook-json.sh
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
    _held_err="Error: cannot tell whether the landing tool here is ${_held_trunk}'s committed copy: no ${_held_rem}/${_held_trunk} ref could be read
       (the fetch failed, or this directory is not a clone of the project). NOTHING WAS CHANGED. (lander-not-trunk-copy)"
    # kit-route: git remote set-head => the operator's act, named so in this Next:
    _held_next="Next: fetch the trunk (git fetch ${_held_rem} ${_held_trunk}); if ${_held_trunk} is not your trunk, setting it with
       git remote set-head ${_held_rem} <your-trunk> is the operator's act: file it through ./scripts/ask.sh and carry on; then re-run."
    git remote get-url "$_held_rem" >/dev/null 2>&1 || _held_next="Next: this repository has no remote '${_held_rem}', and a repository with no remote cannot land: adding one
       is the operator's act (process/GIT-HOSTING.md § 3: file it through ./scripts/ask.sh and carry on); then re-run."
  else
    _held_err="Error: the landing tool here is not ${_held_trunk}'s committed copy — these differ from
       ${_held_rem}/${_held_trunk} (changed on this branch or locally, or older than the trunk's):
      ${_held_off}
       A branch or a local edit may not change the tool that lands it. NOTHING WAS CHANGED. (lander-not-trunk-copy)"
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
    _held_next="Next: run the trunk's copy, from the main checkout on ${_held_trunk}, freshly pulled; gate the
       branch's checkout with --worktree (a branch cut before the trunk's last change to one of these needs
       no rebase for that; it is rebased only to run this tool from its own checkout):
         git switch ${_held_trunk} && git pull --ff-only && ./scripts/finish-pr.sh <ID> --worktree <branch checkout>${_held_edit}
       If the trunk's copy cannot land this change, ask the human: there is no override."
  fi
  # NOTHING IS SOURCED HERE, not even the refusal helper: a library that has just failed the comparison
  # could redefine `exit`. So the refusal is printed in plain shell, and its progress record is not written.
  printf '%s\n%s\n' "$_held_err" "$_held_next" >&2
  exit 1   # exit-class: internal
fi
unset _held_files _held_help _held_rem _held_trunk _held_off _held_noref _held_rl _held_c _held_nl _held_tab _held_ps _held_at _held_i _held_ls _held_h _held_id _a _f

# shellcheck source=lib/kanban-worktree.sh
. "$SCRIPT_DIR/lib/kanban-worktree.sh"
KWT_TAKES_DISCARD=true   # this command takes --discard-dirty, so the sync's dirty refusal names it
# A reader that closes our output (`| head -1`) must not stop us between the commit and the push.
kwt_hold_output

# shellcheck source=lib/role-set.sh
. "$SCRIPT_DIR/lib/role-set.sh"

# --help renders the header block; lib/usage.sh derives where the window ends.
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"

# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# The `forks:` precondition's register resolution — the SAME parser check-board.sh arm [l] uses:
# one implementation of "what does the register say", not two that can drift apart.
# shellcheck source=lib/decision-register.sh
. "$SCRIPT_DIR/lib/decision-register.sh"
# The QA Verdict / forks: / Ablation card checks — ONE parser, also called by subtask.sh for a
# slice's own card. See lib/qa-gate.sh's header for each function's contract.
# shellcheck source=lib/qa-gate.sh
. "$SCRIPT_DIR/lib/qa-gate.sh"
# QA-authored mutants the landing executes (disarmed unless MUTANT_CMD is declared on the trunk); dev/evidence/README.md has the format.
# shellcheck source=lib/mutants.sh
. "$SCRIPT_DIR/lib/mutants.sh"
# Which agent made each commit — the records the Bash hooks write; read by the same-agent check.
# shellcheck source=lib/agent-record.sh
. "$SCRIPT_DIR/lib/agent-record.sh"
# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"
# shellcheck source=lib/branch-rev.sh
. "$SCRIPT_DIR/lib/branch-rev.sh"
# Where a session declares its hat: read once below, to say so when it is not the seat this landing signs as.
# shellcheck source=lib/hat-file.sh
. "$SCRIPT_DIR/lib/hat-file.sh"

usage_help() { kit_usage "${BASH_SOURCE[0]}"; }   # --help: the whole header; the path is an ARGUMENT — see lib/usage.sh
# A USAGE ERROR PRINTS THE ERROR, ONE LINE OF SYNOPSIS AND WHERE THE REST IS, not the whole header.
usage() { echo "usage: finish-pr.sh <ISSUE-ID> [--branch <name>] [--worktree <dir>] [--note \"<text>\"] [--role <R>] [--unchecked \"<reason>\"] [--dry-run] [--discard-dirty]   (--help for the rest)"; }

# Option hygiene (process/contracts/issue-creation.md § 3): --help exits 0 in any position, before
# any argument is interpreted; a leading '-' is never an issue id; an unknown option exits 2
# instead of being swallowed.
for _a in "$@"; do case "$_a" in -h|--help) usage_help; exit 0 ;; esac; done

ISSUE_ID="${1:-}"
[ -z "$ISSUE_ID" ] && { usage >&2; exit 1; }
case "$ISSUE_ID" in
  -*) echo "Error: '$ISSUE_ID' is not an issue id — a leading '-' is never a name: the issue id comes first (finish-pr.sh <ISSUE-ID> $ISSUE_ID …)." >&2; usage >&2; exit 2 ;;
esac
kit_require_issue_id "$ISSUE_ID" "<issue-id>"
shift

BRANCH=""; NOTE=""; NOTE_GIVEN=false; DRY_RUN=false; DISCARD_DIRTY=false; WORKTREE=""; ROLE_OPT=""; UNCHECKED_SET=false; UNCHECKED_REASON=""
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}


while [ $# -gt 0 ]; do
  case "$1" in
    --branch) need_val "$@"; BRANCH="$2"; shift 2 ;;
    --worktree) need_val "$@"; WORKTREE="$2"; shift 2 ;;
    --note) need_val "$@"; NOTE="$2"; NOTE_GIVEN=true; shift 2 ;;
    --role) need_val "$@"; ROLE_OPT="$2"; shift 2 ;;
    --unchecked) need_val "$@"; UNCHECKED_REASON="$2"; UNCHECKED_SET=true; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    --discard-dirty) DISCARD_DIRTY=true; KWT_DISCARD_DIRTY=true; shift ;;
    --apply) { echo "Error: finish-pr.sh has no --apply — it MUTATES by default, which is the opposite"
               echo "       of the archive sweeps. Use --dry-run to preview. NOTHING WAS READ OR TOUCHED."; } >&2
             exit 2 ;;   # exit-class: usage
    -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) echo "Unknown arg: $1" >&2; usage >&2; exit 1 ;;
  esac
done
# A NOTE IS ONE LINE (move-issue.sh refuses a second one): refused here, at argument parsing, because the mover only sees the note after the squash, the push and the
# branch delete, and its refusal then would leave the code on the trunk with the card still in dev_complete/.
case "$NOTE" in
  *$'\n'*)
    kit_refuse 1 note-holds-newline \
      "Error: --note holds a newline. A note is written as ONE Activity entry; a second line would be a second entry under another role and date. Nothing was changed." \
      "Next: re-run with the note on one line (say it in one sentence, or run move-issue.sh --note-only once per entry)." ;;
esac
# THE OVERRIDE NEEDS A REASON: the ledger line it writes is the only trace of why the check was waived.
if [ "$UNCHECKED_SET" = true ] && [ -z "$(printf '%s' "$UNCHECKED_REASON" | tr -d '[:space:]')" ]; then
  kit_refuse 2 unchecked-reason-missing \
    "Error: --unchecked needs a reason: it is written into the squash body and the card's Activity line, and an empty one records nothing. Nothing was changed." \
    "Next: re-run with --unchecked \"<why the check could not run for this card>\"."
fi
# THE REASON IS ONE LINE, as a note is: it becomes part of one Activity entry, which the mover refuses to hold a newline, and the refusal there would come after the squash and the push.
case "$UNCHECKED_REASON" in
  *$'\n'*)
    kit_refuse 1 unchecked-holds-newline \
      "Error: --unchecked holds a newline. The reason is written as part of ONE Activity entry and into the squash body; a second line would split it. Nothing was changed." \
      "Next: re-run with the reason on one line." ;;
esac
# A DRY RUN CHANGES NOTHING, and --discard-dirty resets the board worktree over an uncommitted change before the plan is printed.
if [ "$DRY_RUN" = true ] && [ "$DISCARD_DIRTY" = true ]; then
  echo "Error: --dry-run and --discard-dirty cannot be combined: a dry run changes nothing, and --discard-dirty resets the board worktree over its uncommitted changes. Drop one." >&2
  usage >&2; exit 2
fi

# THE SEAT THIS SCRIPT ACTS AS, read once: the squash subject, the --role passed to the mover and
# the recovery text must agree.
ROLE="${ROLE_OPT:-${FINISH_PR_ROLE:-QA}}"
# CHECKED BEFORE kwt_resolve: move-issue.sh would reject a withdrawn role only at the advance,
# after the merge had landed.
kit_require_role "$SCRIPT_DIR/.." "$ROLE" FINISH_PR_ROLE

# Resolve repo root + trunk (works from any worktree, incl. a feature branch).
kwt_resolve

# THE HAT THE SESSION DECLARED IS NOT THE SEAT THIS LANDING SIGNS AS: "QA lands, Dev never does" was held by the default role tag alone, because this
# script never read the declaration. A warning, not a refusal: the file is session state (it is absent in an unattended or hookless run), and it
# cannot say which role was right, only which was declared (process/contracts/role-gate.md § 5). Its first word, compared without regard to case. The
# caller's OWN checkout is read first and the main checkout's after it, as the pre-commit guard reads them, and a CR ending is dropped.
_hat_decl=""
for _hf in "$(git rev-parse --show-toplevel 2>/dev/null || true)/$KIT_HAT_FILE_REL" "$MAIN_ROOT/$KIT_HAT_FILE_REL"; do
  [ -f "$_hf" ] || continue
  _hat_decl="$(head -n 1 "$_hf" 2>/dev/null | tr -d '\r' | awk '{ print $1 }')"
  [ -z "$_hat_decl" ] || break
done
if [ -n "$_hat_decl" ] && [ "$(printf '%s' "$_hat_decl" | tr 'A-Z' 'a-z')" != "$(printf '%s' "$ROLE" | tr 'A-Z' 'a-z')" ]; then
  {
    echo "Warning: this session's declared hat is '$_hat_decl', and this landing signs as '$ROLE'. The seat that lands a change is the reviewing one,"
    echo "         not the one that wrote it (process/contracts/landing-gate.md § 2). This warning alone stops nothing, but a verdict this session's own thread"
    echo "         committed is refused under another hat (qa-verdict-seat-hat). If '$_hat_decl' wrote"
    echo "         this branch, stop and hand the landing to the reviewing seat; if it did not, declare the right hat or pass --role."
    echo "         A sub-agent declares no hat (its brief says so), so the hat named here is the dispatching session's, not the sub-agent's: for a"
    echo "         QA sub-agent landing as QA the warning is expected, and it is not a refusal or a reason to stop."
  } >&2
fi

# ── THE GATE EXECUTABLE IS NEVER CALLER-CHOSEN. The pre-merge gate runs a TRACKED
#    scripts/verify.sh that finish-pr.sh chooses. FINISH_PR_PREMERGE_CMD / FINISH_PR_VERIFY_CMD
#    are the self-test's seams, honoured only behind FINISH_PR_TEST_ALLOW_STUB=1; on the
#    production path they are refused before any destructive step. Use --worktree <path>.
ALLOW_STUB=false
[ "${FINISH_PR_TEST_ALLOW_STUB:-}" = "1" ] && ALLOW_STUB=true
# A landing through a stubbed gate is marked wherever it is recorded: the gate lines say STUB, the
# squash subject and the Activity note carry the clause, so nothing reads it as a measured green.
_stub_subject=""; _stub_clause=""
if [ "$ALLOW_STUB" = "true" ] && { [ -n "${FINISH_PR_PREMERGE_CMD:-}" ] || [ -n "${FINISH_PR_VERIFY_CMD:-}" ]; }; then
  _stub_subject=" [STUB gate]"
  _stub_clause=" [STUB gate: a test-only command ran in its place; nothing was measured]"
fi
if [ "$ALLOW_STUB" != "true" ] && { [ -n "${FINISH_PR_PREMERGE_CMD:-}" ] || [ -n "${FINISH_PR_VERIFY_CMD:-}" ]; }; then
  kit_refuse 1 gate-command-caller-supplied \
    "Error: refusing a caller-supplied gate command on the production landing path." \
    "       The gate command is not a setting: it is not read from the environment on this path." \
    "       The pre-merge gate runs a TRACKED scripts/verify.sh that finish-pr.sh chooses." \
    "Next: unset FINISH_PR_PREMERGE_CMD and FINISH_PR_VERIFY_CMD and re-run; to gate against a parallel leg's checkout, pass --worktree <path>."
fi

# The gate checkout: the repo root, or --worktree, which must be a registered worktree of THIS repo with
# verify.sh committed and unmodified. The pre-merge gate does not run in it; the post-merge reading may.
GATE_WORKTREE="$MAIN_ROOT"
if [ -n "$WORKTREE" ]; then
  _err=""
  if [ ! -d "$WORKTREE" ]; then
    _err="--worktree '$WORKTREE' is not a directory"
  else
    # Both sides PHYSICAL (`pwd -P`): they are compared as strings, and a symlinked spelling of
    # this repo's own path must not read as foreign.
    _wt_common="$( cd "$WORKTREE" 2>/dev/null && d="$(git rev-parse --git-common-dir 2>/dev/null)" && cd "$d" 2>/dev/null && pwd -P )"
    _this_common="$( cd "$MAIN_ROOT" && d="$(git rev-parse --git-common-dir 2>/dev/null)" && cd "$d" 2>/dev/null && pwd -P )"
    if [ -z "$_wt_common" ] || [ "$_wt_common" != "$_this_common" ]; then
      _err="--worktree '$WORKTREE' is not a git worktree of THIS repo"
    elif [ ! -x "$WORKTREE/scripts/verify.sh" ]; then
      _err="'$WORKTREE/scripts/verify.sh' is missing or not executable"
    elif ! git -C "$WORKTREE" cat-file -e HEAD:scripts/verify.sh 2>/dev/null; then
      _err="'$WORKTREE/scripts/verify.sh' is not tracked at HEAD (the gate runs the COMMITTED verify.sh)"
    elif ! git -C "$WORKTREE" diff --quiet HEAD -- scripts/verify.sh 2>/dev/null; then
      _err="'$WORKTREE/scripts/verify.sh' has uncommitted modifications (refusing a possibly-tampered gate)"
    fi
  fi
  if [ -n "$_err" ]; then
    kit_refuse 1 worktree-not-a-gate-checkout \
      "Error: $_err — refusing before any destructive step." \
      "       --worktree must name a genuine worktree of this repo that holds scripts/verify.sh committed and" \
      "       unmodified (the gate itself runs in a fresh detached worktree of the squash that would land; the executable is never caller-chosen)." \
      "Next: pass --worktree <path> naming a worktree of THIS repo (git worktree list) whose scripts/verify.sh is committed and unmodified, or omit --worktree to gate the main checkout."
  fi
  # ABSOLUTE: the post-merge reading runs the gate from inside this checkout, where a relative
  # spelling names a path that does not exist.
  GATE_WORKTREE="$(cd "$WORKTREE" && pwd)"
fi

# A trunk holding commits its remote lacks is refused BEFORE the lock, the bootstrap and the sync: a landing goes on
# the remote's tip beside them (lib/push-retry.sh's git_refuse_unpublished_trunk, the one check every lander shares).
git_refuse_unpublished_trunk "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH"

# THE MUTANT RUNS COME BEFORE THE LOCK (lib/mutants.sh): they run the project's command once per mutant, and every board operation waits for the lock
# only KWT_LOCK_WAIT seconds. Phase 1 reads the card, the mutants, MUTANT_CMD and the branch from what this repository last fetched of the trunk,
# touching nothing; it prints its key, and phase 2 under the lock (after the verdict and ablation checks) recomputes it. A landing with
# MUTANT_CMD undeclared pays one printed line.
_mut_key=""; _mut_ran=""
git -C "$MAIN_ROOT" fetch -q "$KWT_REMOTE" "$DEFAULT_BRANCH" >/dev/null 2>&1 || true
_mut_rev="$(kit_mutant_branch "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "$BRANCH")"
if [ "$DRY_RUN" = "true" ]; then
  kit_mutant_gate "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "$_mut_rev" plan
elif [ -n "$_mut_rev" ]; then
  kit_mutant_gate "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "$_mut_rev" run
  _mut_key="$KIT_MUTANT_KEY"; _mut_ran=1
else
  # the branch cannot be read before the lock: the key is taken with no revision, and phase 2 refuses if the lever is on and a revision exists by then
  kit_mutant_gate "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "" key
  _mut_key="$KIT_MUTANT_KEY"; _mut_ran=1
fi

# Take the lock + bootstrap + sync the worktree to <remote>/<trunk> BEFORE reading
# the issue file, so the branch read sees the current trunk state.
kwt_lock
kwt_bootstrap
KWT_NO_PUBLISH=false; [ "$DRY_RUN" != true ] || KWT_NO_PUBLISH=true
kwt_sync
# A DRY RUN PUBLISHES NOTHING: the commits an earlier op recorded and could not publish are what a real run's sync publishes first, so the plan
# that follows them cannot be read yet, and the dry run reports them and stops.
if [ "$DRY_RUN" = "true" ] && [ -n "${KWT_WOULD_PUBLISH:-}" ]; then
  echo "Dry run: the board worktree holds commit(s) an earlier op of this tool made and could not publish to ${KWT_REMOTE}/${DEFAULT_BRANCH}:"
  printf '%s\n' "$KWT_WOULD_PUBLISH"
  _dry_then="then runs the landing of ${ISSUE_ID} on the trunk as it is then"
  if [ -z "${KWT_WOULD_LANDINGS:-}" ]; then
    echo "  A run without --dry-run publishes them first (its sync does, before anything else), ${_dry_then}."
  else
    while IFS=$'\t' read -r _dl_sha _dl_iss _dl_br _dl_what; do
      [ -n "$_dl_sha" ] || continue
      if [ "$_dl_what" = published ]; then
        echo "  Among them is the squash ${_dl_sha:0:9} of ${_dl_iss}'s landing ('${_dl_br}'). ${KWT_REMOTE}/${DEFAULT_BRANCH} has not moved, so a run without --dry-run publishes them all as made, that squash as the tree its gate read, before anything else, unless the push is refused."
        [ "$_dl_iss" != "$ISSUE_ID" ] || _dry_then="and that squash is ${ISSUE_ID}'s own: once it is published '${_dl_br}' has landed, and the run refuses it as already landed, naming the move that records the landing"
      else
        echo "  Among them is the squash ${_dl_sha:0:9} of ${_dl_iss}'s landing ('${_dl_br}'). ${KWT_REMOTE}/${DEFAULT_BRANCH} has moved since its gate read it, so a run without --dry-run drops that squash ('${_dl_br}' still holds the work), keeps every other commit and publishes them unless the replay or the push is refused, and names the landing's re-run: ./scripts/finish-pr.sh ${_dl_iss}"
      fi
    done <<< "$KWT_WOULD_LANDINGS"
    echo "  It does that first (its sync does, before anything else), ${_dry_then}."
  fi
  echo "  A dry run publishes nothing, so it stops here, before the plan."
  echo "(dry run — no changes made. Re-run without --dry-run to apply.)"
  exit 0
fi
# THE SQUASH COMMIT IS JUDGED BY THE HOOK IN $KWT, a copy of the trunk; the check above read this checkout's.
kit_require_role_on_trunk "$KWT" "$ROLE" "${KWT_SYNCED:-false}" "$KWT_REMOTE/$DEFAULT_BRANCH" "the role tag '$ROLE'"

# Find the issue file in dev_complete/ inside the kanban worktree.
SRC=""; _fpr_matches=()
while IFS= read -r f; do
  _fpr_matches+=("$f")
done < <(find "$KWT/progress/dev_complete" -maxdepth 1 -name "${ISSUE_ID}-*.md" -type f 2>/dev/null | sort)
# One id names one card: two files for it is a board fault to clear, not a choice for this script to make.
if [ ${#_fpr_matches[@]} -gt 1 ]; then
  kit_refuse 1 card-id-ambiguous \
    "Error: multiple files match ${ISSUE_ID}-*.md in progress/dev_complete/:" \
    "$(printf '  %s\n' "${_fpr_matches[@]#"$KWT"/}")" \
    "Next: one id must name one card — keep the real card and renumber or remove the other on the trunk (./scripts/check-board.sh names duplicate ids), then re-run."
fi
[ ${#_fpr_matches[@]} -eq 0 ] || SRC="${_fpr_matches[0]}"

if [ -z "$SRC" ]; then
  # Name the column the card IS in (process/contracts/landing-gate.md § 3): each has its own next step.
  _fpr_at="$(find "$KWT/progress" -maxdepth 2 -name "${ISSUE_ID}-*.md" 2>/dev/null | head -1)"
  if [ -n "$_fpr_at" ]; then
    _fpr_col="$(basename "$(dirname "$_fpr_at")")"
    kit_refuse 1 card-not-in-dev-complete \
      "Error: ${ISSUE_ID} is in progress/${_fpr_col}/, not progress/dev_complete/." \
      "       finish-pr lands from dev_complete only. Move it there first if QA has handed it back," \
      "       or land nothing if it is already in qa_complete/." \
      "       finish-pr.sh only lands issues sitting in dev_complete/." \
      "Next: if ${ISSUE_ID} is ready for review, move it there (./scripts/move-issue.sh ${ISSUE_ID} dev_complete --role <role> --note \"<what is ready>\") and re-run; if it is already in qa_complete/ or done/, there is nothing to land."
  fi
  kit_refuse 1 card-not-found \
    "Error: ${ISSUE_ID} is in no progress/ folder at all — not dev_complete/, and not anywhere else." \
    "       finish-pr.sh only lands issues sitting in dev_complete/." \
    "Next: check the id (ls progress/*/ | grep ${ISSUE_ID}); a card minted but not yet pushed is invisible here until it reaches the trunk."
fi

# A DECOMPOSED PARENT LANDS ONLY WHEN EVERY SUBTASK IS REVIEWED OR DECLINED: the advance below would refuse
# after the merge had landed (the mover's rule), so it is refused here, before anything moves.
_open="$(kwt_open_subtasks "$ISSUE_ID")"
if [ -n "$_open" ]; then
  kit_refuse 1 subtasks-open \
    "Error: ${ISSUE_ID} has subtask(s) neither in qa_complete/ nor declined:" \
    "$(printf '%s\n' "$_open" | sed 's/^/    /')" \
    "       A parent advances to qa_complete/ only when every subtask has (or is declined), so it does not land" \
    "       before then." \
    "Next: finish each subtask, or close one that will not be done with" \
    "         ./scripts/subtask.sh move <id> declined --note \"why\"" \
    "       NOTHING WAS CHANGED."
fi

# Resolve the branch to merge (frontmatter unless --branch given).
if [ -z "$BRANCH" ]; then
  BRANCH="$(kit_card_field "$SRC" branch)"
  if [ -z "$BRANCH" ]; then
    kit_refuse 1 branch-unnamed \
      "Error: no 'branch:' frontmatter in ${SRC#"$KWT"/}; pass --branch <name>." \
      "Next: re-run naming the branch: ./scripts/finish-pr.sh ${ISSUE_ID} --branch <name>."
  fi
fi

# A BRANCH NAME IS PRINTED INTO COMMANDS below (Next: lines, the recovery), always inside single quotes, so it must be a name git accepts with no
# leading '-' and no single quote (the one character a quoted name cannot carry). Every other name git allows, a non-ASCII one included, is quoted as it
# stands. The card's `branch:` value and --branch are both typed by someone; neither is trusted to be one.
_branch_ok=true
case "$BRANCH" in -*|*\'*) _branch_ok=false ;; esac
git check-ref-format --branch "$BRANCH" >/dev/null 2>&1 || _branch_ok=false
if [ "$_branch_ok" != true ]; then
  # kit-route: git branch -m => the operator's act, named so in this Next:
  kit_refuse 1 branch-name-unsafe \
    "Error: '${BRANCH}' is a branch name this tool will not print into a command: git does not accept it as a branch name, or it starts with '-', or it holds a single quote (the one character a printed, quoted command cannot carry). NOTHING WAS CHANGED." \
    "Next: if the branch really has this name, rename it (the operator's act: file it through ./scripts/ask.sh and carry on; git branch -m <this name> <a name without a leading '-' or a single quote>, then push the new one), set the card's branch: line to it and re-run; otherwise correct the card's branch: line (or the --branch value) to the branch that holds the work. Then: ./scripts/finish-pr.sh ${ISSUE_ID}"
fi

# A title for the squash commit subject.
TITLE="$(kit_card_field "$SRC" title --raw)"   # a title is free text: a '#' in it is not a comment
[ -z "$TITLE" ] && TITLE="$ISSUE_ID"
# The default Activity note is composed AFTER the delete arms, from what they did (the NOTE_GIVEN
# block below them). An operator-supplied --note keeps its words; the revision clause is appended.

# The Next: of a refusal for a branch this repository does not hold: the fetch is offered only
# when the remote has the branch (ls-remote exits 2 when it has not, anything else when it could not be asked).
# It sets BM_NEXT, each value a literal `Next:` assignment, so the refusal census reads it, and BM_ERR, the refusal's first line: a branch that is
# gone because the card has already landed is not "not found, check it out", so the two lines of the refusal say one thing.
# A branch gone from both places is also what a landing cut short after its branch delete leaves, with the work on the trunk: the trunk's log
# is searched for this card's squash subject (the form the landing writes, ending in this branch's name), and the move that records the landing is named.
_branch_missing_next() {
  local _bm_rc=0 _bm_sha=""
  GIT_TERMINAL_PROMPT=0 git -C "$MAIN_ROOT" ls-remote --exit-code --heads "$KWT_REMOTE" "$BRANCH" >/dev/null 2>&1 || _bm_rc=$?
  if [ "$_bm_rc" -eq 2 ]; then
    # lib/branch-rev.sh's kit_landed_squash, the search check-board.sh's [f7] and the mover run too, bounded the same way by the card's last move
    # into dev_complete/: a re-cut card's older squash is not this landing, and the mover would refuse it.
    _bm_sha="$(kit_landed_squash "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "progress/dev_complete/$(basename "$SRC")" "$BRANCH" 2>/dev/null || true)"
    _bm_sha="${_bm_sha%%$'\t'*}"
  fi
  BM_ERR="Error: local branch '$BRANCH' not found. Pass --branch or check it out first."
  BM_NEXT="Next: pass --branch <name> naming the local branch, or, if ${KWT_REMOTE} has it (it could not be asked), create it with  git fetch ${KWT_REMOTE} '${BRANCH}:${BRANCH}'  and re-run."
  if [ "$_bm_rc" -eq 0 ]; then
    BM_NEXT="Next: pass --branch <name> naming the local branch, or create it from the remote with  git fetch ${KWT_REMOTE} '${BRANCH}:${BRANCH}'  and re-run."
  elif [ -n "$_bm_sha" ]; then
    BM_ERR="Error: local branch '$BRANCH' is gone, and ${ISSUE_ID} has already landed: ${_bm_sha:0:9} on ${KWT_REMOTE}/${DEFAULT_BRANCH} is its squash commit."
    BM_NEXT="Next: ${ISSUE_ID} has already landed: ${_bm_sha:0:9} on ${KWT_REMOTE}/${DEFAULT_BRANCH} is its squash commit, and '${BRANCH}' is gone here and on ${KWT_REMOTE}. A landing cut short after its branch delete leaves this state, and so does a squash made by hand. Record it (the move reads the QA Verdict, AC drift, the trunk gate and the project's move checks, not who gave the verdict or on which code):  ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role ${ROLE} --squash ${_bm_sha} --note '<what the review found>'"
  elif [ "$_bm_rc" -eq 2 ]; then
    BM_NEXT="Next: ${KWT_REMOTE} has no '${BRANCH}' either, so this card has no code to land. If Dev never pushed it, send the card back:  ./scripts/move-issue.sh ${ISSUE_ID} in_progress --role $ROLE --note \"no branch: <what happened>\"  or pass --branch <name> for the branch that holds the work. If its work is on ${DEFAULT_BRANCH} under another subject, record that:  ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role ${ROLE} --note '<what the review found>'"
  fi
}

# The branch must exist locally (its commits are what we squash).
if ! BRANCH_REF="$(kit_card_branch_rev "$MAIN_ROOT" "$BRANCH" -)"; then
  _branch_missing_next
  kit_refuse 1 branch-not-found \
    "$BM_ERR" \
    "$BM_NEXT"
fi

# THE REVISION EVERYTHING BELOW READS, resolved once and through refs/heads/…, never the short name
# (a tag of the same name would win that lookup). Every check reads this sha; the squash merges it,
# after the branch is shown not to have moved.
QA_READ_FULL="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${BRANCH_REF}^{commit}" 2>/dev/null || true)"
# DEFENSIVE: kit_card_branch_rev above already proved this ref resolves, so this and the `-z "$QA_READ_FULL"` tests below cannot fire today; they stay so
# that a change to the reader cannot let an empty revision through to a squash.
if [ -z "$QA_READ_FULL" ]; then
  _branch_missing_next
  kit_refuse 1 branch-not-found \
    "Error: local branch '$BRANCH' does not resolve to a commit." \
    "$BM_NEXT"
fi
# THE LOCAL BRANCH IS WHAT LANDS, and a QA working from a separate clone has the Dev's force-push only as a remote-tracking ref: the stacked-branch, pre-merge
# and squash-conflict checks below, and the squash itself, all read QA_READ_FULL. One notice here covers them (the helper is shared, in lib/branch-rev.sh); it
# is a warning on the remote-tracking tip as last fetched, never a refusal, and it changes no refusal's Next.
kit_branch_remote_drift "$MAIN_ROOT" "$BRANCH" "$KWT_REMOTE" >&2

# ── A STACKED BRANCH LOSES ITS BASE WHEN THE BASE SQUASH-LANDS. `$BRANCH` was branched from
#    another feature branch, not from the trunk directly. Two shapes, detected from git alone,
#    before anything destructive:
#      (a) the old base is STILL UNLANDED — some other local/remote branch's tip is one of
#          `$BRANCH`'s own commits ahead of the trunk (`$KWT_REMOTE/$DEFAULT_BRANCH..$BRANCH`)
#          and that tip has no patch-id match on the trunk (the landing leaves the base's local
#          branch behind when a worktree holds it, so a surviving ref alone proves nothing);
#      (b) the old base has SQUASH-LANDED — a prefix of those same commits, diffed from the
#          merge-base, has the same patch-id as a commit the trunk gained that `$BRANCH` never
#          saw (`$BRANCH..$KWT_REMOTE/$DEFAULT_BRANCH`).
#    Either way this refuses with the exact `git rebase --onto` step, before the branch-existence
#    gate above runs anything expensive. PRECISION: (a) names a real ref, not a guess; landedness, in
#    both shapes, is the one patch-id match below, "reasonably unique" per git-patch-id(1) — a
#    coincidental match on an unrelated commit is possible but not observed. NEITHER CATCHES stacking
#    done by cherry-pick rather than by branching: a cherry-picked commit is a NEW commit,
#    reachable from no ref and with no patch-id relationship this check derives.
_stk_trunk="$KWT_REMOTE/$DEFAULT_BRANCH"
_stk_ahead="$(git -C "$MAIN_ROOT" log --reverse --format=%H "${_stk_trunk}..${QA_READ_FULL}" 2>/dev/null || true)"
_stk_branch_tip="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "$QA_READ_FULL" 2>/dev/null || true)"
_stk_mb="$(git -C "$MAIN_ROOT" merge-base "$QA_READ_FULL" "$_stk_trunk" 2>/dev/null || true)"
_stk_trunk_only="$(git -C "$MAIN_ROOT" log --format=%H "${QA_READ_FULL}..${_stk_trunk}" 2>/dev/null || true)"
# _stk_refuse_if_squashed <candidate commits, one per line> [<base ref left behind>]
#   Refuses `stacked-branch-squashed-base` when a candidate prefix of $BRANCH's own commits, diffed
#   from the merge-base, has the same patch-id as a commit the trunk gained that $BRANCH never saw.
_stk_refuse_if_squashed() {
  local cands="$1" left="${2:-}" cand cand_pid t t_pid note=""
  [ -n "$_stk_mb" ] && [ -n "$_stk_trunk_only" ] || return 0
  [ -z "$left" ] || note="       The base's branch '${left}' was left behind (for example held by a worktree)."
  while IFS= read -r cand; do
    [ -n "$cand" ] || continue
    cand_pid="$(git -C "$MAIN_ROOT" diff "$_stk_mb" "$cand" 2>/dev/null | git patch-id --stable 2>/dev/null | awk '{print $1}')"
    [ -n "$cand_pid" ] || continue
    while IFS= read -r t; do
      [ -n "$t" ] || continue
      t_pid="$(git -C "$MAIN_ROOT" show "$t" 2>/dev/null | git patch-id --stable 2>/dev/null | awk '{print $1}')"
      if [ -n "$t_pid" ] && [ "$cand_pid" = "$t_pid" ]; then
        # The tip itself is the squash: the branch has landed, and a landing cut short after its push leaves exactly this.
        if [ "$cand" = "$QA_READ_FULL" ]; then
          # --squash, never --landed-at: this runs before any check of the branch, and a squash on the trunk does not show who made it. The mover takes only a
          # sha it reads as this card's squash, so a commit under another subject is recorded by the bare move.
          _stk_sq=""
          ! kit_landed_squashes "$MAIN_ROOT" "$_stk_trunk" "$ISSUE_ID" "progress/dev_complete/$(basename "$SRC")" 2>/dev/null | awk -F'\t' -v h="$t" '$1 == h { f = 1 } END { exit !f }' || _stk_sq=" --squash ${t}"
          # kit-route: git branch -D => the operator's act, named so in this Next:
          # kit-route: git push ${KWT_REMOTE} --delete => the operator's act, named so in this Next:
          kit_refuse 1 branch-already-landed \
            "Error: '${BRANCH}' has already landed on ${DEFAULT_BRANCH} (as ${t:0:9}): its whole diff is that commit." \
            "       A landing cut short after its push leaves this state, and so does a squash made by hand: the commit is on ${DEFAULT_BRANCH} and the card is still in dev_complete/." \
            "Next: record the landing (the move reads the QA Verdict, AC drift, the trunk gate and the project's move checks, not who gave the verdict or on which code), then delete '${BRANCH}' if it is still there:" \
            "         ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role ${ROLE}${_stk_sq} --note '<what the review found>'" \
            "       Deleting it here is the operator's act, and deleting it on ${KWT_REMOTE} is the operator's act too: file both through ./scripts/ask.sh and carry on:" \
            "         git branch -D '${BRANCH}'" \
            "         git push ${KWT_REMOTE} --delete '${BRANCH}'" \
            "       NOTHING WAS CHANGED."
        fi
        kit_refuse 1 stacked-branch-squashed-base \
          "Error: '${BRANCH}' is stacked on a base that has already squash-landed on ${DEFAULT_BRANCH} (as ${t:0:9})." \
          "       ${BRANCH} still carries that base's own, un-squashed commits up to ${cand:0:9};" \
          "       landing '${BRANCH}' as-is would re-apply them and conflict." \
          ${note:+"$note"} \
          "Next: hand the branch to its Dev to rebase past the squash; QA then reads the branch's new diff and commits its verdict again, before the landing is re-run:" \
          "         git fetch ${KWT_REMOTE} && git rebase --onto ${KWT_REMOTE}/${DEFAULT_BRANCH} ${cand} '${BRANCH}'" \
          "       NOTHING WAS CHANGED."
      fi
    done <<< "$_stk_trunk_only"
  done <<< "$cands"
}
if [ -n "$_stk_ahead" ]; then
  # (a) A BASE REF IS STILL HERE: another branch's tip sits inside $BRANCH's own history, ahead of
  #     the trunk, and STRICTLY BEHIND $BRANCH's own tip — a ref that merely NAMES the same tip
  #     (e.g. a second local name for the branch being landed) is not a base, it is a synonym.
  #     The ref says the base once existed, not that it has not landed: ask the patch-id first.
  _stk_old_base=""; _stk_old_base_tip=""
  while IFS= read -r _stk_ref; do
    [ -n "$_stk_ref" ] || continue
    case "$_stk_ref" in
      "refs/heads/$BRANCH"|"refs/remotes/$KWT_REMOTE/$BRANCH"|"$_stk_trunk"|"refs/remotes/$KWT_REMOTE/HEAD") continue ;;
    esac
    _stk_tip="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "$_stk_ref" 2>/dev/null || true)"
    [ -n "$_stk_tip" ] || continue
    [ "$_stk_tip" != "$_stk_branch_tip" ] || continue
    if grep -qxF -- "$_stk_tip" <<< "$_stk_ahead"; then
      _stk_old_base="${_stk_ref#refs/heads/}"; _stk_old_base="${_stk_old_base#refs/remotes/}"
      _stk_old_base_tip="$_stk_tip"
      break
    fi
  done <<< "$(git -C "$MAIN_ROOT" for-each-ref --format='%(refname)' refs/heads/ "refs/remotes/$KWT_REMOTE/")"  # card-read-exempt: lists every branch to find a stacked base; resolves none
  if [ -n "$_stk_old_base" ]; then
    _stk_refuse_if_squashed "$_stk_old_base_tip" "$_stk_old_base"
    kit_refuse 1 stacked-branch-unlanded-base \
      "Error: '${BRANCH}' is stacked on '${_stk_old_base}', which has not landed on ${DEFAULT_BRANCH}." \
      "       ${BRANCH} carries ${_stk_old_base}'s commits; landing it now would try to land ${_stk_old_base}'s" \
      "       work too, unreviewed under this issue." \
      "Next: land or drop '${_stk_old_base}', hand the branch to its Dev to rebase; QA then reads the branch's new diff and commits its verdict again, before the landing is re-run:" \
      "         git fetch ${KWT_REMOTE} && git rebase --onto ${KWT_REMOTE}/${DEFAULT_BRANCH} '${_stk_old_base}' '${BRANCH}'" \
      "       NOTHING WAS CHANGED."
  fi
  # (b) SQUASH-LANDED, no base ref left: every prefix of $BRANCH's commits is a candidate.
  _stk_refuse_if_squashed "$_stk_ahead"
fi

# ── THE forks: / QA VERDICT TABLE / ABLATION / BOARD-PROPERTY CHECKS — lib/qa-gate.sh, the ONE parser subtask.sh
#    also calls for a slice's own card before it moves to qa_complete/. Each refuses, before
#    anything destructive, through kit_refuse (process/contracts/progress-record.md § 5b); the
#    rule ids and message text are the lib's, documented in its header.
#    forks: process/MANUAL.md § Execution discipline item 6; `forks: none` on a branch that shows
#    no fork is the only shape that lands clean; register set derived from check-board.sh's own
#    REGISTERS= (arm [l]'s operand), never hard-coded.
kit_forks_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$QA_READ_FULL" "$SCRIPT_DIR/check-board.sh"

#    A card that still carries the template's own title or acceptance bullet was never written (lib/qa-gate.sh kit_card_placeholder_check, which the move to dev_complete/ runs too).
kit_card_placeholder_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}"

#    QA Verdict: .claude/roles/qa.md step 4 — a claim-by-claim walk that FOUND a mismatch and
#    filed PASS anyway is the motivating case, so this also refuses on a row's OWN verdict, not
#    just on evidence being present. The card's own AC ids are derived, never re-typed: every
#    '- [ ] <id> —'/'- [ ] <id> -'/'- [ ] <id>:' checklist bullet before the '## QA Verdict'
#    heading is one, across all templates (ISSUE/BUG/REFACTOR's 'AC1'/'B1', SUBTASK's 'AC<n>').
#    An evidence pointer into code (a path the trunk's CODE_GLOBS names) is read against $BRANCH, the
#    revision being landed, same as kit_forks_check's new_rev above, never the caller's own working tree;
#    a pointer into any other path is a record, read at the trunk, where QA commits it after Dev's push, then at the branch if it changed it
#    (lib/qa-gate.sh _qav_ptr_rev; with CODE_GLOBS undeclared every pointer is read at $BRANCH).
#    The branch tip is resolved once: the gate reads that commit and the Activity note names it.
#    An `artifact` row is QA's own file, committed on the trunk, so it is read at the trunk, never at
#    the branch the work's author controls.
#    $QA_READ_FULL is that sha, resolved once above.
QA_READ_SHORT=""
[ -z "$QA_READ_FULL" ] || QA_READ_SHORT="$(git -C "$MAIN_ROOT" rev-parse --short "$QA_READ_FULL" 2>/dev/null || true)"
kit_qa_verdict_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${QA_READ_FULL:-$BRANCH}" "${KWT_REMOTE}/${DEFAULT_BRANCH}"

#    Ablation: process/doctrine/instruments.md § A.2; .claude/roles/dev.md Definition of Done.
#    TEST_GLOBS (scripts/config.sh) read as the UNION of the trunk's copy and the branch's.
#    Undeclared TEST_GLOBS makes the check UNRUNNABLE, reported on stdout, never a silent pass.
kit_ablation_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$QA_READ_FULL"

#    The mutant check's phase 2, under the lock: the inputs phase 1 read are the inputs now (a hash, not a run). A difference means QA, a landing or
#    Dev changed a mutant, the declared command, the card's table or the branch between the two, and the results printed above do not stand.
if [ -n "$_mut_ran" ]; then
  kit_mutant_gate "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "$QA_READ_FULL" key
  [ "$KIT_MUTANT_KEY" = "$_mut_key" ] || [ -z "$KIT_MUTANT_CMDSET" ] || kit_refuse 1 mutant-inputs-changed \
    "Error: the mutants, MUTANT_CMD, the card's verdict table or the branch of ${ISSUE_ID} changed while the mutant check ran, so its result does not stand." \
    "Next: re-run ./scripts/finish-pr.sh ${ISSUE_ID} (the check runs again on the inputs as they now are). NOTHING WAS CHANGED."
fi

#    Board properties: check-board.sh's arms [d] [i] [l] [p] [r] [q] — the same functions, run on the
#    tree this landing would produce (the trunk with the branch squash-merged and the card moved to
#    qa_complete/). A finding the branch INTRODUCES refuses; one already on the trunk does not. An
#    arm whose property the branch does not touch does not run. The operands come from the trunk's
#    own check-board.sh and config.sh.
kit_board_property_check "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$QA_READ_FULL" \
  "${SRC#"$KWT"/}" "progress/qa_complete/$(basename "$SRC")"

#    The checker is not the author (process/contracts/agent-record.md): the (session, agent)
#    recorded for the commit that wrote the card's ## QA Verdict on the trunk must not be one
#    recorded for the branch's code commits. Read before the squash, which replaces those commits. No record on
#    either side prints AGENT_CHECK: UNRUNNABLE and refuses, unless --unchecked names a reason.
kit_agent_records_fetch "$MAIN_ROOT" "$KWT_REMOTE"
kit_agent_landing_check "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "$QA_READ_FULL" progress "$_hat_decl" "$ROLE" "$UNCHECKED_REASON"
_unchecked_subject=""; _unchecked_clause=""; _vcc_unchecked="$UNCHECKED_REASON"
if [ "${KIT_AGENT_CHECK_UNCHECKED_USED:-}" = 1 ]; then
  _unchecked_subject=$'\n\n'"AGENT_CHECK: UNCHECKED — ${KIT_AGENT_CHECK_UNCHECKED_REASON}"
  _unchecked_clause=" AGENT_CHECK: UNCHECKED — ${KIT_AGENT_CHECK_UNCHECKED_REASON}."
  # the reason was given for this check; it waives the next one only where it names it
  case "$UNCHECKED_REASON" in *VERDICT_CODE_CHECK*) ;; *) _vcc_unchecked="" ;; esac
fi

#    The code that lands is the code the verdict saw (contracts/landing-gate.md § 3). After the same-agent check, whose refusal asks for a new verdict too: one re-read answers both.
kit_verdict_code_check "$MAIN_ROOT" "${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" "${SRC#"$KWT"/}" "$BRANCH" "$QA_READ_FULL" "$KWT_REMOTE" "$ROLE" "$_vcc_unchecked"
if [ "${KIT_VERDICT_CODE_UNCHECKED_USED:-}" = 1 ]; then
  _unchecked_subject="${_unchecked_subject:-$'\n'}"$'\n'"VERDICT_CODE_CHECK: UNCHECKED — ${UNCHECKED_REASON}"
  _unchecked_clause="${_unchecked_clause} VERDICT_CODE_CHECK: UNCHECKED — ${UNCHECKED_REASON}."
fi

#    An add-on's move checks (scripts/move-check.d/qa_complete/, lib/addon-check.sh) for the move this
#    landing ends with, run NOW, before the squash: a refusal after it would leave the code merged and the
#    card in dev_complete/. move-issue.sh skips them for the --landed-at move below because they have
#    run here (process/contracts/board-mover.md § 3). They are the trunk's, as the checks above are.
kit_move_checks "$MAIN_ROOT" "refs/remotes/${KWT_REMOTE}/${DEFAULT_BRANCH}" "$ISSUE_ID" \
  "$(basename "$(dirname "$SRC")")" qa_complete "$ROLE" "$SRC"

# ── A LANDING NEVER LEAVES THE TRUNK WITHOUT ITS GATE RUNNER (contracts/landing-gate.md § 3). The trunk's copy judges a branch that changes the runner, so a branch
#    that deleted it passed, and every later landing and move then had no gate. The refusal reads the tree that lands (below, after the squash), whatever checkout
#    the landing was started from; the plan and the missing-gate refusal use the same two functions.
# _runner_file <tree-ish> — "<mode> <path>" of the file scripts/verify.sh is in that tree, every link on the way (a folder's too) followed by path; nothing where it leads to
# no file inside the tree (a folder, a link out of it or to nothing, a loop).
_runner_file() {
  local _rf_todo=scripts/verify.sh _rf_at="" _rf_c _rf_m="" _rf_hops=0
  while [ -n "$_rf_todo" ]; do
    _rf_c="${_rf_todo%%/*}"
    case "$_rf_todo" in */*) _rf_todo="${_rf_todo#*/}" ;; *) _rf_todo="" ;; esac
    case "$_rf_c" in
      ''|.) continue ;;
      ..) [ -n "$_rf_at" ] || return 0
          case "$_rf_at" in */*) _rf_at="${_rf_at%/*}" ;; *) _rf_at="" ;; esac
          continue ;;
    esac
    _rf_c="${_rf_at:+$_rf_at/}$_rf_c"
    _rf_m="$(GIT_LITERAL_PATHSPECS=1 git -C "$KWT" ls-tree "$1" -- "$_rf_c" 2>/dev/null | cut -c1-6)"
    case "$_rf_m" in
      120000)
        _rf_hops=$((_rf_hops+1)); [ "$_rf_hops" -le 20 ] || return 0
        _rf_c="$(git -C "$KWT" cat-file blob "$1:$_rf_c" 2>/dev/null)" || return 0
        case "$_rf_c" in ''|/*) return 0 ;; esac
        _rf_todo="$_rf_c${_rf_todo:+/$_rf_todo}" ;;
      040000|100*) _rf_at="$_rf_c" ;;
      *) return 0 ;;
    esac
  done
  case "$_rf_m" in 100*) printf '%s %s\n' "$_rf_m" "$_rf_at" ;; esac
}
# _runner_state <tree-ish> — ok, absent (no such file), empty or noexec, of the file _runner_file finds.
_runner_state() {
  local _rs
  _rs="$(_runner_file "$1")"
  if [ -z "$_rs" ]; then echo absent
  elif [ "$(git -C "$KWT" cat-file -s "$1:${_rs#* }" 2>/dev/null || echo 0)" = 0 ]; then echo empty
  elif [ "${_rs%% *}" = 100755 ]; then echo ok
  else echo noexec; fi
}
# _runner_dropped <trunk tree-ish> <tree-ish that lands> — prints what the landing would do to the trunk's runner, and nothing where it leaves one that runs, changes
# nothing about it, or the trunk holds none.
_runner_dropped() {
  local _rd_t _rd_l
  _rd_t="$(_runner_state "$1")"; _rd_l="$(_runner_state "$2")"
  if [ "$_rd_t" = absent ] || [ "$_rd_l" = ok ] || [ "$_rd_l" = "$_rd_t" ]; then return 0; fi
  case "$_rd_l" in
    absent) echo "leaves no file at scripts/verify.sh" ;;
    empty)  echo "leaves scripts/verify.sh empty" ;;
    *)      _rd_l="$(_runner_file "$2")"; _rd_l="${_rd_l#* }"
            if [ "$_rd_l" = scripts/verify.sh ]; then _rd_l=""; else _rd_l="$(kwt__sq "$_rd_l"), the file scripts/verify.sh links to,"; fi
            echo "leaves ${_rd_l:-scripts/verify.sh} without its executable bit (mode 100755)" ;;
  esac
}
# _runner_back_next <tree-ish that lacks the runner> — the Next of a branch that dropped it, without its opening word, followed to its landing. The pre-commit hook refuses a commit whose every path is
# metadata on a branch, and scripts/verify.sh is metadata where CODE_GLOBS is declared and does not name it.
_runner_back_next() {
  local _rb_g _rb_globs _rb_code=0 _rb_do _rb_commit="then commit that on '${BRANCH}' and push it." _rb_f _rb_p=scripts/verify.sh _rb_bit="" _rb_paths=scripts/verify.sh
  if [ "$(_runner_state "$1")" = noexec ]; then
    # the bit is the file's, so where scripts/verify.sh is a link the line names what it leads to (git records no bit on a link)
    _rb_f="$(_runner_file "$1")"; _rb_f="${_rb_f#* }"
    [ "$_rb_f" = scripts/verify.sh ] || { _rb_p="$(kwt__sq "$_rb_f")"; _rb_paths="$_rb_f"; }
    _rb_do="git add --chmod=+x ${_rb_p}"
    _rb_bit="
  That stages the bit and leaves the file without it, so  git commit -a  or  git add -A  would take it off again; after the commit,
  git checkout HEAD -- ${_rb_p}  sets it on the file."
  else
    # where ${DEFAULT_BRANCH}'s own scripts/verify.sh is a link, the file it leads to comes back with it
    _rb_f="$(_runner_file HEAD)"; _rb_f="${_rb_f#* }"
    { [ -z "$_rb_f" ] || [ "$_rb_f" = scripts/verify.sh ]; } || { _rb_p="$_rb_p $(kwt__sq "$_rb_f")"; _rb_paths="$_rb_paths"$'\n'"$_rb_f"; }
    _rb_do="git fetch ${KWT_REMOTE} && git checkout ${KWT_REMOTE}/${DEFAULT_BRANCH} -- ${_rb_p}"
  fi
  _rb_globs="$(kit_glob_array CODE_GLOBS "$KWT/scripts/config.sh" 2>/dev/null | sed -n 's/^E|//p')" || _rb_globs=""
  if [ -n "$_rb_globs" ]; then
    # shellcheck disable=SC2254 # the glob is the pattern
    while IFS= read -r _rb_g; do
      while IFS= read -r _rb_f; do case "$_rb_f" in $_rb_g) _rb_code=1 ;; esac; done <<< "$_rb_paths"
    done <<< "$_rb_globs"
    [ "$_rb_code" -eq 1 ] || _rb_commit="then commit it with the branch's next code change, that change staged by name, and push the branch. CODE_GLOBS does not name
  ${_rb_p}, so the pre-commit hook refuses a commit of it alone here, and the ./scripts/register-commit.sh it prints lands on ${DEFAULT_BRANCH}, not
  on this branch. With no code left to change, that commit alone is the operator's act (file it through ./scripts/ask.sh and carry on):
        MSG_OK=1 git commit -m '[Dev] ${ISSUE_ID}: restore the gate runner'"
  fi
  printf '%s\n' "hand '${BRANCH}' back to its Dev, who restores the runner on the branch; ${ROLE} does not change a branch it reviewed:
        ./scripts/move-issue.sh ${ISSUE_ID} in_progress --role ${ROLE} --note \"the branch drops scripts/verify.sh: restore it\"
  The Dev, in a checkout of '${BRANCH}':
        ${_rb_do}
  ${_rb_commit}${_rb_bit}
  Then the card goes to dev_complete again, ${ROLE} reads the new tip, and ./scripts/finish-pr.sh ${ISSUE_ID} is re-run.
  A branch that MOVES or REPLACES the runner keeps scripts/verify.sh as an executable file that runs the new one, because the landing, move-issue.sh and
  release.sh all run that path. After its #!/usr/bin/env bash line it needs one more:
        exec \"\$(dirname \"\$0\")/../<path of the new runner>\" \"\$@\""
}

# ── THE GATE CHECKOUT MUST HOLD THE COMMITTED, UNMODIFIED verify.sh
#    (contracts/landing-gate.md § 2), on both paths, and the refusal names which check failed
#    (§ 3). It need not be on the branch: the pre-merge gate below reads a fresh tree of the squash
#    that would land, and the post-merge block reads the landed commit. It runs after kwt_sync because
#    `branch:` is read from the kanban worktree; nothing the contract protects has been touched yet.
if [ "$ALLOW_STUB" != "true" ]; then
  _gate_v="$GATE_WORKTREE/scripts/verify.sh"
  _gate_head="$(git -C "$GATE_WORKTREE" rev-parse HEAD 2>/dev/null || true)"
  _gate_err=""
  # _gate_absent: no runner at all, as opposed to one that is uncommitted or edited; the advice differs. _gate_noexec: a runner that IS there without its
  # executable bit, which is not absent: the advice to write one would overwrite it and its declared gates, so its Next restores the bit instead, by the mode
  # the gate checkout's HEAD records for it (100755: the bit was lost in this checkout; anything else: it was committed without it).
  _gate_absent=""; _gate_noexec=""
  if   [ ! -e "$_gate_v" ]; then _gate_err="MISSING — $_gate_v does not exist"; _gate_absent=true
  elif [ ! -x "$_gate_v" ]; then _gate_err="NOT EXECUTABLE — $_gate_v exists but cannot be run"; _gate_noexec=true
  elif ! git -C "$GATE_WORKTREE" cat-file -e "HEAD:scripts/verify.sh" 2>/dev/null; then
    _gate_err="NOT TRACKED — scripts/verify.sh is untracked at ${_gate_head:0:9}, the gate checkout's HEAD"
  elif ! git -C "$GATE_WORKTREE" diff --quiet HEAD -- scripts/verify.sh 2>/dev/null; then
    _gate_err="LOCALLY MODIFIED — $_gate_v differs from the committed copy at ${_gate_head:0:9}"
  fi
  if [ -n "$_gate_err" ]; then
    _gate_cd="cd $(kwt__sq "$GATE_WORKTREE")"   # the line before a git command the printed routes run in the gate checkout
    if [ ! -e "$_gate_v" ] && git -C "$KWT" cat-file -e HEAD:scripts/verify.sh 2>/dev/null; then
      # ${DEFAULT_BRANCH} holds the runner and this checkout does not. Writing one is the wrong advice. Where the branch dropped the runner no other checkout lands it
      # (landing-drops-gate-runner below), so --worktree is offered only for a branch that has it, or that was cut before ${DEFAULT_BRANCH} did.
      _gate_mb="$(git -C "$KWT" merge-base HEAD "$QA_READ_FULL" 2>/dev/null || true)"
      if [ -n "$_gate_mb" ] && [ "$(_runner_state "$QA_READ_FULL")" = absent ] && [ "$(_runner_state "$_gate_mb")" != absent ]; then
        _gate_next="Next: $(_runner_back_next "$QA_READ_FULL")"
      else
        _gate_next="Next: ${DEFAULT_BRANCH} holds scripts/verify.sh and the gate checkout '$GATE_WORKTREE' does not, and '${BRANCH}' did not delete it. Gate from a worktree that has it:
        ./scripts/finish-pr.sh ${ISSUE_ID} --worktree <path-to-a-worktree-with-a-committed-scripts/verify.sh>"
        ! git -C "$GATE_WORKTREE" cat-file -e HEAD:scripts/verify.sh 2>/dev/null || _gate_next="$_gate_next
  or restore the committed copy in this one (a staged edit of it is dropped), then re-run:
        ${_gate_cd}
        git checkout HEAD -- scripts/verify.sh"
      fi
    elif [ -n "$_gate_noexec" ]; then
      # The routes print  cd <checkout>  and a bare git command, each a call of its own: the unattended profile allows no  git -C  form, and the harness runs a  cd  inside its working
      # directories without a rule. `git add --chmod=+x` records the bit, tracked or not, and under core.fileMode=false. Which route: a link names its target; a
      # HEAD that records 100755 lost the bit in this checkout; otherwise the bit is committed where the gate checkout's HEAD is: on the card's branch, a
      # commit there; on any other ref (the main checkout is often on the trunk), a commit on the trunk is the operator's act, or, when the branch tip already
      # records the bit, gating from a checkout of the branch.
      _gate_mode="$(git -C "$GATE_WORKTREE" ls-tree HEAD -- scripts/verify.sh 2>/dev/null | cut -c1-6)"
      _gate_on="$(git -C "$GATE_WORKTREE" symbolic-ref -q --short HEAD 2>/dev/null || true)"
      _gate_ref="${_gate_on:+'$_gate_on'}"; _gate_ref="${_gate_ref:-detached at ${_gate_head:0:9}}"
      _gate_fm="Under core.fileMode=false git does not see the bit on the file; set it there with  chmod +x scripts/verify.sh  (the operator's act: file it through ./scripts/ask.sh and carry on)."
      if [ -L "$_gate_v" ]; then
        _gate_tgt="$(ls -ld "$_gate_v" 2>/dev/null | sed -n 's/^.* -> //p')"
        _gate_next="Next: scripts/verify.sh in the gate checkout $(kwt__sq "$GATE_WORKTREE") is a symbolic link to $(kwt__sq "${_gate_tgt:-<unreadable>}"), and that file
  is not executable. The bit belongs on the file the link names: restore it there, or point the link at the runner. Do NOT write a new runner
  over it. Then re-run ./scripts/finish-pr.sh ${ISSUE_ID}."
      elif [ "$_gate_mode" = 100755 ]; then
        _gate_next="Next: scripts/verify.sh is there, and the gate checkout's HEAD (${_gate_ref}) records it executable (100755): the bit was lost in
  this checkout (an unpack, a copy). Do NOT write a new runner over it; restore the committed copy, which brings the bit back (and drops any
  edit to the file):
        ${_gate_cd}
        git checkout HEAD -- scripts/verify.sh
  ${_gate_fm} Then re-run ./scripts/finish-pr.sh ${ISSUE_ID}."
      elif [ -n "$_gate_on" ] && [ "$_gate_on" = "$BRANCH" ]; then
        # The pre-commit hook refuses a commit whose every path is metadata on a branch, and scripts/verify.sh is metadata where that checkout's
        # CODE_GLOBS is declared and does not name it: the commit is then the branch's next code commit, or the operator's under MSG_OK=1.
        _gate_commit="then commit that and push the branch"
        _gate_globs="$(kit_glob_array CODE_GLOBS "$GATE_WORKTREE/scripts/config.sh" 2>/dev/null | sed -n 's/^E|//p')" || _gate_globs=""
        if [ -n "$_gate_globs" ]; then
          _gate_code=0
          # shellcheck disable=SC2254 # the glob is the pattern
          while IFS= read -r _gate_g; do case scripts/verify.sh in $_gate_g) _gate_code=1 ;; esac; done <<< "$_gate_globs"
          [ "$_gate_code" -eq 1 ] || _gate_commit="then commit it with the branch's next code change, that change staged by name (git commit -a and git add -A take the
  bit off again, since the file lacks it), and push the branch. CODE_GLOBS does not name scripts/verify.sh, so the
  pre-commit hook refuses a commit of it alone here, and the ./scripts/register-commit.sh it prints lands on ${DEFAULT_BRANCH}, not on this branch.
  With no code left to change, that commit alone is the operator's act (file it through ./scripts/ask.sh and carry on):
        MSG_OK=1 git commit -m '[Dev] ${ISSUE_ID}: record the executable bit of scripts/verify.sh'
  then push the branch"
        fi
        _gate_next="Next: scripts/verify.sh is there, and the gate checkout's HEAD (${_gate_ref}, the card's branch) records it without its executable bit
  (${_gate_mode:-not committed}; under core.fileMode=false  git add  records a new file as 100644). Do NOT write a new runner over it; record the
  bit and commit it on '${BRANCH}':
        ${_gate_cd}
        git add --chmod=+x scripts/verify.sh
  ${_gate_commit}; the commit holds the bit and the file does not, so  git checkout -- scripts/verify.sh  there sets it on
  the file. ${_gate_fm} Then re-run ./scripts/finish-pr.sh ${ISSUE_ID}. What lands is the commit, so the bit must
  be in it, not only on this file."
      elif [ "$(git -C "$MAIN_ROOT" ls-tree "$QA_READ_FULL" -- scripts/verify.sh 2>/dev/null | cut -c1-6)" = 100755 ]; then
        _gate_next="Next: scripts/verify.sh is there, and the gate checkout's HEAD (${_gate_ref}, not the card's branch '${BRANCH}') records it without
  its executable bit (${_gate_mode:-not committed}); the branch tip (${QA_READ_FULL:0:9}) records it executable. Do NOT write a new runner over
  it; gate from a checkout of the branch:
        ./scripts/finish-pr.sh ${ISSUE_ID} --worktree <a checkout of '${BRANCH}'>"
      else
        _gate_trcd="cd <a checkout of '${DEFAULT_BRANCH}'>"; [ "$_gate_on" != "$DEFAULT_BRANCH" ] || _gate_trcd="$_gate_cd"
        _gate_next="Next: scripts/verify.sh is there, and the gate checkout's HEAD (${_gate_ref}, not the card's branch '${BRANCH}') records it without
  its executable bit (${_gate_mode:-not committed}), and so does the branch tip (${QA_READ_FULL:0:9}). Do NOT write a new runner over it. The bit
  lands on ${DEFAULT_BRANCH} as a commit made where ${DEFAULT_BRANCH} is checked out, and pushed: the operator's act: file it through ./scripts/ask.sh
  and carry on. Its steps:
        ${_gate_trcd}
        git add --chmod=+x scripts/verify.sh
  then commit that on ${DEFAULT_BRANCH} and push it (there, not with ./scripts/register-commit.sh, which refuses a path CODE_GLOBS names). ${_gate_fm}
  Then re-run ./scripts/finish-pr.sh ${ISSUE_ID}."
      fi
    elif [ -n "$_gate_absent" ]; then
      _gate_next="Next: there is no usable gate here at all. The gate runner is a HARD landing
  precondition, not a recommendation (process/contracts/verify-gate.md):
    • write it — scripts/verify.sh ships as a frame with an EMPTY gate table;
      declare your gates in it
    • or, ON A FRESH REPO, generate one (the operator's act: file it through ./scripts/ask.sh and carry on):
        ./scripts/kit-init.sh --prefix <P> --trunk <B> --gate-command '<your test command>'
      (kit-init REFUSES a repository that has already lived; if yours has, write it.)"
    else
      _gate_back=", or restore the
      committed copy with  git checkout HEAD -- scripts/verify.sh  run there"
      case "$_gate_err" in "NOT TRACKED"*) _gate_back="" ;; esac   # its HEAD holds none
      _gate_next="Next: land ${ISSUE_ID} one of two conforming ways:
    • make scripts/verify.sh committed and unmodified in the gate checkout '$GATE_WORKTREE' (commit it${_gate_back}), then re-run
    • or gate against a worktree that holds it that way:
        ./scripts/finish-pr.sh ${ISSUE_ID} --worktree <path-to-a-worktree-with-a-committed-scripts/verify.sh>
  Either way, the post-merge check then reads ${DEFAULT_BRANCH} at the landed commit: the gate
  checkout is switched to ${DEFAULT_BRANCH} or DETACHED there, and one with uncommitted
  changes is left alone while a fresh worktree is read instead, prepared by POST_MERGE_PREP when
  config.sh declares one."
    fi
    kit_refuse 1 landing-gate-unusable \
      "Error: the landing gate is $_gate_err." \
      "       Refusing BEFORE any destructive step: no squash, no push, no branch" \
      "       deletion, no issue advance." \
      "       The gate checkout must hold scripts/verify.sh committed and unmodified." \
      "       The pre-merge gate itself reads a fresh tree of the squash that would land, and where the" \
      "       branch changes the runner the trunk's copy judges it" \
      "       (process/contracts/landing-gate.md § 2-3)." \
      "" \
      "$_gate_next"
  fi
fi

# The subject is lib/branch-rev.sh's kit_squash_subject, the form kit_landed_squash (check-board.sh's [f7], the gone-branch refusal) reads back.
SQUASH_MSG="$(kit_squash_subject "$ROLE" "$ISSUE_ID" "$TITLE" "$_stub_subject" "$BRANCH")${_unchecked_subject}"

# The Activity note names the branch tip the QA Verdict was read at, so a later reader re-resolves the
# table's pointers at that revision. An operator-supplied --note keeps its words and gets the clause
# appended (unless it already says it), here, so the plan below shows the note as it will be written.
_rev_clause=""
[ -z "$QA_READ_SHORT" ] || _rev_clause=" (verdict read at ${QA_READ_SHORT})"
if [ "$NOTE_GIVEN" = "true" ]; then
  case "$NOTE" in
    *"verdict read at"*) : ;;
    *) NOTE="${NOTE}${_rev_clause}" ;;
  esac
  NOTE="${NOTE}${_stub_clause}${_unchecked_clause}"
fi

echo "Plan:"
echo "  1. Squash-merge '${BRANCH}' → '${DEFAULT_BRANCH}' (in .kanban-wt), commit: \"${SQUASH_MSG}\""
echo "  2. Push HEAD → ${KWT_REMOTE}/${DEFAULT_BRANCH}"
echo "  3. Delete branch '${BRANCH}' (remote if present; local unless a worktree holds it)"
if [ "$NOTE_GIVEN" = "true" ]; then
  echo "  4. Move ${ISSUE_ID}: dev_complete/ → qa_complete/ (Activity: \"${NOTE}\")"
else
  echo "  4. Move ${ISSUE_ID}: dev_complete/ → qa_complete/ (Activity note composed AFTER the delete step, from what it actually did)"
fi

if [ "$DRY_RUN" = "true" ]; then
  # THE PLAN READS THE CONFLICT: the squash below would refuse as squash-conflict, and a plan that says nothing of it reads as a green one. The probe is
  # git's own three-way merge into a tree object (nothing is staged or moved: git 2.38 and later; an older git prints that the check did not run).
  _dry_mt=0; _dry_mt_out="$(git -C "$KWT" -c core.quotePath=off merge-tree --write-tree --name-only HEAD "$QA_READ_FULL" 2>/dev/null)" || _dry_mt=$?
  echo ""
  case "$_dry_mt" in
    0) echo "Conflict check: '${BRANCH}' merges cleanly onto ${KWT_REMOTE}/${DEFAULT_BRANCH}."
       _dry_drop="$(_runner_dropped HEAD "${_dry_mt_out%%$'\n'*}")"
       [ -z "$_dry_drop" ] || echo "Gate runner check: WARNING — the landing ${_dry_drop}, and ${DEFAULT_BRANCH} holds a runner there: a real run refuses as landing-drops-gate-runner. This plan is NOT a green one." ;;
    1) echo "Conflict check: WARNING — step 1 would CONFLICT: '${BRANCH}' does not merge cleanly onto ${KWT_REMOTE}/${DEFAULT_BRANCH}, and a real run refuses as squash-conflict (conflicting: $(printf '%s\n' "$_dry_mt_out" | sed '1d' | sed '/^$/,$d' | tr '\n' ' ')). This plan is NOT a green one." ;;
    *) echo "Conflict check: not run (this git cannot probe a merge without making it; the real run reports a conflict as squash-conflict)."
       echo "Gate runner check: not run either, for the same reason (it needs git 2.38 or later; the real run refuses a landing that drops scripts/verify.sh as landing-drops-gate-runner)." ;;
  esac
  echo ""
  echo "(dry run — no changes made. Re-run without --dry-run to apply.)"
  exit 0
fi

# ── BLOCKING pre-merge gate: a RED gate aborts before anything destructive (no commit, push,
#    branch deletion or issue advance); the squash it reads is staged in the board worktree and the EXIT
#    trap resets it (_squash_reset), as it releases the lock. The squash runs first, below, so the gate
#    reads the tree that lands.
# No executability check here, and do not add one: the gate-provenance block above already
# refuses a missing or non-executable gate, with the advice on what to do about it.
# THE RUNNER'S BIT, BESIDE THE TRUNK'S OWN COMMIT (premerge-gate-runner-absent below): a POST_MERGE_PREP that changes the runner's mode acts between the fresh
# checkout and the runner's test, so it reaches that arm, or clears it, by itself (held by case_finish_pr_pre_merge_gate_names_a_tree_with_no_executable_runner_and_merges_nothing);
# core.fileMode=false adds no route: a fresh worktree takes the bit from the committed mode whatever the setting says, which only changes how the mode got committed.
# THE MEASUREMENT IS THE MOVER'S (lib/qa-gate.sh kit_gate_run): the quick gate in a fresh detached worktree at the revision that lands,
# prepared by the trunk's POST_MERGE_PREP (read as text; empty = nothing runs), so an uncommitted edit or an untracked file in the gate
# checkout cannot green a red branch. THE JUDGE IS THE TRUNK'S RUNNER (contracts/landing-gate.md § 2): where the branch changes
# scripts/verify.sh, the trunk's copy runs in the branch's tree, from a sibling file because the runner roots itself at its own
# directory's parent. This script keeps its own refusal ids and texts below; the call and its signal cleanup are the library's.
# A SQUASH STARTED AND NOT COMMITTED IS RESET ON THE WAY OUT: `merge --squash` stages the branch's whole change in the board worktree and the commit follows a
# few lines later; a signal between them left that change staged, where the next board refusal's own "Keep them" recipe publishes it to the trunk.
_squash_pending=false
_squash_reset() {
  if [ "$_squash_pending" = true ] && [ "${KWT_LOCK_HELD:-false}" = true ]; then
    git -C "$KWT" reset --hard -q >/dev/null 2>&1 || true
  fi
  _squash_pending=false
}
kit_on_exit '_squash_reset; kwt_unlock'
# ── Squash-merge inside the detached kanban worktree (already synced to trunk).
#    --squash stages the branch's net changes onto the trunk tip WITHOUT moving
#    HEAD or recording a merge; we then make one [Role]-prefixed commit.
#    It merges the sha that was read; the gate below reads the tree this makes, and the commit is that tree.
echo ""
echo "Squash-merging '${BRANCH}' → ${DEFAULT_BRANCH}..."
_squash_pending=true
if ! git -C "$KWT" merge --squash "$QA_READ_FULL" >/dev/null 2>&1; then
  # Name the issue file only when it IS a conflicted path, matched by basename (the mover may
  # already have moved it on the trunk).
  _fpr_conflicted="$(git -C "$KWT" -c core.quotePath=off diff --name-only --diff-filter=U 2>/dev/null)"
  _fpr_card_conflict=""
  case "$(printf '%s\n' "$_fpr_conflicted" | sed 's|.*/||')" in
    *"${ISSUE_ID}-"*.md*) _fpr_card_conflict=yes ;;
  esac
  _fpr_card_note=""
  if [ -n "$_fpr_card_conflict" ]; then
    # Each path by value: the trunk may have moved the card since the branch was cut, so the branch changed it at one path and the trunk holds it at another.
    # The route puts the branch's copy back as the merge base had it, a commit the pre-commit guard passes on its own; a card path the merge base lacks has
    # no such route (checking it out would stage it), so taking it out of the branch is the operator's act.
    _fpr_back=""; _fpr_extra=""
    _fpr_mb="$(git -C "$KWT" merge-base "$QA_READ_FULL" "$KWT_REMOTE/$DEFAULT_BRANCH" 2>/dev/null || true)"
    _fpr_tp="$(printf '%s\n' "$_fpr_conflicted" | grep -E "(^|/)${ISSUE_ID}-[^/]*\.md\$" | sed -n '1p' || true)"
    if [ -n "$_fpr_mb" ]; then
      while IFS= read -r _fpr_p; do
        [ -n "$_fpr_p" ] || continue
        case "${_fpr_p##*/}" in "${ISSUE_ID}-"*.md) ;; *) continue ;; esac
        if git -C "$KWT" cat-file -e "$_fpr_mb:$_fpr_p" 2>/dev/null; then _fpr_back="$_fpr_back $(kwt__sq "$_fpr_p")"; else _fpr_extra="$_fpr_extra $(kwt__sq "$_fpr_p")"; fi
      done < <(git -C "$KWT" -c core.quotePath=off diff --name-only --no-renames "$_fpr_mb" "$QA_READ_FULL" -- progress/ 2>/dev/null)
    fi
    _fpr_card_note="       The conflict includes the ISSUE FILE: the branch changes the card, and the card is the trunk's, never a work branch's."
    [ -z "$_fpr_tp" ] || _fpr_card_note="$_fpr_card_note
       The trunk holds it at $(kwt__sq "$_fpr_tp")${_fpr_back:+; the branch changed${_fpr_back} against the merge base ${_fpr_mb}}."
    if [ -n "$_fpr_back" ]; then
      _fpr_card_note="$_fpr_card_note
       For the card, in the Dev's checkout of '${BRANCH}' (its worktree, not the checkout this landing runs from): put the branch's copy back as the merge base had it and commit that alone (the pre-commit guard passes a commit that only does that), push, and re-run:
         git checkout ${_fpr_mb} --${_fpr_back}"
    fi
    # kit-route: git rm --cached => the operator's act, named so in this Note:
    [ -z "$_fpr_extra" ] || _fpr_card_note="$_fpr_card_note"$'\n'"       The branch also holds${_fpr_extra}, a card path the merge base lacks: taking it out of the branch (git rm --cached <path>, then a commit) is the operator's act: file it through ./scripts/ask.sh and carry on."
    _fpr_tpn="$_fpr_tp"; [ -n "$_fpr_tpn" ] || _fpr_tpn="<the card path on the trunk>"
    _fpr_card_note="$_fpr_card_note
       Land the edit itself on the trunk: to add lines, read the trunk's copy (git show $(kwt__sq "$KWT_REMOTE/$DEFAULT_BRANCH:$_fpr_tpn")) and add them to it; to change or remove a line, do it in the trunk's copy in a new worktree (git worktree add --detach .worktrees/<name> $KWT_REMOTE/$DEFAULT_BRANCH). There, run ./scripts/register-commit.sh --role <role> --message \"<what changed>\" $(kwt__sq "$_fpr_tpn")."
  fi
  git -C "$KWT" reset --hard "$KWT_REMOTE/$DEFAULT_BRANCH" --quiet 2>/dev/null || true
  kit_refuse 1 squash-conflict \
    "Error: squash-merge of '${BRANCH}' hit conflicts (has ${DEFAULT_BRANCH} advanced?)." \
    ${_fpr_card_note:+"$_fpr_card_note"} \
    "       Nothing was pushed." \
    "Next: hand '${BRANCH}' back to its Dev to rebase on ${DEFAULT_BRANCH}; ${ROLE} does not resolve a conflict on a branch it reviewed, and the board worktree is no place to merge in." \
    "         ${ROLE}:  ./scripts/move-issue.sh ${ISSUE_ID} in_progress --role ${ROLE} --note \"squash conflict: rebase '${BRANCH}' on ${DEFAULT_BRANCH}\"" \
    "         Dev:  rebase it with the line below and resolve; pushing '${BRANCH}' with --force-with-lease is the operator's act: file it through ./scripts/ask.sh --card ${ISSUE_ID}, park ${ISSUE_ID} (./scripts/move-issue.sh ${ISSUE_ID} blocked --role Dev --note \"Blocked: <the question's path>\") and carry on with other work; once the push has landed, move ${ISSUE_ID} to dev_complete:" \
    "               git fetch ${KWT_REMOTE} && git rebase ${KWT_REMOTE}/${DEFAULT_BRANCH} '${BRANCH}'" \
    "         ${ROLE}, which reads the new tip and, where the code changed, commits its verdict again:  ./scripts/finish-pr.sh ${ISSUE_ID}"
fi

# ── Empty merge: the branch has no net change vs the trunk. Abort non-zero WITHOUT deleting the
#    branch or advancing the issue.
if git -C "$KWT" diff --cached --quiet 2>/dev/null; then
  git -C "$KWT" reset --hard "$KWT_REMOTE/$DEFAULT_BRANCH" --quiet 2>/dev/null || true
  # kit-route: git branch -D => the operator's act, named so in this Next:
  kit_refuse 1 branch-no-net-change \
    "Error: '${BRANCH}' has no net changes vs ${DEFAULT_BRANCH} — nothing to merge." \
    "       Aborting: the branch is NOT deleted and ${ISSUE_ID} stays in dev_complete/." \
    "Next: if '${BRANCH}' was already merged, delete the stale branch (the operator's act: file it through ./scripts/ask.sh and carry on; git branch -D '${BRANCH}') and advance the card with ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role $ROLE --note \"<what the review found>\"; if it should carry changes, send ${ISSUE_ID} back to Dev."
fi

# ── THE TREE THAT LANDS IS THE TREE GATED (contracts/landing-gate.md § 2). The squash above staged the branch onto the trunk tip this op
#    synced to; that index is named as a tree and wrapped in a commit no ref names (its parent is the board worktree's HEAD, so the trunk's
#    scripts/verify.sh still judges a branch that changes it), and the gate runs on that commit in a fresh worktree. A branch that is only
#    behind the trunk is not refused for it: the gate reads what the two make together. The commit below is checked to be this tree.
_land_tree="$(git -C "$KWT" write-tree 2>/dev/null || true)"
_trunk_at="$(git -C "$KWT" rev-parse --verify --quiet HEAD 2>/dev/null || true)"
_pre_tip=""
if [ -n "$_land_tree" ] && [ -n "$_trunk_at" ]; then
  _pre_tip="$(GIT_AUTHOR_NAME=kit-premerge GIT_AUTHOR_EMAIL=kit-premerge@invalid GIT_COMMITTER_NAME=kit-premerge GIT_COMMITTER_EMAIL=kit-premerge@invalid \
    git -C "$KWT" commit-tree --no-gpg-sign "$_land_tree" -p "$_trunk_at" -m "${ISSUE_ID}: the squash of ${QA_READ_FULL:0:9} onto ${_trunk_at:0:9}, for the pre-merge gate" 2>/dev/null || true)"
fi
_land_what="the squash of '${BRANCH}' (${QA_READ_FULL:0:9}) onto ${DEFAULT_BRANCH} (${_trunk_at:0:9})"
_land_drop=""; [ -z "$_land_tree" ] || _land_drop="$(_runner_dropped "$_trunk_at" "$_land_tree")"
if [ -n "$_land_drop" ]; then
  kit_refuse 1 landing-drops-gate-runner \
    "Error: ${_land_what} ${_land_drop}, and ${DEFAULT_BRANCH} holds a runner there — refusing to merge '${BRANCH}'." \
    "       No squash commit, no push, no branch deletion, no issue advance." \
    "       ${DEFAULT_BRANCH}'s copy judges a branch that changes the runner, so the gate would pass, and no later landing or move would have a gate to run" \
    "       (process/contracts/landing-gate.md § 3)." \
    "Next: $(_runner_back_next "$_land_tree")"
fi
echo ""
echo "The pre-merge gate reads ${_land_what}: the tree that lands."
_pre_tmp="${TMPDIR:-/tmp}"; _pre_tmp="${_pre_tmp%/}"
if [ "$ALLOW_STUB" = "true" ] && [ -n "${FINISH_PR_PREMERGE_CMD:-}" ]; then
  echo "Pre-merge gate (blocking): ${FINISH_PR_PREMERGE_CMD}"
  kit_gate_run "$MAIN_ROOT" "$_pre_tip" "$KWT" finish-pr-premerge --stub "${FINISH_PR_PREMERGE_CMD}" "$PWD"
else
  _pre_nl='
'
  kit_gate_run "$MAIN_ROOT" "$_pre_tip" "$KWT" finish-pr-premerge \
    --prep-line "Preparing the pre-merge worktree with POST_MERGE_PREP: " \
    --banner "Pre-merge gate (blocking): %TREE%/scripts/verify.sh --quick" \
    --staged-banner "Pre-merge gate (blocking): ${DEFAULT_BRANCH}'s scripts/verify.sh --quick, run in %TREE%${_pre_nl}  '${BRANCH}' changes scripts/verify.sh, so ${DEFAULT_BRANCH}'s copy judges it; the branch's governs from the next landing."
fi
_pre_rc="$KIT_GATE_RC"
# The gate ran in a fresh tree of tracked files, so a gate that passes in your checkout and fails here is usually missing what the checkout
# has installed; POST_MERGE_PREP prepares every fresh tree, and the trunk's declaration is the one read.
_prep_next="$(kit_prep_hint "$ROLE" "$DEFAULT_BRANCH" "re-run finish-pr.sh")"
_prep_rc_hint="$(kit_prep_rc_hint "${KIT_GATE_PREP_RC:-0}")"
case "$KIT_GATE_CLASS" in
  pass)
    if [ "$ALLOW_STUB" = "true" ] && [ -n "${FINISH_PR_PREMERGE_CMD:-}" ]; then
      echo "  pre-merge verify --quick: STUB — a test-only command ran in the gate's place; nothing was measured"
    else
      echo "  pre-merge verify --quick: PASS"
    fi ;;
  unavailable)
    kit_refuse 1 premerge-tree-unavailable \
      "Error: could not make a fresh worktree of ${_land_what}, the tree being landed, to run the pre-merge gate in." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "Next: free disk space or the temporary directory (TMPDIR=${_pre_tmp}), then re-run finish-pr.sh." ;;
  prep-failed)
    kit_refuse 1 premerge-prep-failed \
      "Error: POST_MERGE_PREP exited ${KIT_GATE_PREP_RC} in the fresh pre-merge worktree — the gate did not run; refusing to merge '${BRANCH}'." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      ${_prep_rc_hint:+"$_prep_rc_hint"} \
      "Next: fix the POST_MERGE_PREP command in scripts/config.sh on ${DEFAULT_BRANCH} (it prepares every fresh tree the gate runs in; the operator's act: file it through ./scripts/ask.sh and carry on), then re-run finish-pr.sh." ;;
  stage-failed)
    echo "Error: could not stage ${DEFAULT_BRANCH}'s scripts/verify.sh beside the branch's tree — refusing to merge '${BRANCH}'." >&2
    exit 1 ;;   # exit-class: internal
  runner-absent)
    kit_refuse 1 premerge-gate-runner-absent \
      "Error: pre-merge gate COULD NOT RUN: the fresh tree of ${_land_what} holds no executable scripts/verify.sh — refusing to merge '${BRANCH}'." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "       Nothing about the branch was measured: the runner is absent, or it is there without its executable bit (mode 100755)." \
      "Next: land scripts/verify.sh on ${DEFAULT_BRANCH} (the kit ships it as a frame with an EMPTY gate table; declare your gates in it), committed executable (mode 100755). Under core.fileMode=false a plain  git add  records a new file as 100644, so record the bit with  git add --chmod=+x scripts/verify.sh  and commit it; then re-run finish-pr.sh." ;;
  empty-table)
    kit_refuse 1 premerge-gate-refused-to-run \
      "Error: pre-merge gate REFUSED TO RUN (verify.sh exit 2: the GATES table is empty) — refusing to merge '${BRANCH}'." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "       ${DEFAULT_BRANCH}'s GATES table is empty, and a runner with no gate authorises no landing, so ${DEFAULT_BRANCH}'s runner has nothing to judge this branch by." \
      "Next: land the gate table on ${DEFAULT_BRANCH} first: declare the gates in scripts/verify.sh in this checkout, run  ./scripts/register-commit.sh --role $ROLE --message \"declare the gates\" scripts/verify.sh  (it commits to ${DEFAULT_BRANCH} and leaves this branch as it is), restore this checkout's committed copy with  git checkout -- scripts/verify.sh  (the gate checkout's copy must match its HEAD, or the re-run refuses it as LOCALLY MODIFIED; ${DEFAULT_BRANCH} now holds the table), then re-run finish-pr.sh; if that then says the branch is stacked on a base that already landed (the table was its only change), follow the rebase it names." ;;
  refused)
    kit_refuse 1 premerge-gate-refused-to-run \
      "Error: pre-merge gate REFUSED TO RUN (verify.sh exit 2: an empty or malformed GATES table, an unknown argument, a narrowed run's precondition, or --quick over a table whose every gate is class full) — refusing to merge '${BRANCH}'." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "       Nothing about the branch was measured: this is the gate's own configuration, not the branch." \
      "Next: fix scripts/verify.sh (its own refusal names what it needs), then re-run finish-pr.sh." ;;
  could-not-run)
    kit_refuse 1 premerge-gate-could-not-run \
      "Error: pre-merge gate COULD NOT RUN (verify.sh exit 3: a gate never executed, and none failed) — refusing to merge '${BRANCH}'." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "       Nothing about the branch was measured." \
      "Next: fix what the gate needs to start (its summary names it), then re-run finish-pr.sh." \
      "$_prep_next" ;;
  failed|*)
    kit_refuse 1 premerge-gate-failed \
      "Error: pre-merge gate FAILED — refusing to merge '${BRANCH}'." \
      "       It ran on ${_land_what}, the tree that would land: a red there is the branch's own, or the branch with what ${DEFAULT_BRANCH} gained since they parted, which a gate at the branch's tip does not see." \
      "       No squash commit, no push, no branch deletion, no issue advance." \
      "Next: QA sends it back to Dev:  ./scripts/move-issue.sh ${ISSUE_ID} in_progress --role $ROLE --note \"<what failed>\"; Dev brings '${BRANCH}' up to ${DEFAULT_BRANCH} and makes that tree green (a branch only behind ${DEFAULT_BRANCH} and green with it needs nothing); QA reads what changed and commits its verdict again, then re-run finish-pr.sh." \
      "$_prep_next" ;;
esac

# ── THE BRANCH MUST STILL BE THE REVISION THAT WAS READ. The QA Verdict, the gate checkout and the
#    gate all used the tip resolved above; the gate can run long, and a commit that reached the branch
#    meanwhile would be squashed unread under an Activity note that names the earlier revision.
#    Merging the read sha alone would land what was read and strand the late commit, so it refuses.
_moved_tip="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${BRANCH_REF}^{commit}" 2>/dev/null || true)"
if [ -z "$QA_READ_FULL" ] || [ "$_moved_tip" != "$QA_READ_FULL" ]; then
  kit_refuse 1 branch-moved-during-gate \
    "Error: '${BRANCH}' moved while the pre-merge gate ran: it was read and gated at ${QA_READ_FULL:0:9} and is now at ${_moved_tip:0:9}." \
    "       Refusing BEFORE any destructive step: no squash, no push, no branch deletion, no issue advance." \
    "       The commits that arrived were not read by QA and not gated." \
    "Next: re-run ./scripts/finish-pr.sh ${ISSUE_ID} to read and gate the branch as it now is; if those commits should not be on '${BRANCH}', move the branch back first."
fi

# The index still holds the tree the gate read: nothing else writes the board worktree under the lock, so a difference is a defect here.
if [ "$(git -C "$KWT" write-tree 2>/dev/null || true)" != "$_land_tree" ]; then
  echo "Error: the board worktree's staged squash is no longer the tree the pre-merge gate read (${_land_tree:0:12}) — refusing to commit it. Nothing was committed or pushed." >&2
  exit 1   # exit-class: internal
fi

# The squash's record line marks it a landing, so a later sync publishes it only as the fast-forward gated here, or drops it and names the re-run.
KWT_RECORD_LANDING="$(printf '%s\t%s\t%s' "$ISSUE_ID" "$BRANCH" "$QA_READ_FULL")"
kwt_commit "$SQUASH_MSG" "the squash" "the branch's own content is what was refused (a hook names the staged path, for example a hat file the branch committed): fix it on '${BRANCH}', push the branch, then run finish-pr.sh again. ${ISSUE_ID} stays in dev_complete/."
# Two lines, the second after the push, which reads the published sha back off the ref.
_squash_pending=false   # committed: what is in the worktree now is a commit, not a staged change
KWT_RECORD_LANDING=""   # the card's own move after the landing is an ordinary board commit
# THE COMMIT HOLDS THE TREE THE GATE READ: a pre-commit hook that stages or changes a file while the commit is made (the project's, through
# core.hooksPath) puts a tree in it that no gate read. Drop the commit and its record, and refuse before anything is pushed.
if [ "$(git -C "$KWT" rev-parse --verify --quiet 'HEAD^{tree}' 2>/dev/null || true)" != "$_land_tree" ]; then
  git -C "$KWT" reset -q --hard HEAD^ >/dev/null 2>&1 || true
  kwt__pending_prune
  KWT_UNPUSHED=""; KWT_UNPUSHED_LANDING=false
  # kit-route: make it refuse instead of changing the commit => the operator's act, named so in this Next:
  kit_refuse 1 landing-commit-tree-changed \
    "Error: the squash commit holds a tree other than the one the pre-merge gate read (${_land_tree:0:12}): a hook changed what was staged while the commit was made — refusing (${ISSUE_ID} NOT advanced)." \
    "       The commit was dropped from the board worktree: nothing reached ${KWT_REMOTE}, and '${BRANCH}' and ${ISSUE_ID} are where they were." \
    "Next: find the hook that stages or rewrites files during a commit (core.hooksPath names where they are; it ran in '$KWT') and make it refuse instead of changing the commit, landed on ${DEFAULT_BRANCH} (the operator's act: file it through ./scripts/ask.sh and carry on); then re-run ./scripts/finish-pr.sh ${ISSUE_ID}."
fi
SHA=$(git -C "$KWT" rev-parse --short HEAD)
echo "Squash commit: ${SHA} — made locally in the kanban worktree; publishing to the trunk next."
# Push HEAD → trunk and keep the operator's checkout / local ref current.
# A push failure AFTER the local commit is fatal — kwt_finalize prints the loud
# recovery text; ABORT here rather than proceeding to branch deletion.
# A LOST RACE IS NOT REBASED (--no-rebase): the tree a rebase makes is one the gate never read. kwt_finalize drops the commit and its
# record, so no later op publishes it, and the landing refuses; the re-run syncs to the new trunk and gates what lands there.
_fin_rc=0; kwt_finalize --no-rebase || _fin_rc=$?
if [ "$_fin_rc" -eq 2 ]; then
  kit_refuse 1 landing-push-raced \
    "Error: ${KWT_REMOTE}/${DEFAULT_BRANCH} moved while '${BRANCH}' was being landed, so the squash the pre-merge gate read is not the tree a push would land now — refusing (${ISSUE_ID} NOT advanced)." \
    "       The squash commit was dropped from the board worktree, not rebased and not left to publish: nothing reached ${KWT_REMOTE}, and '${BRANCH}' and ${ISSUE_ID} are where they were." \
    "Next: re-run ./scripts/finish-pr.sh ${ISSUE_ID}: it syncs to ${DEFAULT_BRANCH} as it now is, squashes onto that and gates what would land."
fi
if [ "$_fin_rc" -ne 0 ]; then
  # kit-route: git -C '$MAIN_ROOT' => the operator's act, named so in this Next:
  kit_refuse 1 landing-push-failed \
    "Error: push failed after the squash commit — aborting BEFORE branch deletion (${ISSUE_ID} NOT advanced)." \
    "       The squash commit is local in '$KWT', recorded as this landing (unless the record could not be written: then every later board command refuses until it is published). Once the remote answers, the next board command publishes it if ${DEFAULT_BRANCH} has not moved, the tree the gate read; if ${DEFAULT_BRANCH} has moved, it drops the squash and its record and names the re-run, which gates it on the trunk as it is then." \
    "Next: if that command's Note says it published the commits an earlier op left, the squash among them (its subject holds '(squash-merge ${BRANCH})'), finish the landing by hand (re-running finish-pr.sh would find nothing left to merge); deleting the branch is the operator's act: file it through ./scripts/ask.sh and carry on:" \
    "         git -C '$MAIN_ROOT' branch -D '${BRANCH}'; git -C '$MAIN_ROOT' push ${KWT_REMOTE} --delete '${BRANCH}'" \
    "         ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role $ROLE --note '<what the review found>'" \
    "      If its Note says it dropped the squash, run ./scripts/finish-pr.sh ${ISSUE_ID} again instead."
fi
# The PUBLISHED sha, from the library that read it back off the ref; no rebase remakes it (a lost race refused above).
echo "Published: ${KWT_LANDED_SHA:-<unknown>} on ${DEFAULT_BRANCH} — \"${SQUASH_MSG}\""
# ── THE RECOVERY IS PRINTED NOW, while the run is healthy (doctrine/fix-execution.md § A.7): a
#    killed run prints no failure branch, and from here the merge is on the trunk.
{
  echo ""
  echo "── LANDED. Steps 1-2 of 4 are DONE and are on ${KWT_REMOTE}/${DEFAULT_BRANCH}; this run does steps 3-4 next."
  echo "   Only if it stops here — killed, timed out, disconnected — the landing is"
  # kit-route: git -C '$MAIN_ROOT' => the operator's act, named so in this statement
  echo "   COMPLETE but the cleanup is NOT. Finish it with exactly these two steps (step 3 by hand is the operator's act: file it through ./scripts/ask.sh and carry on):
     3. git -C '$MAIN_ROOT' branch -D '${BRANCH}'; git -C '$MAIN_ROOT' push ${KWT_REMOTE} --delete '${BRANCH}'"
  echo "     4. ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role $ROLE --landed-at ${KWT_LANDED_SHA:-<the published sha>} --note '<what the review found>'"
  echo "   Both are safe to re-run: each half of step 3 may report the branch not found, and"
  echo "   step 4 refuses an issue that is no longer in dev_complete/."
  echo ""
} 
# ── THE TABLE, RE-READ AT THE LANDED COMMIT: surfaced, never gating (the landing is done). The gate read each pointer where it
#    belongs, code at the branch, any other path at the trunk or else at the branch; read-verdict.sh reads the landed trunk, where a line the squash changed
#    (the trunk edited code the branch did not, or the branch a record) reads otherwise. Said now, while QA has the landing's output.
#    It is the whole table check, the project's own cell checks (scripts/qa-cell.d/) included, run once more after the publish.
if [ -n "${KWT_LANDED_SHA:-}" ]; then
  _rr_dir="$(mktemp -d "${TMPDIR:-/tmp}/finish-pr-reread.XXXXXX" 2>/dev/null || true)"
  if [ -z "$_rr_dir" ]; then
    echo "Note: the QA Verdict table was not re-read at the landed commit ${KWT_LANDED_SHA} (no temporary directory could be made); ./scripts/read-verdict.sh ${ISSUE_ID} reads it there."
  elif ! _rr_out="$( KIT_PROGRESS_DIR="$_rr_dir" kit_qa_verdict_check "$SRC" "$ISSUE_ID" "$MAIN_ROOT" "$KWT_LANDED_SHA" 2>&1 )"; then
    _rr_rule="$(sed -n 's/.*refusal=\([a-z0-9-]*\).*/\1/p' "$_rr_dir"/*.tsv 2>/dev/null | sed -n '1p')"
    echo "Note: read at the landed commit ${KWT_LANDED_SHA}, the QA Verdict table would be refused (${_rr_rule:-the gate refused}), though the landing passed it: a line a row cites differs between where the landing read it and the landed trunk."
    printf '%s\n' "$_rr_out" | sed -n '/^Error: /p' | sed -n '1,3p' | sed 's/^/  /'
    echo "  ./scripts/read-verdict.sh ${ISSUE_ID} will say would REFUSE: re-cite each row named above as the landed trunk reads it, and commit the card with ./scripts/register-commit.sh."
  fi
  [ -z "$_rr_dir" ] || rm -rf "$_rr_dir"
fi

# Release our lock so the move-issue.sh sub-invocation can acquire it (not reentrant).
kwt_unlock

# ── Delete the branch (local unless a worktree holds it, and remote). If the operator's main checkout is sitting
#    ON the branch (the common "board moves from a feature branch" case), switch it
#    to the trunk first — the work has landed, so returning to the trunk is correct.
#    A worktree deleted by hand outside the project folder still holds its branch (a board op leaves its registration: kwt__drop_deleted), so the landing prunes here, and nowhere before it has landed.
git -C "$MAIN_ROOT" worktree prune >/dev/null 2>&1 || true
MAIN_HEAD="$(git -C "$MAIN_ROOT" symbolic-ref --short HEAD 2>/dev/null || echo "")"
if [ "$MAIN_HEAD" = "$BRANCH" ]; then
  if git -C "$MAIN_ROOT" diff --quiet 2>/dev/null && git -C "$MAIN_ROOT" diff --cached --quiet 2>/dev/null; then
    if git -C "$MAIN_ROOT" checkout "$DEFAULT_BRANCH" --quiet 2>/dev/null; then
      echo "Switched the main checkout to ${DEFAULT_BRANCH} (the branch is about to be deleted)."
    else
      echo "Note: could not switch the main checkout to ${DEFAULT_BRANCH}; delete '${BRANCH}' by hand." >&2
    fi
  else
    echo "Note: main checkout is on '${BRANCH}' with local changes — not switching; '${BRANCH}' left undeleted." >&2
  fi
fi

# A clean gate checkout ON the branch by name is detached now, where the post-merge reading
# would leave it anyway, so the branch is free to delete.
if [ -n "${KWT_LANDED_SHA:-}" ] \
   && [ "$(git -C "$GATE_WORKTREE" symbolic-ref -q --short HEAD 2>/dev/null || true)" = "$BRANCH" ] \
   && git -C "$GATE_WORKTREE" diff --quiet 2>/dev/null && git -C "$GATE_WORKTREE" diff --cached --quiet 2>/dev/null \
   && git -C "$GATE_WORKTREE" checkout --detach --quiet "$KWT_LANDED_SHA" 2>/dev/null; then
  echo "Detached the gate checkout '${GATE_WORKTREE}' at the landed commit ${KWT_LANDED_SHA} (it was on '${BRANCH}'),"
  echo "  so the branch can be deleted. It is left there: the post-merge check reads it."
fi

# ── THE DELETE ARMS REPORT WHAT THEY DID. git's stderr is shown; the remote delete is CONFIRMED
#    by re-reading the remote (a ref can survive a delete that exited 0); the probe's three
#    outcomes (present / absent / probe failed) are kept apart; each arm records the outcome the
#    Activity note is built from. The exit status is unaffected: a surviving branch is residue.

# Delete the local branch unless it is still checked out somewhere.
LOCAL_DELETE_STATE="unknown"
if git -C "$MAIN_ROOT" worktree list --porcelain 2>/dev/null | grep -xF "branch refs/heads/$BRANCH" >/dev/null; then
  LOCAL_DELETE_STATE="worktree-held"
  _wt_holder="$(git -C "$MAIN_ROOT" worktree list --porcelain 2>/dev/null \
    | awk -v b="branch refs/heads/$BRANCH" '!d && /^worktree /{w=substr($0,10)} !d && $0==b{print w; d=1}')"
  {
    echo "Note: local branch '${BRANCH}' was NOT deleted — it is checked out in a worktree:"
    echo "        ${_wt_holder:-(unknown worktree)}"
    echo "      Force-deleting a branch another worktree holds is not a fix. When that"
    # kit-route: git -C '${MAIN_ROOT}' branch -D => the operator's act, named so on this line
    echo "      worktree is done (the operator's act: file it through ./scripts/ask.sh and carry on): git -C '${MAIN_ROOT}' branch -D '${BRANCH}'"
    echo "      This script removes no worktree (it could lose files the repository does not hold). Remove it first with"
    echo "      git -C '${MAIN_ROOT}' worktree remove '${_wt_holder:-<path>}'  (it refuses one holding changes, but deletes what git ignores in it, such as another worktree under its .worktrees/: look first); check-board.sh's [f] lists them."
  } >&2
elif ! kit_card_branch_rev "$MAIN_ROOT" "$BRANCH" - >/dev/null; then
  LOCAL_DELETE_STATE="absent"
  echo "Local branch '${BRANCH}' is already gone — nothing to delete."
else
  if _local_out="$(git -C "$MAIN_ROOT" branch -D "$BRANCH" 2>&1)"; then
    LOCAL_DELETE_STATE="deleted"
    echo "Deleted local branch '${BRANCH}'."
  else
    LOCAL_DELETE_STATE="failed"
    {
      echo "Note: local branch '${BRANCH}' could NOT be deleted — git said:"
      printf '%s\n' "$_local_out" | sed 's/^/        /'
      # kit-route: git -C '${MAIN_ROOT}' branch -D => the operator's act, named so on this line
      echo "      Delete it by hand (the operator's act: file it through ./scripts/ask.sh and carry on): git -C '${MAIN_ROOT}' branch -D '${BRANCH}'"
    } >&2
  fi
fi

# Delete the remote branch only if it exists on the remote (honor $KWT_REMOTE).
REMOTE_DELETE_STATE="unknown"
_probe_out="$(git -C "$MAIN_ROOT" ls-remote --exit-code --heads "$KWT_REMOTE" "$BRANCH" 2>&1)" \
  && _probe_rc=0 || _probe_rc=$?
case "$_probe_rc" in
  0)
    _push_out="$(git -C "$MAIN_ROOT" push "$KWT_REMOTE" --delete "$BRANCH" 2>&1)" \
      && _push_rc=0 || _push_rc=$?
    _confirm_out="$(git -C "$MAIN_ROOT" ls-remote --heads "$KWT_REMOTE" "$BRANCH" 2>&1)" \
      && _confirm_rc=0 || _confirm_rc=$?
    if [ "$_push_rc" -ne 0 ]; then
      REMOTE_DELETE_STATE="failed"
      {
        echo "WARNING: could NOT delete remote branch '${KWT_REMOTE}/${BRANCH}' — the push exited ${_push_rc} and git said:"
        printf '%s\n' "$_push_out" | sed 's/^/           /'
        echo "         The LANDING IS FINE: '${BRANCH}' is merged and ${DEFAULT_BRANCH} is pushed."
        # kit-route: git -C '${MAIN_ROOT}' push => the operator's act, named so in this statement
        echo "         What survived is the remote branch. Finish the job (the operator's act: file it through ./scripts/ask.sh and carry on):
           git -C '${MAIN_ROOT}' push ${KWT_REMOTE} --delete '${BRANCH}'"
      } >&2
    elif [ "$_confirm_rc" -ne 0 ]; then
      REMOTE_DELETE_STATE="unconfirmed"
      {
        echo "WARNING: the delete of '${KWT_REMOTE}/${BRANCH}' reported success but could NOT be confirmed —"
        echo "         the follow-up ls-remote exited ${_confirm_rc} and said:"
        printf '%s\n' "$_confirm_out" | sed 's/^/           /'
        echo "         Treat the branch as POSSIBLY STILL PRESENT. Check with:"
        echo "           git -C '${MAIN_ROOT}' ls-remote --heads ${KWT_REMOTE} '${BRANCH}'"
      } >&2
    elif [ -n "$_confirm_out" ]; then
      REMOTE_DELETE_STATE="survived"
      {
        echo "WARNING: '${KWT_REMOTE}/${BRANCH}' SURVIVED a delete that reported SUCCESS."
        echo "         the delete push exited 0 and said:"
        printf '%s\n' "$_push_out" | sed 's/^/           /'
        echo "         ...yet ${KWT_REMOTE} still advertises the ref:"
        printf '%s\n' "$_confirm_out" | sed 's/^/           /'
        echo "         The LANDING IS FINE: '${BRANCH}' is merged and ${DEFAULT_BRANCH} is pushed."
        echo "         This is residue, and an exit code cannot see it — only this measurement can."
        echo "         Something is RE-CREATING the ref (a mirror or a sync pushing back into"
        echo "         ${KWT_REMOTE}?), or the remote accepted the delete without applying it."
        # kit-route: git -C '${MAIN_ROOT}' push => the operator's act, named so on this line
        echo "         Re-run (the operator's act: file it through ./scripts/ask.sh and carry on):  git -C '${MAIN_ROOT}' push ${KWT_REMOTE} --delete '${BRANCH}'"
        echo "         If it returns again, that is a REMOTE-SIDE question, not a git one."
      } >&2
    else
      REMOTE_DELETE_STATE="deleted"
      echo "Deleted remote branch '${KWT_REMOTE}/${BRANCH}' (confirmed gone by ls-remote)."
    fi
    ;;
  2)
    REMOTE_DELETE_STATE="absent"
    echo "Remote branch '${KWT_REMOTE}/${BRANCH}' is not on '${KWT_REMOTE}' — nothing to delete."
    ;;
  *)
    REMOTE_DELETE_STATE="probe-failed"
    {
      echo "Note: could not tell whether '${BRANCH}' exists on '${KWT_REMOTE}' — the ls-remote probe"
      echo "      exited ${_probe_rc} and said:"
      printf '%s\n' "$_probe_out" | sed 's/^/        /'
      echo "      NO delete was attempted, so the remote branch may still be there. Check with:"
      echo "        git -C '${MAIN_ROOT}' ls-remote --heads ${KWT_REMOTE} '${BRANCH}'"
    } >&2
    ;;
esac

# ── Compose the Activity note from the two outcome variables, so the board never records a
#    deletion the run did not perform. An operator-supplied --note was completed before the plan.
if [ "$NOTE_GIVEN" != "true" ]; then
  case "$LOCAL_DELETE_STATE" in
    deleted)       _local_clause="local branch deleted" ;;
    absent)        _local_clause="local branch already gone" ;;
    worktree-held) _local_clause="LOCAL BRANCH KEPT (still checked out in a worktree)" ;;
    *)             _local_clause="LOCAL BRANCH NOT DELETED (see the run output)" ;;
  esac
  case "$REMOTE_DELETE_STATE" in
    deleted)     _remote_clause="${KWT_REMOTE} branch deleted (confirmed gone)" ;;
    absent)      _remote_clause="nothing on ${KWT_REMOTE} to delete" ;;
    survived)    _remote_clause="${KWT_REMOTE} BRANCH STILL PRESENT after a delete that reported success — needs a manual sweep" ;;
    unconfirmed) _remote_clause="${KWT_REMOTE} delete UNCONFIRMED (the follow-up ls-remote failed)" ;;
    failed)      _remote_clause="${KWT_REMOTE} BRANCH NOT DELETED (the push was refused)" ;;
    probe-failed) _remote_clause="${KWT_REMOTE} NOT PROBED, no delete attempted" ;;
    *)           _remote_clause="${KWT_REMOTE} branch state UNKNOWN" ;;
  esac
  _squash_clause=""
  [ -z "${KWT_LANDED_SHA:-}" ] || _squash_clause=" as ${KWT_LANDED_SHA}"
  NOTE="Review — PASS. Squash-merged '${BRANCH}'${_rev_clause} into ${DEFAULT_BRANCH}${_squash_clause}; ${_local_clause}; ${_remote_clause}.${_stub_clause}${_unchecked_clause}"
fi

# ── Advance the issue dev_complete/ → qa_complete/. move-issue.sh inherits the
#    full worktree machinery: lock + bootstrap + sync + commit + push + board-view ff.
echo ""
echo "Advancing ${ISSUE_ID} → qa_complete/..."
MOVE_ARGS=("$ISSUE_ID" qa_complete --role "$ROLE" --note "$NOTE")
[ "$DISCARD_DIRTY" = "true" ] && MOVE_ARGS+=(--discard-dirty)
# The mover re-reads the QA Verdict table on the trunk; this landing checked the branch before the
# squash, so it passes the squash commit and the mover verifies it (an unset sha means no skip).
[ -z "${KWT_LANDED_SHA:-}" ] || MOVE_ARGS+=(--landed-at "$KWT_LANDED_SHA")
# An `if`, not a bare call: under `set -e` a failed move would exit 1 ("nothing landed") after
# the squash landed. This is where exit 3 comes from.
if ! "$SCRIPT_DIR/move-issue.sh" "${MOVE_ARGS[@]}"; then
  LANDED_INCOMPLETE=1
  {
    echo ""
    echo "WARNING: the board advance FAILED — but ${ISSUE_ID} IS LANDED."
    echo "         The squash is on ${KWT_REMOTE}/${DEFAULT_BRANCH}; what did not happen is the"
    echo "         dev_complete/ → qa_complete/ move, so the board still shows it in review."
    echo "         DO NOT re-run this script: the branch is merged and the squash would have"
    echo "         nothing to do. Finish with just the move (the mover runs only as the trunk's copy, so"
    echo "         bring this checkout to the trunk first):"
    echo "           git switch ${DEFAULT_BRANCH} && git pull --ff-only && ./scripts/move-issue.sh ${ISSUE_ID} qa_complete --role $ROLE --landed-at ${KWT_LANDED_SHA:-<the published sha>} --note '<what the review found>'"
  } >&2
fi

echo ""
_residue=""
case "$LOCAL_DELETE_STATE" in deleted|absent) ;; *) _residue="local" ;; esac
case "$REMOTE_DELETE_STATE" in deleted|absent) ;; *) _residue="${_residue:+$_residue and }${KWT_REMOTE}" ;; esac
if [ "${LANDED_INCOMPLETE:-0}" -eq 0 ]; then
  echo "Done. ${ISSUE_ID} landed on '${DEFAULT_BRANCH}' and is now in progress/qa_complete/ (pushed).${_residue:+ Residue: the ${_residue} branch '${BRANCH}' is not confirmed gone (see above).}"
else
  echo "LANDED, NOT FINISHED. ${ISSUE_ID} is on '${DEFAULT_BRANCH}'; one or more follow-up steps did not complete (see above)."
fi

# ── POST-MERGE CHECK: surfaced, never gating (the `if` wrappers keep `set -e` off a red).
#    It reads the LANDED COMMIT, never the gate checkout where it stands: that checkout may hold the
#    branch or any other commit. The tree, in order:
#      0. a FRESH detached worktree at the landed commit, prepared by its POST_MERGE_PREP, whenever the landed tree's
#         scripts/config.sh declares one: the gate needs an install the gate checkout may lack, and is left alone;
#      1. the gate checkout, if it is ON <trunk> by name, clean, and contains the landed commit;
#      2. else, if clean, the gate checkout DETACHED AT THE LANDED COMMIT, and left there (its
#         installed dependencies survive a detach);
#      3. else (uncommitted tracked changes, or the detach refused) a FRESH detached worktree at
#         the landed commit, removed afterwards — without those dependencies, and it says so —
#         unless the landed tree's scripts/config.sh declares POST_MERGE_PREP, which runs in it first;
#      4. no tree, no executable gate, or a POST_MERGE_PREP declaration that could not be read: COULD NOT RUN (contracts/verify-gate.md § 3), as is a
#         gate that exits 3. Never PASS, never FAIL.
#    "The landed commit" means its tracked content; untracked files in the checkout are read too.
#    Every step below is `set -e`-safe: the landing has happened. The operand is KWT_LANDED_SHA
#    (read back after the push), never the kanban worktree's HEAD.
# RULE-COPIES:BEGIN — deliberate copies of where the post-merge reading leaves the gate checkout; the self-test holds them.
# key: detached at the landed commit
# copies: .claude/roles/qa.md
# RULE-COPIES:END
echo ""
echo "Post-merge mechanical check (surfaced, not blocking):"
PM_TREE=""; PM_HOW=""; PM_FRESH_DIR=""; PM_UNRUNNABLE=""; _pm_prep_rc=""; _pm_sum=""; _pm_failed=""; _pm_hint=""; _pm_dirty=""; _pm_without="without your installed dependencies"
_pm_landed=""
[ -n "${KWT_LANDED_SHA:-}" ] \
  && _pm_landed="$(git -C "$MAIN_ROOT" rev-parse --verify --quiet "${KWT_LANDED_SHA}^{commit}" 2>/dev/null || true)"
_pm_clean() { git -C "$1" diff --quiet 2>/dev/null && git -C "$1" diff --cached --quiet 2>/dev/null; }
if [ -z "$_pm_landed" ]; then
  PM_UNRUNNABLE="the landed commit is not known (no published sha was read back), so there is no revision to read"
else
  _pm_head="$(git -C "$GATE_WORKTREE" rev-parse HEAD 2>/dev/null || true)"
  _pm_ref="$(git -C "$GATE_WORKTREE" symbolic-ref -q --short HEAD 2>/dev/null || true)"
  _pm_was="${_pm_ref:-a detached HEAD at ${_pm_head:0:9}}"
  _pm_why=""
  # A DECLARED PREP means the gate needs something installed, which the gate checkout may lack (a primary checkout whose work
  # is all in worktrees never ran it): its reading would be a red the trunk does not have. So the reading is taken as the
  # pre-merge one was, in a fresh worktree the prep prepares, and the gate checkout is neither moved nor prepared.
  # A declaration that cannot be read leaves the tree unknown: reading in place could be the false red the prep exists to
  # prevent, and the landing has happened, so the reading could not run rather than the landing refusing.
  _pm_tmp="${TMPDIR:-/tmp}"; _pm_tmp="${_pm_tmp%/}"; _pm_declared=""
  if _pm_cfg="$(mktemp "${_pm_tmp}/finish-pr-config.XXXXXX" 2>/dev/null)"; then
    git -C "$MAIN_ROOT" show "${_pm_landed}:scripts/config.sh" > "$_pm_cfg" 2>/dev/null \
      && _pm_declared="$(kit_declared_value "$_pm_cfg" POST_MERGE_PREP 2>/dev/null || true)"
    rm -f "$_pm_cfg"
  else
    PM_UNRUNNABLE="no temporary file could be made in ${_pm_tmp} to read whether the landed commit declares POST_MERGE_PREP, so the tree its gate needs is not known; the gate checkout was not moved"
  fi
  if [ -n "$PM_UNRUNNABLE" ]; then
    :
  elif [ -n "$_pm_declared" ]; then
    _pm_why="is not where the gate runs: the landed commit declares POST_MERGE_PREP, which prepares a fresh worktree (as it did the pre-merge one) and never this checkout"
  elif [ "$_pm_ref" = "$DEFAULT_BRANCH" ] && _pm_clean "$GATE_WORKTREE" \
     && git -C "$GATE_WORKTREE" merge-base --is-ancestor "$_pm_landed" "$_pm_head" 2>/dev/null; then
    PM_TREE="$GATE_WORKTREE"
    PM_HOW="the gate checkout, already on ${DEFAULT_BRANCH} and containing the landed commit"
  elif ! _pm_clean "$GATE_WORKTREE"; then
    _pm_why="has uncommitted tracked changes"
    _pm_hint="  Commit or stash the tracked changes in the gate checkout to read it in place (its installed dependencies are then part of the reading)."
    _pm_dirty="$( { git -C "$GATE_WORKTREE" -c core.quotePath=off diff --name-only; git -C "$GATE_WORKTREE" -c core.quotePath=off diff --cached --name-only; } 2>/dev/null | sort -u )"
  elif [ -z "$_pm_ref" ] && [ "$_pm_head" = "$_pm_landed" ]; then
    PM_TREE="$GATE_WORKTREE"
    PM_HOW="the gate checkout, detached at the landed commit"
  elif _pm_det_err="$(git -C "$GATE_WORKTREE" checkout --detach --quiet "$_pm_landed" 2>&1)"; then
    PM_TREE="$GATE_WORKTREE"
    PM_HOW="the gate checkout, detached to the landed commit"
    echo "  Detached the gate checkout '${GATE_WORKTREE}' at the landed commit ${KWT_LANDED_SHA} (it was on ${_pm_was}),"
    echo "  so this reading is of ${DEFAULT_BRANCH}, not of the branch. It is left there. Tracked content is the"
    echo "  landed commit's; untracked and ignored files in it (installed dependencies) are part of the reading."
  else
    _pm_nl=$'\n'
    _pm_why="refused the detach (git said: ${_pm_det_err%%"$_pm_nl"*})"
  fi
  if [ -n "$_pm_why" ]; then
    echo "  The gate checkout '${GATE_WORKTREE}' ${_pm_why}, so it is NOT moved;"
    echo "  reading ${DEFAULT_BRANCH} at ${KWT_LANDED_SHA} in a FRESH worktree instead."
    [ -z "$_pm_hint" ] || echo "$_pm_hint"
    if [ -n "$_pm_dirty" ]; then
      _pm_n=0
      while IFS= read -r _pm_p; do
        _pm_n=$((_pm_n + 1))
        [ "$_pm_n" -le 5 ] || continue
        echo "    changed: ${_pm_p}"
        case "$_pm_p" in
          progress/*) echo "      ${_pm_p} is a card copy: if its edit already landed through register-commit.sh, discard it here (the operator's act: file it through ./scripts/ask.sh and carry on) with"
                      # kit-route: git -C '${GATE_WORKTREE}' checkout HEAD => the operator's act, named so on the line above
                      echo "      git -C '${GATE_WORKTREE}' checkout HEAD -- '${_pm_p}'   (the operator's act; otherwise commit or stash it)" ;;
        esac
      done <<EOF_PM_DIRTY
$_pm_dirty
EOF_PM_DIRTY
      [ "$_pm_n" -le 5 ] || echo "    (+$((_pm_n - 5)) more)"
    fi
    _pm_tmp="${TMPDIR:-/tmp}"; _pm_tmp="${_pm_tmp%/}"
    if PM_FRESH_DIR="$(mktemp -d "${_pm_tmp}/finish-pr-postmerge.XXXXXX" 2>/dev/null)" \
       && git -C "$MAIN_ROOT" worktree add --detach --quiet "$PM_FRESH_DIR/tree" "$_pm_landed" >/dev/null 2>&1; then
      PM_TREE="$PM_FRESH_DIR/tree"
      PM_HOW="a FRESH worktree at the landed commit — it has none of your checkout's installed dependencies"
      # THE LANDED TREE'S OWN DECLARATION, read as text and never sourced or taken from the
      # environment: the reading must be reproducible from the commit it names. Empty = nothing runs.
      _pm_prep="$(kit_declared_value "$PM_TREE/scripts/config.sh" POST_MERGE_PREP 2>/dev/null || true)"
      if [ -n "$_pm_prep" ]; then
        echo "  Preparing the fresh worktree with the landed commit's POST_MERGE_PREP: ${_pm_prep}"
        if ( cd "$PM_TREE" && sh -c "$_pm_prep" </dev/null ); then
          PM_HOW="a FRESH worktree at the landed commit — prepared the fresh worktree with POST_MERGE_PREP and nothing else of your checkout's"
          _pm_without="prepared only by POST_MERGE_PREP, not with your installed dependencies"
        else
          _pm_prep_rc=$?
          PM_UNRUNNABLE="the declared POST_MERGE_PREP exited ${_pm_prep_rc} in the fresh worktree (the gate did not run)"
        fi
      fi
    else
      PM_UNRUNNABLE="the gate checkout could not be moved and no fresh worktree could be made at ${KWT_LANDED_SHA}"
    fi
  fi
fi
PM_READ=""
[ -n "$PM_TREE" ] && PM_READ="$(git -C "$PM_TREE" rev-parse --short HEAD 2>/dev/null || true)"
if [ -z "$PM_UNRUNNABLE" ] && [ -n "$PM_TREE" ] && ! { [ "$ALLOW_STUB" = "true" ] && [ -n "${FINISH_PR_VERIFY_CMD:-}" ]; } \
   && [ ! -x "$PM_TREE/scripts/verify.sh" ]; then
  PM_UNRUNNABLE="${DEFAULT_BRANCH}'s scripts/verify.sh at ${PM_READ:-?} is missing or not executable"
fi
if [ "$ALLOW_STUB" = "true" ] && [ -n "${FINISH_PR_VERIFY_CMD:-}" ]; then
  # shellcheck disable=SC2086  # intentional word-split of the test-only stub
  POSTMERGE_CMD=(${FINISH_PR_VERIFY_CMD})
else
  POSTMERGE_CMD=("$PM_TREE/scripts/verify.sh" --quick)
fi
_pm_rc=""
if [ -z "$PM_UNRUNNABLE" ]; then
  # CAPTURED, THEN PRINTED, so the gate's own summary can be read below. In a condition,
  # so a red cannot trip `set -e`.
  if _pm_out="$( ( cd "$PM_TREE" && "${POSTMERGE_CMD[@]}" ) 2>&1 )"; then _pm_rc=0; else _pm_rc=$?; fi
  printf '%s\n' "$_pm_out"
  # The exit status decides first: the kit's verify.sh exits 3 when a gate could not run. For a
  # status of 1 (another runner), the LAST `gates declared: … · failed: <n> · could not run: <m>`
  # line is read; with none, 1 is FAIL. Limit: such a runner echoing a sub-runner's
  # `failed: 0 · could not run: <m>` before its own red reads as UNRUNNABLE — never as PASS.
  _pm_sum="$(printf '%s\n' "$_pm_out" | grep '^gates declared:' | tail -n 1 || true)"
  _pm_failed="$(printf '%s' "$_pm_sum" | sed -n 's/.*failed: \([0-9][0-9]*\).*/\1/p')"
  _pm_cnr="$(printf '%s' "$_pm_sum" | sed -n 's/.*could not run: \([0-9][0-9]*\).*/\1/p')"
  if [ "$_pm_rc" -eq 2 ]; then
    PM_UNRUNNABLE="the gate at ${PM_READ:-?} in ${PM_TREE} refused to run (exit 2: an empty or malformed table, an unknown argument, or --quick over a table whose every gate is class full): nothing was measured"
  elif [ "$_pm_rc" -eq 3 ]; then
    PM_UNRUNNABLE="the gate ran at ${PM_READ:-?} in ${PM_TREE} and exited 3: nothing failed, and ${_pm_cnr:-at least one} gate(s) could not run"
  elif [ "$_pm_rc" -eq 1 ] && [ "${_pm_failed:-x}" = "0" ] && [ "${_pm_cnr:-0}" -gt 0 ] 2>/dev/null; then
    PM_UNRUNNABLE="the gate ran at ${PM_READ:-?} in ${PM_TREE} and its summary counts ${_pm_cnr} gate(s) that could not run and none that failed"
  fi
fi
if [ -n "$PM_UNRUNNABLE" ]; then
  # NEITHER WORD OF THE PAIR. A FAIL asserts the trunk is red, and nothing measured it;
  # a PASS is the lie this block was rewritten to stop telling.
  echo "  post-merge verify --quick: COULD NOT RUN — ${PM_UNRUNNABLE}." >&2
  echo "  NOTHING about ${DEFAULT_BRANCH} was measured. This is not a PASS and not a FAIL: run the gate on" >&2
  echo "  ${DEFAULT_BRANCH}${KWT_LANDED_SHA:+ at ${KWT_LANDED_SHA}} in a prepared checkout before calling the landing checked." >&2
  [ -z "$_pm_prep_rc" ] || kit_prep_rc_hint "$_pm_prep_rc" >&2
  echo "POST_MERGE_GATE: UNRUNNABLE"
elif [ "$_pm_rc" -eq 0 ]; then
  # The clearing line names the ref and the sha read, as the FAIL line does
  # (process/contracts/landing-gate.md § 4). POST_MERGE_GATE: lines are a machine contract: one fixed
  # prefix, one bare word, nothing appended.
  if [ "$ALLOW_STUB" = "true" ] && [ -n "${FINISH_PR_VERIFY_CMD:-}" ]; then
    echo "  post-merge verify --quick: STUB — a test-only command ran in the gate's place; nothing was measured"
    echo "POST_MERGE_GATE: STUB"
  else
    echo "  post-merge verify --quick: PASS on ${DEFAULT_BRANCH} at ${PM_READ:-?} (post-merge, in ${PM_TREE} — ${PM_HOW})"
    # The machine-greppable line, always on stdout; this outcome never moves the exit code.
    echo "POST_MERGE_GATE: PASS"
  fi
else
  echo "  post-merge verify --quick: FAIL on ${DEFAULT_BRANCH} at ${PM_READ:-?} (in ${PM_TREE} — ${PM_HOW}) — ${DEFAULT_BRANCH} may be red; do not park it: a Dev repairs it on a fix branch, and QA lands that." >&2
  if [ -n "$PM_FRESH_DIR" ] && [ -z "$_pm_sum" ]; then
    echo "  That reading was taken in a FRESH worktree ${_pm_without}, and the gate's" >&2
    echo "  output carried no summary that could separate a failure from a gate that could not run: re-run" >&2
    echo "  it on ${DEFAULT_BRANCH} at ${PM_READ:-?} in a prepared checkout before acting on it." >&2
  elif [ -n "$PM_FRESH_DIR" ]; then
    echo "  That reading was taken in a FRESH worktree ${_pm_without}. The gate counted" >&2
    echo "  ${_pm_failed:-?} failure(s), not gates that could not run — but a check that needs a dependency can FAIL" >&2
    echo "  rather than refuse, so confirm on ${DEFAULT_BRANCH} at ${PM_READ:-?} in a prepared checkout." >&2
  else
    # IN PLACE means no POST_MERGE_PREP is declared, so the reading used what the gate checkout has installed: a landing that
    # changed what must be installed (a lockfile) can read FAIL here on a green trunk. The prep never runs in place (it prepares
    # fresh trees only), so the route is the declaration, which sends the next landing's reading to a fresh worktree it prepares.
    echo "  That reading was taken in place, with the gate checkout's own installed dependencies: if this landing changed what" >&2
    echo "  must be installed (a lockfile, a manifest), they may be stale and the FAIL theirs, not ${DEFAULT_BRANCH}'s. Declaring" >&2
    echo "  POST_MERGE_PREP (an install step) in scripts/config.sh on ${DEFAULT_BRANCH} sends the next landing's reading to a fresh" >&2
    echo "  worktree it prepares. From a checkout of ${DEFAULT_BRANCH}, set it there and land that one file (the operator's act: file it through ./scripts/ask.sh and carry on):
    ./scripts/register-commit.sh --role ${ROLE} --message \"declare POST_MERGE_PREP\" scripts/config.sh" >&2
  fi
  [ -z "$PM_FRESH_DIR" ] || kit_prep_hint "$ROLE" "$DEFAULT_BRANCH" "the next landing prepares that tree" >&2
  echo "POST_MERGE_GATE: FAIL"
fi
# The fresh tree is removed, and a failure to remove it is SAID. Every command is guarded: this
# runs after the landing, where `set -e` must not abort.
if [ -n "$PM_FRESH_DIR" ]; then
  chmod -R u+w "$PM_FRESH_DIR" 2>/dev/null || true
  if [ -n "$PM_TREE" ]; then git -C "$MAIN_ROOT" worktree remove --force "$PM_TREE" >/dev/null 2>&1 || true; fi
  rm -rf "$PM_FRESH_DIR" 2>/dev/null || true
  git -C "$MAIN_ROOT" worktree prune >/dev/null 2>&1 || true
  if [ -e "$PM_FRESH_DIR" ]; then
    {
      echo "WARNING: the fresh post-merge worktree could NOT be removed and is still on disk:"
      echo "           ${PM_FRESH_DIR}"
      # kit-route: chmod -R u+w '${PM_FRESH_DIR}' && rm -rf '${PM_FRESH_DIR}' => the operator's act, named so in this statement
      echo "         It is a throwaway reading of ${DEFAULT_BRANCH}, not a working checkout. Removing it is the operator's act: file it through ./scripts/ask.sh and carry on:
           chmod -R u+w '${PM_FRESH_DIR}' && rm -rf '${PM_FRESH_DIR}'"
    } >&2
  fi
fi

# ── THE EXIT. Last statement in the file; every post-landing step above is guarded, so this is
#    what an automation reads.
if [ "${LANDED_INCOMPLETE:-0}" -ne 0 ]; then
  echo "EXIT: 3 (landed, not finished — do NOT re-run this script; run the recovery above)" >&2
  exit 3   # exit-class: internal
fi
exit 0
