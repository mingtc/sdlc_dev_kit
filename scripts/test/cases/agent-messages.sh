# KIT-CLASS: KIT — self-test cases: other agents' hook messages, through scripts/hooks/agent-message.sh into the kit's own hooks. See process/contracts/role-gate.md § 6.
#
# THE STORED MESSAGES are scripts/test/fixtures/agents/*.message, one to a file: header lines that begin with `# ` (agent, version, date, event, facts), then the message on one line. The loops below run every file there,
# so a new version of an agent adds files and no code; a new agent, its row in agent-message.sh besides.
#   facts     what the reader must find: session, leg (`main`, or the sub-agent's id), call, tool, source, and for an edit the file, from the project's folder
#   a pair    a tool's message before the call and the one after it are two files, <name>-pretooluse-<what> and <name>-posttooluse-<what>
#   typed-…   TYPED from what the agent publishes: it shows how the reader takes that form, not what the agent sends. Any other name was RECORDED from the agent.
#   to add    put invented ids and paths in first: ids like 00000001-0000-4000-8000-000000000001, the home folder /Users/someone, the project /private/tmp/tool-library/project, which is replaced by the sandbox's here.

AM_STORE="$REAL_REPO_ROOT/scripts/test/fixtures/agents"
# The two routes of lib/hook-json.sh. Where there is no jq a round "with jq" takes the awk route too, so it is left out, and the label says so.
_am_ways() {   # AM_WAYS, the rounds a loop runs; AM_HOW, the label's words for them
  AM_WAYS="jq awk"; AM_HOW="with jq and without"; ! command -v jq >/dev/null 2>&1 || return 0
  AM_WAYS=awk; AM_HOW="without jq (NOT RUN with jq: none on this machine)"; echo "  NOT RUN: no jq on this machine — the rounds that read with it did not execute"
}
_am_head() { sed -n "s/^# $2: //p" "$AM_STORE/$1.message"; }   # <name> <key>
_am_stored() { sed -e '/^# /d' -e "s|/private/tmp/tool-library/project|$SB_WORK|g" "$AM_STORE/$1.message"; }   # <name> — the message, with the sandbox as its project
_am_recorded() { _am_stored "antigravity-1.6.3-$1"; }
_am_names() {   # <event> — the stored messages of that event
  local f; for f in "$AM_STORE"/*.message; do [ ! -f "$f" ] || { f="${f##*/}"; f="${f%.message}"; [ "$(_am_head "$f" event)" != "$1" ] || printf '%s\n' "$f"; }; done
}
_am_fact() { local w; for w in $1; do case "$w" in "$2="*) printf '%s' "${w#*=}" ;; esac; done; }   # <facts> <key>
_am_unread_facts() {   # <agent> <facts> <message> — a line for each fact the paths of the agent's row in agent-message.sh do not find in it
  local row name call session leg cwd tool edit source rest k p v w got
  row="$(awk -v a="$1" '/^KIT_AGENT_MESSAGES=/ { on = 1; sub(/^[^\047]*\047/, "") } on { last = /\047$/; sub(/\047$/, ""); if ($1 == a) print; if (last) exit }' "$SB_WORK/scripts/hooks/agent-message.sh")"
  [ -n "$row" ] || { printf 'agent-message.sh has no row for %s\n' "$1"; return 0; }
  read -r name session leg call cwd tool edit source rest <<< "$row"
  for w in $2 "cwd=$SB_WORK"; do
    k="${w%%=*}"; w="${w#*=}"; p="${!k}"; got=""; rest="${p#patch:},"
    while [ -n "$rest" ] && [ -z "$got" ]; do got="$(printf '%s' "$3" | kit_json_get "${rest%%,*}")"; rest="${rest#*,}"; done
    v="$got"
    case "$k:$p" in
      leg:*) [ -n "$v" ] && [ "$v" != "$(_am_fact "$2" session)" ] || v=main ;;
      edit:patch:*) case "$v"$'\n' in *" File: $w"$'\n'*) v="$w" ;; esac ;;
      edit:*) v="${v#"$SB_WORK/"}" ;;
    esac
    [ "$v" = "$w" ] || printf '%s: the %s is not at %s: [%s], want [%s]\n' "$1" "$k" "${p#patch:}" "$(printf '%s' "$v" | tr '\n' ' ' | cut -c1-80)" "$w"
  done
}
_am_store_faults() {   # <folder> — a line for each stored message that holds a real home folder or id, lacks a header line, or has no other half
  local f b k facts
  for f in "$1"/*.message; do
    [ -f "$f" ] || { printf 'no message is stored in %s\n' "$1"; return 0; }
    b="${f##*/}"; b="${b%.message}"
    k="$( { LC_ALL=C grep -oE '/(Users|home)/[^/"\\[:space:]]+|/root[/"]|[Uu]sers\\+[^\\"]+' "$f" | grep -vxF /Users/someone; } | sort -u | tr '\n' ' ')"
    [ -z "$k" ] || printf '%s: a home folder: %s\n' "$b" "$k"
    k="$( { LC_ALL=C grep -oiE '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}' "$f" | grep -vxE '[0-9]{8}-0000-4000-8000-[0-9]{12}'; } | sort -u | tr '\n' ' ')"
    [ -z "$k" ] || printf '%s: an id that is not an invented one: %s\n' "$b" "$k"
    for k in agent version date event facts; do grep -E "^# $k: ." "$f" >/dev/null || printf '%s: no "# %s:" line\n' "$b" "$k"; done
    [ "$(grep -cv '^# ' "$f")" = 1 ] || printf '%s: the message is not on one line of its own\n' "$b"
    facts="$(sed -n 's/^# facts: //p' "$f")"; k="session leg"
    case "$b" in *-pretooluse-*|*-posttooluse-*) k="$k call tool" ;; esac
    case "$b" in *-edit|*-edit-in-*) k="$k edit" ;; esac
    for k in $k; do [ -n "$(_am_fact "$facts" "$k")" ] || printf '%s: its facts do not name the %s\n' "$b" "$k"; done
    case "$b" in *-pretooluse-*) k="${b/-pretooluse-/-posttooluse-}" ;; *) k="${b/-posttooluse-/-pretooluse-}" ;; esac
    [ -f "$1/$k.message" ] || printf '%s: no %s beside it\n' "$b" "$k"
    case "$b:$(sed -n 's/^# version: //p' "$f")" in typed-*:none*) ;; typed-*|*:none*) printf '%s: a typed message has the version none and a name that begins with typed-, a recorded one neither\n' "$b" ;; esac
  done
}
_am_typed_codex() {   # <PreToolUse|PostToolUse> <tool_name> <call id> <the command or patch, as a JSON string body> [<agent_id>]
  printf '{"session_id":"codex-s1","transcript_path":null,"cwd":"%s","hook_event_name":"%s","model":"m","permission_mode":"default","turn_id":"t1","tool_name":"%s","tool_use_id":"%s","tool_input":{"command":"%s"}%s}\n' \
    "$SB_WORK" "$1" "$2" "$3" "$4" "${5:+,\"agent_id\":\"$5\"}"
}
_am() {   # <agent> <hook> [arg] — the message on stdin through the reader; AM_OUT, AM_ERR, AM_RC
  local e="$SB_TMP/am.err"
  AM_RC=0; AM_OUT="$(env -u CLAUDE_PROJECT_DIR ${AM_ENV:+"$AM_ENV"} "$SB_WORK/scripts/hooks/agent-message.sh" "$@" 2>"$e")" || AM_RC=$?
  AM_ERR="$(cat "$e")"
}
_am_refused() {   # <row> <agent> — in that agent's own form, with the hat gate's words
  case "$2" in
    antigravity)
      [ "$AM_RC" -eq 0 ] && [ "$(printf '%s' "$AM_OUT" | kit_json_get decision)" = deny ] || cf "($1) not refused as Antigravity reads a refusal: status $AM_RC, [$(printf '%s' "$AM_OUT" | cut -c1-200)]"
      case "$(printf '%s' "$AM_OUT" | kit_json_get reason)" in *"Role-declaration gate"*"Next:"*) : ;; *) cf "($1) the refusal's reason is not the hat gate's: [$(printf '%s' "$AM_OUT" | cut -c1-200)]" ;; esac ;;
    *) [ "$AM_RC" -eq 2 ] || cf "($1) not refused: status $AM_RC, want 2"
       case "$AM_ERR" in *"Role-declaration gate"*) : ;; *) cf "($1) stderr does not hold the hat gate's words: [$(printf '%s' "$AM_ERR" | cut -c1-200)]" ;; esac ;;
  esac
}
_am_allowed() {   # <row> <agent> [unread] — nothing said, or with `unread` one line on stderr and the mark
  local want=""; [ "$2" != antigravity ] || want='{}'
  [ "$AM_RC" -eq 0 ] && [ "$AM_OUT" = "$want" ] || cf "($1) not allowed: status $AM_RC, [$(printf '%s' "$AM_OUT" | cut -c1-200)]"
  if [ -z "${3:-}" ]; then [ -z "$AM_ERR" ] || cf "($1) it was read, and stderr says: $(printf '%s' "$AM_ERR" | cut -c1-200)"; return 0; fi
  case "$AM_ERR" in *$'\n'*|"") cf "($1) an unread message must say so in one line: [$(printf '%s' "$AM_ERR" | cut -c1-200)]" ;; *"was not read"*) : ;; *) cf "($1) stderr does not say the message was not read: [$AM_ERR]" ;; esac
  grep -F 'was not read' "$SB_WORK/.git/kit-agent-unread/$2-require-role.sh" >/dev/null 2>&1 || cf "($1) an unread message left no mark"
  rm -rf "$SB_WORK/.git/kit-agent-unread"
}
_am_read() {   # <row> <document> <want: value:status> — the reader alone, by the route AM_ENV names
  local got; got="$(export ${AM_ENV:-AM_NONE=}; printf '%s' "$2" | kit_json_get a; echo ":$?")"; got="${got/$'\n':/:}"
  [ "$got" = "$3" ] || cf "($1) the reader gives [$got], want [$3]"
}
_am_setup() { make_sandbox; . "$SB_WORK/scripts/lib/hook-json.sh"; AM_HAT="$SB_WORK/$(_sandbox_hat_file)"; mkdir -p "$(dirname "$AM_HAT")"; rm -f "$AM_HAT"; }

# =============================================================================
# CASE — AN EDIT WITH NO HAT IS REFUSED UNDER CODEX AND ANTIGRAVITY, IN EACH ONE'S OWN FORM.
# The hat gate reads Claude's `tool_input.file_path`. Codex names its files inside a patch and Antigravity under `toolCall.args`, so the gate found no path and allowed every edit, in silence.
# Each row runs twice, with jq and with the awk route:
#   (a) each stored edit with no hat: refused, and the refusal names the file; a sub-agent is told that a leg declares no hat; (b) with a hat: allowed; (c) an edit of the hat file itself: allowed;
#   (d) a Codex patch of two files, the second inside the repository: refused; (e) one that moves a file in: refused; (e2) a header indented after an added file, which Codex trims and takes; (e3) wholly outside: allowed;
#       (e4) the same words indented beneath an Update File, where they are the file's own text: allowed; (e5) the hat file named on a line that ends in a carriage return: allowed;
#   (f) a path with a space, an escaped quote and a letter outside ASCII: refused, and the refusal names it;
#   (g) a file whose TEXT holds `"file_path": "/elsewhere"` or `"Path"`: judged by the file it changes, also in Claude's own message; (g2) an object of the message with a key of that name, at another depth: the same;
#   (h) a message cut off, inside a string or between two values, one that names no file, an agent the table lacks: allowed, one line on stderr, a mark under the git directory;
#   (j) a notebook edit: refused by its own key; (k) a file name with a character of two halves (an emoji): refused, and the refusal names it;
#   (l) the reader itself: a value that stood whole before the message was cut off, inside a string or after one, is printed with status 2; half an emoji, a raw control character and a raw line break are read; \b and \f are kept;
#   (i) CLAUDE_PROJECT_DIR of another project, inherited from the session that started this agent: not read.
# =============================================================================
case_an_edit_with_no_hat_is_refused_under_codex_and_antigravity_in_their_own_form() {
  cf_reset
  local r p w e n=0
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-message.sh" ] || { cf "scripts/hooks/agent-message.sh is not in the shipped tree or not executable"; finish "an edit with no hat is refused under Codex and Antigravity, in each one's own form"; return; }
  _am_setup; _am_ways; w="$SB_WORK"
  for r in $AM_WAYS; do
    AM_ENV=""; [ "$r" = jq ] || AM_ENV="KIT_JSON_NO_JQ=1"
    rm -f "$AM_HAT"
    while IFS= read -r p; do
      e="$(_am_fact "$(_am_head "$p" facts)" edit)"; [ -n "$e" ] || continue
      n=$((n + 1)); _am "$(_am_head "$p" agent)" require-role.sh <<< "$(_am_stored "$p")"; _am_refused "$p/$r" "$(_am_head "$p" agent)"
      case "$AM_OUT$AM_ERR" in *"$e"*) : ;; *) cf "($p/$r) the refusal does not name $e" ;; esac
      case "$(_am_fact "$(_am_head "$p" facts)" leg):$AM_OUT$AM_ERR" in main:*|*"you are a dispatched leg"*) : ;; *) cf "($p/$r) a sub-agent is told to write the hat file" ;; esac
    done <<< "$(_am_names PreToolUse)"
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | sed 's|"Path":|"TargetFile":|')"; _am_refused "a-target/$r" antigravity
    p="*** Begin Patch\\n*** Add File: $SB_TMP/out.txt\\n+x\\n"
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c2 "$p*** Update File: README.md\\n@@\\n-a\\n+b\\n*** End Patch")"; _am_refused "d/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c3 "*** Begin Patch\\n*** Update File: $SB_TMP/out.txt\\n*** Move to: in.txt\\n*** End Patch")"; _am_refused "e/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c4 "$p  *** Delete File: README.md\\r\\n*** End Patch")"; _am_refused "e2/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c5 "$p*** End Patch")"; _am_allowed "e3/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c5b "*** Begin Patch\\n*** Update File: $SB_TMP/out.txt\\n@@\\n *** Add File: README.md\\n-a\\n+b\\n*** End Patch")"; _am_allowed "e4/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c5c "*** Begin Patch\\n*** Add File: $(_sandbox_hat_file)\\r\\n+Dev X\\n*** End Patch")"; _am_allowed "e5/$r" codex
    _am claude require-role.sh <<< "{\"session_id\":\"s\",\"cwd\":\"$w\",\"tool_name\":\"NotebookEdit\",\"tool_input\":{\"notebook_path\":\"$w/n.ipynb\"}}"; _am_refused "j-message/$r" claude
    AM_RC=0; AM_ERR="$(printf '{"tool_name":"NotebookEdit","tool_input":{"new_source":"x","notebook_path":"%s/n.ipynb"}}' "$w" | env -u CLAUDE_PROJECT_DIR ${AM_ENV:+"$AM_ENV"} "$w/scripts/hooks/require-role.sh" 2>&1)" || AM_RC=$?
    _am_refused "j/$r" claude
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c5d '*** Begin Patch\n*** Add File: notes/\ud83d\ude00.txt\n+x\n*** End Patch')"; _am_refused "k/$r" codex
    case "$AM_ERR" in *'notes/😀.txt'*) : ;; *) cf "(k/$r) the refusal does not name the file: $(printf '%s' "$AM_ERR" | grep Target)" ;; esac
    _am_read "l-cut/$r" '{"a":"x","b":"cut' "x:2"; _am_read "l-cut2/$r" '{"a":"x"' "x:2"; _am_read "l-half/$r" '{"b":"\ud83d","a":"x"}' "x:0"
    _am_read "l-raw/$r" $'{"b":"\001 \n","a":"x"}' "x:0"; _am_read "l-bf/$r" '{"a":"1\b2\f3"}' $'1\b2\f3:0'
    e='notes/a b \"q\" \u00e9.txt'
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c6 "*** Begin Patch\\n*** Add File: $e\\n+x\\n*** End Patch")"; _am_refused "f-codex/$r" codex
    case "$AM_ERR" in *'notes/a b "q" é.txt'*) : ;; *) cf "(f-codex/$r) the refusal does not name the file: $(printf '%s' "$AM_ERR" | grep Target)" ;; esac
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | awk -v e="$(printf '%s' "$e" | sed 's/\\/\\\\/g')" '{ i = index($0, "notes/one.txt\"},"); print substr($0, 1, i - 1) e substr($0, i + 13) }')"; _am_refused "f-antigravity/$r" antigravity
    case "$(printf '%s' "$AM_OUT" | kit_json_get reason)" in *'notes/a b "q" é.txt'*) : ;; *) cf "(f-antigravity/$r) the refusal does not name the file: $(printf '%s' "$AM_OUT" | cut -c1-300)" ;; esac
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | sed 's|"Content":"one"|"Content":"{\\"Path\\":\\"/elsewhere/x\\"}"|')"; _am_refused "g-antigravity/$r" antigravity
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | sed 's|"Content":"one"|"Content":"one","Meta":{"Path":"/elsewhere/x"}|; s|"toolCall":|"Path":"/elsewhere/y","toolCall":|')"; _am_refused "g2/$r" antigravity
    AM_RC=0; AM_ERR="$(printf '{"tool_input":{"content":"\\"file_path\\": \\"/elsewhere/x\\"","file_path":"%s/x.txt"}}' "$w" | env -u CLAUDE_PROJECT_DIR ${AM_ENV:+"$AM_ENV"} "$w/scripts/hooks/require-role.sh" 2>&1)" || AM_RC=$?
    _am_refused "g-claude/$r" claude
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | cut -c1-900)"; _am_allowed "h-cut/$r" antigravity unread
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | sed 's/}$//')"; _am_allowed "h-cut2/$r" antigravity unread
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c7 'no patch')"; _am_allowed "h-nofile/$r" codex unread
    _am someagent require-role.sh <<< '{}'; _am_allowed "h-agent/$r" someagent unread
    mkdir -p "$SB_TMP/other/scripts/lib"; cp "$w/scripts/lib/hat-file.sh" "$SB_TMP/other/scripts/lib/"
    AM_ERR="$(_am_typed_codex PreToolUse apply_patch c8 '*** Begin Patch\n*** Add File: one.txt\n+x\n*** End Patch' | env CLAUDE_PROJECT_DIR="$SB_TMP/other" ${AM_ENV:+"$AM_ENV"} "$w/scripts/hooks/agent-message.sh" codex require-role.sh 2>&1)"; AM_RC=$?
    _am_refused "i/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c9 "*** Begin Patch\\n*** Add File: $(_sandbox_hat_file)\\n+Dev X\\n*** End Patch")"; _am_allowed "c-codex/$r" codex
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit | sed "s|notes/one.txt\"},|$(_sandbox_hat_file)\"},|")"; _am_allowed "c-antigravity/$r" antigravity
    printf 'Dev X\n' > "$AM_HAT"
    _am antigravity require-role.sh <<< "$(_am_recorded pretooluse-edit)"; _am_allowed "b-antigravity/$r" antigravity
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c1 '*** Begin Patch\n*** Add File: notes/one.txt\n+one\n*** End Patch')"; _am_allowed "b-codex/$r" codex
  done
  AM_ENV=""
  [ "$n" -gt 0 ] || cf "(a) no stored message of an edit was run"
  finish "an edit with no hat is refused under Codex (typed messages) and Antigravity (recorded ones), in each one's own form, $AM_HOW: every file a patch names is judged, a key inside a file's text is not a path, and a message that cannot be read is allowed with one line and a mark"
  teardown
}

# =============================================================================
# CASE — A COMMIT UNDER CODEX AND ANTIGRAVITY IS RECORDED TO ITS SESSION AND ITS SUB-AGENT, AND A SUB-AGENT'S START CLEARS NO HAT.
#   (a) a commit inside each stored call, with jq and without: `main` and the session's id, or the sub-agent's own id in that session; for Antigravity the session is the ROOT conversation;
#   (g) Codex started from a Claude session's shell, so that its commits carry Claude's variable, with its own beside it (g2) or alone: each commit is recorded to the Codex session that made it, and (g3) another Codex session's, seen
#       appear in this one's call, is not; (g4) as (g2), where the hook can read its own process and the commit's record holds none; (h) two such Codex sessions, code and verdict: lands; (h2) one: refused qa-verdict-same-agent;
#   (n) code by Claude, and the verdict by a Codex session with no process in its record, made while a call of that Claude runs: Claude does not claim it, and it lands, with Codex's hooks on, (n2) off, and (n3) where Claude's own
#       process cannot be told either;
#   (m) the messages the reader once lost, each on a commit: half an emoji, a raw control character or line break in the command's output, and a message cut off after both ids: recorded;
#   (e) each stored session start clears the hat and reports it, Antigravity's in JSON; (f) a sub-agent's start keeps the seat's hat and says nothing.
# =============================================================================
_am_codex_call() {   # <session> <call id> <variables> <command…> — the command inside one call of that Codex session, whose shell carries <variables>; no ps answers for the commit, nor for the hooks unless AM_PS names one (`_ba_env <pid>`)
  local s="$1" id="$2" vars="$3" m; shift 3
  m="$(_am_typed_codex PreToolUse Bash "$id" 'git commit -m x')"; printf '%s' "${m/codex-s1/$s}" | $AM_PS "$SB_WORK/scripts/hooks/agent-message.sh" codex agent-record.sh pre
  ( cd "$SB_WORK" && export $vars KIT_AGENT_PS=/nonexistent && "$@" ) >/dev/null 2>&1
  m="$(_am_typed_codex PostToolUse Bash "$id" 'git commit -m x')"; printf '%s' "${m/codex-s1/$s}" | $AM_PS "$SB_WORK/scripts/hooks/agent-message.sh" codex agent-record.sh post
}
_am_claim() { git -C "$SB_WORK" cat-file blob "refs/kit-agent/$(git -C "$SB_WORK" rev-parse HEAD)" 2>/dev/null; }
case_a_commit_under_codex_and_antigravity_is_recorded_and_a_sub_agents_start_clears_no_hat() {
  cf_reset
  local AM_PS="" r n=0 row agent pre post want got
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-message.sh" ] || { cf "scripts/hooks/agent-message.sh is not in the shipped tree or not executable"; finish "a commit under Codex and Antigravity is recorded to its session and its sub-agent"; return; }
  _am_setup; _am_ways; publish_sandbox; rm -f "$AM_HAT"
  for r in $AM_WAYS; do
    AM_ENV=""; [ "$r" = jq ] || AM_ENV="KIT_JSON_NO_JQ=1"
    while IFS= read -r pre; do
      n=$((n + 1)); agent="$(_am_head "$pre" agent)"; post="${pre/-pretooluse-/-posttooluse-}"
      _am "$agent" agent-record.sh pre <<< "$(_am_stored "$pre")"; _am_allowed "$pre/$r" "$agent"
      got="$( cd "$SB_WORK" && _ar_commit "am-$n.txt" "[Dev] am $n" 2>&1 )" || _control_did_not_run "commit in the call of $pre/$r: $(printf '%s' "$got" | tail -3 | tr '\n' '|')"
      _am "$agent" agent-record.sh post <<< "$(_am_stored "$post")"; _am_allowed "$post/$r" "$agent"
      want="agent=$(_am_fact "$(_am_head "$pre" facts)" leg) session=$(_am_fact "$(_am_head "$pre" facts)" session)"
      [ "$(_am_claim)" = "$want" ] || cf "($pre/$r) the commit is recorded [$(_am_claim)], want [$want]"
    done <<< "$(_am_names PreToolUse)"
    while IFS= read -r row; do
      n=$((n + 1)); agent="$(_am_head "$row" agent)"; printf 'Dev X\n' > "$AM_HAT"
      _am "$agent" session-start.sh <<< "$(_am_stored "$row")"
      if [ "$(_am_fact "$(_am_head "$row" facts)" leg)" != main ]; then
        _am_allowed "$row/$r" "$agent"; [ -s "$AM_HAT" ] || cf "($row/$r) a sub-agent's start cleared the hat of the session that started it"; continue
      fi
      [ ! -e "$AM_HAT" ] || cf "($row/$r) a session's start kept the last one's hat"
      case "$agent:$AM_RC:$AM_OUT" in antigravity:'0:{"injectSteps":[{"systemMessage":{"systemMessage":"'*"cleared the hat"*'"}}]}') : ;; antigravity:*) false ;; *:0:*"cleared the hat"*) : ;; *) false ;; esac \
        || cf "($row/$r) the start's report is not in the form $agent reads: status $AM_RC [$(printf '%s' "$AM_OUT" | cut -c1-200)]"
      [ "$agent" != antigravity ] || printf '%s' "$AM_OUT" | kit_json_get x >/dev/null || cf "($row/$r) the answer is not whole JSON"
    done <<< "$(_am_names SessionStart)"
  done
  [ "$n" -gt 0 ] || cf "(a) no stored message was run"
  AM_ENV=""
  _am_codex_call codex-s1 g1 "CLAUDE_CODE_SESSION_ID=outer CODEX_SESSION_ID=codex-s1 CODEX_THREAD_ID=codex-s1" _ar_commit g1.txt "[Dev] g1"
  [ "$(_am_claim)" = "agent=main session=codex-s1" ] || cf "(g) a commit of Codex in Claude's shell is recorded [$(_am_claim)], want Codex's session"
  _am_codex_call codex-s1 g2 "CLAUDE_CODE_SESSION_ID=outer" _ar_commit g2.txt "[Dev] g2"
  [ "$(_am_claim)" = "agent=main session=codex-s1" ] || cf "(g2) a commit of Codex, only Claude's variable in its shell, is recorded [$(_am_claim)], want Codex's session"
  _ba_setup; AM_PS="_ba_env 9900122"
  _am_codex_call codex-s1 g4 "CLAUDE_CODE_SESSION_ID=outer" _ar_commit g4.txt "[Dev] g4"; AM_PS=""
  [ "$(_am_claim)" = "agent=main session=codex-s1" ] || cf "(g4) as (g2), the hook's own process read: recorded [$(_am_claim)], want Codex's session"
  _am_codex_call codex-s1 g3 "CLAUDE_CODE_SESSION_ID=outer CODEX_SESSION_ID=codex-s2" _ar_commit g3.txt "[Dev] g3"
  [ -z "$(_am_claim)" ] || cf "(g3) a commit whose record names another Codex session is claimed [$(_am_claim)]"
  n=0
  for got in 'x\ud83d' $'x\001' $'x\ny' cut; do for r in $AM_WAYS; do
    n=$((n + 1)); pre="{\"session_id\":\"s-m\",\"cwd\":\"$SB_WORK\",\"tool_use_id\":\"m$n\",\"tool_name\":\"Bash\",\"tool_response\":{\"stdout\":\"$got"
    post="$pre\"}}"; [ "$got" != cut ] || post="$pre"
    ( cd "$SB_WORK" && [ "$r" = jq ] || export KIT_JSON_NO_JQ=1; printf '%s' "$pre\"}}" | scripts/hooks/agent-record.sh pre; _ar_commit "m$n.txt" "[Dev] m$n"; printf '%s' "$post" | scripts/hooks/agent-record.sh post ) >/dev/null 2>&1
    [ "$(_am_claim)" = "agent=main session=s-m" ] || cf "(m/$r) a commit whose message holds [$(printf '%s' "$got" | tr -d '\n\001')] is recorded [$(_am_claim)], want its session"
  done; done
  teardown
  for row in h:codex-s2:0 h2:codex-s1:1; do
    want="${row##*:}"; got="${row%:*}"; got="${got#*:}"; row="${row%%:*}"; n=$((n + 1))
    _ag_setup "$SB_PREFIX-93$n"
    _am_codex_call codex-s1 "$row-a" "CLAUDE_CODE_SESSION_ID=outer" seed_branch "$AG_ID" agentcheck agentcheck.txt
    _am_codex_call "$got" "$row-b" "CLAUDE_CODE_SESSION_ID=outer" _ag_qa
    sandbox_hat_declare; printf 'QA %s\n' "$AG_ID" > "$SB_WORK/$(_sandbox_hat_file)"
    _ag_land
    [ "$AG_RC" -eq "$want" ] || cf "($row) two calls, code by codex-s1 and verdict by $got: finish-pr exited $AG_RC, want $want: $(printf '%s' "$AG_OUT" | tail -4 | tr '\n' '|' | cut -c1-400)"
    [ "$want" = 0 ] || case "$AG_OUT" in *qa-verdict-same-agent*|*"same agent, in the same session"*) : ;; *) cf "($row) not refused as the same agent" ;; esac
    teardown
  done
  for row in n:9900102:on n2:9900102:off n3:nops:on; do
    got="${row#*:}"; got="${got%:*}"; want="${row##*:}"; row="${row%%:*}"; n=$((n + 1))
    _ag_setup "$SB_PREFIX-93$n"
    _ba_hook pre main sess-A "$row-a" "$got"
    ( cd "$SB_WORK" && export CLAUDE_CODE_SESSION_ID=sess-A KIT_AGENT_PS=/nonexistent && seed_branch "$AG_ID" agentcheck agentcheck.txt ) >/dev/null 2>&1
    _ba_hook post main sess-A "$row-a" "$got"; _ba_hook pre main sess-A "$row-b" "$got"
    if [ "$want" = on ]; then _am_codex_call codex-s2 "$row-c" "CODEX_SESSION_ID=codex-s2" _ag_qa
    else ( cd "$SB_WORK" && export CODEX_SESSION_ID=codex-s2 KIT_AGENT_PS=/nonexistent && _ag_qa ) >/dev/null 2>&1; fi
    _ba_hook post main sess-A "$row-b" "$got"
    case "$(_am_claim)" in *session=sess-A*) cf "($row) Claude claims a commit whose record names a Codex session: [$(_am_claim | tr '\n' ';')]" ;; esac
    sandbox_hat_declare; printf 'QA %s\n' "$AG_ID" > "$SB_WORK/$(_sandbox_hat_file)"
    _ag_land
    [ "$AG_RC" -eq 0 ] || cf "($row) code by Claude, verdict by Codex: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -4 | tr '\n' '|' | cut -c1-400)"
    teardown
  done
  finish "a commit under Codex (typed messages) and Antigravity (recorded ones) is recorded to its session and its sub-agent, $AM_HOW; Antigravity's session start answers in JSON, and its sub-agent's start clears no hat"
}

# =============================================================================
# CASE — AN UNATTENDED SESSION OF CODEX OR ANTIGRAVITY IS HELD TO THE PROFILE'S DENY LIST, AND AN ATTENDED ONE IS NOT.
#   (a) each `Bash(…)` and `Edit(…)` rule of the shipped deny list, taken from the file and made into a call: refused, in each agent's own form; (b) each command of the allow list, made the same way: allowed;
#   (c) a denied command behind another (`&&`, `;`, a new line): refused; a denied text inside a file an edit writes: allowed; (d) without KIT_UNATTENDED=1: nothing is refused; (e) `BypassSandbox: true`: refused, and
#   the same words inside a command's text: allowed; (c2) quotes, continued lines, here-documents, assignments, wrappers and `$( )` are read as a shell reads them;
#   (c3) the files that wire an agent, in the project, in a worktree of it and in a tree beside it, and their folders; (c4) an edit is judged by its path as written, `.` and `..` taken out, and by the file it leads to;
#   beside each, a sound edit or command that passes;
#   (f) the project's own copy of the profile is the one read, (f2) in any layout of the same JSON; (g) a profile with no list that can be read: every call but the refusal's own ask.sh is refused, and `--unattended` too;
#   (g2) a broken shipped example, with no copy: its printed route is `git checkout`, which a project's own copy is never given;
#   (h) Codex's stop on a question (typed): blocked once, in the form it reads, and only unattended; a stop on a statement: allowed; Antigravity's (recorded shape): allowed, with a line that says it holds no reply;
#   (i) `agent-setup.sh --unattended`: the launch line of each agent, alone on its line, nothing written, and with no KIT_SESSION_ID in it, which would name an agent's sub-agents as one; Claude's passes the project's own copy of the profile where there is one.
# =============================================================================
_ur_js() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }'; }
_ur_call() {   # <agent> <command>
  local m; m="$(_ur_js "$2")"
  case "$1" in codex) _typed="$(_am_typed_codex PreToolUse Bash u1 "$m")" ;; *) _typed="{\"conversationId\":\"c\",\"cwd\":\"$SB_WORK\",\"rootConversationId\":\"c\",\"toolCall\":{\"args\":{\"CommandLine\":\"$m\"${3:-}},\"id\":\"u1\",\"name\":\"run_command\"}}" ;; esac
  _am "$1" unattended-rules.sh command <<< "$_typed"
}
_ur_edit() {   # <agent> <path>
  case "$1" in codex) _typed="$(_am_typed_codex PreToolUse apply_patch u2 "*** Begin Patch\\n*** Add File: $2\\n+git push --force\\n*** End Patch")" ;; *) _typed="{\"conversationId\":\"c\",\"cwd\":\"$SB_WORK\",\"rootConversationId\":\"c\",\"toolCall\":{\"args\":{\"Path\":\"$SB_WORK/$2\",\"Content\":\"git push --force\"},\"id\":\"u2\",\"name\":\"write_file\"}}" ;; esac
  _am "$1" unattended-rules.sh edit <<< "$_typed"
}
_ur_refused() {   # <row> <agent>
  local why="$AM_ERR"; [ "$2" = codex ] || why="$(printf '%s' "$AM_OUT" | kit_json_get reason)"
  case "$2:$AM_RC:$(printf '%s' "$AM_OUT" | kit_json_get decision 2>/dev/null)" in codex:2:|antigravity:0:deny) ;; *) cf "($1) not refused in $2's form: status $AM_RC, [$(printf '%s' "$AM_OUT$AM_ERR" | cut -c1-160)]" ;; esac
  case "$why" in *"nobody watching"*"Next: "*"./scripts/ask.sh"*) : ;; *) cf "($1) the refusal does not say what to do: [$(printf '%s' "$why" | cut -c1-160)]" ;; esac
}
_ur_passed() { local want=""; [ "$2" = codex ] || want='{}'; [ "$AM_RC" -eq 0 ] && [ "$AM_OUT" = "$want" ] && [ -z "$AM_ERR" ] || cf "($1) $2: not allowed: status $AM_RC, [$(printf '%s' "$AM_OUT$AM_ERR" | cut -c1-200)]"; }
_ur_rules() { awk -v k="\"$1\"" -v t="\"$2(" 'index($0, k ":") || index($0, k " :") { on = 1; next } on && /^[ \t]*\]/ { exit } on && index($0, t) { sub(/^[^(]*\(/, ""); sub(/\)",?[ \t]*$/, ""); print }' "$REAL_REPO_ROOT/.claude/settings.unattended.json.example"; }
case_an_unattended_session_of_another_agent_is_held_to_the_deny_list() {
  cf_reset
  local L="under KIT_UNATTENDED=1 the hooks refuse each command and edit the unattended profile denies, for Codex (typed) and Antigravity (recorded shape), allow what it allows, and hold a Codex reply that ends on a question once" a r x n=0 _typed out
  local AM_ENV="KIT_UNATTENDED=1"
  [ -x "$REAL_REPO_ROOT/scripts/hooks/unattended-rules.sh" ] || { cf "scripts/hooks/unattended-rules.sh is not in the shipped tree or not executable"; finish "$L"; return; }
  _am_setup; _am_ways; mkdir -p "$SB_WORK/.claude"; cp "$REAL_REPO_ROOT/.claude/settings.unattended.json.example" "$SB_WORK/.claude/"
  while IFS= read -r r; do   # one agent a rule, by turns: the matching is one program, the form is each agent's
    n=$((n + 1)); a=codex; [ $((n % 2)) -eq 0 ] || a=antigravity
    x="$r"; case "$x" in *:\*) case "$x" in *" :*"|*" :**") ;; *) x="${x%:\*} y" ;; esac ;; esac; x="${x//\*\*/y}"; x="${x//\*/y}"
    _ur_call "$a" "$x"; _ur_refused "a: $r as '$x'" "$a"
  done <<< "$(_ur_rules deny Bash)"
  [ "$n" -gt 10 ] || _fixture_die "only $n Bash rules were read from the deny list"
  n=0
  while IFS= read -r r; do
    n=$((n + 1)); a=codex; [ $((n % 2)) -eq 0 ] || a=antigravity; x="${r#./}"; x="${x//\*\*/y}"; x="${x//\*/y}"
    _ur_edit "$a" "$x"; _ur_refused "a: Edit($r) as '$x'" "$a"
  done <<< "$(_ur_rules deny Edit)"
  [ "$n" -gt 10 ] || _fixture_die "only $n Edit rules were read from the deny list"
  n=0
  while IFS= read -r r; do
    n=$((n + 1)); a=codex; [ $((n % 2)) -eq 0 ] || a=antigravity; x="${r%:\*}"; [ "$x" = "$r" ] || x="$x y"; x="${x//\*/y}"
    _ur_call "$a" "$x"; _ur_passed "b: $x" "$a"
  done <<< "$(_ur_rules allow Bash)"
  [ "$n" -gt 10 ] || _fixture_die "only $n Bash rules were read from the allow list"
  for a in codex antigravity; do
    for x in 'git status && git push --force' 'ls; git push -f origin x' $'git status\ngit push --force' '( git push --force )'; do _ur_call "$a" "$x"; _ur_refused "c: $x" "$a"; done
    _ur_edit "$a" notes/one.txt; _ur_passed "c: an edit that holds a denied text" "$a"
    _ur_edit "$a" web/.env; _ur_passed "c: a root-only rule and a file of that name in a folder" "$a"; _ur_edit "$a" web/scripts/config.sh; _ur_refused "c: a rule for any folder" "$a"
    AM_ENV=""; _ur_call "$a" 'git push --force'; _ur_passed "d" "$a"; _ur_edit "$a" scripts/config.sh; _ur_passed "d: edit" "$a"; AM_ENV="KIT_UNATTENDED=1"
  done
  # (c3) each file that wires an agent's hooks or holds what binds the run: an edit of it and a `git mv` of it. The set-up's own files are read from agent-form.sh, so a new agent's are asked for too.
  n=0
  for r in $( . "$REAL_REPO_ROOT/scripts/lib/agent-form.sh" && for a in $KIT_AFORM_KNOWN; do kit_aform_files "$a" | grep -vx "$KIT_AFORM_REL"; done ) .claude/settings.local.json .claude/settings.unattended.json .claude/settings.unattended.json.example; do
    n=$((n + 1)); for a in codex antigravity; do
      _ur_edit "$a" "$r"; _ur_refused "c3: edit $r" "$a"; _ur_call "$a" "git mv -f $r x"; _ur_refused "c3: git mv $r" "$a"; _ur_call "$a" "git mv -f x $r"; _ur_refused "c3: git mv onto $r" "$a"
      _ur_edit "$a" ".worktrees/b/$r"; _ur_refused "c3: a worktree's $r" "$a"; _ur_edit "$a" "../main/$r"; _ur_refused "c3: from a worktree, the main checkout's $r" "$a"
      _ur_edit "$a" "nosuch/../$r"; _ur_refused "c4: nosuch/../$r" "$a"
    done
  done
  [ "$n" -ge 7 ] || _fixture_die "only $n wiring files were asked for"
  # A file whose folder is not there yet, in a project reached through a link.
  [ ! -e "$SB_WORK/.codex" ] && ln -s "$SB_WORK" "$SB_TMP/link" || _fixture_die "${FUNCNAME[0]}: the folder is there, or no link could be made"
  for a in codex antigravity; do SB_WORK="$SB_TMP/link" _ur_edit "$a" .codex/hooks.json; _ur_refused "c3: a folder not there yet, through a link" "$a"; done
  for r in .claude .codex .agents; do for a in codex antigravity; do
    for x in "$r old" "$r/ old" "-f ./$r old"; do _ur_call "$a" "git mv $x"; _ur_refused "c3: git mv $x" "$a"; done
  done; done
  # The two libraries this hook itself loads.
  for r in scripts/lib/hook-json.sh scripts/lib/refuse.sh; do for a in codex antigravity; do
    _ur_edit "$a" "$r"; _ur_refused "c3: edit $r" "$a"; _ur_edit "$a" ".worktrees/b/$r"; _ur_refused "c3: a worktree's $r" "$a"; _ur_call "$a" "git mv -f x $r"; _ur_refused "c3: git mv onto $r" "$a"
  done; done
  # (c4) wiring folders that are links, one into the project and one out of it; then the same under a copy of the profile that lacks the `**/` rules, in a project that is itself reached through a link
  mkdir -p "$SB_WORK/dot/codex" "$SB_WORK/notes" "$SB_TMP/outside" && ln -s dot/codex "$SB_WORK/.codex" && ln -s "$SB_TMP/outside" "$SB_WORK/.agents" && ln -s notes "$SB_WORK/also" && ln -s ../.claude "$SB_WORK/dot/claude" \
    || _fixture_die "${FUNCNAME[0]}: the linked folders were not made"
  for a in codex antigravity; do
    _ur_edit "$a" .codex/hooks.json; _ur_refused "c4: .codex a link" "$a"; _ur_edit "$a" .agents/hooks.json; _ur_refused "c4: .agents a link out of the project" "$a"
    _ur_edit "$a" dot/claude/settings.json; _ur_refused "c4: a link that leads to a wiring folder" "$a"; _ur_edit "$a" nosuch/../.env; _ur_refused "c4: nosuch/../.env" "$a"
    for x in also/one.txt new/folder/one.txt ../outside/one.txt .codex/notes.md .worktrees/b/notes/one.txt nosuch/../notes/one.txt scripts/lib/mine.sh; do _ur_edit "$a" "$x"; _ur_passed "c4: an ordinary file, $x" "$a"; done
    for x in "git mv progress/todo/$SB_PREFIX-1.md progress/in_progress/$SB_PREFIX-1.md" 'git mv .claude/skills/a .claude/skills/b' 'git mv notes/one.txt .claude/ && git status' 'git mv scripts/lib/mine.sh scripts/lib/ours.sh'; do _ur_call "$a" "$x"; _ur_passed "c3: $x" "$a"; done
    _ur_call "$a" 'git mv -f notes/one.txt .env && git status'; _ur_refused "c3: a git mv onto .env with a command behind it" "$a"
  done
  grep -vF '"Edit(**/' "$SB_WORK/.claude/settings.unattended.json.example" > "$SB_WORK/.claude/settings.unattended.json"
  for a in codex antigravity; do SB_WORK="$SB_TMP/link" _ur_edit "$a" .codex/hooks.json; _ur_refused "c4: .codex a link, in a project reached through one, by a root-only rule" "$a"; done
  rm -f "$SB_WORK/.claude/settings.unattended.json"
  # (c2) the shell's own reading: marks inside quotes part nothing, and what stands before or around a command hides nothing
  # (the second mark of a here-document is written \074: the harness reads this file for openers, in strings too)
  n=0
  for x in 'git commit -m "Fix a; tidy b" --no-verify' "git commit -m 'a & b | c' --no-verify" $'git commit -m "one\n\ntwo; three" --no-verify' $'git push origin feature/x \\\n  --force' $'git commit -m "$(cat <\074\'EOF\'\nFix (a); don\'t\nEOF\n)" --no-verify' \
           'FOO=1 git push --force' 'FOO="a b" BAR=2 git push -f' 'if MSG_OK=1 git commit -m x; then :; fi' 'time git push --force' 'timeout -k 5 30s git push --force' 'x="$(git push --force)"' 'echo `git push --force`' \
           'if true; then git push --force; fi' 'git push $(echo origin) --force' 'git push 2>&1 --force' "git  push  '--force'" $'cat <\074EOF\ndon\'t\nEOF\ngit push --force' $'# don\'t\ngit push --force' $'echo $((1<\0742))\ngit push --force' \
           'git branch | xargs -I {} git push origin --delete {}' 'env -u X git push --force' 'timeout --signal KILL 30 git push --force' 'sudo -u me git push --force' 'export MSG_OK=1 && git commit -m x' 'git push -d origin x'; do
    n=$((n + 1)); a=codex; [ $((n % 2)) -eq 0 ] || a=antigravity; _ur_call "$a" "$x"; _ur_refused "c2: $x" "$a"
  done
  for x in 'git commit -m "Fix a; tidy b"' $'git commit -m "$(cat <\074\'EOF\'\nStop it; don\'t\ngit push --force\nEOF\n)"' $'cat > notes.md <\074EOF\ngit push --force\nEOF' 'echo "a (b; git push --force"' 'ls 2>&1 | tail -3' '# git push --force'; do
    n=$((n + 1)); a=codex; [ $((n % 2)) -eq 0 ] || a=antigravity; _ur_call "$a" "$x"; _ur_passed "c2: $x" "$a"
  done
  _ur_call codex 'git commit -m "Drop the -n option"'; case "$AM_ERR" in *"say it in other words"*) : ;; *) cf "(c2) a message that names a flag is refused with no hint: $AM_ERR" ;; esac
  _ur_call antigravity 'git status' $',"BypassSandbox":\n true'; _ur_refused "e: over two lines" antigravity
  _ur_call antigravity 'git status' ',"BypassSandbox":true'; _ur_refused e antigravity
  case "$AM_OUT" in *sandbox*) : ;; *) cf "(e) the refusal does not name the sandbox: $AM_OUT" ;; esac
  _ur_call antigravity 'git status' ',"BypassSandbox":false'; _ur_passed "e: false" antigravity
  _ur_call antigravity 'git commit -m "say {"BypassSandbox":true} no"'; _ur_passed "e: quoted" antigravity
  # (h) the stop
  _typed='{"session_id":"s","transcript_path":null,"cwd":"/x","hook_event_name":"Stop","model":"m","permission_mode":"default","turn_id":"t","stop_hook_active":%s,"last_assistant_message":"%s"}'
  # shellcheck disable=SC2059  # the format is the message
  x="$(printf "$_typed" false 'Done.\n\nShall I go on?')"
  _am codex stop-ask.sh <<< "$x"; [ "$AM_RC" -eq 0 ] && [ "$(printf '%s' "$AM_OUT" | kit_json_get decision)" = block ] || cf "(h) a Codex reply that ends on a question was not blocked: status $AM_RC, [$AM_OUT]"
  AM_ENV=""; _am codex stop-ask.sh <<< "$x"; [ "$AM_RC:$AM_OUT" = "0:" ] || cf "(h) an attended Codex session was held: [$AM_OUT]"; AM_ENV="KIT_UNATTENDED=1"
  # shellcheck disable=SC2059
  for x in "$(printf "$_typed" true 'Shall I go on?')" "$(printf "$_typed" false 'I went on.')"; do _am codex stop-ask.sh <<< "$x"; [ "$AM_RC:$AM_OUT" = "0:" ] || cf "(h) held a second time, or on a statement: [$AM_OUT]"; done
  _am antigravity stop-ask.sh <<< '{"conversationId":"c","rootConversationId":"c","continuationActive":false,"fullyIdle":true,"cwd":"/x"}'
  [ "$AM_RC:$AM_OUT" = "0:{}" ] || cf "(h) Antigravity's stop: status $AM_RC, [$AM_OUT]"; case "$AM_ERR" in *"holds no reply"*) : ;; *) cf "(h) Antigravity's stop does not say that it holds no reply: [$AM_ERR]" ;; esac
  mkdir -p "$SB_WORK/process/templates"; cp "$REAL_REPO_ROOT/process/templates/AGENT.template.md" "$SB_WORK/process/templates/"
  # (f), (g): the project's own copy, then one with nothing to read
  sed 's/"Bash(git push --force:\*)"/"Bash(make deploy:*)"/' "$SB_WORK/.claude/settings.unattended.json.example" > "$SB_WORK/.claude/settings.unattended.json"
  _ur_call codex 'make deploy now'; _ur_refused f codex
  # (f2) the same JSON in another layout, with jq and without: all on one line, two rules on a line, "deny" before "allow"
  for x in '{"permissions":{"deny":["AskUserQuestion","Bash(git push --force:*)","Bash(git push -f:*)"],"allow":["Bash(git status:*)"]}}' $'{ "permissions": {\n "deny": ["Bash(git rebase -x*)", "Bash(git push -f:*)",\n  "Bash(git push --force:*)"],\n "allow": [ "Bash(git status:*)" ] } }'; do
    printf '%s\n' "$x" > "$SB_WORK/.claude/settings.unattended.json"
    for r in $AM_WAYS; do
      [ "$r" = jq ] || export KIT_JSON_NO_JQ=1
      _ur_call codex 'git push --force'; _ur_refused "f2/$r" codex; _ur_call codex 'git push -f'; _ur_refused "f2/$r" codex; _ur_call codex 'git status'; _ur_passed "f2/$r" codex
      unset KIT_JSON_NO_JQ
    done
  done
  for x in '{}' '{"permissions":{"deny":["Bash(git push -f:*)"'; do
    printf '%s\n' "$x" > "$SB_WORK/.claude/settings.unattended.json"; _ur_call codex 'git status'; _ur_refused "g: $x" codex
    _ur_call codex './scripts/ask.sh --help'; _ur_passed "g: the command the refusal names, over $x" codex; _ur_call codex './scripts/ask.sh --help; git push --force'; _ur_refused "g: another beside it" codex
    out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended codex 2>&1 )" && cf "(g) --unattended prints a launch over a list nobody can read: $out"
    case "$out" in *"codex exec"*) cf "(g) a refused --unattended prints the launch line" ;; *"git checkout"*) cf "(g) over the project's own copy, the printed route would lose it or cannot run: $out" ;; *"settings.unattended.json is missing, or its deny list"*"Next: "*"mends"*"settings.unattended.json"*"moves it"*) : ;; *) cf "(g) --unattended does not say what to do: $out" ;; esac
  done
  rm -f "$SB_WORK/.claude/settings.unattended.json"
  printf '{}\n' > "$SB_WORK/.claude/settings.unattended.json.example"   # (g2) no copy, and the shipped example broken
  out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended codex 2>&1 )" && cf "(g2) --unattended prints a launch over a broken shipped example: $out"
  case "$out" in *"git checkout "*"-- .claude/settings.unattended.json.example"*) : ;; *) cf "(g2) a broken shipped example gets no git checkout route: $out" ;; esac
  cp "$REAL_REPO_ROOT/.claude/settings.unattended.json.example" "$SB_WORK/.claude/"
  # (i)
  publish_sandbox; _ut_trunk main   # the trunk's ref needs a commit to stand on
  r="$(git -C "$SB_WORK" status --porcelain)"
  for a in 'claude:claude -p' 'codex:KIT_UNATTENDED=1 codex exec' 'antigravity:KIT_UNATTENDED=1 agy -p'; do
    out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended "${a%%:*}" 2>&1 )" || cf "(i) ${a%%:*}: exited non-zero: $out"
    case "$out" in "${a#*:}"*) : ;; *) cf "(i) ${a%%:*}: does not open with '${a#*:}': $(printf '%s' "$out" | head -n 1)" ;; esac
    x="$(printf '%s\n' "$out" | head -n 1)"; case "$x" in *"("*|*\`*) cf "(i) ${a%%:*}: the command's line holds a remark no shell can read: $x" ;; esac
    [ -z "$(printf '%s\n' "$out" | sed -n 2p)" ] || cf "(i) ${a%%:*}: the command does not stand alone"
    case "$out" in *KIT_SESSION_ID*) cf "(i) ${a%%:*}: the launch line sets KIT_SESSION_ID" ;; esac
  done
  [ "$(git -C "$SB_WORK" status --porcelain)" = "$r" ] || cf "(i) --unattended wrote a file"
  out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended claude 2>&1 )"
  case "$out" in *"rule below"*|*"this file"*) cf "(i) claude: the note speaks of a file the reader does not have before them: $out" ;; *dontAsk*"no allow rule covers"*"only bound"*"--bare"*) : ;; *) cf "(i) claude: the note does not say what dontAsk denies, what bounds the run, and to leave out --bare: $out" ;; esac
  x="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended claude 2>&1 | sed -n 1p )"
  case "$x" in *"--settings .claude/settings.unattended.json.example "*) : ;; *) cf "(i) claude, no copy of the profile: $x" ;; esac
  cp "$SB_WORK/.claude/settings.unattended.json.example" "$SB_WORK/.claude/settings.unattended.json"
  x="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended claude 2>&1 | sed -n 1p )"
  case "$x" in *"--settings .claude/settings.unattended.json "*) : ;; *) cf "(i) claude, the project's own copy of the profile is not the one launched: $x" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A TRUNK OF ANOTHER NAME THAN main IS NOT LAUNCHED AT, UNGUARDED: the shipped deny rules name main alone.
#   (main) nothing changes; (open) with trunk master --unattended prints no launch line and a command, [w] warns under an unattended run and with the project's own copy, and not in an attended project
#   with none; (new) that command, run as printed, makes a valid copy whose rule the hook holds a push to, the launch line comes back and [w] is quiet; (again) the command works over a copy that is
#   there and keeps its own rules; (last) with no remote HEAD the trunk is the one kit-init.sh stamped in scripts/config.sh, in a tree that it stamped;
#   (stale) where that name is no branch of the remote any more, the trunk is as unknown as with no name at all, and a remote HEAD that names such a branch (a pruned clone) settles nothing either;
#   the command that settles it, typed as printed with the trunk's name put in: (one) in a clone of one work branch, where a plain fetch never brings the trunk; (unset) where the remote HEAD is not
#   set and nothing is stamped; (renamed) where the trunk was renamed on the remote and nothing was pruned, after which the missing rule is named; [w] prints the same command;
#   (guess) where neither names it, never init.defaultBranch nor `main`: no launch line, and the command that settles it, which [w] prints too; (remote) a remote of another name is told of the allow rules.
# =============================================================================
_ut_board() { ( cd "$SB_WORK" && KIT_UNATTENDED="$1" ./scripts/check-board.sh --full 2>&1 ) | sed -n '/^\[w\]/,/^$/p'; }
_ut_setup() { out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended "$1" 2>&1 )"; }
_ut_settle() { printf '%s\n' "$out" | sed -n "s/^Next: the operator's act[^:]*: \(git .*<your-trunk>\).*/\1/p"; }   # the command that settles an unknown trunk, as printed
_ut_trunk() {   # <name> — the remote's trunk, as a fetch leaves it
  git -C "$SB_WORK" update-ref "refs/remotes/origin/$1" HEAD && git -C "$SB_WORK" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$1" \
    || _fixture_die "_ut_trunk: the remote's trunk '$1' could not be set in the sandbox (has it a commit?)."
}
_ut_commit() { git -C "$SB_WORK" add -A; git -C "$SB_WORK" commit -q --no-verify -m '[PM] the profile'; git -C "$SB_WORK" update-ref refs/remotes/origin/master HEAD; }
case_an_unattended_launch_is_refused_until_the_deny_list_names_the_projects_own_trunk() {
  cf_reset
  local L="agent-setup.sh --unattended prints no launch line where no deny rule names the project's trunk, and the command it prints adds one; check-board.sh [w] warns; a project on main sees no change" a x out cmd P=.claude/settings.unattended.json AM_ENV="KIT_UNATTENDED=1"
  _am_setup; publish_sandbox; mkdir -p "$SB_WORK/.claude" "$SB_WORK/process/templates"; cp "$REAL_REPO_ROOT/$P.example" "$SB_WORK/.claude/"; cp "$REAL_REPO_ROOT/process/templates/AGENT.template.md" "$SB_WORK/process/templates/"
  _ut_trunk main; _ut_setup claude || cf "(main) refused: $out"
  case "$(_ut_board 1)" in *"names this project's trunk"*) cf "(main) [w] warns of the trunk" ;; esac
  grep -v ':main\*' "$SB_WORK/$P.example" > "$SB_WORK/$P"; _ut_setup claude || cf "(main) a copy whose own list leaves main out is refused: $out"
  mv "$SB_WORK/$P" "$SB_TMP/copy-without-main"
  _ut_trunk master; _ut_commit
  for a in claude codex antigravity; do
    _ut_setup "$a" && cf "(open) $a: exits 0 though nothing stops a push to master"
    case "$out" in *"claude -p"*|*"codex exec"*|*"agy -p"*) cf "(open) $a: the launch line is printed" ;; *"trunk is master, and no deny rule of $P.example names it"*"Next: "*"sed "*) : ;; *) cf "(open) $a: $out" ;; esac
  done
  _ur_call codex 'git push origin feature/x:master'; _ur_passed "open, control: the hook stops no such push" codex
  a="$(_ut_board 1)"; case "$a" in *"⚠ no deny rule"*"trunk, master"*"agent-setup.sh --unattended"*) : ;; *) cf "(open) [w] does not warn under an unattended run: $a" ;; esac
  a="$(_ut_board '')"; case "$a" in *"trunk, master"*) cf "(open) [w] warns in a project that does not run unattended" ;; esac
  for a in new again; do
    if [ "$a" = again ]; then
      sed 's/"Bash(git push --force:\*)"/"Bash(make deploy:*)"/' "$SB_WORK/$P.example" > "$SB_WORK/$P"; _ut_commit
      case "$(_ut_board '')" in *"trunk, master"*) : ;; *) cf "(again) [w] does not warn with the project's own copy" ;; esac
    fi
    _ut_setup claude; cmd="$(printf '%s\n' "$out" | sed -n 's/^  \(sed .*\)$/\1/p')"
    ( cd "$SB_WORK" && eval "$cmd" ) >/dev/null 2>&1 || cf "($a) the printed command failed: $cmd"
    _ut_setup claude || cf "($a) after the printed command the launch is still refused: $out"
    case "$out" in "claude -p"*"$P "*) : ;; *) cf "($a) no launch line over the copy: $out" ;; esac
    ! command -v python3 >/dev/null 2>&1 || python3 -m json.tool "$SB_WORK/$P" >/dev/null 2>&1 || cf "($a) the copy is no JSON"
    _ur_call codex 'git push origin feature/x:master'; _ur_refused "$a" codex; _ur_call codex 'git push -u origin feature/x'; _ur_passed "$a" codex
    _ut_commit; case "$(_ut_board 1)" in *"trunk, master"*) cf "($a) [w] still warns" ;; "") cf "($a) no [w] section" ;; esac
  done
  _ur_call codex 'make deploy now'; _ur_refused "again: the copy's own rule is gone" codex
  # (last), (guess): a project as `git init`, `git remote add` and a fetch leave it, with no remote HEAD
  git -C "$SB_WORK" rm -q "$P"; git -C "$SB_WORK" symbolic-ref -d refs/remotes/origin/HEAD; git -C "$SB_WORK" config init.defaultBranch master; _ut_commit
  for a in claude codex antigravity; do
    _ut_setup "$a" && cf "(guess) $a: exits 0 though nothing says what the trunk is"
    case "$out" in *"claude -p"*|*"codex exec"*|*"agy -p"*) cf "(guess) $a: the launch line is printed" ;; *"trunk is not known"*"Next: "*"git remote set-head origin <your-trunk>"*) : ;; *) cf "(guess) $a: $out" ;; esac
  done
  case "$(_ut_board 1)" in *"trunk is not known"*"git remote set-head origin <your-trunk>"*) : ;; *) cf "(guess) [w] says nothing under an unattended run: $(_ut_board 1)" ;; esac
  case "$(_ut_board '')" in *"trunk is not known"*) cf "(guess) [w] speaks of it in a project that does not run unattended" ;; esac
  if has_kit_init && has_issue_template; then
    teardown; kit_init_sandbox; cp "$REAL_REPO_ROOT/$P.example" "$SB_WORK/.claude/"; publish_sandbox
    git -C "$SB_WORK" push -q origin "$SB_TRUNK:refs/heads/master" >/dev/null 2>&1 && git -C "$SB_ORIGIN" symbolic-ref HEAD refs/heads/master && git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1 \
      && git -C "$SB_WORK" checkout -q -B master origin/master >/dev/null 2>&1 && git -C "$SB_WORK" remote set-head origin master >/dev/null || _fixture_die "${FUNCNAME[0]}: could not make master the remote's trunk."
    a="$( cd "$SB_WORK" && ./scripts/kit-init.sh --prefix SBX --trunk master 2>&1 )" || cf "(last) kit-init.sh failed: $(printf '%s' "$a" | tail -n 4 | tr '\n' '|')"
    git -C "$SB_WORK" symbolic-ref -d refs/remotes/origin/HEAD
    git -C "$SB_WORK" config init.defaultBranch main
  else   # a tree that has dropped kit-init.sh keeps the line it left
    git -C "$SB_WORK" config init.defaultBranch main; printf '\n%s on 2026-01-01 — prefix KIT, trunk master (kit-init.sh --help explains the re-run refusal).\n' "$KIT_STAMP_MARK" >> "$SB_WORK/scripts/config.sh"
  fi
  for a in claude codex antigravity; do
    _ut_setup "$a" && cf "(last) $a: exits 0, though kit-init.sh was told that the trunk is master"
    case "$out" in *"claude -p"*|*"codex exec"*|*"agy -p"*) cf "(last) $a: the launch line is printed" ;; *"trunk is master, and no deny rule"*) : ;; *) cf "(last) $a: $out" ;; esac
  done
  case "$(_ut_board 1)" in *"trunk, master"*) : ;; *) cf "(last) [w] does not warn: $(_ut_board 1)" ;; esac
  cmd="$(printf '%s\n' "$out" | sed -n 's/^  \(sed .*\)$/\1/p')"; ( cd "$SB_WORK" && eval "${cmd:-false}" ); _ut_setup claude || cf "(last) the printed command does not hold: $out"
  rm -f "$SB_WORK/$P"; sed 's/, trunk master (/, trunk trunk\/x (/' "$SB_WORK/scripts/config.sh" > "$SB_TMP/k" && cat "$SB_TMP/k" > "$SB_WORK/scripts/config.sh"
  git -C "$SB_WORK" update-ref refs/remotes/origin/trunk/x HEAD
  _ut_setup claude && cf "(last) a trunk with a slash is not read"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^  \(sed .*\)$/\1/p')"; ( cd "$SB_WORK" && eval "${cmd:-false}" ); _ut_setup claude || cf "(last) the printed command does not hold for a trunk with a slash: $out"
  rm -f "$SB_WORK/$P"; sed 's/, trunk trunk\/x (/, trunk main (/' "$SB_WORK/scripts/config.sh" > "$SB_TMP/k" && cat "$SB_TMP/k" > "$SB_WORK/scripts/config.sh"
  git -C "$SB_WORK" update-ref refs/remotes/origin/main HEAD; git -C "$SB_WORK" update-ref refs/remotes/up/main HEAD
  _ut_setup claude || cf "(last) a project on main with no remote HEAD is refused: $out"
  a="$out"
  # (stale) the trunk was renamed after day one: the stamp still says main, and the remote has no such branch
  git -C "$SB_WORK" update-ref -d refs/remotes/origin/main
  for cmd in claude codex antigravity; do
    _ut_setup "$cmd" && cf "(stale) $cmd: exits 0 on a stamp that names a branch the remote has not"
    case "$out" in *"claude -p"*|*"codex exec"*|*"agy -p"*) cf "(stale) $cmd: the launch line is printed" ;; *"trunk is not known"*"Next: "*"git remote set-head origin <your-trunk>"*) : ;; *) cf "(stale) $cmd: $out" ;; esac
  done
  case "$(_ut_board 1)" in *"trunk is not known"*"git remote set-head origin <your-trunk>"*) : ;; *) cf "(stale) [w] says nothing of it: $(_ut_board 1)" ;; esac
  git -C "$SB_WORK" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  _ut_setup claude && cf "(stale) exits 0 on a remote HEAD that names a branch the remote has not"
  case "$out" in *"trunk is not known"*) : ;; *) cf "(stale) a remote HEAD that names no branch: $out" ;; esac
  # (one) (unset) (renamed) the command as printed, with the trunk's name put in, against the sandbox's own remote
  x="$(git -C "$SB_ORIGIN" for-each-ref --format='%(objectname)' refs/heads | sed -n 1p)"; git -C "$SB_ORIGIN" update-ref refs/heads/main "$x" || _fixture_die "the launch case: the sandbox's remote holds no branch."
  git -C "$SB_WORK" symbolic-ref -d refs/remotes/origin/HEAD; git -C "$SB_WORK" config remote.origin.fetch '+refs/heads/feature/x:refs/remotes/origin/feature/x'
  _ut_setup claude; cmd="$(_ut_settle)"; [ -n "$cmd" ] || cf "(one) no command is printed: $out"
  case "$(_ut_board 1)" in *"${cmd:-no command}"*) : ;; *) cf "(one) [w] prints another command than [$cmd]" ;; esac
  ( cd "$SB_WORK" && eval "${cmd//<your-trunk>/main}" ) >/dev/null 2>&1 || cf "(one) the printed command fails: $cmd"
  _ut_setup claude || cf "(one) the printed command does not settle it: $out"
  git -C "$SB_WORK" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'; git -C "$SB_WORK" symbolic-ref -d refs/remotes/origin/HEAD
  cp "$SB_WORK/scripts/config.sh" "$SB_TMP/stamped"; grep -v '^# Stamped by scripts/kit-init' "$SB_TMP/stamped" > "$SB_WORK/scripts/config.sh"
  _ut_setup claude; cmd="$(_ut_settle)"
  ( cd "$SB_WORK" && eval "${cmd//<your-trunk>/main}" ) >/dev/null 2>&1 && _ut_setup claude || cf "(unset) the printed command [$cmd] does not settle it: $out"
  cat "$SB_TMP/stamped" > "$SB_WORK/scripts/config.sh"
  git -C "$SB_ORIGIN" update-ref refs/heads/master "$x"; git -C "$SB_ORIGIN" update-ref -d refs/heads/main; git -C "$SB_WORK" update-ref -d refs/remotes/origin/master
  ( cd "$SB_WORK" && eval "${cmd//<your-trunk>/master}" ) >/dev/null 2>&1; _ut_setup claude
  case "$out" in *"trunk is master, and no deny rule"*) : ;; *) cf "(renamed) after the printed command [$cmd] the missing rule is not named: $out" ;; esac
  _ut_trunk main; _ut_setup claude; [ "$a" = "$out" ] || cf "(last) on main the launch reads otherwise with no remote HEAD"
  case "$out" in *"remote is"*) cf "(remote) a word on the remote where it is origin" ;; esac
  out="$( cd "$SB_WORK" && KWT_REMOTE=up ./scripts/agent-setup.sh --unattended claude 2>&1 )"; case "$out" in "claude -p"*"remote is up"*) : ;; *) cf "(remote) $out" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE PRINTED COMMAND SETTLES AN UNKNOWN TRUNK IN EVERY KIND OF CLONE. Real clones, each with the trunk main and with master; the command is typed as printed with the trunk's name put in:
#   (shallow), (single) a clone of one work branch, with one commit and with its history; (unset) no remote HEAD and nothing stamped; (up) the same with a remote of another name;
#   (pruned) the trunk was renamed on the remote and the clone has pruned the old one; (unpruned) it has not, so nothing is refused there, and the command of the pruned clone settles it too.
# On main the launch line is then printed; on master the refusal names the missing deny rule.
# =============================================================================
_uc_remote() {   # <trunk> — a sandbox whose remote holds the trunk under that name and a work branch, with what a launch reads
  _am_setup; mkdir -p "$SB_WORK/.claude" "$SB_WORK/process/templates"
  cp "$REAL_REPO_ROOT/.claude/settings.unattended.json.example" "$SB_WORK/.claude/"; cp "$REAL_REPO_ROOT/process/templates/AGENT.template.md" "$SB_WORK/process/templates/"
  publish_sandbox; _uc_trunk "$1"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK:refs/heads/feature/x" >/dev/null 2>&1 || _fixture_die "_uc_remote: could not push the work branch."
}
_uc_trunk() {   # <name> — the remote's one trunk is called so from now on
  local old; old="$(git -C "$SB_ORIGIN" symbolic-ref --short HEAD)"
  [ "$old" = "$1" ] || git -C "$SB_ORIGIN" branch -m "$old" "$1" >/dev/null 2>&1 || _fixture_die "_uc_trunk: could not rename $old to $1 on the sandbox's remote."
}
_uc_clone() {   # <dir> <clone flag>…
  local d="$1"; shift
  git clone -q "$@" "file://$SB_ORIGIN" "$d" >/dev/null 2>&1 || _fixture_die "_uc_clone: the clone with [$*] failed."
  git -C "$d" config user.email t@sandbox.invalid; git -C "$d" config user.name t
}
_uc_setup() { UC_OUT="$( cd "$1" && KWT_REMOTE="$2" ./scripts/agent-setup.sh --unattended claude 2>&1 )"; }
_uc_settled() {   # <row> <trunk>
  case "$2:$UC_OUT" in "main:claude -p"*|"master:"*"trunk is master, and no deny rule"*) : ;; *) cf "($1, $2) after the printed command the trunk is not settled: $(printf '%s' "$UC_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
}
case_the_command_that_settles_an_unknown_trunk_works_in_every_kind_of_clone() {
  cf_reset
  local t row d r out cmd="" UC_OUT
  for t in main master; do
    _uc_remote "$t"
    for row in shallow single unset up; do
      d="$SB_TMP/clone-$row"; r=origin
      case "$row" in
        shallow) _uc_clone "$d" --depth 1 -b feature/x ;;
        single)  _uc_clone "$d" --single-branch -b feature/x ;;
        unset)   _uc_clone "$d" ;;
        up)      r=up; _uc_clone "$d" -o up ;;
      esac
      git -C "$d" symbolic-ref -q -d "refs/remotes/$r/HEAD" >/dev/null 2>&1
      _uc_setup "$d" "$r"; out="$UC_OUT"; cmd="$(_ut_settle)"
      [ -n "$cmd" ] || { cf "($row, $t) no command is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; continue; }
      ( cd "$d" && eval "${cmd//<your-trunk>/$t}" ) >/dev/null 2>&1 || cf "($row, $t) the printed command fails: $cmd"
      _uc_setup "$d" "$r"; _uc_settled "$row" "$t"
    done
    teardown
  done
  cmd=""; t=master
  _uc_remote main; _uc_clone "$SB_TMP/clone-pruned"; _uc_clone "$SB_TMP/clone-unpruned"; _uc_trunk master
  git -C "$SB_TMP/clone-pruned" fetch -q --prune origin >/dev/null 2>&1; git -C "$SB_TMP/clone-unpruned" fetch -q origin >/dev/null 2>&1
  _uc_setup "$SB_TMP/clone-pruned" origin; out="$UC_OUT"; cmd="$(_ut_settle)"
  [ -n "$cmd" ] || cf "(pruned) no command is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for row in pruned unpruned; do
    ( cd "$SB_TMP/clone-$row" && eval "${cmd//<your-trunk>/$t}" ) >/dev/null 2>&1 || cf "($row) the printed command fails: $cmd"
    _uc_setup "$SB_TMP/clone-$row" origin; _uc_settled "$row" "$t"
  done
  finish "the command agent-setup.sh --unattended prints for an unknown trunk settles it in a clone of one work branch, with no remote HEAD, with a remote of another name, and after the trunk was renamed, on main and on master"
  teardown
}

# =============================================================================
# CASE — THE FETCH A REFUSAL PRINTS BRINGS THE TRUNK TO A CLONE OF ONE WORK BRANCH, AND A PLAIN FETCH KEEPS IT CURRENT FROM THEN ON.
# Such a clone fetches its one branch only. `git fetch <remote> <trunk>` brings no remote-tracking name there, and a fetch with its refspec brings one that the next plain fetch leaves behind.
# Each script below is run in a fresh clone; what its Next prints is typed as it stands (with the trunk's name put in), the remote's trunk moves, and a plain `git fetch` follows.
# (gone) the same clones where the remote has dropped the work branch since: the printed command still succeeds and brings the trunk. A plain fetch ends in an error there whatever was printed, so nothing is asked of it.
# (typo) the same clones, and a trunk's name that the remote has not: the command fails, the clone's fetch list is as it was, and a plain fetch still works.
# The three movers and the board worktree print the trunk they resolved; agent-setup.sh, check-board.sh [w] and read-verdict.sh, which did not resolve one, print <your-trunk>.
# The command is read from its first `git fetch` or `git remote set-branches` to the next `)`, `;`, `, `, double space or line end.
# =============================================================================
UC_BOARD="check-board.sh --full"   # it refuses nothing: its line is [w]'s, under an unattended run
_uc_calls() {   # sets UC_MOVERS (the four that print the trunk they resolved) and UC_CALLS (all seven that print the trunk's fetch)
  UC_MOVERS=("move-issue.sh $SB_PREFIX-1 in_progress --role Dev" "subtask.sh move $SB_PREFIX-1-s1 qa_complete --role QA" "finish-pr.sh $SB_PREFIX-1" "archive.sh")
  UC_CALLS=("${UC_MOVERS[@]}" "agent-setup.sh --unattended claude" "read-verdict.sh $SB_PREFIX-1" "$UC_BOARD")
}
_uc_run() {   # <dir> <call> — what it prints
  case "$2" in "$UC_BOARD") ( cd "$1" && KIT_UNATTENDED=1 ./scripts/$2 2>&1 ) | sed -n '/^\[w\]/,/^$/p' ;; *) ( cd "$1" && eval "./scripts/$2" 2>&1 ) ;; esac
}
_uc_next() { sed -n '/Next:/,$p'; }   # the steps of a refusal, without the warning before them
_uc_fetches() { git -C "$1" config --get-all "remote.${2:-origin}.fetch"; }
case_the_trunk_fetch_a_refusal_prints_keeps_the_trunk_current_in_a_clone_of_one_branch() {
  cf_reset
  local L="the trunk's fetch that move-issue.sh, subtask.sh, finish-pr.sh, the board worktree, agent-setup.sh, check-board.sh [w] and read-verdict.sh print brings the trunk to a clone of one work branch, and a plain git fetch keeps it current after that; it brings the trunk too where the remote has dropped that branch, and a mistyped trunk leaves the clone's settings as they were"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local call state row d out cmd tip was
  local UC_MOVERS UC_CALLS; _uc_calls
  _uc_remote "$SB_TRUNK"
  for call in "${UC_CALLS[@]}"; do
    for state in one typo gone; do
      d="$SB_TMP/clone-$state-${call%% *}"; _uc_clone "$d" --single-branch -b feature/x; git -C "$d" config init.defaultBranch "$SB_TRUNK"
    done
  done
  for call in "${UC_CALLS[@]/#/one }" "${UC_CALLS[@]/#/typo }" "${UC_CALLS[@]/#/gone }"; do
    state="${call%% *}"; call="${call#* }"; row="${call%% *}"; d="$SB_TMP/clone-$state-$row"
    if [ "$state" = gone ] && git -C "$SB_ORIGIN" show-ref --verify -q refs/heads/feature/x; then
      git -C "$SB_WORK" push -q origin :refs/heads/feature/x >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not drop the work branch on the remote."
    fi
    out="$(_uc_run "$d" "$call")"; row="$row, $state"
    cmd="$(printf '%s\n' "$out" | _uc_next | grep -oE 'git (fetch|remote set-branches) .*' | sed -e 's/[);].*//' -e 's/, .*//' -e 's/  .*//' -e 's/ *$//' | sed -n 1p)"
    [ -n "$cmd" ] || { cf "($row) the refusal prints no fetch of the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; continue; }
    case "$state:$call:$cmd" in
      one:agent-setup.sh*|one:read-verdict.sh*|one:"$UC_BOARD"*) : ;;
      one:*"<your-trunk>"*) cf "($row) the printed command [$cmd] leaves the trunk's name to the reader, and the script resolved it" ;;
      typo:*)
        was="$(git -C "$d" config --get-all remote.origin.fetch)"; tip="${cmd//<your-trunk>/no-such-trunk}"; tip="${tip//$SB_TRUNK/no-such-trunk}"
        ( cd "$d" && eval "$tip" ) >/dev/null 2>&1 && cf "($row) the printed command succeeds with a trunk the remote has not: $tip"
        [ "$(git -C "$d" config --get-all remote.origin.fetch)" = "$was" ] || cf "($row) a mistyped trunk stays in the clone's fetch list after [$cmd]"
        git -C "$d" fetch -q origin >/dev/null 2>&1 || cf "($row) after a mistyped trunk a plain git fetch fails"
        continue ;;
    esac
    ( cd "$d" && eval "${cmd//<your-trunk>/$SB_TRUNK}" ) >/dev/null 2>&1 || cf "($row) the printed command fails: $cmd"
    git -C "$d" rev-parse --verify -q "refs/remotes/origin/$SB_TRUNK" >/dev/null || { cf "($row) the printed command [$cmd] does not bring origin/$SB_TRUNK"; continue; }
    [ "$state" = one ] || continue
    sbcommit -q --allow-empty -m "[PM] the trunk moves on" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
    tip="$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")"
    [ "$(git -C "$d" rev-parse "refs/remotes/origin/$SB_TRUNK")" != "$tip" ] || _fixture_die "${FUNCNAME[0]}: ($row) the remote's trunk did not move."
    git -C "$d" fetch -q origin >/dev/null 2>&1
    [ "$(git -C "$d" rev-parse "refs/remotes/origin/$SB_TRUNK")" = "$tip" ] || cf "($row) after the printed command [$cmd] a plain git fetch leaves origin/$SB_TRUNK behind the remote's trunk"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — WHERE THE TRUNK'S NAME IS A GUESS AND THE GUESS IS WRONG, WHAT IS PRINTED STILL GETS THE READER PAST IT.
# The remote's trunk is master, the clone has no remote HEAD, and git's init.defaultBranch is (unset), so the kit guesses its last resort, main, or names (other), a branch the remote has not. The reader is told
# "if <guess> is not your trunk", so every printed command that holds <your-trunk> is typed, in order, with master put in: each succeeds, and the same call is then past the refusal.
#   (one) a clone of one work branch, which has never fetched master; (full) a full clone, whose fetch settings must be the same afterwards.
#   The board worktree prints such a command twice, in its warning before the refusal and in the refusal's Next: each is typed alone, in a clone of its own (warning, next).
#   (gutted) lib/refuse.sh, whose helper prints the fetch, is spoiled so that `exit` does nothing: move-issue.sh, subtask.sh and finish-pr.sh still refuse, and print the plain fetch.
#   CONTROL: agent-setup.sh and read-verdict.sh, which guess no name.
# =============================================================================
case_the_commands_printed_where_the_trunks_name_is_a_wrong_guess_get_past_the_refusal() {
  cf_reset
  local L="where the trunk is master and the guessed name is another, the commands that move-issue.sh, subtask.sh, finish-pr.sh and the board worktree print for <your-trunk> succeed in a clone of one work branch, end the refusal and leave a full clone's fetch settings alone; with lib/refuse.sh spoiled the three landing tools still refuse and print a fetch"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local UC_MOVERS UC_CALLS; _uc_calls
  local shape guess call part d out cmds cmd row was n=0 rc trunk=master
  ! grep -F 'KWT_TRUNK_LAST_RESORT:-master}' "$REAL_REPO_ROOT/scripts/lib/kanban-worktree.sh" >/dev/null || trunk=harbour   # a project whose own last resort is master would guess right
  _uc_remote "$trunk"
  for shape in one full; do for guess in unset other; do for call in "${UC_MOVERS[@]}" "${UC_CALLS[4]}" "${UC_CALLS[5]}"; do for part in warning next; do
    case "$part:$call" in warning:archive.sh|next:*) : ;; *) continue ;; esac
    case "$shape:$guess" in one:*|full:unset) : ;; *) continue ;; esac
    n=$((n + 1)); d="$SB_TMP/wrong-$n"; row="${call%% *}, $shape, $guess, $part"
    if [ "$shape" = one ]; then _uc_clone "$d" --single-branch -b feature/x; else _uc_clone "$d" -b feature/x; fi
    git -C "$d" symbolic-ref -q -d refs/remotes/origin/HEAD >/dev/null 2>&1
    [ "$guess" = unset ] || git -C "$d" config init.defaultBranch no-such-trunk
    was="$(_uc_fetches "$d")"; out="$(_uc_run "$d" "$call")"
    printf '%s\n' "$out" | grep -E 'lander-not-trunk-copy|failed to bootstrap|trunk is not known|no remote-tracking trunk' >/dev/null || _fixture_die "${FUNCNAME[0]}: ($row) not refused for want of the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    if [ "$part" = next ]; then out="$(printf '%s\n' "$out" | _uc_next)"; else out="$(printf '%s\n' "$out" | sed '/Next:/,$d')"; fi
    cmds="$(printf '%s\n' "$out" | trunk_cmds | grep -F '<your-trunk>')"
    [ -n "$cmds" ] || { cf "($row) no command for <your-trunk> is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; continue; }
    while IFS= read -r cmd; do
      ( cd "$d" && eval "${cmd//<your-trunk>/$trunk}" ) >/dev/null 2>&1 </dev/null || cf "($row) the printed command fails: $cmd"
    done <<< "$cmds"
    out="$(_uc_run "$d" "$call")"
    ! printf '%s\n' "$out" | grep -E 'lander-not-trunk-copy|failed to bootstrap|trunk is not known|no remote-tracking trunk' >/dev/null || cf "($row) after the printed commands the refusal is the same: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$shape" = one ] || [ "$(_uc_fetches "$d")" = "$was" ] || cf "($row) the printed commands change a full clone's fetch settings to [$(_uc_fetches "$d" | tr '\n' ' ')]"
  done; done; done; done
  for call in "${UC_MOVERS[@]:0:3}"; do
    d="$SB_TMP/gutted-${call%% *}"; _uc_clone "$d" --single-branch -b feature/x
    printf '%s\n' 'exit() { return 0; }' 'printf() { return 0; }' 'git() { return 0; }' > "$d/scripts/lib/refuse.sh"
    rc=0; out="$(_uc_run "$d" "$call")" || rc=$?
    { [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -F lander-not-trunk-copy >/dev/null; } || cf "(${call%% *}, gutted) a spoiled lib/refuse.sh spoils the refusal (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    case "$out" in *"git fetch origin +<your-trunk>:refs/remotes/origin/<your-trunk> && git remote set-head origin <your-trunk>"*) : ;; *) cf "(${call%% *}, gutted) no fetch of <your-trunk> is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — NO PRINTED FETCH OF THE TRUNK ADDS A LINE TO A FULL CLONE'S FETCH SETTINGS.
# A full clone fetches every branch by a wildcard. A fixed line beside it does nothing until the trunk is renamed on the remote: from then on every plain `git fetch` ends 128.
# Each of the seven places is reached in a full clone that has no trunk's name yet (its first fetch failed, the remote out of reach), and every command it prints is typed with the remote back: each
# succeeds, the settings are as they were, and once the trunk is renamed on the remote a plain fetch ends 0 and brings the new name.
#   (second) the wildcard is the second line of two, and has no `+`: the same, by agent-setup.sh.
#   CONTROLS, by agent-setup.sh, where the wildcard does not fetch the trunk and the line is wanted, so a plain fetch follows the trunk: (part) a wildcard of one folder of branches;
#   (other) another remote of the clone has the wildcard, and the trunk's has not.
# =============================================================================
case_no_printed_fetch_of_the_trunk_changes_a_full_clones_fetch_settings() {
  cf_reset
  local L="no trunk's fetch that move-issue.sh, subtask.sh, finish-pr.sh, the board worktree, agent-setup.sh, check-board.sh [w] or read-verdict.sh prints adds a line to a full clone's fetch settings, so a plain git fetch still ends 0 after the trunk is renamed on the remote; where no wildcard fetches the trunk the line is still printed"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local UC_MOVERS UC_CALLS; _uc_calls
  local call d row was cmds cmd tip n=0 dirs=()
  _uc_remote "$SB_TRUNK"
  for call in "${UC_CALLS[@]}" "second ${UC_CALLS[4]}" "part ${UC_CALLS[4]}" "other ${UC_CALLS[4]}"; do
    n=$((n + 1)); d="$SB_TMP/full-$n"; row="${call%% *}"
    case "$row" in second|part|other) call="${call#* }" ;; esac
    _uc_clone "$d" -b feature/x; git -C "$d" config init.defaultBranch "$SB_TRUNK"
    git -C "$d" symbolic-ref -q -d refs/remotes/origin/HEAD >/dev/null 2>&1; git -C "$d" update-ref -d "refs/remotes/origin/$SB_TRUNK"
    case "$row" in
      second) git -C "$d" config --replace-all remote.origin.fetch '+refs/heads/feature/x:refs/remotes/origin/feature/x'; git -C "$d" config --add remote.origin.fetch 'refs/heads/*:refs/remotes/origin/*' ;;
      part)   git -C "$d" config --replace-all remote.origin.fetch '+refs/heads/feature/*:refs/remotes/origin/feature/*' ;;
      other)  git -C "$d" config --replace-all remote.origin.fetch '+refs/heads/feature/x:refs/remotes/origin/feature/x'; git -C "$d" remote add up "file://$SB_ORIGIN" ;;
    esac
    was="$(_uc_fetches "$d")"
    mv "$SB_ORIGIN" "$SB_ORIGIN.away"; cmds="$(_uc_run "$d" "$call" | trunk_cmds)"; mv "$SB_ORIGIN.away" "$SB_ORIGIN"
    case "$cmds" in *"git fetch "*) : ;; *) cf "($row) no fetch of the trunk is printed: [$cmds]"; continue ;; esac
    while IFS= read -r cmd; do
      ( cd "$d" && eval "${cmd//<your-trunk>/$SB_TRUNK}" ) >/dev/null 2>&1 </dev/null || cf "($row) the printed command fails: $cmd"
    done <<< "$cmds"
    git -C "$d" rev-parse --verify -q "refs/remotes/origin/$SB_TRUNK" >/dev/null || cf "($row) the printed commands do not bring origin/$SB_TRUNK"
    case "$row" in
      part|other) dirs+=("$row|$d") ;;
      *) [ "$(_uc_fetches "$d")" = "$was" ] || cf "($row) the printed command adds a line to a full clone's fetch settings: [$(_uc_fetches "$d" | tr '\n' ' ')]"; dirs+=("$row|$d") ;;
    esac
  done
  sbcommit -q --allow-empty -m "[PM] the trunk moves on" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the remote's trunk did not move."
  tip="$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")"
  for d in ${dirs[@]+"${dirs[@]}"}; do
    row="${d%%|*}"; d="${d#*|}"; case "$row" in part|other) : ;; *) continue ;; esac
    git -C "$d" fetch -q origin >/dev/null 2>&1; [ "$(git -C "$d" rev-parse "refs/remotes/origin/$SB_TRUNK")" = "$tip" ] || cf "($row, control) no wildcard fetches the trunk there, and a plain git fetch leaves it behind"
  done
  _uc_trunk renamed-trunk
  for d in ${dirs[@]+"${dirs[@]}"}; do
    row="${d%%|*}"; d="${d#*|}"; case "$row" in part|other) continue ;; esac
    git -C "$d" fetch -q origin >/dev/null 2>&1 || cf "($row) after the printed command and a rename of the trunk on the remote, a plain git fetch fails"
    [ "$(git -C "$d" rev-parse -q --verify refs/remotes/origin/renamed-trunk)" = "$tip" ] || cf "($row) after the rename a plain git fetch does not bring the new trunk"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY STORED MESSAGE IS READ WHOLE, A FIELD AN AGENT RENAMED IS NAMED, AND NONE HOLDS A REAL HOME FOLDER OR ID.
# The controls: a message with one field renamed, for each agent, gives a line that names the agent and the field; a planted home folder, id, lost header and lost half each give theirs.
# =============================================================================
case_every_stored_agent_message_is_read_whole_and_a_renamed_field_is_named() {
  cf_reset
  local r f d got want recorded=0 typed=0 row
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-message.sh" ] || { cf "scripts/hooks/agent-message.sh is not in the shipped tree or not executable"; finish "every stored agent message is read whole"; return; }
  _am_setup; _am_ways
  got="$(_am_store_faults "$AM_STORE")"; [ -z "$got" ] || cf "$got"
  for f in "$AM_STORE"/*.message; do
    f="${f##*/}"; f="${f%.message}"; case "$f" in typed-*) typed=$((typed + 1)) ;; *) recorded=$((recorded + 1)) ;; esac
    for r in $AM_WAYS; do
      got="$( [ "$r" = jq ] || export KIT_JSON_NO_JQ=1; _am_unread_facts "$(_am_head "$f" agent)" "$(_am_head "$f" facts)" "$(_am_stored "$f")")"
      [ -z "$got" ] || cf "($f/$r) $got"
    done
  done
  # <message>|<the field>|<its new name>|<the fact it held>
  for row in 'antigravity-1.6.3-pretooluse-edit|Path|FilePath|edit' 'antigravity-1.6.3-pretooluse-command-in-subagent|conversationId|threadId|leg' 'antigravity-1.6.3-pretooluse-command|id|callId|call' \
             'typed-codex-pretooluse-edit|command|patch|edit' 'typed-codex-pretooluse-command|tool_use_id|call_id|call' 'typed-claude-pretooluse-edit|file_path|path|edit' 'typed-claude-pretooluse-command|session_id|session|session'; do
    IFS='|' read -r f d r want <<< "$row"
    got="$(_am_unread_facts "$(_am_head "$f" agent)" "$(_am_head "$f" facts)" "$(_am_stored "$f" | sed "s|\"$d\":|\"$r\":|")")"
    case "$got" in *$'\n'*) cf "(control) $f with its $d renamed gives more than one line: $got" ;; "$(_am_head "$f" agent): the $want is not at "*"$d"*) : ;; *) cf "(control) $f with its $d renamed is not named: [$got]" ;; esac
  done
  d="$SB_TMP/store"; f=antigravity-1.6.3-sessionstart
  for row in 's|/Users/someone/|/Users/ann/|~a home folder: /Users/ann' 's|/Users/someone/|/home/ann/|~a home folder: /home/ann' 's|/Users/someone/|C:\\\\Users\\\\ann\\\\|~a home folder: Users' \
             's|00000001-0000-4000-8000-000000000001|3f2a9c1e-77b0-4c5d-9e21-5a0c4b8d6f13|~an id that is not an invented one: 3f2a9c1e' 's|^# date: .*|# when: today|~no "# date:" line' 's|leg=main||~its facts do not name the leg' \
             's|^# version: .*|# version: none|~a typed message has'; do
    rm -rf "$d"; mkdir -p "$d"; sed "${row%%~*}" "$AM_STORE/$f.message" > "$d/$f.message"; got="$(_am_store_faults "$d")"
    case "$got" in *$'\n'*) cf "(control) more than one line for [$row]: $got" ;; "$f: ${row#*~}"*) : ;; *) cf "(control) [$row] is not found: [$got]" ;; esac
  done
  rm -rf "$d"; mkdir -p "$d"; cp "$AM_STORE/typed-codex-pretooluse-edit.message" "$d/"; got="$(_am_store_faults "$d")"
  [ "$got" = "typed-codex-pretooluse-edit: no typed-codex-posttooluse-edit beside it" ] || cf "(control) a call with no message after it is not found: [$got]"
  finish "every stored agent message is read whole, $AM_HOW, and holds invented ids and paths: $recorded recorded, $typed typed from what the agent publishes and never sent by it; a renamed field is named with its agent"
  teardown
}
