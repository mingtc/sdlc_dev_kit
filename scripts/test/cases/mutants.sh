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
  before_the_verdict sbcommit -m "[Dev] ${id}: change the code" --quiet >/dev/null 2>&1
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

# _mz_commit_trunk <id> — the patches (and a waiver file already written) on the trunk, pushed.
_mz_commit_trunk() {
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[QA] $1: the mutants" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1
}

# _mz_land <id> <tag> — finish-pr.sh on the card; sets MZ_OUT and MZ_RC; the progress records of the run are in $SB_TMP/rec-<tag>.
# MZ_ENV holds extra assignments for env, ONE PER LINE: a value may hold a space (a PATH entry such as
# `Program Files`), so the list is split on newlines only, with globbing off.
_mz_land() {
  MZ_OUT="$( cd "$SB_WORK" && set -f && IFS=$'\n' && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$2" ${MZ_ENV:-} "$SB_WORK/scripts/finish-pr.sh" "$1" 2>&1 )"; MZ_RC=$?
}
_mz_refused_with() { grep -q "refusal=$2" "$SB_TMP/rec-$1"/*.tsv 2>/dev/null; }

# _mz_refused <rule> <tag> <what> — a landing that was refused with <rule>, merging nothing.
_mz_refused() {
  [ "$MZ_RC" -ne 0 ] || cf "($3) finish-pr.sh exited 0, want refusal=$1"
  _mz_refused_with "$2" "$1" || cf "($3) no refusal=$1 record: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-320)"
  origin_has_path "src/other.sh" && cf "($3) the branch was merged before the refusal"
  return 0
}

# A mutant no test notices refuses the landing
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

# A mutant the tests kill, on the text QA named, lands and is counted
case_finish_pr_mutant_killed_lands() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-772"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  # AC1-02's Expect: is written as dev/evidence/README.md shows it, quoted: the one surrounding pair is not part of the text matched.
  _mz_mutant "$id" AC1 02 '"RED: ten should be ok"' 's/-le 10/-le 9/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "a mutant the tests kill — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 2 killed (AC1 2)"*) : ;; *) cf "no 'MUTANT_CHECK: PASS — 2 killed (AC1 2)' line (AC1-02 quotes its Expect: as the README does): $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "progress/qa_complete/$id-mut.md" || cf "the card did not reach qa_complete/"
  finish "finish-pr.sh lands a card whose mutants MUTANT_CMD kills on the Expect: text, a quoted Expect: as the README writes it among them, counting them in one MUTANT_CHECK line"
  teardown
}

# Red for another reason than the boundary is not a kill
case_finish_pr_mutant_wrong_red_refuses() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-773"
  # The command prints, before the test's own output: a green line new on every run (its pid), as a test runner's timing line is; a line new on every run
  # that holds "red" inside a word; and a line naming a failure that the unmutated run prints too. The refusal names the line the mutant turned red, none of these.
  _mz_world "$id" 'echo "ok  pkg 0.$$s"; echo "redirecting $$"; echo "0 failed"; sh tests/run.sh'
  _mz_mutant "$id" AC1 01 'RED: eleven is refused' 's/-le 10/-lt 10/'
  # AC1-02 turns the run red with no new line that names a failure: ok() exits 3 and the test prints nothing.
  _mz_mutant "$id" AC1 02 'RED: exits three' 's/-le 10 ];/-le 10 ] || exit 3;/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-wrong-red a "wrong red"
  case "$MZ_OUT" in *"AC1-01.patch (AC1) — red, but not on the Expect: text; the first new line naming a failure word was: RED: ten should be ok"*) : ;; *) cf "(a) the refusal does not name AC1-01's red line, RED: ten should be ok: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"red line was: ok  pkg"*|*"failure word was: ok  pkg"*) cf "(a) the refusal names the green line 1 as the first new line naming a failure word: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"AC1-02.patch (AC1) — red, but not on the Expect: text; no new line of its output names a failure"*"its last line was: 0 failed"*) : ;; *) cf "(b) the refusal does not say AC1-02's output names no failure in a new line, with its last line: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"red line was: 0 failed"*|*"failure word was: 0 failed"*) cf "(c) the refusal names a line the unmutated run printed too as the first new line naming a failure word: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"red line was: redirecting"*|*"failure word was: redirecting"*) cf "(d) the refusal reads red inside a word (redirecting) as a failure word: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  finish "finish-pr.sh refuses a mutant that turns MUTANT_CMD red without the Expect: text QA named, with refusal=mutant-wrong-red, naming the first new line that names a failure (not line 1, not a line both runs print, not red inside a word), or saying no new line does"
  teardown
}

# The line a wrong-red refusal shows is cut on a character, read against the baseline whatever the temporary directory is called, and chosen by one list
# =============================================================================
# CASE - THE FIRST NEW LINE NAMING A FAILURE WORD IS SHOWN WHOLE AND ON A CHARACTER, AND THE BASELINE IS READ FROM A TMPDIR HOLDING A BACKSLASH.
# _mut_red_line shows QA one line, cut to 160. (a) The cut was `cut -c1-160`, which counts bytes under some locales and so splits a three-byte character
# and prints invalid UTF-8: the line here is 100 three-byte characters under LC_ALL=C and is shown whole. (b) The unmutated run's lines were passed to awk
# with -v, which reads backslash escapes, so a TMPDIR holding `\t` made the baseline unreadable and a line both runs print ("0 failed") was named as the
# first new line: the refusal here must still name the line the mutant added. (c) The list of failure words is written once in lib/mutants.sh.
# =============================================================================
case_finish_pr_mutant_red_line_is_cut_on_a_character_and_read_against_the_baseline_in_any_tmpdir() {
  cf_reset
  local L="the wrong-red refusal shows the first new line naming a failure word whole and cut on a character, reads the baseline from a TMPDIR that holds a backslash, and the failure words are listed once in lib/mutants.sh"
  local u="" i bs line_cmd uni="" loc="" l
  for l in en_US.UTF-8 C.UTF-8; do [ "$(LC_ALL=$l locale charmap 2>/dev/null)" = UTF-8 ] && { loc="$l"; break; }; done
  [ -n "$loc" ] || { skp "$L" "no UTF-8 locale on this host (en_US.UTF-8, C.UTF-8): the cut on a character has nothing to choose"; return; }
  make_sandbox
  local id="$SB_PREFIX-776"
  for i in $(seq 1 100); do uni="$uni"$'\343\201\202'; done
  # the unmutated run and the mutated run both print "0 failed"; only the mutated run prints the long line
  _mz_world "$id" "echo \"0 failed\"; sh tests/run.sh >/dev/null && exit 0; echo \"RED: $uni\"; exit 1"
  _mz_mutant "$id" AC1 01 'RED: eleven is refused' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"
  bs="$SB_TMP/tmp-with-a-backslash-\\t-in-it"
  mkdir -p "$bs"
  MZ_ENV="LC_ALL=C"$'\n'"TMPDIR=$bs" _mz_land "$id" a
  _mz_refused mutant-wrong-red a "red line"
  case "$MZ_OUT" in *"the first new line naming a failure word was: RED: $uni"*) : ;; *) cf "(a) the refusal does not show the 100-character line whole (a cut inside a character): $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"was: 0 failed"*) cf "(b) a TMPDIR holding a backslash made the baseline unreadable: the refusal names a line both runs print: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  [ "$(grep -c 'panic' "$REAL_SCRIPTS/lib/mutants.sh")" -eq 1 ] || cf "(c) the failure-word list (panic is in it) is written $(grep -c 'panic' "$REAL_SCRIPTS/lib/mutants.sh") times in lib/mutants.sh, not once"
  finish "$L"
  teardown
}

# A red baseline means nothing was measured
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

# A POST_MERGE_PREP that fails in the export is refused with its status: exit 1 plain (a), and a command not on PATH (127) with what the
# shell meant by it and how the declaration loads a profile's toolchain itself (b). The mutant runs come before the pre-merge gate, so this
# refusal is the first a failing prep meets.
case_finish_pr_mutant_prep_failure_names_its_status_and_what_127_means() {
  cf_reset
  local id v prep
  for v in a b; do
    make_sandbox
    id="$SB_PREFIX-779"
    case "$v" in a) prep="exit 1" ;; b) prep="kit_no_such_command_on_path" ;; esac
    _mz_world "$id"
    grep -v '^POST_MERGE_PREP=' "$SB_WORK/scripts/config.sh" > "$SB_TMP/config.sh" || true
    printf "POST_MERGE_PREP='%s'\n" "$prep" >> "$SB_TMP/config.sh"
    cat "$SB_TMP/config.sh" > "$SB_WORK/scripts/config.sh"
    _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
    _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" "$v"
    _mz_refused mutant-check-could-not-run "$v" "a failing POST_MERGE_PREP"
    case "$v" in
      a) case "$MZ_OUT" in *"POST_MERGE_PREP exited 1 in the export"*) : ;; *) cf "(a) the refusal does not name the prep's status: $(printf '%s' "$MZ_OUT" | grep -F 'POST_MERGE_PREP' | tr '\n' '|' | cut -c1-300)" ;; esac
         case "$MZ_OUT" in *"is usually the shell's"*) cf "(a) a prep that exited 1 carries the not-found hint" ;; esac ;;
      b) case "$MZ_OUT" in *"POST_MERGE_PREP exited 127 in the export"*"Exit 127 is usually the shell's 'command not found'"*"nvm.sh"*"Next: "*) : ;; *) cf "(b) the refusal does not name 127 and what the shell meant by it before its Next: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)" ;; esac ;;
    esac
    teardown
  done
  finish "finish-pr.sh refuses a POST_MERGE_PREP that fails in the mutant export with its exit status (a), and for 127 with what the shell meant by it (b)"
}

# An unusable mutant is refused with its reason, and one may not touch a test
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
  # (a2) the README writes Expect: quoted: a quoted ? is the same placeholder once the one surrounding pair is taken off, so it is refused as one
  _mz_mutant "$id" AC1 02 '"?"' 's/-le 10/-le 9/'
  sed -i.bak -e 's/exit 0/exit 0 # changed/' "$SB_WORK/tests/run.sh" && rm -f "$SB_WORK/tests/run.sh.bak"
  { printf 'AC: AC1\nBoundary: the test\nExpect: RED: ten should be ok\n\n%s\n' "$(git -C "$SB_WORK" diff -- tests/run.sh)"; } > "$d/AC1-03.patch"
  git -C "$SB_WORK" checkout -- tests/run.sh
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  _mz_refused mutant-unusable a "unusable"
  [ ! -e "$SB_TMP/mz-ran" ] || cf "MUTANT_CMD ran although the mutants were unusable: the static checks come before any run"
  case "$MZ_OUT" in *"AC1-01.patch: Expect: ?"*) : ;; *) cf "(a) 'Expect: ?' is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$MZ_OUT" in *"AC1-02.patch: Expect: ?"*) : ;; *) cf "(a2) a quoted 'Expect: \"?\"' is not refused as the placeholder: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$MZ_OUT" in *"AC9-01.patch: AC: AC9 is not an AC id"*) : ;; *) cf "(b) the unknown AC is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$MZ_OUT" in *"AC1-03.patch: touches tests/run.sh"*) : ;; *) cf "(c) the patch of a test file is not named: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "finish-pr.sh refuses unusable mutants in one refusal that names each file and its reason: Expect: ? (quoted or not), an AC the card lacks, and a patch of a test path"
  teardown
}

# Every PASS AC needs a mutant or a waiver with a reason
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

# The zero-behaviour-change guard: undeclared means one printed line and no run
case_finish_pr_mutant_undeclared_does_not_run() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-777"
  _mz_world "$id" -
  _mz_mutant "$id" AC1 01 'RED: nothing' 's/echo untested/echo changed/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "MUTANT_CMD undeclared — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"MUTANT_CHECK: did not run — MUTANT_CMD is not set"*) : ;; *) cf "no 'did not run — MUTANT_CMD is not set' line: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh with MUTANT_CMD undeclared on the trunk lands as before and prints one MUTANT_CHECK did-not-run line, running nothing"
  teardown
}

# A branch cannot undeclare the command or take a mutant away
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

# The runs happen before the lock is taken
case_finish_pr_mutant_runs_before_the_lock() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-779"
  # the declaration is single-quoted in config.sh, so the path is double-quoted inside it
  _mz_world "$id" "sh tests/run.sh && test ! -e \"$SB_WORK/.kanban-wt.lock\""
  mkdir -p "$SB_TMP/tmpd"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; MZ_ENV="TMPDIR=$SB_TMP/tmpd" _mz_land "$id" a
  ls "$SB_TMP/tmpd" 2>/dev/null | grep 'finish-pr-mutants' >/dev/null && cf "the mutant check left its scratch directory behind: $(ls "$SB_TMP/tmpd" | tr '\n' ' ')"
  [ "$MZ_RC" -eq 0 ] || cf "MUTANT_CMD asserts the board lock is not held, and a landing that runs it before the lock exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 1 killed"*) : ;; *) cf "the mutant check did not run and pass: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)" ;; esac
  [ ! -e "$SB_WORK/.kanban-wt.lock" ] || cf "a lock is left behind: $(ls -la "$SB_WORK/.kanban-wt.lock" | head -2 | tr '\n' ' ')"
  finish "finish-pr.sh runs MUTANT_CMD before it takes the board lock (a command that fails while the lock is held passes), and leaves no scratch behind"
  teardown
}

# _mz_hang <seconds> <pid file> — the sed edit that makes `ok` start a child that long and record the child's pid.
_mz_hang() { printf 's|ok() { \\[ "\\$1" -le 10 \\]; }|ok() { sleep %s \\& echo $! >> "%s"; wait $!; }|' "$1" "$2"; }
# _mz_alive <pid file> — the recorded pids still running (a zombie is not), on one line. Only what this case's own command
# recorded: a process matched by name could be another run's.
_mz_alive() {
  local p s out=""
  [ -f "$1" ] || return 0
  for p in $(cat "$1"); do
    s="$(ps -o stat= -p "$p" 2>/dev/null)"
    case "$s" in ''|*Z*) ;; *) out="$out $p" ;; esac
  done
  printf '%s' "${out# }"
}

# A hang is could-not-run, never a kill
case_finish_pr_mutant_hang_is_could_not_run_not_killed() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-780" hp="$SB_TMP/hang.pids" left
  _mz_world "$id"
  # the mutant makes `ok` start a child (sleep 3171) that outlives a kill of the shell alone: the watchdog must take the whole tree
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' "$(_mz_hang 3171 "$hp")"
  _mz_commit_trunk "$id"; _mz_branch "$id"
  MZ_ENV="KIT_MUTANT_MIN_SECONDS=2" _mz_land "$id" a
  _mz_refused mutant-check-could-not-run a "a hang"
  [ -s "$hp" ] || cf "(instrument) the hung command recorded no child, so the tree check has no subject"
  left="$(_mz_alive "$hp")"
  [ -z "$left" ] || { cf "the watchdog left the hung command's child (sleep 3171) running: $left"; kill $left 2>/dev/null || true; }
  case "$MZ_OUT" in *"did not finish within"*) : ;; *) cf "the refusal does not say the run did not finish: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "finish-pr.sh reads a MUTANT_CMD that hangs with a mutant applied as could-not-run, never as a kill"
  teardown
}

# A TMPDIR inside a git work tree must not let git find that repository from the export
case_finish_pr_mutant_export_ignores_an_outer_work_tree() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-781"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"
  mkdir -p "$SB_WORK/.tmpx"; printf '.tmpx/\n' >> "$SB_WORK/.git/info/exclude"
  MZ_ENV="TMPDIR=$SB_WORK/.tmpx" _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "a killed mutant with TMPDIR inside the project's work tree — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -8 | tr '\n' '|' | cut -c1-500)"
  case "$MZ_OUT" in *"mutant-survived"*|*"surviving mutant"*) cf "a mutant git never applied (it found the outer repository) was read as surviving: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "the mutant export is judged on its own: with TMPDIR inside a git work tree a correct branch is not refused for a mutant that git never applied"
  teardown
}

# =============================================================================
# CASE — A MUTANT IS READ AT THE PROJECT'S ROOT, WHEREVER THE COMMAND WAS STARTED.
# `git apply` run in a subdirectory of a work tree applies a patch relative to that subdirectory and skips every path outside it, so
# `--numstat` prints nothing and a correct mutant reads as "git cannot read it as a patch". The rows start in tests/, a subdirectory
# the mutant does not touch: started in src/, which holds the file it changes, nothing would be skipped and the rows could not fail.
#   (i) a landing started from tests/ over a mutant the tests kill lands, counting it;
#   (ii) a move to qa_complete/ started from tests/ reads the mutant's structure and is not refused for it.
# =============================================================================
case_a_mutant_is_read_at_the_root_when_the_landing_or_the_move_starts_in_a_subdirectory() {
  cf_reset
  local L="a landing and a move to qa_complete/ started from a subdirectory read a correct mutant at the project's root: the landing lands and counts it, the move reads its structure, and neither says git cannot read it as a patch"
  local id out rc

  # --- (i) the landing, from tests/ -------------------------------------------------------
  make_sandbox
  id="$SB_PREFIX-792"
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"
  [ -d "$SB_WORK/tests" ] || _fixture_die "${FUNCNAME[0]}: (i) the project has no tests/ to start in"
  MZ_OUT="$( cd "$SB_WORK/tests" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-i" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; MZ_RC=$?
  case "$MZ_OUT" in *"git cannot read it as a patch"*) cf "(i) from tests/, the landing read a correct mutant as no patch: $(printf '%s' "$MZ_OUT" | grep -A2 'cannot be used' | tr '\n' '|' | cut -c1-300)" ;; esac
  [ "$MZ_RC" -eq 0 ] || cf "(i) a landing from tests/ over a mutant the tests kill — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-400)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 1 killed (AC1 1)"*) : ;; *) cf "(i) no 'MUTANT_CHECK: PASS — 1 killed (AC1 1)' line: $(printf '%s' "$MZ_OUT" | grep MUTANT | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown

  # --- (ii) the move, from tests/ ------------------------------------------------------------
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  id="$SB_PREFIX-793"
  _mz_world "$id" "sh tests/run.sh"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"
  out="$( cd "$SB_WORK/tests" && env KIT_PROGRESS_DIR="$SB_TMP/rec-ii" "$SB_WORK/scripts/move-issue.sh" "$id" qa_complete --role QA --note "Review" 2>&1 )"; rc=$?
  grep -q 'refusal=mutant-unusable' "$SB_TMP/rec-ii"/*.tsv 2>/dev/null && cf "(ii) from tests/, the move was refused mutant-unusable (rc=$rc): $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"git cannot read it as a patch"*) cf "(ii) from tests/, the move read a correct mutant as no patch: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"MUTANT_CHECK (static): 1 mutant file(s) read"*) : ;; *) cf "(ii) the move printed no 'MUTANT_CHECK (static): 1 mutant file(s) read' line (rc=$rc): $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "$L"
  teardown
}

# A signal during the runs reaps the run's whole tree and leaves no scratch
case_finish_pr_mutant_runs_are_reaped_on_a_signal() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-782" pid n=0 hp="$SB_TMP/hang.pids" left
  _mz_world "$id"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' "$(_mz_hang 3172 "$hp")"
  _mz_commit_trunk "$id"; _mz_branch "$id"
  mkdir -p "$SB_TMP/tmpsig"
  bash -c 'cd "$1" && exec env FINISH_PR_TEST_ALLOW_STUB=1 FINISH_PR_VERIFY_CMD=true FINISH_PR_PREMERGE_CMD=true KIT_PROGRESS_DIR="$2" TMPDIR="$3" "$1/scripts/finish-pr.sh" "$4"' _ "$SB_WORK" "$SB_TMP/rec-sig" "$SB_TMP/tmpsig" "$id" > "$SB_TMP/sig.out" 2>&1 &
  pid=$!
  while [ "$n" -lt 300 ] && [ ! -s "$hp" ]; do sleep 0.5; n=$((n + 1)); done
  [ -s "$hp" ] || cf "the hung mutant command never started, so the signal row has no subject"
  kill -TERM "$pid" 2>/dev/null || true
  n=0; while [ "$n" -lt 100 ] && kill -0 "$pid" 2>/dev/null; do sleep 0.3; n=$((n + 1)); done
  # still there: it and everything below it, found by parent pid
  kill -0 "$pid" 2>/dev/null && { cf "finish-pr.sh did not exit after a TERM"; ( . "$REAL_SCRIPTS/lib/mutants.sh" && _mut_kill_tree "$pid" ); }
  sleep 1
  left="$(_mz_alive "$hp")"
  [ -z "$left" ] || { cf "the hung command's process survived the signal (sleep 3172): $left"; kill $left 2>/dev/null || true; }
  ls "$SB_TMP/tmpsig" 2>/dev/null | grep 'finish-pr-mutants' >/dev/null && cf "the mutant check left its scratch directory after a signal: $(ls "$SB_TMP/tmpsig" | tr '\n' ' ')"
  origin_has_path "src/other.sh" && cf "the branch was merged"
  # The shell must not narrate the kill: bash reports a background job that died of a signal ("Terminated: 15") on the shell's own stderr, and the reap is not an event to print.
  grep -q 'Terminated' "$SB_TMP/sig.out" 2>/dev/null && cf "a TERM printed bash's job-status line: $(grep 'Terminated' "$SB_TMP/sig.out" | head -n 2 | tr '\n' '|')"
  finish "a TERM to finish-pr.sh while the mutant runs are going reaps the run's whole process tree and removes its scratch directory"
  teardown
}

# The key: an input that moves between the runs and the lock refuses. Two inputs, each in a sandbox of its own: a mutant file on the trunk, and the trunk's runner.
_mz_inputs_changed() {   # <waivers|verify>
  local id="$SB_PREFIX-783"
  _mz_world "$id" "sh tests/run.sh && sh \"$SB_TMP/bump.sh\""
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"
  local edit
  case "$1" in
    waivers) edit="printf 'AC9: two words here\\n' >> \"dev/evidence/$id/mutants/waivers.txt\"" ;;
    verify)  edit="printf '# a trunk edit to the runner\\n' >> scripts/verify.sh" ;;
  esac
  # the declared command, run once, edits the remote trunk: an input the check read has moved when the lock is taken
  cat > "$SB_TMP/bump.sh" <<BUMP_EOF
#!/bin/sh
[ -e "$SB_TMP/bumped" ] && exit 0
touch "$SB_TMP/bumped"
rm -rf "$SB_TMP/bump"
git clone --no-local -q "$SB_ORIGIN" "$SB_TMP/bump" && cd "$SB_TMP/bump" && git config user.email t@t.invalid && git config user.name t \\
  && git checkout -q "$SB_TRUNK" && $edit && git add -A && git commit -qm bump && git push -q origin "$SB_TRUNK"
BUMP_EOF
  _mz_land "$id" a
  _mz_refused mutant-inputs-changed a "$1 changed"
}
case_finish_pr_mutant_inputs_changed_refuses() {
  cf_reset
  make_sandbox
  _mz_inputs_changed waivers
  teardown
  make_sandbox
  _mz_inputs_changed verify
  finish "finish-pr.sh refuses with mutant-inputs-changed, merging nothing, when a mutant file on the trunk, or the trunk's scripts/verify.sh, changed while the mutant runs were going"
  teardown
}

# The card's own verdict is refused before any mutant is paid for
case_finish_pr_verdict_refusal_comes_before_the_mutant_runs() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-784"
  _mz_world "$id" "sh tests/run.sh && touch \"$SB_TMP/mz-ran\""
  _hn_plant "$SB_WORK/progress/dev_complete/$id-mut.md"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"; _mz_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -ne 0 ] || cf "a HUMAN_NEEDED card landed"
  _mz_refused_with a qa-verdict-human-needed || cf "no refusal=qa-verdict-human-needed record: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$SB_TMP/mz-ran" ] || cf "MUTANT_CMD ran for a card whose table the verdict check refuses"
  finish "finish-pr.sh refuses a HUMAN_NEEDED card for its verdict before it pays for any mutant run"
  teardown
}

# =============================================================================
# CASE - AN ARMED LEVER WITH NO CARD TO RUN IT AGAINST SAYS SO.
# The line `MUTANT_CHECK: did not run - the card is not in progress/dev_complete/ on the trunk` was printed before any card sat in that column whether or not
# MUTANT_CMD was declared, so a dry read on a freshly snapshotted arm read the same in the lever arm and in the control arm and proved nothing about whether the
# command was armed. With MUTANT_CMD declared, the line names it and says there is no card to run it against; undeclared, it is the old line.
# =============================================================================
case_finish_pr_mutant_line_says_armed_when_no_card_is_in_dev_complete() {
  cf_reset
  local L="finish-pr.sh --dry-run over a card that is not in progress/dev_complete/ on the trunk prints a MUTANT_CHECK line that names a declared MUTANT_CMD as armed with no card to run it against, and the old line when none is declared"
  make_sandbox
  local id="$SB_PREFIX-786" out f
  _mz_world "$id" "sh tests/run.sh"
  f="progress/dev_complete/$id-mut.md"
  git -C "$SB_WORK" mv "$f" "progress/in_progress/$id-mut.md" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not put the card back in in_progress/"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[PM] $id: back to in_progress" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not publish the move"
  _mz_branch "$id"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$id" --dry-run 2>&1 )"
  case "$out" in *"MUTANT_CHECK"*) : ;; *) _fixture_die "${FUNCNAME[0]}: the dry run printed no MUTANT_CHECK line, so the premise is gone: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"MUTANT_CHECK: did not run"*"armed"*"sh tests/run.sh"*"no card to run it against"*) : ;; *) cf "(a) a declared MUTANT_CMD with no card in dev_complete/ is not said to be armed with no card to run it against: $(printf '%s' "$out" | grep 'MUTANT_CHECK' | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  make_sandbox
  _mz_world "$id" -
  git -C "$SB_WORK" mv "$f" "progress/in_progress/$id-mut.md" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not put the card back in in_progress/ (b)"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[PM] $id: back to in_progress" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not publish the move (b)"
  _mz_branch "$id"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$id" --dry-run 2>&1 )"
  case "$out" in *"MUTANT_CHECK: did not run"*"the card is not in progress/dev_complete/"*) : ;; *) cf "(b) (control) with MUTANT_CMD undeclared the old line is not printed: $(printf '%s' "$out" | grep 'MUTANT_CHECK' | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"armed"*"no card to run it against"*) cf "(b) (control) with MUTANT_CMD undeclared the line says the lever is armed: $(printf '%s' "$out" | grep 'MUTANT_CHECK' | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "$L"
  teardown
}

# _ms_config <MUTANT_CMD text> — the sandbox declares the lever (code under src/, tests under tests/, the command), with no card seeded.
_ms_config() {
  local cfg="$SB_WORK/scripts/config.sh"
  mkdir -p "$SB_WORK/src" "$SB_WORK/tests"
  printf 'ok() { [ "$1" -le 10 ]; }\nunused() { echo untested; }\n' > "$SB_WORK/src/limit.sh"
  printf '. src/limit.sh\nok 10 || { echo "RED: ten should be ok"; exit 1; }\nok 11 && { echo "RED: eleven should be refused"; exit 1; }\nexit 0\n' > "$SB_WORK/tests/run.sh"
  _array_set_body "$cfg" CODE_GLOBS '  "src/*"'
  _array_set_body "$cfg" TEST_GLOBS '  "tests/*"'
  printf "MUTANT_CMD='%s'\n" "$1" >> "$cfg"
  # Committed, because _mz_mutant builds a mutant from the diff against the tracked file.
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[PM] the mutant lever" --quiet >/dev/null 2>&1
}

# =============================================================================
# CASE - THE STATIC MUTANT CHECK RUNS AT THE MOVER AND AT A SLICE'S MOVE, AND NEITHER EXECUTES THE DECLARED COMMAND.
# The format checks on QA's mutant files (header, AC binding, the patch's paths and size, Expect: not ?) were made only inside finish-pr.sh's run, so a malformed file sat on
# the trunk until the landing and a card moved to qa_complete/ by hand or as a slice never met them. They are the one function (lib/mutants.sh), called with the card's own table
# and the trunk's files, and they run nothing: a command that executed an adopter's test suite at every move would be a cost nobody agreed to.
#   (a) move-issue.sh to qa_complete/ over a card whose mutant says `Expect: ?`: refusal=mutant-unusable, the file named, a Next, the card in dev_complete/;
#   (b) the same file made well-formed: no mutant-unusable refusal;
#   (c) both ways, MUTANT_CMD (which leaves a marker when it runs) never ran;
#   (d) subtask.sh move <slice> qa_complete: the same refusal for the slice's own mutants (dev/evidence/<slice id>/mutants/).
# =============================================================================
case_the_static_mutant_check_runs_at_the_mover_and_a_slices_move_and_executes_nothing() {
  cf_reset
  local L="move-issue.sh and subtask.sh move to qa_complete/ refuse a card whose mutant file is malformed (refusal=mutant-unusable, the file named, a Next), never refuse a well-formed one for it, and never run MUTANT_CMD"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-787" p="$SB_PREFIX-788" out rc f
  _mz_world "$id" "touch \"$SB_TMP/ms-ran\"; sh tests/run.sh"
  _mz_mutant "$id" AC1 01 '?' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$id" qa_complete --role QA --note "Review" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a card whose mutant says Expect: ? moved to qa_complete/ (exit 0)"
  grep -q 'refusal=mutant-unusable' "$SB_TMP/rec-a"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=mutant-unusable: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-500)"
  case "$out" in *"AC1-01.patch: Expect: ?"*) : ;; *) cf "(a) the refusal does not name AC1-01.patch and its reason: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"Next:"*"register-commit.sh --role QA"*) : ;; *) cf "(a) the refusal's Next does not name the route that lands QA's mutant file: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/dev_complete/$id-mut.md" || cf "(a) the card left dev_complete/ on a refused move"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$id" qa_complete --role QA --note "Review" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a card whose mutant file is well-formed did not move to qa_complete/ (exit $rc): $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  [ ! -e "$SB_TMP/ms-ran" ] || cf "(c) the mover ran MUTANT_CMD"
  teardown
  make_sandbox
  _seed_parent "$p"
  f="$(_seed_subtask "$p" s1 dev_complete slice "A slice whose mutant is malformed")"
  _ms_config "touch \"$SB_TMP/ms-ran2\"; sh tests/run.sh"
  _mz_mutant "${p}-s1" AC1 01 '?' 's/-le 10/-lt 10/'
  publish_sandbox
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) a slice whose mutant says Expect: ? moved to qa_complete/ (exit 0)"
  grep -q 'refusal=mutant-unusable' "$SB_TMP/rec-d"/*.tsv 2>/dev/null || cf "(d) no progress record carries refusal=mutant-unusable: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-500)"
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-slice.md" || cf "(d) the slice left dev_complete/ on a refused move"
  [ ! -e "$SB_TMP/ms-ran2" ] || cf "(c) subtask.sh ran MUTANT_CMD"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - A SLICE WITH ITS OWN BRANCH RUNS ITS MUTANTS AT ITS MOVE, AND A SLICE WITHOUT ONE SAYS IT DID NOT.
# subtask.sh move <slice> qa_complete read a slice's mutant files for their format and ran nothing, so a slice whose own branch carried a mutant no test noticed moved on, and the
# parent's landing ran the parent's mutants only. A slice has no squash and no lock, so there is no second run to re-check under: the runs are the same ones the landing makes, on the
# slice's own branch, at its move.
#   (a) a slice with its own branch and a surviving mutant is refused (mutant-survived, the file named), the slice left in dev_complete/;
#   (b) the same slice with a mutant the test kills moves, and the output carries MUTANT_CHECK: PASS;
#   (c) a slice with no branch of its own moves and says `did not run — the slice has no branch of its own` (the line is the answer, never silence);
#   (d) in a project that declares no MUTANT_CMD a slice with a branch moves and the line says the lever is off.
# =============================================================================
case_a_slice_with_its_own_branch_runs_its_mutants_at_its_move_and_one_without_says_it_did_not() {
  cf_reset
  local L="subtask.sh move <slice> qa_complete runs the declared mutant command on a slice's own branch (a survivor is refused, a kill moves), says it did not run for a slice with no branch of its own, and says the lever is off where no MUTANT_CMD is declared"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local p="$SB_PREFIX-797" out rc
  _seed_parent "$p"
  _seed_subtask "$p" s1 dev_complete work "A slice with a branch and a mutant" "feature/${p}-s1" >/dev/null
  _seed_subtask "$p" s2 dev_complete bare "A slice with no branch" >/dev/null
  _ms_config "sh tests/run.sh"
  publish_sandbox
  _mz_mutant "${p}-s1" AC1 01 'RED: nothing' 's/echo untested/echo changed/'
  _mz_commit_trunk "$p"
  git -C "$SB_WORK" checkout -b "feature/${p}-s1" "$SB_TRUNK" --quiet >/dev/null 2>&1
  printf 'other() { echo other; }\n' > "$SB_WORK/src/other.sh"
  git -C "$SB_WORK" add src/other.sh >/dev/null 2>&1; sbcommit -m "[Dev] ${p}-s1: change the code" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${p}-s1" --quiet >/dev/null 2>&1; git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a slice whose mutant survives moved to qa_complete/ (exit 0)"
  grep -q 'refusal=mutant-survived' "$SB_TMP/rec-a"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=mutant-survived: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"AC1-01.patch"*) : ;; *) cf "(a) the refusal does not name the surviving mutant: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-work.md" || cf "(a) the slice left dev_complete/ on a refused move"
  _mz_mutant "${p}-s1" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$p"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a slice whose mutant the test kills — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"MUTANT_CHECK: PASS"*) : ;; *) cf "(b) the move printed no MUTANT_CHECK: PASS line: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-work.md" || cf "(b) the slice did not reach qa_complete/"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a slice with no branch of its own — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"did not run — the slice has no branch of its own"*) : ;; *) cf "(c) no line says the mutants did not run for a slice with no branch: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  teardown
  make_sandbox
  p="$SB_PREFIX-798"
  _seed_parent "$p"
  _seed_subtask "$p" s1 dev_complete work "A slice with a branch in an unarmed project" "feature/${p}-s1" >/dev/null
  publish_sandbox
  git -C "$SB_WORK" checkout -b "feature/${p}-s1" "$SB_TRUNK" --quiet >/dev/null 2>&1
  printf 'other() { echo other; }\n' > "$SB_WORK/other.sh"
  git -C "$SB_WORK" add other.sh >/dev/null 2>&1; sbcommit -m "[Dev] ${p}-s1: change the code" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${p}-s1" --quiet >/dev/null 2>&1; git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) an unarmed project's slice with a branch — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"MUTANT_CHECK: did not run — MUTANT_CMD is not set"*) : ;; *) cf "(d) no line says the lever is off for the slice: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "$L"
  teardown
}

# _ms_slice <parent> <MUTANT_CMD text, or - for none> [nomutant] — a parent and its slice s1 (dev_complete/, its own branch feature/<id>, which changes src/other.sh), the lever declared
# by the command (none for -), one mutant the test kills (unless the third word says none), the trunk and the branch published.
_ms_slice() {
  local p="$1" cmd="$2" id="${1}-s1"
  _seed_parent "$p"
  _seed_subtask "$p" s1 dev_complete work "A slice with its own branch" "feature/$id" >/dev/null
  if [ "$cmd" = "-" ]; then
    publish_sandbox
  else
    _ms_config "$cmd"; publish_sandbox
    [ "${3:-}" = nomutant ] || { _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'; _mz_commit_trunk "$p"; }
  fi
  git -C "$SB_WORK" checkout -b "feature/$id" "$SB_TRUNK" --quiet >/dev/null 2>&1
  mkdir -p "$SB_WORK/src"; printf 'other() { echo other; }\n' > "$SB_WORK/src/other.sh"
  git -C "$SB_WORK" add src/other.sh >/dev/null 2>&1; sbcommit -m "[Dev] ${id}: change the code" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/$id" --quiet >/dev/null 2>&1; git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
}

# _ms_fake_mktemp <dir> — a mktemp in <dir> that fails for the mutant check's scratch directory and passes every other call to the real one.
_ms_fake_mktemp() {
  mkdir -p "$1"
  printf '#!/bin/sh\ncase "$*" in *finish-pr-mutants*) exit 1 ;; esac\nexec "%s" "$@"\n' "$(command -v mktemp)" > "$1/mktemp"
  chmod +x "$1/mktemp"
}

# =============================================================================
# CASE - A SLICE'S MUTANT RUNS ARE MADE BEFORE THE KANBAN LOCK, AND THE INPUTS THEY READ ARE RE-CHECKED UNDER IT.
# The runs last as long as the project's test command, times the mutants, and every other kanban operation gives up after KWT_LOCK_WAIT seconds of the lock, so a run made while subtask.sh
# holds it stalls the board for an hour. The slice's move takes the same two steps a landing does: the runs before the lock, from what this
# repository last fetched of the trunk, and under the lock the key of every input they read, refused (mutant-inputs-changed) when it moved.
#   (a) while the declared command runs, the kanban lock directory is NOT held, and the slice moves with the PASS line;
#   (b) a mutant file's trunk copy edited while the command runs: the move is refused mutant-inputs-changed, the move's route named, the slice left in dev_complete/;
#   (c) a lever that is off and a slice with no branch of its own: the move prints no MUTANT_CHECK line at all (the line is for an armed lever);
#   (d) the scratch directory cannot be made and the lever is off: the move is not refused for it; with the lever armed (the control) it is, mutant-check-could-not-run;
#   (e) the same on a landing: with the lever off a card that cannot get a scratch directory lands.
# =============================================================================
case_a_slices_mutant_runs_are_made_before_the_kanban_lock_and_the_inputs_are_rechecked_under_it() {
  cf_reset
  local L="subtask.sh move <slice> qa_complete runs the slice's mutants before taking the kanban lock and re-checks their inputs under it, prints no MUTANT_CHECK line for a slice with no branch where the lever is off, and is not refused for a scratch directory it needs only when the lever is armed"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local p out rc fake
  make_sandbox
  p="$SB_PREFIX-799"
  _ms_slice "$p" "touch \"$SB_TMP/ms-ran3\"; [ ! -d \"$SB_WORK/.kanban-wt.lock\" ] || touch \"$SB_TMP/ms-lock-held\"; sh tests/run.sh"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a slice whose mutant the test kills — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  [ -e "$SB_TMP/ms-ran3" ] || _fixture_die "${FUNCNAME[0]}: the declared command never ran, so the lock row has no subject"
  [ ! -e "$SB_TMP/ms-lock-held" ] || cf "(a) the kanban lock was held while the slice's mutant command ran"
  case "$out" in *"MUTANT_CHECK: PASS"*) : ;; *) cf "(a) no MUTANT_CHECK: PASS line: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  make_sandbox
  p="$SB_PREFIX-798"
  _ms_slice "$p" "sh tests/run.sh && sh \"$SB_TMP/bump.sh\""
  cat > "$SB_TMP/bump.sh" <<BUMP_EOF
#!/bin/sh
[ -e "$SB_TMP/bumped" ] && exit 0
touch "$SB_TMP/bumped"
rm -rf "$SB_TMP/bump"
git clone -q --no-local "$SB_ORIGIN" "$SB_TMP/bump" && cd "$SB_TMP/bump" && git config user.email t@t.invalid && git config user.name t \\
  && git checkout -q "$SB_TRUNK" && mkdir -p "dev/evidence/${p}-s1/mutants" && printf 'AC9: two words here\\n' >> "dev/evidence/${p}-s1/mutants/waivers.txt" && git add -A && git commit -qm bump && git push -q origin "$SB_TRUNK"
BUMP_EOF
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ -e "$SB_TMP/bumped" ] || _fixture_die "${FUNCNAME[0]}: the trunk edit never ran, so the key row has no subject"
  [ "$rc" -ne 0 ] || cf "(b) a slice whose mutant inputs changed while the runs went moved to qa_complete/ (exit 0)"
  grep -q 'refusal=mutant-inputs-changed' "$SB_TMP/rec-b"/*.tsv 2>/dev/null || cf "(b) no progress record carries refusal=mutant-inputs-changed: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"subtask.sh move ${p}-s1 qa_complete"*) : ;; *) cf "(b) the refusal does not name the slice's move to run again: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-work.md" || cf "(b) the slice left dev_complete/ on a refused move"
  teardown
  make_sandbox
  p="$SB_PREFIX-797"
  _seed_parent "$p"
  _seed_subtask "$p" s2 dev_complete bare "A slice with no branch, in a project with no mutant lever" >/dev/null
  publish_sandbox
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a slice with no branch, lever off — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"MUTANT_CHECK"*) cf "(c) a slice with no branch of its own in a project whose lever is off printed a MUTANT_CHECK line: $(printf '%s' "$out" | grep 'MUTANT_CHECK' | head -n 2 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  make_sandbox
  p="$SB_PREFIX-796"; fake="$SB_TMP/fakebin"; _ms_fake_mktemp "$fake"
  _ms_slice "$p" -
  out="$( cd "$SB_WORK" && env PATH="$fake:$PATH" KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a lever that is off and no scratch directory — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  teardown
  make_sandbox
  p="$SB_PREFIX-795"; fake="$SB_TMP/fakebin"; _ms_fake_mktemp "$fake"
  _ms_slice "$p" "sh tests/run.sh"
  out="$( cd "$SB_WORK" && env PATH="$fake:$PATH" KIT_PROGRESS_DIR="$SB_TMP/rec-d2" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d control) an armed lever and no scratch directory — the move exited 0"
  grep -q 'refusal=mutant-check-could-not-run' "$SB_TMP/rec-d2"/*.tsv 2>/dev/null || cf "(d control) no progress record carries refusal=mutant-check-could-not-run: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)"
  teardown
  make_sandbox
  p="$SB_PREFIX-794"; fake="$SB_TMP/fakebin"; _ms_fake_mktemp "$fake"
  _mz_world "$p" -
  _mz_branch "$p"
  MZ_ENV="PATH=$fake:$PATH" _mz_land "$p" e
  [ "$MZ_RC" -eq 0 ] || cf "(e) a landing with the lever off and no scratch directory — finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - A SLICE'S MOVE TO qa_complete THAT A REFUSAL PRINTS IS SIGNED BY QA WHEN IT IS TYPED AS PRINTED.
# QA makes that move, and subtask.sh signs as Orchestrator where no --role is given. Each row brings about one refusal, types the move it prints, and reads the commit on the trunk:
#   (unchecked) the same-agent check could not run (lib/agent-record.sh);
#   (scratch) the mutant check got no scratch directory (lib/mutants.sh);
#   (inputs) the mutants changed while they ran (subtask.sh).
# =============================================================================
_ms_typed_as_printed() {   # <row> <slice id> <refusal id> <output> — types the slice's move the output prints, and reads who signed it
  local cmd subject
  [ -n "$(grep -F "refusal=$3" "$SB_TMP/rec-$1"/*.tsv 2>/dev/null)" ] || _fixture_die "${FUNCNAME[0]}: ($1) the move was not refused $3: $(printf '%s' "$4" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  cmd="$(printf '%s\n' "$4" | grep '^Next:' | grep -oE "\./scripts/subtask\.sh move $2 qa_complete( --role [A-Za-z<>]+)?( --unchecked \"<reason>\")?( --role [A-Za-z<>]+)?" | sed -n 1p)"
  [ -n "$cmd" ] || { cf "($1) the Next prints no move of the slice: $(printf '%s\n' "$4" | grep '^Next:' | cut -c1-300)"; return 0; }
  ( cd "$SB_WORK" && eval "${cmd//<reason>/read by another person}" ) > "$SB_TMP/typed" 2>&1 || { cf "($1) the printed move fails: $cmd: $(tail -n 4 "$SB_TMP/typed" | tr '\n' '|' | cut -c1-300)"; return 0; }
  subject="$(git -C "$SB_ORIGIN" log "$SB_TRUNK" --format=%s -n 20 | grep -F "$2 → qa_complete" | sed -n 1p)"
  case "$subject" in "[QA] "*) : ;; *) cf "($1) the printed move [$cmd] is signed [$subject], want [QA]" ;; esac
}
case_a_slices_move_that_a_refusal_prints_is_signed_by_qa_when_typed_as_printed() {
  cf_reset
  local L="the slice's move to qa_complete that a refusal prints is signed [QA] when it is typed as printed: where the same-agent check could not run, where the mutant check got no scratch directory, and where the mutants changed while they ran"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local p out
  make_sandbox; p="$SB_PREFIX-761"
  _ms_slice "$p" -
  out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=0 KIT_PROGRESS_DIR="$SB_TMP/rec-unchecked" ./scripts/subtask.sh move "$p-s1" qa_complete --role QA 2>&1 )"
  _ms_typed_as_printed unchecked "$p-s1" agent-check-unrunnable "$out"
  teardown
  make_sandbox; p="$SB_PREFIX-762"
  _ms_slice "$p" "sh tests/run.sh"; _ms_fake_mktemp "$SB_TMP/fakebin"
  out="$( cd "$SB_WORK" && env PATH="$SB_TMP/fakebin:$PATH" KIT_PROGRESS_DIR="$SB_TMP/rec-scratch" ./scripts/subtask.sh move "$p-s1" qa_complete --role QA 2>&1 )"
  _ms_typed_as_printed scratch "$p-s1" mutant-check-could-not-run "$out"
  teardown
  make_sandbox; p="$SB_PREFIX-763"
  _ms_slice "$p" "sh tests/run.sh && sh \"$SB_TMP/bump.sh\""
  # Another clone rewords the mutant's own header while the command runs: the file still reads, and its key is another.
  cat > "$SB_TMP/bump.sh" <<BUMP_EOF
#!/bin/sh
[ -e "$SB_TMP/bumped" ] && exit 0
touch "$SB_TMP/bumped"
git clone -q --no-local "$SB_ORIGIN" "$SB_TMP/bump" && cd "$SB_TMP/bump" && git config user.email t@t.invalid && git config user.name t \\
  && f="dev/evidence/${p}-s1/mutants/AC1-01.patch" && sed 's/^Boundary: .*/Boundary: ten itself is accepted/' "\$f" > "$SB_TMP/reworded" && cat "$SB_TMP/reworded" > "\$f" \\
  && git commit -qam bump && git push -q origin "$SB_TRUNK"
BUMP_EOF
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-inputs" ./scripts/subtask.sh move "$p-s1" qa_complete --role QA 2>&1 )"
  _ms_typed_as_printed inputs "$p-s1" mutant-inputs-changed "$out"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - THE RELEASE NOTES' LINE FOR A SLICE'S MUTANT COVERAGE NAMES THE SLICES THE MOVE WOULD REFUSE.
# At a slice's move with its own branch the gate runs in full, which refuses a PASS row that has no mutant and no waiver (mutant-unusable). A project that upgrades with MUTANT_CMD armed and
# such a slice in flight is refused at the move for the first time, so the notes carry a Verify line that finds them (KIT-RELEASE-NOTES.md, Action required).
#   (a) the premise: an armed project, a slice with its own branch and a PASS row with no mutant and no waiver: the move is refused mutant-unusable;
#   (b) the line, run in the project's root, exits 1 and names that slice;
#   (c) with a waiver for the AC the line exits 0; with a mutant file for it, 0; with the lever off, 0 (the same slice, asked last, where (e) has just read it as 1);
#   (d) a PASS row in another table of the card is no AC: with AC1 waived the line exits 0, without it 1 naming AC1 alone;  (e) a slice whose branch only the remote holds is read, the remote named upstream.
# =============================================================================
case_the_notes_line_for_slice_mutant_coverage_names_a_slice_the_move_would_refuse() {
  cf_reset
  local L="the release notes' Verify line for slice mutant coverage exits 1 naming a slice whose PASS row has no mutant and no waiver in an armed project, and 0 once a waiver or a mutant covers it or the lever is off"
  local line p id out rc card
  [ -n "$(notes_files)" ] || { skp "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  line="$(notes_verify_line '- **If you declare `MUTANT_CMD`, give each in-flight slice')" || line=""
  case "$line" in *mutants*waivers.txt*) : ;; *) cf "neither the notes nor the history carries a Verify line that reads a slice's mutants and waivers.txt"; finish "$L"; return ;; esac
  make_sandbox
  p="$SB_PREFIX-793"; id="${p}-s1"
  _ms_slice "$p" "sh tests/run.sh" nomutant
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "$id" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] && grep -q 'refusal=mutant-unusable' "$SB_TMP/rec-a"/*.tsv 2>/dev/null || cf "(a) the premise is gone: a slice with its own branch and a PASS row with no mutant and no waiver was not refused mutant-unusable (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-300)"
  rc=0; out="$( cd "$SB_WORK" && bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) the line exited 0 for an armed project whose slice has a PASS row with no mutant and no waiver"
  case "$out" in *"$id"*) : ;; *) cf "(b) the line does not name the slice $id: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  mkdir -p "$SB_WORK/dev/evidence/$id/mutants"; printf 'AC1: the slice has no code to mutate\n' > "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  rc=0; out="$( cd "$SB_WORK" && bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) with a waiver for the AC the line exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rm -f "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  rc=0; out="$( cd "$SB_WORK" && bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) with a mutant file for the AC the line exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rm -f "$SB_WORK/dev/evidence/$id/mutants/AC1-01.patch"
  # (d) the gate reads the QA Verdict table alone: a PASS in another table of the card is no AC, before that table or after it
  card="$(ls "$SB_WORK/progress/subtasks/$p/dev_complete/$id-"*.md)"; cp "$card" "$SB_TMP/slice.asis"
  printf 'AC1: the slice has no code to mutate\n' > "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  awk '/^## QA Verdict/ { print "## Checks run\n\n| check | result | note |\n|---|---|---|\n| lint | PASS | ok |\n" } { print } END { print "\n## After\n\n| types | PASS | ok |" }' "$SB_TMP/slice.asis" > "$card"
  rc=0; out="$( cd "$SB_WORK" && bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a PASS in a table that is not the QA Verdict's was read as an AC (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rm -f "$SB_WORK/dev/evidence/$id/mutants/waivers.txt"
  rc=0; out="$( cd "$SB_WORK" && bash -c "$line" 2>&1 )" || rc=$?
  case "$rc:$out" in 1:*"$id:AC1") ;; *) cf "(d) beside such tables the uncovered AC1 is not the one named (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  cp "$SB_TMP/slice.asis" "$card"
  # (e) the slice's branch on the project's remote only, whatever the remote is called
  git -C "$SB_WORK" branch -q -D "feature/$id"; git -C "$SB_WORK" remote rename origin upstream >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && KWT_REMOTE=upstream bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(e) a slice whose branch is on the remote upstream only was skipped (exit $rc)"
  sed -i.bak "/^MUTANT_CMD=/d" "$SB_WORK/scripts/config.sh" && rm -f "$SB_WORK/scripts/config.sh.bak"
  rc=0; out="$( cd "$SB_WORK" && KWT_REMOTE=upstream bash -c "$line" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) with the lever off the line exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - THE FORMAT'S HOME SAYS A SLICE'S MOVE RUNS THE MUTANTS WHEN THE SLICE HAS A BRANCH OF ITS OWN.
# dev/evidence/README.md is the one home of the mutant format, and it listed a slice's move among the readers that run nothing. A slice with its own branch now runs the declared command
# there (the same runs a landing makes, before the lock); the readers that still run nothing are the mover, the hook and the upgrade probe.
# =============================================================================
case_the_mutant_formats_home_says_what_a_slices_move_runs() {
  cf_reset
  local L="dev/evidence/README.md no longer lists a slice's move among the readers that run MUTANT_CMD never, and says a slice with its own branch runs the mutants at its move"
  local f="$REAL_REPO_ROOT/dev/evidence/README.md" lived
  lived="$(_tree_has_lived)"
  if [ -n "$lived" ]; then skp_lived "$L" "dev/evidence/README.md is this project's own once $lived"; return; fi
  [ -f "$f" ] || { skp "$L" "dev/evidence/README.md is absent from this tree"; return; }
  [ -z "$(grep -i "none of them runs" "$f" | grep -i "slice")" ] || cf "dev/evidence/README.md still lists a slice's move among the readers where none of them runs MUTANT_CMD"
  [ -n "$(grep -i "slice" "$f" | grep -i "own branch" | grep -i "mutant")" ] || cf "dev/evidence/README.md does not say a slice with its own branch runs the mutants at its move"
  finish "$L"
}

# =============================================================================
# CASE - THE PROCESS-TREE WALK FALLS BACK WHEN `ps` HAS NO `-axo pid=,ppid=` (busybox), AND READS A REAL TREE WHERE IT HAS.
# _mut_tree reads the process table by parent pid so a kill reaches a hung command's children and grandchildren. A `ps` without `-ax` and the `pid=` form (busybox's takes
# `-o pid,ppid` and no `-e`) printed nothing, and the walk found only the recorded pid: the reap degraded to a shell-only kill and a grandchild lived on. /proc does not exist on
# macOS, so the fallback is a second and a third spelling of the same table, not a directory read.
#   (a) a fake ps that refuses -axo and answers `-eo pid,ppid` (with its header) gives the whole tree under the pid, and nothing outside it;
#   (b) a fake ps that refuses -axo and -eo and answers `-o pid,ppid` (busybox's own) gives the same;
#   (c) a fake ps that refuses everything gives the recorded pid alone (the degraded answer is the one the caller already had);
#   (d) CONTROL: this host's ps, a real tree: bash starts a sleeper, and the walk names it.
# =============================================================================
case_the_process_tree_walk_falls_back_when_ps_has_no_axo_spelling() {
  cf_reset
  local L="_mut_tree reads the whole tree under a pid from a ps that refuses -axo (through -eo pid,ppid, then -o pid,ppid), degrades to the recorded pid alone when no spelling answers, and still reads a real tree here"
  local lib="$REAL_SCRIPTS/lib/mutants.sh" d got want pid tmp n
  [ -f "$lib" ] || { skp "$L" "scripts/lib/mutants.sh is absent from this tree"; return; }
  tmp="$(mktemp -d)"; _scratch_register "$tmp"; d="$tmp/fakeps"; mkdir -p "$d/a" "$d/b" "$d/c"
  # the table: 100 is the root; 101 and 102 sit under it; 200 is outside it
  cat > "$d/a/ps" <<'FAKEPS'
#!/bin/sh
case "$*" in
  *-axo*) echo "ps: unrecognized option: a" >&2; exit 1 ;;
  "-eo pid,ppid") printf '  PID  PPID\n  100     1\n  101   100\n  102   101\n  200     1\n' ;;
  *) exit 1 ;;
esac
FAKEPS
  cat > "$d/b/ps" <<'FAKEPS'
#!/bin/sh
case "$*" in
  *-axo*|*-eo*) echo "ps: unrecognized option" >&2; exit 1 ;;
  "-o pid,ppid") printf 'PID   PPID\n    1      0\n  100      1\n  101    100\n  102    101\n  200      1\n' ;;
  *) exit 1 ;;
esac
FAKEPS
  printf '#!/bin/sh\nexit 1\n' > "$d/c/ps"
  chmod +x "$d/a/ps" "$d/b/ps" "$d/c/ps"
  want="$(printf '100\n101\n102\n')"
  got="$(PATH="$d/a:$PATH" bash -c '. "$1"; _mut_tree 100' _ "$lib" 2>/dev/null | sort)"
  [ "$got" = "$want" ] || cf "(a) a ps that answers only -eo pid,ppid: the walk read [$(printf '%s' "$got" | tr '\n' ' ')], want [100 101 102]"
  got="$(PATH="$d/b:$PATH" bash -c '. "$1"; _mut_tree 100' _ "$lib" 2>/dev/null | sort)"
  [ "$got" = "$want" ] || cf "(b) a ps that answers only -o pid,ppid: the walk read [$(printf '%s' "$got" | tr '\n' ' ')], want [100 101 102]"
  got="$(PATH="$d/c:$PATH" bash -c '. "$1"; _mut_tree 100' _ "$lib" 2>/dev/null | sort)"
  [ "$got" = "100" ] || cf "(c) a ps that answers nothing: the walk read [$(printf '%s' "$got" | tr '\n' ' ')], want the recorded pid alone"
  bash -c 'sleep 311 & echo $! > "$1"; wait' _ "$tmp/sleeper.pid" > /dev/null 2>&1 &
  pid=$!
  n=0; while [ "$n" -lt 25 ] && [ ! -s "$tmp/sleeper.pid" ]; do sleep 0.2; n=$((n + 1)); done
  got="$(bash -c '. "$1"; _mut_tree "$2"' _ "$lib" "$pid" 2>/dev/null)"
  case "$got" in *"$(cat "$tmp/sleeper.pid" 2>/dev/null)"*) : ;; *) cf "(d) this host's ps: the walk under $pid did not name the sleeper $(cat "$tmp/sleeper.pid" 2>/dev/null): [$(printf '%s' "$got" | tr '\n' ' ')]" ;; esac
  kill "$(cat "$tmp/sleeper.pid" 2>/dev/null)" "$pid" 2>/dev/null || true
  finish "$L"
}

# =============================================================================
# CASE - THE PRE-COMMIT HOOK JUDGES A STAGED MUTANT FILE'S FORMAT, AND A COMMIT THAT STAGES NONE LOADS NOTHING FOR IT.
# A mutant file committed by hand (not through register-commit.sh, whose commits the hook leaves to the tool) is read at commit time for the checks that need only the file:
# the header, Expect: not ?, the patch's paths and size. The hook fires on every commit in an adopter's repository, so the check costs a commit that stages no mutant file
# nothing: it is reached by a path test on the staged names the hook already holds, and the library that holds the check is read only after that test is true.
#   (a) a commit that stages an unrelated file commits, and a poisoned scripts/lib/mutants.sh (it leaves a marker when read) is never read;
#   (b) a staged mutant file that says `Expect: ?` is refused: pre-commit-mutant-unusable, the file and the reason named, a Next, HEAD unmoved;
#   (c) a well-formed staged mutant file commits.
# =============================================================================
case_pre_commit_judges_a_staged_mutant_file_and_a_commit_without_one_loads_nothing_for_it() {
  cf_reset
  local L="the pre-commit hook refuses a staged mutant file whose header says Expect: ? (pre-commit-mutant-unusable, the file and reason named, a Next), commits a well-formed one, and reads no mutant library for a commit that stages none"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/pre-commit" id="$SB_PREFIX-789" out rc head0 d lib
  [ -x "$hook" ] || { skp "$L" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }
  _mz_world "$id" "sh tests/run.sh"
  lib="$SB_WORK/scripts/lib/mutants.sh"
  [ -f "$lib" ] || { skp "$L" "scripts/lib/mutants.sh is absent from this tree"; teardown; return; }
  cp "$lib" "$SB_TMP/mutants.sh.real"
  printf 'touch "%s"\n' "$SB_TMP/mutants-was-read" > "$lib"
  echo "an unrelated change" > "$SB_WORK/unrelated.txt"; git -C "$SB_WORK" add unrelated.txt
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[PM] unrelated: a commit that stages no mutant file" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a commit staging no mutant file was refused: $(printf '%s' "$out" | tail -n 5 | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$SB_TMP/mutants-was-read" ] || cf "(a) the hook read scripts/lib/mutants.sh for a commit that staged no mutant file"
  cp "$SB_TMP/mutants.sh.real" "$lib"; git -C "$SB_WORK" checkout -q -- scripts/lib/mutants.sh >/dev/null 2>&1
  _mz_mutant "$id" AC1 01 '?' 's/-le 10/-lt 10/'
  d="dev/evidence/$id/mutants"
  head0="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" add "$d/AC1-01.patch"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id: the mutants" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a staged mutant file saying Expect: ? committed"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] || cf "(b) HEAD moved despite the refusal"
  case "$out" in *"AC1-01.patch"*"Expect: ?"*) : ;; *) cf "(b) the refusal does not name the file and its reason: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"Next:"*) : ;; *) cf "(b) the refusal carries no Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  git -C "$SB_WORK" add "$d/AC1-01.patch"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id: the mutants" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a well-formed staged mutant file was refused: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# A dry run says whether the mutants would run, and runs none
case_finish_pr_dry_run_says_whether_mutants_would_run() {
  cf_reset
  make_sandbox
  local ida="$SB_PREFIX-785" out
  _mz_world "$ida" "sh tests/run.sh && touch \"$SB_TMP/mz-ran\""
  _mz_mutant "$ida" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$ida"; _mz_branch "$ida"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" --dry-run 2>&1 )"
  case "$out" in *"MUTANT_CHECK (dry run): armed"*) : ;; *) cf "a dry run of an armed landing does not say the mutants would run: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  [ ! -e "$SB_TMP/mz-ran" ] || cf "a dry run ran MUTANT_CMD"
  finish "finish-pr.sh --dry-run says the mutant runs would happen, before the lock, and runs none"
  teardown
}

# =============================================================================
# CASE — THE MOVER READS A MUTANT FILE'S STRUCTURE AND LEAVES THE COVERAGE TO THE LANDING.
# The static check at the mover is the structure half only: the header, the AC binding, the patch's paths and size, the caps. That a PASS row has a mutant or a waiver is the landing's
# and needs QA's whole table; read at the mover too it would refuse a card whose mutants QA is still adding. A card with two PASS rows and a mutant file for one moves to qa_complete/.
# =============================================================================
case_the_mover_reads_the_structure_of_a_mutant_file_and_leaves_the_coverage_to_the_landing() {
  cf_reset
  local L="move-issue.sh to qa_complete/ reads a mutant file's structure and does not refuse a PASS row that has no mutant yet (that is the landing's)"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-791" out rc f
  _mz_world "$id" "sh tests/run.sh"
  f="$SB_WORK/progress/dev_complete/$id-mut.md"
  LC_ALL=C awk '{ print } /^- \[ \] AC1 — / { print "- [ ] AC2 — a second behaviour." } /^\| AC1 \| PASS \| / { print "| AC2 | PASS | test | ARCHIVE.md:1 \"condensed index of completed issues\" |" }' "$f" > "$f.new" && mv "$f.new" "$f"
  grep -q '^| AC2 | PASS' "$f" || _fixture_die "${FUNCNAME[0]}: the card holds no AC2 row, so the case has no uncovered PASS row to read"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  _mz_commit_trunk "$id"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$id" qa_complete --role QA --note "Review" 2>&1 )"; rc=$?
  { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$id-mut.md"; } || cf "(a) a card with a PASS row that has no mutant and no waiver did not move to qa_complete/ (exit $rc); the mover reads the structure only: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"MUTANT_CHECK (static): 1 mutant file(s) read"*) : ;; *) cf "(a) the mover does not say it read the one mutant file: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"a PASS row with no mutant"*) cf "(a) the mover printed the coverage finding: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE HOOK READS AN EDITED MUTANT FILE AND A NON-ASCII NAME, AND NOT THE KANBAN WORKTREE'S COMMITS.
#   (a) a mutant file already committed, edited back to `Expect: ?`: refused (a hook that read added files only would let the edit through);
#   (b) a well-formed file whose name has a non-ASCII character commits (git quotes such a name unless the read is NUL-separated, and a quoted name is "could not be read");
#   (c) the refusal names the route for a merge of the trunk, MSG_OK=1, since a file the trunk already holds is not one to fix;
#   (d) a commit in the standing kanban worktree (detached HEAD, where every board script commits after its own check) is not judged, with no MSG_OK in the environment.
# =============================================================================
case_the_hook_reads_an_edited_mutant_file_and_a_non_ascii_name_and_not_the_kanban_worktree() {
  cf_reset
  local L="the pre-commit hook refuses a committed mutant file edited back to Expect: ?, commits a well-formed file with a non-ASCII name, names MSG_OK=1 for a merge of the trunk, and leaves the kanban worktree's own commits alone"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/pre-commit" id="$SB_PREFIX-792" out rc d head0 nn kb
  [ -x "$hook" ] || { skp "$L" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }
  _mz_world "$id" "sh tests/run.sh"
  d="dev/evidence/$id/mutants"
  _mz_mutant "$id" AC1 01 'RED: ten should be ok' 's/-le 10/-lt 10/'
  git -C "$SB_WORK" add "$d/AC1-01.patch"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id: the mutants" 2>&1 )" || _fixture_die "${FUNCNAME[0]}: a well-formed first commit was refused: $(printf '%s' "$out" | tail -n 4 | tr '\n' '|' | cut -c1-300)"
  _mz_mutant "$id" AC1 01 '?' 's/-le 10/-lt 10/'
  git -C "$SB_WORK" add "$d/AC1-01.patch"
  head0="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id: edit the mutant" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a committed mutant file edited back to Expect: ? committed"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] || cf "(a) HEAD moved despite the refusal"
  case "$out" in *"MSG_OK=1"*) : ;; *) cf "(c) the refusal does not name MSG_OK=1 for a merge of the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  git -C "$SB_WORK" reset -q HEAD -- "$d/AC1-01.patch" >/dev/null 2>&1; git -C "$SB_WORK" checkout -q -- "$d/AC1-01.patch" >/dev/null 2>&1
  nn="$(printf '\303\251')2"
  _mz_mutant "$id" AC1 "$nn" 'RED: ten should be ok' 's/-le 10/-lt 10/'
  git -C "$SB_WORK" add "$d/AC1-$nn.patch" || _fixture_die "${FUNCNAME[0]}: could not stage the non-ASCII mutant file"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id: a mutant with a non-ASCII name" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a well-formed mutant file with a non-ASCII name was refused: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  # (d) the kanban worktree, bootstrapped by a board op, then one malformed file committed there with no MSG_OK.
  seed_issue todo "$SB_PREFIX-793" boot chore "A card that bootstraps the kanban worktree"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[PM] $SB_PREFIX-793: seed" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not publish the bootstrap card"
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-793" in_progress --role "$SB_ROLE" --note "bootstrap" >/dev/null 2>&1 ) || _fixture_die "${FUNCNAME[0]}: a board op would not bootstrap .kanban-wt"
  kb="$SB_WORK/.kanban-wt"
  [ -d "$kb" ] || _fixture_die "${FUNCNAME[0]}: .kanban-wt was not created"
  _mz_mutant "$id" AC1 07 '?' 's/-le 10/-lt 10/'
  mkdir -p "$kb/$d" && mv "$SB_WORK/$d/AC1-07.patch" "$kb/$d/AC1-07.patch"
  git -C "$kb" add "$d/AC1-07.patch" >/dev/null 2>&1
  out="$( cd "$kb" && env -u MSG_OK git commit -q -m "[QA] $id: a malformed file committed by a board script" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a commit in the kanban worktree was judged by the mutant check: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}
