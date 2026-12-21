#!/usr/bin/env bash
# KIT-CLASS: KIT — the shared role-set read and the pre-mutation tag check.
# See process/EXTRACTION.md § 2.4.
#
# WHY THIS EXISTS: archive.sh, subtask.sh and finish-pr.sh commit under a role tag that must be a
# member of the project's role set. A tag the commit-msg hook rejects fails AFTER the git mv and
# the Activity append in the shared kanban worktree, and the next board operation reports that
# dirty state (process/contracts/board-mover.md § 2). Refusing BEFORE the mutation costs a re-run;
# after it, a reconciliation.
#
# A KNOB AND A REFUSAL, NEVER A DERIVED TAG: the tag carries SEAT IDENTITY ([Orchestrator] on the
# archive sweep, [QA] on finish-pr). Deriving it from the set (`${ROLE_PREFIXES%%|*}`) writes a
# false seat into git history, and a one-member set cannot express the distinction at all.
#
# THE SET IS LAYERED, and a project or an add-on extends it by ADDING A FILE, never by editing code:
#   1. BASE      the ROLE_PREFIXES line of scripts/githooks/commit-msg, the kit's own set, which no
#                project edits; the only layer whose absence makes the whole set unreadable;
#   2. PROJECT   process/ROLES, one role per line, or `-Role` to take one the layers below it hold out;
#   3. ADD-ONS   process/roles.d/<name>, same line shape, one file per add-on, so removing the
#                add-on removes its file and nothing shared is edited.
# A line is `<Tag> [free text]`; `#` starts a comment. A Tag is letters, digits, `_` or `-`, opening
# with a letter; any other line is skipped, because a tag with a `|` or a quote would be a hole in
# the commit-msg hook's pattern. A `-Tag` line takes that tag out of the set built so far (BASE and the
# lines above it), never empties the set, and is a quiet no-op for a tag that is not in it; `kit-init --roles`
# writes the difference between the set it was given and the BASE here. process/ROLES ships with no role line.
#
# Its consumers are the files that SOURCE it (a filename grep also returns files that only name it):
#   grep -rlE '^[^#]*\.[[:space:]]+"\$SCRIPT_DIR/lib/role-set\.sh"' scripts --include='*.sh'

# kit_require_role refuses through the one helper.
# shellcheck source=refuse.sh
. "$(dirname "${BASH_SOURCE[0]}")/refuse.sh"

# _kit_role_base <repo-root> — the BASE layer: the hook's ROLE_PREFIXES line, or nothing.
# FALLBACK POLICY HERE: empty; the caller decides.
_kit_role_base() {
  sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$1/scripts/githooks/commit-msg" 2>/dev/null | head -1
}

# _kit_role_extras <repo-root> — the tags process/ROLES, then process/roles.d/*, declare, one per
# line. A file that is absent or unreadable contributes nothing, and so does a line that is not a
# plain tag.
_kit_role_extras() {
  local f
  for f in "$1/process/ROLES" "$1"/process/roles.d/*; do
    [ -f "$f" ] && [ -r "$f" ] || continue
    awk '{ sub(/\r$/, ""); sub(/#.*/, ""); if (NF && $1 ~ /^-?[A-Za-z][A-Za-z0-9_-]*$/) print $1 }' "$f" 2>/dev/null || true
  done
}

# kit_role_extend <repo-root> <base-set> — <base-set> with every layer above it appended,
# `|`-joined, in the order read, each tag once. Never empty when <base-set> is not.
kit_role_extend() {
  local set_="$2" t m rest
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    case "$t" in
      -*) # a removal: it takes <tag> out of the set built so far, and never empties it; a tag not in the set is a no-op
          t="${t#-}"; rest=""
          for m in $(printf '%s' "$set_" | tr '|' ' '); do [ "$m" = "$t" ] || rest="${rest:+$rest|}$m"; done
          [ -z "$rest" ] || set_="$rest"
          continue ;;
    esac
    case "|$set_|" in *"|$t|"*) continue ;; esac
    set_="${set_:+$set_|}$t"
  done <<EXTRAS_EOF
$(_kit_role_extras "$1")
EXTRAS_EOF
  printf '%s' "$set_"
}

# kit_role_set <repo-root> — echo the project's declared role set, or nothing.
# Callers MUST treat empty as "could not read", never as "no roles declared". An unreadable BASE is
# empty even when a layer above it is readable: a set of only the additions would be read as complete.
kit_role_set() {
  local base
  base="$(_kit_role_base "$1")"
  [ -n "$base" ] || return 0
  kit_role_extend "$1" "$base"
}

# kit_role_display <repo-root> — the declared set rendered FOR USAGE TEXT, or, when the seam
# cannot be read, a sentence naming the seam. NEVER empty and NEVER a failure.
#
# The set is RENDERED from the seam at print time, never typed into a header: a typed copy drifts
# from the enforcement. It degrades to NAMING THE SEAM, never to a guess or an error: a usage
# request must always succeed (`process/contracts/issue-creation.md` § 3), and the kit's shipped
# set would be wrong about this project.
kit_role_display() {
  local set_
  set_="$(kit_role_set "$1" 2>/dev/null || true)"
  if [ -n "$set_" ]; then
    printf '%s' "$set_" | sed 's/|/ | /g'
  else
    printf 'as declared in scripts/githooks/commit-msg (ROLE_PREFIXES) — unreadable from here, so not listed'
  fi
}

# kit_role_resolve <repo-root> <stamped-default> — resolve the set an OPERATOR-SUPPLIED role is
# checked against. Sets two variables and echoes nothing:
#   KIT_ROLE_SET        the set to enforce against — never empty
#   KIT_ROLE_SRC        where it came from, in words, FOR PRINTING
#   KIT_ROLE_DEFAULTED  empty when derived; `1` when the default was used
#
# KIT_ROLE_DEFAULTED lets a caller decide whether to announce without matching on KIT_ROLE_SRC's
# prose.
#
# NOT kit_require_role, whose unreadable-hook policy is a named SKIP: `--role` is the OPERATOR'S
# value, and `process/contracts/issue-creation.md` § 3 refuses a value outside a declared enum. A
# skip would widen `--role` to anything on a tree whose hook is gone.
#
# THE DEFAULT IS NOT A SECOND COPY: a literal reached only when the authority is UNREADABLE cannot
# drift from it. It must SAY it is a fallback, so KIT_ROLE_SRC exists to be printed.
#
# THE DEFAULT IS AN ARGUMENT, and every caller's ROLE_SET_DEFAULT literal points here: it must be
# the kit's own set, and `kit-init --roles` edits no script (it writes process/ROLES). The POLICY lives here once; the VALUE lives in the caller.
#
# Globals, because the provenance must reach the operator alongside the set.
kit_role_resolve() {
  KIT_ROLE_SET="$(kit_role_set "$1" 2>/dev/null || true)"
  if [ -n "$KIT_ROLE_SET" ]; then
    KIT_ROLE_SRC="derived from scripts/githooks/commit-msg"
    [ "$KIT_ROLE_SET" = "$(_kit_role_base "$1")" ] \
      || KIT_ROLE_SRC="$KIT_ROLE_SRC, extended by process/ROLES and process/roles.d/"
    KIT_ROLE_DEFAULTED=""
  else
    KIT_ROLE_SET="$(kit_role_extend "$1" "$2")"
    KIT_ROLE_SRC="THE KIT'S FALLBACK SET — commit-msg was not readable in this source, so this is not your project's declared role set"
    KIT_ROLE_DEFAULTED=1
  fi
}

# kit_role_member <set> <value> — status 0 if <value> is a member of the `|`-separated <set>.
# The value is an operator's, so it is compared as TEXT: the quoted pattern makes any glob or `|`
# inside it literal. Same idiom as kit_require_role's membership test, deliberately — one shape.
kit_role_member() {
  case "|$1|" in
    *"|$2|"*) return 0 ;;
  esac
  return 1   # return-class: predicate
}

# kit_require_role <repo-root> <tag> <knob-name> — refuse (kit_refuse, status 1) if <tag> is not a
# member of the declared set. Silent and 0 when it is.
#
# AN UNREADABLE HOOK IS A NAMED SKIP, not a pass or a failure: refusing every board operation on
# a tree whose hook was deleted is worse, and the hook still refuses a genuinely wrong tag.
kit_require_role() {
  local root="$1" tag="$2" knob="$3" set_
  set_="$(kit_role_set "$root")"
  if [ -z "$set_" ]; then
    echo "Note: could not read ROLE_PREFIXES from scripts/githooks/commit-msg — the role tag '$tag' was NOT checked against your declared set. If it is wrong, the commit-msg hook will refuse mid-operation." >&2
    return 0
  fi
  case "|$set_|" in
    *"|$tag|"*) return 0 ;;
  esac
  # kit-route: $knob=<tag> => the operator's act, named so in this Next: (no allow rule matches past a leading assignment)
  kit_refuse 1 role-tag-not-declared \
    "Error: the role tag '$tag' is not in this project's declared role set." \
    "         declared: $set_" \
    "       This script commits under that tag, and the commit-msg hook would reject it" \
    "       AFTER the board move had already been made — leaving uncommitted state in the" \
    "       shared kanban worktree that blocks every later board operation. Refusing first." \
    "Next: set the seat this script acts as, one of the declared tags above:  $knob=<tag> $0 ...  (the operator's act unattended: no allow rule matches a leading assignment);" \
    "       or, $(kit_role_unpulled_hint "$tag");" \
    "       or, $(kit_role_add_hint "$tag")." \
    "       NOTHING WAS CHANGED."
}

# kit_role_unpulled_hint <tag> — the one sentence that says what to do when the trunk declares a role this
# checkout lacks. `git pull` is no remedy on a feature branch (it reports up to date), so it says to merge.
kit_role_unpulled_hint() {
  printf 'if %s is declared on the trunk and this checkout lacks it, fetch the trunk and merge it into this branch (or run this from the trunk), then re-run' "$1"
}

# kit_role_add_hint <tag> — the one sentence that names the way a project adds a role after day one.
kit_role_add_hint() {
  printf 'to make %s a role of this project, add its line to process/ROLES and land that on the trunk (adding a role is the project'"'"'s decision: ask if it is not yours), then re-run' "$1"
}

# kit_refuse_role_not_declared <tag> — the refusal of an operator-supplied `--role` outside the set
# kit_role_resolve returned (KIT_ROLE_SET, KIT_ROLE_SRC): one text for every caller.
kit_refuse_role_not_declared() {
  kit_refuse 1 role-not-declared \
    "Error: --role must be $KIT_ROLE_SET (got '$1')." \
    "       That set is $KIT_ROLE_SRC." \
    "Next: re-run with --role set to one of: $KIT_ROLE_SET; or, $(kit_role_unpulled_hint "$1");" \
    "       or, $(kit_role_add_hint "$1")."
}

# kit_require_role_on_trunk <kwt-dir> <tag> <synced> <remote/trunk> <what> — the check that judges what the
# commit hook will judge: the role set the KANBAN WORKTREE holds, a copy of the trunk, because that is the
# tree the hook runs in. Call it after the sync and before any write. A tag the checkout declares and the
# trunk does not refuses `role-not-on-trunk`, naming the landing on the trunk (kit_role_add_hint's wording); when the sync was offline (<synced> is not
# `true`) the worktree is a stale copy and cannot say the tag is missing from the trunk, so it refuses
# `role-trunk-unread`, naming the reconnect. <what> names the tag as the operator gave it ("--role X").
# An unreadable set is not judged here: the hook refuses a wrong tag on its own.
kit_require_role_on_trunk() {
  local kwt="$1" tag="$2" synced="$3" ref="$4" what="$5" set_
  set_="$(kit_role_set "$kwt" 2>/dev/null || true)"
  [ -n "$set_" ] || return 0
  if kit_role_member "$set_" "$tag"; then
    return 0
  fi
  if [ "$synced" != true ]; then
    kit_refuse 1 role-trunk-unread \
      "Error: $what is not in the role set of the kanban worktree, and $ref could not be read (the fetch failed)." \
      "       The commit hook that judges the board commit reads the role set from that copy of the trunk:" \
      "       $set_" \
      "Next: restore the connection to ${ref%%/*}, then run this again; if $tag is declared only in this checkout, land the process/ROLES line or process/roles.d/ file that declares it on the trunk ($ref) first." \
      "       NOTHING WAS CHANGED."
  fi
  kit_refuse 1 role-not-on-trunk \
    "Error: $what is declared in this checkout but not on $ref." \
    "       The commit hook that judges the board commit reads the role set from the trunk's copy:" \
    "       $set_" \
    "Next: land the process/ROLES line or process/roles.d/ file that declares $tag on the trunk ($ref), then re-run; or re-run as a role the trunk already declares (listed above)." \
    "       NOTHING WAS CHANGED."
}
