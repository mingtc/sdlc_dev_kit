#!/usr/bin/env bash
# KIT-CLASS: KIT — the ONE reader of a card's frontmatter field. See process/EXTRACTION.md.
#
# Every script that reads a key of a card's frontmatter (`branch:`, `prd:`, `id:`, `forks:`, `pr:`,
# `title:`…) reads it through this file, so a card resolves to the same value at hand-off, at
# landing, at the upgrade re-check and in the reports. A read of a card key written any other way
# is a second reader.
#
# kit_card_field <card-file> <key> [--raw]
#   Prints the value of the first `<key>:` line between the card's first two `---` lines, with a
#   trailing `# comment` and surrounding whitespace removed. `--raw` keeps a `#` in the value, for
#   free text such as `title:`. For `title:`, `--raw` also strips one pair of outer double quotes and
#   unescapes `\"` and `\\` inside them (the templates ship the title quoted, so a `: ` in it is
#   valid YAML); an unquoted title is returned unchanged. Prints nothing when the key is absent or empty, and always returns
#   0. A `<key>:` line in the body is never read.
#
# kit_card_has_field <card-file> <key>
#   Returns 0 when the frontmatter carries a `<key>:` line (empty or not), 1 when it does not.
#
# kit_card_list <card-file> <key>
#   Prints the items of a list-valued key (`blocked_by:`), one per line: a flow list `[A, B]`, a bare
#   scalar, or a block list of `- A` lines; a trailing `# comment` is removed. Prints nothing for an
#   absent or empty key, and always returns 0.
#
# kit_card_rows "<key> <key>[] ..." <card-file>...
#   One line for each card, in the cards' order: the keys' values parted by \037, as kit_card_field gives them, and for a key
#   written `<key>[]` the items kit_card_list gives, parted by \036. A card that cannot be read, or is empty, is a line without
#   values, so the lines stay in step with the cards. One program reads all the cards, where those two start one for each card and key. When it
#   fails, those two read every card instead, and a card they cannot read is noted once.
#
# kit_card_deps <card-file>...
#   The dependency record of many cards at once, tab-separated: `C <id>` for each card that has an id, then `B <id> <item>` for
#   each item of its `blocks:` and `D <id> <item>` for each of its `blocked_by:`, in the cards' order, from kit_card_rows. When laying the records out fails, the
#   readers of one card are asked instead.
_kit_card_scan() {
  LC_ALL=C awk -v k="$2" -v mode="$3" '
    /^---[[:space:]]*$/ { n++; next }
    n == 1 && index($0, k ":") == 1 {
      found = 1
      if (mode != "has") {
        sub(/^[^:]*:[[:space:]]*/, "")
        if (mode == "value") sub(/(^|[[:space:]]+)#.*$/, "")
        sub(/[[:space:]]+$/, "")
        if (mode == "raw" && k == "title" && length($0) >= 2 && substr($0, 1, 1) == "\"" && substr($0, length($0), 1) == "\"") {
          v = substr($0, 2, length($0) - 2); $0 = ""
          for (i = 1; i <= length(v); i++) {
            c = substr(v, i, 1)
            if (c == "\\" && (substr(v, i + 1, 1) == "\"" || substr(v, i + 1, 1) == "\\")) { i++; c = substr(v, i, 1) }
            $0 = $0 c
          }
        }
        print
      }
      exit
    }
    END { exit !found }' "$1"
}
# A reader whose awk died (status 2, not "key absent") reads as an empty value. A caller that must not
# answer over a failed read names a file in KIT_CARD_FAIL_FILE and finds one line per failure there.
KIT_CARD_FAIL_FILE=""
_kit_card_note() {
  [ "$1" -lt 2 ] || [ -z "${KIT_CARD_FAIL_FILE:-}" ] || printf 'awk exited %s reading %s\n' "$1" "$2" >> "$KIT_CARD_FAIL_FILE"
  return 0
}
kit_card_field() {
  local _kcf_rc=0
  _kit_card_scan "$1" "$2" "$([ "${3:-}" = --raw ] && echo raw || echo value)" || _kcf_rc=$?
  _kit_card_note "$_kcf_rc" "$1"
  return 0
}
kit_card_has_field() {
  _kit_card_scan "$1" "$2" has
}

# kit_card_id_of_path <path>
#   Prints the card id a card file's name begins with: `<PREFIX>-NNN` for `<id>-<slug>.md` or `<id>.md`,
#   in any folder. A file under a `subtasks/` directory is a slice: its id is `<PREFIX>-NNN-s<N>`, the
#   parent's id plus the suffix, so a slice is never read as its parent. Prints nothing for any other
#   name, and always returns 0.
kit_card_id_of_path() {
  local _kcid_name _kcid_id=""
  _kcid_name="$(basename "$1")"
  case "$1" in
    subtasks/*|*/subtasks/*)
      _kcid_id="$(printf '%s\n' "$_kcid_name" | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+-s[0-9]+)(-.*)?\.md$/\1/p')" ;;
  esac
  [ -n "$_kcid_id" ] || _kcid_id="$(printf '%s\n' "$_kcid_name" | sed -nE 's/^([A-Za-z][A-Za-z0-9]*-[0-9]+)(-.*)?\.md$/\1/p')"
  [ -z "$_kcid_id" ] || printf '%s\n' "$_kcid_id"
  return 0
}

kit_card_list() {
  LC_ALL=C awk -v k="$2" '
    function add(t) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", t); if (t != "") print t }
    /^---[[:space:]]*$/ { n++; if (n > 1) exit; next }
    n != 1 { next }
    {
      line = $0; sub(/(^|[[:space:]]+)#.*$/, "", line)
      if (index(line, k ":") == 1) {
        sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/[[:space:]]+$/, "", line)
        if (line ~ /^\[/) {
          gsub(/^\[|\]$/, "", line); m = split(line, p, /[[:space:]]*,[[:space:]]*/)
          for (i = 1; i <= m; i++) add(p[i])
        } else if (line != "") add(line)
        else inlist = 1
        next
      }
      if (inlist && line ~ /^[[:space:]]*-[[:space:]]+[^[:space:]]/) { sub(/^[[:space:]]*-[[:space:]]*/, "", line); add(line); next }
      if (inlist && line !~ /^[[:space:]]*$/) inlist = 0
    }' "$1" || _kit_card_note "$?" "$1"
  return 0
}

# The rules of kit_card_field and kit_card_list, for many keys and cards in one pass: a change to either belongs here too.
# case_the_dependency_reader_of_many_cards_agrees_with_the_readers_of_one holds them equal.
_kit_card_rows_scan() {
  local _kcs_keys="$1"; shift
  LC_ALL=C awk -v keys="$_kcs_keys" '
    BEGIN { nk = split(keys, K, " "); for (i = 1; i <= nk; i++) islist[i] = sub(/\[\]$/, "", K[i]) }
    function add(i, t) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", t); if (t != "") { val[i] = val[i] (got[i] ? "\036" : "") t; got[i] = 1 } }
    function list(i, line,    m, j, p) {
      if (index(line, K[i] ":") == 1) {
        sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/[[:space:]]+$/, "", line)
        if (line ~ /^\[/) {
          gsub(/^\[|\]$/, "", line); m = split(line, p, /[[:space:]]*,[[:space:]]*/)
          for (j = 1; j <= m; j++) add(i, p[j])
        } else if (line != "") add(i, line)
        else inlist[i] = 1
        return
      }
      if (inlist[i] && line ~ /^[[:space:]]*-[[:space:]]+[^[:space:]]/) { sub(/^[[:space:]]*-[[:space:]]*/, "", line); add(i, line); return }
      if (inlist[i] && line !~ /^[[:space:]]*$/) inlist[i] = 0
    }
    function row(    i, s) {   # the line of card number a, and a clean slate for the next
      s = val[1]; for (i = 2; i <= nk; i++) s = s "\037" val[i]
      print s
      n = 0; for (i = 1; i <= nk; i++) { val[i] = ""; got[i] = inlist[i] = 0 }
    }
    FNR == 1 { if (a) row(); a++; while (a < ARGC && ARGV[a] != FILENAME) { row(); a++ } }   # an empty card has no first line
    /^---[[:space:]]*$/ { n++; next }
    n != 1 { next }
    {
      line = $0; sub(/(^|[[:space:]]+)#.*$/, "", line)
      for (i = 1; i <= nk; i++) {
        if (islist[i]) list(i, line)
        else if (!got[i] && index($0, K[i] ":") == 1) { got[i] = 1; v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/(^|[[:space:]]+)#.*$/, "", v); sub(/[[:space:]]+$/, "", v); val[i] = v }
      }
    }
    END { if (a) row(); while (++a < ARGC) row() }' "$@"
}
kit_card_rows() {
  local _kcr_keys="$1" _kcr_out _kcr_f _kcr_k _kcr_v _kcr_row _kcr_rc
  shift
  [ "$#" -gt 0 ] || return 0
  if _kcr_out="$(_kit_card_rows_scan "$_kcr_keys" "$@" 2>/dev/null && printf x)"; then
    printf '%s' "${_kcr_out%x}"   # the x keeps the last cards' empty lines
    return 0
  fi
  for _kcr_f in "$@"; do
    _kcr_rc=0; _kit_card_scan "$_kcr_f" - has || _kcr_rc=$?
    _kcr_row=""
    if [ "$_kcr_rc" -ge 2 ]; then _kit_card_note "$_kcr_rc" "$_kcr_f"
    else
      for _kcr_k in $_kcr_keys; do
        case "$_kcr_k" in
          *'[]') _kcr_v="$(kit_card_list "$_kcr_f" "${_kcr_k%??}" | LC_ALL=C tr '\n' '\036')"; _kcr_v="${_kcr_v%$'\036'}" ;;
          *)     _kcr_v="$(kit_card_field "$_kcr_f" "$_kcr_k")" ;;
        esac
        _kcr_row="$_kcr_row$_kcr_v"$'\037'
      done
    fi
    printf '%s\n' "${_kcr_row%$'\037'}"
  done
  return 0
}
kit_card_deps() {
  local _kcd_out _kcd_f _kcd_id _kcd_it
  if _kcd_out="$(set -o pipefail; kit_card_rows 'id blocks[] blocked_by[]' "$@" | LC_ALL=C awk -F'\037' '
    $1 != "" {
      print "C\t" $1
      m = split($2, p, "\036"); for (i = 1; i <= m; i++) print "B\t" $1 "\t" p[i]
      m = split($3, p, "\036"); for (i = 1; i <= m; i++) print "D\t" $1 "\t" p[i]
    }' 2>/dev/null)"; then
    [ -z "$_kcd_out" ] || printf '%s\n' "$_kcd_out"
    return 0
  fi
  for _kcd_f in "$@"; do
    _kcd_id="$(kit_card_field "$_kcd_f" id)"
    [ -n "$_kcd_id" ] || continue
    printf 'C\t%s\n' "$_kcd_id"
    kit_card_list "$_kcd_f" blocks     | while IFS= read -r _kcd_it; do printf 'B\t%s\t%s\n' "$_kcd_id" "$_kcd_it"; done
    kit_card_list "$_kcd_f" blocked_by | while IFS= read -r _kcd_it; do printf 'D\t%s\t%s\n' "$_kcd_id" "$_kcd_it"; done
  done
  return 0
}

# kit_prd_version <repo-root> <ref> <path-under-root> — the short id of a PRD's current VERSION: the newest
# commit on <ref> (HEAD when blank) that changed the file other than its `pending_changes:` line. Filing a
# change ticket writes that line and nothing else; it records a ticket, not a new state of the requirements,
# so it is never the version a ticket is pinned to. Prints nothing when the file has no such commit.
# The history is the FILE's, not the path's: it is followed across a rename (`git log --follow`), and a pure
# rename changes no line, so it is not a version. A commit named in the repository's shallow file is a cut
# in the history, not a commit that changed the file (git shows it as adding every file it holds), so it is
# skipped and the answer is nothing rather than the cut.
# The diff is asked for as plain text, here and in kit_prd_commits: a person's colour setting or a `*.md` attribute changes the lines read.
kit_prd_version() {
  git -C "$1" log --follow -p -U0 --no-color --text --no-textconv --format='KITPRDV %H %h' "${2:-HEAD}" -- "$3" 2>/dev/null \
    | LC_ALL=C awk -v sf="$(kit_shallow_file "$1")" '
        BEGIN { while ((getline l < sf) > 0) cut[l] = 1 }
        function settle() { if (id != "" && f && !done) { print id; done = 1 } }
        /^KITPRDV / { settle(); skip = ($2 in cut); id = skip ? "" : $3; f = 0; next }
        skip || /^(\+\+\+|---) / { next }
        /^[-+]/ { if ($0 !~ /^[-+]pending_changes:/) f = 1 }
        END { settle() }'
  return 0
}

# kit_prd_commits <repo-root> <ref> <path-under-root> — the full id of every commit in the file's history on <ref> (followed
# across a rename, as kit_prd_version reads it), one per line. Then, for each ticket that history gives a dated line
# under `## Changes`, `<ticket-id> <full id> <short id>` of the FIRST commit that has it there, so a line reworded or reformatted since
# keeps its commit; `<ticket-id> - -` where that commit is a shallow clone's cut. The context is the whole file: a
# hunk alone does not say which section it is in; GIT_DIFF_OPTS would override -U. Non-zero when the history could not be read.
kit_prd_commits() {
  { GIT_DIFF_OPTS= git -C "$1" log --follow --format='%H %h' -p -U1000000 --no-color --text --no-textconv "${2:-HEAD}" -- "$3" 2>/dev/null || echo unread; } \
    | LC_ALL=C awk -v sf="$(kit_shallow_file "$1")" '
        BEGIN { while ((getline l < sf) > 0) cut[l] = 1 }
        $0 == "unread" { bad = 1; exit }
        /^[0-9a-f]+ [0-9a-f]+$/ && length($1) >= 40 { print $1; at = ($1 in cut) ? "- -" : $0; body = on = 0; next }
        !body { if (/^@@ /) body = 1; next }
        /^-/ { next }
        { $0 = substr($0, 2) }   # what is left is the file as that commit has it
        /^## / { on = /^## Changes[ \t\r]*$/; next }
        on && sub(/^[ \t]*[-*+][ \t]+/, "") && $1 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ && match($2, /^[A-Za-z0-9_-]+/) {
          t = substr($2, 1, RLENGTH); if (!(t in add)) ids[++n] = t
          add[t] = at   # newest first, so the last one kept is the first commit that has it
        }
        END { if (bad) exit 1; for (i = 1; i <= n; i++) print ids[i], add[ids[i]] }'
}

# kit_shallow_file <repo-root> — the path of the repository's shallow file, which need not exist (non-empty when the clone is shallow).
kit_shallow_file() {
  local _kps
  _kps="$(git -C "$1" rev-parse --git-path shallow 2>/dev/null)" || _kps=""
  case "$_kps" in
    "") printf '%s\n' /dev/null ;;
    /*) printf '%s\n' "$_kps" ;;
    *)  printf '%s\n' "$1/$_kps" ;;
  esac
}
