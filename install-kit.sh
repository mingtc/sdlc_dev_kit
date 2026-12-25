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
#   - IT NEVER OVERWRITES: a path already in <target> with the kit's bytes is in place and is skipped (so a
#     folder a lossy copy left, or a run cut short, is completed); one that differs, a link, or a folder where a
#     file belongs refuses the whole run, nothing copied, every such path named. <target> may be absent (it
#     is made), empty, or a repository.
#   - THE SCRIPTS MUST BE EXECUTABLE: a `scripts/*.sh` or `scripts/githooks/*` row that is not refuses, in the source
#     before anything is written (an unpack that drops the bits is a lossy one) and in the copy, whatever the source says.
#   - EACH FILE IS COPIED TO A TEMPORARY NAME BESIDE IT, THEN MOVED INTO PLACE, so a run cut short leaves no partial file.
#   - THE COPY IS CHECKED: every row present, each executable row still executable, and each file's sha256
#     against its row where `shasum` or `sha256sum` is on PATH (presence only otherwise, said on one line).
#     A row the tool does not hash is a failed check, never a pass.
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
  copy against process/KIT-MANIFEST. Never overwrites: a file already there with the kit's
  bytes is skipped, and any other file in the way refuses the run, nothing copied. <target>
  may be absent (it is made), empty, or an existing repository.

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

# _q <path>: one shell word, for a command this prints: bare, or in single quotes where a character of it needs them.
_q() { case "$1" in ''|*[!A-Za-z0-9_./+:@%,=-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;; *) printf '%s' "$1" ;; esac; }

# An exported CDPATH makes cd print the folder it lands in, so a captured path comes back twice over, and
# takes a relative cd to a folder of that name somewhere else.
unset CDPATH

SRC="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd -P)" \
  || { echo "Error: could not read the folder that holds install-kit.sh." >&2; exit 3; }   # exit-class: internal
MAN_REL="process/KIT-MANIFEST"
MAN="$SRC/$MAN_REL"
TARGET="$1"
REUNZIP="unzip -q project-kit-vX.Y.Z.zip -d <an empty scratch folder>, then run bash <that folder>/install-kit.sh $(_q "$TARGET")"

# A copy that lost scripts/ has no library to ask: the manifest check below names that.
# shellcheck source=scripts/lib/platform.sh
if [ -f "$SRC/scripts/lib/platform.sh" ]; then . "$SRC/scripts/lib/platform.sh"; kit_platform_check; fi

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

# _check <dir> — prints one line per row that is absent from <dir> (missing), whose sha256 differs from its
# row (differs), or that the sha256 tool did not hash (unhashed: the check did not happen, so it is not a pass).
_check() {
  local dir="$1" p present=()
  for p in "${ROWS[@]}"; do
    if [ -f "$dir/$p" ]; then present[${#present[@]}]="$p"; else printf 'missing  %s\n' "$p"; fi
  done
  [ -n "$SHA" ] && [ "${#present[@]}" -gt 0 ] || return 0
  # One sha256 run over every present row.
  ( cd "$dir" && $SHA -- "${present[@]}" 2>/dev/null ) \
    | KIT_INSTALL_PRESENT="$(printf '%s\n' "${present[@]}")" awk -v man="$MAN" '
    BEGIN { while ((getline l < man) > 0) if (l !~ /^#/ && split(l, f, "  ") >= 2) want[f[2]] = f[1]
            n = split(ENVIRON["KIT_INSTALL_PRESENT"], r, "\n") }
    { h = $1; p = substr($0, length(h) + 3); seen[p] = 1; if ((p in want) && want[p] != h) print "differs  " p }
    END { for (i = 1; i <= n; i++) if (r[i] != "" && !(r[i] in seen)) print "unhashed  " r[i] }'
}

# _needs_x <row> — true for a row that must be executable whatever its source says: a script or a git hook.
_needs_x() { case "$1" in scripts/githooks/*) return 0 ;; scripts/*/*) return 1 ;; scripts/*.sh) return 0 ;; esac; return 1; }

# _list <lines> — the first ten, and a count of the rest.
_list() {
  printf '%s\n' "$1" | sed '/^$/d' | sed -n '1,10s/^/    /p'
  local n; n="$(printf '%s\n' "$1" | grep -c .)"
  [ "$n" -le 10 ] || printf '    … and %s more\n' "$(( n - 10 ))"
}

# ── 1. THE SOURCE: every row beside this script, as the manifest says, hashed by a tool that works.
BAD="$(_check "$SRC")"
for _p in "${ROWS[@]}"; do
  if _needs_x "$_p" && [ -f "$SRC/$_p" ] && [ ! -x "$SRC/$_p" ]; then BAD="${BAD:+$BAD$'\n'}not executable  $_p"; fi
done
if printf '%s\n' "$BAD" | grep -q '^unhashed '; then
  kit_refuse 1 install-sha-tool-failed \
    "Error: '$SHA' ran but did not hash $(printf '%s\n' "$BAD" | grep -c '^unhashed ') of the kit's files beside install-kit.sh, so no copy could be checked; nothing was written." \
    "Next: repair that tool, or run with a PATH that holds neither shasum nor sha256sum (the check then reads presence only and says so)."
fi
[ -z "$BAD" ] || kit_refuse 1 install-source-incomplete \
  "Error: the kit beside install-kit.sh (in $SRC) does not match $MAN_REL; nothing was written:" \
  "$(_list "$BAD")" \
  "  A copy made by Finder, a drag, or cp of a glob drops every path that starts with a dot (.claude/, .gitignore …); some unpacks drop the executable bits." \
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
    "Next: open that folder in your agent and have it read AGENTS.md, or name another folder to copy the kit into."
fi
# Each row is absent (TODO, copied), in place (the kit's bytes already there, skipped), or in the way (TAKEN):
# a file that differs, a link, a folder where a file belongs, or a file where one of its folders belongs.
TAKEN=""; TODO=(); INPLACE=0
for _p in "${ROWS[@]}" "$MAN_REL"; do
  _t="$TARGET/$_p"
  if [ -L "$_t" ] || { [ -e "$_t" ] && ! { [ -f "$_t" ] && cmp -s "$SRC/$_p" "$_t"; }; }; then TAKEN="$TAKEN$_p"$'\n'; continue; fi
  if [ -e "$_t" ]; then INPLACE=$(( INPLACE + 1 )); continue; fi
  _a="$_p"; _bad=""
  while case "$_a" in */*) true ;; *) false ;; esac; do
    _a="${_a%/*}"
    if [ -L "$TARGET/$_a" ] || { [ -e "$TARGET/$_a" ] && [ ! -d "$TARGET/$_a" ]; }; then _bad=1; break; fi
  done
  if [ -n "$_bad" ]; then TAKEN="$TAKEN$_p"$'\n'; else TODO[${#TODO[@]}]="$_p"; fi
done
if [ -n "$TAKEN" ]; then
  GI=""
  printf '%s' "$TAKEN" | grep -qx '.gitignore' \
    && GI="  .gitignore is among them: keep yours, and add the kit's lines to it by hand (kit-init.sh refuses a kit path your ignore rules hide)."
  kit_refuse 1 install-target-holds-kit-paths \
    "Error: $TARGET already holds $(printf '%s' "$TAKEN" | grep -c .) of the kit's paths with other content (a file with the kit's bytes is skipped), and install-kit.sh never overwrites; nothing was written:" \
    "$(_list "$TAKEN")" \
    ${GI:+"$GI"} \
    "Next: either install into an empty folder (bash $(_q "$SRC/install-kit.sh") <new folder>) and merge the paths above into your project by hand," \
    "      or move the paths above out of $TARGET, run this again, and merge them back."
fi

# ── 3. THE COPY: each row, then the manifest, with its mode.
mkdir -p "$TARGET" || { echo "Error: could not make $TARGET." >&2; exit 3; }   # exit-class: internal
TARGET="$(cd "$TARGET" && pwd -P)" || { echo "Error: could not enter $TARGET." >&2; exit 3; }   # exit-class: internal
for _p in ${TODO[@]+"${TODO[@]}"}; do
  case "$_p" in */*) mkdir -p "$TARGET/${_p%/*}" ;; esac \
    && cp -p "$SRC/$_p" "$TARGET/$_p.kit-install-part" && mv -f "$TARGET/$_p.kit-install-part" "$TARGET/$_p" \
    || { rm -f "$TARGET/$_p.kit-install-part"; echo "Error: could not copy $_p into $TARGET; the files copied before it are left there, and a run again skips them." >&2; exit 3; }   # exit-class: internal
done

# ── 4. THE CHECK: every row present and as the manifest says; every executable row still executable.
BAD="$(_check "$TARGET")"
for _p in "${ROWS[@]}"; do
  if { [ -x "$SRC/$_p" ] || _needs_x "$_p"; } && [ ! -x "$TARGET/$_p" ]; then BAD="${BAD:+$BAD$'\n'}not executable  $_p"; fi
done
[ -z "$BAD" ] || kit_refuse 1 install-copy-differs \
  "Error: the copy in $TARGET does not match $MAN_REL:" \
  "$(_list "$BAD")" \
  "Next: delete the kit's paths from $TARGET (they are the rows of $MAN_REL), then unzip the kit again and run that copy: $REUNZIP"

echo "Installed ${#TODO[@]} files into $TARGET ($INPLACE already in place)."
if [ -n "$SHA" ]; then
  echo "Checked: every row of $MAN_REL is there, executable where it was, and matches its sha256."
else
  echo "Checked: every row of $MAN_REL is there and executable where it was; its sha256 was not compared (no shasum or sha256sum on PATH)."
fi
echo "Next: cd $(_q "$TARGET")"
echo "Then open that folder in your agent and say: Read AGENTS.md and set this project up. (In Claude Code, /start does the same.)"
