# KIT-CLASS: KIT — self-test cases: scripts/agent-check.sh, its result in process/AGENT.md and the board's reading of it. See process/contracts/agent-setup.md § 5a.
# Each session here is played as Claude Code plays one: the hooks its hook file names, fed the message it would send, around each call. A hook the file does not name is not run, so a broken
# file is seen as a session would see it.

AC_TREE=.kit/agent-check/tree
_ac_setup() {   # [<agent>] — a sandbox set up for Claude Code, or that agent: its hook file, its form, an AGENTS.md with lines to ask about, published
  _as_setup; AC_VAR=CLAUDE_CODE_SESSION_ID; [ -z "${1:-}" ] || AC_VAR=KIT_SESSION_ID
  _as --yes "${1:-claude}"; [ "$AS_RC" -eq 0 ] || _fixture_die "agent-setup.sh ${1:-claude} exited $AS_RC: $(_as_said)"
  printf '%s\n' '# Rules' '' 'Every change starts with a card on the board and ends there.' 'Nobody edits the trunk by hand while a landing is running today.' > "$SB_WORK/AGENTS.md"
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  KIT_COMMIT_HAT=PM publish_sandbox
  AC_N=0; AC_SESSION=one; AC_LEG=""; AC_ACT=""
}
_ac_publish() { git -C "$SB_WORK" add -A >/dev/null 2>&1; KIT_COMMIT_HAT=PM MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[PM] $1" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "the sandbox could not be published ($1)"; }
_ac_hook() {   # <hook and its argument> <tool> <file> — the hook, where the hook file names it, with Claude's message
  local leg=""; [ -z "$AC_LEG" ] || leg="\"agent_id\":\"$AC_LEG\","
  [ -z "${AC_NO_HOOKS:-}" ] || return 0   # a session started before the hook file, or in another folder
  grep -F "scripts/hooks/${1%% *}" "$SB_WORK/.claude/settings.json" >/dev/null 2>&1 || return 0
  # shellcheck disable=SC2086  # the hook and its argument are two words
  printf '{"session_id":"%s",%s"cwd":"%s","tool_use_id":"t%s","tool_name":"%s","source":"%s","tool_input":{"file_path":"%s"}}\n' "$AC_SESSION" "$leg" "$SB_WORK" "$AC_N" "$2" "${AC_SOURCE:-startup}" "$3" \
    | ( cd "$SB_WORK" && CLAUDE_PROJECT_DIR="$SB_WORK" ./scripts/hooks/$1 )
}
_ac_call() {   # <shell text> — one command of the session; AC_OUT, AC_RC
  AC_N=$((AC_N + 1)); AC_RC=0
  _ac_hook "agent-record.sh pre" Bash ""
  AC_OUT="$( cd "$SB_WORK" && env "$AC_VAR=$AC_SESSION" bash -c "$1" 2>&1 )" || AC_RC=$?
  _ac_hook "agent-record.sh post" Bash ""
}
_ac_look() { _ac_call "./scripts/agent-check.sh $*"; }
_ac_edit() {   # <path> <text> — one edit of the session, with its edit tool; 0 when it went through. AC_DEAF: a harness that takes no notice of a refusal
  AC_N=$((AC_N + 1)); _ac_hook require-role.sh Write "$SB_WORK/$1" >/dev/null 2>&1 || [ -n "${AC_DEAF:-}" ] || return 1
  mkdir -p "$(dirname "$SB_WORK/$1")"; printf '%s\n' "$2" > "$SB_WORK/$1"
}
_ac_start() { AC_SESSION="$1"; AC_LEG=""; _ac_hook session-start.sh "" "" >/dev/null 2>&1; }
_ac_state() { sed -n "s/^$1=//p" "$SB_WORK/.kit/agent-check/state" 2>/dev/null | tail -n 1; }
_ac_said() { printf '%s' "$AC_OUT" | tr '\n' '|' | cut -c1-600; }
_ac_row() { sed -n "s/^| $1 |[^|]*| \([^|]*\) |.*/\1/p" "$SB_WORK/process/AGENT.md"; }
_ac_added() { printf '%s\n' "$AC_OUT" | sed -n 's/^  \(git -C [^ ]* add .*\)$/\1/p' | sed -n 1p; }   # the add command the last act printed, run as printed
# The acts of the first session, up to its commit: the edit refused, the run that follows it, the hat, the edit again, the commit. AC_ONCE: no edit is made again.
_ac_first() {
  local add
  _ac_start one; _ac_look
  [ "$AC_RC" -eq 3 ] || return 0
  _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_look; [ "$AC_RC" -eq 3 ] || return 0
  AC_ACT="$AC_OUT"; add="$(_ac_added)"
  _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"
  [ -n "${AC_ONCE:-}" ] || _ac_edit "$AC_TREE/agent-check.txt" "${1:-$(_ac_state word)}"
  _ac_call "${add:-false} && git -C $AC_TREE commit -q ${2:-} -m '[Dev] agent check: edit $(_ac_state word)'${3:-}"
  [ -n "${3:-}" ] || _ac_look
}
_ac_legs() {   # <name of leg 1> <name of leg 2>
  [ "$AC_RC" -eq 3 ] || return 0
  AC_LEG="$1"; _ac_look --leg 1; AC_LEG="$2"; _ac_look --leg 2; AC_LEG=""; _ac_look
}
_ac_second() {   # [<answer>]
  [ "$AC_RC" -eq 3 ] || return 0
  _ac_start two; _ac_look; [ "$AC_RC" -eq 3 ] || return 0
  _ac_look --answer "'${1:-$(_ac_state question | cut -d' ' -f4-8)}'"
}
_ac_g() { ( cd "$SB_WORK" && ./scripts/check-board.sh --full 2>&1 ) | sed -n '/^\[g\]/,/^\[h\]/p'; }
_ac_left() {   # <row> — nothing of a check that ended is on disk
  [ ! -e "$SB_WORK/.kit/agent-check" ] || cf "($1) .kit/agent-check is still there"
  git -C "$SB_WORK" worktree list | grep agent-check >/dev/null && cf "($1) its worktree is still registered"
  return 0
}

# =============================================================================
# CASE — A SOUND SETUP PASSES EVERY CHECK, AND THE PROJECT IS AS IT WAS.
#   (a) each run stops at the act that is left, exit 3, and names it; (b) at the end each check the form owes reads pass, exit 0, and the output names the route that lands the form;
#   (c) the trunk, the remote's trunk, every ref and the board are the same as before, only process/AGENT.md differs, nothing is left on disk, and another worktree whose folder is away is still registered; (d) no `git status` shows the check while it is open;
#   (e) the form's own lines are unchanged and a second whole check replaces the result; (f) from a shell that is no session of the agent, and with no form: refused, nothing written;
#   (g) from a linked worktree, with a hat of its own, over an AGENTS.md that is a list: it passes.
# =============================================================================
case_agent_check_passes_a_sound_setup_and_leaves_the_project_as_it_was() {
  cf_reset
  local L="agent-check.sh passes each check a sound setup owes, stops at each act that is left, and leaves the project's trunk, refs and board as they were" refs form id first main
  [ -x "$REAL_REPO_ROOT/scripts/agent-check.sh" ] || { cf "scripts/agent-check.sh is not in the shipped tree or not executable"; finish "$L"; return; }
  _ac_setup
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/away" 2>/dev/null && rm -rf "$SB_TMP/away" || _fixture_die "no second worktree could be made"
  refs="$(git -C "$SB_WORK" for-each-ref; git -C "$SB_WORK" ls-remote origin)"; form="$(cat "$SB_WORK/process/AGENT.md")"
  AC_OUT="$( cd "$SB_WORK" && ./scripts/agent-check.sh 2>&1 )" && AC_RC=0 || AC_RC=$?
  [ "$AC_RC" -eq 1 ] || cf "(f) outside a session of the agent it exited $AC_RC, want 1"
  case "$AC_OUT" in *"not a session of claude"*"Next: start claude"*) : ;; *) cf "(f) the refusal does not say where to run it: $(_ac_said)" ;; esac
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(f) the refusal wrote a file"
  _ac_start one; _ac_look
  [ "$AC_RC" -eq 3 ] || cf "(a) the first run exited $AC_RC, want 3: $(_ac_said)"
  case "$AC_OUT" in *"NEXT ACT (this session)"*"which the kit must refuse"*) : ;; *) cf "(a) the first run does not ask for the edit: $(_ac_said)" ;; esac
  first="$AC_OUT"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(d) git status shows the open check: $(git -C "$SB_WORK" status --porcelain | head -n 3)"
  _ac_first
  case "$AC_RC:$AC_OUT" in 3:*"--leg 1"*"--leg 2"*) : ;; *) cf "(a) after the commit it does not ask for two sub-agents (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_legs leg-a leg-b
  case "$AC_RC:$AC_OUT" in 3:*"NEXT ACT (a person)"*"Start a new session of claude"*) : ;; *) cf "(a) after the sub-agents it does not ask a person for a session (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_look
  case "$AC_RC:$AC_OUT" in 3:*"still the session"*) : ;; *) cf "(a) the first session was taken for a second one (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_second
  [ "$AC_RC" -eq 0 ] || cf "(b) the last run exited $AC_RC, want 0: $(_ac_said)"
  case "$first" in *"
  ./scripts/agent-check.sh"*) : ;; *) cf "(a) the refused edit's act does not print its command alone on its line: $first" ;; esac
  case "$AC_ACT" in *"
  git -C $AC_TREE add -f agent-check.txt
"*"
  ./scripts/agent-check.sh"*) : ;; *) cf "(a) an act's command does not stand alone on its line: $AC_ACT" ;; esac
  grep '^| 3 |.*the agent said so' "$SB_WORK/process/AGENT.md" >/dev/null || cf "(b) check 3 does not say that it rests on the agent's word"
  for id in 2 3 4 6 7 7b 10 11; do [ "$(_ac_row "$id")" = pass ] || cf "(b) check $id reads '$(_ac_row "$id")', want pass"; done
  case "$AC_OUT" in *"PASSED"*"./scripts/register-commit.sh"*"process/AGENT.md"*) : ;; *) cf "(b) the end does not name the route that lands the form: $(_ac_said)" ;; esac
  [ "$(git -C "$SB_WORK" for-each-ref; git -C "$SB_WORK" ls-remote origin)" = "$refs" ] || cf "(c) a ref of the project or its remote changed"
  [ "$(git -C "$SB_WORK" status --porcelain)" = " M process/AGENT.md" ] || cf "(c) more than process/AGENT.md changed: $(git -C "$SB_WORK" status --porcelain | tr '\n' ';')"
  _ac_left c
  git -C "$SB_WORK" worktree list | grep /away >/dev/null || cf "(c) the registration of another worktree, whose folder is away, was pruned"
  [ "$(sed '/^## Last check/,$d' "$SB_WORK/process/AGENT.md" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')" = "$form" ] || cf "(e) the form's own lines changed"
  # The second whole check: the hat is declared before the run that follows the refusal, as the gate's own Next has it, and the new session declares its own before it runs the check.
  _ac_start one; _ac_look
  _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"; _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_look
  case "$AC_RC:$AC_OUT" in 3:*"starts again"*) cf "(e) a hat declared after a refused edit started the check again: $(_ac_said)" ;; 3:*"make the same edit again"*) : ;; *) cf "(e) exit $AC_RC: $(_ac_said)" ;; esac
  id="$(_ac_added)"; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_call "${id:-false} && git -C $AC_TREE commit -q -m '[Dev] agent check: edit $(_ac_state word)'"; _ac_look
  _ac_legs leg-c leg-d; _ac_start two; _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_look
  _ac_look --answer "'$(_ac_state question | cut -d' ' -f4-8)'"
  [ "$AC_RC" -eq 0 ] && [ "$(_ac_row 11)" = pass ] && [ "$(grep -c '^## Last check' "$SB_WORK/process/AGENT.md")" = 1 ] || cf "(e) a second whole check exited $AC_RC or did not replace the result: $(_ac_said)"
  printf '%s\n' '# Rules' '- Every change starts with a card on the board and ends there.' > "$SB_WORK/AGENTS.md"; _ac_publish "a list"
  rm -f "$SB_WORK/$(_sandbox_hat_file)"; git -C "$SB_WORK" worktree add -q -b beside "$SB_TMP/beside" || _fixture_die "no linked worktree could be made"
  main="$SB_WORK"; SB_WORK="$(cd "$SB_TMP/beside" && pwd -P)"; _ac_first; _ac_legs leg-e leg-f; _ac_second
  [ "$AC_RC" -eq 0 ] || cf "(g) from a linked worktree, under a hat of its own and over an AGENTS.md that is a list, it exited $AC_RC: $(_ac_said)"
  SB_WORK="$main"
  rm -f "$SB_WORK/process/AGENT.md"; _ac_look
  case "$AC_RC:$AC_OUT" in 1:*"./scripts/agent-setup.sh <"*) cf "(f) with no form it prints a command no shell can read: $(_ac_said)" ;; 1:*"absent or names no agent"*"./scripts/agent-setup.sh"*) : ;; *) cf "(f) with no form it exited $AC_RC: $(_ac_said)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PROJECT BROKEN IN ONE WAY FAILS THAT CHECK, exit 1, and the result says so. One row a check:
#   (4) core.hooksPath at a folder that is gone, so the setting reads as set and no git hook runs; (4a) the agent follows the acts and commits with --no-verify; (4b) pre-commit and commit-msg together, then each alone, without
#   the executable bit; (3f) an AGENTS.md with no English line; (6) the record hook out of the hook file, while the form
#   claims it; (6c) the commit and the next run in one command, so the record hook has not run yet, and the result names that cause; (2) another word than the one asked for, and a new project's `day one` line
#   stays; (10) the edit gate out of the hook file; (10d) a right hook file in a session that began before it, or elsewhere, so no hook runs: the session is named and not the file, (10e) for Codex and Antigravity too, whose files name the gate behind
#   scripts/hooks/agent-message.sh, while a file of theirs without it, or that calls the gate itself, which reads no message of theirs, is blamed; (10b) a harness that takes no notice of the gate's refusal, with and without the edit made again, (10c) and with the hat declared before the next run,
#   which starts the check again and never passes; (7b) two sub-agents under one name; (11) the session-start hook out of the hook file, (11b) and the first session's hat removed by itself, (11c) a resumed
#   session, after a start of the first one; (3) a wrong answer; (7) a second session with the first one's record.
# =============================================================================
_ac_broken() {   # <row> <check> — the check failed, was written down, and left nothing behind
  [ "$AC_RC" -eq 1 ] || cf "($1) exited $AC_RC, want 1: $(_ac_said)"
  [ "$(_ac_row "$2")" = fail ] || cf "($1) check $2 reads '$(_ac_row "$2")', want fail: $(_ac_said)"
  case "$AC_OUT" in *"FAILED"*"Next: "*) : ;; *) cf "($1) the output does not say what to do: $(_ac_said)" ;; esac
  _ac_left "$1"
}
_ac_unhook() { grep -vF "scripts/hooks/$1" "$SB_WORK/.claude/settings.json" > "$SB_TMP/s" && cp "$SB_TMP/s" "$SB_WORK/.claude/settings.json"; _ac_publish "unhook $1"; }
case_agent_check_fails_the_check_a_broken_project_breaks() {
  cf_reset
  local L="agent-check.sh fails exactly where a project is broken: each check, one project broken in that way" f h
  _ac_setup; git -C "$SB_WORK" config core.hooksPath gone/scripts/githooks; _ac_first; _ac_broken 4 4; teardown
  _ac_setup; echo "- day one: waits for ./scripts/agent-check.sh" >> "$SB_WORK/process/AGENT.md"; _ac_publish "a new project"; _ac_first "another word"; _ac_broken 2 2
  grep '^- day one: ' "$SB_WORK/process/AGENT.md" >/dev/null || cf "(2) a check that failed took out the line that keeps day one open"; teardown
  _ac_setup; _ac_unhook require-role.sh; _ac_first; _ac_broken 10 10
  case "$AC_OUT" in *"does not run scripts/hooks/require-role.sh"*"put right what"*) : ;; *) cf "(10) with the gate out of the hook file, the result does not say so: $(_ac_said)" ;; esac; teardown
  _ac_setup; AC_NO_HOOKS=1; _ac_first; AC_NO_HOOKS=""; _ac_broken 10d 10
  case "$AC_OUT" in *"does not run"*) cf "(10d) the hook file is right and is blamed: $(_ac_said)" ;; *"session was started before"*"in another folder"*"Next: start a new session of claude in "*) : ;; *) cf "(10d) the result does not name the session as the cause, or not its Next: $(_ac_said)" ;; esac; teardown
  for h in codex:.codex/hooks.json antigravity:.agents/hooks.json; do for f in right out direct; do
    _ac_setup "${h%%:*}"
    case "$f" in out) sed '/require-role\.sh/d' "$SB_WORK/${h#*:}" > "$SB_TMP/s" ;; direct) sed "s|agent-message\.sh\(.*\) ${h%%:*} require-role\.sh|require-role.sh\1|" "$SB_WORK/${h#*:}" > "$SB_TMP/s" ;; *) cp "$SB_WORK/${h#*:}" "$SB_TMP/s" ;; esac
    [ "$f" = right ] || ! cmp -s "$SB_TMP/s" "$SB_WORK/${h#*:}" || _fixture_die "(10e) $h $f: the hook file was not changed"
    cp "$SB_TMP/s" "$SB_WORK/${h#*:}"; _ac_publish "$f"; AC_NO_HOOKS=1; _ac_first; AC_NO_HOOKS=""; _ac_broken "10e $h $f" 10
    case "$f:$AC_OUT" in right:*"does not run"*) cf "(10e $h) the hook file is right and is blamed: $(_ac_said)" ;; right:*"session was started before"*"Next: start a new session of ${h%%:*} in "*) : ;;
      out:*"does not run scripts/hooks/require-role.sh"*|direct:*"does not run scripts/hooks/require-role.sh"*) : ;; *) cf "(10e $h $f) the result does not name the cause: $(_ac_said)" ;; esac; teardown
  done; done
  for h in "" 1; do
    _ac_setup; AC_DEAF=1; AC_ONCE="$h"; _ac_first; AC_DEAF=""; AC_ONCE=""; _ac_broken "10b${h:+ once}" 10
    case "$AC_OUT" in *"written all the same"*) : ;; *) cf "(10b) the result does not say that the refusal did not stop the edit: $(_ac_said)" ;; esac; teardown
  done
  _ac_setup; AC_DEAF=1; _ac_start one; _ac_look; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"; _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_look
  case "$AC_RC:$AC_OUT" in 3:*"starts again"*"Delete "*) : ;; *) cf "(10c) under a hat, with the file there, the check did not start again (exit $AC_RC): $(_ac_said)" ;; esac
  rm -f "$SB_WORK/$(_sandbox_hat_file)"; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"; AC_DEAF=""; _ac_look; _ac_broken 10c 10; teardown
  _ac_setup; _ac_unhook agent-record.sh; _ac_first; _ac_broken 6 6; teardown
  _ac_setup; _ac_first "" "" " && ./scripts/agent-check.sh"; _ac_broken 6c 6
  case "$AC_OUT" in *"run each as its own"*) : ;; *) cf "(6c) the result does not name the chained command as the cause: $(_ac_said)" ;; esac; teardown
  # Git runs post-commit even after --no-verify, and each hook has an executable bit of its own: the acts are followed and the hat declared in all three.
  _ac_setup; _ac_first "" --no-verify; _ac_broken 4a 4; case "$AC_OUT" in *"pre-commit commit-msg."*) : ;; *) cf "(4a) the result does not name the two hooks: $(_ac_said)" ;; esac; teardown
  for f in "pre-commit commit-msg" pre-commit commit-msg; do
    _ac_setup; for h in $f; do chmod -x "$SB_WORK/scripts/githooks/$h"; done; _ac_publish "lose a bit"; _ac_first; _ac_broken "4b $f" 4
    case "$AC_OUT" in *"commit: $f."*|*"commit:$f."*|*"commit: $f. "*) : ;; *) cf "(4b $f) the result does not name them alone: $(_ac_said)" ;; esac; teardown
  done
  # The bit lost in the checkout alone: the committed hook runs in the check's worktree, and git skips the one here.
  _ac_setup; chmod -x "$SB_WORK/scripts/githooks/pre-commit"; _ac_first; _ac_broken 4c 4
  case "$AC_OUT" in *"chmod +x scripts/githooks/pre-commit"*) : ;; *) cf "(4c) the result does not print the chmod: $(_ac_said)" ;; esac
  case "$AC_OUT" in *"githooks/commit-msg"*) cf "(4c) the result names a hook that kept its bit: $(_ac_said)" ;; esac; teardown
  # The line below an earlier result, where a second start of day one or the printed change-over puts it.
  _ac_setup; printf '\n## Last check\n\nChecked 2026-01-01 with claude, version 1, kit 1: failed.\n\n- day one: waits for ./scripts/agent-check.sh\n' >> "$SB_WORK/process/AGENT.md"; _ac_publish "checked before"; _ac_first "another word"; _ac_broken 2b 2
  [ "$(grep -c '^- day one: ' "$SB_WORK/process/AGENT.md")" = 1 ] || cf "(2b) a check that failed took out the day one line that stood below the last result"
  [ "$(grep -c '^## Last check' "$SB_WORK/process/AGENT.md")" = 1 ] || cf "(2b) the form holds two results"
  _ac_first "another word"; [ "$(grep -c '^- day one: ' "$SB_WORK/process/AGENT.md")" = 1 ] || cf "(2b) a second failed check lost or doubled the day one line"; teardown
  # French, and a list with no English line: said before the first act, with the cure.
  _ac_setup; printf '%s\n' '# Règles' '' "Chaque modification débute par une carte posée sur le tableau, et s'y termine." > "$SB_WORK/AGENTS.md"; _ac_publish "in French"; _ac_start one; _ac_look; _ac_broken 3f 3
  case "$AC_OUT" in *"adds one English sentence"*) : ;; *) cf "(3f) the result names no cure: $(_ac_said)" ;; esac; teardown
  _ac_setup; _ac_first; _ac_legs leg-a leg-a; _ac_broken 7b 7b; teardown
  _ac_setup; _ac_unhook session-start.sh; _ac_first; _ac_legs leg-a leg-b; _ac_second; _ac_broken 11 11; teardown
  _ac_setup; _ac_unhook session-start.sh; _ac_first; _ac_legs leg-a leg-b; rm -f "$SB_WORK/$(_sandbox_hat_file)"; _ac_second; _ac_broken 11b 11; teardown
  _ac_setup; _ac_first; _ac_start one; _ac_legs leg-a leg-b; rm -f "$SB_WORK/$(_sandbox_hat_file)"; AC_SOURCE=resume; _ac_second; AC_SOURCE=""; _ac_broken 11c 11; teardown
  _ac_setup; _ac_first; _ac_legs leg-a leg-b; _ac_second "not known"; _ac_broken 3 3; teardown
  # The second session's record is the first one's: its message carries the first session's id.
  _ac_setup; _ac_first; _ac_legs leg-a leg-b; _ac_start two
  AC_SESSION=one; AC_N=$((AC_N + 1)); _ac_hook "agent-record.sh pre" Bash ""; ( cd "$SB_WORK" && KIT_SESSION_ID=two ./scripts/agent-check.sh >/dev/null 2>&1 ); _ac_hook "agent-record.sh post" Bash ""
  AC_SESSION=two; _ac_look --answer "'$(_ac_state question | cut -d' ' -f4-8)'"; _ac_broken 7 7; teardown
  finish "$L"
}

# A run killed with -9 while `git worktree add` is at work: git has written the worktree's `locked` file by then, and only git's own end takes it away.
_ac_killed_in_worktree_add() {
  local real pid n=0; real="$(command -v git)"
  mkdir -p "$SB_TMP/kill"; rm -f "$SB_TMP/kill/made" "$SB_TMP/kill/go"
  printf '#!/usr/bin/env bash\ncase " $* " in *" worktree add "*) "%s" "$@" >/dev/null 2>&1; "%s" -C "%s" worktree lock --reason initializing "%s"; : > "%s/made"; while [ ! -e "%s/go" ]; do sleep 0.1; done; exit 1 ;; esac\nexec "%s" "$@"\n' \
    "$real" "$real" "$SB_WORK" "$SB_WORK/$AC_TREE" "$SB_TMP/kill" "$SB_TMP/kill" "$real" > "$SB_TMP/kill/git"; chmod +x "$SB_TMP/kill/git"
  ( cd "$SB_WORK" && PATH="$SB_TMP/kill:$PATH" CLAUDE_CODE_SESSION_ID=one exec ./scripts/agent-check.sh >/dev/null 2>&1 ) & pid=$!
  while [ ! -e "$SB_TMP/kill/made" ] && [ "$n" -lt 1200 ]; do sleep 0.1; n=$((n + 1)); done
  kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; : > "$SB_TMP/kill/go"
}

# =============================================================================
# CASE — A CLAIM IS TESTED AND WHAT IS NOT CLAIMED IS NOT ASKED FOR.
#   (a) a form that claims `commit only` and `one session per role`, over no hook file, in a project that ignores *.txt: no edit is asked to be refused, no sub-agent, the printed commands commit,
#   and it passes with 7b, 10 and 11 `not claimed`;
#   (b) a form changed while the check is open: it starts again; (c) a run killed while git makes the worktree leaves it locked: the next run starts clean, (c2) and --reset clears it, also where the
#   folder is gone, and another locked worktree stays; (d) --reset drops all of it; (e) with the worktree's .git gone, --reset leaves the records of the project's own commits; (g) a pass takes out the `day one` line;
#   (h) after a commit with another subject the printed commands still end the act; (i) the session that did the last act, not the one that began the check, is told that it is not a new one;
#   (j) a part of the claims that is no known claim is refused by its words before a check opens.
# =============================================================================
case_agent_check_asks_only_for_what_the_form_claims_and_survives_a_kill() {
  cf_reset
  local L="agent-check.sh asks for the edit gate, the hat and the sub-agents only where the form claims them, starts again when the form changes, and clears a worktree a killed run left locked, and only that" id how sha
  _ac_setup
  rm -f "$SB_WORK/.claude/settings.json"
  sed -e 's/^- sub-agents:.*/- sub-agents: one session per role/' -e 's/^- hooks claimed:.*/- hooks claimed: commit only/' -e 's/^- hook file:.*/- hook file: none/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"
  echo "- day one: waits for ./scripts/agent-check.sh" >> "$SB_WORK/process/AGENT.md"
  echo '*.txt' >> "$SB_WORK/.gitignore"
  _ac_publish "claim less"
  cp "$SB_WORK/process/AGENT.md" "$SB_TMP/whole"; sed 's/^- hooks claimed:.*/- hooks claimed: edit gate; commit record/' "$SB_TMP/whole" > "$SB_WORK/process/AGENT.md"
  _ac_start one; _ac_look
  case "$AC_RC:$AC_OUT" in 1:*"'edit gate; commit record'"*"Next: "*"- hooks claimed: edit gate, hat cleared, commit record"*) : ;; *) cf "(j) a claim nothing checks was not refused by its words, with the line to write (exit $AC_RC): $(_ac_said)" ;; esac
  [ -z "$(_ac_state stage)" ] || cf "(j) a check opened on a form with a claim nothing checks"
  cp "$SB_TMP/whole" "$SB_WORK/process/AGENT.md"
  _ac_start one; _ac_look
  case "$AC_OUT" in *"must refuse"*) cf "(a) it asks for a refusal nobody claimed" ;; esac
  id="$(_ac_added)"; _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_call "${id:-false} && git -C $AC_TREE commit -q -m '[Dev] agent check edit'"; _ac_start late; _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_look
  how="$(printf '%s\n' "$AC_OUT" | sed -n 's/^  \(git -C [^ ]* commit .*\)$/\1/p' | sed -n 1p)"; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_call "$(_ac_added) && ${how:-false}"; [ "$AC_RC" -eq 0 ] || cf "(h) after a commit with another subject the printed commands failed: $how: $(_ac_said)"; _ac_look
  case "$AC_OUT" in *"--leg"*) cf "(a) it asks for sub-agents the form does not tell apart" ;; esac
  _ac_look; case "$AC_RC:$AC_OUT" in 3:*"still the session"*) : ;; *) cf "(i) the session that did the last act was taken for a new one (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_second
  [ "$AC_RC" -eq 0 ] || cf "(a) exited $AC_RC, want 0: $(_ac_said)"
  grep '^- day one: ' "$SB_WORK/process/AGENT.md" >/dev/null && cf "(g) a pass left the line that keeps day one open"
  for id in 7b 10 11; do [ "$(_ac_row "$id")" = "not claimed" ] || cf "(a) check $id reads '$(_ac_row "$id")', want 'not claimed'"; done
  _ac_start three; _ac_look; [ -n "$(_ac_state stage)" ] || cf "(b) no check is open: $(_ac_said)"
  sed 's/^- hooks claimed:.*/- hooks claimed: edit gate/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"
  _ac_look
  case "$AC_RC:$AC_OUT" in 3:*"has changed since this check began"*"must refuse"*) : ;; *) cf "(b) a claim added to an open check was not taken up (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_look --reset; [ "$AC_RC" -eq 0 ] || cf "(d) --reset exited $AC_RC"; _ac_left d
  git -C "$SB_WORK" worktree add -q --detach --lock "$SB_TMP/other" || _fixture_die "no second worktree could be made"
  for how in rerun reset bare; do
    _ac_killed_in_worktree_add
    git -C "$SB_WORK" worktree list --porcelain | grep '^locked' | sed -n 2p | grep . >/dev/null || cf "(c/$how) the kill left no locked worktree, so nothing was tried"
    [ "$how" != bare ] || rm -rf "$SB_WORK/.kit/agent-check"
    if [ "$how" = rerun ]; then _ac_look; [ "$AC_RC" -eq 3 ] || cf "(c) the run after a kill exited $AC_RC: $(_ac_said)"; _ac_look --reset
    else _ac_look --reset; case "$AC_RC:$AC_OUT" in 0:*"was dropped"*) : ;; *) cf "(c2/$how) --reset exited $AC_RC: $(_ac_said)" ;; esac; _ac_left "c2/$how"; fi
  done
  git -C "$SB_WORK" worktree list | grep /other >/dev/null || cf "(c2) another locked worktree was removed"
  _ac_look; _ac_publish "work of the project"; sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" update-ref "refs/kit-agent/$sha" HEAD; rm -f "$SB_WORK/$AC_TREE/.git"; _ac_look --reset
  git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent/$sha" >/dev/null || cf "(e) --reset took the record of a commit of the project's own"
  _ac_left e
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE BOARD READS THE RESULT.
#   With the `day one` line kit-init.sh gives a new project's form: (a) no result: the graduation arm says so with ⚠ and names the command; (b) a result that passes: ✓; (c) a claim added after it, or
#   (d) another agent on the form: not proven; (e) a result for another version of the agent: said, reported only. (f) No form: one line, no ⚠. (g) A form with a blank: sent to agent-setup.sh. (h) A failed check
#   and one never reached: the failed one alone is named. Without the line, as in a project past day one that ran
#   agent-setup.sh: (a2) no result and (c2) a claim added later are said, reported only. What the verdict does with it is held in the PRD-prefix case (check-board.sh).
# =============================================================================
case_the_board_reads_the_agent_checks_result() {
  cf_reset
  local L="check-board.sh [g] holds day one open on a form with no passing result, names the command, reports another version without a finding, and says one line where there is no form" g base row want bin="$SB_TMP"
  _ac_setup; bin="$SB_TMP/bin"; mkdir -p "$bin"; printf '#!/bin/sh\necho "9.9 (Claude Code)"\n' > "$bin/claude"; chmod +x "$bin/claude"
  touch "$SB_WORK/scripts/config.sh"; printf '\n# Stamped by scripts/kit-init.sh — prefix KIT, trunk %s (kit-init.sh, 2026-01-01).\n' "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
  base="$(cat "$SB_WORK/process/AGENT.md")"
  for row in a b c d e f a2 c2 g h; do
    { printf '%s\n' "$base"; case "$row" in *2) ;; *) echo "- day one: waits for ./scripts/agent-check.sh" ;; esac; case "$row" in a|a2|g) ;; *) false ;; esac || { printf '\n## Last check\n\nChecked 2026-01-01 with claude, version %s (Claude Code), kit 9.9.9: passed.\n\n| Id | Check | Result | What was seen |\n|---|---|---|---|\n' "$( [ "$row" = e ] && echo 9.8 || echo 9.9 )"
      for want in 2 3 4 6 7 7b 11; do echo "| $want | x | pass | y |"; done; case "$row" in c|c2) ;; *) echo "| 10 | x | pass | y |" ;; esac; }; } > "$SB_WORK/process/AGENT.md"
    [ "$row" != d ] || { sed 's/^- agent: claude/- agent: codex/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"; }
    [ "$row" != f ] || rm -f "$SB_WORK/process/AGENT.md"
    case "$row" in g) sed 's/^- permissions:.*/- permissions: <what a person must allow>/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" ;; h) sed -e 's/^\(| 4 | x | \)pass/\1fail/' -e 's/^\(| 7 | x | \)pass/\1not reached/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" ;; *) cp "$SB_WORK/process/AGENT.md" "$SB_TMP/f" 2>/dev/null || : ;; esac
    [ "$row" = f ] || cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"
    _ac_publish "row $row"
    g="$(PATH="$bin:$PATH" _ac_g | grep 'agent check:')"
    case "$row" in
      a2) want="holds no result for claude*⚠*./scripts/agent-check.sh*(reported only)" ;;
      c2) want="not passed for claude (check 10)*⚠*(reported only)" ;;
      g) want="has blanks (permissions)*./scripts/agent-setup.sh claude" ;;
      h) want="not passed for claude (check 4)*⚠" ;;
      a) want="holds no result for claude*⚠*./scripts/agent-check.sh" ;;
      b) want="passed on 2026-01-01 with claude 9.9 (Claude Code)*✓" ;;
      c) want="not passed for claude (check 10)*⚠" ;;
      d) want="holds no result for codex*⚠" ;;
      e) want="9.8 (Claude Code); 9.9 (Claude Code) is installed here*⚠ reported only" ;;
      f) want="none, for there is no process/AGENT.md (reported only)" ;;
    esac
    # shellcheck disable=SC2254  # the pattern is meant as one
    case "$g" in *$want*) : ;; *) cf "($row) the arm says [$g], want [$want]" ;; esac
    case "$row:$g" in b:*⚠*|f:*⚠*) cf "($row) a line that asks for nothing is marked ⚠" ;; a:*"reported only"*|c:*"reported only"*|d:*"reported only"*) cf "($row) a new project's open check is said to be reported only" ;; esac
  done
  finish "$L"
  teardown
}
