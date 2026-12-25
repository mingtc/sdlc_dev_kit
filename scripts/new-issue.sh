#!/usr/bin/env bash
# KIT-CLASS: KIT — issue creation from the kit templates. See process/EXTRACTION.md.
# Create a new feature/spike/chore issue file in progress/todo/ from the
# ISSUE template, with pre-filled id, created_at, branch, and optionally
# prd and stories frontmatter.
#
# Usage:   ./scripts/new-issue.sh <slug> --id <PREFIX>-NNN [--prd PRD-NNN|n/a] [--stories ID1,ID2,...]
#          ./scripts/new-issue.sh <slug> --id <PREFIX>-NNN --changes-prd PRD-NNN
#   --prd n/a is the lite path: no PRD, stories: [] unless --stories is given, and prd_reason: is yours to fill.
#   With --prd PRD-NNN the card's `prd_at:` is filled with the commit that last edited that PRD (git's history; blank when the PRD has no commit).
#   --changes-prd PRD-NNN mints a PRD-CHANGE ticket: it carries `changes_prd: PRD-NNN` and no stories, and adds its id to that PRD's
#   `pending_changes:` list in the same run, so commit the PRD with the card (the Next steps name both paths).
#   Without --stories the card says stories: [] and names no story anywhere; fill them in when the PRD's stories are known.
# Example: ID=$(./scripts/next-id.sh) && ./scripts/new-issue.sh reader-config-flag \
#            --id "$ID" --prd PRD-001 --stories PRD-001-F1-S1,PRD-001-F1-S2
#
# The id is REQUIRED and passed in — this script is stateless (it does not guess
# the next number). Get it from ./scripts/next-id.sh, sanity-check it, pass --id.

set -euo pipefail
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ── A USAGE REQUEST IS ANSWERED BEFORE THE SEAM IS SOURCED (issue-creation.md § 3: it always
# succeeds), in any position, before any argument is interpreted; the seam still refuses every
# operation. The arm reads the seam itself, for the usage text alone, and only where a subshell could: bash 3.2 ends the
# script inside a `.` that fails.
# This is the creators' canonical statement; the others point here.
CONFIG="$ROOT/scripts/config.sh"

usage() {
  # Runs before the seam may be sourced, so it DEGRADES (issue-creation.md § 3): an unread
  # prefix prints the seam's location, never the kit's default, and never aborts under `set -u`.
  local ip="${ISSUE_PREFIX:-}" pp="${PRD_PREFIX:-}"
  [ -n "$ip" ] || ip='<ISSUE_PREFIX from scripts/config.sh>'
  [ -n "$pp" ] || pp='<PRD_PREFIX from scripts/config.sh>'
  echo "Usage: $(basename "$0") <slug> --id ${ip}-NNN [--prd ${pp}-NNN|n/a] [--stories ID1,ID2,...]"
  echo "       $(basename "$0") <slug> --id ${ip}-NNN --changes-prd ${pp}-NNN"
  echo "  --prd n/a is the lite path: no PRD, stories: [] unless --stories is given, and prd_reason: is yours to fill."
  echo "  --changes-prd mints a ticket that changes that PRD, and lists its id in the PRD's pending_changes: (commit the PRD with the card)."
  echo "  --id is required; get it from ./scripts/next-id.sh and sanity-check it."
  echo "  -h, --help    this text (exit 0)."
}

# A LEADING '-' IS NEVER A NAME (issue-creation.md § 3): --help anywhere exits 0; a dash-leading
# <slug> or an unknown option refuses with 2. Decided ahead of the seam so the status is 2 on a
# tree without one. It needs no option list: the leading token here is always a <slug>.
for _a in "$@"; do
  case "$_a" in
    -h|--help) ( . "$CONFIG" ) >/dev/null 2>&1 && . "$CONFIG" || true; usage; exit 0 ;;
  esac
done
case "${1:-}" in
  -*) echo "Error: '$1' is not a <slug> — a leading '-' is never a name." >&2
      ( . "$CONFIG" ) >/dev/null 2>&1 && . "$CONFIG" || true   # the seam, for the usage text alone: one usage() prints one form
      usage >&2
      exit 2 ;;   # exit-class: usage
esac

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$ROOT/scripts/lib/refuse.sh"

# ── THE PREFIX HAS ONE AUTHORITY: scripts/config.sh. No fallback literal anywhere: a guessed
# prefix mints ids under a name nobody chose, so the seam's absence is a refusal that names it.
# Every carrier of this block is found by its `if` line; change one, change all.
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
if [ -z "${ISSUE_PREFIX:-}" ]; then
  kit_refuse 1 prefix-empty \
    "Error: scripts/config.sh was sourced but ISSUE_PREFIX is empty — set it there." \
    "Next: set ISSUE_PREFIX in scripts/config.sh to your project's prefix (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
fi

TEMPLATE="$ROOT/.claude/templates/ISSUE.template.md"
DEST_DIR="$ROOT/progress/todo"

if [ -z "${1:-}" ]; then
  usage >&2; exit 1
fi

if [ ! -f "$TEMPLATE" ]; then
  kit_refuse 1 template-missing \
    "Error: template not found at $TEMPLATE" \
    "Next: restore ${TEMPLATE#"$ROOT"/} (the kit ships it; git checkout \$(git log -1 --format=%h --diff-filter=AM -- ${TEMPLATE#"$ROOT"/}) -- ${TEMPLATE#"$ROOT"/}), then re-run."
fi
if [ ! -d "$DEST_DIR" ]; then
  kit_refuse 1 board-folder-missing \
    "Error: progress/todo/ not found at $DEST_DIR" \
    "Next: write an empty progress/todo/.gitkeep (kit-init writes one per column), then re-run."
fi

SLUG="$1"; shift
ID=""; PRD=""; STORIES=""; CHANGES_PRD=""

# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

while [ $# -gt 0 ]; do
  case "$1" in
    --id) need_val "$@"; ID="$2"; shift 2 ;;
    --prd) need_val "$@"; PRD="$2"; shift 2 ;;
    --stories) need_val "$@"; STORIES="$2"; shift 2 ;;
    --changes-prd) need_val "$@"; CHANGES_PRD="$2"; shift 2 ;;
    -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) echo "Unknown arg: $1" >&2; usage >&2; exit 1 ;;
  esac
done

# Stateless: the caller passes --id (see ./scripts/next-id.sh). The slug's shape is
# issue-creation.md § 5, implemented once by validate_slug in scripts/config.sh.
validate_slug "$SLUG" || exit 2   # exit-class: usage
validate_issue_id "$ID" "$ROOT" || exit 2   # exit-class: usage
validate_card_links "$PRD" "$STORIES" "" || exit 2   # exit-class: usage
# A PRD-change ticket changes a PRD and is checked against none: it takes no --prd or --stories, and its PRD must exist.
CHANGES_FILE=""
if [ -n "$CHANGES_PRD" ]; then
  if [ -n "$PRD" ] || [ -n "$STORIES" ]; then
    echo "Error: --changes-prd takes neither --prd nor --stories: the ticket edits the PRD, it is not checked against one." >&2
    exit 2   # exit-class: usage
  fi
  validate_card_links "$CHANGES_PRD" "" "" || exit 2   # exit-class: usage
  [ "$CHANGES_PRD" != "n/a" ] || { echo "Error: --changes-prd names a PRD (${PRD_PREFIX}-NNN), not n/a." >&2; exit 2; }   # exit-class: usage
  CHANGES_FILE="$(kit_prd_file "$ROOT" "$CHANGES_PRD")"
  if [ -z "$CHANGES_FILE" ]; then
    kit_refuse 1 changes-prd-missing \
      "Error: --changes-prd $CHANGES_PRD names a PRD with no file under requirements/." \
      "Next: check the id (ls requirements/), or write the PRD first (./scripts/new-prd.sh), then re-run. Nothing was written."
  fi
  PRD="n/a"   # the lite path's card, then given its change fields below
fi

DEST="$DEST_DIR/${ID}-${SLUG}.md"
TODAY=$(date +%Y-%m-%d)
BRANCH="feature/${ID}-${SLUG}"

# BUILD IT ASIDE, PUBLISH IT WHOLE: a refusal must change nothing, so the card reaches the
# board only after every substitution has succeeded.
WORK="$(kit_card_work "$DEST_DIR")"
kit_on_exit 'rm -f "$WORK" "$WORK.bak" "$WORK.rehead" "$WORK.stamp" "$WORK.fill" "$WORK.chg" "$WORK.prd"'

# Every value goes through sed_repl (scripts/config.sh): `|`, `\` and `&` are not literal in
# `s|…|REPL|`.

cp "$TEMPLATE" "$WORK"

# KEY ON THE FRONTMATTER KEY and replace only its value token: a prefix-bearing pattern
# silently no-ops under any prefix but the template's own.
sed -i.bak \
  -e "s|^id: [^ ]*|id: $(sed_repl "$ID")|" \
  -e "s|^created_at: YYYY-MM-DD|created_at: $(sed_repl "$TODAY")|" \
  -e "s|^branch: [^ ]*|branch: $(sed_repl "$BRANCH")|" \
  "$WORK"

if [ -n "$PRD" ]; then
  sed -i.bak -e "s|^prd: .*|prd: $(sed_repl "$PRD")|" "$WORK"
fi

if [ -n "$STORIES" ]; then
  STORIES_YAML="[$(echo "$STORIES" | sed 's/,/, /g')]"
  sed -i.bak -e "s|^stories: .*|stories: $(sed_repl "$STORIES_YAML")|" "$WORK"
fi

rm -f "${WORK}.bak"
# Replace the template's KIT-CLASS block with the live-card head (lib/card-head.sh).
kit_rehead_card "$WORK" || exit 1   # exit-class: internal
# What the mint knows goes into the body too: the H1's id, the seed entry's date, the PRD, the
# stories and the plan's id (lib/card-head.sh). An absent flag leaves its blank for the author,
# except --stories, which leaves `stories: []`.
kit_stamp_card "$WORK" "$ID" "$TODAY" || exit 1   # exit-class: internal
# --prd n/a is the lite path: the card names no PRD and no stories, and the PRD fills below skip.
if [ "$PRD" = "n/a" ]; then
  kit_prd_free_card "$WORK" "$STORIES" || exit 1   # exit-class: internal
  PRD=""
fi
# The PRD version the card is checked against, written by the mint so nobody types a hash.
[ -z "$PRD" ] || kit_set_prd_at "$WORK" "$(kit_prd_pin "$ROOT" "$PRD")"
# A PRD-change ticket: its own fields, and the PRD's list written aside, to be moved over the PRD once the card is published.
PRD_NEW=""
if [ -n "$CHANGES_PRD" ]; then
  kit_change_ticket_card "$WORK" "$CHANGES_PRD" "$(basename "$CHANGES_FILE")" || exit 1   # exit-class: internal
  PRD_NEW="$WORK.prd"
  _rc=0; kit_prd_pending_add "$CHANGES_FILE" "$ID" "$PRD_NEW" || _rc=$?
  if [ "$_rc" -eq 4 ]; then
    kit_refuse 1 pending-changes-no-frontmatter \
      "Error: ${CHANGES_FILE#"$ROOT"/} has no front matter (no '---' pair), so there is nowhere to list the ticket; it was not minted." \
      "Next: give the PRD its front matter (./scripts/new-prd.sh shows the shape), then re-run."
  elif [ "$_rc" -ne 0 ]; then
    kit_refuse 1 pending-changes-shape \
      "Error: ${CHANGES_FILE#"$ROOT"/} has a pending_changes: key that is not a flow list ([A, B]); the ticket was not minted." \
      "Next: write it as a flow list (pending_changes: [A, B]), then re-run."
  fi
fi
# No --stories: the card names none (`stories: []`), not the template's example id.
kit_drop_story_blank "$WORK" "$STORIES" || exit 1   # exit-class: internal
PRD_FILE=""
if [ -n "$PRD" ]; then
  for f in "$ROOT/requirements/$PRD"-*.md; do
    [ -f "$f" ] && [ -z "$PRD_FILE" ] && PRD_FILE="$(basename "$f")"
  done
fi
STORY_IDS=""
[ -z "$STORIES" ] || STORY_IDS="$(printf '%s' "$STORIES" | sed 's/,/, /g')"
kit_fill_card "$WORK" "PRD-NNN-<slug>.md" "$PRD_FILE" "PRD-NNN" "$PRD" "<story ids>" "$STORY_IDS" \
  "dev/plans/YYYY-MM-DD-<PREFIX>-NNN-" "dev/plans/YYYY-MM-DD-$ID-" \
  "dev/plans/YYYY-MM-DD-${ISSUE_PREFIX}-NNN-" "dev/plans/YYYY-MM-DD-$ID-" || exit 1   # exit-class: internal
# What an add-on contributes (process/fragments.d/ISSUE/): process/contracts/issue-creation.md § 3.
kit_card_fragments "$WORK" ISSUE "$ROOT/process/fragments.d" || exit 1   # exit-class: internal

kit_publish_card "$WORK" "$DEST" || exit 1   # exit-class: internal
if [ -n "$PRD_NEW" ]; then
  cat "$PRD_NEW" > "$CHANGES_FILE" || exit 1   # exit-class: internal
fi

echo "Created: $DEST"
echo "Branch:  ${BRANCH}"
echo ""
echo "Next steps:"
echo "  1. Fill in title, Problem, AC (copy from the PRD stories), Out of scope, Dependencies."
echo "  2. Confirm Definition of Ready (.claude/roles/pm.md)."
# A change ticket also edited its PRD (pending_changes:), so the commit the line names carries both paths.
print_push_before_move "$DEST" PM ${PRD_NEW:+"$CHANGES_FILE"}
if [ -n "$PRD_NEW" ]; then
  echo ""
  echo "  The PRD is edited too (this ticket is listed in its pending_changes:): the command above commits both paths."
  echo "  If the PRD's status is completed, set it back to approved while this change is filed (process/MANUAL.md § A PRD stays current)."
fi
exit 0
