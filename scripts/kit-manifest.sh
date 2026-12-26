#!/usr/bin/env bash
# KIT-CLASS: KIT — writes process/KIT-MANIFEST in a clone of the kit, from the commit that was cloned. See process/EXTRACTION.md.
# A release zip carries process/KIT-MANIFEST and a clone of the kit does not. kit-upgrade.sh (as the
# source of an upgrade), kit-init.sh's uncommitted-kit check and the self-test
# all read it, and it records which files the kit shipped. This writes it with the same function the
# release build uses (scripts/lib/kit-manifest.sh), so a clone and a zip record the same rows.
#
# It reads the COMMITTED tree (HEAD), never the working tree, and refuses while a tracked file differs
# from that commit: a manifest written over a local edit would record the edit as shipped, and a later
# upgrade would take the file for the kit's own and overwrite it. A root .github/ and the root licence files are
# left out: they are the clone's own page, not files of the kit, whose licences are in process/licences/;
# the command it prints for a clone adopted in place takes those licence files off the root.
#
# Usage: ./scripts/kit-manifest.sh
#
# Run it once, at the root of an unmodified clone, before you copy the clone's files or run kit-init.sh
# in it. It writes process/KIT-MANIFEST and does not commit it: adopt the clone in place and kit-init.sh
# needs it committed (the command is printed). It refuses where the
# manifest already exists (a release zip and an adopted project carry the one they came from), outside
# a git clone, in a tree that has started (the probe kit-init.sh refuses on: a project upgrades from a
# release zip, and a manifest written over its files would list its own as the kit's), and with any
# option but --help. Exit status: 0 written; 1 a refusal; 2 a usage error.

set -uo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# shellcheck source=lib/kit-manifest.sh
. "$SCRIPT_DIR/lib/kit-manifest.sh"
# shellcheck source=lib/hat-file.sh
. "$SCRIPT_DIR/lib/hat-file.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
case "${1:-}" in
  "") ;;
  -*) kit_refuse 2 unknown-option "Error: unknown option: $1" "Next: run $(basename "$0") --help; it takes no option but --help." ;;
  *)  kit_refuse 1 unexpected-argument "Error: unexpected argument: $1" "Next: run $(basename "$0") with no arguments, from the clone's root." ;;
esac

OUT="$ROOT/$KIT_MANIFEST_REL"
if [ -e "$OUT" ]; then
  kit_refuse 1 manifest-present \
    "Error: $KIT_MANIFEST_REL already exists, so there is nothing to write." \
    "       A release zip and an adopted project carry the manifest of the release they came from; writing it again would record every local edit as shipped." \
    "Next: nothing to do: a manifest is never rewritten in place. A clone that needs one is cloned afresh; a project upgrades through the release zip: unzip -q project-kit-v<X.Y.Z>.zip -d <scratch>, then run <scratch>/scripts/kit-upgrade.sh --into $ROOT"
fi

top="$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null)" || top=""
is_clone=1
{ [ -n "$top" ] && [ "$(cd "$top" && pwd -P)" = "$ROOT" ] && git -C "$ROOT" cat-file -e "HEAD:process/KIT-VERSION" 2>/dev/null; } || is_clone=0
if [ "$is_clone" -eq 0 ]; then
  kit_refuse 1 not-a-kit-clone \
    "Error: $ROOT is not the root of a git clone of the kit with a commit that holds process/KIT-VERSION." \
    "Next: clone the kit's repository and run ./scripts/kit-manifest.sh at its root; from an unzipped release it is not needed, the zip already carries process/KIT-MANIFEST."
fi

# A TREE THAT HAS STARTED IS A PROJECT, NOT A CLONE: its commits hold the project's own files, and the
# manifest would list them as the kit's. The probe is the one kit-init.sh refuses on; where it cannot run
# this refuses too, because it never said "not started".
lived=""; bad=""
stamp="$(sed -n "s/^STAMP_MARK='\(.*\)'/\1/p" "$SCRIPT_DIR/kit-init.sh" 2>/dev/null | head -1)"
[ -n "$stamp" ] || bad="scripts/kit-init.sh"
{ . "$SCRIPT_DIR/lib/lived-probe.sh" 2>/dev/null && command -v kit_lived_signals >/dev/null 2>&1; } || bad="${bad:+$bad }scripts/lib/lived-probe.sh"
{ . "$SCRIPT_DIR/lib/status-folders.sh" 2>/dev/null && [ -n "${KIT_STATUS_FOLDERS:-}" ]; } || bad="${bad:+$bad }scripts/lib/status-folders.sh"
if [ -z "$bad" ]; then
  IFS='|' read -r -a folders <<< "$KIT_STATUS_FOLDERS"
  lived="$(kit_lived_signals "$ROOT" "$stamp" "${folders[@]}")" || bad="scripts/lib/lived-probe.sh"
fi
[ -z "$bad" ] || kit_refuse 1 lived-probe-unavailable \
  "Error: could not tell whether this tree has started: $bad is missing or unreadable." \
  "Next: restore it, then run ./scripts/kit-manifest.sh again: git checkout -- $bad; or, from the kit's release zip, unzip -q project-kit-v<X.Y.Z>.zip -d <scratch> and copy each file from <scratch> to the same path here."
[ -z "$lived" ] || kit_refuse 1 tree-has-started \
  "Error: this tree has already started, so a manifest written now would list the project's own files as the kit's:" \
  "$(printf '%s\n' "$lived" | sed -n '1,4p' | sed 's/^/         /')" \
  "Next: this script is for an unmodified clone of the kit, not a project. To upgrade this project, open the release zip: unzip -q project-kit-v<X.Y.Z>.zip -d <scratch>, and run <scratch>/scripts/kit-upgrade.sh --into $ROOT"

dirty="$(git -C "$ROOT" -c core.quotepath=false diff --name-only HEAD -- 2>/dev/null)"
if [ -n "$dirty" ]; then
  ndirty="$(printf '%s\n' "$dirty" | wc -l | tr -d ' ')"
  kit_refuse 1 tracked-files-differ \
    "Error: $ndirty tracked file(s) differ from the commit this clone is at, so a manifest written now would record the edits as shipped:" \
    "$(printf '%s\n' "$dirty" | sed -n '1,10p' | sed 's/^/         /')" \
    "Next: put them back (git checkout -- <path>), or stash them, then run ./scripts/kit-manifest.sh again; an edited kit is adopted with kit-init.sh after this, not before."
fi

tmp="$(mktemp -d 2>/dev/null)" || tmp=""
[ -n "$tmp" ] && [ -d "$tmp" ] || kit_refuse 1 no-scratch-dir \
  "Error: could not make a scratch directory to read the committed tree into." \
  "Next: make TMPDIR writable (or free space there), then run ./scripts/kit-manifest.sh again."
trap 'rm -rf "$tmp"' EXIT

# THE COMMITTED TREE, BLOB BY BLOB: git's raw bytes, with none of a checkout's line-ending conversion.
nfiles=0; at_root=""
while IFS= read -r -d '' ent; do
  meta="${ent%%$'\t'*}"; path="${ent#*$'\t'}"
  case "${meta%% *}" in 100644|100755) ;; *) continue ;; esac
  case "$path" in   # the kit ships none of these; the public mirror has them for its forge
    .github/*) continue ;;
    LICENSE|LICENSE-CONTENT|LICENSE-THIRD-PARTY)   # the kit's own only where it is the copy in process/licences/
      [ "${meta##* }" != "$(git -C "$ROOT" rev-parse -q --verify "HEAD:process/licences/$path" 2>/dev/null)" ] || at_root="$at_root $path"
      continue ;;
  esac
  mkdir -p "$tmp/$(dirname "$path")" && git -C "$ROOT" cat-file blob "${meta##* }" > "$tmp/$path" \
    || kit_refuse 1 read-commit-failed \
         "Error: could not read $path from the commit." \
         "Next: run git -C $ROOT fsck, fix what it names or clone again, then run ./scripts/kit-manifest.sh again."
  nfiles=$((nfiles + 1))
done < <(git -C "$ROOT" ls-tree -r -z HEAD)
[ "$nfiles" -gt 0 ] || kit_refuse 1 empty-commit \
  "Error: the commit this clone is at holds no files." \
  "Next: check out the kit's release commit (git checkout <tag>), then run ./scripts/kit-manifest.sh again."

err="$(kit_manifest_write "$tmp" 2>&1)" || kit_refuse 1 manifest-write-failed \
  "Error: the manifest could not be written from the commit:" \
  "$err" \
  "Next: fix what the message names, commit it, and run ./scripts/kit-manifest.sh again; if the clone is not an intact kit, clone again."
cp "$tmp/$KIT_MANIFEST_REL" "$OUT" || kit_refuse 1 manifest-copy-failed \
  "Error: could not write $OUT." \
  "Next: check that process/ is writable in the clone, then run ./scripts/kit-manifest.sh again."

echo "kit-manifest: wrote $KIT_MANIFEST_REL — $(grep -vc '^#' "$OUT" | tr -d ' ') file(s), read from commit $(git -C "$ROOT" rev-parse --short HEAD)."
[ -z "$at_root" ] || at_root="git rm -q$at_root && "
echo "Next: it goes with the files you copy from this clone; to adopt this clone in place, commit it first (kit-init.sh needs every kit file committed; the hat this one commit declares: process/MANUAL.md, § Role-attribution commit prefixes${at_root:+; the root licence files are the kit's, not your project's, and stay in process/licences/}): ${at_root}git add -f $KIT_MANIFEST_REL && $KIT_HAT_ENV=PM git commit -m '[PM] Add the kit manifest'"
