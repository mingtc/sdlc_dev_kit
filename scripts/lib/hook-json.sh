#!/usr/bin/env bash
# KIT-CLASS: KIT — the one JSON reader the hooks use. Sourced, never run. See process/contracts/role-gate.md § 6.
#
#   kit_json_get <path>   the JSON document on stdin → the string at <path>, decoded; nothing where there is no string there. <path> is object keys joined by dots, from the top
#                         (`tool_input.file_path`), so a key of that name inside a value, or at another depth, is never taken for it. Status 2 where the document cannot be read (cut off, or no JSON).
#
# `jq` where there is one, else the awk below: the kit needs git and bash only. KIT_JSON_NO_JQ=1 takes the awk route on a machine that has jq (the self-test reads every message both ways).
# The awk reads tokens, not lines, by regular expression over the whole document: a hook message can hold a whole file as one string, and a walk by character would make each edit wait for it.
kit_json_get() {
  local doc
  doc="$(cat)"
  case "$doc" in *[![:space:]]*) ;; *) return 2 ;; esac   # return-class: internal
  if [ -z "${KIT_JSON_NO_JQ:-}" ] && command -v jq >/dev/null 2>&1; then
    printf '%s' "$doc" | jq -r --arg p "$1" '(try getpath($p / ".") catch null) | strings' 2>/dev/null || return 2   # return-class: internal
    return 0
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
          if (u > 0) utf8(u)
        }
        else if (c == "n") printf "\n"
        else if (c == "r") printf "\r"
        else if (c == "t") printf "\t"
        else if (c != "b" && c != "f") printf "%s", c
        printf "%s", r
      }
    }
    function at(  k, p) { p = ""; for (k = 1; k <= d; k++) p = p (k > 1 ? SUBSEP : "") (kind[k] == "{" ? key[k] : "[]"); return p }
    { doc = doc (NR > 1 ? "\n" : "") $0 }
    END {
      gsub(/\./, SUBSEP, want); d = 0; need = "value"; found = 0   # need: value, key, colon, next (a comma or a close), done
      while (1) {
        if (match(doc, /^[ \t\r\n]+/)) doc = substr(doc, RLENGTH + 1)
        if (doc == "") break
        c = substr(doc, 1, 1)
        if (c == "\"") {
          if (!match(doc, /^"([^"\\]|\\.)*"/)) exit 2
          s = substr(doc, 2, RLENGTH - 2); doc = substr(doc, RLENGTH + 1)
          if (need == "key" || need == "key0") { key[d] = s; need = "colon"; continue }
          if (need != "value" && need != "value0") exit 2
          if (at() == want) { hit = s; found = 1 }
          need = d ? "next" : "done"; continue
        }
        if (c == "{" || c == "[") {
          if (need != "value" && need != "value0") exit 2
          d++; kind[d] = c; need = (c == "{") ? "key0" : "value0"
        } else if (c == "}" || c == "]") {
          if (!d || kind[d] != (c == "}" ? "{" : "[") || (need != "next" && need != (c == "}" ? "key0" : "value0"))) exit 2
          d--; need = d ? "next" : "done"
        } else if (c == ":") { if (need != "colon") exit 2; need = "value" }
        else if (c == ",") { if (need != "next") exit 2; need = (kind[d] == "{") ? "key" : "value" }
        else {
          if ((need != "value" && need != "value0") || !match(doc, /^(true|false|null|-?[0-9][0-9.eE+-]*)/)) exit 2
          if (at() == want) found = 0
          doc = substr(doc, RLENGTH + 1); need = d ? "next" : "done"; continue
        }
        doc = substr(doc, 2)
      }
      if (need != "done") exit 2
      if (found) { decode(hit); printf "\n" }
    }' || return 2   # return-class: internal
}
