#!/usr/bin/env bash
# KIT-CLASS: KIT — the kit upgrade, run from the NEW kit against an adopted tree. See process/EXTRACTION.md.
# Take a newer kit into a project that runs an older one, without overwriting what the project
# changed. Contract: process/contracts/kit-upgrade.md.
#
# Run the NEW release's copy, from outside the tree it upgrades:
#   unzip -q project-kit-v<X.Y.Z>.zip -d <scratch>
#   <scratch>/scripts/kit-upgrade.sh --into <your project>
#   ...work through process/UPGRADE-CHECKLIST.md, marking each item "- [x]" ("- [k]": a merge file kept as it is)...
#   <your project>/scripts/kit-upgrade.sh --finish --into <your project>
#
# To see what the first run would do, run it with --dry-run: it classifies every path as the first run does,
# prints the plan and writes nothing in the project (no file, no staging, no checklist, no record, no refusal record),
# and refuses what the first run would refuse. process/contracts/kit-upgrade.md § 5 has the guarantee.
#
# The kit this script sits in is the NEW kit. The project's process/KIT-MANIFEST records every kit
# file as its release shipped it, so for each file the new kit ships:
#   the kit did not change it           kept as the project has it, edited or not
#   the project already has the new one nothing
#   the project's copy is as shipped    replaced by the new one
#   new upstream, absent here           added; install-kit.sh never is, and the run says so
#   new copy is day-one scaffolding,    NEVER written: the checklist says so instead (below)
#   the project's copy no longer is
#   a symbolic link, or under one       NEVER written through: staged and a merge item, as below
#   anything else                       NEVER overwritten: the new one is staged under
#                                       .kit-upgrade/files/ and the checklist says merge it
# A STAGED COPY NEVER CARRIES A LIVE NAME: each `.claude` path component is written `_claude`, and
# every staged copy of a file the project may already have ends in `.kit-new`. Under its own
# name a staged skill, agent doc, or AGENTS.md would be loaded by a harness, and a staged
# .gitignore or .gitattributes would govern the staging tree. Each checklist item names its
# staged copy exactly.
# A file the new kit no longer ships is listed, never deleted; where the hashes show the project
# changed it, its item says it is the project's own now. With no sha256 tool (shasum or
# sha256sum), or no process/KIT-MANIFEST in the project, every file the kit changed that differs
# here is a merge item, and the run says why.
#
# THE SCAFFOLDING GUARD: a project past day one no longer carries the sentinel in its copy of a
# scaffolding path, and the new kit's stub there would tell the next agent to start over. Where the
# project's adapter is still CLAUDE.md (a kit before AGENTS.md was the adapter), the checklist item
# is the move `git mv -f CLAUDE.md AGENTS.md`. Where the template such a file was made from changed (TPL_FILES), an item prints the
# command that shows the difference.
#
# The checklist gets one item per Action required entry in each process/KIT-RELEASE-NOTES.md
# (and process/KIT-RELEASE-HISTORY.md, which holds older releases' entries) section newer than the project's process/KIT-VERSION (an X.Y.Z+<tree> version is read as
# process/KIT-RELEASE-NOTES.md § How versions work defines it), plus one per merge, removal or blocked scaffolding path.
# The first run never stamps process/KIT-VERSION. --finish refuses while any item is "- [ ]", or
# while the marked checklist is uncommitted or lacks an item the first run wrote, or while a staged
# copy of the new kit's notes is missing or edited, or while an Action required item that carries a Verify:
# command fails it (below); then it writes the new process/KIT-VERSION and
# process/KIT-MANIFEST, moves the marked checklist to process/upgrades/<from>-to-<to>.md (with -2, -3, ... when the versions are equal and the name is taken; the
# record of what was done, which survives any merge strategy), and removes .kit-upgrade/.
#
# THE ENABLED MODULES (process/MODULES): the files a module placed are judged by the sha256 enable recorded, which the
# manifest above cannot see; process/contracts/module-lifecycle.md § 2 has the rules for a file and
# process/contracts/kit-upgrade.md § 2 what the checklist carries. The checklist is written LAST, after a work order for each
# module's record (.kit-upgrade/module-records/), so a run killed anywhere is finished by running this again.
#
# A PROJECT AN OLDER kit-init.sh STAMPED holds role documents, templates, scripts/config.sh (and, with --roles, role-set scripts) with its
# prefix, trunk and role set written into them. For each such file the pass reverses the stamps (lib/unstamp.sh) and compares the result with the
# project's own old manifest row: equal, and the new kit's copy replaces it (scripts/config.sh becomes the values stub, its values copied;
# the role set moves to process/ROLES); not equal, and the file is untouched and, when the kit changed it, a merge item that says why.
# process/contracts/kit-upgrade.md § 2 has the rule. The library and this block are deleted two releases after the stamping stopped.
#
# THE MODEL LADDER'S MOVE: a project whose .claude/roles/orchestrator.md still holds the ladder's rows (a kit before process/MODELS.md
# kept them there, and day one filled them) gets them written, cells unchanged, into the new kit's process/MODELS.md, its own file from
# then on, and the role doc replaced when the fill was its only edit there, else a merge item that says to delete the rows. MODELS.md
# is written first, so a run killed between the two leaves the rows in both files and a run again finishes the move.
#
# THE OPEN CARDS: the new kit's landing checks (forks:, the QA Verdict table, the Ablation section),
# read from the staged copy of the NEW kit's scripts/lib/ in .kit-upgrade/lib/ and never from the
# project's own, are run over every *.md file in progress/in_progress, dev_complete and blocked
# (the board's own definition of a card, a leading comment above the frontmatter included). A card
# they would refuse gets one checklist item naming the rule; --finish runs them again and refuses
# while any still would. A card whose branch does not resolve (a file with no frontmatter has no
# branch, and reads as `<none>`) cannot be checked: its item says so. A card whose branch does not
# contain the trunk gets an item naming the branch: it carries the scripts the project had before the
# upgrade. The forks: check runs on every such card; the QA Verdict check runs on a card in any of
# the three whose table QA has begun to fill (a verdict cell that is no longer a placeholder),
# and a card with no verdict yet is counted, to be judged at its own landing; the Ablation check
# runs at dev_complete alone. progress/todo is not read, and the summary counts what it skipped.
#
# THE VERIFY: LINES: an Action required entry in the new kit's release notes may carry one
# `Verify: <shell command>` line (process/contracts/kit-upgrade.md § 7). The first run copies it into
# that entry's checklist item and stages the notes and the history beside them as
# .kit-upgrade/KIT-RELEASE-NOTES.md.kit-new and .kit-upgrade/KIT-RELEASE-HISTORY.md.kit-new;
# --finish runs each command, in the project's top level, with bash, and refuses while one exits
# non-zero. The command is read from that staged copy of the NEW kit's notes, never from the
# checklist's text, which whoever marks the item can edit; which items run is read from
# .kit-upgrade/action-items, staged beside them, and a checklist that lost one is refused. --finish derives
# the kit's items again from the staged notes and refuses a list that differs, and a module item needs an entry
# in its staged notes. The staged copies are trusted as committed, not as tamper-proof: --finish refuses one
# edited since it was staged, or one whose sha256 differs from the staged KIT-MANIFEST's row, and the archive
# records each sha256 so a reviewer can compare it with the kit; edits to the notes and the manifest together,
# committed, pass. An item with no Verify: is declared by
# whoever marked it: the archived checklist says so, item by item. An enabled module's own notes are
# staged as .kit-upgrade/module-notes/<name>.kit-new and read the same way.
#
# It never commits: the upgrade is ordinary work, committed through the project's own board.
# Every refusal leaves a progress record (refusal=<rule-id>) in the project's record directory.
# Exit 2: a usage error, as scripts/finish-pr.sh's exit table defines it. Exit 1: any other
# refusal, including a surplus positional argument — it looks like a usage error but is not one.
#
# Options:
#   --into <dir>   the project to upgrade: the top level of a git work tree. Required.
#   --finish       stamp the upgrade once every checklist item is marked.
#   --dry-run      print the first run's plan and write nothing; not with --finish.
#   -h, --help     this text.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# shellcheck source=lib/platform.sh
. "$SCRIPT_DIR/lib/platform.sh"
# shellcheck source=lib/branch-rev.sh
. "$SCRIPT_DIR/lib/branch-rev.sh"
# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"
# shellcheck source=lib/hat-file.sh
. "$SCRIPT_DIR/lib/hat-file.sh"
# shellcheck source=lib/role-set.sh
. "$SCRIPT_DIR/lib/role-set.sh"
# shellcheck source=lib/marker-block.sh
. "$SCRIPT_DIR/lib/marker-block.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted
# (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
kit_platform_check
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

# Greppable defaults: check-board.sh reads UPGRADE_CHECKLIST and STAGE_DIR from these lines.
UPGRADE_CHECKLIST='process/UPGRADE-CHECKLIST.md'
STAGE_DIR='.kit-upgrade'
STAGED_NOTES='KIT-RELEASE-NOTES.md.kit-new'
STAGED_HISTORY='KIT-RELEASE-HISTORY.md.kit-new'
STAGED_MODULE_NOTES='module-notes'   # in the stage: <module>.kit-new, each enabled module's release notes
STAGED_MERGE_SHAS='merge-shas'   # in the stage: the sha256 each merge target had when its item was staged (`-` when it was absent), then the path
STAGED_ITEMS='action-items'   # in the stage: the key of each Action required item the first run wrote to the checklist, one per line

# THE SCAFFOLDING SENTINEL — the exact whole line scripts/check-board.sh arm (g1) matches with
# `grep -qxF` (process/EXTRACTION.md § The marker and graduation). Declared here rather than read
# from check-board.sh: the two scripts ship separately and neither sources the other. Keep them
# byte-identical.
SCAFFOLD_MARK='<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->'
# is_scaffold <file> — does it still carry the sentinel, the exact whole line? A missing file does not.
is_scaffold() { [ -f "$1" ] && grep -qxF "$SCAFFOLD_MARK" "$1" 2>/dev/null; }

INTO=""; FINISH=false; DRY=false
while [ $# -gt 0 ]; do
  case "$1" in
    --into)   need_val "$@"; INTO="$2"; shift 2 ;;
    --finish) FINISH=true; shift ;;
    --dry-run) DRY=true; shift ;;
    -*) kit_refuse 2 unknown-option "Error: unknown option: $1" "Next: run $(basename "$0") --help, then re-run with one of the options it lists." ;;
    *)  kit_refuse 1 unexpected-argument "Error: unexpected argument: $1" "Next: re-run naming the project with --into <dir>." ;;
  esac
done

MODTMP=""; UNDO_DIR=""; UNS_DIR=""; FINISHED_N=0
# scratch_on_exit — remove the run's scratch directories (the modules library's, and --finish's undo copy) when the script
# ends, however it ends: a refusal, or a TERM, HUP or INT. One trap owns both, so registering one never drops the other.
scratch_on_exit() {
  command -v kit_on_exit >/dev/null 2>&1 || { [ -f "$SCRIPT_DIR/lib/exit-trap.sh" ] && . "$SCRIPT_DIR/lib/exit-trap.sh"; } || return 0   # return-class: internal
  kit_on_exit '! command -v _kit_mod_unlock >/dev/null 2>&1 || _kit_mod_unlock; rm -rf "${MODTMP:-}" "${UNDO_DIR:-}" "${UNS_DIR:-}" "${LM_DIR:-}" "${PKD:-}" "${DRY_REC:-}"'
}
# A dry run writes nothing in the project, so a refusal's progress record goes to a scratch directory removed at the end.
DRY_REC=""
if [ "$DRY" = true ]; then
  DRY_REC="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-dry.XXXXXX")" || DRY_REC=""
  [ -z "$DRY_REC" ] || { KIT_PROGRESS_DIR="$DRY_REC"; export KIT_PROGRESS_DIR; }
fi
[ -z "$DRY_REC" ] || scratch_on_exit

[ "$DRY" = false ] || [ "$FINISH" = false ] || kit_refuse 2 upgrade-dry-run-finish \
  "Error: --dry-run previews the first run; --finish has no preview." \
  "Next: run it without --finish to see the plan, or without --dry-run to finish."

[ -n "$INTO" ] || kit_refuse 2 upgrade-no-target \
  "Error: no --into <dir>: name the project to upgrade." \
  "Next: run the NEW kit's copy against the project: <scratch>/scripts/kit-upgrade.sh --into <your project>"

# ── THE TARGET: the top level of a git work tree. ─────────────────────────────
TGT="$(cd "$INTO" 2>/dev/null && pwd -P)" || TGT=""
TOP=""
[ -n "$TGT" ] && TOP="$(cd "$TGT" && git rev-parse --show-toplevel 2>/dev/null)" && TOP="$(cd "$TOP" && pwd -P)"
if [ -z "$TGT" ] || [ -z "$TOP" ] || [ "$TOP" != "$TGT" ]; then
  kit_refuse 1 upgrade-target-not-a-repo \
    "Error: --into $INTO is not the top level of a git work tree${TOP:+ (its top level is $TOP)}." \
    "Next: re-run with --into naming the project's root (the top level of its git work tree): the upgrade writes paths relative to it."
fi
# Records land with the project's own, wherever this was run from.
if [ -z "${KIT_PROGRESS_DIR:-}" ] && command -v kit_progress_dir >/dev/null 2>&1; then
  KIT_PROGRESS_DIR="$(cd "$TGT" && kit_progress_dir)"; export KIT_PROGRESS_DIR
fi

CL="$TGT/$UPGRADE_CHECKLIST"
ST="$TGT/$STAGE_DIR"
# The record --finish makes whole before its last writes (the archive, process/KIT-MANIFEST, process/KIT-VERSION), so a
# --finish killed among them is finished by running it again: the archive's name and text and the two stamp files, in
# the git directory beside the module lock, where no commit sees it and no dirty check reads it.
FR="$(cd "$TGT" && fr_gd="$(git rev-parse --git-dir 2>/dev/null)" && cd "$fr_gd" && pwd -P)" && FR="$FR/kit-upgrade-finish" || FR=""

# ver_ok <v> — X.Y.Z, or X.Y.Z+<tree> (process/KIT-RELEASE-NOTES.md § How versions work).
ver_ok() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+(\+[0-9a-f]+)?$ ]]; }
ver_base() { printf '%s' "${1%%+*}"; }
ver_is_build() { case "$1" in *+*) return 0 ;; *) return 1 ;; esac; }
# ver_cmp <a> <b> — of two bare X.Y.Z: prints -1, 0 or 1.
ver_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= 3; i++) { if (x[i] + 0 < y[i] + 0) { print -1; exit } if (x[i] + 0 > y[i] + 0) { print 1; exit } }
    print 0 }'
}
read_version() {  # <file> — its one line, or nothing
  [ -f "$1" ] && sed -n '1{s/[[:space:]]*$//;p;}' "$1"
}


# mod_lib_load — source the modules library when the project records enabled modules (process/MODULES) and point it at the
# project. Status 1 when the project has none. The library comes from the copy of the kit this script sits in; a copy that
# lacks it is refused by the caller that needs it, before it writes.
mod_lib_load() {
  [ -f "$TGT/process/MODULES" ] || return 1   # return-class: predicate
  if [ -z "$MODTMP" ]; then
    [ -f "$SCRIPT_DIR/lib/modules.sh" ] && [ -f "$SCRIPT_DIR/lib/exit-trap.sh" ] || return 2   # return-class: predicate
    # shellcheck source=lib/exit-trap.sh
    . "$SCRIPT_DIR/lib/exit-trap.sh"
    # shellcheck source=lib/modules.sh
    . "$SCRIPT_DIR/lib/modules.sh"
    MODTMP="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-modules.XXXXXX")" || { MODTMP=""; return 3; }   # return-class: predicate
    scratch_on_exit
    KIT_MOD_ROOT="$TGT"; KIT_MOD_SRC="${SRC:-$TGT}"; KIT_MOD_TMP="$MODTMP"; KIT_MOD_FAIL_RETURNS=1
    # A module the new kit ships inside a pack is read where it lies: unpacked into scratch, beside the loose ones.
    if [ -n "${SRC:-}" ] && [ -n "${PK_DIR:-}" ] && [ -d "$SRC/$PK_DIR" ] && [ -f "$SCRIPT_DIR/lib/pack-overlay.sh" ]; then
      # shellcheck source=lib/pack-overlay.sh
      . "$SCRIPT_DIR/lib/pack-overlay.sh"
      kit_mod_src_overlay "$SRC" "$MODTMP/src" && KIT_MOD_SRC="$MODTMP/src" \
        || kit_refuse 1 upgrade-source-not-a-kit "Error: could not write the overlay of the new kit's modules to $MODTMP/src." "Next: check that the temp directory (TMPDIR) is writable, then run this again."
    fi
  fi
  return 0
}
# mod_lib_need — mod_lib_load, refusing (before anything is written) when the library cannot be had. Status 1: no modules.
mod_lib_need() {
  local rc=0
  mod_lib_load || rc=$?
  case "$rc" in
    0) return 0 ;;
    1) return 1 ;;   # return-class: predicate
    2) kit_refuse 1 upgrade-source-not-a-kit \
         "Error: $TGT records enabled modules (process/MODULES) and this kit has no scripts/lib/modules.sh to read them with." \
         "Next: unzip the release again from the original zip and run its copy; if the fresh copy refuses the same way, stop and hand off." ;;
    *) kit_refuse 1 upgrade-write-failed "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then run this again." ;;
  esac
}
# verify_say <command> — the checklist's words for an item's Verify: command. A short one is shown as it is; a long one (a program of
# a few hundred characters) is named by its length and where to read it, because the checklist is read by a person, and --finish reads the
# full command from the staged notes either way (the checklist's own text is never what runs).
VERIFY_SHOWN_MAX=100
verify_say() {
  if [ "${#1}" -le "$VERIFY_SHOWN_MAX" ]; then printf 'Verify: %s' "$1"
  else printf 'Verify: a command of %s characters, in the notes entry this item names; --finish runs it' "${#1}"; fi
}
# mod_lock — take the module lock (lib/modules.sh), the one lock module.sh enable and disable hold, before this run reads the module record
# and holds it to its end, so an upgrade and an enable or a disable cannot interleave on the record's side file and undo each other, nor an
# enable begin between this run's reading and its writing. A project that records no module is locked too (a first enable must not race an
# upgrade), with the library from this copy of the kit. A busy lock is refused (module-busy) with nothing written. Taken once; a dry run
# never calls it; the exit trap (scratch_on_exit) releases it.
mod_lock() {
  [ -z "${KIT_MOD_LOCK:-}" ] || return 0
  if ! mod_lib_need; then
    [ -f "$SCRIPT_DIR/lib/modules.sh" ] && [ -f "$SCRIPT_DIR/lib/exit-trap.sh" ] || return 0
    if ! command -v _kit_mod_lock >/dev/null 2>&1; then
      # shellcheck source=lib/exit-trap.sh
      . "$SCRIPT_DIR/lib/exit-trap.sh" || return 0
      # shellcheck source=lib/modules.sh
      . "$SCRIPT_DIR/lib/modules.sh" || return 0
    fi
    command -v _kit_mod_lock >/dev/null 2>&1 || return 0
    KIT_MOD_ROOT="$TGT"; scratch_on_exit
  fi
  _kit_mod_lock
}
# finish_module_records — carry out the module work orders a run left in the staging directory (module-records/), for a run
# killed after its checklist was written and before the records were. Prints what it did (nothing, with `quiet`).
finish_module_records() {
  local mn n=0
  FINISHED_N=0
  [ -d "$ST/module-records" ] || return 0
  mod_lib_need || return 0
  mod_lock
  for f in "$ST"/module-records/*.rows; do
    [ -f "$f" ] || continue
    mn="$(basename "$f" .rows)"
    kit_mod_upgrade_finish_record "$mn" "$ST/module-records" || kit_refuse 1 upgrade-write-failed \
      "Error: could not write process/MODULES to finish the record of module $mn; the checklist and the kit files are already written." \
      "Next: fix the write failure (permissions, free space under process/), then run this again: it carries the record out and changes nothing else."
    n=$((n + 1))
  done
  rmdir "$ST/module-records" 2>/dev/null || true
  FINISHED_N="$n"
  [ "$n" -eq 0 ] || [ "${1:-}" = quiet ] || echo "kit-upgrade: finished the record of $n module(s) an earlier run was killed before it wrote."
  return 0
}

# ── THE NEW KIT'S LANDING CHECKS over the project's open cards ─────────────────
# lc_run fills LC_REFUSED ("<id>|<column>|<rule ids>|<first message line>"), LC_UNCHECKED
# ("<id>|<column>|<why>"), LC_DIDNOT (a check's own "did not run" lines) and LC_NOTE (why no card
# could be checked at all), LC_NO_VERDICT (cards whose QA Verdict was not judged: no verdict cell is
# filled yet), LC_NOT_DEVCOMPLETE (cards outside dev_complete, whose Ablation is not judged),
# LC_BEHIND ("<id>|<column>|<branch>": a branch that does not contain the trunk) and LC_TODO
# (todo/ cards, which are never read: no branch, so no check has anything to read).
# A slice in progress/subtasks/<parent>/{in_progress,blocked}/ is read for the template-placeholder check only, under the column subtasks/<parent>/<column>.
# The checks run in a subshell with the progress writer replaced, so a probe refuses without
# leaving a record; the rule id is what kit_refuse hands that writer.
LC_REFUSED=(); LC_UNCHECKED=(); LC_DIDNOT=(); LC_NOTE=""; LC_NO_VERDICT=0; LC_NOT_DEVCOMPLETE=0; LC_BEHIND=(); LC_TODO=0; LC_CARDS=0
lc_trunk() {
  local r rem="${KWT_REMOTE:-origin}"   # the remote every kit script reads: .env.example's one name for it
  for r in "$(git -C "$TGT" symbolic-ref -q "refs/remotes/$rem/HEAD" 2>/dev/null)" \
           "refs/remotes/$rem/main" "refs/remotes/$rem/master" refs/heads/main refs/heads/master; do
    [ -n "$r" ] && git -C "$TGT" rev-parse --verify -q "$r^{commit}" >/dev/null 2>&1 && { printf '%s' "$r"; return 0; }
  done
  return 1
}
# lc_probe <check function and its arguments…> — sets LC_RULE and LC_MSG; prints the check's own stdout.
lc_probe() {
  local rc
  : > "$LC_TMP/rule"
  ( . "$LC_DIR/refuse.sh"; . "$LC_DIR/decision-register.sh"; . "$LC_DIR/qa-gate.sh" || exit 70   # exit-class: internal
    # the static mutant check (lib/mutants.sh): read when the new kit ships it; it runs nothing, and the probe must never execute a project's MUTANT_CMD
    [ ! -r "$LC_DIR/glob-array.sh" ] || [ ! -r "$LC_DIR/mutants.sh" ] || { . "$LC_DIR/glob-array.sh"; . "$LC_DIR/mutants.sh"; } || exit 70   # exit-class: internal
    kit_progress() { printf '%s' "$4" > "$LC_TMP/rule"; }
    "$@" ) >"$LC_TMP/out" 2>"$LC_TMP/err"
  rc=$?
  LC_RULE=""; LC_MSG=""
  if [ "$rc" -ne 0 ]; then
    LC_RULE="$(sed 's/^refusal=//' "$LC_TMP/rule")"; [ -n "$LC_RULE" ] || LC_RULE="landing-check-failed"
    # A first line that ends in a colon introduces the indented lines under it: the first three go with it, on the one line an item has.
    LC_MSG="$(awk 'NR == 1 { if (!sub(/^Error: /, "")) exit; m = $0; if (m !~ /:$/) exit; next }
      /^[[:space:]]+[^[:space:]]/ { sub(/^[[:space:]]+/, ""); if (++n <= 3) m = m (n > 1 ? "; " : " ") $0; next } { exit }
      END { if (n > 3) m = m "; and more"; if (m != "") print m }' "$LC_TMP/err")"; [ -n "$LC_MSG" ] || LC_MSG="the check exited $rc without a message"
  fi
}
# lc_begun <card> — whether QA has begun to fill the card's QA Verdict table, by the new kit's own reader.
# Only the reader's own "not begun" (1) skips the table: a library that would not load judges it, so the
# probe that follows reports the failure instead of every table passing unread.
lc_begun() {
  local rc=0
  ( . "$LC_DIR/refuse.sh"; . "$LC_DIR/decision-register.sh"; . "$LC_DIR/qa-gate.sh" || exit 70   # exit-class: internal
    kit_qa_verdict_begun "$1" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -ne 1 ]
}
lc_run() {
  LC_REFUSED=(); LC_UNCHECKED=(); LC_DIDNOT=(); LC_NOTE=""; LC_NO_VERDICT=0; LC_NOT_DEVCOMPLETE=0; LC_BEHIND=(); LC_TODO=0; LC_CARDS=0
  local cards=() col f id br rev trunk cboard rules msg why line behind
  for f in "$TGT/progress/todo/"*.md; do
    [ -f "$f" ] && LC_TODO=$((LC_TODO + 1))
  done
  for col in in_progress dev_complete blocked; do
    for f in "$TGT/progress/$col/"*.md; do
      [ -f "$f" ] && cards+=("$col|$f")
    done
  done
  # In-flight slices, before the move to dev_complete/ that refuses one still carrying a template's line: that check is all they get here.
  for f in "$TGT/progress/subtasks/"*/in_progress/*.md "$TGT/progress/subtasks/"*/blocked/*.md; do
    [ -f "$f" ] && cards+=("${f#"$TGT/progress/"}|$f")
  done
  LC_CARDS="${#cards[@]}"
  [ "$LC_CARDS" -gt 0 ] || return 0
  LC_TMP="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-checks.XXXXXX")" || { LC_NOTE="could not make a scratch directory"; return 0; }
  LC_DIR="$LC_TMP/lib"; mkdir -p "$LC_DIR"
  for f in "$ST/lib/"*.kit-new; do [ -f "$f" ] && cp "$f" "$LC_DIR/$(basename "${f%.kit-new}")"; done
  if [ ! -f "$LC_DIR/qa-gate.sh" ] || [ ! -f "$LC_DIR/refuse.sh" ] || [ ! -f "$LC_DIR/decision-register.sh" ]; then
    LC_NOTE="$STAGE_DIR/lib/ does not hold the new kit's landing checks"
  elif ! trunk="$(lc_trunk)"; then
    LC_NOTE="no trunk branch (${KWT_REMOTE:-origin}/HEAD, main or master) resolves in $TGT"
  fi
  cboard="$TGT/scripts/check-board.sh"
  for line in ${cards[@]+"${cards[@]}"}; do
    col="${line%%|*}"; f="${line#*|}"
    case "$col" in subtasks/*) col="${col%/*}" ;; esac   # a slice's column names its tree: subtasks/<parent>/<column>
    id="$(kit_card_field "$f" id)"; [ -n "$id" ] || id="$(basename "$f" .md)"
    if [ -n "$LC_NOTE" ]; then LC_UNCHECKED+=("$id|$col|$LC_NOTE"); continue; fi
    # A card that still carries a line of the trunk's card templates is refused by the new kit at its move to dev_complete/ and at its landing: said here, before either, and for a card
    # with no branch too (the check reads the card and the trunk's templates, never a branch).
    rules=""; msg=""
    lc_probe kit_card_placeholder_check "$f" "$id" "$TGT" "$trunk"
    [ -z "$LC_RULE" ] || { rules="$LC_RULE"; msg="$LC_MSG"; }
    case "$col" in subtasks/*) [ -z "$rules" ] || LC_REFUSED+=("$id|$col|$rules|$msg"); continue ;; esac
    br="$(kit_card_field "$f" branch)"
    if ! rev="$(kit_card_branch_rev "$TGT" "$br")"; then
      if case "$br" in ''|n/a|null) true ;; *) false ;; esac; then LC_UNCHECKED+=("$id|$col|its card names no branch")   # nothing to read: the item says so, and what to do is nothing
      else LC_UNCHECKED+=("$id|$col|its branch: $br resolves to no branch here, and the checks read the code at the branch tip"); fi
      [ -z "$rules" ] || LC_REFUSED+=("$id|$col|$rules|$msg")
      continue
    fi
    # A branch that does not contain the trunk carries the scripts and hooks the project had before the upgrade.
    behind=0; git -C "$TGT" merge-base --is-ancestor "$trunk" "$rev" 2>/dev/null || behind=$?
    [ "$behind" -ne 1 ] || LC_BEHIND+=("$id|$col|$br")
    lc_probe kit_forks_check "$f" "$id" "$TGT" "$trunk" "$rev" "$cboard"
    [ -z "$LC_RULE" ] || { rules="${rules:+$rules, }$LC_RULE"; msg="${msg:-$LC_MSG}"; }
    while IFS= read -r why; do [ -z "$why" ] || LC_DIDNOT+=("$id: $why"); done < <(grep 'did not run' "$LC_TMP/out")
    if lc_begun "$f"; then
      lc_probe kit_qa_verdict_check "$f" "$id" "$TGT" "$rev" "$trunk"
      [ -z "$LC_RULE" ] || { rules="${rules:+$rules, }$LC_RULE"; msg="${msg:-$LC_MSG}"; }
    else
      LC_NO_VERDICT=$((LC_NO_VERDICT + 1))
    fi
    # QA's mutant files for this card, read for their format at the trunk; nothing is run (a card with none is a no-op)
    if [ -r "$LC_DIR/mutants.sh" ]; then
      lc_probe kit_mutant_static "$f" "$id" "$TGT" "$trunk"
      [ -z "$LC_RULE" ] || { rules="${rules:+$rules, }$LC_RULE"; msg="${msg:-$LC_MSG}"; }
      while IFS= read -r why; do [ -z "$why" ] || LC_DIDNOT+=("$id: $why"); done < <(grep 'did not run' "$LC_TMP/out")
    fi
    if [ "$col" = dev_complete ]; then
      lc_probe kit_ablation_check "$f" "$id" "$TGT" "$trunk" "$rev"
      [ -z "$LC_RULE" ] || { rules="${rules:+$rules, }$LC_RULE"; msg="${msg:-$LC_MSG}"; }
      while IFS= read -r why; do [ -z "$why" ] || LC_DIDNOT+=("$id: $why"); done < <(grep 'did not run' "$LC_TMP/out")
    else
      LC_NOT_DEVCOMPLETE=$((LC_NOT_DEVCOMPLETE + 1))
    fi
    [ -z "$rules" ] || LC_REFUSED+=("$id|$col|$rules|$msg")
  done
  rm -rf "$LC_TMP"
}
# lc_report — what the run could not check, said on stdout.
lc_report() {
  local l
  for l in ${LC_DIDNOT[@]+"${LC_DIDNOT[@]}"}; do echo "  not run: $l"; done
  [ "$LC_NO_VERDICT" -eq 0 ] || echo "  $LC_NO_VERDICT open card(s) carry no verdict yet; each is judged at its own landing."
  [ "$LC_NOT_DEVCOMPLETE" -eq 0 ] || echo "  $LC_NOT_DEVCOMPLETE open card(s) outside dev_complete were not checked for the Ablation, which is owed at dev_complete."
}

# notes_items <release notes> [<release history>] — the ONE reader of the Action required entries, one row per entry:
# <section> TAB <n> TAB <title> TAB <the file it was read from, as the zip writes it:
# process/<name>> TAB <its Verify: command, or empty>. The Verify: line is an indented line of the entry that
# starts `Verify:`; the first one wins.
notes_items() {
  awk '
    FNR == 1 { flush(); sec = ""; inact = 0; n = 0; src = FILENAME; sub(/^.*\//, "", src); sub(/\.kit-new$/, "", src); src = "process/" src }
    function flush() { if (pend) printf "%s\t%d\t%s\t%s\t%s\n", psec, pn, pt, psrc, pv; pend = 0 }
    /^## / { flush(); sec = ""; if ($0 ~ /^## \[/) { sec = $0; sub(/^## \[/, "", sec); sub(/\].*$/, "", sec) }
             inact = 0; n = 0; next }
    /^###+ Action required/ { flush(); inact = (sec != ""); next }
    /^##/ { flush(); inact = 0; next }
    inact && /^- / { flush(); n++; t = substr($0, 3)
      if (substr(t, 1, 2) == "**") { t = substr(t, 3); i = index(t, "**"); if (i) t = substr(t, 1, i - 1); else t = t "..." }
      if (length(t) > 110) t = substr(t, 1, 107) "..."
      pend = 1; psec = sec; psrc = src; pn = n; pt = t; pv = ""; next }
    inact && pend && pv == "" && /^[[:space:]]+Verify:[[:space:]]/ {
      v = $0; sub(/^[[:space:]]+Verify:[[:space:]]+/, "", v); sub(/[[:space:]]+$/, "", v); gsub(/\t/, " ", v); pv = v; next }
    END { flush() }
  ' "$@" 2>/dev/null
}
# notes_deletes <release notes> [<release history>] — one row per Action required entry that carries a `Delete: <path> …`
# line (indented under the bullet, like Verify:; the first one wins): <section> TAB <n> TAB <the paths, separated by
# spaces>. A separate reader, with notes_items' own entry numbering, so notes_items' rows keep the shape the release gate
# reads (its Verify: command is the last field there).
notes_deletes() {
  awk '
    FNR == 1 { sec = ""; inact = 0; n = 0; got = 0 }
    /^## / { sec = ""; if ($0 ~ /^## \[/) { sec = $0; sub(/^## \[/, "", sec); sub(/\].*$/, "", sec) }
             inact = 0; n = 0; next }
    /^###+ Action required/ { inact = (sec != ""); next }
    /^##/ { inact = 0; next }
    inact && /^- / { n++; got = 0; next }
    inact && !got && /^[[:space:]]+Delete:[[:space:]]/ {
      d = $0; sub(/^[[:space:]]+Delete:[[:space:]]+/, "", d); sub(/[[:space:]]+$/, "", d); gsub(/\t/, " ", d)
      if (d != "") { printf "%s\t%d\t%s\n", sec, n, d; got = 1 }; next }
  ' "$@" 2>/dev/null
}

# vf_run — runs the Verify: command of every Action required item the first run staged (STAGED_ITEMS), read from the
# staged copy of the new kit's notes. Fills VF_FAILED (three printable lines per failure; VF_NFAIL counts them), VF_PASSED, VF_NONE and VF_SKIPPED
# ("[<section>] item <n>: <title>"; a module's item is led by "module <name> ").
# A module item whose module is not enabled now is skipped: it was written while the module was.
VF_FAILED=(); VF_NFAIL=0; VF_PASSED=(); VF_NONE=(); VF_SKIPPED=()
# mod_enabled_now <name> — status 0 when process/MODULES records the module as enabled now.
mod_enabled_now() { mod_lib_need && kit_mod_is_enabled "$1"; }
vf_run() {
  local rows="" mrows line mn sec n row title cmd out rc lbl
  VF_FAILED=(); VF_NFAIL=0; VF_PASSED=(); VF_NONE=(); VF_SKIPPED=()
  if [ -f "$ST/$STAGED_HISTORY" ]; then rows="$(notes_items "$ST/$STAGED_NOTES" "$ST/$STAGED_HISTORY")"
  else rows="$(notes_items "$ST/$STAGED_NOTES")"; fi
  # A key of a module's own release notes reads "module <name>, Action required, …"; its rows come from the
  # module's staged notes through the same reader.
  while IFS= read -r line; do
    sec="$(printf '%s' "$line" | sed -n 's/^\(module [^,]*, \)\{0,1\}Action required, \[\([^]]*\)\] item \([0-9][0-9]*\)$/\2/p')"
    n="$(printf '%s' "$line" | sed -n 's/^\(module [^,]*, \)\{0,1\}Action required, \[\([^]]*\)\] item \([0-9][0-9]*\)$/\3/p')"
    [ -n "$sec" ] && [ -n "$n" ] || continue
    mn="$(printf '%s' "$line" | sed -n 's/^module \([^,]*\), Action required, \[.*$/\1/p')"
    lbl=""; mrows="$rows"
    if [ -n "$mn" ]; then
      lbl="module $mn "; mrows=""
      [ ! -f "$ST/$STAGED_MODULE_NOTES/$mn.kit-new" ] || mrows="$(notes_items "$ST/$STAGED_MODULE_NOTES/$mn.kit-new")"
    fi
    row="$(printf '%s\n' "$mrows" | awk -F'\t' -v s="$sec" -v n="$n" '$1 == s && $2 == n { print; exit }')"
    title="$(printf '%s' "$row" | cut -f3)"; cmd="$(printf '%s' "$row" | cut -f5)"
    if [ -z "$cmd" ]; then VF_NONE+=("$lbl[$sec] item $n: ${title:-<not in the staged notes>}"); continue; fi
    # The item was written while the module was enabled; one disabled since contributes nothing.
    if [ -n "$mn" ] && ! mod_enabled_now "$mn"; then VF_SKIPPED+=("$lbl[$sec] item $n: $title — module $mn is not enabled now"); continue; fi
    out="$(cd "$TGT" && bash -c "$cmd" </dev/null 2>&1)"; rc=$?
    if [ "$rc" -eq 0 ]; then VF_PASSED+=("$lbl[$sec] item $n: $title — Verify: $cmd"); continue; fi
    VF_NFAIL=$((VF_NFAIL + 1))
    VF_FAILED+=("  $lbl[$sec] item $n: $title" "    Verify: $cmd" "    exit $rc${out:+: $(printf '%s' "$out" | sed -n 1p)}")
  done <<VF_EOF
$(cat "$ST/$STAGED_ITEMS")
VF_EOF
}
# select_core_items <old version> <new version> <notes> [<history>] — the Action required entries of the new kit that an
# upgrade from the old version carries, one row each: <section> TAB <n> TAB <title> TAB <file> TAB <held: 1 or -> TAB <Verify:
# command, or empty>. The first run writes its checklist items from these rows, and --finish derives the same set from the
# staged copies; one function, so the two cannot differ. Every section newer than the tree up to the new kit; Unreleased
# only when the new kit is a build. From a build (X.Y.Z+<tree>), the release after X.Y.Z may already be held, and so may
# Unreleased when both are builds after one release.
select_core_items() {
  local cur_v="$1" new_v="$2" items cur_b new_b next_rel="" sec n t srcf vcmd held
  shift 2
  [ "$cur_v" != "$new_v" ] || return 0
  cur_b="$(ver_base "$cur_v")"; new_b="$(ver_base "$new_v")"
  items="$(notes_items "$@")"
  while IFS="$(printf '\t')" read -r sec _ _ _; do
    [ -n "$sec" ] && [ "$sec" != Unreleased ] || continue
    [ "$(ver_cmp "$sec" "$cur_b")" = 1 ] || continue
    if [ -z "$next_rel" ] || [ "$(ver_cmp "$sec" "$next_rel")" = -1 ]; then next_rel="$sec"; fi
  done <<SCI_EOF
$items
SCI_EOF
  while IFS="$(printf '\t')" read -r sec n t srcf vcmd; do
    [ -n "$sec" ] || continue
    held="-"
    if [ "$sec" = Unreleased ]; then
      ver_is_build "$new_v" || continue
      ver_is_build "$cur_v" && [ "$cur_b" = "$new_b" ] && held=1
    else
      [ "$(ver_cmp "$sec" "$cur_b")" = 1 ] && [ "$(ver_cmp "$sec" "$new_b")" != 1 ] || continue
      ver_is_build "$cur_v" && [ "$sec" = "$next_rel" ] && held=1
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$sec" "$n" "$t" "$srcf" "$held" "$vcmd"
  done <<SCI_EOF
$items
SCI_EOF
}
# st_sha <file> — its sha256, or nothing when the machine has no tool.
st_sha() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" 2>/dev/null | awk '{print $1}'
  fi
}
# undo_gone — remove the scratch copy --finish keeps of what the stamp writes.
undo_gone() { [ -z "${UNDO_DIR:-}" ] || rm -rf "$UNDO_DIR"; }
# put <src> <dst> — copy, carrying the executable bit; never through a symbolic link at <dst>. The bytes go to a part file
# beside <dst> and are renamed over it, so a kill leaves the old file or the new one, never part of one, and the rename
# replaces a file, never writes through one; a part file a killed run left is removed first. A <dst> this user cannot
# write is refused, as the copy in place refused it, where the rename alone would replace it.
put() {
  [ ! -L "$2" ] && [ ! -d "$2" ] || return 1
  [ ! -e "$2" ] || [ -w "$2" ] || return 1
  mkdir -p "$(dirname "$2")" && rm -f "$2.kit-up-part" && cp "$1" "$2.kit-up-part" || { rm -f "$2.kit-up-part" 2>/dev/null; return 1; }
  if [ -x "$1" ]; then chmod +x "$2.kit-up-part"; else chmod a-x "$2.kit-up-part"; fi \
    && mv -f "$2.kit-up-part" "$2" || { rm -f "$2.kit-up-part" 2>/dev/null; return 1; }
}
# undo_save — save what the stamp writes before anything is written; a copy that fails refuses here, with nothing changed.
undo_save() {
  local f backed=1
  UNDO_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-undo.XXXXXX" 2>/dev/null)" || UNDO_DIR=""
  scratch_on_exit
  [ -n "$UNDO_DIR" ] || backed=""
  for f in KIT-VERSION KIT-MANIFEST; do
    [ -n "$backed" ] || break
    if [ -e "$TGT/process/$f" ]; then
      cp -p "$TGT/process/$f" "$UNDO_DIR/$f" 2>/dev/null && cmp -s "$TGT/process/$f" "$UNDO_DIR/$f" || backed=""
    else : > "$UNDO_DIR/$f.absent" || backed=""; fi
  done
  [ -n "$backed" ] || { undo_gone; kit_refuse 1 upgrade-write-failed \
    "Error: could not save a copy of process/KIT-VERSION and process/KIT-MANIFEST under ${TMPDIR:-/tmp}, which --finish keeps to put them back if a write fails. Nothing was written." \
    "Next: free space under ${TMPDIR:-/tmp} (or point TMPDIR at a directory with room), then run --finish again."; }
  return 0
}
# fr_ok — status 0 when the record of a --finish's last writes (FR) is there whole: its four files, the version and the
# manifest as they were (old/), the staging as it was (stage/), and an archive name of the shape --finish gives one. It is moved into place whole, so one that is not cannot be a --finish's own.
fr_ok() {
  local n
  [ -n "$FR" ] && [ -d "$FR" ] && [ ! -L "$FR" ] || return 1   # return-class: predicate
  [ -f "$FR/archive-name" ] && [ -f "$FR/archive" ] && [ -f "$FR/KIT-VERSION" ] && [ -f "$FR/KIT-MANIFEST" ] \
    && [ -d "$FR/old" ] && [ -d "$FR/stage" ] || return 1   # return-class: predicate
  n="$(sed -n '1p' "$FR/archive-name")"
  case "$n" in process/upgrades/?*.md) ;; *) return 1 ;; esac   # return-class: predicate
  case "${n#process/upgrades/}" in .*|*/*|*[!A-Za-z0-9.+_-]*) return 1 ;; esac   # return-class: predicate
  return 0
}
# fr_was_old <name> — status 0 when process/<name> holds what the record says it held before the killed --finish wrote it.
fr_was_old() {
  if [ -e "$FR/old/$1.absent" ]; then [ ! -e "$TGT/process/$1" ]; else cmp -s "$FR/old/$1" "$TGT/process/$1"; fi
}
# fr_back — undo the last writes a killed --finish made, from its record: the staging's missing files, the version, the
# manifest and the archive are as they were before it, so every check can run again on the tree as it is now. The version
# and the manifest holding what the record holds, before or after, are that run's work; any other change to them is the
# project's, and an archive under the record's name that is not its text is another upgrade's: both are refused, nothing
# written. The record stays until the checks have passed and a new one takes its place, so a kill in here is run again.
fr_back() {
  local f st rel dirty="" bad=""
  ARCHIVE_REL="$(sed -n '1p' "$FR/archive-name")"
  for f in KIT-VERSION KIT-MANIFEST; do
    st="$(cd "$TGT" && git status --porcelain -- "process/$f" 2>/dev/null)"
    [ -z "$st" ] || cmp -s "$FR/$f" "$TGT/process/$f" || fr_was_old "$f" || dirty="$dirty$st
"
  done
  [ -z "$dirty" ] || kit_refuse 1 upgrade-target-dirty \
    "Error: $TGT has uncommitted changes under paths --finish writes, other than what the killed --finish it is finishing was writing:" "$(printf '%s' "$dirty" | sed 's/^/  /')" \
    "Next: commit or stash them first, then run --finish again."
  if [ -e "$TGT/$ARCHIVE_REL" ] || [ -L "$TGT/$ARCHIVE_REL" ]; then
    [ ! -L "$TGT/$ARCHIVE_REL" ] && cmp -s "$FR/archive" "$TGT/$ARCHIVE_REL" || kit_refuse 1 upgrade-archive-exists \
      "Error: $ARCHIVE_REL already exists and is not the record the killed --finish was writing; --finish would overwrite the record of an earlier upgrade." \
      "Next: move or rename it (commit that), then run --finish again."
  fi
  [ -z "$(staging_link)" ] || refuse_staging_link
  while IFS= read -r rel; do
    [ -n "$rel" ] && [ ! -e "$ST/$rel" ] || continue
    put "$FR/stage/$rel" "$ST/$rel" || bad="$STAGE_DIR/$rel"
  done <<FR_STAGE_EOF
$(cd "$FR/stage" && find . -type f | sed 's|^\./||')
FR_STAGE_EOF
  for f in KIT-VERSION KIT-MANIFEST; do
    ! fr_was_old "$f" && cmp -s "$FR/$f" "$TGT/process/$f" || continue
    if [ -e "$FR/old/$f.absent" ]; then rm -f "$TGT/process/$f"; else put "$FR/old/$f" "$TGT/process/$f"; fi || bad="process/$f"
  done
  rm -f "$TGT/$ARCHIVE_REL" 2>/dev/null || bad="$ARCHIVE_REL"
  [ -z "$bad" ] || kit_refuse 1 upgrade-write-failed \
    "Error: an earlier --finish was killed among its last writes, and this run could not put $bad back in $TGT to check the upgrade again." \
    "Next: fix the write permission or free space under $TGT/process/ and $TGT/$STAGE_DIR/, then run --finish again."
}
# fr_tail — the last writes of --finish, from the record it has just made: the archive, then the manifest, then the
# version, each only when it differs, then the staging, the checklist and the record. A failed write puts the tree back
# and removes the record with it.
fr_tail() {
  local arch_new="" f undone
  if [ ! -e "$TGT/$ARCHIVE_REL" ] && [ ! -L "$TGT/$ARCHIVE_REL" ]; then
    { mkdir -p "$TGT/process/upgrades" && put "$FR/archive" "$TGT/$ARCHIVE_REL"; } \
      || { undo_gone; rm -rf "$FR"; kit_refuse 1 upgrade-write-failed "Error: could not write $ARCHIVE_REL in $TGT." "Next: fix the write permission or free space under $TGT/process/upgrades/, then run --finish again."; }
    arch_new=1
  fi
  # The manifest first and the version last: the version is what every reader takes as the kit this project runs, so a
  # kill before it leaves the old version recorded. A failure here has the archive written and the manifest possibly
  # replaced, which the next run would refuse as uncommitted: put the tree back as it was, so that "run --finish again"
  # is the whole recovery.
  if ! { { cmp -s "$FR/KIT-MANIFEST" "$TGT/process/KIT-MANIFEST" || put "$FR/KIT-MANIFEST" "$TGT/process/KIT-MANIFEST"; } \
         && { cmp -s "$FR/KIT-VERSION" "$TGT/process/KIT-VERSION" || put "$FR/KIT-VERSION" "$TGT/process/KIT-VERSION"; }; }; then
    undone=1
    for f in KIT-VERSION KIT-MANIFEST; do
      if [ -e "$UNDO_DIR/$f.absent" ]; then rm -f "$TGT/process/$f" 2>/dev/null || undone=""
      else cmp -s "$UNDO_DIR/$f" "$TGT/process/$f" || cp "$UNDO_DIR/$f" "$TGT/process/$f" 2>/dev/null || undone=""; fi
    done
    [ -z "$arch_new" ] || rm -f "$TGT/$ARCHIVE_REL" 2>/dev/null || undone=""
    if [ -n "$undone" ]; then
      undo_gone; rm -rf "$FR"; kit_refuse 1 upgrade-write-failed "Error: could not write process/KIT-VERSION or process/KIT-MANIFEST in $TGT; they and $ARCHIVE_REL are back as they were." "Next: fix the write permission or free space under $TGT/process/, then run --finish again."
    fi
    undo_gone; rm -rf "$FR"; kit_refuse 1 upgrade-write-failed "Error: could not write process/KIT-VERSION or process/KIT-MANIFEST in $TGT, and could not put them back." "Next: fix the write permission or free space under $TGT/process/, then run: rm -f $(kit_shq "$TGT/$ARCHIVE_REL") && git -C $(kit_shq "$TGT") checkout -- process/KIT-VERSION process/KIT-MANIFEST ; then run --finish again."
  fi
  rm -rf "$UNDO_DIR"
  rm -rf "$ST" && rm -f "$CL" && rm -rf "$FR"
  echo "kit-upgrade: $TGT now records kit $new_v (process/KIT-VERSION, process/KIT-MANIFEST)."
  echo "  The marked checklist is kept as $ARCHIVE_REL; $UPGRADE_CHECKLIST and $STAGE_DIR/ are removed."
  echo "  Nothing is committed: commit this through your own board."
  echo "  If a handoff in dev/handoffs/ describes this upgrade as unfinished, write a newer one pointing at $ARCHIVE_REL."
  exit 0
}
# What a printed commit command cites, on the line before it.
HAT_CITE='  (the commit in it declares its hat: process/MANUAL.md, § Role-attribution commit prefixes)'
# st_hat — the role a printed commit command wears: the pre-role hat PM (process/contracts/role-gate.md § 2a) when the
# target's declared set holds it or cannot be read, else that set's first tag, so the target's commit-msg hook takes it.
st_hat() {
  local s; s="$(kit_role_set "$TGT" 2>/dev/null || true)"
  case "|$s|" in "||"|*"|PM|"*) printf 'PM' ;; *) printf '%s' "${s%%|*}" ;; esac
}
# st_discard_cmd — the one command line that discards a staged upgrade the way the first run can start over from: the
# checklist and everything in .kit-upgrade/, with the deletion committed.
st_discard_cmd() {
  local r t; r="$(st_hat)"; t="$(kit_sq "$TGT")"
  # A checklist already gone, its removal committed, is a pathspec git knows nothing of, and naming it would fail the add.
  if [ ! -e "$CL" ] && ! (cd "$TGT" && git ls-files --error-unmatch -- "$UPGRADE_CHECKLIST") >/dev/null 2>&1; then
    printf "%s\n  rm -rf %s ; git -C %s add -A -- '%s' && %s=%s git -C %s commit -q -m '[%s] Discard the staged kit upgrade' -- '%s'" \
      "$HAT_CITE" "$(kit_sq "$TGT/$STAGE_DIR")" "$t" "$STAGE_DIR" "$KIT_HAT_ENV" "$r" "$t" "$r" "$STAGE_DIR"
    return 0
  fi
  printf "%s\n  rm -f %s && rm -rf %s ; git -C %s add -A -- '%s' '%s' && %s=%s git -C %s commit -q -m '[%s] Discard the staged kit upgrade' -- '%s' '%s'" \
    "$HAT_CITE" "$(kit_sq "$TGT/$UPGRADE_CHECKLIST")" "$(kit_sq "$TGT/$STAGE_DIR")" "$t" "$UPGRADE_CHECKLIST" "$STAGE_DIR" "$KIT_HAT_ENV" "$r" "$t" "$r" "$UPGRADE_CHECKLIST" "$STAGE_DIR"
}
# cl_restore_cmd — a command line putting back a checklist that is gone while its upgrade is still staged: from the index
# or HEAD when only the working tree lost it, else from the commit before the one that removed it, committing that;
# nothing when git never held it.
cl_restore_cmd() {
  local c r t; t="$(kit_sq "$TGT")"
  if (cd "$TGT" && git ls-files --error-unmatch -- "$UPGRADE_CHECKLIST") >/dev/null 2>&1; then
    printf "  git -C %s checkout -- '%s'" "$t" "$UPGRADE_CHECKLIST"; return 0
  fi
  if (cd "$TGT" && git cat-file -e "HEAD:$UPGRADE_CHECKLIST") >/dev/null 2>&1; then
    printf "  git -C %s checkout HEAD -- '%s'" "$t" "$UPGRADE_CHECKLIST"; return 0
  fi
  c="$(cd "$TGT" && git log --diff-filter=D --format=%H -1 -- "$UPGRADE_CHECKLIST" 2>/dev/null)"
  [ -n "$c" ] || return 0
  r="$(st_hat)"
  printf "%s\n  git -C %s checkout '%s^' -- '%s' && %s=%s git -C %s commit -q -m '[%s] Restore the kit upgrade checklist' -- '%s'" \
    "$HAT_CITE" "$t" "$c" "$UPGRADE_CHECKLIST" "$KIT_HAT_ENV" "$r" "$t" "$r" "$UPGRADE_CHECKLIST"
}
# cl_gone_lines — what to do when the checklist is gone and its upgrade is still staged, as printed lines: restore it,
# or discard the staging and start over.
cl_gone_lines() {
  local rc; rc="$(cl_restore_cmd)"
  if [ -n "$rc" ]; then
    printf '%s\n' "put it back (the command restores it from git), then mark its items and run --finish:" "$rc" \
      "or discard the staged upgrade and run the NEW kit's copy again, which stages it afresh:" "$(st_discard_cmd)"
  else
    printf '%s\n' "git never held it, so it cannot be restored: discard the staged upgrade and run the NEW kit's copy again, which stages it afresh:" "$(st_discard_cmd)"
  fi
}
# st_restore_cmd <path under the stage> — a command line restoring a staged file from the commit that added it, and committing
# that; nothing when git knows no such commit.
st_restore_cmd() {
  local rel="$STAGE_DIR/$1" c r t; t="$(kit_sq "$TGT")"
  c="$(cd "$TGT" && git log --diff-filter=A --format=%H -1 -- "$rel" 2>/dev/null)"
  [ -n "$c" ] || return 0
  r="$(st_hat)"
  printf "%s\n  git -C %s checkout %s -- '%s' && %s=%s git -C %s commit -q -m '[%s] Restore the staged %s' -- '%s'" "$HAT_CITE" "$t" "$c" "$rel" "$KIT_HAT_ENV" "$r" "$t" "$r" "$1" "$rel"
}
# st_changed <path under the stage> — status 0 when git holds that file differently from the commit that added it.
st_changed() {
  local c; c="$(cd "$TGT" && git log --diff-filter=A --format=%H -1 -- "$STAGE_DIR/$1" 2>/dev/null)"
  [ -n "$c" ] && ! (cd "$TGT" && git diff --quiet "$c" -- "$STAGE_DIR/$1" 2>/dev/null)
}
# st_edited <message> <path under the stage> — refuse a staged copy that is not what the first run staged.
st_edited() {
  local cmd; cmd="$(st_restore_cmd "$2")"
  if [ -n "$cmd" ]; then
    kit_refuse 1 upgrade-staging-edited "$1" "Next: run this (it restores the file from the commit that added it, and commits that), then run --finish again:" "$cmd" \
      "If --finish refuses the same way, the first run's own commit held the edit: discard the staged upgrade and run the NEW kit's copy again:" "$(st_discard_cmd)"
  fi
  kit_refuse 1 upgrade-staging-edited "$1" "Next: discard the staged upgrade and run the NEW kit's copy again; this is the command:" "$(st_discard_cmd)"
}
# st_check — the staged copies --finish reads are what the first run staged. Every one is present; none read is an
# uncommitted edit of a committed file; each of the new kit's notes hashes to the row the staged KIT-MANIFEST holds for it;
# the core items derived from those notes are the ones the first run listed, and every module item has a row in its module's
# notes; and every listed item is still on the checklist. Fills ST_SHAS ("<sha>  <path>", the kit's own files) and ST_NOTE.
ST_SHAS=(); ST_NOTE=""; ST_SHA_TOOL=""
st_check() {
  local miss="" f d want got mn k dirty hist_row row_sha bad="" old_v new_v derived have extra short rows sec n
  hist_row="$(awk '$2 == "process/KIT-RELEASE-HISTORY.md" { print $1; exit }' "$ST/KIT-MANIFEST")"
  for f in "$STAGED_ITEMS" "$STAGED_NOTES"; do [ -f "$ST/$f" ] || miss="${miss:+$miss, }$STAGE_DIR/$f"; done
  [ -z "$hist_row" ] || [ -f "$ST/$STAGED_HISTORY" ] || miss="${miss:+$miss, }$STAGE_DIR/$STAGED_HISTORY"
  [ -z "$miss" ] || kit_refuse 1 upgrade-staging-missing \
    "Error: $UPGRADE_CHECKLIST exists but $STAGE_DIR/ does not hold what the first run staged: $miss." \
    "Next: run this, which discards the staged upgrade and commits that (the file that records what the first run wrote is kept), then run the NEW kit's copy again; that re-run starts over, and re-lists the files it replaced from what it finds:" \
    "$(st_discard_cmd)"
  dirty="$(cd "$TGT" && git status --porcelain -- "$STAGE_DIR/$STAGED_ITEMS" "$STAGE_DIR/$STAGED_NOTES" "$STAGE_DIR/$STAGED_HISTORY" "$STAGE_DIR/$STAGED_MODULE_NOTES" \
    "$STAGE_DIR/KIT-VERSION" "$STAGE_DIR/KIT-MANIFEST" "$STAGE_DIR/lib" "$STAGE_DIR/$STAGED_MERGE_SHAS" 2>/dev/null | awk 'substr($0, 1, 2) != "??"')"
  [ -z "$dirty" ] || kit_refuse 1 upgrade-staging-edited \
    "Error: files in $STAGE_DIR/ that --finish reads have uncommitted edits:" "$(printf '%s\n' "$dirty" | sed 's/^/  /')" \
    "Next: restore them with git checkout -- <path> for each path above, then run --finish again. If the first run itself is stale, run this and then the NEW kit's copy again:" "$(st_discard_cmd)"
  command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1 && ST_SHA_TOOL=1
  if [ -z "$ST_SHA_TOOL" ]; then
    ST_NOTE="no sha256 tool (shasum or sha256sum) is on this machine, so no staged notes (the kit's, its history, a module's) were compared with the new kit's manifest"
  else
    for f in "$STAGED_NOTES|process/KIT-RELEASE-NOTES.md" "$STAGED_HISTORY|process/KIT-RELEASE-HISTORY.md"; do
      d="${f%%|*}"; want="$(awk -v p="${f#*|}" '$2 == p { print $1; exit }' "$ST/KIT-MANIFEST")"
      [ -f "$ST/$d" ] || continue
      got="$(st_sha "$ST/$d")"; ST_SHAS+=("$got  $STAGE_DIR/$d")
      if [ -z "$want" ]; then ST_NOTE="${ST_NOTE:+$ST_NOTE; }${f#*|} has no row in the new kit's manifest, so $STAGE_DIR/$d was not compared"
      elif [ "$got" != "$want" ]; then
        st_edited "Error: $STAGE_DIR/$d is not the new kit's ${f#*|}: its sha256 is $got, the staged manifest's row says $want; --finish reads each Verify: command from it." "$d"
      fi
    done
    for f in "$ST/$STAGED_MODULE_NOTES/"*.kit-new; do
      [ -f "$f" ] || continue
      mn="$(basename "$f" .kit-new)"; got="$(st_sha "$f")"; ST_SHAS+=("$got  $STAGE_DIR/$STAGED_MODULE_NOTES/$mn.kit-new")
      row_sha="$(awk -v p="modules/$mn/" 'index($2, p) == 1 { print $1 }' "$ST/KIT-MANIFEST")"
      if [ -z "$row_sha" ]; then ST_NOTE="${ST_NOTE:+$ST_NOTE; }the new kit's manifest has no row under modules/$mn/, so module $mn's staged notes were not compared"
      elif ! printf '%s\n' "$row_sha" | grep -Fx -- "$got" >/dev/null; then
        st_edited "Error: $STAGE_DIR/$STAGED_MODULE_NOTES/$mn.kit-new is not a file the new kit's manifest holds for module $mn (its sha256 is $got); --finish reads each Verify: command from it." "$STAGED_MODULE_NOTES/$mn.kit-new"
      fi
    done
  fi
  # The core items are derived again from the staged notes and the version the tree still records (it is stamped last).
  old_v="$(read_version "$TGT/process/KIT-VERSION")"; new_v="$(read_version "$ST/KIT-VERSION")"
  if ver_ok "$old_v" && ver_ok "$new_v"; then
    if [ -f "$ST/$STAGED_HISTORY" ]; then rows="$(select_core_items "$old_v" "$new_v" "$ST/$STAGED_NOTES" "$ST/$STAGED_HISTORY")"
    else rows="$(select_core_items "$old_v" "$new_v" "$ST/$STAGED_NOTES")"; fi
    derived="$(printf '%s\n' "$rows" | awk -F'\t' 'NF >= 2 && $1 != "" { printf "Action required, [%s] item %s\n", $1, $2 }' | LC_ALL=C sort)"
    have="$(awk '!/^module / && NF' "$ST/$STAGED_ITEMS" | LC_ALL=C sort)"
    if [ "$derived" != "$have" ]; then
      extra="$(comm -3 <(printf '%s\n' "$derived") <(printf '%s\n' "$have") | awk '/^\t/ { sub(/^\t/, ""); print "  only in the staged list: " $0; next } { print "  only in the staged notes: " $0 }')"
      st_edited "Error: the Action required items the staged notes give for $old_v to $new_v are not the ones the first run listed in $STAGE_DIR/$STAGED_ITEMS:
$extra" "$STAGED_ITEMS"
    fi
  else
    ST_NOTE="${ST_NOTE:+$ST_NOTE; }a version did not read as X.Y.Z, so the core items were not derived again from the staged notes"
  fi
  # A module item must have a row in its module's staged notes: the first run wrote it from that row.
  while IFS= read -r k; do
    case "$k" in "module "*", Action required, ["*) ;; *) continue ;; esac
    mn="${k#module }"; mn="${mn%%,*}"
    sec="${k#*, Action required, \[}"; sec="${sec%%]*}"; n="${k##* item }"
    rows=""; [ ! -f "$ST/$STAGED_MODULE_NOTES/$mn.kit-new" ] || rows="$(notes_items "$ST/$STAGED_MODULE_NOTES/$mn.kit-new")"
    printf '%s\n' "$rows" | awk -F'\t' -v s="$sec" -v n="$n" '$1 == s && $2 == n { f = 1 } END { exit !f }' \
      || st_edited "Error: $STAGE_DIR/$STAGED_ITEMS lists \"$k\", and the module's staged notes hold no such entry." \
        "$(st_changed "$STAGED_MODULE_NOTES/$mn.kit-new" && printf '%s' "$STAGED_MODULE_NOTES/$mn.kit-new" || printf '%s' "$STAGED_ITEMS")"
  done < "$ST/$STAGED_ITEMS"
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    awk -v k="$k" 'substr($0, 1, 3) == "- [" && index($0, "] " k ":") == 5 { found = 1 } END { exit !found }' "$CL" \
      || bad="${bad:+$bad
}  $k"
  done < "$ST/$STAGED_ITEMS"
  [ -z "$bad" ] || kit_refuse 1 upgrade-checklist-item-missing \
    "Error: $UPGRADE_CHECKLIST no longer holds Action required item(s) the first run wrote to it:" "$bad" \
    "Next: put each line above back as the first run wrote it (git log -p -- $UPGRADE_CHECKLIST shows it), mark it when done, commit, then run --finish again."
}
# staged_rel <path> — where a merge item's new copy goes: disarmed, never under a live name. Defined here, above
# merge_unmerged_check: --finish ends long before the write section.
disarm_path() {
  printf '%s' "$1" | sed 's#^\.claude/#_claude/#; s#/\.claude/#/_claude/#g'
}
staged_rel() {
  printf '%s/files/%s.kit-new' "$STAGE_DIR" "$(disarm_path "$1")"
}
# merge_unmerged_check — a merge item with any mark but a space or k says the merge was done. When the target still holds the bytes it held when
# the item was staged (or is still absent), nothing was merged: the change would be stamped over and never offered again. Refused,
# with the way out each case takes: merge the staged copy, or mark the item `- [k]` (kept as it is, on purpose), which --finish
# lists in the archive. Items for a directory (a deleted add-on's) and a module's blocks carry no recorded sha and are not judged.
KEPT_ITEMS=()
merge_unmerged_check() {
  local l p rec cur bad="" f="$ST/$STAGED_MERGE_SHAS"
  KEPT_ITEMS=()
  while IFS= read -r l; do
    case "$l" in "- [k] merge "*) p="${l#- \[k\] merge }"; KEPT_ITEMS+=("${p%% — *}") ;; esac
  done < "$CL"
  [ -f "$f" ] || return 0
  while IFS= read -r l; do
    case "$l" in "- [ ] merge "*|"- [k] merge "*) continue ;; "- ["?"] merge "*) ;; *) continue ;; esac
    p="${l#- \[?\] merge }"; p="${p%% — *}"
    rec="$(awk -v p="$p" '{ path = $0; sub(/^[^ ]+  /, "", path); if (path == p) { print $1; exit } }' "$f")"
    [ -n "$rec" ] || continue
    if [ -f "$TGT/$p" ] && [ ! -L "$TGT/$p" ]; then cur="$(st_sha "$TGT/$p")"; else cur="-"; fi
    [ "$cur" != "$rec" ] || bad="${bad:+$bad
}  $p (new copy: $(staged_rel "$p"))"
  done < "$CL"
  [ -z "$bad" ] || kit_refuse 1 upgrade-merge-unchanged \
    "Error: merge item(s) in $UPGRADE_CHECKLIST are marked done (any mark but \"- [k]\") and the file still holds what it held when the upgrade was staged, so nothing was merged:" "$bad" \
    "Next: merge the new copy into the file and commit it, or, if you mean to keep your file exactly as it is, change that item's mark to \"- [k]\", then run --finish again. (Stamping now would record the kit's change as taken and never offer it again.)"
}
# vf_record — the archived checklist's closing section: what --finish ran, and what it could not.
vf_record() {
  local l
  printf '\n## Verified at --finish\n\n'
  for l in ${VF_PASSED[@]+"${VF_PASSED[@]}"}; do printf -- '- verified, exit 0: %s\n' "$l"; done
  for l in ${VF_NONE[@]+"${VF_NONE[@]}"}; do printf -- '- declared, unverified (no Verify: line): %s\n' "$l"; done
  for l in ${VF_SKIPPED[@]+"${VF_SKIPPED[@]}"}; do printf -- '- declared, not run: %s\n' "$l"; done
  for l in ${KEPT_ITEMS[@]+"${KEPT_ITEMS[@]}"}; do printf -- '- kept as the project'"'"'s own, on purpose (marked [k]): %s\n' "$l"; done
  printf '\nEvery other item, merge, removal and kept file included, is declared by whoever marked it; --finish verified none of them.\n'
  if [ "${#ST_SHAS[@]}" -gt 0 ]; then
    printf '\nThe staged copies the commands were read from, by sha256 (each equals the new kit'"'"'s own file of that name):\n\n'
    for l in "${ST_SHAS[@]}"; do printf -- '- %s\n' "$l"; done
  fi
  [ -z "$ST_NOTE" ] || printf '\nNot compared: %s.\n' "$ST_NOTE"
}

# staging_link — the staging directory, or the first path inside it, that is a symbolic link; nothing when there is none.
staging_link() {
  local l
  if [ -L "$ST" ]; then printf '%s' "$STAGE_DIR"; return 0; fi
  [ -d "$ST" ] || return 0
  l="$(find "$ST" -type l 2>/dev/null | sed -n 1p)"
  [ -z "$l" ] || printf '%s' "${l#"$TGT"/}"
  return 0
}
refuse_staging_link() {
  kit_refuse 1 upgrade-staging-link \
    "Error: $(staging_link) in $TGT is a symbolic link, and the upgrade writes and reads its staged copies through that path, which would reach wherever the link points. Nothing was written." \
    "Next: remove the link (git -C $(kit_shq "$TGT") rm -f $(kit_shq "$(staging_link)"), if it is tracked, then commit that), then run this again."
}

# ── --finish ──────────────────────────────────────────────────────────────────
if [ "$FINISH" = true ]; then
  # One --finish at a time, held from before the record and the checklist are read: a second one read files the first was
  # writing and removing, and said that they were not written.
  mod_lock
  # A --finish killed among its last writes left its record. Its writes are put back (fr_back), and everything below runs as
  # on any --finish: the tree may have changed since the kill, so a check that passed then says nothing now. Only while the
  # checklist is there: it goes after the stamp's writes, so a record that outlived it is stale, and is dropped (finishing
  # from it would stamp a tree that has since moved on).
  FR_RESUMED=""
  if [ -f "$CL" ] && fr_ok; then
    fr_back
    echo "kit-upgrade: an earlier --finish was killed before its last writes; what it had written is put back, and every check runs again."
    FR_RESUMED=1
  fi
  # A record that is not whole was never moved into place, so no write was made from it; one left with the checklist
  # gone is stale (above).
  [ -z "$FR" ] || rm -rf "$FR.part" 2>/dev/null
  [ -z "$FR" ] || [ -n "$FR_RESUMED" ] || rm -rf "$FR" 2>/dev/null
  # The checklist gone while the staging is still there: the first run says the upgrade is staged, so a plain "nothing
  # to finish, start one" sends the two runs back and forth.
  if [ ! -f "$CL" ] && [ ! -L "$ST" ] && [ -n "$(find "$ST" -mindepth 1 -maxdepth 1 2>/dev/null | sed -n '1p')" ]; then
    _gone="$(cl_gone_lines)"
    kit_refuse 1 upgrade-nothing-to-finish \
      "Error: $UPGRADE_CHECKLIST is gone, and $STAGE_DIR/ still holds the upgrade it listed; --finish reads the checklist, so it cannot finish that upgrade. Nothing was changed." \
      "Next: ${_gone%%$'\n'*}" \
      "${_gone#*$'\n'}"
  fi
  [ -f "$CL" ] || kit_refuse 1 upgrade-nothing-to-finish \
    "Error: no upgrade is in progress in $TGT: $UPGRADE_CHECKLIST is absent." \
    "Next: start one with the NEW kit's copy: <scratch>/scripts/kit-upgrade.sh --into $(kit_shq "$TGT")"
  [ -z "$(staging_link)" ] || refuse_staging_link
  { [ -f "$ST/KIT-VERSION" ] && [ -f "$ST/KIT-MANIFEST" ]; } || kit_refuse 1 upgrade-staging-missing \
    "Error: $UPGRADE_CHECKLIST exists but $STAGE_DIR/ does not hold the new KIT-VERSION and KIT-MANIFEST." \
    "Next: run this, which discards the staged upgrade and commits that (the file that records what the first run wrote is kept), then run the NEW kit's copy again; that re-run starts over:" \
    "$(st_discard_cmd)"
  open_n="$(grep -c '^- \[ \]' "$CL" || true)"
  if [ "${open_n:-0}" -gt 0 ]; then
    kit_refuse 1 upgrade-checklist-unmarked \
      "Error: $open_n checklist item(s) in $UPGRADE_CHECKLIST are unmarked; process/KIT-VERSION is stamped only when none is." \
      "$(grep '^- \[ \]' "$CL" | sed 's/^/  /')" \
      "Next: do each item above and mark it \"- [x]\" once it is done, then run --finish again. An act only a person can do goes on a card first: process/UPGRADE-SEAT.md step 3."
  fi
  # The marks are the upgrade's record: removing an uncommitted checklist would leave history
  # without them.
  [ -z "$(cd "$TGT" && git status --porcelain -- "$UPGRADE_CHECKLIST" 2>/dev/null)" ] || kit_refuse 1 upgrade-checklist-uncommitted \
    "Error: $UPGRADE_CHECKLIST has uncommitted changes; --finish removes it." \
    "Next: commit it as marked first, so the record of what was done survives, then run --finish again."
  st_check
  merge_unmerged_check
  # After fr_back the two may differ from the last commit while they are what they were before the killed run: a project
  # that committed that run's half-made stamp. That is no change of the project's.
  dirty=""
  for f in KIT-VERSION KIT-MANIFEST; do
    st="$(cd "$TGT" && git status --porcelain -- "process/$f" 2>/dev/null)"
    [ -z "$st" ] || { [ -n "$FR_RESUMED" ] && fr_was_old "$f"; } || dirty="${dirty:+$dirty
}$st"
  done
  [ -z "$dirty" ] || kit_refuse 1 upgrade-target-dirty \
    "Error: $TGT has uncommitted changes under paths --finish writes:" "$(printf '%s\n' "$dirty" | sed 's/^/  /')" \
    "Next: commit or stash them first, then run --finish again."
  # The new kit's landing checks, again, over the cards as they are now.
  lc_run
  if [ "${#LC_REFUSED[@]}" -gt 0 ]; then
    refused_lines=()
    for l in "${LC_REFUSED[@]}"; do
      IFS='|' read -r r_id r_col r_rules r_msg <<< "$l"
      refused_lines+=("  $r_id ($r_col): $r_rules — $r_msg")
    done
    kit_refuse 1 upgrade-open-card-refused \
      "Error: ${#LC_REFUSED[@]} open card(s) in $TGT would be refused by the new kit's landing checks; process/KIT-VERSION is stamped only when none would be." \
      "${refused_lines[@]}" \
      "Next: fix each card above (its landing is refused the same way, and a slice's move to dev_complete/), then run --finish again."
  fi
  [ -z "$LC_NOTE" ] || [ "$LC_CARDS" -eq 0 ] || echo "  open cards were not checked: $LC_NOTE"
  lc_report
  vf_run
  if [ "${#VF_FAILED[@]}" -gt 0 ]; then
    kit_refuse 1 upgrade-verify-failed \
      "Error: $VF_NFAIL Action required item(s) marked done fail their Verify: command; process/KIT-VERSION is stamped only when none does." \
      "${VF_FAILED[@]}" \
      "  To run one yourself, start \`bash +H\`, paste it there, and leave with \`exit\`." \
      "Next: do the action each names (the command ran in $TGT), then run --finish again."
  fi
  # What the stamp writes is saved first, before anything is written: a copy that fails refuses here, with nothing changed.
  undo_save
  finish_module_records
  new_v="$(read_version "$ST/KIT-VERSION")"
  old_v="$(read_version "$TGT/process/KIT-VERSION")"
  ARCHIVE_REL="process/upgrades/$(printf '%s-to-%s' "${old_v:-unknown}" "$new_v" | tr -c 'A-Za-z0-9.+_\n-' '_').md"
  # Two upgrades at one kit version are two upgrades: the second takes the next free name, so none is refused or overwritten.
  if [ -n "$old_v" ] && [ "$old_v" = "$new_v" ] && [ -e "$TGT/$ARCHIVE_REL" ]; then
    arch_base="${ARCHIVE_REL%.md}"; arch_n=2
    while [ -e "$TGT/$arch_base-$arch_n.md" ]; do arch_n=$((arch_n + 1)); done
    ARCHIVE_REL="$arch_base-$arch_n.md"
  fi
  [ ! -e "$TGT/$ARCHIVE_REL" ] || { undo_gone; kit_refuse 1 upgrade-archive-exists \
    "Error: $ARCHIVE_REL already exists; --finish would overwrite the record of an earlier upgrade." \
    "Next: move or rename it (commit that), then run --finish again."; }
  # The record of the last writes, made whole before the first of them: a kill from here on is finished by --finish again.
  # An earlier one stays until the new one is whole.
  [ -z "$FR" ] || rm -rf "$FR.part" 2>/dev/null
  if [ -z "$FR" ] || ! { mkdir "$FR.part" && printf '%s\n' "$ARCHIVE_REL" > "$FR.part/archive-name" \
       && cp "$CL" "$FR.part/archive" && vf_record >> "$FR.part/archive" \
       && cp "$ST/KIT-VERSION" "$FR.part/KIT-VERSION" && cp "$ST/KIT-MANIFEST" "$FR.part/KIT-MANIFEST" \
       && cp -R "$UNDO_DIR" "$FR.part/old" && cp -R "$ST" "$FR.part/stage" \
       && { rm -rf "$FR" 2>/dev/null; [ ! -e "$FR" ] && [ ! -L "$FR" ]; } && mv "$FR.part" "$FR"; }; then
    [ -z "$FR" ] || rm -rf "$FR.part" 2>/dev/null
    undo_gone; kit_refuse 1 upgrade-write-failed \
      "Error: could not write ${FR:-the record --finish keeps of its last writes, in the git directory}; process/KIT-VERSION, process/KIT-MANIFEST and $ARCHIVE_REL are not written." \
      "Next: fix the write permission or free space under $(dirname "${FR:-$TGT/.git/x}")/, then run --finish again."
  fi
  fr_tail
fi

# ── THE SOURCE: the unpacked kit this script sits in. ─────────────────────────
SRC="$(cd "$SCRIPT_DIR/.." && pwd -P)"
NEW_MAN="$SRC/process/KIT-MANIFEST"
if [ ! -f "$NEW_MAN" ] || [ ! -f "$SRC/process/KIT-VERSION" ]; then
  src_missing=""
  [ -f "$NEW_MAN" ] || src_missing="process/KIT-MANIFEST"
  [ -f "$SRC/process/KIT-VERSION" ] || src_missing="${src_missing:+$src_missing and }process/KIT-VERSION"
  kit_refuse 1 upgrade-source-not-a-kit \
    "Error: $SRC is not an unpacked kit: it has no $src_missing." \
    "       A clone of the kit's repository carries no process/KIT-MANIFEST; ./scripts/kit-manifest.sh writes it there, from the commit, while the clone is unmodified." \
    "Next: run the copy inside the unzipped release: unzip -q project-kit-v<X.Y.Z>.zip -d <scratch> (or, in an unmodified clone, run ./scripts/kit-manifest.sh at its root, then this copy again)"
fi
[ "$SRC" != "$TGT" ] || kit_refuse 1 upgrade-source-is-target \
  "Error: this is the project's own copy of kit-upgrade.sh, so it would upgrade $TGT to itself." \
  "Next: run the NEW release's copy (unzip, or any zip extractor, opens the release): unzip -q project-kit-v<X.Y.Z>.zip -d <scratch> && <scratch>/scripts/kit-upgrade.sh --into $(kit_shq "$TGT")"

NEW_V="$(read_version "$SRC/process/KIT-VERSION")"
CUR_V="$(read_version "$TGT/process/KIT-VERSION")"
ver_ok "$NEW_V" || kit_refuse 1 upgrade-version-unreadable \
  "Error: the new kit's process/KIT-VERSION reads '$NEW_V', not X.Y.Z or X.Y.Z+<tree>." \
  "Next: unzip the release again from the original zip (a damaged or edited copy is not this kit) and run its copy; if the fresh copy refuses the same way, stop and hand off."
ver_ok "$CUR_V" || kit_refuse 1 upgrade-version-unreadable \
  "Error: $TGT/process/KIT-VERSION reads '${CUR_V:-<absent>}', not X.Y.Z or X.Y.Z+<tree>." \
  "Next: write the version this project runs there, as its release shipped it, commit it, then run this again."

# ── AN UPGRADE ALREADY IN PROGRESS ────────────────────────────────────────────
# The staging directory is the run's own: a link in it takes a staged copy, or a copy --finish reads, to wherever it points.
# Judged before anything below removes or writes: a leftover's removal would take an untracked link and say nothing.
[ -z "$(staging_link)" ] || refuse_staging_link
# A staging directory with no checklist beside it, none of it committed, is what a run killed before its checklist left:
# the checklist is the last thing written, so there is nothing to resume from and the run starts over.
if [ ! -f "$CL" ] && [ -e "$ST" ] && [ -z "$(cd "$TGT" && git ls-files -- "$STAGE_DIR" 2>/dev/null | sed -n '1p')" ]; then
  if [ "$DRY" = true ]; then
    echo "kit-upgrade --dry-run: $STAGE_DIR/ is what a run killed before its checklist left; the first run would remove it and start over."
  else
    rm -rf "$ST" 2>/dev/null
    rmdir "$ST" 2>/dev/null
    echo "kit-upgrade: an earlier run was killed before it wrote its checklist; starting that upgrade over."
  fi
fi
if [ -f "$CL" ] || [ -n "$(find "$ST" -mindepth 1 -maxdepth 1 2>/dev/null | sed -n '1p')" ]; then
  prog_v="$(read_version "$ST/KIT-VERSION")"
  [ -n "$prog_v" ] || prog_v="$(sed -n 's/^target:[[:space:]]*//p' "$CL" 2>/dev/null | sed -n '1p')"
  if [ "$prog_v" != "$NEW_V" ]; then
    kit_refuse 1 upgrade-checklist-other-version \
      "Error: an upgrade to ${prog_v:-<unknown>} is in progress in $TGT ($UPGRADE_CHECKLIST, $STAGE_DIR/), and this kit is $NEW_V." \
      "Next: finish it (--finish), or delete both and commit that, then run this again."
  fi
  if [ "$DRY" = true ]; then
    echo "kit-upgrade --dry-run: the upgrade to $NEW_V is already staged in $TGT ($UPGRADE_CHECKLIST, $STAGE_DIR/). Nothing was written, and a first run would write nothing either."
    if [ -f "$CL" ]; then echo "  $(grep -c '^- \[ \]' "$CL" 2>/dev/null || true) item(s) unmarked in $UPGRADE_CHECKLIST. When none is: $(kit_shq "$TGT/scripts/kit-upgrade.sh") --finish --into $(kit_shq "$TGT")"
    else echo "  $UPGRADE_CHECKLIST is gone, and --finish reads it."; cl_gone_lines | sed -e '1s/^/  Next: /' -e '2,$s/^\([^ ]\)/  \1/'; fi
    exit 0
  fi
  finish_module_records
  if [ "$FINISHED_N" -gt 0 ]; then echo "kit-upgrade: the upgrade to $NEW_V is already staged in $TGT; the record above was the only change."
  else echo "kit-upgrade: the upgrade to $NEW_V is already staged in $TGT; nothing was changed."; fi
  if [ ! -f "$CL" ]; then
    echo "  $UPGRADE_CHECKLIST is gone, and --finish reads it, so it would refuse."
    cl_gone_lines | sed -e '1s/^/  Next: /' -e '2,$s/^\([^ ]\)/  \1/'
    exit 0
  fi
  open_n="$(grep -c '^- \[ \]' "$CL" 2>/dev/null)"
  echo "  ${open_n:-0} item(s) unmarked in $UPGRADE_CHECKLIST. When none is: $(kit_shq "$TGT/scripts/kit-upgrade.sh") --finish --into $(kit_shq "$TGT")"
  exit 0
fi

# ── WHICH NOTES SECTIONS ARE NEWER THAN THE TREE ──────────────────────────────
CUR_B="$(ver_base "$CUR_V")"; NEW_B="$(ver_base "$NEW_V")"
c="$(ver_cmp "$NEW_B" "$CUR_B")"
if [ "$c" = -1 ] || { [ "$c" = 0 ] && ver_is_build "$CUR_V" && ! ver_is_build "$NEW_V"; }; then
  kit_refuse 1 upgrade-target-older \
    "Error: this kit is $NEW_V, older than the $CUR_V that $TGT records. Nothing was changed." \
    "Next: unzip a release at least as new as $CUR_V and run its copy: <scratch>/scripts/kit-upgrade.sh --into $(kit_shq "$TGT")" \
    "      Going back to an older kit is the owner's decision: stop and hand off."
fi

# ── THE FILE PASS: classify every path, write nothing yet. ────────────────────
SHA=""
if command -v shasum >/dev/null 2>&1; then SHA="shasum -a 256"
elif command -v sha256sum >/dev/null 2>&1; then SHA="sha256sum"; fi
sha_of() { $SHA "$1" 2>/dev/null | awk '{print $1}'; }
# link_on_path <path> — <path>, or the nearest directory above it, that is a symbolic link in the target, or
# nothing. A write there would land wherever the link points, so such a path is a merge item.
link_on_path() {
  local q="$1"
  while [ -n "$q" ]; do
    if [ -L "$TGT/$q" ]; then printf '%s' "$q"; return 0; fi
    case "$q" in */*) q="${q%/*}" ;; *) q="" ;; esac
  done
  return 0
}
OLD_MAN="$TGT/process/KIT-MANIFEST"
DEGRADED=""   # why a differing file cannot be told apart from an edited one
[ -n "$SHA" ] || DEGRADED="no sha256 tool (shasum or sha256sum) is on this machine"
[ -f "$OLD_MAN" ] || DEGRADED="${DEGRADED:+$DEGRADED, and }this project has no process/KIT-MANIFEST"

# One row per path: <path> TAB <new hash> TAB <old hash, empty when the old manifest has no such
# path> — then removed rows as <path> TAB - TAB <old hash>. A hash the build could not compute is "?".
JOINED="$(awk -F'  ' '
  /^#/ || NF < 2 { next }
  FILENAME == ARGV[1] { old[$2] = ($1 ~ /^[0-9a-f]+$/) ? $1 : "?"; next }
  { newseen[$2] = 1; printf "%s\t%s\t%s\n", $2, ($1 ~ /^[0-9a-f]+$/) ? $1 : "?", old[$2] }
  END { for (p in old) if (!(p in newseen)) printf "%s\t-\t%s\n", p, old[p] }
' "$( [ -f "$OLD_MAN" ] && printf '%s' "$OLD_MAN" || printf '/dev/null' )" "$NEW_MAN")"

# ── THE PACKS: files the new kit ships inside a pack. ─────────────────────────
# A pack is one file with one manifest row; its members have none, so the rows above would list every file the old kit shipped
# loose as "removed upstream", and never upgrade a member the project has unpacked. This pass turns each pack the new kit ships
# into rows the loop below reads like any other (<path> <new hash> <old hash>), so the three-way rule decides member by member:
#   new hash   from a scratch unpack of the new kit's pack
#   old hash   from the project's own pack when it is what the old manifest says the old kit shipped (every release after the move),
#              else from the old manifest's row for the member (the release that moved the file into the pack)
# A member gets a row only when the project holds at least one member of the pack (it has unpacked it); a member the project
# deleted gets none, so nothing brings it back. A pack the project holds no member of gets no row at all. A member the new
# pack no longer holds is listed as removed upstream, as before.
# A MEMBER NEW IN THE PACK is added only where the tree can stay whole:
#   • the release that moves the files into the pack: added beside the loose copies, AND put on the list that slims the tree,
#     so the tree is whole slimmed (everything in the pack) or not (everything loose);
#   • a later release, every member of the old pack on disk (unpacked): added;
#   • a later release, only some of them on disk (partly unpacked): not added, or each upgrade would grow a half-loose pack.
#     One item says so and names the two ways out (PK_PART).
# ONE item per pack says what moved (PK_MOVED). lib/kitpack.sh is the one reader; process/contracts/pack.md has the format.
PK_NEW=""; PKD=""; PK_MOVED=(); PK_UNDET=(); PK_PART=()
# The directory and the extension are named once, in the reader; ask it (a subshell: the reader sets options of its own).
PK_DIR=""; PK_EXT=""
if [ -f "$SCRIPT_DIR/lib/kitpack.sh" ]; then
  read -r PK_DIR PK_EXT <<PKNAMES_EOF
$( ( . "$SCRIPT_DIR/lib/kitpack.sh" >/dev/null 2>&1; printf '%s %s\n' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" ) )
PKNAMES_EOF
fi
new_src() {  # <path> — the new kit's bytes for it: the kit's own file, else the member of a pack unpacked into scratch
  if [ ! -f "$SRC/$1" ] && [ -n "$PK_NEW" ] && [ -f "$PK_NEW/$1" ]; then printf '%s' "$PK_NEW/$1"; else printf '%s' "$SRC/$1"; fi
}
PK_LIST=""
[ -z "$PK_DIR" ] || [ -z "$PK_EXT" ] || PK_LIST="$(awk -F'  ' -v d="$PK_DIR" -v e="$PK_EXT" '!/^#/ && NF >= 2 && $2 ~ ("^" d "/[a-z0-9][a-z0-9-]*[.]" e "$") { print $2 }' "$NEW_MAN")"
if [ -n "$PK_LIST" ] && [ -n "$SHA" ]; then
  [ -f "$SCRIPT_DIR/lib/kitpack.sh" ] || kit_refuse 1 upgrade-source-not-a-kit \
    "Error: the new kit ships packs and holds no scripts/lib/kitpack.sh to read them with." \
    "Next: unzip the release again from the original zip and run its copy; if the fresh unzip fails the same way, the release is damaged: report it."
  PKD="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-packs.XXXXXX" 2>/dev/null)" \
    || kit_refuse 1 upgrade-write-failed "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then run this again."
  scratch_on_exit
  PK_NEW="$PKD/new"; mkdir -p "$PK_NEW" "$PKD/old"
  : > "$PKD/paths"; : > "$PKD/rows"
  while IFS= read -r pk; do
    [ -n "$pk" ] || continue
    pn="${pk#"$PK_DIR"/}"; pn="${pn%."$PK_EXT"}"
    [ -f "$SRC/$pk" ] || kit_refuse 1 upgrade-source-not-a-kit "Error: the new kit's manifest names $pk, which the kit does not hold." "Next: unzip the release again from the original zip and run its copy; if the fresh unzip fails the same way, the release is damaged: report it."
    { sh "$SCRIPT_DIR/lib/kitpack.sh" ls "$SRC/$pk" > "$PKD/$pn.newls" && sh "$SCRIPT_DIR/lib/kitpack.sh" unpack "$SRC/$pk" "$PK_NEW" > /dev/null; } 2> "$PKD/err" \
      || kit_refuse 1 upgrade-source-not-a-kit "Error: the new kit's pack $pk cannot be read: $(head -1 "$PKD/err")" "Next: sh $(kit_shq "$SCRIPT_DIR/lib/kitpack.sh") verify $(kit_shq "$SRC/$pk") names what is wrong with it; take the release again from the original zip and run its copy, and if the fresh copy fails the same way the release is damaged: report it."
    : > "$PKD/$pn.oldls"; : > "$PKD/$pn.oldsha"; oldp=""
    oldrow="$( [ -f "$OLD_MAN" ] && awk -F'  ' -v p="$pk" '!/^#/ && $2 == p { print $1; exit }' "$OLD_MAN" )"
    # The old pack is the project's own copy when it is what the old manifest says the old kit shipped; a run killed after it
    # replaced the pack finds the old one in the project's last commit (the tree is clean where this run writes, so a run
    # in progress has committed nothing). Neither: the old side of the members is unknown and each is judged as such.
    oldpk=""
    if [ -n "$oldrow" ]; then
      if [ -f "$TGT/$pk" ] && [ ! -L "$TGT/$pk" ] && [ "$(sha_of "$TGT/$pk")" = "$oldrow" ]; then oldpk="$TGT/$pk"
      elif git -C "$TGT" cat-file blob "HEAD:$pk" > "$PKD/$pn.headpack" 2>/dev/null && [ "$(sha_of "$PKD/$pn.headpack")" = "$oldrow" ]; then oldpk="$PKD/$pn.headpack"; fi
    fi
    if [ -n "$oldpk" ] \
       && sh "$SCRIPT_DIR/lib/kitpack.sh" ls "$oldpk" > "$PKD/$pn.oldls" 2>/dev/null \
       && mkdir -p "$PKD/old/$pn" && sh "$SCRIPT_DIR/lib/kitpack.sh" unpack "$oldpk" "$PKD/old/$pn" > /dev/null 2>&1; then
      oldp=1
      while read -r _ m; do [ -n "$m" ] && printf '%s\t%s\n' "$m" "$(sha_of "$PKD/old/$pn/$m")"; done < "$PKD/$pn.oldls" > "$PKD/$pn.oldsha"
    else
      : > "$PKD/$pn.oldls"
    fi
    # Is the old side of the members KNOWN? The old pack was read, or the old manifest lists members of this pack and no row for the pack
    # (the release that moved them). Neither (the old pack was edited, or deleted and committed): which members the project deleted
    # and which are new cannot be told, so none is added; one item says what was left out.
    determined=""
    [ -z "$oldp" ] || determined=1
    if [ -z "$determined" ] && [ -z "$oldrow" ] && [ -f "$OLD_MAN" ]; then
      awk '{ print $2 }' "$PKD/$pn.newls" > "$PKD/$pn.newpaths"
      awk -F'  ' 'NR == FNR { n[$1] = 1; next } !/^#/ && ($2 in n) { f = 1 } END { exit !f }' "$PKD/$pn.newpaths" "$OLD_MAN" && determined=1
    fi
    ismod=""; awk '$2 ~ /^modules\/[^\/]+\/module[.]manifest$/ { f = 1 } END { exit !f }' "$PKD/$pn.newls" && ismod=1
    unpacked=""
    while read -r _ m; do
      [ -n "$m" ] || continue
      if [ -e "$TGT/$m" ] || [ -L "$TGT/$m" ]; then unpacked=1; break; fi
    done < "$PKD/$pn.newls"
    if [ -z "$unpacked" ]; then
      while read -r _ m; do
        [ -n "$m" ] || continue
        if [ -e "$TGT/$m" ] || [ -L "$TGT/$m" ]; then unpacked=1; break; fi
      done < "$PKD/$pn.oldls"
    fi
    # PARTLY UNPACKED, a later release only: some of the old pack's members are on disk and some are not.
    oldn=0; oldhere=0
    while read -r _ m; do
      [ -n "$m" ] || continue
      oldn=$((oldn + 1))
      if [ -e "$TGT/$m" ] || [ -L "$TGT/$m" ]; then oldhere=$((oldhere + 1)); fi
    done < "$PKD/$pn.oldls"
    partly=""; [ -z "$oldp" ] || [ "$CUR_V" = "$NEW_V" ] || [ "$oldhere" -eq 0 ] || [ "$oldhere" -eq "$oldn" ] || partly=1   # a run to the same version changes no pack and says nothing
    moved=0; nundet=0; nnew=0; nheld=0; : > "$PKD/$pn.slim"; : > "$PKD/$pn.keep"; : > "$PKD/$pn.undet"
    while read -r _ m; do
      [ -n "$m" ] || continue
      printf '%s\n' "$m" >> "$PKD/paths"
      ns="$(sha_of "$PK_NEW/$m")"; [ -n "$ns" ] || ns="?"
      if [ -n "$oldp" ]; then os="$(awk -F'\t' -v m="$m" '$1 == m { print $2; exit }' "$PKD/$pn.oldsha")"
      else os="$( [ -f "$OLD_MAN" ] && awk -F'  ' -v m="$m" '!/^#/ && $2 == m { print $1; exit }' "$OLD_MAN" )"; fi
      case "$os" in ""|*[!0-9a-f]*) [ -z "$os" ] || os="?" ;; esac
      here=""; { [ -e "$TGT/$m" ] || [ -L "$TGT/$m" ]; } && here=1
      [ -n "$unpacked" ] || continue
      if [ -n "$here" ]; then
        printf '%s\t%s\t%s\n' "$m" "$ns" "$os" >> "$PKD/rows"
        cur="$( [ -L "$TGT/$m" ] || sha_of "$TGT/$m" )"
        if [ -n "$partly" ]; then                  # the ones slimming it again would remove: as the kit ships them, old or new
          nheld=$((nheld + 1))
          if [ -n "$cur" ] && { [ "$cur" = "$ns" ] || [ "$cur" = "$os" ]; }; then printf '%s\n' "$m" >> "$PKD/$pn.slim"; fi
        fi
        if [ -n "$os" ] && [ -z "$oldp" ]; then   # the release that moved it: the project holds it loose
          moved=$((moved + 1))
          if [ -n "$cur" ] && { [ "$cur" = "$ns" ] || [ "$cur" = "$os" ]; }; then printf '%s\n' "$m" >> "$PKD/$pn.slim"; else printf '%s\n' "$m" >> "$PKD/$pn.keep"; fi
        elif [ -z "$os" ] && [ -z "$oldp" ] && [ -n "$determined" ] && [ "$cur" = "$ns" ]; then
          nnew=$((nnew + 1)); printf '%s\n' "$m" >> "$PKD/$pn.slim"   # new in this release, already written by a run killed here
        fi
      elif [ -z "$os" ] && [ -n "$determined" ] && [ -n "$partly" ]; then
        nnew=$((nnew + 1))                                    # partly unpacked: a new member stays in the pack
      elif [ -z "$os" ] && [ -n "$determined" ]; then
        printf '%s\t%s\t\n' "$m" "$ns" >> "$PKD/rows"      # new in the pack, and the project has unpacked it: added
        if [ -z "$oldp" ]; then nnew=$((nnew + 1)); printf '%s\n' "$m" >> "$PKD/$pn.slim"; fi   # the moving release: slimmed with the rest
      elif [ -z "$determined" ]; then
        nundet=$((nundet + 1)); printf '%s\n' "$m" >> "$PKD/$pn.undet"   # the old side is unknown: never added
      fi                                                    # else the project deleted it: nothing brings it back
    done < "$PKD/$pn.newls"
    # a member only the old pack held
    while read -r _ m; do
      [ -n "$m" ] || continue
      awk -v m="$m" '$2 == m { f = 1 } END { exit !f }' "$PKD/$pn.newls" && continue
      printf '%s\t-\t%s\n' "$m" "$(awk -F'\t' -v m="$m" '$1 == m { print $2; exit }' "$PKD/$pn.oldsha")" >> "$PKD/rows"
    done < "$PKD/$pn.oldls"
    [ "$moved" -eq 0 ] || PK_MOVED+=("$pn|$moved|$(awk 'END { print NR }' "$PKD/$pn.slim")|$(awk 'END { print NR }' "$PKD/$pn.keep")|$ismod|$nnew")
    # moved is 0 wherever the old pack was read, so a pack is never on both lists
    [ -z "$partly" ] || PK_PART+=("$pn|$oldhere|$oldn|$(awk 'END { print NR }' "$PKD/$pn.slim")|$nnew")
    [ "$nundet" -eq 0 ] || PK_UNDET+=("$pn|$nundet")
  done <<PKLIST_EOF
$PK_LIST
PKLIST_EOF
  JOINED="$( { printf '%s\n' "$JOINED" | awk -F'\t' -v f="$PKD/paths" 'BEGIN { while ((getline l < f) > 0) drop[l] = 1 } !($1 in drop)'; cat "$PKD/rows"; } )"
fi
[ -z "$PK_LIST" ] || [ -n "$SHA" ] || echo "kit-upgrade: the new kit ships files in a pack ($SRC/$PK_DIR/) and this machine has no sha256 tool (shasum or sha256sum), so its members were not compared with this project's files: nothing about them is in the checklist." >&2

# ── THE STAMPS AN OLDER kit-init.sh WROTE ─────────────────────────────────────
# kit-init.sh no longer writes into kit files. A project it stamped before still holds stamped role documents, card
# templates and scripts/config.sh (and, with --roles, role-set scripts), each a hand merge at every upgrade. This pass
# puts the kit's copy back where lib/unstamp.sh can SHOW the file differs from the project's own old manifest row by nothing but
# the stamps; any other file is untouched and, if the kit changed it, a merge item that says why. It reads the project's
# own scripts/config.sh receipt for what was stamped. A copy of the kit without the library does none of this.
UNS_ROLES_MARK="# Written by scripts/kit-upgrade.sh: the role set this project's scripts were stamped with"
UNS_STATE=""; UNS_STAMPED=(); UNS_PROVEN_ROLE=(); UNS_REFUSED_N=""; UNS_ROLES_WANTED=""; UNS_RECEIPT_BAD=""
if [ -n "$SHA" ] && [ -f "$OLD_MAN" ] && [ -f "$SCRIPT_DIR/lib/unstamp.sh" ]; then
  # shellcheck source=lib/unstamp.sh
  . "$SCRIPT_DIR/lib/unstamp.sh"
  UNS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-unstamp.XXXXXX" 2>/dev/null)" || UNS_DIR=""
  if [ -n "$UNS_DIR" ]; then
    scratch_on_exit
    kit_us_init "$TGT" "$SRC" || { UNS_STATE="$KUS_STATE"; [ "$UNS_STATE" != bad-receipt ] || UNS_RECEIPT_BAD=1; }
  fi
fi
# unstamp_pop <path> — status 0 when <path> is one of the files a stamp touched (roles, templates, config.sh), for the reason
# a merge item gives when the stamp could not be read back.
unstamp_pop() { case "$1" in .claude/roles/*.md|.claude/templates/*.md|scripts/config.sh) return 0 ;; esac; return 1; }

# ── THE MODEL LADDER'S MOVE ───────────────────────────────────────────────────
# A kit before process/MODELS.md kept the model ladder's rows in .claude/roles/orchestrator.md § Model & effort contract, where day one
# filled them, so every upgrade of that kit-owned doc was a hand merge. The new kit ships their home, process/MODELS.md, which the
# project owns. Where this project's role doc still holds ladder rows (a line opening a bold label cell, `| **`, however its spaces are set, in that section) and the new kit's holds
# none, the rows are written, each opened `| **` (the spelling the release notes' Verify: line looks for) and otherwise byte for byte, into the new kit's process/MODELS.md in place of its blank rows: added where the project
# has no such file, current where it holds exactly that (an earlier run of this pass, killed before the role doc), and left alone
# otherwise. The role doc is replaced when putting the new kit's blank rows back in place of the project's makes it hash to its old
# manifest row (the fill was the project's only edit there); otherwise it is a merge item that says to delete the rows. A first upgrade
# from such a kit keeps a process/MODELS.md that differs from the new kit's copy in its ladder rows alone: it is the project's fill.
# process/MODELS.md is written before the role doc (the write order below), so a kill between them leaves the rows in both files,
# never in neither, and a run again finishes the move.
LM_ORCH=.claude/roles/orchestrator.md; LM_HOME=process/MODELS.md
LM_DIR=""; LM_STATE=""; LM_ROLE=""; LM_WHY=""; LM_N=0
# Read byte-wise: in a UTF-8 locale an awk or sed can stop at a byte that is not UTF-8, and every row after it would be lost.
lm_rows() {  # <file> [all] — its ladder rows: those of § Model & effort contract, or with `all` every line opening a bold label cell
  LC_ALL=C awk -v mode="${2:-}" '/^## / { s = ($0 ~ /^## Model & effort contract/) } (mode == "all" || s) && /^\|[[:space:]]*\*\*/' "$1" 2>/dev/null
}
lm_moved() { lm_rows "$1" | LC_ALL=C sed 's/^|[[:space:]]*\*\*/| **/'; }  # <role doc> — its ladder rows as they are written into process/MODELS.md
lm_splice() {  # <file> <rows file> [all] — the file with its run of ladder rows replaced by the lines of <rows file>, where the first stood
  LC_ALL=C awk -v rf="$2" -v mode="${3:-}" '
    BEGIN { while ((getline l < rf) > 0) r[++n] = l }
    /^## / { s = ($0 ~ /^## Model & effort contract/) }
    (mode == "all" || s) && /^\|[[:space:]]*\*\*/ { if (!d) for (i = 1; i <= n; i++) print r[i]; d = 1; next }
    { print }' "$1"
}
if [ -f "$TGT/$LM_ORCH" ] && [ ! -L "$TGT/$LM_ORCH" ] && [ -z "$(link_on_path "$LM_ORCH")" ] && [ -z "$(link_on_path "$LM_HOME")" ] \
   && [ -f "$SRC/$LM_HOME" ] && [ -f "$SRC/$LM_ORCH" ] && [ -n "$(lm_rows "$TGT/$LM_ORCH")" ] && [ -z "$(lm_rows "$SRC/$LM_ORCH")" ]; then
  LM_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-ladder.XXXXXX" 2>/dev/null)" \
    || kit_refuse 1 upgrade-write-failed "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then run this again."
  scratch_on_exit
  mkdir -p "$LM_DIR/conv/process" || kit_refuse 1 upgrade-write-failed "Error: could not write under the scratch directory $LM_DIR." "Next: check the temp directory (TMPDIR), then run this again."
  lm_moved "$TGT/$LM_ORCH" > "$LM_DIR/rows"; lm_rows "$SRC/$LM_HOME" all > "$LM_DIR/blank"
  LM_N="$(awk 'END { print NR }' "$LM_DIR/rows")"
  lm_splice "$SRC/$LM_HOME" "$LM_DIR/rows" all > "$LM_DIR/conv/$LM_HOME" \
    || kit_refuse 1 upgrade-write-failed "Error: could not write under the scratch directory $LM_DIR." "Next: check the temp directory (TMPDIR), then run this again."
  if [ ! -e "$TGT/$LM_HOME" ]; then LM_STATE=add
  elif cmp -s "$LM_DIR/conv/$LM_HOME" "$TGT/$LM_HOME"; then LM_STATE=current; rm -f "$LM_DIR/conv/$LM_HOME"
  else LM_STATE=other; rm -f "$LM_DIR/conv/$LM_HOME"; fi
  lm_old="$(awk -F'  ' -v p="$LM_ORCH" '!/^#/ && $2 == p { print $1; exit }' "$( [ -f "$OLD_MAN" ] && printf '%s' "$OLD_MAN" || printf '/dev/null' )")"
  if [ "$LM_STATE" != other ] && [ -n "$SHA" ] && [ -n "$lm_old" ] \
     && lm_splice "$TGT/$LM_ORCH" "$LM_DIR/blank" > "$LM_DIR/proof" && [ "$(sha_of "$LM_DIR/proof")" = "$lm_old" ]; then
    LM_ROLE=proven
  elif [ "$LM_STATE" = other ]; then
    LM_WHY="the model ladder's rows moved to process/MODELS.md, which this project already holds, so this run wrote nothing there: copy into it any row here it lacks, then delete the ladder rows here; they are in process/MODELS.md from then on, and the new copy carries no ladder table"
  else
    LM_WHY="the model ladder's rows moved to process/MODELS.md, where this run wrote them, and this project also edited this file elsewhere: delete the ladder rows here; they are in process/MODELS.md; then merge the new copy, which carries no ladder table, keeping your other edits"
  fi
fi

WRITE=(); ADDED=(); REPLACED=(); MERGE=(); MERGE_WHY=(); REMOVED=(); REMOVED_CHANGED=(); BLOCKED=()
n_current=0; n_kept=0; NO_INSTALLER=""
NL='
'; TAB="$(printf '\t')"
while IFS="$(printf '\t')" read -r p nh oh; do
  [ -n "$p" ] || continue
  case "$p" in /*|../*|*/../*|*/..) kit_refuse 1 upgrade-source-not-a-kit "Error: the new kit's manifest names an unsafe path: $p" "Next: unzip the release again from the original zip and run its copy; if the fresh copy refuses the same way, stop and hand off." ;; esac
  [ "$p" = process/KIT-VERSION ] && continue   # stamped by --finish, never by this pass
  dst="$TGT/$p"
  if [ "$nh" = - ]; then                        # the new kit no longer ships it
    if [ -e "$dst" ]; then
      REMOVED+=("$p")
      # Changed here: never told "delete it". With no hash to compare, the plain wording stands.
      if [ -n "$SHA" ] && [ -n "$oh" ] && [ "$oh" != "?" ] && [ "$(sha_of "$dst")" != "$oh" ]; then
        REMOVED_CHANGED+=("$p")
      fi
    fi
    continue
  fi
  src="$(new_src "$p")"
  [ -f "$src" ] || kit_refuse 1 upgrade-source-not-a-kit "Error: the new kit's manifest names $p, which the kit does not hold." "Next: unzip the release again from the original zip and run its copy; if the fresh copy refuses the same way, stop and hand off."
  known_old=""; [ -n "$oh" ] && [ "$oh" != "?" ] && known_old=1
  # process/ROLES as an earlier run of this pass left it (the project's role set moved into it): current.
  # Only when what stands before that mark IS the new kit's copy: a kit that changed the file since is not hidden behind the mark.
  if [ "$p" = process/ROLES ] && [ -f "$dst" ] && grep -qF "$UNS_ROLES_MARK" "$dst" 2>/dev/null \
     && [ "$(awk -v m="$UNS_ROLES_MARK" 'index($0, m) == 1 { exit } { print }' "$dst" 2>/dev/null)" = "$(cat "$src" 2>/dev/null)" ]; then
    n_current=$((n_current + 1))
    continue
  fi
  # The ladder's move (above): its two files are decided there.
  if [ -n "$LM_STATE" ] && [ "$p" = "$LM_HOME" ] && [ "$LM_STATE" != other ]; then
    if [ "$LM_STATE" = current ]; then n_current=$((n_current + 1)); else ADDED+=("$p"); WRITE+=("$p"); fi
    continue
  fi
  if [ -n "$LM_STATE" ] && [ "$p" = "$LM_ORCH" ]; then
    if [ "$LM_ROLE" = proven ]; then REPLACED+=("$p"); WRITE+=("$p"); else MERGE+=("$p"); MERGE_WHY+=("$LM_WHY"); fi
    continue
  fi
  # process/MODELS.md that this project's old kit did not ship and that differs from the new copy in its ladder rows alone: the fill.
  if [ "$p" = "$LM_HOME" ] && [ -z "$oh" ] && [ -f "$dst" ] && [ ! -L "$dst" ] && [ -z "$(link_on_path "$p")" ] && [ -n "$(lm_rows "$dst" all)" ] \
     && [ "$(lm_splice "$dst" <(lm_rows "$src" all) all)" = "$(cat "$src")" ]; then
    n_kept=$((n_kept + 1)); continue
  fi
  proven=""
  if [ -n "$UNS_DIR" ] && [ -z "$UNS_STATE" ] && [ -n "$known_old" ] && [ -f "$dst" ] && [ ! -L "$dst" ] && kit_us_member "$p"; then
    if [ "$p" = scripts/config.sh ] && grep -qF 'lib/config-lib.sh' "$dst" 2>/dev/null && kit_us_is_new_stub "$dst" "$nh" "$UNS_DIR/stubcheck"; then
      n_kept=$((n_kept + 1)); continue          # already the NEW kit's values stub with the project's values: an earlier run of this pass converted it
    fi
    if [ "$(sha_of "$dst")" != "$oh" ]; then
      if kit_us_prove "$p" "$oh" "$UNS_DIR/proof"; then
        proven=1
        if [ "$p" = scripts/config.sh ]; then   # its values have no home in the kit's copy: build the stub from the project's own lines
          mkdir -p "$UNS_DIR/conv/scripts" && kit_us_convert_config "$UNS_DIR/conv/scripts/config.sh" \
            && { WRITE+=("$p"); UNS_STAMPED+=("$p"); continue; }
          proven=""; rm -f "$UNS_DIR/conv/scripts/config.sh"
        fi
      fi
      if [ -z "$proven" ]; then
        # The third column says the file holds no stamp: what could not be proven is then the project's own edit, and the item says so.
        UNS_REFUSED_N="$UNS_REFUSED_N$p$TAB$(diff "$UNS_DIR/proof" "$src" 2>/dev/null | grep -c '^[<>]')$(kit_us_holds_stamp "$p" "$UNS_DIR/plain" || printf '%splain' "$TAB")$NL"
      fi
    fi
  fi
  if [ -n "$known_old" ] && [ "$oh" = "$nh" ]; then
    if [ -n "$proven" ]; then
      case "$p" in
        scripts/*) UNS_PROVEN_ROLE+=("$p"); continue ;;   # a role-set script: the post-pass below decides (it needs process/ROLES)
        *) UNS_STAMPED+=("$p"); WRITE+=("$p"); continue ;; # the kit did not change it: put back its shipped bytes
      esac
    fi
    n_kept=$((n_kept + 1)); continue            # the kit did not change it: whatever is here stays
  fi
  if [ -n "$proven" ]; then
    case "$p" in scripts/*) UNS_PROVEN_ROLE+=("$p"); continue ;; esac
  fi
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
    n_current=$((n_current + 1))
    continue
  fi
  # The scaffolding guard (header).
  if is_scaffold "$src" && [ -e "$dst" ] && ! is_scaffold "$dst"; then
    BLOCKED+=("$p"); continue
  fi
  lnk="$(link_on_path "$p")"
  if [ -n "$lnk" ]; then
    MERGE+=("$p")
    if [ "$lnk" = "$p" ]; then MERGE_WHY+=("$p is a symbolic link here, and the kit writes no file through one (it would land wherever the link points)")
    else MERGE_WHY+=("$lnk/ is a symbolic link here, and the kit writes no file through one (it would land wherever the link points)"); fi
    continue
  fi
  # The installer copies a kit into a folder that has none, so a project that has one is past its use: never added.
  if [ "$p" = install-kit.sh ] && [ ! -e "$dst" ]; then NO_INSTALLER=1; continue; fi
  if [ ! -e "$dst" ]; then
    if [ -f "$OLD_MAN" ] && [ -z "$oh" ]; then   # new upstream
      d="${p%/*}"
      if [ "$d" != "$p" ] && [ ! -d "$TGT/$d" ] \
         && awk -F'  ' -v d="$d/" '!/^#/ && index($2, d) == 1 { f = 1 } END { exit !f }' "$OLD_MAN"; then
        MERGE+=("$p"); MERGE_WHY+=("new upstream, in $d/, which this project removed"); continue
      fi
      ADDED+=("$p"); WRITE+=("$p"); continue
    fi
    MERGE+=("$p")
    if [ -f "$OLD_MAN" ]; then MERGE_WHY+=("this project removed it, and the kit changed it")
    else MERGE_WHY+=("absent here, and with no manifest there is no telling whether it is new or was removed"); fi
    continue
  fi
  if [ -n "$proven" ]; then
    UNS_STAMPED+=("$p"); REPLACED+=("$p"); WRITE+=("$p"); continue
  fi
  if [ -n "$SHA" ] && [ -n "$known_old" ] && [ "$(sha_of "$dst")" = "$oh" ]; then
    REPLACED+=("$p"); WRITE+=("$p"); continue
  fi
  MERGE+=("$p")
  if [ -n "$SHA" ] && [ -n "$known_old" ] && case "$NL$UNS_REFUSED_N" in *"$NL$p$TAB"*) true ;; *) false ;; esac \
     && printf '%s' "$UNS_REFUSED_N" | awk -F"$TAB" -v p="$p" '$1 == p && $3 == "plain" { f = 1 } END { exit !f }'; then
    MERGE_WHY+=("this project changed it, and so did the kit ($(printf '%s' "$UNS_REFUSED_N" | awk -F"$TAB" -v p="$p" '$1 == p { print $2; exit }') lines differ from the new copy); the file holds no stamp, so the new copy carries none to redo")
  elif [ -n "$SHA" ] && [ -n "$known_old" ] && case "$NL$UNS_REFUSED_N" in *"$NL$p$TAB"*) true ;; *) false ;; esac; then
    MERGE_WHY+=("the old shipped copy cannot be rebuilt from this project's file, so the kit cannot tell this project's own edits from kit-init's stamps ($(printf '%s' "$UNS_REFUSED_N" | awk -F"$TAB" -v p="$p" '$1 == p { print $2; exit }') lines differ from the new copy), and the kit changed it too; the new copy carries no stamp to redo")
  elif [ -n "$UNS_RECEIPT_BAD" ] && [ -n "$known_old" ] && unstamp_pop "$p"; then
    MERGE_WHY+=("kit-init's stamp could not be read back from scripts/config.sh, so this file could not be shown to hold only stamps; the new copy carries no stamp to redo")
  elif [ -n "$SHA" ] && [ -n "$known_old" ]; then MERGE_WHY+=("this project changed it, and so did the kit (if no one here edited it, a run cut short may have left it part-written: then take the new copy as it is)")
  else MERGE_WHY+=("the kit changed it and it differs here; nothing tells whether this project changed it"); fi
  # The role doc the ladder's move did not reach (its section heading renamed, say) while it holds filled ladder rows: a row that is none
  # of the new kit's blank ones. Taking the new copy as it is would drop them, so the item says where they go first.
  if [ "$p" = "$LM_ORCH" ] && [ -z "$LM_STATE" ] && [ -f "$SRC/$LM_HOME" ] \
     && [ -n "$(lm_rows "$dst" all | grep -vxF -f <(lm_rows "$SRC/$LM_HOME" all))" ]; then
    MERGE_WHY[$((${#MERGE_WHY[@]} - 1))]="${MERGE_WHY[$((${#MERGE_WHY[@]} - 1))]}; this file holds model-ladder rows: copy them into process/MODELS.md before taking the new copy"
  fi
done <<JOINED_EOF
$JOINED
JOINED_EOF

# ── THE ROLE SET AN OLDER kit-init.sh --roles STAMPED INTO SCRIPTS ───────────────────────────────────────────────
# The project's set moves to process/ROLES (a `-Role` line for each kit role it dropped, a plain line for each it added) and the
# scripts go back to the kit's bytes. That is only safe when the library that reads those lines is the new one and process/ROLES
# can take them: otherwise the scripts stay stamped and each is a merge item that says so, and nothing is half-moved.
roles_with() {  # <process/ROLES to start from> <role lines> — that file with the project's role set added under the mark
  cat "$1" && { [ -z "$(tail -c1 "$1" 2>/dev/null)" ] || printf '\n'; }
  printf "%s, as the difference from the kit's.\n%s\n" "$UNS_ROLES_MARK" "$2"
}
if [ "${#UNS_PROVEN_ROLE[@]}" -gt 0 ]; then
  roles_ok=1; in_write=""
  for q in ${MERGE[@]+"${MERGE[@]}"}; do case "$q" in process/ROLES|scripts/lib/role-set.sh) roles_ok="" ;; esac; done
  for q in ${WRITE[@]+"${WRITE[@]}"}; do [ "$q" = scripts/lib/role-set.sh ] && in_write=1; done
  [ -n "$in_write" ] || { [ -f "$TGT/scripts/lib/role-set.sh" ] && cmp -s "$SRC/scripts/lib/role-set.sh" "$TGT/scripts/lib/role-set.sh"; } || roles_ok=""
  if [ -n "$roles_ok" ]; then
    in_write=""; for q in ${WRITE[@]+"${WRITE[@]}"}; do [ "$q" = process/ROLES ] && in_write=1; done
    if [ -n "$in_write" ] || [ ! -f "$TGT/process/ROLES" ]; then roles_base="$SRC/process/ROLES"; else roles_base="$TGT/process/ROLES"; fi
    role_lines="$(kit_us_role_lines "$roles_base")"
    if [ -n "$role_lines" ]; then
      mkdir -p "$UNS_DIR/conv/process" || roles_ok=""
      if [ -n "$roles_ok" ]; then
        roles_with "$roles_base" "$role_lines" > "$UNS_DIR/conv/process/ROLES" || roles_ok=""
        [ -z "$in_write" ] && WRITE+=(process/ROLES)
      fi
    fi
  fi
  roles_say=""
  if [ -z "$roles_ok" ]; then
    roles_say="$(kit_us_role_lines "$TGT/process/ROLES" | awk 'NF { printf "%s%s", (n++ ? ", " : ""), $0 } END { if (n) printf "" }')"
    [ -z "$roles_say" ] || roles_say="the line(s) ${roles_say}"
  fi
  for q in "${UNS_PROVEN_ROLE[@]}"; do
    if [ -n "$roles_ok" ]; then UNS_STAMPED+=("$q"); WRITE+=("$q")
    else
      MERGE+=("$q"); MERGE_WHY+=("this project's role set is stamped into it, and so did the kit change it; the set moves to process/ROLES only once the new scripts/lib/role-set.sh and that file are in place, which this run could not do because one of them is a merge item above: take those two first, add ${roles_say:-the lines for the role set} to process/ROLES, then take this file's new copy as it is")
    fi
  done
fi
# The kit's libraries go first: the values stub names scripts/lib/config-lib.sh, and a `-Role` line is read by scripts/lib/role-set.sh,
# so a run killed anywhere leaves a tree whose every file can still read what it was given.
W2=(); for q in ${WRITE[@]+"${WRITE[@]}"}; do case "$q" in scripts/lib/*) W2+=("$q") ;; esac; done
for q in ${WRITE[@]+"${WRITE[@]}"}; do case "$q" in scripts/lib/*|scripts/githooks/commit-msg|"$LM_ORCH") ;; *) W2+=("$q") ;; esac; done
# The role doc the ladder's move replaces goes after process/MODELS.md, which holds its rows from then on: a kill between the two
# leaves the rows in both files, never in neither.
for q in ${WRITE[@]+"${WRITE[@]}"}; do [ "$q" = "$LM_ORCH" ] && W2+=("$q"); done
# The hook goes LAST: its ROLE_PREFIXES line is where a rerun reads which set this project was stamped with, so it is the one thing
# that must still say so until every script carrying the same set has been put back.
for q in ${WRITE[@]+"${WRITE[@]}"}; do [ "$q" = scripts/githooks/commit-msg ] && W2+=("$q"); done
WRITE=(${W2[@]+"${W2[@]}"})

# ── THE ACTION REQUIRED ITEMS ─────────────────────────────────────────────────
# select_core_items (above) says which entries; this writes each as a checklist line.
if [ -f "$SRC/process/KIT-RELEASE-HISTORY.md" ]; then
  ITEMS="$(select_core_items "$CUR_V" "$NEW_V" "$SRC/process/KIT-RELEASE-NOTES.md" "$SRC/process/KIT-RELEASE-HISTORY.md")"
else
  ITEMS="$(select_core_items "$CUR_V" "$NEW_V" "$SRC/process/KIT-RELEASE-NOTES.md")"
fi
ACTION=()
while IFS="$(printf '\t')" read -r sec n t srcf held vcmd; do
  [ -n "$sec" ] || continue
  line="Action required, [$sec] item $n: $t — $srcf § [$sec]"
  [ "$held" = - ] || line="$line (this tree is a build after $CUR_B, so it may already hold this: diff before applying)"
  [ -z "$vcmd" ] || line="$line — $(verify_say "$vcmd")"
  ACTION+=("$line")
done <<ITEMS_EOF
$ITEMS
ITEMS_EOF
# The paths an entry in this upgrade's items requires deleted (its Delete: line): <path>|<section>|<item>|<1 when the
# entry has a Verify:>, one to a line.
MUSTDEL=""
while IFS="$(printf '\t')" read -r dsec dn dpaths; do
  [ -n "$dsec" ] || continue
  dv="$(printf '%s\n' "$ITEMS" | awk -F'\t' -v s="$dsec" -v n="$dn" '$1 == s && $2 == n { print ($6 != "" ? 1 : 0); exit }')"
  [ -n "$dv" ] || continue
  for dp in $dpaths; do MUSTDEL="$MUSTDEL$dp|$dsec|$dn|$dv
"; done
done <<DEL_EOF
$(if [ -f "$SRC/process/KIT-RELEASE-HISTORY.md" ]; then notes_deletes "$SRC/process/KIT-RELEASE-NOTES.md" "$SRC/process/KIT-RELEASE-HISTORY.md"; else notes_deletes "$SRC/process/KIT-RELEASE-NOTES.md"; fi)
DEL_EOF
# must_delete_for <path> — "[<section>] item <n>|<1 when the entry has a Verify:, else 0>" of the Action required entry whose
# Delete: list names <path>, or a directory above it; nothing when none does. The list comes from the notes' own entries
# (MUSTDEL), so the item and the entry's Verify: line agree.
must_delete_for() {
  local l d sec
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    d="${l%%|*}"; d="${d%/}"
    if [ "$1" = "$d" ] || [ "${1#"$d"/}" != "$1" ]; then
      l="${l#*|}"; sec="${l%%|*}"; l="${l#*|}"; printf '[%s] item %s|%s' "$sec" "${l%%|*}" "${l#*|}"; return 0
    fi
  done <<MUST_EOF
$MUSTDEL
MUST_EOF
  return 0
}

# ── THE ENABLED MODULES: what the new kit changes in the files they placed. ───
# Scanned now, and written with the other files below. MOD_NAMES is every module process/MODULES records as
# enabled; each leaves its findings in $MODTMP/up-<name>/ (lib/modules.sh says what they are).
MOD_NAMES=""; MOD_LIVE=""; MOD_REC_NAMES=""; MOD_ACTION=(); MOD_N_WRITE=0; MOD_N_RECORD=0; MOD_N_MERGE=0; MOD_N_REMOVED=0; MOD_WRITE_PATHS=()
MOD_NOTES=()   # "<module>|<notes file>" for each live module that declares release notes: staged for --finish's Verify: run
MOD_FRAG_BAD=""; MOD_FRAG_NAMES=""   # the fragments it would write that every mint refuses, and their modules: refused below
[ "$DRY" = true ] || mod_lock
if mod_lib_need; then
  MOD_NAMES="$(kit_mod_enabled_names)"
  if [ -n "$MOD_NAMES" ] && ! kit_mod_have_sha; then
    kit_refuse 1 upgrade-modules-no-sha \
      "Error: $TGT has enabled modules ($(printf '%s' "$MOD_NAMES" | tr '\n' ' ' | sed 's/ *$//')) and this machine has no sha256 tool (shasum or sha256sum), so the files they placed cannot be told from the project's edits. Nothing was changed." \
      "Next: install one (shasum ships with perl and macOS, sha256sum with coreutils), then run this again."
  fi
  while IFS= read -r pn; do
    [ -n "$pn" ] || continue
    MOD_ACTION+=("module $pn has an enable that did not finish (process/MODULES records it as pending): ./scripts/module.sh enable $pn finishes it, ./scripts/module.sh disable $pn takes it back")
  done <<MODPEND_EOF
$(kit_mod_pending_names)
MODPEND_EOF
  while IFS= read -r mn; do
    [ -n "$mn" ] || continue
    kit_mod_upgrade_scan "$mn" || kit_refuse 1 upgrade-write-failed "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then run this again."
    if [ -n "$KMU_GONE" ]; then
      MOD_ACTION+=("module $mn is enabled here and the new kit no longer ships it; nothing was changed for it: disable it (./scripts/module.sh disable $mn), or keep its files as this project's own")
      continue
    fi
    MOD_LIVE="$MOD_LIVE$mn
"
    mfaults="$(kit_mod_upgrade_fragment_faults "$mn")" \
      || kit_refuse 1 upgrade-write-failed "Error: could not write in the scratch directory." "Next: check the temp directory (TMPDIR), then run this again."
    [ -z "$mfaults" ] || { MOD_FRAG_BAD="$MOD_FRAG_BAD$mfaults
"; MOD_FRAG_NAMES="$MOD_FRAG_NAMES $mn"; }
    # The record is work too: it names another version than the kit holds, or an earlier run left its `pending` section.
    if [ "$KMU_OLD_VERSION" != "$KMU_VERSION" ] || kit_mod_is_pending "$mn"; then MOD_N_RECORD=$((MOD_N_RECORD + 1)); MOD_REC_NAMES="$MOD_REC_NAMES$mn
"; fi
    while IFS="$(printf '\t')" read -r a k t s _ _ _; do
      case "$a" in
        write)   MOD_N_WRITE=$((MOD_N_WRITE + 1)); MOD_WRITE_PATHS+=("$t") ;;
        merge)   MOD_N_MERGE=$((MOD_N_MERGE + 1)) ;;
        removed) MOD_N_REMOVED=$((MOD_N_REMOVED + 1)) ;;
      esac
    done < "$KMU_DIR/act"
    # The module's own Action required entries between the version recorded here and the one the kit holds.
    [ -z "$KMU_NOTES" ] || MOD_NOTES+=("$mn|$KMU_NOTES")
    if [ -n "$KMU_NOTES" ] && ver_ok "$KMU_OLD_VERSION" && ver_ok "$KMU_VERSION"; then
      while IFS="$(printf '\t')" read -r sec n t _ vcmd; do
        [ -n "$sec" ] && [ "$sec" != Unreleased ] || continue
        [ "$(ver_cmp "$sec" "$KMU_OLD_VERSION")" = 1 ] && [ "$(ver_cmp "$sec" "$KMU_VERSION")" != 1 ] || continue
        mline="module $mn, Action required, [$sec] item $n: $t — $STAGE_DIR/$STAGED_MODULE_NOTES/$mn.kit-new § [$sec]"
        [ -z "$vcmd" ] || mline="$mline — $(verify_say "$vcmd")"
        MOD_ACTION+=("$mline")
      done <<MODITEMS_EOF
$(notes_items "$KIT_MOD_SRC/modules/$mn/$KMU_NOTES")
MODITEMS_EOF
    fi
  done <<MODNAMES_EOF
$MOD_NAMES
MODNAMES_EOF
fi
# A fragment every mint of its template would refuse is refused here, as module enable refuses it, before anything is written.
[ -z "$MOD_FRAG_BAD" ] || kit_refuse 1 module-fragment-bad \
  "Error: the new kit's copy of enabled module(s)$MOD_FRAG_NAMES would place fragments that every mint of their template refuses:" \
  "${MOD_FRAG_BAD%?}" \
  "  NOTHING WAS CHANGED." \
  "Next: fix each file named above under $SRC (take the line or the byte out), then run this again."

# ── THE PROJECT'S FILES MADE FROM A SHIPPED TEMPLATE ───────────────────────────
# <template>|<the project's file>. The upgrade replaces the template and never reads the file as its copy, so without an item nothing
# says what the template changed. A file the kit ships at the project's own path (PROJECT.md, requirements/) is a merge item already.
TPL_FILES='process/templates/AGENTS-adapter.template.md|AGENTS.md
process/templates/README.template.md|README.md'
TPL_HEAD="$(git -C "$TGT" rev-parse --short=12 -q --verify 'HEAD^{commit}' 2>/dev/null || true)"
TPL_CHANGED=()   # <project file>|<the item's words>
# tpl_say <project file> — the words of its row, or nothing.
tpl_say() {
  local r
  for r in ${TPL_CHANGED[@]+"${TPL_CHANGED[@]}"}; do [ "${r%%|*}" != "$1" ] || printf '%s' "${r#*|}"; done
}
while IFS='|' read -r tpl own; do
  [ -n "$TPL_HEAD" ] && [ -f "$SRC/$tpl" ] && [ -f "$TGT/$own" ] && ! is_scaffold "$TGT/$own" || continue
  # The kit changed it: this pass replaces it or asks for a merge, or a killed run of this upgrade already wrote it.
  tpl_nh="$(printf '%s\n' "$JOINED" | awk -F'\t' -v p="$tpl" '$1 == p { print ($2 == $3) ? "same" : "changed"; exit }')"
  [ "$tpl_nh" = changed ] || continue
  tpl_old="$(git -C "$TGT" show "$TPL_HEAD:$tpl" 2>/dev/null)" && [ -n "$tpl_old" ] || continue   # new in this version: nothing to compare
  [ "$tpl_old" != "$(cat "$SRC/$tpl")" ] || continue
  # The commit is the project's own before the upgrade, so the command prints the same before the upgrade is committed and after.
  # `:/` names the path from the root: without it the command prints nothing, and succeeds, in a subfolder.
  tpl_cmd="git diff $TPL_HEAD -- :/$tpl"; tpl_where=""
  for p in ${MERGE[@]+"${MERGE[@]}"}; do
    [ "$p" != "$tpl" ] || { tpl_cmd="git show $TPL_HEAD:$tpl | diff -u - $(staged_rel "$tpl")"; tpl_where=", run at the project root, until --finish removes the staged copy,"; }
  done
  TPL_CHANGED+=("$own|the template for it, $tpl, changed in this version: \`$tpl_cmd\`$tpl_where prints how; carry over what applies")
done <<TPL_EOF
$TPL_FILES
TPL_EOF

total=$(( ${#ACTION[@]} + ${#MERGE[@]} + ${#REMOVED[@]} + ${#BLOCKED[@]} + ${#PK_MOVED[@]} + ${#PK_UNDET[@]} + ${#PK_PART[@]} + ${#MOD_ACTION[@]} + MOD_N_MERGE + MOD_N_REMOVED ))
if [ "$CUR_V" = "$NEW_V" ] && [ "$total" -eq 0 ] && [ "${#WRITE[@]}" -eq 0 ] && [ "$MOD_N_WRITE" -eq 0 ] && [ "$MOD_N_RECORD" -eq 0 ] \
   && [ "$(( ${#ADDED[@]} + ${#REPLACED[@]} ))" -eq 0 ]; then
  echo "kit-upgrade: $TGT already runs kit $NEW_V, and the kit has changed nothing since this version. Nothing to do."
  exit 0
fi

# ── NOTHING UNCOMMITTED WHERE IT WRITES ───────────────────────────────────────
# process/MODULES is left out: only scripts/module.sh and this script write it, and a copy a killed run left
# changed is finished by running this again.
dirty="$(cd "$TGT" && git status --porcelain --untracked-files=all -- ${WRITE[@]+"${WRITE[@]}"} ${MOD_WRITE_PATHS[@]+"${MOD_WRITE_PATHS[@]}"} "$UPGRADE_CHECKLIST" "$STAGE_DIR" 2>/dev/null)"
if [ -n "$dirty" ]; then
  # A file whose only changes are blocks of enabled modules that a killed run of this upgrade wrote is that run's work.
  if [ -n "$MOD_LIVE" ]; then
    yours=""
    while IFS= read -r dl; do
      [ -n "$dl" ] || continue
      kit_mod_upgrade_own_work "${dl#???}" || yours="$yours$dl
"
    done <<DIRTY_EOF
$dirty
DIRTY_EOF
    dirty="${yours%?}"
  fi
  [ -z "$dirty" ] || kit_refuse 1 upgrade-target-dirty \
    "Error: $TGT has uncommitted changes under paths this upgrade would write:" \
    "$(printf '%s\n' "$dirty" | sed 's/^/  /')" \
    "Next: commit them, or stash only them ('git stash push -u -- $(printf '%s\n' "$dirty" | cut -c4- | tr '\n' ' ' | sed 's/ $//')'; a bare 'git stash' also takes what an earlier, killed run of this upgrade wrote), so that undoing the upgrade can never discard work of yours, then run this again; once it has finished, commit the upgrade's changes first and only then run 'git stash pop' (git refuses a pop over uncommitted changes to the same paths)."
fi

# ── --dry-run: THE PLAN, AND NOTHING WRITTEN ──────────────────────────────────
# Everything above ran as the first run runs it, refusals included; this is where the first run would start writing.
if [ "$DRY" = true ]; then
  dry_list() {  # <heading> <count> <items…> — a heading with its count, then one path to a line
    local h="$1" n="$2"; shift 2
    [ "$n" -gt 0 ] || return 0
    echo "  $h ($n):"
    local i; for i in "$@"; do echo "    $i"; done
  }
  echo "kit-upgrade --dry-run: $TGT, kit $CUR_V → $NEW_V. NOTHING WAS WRITTEN: no file, no staging, no checklist, no record."
  echo "  Counts as a first run would print them: replaced ${#REPLACED[@]}, added ${#ADDED[@]}, to merge ${#MERGE[@]}, removed upstream ${#REMOVED[@]}, Action required ${#ACTION[@]}"
  dry_list "would replace, as shipped and untouched" "${#REPLACED[@]}" ${REPLACED[@]+"${REPLACED[@]}"}
  dry_list "would add" "${#ADDED[@]}" ${ADDED[@]+"${ADDED[@]}"}
  [ -z "$NO_INSTALLER" ] || echo "  would not add: install-kit.sh, which only puts a kit into a folder that has none"
  if [ "${#MERGE[@]}" -gt 0 ]; then
    echo "  would stage a new copy and ask for a merge (${#MERGE[@]}):"
    i=0; while [ "$i" -lt "${#MERGE[@]}" ]; do echo "    ${MERGE[$i]} — ${MERGE_WHY[$i]}"; i=$((i + 1)); done
  fi
  if [ "${#REMOVED[@]}" -gt 0 ]; then
    echo "  no longer shipped, would be listed and never deleted (${#REMOVED[@]}):"
    for p in "${REMOVED[@]}"; do
      must="$(must_delete_for "$p")"
      echo "    $p${must:+ — the release notes require it deleted (Action required ${must%|*})}"
    done
  fi
  dry_list "kept, not replaced (this project is past the kit's day-one scaffolding there)" "${#BLOCKED[@]}" ${BLOCKED[@]+"${BLOCKED[@]}"}
  [ "${#TPL_CHANGED[@]}" -eq 0 ] || dry_list "your own files whose template changed, one checklist item each" "${#TPL_CHANGED[@]}" "${TPL_CHANGED[@]%%|*}"
  dry_list "stamped by an older kit-init and would be put back to the kit's copy" "${#UNS_STAMPED[@]}" ${UNS_STAMPED[@]+"${UNS_STAMPED[@]}"}
  # The phrases are set apart, not in a $( case … ) inside the echo: bash 3.2 reads an unparenthesised pattern's `)` there as the
  # substitution's end, prints a syntax error and echoes the source text.
  if [ -n "$LM_STATE" ]; then
    case "$LM_STATE" in
      add)     lm_home_say=", which would be added holding them" ;;
      current) lm_home_say=", which already holds them" ;;
      *)       lm_home_say=", which this project already holds, so nothing would be written there" ;;
    esac
    if [ "$LM_ROLE" = proven ]; then lm_role_say="would be replaced"; else lm_role_say="would be a merge item"; fi
    echo "  the model ladder: $LM_N row(s) move from $LM_ORCH to $LM_HOME$lm_home_say; the role doc $lm_role_say"
  fi
  dry_list "Action required, one checklist item each" "${#ACTION[@]}" ${ACTION[@]+"${ACTION[@]}"}
  [ "${#PK_MOVED[@]}" -eq 0 ] && [ "${#PK_UNDET[@]}" -eq 0 ] && [ "${#PK_PART[@]}" -eq 0 ] || echo "  packs: ${#PK_MOVED[@]} with files that moved into them, ${#PK_PART[@]} partly unpacked, ${#PK_UNDET[@]} that could not be determined (one checklist item each)"
  [ -z "$MOD_NAMES" ] || echo "  enabled modules ($(printf '%s' "$MOD_NAMES" | tr '\n' ' ' | sed 's/ *$//')): would write $MOD_N_WRITE, to merge $MOD_N_MERGE, no longer placed $MOD_N_REMOVED, checklist items ${#MOD_ACTION[@]}"
  [ -z "$DEGRADED" ] || echo "  every file the kit changed that differs here is a merge item, because $DEGRADED."
  echo "  Not run in a dry run: the new kit's landing checks over the open cards (they read the staged copy of the new kit's libraries, which the first run stages)."
  echo
  echo "Nothing was changed. To do it: $(kit_shq "$SRC/scripts/kit-upgrade.sh") --into $(kit_shq "$TGT")"
  exit 0
fi

# ── WRITE ─────────────────────────────────────────────────────────────────────
# The record of a --finish's last writes outlives that run only when a kill fell after its checklist and staging were
# removed, so with no upgrade in progress here every write it records was made; this upgrade's --finish must not read it.
[ -z "$FR" ] || rm -rf "$FR" "$FR.part" 2>/dev/null
# removed_addon_dir <path> — the directory of an add-on this project deleted that <path> sits in, or nothing: the project's
# manifest holds that directory's module.manifest row and the directory is gone from the tree.
removed_addon_dir() {
  local d
  [ -f "$OLD_MAN" ] || return 0
  d="$(awk -F'  ' -v p="$1" '!/^#/ && $2 ~ /\/module\.manifest$/ { d = substr($2, 1, length($2) - 16); if (index(p, d "/") == 1) { print d; exit } }' "$OLD_MAN")"
  [ -z "$d" ] || [ -d "$TGT/$d" ] || [ -L "$TGT/$d" ] || printf '%s' "$d"
  return 0
}
# only_roles_edited — status 0 when the ROLE_PREFIXES line is all that sets the project's commit-msg apart from a copy the kit shipped: with
# the new copy's line in its place it is the old kit's file, by the project's manifest, or the new one. Anything else is a file to merge.
only_roles_edited() {
  local p=scripts/githooks/commit-msg new line made was
  new="$(new_src "$p")"; line="$(sed -n '/^ROLE_PREFIXES=/{p;q;}' "$new" 2>/dev/null)"
  [ -n "$SHA" ] && [ -n "$line" ] && [ -f "$TGT/$p" ] || return 1   # return-class: predicate
  made="$(L="$line" awk '/^ROLE_PREFIXES=/ { print ENVIRON["L"]; next } { print }' "$TGT/$p" | sha_of -)"
  was="$( [ ! -f "$OLD_MAN" ] || awk -F'  ' -v p="$p" '$2 == p { print $1; exit }' "$OLD_MAN")"
  [ -n "$made" ] && { [ "$made" = "$was" ] || [ "$made" = "$(sha_of "$new")" ]; }   # return-class: predicate
}
# merge_keep <path> — what a merge item for a file holding the project's own stamped values must keep.
merge_keep() {
  case "$1" in
    scripts/config.sh) printf '%s' "; this file holds the project's own stamped values, so merge the new copy into it and keep ISSUE_PREFIX, PRD_PREFIX, PROJECT_NAME, POST_MERGE_PREP and QA_COMPLETE_THRESHOLD, and CODE_GLOBS and TEST_GLOBS (with their # DECLARED EMPTY comments), and kit-init's stamp receipt line" ;;
    "$PK_DIR"/*."$PK_EXT") printf '%s' "; never edit a pack: take the new copy as it is, and put a change to a file in the pack in the file itself once it is unpacked (./scripts/pack.sh unpack <name>); the kit reads only an unchanged pack" ;;
    scripts/verify.sh) printf '%s' "; this file holds the project's own gates, so merge the new copy into it and keep the project's GATES table" ;;
    scripts/githooks/commit-msg)
      if only_roles_edited; then printf '%s' "; an older kit-init wrote this project's role set into its ROLE_PREFIXES line, and the kit now reads the project's set from process/ROLES, so take the new copy as it is and put the set there (a -Role line removes a role the kit has, a plain line adds one)"
      else printf '%s' "; merge the new copy into it and keep this project's own lines, all but the ROLE_PREFIXES line: take that line from the new copy, and put a role set of the project's own in process/ROLES (a -Role line removes a role the kit has, a plain line adds one)"; fi ;;
  esac
}
# staged_mod_rel <module> <path> <slot|-> — where a module's merge item's new copy goes: beside the core's, in a
# directory of the module's own, so the two never share a name.
staged_mod_rel() {
  printf '%s/modules/%s/%s%s.kit-new' "$STAGE_DIR" "$1" "$(disarm_path "$2")" "$([ "$3" = - ] || printf '.%s-block' "$3")"
}
write_src() {  # <path> — where its new bytes come from: the converted copy this run built (config.sh, process/ROLES, process/MODELS.md), else the new kit's
  if [ -n "$UNS_DIR" ] && [ -f "$UNS_DIR/conv/$1" ]; then printf '%s' "$UNS_DIR/conv/$1"
  elif [ -n "$LM_DIR" ] && [ -f "$LM_DIR/conv/$1" ]; then printf '%s' "$LM_DIR/conv/$1"; else new_src "$1"; fi
}
N_WROTE=0
# made_here <path> — status 0 when <path> holds what this upgrade writes there: the bytes write_src names, or, for the three files a
# run converts, what the conversion makes of the project's COMMITTED copies. A second run finds those three already converted and no
# longer builds them, so they are built again here; a copy the project has edited since is not what comes out, and is not the run's.
made_here() {
  local d="$UNDO_DIR/again" f="$TGT/$1"
  [ -f "$f" ] && [ ! -L "$f" ] || return 1   # return-class: predicate
  cmp -s "$(write_src "$1")" "$f" && return 0   # return-class: predicate
  [ -n "$UNDO_DIR" ] && mkdir -p "$d/scripts/githooks" "$d/process" || return 1   # return-class: predicate
  case "$1" in
    scripts/config.sh|process/ROLES)   # the unstamp library, over the committed copies of the files it reads
      [ -n "$UNS_DIR" ] && [ -z "$UNS_STATE" ] && cp "$OLD_MAN" "$d/process/KIT-MANIFEST" \
        && git -C "$TGT" show :scripts/config.sh > "$d/scripts/config.sh" 2>/dev/null || return 1   # return-class: predicate
      git -C "$TGT" show :scripts/githooks/commit-msg > "$d/scripts/githooks/commit-msg" 2>/dev/null || true
      ( kit_us_init "$d" "$SRC" || exit 1   # exit-class: internal
        if [ "$1" = process/ROLES ]; then roles_with "$SRC/$1" "$(kit_us_role_lines "$SRC/$1")" > "$d/made"
        else kit_us_convert_config "$d/made"; fi ) 2>/dev/null ;;
    "$LM_HOME")
      [ -f "$SRC/$1" ] && git -C "$TGT" show ":$LM_ORCH" > "$d/orch" 2>/dev/null && lm_moved "$d/orch" > "$d/rows" && [ -s "$d/rows" ] \
        && lm_splice "$SRC/$1" "$d/rows" all > "$d/made" ;;
    *) false ;;
  esac && cmp -s "$d/made" "$f"   # return-class: predicate
}
# undo_cmd — the command line that puts a part-written tree back as it was, naming each path: the tracked files this upgrade wrote,
# from the index, and the files it added, removed, which a checkout alone leaves behind (a git hook among them stays live).
#   put back   a changed tracked file that this run writes (it was refused upgrade-target-dirty had it held an edit of the project's),
#              or that holds what this upgrade writes there (an earlier run of it, cut short). Never `checkout -- .`: a merge item,
#              a file the kit did not change and any other file may hold an edit that no commit has. process/MODULES only where
#              an upgrade's own rows are all that changed in it: an enable or a disable not committed yet stays. So does a file whose
#              index copy holds a module's block and which no run of this upgrade writes: a disable leaves it with the kit's own bytes.
#              The copy itself is asked, never a record of enabled modules: the index is what a checkout restores, no upgrade
#              replaces a whole file that holds a block, and a record can be missing, or staged without the file it speaks for.
#   removed    an untracked file that was absent before this run, or that the project did not have and holds what this upgrade writes
#              there. An untracked file it had (a project that ignores .claude/) has no copy in git, and is left.
#              So is the library scripts/config.sh reads, where that file is left for the edit it holds: without it no script starts.
#   said       every changed tracked file of the kit's or an enabled module's not put back, and every untracked one that holds this
#              upgrade's bytes and is left. Not a deleted file, nor one no kit ships: an upgrade wrote neither.
# undo_record_ours — status 0 when process/MODULES differs from the index by nothing but `pending` sections of enabled modules: the
# rows an upgrade records before a module's files, which no enable or disable writes. This run's or an earlier, killed one's.
undo_record_ours() {
  local strip='{ sub(/\r$/, "") } FNR == NR { if ($1 == "module") en[$2] = 1; next }
    $1 == "module" || $1 == "kept" || $1 == "pending" { skip = ($1 == "pending" && ($2 in en)) } !skip { print }'
  [ -n "$UNDO_DIR" ] && git -C "$TGT" show :process/MODULES > "$UNDO_DIR/rec" 2>/dev/null || return 1   # return-class: predicate
  [ "$(awk "$strip" "$UNDO_DIR/rec" "$UNDO_DIR/rec")" = "$(awk "$strip" "$TGT/process/MODULES" "$TGT/process/MODULES" 2>/dev/null)" ]
}
# undo_mod_wrote — each path a `pending` section of an enabled module names and that holds what its row says: what a run of an
# upgrade, this one or an earlier one, wrote there.
undo_mod_wrote() {
  local mn kind sha p
  while IFS= read -r mn; do
    [ -n "$mn" ] || continue
    while read -r kind sha p _; do
      [ -n "$kind" ] && [ -f "$TGT/$p" ] && [ ! -L "$TGT/$p" ] || continue
      if [ "$kind" = file ]; then [ "$(_kit_mod_sha "$TGT/$p")" = "$sha" ] || continue
      else kit_mod_upgrade_own_work "$p" || continue; fi
      printf '%s\n' "$p"
    done < <(kit_mod_pending_rows "$mn")
  done < <(printf '%s' "$MOD_LIVE")
}
undo_cmd() {
  local p ours="" added="" left="" tracked wrote news had modw kits
  tracked="$NL$(git -C "$TGT" -c core.quotePath=false ls-files)$NL"
  modw="$NL$(undo_mod_wrote)$NL"
  wrote="$modw$(undo_record_ours && echo process/MODULES; printf '%s\n' ${WRITE[@]+"${WRITE[@]}"} ${MOD_WRITE_PATHS[@]+"${MOD_WRITE_PATHS[@]}"})$NL"
  news="$NL$(printf '%s\n' ${ADDED[@]+"${ADDED[@]}"} ${MOD_NEW[@]+"${MOD_NEW[@]}"})$NL"
  # what the project had before: the files the old kit shipped that this upgrade changes, those this run replaces, and the enabled modules'
  had="$NL$( { printf '%s\n' ${WRITE[@]+"${WRITE[@]}"}
      [ ! -f "$OLD_MAN" ] || printf '%s\n' "$JOINED" | awk -F'\t' '$2 != "-" && $3 != "" && $2 != $3 { print $1 }'
      printf '%s' "$MOD_LIVE" | while IFS= read -r p; do _kit_mod_rows_of "$p" module; done | awk '{ print $3 }'; } )$NL"
  kits="$had$(printf '%s\n' "$JOINED" | cut -f1)${NL}process/MODULES$NL"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    case "$wrote" in *"$NL$p$NL"*) ;; *) made_here "$p" && ! git -C "$TGT" show ":$p" 2>/dev/null | kit_mb_any - || {
      case "$kits" in *"$NL$p$NL"*) [ ! -e "$TGT/$p" ] || left="$left    $p$NL" ;; esac; continue; } ;; esac
    ours="$ours $(kit_shq "$p")"
  done < <(git -C "$TGT" -c core.quotePath=false diff --name-only 2>/dev/null)
  while IFS= read -r p; do
    [ -n "$p" ] && [ -f "$TGT/$p" ] && [ ! -L "$TGT/$p" ] || continue
    case "$tracked" in *"$NL$p$NL"*) continue ;; esac
    case "$news$modw" in *"$NL$p$NL"*) ;; *) made_here "$p" || continue ;; esac
    case "$news" in *"$NL$p$NL"*) ;; *) case "$had" in *"$NL$p$NL"*) left="$left    $p$NL"; continue ;; esac ;; esac
    if [ "$p" = scripts/lib/config-lib.sh ] && grep -qF 'lib/config-lib.sh' "$TGT/scripts/config.sh" 2>/dev/null; then
      case "$ours " in *" scripts/config.sh "*) ;; *) left="$left    $p$NL"; continue ;; esac
    fi
    added="$added $(kit_shq "$p")"
  done < <( { printf '%s' "$news$modw$had"
      [ ! -f "$OLD_MAN" ] || printf '%s\n' "$JOINED" | awk -F'\t' '$1 != "" && $2 != "-" && $3 == "" { print $1 }'; } | LC_ALL=C sort -u )
  printf '  cd %s' "$(kit_sq "$TGT")"
  [ -z "$ours" ] || printf ' && git checkout --%s' "$ours"
  [ -z "$added" ] || printf ' && rm -f --%s' "$added"
  printf " && rm -rf -- '%s' '%s' '%s'" "$STAGE_DIR" "$UPGRADE_CHECKLIST" "$UPGRADE_CHECKLIST.new"
  [ -z "$left" ] || printf '\n%s\n%s' "  It leaves these as they are, because each may hold a change of the project's own, or git has no copy of it to put back; look at each:" "${left%"$NL"}"
}
fail_write() {
  scratch_on_exit; UNDO_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kit-upgrade-undo.XXXXXX" 2>/dev/null)" || UNDO_DIR=""
  kit_refuse 1 upgrade-write-failed \
    "Error: could not write $1. This run had written $N_WROTE of ${#WRITE[@]} kit file(s) before it stopped, and may have written module files, staged copies and the record; the tree is part-written (git -C $(kit_shq "$TGT") status lists it)." \
    "Next: fix the write failure, then run this again: it takes a file already written as done and finishes the rest. To undo instead, run this, which puts back each file the run replaced and removes each it added:" \
    "$(undo_cmd)"
}
# A run whose only work is an enabled module's record (another version than the kit holds, or a `pending` section) has
# no file to merge and nothing to check: it writes the record and stops, with no checklist, no staging and no --finish.
# A module with uncommitted changes under a placed path (a file, or the block it adds to one) takes the full path, whose
# Next names the whole diff. The record moves in one write per module, so a kill leaves each module's old record or its
# new one, and the run again finishes the rest.
REC_UNCOMMITTED=""
if [ "$CUR_V" = "$NEW_V" ] && [ "$total" -eq 0 ] && [ "${#WRITE[@]}" -eq 0 ] && [ "$MOD_N_WRITE" -eq 0 ] \
   && [ "$(( ${#ADDED[@]} + ${#REPLACED[@]} ))" -eq 0 ]; then
  while IFS= read -r mn; do
    [ -n "$mn" ] || continue
    rec_paths=()
    while IFS="$(printf '\t')" read -r rk rp _ rs; do
      [ -n "$rp" ] || continue
      if [ "$rk" = block ]; then
        # a file the module only adds a block to: only a change to the block's own lines is the module's
        [ -z "$(cd "$TGT" && git status --porcelain --untracked-files=all -- ":(literal)$rp" 2>/dev/null)" ] \
          || ! kit_mod_block_changed "$rp" "$mn" "$rs" || REC_UNCOMMITTED=1
      else
        rec_paths+=(":(literal)$rp")
      fi
    done < "$MODTMP/up-$mn/plan"
    [ "${#rec_paths[@]}" -gt 0 ] || continue
    [ -n "$REC_UNCOMMITTED" ] || [ -z "$(cd "$TGT" && git status --porcelain --untracked-files=all -- "${rec_paths[@]}" 2>/dev/null)" ] || REC_UNCOMMITTED=1
  done <<MODNAMES_EOF
$MOD_REC_NAMES
MODNAMES_EOF
  if [ -z "$REC_UNCOMMITTED" ]; then
    rec_pend=""
    while IFS= read -r mn; do
      [ -n "$mn" ] || continue
      ! kit_mod_is_pending "$mn" || rec_pend="$rec_pend$mn "
      if ! { kit_mod_upgrade_apply "$mn" && kit_mod_upgrade_stage_record "$mn" "$MODTMP/records" \
             && kit_mod_upgrade_finish_record "$mn" "$MODTMP/records"; }; then
        kit_refuse 1 upgrade-write-failed \
          "Error: could not write the record of module $mn in $TGT/$KIT_MOD_STATE_REL. Only that file was touched (a stray process/MODULES.kit-mod-new may be left, and a run again removes it), and a module before this one may already have its record moved." \
          "Next: fix the write failure (permissions, free space under $TGT/process/), then run this again; there is nothing to undo."
      fi
    done <<MODNAMES_EOF
$MOD_REC_NAMES
MODNAMES_EOF
    echo "kit-upgrade: $TGT already runs kit $NEW_V and the kit has changed nothing since this version; moved the record of enabled module(s) $(printf '%s' "$MOD_REC_NAMES" | tr '\n' ' ' | sed 's/ *$//') to the version this kit holds${rec_pend:+, and cleared the pending section of $(printf '%s' "$rec_pend" | sed 's/ *$//')} ($KIT_MOD_STATE_REL)."
    echo "  No checklist was written and nothing is staged."
    echo
    echo "Nothing is committed. Next: commit $KIT_MOD_STATE_REL through your own board and gates."
    exit 0
  fi
fi
MOD_NEW=()   # the module files that are not here yet: this run adds them, so the undo removes them
for p in ${MOD_WRITE_PATHS[@]+"${MOD_WRITE_PATHS[@]}"}; do [ -e "$TGT/$p" ] || [ -L "$TGT/$p" ] || MOD_NEW+=("$p"); done
for p in ${WRITE[@]+"${WRITE[@]}"}; do put "$(write_src "$p")" "$TGT/$p" || fail_write "$p"; N_WROTE=$((N_WROTE + 1)); done
# The enabled modules' files, and their record.
while IFS= read -r mn; do
  [ -n "$mn" ] || continue
  kit_mod_upgrade_apply "$mn" || fail_write "a file of module $mn"
done <<MODNAMES_EOF
$MOD_LIVE
MODNAMES_EOF
mkdir -p "$ST/files" || fail_write "$STAGE_DIR/"
for l in ${PK_MOVED[@]+"${PK_MOVED[@]}"} ${PK_PART[@]+"${PK_PART[@]}"}; do
  mkdir -p "$ST/moved" && cp "$PKD/${l%%|*}.slim" "$ST/moved/${l%%|*}.paths" || fail_write "$STAGE_DIR/moved/${l%%|*}.paths"
done
for l in ${PK_UNDET[@]+"${PK_UNDET[@]}"}; do
  mkdir -p "$ST/$PK_DIR" && cp "$SRC/$PK_DIR/${l%%|*}.$PK_EXT" "$ST/$PK_DIR/${l%%|*}.$PK_EXT" || fail_write "$STAGE_DIR/$PK_DIR/${l%%|*}.$PK_EXT"
done
for p in ${MERGE[@]+"${MERGE[@]}"}; do put "$(new_src "$p")" "$TGT/$(staged_rel "$p")" || fail_write "$(staged_rel "$p")"; done
# What each merge target held when its item was staged: --finish refuses an item marked done (any mark but `[k]`) whose target still holds it.
if [ -n "$(st_sha /dev/null)" ]; then
  { for p in ${MERGE[@]+"${MERGE[@]}"}; do
      if [ -f "$TGT/$p" ] && [ ! -L "$TGT/$p" ]; then printf '%s  %s\n' "$(st_sha "$TGT/$p")" "$p"; else printf -- '-  %s\n' "$p"; fi
    done; } > "$ST/$STAGED_MERGE_SHAS" || fail_write "$STAGE_DIR/$STAGED_MERGE_SHAS"
fi
MOD_STAGED=()
while IFS= read -r mn; do
  [ -n "$mn" ] || continue
  while IFS="$(printf '\t')" read -r a k t s r _ w; do
    [ "$a" = merge ] || continue
    mst="$(staged_mod_rel "$mn" "$t" "$s")"
    put "$r" "$TGT/$mst" || fail_write "$mst"
    MOD_STAGED+=("$mn|$t|$s|$w|$mst")
  done < "$MODTMP/up-$mn/act"
  kit_mod_upgrade_stage_record "$mn" "$ST/module-records" || fail_write "$STAGE_DIR/module-records/"
done <<MODNAMES_EOF
$MOD_LIVE
MODNAMES_EOF
put "$SRC/process/KIT-VERSION" "$ST/KIT-VERSION" && put "$NEW_MAN" "$ST/KIT-MANIFEST" || fail_write "$STAGE_DIR/KIT-VERSION"
# The new kit's notes and history, staged: --finish reads each Verify: command from these copies.
put "$SRC/process/KIT-RELEASE-NOTES.md" "$ST/$STAGED_NOTES" || fail_write "$STAGE_DIR/$STAGED_NOTES"
if [ -f "$SRC/process/KIT-RELEASE-HISTORY.md" ]; then
  put "$SRC/process/KIT-RELEASE-HISTORY.md" "$ST/$STAGED_HISTORY" || fail_write "$STAGE_DIR/$STAGED_HISTORY"
fi
# The key of each Action required item the checklist is about to carry: --finish runs the commands of these, and
# refuses a checklist that lost one.
{ for l in ${ACTION[@]+"${ACTION[@]}"} ${MOD_ACTION[@]+"${MOD_ACTION[@]}"}; do
    case "$l" in "Action required, ["*|"module "*", Action required, ["*) printf '%s\n' "${l%%:*}" ;; esac
  done; } > "$ST/$STAGED_ITEMS" || fail_write "$STAGE_DIR/$STAGED_ITEMS"
# Each live module's release notes, staged beside the core's: --finish reads their Verify: commands from these copies.
for l in ${MOD_NOTES[@]+"${MOD_NOTES[@]}"}; do
  put "$KIT_MOD_SRC/modules/${l%%|*}/${l#*|}" "$ST/$STAGED_MODULE_NOTES/${l%%|*}.kit-new" || fail_write "$STAGE_DIR/$STAGED_MODULE_NOTES/${l%%|*}.kit-new"
done
# The new kit's own scripts/lib/, staged so the landing checks are read from it at --finish too.
for p in "$SRC/scripts/lib/"*.sh; do
  [ -f "$p" ] || continue
  put "$p" "$ST/lib/$(basename "$p").kit-new" || fail_write "$STAGE_DIR/lib/$(basename "$p").kit-new"
done
lc_run

# A point of a module whose reader this project's copy of the kit lacks, asked once every file is in place.
while IFS= read -r mn; do
  [ -n "$mn" ] || continue
  blockers="$(kit_mod_upgrade_readers "$mn" | sed 's/^ *//' | tr '\n' ';' | sed 's/;$//; s/;/; /g')"
  [ -z "$blockers" ] || MOD_ACTION+=("module $mn adds to extension points whose readers this project's copy of the kit lacks, so its checks are placed and never run: $blockers; merge each file named (a merge item above, or the release's copy), then mark this")
done <<MODNAMES_EOF
$MOD_LIVE
MODNAMES_EOF

{
  echo "<!-- Written by scripts/kit-upgrade.sh; it and check-board.sh read this file. One item per line. -->"
  echo "# Kit upgrade: $CUR_V → $NEW_V"
  echo
  echo "target: $NEW_V"
  echo
  echo "Mark each item \`- [x]\` when it is done. An Action required item you cannot apply as written is"
  echo "a kit finding (process/MANUAL.md § Kit feedback, M3): record it, then mark the item."
  echo "A merge item whose file you mean to keep exactly as it is: mark it \`- [k]\` instead; --finish"
  echo "refuses any other mark on a file that was not changed."
  echo "An item ending \`Verify: <command>\` is checked by --finish: the command runs in this tree and must exit 0."
  # +H: without it an interactive bash reads a `!` inside double quotes as history, as zsh does, and runs nothing.
  echo "To run one yourself, start \`bash +H\`, paste it there, and leave with \`exit\`."
  if [ "${#MERGE[@]}" -gt 0 ]; then
    echo "Git can do a merge item three ways: process/KIT-RELEASE-NOTES.md § Or let git do step 3, \"One merge item\"."
  fi
  echo "Until every item is marked, keep this file committed: it is the upgrade's record for whoever"
  echo "comes next. Then \`./scripts/kit-upgrade.sh --finish --into .\` stamps process/KIT-VERSION,"
  echo "moves this file to process/upgrades/ and removes \`$STAGE_DIR/\`."
  if [ -n "$DEGRADED" ]; then
    echo
    echo "Every file the kit changed that differs here is a merge item, because $DEGRADED."
  fi
  if [ "$(( ${#ACTION[@]} + ${#MOD_ACTION[@]} ))" -gt 0 ]; then
    echo; echo "## Action required"; echo
    for l in ${ACTION[@]+"${ACTION[@]}"}; do echo "- [ ] $l"; done
    for l in ${MOD_ACTION[@]+"${MOD_ACTION[@]}"}; do echo "- [ ] $l"; done
  fi
  # AGENTS.md blocked beside a CLAUDE.md adapter: one move item, which absorbs CLAUDE.md's removal.
  migrate_claude=""
  for p in ${BLOCKED[@]+"${BLOCKED[@]}"}; do
    if [ "$p" = AGENTS.md ] && [ -e "$TGT/CLAUDE.md" ] && ! is_scaffold "$TGT/CLAUDE.md"; then
      migrate_claude=1
    fi
  done

  if [ "${#LC_REFUSED[@]}" -gt 0 ] || [ "${#LC_UNCHECKED[@]}" -gt 0 ] || [ "${#LC_BEHIND[@]}" -gt 0 ]; then
    echo; echo "## Open cards"; echo
    for l in ${LC_REFUSED[@]+"${LC_REFUSED[@]}"}; do
      IFS='|' read -r r_id r_col r_rules r_msg <<< "$l"
      echo "- [ ] open card $r_id ($r_col) — the new kit's landing checks would refuse it: $r_rules ($r_msg); fix the card, then mark this"
    done
    for l in ${LC_UNCHECKED[@]+"${LC_UNCHECKED[@]}"}; do
      IFS='|' read -r r_id r_col r_why <<< "$l"
      case "$r_why" in
        "its card names no branch") r_act="there is nothing to check by hand: mark this" ;;
        *) r_act="check it by hand before it lands, then mark this" ;;
      esac
      echo "- [ ] open card $r_id ($r_col) — the new kit's landing checks did not run on it: $r_why; $r_act"
    done
    for l in ${LC_BEHIND[@]+"${LC_BEHIND[@]}"}; do
      IFS='|' read -r r_id r_col r_br <<< "$l"
      echo "- [ ] open card $r_id ($r_col) — its branch $r_br does not contain the trunk, so it carries the scripts and hooks this project had before the upgrade; its owner brings the trunk into it before it is switched to where the hooks run, or it is reviewed from a worktree (the merge is the owner's, not this upgrade's); tell the owner, then mark this"
    done
  fi

  MERGE_ITEMS=0   # the merge items the checklist carries: a deleted add-on's directory is one, however many files it stages
  if [ "$(( ${#MERGE[@]} + ${#REMOVED[@]} + ${#BLOCKED[@]} + ${#TPL_CHANGED[@]} + ${#PK_MOVED[@]} + ${#PK_UNDET[@]} + ${#PK_PART[@]} + MOD_N_MERGE + MOD_N_REMOVED ))" -gt 0 ]; then
    echo; echo "## Files"; echo
    i=0; GRP_DIRS=""; GRP_N=""
    while [ "$i" -lt "${#MERGE[@]}" ]; do
      g="$(removed_addon_dir "${MERGE[$i]}")"
      if [ -n "$g" ]; then
        # A file of an add-on whose directory this project deleted: one item for the directory, not one for each file.
        case "
$GRP_DIRS
" in *"
$g
"*) ;; *) GRP_DIRS="${GRP_DIRS:+$GRP_DIRS
}$g" ;; esac
        i=$((i + 1)); continue
      fi
      echo "- [ ] merge ${MERGE[$i]} — ${MERGE_WHY[$i]}$(merge_keep "${MERGE[$i]}"); the new copy is $(staged_rel "${MERGE[$i]}")"
      MERGE_ITEMS=$((MERGE_ITEMS + 1))
      i=$((i + 1))
    done
    while IFS= read -r g; do
      [ -n "$g" ] || continue
      MERGE_ITEMS=$((MERGE_ITEMS + 1))
      n_g=0; i=0
      while [ "$i" -lt "${#MERGE[@]}" ]; do
        [ "$(removed_addon_dir "${MERGE[$i]}")" = "$g" ] && n_g=$((n_g + 1))
        i=$((i + 1))
      done
      echo "- [ ] merge $g/ — this project removed this add-on's directory, and the kit changed or added $n_g file(s) in it; keep it removed, or merge the new copies under $STAGE_DIR/files/$g/ (each ends in .kit-new) for any you want"
    done <<GRP_EOF
$GRP_DIRS
GRP_EOF
    # Printed only where an item above says so: a refused file may hold no stamp, or be no merge item at all.
    unrebuilt=""
    for l in ${MERGE_WHY[@]+"${MERGE_WHY[@]}"}; do case "$l" in "the old shipped copy cannot be rebuilt"*) unrebuilt=1 ;; esac; done
    [ -z "$unrebuilt" ] || echo "- [ ] for each merge item above whose old shipped copy could not be rebuilt: diff this project's file against its new copy, keep only your own lines in the new copy (leave <PREFIX> and <trunk> as written), save it as the project's file, and tick the item; --finish checks only that no role document or template still reads <your prefix>-NNN, not the trunk"
    for l in ${MOD_STAGED[@]+"${MOD_STAGED[@]}"}; do
      IFS='|' read -r mn t s w mst <<< "$l"
      echo "- [ ] merge $t$([ "$s" = - ] || echo " (block, slot $s)") — module $mn: $w; the module's new copy is $mst"
    done
    while IFS= read -r mn; do
      [ -n "$mn" ] || continue
          while IFS="$(printf '\t')" read -r a k t s _ _ w; do
        [ "$a" = removed ] || continue
        echo "- [ ] removed upstream: $t$([ "$s" = - ] || echo " (block, slot $s)") — module $mn: $w"
      done < "$MODTMP/up-$mn/act"
    done <<MODNAMES_EOF
$MOD_LIVE
MODNAMES_EOF
    for l in ${PK_MOVED[@]+"${PK_MOVED[@]}"}; do
      IFS='|' read -r mv_n mv_total mv_slim mv_keep mv_mod mv_new <<< "$l"
      mv_keepnames="$(awk 'NR <= 4 { printf "%s%s", (NR > 1 ? ", " : ""), $0 } NR == 5 { printf ", and more" }' "$PKD/$mv_n.keep" 2>/dev/null)"
      if [ -n "$mv_mod" ]; then mv_what="a module the kit now ships in $PK_DIR/$mv_n.$PK_EXT and reads from there; a loose copy under modules/ is read first, so it shadows the pack until it is removed"
      else mv_what="files the kit now ships inside $PK_DIR/$mv_n.$PK_EXT"; fi
      echo "- [ ] files moved into a pack: $mv_total files this project holds are $mv_what. Nothing was deleted, and your copies are kept and upgraded by the same rules (replaced when as the old kit shipped them, never over your own edit).$([ "$mv_new" -eq 0 ] || echo " The $mv_new file(s) new in this release were written beside them, and are on the same list.") $(if [ "$mv_slim" -gt 0 ]; then echo "To slim the tree now, before --finish: \`xargs git rm -qf -- < $STAGE_DIR/moved/$mv_n.paths\` removes the $mv_slim files that are byte-equal to the pack's$([ "$mv_keep" -eq 0 ] || echo ", and keeps the $mv_keep you edited ($mv_keepnames), which stay this project's own")$([ -z "$mv_mod" ] || echo "; with them gone the module is read from the pack"). To bring the files back afterwards: \`./scripts/pack.sh unpack $mv_n\`$([ "$mv_n" != selftest ] || [ "$mv_keep" -eq 0 ] || echo ". Slimmed with the edited ones kept, the pack is partly unpacked, and --finish refuses the self-test item's check until that unpack")"; else echo "Nothing to slim: every one of them differs from the pack's ($mv_keepnames), so each stays this project's own."; fi)"
    done
    for l in ${PK_PART[@]+"${PK_PART[@]}"}; do
      IFS='|' read -r pt_n pt_here pt_all pt_slim pt_new <<< "$l"
      echo "- [ ] pack partly unpacked: this project held $pt_here of the $pt_all files of $PK_DIR/$pt_n.$PK_EXT before this upgrade, so only part of what the pack carries is on disk (\`./scripts/pack.sh verify $pt_n\` says so, and a self-test whose case list and files disagree refuses to run). The files you hold are upgraded by the usual rules$([ "$pt_new" -eq 0 ] || echo "; the $pt_new file(s) new in this release were not written"). $(if [ "$pt_slim" -gt 0 ]; then echo "Make it whole one way or the other: \`./scripts/pack.sh unpack $pt_n\` writes every missing file and keeps yours, or slim it again: \`xargs git rm -qf -- < $STAGE_DIR/moved/$pt_n.paths\` removes the $pt_slim file(s) that are as the kit ships them$([ "$pt_here" -le "$pt_slim" ] || echo " and keeps the $((pt_here - pt_slim)) you edited, so the pack stays partly unpacked")"; else echo "To make it whole: \`./scripts/pack.sh unpack $pt_n\` writes every missing file and keeps yours"; fi)"
    done
    for l in ${PK_UNDET[@]+"${PK_UNDET[@]}"}; do
      IFS='|' read -r un_n un_c <<< "$l"
      un_names="$(awk 'NR <= 4 { printf "%s%s", (NR > 1 ? ", " : ""), $0 } NR == 5 { printf ", and more" }' "$PKD/$un_n.undet" 2>/dev/null)"
      echo "- [ ] files in a pack this project does not hold: the kit ships $un_c files in $PK_DIR/$un_n.$PK_EXT that are not in this tree ($un_names) and were not added, because this project's own copy of the old pack cannot be read (it was edited, or deleted and committed), so a file it deleted cannot be told from one that is new. If you want them, in this order: \`cp $STAGE_DIR/$PK_DIR/$un_n.$PK_EXT $PK_DIR/$un_n.$PK_EXT\` (the kit's pack, which the merge item for the pack above stages too) and then \`./scripts/pack.sh unpack $un_n\`, which writes the missing files and touches none you hold"
    done
    for p in ${REMOVED[@]+"${REMOVED[@]}"}; do
      if [ "$p" = CLAUDE.md ] && [ -n "$migrate_claude" ]; then
        continue   # folded into the AGENTS.md migration item below
      fi
      changed=""
      for q in ${REMOVED_CHANGED[@]+"${REMOVED_CHANGED[@]}"}; do [ "$q" = "$p" ] && changed=1; done
      must="$(must_delete_for "$p")"
      if [ -n "$must" ]; then
        vsay=""; [ "${must##*|}" != 1 ] || vsay="; its Verify: line fails while it stays"
        echo "- [ ] removed upstream: $p — the new kit no longer ships it, and its release notes require it deleted (Action required ${must%|*}): delete it${changed:+ (this project changed it; the entry says it goes anyway)}$vsay"
      elif [ -n "$changed" ]; then
        echo "- [ ] removed upstream: $p — the new kit no longer ships it, and this project changed it, so it is this project's own now: keep it, or delete it if nothing uses it"
      else
        echo "- [ ] removed upstream: $p — the new kit no longer ships it; delete it, or keep it as this project's own"
      fi
    done
    for p in ${BLOCKED[@]+"${BLOCKED[@]}"}; do
      if [ "$p" = AGENTS.md ] && [ -n "$migrate_claude" ]; then
        echo "- [ ] move your adapter onto the new name: \`git mv -f CLAUDE.md AGENTS.md\` — the kit's files now name AGENTS.md as the adapter, and it is the file every harness reads; until then your current AGENTS.md is kept"
      else
        tpl_words="$(tpl_say "$p")"
        echo "- [ ] kept, not replaced: $p — the new kit ships this as day-one scaffolding, and this project is past day one; your own copy is kept${tpl_words:+; $tpl_words}"
        [ -z "$tpl_words" ] || tpl_told="${tpl_told:-}|$p|"
      fi
    done
    for l in ${TPL_CHANGED[@]+"${TPL_CHANGED[@]}"}; do
      case "${tpl_told:-}" in *"|${l%%|*}|"*) continue ;; esac   # said on its "kept, not replaced" item above
      echo "- [ ] your own ${l%%|*}, which no upgrade writes: ${l#*|}"
    done
  fi
} > "$CL.new" && mv "$CL.new" "$CL" || fail_write "$UPGRADE_CHECKLIST"
# The checklist is on disk: the merge items are written down, so the modules' rows and versions may move.
finish_module_records quiet

echo "kit-upgrade: $TGT, kit $CUR_V → $NEW_V (staged; process/KIT-VERSION is unchanged)."
echo "  replaced ${#REPLACED[@]}, added ${#ADDED[@]}, already current $n_current, unchanged upstream (kept as you have them) $n_kept"
[ -z "$NO_INSTALLER" ] || echo "  not added: install-kit.sh, which only puts a kit into a folder that has none"
[ "${#UNS_STAMPED[@]}" -eq 0 ] || echo "  stamped by an older kit-init.sh and put back to the kit's copy, with the project's values kept in scripts/config.sh and process/ROLES: ${#UNS_STAMPED[@]}"
[ -z "$LM_STATE" ] || echo "  the model ladder: $LM_N row(s) moved from $LM_ORCH to $LM_HOME$( [ "$LM_STATE" = other ] && printf ' (this project already held that file: nothing was written there)' ); the role doc $( [ "$LM_ROLE" = proven ] && printf 'was replaced' || printf 'is a merge item' )"
uns_stamped="$(printf '%s' "$UNS_REFUSED_N" | awk -F"$TAB" 'NF && $3 != "plain"')"   # the refused files that hold a stamp: a file with none is the project's own edit, not counted here
[ -z "$uns_stamped" ] || echo "  stamped files that could not be shown to hold only stamps, left as they are: $(printf '%s\n' "$uns_stamped" | awk 'NF { n++ } END { print n+0 }') ($(printf '%s\n' "$uns_stamped" | awk -F"$TAB" 'NF { n++; if (n <= 4) printf "%s%s", (n > 1 ? ", " : ""), $1; else if (n == 5) printf ", and more" }')) (each is a merge item when the kit changed it)"
echo "  to merge $MERGE_ITEMS (new copies in $STAGE_DIR/files/), removed upstream ${#REMOVED[@]}, Action required ${#ACTION[@]}"
[ "${#BLOCKED[@]}" -eq 0 ] || echo "  kept, not replaced (this project is past the kit's day-one scaffolding there) ${#BLOCKED[@]}"
[ -z "$MOD_NAMES" ] || echo "  enabled modules ($(printf '%s' "$MOD_NAMES" | tr '\n' ' ' | sed 's/ *$//')): written $MOD_N_WRITE, to merge $MOD_N_MERGE, no longer placed $MOD_N_REMOVED, checklist items ${#MOD_ACTION[@]}"
[ -z "$DEGRADED" ] || echo "  every file the kit changed that differs here is a merge item, because $DEGRADED."
if [ "$LC_CARDS" -gt 0 ]; then
  echo "  open cards and in-flight slices: $LC_CARDS read, ${#LC_REFUSED[@]} the new kit's landing checks would refuse, ${#LC_UNCHECKED[@]} not checkable"
  lc_report
fi
# The contract defers a script change under a leg that is mid-card (process/contracts/kit-upgrade.md § 2). The run does not refuse, since
# staging it in a worktree makes the write harmless there; it says so where the person is reading.
n_flight=0; n_scripts=0
for p in "$TGT"/progress/in_progress/*.md "$TGT"/progress/dev_complete/*.md; do [ -f "$p" ] && n_flight=$((n_flight + 1)); done
for p in ${WRITE[@]+"${WRITE[@]}"}; do case "$p" in scripts/*) n_scripts=$((n_scripts + 1)) ;; esac; done
[ "$n_flight" -eq 0 ] || [ "$n_scripts" -eq 0 ] \
  || echo "  note: $n_flight card(s) are in in_progress/ or dev_complete/ and this run wrote $n_scripts file(s) under scripts/ in $TGT. The contract defers a script change under a card in flight; staging the upgrade in a worktree (process/UPGRADE-SEAT.md) keeps the write off the checkout those cards run in."
[ "$LC_TODO" -eq 0 ] || echo "  todo/ cards not read: $LC_TODO (no branch to check; each is judged at its own landing)"
echo
echo "Nothing is committed. Next:"
echo "  1. Review: git -C $(kit_shq "$TGT") status; git -C $(kit_shq "$TGT") diff"
echo "  2. Commit it — $UPGRADE_CHECKLIST and $STAGE_DIR/ included — through your own board and gates, and move no card until it is pushed (process/UPGRADE-SEAT.md has the route that lands it from a worktree)."
echo "  3. Work through $UPGRADE_CHECKLIST, marking each item \"- [x]\"."
echo "  4. $(kit_shq "$TGT/scripts/kit-upgrade.sh") --finish --into $(kit_shq "$TGT")"
echo "     Then commit that too."
exit 0
