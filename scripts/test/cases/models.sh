# KIT-CLASS: MIXED — self-test harness, model-ladder and worker-definition cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/models.sh — sourced by scripts/test/run.sh, never run on its own.
# The worker definitions and their riders, the tier table, the model pins, the ladder
# and set-models.sh.
# =============================================================================

# =============================================================================
# CASE — EVERY LEAF-WORKER DEFINITION CARRIES THE SECTIONS ITS SIBLINGS CARRY.
#
# The sections hold the quota discipline, the output budget and the commit rules. THE
# REQUIRED SET IS DERIVED BY MAJORITY, NEVER LISTED: a literal list goes blind when a section
# is added or renamed, and some definitions legitimately carry a section of their own, so set
# equality would redden on correct content.
# =============================================================================
case_leaf_workers_carry_the_common_sections() {
  cf_reset
  make_sandbox
  local ad="" d
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do [ -d "$d" ] && ad="$d"; done
  if [ -z "$ad" ]; then skp "leaf-worker definitions carry the sections their siblings carry" "no agents/ directory"; teardown; return; fi

  local n f base req missing=""
  n="$(ls "$ad"/*.md 2>/dev/null | wc -l | tr -d ' ')"
  [ "${n:-0}" -ge 5 ] \
    || _fixture_die "case_leaf_workers_carry_the_common_sections: only ${n:-0} definition(s) scanned — a majority over a lost operand finds nothing and passes."

  # Headings, normalised: the parenthetical differs legitimately per hat
  # ("Read order (before judging anything)" vs "(before probing anything)").
  req="$( for f in "$ad"/*.md; do
            [ -e "$f" ] || continue
            sed -n 's/^## //p' "$f" | sed 's/[[:space:]]*(.*)$//'
          done | sort | uniq -c | awk -v t="$n" '$1 * 2 > t { $1=""; sub(/^ /,""); print }' )"
  [ -n "$req" ] \
    || _fixture_die "case_leaf_workers_carry_the_common_sections: the derived required set is EMPTY — a zero-heading majority finds zero misses and reports PASS."

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"
    while IFS= read -r h; do
      [ -n "$h" ] || continue
      sed -n 's/^## //p' "$f" | sed 's/[[:space:]]*(.*)$//' | grep -xF "$h" >/dev/null \
        || missing="$missing
    $base is missing '$h'"
    done <<REQ_EOF
$req
REQ_EOF
  done <<DEFS_EOF
$(ls "$ad"/*.md)
DEFS_EOF

  [ -z "$missing" ] \
    || cf "a leaf-worker definition is missing a section every one of its siblings carries — that is where the quota discipline, the output budget and the commit rules live, so this worker is dispatched without the constraints the others run under:$missing"

  finish "every leaf-worker definition carries the sections a majority of them carry ($n definitions, $(printf '%s' "$req" | grep -c .) derived sections; a hat's own unique section is correctly NOT required)"
  teardown
}

# =============================================================================
# CASE — WHEREVER THE PROVISIONING CEILING IS STATED, THE SEAT RULE IS STATED WITH IT.
#
# The seat rule — the seat is human-partnered rather than a provisionable worker — must sit
# beside every statement of the provisioning ceiling. At some sites the retired model-class
# ban was the only sentence carrying it, so removing the ban can silently remove the rule.
#
# SCOPED TO roles/ AND agents/: a recursive sweep would match the harness itself.
# =============================================================================
case_provisioning_ceiling_keeps_the_seat_rule() {
  cf_reset
  make_sandbox
  local cd_="" d
  for d in "$REAL_REPO_ROOT/_claude" "$REAL_REPO_ROOT/.claude"; do [ -d "$d" ] && cd_="$d"; done
  if [ -z "$cd_" ]; then skp "the ceiling rule keeps the seat rule beside it" "no _claude/.claude directory"; teardown; return; fi

  local sites f n=0 missing=""
  sites="$( { grep -rl 'sanctioned ceiling' "$cd_/roles" "$cd_/agents" 2>/dev/null || true; } )"
  n="$(printf '%s\n' "$sites" | grep -c . || true)"
  [ "${n:-0}" -ge 5 ] \
    || _fixture_die "case_provisioning_ceiling_keeps_the_seat_rule: only ${n:-0} site(s) state the ceiling — the sweep lost its subject, which is not the same as a clean tree."

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    # THE SEAT RULE, matched on its declared tokens rather than a whole sentence — the
    # wording differs legitimately between a role doc and a worker definition.
    grep -q 'human-partnered' "$f" && grep -q 'provisionable' "$f" \
      || missing="$missing $(basename "$f")"
  done <<SITES_EOF
$sites
SITES_EOF

  [ -z "$missing" ] \
    || cf "these state the provisioning ceiling but no longer state that the seat is human-partnered rather than a provisionable worker —$missing"

  finish "every site stating the provisioning ceiling ($n of them) also states the seat rule"
  teardown
}

# =============================================================================
# _model_ladder_row <ladder file> <label> — echo the row's Model-column value (the
# first backticked token after the label), or nothing if the row is absent or still unfilled
# ("<fill in" prefix, so "<fill in — the cheaper model>" also reads as unfilled). LABEL is
# matched as a bold-span PREFIX, never the whole span: some rows carry a trailing qualifier
# inside the same "**...**" ("XS / mechanical (any role)", "Spike / probe (`spike-worker`)").
# =============================================================================
_model_ladder_row() {
  local doc="$1" label="$2" line val
  line="$(grep -E "^\| \*\*${label}" "$doc" | head -1)"
  [ -n "$line" ] || return 0
  val="$(printf '%s\n' "$line" | sed -n 's/^[^|]*|[^|]*|[[:space:]]*`\([^`]*\)`.*/\1/p')"
  case "$val" in '<fill in'*|'') return 0 ;; esac
  printf '%s' "$val"
}

# =============================================================================
# _model_pins_vs_ladder <agents-dir> <ladder file: process/MODELS.md> — THE ADOPTED-TREE CHECK, factored
# to take a tree root so it can be driven against a SANDBOX FIXTURE (case_model_pins_vs_own_ladder
# below) as well as against REAL_REPO_ROOT (case_agent_model_pins_match_their_declaration's own
# branch).
#
# PRINTS, NEVER CALLS cf() ITSELF: every caller captures this function's output via
# `$(_model_pins_vs_ladder ...)`, and command substitution runs in a SUBSHELL — a cf() call
# inside it would mutate a copy of $_cf that vanishes when the subshell exits, so the finding
# would be silently lost, and a genuine mismatch in arm (c) below would read green. So this prints one
# "MISMATCH <message>" line per problem found and "SUMMARY <checked> <na>" last; the caller reads
# the last line for the counts and cf()s every MISMATCH line itself, in its own (non-subshell)
# context.
#
# class-key : ladder label : pin file — the same mapping scripts/set-models.sh uses, kept
# independent (a shared helper would let one silently drift and still read as agreement).
# =============================================================================
_model_pins_vs_ladder() {
  local ad="$1" orch="$2"
  local map='
refactorer:Refactorer:refactorer-worker.md
pm-mint:PM-hat mint:pm-mint.md
spike:Spike / probe:spike-worker.md
dev:Dev:dev-worker.md
qa:QA:qa-worker.md
cleanup:Cleanup / classifier:cleanup-worker.md
'
  local key label pin got checked=0 na=0 row_val
  while IFS=: read -r key label pin; do
    [ -n "$key" ] || continue
    row_val="$(_model_ladder_row "$orch" "$label")"
    if [ -z "$row_val" ]; then na=$((na + 1)); continue; fi
    [ -f "$ad/$pin" ] || { echo "MISMATCH the ladder's '$label' row is filled ($row_val) but $ad/$pin does not exist"; continue; }
    got="$(sed -n 's/^model:[[:space:]]*//p' "$ad/$pin" | head -1)"
    checked=$((checked + 1))
    [ "$got" = "$row_val" ] \
      || echo "MISMATCH '$label': the ladder says $row_val but $pin is pinned to ${got:-<no model: line>}"
  done <<MAP_EOF
$map
MAP_EOF
  echo "SUMMARY $checked $na"
}

# _run_model_pins_vs_ladder <agents-dir> <ladder file> — the caller-side half. Called as
# a PLAIN STATEMENT, never wrapped in `$(...)` (that would reintroduce the exact subshell bug this
# split exists to avoid): captures _model_pins_vs_ladder's own output (that inner capture is fine
# to subshell — nothing in IT calls cf), then cf()s every MISMATCH line and sets the globals
# MPL_CHECKED / MPL_NA — in THIS shell, the caller's — for the caller to read immediately after.
# =============================================================================
MPL_CHECKED=0; MPL_NA=0
_run_model_pins_vs_ladder() {
  local ad="$1" orch="$2" out line
  out="$(_model_pins_vs_ladder "$ad" "$orch")"
  MPL_CHECKED=0; MPL_NA=0
  while IFS= read -r line; do
    case "$line" in
      MISMATCH\ *) cf "${line#MISMATCH }" ;;
      SUMMARY\ *)  set -- $line; MPL_CHECKED="$2"; MPL_NA="$3" ;;
    esac
  done <<OUT_EOF
$out
OUT_EOF
}

# =============================================================================
# CASE — THE AGENT MODEL PINS MATCH WHAT THIS TREE DECLARES ABOUT THEM.
#
# TWO DIFFERENT TREES, TWO DIFFERENT ASSERTIONS (doctrine/model-provisioning.md § B.1/B.2):
# on the SHIPPED tree, the kit's own pattern — every worker says `model: inherit`, the session's own model, because a
# vendor's model name is a product fact and none ships (EXTRACTION.md § 4.10), and each still names an effort, which is no
# vendor's. On an ADOPTED tree that is the KIT's starting position, not the project's; the project's own ladder
# (process/MODELS.md, under orchestrator.md § Model & effort contract) is the authority instead, and a class whose row
# is still unfilled has nothing to check — N/A, never a silent pass on a widened rule
# (_tree_has_lived, shared with case_ship_state so the two cannot disagree about one tree).
# `inherit` is compared by equality, not against a list of vendors' names: a list passes the first name it lacks.
#
# THIS CASE READS REAL_REPO_ROOT — it can only ever exercise whichever branch matches the tree
# the suite runs from (the shipped branch, on every ordinary run). The adopted branch's own
# behaviour is exercised by case_model_pins_vs_own_ladder below, against a SANDBOX fixture, via
# the same _model_pins_vs_ladder this branch calls.
# =============================================================================
case_agent_model_pins_match_their_declaration() {
  cf_reset
  make_sandbox
  local ad="" d
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do
    [ -d "$d" ] && ad="$d"
  done
  if [ -z "$ad" ]; then skp "agent model pins match their declaration" "no agents/ directory"; teardown; return; fi
  # THE KIT'S OWN FILES ONLY. An agent file process/KIT-MANIFEST does not list is the project's (one it added, or one the
  # kit no longer ships and it kept, as an upgrade offers), and its pin is the project's choice: neither branch judges it.
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" shipped="$SB_TMP/shipped-agents" af
  [ -f "$man" ] || _fixture_die "case_agent_model_pins_match_their_declaration: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  mkdir -p "$shipped" || _fixture_die "case_agent_model_pins_match_their_declaration: no scratch directory"
  for af in "$ad"/*.md; do
    [ -e "$af" ] || continue
    if awk -v p="${af#"$REAL_REPO_ROOT"/}" '!/^#/ && $2 == p { f = 1 } END { exit !f }' "$man"; then
      cp "$af" "$shipped/" || _fixture_die "case_agent_model_pins_match_their_declaration: could not copy ${af##*/}"
    fi
  done
  ad="$shipped"

  # The ladder is the project's own file, process/MODELS.md; the role doc holds only the contract.
  local lad=""
  [ -f "$REAL_REPO_ROOT/process/MODELS.md" ] && lad="$REAL_REPO_ROOT/process/MODELS.md"

  local lived_why; lived_why="$(_tree_has_lived)"

  if [ -n "$lived_why" ]; then
    # ── ADOPTED TREE: consistency against THIS PROJECT'S ladder, class by class. ──────────
    [ -n "$lad" ] || { skp_lived "agent model pins match their declaration" "$lived_why"; teardown; return; }

    _run_model_pins_vs_ladder "$ad" "$lad"
    local checked="$MPL_CHECKED" na="$MPL_NA"

    if [ "$checked" -eq 0 ] && [ "$na" -gt 0 ] && [ -z "$_cf" ]; then
      skp_lived "agent model pins match their declaration" "process/MODELS.md's ladder rows are still '<fill in>' — model-provisioning.md § B.2 is unratified, so there is nothing yet to check the pins against"
      teardown
      return
    fi
    finish "agent model pins match the project's own ladder: $checked class(es) checked, $na unfilled (N/A)"
    teardown
    return
  fi

  # ── SHIPPED TREE: no worker definition names a vendor's model. ──────────────────────────
  local f n=0 val eff
  for f in "$ad"/*.md; do
    [ -e "$f" ] || continue
    n=$((n + 1))
    val="$(sed -n 's/^model:[[:space:]]*//p' "$f" | head -1)"; eff="$(sed -n 's/^effort:[[:space:]]*//p' "$f" | head -1)"
    [ "$val" = inherit ] || cf "${f##*/} ships 'model: ${val:-<none>}', want 'model: inherit' (a vendor's model name is the project's to choose, and it goes stale on the vendor's schedule)"
    case "$eff" in ''|inherit) cf "${f##*/} ships no effort of its own ('${eff:-<none>}')" ;; esac
  done
  [ "$n" -ge 2 ] \
    || _fixture_die "case_agent_model_pins_match_their_declaration: only $n shipped definition(s) — the comparison above is vacuous."

  finish "every shipped leaf-worker definition ($n) says 'model: inherit', the session's own model, and names an effort; no vendor's model name ships in one"
  teardown
}

# =============================================================================
# CASE — THE DOCTRINE'S TIER TABLE GIVES EVERY LADDER CLASS ONE TIER, AND QA NONE BELOW DEV'S.
# The classes are lib/model-pins.sh's, by the label the ladder row carries; the tiers are the rows of
# process/doctrine/model-provisioning.md § B.2, strongest first. A class no row names leaves whoever fills
# process/MODELS.md with nothing to choose by, and one two rows name leaves two answers.
#   (ablation) on a copy with QA moved to the last row, the order is reported; with a class dropped, so is that.
# =============================================================================
_tier_problems() {  # <doctrine file> — one line per class with no tier or more than one, and one when QA's tier is below Dev's
  local c label
  { . "$REAL_SCRIPTS/lib/model-pins.sh"
    for c in $KIT_MODEL_CLASSES; do printf '%s\n' "$(kit_model_class_label "$c")"; done; } | awk -v doc="$1" '
    BEGIN {
      while ((getline l < doc) > 0) {
        if (l ~ /^## /) on = (l ~ /^## B\.2 /)
        if (!on || l !~ /^\| \*\*(Advanced|Normal|Light)\*\* \|/) continue
        rows++; split(l, f, "|"); k = split(f[4], w, ",")
        for (i = 1; i <= k; i++) { gsub(/^[ \t]+|[ \t]+$/, "", w[i]); n[w[i]]++; tier[w[i]] = rows }
      }
      if (rows != 3) print "the table holds " rows + 0 " tier row(s), want 3"
    }
    n[$0] != 1 { print $0 " is in " n[$0] + 0 " tier row(s), want 1" }
    END { if (tier["QA"] > tier["Dev"]) print "QA is given a lower tier than Dev" }'
}
case_the_tier_table_gives_every_ladder_class_one_tier() {
  cf_reset
  local L="model-provisioning.md § B.2's tier table names every work class of the ladder in exactly one tier, and gives QA no lower tier than Dev"
  local doc="$REAL_REPO_ROOT/process/doctrine/model-provisioning.md" out
  [ -f "$doc" ] && [ -f "$REAL_SCRIPTS/lib/model-pins.sh" ] || { skp "$L" "process/doctrine/model-provisioning.md or scripts/lib/model-pins.sh is absent"; return; }
  SB_TMP="$(mktemp -d)"; _scratch_register "$SB_TMP"
  out="$(_tier_problems "$doc")"
  [ -z "$out" ] || cf "$(printf '%s' "$out" | tr '\n' ';')"
  if [ -z "$out" ]; then
    awk '/^\| \*\*Normal\*\* \|/ { sub(/, QA/, "") } /^\| \*\*Light\*\* \|/ { sub(/ \|[ \t]*$/, ", QA |") } { print }' "$doc" > "$SB_TMP/low.md"
    [ "$(_tier_problems "$SB_TMP/low.md")" = "QA is given a lower tier than Dev" ] || cf "(ablation) QA moved to the Light row reads: '$(_tier_problems "$SB_TMP/low.md" | tr '\n' ';')'"
    awk '/^\| \*\*Normal\*\* \|/ { sub(/, QA/, "") } { print }' "$doc" > "$SB_TMP/none.md"
    case "$(_tier_problems "$SB_TMP/none.md")" in *"QA is in 0 tier row(s)"*) ;; *) cf "(ablation) QA dropped from the table is not reported" ;; esac
  fi
  finish "$L"
}

# =============================================================================
# CASE — A WORKER THAT SAYS `model: inherit` IS SET, AND REPORTED, LIKE ANY OTHER PIN.
# The state the kit ships, and the one a project is in when it has taken the kit's copy of a file it had set.
#   (blank)  every worker `inherit`, the ladder blank, no record: nothing is compared and nothing disagrees;
#   (class)  --class dev writes Dev's pin and row and leaves the other workers `inherit`;
#   (all)    --all leaves no worker `inherit`, and the ladder and the pins agree;
#   (taken)  the ladder filled, dev-worker.md back to `inherit`: the one disagreement named is that file's;
#   (chosen) `inherit` given as the model on purpose is written to the row and the pin, and they agree.
# =============================================================================
case_a_worker_pin_that_says_inherit_is_set_and_reported_like_any_other() {
  cf_reset
  make_sandbox
  local L="a leaf worker that says 'model: inherit' is no disagreement while the ladder is blank, is rewritten by set-models.sh --class and --all, and is named against a filled ladder row that says otherwise"
  local ad lad f out rc
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ] || [ ! -f "$SB_WORK/scripts/set-models.sh" ]; then skp "$L" "no .claude/agents, orchestrator.md or set-models.sh in the real tree"; teardown; return; fi
  _inh() { awk '/^model:/ { print "model: inherit"; next } { print }' "$1" > "$1.new" && mv "$1.new" "$1"; grep -qx 'model: inherit' "$1" || _fixture_die "$1 did not take 'model: inherit'"; }
  _drift() { bash -c '. "$1/scripts/lib/model-pins.sh"; kit_model_drift "$1"' _ "$SB_WORK" 2>&1; }
  rm -f "$SB_WORK/.claude/model-pins.record"
  for f in "$ad"/*.md; do _inh "$f"; done

  out="$(_drift)"
  case "$out" in *"⚠"*) cf "(blank) a disagreement is reported: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"0 pin field(s) compared with the ladder"*"nothing was compared"*) ;; *) cf "(blank) the report does not say that nothing was compared: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  _mn_late_writer "$SB_TMP/late.sh"   # the class table read under it: a reader that stops at its row must not lose the row
  rc=0; out="$( cd "$SB_WORK" && BASH_ENV="$SB_TMP/late.sh" ./scripts/set-models.sh --class dev --model test-model --effort medium 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] && grep -qx 'model: test-model' "$ad/dev-worker.md" && [ "$(_model_ladder_row "$lad" Dev)" = test-model ] \
    || cf "(class) --class dev exited $rc and did not write the pin and the row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for f in "$ad"/*.md; do [ "${f##*/}" = dev-worker.md ] || grep -qx 'model: inherit' "$f" || cf "(class) --class dev changed ${f##*/}"; done

  rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model test-model --effort medium 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(all) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -lx 'model: inherit' "$ad"/*.md >/dev/null 2>&1 && cf "(all) a worker still says inherit: $(grep -lx 'model: inherit' "$ad"/*.md | tr '\n' ' ')"
  case "$(_drift)" in *"⚠"*) cf "(all) the ladder and the pins disagree after --all" ;; esac

  _inh "$ad/dev-worker.md"; out="$(_drift | grep '⚠')"
  case "$out" in *"dev-worker.md model: the pin says 'inherit', the ladder's Dev row says 'test-model'"*) ;; *) cf "(taken) the kit's copy taken over a set pin is not named: '$out'" ;; esac
  [ "$(printf '%s\n' "$out" | grep -c .)" -eq 1 ] || cf "(taken) more than that one file is named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  rc=0; ( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model inherit --effort medium ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] && [ "$(_model_ladder_row "$lad" Dev)" = inherit ] || cf "(chosen) --model inherit exited $rc and the Dev row reads '$(_model_ladder_row "$lad" Dev)'"
  case "$(_drift)" in *"⚠"*) cf "(chosen) inherit in both places is reported as a disagreement" ;; esac
  unset -f _inh _drift
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LADDER ROW THAT SAYS DECLARED NONE IS COMPARED WITH NOTHING, HOWEVER THE WORDS ARE WRITTEN.
# set-models.sh leaves such a row and its pin as they are, so a report over it has no remedy. A blank typed over inside its
# backticks gives the words in backticks, which the cell reader took as a model name. Rows: (a) both cells so; (b) one cell so,
# the other filled; (c) control: a filled row whose pin differs is still named; (d) an effort typed bare, with a name in backticks
# later in its cell, is no value: the later name is not held against the pin.
# =============================================================================
case_a_ladder_row_that_says_declared_none_is_compared_with_nothing() {
  cf_reset
  make_sandbox
  local L="a ladder row that says DECLARED NONE, in backticks or beside a filled cell, is compared with no pin, nor is a name later in a cell typed bare, and a filled row that differs from its pin is still named"
  local ad lad out f
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "$L" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  rm -f "$SB_WORK/.claude/model-pins.record"
  for f in "$ad"/*.md; do awk '/^model:/ { print "model: inherit"; next } { print }' "$f" > "$f.new" && mv "$f.new" "$f"; done
  awk 'index($0, "| **Refactorer**") == 1 { print "| **Refactorer** | `DECLARED NONE` | `DECLARED NONE` |"; next }
       index($0, "| **Cleanup / classifier**") == 1 { print "| **Cleanup / classifier** | `DECLARED NONE` | `low` |"; next }
       index($0, "| **Dev**") == 1 { print "| **Dev** | `test-model` | `medium` |"; next }
       index($0, "| **QA**") == 1 { print "| **QA** | `inherit` | high default; higher for `Major` reviews |"; next }
       { print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
  [ "$(grep -cF 'DECLARED NONE' "$lad")" -ge 2 ] || _fixture_die "${FUNCNAME[0]}: the ladder did not take the two declared rows"
  out="$(bash -c '. "$1/scripts/lib/model-pins.sh"; kit_model_drift "$1"' _ "$SB_WORK" 2>&1)"
  printf '%s\n' "$out" | grep -F 'refactorer-worker.md' >/dev/null && cf "(a) a row that says DECLARED NONE in both cells is compared: $(printf '%s\n' "$out" | grep -F 'refactorer-worker.md' | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'cleanup-worker.md' >/dev/null && cf "(b) a row that says DECLARED NONE beside a filled cell is compared: $(printf '%s\n' "$out" | grep -F 'cleanup-worker.md' | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "dev-worker.md model: the pin says 'inherit', the ladder's Dev row says 'test-model'" >/dev/null || cf "(c) control: the filled Dev row is not named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'qa-worker.md' >/dev/null && cf "(d) a name later in a cell typed bare is held against the pin: $(printf '%s\n' "$out" | grep -F 'qa-worker.md' | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — model-pins.sh's `optional` flag and the pin files' own DELETE-IF-UNUSED header are ONE fact.
#
# KIT_MODEL_CLASS_MAP flags a class `optional` so that a project that deleted its pin file is not reported as damage; the
# pin file says the same in its header (KIT-DISPOSITION: DELETE-IF-UNUSED). The two sets must be EQUAL. Both are read from
# the SHIPPED tree (an adopted one may have deleted the file), by the form check-board.sh arm [g] reads. ABLATION: the
# marker added to one more pin, and the flag stripped from the map, must each be reported.
# =============================================================================
_optional_pin_tie() {   # <agents dir> [strip] -> differences between the two sets, or nothing
  local ad="$1" strip="${2:-}" f declared="" optional=""
  local decl='^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*DELETE-IF-UNUSED([^A-Za-z0-9_]|$)'
  for f in "$ad"/*.md; do
    [ -e "$f" ] || continue
    if grep -E "$decl" "$f" >/dev/null 2>&1; then declared="${declared}$(basename "$f")"$'\n'; fi
  done
  optional="$( . "$REAL_SCRIPTS/lib/model-pins.sh"
    [ -z "$strip" ] || KIT_MODEL_CLASS_MAP="$(printf '%s\n' "$KIT_MODEL_CLASS_MAP" | sed 's/:optional$/:/')"
    for c in $KIT_MODEL_CLASSES; do
      if kit_model_class_optional "$c"; then kit_model_class_pin "$c"; fi
    done )"
  diff <(printf '%s' "$declared" | sort) <(printf '%s\n' "$optional" | sed '/^$/d' | sort) 2>&1 || true
}

case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused() {
  cf_reset
  make_sandbox
  local ad="" d lived_why got
  for d in "$REAL_REPO_ROOT/_claude/agents" "$REAL_REPO_ROOT/.claude/agents"; do
    [ -d "$d" ] && ad="$d"
  done
  if [ -z "$ad" ]; then skp "optional model classes match the DELETE-IF-UNUSED pin files" "no agents/ directory"; teardown; return; fi
  lived_why="$(_tree_has_lived)"
  if [ -n "$lived_why" ]; then
    skp_lived "optional model classes match the DELETE-IF-UNUSED pin files" "$lived_why"; teardown; return
  fi

  # (a) THE SHIPPED TREE: the two sets are equal.
  got="$(_optional_pin_tie "$ad")"
  [ -z "$got" ] \
    || cf "(a) the pin files that declare DELETE-IF-UNUSED and the classes model-pins.sh flags optional differ: $(printf '%s' "$got" | tr '\n' '|')"

  # (b) THE HEADER SIDE MOVES ALONE: another pin file gains the declaration.
  local scratch="$SB_TMP/agents-b" other=""
  cp -R "$ad" "$scratch"
  for d in "$scratch"/*.md; do
    grep -E '^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:' "$d" >/dev/null 2>&1 && continue
    other="$d"; break
  done
  [ -n "$other" ] || _fixture_die "case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused: every pin file already declares a disposition, so there is none to add the marker to."
  printf '<!-- KIT-DISPOSITION: DELETE-IF-UNUSED — test marker -->\n' >> "$other"
  got="$(_optional_pin_tie "$scratch")"
  [ -n "$got" ] \
    || cf "(b) a pin file gained the DELETE-IF-UNUSED header and the class map did not, and the comparison reported nothing — it cannot tell the two declarations apart"

  # (c) THE MAP SIDE MOVES ALONE: the flag is dropped from the map.
  got="$(_optional_pin_tie "$ad" strip)"
  [ -n "$got" ] \
    || cf "(c) the optional flag was dropped from the class map while the pin file still declares DELETE-IF-UNUSED, and the comparison reported nothing"

  finish "the pin files that declare DELETE-IF-UNUSED are exactly the classes model-pins.sh flags optional; adding the header to another pin, or dropping the flag, is reported"
  teardown
}

# =============================================================================
# CASE — A LADDER CELL READS A PIPE WRITTEN `\|` INSIDE ITS CELL, WITH THE SHARED CELL READER.
#
# kit_model_ladder_cell split the ladder row on every `|`, so a `\|` (a literal pipe in markdown) moved every
# column after it: a filled QA row read as unfilled, and the drift check (check-board.sh arm [s]) then had
# nothing to compare. The row is now split by lib/board-properties.sh's bp_cells, the reader the board
# properties and the landing's table reader already share: a third copy of the splitter would be the one
# that disagrees. Each row has one fixed answer. A cell holding `opus \| sonnet` reads whole, as `opus | sonnet`
# (the markdown reading; it then differs from any single pin, which the drift check reports). The
# `<fill in…>` rule and the label match are unchanged: their rows are the control. A name in backticks that does not begin
# its cell (bold and italic marks aside) is prose, as set-models.sh reads it (kit_check_ladder_row), and the cell holds no value.
# Ablation, per check, on a copy of lib/: the splitter put back to a plain `|` split must fail the QA rows,
# the `<fill in` rule removed must fail the unfilled row, and a name read from anywhere must fail the bare cells.
# =============================================================================
case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell() {
  cf_reset
  local lib="$REAL_SCRIPTS/lib/model-pins.sh" d doc rows row lab fld want got bad
  [ -f "$lib" ] || _fixture_die "case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell: no lib/model-pins.sh at $lib"
  d="$(mktemp -d)"; _scratch_register "$d"; doc="$d/orchestrator.md"
  cat > "$doc" <<'LADDER'
| Work class | Model | Effort |
| --- | --- | --- |
| **Dev** | `sonnet` | `medium` default; `low` \| `high` for hard work |
| **QA** | `opus \| sonnet` | `high` |
| **Cleanup / classifier** | `haiku` | `low` |
| **Spike / probe** | `<fill in>` | `<fill in>` |
| **Refactorer** | **`fable`** (was `opus`) | high default; higher for `Major` |
| **PM-hat mint** | not `opus` | _`low`_ |
LADDER
  rows='Dev@model@sonnet
Dev@effort@medium
QA@model@opus | sonnet
QA@effort@high
Cleanup / classifier@model@haiku
Cleanup / classifier@effort@low
Spike / probe@model@
Spike / probe@effort@
Refactorer@model@fable
Refactorer@effort@
PM-hat mint@model@
PM-hat mint@effort@low
No such class@model@'
  _lc_bad() {   # <model-pins.sh> -> the rows it reads wrongly, one per line
    local l="$1" r a f w g
    while IFS='@' read -r a f w; do
      g="$( . "$l" 2>/dev/null; kit_model_ladder_cell "$doc" "$a" "$f" 2>&1 )"
      [ "$g" = "$w" ] || printf '%s %s: read "%s", wanted "%s"\n' "$a" "$f" "$g" "$w"
    done <<< "$rows"
  }
  bad="$(_lc_bad "$lib")"
  [ -z "$bad" ] || cf "kit_model_ladder_cell misreads a ladder row: $(printf '%s' "$bad" | tr '\n' ';')"
  # The reader is the shared one: no splitter of its own in the function.
  got="$(sed -n '/^kit_model_ladder_cell() {/,/^}/p' "$lib")"
  [ -n "$got" ] || _fixture_die "case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell: no kit_model_ladder_cell in $lib"
  case "$got" in *bp_cells*) ;; *) cf "kit_model_ladder_cell does not call bp_cells, the shared cell reader" ;; esac
  case "$got" in *"-F'|'"*|*'split('*) cf "kit_model_ladder_cell carries a splitter of its own" ;; esac

  # ABLATION, on a copy of lib/ (model-pins.sh sources its sibling board-properties.sh by its own path).
  cp -R "$REAL_SCRIPTS/lib" "$d/lib"
  sed 's/bp_cells(\$0, f)/split($0, f, "|")/' "$lib" > "$d/lib/model-pins.sh"
  if cmp -s "$d/lib/model-pins.sh" "$lib"; then cf "(ablation) 'bp_cells(\$0, f)' is not in kit_model_ladder_cell — re-anchor this case"
  else
    bad="$(_lc_bad "$d/lib/model-pins.sh")"
    case "$bad" in *"QA model"*) ;; *) cf "(ablation) with a plain | split put back, the QA model row still read right: '$bad' — the case cannot see the splitter" ;; esac
  fi
  sed 's|v !~ /^<fill in/|1|' "$lib" > "$d/lib/model-pins.sh"
  if cmp -s "$d/lib/model-pins.sh" "$lib"; then cf "(ablation) the '<fill in' rule is not in kit_model_ladder_cell — re-anchor this case"
  else
    bad="$(_lc_bad "$d/lib/model-pins.sh")"
    case "$bad" in *"Spike / probe model"*) ;; *) cf "(ablation) with the <fill in rule removed, the unfilled row still read empty: '$bad' — the case cannot see that rule" ;; esac
  fi
  sed 's/^\( *if (match(c, \/\)[^`]*`/\1`/' "$lib" > "$d/lib/model-pins.sh"
  if cmp -s "$d/lib/model-pins.sh" "$lib"; then cf "(ablation) the begins-the-cell rule is not in kit_model_ladder_cell — re-anchor this case"
  else
    bad="$(_lc_bad "$d/lib/model-pins.sh")"
    case "$bad" in *'Refactorer effort: read "Major"'*'PM-hat mint model: read "opus"'*) ;; *) cf "(ablation) with a name anywhere in the cell read, the bare cells still read empty: '$bad' — the case cannot see that rule" ;; esac
  fi
  rm -rf "$d"
  unset -f _lc_bad
  finish "kit_model_ladder_cell reads a pipe written \\| inside its cell with the shared bp_cells (opus \\| sonnet reads whole), still reads a plain cell, reads an unfilled cell, a cell that does not begin with its name and an absent label as nothing, and each check is ablation-proven"
}

# =============================================================================
# _seed_provisioning_sandbox — the fixture scripts/set-models.sh and the adopted-tree branch of
# case_agent_model_pins_match_their_declaration both need: .claude/agents/*.md, .claude/roles/
# orchestrator.md (the contract and its effort rider) and process/MODELS.md (the ladder itself),
# copied from the REAL tree (never
# hand-typed — a hand-typed fixture proves nothing about the shape the real files actually have)
# into a fresh make_sandbox. Requires SB_WORK to exist (call make_sandbox first). Echoes the
# absolute paths "AGENTS_DIR LADDER" on success (LADDER is process/MODELS.md; the role doc is
# $SB_WORK/.claude/roles/orchestrator.md), or nothing if the real tree carries none of
# .claude//_claude — the caller SKIPs on empty, exactly as the two callers of _tree_has_lived do.
# A real tree with the role doc and no process/MODELS.md is a fixture death, not a skip: the ladder's home is the kit's.
# The caller reads it through $( ), where a fixture death ends only the subshell and leaves the same
# empty output, so the caller checks the status: dead is not absent.
#
# THE SHAPE IS COPIED; THE MODEL STATE IS WRITTEN. A tree that used set-models.sh carries a filled
# ladder and other pins, and a case that inherited them would test that
# tree's choices. So the copy is followed by a reset to one known state, asserted to have taken:
# every ladder row's Model and Effort cells unfilled, every pin `seed-model`/`seed-effort`. The reset is this file's own, never set-models.sh.
# =============================================================================
_seed_provisioning_sandbox() {
  local src="" d
  for d in "$REAL_REPO_ROOT/_claude" "$REAL_REPO_ROOT/.claude"; do
    [ -d "$d/agents" ] && [ -f "$d/roles/orchestrator.md" ] && src="$d"
  done
  [ -n "$src" ] || return 0
  [ -f "$REAL_REPO_ROOT/process/MODELS.md" ] || _fixture_die "_seed_provisioning_sandbox: the real tree has $src/roles/orchestrator.md and no process/MODELS.md, the ladder's home"

  mkdir -p "$SB_WORK/.claude/agents" "$SB_WORK/.claude/roles" "$SB_WORK/process"
  cp "$src/agents"/*.md "$SB_WORK/.claude/agents/" 2>/dev/null
  cp "$src/roles/orchestrator.md" "$SB_WORK/.claude/roles/orchestrator.md"
  cp "$REAL_REPO_ROOT/process/MODELS.md" "$SB_WORK/process/MODELS.md"
  _reset_model_state "$SB_WORK/.claude" "$SB_WORK/process/MODELS.md"
  printf '%s %s' "$SB_WORK/.claude/agents" "$SB_WORK/process/MODELS.md"
}

# _reset_model_state <.claude dir> <ladder file> — write the known model state described above, and die if any
# of it did not take. The checks read the planted structure: a ladder row's cells, a pin's own
# line.
_reset_model_state() {
  local cdir="$1" lad="$2" f label row
  for f in "$cdir"/agents/*.md; do
    [ -e "$f" ] || continue
    awk '/^model:/{print "model: seed-model"; next} /^effort:/{print "effort: seed-effort"; next} {print}' "$f" > "$f.new" && mv "$f.new" "$f"
    grep -qx 'model: seed-model' "$f" || _fixture_die "_reset_model_state: $f carries no 'model:' line to reset"
  done
  for label in "Orchestrator" "Refactorer" "PM-hat mint" "Spike / probe" "Dev" "QA" "XS / mechanical" "Cleanup / classifier"; do
    # The Refactorer row goes with the role when a project removes it: set-models.sh takes it out at its first run, so it is taken out here.
    if [ "$label" = Refactorer ] && _member_removed .claude/roles/refactorer.md; then
      awk 'index($0, "| **Refactorer") != 1' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
      continue
    fi
    _blank_ladder_row "$lad" "$label"
    row="$(grep -E "^\| \*\*${label}" "$lad")"
    [[ "$row" =~ ^[^|]*\|[^|]*\|[[:space:]]*\`\<fill\ in[^\`]*\`[[:space:]]*\|[[:space:]]*\`\<fill\ in ]] \
      || _fixture_die "_reset_model_state: the ladder's '$label' row did not return to unfilled cells"
  done
}

# _blank_ladder_row <ladder file> <label> — the inverse of _fill_ladder_row: the row's
# Model and Effort cells return to `<fill in>`, whatever they held; the trailing prose is kept.
_blank_ladder_row() {
  local doc="$1" label="$2"
  awk -F'|' -v OFS='|' -v want="| **${label}" '
    index($0, want) == 1 {
      for (i = 3; i <= 4; i++) {
        if (match($i, /`[^`]*`/)) $i = substr($i, 1, RSTART - 1) "`<fill in>`" substr($i, RSTART + RLENGTH)
        else $i = " `<fill in>` "   # a cell a fill wrote as prose (DECLARED NONE — …) holds no backtick to replace
      }
    }
    { print }
  ' "$doc" > "$doc.new" && mv "$doc.new" "$doc"
}

# _fill_ladder_row <ladder file> <label> <model> <effort> — a TEST-ONLY filler, deliberately
# NOT scripts/set-models.sh: a fixture built with the tool under test would make a broken tool build
# its own passing fixture. Same literal-substring shape as set-models.sh's kit_set_ladder_row, typed
# fresh here so the two cannot share a bug.
_fill_ladder_row() {
  local doc="$1" label="$2" model="$3" effort="$4"
  awk -v want="| **${label}" -v m="$model" -v e="$effort" '
    function fill(line, val,    pre, post, p1, p2, tok) {
      p1 = index(line, "`<fill in")
      if (p1 == 0) return line
      p2 = index(substr(line, p1 + 1), "`")
      tok = substr(line, p1, p2 + 1)
      pre = substr(line, 1, p1 - 1)
      post = substr(line, p1 + length(tok))
      return pre "`" val "`" post
    }
    {
      if (index($0, want) == 1) { $0 = fill($0, m); $0 = fill($0, e) }
      print
    }
  ' "$doc" > "$doc.new" && mv "$doc.new" "$doc"
}

# =============================================================================
# CASE — THE ADOPTED-TREE LADDER CHECK, DRIVEN OVER A SANDBOX FIXTURE.
#
# case_agent_model_pins_match_their_declaration reads REAL_REPO_ROOT, so its adopted-tree branch
# is dead code as far as an ordinary suite run (from the shipped tree) is concerned. This drives
# _model_pins_vs_ladder directly against three sandbox shapes, so the branch's own behaviour is
# asserted rather than merely reachable:
#   (a) every pin moved to one model, ladder still unfilled -> nothing checked, na > 0 (N/A upstream)
#   (b) a ratified ladder matching the pins exactly -> every named class checked, none flagged
#   (c) one row disagreeing with its pin -> that class is flagged, and only that one
# =============================================================================
case_model_pins_vs_own_ladder() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "the adopted-tree ladder check, driven over a sandbox" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi

  local failures=""

  # (a) UNIFORM PIN, UNFILLED LADDER — every worker pinned to one model, the ladder left unfilled. Every *-worker.md forced to one
  #     model; process/MODELS.md is left exactly as shipped (every row still `<fill in>`).
  local f
  for f in "$ad"/*.md; do
    awk '/^model:/{print "model: sonnet"; next} /^effort:/{print "effort: medium"; next} {print}' "$f" > "$f.new" && mv "$f.new" "$f"
  done
  local checked na
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  { [ "$checked" -eq 0 ] && [ "$na" -gt 0 ] && [ -z "$_cf" ]; } \
    || failures="$failures (a) uniform-pin/unfilled-ladder: checked=$checked na=$na cf='$_cf', want checked=0 na>0 cf=''."

  # (b) A RATIFIED LADDER MATCHING THE PINS EXACTLY. dev-worker.md is already `sonnet`/`medium`
  #     from (a); fill the Dev row to match, leave the rest unfilled so this arm's checked/na
  #     split proves the LOOP, not just one row.
  _fill_ladder_row "$lad" "Dev" "sonnet" "medium"
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  { [ "$checked" -eq 1 ] && [ -z "$_cf" ]; } \
    || failures="$failures (b) ratified-and-matching: checked=$checked cf='$_cf', want checked=1 cf=''."

  # (c) A MISMATCH — move the ladder's QA row to a DIFFERENT model than qa-worker.md's pin
  #     (still sonnet/medium from (a)); the check must name the class, never pass silently.
  _fill_ladder_row "$lad" "QA" "opus" "high"
  cf_reset
  _run_model_pins_vs_ladder "$ad" "$lad"; checked="$MPL_CHECKED"; na="$MPL_NA"
  case "$_cf" in
    *"'QA'"*"opus"*"sonnet"*) : ;;
    *) failures="$failures (c) a QA row (opus) disagreeing with qa-worker.md's pin (sonnet) was not reported by name: cf='$_cf'." ;;
  esac

  cf_reset
  [ -z "$failures" ] || cf "$failures"
  finish "the adopted-tree ladder check: (a) unfilled ladder reads nothing to check, (b) a matching ratified row is silent, (c) a mismatched row is named"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --class` REWRITES EXACTLY THE NAMED CLASS'S PIN AND ITS LADDER ROW,
# AND NOTHING ELSE.
#
# RED FIRST: fails if the script is absent, if it exits nonzero, if it misses either write, or
# if it touches ANY other agent pin file, or any OTHER ladder row. A
# snapshot of the whole .claude/ tree is taken before the call and diffed after, so "nothing
# else changed" is a property of the WHOLE TREE, not a re-check of the files this case thought
# to name.
# =============================================================================
case_set_models_class_rewrites_pin_and_ladder_only() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --class rewrites exactly its pin and ladder row" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --class rewrites exactly its pin and ladder row"; teardown; return; }

  # THE EXPECTED TREE: a snapshot of .claude/ BEFORE the call, with exactly the two files this
  # call should touch pre-patched to their expected AFTER values (using this same file's own
  # test-only _fill_ladder_row / an inline awk, never scripts/set-models.sh itself — a broken
  # tool must not be able to build its own passing expectation). Diffing the REAL post-call tree
  # against this expected tree makes "nothing else changed" a property of the whole tree.
  # The ladder is process/MODELS.md, outside .claude/: its expected copy sits beside the tree's, and the role doc
  # (.claude/roles/orchestrator.md, the contract and its rider) is in the tree, so the diff proves it untouched.
  local expected="$SB_TMP/claude.expected" exp_lad="$SB_TMP/MODELS.expected"
  cp -R "$SB_WORK/.claude" "$expected"; cp "$lad" "$exp_lad"
  awk '/^model:/{print "model: test-model-x"; next} /^effort:/{print "effort: xhigh"; next} {print}' \
    "$expected/agents/dev-worker.md" > "$expected/agents/dev-worker.md.new" && mv "$expected/agents/dev-worker.md.new" "$expected/agents/dev-worker.md"
  _fill_ladder_row "$exp_lad" "Dev" "test-model-x" "xhigh"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model test-model-x --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  grep -qx 'model: test-model-x' "$ad/dev-worker.md" && grep -qx 'effort: xhigh' "$ad/dev-worker.md" \
    || cf "dev-worker.md was not rewritten to model=test-model-x effort=xhigh: $(grep -E '^model:|^effort:' "$ad/dev-worker.md" 2>/dev/null | tr '\n' ' ')"
  grep -qF '| **Dev** | `test-model-x` | `xhigh`' "$lad" \
    || cf "process/MODELS.md's Dev row was not rewritten: $(grep '^| \*\*Dev\*\*' "$lad" 2>/dev/null)"

  # The record set-models.sh keeps beside the pins is the one other file the call writes: its body
  # is asserted by hand here, and the whole-tree diff leaves it out.
  local d; d="$(diff -r -x model-pins.record "$expected" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "the tree differs from EXACTLY dev-worker.md's pin changing (orchestrator.md is not written): $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  d="$(diff "$exp_lad" "$lad" 2>&1)"
  [ -z "$d" ] || cf "process/MODELS.md differs from EXACTLY its Dev row changing: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  local recbody; recbody="$(grep -v '^#' "$SB_WORK/.claude/model-pins.record" 2>/dev/null)"
  [ "$recbody" = "$(printf 'dev-worker.md\ttest-model-x\txhigh')" ] \
    || cf "model-pins.record does not name exactly dev-worker.md at test-model-x/xhigh: $(printf '%s' "$recbody" | tr '\n' '|')"

  finish "set-models.sh --class dev rewrites dev-worker.md's pin and process/MODELS.md's Dev row, and no other file under .claude/ or of the ladder (orchestrator.md is left as it was)"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --all` WRITES EVERY LADDER CLASS'S PIN AND ROW AND LEAVES THE REST ALONE; `--runners`, WHICH SET THE
# DEFAULT OF RUNNERS THE KIT NO LONGER SHIPS, IS REFUSED BY NAME.
#   (all)      the pins, the rows and the record move; a definition with no ladder row, and a project's own frozen runner, do not;
#   (space)    the same in a path that holds a space;
#   (runners)  --runners exits 2 as runners-target-removed, not unknown-option, with a Next: that names --class and --all and the
#              frozen file's own lines, a record, and no file changed; with or without its --model and --effort. --help says so.
# =============================================================================
case_set_models_all_writes_the_ladder_and_refuses_runners_by_name() {
  cf_reset
  make_sandbox
  local L="set-models.sh --all writes the ladder's pins and rows, and --runners is refused by name" ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "$L" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/set-models.sh" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "$L"; teardown; return; }
  local own="$SB_WORK/.claude/workflows/tranche-runner.js"
  mkdir -p "${own%/*}"
  printf "const CFG = {\n  defaultModel:  ARGS.defaultModel  || 'mine',\n  defaultEffort: ARGS.defaultEffort || 'medium',\n}\n" > "$own"
  printf -- '---\nname: off-ladder-worker\nmodel: sonnet\n---\nA role the ladder has no row for.\n' > "$ad/off-ladder-worker.md"
  cp "$own" "$SB_TMP/own.before"; cp "$ad/off-ladder-worker.md" "$SB_TMP/off.before"

  local out rc args
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model test-all-model --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(all) exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -qx 'model: test-all-model' "$ad/dev-worker.md" || cf "(all) dev-worker.md was not moved to test-all-model"
  grep -qF '| **QA** | `test-all-model`' "$lad" || cf "(all) process/MODELS.md's QA row was not moved to test-all-model"
  local recbody; recbody="$(grep -v '^#' "$SB_WORK/.claude/model-pins.record" 2>/dev/null)"
  case "$recbody" in *dev-worker.md$'\t'test-all-model$'\t'xhigh*) : ;; *) cf "(all) model-pins.record does not record dev-worker.md at test-all-model/xhigh: $(printf '%s' "$recbody" | tr '\n' '|')" ;; esac
  case "$recbody" in *off-ladder-worker.md*) cf "(all) model-pins.record names an off-ladder definition, which --all does not write" ;; esac
  cmp -s "$SB_TMP/off.before" "$ad/off-ladder-worker.md" || cf "(all) a definition with no ladder row was changed"
  cmp -s "$SB_TMP/own.before" "$own" || cf "(all) the project's own runner was changed"
  printf '%s\n' "$out" | grep -i 'runner' >/dev/null && cf "(all) the report still speaks of a runner: $out"

  local sp="$SB_TMP/sp ace"
  mkdir -p "$sp" && cp -R "$SB_WORK" "$sp/work"
  out="$( cd "$sp/work" && ./scripts/set-models.sh --all --model sp-all --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(space) --all in a path with a space exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -qx 'model: sp-all' "$sp/work/.claude/agents/dev-worker.md" || cf "(space) --all did not write dev-worker.md"

  cp -R "$SB_WORK/.claude" "$SB_TMP/claude.before"; cp "$lad" "$SB_TMP/ladder.before"
  for args in '--runners --model m-r --effort high' '--runners'; do
    rm -rf "$SB_TMP/rec-r"
    # shellcheck disable=SC2086  # the arguments are words by construction
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-r" ./scripts/set-models.sh $args 2>&1 )"; rc=$?
    [ "$rc" -eq 2 ] || cf "(runners) '$args' exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep -F 'unknown option' >/dev/null && cf "(runners) '$args' was refused as an unknown option, not by name"
    printf '%s\n' "$out" | grep '^Next:' | grep -F -- '--class' | grep -F -- '--all' | grep -F 'defaultModel' >/dev/null \
      || cf "(runners) '$args' was refused with no Next: that names --class, --all and a runner's own lines: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    grep -q 'refusal=runners-target-removed' "$SB_TMP/rec-r"/*.tsv 2>/dev/null || cf "(runners) '$args' left no refusal=runners-target-removed record"
  done
  diff -r "$SB_TMP/claude.before" "$SB_WORK/.claude" >/dev/null 2>&1 && cmp -s "$SB_TMP/ladder.before" "$lad" || cf "(runners) a refused call changed a file"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --help ) | grep -F 'refused by name (runners-target-removed)' >/dev/null || cf "(runners) --help does not say that --runners is refused"

  finish "set-models.sh --all writes every ladder class's pin and row, leaves an off-ladder definition and a project's own runner alone, and works in a path with a space; --runners is refused by name with its route and changes nothing"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --class <unknown>` REFUSES: nonzero exit, ONE progress record carrying
# refusal=, and NO FILE under .claude/ changed. A script that guessed at an unknown class, or wrote
# partial output before checking, would fail the "no file changed" half.
# =============================================================================
case_set_models_unknown_class_refuses() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh refuses an unknown class, countably and without writing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh refuses an unknown class, countably and without writing"; teardown; return; }

  local snapshot="$SB_TMP/claude.before2"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before2"

  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-unknown" ./scripts/set-models.sh --class not-a-real-class --model x --effort high 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "an unknown class exited 0"
  case "$out" in
    *not-a-real-class*) : ;;
    *) cf "the refusal does not name the unknown class: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  [ -n "$(cat "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null)" ] \
    || cf "no progress record was written for the refusal"
  grep -q 'refusal=' "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null \
    || cf "the refusal's record carries no refusal= extra: $(cat "$SB_TMP/rec-unknown"/*.tsv 2>/dev/null)"

  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "an unknown class still changed a file under .claude/: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before2" "$lad" || cf "an unknown class still changed process/MODELS.md"

  # (slug) --class takes the slug --list prints, never the ladder row's own name, and --help says so
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class 'PM-hat mint' --model x --effort high 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(slug) the ladder row's name 'PM-hat mint' was accepted as a class"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 ) | grep -E '^pm-mint[[:space:]]' >/dev/null \
    || cf "(slug) --list does not print the slug pm-mint"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --help 2>&1 )"
  printf '%s\n' "$out" | grep -F 'the slug `--list` prints' >/dev/null \
    || cf "(slug) --help does not say --class takes the slug --list prints"
  printf '%s\n' "$out" | grep -F 'exactly as the ladder row names it' >/dev/null \
    && cf "(slug) --help still says --class takes the ladder row's name, which is refused"

  finish "set-models.sh --class <unknown> exits nonzero, names the class, writes one refusal= progress record and changes no file, and --help says --class takes the slug --list prints"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --all` ON A PROJECT THAT REMOVED THE REFACTORER (a DELETE-IF-UNUSED member)
# succeeds and leaves the ladder and the remaining pins agreeing; and it is ALL-OR-NOTHING: one
# unwritable target (a pin with no model:/effort: pair) refuses before any file changes.
#   (a) refactorer-worker.md deleted: --all exits 0, says the Refactorer was skipped, removes its
#       blank ladder row, and every remaining class's pin matches its ladder row;
#   (b) dev-worker.md stripped of its pair: --all refuses and the whole .claude/ tree is unchanged.
#   (c) a row whose Model cell says DECLARED NONE: --all and --class leave the row and its pin byte for byte, say so, and --all writes the others.
#   (d) a name typed without backticks in the Model cell, then in the Effort cell: --all and --class refuse as ladder-cell-bare naming the row and the cell, and
#       nothing changes; `<fill in>` written there as the Next says, the same command writes each value into its own cell;
#   (d2) the same where the cell names something else in backticks further along, as the shipped QA row does: refused, and nothing changes;
#   (e) a Model cell holding `a \| b` and a second token after its first: only the first token of each cell is replaced.
#   (f) other tables around the ladder with bold class rows, one before it and one after, with and without backticks, and a class of the project's
#       own that begins with a kit label, standing first: --class and --all write the ladder's own row and leave every other line, and the
#       drift report reads that same row; a class whose ladder row is gone is refused though another table has a row for it, --all names it once and leaves
#       its pin, and `Dev (remark)` is still Dev's;
#   (g) a log below the ladder headed Model and Effort too, its XS row the bare label where the ladder's has a remark, with and without backticks: the ladder's row is written, the log is not.
# RED FIRST: (a) exits nonzero at the missing pin after rewriting the ladder rows; (b) leaves the
# ladder rows rewritten.
# =============================================================================
case_set_models_all_skips_a_removed_role_and_writes_nothing_on_refusal() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --all skips a removed role and is all-or-nothing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --all skips a removed role and is all-or-nothing"; teardown; return; }
  [ -f "$ad/refactorer-worker.md" ] || { _skp_absent "set-models.sh --all skips a removed role and is all-or-nothing" "this tree has no refactorer-worker.md" .claude/agents/refactorer-worker.md; teardown; return; }
  local out rc
  # (b) first, on the full tree: a pin the script cannot rewrite refuses before ANY write.
  local snapshot="$SB_TMP/claude.before-b"
  cp "$ad/dev-worker.md" "$SB_TMP/dev-worker.orig"
  awk '!/^model:/' "$ad/dev-worker.md" > "$ad/dev-worker.md.new" && mv "$ad/dev-worker.md.new" "$ad/dev-worker.md"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before-b"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-b --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) --all over a pin with no model: line exited 0"
  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] || cf "(b) the refused --all still changed files: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before-b" "$lad" || cf "(b) the refused --all still changed process/MODELS.md"
  cp "$SB_TMP/dev-worker.orig" "$ad/dev-worker.md"

  # (a) the project removed the Refactorer role.
  rm -f "$ad/refactorer-worker.md"
  local refrow; refrow="$(grep -E '^\| \*\*Refactorer' "$lad")"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --all exited $rc with the Refactorer removed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'skipped' >/dev/null \
    || cf "(a) --all does not say it skipped the removed Refactorer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -n "$refrow" ] || cf "(a) the fixture's Refactorer ladder row is absent before the run"
  grep -qE '^\| \*\*Refactorer' "$lad" && cf "(a) the removed role's blank ladder row is still in the ladder"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'row' | grep -i 'removed' >/dev/null \
    || cf "(a) --all does not say it removed the blank Refactorer ladder row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qx 'model: m-a' "$ad/dev-worker.md" || cf "(a) dev-worker.md was not moved to m-a"
  _run_model_pins_vs_ladder "$ad" "$lad"
  [ "${MPL_CHECKED:-0}" -ge 1 ] || cf "(a) the ladder/pin comparison checked no class"
  [ -f "$ad/refactorer-worker.md" ] && cf "(a) --all recreated the removed pin file"

  # (c) the project has no use for the cleanup class.
  local target
  awk 'index($0, "| **Cleanup / classifier**") == 1 { print "| **Cleanup / classifier** | DECLARED NONE | `low` |"; next } { print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
  grep -F 'DECLARED NONE | `low`' "$lad" >/dev/null || _fixture_die "the ladder has no Cleanup row to declare"
  cp "$lad" "$SB_TMP/lad.c"; cp "$ad/cleanup-worker.md" "$SB_TMP/cleanup.c"
  for target in "--class cleanup" --all; do
    out="$( cd "$SB_WORK" && ./scripts/set-models.sh $target --model m-c --effort high 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] && grep -F 'cleanup skipped' <<< "$out" | grep -F 'DECLARED NONE' >/dev/null || cf "(c) $target exited $rc or does not say the declared row was skipped: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ "$(grep -F '**Cleanup' "$lad")" = "$(grep -F '**Cleanup' "$SB_TMP/lad.c")" ] && cmp -s "$SB_TMP/cleanup.c" "$ad/cleanup-worker.md" || cf "(c) $target changed the row that says DECLARED NONE, or its pin: $(grep -F '**Cleanup' "$lad")"
  done
  grep -E '^\| \*\*Dev' "$lad" | grep -F '`m-c`' >/dev/null && grep -qx 'model: m-c' "$ad/dev-worker.md" || cf "(c) --all did not write the Dev row and pin"

  # (d) a cell with no token has no value to replace.
  local cell row
  for cell in Model Effort; do
    row='| **QA** | `m-c` | high, more for risk |'; [ "$cell" = Effort ] || row='| **QA** | opus-x | `high` more for risk |'
    awk -v r="$row" 'index($0, "| **QA**") == 1 { print r; next } { print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
    rm -rf "$SB_TMP/claude.d"; cp -R "$SB_WORK/.claude" "$SB_TMP/claude.d"; cp "$lad" "$SB_TMP/lad.d"
    for target in "--class qa" --all; do
      out="$( cd "$SB_WORK" && ./scripts/set-models.sh $target --model m-d --effort low 2>&1 )"; rc=$?
      [ "$rc" -eq 1 ] && grep -F "'QA' row" <<< "$out" | grep -F "cell ($cell)" | grep -F "line $(grep -nF '| **QA**' "$lad" | cut -d: -f1) of" >/dev/null && grep -F 'Next: ' <<< "$out" | grep -F '`<fill in>`' >/dev/null \
        || cf "(d) $target over a bare $cell cell exited $rc, or names no line, row, cell and form: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
      cmp -s "$SB_TMP/lad.d" "$lad" && diff -r "$SB_TMP/claude.d" "$SB_WORK/.claude" >/dev/null || cf "(d) $target refused over a bare $cell cell and still changed a file: $(grep -F '| **QA**' "$lad")"
    done
    sed -e '/^| \*\*QA\*\*/s/opus-x/`<fill in>`/' -e '/^| \*\*QA\*\*/s/| high,/| `<fill in>`,/' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
    out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class qa --model m-d --effort low 2>&1 )"; rc=$?
    row='| **QA** | `m-d` | `low`, more for risk |'; [ "$cell" = Effort ] || row='| **QA** | `m-d` | `low` more for risk |'
    [ "$rc" -eq 0 ] && grep -qxF "$row" "$lad" || cf "(d) the Next followed for the $cell cell exits $rc or writes another row: $(grep -F '| **QA**' "$lad")"
  done
  # (d2) a name in backticks further along a cell is not the cell's value: the shipped QA row names `Major` there.
  for cell in Model Effort; do
    row='| **QA** | `m-c` | high default; higher for `Major` reviews |'; [ "$cell" = Effort ] || row='| **QA** | opus-x, not `m-old` | `high` |'
    awk -v r="$row" 'index($0, "| **QA**") == 1 { print r; next } { print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
    rm -rf "$SB_TMP/claude.d"; cp -R "$SB_WORK/.claude" "$SB_TMP/claude.d"; cp "$lad" "$SB_TMP/lad.d"
    for target in "--class qa" --all; do
      out="$( cd "$SB_WORK" && ./scripts/set-models.sh $target --model m-d --effort low 2>&1 )"; rc=$?
      [ "$rc" -eq 1 ] && grep -F "'QA' row" <<< "$out" | grep -F "cell ($cell)" >/dev/null && grep -F 'Next: ' <<< "$out" | grep -F '`<fill in>`' >/dev/null \
        || cf "(d2) $target over a $cell cell that opens with a bare name exited $rc: $(grep -F '| **QA**' "$lad")"
      cmp -s "$SB_TMP/lad.d" "$lad" && diff -r "$SB_TMP/claude.d" "$SB_WORK/.claude" >/dev/null || cf "(d2) $target over a $cell cell that opens with a bare name changed a file: $(grep -F '| **QA**' "$lad")"
      cp "$SB_TMP/lad.d" "$lad"
    done
    sed -e '/^| \*\*QA\*\*/s/opus-x/`<fill in>`/' -e '/^| \*\*QA\*\*/s/| high default/| `<fill in>` default/' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
    out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class qa --model m-d --effort low 2>&1 )"; rc=$?
    row='| **QA** | `m-d` | `low` default; higher for `Major` reviews |'; [ "$cell" = Effort ] || row='| **QA** | `m-d`, not `m-old` | `low` |'
    [ "$rc" -eq 0 ] && grep -qxF "$row" "$lad" || cf "(d2) the Next followed for the $cell cell exits $rc or writes another row: $(grep -F '| **QA**' "$lad")"
  done
  # (d3) emphasis around the name is part of the cell, not words before it; a bare name in bold is still no value.
  cp "$lad" "$SB_TMP/lad.d3"
  row='| **QA** | **`m-c`** | _`high`_ default; higher for `Major` reviews |'
  awk -v r="$row" 'index($0, "| **QA**") == 1 { print r; next } { print }' "$SB_TMP/lad.d3" > "$lad"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class qa --model m-d --effort low 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] && grep -qxF '| **QA** | **`m-d`** | _`low`_ default; higher for `Major` reviews |' "$lad" \
    || cf "(d3) a name inside emphasis exits $rc or is written wrong: $(grep -F '| **QA**' "$lad")"
  row='| **QA** | `m-c` | **high** default; higher for `Major` reviews |'
  awk -v r="$row" 'index($0, "| **QA**") == 1 { print r; next } { print }' "$SB_TMP/lad.d3" > "$lad"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class qa --model m-d --effort low 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] && grep -qxF "$row" "$lad" || cf "(d3) a bare name in bold exits $rc: $(grep -F '| **QA**' "$lad")"
  cp "$SB_TMP/lad.d3" "$lad"
  # (e) two tokens in one cell, one of them holding an escaped pipe.
  awk 'index($0, "| **QA**") == 1 { print "| **QA** | `a \\| b`, then `c` | `d` or `e` |"; next } { print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"
  grep -qF '`a \| b`' "$lad" || _fixture_die "the escaped pipe did not reach the ladder"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class qa --model m-e --effort low 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] && grep -qxF '| **QA** | `m-e`, then `c` | `low` or `e` |' "$lad" || cf "(e) exit $rc; the row reads: $(grep -F '| **QA**' "$lad")"

  # (f) the ladder's own row, and no other.
  local want devrow='| **Dev** | `m-e` | `low` default |'
  { printf '| Class | What it does | Seat |\n| --- | --- | --- |\n| **Dev** | `writes` | `code` |\n| **QA** | reads | code |\n\n'
    awk -v r="$devrow" 'index($0, "| **Dev**") == 1 { print "| **DevOps** | by hand | by hand |"; print "| **Dev_two** | `own-m` | `own-e` |"; print r; next } { print }' "$lad"
    printf '\n## What changed\n\n| Class | When | Why |\n| --- | --- | --- |\n| **Dev** | 2026-11-01 | moved up after two reworks |\n| **QA** | `2026-11-02` | `m-old` was slow |\n| **Spike / probe** | `2026-11-03` | `dropped` |\n'
  } > "$SB_TMP/lad.f"
  grep -qF '| **DevOps**' "$SB_TMP/lad.f" || _fixture_die "the ladder has no Dev row to stand a second class beside"
  cp "$SB_TMP/lad.f" "$lad"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model m-f --effort high 2>&1 )"; rc=$?
  want="$(awk -v r="$devrow" '$0 == r { print "| **Dev** | `m-f` | `high` default |"; next } { print }' "$SB_TMP/lad.f")"
  [ "$rc" -eq 0 ] && [ "$(cat "$lad")" = "$want" ] || cf "(f) --class dev exited $rc, or wrote another row than the ladder's own: $(printf '%s' "$out" | head -1 | cut -c1-200) $(diff "$SB_TMP/lad.f" "$lad" | grep '^[<>]' | tr '\n' ';' | cut -c1-500)"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-g --effort medium 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] && grep -qxF '| **Dev** | `m-g` | `medium` default |' "$lad" && grep -qxF '| **QA** | `m-g`, then `c` | `medium` or `e` |' "$lad" || cf "(f) --all exited $rc, or the ladder's rows are not written: $(printf '%s' "$out" | head -1 | cut -c1-200)"
  want='^\| \*\*((Dev|QA)\*\* \| (`writes`|reads|2026|`2026)|DevOps|Dev_two|Spike / probe\*\* \| `2026)'
  [ "$(grep -cE "$want" "$SB_TMP/lad.f")" -eq 7 ] || _fixture_die "the rows around the ladder are not the seven this case set up"
  [ "$(grep -E "$want" "$lad")" = "$(grep -E "$want" "$SB_TMP/lad.f")" ] || cf "(f) a row outside the ladder, or of the project's own class, was changed: $(diff "$SB_TMP/lad.f" "$lad" | grep '^>' | tr '\n' ';' | cut -c1-500)"
  out="$( . "$SB_WORK/scripts/lib/model-pins.sh"; kit_model_drift "$SB_WORK" )"
  grep -E '⚠ (dev|qa|spike)-worker' <<< "$out" >/dev/null && cf "(f) the drift report reads another row than the one written: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  awk '/^\| \*\*Spike/ && !/2026/ { next } { sub(/^\| \*\*Dev\*\* \| `m-g`/, "| **Dev (default)** | `m-g`"); print }' "$lad" > "$lad.new" && mv "$lad.new" "$lad"; cp "$lad" "$SB_TMP/lad.f2"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class spike --model m-h --effort low 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] && grep -F 'is not a class this project' <<< "$out" >/dev/null && cmp -s "$lad" "$SB_TMP/lad.f2" || cf "(f) a class only another table names: exit $rc, or a file changed: $(printf '%s' "$out" | head -1 | cut -c1-200)"
  cp "$ad/spike-worker.md" "$SB_TMP/spike.f"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-i --effort low 2>&1 >/dev/null )"; rc=$?
  [ "$rc" -eq 0 ] && [ "$(grep -c 'passed over' <<< "$out")" -eq 1 ] && grep -F 'spike passed over: no ladder row opens **Spike / probe**' <<< "$out" >/dev/null && cmp -s "$SB_TMP/spike.f" "$ad/spike-worker.md" \
    || cf "(f) --all with no Spike row exited $rc, does not name that class alone on stderr, or changed its pin: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model m-h --effort low ) >/dev/null 2>&1
  grep -qxF '| **Dev (default)** | `m-h` | `low` default |' "$lad" || cf "(f) a Dev row with a remark in its bold label is not written: $(grep -F '| **Dev' "$lad" | tr '\n' ';')"

  # (g) a log below, under the ladder's own headings.
  local log
  grep -F '| **XS / mechanical (' "$SB_TMP/lad.f" >/dev/null || _fixture_die "the ladder's XS row carries no remark in its bold label"
  for log in '| **Dev** | m-old | high | 2026-11-01 |@| **XS / mechanical** | m-old | low | 2026-11-02 |' '| **Dev** | `m-old` | `high` | 2026-11-01 |@| **XS / mechanical** | `m-old` | `low` | 2026-11-02 |'; do
    log="$(tr '@' '\n' <<< "$log")"
    for target in "--class xs-mechanical" --all; do
      { cat "$SB_TMP/lad.f"; printf '\n## Log\n\n| Class | Model | Effort | When |\n| --- | --- | --- | --- |\n%s\n' "$log"; } > "$lad"
      out="$( cd "$SB_WORK" && ./scripts/set-models.sh $target --model m-j --effort medium 2>&1 )"; rc=$?
      [ "$rc" -eq 0 ] && grep -F '| **XS / mechanical (' "$lad" | grep -F '| `m-j` | `medium`' >/dev/null && [ "$(tail -n 2 "$lad")" = "$log" ] \
        || cf "(g) $target over a log headed Model and Effort exited $rc, or wrote the log or not the ladder: $(printf '%s' "$out" | head -1 | cut -c1-200) $(grep -F '**XS' "$lad" | tr '\n' ';')"
    done
  done

  finish "set-models.sh --all with the Refactorer removed exits 0, says it skipped the Refactorer, removes its blank ladder row and leaves the ladder and every remaining pin agreeing; a pin it cannot rewrite, or a Model or Effort cell with no name in backticks, refuses before any file changes, and each value goes into its own cell of the class's row in the ladder's own table"
  teardown
}

# =============================================================================
# CASE — A REMOVED ROLE'S LADDER ROW IS DELETED WHILE BLANK AND KEPT ONCE FILLED.
#   (a) Refactorer pin removed, its row blank: --all deletes that row only, writes the other rows,
#       says so, and a second --all changes nothing;
#   (b) the same removal with the row already filled: the row stays, byte for byte, and the output
#       reports it as left.
# RED FIRST: (a) finds the blank row still in the ladder.
# =============================================================================
case_set_models_removed_role_ladder_row_goes_only_while_blank() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh drops a removed role's blank ladder row only" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/set-models.sh" ] || { cf "scripts/set-models.sh is absent or not executable"; finish "set-models.sh drops a removed role's blank ladder row only"; teardown; return; }
  [ -f "$ad/refactorer-worker.md" ] && grep -qE '^\| \*\*Refactorer' "$lad" || { _skp_absent "set-models.sh drops a removed role's blank ladder row only" "this tree has no refactorer-worker.md, or no ladder row for it" .claude/agents/refactorer-worker.md; teardown; return; }
  local out rc after
  rm -f "$ad/refactorer-worker.md"
  cp "$lad" "$SB_TMP/lad.filled"
  _fill_ladder_row "$SB_TMP/lad.filled" Refactorer m-keep e-keep
  grep -qF '`m-keep`' "$SB_TMP/lad.filled" || _fixture_die "the test filler did not fill the Refactorer row"

  # (a) blank row.
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qE '^\| \*\*Refactorer' "$lad" && cf "(a) the blank Refactorer row is still in the ladder"
  grep -E '^\| \*\*Dev' "$lad" | grep -F '`m-a`' >/dev/null || cf "(a) the Dev row was not written"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'row' | grep -i 'removed' >/dev/null \
    || cf "(a) the output does not say the row was removed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cp "$lad" "$SB_TMP/lad.once"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-a --effort medium >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the second --all exited $rc"
  cmp -s "$SB_TMP/lad.once" "$lad" || cf "(a) a second --all changed the ladder"

  # (b) filled row.
  cp "$SB_TMP/lad.filled" "$lad"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --all --model m-b --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --all exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  after="$(grep -E '^\| \*\*Refactorer' "$lad")"
  [ "$after" = "$(grep -E '^\| \*\*Refactorer' "$SB_TMP/lad.filled")" ] || cf "(b) the filled Refactorer row was changed or removed: $after"
  printf '%s' "$out" | grep -i 'refactorer' | grep -i 'left' >/dev/null \
    || cf "(b) the output does not say the filled row was left: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  finish "set-models.sh --all deletes a removed role's ladder row while it is blank, writes the other rows, says so and is idempotent; a filled row stays and is reported"
  teardown
}

# =============================================================================
# CASE — set-models.sh AND kit-upgrade.sh's --help text names the surplus-positional case
#        under exit 1, apart from exit 2 (an unknown option) — the same distinction
#        finish-pr.sh's --help already spells out by name.
#
# Before this case, both scripts' only exit-status sentence was "a usage error exits 2, any
# other refusal 1" — a naive reader could not predict that a surplus positional (which LOOKS
# like a usage error) exits 1, not 2.
# =============================================================================
case_set_models_and_kit_upgrade_help_name_the_surplus_argument_exit() {
  cf_reset
  make_sandbox
  local sm="$SB_WORK/scripts/set-models.sh" ku="$SB_WORK/scripts/kit-upgrade.sh"
  [ -x "$sm" ] || cf "scripts/set-models.sh is absent or not executable — the kit ships it"
  [ -x "$ku" ] || cf "scripts/kit-upgrade.sh is absent or not executable — the kit ships it"

  # arm 1: --help text names the surplus-argument case under exit 1
  local help_sm help_ku
  help_sm="$( "$sm" --help 2>&1 )"
  help_ku="$( "$ku" --help 2>&1 )"
  printf '%s\n' "$help_sm" | grep -i 'surplus' >/dev/null \
    || cf "set-models.sh --help does not name a surplus/positional argument case at all: $(printf '%s' "$help_sm" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$help_ku" | grep -i 'surplus' >/dev/null \
    || cf "kit-upgrade.sh --help does not name a surplus/positional argument case at all: $(printf '%s' "$help_ku" | tr '\n' '|' | cut -c1-300)"

  # arm 2: the ACTUAL exit codes match what the help text now claims — a surplus positional is 1,
  # an unknown option is 2, for both scripts.
  local rc
  ( cd "$SB_WORK" && "$sm" surplus-positional >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 1 ] || cf "set-models.sh with a surplus positional exited $rc, not 1"
  ( cd "$SB_WORK" && "$sm" --bogus-option >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 2 ] || cf "set-models.sh with an unknown option exited $rc, not 2"

  ( cd "$SB_WORK" && "$ku" --into . surplus-positional >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 1 ] || cf "kit-upgrade.sh with a surplus positional exited $rc, not 1"
  ( cd "$SB_WORK" && "$ku" --bogus-option >/dev/null 2>&1 ); rc=$?
  [ "$rc" -eq 2 ] || cf "kit-upgrade.sh with an unknown option exited $rc, not 2"

  finish "set-models.sh and kit-upgrade.sh --help each name the surplus-argument case under exit 1, apart from exit 2 (an unknown option), and the real exit codes match"
  teardown
}

# =============================================================================
# CASE — THE MODEL-SEAM FIXTURE DOES NOT INHERIT THE LIVE TREE'S MODEL STATE.
#
# A project that ran set-models.sh carries a filled ladder and other pins.
# The cases that test the seam must start from the same sandbox on that tree as on a pristine one,
# or they test the tree's choices (and an adopter's own self-test turns red after the documented
# seam). This seeds a sandbox from the real tree, then from a copy of it that set-models.sh --all
# has been run over, and the two must be identical. THE EXPECTATION IS DERIVED FROM THE FIRST SEED,
# taken before the seam runs, never from the tree the second seed reads.
# =============================================================================
case_model_seam_fixtures_ignore_live_model_state() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "the model-seam fixture ignores the live tree's model state" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local before="$SB_TMP/seed.before" used="$SB_TMP/used-tree" real_root="$REAL_REPO_ROOT" d out rc
  cp -R "$SB_WORK/.claude" "$before"; cp "$lad" "$SB_TMP/seed.ladder.before"

  # A copy of the real tree's harness directory, then the seam run over it the way an adopter runs it.
  mkdir -p "$used"
  for d in "$real_root/_claude" "$real_root/.claude"; do
    [ -d "$d/agents" ] && cp -R "$d" "$used/$(basename "$d")"
  done
  cp -R "$REAL_SCRIPTS" "$used/scripts"
  mkdir -p "$used/process" && cp "$real_root/process/MODELS.md" "$used/process/MODELS.md"
  cp "$real_root/process/KIT-MANIFEST" "$used/process/" 2>/dev/null   # what a removed Refactorer is read from
  out="$( cd "$used" && ./scripts/set-models.sh --all --model used-model --effort xhigh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "set-models.sh --all refused over the copy of the real tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -rq 'used-model' "$used"/.claude "$used"/_claude 2>/dev/null && grep -q 'used-model' "$used/process/MODELS.md" \
    || _fixture_die "set-models.sh --all left no 'used-model' in the copy — the precondition this case needs did not take"

  # Seed again, from the used tree.
  rm -rf "$SB_WORK/.claude" "$SB_WORK/process/MODELS.md"
  REAL_REPO_ROOT="$used"
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  REAL_REPO_ROOT="$real_root"
  local d2; d2="$(diff -r "$before" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d2" ] \
    || cf "the seeded sandbox differs when the real tree ran set-models.sh --all: $(printf '%s' "$d2" | tr '\n' '|' | cut -c1-300)"
  grep -rq 'used-model' "$SB_WORK/.claude" "$lad" 2>/dev/null \
    && cf "the seeded sandbox carries the used tree's model into the fixture"
  d2="$(diff "$SB_TMP/seed.ladder.before" "$lad" 2>&1)"
  [ -z "$d2" ] || cf "the seeded ladder (process/MODELS.md) differs when the real tree ran set-models.sh --all: $(printf '%s' "$d2" | tr '\n' '|' | cut -c1-300)"

  # A PROJECT THAT REMOVED THE REFACTORER, before and after its first set-models.sh: the ladder's row for that role is there, then gone.
  local gone="$SB_TMP/gone-tree" r
  rm -rf "$used"; mkdir -p "$gone/process"
  for d in "$real_root/_claude" "$real_root/.claude"; do
    [ -d "$d/agents" ] && cp -R "$d" "$gone/.claude"
  done
  cp -R "$REAL_SCRIPTS" "$gone/scripts"; cp "$real_root/process/MODELS.md" "$gone/process/MODELS.md"
  rm -f "$gone/.claude/roles/refactorer.md" "$gone/.claude/agents/refactorer-worker.md"
  printf 'aa  .claude/roles/refactorer.md  KIT  DELETE-IF-UNUSED\nbb  .claude/agents/refactorer-worker.md  KIT  DELETE-IF-UNUSED\n' > "$gone/process/KIT-MANIFEST"
  grep -q "^$KIT_STAMP_MARK" "$gone/scripts/config.sh" || printf '%s\n' "$KIT_STAMP_MARK" >> "$gone/scripts/config.sh"
  if ! grep -qF '| **Refactorer' "$gone/process/MODELS.md"; then   # this tree's own set-models.sh took the row already
    awk '{ print } /^\| \*\*Orchestrator/ { print "| **Refactorer** | `<fill in>` | `<fill in>` |" }' "$real_root/process/MODELS.md" > "$gone/process/MODELS.md"
  fi
  _blank_ladder_row "$gone/process/MODELS.md" Refactorer   # set-models.sh leaves a filled row of a removed role
  for r in before after; do
    [ "$r" = before ] || { out="$( cd "$gone" && ./scripts/set-models.sh --all --model used-model --effort xhigh 2>&1 )" \
      || _fixture_die "set-models.sh --all refused over the copy without the Refactorer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      ! grep -qF '| **Refactorer' "$gone/process/MODELS.md" || _fixture_die "set-models.sh --all kept the removed Refactorer's row, so the two seeds below could not differ"; }
    rm -rf "$SB_WORK/.claude" "$SB_WORK/process/MODELS.md"
    REAL_REPO_ROOT="$gone" REAL_SCRIPTS="$gone/scripts" _seed_provisioning_sandbox >/dev/null || _fixture_die "_seed_provisioning_sandbox died; its message is above"
    cp "$lad" "$SB_TMP/seed.gone.$r"
  done
  d2="$(diff "$SB_TMP/seed.gone.before" "$SB_TMP/seed.gone.after" 2>&1)"
  [ -z "$d2" ] || cf "in a project that removed the Refactorer the seeded ladder differs once set-models.sh --all has run: $(printf '%s' "$d2" | tr '\n' '|' | cut -c1-300)"

  finish "the model-seam fixture seeds the same sandbox from a tree that already ran set-models.sh --all as from one that did not, the Refactorer removed or not"
  teardown
}

# =============================================================================
# CASE — `set-models.sh --list` IS READ-ONLY.
# =============================================================================
case_set_models_list_changes_nothing() {
  cf_reset
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "set-models.sh --list changes nothing" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh"
  [ -x "$sm" ] || { cf "scripts/set-models.sh is absent or not executable — the kit ships it"; finish "set-models.sh --list changes nothing"; teardown; return; }

  local snapshot="$SB_TMP/claude.before3"
  cp -R "$SB_WORK/.claude" "$snapshot"; cp "$lad" "$SB_TMP/ladder.before3"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "--list exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *dev*Dev*) : ;; *) cf "--list output does not appear to list the 'dev' class: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac

  local d; d="$(diff -r "$snapshot" "$SB_WORK/.claude" 2>&1)"
  [ -z "$d" ] \
    || cf "--list changed a file under .claude/: $(printf '%s' "$d" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/ladder.before3" "$lad" || cf "--list changed process/MODELS.md"

  finish "set-models.sh --list exits 0, names the classes, and changes no file"
  teardown
}

# =============================================================================
# CASE — set-models.sh READS THE LADDER FROM process/MODELS.md, AND REFUSES A TREE WHERE THAT HOME IS MISSING OR THE
# ROWS ARE STILL IN THE ROLE DOC. The ladder is the project's own file, so an upgrade never replaces it; the role doc keeps
# the contract and its rider. Rows, each on a fresh copy of the seeded sandbox, each refusal exiting 1 with a Next:, one
# refusal= record and no file changed:
#   (missing)  no process/MODELS.md: --class and --list refuse as ladder-home-missing, naming the file;
#   (empty)    a process/MODELS.md with no ladder row: the same refusal;
#   (unmoved)  ladder rows in orchestrator.md § Model & effort contract beside a filled home: ladder-unmoved, naming both
#              files, so two tables never both stand; with no home as well, the Next: restores process/MODELS.md first;
#              (unmoved-spaced) the same for rows a table formatter spaced otherwise; both are in the drift report too;
#   (spaced)   a process/MODELS.md whose rows open `|**` or `|  **` is a ladder like any other: --class writes the row where it stands,
#              keeping its spacing, --list names the class as in the ladder and the drift report compares its cells;
# (missing), (empty) and (unmoved) fail on a set-models.sh that reads orchestrator.md's table, which writes in all three.
# =============================================================================
case_set_models_refuses_a_missing_or_unmoved_ladder_home() {
  cf_reset
  make_sandbox
  local L="set-models.sh refuses a missing or rowless process/MODELS.md as ladder-home-missing and ladder rows left in orchestrator.md, however spaced, as ladder-unmoved, each with a Next:, a record and no file changed; it writes a ladder row whose spacing a formatter set"
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "$L" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/set-models.sh" ] || { cf "scripts/set-models.sh is absent or not executable"; finish "$L"; teardown; return; }
  local orch="$SB_WORK/.claude/roles/orchestrator.md" base="$SB_TMP/sm-base" row out rc rule n
  grep -qE '^\| \*\*Dev' "$lad" || _fixture_die "case_set_models_refuses_a_missing_or_unmoved_ladder_home: the seeded process/MODELS.md has no Dev row"
  # The precondition, set rather than assumed: the role doc holds no ladder row (the table lives in process/MODELS.md).
  awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } !(s && /^\| \*\*/) { print }' "$orch" > "$orch.new" && mv "$orch.new" "$orch"
  awk '/^## / { s = ($0 ~ /^## Model & effort contract/) } s && /^\| \*\*/ { f = 1 } END { exit !f }' "$orch" \
    && _fixture_die "case_set_models_refuses_a_missing_or_unmoved_ladder_home: the sandbox's orchestrator.md still holds ladder rows after they were removed"
  cp -R "$SB_WORK" "$base"
  # <row>;<rule>;<set-models arguments>
  while IFS=';' read -r row rule args; do
    [ -n "$row" ] || continue
    rm -rf "$SB_WORK" && cp -R "$base" "$SB_WORK"
    case "$row" in
      missing*) rm -f "$SB_WORK/process/MODELS.md" ;;
      empty)    awk '!/^\| \*\*/' "$base/process/MODELS.md" > "$SB_WORK/process/MODELS.md" ;;
      unmoved*) awk '{ print } /^## Model & effort contract/ { print ""; print "| Role / work class | Model | Effort |"; print "| --- | --- | --- |"; print "| **Dev** | `m-old` | `e-old` |" }' \
                  "$base/.claude/roles/orchestrator.md" > "$SB_WORK/.claude/roles/orchestrator.md"
                [ "$row" != unmoved-nohome ] || rm -f "$SB_WORK/process/MODELS.md"
                [ "$row" != unmoved-spaced ] || { sed 's/^| \*\*Dev\*\*/|**Dev**/' "$SB_WORK/.claude/roles/orchestrator.md" > "$orch.new" && mv "$orch.new" "$SB_WORK/.claude/roles/orchestrator.md"; } ;;
    esac
    cp -R "$SB_WORK" "$SB_TMP/sm-before"
    rm -rf "$SB_TMP/sm-rec"
    # shellcheck disable=SC2086
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/sm-rec" ./scripts/set-models.sh $args 2>&1 )"; rc=$?
    [ "$rc" -eq 1 ] || cf "($row) exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep -F 'process/MODELS.md' >/dev/null || cf "($row) the refusal does not name process/MODELS.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    case "$row" in unmoved*) printf '%s\n' "$( . "$SB_WORK/scripts/lib/model-pins.sh" && kit_model_blank_rows "$SB_WORK" )" | grep -F 'ladder rows still stand' >/dev/null || cf "($row) the drift report does not say that rows still stand in the role doc" ;; esac
    case "$row" in unmoved*) printf '%s\n' "$out" | grep -F 'orchestrator.md' >/dev/null || cf "($row) the refusal does not name orchestrator.md, where the rows still are: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
    # With the home missing too, the route starts by restoring it: there is nowhere to move the rows to.
    [ "$row" != unmoved-nohome ] || printf '%s\n' "$out" | grep '^Next:' | grep -F 'restore process/MODELS.md' >/dev/null \
      || cf "($row) the Next: does not say to restore process/MODELS.md before moving the rows: $(printf '%s' "$out" | grep '^Next:' | cut -c1-240)"
    printf '%s\n' "$out" | grep '^Next:' >/dev/null || cf "($row) the refusal names no Next:: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    n="$(cat "$SB_TMP/sm-rec"/*.tsv 2>/dev/null | grep -c "refusal=$rule" || true)"
    [ "${n:-0}" -eq 1 ] || cf "($row) $n record(s) carry refusal=$rule, want 1: $(cat "$SB_TMP/sm-rec"/*.tsv 2>/dev/null | tr '\n' '|' | cut -c1-240)"
    diff -r -x .git "$SB_TMP/sm-before" "$SB_WORK" >/dev/null 2>&1 \
      || cf "($row) the refused run changed the tree: $(diff -r -x .git "$SB_TMP/sm-before" "$SB_WORK" 2>&1 | head -4 | tr '\n' '|' | cut -c1-240)"
    rm -rf "$SB_TMP/sm-before"
  done <<'SM_HOME_ROWS'
missing;ladder-home-missing;--class dev --model m-x --effort high
missing-list;ladder-home-missing;--list
missing-all;ladder-home-missing;--all --model m-x --effort high
empty;ladder-home-missing;--class dev --model m-x --effort high
unmoved;ladder-unmoved;--class dev --model m-x --effort high
unmoved-nohome;ladder-unmoved;--class dev --model m-x --effort high
unmoved-spaced;ladder-unmoved;--class dev --model m-x --effort high
SM_HOME_ROWS
  # (spaced)
  rm -rf "$SB_WORK" && cp -R "$base" "$SB_WORK"
  sed -e 's/^| \*\*Dev/|**Dev/' -e 's/^| \*\*QA/|  **QA/' "$base/process/MODELS.md" > "$SB_WORK/process/MODELS.md"
  out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model m-x --effort high 2>&1 && ./scripts/set-models.sh --class qa --model m-y --effort high 2>&1 )" \
    || cf "(spaced) --class refused a ladder over its rows' spacing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep '^|\*\*Dev.*`m-x`.*`high`' "$SB_WORK/process/MODELS.md" >/dev/null && grep '^|  \*\*QA.*`m-y`.*`high`' "$SB_WORK/process/MODELS.md" >/dev/null \
    || cf "(spaced) the two rows were not written where they stand: $(grep -E '\*\*(Dev|QA)' "$SB_WORK/process/MODELS.md" | tr '\n' '|' | cut -c1-240)"
  ( cd "$SB_WORK" && ./scripts/set-models.sh --list 2>&1 ) | grep -E '^dev .*\(in the ladder\)' >/dev/null || cf "(spaced) --list does not name dev as in the ladder"
  out="$( . "$SB_WORK/scripts/lib/model-pins.sh"; kit_model_ladder_cell "$SB_WORK/process/MODELS.md" Dev model; kit_model_ladder_cell "$SB_WORK/process/MODELS.md" QA model )"
  [ "$out" = "m-x
m-y" ] || cf "(spaced) the drift report's reader finds '$(printf '%s' "$out" | tr '\n' ' ')' in the two rows, want m-x m-y"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE AGENT-FACING PROSE THE KIT MOST DEPENDS ON IS READ BY SOMETHING.
#
# The role docs and `.claude/agents/` carry ruling-protected sentences that seats copy
# verbatim. PRESENCE, PER FILE: deletion is the defect, and a total hides a single file that
# lost the rider.
#
# WHAT THIS CANNOT DO (doctrine/negative-claims.md): it WILL NOT NOTICE A RIDER THAT IS
# PRESENT AND WRONG. It sees deletion and a new file that never carried the rule, not meaning.
# =============================================================================
case_agent_prose_carries_its_riders() {
  cf_reset
  make_sandbox
  local adir="$REAL_REPO_ROOT/.claude/agents" rdir="$REAL_REPO_ROOT/.claude/roles"
  local f base n=0 r

  # The riders are the seat rule's two declared tokens, the ones
  # case_provisioning_ceiling_keeps_the_seat_rule matches.
  local rider1='human-partnered' rider2='provisionable'

  if [ ! -d "$adir" ]; then
    skp "the agent-facing prose carries its riders" ".claude/agents/ is absent — this project ships no leaf-worker definitions"
    teardown; return
  fi

  for f in "$adir"/*.md; do
    [ -f "$f" ] || continue
    base="$(basename "$f")"; n=$(( n + 1 ))
    for r in "$rider1" "$rider2"; do
      grep -qF "$r" "$f" \
        || cf "$base carries no '$r' — every other leaf-worker definition states the provisioning rider, and a definition that lost it tells its worker nothing about the ceiling it must not exceed"
    done
    # A leaf worker says it is one. The tools list is the mechanism; the sentence is what
    # the agent reads, and only the sentence travels into a hand-written definition.
    grep -qiE 'leaf worker|do not spawn' "$f" \
      || cf "$base does not say it is a leaf worker — the absent spawn tools are the mechanism, and the sentence is the only half a hand-written sibling would copy"
  done

  # ── INSTRUMENT CHECK: a loop over an empty directory reports full coverage.
  [ "$n" -ge 5 ] \
    || cf "only $n leaf-worker definition(s) were read — expected at least 5. The glob stopped matching, so 'every one carries the rider' is true of almost nothing"

  # THE ROLE DOCS, same rider, same reason — and this is the half that had NO reader at all.
  local rn=0
  if [ -d "$rdir" ]; then
    for f in "$rdir"/*.md; do
      [ -f "$f" ] || continue
      base="$(basename "$f")"; rn=$(( rn + 1 ))
      grep -qF "$rider1" "$f" \
        || cf "role doc $base carries no '$rider1' — the seat-vs-worker distinction is what stops a role being provisioned like a leaf, and it is stated nowhere else in the file"
    done
    [ "$rn" -ge 4 ] \
      || cf "only $rn role doc(s) were read — expected at least 4"
  fi

  finish "every one of the $n leaf-worker definitions and $rn role docs carries the provisioning rider, per FILE rather than in total — a total hides the silent singular fall. NOT COVERED: a rider that is present and WRONG; this reads for deletion, not for meaning"
  teardown
}
