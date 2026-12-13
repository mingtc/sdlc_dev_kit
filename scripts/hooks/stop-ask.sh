#!/usr/bin/env bash
# KIT-CLASS: KIT — the unattended Stop hook; blocks a turn ending on an unaddressed question, and a stop after a refused call.
# See process/EXTRACTION.md.
#
# Wired only in .claude/settings.unattended.json.example (hooks.Stop): on an unattended launch a
# turn that ends on a question has nobody to answer it (process/doctrine/orchestration.md § A.5's
# unattended corollary), and a call the harness refuses reads, to the model, as "stop and ask the
# user", which nobody is there to do. The harness passes the Stop event as JSON on stdin; exit 0 with
# empty stdout lets the stop proceed, and exit 0 with {"decision":"block","reason":"<text>"} on stdout
# blocks it — <text> becomes the session's next prompt. Two arms, judged in this order:
#
#   a harness permission denial of this turn, newer than the last Stop block → block, naming the route.
#   stop_hook_active true                          → allow (the question arm's loop guard: this stop was already blocked once).
#   a sentence in the final paragraph ends on ?    → block once, naming scripts/ask.sh (the full-width ？, U+FF1F, counts as ?).
#   anything else                                  → allow.
#
# THE DENIAL ARM runs first and whether or not stop_hook_active is true, because its loop guard is read
# from the transcript, not from that flag. What it reads, and nothing else (it never reads the harness's
# prose, which differs by version and mode):
#   KEY      a transcript row (one JSON object per line) that holds, UNESCAPED, "type":"user",
#            "permissionDecision":{ and, INSIDE that object (up to its first "}"; the object is flat),
#            "decision":"reject" and "source":"config" (an accepted call's row holds the same object with
#            "decision":"accept", so the decision is what tells them apart); a PreToolUse hook's deny, such as the role gate's, is written with the same decision but
#            "source":"hook", and names its own route, so it is not this arm's). NOT "toolDenialKind": a call a
#            path deny rule refused (an Edit, Write or Read of a denied file) is written with the same object
#            and no toolDenialKind, so a key on that field never saw one,
#            and, in the transcript_path file when the payload has a prompt_id, "promptId":"<that id>"
#            (a leg's row carries the promptId of the turn that dispatched it, and a Workflow's legs run on
#            after that turn ends, so a leg's row is judged by NEWER alone). NEVER is_error alone:
#            "type":"api-request-blob" rows replay the same is_error tool_result blocks with no
#            permissionDecision, so is_error counts one refusal several times. A tool result that merely
#            quotes the key sits inside a JSON string, where every quote is escaped (\"), so it never matches.
#   WHERE    the payload's transcript_path (the session's own calls), and, because a dispatched leg's
#            denial is NOT in that file, ${transcript_path%.jsonl}/subagents/agent-*.jsonl (an Agent's leg)
#            and ${transcript_path%.jsonl}/subagents/workflows/*/agent-*.jsonl (a Workflow's legs; the
#            journal.jsonl beside them is the Workflow's own record, not a leg's, and is not read).
#   NEWER    a denial row whose "timestamp" is STRICTLY LATER than the latest Stop hook_blocking_error
#            attachment ("type":"attachment" holding "type":"hook_blocking_error" and "hookName":"Stop";
#            ANY Stop hook's block counts, this one's included) in the transcript_path file; with no such
#            attachment every denial is new. So it blocks again after a NEW refusal and never twice for the
#            same one, with no state file. Timestamps are the harness's ISO strings and compare as text.
#   FAILURE  a transcript_path that is absent from the payload, missing or unreadable, or a payload that
#            cannot be read, ALLOWS this arm (the question arm still judges) and prints ONE line on stderr
#            saying why: a parsing defect never holds a session open. So does a guard it cannot read: a Stop
#            block row with no timestamp, or stop_hook_active true with no Stop block in the transcript (the
#            block the flag proves is not where this arm looks, so it would re-block the same refusal forever).
# The reason lists no allowed commands (the profile is their one home) but the live run's one script, the refusal
# no rewritten spelling gets past (process/contracts/stop-ask.md § 2): it says the refusal covers that
# spelling only however the harness words it (each call is judged on its own; a live replay read the harness's
# "Permission to use Bash has been denied" as all of Bash and stopped), that the next step's own command is not
# a workaround, that a refused Edit, Write or Read covers the file, not the spelling, so the file is not reached with another
# tool and a card that needs it files that and parks,
# not to repeat the refused command (a live replay repeated it and was refused again),
# to run the command the skill gives as written, one per call, to read files with the
# Read tool, and to carry on. Each block follows a refusal the session has not yet been told about, so the
# arm cannot loop on its own; the session's turn and budget caps bound a session that keeps being refused.
#
# THE QUESTION ARM judges only the ENDING: the final paragraph (the last run of non-blank lines), after un-escaping
# and with fenced code blocks and inline code spans removed. A sentence ends on "?" (or on the full-width
# "？", U+FF1F, which a reply in Chinese or Japanese ends a question on) when the mark is
# followed by closing emphasis, quotes or brackets and then whitespace or the paragraph's end, so a
# "?" in a URL or in code never counts. A question in an earlier paragraph does not block, and a
# request with no "?" ("say so if you want it", "please confirm") is not caught. POSIX tools only
# (no jq); a payload it cannot parse reads as allow, so a parsing defect never holds a session open.
#
# WHAT IT CANNOT SEE. It runs only at a Stop, so a leg's refusal that comes after the session's last Stop (a
# Workflow's legs run on after the turn that dispatched them, and NEWER judges them only at a later Stop) meets no
# block: no Stop runs again. The orchestrate skill's last turn waits for its legs for that reason
# (process/doctrine/orchestration.md § A.5). And a call the harness records as user-rejected
# ("toolDenialKind":"user-rejected", seen when a session ended under a leg's running call) carries no
# permissionDecision object, so the denial arm's KEY never matches it.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"

# Extract a top-level JSON string field's value, RAW (still JSON-escaped) — scans char by char
# so an escaped quote inside the string never reads as the string's end.
_json_str_field() {
  local key="$1"
  printf '%s' "$payload" | awk -v key="$key" '
    {
      idx = index($0, key)
      if (idx == 0) { next }
      rest = substr($0, idx + length(key))
      sub(/^[ \t]*:[ \t]*/, "", rest)
      if (substr(rest, 1, 1) != "\"") { next }
      rest = substr(rest, 2)
      out = ""; i = 1; n = length(rest)
      while (i <= n) {
        c = substr(rest, i, 1)
        if (c == "\\") { out = out c substr(rest, i + 1, 1); i += 2; continue }
        if (c == "\"") { print out; found = 1; exit }
        out = out c; i++
      }
    }
    END { if (!found) exit 1 }
  '
}

# Extract a top-level JSON boolean field's value ("true"/"false"), empty if absent/unparsed.
_json_bool_field() {
  local key="$1"
  printf '%s' "$payload" | awk -v key="$key" '
    {
      idx = index($0, key)
      if (idx == 0) next
      rest = substr($0, idx + length(key))
      sub(/^[ \t]*:[ \t]*/, "", rest)
      if (rest ~ /^true/)  { print "true";  found = 1; exit }
      if (rest ~ /^false/) { print "false"; found = 1; exit }
    }
    END { if (!found) exit 1 }
  '
}

# ── ARM 1 — a harness permission denial this turn has not been told about. Judged BEFORE the question arm's
# loop guard: a refusal after a block is a new fact, and stop_hook_active says nothing about it.
_note() { printf 'stop-ask.sh: %s\n' "$1" >&2; }

# The scanners below run with LC_ALL=C: the rows are bytes, and the timestamps compare as text.
# _denial_is_new — exit 0 when a denial row of this turn is newer than the last Stop block; 1 when none is;
# 2 when the transcript could not be read (one stderr line says why).
_denial_is_new() {
  local tp pid since f hit active
  tp="$(_json_str_field '"transcript_path"' 2>/dev/null)" || tp=""
  if [ -z "$tp" ]; then _note "no transcript_path in the Stop payload; the denial arm did not run"; return 2; fi
  tp="$(printf '%s' "$tp" | sed -e 's/\\\//\//g' -e 's/\\\\/\\/g')"
  if [ ! -f "$tp" ] || [ ! -r "$tp" ]; then _note "transcript_path is missing or unreadable ($tp); the denial arm did not run"; return 2; fi
  pid="$(_json_str_field '"prompt_id"' 2>/dev/null || true)"
  active="$(_json_bool_field '"stop_hook_active"' 2>/dev/null || true)"
  since="$(LC_ALL=C awk '
    function stamp(s,   i, r) { i = index(s, "\"timestamp\":\""); if (!i) return ""; r = substr(s, i + 13); return substr(r, 1, index(r, "\"") - 1) }
    index($0, "\"type\":\"attachment\"") && index($0, "\"type\":\"hook_blocking_error\"") && index($0, "\"hookName\":\"Stop\"") {
      t = stamp($0); if (t == "") blind = 1; else if ((t "") > (m "")) m = t }
    END { if (blind) print "BLIND"; else print m }' "$tp")" || { _note "could not read $tp; the denial arm did not run"; return 2; }
  # BLIND: the loop guard reads the block's trace, so a trace it cannot date, or a block the flag proves but the
  # transcript does not show (a harness that renamed the attachment), would re-block the same refusal at every stop.
  if [ "$since" = "BLIND" ]; then _note "a Stop block in $tp has no timestamp; the denial arm did not run"; return 2; fi
  if [ -z "$since" ] && [ "$active" = "true" ]; then _note "stop_hook_active is true but $tp shows no Stop block; the denial arm did not run"; return 2; fi
  set -- "$tp"
  for f in "${tp%.jsonl}"/subagents/agent-*.jsonl "${tp%.jsonl}"/subagents/workflows/*/agent-*.jsonl; do
    if [ -f "$f" ] && [ -r "$f" ]; then set -- "$@" "$f"; fi
  done
  # The main file is named through the environment, which awk does not un-escape as it does a -v value.
  hit="$(STOP_ASK_MAIN="$tp" LC_ALL=C awk -v pid="$pid" -v since="$since" '
    function stamp(s,   i, r) { i = index(s, "\"timestamp\":\""); if (!i) return ""; r = substr(s, i + 13); return substr(r, 1, index(r, "\"") - 1) }
    index($0, "\"type\":\"user\"") == 0 { next }
    { o = index($0, "\"permissionDecision\":{"); if (o == 0) next; obj = substr($0, o); obj = substr(obj, 1, index(obj, "}")) }
    index(obj, "\"decision\":\"reject\"") == 0 || index(obj, "\"source\":\"config\"") == 0 { next }
    pid != "" && FILENAME == ENVIRON["STOP_ASK_MAIN"] && index($0, "\"promptId\":\"" pid "\"") == 0 { next }
    { t = stamp($0); if (since == "" || (t "") > (since "")) { print "1"; exit } }' "$@")" || { _note "could not read the transcript or a leg's file under ${tp%.jsonl}; the denial arm did not run"; return 2; }
  [ "$hit" = "1" ]
}

if _denial_is_new; then
  # The reason is embedded in JSON unescaped, so it must hold no double quote and no backslash.
  denial_reason="A tool call was refused by the harness (this session's, or a leg's it dispatched). However the refusal is worded, it covers that spelling only, never the session or the work: each call is judged on its own, a command this project's unattended profile allows still runs, and running the next step's own command is not a workaround. A refused Edit, Write or Read of a file is the exception: the refusal covers the file, so do not reach it with another tool; if the work needs that file, file the need with scripts/ask.sh and park the card. The refusal is not a reason to stop or to wait for anyone: nobody is here to decide. Do not repeat the refused command: the same spelling is refused again. Run the command the skill or role doc gives, exactly as written, one command per call (for example printenv KIT_UNATTENDED reads the unattended flag; do not join it to another command, wrap it in echo or add a prefix), read files with the Read tool, and carry on with the board. If the refused step was not essential, take the next step without it. A live run of the service has one allowed spelling, ./scripts/run-it.sh: if it is missing or cannot do this run, file the command the run needs with scripts/ask.sh, for whoever owns the unattended profile to allow, and park the card."
  printf '{"decision":"block","reason":"%s"}' "$denial_reason"
  exit 0
fi

# ── ALLOW #1 — the question arm's loop guard. FIRST of the question arm + unconditional.
stop_hook_active="$(_json_bool_field '"stop_hook_active"' 2>/dev/null || true)"
if [ "$stop_hook_active" = "true" ]; then
  exit 0
fi

last_msg="$(_json_str_field '"last_assistant_message"' 2>/dev/null || true)"

# ── ALLOW #2 — no message to judge (field absent, or the harness sent an empty string).
if [ -z "$last_msg" ]; then
  exit 0
fi

# Un-escape \n, \t, \", \\ so the message reads as the lines the model wrote, drop fenced code
# blocks and inline code spans (a "?" inside code is not a question), then take the final
# paragraph: the last run of non-blank lines.
final_para="$(
  printf '%s' "$last_msg" | awk '
    {
      s = $0; out = ""; i = 1; n = length(s)
      while (i <= n) {
        c = substr(s, i, 1)
        if (c == "\\") {
          d = substr(s, i + 1, 1)
          if (d == "n")      { out = out "\n"; i += 2; continue }
          if (d == "t")      { out = out "\t"; i += 2; continue }
          if (d == "\"")     { out = out "\""; i += 2; continue }
          if (d == "\\")     { out = out "\\"; i += 2; continue }
          out = out d; i += 2; continue
        }
        out = out c; i++
      }
      print out
    }
  ' | awk '
    /^[ \t]*(```|~~~)/ { infence = !infence; if (para != "") { last = para; para = "" }; next }
    infence            { next }
    {
      gsub(/`[^`]*`/, "")
      if ($0 ~ /^[ \t]*$/) { if (para != "") { last = para; para = "" }; next }
      para = (para == "" ? $0 : para "\n" $0)
    }
    END { if (para != "") last = para; print last }
  '
)"

# A sentence ends on "?" (or the full-width "？", U+FF1F: a literal alternative, so it reads the same
# in a UTF-8 and in the C locale) when the mark is followed by closing emphasis, quote or bracket
# characters and then whitespace or the end of the paragraph. Chinese and Japanese put no space after a
# sentence and close a quotation with a corner bracket, so the full-width mark alone also ends one when
# what follows it (after any closing mark, ASCII or CJK) is not an ASCII letter, digit or punctuation
# mark: a "？" before an ASCII letter (a URL's query) is still not read. The second test runs in the C
# locale, where bytes of a multibyte character are neither alphanumeric nor punctuation.
if ! grep -Eq -- '(\?|？)[])*_"'"'"']*([[:space:]]|$)' <<< "$final_para" \
   && ! LC_ALL=C grep -Eq -- '？([])*_"'"'"']|」|』|）|】|》|”|’)*([^[:alnum:][:punct:]]|$)' <<< "$final_para"; then
  exit 0                 # no sentence in the final paragraph asks — ALLOW
fi

# ── BLOCK ONCE. The reason is embedded in JSON unescaped, so it must hold no double quote.
reason="This turn ended on a question with no one here to answer it (an unattended launch). File it with scripts/ask.sh --role <the role you are acting as, never the principal's> then the question, --default <working default>, and continue under that default, or state the next action and take it. If you already filed this question, or answered it yourself, say so in plain words and continue. Do not end the turn on an unaddressed question again."
printf '{"decision":"block","reason":"%s"}' "$reason"
exit 0
