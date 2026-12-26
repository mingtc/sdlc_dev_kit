#!/usr/bin/env bash
# KIT-CLASS: KIT — one agent's wiring: the files the kit writes for it, and the form process/AGENT.md. See process/contracts/agent-setup.md.
#
# Sourced by scripts/agent-setup.sh and scripts/kit-init.sh (which write), scripts/agent-check.sh, and scripts/check-board.sh
# (which asks which hook file is in force); scripts/lib/agent-record.sh loads it for them. It prints and returns; it never exits.
#
#   kit_aform_get <form> <name>          the value of the form's `- <name>: ` line, without backticks; nothing where the line is absent, empty or still a <blank>
#   kit_aform_hook_file <root>           the project's hook file: the form's, `none` where the form says so, Claude Code's where there is no form or its line is blank
#   kit_aform_odd <root>                 the form's hook-file line where it is neither one path nor `none`; nothing where it can be read
#   kit_aform_claimed <form> <claim>     0 where the form's `hooks claimed` line holds that claim
#   kit_aform_claims_odd <form>          the parts of that line that are none of KIT_AFORM_CLAIMS, quoted; nothing where all are known
#   kit_aform_wired <root> [<hook>]      0 where that file runs a hook of scripts/hooks/ (or the one named, with its arguments; quotes are not compared)
#   kit_aform_sessions                   the agents whose session this is: `<agent> <variable>` per line
#   kit_aform_known <agent>              0 for an agent the kit holds the files and the form of
#   kit_aform_files <agent>              the project paths it needs, one per line, the form last
#   kit_aform_text <root> <agent> <path> what that file holds
#   kit_aform_state <root> <agent> <path>  one word: absent, same, wired (differs and holds every part), differs, or blocked (a link or a file stands in the way)
#   kit_aform_missing <root> <agent> <path>  the parts a `differs` file lacks
#   kit_aform_put <root> <agent> <path>  writes an absent file, whole or not at all; never one that exists
#   kit_aform_unattended <root> <agent>  the line that launches it with nobody watching, and what is then held
#   kit_aform_trunk_open <root> <profile>  the project's trunk, where no deny rule of that file stops a push of a work branch to it; nothing where one does, for `main`, which the shipped rules name, or where it holds no list; 3 where nothing names a trunk the remote has; the caller sources hook-json.sh
#   kit_aform_after <root> <agent>       what the person must still do
#   kit_aform_blanks <form>              the names of the lines not filled in
#   kit_aform_owed <form>                the checks of scripts/agent-check.sh this form must have passed, by id
#   kit_aform_verdict <form>             `none` (no result for the agent it names), `passed`, or `failed <the ids owed that failed; where none did, those with no pass>`
#   kit_aform_checked <form> <what>      the last result's `date`, `agent` or `version`
#   kit_aform_version <agent>            what the installed agent says its version is; nothing where it is not known or not found
#   kit_aform_other <root> <agent> [waits]  where the form names another agent: that, and how to change over; else nothing. `waits`, or a `day one` line in the form, adds the line to carry over
#   kit_aform_row <agent>                what becomes of the calls of an agent that scripts/hooks/agent-message.sh has no row for

KIT_AFORM_REL="process/AGENT.md"
KIT_AFORM_TEMPLATE="process/templates/AGENT.template.md"
KIT_AFORM_KNOWN="claude codex antigravity"
KIT_AFORM_CLAIMS="edit gate, hat cleared, commit record, commit only, none"   # the words its `hooks claimed` line may hold
KIT_AFORM_CLAIMS_NEXT="write that line of $KIT_AFORM_REL again, with those of these words that are so and a comma between them, as in: - hooks claimed: edit gate, hat cleared, commit record"
KIT_AFORM_RESULT="## Last check"
KIT_AFORM_DAY_ONE="- day one: waits for ./scripts/agent-check.sh"   # a new project's form holds it until the check passes

kit_aform_get() {
  [ -f "$1" ] || return 0
  LC_ALL=C awk -v k="- $2: " '{ sub(/\r$/, "") } index($0, k) == 1 { v = substr($0, length(k) + 1); gsub(/`/, "", v); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
    if (v !~ /^<.*>$/) print v; exit }' "$1"
}

kit_aform_blanks() {
  [ -f "$1" ] || return 0
  local n   # a blank is what kit_aform_get reads as none, so the two cannot differ: a value may hold a `<word>` of its own
  LC_ALL=C sed -n 's/^- \([a-z][a-z -]*\):.*/\1/p' "$1" | while IFS= read -r n; do [ -n "$(kit_aform_get "$1" "$n")" ] || printf '%s\n' "$n"; done
}

# What a form owes: the checks every agent must pass, and one for each thing it claims, so a claim is never taken on its word.
kit_aform_owed() {
  printf '%s' "2 3 4 6 7"
  [ "$(kit_aform_get "$1" sub-agents)" != "told apart" ] || printf ' 7b'
  ! kit_aform_claimed "$1" "edit gate" || printf ' 10'
  ! kit_aform_claimed "$1" "hat cleared" || printf ' 11'
  echo
}

_kit_aform_claims() { kit_aform_get "$1" "hooks claimed" | LC_ALL=C tr ',' '\n' | LC_ALL=C sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d'; }   # one per line
kit_aform_claimed() { case $'\n'"$(_kit_aform_claims "$1")"$'\n' in *$'\n'"$2"$'\n'*) return 0 ;; esac; return 1; }   # return-class: predicate

# A claim in other words owes no check, so whoever reads the form names it: a check would pass without having looked.
kit_aform_claims_odd() {
  local part odd=""
  while IFS= read -r part; do case ", $KIT_AFORM_CLAIMS," in *", $part,"*) ;; *) [ -z "$part" ] || odd="$odd${odd:+, }'$part'" ;; esac; done <<< "$(_kit_aform_claims "$1")"
  [ -z "$odd" ] || printf '%s\n' "$odd"
}

# The result is a line `Checked <date> with <agent>, version <version>, kit <version>: …` and a table, `| <id> | <check> | <pass|fail|…> | <what was seen> |`.
_kit_aform_result() { [ -f "$1" ] || return 0; LC_ALL=C awk -v h="$KIT_AFORM_RESULT" '{ sub(/\r$/, "") } /^## / { on = ($0 == h); next } on' "$1"; }

kit_aform_checked() {
  local at='s/^Checked \([0-9-]*\) with \([a-z0-9-]*\), version \(.*\), kit [^,:]*: [^:]*$/'
  case "$2" in date) at="$at\\1/p" ;; agent) at="$at\\2/p" ;; *) at="$at\\3/p" ;; esac
  _kit_aform_result "$1" | sed -n "$at" | sed -n 1p
}

kit_aform_verdict() {
  local rows id bad="" fell=""
  if [ -z "$(kit_aform_checked "$1" agent)" ] || [ "$(kit_aform_checked "$1" agent)" != "$(kit_aform_get "$1" agent)" ]; then echo none; return 0; fi
  rows="$(_kit_aform_result "$1" | sed -n 's/^| *\([0-9a-z]*\) *|[^|]*| *pass *|.*/\1/p')"
  for id in $(kit_aform_owed "$1"); do case $'\n'"$rows"$'\n' in *$'\n'"$id"$'\n'*) ;; *) bad="$bad $id" ;; esac; done
  for id in $bad; do ! _kit_aform_result "$1" | grep "^| *$id *|[^|]*| *fail *|" >/dev/null || fell="$fell $id"; done   # a check that was never reached is not one that failed
  [ -z "$fell" ] || bad="$fell"
  if [ -z "$bad" ]; then echo passed; else echo "failed$bad"; fi
}

kit_aform_version() {
  local c
  case "$1" in claude|codex) c="$1" ;; antigravity) c=agy ;; *) return 0 ;; esac
  command -v "$c" >/dev/null 2>&1 || return 0
  "$c" --version 2>/dev/null </dev/null | sed -n 1p | LC_ALL=C tr -cd 'A-Za-z0-9 ._()-' | cut -c1-60
}

# A path the form gives is used only inside the project: an absolute one, or one that climbs out, is no hook file.
kit_aform_inside() { case "/$1/" in //*|*/../*|*'/~/'*) return 1 ;; esac; return 0; }   # return-class: predicate

# A hook-file line that is neither one path nor the word none (`None.`, a path with a remark after it) is printed here, for whoever reads the form to
# refuse by name. Guessing at it would name a file that is not there.
kit_aform_odd() {   # <root>
  local v; v="$(kit_aform_get "$1/$KIT_AFORM_REL" "hook file")"
  case "$v" in none) ;; *[[:space:]]*|[Nn][Oo][Nn][Ee]|[Nn][Oo][Nn][Ee].) printf '%s\n' "$v" ;; esac
}

kit_aform_hook_file() {
  local v; v="$(kit_aform_get "$1/$KIT_AFORM_REL" "hook file")"
  if [ -n "$v" ] && { [ "$v" = none ] || kit_aform_inside "$v"; }; then printf '%s\n' "$v"; else printf '%s\n' .claude/settings.json; fi
}

kit_aform_wired() {
  local f; f="$(kit_aform_hook_file "$1")"
  [ "$f" != none ] && [ -f "$1/$f" ] || return 1   # return-class: predicate
  case "$f" in
    *.json) grep '"command"' "$1/$f" 2>/dev/null | grep -F "scripts/hooks/" ;;
    *) grep -F "scripts/hooks/" "$1/$f" 2>/dev/null ;;
  esac | sed -e 's/\\"//g' -e 's/"//g' | grep -F -- "${2:-scripts/hooks/}" >/dev/null
}

# The agents whose session this process is in, by the variables KIT_AGENT_TABLE names: `<agent> <variable>`, one per line.
kit_aform_sessions() {
  local name lead leg _
  while read -r name lead leg _; do
    [ -n "$lead" ] || continue
    if [ -n "${!lead:-}" ]; then echo "$name $lead"
    elif [ "$leg" != - ] && [ -n "${!leg:-}" ]; then echo "$name $leg"; fi
  done <<< "${KIT_AGENT_TABLE:-}"
}

kit_aform_other() {
  local was; [ -f "$1/$KIT_AFORM_REL" ] || return 0
  was="$(kit_aform_get "$1/$KIT_AFORM_REL" agent)"
  [ "$was" != "$2" ] || return 0
  printf '%s\n' "$KIT_AFORM_REL describes ${was:-no agent}, not $2, and was left alone, so the board still reads its hook file. To change over, delete $KIT_AFORM_REL and, in your own terminal, run ./scripts/agent-setup.sh $2."
  # The new form is written without it, and without it day one would stop waiting. A project past day one holds no such line.
  if [ -n "${3:-}" ] || [ -n "$(kit_aform_get "$1/$KIT_AFORM_REL" "day one")" ]; then
    printf '%s\n' "Then add this line at the end of the new form, so that day one still waits for the agent check:" "$KIT_AFORM_DAY_ONE"
  fi
}

kit_aform_row() {
  printf '%s\n' "scripts/hooks/agent-message.sh lets a call go on unchecked when its table has no row for the agent. Unless it has one for $1, add it there, as the text above the table says. The file is the kit's: an upgrade asks you to merge your row."
}

kit_aform_known() { case " $KIT_AFORM_KNOWN " in *" $1 "*) return 0 ;; esac; return 1; }   # return-class: predicate

kit_aform_files() {
  case "$1" in
    claude) printf '%s\n' .claude/settings.json ;;
    codex) printf '%s\n' .codex/hooks.json .codex/config.toml ;;
    antigravity) printf '%s\n' .agents/hooks.json ;;
  esac
  printf '%s\n' "$KIT_AFORM_REL"
}

kit_aform_text() {
  case "$2:$3" in
    *:"$KIT_AFORM_REL") _kit_aform_form "$1" "$2" ;;
    claude:.claude/settings.json) cat <<'AFORM_EOF'
{
  "attribution": { "commit": "", "pr": "" },
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write|NotebookEdit",
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR/scripts/hooks/require-role.sh\"" }
        ]
      },
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR/scripts/hooks/agent-record.sh\" pre" }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR/scripts/hooks/agent-record.sh\" post" }
        ]
      }
    ],
    "PostToolUseFailure": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR/scripts/hooks/agent-record.sh\" post" }
        ]
      }
    ],
    "SessionStart": [
      {
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR/scripts/hooks/session-start.sh\"" }
        ]
      }
    ]
  }
}
AFORM_EOF
    ;;
    codex:.codex/hooks.json) cat <<'AFORM_EOF'
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "^apply_patch$",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex require-role.sh", "timeout": 30 },
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex unattended-rules.sh edit", "timeout": 30 }
        ]
      },
      {
        "matcher": "^Bash$",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex agent-record.sh pre", "timeout": 30 },
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex unattended-rules.sh command", "timeout": 30 }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "^Bash$",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex agent-record.sh post", "timeout": 30 }
        ]
      }
    ],
    "SessionStart": [
      {
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex session-start.sh", "timeout": 30 }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" codex stop-ask.sh", "timeout": 30 }
        ]
      }
    ]
  }
}
AFORM_EOF
    ;;
    codex:.codex/config.toml) cat <<'AFORM_EOF'
default_permissions = "kit"

[permissions.kit]
extends = ":workspace"

[permissions.kit.filesystem.":workspace_roots"]
".git" = "write"
AFORM_EOF
    ;;
    antigravity:.agents/hooks.json) cat <<'AFORM_EOF'
{
  "kit-hat-gate": {
    "PreToolUse": [
      {
        "matcher": "write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content|sed_file|notebook_edit",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity require-role.sh", "timeout": 30 },
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity unattended-rules.sh edit", "timeout": 30 }
        ]
      }
    ]
  },
  "kit-agent-record": {
    "PreToolUse": [
      {
        "matcher": "run_command",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity agent-record.sh pre", "timeout": 30 },
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity unattended-rules.sh command", "timeout": 30 }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "run_command",
        "hooks": [
          { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity agent-record.sh post", "timeout": 30 }
        ]
      }
    ]
  },
  "kit-session-start": {
    "SessionStart": [
      { "type": "command", "command": "\"$(git rev-parse --show-toplevel)/scripts/hooks/agent-message.sh\" antigravity session-start.sh", "timeout": 30 }
    ]
  }
}
AFORM_EOF
    ;;
    *) return 1 ;;   # return-class: predicate
  esac
}

# The form's values. An agent the kit does not know gets its name, and its session variable where KIT_AGENT_TABLE (lib/agent-record.sh) has one.
_kit_aform_value() {   # <agent> <name>
  local row; row="$(printf '%s\n' "${KIT_AGENT_TABLE:-}" | sed -n "s/^$1 //p" | head -n 1)"
  case "$1:$2" in
    *:agent) echo "$1" ;;
    *:"session variable") [ -z "$row" ] || echo "\`${row%% *}\`" ;;
    claude:"checked with") printf '%s\n' "$row" | awk '{ print "version " $5 ", in a live session, " $4 " (by the makers of the kit, not here)" }' ;;
    antigravity:"checked with") printf '%s\n' "$row" | awk '{ print "version " $5 ", " $4 ": its messages and session variables seen in a live session (by the makers of the kit, not here); the hook file the kit writes is not tested with one" }' ;;
    codex:"checked with") echo "its documentation, 2026-12-24; not tested with a live session" ;;
    claude:"instruction file"|codex:"instruction file"|antigravity:"instruction file") echo '`AGENTS.md`' ;;
    claude:"hook file") echo '`.claude/settings.json`' ;;
    codex:"hook file") echo '`.codex/hooks.json`' ;;
    antigravity:"hook file") echo '`.agents/hooks.json`' ;;
    claude:"fresh reviewer") echo 'a dispatched QA agent (`/orchestrate` starts one), or a new `claude` session' ;;
    codex:"fresh reviewer") echo 'a new `codex` session, or `codex exec "…"`' ;;
    antigravity:"fresh reviewer") echo 'a new `agy` session, or `agy -p "…"`' ;;
    claude:sub-agents|codex:sub-agents|antigravity:sub-agents) echo "told apart" ;;
    claude:"hooks claimed"|codex:"hooks claimed"|antigravity:"hooks claimed") echo "edit gate, hat cleared, commit record" ;;
    claude:permissions) echo "none needed; each command is approved as the session asks" ;;
    codex:permissions) echo 'the profile `kit` in `.codex/config.toml` opens `.git`; a person allows the network, to push' ;;
    antigravity:permissions) echo "an allow list in the person's own settings, write access to this project's \`.git\` in it: without that no commit is possible" ;;
  esac
}

_kit_aform_form() {   # <root> <agent> — the template with its comments dropped and the known values filled in
  local line name v
  [ -f "$1/$KIT_AFORM_TEMPLATE" ] || return 1   # return-class: internal
  LC_ALL=C awk '/^<!--/ { c = 1 } !c { print } /-->[ \t]*$/ { c = 0 }' "$1/$KIT_AFORM_TEMPLATE" | while IFS= read -r line; do
    case "$line" in
      "- "*": <"*) name="${line#- }"; name="${name%%:*}"; v="$(_kit_aform_value "$2" "$name")"; [ -z "$v" ] || line="- $name: $v" ;;
    esac
    printf '%s\n' "$line"
  done
}

# What a file must hold to count as wired: each hook command, as often as the kit's own text has it, and the settings' names beside them. A command is
# read from scripts/hooks/ on, without its quotes, so one with the project's full path written in is the same command. Under which event and
# which tool it stands is not read, and whoever prints `wired` says so.
_kit_aform_parts() {   # <root> <agent> <path>
  case "$3" in
    *.json) kit_aform_text "$@" | sed -nE -e 's/\\"//g' -e 's/.*"command": "[^"]*(scripts\/hooks\/[^"]*").*/\1/p' -e 's/^  ("attribution"):.*/\1/p' ;;
    *.toml) kit_aform_text "$@" | grep . ;;
  esac
}

kit_aform_missing() {
  local part n have
  _kit_aform_parts "$@" | LC_ALL=C sort | uniq -c | while read -r n part; do
    have="$(sed -e '/^[[:space:]]*#/d' -e 's/\\"//g' "$1/$3" 2>/dev/null | grep -oF -- "$part" | wc -l)"
    [ "$have" -ge "$n" ] && continue
    case "$part" in scripts/*) part="${part%\"}" ;; esac
    printf '%s\n' "$part"
  done
}

# A path is written only where every folder of it is a real one and nothing stands at its end: a link could lead out of the project.
_kit_aform_clear() {   # <root> <path>
  local at="$1" rest="$2/"
  while [ -n "$rest" ]; do
    at="$at/${rest%%/*}"; rest="${rest#*/}"
    [ ! -L "$at" ] || return 1   # return-class: predicate
    [ -z "$rest" ] || [ ! -e "$at" ] || [ -d "$at" ] || return 1   # return-class: predicate
  done
  [ ! -d "$at" ]
}

kit_aform_state() {
  if ! _kit_aform_clear "$1" "$3"; then   # a link is never written through, and what it leads to may be wired all the same
    if [ "$3" != "$KIT_AFORM_REL" ] && [ -f "$1/$3" ] && [ -z "$(kit_aform_missing "$@")" ]; then echo wired; else echo blocked; fi
  elif [ ! -e "$1/$3" ]; then echo absent
  elif sed '/^- day one: /d' "$1/$3" | cmp -s <(kit_aform_text "$@") -; then echo same   # that line is kit-init.sh's own
  elif [ "$3" != "$KIT_AFORM_REL" ] && [ -z "$(kit_aform_missing "$@")" ]; then echo wired
  else echo differs; fi
}

# Through a file beside it, so a run cut off leaves no half of it; the next run takes the same name again.
kit_aform_put() {
  local f="$1/$3" tmp="$1/$3.agent-setup"
  _kit_aform_clear "$1" "$3" && [ ! -e "$f" ] || return 1   # return-class: predicate
  mkdir -p "$(dirname "$f")" 2>/dev/null && rm -f "$tmp" 2>/dev/null || return 1   # return-class: internal
  { kit_aform_text "$@" > "$tmp"; } 2>/dev/null && mv "$tmp" "$f" 2>/dev/null && return 0
  rm -f "$tmp" 2>/dev/null
  return 1   # return-class: internal
}

# The trunk is <remote>/HEAD's, which a clone sets and `git remote add` with a fetch does not, else the one kit-init.sh stamped in scripts/config.sh. Any other
# source, a machine's init.defaultBranch or the library's last resort, is a guess, and a guess of `main` would read as a pass: status 3 instead. So is a name
# that is no branch of the remote as last fetched, from either: the trunk was renamed since.
# Claude Code and scripts/hooks/unattended-rules.sh match a rule against the text of a call, so the question is put as a call.
kit_aform_trunk_open() {
  local r="${KWT_REMOTE:-origin}" t deny rule text
  t="$(git -C "$1" symbolic-ref --short "refs/remotes/$r/HEAD" 2>/dev/null)" || t=""; t="${t#"$r"/}"
  for t in "$t" "$(sed -n 's/^# Stamped by scripts\/kit-init\.sh.*, trunk \([^ ]*\) (kit-init.*/\1/p' "$1/scripts/config.sh" 2>/dev/null | sed -n 1p)" ""; do
    [ -z "$t" ] || ! git -C "$1" show-ref --verify --quiet "refs/remotes/$r/$t" 2>/dev/null || break   # card-read-exempt: the trunk's name, not a card's branch
  done
  [ -n "$t" ] || return 3   # return-class: predicate
  [ "$t" != main ] || return 0
  deny="$( { kit_json_get 'permissions.deny.[]' < "$2"; } 2>/dev/null)" || return 0
  case "$deny" in *"Bash("*) ;; *) return 0 ;; esac
  while IFS= read -r rule; do
    case "$rule" in "Bash("*) text="${rule#Bash(}"; text="${text%)}" ;; *) continue ;; esac
    case "$text" in *[!*]:\*|*[!*:]:\*) text="${text%:\*} *" ;; esac
    [[ "git push $r feature/x:$t" != $text ]] || return 0
  done <<< "$deny"
  printf '%s\n' "$t"
}

# How that agent is launched with nobody watching, and what then holds it. Nothing is written: Claude's rules are its profile, and another agent's hook file has the hooks that read the same rules.
kit_aform_unattended() {   # <root> <agent>; 1, with the profile's path, where that holds no deny list or no launch line
  local ask='Read .claude/skills/start/SKILL.md and do what it says.' p=.claude/settings.unattended.json line deny
  [ -f "$1/$p" ] || p="$p.example"
  line="$( { kit_json_get _LAUNCH_LINE < "$1/.claude/settings.unattended.json.example"; } 2>/dev/null)"
  deny="$( { kit_json_get 'permissions.deny.[]' < "$1/$p"; } 2>/dev/null)" || deny=""   # a file cut off is no list, though a part of one can be read
  case "$deny" in *"Bash("*) ;; *) echo "$p"; return 1 ;; esac   # return-class: predicate
  case "$2" in
    # The key holds the command, three blanks, and a note that speaks of the file it stands in.
    claude) [ -n "$line" ] || { echo .claude/settings.unattended.json.example; return 1; }   # return-class: predicate
      line="${line/settings.unattended.json.example/${p##*/}}"
      printf '%s\n\n' "${line%%   *}"
      cat <<'AFORM_EOF'
Put your own numbers for <turns> and <dollars> before you run it. It reads this project's .claude/settings.json too.
dontAsk denies a call that would ask and that no allow rule covers. The two caps are the only bound on the run: leave neither out.
Do not add --bare: it skips the hooks.
AFORM_EOF
      case "${KWT_REMOTE:-origin}" in origin) ;; *) grep -F "\"Bash(git push -u $KWT_REMOTE " "$1/$p" >/dev/null || echo "Its allow rules push to origin, and this project's remote is $KWT_REMOTE: write that name in the git push allow rules of your own copy (.claude/settings.unattended.json), or no push of the run is allowed." ;; esac
      return 0 ;;
    codex) echo "KIT_UNATTENDED=1 codex exec \"$ask\"" ;;
    antigravity) echo "KIT_UNATTENDED=1 agy -p \"$ask\"" ;;
    *) echo "The kit knows no launch line for $2. It must set KIT_UNATTENDED=1, and before each command and edit $2's hook file must run scripts/hooks/agent-message.sh with unattended-rules.sh."; kit_aform_row "$2"; return 0 ;;
  esac
  cat <<AFORM_EOF

Not tried in a live unattended run.
Do first what ./scripts/agent-setup.sh $2 says is yours to do: with an untrusted hook, or a permission that is missing, the run is not held or stands still.
All of this holds only if $2 hands KIT_UNATTENDED on to its hooks. Have such a run try git push --dry-run --force first, which changes nothing: the kit must refuse it.
Held: the kit's hooks refuse what the deny list of $p names, for a command and for an edit$([ "$2" != antigravity ] || printf ', and a command that asks to leave the sandbox').
Not held: a file that list does not name (.git/config, .git/hooks/ and most of scripts/lib/ among them), one whose path is in another letter case where the disk ignores case, or a file that is itself a link to one it names;
  a file the agent only reads ($(grep -c '^Read(' <<< "$deny") rules); a file a command writes, the kit's hooks, their wiring and that list among them; a denied command inside another
  program's text (bash -c, eval, a script, a one-line function, \$( ) in a here-document) or written another way (git -C, git by its path, a redirection before it or between its words, a word
  before it such as setsid, a variable that holds a word of it); and any command the list does not name, which is the sandbox's to stop.
Not seen: a call the agent itself refused$([ "$2" != antigravity ] || printf ', and a reply that ends on a question').
No limit: the kit knows no flag that ends the run. Set one in whatever starts it.
Judge the run by git log and the board, never by its exit status or its last words.
AFORM_EOF
}

kit_aform_after() {
  local root="$1"
  case "$2" in
    claude) printf '%s\n' "Restart the session: the hooks are read at its start." ;;
    codex) cat <<'AFORM_EOF'
Not tested with a live session: these steps are from Codex's documentation.
1. Start codex in this project and trust the project. Its hooks and its permission profile load only then.
2. In the session, open /hooks and trust each hook. Codex asks again whenever one changes.
3. The profile opens the project's .git, so commits work. It leaves the network closed, so a push to a remote server fails.
   To allow it, add these two lines to .codex/config.toml; every command of a session then has the network:
       [permissions.kit.network]
       enabled = true
   A remote that is a folder on this machine needs a line for that folder instead, under [permissions.kit.filesystem]:
       "/full/path/to/the/remote.git" = "write"
4. Codex does not combine this profile with sandbox_mode. If a config of yours sets sandbox_mode, the profile is not used.
AFORM_EOF
    ;;
    antigravity)
      root="$(printf '%s' "$root" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
      cat <<AFORM_EOF
1. Trust this folder in Antigravity: project hooks do not load in Restricted Mode.
2. Allow what day one and a card need, in your own agy settings, or in a file you pass with agy --settings <file>. The kit does not write there.
   Without the write_file line no commit is possible. A remote that is a folder on this machine needs a line of its own too:
       "trustedWorkspaces": ["$root"],
       "permissions": { "allow": [
         "command(git)",
         "command(./scripts/agent-check.sh)",
         "command(./scripts/check-board.sh)",
         "command(./scripts/verify.sh)",
         "command(./scripts/move-issue.sh)",
         "command(./scripts/register-commit.sh)",
         "command(./scripts/read-verdict.sh)",
         "command(./scripts/finish-pr.sh)",
         "command(./scripts/ask.sh)",
         "command(./scripts/new-prd.sh)",
         "command(./scripts/next-id.sh)",
         "command(./scripts/new-issue.sh)",
         "command(./scripts/new-bug.sh)",
         "command(./scripts/new-refactor.sh)",
         "command(./scripts/subtask.sh)",
         "command(./scripts/run-it.sh)",
         "command(./scripts/stall.sh)",
         "write_file($root/.git)"
       ] }
   Add your own test and build commands.
   Day one also runs ./scripts/set-models.sh, the operator's act: allow command(./scripts/set-models.sh) for that session only.
   Its self-test runs ./scripts/pack.sh and ./scripts/test/run.sh: allow command(./scripts/pack.sh) and command(./scripts/test/run.sh) for that session too.
3. Restart the session. The hooks find the project from the folder agy starts them in, which its documentation does not state: if
   an edit with no hat declared is not refused, write the project's full path in .agents/hooks.json in place of \$(git rev-parse --show-toplevel).
AFORM_EOF
    ;;
    *) printf '%s\n' "Have your agent fill the blanks of $KIT_AFORM_REL and wire its own hook file to scripts/hooks/agent-message.sh, whose header names the fields it reads. Then run ./scripts/agent-setup.sh $2 again: it reads the form."
       kit_aform_row "$2" ;;
  esac
}
