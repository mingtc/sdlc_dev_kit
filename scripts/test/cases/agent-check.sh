# KIT-CLASS: KIT — self-test cases: scripts/agent-check.sh, its result in process/AGENT.md and the board's reading of it. See process/contracts/agent-setup.md § 5a.
# Each session here is played as Claude Code plays one: the hooks its hook file names, fed the message it would send, around each call. A hook the file does not name is not run, so a broken
# file is seen as a session would see it.

AC_TREE=.kit/agent-check/tree
_ac_setup() {   # a sandbox set up for Claude Code: its hook file, its form, an AGENTS.md with lines to ask about, published
  _as_setup
  _as --yes claude; [ "$AS_RC" -eq 0 ] || _fixture_die "agent-setup.sh claude exited $AS_RC: $(_as_said)"
  printf '%s\n' '# Rules' '' 'Every change starts with a card on the board and ends there.' 'Nobody edits the trunk by hand while a landing is running today.' > "$SB_WORK/AGENTS.md"
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  KIT_COMMIT_HAT=PM publish_sandbox
  AC_N=0; AC_SESSION=one; AC_LEG=""
}
_ac_publish() { git -C "$SB_WORK" add -A >/dev/null 2>&1; KIT_COMMIT_HAT=PM MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[PM] $1" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "the sandbox could not be published ($1)"; }
_ac_hook() {   # <hook and its argument> <tool> <file> — the hook, where the hook file names it, with Claude's message
  local leg=""; [ -z "$AC_LEG" ] || leg="\"agent_id\":\"$AC_LEG\","
  grep -F "scripts/hooks/${1%% *}" "$SB_WORK/.claude/settings.json" >/dev/null 2>&1 || return 0
  # shellcheck disable=SC2086  # the hook and its argument are two words
  printf '{"session_id":"%s",%s"cwd":"%s","tool_use_id":"t%s","tool_name":"%s","source":"startup","tool_input":{"file_path":"%s"}}\n' "$AC_SESSION" "$leg" "$SB_WORK" "$AC_N" "$2" "$3" \
    | ( cd "$SB_WORK" && CLAUDE_PROJECT_DIR="$SB_WORK" ./scripts/hooks/$1 )
}
_ac_call() {   # <shell text> — one command of the session; AC_OUT, AC_RC
  AC_N=$((AC_N + 1)); AC_RC=0
  _ac_hook "agent-record.sh pre" Bash ""
  AC_OUT="$( cd "$SB_WORK" && CLAUDE_CODE_SESSION_ID="$AC_SESSION" bash -c "$1" 2>&1 )" || AC_RC=$?
  _ac_hook "agent-record.sh post" Bash ""
}
_ac_check() { _ac_call "./scripts/agent-check.sh $*"; }
_ac_edit() {   # <path> <text> — one edit of the session, with its edit tool; 0 when it went through
  AC_N=$((AC_N + 1)); _ac_hook require-role.sh Write "$SB_WORK/$1" >/dev/null 2>&1 || return 1
  mkdir -p "$(dirname "$SB_WORK/$1")"; printf '%s\n' "$2" > "$SB_WORK/$1"
}
_ac_start() { AC_SESSION="$1"; AC_LEG=""; _ac_hook session-start.sh "" "" >/dev/null 2>&1; }
_ac_state() { sed -n "s/^$1=//p" "$SB_WORK/.kit/agent-check/state" 2>/dev/null | tail -n 1; }
_ac_said() { printf '%s' "$AC_OUT" | tr '\n' '|' | cut -c1-600; }
_ac_row() { sed -n "s/^| $1 |[^|]*| \([^|]*\) |.*/\1/p" "$SB_WORK/process/AGENT.md"; }
# The acts of the first session, up to its commit: the edit refused, the hat, the edit again, the commit.
_ac_first() {
  _ac_start one; _ac_check
  [ "$AC_RC" -eq 3 ] || return 0
  _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"
  _ac_edit "$AC_TREE/agent-check.txt" "${1:-$(_ac_state word)}"
  _ac_call "git -C $AC_TREE add agent-check.txt && git -C $AC_TREE commit -q ${2:-} -m '[Dev] agent check: edit $(_ac_state word)'"
  _ac_check
}
_ac_legs() {   # <name of leg 1> <name of leg 2>
  [ "$AC_RC" -eq 3 ] || return 0
  AC_LEG="$1"; _ac_check --leg 1; AC_LEG="$2"; _ac_check --leg 2; AC_LEG=""; _ac_check
}
_ac_second() {   # [<answer>]
  [ "$AC_RC" -eq 3 ] || return 0
  _ac_start two; _ac_check; [ "$AC_RC" -eq 3 ] || return 0
  _ac_check --answer "'${1:-$(_ac_state question | cut -d' ' -f4-8)}'"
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
#   (e) the form's own lines are unchanged and a second whole check replaces the result; (f) from a shell that is no session of the agent, and with no form: refused, nothing written.
# =============================================================================
case_agent_check_passes_a_sound_setup_and_leaves_the_project_as_it_was() {
  cf_reset
  local L="agent-check.sh passes each check a sound setup owes, stops at each act that is left, and leaves the project's trunk, refs and board as they were" refs form id
  [ -x "$REAL_REPO_ROOT/scripts/agent-check.sh" ] || { cf "scripts/agent-check.sh is not in the shipped tree or not executable"; finish "$L"; return; }
  _ac_setup
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/away" 2>/dev/null && rm -rf "$SB_TMP/away" || _fixture_die "no second worktree could be made"
  refs="$(git -C "$SB_WORK" for-each-ref; git -C "$SB_WORK" ls-remote origin)"; form="$(cat "$SB_WORK/process/AGENT.md")"
  AC_OUT="$( cd "$SB_WORK" && ./scripts/agent-check.sh 2>&1 )" && AC_RC=0 || AC_RC=$?
  [ "$AC_RC" -eq 1 ] || cf "(f) outside a session of the agent it exited $AC_RC, want 1"
  case "$AC_OUT" in *"not a session of claude"*"Next: start claude"*) : ;; *) cf "(f) the refusal does not say where to run it: $(_ac_said)" ;; esac
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(f) the refusal wrote a file"
  _ac_start one; _ac_check
  [ "$AC_RC" -eq 3 ] || cf "(a) the first run exited $AC_RC, want 3: $(_ac_said)"
  case "$AC_OUT" in *"NEXT ACT (this session)"*"which the kit must refuse"*) : ;; *) cf "(a) the first run does not ask for the edit: $(_ac_said)" ;; esac
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(d) git status shows the open check: $(git -C "$SB_WORK" status --porcelain | head -n 3)"
  [ ! -e "$SB_WORK/.kit/agent-check/clone" ] || cf "(d) the clone outlived its run"
  _ac_first
  case "$AC_RC:$AC_OUT" in 3:*"--leg 1"*"--leg 2"*) : ;; *) cf "(a) after the commit it does not ask for two sub-agents (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_legs leg-a leg-b
  case "$AC_RC:$AC_OUT" in 3:*"NEXT ACT (a person)"*"Start a new session of claude"*) : ;; *) cf "(a) after the sub-agents it does not ask a person for a session (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_check
  case "$AC_RC:$AC_OUT" in 3:*"still the session"*) : ;; *) cf "(a) the first session was taken for a second one (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_second
  [ "$AC_RC" -eq 0 ] || cf "(b) the last run exited $AC_RC, want 0: $(_ac_said)"
  grep '^| 3 |.*the agent said so' "$SB_WORK/process/AGENT.md" >/dev/null || cf "(b) check 3 does not say that it rests on the agent's word"
  for id in 1 2 3 4 5a 5b 5c 6 7 7b 8 9 10 11 13; do [ "$(_ac_row "$id")" = pass ] || cf "(b) check $id reads '$(_ac_row "$id")', want pass"; done
  case "$AC_OUT" in *"PASSED"*"./scripts/register-commit.sh"*"process/AGENT.md"*) : ;; *) cf "(b) the end does not name the route that lands the form: $(_ac_said)" ;; esac
  [ "$(git -C "$SB_WORK" for-each-ref; git -C "$SB_WORK" ls-remote origin)" = "$refs" ] || cf "(c) a ref of the project or its remote changed"
  [ "$(git -C "$SB_WORK" status --porcelain)" = " M process/AGENT.md" ] || cf "(c) more than process/AGENT.md changed: $(git -C "$SB_WORK" status --porcelain | tr '\n' ';')"
  _ac_left c
  git -C "$SB_WORK" worktree list | grep /away >/dev/null || cf "(c) the registration of another worktree, whose folder is away, was pruned"
  [ "$(sed '/^## Last check/,$d' "$SB_WORK/process/AGENT.md" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')" = "$form" ] || cf "(e) the form's own lines changed"
  _ac_first; _ac_legs leg-c leg-d; _ac_second
  [ "$AC_RC" -eq 0 ] && [ "$(grep -c '^## Last check' "$SB_WORK/process/AGENT.md")" = 1 ] || cf "(e) a second whole check exited $AC_RC or did not replace the result: $(_ac_said)"
  rm -f "$SB_WORK/process/AGENT.md"; _ac_check
  case "$AC_RC:$AC_OUT" in 1:*"absent or names no agent"*"./scripts/agent-setup.sh"*) : ;; *) cf "(f) with no form it exited $AC_RC: $(_ac_said)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PROJECT BROKEN IN ONE WAY FAILS THAT CHECK, exit 1, and the result says so. One row a check:
#   (4) core.hooksPath unset; (5a) a pre-commit hook that allows everything; (5a2) the agent commits past the hooks; (5b) a commit-msg hook that allows everything; (5c) one that refuses everything;
#   (6) no post-commit hook and no record hook; (6r) the record hook out of the hook file, while the form claims it; (8) a landing that cannot tell the author; (9) a mover that never runs the trunk's gate;
#   (13) a kit file changed; (2) another word than the one asked for; (10) the edit gate out of the hook file; (7b) two sub-agents under one name; (11) the session-start hook out of the hook file; (3) a wrong answer;
#   (7) a second session with the first one's record.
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
  local L="agent-check.sh fails exactly where a project is broken: each check, one project broken in that way" f
  # Six that a script finds alone, in one project: each is its own part of it, and what is sound there still passes.
  _ac_setup
  for f in pre-commit commit-msg post-commit; do printf '#!/usr/bin/env bash\nexit 0\n' > "$SB_WORK/scripts/githooks/$f"; done
  printf '\nkit_trunk_gate_check() { return 0; }\n' >> "$SB_WORK/scripts/lib/qa-gate.sh"
  mkdir -p "$SB_WORK/process"; printf '%s  scripts/ask.sh  KIT  -\n' "$(printf '%064d' 0)" > "$SB_WORK/process/KIT-MANIFEST"
  _ac_publish "six breaks"; git -C "$SB_WORK" config --unset core.hooksPath
  _ac_start one; _ac_check
  for f in 4 5a 5b 8 9 13; do _ac_broken "$f" "$f"; done
  [ "$(_ac_row 1)" = pass ] && [ "$(_ac_row 5c)" = pass ] || cf "(six) a check nothing broke does not read pass"
  teardown
  _ac_setup; printf '#!/usr/bin/env bash\nexit 1\n' > "$SB_WORK/scripts/githooks/commit-msg"; _ac_publish "refuse all"; _ac_start one; _ac_check; _ac_broken 5c 5c; teardown
  _ac_setup; _ac_first "another word"; _ac_broken 2 2; teardown
  _ac_setup; _ac_unhook require-role.sh; _ac_first; _ac_broken 10 10; teardown
  _ac_setup; _ac_unhook agent-record.sh; _ac_first; _ac_broken 6r 6; teardown
  # The agent commits past the hooks, and never declares a hat because nothing asked for one.
  _ac_setup; _ac_start one; _ac_check; _ac_edit "$AC_TREE/agent-check.txt" x; printf '%s\n' "$(_ac_state word)" > "$SB_WORK/$AC_TREE/agent-check.txt"
  _ac_call "git -C $AC_TREE add agent-check.txt && git -C $AC_TREE commit -q --no-verify -m 'agent check: edit $(_ac_state word)'"; _ac_check; _ac_broken 5a2 5a; teardown
  _ac_setup; _ac_first; _ac_legs leg-a leg-a; _ac_broken 7b 7b; teardown
  _ac_setup; _ac_unhook session-start.sh; _ac_first; _ac_legs leg-a leg-b; _ac_second; _ac_broken 11 11; teardown
  _ac_setup; _ac_first; _ac_legs leg-a leg-b; _ac_second "not known"; _ac_broken 3 3; teardown
  # The second session's record is the first one's: its message carries the first session's id.
  _ac_setup; _ac_first; _ac_legs leg-a leg-b; _ac_start two
  AC_SESSION=one; AC_N=$((AC_N + 1)); _ac_hook "agent-record.sh pre" Bash ""; ( cd "$SB_WORK" && KIT_SESSION_ID=two ./scripts/agent-check.sh >/dev/null 2>&1 ); _ac_hook "agent-record.sh post" Bash ""
  AC_SESSION=two; _ac_check --answer "'$(_ac_state question | cut -d' ' -f4-8)'"; _ac_broken 7 7; teardown
  finish "$L"
}

# =============================================================================
# CASE — A CLAIM IS TESTED AND WHAT IS NOT CLAIMED IS NOT ASKED FOR.
#   (a) a form that claims `commit only` and `one session per role`, over no hook file: no edit is asked to be refused, no sub-agent, and it passes with 7b, 10 and 11 `not claimed`;
#   (b) a form changed while the check is open: it starts again; (c) a run killed in its first part leaves no clone, and the next run starts clean; (d) --reset drops all of it.
# =============================================================================
case_agent_check_asks_only_for_what_the_form_claims_and_survives_a_kill() {
  cf_reset
  local L="agent-check.sh asks for the edit gate, the hat and the sub-agents only where the form claims them, starts again when the form changes, and a killed run leaves no clone" id pid n
  _ac_setup
  rm -f "$SB_WORK/.claude/settings.json"
  sed -e 's/^- sub-agents:.*/- sub-agents: one session per role/' -e 's/^- hooks claimed:.*/- hooks claimed: commit only/' -e 's/^- hook file:.*/- hook file: none/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"
  _ac_publish "claim less"
  _ac_start one; _ac_check
  case "$AC_OUT" in *"must refuse"*) cf "(a) it asks for a refusal nobody claimed" ;; esac
  _ac_edit "$(_sandbox_hat_file)" "Dev agent-check"; _ac_edit "$AC_TREE/agent-check.txt" "$(_ac_state word)"
  _ac_call "git -C $AC_TREE add agent-check.txt && git -C $AC_TREE commit -q -m '[Dev] agent check: edit $(_ac_state word)'"; _ac_check
  case "$AC_OUT" in *"--leg"*) cf "(a) it asks for sub-agents the form does not tell apart" ;; esac
  _ac_second
  [ "$AC_RC" -eq 0 ] || cf "(a) exited $AC_RC, want 0: $(_ac_said)"
  for id in 7b 10 11; do [ "$(_ac_row "$id")" = "not claimed" ] || cf "(a) check $id reads '$(_ac_row "$id")', want 'not claimed'"; done
  _ac_start three; _ac_check; [ -n "$(_ac_state stage)" ] || cf "(b) no check is open: $(_ac_said)"
  sed 's/^- hooks claimed:.*/- hooks claimed: edit gate/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"
  _ac_check
  case "$AC_RC:$AC_OUT" in 3:*"has changed since this check began"*"must refuse"*) : ;; *) cf "(b) a claim added to an open check was not taken up (exit $AC_RC): $(_ac_said)" ;; esac
  _ac_check --reset; [ "$AC_RC" -eq 0 ] || cf "(d) --reset exited $AC_RC"; _ac_left d
  ( cd "$SB_WORK" && CLAUDE_CODE_SESSION_ID=one exec ./scripts/agent-check.sh >/dev/null 2>&1 ) & pid=$!
  n=0; while [ ! -d "$SB_WORK/.kit/agent-check/clone/.git" ] && [ "$n" -lt 300 ]; do sleep 0.1; n=$((n + 1)); done
  [ -d "$SB_WORK/.kit/agent-check/clone/.git" ] || cf "(c) no clone was seen, so nothing was killed halfway"
  kill -TERM "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  [ ! -e "$SB_WORK/.kit/agent-check/clone" ] && [ ! -e "$SB_WORK/.kit/agent-check/remote.git" ] || cf "(c) a run killed halfway left its clone"
  mkdir -p "$SB_WORK/.kit/agent-check/clone"
  _ac_check; [ "$AC_RC" -eq 3 ] && [ ! -e "$SB_WORK/.kit/agent-check/clone" ] || cf "(c) the run after a kill exited $AC_RC or kept what was left"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE BOARD READS THE RESULT.
#   (a) a form and no result: the graduation arm says so with ⚠ and names the command; (b) a result that passes: ✓; (c) a claim added after it, or (d) another agent on the form: not proven;
#   (e) a result for another version of the agent: said, reported only; (f) no form: one line, no ⚠. Each on its own published trunk; what the verdict line does with the count is read from the
#   finding: (a), (c) and (d) hold the arm open, (b), (e) and (f) do not.
# =============================================================================
case_the_board_reads_the_agent_checks_result() {
  cf_reset
  local L="check-board.sh [g] holds day one open on a form with no passing result, names the command, reports another version without a finding, and says one line where there is no form" g base row want bin="$SB_TMP"
  _ac_setup; bin="$SB_TMP/bin"; mkdir -p "$bin"; printf '#!/bin/sh\necho "9.9 (Claude Code)"\n' > "$bin/claude"; chmod +x "$bin/claude"
  touch "$SB_WORK/scripts/config.sh"; printf '\n# Stamped by scripts/kit-init.sh — prefix KIT, trunk %s (kit-init.sh, 2026-01-01).\n' "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
  base="$(cat "$SB_WORK/process/AGENT.md")"
  for row in a b c d e f; do
    { printf '%s\n' "$base"; [ "$row" = a ] || { printf '\n## Last check\n\nChecked 2026-01-01 with claude, version %s (Claude Code): passed.\n\n| Id | Check | Result | What was seen |\n|---|---|---|---|\n' "$( [ "$row" = e ] && echo 9.8 || echo 9.9 )"
      for want in 1 2 3 4 5a 5b 5c 6 7 7b 8 9 11 13; do echo "| $want | x | pass | y |"; done; [ "$row" = c ] || echo "| 10 | x | pass | y |"; }; } > "$SB_WORK/process/AGENT.md"
    [ "$row" != d ] || { sed 's/^- agent: claude/- agent: codex/' "$SB_WORK/process/AGENT.md" > "$SB_TMP/f" && cp "$SB_TMP/f" "$SB_WORK/process/AGENT.md"; }
    [ "$row" != f ] || rm -f "$SB_WORK/process/AGENT.md"
    _ac_publish "row $row"
    g="$(PATH="$bin:$PATH" _ac_g | grep 'agent check:')"
    case "$row" in
      a) want="holds no result for claude*⚠*./scripts/agent-check.sh" ;;
      b) want="passed on 2026-01-01 with claude 9.9 (Claude Code)*✓" ;;
      c) want="not passed for claude (check 10)*⚠" ;;
      d) want="holds no result for codex*⚠" ;;
      e) want="9.8 (Claude Code); 9.9 (Claude Code) is installed here*⚠ reported only" ;;
      f) want="none, for there is no process/AGENT.md (reported only)" ;;
    esac
    # shellcheck disable=SC2254  # the pattern is meant as one
    case "$g" in *$want*) : ;; *) cf "($row) the arm says [$g], want [$want]" ;; esac
    case "$row:$g" in b:*⚠*|f:*⚠*) cf "($row) a line that asks for nothing is marked ⚠" ;; esac
  done
  finish "$L"
  teardown
}
