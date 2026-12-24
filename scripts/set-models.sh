#!/usr/bin/env bash
# KIT-CLASS: KIT — sets a model and effort everywhere the ladder is read. See process/EXTRACTION.md.
# Contract: process/contracts/model-provisioning-seam.md.
#
# A model is set in several places (process/doctrine/model-provisioning.md § B.1): the leaf-worker
# pins (.claude/agents/*.md frontmatter), the ladder row (process/MODELS.md, the project's own file; the
# contract it fills is .claude/roles/orchestrator.md § Model & effort contract) and, for an UNTYPED leg,
# the workflow runners' defaultModel/defaultEffort.
# --class writes a class's (model, effort) pair to its pin(s) and its ladder row at once; --all also
# writes both runners' fallback. So the ladder and what is pinned never disagree, and in one run only
# --all leaves all three agreeing. A parked role's pin is edited by hand.
#
# Usage:
#   ./scripts/set-models.sh --class <class> --model <id> --effort <tier>
#   ./scripts/set-models.sh --all           --model <id> --effort <tier>
#   ./scripts/set-models.sh --runners       --model <id> --effort <tier>
#   ./scripts/set-models.sh --list
#
# --class <class>  one work class, spelled as the slug `--list` prints (not the ladder row's name). Rewrites that
#                  class's leaf-worker pin file(s) (where one exists for the class) and its ladder
#                  row. Refuses a class the ladder does not carry a row for.
# --all            every class the ladder declares, to the SAME (model, effort) pair, and the
#                  runner defaults with it — the whole-fleet re-provisioning that leaves the ladder,
#                  the pins and the runners agreeing. A class whose optional pin file the project
#                  removed (the Refactorer's) is skipped: its ladder row is removed while it
#                  is still blank and left once filled, and a line says which. A definition the ladder carries no row for (a
#                  parked role's, or one you added) is off this script's ladder entirely and is never
#                  touched by --all or --class; re-provision it by editing its pin by hand.
# --runners        only defaultModel/defaultEffort in both workflow runners — the fallback for a
#                  leg with no leaf-worker type, which the ladder has no row of its own for.
# --list           print the classes the ladder declares, and exit. Read-only.
# -h, --help       this text.
#
# --class, --all and --list read process/MODELS.md and refuse, before any write, when it is missing or holds no
# ladder row (ladder-home-missing), or while orchestrator.md's § Model & effort contract still holds ladder rows
# (ladder-unmoved: the rows of a kit older than the move, which kit-upgrade.sh moves); --runners reads no ladder.
#
# Every file it will write is checked for shape and writability before the first write, so those refusals change
# nothing. A write that fails anyway (a full disk) refuses as pin-write-failed and names the writes already made;
# the same command run again rewrites every file and leaves them agreeing.
#
# Each pin file it writes is also recorded in .claude/model-pins.record; check-board.sh [s] compares
# the pins with the ladder, and with that record where a ladder cell is unfilled, so a pin edited
# by hand shows up as a disagreement.
#
# --effort is refused (exit 2) when it is the effort the ladder's rider forbids (`max`): the rider line of
# orchestrator.md § Model & effort contract is the one home, read, never a name typed here (the rider is the
# kit's, so it stays in the role doc; the rows are the project's, in process/MODELS.md). No such line: a
# stderr note, and the effort is not checked.
#
# Model ids are written EXACTLY as given — this script never hard-codes one (EXTRACTION.md, "NO
# LEAF-WORKER DEFINITION NAMES A VENDOR'S MODEL"). It writes only what you pass, and refuses (exit 2) an id it could not
# write as given: one that does not start with a letter or digit, or holds anything but letters, digits
# and . _ : / @ [ ] - (an apostrophe breaks the runner's JavaScript, a backslash is read by awk, a `|`
# adds a column to the ladder's table row).
#
# Every refusal leaves a progress record (refusal=<rule-id>) where the project has one to write to.
# Exit 2: a usage error, as scripts/finish-pr.sh's exit table defines it. Exit 1: any other
# refusal, including a surplus positional argument — it looks like a usage error but is not one.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# shellcheck source=lib/model-pins.sh
. "$SCRIPT_DIR/lib/model-pins.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted
# (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
# BYTE-IDENTICAL to every other script's copy — do not diverge (process/EXTRACTION.md).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

# ── PARSE ARGUMENTS FIRST, BEFORE ANY ENVIRONMENT CHECK (issue-creation.md § 3): an unrecognised
# option or a missing value is a USAGE error and must exit 2 naming it, regardless of whether this
# tree even has a .claude/ to look in. Reading the environment before parsing would make a bad flag
# on an unadopted tree read as "no .claude/", which names the wrong problem at the wrong status.
LIST=false; CLASS=""; MODEL=""; EFFORT=""; DO_ALL=false; DO_RUNNERS=false
while [ $# -gt 0 ]; do
  case "$1" in
    --list)    LIST=true; shift ;;
    --class)   need_val "$@"; CLASS="$2"; shift 2 ;;
    --model)   need_val "$@"; MODEL="$2"; shift 2 ;;
    --effort)  need_val "$@"; EFFORT="$2"; shift 2 ;;
    --all)     DO_ALL=true; shift ;;
    --runners) DO_RUNNERS=true; shift ;;
    -*) kit_refuse 2 unknown-option "Error: unknown option: $1" "Next: run $(basename "$0") --help, then re-run with one of the options it lists." ;;
    *)  kit_refuse 1 unexpected-argument "Error: unexpected argument: $1" "Next: re-run naming a target with --class <class>, --all or --runners." ;;
  esac
done

if [ "$LIST" = false ]; then
  _n_targets=0
  $DO_ALL     && _n_targets=$((_n_targets + 1))
  $DO_RUNNERS && _n_targets=$((_n_targets + 1))
  [ -n "$CLASS" ] && _n_targets=$((_n_targets + 1))
  [ "$_n_targets" -eq 1 ] || kit_refuse 2 exactly-one-target \
    "Error: name exactly one of --class <class>, --all or --runners (or --list)." \
    "Next: re-run naming exactly one target; $(basename "$0") --list shows the classes the ladder declares."

  [ -n "$MODEL" ]  || kit_refuse 2 no-model  "Error: --model <id> is required." "Next: re-run with --model <id>, the product name exactly as you were given it — never guessed here. If you were not given one, the choice is the owner's: stop and hand off."
  [ -n "$EFFORT" ] || kit_refuse 2 no-effort "Error: --effort <tier> is required." "Next: re-run with --effort <tier>, spelled as the ladder in the Orchestrator's § Model & effort contract spells its tiers. If you were not given one, the choice is the owner's: stop and hand off."
  for _v in "$MODEL" "$EFFORT"; do
    case "$_v" in
      ''|[!A-Za-z0-9]*|*[!]A-Za-z0-9._:/@[-]*)
        kit_refuse 2 id-shape \
          "Error: '$_v' cannot be written as given: an id starts with a letter or digit and holds only letters, digits and . _ : / @ [ ] -." \
          "Next: re-run with --model and --effort spelled as the product spells them; if the real id has another character, stop and hand off — it would be written into a JavaScript string, a table cell and a YAML line." ;;
    esac
  done
fi

# ── NOW THE ENVIRONMENT: every argument is well-formed, so a refusal past this point is about
#    THIS TREE, never about the command line. LOCATE THE PROJECT'S HARNESS DIRECTORY: _claude/
#    in a tree where it is still disarmed (the unarmed kit), .claude/ on every adopted tree.
#    Both are checked, as scripts/test/cases/runners.sh's own case does, so this script runs
#    against either.
CLAUDE_DIR=""
for _d in "$ROOT/.claude" "$ROOT/_claude"; do
  [ -d "$_d" ] && CLAUDE_DIR="$_d"
done
[ -n "$CLAUDE_DIR" ] || kit_refuse 1 no-claude-dir \
  "Error: neither .claude/ nor _claude/ exists under $ROOT." \
  "Next: run this from the root of a kit-initialized project (./scripts/kit-init.sh makes one) or the kit's own tree."

AGENTS_DIR="$CLAUDE_DIR/agents"
ORCH_DOC="$CLAUDE_DIR/roles/orchestrator.md"
LADDER="$ROOT/process/MODELS.md"   # the ladder's rows: the project's own file, which kit-upgrade.sh never replaces once filled
RUNNERS=("$CLAUDE_DIR/workflows/wave-runner.js" "$CLAUDE_DIR/workflows/tranche-runner.js")   # an array: a path may hold a space

[ -f "$ORCH_DOC" ] || kit_refuse 1 no-orchestrator-doc \
  "Error: $ORCH_DOC does not exist." \
  "Next: restore $ORCH_DOC from version control or the release zip, then re-run. The Orchestrator's § Model & effort contract holds the ladder's contract and its effort rider; without that file the rider cannot be read."

# ── THE LADDER'S HOME: process/MODELS.md holds the rows; the role doc holds none. --runners reads no ladder.
#    Rows still in the role doc are a tree a kit before the move left (kit-upgrade.sh moves them): refused, so two
#    tables never both stand. Checked before the rider and every write.
if [ "$DO_RUNNERS" = false ]; then
  if LC_ALL=C awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } s && /^\|[[:space:]]*\*\*/ { f = 1 } END { exit !f }' "$ORCH_DOC"; then
    kit_refuse 1 ladder-unmoved \
      "Error: $ORCH_DOC § Model & effort contract still holds ladder rows; the ladder's rows live in process/MODELS.md, this project's own file." \
      "Next: $( [ -f "$LADDER" ] || printf 'restore process/MODELS.md from the release zip first (it ships the blank ladder); then ' )move each ladder row (a line opening a bold cell, '| **', in that section) into process/MODELS.md in place of its row for the same class, delete them and their table from $ORCH_DOC, then re-run; kit-upgrade.sh makes this move when it takes a kit that ships process/MODELS.md."
  fi
  [ -f "$LADDER" ] && grep -qE '^\|[[:space:]]*\*\*' "$LADDER" || kit_refuse 1 ladder-home-missing \
    "Error: $LADDER $( [ -f "$LADDER" ] && echo "holds no ladder row" || echo "does not exist" ): it is the ladder's home, one row per work class." \
    "Next: restore process/MODELS.md from version control, or from the release zip (it ships the blank ladder), then re-run."
fi

# ── THE EFFORT: the ladder's effort rider (the `- Never `<effort>` effort` line of orchestrator.md § Model &
#    effort contract) names the one effort the ladder forbids (kit_model_effort_rider); --effort is refused when it is
#    that one, before any file is written. A ladder with no such line is not checked, and this says so.
if [ "$LIST" = false ]; then
  FORBIDDEN_EFFORT="$(kit_model_effort_rider "$ORCH_DOC")"
  if [ -z "$FORBIDDEN_EFFORT" ]; then
    echo "set-models: no effort rider in $ORCH_DOC; effort not checked" >&2
  elif [ "$EFFORT" = "$FORBIDDEN_EFFORT" ]; then
    kit_refuse 2 effort-forbidden \
      "Error: --effort $EFFORT is forbidden: the standing rider in $ORCH_DOC § Model & effort contract says never $EFFORT effort, anywhere." \
      "Next: re-run with a lower --effort. Lifting the rider is the owner's decision: stop and hand off."
  fi
fi

# ── THE CLASS TABLE lives in lib/model-pins.sh, which the drift report reads too: one row per
#    work class — its ladder-row label (as process/MODELS.md's table spells it) and its leaf-worker
#    pin file, where one exists. Orchestrator/coordination and XS/mechanical have no leaf-worker
#    file of their own, so their pin is empty: the ladder row is still written, the pin step is a
#    no-op named as such. The label is matched as a literal row-opening substring ("| **<label>", however spaced),
#    never reconstructed from the class key, because the ladder words a class its own
#    way (e.g. pm-mint is "PM-hat mint").
ALL_CLASSES="$KIT_MODEL_CLASSES"

# kit_ladder_has <class> — does process/MODELS.md's table carry a row for this class RIGHT NOW? The
# refusal reads the LIVE table, never the class list above alone: a project that trimmed its own
# ladder to fewer classes has thereby un-named the rest (model-provisioning.md § A, How to adopt — the ladder
# is the project's own calibration).
#
# THE LABEL IS MATCHED AS A PREFIX inside the bold span, not the whole span: some rows carry
# trailing qualifiers inside the same "**...**" ("XS / mechanical (any role)", "Spike / probe
# (`spike-worker`)"), so anchoring on the bold CLOSE as well would miss them.
kit_ladder_has() {
  local label; label="$(kit_model_class_label "$1")" || return 1
  LC_ALL=C grep -qE "^\|[[:space:]]*\*\*${label}" "$LADDER"
}

if [ "$LIST" = true ]; then
  for _c in $ALL_CLASSES; do
    label="$(kit_model_class_label "$_c")"
    if kit_ladder_has "$_c"; then present="(in the ladder)"; else present="(not in this project's ladder)"; fi
    printf '%-14s %-20s %s\n' "$_c" "$label" "$present"
  done
  exit 0
fi

# kit_check_writable <file> — refuse before the first write when <file> cannot be rewritten the way every
# write below does it: a scratch file beside it, then a rename over it. Writes nothing.
kit_check_writable() {
  local f="$1" d; d="$(dirname "$f")"
  if { [ -e "$f" ] && [ ! -w "$f" ]; } || [ ! -w "$d" ] || [ -d "$f.new" ]; then
    kit_refuse 1 pin-write-unwritable \
      "Error: $f cannot be rewritten ($( [ -d "$f.new" ] && echo "a directory is where its scratch file $f.new goes" || echo "it or its directory is not writable by this user" )). Nothing was changed." \
      "Next: make $f and its directory writable (and remove anything at $f.new), then run the same command again."
  fi
}

# kit_write_failed <file> — a write that was checked and failed anyway; earlier writes of this run stay.
kit_write_failed() {
  kit_refuse 1 pin-write-failed \
    "Error: the rewrite of $1 failed, so the ladder and the pins may now disagree: the writes before it in this run are done, this one and the ones after it are not." \
    "Next: fix what is named above, then run the same command again — it rewrites every file it names, so a second run leaves them agreeing."
}

# kit_pin_has_pair <file> — the file opens on line 1 with a `---` frontmatter block that holds both a `model:` and
# an `effort:` line. The one predicate kit_check_pin accepts by and kit_set_pin rewrites by, so a shape the check
# accepts is a shape the rewrite writes.
kit_pin_has_pair() {
  awk 'NR == 1 { if ($0 !~ /^---[ \t\r]*$/) exit 1; fm = 1; next }
       fm == 1 && /^---[ \t\r]*$/ { fm = 2 }
       fm == 1 && /^model:/  { m = 1 }
       fm == 1 && /^effort:/ { e = 1 }
       END { exit !(m && e) }' "$1"
}

# kit_check_pin <file> — refuse a pin file that is missing or does not already carry both keys,
# rather than inventing frontmatter shape. Writes nothing.
kit_check_pin() {
  local f="$AGENTS_DIR/$1"
  [ -f "$f" ] || kit_refuse 1 pin-file-missing "Error: $f does not exist." "Next: restore $f (the class's leaf-worker definition under .claude/agents/) from version control or the release zip, then re-run."
  kit_pin_has_pair "$f" \
    || kit_refuse 1 pin-shape-unrecognised "Error: $f has no 'model:'/'effort:' frontmatter pair to rewrite." "Next: restore the 'model:' and 'effort:' frontmatter lines in $f from version control or the release zip, then re-run."
  kit_check_writable "$f"
  kit_check_writable "$CLAUDE_DIR/$KIT_MODEL_RECORD_NAME"
}

# kit_set_pin <file> — rewrite the model:/effort: frontmatter pair kit_check_pin accepted. THE KIT'S
# FLOOR IS GIT + BASH (no perl, no python, no node, no ruby — scripts/test/cases/shipped-tree.sh's
# interpreter-floor case): awk, never perl, does the rewrite, one whole line at a time so a
# metacharacter in a model id needs no escaping — it is printed, never matched.
kit_set_pin() {
  local f="$AGENTS_DIR/$1"
  awk -v m="$MODEL" -v e="$EFFORT" '
    NR == 1 { if ($0 ~ /^---[ \t\r]*$/) fm = 1; print; next }
    fm == 1 && /^---[ \t\r]*$/ { fm = 2 }
    fm == 1 && /^model:/  { print "model: " m;  next }
    fm == 1 && /^effort:/ { print "effort: " e; next }
    { print }
  ' "$f" > "$f.new" && mv "$f.new" "$f" || kit_write_failed "$f"
  # What is recorded below is what the file now says: a rewrite that left either line unwritten is a failed write.
  grep -qxF "model: $MODEL" "$f" && grep -qxF "effort: $EFFORT" "$f" || kit_write_failed "$f"
  # Record what was written, so check-board.sh [s] can tell a later hand edit from this seam.
  kit_model_record_set "$CLAUDE_DIR" "$1" "$MODEL" "$EFFORT" || kit_write_failed "$CLAUDE_DIR/$KIT_MODEL_RECORD_NAME"
}

# kit_check_ladder_row <label> — refuse a ladder with no row for <label>. Writes nothing.
kit_check_ladder_row() {
  LC_ALL=C grep -qE "^\|[[:space:]]*\*\*${1}" "$LADDER" \
    || kit_refuse 1 ladder-row-missing "Error: process/MODELS.md has no ladder row for '${1}'." "Next: restore that row in $LADDER's table from version control or the release zip, then re-run."
  kit_check_writable "$LADDER"
}

# kit_set_ladder_row <label> — rewrite process/MODELS.md's row for <label>: the first backticked token
# of the Model cell and of the Effort cell, whether it is still a `<fill in...>` blank or already
# filled, never the row's trailing prose (the Dev and QA rows carry riders after their cells that
# must survive). The label cell is skipped: it may carry backticks of its own.
#
# LABEL, MODEL, EFFORT are matched and substituted as LITERAL STRINGS (awk's index()/substr()),
# never as a regex: a label containing a metacharacter ("XS / mechanical") or a model id
# containing one would otherwise need escaping, needlessly, for a floor tool with no \Q...\E.
# After the label cell, the FIRST backticked token is Model and the SECOND is Effort.
kit_set_ladder_row() {
  local label="$1"
  LC_ALL=C awk -v want="| **${label}" -v m="$MODEL" -v e="$EFFORT" '
    # Replace the k-th backtick-delimited token of s, backticks included, with `val`.
    function nth(s, val, k,    p1, p2, pre) {
      pre = ""
      for (;; k--) {
        p1 = index(s, "`")
        if (p1 == 0) return pre s
        p2 = index(substr(s, p1 + 1), "`")
        if (p2 == 0) return pre s
        if (k == 1) return pre substr(s, 1, p1 - 1) "`" val "`" substr(s, p1 + p2 + 1)
        pre = pre substr(s, 1, p1 + p2)
        s = substr(s, p1 + p2 + 1)
      }
    }
    {
      l = $0
      if (sub(/^\|[[:space:]]*/, "| ", l) && index(l, want) == 1) {
        c = index(substr($0, 2), "|")          # the pipe that closes the label cell
        head = substr($0, 1, c + 1); rest = substr($0, c + 2)
        rest = nth(rest, m, 1)
        rest = nth(rest, e, 2)
        $0 = head rest
      }
      print
    }
  ' "$LADDER" > "$LADDER.new" && mv "$LADDER.new" "$LADDER" || kit_write_failed "$LADDER"
}

# kit_check_runners — refuse a runner that is missing or has no fallback of the recognised shape.
# Writes nothing.
kit_check_runners() {
  local rf
  for rf in "${RUNNERS[@]}"; do
    [ -f "$rf" ] || kit_refuse 1 runner-file-missing "Error: $rf does not exist." "Next: restore $rf from version control or the release zip, then re-run."
    grep -qE "defaultModel:.*\|\|" "$rf" && grep -qE "defaultEffort:.*\|\|" "$rf" \
      || kit_refuse 1 runner-shape-unrecognised "Error: $rf has no defaultModel/defaultEffort fallback of the recognised shape." "Next: restore its 'defaultModel:' and 'defaultEffort:' fallback lines from version control or the release zip, then re-run."
    kit_check_writable "$rf"
  done
}

# kit_set_runners — defaultModel/defaultEffort in both workflow runners. `'…'` is the shape both
# runners already use (ARGS.defaultModel || 'opus'); rewritten as single-quoted JS string literals,
# by LITERAL substring replacement (awk: the kit's floor is git + bash, no perl), never a
# regex — a model id or the line's own quoting needs no escaping this way.
# Each matched line ends "... || '<value>',": the value is everything between the LAST TWO single
# quotes on the line, found from the right so the rule preceding it (ARGS.defaultModel/Effort)
# never has to be re-matched inside the replacement.
kit_set_runners() {
  local rf
  for rf in "${RUNNERS[@]}"; do
    awk -v m="$MODEL" -v e="$EFFORT" -v q="'" '
      function last_quoted_replace(line, val,    n, i, q1, q2) {
        n = length(line)
        q2 = 0
        for (i = n; i >= 1; i--) { if (substr(line, i, 1) == q) { q2 = i; break } }
        if (q2 == 0) return line
        q1 = 0
        for (i = q2 - 1; i >= 1; i--) { if (substr(line, i, 1) == q) { q1 = i; break } }
        if (q1 == 0) return line
        return substr(line, 1, q1) val substr(line, q2)
      }
      {
        if (index($0, "defaultModel:") > 0 && index($0, "ARGS.defaultModel") > 0) $0 = last_quoted_replace($0, m)
        else if (index($0, "defaultEffort:") > 0 && index($0, "ARGS.defaultEffort") > 0) $0 = last_quoted_replace($0, e)
        print
      }
    ' "$rf" > "$rf.new" && mv "$rf.new" "$rf" || kit_write_failed "$rf"
  done
}

# kit_class_removed <class> — succeeds when the class's pin file is optional and absent: the project
# removed that role, so the class is off its ladder by design. Any other missing pin is damage and
# kit_check_pin refuses it.
kit_class_removed() {
  local pin; pin="$(kit_model_class_pin "$1")"
  [ -n "$pin" ] && kit_model_class_optional "$1" && [ ! -e "$AGENTS_DIR/$pin" ]
}

# kit_plan <class>... — the classes to write, in order, in PLANNED; the removed ones in SKIPPED. Every
# ladder row and pin file a planned class will write is checked here, before anything is written.
PLANNED=""; SKIPPED=""
kit_plan() {
  local c pin
  for c in "$@"; do
    if kit_class_removed "$c"; then SKIPPED="$SKIPPED $c"; continue; fi
    kit_check_ladder_row "$(kit_model_class_label "$c")"
    pin="$(kit_model_class_pin "$c")"
    [ -z "$pin" ] || kit_check_pin "$pin"
    PLANNED="$PLANNED $c"
  done
}
# kit_say_skipped — settle each removed class's ladder row, then say what became of it: a row still
# blank goes with the role; a filled row is the owner's record and stays.
# Called only once every refusal check has passed, so the deletion is never half of a refused run.
kit_say_skipped() {
  local c label pin
  for c in $SKIPPED; do
    label="$(kit_model_class_label "$c")"; pin="$(kit_model_class_pin "$c")"
    if LC_ALL=C awk -v want="| **${label}" '{ l = $0 } sub(/^\|[[:space:]]*/, "| ", l) && index(l, want) == 1 && index($0, "`<fill in") > 0 { f = 1 } END { exit !f }' "$LADDER"; then
      LC_ALL=C awk -v want="| **${label}" '{ l = $0 } sub(/^\|[[:space:]]*/, "| ", l) && index(l, want) == 1 && index($0, "`<fill in") > 0 { next } { print }' "$LADDER" > "$LADDER.new" && mv "$LADDER.new" "$LADDER" || kit_write_failed "$LADDER"
      echo "set-models: ${c} skipped — ${pin} was removed from this project, so its blank ladder row was removed."
    else
      echo "set-models: ${c} skipped — ${pin} was removed from this project; its filled ladder row and pin are left as they are (delete the row by hand if the ladder should drop it)."
    fi
  done
}

if [ -n "$CLASS" ]; then
  kit_ladder_has "$CLASS" || {
    avail=""
    for _c in $ALL_CLASSES; do kit_ladder_has "$_c" && avail="$avail $_c"; done
    kit_refuse 1 class-not-in-ladder \
      "Error: '${CLASS}' is not a class this project's ladder declares a row for." \
      "  Classes the ladder currently carries:${avail:-  (none — the ladder is unfilled)}" \
      "Next: re-run with one of the classes listed above ($(basename "$0") --list shows the full mapping). A class the ladder has no row for is the owner's to add: stop and hand off."
  }
  kit_plan "$CLASS"
  kit_say_skipped
  [ -n "$PLANNED" ] || exit 0
  label="$(kit_model_class_label "$CLASS")"
  pin="$(kit_model_class_pin "$CLASS")"
  kit_set_ladder_row "$label"
  if [ -n "$pin" ]; then
    kit_set_pin "$pin"
  else
    echo "set-models: '${CLASS}' has no leaf-worker pin file — ladder row updated only." >&2
  fi
  echo "set-models: ${CLASS} -> model=${MODEL} effort=${EFFORT} (ladder row, and pin file $( [ -n "$pin" ] && echo "$pin" || echo "n/a" ))"
elif [ "$DO_RUNNERS" = true ]; then
  kit_check_runners
  kit_set_runners
  echo "set-models: runner default -> model=${MODEL} effort=${EFFORT} (both workflow runners)"
else
  # THE CARVE-OUT IS STRUCTURAL, NOT A RUNTIME CHECK: a definition with no ladder row has no class key in
  # lib/model-pins.sh's table, so --all's loop over $ALL_CLASSES never reaches its pin file, and no --class
  # name resolves to it. Its pin is edited by hand.
  _in_ladder=""
  for _c in $ALL_CLASSES; do
    kit_ladder_has "$_c" && _in_ladder="$_in_ladder $_c"
  done
  # shellcheck disable=SC2086
  kit_plan $_in_ladder
  kit_check_runners
  for _c in $PLANNED; do
    label="$(kit_model_class_label "$_c")"
    pin="$(kit_model_class_pin "$_c")"
    kit_set_ladder_row "$label"
    [ -z "$pin" ] || kit_set_pin "$pin"
  done
  kit_set_runners
  kit_say_skipped
  echo "set-models: ladder classes set (${PLANNED# }) -> model=${MODEL} effort=${EFFORT}, and the runner default"
fi
