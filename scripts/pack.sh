#!/usr/bin/env bash
# KIT-CLASS: KIT — list, verify, unpack and remove the packs a project holds. See process/EXTRACTION.md.
# Contract: process/contracts/pack.md.
#
# A pack is a file of the kit's own files, shipped packed instead of loose (process/MODULES.md § Packs).
# Nothing reads inside one until it is unpacked. Unpacking writes its members at the paths they have in
# the kit; removing takes them back out. Neither commits: unpacked files are the project's, to review and
# commit like any other.
#
# Usage:
#   ./scripts/pack.sh list
#   ./scripts/pack.sh verify [<name>]
#   ./scripts/pack.sh unpack <name>
#   ./scripts/pack.sh unpack --all
#   ./scripts/pack.sh remove <name>
#
# list      each pack: its name, how many members, and whether it is packed, unpacked or partly unpacked.
# verify    each pack, or one, is whole, every member is allowed (symlinks, `.git`, paths outside the
#           format's alphabet are refused) and its file is named for the pack inside it; and the project holds it
#           packed or unpacked, not partly (some of its members on disk and some not). Writes nothing.
# unpack    write the members the project lacks, each whole or not at all, and record each path in
#           <pack>.wrote beside the pack before writing it. A member already on disk is left exactly as it is
#           and counted, never overwritten. Everything that can be checked is checked, for every pack named
#           and for the paths of all of them together (two packs may not write one path, nor a file where
#           another needs a directory, nor two paths that differ only by case), before the first byte is
#           written; a symlink, or a file where a directory must go, refuses and writes nothing. A write
#           that fails or is interrupted partway leaves the members already written, each in the record, and
#           may leave one temporary file (.kitpack.<pid>.XXXXXX) beside a member: the next unpack removes it and says so.
# remove    delete each member this project unpacked (it is in the record) that is still byte-equal to the
#           pack's copy, then the directories that emptied, then the record. A member the project edited,
#           replaced by a link, placed under a link, committed (git tracks it; its case folds when
#           core.ignorecase is true) or already had before the unpack is kept, and so is a record git tracks.
#           Run on a pack with no record, it does nothing and says so.
# -h, --help  this text.
#
# Exit 0: done (for verify, every pack named is whole). Exit 1: a refusal; the message names the file
# and the next step. Exit 2: a usage error.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/exit-trap.sh
. "$SCRIPT_DIR/lib/exit-trap.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

CMD=""; ARG=""; NARG=0
while [ $# -gt 0 ]; do
  case "$1" in
    --all) ARG="--all"; NARG=$(( NARG + 1 )); shift ;;
    -*) kit_refuse 2 unknown-option "Error: unknown option: $1" "Next: run $(basename "$0") --help, then re-run with one of the commands it lists." ;;
    *)  if [ -z "$CMD" ]; then CMD="$1"
        else ARG="$1"; NARG=$(( NARG + 1 )); fi
        shift ;;
  esac
done
[ -n "$CMD" ] || kit_refuse 2 pack-no-command "Error: no command given." "Next: run $(basename "$0") --help; it lists the commands."
case "$CMD" in
  list|verify|unpack|remove) ;;
  *) kit_refuse 2 unknown-command "Error: unknown command: $CMD" "Next: run $(basename "$0") --help; it lists the commands." ;;
esac
[ "$NARG" -le 1 ] || kit_refuse 1 unexpected-argument "Error: $CMD takes at most one argument." "Next: re-run as: $(basename "$0") list | verify [<name>] | unpack <name>|--all | remove <name>."
case "$CMD" in
  unpack|remove) [ -n "$ARG" ] || kit_refuse 2 pack-no-name "Error: $CMD needs a pack name." "Next: $(basename "$0") list names the packs this project holds, then re-run: $(basename "$0") $CMD <name>." ;;
  list) [ -z "$ARG" ] || kit_refuse 1 unexpected-argument "Error: unexpected argument: $ARG" "Next: list takes none; re-run: $(basename "$0") list." ;;
esac
[ "$CMD" != remove ] || [ "$ARG" != "--all" ] || kit_refuse 1 pack-remove-all "Error: remove takes one pack's name, not --all." "Next: name the pack: $(basename "$0") remove <name>; $(basename "$0") list names them."

READER="$SCRIPT_DIR/lib/kitpack.sh"
[ -f "$READER" ] || kit_refuse 1 pack-no-reader "Error: scripts/lib/kitpack.sh is missing." "Next: restore it from the kit you took this project from: git checkout -- scripts/lib/kitpack.sh."
# The directory and the extension are the reader's to name, once.
read -r PACK_DIR PACK_EXT <<< "$( . "$READER" >/dev/null 2>&1; printf '%s %s' "$KIT_PACK_DIR" "$KIT_PACK_EXT" )"
[ -n "$PACK_DIR" ] && [ -n "$PACK_EXT" ] || kit_refuse 1 pack-no-reader "Error: scripts/lib/kitpack.sh does not name the pack directory." "Next: restore it from the kit you took this project from: git checkout -- scripts/lib/kitpack.sh."

PK_TMP="$(mktemp -d "${TMPDIR:-/tmp}/kit-pack.XXXXXX")" || kit_refuse 1 pack-no-scratch \
  "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then re-run."
PK_PART=""
# A signal ends the program through the exit trap, so the record's half-written copy (PK_PART) goes too.
kit_on_exit 'rm -rf "$PK_TMP"; [ -z "$PK_PART" ] || rm -f "$PK_PART"'
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

NEXT_DAMAGED="Next: restore the pack from the kit's zip, or with git checkout -- <the pack file named above>; a pack is never edited by hand."
NEXT_COLLIDE="Next: unpack the packs one at a time, by name, and see which path stops it; packs the kit ships never collide, so if these came with it, report that as kit feedback."
NEXT_WAY="Next: move or delete what the line above names (a symlink, or a directory where a file belongs), then re-run the same command."

# pack_file <name> — the pack's path, refusing a name that is not one this project holds.
pack_file() {
  case "$1" in
    ''|-*|*[!abcdefghijklmnopqrstuvwxyz0-9-]*) kit_refuse 1 pack-name-invalid "Error: '$1' is not a pack name (lowercase letters, digits and '-')." "Next: $(basename "$0") list names the packs this project holds." ;;
  esac
  PK_FILE="$ROOT/$PACK_DIR/$1.$PACK_EXT"; PK_NAME="$1"
  [ -f "$PK_FILE" ] || kit_refuse 1 pack-not-found "Error: no pack named '$1' ($PACK_DIR/$1.$PACK_EXT is not here)." "Next: $(basename "$0") list names the packs this project holds."
}

# count_members <ls output> — HERE and TOTAL: how many of the pack's members are on disk in the project, and how many it has.
count_members() {
  local _m p
  TOTAL=0; HERE=0
  while read -r _m p; do
    [ -n "${p:-}" ] || continue
    TOTAL=$(( TOTAL + 1 ))
    if [ -e "$ROOT/$p" ] || [ -L "$ROOT/$p" ]; then HERE=$(( HERE + 1 )); fi
  done <<< "$1"
}

# pack_names — every pack's name, one a line, in order.
pack_names() {
  local f
  for f in "$ROOT/$PACK_DIR"/*."$PACK_EXT"; do
    [ -f "$f" ] || continue
    f="${f##*/}"; f="${f%."$PACK_EXT"}"
    case "$f" in ''|-*|*[!abcdefghijklmnopqrstuvwxyz0-9-]*) continue ;; esac
    printf '%s\n' "$f"
  done
}

# reader <verb args…> — run the reader; its stdout lands in $PK_OUT, its stderr in $PK_ERR; its status is returned.
reader() {
  PK_OUT="$(KITPACK_EXPECT_NAME="${PK_NAME:-}" sh "$READER" "$@" 2>"$PK_TMP/err" </dev/null)"; local rc=$?
  PK_ERR="$(cat "$PK_TMP/err")"
  return "$rc"   # return-class: relay
}

# reader_refusal <name> <status> — turn a reader failure into the refusal that names the next step.
REFUSAL_TAIL="nothing was written for it."
PK_PARTIAL=""
reader_refusal() {
  [ -z "$PK_PARTIAL" ] || PK_ERR="$PK_ERR"$'\n'"$PK_PARTIAL"
  case "$2" in
    1) case "$PK_ERR" in
         *"symlink or a file is in the way"*|*"already exists"*|*"is a symlink"*|*"is not a directory"*|*"exists and is not"*)
           kit_refuse 1 pack-path-in-the-way "Error: $1 was not unpacked; $REFUSAL_TAIL" "$PK_ERR" "$NEXT_WAY" ;;
         *) kit_refuse 1 pack-damaged "Error: $1 is not usable." "$PK_ERR" "$NEXT_DAMAGED" ;;
       esac ;;
    *) kit_refuse 1 pack-tool-failed "Error: a tool the reader needs failed while reading $1." "$PK_ERR" "Next: check that git works and TMPDIR is writable, then re-run the same command." ;;
  esac
}

# member_paths <name> — the pack's member paths into $PK_TMP/members, or the refusal.
member_paths() {
  local rc=0
  pack_file "$1"
  reader ls "$PK_FILE" || rc=$?
  [ "$rc" -eq 0 ] || reader_refusal "$1" "$rc"
  printf '%s\n' "$PK_OUT" | sed 's/^[0-9]* //' > "$PK_TMP/members"
}

# on_the_way_clean <path> — a symlink or a non-directory among the directories above <path> inside the project.
on_the_way_clean() {
  local rel="$1" cur="$ROOT"
  while :; do
    case "$rel" in */*) ;; *) break ;; esac
    cur="$cur/${rel%%/*}"; rel="${rel#*/}"
    [ ! -L "$cur" ] || return 1   # return-class: predicate
    [ ! -e "$cur" ] || [ -d "$cur" ] || return 1   # return-class: predicate
  done
  return 0
}

# prune_dirs <path> — remove the directories above <path> that are empty, from the innermost out, inside the project.
# A directory that holds only the temporary files a killed reader left beside a member (.kitpack.<pid>.XXXXXX, or .kitpack.XXXXXX from an older kit, which no record
# names and the reader alone makes) is empty for this purpose: they go, and the directory with them.
prune_one() {
  local d="$1" other
  rmdir "$d" 2>/dev/null && return 0   # return-class: predicate
  other="$(find "$d" -mindepth 1 -maxdepth 1 ! -name '.kitpack.??????' ! -name '.kitpack.[0-9]*.??????' 2>/dev/null | sed -n 1p)"
  [ -z "$other" ] || return 1   # return-class: predicate
  find "$d" -mindepth 1 -maxdepth 1 -type f \( -name '.kitpack.??????' -o -name '.kitpack.[0-9]*.??????' \) -exec rm -f {} + 2>/dev/null
  rmdir "$d" 2>/dev/null   # return-class: predicate
}
prune_dirs() {
  local p="$1" d
  d="${p%/*}"
  while [ "$d" != "$p" ] && [ -n "$d" ] && prune_one "$ROOT/$d"; do
    p="$d"; case "$d" in */*) d="${d%/*}" ;; *) break ;; esac
  done
  return 0
}

# paths_collide <names> — refuses when the packs named would write paths that cannot all be written: the same path
# twice, a file where another pack needs a directory, or two paths that differ only by case. One pack is checked
# by the reader; this is the check across packs, made before any is written.
paths_collide() {
  local n bad
  : > "$PK_TMP/all"
  while read -r n; do
    [ -n "$n" ] || continue
    member_paths "$n"
    while IFS= read -r p; do printf '%s\t%s\n' "$p" "$n"; done < "$PK_TMP/members" >> "$PK_TMP/all"
  done <<< "$1"
  bad="$(awk -F'\t' '
    { lp = tolower($1); if (lp in own) { print "  " $1 " (" $2 ") and " path[lp] " (" own[lp] ") are one path, or differ only by case"; next }
      own[lp] = $2; path[lp] = $1 }
    END { for (k in own) { s = k
            while (s ~ /\//) { sub(/\/[^\/]*$/, "", s)
              if (s in own) print "  " path[s] " (" own[s] ") is a file where " path[k] " (" own[k] ") needs a directory" } } }' "$PK_TMP/all" | LC_ALL=C sort | head -5)"
  [ -z "$bad" ] || kit_refuse 1 pack-paths-collide "Error: these packs cannot be unpacked together, so nothing was written for any of them:" "$bad" "$NEXT_COLLIDE"
}

case "$CMD" in
  list)
    names="$(pack_names)"
    if [ -z "$names" ]; then echo "packs: none ($PACK_DIR/ holds no $PACK_EXT file)."
    else
      echo "packs this project holds ($PACK_DIR/):"
      bad=""
      while read -r n; do
        rc=0; pack_file "$n"
        reader ls "$PK_FILE" || rc=$?
        if [ "$rc" -ne 0 ]; then printf '  %-16s NOT USABLE: %s\n' "$n" "$(printf '%s' "$PK_ERR" | head -1)"; bad="$bad $n"; continue; fi
        count_members "$PK_OUT"
        if [ "$HERE" -eq 0 ]; then st="packed"; elif [ "$HERE" -eq "$TOTAL" ]; then st="unpacked"; else st="partly unpacked ($HERE of $TOTAL present)"; fi
        printf '  %-16s %s members  %s\n' "$n" "$TOTAL" "$st"
      done <<< "$names"
      [ -z "$bad" ] || kit_refuse 1 pack-damaged "Error: not usable:$bad" "$NEXT_DAMAGED"
      echo "Unpack one with: $(basename "$0") unpack <name>   (or --all). Take one back out with: $(basename "$0") remove <name>."
    fi ;;
  verify)
    if [ -n "$ARG" ]; then names="$ARG"; pack_file "$ARG"; else names="$(pack_names)"; fi
    if [ -z "$names" ]; then echo "packs: none ($PACK_DIR/ holds no $PACK_EXT file)."
    else
      bad=""; partly=""; unpack_them=""
      while read -r n; do
        rc=0; pack_file "$n"
        reader verify "$PK_FILE" || rc=$?
        if [ "$rc" -ne 0 ]; then printf '%s: NOT WHOLE: %s\n' "$n" "$(printf '%s' "$PK_ERR" | head -1)"; bad="$bad $n"; continue; fi
        said="$PK_OUT"
        rc=0; reader ls "$PK_FILE" || rc=$?
        [ "$rc" -eq 0 ] || reader_refusal "$n" "$rc"
        count_members "$PK_OUT"
        if [ "$HERE" -eq 0 ] || [ "$HERE" -eq "$TOTAL" ]; then printf '%s: %s\n' "$n" "$said"
        else
          printf '%s: PARTLY UNPACKED: %s of %s members are on disk\n' "$n" "$HERE" "$TOTAL"
          partly="$partly $n"; unpack_them="${unpack_them:+$unpack_them && }./scripts/$(basename "$0") unpack $n"
        fi
      done <<< "$names"
      [ -z "$bad" ] || kit_refuse 1 pack-damaged "Error: not whole:$bad" "$NEXT_DAMAGED"
      [ -z "$partly" ] || kit_refuse 1 pack-partly-unpacked "Error: partly unpacked:$partly. Only part of what such a pack carries is on disk, so only part of it runs." \
        "Next: $unpack_them (writes the missing members and keeps the ones on disk); or take the unpacked ones out again: ./scripts/$(basename "$0") remove <name> for what unpack wrote, git rm for members the project committed."
    fi ;;
  unpack)
    if [ "$ARG" = "--all" ]; then names="$(pack_names)"; else pack_file "$ARG"; names="$ARG"; fi
    if [ -z "$names" ]; then echo "packs: none ($PACK_DIR/ holds no $PACK_EXT file), so nothing to unpack."
    else
      REFUSAL_TAIL="nothing was written, for it or any other pack."
      [ "$(printf '%s\n' "$names" | wc -l | tr -d ' ')" -lt 2 ] || paths_collide "$names"
      while read -r n; do
        rc=0; pack_file "$n"
        reader unpack --missing --check "$PK_FILE" "$ROOT" || rc=$?
        [ "$rc" -eq 0 ] || reader_refusal "$n" "$rc"
      done <<< "$names"
      wrote_packs=""
      while read -r n; do
        rc=0; pack_file "$n"
        rec="$ROOT/$PACK_DIR/$n.wrote"
        REFUSAL_TAIL="nothing was written for it.${wrote_packs:+ Already written before it:$wrote_packs.}"
        reader unpack --missing --record "$rec" "$PK_FILE" "$ROOT" || rc=$?
        if [ "$rc" -ne 0 ]; then
          [ ! -s "$rec" ] || PK_PARTIAL="Members it may have written are recorded in $PACK_DIR/$n.wrote; $(basename "$0") remove $n takes back those still byte-equal to the pack.${wrote_packs:+ Already written before it:$wrote_packs.}"
          reader_refusal "$n" "$rc"
        fi
        w=0; k=0; c=0
        while read -r verb p; do
          case "$verb" in wrote) w=$(( w + 1 )) ;; kept) k=$(( k + 1 )) ;; cleared) c=$(( c + 1 )) ;; esac
        done <<< "$PK_OUT"
        wrote_packs="$wrote_packs $n"
        if [ -f "$rec" ]; then
          PK_PART="$ROOT/$PACK_DIR/$n.$$.wrote.part"   # this run's own: another unpack of the pack may be tidying the same record
          LC_ALL=C sort -u "$rec" > "$PK_TMP/record" && cp "$PK_TMP/record" "$PK_PART" && mv "$PK_PART" "$rec" \
            || kit_refuse 1 pack-record-failed "Error: $n was unpacked but its record of what was written could not be tidied ($PACK_DIR/$n.wrote)." "Next: check that $PACK_DIR/ is writable; the record is still usable as it is, and $(basename "$0") remove $n reads it."
          PK_PART=""
        fi
        if [ "$k" -eq 0 ]; then printf '%s: wrote %s member(s).\n' "$n" "$w"
        else printf '%s: wrote %s member(s); %s already on disk, left as they are.\n' "$n" "$w" "$k"; fi
        [ "$c" -eq 0 ] || printf '%s: removed %s temporary file(s) (.kitpack.*) a killed unpack had left.\n' "$n" "$c"
      done <<< "$names"
      echo "Nothing is committed. Next: review what was written, then commit it like any file."
    fi ;;
  remove)
    member_paths "$ARG"
    rec="$ROOT/$PACK_DIR/$ARG.wrote"
    if [ ! -f "$rec" ]; then echo "$ARG: no record of files this project unpacked from it, so nothing to remove."; exit 0; fi
    mkdir "$PK_TMP/copy" || kit_refuse 1 pack-no-scratch "Error: could not make a scratch directory." "Next: check the temp directory (TMPDIR), then re-run."
    rc=0; reader unpack "$PK_FILE" "$PK_TMP/copy" || rc=$?
    [ "$rc" -eq 0 ] || reader_refusal "$ARG" "$rc"
    LC_ALL=C sort -u "$rec" > "$PK_TMP/recorded" || kit_refuse 1 pack-record-failed "Error: could not read the record $PACK_DIR/$ARG.wrote." "Next: check the temp directory (TMPDIR), then re-run."
    git -C "$ROOT" -c core.quotepath=off ls-files > "$PK_TMP/tracked" 2>/dev/null || : > "$PK_TMP/tracked"
    # Where git folds case (core.ignorecase) a tracked path that differs only by case is the same file, as it is to the checks below.
    fold=0; [ "$(git -C "$ROOT" config --get core.ignorecase 2>/dev/null)" = true ] && fold=1
    if [ "$fold" -eq 1 ]; then LC_ALL=C tr 'A-Z' 'a-z' < "$PK_TMP/tracked" > "$PK_TMP/tracked.fold" && mv "$PK_TMP/tracked.fold" "$PK_TMP/tracked"; fi
    removed=0; absent=0; kept=""; nkept=0
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      if ! grep -qxF -- "$p" "$PK_TMP/members"; then kept="$kept
  $p (the record names it and the pack does not hold it)"; nkept=$(( nkept + 1 )); continue; fi
      if ! on_the_way_clean "$p"; then kept="$kept
  $p (a symlink or a file is on the way to it)"; nkept=$(( nkept + 1 )); continue; fi
      if [ -L "$ROOT/$p" ]; then kept="$kept
  $p (a symlink)"; nkept=$(( nkept + 1 )); continue; fi
      if [ ! -e "$ROOT/$p" ]; then absent=$(( absent + 1 )); prune_dirs "$p"; continue; fi
      q="$p"; [ "$fold" -eq 0 ] || q="$(printf '%s' "$p" | LC_ALL=C tr 'A-Z' 'a-z')"
      if grep -qxF -- "$q" "$PK_TMP/tracked"; then kept="$kept
  $p (tracked by git, so the project's)"; nkept=$(( nkept + 1 )); continue; fi
      if [ -f "$ROOT/$p" ] && cmp -s "$ROOT/$p" "$PK_TMP/copy/$p"; then
        rm -f "$ROOT/$p" || kit_refuse 1 pack-remove-failed "Error: could not remove $p." "Next: check that the file and its directory are writable, then re-run: $(basename "$0") remove $ARG."
        removed=$(( removed + 1 ))
        prune_dirs "$p"
      else kept="$kept
  $p (edited since it was unpacked)"; nkept=$(( nkept + 1 )); fi
    done < "$PK_TMP/recorded"
    q="$PACK_DIR/$ARG.wrote"; [ "$fold" -eq 0 ] || q="$(printf '%s' "$q" | LC_ALL=C tr 'A-Z' 'a-z')"
    if grep -qxF -- "$q" "$PK_TMP/tracked"; then rec_tracked=1; else
      rec_tracked=0
      rm -f "$rec" || kit_refuse 1 pack-remove-failed "Error: could not remove the record $PACK_DIR/$ARG.wrote." "Next: delete it by hand, then re-run: $(basename "$0") remove $ARG."
    fi
    if [ "$removed" -eq 0 ] && [ "$nkept" -eq 0 ]; then echo "$ARG: no member is present, so nothing to remove."
    else
      printf '%s: removed %s member(s) byte-equal to the pack'"'"'s copy; kept %s.\n' "$ARG" "$removed" "$nkept"
      [ "$nkept" -eq 0 ] || printf 'KEPT (edited, replaced or tracked by git; they are the project'"'"'s now):%s\n' "$kept"
      [ "$rec_tracked" -eq 0 ] || echo "The record $PACK_DIR/$ARG.wrote is tracked by git, so it stays."
      echo "Nothing is committed. Next: review, then commit the removal."
    fi ;;
esac
exit 0
