#!/usr/bin/env bash
# KIT-CLASS: KIT — the ONE `PROJECT.md` marker-line field reader and the ONE blank test for its
# value. See process/EXTRACTION.md.
#
# scripts/ask.sh and check-board.sh arm [g] both read the `principal:` and channel lines through
# kit_pm_field, and both judge whether a value is filled through kit_pm_blank, so the two can
# never disagree about either. The channel's path is read from that line by kit_pm_channel_token,
# and kit_pm_channel_dir judges whether it is a directory; ask.sh, register-commit.sh and
# check-board.sh's answered-question arm share both, and kit_answer_state reads a question file's
# answer per point (kit_answer_present is its wrapper), so no two readers of an answer can disagree.
#
# kit_pm_field <marker-regex> <file>
#   Reads the FIRST line in <file> matching <marker-regex> (an awk ERE, the same shape both
#   callers already passed: `` `principal:` `` or `\*\*Their channel:\*\*` ) and echoes the
#   value that follows the marker on that line:
#     - the first backtick-delimited span after the marker, if there is one;
#     - otherwise the REST OF THE LINE, with leading and trailing Markdown emphasis (`*`, `_`)
#       and whitespace stripped — a bare fill (`PM`, `nobody`) is read as that text, and a bare
#       path keeps its own underscores.
#   Echoes nothing if the marker is not found.
kit_pm_field() {
  awk -v marker="$1" '
    match($0, marker) {
      rest = substr($0, RSTART + RLENGTH)
      if (match(rest, /`[^`]*`/)) {
        print substr(rest, RSTART + 1, RLENGTH - 2)
        exit
      }
      v = rest
      gsub(/^[*_ \t]+/, "", v)
      gsub(/[*_ \t]+$/, "", v)
      print v
      exit
    }' "$2"
}

# kit_answer_state [file]
#   Reads a question file (stdin when no file is given) by process/contracts/ask.md § 5a, the format's one
#   home, and prints `P<n><TAB><state>` per point in the order the question lists them; the states are § 5a's.
#   Returns 2 when the file cannot be read.
kit_answer_state() {
  local rows k v rest n=0 lead="" closed="" hid="" qid="" i j st seen
  local labels=() texts=()
  # One pass buffers the file; END reads it around the LAST `**To answer:**` line, the file's own (ask.sh writes it last):
  # the id (the first `**Question id:**` where kit_question_is_v2 finds one: above `**Question:**`, outside a fence, so a v1 file's
  # quoted id line is its text and the file has none) and the points above it, the answer below it.
  rows="$(LC_ALL=C awk '
    function flush() { if (cur != "") print "T\t" cur "\t" buf; else if (buf != "") print "X\t" buf; buf = "" }
    function add(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); if (s != "") buf = (buf == "" ? s : buf " " s) }
    { sub(/\r$/, ""); l[NR] = $0 }
    /^\*\*To answer:\*\*/ { ta = NR }
    END {
      lim = ta ? ta : NR + 1
      for (i = 1; i < lim; i++) {
        if (l[i] ~ /^```/) { fence = !fence; continue }
        if (l[i] ~ /^\*\*Question:\*\*/) break
        if (!fence && l[i] ~ /^\*\*Question id:\*\*/) { s = l[i]; sub(/^\*\*Question id:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s); print "Q\t" s; break }
      }
      for (i = 1; i < lim; i++) if (l[i] ~ /^\*\*Points:\*\*/) break
      for (i++; i < lim; i++) {
        if (l[i] ~ /^[ \t]*$/ && !np) continue
        if (l[i] !~ /^- \*\*P[0-9]+:\*\*/) break
        s = l[i]; sub(/^- \*\*/, "", s); sub(/:\*\*.*/, "", s); print "L\t" s; np++
      }
      if (!ta) { print "B\tnone"; exit }
      h = 0; for (i = ta + 1; i <= NR; i++) if (l[i] ~ /^\*\*Answer/) h = i
      if (!h) { print "B\tnone"; exit }
      # The header closes at the first `**` after `**Answer`; an `**Answer (pending` line has none.
      r = substr(l[h], 9); c = index(r, "**")
      if (!c) { print "B\tunclosed"; exit }
      print "B\tclosed"
      hd = substr(r, 1, c - 1); sub(/:$/, "", hd)
      if (match(hd, / to [^ ]+$/)) print "H\t" substr(hd, RSTART + 4)
      else print "H\t"
      t = substr(r, c + 2); sub(/^:/, "", t)
      cur = ""; buf = ""; add(t)
      for (i = h + 1; i <= NR; i++) {
        if (match(l[i], /^[ \t]*P[0-9]+:/)) { flush(); s = substr(l[i], 1, RLENGTH); gsub(/[ \t:]/, "", s); cur = s; add(substr(l[i], RLENGTH + 1)) }
        else add(l[i])
      }
      flush()
    }' ${1+"$1"})" || return 2   # return-class: internal
  # The points, each once: a label is read literally, and a duplicate line names its point again.
  while IFS=$'\t' read -r k v rest; do
    case "$k" in
      Q) qid="$v" ;;
      L) seen=""; j=0
         while [ "$j" -lt "${#labels[@]}" ]; do [ "${labels[$j]}" != "$v" ] || seen=1; j=$((j + 1)); done
         [ -n "$seen" ] || { labels[${#labels[@]}]="$v"; texts[${#texts[@]}]=""; } ;;
      B) closed="$v" ;;
      H) hid="H$v" ;;
    esac
  done <<ROWS_EOF
$rows
ROWS_EOF
  [ "${#labels[@]}" -gt 0 ] || { labels=(P1); texts=(""); }
  n="${#labels[@]}"
  # The per-point text, and the text on no point of this question (a `P<n>:` the question does not list joins it).
  while IFS=$'\t' read -r k v rest; do
    case "$k" in
      T) i=0; st=""
         while [ "$i" -lt "$n" ]; do
           if [ "${labels[$i]}" = "$v" ]; then texts[$i]="${texts[$i]:+${texts[$i]} }$rest"; st=1; fi
           i=$((i + 1))
         done
         [ -n "$st" ] || lead="${lead:+$lead }$v: $rest" ;;
      X) lead="${lead:+$lead }$v" ;;
    esac
  done <<ROWS_EOF
$rows
ROWS_EOF
  kit_pm_blank "$lead" && lead=""
  i=0
  while [ "$i" -lt "$n" ]; do
    # v2 (an id): a header naming no id is no answer to this question, and one naming another's is wrong-id.
    if [ -n "$qid" ] && [ "$closed" = closed ] && [ "$hid" != "H$qid" ]; then
      if [ "$hid" = H ]; then st=open; else st=wrong-id; fi
    elif [ "$closed" != closed ]; then st=open
    elif ! kit_pm_blank "${texts[$i]}"; then st=answered
    elif [ -n "$lead" ] && [ "$n" -eq 1 ]; then st=answered
    elif [ -n "$lead" ]; then st=ambiguous
    else st=open; fi
    printf '%s\t%s\n' "${labels[$i]}" "$st"
    i=$((i + 1))
  done
}

# kit_question_is_v2 [file]
#   Exits 0 when a question file (stdin when no file is given) is v2 (process/contracts/ask.md § 5a): a
#   `**Question id:**` line above the file's LAST `**To answer:**` line, in the file's own header, that is
#   above its first `**Question:**` line (the question's text starts there) and outside a ``` fence.
#   A line the question's text quotes at the start of a line is that text, so a v1 file that quotes
#   an id line stays v1. Exits 1 otherwise. The ONE test: kit_answer_present, qa-gate.sh's
#   _qav_ruling_v2 and check-board.sh's answered-question arm all call it.
kit_question_is_v2() {
  { if [ "$#" -gt 0 ]; then cat -- "$1"; else cat; fi; } | tr -d '\r' | LC_ALL=C awk '
    /^```/ { fence = !fence }
    !q && !fence && !qt && /^\*\*Question id:\*\*/ { q = NR }
    /^\*\*Question:\*\*/ { qt = 1 }
    /^\*\*To answer:\*\*/ { ta = NR }
    END { exit !(q && (!ta || q < ta)) }'
}

# kit_answer_present [file]
#   Prints 1 when a question file (stdin when no file is given) carries an answer, nothing otherwise.
#   A v2 file (kit_answer_state's) carries one when a point reads answered. A v1 file reads as it always
#   has: a line opening `**Answer` AFTER the file's own `**To answer:**` line carries one, even a
#   placeholder or an unclosed one, because the callers that will read the state instead each move to
#   kit_answer_state in a change of their own.
kit_answer_present() {
  local in
  in="$(cat ${1+-- "$1"})" || return 2   # return-class: internal
  if printf '%s\n' "$in" | kit_question_is_v2; then
    printf '%s\n' "$in" | kit_answer_state | awk -F'\t' '$2 == "answered" { print 1; exit }'
    return 0
  fi
  printf '%s\n' "$in" | awk '
    /^\*\*To answer:\*\*/ { open = 1; found = 0; next }
    open && /^\*\*Answer/ { found = 1 }
    END { if (found) print 1 }'
}

# kit_pm_channel_token <channel-line-value>
#   Echoes the channel PATH a channel line (as kit_pm_field extracted it) names. The channel line is
#   prose ("dev/questions/, one dated file per question"): the FIRST token that looks like a
#   repo-relative path is the channel, else the line's first word; a trailing comma is dropped, and
#   a word written in one pair of quotes ("dev/questions/" or 'dev/questions/', as an example is
#   easily copied) is read as the path inside them. A
#   trailing `/` means a directory; a bare name is a directory only if it exists (kit_pm_channel_dir),
#   else a file. scripts/ask.sh (which writes there)
#   and check-board.sh's answered-question arm (which reads there) both call this, so the two
#   cannot name different places.
kit_pm_channel_token() {
  local tok bare
  bare='function bare(f,    c) { sub(/,$/, "", f); c = substr(f, 1, 1); if (length(f) >= 2 && (c == "\"" || c == q) && substr(f, length(f), 1) == c) f = substr(f, 2, length(f) - 2); return f }'
  tok="$(printf '%s' "$1" | awk -v q="'" "$bare"' { for (i=1;i<=NF;i++) { f = bare($i); if (f ~ /^[A-Za-z0-9._-]+\/?([A-Za-z0-9._\/-]*)?$/ && f ~ /\//) { print f; exit } } }')"
  [ -n "$tok" ] || tok="$(printf '%s' "$1" | awk -v q="'" "$bare"' { print bare($1) }')"
  printf '%s\n' "${tok%,}"
}

# kit_pm_channel_dir <root> <token>
#   The ONE reading of whether a channel token is a directory, for every caller. On a directory it
#   prints the repo-relative path without a trailing `/` and returns 0: a token ending in `/`, or a
#   bare token that names an existing directory under <root>. Otherwise it prints a reason on stdout
#   and returns 1 when the token is not a path inside the repository (absolute, or with `..`), or 2
#   when it is a file: one file holding several questions.
kit_pm_channel_dir() {
  local root="$1" tok="$2"
  case "$tok" in
    /*|..|../*|*/../*|*/..) printf 'the declared channel (%s) is not a path inside the repository\n' "$tok"; return 1 ;;   # return-class: predicate
    */) printf '%s\n' "${tok%/}"; return 0 ;;
  esac
  if [ -d "$root/$tok" ]; then printf '%s\n' "$tok"; return 0; fi
  printf 'the channel (%s) is one file, or a directory that is not here: no answer in it can be tied to one question\n' "$tok"
  return 2   # return-class: predicate
}

# kit_pm_blank <value> — status 0 if <value> (as kit_pm_field extracted it) carries no usable
# content, 1 otherwise. Blank is:
#   - empty, or empty after trimming leading/trailing whitespace;
#   - the shipped `<angle-bracket>` span, whole value;
#   - a placeholder a project left instead of answering: `TBD` (case-insensitive, the whole
#     value), `[fill in…]` / `[fill in: …]` (case-insensitive, bracketed), `{{ … }}`, or nothing but
#     underscores.
# This is a SHAPE test, not a truth test: a plausible non-answer ("the team", "someone") is not
# caught, and is not this function's job.
kit_pm_blank() {
  local v="$1" lower
  v="${v#"${v%%[![:space:]]*}"}"   # trim leading whitespace
  v="${v%"${v##*[![:space:]]}"}"   # trim trailing whitespace
  [ -n "$v" ] || return 0
  case "$v" in
    # Explicit letters, not a range: under bash 3.2 with a UTF-8 locale a range like [a-z] also matches capitals.
    '<'[abcdefghijklmnopqrstuvwxyz]*'>') return 0 ;;
    '{{'*'}}') return 0 ;;
  esac
  case "$v" in
    *[!_]*) ;;
    *) return 0 ;;   # nothing but underscores (the empty case is caught above)
  esac
  lower="$(printf '%s' "$v" | tr 'A-Z' 'a-z')"
  case "$lower" in
    tbd) return 0 ;;
    '[fill in'*']') return 0 ;;
  esac
  return 1   # return-class: predicate
}
