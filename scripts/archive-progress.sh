#!/usr/bin/env bash
# KIT-CLASS: KIT — progress.md rotation into progress/history/. See process/EXTRACTION.md.
# Rotate older entries out of progress.md into progress/history/<name>.md.
#
# Most sessions read progress.md at their start. Without rotation it grows unboundedly. This script
# slices off pre-cutoff entries into dated chunks under progress/history/.
#
# Milestones are user-discretionary: you pick a name + a date
# whenever the file feels heavy. Nothing here detects "milestone close".
#
# Usage — TWO KNIVES, exactly one per run:
#   ./scripts/archive-progress.sh --milestone <name> --keep-last <N>              # dry run
#   ./scripts/archive-progress.sh --milestone <name> --before <YYYY-MM-DD>        # dry run
#   …add --apply to rewrite the files, and --tag to git-tag first for revert safety.
#   --dry-run spells the default preview; with --apply it is refused.
#
# --repo-root <path>  relocates EVERY path this script reads and writes — progress.md,
#                     progress/history/<name>.md, progress/history/INDEX.md — and the tree
#                     that --tag tags. Default: the parent of this script's own directory.
#                     A supported option, not a test seam: it defeats no safety gate.
#
# WHICH KNIFE. The signal that a rotation is due is a BYTE threshold on § Log, reported by
# check-board.sh — and bytes can cross it more than once in a day.
#   --keep-last <N>        cuts at an ENTRY boundary: keep the newest N, rotate
#                          the rest. Use this when the trigger is a SIZE. It can
#                          be run again the same day and cuts further each time.
#   --before <YYYY-MM-DD>  cuts on a DAY boundary. Right for a milestone close,
#                          and unable to express a same-day second rotation: it
#                          reports nothing matched while the file is still over.
#
# The rotated entries are removed from progress.md and written to
# progress/history/<name>.md with a small YAML header (archived_at, cutoff,
# source). The retained entries plus the preamble stay in progress.md.
#
# EVERY CHUNK GETS AN INDEX ROW in progress/history/INDEX.md — chunk, the span of
# dates it covers, entry count, rotation date, and the cut used; it is what makes a
# chunk findable. A missing index is created only when no chunk exists yet (an empty
# index is then true); where chunks already exist this refuses.
#
# "Nothing matched" is NOT "nothing is due": if the cut you gave rotates nothing
# while § Log is still over the board's threshold, this says so on stderr and
# exits 3, because a clean exit 0 there reads as an all-clear that stops you
# looking. So a re-run after a clean rotation exits 0 only if § Log is under it.
#
# § Log ends at the next "## " heading that is not a "## YYYY-MM-DD" entry; that section and
# everything after it stay in progress.md, where they were.
#
# Entry-boundary forms recognized inside "## Log", the documented one first:
#   * a "### YYYY-MM-DD ..." session heading — THE FORM THE KIT DOCUMENTS. Carries
#     its whole section, undated sub-bullets included, but only when it is a
#     boundary in its own right: nested inside a "## " section it inherits that
#     section's bucket instead.
#   * a "## YYYY-MM-DD ..." session heading — accepted so a log that already uses it
#     is not stranded, but NOT documented and NOT to be migrated toward: it carries every line up to the next
#     "## " heading, so the other two forms are not boundaries beneath it and its sessions rotate as one.
#   * a bare/bulleted "YYYY-MM-DD ..." or "- YYYY-MM-DD ..." line — the oldest,
#     flattest form. A boundary only when not under a "## " section; under a "### " session
#     it belongs to the session when its date is no later than the session's own, and ends
#     the session (a newer flat entry, judged by its own date) when it is later. Any "### "
#     heading, dated or not, also ends the session.
#
# Manual review before commit: this script does NOT `git add`.
# Review with `git status` / `git diff` and stage + commit yourself.

set -euo pipefail
unset CDPATH

# Defaults
DRY_RUN=true; SAW_APPLY=false; SAW_DRY=false
DO_TAG=false
MILESTONE=""
BEFORE=""
KEEP_LAST=""
REPO_ROOT=""

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/exit-trap.sh
. "$SCRIPT_DIR/lib/exit-trap.sh"
# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted
# (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}


while [ $# -gt 0 ]; do
  case "$1" in
    --milestone) need_val "$@"; MILESTONE="$2"; shift 2 ;;
    --before)    need_val "$@"; BEFORE="$2"; shift 2 ;;
    --keep-last) need_val "$@"; KEEP_LAST="$2"; shift 2 ;;
    --apply)     DRY_RUN=false; SAW_APPLY=true; shift ;;
    # Accepted though it is the default: a tool that can preview accepts the word for it.
    --dry-run)   DRY_RUN=true; SAW_DRY=true; shift ;;
    --tag)       DO_TAG=true; shift ;;
    --repo-root) need_val "$@"; REPO_ROOT="$2"; shift 2 ;;
    # An unrecognised option exits 2; a surplus positional exits 1 (issue-creation.md § 3).
    -*) echo "Error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) echo "Unknown arg: $1" >&2; usage >&2; exit 1 ;;
  esac
done
# THE SAME REFUSAL AS archive.sh: two sibling sweeps must not disagree about this pair.
if [ "$SAW_APPLY" = true ] && [ "$SAW_DRY" = true ]; then
  kit_refuse 2 apply-and-dry-run-contradict \
    "Error: --apply and --dry-run are contradictory — refusing rather than guessing which you meant." \
    "       --apply rewrites progress.md and the chunk index; --dry-run previews and changes nothing." \
    "       NOTHING WAS CHANGED." \
    "Next: run one of them. The bare form (no flag) is the preview."
fi

[ -n "$MILESTONE" ] || kit_refuse 2 milestone-required \
  "Error: --milestone <name> is required." \
  "Next: re-run with  --milestone <name>  (the chunk's name under progress/history/)."

# THE MILESTONE NAMES A FILE UNDER progress/history/: a path separator would write the chunk somewhere else.
case "$MILESTONE" in
  */*|*\\*|.|..)
    kit_refuse 1 milestone-not-a-name \
      "Error: --milestone '$MILESTONE' must be a plain name — no '/' or backslash, and not '.' or '..' — because it becomes progress/history/<name>.md. Nothing was written." \
      "Next: re-run with a name such as  --milestone 2026-q1." ;;
esac

# EXACTLY ONE KNIFE PER RUN. Both is a caller who has named two different cuts
# and cannot be given both; neither leaves nothing to cut by.
if [ -n "$BEFORE" ] && [ -n "$KEEP_LAST" ]; then
  kit_refuse 1 two-cuts \
    "Error: --before and --keep-last are two different cuts." \
    "Next: re-run passing exactly one of them."
fi
if [ -z "$BEFORE" ] && [ -z "$KEEP_LAST" ]; then
  kit_refuse 1 no-cut \
    "Error: no cut given." \
    "Next: pass exactly one of:" \
    "  --keep-last <N>          keep the newest N entries, rotate everything older" \
    "  --before <YYYY-MM-DD>    rotate entries dated before that day" \
    "" \
    "PREFER --keep-last WHEN THE TRIGGER IS A SIZE. The board's log-size threshold is" \
    "measured in BYTES and can be crossed more than once in a day; a date can only cut" \
    "on a day boundary, so a second rotation on the same day has no expressible cut and" \
    "reports 'nothing to archive' while the file is still over. --keep-last cuts at an" \
    "ENTRY boundary, so it can be run again the same day and cuts further each time."
fi

if [ -n "$BEFORE" ]; then
  # A real calendar date: the shape, then the month and the day within that month (leap years
  # included). An impossible date is a typo that would otherwise cut at nothing, silently.
  _bd_ok=0
  if echo "$BEFORE" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
    _bd_y=$((10#${BEFORE%%-*})); _bd_rest="${BEFORE#*-}"; _bd_m=$((10#${_bd_rest%%-*})); _bd_d=$((10#${_bd_rest#*-}))
    case "$_bd_m" in
      1|3|5|7|8|10|12) _bd_max=31 ;;
      4|6|9|11)        _bd_max=30 ;;
      2) if [ $((_bd_y % 400)) -eq 0 ] || { [ $((_bd_y % 4)) -eq 0 ] && [ $((_bd_y % 100)) -ne 0 ]; }; then _bd_max=29; else _bd_max=28; fi ;;
      *) _bd_max=0 ;;
    esac
    [ "$_bd_d" -ge 1 ] && [ "$_bd_d" -le "$_bd_max" ] && _bd_ok=1
  fi
  if [ "$_bd_ok" -ne 1 ]; then
    kit_refuse 1 before-malformed \
      "Error: --before must be a calendar date, YYYY-MM-DD (got: $BEFORE)" \
      "Next: re-run with  --before <YYYY-MM-DD>  naming a day that exists."
  fi
fi

if [ -n "$KEEP_LAST" ]; then
  if ! echo "$KEEP_LAST" | grep -qE '^[0-9]+$'; then
    kit_refuse 1 keep-last-malformed \
      "Error: --keep-last must be a non-negative integer (got: $KEEP_LAST)" \
      "Next: re-run with  --keep-last <N>  where N is a whole number."
  fi
fi

# Resolve repo root
if [ -z "$REPO_ROOT" ]; then
  REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
else   # absolute, so a printed command that names a file works from any folder; one that is not there keeps its name for the refusal below
  REPO_ROOT="$(cd "$REPO_ROOT" 2>/dev/null && pwd || printf '%s' "$REPO_ROOT")"
fi

PROGRESS="$REPO_ROOT/progress.md"
HISTORY_DIR="$REPO_ROOT/progress/history"
CHUNK="$HISTORY_DIR/$MILESTONE.md"

INDEX="$HISTORY_DIR/INDEX.md"

[ -f "$PROGRESS" ]    || kit_refuse 1 progress-md-missing \
  "Error: $PROGRESS does not exist." \
  "Next: run it from a project that has progress.md at its root, or name the tree with --repo-root <path>."
[ -d "$HISTORY_DIR" ] || kit_refuse 1 history-dir-missing \
  "Error: $HISTORY_DIR does not exist." \
  "Next: create it (mkdir -p progress/history && touch progress/history/.gitkeep) or name the tree with --repo-root <path>, then re-run."
# § Log's heading is declared once, in lib/lived-probe.sh. Loaded here, before any write.
# shellcheck source=lib/lived-probe.sh
{ [ -f "$SCRIPT_DIR/lib/lived-probe.sh" ] && . "$SCRIPT_DIR/lib/lived-probe.sh" && [ -n "${KIT_LOG_HEADING_ERE:-}" ]; } \
  || kit_refuse 1 lived-probe-missing \
       "Error: scripts/lib/lived-probe.sh is missing or declares no KIT_LOG_HEADING_ERE — it declares the '## Log' heading this script splits on. Nothing was written." \
       "Next: restore scripts/lib/lived-probe.sh (git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/lived-probe.sh) -- scripts/lib/lived-probe.sh), then re-run."
# EVERYTHING --apply WRITES MUST BE WRITABLE, asked before the first write (the tag, the chunk, the index): a run
# that fails on the last one leaves a chunk the re-run then refuses as existing.
if [ "$DRY_RUN" != "true" ]; then
  for _wt in "$PROGRESS" "$HISTORY_DIR" "$INDEX"; do
    [ -e "$_wt" ] || continue
    [ -w "$_wt" ] || kit_refuse 1 archive-target-unwritable \
      "Error: ${_wt#"$REPO_ROOT"/} is not writable by this user, and --apply rewrites it. Nothing was written." \
      "Next: make it writable (chmod u+w $(kit_sq "$_wt")), then re-run."
  done
fi
# A MISSING INDEX (archive-sweep.md § 3: a new empty index reads as "nothing was ever
# archived"). Chunks present -> REFUSE: the rows carry spans only the adopter can supply.
# No chunks -> CREATE, loudly: the empty index is then true, and an unconditional refusal
# would fire on the first rotation after an upgrade.
if [ ! -f "$INDEX" ]; then
  EXISTING_CHUNKS="$(find "$HISTORY_DIR" -maxdepth 1 -type f -name '*.md' ! -name 'INDEX.md' 2>/dev/null | sort)"
  if [ -n "$EXISTING_CHUNKS" ]; then
    kit_refuse 1 rotation-index-missing \
      "Error: ${INDEX#"$REPO_ROOT"/} is missing, and this directory already holds rotated chunks:" \
      "$(printf '%s\n' "$EXISTING_CHUNKS" | sed "s|^$HISTORY_DIR/|    |")" \
      "  An index created now would show ZERO rows, which reads as 'nothing was ever" \
      "  archived' — false, and the chunks above are the proof. This tool will not write" \
      "  that claim for you (archive-sweep.md § 3)." \
      "Next: backfill it by hand: create the file with the header row" \
      "    | Chunk | Covers | Entries | Rotated | Cut |" \
      "    |---|---|---|---|---|" \
      "  and one row per chunk above — the date spans are inside each chunk. Then re-run."
  fi
  # No chunks: an empty index is the truth. Create it and SAY SO — but not during a dry run,
  # whose summary says nothing was changed. The refusal above stays in both modes.
  if [ "$DRY_RUN" = "true" ]; then
    echo "Note: ${INDEX#"$REPO_ROOT"/} is absent. --apply would create it with only a header" >&2
    echo "      (no chunk exists yet, so an empty index is true). NOT creating it now." >&2
  else
  {
    echo "<!-- Rotation index. Created by archive-progress.sh because it was absent and no"
    echo "     rotated chunk existed yet, so an empty index was simply true. Rows are"
    echo "     appended DIRECTLY BELOW the header row, newest first; no row is ever"
    echo "     rewritten. Contract: process/contracts/archive-sweep.md § 2. -->"
    echo "# \`progress/history/\` — the rotation index"
    echo ""
    echo "One row per rotated chunk. The \`Covers\` column is the hook that lets a reader pick a"
    echo "chunk without opening it — read this file, never \`ls\`."
    echo ""
    echo '| Chunk | Covers | Entries | Rotated | Cut |'
    echo '|---|---|---|---|---|'
  } > "$INDEX"
  echo "Note: created ${INDEX#"$REPO_ROOT"/} (it was absent and no chunk existed, so an empty index was true)." >&2
  fi
fi

# Split entries: write pre-cutoff to PRE_TMP, post-cutoff to POST_TMP,
# preamble (everything before "## Log") to PREAMBLE_TMP.
PREAMBLE_TMP=$(mktemp)
PRE_TMP=$(mktemp)
POST_TMP=$(mktemp)
TAIL_TMP=$(mktemp)
kit_on_exit 'rm -f "$PREAMBLE_TMP" "$PRE_TMP" "$POST_TMP" "$TAIL_TMP"'

# § Log runs from its heading to the next "## " heading that is not a "## YYYY-MM-DD" entry;
# everything from that heading on is TAIL_TMP, kept in place. Every reader below uses both.
LOG_RE="$KIT_LOG_HEADING_ERE"

# ORDINAL MODE: convert --keep-last <N> into "the first CUT_AFTER boundaries are
# pre, the rest are post". The total is counted from the file with the SAME three
# boundary arms the awk uses, so the two cannot disagree about what a boundary is.
CUT_AFTER=-1
if [ -n "$KEEP_LAST" ]; then
  TOTAL_ENTRIES=$(awk -v log_re="$LOG_RE" '
    function dateof(l) { match(l, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); return substr(l, RSTART, 10) }
    $0 ~ log_re && !in_log { in_log = 1; next }
    in_log != 1 { next }
    /^##[[:space:]]/ && !/^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { exit }
    /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { n++; dh = 1; next }
    /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ && !dh { n++; h3 = 1; h3d = dateof($0); next }
    /^### / { h3 = 0; next }
    /^(- )?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / && !dh { if (h3 && dateof($0) <= h3d) next; n++; h3 = 0; next }
    END { print n + 0 }
  ' "$PROGRESS")
  CUT_AFTER=$(( TOTAL_ENTRIES - KEEP_LAST ))
  [ "$CUT_AFTER" -lt 0 ] && CUT_AFTER=0
  echo "Log holds $TOTAL_ENTRIES entr(ies); keeping the newest $KEEP_LAST, rotating the oldest $CUT_AFTER."
fi

# A "## DATE" entry takes each "### DATE" under it into itself, which no count shows: name its line, on every run.
awk -v log_re="$LOG_RE" '
  $0 ~ log_re && !in_log { in_log = 1; next }
  !in_log { next }
  /^##[[:space:]]/ && !/^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { exit }
  /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { h = NR; next }
  /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ && h {
    print "Note: progress.md line " h " is a dated `## ` heading: it and the dated `### ` entries under it count and move as ONE entry."
    print "      To have them rotate one by one, change that `## ` to `### ` before the rotation."
    h = 0
  }
' "$PROGRESS"

awk -v before="$BEFORE" \
    -v log_re="$LOG_RE" \
    -v cut_after="$CUT_AFTER" \
    -v preamble_file="$PREAMBLE_TMP" \
    -v pre_file="$PRE_TMP" \
    -v post_file="$POST_TMP" \
    -v tail_file="$TAIL_TMP" '
  BEGIN { in_log = 0; bucket = ""; dh_active = 0; h3_active = 0; ord = 0 }

  function inside_session(l,   d) {
    if (!h3_active) return 0
    match(l, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); d = substr(l, RSTART, 10)
    return (d <= h3_date)
  }

  # ONE DECISION POINT FOR BOTH KNIVES, called from all three boundary arms, so
  # the two selectors cannot drift apart in how they bucket a line. cut_after < 0
  # means date mode (--before); cut_after >= 0 means ordinal mode (--keep-last),
  # where the first cut_after boundaries rotate and the rest are retained.
  function decide(d) {
    if (cut_after >= 0) { ord++; return (ord <= cut_after) ? "pre" : "post" }
    return (d < before) ? "pre" : "post"
  }

  # Preamble: everything before the "## Log" heading (inclusive of "## Log" itself)
  in_log == 0 {
    print > preamble_file
    if ($0 ~ log_re) {
      in_log = 1
    }
    next
  }

  # After § Log: the first "## " heading that is not a dated entry, and all that follows.
  in_log == 1 && /^##[[:space:]]/ && !/^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { in_log = 2 }
  in_log == 2 { print > tail_file; next }

  # Inside the Log section. THREE entry-boundary forms, most senior first (the
  # header block describes them):
  #   1. "## YYYY-MM-DD ..." carries its WHOLE section, up to the next "## "
  #      heading; sets dh_active=1 so forms 2/3 know they are nested and must
  #      NOT re-bucket the tail of the section.
  #   2. "### YYYY-MM-DD ..." and 3. a bare/bulleted date line are boundaries
  #      only when not nested under an active "## " section (!dh_active).
  #   NOTE: no apostrophes anywhere inside this awk program — it is delimited
  #   by single quotes, so one comment apostrophe ends the program mid-flight.
  /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ {
    match($0, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); date = substr($0, RSTART, 10)
    bucket = decide(date)
    dh_active = 1
  }
  /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ && !dh_active {
    match($0, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); date = substr($0, RSTART, 10)
    bucket = decide(date)
    h3_active = 1; h3_date = date
  }
  /^### / && !/^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { h3_active = 0 }
  # A flat dated line under a session belongs to it when it is no later than the session; a later one is a newer entry, judged by its own date.
  /^(- )?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / && !dh_active && !inside_session($0) {
    match($0, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); date = substr($0, RSTART, 10)
    bucket = decide(date)
    h3_active = 0
  }

  {
    # Fail-safe: NEVER drop a Log line (byte-complete pure move). Anything
    # explicitly after the cutoff goes to the retained (post) bucket, and so does a
    # undated line BEFORE the first entry, blank lines included (a resume pointer or a note
    # that heads the log, possibly of several paragraphs or holding a fence: a rotation
    # moves entries, not that, and a blank line is part of it); everything else goes to pre.
    # Preamble+pre+post+tail is a byte-exact reconstruction of the original except in that
    # one case, where the head lines move ahead of the rotated entries and stay ahead of the
    # retained ones.
    if (bucket == "post" || bucket == "") print > post_file
    else                                  print > pre_file
  }
' "$PROGRESS"

# Count pre-cutoff entries: boundary-shaped LINES in the pre bucket, with the SAME three arms
# as the awk above ("## " and "### " need no trailing space; the bullet arm does), and the same
# nesting. A "### DATE" nested under a "## DATE" is counted too — it is physically in the pre bucket.
# One program, shared by this count and the recovery row below, so the two cannot count differently.
_AP_COUNT_AWK='
  function dateof(l) { match(l, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); return substr(l, RSTART, 10) }
  /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { n++; dh = 1; next }
  /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { n++; if (!dh) { h3 = 1; h3d = dateof($0) } next }
  /^### / { h3 = 0; next }
  /^(- )?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / && !dh { if (h3 && dateof($0) <= h3d) next; n++; h3 = 0 }
  END { print n + 0 }'
PRE_COUNT=$(awk "$_AP_COUNT_AWK" "$PRE_TMP")

# A CHUNK THE INDEX DOES NOT NAME is a rotation cut off between its writes, found on every run, whatever the cut asks
# for now. Where progress.md still holds every entry of it, the log was not rewritten: the chunk is a stray copy and is
# deleted, so the entries are not archived twice. Where it does not, the log was rewritten or its copy was edited since,
# which this run cannot tell apart: the act for each is printed.
# _AP_HELD_AWK <progress.md> <the chunk's entries> exits 0 where § Log holds each entry whole, in the chunk's order. Both are cut into entries at
# the rotation's own boundaries, above, and whole entries are compared, but for blank lines at their end: two may share a heading line, and one
# may open with all of another's text, while the chunk is the only copy of that other.
_AP_HELD_AWK='
  function dateof(l) { match(l, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/); return substr(l, RSTART, 10) }
  function entry_ends() {
    if (e == "") return
    if (!chunk) held[++n] = e
    else { while (++at <= n && held[at] != e) ; if (at > n) lost = 1 }
    e = ""
  }
  FNR == 1 && NR > 1 { entry_ends(); chunk = 1; dh = 0; h3 = 0 }
  !chunk && in_log != 1 { if (!in_log && $0 ~ log_re) in_log = 1; next }
  !chunk && /^##[[:space:]]/ && !/^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { in_log = 2; next }
  $0 == "" { gap = gap "\n"; next }
  { new = 0 }
  /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { new = 1; dh = 1 }
  /^### / && !dh { h3 = 0 }
  /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ && !dh { new = 1; h3 = 1; h3d = dateof($0) }
  /^(- )?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / && !dh && !(h3 && dateof($0) <= h3d) { new = 1; h3 = 0 }
  new { entry_ends() }
  { e = (e == "" ? "" : e gap) $0 "\n"; gap = "" }
  END { entry_ends(); exit (lost || !at) }'
if [ -f "$INDEX" ]; then
  while IFS= read -r _uc; do
    [ -n "$_uc" ] || continue
    _un="${_uc##*/}"
    grep -F "($_un)" "$INDEX" >/dev/null && continue
    # A chunk is a file with the header this script writes first; a note or a child index sharing the directory is not one.
    # The header is staged and renamed whole, so any chunk carries it; a file without it is left alone.
    [ "$(sed -n '1p' "$_uc" | tr -d '\r')" = "---" ] && sed -n '2,6p' "$_uc" | grep -E '^(archived_at|cutoff):' >/dev/null || continue
    # The entries are what follows the lines of the chunk's head: the span and the count are read from them alone,
    # the way the row of a real rotation is, never from the dates in the head. An entry may hold a `---` of its own.
    _uhead="$(LC_ALL=C awk '!/^(---|archived_at:|cutoff:|source:|rotated_on:)/ { exit } { printf "%s|", $0 }' "$_uc")"
    _ubody="$(LC_ALL=C awk 'b || !/^(---|archived_at:|cutoff:|source:|rotated_on:)/ { b = 1; print }' "$_uc")"
    # A head that is not as the rotation writes it (an older one had no rotated_on) may hold text that no
    # comparison reads, and so may a line with a NUL byte, which awk can cut short.
    if printf '%s\n' "$_uhead" | grep -E '^---\|archived_at: [0-9TZ:-]+\|cutoff: ([0-9-]+|none \(kept the newest [0-9]+ entries\))\|source: progress\.md\|(rotated_on: [0-9-]+\|)?---\|$' >/dev/null \
      && LC_ALL=C tr -d '\000' < "$_uc" | cmp -s - "$_uc" \
      && printf '%s\n' "$_ubody" | LC_ALL=C awk -v log_re="$LOG_RE" "$_AP_HELD_AWK" "$PROGRESS" -; then
      kit_refuse 1 rotation-chunk-orphan \
        "Error: ${_uc#"$REPO_ROOT"/} is in the history directory, ${INDEX#"$REPO_ROOT"/} does not name it, and progress.md still holds every entry of it — an earlier rotation was cut off after it wrote the chunk, before it rewrote the log." \
        "Next: delete the chunk (rm $(kit_sq "$_uc")), then run this command again."
    fi
    _u_first="$(printf '%s\n' "$_ubody" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sort | sed -n '1p' || true)"
    _u_last="$(printf '%s\n' "$_ubody" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sort | sed -n '$p' || true)"
    _u_n="$(printf '%s\n' "$_ubody" | awk "$_AP_COUNT_AWK")"
    # The local day the rotation recorded, else (a chunk from before it) the UTC date of archived_at.
    _u_day="$(sed -n 's/^rotated_on: \([0-9-]*\)$/\1/p' "$_uc" | sed -n '1p')"
    [ -n "$_u_day" ] || _u_day="$(sed -n 's/^archived_at: \([0-9-]*\)T.*/\1/p' "$_uc" | sed -n '1p')"
    _u_cut="$(sed -n 's/^cutoff: //p' "$_uc" | sed -n '1p')"
    case "$_u_cut" in
      "none (kept the newest "*) _u_cut="${_u_cut#none (kept the newest }"; _u_cut="\`--keep-last ${_u_cut%% *}\`" ;;
      ?*) _u_cut="\`--before $_u_cut\`" ;;
      *) _u_cut="(unknown)" ;;
    esac
    kit_refuse 1 rotation-chunk-unindexed \
      "Error: ${_uc#"$REPO_ROOT"/} is in the history directory and ${INDEX#"$REPO_ROOT"/} does not name it — an earlier rotation was cut off. Either it had rewritten the log, and this chunk is the only copy of its entries, or it had not, and the log or the chunk was edited since; this run cannot tell which." \
      "Next: compare the chunk with progress.md, entry by entry: another entry may share a heading line." \
      "      If progress.md still holds every entry of the chunk, some of them reworded, the log was not rewritten and its copy is the later one: move over any wording only the chunk has that you want kept, delete the chunk, then run the rotation again." \
      "      If any entry is missing there, the chunk is its only copy: keep it, add this row directly below the header's separator line in ${INDEX#"$REPO_ROOT"/}, then run this command again:" \
      "    | [\`$_un\`]($_un) | ${_u_first:-(undated)} → ${_u_last:-(undated)} | $_u_n | ${_u_day:-$(date +%Y-%m-%d)} | $_u_cut |"
  done < <(find "$HISTORY_DIR" -maxdepth 1 -type f -name '*.md' ! -name 'INDEX.md' 2>/dev/null | sort)
fi

# Idempotency: after a clean rotation, no entries match the cutoff → no-op
# (checked BEFORE the chunk-exists guard, so a re-run does not error on the existing file)
if [ "$PRE_COUNT" = "0" ]; then
  # "NOTHING MATCHED MY SELECTOR" IS NOT "NOTHING IS DUE": over the board's threshold a clean
  # "nothing to archive" would be a false all-clear. The threshold is DERIVED from the board
  # checker, never re-declared here (lookup-tables.md § A.1).
  _cb="$(dirname "${BASH_SOURCE[0]}")/check-board.sh"
  THRESH="$(sed -n 's/^PROGRESS_LOG_BYTE_THRESHOLD=\([0-9]*\).*/\1/p' "$_cb" 2>/dev/null | head -1)"
  # § Log as the board slices it: to the next `## ` heading that is not a dated entry, the end the
  # rotation itself reads above, in bytes (check-board.sh arm c).
  LOGBYTES="$(awk -v log_re="$LOG_RE" '/^##[[:space:]]/ && !/^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { if (f) exit; if ($0 ~ log_re) f=1 } f { print }' "$PROGRESS" | wc -c | tr -d ' ')"

  # "Nothing to archive" is printed only under the threshold, so a reader grepping for the
  # green phrase never finds it on a run where a rotation was due.
  if [ -n "$THRESH" ] && [ "$LOGBYTES" -gt "$THRESH" ]; then
    if [ -n "$BEFORE" ]; then
      _np_what="Nothing matched: no entries dated before $BEFORE."
      _np_next="Next: a date can only cut on a day boundary. If today's entries alone put the log
  over, --before cannot express the cut. Use --keep-last <N> instead, which
  cuts at an ENTRY boundary and can be run again the same day."
    else
      _np_what="Nothing matched: the log holds $KEEP_LAST or fewer entries, so keeping the newest $KEEP_LAST rotates none."
      _np_next="Next: lower --keep-last until it cuts, or split by milestone."
    fi
    kit_refuse 3 rotation-due-nothing-matched \
      "$_np_what" \
      "" \
      "AND A ROTATION IS STILL DUE, so this run did NOT do what you ran it for." \
      "  § Log measures $LOGBYTES bytes against the board's threshold of $THRESH." \
      "  Nothing matched the cut you gave — that is a statement about YOUR SELECTOR," \
      "  not about the log. Do not read this exit as an all-clear." \
      "$_np_next"
  fi

  # Genuinely nothing due (archive-sweep.md § 3 — "nothing to do is not an error").
  if [ -n "$BEFORE" ]; then
    echo "Nothing to archive: no entries before $BEFORE."
  else
    echo "Nothing to archive: keeping the newest $KEEP_LAST rotates none of the log's $TOTAL_ENTRIES entr(ies)."
  fi
  if [ -n "$THRESH" ]; then
    echo "  (§ Log is $LOGBYTES / $THRESH bytes — under threshold. Nothing is due.)"
  else
    # Name the blind spot (instruments.md § A.4): without the threshold this cannot tell
    # "nothing due" from "cannot tell".
    echo "  (could not read the board's log threshold from ${_cb##*/} — 'nothing is due' is UNVERIFIED)"
  fi
  exit 0
fi

# Refuse to overwrite an existing non-empty chunk.
if [ -s "$CHUNK" ]; then
  kit_refuse 1 chunk-exists \
    "Error: $CHUNK already exists and is non-empty." \
    "Next: if an earlier run of this command was cut off, compare progress.md with the chunk: when progress.md still holds the chunk's entries, delete the chunk and re-run; when it does not, the rotation is done and the chunk needs its row in ${INDEX#"$REPO_ROOT"/}. Name another --milestone only for a different cut, never to repeat this one."
fi

# Name the cut that was actually used.
if [ -n "$BEFORE" ]; then
  echo "Found $PRE_COUNT entries dated before $BEFORE."
else
  echo "Found $PRE_COUNT entries to rotate (keeping the newest $KEEP_LAST)."
fi
if [ "$DRY_RUN" = true ]; then echo "Would write to: ${CHUNK#"$REPO_ROOT"/}"; else echo "Writing to: ${CHUNK#"$REPO_ROOT"/}"; fi
echo ""
echo "First 3 archivable entries:"
# awk (not `grep ... | head -3`) so grep never takes a SIGPIPE, which under
# `set -o pipefail` would abort the script (rc 141) before the chunk is written.
grep -E '^## [0-9]{4}-[0-9]{2}-[0-9]{2}|^### [0-9]{4}-[0-9]{2}-[0-9]{2}|^(- )?[0-9]{4}-[0-9]{2}-[0-9]{2} ' "$PRE_TMP" | awk 'NR<=3 { print "  " $0 }'
echo ""

IDX_HEADER='| Chunk | Covers | Entries | Rotated | Cut |'
IDX_SEP='|---|---|---|---|---|'

# THE INSERTION POINT IS TWO LINES: the insert prints the header, then reprints the NEXT line
# as the separator. If that line is not a separator, the first data row is consumed and the
# new row lands second, breaking newest-first order. So check well-formedness, not presence
# (instruments.md § A.6). The separator is matched by SHAPE (any GFM separator), not bytes.
# Checked BEFORE any write, so a refusal leaves the log and the chunk as they were. A dry run
# with no index skips it: --apply creates one with this header.
if [ -f "$INDEX" ]; then
  # AT THE START OF THE LINE, the way the insert below finds it: a header indented or quoted passed the
  # precheck and then took no row.
  _idx_hdr_line="$(awk -v h="$IDX_HEADER" 'index($0, h) == 1 { print NR; exit }' "$INDEX" || true)"
  if [ -z "$_idx_hdr_line" ]; then
    # REFUSE rather than append at a guess: the one document that must stay ordered
    # is the one an append-at-a-guess corrupts (archive-sweep.md § 3).
    kit_refuse 1 rotation-index-no-insertion-point \
      "Error: ${INDEX#"$REPO_ROOT"/} has no recognisable insertion point." \
      "  Expected a table whose header row is exactly:" \
      "    $IDX_HEADER" \
      "  Nothing was written." \
      "Next: add these two lines, then re-run:" \
      "    $IDX_HEADER" \
      "    $IDX_SEP"
  fi
  _idx_next="$(sed -n "$((_idx_hdr_line + 1))p" "$INDEX")"
  if ! printf '%s' "$_idx_next" | grep -qE '^[[:space:]]*\|[-:| [:space:]]*-[-:| [:space:]]*\|[[:space:]]*$'; then
    # REFUSE, AND DO NOT REPAIR: this file is the adopter's record, and inserting the separator
    # would be the tool rewriting it to suit itself.
    kit_refuse 1 rotation-index-malformed \
      "Error: ${INDEX#"$REPO_ROOT"/} is MALFORMED — the header row is not followed by a separator." \
      "  Line $((_idx_hdr_line + 1)) is:" \
      "    ${_idx_next:-(empty)}" \
      "  A markdown table's header owes a separator on the very next line, and this" \
      "  insert reads that line and reprints it. Without one, YOUR FIRST DATA ROW" \
      "  would be consumed into the separator's place and the new row would land" \
      "  second — breaking the newest-first order this index exists to give you." \
      "  The file must open its table with exactly these two lines:" \
      "    $IDX_HEADER" \
      "    $IDX_SEP" \
      "  Nothing was written. This tool will not insert the separator for you: this" \
      "  file is your record, and a tool that quietly rewrites it to suit itself is" \
      "  how an index comes to state things nobody put there." \
      "Next: fix the two lines, then re-run."
  fi
fi

if [ "$DRY_RUN" = "true" ]; then
  echo "(dry run — no changes made. Re-run with --apply to rewrite the files.)"
  exit 0
fi

# --apply path

# THE CUT'S IDENTITY, in whichever mode is active: --keep-last sets no $BEFORE, so it gets a
# timestamped id (for a distinct revert-safety tag) and a cutoff field that says so.
if [ -n "$KEEP_LAST" ]; then
  # UTC: an INSTANT that must not repeat across a DST change, or the tag would collide.
  CUT_ID="keep-last-${KEEP_LAST}-$(date -u +%Y%m%dT%H%M%SZ)"
  CUT_FIELD="none (kept the newest ${KEEP_LAST} entries)"
else
  CUT_ID="$BEFORE"
  CUT_FIELD="$BEFORE"
fi

if [ "$DO_TAG" = "true" ]; then
  TAG_NAME="progress-rotation-$CUT_ID"
  if git -C "$REPO_ROOT" rev-parse "$TAG_NAME" >/dev/null 2>&1; then
    echo "Warning: tag $TAG_NAME already exists; skipping tag." >&2
  else
    git -C "$REPO_ROOT" tag "$TAG_NAME"
    echo "Tagged: $TAG_NAME"
  fi
fi

# EVERY FILE IS BUILT BESIDE ITS TARGET FIRST AND RENAMED INTO PLACE AFTER: a full disk or a kill while one is
# being written leaves the real files as they were, never a truncated log whose only other copy is a temp file
# this script's exit removes. The three renames at the end are the only writes to the real files.
CHUNK_NEW="$CHUNK.new"; PROGRESS_NEW="$PROGRESS.new"; INDEX_NEW="$INDEX.new"
kit_on_exit 'rm -f "$PREAMBLE_TMP" "$PRE_TMP" "$POST_TMP" "$TAIL_TMP" "$CHUNK_NEW" "$PROGRESS_NEW" "$INDEX_NEW"'
_ap_stage_failed() {  # <file>
  kit_refuse 1 archive-stage-failed \
    "Error: could not write ${1#"$REPO_ROOT"/} (the reason is printed above). Nothing was changed: the chunk, progress.md and the index are as they were." \
    "Next: fix what is named above (free space, permissions), then re-run the same command."
}

# Stage the chunk: header + pre entries (exact original content)
{
  echo "---"
  # UTC with an explicit Z: an INSTANT. The Rotated column below is a local calendar DAY.
  echo "archived_at: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "cutoff: $CUT_FIELD"
  echo "source: progress.md"
  echo "rotated_on: $(date +%Y-%m-%d)"
  echo "---"
  echo ""
  cat "$PRE_TMP"
} > "$CHUNK_NEW" || _ap_stage_failed "$CHUNK"

# Stage progress.md: preamble + post entries + whatever followed § Log
{ cp -p "$PROGRESS" "$PROGRESS_NEW" && cat "$PREAMBLE_TMP" "$POST_TMP" "$TAIL_TMP" > "$PROGRESS_NEW"; } || _ap_stage_failed "$PROGRESS"

# INDEX THE CHUNK (the running log rotates on the same preserve-and-index rules as the board
# sweep; lookup-tables.md § A.6). The span is DERIVED from the chunk's own content, not from
# the selector: --keep-last has no date, and --before's date is not the newest entry held.
SPAN_FIRST="$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' "$PRE_TMP" | sort | head -1 || true)"
SPAN_LAST="$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' "$PRE_TMP" | sort | tail -1 || true)"
[ -n "$SPAN_FIRST" ] || SPAN_FIRST="(undated)"
[ -n "$SPAN_LAST" ]  || SPAN_LAST="(undated)"
if [ -n "$KEEP_LAST" ]; then CUT_DESC="\`--keep-last $KEEP_LAST\`"; else CUT_DESC="\`--before $BEFORE\`"; fi
# The Rotated column is a CALENDAR DAY, local like every other day this board writes, so it
# shares a clock with SPAN_FIRST/SPAN_LAST (grepped from locally-stamped entries).
IDX_ROW="| [\`$MILESTONE.md\`]($MILESTONE.md) | $SPAN_FIRST → $SPAN_LAST | $PRE_COUNT | $(date +%Y-%m-%d) | $CUT_DESC |"

# Append DIRECTLY BELOW the header row, newest first, rewriting no existing row.
cp -p "$INDEX" "$INDEX_NEW" || _ap_stage_failed "$INDEX"
awk -v hdr="$IDX_HEADER" -v row="$IDX_ROW" '
  { print }
  index($0, hdr) == 1 && !done { getline sep; print sep; print row; done = 1 }
' "$INDEX" > "$INDEX_NEW" || _ap_stage_failed "$INDEX"

# The renames. Chunk first, so no kill loses log text. A kill after the first leaves a chunk and an unrotated log
# (the next run of any cut refuses as rotation-chunk-orphan); a kill after the second leaves a rotated log and an
# unindexed chunk (the next run of any cut refuses as rotation-chunk-unindexed and prints the row to add).
mv "$CHUNK_NEW" "$CHUNK" && mv "$PROGRESS_NEW" "$PROGRESS" && mv "$INDEX_NEW" "$INDEX" \
  || kit_refuse 1 archive-rename-failed \
       "Error: a rename into place failed (the reason is printed above); the files renamed before it are done, the others are as they were." \
       "Next: fix what is named above, then run this command again. It finds the state the failed rename left: a chunk whose entries are still in progress.md is refused with the command that deletes it, and a rotated log whose chunk the index lacks is refused with the row to add."

echo ""
echo "Done. Wrote:"
echo "  - ${CHUNK#"$REPO_ROOT"/} ($PRE_COUNT entries)"
echo "  - ${PROGRESS#"$REPO_ROOT"/} (rewritten — pre-cutoff entries removed)"
echo "  - ${INDEX#"$REPO_ROOT"/} (one row added; created if absent)"
echo ""
echo "Review with: git status; git diff progress.md ${INDEX#"$REPO_ROOT"/}; cat ${CHUNK#"$REPO_ROOT"/}"
echo "Then commit manually."
exit 0
