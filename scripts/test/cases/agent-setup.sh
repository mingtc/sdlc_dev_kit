# KIT-CLASS: KIT — self-test cases: scripts/agent-setup.sh, the form process/AGENT.md and what reads it. See process/contracts/agent-setup.md.

_as_setup() {   # a sandbox with no hat declared (_am_setup, cases/agent-messages.sh) and the form's template; AS_HOME is a home that must stay empty
  _am_setup
  mkdir -p "$SB_WORK/process/templates" "$SB_TMP/home"; AS_HOME="$SB_TMP/home"
  cp "$REAL_REPO_ROOT/process/templates/AGENT.template.md" "$SB_WORK/process/templates/" || _fixture_die "no process/templates/AGENT.template.md in this tree"
}
_as() {   # <arguments> — the command, as a person's terminal runs it; AS_OUT, AS_RC
  AS_RC=0; AS_OUT="$( cd "$SB_WORK" && HOME="$AS_HOME" ./scripts/agent-setup.sh "$@" 2>&1 )" || AS_RC=$?
}
_as_tree() { ( cd "$SB_WORK" && find . -path ./.git -prune -o -path ./.progress-records -prune -o \( -type f -o -type l \) -print | LC_ALL=C sort | while IFS= read -r f; do printf '%s ' "$f"; cksum < "$f"; done ); }   # every file and its sum
_as_said() { printf '%s' "$AS_OUT" | tr '\n' '|' | cut -c1-400; }
_as_text() { ( . "$SB_WORK/scripts/lib/agent-form.sh" && kit_aform_text "$SB_WORK" "$1" "$2" ); }   # <agent> <path> — what the kit writes there
_as_rows() {   # <hook file> — `<event> <matcher or -> <command>` for each hook, in order: what the file wires, without its layout
  awk '/"(PreToolUse|PostToolUse|PostToolUseFailure|SessionStart|Stop)":/ { e = $1; gsub(/[":]/, "", e); m = "-" }
    /"matcher":/ { m = $0; sub(/.*"matcher": "/, "", m); sub(/",?$/, "", m) }
    /"command": / { c = $0; sub(/.*"command": "/, "", c); sub(/"(, "timeout": 30)? }.*/, "", c); gsub(/\\"/, "\"", c); print e " " m " " c }' "$1"
}
_as_cmd() { _as_rows "$1" | grep -F -- "$2" | head -n 1 | sed 's/^[^ ]* [^ ]* //'; }   # <hook file> <words> — that hook's command, as a shell reads it
_as_push() { git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[PM] $1" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "the sandbox could not be published ($1)"; }

# =============================================================================
# CASE — EACH AGENT'S FILES ARE WRITTEN, THEIR HOOKS WORK, AND A SECOND RUN CHANGES NOTHING.
#   (a) per agent: the hooks written, by event, tool and command, against the list held here; the form names the agent and the hook file, and holds no blank;
#   (b) the files parse as JSON (where python3 is there), and Claude's attribution is off;
#   (c) a second run changes no file and asks nothing; (d) nothing is written in HOME; (e) --print writes nothing and shows the text; (f) no answer: nothing is written, exit 2; `n`: nothing, exit 0; `y`: written;
#   (g) the command each other agent's file holds, run by sh from a folder of the project with a message of that agent: the edit is refused. The reader's name is in every one.
# =============================================================================
case_agent_setup_writes_each_agents_wiring_and_a_second_run_changes_nothing() {
  cf_reset
  local L="agent-setup.sh writes each agent's hook file and its form, the hooks it writes refuse an edit with no hat, a second run changes nothing, and nothing is written outside the project"
  local a f x want got before r='"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh"' c='"$CLAUDE_PROJECT_DIR/scripts/hooks/'
  [ -x "$REAL_REPO_ROOT/scripts/agent-setup.sh" ] || { cf "scripts/agent-setup.sh is not in the shipped tree or not executable"; finish "$L"; return; }
  for a in claude codex antigravity; do
    _as_setup
    before="$(_as_tree)"
    _as --print "$a"
    [ "$AS_RC" -eq 0 ] && [ "$(_as_tree)" = "$before" ] || cf "(e/$a) --print exited $AS_RC or wrote a file"
    printf '%s\n' "$AS_OUT" | grep -F 'scripts/hooks/' >/dev/null || cf "(e/$a) --print does not show the text"
    _as "$a" </dev/null
    [ "$AS_RC" -eq 2 ] && [ "$(_as_tree)" = "$before" ] || cf "(f/$a) with no answer it exited $AS_RC (want 2) or wrote a file"
    _as "$a" <<< n
    [ "$AS_RC" -eq 0 ] && [ "$(_as_tree)" = "$before" ] || cf "(f/$a) on 'n' it exited $AS_RC (want 0) or wrote a file"
    _as "$a" <<< y
    [ "$AS_RC" -eq 0 ] || cf "(a/$a) exited $AS_RC: $(_as_said)"
    case "$a" in
      claude) f=.claude/settings.json; want="PreToolUse Edit|Write|NotebookEdit ${c}require-role.sh\"
PreToolUse Bash ${c}agent-record.sh\" pre
PostToolUse Bash ${c}agent-record.sh\" post
PostToolUseFailure Bash ${c}agent-record.sh\" post
SessionStart - ${c}session-start.sh\"" ;;
      codex) f=.codex/hooks.json; want="PreToolUse ^apply_patch\$ $r codex require-role.sh
PreToolUse ^apply_patch\$ $r codex unattended-rules.sh edit
PreToolUse ^Bash\$ $r codex agent-record.sh pre
PreToolUse ^Bash\$ $r codex unattended-rules.sh command
PostToolUse ^Bash\$ $r codex agent-record.sh post
SessionStart - $r codex session-start.sh
Stop - $r codex stop-ask.sh"
        [ "$(cat "$SB_WORK/.codex/config.toml" 2>/dev/null)" = 'default_permissions = "kit"

[permissions.kit]
extends = ":workspace"

[permissions.kit.filesystem.":workspace_roots"]
".git" = "write"' ] || cf "(a/$a) .codex/config.toml is not the profile that opens .git"
        case "$AS_OUT" in *"Not tested with a live session"*) : ;; *) cf "(a/$a) the output does not say it was not tested with a live session" ;; esac ;;
      antigravity) f=.agents/hooks.json; want="PreToolUse write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content|sed_file|notebook_edit $r antigravity require-role.sh
PreToolUse write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content|sed_file|notebook_edit $r antigravity unattended-rules.sh edit
PreToolUse run_command $r antigravity agent-record.sh pre
PreToolUse run_command $r antigravity unattended-rules.sh command
PostToolUse run_command $r antigravity agent-record.sh post
SessionStart - $r antigravity session-start.sh"
        case "$AS_OUT" in *"write_file($(cd "$SB_WORK" && pwd -P)/.git)"*) : ;; *) cf "(a/$a) the output does not print the allow line for the project's .git" ;; esac
        for f in new-prd next-id new-issue; do   # what day one runs after kit-init.sh, beside a card's own commands
          case "$AS_OUT" in *"\"command(./scripts/$f.sh)\""*) : ;; *) cf "(a/$a) the output does not allow $f.sh, which day one runs" ;; esac
        done
        x="$(grep -o '"Bash(\./scripts/[a-z0-9-]*\.sh' "$REAL_REPO_ROOT/.claude/settings.unattended.json.example" | sed 's|.*/||; s|\.sh$||' | sort -u)"
        [ "$(printf '%s\n' "$x" | grep -c .)" -gt 8 ] || _fixture_die "${FUNCNAME[0]}: the profile's allowed scripts were not read"
        for f in $x; do   # what a card's session types, as the unattended profile lists it
          case "$AS_OUT" in *"\"command(./scripts/$f.sh)\""*) : ;; *) cf "(a/$a) the output does not allow $f.sh, which a card's session runs" ;; esac
        done
        case "$AS_OUT" in *'"command(./scripts/pack.sh)"'*) cf "(a/$a) the standing allow list holds pack.sh, which is the operator's act" ;; esac
        case "$AS_OUT" in *"allow command(./scripts/pack.sh) and command(./scripts/test/run.sh) for that session too."*) : ;; *) cf "(a/$a) the output does not say how day one's full self-test is allowed" ;; esac
        case "$AS_OUT" in *'"command(./scripts/set-models.sh)"'*) cf "(a/$a) the standing allow list holds set-models.sh, which is the operator's act" ;; esac
        case "$AS_OUT" in *"set-models.sh, the operator's act: allow command(./scripts/set-models.sh) for that session only."*) : ;; *) cf "(a/$a) the output does not say how day one's session is allowed set-models.sh" ;; esac
        f=.agents/hooks.json ;;
    esac
    got="$(_as_rows "$SB_WORK/$f" 2>/dev/null)"
    [ "$got" = "$want" ] || cf "(a/$a) $f wires [$(printf '%s' "$got" | tr '\n' ';')], want [$(printf '%s' "$want" | tr '\n' ';')]"
    grep -x -- "- agent: $a" "$SB_WORK/process/AGENT.md" >/dev/null 2>&1 || cf "(a/$a) the form does not name the agent"
    grep -xF -- "- hook file: \`$f\`" "$SB_WORK/process/AGENT.md" >/dev/null 2>&1 || cf "(a/$a) the form does not name $f"
    grep -E '^- .*<|KIT-CLASS' "$SB_WORK/process/AGENT.md" >/dev/null 2>&1 && cf "(a/$a) the form holds a blank or the template's marker"
    if command -v python3 >/dev/null 2>&1; then
      python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); assert sys.argv[2]!="claude" or d["attribution"]=={"commit":"","pr":""}' "$SB_WORK/$f" "$a" >/dev/null 2>&1 || cf "(b/$a) $f is not JSON, or Claude's attribution is not off"
    fi
    before="$(_as_tree)"
    _as "$a" </dev/null
    [ "$AS_RC" -eq 0 ] && [ "$(_as_tree)" = "$before" ] || cf "(c/$a) a second run exited $AS_RC or changed a file: $(_as_said)"
    [ -z "$(ls -A "$AS_HOME")" ] || cf "(d/$a) it wrote in HOME: $(ls -A "$AS_HOME" | tr '\n' ' ')"
    if [ "$a" != claude ]; then
      mkdir -p "$SB_WORK/sub dir"
      got="$(if [ "$a" = codex ]; then _am_typed_codex PreToolUse apply_patch c1 '*** Begin Patch\n*** Add File: notes/one.txt\n+one\n*** End Patch'; else _am_recorded pretooluse-edit; fi)"
      AM_RC=0; AM_OUT="$(cd "$SB_WORK/sub dir" && printf '%s\n' "$got" | env -u CLAUDE_PROJECT_DIR sh -c "$(_as_cmd "$SB_WORK/$f" require-role.sh)" 2>"$SB_TMP/am.err")" || AM_RC=$?
      AM_ERR="$(cat "$SB_TMP/am.err")"
      _am_refused "g/$a" "$a"
    fi
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — IT REFUSES INSIDE AN AGENT'S SESSION, FOR EACH VARIABLE THE TABLE HOLDS, AND NOT UNDER KIT_SESSION_ID, WHICH A PERSON SETS.
# =============================================================================
case_agent_setup_refuses_inside_an_agents_session() {
  cf_reset
  local L="agent-setup.sh refuses while a session variable of any agent in the table is set, writes nothing, and names the person's terminal; --print is not refused" v vars before line=""
  _as_setup; before="$(_as_tree)"
  vars="$(. "$SB_WORK/scripts/lib/agent-record.sh" && kit_agent_session_vars)"
  case "$vars" in *CLAUDE_CODE_SESSION_ID*) : ;; *) _fixture_die "kit_agent_session_vars names no CLAUDE_CODE_SESSION_ID" ;; esac
  for v in $vars; do
    case "$v" in KIT_*) continue ;; esac   # a person sets these in their own terminal: no agent's session
    export "$v=as-1"
    _as --yes claude
    [ "$AS_RC" -eq 1 ] && [ "$(_as_tree)" = "$before" ] || cf "($v) exited $AS_RC (want 1) or wrote a file"
    case "$AS_OUT" in *"$v is set"*"Next: "*"in their own terminal"*"./scripts/agent-setup.sh claude"*) : ;; *) cf "($v) the refusal does not name the variable and the terminal: $(_as_said)" ;; esac
    line="$(printf '%s\n' "$AS_OUT" | sed -n 's/^Next: .*: \(cd .*\)$/\1/p')"
    _as --print claude
    [ "$AS_RC" -eq 0 ] || cf "($v) --print was refused (exit $AS_RC)"
    unset "$v"
  done
  # The printed line, pasted in another folder and answered y, wires this project.
  ( cd / && HOME="$AS_HOME" bash -c "${line:-false}" <<< y ) >/dev/null 2>&1 && [ -f "$SB_WORK/.claude/settings.json" ] || cf "(paste) the line the refusal prints does not wire the project from another folder: ${line:-none printed}"
  rm -rf "$SB_WORK/.claude/settings.json" "$SB_WORK/process/AGENT.md"
  KIT_SESSION_ID=mine _as --yes claude
  [ "$AS_RC" -eq 0 ] || cf "(KIT_SESSION_ID) a person's own terminal with it set was refused (exit $AS_RC)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A FILE OF THE PROJECT'S OWN IS LEFT ALONE, A LINK IS NOT WRITTEN THROUGH, AND A RUN CUT OFF IS FINISHED BY THE NEXT.
#   (a) a settings file without the hooks: unchanged, said to be not wired, each missing command and the attribution key printed, and the form written; (a2) with one command missing, that one alone;
#   (b) one that holds every part beside settings of its own: unchanged, and not said to be unwired; (b2) the same in one line, as a formatter leaves it;
#   (c) .codex a link to a folder outside: nothing is written there, and it is said; (c2) the file itself a link to nothing: the same;
#   (d) killed after the first of two files: one whole file, no form; the next run writes the rest and leaves no scratch file;
#   (b3) a link to a file that holds every hook is read, never written through; (b4) a hook command with the project's full path in it is the same command;
#   (e) a config.toml of the project's own is unchanged and the lines it lacks are printed, a line in a comment being no line;
#   (f) a form that names another agent is unchanged, and it is said, with nothing of day one where the form has no such line; (f2) over a new project's form, the change-over followed as printed
#   leaves a form that day one still waits on;
#   (g) what a person must still do names the file to merge or to unlink before the restart, and a file that is wired is not named there.
# =============================================================================
case_agent_setup_leaves_a_project_file_alone_and_finishes_a_run_cut_off() {
  cf_reset
  local L="agent-setup.sh changes no file that exists and prints what it lacks, writes through no link, and finishes a run that was cut off" s sum real line
  _as_setup; s="$SB_WORK/.claude/settings.json"; mkdir -p "$SB_WORK/.claude"
  printf '{\n  "permissions": { "allow": ["Bash(ls)"] }\n}\n' > "$s"; sum="$(cksum < "$s")"
  _as --yes claude
  [ "$AS_RC" -eq 0 ] && [ "$(cksum < "$s")" = "$sum" ] || cf "(a) exited $AS_RC or changed the project's settings file"
  case "$AS_OUT" in *"NOT WIRED: .claude/settings.json"*'"attribution"'*) : ;; *) cf "(a) the file is not said to be unwired, with what it lacks: $(_as_said)" ;; esac
  [ "$(printf '%s\n' "$AS_OUT" | sed -n '/It lacks:/,/^Merge/p' | grep -c 'scripts/hooks/')" -ge 4 ] || cf "(a) the hooks it lacks are not all listed"
  [ -f "$SB_WORK/process/AGENT.md" ] || cf "(a) the form was not written"
  _as_todo() { printf '%s\n' "$AS_OUT" | sed -n '/^What you must still do:/,$p'; }
  [ "$(_as_todo | sed -n 2p | grep -F 'First ' | grep -cF '.claude/settings.json')" -eq 1 ] || cf "(g) with the hooks not merged, the first step left is not that file: $(_as_todo | tr '\n' '|' | cut -c1-300)"
  _as_text claude .claude/settings.json | sed 's/session-start\.sh/mine.sh/' > "$s"
  _as --yes claude
  [ "$(printf '%s\n' "$AS_OUT" | sed -n '/It lacks:/,/^Merge/p' | grep -c 'scripts/hooks/')" -eq 1 ] || cf "(a2) with one hook missing, the list is not that hook alone: $(_as_said)"
  { echo '{'; echo '  "model": "mine",'; _as_text claude .claude/settings.json | sed 1d; } > "$s"; sum="$(cksum < "$s")"
  _as --yes claude
  case "$AS_OUT" in *"NOT WIRED"*) cf "(b) a file that holds every part is said to be unwired: $(_as_said)" ;; esac
  [ "$(cksum < "$s")" = "$sum" ] || cf "(b) the file was changed"
  _as_todo | grep -F 'First ' >/dev/null && cf "(g) a file that is wired is named as still to be done: $(_as_todo | tr '\n' '|' | cut -c1-300)"
  real="$(tr -d '\n' < "$s")"; printf '%s\n' "$real" > "$s"
  _as --yes claude
  case "$AS_OUT" in *"NOT WIRED"*) cf "(b2) the same file on one line is said to be unwired: $(_as_said)" ;; esac
  mv "$s" "$SB_WORK/shared.json"; ln -s ../shared.json "$s"
  _as --yes claude
  case "$AS_OUT" in *"NOT WRITTEN"*) cf "(b3) a link to a file that holds every hook is said to be unwired: $(_as_said)" ;; *"names every hook command of the kit"*) : ;; *) cf "(b3) what the link leads to was not read: $(_as_said)" ;; esac
  sum="$(cksum < "$SB_WORK/process/AGENT.md")"
  _as --yes antigravity
  [ "$(cksum < "$SB_WORK/process/AGENT.md")" = "$sum" ] || cf "(f) a form that names another agent was changed"
  case "$AS_OUT" in *"process/AGENT.md describes claude, not antigravity"*) : ;; *) cf "(f) it does not say the form names another agent: $(_as_said)" ;; esac
  case "$AS_OUT" in *"- day one:"*) cf "(f) over a form with no day one line, the change-over speaks of one, so a project past day one would be made to wait: $(_as_said)" ;; esac
  echo "- day one: waits for ./scripts/agent-check.sh" >> "$SB_WORK/process/AGENT.md"
  _as --yes antigravity
  line="$(printf '%s\n' "$AS_OUT" | grep -e '- day one: ' | sed -n 1p)"
  rm -f "$SB_WORK/process/AGENT.md"; _as --yes antigravity; [ -z "$line" ] || printf '%s\n' "$line" >> "$SB_WORK/process/AGENT.md"
  [ -n "$( . "$SB_WORK/scripts/lib/agent-form.sh" && kit_aform_get "$SB_WORK/process/AGENT.md" "day one" )" ] || cf "(f2) the change-over as printed leaves antigravity's form with no day one line that is read [$line], so day one no longer waits for the check"
  # What the output's own third step has a person do: the project's full path in place of the command that finds it.
  s="$SB_WORK/.agents/hooks.json"; sed 's|\$(git rev-parse --show-toplevel)|/full/path|' "$s" > "$SB_TMP/h" && cp "$SB_TMP/h" "$s"
  _as --yes antigravity
  case "$AS_OUT" in *"NOT WIRED"*) cf "(b4) the hooks with the project's full path written in are said to be missing: $(_as_said)" ;; esac
  teardown

  _as_setup; mkdir "$SB_TMP/outside"; ln -s "$SB_TMP/outside" "$SB_WORK/.codex"
  _as --yes codex
  [ -z "$(ls -A "$SB_TMP/outside")" ] || cf "(c) it wrote through a link, outside the project: $(ls -A "$SB_TMP/outside" | tr '\n' ' ')"
  case "$AS_OUT" in *"NOT WRITTEN: .codex/hooks.json"*) : ;; *) cf "(c) it does not say the file was not written: $(_as_said)" ;; esac
  _as_todo | grep 'First .* \.codex/hooks\.json' >/dev/null || cf "(g) a file behind a link is not named as still to be done: $(_as_todo | tr '\n' '|' | cut -c1-300)"
  teardown
  _as_setup; mkdir "$SB_TMP/outside" "$SB_WORK/.codex"; ln -s "$SB_TMP/outside/h.json" "$SB_WORK/.codex/hooks.json"
  printf '# default_permissions = "kit"\nmodel = "mine"\n' > "$SB_WORK/.codex/config.toml"; sum="$(cksum < "$SB_WORK/.codex/config.toml")"
  _as --yes codex
  [ ! -e "$SB_TMP/outside/h.json" ] && [ -L "$SB_WORK/.codex/hooks.json" ] || cf "(c2) it wrote through, or replaced, a file that is a link"
  [ "$(cksum < "$SB_WORK/.codex/config.toml")" = "$sum" ] || cf "(e) the project's config.toml was changed"
  printf '%s\n' "$AS_OUT" | sed -n '/config.toml is yours/,/^Merge/p' | grep -F 'default_permissions = "kit"' >/dev/null || cf "(e) a line that stands in a comment only is not listed as missing: $(_as_said)"
  teardown

  # A `mv` that does its work and then kills the script that called it, once.
  _as_setup; real="$(command -v mv)"; mkdir "$SB_TMP/bin"
  printf '#!/bin/sh\n"%s" "$@" || exit 1\n[ -e "%s" ] || { : > "%s"; kill -9 "$PPID"; }\n' "$real" "$SB_TMP/killed" "$SB_TMP/killed" > "$SB_TMP/bin/mv"; chmod +x "$SB_TMP/bin/mv"
  PATH="$SB_TMP/bin:$PATH" _as --yes codex
  [ -e "$SB_TMP/killed" ] && [ "$AS_RC" -ne 0 ] || _fixture_die "the run was not cut off after its first file (exit $AS_RC)"
  [ -f "$SB_WORK/.codex/hooks.json" ] && [ ! -e "$SB_WORK/process/AGENT.md" ] || cf "(d) after the first file: the hook file is missing, or the form is there already"
  _as --yes codex
  [ "$AS_RC" -eq 0 ] && [ -f "$SB_WORK/.codex/config.toml" ] && [ -f "$SB_WORK/process/AGENT.md" ] || cf "(d) the next run did not finish it (exit $AS_RC)"
  [ -z "$(find "$SB_WORK/.codex" "$SB_WORK/process" -name '*.agent-setup')" ] || cf "(d) a scratch file is left"
  teardown; unset -f _as_todo
  finish "$L"
}

# =============================================================================
# CASE — AN AGENT THE KIT DOES NOT KNOW GETS THE BLANK FORM, AND THE NEXT RUN READS IT; THE BOARD READS THE HOOK FILE IT NAMES.
#   (a) an unknown name: the form alone, with blanks, the name filled in, the variable too where the table has one; (b) a second run names the blanks; (c) filled in: the named file is read, absent, then wired, after the words that a name with no row in the message table goes unchecked; (d) one outside the project is said and not read;
#   (e) check-board [g]: a wired Antigravity project is not `hooks: off`; its file gone, it is, by that name; a form that says none says so; one whose line is blank, that Claude's file was read for it (no form, which reads Claude's: case_check_board_graduation_reports_hooks_off);
#   (h) a hook-file line that is neither one path nor `none` is refused by its words, and the board names it, not a file that is absent;
#   (i) a part of the hooks-claimed line that is no known claim is refused by its words, with the line to write; the known words are taken in any spacing; the board names the part and its verdict stands; (j) a known agent's form with a blank: the blank is named.
# =============================================================================
case_the_form_names_the_hook_file_the_board_reads() {
  cf_reset
  local L="an agent the kit does not know gets a form with blanks that a second run reads, and check-board's hooks line reads the hook file the form names" g form text out v
  _as_setup; form="$SB_WORK/process/AGENT.md"
  _as --yes opencode
  [ "$AS_RC" -eq 0 ] && grep -x -- '- agent: opencode' "$form" >/dev/null 2>&1 && grep -xF -- '- session variable: `OPENCODE_SESSION_ID`' "$form" >/dev/null || cf "(a) no form for opencode with its name and variable (exit $AS_RC): $(_as_said)"
  grep '^- hook file: <' "$form" >/dev/null || cf "(a) the hook file is not a blank"
  [ ! -e "$SB_WORK/.claude" ] && [ ! -e "$SB_WORK/.codex" ] && [ ! -e "$SB_WORK/.agents" ] || cf "(a) an agent's hook file was written for a name the kit does not know"
  _as opencode </dev/null
  case "$AS_OUT" in *"still has blanks: "*"hook file"*) : ;; *) cf "(b) a second run does not name the blanks: $(_as_said)" ;; esac
  text="$(sed -e 's/^- hook file: .*/- hook file: `.opencode\/kit.js`/' -e 's/^- hooks claimed: .*/- hooks claimed: commit only/' -e 's/^\(- [a-z -]*\): <.*/\1: said/' "$form")"; printf '%s\n' "$text" > "$form"
  _as opencode </dev/null
  case "$AS_OUT" in *"NOT WIRED: .opencode/kit.js"*) : ;; *) cf "(c) an absent hook file is not said to be unwired: $(_as_said)" ;; esac
  mkdir "$SB_WORK/.opencode"; printf 'run("scripts/hooks/agent-message.sh")\n' > "$SB_WORK/.opencode/kit.js"
  _as opencode </dev/null
  case "$AS_OUT" in *".opencode/kit.js runs the kit's hooks"*) : ;; *) cf "(c) a wired hook file is not read as such: $(_as_said)" ;; esac
  case "$AS_OUT" in *"scripts/hooks/agent-message.sh"*"unchecked"*"row"*"opencode"*"runs the kit's hooks"*) : ;; *) cf "(c) it says the hooks run and not first that a name with no row in the table goes unchecked, and what to do: $(_as_said)" ;; esac
  text="$(sed 's|^- fresh reviewer: .*|- fresh reviewer: `opencode run "<task>"`|' "$form")"; printf '%s\n' "$text" > "$form"
  grep -F 'opencode run "<task>"' "$form" >/dev/null || _fixture_die "${FUNCNAME[0]}: the filled line that holds a placeholder was not planted"
  _as opencode </dev/null
  case "$AS_OUT" in *"still has blanks"*) cf "(c2) a filled line that holds <task> is called a blank: $(_as_said)" ;; esac
  text="$(sed 's|^- hook file: .*|- hook file: ../out.js|' "$form")"; printf '%s\n' "$text" > "$form"
  _as opencode </dev/null
  case "$AS_OUT" in *"outside the project (../out.js)"*) : ;; *) cf "(d) a hook file outside the project is not said to be one: $(_as_said)" ;; esac
  teardown

  _as_setup; form="$SB_WORK/process/AGENT.md"
  seed_issue todo "$SB_PREFIX-432" agentform chore "Agent form"
  _as --yes antigravity
  publish_sandbox
  out="$(cb_run)"; g="$(printf '%s\n' "$out" | _cb_g_section)"; v="$(printf '%s\n' "$out" | grep '^── board-drift:')"
  printf '%s\n' "$g" | grep 'enabled by:' >/dev/null || cf "(precondition) arm [g] is not enabled: $g"
  printf '%s\n' "$g" | grep 'hooks claimed' >/dev/null && cf "(i) the board names the claims of a form as the kit writes it: $(printf '%s\n' "$g" | grep 'hooks claimed')"
  printf '%s\n' "$g" | grep 'hooks: ' | grep -v 'git hooks: ' >/dev/null && cf "(e) a wired Antigravity project is reported: $(printf '%s\n' "$g" | grep 'hooks: ')"
  cp "$form" "$SB_TMP/whole"
  for text in 'commit only' 'none' 'edit gate,hat cleared ,  commit record'; do
    sed "s|^- hooks claimed: .*|- hooks claimed: $text|" "$SB_TMP/whole" > "$form"; _as antigravity </dev/null
    [ "$AS_RC" -eq 0 ] || cf "(i) the claims '$text' were refused (exit $AS_RC): $(_as_said)"
    case "$AS_OUT" in *"still has blanks"*) cf "(j) a form with no blank is said to have one: $(_as_said)" ;; esac
  done
  for text in 'Edit gate' 'edit gate; hat cleared; commit record' 'commit record, edit gate and hat cleared'; do
    sed "s|^- hooks claimed: .*|- hooks claimed: $text|" "$SB_TMP/whole" > "$form"; _as antigravity </dev/null
    case "$AS_RC:$AS_OUT" in "1:"*"'${text#commit record, }'"*"edit gate, hat cleared, commit record, commit only, none"*"Next: "*"- hooks claimed: edit gate, hat cleared, commit record"*) : ;; *) cf "(i) the claims '$text' were not refused by the part that is none, with the line to write (exit $AS_RC): $(_as_said)" ;; esac
  done
  _as_push "odd claims"
  out="$(cb_run)"; g="$(printf '%s\n' "$out" | _cb_g_section | grep 'hooks claimed')"
  case "$g" in *"'edit gate and hat cleared'"*⚠*"Next: "*) : ;; *) cf "(i) the board does not name the claim nothing checks: [$g]" ;; esac
  [ "$(printf '%s\n' "$out" | grep '^── board-drift:')" = "$v" ] || cf "(i) a claim nothing checks moved the board's verdict: $(printf '%s\n' "$out" | grep '^── board-drift:'), was $v"
  sed 's|^- permissions: .*|- permissions: <what a person must allow>|' "$SB_TMP/whole" > "$form"; _as antigravity </dev/null
  case "$AS_RC:$AS_OUT" in "0:"*"yours, left alone"*"still has blanks: permissions"*) : ;; *) cf "(j) a known agent's form with a blank is left alone and the blank is not named (exit $AS_RC): $(_as_said)" ;; esac
  cp "$SB_TMP/whole" "$form"
  git -C "$SB_WORK" mv .agents/hooks.json .agents/off.json; _as_push "no hooks"
  g="$(cb_run | _cb_g_section)"
  printf '%s\n' "$g" | grep -F 'hooks: off (`.agents/hooks.json` absent)' >/dev/null || cf "(e) with the form's hook file gone, the line does not name it: $(printf '%s\n' "$g" | grep 'hooks: ' | tr '\n' '|')"
  for text in 'None' 'none.' '`.agents/hooks.json` (shared)'; do
    sed "s|^- hook file: .*|- hook file: $text|" "$form" > "$SB_TMP/f" && cp "$SB_TMP/f" "$form"; text="$(printf '%s' "$text" | tr -d '`')"
    _as antigravity </dev/null
    case "$AS_RC:$AS_OUT" in "1:"*"reads '$text'"*"Next: "*) : ;; *) cf "(h) a hook-file line '$text' was not refused by its words (exit $AS_RC): $(_as_said)" ;; esac
  done
  _as_push "odd"
  g="$(cb_run | _cb_g_section)"
  printf '%s\n' "$g" | grep -F 'hooks: not read' | grep -F '(shared)' >/dev/null || cf "(h) the board does not name the line it cannot read: $(printf '%s\n' "$g" | grep 'hooks: ' | tr '\n' '|')"
  text="$(sed 's/^- hook file: .*/- hook file: none/' "$form")"; printf '%s\n' "$text" > "$form"; _as_push "none"
  g="$(cb_run | _cb_g_section)"
  printf '%s\n' "$g" | grep -F 'hooks: off (process/AGENT.md says this agent has none)' >/dev/null || cf "(e) a form that says none is not reported as such: $(printf '%s\n' "$g" | grep 'hooks: ' | tr '\n' '|')"
  text="$(sed 's/^- hook file: .*/- hook file: <the project file>/' "$form")"; printf '%s\n' "$text" > "$form"; _as_push "blank"
  g="$(cb_run | _cb_g_section)"
  printf '%s\n' "$g" | grep -F 'hooks: off (the hook file line of process/AGENT.md is blank' >/dev/null || cf "(e) a form whose hook file line is blank is not named: $(printf '%s\n' "$g" | grep 'hooks: ' | tr '\n' '|')"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — kit-init.sh PICKS THE AGENT: THE FLAG, THE FORM, THE SESSION'S VARIABLE, CLAUDE; AND SAYS WHICH AND WHY.
#   (a) --agent antigravity: its file and the form on the trunk, Claude's not made; (b) a codex session: codex, and the closing output says what is left; (c) two agents' variables: the first, and --agent is named;
#   (d) agent-setup.sh run first, its files not committed: not refused as untracked files, and the form's agent is taken; (d2) a form that names another agent than the flag: said, with the way to change; (e) --no-hooks writes neither file nor form; (f) a name with a slash: refused, nothing written;
#   (g) a folder it cannot write: the run finishes and names the command; (h) .codex ignored by the project: the run finishes.
# =============================================================================
case_kit_init_picks_the_agent_and_says_which_and_why() {
  cf_reset
  local L="kit-init.sh wires the agent named by --agent, else the form's, else the one whose session it runs in, else Claude, prints which and why, and finishes where it cannot write the files" before
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  _hk_sandbox; _hk_run --agent antigravity
  [ "$_hk_rc" -eq 0 ] || cf "(a) exited $_hk_rc: $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  origin_has_path .agents/hooks.json && origin_has_path process/AGENT.md && [ ! -e "$SB_WORK/.claude/settings.json" ] || cf "(a) Antigravity's file and the form are not on the trunk, or Claude's was made"
  case "$_hk_out" in *"agent: antigravity (--agent)"*"write_file("*) : ;; *) cf "(a) the run does not say which agent and what is left to do" ;; esac
  case "$_hk_out" in *"you must still do this:"*"have a session of antigravity run ./scripts/agent-check.sh"*) : ;; *) cf "(a) the closing output does not say to run the agent check, which day one waits for" ;; esac
  teardown
  _hk_sandbox; CODEX_THREAD_ID=t1 _hk_run
  [ "$_hk_rc" -eq 0 ] && origin_has_path .codex/hooks.json && origin_has_path .codex/config.toml || cf "(b) in a Codex session its files are not on the trunk (exit $_hk_rc)"
  case "$_hk_out" in *"agent: codex (CODEX_THREAD_ID is set"*"Not tested with a live session"*) : ;; *) cf "(b) the run does not say why Codex, or that it is untested" ;; esac
  teardown
  _hk_sandbox; CLAUDE_CODE_SESSION_ID=c1 CODEX_SESSION_ID=x1 _hk_run
  case "$_hk_out" in *"agent: claude (CLAUDE_CODE_SESSION_ID is set"*"CODEX_SESSION_ID: --agent <name> chooses"*) : ;; *) cf "(c) with two agents' variables set, the run does not name both and the flag: $(printf '%s\n' "$_hk_out" | grep 'agent: ')" ;; esac
  teardown
  _hk_sandbox; ( cd "$SB_WORK" && ./scripts/agent-setup.sh --yes antigravity ) >/dev/null 2>&1 || _fixture_die "agent-setup.sh did not run in the kit-init sandbox"
  _hk_run
  [ "$_hk_rc" -eq 0 ] && origin_has_path .agents/hooks.json || cf "(d) after agent-setup.sh the run exited $_hk_rc or its file is not on the trunk: $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  case "$_hk_out" in *"agent: antigravity (process/AGENT.md names it)"*) : ;; *) cf "(d) the form's agent was not taken" ;; esac
  [ ! -x "$SB_WORK/scripts/agent-check.sh" ] || git -C "$SB_WORK" show "HEAD:process/AGENT.md" | grep '^- day one: ' >/dev/null || cf "(d) the landed form does not say that day one waits for the agent's check"
  teardown
  _hk_sandbox; ( cd "$SB_WORK" && ./scripts/agent-setup.sh --yes claude ) >/dev/null 2>&1 || _fixture_die "agent-setup.sh did not run in the kit-init sandbox"
  _as_push "Claude's wiring"; _hk_run --agent codex
  case "$_hk_out" in *"To change over, "*"
- day one: waits for ./scripts/agent-check.sh"*) : ;; *) cf "(d2) the change-over day one prints does not have, at the left edge, the line that keeps it waiting carried into the new form" ;; esac
  case "$_hk_out" in *"process/AGENT.md describes claude, not codex"*"To change over, "*"./scripts/agent-setup.sh codex"*) : ;; *) cf "(d2) over a form of another agent the run does not say so, with the way to change: $(printf '%s\n' "$_hk_out" | grep 'AGENT.md' | tr '\n' '|')" ;; esac
  teardown
  _hk_sandbox; _hk_run --no-hooks --agent codex
  [ "$_hk_rc" -eq 0 ] && [ ! -e "$SB_WORK/.codex" ] && [ ! -e "$SB_WORK/process/AGENT.md" ] || cf "(e) --no-hooks exited $_hk_rc or wrote an agent's file"
  case "$_hk_out" in *"./scripts/agent-setup.sh codex"*) : ;; *) cf "(e) the closing output does not name the command for that agent" ;; esac
  teardown
  _hk_sandbox; before="$(git -C "$SB_WORK" status --porcelain)"; _hk_run --agent ../x
  [ "$_hk_rc" -ne 0 ] && [ "$(git -C "$SB_WORK" status --porcelain)" = "$before" ] || cf "(f) a bad agent name exited $_hk_rc or changed the tree"
  teardown
  _hk_sandbox; printf 'x\n' > "$SB_WORK/.codex"; _as_push "a file there"
  _hk_run --agent codex
  [ "$_hk_rc" -eq 0 ] || cf "(g) files it cannot write refused the run (exit $_hk_rc): $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  case "$_hk_out" in *"Not all of codex's hooks are wired"*".codex/hooks.json"*"./scripts/agent-setup.sh codex"*) : ;; *) cf "(g) the closing output does not say what is not wired" ;; esac
  teardown
  _hk_sandbox; printf '.codex/\n' >> "$SB_WORK/.gitignore"; _as_push "ignore it"
  _hk_run --agent codex
  [ "$_hk_rc" -eq 0 ] && [ -f "$SB_WORK/.codex/hooks.json" ] || cf "(h) with .codex ignored the run exited $_hk_rc or wrote no file: $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — NO SHIPPED TEXT SENDS ANYONE TO THE SETTINGS EXAMPLE, WHICH NO LONGER SHIPS. The release notes are the record of older releases and are not read; nor is this directory.
# =============================================================================
case_no_shipped_text_names_the_settings_example() {
  cf_reset
  local L="no shipped file names .claude/settings.json.example, which scripts/agent-setup.sh replaced" hits
  if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "an adopted tree may still hold .claude/settings.json.example, and texts of its own that name it"; return; fi
  [ ! -e "$REAL_REPO_ROOT/.claude/settings.json.example" ] || cf ".claude/settings.json.example still ships"
  hits="$(cd "$REAL_REPO_ROOT" && grep -rlF 'settings.json.example' . 2>/dev/null | grep -v -e '^\./\.git/' -e '^\./scripts/test/' -e '^\./process/KIT-RELEASE-' -e '^\./process/KIT-MANIFEST$')"
  [ -z "$hits" ] || cf "named in: $(printf '%s' "$hits" | tr '\n' ' ')"
  finish "$L"
}
