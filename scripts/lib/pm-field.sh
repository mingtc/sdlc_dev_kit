#!/usr/bin/env bash
# KIT-CLASS: KIT — the ONE `PROJECT.md` marker-line field reader and the ONE blank test for its
# value. See process/EXTRACTION.md.
#
# scripts/ask.sh and check-board.sh arm [g] both read the `principal:` and channel lines through
# kit_pm_field, and both judge whether a value is filled through kit_pm_blank, so the two can
# never disagree about either. The channel's path is read from that line by kit_pm_channel_token,
# and kit_pm_channel_class judges whether it is a directory (kit_pm_channel_dir over a tree on disk,
# qa-gate.sh's ruling reader over the trunk); ask.sh, register-commit.sh and
# check-board.sh's answered-question arm share both, and kit_answer_state reads a question file's
# answer per point (kit_answer_present is its wrapper), so no two readers of an answer can disagree.
#
# kit_pm_field <marker-regex> <file>
#   Reads the FIRST line in <file> matching <marker-regex> (an awk ERE, the same shape both
#   callers already passed: `` `principal:` `` or `\*\*Their channel:\*\*` ) and echoes the
#   value that follows the marker on that line, with every `<!-- … -->` on it dropped first:
#     - the backtick-delimited span the value OPENS with, if it opens with one (a span further on
#       is part of a remark, never the value);
#     - otherwise the REST OF THE LINE, with leading and trailing Markdown emphasis (`*`, `_`)
#       and whitespace stripped — a bare fill (`PM`, `nobody`) is read as that text, and a bare
#       path keeps its own underscores.
#   One pair of quotes around the whole value is dropped. A span holding a path that is followed by
#   another path (`a/` or `b/`) is given whole, so kit_pm_channel_token can see that it names two.
#   Echoes nothing if the marker is not found.
kit_pm_field() {
  awk -v marker="$1" '
    function unquote(v,   c) {
      c = substr(v, 1, 1)
      if (length(v) >= 2 && (c == "\"" || c == "\047") && substr(v, length(v), 1) == c && index(substr(v, 2, length(v) - 2), c) == 0) v = substr(v, 2, length(v) - 2)
      return v
    }
    match($0, marker) {
      rest = substr($0, RSTART + RLENGTH); v = ""
      while ((i = index(rest, "<!--")) > 0) {
        v = v substr(rest, 1, i - 1); rest = substr(rest, i + 4)
        i = index(rest, "-->"); rest = i ? substr(rest, i + 3) : ""
      }
      v = v rest
      gsub(/^[*_ \t]+/, "", v)
      gsub(/[*_ \t\r]+$/, "", v)
      if (match(v, /^`[^`]*`/)) {
        span = substr(v, 2, RLENGTH - 2); rest = substr(v, RLENGTH + 1)
        if (!(span ~ /\// && rest ~ /^[ \t]*([,;]|or |and |else |also |& |[+] )[^\/]*\//)) v = span
      }
      print unquote(v)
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
#   Echoes the channel PATH a channel line (as kit_pm_field extracted it) names, or, where the line
#   names no one path, the line itself, which kit_pm_channel_class then refuses: a path is never guessed.
#   PROJECT.md asks for a directory, and people write a remark after it ("dev/questions/, one dated file per
#   question"), so:
#     - a value that OPENS with a path names that path, and what follows is a remark, unless what follows
#       offers a second path ending in `/` ("a/ or b/"): then it names neither. ("a/, then b/" names the first.)
#       Where the first has no closing `/`, any later path that has one makes it neither ("Dev/QA questions go in
#       `dev/questions/`", "docs/my questions/"), unless punctuation or a parenthesis follows the first at once.
#     - a value that opens with other words names the one directory (a path ending in `/`) it holds, else the
#       one path it holds; with two of them it names neither. A path in parentheses counts only where none
#       stands outside them. A path with no closing `/` before the directory is a second one, unless it is bare and
#       the directory stands in backticks ("the PM/owner reads `dev/questions/`"); after it, a remark ("read by PM/QA").
#     - a space may be part of a folder's name ("my notes/questions/"), so after other words that one path is read
#       only in backticks or quotes, or where the word before it introduces a path ("in", "the"; intro() has the
#       list) or is punctuation; else the line names none.
#     - a value with no path in it names its first word where that word stands alone (or before a comma or a
#       parenthesis) or ends in .md, .markdown or .txt, and holds no character a path is not read with.
#   Quotes (straight or curly), backticks, parentheses and closing punctuation around a word are dropped, and a dash
#   joined to a path's closing `/` opens the remark; a URL and `n/a` are no path.
#   A Markdown link `[text](target)` is read as its target.
#   scripts/ask.sh (which writes there) and check-board.sh's answered-question arm (which reads there) both call
#   this, so the two cannot name different places.
kit_pm_channel_token() {
  printf '%s\n' "$1" | awk '
    function clean(f) {
      gsub(/^[`"\047(*]+/, "", f); gsub(/([`"\047)*,;:]|’)+$/, "", f)
      if (f ~ /[^.]\.$/) f = substr(f, 1, length(f) - 1)
      gsub(/([`"\047)*]|’)+$/, "", f)
      return f
    }
    function plain(f) { return f !~ /[]<>|?*"`:\\(){}[]/ && f !~ /^[@#]/ }
    function ispath(f) { return f ~ /\// && plain(f) && tolower(f) != "n/a" }
    function word(f) { f = tolower(f); return f == "or" || f == "and" || f == "else" || f == "also" || f == "&" || f == "+" }
    function intro(k) {
      return tolower(c[k]) ~ /^(in|into|inside|within|under|at|to|from|via|on|is|are|the|a|see|use|folder|directory|dir|path)$/ || $k ~ /[:,;.)]$/ || $k !~ /[A-Za-z0-9]/
    }
    {
      gsub(/“|”|‘/, "\""); gsub(/\/—/, "/ — "); gsub(/\/–/, "/ – ")
      while (match($0, /\[[^][]*\]\([^() \t]*\)/)) {
        a = substr($0, RSTART, RLENGTH - 1); sub(/^[^]]*\]\(/, "", a)
        $0 = substr($0, 1, RSTART - 1) "`" a "`" substr($0, RSTART + RLENGTH)
      }
      for (i = 1; i <= NF; i++) c[i] = clean($i)
      if (ispath(c[1])) {
        if (c[1] !~ /\/$/ && $1 !~ /[,;:][`"\047)]*$/ && $2 !~ /^\(/ && ($2 ~ /[A-Za-z0-9]/ || word($2)))
          for (j = 2; j <= NF; j++) if (c[j] ~ /\/$/) { print $0; exit }
        for (j = 2; j <= NF && (word(c[j]) || (j > 2 && c[j] == "then")); j++) ;
        if (j <= NF && (j > 2 || $1 ~ /[,;][`"\047)]*$/) && ispath(c[j]) && c[j] ~ /\/$/ && c[j] != c[1]) print $0
        else print c[1]
        exit
      }
      for (i = 1; i <= NF; i++) {
        if ($i ~ /^\(/) paren = 1
        if (ispath(c[i])) { n[paren + 0]++; at[i] = paren + 0 }
        if ($i ~ /\)[`"\047,;:.]*$/) paren = 0
      }
      for (i = 1; i <= NF; i++) if ((i in at) && at[i] == (n[0] ? 0 : 1) && !(c[i] in seen)) {
        seen[c[i]] = 1; np++; tick = ($i ~ /^[("\047*]*`[^`]+`/)
        if (c[i] ~ /\/$/) { nd++; d = i; dtick = tick } else { p = i; if (!nd && c[i] !~ /[.][^\/]*$/) rival[tick + 0] = 1 }
      }
      if (nd == 1) ok = !(1 in rival) && (dtick || !(0 in rival)); else { ok = (nd == 0 && np == 1); d = p }
      if (ok && ($d ~ /^[`"\047(]/ || intro(d - 1))) print c[d]
      else if (np == 0 && plain(c[1]) && (NF == 1 || $1 ~ /,$/ || $2 ~ /^\(/ || c[1] ~ /\.(md|markdown|txt)$/)) print c[1]
      else print $0
      exit
    }'
}

# kit_pm_channel_class <token> <tree|blob|under|"">
#   The ONE reading of what a channel token is, for every caller; the second word says what the token names where
#   the caller looks: a directory, a file, nothing yet under a first folder that is there, or nothing at all. Prints
#   the repo-relative path without a trailing `/` and returns 0 for a directory: a token ending in `/`, one that names
#   a directory, or a path that is not there yet, has no extension and has its first folder there (PROJECT.md asks for
#   a directory; `Slack/Teams` has the shape of one and no such folder). Otherwise prints a reason and returns 2 when it is
#   one file holding several questions (it names a file, or is not there and ends in .md, .markdown or .txt), or 1
#   when it names no one path inside the repository.
kit_pm_channel_class() {
  local tok="$1" kind="${2:-}" low
  case "$tok" in ./?*) tok="${tok#./}" ;; esac
  low="$(printf '%s' "$tok" | tr 'A-Z' 'a-z')"
  case "$low" in
    ''|n/a|n/a/|none|nobody) printf 'the question channel (%s) names no path\n' "$tok"; return 1 ;;   # return-class: predicate
    *[[:space:]]*) printf 'the question channel line (%s) names no path, or more than one, so none is read from it\n' "$tok"; return 1 ;;   # return-class: predicate
    *—*|*[]\[\<\>\|\?\*\"\`\(\)\{\}]*) printf 'the question channel (%s) holds a character no path is read with\n' "$tok"; return 1 ;;   # return-class: predicate
    /*|..|../*|*/../*|*/..) printf 'the declared channel (%s) is not a path inside the repository\n' "$tok"; return 1 ;;   # return-class: predicate
    *://*) printf 'the declared channel (%s) is an address, not a path inside the repository\n' "$tok"; return 1 ;;   # return-class: predicate
    */) printf '%s\n' "${tok%/}"; return 0 ;;
  esac
  case "$kind" in tree) printf '%s\n' "$tok"; return 0 ;; esac
  if [ "$kind" != blob ]; then
    case "$low" in
      *.md|*.markdown|*.txt) : ;;
      *.*|[!/]*) case "$low" in
          */*) case "$kind:${low##*/}" in
              *:*.*) : ;;
              under:*) printf '%s\n' "$tok"; return 0 ;;
              *) printf 'the question channel (%s) starts in a folder that is not here, and has no closing slash to say it is a directory\n' "$tok"; return 1 ;;   # return-class: predicate
            esac ;;
        esac
        printf 'the question channel (%s) is a name that is not here, and nothing says whether it is a directory\n' "$tok"; return 1 ;;   # return-class: predicate
    esac
  fi
  printf 'the channel (%s) is one file, or a directory that is not here: no answer in it can be tied to one question\n' "$tok"
  return 2   # return-class: predicate
}

# kit_pm_channel_dir <root> <token>
#   kit_pm_channel_class over the tree at <root>: prints the repo-relative directory and returns 0, or prints a
#   reason and returns 1 (no one path inside the repository) or 2 (one file).
kit_pm_channel_dir() {
  local kind="" top="${2#./}"
  if [ -d "$1/$2" ]; then kind=tree; elif [ -e "$1/$2" ]; then kind=blob; elif [ -d "$1/${top%%/*}" ]; then kind=under; fi
  kit_pm_channel_class "$2" "$kind"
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
