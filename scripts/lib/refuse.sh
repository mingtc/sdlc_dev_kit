#!/usr/bin/env bash
# KIT-CLASS: KIT — the one refusal helper. See process/EXTRACTION.md.
#
# kit_refuse <status> <rule-id> <message…> — a refusal that leaves a countable record.
#
#   1. prints <message…> to stderr, one argument per line;
#   2. writes ONE progress record through lib/progress-record.sh: class `error`, the script that
#      was run as actor (`<name>.sh`), the first message line as description, `refusal=<rule-id>`;
#   3. exits <status>.
#
#   kit_refuse 1 card-not-found "Error: <id> is in no progress/ folder." "Next: <the step that clears it>"
#
# THE NEXT LINE. Every message carries one argument opening `Next: `: the concrete command or
# step that clears the refusal honestly, or, where no honest route lies inside the caller's
# authority, the escalation — `./scripts/ask.sh --role <role> "<question>" --default "<working
# default>"`, or stop and hand off. A refusal that names only what is wrong leaves the agent that
# hit it to invent a way out. The self-test reads that line from every call.
#
# <status> is an integer 1-255. <rule-id> follows the convention in
# process/contracts/progress-record.md § 5b (stable, kebab-case, named for the rule).
#
# THE RECORD NEVER DECIDES THE REFUSAL: with the writer absent or its directory unwritable, the
# message and the status are unchanged.
#
# A MALFORMED CALL (bad status, bad rule id, no message) still refuses, never exits 0: it names
# itself on stderr, prints the message, records `refusal=kit-refuse-malformed`, and exits the
# given status, or 70 when the status itself is bad.
#
# CALLED INSIDE $( … ) IT EXITS ONLY THE SUBSHELL.
#
# THE KINDS OF NONZERO EXIT. Every nonzero `exit` in a shipped shell program is one of:
#
#   REFUSAL   the state forbids the act, and the same command with well-formed arguments would be
#             refused again until something is done. It goes through kit_refuse, with a `Next:` line.
#   USAGE     the arguments are malformed (an unknown option, a missing value, a surplus
#             positional); the answer is the script's usage text, which is the route. It stays an
#             `exit`, on a line that calls `usage` before it (`usage >&2; exit 2`), inside the
#             `need_val` guard, or carrying `# exit-class: usage` where the usage call is on an
#             earlier line.
#   INTERNAL  a tool or I/O step failed, or the script relays or computes a status no flag of the
#             caller's asked for (one a flag asked for is a PREDICATE); no state of the caller's forbids
#             anything. The line carries `# exit-class: internal` and the message says what failed.
#   PREDICATE the caller asked for a status by a flag (a `--check`), and the status is the answer: no state
#             of the caller's forbids anything, so it prints no Next: and leaves no refusal record. The line
#             carries `# exit-class: predicate` and the message says what the status means, and the exit sits
#             inside an `if` on the variable that flag's `--<flag>)` case arm sets (the self-test reads that).
#
# A hook that must still block when this helper cannot load keeps its `exit` after a guarded
# `kit_refuse` call, marked `# exit-class: fallback` within 12 lines below that call.
#
# A check that reads the project's state (a card's column, a file, a git ref, a declared value) is a
# REFUSAL, whatever exit status it uses; do not mark it usage, internal or predicate to avoid the helper.
# It is a PREDICATE only where the caller asked for that status by a flag and the run without the flag
# exits 0 on the same state. The self-test fails any nonzero exit that is none of these.
#
# THE KINDS OF NONZERO RETURN. A function in a shipped lib/ file returns nonzero as one of:
#
#   REFUSAL   the state forbids the act. If the op ends there, the function calls kit_refuse
#             itself (a lock held, a worktree that holds unpublished work). Only where the
#             caller must keep control to report what was and was not done does it `return`;
#             that line carries `# return-class: refusal` and a `Next: ` line printed in the
#             same function, within the 25 lines above it.
#   PREDICATE the function answers a question or reports what it found, and its caller decides
#             (a lookup, a membership test, a load that names what was missing): `# return-class: predicate`.
#   USAGE     the call is malformed; the message names the signature: `# return-class: usage`.
#   INTERNAL  a tool or I/O step failed, or the library could not load: `# return-class: internal`
#             (or, on a load check that also exits when not sourced, `# exit-class: internal`).
#   RELAY     the status is another classified function's own, passed on: `# return-class: relay`.
#
# COLLECTING SEVERAL REFUSALS INTO ONE. A check that finds several independent defects in one pass
# (lib/qa-gate.sh's QA Verdict table) names them all in one refusal, so its reader fixes them in one
# commit. It sets `local _KIT_REFUSE_COLLECT=<a file it made>` around its refusal blocks: while that
# is set, each kit_refuse call that carries a `Next:` line appends its status, rule id and message to
# the file and RETURNS 1, its one refusal by return. The call sites stay literal `kit_refuse <status>
# <rule-id>`, so the censuses that read them still see every id. The check then calls
#
#   kit_refuse_flush <file> <head>
#
# which removes the file and: with nothing collected, returns 0; with one refusal, prints, records and
# exits exactly as that kit_refuse call would have; with several, prints <head> with its literal `<n>`
# replaced by the count and `<rule ids>` by the rule ids joined by ", " (text, never a printf format, so
# a `%` in it prints as itself), then each refusal's own lines in the order collected, writes ONE
# record, `refusal=<the first rule id>` with that line as its description, and exits the first's
# status. The collector is a shell variable, never exported, and loading this file clears it, so no
# environment can turn another script's refusal into a return. A call that does not collect (malformed,
# no `Next:`, or a file that will not take it) refuses at once and removes the file. KNOWN LIMIT: a
# signal that ends the shell inside the window leaves the file behind, in $TMPDIR, never the project.
unset _KIT_REFUSE_COLLECT

# THE ONE git. A person's settings change what git prints, and a reader of the plain form then finds nothing, or a wrong thing. Every script
# that loads this file reads git through this function, which sets back:
#   color.diff, color.grep       colour: codes stand before a hunk's `@@` and round a file's name
#   log.showSignature            signature: its line stands before the commit's own
#   log.showRoot                 root: the first commit shows no change
#   log.follow                   follow: git before 2.42 aborts on one path pattern
#   status.showUntrackedFiles    untracked: a new file is not listed
#   push.followTags              tags: a push takes a person's own tags along, a release's before its commit is in
# What `-c` does not reach (a diff program, an attribute, GIT_DIFF_OPTS) the call itself turns off. The hooks git starts are given these
# settings too. Signing, exit statuses and, but for colour, output on a terminal are git's own.
git() {
  command git -c color.diff=false -c color.grep=false -c log.showSignature=false -c log.showRoot=true -c log.follow=false \
    -c status.showUntrackedFiles=normal -c push.followTags=false "$@"
}

if ! command -v kit_progress >/dev/null 2>&1; then
  if [ -r "$(dirname "${BASH_SOURCE[0]}")/progress-record.sh" ]; then
    # shellcheck source=progress-record.sh
    . "$(dirname "${BASH_SOURCE[0]}")/progress-record.sh" 2>/dev/null || true
  fi
fi

kit_refuse() {
  local status="${1:-}" rule="${2:-}" bad="" top actor
  if [ "$#" -ge 2 ]; then shift 2; else shift "$#"; fi

  case "$status" in
    ''|*[!0-9]*|0*|????*) bad="status '$status' is not an integer 1-255" ;;
    *) [ "$status" -le 255 ] || bad="status '$status' is not an integer 1-255" ;;
  esac
  case "$rule" in
    # Explicit letters, not a range: under bash 3.2 with a UTF-8 locale a range like [a-z] also matches capitals.
    [abcdefghijklmnopqrstuvwxyz]*) case "$rule" in *[!abcdefghijklmnopqrstuvwxyz0-9-]*|*-|*--*) bad="${bad:+$bad; }rule id '$rule' is not kebab-case" ;; esac ;;
    *) bad="${bad:+$bad; }rule id '$rule' is not kebab-case" ;;
  esac
  [ "$#" -gt 0 ] && [ -n "${1:-}" ] || bad="${bad:+$bad; }no message"

  # The actor is the script that was run: the outermost file on the call stack.
  top="${BASH_SOURCE[$(( ${#BASH_SOURCE[@]} - 1 ))]:-$0}"
  [ "$top" != "${BASH_SOURCE[0]}" ] || top="$0"
  actor="${top##*/}"

  if [ -n "$bad" ]; then
    printf 'kit_refuse: malformed call from %s — %s.\n' "$actor" "$bad" >&2
    case "$status" in ''|*[!0-9]*|0*|????*) status=70 ;; *) [ "$status" -le 255 ] || status=70 ;; esac
    rule="kit-refuse-malformed"
  fi

  # Collected (the header): a well-formed refusal that names its route is kept for kit_refuse_flush; any other call refuses now, and the
  # collection ends with it: its file is removed, since no flush will run.
  if [ -n "${_KIT_REFUSE_COLLECT:-}" ]; then
    if [ -z "$bad" ]; then
      case "$*" in
        *"Next: "*)
          { printf 'R %s %s\n' "$status" "$rule"; printf '%s\n' "$@" | sed 's/^/M /'; } >> "$_KIT_REFUSE_COLLECT" 2>/dev/null \
            && return 1   # return-class: refusal
          ;;
      esac
    fi
    rm -f "$_KIT_REFUSE_COLLECT" 2>/dev/null
  fi

  [ "$#" -eq 0 ] || printf '%s\n' "$@" >&2

  if command -v kit_progress >/dev/null 2>&1; then
    kit_progress "$actor" error "${1:-kit_refuse: malformed call ($bad)}" "refusal=$rule" >/dev/null 2>&1 || true
  fi
  exit "$status"
}

# kit_refuse_flush <file> <head> — ends a collection (the header's COLLECTING SEVERAL REFUSALS INTO ONE).
kit_refuse_flush() {
  local file="$1" head="$2" body line n=0 status="" rule="" ids="" desc="" top actor
  body="$(cat "$file" 2>/dev/null)"; rm -f "$file" 2>/dev/null
  [ -n "$body" ] || return 0
  while IFS= read -r line; do
    case "$line" in
      "R "*) n=$((n + 1)); line="${line#R }"
             [ -n "$status" ] || { status="${line%% *}"; rule="${line#* }"; }
             ids="${ids:+$ids, }${line#* }" ;;
      "M "*) [ -n "$desc" ] || desc="${line#M }" ;;
    esac
  done <<< "$body"
  if [ "$n" -gt 1 ]; then
    desc="${head/<n>/$n}"; desc="${desc/<rule ids>/$ids}"
    printf '%s\n' "$desc" >&2
  fi
  printf '%s\n' "$body" | sed -n 's/^M //p' >&2
  top="${BASH_SOURCE[$(( ${#BASH_SOURCE[@]} - 1 ))]:-$0}"
  [ "$top" != "${BASH_SOURCE[0]}" ] || top="$0"
  actor="${top##*/}"
  if command -v kit_progress >/dev/null 2>&1; then
    kit_progress "$actor" error "$desc" "refusal=$rule" >/dev/null 2>&1 || true
  fi
  exit "$status"
}

# kit_config_loads <scripts/config.sh> — called before a script sources the seam: refuses a file that is there and does not
# load, with the shell's own words, so an edit gone wrong is never reported as a missing file. An absent file is the caller's
# refusal. It is tried in a subshell because bash 3.2 ends the script inside a `.` that meets a syntax error or, under `set -e`, a
# command that fails. So a caller with `set -e` has it tried twice: without, for the file's own words, then as the caller reads it.
kit_config_loads() {
  local err rc e=""
  [ -f "$1" ] || return 0
  case "$-" in *e*) e=1; set +e ;; esac
  err="$( { ( . "$1" ) >/dev/null; } 2>&1 )"; rc=$?
  if [ -n "$e" ]; then
    [ "$rc" -ne 0 ] || { err="$( { ( set -e; . "$1" || exit $? ) >/dev/null; } 2>&1 )"; rc=$?; }
    set -e
  fi
  [ "$rc" -ne 0 ] || return 0
  [ -n "$err" ] || err="nothing: a command in it ended with status $rc and printed no error."
  kit_refuse 1 config-seam-unloadable \
    "Error: scripts/config.sh is there and does not load, so its values cannot be read (process/contracts/config-seam.md). The shell says:" \
    "$(printf '%s\n' "$err" | sed 's/^/       /')" \
    "Next: correct what that names where it stands (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run. Do not take back an older copy of scripts/config.sh: that would discard the edit."
}

# kit_require_issue_id <id> <what> — refuse (usage, exit 2) an <id> that is not one card's full id:
# the project's prefix (a letter, then letters and digits), a dash, digits. A bare prefix, or an id with
# text after its number, would match more than the card named, because the board lookups read `<id>-*.md`.
# <what> names the argument in the message. It exits, so call it outside $( … ).
kit_require_issue_id() {
  [[ "$1" =~ ^[A-Za-z][A-Za-z0-9]*-[0-9]+$ ]] && return 0
  if [[ "$1" =~ ^[A-Za-z][A-Za-z0-9]*-[0-9]+-s[0-9]+$ ]]; then
    kit_refuse 2 issue-id-malformed \
      "Error: '$1' is a subtask id, not an issue id — $2 takes a card's full id. Nothing was read or changed." \
      "Next: move a slice with  ./scripts/subtask.sh move $1 <target> --role <role>  (a decomposition's parent is moved with its own id)."
  fi
  kit_refuse 2 issue-id-malformed \
    "Error: '$1' is not an issue id — $2 takes one card's full id: the project's prefix, a dash, then digits (for example ABC-012)." \
    "       A bare prefix, or an id with more after its number, would match other cards. Nothing was read or changed." \
    "Next: name the card by its full id (ls progress/*/ lists them) and re-run."
}

# kit_sq <text>: <text> as one shell word in single quotes, for a command a script prints.
# kit_shq <text>: the same, bare where no character of it needs quoting. A printed command that carries a path goes through
# one of the two: a folder's name may hold a space or an apostrophe, and the command is pasted as it is printed.
kit_sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }
kit_shq() { case "$1" in ''|*[!A-Za-z0-9_./+:@%,=-]*) kit_sq "$1" ;; *) printf '%s' "$1" ;; esac; }
# kit_psq <path>: kit_sq for a path a printed git command takes. Git reads such a path as a pattern, so `git checkout HEAD -- 'docs/[a].md'`
# also writes over docs/a.md: a name with a pattern character, or a leading `:`, gets git's own mark for "exactly this path".
kit_psq() { case "$1" in *[]*?[\\]*|:*) kit_sq ":(literal)$1" ;; *) kit_sq "$1" ;; esac; }

# kit_trunk_fetch <directory> <remote> <branch>: the command, as text, that brings a remote's trunk to the clone at <directory>. A clone of one branch
# fetches that branch alone, so its fetch settings gain the trunk's line, or the next plain fetch leaves the trunk behind. Where a wildcard fetches every
# branch they are left alone: a line that names one branch fails every plain fetch once that branch is renamed on the remote.
kit_trunk_fetch() {
  printf '%s' "git fetch $2 +$3:refs/remotes/$2/$3"
  if ! git -C "$1" config --get-all "remote.$2.fetch" 2>/dev/null | grep -E '^[+]?refs/heads/[*]:' >/dev/null; then
    # kit-route: git remote set-branches => the operator's act, named so by every caller
    printf '%s' " && git remote set-branches --add $2 $3"   # the operator's act
  fi
}

# kit_hooks_replaced <root>: what wiring core.hooksPath to scripts/githooks is about to stop, as the text to print once it is wired;
# nothing where no hook of the project's own is in force. Git runs the hooks of one directory only. Call it BEFORE the config is set.
kit_hooks_replaced() {
  local was dir f names=""
  was="$(git -C "$1" config --get core.hooksPath 2>/dev/null || true)"
  case "$was" in /dev/null|scripts/githooks|*/scripts/githooks) return 0 ;; esac
  dir="$(cd "$1" && f="$(git rev-parse --git-path hooks 2>/dev/null)" && cd "$f" 2>/dev/null && pwd -P || true)"
  if [ -n "$dir" ]; then
    for f in "$dir"/*; do
      [ -f "$f" ] && [ -x "$f" ] || continue
      case "${f##*/}" in *.*|_*) continue ;; esac   # git's *.sample files, a hook manager's own helpers
      names="${names:+$names, }${f##*/}"
    done
  fi
  [ -n "$was" ] || [ -n "$names" ] || return 0
  [ -n "$names" ] || { printf '%s\n' "  Note: core.hooksPath was '$was', where no hook that runs was found; it is scripts/githooks now."; return 0; }
  if [ -n "$was" ]; then was="core.hooksPath was '$was'"; else was="they are in .git/hooks"; fi
  printf '%s\n' "  ⚠ YOUR OWN GIT HOOKS NO LONGER RUN: $was${names:+ ($names)}, and git runs the hooks of one directory only." \
    "    The files are still there. To keep a check, call it from the kit's hook of the same name in scripts/githooks/" \
    "    (a later kit upgrade then offers that hook as a merge), or make it a gate in scripts/verify.sh."
}
