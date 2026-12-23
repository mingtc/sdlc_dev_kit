#!/usr/bin/env bash
# KIT-CLASS: KIT — the board-property checks, ONE implementation each, called by
# check-board.sh (a report) and by lib/qa-gate.sh's kit_board_property_check (a landing refusal).
# See process/EXTRACTION.md.
#
# THE PROPERTIES, one function each, named by the check-board.sh arm that reports them:
#   kit_bp_ids                [d]  frontmatter id integrity, and the declared registers' id integrity
#   kit_bp_blocks             [i]  blocks:/blocked_by: symmetry
#   kit_bp_citations          [l]  every cited register id resolves to a live entry, and none is retired
#   kit_bp_corpus             [p]  CORPUS.md forward-reference integrity
#   kit_bp_register_shape     [q]  every register entry is exactly three fields; a reopened entry is stamped
#   kit_bp_reverse_coverage   [r]  every live, non-exempt register entry is cited by a PRD
# A second copy of any of them is the one that disagrees with the first, so a fix lands here once.
#
# THE CALLER DECLARES THE OPERANDS, as globals: STATUS_FOLDERS ISSUE_ID_KEY ISSUE_ID_PATTERN
# FRONTMATTER_SCAN_LINES REGISTERS CITATION_EXCLUDE PRD_SURFACE CROSS_CUTTING_MARKER CORPUS_FILE.
# check-board.sh declares them, except STATUS_FOLDERS, which is lib/status-folders.sh's, and
# PRD_SURFACE, which is derived from scripts/config.sh; a landing reads them from the TRUNK's copies
# of those files through kit_bp_load_declarations, never from the branch it judges.
#
# EACH FUNCTION takes the tree to read as its first argument (a directory), prints the arm's lines
# on stdout, and records every finding through _bp_hit: it counts it in KIT_BP_NHITS and, when
# KIT_BP_HITS_FILE is set, appends one `<keys><TAB><text>` line to that file. A KEY names the
# finding independent of line numbers, so the same finding on two trees carries the same key; a
# finding with several parts carries several keys. The functions neither set a verdict nor exit.
# They are written to run with `set -e` off (a caller under it runs them in a subshell).
#
# If decision-register.sh or card-field.sh cannot load, this file stops defining anything: a caller sees its own
# "did not load" path rather than a reader that silently reads differently.
# shellcheck source=decision-register.sh
. "$(dirname "${BASH_SOURCE[0]}")/decision-register.sh" || return 1   # return-class: internal
# shellcheck source=card-field.sh
. "$(dirname "${BASH_SOURCE[0]}")/card-field.sh" || return 1   # return-class: internal

KIT_BP_US=$'\037'
KIT_BP_NHITS=0
KIT_BP_HITS_FILE=""
KIT_BP_CARD_FILES=()
KIT_BP_CARD_EMPTY=""
KIT_BP_COLS_READ=0
KIT_BP_SLICE_FILES=()
KIT_BP_SLICE_EMPTY=""
# When non-empty, kit_bp_citations reads only these tree-relative paths (one per line).
KIT_BP_ONLY=""
# When non-empty, kit_bp_citations skips the files under this tree-relative directory (the upgrade
# staging directory) and says how many.
KIT_BP_SKIP_DIR=""
# When non-empty, the tree is a working tree: kit_bp_tree_files reads it as git lists it.
KIT_BP_WORKTREE=""
# What kit_bp_register_shape says when no history is named (the report's default run walks none).
KIT_BP_HIST_NOTE=""
# When BOTH are set, kit_bp_register_shape also reads a register's git history: KIT_BP_HIST_REPO is
# the repository, KIT_BP_HIST_RANGE the revision range to walk. A landing sets neither.
KIT_BP_HIST_REPO=""
KIT_BP_HIST_RANGE=""
_BP_HIST_N=0
# The stamp words a reopened, amended or withdrawn entry carries, as a bold label.
_BP_STAMP_WORDS='Amended|CONFIRMED|Clarified|SUPERSEDED|WITHDRAWN|WORKING DEFAULT'
# The stamp's form, as every finding that asks for a stamp prints it.
_BP_STAMP_FORM="**<word> <YYYY-MM-DD>.** inside the entry's Ruling, <word> one of ${_BP_STAMP_WORDS//|/, }"
# The words that say one entry reopens another; a word's form and side give the direction (_bp_reopen_pairs).
_BP_REOPEN_WORDS='reopen|supersed|overturn'
# What may stand between "replaces" (or "replaced by") and the id it names: "replaces part of D-x", "replaces the ruling in D-x".
_BP_REPLACE_LEAD='[[`*_("]*((in part|partly|parts? of|all of|(the +)?(entry|ruling|decision):?( +(in|of))?) +)*[[`*_("]*'

_bp_reset() { KIT_BP_NHITS=0; }

# The wrapping the register's format text prints a mark in: backticks, bold, italics.
_BP_MARK_WRAP='[`*_]*'

# kit_bp_tree_files <tree> [<subdir>] — every file under <tree> (or its <subdir>), one tree-relative path per line, sorted. With
# KIT_BP_WORKTREE set and <tree> the root of a git work tree, only what git lists there (tracked, and
# untracked but not ignored) and never the kanban worktree. A git that cannot list is a failed read.
kit_bp_tree_files() {
  local tree="$1" sub="." all listed
  [ -z "${2:-}" ] || sub="./$2"
  all="$(cd "$tree" 2>/dev/null && find "$sub" -type f 2>/dev/null | sed 's|^\./||' | LC_ALL=C sort || true)"
  if [ -n "$KIT_BP_WORKTREE" ]; then
    if [ "$(git -C "$tree" rev-parse --is-inside-work-tree 2>/dev/null)" = true ] && [ -z "$(git -C "$tree" rev-parse --show-prefix 2>/dev/null)" ]; then
      if listed="$(set -o pipefail; git -C "$tree" ls-files -z --cached --others --exclude-standard -- "$sub" 2>/dev/null | tr '\0' '\n' | LC_ALL=C sort -u)"; then
        all="$(LC_ALL=C comm -12 <(printf '%s\n' "$all") <(printf '%s\n' "$listed"))"
      else
        _kit_reg_note "git ls-files exited non-zero listing $tree"
      fi
    fi
    all="$(printf '%s\n' "$all" | grep -v '^\.kanban-wt/' || true)"
  fi
  [ -z "$all" ] || printf '%s\n' "$all"
}

# _bp_awk <awk args> — awk read byte-wise (LC_ALL=C), because an awk that fails on a byte its locale
# cannot decode would read as "found nothing". A non-zero status is recorded in KIT_BP_FAIL_FILE
# (a file, so a failure inside $( ) is seen) with awk's own last words, which name the file, and the
# arm is then NOT a clean one: the caller reads that file and says "did not run". awk's stderr is
# otherwise dropped, as every caller dropped it before.
KIT_BP_FAIL_FILE=""
# BP_AWK_CELLS — awk source that a table-row reader prepends to its program. bp_cells(line, f) fills f[1..n]
# like awk's -F'|' split (a leading `|` makes f[1] empty) and returns n, but a pipe written `\|` stays inside
# its cell, as a `|`, the way lib/qa-gate.sh's kit_md_row_cell reads it.
BP_AWK_CELLS='
function bp_cells(line, f,    n, i, c, cur) {
  n = 0; cur = ""
  for (i = 1; i <= length(line); i++) {
    c = substr(line, i, 1)
    if (c == "\\" && substr(line, i + 1, 1) == "|") { cur = cur "|"; i++ }
    else if (c == "|") { f[++n] = cur; cur = "" }
    else cur = cur c
  }
  f[++n] = cur
  return n
}
'
_bp_awk() {
  local rc err
  { err="$(LC_ALL=C awk "$@" 2>&1 1>&3)"; rc=$?; } 3>&1
  if [ "$rc" -ne 0 ] && [ -n "${KIT_BP_FAIL_FILE:-}" ]; then
    printf 'awk exited %s: %s\n' "$rc" "$(printf '%s' "$err" | tail -n 2 | tr '\n' ' ')" >> "$KIT_BP_FAIL_FILE"
  fi
  return "$rc"   # return-class: internal
}

# _bp_hit <text> <key>... — print one finding line and record it.
_bp_hit() {
  local text="$1" keys="" k
  shift
  # A tab would split the record the landing reads back; keys and text never carry one.
  text="${text//$'\t'/ }"
  for k in "$@"; do k="${k//$'\t'/ }"; keys="${keys:+$keys$KIT_BP_US}$k"; done
  KIT_BP_NHITS=$((KIT_BP_NHITS+1))
  if [ -n "${KIT_BP_HITS_FILE:-}" ]; then printf '%s\t%s\n' "$keys" "$text" >> "$KIT_BP_HITS_FILE"; fi
  printf '%s\n' "$text"
}

# _bp_note <text> — print one finding line and count it, but never record it: a landing reads
# findings from KIT_BP_HITS_FILE only, so a note is report-only by construction.
_bp_note() { KIT_BP_NHITS=$((KIT_BP_NHITS+1)); printf '%s\n' "$1"; }

# kit_bp_load_declarations <check-board.sh text file> <config.sh text file> [<status-folders.sh text file>]
#   Sets every operand above from those files' own declarations, read by their fixed shapes and never
#   sourced; PRD_SURFACE comes from the config.sh's PRD_PREFIX. STATUS_FOLDERS comes from the third
#   file's KIT_STATUS_FOLDERS (default: lib/status-folders.sh beside the check-board.sh), or, for a
#   trunk whose check-board.sh still declares the set itself, from that declaration. Call it
#   directly, never inside $( ): the operands are globals. Returns 1 if any is missing, naming them
#   in KIT_BP_MISSING.
KIT_BP_MISSING=""
kit_bp_load_declarations() {
  local f="$1" cfg="$2" sf="${3:-$(dirname "$1")/lib/status-folders.sh}" n v missing=""
  KIT_BP_MISSING=""
  [ -f "$f" ] || { KIT_BP_MISSING="the declarations file"; return 1; }   # return-class: predicate
  v="$(kit_declared_value "$sf" KIT_STATUS_FOLDERS)" || v=""
  [ -n "$v" ] || v="$(kit_declared_value "$f" STATUS_FOLDERS)" || v=""
  if [ -n "$v" ]; then STATUS_FOLDERS="$v"; else missing="STATUS_FOLDERS"; fi
  for n in ISSUE_ID_KEY ISSUE_ID_PATTERN REGISTERS CITATION_EXCLUDE CROSS_CUTTING_MARKER; do
    v="$(kit_declared_value "$f" "$n")" || v=""
    [ -n "$v" ] || { missing="${missing:+$missing }$n"; continue; }
    printf -v "$n" '%s' "$v"
  done
  PRD_SURFACE="$(kit_prd_surface "$cfg")" || PRD_SURFACE=""
  [ -n "$PRD_SURFACE" ] || missing="${missing:+$missing }PRD_PREFIX"
  FRONTMATTER_SCAN_LINES="$(sed -n 's/^FRONTMATTER_SCAN_LINES=\([0-9][0-9]*\).*/\1/p' "$f" | head -1)"
  [ -n "$FRONTMATTER_SCAN_LINES" ] || missing="${missing:+$missing }FRONTMATTER_SCAN_LINES"
  CORPUS_FILE="$(sed -n 's/^CORPUS_FILE="\${CORPUS_FILE:-\([^}]*\)}".*/\1/p' "$f" | head -1)"
  [ -n "$CORPUS_FILE" ] || missing="${missing:+$missing }CORPUS_FILE"
  if [ -n "$missing" ]; then KIT_BP_MISSING="$missing"; return 1; fi   # return-class: predicate
  return 0
}

# kit_bp_card_files <tree> — the board's cards: every non-empty *.md directly inside each
# STATUS_FOLDERS column. Sets KIT_BP_CARD_FILES, KIT_BP_CARD_EMPTY (newline list of
# "<column>/<file>"), KIT_BP_COLS_READ (columns that exist).
kit_bp_card_files() {
  local tree="$1" folder d_dir f
  local -a cols
  KIT_BP_CARD_FILES=(); KIT_BP_CARD_EMPTY=""; KIT_BP_COLS_READ=0
  IFS='|' read -r -a cols <<< "$STATUS_FOLDERS"
  for folder in ${cols[@]+"${cols[@]}"}; do
    d_dir="$tree/progress/$folder"
    [ -d "$d_dir" ] || continue
    KIT_BP_COLS_READ=$((KIT_BP_COLS_READ+1))
    for f in "$d_dir"/*.md; do
      [ -e "$f" ] || continue
      if [ -s "$f" ]; then
        KIT_BP_CARD_FILES+=("$f")
      else
        KIT_BP_CARD_EMPTY="${KIT_BP_CARD_EMPTY}${folder}/$(basename "$f")"$'\n'
      fi
    done
  done
}

# kit_bp_slice_files <tree> — the slice cards: every non-empty *.md in a status column of
# progress/subtasks/<parent>/ or progress/done/subtasks/<parent>/. Sets KIT_BP_SLICE_FILES and
# KIT_BP_SLICE_EMPTY (newline list of paths under progress/).
kit_bp_slice_files() {
  local tree="$1" folder f
  local -a cols
  KIT_BP_SLICE_FILES=(); KIT_BP_SLICE_EMPTY=""
  IFS='|' read -r -a cols <<< "$STATUS_FOLDERS"
  for folder in ${cols[@]+"${cols[@]}"}; do
    for f in "$tree"/progress/subtasks/*/"$folder"/*.md "$tree"/progress/done/subtasks/*/"$folder"/*.md; do
      [ -e "$f" ] || continue
      if [ -s "$f" ]; then
        KIT_BP_SLICE_FILES+=("$f")
      else
        KIT_BP_SLICE_EMPTY="${KIT_BP_SLICE_EMPTY}${f#"$tree/progress/"}"$'\n'
      fi
    done
  done
}

# kit_bp_registers_present <tree> — the declared register paths that exist in <tree>, one per line.
kit_bp_registers_present() {
  local tree="$1" path mark shape
  while IFS='|' read -r path mark shape; do
    [ -n "$path" ] || continue
    [ -f "$tree/$path" ] && printf '%s\n' "$path"
  done <<< "$(printf '%s\n' "$REGISTERS")"
  return 0
}

# _bp_id_pass <tree> <id pattern> <what to do about a duplicate> <file>... — one awk pass over the
# files' frontmatter ids; one `<key><TAB><text>` line per finding.
# THE KEY NAMES THE FILE, NOT ITS COLUMN. A landing refuses a finding whose key the trunk does not report, and a card moves
# between columns (by its own landing, by a slice's move, by a branch), so a key that carried the path re-keyed a finding the
# trunk already had and refused it as introduced. A per-file finding is keyed by the file's name; the DUPLICATE finding by
# its id and the sorted names of the files that carry it, so a partner swapped for a new file of the same id is a new key where
# a count would not move. The printed text keeps the full paths. A slice card's name carries its parent (_BP_KNAME_AWK), because
# cards and slices are read in separate passes and a card and a slice of one name would otherwise share a key. Two files of one
# name in one pass (a card copied into a second column) keep their paths as keys, so neither can stand in for the other's finding.
# _BP_KNAME_AWK — the awk function that names a file in a [d] key: its file name, and for a slice card (subtasks/<parent>/<column>/<file>,
# under progress/ or progress/done/) the parent before it, which no move of the slice between its columns changes.
_BP_KNAME_AWK='function kname(p,  b, q) {
  b = p; sub(/.*\//, "", b)
  if (match(p, /(^|\/)subtasks\/[^\/]+\/[^\/]+\/[^\/]+$/)) { q = substr(p, RSTART, RLENGTH); sub(/^\/?subtasks\//, "", q); sub(/\/.*/, "", q); return q "/" b }
  return b
}
'
_bp_id_pass() {
  local tree="$1" idpat="$2" renum="$3"
  shift 3
  _bp_awk -v key="$ISSUE_ID_KEY" -v pat="$idpat" -v renum="$renum" -v scan="$FRONTMATTER_SCAN_LINES" \
          -v root="$tree/" -v dq='"' -v sq="'" "$_BP_KNAME_AWK"'
      function short(p) { s = p; sub("^" root, "", s); return s }
      function norm(x,  i, d) {
        i = match(x, /-[0-9]+$/); if (!i) return x
        d = substr(x, i + 1); sub(/^0+/, "", d); if (d == "") d = "0"
        return substr(x, 1, i) d
      }
      FNR == 1 { n++; path[n] = FILENAME; val[n] = ""; inf = 0; closed = 0; got = 0 }
      # The OPENING fence: the first bare `---` within the first `scan` lines. It is
      # deliberately not required on line 1: a card minted from a template carries an HTML
      # comment above it.
      !closed && !inf && FNR <= scan && /^---[[:space:]]*$/ { inf = 1; next }
      inf && /^---[[:space:]]*$/ { inf = 0; closed = 1; next }
      inf && !got && $0 ~ ("^" key ":") {  # card-read-exempt: id: of every card, read with a tolerant fence and quotes stripped so a malformed id is diagnosed
        v = $0
        sub("^" key ":[[:space:]]*", "", v)  # card-read-exempt: the same read
        sub(/[[:space:]]*#.*$/, "", v)        # strip an inline frontmatter comment
        gsub(dq, "", v); gsub(sq, "", v)      # and any quoting around the value
        sub(/[[:space:]]+$/, "", v)
        val[n] = v; got = 1
        next
      }
      END {
        for (i = 1; i <= n; i++) nb[kname(short(path[i]))]++
        for (i = 1; i <= n; i++) {
          base = path[i]; sub(/.*\//, "", base)
          kn = kname(short(path[i]))
          fk = (nb[kn] > 1 ? short(path[i]) : kn)   # the key: the file name (a slice: <parent>/<name>), or the path when two files share it
          fid = ""
          if (match(base, "^" pat)) fid = substr(base, 1, RLENGTH)
          v = val[i]
          if (v == "") {
            printf "d:noid:%s\t    ⚠ %s: no %s: line in its frontmatter block — every id-based lookup (git log --grep, move-issue.sh, the Activity trail) keys on it; add it, matching the filename\n", fk, short(path[i]), key
            continue
          }
          if (v !~ ("^" pat "$")) {
            printf "d:malformed:%s:%s\t    ⚠ %s: malformed %s: %s — expected the %s shape; correct it to match the filename\n", fk, v, short(path[i]), key, v, pat
            continue
          }
          if (fid != "" && v != fid) {
            printf "d:disagree:%s\t    ⚠ %s: frontmatter %s: %s DISAGREES with its filename prefix %s — one of the two is wrong; make them match (rename the file, or correct the frontmatter — whichever is the stray)\n", fk, short(path[i]), key, v, fid
          }
          k = norm(v)    # an id is its integer: X-1, X-01 and X-001 are one number
          if (!(k in first)) first[k] = v
          seen[k] = seen[k] ", " short(path[i])
          count[k]++
          names[k, count[k]] = kn
          order[++m] = k
        }
        for (j = 1; j <= m; j++) {
          v = order[j]
          if (count[v] > 1 && !reported[v]) {
            reported[v] = 1
            files = seen[v]; sub(/^, /, "", files)
            # The key: the id and the names of its files, sorted (an insertion sort; POSIX awk has none), so the order of the read is not in it.
            for (a = 1; a <= count[v]; a++) srt[a] = names[v, a]
            for (a = 2; a <= count[v]; a++) { t = srt[a]; for (c = a - 1; c >= 1 && srt[c] > t; c--) srt[c + 1] = srt[c]; srt[c + 1] = t }
            dn = srt[1]; for (a = 2; a <= count[v]; a++) dn = dn "," srt[a]
            printf "d:dup:%s:%s\t    ⚠ DUPLICATE %s: %s is carried by %d files: %s — %s\n", first[v], dn, key, first[v], count[v], files, renum
          }
        }
      }
    ' "$@" 2>/dev/null
}

# ── [d] Frontmatter id integrity ─────────────────────────────────────────────
# Every column in STATUS_FOLDERS (done/ included: a new mint can collide with an archived issue),
# and every slice card (kit_bp_slice_files), whose id is <parent id>-s<digits>.
# One awk pass reports a DUPLICATE id, an id that DISAGREES with its filename prefix, a MISSING or
# MALFORMED id. Read from the frontmatter block only, never a whole-file grep: an id quoted in
# prose or an Activity line is not a declaration. A finding, never a crash. Then the same
# invariant for the declared registers: two legs minting one id in different sections of an
# append-only register merge with no textual conflict, so only a check sees it.
kit_bp_ids() {
  local tree="$1" f d_out dk dt
  local reg_path reg_mark reg_shape reg_file reg_ids reg_total reg_distinct reg_max reg_dupes
  local reg_read=0 reg_skipped=0 d_reg_note rk dupe e _kit_reg_what=""
  local -a rkeys
  _bp_reset
  kit_bp_card_files "$tree"
  kit_bp_slice_files "$tree"
  # An empty file is keyed as _bp_id_pass keys a file (kname: its name, a slice's with its parent), or by its path when two empty files share that name.
  while IFS=$'\t' read -r dk e; do
    [ -n "$e" ] || continue
    _bp_hit "    ⚠ progress/$e: empty file — it carries no ${ISSUE_ID_KEY}: at all; restore it or remove it" "d:empty:$dk"
  done <<< "$(printf '%s' "$KIT_BP_CARD_EMPTY$KIT_BP_SLICE_EMPTY" | _bp_awk "$_BP_KNAME_AWK"'
      NF { p[++n] = $0; k[n] = kname($0); c[k[n]]++ }
      END { for (i = 1; i <= n; i++) print (c[k[i]] > 1 ? "progress/" p[i] : k[i]) "\t" p[i] }')"
  d_out=""
  if [ "${#KIT_BP_CARD_FILES[@]}" -gt 0 ]; then
    d_out="$(_bp_id_pass "$tree" "$ISSUE_ID_PATTERN" "renumber the LATER mint (./scripts/next-id.sh gives the next free number) and rename its file, branch and Activity trail to match" "${KIT_BP_CARD_FILES[@]}")"
  fi
  if [ "${#KIT_BP_SLICE_FILES[@]}" -gt 0 ]; then
    d_out="$d_out${d_out:+
}$(_bp_id_pass "$tree" "${ISSUE_ID_PATTERN}-s[0-9]+" "give the later slice a suffix no other slice of its parent holds, and rename its file to match" "${KIT_BP_SLICE_FILES[@]}")"
  fi
  if [ -n "$d_out" ]; then
    while IFS=$'\t' read -r dk dt; do
      [ -n "$dk" ] || continue
      _bp_hit "$dt" "$dk"
    done <<< "$d_out"
  fi

  # The highest id is computed ORDER-INDEPENDENTLY (a register grouped by section puts later ids
  # above earlier ones, so `tail -1` is not the max): mint from the printed value. An absent
  # register SKIPS with its reason.
  while IFS='|' read -r reg_path reg_mark reg_shape; do
    [ -n "$reg_path" ] || continue
    reg_file="$tree/$reg_path"
    _kit_reg_what="$reg_file"
    if [ ! -f "$reg_file" ]; then
      echo "    $reg_path: not present  (skipped — this project keeps no register there)"
      reg_skipped=$((reg_skipped+1)); continue
    fi
    # Every id in the file, in the order the file happens to hold them.
    # A heading that opens like an entry but whose id runs into other text (a colon straight after the
    # id) is read by no arm; named here so it is not silently absent from every count below.
    while IFS= read -r e; do
      [ -n "$e" ] || continue
      _bp_hit "    ⚠ $reg_path: heading '${e:0:80}' — its id is followed by something other than a space or the end of the line, so no arm reads it as an entry; put a space after the id" "d:regboundary:$reg_path:$e"
    done <<< "$(_kit_reg_run grep -E "^${reg_mark}${reg_shape}" "$reg_file" 2>/dev/null | _kit_reg_run grep -vE "^${reg_mark}${reg_shape}([[:space:]]|\$)" || true)"
    reg_ids="$(kit_decision_register_live "$reg_file" "$reg_mark" "$reg_shape")"
    if [ -z "$reg_ids" ]; then
      # "0 entry headings" must be falsifiable: look for the id shape anywhere and say which.
      if _kit_reg_run grep -qE "$reg_shape" "$reg_file" 2>/dev/null; then
        _bp_hit "    ⚠ $reg_path: 0 '${reg_mark}${reg_shape}' entry headings, but the file DOES carry '${reg_shape}' elsewhere — the entry SHAPE has drifted off its declared form, so every reading below (duplicates, the highest id) covers nothing while reporting nothing wrong" "d:regshape:$reg_path"
      else
        # Stated limit: an id written without its declared separator (D01 for D-NN) matches
        # neither look; closing it needs an id-prefix field in REGISTERS.
        echo "    $reg_path: 0 '${reg_mark}${reg_shape}' entry headings, and no line anywhere in the file carries '${reg_shape}' either  (nothing to check yet — an id written without its declared separator would still be invisible here)"
      fi
      continue
    fi
    reg_total="$(printf '%s\n' "$reg_ids" | grep -c .)"
    reg_distinct="$(printf '%s\n' "$reg_ids" | sort -u | grep -c .)"
    # ORDER-INDEPENDENT max: a numeric sort on the digits. `sed -E`, not a BSD-hostile `\+`.
    reg_max="$(printf '%s\n' "$reg_ids" | sed -E 's/[^0-9]*([0-9]+)$/\1/' | sort -n | tail -1)"
    reg_dupes="$(printf '%s\n' "$reg_ids" | sort | uniq -d | tr '\n' ' ' | sed 's/ $//')"
    if [ -n "$reg_dupes" ]; then
      rkeys=()
      for dupe in $reg_dupes; do rkeys+=("d:regdup:$reg_path:$dupe"); done
      _bp_hit "    ⚠ $reg_path: DUPLICATE id(s): $reg_dupes  — every reference to them is ambiguous; renumber the later one and its citations" "${rkeys[@]}"
    fi
    reg_read=$((reg_read+1))
    echo "    $reg_path: $reg_total entry heading(s), $reg_distinct distinct, highest id number $reg_max (max over ALL headings, not the file's last line)"
  done <<< "$(printf '%s\n' "$REGISTERS")"
  # The clearance names what it covered: a skipped register is never reported as distinct.
  if [ "$KIT_BP_NHITS" -eq 0 ]; then
    d_reg_note=""
    if   [ "$reg_read" -gt 0 ] && [ "$reg_skipped" -gt 0 ]; then d_reg_note="; ids distinct in the $reg_read register(s) read, $reg_skipped skipped"
    elif [ "$reg_read" -gt 0 ];                            then d_reg_note="; ids distinct in every declared register"
    elif [ "$reg_skipped" -gt 0 ];                         then d_reg_note="; NO register was read ($reg_skipped skipped) — this pass says nothing about them"
    fi
    if [ "$KIT_BP_COLS_READ" -eq 0 ] && [ "${#KIT_BP_SLICE_FILES[@]}" -eq 0 ]; then
      echo "    – no column of STATUS_FOLDERS exists in this source, so no card was read  (skipped)${d_reg_note}"
    else
      [ "${#KIT_BP_SLICE_FILES[@]}" -eq 0 ] || d_reg_note="; ${#KIT_BP_SLICE_FILES[@]} slice card(s) read too$d_reg_note"
      echo "    ✓ none (every ${ISSUE_ID_KEY}: unique across the $KIT_BP_COLS_READ column(s) read and matching its filename${d_reg_note})"
    fi
  fi
  return 0
}

# ── [i] blocks: / blocked_by: symmetry ───────────────────────────────────────
# In both directions; each asymmetric pair fires once and names both cards (either may be the
# stray). A dangling reference is a different finding from an asymmetry and prints as one.
# The count line separates "nothing to check" from "checked, nothing wrong".
kit_bp_blocks() {
  local tree="$1" i_out line f id it
  _bp_reset
  kit_bp_card_files "$tree"
  if [ "${#KIT_BP_CARD_FILES[@]}" -eq 0 ]; then
    echo "      – no issue file on the board  (skipped)"
    return 0
  fi
  # One record per card (C) and per declared item (B blocks, D blocked_by), read through the one list reader.
  i_out="$( { for f in "${KIT_BP_CARD_FILES[@]}"; do
                id="$(kit_card_field "$f" id)"
                [ -n "$id" ] || continue
                printf 'C\t%s\n' "$id"
                kit_card_list "$f" blocks     | while IFS= read -r it; do printf 'B\t%s\t%s\n' "$id" "$it"; done
                kit_card_list "$f" blocked_by | while IFS= read -r it; do printf 'D\t%s\t%s\n' "$id" "$it"; done
              done; } | _bp_awk -F'\t' '
    $1 == "C" { CARD[$2] = 1; next }
    $1 == "B" { DECL++; B[$2 "\x1f" $3] = 1; next }
    $1 == "D" { DECL++; BB[$2 "\x1f" $3] = 1; next }
    END {
      for (k in B)  { split(k, p, "\x1f")
                      if (!(p[2] in CARD))            print "    ⚠ " p[1] " declares blocks: [" p[2] "] — " p[2] " is not on this board (a DANGLING reference, not an asymmetry: check the id)"
                      else if (!((p[2] "\x1f" p[1]) in BB)) print "    ⚠ " p[1] " declares blocks: [" p[2] "] and " p[2] " does not declare blocked_by: [" p[1] "] — either card may be the stray one" }
      for (k in BB) { split(k, p, "\x1f")
                      if (!(p[2] in CARD))            print "    ⚠ " p[1] " declares blocked_by: [" p[2] "] — " p[2] " is not on this board (a DANGLING reference, not an asymmetry: check the id)"
                      else if (!((p[2] "\x1f" p[1]) in B))  print "    ⚠ " p[1] " declares blocked_by: [" p[2] "] and " p[2] " does not declare blocks: [" p[1] "] — either card may be the stray one" }
      n = 0; for (c in CARD) n++
      printf "    %d card(s) read, %d dependency declaration(s)\n", n, DECL
    }
  ' 2>/dev/null || true)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      *⚠*) _bp_hit "$line" "i:${line#"${line%%[![:space:]]*}"}" ;;
      *)   printf '%s\n' "$line" ;;
    esac
  done <<< "$i_out"
  return 0
}

# _bp_grep_files <tree> <paths, one per line> <grep args…> — one grep over all of <paths> (relative
# to <tree>), in as few processes as the argument limit allows. Status 0 whether or not it matched;
# non-zero when a grep failed.
_bp_grep_files() {
  local tree="$1" files="$2"; shift 2
  printf '%s\n' "$files" | sed 's|^|./|' | tr '\n' '\0' \
    | ( cd "$tree" && LC_ALL=C xargs -0 sh -c 'grep "$@" /dev/null || [ $? -eq 1 ] || exit 255' kit-bp-grep "$@" )
}

# ── [l] Declared reference integrity ─────────────────────────────────────────
# Every register id cited ANYWHERE IN THE TREE, outside CITATION_EXCLUDE, resolves to a live entry,
# and no RETIRED id is cited. Two findings, printed separately: a dangling id and a retired one.
# Only text that DECLARES itself a citation is read (kit_decisions_cited); a bare id mention is
# counted, never read as a citation. Counts are printed so "nothing cited" and "all resolve" read
# differently, and the population (files read, files excluded) is printed before either verdict.
# Each exclusion in CITATION_EXCLUDE is a directory this project's own tooling writes, never the
# adopting project's own prose. With KIT_BP_ONLY set, only those paths are read.
kit_bp_citations() {
  local tree="$1" l_cites=0 l_files_read=0 l_live="" l_retired="" l_reg_named="" l_reg_read=0 l_shapes=""
  local lreg_path lreg_mark lreg_shape lreg_file l_live_n l_retired_n l_excl_named l_files lex lex_fixed
  local l_bare=0 cfile l_cids lshp cid l_cand l_n only l_skip _kit_reg_what=""
  local l_marker='\[[Dd][Ee][Cc][Ii][Ss][Ii][Oo][Nn][[:space:]]*:'
  _bp_reset
  while IFS='|' read -r lreg_path lreg_mark lreg_shape; do
    [ -n "$lreg_path" ] || continue
    lreg_file="$tree/$lreg_path"
    [ -f "$lreg_file" ] || continue
    l_reg_read=$((l_reg_read+1))
    _kit_reg_what="$lreg_file"
    l_reg_named="${l_reg_named:+$l_reg_named, }$lreg_path"
    # Every declared register's own id SHAPE, so a project with two registers of different id
    # shapes has citations of BOTH recognised below.
    l_shapes="$l_shapes
$lreg_shape"
    # § Retired ids are read through two filters (HTML comment spans stripped, then anchored on the
    # row's FIRST backticked id): lib/decision-register.sh.
    # Each register's ids are kept only if they match THAT register's own declared shape.
    l_live="$l_live
$(kit_decision_register_live "$lreg_file" "$lreg_mark" "$lreg_shape" | { _kit_reg_run grep -E "^(${lreg_shape})\$" || true; })"
    l_retired="$l_retired
$(kit_decision_register_retired "$lreg_file" "$lreg_shape" | { _kit_reg_run grep -E "^(${lreg_shape})\$" || true; })"
  done <<< "$(printf '%s\n' "$REGISTERS")"
  l_live="$(printf '%s\n' "$l_live" | _bp_awk 'NF' | sort -u || true)"
  l_retired="$(printf '%s\n' "$l_retired" | _bp_awk 'NF' | sort -u || true)"
  l_shapes="$(printf '%s\n' "$l_shapes" | _bp_awk 'NF' | sort -u || true)"
  l_live_n="$(printf '%s\n' "$l_live" | grep -c . || true)"
  l_retired_n="$(printf '%s\n' "$l_retired" | grep -c . || true)"

  echo "    register(s) read: $l_reg_named — $l_live_n live id(s), $l_retired_n retired id(s)"
  # THE POPULATION: every file under the tree, less CITATION_EXCLUDE's prefixes. Named here, not
  # just filtered silently — the printed exclusion list IS the arm's population statement.
  l_excl_named="$(printf '%s\n' "$CITATION_EXCLUDE" | grep -c . || true)"
  l_files="$(kit_bp_tree_files "$tree")"
  while IFS= read -r lex; do
    [ -n "$lex" ] || continue
    # A literal PREFIX match on the exclusion path (fixed-string, anchored), never a substring or
    # a regex: "scripts/" must not also drop a "somescripts/" false hit, and the exclusion's own
    # literal "." must not act as a wildcard.
    lex_fixed="$(printf '%s' "$lex" | sed 's/[.[\*^$/]/\\&/g')"
    l_files="$(printf '%s\n' "$l_files" | grep -v -E "^${lex_fixed}" || true)"
  done <<< "$(printf '%s\n' "$CITATION_EXCLUDE")"
  l_skip=0
  if [ -n "$KIT_BP_SKIP_DIR" ]; then
    l_skip="$(printf '%s\n' "$l_files" | grep -c -F -e "$KIT_BP_SKIP_DIR/" || true)"
    l_files="$(printf '%s\n' "$l_files" | grep -v -F -e "$KIT_BP_SKIP_DIR/" || true)"
  fi
  echo "    population: every file in this source except: $(printf '%s' "$CITATION_EXCLUDE" | tr '\n' ' ')($l_excl_named path(s) excluded — see CITATION_EXCLUDE's header for why each one is)$( [ "$l_skip" -gt 0 ] && printf '; skipped %s staged file(s) in %s/' "$l_skip" "$KIT_BP_SKIP_DIR" )"
  if [ -n "$KIT_BP_ONLY" ]; then
    only="$KIT_BP_ONLY"
    l_files="$(printf '%s\n' "$l_files" | grep -Fxf <(printf '%s\n' "$only") || true)"
  fi
  l_files_read="$(printf '%s\n' "$l_files" | grep -c . || true)"
  # ONE PASS FINDS THE CITING FILES, so a whole-tree read starts no process per file: only a file that
  # holds a marker's opening is read one by one. A batched read that fails reads every file that way
  # instead, so the failing one is named and the arm says it did not run.
  l_cand=""
  if [ -n "$KIT_BP_ONLY" ]; then
    l_cand="$l_files"   # a landing's touched files: few, each read one by one
  elif [ "$l_files_read" -gt 0 ]; then
    if l_cand="$(_bp_grep_files "$tree" "$l_files" -laiE -e "$l_marker" 2>/dev/null)"; then
      l_cand="$(printf '%s\n' "$l_cand" | sed 's|^\./||')"
    else
      l_cand="$l_files"
    fi
  fi
  while IFS= read -r cfile; do
    [ -n "$cfile" ] || continue
    # Every declared register's own id shape is read against this file — almost always one shape,
    # read once; each occurrence is counted once per shape it matches.
    l_cids=""
    while IFS= read -r lshp; do
      [ -n "$lshp" ] || continue
      l_cids="$l_cids
$(kit_decisions_cited "$tree/$cfile" "$lshp" || true)"
    done <<< "$l_shapes"
    while IFS= read -r cid; do
      [ -n "$cid" ] || continue
      l_cites=$((l_cites+1))
      if grep -qx -- "$cid" <<< "$l_retired"; then
        _bp_hit "    ⚠ $cfile cites $cid, which is RETIRED — a retired id is never reused, so this citation resolves to nothing; re-point it at the ruling that replaced it, or drop it" "l:retired:$cfile:$cid"
      elif ! grep -qx -- "$cid" <<< "$l_live"; then
        _bp_hit "    ⚠ $cfile cites $cid, which is NOT an entry in $l_reg_named — a dangling citation; fix the id, or add the ruling it names" "l:dangling:$cfile:$cid"
      fi
    done <<< "$(printf '%s\n' "$l_cids" | _bp_awk 'NF')"
  done <<< "$l_cand"
  # A bare id mention OUTSIDE any '[decision: ...]' bracket is never read as a citation above.
  # Counted here, over every file at once, by blanking every marker SPAN first (so an id already
  # counted as a citation is not counted twice), then matching the id shape(s) on what is left.
  while IFS= read -r lshp; do
    [ -n "$lshp" ] && [ "$l_files_read" -gt 0 ] || continue
    l_n="$({ _bp_grep_files "$tree" "$l_files" -haE -e . 2>/dev/null || true; } \
      | sed -E "s/${l_marker}[[:space:]]*[^]]*[[:space:]]*\]//g" | grep -oE "$lshp" 2>/dev/null | grep -c . || true)"
    l_bare=$((l_bare + ${l_n:-0}))
  done <<< "$l_shapes"
  if [ "$KIT_BP_NHITS" -eq 0 ]; then
    if [ "$l_cites" -eq 0 ]; then
      echo "    ✓ none ($l_files_read file(s) read, 0 citations found — nothing cites the register yet)"
    else
      echo "    ✓ none (all $l_cites citation(s) across $l_files_read file(s) resolve to a live entry; none cites a retired id)"
    fi
  fi
  echo "    population checked: $l_cites marker-form citation(s) against $l_bare bare id mention(s) outside a '[decision: ...]' marker, across $l_files_read file(s) — a bare mention is read, never silently counted as a citation"
  return 0
}

# ── [p] CORPUS forward-reference integrity ───────────────────────────────────
# requirements/CORPUS.md's manifest `Status` column. Each finding is single-ended (the marker or
# the row is wrong, no second party). Three findings, printed separately:
#   - a `forward-referenced (<ISSUE-ID>)` naming an id that is in NO column of STATUS_FOLDERS;
#   - a `forward-referenced (<ISSUE-ID>)` naming an id that HAS reached a landed column
#     (progress/done/ or progress/qa_complete/) while the row's own Status is still the marker;
#   - any `forward-referenced (SEED step <N>)` marker once day one has closed.
# <graduated> is `1` once day one has closed, `0` before, and empty when the caller cannot say
# (the SEED-step finding is then not evaluated). Cannot see a row left with NO marker at all.
kit_bp_corpus() {
  local tree="$1" graduated="${2:-}"
  local p_known="" p_landed="" pcol pf pbase p_rows prow pid p_seen=0
  _bp_reset
  if [ ! -f "$tree/$CORPUS_FILE" ]; then
    echo "      – $CORPUS_FILE not present  (skipped — no manifest to read)"
    return 0
  fi
  # Every id known to the board, from the same frontmatter reading arm [d] does (every column,
  # id: only, never a whole-file grep).
  kit_bp_card_files "$tree"
  if [ "${#KIT_BP_CARD_FILES[@]}" -gt 0 ]; then
    p_known="$(_bp_awk -v key="$ISSUE_ID_KEY" -v pat="$ISSUE_ID_PATTERN" -v scan="$FRONTMATTER_SCAN_LINES" '
      FNR == 1 { inf = 0; closed = 0; got = 0 }
      !closed && !inf && FNR <= scan && /^---[[:space:]]*$/ { inf = 1; next }
      inf && /^---[[:space:]]*$/ { inf = 0; closed = 1; next }
      inf && !got && $0 ~ ("^" key ":") {  # card-read-exempt: id: of every card on the board, the same tolerant read as above
        v = $0
        sub("^" key ":[[:space:]]*", "", v); sub(/[[:space:]]*#.*$/, "", v)  # card-read-exempt: the same read
        gsub(/"/, "", v); gsub(/'"'"'/, "", v); sub(/[[:space:]]+$/, "", v)
        if (v ~ ("^" pat "$")) print v
        got = 1
      }
    ' "${KIT_BP_CARD_FILES[@]}" 2>/dev/null)"
  fi
  # The landed subset, by filename prefix — a landed card's filename already carries its id.
  for pcol in done qa_complete; do
    [ -d "$tree/progress/$pcol" ] || continue
    for pf in "$tree/progress/$pcol"/*.md; do
      [ -e "$pf" ] || continue
      pbase="$(basename "$pf")"
      if [[ "$pbase" =~ ^($ISSUE_ID_PATTERN)- ]]; then
        p_landed="$p_landed
${BASH_REMATCH[1]}"
      fi
    done
  done

  # Every manifest row's Status cell. A LEADING `|` makes the first field empty, so Status
  # (the table's 3rd column) is f[4]. A table row only — the header, its `|---|` separator and the
  # angle-bracket SHAPE row (its path cell a `<…>` blank) are not data.
  p_rows="$(_bp_awk "$BP_AWK_CELLS"'
    /^\|/ {
      if ($0 ~ /^\|[[:space:]]*-+/) next
      nf = bp_cells($0, f)
      if (nf < 5) next
      path = f[2]
      gsub(/^[[:space:]]+|`/, "", path)
      if (path ~ /^</) next
      status = f[4]
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", status)
      gsub(/`/, "", status)
      if (status ~ /^forward-referenced \(/) print status
    }
  ' "$tree/$CORPUS_FILE" 2>/dev/null)"

  while IFS= read -r prow; do
    [ -n "$prow" ] || continue
    p_seen=$((p_seen+1))
    if [[ "$prow" =~ ^forward-referenced\ \(SEED\ step\ [0-9]+\)$ ]]; then
      if [ "$graduated" = "1" ]; then
        _bp_hit "      ⚠ $prow — day one has closed (arm [g] reads graduation COMPLETE), and this SEED-step marker does not outlive day one (requirements/CORPUS.md's own rule); re-point it at an id, or remove the row" "p:seedstale:$prow"
      fi
      continue
    fi
    if [[ "$prow" =~ ^forward-referenced\ \(([A-Za-z]+-[0-9]+)\)$ ]]; then
      pid="${BASH_REMATCH[1]}"
      if ! grep -qx -- "$pid" <<< "$p_known"; then
        _bp_hit "      ⚠ $prow — $pid is not the frontmatter id: of any card in this source (every STATUS_FOLDERS column read) — a dangling forward reference; fix the id, or mint the work item it names" "p:dangling:$prow"
      elif grep -qx -- "$pid" <<< "$p_landed"; then
        _bp_hit "      ⚠ $prow — $pid has LANDED (progress/done/ or progress/qa_complete/) but its row's Status is still the forward-reference marker, not present — flip Status to present in the same change (requirements/CORPUS.md's own rule)" "p:landed:$prow"
      fi
      continue
    fi
    # A marker whose parenthesised content is neither shape: reported so a third form does not
    # pass silently as neither an id nor a step.
    _bp_hit "      ⚠ $prow — neither the <ISSUE-ID> form nor the SEED-step form; this marker's shape has drifted from requirements/CORPUS.md's own rule" "p:shape:$prow"
  done <<< "$p_rows"

  if [ "$p_seen" -eq 0 ]; then
    echo "      – 0 forward-referenced row(s) in this manifest  (nothing to resolve)"
  elif [ "$KIT_BP_NHITS" -eq 0 ]; then
    echo "      ✓ none ($p_seen forward-referenced row(s), every id resolves, none has landed unflipped, no stale SEED-step marker)"
  fi
  return 0
}

# _bp_entry_spans <file> <heading-mark> <id-shape> — "<id> <start> <end>" per entry: an entry ends
# at the next heading of the SAME shape, at any OTHER heading (any level), or at a
# bucket-separator `---` rule.
_bp_entry_spans() {
  _bp_awk -v m="$2" -v s="$3" '
    index($0,m)==1 {
      rest=substr($0,length(m)+1)
      if (rest ~ ("^" s "([[:space:]]|$)")) {
        if (cur != "") print cur, start, NR-1
        id=rest; sub(/[[:space:]].*$/,"",id)
        cur=id; start=NR; next
      }
      if (cur != "") { print cur, start, NR-1; cur="" }
      next
    }
    /^##[[:space:]]/ || /^---[[:space:]]*$/ {
      if (cur != "") { print cur, start, NR-1; cur="" }
    }
    END { if (cur != "") print cur, start, NR }
  ' "$1" 2>/dev/null
}

# _bp_sentences <id-shape> — stdin, one sentence a line: a word and an id on two sides of a sentence's end ("The shop reopens. Its hours
# follow D-04.") are no relationship. A stop ends a sentence only before a space and a capital or a mark. IN DOUBT IT ENDS NONE, since a
# supersession that goes unseen is what the arm exists to stop. So no sentence ends:
#   after an abbreviation: a single letter (J., U.S., a.m.), letters with no vowel among them (Ltd, Mr, Blvd; not an acronym, CSV), one of the list
#   below, an ellipsis, or a list number after a colon, a semicolon or a comma ("supersedes: 1. The rule of D-04");
#   inside a quotation or a bracket that opened earlier in the sentence and closes later on the line;
#   after a bare "Reopened." or "Superseded.";
#   before a citation: "See D-04 ...", "Cf. D-04", or a sentence that is only ids, linked, bracketed or plain ("[decision: D-04]", "(D-04)").
# "It" after a word of supersession is the ids of the sentence before ("D-04 set the hours. This supersedes it."); "reopens it" only where "This" does it.
_bp_sentences() {
  _bp_awk -v shape="$1" '
    BEGIN {
      n = split("no nos inc co corp etc incl excl approx viz prof dept gov govt fig figs sec art vol ave rev gen sen rep capt col univ assoc intl natl bros ed eds ca al avg misc resp tel ext est op jan feb mar apr jun jul aug sep sept oct nov dec mon tue tues wed thu thur thurs fri sat sun", l, " ")
      for (i = 1; i <= n; i++) abbr[l[i]] = 1
      # These are words too, so they are abbreviations only with a capital.
      n = split("art sen rep ed op mar jun sun sat wed mon fig gen rev col est", l, " "); for (i = 1; i <= n; i++) cap[l[i]] = 1
      open = "[[(\"*_`]*"; shut = "[])\"*_`]*"; id = "(decision: *)?" shape
      item = open id shut "([(][^)]*[)])?" shut
      list = item "((,|;| and|, and|[.][.]| to| -) *" item ")*"
    }
    # abbreviation(<text up to and without the stop>) — 1 where the stop belongs to its last word
    function abbreviation(t,   w, lw) {
      if (t ~ /[.]$/) return 1
      if (t ~ /[:;,(] *[(]?[0-9][0-9]?$/) return 1
      if (!match(t, /[A-Za-z]+$/)) return 0
      w = substr(t, RSTART); lw = tolower(w)
      if (length(w) == 1) return 1
      if (lw !~ /[aeiouy]/ && substr(w, 2) ~ /[a-z]/) return 1
      return (lw in abbr) && (!(lw in cap) || w != lw)
    }
    # inside(<the sentence so far>, <the rest>) — 1 where a quotation or bracket opened after its first character and closes in the rest
    function inside(t, rest,   q, o) {
      sub(/^[^A-Za-z0-9]*/, "", t)
      q = gsub(/"/, "", t); if (q % 2 && rest ~ /"/) return 1
      o = gsub(/[(]/, "", t) - gsub(/[)]/, "", t)
      return o > 0 && rest ~ /[)]/
    }
    function citation(r) {
      if (r ~ ("^" open "([Ss]ee( also)?|[Cc]f[.]?|[Cc]ompare|[Rr]ef[.]?):? +" open id)) return 1
      if (r ~ ("^[[(]decision: *" shape)) return 1
      if (match(r, "^[[(]" shape "(, *" shape ")*[])]") && substr(r, RLENGTH + 1, 1) != "(") return 1
      return match(r, "^" list "[.!?]?" shut) && substr(r, RLENGTH + 1) ~ /^([[:space:]]|$)/ && substr(r, RLENGTH + 1) !~ /^[[:space:]]+[a-z(]/
    }
    # put(<sentence>) — print it, with "it" read as the ids of the sentence before
    function put(t,   had, r) {
      had = ""; r = t
      while (match(r, shape)) { had = had (had == "" ? "" : ", ") substr(r, RSTART, RLENGTH); r = substr(r, RSTART + RLENGTH) }
      if (had == "" && prev != "" && t !~ /(not|never|n[^A-Za-z ]+t)( +[a-z]+)? +(reopen|supersed|overturn)/) {
        if (match(t, /([Ss]upersed|[Oo]verturn)[a-z]* +(it|that|them|both|these|those)([^A-Za-z]|$)/) || match(t, /This( entry| ruling)? reopens +(it|that|them|both|these|those)([^A-Za-z]|$)/)) {
          r = substr(t, RSTART, RLENGTH); sub(/ +(it|that|them|both|these|those)[^A-Za-z]?$/, "", r); t = substr(t, 1, RSTART - 1) r " " prev " " substr(t, RSTART + RLENGTH)
        } else if (match(t, /^[^A-Za-z]*(It|They|That|Both|Those|These) +(is|are|was|were|has been|have been)( now| hereby)? +(supersed|overturn)/)) {
          r = substr(t, RSTART, RLENGTH); sub(/^[^A-Za-z]*[A-Za-z]+/, "", r); t = prev r substr(t, RSTART + RLENGTH)
        } else if (t ~ /^[^A-Za-z]*(Superseded|Overturned|Reopened) (here|now|by this)([^A-Za-z]|$)/) t = prev " " t
      }
      print " " t; prev = had   # the space: a reader of these lines asks for a character before an id
    }
    {
      s = $0; cur = ""; prev = ""
      while (match(s, "[.!?]" shut "[[:space:]]+[^a-z0-9]")) {
        stop = substr(s, RSTART, 1); m = substr(s, RSTART, RLENGTH - 1); cur = cur substr(s, 1, RSTART - 1); s = substr(s, RSTART + RLENGTH - 1)
        tail = m; sub(/^./, "", tail); sub(/[[:space:]]+$/, "", tail)
        bare = cur; gsub(/[^A-Za-z]/, "", bare)
        if (citation(s)) cur = cur tail " "
        else if (substr(s, 1, 1) > "~" || (stop == "." && abbreviation(cur)) || inside(cur, tail s) || (tail == "" && tolower(bare) ~ /^(reopened|superseded|overturned)$/)) cur = cur m
        else { put(cur stop tail); cur = "" }
      }
      put(cur s)
    }'
}

# _bp_reopen_pairs <holder-id> <id-shape> <entry body> — one line per reopen relationship the body
# states, read from each fragment of one sentence where a _BP_REOPEN_WORDS word and an id are within 60 characters:
#   "pair <predecessor> <successor>"  when the sentence gives the direction;
#   "tie <id> <holder-id>"            when it does not (the caller settles it by the register's order).
# Word first: a past participle followed by "by" ("superseded in part by D-x") makes the holder the
# predecessor; a present form ("supersedes D-x") makes D-x the predecessor; a past participle with no
# "by" ("replaced D-x", or a stamp "SUPERSEDED <date>." that names D-x) says neither, so it is a tie.
# Id first: a past participle ("D-x is superseded") makes D-x the predecessor; a present form ("D-x
# supersedes this") makes the holder the predecessor. Any other form (reopening, supersession) is a tie.
# "Replace" is an ordinary word, so it counts only where it takes the id as its object ("replaces part of D-x",
# "replaced by D-x", "D-x is replaced", "D-x replaces this entry"), never as a nearby word, a tie or a negation.
_bp_reopen_pairs() {
  local holder="$1" shape="$2" body="$3" frag low w ids id side dir lead rid
  # The entry's own id is masked first, so a fragment that starts at it ("D-05 — reopening D-04" in
  # D-05's heading) does not swallow the word the cited id needs.
  body="$(printf '%s\n' "$body" | _bp_sentences "$shape" | sed -E "s/(^|[^A-Za-z0-9])${holder}([^0-9]|\$)/\1this entry\2/g")"
  while IFS= read -r frag; do
    [ -n "$frag" ] || continue
    low="$(printf '%s' "$frag" | tr 'A-Z' 'a-z')"
    if grep -qiE "^(${_BP_REOPEN_WORDS})" <<< "$frag"; then
      side=word; w="$(printf '%s' "$low" | sed -E 's/^([a-z]+).*/\1/')"
    else
      side=id; w="$(printf '%s' "$low" | sed -E 's/.*[^a-z]([a-z]+)$/\1/')"
    fi
    case "$w" in
      *ed) dir=pred
           if [ "$side" = word ]; then
             dir=tie
             # The text between the word and the first id: a "by" there makes the id the successor.
             lead="$(printf '%s' "$frag" | sed -E "s/[^A-Za-z]${shape}.*//")"
             grep -qiE "(^|[^a-z])by([^a-z]|$)" <<< "${lead#"${lead%%[!A-Za-z]*}"}" && dir=succ
           fi ;;
      *s|reopen|supersede|overturn)
           if [ "$side" = word ]; then dir=pred; else dir=succ; fi ;;
      *)   dir=tie ;;
    esac
    ids="$(grep -oE "$shape" <<< "$frag" || true)"
    while IFS= read -r id; do
      [ -n "$id" ] && [ "$id" != "$holder" ] || continue
      case "$dir" in
        pred) printf 'pair %s %s\n' "$id" "$holder" ;;
        succ) printf 'pair %s %s\n' "$holder" "$id" ;;
        tie)  printf 'tie %s %s\n' "$id" "$holder" ;;
      esac
    done <<< "$ids"
  done < <(grep -oiE "([^A-Za-z]${shape}.{0,60}(${_BP_REOPEN_WORDS})[a-z]*|(${_BP_REOPEN_WORDS})[a-z]*.{0,60}[^A-Za-z]${shape})" <<< "$body" || true)
  rid="${_BP_REPLACE_LEAD}${shape}"
  while IFS= read -r frag; do
    low="$(printf '%s' "$frag" | tr 'A-Z' 'a-z')"
    case "$low" in
      ''|not\ *|never\ *|n[!a-z\ ]*t\ *) continue ;;
      replaced*|*this*) dir=succ ;;
      *) dir=pred ;;
    esac
    while IFS= read -r id; do
      [ -n "$id" ] && [ "$id" != "$holder" ] || continue
      if [ "$dir" = pred ]; then printf 'pair %s %s\n' "$id" "$holder"; else printf 'pair %s %s\n' "$holder" "$id"; fi
    done <<< "$(grep -oE "$shape" <<< "$frag" || true)"
  done < <(sed -e 's/^/ /' -e 's/$/ /' <<< "$body" | grep -oiE "((not|never|n[^a-z ]+t) +)?(replac(e|es|ing)|replaced( +[(]?in part[)]?,?| +partly)? +by) +${rid}((,|,? +and) +${rid})*|[^A-Za-z]${shape}[]\`*_)]* +(is|was|has been)( +now| +partly| +in part)* +replaced|[^A-Za-z]${shape}[]\`*_)]* +(now +|partly +)?replaces +[\`*_]*this( +(entry|ruling|decision|one)|[^A-Za-z ]| +$)" || true)
  return 0
}

# ── [q] Declared-register entry shape ────────────────────────────────────────
# Every `D-NN` entry is exactly three things (`**Ruling.**`, `**Why.**`, `**Provenance.**`, each at
# the start of its own line, once, in that order); no OTHER bold-labelled line appears (what
# catches a stacked, dated amendment or a fourth field without counting them); Why is one
# paragraph; nothing follows Provenance's own paragraph. SEPARATELY: an entry another entry
# reopens or supersedes is reported if its own body carries no stamp word. The direction is read from the
# sentence (_bp_reopen_pairs): "superseded (in part) by D-x" makes the entry holding it the predecessor;
# "supersedes, reopens, overturns or replaces D-x" makes D-x the predecessor; with no cue, the entry
# earlier in the register is.
# A WITHDRAWN or WORKING DEFAULT entry states its token at the head of the Ruling field, in the
# same three fields, so a legally-shaped one reads clean.
# REPORT-ONLY, and only where the caller names a git history (KIT_BP_HIST_*): a commit that changed
# an existing entry's Ruling text with no stamp among the lines it added; and a numbered item that
# restarts or collides after `## Findings`, which is how findings end up outside that section.
# Neither is recorded for a landing.
# CANNOT SEE: an entry whose shape passes and whose current ruling is wrong; a reopen relationship
# in words the vocabulary does not cover, or more than 60 characters from the id it names; a direction a
# sentence states some other way than the cues above, or over two sentences otherwise than `_bp_sentences` joins them (an abbreviation its list lacks ends one); a stamp that is present but false; a Ruling change whose
# added lines carry a stamp word the change does not honour; a Why field that gained ruling-shaped
# text.
kit_bp_register_shape() {
  local tree="$1" q_reg_read=0 q_entries=0 q_stamped="" q_reopeners=""
  local qreg_path qreg_mark qreg_shape qreg_file q_spans qid qstart qend qbody
  local r_line w_line p_line r_n w_n p_n q_missing q_extra q_n_extra q_why_body q_after q_trailing qtgt
  local q_by q_ekeys eline efrag qby_one q_order="" q_idx=0 q_ties="" qkind qa qb qia qib
  local -a qk
  _bp_reset
  while IFS='|' read -r qreg_path qreg_mark qreg_shape; do
    [ -n "$qreg_path" ] || continue
    qreg_file="$tree/$qreg_path"
    [ -f "$qreg_file" ] || continue
    q_reg_read=$((q_reg_read+1))
    q_spans="$(_bp_entry_spans "$qreg_file" "$qreg_mark" "$qreg_shape")"

    while read -r qid qstart qend; do
      [ -n "$qid" ] || continue
      q_entries=$((q_entries+1))
      q_idx=$((q_idx+1))
      q_order="$q_order
$qid $q_idx"
      qbody="$(sed -n "${qstart},${qend}p" "$qreg_file")"

      r_line="$(printf '%s\n' "$qbody" | grep -n '^\*\*Ruling\.\*\*' | head -1 | cut -d: -f1)"
      w_line="$(printf '%s\n' "$qbody" | grep -n '^\*\*Why\.\*\*' | head -1 | cut -d: -f1)"
      p_line="$(printf '%s\n' "$qbody" | grep -n '^\*\*Provenance\.\*\*' | head -1 | cut -d: -f1)"
      r_n="$(printf '%s\n' "$qbody" | grep -c '^\*\*Ruling\.\*\*' || true)"
      w_n="$(printf '%s\n' "$qbody" | grep -c '^\*\*Why\.\*\*' || true)"
      p_n="$(printf '%s\n' "$qbody" | grep -c '^\*\*Provenance\.\*\*' || true)"

      q_missing=""
      [ -n "$r_line" ] || q_missing="${q_missing:+$q_missing, }Ruling"
      [ -n "$w_line" ] || q_missing="${q_missing:+$q_missing, }Why"
      [ -n "$p_line" ] || q_missing="${q_missing:+$q_missing, }Provenance"
      if [ -n "$q_missing" ]; then
        _bp_hit "      ⚠ $qreg_path $qid — missing field(s): $q_missing" "q:$qreg_path:$qid:missing:$q_missing"
      fi
      if [ "${r_n:-0}" -gt 1 ] || [ "${w_n:-0}" -gt 1 ] || [ "${p_n:-0}" -gt 1 ]; then
        _bp_hit "      ⚠ $qreg_path $qid — a canonical field label appears more than once (Ruling×${r_n:-0}, Why×${w_n:-0}, Provenance×${p_n:-0})" "q:$qreg_path:$qid:labelrepeat"
      fi

      # Any OTHER line-start bold label besides the three canonical ones — a stacked amendment or
      # a fourth field, uncounted: one is already one too many.
      q_extra="$(printf '%s\n' "$qbody" | grep -noE '^\*\*[^*]+[.:]\*\*' \
                  | grep -Ev ':\*\*(Ruling|Why|Provenance)\.\*\*$' || true)"
      if [ -n "$q_extra" ]; then
        q_n_extra="$(printf '%s\n' "$q_extra" | grep -c . || true)"
        # One key per fragment, without its line number: adding a second amendment to an entry
        # that already has one is a new finding, and moving the entry is not.
        qk=()
        while IFS= read -r eline; do
          [ -n "$eline" ] || continue
          efrag="${eline#*:}"
          qk+=("q:$qreg_path:$qid:extra:$efrag")
        done <<< "$q_extra"
        _bp_hit "      ⚠ $qreg_path $qid — $q_n_extra extra dated/bold fragment(s) beyond the three fields, a running log rather than a single conclusion: $(printf '%s' "$q_extra" | tr '\n' ' ')" "${qk[@]}"
      fi

      # Why is one paragraph: no blank line inside the field's own text. The blank lines that
      # separate it from the Ruling above and the Provenance below are not inside it.
      if [ -n "$w_line" ] && [ -n "$p_line" ] && [ "$p_line" -gt "$w_line" ]; then
        q_why_body="$(printf '%s\n' "$qbody" | sed -n "${w_line},$((p_line-1))p" | sed '1s/^\*\*Why\.\*\*//' \
                      | _bp_awk '/^[[:space:]]*$/ { if (seen) gap=1; next } !d { if (gap) { print "split"; d=1 } seen=1 }')"
        if [ -n "$q_why_body" ]; then
          _bp_hit "      ⚠ $qreg_path $qid — the Why field spans more than one paragraph" "q:$qreg_path:$qid:whypara"
        fi
      fi

      # Nothing after Provenance's own paragraph before the entry ends.
      if [ -n "$p_line" ]; then
        q_after="$(printf '%s\n' "$qbody" | sed -n "$((p_line+1)),\$p")"
        q_trailing="$(printf '%s\n' "$q_after" | _bp_awk 'BEGIN{seen=0} { if ($0 ~ /^[[:space:]]*$/) {seen=1; next} if (!d && seen && NF) {print; d=1} }')"
        if [ -n "$q_trailing" ]; then
          _bp_hit "      ⚠ $qreg_path $qid — content follows Provenance's own paragraph: \"$q_trailing\"" "q:$qreg_path:$qid:trailing:$q_trailing"
        fi
      fi

      # Stamp words, for the reopened-without-stamp check below.
      if grep -qiE -- "\*\*(${_BP_STAMP_WORDS})\b" <<< "$qbody"; then
        q_stamped="$q_stamped
$qid"
      fi

      # Reopen/supersede vocabulary naming another id, either side, the id never matched inside a
      # longer identifier (a preceding letter, as in PRD-NNN, disqualifies it); the pair's direction
      # from the sentence, or a tie the register's order settles below.
      while read -r qkind qa qb; do
        case "$qkind" in
          pair) q_reopeners="$q_reopeners
$qa $qb" ;;
          tie)  q_ties="$q_ties
$qa $qb" ;;
        esac
      done < <(_bp_reopen_pairs "$qid" "$qreg_shape" "$qbody")
    done <<< "$q_spans"
  done <<< "$(printf '%s\n' "$REGISTERS")"

  if [ "$q_reg_read" -eq 0 ]; then
    echo "      – no register was read (none of the declared ones is present in this source)  (skipped)"
    return 0
  fi
  local q_hist_n=-1
  _BP_HIST_N=0
  if [ -n "$KIT_BP_HIST_REPO" ] && [ -n "$KIT_BP_HIST_RANGE" ]; then
    while IFS='|' read -r qreg_path qreg_mark qreg_shape; do
      [ -n "$qreg_path" ] || continue
      _bp_ruling_history "$qreg_path" "$qreg_mark" "$qreg_shape"
    done <<< "$(printf '%s\n' "$REGISTERS")"
    q_hist_n="$_BP_HIST_N"
  fi
  while IFS='|' read -r qreg_path qreg_mark qreg_shape; do
    [ -n "$qreg_path" ] || continue
    [ -f "$tree/$qreg_path" ] && _bp_findings_numbering "$tree/$qreg_path" "$qreg_path"
  done <<< "$(printf '%s\n' "$REGISTERS")"
  # A tie: the entry earlier in the register is the predecessor; an id no register read holds is taken as the predecessor.
  while read -r qa qb; do
    [ -n "$qa" ] || continue
    qia="$(_bp_awk -v t="$qa" '$1==t{print $2; exit}' <<< "$q_order")"
    qib="$(_bp_awk -v t="$qb" '$1==t{print $2; exit}' <<< "$q_order")"
    if [ -n "$qia" ] && [ -n "$qib" ] && [ "$qia" -gt "$qib" ]; then
      q_reopeners="$q_reopeners
$qb $qa"
    else
      q_reopeners="$q_reopeners
$qa $qb"
    fi
  done <<< "$q_ties"
  while read -r qtgt; do
    [ -n "$qtgt" ] || continue
    if ! grep -qx -- "$qtgt" <<< "$q_stamped"; then
      q_by="$(printf '%s\n' "$q_reopeners" | _bp_awk -v t="$qtgt" '$1==t{print $2}' | sort -u | tr '\n' ' ')"
      qk=()
      for qby_one in $q_by; do qk+=("q:$qtgt:unstamped:$qby_one"); done
      _bp_hit "      ⚠ $qtgt — reopened or superseded by ${q_by}but carries no stamp of its own (pm.md: \"a ruling is not done until the predecessor carries its stamp, in the same change\"). Write ${_BP_STAMP_FORM}; a plain-text or italic note is not read. Where no ruling was reopened, reword the sentence in ${q_by}that reads as one instead" "${qk[@]}"
    fi
  done <<< "$(printf '%s\n' "$q_reopeners" | _bp_awk 'NF{print $1}' | sort -u)"

  [ -z "$KIT_BP_HIST_NOTE" ] || [ "$KIT_BP_NHITS" -eq 0 ] || echo "      – $KIT_BP_HIST_NOTE"
  if [ "$q_entries" -eq 0 ]; then
    echo "      – 0 entr(ies) in the register(s) read  (nothing to check)"
  elif [ "$KIT_BP_NHITS" -eq 0 ]; then
    if [ "$q_hist_n" -ge 0 ]; then
      echo "      ✓ none ($q_entries entr(ies) read, every one exactly three fields, no unstamped reopen, no Ruling change without a stamp in $q_hist_n commit(s) of history, Findings numbered cleanly)"
    else
      echo "      ✓ none ($q_entries entr(ies) read, every one exactly three fields, no unstamped reopen; ${KIT_BP_HIST_NOTE:-no git history was named, so Ruling changes were not read})"
    fi
  fi
  return 0
}

# _bp_rulings <file> <spans-file> — "<id><TAB><Ruling field>" per entry listed in <spans-file> ("<id>
# <start> <end>" lines): the Ruling field runs from its label to the line before Why's, its lines
# joined by \001.
_bp_rulings() {
  _bp_awk '
    NR == FNR { if ($1 != "") { k++; id[k]=$1; s[k]=$2; e[k]=$3 } next }
    {
      for (i = 1; i <= k; i++) if (FNR >= s[i] && FNR <= e[i]) {
        if ($0 ~ /^\*\*Ruling\.\*\*/) on[i] = 1
        if ($0 ~ /^\*\*Why\.\*\*/) on[i] = 0
        if (on[i]) txt[i] = txt[i] $0 "\001"
      }
    }
    END { for (i = 1; i <= k; i++) printf "%s\t%s\n", id[i], txt[i] }
  ' "$2" "$1"
}

# _bp_strip_marker — a filter over _bp_rulings' lines: removes CROSS_CUTTING_MARKER from the head of
# a Ruling field (right after `**Ruling.**`, where arm [r] reads it), so adding or removing the
# marker alone is not a change of the ruling. Passes the lines through when the marker is not declared.
_bp_strip_marker() {
  if [ -n "${CROSS_CUTTING_MARKER:-}" ]; then
    sed -E "s#(\*\*Ruling\.\*\*)[[:space:]]*${_BP_MARK_WRAP}${CROSS_CUTTING_MARKER}${_BP_MARK_WRAP}[[:space:]]*#\1 #"
  else
    cat
  fi
}

# _bp_ruling_history <register-path> <heading-mark> <id-shape> — over KIT_BP_HIST_RANGE, every
# non-merge commit that touched the register: for each entry present before and after, a changed
# Ruling field with no stamp among the lines the commit ADDED to that entry is one finding.
# The marker is not part of the ruling (_bp_strip_marker); a ruling that gained it AND changed its text is still one finding.
# Adds the commits read to _BP_HIST_N and prints each finding through _bp_note.
_bp_ruling_history() {
  local rpath="$1" rmark="$2" rshape="$3" scratch sha par n=0 subj
  local oldf newf id os oe ns ne added ospans nspans oid ostart oend shf nx shallow=0
  # With no scratch directory there is nothing to compare in: recorded, so the arm says DID NOT RUN and never prints a clean
  # history it did not read.
  scratch="$(mktemp -d 2>/dev/null)" || { _kit_reg_note "no scratch directory could be made to compare ${rpath}'s versions in, so its ruling history is not read. Next: free disk space or make the temporary directory writable, then re-run"; return 0; }
  # A shallow clone ends its history at boundary commits that have no parent to read; they are not roots.
  shf="$(git -C "$KIT_BP_HIST_REPO" rev-parse --git-path shallow 2>/dev/null)"
  case "$shf" in /*|'') ;; *) shf="$KIT_BP_HIST_REPO/$shf" ;; esac
  if [ -n "$shf" ] && [ -s "$shf" ]; then shallow=1; nx="git fetch --unshallow, then re-run"; else nx="re-run with the remote reachable (a partial clone fetches the missing objects when it reads them), or run git fsck to check the repository for damage"; fi
  oldf="$scratch/old"; newf="$scratch/new"
  while read -r sha; do
    [ -n "$sha" ] || continue
    par="$(git -C "$KIT_BP_HIST_REPO" rev-parse --verify --quiet "$sha^1" 2>/dev/null)" || {
      # A boundary lists in the shallow file AND keeps its parent line (the parent is what the clone lacks); a true root lists there too but has none.
      if [ "$shallow" = 1 ] && grep -qxF "$sha" "$shf" && git -C "$KIT_BP_HIST_REPO" cat-file -p "$sha" 2>/dev/null | grep '^parent ' > /dev/null; then
        _kit_reg_note "${sha:0:9} is the boundary of a shallow clone, so its ruling history is not read. Next: git fetch --unshallow, then re-run"
      fi
      continue
    }
    # A register absent at a revision is a legitimate skip (nothing is echoed); one git cannot read is not: it is recorded, and the arm says DID NOT RUN.
    kit_register_read "$KIT_BP_HIST_REPO" "$par" "$rpath" > "$oldf" \
      || { _kit_reg_note "git could not read ${par:0:9}:${rpath}, so its ruling history is not read (a partial clone used offline, or a damaged object). Next: $nx"; continue; }
    kit_register_read "$KIT_BP_HIST_REPO" "$sha" "$rpath" > "$newf" \
      || { _kit_reg_note "git could not read ${sha:0:9}:${rpath}, so its ruling history is not read (a partial clone used offline, or a damaged object). Next: $nx"; continue; }
    [ -s "$oldf" ] && [ -s "$newf" ] || continue
    n=$((n+1))
    ospans="$(_bp_entry_spans "$oldf" "$rmark" "$rshape")"
    nspans="$(_bp_entry_spans "$newf" "$rmark" "$rshape")"
    # Each entry's Ruling field, one line per id, from the SAME spans; only ids whose line differs
    # between the two versions are examined further.
    printf '%s\n' "$ospans" > "$scratch/old.s"; printf '%s\n' "$nspans" > "$scratch/new.s"
    _bp_rulings "$oldf" "$scratch/old.s" | _bp_strip_marker | sort > "$scratch/old.r"
    _bp_rulings "$newf" "$scratch/new.s" | _bp_strip_marker | sort > "$scratch/new.r"
    while read -r id; do
      [ -n "$id" ] || continue
      os=""; oe=""; ns=""; ne=""
      while read -r oid ostart oend; do
        if [ "$oid" = "$id" ]; then os="$ostart"; oe="$oend"; break; fi
      done <<< "$ospans"
      while read -r oid ostart oend; do
        if [ "$oid" = "$id" ]; then ns="$ostart"; ne="$oend"; break; fi
      done <<< "$nspans"
      [ -n "$os" ] && [ -n "$ns" ] || continue
      added="$(diff <(sed -n "${os},${oe}p" "$oldf") <(sed -n "${ns},${ne}p" "$newf") | sed -n 's/^> //p')"
      if grep -qiE -- "\*\*(${_BP_STAMP_WORDS})\b" <<< "$added" || _bp_added_state_head "$added"; then
        continue
      fi
      subj="$(git -C "$KIT_BP_HIST_REPO" log -1 --format=%s "$sha" 2>/dev/null)"
      _bp_note "      ⚠ $rpath $id — its Ruling text changed in ${sha:0:9} (\"$subj\") and no bold stamp is among the lines that commit added; a changed ruling is stamped, in the same change, so a reader of the register can tell a reopen from a first writing. Write ${_BP_STAMP_FORM}; plain text and a stamp in a later commit are not read, and this history stays as it is, so stamp the next change this way"
    done <<< "$(diff "$scratch/old.r" "$scratch/new.r" | _bp_awk -F'\t' '/^< /{o[substr($1,3)]=1} /^> /{w[substr($1,3)]=1} END{for (i in w) if (i in o) print i}' | sort)"
  done <<< "$(git -C "$KIT_BP_HIST_REPO" log --no-merges --format=%H "$KIT_BP_HIST_RANGE" -- "$rpath" 2>/dev/null)"
  rm -rf "$scratch"
  _BP_HIST_N=$((_BP_HIST_N + n))
  return 0
}

# _bp_added_state_head <added lines> — true when one of them is a `**Ruling.**` line whose field
# starts with a state token, in any case (lib/decision-register.sh's kit_ruling_state reads the head).
_bp_added_state_head() {
  local l
  while IFS= read -r l; do
    case "$l" in
      '**Ruling.**'*) [ -z "$(kit_ruling_state "$(printf '%s' "${l#'**Ruling.**'}" | tr 'a-z' 'A-Z')")" ] || return 0 ;;
    esac
  done <<< "$1"
  return 1   # return-class: predicate
}

# _bp_findings_numbering <file> <label> — a register's `## Findings` section ends at the next
# heading or `---` rule. A numbered item after the heading that neither restarts at 1 nor follows
# its predecessor by one is a list that collided with another: items written under such a
# collision land outside the section a reader checks. Reported through _bp_note.
_bp_findings_numbering() {
  local out line n prev
  out="$(_bp_awk '
    /^##[[:space:]]+Findings/ { f=1; fl=NR; next }
    f && !ended && (/^##/ || /^---[[:space:]]*$/) { ended=1; el=NR }
    f && /^[0-9]+\.[[:space:]]/ {
      n=$0; sub(/\..*$/, "", n); n=n+0
      if (prev != "" && n != 1 && n != prev+1) print NR, n, prev, (ended ? el : "the end of the file")
      prev=n
    }
  ' "$1" 2>/dev/null)"
  [ -n "$out" ] || return 0
  while read -r line n prev el; do
    _bp_note "      ⚠ $2:$line — numbered item $n follows $prev after \`## Findings\` (which ends at ${el}): a list that collides with another is how findings land outside the section; renumber it, or give the other list its own heading"
  done <<< "$out"
}

# ── [r] Declared reverse coverage ────────────────────────────────────────────
# Arm [l] walks FROM a citing surface TO the register. This walks the other way: a LIVE register
# entry that constrains a PRD but that PRD never cites. Keyed as "cited BY THE PRD it constrains",
# not "cited anywhere": a card citing the id is not the PRD citing it. EXEMPT: an entry whose
# Ruling field opens with CROSS_CUTTING_MARKER (bare, or in backticks or bold) binds the whole project, so no PRD is expected to
# cite it. ANCHORED: an id the `forks:` of a card on the lite path (`prd: n/a`, a board or slice card) names: that card
# has no PRD to cite it, so its `forks:` is the decision's anchor; a PRD'd card's `forks:` anchors nothing, since its
# PRD should cite the id. CANNOT SEE: an entry cited by its PRD in words but not the marker; an entry that
# legitimately belongs to no PRD, is not marked exempt and is in no lite card's `forks:` (it cannot tell that from a
# miss); a citation from a PRD outside PRD_SURFACE. Each declared register is read by its OWN id shape, as arm [l] reads it, and a PRD
# can cite any of them; the arm's line names the registers it read.
kit_bp_reverse_coverage() {
  local tree="$1" r_reg_read=0 r_live="" r_exempt="" r_shapes="" r_cited="" r_hits=0
  local rreg_path rreg_mark rreg_shape rreg_file r_spans rid rstart rend rbody r_reg_named=""
  local r_live_n r_exempt_n r_prds r_prd_n rpf rshp rcid _g _kit_reg_what="" r_forked="" r_forked_n rcard
  _bp_reset
  while IFS='|' read -r rreg_path rreg_mark rreg_shape; do
    [ -n "$rreg_path" ] || continue
    rreg_file="$tree/$rreg_path"
    [ -f "$rreg_file" ] || continue
    r_reg_read=$((r_reg_read+1))
    _kit_reg_what="$rreg_file"
    r_reg_named="${r_reg_named:+$r_reg_named, }$rreg_path"
    r_shapes="$r_shapes
$rreg_shape"
    r_live="$r_live
$(kit_decision_register_live "$rreg_file" "$rreg_mark" "$rreg_shape" | { _kit_reg_run grep -E "^(${rreg_shape})\$" || true; })"
    r_spans="$(_bp_entry_spans "$rreg_file" "$rreg_mark" "$rreg_shape")"
    while read -r rid rstart rend; do
      [ -n "$rid" ] || continue
      rbody="$(sed -n "${rstart},${rend}p" "$rreg_file")"
      if grep -qE -- "^\*\*Ruling\.\*\*[[:space:]]*${_BP_MARK_WRAP}${CROSS_CUTTING_MARKER}" <<< "$rbody" \
         && printf '%s\n' "$rid" | grep -qE "^(${rreg_shape})\$"; then
        r_exempt="$r_exempt
$rid"
      fi
    done <<< "$r_spans"
  done <<< "$(printf '%s\n' "$REGISTERS")"
  r_live="$(printf '%s\n' "$r_live" | _bp_awk 'NF' | sort -u || true)"
  r_exempt="$(printf '%s\n' "$r_exempt" | _bp_awk 'NF' | sort -u || true)"
  r_shapes="$(printf '%s\n' "$r_shapes" | _bp_awk 'NF' | sort -u || true)"
  r_live_n="$(printf '%s\n' "$r_live" | grep -c . || true)"
  r_exempt_n="$(printf '%s\n' "$r_exempt" | grep -c . || true)"

  if [ "$r_reg_read" -eq 0 ]; then
    echo "      – no register was read (none of the declared ones is present in this source)  (skipped)"
    return 0
  fi
  # The PRD population: every file matching PRD_SURFACE, named so "no PRD" and "PRDs read but none
  # cites X" are distinguishable. A local nullglob: with no match the glob must expand to NOTHING,
  # never stay literal.
  r_prds="$(
    shopt -s nullglob nocaseglob 2>/dev/null
    cd "$tree" 2>/dev/null || exit 0
    for _g in $PRD_SURFACE; do
      [ -f "$_g" ] && printf '%s\n' "$_g"
    done
  )"
  r_prd_n="$(printf '%s\n' "$r_prds" | grep -c . || true)"

  # Every id any PRD cites — the SAME marker reader arm [l] uses, against every declared
  # register's own id shape.
  while IFS= read -r rpf; do
    [ -n "$rpf" ] || continue
    while IFS= read -r rshp; do
      [ -n "$rshp" ] || continue
      while IFS= read -r rcid; do
        [ -n "$rcid" ] || continue
        r_cited="$r_cited
$rcid"
      done <<< "$(kit_decisions_cited "$tree/$rpf" "$rshp" || true)"
    done <<< "$r_shapes"
  done <<< "$r_prds"
  r_cited="$(printf '%s\n' "$r_cited" | _bp_awk 'NF' | sort -u || true)"

  # BEGIN lite-forks anchor
  # Every id the `forks:` of a lite-path card (`prd: n/a`) names, read with the card readers the landing's forks: check
  # uses and kept only where it matches a declared register's own id shape.
  kit_bp_card_files "$tree"; kit_bp_slice_files "$tree"
  for rcard in ${KIT_BP_CARD_FILES[@]+"${KIT_BP_CARD_FILES[@]}"} ${KIT_BP_SLICE_FILES[@]+"${KIT_BP_SLICE_FILES[@]}"}; do
    [ "$(kit_card_field "$rcard" prd)" = "n/a" ] || continue
    while IFS= read -r rcid; do
      [ -n "$rcid" ] || continue
      while IFS= read -r rshp; do
        [ -n "$rshp" ] || continue
        if grep -qE "^(${rshp})\$" <<< "$rcid"; then r_forked="$r_forked
$rcid"; break; fi
      done <<< "$r_shapes"
    done <<< "$(kit_card_list "$rcard" forks)"
  done
  r_forked="$(printf '%s\n' "$r_forked" | _bp_awk 'NF' | sort -u || true)"
  # END lite-forks anchor
  r_forked_n=0
  while read -r rid; do
    [ -n "$rid" ] || continue
    grep -qx -- "$rid" <<< "$r_exempt" && continue
    grep -qx -- "$rid" <<< "$r_cited" && continue
    grep -qx -- "$rid" <<< "$r_forked" && r_forked_n=$((r_forked_n+1))
  done <<< "$r_live"

  echo "      PRDs read ($PRD_SURFACE): $r_prd_n file(s) — $r_live_n live id(s), $r_exempt_n declared [cross-cutting], $r_forked_n anchored by the forks: of a card with prd: n/a; registers read: $r_reg_named"
  while read -r rid; do
    [ -n "$rid" ] || continue
    grep -qx -- "$rid" <<< "$r_exempt" && continue
    grep -qx -- "$rid" <<< "$r_forked" && continue
    if ! grep -qx -- "$rid" <<< "$r_cited"; then
      _bp_hit "      ⚠ $rid is not cited by any PRD under $PRD_SURFACE, and is not declared [cross-cutting] — if it constrains a requirement, cite it there; if it is project law no single PRD should cite, mark it [cross-cutting], its line beginning **Ruling.** [cross-cutting] <the ruling>" "r:$rid"
      r_hits=$((r_hits+1))
    fi
  done <<< "$r_live"
  if [ "$r_hits" -eq 0 ]; then
    if [ "$r_live_n" -eq 0 ]; then
      echo "      – 0 live id(s) in the register(s) read  (nothing to check)"
    else
      echo "      ✓ none (every live, non-exempt id is cited by a PRD under $PRD_SURFACE, or anchored by a lite card's forks:)"
    fi
  fi
  return 0
}

# kit_bp_ready — every function the arms above call is defined, the dependency libraries' included.
# Defined LAST, so a library that stopped part way (this one, or card-field.sh or decision-register.sh
# cut at a function boundary, which `bash -n` accepts) is not ready: this function is missing, or it
# names what is. A caller asks it before it runs an arm, and an arm that was not ready did not run.
# Sets KIT_BP_NOT_READY to the names that are missing.
KIT_BP_NOT_READY=""
kit_bp_ready() {
  local f
  KIT_BP_NOT_READY=""
  for f in kit_bp_ids kit_bp_blocks kit_bp_citations kit_bp_corpus kit_bp_register_shape kit_bp_reverse_coverage _bp_reopen_pairs \
           kit_bp_registers_present kit_bp_card_files kit_bp_slice_files _bp_id_pass kit_bp_load_declarations kit_bp_tree_files _bp_grep_files \
           kit_card_field kit_card_list kit_decision_register_live kit_decision_register_retired \
           kit_decisions_cited _kit_reg_run kit_declared_value kit_prd_surface kit_ruling_state; do
    command -v "$f" >/dev/null 2>&1 || KIT_BP_NOT_READY="${KIT_BP_NOT_READY}${KIT_BP_NOT_READY:+ }$f"
  done
  [ -z "$KIT_BP_NOT_READY" ]   # return-class: predicate
}
