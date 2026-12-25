#!/usr/bin/env bash
# KIT-CLASS: KIT — SessionStart hook; clears the hat file. See process/EXTRACTION.md.
# SessionStart hook. The harness calls it bare: it ignores its arguments, so `--help` runs it (clearing the hat file).
#
# Wired by scripts/agent-setup.sh (Claude Code: hooks.SessionStart of
# .claude/settings.json). On every session start the harness runs this and adds our stdout to the
# new session's context. Two jobs:
#   1. Clear the hat file (path: scripts/lib/hat-file.sh) so each NEW session must RE-CONFIRM its hat
#      (require-role.sh then blocks repo mutations until the new hat is declared). The harness fires this hook
#      again when a session resumes and after it compacts; the payload's `source` says which start it is
#      (startup, resume, clear, compact, fork), and a resume or a compaction is the SAME session, still wearing
#      its hat, so those two keep the file. Anything else, or no payload at all, clears it. Clearing a declaration
#      that held a role prints one line saying so: the file is one per checkout, and this hook cannot tell a second
#      session started beside a live one from a successor, so the line is how a live session's loss is seen.
#   2. Run scripts/check-board.sh so the NEW session opens with last session's
#      board-drift misses (unlogged moves, over-threshold columns, id collisions)
#      in context — the drift check paired with the freshness clear.
#
# FAIL-SOFT: a hook must never block a session start, so every step is best-effort
# and we always exit 0.
set -uo pipefail
unset CDPATH

# scripts/hooks/session-start.sh → repo root is two levels up. Prefer the harness's
# CLAUDE_PROJECT_DIR when present.
ROOT="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$ROOT" ]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd || true)"
fi

# 1. Freshness — clear the declared hat. The path is the one lib's; with no lib there is no path
#    to clear, and the hook never blocks a session start. The payload is one line of JSON on stdin; a terminal,
#    an empty stdin or a payload with no `source` reads as a fresh start, and the read waits at most two seconds.
_payload=""
if [ ! -t 0 ]; then IFS= read -r -t 2 _payload 2>/dev/null || true; fi
_source=""
# shellcheck source=../lib/hook-json.sh
if . "$(dirname "${BASH_SOURCE[0]:-$0}")/../lib/hook-json.sh" 2>/dev/null; then _source="$(printf '%s' "$_payload" | kit_json_get source)"; fi
# shellcheck source=../lib/hat-file.sh
if [ -r "$ROOT/scripts/lib/hat-file.sh" ]; then
  . "$ROOT/scripts/lib/hat-file.sh"
  case "$_source" in
    resume|compact) : ;;   # the same session, still wearing its hat
    *) if [ -n "${KIT_HAT_FILE_REL:-}" ]; then
         _hat="$ROOT/$KIT_HAT_FILE_REL"; _was=""; _age=""
         [ -r "$_hat" ] && _was="$(sed -n '/[^[:space:]]/{p;q;}' "$_hat" 2>/dev/null | tr -d '\r' | cut -c1-80)"
         if [ -n "$_was" ]; then
           _m="$(date -r "$_hat" +%s 2>/dev/null)"; _n="$(date +%s 2>/dev/null)"
           case "$_m:$_n" in :*|*:|*[!0-9:]*) ;; *) _s=$((_n - _m))   # a future-dated file has no age to print
             if [ "$_s" -lt 0 ]; then :; elif [ "$_s" -lt 120 ]; then _age=" ${_s} s ago"; elif [ "$_s" -lt 7200 ]; then _age=" $((_s / 60)) min ago"; else _age=" $((_s / 3600)) h ago"; fi ;; esac
         fi
         rm -f "$_hat" 2>/dev/null
         # While scripts/agent-check.sh is under way (its folder is there), a start that leaves no hat leaves one line for it.
         [ -e "$_hat" ] || [ ! -d "$ROOT/.kit/agent-check" ] || printf '%s\n' "${_source:-start}" 2>/dev/null >> "$ROOT/.kit/agent-check/hat-cleared" || :
         [ -z "$_was" ] || printf '%s\n' "Note: this session's start cleared the hat \`$_was\` declared in $KIT_HAT_FILE_REL${_age}. If the session that declared it is still live in this checkout, it has lost its hat: run concurrent sessions in a worktree each (git worktree add), whose hat file is its own (process/contracts/role-gate.md § 2)."
       fi ;;
  esac
fi

# 2. Board drift — surface it into context (stdout is added to the session).
# Every session reads this report before its first edit, and the harness cuts a hook's stdout to a short preview above
# roughly 10,000 bytes, so the report is printed whole only up to OUT_BUDGET. Past it the hook prints, in report order:
# the heading of every arm that has a finding, with its finding lines (every `⚠` line, the graduation arm's `hooks:` and
# `→ graduation` lines, every `↳ …` status line) until OUT_BUDGET bytes of them are printed; the report's own
# `── no findings, folded` line; ONE line, `✓ clean:`, naming each other arm that ran and has none; ONE line, `not run:`,
# naming each arm that says it did not run (check-board.sh keeps such an arm out of its fold, and so does the hook: an arm
# that did not run found nothing and is not clean); the verdict; and, if a finding was cut or a repeated one dropped, a last
# line that is never cut and says how many (`<N> finding(s) not shown — ./scripts/check-board.sh --full prints all of
# them`), so a report that hides a finding always says so. The budget bounds the finding lines only: the heading of an arm
# with a finding, the clean and not-run lines, the verdict and the not-shown line are never cut. When no finding was cut,
# the body of each `[+name]` arm that is neither clean nor not run is kept too (a module's or an adopter's arm signals a
# finding in its own words; the body of an arm that printed a status line is kept from that line backwards, newest first,
# because an arm prints its findings last and its status line after them, and a section cut short says so).
# check-board.sh prints its findings first, so the cut falls on the quiet end of the report.
# SKIP_RE is check-board.sh's own wording for an arm that did not run (its fold reads it); the case holds the two equal.
OUT_BUDGET=2000
SKIP_RE='DID NOT RUN|did not run|skipped|not measured'
if [ -x "$ROOT/scripts/check-board.sh" ]; then
  REPORT="$("$ROOT/scripts/check-board.sh" 2>&1 || true)"
  if [ "$(printf '%s\n' "$REPORT" | LC_ALL=C wc -c | tr -d ' ')" -le "$OUT_BUDGET" ]; then
    printf '%s\n' "$REPORT"
  else
    VERDICT="$(printf '%s\n' "$REPORT" | LC_ALL=C grep -E '^── board-drift:' | tail -1)"
    VNC=1; case "$VERDICT" in "── board-drift: clean"*) VNC=0 ;; esac
    BODY="$(printf '%s\n' "$REPORT" | LC_ALL=C grep -vE '^── board-drift:' \
      | LC_ALL=C awk -v room="$OUT_BUDGET" -v SK="$SKIP_RE" -v vnc="$VNC" '
          function add(kd, t) {
            if (kd != "O") { if (t in seen) { if (kd == "F") dup++; return 0 } seen[t] = 1 }
            k++; txt[k] = t; kind[k] = kd; secof[k] = sec; return 1
          }
          function arm_start(isplus, t) {
            plus = isplus; narm++; arm = narm; sec = 0
            if (isplus) { nsec++; sec = nsec; armsec[arm] = sec }
            if (t ~ SK) skipA[arm] = 1
            if (t ~ /✓/) okA[arm] = 1
            if (add("H", t)) hk[arm] = k
          }
          /^[[:space:]]*$/ { next }
          /^── no findings, folded/ { plus = 0; sec = 0; arm = 0; add("Z", $0); next }
          /^\[\+[A-Za-z0-9._-]+\]/ { arm_start(1, $0); next }
          /^\[[a-z][0-9]*\]/ { arm_start(0, $0); next }
          arm { if ($0 ~ SK) skipA[arm] = 1; if ($0 ~ /drift-acknowledged:/) ackA[arm] = 1; if ($0 ~ /✓/) okA[arm] = 1; else otherA[arm] = 1 }
          /⚠/ || /^[[:space:]]*(hooks:|→ graduation|↳ )/ { nF++; add("F", $0); if ($0 ~ /↳/ && sec) st[sec] = k; if (arm) hasF[arm] = 1; next }
          plus { add("O", $0) }
          END {
            marker = "      … (lines of this arm not shown; run scripts/check-board.sh --full)"
            rest = room; cut = 0; full = 0
            for (j = 1; j <= k; j++) if (kind[j] == "F") {
              if (!full && rest >= length(txt[j]) + 1) { keep[j] = 1; rest -= length(txt[j]) + 1 }
              else { full = 1; cut++ }
            }
            # an arm with no finding is CLEAN only as check-board.sh would fold it: it ran (no skip wording), holds no
            # acknowledged commit, a [+name] arm says only ✓, and a verdict that is not clean has a finding somewhere above
            for (a = 1; a <= narm; a++) if (hk[a] && !hasF[a]) {
              id = txt[hk[a]]; sub(/\].*/, "]", id); hide = 0
              if (skipA[a]) { if (!(id in nr)) { nr[id] = 1; notrun = notrun " " id }; hide = 1 }
              else if (!ackA[a] && !(vnc && nF == 0) && (!armsec[a] || (okA[a] && !otherA[a]))) { if (!(id in cl)) { cl[id] = 1; clean = clean " " id }; hide = 1 }
              if (hide) { ishid[hk[a]] = 1; if (armsec[a]) hidesec[armsec[a]] = 1 }
            }
            if (cut) rest = 0
            else {
              for (j = 1; j <= k; j++) if (kind[j] == "O" && !hidesec[secof[j]]) hasO[secof[j]] = 1
              for (s in hasO) rest -= length(marker) + 1
              for (pass = 1; pass <= 2; pass++) for (s = 1; s <= nsec; s++) if (st[s] && !hidesec[s]) {
                if (pass == 1) pos[s] = st[s] - 1
                got = 0
                for (j = pos[s]; j >= 1 && secof[j] == s; j--) {
                  if (kind[j] != "O") continue
                  if (rest < length(txt[j]) + 1) { pos[s] = 0; break }
                  keep[j] = 1; rest -= length(txt[j]) + 1; pos[s] = j - 1
                  if (pass == 1 && ++got >= 8) break
                }
              }
              for (s = 1; s <= nsec; s++) if (!st[s] && !hidesec[s]) {
                for (j = 1; j <= k; j++) {
                  if (secof[j] != s || kind[j] != "O") continue
                  if (rest < length(txt[j]) + 1) break
                  keep[j] = 1; rest -= length(txt[j]) + 1
                }
              }
            }
            for (j = 1; j <= k; j++) {
              if (kind[j] == "Z" || (kind[j] == "H" && !ishid[j]) || keep[j]) { print txt[j]; continue }
              if (kind[j] == "O" && !hidesec[secof[j]] && !said[secof[j]]) { said[secof[j]] = 1; print marker }
            }
            if (clean != "") print "✓ clean:" clean
            if (notrun != "") print "not run:" notrun
            printf "MISS %d\n", cut + dup
          }' || true)"
    LASTL="$(printf '%s\n' "$BODY" | tail -1)"
    MISS="${LASTL#MISS }"
    case "$MISS" in ''|*[!0-9]*) MISS=0 ;; esac
    if [ "$MISS" -gt 0 ]; then
      printf '%s\n' "── check-board.sh: the report is over this hook's output budget, so finding lines are cut to fit; an arm with a finding keeps its heading, the arms with none are one line, and ./scripts/check-board.sh --full prints all of it:"
    else
      printf '%s\n' "── check-board.sh: the report is over this hook's output budget, so the arms with no finding are one line; ./scripts/check-board.sh --full prints all of it:"
    fi
    printf '%s\n' "$BODY" | sed '$d'
    printf '%s\n' "$VERDICT"
    [ "$MISS" -eq 0 ] || printf '%d finding(s) not shown — ./scripts/check-board.sh --full prints all of them\n' "$MISS"
  fi
fi

exit 0
