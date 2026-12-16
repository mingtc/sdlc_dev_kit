#!/usr/bin/env bash
# KIT-CLASS: KIT — the unpack aid: copies this kit, every dotfile included, into a project folder. See process/EXTRACTION.md.
# KIT-DISPOSITION: DELETE-IF-UNUSED — it has done its work once the kit is in place.
#
# install-kit.sh <target> — copy the kit that holds this script into <target>, and check the copy.
#
# WHY IT EXISTS. A Finder or drag copy, or `cp -R kit/* <target>`, drops every path that starts with a
# dot: all of .claude/ (where /start lives), .gitignore, .gitattributes, .env.example. Nothing the user
# lands on says so until kit-init.sh refuses. This script copies by the manifest instead of by a glob.
#
#   - THE POPULATION is process/KIT-MANIFEST's path column, plus the manifest itself (it excludes itself).
#   - THE SOURCE IS CHECKED FIRST: a row missing beside this script refuses before anything is written.
#   - IT NEVER OVERWRITES: a row whose path exists in <target> refuses the whole run, nothing copied, every
#     such path named. <target> may be absent (it is made), empty, or a repository that holds none of them.
#   - THE COPY IS CHECKED: every row present, each executable row still executable, and each file's sha256
#     against its row where `shasum` or `sha256sum` is on PATH (presence only otherwise, said on one line).
#
# Bash 3.2 and the POSIX tools only; git is not needed. Its refusals are printed here, not through
# scripts/lib/refuse.sh, and leave no progress record: the source is not yet checked when one is raised,
# and no project exists to hold a record.
#
# Exit: 0 installed and checked; 1 refused (nothing written, or a copy that failed its check);
#       2 usage; 3 a step of the copy itself failed.

usage() {
  cat <<'USAGE'
Usage: bash install-kit.sh <target>

  Copies the kit this script sits in into <target>, every dotfile included, and checks the
  copy against process/KIT-MANIFEST. Never overwrites: if <target> already holds any of the
  kit's paths, it refuses and copies nothing. <target> may be absent (it is made), empty, or
  an existing repository.

  Run it from a folder made by unzip:
    unzip -q project-kit-vX.Y.Z.zip -d <scratch>
    bash <scratch>/install-kit.sh <your project>

  -h, --help   print this and exit 0
USAGE
}

# A usage request is answered before any argument is read.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

kit_refuse() { local st="$1"; shift 2; printf '%s\n' "$@" >&2; exit "$st"; }   # exit-class: internal

[ "$#" -eq 1 ] && [ -n "$1" ] || { usage >&2; exit 2; }
case "$1" in -*) usage >&2; exit 2 ;; esac

SRC="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd -P)" \
  || { echo "Error: could not read the folder that holds install-kit.sh." >&2; exit 3; }   # exit-class: internal
MAN_REL="process/KIT-MANIFEST"
MAN="$SRC/$MAN_REL"
TARGET="$1"
REUNZIP="unzip -q project-kit-vX.Y.Z.zip -d <an empty scratch folder>, then run bash <that folder>/install-kit.sh $TARGET"

[ -f "$MAN" ] || kit_refuse 1 install-no-manifest \
  "Error: $MAN_REL is not beside install-kit.sh (in $SRC), so there is no list of the kit's files to copy. Nothing was written." \
  "Next: unzip the kit again and run that copy: $REUNZIP"

# The rows: the manifest's path column, two spaces between columns, comments skipped.
ROWS=()
while IFS= read -r _p; do
  [ -n "$_p" ] && ROWS[${#ROWS[@]}]="$_p"
done <<ROWS_EOF
$(awk -F'  ' '!/^#/ && NF >= 2 { print $2 }' "$MAN")
ROWS_EOF
[ "${#ROWS[@]}" -gt 0 ] || kit_refuse 1 install-empty-manifest \
  "Error: $MAN_REL lists no files. Nothing was written." \
  "Next: unzip the kit again and run that copy: $REUNZIP"

# The sha256 tool, if any; the kit's core does not require one.
SHA=""
if command -v shasum >/dev/null 2>&1; then SHA="shasum -a 256"
elif command -v sha256sum >/dev/null 2>&1; then SHA="sha256sum"
fi

# _check <dir> — prints one line per row that is absent from <dir>, or whose sha256 differs from its row.
_check() {
  local dir="$1" p
  for p in "${ROWS[@]}"; do [ -f "$dir/$p" ] || printf 'missing  %s\n' "$p"; done
  [ -n "$SHA" ] || return 0
  # One sha256 run over every row; a missing file prints nothing here (it is named above).
  ( cd "$dir" && $SHA -- "${ROWS[@]}" 2>/dev/null ) | awk -v man="$MAN" '
    BEGIN { while ((getline l < man) > 0) if (l !~ /^#/ && split(l, f, "  ") >= 2) want[f[2]] = f[1] }
    { h = $1; p = substr($0, length(h) + 3); if ((p in want) && want[p] != h) print "differs  " p }'
}

# _list <lines> — the first ten, and a count of the rest.
_list() {
  printf '%s\n' "$1" | sed -n '1,10s/^/    /p'
  local n; n="$(printf '%s\n' "$1" | grep -c .)"
  [ "$n" -le 10 ] || printf '    … and %s more\n' "$(( n - 10 ))"
}

# ── 1. THE SOURCE: every row beside this script, as the manifest says.
BAD="$(_check "$SRC")"
[ -z "$BAD" ] || kit_refuse 1 install-source-incomplete \
  "Error: the kit beside install-kit.sh (in $SRC) does not match $MAN_REL; nothing was written:" \
  "$(_list "$BAD")" \
  "  A copy made by Finder, a drag, or cp of a glob drops every path that starts with a dot (.claude/, .gitignore …)." \
  "Next: unzip the kit again with unzip and run that copy: $REUNZIP"

# ── 2. THE TARGET: absent, a folder, and holding none of the kit's paths.
if [ -e "$TARGET" ] && [ ! -d "$TARGET" ]; then
  kit_refuse 1 install-target-not-a-folder \
    "Error: $TARGET exists and is not a folder. Nothing was written." \
    "Next: name a folder: an absent one is made, an existing one must hold none of the kit's paths."
fi
if [ -d "$TARGET" ] && [ "$(cd "$TARGET" && pwd -P)" = "$SRC" ]; then
  kit_refuse 1 install-target-is-source \
    "Error: $TARGET is the folder install-kit.sh runs from: the kit is already there. Nothing was written." \
    "Next: open that folder in your harness and run /start, or name another folder to copy the kit into."
fi
TAKEN=""
if [ -d "$TARGET" ]; then
  for _p in "${ROWS[@]}" "$MAN_REL"; do
    if [ -e "$TARGET/$_p" ] || [ -L "$TARGET/$_p" ]; then TAKEN="$TAKEN$_p"$'\n'; fi
  done
fi
if [ -n "$TAKEN" ]; then
  GI=""
  printf '%s' "$TAKEN" | grep -qx '.gitignore' \
    && GI="  .gitignore is among them: keep yours, and add the kit's lines to it by hand (kit-init.sh refuses a kit path your ignore rules hide)."
  kit_refuse 1 install-target-holds-kit-paths \
    "Error: $TARGET already holds $(printf '%s' "$TAKEN" | grep -c .) of the kit's paths, and install-kit.sh never overwrites; nothing was written:" \
    "$(_list "$TAKEN")" \
    ${GI:+"$GI"} \
    "Next: either install into an empty folder (bash $SRC/install-kit.sh <new folder>) and merge the paths above into your project by hand," \
    "      or move the paths above out of $TARGET, run this again, and merge them back."
fi

# ── 3. THE COPY: each row, then the manifest, with its mode.
mkdir -p "$TARGET" || { echo "Error: could not make $TARGET." >&2; exit 3; }   # exit-class: internal
TARGET="$(cd "$TARGET" && pwd -P)" || { echo "Error: could not enter $TARGET." >&2; exit 3; }   # exit-class: internal
for _p in "${ROWS[@]}" "$MAN_REL"; do
  case "$_p" in */*) mkdir -p "$TARGET/${_p%/*}" ;; esac \
    && cp -p "$SRC/$_p" "$TARGET/$_p" \
    || { echo "Error: could not copy $_p into $TARGET; the files copied before it are left there." >&2; exit 3; }   # exit-class: internal
done

# ── 4. THE CHECK: every row present and as the manifest says; every executable row still executable.
BAD="$(_check "$TARGET")"
for _p in "${ROWS[@]}"; do
  if [ -x "$SRC/$_p" ] && [ ! -x "$TARGET/$_p" ]; then BAD="${BAD:+$BAD$'\n'}not executable  $_p"; fi
done
[ -z "$BAD" ] || kit_refuse 1 install-copy-differs \
  "Error: the copy in $TARGET does not match $MAN_REL:" \
  "$(_list "$BAD")" \
  "Next: delete the kit's paths from $TARGET (they are the rows of $MAN_REL), then unzip the kit again and run that copy: $REUNZIP"

echo "Installed ${#ROWS[@]} files and $MAN_REL into $TARGET."
if [ -n "$SHA" ]; then
  echo "Checked: every row of $MAN_REL is there, executable where it was, and matches its sha256."
else
  echo "Checked: every row of $MAN_REL is there and executable where it was; its sha256 was not compared (no shasum or sha256sum on PATH)."
fi
echo "Next: cd $TARGET, open it in Claude Code (or your agent) and run /start; without a harness, read AGENTS.md."
