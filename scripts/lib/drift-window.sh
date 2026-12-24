#!/usr/bin/env bash
# KIT-CLASS: KIT — the drift window and the drift-acknowledgement record. See process/EXTRACTION.md.
#
# The history arms of scripts/check-board.sh ([e], [h]) and scripts/drift-ack.sh read the same
# window and the same record, so both come from here, once.
#
# THE WINDOW. Every commit after the rule's epoch (the commit that ADDED scripts/githooks/commit-msg),
# else the last <scan-n> commits; a shallow clone derives no epoch. kit_drift_window sets:
#   KIT_DW_EPOCH     the epoch commit, or empty
#   KIT_DW_SHALLOW   `yes` on a shallow clone
#   KIT_DW_INSCOPE   with an epoch: the epoch's descendants up to the rev, one sha per line
#   KIT_DW_LOG_ARGS  the `git log` arguments that walk the window (an array)
#   KIT_DW_PRE       commits at or before the epoch, which are not read
#
# THE RECORD, progress/drift-acknowledged.tsv: a header row, then one row per acknowledged commit,
# tab-separated `sha role date reason`. scripts/drift-ack.sh is the only writer; each of its commits
# appends exactly one row, to that file alone, under the subject `[<Role>] drift-ack: <12 hex>`.

KIT_DRIFT_ACK_PATH="progress/drift-acknowledged.tsv"
KIT_DRIFT_ACK_HEADER="$(printf 'sha\trole\tdate\treason')"

# kit_drift_window <repo> <rev> <scan-n>
kit_drift_window() {
  local repo="$1" rev="$2" n="$3"
  KIT_DW_EPOCH=""; KIT_DW_SHALLOW=""; KIT_DW_INSCOPE=""; KIT_DW_PRE=0
  if [ "$(git -C "$repo" rev-parse --is-shallow-repository 2>/dev/null || echo false)" = "true" ]; then
    KIT_DW_SHALLOW="yes"
  elif git -C "$repo" rev-parse --verify --quiet "$rev" >/dev/null 2>&1; then
    KIT_DW_EPOCH="$( { git -C "$repo" log --diff-filter=A --format=%H "$rev" \
                       -- scripts/githooks/commit-msg 2>/dev/null || true; } | tail -1 )"
  fi
  KIT_DW_LOG_ARGS=(-n "$n" "$rev")
  if [ -n "$KIT_DW_EPOCH" ]; then
    KIT_DW_INSCOPE="$(git -C "$repo" rev-list --ancestry-path "$KIT_DW_EPOCH..$rev" 2>/dev/null || true)"
    KIT_DW_LOG_ARGS=("$KIT_DW_EPOCH..$rev")
    KIT_DW_PRE="$(git -C "$repo" rev-list --count "$KIT_DW_EPOCH" 2>/dev/null || echo 0)"
  fi
  return 0
}

# kit_drift_window_shas <repo> <rev> — the commits the arms judge: the epoch's descendants, or the
# last commits of the window when there is no epoch. Run kit_drift_window first.
kit_drift_window_shas() {
  if [ -n "$KIT_DW_EPOCH" ]; then
    printf '%s\n' "$KIT_DW_INSCOPE"
  else
    git -C "$1" rev-list "${KIT_DW_LOG_ARGS[@]}" 2>/dev/null || true
  fi
}

# kit_drift_ack_candidates <repo> <rev> — the shas an acknowledgement may name: the window's commits
# and, for a merge in it, its second parent (the squashed subject [e] reports under).
kit_drift_ack_candidates() {
  local shas
  shas="$(kit_drift_window_shas "$1" "$2")"
  [ -n "$shas" ] || return 0
  printf '%s\n' "$shas"
  git -C "$1" rev-list --parents --no-walk --stdin <<< "$shas" 2>/dev/null | awk 'NF >= 3 { print $3 }'
}

# kit_drift_ack_read <repo> <rev> — the acknowledged rows at <rev>, header left out.
kit_drift_ack_read() {
  git -C "$1" show "$2:$KIT_DRIFT_ACK_PATH" 2>/dev/null | awk -F'\t' 'NR > 1 && NF >= 4 && $1 != "" { print }' || true
}

# kit_drift_ack_find <rows> <sha>… — prints the first row whose sha is one of the arguments.
kit_drift_ack_find() {
  local rows="$1" c row; shift
  [ -n "$rows" ] || return 0
  for c in "$@"; do
    [ -n "$c" ] || continue
    row="$(awk -F'\t' -v s="$c" '$1 == s { print; exit }' <<< "$rows")"
    if [ -n "$row" ]; then printf '%s\n' "$row"; return 0; fi
  done
  return 0
}

# kit_drift_ack_line <arm> <row> — the one line every reader prints for an acknowledged commit; the
# release gate relays the lines that carry `drift-acknowledged:`.
kit_drift_ack_line() {
  local arm="$1" sha role date reason
  IFS=$'\t' read -r sha role date reason <<< "$2"
  printf '    drift-acknowledged: %s [%s] by %s on %s — %s\n' "${sha:0:9}" "$arm" "$role" "$date" "$reason"
}
