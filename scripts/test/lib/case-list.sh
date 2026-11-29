# KIT-CLASS: MIXED — self-test harness, the case list beyond the smoke list, and the cases in packs. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/lib/case-list.sh — sourced by scripts/test/run.sh, never run on its own.
# run.sh's CASES array holds the smoke cases and ends with case_isolation. The rest of the harness's
# cases are listed, one name a line (`#` starts a comment), in scripts/test/CASE-LIST, which is a file
# of the pack that holds them while that pack is not unpacked. A tree without the file runs the array
# alone, and a pack's cases are counted from the pack and named in the run's output, never run.
# =============================================================================

# _harness_add_listed_cases <harness dir> — put the names in <dir>/CASE-LIST into CASES, after the array's cases
# and before the last one (case_isolation). Prints the refusal to stderr and returns 1, changing nothing.
_harness_add_listed_cases() {
  local f="$1/CASE-LIST" listed bad dup n last i c
  local all=() have=() LC_ALL=C
  [ -f "$f" ] || return 0
  listed="$(sed 's/\r$//; s/#.*//; s/^[[:space:]]*//; s/[[:space:]]*$//' "$f" | grep . || true)"
  bad="$(printf '%s\n' "$listed" | grep -v -x 'case_[a-z0-9_]*' | grep . || true)"
  if [ -n "$bad" ]; then
    _harness_list_refuse "scripts/test/CASE-LIST lists a name that is not a case function (case_ and lowercase letters, digits, _):" "$bad" "Correct those lines of scripts/test/CASE-LIST."
    return 1
  fi
  dup="$(printf '%s\n' "$listed" | sort | uniq -d | grep . || true)"
  if [ -n "$dup" ]; then
    _harness_list_refuse "scripts/test/CASE-LIST lists a case more than once:" "$dup" "List each case once in scripts/test/CASE-LIST."
    return 1
  fi
  dup="$(comm -12 <(printf '%s\n' "${CASES[@]}" | sort) <(printf '%s\n' "$listed" | sort) | grep . || true)"
  if [ -n "$dup" ]; then
    _harness_list_refuse "scripts/test/CASE-LIST lists case(s) the CASES array in run.sh already names (one function cannot be two cases):" "$dup" "Keep each case in one of the two: the array or scripts/test/CASE-LIST."
    return 1
  fi
  n=${#CASES[@]}; last="${CASES[$((n - 1))]}"
  if [ "$last" != case_isolation ]; then
    echo "harness: REFUSING — the CASES array does not end with case_isolation, so there is no place before it for the cases in scripts/test/CASE-LIST." >&2
    echo "  Fix: put case_isolation last in the CASES array in run.sh." >&2
    return 1
  fi
  for ((i = 0; i < n - 1; i++)); do all+=("${CASES[$i]}"); done
  while IFS= read -r c; do [ -n "$c" ] && all+=("$c"); done <<CASE_LIST_EOF
$listed
CASE_LIST_EOF
  all+=("$last")
  CASES=("${all[@]}")
  return 0
}

# _harness_list_refuse <what is wrong> <the names, one per line> <the fix>
_harness_list_refuse() {
  {
    echo "harness: REFUSING — scripts/test/CASE-LIST and the CASES array disagree, so no case ran."
    echo "  $1"
    printf '%s\n' "$2" | sed 's/^/    /'
    echo "  Fix: $3"
  } >&2
}

# _harness_packed_note <root> — reads each pack's case lists without unpacking it. Sets PACKED_CASES to one line
# "<case>	<pack file>" for each case a list in a pack names and this tree does not run (a case a tree lists on disk is
# not one of them), and PACKED_NOTE to one line naming each pack that holds such a list and how many cases it names,
# and each pack the reader could not read, with the command that checks it; both are empty when there is nothing to say.
# PACKED_LOOKUP is PACKED_CASES between newlines, for _harness_packed_in.
# The lists are scripts/test/CASE-LIST and modules/<name>/test/CASE-LIST. The reader's own program lists and reads the pack.
_harness_packed_note() {
  local root="$1" kp="$1/scripts/lib/kitpack.sh" dir ext pk members list p n note="" bad="" total=0 npk=0 sum c route="" nm LC_ALL=C
  PACKED_NOTE=""; PACKED_CASES=""; PACKED_LOOKUP=""
  [ -f "$kp" ] || return 0
  read -r dir ext _ <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 0
  for pk in "$root/$dir"/*."$ext"; do
    [ -f "$pk" ] || continue
    members="$(sh "$kp" ls "$pk" 2>/dev/null </dev/null)" || { bad="${bad:+$bad, }$dir/${pk##*/}"; continue; }
    members="$(printf '%s\n' "$members" | sed 's/^[0-9]* //')"
    while IFS= read -r p; do
      case "$p" in scripts/test/CASE-LIST|modules/*/test/CASE-LIST) ;; *) continue ;; esac
      [ ! -e "$root/$p" ] || continue
      list="$(sh "$kp" cat "$pk" "$p" 2>/dev/null </dev/null)" || { bad="${bad:+$bad, }$dir/${pk##*/}"; break; }
      list="$(printf '%s\n' "$list" | sed 's/\r$//; s/#.*//; s/^[[:space:]]*//; s/[[:space:]]*$//' | grep . || true)"
      n="$(printf '%s\n' "$list" | grep -c . || true)"
      [ "${n:-0}" -gt 0 ] || continue
      note="${note:+$note, }${n} in $dir/${pk##*/}"; total=$(( total + n )); npk=$(( npk + 1 ))
      nm="${pk##*/}"; nm="${nm%."$ext"}"
      case " $route " in *" $nm "*) ;; *) route="${route:+$route, }./scripts/pack.sh unpack $nm" ;; esac
      while IFS= read -r c; do PACKED_CASES="${PACKED_CASES:+$PACKED_CASES
}$c	$dir/${pk##*/}"; done <<PACKED_NAMES_EOF
$list
PACKED_NAMES_EOF
    done <<PACKED_MEMBERS_EOF
$members
PACKED_MEMBERS_EOF
  done
  [ -z "$PACKED_CASES" ] || PACKED_LOOKUP="
$PACKED_CASES
"
  sum=""; if [ "$npk" -gt 1 ]; then sum=1; fi   # the total only when it adds to a count the line shows
  [ -z "$note" ] || PACKED_NOTE="in packs, not in this run: $note${sum:+ ($total case(s))}. Next: $route (or ./scripts/pack.sh unpack --all), then run this again for the whole list."
  [ -z "$bad" ] || PACKED_NOTE="${PACKED_NOTE:+$PACKED_NOTE }packs this run could not read: $bad. Next: ./scripts/pack.sh verify <name> says what is wrong; restore the pack from the zip."
  return 0
}

# _harness_partly_unpacked <root> — "<pack> <on disk> <members>" for each pack that holds a harness file (a member under
# scripts/test/ or modules/<name>/test/) and that the tree holds only partly. Nothing for a pack wholly packed or unpacked,
# or one the reader cannot read (the note above names that).
_harness_partly_unpacked() {
  local root="$1" kp="$1/scripts/lib/kitpack.sh" dir ext pk members p nm total here harness LC_ALL=C
  [ -f "$kp" ] || return 0
  read -r dir ext _ <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 0
  for pk in "$root/$dir"/*."$ext"; do
    [ -f "$pk" ] || continue
    members="$(sh "$kp" ls "$pk" 2>/dev/null </dev/null)" || continue
    total=0; here=0; harness=""
    while read -r _ p; do
      [ -n "$p" ] || continue
      total=$(( total + 1 ))
      case "$p" in scripts/test/*|modules/*/test/*) harness=1 ;; esac
      if [ -e "$root/$p" ] || [ -L "$root/$p" ]; then here=$(( here + 1 )); fi
    done <<PARTLY_MEMBERS_EOF
$members
PARTLY_MEMBERS_EOF
    [ -n "$harness" ] && [ "$here" -gt 0 ] && [ "$here" -lt "$total" ] || continue
    nm="${pk##*/}"; printf '%s %s %s\n' "${nm%."$ext"}" "$here" "$total"
  done
  return 0
}

# _harness_packed_in <case name> — the pack file whose case list names it, when this tree does not run it and the
# pack holds it; nothing otherwise. A miss is one pattern match on PACKED_LOOKUP (built once by _harness_packed_note);
# a hit costs one awk, never a strip over the whole list, whose time grows with where the name sits in it.
_harness_packed_in() {
  local nl='
' tab=$'\t'
  case "${PACKED_LOOKUP:-}" in
    *"$nl$1$tab"*) awk -F"$tab" -v c="$1" '$1 == c { print $2; exit }' <<< "$PACKED_CASES" ;;
  esac
  return 0
}

# _harness_packed_classify <case name>… — one line "<name><TAB><pack file>" for each name, in order; the pack file is
# empty when no pack holds the name. One awk for the whole set, for a caller that asks about many names.
_harness_packed_classify() {
  [ "$#" -gt 0 ] || return 0
  awk -F'\t' 'NR == FNR { if (!($1 in pk)) pk[$1] = $2; next } { print $0 "\t" ($0 in pk ? pk[$0] : "") }' \
    <(printf '%s\n' "${PACKED_CASES:-}") <(printf '%s\n' "$@")
  return 0
}
