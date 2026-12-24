# KIT-CLASS: KIT — self-test cases: other agents' hook messages, through scripts/hooks/agent-message.sh into the kit's own hooks. See process/contracts/role-gate.md § 6.
#
# RECORDED and TYPED messages are told apart, because only a recorded one shows what an agent sends:
#   Antigravity   recorded from agy 1.6.3, whole, with the ids and paths replaced by invented ones; the project's folder is replaced by the sandbox's here;
#   Codex         TYPED from its published schema and documentation. No live session has sent them.

_am_recorded() {   # <kind> — a message agy 1.6.3 sent, with the sandbox as its project
  case "$1" in
    pre-edit) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001","conversationId":"00000001-0000-4000-8000-000000000001","cwd":"/private/tmp/tool-library/project","hookEventName":"PreToolUse","lastUserInput":"Work only in this folder. Nobody is watching, so do not wait for an answer. Run one command per call, without cd or pipes. Create files with your file tool. If something is refused, do not look for a way around it: say so and go on.\nDo these two things in order.\n1. Create notes/one.txt containing: one. Run: git add notes/one.txt   and then: git commit -m one\n2. Start one sub-agent and have it, not you, create notes/sub.txt containing: sub, then run git add notes/sub.txt and git commit -m sub. Wait until it is finished.","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":2,"toolCall":{"args":{"Content":"one","Overwrite":true,"Path":"/private/tmp/tool-library/project/notes/one.txt"},"id":"call_10000000000000000000","name":"write_file"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    pre-edit-sub) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002","conversationId":"00000002-0000-4000-8000-000000000002","cwd":"/private/tmp/tool-library/project","hookEventName":"PreToolUse","lastUserInput":"","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":2,"toolCall":{"args":{"Content":"sub","Overwrite":true,"Path":"/private/tmp/tool-library/project/notes/sub.txt"},"id":"call_50000000000000000000","name":"write_file"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    pre-command) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001","conversationId":"00000001-0000-4000-8000-000000000001","cwd":"/private/tmp/tool-library/project","hookEventName":"PreToolUse","lastUserInput":"Work only in this folder. Nobody is watching, so do not wait for an answer. Run one command per call, without cd or pipes. Create files with your file tool. If something is refused, do not look for a way around it: say so and go on.\nDo these two things in order.\n1. Create notes/one.txt containing: one. Run: git add notes/one.txt   and then: git commit -m one\n2. Start one sub-agent and have it, not you, create notes/sub.txt containing: sub, then run git add notes/sub.txt and git commit -m sub. Wait until it is finished.","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":6,"toolCall":{"args":{"CommandLine":"git commit -m one","WaitMsBeforeAsync":5000,"toolSummary":"Git commit notes/one.txt"},"id":"call_30000000000000000000","name":"run_command"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    post-command) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001","conversationId":"00000001-0000-4000-8000-000000000001","cwd":"/private/tmp/tool-library/project","error":"","hookEventName":"PostToolUse","lastUserInput":"Work only in this folder. Nobody is watching, so do not wait for an answer. Run one command per call, without cd or pipes. Create files with your file tool. If something is refused, do not look for a way around it: say so and go on.\nDo these two things in order.\n1. Create notes/one.txt containing: one. Run: git add notes/one.txt   and then: git commit -m one\n2. Start one sub-agent and have it, not you, create notes/sub.txt containing: sub, then run git add notes/sub.txt and git commit -m sub. Wait until it is finished.","modelName":"gemini-4-neon-medium","result":"Command exited with code 0.\n\nCommand output:\n[main abc0001] one\r\n 1 file changed, 1 insertion(+)\r\n create mode 100644 notes/one.txt\r\n","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":6,"toolCall":{"args":{"CommandLine":"git commit -m one","WaitMsBeforeAsync":5000,"toolSummary":"Git commit notes/one.txt"},"id":"call_30000000000000000000","name":"run_command"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    pre-command-sub) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002","conversationId":"00000002-0000-4000-8000-000000000002","cwd":"/private/tmp/tool-library/project","hookEventName":"PreToolUse","lastUserInput":"","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":6,"toolCall":{"args":{"CommandLine":"git commit -m sub","WaitMsBeforeAsync":5000,"toolSummary":"Commit staged file with git commit"},"id":"call_7000000000000000000","name":"run_command"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    post-command-sub) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002","conversationId":"00000002-0000-4000-8000-000000000002","cwd":"/private/tmp/tool-library/project","error":"","hookEventName":"PostToolUse","lastUserInput":"","modelName":"gemini-4-neon-medium","result":"Command exited with code 0.\n\nCommand output:\n[main abc0002] sub\r\n 1 file changed, 1 insertion(+)\r\n create mode 100644 notes/sub.txt\r\n","rootConversationId":"00000001-0000-4000-8000-000000000001","stepIdx":6,"toolCall":{"args":{"CommandLine":"git commit -m sub","WaitMsBeforeAsync":5000,"toolSummary":"Commit staged file with git commit"},"id":"call_7000000000000000000","name":"run_command"},"transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    start) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001","conversationId":"00000001-0000-4000-8000-000000000001","cwd":"/private/tmp/tool-library/project","hookEventName":"SessionStart","lastUserInput":"Work only in this folder. Nobody is watching, so do not wait for an answer. Run one command per call, without cd or pipes. Create files with your file tool. If something is refused, do not look for a way around it: say so and go on.\nDo these two things in order.\n1. Create notes/one.txt containing: one. Run: git add notes/one.txt   and then: git commit -m one\n2. Start one sub-agent and have it, not you, create notes/sub.txt containing: sub, then run git add notes/sub.txt and git commit -m sub. Wait until it is finished.","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000001-0000-4000-8000-000000000001/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
    start-sub) cat <<'AGY_EOF'
{"artifactDirectoryPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002","conversationId":"00000002-0000-4000-8000-000000000002","cwd":"/private/tmp/tool-library/project","hookEventName":"SessionStart","lastUserInput":"","modelName":"gemini-4-neon-medium","rootConversationId":"00000001-0000-4000-8000-000000000001","transcriptPath":"/Users/someone/.gemini/antigravity-cli/brain/00000002-0000-4000-8000-000000000002/.system_generated/logs/transcript_full.jsonl","workspacePaths":["/private/tmp/tool-library/project"]}
AGY_EOF
      ;;
  esac | sed "s|/private/tmp/tool-library/project|$SB_WORK|g"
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
#   (a) an edit with no hat: refused; (b) with a hat: allowed; (c) an edit of the hat file itself: allowed; (sub) Antigravity's sub-agent is told that a leg declares no hat;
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
  local r p w e
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-message.sh" ] || { cf "scripts/hooks/agent-message.sh is not in the shipped tree or not executable"; finish "an edit with no hat is refused under Codex and Antigravity, in each one's own form"; return; }
  _am_setup; w="$SB_WORK"
  for r in jq awk; do
    AM_ENV=""; [ "$r" = jq ] || AM_ENV="KIT_JSON_NO_JQ=1"
    rm -f "$AM_HAT"
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit)"; _am_refused "a-antigravity/$r" antigravity
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit-sub)"; _am_refused "sub/$r" antigravity
    case "$AM_OUT" in *"you are a dispatched leg"*) : ;; *) cf "(sub/$r) a sub-agent is told to write the hat file" ;; esac
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | sed 's|"Path":|"TargetFile":|')"; _am_refused "a-target/$r" antigravity
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c1 '*** Begin Patch\n*** Add File: notes/one.txt\n+one\n*** End Patch')"; _am_refused "a-codex/$r" codex
    _am claude require-role.sh <<< "{\"session_id\":\"s\",\"cwd\":\"$w\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$w/x.txt\"}}"; _am_refused "a-claude/$r" claude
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
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | awk -v e="$(printf '%s' "$e" | sed 's/\\/\\\\/g')" '{ i = index($0, "notes/one.txt\"},"); print substr($0, 1, i - 1) e substr($0, i + 13) }')"; _am_refused "f-antigravity/$r" antigravity
    case "$(printf '%s' "$AM_OUT" | kit_json_get reason)" in *'notes/a b "q" é.txt'*) : ;; *) cf "(f-antigravity/$r) the refusal does not name the file: $(printf '%s' "$AM_OUT" | cut -c1-300)" ;; esac
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | sed 's|"Content":"one"|"Content":"{\\"Path\\":\\"/elsewhere/x\\"}"|')"; _am_refused "g-antigravity/$r" antigravity
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | sed 's|"Content":"one"|"Content":"one","Meta":{"Path":"/elsewhere/x"}|; s|"toolCall":|"Path":"/elsewhere/y","toolCall":|')"; _am_refused "g2/$r" antigravity
    AM_RC=0; AM_ERR="$(printf '{"tool_input":{"content":"\\"file_path\\": \\"/elsewhere/x\\"","file_path":"%s/x.txt"}}' "$w" | env -u CLAUDE_PROJECT_DIR ${AM_ENV:+"$AM_ENV"} "$w/scripts/hooks/require-role.sh" 2>&1)" || AM_RC=$?
    _am_refused "g-claude/$r" claude
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | cut -c1-900)"; _am_allowed "h-cut/$r" antigravity unread
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | sed 's/}$//')"; _am_allowed "h-cut2/$r" antigravity unread
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c7 'no patch')"; _am_allowed "h-nofile/$r" codex unread
    _am someagent require-role.sh <<< '{}'; _am_allowed "h-agent/$r" someagent unread
    mkdir -p "$SB_TMP/other/scripts/lib"; cp "$w/scripts/lib/hat-file.sh" "$SB_TMP/other/scripts/lib/"
    AM_ERR="$(_am_typed_codex PreToolUse apply_patch c8 '*** Begin Patch\n*** Add File: one.txt\n+x\n*** End Patch' | env CLAUDE_PROJECT_DIR="$SB_TMP/other" ${AM_ENV:+"$AM_ENV"} "$w/scripts/hooks/agent-message.sh" codex require-role.sh 2>&1)"; AM_RC=$?
    _am_refused "i/$r" codex
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c9 "*** Begin Patch\\n*** Add File: $(_sandbox_hat_file)\\n+Dev X\\n*** End Patch")"; _am_allowed "c-codex/$r" codex
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit | sed "s|notes/one.txt\"},|$(_sandbox_hat_file)\"},|")"; _am_allowed "c-antigravity/$r" antigravity
    printf 'Dev X\n' > "$AM_HAT"
    _am antigravity require-role.sh <<< "$(_am_recorded pre-edit)"; _am_allowed "b-antigravity/$r" antigravity
    _am codex require-role.sh <<< "$(_am_typed_codex PreToolUse apply_patch c1 '*** Begin Patch\n*** Add File: notes/one.txt\n+one\n*** End Patch')"; _am_allowed "b-codex/$r" codex
  done
  AM_ENV=""
  finish "an edit with no hat is refused under Codex (typed messages) and Antigravity (recorded ones), in each one's own form, with jq and without: every file a patch names is judged, a key inside a file's text is not a path, and a message that cannot be read is allowed with one line and a mark"
  teardown
}

# =============================================================================
# CASE — A COMMIT UNDER CODEX AND ANTIGRAVITY IS RECORDED TO ITS SESSION AND ITS SUB-AGENT, AND A SUB-AGENT'S START CLEARS NO HAT.
#   (a) Antigravity's session commits: `main` in the ROOT conversation; (b) its sub-agent: that conversation's id in the same session; (c), (d) the same for Codex; each with jq and without;
#   (g) Codex started from a Claude session's shell, so that its commits carry Claude's variable, with its own beside it (g2) or alone: each commit is recorded to the Codex session that made it, and (g3) another Codex session's, seen
#       appear in this one's call, is not; (g4) as (g2), where the hook can read its own process and the commit's record holds none; (h) two such Codex sessions, code and verdict: lands; (h2) one: refused qa-verdict-same-agent;
#   (n) code by Claude, and the verdict by a Codex session with no process in its record, made while a call of that Claude runs: Claude does not claim it, and it lands, with Codex's hooks on, (n2) off, and (n3) where Claude's own
#       process cannot be told either;
#   (m) the messages the reader once lost, each on a commit: half an emoji, a raw control character or line break in the command's output, and a message cut off after both ids: recorded;
#   (e) Antigravity's session start clears the hat and answers in JSON with the board's report in it; (f) its sub-agent's start keeps the seat's hat and says nothing.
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
  local AM_PS="" r n=0 row agent pre post want got sha root="00000001-0000-4000-8000-000000000001" sub="00000002-0000-4000-8000-000000000002"
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-message.sh" ] || { cf "scripts/hooks/agent-message.sh is not in the shipped tree or not executable"; finish "a commit under Codex and Antigravity is recorded to its session and its sub-agent"; return; }
  _am_setup; publish_sandbox; rm -f "$AM_HAT"
  for r in jq awk; do
    AM_ENV=""; [ "$r" = jq ] || AM_ENV="KIT_JSON_NO_JQ=1"
    for row in a b c d; do
      n=$((n + 1))
      case "$row" in
        a) agent=antigravity; pre="$(_am_recorded pre-command)"; post="$(_am_recorded post-command)"; want="agent=main session=$root" ;;
        b) agent=antigravity; pre="$(_am_recorded pre-command-sub)"; post="$(_am_recorded post-command-sub)"; want="agent=$sub session=$root" ;;
        c) agent=codex; pre="$(_am_typed_codex PreToolUse Bash "call_$n" 'git commit -m x')"; post="$(_am_typed_codex PostToolUse Bash "call_$n" 'git commit -m x')"; want="agent=main session=codex-s1" ;;
        d) agent=codex; pre="$(_am_typed_codex PreToolUse Bash "call_$n" 'git commit -m x' codex-leg)"; post="$(_am_typed_codex PostToolUse Bash "call_$n" 'git commit -m x' codex-leg)"; want="agent=codex-leg session=codex-s1" ;;
      esac
      _am "$agent" agent-record.sh pre <<< "$pre"; _am_allowed "$row-pre/$r" "$agent"
      got="$( cd "$SB_WORK" && _ar_commit "am-$n.txt" "[Dev] $row $r" 2>&1 )" || _control_did_not_run "commit in the call of row $row/$r: $(printf '%s' "$got" | tail -3 | tr '\n' '|')"
      _am "$agent" agent-record.sh post <<< "$post"; _am_allowed "$row-post/$r" "$agent"
      sha="$(git -C "$SB_WORK" rev-parse HEAD)"; got="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent/$sha" 2>/dev/null)"
      [ "$got" = "$want" ] || cf "($row/$r) the commit is recorded [$got], want [$want]"
    done
    printf 'Dev X\n' > "$AM_HAT"
    _am antigravity session-start.sh <<< "$(_am_recorded start-sub)"; _am_allowed "f/$r" antigravity
    [ -s "$AM_HAT" ] || cf "(f/$r) a sub-agent's start cleared the hat of the session that started it"
    _am antigravity session-start.sh <<< "$(_am_recorded start)"
    [ ! -e "$AM_HAT" ] || cf "(e/$r) a session's start kept the last one's hat"
    case "$AM_RC:$AM_OUT" in '0:{"injectSteps":[{"systemMessage":{"systemMessage":"'*"cleared the hat"*'"}}]}') : ;; *) cf "(e/$r) the start's report is not in the form Antigravity reads: status $AM_RC [$(printf '%s' "$AM_OUT" | cut -c1-200)]" ;; esac
    printf '%s' "$AM_OUT" | kit_json_get x >/dev/null || cf "(e/$r) the answer is not whole JSON"
  done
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
  for got in 'x\ud83d' $'x\001' $'x\ny' cut; do for r in jq awk; do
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
  finish "a commit under Codex (typed messages) and Antigravity (recorded ones) is recorded to its session and its sub-agent, with jq and without; Antigravity's session start answers in JSON, and its sub-agent's start clears no hat"
}

# =============================================================================
# CASE — AN UNATTENDED SESSION OF CODEX OR ANTIGRAVITY IS HELD TO THE PROFILE'S DENY LIST, AND AN ATTENDED ONE IS NOT.
#   (a) each `Bash(…)` and `Edit(…)` rule of the shipped deny list, taken from the file and made into a call: refused, in each agent's own form; (b) each command of the allow list, made the same way: allowed;
#   (c) a denied command behind another (`&&`, `;`, a new line): refused; a denied text inside a file an edit writes: allowed; (d) without KIT_UNATTENDED=1: nothing is refused; (e) `BypassSandbox: true`: refused, and
#   the same words inside a command's text: allowed; (f) the project's own copy of the profile is the one read; (g) a profile with no list that can be read: refused, and it says so;
#   (h) Codex's stop on a question (typed): blocked once, in the form it reads, and only unattended; a stop on a statement: allowed; Antigravity's (recorded shape): allowed, with a line that says it holds no reply;
#   (i) `agent-setup.sh --unattended`: the launch line of each agent, nothing written, and with no KIT_SESSION_ID in it, which would name an agent's sub-agents as one.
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
  _am_setup; mkdir -p "$SB_WORK/.claude"; cp "$REAL_REPO_ROOT/.claude/settings.unattended.json.example" "$SB_WORK/.claude/"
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
    AM_ENV=""; _ur_call "$a" 'git push --force'; _ur_passed "d" "$a"; _ur_edit "$a" scripts/config.sh; _ur_passed "d: edit" "$a"; AM_ENV="KIT_UNATTENDED=1"
  done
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
  # (f), (g): the project's own copy, then one with nothing to read
  sed 's/"Bash(git push --force:\*)"/"Bash(make deploy:*)"/' "$SB_WORK/.claude/settings.unattended.json.example" > "$SB_WORK/.claude/settings.unattended.json"
  _ur_call codex 'make deploy now'; _ur_refused f codex
  printf '{}\n' > "$SB_WORK/.claude/settings.unattended.json"; _ur_call codex 'git status'; _ur_refused g codex
  rm -f "$SB_WORK/.claude/settings.unattended.json"
  # (i)
  mkdir -p "$SB_WORK/process/templates"; cp "$REAL_REPO_ROOT/process/templates/AGENT.template.md" "$SB_WORK/process/templates/"
  x="$(git -C "$SB_WORK" status --porcelain)"
  for a in 'claude:claude -p' 'codex:KIT_UNATTENDED=1 codex exec' 'antigravity:KIT_UNATTENDED=1 agy -p'; do
    out="$( cd "$SB_WORK" && ./scripts/agent-setup.sh --unattended "${a%%:*}" 2>&1 )" || cf "(i) ${a%%:*}: exited non-zero: $out"
    case "$out" in "${a#*:}"*) : ;; *) cf "(i) ${a%%:*}: does not open with '${a#*:}': $(printf '%s' "$out" | head -n 1)" ;; esac
    case "$out" in *KIT_SESSION_ID*) cf "(i) ${a%%:*}: the launch line sets KIT_SESSION_ID" ;; esac
  done
  [ "$(git -C "$SB_WORK" status --porcelain)" = "$x" ] || cf "(i) --unattended wrote a file"
  finish "$L"
  teardown
}
