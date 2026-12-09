#!/usr/bin/env bash
# KIT-CLASS: MIXED — kit FRAME (scripts/lib/config-lib.sh, which this file sources); PROJECT VALUES (the declarations below). See process/EXTRACTION.md.
# KIT-DISPOSITION: FILL — yours: kit-upgrade.sh never replaces it and the kit ships it unchanged. What each knob means: scripts/lib/config-lib.sh.
# Sourced by the other scripts, never run: run directly it prints nothing and exits 0, whatever the option.
ISSUE_PREFIX="${ISSUE_PREFIX:-KIT}"
PRD_PREFIX="${PRD_PREFIX:-PRD}"
PROJECT_NAME="${PROJECT_NAME:-<project name>}"
QA_COMPLETE_THRESHOLD="${QA_COMPLETE_THRESHOLD:-10}"
CODE_GLOBS=(
)
TEST_GLOBS=(
)
POST_MERGE_PREP=''

_kit_cfg_dir="${BASH_SOURCE[0]%/*}"; [ "$_kit_cfg_dir" != "${BASH_SOURCE[0]}" ] || _kit_cfg_dir=.
. "$_kit_cfg_dir/lib/config-lib.sh" || { echo "config.sh: scripts/lib/config-lib.sh is missing or broken — restore it from the kit (kit-upgrade.sh)." >&2; return 1 2>/dev/null || exit 1; }   # exit-class: internal
