#!/usr/bin/env bash
# KIT-CLASS: KIT — PRD creation from the kit templates. See process/EXTRACTION.md.
# Create a new PRD file in requirements/ from the PRD template, with
# pre-filled id and created_at frontmatter (no updated_at: nothing would ever touch it; the file's history has the date).
#
# Usage:   ./scripts/new-prd.sh <slug>
# Example: ./scripts/new-prd.sh feature-resource

set -euo pipefail
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ── THE PREFIX HAS ONE AUTHORITY: scripts/config.sh — as new-issue.sh states; change one, change all.
# This script's seam is PRD_PREFIX. The refusal sits below the usage arm.
CONFIG="$ROOT/scripts/config.sh"

TEMPLATE="$ROOT/.claude/templates/PRD.template.md"
DEST_DIR="$ROOT/requirements"

usage() {
  echo "Usage: $(basename "$0") <slug>"
  echo "Example: $(basename "$0") feature-resource"
  echo "  -h, --help    this text (exit 0)."
}

# A leading '-' is never a name, and usage comes before the seam: as new-issue.sh states
# (issue-creation.md § 3).
for _a in "$@"; do
  case "$_a" in
    -h|--help) ( . "$CONFIG" ) >/dev/null 2>&1 && . "$CONFIG" || true; usage; exit 0 ;;
  esac
done
case "${1:-}" in
  -*) echo "Error: '$1' is not a <slug> — a leading '-' is never a name." >&2
      usage >&2
      exit 2 ;;   # exit-class: usage
esac

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$ROOT/scripts/lib/refuse.sh"

kit_config_loads "$CONFIG"
if [ ! -f "$CONFIG" ] || ! . "$CONFIG"; then
  kit_refuse 1 config-seam-missing \
    "Error: scripts/config.sh is missing." \
    "       Looked for: $CONFIG" \
    "       It is the ONE authority for ISSUE_PREFIX / PRD_PREFIX / PROJECT_NAME" \
    "       (process/contracts/config-seam.md). This script REFUSES to guess a" \
    "       prefix: a guessed prefix mints ids under a name nobody chose." \
    "Next: restore it (git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/config.sh) -- scripts/config.sh) — the way back on a tree that HAD it." \
    "       ON A FRESH REPO, initialize the kit instead (it refuses one that has already lived; the operator's act: file it through ./scripts/ask.sh and carry on):" \
    "         ./scripts/kit-init.sh --prefix <P> --trunk <trunk>"
fi
CARDLIB="$ROOT/scripts/lib/card-head.sh"
if [ ! -f "$CARDLIB" ] || ! . "$CARDLIB"; then
  kit_refuse 1 card-head-lib-missing \
    "Error: scripts/lib/card-head.sh is missing — it strips the" \
    "       template's KIT-CLASS marker and writes the live-card head in its place." \
    "       (This check sees ABSENCE only — an unsourceable file aborts before this message.)" \
    "Next: restore it (git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/card-head.sh) -- scripts/lib/card-head.sh), then re-run."
fi
# shellcheck source=lib/exit-trap.sh
. "$ROOT/scripts/lib/exit-trap.sh"
if [ -z "${PRD_PREFIX:-}" ]; then
  kit_refuse 1 prefix-empty \
    "Error: scripts/config.sh was sourced but PRD_PREFIX is empty — set it there." \
    "Next: set PRD_PREFIX in scripts/config.sh to your project's prefix (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
fi

if [ -z "${1:-}" ]; then
  usage >&2; exit 1
fi

if [ $# -gt 1 ]; then
  case "$2" in
    -*) echo "Error: unknown option: $2" >&2; usage >&2; exit 2 ;;
    *)  echo "Unknown arg: $2" >&2; usage >&2; exit 1 ;;
  esac
fi

if [ ! -f "$TEMPLATE" ]; then
  kit_refuse 1 template-missing \
    "Error: template not found at $TEMPLATE" \
    "Next: restore ${TEMPLATE#"$ROOT"/} (the kit ships it; git checkout \$(git log -1 --format=%h --diff-filter=AM -- ${TEMPLATE#"$ROOT"/}) -- ${TEMPLATE#"$ROOT"/}), then re-run."
fi

if [ ! -d "$DEST_DIR" ]; then
  kit_refuse 1 board-folder-missing \
    "Error: requirements/ not found at $DEST_DIR" \
    "Next: write an empty requirements/.gitkeep (the kit ships requirements/ holding CORPUS.md; this project has none), then re-run."
fi

SLUG="$1"
# The slug's shape is issue-creation.md § 5, implemented once by validate_slug in scripts/config.sh.
validate_slug "$SLUG" || exit 2   # exit-class: usage

# PRD ids are derived here rather than passed in: PRDs are few and authored by one role
# (process/contracts/id-minting.md § "Spaces and streams"). The number is the highest in this checkout AND on the trunk (as last fetched, never fetched:
# next-id.sh reads the trunk the same way for cards), plus one, so a checkout behind the trunk does not reissue a number the trunk holds.
_prd_names="$(find "$DEST_DIR" -maxdepth 1 -name "${PRD_PREFIX}-*.md" -type f 2>/dev/null || true)"
_prd_ref=""; _prd_rc=0
_prd_ref="$(kit_trunk_ref "$ROOT")" || _prd_rc=$?
if [ "$_prd_rc" -eq 0 ] && [ -n "$_prd_ref" ]; then
  _prd_names="$_prd_names
$(git -C "$ROOT" -c core.quotePath=off ls-tree --name-only "refs/remotes/$_prd_ref" -- requirements/ 2>/dev/null || true)"
fi
LAST_NUM=$(printf '%s\n' "$_prd_names" \
  | sed -nE "s@.*/${PRD_PREFIX}-0*([0-9]+)(-.*)?\\.md\$@\\1@p" \
  | sort -n | tail -1)
NEXT_NUM=$(( ${LAST_NUM:-0} + 1 ))
ID=$(printf "${PRD_PREFIX}-%03d" "$NEXT_NUM")

DEST="$DEST_DIR/${ID}-${SLUG}.md"
TODAY=$(date +%Y-%m-%d)

if [ -e "$DEST" ]; then
  kit_refuse 1 prd-exists \
    "Error: $DEST already exists." \
    "Next: another PRD already holds this id and slug — open it instead, or re-run with a different <slug>."
fi

# Built aside and moved in last, as new-issue.sh does: a failed step leaves no PRD to spend the id.
WORK="$(kit_card_work "$DEST_DIR")"
kit_on_exit 'rm -f "$WORK" "$WORK.bak" "$WORK.rehead" "$WORK.stamp" "$WORK.fill"'

cp "$TEMPLATE" "$WORK"

# Keyed on the frontmatter KEY, not the template's placeholder value, so a template edit cannot
# make the substitution a silent no-op.
sed -i.bak \
  -e "s|^id: .*|id: ${ID}|" \
  -e "s|^created_at: YYYY-MM-DD|created_at: ${TODAY}|" \
  "$WORK"
rm -f "${WORK}.bak"

# Replace the template's KIT-CLASS block with the live-card head (lib/card-head.sh).
kit_rehead_card "$WORK" || exit 1   # exit-class: internal
kit_stamp_card "$WORK" "$ID" "$TODAY" || exit 1   # exit-class: internal
# What an add-on contributes (process/fragments.d/PRD/), and removal of every slot line the template
# keeps for it: a project with nothing enabled has no trace of them (process/contracts/issue-creation.md § 3).
kit_card_fragments "$WORK" PRD "$ROOT/process/fragments.d" || exit 1   # exit-class: internal

kit_publish_card "$WORK" "$DEST" || exit 1   # exit-class: internal

echo "Created: $DEST"
echo ""
echo "Next steps:"
echo "  1. Fill in title, Context, Goals, Non-Goals."
echo "  2. Add features (F1, F2, ...) and stories (F1-S1, F1-S2, ...)."
echo "  3. See .claude/roles/pm.md for the full PM workflow."
exit 0
