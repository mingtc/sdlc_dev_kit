# KIT-CLASS: MIXED — self-test harness, the board-property landing refusals. See
# process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/board-properties.sh — sourced by scripts/test/run.sh, never run on its own.
# finish-pr.sh and subtask.sh refuse a landing that INTRODUCES a finding in one of check-board.sh's
# arms [d] [i] [l] [p] [r] [q], through lib/qa-gate.sh's kit_board_property_check — the same
# functions the arms run (lib/board-properties.sh). Every row below is ONE landing, run in the
# kit's real order: the card is minted at in_progress on the trunk, the branch is cut then, and
# only afterwards does the trunk move the card to dev_complete. Per arm, three shapes:
#   a branch that touches the property and plants a defect       -> REFUSED, rule named, nothing merged
#   a branch that does not touch it, the defect already elsewhere -> LANDS (the stated limit)
#   a branch that touches it and is clean                        -> LANDS
# =============================================================================

# The register's entries are written the way the shape arm reads them: the three bold fields on
# consecutive lines under a `### D-NN` heading.
# _bpf_seed_requirements — a register, a PRD citing D-01, and a corpus manifest, all clean: D-01
# is cited by its PRD, D-02 is [cross-cutting], and D-00 is retired. The register ends in a
# `## Findings` section, so an entry a case appends is the only entry its diff reaches.
_bpf_seed_requirements() {
  mkdir -p "$SB_WORK/requirements" "$SB_WORK/docs"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS

## A. Bucket

### D-01

**Ruling.** One.
**Why.** Because.
**Provenance.** Here.

### D-02

**Ruling.** [cross-cutting] Two.
**Why.** Because.
**Provenance.** Here.

## Retired ids

`D-00` — retired 2026-01-01; its scope moved into D-01.

## Findings

Nothing yet. Rows below are appended after the last entry; a heading above keeps an entry a row
appends from reading as a change to the entry before it (the forks derivation flags an entry whose
span a hunk reaches).
EOF
  cat > "$SB_WORK/requirements/PRD-001-scope.md" <<'EOF'
# PRD-001

Constrained by [decision: D-01].
EOF
  cat > "$SB_WORK/requirements/CORPUS.md" <<'EOF'
# CORPUS

| Entry | Kind | Status | Why |
|---|---|---|---|
| scope | prd | present | the scope |
EOF
}

# _bpf_card_file <path> <id> [<frontmatter line>…] — a minimal card, written whole.
_bpf_card_file() {
  local path="$1" id="$2" l
  shift 2
  mkdir -p "$(dirname "$path")"
  {
    printf -- '---\nid: %s\ntype: chore\n' "$id"
    for l in "$@"; do printf '%s\n' "$l"; done
    printf -- '---\n\n# %s\n\n## Activity\n\n- 2026-01-01 [PM] Seeded for the sandbox self-test.\n' "$id"
  } > "$path"
}

# _bpf_begin <id> <slug> [<forks value>] — the card is minted at in_progress and published on the
# trunk, and THEN the branch is cut from it, as the roles do. Leaves the checkout on the branch.
_bpf_begin() {
  local id="$1" slug="$2" forks="${3:-none}" f
  seed_issue in_progress "$id" "$slug" chore "Board property row $id" "feature/$id-$slug"
  f="$SB_WORK/progress/in_progress/$id-$slug.md"
  if [ "$forks" != "none" ]; then
    sed -i.bak "s/^forks: none\$/forks: $forks/" "$f"; rm -f "$f.bak"
    grep -qxF "forks: $forks" "$f" || _fixture_die "_bpf_begin: the forks: line of $id did not take"
  fi
  publish_sandbox
  git -C "$SB_WORK" checkout -q -b "feature/$id-$slug" "$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "_bpf_begin: could not cut feature/$id-$slug"
}

# _bpf_end <id> <slug> — commit the branch's work (with a marker file, so it always has a net
# change), push it, return to the trunk, and move the card to dev_complete THERE. The trunk is
# now ahead of the branch's base.
_bpf_end() {
  local id="$1" slug="$2"
  echo "a real change" > "$SB_WORK/BP-$id.txt"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] $id: the branch work" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/$id-$slug" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" mv "progress/in_progress/$id-$slug.md" "progress/dev_complete/$id-$slug.md" >/dev/null 2>&1 \
    || _fixture_die "_bpf_end: could not move $id to dev_complete on the trunk"
  sbcommit -m "[Dev] $id: to dev_complete" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
}

_BPF_OUT=""; _BPF_RC=0
_bpf_land() {  # <id> — land it with the trunk's finish-pr.sh; sets _BPF_OUT and _BPF_RC
  _BPF_OUT="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$1" "$SB_WORK/scripts/finish-pr.sh" "$1" 2>&1 )"; _BPF_RC=$?
}

# _bpf_expect_refused <label> <id> <slug> <rule> <text the refusal must carry>
_bpf_expect_refused() {
  local label="$1" id="$2" slug="$3" rule="$4" mention="$5"
  _bpf_land "$id"
  [ "$_BPF_RC" -ne 0 ] || cf "$label: finish-pr.sh exited 0 — the branch's defect landed"
  grep -q "refusal=$rule" "$SB_TMP/rec-$id"/*.tsv 2>/dev/null \
    || cf "$label: no progress record carries refusal=$rule: $(cat "$SB_TMP/rec-$id"/*.tsv 2>/dev/null | cut -c1-200) / output: $(printf '%s' "$_BPF_OUT" | tr '\n' '|' | cut -c1-300)"
  case "$_BPF_OUT" in *"$mention"*) : ;; *) cf "$label: the refusal does not carry '$mention': $(printf '%s' "$_BPF_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "BP-$id.txt" && cf "$label: the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-$slug.md" && cf "$label: the card advanced despite the refusal"
  return 0
}

# _bpf_expect_landed <label> <id> <slug> <arms that must have run> <arms that must NOT have run>
_bpf_expect_landed() {
  local label="$1" id="$2" slug="$3" ran="$4" skipped="$5"
  _bpf_land "$id"
  [ "$_BPF_RC" -eq 0 ] || cf "$label: finish-pr.sh exited $_BPF_RC: $(printf '%s' "$_BPF_OUT" | tail -8 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$id-$slug.md" || cf "$label: the card did not advance to qa_complete/"
  origin_has_path "BP-$id.txt" || cf "$label: the squash-merged change is not on the trunk"
  # The check RAN and said which arms: a landing that passes because the check never executed
  # would print neither list.
  case "$_BPF_OUT" in
    *"BOARD_PROPERTY_CHECK: PASS — ran: ${ran}; property untouched, not run: ${skipped};"*) : ;;
    *) cf "$label: expected 'BOARD_PROPERTY_CHECK: PASS — ran: ${ran}; property untouched, not run: ${skipped};' in the output: $(printf '%s' "$_BPF_OUT" | grep 'BOARD_PROPERTY_CHECK' | head -3 | tr '\n' '|')" ;;
  esac
  return 0
}

# _bpf_control <pattern> <what> — the planted defect is REAL: check-board.sh reports it on the
# trunk the landing reads, so a landing that passes is not passing over nothing.
_bpf_control() {
  local out
  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F -- "$1" >/dev/null \
    || cf "(control) check-board.sh does not report the planted pre-existing defect ($2) — the landing that passes over it would prove nothing: $(printf '%s' "$out" | grep '⚠' | head -5 | tr '\n' '|')"
}

# =============================================================================
# CASE — [d] FRONTMATTER ID INTEGRITY.
# =============================================================================
case_finish_pr_refuses_a_branch_that_breaks_frontmatter_ids() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # A duplicate id pair ALREADY on the trunk, in done/, that no branch below touches.
  seed_issue done "$SB_PREFIX-701" first chore "Already landed" >/dev/null
  seed_issue done "$SB_PREFIX-701" second chore "Same id, minted twice" >/dev/null
  # Findings ALREADY on the trunk that rows (d) to (f) move or shadow, one of each kind [d] keys per file (an id that disagrees
  # with its file name, a malformed id, an empty file, no id line), a duplicate pair in two open columns, and the two files (f)
  # gives a twin.
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-720-odd.md" "$SB_PREFIX-797"
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-723-bad.md" "$SB_PREFIX-7x23"
  : > "$SB_WORK/progress/todo/$SB_PREFIX-724-blank.md"
  printf -- '---\ntype: chore\n---\n\n# no id\n' > "$SB_WORK/progress/todo/$SB_PREFIX-725-bare.md"
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-721-a.md" "$SB_PREFIX-721"
  _bpf_card_file "$SB_WORK/progress/blocked/$SB_PREFIX-721-b.md" "$SB_PREFIX-721"
  printf -- '---\ntype: chore\n---\n\n# no id\n' > "$SB_WORK/progress/todo/$SB_PREFIX-722-twin.md"
  : > "$SB_WORK/progress/todo/$SB_PREFIX-726-hollow.md"
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-727-a.md" "$SB_PREFIX-727"
  _bpf_card_file "$SB_WORK/progress/blocked/$SB_PREFIX-727-b.md" "$SB_PREFIX-727"
  publish_sandbox
  _bpf_control "DUPLICATE id" "a duplicate id in done/"
  _bpf_control "$SB_PREFIX-720-odd.md: frontmatter" "an id that disagrees with its file name in todo/"
  _bpf_control "$SB_PREFIX-723-bad.md: malformed" "a malformed id in todo/"
  _bpf_control "$SB_PREFIX-724-blank.md: empty file" "an empty file in todo/"
  _bpf_control "$SB_PREFIX-725-bare.md: no" "a card with no id line in todo/"
  _bpf_control "DUPLICATE id: $SB_PREFIX-721" "a duplicate id across todo/ and blocked/"
  _bpf_control "DUPLICATE id: $SB_PREFIX-727" "a second duplicate id across todo/ and blocked/"

  # (a) the branch adds a card whose frontmatter id disagrees with its filename: REFUSED.
  local ida="$SB_PREFIX-711"
  _bpf_begin "$ida" idbreak
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-712-stray.md" "$SB_PREFIX-799"
  _bpf_end "$ida" idbreak
  _bpf_expect_refused "(a) a branch adding a card whose id disagrees with its filename" "$ida" idbreak board-id-integrity "DISAGREES"

  # (b) an unrelated branch while the duplicate sits in done/: LANDS. The arm RAN (the landing
  #     card is a board card) and found only what the trunk already reports.
  local idb="$SB_PREFIX-713"
  _bpf_begin "$idb" elsewhere
  _bpf_end "$idb" elsewhere
  _bpf_expect_landed "(b) an unrelated branch over a pre-existing duplicate id" "$idb" elsewhere "d i l" "p r q"

  # (c) a clean branch that does touch the board: LANDS.
  local idc="$SB_PREFIX-714"
  _bpf_begin "$idc" cleancard
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-715-fine.md" "$SB_PREFIX-715"
  _bpf_end "$idc" cleancard
  _bpf_expect_landed "(c) a branch adding a well-formed card" "$idc" cleancard "d i l" "p r q"

  # (d) a branch that MOVES the four files whose findings are already on the trunk: LANDS. A finding is the trunk's wherever the
  #     file sits; a key that named the column re-keyed it on the move and refused it as introduced.
  local idd="$SB_PREFIX-716" mv
  _bpf_begin "$idd" movesodd
  for mv in 720-odd 723-bad 724-blank 725-bare; do
    git -C "$SB_WORK" mv "progress/todo/$SB_PREFIX-$mv.md" "progress/blocked/$SB_PREFIX-$mv.md" >/dev/null 2>&1 \
      || _fixture_die "${FUNCNAME[0]}: (d) could not move $SB_PREFIX-$mv.md on the branch"
  done
  _bpf_end "$idd" movesodd
  _bpf_expect_landed "(d) a branch moving files whose disagreeing, malformed, empty and missing ids are already on the trunk" "$idd" movesodd "d i l" "p r q"

  # (e) a branch that moves one card of a duplicate pair already on the trunk: LANDS.
  local ide="$SB_PREFIX-717"
  _bpf_begin "$ide" movesdup
  git -C "$SB_WORK" mv "progress/todo/$SB_PREFIX-721-a.md" "progress/in_progress/$SB_PREFIX-721-a.md" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: (e) could not move the duplicate on the branch"
  _bpf_end "$ide" movesdup
  _bpf_expect_landed "(e) a branch moving one card of a duplicate pair already on the trunk" "$ide" movesdup "d i l" "p r q"

  # (f) CONTROL: a branch adds, in another column, a second id-less card and a second empty file under the file names of the
  #     trunk's: REFUSED, both named. Each finding is its own, so a key naming the file alone must not let the trunk's stand in.
  local idf="$SB_PREFIX-718"
  _bpf_begin "$idf" twin
  printf -- '---\ntype: chore\n---\n\n# no id either\n' > "$SB_WORK/progress/blocked/$SB_PREFIX-722-twin.md"
  : > "$SB_WORK/progress/blocked/$SB_PREFIX-726-hollow.md"
  _bpf_end "$idf" twin
  _bpf_expect_refused "(f) a branch adding a second id-less card under a file name the trunk has" "$idf" twin board-id-integrity "blocked/$SB_PREFIX-722-twin.md: no id: line"
  case "$_BPF_OUT" in *"blocked/$SB_PREFIX-726-hollow.md: empty file"*) : ;; *) cf "(f) the refusal does not name the second empty file under a file name the trunk has: $(printf '%s' "$_BPF_OUT" | grep '⚠' | head -4 | tr '\n' '|' | cut -c1-400)" ;; esac

  # (g) CONTROL: a branch swaps one partner of a duplicate pair on the trunk for a new file of the same id: REFUSED, the new file
  #     named. The pair is still two files, so a key that counted them would let the new duplicate land as the trunk's.
  local idg="$SB_PREFIX-719"
  _bpf_begin "$idg" swapdup
  git -C "$SB_WORK" rm -q "progress/blocked/$SB_PREFIX-727-b.md" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: (g) could not remove the partner on the branch"
  _bpf_card_file "$SB_WORK/progress/blocked/$SB_PREFIX-727-c.md" "$SB_PREFIX-727"
  _bpf_end "$idg" swapdup
  _bpf_expect_refused "(g) a branch swapping one partner of a duplicate pair for a new file of the same id" "$idg" swapdup board-id-integrity "blocked/$SB_PREFIX-727-c.md"

  finish "finish-pr.sh refuses a branch that adds a card whose frontmatter id disagrees with its filename (refusal=board-id-integrity, nothing merged), and lands both an unrelated branch over a duplicate id already on the trunk and a branch adding a well-formed card — the refusal is for the defect the branch introduces; a branch that moves files already carrying such findings, or one card of a duplicate pair, lands, and a second id-less card or empty file under a file name the trunk has, or a partner of a duplicate pair swapped for a new file of its id, is still refused"
  teardown
}

# =============================================================================
# CASE — [i] blocks: / blocked_by: SYMMETRY.
# =============================================================================
case_finish_pr_refuses_a_branch_that_breaks_blocks_symmetry() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # An asymmetric pair ALREADY on the trunk: 721 blocks 722, and 722 never answers.
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-721-blocker.md" "$SB_PREFIX-721" "blocks: [$SB_PREFIX-722]"
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-722-blocked.md" "$SB_PREFIX-722"
  publish_sandbox
  _bpf_control "does not declare blocked_by" "an asymmetric blocks: pair"

  # (a) the branch adds a card that blocks 722 without 722 answering: REFUSED.
  local ida="$SB_PREFIX-731"
  _bpf_begin "$ida" asym
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-732-newblocker.md" "$SB_PREFIX-732" "blocks: [$SB_PREFIX-722]"
  _bpf_end "$ida" asym
  _bpf_expect_refused "(a) a branch adding a card whose blocks: is unanswered" "$ida" asym board-blocks-asymmetric "$SB_PREFIX-732"

  # (b) an unrelated branch while the pair at 721/722 stays asymmetric: LANDS.
  local idb="$SB_PREFIX-733"
  _bpf_begin "$idb" elsewhere
  _bpf_end "$idb" elsewhere
  _bpf_expect_landed "(b) an unrelated branch over a pre-existing asymmetric pair" "$idb" elsewhere "d i l" "p r q"

  # (c) a branch adding a symmetric pair: LANDS.
  local idc="$SB_PREFIX-734"
  _bpf_begin "$idc" symmetric
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-735-a.md" "$SB_PREFIX-735" "blocks: [$SB_PREFIX-736]"
  _bpf_card_file "$SB_WORK/progress/todo/$SB_PREFIX-736-b.md" "$SB_PREFIX-736" "blocked_by: [$SB_PREFIX-735]"
  _bpf_end "$idc" symmetric
  _bpf_expect_landed "(c) a branch adding a symmetric blocks:/blocked_by: pair" "$idc" symmetric "d i l" "p r q"

  finish "finish-pr.sh refuses a branch that adds a blocks: no card answers (refusal=board-blocks-asymmetric, nothing merged), and lands both an unrelated branch over an asymmetric pair already on the trunk and a branch adding a symmetric pair"
  teardown
}

# =============================================================================
# CASE — [l] REGISTER CITATIONS RESOLVE.
# =============================================================================
case_finish_pr_refuses_a_branch_that_breaks_a_register_citation() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # A dangling citation ALREADY on the trunk, in a file no branch below touches.
  printf 'An old note. [decision: D-88]\n' > "$SB_WORK/docs/old-note.md"
  publish_sandbox
  _bpf_control "docs/old-note.md cites D-88" "a dangling citation in docs/old-note.md"

  # (a) the branch adds a citation of D-77, which is no entry: REFUSED.
  local ida="$SB_PREFIX-741"
  _bpf_begin "$ida" dangling
  printf 'See [decision: D-77].\n' > "$SB_WORK/docs/new-note.md"
  _bpf_end "$ida" dangling
  _bpf_expect_refused "(a) a branch citing a register id that is no entry" "$ida" dangling board-citation-unresolved "D-77"

  # (b) an unrelated branch while D-88 dangles in docs/old-note.md: LANDS.
  local idb="$SB_PREFIX-742"
  _bpf_begin "$idb" elsewhere
  _bpf_end "$idb" elsewhere
  _bpf_expect_landed "(b) an unrelated branch over a pre-existing dangling citation" "$idb" elsewhere "d i l" "p r q"

  # (c) THE TRUNK MOVES AFTER THE CUT. The branch cites D-03, an entry only the trunk gains once the
  #     branch exists: the landing reads the merged tree, not the branch tip, so it resolves: LANDS.
  local idc="$SB_PREFIX-743"
  _bpf_begin "$idc" stale
  printf 'Per [decision: D-03].\n' > "$SB_WORK/docs/uses-d03.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] $idc: cite D-03" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/$idc-stale" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-03

**Ruling.** [cross-cutting] Three, decided on the trunk after the branch was cut.
**Why.** Because.
**Provenance.** Here.
EOF
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] D-03 lands on the trunk" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "feature/$idc-stale" --quiet >/dev/null 2>&1
  _bpf_end "$idc" stale
  _bpf_expect_landed "(c) a citation of an entry the trunk gained after the branch was cut" "$idc" stale "d i l" "p r q"

  # (d) THE REGISTER CHANGE BREAKS AN UNTOUCHED CITER. The branch renames D-01 to D-11; PRD-001,
  #     which the branch never touches, still cites D-01: REFUSED, naming the PRD.
  local idd="$SB_PREFIX-744"
  _bpf_begin "$idd" rename "[D-11]"
  sed -i.bak 's/^### D-01$/### D-11/' "$SB_WORK/requirements/DECISIONS.md"; rm -f "$SB_WORK/requirements/DECISIONS.md.bak"
  grep -qxF '### D-11' "$SB_WORK/requirements/DECISIONS.md" || _fixture_die "case_finish_pr_refuses_a_branch_that_breaks_a_register_citation: the rename did not take"
  _bpf_end "$idd" rename
  _bpf_expect_refused "(d) a register change that leaves an untouched PRD citing a missing entry" "$idd" rename board-citation-unresolved "requirements/PRD-001-scope.md cites D-01"

  # (e) THE RULES ARE THE TRUNK'S. The branch adds docs/ to its own copy of CITATION_EXCLUDE, hiding
  #     the dangling citation it plants there: still REFUSED, because the operands are read from
  #     the trunk's check-board.sh.
  local ide="$SB_PREFIX-745"
  _bpf_begin "$ide" hides
  perl -0pi -e "s{\\.claude/skills/'}{.claude/skills/\\ndocs/'}" "$SB_WORK/scripts/check-board.sh"
  grep -qx "docs/'" "$SB_WORK/scripts/check-board.sh" || _fixture_die "case_finish_pr_refuses_a_branch_that_breaks_a_register_citation: the CITATION_EXCLUDE edit did not take"
  printf 'Hidden. [decision: D-66]\n' > "$SB_WORK/docs/hidden.md"
  _bpf_end "$ide" hides
  _bpf_expect_refused "(e) a branch that excludes the directory of its own dangling citation" "$ide" hides board-citation-unresolved "D-66"

  finish "finish-pr.sh refuses a branch that cites a register id that is no entry, and one whose register change leaves an untouched PRD citing a missing entry (refusal=board-citation-unresolved, nothing merged), reads the MERGED tree (a citation of an entry the trunk gained after the cut resolves), reads its operands from the trunk (a branch cannot exclude its own citation), and lands an unrelated branch over a pre-existing dangling citation"
  teardown
}

# =============================================================================
# CASE — [l] READS EACH DECLARED REGISTER'S OWN ID SHAPE, not only D-NN.
# A second register, `requirements/RULINGS.md|### |R-[0-9]+`, is declared next to the first. Its live
# R-01 is cited `[decision: R-01]`. Every row is in the real order (the register is committed, the
# cards minted, the branch cut, the trunk moved).
# Rows: (a) the report counts R-01 as live and does not flag the citation; (b) a citation of R-77 is
# still a dangling finding; (c) a landing whose branch cites R-01 and ADDS `### R-02` to the second
# register under `forks: none` lands: the citation resolves, and the forks check stays D-NN-only
# (it would refuse a D-NN added under `forks: none`); (d) a landing citing R-77 is refused.
# =============================================================================
case_register_citations_read_each_registers_own_id_shape() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  local cb="$SB_WORK/scripts/check-board.sh"
  perl -i -pe "s{^(REGISTERS='requirements/DECISIONS\\.md\\|### \\|D-\\[0-9\\]\\+)'\$}{\$1\\nrequirements/RULINGS.md|### |R-[0-9]+'}" "$cb"
  grep -qxF "requirements/RULINGS.md|### |R-[0-9]+'" "$cb" \
    || _fixture_die "case_register_citations_read_each_registers_own_id_shape: the second register was not declared in check-board.sh"
  cat > "$SB_WORK/requirements/RULINGS.md" <<'EOF'
# RULINGS

## A. Bucket

### R-01

**Ruling.** One, in the second register.
**Why.** Because.
**Provenance.** Here.

## Findings

Nothing yet. Rows below are appended after the last entry.
EOF
  printf 'Per [decision: R-01].\n' > "$SB_WORK/docs/cites-r01.md"
  printf 'Per [decision: R-77].\n' > "$SB_WORK/docs/cites-r77.md"
  publish_sandbox

  local out
  out="$(cb_run)"
  printf '%s\n' "$out" | _cb_l_section | grep -F 'RULINGS.md' | grep -F '3 live id(s)' >/dev/null \
    || cf "(a) the report does not count the second register's R-01 among the live ids: $(printf '%s\n' "$out" | _cb_l_section | head -4 | tr '\n' '|')"
  printf '%s\n' "$out" | _cb_l_section | grep '⚠' | grep -F 'docs/cites-r01.md' >/dev/null \
    && cf "(a) a citation of the second register's live R-01 is reported: $(printf '%s\n' "$out" | _cb_l_section | grep '⚠' | tr '\n' '|')"
  printf '%s\n' "$out" | _cb_l_section | grep '⚠' | grep -F 'docs/cites-r77.md cites R-77' | grep -F 'NOT an entry' >/dev/null \
    || cf "(b) a citation of R-77, which no register holds, is not reported as dangling: $(printf '%s\n' "$out" | _cb_l_section | tr '\n' '|')"

  # (c) the branch cites R-01 and adds R-02 to the second register, 'forks: none'.
  local idc="$SB_PREFIX-751"
  git -C "$SB_WORK" rm -q docs/cites-r77.md >/dev/null 2>&1 || _fixture_die "case_register_citations_read_each_registers_own_id_shape: could not drop docs/cites-r77.md"
  sbcommit -m "[PM] drop the dangling note" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
  _bpf_begin "$idc" second
  printf 'Also per [decision: R-01].\n' > "$SB_WORK/docs/also-r01.md"
  cat >> "$SB_WORK/requirements/RULINGS.md" <<'EOF'

### R-02

**Ruling.** [cross-cutting] Two, decided on this branch.
**Why.** Because.
**Provenance.** Here.
EOF
  _bpf_end "$idc" second
  _bpf_land "$idc"
  [ "$_BPF_RC" -eq 0 ] || cf "(c) a branch citing the second register's R-01 and adding R-02 there under 'forks: none' — finish-pr.sh exited $_BPF_RC: $(printf '%s' "$_BPF_OUT" | tail -6 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$idc-second.md" || cf "(c) the card did not advance to qa_complete/"

  # (d) the branch cites R-77.
  local idd="$SB_PREFIX-752"
  _bpf_begin "$idd" dangling
  printf 'See [decision: R-77].\n' > "$SB_WORK/docs/new-r77.md"
  _bpf_end "$idd" dangling
  _bpf_expect_refused "(d) a branch citing an R-NN no register holds" "$idd" dangling board-citation-unresolved "R-77"

  finish "arm [l] and the landing's citation check read each declared register's own id shape: a second register's live R-01 is counted and its citation resolves, a citation of an R-NN no register holds is still dangling, a landing citing R-01 and adding R-02 there under 'forks: none' lands (the forks check stays D-NN-only), and one citing R-77 is refused with refusal=board-citation-unresolved"
  teardown
}

# =============================================================================
# CASE — [p] / [r] CORPUS FORWARD AND REVERSE COVERAGE, when the branch touches requirements/.
# =============================================================================
case_finish_pr_refuses_a_branch_that_breaks_corpus_coverage() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # Two defects ALREADY on the trunk: D-04 is cited by no PRD, and a corpus row forward-references
  # a card that does not exist.
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-04

**Ruling.** Four, never cited by a PRD.
**Why.** Because.
**Provenance.** Here.

## Notes

None.
EOF
  printf '| legacy | prd | forward-referenced (%s-998) | no card |\n' "$SB_PREFIX" >> "$SB_WORK/requirements/CORPUS.md"
  publish_sandbox
  _bpf_control "D-04 is not cited by any PRD" "a register entry no PRD cites"
  _bpf_control "$SB_PREFIX-998" "a dangling corpus forward reference"

  # (a) [p] the branch adds a corpus row forward-referencing a card that does not exist: REFUSED.
  local ida="$SB_PREFIX-751"
  _bpf_begin "$ida" fwd
  printf '| notes | prd | forward-referenced (%s-999) | no card |\n' "$SB_PREFIX" >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_end "$ida" fwd
  _bpf_expect_refused "(a) a branch adding a dangling corpus forward reference" "$ida" fwd board-corpus-coverage "$SB_PREFIX-999"

  # (b) [r] the branch adds a register entry no PRD cites and nothing marks cross-cutting: REFUSED.
  local idb="$SB_PREFIX-752"
  _bpf_begin "$idb" uncited "[D-05]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-05

**Ruling.** Five, constraining a requirement.
**Why.** Because.
**Provenance.** Here.
EOF
  _bpf_end "$idb" uncited
  _bpf_expect_refused "(b) a branch adding a register entry no PRD cites" "$idb" uncited board-corpus-coverage "D-05 is not cited by any PRD"

  # (c) the branch touches requirements/ (a new PRD) and leaves D-04 and the legacy row as they
  #     are: LANDS — they are the trunk's to report, not this branch's.
  local idc="$SB_PREFIX-753"
  _bpf_begin "$idc" prd
  printf '# PRD-002\n\nNothing here cites a decision.\n' > "$SB_WORK/requirements/PRD-002-more.md"
  _bpf_end "$idc" prd
  _bpf_expect_landed "(c) a branch touching requirements/ over a pre-existing uncited entry and dangling row" "$idc" prd "d i l p r" "q"

  # (d) an unrelated branch: LANDS, and [p] [r] [q] did not run.
  local idd="$SB_PREFIX-754"
  _bpf_begin "$idd" elsewhere
  _bpf_end "$idd" elsewhere
  _bpf_expect_landed "(d) an unrelated branch" "$idd" elsewhere "d i l" "p r q"

  # (e) a branch that touches the register cleanly (a cross-cutting entry): LANDS.
  local ide="$SB_PREFIX-755"
  _bpf_begin "$ide" crosscut "[D-06]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-06

**Ruling.** [cross-cutting] Six, binding the whole project.
**Why.** Because.
**Provenance.** Here.
EOF
  _bpf_end "$ide" crosscut
  _bpf_expect_landed "(e) a branch adding a cross-cutting register entry" "$ide" crosscut "d i l p r q" "none"

  finish "finish-pr.sh refuses a branch touching requirements/ that adds a dangling corpus forward reference, or a register entry no PRD cites (refusal=board-corpus-coverage, nothing merged), and lands a branch that touches requirements/ over an uncited entry and a dangling row the trunk already has, an unrelated branch (the arms did not run), and a clean cross-cutting entry"
  teardown
}

# _bpf_flip <id> — in the checkout's CORPUS.md, the row marked for <id> reads `present`.
_bpf_flip() {
  BPF_FLIP="forward-referenced ($1)" perl -pi -e 's/\Q$ENV{BPF_FLIP}\E/present/' "$SB_WORK/requirements/CORPUS.md"
  if grep -F "forward-referenced ($1)" "$SB_WORK/requirements/CORPUS.md" >/dev/null; then _fixture_die "_bpf_flip: the row of $1 did not flip"; fi
}

# =============================================================================
# CASE — [p] A LANDING THAT MAKES ITS OWN CORPUS ROW STALE IS REFUSED, AND --branch SAYS SO FIRST.
# The trunk's manifest marks a row `forward-referenced (<card>)`; landing that card without flipping the row leaves a finding
# the landing itself made, whether or not the branch touches requirements/. An older stale row, and one naming another card, are
# the trunk's and stop nothing.
#   (a) the card's row unflipped, requirements/ untouched: --branch names it, the landing refuses, and the printed route, run
#       as printed, lets the same branch land
#   (b) the row flipped on the branch: --branch and the landing both pass
#   (c) an unrelated card, over a row stale since an earlier landing and the still-marked rows of others: lands, [p] not run
#   (d) a card whose row was stale BEFORE this landing (an earlier card of its id is in done/): passes, the finding the trunk's
#       own; read through --branch, since the mover stops at two cards of one id
#   (e) the row is the branch's own, not the trunk's: refused, by the general route (a trunk edit could not mend it)
#   (f) --branch for a branch no open card names: said, and no ⚠
#   (g) the row is the trunk's and the branch edits CORPUS.md beside it: refused by the general route, which, followed, lands
#       (the same edit on the trunk would conflict with the branch)
#   (h) the trunk's CORPUS.md holds the marker in its prose and in a Why cell, in no Status cell: lands, [p] not run
#   (i) --branch for a branch whose name begins another card's: the card is the one that names it whole
# =============================================================================
case_a_landing_that_makes_its_own_corpus_row_stale_is_refused_and_the_preview_says_so() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  local ida="$SB_PREFIX-771" idb="$SB_PREFIX-772" idc="$SB_PREFIX-773" idd="$SB_PREFIX-774" ide="$SB_PREFIX-775" idg="$SB_PREFIX-776" idh="$SB_PREFIX-777" old="$SB_PREFIX-779" out cmd row
  seed_issue done "$old" landed chore "Landed long ago" >/dev/null
  seed_issue done "$idd" twin chore "An earlier card of the id" >/dev/null
  for row in "$ida" "$idb" "$idd" "$old"; do
    printf '| `%s.md` | `file` | `forward-referenced (%s)` | its card lands it |\n' "$row" "$row" >> "$SB_WORK/requirements/CORPUS.md"
  done
  publish_sandbox
  _bpf_control "$old has LANDED" "a row left marked by an earlier landing"
  _bpv() { ( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/rec-bpv" ./scripts/check-board.sh --branch "$1" 2>&1 ); }

  # (a)
  _bpf_begin "$ida" stale
  _bpf_end "$ida" stale
  out="$(_bpv "feature/$ida-stale")"
  printf '%s\n' "$out" | grep -F "$ida has LANDED" >/dev/null && printf '%s\n' "$out" | grep -F 'would be REFUSED' >/dev/null \
    || cf "(a) --branch does not say what the landing will: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  printf '%s\n' "$out" | grep -F "card: progress/dev_complete/$ida-stale.md" >/dev/null || cf "(a) --branch does not name the card whose move it reads: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  _bpf_expect_refused "(a) a landing that leaves its own corpus row marked" "$ida" stale board-corpus-coverage "$ida has LANDED"
  case "$_BPF_OUT" in *"$old has LANDED"*) cf "(a) the refusal names a row an earlier landing left: $(printf '%s' "$_BPF_OUT" | grep LANDED | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$_BPF_OUT" in *"put the marker back"*) : ;; *) cf "(a) the refusal does not say what a hand-back owes the row: $(printf '%s' "$_BPF_OUT" | tail -4 | tr '\n' '|' | cut -c1-400)" ;; esac
  # the route as printed: the one cell, then the printed command with its <role> filled in
  cmd="$(printf '%s\n' "$_BPF_OUT" | sed -n 's/^ *\(\.\/scripts\/register-commit\.sh .*\)$/\1/p' | head -1 | sed 's/<role>/QA/')"
  if [ -z "$cmd" ]; then
    cf "(a) the refusal prints no register-commit.sh line: $(printf '%s' "$_BPF_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)"
  else
    _bpf_flip "$ida"
    out="$( cd "$SB_WORK" && bash -c "$cmd" 2>&1 )" || cf "(a) the printed command failed: $cmd / $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-400)"
    git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
    _bpf_expect_landed "(a) the same branch after the printed route" "$ida" stale "d i l" "p r q"
  fi

  # (b)
  _bpf_begin "$idb" flips
  _bpf_flip "$idb"
  _bpf_end "$idb" flips
  out="$(_bpv "feature/$idb-flips")"
  printf '%s\n' "$out" | grep -F 'no board finding this branch adds' >/dev/null || cf "(b) --branch does not pass a branch that flips its row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  _bpf_expect_landed "(b) a branch that flips its own row" "$idb" flips "d i l p r" "q"

  # (c)
  _bpf_begin "$idc" elsewhere
  _bpf_end "$idc" elsewhere
  _bpf_expect_landed "(c) a card no row names, over a row stale already" "$idc" elsewhere "d i l" "p r q"

  # (d)
  _bpf_begin "$idd" again
  _bpf_end "$idd" again
  out="$(_bpv "feature/$idd-again")"
  printf '%s\n' "$out" | grep -F 'PASS — ran: d i l p; property untouched, not run: r q;' >/dev/null || cf "(d) a card whose row was stale already is not passed with [p] run: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"

  # (e)
  _bpf_begin "$ide" ownrow
  printf '| `e.md` | `file` | `forward-referenced (%s)` | (e) |\n' "$ide" >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_end "$ide" ownrow
  _bpf_expect_refused "(e) a branch that adds a row marked for its own card" "$ide" ownrow board-corpus-coverage "$ide has LANDED"
  case "$_BPF_OUT" in *"the Dev amends the branch's change"*) : ;; *) cf "(e) a row only the branch holds is sent to the trunk: $(printf '%s' "$_BPF_OUT" | grep '^Next' | cut -c1-300)" ;; esac

  # (f)
  git -C "$SB_WORK" branch -q nobodys "$SB_TRUNK" >/dev/null 2>&1
  out="$(_bpv nobodys)"
  printf '%s\n' "$out" | grep -F "no open card on origin/$SB_TRUNK names 'nobodys'" >/dev/null || cf "(f) --branch does not say that no card was read: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep '⚠' >/dev/null && cf "(f) a branch with no card printed a ⚠: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"

  # (g)
  printf '| `g.md` | `file` | `forward-referenced (%s)` | (g) |\n' "$idg" >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_begin "$idg" beside
  printf '| `g2.md` | `file` | present | the branch adds it |\n' >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_end "$idg" beside
  _bpf_expect_refused "(g) a branch that edits the manifest beside its own marked row" "$idg" beside board-corpus-coverage "$idg has LANDED"
  case "$(printf '%s\n' "$_BPF_OUT" | grep '^Next')" in *"the Dev amends the branch's change"*) : ;; *) cf "(g) a branch that edits CORPUS.md is sent to the trunk first: $(printf '%s' "$_BPF_OUT" | grep '^Next' | cut -c1-300)" ;; esac
  git -C "$SB_WORK" checkout -q "feature/$idg-beside" >/dev/null 2>&1 || _fixture_die "(g): the branch could not be checked out"
  _bpf_flip "$idg"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] $idg: its CORPUS row is present" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "feature/$idg-beside" >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  _bpf_expect_landed "(g) the same branch after the Dev's edit" "$idg" beside "d i l p r" "q"

  # (h)
  printf '| `h.md` | `file` | present | was `forward-referenced (%s)` |\n\nA row reads `forward-referenced (%s)` until its card lands.\n' "$idh" "$idh" >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_begin "$idh" prose
  _bpf_end "$idh" prose
  _bpf_expect_landed "(h) a marker outside the Status column" "$idh" prose "d i l" "p r q"

  # (i)
  seed_issue in_progress "$SB_PREFIX-78" short chore "The short name" "feature/$SB_PREFIX-78" >/dev/null
  seed_issue in_progress "$SB_PREFIX-780" long chore "A name that begins with it" "feature/$SB_PREFIX-780" >/dev/null
  publish_sandbox
  git -C "$SB_WORK" branch -q "feature/$SB_PREFIX-78" "$SB_TRUNK" >/dev/null 2>&1
  out="$(_bpv "feature/$SB_PREFIX-78")"
  printf '%s\n' "$out" | grep -F "card: progress/in_progress/$SB_PREFIX-78-short.md" >/dev/null || cf "(i) --branch does not read the one card whose branch: is that name: $(printf '%s' "$out" | grep 'card:' | cut -c1-300)"

  finish "a landing whose card a CORPUS row on the trunk still marks as forward-referenced is refused though its branch touches no requirement (refusal=board-corpus-coverage), check-board.sh --branch says it first, and the printed route lets the same branch land; a branch that flips the row lands, and so does a card no row names; a row stale before the landing is the trunk's; a row only the branch holds goes back to the branch, and so does one beside which the branch edits CORPUS.md; a marker outside the Status column is no row"
  teardown
}

# =============================================================================
# CASE — EVERY PREFIX kit-init.sh ACCEPTS IS AN ID TO EVERY READER.
#   (a) each spelling of the id shape in the shipped scripts is check-board.sh's ISSUE_ID_PATTERN, and its prefix is the rule
#       kit-init.sh checks --prefix by; a planted letters-only copy is found
#   (b) a project under `V2`, from kit-init.sh through its self-check to a landed card, with no V2 id misread by the board
#   (c) under `V2`, `k8s` and `ABC`: two cards of one id are a DUPLICATE, no card is malformed, and a CORPUS row naming one resolves
#   (d) CONTROL: `2V-801` is no id
# =============================================================================
# _bpf_id_copies <dir> — each spelling of <letters>-[0-9] under it with its count, the self-test's own files apart
_bpf_id_copies() {
  find "$1" -type f ! -path '*/scripts/test/*' -exec grep -hoE '\[A-Za-z(0-9)?\](\[A-Za-z0-9\]|[+*])*-\[0-9\]' {} + 2>/dev/null | sort | uniq -c
}
case_an_issue_prefix_with_a_digit_is_an_id_to_every_reader() {
  local L="an issue prefix with a digit is an id to every reader"
  cf_reset
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local pat out rc p pre rest n
  # (a)
  kit_init_sandbox
  pat="$(cb_default ISSUE_ID_PATTERN)"
  pre="${pat%-\[0-9\]+}"
  [ "$pre" != "$pat" ] && [ -n "$pre" ] || cf "(a) no prefix could be read out of ISSUE_ID_PATTERN ('$pat')"
  out="$(_bpf_id_copies "$REAL_SCRIPTS")"
  n="$(printf '%s\n' "$out" | awk '{ s += $1 } END { print s + 0 }')"
  [ "$n" -gt 5 ] || cf "(a) only $n spelling(s) of the id shape were found, so the search reads nothing"
  rest="$(printf '%s\n' "$out" | sed 's/^ *[0-9]* //' | grep -vxF -- "$pre-[0-9]" || true)"
  [ -z "$rest" ] || cf "(a) a script spells the id shape otherwise than ISSUE_ID_PATTERN ($pat): $(printf '%s' "$rest" | tr '\n' ' ')"
  grep -F -- "_kit_whole \"\$PREFIX\" '^$pre\$'" "$REAL_SCRIPTS/kit-init.sh" >/dev/null || cf "(a) kit-init.sh does not check --prefix by '$pre', the prefix of ISSUE_ID_PATTERN"
  mkdir -p "$SB_TMP/idc"; printf 'x=[A-Za-z]+-[0-9]+\n' > "$SB_TMP/idc/planted.sh"
  _bpf_id_copies "$SB_TMP/idc" | grep -F '[A-Za-z]+-[0-9]' >/dev/null || cf "(a, control) a planted letters-only copy is not found"

  # (b)
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix V2 --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) kit-init.sh --prefix V2 exited $rc: $(printf '%s' "$out" | grep -E '✗|⚠' | head -4 | tr '\n' '|' | cut -c1-500)"
  _bpf_seed_requirements
  printf '| `one.md` | `file` | `forward-referenced (V2-701)` | the first card lands it |\n' >> "$SB_WORK/requirements/CORPUS.md"
  _bpf_begin V2-701 first
  _bpf_flip V2-701
  _bpf_end V2-701 first
  _bpf_expect_landed "(b) the first card of a project under V2" V2-701 first "d i l p r" "q"
  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F 'V2-' | grep -E 'malformed|neither the' >/dev/null && cf "(b) the board does not read a V2 id: $(printf '%s\n' "$out" | grep -E 'malformed|neither the' | head -3 | tr '\n' '|' | cut -c1-400)"
  teardown

  # (c) (d)
  make_sandbox
  _bpf_seed_requirements
  for p in V2 k8s ABC; do
    _bpf_card_file "$SB_WORK/progress/todo/$p-801-a.md" "$p-801"
    _bpf_card_file "$SB_WORK/progress/blocked/$p-801-b.md" "$p-801"
    printf '| `%s.md` | `file` | `forward-referenced (%s-801)` | open |\n' "$p" "$p" >> "$SB_WORK/requirements/CORPUS.md"
  done
  _bpf_card_file "$SB_WORK/progress/todo/2V-801-a.md" "2V-801"
  publish_sandbox
  out="$(cb_run)"
  for p in V2 k8s ABC; do
    printf '%s\n' "$out" | grep -F "DUPLICATE id: $p-801" >/dev/null || cf "(c) two cards of $p-801 are not a DUPLICATE: $(printf '%s\n' "$out" | grep -F "$p-801" | head -3 | tr '\n' '|' | cut -c1-400)"
    printf '%s\n' "$out" | grep -F "malformed id: $p-801" >/dev/null && cf "(c) $p-801 is reported as malformed"
    printf '%s\n' "$out" | grep -F "forward-referenced ($p-801)" >/dev/null && cf "(c) a row naming the open $p-801 is reported: $(printf '%s\n' "$out" | grep -F "forward-referenced ($p-801)" | head -1 | cut -c1-300)"
  done
  printf '%s\n' "$out" | grep -F 'malformed id: 2V-801' >/dev/null || cf "(d) an id opening with a digit is not reported as malformed"
  finish "$L: every script spells the shape as ISSUE_ID_PATTERN does and kit-init.sh checks --prefix by its prefix; a project under V2 goes from kit-init.sh to a landed card; V2, k8s and ABC have their duplicates found and their CORPUS rows resolved, and 2V is no id"
  teardown
}

# =============================================================================
# CASE — [q] REGISTER ENTRY SHAPE, when the branch changes the declared register.
# =============================================================================
case_finish_pr_refuses_a_branch_that_breaks_register_shape() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # A misshapen entry ALREADY on the trunk: D-08 carries a stacked, dated amendment.
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-08

**Ruling.** [cross-cutting] Eight.
**Why.** Because.
**(14) 2026-09-29.** A first stacked amendment.
**Provenance.** Here.

## Notes

None.
EOF
  publish_sandbox
  _bpf_control "D-08" "a stacked amendment in D-08"

  # (a) the branch adds an entry with a fourth bold field: REFUSED.
  local ida="$SB_PREFIX-761"
  _bpf_begin "$ida" fourth "[D-07]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-07

**Ruling.** [cross-cutting] Seven.
**Why.** Because.
**Note.** A fourth field a reader must reconcile by hand.
**Provenance.** Here.
EOF
  _bpf_end "$ida" fourth
  _bpf_expect_refused "(a) a branch adding a register entry with a fourth field" "$ida" fourth board-register-shape "D-07"

  # (b) the branch stacks a SECOND amendment onto the already-misshapen D-08: REFUSED — the new
  #     fragment is a finding the trunk does not have, though D-08 already had one.
  local idb="$SB_PREFIX-762"
  _bpf_begin "$idb" stack "[D-08]"
  perl -0pi -e 's/(\*\*\(14\) 2026-09-29\.\*\* A first stacked amendment\.\n)/$1**(15) 2026-10-01.** A second one.\n/' "$SB_WORK/requirements/DECISIONS.md"
  grep -qF '(15) 2026-10-01' "$SB_WORK/requirements/DECISIONS.md" || _fixture_die "case_finish_pr_refuses_a_branch_that_breaks_register_shape: the second amendment did not take"
  _bpf_end "$idb" stack
  _bpf_expect_refused "(b) a branch stacking a second amendment onto an entry that already has one" "$idb" stack board-register-shape "D-08"

  # (c) an unrelated branch while D-08 is misshapen: LANDS, and [q] did not run.
  local idc="$SB_PREFIX-763"
  _bpf_begin "$idc" elsewhere
  _bpf_end "$idc" elsewhere
  _bpf_expect_landed "(c) an unrelated branch over a misshapen entry" "$idc" elsewhere "d i l" "p r q"

  # (d) the branch adds a well-shaped entry beside the misshapen one: LANDS.
  local idd="$SB_PREFIX-764"
  _bpf_begin "$idd" shaped "[D-09]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-09

**Ruling.** [cross-cutting] Nine.
**Why.** Because.
**Provenance.** Here.
EOF
  _bpf_end "$idd" shaped
  _bpf_expect_landed "(d) a branch adding a well-shaped entry beside a misshapen one" "$idd" shaped "d i l p r q" "none"

  # (e) the branch adds an entry whose ordinary sentences, or a supersession told in prose alone, stand near an id: LANDS.
  local ide="$SB_PREFIX-765"
  # D-09 is named too: a hunk that reaches its trailing blank line counts as touching it.
  _bpf_begin "$ide" ordinary "[D-09, D-10]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-10

**Ruling.** [cross-cutting] The welcome letter replaces the phone call. Its table follows D-09. An email replaces the reminder; its rows use D-09's format. The shop reopens on Monday. Its hours follow D-09.
**Why.** Because.
**Provenance.** Here.
EOF
  _bpf_end "$ide" ordinary
  _bpf_expect_landed "(e) a branch adding an entry with a word of supersession near an id and no Supersedes line" "$ide" ordinary "d i l p r q" "none"

  # (f) the branch adds an entry that says it supersedes D-09 and leaves D-09 without a stamp: REFUSED, naming D-09 and the stamp to write.
  local idf="$SB_PREFIX-766"
  _bpf_begin "$idf" unanswered "[D-10, D-11]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-11

**Ruling.** [cross-cutting] Eleven.
**Why.** Because.
**Provenance.** Here.

**Supersedes.** D-09
EOF
  _bpf_end "$idf" unanswered
  _bpf_expect_refused "(f) a branch adding an entry that supersedes an unstamped one" "$idf" unanswered board-register-shape "D-09 — D-11 says it supersedes this"
  case "$_BPF_OUT" in *"write **Amended <YYYY-MM-DD>.** D-11 rules <what> inside its Ruling"*) : ;; *) cf "(f) the refusal does not print the stamp D-09 needs: $(printf '%s' "$_BPF_OUT" | tr '\n' '|' | cut -c1-600)" ;; esac

  # (g) the same entry with D-09 stamped in the same branch: LANDS.
  local idg="$SB_PREFIX-767"
  _bpf_begin "$idg" answered "[D-09, D-10, D-12]"
  sed -i.bak 's/^\*\*Ruling\.\*\* \[cross-cutting\] Nine\./& **Amended 2026-12-24.** D-12 rules the tenth part./' "$SB_WORK/requirements/DECISIONS.md"; rm -f "$SB_WORK/requirements/DECISIONS.md.bak"
  grep -qF 'D-12 rules the tenth part' "$SB_WORK/requirements/DECISIONS.md" || _fixture_die "${FUNCNAME[0]}: (g) the stamp did not take"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-12

**Ruling.** [cross-cutting] Twelve.
**Why.** Because.
**Provenance.** Here.

**Supersedes.** D-09
EOF
  _bpf_end "$idg" answered
  _bpf_expect_landed "(g) a branch adding an entry that supersedes one it stamps" "$idg" answered "d i l p r q" "none"

  finish "finish-pr.sh refuses a branch that changes the register to add an entry with a fourth field, a second stacked amendment onto an entry that already has one, or an entry that says it supersedes one left unstamped (refusal=board-register-shape, nothing merged), and lands an unrelated branch over a misshapen entry (the arm did not run), a well-shaped entry beside one, words of supersession with no Supersedes line, and a supersession whose old entry is stamped"
  teardown
}

# =============================================================================
# CASE — [q] A BLANK-SEPARATED ONE-LINE WHY IS ONE PARAGRAPH. The register lays its fields out with
# a blank line between them; the blank lines around the Why are not inside it. A Why with a blank
# line between two of its own lines is still two paragraphs. Read by the arm's function directly and
# at a landing.
# =============================================================================
case_register_shape_reads_a_blank_separated_why_as_one_paragraph() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  publish_sandbox

  # The function the arm and the landing share, on the register's own blank-separated shape.
  local q="$SB_TMP/q-shape" out
  mkdir -p "$q/requirements"
  cat > "$q/requirements/DECISIONS.md" <<'EOF'
## A. Bucket

### D-21

**Ruling.** [cross-cutting] One.

**Why.** One line.

**Provenance.** Here.

### D-22

**Ruling.** [cross-cutting] Two.

**Why.** First line
wrapped onto a second.

**Provenance.** Here.

### D-23

**Ruling.** [cross-cutting] Three.

**Why.**
The text starts on the next line.

**Provenance.** Here.

### D-24

**Ruling.** [cross-cutting] Four.

**Why.** First paragraph.

Second paragraph.

**Provenance.** Here.

### D-25

**Ruling.** [cross-cutting] Five.

**Why.**
First paragraph.

Second paragraph.

**Provenance.** Here.
EOF
  out="$( set +e
    . "$SB_WORK/scripts/lib/board-properties.sh" || exit 3
    kit_bp_load_declarations "$SB_WORK/scripts/check-board.sh" "$SB_WORK/scripts/config.sh" || exit 4
    kit_bp_register_shape "$q" 2>&1 )" \
    || _fixture_die "case_register_shape_reads_a_blank_separated_why_as_one_paragraph: could not drive kit_bp_register_shape directly."
  local d
  for d in D-21 D-22 D-23; do
    printf '%s\n' "$out" | grep -F -- "$d — the Why field spans" >/dev/null \
      && cf "(direct) $d, one paragraph, was read as more than one: $out"
  done
  for d in D-24 D-25; do
    printf '%s\n' "$out" | grep -F -- "$d — the Why field spans more than one paragraph" >/dev/null \
      || cf "(direct) $d, a real two-paragraph Why, was not named: $out"
  done

  # (a) a branch adds an entry whose Why is two paragraphs: REFUSED. It goes first: a landing leaves its
  #     entry on the trunk, which the next branch's forks check would read as a fork it does not name.
  local idb="$SB_PREFIX-766"
  _bpf_begin "$idb" twopara "[D-13]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-13

**Ruling.** [cross-cutting] Thirteen.

**Why.** The first paragraph.

A second paragraph, which is the history the field must not carry.

**Provenance.** Here.
EOF
  _bpf_end "$idb" twopara
  _bpf_expect_refused "(a) a branch adding an entry whose Why is two paragraphs" "$idb" twopara board-register-shape "D-13"

  # (b) a branch adds an entry in the register's own blank-separated shape: LANDS.
  local ida="$SB_PREFIX-765"
  _bpf_begin "$ida" spaced "[D-12]"
  cat >> "$SB_WORK/requirements/DECISIONS.md" <<'EOF'

### D-12

**Ruling.** [cross-cutting] Twelve.

**Why.** Because, in one line.

**Provenance.** Here.
EOF
  _bpf_end "$ida" spaced
  _bpf_expect_landed "(b) a branch adding a blank-separated entry with a one-line Why" "$ida" spaced "d i l p r q" "none"

  finish "arm [q] reads a one-line Why with blank lines around it as one paragraph (also a wrapped one, and one whose text starts on the line after its label), names a Why with a blank line inside it, and a landing refuses a two-paragraph Why (refusal=board-register-shape) and lands a blank-separated one"
  teardown
}

# =============================================================================
# CASE — THE OPERANDS ARE READ FROM THE TRUNK, AND AN UNREADABLE DECLARATION REFUSES.
# A trunk whose config.sh no longer declares PRD_PREFIX gives the check nothing to derive the
# PRD population from; it refuses, naming the declaration, rather than guessing one.
# =============================================================================
case_finish_pr_board_property_check_refuses_without_the_trunks_declarations() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  # Blanked, not deleted, so the file still sources for every other script the landing runs.
  perl -i -pe 's{^PRD_PREFIX=.*$}{PRD_PREFIX=""}' "$SB_WORK/scripts/config.sh"
  grep -qxF 'PRD_PREFIX=""' "$SB_WORK/scripts/config.sh" || _fixture_die "case_finish_pr_board_property_check_refuses_without_the_trunks_declarations: could not blank PRD_PREFIX in the sandbox's config.sh"
  publish_sandbox

  local id="$SB_PREFIX-771"
  _bpf_begin "$id" nodecl
  _bpf_end "$id" nodecl
  _bpf_expect_refused "a trunk whose config.sh declares no PRD_PREFIX" "$id" nodecl board-property-unreadable "PRD_PREFIX"

  finish "finish-pr.sh refuses, naming the declaration, when the trunk's check-board.sh or config.sh does not declare an operand the board-property check needs (refusal=board-property-unreadable)"
  teardown
}

# =============================================================================
# CASE — subtask.sh APPLIES THE SAME CHECK TO A SLICE MOVING TO qa_complete/.
# =============================================================================
case_subtask_move_refuses_a_slice_branch_that_breaks_a_register_citation() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh move <id> qa_complete applies the board-property check to a slice" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  _bpf_seed_requirements

  local p="$SB_PREFIX-781"
  seed_issue in_progress "$p" parent chore "Decomposed parent" >/dev/null
  _seed_subtask "$p" s1 dev_complete branchy "A slice with a branch" "feature/${p}-s1" >/dev/null
  _seed_subtask "$p" s2 dev_complete nobranch "A slice with no branch" >/dev/null
  publish_sandbox

  # (a) the slice's own branch cites D-77, which is no entry: REFUSED before the git mv.
  git -C "$SB_WORK" checkout -q -b "feature/${p}-s1" "$SB_TRUNK" >/dev/null 2>&1
  printf 'See [decision: D-77].\n' > "$SB_WORK/docs/slice-note.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] ${p}-s1: the slice's work" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${p}-s1" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1

  local out rc
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a slice whose branch cites D-77 — subtask.sh move exited 0"
  case "$out" in *D-77*) : ;; *) cf "(a) the refusal does not name D-77: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  grep -q 'refusal=board-citation-unresolved' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=board-citation-unresolved: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-branchy.md" && cf "(a) the slice advanced despite the refusal"

  # (b) a slice with no branch of its own reads the trunk against itself: LANDS, and says it ran.
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a slice with no branch — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s2-nobranch.md" || cf "(b) the slice did not advance to qa_complete/"
  case "$out" in *"BOARD_PROPERTY_CHECK: PASS"*) : ;; *) cf "(b) the output carries no BOARD_PROPERTY_CHECK line: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)" ;; esac

  finish "subtask.sh move <id> qa_complete refuses a slice whose own branch introduces a dangling register citation (refusal=board-citation-unresolved, before the git mv), and moves a slice with no branch while printing that the board-property check ran"
  teardown
}

# =============================================================================
# CASE — ONE IMPLEMENTATION PER PROPERTY: the report and the refusal fail together.
#
# The check lives in lib/board-properties.sh and nowhere else. An early `return` planted into
# kit_bp_citations on a COPY (the sandbox's) must silence BOTH consumers: check-board.sh's [l]
# stops reporting a dangling citation, and finish-pr.sh lands the branch that plants one. Unplanted,
# both see it — so the two agree because they are the same code, and neither agreement is a
# coincidence of two parsers.
# =============================================================================
case_board_property_report_and_refusal_share_one_implementation() {
  cf_reset
  make_sandbox
  if [ ! -f "$SB_WORK/scripts/lib/board-properties.sh" ]; then
    cf "scripts/lib/board-properties.sh is absent from the tree — the report and the refusal have no shared implementation to silence"
    finish "silencing kit_bp_citations in lib/board-properties.sh alone silences BOTH check-board.sh's [l] and finish-pr.sh's refusal — one implementation, two callers"
    teardown
    return
  fi
  _bpf_seed_requirements
  publish_sandbox

  # UNPLANTED: the landing refuses a dangling citation, and the report names the same one.
  local ida="$SB_PREFIX-791"
  _bpf_begin "$ida" before
  printf 'See [decision: D-55].\n' > "$SB_WORK/docs/plant.md"
  _bpf_end "$ida" before
  _bpf_expect_refused "(unplanted) the landing" "$ida" before board-citation-unresolved "D-55"
  # The same citation, on the trunk, as the report reads it. The branch is merged by hand here
  # only to give check-board.sh a trunk that carries it.
  git -C "$SB_WORK" merge --squash "feature/$ida-before" >/dev/null 2>&1
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] $ida: carry the citation onto the trunk by hand" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
  cb_run | grep -F 'docs/plant.md cites D-55' >/dev/null \
    || cf "(unplanted) check-board.sh [l] does not report docs/plant.md citing D-55"

  # PLANTED: one early return in the one function.
  _plant_in_function "$SB_WORK/scripts/lib/board-properties.sh" kit_bp_citations 'return 0' "case_board_property_report_and_refusal_share_one_implementation"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] plant: the citations check returns early" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
  cb_run | grep -F 'cites D-55' >/dev/null \
    && cf "(planted) check-board.sh [l] still reports the citation — the report has a reader of its own"
  local idb="$SB_PREFIX-792"
  _bpf_begin "$idb" after
  printf 'See [decision: D-56].\n' > "$SB_WORK/docs/plant2.md"
  _bpf_end "$idb" after
  _bpf_land "$idb"
  [ "$_BPF_RC" -eq 0 ] || cf "(planted) the landing still refuses with the shared check silenced — it has a reader of its own: $(printf '%s' "$_BPF_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"

  finish "silencing kit_bp_citations in lib/board-properties.sh alone silences BOTH check-board.sh's [l] and finish-pr.sh's refusal, which refuse and report the same dangling citation while it is intact — one implementation, two callers"
  teardown
}

# =============================================================================
# CASE — check-board.sh --branch [<ref>] PRINTS, BEFORE THE LANDING, THE FINDINGS THE LANDING WOULD REFUSE.
# The trunk already carries one dangling citation (D-55); a branch adds another (D-57). The landing's own
# comparison (lib/qa-gate.sh kit_board_property_check) refuses only the new one, so the report names D-57
# at <branch>@<sha> and not D-55 as new; it lands nothing, writes no refusal record and exits 0.
#   (a) --branch <ref>: the new finding at <branch>@<sha>, ⚠, exit 0, nothing landed, no record
#   (b) --branch alone, on the branch: the checkout's own branch is read the same way
#   (c) a branch with no new finding: the landing's PASS line, no ⚠, D-55 counted as already on the trunk
#   (d) a <ref> that names no commit: said, with the route, exit 0; `--branch=` is a usage error (exit 2)
#   (e) it runs only from the trunk's copy of scripts/, as the landing does: a line planted in the checkout's
#       lib/qa-gate.sh and not committed is a copy the landing refuses (lander-not-trunk-copy), so it says it did not
#       run, names the file and the route, and the line never runs; the same line on the trunk makes the copies match,
#       and the comparison runs and prints it: it IS the landing's function
#   (f) the default read is unchanged: no BOARD_PROPERTY_CHECK line
#   (g) it leaves no trace: `git worktree list` (a stale entry of the user's included, which a bare prune would drop),
#       `git status`, every ref and TMPDIR are as before, for a refused branch and a clean one
#   (h) interrupted (INT, then TERM, to its process group) while the landing's scratch worktree exists: the same holds
# =============================================================================
case_check_board_branch_prints_the_new_findings_the_landing_would_refuse() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  printf 'See [decision: D-55].\n' > "$SB_WORK/docs/old.md"
  publish_sandbox
  local id="$SB_PREFIX-793" idc="$SB_PREFIX-794" out rc sha br="feature/$SB_PREFIX-793-new" brc="feature/$SB_PREFIX-794-clean"
  _bpf_begin "$id" new
  printf 'See [decision: D-57].\n' > "$SB_WORK/docs/new.md"
  _bpf_end "$id" new
  _bpf_begin "$idc" clean
  printf 'No citation here.\n' > "$SB_WORK/docs/clean.md"
  _bpf_end "$idc" clean
  sha="$(git -C "$SB_WORK" rev-parse --short "$br")"
  _cbb() { ( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/rec-cbb" ./scripts/check-board.sh "$@" 2>&1 ); }
  # _cbb_trunk <what> — the checkout's lib/qa-gate.sh, as planted, committed to the trunk and pushed, so the trunk's copy is it
  _cbb_trunk() {
    git -C "$SB_WORK" add scripts/lib/qa-gate.sh >/dev/null 2>&1 && sbcommit -q -m "[PM] $1" >/dev/null 2>&1 \
      && git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 && git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1 \
      || _fixture_die "${FUNCNAME[1]}: could not put lib/qa-gate.sh on the trunk ($1)"
  }

  # (a)
  rc=0; out="$(_cbb --branch "$br")" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) check-board.sh --branch exited $rc, wanted 0: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "$br@$sha" >/dev/null || cf "(a) the report does not name $br@$sha: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'D-57' >/dev/null || cf "(a) the new finding (docs/new.md cites D-57) is not printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'D-55' >/dev/null && cf "(a) the trunk's own finding (D-55) is printed as new: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep '⚠' >/dev/null || cf "(a) a new finding carries no ⚠: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_has_path "BP-$id.txt" && cf "(a) the report landed the branch"
  [ -z "$(ls -A "$SB_TMP/rec-cbb" 2>/dev/null)" ] || cf "(a) the report wrote a refusal record: $(cat "$SB_TMP/rec-cbb"/* 2>/dev/null | cut -c1-200)"

  # (b)
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not check out $br"
  out="$(_cbb --branch)"
  printf '%s\n' "$out" | grep -F "$br@$sha" >/dev/null && printf '%s\n' "$out" | grep -F 'D-57' >/dev/null \
    || cf "(b) --branch alone on $br did not read it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1

  # (c)
  out="$(_cbb --branch "$brc")"
  printf '%s\n' "$out" | grep -F 'BOARD_PROPERTY_CHECK: PASS' >/dev/null \
    || cf "(c) a branch with no new finding did not print the landing's PASS line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep '⚠' >/dev/null && cf "(c) a branch with no new finding printed a ⚠: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"

  # (d)
  rc=0; out="$(_cbb --branch no-such-branch)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) an unresolved <ref> exited $rc, wanted 0 (a report): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep '⚠' | grep -F "'no-such-branch'" | grep -F 'names no commit' >/dev/null \
    || cf "(d) an unresolved <ref> was not said: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rc=0; out="$(_cbb --branch=)" || rc=$?
  [ "$rc" -eq 2 ] || cf "(d) --branch= exited $rc, wanted 2 (usage): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (e)
  _plant_in_function "$SB_WORK/scripts/lib/qa-gate.sh" kit_board_property_check 'echo "PLANTED-IN-THE-LANDING-CHECK"' "${FUNCNAME[0]}"
  rc=0; out="$(_cbb --branch "$br")" || rc=$?
  [ "$rc" -eq 0 ] || cf "(e) a copy of scripts/ that is not the trunk's exited $rc, wanted 0 (a report): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep '⚠ DID NOT RUN' | grep -F "not $SB_TRUNK's" | grep -F 'scripts/lib/qa-gate.sh' >/dev/null \
    || cf "(e) a copy of scripts/ whose lib/qa-gate.sh differs from the trunk's was not said: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F "Next: run it from a checkout of $SB_TRUNK" | grep -F -- "--branch $br" >/dev/null \
    || cf "(e) the route to the trunk's copy was not printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F -e 'PLANTED-IN-THE-LANDING-CHECK' -e 'BOARD_PROPERTY_CHECK' >/dev/null \
    && cf "(e) the comparison ran from a copy of scripts/ the landing refuses to run from: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  _cbb_trunk "plant a line in kit_board_property_check"
  out="$(_cbb --branch "$br")"
  printf '%s\n' "$out" | grep -F 'PLANTED-IN-THE-LANDING-CHECK' >/dev/null \
    || cf "(e) with the trunk's copy, --branch does not run lib/qa-gate.sh's kit_board_property_check: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'DID NOT RUN' >/dev/null && cf "(e) the trunk's own copy of scripts/ was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"

  # (f)
  cb_run | grep -F 'BOARD_PROPERTY_CHECK' >/dev/null && cf "(f) the default read ran the branch comparison"

  # (g) a stale worktree registration of the user's (its directory gone) must survive: a bare `git worktree prune` drops it
  local tmpd="$SB_TMP/cbb-tmpd" before after mark="$SB_TMP/cbb-mark" pid i b
  _cbb_state() { git -C "$SB_WORK" worktree list --porcelain; echo ---; git -C "$SB_WORK" status --porcelain; echo ---; git -C "$SB_WORK" for-each-ref --format='%(refname) %(objectname)'; }
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/gone-wt" "$SB_TRUNK" >/dev/null 2>&1 && rm -rf "$SB_TMP/gone-wt" \
    || _fixture_die "${FUNCNAME[0]}: could not plant a stale worktree registration"
  mkdir -p "$tmpd"
  before="$(_cbb_state)"
  for b in "$br" "$brc"; do
    ( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR TMPDIR="$tmpd" KIT_PROGRESS_DIR="$SB_TMP/rec-cbb" ./scripts/check-board.sh --branch "$b" >/dev/null 2>&1 )
    after="$(_cbb_state)"
    [ "$before" = "$after" ] || cf "(g) --branch $b changed the worktree list, the status or a ref: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | tr '\n' '|' | cut -c1-300)"
    [ -z "$(ls -A "$tmpd" 2>/dev/null)" ] || cf "(g) --branch $b left files in TMPDIR: $(ls -A "$tmpd" | tr '\n' ' ')"
  done

  # (h) interrupted mid-comparison: a line planted where the scratch worktree exists marks the moment and waits.
  #     INT is Ctrl-C (bash 3.2 lets the function run on to its own cleanup); TERM ends the subshell, and only the
  #     EXIT trap's reap can leave nothing, so TERM is the row an absent trap turns red.
  #     The wait's status must be the signal's own: a run that ended by itself was not interrupted. INT is set back to its
  #     default first, because a harness started with a plain `&` in a non-interactive script hands it down ignored.
  local sig st want
  _plant_in_function "$SB_WORK/scripts/lib/qa-gate.sh" _bpc_new_findings ': > "${CBB_TEST_MARK:?}"; sleep 90' "${FUNCNAME[0]}"
  _cbb_trunk "plant a wait in _bpc_new_findings"   # on the trunk, so the copy is the one the landing would run
  before="$(_cbb_state)"   # the plant's commit is the test's own change to the refs; the run must add nothing to them
  for sig in INT TERM; do
    rm -f "$mark"
    ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); $SIG{INT} = "DEFAULT"; exec @ARGV' env -u CLAUDE_PROJECT_DIR TMPDIR="$tmpd" CBB_TEST_MARK="$mark" KIT_PROGRESS_DIR="$SB_TMP/rec-cbb" ./scripts/check-board.sh --branch "$br" > "$SB_TMP/cbb-$sig.out" 2>&1 ) &
    pid=$!
    for i in $(seq 1 300); do [ -e "$mark" ] && break; sleep 0.2; done
    if [ ! -e "$mark" ]; then
      kill -KILL "-$pid" 2>/dev/null; cf "(h) $sig: the comparison never reached its findings within 60 s: $(tail -3 "$SB_TMP/cbb-$sig.out" | tr '\n' '|' | cut -c1-200)"
      continue
    fi
    git -C "$SB_WORK" worktree list | grep -F "$tmpd" >/dev/null \
      || _control_did_not_run "show the scratch worktree is registered under TMPDIR at the moment of the $sig (list: $(git -C "$SB_WORK" worktree list | tr '\n' '|'))"
    # TERM: the scratch worktree has lost its .git file too, which git will not remove while the folder stands; (g)'s stale registration must survive that as well
    [ "$sig" = INT ] || rm -f "$(git -C "$SB_WORK" worktree list --porcelain | sed -n 's/^worktree //p' | grep -F "$tmpd" | head -1)/.git"
    kill -"$sig" "-$pid" 2>/dev/null
    for i in $(seq 1 150); do kill -0 "$pid" 2>/dev/null || break; sleep 0.2; done
    if kill -0 "$pid" 2>/dev/null; then kill -KILL "-$pid" 2>/dev/null; cf "(h) $sig: check-board.sh --branch was still running 30 s after it"; fi
    st=0; wait "$pid" 2>/dev/null || st=$?
    case "$sig" in INT) want=130 ;; *) want=143 ;; esac
    [ "$st" -eq "$want" ] || cf "(h) $sig: check-board.sh --branch ended with status $st, not $want: the signal did not end it, so what it left behind says nothing about an interrupted run"
    sleep 1
    after="$(_cbb_state)"
    [ "$before" = "$after" ] || cf "(h) $sig: an interrupted --branch changed the worktree list, the status or a ref: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | tr '\n' '|' | cut -c1-300)"
    [ -z "$(ls -A "$tmpd" 2>/dev/null)" ] || cf "(h) $sig: an interrupted --branch left files in TMPDIR: $(ls -A "$tmpd" | tr '\n' ' ')"
  done
  [ -z "$(ls -A "$SB_TMP/rec-cbb" 2>/dev/null)" ] || cf "(g/h) a refusal record was written: $(cat "$SB_TMP/rec-cbb"/* 2>/dev/null | cut -c1-200)"

  finish "check-board.sh --branch [<ref>] prints the finding a branch introduces at <branch>@<sha> and not the trunk's own, lands and records nothing (a), reads the checkout's branch with no <ref> (b), prints the landing's PASS for a clean branch (c), says a <ref> that names no commit and refuses an empty one as usage (d), runs only from the trunk's copy of scripts/, as the landing does, and then runs the landing's own kit_board_property_check (e), leaves the default read alone (f), and leaves no trace in the worktree list, the status, the refs or TMPDIR, run to its end (g) or interrupted (h)"
  teardown
}

# =============================================================================
# CASE — A SIGNAL ENDS check-board.sh --branch WITH ITS OWN STATUS, AND LEAVES NOTHING, WHEREVER IT LANDS.
# Bash drops an INT when the step it waits for handled it and ended by itself, so without a trap the read ran on and exited 0. Two stubs on
# PATH fix the moment: each marks it, waits for the signal, and then ends 0 as a program that handles it does.
#   (a) `sed`, printing the comparison's answer, which the script itself waits for: INT, TERM and HUP give 130, 143 and 129
#   (b) `mktemp`, the scratch directory made and its name not yet read: the same, the directory is gone, and a worktree of the user's stays
# =============================================================================
case_check_board_branch_ends_with_the_signals_status_and_no_trace_wherever_the_signal_lands() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  local id="$SB_PREFIX-795" bin="$SB_TMP/sig-bin" tmpd="$SB_TMP/sig-tmp" mark="$SB_TMP/sig-mark" step sig want pid st i before after
  _bpf_begin "$id" sig
  _bpf_end "$id" sig
  mkdir -p "$bin" "$tmpd"
  {
    printf '#!/usr/bin/env bash\nreal=%q\n' "$(command -v sed)"
    printf '%s\n' '{ [ "${SIG_STEP:-}" = sed ] && [ "$*" = "s/^/      /" ]; } || exec "$real" "$@"' "trap 'exit 0' INT TERM HUP" ': > "$SIG_MARK"; i=0' 'while [ $i -lt 300 ]; do sleep 0.2; i=$((i+1)); done; exit 9'
  } > "$bin/sed"
  {
    printf '#!/usr/bin/env bash\nreal=%q\n' "$(command -v mktemp)"
    printf '%s\n' '{ [ "${SIG_STEP:-}" = mktemp ] && case "$*" in *check-board-branch.*) true ;; *) false ;; esac; } || exec "$real" "$@"' "trap 'echo \"\$d\"; exit 0' INT TERM HUP" 'd="$("$real" "$@")"; : > "$SIG_MARK"; i=0' 'while [ $i -lt 300 ]; do sleep 0.2; i=$((i+1)); done; exit 9'
  } > "$bin/mktemp"
  chmod +x "$bin/sed" "$bin/mktemp"
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/own-wt" "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make a worktree of the user's"
  before="$(git -C "$SB_WORK" worktree list --porcelain)"
  for step in sed mktemp; do
    for sig in INT TERM HUP; do
      rm -f "$mark"
      ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); $SIG{$_} = "DEFAULT" for qw(INT TERM HUP); exec @ARGV' env -u CLAUDE_PROJECT_DIR PATH="$bin:$PATH" TMPDIR="$tmpd" SIG_STEP="$step" SIG_MARK="$mark" ./scripts/check-board.sh --branch "feature/$id-sig" > "$SB_TMP/sig.out" 2>&1 ) &
      pid=$!
      for i in $(seq 1 300); do [ -e "$mark" ] && break; sleep 0.2; done
      if [ ! -e "$mark" ]; then
        kill -KILL "-$pid" 2>/dev/null; wait "$pid" 2>/dev/null || :
        cf "($step, $sig) the read never reached the step within 60 s: $(tail -3 "$SB_TMP/sig.out" | tr '\n' '|' | cut -c1-200)"; continue
      fi
      kill -"$sig" "-$pid" 2>/dev/null
      for i in $(seq 1 150); do kill -0 "$pid" 2>/dev/null || break; sleep 0.2; done
      if kill -0 "$pid" 2>/dev/null; then kill -KILL "-$pid" 2>/dev/null; cf "($step, $sig) the read was still running 30 s after the signal"; fi
      st=0; wait "$pid" 2>/dev/null || st=$?
      case "$sig" in INT) want=130 ;; TERM) want=143 ;; *) want=129 ;; esac
      [ "$st" -eq "$want" ] || cf "($step, $sig) the read ended with status $st, not $want"
      for i in 1 2 3 4 5; do [ -z "$(ls -A "$tmpd" 2>/dev/null)" ] && break; sleep 0.2; done
      [ -z "$(ls -A "$tmpd" 2>/dev/null)" ] || { cf "($step, $sig) the read left files in TMPDIR: $(ls -A "$tmpd" | tr '\n' ' ')"; rm -rf "${tmpd:?}"; mkdir -p "$tmpd"; }
      after="$(git -C "$SB_WORK" worktree list --porcelain)"
      [ "$before" = "$after" ] || { cf "($step, $sig) the read changed the worktree list: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | tr '\n' '|' | cut -c1-300)"; before="$after"; }
    done
  done
  finish "check-board.sh --branch ends with 130, 143 or 129 on INT, TERM or HUP and leaves no directory and no worktree, where the step it waits for handles the signal and ends 0 (sed), and where its scratch directory is made and not yet named (mktemp)"
  teardown
}

# =============================================================================
# CASE — A MERGE THAT CONFLICTS LEAVES THE CHECK UNRUNNABLE, SAID ON STDOUT, AND THE SQUASH REFUSES.
# The check reads the tree the landing would produce; with no such tree it prints that it did not
# run instead of reading as a pass, and the landing is still refused by the squash itself.
# =============================================================================
case_finish_pr_board_property_check_says_so_when_the_merge_conflicts() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  publish_sandbox

  local id="$SB_PREFIX-801"
  _bpf_begin "$id" clash
  printf 'Constrained by [decision: D-01], as the branch words it.\n' > "$SB_WORK/requirements/PRD-001-scope.md"
  _bpf_end "$id" clash
  # The trunk rewrites the same line after the cut.
  printf 'Constrained by [decision: D-01], as the trunk words it.\n' > "$SB_WORK/requirements/PRD-001-scope.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] reword the PRD on the trunk" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1

  _bpf_land "$id"
  [ "$_BPF_RC" -ne 0 ] || cf "a branch that conflicts with the trunk — finish-pr.sh exited 0"
  case "$_BPF_OUT" in *"BOARD_PROPERTY_CHECK: did not run"*) : ;; *) cf "the output does not say the board-property check did not run: $(printf '%s' "$_BPF_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$_BPF_OUT" in *"hit conflicts"*) : ;; *) cf "the squash did not refuse the conflict: $(printf '%s' "$_BPF_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/qa_complete/$id-clash.md" && cf "the card advanced despite the conflict"

  finish "when the branch does not merge cleanly the board-property check prints that it did not run (never a pass), and the squash refuses the landing"
  teardown
}

# =============================================================================
# CASE — [r] READS EACH DECLARED REGISTER'S OWN ID SHAPE, not only D-NN.
# A second register, `requirements/RULINGS.md|### |R-[0-9]+`, is declared next to the first. Its
# live R-01 is cited by no PRD, R-02 is `[cross-cutting]`, R-03 is cited by a PRD. Every row is in
# the real order (the registers and the PRD are committed, then the report runs).
# Rows: (a) R-01 is reported as cited by no PRD, naming its remedy; (b) R-02 and R-03 are not
# reported; (c) the arm's line names both registers it read.
# =============================================================================
case_reverse_coverage_reads_each_registers_own_id_shape() {
  cf_reset
  make_sandbox
  _bpf_seed_requirements
  local cb="$SB_WORK/scripts/check-board.sh" out arm
  perl -i -pe "s{^(REGISTERS='requirements/DECISIONS\\.md\\|### \\|D-\\[0-9\\]\\+)'\$}{\$1\\nrequirements/RULINGS.md|### |R-[0-9]+'}" "$cb"
  grep -qxF "requirements/RULINGS.md|### |R-[0-9]+'" "$cb" \
    || _fixture_die "case_reverse_coverage_reads_each_registers_own_id_shape: the second register was not declared in check-board.sh"
  cat > "$SB_WORK/requirements/RULINGS.md" <<'KITEOF'
# RULINGS

## A. Bucket

### R-01

**Ruling.** One, cited by no PRD.
**Why.** Because.
**Provenance.** Here.

### R-02

**Ruling.** [cross-cutting] Two, binding the whole project.
**Why.** Because.
**Provenance.** Here.

### R-03

**Ruling.** Three, cited by a PRD.
**Why.** Because.
**Provenance.** Here.

## Findings

Nothing yet. Rows below are appended after the last entry.
KITEOF
  printf 'Also constrained by [decision: R-03].\n' >> "$SB_WORK/requirements/PRD-001-scope.md"
  publish_sandbox

  out="$(cb_run)"
  arm="$(printf '%s\n' "$out" | awk '/^\[r\]/ { f = 1 } f && /^\[[a-z]\]/ && !/^\[r\]/ { exit } f')"
  [ -n "$arm" ] || _fixture_die "case_reverse_coverage_reads_each_registers_own_id_shape: the report carries no [r] section, so no row below is about arm [r]"
  printf '%s\n' "$arm" | grep -F 'R-01 is not cited by any PRD' >/dev/null \
    || cf "(a) the second register's uncited live R-01 is not reported: $(printf '%s' "$arm" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$arm" | grep -E 'R-0[23] is not cited' >/dev/null \
    && cf "(b) a cross-cutting R-02 or a PRD-cited R-03 is reported as uncited: $(printf '%s' "$arm" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$arm" | grep -F 'registers read:' | grep -F 'DECISIONS.md' | grep -F 'RULINGS.md' >/dev/null \
    || cf "(c) the arm's line does not name both registers it read: $(printf '%s' "$arm" | tr '\n' '|' | cut -c1-300)"
  finish "arm [r] reads each declared register's own id shape: a second register's uncited live R-01 is reported with the arm's remedy, its cross-cutting R-02 and PRD-cited R-03 are not, and the arm's line names both registers it read"
  teardown
}

# =============================================================================
# CASE — THE LANDING READS THE STATUS FOLDER SET FROM THE TRUNK'S DECLARATION FILE.
# kit_bp_load_declarations takes STATUS_FOLDERS from the status-folders file it is given; for a trunk
# older than that file it takes it from that trunk's check-board.sh, which then declared the set
# itself; with neither it reports STATUS_FOLDERS missing and sets nothing. The expected values are
# typed here, and the three files are written here.
# =============================================================================
case_board_property_loader_reads_the_status_folder_set_from_the_trunks_declaration() {
  cf_reset
  make_sandbox
  local lib="$SB_WORK/scripts/lib/board-properties.sh" t="$SB_TMP/sfl" out
  [ -f "$lib" ] || _fixture_die "case_board_property_loader_reads_the_status_folder_set_from_the_trunks_declaration: scripts/lib/board-properties.sh is not in the sandbox"
  mkdir -p "$t"
  cp "$SB_WORK/scripts/check-board.sh" "$t/check-board.sh"
  printf "KIT_STATUS_FOLDERS='alpha|beta|done'\n" > "$t/status-folders.sh"

  # (a) the file is given: its set is read.
  out="$( set +e; . "$lib" || exit 3
    kit_bp_load_declarations "$t/check-board.sh" "$SB_WORK/scripts/config.sh" "$t/status-folders.sh" || exit 4
    printf '%s' "$STATUS_FOLDERS" )"
  [ "$out" = "alpha|beta|done" ] || cf "(a) with a status-folders file the set read was '$out', not 'alpha|beta|done'"

  # (b) no such file, and the trunk's check-board.sh declares the set itself: that declaration is read.
  printf "STATUS_FOLDERS='old|set'\n" >> "$t/check-board.sh"
  out="$( set +e; . "$lib" || exit 3
    kit_bp_load_declarations "$t/check-board.sh" "$SB_WORK/scripts/config.sh" "$t/absent.sh" || exit 4
    printf '%s' "$STATUS_FOLDERS" )"
  [ "$out" = "old|set" ] || cf "(b) for a trunk older than the file the set read was '$out', not 'old|set'"

  # (c) neither declares it: STATUS_FOLDERS is reported missing.
  cp "$SB_WORK/scripts/check-board.sh" "$t/check-board.sh"
  out="$( set +e; . "$lib" || exit 3
    kit_bp_load_declarations "$t/check-board.sh" "$SB_WORK/scripts/config.sh" "$t/absent.sh"; printf 'rc=%s missing=%s' "$?" "$KIT_BP_MISSING" )"
  [ "$out" = "rc=1 missing=STATUS_FOLDERS" ] || cf "(c) with no declaration anywhere the loader answered '$out', not 'rc=1 missing=STATUS_FOLDERS'"

  finish "the board-property loader reads the status folder set from the status-folders file it is given, from an older trunk's check-board.sh when there is none, and reports STATUS_FOLDERS missing when neither declares it"
  teardown
}

# =============================================================================
# CASE — A SLICE'S LANDING RUNS THE FRONTMATTER-ID CHECK [d] WHEN ITS BRANCH CHANGES ONLY SLICE CARDS.
# The check decided whether [d] and [i] ran from the paths the branch changed, and read a card as `progress/<column>/<file>.md` with no folder below.
# A slice card lives one level further down (progress/subtasks/<parent>/<column>/…), so a branch that changed only slice cards, and a slice's own
# move, never ran them: a slice card whose id disagrees with its file name landed.
#   (a) the slice's branch adds a slice card whose frontmatter id disagrees with its file name: subtask.sh move refuses it (board-id-integrity);
#   (b) CONTROL: a slice branch adding a well-formed slice card lands, and the line says [d] and [i] ran;
#   (c) a slice whose own id already disagrees with its file name on the trunk lands by its own move to qa_complete/: a key that named
#       the column re-keyed the trunk's finding on that move and refused it as introduced;
#   (d) a slice branch adding an id-less slice card and an empty one under the file names of an id-less card and an empty one on the trunk is
#       refused, both named: a slice's finding is keyed with its parent, so a card of the same name cannot stand in for it.
# =============================================================================
case_a_slice_branch_that_changes_only_slice_cards_runs_the_id_check() {
  cf_reset
  if ! has_issue_template; then skp "a slice branch that changes only slice cards runs the frontmatter-id check" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  _bpf_seed_requirements
  local p="$SB_PREFIX-1062" out rc s
  seed_issue in_progress "$p" parent chore "Decomposed parent" >/dev/null
  _seed_subtask "$p" s1 dev_complete badid "A slice whose branch breaks a slice id" "feature/${p}-s1" >/dev/null
  _seed_subtask "$p" s2 dev_complete goodid "A slice whose branch adds a well-formed slice card" "feature/${p}-s2" >/dev/null
  _seed_subtask "$p" s3 dev_complete oddid "A slice whose own id already disagrees with its file name" "feature/${p}-s3" >/dev/null
  s="$SB_WORK/progress/subtasks/$p/dev_complete/${p}-s3-oddid.md"
  sed -i.bak "s/^id: ${p}-s3\$/id: ${p}-s03/" "$s"; rm -f "$s.bak"
  grep -qx "id: ${p}-s03" "$s" || _fixture_die "${FUNCNAME[0]}: the id line of ${p}-s3 did not take"
  _seed_subtask "$p" s4 dev_complete twins "A slice whose branch adds slice cards named as two cards on the trunk" "feature/${p}-s4" >/dev/null
  printf -- '---\ntype: chore\n---\n\n# no id\n' > "$SB_WORK/progress/todo/${p}-s6-twin.md"
  : > "$SB_WORK/progress/todo/${p}-s5-hollow.md"
  publish_sandbox
  _bpf_control "${p}-s3-oddid.md: frontmatter" "a slice whose id disagrees with its file name in dev_complete/"
  _bpf_control "todo/${p}-s6-twin.md: no" "a card with no id line in todo/"
  _bpf_control "todo/${p}-s5-hollow.md: empty file" "an empty card in todo/"
  for s in s1 s2 s3 s4; do
    git -C "$SB_WORK" checkout -q -b "feature/${p}-$s" "$SB_TRUNK" >/dev/null 2>&1
    if [ "$s" = s1 ]; then _bpf_card_file "$SB_WORK/progress/subtasks/$p/todo/${p}-s9-stray.md" "${p}-s7"
    elif [ "$s" = s2 ]; then _bpf_card_file "$SB_WORK/progress/subtasks/$p/todo/${p}-s8-fine.md" "${p}-s8"
    elif [ "$s" = s3 ]; then echo "a real change" > "$SB_WORK/BP-${p}-s3.txt"
    else
      mkdir -p "$SB_WORK/progress/subtasks/$p/todo"
      printf -- '---\ntype: subtask\n---\n\n# no id either\n' > "$SB_WORK/progress/subtasks/$p/todo/${p}-s6-twin.md"
      : > "$SB_WORK/progress/subtasks/$p/todo/${p}-s5-hollow.md"
    fi
    git -C "$SB_WORK" add -A >/dev/null 2>&1
    sbcommit -m "[Dev] ${p}-$s: the slice's work" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" push -u origin "feature/${p}-$s" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  done
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a slice branch adding a slice card whose id disagrees with its file name — subtask.sh move exited 0: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=board-id-integrity' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=board-id-integrity: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200) / output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-badid.md" && cf "(a) the slice advanced despite the refusal"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a slice branch adding a well-formed slice card — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"BOARD_PROPERTY_CHECK: PASS — ran: d i"*) : ;; *) cf "(b) the line does not say [d] and [i] ran: $(printf '%s' "$out" | grep 'BOARD_PROPERTY_CHECK' | head -2 | tr '\n' '|')" ;; esac
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/subtask.sh" move "${p}-s3" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a slice whose id already disagrees on the trunk, moved by its own landing — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s3-oddid.md" || cf "(c) the slice did not advance to qa_complete/"
  case "$out" in *"BOARD_PROPERTY_CHECK: PASS — ran: d i"*) : ;; *) cf "(c) the line does not say [d] and [i] ran: $(printf '%s' "$out" | grep 'BOARD_PROPERTY_CHECK' | head -2 | tr '\n' '|')" ;; esac
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/subtask.sh" move "${p}-s4" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) a slice branch adding an id-less and an empty slice card named as two cards on the trunk — subtask.sh move exited 0: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=board-id-integrity' "$SB_TMP/rec-d"/*.tsv 2>/dev/null \
    || cf "(d) no progress record carries refusal=board-id-integrity: $(cat "$SB_TMP/rec-d"/*.tsv 2>/dev/null | cut -c1-200) / output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  case "$out" in *"subtasks/$p/todo/${p}-s6-twin.md: no id: line"*) : ;; *) cf "(d) the refusal does not name the id-less slice card: $(printf '%s' "$out" | grep '⚠' | head -4 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"subtasks/$p/todo/${p}-s5-hollow.md: empty file"*) : ;; *) cf "(d) the refusal does not name the empty slice card: $(printf '%s' "$out" | grep '⚠' | head -4 | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s4-twins.md" && cf "(d) the slice advanced despite the refusal"
  finish "subtask.sh move <id> qa_complete runs the frontmatter-id and blocks checks for a slice whose branch changes only slice cards: it refuses a slice card whose id disagrees with its file name (refusal=board-id-integrity), a well-formed one lands with the line saying [d] and [i] ran, a slice whose id already disagrees on the trunk lands by its own move, and an id-less or empty slice card named as a card on the trunk is refused"
  teardown
}

# =============================================================================
# CASE - A BRANCH THAT CHANGES ONLY A SLICE CARD IN THE RETIRED TREE progress/done/subtasks/<parent>/<column>/ RUNS THE FRONTMATTER-ID CHECK [d].
# The widened `progress/<column>/*.md` arm of kit_board_property_check also matches a slice card filed under progress/done/subtasks/ (a parent that finished
# keeps its slices there), and the case above covers progress/subtasks/ only. A slice card there whose id disagrees with its file name is not landed.
# =============================================================================
case_a_slice_branch_that_changes_only_a_retired_tree_slice_card_runs_the_id_check() {
  cf_reset
  if ! has_issue_template; then skp "a slice branch that changes only a slice card under progress/done/subtasks/ runs the frontmatter-id check" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  _bpf_seed_requirements
  local p="$SB_PREFIX-1063" out rc s
  seed_issue in_progress "$p" parent chore "Decomposed parent" >/dev/null
  _seed_subtask "$p" s1 dev_complete badid "A slice whose branch breaks a retired-tree slice id" "feature/${p}-s1" >/dev/null
  _seed_subtask "$p" s2 dev_complete goodid "A slice whose branch adds a well-formed retired-tree slice card" "feature/${p}-s2" >/dev/null
  publish_sandbox
  for s in s1 s2; do
    git -C "$SB_WORK" checkout -q -b "feature/${p}-$s" "$SB_TRUNK" >/dev/null 2>&1
    if [ "$s" = s1 ]; then _bpf_card_file "$SB_WORK/progress/done/subtasks/$p/todo/${p}-s9-stray.md" "${p}-s7"
    else _bpf_card_file "$SB_WORK/progress/done/subtasks/$p/todo/${p}-s8-fine.md" "${p}-s8"; fi
    git -C "$SB_WORK" add -A >/dev/null 2>&1
    sbcommit -m "[Dev] ${p}-$s: the slice's work" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" push -u origin "feature/${p}-$s" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  done
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a slice branch adding a retired-tree slice card whose id disagrees with its file name - subtask.sh move exited 0: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=board-id-integrity' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=board-id-integrity: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200) / output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-badid.md" && cf "(a) the slice advanced despite the refusal"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a slice branch adding a well-formed retired-tree slice card - subtask.sh move exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"BOARD_PROPERTY_CHECK: PASS — ran: d i"*) : ;; *) cf "(b) the line does not say [d] and [i] ran: $(printf '%s' "$out" | grep 'BOARD_PROPERTY_CHECK' | head -2 | tr '\n' '|')" ;; esac
  finish "subtask.sh move <id> qa_complete runs the frontmatter-id check for a slice whose branch changes only a slice card under progress/done/subtasks/: a card whose id disagrees with its file name is refused (refusal=board-id-integrity), a well-formed one lands with the line saying [d] and [i] ran"
  teardown
}
