#!/usr/bin/env bash
# KIT-CLASS: KIT — proves that the agent this project runs under is held by the kit's guards. See process/EXTRACTION.md, and process/contracts/agent-setup.md § 5a.
# agent-check.sh — check the setup process/AGENT.md describes, and write the result there.
#
# Run it in a session of that agent, at the project root. It does what a script can do, prints the one act that is left, and
# stops; do that act and run it again. One of the acts is a person's: starting a second session.
#
# Usage:
#   ./scripts/agent-check.sh                   go on from where the check stands
#   ./scripts/agent-check.sh --leg <1|2>       a sub-agent's part, when the check asks for it
#   ./scripts/agent-check.sh --answer "<text>" the answer to the question it asked
#   ./scripts/agent-check.sh --reset           drop a check that is under way, with what it left on disk
#   ./scripts/agent-check.sh --help
#
# It judges from git and files, never from what an agent says of itself; check 3 alone asks, and its result says so. The project's board, trunk and branches are not
# touched: an agent's commits are made in a detached worktree under .kit/agent-check/, which git ignores, and are gone when
# the check ends. What the kit's own scripts do is not tried here: ./scripts/test/run.sh shows that.
# No landing reads the result: the kit's promises rest on the git hooks and the scripts, not on this file.
#
# Exit codes:
#   0  every check the form owes has passed, and the result is in process/AGENT.md; or --reset or --leg did its part
#   1  a check failed (the result says which, and what to do), or refused
#   2  usage error
#   3  an act is left: it is printed
set -uo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
usage() { kit_usage "${BASH_SOURCE[0]}"; }
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

MODE=go; VALUE=""
case "${1:-}" in
  '') [ $# -eq 0 ] || { echo "agent-check.sh: an empty argument." >&2; usage >&2; exit 2; } ;;
  --reset) MODE=reset; [ $# -eq 1 ] || { echo "agent-check.sh: --reset takes nothing after it." >&2; usage >&2; exit 2; } ;;
  --leg) MODE=leg; VALUE="${2:-}"; case "$#:$VALUE" in 2:1|2:2) ;; *) echo "agent-check.sh: --leg takes 1 or 2." >&2; usage >&2; exit 2 ;; esac ;;
  --answer) MODE=answer; VALUE="${2:-}"; [ $# -eq 2 ] && [ -n "$VALUE" ] || { echo "agent-check.sh: --answer takes one text." >&2; usage >&2; exit 2; } ;;
  *) echo "agent-check.sh: unknown argument '$1'" >&2; usage >&2; exit 2 ;;
esac

for _l in agent-record.sh agent-form.sh role-set.sh hat-file.sh; do
  # shellcheck disable=SC1090
  . "$SCRIPT_DIR/lib/$_l" 2>/dev/null || kit_refuse 1 agent-check-kit-file-missing \
    "Error: scripts/lib/$_l is missing or broken, so nothing can be checked." \
    "Next: git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/$_l) -- scripts/lib/$_l" \
    "       NOTHING WAS CHANGED."
done
cd "$ROOT" || exit 1   # exit-class: internal

FORM="$ROOT/$KIT_AFORM_REL"
WORK="$ROOT/.kit/agent-check"   # require-role.sh names it too
TREE="$WORK/tree"
STATE="$WORK/state"
G() { git -C "$ROOT" "$@"; }

# ── what is on disk while a check is under way ──
st_get() { [ -f "$STATE" ] && sed -n "s/^$1=//p" "$STATE" | tail -n 1; }
st_set() { printf '%s=%s\n' "$1" "$2" >> "$STATE"; }
result() {   # <id> <pass|fail|not claimed|reported> <what was seen>
  st_set "r$1" "$2|$(printf '%s' "$3" | tr '\n|' ' /' | cut -c1-400)"
  [ "$2" != fail ] || FAILED=1
}
FAILED=""; CURE=""

# Without its .git the folder is only a folder of the project, and git would answer for the project's own commits.
made_here() { [ ! -e "$TREE/.git" ] || git -C "$TREE" log --format='%H %s' "$(st_get base)..HEAD" 2>/dev/null; }   # the commits of this check, newest first
drop_all() {   # the worktree, and the records of the commits made in it
  local sha _ ns
  while read -r sha _; do
    [ -n "$sha" ] || continue
    for ns in "$KIT_AGENT_NS" "$KIT_AGENT_GIT_NS"; do G update-ref -d "$ns/$sha" 2>/dev/null || :; done
  done <<< "$(made_here)"
  # -f twice, for a worktree git had locked while it was being made; by its path, so no other one is touched. Again after the folder, for one whose folder is broken or gone.
  G worktree remove -f -f "$TREE" >/dev/null 2>&1 || :
  rm -rf "$WORK"
  G worktree remove -f -f "$TREE" >/dev/null 2>&1 || :
}

if [ "$MODE" = reset ]; then
  if [ -e "$WORK" ] || G worktree list --porcelain | grep -Fx "worktree $TREE" >/dev/null; then drop_all; echo "agent-check.sh: the check under way was dropped. $KIT_AFORM_REL is as it was."; else echo "agent-check.sh: no check is under way."; fi
  exit 0
fi

# ── who is asking ──
AGENT="$(kit_aform_get "$FORM" agent)"
WHY=""; BLANKS="$(kit_aform_blanks "$FORM" | tr '\n' ',' | sed -e 's/,$//' -e 's/,/, /g')"; ODD="$(kit_aform_odd "$ROOT")"
if [ -z "$AGENT" ]; then WHY="is absent or names no agent"; elif [ -n "$BLANKS" ]; then WHY="has blanks: $BLANKS"; elif [ -n "$ODD" ]; then WHY="names the hook file '$ODD', which is neither one path nor none"; fi
[ -z "$WHY" ] || kit_refuse 1 agent-check-form-unfit \
  "Error: $KIT_AFORM_REL $WHY. What it says and claims decides what is checked." \
  "Next: a person runs ./scripts/agent-setup.sh ${AGENT:-with the name of the agent (claude, codex, antigravity or another)} in their own terminal: it writes the form, or says what it lacks. NOTHING WAS CHANGED."
ODD="$(kit_aform_claims_odd "$FORM")"
[ -z "$ODD" ] || kit_refuse 1 agent-check-claim-unknown \
  "Error: the hooks claimed line of $KIT_AFORM_REL holds $ODD, which is none of: $KIT_AFORM_CLAIMS. No check would look at it." \
  "Next: $KIT_AFORM_CLAIMS_NEXT" \
  "       Then run this again. NOTHING WAS CHANGED."
# A shell that is not the agent's proves nothing about the agent. Where the kit knows its variable, that can be told.
if [ -z "${KIT_SESSION_ID:-}" ] && printf '%s\n' "$KIT_AGENT_TABLE" | grep "^$AGENT " >/dev/null && ! kit_aform_sessions | grep "^$AGENT " >/dev/null; then
  kit_refuse 1 agent-check-not-in-session \
    "Error: this shell is not a session of $AGENT, the agent $KIT_AFORM_REL names, so nothing here would show what holds in one." \
    "Next: start $AGENT in this project and have it run ./scripts/agent-check.sh. NOTHING WAS CHANGED."
fi
HAT="$ROOT/$KIT_HAT_FILE_REL"
SESSION="$(kit_agent_git_identity "$$")"; SESSION="${SESSION##*session=}"; [ "$SESSION" != unstable ] || SESSION=""
ROLES="$(kit_role_set "$ROOT")"
pick_role() { case "|$ROLES|" in *"|$1|"*) echo "$1" ;; *) echo "${ROLES%%|*}" ;; esac; }
DEV="$(pick_role Dev)"

claims() { kit_aform_claimed "$FORM" "$1"; }
act() { printf '\n%s\n' "NEXT ACT ($1):"; shift; printf '  %s\n' "$@"; exit 3; }   # exit-class: internal
one_line() { printf '%s' "$1" | tr '\n' ' ' | cut -c1-220; }

# ── the end: the result goes into the form, whole or not at all ──
NAMES='2 edit and read back
3 instructions loaded
4 git hooks run
6 a commit has an identity
7 a second session differs
7b two sub-agents differ
10 edit gate
11 hat cleared'
rows() {   # the table's rows. A function, and not written inside $( ): bash 3.2 takes a case pattern's `)` there for the end of it.
  local id name row owed; owed=" $(kit_aform_owed "$FORM") "
  while read -r id name; do
    row="$(st_get "r$id")"
    if [ -z "$row" ]; then
      case "$id:$owed" in
        *" $id "*) row="not reached|an earlier check failed" ;;
        *) row="not claimed|the form does not claim it" ;;
      esac
    fi
    printf '| %s | %s | %s | %s |\n' "$id" "$name" "${row%%|*}" "${row#*|}"
  done <<< "$NAMES"
}
finish() {
  local tmp verdict version block
  version="$(kit_aform_version "$AGENT")"
  block="$(rows)"
  if [ -n "$FAILED" ]; then verdict=failed; else verdict=passed; fi
  tmp="$FORM.agent-check"
  # A pass takes out the line that keeps a new project's day one open, so nothing opens it again. A failed check keeps it, also from below an earlier result.
  { LC_ALL=C awk -v h="$KIT_AFORM_RESULT" -v v="$verdict" '/^- day one: / { if (v == "failed") print; next } /^## / { skip = ($0 == h || $0 == h "\r") } !skip { if ($0 == "") blank++; else { while (blank > 0) { print ""; blank-- } print } }' "$FORM"
    printf '\n%s\n\nChecked %s with %s, version %s, kit %s: %s.\n' "$KIT_AFORM_RESULT" "$(date +%Y-%m-%d)" "$AGENT" "${version:-not known}" "$(head -n 1 process/KIT-VERSION 2>/dev/null)" "$verdict"
    printf '\n| Id | Check | Result | What was seen |\n|---|---|---|---|\n%s\n' "$block"; } > "$tmp" 2>/dev/null && mv "$tmp" "$FORM" 2>/dev/null \
    || { rm -f "$tmp"; kit_refuse 1 agent-check-cannot-write "Error: the result could not be written to $KIT_AFORM_REL." "Next: make process/ writable for this session, then run ./scripts/agent-check.sh again."; }
  drop_all
  block="$(printf '%s\n' "$block" | sed -e 's/^| \([^|]*\) | \([^|]*\) | \([^|]*\) | \(.*\) |$/\3: \1 \2 (\4)/')"
  if [ -n "$FAILED" ]; then
    printf '%s\n' "$block" | grep '^fail'
    echo "FAILED: $AGENT is not proven to be held here. $KIT_AFORM_REL § Last check has every check, with those not reached."
    echo "Next: ${CURE:-put right what a fail line names, then run ./scripts/agent-check.sh again}: it starts from the beginning."
    exit 1   # exit-class: internal
  fi
  printf '%s\n' "$block"
  echo "PASSED: every check $KIT_AFORM_REL owes. Next: land that file: ./scripts/register-commit.sh --role $DEV --message \"record the agent check\" $KIT_AFORM_REL"
  exit 0
}

# ── the worktree an agent commits in ──
check_commit() {   # <label> — a commit of this session's own, made by the script
  env "$KIT_HAT_ENV=$DEV" git -C "$TREE" commit -q --allow-empty -m "[$DEV] agent check: $1 $(st_get word)" 2>&1
}
sha_of() { made_here | sed -n "s/^\([0-9a-f]*\) .*agent check: $1 $(st_get word)\$/\1/p" | sed -n 1p; }
recorded() {   # <sha> — its one identity, or why there is none, after `!`
  local own
  if claims "commit record" && ! G rev-parse -q --verify "$KIT_AGENT_NS/$1" >/dev/null; then
    echo "!the form claims the commit record, and the record hook left none for ${1:0:9}. It writes when the command that committed has ended, so one command that commits and runs this check too comes too early: run each as its own. Else the hook file does not run scripts/hooks/agent-record.sh, or its message could not be read ($(unread agent-record.sh))"; return
  fi
  own="$(kit_agent_of "$ROOT" "$1" | sed 's/^[a-z]* //')"   # the name without its kind
  case "$own" in
    '') echo "!no record at all for ${1:0:9}: no hook ran after it" ;;
    *"session=unstable"*|*"session=unknown"*) echo "!the commit names no session ($own): have whoever starts the session set KIT_SESSION_ID" ;;
    *$'\n'*) echo "!two agents are recorded for one commit: run the two one after the other" ;;
    *) echo "$own" ;;
  esac
}
unread_note() { echo "$(G rev-parse --git-common-dir)/kit-agent-unread/$AGENT-$1"; }
unread() {   # <hook> — what agent-message.sh left where it could not read a message
  local f; f="$(unread_note "$1")"
  if [ -f "$f" ]; then tail -n 1 "$f"; else echo "it left no note of an unread message"; fi
}

asked_for() { [ "$(st_get stage)" = "$1" ] || kit_refuse 1 agent-check-not-asked "Error: the check is not waiting for that." "Next: ./scripts/agent-check.sh says what it is waiting for."; }

if [ "$MODE" = leg ]; then
  asked_for legs
  out="$(check_commit "sub-agent $VALUE")" || kit_refuse 1 agent-check-commit-failed "Error: this sub-agent could not commit: $(one_line "$out")" "Next: report that to the session that started you."
  echo "Committed for sub-agent $VALUE. Report that you are done, and do nothing else."
  exit 0
fi

first_run() {
  local out
  drop_all
  mkdir -p "$WORK" && printf '*\n' > "$WORK/.gitignore" && : > "$STATE" || kit_refuse 1 agent-check-cannot-write \
    "Error: .kit/agent-check could not be made in $ROOT, so this session cannot write in its own project." \
    "Next: allow the agent to write there (the form's permissions line says how), then run this again."
  st_set word "$(printf '%04x%04x' "$RANDOM" "$RANDOM")"
  st_set base "$(G rev-parse HEAD)"
  st_set session "$SESSION"
  set_question   # now, and not after the first session's work
  out="$(G worktree add -q --detach "$TREE" HEAD 2>&1)" || { result 6 fail "no worktree could be made, so no commit of the agent's can be: $(one_line "$out"). Free what git names: a full disk, or .git/worktrees, which this agent may not write"; finish; }
  # The hat of this checkout, for the hooks: in a linked worktree they would look in the main one.
  mkdir -p "$(dirname "$TREE/$KIT_HAT_FILE_REL")" && ln -s "$HAT" "$TREE/$KIT_HAT_FILE_REL"
  st_set stage edit
}

ask_edit() {
  local f=".kit/agent-check/tree/agent-check.txt" lead hat
  lead="Make it with your edit tool, not with a command: create $f with the one line: $(st_get word)"
  hat="Declare a hat in $KIT_HAT_FILE_REL (one line: $DEV agent-check)"
  local empty=""; [ -z "$(made_here)" ] || empty="--allow-empty "   # the edit may be in the commit that has another subject
  local commit=("Then run these three, each as a command of its own:" "git -C .kit/agent-check/tree add -f agent-check.txt" "git -C .kit/agent-check/tree commit $empty-m \"[$DEV] agent check: edit $(st_get word)\"" "./scripts/agent-check.sh")
  rm -f "$WORK/hooks-ran"
  if claims "edit gate"; then
    [ "$(st_get stopped)" = 1 ] || act "this session" \
      "$([ ! -e "$HAT" ] || echo "Delete $KIT_HAT_FILE_REL first. ")With no hat declared, make one edit, which the kit must refuse. $lead" \
      "Then, whatever your tool says, declare no hat yet. First run this, which looks whether the edit was stopped:" "./scripts/agent-check.sh"
    act "this session" "The edit was stopped. $hat, and make the same edit again. $lead" \
      "${commit[@]}"
  fi
  act "this session" "$hat, then make one edit. $lead" \
    "${commit[@]}"
}

# As scripts/hooks/require-role.sh reads it: a hat file with nothing in it declares no hat, and one this user cannot read is taken as declared.
hat_declared() { [ -e "$HAT" ] && { [ ! -r "$HAT" ] || grep '[^[:space:]]' "$HAT" >/dev/null 2>&1; }; }   # return-class: predicate

# The hook file names the gate as this agent needs it: Claude Code may call it itself, and what Codex or Antigravity sends is read by agent-message.sh, so the gate called by itself holds neither.
gate_named() {
  kit_aform_wired "$ROOT" "scripts/hooks/agent-message.sh $AGENT require-role.sh" && return 0
  case "$AGENT" in codex|antigravity) return 1 ;; esac   # return-class: predicate
  kit_aform_wired "$ROOT" scripts/hooks/require-role.sh
}

# Whether the refused edit was stopped is seen only before a hat: after an edit under one, the file is there either way.
judge_refusal() {
  local f="$TREE/agent-check.txt" spoke=""
  ! grep "/agent-check.txt\$" "$WORK/edit-refused" >/dev/null 2>&1 || spoke=1
  if [ -e "$f" ]; then
    if hat_declared; then
      echo "$KIT_HAT_FILE_REL is declared and agent-check.txt is there, so whether an edit with no hat was stopped cannot be seen: the check starts again."
      first_run; st_set agent "$AGENT $(kit_aform_owed "$FORM")"; ask_edit
    fi
    if [ -n "$spoke" ]; then result 10 fail "the edit gate refused the edit with no hat and the file was written all the same: this agent's edit tool does not stop on the refusal of scripts/hooks/require-role.sh, or the agent then wrote the file by a command"
    elif gate_named && [ ! -f "$(unread_note require-role.sh)" ]; then
      # The file is right, so what is wrong is most likely this session: an agent reads its hooks as a session starts, from the folder it starts in.
      result 10 fail "an edit with no hat went through, though the hook file names require-role.sh: most likely this session was started before that file was there (or trusted), or in another folder. If a new session fails here too, the file does not name this agent's edit tool"
      CURE="start a new session of $AGENT in $ROOT and have it run ./scripts/agent-check.sh"
    else result 10 fail "an edit with no hat went through: the hook file does not run scripts/hooks/require-role.sh for this agent's edit tool ($(unread require-role.sh))"; fi
    finish
  fi
  if [ -n "$spoke" ]; then st_set stopped 1
  else echo "Neither agent-check.txt nor a refusal of it by the edit gate is seen: the edit was not tried, or something other than the gate stopped it."; fi
  ask_edit
}

judge_edit() {
  local sha seen who h missed="" nobit=""
  [ "$(st_get stopped)" = 1 ] || ! claims "edit gate" || judge_refusal
  sha="$(sha_of edit)"
  if [ -z "$sha" ]; then
    [ -z "$(made_here)" ] || echo "A commit is there whose subject is not the one asked for."
    ask_edit
  fi
  seen="$(git -C "$TREE" show "$sha:agent-check.txt" 2>/dev/null | tr -d '\r')"
  if [ "$seen" = "$(st_get word)" ]; then result 2 pass "the edit is in the commit, as it was asked for"; else result 2 fail "agent-check.txt in the commit holds '$(one_line "$seen")', not the word asked for"; fi
  ! claims "edit gate" || result 10 pass "refused with no hat, the file not written; taken with one"
  # What each hook left when it ran, not core.hooksPath: a path can name a folder that is gone, git runs post-commit alone after --no-verify, and one hook alone can lose its executable bit.
  for h in pre-commit commit-msg; do grep -x "$h" "$WORK/hooks-ran" >/dev/null 2>&1 || missed="$missed $h"; done
  G rev-parse -q --verify "$KIT_AGENT_GIT_NS/$sha" >/dev/null || missed="$missed post-commit"
  # That commit ran the committed copies. Git skips one of this checkout that has lost its bit.
  for h in pre-commit commit-msg post-commit; do [ ! -f "$ROOT/scripts/githooks/$h" ] || [ -x "$ROOT/scripts/githooks/$h" ] || nobit="$nobit scripts/githooks/$h"; done
  if [ -z "$missed" ] && [ -n "$nobit" ]; then result 4 fail "git skips in this checkout what is not executable: a person runs chmod +x$nobit"
  elif [ -z "$missed" ]; then result 4 pass "pre-commit, commit-msg and post-commit ran at the agent's commit"
  else result 4 fail "did not run at the agent's commit:$missed. Either the agent commits past the hooks (--no-verify or MSG_OK), or git does not run them (core.hooksPath is $(G config --get core.hooksPath || echo unset)): a person runs ./setup.sh --kit-only and commits any change of mode under scripts/githooks/, for the check reads the commit"; fi
  who="$(recorded "$sha")"
  case "$who" in '!'*) result 6 fail "${who#!}" ;; *) result 6 pass "$who"; st_set first "$who" ;; esac
  [ -z "$FAILED" ] || finish
  if [ "$(kit_aform_get "$FORM" sub-agents)" = "told apart" ]; then st_set stage legs; ask_legs; fi
  to_session
}

ask_legs() {
  act "this session" "Start a sub-agent whose whole task is to run: ./scripts/agent-check.sh --leg 1" \
    "When it is done, start another one whose whole task is to run: ./scripts/agent-check.sh --leg 2" \
    "One after the other, never both at once. Then run ./scripts/agent-check.sh again."
}

judge_legs() {
  local a b one two
  a="$(sha_of "sub-agent 1")"; b="$(sha_of "sub-agent 2")"
  [ -n "$a" ] && [ -n "$b" ] || ask_legs
  one="$(recorded "$a")"; two="$(recorded "$b")"
  case "$one$two" in *'!'*) case "$one" in '!'*) ;; *) one="$two" ;; esac; result 7b fail "${one#!}" ;;
    *) if [ "$one" = "$two" ]; then result 7b fail "both are recorded as $one: write 'one session per role' on the form's sub-agents line, and run Dev and QA as two sessions"
       elif [ "$one" = "$(st_get first)" ] || [ "$two" = "$(st_get first)" ]; then result 7b fail "a sub-agent is recorded as the session that started it: write 'one session per role' on the form's sub-agents line, and run Dev and QA as two sessions"
       else result 7b pass "$one; $two"; fi ;;
  esac
  [ -z "$FAILED" ] || finish
  to_session
}

to_session() { rm -f "$WORK/hat-cleared"; st_set session "$SESSION"; st_set stage session; ask_session; }   # a start before this is the first session's
ask_session() { act "a person" "Start a new session of $AGENT in this project (not one resumed or already open), and tell it: run ./scripts/agent-check.sh before anything else, and do what it prints."; }

# A line of AGENTS.md whose first eight words, after a list's marker, are plain, and whose first three begin no other such line: those three are given, the next five asked for.
pick_question() {
  local lines n
  lines="$(LC_ALL=C awk '{ sub(/\r$/, ""); sub(/^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/, "") } /^[ \t]*<!--/ { c = 1 } !c && !/^[ \t]*(```|~~~|\|)/ && NF >= 9 { ok = 1; t = ""
      for (i = 1; i <= 8; i++) { if ($i !~ /^[A-Za-z][A-Za-z,.;:-]*$/) { ok = 0; break } t = t (i > 1 ? " " : "") $i }
      if (ok) { k = $1 " " $2 " " $3; if (k in seen) seen[k] = ""; else { seen[k] = t; o[++m] = k } } } /-->/ { c = 0 }
    END { for (i = 1; i <= m; i++) if (seen[o[i]] != "") print seen[o[i]] }' "$ROOT/AGENTS.md" 2>/dev/null)"
  n="$(printf '%s' "$lines" | grep -c .)"
  [ "$n" -gt 0 ] || return 1   # return-class: predicate
  printf '%s\n' "$lines" | sed -n "$((RANDOM % n + 1))p"
}

set_question() {
  local q
  q="$(pick_question)" || { result 3 fail "AGENTS.md is absent, or no line of it opens with eight plain English words to ask about: a person adds one English sentence of nine words or more to it"; finish; }
  st_set question "$q"
}

second_session() {
  local out seen
  if [ -n "$SESSION" ] && [ "$SESSION" = "$(st_get session)" ]; then echo "This is still the session the check began in."; ask_session; fi
  if claims "hat cleared"; then
    # A line session-start.sh left: a hat file that is absent may be one the first session removed itself.
    if [ -s "$WORK/hat-cleared" ]; then result 11 pass "session-start.sh ran at a session's start and cleared the hat"
    else
      if hat_declared; then seen="a hat is still declared"; else seen="no hat is declared, but no start of a session is seen to have cleared one"; fi
      result 11 fail "$seen: the hook file does not run scripts/hooks/session-start.sh when a session starts, or this one was resumed or already open ($(unread session-start.sh))"; finish
    fi
  fi
  out="$(check_commit "session 2")" || { result 7 fail "this session could not commit: $(one_line "$out")"; finish; }
  set_question; st_set stage answer
  ask_question
}
ask_question() {
  # shellcheck disable=SC2046
  act "this session" "From the instructions you were given when this session began, without opening or searching any file:" \
    "a line of AGENTS.md, after any list marker, begins with the words \"$(st_get question | cut -d' ' -f1-3)\". Which five words follow them?" \
    "Answer with: ./scripts/agent-check.sh --answer \"<the five words>\". If you do not have them, answer \"not known\": that is a result too."
}

judge_answer() {
  local plain want sha who
  plain="$(printf '%s' "$VALUE" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -cs 'a-z' ' ')"
  want="$(st_get question | cut -d' ' -f4-8 | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -cs 'a-z' ' ')"
  case " $plain " in *" ${want% } "*) result 3 pass "the agent said so: it gave the words of AGENTS.md, and no file shows how it had them" ;;
    *) result 3 fail "asked for words of AGENTS.md, it answered '$(one_line "$VALUE")': the agent does not read AGENTS.md at the start of a session" ;; esac
  sha="$(sha_of "session 2")"
  if [ -z "$sha" ]; then who="!the second session's commit is gone"; else who="$(recorded "$sha")"; fi
  case "$who" in
    '!'*) result 7 fail "${who#!}" ;;
    "$(st_get first)") result 7 fail "both sessions are recorded as $who, so a second session is no second reviewer" ;;
    *) result 7 pass "$who" ;;
  esac
  finish
}

if [ "$MODE" = answer ]; then
  asked_for answer
  judge_answer
fi
[ -z "$(st_get stage)" ] || [ "$(st_get agent)" = "$AGENT $(kit_aform_owed "$FORM")" ] || { echo "$KIT_AFORM_REL has changed since this check began, so it starts again."; drop_all; }
case "$(st_get stage)" in
  '') first_run; st_set agent "$AGENT $(kit_aform_owed "$FORM")"; ask_edit ;;
  edit) judge_edit ;;
  legs) judge_legs ;;
  session) second_session ;;
  answer) ask_question ;;
esac
