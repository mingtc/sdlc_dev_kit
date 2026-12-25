#!/usr/bin/env bash
# KIT-CLASS: KIT — hands another agent's hook message to the kit's own hook, and answers in that agent's form. See process/contracts/role-gate.md § 6.
#
#   agent-message.sh <codex|antigravity|claude> <require-role.sh|agent-record.sh|session-start.sh> [the hook's arguments]
#   agent-message.sh <agent> <unattended-rules.sh command|unattended-rules.sh edit|stop-ask.sh>   the two that do nothing unless KIT_UNATTENDED is 1
#
# The hooks beside this file read Claude Code's field names, and Claude's settings call them directly. Another agent names the same facts otherwise: called directly, the edit gate would find no path and allow every
# edit, and the record hook no call and record nothing, in silence. That agent's own hook file calls this script instead.
#
# THE TABLE, a row per agent: where its message holds each fact, as paths kit_json_get reads (the first of several, by commas, that is there; `-` for none), and how it takes a refusal.
#   session  the session's id, the parent's in a sub-agent      leg   the sub-agent's own id: one equal to the session's is no sub-agent
#   edit     the file an edit names, or `patch:<path>`: a patch text, which names several, each on a line of its own (Add, Update and Delete File, Move to)
#   command  the text of a shell call
#   refusal  `exit`: status 2 and the reason on stderr; `deny`: status 0 and {"decision":"deny","reason":…}, any other status being taken for a broken hook, whose call goes on
# Known from: claude and antigravity (agy 1.6.3), recorded messages; codex, its published schema and documentation, never a live session. Antigravity's ids are read from the message alone: its hooks get no
# variable for the root conversation. Its stop message holds no reply, so stop-ask.sh has nothing to judge there; Codex's has Claude's own names, and goes through as it is.
KIT_AGENT_MESSAGES='claude session_id agent_id tool_use_id cwd tool_name tool_input.file_path,tool_input.notebook_path source tool_input.command exit
codex session_id agent_id tool_use_id cwd tool_name patch:tool_input.command source tool_input.command exit
antigravity rootConversationId,conversationId conversationId toolCall.id cwd toolCall.name toolCall.args.Path,toolCall.args.TargetFile - toolCall.args.CommandLine deny'
#
# A MESSAGE IT CANNOT READ ALLOWS THE CALL, since a hook must not lock a session out: no JSON, or no path for the edit gate, or no call id or folder for the record. It says so in one line on stderr and leaves that
# line in <git dir>/kit-agent-unread/<agent>-<hook>, the newest one, for whoever checks that the wiring works; never any of the message.
#
# A SUB-AGENT'S START IS NOT A SESSION'S. An agent that fires its session-start hook for a sub-agent too would clear the hat of the session that is still working, so that message goes no further.
set -u
unset CDPATH
here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd -P)" || exit 0
agent="${1:-}"; hook="${2:-}"; hook="${hook##*/}"
[ $# -lt 2 ] || shift 2
message="$(cat 2>/dev/null || true)"

refusal=exit; row=""
while read -r name f_session f_leg f_call f_cwd f_tool f_edit f_source f_command form; do
  [ "$name" != "$agent" ] || { row=1; refusal="$form"; break; }
done <<< "$KIT_AGENT_MESSAGES"

_allow() { [ "$refusal" != deny ] || printf '{}\n'; exit 0; }
_unread() {   # <why> — said, marked, and allowed
  local line dir
  line="agent-message.sh: a message for ${hook:-no hook} from ${agent:-no agent} was not read ($1), so the call goes on unchecked"
  printf '%s\n' "$line" >&2
  dir="$(cd "$here" && dir="$(git rev-parse --git-common-dir 2>/dev/null)" && cd "$dir" && pwd)" && mkdir -p "$dir/kit-agent-unread" 2>/dev/null \
    && printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$line" 2>/dev/null > "$dir/kit-agent-unread/${agent//[!A-Za-z0-9_-]/_}-${hook//[!A-Za-z0-9._-]/_}"
  _allow
}
[ -n "$row" ] || _unread "the table has no such agent"
case "$hook" in
  require-role.sh|agent-record.sh|session-start.sh) ;;
  unattended-rules.sh|stop-ask.sh) [ "${KIT_UNATTENDED:-}" = 1 ] || _allow ;;
  *) _unread "it hands messages to require-role.sh, agent-record.sh, session-start.sh, unattended-rules.sh and stop-ask.sh only" ;;
esac
[ -x "$here/$hook" ] || _unread "scripts/hooks/$hook is missing or not executable"
# shellcheck source=../lib/hook-json.sh
. "$here/../lib/hook-json.sh" 2>/dev/null || _unread "scripts/lib/hook-json.sh is missing"

_at() {   # <paths, by commas> — the first that holds a string
  local rest="$1," v
  while [ -n "$rest" ]; do
    v="$(printf '%s' "$message" | kit_json_get "${rest%%,*}")" || return 2   # return-class: internal
    [ -z "$v" ] || { printf '%s' "$v"; return 0; }
    rest="${rest#*,}"
  done
}
_js() {   # <text> — as the body of a JSON string
  local tab=$'\t' cr=$'\r'
  printf '%s\n' "$1" | LC_ALL=C tr -d '\000-\010\013\014\016-\037' | LC_ALL=C sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e "s/$tab/\\\\t/g" -e "s/$cr/\\\\r/g" | LC_ALL=C awk 'NR > 1 { printf "%s", "\\n" } { printf "%s", $0 }'
}

session="$(_at "$f_session")" || _unread "it is not whole JSON"
leg="$(_at "$f_leg")"; [ "$leg" != "$session" ] || leg=""
cwd="$(_at "$f_cwd")"
[ "$hook" != session-start.sh ] || [ -z "$leg" ] || _allow
unset CLAUDE_PROJECT_DIR   # inherited from a Claude session this agent was started in, it would name that session's project; the hooks fall back on the tree they stand in

_hand() {   # <path of the edit> [the hook's arguments] — the message as the hooks read it, to the hook
  local edit="$1" m; shift
  m="{\"kit_agent\":\"$(_js "$agent")\",\"session_id\":\"$(_js "$session")\",\"cwd\":\"$(_js "$cwd")\",\"tool_use_id\":\"$(_js "$call")\",\"tool_name\":\"$(_js "$tool")\",\"source\":\"$(_js "$src")\""
  [ -z "$leg" ] || m="$m,\"agent_id\":\"$(_js "$leg")\""
  printf '%s\n' "$m,\"tool_input\":{\"file_path\":\"$(_js "$edit")\",\"command\":\"$(_js "$command")\",\"bypass\":\"$bypass\"}}" | "$here/$hook" "$@"
}
_judge() {   # <path of the edit> [the hook's arguments] — hand it over; on a refusal, answer in the agent's form and end
  local why rc
  if [ "$refusal" = exit ]; then _hand "$@" || { rc=$?; exit "$rc"; }; return 0; fi   # exit-class: internal (the hook's own status, handed on; its refusal is printed)
  why="$(_hand "$@" 2>&1 >/dev/null)"; rc=$?
  [ "$rc" -ne 2 ] || { printf '{"decision":"deny","reason":"%s"}\n' "$(_js "$why")"; exit 0; }
  [ -z "$why" ] || printf '%s\n' "$why" >&2
}

call="$(_at "$f_call")"; tool="$(_at "$f_tool")"; src=""; [ "$f_source" = - ] || src="$(_at "$f_source")"; command=""; bypass=""
case "$hook" in
  stop-ask.sh)
    [ "$refusal" = exit ] || _unread "its stop message holds no reply"
    printf '%s\n' "$message" | "$here/$hook"; exit 0 ;;
  session-start.sh)
    if [ "$refusal" = exit ]; then _hand "" "$@"; exit 0; fi
    # Antigravity reads JSON here and adds a step's text to the session; plain text would be dropped.
    out="$(_hand "" "$@" 2>/dev/null)"
    [ -z "$out" ] || { printf '{"injectSteps":[{"systemMessage":{"systemMessage":"%s"}}]}\n' "$(_js "$out")"; exit 0; } ;;
  agent-record.sh)
    [ -n "$call" ] && [ -n "$cwd" ] || _unread "it holds no call id or no folder"
    _judge "" "$@" ;;
  require-role.sh|unattended-rules.sh)
    if [ "$hook ${1:-}" = "unattended-rules.sh command" ]; then
      command="$(_at "$f_command")"; [ -n "$command" ] || _unread "it holds no command"
      # Antigravity's own error text offers this argument after a command its sandbox refused. Inside a string its quotes would be escaped.
      ! printf '%s' "$message" | tr '\n' ' ' | grep -E '[{,][[:space:]]*"BypassSandbox"[[:space:]]*:[[:space:]]*"?[Tt]rue' >/dev/null || bypass=1
      _judge "" "$@"; _allow
    fi
    case "$f_edit" in
      patch:*)
        # As Codex's own patch reader does (codex-rs/apply-patch, read 2026-12-24): it trims a line before it looks for a header, except beneath an Update File, where a line that begins with a blank is the file's own text.
        edits="$(_at "${f_edit#patch:}" | LC_ALL=C awk '{ sub(/[ \t\r]+$/, ""); if (!update) sub(/^[ \t]+/, "") }
          /^[*][*][*] ((Add|Update|Delete) File|Move to):/ { update = /^[*][*][*] (Update|Move)/; sub(/^[^:]*: */, ""); print }')"
        [ -n "$edits" ] || _unread "its patch names no file"
        while IFS= read -r edit; do [ -z "$edit" ] || _judge "$edit" "$@"; done <<< "$edits" ;;
      *) edit="$(_at "$f_edit")"; [ -n "$edit" ] || _unread "it names no file"
         _judge "$edit" "$@" ;;
    esac ;;
esac
_allow
