# KIT-CLASS: MIXED — self-test harness, QA-authored mutants the landing gate executes. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/mutants.sh — sourced by scripts/test/run.sh, never run on its own.
# lib/mutants.sh: a mutant is a patch QA commits on the trunk under dev/evidence/<card>/mutants/; finish-pr.sh runs the project's declared MUTANT_CMD on
# the unmutated branch export and once per mutant, and refuses a survivor. Every case lands (or tries to) a card whose code lives in src/ and whose test is
# tests/run.sh, over a real sandbox trunk and branch; nothing here stubs the mutant check.
# =============================================================================

# _mz_world <id> [<MUTANT_CMD text, or "-" for none>] — the trunk holds src/limit.sh, tests/run.sh, the declarations and the card; the branch changes src/other.sh
# (a code path, so the check is armed) and nothing the mutants name. The patches are added by _mz_mutant, and the branch by _mz_branch.
_mz_world() {
  local id="$1" cmd="${2:-sh tests/run.sh}" cfg="$SB_WORK/scripts/config.sh"
  seed_issue dev_complete "$id" mut chore "A card whose code a mutant can change" "feature/$id-work"
  mkdir -p "$SB_WORK/src" "$SB_WORK/tests"
  printf 'ok() { [ "$1" -le 10 ]; }\nunused() { echo untested; }\n' > "$SB_WORK/src/limit.sh"
  printf '. src/limit.sh\nok 10 || { echo "RED: ten should be ok"; exit 1; }\nok 11 && { echo "RED: eleven should be refused"; exit 1; }\nexit 0\n' > "$SB_WORK/tests/run.sh"
  _array_set_body "$cfg" CODE_GLOBS '  "src/*"'
  _array_set_body "$cfg" TEST_GLOBS '  "tests/*"'
  [ "$cmd" = "-" ] || printf "MUTANT_CMD='%s'\n" "$cmd" >> "$cfg"
  publish_sandbox
}

# _mz_branch <id> — the branch, cut from the trunk, changing src/other.sh.
_mz_branch() {
  local id="$1"
  git -C "$SB_WORK" checkout -b "feature/${id}-work" "$SB_TRUNK" --quiet >/dev/null 2>&1
  printf 'other() { echo other; }\n' > "$SB_WORK/src/other.sh"
  git -C "$SB_WORK" add src/other.sh >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: change the code" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${id}-work" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
}

# _mz_mutant <id> <AC> <nn> <Expect text> <sed expression over src/limit.sh> — a mutant committed on the trunk: the header, a blank line, `git diff` of the edit.
_mz_mutant() {
  local id="$1" ac="$2" nn="$3" expect="$4" expr="$5" d="$SB_WORK/dev/evidence/$1/mutants" body
  mkdir -p "$d"
  sed -i.bak -e "$expr" "$SB_WORK/src/limit.sh" && rm -f "$SB_WORK/src/limit.sh.bak"
  body="$(git -C "$SB_WORK" diff -- src/limit.sh)"
  git -C "$SB_WORK" checkout -- src/limit.sh
  [ -n "$body" ] || _fixture_die "_mz_mutant: the edit '$expr' changed nothing in src/limit.sh"
  { printf 'AC: %s\nBoundary: input exactly 10 is accepted\nExpect: %s\n\n%s\n' "$ac" "$expect" "$body"; } > "$d/$ac-$nn.patch"
}

# _mz_land_mutants <id> — the patches (and a waiver file already written) on the trunk, pushed.
_mz_commit_trunk() {
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[QA] $1: the mutants" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
}

# _mz_land <id> <tag> — finish-pr.sh on the card; sets MZ_OUT and MZ_RC; the progress records of the run are in $SB_TMP/rec-<tag>.
_mz_land() {
  MZ_OUT="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$2" ${MZ_ENV:-} "$SB_WORK/scripts/finish-pr.sh" "$1" 2>&1 )"; MZ_RC=$?
}
_mz_refused_with() { grep -q "refusal=$2" "$SB_TMP/rec-$1"/*.tsv 2>/dev/null; }

# _mz_refused <rule> <tag> <what> — a landing that was refused with <rule>, merging nothing.
_mz_refused() {
  [ "$MZ_RC" -ne 0 ] || cf "($3) finish-pr.sh exited 0, want refusal=$1"
  _mz_refused_with "$2" "$1" || cf "($3) no refusal=$1 record: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-320)"
  origin_has_path "src/other.sh" && cf "($3) the branch was merged before the refusal"
  return 0
}

# M1 — a mutant no test notices refuses the landing
case_finish_pr_mutant_survivor_refuses() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-771"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: nothing' 's/echo untested/echo changed/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-survived a "survivor"
  case "$MZ_OUT" in *"AC1-01.patch"*) : ;; *) cf "the refusal does not name the surviving mutant: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "progress/qa_complete/$id-mut.md" && cf "the card advanced despite the refusal"
  finish "finish-pr.sh refuses a landing with a surviving mutant, naming its file, with refusal=mutant-survived and nothing merged"
  teardown
}

# M2 — a mutant the tests kill, on the text QA named, lands and is counted
case_finish_pr_mutant_killed_lands() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-772"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "a mutant the tests kill — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 1 killed (AC1 1)"*) : ;; *) cf "no 'MUTANT_CHECK: PASS — 1 killed (AC1 1)' line: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "progress/qa_complete/$id-mut.md" || cf "the card did not reach qa_complete/"
  finish "finish-pr.sh lands a card whose mutant MUTANT_CMD kills on the Expect: text, counting it in one MUTANT_CHECK line"
  teardown
}

# M3 — red for another reason than the boundary is not a kill
case_finish_pr_mutant_wrong_red_refuses() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-773"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: eleven is refused' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-wrong-red a "wrong red"
  finish "finish-pr.sh refuses a mutant that turns MUTANT_CMD red without the Expect: text QA named, with refusal=mutant-wrong-red"
  teardown
}

# M4 — a red baseline means nothing was measured
case_finish_pr_mutant_red_baseline_is_could_not_run() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-774"
  _mz_world "$id" 'sh tests/run.sh && false'
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-check-could-not-run a "red baseline"
  case "$MZ_OUT" in *"UNMUTATED"*) : ;; *) cf "the refusal does not say the unmutated export was red: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh reads a MUTANT_CMD that is red on the unmutated export as could-not-run, never as a kill"
  teardown
}

# M5 + M6 — an unusable mutant is refused with its reason, and one may not touch a test
case_finish_pr_mutant_unusable_refuses() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-775" d
  # the declared command leaves a marker when it runs: an unusable mutant is refused BEFORE any run, so the marker must not exist
  _mz_world "$id" "sh tests/run.sh && touch \"$SB_TMP/mz-ran\""
  d="$SB_WORK/dev/evidence/$id/mutants"; mkdir -p "$d"
  # (a) Expect: ?   (b) an AC the card does not have   (c) a patch of the test file
  _mz_mutant "$id" AC1 01 '?' 's/-le 10/-lt 10/'
  _mz_mutant "$id" AC9 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  sed -i.bak -e 's/exit 0/exit 0 # changed/' "$SB_WORK/tests/run.sh" && rm -f "$SB_WORK/tests/run.sh.bak"
  { printf 'AC: AC1\nBoundary: the test\nExpect: RED: ten should be ok\n\n%s\n' "$(git -C "$SB_WORK" diff -- tests/run.sh)"; } > "$d/AC1-03.patch"
  git -C "$SB_WORK" checkout -- tests/run.sh
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-unusable a "unusable"
  [ ! -e "$SB_TMP/mz-ran" ] || cf "MUTANT_CMD ran although the mutants were unusable: the static checks come before any run"
  case "$MZ_OUT" in *"AC1-01.patch: Expect: ?"*) : ;; *) cf "(a) 'Expect: ?' is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$MZ_OUT" in *"AC9-01.patch: AC: AC9 is not an AC id"*) : ;; *) cf "(b) the unknown AC is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$MZ_OUT" in *"AC1-03.patch: touches tests/run.sh"*) : ;; *) cf "(c) the patch of a test file is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "finish-pr.sh refuses unusable mutants in one refusal that names each file and its reason: Expect: ?, an AC the card lacks, and a patch of a test path"
  teardown
}

# M7 — every PASS AC needs a mutant or a waiver with a reason
case_finish_pr_mutant_coverage_needs_a_mutant_or_a_waiver() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-776"
  _mz_world "$id"
  # a mutant for no AC the card passes would be unusable; here the card has AC1 only and nothing covers it
  mkdir -p "$SB_WORK/dev/evidence/$id/mutants"; printf 'AC1: tooshort\n' > "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-unusable a "a one-word waiver"
  case "$MZ_OUT" in *"AC1: a PASS row with no mutant and no waiver"*) : ;; *) cf "(a) the uncovered AC is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  printf 'AC1: no behaviour to mutate, a documentation row\n' > "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  _mz_commit_trunk "$id"; _mz_land "$id" b
  [ "$MZ_RC" -eq 0 ] || cf "(b) a waiver with a reason — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"waived (AC1)"*) : ;; *) cf "(b) the waiver is not counted in the MUTANT_CHECK line: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh refuses a PASS row with no mutant and a one-word waiver, naming the AC, and lands it once the waiver gives a reason, counting it"
  teardown
}

# M8 — the zero-behaviour-change guard: undeclared means one printed line and no run
case_finish_pr_mutant_undeclared_does_not_run() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-777"
  _mz_world "$id" -
  _mz_mutant "$id" AC1 01 'RED: nothing' 's/echo untested/echo changed/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "MUTANT_CMD undeclared — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"MUTANT_CHECK: did not run — MUTANT_CMD is undeclared"*) : ;; *) cf "no 'did not run — MUTANT_CMD is undeclared' line: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh with MUTANT_CMD undeclared on the trunk lands as before and prints one MUTANT_CHECK did-not-run line, running nothing"
  teardown
}

# M9 + M10 — a branch cannot undeclare the command or take a mutant away
case_finish_pr_mutant_branch_cannot_undeclare_or_delete() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-778"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: nothing' 's/echo untested/echo changed/'
  _mz_commit_trunk "$id"
  git -C "$SB_WORK" checkout -b "feature/${id}-work" "$SB_TRUNK" --quiet >/dev/null 2>&1
  sed -i.bak -e '/^MUTANT_CMD=/d' "$SB_WORK/scripts/config.sh" && rm -f "$SB_WORK/scripts/config.sh.bak"
  git -C "$SB_WORK" rm -q -r "dev/evidence/$id" >/dev/null 2>&1
  printf 'other() { echo other; }\n' > "$SB_WORK/src/other.sh"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: change the code, the declaration and the mutants" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${id}-work" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  _mz_land "$id" a
  _mz_refused mutant-survived a "a branch that undeclared the command and deleted the mutant"
  finish "finish-pr.sh still refuses the surviving mutant when the branch deletes MUTANT_CMD from its own config.sh and deletes the mutant file: both are read from the trunk"
  teardown
}

# M11 — the runs happen before the lock is taken
case_finish_pr_mutant_runs_before_the_lock() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-779"
  # the declaration is single-quoted in config.sh, so the path is double-quoted inside it
  _mz_world "$id" "sh tests/run.sh && test ! -e \"$SB_WORK/.kanban-wt.lock\""
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "MUTANT_CMD asserts the board lock is not held, and a landing that runs it before the lock exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 1 killed"*) : ;; *) cf "the mutant check did not run and pass: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)" ;; esac
  [ ! -e "$SB_WORK/.kanban-wt.lock" ] || cf "a lock is left behind: $(ls -la "$SB_WORK/.kanban-wt.lock" | head -2 | tr '\n' ' ')"
  finish "finish-pr.sh runs MUTANT_CMD before it takes the board lock (a command that fails while the lock is held passes), and leaves no scratch behind"
  teardown
}

# M13 — a hang is could-not-run, never a kill
case_finish_pr_mutant_hang_is_could_not_run_not_killed() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-780"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/ok() { \[ "\$1" -le 10 \]; }/ok() { while :; do :; done; }/'
  _mz_commit_trunk "$id"; _mz_branch "$id"
  MZ_ENV="KIT_MUTANT_MIN_SECONDS=2" _mz_land "$id" a
  _mz_refused mutant-check-could-not-run a "a hang"
  case "$MZ_OUT" in *"did not finish within"*) : ;; *) cf "the refusal does not say the run did not finish: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh reads a MUTANT_CMD that hangs with a mutant applied as could-not-run, never as a kill"
  teardown
}
