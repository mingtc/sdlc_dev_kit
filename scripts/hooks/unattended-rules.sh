#!/usr/bin/env bash
# KIT-CLASS: KIT — holds an unattended session of an agent other than Claude Code to the deny rules of the unattended profile. See process/contracts/agent-setup.md § 5.
#
# Called by agent-message.sh, before a command or an edit, and only under KIT_UNATTENDED=1. Claude Code enforces those rules itself; no other agent reads them, and none can express them all in a form of its own.
# So the profile's `deny` list stays the one list: `Bash(<text>)` is matched against each command of a call, `Edit(<path>)` against the file an edit names, `*` standing for anything and a closing `:*` for any
# arguments. Read rules and a tool's bare name are not judged here, nor is the allow list: what else may run is the agent's own sandbox's to say. Like the list itself this removes the usual routes and is no boundary.
#
# THE COMMANDS OF A CALL are cut from its text as a shell reads it: quotes and escapes are taken off, a mark inside them parts nothing, a continued line is one line, `$( )`, backticks and `( )` are commands of their own,
# a remark and a here-document's body are none, though a shell runs `$( )` in the body where the word that ends it is unquoted. A command that opens with an assignment, a word such as `if` or a wrapper such as `timeout` is judged as written and again without it.
# NOT HELD: a command inside another program's text (`bash -c`, `eval`, a script, a here-document a shell reads), `$( )` in a here-document's body, an option before git's subcommand (`git -C <dir> push`), git by its
# path (`/usr/bin/git`), a redirection before the command or between its words, a wrapper the list in the code lacks (`setsid`, `ionice`, `coproc`, `builtin`), a variable that holds the word, a function defined and
# called on one line, and a file written by a command. For an edit: a path in another letter case, on a file system that ignores case, and a file that is itself a link to a guarded one.
#
# THE FILE OF AN EDIT is judged twice, and either match refuses: by its path as written, made absolute with `.`, `..` and doubled slashes taken out as text, and by where its folder really is.
#
# Exit 0 allows; 2 refuses, with the reason on stderr.
set -uo pipefail
unset CDPATH
root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd -P)" || exit 0
if ! { . "$root/scripts/lib/hook-json.sh" && . "$root/scripts/lib/refuse.sh"; } 2>/dev/null; then
  echo "unattended-rules.sh: scripts/lib is incomplete, so no rule can be read and every call is refused. Next: stop here and say so; a person restores it." >&2
  exit 2   # exit-class: internal
fi
payload="$(cat)"
profile=.claude/settings.unattended.json; [ -f "$root/$profile" ] || profile="$profile.example"
_field() { printf '%s' "$payload" | kit_json_get "$1"; }
_refuse() {   # <what refuses it>
  kit_refuse 2 unattended-rule "Error: refused, for this session runs with nobody watching: $1." \
    "Next: do not repeat it, nor reach the same thing another way. Run the command your role doc gives, as written; if the work needs what was refused, file that with ./scripts/ask.sh and park the card. Then carry on: this refuses one call, not the session."
}
_commands() {   # the call's text on stdin → its commands, one per line
  LC_ALL=C awk '
    function put(s) { buf = buf s; if (length(buf) > 400) { piece[d] = piece[d] buf; buf = "" } }
    function open(c) { piece[d] = piece[d] buf; buf = ""; quote[d] = q; d++; by[d] = c; piece[d] = ""; q = "" }
    function shut() { emit(); d--; q = quote[d] }
    function emit(  s, t) {   # as written, then without each word it opens with
      s = piece[d] buf; piece[d] = buf = ""
      while (1) {
        sub(/^[ \t]+/, "", s); if (s == "") return
        t = s; sub(/[ \t]+$/, "", t); gsub(/\001/, " ", t); print t
        t = s; if (!sub(/^([A-Za-z_][A-Za-z0-9_]*\+?=[^ \t]*|if|then|elif|else|while|until|do|!|\{|export|(time|timeout|nice|nohup|stdbuf|command|exec|env|xargs|sudo)([ \t]+((-[Iusdag]|--signal|--unset|--user)[ \t]+[^ \t]+|-[^ \t]*|[0-9.]+[smhd]?))*)[ \t]+/, "", s)) return
      }
    }
    function body(at,  k, end, line) {   # the place after the here-documents that begin at <at>; <at> where one has no end
      for (k = 1; k <= docs; k++) {
        end = at
        while (1) {
          if (end > n) { docs = 0; return at }
          line = substr(s, end); line = (match(line, /\n/)) ? substr(line, 1, RSTART - 1) : line
          end += length(line) + 1; if (dash[k]) sub(/^\t+/, "", line)
          if (line == word[k]) break
        }
        at = end
      }
      docs = 0; return at
    }
    { s = s (NR > 1 ? "\n" : "") $0 }
    END {
      n = length(s); d = 0; q = ""; docs = 0; prev = "\n"
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1); two = substr(s, i, 2); was = prev; prev = c
        if (q == "\047") { if (c == q) q = ""; else put(c ~ /[ \t\n]/ ? "\001" : c); continue }
        if (c == "\\") { i++; c = substr(s, i, 1); if (c != "\n") put(c ~ /[ \t]/ ? "\001" : c); prev = "x"; continue }
        if (q == "$") { if (c == "\047") q = ""; else put(c ~ /[ \t\n]/ ? "\001" : c); continue }
        if (c == "\"") { q = (q == "") ? c : ""; continue }
        if (two == "$(") { open(")"); i++; prev = "\n"; continue }
        if (c == "`") { if (d && by[d] == c) shut(); else { open(c); prev = "\n" }; continue }
        if (q != "") { put(c ~ /[ \t\n]/ ? "\001" : c); continue }
        if (two == "$\047") { q = "$"; i++; continue }
        if (c == "\047") { q = c; continue }
        if (c == "#" && was ~ /[ \t\n;&|(]/) { while (i < n && substr(s, i + 1, 1) != "\n") i++; prev = was; continue }
        if (two == "<<" && substr(s, i + 2, 1) != "<") {
          t = substr(s, i + 2, 200)
          if (match(t, /^-?[ \t]*[^ \t\n;&|<>()]+/)) { t = substr(t, 1, RLENGTH); i += 1 + RLENGTH; docs++; dash[docs] = (t ~ /^-/); sub(/^-?[ \t]*/, "", t); gsub(/[\047"\\]/, "", t); word[docs] = t; prev = "x"; continue }
        }
        if (two == "<<") { put("<<"); i++; continue }
        if (c == "(") { open(")"); continue }
        if (c == ")") { if (d && by[d] == c) shut(); else emit(); continue }
        if (c == "\n") { emit(); if (docs) i = body(i + 1) - 1; continue }
        if (c == ";" || (c == "&" && was !~ /[<>]/ && substr(s, i + 1, 1) != ">") || (c == "|" && was != ">")) { emit(); continue }
        if (c ~ /[ \t]/) { if (was !~ /[ \t]/) put(" "); continue }
        put(c)
      }
      while (d) { emit(); d-- }
      emit()
    }'
}

command="$(_field tool_input.command)"; path="$(_field tool_input.file_path)"
commands="$([ -z "$command" ] || printf '%s\n' "$command" | _commands)"
rules="$(kit_json_get 'permissions.deny.[]' 2>/dev/null < "$root/$profile")" || rules=""
case "$rules" in *"Bash("*) ;; *)
  # With no list each call is refused but the one the refusal names, or the session could not even say so.
  case "$commands" in *$'\n'*) ;; ./scripts/ask.sh*) exit 0 ;; esac
  _refuse "the deny list of $profile could not be read, so no call can be judged" ;;
esac

[ -z "$(_field tool_input.bypass)" ] || _refuse "the call asks to leave the sandbox"
if [ -n "$path" ]; then   # both names as the project gives them; a path outside the project stays whole
  case "$path" in /*) rest="$path/" ;; *) cwd="$(_field cwd)"; rest="${cwd:-$root}/$path/" ;; esac
  named=""
  while [ -n "$rest" ]; do
    one="${rest%%/*}"; rest="${rest#*/}"
    case "$one" in ""|.) ;; ..) named="${named%/*}" ;; *) named="$named/$one" ;; esac
  done
  # A folder the edit would make is not there yet, so resolve from the nearest one that is.
  up="${named%/*}"; rest="${named##*/}"
  while [ -n "$up" ] && [ ! -d "$up" ]; do rest="${up##*/}/$rest"; up="${up%/*}"; done
  real="$named"; dir="$(cd "${up:-/}" 2>/dev/null && pwd -P)" && real="${dir%/}/$rest"
  real="${real#"$root"/}"
  # A project reached through a link is still this one.
  up="${named%/*}"; while [ -n "$up" ] && ! [ "$up" -ef "$root" ]; do up="${up%/*}"; done
  [ -z "$up" ] || named="${named#"$up"/}"
fi
while IFS= read -r rule; do
  text="${rule#*(}"; text="${text%)}"
  case "$rule" in
    "Bash("*)
      text="${text//[\"\']/}"
      while IFS= read -r one; do
        [ -n "$one" ] || continue
        case "$text" in *[!*]:\*|*[!*:]:\*) [[ "$one" == "${text%:\*}" || "$one" == "${text%:\*}"[[:space:]]* ]] ;; *) [[ "$one" == $text ]] ;; esac || continue
        why=""; case "$one" in "git commit"*) why=" (a rule reads the message too: where only the message names the flag, say it in other words)" ;; esac
        _refuse "\`$one\` matches the rule $rule of $profile$why"
      done <<< "$commands" ;;
    "Edit("*) [ -n "$path" ] || continue
      # A path with a folder in it, or that opens with ./, is the project's root's; `**/` and a bare name are any folder's.
      for file in "$named" "$real"; do
        case "$text" in "**/"*) [[ "/$file" == */${text#"**/"} ]] ;; */*) [[ "$file" == ${text#./} ]] ;; *) [[ "/$file" == */$text ]] ;; esac && _refuse "$path is a file the rule $rule of $profile keeps from edits"
      done ;;
  esac
done <<< "$rules"
exit 0
