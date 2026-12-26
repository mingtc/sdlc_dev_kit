#!/usr/bin/env bash
# KIT-CLASS: KIT — the non-blocking route to a project's principal. See process/EXTRACTION.md.
# A session that hits a blocking question with no PM/human session watching does not stop to
# wait for an answer — it asks in a way that RETURNS. Contract: `PROJECT.md` § Who answers when
# nobody is watching names the principal and the channel; `.claude/roles/dev.md` § Getting
# blocked and `process/doctrine/orchestration.md` § A.5's unattended corollary both point here.
#
# ./scripts/ask.sh --role <role> "<question>" --default "<working default>" [--decision D-NN] [--card <ID>[:P<n>]]…
# ./scripts/ask.sh --role <role> "<question>" --point "<text>" --default "<default>" [--point … --default …]… [--card <ID>[:P<n>]]…
# ./scripts/ask.sh --split <file>
#
# It, in order:
#   1. writes the question in the channel PROJECT.md declares, a path inside the repository:
#      a directory gets ONE FILE per question, named so it sorts and is unique
#      (dev/questions/<UTC-timestamp>-<role>-ask.md, the name claimed by creating it exclusively, so
#      two asks in one second take two files); a channel that names a file (an earlier kit's form;
#      --split migrates it) has each question appended to it. An absolute or `..` channel, or one that resolves through a symbolic
#      link to a place outside the repository, is refused. Each question carries
#      the asker, the time, the card it parks (if --card named one), the question, the working
#      default, how the answer is recorded (the register entry, if --decision named one; the file
#      itself, if not) and how to answer in this file. In a directory channel the file is v2
#      (process/contracts/ask.md § 5a): its id (the file's stem), its points, and the answer block
#      the principal fills, one `P<n>:` line per point; a file channel gets the v1 form, one
#      `**Answer (...)**` block added at its end. Who lands the answer, and when it counts as reconciled:
#      .claude/roles/orchestrator.md § An answered question is ready work.
#   2. with --decision D-NN naming a WITHDRAWN entry (no current ruling — DECISIONS.md
#      § The THIRD state): records the working default as PROVISIONAL, amending that entry's
#      Ruling field to `WORKING DEFAULT (provisional, asked <date>, <question file>)` (§ The
#      FOURTH state) — the question file's own path, so the register names its record rather
#      than merely promising one exists. With --decision D-NN naming an entry that HAS a
#      standing ruling: that ruling is NEVER touched — it is what work proceeds under until the
#      principal answers, and this call only records the question. With --decision D-NN naming
#      an entry that already holds a WORKING DEFAULT from an earlier ask: that default is left as
#      it is too, the session proceeds under it, and this call's --default is a proposal only.
#      Without --decision, or with
#      an id naming no live entry: records nothing in the register — the question file itself IS
#      where the default is recorded, and the principal answers by filling the answer block at its end (a file
#      channel: by adding one there).
#   3. writes ONE progress record (class=info, actor <role>, `asked=<rule-id-shaped slug>`) so
#      every ask is countable.
#   4. RETURNS 0. The session carries on — under the working default, or under the entry's
#      standing ruling where one exists; nothing here blocks it.
#
# It refuses through kit_refuse — never asking is not a silent success: a required argument
# missing or a second question (exit 2), --role not among the declared roles (exit 1), --card not shaped like a card id
# (exit 2) or naming no card on the board (exit 1), --decision not an id of the declared shape (exit 2),
# a question or default holding a line that starts `**Answer` (exit 1), no principal or channel declared in
# PROJECT.md, an unusable channel, or --role equal to the declared principal (exit 1; the asker
# may not be the seat that answers). Every rule id is in process/contracts/ask.md § 3.
#
# IT DOES NOT COMMIT. The question file and any DECISIONS.md edit are metadata
# (process/MANUAL.md § The code-vs-metadata rule) — commit them direct to the trunk through your
# ordinary git flow, the same way any other metadata-only change lands. (A dispatched leg commits
# through whatever the pack's dispatch site names.)
#
# Options:
#   --role <role>        who is asking — one of this project's declared roles, and not the
#                         declared principal (PROJECT.md `principal:`). Required.
#   --default "<text>"   the working default to proceed under. Required: once for the question, or
#                         once after each --point for that point (then not before the first).
#   --decision <D-NN>    the requirements/DECISIONS.md entry this question could overturn (an id of the
#                         shape REGISTERS declares for it). Optional; without it the question file alone carries the default.
#   --point "<text>"     one point the answer rules on its own, P1, P2, … in order; each takes the
#                         --default after it. Optional and repeatable; with none the question is
#                         one point, P1. Needs a directory channel.
#   --card <ID>[:P<n>]   a card this question parks (a card in `blocked/` on it, or about to be),
#                         on point P<n>, or on every point without it: recorded in the question file
#                         so a later reader can tie the answer to the card. Optional and repeatable,
#                         each card once; a question that parks no card is legal. Name the question
#                         file in the move's `--note` too.
#   --split <file>       alone: writes each `# Question from` block of <file> (a one-file channel, or a
#                         file holding several questions) to a file of its own in the directory channel
#                         (else <file without .md>/), places no answer, prints each answer block verbatim
#                         with the file it follows, and leaves <file> as it is (process/contracts/ask.md § 5a).
#   -h, --help            this text.
#
# The question, quoted, is the one required positional argument.
#
# Example:
#   ./scripts/ask.sh --role Dev "Lift D-009 so the tool folder can write the shared drop?" \
#     --default "Hold: write nothing to the shared folder; a person still does it by hand." \
#     --decision D-009
#
#   The `--role` value above IS AN EXAMPLE VALUE: this tree accepts the set rendered by
#   scripts/lib/role-set.sh (process/EXTRACTION.md § 2.4). Substitute one of yours.

set -uo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/usage.sh
. "$SCRIPT_DIR/lib/usage.sh"
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# shellcheck source=lib/pm-field.sh
. "$SCRIPT_DIR/lib/pm-field.sh"
# shellcheck source=lib/role-set.sh
[ -r "$SCRIPT_DIR/lib/role-set.sh" ] && . "$SCRIPT_DIR/lib/role-set.sh"
# shellcheck source=lib/decision-register.sh
. "$SCRIPT_DIR/lib/decision-register.sh"
# shellcheck source=lib/card-field.sh
. "$SCRIPT_DIR/lib/card-field.sh"

usage() { kit_usage "${BASH_SOURCE[0]}"; }   # the path is an ARGUMENT — see lib/usage.sh
# A usage request always succeeds, in any position, before any argument is interpreted
# (issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done

need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"

# ── --split <file>: one file per `# Question from` block of a one-file channel, or of a file that holds several
#    questions (process/contracts/ask.md § 5a). An answer is never placed: at the end of a shared file it cannot be
#    tied to one question with certainty, so each is printed verbatim with the file of the block it follows, for
#    the principal to attach. The source is left as it is; nothing here deletes or edits it.
_split=""
for _a in "$@"; do [ "$_a" != --split ] || _split=1; done
if [ -n "$_split" ]; then
  [ "$#" -eq 2 ] && [ "$1" = --split ] || kit_refuse 2 ask-split-alone \
    "Error: --split takes one file and nothing else; it asks no question. Nothing was written." \
    "Next: re-run as ./scripts/ask.sh --split <file>, and ask any question in a call of its own."
  SRC="$2"
  case "$SRC" in /*) : ;; *) SRC="$PWD/$SRC" ;; esac
  [ -f "$SRC" ] && [ -r "$SRC" ] && [ ! -L "$SRC" ] || kit_refuse 1 ask-split-no-file \
    "Error: --split $2: no such readable file (a symbolic link is not followed). Nothing was written." \
    "Next: name the question file to split, as a path inside the repository (the channel line in PROJECT.md names a one-file channel), then re-run."
  SRC="$(cd "$(dirname "$SRC")" && pwd -P)/$(basename "$SRC")"
  case "$SRC" in "$ROOT"/*) : ;; *) kit_refuse 1 ask-split-outside \
    "Error: --split $2 is outside the repository; question files live in its channel. Nothing was written." \
    "Next: name a question file inside the repository, then re-run." ;; esac
  SREL="${SRC#"$ROOT"/}"
  # The blocks: `<start> <end> <answer start or 0>` per `# Question from` line. An answer is the first line opening `**Answer` after the block's own
  # `**To answer:**` line, to the block's end.
  BLOCKS="$(tr -d '\r' < "$SRC" | awk '
    function out() { if (st) print st, NR - 1, a }
    /^# Question from / { out(); st = NR; ta = 0; a = 0; next }
    st && /^\*\*To answer:\*\*/ { ta = 1; next }
    st && ta && !a && /^\*\*Answer/ { a = NR }
    END { NR = NR + 1; out() }')"
  [ -n "$BLOCKS" ] || kit_refuse 1 ask-split-no-question \
    "Error: $SREL holds no '# Question from' line, the heading ask.sh writes each question under, so there is nothing to split. Nothing was written." \
    "Next: name the file that holds the questions (the one-file channel PROJECT.md declares, or a question file holding several), then re-run."
  # Where the files go: the declared channel when it is a directory, else a directory named after the file.
  _ch="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$ROOT/PROJECT.md" 2>/dev/null)"
  DEST=""
  if [ -n "$_ch" ] && ! kit_pm_blank "$_ch"; then DEST="$(kit_pm_channel_dir "$ROOT" "$(kit_pm_channel_token "$_ch")" 2>/dev/null)" || DEST=""; fi
  [ -n "$DEST" ] || DEST="${SREL%.md}"
  mkdir -p "$ROOT/$DEST" 2>/dev/null && [ -w "$ROOT/$DEST" ] || kit_refuse 1 ask-write-failed \
    "Error: could not create or write $DEST/, where the split files go. Nothing was written." \
    "Next: make $DEST/ creatable and writable, then re-run."
  _txt="$(tr -d '\r' < "$SRC"; printf x)"; _txt="${_txt%x}"
  _nb=0; _na=0; _made=""; _answers=""
  while read -r _s _e _an; do
    [ -n "$_s" ] || continue
    _nb=$((_nb + 1))
    _hd="$(printf '%s' "$_txt" | sed -n "${_s}p")"
    _ts="$(printf '%s\n' "$_hd" | sed -n 's/^# Question from .*, \([0-9]\{4\}-[0-9][0-9]-[0-9][0-9]T[0-9]\{6\}Z\)[[:space:]]*$/\1/p')"
    _ro="$(printf '%s\n' "$_hd" | sed -n 's/^# Question from \(.*\), [0-9]\{4\}-[0-9][0-9]-[0-9][0-9]T[0-9]\{6\}Z[[:space:]]*$/\1/p')"
    [ -n "$_ts" ] || _ts="$(date -u +%Y-%m-%dT%H%M%SZ)"
    [ -n "$_ro" ] || _ro="split"
    _sr="$(printf '%s' "$_ro" | tr -c 'A-Za-z0-9' '-')"
    _qe="$_e"; [ "$_an" -eq 0 ] || _qe=$((_an - 1))
    _n=1; _qf="$ROOT/$DEST/${_ts}-${_sr}-ask.md"
    until ( set -C; : > "$_qf" ) 2>/dev/null; do
      _n=$((_n + 1))
      [ "$_n" -le 1000 ] || kit_refuse 1 ask-write-failed "Error: could not claim a file name in $DEST/ for block $_nb of $SREL." \
        "Next: check that $DEST/ is writable; the files already written are listed above ($_made), and $SREL is unchanged."
      _qf="$ROOT/$DEST/${_ts}-${_sr}-${_n}-ask.md"
    done
    # the block without its answer, and without the blank lines that ended it
    printf '%s' "$_txt" | sed -n "${_s},${_qe}p" | awk '{ l[NR] = $0 } END { n = NR; while (n > 0 && l[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print l[i] }' > "$_qf" \
      || kit_refuse 1 ask-write-failed "Error: could not write $_qf." "Next: check that $DEST/ is writable and the disk has room; $SREL is unchanged."
    _qrel="${_qf#"$ROOT"/}"
    _made="${_made:+$_made }$_qrel"
    echo "ask.sh: question $_nb of $SREL written to $_qrel"
    if [ "$_an" -ne 0 ]; then
      _na=$((_na + 1))
      _answers="${_answers}--- answer $_na: it follows question $_nb, now $_qrel ---"$'\n'"$(printf '%s' "$_txt" | sed -n "${_an},${_e}p" | awk '{ l[NR] = $0 } END { n = NR; while (n > 0 && l[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print l[i] }')"$'\n'"--- end of answer $_na ---"$'\n'
    fi
  done <<SPLIT_EOF
$BLOCKS
SPLIT_EOF
  echo "ask.sh: $_nb question(s) of $SREL split into $DEST/; $SREL is unchanged."
  if [ "$_na" -gt 0 ]; then
    echo "ask.sh: $_na answer block(s) found and placed in NO file: an answer at the end of a shared file follows the question asked before it, which is not always the one it answers. Each, verbatim:"
    printf '%s' "$_answers"
  fi
  _reg="$ROOT/requirements/DECISIONS.md"
  if [ -f "$_reg" ] && grep -qF -- "$SREL" "$_reg" 2>/dev/null; then
    echo "ask.sh: requirements/DECISIONS.md cites $SREL; once its answers are attached, the PM-hat leg re-cites each new file the entry rests on, so the citation survives the source's removal."
  fi
  # kit-route: git rm => the operator's act, named so on this line
  echo "Next: attach each answer above to the end of the file it answers (land it with scripts/register-commit.sh), then git rm $(kit_psq "$SREL") (the operator's act, as this migration is); where $SREL was the channel, the project's owner declares $DEST/ in PROJECT.md (\"Their channel\": $DEST/, one file per question)."
  exit 0
fi

ROLE=""; DEFAULT_TXT=""; DECISION=""; QUESTION=""; CARD=""
POINTS=(); PDEFS=(); CARDS=(); DEFAULT_TWICE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --role)     need_val "$@"; ROLE="$2"; shift 2 ;;
    --default)  need_val "$@"
                # before the first --point it is the question's; after one, that point's
                if [ "${#POINTS[@]}" -eq 0 ]; then DEFAULT_TXT="$2"
                else
                  _pl=$(( ${#POINTS[@]} - 1 ))
                  [ -z "${PDEFS[$_pl]}" ] || DEFAULT_TWICE="P$(( _pl + 1 ))"
                  PDEFS[$_pl]="$2"
                fi
                shift 2 ;;
    --point)    need_val "$@"; POINTS[${#POINTS[@]}]="$2"; PDEFS[${#PDEFS[@]}]=""; shift 2 ;;
    --decision) need_val "$@"; DECISION="$2"; shift 2 ;;
    --card)     need_val "$@"; CARDS[${#CARDS[@]}]="$2"; shift 2 ;;
    -*) kit_refuse 2 ask-unknown-option "Error: unknown option: $1" "Next: run $(basename "$0") --help, then re-run with one of the options it lists." ;;
    *)
      if [ -z "$QUESTION" ]; then QUESTION="$1"; shift
      else kit_refuse 2 ask-unexpected-argument "Error: unexpected argument: $1" "Next: quote the question as ONE argument, e.g. ./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\"."; fi
      ;;
  esac
done

[ -n "$ROLE" ] || kit_refuse 2 ask-no-role \
  "Error: no --role <role>: who is asking?" \
  "Next: re-run with --role <role> naming the seat that is asking — one of this project's declared roles ($(basename "$0") --help)."
[ -n "$QUESTION" ] || kit_refuse 2 ask-no-question \
  "Error: no question given." \
  "Next: re-run with the question as a quoted argument, e.g. ./scripts/ask.sh --role <role> \"<question>\" --default \"<working default>\"."
NPOINTS="${#POINTS[@]}"
if [ "$NPOINTS" -gt 0 ]; then
  # THE POINTS (process/contracts/ask.md § 5a): one line each in the file, so one line each here, and each with the default the session proceeds under for it.
  [ -z "$DEFAULT_TXT" ] || kit_refuse 2 ask-default-not-per-point \
    "Error: a --default comes before the first --point. With points, each --default belongs to the --point before it, so this one would be no point's. Nothing was written." \
    "Next: put each --default right after its --point (--point \"<text>\" --default \"<default>\"), then re-run."
  [ -z "$DEFAULT_TWICE" ] || kit_refuse 2 ask-default-not-per-point \
    "Error: $DEFAULT_TWICE has two --default values; a point has one. Nothing was written." \
    "Next: give each --point exactly one --default after it, then re-run."
  _i=0
  while [ "$_i" -lt "$NPOINTS" ]; do
    case "${POINTS[$_i]}${PDEFS[$_i]}" in *$'\n'*|*$'\r'*) kit_refuse 2 ask-point-multiline \
      "Error: P$((_i + 1)) or its --default holds a line break; a point is one line in the question file. Nothing was written." \
      "Next: put each point and its default on one line (or ask the longer part as the question itself), then re-run." ;; esac
    [ -n "${PDEFS[$_i]}" ] || kit_refuse 2 ask-point-no-default \
      "Error: P$((_i + 1)) (\"${POINTS[$_i]}\") has no --default: what does the session proceed under for it while it waits?" \
      "Next: put --default \"<working default>\" right after that --point, then re-run."
    _i=$((_i + 1))
  done
  [ "$NPOINTS" -lt 2 ] || [ -z "$DECISION" ] || kit_refuse 2 ask-decision-with-points \
    "Error: --decision with $NPOINTS points: the register entry takes ONE working default, and this question has one per point. Nothing was written." \
    "Next: ask the point that entry rules as a question of its own with --decision, and the rest without it; or leave --decision off."
  [ "$NPOINTS" -ne 1 ] || DEFAULT_TXT="${PDEFS[0]}"
fi
[ "$NPOINTS" -gt 0 ] || [ -n "$DEFAULT_TXT" ] || kit_refuse 2 ask-no-default \
  "Error: no --default \"<working default>\": what does the session proceed under while it waits?" \
  "Next: re-run with --default \"<what this session proceeds under while it waits>\"." \
  "      A question with no working default is a blocked session, not an ask: if nothing can be done under any default, stop and hand off with the question in your report."

# A QUESTION MUST NOT CARRY A LINE THAT OPENS `**Answer`: in a question file that line is the principal's answer block. The reader counts an answer only after the
# file's own `**To answer:**` line, so such a line is no answer to it, but a human reading the file, or a later reader that counts by line alone, would take it for one.
# Nothing here knows who wrote an answer block; refusing the one shape a question can forge is all this script can do (process/contracts/ask.md § 2).
for _txt in "$QUESTION" "$DEFAULT_TXT" ${POINTS[@]+"${POINTS[@]}"} ${PDEFS[@]+"${PDEFS[@]}"}; do
  if grep -qE '^[[:space:]]*\*\*Answer' <<< "$_txt"; then
    kit_refuse 1 ask-answer-line-in-question \
      "Error: the question or the --default holds a line that starts '**Answer'. In a question file that line is the principal's answer block, and a question must not carry one. Nothing was written." \
      "Next: reword it so no line starts '**Answer' (quote the line with a leading '> ', or drop the bold), then re-run."
  fi
done
# NOR A LINE OF THE FILE'S OWN FORMAT: the reader takes the FIRST `**Points:**` list and `**Question id:**`, and the gate every `**Parks card:**` line above `**Question:**`
# (process/contracts/ask.md § 5a), and each `# Question from` heading opens a question, so a question that carried one would be read as the file's own points, id, parked card or second question.
for _txt in "$QUESTION" "$DEFAULT_TXT"; do
  if grep -qE '^[[:space:]]*(\*\*Points:\*\*|- \*\*P[0-9]+:\*\*|\*\*Question id:\*\*|\*\*Parks card:\*\*|# Question from)' <<< "$_txt"; then
    kit_refuse 1 ask-format-line-in-question \
      "Error: the question or the --default holds a line that starts '**Points:**', '- **P<n>:**', '**Question id:**', '**Parks card:**' or '# Question from'. Those lines are the question file's own format, and a reader would take this one for the file's. Nothing was written." \
      "Next: reword it so no line starts so (quote the line with a leading '> ', or drop the bold); give points with --point and parked cards with --card, then re-run."
  fi
done

# THE DECISION, when named, is an id of the shape the project's REGISTERS declares for requirements/DECISIONS.md (check-board.sh, read by
# lib/decision-register.sh: the one declaration, never re-typed here). Letters, a hyphen and digits is the fallback only where that declaration cannot
# be read. It reaches two patterns below (the heading grep and the awk that amends a withdrawn entry's Ruling line), so a space, a newline or a regex
# character outside its shape would match other headings or none; its regex characters are escaped before it is used as a pattern.
DECISION_RE=""
if [ -n "$DECISION" ]; then
  _dec_shape=""
  if command -v kit_registers_declared >/dev/null 2>&1; then
    _dec_shape="$(kit_registers_declared "$SCRIPT_DIR/check-board.sh" 2>/dev/null | LC_ALL=C awk 'index($0, "requirements/DECISIONS.md|") == 1 { sub(/^[^|]*\|[^|]*\|/, ""); print; exit }')" || _dec_shape=""
  fi
  [ -n "$_dec_shape" ] || _dec_shape='[A-Za-z][A-Za-z0-9]*-[0-9]+'
  _dec_ok=0
  case "$DECISION" in *[[:space:]]*) : ;; *) [[ "$DECISION" =~ ^(${_dec_shape})$ ]] && _dec_ok=1 ;; esac
  [ "$_dec_ok" -eq 1 ] || kit_refuse 2 ask-decision-malformed \
    "Error: --decision is not a decision id of the shape this project declares ($_dec_shape; e.g. D-009). Nothing was written." \
    "Next: re-run with --decision set to the id of the requirements/DECISIONS.md entry this question could overturn (grep '^### ' requirements/DECISIONS.md), or leave --decision off."
  DECISION_RE="$(printf '%s' "$DECISION" | sed 's#[][\.*^$+?(){}|/]#\\&#g')"
fi

# THE PARKED CARD, when named, is an id shaped like a card's (`<PREFIX>-N`, or a slice's
# `<PREFIX>-N-sM`) and a card file the board holds: in the working tree, or in the board mover's
# worktree, which can be ahead of this checkout. A file's id is read by lib/card-field.sh's
# kit_card_id_of_path, at any depth under progress/ (a slice sits a column below its parent's tree).
# --card is repeatable, each `<ID>` or `<ID>:P<n>` (the point it parks on; none parks on every point), and each card once.
CARD_IDS=(); CARD_PTS=(); ANY_CARD_PT=""
for _cv in ${CARDS[@]+"${CARDS[@]}"}; do
  _cid="${_cv%%:*}"; _cpt=""
  case "$_cv" in *:*) _cpt="${_cv#*:}" ;; esac
  _cok=0
  if [[ "$_cid" =~ ^[A-Za-z][A-Za-z0-9]*-[0-9]+(-s[0-9]+)?$ ]]; then
    if [ "$_cid" = "$_cv" ] || [[ "$_cpt" =~ ^P[0-9]+$ ]]; then _cok=1; fi
  fi
  [ "$_cok" -eq 1 ] || kit_refuse 2 ask-card-malformed \
    "Error: --card $_cv is not a card id (<PREFIX>-N, or <PREFIX>-N-sM for a slice), optionally with the point it parks on (<ID>:P<n>)." \
    "Next: re-run with --card set to the id of the card this question parks (ls progress/*/), with :P<n> to park it on one point, or leave --card off when the question parks no card."
  _j=0
  while [ "$_j" -lt "${#CARD_IDS[@]}" ]; do
    [ "${CARD_IDS[$_j]}" != "$_cid" ] || kit_refuse 2 ask-card-repeated \
      "Error: --card names $_cid twice. A card is named once: with :P<n> for the one point it parks on, or without for every point. Nothing was written." \
      "Next: re-run with one --card for $_cid."
    _j=$((_j + 1))
  done
  if [ -n "$_cpt" ]; then
    _cn="${_cpt#P}"; _np="$NPOINTS"; [ "$_np" -gt 0 ] || _np=1
    { [ "$_cn" -ge 1 ] && [ "$_cn" -le "$_np" ]; } 2>/dev/null || kit_refuse 2 ask-card-point-unknown \
      "Error: --card $_cv parks $_cid on $_cpt, and this question has $( [ "$NPOINTS" -gt 0 ] && echo "$NPOINTS points (P1-P$NPOINTS)" || echo "one point (P1)" ). Nothing was written." \
      "Next: name a point the question lists (each --point is P1, P2, … in order), or leave :P<n> off to park the card on every point."
    ANY_CARD_PT=1; _cpt="P$((10#$_cn))"
  fi
  CARD_IDS[${#CARD_IDS[@]}]="$_cid"; CARD_PTS[${#CARD_PTS[@]}]="$_cpt"
done
for CARD in ${CARD_IDS[@]+"${CARD_IDS[@]}"}; do
  [[ "$CARD" =~ ^[A-Za-z][A-Za-z0-9]*-[0-9]+(-s[0-9]+)?$ ]] || kit_refuse 2 ask-card-malformed \
    "Error: --card $CARD is not a card id (<PREFIX>-N, or <PREFIX>-N-sM for a slice)." \
    "Next: re-run with --card set to the id of the card this question parks (ls progress/*/), or leave --card off when the question parks no card."
  _card_found=0
  for _cb in "$ROOT" "$ROOT/.kanban-wt"; do
    [ -d "$_cb/progress" ] || continue
    while IFS= read -r _cf; do
      [ "$(kit_card_id_of_path "$_cf")" = "$CARD" ] && { _card_found=1; break; }
    done <<CARD_FILES_EOF
$(cd "$_cb" && find -H progress -type f -name "$CARD*.md" 2>/dev/null)
CARD_FILES_EOF
    [ "$_card_found" -eq 1 ] && break
  done
  [ "$_card_found" -eq 1 ] || kit_refuse 1 ask-card-not-found \
    "Error: --card $CARD names no card under progress/ in this checkout." \
    "Next: check the id (ls progress/*/), pull the trunk if the card is newer than this checkout, then re-run; or leave --card off when the question parks no card."
done

# THE ROLE'S SHAPE, checked the same way an operator-supplied role is checked everywhere else
# (lib/role-set.sh's own doc). An unreadable set is a named ACCEPT of membership, never a refusal
# — this library must not fabricate a role set the project never declared.
if command -v kit_role_set >/dev/null 2>&1; then
  _set="$(kit_role_set "$ROOT" 2>/dev/null || true)"
  if [ -n "$_set" ] && command -v kit_role_member >/dev/null 2>&1 && ! kit_role_member "$_set" "$ROLE"; then
    kit_refuse 1 ask-role-not-declared \
      "Error: --role $ROLE is not one of this project's declared roles ($_set)." \
      "Next: re-run with --role set to one of the declared roles above. The set is the project's declaration (process/EXTRACTION.md § 2.4 locates it) and the owner's to change: if no declared role fits, stop and hand off."
  fi
fi

# ── THE PRINCIPAL AND THE CHANNEL — read from PROJECT.md, never guessed. ──────
PM="$ROOT/PROJECT.md"
[ -f "$PM" ] || kit_refuse 1 ask-no-project-md \
  "Error: no PROJECT.md at $ROOT — the principal and channel are declared there." \
  "Next: run this from the project root, where PROJECT.md lives. A project with no PROJECT.md has declared no principal and no channel: stop and hand off — the owner declares them (PROJECT.md § Who answers when nobody is watching)."

# One line each: `**label:**` or `` `label:` ``, then its value — read by lib/pm-field.sh's
# kit_pm_field, the ONE reader check-board.sh's [g2d] arm shares: the backtick-delimited span the
# value opens with, if it opens with one, else the rest of the line with Markdown emphasis and
# surrounding whitespace stripped (a bare fill, with no backticks, is not unfilled). Blankness
# itself is judged by the same file's kit_pm_blank, so this and [g2d] can never disagree.
PRINCIPAL_LINE="$(kit_pm_field '`principal:`' "$PM")"
CHANNEL_LINE="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$PM")"

if kit_pm_blank "$PRINCIPAL_LINE"; then
  kit_refuse 1 ask-no-principal \
    "Error: PROJECT.md names no principal — § Who answers when nobody is watching's \`principal:\` line is missing or unfilled." \
    "Next: the project's owner fills that line (a name/role, or \"nobody: ...\"), then re-run. A principal named by the asker is not a declaration: if you are not the owner, stop and hand off, naming this refusal."
fi
if kit_pm_blank "$CHANNEL_LINE"; then
  kit_refuse 1 ask-no-channel \
    "Error: PROJECT.md names no channel for the principal's questions — § Who answers when nobody is watching's \"Their channel\" line is missing or unfilled." \
    "Next: the project's owner fills that line (a directory inside the repository, one file per question: - **Their channel:** \`dev/questions/\`), then re-run. A channel named by the asker is not a declaration: if you are not the owner, stop and hand off, naming this refusal."
fi

# THE ASKER MAY NOT BE THE PRINCIPAL: the non-blocking route exists for a question with no
# PM/human session watching; if the declared principal IS the hat this session is wearing, an
# "ask" would resolve to the asker answering itself under a different hat.
# The principal line is prose a person wrote ("a name or role"), so the role is compared with each part of
# it: the text between punctuation (a comma, a parenthesis, a slash, `&`, `+`, a spaced or long dash, a backtick, a quote)
# or the words "and" and "or",
# lower-cased, Markdown emphasis, a leading article and a trailing "role"/"seat"/"hat" dropped. "the PM role",
# "PM, Sam", "PM and Sam", "Sam (PM)" and "Sam, the `PM`" all name the PM seat; a line that opens with
# "nobody", "no one" or "none" names none, and neither does what follows a "not" ("PM (not Dev, QA)").
_ask_parts() {
  printf '%s\n' "$1" | tr 'A-Z' 'a-z' | tr -d '*' | awk '{
    gsub(/[][,;:()`"\/|&+]|[.]([ \t]|$)|[ \t]-+[ \t]|–|—|“|”|‘|’/, "\n"); gsub(/[ \t\n](and|or)[ \t]/, "\n"); n = split($0, p, "\n")
    for (i = 1; i <= n; i++) {
      sub(/^[ \t]+/, "", p[i]); sub(/[ \t]+$/, "", p[i]); sub(/^(the|a|an)[ \t]+/, "", p[i]); sub(/[ \t]+(role|seat|hat)$/, "", p[i])
      if (p[i] == "") continue
      if (p[i] ~ /^not( |$)/ || (!any && p[i] ~ /^(nobody|no one|none)( |$)/)) exit
      any = 1; print p[i]
    }
  }'
}
ROLE_CMP="$(printf '%s' "$ROLE" | tr 'A-Z' 'a-z')"
case $'\n'"$(_ask_parts "$PRINCIPAL_LINE")"$'\n' in *$'\n'"$ROLE_CMP"$'\n'*)
  kit_refuse 1 ask-role-is-principal \
    "Error: --role $ROLE is named on this project's \`principal:\` line (§ Who answers when nobody is watching), which names the seat that wakes to answer, not the one asking." \
    "Next: if you ask from another seat, re-run with --role naming it. If that line only mentions $ROLE in a remark, the project's OWNER cuts the remark (the line holds who answers and nothing else); that edit is never yours: stop and hand off, naming this refusal. If yours IS the principal's seat, put the question in your report to anyone else the line names; if it names nobody else, decide it yourself and record the ruling in requirements/DECISIONS.md, or stop and hand off to a human." ;;
esac

# The channel line is prose; lib/pm-field.sh's kit_pm_channel_token reads the path out of it (the
# same reader check-board.sh's answered-question arm uses), and never guesses one: a line that names
# no path, or two, is refused. kit_pm_channel_class says what the path is: a directory, a FILE to append to
# (an earlier kit's form, which PROJECT.md no longer offers), or nothing that can be read as either.
CHANNEL_TOKEN="$(kit_pm_channel_token "$CHANNEL_LINE")"

# The channel is a path INSIDE the repository: an absolute one would be re-rooted under it, and a
# `..` one would write beside it. Neither is what the line meant.
_rc=0; _why="$(kit_pm_channel_dir "$ROOT" "$CHANNEL_TOKEN")" || _rc=$?
case "$_rc" in
  0) CHANNEL_DIR="$ROOT/$_why"; CHANNEL_IS_DIR=1 ;;
  2) CHANNEL_DIR="$ROOT/$(dirname "$CHANNEL_TOKEN")"; CHANNEL_IS_DIR=0 ;;
  *) kit_refuse 1 ask-channel-unusable \
       "Error: $_why." \
       "Next: the project's owner rewrites PROJECT.md's \"Their channel\" line so that it opens with one repo-relative directory ending in a slash, any remark after it: - **Their channel:** \`dev/questions/\`, one file per question. Then re-run. Nothing was written; if you are not the owner, stop and hand off." ;;
esac

# The check above is on the WORDS of the path. A component that is a symbolic link can still carry the
# question out of the tree, so the deepest component that exists is resolved before anything is created,
# and a channel FILE that is itself a link is refused: neither is followed.
_anc="$CHANNEL_DIR"
until [ -e "$_anc" ] || [ -L "$_anc" ]; do _anc="$(dirname "$_anc")"; done
_real="$(cd "$_anc" 2>/dev/null && pwd -P)" || _real=""
_link_why=""
case "$_real" in
  "$ROOT"|"$ROOT"/*) : ;;
  *) _link_why="the declared channel ($CHANNEL_TOKEN) resolves through a symbolic link to ${_real:-nowhere that exists}, outside the repository" ;;
esac
if [ -z "$_link_why" ] && [ "$CHANNEL_IS_DIR" -eq 0 ] && [ -L "$ROOT/$CHANNEL_TOKEN" ]; then
  _link_why="the declared channel file ($CHANNEL_TOKEN) is a symbolic link, and a question appended to it would land wherever it points"
fi
[ -z "$_link_why" ] || kit_refuse 1 ask-channel-unusable \
  "Error: $_link_why." \
  "Next: the project's owner corrects PROJECT.md's \"Their channel\" line to a path whose every component is a real directory inside the repository (or a real file, not a link), then re-run. Nothing was written; if you are not the owner, stop and hand off."

# A FILE THAT IS NOT A QUESTION FILE IS NEVER APPENDED TO: it holds a question ask.sh wrote, or nothing but blank
# lines, headings and one-line comments.
if [ "$CHANNEL_IS_DIR" -eq 0 ] && [ -e "$ROOT/$CHANNEL_TOKEN" ] && ! grep -q '^# Question from ' "$ROOT/$CHANNEL_TOKEN" 2>/dev/null \
   && { [ ! -f "$ROOT/$CHANNEL_TOKEN" ] || grep -qvE '^[[:space:]]*(#+[[:space:]].*|<!--.*-->[[:space:]]*)?$' "$ROOT/$CHANNEL_TOKEN" 2>/dev/null; }; then
  kit_refuse 1 ask-channel-unusable \
    "Error: the declared channel ($CHANNEL_TOKEN) is a file that holds no question, so a question appended to it would land in something else." \
    "Next: the project's owner rewrites PROJECT.md's \"Their channel\" line so that it opens with a directory ending in a slash: - **Their channel:** \`dev/questions/\`, one file per question. Then re-run. Nothing was written; if you are not the owner, stop and hand off."
fi

if ! mkdir -p "$CHANNEL_DIR" 2>/dev/null || [ ! -w "$CHANNEL_DIR" ]; then
  kit_refuse 1 ask-channel-unusable \
    "Error: the declared channel ($CHANNEL_TOKEN → $CHANNEL_DIR) cannot be created or is not writable." \
    "Next: make ${CHANNEL_DIR} creatable and writable (its permissions, its parent directory), then re-run. If the channel line names the wrong place, the project's owner corrects PROJECT.md's \"Their channel\" line; otherwise stop and hand off."
fi

# A ONE-FILE CHANNEL STAYS v1: a reader takes a file's FIRST id and its LAST answer block, and every question there is appended to one file, so points and the
# answer block of § 5a cannot be tied to one question in it (no ruling is read from such a channel either).
if [ "$CHANNEL_IS_DIR" -eq 0 ] && { [ "$NPOINTS" -gt 0 ] || [ -n "$ANY_CARD_PT" ]; }; then
  kit_refuse 1 ask-points-need-directory \
    "Error: --point and --card <ID>:P<n> need a directory channel, and the channel PROJECT.md declares ($CHANNEL_TOKEN) is one file: a question there is appended to it, so its points and answer block cannot be tied to it. Nothing was written." \
    "Next: ask it as one question without --point or :P<n>; or the project's owner declares a directory channel in PROJECT.md (\"Their channel\": dev/questions/, one file per question), then re-run."
fi

TS="$(date -u +%Y-%m-%dT%H%M%SZ)"
SAFE_ROLE="$(printf '%s' "$ROLE" | tr -c 'A-Za-z0-9' '-')"
if [ "$CHANNEL_IS_DIR" -eq 1 ]; then
  # One file per question: the name is CLAIMED by creating it exclusively, so two asks in the same
  # second cannot both take it; the loser takes the next free suffix.
  _n=1; QFILE="$CHANNEL_DIR/${TS}-${SAFE_ROLE}-ask.md"
  until ( set -C; : > "$QFILE" ) 2>/dev/null; do
    _n=$((_n + 1))
    [ "$_n" -le 1000 ] || kit_refuse 1 ask-write-failed \
      "Error: could not claim a question file name in $CHANNEL_DIR." \
      "Next: check that the channel's directory is writable and holds no thousand files of this second, then re-run. If it still fails, stop and hand off with the question in your report."
    QFILE="$CHANNEL_DIR/${TS}-${SAFE_ROLE}-${_n}-ask.md"
  done
else
  QFILE="$ROOT/$CHANNEL_TOKEN"
fi
# CHANNEL-RELATIVE: the pointer § The FOURTH state's Ruling line carries, so the register names
# the record rather than merely promising one exists somewhere.
QREL="${QFILE#"$ROOT"/}"

# ── READ THE REGISTER'S STATE FIRST, BEFORE WRITING ANYTHING — the question file's own "how
#    the answer is recorded" text depends on it, and a STANDING RULING is never touched: it is
#    what work proceeds under until the principal answers. Overwriting it would let a question
#    provisionally grant its own premise just by being asked ("may I lift D-009?" must not itself
#    lift D-009). Only an entry with NO current ruling — the register's
#    WITHDRAWN state, § The THIRD state — has anywhere for a working default to go.
DEC="$ROOT/requirements/DECISIONS.md"
DECISION_STATE="none"        # none | withdrawn | provisional | standing
CUR_RULING=""
if [ -n "$DECISION" ] && [ -f "$DEC" ] && grep -qE "^### ${DECISION_RE}( |—|$)" "$DEC" 2>/dev/null; then
  CUR_RULING="$(KIT_ASK_ID="$DECISION_RE" awk '
    BEGIN { id = ENVIRON["KIT_ASK_ID"] }
    /^### / { in_entry = ($0 ~ ("^### " id "( |—|$)")) }
    in_entry && /^\*\*Ruling\.\*\*/ { sub(/^\*\*Ruling\.\*\* /, ""); print; exit }
  ' "$DEC")"
  case "$(kit_ruling_state "$CUR_RULING")" in
    WITHDRAWN) DECISION_STATE="withdrawn" ;;
    "WORKING DEFAULT") DECISION_STATE="provisional" ;;
    *)         DECISION_STATE="standing" ;;
  esac
fi

# How the answer is recorded, and what the question file itself says — three distinct cases.
TODAY="$(date -u +%Y-%m-%d)"
case "$DECISION_STATE" in
  withdrawn)
    ANSWER_ROUTE="requirements/DECISIONS.md, entry $DECISION — was WITHDRAWN (no current ruling); this call gives it a WORKING DEFAULT (provisional, asked $TODAY, $QREL)"
    ;;
  provisional)
    ANSWER_ROUTE="requirements/DECISIONS.md, entry $DECISION — already holds a WORKING DEFAULT (provisional) from an earlier ask, left untouched; that is what this session proceeds under until the principal answers, and the default given here is a proposal only"
    ;;
  standing)
    ANSWER_ROUTE="requirements/DECISIONS.md, entry $DECISION — HAS A STANDING RULING, left untouched. That ruling is what this session proceeds under, not the working default; the principal answers whether to change it"
    ;;
  *)
    if [ -n "$DECISION" ]; then
      ANSWER_ROUTE="--decision $DECISION does not name a live entry in requirements/DECISIONS.md (no '### $DECISION' heading) — this file is where the default is recorded instead"
    else
      ANSWER_ROUTE="this file — the principal (or whoever answers on their behalf) answers in it as its \`To answer:\` line says; the file is never cleared, and a register line naming its path, written at or after the answer, records it"
    fi
    ;;
esac

ADOPTS="the working default above"
[ "$NPOINTS" -lt 2 ] || ADOPTS="that point's default"
[ "$DECISION_STATE" != "provisional" ] || ADOPTS="the entry's existing working default (the default above is a proposal only)"
# v2 (process/contracts/ask.md § 5a) in a directory channel: the id is the file's stem, and the answer block is written here for the principal to fill.
QID=""; [ "$CHANNEL_IS_DIR" -eq 0 ] || QID="$(basename "$QFILE" .md)"
{
  printf '# Question from %s, %s\n\n' "$ROLE" "$TS"
  [ -z "$QID" ] || printf '**Question id:** %s\n' "$QID"
  printf '**Asker:** %s\n' "$ROLE"
  printf '**Time:** %s\n' "$TS"
  _j=0
  while [ "$_j" -lt "${#CARD_IDS[@]}" ]; do
    printf '**Parks card:** %s%s\n' "${CARD_IDS[$_j]}" "${CARD_PTS[$_j]:+ (${CARD_PTS[$_j]})}"
    _j=$((_j + 1))
  done
  printf '**Question:** %s\n\n' "$QUESTION"
  if [ "$NPOINTS" -gt 1 ]; then
    printf '**Points:**\n'
    _j=0
    while [ "$_j" -lt "$NPOINTS" ]; do printf -- '- **P%d:** %s *Default:* %s\n' "$((_j + 1))" "${POINTS[$_j]}" "${PDEFS[$_j]}"; _j=$((_j + 1)); done
    printf '\n**Working default (provisional):** each point'"'"'s default above.\n\n'
  elif [ "$NPOINTS" -eq 1 ]; then
    printf '**Points:**\n- **P1:** %s *Default:* %s\n\n' "${POINTS[0]}" "${PDEFS[0]}"
  fi
  if [ "$NPOINTS" -gt 1 ]; then :
  elif [ "$DECISION_STATE" = "provisional" ]; then
    printf '**Proposed default (a proposal only; the entry'"'"'s own working default stands):** %s\n\n' "$DEFAULT_TXT"
  else
    printf '**Working default (provisional):** %s\n\n' "$DEFAULT_TXT"
  fi
  if [ "$DECISION_STATE" = "standing" ]; then
    printf 'The session is proceeding under requirements/DECISIONS.md entry %s'"'"'s STANDING\n' "$DECISION"
    printf 'RULING (unchanged by this call), not under the working default above, until the\n'
    printf 'principal answers.\n'
  elif [ "$DECISION_STATE" = "provisional" ]; then
    printf 'The session is proceeding under requirements/DECISIONS.md entry %s'"'"'s existing WORKING DEFAULT\n' "$DECISION"
    printf '(provisional, from an earlier ask; unchanged by this call), not under the proposed default above,\n'
    printf 'until the principal answers.\n'
  else
    printf 'The session is proceeding under the working default above and is NOT waiting on this\n'
    printf 'file — %s.\n' "process/doctrine/orchestration.md § A.5's unattended corollary: record and keep working"
  fi
  printf '\n**How the answer is recorded:** %s\n' "$ANSWER_ROUTE"
  if [ -z "$QID" ]; then
    printf '\n**To answer:** add one block at the very end of this file, `**Answer (<YYYY-MM-DD>, <who>):** <the answer>`. An answer that hands the decision back ("use your judgement") adopts %s as the ruling. The first seat to read the answer lands this file with `scripts/register-commit.sh` (it refuses a register line that cites an answer the trunk lacks); the answer is reconciled once a requirements/DECISIONS.md line naming this file'"'"'s path is written or edited at or after the answer.\n' "$ADOPTS"
  else
    printf '\n**To answer:** fill the answer block below, the last lines of this file: put the date and your name in its header, and replace each point'"'"'s `<yes | no | your words>` with your answer to that point; a point left as it is stays open. Keep the header'"'"'s `to %s`; an appended block without the id is not read. An answer that hands the decision back ("use your judgement") adopts %s as the ruling. The first seat to read the answer lands this file with `scripts/register-commit.sh` (it refuses a register line that cites an answer the trunk lacks); the answer is reconciled once a requirements/DECISIONS.md line naming this file'"'"'s path (with `#P<n>` for each point, when there are several) is written or edited at or after the answer.\n' "$QID" "$ADOPTS"
    printf '\n**Answer (<YYYY-MM-DD>, <who>) to %s:**\n' "$QID"
    _j=0; _np="$NPOINTS"; [ "$_np" -gt 0 ] || _np=1
    while [ "$_j" -lt "$_np" ]; do printf 'P%d: <yes | no | your words>\n' "$((_j + 1))"; _j=$((_j + 1)); done
  fi
} >> "$QFILE" || kit_refuse 1 ask-write-failed \
  "Error: could not write the question to $QFILE." \
  "Next: check that the channel's directory is writable and the disk has room, then re-run. If it still fails, stop and hand off with the question in your report."

DECISION_NOTE="$ANSWER_ROUTE"
if [ "$DECISION_STATE" = "withdrawn" ]; then
  # Amend ONLY the Ruling line of that entry — everything else of the three-field entry (Why,
  # Provenance) is untouched; the working-default text replaces the ruling's own words, never
  # appended beside them (DECISIONS.md § The FOURTH state). The pointer to the question file is
  # IN the token, so a reader of the register alone can find it.
  # The text reaches awk through the environment: `-v` would process backslash escapes in it.
  KIT_ASK_ID="$DECISION_RE" KIT_ASK_TOK="WORKING DEFAULT (provisional, asked $TODAY, $QREL) — $DEFAULT_TXT" awk '
    BEGIN { in_entry = 0; done = 0; id = ENVIRON["KIT_ASK_ID"]; tok = ENVIRON["KIT_ASK_TOK"] }
    /^### / { in_entry = ($0 ~ ("^### " id "( |—|$)")) }
    in_entry && /^\*\*Ruling\.\*\*/ && !done {
      print "**Ruling.** " tok
      done = 1
      next
    }
    { print }
  ' "$DEC" > "$DEC.ask.tmp" && mv "$DEC.ask.tmp" "$DEC" \
    || kit_refuse 1 ask-decisions-write-failed \
         "Error: could not write the provisional default into requirements/DECISIONS.md." \
         "Next: do not re-run (that writes a second question file). The question file at $QFILE already records the default; write it into requirements/DECISIONS.md by hand under the marker requirements/DECISIONS.md § The FOURTH state gives."
fi

kit_progress "$ROLE" info "asked: ${QUESTION}" "asked=$(printf '%s' "$ROLE" | tr 'A-Z' 'a-z')-blocking-question" "file=$QFILE"

echo "ask.sh: question written to $QFILE"
echo "  Working default recorded in: $DECISION_NOTE"
if [ "$DECISION_STATE" = "standing" ]; then
  echo "  Proceeding under entry $DECISION's STANDING RULING — unchanged. Nothing here is committed —"
  echo "  commit the question file through your ordinary metadata commit route."
elif [ "$DECISION_STATE" = "provisional" ]; then
  echo "  Proceeding under entry $DECISION's existing WORKING DEFAULT — unchanged; this call's --default is a proposal only."
  echo "  Nothing here is committed — commit the question file through your ordinary metadata commit route."
else
  echo "  Proceeding under the working default. Nothing here is committed — commit the question file"
  echo "  (and requirements/DECISIONS.md, if amended) through your ordinary metadata commit route."
fi
exit 0
