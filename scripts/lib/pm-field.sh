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
#   Reads a question file (stdin when no file is given) as process/contracts/ask.md § 5a states the
#   format, and prints one line per point, `P<n><TAB><state>`, in the order the question lists them:
#     answered  the point has an answer that is not blank and not a placeholder (kit_pm_blank);
#     open      no answer yet: no closed `**Answer (…)` block below the file's own `**To answer:**`
#               line, an unclosed one (`**Answer (pending`), or the point's answer is blank or the
#               skeleton's placeholder;
#     ambiguous a question of two or more points whose answer is not given per point: text in the
#               block that sits on no `P<n>:` line of this question, for each point not answered on
#               its own line;
#     wrong-id  the block's header names another question's id (`to <id>`), for every point.
#   A file with no `**Question id:**` line is v1: one point, P1, and no id to compare. A v2 file with no
#   `**Points:**` list is one implied point, P1. Only the LAST `**Answer` line below `**To answer:**`
#   opens the block read (text above that line is the question's, and may quote one). It reads
#   structure, never meaning: a `yes` under the wrong point reads as answered.
kit_answer_state() {
  local rows k v n=0 lead="" closed="" hid="" qid="" i st
  local labels=() texts=()
  rows="$(LC_ALL=C awk '
    function flush() { if (cur != "") print "T\t" cur "\t" buf; else if (buf != "") print "X\t" buf; buf = "" }
    function add(s) { gsub(/[ \t\r]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); if (s != "") buf = (buf == "" ? s : buf " " s) }
    !ta && /^\*\*Question id:\*\*/ { s = $0; sub(/^\*\*Question id:\*\*[ \t]*/, "", s); sub(/[ \t\r]+$/, "", s); print "Q\t" s; next }
    !ta && /^\*\*Points:\*\*/ { inpts = 1; next }
    !ta && inpts && /^- \*\*P[0-9]+:\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/:\*\*.*/, "", s); print "L\t" s; next }
    /^\*\*To answer:\*\*/ { ta = 1; blk = 0; n = 0; next }
    ta && /^\*\*Answer/ { blk = 1; n++; ln[n] = $0; next }
    ta && blk { body[n] = body[n] "\n" $0 }
    END {
      if (!n) { print "B\tnone"; exit }
      h = ln[n]
      if (h !~ /^\*\*Answer \([^)]*\)( to [^ :*]+)?(:\*\*|\*\*:?)/) { print "B\tunclosed"; exit }
      print "B\tclosed"
      if (match(h, /^\*\*Answer \([^)]*\) to [^ :*]+/)) { s = substr(h, 1, RLENGTH); sub(/^.* to /, "", s); print "H\t" s }
      sub(/^\*\*Answer \([^)]*\)( to [^ :*]+)?(:\*\*|\*\*:?)/, "", h)
      cnt = split(h body[n], line, "\n"); cur = ""; buf = ""
      for (i = 1; i <= cnt; i++) {
        if (match(line[i], /^[ \t]*P[0-9]+:/)) { flush(); s = substr(line[i], 1, RLENGTH); gsub(/[ \t:]/, "", s); cur = s; add(substr(line[i], RLENGTH + 1)) }
        else add(line[i])
      }
      flush()
    }' ${1+"$1"})" || return 2   # return-class: internal
  while IFS=$'\t' read -r k v rest; do
    case "$k" in
      Q) qid="$v" ;;
      L) labels[${#labels[@]}]="$v"; texts[${#texts[@]}]="" ;;
      B) closed="$v" ;;
      H) hid="$v" ;;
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
    if [ -n "$qid" ] && [ -n "$hid" ] && [ "$hid" != "$qid" ]; then st=wrong-id
    elif [ "$closed" != closed ]; then st=open
    elif ! kit_pm_blank "${texts[$i]}"; then st=answered
    elif [ -n "$lead" ] && [ "$n" -eq 1 ]; then st=answered
    elif [ -n "$lead" ]; then st=ambiguous
    else st=open; fi
    printf '%s\t%s\n' "${labels[$i]}" "$st"
    i=$((i + 1))
  done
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
  if printf '%s\n' "$in" | awk '/^\*\*To answer:\*\*/ { exit } /^\*\*Question id:\*\*/ { f = 1; exit } END { exit !f }'; then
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
#   repo-relative path is the channel, else the line's first word; a trailing comma is dropped. A
#   trailing `/` means a directory; a bare name is a directory only if it exists (kit_pm_channel_dir),
#   else a file. scripts/ask.sh (which writes there)
#   and check-board.sh's answered-question arm (which reads there) both call this, so the two
#   cannot name different places.
kit_pm_channel_token() {
  local tok
  tok="$(printf '%s' "$1" | awk '{ for (i=1;i<=NF;i++) if ($i ~ /^[A-Za-z0-9._-]+\/?([A-Za-z0-9._\/-]*)?$/ && $i ~ /\//) { print $i; exit } }')"
  [ -n "$tok" ] || tok="$(printf '%s' "$1" | awk '{print $1}')"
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
