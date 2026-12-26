#!/usr/bin/env bash
# KIT-CLASS: KIT — the decision register's live/retired id resolution, the diff-derived
# touched-id set, and the one reader of a `[decision: ...]` CITATION. See process/EXTRACTION.md.
#
# ONE PARSER FOR "what does the register say", shared by check-board.sh arm [l] (declared
# reference integrity) and finish-pr.sh (the `forks:` landing precondition). Both read the same
# register(s) and must agree on what is live and what is retired; a second implementation is the
# one that drifts. The same reasoning covers "what does a citation name": check-board.sh's arms
# [l] and [r], and lib/qa-gate.sh's `forks:` check, all read the SAME marker through
# kit_decisions_cited below — two readers of one marker would disagree on what is cited.
#
# The reader folds Unicode dashes through lib/attrib-trailer.sh's kit_normalize_hyphens, loaded here
# so every caller reads identically. If it cannot load, this file stops defining anything: callers
# see their own "readers did not load" path rather than a reader that silently reads differently.
# shellcheck source=attrib-trailer.sh
. "$(dirname "${BASH_SOURCE[0]}")/attrib-trailer.sh" || return 1   # return-class: internal

# kit_registers_declared <check-board.sh path>
#   Echoes check-board.sh's declared `REGISTERS=` value verbatim — one `<path>|<mark>|<shape>`
#   record per line, exactly as arm [l] reads it. THE ONE DECLARATION, never re-typed: a caller
#   that hard-codes a register path or shape disagrees with check-board.sh the day a project
#   declares its own. Reads the single-quoted value even where it spans several source lines (one
#   physical line per added record, as the declaration's own comment invites); prints nothing,
#   and returns 1, if no `REGISTERS=` assignment is found — a caller must refuse on that, never
#   fall back to a guessed path.
kit_registers_declared() {
  kit_declared_value "$1" REGISTERS
}

# kit_declared_value <check-board.sh path> <NAME>
#   Echoes the value of the single-quoted declaration `NAME='...'` verbatim, even where it spans
#   several source lines; prints nothing and returns 1 if no such assignment is found. The file is
#   read, never sourced; `-` reads standard input.
kit_declared_value() {
  local file="$1" name="$2"
  [ "$file" = - ] || [ -f "$file" ] || return 1   # return-class: predicate
  LC_ALL=C awk -v n="$name" '
    BEGIN { head = "^" n "=\047" }
    $0 ~ head { f=1 }
    f {
      l=$0
      sub(head, "", l)
      if (l ~ /\047/) { sub(/\047.*$/, "", l); buf = (buf=="" ? l : buf "\n" l); print buf; found=1; exit }
      buf = (buf=="" ? l : buf "\n" l)
      next
    }
    END { if (!found) exit 1 }
  ' "$file" 2>/dev/null
}

# kit_record_globs <check-board.sh path, or - for standard input>
#   Echoes, one glob a line, the board's own records: cards, progress.md, evidence and the declared registers. A work branch
#   never commits one through the door for a document it already changed (scripts/githooks/pre-commit), and the landing never
#   compares one with what the verdict saw (lib/qa-gate.sh kit_verdict_code_check). Returns 1, the registers left out, where none is declared.
kit_record_globs() {
  local regs
  printf '%s\n' 'progress/*' progress.md 'dev/evidence/*'
  regs="$(kit_registers_declared "$1")" || return 1   # return-class: predicate
  printf '%s\n' "$regs" | sed -n 's/|.*//; /./p'
}

# kit_config_scalar <config.sh path> <NAME>
#   Echoes X from the stamped line `NAME="${NAME:-X}"`; prints nothing and returns 1 if the file or
#   the line is absent or X is empty. The file is read, never sourced.
kit_config_scalar() {
  local file="$1" name="$2" v
  [ -f "$file" ] || return 1   # return-class: predicate
  v="$(sed -n 's/^'"$name"'="\${'"$name"':-\([^}]*\)}".*/\1/p' "$file" 2>/dev/null | sed -n '1p')"
  [ -n "$v" ] || return 1   # return-class: predicate
  printf '%s\n' "$v"
}

# kit_prd_surface <config.sh path>
#   Echoes the glob a PRD file matches, `requirements/<PRD_PREFIX>-*.md`, with PRD_PREFIX read from
#   that config.sh: the one seam new-prd.sh writes by, so the surface cannot drift from it. Returns
#   1 with nothing if the prefix is unreadable or is not letters and digits (it becomes a glob).
kit_prd_surface() {
  local p
  p="$(kit_config_scalar "$1" PRD_PREFIX)" || return 1   # return-class: predicate
  grep -qE '^[A-Za-z][A-Za-z0-9]*$' <<< "$p" || return 1   # return-class: predicate
  printf 'requirements/%s-*.md\n' "$p"
}

# _kit_reg_run <command> [args] — runs the command with its own stdin and status, and records a status
# that means "could not read" (grep: 2 or more, since 1 is "no match"; any other command: non-zero) in
# KIT_BP_FAIL_FILE, naming what the reader was reading ($_kit_reg_what of the caller; a caller reading a scratch
# copy sets _kit_reg_label to the revision and path the copy came from). The readers below
# still return 0, so an arm that wants to know a read failed asks that file and says DID NOT RUN.
# _kit_reg_pattern_rejected <grep args> — success when grep rejects the pattern it was given (the first argument that
# is not an option): grep exits 2 on it over empty input, which no read error can cause. A grep that failed with a
# pattern it accepts failed on what it read.
# _kit_reg_note <text> — records a failed read of something that is not a grep stage (a register git could not
# fetch) in KIT_BP_FAIL_FILE, for the caller that named one.
_kit_reg_note() {
  [ -z "${KIT_BP_FAIL_FILE:-}" ] || printf '%s\n' "$1" >> "$KIT_BP_FAIL_FILE"
  return 0
}
# kit_register_read <repo> <rev> <path> — echoes <rev>:<path>. A path that is not in the tree there is no register yet: nothing
# is echoed and it succeeds. Anything else that stops git reading it (an unreadable tree or blob, a revision that does not
# resolve) fails, and the caller says so. `git show` exits 128 for the missing path and the unreadable object alike, and
# `rev-parse --verify` cannot tell a tree it cannot read from a path that is absent, so `ls-tree` classifies: it fails
# when the tree cannot be read and prints nothing for an absent path.
kit_register_read() {
  local ls
  ls="$(git -C "$1" ls-tree "$2" -- "$3" 2>/dev/null)" || return 1   # return-class: predicate
  [ -n "$ls" ] || return 0
  git -C "$1" show "$2:$3" 2>/dev/null
}
# kit_register_fetch <repo> <rev> <path> <dest> — copies <rev>:<path> to <dest>, empty when the path is absent there;
# fails as kit_register_read does.
kit_register_fetch() {
  : > "$4"
  kit_register_read "$1" "$2" "$3" > "$4"
}
_kit_reg_pattern_rejected() {
  local a rc=0
  for a in "$@"; do
    case "$a" in -*) continue ;; esac
    printf '' | grep -E -- "$a" >/dev/null 2>&1 || rc=$?
    break
  done
  [ "$rc" -eq 2 ]   # return-class: predicate
}
_kit_reg_run() {
  local rc=0 ok=0
  [ "$1" != grep ] || ok=1
  "$@" || rc=$?
  # 141 is SIGPIPE: this stage was cut off by a consumer that stopped reading (`| head`, `| grep -q`), which
  # is that consumer's choice and not a failed read, so it is not recorded. A stage that really failed
  # records itself.
  if [ "$rc" -gt "$ok" ] && [ "$rc" -ne 141 ] && [ -n "${KIT_BP_FAIL_FILE:-}" ]; then
    if [ "$1" = grep ] && [ "$rc" -eq 2 ] && _kit_reg_pattern_rejected "${@:2}"; then
      # grep refuses the id shape (or heading mark) every reader is handed, so no file is at fault
      printf 'grep exited 2 on %s: the id shape declared in REGISTERS in scripts/check-board.sh is not a pattern grep accepts\n' "${_kit_reg_what:-its input}" >> "$KIT_BP_FAIL_FILE"
    else
      printf '%s exited %s reading %s\n' "$1" "$rc" "${_kit_reg_what:-its input}" >> "$KIT_BP_FAIL_FILE"
    fi
  fi
  [ "$rc" -le 1 ] || rc=1
  return "$rc"   # return-class: internal
}

# kit_decision_register_live <file> <heading-mark> <id-shape>
#   Echoes, one per line, every id matching <heading-mark><id-shape> at line start. <heading-mark>
#   and <id-shape> are the register's own declared shape (REGISTERS in check-board.sh), never
#   re-typed by a caller.
# An id ends at a space or the end of the line, the same place the entry cutter (board-properties.sh
# _bp_entry_spans) ends it: `### D-008: title` is no entry to either, and check-board [d] names it.
# ALWAYS RETURNS 0: "no id found" is a legitimate answer (an empty or day-one-blank register),
# never a failure a `pipefail` caller should abort on.
kit_decision_register_live() {
  local file="$1" mark="$2" shape="$3" _kit_reg_what="${_kit_reg_label:-$1}"
  [ -f "$file" ] || return 0
  LC_ALL=C _kit_reg_run grep -E "^${mark}${shape}([[:space:]]|\$)" "$file" 2>/dev/null | LC_ALL=C _kit_reg_run grep -oE "^${mark}${shape}" | _kit_reg_run sed "s|^${mark}||" || true
}

# KIT_MD_INLINE_COMMENT_AWK — awk functions shared by the comment readers that strip a '<!--' span: check-board.sh's
#   (g2), and kit_decision_register_retired below. kit_md_inline_closes(<line>) says whether a '<!--' with
#   no close after it on <line>, the current record of FILENAME, opens an inline comment. CommonMark lets one run over
#   the lines of its paragraph, so it does when a '-->' or '--!>' comes on a later line before the paragraph ends: a
#   blank line, or a line that starts a block able to interrupt a paragraph (an ATX heading, a fence, a thematic break
#   or setext underline, a list item, an HTML block of kinds 1 to 6, a block quote unless <line> is in one, whose '>'
#   lines continue it). A heading is one line, so a '<!--' in one closes on it or not at all. Otherwise CommonMark
#   shows the '<!--' as text. The caller decides first whether the '<!--' opens its line (an HTML block, which runs
#   to its close) or sits on a line of an HTML block (text). The lines ahead are re-read from FILENAME, so a caller
#   reads a file, never stdin; it runs only for such a '<!--', which is rare. Read from stdin, or from a FILENAME it
#   cannot open, it finds no close, so the '<!--' is text: the direction that reads more, never one that hides a row.
KIT_MD_INLINE_COMMENT_AWK='
function kit_md_interrupts(s,   l) {
  l = tolower(s); sub(/^ ? ? ?/, "", l)
  return (s ~ /^[ \t]*$/ || s ~ /^ ? ? ?(#+([ \t]|$)|```|~~~|>)/ ||
    s ~ /^ ? ? ?(=+|-+)[ \t]*$/ || s ~ /^ ? ? ?(\*[ \t]*\*[ \t]*\*[ \t*]*|_[ \t]*_[ \t]*_[ \t_]*)$/ ||
    s ~ /^ ? ? ?([-*+]|1[.)])[ \t]+[^ \t]/ ||
    l ~ /^<(script|pre|style|textarea)([ \t>]|$)/ || l ~ /^<!--/ || l ~ /^<\?/ || l ~ /^<![a-z]/ || l ~ /^<!\[cdata\[/ \
    || l ~ /^<\/?(address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h1|h2|h3|h4|h5|h6|head|header|hr|html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul)([ \t]|\/?>|$)/)
}
function kit_md_inline_closes(line,   q, ln, k, f) {
  # Read from stdin, FILENAME is "" or "-": a getline from "" is fatal in BSD awk and one from "-" eats the
  # input still to come. No such re-read is made; the opener is text, so the lines after it are read.
  if (FILENAME == "" || FILENAME == "-") return 0
  q = (line ~ /^ ? ? ?>/); while (line ~ /^ ? ? ?>/) sub(/^ ? ? ?> ?/, "", line)
  if (line ~ /^ ? ? ?#+([ \t]|$)/) return 0
  k = 0; f = 0
  while ((getline ln < FILENAME) > 0) {
    if (++k <= FNR) continue
    sub(/\r$/, "", ln)
    if (q && ln ~ /^ ? ? ?>/) while (ln ~ /^ ? ? ?>/) sub(/^ ? ? ?> ?/, "", ln)
    if (kit_md_interrupts(ln)) break
    if (ln ~ /--!?>/) { f = 1; break }
  }
  close(FILENAME); return f
}
'

# kit_decision_register_retired <file> <id-shape>
#   Echoes, one per line, every id retired under "## Retired ids" — HTML comment spans stripped
#   first (the shipped register names example ids inside one; '<!-->' and '<!--->' are whole,
#   empty comments that close where they open, a comment closes at '-->' or '--!>', and a '<!--' with no close after
#   it on its line opens one at its line's start, up to 3 spaces in with no comment before it, where CommonMark opens an
#   HTML block, or inline where a close follows within its paragraph (KIT_MD_INLINE_COMMENT_AWK above); elsewhere
#   CommonMark shows it, and the row it holds or that follows retires its id), anchored on the row's FIRST backticked
#   id (a retired row names its live successor in the same sentence).
# ALWAYS RETURNS 0 — see kit_decision_register_live.
kit_decision_register_retired() {
  local file="$1" shape="$2" _kit_reg_what="${_kit_reg_label:-$1}"
  [ -f "$file" ] || return 0
  # The section is cut here, not by a sed in front: the inline-comment test re-reads the file for the lines ahead.
  LC_ALL=C _kit_reg_run awk "$KIT_MD_INLINE_COMMENT_AWK"'BEGIN{c=0}
          /^## Retired ids/ && !sec { sec=1; next }
          sec && /^## / { sec=0; next }
          !sec { next }
          { line=$0; wasc=c; op=0; blk=(c && cb) || (!c && $0 ~ /^ ? ? ?<!--/)
            while (1) {
              if (c) { if (!match(line,/--!?>/)) { line=""; break }
                       line=substr(line,RSTART+RLENGTH); c=0; continue }
              i=index(line,"<!--"); if (!i) break
              rest=substr(line,i+4); line=substr(line,1,i-1)
              if (rest ~ /^-?>/) { line=line substr(rest,(substr(rest,1,1)==">") ? 2 : 3); op=1; continue }
              if (match(rest,/--!?>/)) { line=line substr(rest,RSTART+RLENGTH); op=1; continue }
              if (!wasc && !op && line ~ /^ ? ? ?$/) { c=1; cb=1; break }
              if (!blk && kit_md_inline_closes($0)) { c=1; cb=0; break }
              line=line "<!--" rest; break }
            print line }' "$file" 2>/dev/null \
    | _kit_reg_run grep -oE "^[[:space:]]*\`${shape}\`" \
    | _kit_reg_run grep -oE "$shape" || true
}

# kit_decisions_touched_by_diff <repo> <old-rev> <new-rev> <path> <heading-mark>
#   Echoes, one per line, every id whose "<heading-mark><id>" entry SPAN in <new-rev>'s copy of
#   <path> overlaps a hunk of `git diff <old-rev>...<new-rev> -- <path>`. Catches both a NEW entry
#   (its heading line is itself added) and an EXISTING entry CHANGED without its heading line
#   moving (found by span, not by literal id text on an added line — an id rarely repeats inside
#   its own body).
#   A hunk that only reaches an entry's trailing blank line can flag that entry too (the span test
#   is deliberately >=, not exact) — conservative in the direction of a false REFUSAL rather than a
#   missed one, which is the correct bias for a landing precondition. An entry's span STOPS at the
#   next section heading ("## ") even where no further "### D-NN" follows it — otherwise the LAST
#   entry in a section reads as reaching every unrelated line to the next id, including a whole
#   following section's own insertions.
kit_decisions_touched_by_diff() {
  local repo="$1" old="$2" new="$3" path="$4" mark="$5"
  local branch_copy spans diffout
  branch_copy="$(kit_register_read "$repo" "$new" "$path")" || { _kit_reg_note "git could not read ${new}:${path}"; return 0; }
  [ -n "$branch_copy" ] || return 0
  # ONE PASS builds each entry's SPAN "<id> <start> <end>" directly: an entry's end is the line
  # before whichever comes first, the next "<mark><id>" heading or the next "## " section
  # boundary — so the LAST entry in a section does not read as reaching every unrelated line
  # up to the next id, possibly across a whole following section's own insertions.
  spans="$(printf '%s\n' "$branch_copy" | LC_ALL=C awk -v m="$mark" '
    index($0,m)==1 {
      if (cur != "") print cur, start, NR-1
      id=substr($0,length(m)+1); sub(/[[:space:]].*$/,"",id)
      cur=id; start=NR; next
    }
    /^## / {
      if (cur != "") { print cur, start, NR-1; cur="" }
    }
    END { if (cur != "") print cur, start, NR }
  ')"
  [ -n "$spans" ] || return 0

  # A branch with NO hunk in <path> is the common case (most landings touch no register entry
  # at all), and under the caller's `pipefail` an empty `grep '^@@'` — nothing to loop over — must
  # not read as this FUNCTION failing: the `while` still ran zero times, correctly. `|| true`
  # guards the whole pipeline, including `sort -u` on empty input.
  # A diff that fails is a failed read, never "no entry changed": that reading lets an entry the branch added land.
  diffout="$(GIT_DIFF_OPTS="" git -C "$repo" diff --no-ext-diff --no-textconv --text --inter-hunk-context=0 --unified=0 "${old}...${new}" -- "$path" 2>/dev/null)" || { _kit_reg_note "git could not diff ${old}...${new} -- ${path}"; return 0; }
  { printf '%s\n' "$diffout" | grep '^@@' | while IFS= read -r hunk; do
      local cd_part c d end
      cd_part=$(printf '%s' "$hunk" | sed -E 's/^@@ -[0-9]+(,[0-9]+)? \+([0-9]+(,[0-9]+)?).*/\2/')
      c=${cd_part%%,*}
      if [ "$cd_part" = "$c" ]; then d=1; else d=${cd_part#*,}; [ "$d" -eq 0 ] && d=1; fi
      end=$(( c + d - 1 ))
      printf '%s\n' "$spans" | LC_ALL=C awk -v lo="$c" -v hi="$end" '$2 <= hi && $3 >= lo && $1 ~ /[A-Za-z0-9]$/ { print $1 }'
    done | sort -u; } || true
}

# kit_decisions_cited <file> <id-shape>
#   Echoes, one per line, every id a '[decision: ...]' MARKER in <file> cites — never a bare
#   mention: the brackets and the label are what make a sentence a citation rather than prose
#   about one. <id-shape> is the register's own declared id pattern (e.g. 'D-[0-9]+', REGISTERS'
#   third field) — never re-typed by a caller. The id's literal letter+hyphen head (e.g. 'D-') is
#   derived FROM <id-shape> here (everything before its first regex metacharacter), so a caller
#   passes the one string check-board.sh already declares, not a second copy of its head.
#
#   Recognises, inside one pair of brackets: the 'decision' label in any case ('[Decision: ...]'
#   as freely as '[decision: ...]'); the colon's space OPTIONAL and reusable to any width
#   ('[decision:D-001]' and '[decision:   D-001]' both cite); a comma-separated LIST
#   ('[decision: D-005, D-093]', every id named); and a '..'-joined RANGE between two ids sharing
#   one prefix ('[decision: D-005..D-007]', citing D-005 through D-007 inclusive) — a Unicode dash in
#   either id (en/em/figure/minus, the same set lib/attrib-trailer.sh folds) is read as the plain
#   '-' first, so a pasted 'D–005' cites the same id as a typed 'D-005'. '..' itself is the ONLY
#   range separator: an id's OWN hyphen is part of <id-shape>, so a single '-' between two ids is
#   indistinguishable from one id's own prefix and is read as prose, not a range. Trailing spaces
#   before the closing bracket are tolerated.
#
#   The kit's own illustrative marker, '[decision: D-NN]' (a literal 'NN'), never matches: 'NN'
#   is not digits, so it fails <id-shape> the same way a real typo would, on every surface this
#   reads. A bare mention with no brackets ('per D-NN') is not a citation and is never returned —
#   a caller that wants that population counts it separately, against this function's count.
# ALWAYS RETURNS 0 — see kit_decision_register_live.
kit_decisions_cited() {
  local file="$1" shape="$2" _kit_reg_what="${_kit_reg_label:-$1}"
  [ -f "$file" ] || return 0
  # The id's literal head, for the range reader below: everything in <id-shape> before its first
  # regex metacharacter ('D-[0-9]+' -> 'D-'). A shape with no metacharacter at all (a bare
  # literal id, no register ever declares one) heads itself; harmless either way, since the
  # range arm only fires when BOTH bounds already matched the full <id-shape>.
  local prefix
  prefix="$(printf '%s' "$shape" | sed -E 's/[].[^$*+?(){|\\].*$//')"
  local marker='\[[Dd][Ee][Cc][Ii][Ss][Ii][Oo][Nn][[:space:]]*:[[:space:]]*[^]]*[[:space:]]*\]'
  local _dc_hit _dc_inner _dc_tok _dc_lo _dc_hi _dc_lo_n _dc_hi_n _dc_w _dc_i _dc_oifs
  # The OUTER loop is the only one reading a pipe's stdin: a `while read` nested inside another
  # `while read`'s own piped body shares the same fd 0 in this shell and silently drops lines
  # (the inner loop must never itself be fed by `|`). Each marker's inner
  # list is split with `set --` under a scoped IFS instead, never a second pipe.
  while IFS= read -r _dc_hit; do
    # Strip the label and the brackets, leaving only what is between ':' and ']'.
    _dc_inner="${_dc_hit#*:}"; _dc_inner="${_dc_inner%]}"
    _dc_oifs="$IFS"; IFS=','; set -- $_dc_inner; IFS="$_dc_oifs"
    for _dc_tok in "$@"; do
      _dc_tok="$(printf '%s' "$_dc_tok" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
      case "$_dc_tok" in
        *..*)
          _dc_lo="${_dc_tok%%..*}"; _dc_hi="${_dc_tok##*..}"
          printf '%s' "$_dc_lo" | _kit_reg_run grep -qE "^${shape}\$" || continue
          printf '%s' "$_dc_hi" | _kit_reg_run grep -qE "^${shape}\$" || continue
          _dc_lo_n="${_dc_lo#"$prefix"}"; _dc_hi_n="${_dc_hi#"$prefix"}"
          _dc_w=${#_dc_lo_n}
          case "$_dc_lo_n$_dc_hi_n" in *[!0-9]*) continue ;; esac
          [ "$((10#$_dc_lo_n))" -le "$((10#$_dc_hi_n))" ] || continue
          for ((_dc_i = 10#$_dc_lo_n; _dc_i <= 10#$_dc_hi_n; _dc_i++)); do
            printf '%s%0*d\n' "$prefix" "$_dc_w" "$_dc_i"
          done
          ;;
        *)
          printf '%s' "$_dc_tok" | _kit_reg_run grep -qE "^${shape}\$" && printf '%s\n' "$_dc_tok"
          ;;
      esac
    done
  done < <(
    _kit_reg_run grep -IaoE "$marker" "$file" 2>/dev/null | _kit_reg_run kit_normalize_hyphens
  )
  return 0
}

# kit_ruling_state <text of a Ruling field, after its `**Ruling.**` label>
#   Prints WITHDRAWN or WORKING DEFAULT when that token heads the field, nothing otherwise. A
#   leading backtick, `*`, `_` or space is skipped, so the token reads the same bare as in the
#   backticks the register's format text shows it in. The ONE reader of that head: ask.sh and the
#   register-shape report both ask it, so they cannot disagree about the spelling it accepts. The
#   report upper-cases the field first so a lower-case token still counts there; ask.sh passes the
#   text as written, so a lower-case token is no state to it.
kit_ruling_state() {
  local _krs_head
  _krs_head="$(printf '%s' "$1" | sed 's/^[`*_[:space:]]*//')"
  case "$_krs_head" in
    WITHDRAWN*)         printf 'WITHDRAWN\n' ;;
    "WORKING DEFAULT"*) printf 'WORKING DEFAULT\n' ;;
  esac
  return 0
}

# kit_decisions_cited_many <id-shapes, one per line>
#   kit_decisions_cited's answer for many files in one pass. Reads `<number><TAB><marker>` lines, a file's together, and prints
#   `<number><TAB><id>` for every id cited: file by file, and within one shape by shape. The rules are that function's, and a
#   change to either belongs in both; case_the_citation_pass_of_many_files_agrees_with_the_reader_of_one holds them equal. The
#   shape is matched by grep there and here, once for all the ids. Returns 1 when a stage failed, and the caller then asks
#   kit_decisions_cited file by file, which names what it could not read.
kit_decisions_cited_many() {
  local _cm_tok _cm_words _cm_shape _cm_acc="" _cm_ok _cm_rc _cm_nl=$'\n'
  # each marker cut at its commas; a tab inside an item stays, since only the first one parts the number from it
  _cm_tok="$(set -o pipefail; kit_normalize_hyphens | LC_ALL=C awk '
    { i = index($0, "\t"); k = substr($0, 1, i - 1); s = substr($0, i + 1); sub(/^[^:]*:/, "", s); sub(/\]$/, "", s)
      m = split(s, p, ","); for (j = 1; j <= m; j++) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", p[j]); if (p[j] != "") print "T\t" k "\t" p[j] } }')" || return 1   # return-class: predicate
  [ -n "$_cm_tok" ] || return 0
  _cm_words="$(printf '%s\n' "$_cm_tok" | LC_ALL=C awk '
    function w(t) { if (t != "" && !(t in seen)) { seen[t] = 1; print t } }
    { t = substr($0, 3); t = substr(t, index(t, "\t") + 1); i = index(t, ".."); if (!i) { w(t); next }
      w(substr(t, 1, i - 1)); while (i = index(t, "..")) t = substr(t, i + (substr(t, i + 2, 1) == "." ? 1 : 2)); w(t) }')" || return 1   # return-class: predicate
  while IFS= read -r _cm_shape; do
    [ -n "$_cm_shape" ] || continue
    _cm_rc=0; _cm_ok="$(printf '%s\n' "$_cm_words" | grep -aE "^${_cm_shape}\$" 2>/dev/null)" || _cm_rc=$?
    [ "$_cm_rc" -le 1 ] || return 1   # return-class: predicate
    # S: a shape begins, by its literal head (kit_decisions_cited says what that is); A: a word it accepts
    _cm_acc="${_cm_acc}S$(printf '\t%s' "$_cm_shape" | sed -E 's/[].[^$*+?(){|\\].*$//')$_cm_nl"
    [ -z "$_cm_ok" ] || _cm_acc="${_cm_acc}A	${_cm_ok//$_cm_nl/${_cm_nl}A	}$_cm_nl"
  done <<< "$1"
  printf '%s%s\n' "$_cm_acc" "$_cm_tok" | LC_ALL=C awk '
    function flush(    s, j, t, i, lo, hi, w, a, z, x) {
      for (s = 1; s <= ns; s++) for (j = 1; j <= nt; j++) {
        t = tok[j]; i = index(t, "..")
        if (!i) { if ((s, t) in ok) print key "\t" t; continue }
        lo = substr(t, 1, i - 1); while (i = index(t, "..")) t = substr(t, i + (substr(t, i + 2, 1) == "." ? 1 : 2)); hi = t
        if (!((s, lo) in ok) || !((s, hi) in ok)) continue
        if (index(lo, head[s]) == 1) lo = substr(lo, length(head[s]) + 1)
        if (index(hi, head[s]) == 1) hi = substr(hi, length(head[s]) + 1)
        if ((lo hi) ~ /[^0-9]/) continue
        w = length(lo); z = hi + 0
        for (a = lo + 0; a <= z; a++) { x = sprintf("%d", a); while (length(x) < w) x = "0" x; print key "\t" head[s] x }
      }
      nt = 0
    }
    { c = substr($0, 1, 1); r = substr($0, 3) }
    c == "S" { head[++ns] = r; next }
    c == "A" { ok[ns, r] = 1; next }
    { i = index(r, "\t"); k = substr(r, 1, i - 1); if (k != key) { flush(); key = k }; tok[++nt] = substr(r, i + 1) }
    END { flush() }' || return 1   # return-class: predicate
}
