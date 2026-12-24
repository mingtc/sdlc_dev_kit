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
# kit_card_deps <card-file>...
#   The dependency record of many cards at once, tab-separated: `C <id>` for each card that has an id, then `B <id> <item>` for
#   each item of its `blocks:` and `D <id> <item>` for each of its `blocked_by:`, in the cards' order. The same values kit_card_field and
#   kit_card_list give, read by one program where they start three a card. When it fails, those two read every card instead.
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

# The rules of kit_card_field (the first `id:` line) and kit_card_list, for two keys in one pass: a change to either belongs here too.
# case_the_dependency_reader_of_many_cards_agrees_with_the_readers_of_one holds them equal.
_kit_card_deps_scan() {
  LC_ALL=C awk '
    function add(k, t) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", t); if (t != "") item[k, ++count[k]] = t }
    function list(k, line,    m, i, p) {
      if (index(line, k ":") == 1) {
        sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/[[:space:]]+$/, "", line)
        if (line ~ /^\[/) {
          gsub(/^\[|\]$/, "", line); m = split(line, p, /[[:space:]]*,[[:space:]]*/)
          for (i = 1; i <= m; i++) add(k, p[i])
        } else if (line != "") add(k, line)
        else inlist[k] = 1
        return
      }
      if (inlist[k] && line ~ /^[[:space:]]*-[[:space:]]+[^[:space:]]/) { sub(/^[[:space:]]*-[[:space:]]*/, "", line); add(k, line); return }
      if (inlist[k] && line !~ /^[[:space:]]*$/) inlist[k] = 0
    }
    function flush(    i) {
      if (id != "") {
        print "C\t" id
        for (i = 1; i <= count["blocks"]; i++) print "B\t" id "\t" item["blocks", i]
        for (i = 1; i <= count["blocked_by"]; i++) print "D\t" id "\t" item["blocked_by", i]
      }
      n = 0; id = ""; got = 0; count["blocks"] = count["blocked_by"] = inlist["blocks"] = inlist["blocked_by"] = 0
    }
    FNR == 1 { flush() }
    /^---[[:space:]]*$/ { n++; next }
    n != 1 { next }
    !got && index($0, "id:") == 1 { got = 1; id = $0; sub(/^[^:]*:[[:space:]]*/, "", id); sub(/(^|[[:space:]]+)#.*$/, "", id); sub(/[[:space:]]+$/, "", id) }
    { line = $0; sub(/(^|[[:space:]]+)#.*$/, "", line); list("blocks", line); list("blocked_by", line) }
    END { flush() }' "$@"
}
kit_card_deps() {
  local _kcd_out _kcd_f _kcd_id _kcd_it
  [ "$#" -gt 0 ] || return 0
  if _kcd_out="$(_kit_card_deps_scan "$@" 2>/dev/null)"; then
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
kit_prd_version() {
  git -C "$1" log --follow -p -U0 --format='KITPRDV %H %h' "${2:-HEAD}" -- "$3" 2>/dev/null \
    | LC_ALL=C awk -v sf="$(kit_shallow_file "$1")" '
        BEGIN { while ((getline l < sf) > 0) cut[l] = 1 }
        function settle() { if (id != "" && f && !done) { print id; done = 1 } }
        /^KITPRDV / { settle(); skip = ($2 in cut); id = skip ? "" : $3; f = 0; next }
        skip || /^(\+\+\+|---) / { next }
        /^[-+]/ { if ($0 !~ /^[-+]pending_changes:/) f = 1 }
        END { settle() }'
  return 0
}

# kit_prd_touched <repo-root> <ref> <path-under-root> <full-commit> — returns 0 when that commit is in the
# file's history on <ref> (followed across a rename, as kit_prd_version reads it), 1 when it is not, and 2 when
# the history could not be read (a caller that warns on 1 stays silent on 2).
kit_prd_touched() {
  git -C "$1" log --follow --format=%H "${2:-HEAD}" -- "$3" 2>/dev/null \
    | LC_ALL=C awk -v c="$4" '$0 == c { f = 1 } END { exit !f }'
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
