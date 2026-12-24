#!/usr/bin/env bash
# KIT-CLASS: KIT — the one JSON reader the hooks use. Sourced, never run. See process/contracts/role-gate.md § 6.
#
#   kit_json_get <path>   the JSON document on stdin → the string at <path>, decoded; nothing where there is no string there. <path> is object keys joined by dots, from the top
#                         (`tool_input.file_path`), so a key of that name inside a value, or at another depth, is never taken for it. Status 2 where the document cannot be read (cut off, or no JSON); a string that stood
#                         whole before the fault is still printed, so a caller that would rather have it (the commit record) takes it, and one that must not (agent-message.sh) reads the status.
#                         A last key `[]` stands for each string of the list there: one a line.
#
# `jq` where there is one and it can read the document, else the awk below: the kit needs git and bash only, and jq refuses what a command's output can hold (half of an emoji cut in two, a raw control character). KIT_JSON_NO_JQ=1 takes the awk route on a machine that has jq (the self-test reads every message both ways).
# The awk reads tokens, not lines, by regular expression: a hook message can hold a whole file as one string, and a walk by character would make each edit wait for it. It cuts them from a window on the document, since
# cutting each from the whole would cost its length at every token; a string longer than the window widens it until it stands whole.
kit_json_get() {
  local doc out
  doc="$(cat)"
  case "$doc" in *[![:space:]]*) ;; *) return 2 ;; esac   # return-class: internal
  if [ -z "${KIT_JSON_NO_JQ:-}" ] && command -v jq >/dev/null 2>&1; then
    if out="$(printf '%s' "$doc" | jq -r --arg p "$1" '($p / ".") as $k | (try (if $k[-1] == "[]" then getpath($k[:-1])[] else getpath($k) end) catch null) | strings' 2>/dev/null)"; then
      [ -z "$out" ] || printf '%s\n' "$out"
      return 0
    fi
  fi
  printf '%s' "$doc" | LC_ALL=C awk -v want="$1" '
    function hex(h,  k, d, n) { n = 0; h = tolower(h); for (k = 1; k <= 4; k++) { d = index("0123456789abcdef", substr(h, k, 1)) - 1; if (d < 0 || length(h) < 4) { n = 63; break }; n = n * 16 + d } return n }
    function utf8(n) {
      if (n < 128) printf "%c", n
      else if (n < 2048) printf "%c%c", 192 + int(n / 64), 128 + n % 64
      else if (n < 65536) printf "%c%c%c", 224 + int(n / 4096), 128 + int(n / 64) % 64, 128 + n % 64
      else printf "%c%c%c%c", 240 + int(n / 262144), 128 + int(n / 4096) % 64, 128 + int(n / 64) % 64, 128 + n % 64
    }
    function decode(s,  a, n, i, c, r, u, v) {   # a string body, printed as the text it stands for, piece by piece
      n = split(s, a, "\\"); printf "%s", a[1]
      for (i = 2; i <= n; i++) {
        if (a[i] == "") { printf "\\"; i++; if (i <= n) printf "%s", a[i]; continue }
        c = substr(a[i], 1, 1); r = substr(a[i], 2)
        if (c == "u") {
          u = hex(substr(r, 1, 4)); r = substr(r, 5)
          if (u >= 55296 && u < 56320 && r == "" && substr(a[i + 1], 1, 1) == "u") {   # two halves of one character
            v = hex(substr(a[i + 1], 2, 4))
            if (v >= 56320 && v < 57344) { u = 65536 + (u - 55296) * 1024 + v - 56320; i++; r = substr(a[i], 6) }
          }
          if (u >= 55296 && u < 57344) u = 65533   # half of one, alone
          if (u > 0) utf8(u)
        }
        else if (c == "n") printf "\n"
        else if (c == "r") printf "\r"
        else if (c == "t") printf "\t"
        else if (c == "b") printf "\b"
        else if (c == "f") printf "\f"
        else printf "%s", c
        printf "%s", r
      }
    }
    function at(  k, p) { p = ""; for (k = 1; k <= d; k++) p = p (k > 1 ? SUBSEP : "") (kind[k] == "{" ? key[k] : "[]"); return p }
    function bad() { if (found && hit != "") { decode(hit); printf "\n" }; exit 2 }   # exit-class: internal
    function look(n) { win = substr(doc, pos, n); last = (pos + n > total) }   # the window: n characters from pos; last where it holds the end of the document
    function cut(n) { win = substr(win, n + 1); pos += n }
    { doc = doc (NR > 1 ? "\n" : "") $0 }
    END {
      each = (want ~ /\.\[\]$/); gsub(/\./, SUBSEP, want); d = 0; need = "value"; found = 0; pos = 1; total = length(doc); size = 1024; look(size)   # need: value, key, colon, next (a comma or a close), done
      while (1) {
        if (!last && length(win) < 64) look(size)
        if (match(win, /^[ \t\r\n]+/)) { cut(RLENGTH); continue }
        if (win == "") break
        c = substr(win, 1, 1)
        if (c == "\"") {
          for (n = size; !match(win, /^"([^"\\]|\\.)*"/); look(n *= 8)) if (last) bad()
          s = substr(win, 2, RLENGTH - 2); cut(RLENGTH)
          if (n > size) look(size)
          if (need == "key" || need == "key0") { key[d] = s; need = "colon"; continue }
          if (need != "value" && need != "value0") bad()
          if (at() == want) { if (each) { decode(s); printf "\n" } else { hit = s; found = 1 } }
          need = d ? "next" : "done"; continue
        }
        if (c == "{" || c == "[") {
          if (need != "value" && need != "value0") bad()
          d++; kind[d] = c; need = (c == "{") ? "key0" : "value0"
        } else if (c == "}" || c == "]") {
          if (!d || kind[d] != (c == "}" ? "{" : "[") || (need != "next" && need != (c == "}" ? "key0" : "value0"))) bad()
          d--; need = d ? "next" : "done"
        } else if (c == ":") { if (need != "colon") bad(); need = "value" }
        else if (c == ",") { if (need != "next") bad(); need = (kind[d] == "{") ? "key" : "value" }
        else {
          if ((need != "value" && need != "value0") || !match(win, /^(true|false|null|-?[0-9][0-9.eE+-]*)/)) bad()
          if (at() == want) found = 0
          cut(RLENGTH); need = d ? "next" : "done"
          while (win == "" && !last) { look(size); if (match(win, /^[0-9.eE+-]+/)) cut(RLENGTH) }   # the rest of a number that ran past the window
          continue
        }
        cut(1)
      }
      if (need != "done") bad()
      if (found && hit != "") { decode(hit); printf "\n" }
    }' || return 2   # return-class: internal
}
