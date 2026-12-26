# KIT-CLASS: MIXED — self-test harness, what kit-upgrade.sh does when the new kit ships files as a pack. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/upgrade-packs.sh — sourced by scripts/test/run.sh, never run on its own.
# A pack is one file with one manifest row; its members have none. An upgrade from a kit that shipped the
# members loose must not list them one by one as "removed upstream", must keep the three-way rule over the
# members a project has unpacked, and must leave a project that holds none of them alone.
# Every case builds its own old kit, new kit and project from fabricated files (_upk_world): no pack the kit
# ships is read here.
# =============================================================================

# The pack's name and the directory of its members in the fixture.
_UPK_NAME=pk
_UPK_DIR=mod

# _upk_member <dir> <state> <file> — write one member of the fixture at <dir>/mod/<file>, as <state> (old or new) has it.
# The members, one per row of the three-way rule a derived row takes:
#   replace.txt   the kit changed it, the project holds the old bytes   -> replaced
#   keepedit.txt  the kit did not change it, the project edited it      -> kept, edited
#   merge.txt     the kit changed it, the project edited it             -> a merge item, the new copy staged
#   same.txt      the kit changed it, the project already holds that    -> nothing
#   gone.txt      only the old pack holds it, the project still has it  -> listed as removed upstream, kept
#   absent.txt    the kit changed it, the project deleted it            -> stays absent
#   fresh.txt     only the new pack holds it                            -> added where the tree can stay whole: in the release
#                                                                         that moves the files (and put on the slim list), and
#                                                                         over a fully unpacked pack; NOT over a partly unpacked one
#   f01.txt …     unchanged by the kit and by the project               -> nothing, and no item of their own
_upk_member() {
  local d="$1/$_UPK_DIR" st="$2" f="$3"
  mkdir -p "$d"
  case "$st:$f" in
    old:replace.txt)  printf 'r1\n' > "$d/$f" ;;
    new:replace.txt)  printf 'r2\n' > "$d/$f" ;;
    old:keepedit.txt|new:keepedit.txt) printf 'k1\n' > "$d/$f" ;;
    old:merge.txt)    printf 'g1\n' > "$d/$f" ;;
    new:merge.txt)    printf 'g2\n' > "$d/$f" ;;
    old:same.txt)     printf 's1\n' > "$d/$f" ;;
    new:same.txt)     printf 's2\n' > "$d/$f" ;;
    old:gone.txt)     printf 'gone1\n' > "$d/$f" ;;
    old:absent.txt)   printf 'b1\n' > "$d/$f" ;;
    new:absent.txt)   printf 'b2\n' > "$d/$f" ;;
    new:fresh.txt)    printf 'fresh1\n' > "$d/$f" ;;
    *:f[0-9][0-9].txt) printf 'filler %s\n' "$f" > "$d/$f" ;;
  esac
}

# _upk_members <dir> <old|new> — every member the state holds.
_upk_members() {
  local d="$1" st="$2" f
  for f in replace.txt keepedit.txt merge.txt same.txt absent.txt f01.txt f02.txt f03.txt f04.txt f05.txt f06.txt f07.txt f08.txt f09.txt f10.txt f11.txt f12.txt; do
    _upk_member "$d" "$st" "$f"
  done
  if [ "$st" = old ]; then _upk_member "$d" old gone.txt; else _upk_member "$d" new fresh.txt; fi
}

# _upk_kit <dir> <version> <loose|packed|without> <old|new> — one fabricated kit (without: it ships neither the members nor the pack). The new one carries the script under test and the
# libraries it sources, and the pack reader. A packed kit holds the members only inside packs/pk.kitpack.
_upk_kit() {
  local d="$1" v="$2" form="$3" st="$4" l src
  mkdir -p "$d/process"
  printf '%s\n' "$v" > "$d/process/KIT-VERSION"
  _ku_notes > "$d/process/KIT-RELEASE-NOTES.md"
  printf 'top1\n' > "$d/top.txt"
  if [ "$form" = loose ]; then
    _upk_members "$d" "$st"
  elif [ "$form" = packed ]; then
    src="$(mktemp -d "${TMPDIR:-/tmp}/upk-src.XXXXXX")" || return 1
    _upk_members "$src" "$st"
    mkdir -p "$d/packs"
    sh "$REAL_SCRIPTS/lib/kitpack.sh" build "$src" "$d/packs/$_UPK_NAME.kitpack" "$_UPK_NAME" 1700000000 >/dev/null 2>&1 \
      || { rm -rf "$src"; return 1; }
    rm -rf "$src"
  fi
  if [ "$st" = new ]; then
    mkdir -p "$d/scripts/lib"
    cp "$REAL_SCRIPTS/kit-upgrade.sh" "$d/scripts/"
    # exit-trap.sh is sourced only inside a function, which the sed does not read; without it the run's scratch is never removed.
    for l in progress-record.sh kitpack.sh pack-overlay.sh exit-trap.sh $(sed -n 's/^\. "\$SCRIPT_DIR\/lib\/\([^"]*\)"$/\1/p' "$REAL_SCRIPTS/kit-upgrade.sh" 2>/dev/null); do
      cp "$REAL_SCRIPTS/lib/$l" "$d/scripts/lib/" 2>/dev/null
    done
  fi
  _ku_manifest "$d"
}

# _upk_world <crossing|steady|steady-whole|edited> [without] — sets KU_OLD, KU_NEW, KU_T (the project) and KU_ELSE, as _ku_pair does.
#   crossing  the old kit ships the members loose; the project holds them as the kit shipped them
#   steady    the old kit already ships the pack; the project holds the pack and has unpacked it (the members, no manifest rows)
#   edited    steady, and the project's own copy of the old pack was edited and committed, so the old side of its members cannot be told
#   without   the new kit no longer ships the pack at all
# The project then does what the table of _upk_member says: edits keepedit.txt and merge.txt, holds same.txt as the new kit has it,
# deletes absent.txt, so in the steady world the pack is PARTLY unpacked; steady-whole is that world with absent.txt kept.
# The project's own commit comes last, so the tree is clean when the world returns.
_upk_world() {
  local mode="$1" newform="${2:-packed}" t
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  rm -rf "$KU_OLD" "$KU_NEW" "$KU_T" "$KU_ELSE"
  mkdir -p "$KU_ELSE"
  if [ "$mode" = crossing ]; then _upk_kit "$KU_OLD" 0.1.0 loose old || return 1
  else _upk_kit "$KU_OLD" 0.1.0 packed old || return 1; fi
  _upk_kit "$KU_NEW" 0.2.0 "$newform" new || return 1
  t="$KU_T"
  mkdir -p "$t"; cp -R "$KU_OLD/." "$t/"
  if [ "$mode" = steady ] || [ "$mode" = steady-whole ] || [ "$mode" = edited ]; then
    sh "$REAL_SCRIPTS/lib/kitpack.sh" unpack "$KU_OLD/packs/$_UPK_NAME.kitpack" "$t" >/dev/null 2>&1 || return 1
  fi
  git init -q "$t" >/dev/null 2>&1
  git -C "$t" config user.email "test@sandbox.invalid"; git -C "$t" config user.name "Sandbox Test"; git -C "$t" config commit.gpgsign false
  git -C "$t" add -A && git -C "$t" commit -qm "kit, as shipped" >/dev/null 2>&1
  printf 'k1 mine\n' > "$t/$_UPK_DIR/keepedit.txt"
  printf 'g1 mine\n' > "$t/$_UPK_DIR/merge.txt"
  printf 's2\n' > "$t/$_UPK_DIR/same.txt"
  [ "$mode" = steady-whole ] || rm -f "$t/$_UPK_DIR/absent.txt"
  # edited: the project's own copy of the old pack was edited and committed, so the old side of its members cannot be told
  [ "$mode" != edited ] || printf 'damaged\n' >> "$t/packs/$_UPK_NAME.kitpack"
  git -C "$t" add -A && git -C "$t" commit -qm "local law" >/dev/null 2>&1
  return 0
}

# _upk_items <tag> — the open checklist items the run <tag> wrote, one a line.
_upk_items() { grep '^- \[ \]' "$KU_T/$KU_CHECKLIST_REL" 2>/dev/null; }

# _upk_rows <mode> <tag> — the assertions of the table in _upk_member, over the project after a run named <tag>.
_upk_rows() {
  local mode="$1" tag="$2" t="$KU_T" d="$KU_T/$_UPK_DIR" items n
  items="$(_upk_items)"
  [ "$(cat "$d/replace.txt" 2>/dev/null)" = r2 ] || cf "($mode) replace.txt was not replaced by the new pack's copy: '$(cat "$d/replace.txt" 2>/dev/null)'"
  [ "$(cat "$d/keepedit.txt" 2>/dev/null)" = 'k1 mine' ] || cf "($mode) keepedit.txt, which the kit did not change, lost the project's edit: '$(cat "$d/keepedit.txt" 2>/dev/null)'"
  [ "$(cat "$d/merge.txt" 2>/dev/null)" = 'g1 mine' ] || cf "($mode) merge.txt, edited here and changed by the kit, was written over: '$(cat "$d/merge.txt" 2>/dev/null)'"
  printf '%s\n' "$items" | grep -F 'merge mod/merge.txt' >/dev/null || cf "($mode) merge.txt has no merge item: $(printf '%s' "$items" | cut -c1-160 | head -3 | tr '\n' '|')"
  n="$(find "$t/.kit-upgrade/files" -type f -name 'merge.txt*' 2>/dev/null)"; n="$(printf '%s\n' "$n" | sed -n 1p)"
  { [ -n "$n" ] && [ "$(cat "$n")" = g2 ]; } || cf "($mode) the staged copy of merge.txt is not the new pack's bytes: '${n:-none}'"
  [ "$(cat "$d/same.txt" 2>/dev/null)" = s2 ] || cf "($mode) same.txt, which the project already held as the new kit has it, changed: '$(cat "$d/same.txt" 2>/dev/null)'"
  printf '%s\n' "$items" | grep -v '^- \[ \] files moved into a pack' | grep -E 'mod/(same|replace|keepedit|f[0-9][0-9])\.txt' >/dev/null \
    && cf "($mode) a member the three-way rule settles has an item of its own: $(printf '%s\n' "$items" | grep -v '^- \[ \] files moved into a pack' | grep -E 'mod/(same|replace|keepedit|f[0-9][0-9])\.txt' | cut -c1-140 | head -2 | tr '\n' '|')"
  if [ "$mode" != steady-whole ]; then [ ! -e "$d/absent.txt" ] || cf "($mode) absent.txt, deleted by the project, came back"; fi
  printf '%s\n' "$items" | grep -F 'mod/absent.txt' >/dev/null && cf "($mode) absent.txt, deleted by the project, has an item"
  # A partly unpacked pack (steady: absent.txt deleted) takes no new member: a tree that holds only some of a pack's files,
  # a slimmed one that kept an edit among them, would otherwise gain a loose file at every upgrade and never be whole.
  if [ "$mode" = steady ]; then
    [ ! -e "$d/fresh.txt" ] || cf "($mode) fresh.txt was written loose into a pack the project holds only partly"
  else
    [ "$(cat "$d/fresh.txt" 2>/dev/null)" = fresh1 ] || cf "($mode) fresh.txt, new in a pack the project holds whole, was not added: '$(cat "$d/fresh.txt" 2>/dev/null)'"
  fi
  [ -f "$d/gone.txt" ] || cf "($mode) gone.txt, which only the old pack held, was deleted"
  printf '%s\n' "$items" | grep -F 'removed upstream: mod/gone.txt' >/dev/null || cf "($mode) gone.txt, which the new pack no longer holds, is not listed as removed upstream"
}

# =============================================================================
# CASE — a kit that moved files into a pack gets ONE item for the pack, not one "removed upstream" item per file
# =============================================================================
# The members a pack still holds are not removed; the one it no longer holds is.
case_kit_upgrade_groups_files_that_moved_into_a_pack() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh gives one grouped item for files that moved into a pack (its count, the pack, and the two commands that slim and restore), lists no still-packed member as removed upstream, and leaves a project that holds none of them alone"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }

  _upk_world crossing || { _fixture_die "case_kit_upgrade_groups_files_that_moved_into_a_pack: the fixture world was not built."; return; }
  local held
  held="$(find "$KU_T/$_UPK_DIR" -type f ! -name gone.txt | wc -l | tr -d ' ')"   # what the project holds before the run, less gone.txt (the one file the pack no longer holds): the count the item must carry
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 0 ] || cf "(a) exited $(_ku_rc a): $(_ku_out a)"
  local items flood grp
  items="$(_upk_items)"
  flood="$(printf '%s\n' "$items" | grep -c 'removed upstream: mod/')"
  [ "$flood" -le 1 ] || cf "(a) $flood members are listed one by one as removed upstream (only mod/gone.txt really was): $(printf '%s\n' "$items" | grep 'removed upstream: mod/' | cut -c1-100 | head -3 | tr '\n' '|')"
  grp="$(printf '%s\n' "$items" | grep -F "packs/$_UPK_NAME.kitpack" | grep -v '^- \[ \] merge')"
  [ "$(printf '%s\n' "$grp" | grep -c .)" = 1 ] || cf "(a) the pack has $(printf '%s\n' "$grp" | grep -c .) grouped items, want exactly one: $(printf '%s' "$items" | cut -c1-200 | head -4 | tr '\n' '|')"
  printf '%s' "$grp" | grep -F "xargs git rm -qf -- < .kit-upgrade/moved/$_UPK_NAME.paths" >/dev/null || cf "(a) the grouped item does not name the command that slims the tree: $grp"
  printf '%s' "$grp" | grep -F "./scripts/pack.sh unpack $_UPK_NAME" >/dev/null || cf "(a) the grouped item does not name the command that brings the files back: $grp"
  printf '%s' "$grp" | grep -F 'pack.sh remove' >/dev/null && cf "(a) the grouped item still sends the project to pack.sh remove, which keeps every file git tracks: $grp"
  printf '%s' "$grp" | grep -E "(^|[^0-9])$held files" >/dev/null || cf "(a) the grouped item does not carry the count of files it covers ($held members on disk): $grp"
  [ -f "$KU_T/$_UPK_DIR/f01.txt" ] && [ -f "$KU_T/$_UPK_DIR/gone.txt" ] || cf "(a) an upgrade deleted a file it moved into the pack"
  _upk_rows crossing a
  # (a2) the command the item names, run in the state it appears in (loose, git-tracked copies): the tree slims, an edited member stays
  local paths="$KU_T/.kit-upgrade/moved/$_UPK_NAME.paths"
  [ -f "$paths" ] || cf "(a2) the item's list of files, .kit-upgrade/moved/$_UPK_NAME.paths, was not written"
  grep -qxF "$_UPK_DIR/keepedit.txt" "$paths" 2>/dev/null && cf "(a2) the list holds keepedit.txt, which the project edited"
  grep -qxF "$_UPK_DIR/merge.txt" "$paths" 2>/dev/null && cf "(a2) the list holds merge.txt, which the project edited"
  grep -qxF "$_UPK_DIR/f01.txt" "$paths" 2>/dev/null || cf "(a2) the list does not hold f01.txt, which is byte-equal to the pack's"
  grep -qxF "$_UPK_DIR/fresh.txt" "$paths" 2>/dev/null || cf "(a2) the list does not hold fresh.txt, written new by this run: slimming would leave it loose, the pack partly unpacked"
  printf '%s' "$grp" | grep -F '1 file(s) new in this release' >/dev/null || cf "(a2) the item does not say a file new in this release is on the list: $grp"
  # the checklist's own order: the upgrade is committed before its items are worked
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the upgrade, committed" >/dev/null 2>&1
  ( cd "$KU_T" && bash -c "xargs git rm -qf -- < .kit-upgrade/moved/$_UPK_NAME.paths" ) >/dev/null 2>&1 \
    || cf "(a2) the command the item names exited non-zero"
  [ ! -e "$KU_T/$_UPK_DIR/f01.txt" ] && [ ! -e "$KU_T/$_UPK_DIR/replace.txt" ] && [ ! -e "$KU_T/$_UPK_DIR/same.txt" ] \
    || cf "(a2) the command did not slim the tree: $(ls "$KU_T/$_UPK_DIR" 2>/dev/null | head -5 | tr '\n' ' ')"
  [ ! -e "$KU_T/$_UPK_DIR/fresh.txt" ] || cf "(a2) after the slim command the new member fresh.txt is still loose"
  [ "$(cat "$KU_T/$_UPK_DIR/keepedit.txt" 2>/dev/null)" = 'k1 mine' ] && [ "$(cat "$KU_T/$_UPK_DIR/merge.txt" 2>/dev/null)" = 'g1 mine' ] \
    || cf "(a2) the command removed a member the project edited"
  printf '%s' "$grp" | grep -F 'keepedit.txt' >/dev/null || cf "(a2) the item does not name the edited members it keeps: $grp"

  # (b) a project that slimmed the tree before (it holds no member): nothing of the pack is written or listed.
  _upk_world crossing || { _fixture_die "case_kit_upgrade_groups_files_that_moved_into_a_pack: the fixture world (b) was not built."; return; }
  rm -rf "$KU_T/$_UPK_DIR"; git -C "$KU_T" add -A; git -C "$KU_T" commit -qm "slimmed" >/dev/null 2>&1
  _ku_run b --into "$KU_T"
  [ "$(_ku_rc b)" = 0 ] || cf "(b) exited $(_ku_rc b): $(_ku_out b)"
  [ ! -e "$KU_T/$_UPK_DIR" ] || cf "(b) a project that holds none of the pack's files had some written: $(ls "$KU_T/$_UPK_DIR" | head -3 | tr '\n' ' ')"
  _upk_items | grep -F 'mod/' >/dev/null && cf "(b) a project holding none of the pack's files has items for them: $(_upk_items | grep -F 'mod/' | cut -c1-120 | head -2 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a project that has unpacked a pack keeps the three-way rule over its members, release after release
# =============================================================================
case_kit_upgrade_derives_rows_for_a_pack_the_project_has_unpacked() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh over a pack the project has unpacked decides each member by the three-way rule: replaced when as the old pack had it, kept when the kit did not change it, a merge item with the new copy staged when both changed it, nothing when the project already has the new one, listed and kept when only the old pack held it, not brought back when the project deleted it, and added when new"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }

  _upk_world steady || { _fixture_die "case_kit_upgrade_derives_rows_for_a_pack_the_project_has_unpacked: the fixture world was not built."; return; }
  _ku_run s --into "$KU_T"
  [ "$(_ku_rc s)" = 0 ] || cf "(steady) exited $(_ku_rc s): $(_ku_out s)"
  _upk_rows steady s
  local part paths="$KU_T/.kit-upgrade/moved/$_UPK_NAME.paths"
  part="$(_upk_items | grep -F 'pack partly unpacked')"
  [ "$(printf '%s\n' "$part" | grep -c .)" = 1 ] || cf "(steady) a pack held only partly has $(printf '%s\n' "$part" | grep -c .) item(s) saying so, want one: $(_upk_items | cut -c1-160 | head -4 | tr '\n' '|')"
  printf '%s' "$part" | grep -F "./scripts/pack.sh unpack $_UPK_NAME" >/dev/null || cf "(steady) the item does not name the unpack: $part"
  printf '%s' "$part" | grep -F "xargs git rm -qf -- < .kit-upgrade/moved/$_UPK_NAME.paths" >/dev/null || cf "(steady) the item does not name the command that slims again: $part"
  printf '%s' "$part" | grep -F '1 file(s) new in this release were not written' >/dev/null || cf "(steady) the item does not say a new file was not written: $part"
  printf '%s' "$part" | grep -E 'keeps the [0-9]+ you edited, so the pack stays partly unpacked' >/dev/null || cf "(steady) the item offers to slim again and does not say slimming keeps the edited files and leaves the pack partly unpacked: $part"
  grep -qxF "$_UPK_DIR/f01.txt" "$paths" 2>/dev/null && grep -qxF "$_UPK_DIR/replace.txt" "$paths" || cf "(steady) the slim list lacks a held member that is as the kit ships it"
  grep -qxE "$_UPK_DIR/(keepedit|merge|absent|fresh)\.txt" "$paths" 2>/dev/null && cf "(steady) the slim list holds an edited or absent member: $(grep -E 'keepedit|merge|absent|fresh' "$paths" | tr '\n' ' ')"
  # the pack file itself is a row like any other: the project's copy was as shipped, so the new pack replaces it
  cmp -s "$KU_NEW/packs/$_UPK_NAME.kitpack" "$KU_T/packs/$_UPK_NAME.kitpack" || cf "(steady) the project's pack was not replaced by the new kit's"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the upgrade, committed" >/dev/null 2>&1
  ( cd "$KU_T" && bash -c "xargs git rm -qf -- < .kit-upgrade/moved/$_UPK_NAME.paths" ) >/dev/null 2>&1 || cf "(steady) the slim command the item names exited non-zero"
  [ ! -e "$KU_T/$_UPK_DIR/f01.txt" ] && [ "$(cat "$KU_T/$_UPK_DIR/keepedit.txt" 2>/dev/null)" = 'k1 mine' ] || cf "(steady) slimming again did not remove the shipped files and keep the edited one"
  # the same project holding every member: the new one is added, and nothing is said about a partly held pack
  _upk_world steady-whole || { _fixture_die "case_kit_upgrade_derives_rows_for_a_pack_the_project_has_unpacked: the whole world was not built."; return; }
  _ku_run w --into "$KU_T"
  [ "$(_ku_rc w)" = 0 ] || cf "(steady-whole) exited $(_ku_rc w): $(_ku_out w)"
  _upk_rows steady-whole w
  _upk_items | grep -F 'pack partly unpacked' >/dev/null && cf "(steady-whole) a pack held whole has an item that says it is held partly"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a pack is a file like any shipped file: replaced when as shipped, never overwritten when edited
# =============================================================================
case_kit_upgrade_replaces_a_pack_like_any_shipped_file() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh replaces a pack the project holds as shipped, and stages an edited pack as a merge item that says to take the kit's pack and never to edit one"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }

  _upk_world steady || { _fixture_die "case_kit_upgrade_replaces_a_pack_like_any_shipped_file: the fixture world was not built."; return; }
  _ku_run a --into "$KU_T"
  cmp -s "$KU_NEW/packs/$_UPK_NAME.kitpack" "$KU_T/packs/$_UPK_NAME.kitpack" || cf "(a) a pack held as shipped was not replaced by the new one"

  _upk_world steady || { _fixture_die "case_kit_upgrade_replaces_a_pack_like_any_shipped_file: the fixture world (b) was not built."; return; }
  printf 'damaged\n' >> "$KU_T/packs/$_UPK_NAME.kitpack"; git -C "$KU_T" commit -qam "edit the pack" >/dev/null 2>&1
  _ku_run b --into "$KU_T"
  [ "$(_ku_rc b)" = 0 ] || cf "(b) exited $(_ku_rc b): $(_ku_out b)"
  cmp -s "$KU_NEW/packs/$_UPK_NAME.kitpack" "$KU_T/packs/$_UPK_NAME.kitpack" && cf "(b) an edited pack was overwritten"
  _upk_items | grep -F "merge packs/$_UPK_NAME.kitpack" | grep -Fi 'never edit a pack' >/dev/null \
    || cf "(b) the edited pack has no merge item that says a pack is never edited: $(_upk_items | grep -F 'kitpack' | cut -c1-200 | head -2 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PACK THE NEW KIT NO LONGER SHIPS IS ONE ITEM THAT SAYS WHAT IT LEFT, AND NOTHING OF IT IS DELETED
# =============================================================================
# The members have no manifest rows, so without this item nothing tells the project that its unpacked files are its own now. Rows:
#   (a) unpacked and committed, two edited, one deleted: the item counts the members on disk, and pack and members are byte for byte as they were
#   (b) unpacked by pack.sh and not committed: the commands the item prints, run in its order, take the unused files and the pack out
#   (c) never unpacked: the item says no file of it is here
#   (d) the project's own copy cannot be read: the plain line for a file the project changed, and nothing deleted
#   (e) a module's pack, read where it lies: the plain line, never "nothing uses it"
case_kit_upgrade_says_what_a_pack_it_no_longer_ships_leaves() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh gives one item for a pack the new kit no longer ships, says how many of its files are on disk and that they are the project's own, deletes neither, and the commands it prints take an unused one out"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local die="${FUNCNAME[0]}: the fixture world was not built" pk="packs/$_UPK_NAME.kitpack" items before all n l

  _upk_world steady without || { _fixture_die "$die (a)"; return; }
  before="$(cd "$KU_T" && find "$_UPK_DIR" packs -type f | LC_ALL=C sort | while IFS= read -r l; do _ku_sha "$l"; done)"
  n="$(find "$KU_T/$_UPK_DIR" -type f | wc -l | tr -d ' ')"; all=$((n + 1))   # absent.txt is the one deleted
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 0 ] || cf "(a) exited $(_ku_rc a): $(_ku_out a)"
  items="$(_upk_items | grep -F -e "$pk" -e "$_UPK_DIR/")"
  [ "$(printf '%s\n' "$items" | grep -c .)" = 1 ] || cf "(a) the pack and its members have $(printf '%s\n' "$items" | grep -c .) items, want one: $(printf '%s' "$items" | cut -c1-200 | tr '\n' '|')"
  case "$items" in *"$pk"*"$n of its $all files"*"this project's own"*) ;; *) cf "(a) the item does not say that $n of its $all files are here and are this project's own: $items" ;; esac
  [ "$(cd "$KU_T" && find "$_UPK_DIR" packs -type f | LC_ALL=C sort | while IFS= read -r l; do _ku_sha "$l"; done)" = "$before" ] || cf "(a) the pack or a member of it was changed or deleted"

  _upk_world steady-whole without || { _fixture_die "$die (b)"; return; }
  ( cd "$KU_T" && git rm -rqf "$_UPK_DIR" && mkdir -p scripts && cp -R "$REAL_SCRIPTS/lib" "$REAL_SCRIPTS/pack.sh" scripts/ \
    && git add -A && git commit -qm "not unpacked" && ./scripts/pack.sh unpack "$_UPK_NAME" ) >/dev/null 2>&1 || { _fixture_die "$die (b, unpack)"; return; }
  _ku_run b --into "$KU_T"
  items="$(_upk_items | grep -F "$pk")"
  for l in "./scripts/pack.sh remove $_UPK_NAME" "rm -f $pk packs/$_UPK_NAME.wrote"; do
    case "$items" in *"\`$l\`"*) ( cd "$KU_T" && bash -c "$l" ) >/dev/null 2>&1 || cf "(b) the printed command failed: $l" ;; *) cf "(b) the item does not print: $l: $items" ;; esac
  done
  [ ! -e "$KU_T/$_UPK_DIR" ] && [ ! -e "$KU_T/$pk" ] || cf "(b) after the printed commands the unused files or the pack are still there"

  _upk_world steady-whole without || { _fixture_die "$die (c)"; return; }
  git -C "$KU_T" rm -rqf "$_UPK_DIR" && git -C "$KU_T" commit -qm "none unpacked" || { _fixture_die "$die (c, removal)"; return; }
  _ku_run c --into "$KU_T"
  case "$(_upk_items | grep -F "$pk")" in *"none of its files is in this project"*) ;; *) cf "(c) the item does not say that no file of the pack is here: $(_upk_items | grep -F "$pk")" ;; esac

  _upk_world edited without || { _fixture_die "$die (d)"; return; }
  _ku_run d --into "$KU_T"
  [ "$(_ku_rc d)" = 0 ] || cf "(d) exited $(_ku_rc d): $(_ku_out d)"
  case "$(_upk_items | grep -F "$pk")" in *"this project changed it"*) ;; *) cf "(d) a pack that cannot be read has no plain line: $(_upk_items | grep -F "$pk")" ;; esac
  [ -f "$KU_T/$pk" ] && [ -f "$KU_T/$_UPK_DIR/merge.txt" ] || cf "(d) the pack or a member was deleted"

  _upk_world steady-whole without || { _fixture_die "$die (e)"; return; }
  mkdir -p "$SB_TMP/mpk/modules/m" && printf 'x\n' > "$SB_TMP/mpk/modules/m/module.manifest" \
    && sh "$REAL_SCRIPTS/lib/kitpack.sh" build "$SB_TMP/mpk" "$KU_T/packs/m.kitpack" m 1700000000 >/dev/null 2>&1 || { _fixture_die "$die (e, the module's pack)"; return; }
  printf '%s  packs/m.kitpack  KIT  -\n' "$(_ku_sha "$KU_T/packs/m.kitpack")" >> "$KU_T/process/KIT-MANIFEST"
  git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "a module's pack" || { _fixture_die "$die (e, commit)"; return; }
  _ku_run e --into "$KU_T"
  items="$(_upk_items | grep -F "packs/m.kitpack")"
  case "$items" in *"nothing uses it"*|"") cf "(e) a module's pack, which module.sh reads where it lies, is called unused or has no item: $items" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a module the new kit ships inside a pack is a module the new kit ships
# =============================================================================
# The module scan read the new kit's modules/<name>/ and found none, so an enabled module read as "no longer shipped" and its
# placed files were never compared. The control is the same new kit with the module loose: the upgrade must leave the project's
# files, the staged module copies and the checklist items the same, but for the one item about the files that moved into the pack.
case_kit_upgrade_scans_modules_in_packs() {
  cf_reset
  local L="kit-upgrade.sh over a project with a module enabled, the new kit shipping that module inside a pack, reads the module as shipped: no item says the new kit no longer ships it, and the project's files, the staged module copies and the checklist items equal those of the same upgrade with the module loose, but for one item about the files that moved"
  _mu_reason="$(_mu_example_reason)"; if [ -n "$_mu_reason" ]; then skp_lived "$L" "$_mu_reason"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _mu_subject_ok || { finish "$L"; return; }
  _mu_pair
  _mu_project_edits; _mu_land "the project's edits to the module"
  _mu_new_version
  local loose="$SB_TMP/new-kit-loose" stage="$SB_TMP/pk-stage" ctl="$SB_TMP/project-loose" packed="$SB_WORK" rcl rcp lo pa
  cp -R "$MU_NEW" "$loose"; cp -R "$SB_WORK" "$ctl"
  mkdir -p "$stage/modules" "$MU_NEW/packs"
  cp -R "$MU_NEW/modules/example" "$stage/modules/example"
  sh "$REAL_SCRIPTS/lib/kitpack.sh" build "$stage" "$MU_NEW/packs/example.kitpack" example 1700000000 >/dev/null 2>&1 \
    || { _fixture_die "case_kit_upgrade_scans_modules_in_packs: the module pack was not built."; return; }
  rm -rf "$MU_NEW/modules/example"; _mu_manifest "$MU_NEW"
  # the fixture's manifest rows only scripts/ and modules/; the pack is the one row it adds
  printf '%s  packs/example.kitpack  KIT  -\n' "$(_ku_sha "$MU_NEW/packs/example.kitpack")" >> "$MU_NEW/process/KIT-MANIFEST"
  [ ! -e "$MU_NEW/modules/example" ] && [ -f "$MU_NEW/packs/example.kitpack" ] || { _fixture_die "case_kit_upgrade_scans_modules_in_packs: the new kit still holds the module loose."; return; }

  local new_save="$MU_NEW"
  MU_NEW="$loose"; _mu_up "$ctl"; rcl="$_mu_rc"; lo="$_mu_out"
  MU_NEW="$new_save"; _mu_up "$packed"; rcp="$_mu_rc"; pa="$_mu_out"
  [ "$rcl" -eq 0 ] || cf "(control) the loose upgrade exited $rcl: $(printf '%s' "$lo" | tr '\n' '|' | cut -c1-240)"
  [ "$rcp" -eq 0 ] || cf "(packed) the upgrade exited $rcp: $(printf '%s' "$pa" | tr '\n' '|' | cut -c1-240)"
  grep -F 'module example is enabled here and the new kit no longer ships it' "$packed/process/UPGRADE-CHECKLIST.md" >/dev/null 2>&1 \
    && cf "(packed) an item says the new kit no longer ships the module: $(grep -F 'no longer ships it' "$packed/process/UPGRADE-CHECKLIST.md" | cut -c1-160 | sed -n 1p)"
  grep -F 'removed upstream: modules/example/' "$packed/process/UPGRADE-CHECKLIST.md" >/dev/null 2>&1 \
    && cf "(packed) a member of the module's pack is listed as removed upstream ($(grep -cF 'removed upstream: modules/example/' "$packed/process/UPGRADE-CHECKLIST.md") of them; the control lists $(grep -cF 'removed upstream: modules/example/' "$ctl/process/UPGRADE-CHECKLIST.md")): $(grep -F 'removed upstream: modules/example/' "$packed/process/UPGRADE-CHECKLIST.md" | sed 's/ — .*//' | head -3 | tr '\n' '|')"
  [ "$(printf '%s\n' "$lo" | grep -F 'enabled modules (example)')" = "$(printf '%s\n' "$pa" | grep -F 'enabled modules (example)')" ] \
    || cf "(packed) the module's findings differ from the loose control's: [$(printf '%s\n' "$pa" | grep -F 'enabled modules' | cut -c1-200)] against [$(printf '%s\n' "$lo" | grep -F 'enabled modules' | cut -c1-200)]"
  diff -r -x .git -x .kit-upgrade -x packs -x UPGRADE-CHECKLIST.md "$ctl" "$packed" >/dev/null 2>&1 \
    || cf "(packed) the project's files differ from the loose control's: $(diff -rq -x .git -x .kit-upgrade -x packs -x UPGRADE-CHECKLIST.md "$ctl" "$packed" 2>&1 | head -3 | tr '\n' '|' | cut -c1-300)"
  diff -r "$ctl/.kit-upgrade/modules" "$packed/.kit-upgrade/modules" >/dev/null 2>&1 \
    || cf "(packed) the staged module copies differ from the loose control's: $(diff -rq "$ctl/.kit-upgrade/modules" "$packed/.kit-upgrade/modules" 2>&1 | head -3 | tr '\n' '|' | cut -c1-300)"
  [ "$(grep '^- \[ \]' "$ctl/process/UPGRADE-CHECKLIST.md" | sort)" = "$(grep '^- \[ \]' "$packed/process/UPGRADE-CHECKLIST.md" | grep -v '^- \[ \] files moved into a pack' | sort)" ] \
    || cf "(packed) the checklist items differ from the loose control's beyond the grouped item: $(grep '^- \[ \]' "$packed/process/UPGRADE-CHECKLIST.md" | cut -c1-90 | head -4 | tr '\n' '|')"
  [ "$(grep -c '^- \[ \] files moved into a pack: .*packs/example.kitpack' "$packed/process/UPGRADE-CHECKLIST.md" 2>/dev/null)" = 1 ] \
    || cf "(packed) the checklist does not carry exactly one grouped item for the module's pack"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — an upgrade over a pack, run again from the state a kill before each of its writes leaves, ends as an uninterrupted one
# =============================================================================
# The pack file is replaced where the manifest puts it, before the checklist: a run killed after that starts again with no old pack in
# the working tree, and the old side of every member's row (its hash in the old pack) would be unknown, so a member the project had
# left alone would read as one it edited. The old pack is therefore read from the project's last commit when the working copy is no
# longer it; this case holds that at every write.
_upk_killed_at_every_write() {   # <mode of _upk_world> <the label's words for it>
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh over a pack, run again from the state a SIGKILL before each of its writes would leave, ends with the project and its checklist exactly as an uninterrupted run leaves them, wherever the kill falls, $2"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the kill stand-ins cannot walk the process tree"; teardown; return; }
  _md_make_count_shim
  local mode="$1" run="$SB_TMP/run" clean="$SB_TMP/clean" img="$SB_TMP/images" n total rootp rc reals
  _upk_kill_run() {   # <case's env for the stand-ins>… — the upgrade of $run, killed or copied by them; status in rc
    rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"; rc=0
    ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR -u KIT_PROGRESS_DIR TMPDIR="$(_md_kill_tmp)" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" \
        KILL_COUNT="$SB_TMP/count" KILL_PID_FILE="$SB_TMP/kill-pid" "$@" \
        bash -c 'echo $$ > "$KILL_PID_FILE"; exec "$@"' _ "$KU_NEW/scripts/kit-upgrade.sh" --into "$run" ) >"$SB_TMP/killed.out" 2>&1 || rc=$?
  }
  _upk_world "$mode" || { _fixture_die "${FUNCNAME[1]}: the fixture world ($mode) was not built."; return; }
  rm -rf "$clean"; cp -R "$KU_T" "$clean"
  _ku_run "clean-$mode" --into "$clean"
  [ "$(_ku_rc "clean-$mode")" = 0 ] || { cf "($mode, control) the uninterrupted upgrade exited $(_ku_rc "clean-$mode"): $(_ku_out "clean-$mode")"; finish "$L"; teardown; return; }
  # one run, the project copied before each of its writes
  rm -rf "$run" "$img"; cp -R "$KU_T" "$run"; mkdir "$img"
  _upk_kill_run KILL_NTH=999999999 KILL_IMAGES="$img" KILL_CP="$(command -v cp)"
  [ "$rc" -eq 0 ] || { cf "($mode, control) the copied upgrade exited $rc: $(tr '\n' '|' < "$SB_TMP/killed.out" | cut -c1-300)"; finish "$L"; teardown; return; }
  total="$(cat "$SB_TMP/count")"
  [ "$total" -ge 5 ] || cf "($mode, control) the kill stand-ins counted only $total write(s), so the enumeration did not reach the writes of the pack's members"
  [ "$(find "$img" -mindepth 1 -maxdepth 1 | grep -c .)" -eq "$total" ] || cf "($mode, control) $total write(s) counted and $(find "$img" -mindepth 1 -maxdepth 1 | grep -c .) state(s) copied"
  # the copies are what a kill leaves: a real SIGKILL at the first, the middle and the last write, compared whole
  reals=0
  for n in $(_md_real_kills $(seq 1 "$total")); do
    rm -rf "$run"; cp -R "$KU_T" "$run"
    _upk_kill_run KILL_NTH="$n"
    if [ "$rc" -ne 137 ]; then cf "($mode, write $n) exit $rc, want the kill's 137: $(tr '\n' '|' < "$SB_TMP/killed.out" | cut -c1-300)"; continue; fi
    _md_same_state "$mode, write $n" "$run" "$img/$n"; reals=$((reals + 1))
  done
  # each state, run again; one equal to a state already run again (a write that changed nothing) has its answer
  _MD_STATES=" "; _MD_SAME=0; n=1
  while [ "$n" -le "$total" ]; do
    if _md_seen_state "$img/$n"; then n=$((n + 1)); continue; fi
    _md_take_state "$img/$n" "$run"
    _ku_run "again-$mode" --into "$run"
    if [ "$(_ku_rc "again-$mode")" != 0 ]; then cf "($mode, write $n) running the killed upgrade again exited $(_ku_rc "again-$mode"): $(_ku_out "again-$mode")"; n=$((n + 1)); continue; fi
    diff -r -x .git "$clean" "$run" >/dev/null 2>&1 \
      || cf "($mode, write $n) the project after the rerun differs from an uninterrupted run's: $(diff -rq -x .git "$clean" "$run" 2>&1 | head -2 | tr '\n' '|' | cut -c1-300)"
    n=$((n + 1))
  done
  echo "      ($mode: $total write(s), each a kill point; $_MD_SAME left a state equal to an earlier one's, $((total - _MD_SAME)) run again; $reals real kill(s) left the copied state)"
  unset -f _upk_kill_run
  finish "$L"
  teardown
}
case_kit_upgrade_killed_at_every_write_over_the_release_that_makes_the_pack_ends_as_an_uninterrupted_run_does() { _upk_killed_at_every_write crossing "in the release that moves the files into the pack"; }
case_kit_upgrade_killed_at_every_write_over_a_pack_ends_as_an_uninterrupted_run_does() { _upk_killed_at_every_write steady "in a release whose old kit already had the pack"; }
case_kit_upgrade_killed_at_every_write_over_a_pack_the_project_edited_ends_as_an_uninterrupted_run_does() { _upk_killed_at_every_write edited "over a pack whose old copy the project edited"; }

# =============================================================================
# CASE — when the old side of a pack's members cannot be told, no member is added, and one item says what was left out
# =============================================================================
# The project's own copy of the old pack was edited and committed (or deleted and committed): the old manifest holds a row for the pack
# and none for the members, so "the project deleted it" cannot be told from "new in the pack". A member the project deleted must not
# come back; nothing is added.
case_kit_upgrade_adds_no_member_when_the_old_pack_cannot_be_read() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh over a pack whose old copy the project edited and committed adds no member the project does not hold, writes nothing over a member it holds, and lists the members it left out in one item that names the unpack"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local w items
  for w in edited deleted; do
    _upk_world steady || { _fixture_die "${FUNCNAME[0]}: the fixture world ($w) was not built."; return; }
    if [ "$w" = edited ]; then printf 'damaged\n' >> "$KU_T/packs/$_UPK_NAME.kitpack"
    else rm -f "$KU_T/packs/$_UPK_NAME.kitpack"; fi
    git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the pack, $w" >/dev/null 2>&1
    _ku_run "$w" --into "$KU_T"
    [ "$(_ku_rc "$w")" = 0 ] || cf "($w) exited $(_ku_rc "$w"): $(_ku_out "$w")"
    items="$(_upk_items)"
    [ ! -e "$KU_T/$_UPK_DIR/absent.txt" ] || cf "($w) absent.txt, deleted by the project, was added back although the old side cannot be told"
    [ ! -e "$KU_T/$_UPK_DIR/fresh.txt" ] || cf "($w) fresh.txt was added although the project's old pack cannot be read"
    [ "$(cat "$KU_T/$_UPK_DIR/keepedit.txt" 2>/dev/null)" = 'k1 mine' ] && [ "$(cat "$KU_T/$_UPK_DIR/merge.txt" 2>/dev/null)" = 'g1 mine' ] \
      || cf "($w) a member the project edited was written over"
    printf '%s\n' "$items" | grep -F 'files in a pack this project does not hold' | grep -F "./scripts/pack.sh unpack $_UPK_NAME" | grep -F 'absent.txt' >/dev/null \
      || cf "($w) no item says the members left out (absent.txt, fresh.txt) and the unpack that writes them: $(printf '%s' "$items" | cut -c1-150 | head -4 | tr '\n' '|')"
    printf '%s\n' "$items" | grep -F 'files in a pack this project does not hold' | grep -F "cp .kit-upgrade/packs/$_UPK_NAME.kitpack packs/$_UPK_NAME.kitpack" >/dev/null \
      || cf "($w) the item does not give the first step, the copy of the kit's pack: $(printf '%s\n' "$items" | grep -F 'does not hold' | cut -c1-300)"
    # the two steps the item gives, run in the state it appears in: the member the kit ships comes back, a member the project holds is not touched
    mkdir -p "$KU_T/scripts" && cp "$REAL_SCRIPTS/pack.sh" "$KU_T/scripts/" && cp -R "$REAL_SCRIPTS/lib" "$KU_T/scripts/" 2>/dev/null
    ( cd "$KU_T" && cp .kit-upgrade/packs/$_UPK_NAME.kitpack packs/$_UPK_NAME.kitpack && ./scripts/pack.sh unpack "$_UPK_NAME" ) >"$SB_TMP/steps-$w.out" 2>&1 \
      || cf "($w) the two steps the item gives did not both succeed: $(tr '\n' '|' < "$SB_TMP/steps-$w.out" | cut -c1-300)"
    [ "$(cat "$KU_T/$_UPK_DIR/absent.txt" 2>/dev/null)" = b2 ] && [ "$(cat "$KU_T/$_UPK_DIR/fresh.txt" 2>/dev/null)" = fresh1 ] \
      || cf "($w) after the item's two steps the members the kit ships are not there: absent.txt='$(cat "$KU_T/$_UPK_DIR/absent.txt" 2>/dev/null)' fresh.txt='$(cat "$KU_T/$_UPK_DIR/fresh.txt" 2>/dev/null)'"
    [ "$(cat "$KU_T/$_UPK_DIR/keepedit.txt" 2>/dev/null)" = 'k1 mine' ] || cf "($w) the unpack touched a member the project holds"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — nothing byte-equal to the pack's gives no slim command
# =============================================================================
# An empty list must not become `xargs git rm` (GNU xargs without -r runs the command once with no paths; BSD xargs does not).
case_kit_upgrade_gives_no_slim_command_when_no_member_matches_the_pack() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh over a project that edited every member it holds says there is nothing to slim and gives no xargs git rm command"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local f g
  _upk_world crossing || { _fixture_die "${FUNCNAME[0]}: the fixture world was not built."; return; }
  for f in "$KU_T/$_UPK_DIR"/*.txt; do printf 'mine\n' >> "$f"; done
  printf 'mine\n' > "$KU_T/$_UPK_DIR/fresh.txt"   # the member new in this release is the project's own file here too, or it would be on the list
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "edit every member" >/dev/null 2>&1
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 0 ] || cf "exited $(_ku_rc a): $(_ku_out a)"
  g="$(_upk_items | grep -F 'files moved into a pack')"
  printf '%s' "$g" | grep -F 'Nothing to slim' >/dev/null || cf "the item does not say there is nothing to slim: $g"
  printf '%s' "$g" | grep -F 'xargs git rm' >/dev/null && cf "the item gives a slim command for an empty list: $g"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a pack in the new kit that cannot be read refuses the upgrade before anything is written
# =============================================================================
case_kit_upgrade_refuses_a_new_pack_it_cannot_read() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh refuses, writing nothing, when a pack in the new kit cannot be read, and its Next names the reader's verify"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _upk_world crossing || { _fixture_die "${FUNCNAME[0]}: the fixture world was not built."; return; }
  printf 'not a pack\n' > "$KU_NEW/packs/$_UPK_NAME.kitpack"; _ku_manifest "$KU_NEW"
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 1 ] || cf "exited $(_ku_rc a), want the refusal's 1: $(_ku_out a)"
  grep -F "kitpack.sh verify" "$SB_TMP/a.out" >/dev/null || cf "the refusal's Next does not name the reader's verify: $(_ku_out a)"
  # a refusal's own progress record (.progress-records/) is not a change the upgrade made
  [ -z "$(git -C "$KU_T" status --porcelain 2>/dev/null | grep -v '^?? .progress-records/')" ] || cf "a refused upgrade left changes in the project: $(git -C "$KU_T" status --porcelain | head -3 | tr '\n' '|')"
  finish "$L"
  teardown
}
