#!/usr/bin/env bash
# KIT-CLASS: KIT — ad hoc metadata commits, routed the way move-issue.sh routes board moves. See process/EXTRACTION.md.
# Land a hand-made metadata edit — a register entry, a PRD, a dev/ record, an issue body's
# Handoff-to-QA section — on the trunk from WHEREVER your checkout sits, including a linked
# worktree on a branch of its own. It never commits in your checkout.
#
# The code-vs-metadata rule (process/MANUAL.md § The code-vs-metadata rule) sends metadata
# commits direct to the trunk. This script is that route from a linked worktree that is NOT on the
# trunk ref: it reads the named paths' CURRENT CONTENT out of your checkout, writes that content
# into the standing kanban worktree (already synced to the trunk tip), and commits + pushes there,
# the machinery move-issue.sh uses for a board move, for any metadata path instead of only progress/.
#
# YOUR CHECKOUT AFTER A LANDING: in the MAIN checkout, a copy that holds exactly what landed is cleared when the fast-forward
# follows (the move machinery's kwt__clear_landed_copies, which reads that checkout only, says so in a Note). A copy of a path your checkout's HEAD lacks that holds exactly the
# blob this landing pushed (untracked, or staged as that blob) is removed whether or not a fast-forward follows, one line a
# path, because the only route that would clear it there stages it (kwt__clear_absent_copies). Any other edited or untracked
# copy stays, named in a Note that says whether it is exactly what landed, and a later `git pull --ff-only` is refused for it until you discard it: `git checkout -- <path>`, or delete
# the file if it was untracked.
#
# Usage:
#   ./scripts/register-commit.sh --role <R> --message "..." <path>... [--delete] [--discard-dirty]
#
#   Exit status: 0 done; 1 refused (the refusal names its Next:); 2 a usage error, no <path> included.
#
#   <R> = @ROLE_SET@
#
#   --message   The commit subject. The script prefixes `[<R>] ` unless the message already begins
#               with the tag `[<R>]`; a tag followed by `:` or by no space is still that tag, and the
#               subject lands with it once and a space after it (`[PM]: x` lands as `[PM] x`). A
#               message beginning with another role's tag is refused.
#
#   <path>...   One or more paths, relative to your checkout's root, whose CURRENT ON-DISK
#               CONTENT (tracked or not, staged or not — this reads the working tree, not the
#               index) is what lands, with an executable bit you changed since your HEAD's
#               merge base with the trunk (the file's, or one you staged with git add --chmod;
#               the index's under core.fileMode=false). A path absent from your checkout but
#               present on the trunk is REFUSED unless the call passes --delete. Every path must
#               be metadata: a CODE path is refused (below).
#
# --delete    Takes every named path that is absent from your checkout as a deletion from the
#              trunk, and prints a `Deleted:` line naming them. Without it such a path is refused,
#              because a checkout cut before the trunk gained a file lacks it too. A card moved
#              between progress/ columns is refused with or without it: the board mover makes that move.
#
# --discard-dirty   If the kanban worktree holds uncommitted tracked changes (a half-applied
#                    prior op), discard them instead of aborting. Mirrors move-issue.sh's flag;
#                    read its warning before using it — the worktree is shared between lanes.
#
# What it will NOT do:
#   - It will not land a CODE path (exit 1, refusal register-code-path, nothing changed): a path
#     of the call that matches an entry of CODE_GLOBS in the trunk's scripts/config.sh (scripts/config.sh itself is exempt: the declaration lives there). Code lands
#     through a branch and ./scripts/finish-pr.sh; this script is the route for metadata, and the
#     pre-commit hook (scripts/githooks/pre-commit) makes the same split for a bare `git commit`.
#     Where CODE_GLOBS is not declared (a project that has not said what its code is) nothing can
#     be told apart and the call lands, with one NOTE: line saying so; a declaration of none on
#     purpose (# DECLARED EMPTY) says nothing.
#   - It will not invent content: a path that does not exist ANYWHERE (not in your checkout, not
#     on the trunk) is refused rather than silently skipped. Every path is checked before any is
#     staged, so a refusal leaves the kanban worktree as it found it.
#   - It will not land through a symbolic link (exit 1, nothing changed): a path that is one, or passes
#     through one, in your checkout (register-path-is-link) or on the trunk (register-path-through-link).
#   - It will not delete what you did not say to delete (exit 1, refusal register-path-absent, nothing
#     changed): a path your checkout lacks and the trunk holds. Bring the trunk's copy into your checkout
#     and re-apply your edit, or pass --delete if removing it is meant. A card present under another
#     progress/ column in the same call is a move, refused as register-card-column-move whatever the
#     flag: move it with move-issue.sh. A rename inside one column names both paths and passes --delete.
#   - It will not land while the local trunk holds commits its remote lacks (exit 1, refusal
#     trunk-ahead, or trunk-diverged when the remote also holds commits the local trunk lacks;
#     nothing changed): a landing goes on the remote's tip beside them. Push them, or merge the
#     remote's trunk in and push, as the refusal's Next: says, then run it again. A trunk only
#     behind its remote, or equal to it, lands as usual.
#   - It will not land a STALE copy (exit 1, refusal register-checkout-stale, nothing changed on the
#     trunk): a path whose trunk copy gained a line that your file lacks, counted from the copy your
#     file derives from (the one this checkout last landed, the merge-base's or its HEAD copy, whichever
#     your file differs from least; where two differ equally, only a line the last landing added may be
#     the one missing). A template blank you filled in a card that changed column since is not such a
#     line. Run it from a checkout at the trunk tip, or bring the trunk's copy in and
#     re-apply your edit. It does not catch a line the trunk REMOVED that your copy keeps, or a path you
#     delete whole with --delete; where your checkout shares no history with the trunk and has landed
#     nothing, it says on stderr that the guard did not run.
#   - It will not land a second copy of a card (exit 1, refusal register-card-moved): a new
#     `progress/**/<ID>-*.md` path while the trunk holds that id at another path. Make the edit in the
#     trunk's copy. A landing that also deletes the old path in the same folder (--delete) is a rename and lands.
#   - It will not land a register entry that cites an answer the trunk lacks (exit 1, refusal
#     register-cites-unlanded-answer, nothing changed): a declared register path (REGISTERS in
#     scripts/check-board.sh) whose landing adds a line naming a question file in the project's question
#     channel, when a point the line cites (`<path>#P<n>`, every point for the bare path:
#     process/contracts/ask.md § 5) reads answered in your checkout and not on the trunk (§ 5a), and the
#     file is not among the paths. Add the question file to the same call: the answer lands, as given, with
#     the entry that cites it.
#
# Examples:
#   ./scripts/register-commit.sh --role PM --message "<PREFIX>-014: record D-NN answered" \
#     requirements/DECISIONS.md
#   ./scripts/register-commit.sh --role Dev --message "<PREFIX>-014: Handoff to QA notes" \
#     progress/dev_complete/<PREFIX>-014-slug.md
#
#   The `--role` value above IS AN EXAMPLE VALUE: this tree accepts the set rendered at `<R> =`,
#   which process/EXTRACTION.md § 2.4 locates. Substitute one of yours.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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

# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"

# shellcheck source=lib/glob-array.sh
. "$SCRIPT_DIR/lib/glob-array.sh"

# shellcheck source=lib/role-set.sh
[ -r "$SCRIPT_DIR/lib/role-set.sh" ] && . "$SCRIPT_DIR/lib/role-set.sh"

# ── THE PROGRESS RECORD — OPTIONAL (process/contracts/progress-record.md), same guard shape
#    move-issue.sh uses: absent, every call is a no-op.
# shellcheck source=lib/progress-record.sh
if [ ! -r "$SCRIPT_DIR/lib/progress-record.sh" ] || ! . "$SCRIPT_DIR/lib/progress-record.sh" \
   || ! command -v kit_progress >/dev/null 2>&1; then
  kit_progress() { :; }
fi

usage() {   # the path is an ARGUMENT — see lib/usage.sh
  local roles tok='@ROLE_SET@'
  if command -v kit_role_display >/dev/null 2>&1; then
    roles="$(kit_role_display "$SCRIPT_DIR/.." || true)"
  fi
  [ -n "${roles:-}" ] \
    || roles='as declared in scripts/githooks/commit-msg (ROLE_PREFIXES) — scripts/lib/role-set.sh is absent, so not listed'
  kit_usage "${BASH_SOURCE[0]}" | ROLE_SET_DISPLAY="$roles" awk -v t="$tok" '
    { i = index($0, t)
      if (i) print substr($0, 1, i-1) ENVIRON["ROLE_SET_DISPLAY"] substr($0, i + length(t))
      else   print }'
}

# --help ALWAYS SUCCEEDS, in any position, before any argument is interpreted.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

ROLE=""; MSG=""; PATHS=(); DELETE=""
# need_val — byte-identical to every other script's copy (process/EXTRACTION.md § 2.4-adjacent).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

while [ $# -gt 0 ]; do
  case "$1" in
    --role) need_val "$@"; ROLE="$2"; shift 2 ;;
    --message) need_val "$@"; MSG="$2"; shift 2 ;;
    --discard-dirty) KWT_DISCARD_DIRTY=true; shift ;;
    --delete) DELETE=1; shift ;;
    -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) PATHS+=("$1"); shift ;;
  esac
done

[ -n "$MSG" ]  || { echo "Error: --message is required." >&2; usage >&2; exit 2; }
[ ${#PATHS[@]} -gt 0 ] || { echo "Error: at least one <path> is required." >&2; usage >&2; exit 2; }

# A PATH IS RELATIVE TO THE CHECKOUT'S ROOT, STAYS INSIDE IT, AND HAS NO `.` PART OR `//`. One that climbs
# out (a `..` part) or starts at `/` would be copied to a place outside the kanban worktree before git
# refused it; one with a `.` part or a `//` names a file the guards below compare as typed, so
# `./progress/…` or `progress//…` would pass a check the plain spelling fails. Refused, not rewritten.
# A spelling that differs in letter case is judged against the trunk's tree, after the sync (below).
for rel in "${PATHS[@]}"; do
  case "$rel" in
    *[[:cntrl:]]*)
      kit_refuse 1 register-path-control-character \
        "Error: a path of this call has a control character (a newline or tab, say) in its name, which the checks below cannot compare. Nothing was changed." \
        "Next: name board paths without control characters (rename the file, or leave it out of the call) and re-run." ;;
  esac
  case "/${rel%/}/" in
    //*|*/../*)
      kit_refuse 1 register-path-outside-project \
        "Error: '$rel' is not a path inside the project — it starts at / or has a '..' part. Nothing was changed." \
        "Next: name the path relative to your checkout's root, without '..', and re-run." ;;
    *//*|*/./*)
      kit_refuse 1 register-path-not-canonical \
        "Error: '$rel' is not spelled canonically — it has a '.' part or a '//', and the checks below compare paths as typed, so another spelling of a guarded path would skip them. Nothing was changed." \
        "Next: name the path from your checkout's root with single slashes and no '.' part (progress/todo/<card>.md, not ./progress/todo/<card>.md) and re-run." ;;
  esac
done

# Derived by lib/role-set.sh kit_role_resolve; this literal is only its shipped default (the project's set is process/ROLES; see
# there) — SAME SHAPE move-issue.sh uses, validated BEFORE the worktree is touched: an
# unvalidated role would otherwise reach the commit subject and the hook would reject it
# mid-operation, after the kanban worktree already holds the change.
ROLE_SET_DEFAULT='PM|Dev|QA|Refactorer|UIDesigner|Orchestrator|Architect'
if command -v kit_role_resolve >/dev/null 2>&1; then
  kit_role_resolve "$SCRIPT_DIR/.." "$ROLE_SET_DEFAULT"
else
  KIT_ROLE_SET="$ROLE_SET_DEFAULT"
  KIT_ROLE_SRC="THE KIT'S FALLBACK SET — scripts/lib/role-set.sh is absent, so this project's declared set could not be read"
  KIT_ROLE_DEFAULTED=1
fi
[ -z "${KIT_ROLE_DEFAULTED:-}" ] \
  || echo "Note: --role is being checked against $KIT_ROLE_SRC" >&2
if [ -z "$ROLE" ]; then
  echo "Error: --role is required ($KIT_ROLE_SET)." >&2; usage >&2; exit 2
fi
if ! kit_role_member "$KIT_ROLE_SET" "$ROLE"; then
  kit_refuse_role_not_declared "$ROLE"
fi

# THE SUBJECT'S TAG: the script adds [<ROLE>]; a message that already begins with that tag keeps it
# once, and one that begins with another declared role's tag is refused before the worktree is touched
# (the commit would otherwise carry two seats' tags, or the wrong one).
case "$MSG" in
  "[${ROLE}]"|"[${ROLE}] "*) TAGGED=1 ;;
  "[${ROLE}]"*)
    # The tag with a delimiter other than a space: keep it once, followed by the space the commit-msg hook requires.
    _rest="${MSG#"[${ROLE}]"}"; _rest="${_rest#:}"; _rest="${_rest#"${_rest%%[! ]*}"}"
    MSG="[${ROLE}] ${_rest}"; TAGGED=1 ;;
  "["*"]"*)
    _lead="${MSG#\[}"; _lead="${_lead%%]*}"
    if [ "$_lead" != "$ROLE" ] && kit_role_member "$KIT_ROLE_SET" "$_lead"; then
      kit_refuse 1 register-message-tag-mismatch \
        "Error: --message begins with [$_lead] but --role is $ROLE; the subject would carry another seat's tag." \
        "Next: drop the tag from --message and let the script add [$ROLE], or re-run with --role $_lead if that is the hat you are wearing."
    fi
    TAGGED="" ;;
  *) TAGGED="" ;;
esac

# Resolve repo root + trunk (works from any worktree, on any branch).
kwt_resolve

# THE CALLER'S ROOT: where the named paths' current content is read FROM. Resolved the same
# way kwt_resolve finds the main root, so this works whether you are in the main checkout, a
# feature worktree, or .kanban-wt itself.
CALLER_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$CALLER_ROOT" ] || kit_refuse 1 not-a-git-repository \
  "Error: not inside a git repository." \
  "Next: run it from inside the project's checkout (the directory a session starts in is the operator's to set: file it through ./scripts/ask.sh and carry on), then re-run."

# A trunk holding commits its remote lacks is refused BEFORE the lock, the bootstrap or the sync, so a fresh
# kanban worktree and a lived-in one refuse alike and nothing has been touched.
command -v git_refuse_unpublished_trunk >/dev/null 2>&1 || kit_refuse 1 register-lib-outdated \
  "Error: scripts/lib/push-retry.sh does not define git_refuse_unpublished_trunk, the check this script runs before it lands. Nothing was changed." \
  "Next: finish the kit upgrade (./scripts/kit-upgrade.sh), or restore the file from the kit release you run, then re-run."
git_refuse_unpublished_trunk "$MAIN_ROOT" "$KWT_REMOTE" "$DEFAULT_BRANCH"

# Acquire the lock BEFORE touching the worktree (never a half-applied write).
kwt_lock
# ONE SCRATCH DIRECTORY FOR THE RUN, removed on exit with the lock's own release (bash runs the EXIT action on a TERM, HUP or INT too).
RC_TMP="$(mktemp -d)"
kit_on_exit 'rm -rf "$RC_TMP"; kwt_unlock'

# Bootstrap (idempotent) + sync the worktree to <remote>/<trunk>, so what we overlay onto it
# lands ON TOP OF the current trunk tip, not some stale snapshot.
kwt_bootstrap
kwt_sync

# A PATH IS ITS TRUNK SPELLING. Every guard below compares paths as typed, and a filesystem that folds case lets
# `Progress/…` reach the file `progress/…` names, so a spelling that differs only in letter case from a directory or
# file the trunk tracks would skip them or put a second path beside the first. Two new paths in one call that differ
# only in case would do the same to each other. Refused whatever the filesystem, not rewritten; a prefix the trunk
# tracks in exactly that spelling is fine, even if another spelling is tracked too. ASCII letters always fold.
# Others fold only where the system's awk folds them under a UTF-8 locale (that locale picked when one exists, the
# caller's LC_ALL kept): macOS awk and gawk do, so `CAFÉ/` meets `Café/`; mawk and busybox awk fold ASCII only, and
# there `CAFÉ/` is not judged. A different Unicode normalisation of the same letters (NFC against NFD) is not
# folded and not judged. The trunk's names are read NUL-separated, so none is quoted, but a tracked name that itself
# holds a newline is read back as pieces (not handled). A control character in an argument is refused first, where
# a newline or tab would split the answer.
_rc_lc="${LC_ALL:-}"
[ -n "$_rc_lc" ] || for _l in en_US.UTF-8 C.UTF-8; do [ "$(LC_ALL=$_l locale charmap 2>/dev/null)" = UTF-8 ] && { _rc_lc=$_l; break; }; done
_rc_case_clash() {   # <rel>… — the tree on stdin; prints "<rel> US <other spelling> US <rel in that spelling> US <trunk|call>" (US = \037) for the first path that clashes
  env ${_rc_lc:+LC_ALL=$_rc_lc} RC_RELS="$(printf '%s\n' "$@")" awk '
    { m = split($0, P, "/"); acc = ""
      for (k = 1; k <= m; k++) { acc = (k == 1 ? "" : acc "/") P[k]; ex[acc] = 1; if (!(tolower(acc) in sp)) sp[tolower(acc)] = acc } }
    END { n = split(ENVIRON["RC_RELS"], R, "\n")
      for (i = 1; i <= n; i++) { m = split(R[i], P, "/"); acc = ""
        for (k = 1; k <= m; k++) { acc = (k == 1 ? "" : acc "/") P[k]; lc = tolower(acc)
          if (acc in ex) continue
          kind = "trunk"; o = ""
          if (lc in sp) o = sp[lc]
          else if ((lc in cs) && cs[lc] != acc) { o = cs[lc]; kind = "call" }
          else { cs[lc] = acc; continue }
          t = o; for (j = k + 1; j <= m; j++) t = t "/" P[j]
          printf "%s\037%s\037%s\037%s\n", R[i], o, t, kind; exit } } }'
}
_rc_tree="$(git -C "$KWT" ls-tree -r -z --name-only HEAD | tr '\0' '\n')" || kit_refuse 1 register-trunk-unreadable \
  "Error: could not read the trunk's file list from the kanban worktree ('$KWT'), so no path could be checked against it. Nothing was changed." \
  "Next: run ./scripts/check-board.sh to see the state of the kanban worktree, repair it (or delete its folder: the next run recreates it, or refuses and names a commit nothing else holds), and re-run."
_rc_clash="$(_rc_case_clash "${PATHS[@]}" <<<"$_rc_tree")"
if [ -n "$_rc_clash" ]; then
  IFS=$'\037' read -r _rc_bad _rc_part _rc_fix _rc_kind <<<"$_rc_clash"
  if [ "$_rc_kind" = call ]; then
    kit_refuse 1 register-path-case-differs \
      "Error: '$_rc_bad' differs only in letter case from '$_rc_part', another path of this call, and a filesystem that folds case would put the two in one place. Nothing was changed." \
      "Next: spell the directory or file name the same way in both paths ('$_rc_fix') and re-run."
  fi
  kit_refuse 1 register-path-case-differs \
    "Error: '$_rc_bad' differs only in letter case from '$_rc_part' on the trunk, and the checks below compare paths as typed, so on a filesystem that folds case it would skip them or add a second path beside the first. Nothing was changed." \
    "Next: name the path as the trunk spells it ('$_rc_fix') and re-run. A rename that only changes case is not a register write: make it with git mv on a branch and land it through your normal route."
fi

# A CODE PATH IS NOT METADATA. This script lands whole files on the trunk with no card and no gate, so a path under the trunk's CODE_GLOBS (read from the kanban worktree's copy of the
# trunk, by the one reader of that array, never sourced) is refused here: code lands through a branch and finish-pr.sh. Undeclared CODE_GLOBS is "this project has not said yet", not "no
# code exists" (the pre-commit hook reads it the same way), so it enforces nothing and the call says so once; `# DECLARED EMPTY` is the project's "none, on purpose" and says nothing.
_cg_globs=(); _cg_declared_none=""
if [ -r "$KWT/scripts/config.sh" ]; then
  while IFS= read -r _cg_line; do
    case "$_cg_line" in E\|*) _cg_globs+=("${_cg_line#E|}") ;; D) _cg_declared_none=1 ;; esac
  done < <(kit_glob_array CODE_GLOBS "$KWT/scripts/config.sh")
fi
if [ ${#_cg_globs[@]} -gt 0 ]; then
  for rel in "${PATHS[@]}"; do
    # scripts/config.sh is the one path exempt: the declaration is where CODE_GLOBS lives and a Dev edits it legitimately; the QA verdict gate prints `register-commit.sh … scripts/config.sh` as its own route.
    [ "$rel" != scripts/config.sh ] || continue
    for _cg_g in "${_cg_globs[@]}"; do
      case "$rel" in
        $_cg_g)
          kit_refuse 1 register-code-path \
            "Error: '$rel' matches CODE_GLOBS ('$_cg_g') in the trunk's scripts/config.sh: it is code, and this script lands metadata only. Nothing was changed on the trunk." \
            "Next: land code through a branch and ./scripts/finish-pr.sh (a feature branch, QA's verdict, the landing's gates); keep this call to the metadata paths. If '$_cg_g' is wrong for this project, the owner corrects CODE_GLOBS in scripts/config.sh." ;;
      esac
    done
  done
elif [ -z "$_cg_declared_none" ]; then
  echo "NOTE: CODE_GLOBS is not declared in the trunk's scripts/config.sh, so this call cannot tell a code path from a metadata one and lands every path it was given. Declare CODE_GLOBS (process/MANUAL.md, the code-vs-metadata rule) and a path under it is refused here." >&2
fi

# A PATH YOUR CHECKOUT LACKS IS NOT A DELETION UNLESS THE CALL SAYS SO. The trunk holds it and your checkout does not, which is
# also what a checkout cut before the trunk gained the file looks like, and the stale-checkout guard below reads a path you do not
# have as nothing to compare. So the default is to land nothing the caller did not name: --delete takes each such path as a deletion.
# A card moved between progress/ folders (the same card id absent from one directory and present in another, in this call) is
# refused first, with or without --delete: the board mover reads the QA Verdict table a hand move skips.
_ab_paths=(); _ab_lines=()
for rel in "${PATHS[@]}"; do
  [ ! -e "$CALLER_ROOT/$rel" ] || continue
  { [ -e "$KWT/$rel" ] || [ -L "$KWT/$rel" ]; } || continue   # in neither place: path-not-found, below
  _ab_paths+=("$rel"); _ab_lines+=("       $rel$([ ! -L "$CALLER_ROOT/$rel" ] || printf ' (in your checkout a symbolic link to nothing, which reads as absent)')")
  case "$rel" in progress/*.md) ;; *) continue ;; esac
  _ab_id="$(kit_card_id_of_path "$rel")"; [ -n "$_ab_id" ] || continue
  for _ab_to in "${PATHS[@]}"; do
    case "$_ab_to" in progress/*.md) ;; *) continue ;; esac
    [ -e "$CALLER_ROOT/$_ab_to" ] && [ "$(dirname "$_ab_to")" != "$(dirname "$rel")" ] || continue
    [ "$(kit_card_id_of_path "$_ab_to")" = "$_ab_id" ] || continue
    kit_refuse 1 register-card-column-move \
      "Error: '$rel' is absent from your checkout and the same card is at '$_ab_to': that is a card moved between progress/ folders by hand, which this script does not land." \
      "       Nothing was changed on the trunk." \
      "Next: put the card back where the trunk holds it and move it with ./scripts/move-issue.sh $_ab_id <column> --role $ROLE (a slice: ./scripts/subtask.sh move), which reads the card's QA Verdict table before it moves; --delete does not allow this. If the trunk holds the card in both columns and you are dropping the stale copy while editing the live one, make two separate calls: land '$rel' with --delete alone, then the edit."
  done
done
if [ ${#_ab_paths[@]} -gt 0 ] && [ -z "$DELETE" ]; then
  kit_refuse 1 register-path-absent \
    "Error: ${#_ab_paths[@]} path(s) of this call are absent from your checkout and present on the trunk, which would delete them there:" \
    "${_ab_lines[@]}" \
    "       Nothing was changed on the trunk." \
    "Next: if you meant to edit it, bring the trunk's copy into your checkout (git pull --ff-only on a checkout at the trunk tip, or git fetch $KWT_REMOTE and then git show $KWT_REMOTE/$DEFAULT_BRANCH:<path> > <path>), re-apply your edit and re-run; if you meant to delete it, add --delete to this call and re-run."
fi

# STALE-CHECKOUT GUARD: the overlay below lands your WHOLE file, so a checkout cut before the trunk
# changed a path would silently delete what the trunk gained. It is stale when some line the trunk
# ADDED since the base is absent from your file. The base is the content your file derives from: of the
# copy this checkout last landed for the path (a first landing leaves the edit uncommitted here, so the
# merge-base stays old and a second edit would otherwise read as conflicting with its own first), the
# merge-base's copy and this checkout's HEAD copy, the one that differs from your file by the fewest
# lines (a copy put back to HEAD after its landing is nearest HEAD's). Where two differ equally the file
# could derive from either, so it lands only if every line it lacks under each is one the last landing of
# the path added (its log row holds the landed blob and the trunk's copy before it); a row without that
# copy counts none. A deliberate removal, or a retirement that moves an id into a Retired table,
# adds nothing to the trunk's side and still lands. Not checked: a line the trunk REMOVED that your copy
# keeps, and a path you delete whole with --delete. Where no base exists at all (the path is in no other copy) the lines the file REPLACED against
# its index copy are excused by diff's change hunks, so a trunk line that diff merges into a hunk beside an edited line is excused too.
TIP="$(git -C "$KWT" rev-parse HEAD 2>/dev/null || true)"
CALLER_HEAD="$(git -C "$CALLER_ROOT" rev-parse HEAD 2>/dev/null || true)"
BASE=""
[ -z "$TIP" ] || [ -z "$CALLER_HEAD" ] || BASE="$(git -C "$KWT" merge-base "$CALLER_HEAD" "$TIP" 2>/dev/null || true)"
LANDED_LOG="$(git -C "$CALLER_ROOT" rev-parse --git-path register-commit-landed 2>/dev/null || true)"
case "$LANDED_LOG" in /*|"") ;; *) LANDED_LOG="$CALLER_ROOT/$LANDED_LOG" ;; esac
STALE_LINE=""; GUARD_SKIPPED=""
_card_at_cut() {   # $1 = a progress/ path; prints the copy of the same card id in the merge-base's tree or, where that holds none, in the
                   # tree of the first commit after it that touches the card (the one that filed it); 1 where that tree holds none or several
  local id p at="" c="$BASE"
  case "$1" in progress/*.md) ;; *) return 1 ;; esac
  id="$(kit_card_id_of_path "$1")"; [ -n "$id" ] && [ -n "$c" ] || return 1
  while :; do
    while IFS= read -r p; do
      case "$p" in */"$id".md|*/"$id"-*.md) ;; *) continue ;; esac
      [ "$(kit_card_id_of_path "$p")" = "$id" ] || continue
      [ -z "$at" ] || return 1
      at="$p"
    done < <(git -C "$KWT" ls-tree -r -z --name-only "$c" -- progress 2>/dev/null | tr '\0' '\n')
    [ -z "$at" ] && [ "$c" = "$BASE" ] || break
    c="$(git -C "$KWT" rev-list --topo-order --reverse "$BASE..$TIP" -- ":(glob)progress/**/$id.md" ":(glob)progress/**/$id-*.md" 2>/dev/null | sed -n '1p')"
    [ -n "$c" ] || return 1
  done
  [ -n "$at" ] && git -C "$KWT" show "$c:$at" 2>/dev/null
}
_stale_path() {   # $1 = rel; 0 when the trunk added a line your file lacks (the first is left in STALE_LINE)
  local rel="$1" d="$KWT/$1" tmp lb="" c e n bd="" ties="" seen="" dup _l _p b2_real="" blank
  [ -f "$CALLER_ROOT/$rel" ] && [ -f "$d" ] || return 1
  tmp="$(mktemp -d "$RC_TMP/p.XXXXXX")"
  if [ -n "$LANDED_LOG" ] && [ -f "$LANDED_LOG" ]; then
    lb="$(awk -F'\t' -v p="$rel" '$2==p { b=$1 } END { print b }' "$LANDED_LOG" 2>/dev/null || true)"
    if [ -n "$lb" ]; then git -C "$KWT" cat-file blob "$lb" >"$tmp/c.1" 2>/dev/null || rm -f "$tmp/c.1"; fi
  fi
  b2_real=""
  if [ -n "$BASE" ]; then git -C "$KWT" show "$BASE:$rel" >"$tmp/c.2" 2>/dev/null && b2_real=1 || : >"$tmp/c.2"; fi
  if [ ! -f "$tmp/c.1" ] && [ ! -f "$tmp/c.2" ]; then
    GUARD_SKIPPED="${GUARD_SKIPPED}${GUARD_SKIPPED:+ }$rel"; rm -rf "$tmp"; return 1
  fi
  # This checkout's own copy: its HEAD's. Where neither the landed log nor the merge-base nor HEAD holds the path (a card the trunk moved to this column
  # after the checkout was cut, which an isolated worktree of a dispatched leg is) the base stays EMPTY, and the copy in its index is read apart in $tmp/ix:
  # it is what `git checkout <remote>/<trunk> -- <path>` writes, a genuine trunk blob, so it is never a base (a leg that then wrote its whole stale copy
  # back would find nothing gained). Only the index lines the file REPLACED are excused below, so that an edit of a line (a verdict table's placeholder
  # rows) is not refused again after the route the refusal prints.
  if [ -n "$CALLER_HEAD" ]; then
    git -C "$KWT" show "$CALLER_HEAD:$rel" >"$tmp/c.3" 2>/dev/null \
      || { : >"$tmp/c.3"; [ ! -f "$tmp/c.1" ] && [ -z "$b2_real" ] && git -C "$CALLER_ROOT" show ":$rel" >"$tmp/ix" 2>/dev/null; } || :
  fi
  for c in 1 2 3; do
    [ -f "$tmp/c.$c" ] || continue
    dup=""; for e in $seen; do cmp -s "$tmp/c.$e" "$tmp/c.$c" && dup=1; done   # the same content twice is one base
    [ -z "$dup" ] || continue
    seen="$seen $c"
    { diff "$tmp/c.$c" "$CALLER_ROOT/$rel" || true; } | sed -n '/^[<>]/p' >"$tmp/differ"
    n="$(wc -l <"$tmp/differ" | tr -d ' ')"
    { diff "$tmp/c.$c" "$d" || true; } | sed -n 's/^> //p' >"$tmp/added"
    # The lines the trunk added since this base that your file lacks. A blank or whitespace-only line carries nothing to lose: skipped.
    awk 'FILENAME == ARGV[1] { s[$0]=1; next } $0 !~ /^[[:space:]]*$/ && !($0 in s)' "$CALLER_ROOT/$rel" "$tmp/added" >"$tmp/lack.$c"
    if [ -z "$bd" ] || [ "$n" -lt "$bd" ]; then bd="$n"; ties="$c"; elif [ "$n" -eq "$bd" ]; then ties="$ties $c"; fi
  done
  : >"$tmp/own"
  # The index lines the file replaced (diff's change hunks), never a line it dropped or never had.
  if [ -f "$tmp/ix" ]; then { diff "$tmp/ix" "$CALLER_ROOT/$rel" || true; } | awk '/^[0-9]/ { op = ($0 ~ /c/); next } op && sub(/^< /, "")' >>"$tmp/own"; fi
  # A card that changed column after the cut stood at its old path in the merge-base's tree, and one filed after it in the filing commit's. Excused: a line that stood there, holds a template blank, stands in the trunk's copy
  # no more often than there, and is replaced in a hunk that adds at least as many lines as it takes out blanks (so a blank dropped beside a longer fill passes).
  # The index cannot say this: `git show <ref>:<path> > <path>` leaves no copy in it.
  if [ ! -f "$tmp/c.1" ] && [ -z "$b2_real" ] && [ ! -s "$tmp/c.3" ] && _card_at_cut "$rel" >"$tmp/cut"; then
    { diff "$d" "$CALLER_ROOT/$rel" || true; } >"$tmp/hunks"
    blank='<[^<>[:space:][:digit:]=!-][^<>]*>'   # lib/qa-gate.sh's KIT_TEMPLATE_TOKEN, byte for byte
    LC_ALL=C awk -v tok="$blank" '
      function flush(  i) { if (op && ins >= n) for (i = 1; i <= n; i++) if (tr[del[i]] <= cut[del[i]]) print del[i]; n = 0; ins = 0 }
      FILENAME == ARGV[1] { if ($0 ~ tok) cut[$0]++; next }
      FILENAME == ARGV[2] { tr[$0]++; next }
      /^[0-9]/ { flush(); op = ($0 ~ /c/); next }
      /^< / && (substr($0, 3) in cut) { del[++n] = substr($0, 3) }
      /^> ./ && substr($0, 3) !~ /^[[:space:]]*$/ { ins++ }
      END { flush() }' "$tmp/cut" "$d" "$tmp/hunks" >>"$tmp/own"
  fi
  case "$ties" in
    *" "*)
      # Two bases fit equally: what the last landing of the path added (its landed blob less the trunk's copy before it), no other row, because a
      # row an earlier landing wrote may hold a line another session landed in the same checkout.
      if [ -n "$LANDED_LOG" ] && [ -f "$LANDED_LOG" ]; then
        awk -F'\t' -v p="$rel" '$2==p { l=$1; q=$3 } END { if (q != "") print l "\t" q }' "$LANDED_LOG" >"$tmp/rows" 2>/dev/null || : >"$tmp/rows"
        while IFS=$'\t' read -r _l _p; do
          git -C "$KWT" cat-file blob "$_p" >"$tmp/o.p" 2>/dev/null && git -C "$KWT" cat-file blob "$_l" >"$tmp/o.l" 2>/dev/null || continue
          { diff "$tmp/o.p" "$tmp/o.l" || true; } | sed -n 's/^> //p' >>"$tmp/own"
        done <"$tmp/rows"
      fi ;;
  esac
  STALE_LINE=""
  for c in $ties; do
    awk 'FILENAME == ARGV[1] { s[$0]=1; next } !($0 in s)' "$tmp/own" "$tmp/lack.$c" >"$tmp/res"
    if [ -s "$tmp/res" ]; then STALE_LINE="$(sed -n 1p "$tmp/res")"; break; fi
  done
  rm -rf "$tmp"
  [ -n "$STALE_LINE" ]
}
# A CARD IS ITS ID, NOT ITS PATH: creating a `progress/**/<ID>-*.md` file while the trunk already holds
# that id at another path would put the card in two columns. A path the same landing deletes (--delete) is a
# rename inside its folder, not a second copy. The trunk's path is where the edit belongs.
_card_elsewhere() {   # $1 = rel; prints the trunk's path for the id when the landing would duplicate it
  local rel="$1" id f other p gone
  case "$rel" in progress/*.md) ;; *) return 1 ;; esac
  [ -f "$CALLER_ROOT/$rel" ] && [ ! -e "$KWT/$rel" ] || return 1
  id="$(kit_card_id_of_path "$rel")"; [ -n "$id" ] || return 1
  while IFS= read -r f; do
    other="${f#"$KWT"/}"
    [ "$(kit_card_id_of_path "$other")" = "$id" ] || continue
    gone=""
    for p in "${PATHS[@]}"; do [ "$p" = "$other" ] && [ ! -e "$CALLER_ROOT/$p" ] && gone=1; done
    [ -n "$gone" ] || { printf '%s\n' "$other"; return 0; }
  done < <(find "$KWT/progress" -type f \( -name "${id}.md" -o -name "${id}-*.md" \) 2>/dev/null | sort)
  return 1
}
for rel in "${PATHS[@]}"; do
  if _trunk_path="$(_card_elsewhere "$rel")"; then
    kit_refuse 1 register-card-moved \
      "Error: '$rel' would create a second copy of a card the trunk already holds at '$_trunk_path'." \
      "       Nothing was changed on the trunk." \
      "Next: make the edit in the trunk's copy — bring '$_trunk_path' into your checkout, re-apply your edit there, and land that path."
  fi
done
for rel in "${PATHS[@]}"; do
  if _stale_path "$rel" && ! cmp -s "$CALLER_ROOT/$rel" "$KWT/$rel"; then
    # On a branch of its own the first route below STAGES the trunk's copy against the branch's HEAD, where the branch's next code commit would carry it.
    _stale_br=""; _stale_cur="$(git -C "$CALLER_ROOT" symbolic-ref --short -q HEAD 2>/dev/null || true)"
    _stale_on="on a branch of its own"; [ -n "$_stale_cur" ] || _stale_on="at a detached HEAD"
    if [ "$_stale_cur" != "$DEFAULT_BRANCH" ]; then
      if git -C "$CALLER_ROOT" rev-parse --verify -q "HEAD:$rel" >/dev/null 2>&1; then
        _stale_br=" This checkout is $_stale_on, where that first command STAGES the trunk's copy: commit no code until the landing's Note has cleared it with  git checkout HEAD -- $(kwt__sq "$rel")  ."
      else
        _stale_br=" This checkout is $_stale_on, and its HEAD lacks the path, where that first command stages the trunk's copy as an add: commit no code until the landing has printed that it Cleared the copy, or a Note naming what is left."
      fi
    fi
    kit_refuse 1 register-checkout-stale \
      "Error: your copy of '$rel' lacks a line the trunk gained since your checkout was cut — landing it would delete that work." \
      "       The first such line: ${STALE_LINE:0:160}" \
      "       Nothing was changed on the trunk." \
      "Next: run  git fetch $KWT_REMOTE  and bring the trunk's copy into your checkout with  git checkout $KWT_REMOTE/$DEFAULT_BRANCH -- $(kwt__sq "$rel")  (it replaces your copy and your edit with it: keep the lines you changed, not the whole file), re-apply those lines on it and run the same command again; this is the route for a copy cut before the card or file reached its place, and it works from a dispatched leg's own worktree. Or, to keep your edit as it stands where it rewrote no line the trunk gained, read the trunk's copy with  git show $(kwt__sq "$KWT_REMOTE/$DEFAULT_BRANCH:$rel")  , add the lines it gained to your copy and run the same command again. If this checkout is already at the trunk tip (git rev-parse HEAD $KWT_REMOTE/$DEFAULT_BRANCH agree) and the line above is not one you meant to drop, land from a scratch worktree instead: git worktree add --detach <dir> $DEFAULT_BRANCH, copy your file into it and run the same command there.$_stale_br"
  fi
done
[ -z "$GUARD_SKIPPED" ] \
  || echo "Note: the stale-checkout guard did not run for: $GUARD_SKIPPED (your checkout shares no history with the trunk and has landed nothing)." >&2

# BEGIN unlanded-answer guard
# A register line that names a question file records a decision whose source the trunk must be able to
# show. Where a point it cites reads answered only in this checkout, every arm of check-board reads clean
# over an entry citing nothing the trunk holds. The channel and the registers are read from the TRUNK's
# PROJECT.md and check-board.sh, never from the branch being landed. The channel is a directory with or
# without its trailing `/` (as scripts/ask.sh reads it); wherever the guard does not run it says why.
_ug_msgs=(); _ug_next=""
if ! { [ -r "$SCRIPT_DIR/lib/pm-field.sh" ] && [ -r "$SCRIPT_DIR/lib/decision-register.sh" ] \
       && . "$SCRIPT_DIR/lib/pm-field.sh" && . "$SCRIPT_DIR/lib/decision-register.sh"; }; then
  echo "Note: the unlanded-answer guard did not run: scripts/lib/pm-field.sh or scripts/lib/decision-register.sh did not load." >&2
else
  _ug_regs="$(kit_registers_declared "$KWT/scripts/check-board.sh" 2>/dev/null || true)"
  _ug_dir=""; _ug_skip=""
  if [ ! -f "$KWT/PROJECT.md" ]; then
    _ug_skip="the trunk has no PROJECT.md, so no channel is declared"
  else
    _ug_line="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$KWT/PROJECT.md")"
    if kit_pm_blank "$_ug_line"; then
      _ug_skip="PROJECT.md on the trunk declares no channel"
    else
      _ug_tok="$(kit_pm_channel_token "$_ug_line")"
      _ug_rc=0; _ug_why="$(kit_pm_channel_dir "$CALLER_ROOT" "$_ug_tok")" || _ug_rc=$?
      if [ "$_ug_rc" -eq 0 ]; then _ug_dir="$_ug_why"; else _ug_skip="$_ug_why"; fi
    fi
  fi
  if [ -z "$_ug_regs" ]; then
    echo "Note: the unlanded-answer guard did not run: no REGISTERS declaration could be read from scripts/check-board.sh on the trunk." >&2
  elif [ -z "$_ug_dir" ]; then
    echo "Note: the unlanded-answer guard did not run: $_ug_skip." >&2
  else
    _ug_added="$(mktemp "$RC_TMP/a.XXXXXX")"
    # A file's points and their states (process/contracts/ask.md § 5a), read by kit_answer_state, which takes no id from a v1 file's text.
    for rel in "${PATHS[@]}"; do
      _ug_is=""
      while IFS='|' read -r _ug_rp _ug_m _ug_s; do
        if [ -n "$_ug_rp" ] && [ "$_ug_rp" = "$rel" ]; then _ug_is=1; fi
      done <<UG_REGS
$_ug_regs
UG_REGS
      [ -n "$_ug_is" ] && [ -f "$CALLER_ROOT/$rel" ] || continue
      _ug_base=/dev/null; [ ! -f "$KWT/$rel" ] || _ug_base="$KWT/$rel"
      { diff "$_ug_base" "$CALLER_ROOT/$rel" || true; } | sed -n 's/^> //p' >"$_ug_added"
      for _ug_q in "$CALLER_ROOT/$_ug_dir"/*-ask.md; do
        [ -f "$_ug_q" ] || continue
        _ug_qrel="$_ug_dir/${_ug_q##*/}"
        grep -qF -- "$_ug_qrel" "$_ug_added" || continue
        # The points the added lines cite (process/contracts/ask.md § 5): `<path>#P<n>` that one, the bare path
        # every one (`*`), each citation on a line. A cited point refuses where it reads answered (§ 5a) here and not on the trunk.
        _ug_cited="$(LC_ALL=C awk -v p="$_ug_qrel" '{ s = $0; while ((i = index(s, p)) > 0) { s = substr(s, i + length(p)); if (match(s, /^#P[0-9]+/)) print substr(s, 2, RLENGTH - 1); else print "*" } }' "$_ug_added")"
        _ug_here="$(kit_answer_state "$_ug_q")" || _ug_here=""
        _ug_there=""; [ ! -f "$KWT/$_ug_qrel" ] || _ug_there="$(kit_answer_state "$KWT/$_ug_qrel")" || _ug_there=""
        _ug_pts=""; _ug_n=0
        while IFS=$'\t' read -r _ug_l _ug_st; do
          [ -n "$_ug_l" ] || continue
          _ug_n=$((_ug_n + 1))
          [ "$_ug_st" = answered ] || continue
          case $'\n'"$_ug_cited"$'\n' in *$'\n*\n'*|*$'\n'"$_ug_l"$'\n'*) ;; *) continue ;; esac
          case $'\n'"$_ug_there"$'\n' in *$'\n'"$_ug_l"$'\tanswered\n'*) continue ;; esac
          _ug_pts="${_ug_pts:+$_ug_pts }$_ug_l"
        done <<UG_STATE
$_ug_here
UG_STATE
        [ -n "$_ug_pts" ] || continue
        _ug_in=""
        for _ug_p in "${PATHS[@]}"; do if [ "$_ug_p" = "$_ug_qrel" ]; then _ug_in=1; fi; done
        [ -z "$_ug_in" ] || continue
        case " $_ug_next " in *" '$_ug_qrel' "*) continue ;; esac
        _ug_next="${_ug_next:+$_ug_next }'$_ug_qrel'"
        if [ "$_ug_n" -le 1 ]; then
          _ug_msgs+=("Error: '$rel' adds a line naming '$_ug_qrel', whose **Answer is in your checkout and not on the trunk — the entry would cite a decision the trunk cannot show.")
        else
          _ug_cites=""; for _ug_l in $_ug_pts; do _ug_cites="${_ug_cites:+$_ug_cites, }'$_ug_qrel#$_ug_l'"; done
          _ug_msgs+=("Error: '$rel' adds a line citing $_ug_cites, whose answer is in your checkout and not on the trunk — the entry would cite a decision the trunk cannot show.")
        fi
      done
    done
    rm -f "$_ug_added"
    if [ ${#_ug_msgs[@]} -gt 0 ]; then
      kit_refuse 1 register-cites-unlanded-answer \
        "${_ug_msgs[@]}" \
        "       Nothing was changed on the trunk." \
        "Next: add $_ug_next to this call so the answer lands with the entry that cites it, then re-run."
    fi
  fi
fi
# END unlanded-answer guard

# Every path must exist on one side BEFORE any is staged: a refusal part-way would leave the earlier
# paths staged in the kanban worktree, which every other board op then refuses to touch.
for rel in "${PATHS[@]}"; do
  if [ ! -e "$CALLER_ROOT/$rel" ] && [ ! -L "$CALLER_ROOT/$rel" ] && [ ! -e "$KWT/$rel" ] && [ ! -L "$KWT/$rel" ]; then   # a dangling link is there: refused by name, below
    kit_refuse 1 path-not-found \
      "Error: '$rel' exists in neither your checkout ($CALLER_ROOT) nor the trunk ($KWT) — nothing to commit for it." \
      "Next: check the path (relative to your checkout's root) and write the file there before re-running."
  fi
done

# A PATH WITH A SYMBOLIC LINK FOR ANY PART OF IT is refused: a copy would write through the link, to wherever it
# leads (inside the worktree or out of it), and git refuses to stage it beyond a link.
_rc_link_part() {   # <root> <rel> <final-ok> — status 0 when a directory above <rel> in <root> is a link, or <rel> itself is and <final-ok> is not 1
  local acc="$1" part rest="$2"
  while [ -n "$rest" ]; do
    part="${rest%%/*}"
    if [ "$part" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
    [ -n "$part" ] || continue
    acc="$acc/$part"
    if [ -L "$acc" ]; then
      [ -z "$rest" ] && [ "${3:-0}" = 1 ] || return 0
    fi
  done
  return 1
}
for rel in "${PATHS[@]}"; do
  # A path absent from the caller is a deletion (--delete), which removes a tracked link itself and follows nothing.
  _rc_fok=0; { [ -e "$CALLER_ROOT/$rel" ] || [ -L "$CALLER_ROOT/$rel" ]; } || _rc_fok=1
  if _rc_link_part "$KWT" "$rel" "$_rc_fok"; then
    kit_refuse 1 register-path-through-link \
      "Error: '$rel' is, or passes through, a symbolic link on the trunk, so landing it would write where the link leads, not at that path. Nothing was changed." \
      "Next: name the real file or directory the link points to; to delete a link itself, remove it from your checkout and name its path with --delete."
  fi
done

# The same for what a copy or an add would trip over, which a path-exists test cannot see: a directory, a
# file this user cannot read, a path the trunk's .gitignore covers. Asked here, before the first copy.
for rel in "${PATHS[@]}"; do
  src="$CALLER_ROOT/$rel"
  if { [ -e "$src" ] || [ -L "$src" ]; } && _rc_link_part "$CALLER_ROOT" "$rel"; then
    kit_refuse 1 register-path-is-link \
      "Error: '$rel' is, or passes through, a symbolic link in your checkout, and this script lands a file's bytes: the trunk would get a copy of what the link leads to at that path. Nothing was changed on the trunk." \
      "Next: name the file it leads to, by its own path, if that is what you changed; a file outside this checkout is copied into it first. A link itself lands as a commit made by hand on the trunk (the operator's act: file it through ./scripts/ask.sh and carry on)."
  fi
  [ -e "$src" ] || continue
  if [ -d "$src" ]; then
    kit_refuse 1 register-path-is-directory \
      "Error: '$rel' is a directory — this script lands files, one path each. Nothing was changed on the trunk." \
      "Next: name the files inside it that you changed (git status --porcelain -uall -- ':/$rel' lists them, from the checkout's root), then re-run."
  fi
  if [ ! -r "$src" ]; then
    kit_refuse 1 register-path-unreadable \
      "Error: '$rel' cannot be read by this user, so it cannot be copied. Nothing was changed on the trunk." \
      "Next: its mode is the operator's act to change: file it through ./scripts/ask.sh and carry on, or drop '$rel' from this call, then re-run."
  fi
  if git -C "$KWT" check-ignore -q --no-index -- "$rel" 2>/dev/null && ! git -C "$KWT" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1; then
    kit_refuse 1 register-path-ignored \
      "Error: '$rel' is covered by a .gitignore rule on the trunk, so git will not stage it. Nothing was changed on the trunk." \
      "Next: drop '$rel' from this call, or un-ignore it on the trunk first (git check-ignore -v '$rel' names the rule), then re-run."
  fi
done

# A REFUSAL AFTER THE FIRST PATH IS STAGED PUTS THE WORKTREE BACK AS THE SYNC LEFT IT, the way the role check
# below does: every other board op refuses a worktree that holds staged changes.
CHANGED=(); CREATED=(); DELETED=()   # CREATED: the paths this run made, the only ones a rollback may delete
_rc_rollback() {
  local r c
  for r in ${CHANGED[@]+"${CHANGED[@]}"}; do
    # LITERAL pathspecs: a name like docs/[a].md is a glob to git, and would match a tracked sibling.
    GIT_LITERAL_PATHSPECS=1 git -C "$KWT" reset -q -- "$r" >/dev/null 2>&1 || true
    if ! GIT_LITERAL_PATHSPECS=1 git -C "$KWT" checkout -q -- "$r" >/dev/null 2>&1; then
      for c in ${CREATED[@]+"${CREATED[@]}"}; do
        [ "$c" != "$r" ] || { [ -L "$KWT/$r" ] || rm -f "$KWT/$r"; }
      done
    fi
  done
}
# THE EXECUTABLE BIT is carried where the caller changed it: the bit its `git add` would record (the file's under
# core.fileMode=true, the index's under false) against the copy at the merge base of its HEAD and the trunk's tip,
# so a bit a branch committed counts as changed. A bit the caller did not change is the trunk's: a checkout cut
# before the trunk changed it would otherwise put the old one back. A path the trunk lacks takes the caller's bit.
# A plain `cp` keeps an existing file's mode, so the bit is set on the copy and in the index, whatever
# core.fileMode says. A limit: `[ -x ]` asks whether this user may run the file (a link answers for its target).
_rc_fm="$(git -C "$CALLER_ROOT" config --bool core.fileMode 2>/dev/null || echo true)"
_rc_mode_of() {   # <repo> <tree-ish> <rel> — the mode that tree records for <rel>, or nothing
  local m; m="$(git -C "$1" ls-tree "$2" -- "$3" 2>/dev/null)"; printf '%s' "${m%% *}"
}
UNBIT=()   # the paths whose executable bit this call takes off the trunk: named after the landing, never in silence
_rc_want_mode() {   # <rel> — prints 100755 or 100644 when the caller changed the bit (or the trunk lacks the file), else nothing
  local c h i
  i="$(GIT_LITERAL_PATHSPECS=1 git -C "$CALLER_ROOT" ls-files -s -- "$1" 2>/dev/null)"; i="${i%% *}"
  if [ "$_rc_fm" = false ]; then
    c="$i"; [ "$c" = 100755 ] || c=100644
  else
    c=100644; [ ! -x "$CALLER_ROOT/$1" ] || c=100755
    # A bit staged and not on the file (`git add --chmod=+x`, the spelling the kit's refusals print, or -x) is a bit the caller set.
    h="$(_rc_mode_of "$CALLER_ROOT" HEAD "$1")"
    case "$i:$h" in 100755:100755) ;; 100755:*|100644:100755) c="$i" ;; esac
  fi
  if [ ! -e "$KWT/$1" ] && [ ! -L "$KWT/$1" ]; then printf '%s' "$c"; return 0; fi
  h="$(_rc_mode_of "$CALLER_ROOT" "${BASE:-HEAD}" "$1")"
  case "$h" in 100644|100755) [ "$c" = "$h" ] || printf '%s' "$c" ;; esac
  return 0
}
for rel in "${PATHS[@]}"; do
  src="$CALLER_ROOT/$rel"
  dst="$KWT/$rel"
  if [ -e "$src" ]; then
    want="$(_rc_want_mode "$rel")"
    if [ -f "$dst" ] && cmp -s "$src" "$dst" 2>/dev/null; then
      # identical bytes — nothing to carry for this path, unless the caller changed its bit
      [ -n "$want" ] && [ "$want" != "$(_rc_mode_of "$KWT" HEAD "$rel")" ] || continue
    fi
    if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then CREATED+=("$rel"); fi
    CHANGED+=("$rel")   # before the copy, so a copy that dies half-way is undone with the rest
    _rc_x=""; case "$want" in 100755) _rc_x=+x ;; 100644) _rc_x=-x ;; esac
    [ "$_rc_x" != -x ] || [ "$(_rc_mode_of "$KWT" HEAD "$rel")" != 100755 ] || UNBIT+=("$rel")
    if ! { mkdir -p "$(dirname "$dst")" && cp "$src" "$dst" && { [ -z "$_rc_x" ] || chmod "$_rc_x" "$dst"; } \
           && git -C "$KWT" add -- "$rel" \
           && { [ -z "$_rc_x" ] || GIT_LITERAL_PATHSPECS=1 git -C "$KWT" update-index --chmod="$_rc_x" -- "$rel"; }; }; then
      _rc_rollback
      kit_refuse 1 register-stage-failed \
        "Error: could not stage '$rel' in the kanban worktree (the reason is printed above)." \
        "       The kanban worktree was put back as the sync left it; nothing was changed on the trunk." \
        "Next: fix what is named above, or drop '$rel' from this call, then re-run."
    fi
  else
    # Absent from the caller, present on the trunk: a deletion, which the guard above let through only under --delete.
    CHANGED+=("$rel"); DELETED+=("$rel")
    if ! git -C "$KWT" rm -q -- "$rel"; then
      _rc_rollback
      kit_refuse 1 register-stage-failed \
        "Error: could not stage the deletion of '$rel' in the kanban worktree (the reason is printed above)." \
        "       The kanban worktree was put back as the sync left it; nothing was changed on the trunk." \
        "Next: fix what is named above, or drop '$rel' from this call, then re-run."
    fi
  fi
done

if [ ${#CHANGED[@]} -eq 0 ]; then
  kit_refuse 1 nothing-to-commit \
    "Nothing to commit: every named path's bytes already match the trunk's tip, and any mode difference comes from the trunk, not this checkout." \
    "  Paths checked: ${PATHS[*]}" \
    "Next: edit the files first, or name the paths you actually changed; if the edit already landed, there is nothing to do."
fi

# THE COMMIT IS JUDGED BY THE HOOK IN $KWT, a copy of the trunk with this call's files laid over it, so a
# call that carries the role's own declaration is judged by the tree it will commit. A refusal first puts
# the worktree back as the sync left it. The subshell keeps kit_refuse's exit from skipping that.
if command -v kit_require_role_on_trunk >/dev/null 2>&1; then
  _rc_chk=0
  ( kit_require_role_on_trunk "$KWT" "$ROLE" "${KWT_SYNCED:-false}" "$KWT_REMOTE/$DEFAULT_BRANCH" "--role $ROLE" ) || _rc_chk=$?
  if [ "$_rc_chk" -ne 0 ]; then
    _rc_rollback
    exit "$_rc_chk"   # exit-class: internal
  fi
fi

if [ -n "$TAGGED" ]; then MESSAGE="$MSG"; else MESSAGE="[${ROLE}] ${MSG}"; fi
kwt_commit "$MESSAGE" "the landing"
SHA=$(git -C "$KWT" rev-parse --short HEAD)
echo "Commit: ${SHA} — made locally in the kanban worktree; publishing to the trunk next."
echo "Paths:  ${CHANGED[*]}"
[ ${#DELETED[@]} -eq 0 ] || echo "Deleted: ${DELETED[*]}"
for rel in ${UNBIT[@]+"${UNBIT[@]}"}; do
  echo "Note: $rel LOSES ITS EXECUTABLE BIT on ${DEFAULT_BRANCH} (100755 there, 100644 in this checkout). If you did not mean that, put it back from a checkout at ${DEFAULT_BRANCH}'s new tip:  git add --chmod=+x $(kwt__sq "$rel")  then this script again with the same path."
done

# A push failure AFTER the local commit is FATAL, same as move-issue.sh: propagate it rather
# than reporting success on a commit that never reached the remote.
kwt_finalize || exit 1   # exit-class: internal
# THE RECORD, AFTER THE PUSH: it can only describe something that reached the trunk.
# paths= must be ONE TOKEN (progress-record.md § Reserved extra keys' "collapsed to one token"
# rule applies to every extra, not only the reserved ones — the record is read back by splitting
# on spaces): comma-joined, never CHANGED[*]'s space-joined form.
_paths_tok="$(IFS=,; echo "${CHANGED[*]}")"
kit_progress "register-commit.sh" status "landed ${#CHANGED[@]} metadata path(s) as ${ROLE}" "paths=${_paths_tok}" >/dev/null 2>&1 || true
echo "Published: ${KWT_LANDED_SHA:-<unknown>} on ${DEFAULT_BRANCH} — \"${MESSAGE}\""
# THIS checkout's copy of a path its HEAD lacks, holding exactly the blob this landing pushed (untracked, or staged as that blob), is removed, one line a path
# (lib/kanban-worktree.sh kwt__clear_absent_copies says why): the checkout route would stage it, and the one allowed unstage deletes the file too, so it is
# no agent's route. Whether or not the main checkout was fast-forwarded.
_landed_full="$(git -C "$KWT" rev-parse --verify --quiet "${KWT_LANDED_SHA:-none}^{commit}" 2>/dev/null || true)"
_cleared="$(kwt__clear_absent_copies "$CALLER_ROOT" "$_landed_full")"
if [ -n "$_cleared" ]; then
  printf '%s\n' "$_cleared"
  [ "$(git -C "$CALLER_ROOT" symbolic-ref --short -q HEAD 2>/dev/null || true)" != "$DEFAULT_BRANCH" ] \
    || echo "Note: git pull --ff-only brings what was cleared back into this checkout, once nothing else in it is dirty."
fi
# A copy of a landed path that held exactly the landed bytes was cleared above or in the main checkout (kwt_finalize); what remains is a copy that
# differed, or one in a checkout that was not cleared: name the ones git sees as modified or untracked, because a later pull is refused for them until the copy is cleared.
# Up to three paths get a line each; more than three get one line per kind of copy (a count, then every path quoted), so a landing of forty-five
# paths prints four lines at most, not forty-five.
_n_untr=0; _n_stag=0; _n_edit=0; _n_abs=0; _n_same=0; _l_untr=""; _l_stag=""; _l_edit=""; _l_abs=""; _l_same=""
_head_has() { git -C "$CALLER_ROOT" rev-parse --verify --quiet "HEAD:$1" >/dev/null 2>&1; }
# A copy that differs only from this checkout's HEAD (a branch worktree whose HEAD predates the landing) is exactly what landed: lib/kanban-worktree.sh's
# kwt__same_as_landed, which the main checkout's local-changes Note reads too.
_same_as_landed() { kwt__same_as_landed "$CALLER_ROOT" "$_landed_full" "$1"; }
for rel in "${CHANGED[@]}"; do
  [ -e "$CALLER_ROOT/$rel" ] || continue
  _st="$(git -C "$CALLER_ROOT" status --porcelain -- "$rel" 2>/dev/null | head -1 | cut -c1-2 || true)"
  [ -z "$_st" ] || _head_has "$rel" || { _n_abs=$((_n_abs + 1)); _l_abs="$_l_abs $(kwt__sq "$rel")"; continue; }
  [ -z "$_st" ] || ! _same_as_landed "$rel" || { _n_same=$((_n_same + 1)); _l_same="$_l_same $(kwt__sq "$rel")"; continue; }
  case "$_st" in
    "") ;;
    "??") _n_untr=$((_n_untr + 1)); _l_untr="$_l_untr $(kwt__sq "$rel")" ;;
    [!\ ]*) _n_stag=$((_n_stag + 1)); _l_stag="$_l_stag $(kwt__sq "$rel")" ;;
    *) _n_edit=$((_n_edit + 1)); _l_edit="$_l_edit $(kwt__sq "$rel")" ;;
  esac
done
# Where the checkout's HEAD HAS the path, one route clears an edited, staged or untracked copy and is a rule the unattended profile allows:
# `git checkout HEAD -- <path>`, which writes the file and the index from HEAD and stages nothing. Where HEAD LACKS the path it would stage the copy, and a staged
# add outlives the trunk moving the path (the checkout then sits behind with it staged), so such a copy gets no checkout route: the one left here differs
# from what landed. Removing an untracked one is the operator's act; unstaging a staged one too (git rm --cached), printed only for a staged copy.
# The reason depends on where this checkout is. On the trunk a copy left there stops the pull, which then brings the trunk's copy: the trunk's copy
# checked out instead (`git checkout <remote>/<trunk> --`) is staged as a snapshot, and the pull is refused once the trunk changes that path again
# (measured; the main checkout's own landings move cards). On a branch of its own (a work branch's worktree) a staged copy rides the branch's next code commit past the pre-commit guard.
_clr_cur="$(git -C "$CALLER_ROOT" symbolic-ref --short -q HEAD 2>/dev/null || true)"
if [ "$_clr_cur" = "$DEFAULT_BRANCH" ]; then
  _clear="git checkout HEAD --"; _why=", then run  git pull --ff-only  (a pull is refused while it stays)."
elif [ -n "$_clr_cur" ]; then
  _clear="git checkout HEAD --"; _why=": left edited or staged on this branch, it rides the branch's next code commit."
else
  _clear="git checkout HEAD --"; _why=": left edited or staged at this detached HEAD, it rides the next commit made here."
fi
_warn="A copy that differs from what was landed holds work the trunk lacks: land it first."
_samew="is exactly what was landed, so clearing it loses nothing"
_absw="is a path this checkout's HEAD lacks and is not exactly what landed (its bytes or its staged entry differ), so it was left, with no checkout route (that would stage it). If it holds work the trunk lacks, land it first"
if [ $((_n_untr + _n_stag + _n_edit + _n_abs + _n_same)) -le 3 ]; then
  for rel in "${CHANGED[@]}"; do
    [ -e "$CALLER_ROOT/$rel" ] || continue
    _st="$(git -C "$CALLER_ROOT" status --porcelain -- "$rel" 2>/dev/null | head -1 | cut -c1-2 || true)"
    _q="$(kwt__sq "$rel")"
    if [ -n "$_st" ] && ! _head_has "$rel"; then
      if [ "$_st" = "??" ]; then
        echo "Note: your checkout's untracked copy of $_q $_absw; removing it is the operator's act: file it through ./scripts/ask.sh and carry on."
      else
        # kit-route: git rm --cached => the operator's act, named so in this Note:
        echo "Note: your checkout's staged copy of $_q $_absw; unstaging it is the operator's act (git rm --cached $_q): file it through ./scripts/ask.sh and carry on."
      fi
      continue
    fi
    if [ -n "$_st" ] && _same_as_landed "$rel"; then
      echo "Note: your checkout's copy of $_q $_samew: clear it ($_clear $_q)$_why"
      continue
    fi
    case "$_st" in
      "") ;;
      "??") echo "Note: your checkout still holds an untracked $_q that the trunk now tracks. $_warn Then clear it ($_clear $_q)$_why" ;;
      [!\ ]*) echo "Note: your checkout still holds a staged copy of $_q. $_warn Then clear it ($_clear $_q)$_why" ;;
      *) echo "Note: your checkout still holds an edited copy of $_q. $_warn Then clear it ($_clear $_q)$_why" ;;
    esac
  done
else
  [ "$_n_untr" -eq 0 ] || echo "Note: your checkout still holds $_n_untr untracked path(s) that the trunk now tracks. $_warn Then clear them ($_clear$_l_untr)$_why"
  [ "$_n_stag" -eq 0 ] || echo "Note: your checkout still holds $_n_stag staged cop(ies) of what was landed. $_warn Then clear them ($_clear$_l_stag)$_why"
  [ "$_n_edit" -eq 0 ] || echo "Note: your checkout still holds $_n_edit edited cop(ies) of what was landed. $_warn Then clear them ($_clear$_l_edit)$_why"
  [ "$_n_same" -eq 0 ] || echo "Note: each of your checkout's $_n_same cop(ies) of$_l_same $_samew: clear them ($_clear$_l_same)$_why"
  # kit-route: git rm --cached => the operator's act, named so in this Note:
  [ "$_n_abs" -eq 0 ] || echo "Note: each of your checkout's $_n_abs cop(ies) of$_l_abs $_absw; removing an untracked one, or unstaging a staged one (git rm --cached <path>), is the operator's act: file it through ./scripts/ask.sh and carry on."
fi
# Remember what this checkout landed, per path: the base of its next stale check. Read from the kanban worktree's landed copy, which exists for every
# landed path whether or not this checkout's own copy was cleared above (a --delete path has none, and is skipped as before).
if [ -n "$LANDED_LOG" ]; then
  for rel in "${CHANGED[@]}"; do
    if [ -f "$KWT/$rel" ]; then
      _b="$(git -C "$KWT" hash-object -- "$rel" 2>/dev/null || true)"
      # Beside the landed blob, the trunk's copy before this landing (an empty blob where it had none): what this landing added is the difference.
      _pre=""; [ -z "$TIP" ] || _pre="$(git -C "$KWT" rev-parse --verify --quiet "$TIP:$rel" 2>/dev/null || true)"
      [ -n "$_pre" ] || _pre="$(git -C "$KWT" hash-object -w --stdin </dev/null 2>/dev/null || true)"
      [ -z "$_b" ] || printf '%s\t%s\t%s\n' "$_b" "$rel" "$_pre" >>"$LANDED_LOG" 2>/dev/null || true
    fi
  done
fi
exit 0
