#!/usr/bin/env bash
# KIT-CLASS: KIT — SessionStart hook; clears the hat file. See process/EXTRACTION.md.
# SessionStart hook. The harness calls it bare: it ignores its arguments, so `--help` runs it (clearing the hat file).
#
# Wired in .claude/settings.json.example under hooks.SessionStart (active once copied to
# .claude/settings.json). On every session start the harness runs this and adds our stdout to the
# new session's context. Two jobs:
#   1. Clear the hat file (path: scripts/lib/hat-file.sh) so each session must RE-CONFIRM its hat
#      (require-role.sh then blocks repo mutations until the new hat is declared).
#   2. Run scripts/check-board.sh so the NEW session opens with last session's
#      board-drift misses (unlogged moves, over-threshold columns, id collisions)
#      in context — the drift check paired with the freshness clear.
#
# FAIL-SOFT: a hook must never block a session start, so every step is best-effort
# and we always exit 0.
set -uo pipefail

# scripts/hooks/session-start.sh → repo root is two levels up. Prefer the harness's
# CLAUDE_PROJECT_DIR when present.
ROOT="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$ROOT" ]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd || true)"
fi

# 1. Freshness — clear the declared hat. The path is the one lib's; with no lib there is no path
#    to clear, and the hook never blocks a session start.
# shellcheck source=../lib/hat-file.sh
if [ -r "$ROOT/scripts/lib/hat-file.sh" ]; then
  . "$ROOT/scripts/lib/hat-file.sh"
  [ -n "${KIT_HAT_FILE_REL:-}" ] && rm -f "$ROOT/$KIT_HAT_FILE_REL" 2>/dev/null
fi

# 2. Board drift — surface it into context (stdout is added to the session).
# Every session reads this report before its first edit, and the harness cuts a hook's stdout to a short preview above
# roughly 10,000 bytes, so the report is printed whole only up to OUT_BUDGET. Past it the hook prints, in report order:
# the heading of every arm that has a finding, with its finding lines (every `⚠` line, the graduation arm's `hooks:` and
# `→ graduation` lines, every `↳ …` status line) until OUT_BUDGET bytes of them are printed; the report's own
# `── no findings, folded` line; ONE line, `✓ clean:`, naming every other arm that has none; the verdict; and, if a finding
# was cut, a last line that is never cut and says how many (`<N> finding(s) not shown — ./scripts/check-board.sh --full
# prints all of them`), so a report that hides a finding always says so. The budget bounds the finding lines only: a heading
# of an arm with a finding, the clean line, the verdict and the not-shown line are never cut. When no finding was cut, the
# body of each `[+name]` arm that has one is kept too (a module's or an adopter's arm signals a finding in its own words;
# the body of an arm that printed a status line is kept from that line backwards, newest first, because an arm prints its
# findings last and its status line after them, and a section cut short says so). check-board.sh prints its findings first,
# so the cut falls on the quiet end of the report.
OUT_BUDGET=2000
if [ -x "$ROOT/scripts/check-board.sh" ]; then
  REPORT="$("$ROOT/scripts/check-board.sh" 2>&1 || true)"
  if [ "$(printf '%s\n' "$REPORT" | LC_ALL=C wc -c | tr -d ' ')" -le "$OUT_BUDGET" ]; then
    printf '%s\n' "$REPORT"
  else
    VERDICT="$(printf '%s\n' "$REPORT" | LC_ALL=C grep -E '^── board-drift:' | tail -1)"
    printf '%s\n' "── check-board.sh: the report is over this hook's output budget, so finding lines are cut to fit; an arm with a finding keeps its heading, the arms with none are one line, and ./scripts/check-board.sh --full prints all of it:"
    BODY="$(printf '%s\n' "$REPORT" | LC_ALL=C grep -vE '^── board-drift:' \
      | LC_ALL=C awk -v room="$OUT_BUDGET" '
          function add(kd, t) { if (kd != "O") { if (t in seen) return 0; seen[t] = 1 } k++; txt[k] = t; kind[k] = kd; secof[k] = sec; return 1 }
          function arm_start(isplus, t) {
            plus = isplus; narm++; arm = narm; sec = 0
            if (isplus) { nsec++; sec = nsec; armsec[arm] = sec }
            if (add("H", t)) hk[arm] = k
          }
          /^[[:space:]]*$/ { next }
          /^── no findings, folded/ { plus = 0; sec = 0; arm = 0; add("Z", $0); next }
          /^\[\+[A-Za-z0-9._-]+\]/ { arm_start(1, $0); next }
          /^\[[a-z][0-9]*\]/ { arm_start(0, $0); next }
          /⚠/ || /^[[:space:]]*(hooks:|→ graduation|↳ )/ { add("F", $0); if ($0 ~ /↳/ && sec) st[sec] = k; if (arm) hasF[arm] = 1; next }
          plus { add("O", $0) }
          END {
            marker = "      … (lines of this arm not shown; run scripts/check-board.sh --full)"
            rest = room; miss = 0; full = 0
            for (j = 1; j <= k; j++) if (kind[j] == "F") {
              if (!full && rest >= length(txt[j]) + 1) { keep[j] = 1; rest -= length(txt[j]) + 1 }
              else { full = 1; miss++ }
            }
            for (a = 1; a <= narm; a++) if (hk[a] && !hasF[a]) {
              id = txt[hk[a]]; sub(/\].*/, "]", id); clean = clean " " id; isclean[hk[a]] = 1
              if (armsec[a]) cleansec[armsec[a]] = 1
            }
            if (miss) rest = 0
            else {
              for (j = 1; j <= k; j++) if (kind[j] == "O" && !cleansec[secof[j]]) hasO[secof[j]] = 1
              for (s in hasO) rest -= length(marker) + 1
              for (pass = 1; pass <= 2; pass++) for (s = 1; s <= nsec; s++) if (st[s] && !cleansec[s]) {
                if (pass == 1) pos[s] = st[s] - 1
                got = 0
                for (j = pos[s]; j >= 1 && secof[j] == s; j--) {
                  if (kind[j] != "O") continue
                  if (rest < length(txt[j]) + 1) { pos[s] = 0; break }
                  keep[j] = 1; rest -= length(txt[j]) + 1; pos[s] = j - 1
                  if (pass == 1 && ++got >= 8) break
                }
              }
              for (s = 1; s <= nsec; s++) if (!st[s] && !cleansec[s]) {
                for (j = 1; j <= k; j++) {
                  if (secof[j] != s || kind[j] != "O") continue
                  if (rest < length(txt[j]) + 1) break
                  keep[j] = 1; rest -= length(txt[j]) + 1
                }
              }
            }
            for (j = 1; j <= k; j++) {
              if (kind[j] == "Z" || (kind[j] == "H" && !isclean[j]) || keep[j]) { print txt[j]; continue }
              if (kind[j] == "O" && !cleansec[secof[j]] && !said[secof[j]]) { said[secof[j]] = 1; print marker }
            }
            if (clean != "") print "✓ clean:" clean
            printf "MISS %d\n", miss
          }' || true)"
    LASTL="$(printf '%s\n' "$BODY" | tail -1)"
    printf '%s\n' "$BODY" | sed '$d'
    printf '%s\n' "$VERDICT"
    MISS="${LASTL#MISS }"
    case "$MISS" in ''|*[!0-9]*) MISS=0 ;; esac
    [ "$MISS" -eq 0 ] || printf '%d finding(s) not shown — ./scripts/check-board.sh --full prints all of them\n' "$MISS"
  fi
fi

exit 0
