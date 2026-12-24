#!/usr/bin/env bash
# KIT-CLASS: KIT — holds an unattended session of an agent other than Claude Code to the deny rules of the unattended profile. See process/contracts/agent-setup.md § 5.
#
# Called by agent-message.sh, before a command or an edit, and only under KIT_UNATTENDED=1. Claude Code enforces those rules itself; no other agent reads them, and none can express them all in a form of its own.
# So the profile's `deny` list stays the one list: `Bash(<text>)` is matched against each command of a call, `Edit(<path>)` against the file an edit names, `*` standing for anything and a closing `:*` for any
# arguments. Read rules and a tool's bare name are not judged here, nor is the allow list: what else may run is the agent's own sandbox's to say. Like the list itself this removes the usual routes and is no boundary.
#
# Exit 0 allows; 2 refuses, with the reason on stderr.
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd -P)" || exit 0
if ! { . "$root/scripts/lib/hook-json.sh" && . "$root/scripts/lib/refuse.sh"; } 2>/dev/null; then
  echo "unattended-rules.sh: scripts/lib is incomplete, so no rule can be read and every call is refused. Next: stop here and say so; a person restores it." >&2
  exit 2   # exit-class: internal
fi
payload="$(cat)"
profile=.claude/settings.unattended.json; [ -f "$root/$profile" ] || profile="$profile.example"
_field() { printf '%s' "$payload" | kit_json_get "tool_input.$1"; }
_refuse() {   # <what refuses it>
  kit_refuse 2 unattended-rule "Error: refused, for this session runs with nobody watching: $1." \
    "Next: do not repeat it, nor reach the same thing another way. Run the command your role doc gives, as written; if the work needs what was refused, file that with ./scripts/ask.sh and park the card. Then carry on: this refuses one call, not the session."
}
rules="$(awk '/"deny"[ \t]*:/ { on = 1; next } on && /^[ \t]*\]/ { exit } on { sub(/^[ \t]*"/, ""); sub(/",?[ \t\r]*$/, ""); print }' "$root/$profile" 2>/dev/null)"
case "$rules" in *"Bash("*) ;; *) _refuse "the deny list of $profile could not be read, so no call can be judged" ;; esac

[ -z "$(_field bypass)" ] || _refuse "the call asks to leave the sandbox"
command="$(_field command)"; path="$(_field file_path)"
while IFS= read -r rule; do
  text="${rule#*(}"; text="${text%)}"
  case "$rule" in
    "Bash("*) [ -n "$command" ] || continue
      # each command of the call, as the shell parts them; a quoted text that holds such a mark is parted too, which can only refuse more
      while IFS= read -r one; do
        one="${one#"${one%%[![:space:](]*}"}"
        case "$text" in *[!*]:\*|*[!*:]:\*) [[ "$one" == "${text%:\*}" || "$one" == "${text%:\*}"[[:space:]]* ]] ;; *) [[ "$one" == $text ]] ;; esac && _refuse "\`$one\` matches the rule $rule of $profile"
      done <<< "$(printf '%s\n' "$command" | sed -e 's/&&/\
/g' -e 's/[;|&]/\
/g')" ;;
    "Edit("*) [ -n "$path" ] || continue
      [[ "/$path" != */${text#./} ]] || _refuse "$path is a file the rule $rule of $profile keeps from edits" ;;
  esac
done <<< "$rules"
exit 0
