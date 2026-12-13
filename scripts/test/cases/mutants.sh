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

# _mz_commit_trunk <id> — the patches (and a waiver file already written) on the trunk, pushed.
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
  MZ_ENV="LC_ALL=C TMPDIR=$bs" _mz_land "$id" a
  _mz_refused mutant-wrong-red a "red line"
  case "$MZ_OUT" in *"the first new line naming a failure word was: RED: $uni"*) : ;; *) cf "(a) the refusal does not show the 100-character line whole (a cut inside a character): $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$MZ_OUT" in *"was: 0 failed"*) cf "(b) a TMPDIR holding a backslash made the baseline unreadable: the refusal names a line both runs print: $(printf '%s' "$MZ_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  [ "$(/usr/bin/grep -c 'panic' "$REAL_SCRIPTS/lib/mutants.sh")" -eq 1 ] || cf "(c) the failure-word list (panic is in it) is written $(/usr/bin/grep -c 'panic' "$REAL_SCRIPTS/lib/mutants.sh") times in lib/mutants.sh, not once"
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
git clone -q "$SB_ORIGIN" "$SB_TMP/bump" && cd "$SB_TMP/bump" && git config user.email t@t.invalid && git config user.name t \\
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
