#!/usr/bin/env bash
# KIT-CLASS: KIT — next free issue id; prefix from config.sh. See process/EXTRACTION.md.
# Suggest the next issue id (e.g. <PREFIX>-034) — READ-ONLY, no side effects.
#
# Computes max(existing) + 1 across the live board (progress/** filenames) AND ARCHIVE.md, so
# numbering does not reset after a milestone close — in this checkout AND on <remote>/<trunk>, so
# a branch cut before a trunk mint does not repeat it. The ref is read as last fetched, never
# fetched, and named on stderr.
#
# A SUGGESTION, not authority: the creation scripts are stateless and take --id; the agent
# sanity-checks this and passes its choice. If no number can be determined it says so on
# stderr and exits non-zero.
#
# THE EMPTY-BOARD REFUSAL IS THE CONTRACT (process/contracts/id-minting.md): where no id has
# ever been issued, where numbering starts is a decision, not an inference.
#
# Usage:   ./scripts/next-id.sh
# Example: ID=$(./scripts/next-id.sh) && ./scripts/new-issue.sh my-slug --id "$ID"

set -uo pipefail
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
# shellcheck source=lib/refuse.sh
. "$ROOT/scripts/lib/refuse.sh"

# ── THE PREFIX HAS ONE AUTHORITY: scripts/config.sh — as new-issue.sh states; change one, change all.
# Arguments are read first (issue-creation.md § 3): a usage request always succeeds, in any
# position, and must never print a mintable id; an unknown option exits 2, a surplus argument 1.
for _a in "$@"; do
  case "$_a" in
    -h|--help)
      echo "usage: next-id.sh"
      echo ""
      echo "  Prints the next free issue id — max(board, ARCHIVE.md) + 1, over this checkout"
      echo "  and <remote>/<trunk> as last fetched. READ-ONLY, and"
      echo "  a SUGGESTION rather than an allocation: the creation scripts take --id."
      echo "  Takes no options."
      echo "  Exit status: 0 prints the id; 1 no id can be determined, or a surplus argument; 2 an unknown option."
      exit 0 ;;
  esac
done
case "${1:-}" in
  "") ;;
  -*) echo "Error: unknown option: $1 (next-id.sh takes none)" >&2; exit 2 ;;   # exit-class: usage
  *) echo "Unknown arg: $1 (next-id.sh takes none)" >&2; exit 1 ;;   # exit-class: usage — status 1 for a surplus positional, as the creators' `Unknown arg`
esac

CONFIG="$ROOT/scripts/config.sh"
kit_config_loads "$CONFIG"
if [ ! -f "$CONFIG" ] || ! . "$CONFIG"; then
  kit_refuse 1 config-seam-missing \
    "Error: scripts/config.sh is missing." \
    "       Looked for: $CONFIG" \
    "       It is the ONE authority for ISSUE_PREFIX / PRD_PREFIX / PROJECT_NAME" \
    "       (process/contracts/config-seam.md). This script REFUSES to guess a" \
    "       prefix: a guessed prefix mints ids under a name nobody chose, and the" \
    "       board only finds out at the first move." \
    "Next: restore it (git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/config.sh) -- scripts/config.sh) — the way back on a tree that HAD it." \
    "       ON A FRESH REPO, initialize the kit instead (it refuses one that has already lived; the operator's act: file it through ./scripts/ask.sh and carry on):" \
    "         ./scripts/kit-init.sh --prefix <P> --trunk <trunk>"
fi
if [ -z "${ISSUE_PREFIX:-}" ]; then
  kit_refuse 1 prefix-empty \
    "Error: scripts/config.sh was sourced but ISSUE_PREFIX is empty — set it there." \
    "Next: set ISSUE_PREFIX in scripts/config.sh to your project's prefix (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
fi

# THE TRUNK (kit_trunk_ref, scripts/config.sh). No ref (day one, local-only): this checkout.
rc=0; TRUNK_REF="$(kit_trunk_ref "$ROOT")" || rc=$?
case "$rc" in
  0) echo "next-id: read this checkout and $TRUNK_REF @ $(git -C "$ROOT" rev-parse --short "refs/remotes/$TRUNK_REF") (not fetched)" >&2 ;;  # card-read-exempt: the trunk, not a card branch
  3) echo "next-id: read this checkout only — no $TRUNK_REF ref" >&2; TRUNK_REF="" ;;
  # kit_trunk_ref's own refusal (not inside a git repository, an unenterable git directory) has
  # already named the cause and the next step on stderr; a second error would say it twice.
  *) exit 1 ;;   # exit-class: internal
esac

# Highest number seen across live filenames + archived entries.
# - progress/** : the FILENAME only — a checkout under a directory named like an id is not an id.
# - ARCHIVE.md  : entries are "- <PREFIX>-NNN ..."; any in-text reference is to an
#   existing (<= max) issue, so scanning the whole file never over-counts.
max="$(
  {
    find "$ROOT/progress" -type f -name "${ISSUE_PREFIX}-*.md" 2>/dev/null | sed 's|.*/||'
    [ -f "$ROOT/ARCHIVE.md" ] && cat "$ROOT/ARCHIVE.md"
    if [ -n "$TRUNK_REF" ]; then
      git -C "$ROOT" ls-tree -r --name-only "refs/remotes/$TRUNK_REF" -- progress
      git -C "$ROOT" show "refs/remotes/$TRUNK_REF:ARCHIVE.md"
    fi
  } 2>/dev/null \
    | grep -oE "${ISSUE_PREFIX}-[0-9]+" \
    | sed -E "s/^${ISSUE_PREFIX}-0*//" \
    | sort -n | tail -1
)"

if [ -z "$max" ]; then
  kit_refuse 1 no-existing-id \
    "next-id: no existing ${ISSUE_PREFIX}-NNN found in progress/ or ARCHIVE.md." \
    "Next: pick a starting id with context (likely ${ISSUE_PREFIX}-001; kit-init's scratch card spent ${ISSUE_PREFIX}-000, so do not reuse it) and pass --id."
fi

printf "${ISSUE_PREFIX}-%03d\n" "$(( max + 1 ))"
