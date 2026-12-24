# KIT-CLASS: MIXED — self-test harness, early-exit reader cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/early-exit.sh — sourced by scripts/test/run.sh, never run on its own.
# One class: a program that stops reading before its input ends, fed through a pipe by one that is still
# writing. The writer's next write finds the pipe closed (EPIPE, or SIGPIPE), and under `set -o pipefail` the
# whole pipeline reports it, so a read that found its answer fails the caller. Which write loses the race
# depends on timing, so the failure shows only on a loaded machine; the cases here make the input larger than
# one write, which makes it certain.
# =============================================================================

# =============================================================================
# CASE — AN AC BULLET'S READER FINDS ITS ANSWER WITHOUT FAILING THE CALLER WHEN THE BODY RUNS ON AFTER IT.
# `move-issue.sh` to dev_complete read a card's AC bullet through an awk program that stopped at the next
# bullet while `printf` was still writing the card; kit-init's self-check makes that move, so day one failed
# on a loaded machine with `printf: write error: Broken pipe` and no refusal.
# Rows: a body with the AC bullet, a second bullet and then many lines gives the bullet's line number and its
# text and status 0, under pipefail, with SIGPIPE at its default and again with it ignored (an agent shell
# ignores it); the same body, small, gives the same answers (control).
# =============================================================================
case_an_ac_bullet_reader_does_not_fail_when_the_body_runs_on_after_the_bullet() {
  cf_reset
  local L="the AC bullet readers (_qav_ac_bullet_linenos and _qav_ac_bullet_block) answer with status 0 under pipefail when the card body is far larger than one pipe write and runs on after the bullet, with SIGPIPE default and ignored"
  local lib="$REAL_SCRIPTS/lib/qa-gate.sh"
  [ -f "$lib" ] || { skp "$L" "scripts/lib/qa-gate.sh is absent from this tree"; return; }
  local mode rc out want_l want_t
  want_l="1"; want_t="first bullet"
  for mode in default ignored; do
    rc=0
    out="$(bash -c '
      [ "$2" = ignored ] && trap "" PIPE
      set -o pipefail
      . "$1" 2>/dev/null
      body="$(printf -- "- [ ] AC1 — first bullet\n- [ ] AC2 — second bullet\n"; i=0; while [ $i -lt 6000 ]; do echo "filler line number $i with some padding text to make it long"; i=$((i+1)); done)"
      l="$(_qav_ac_bullet_linenos "$body" AC1)" || exit 21
      t="$(_qav_ac_bullet_block "$body" AC1)" || exit 22
      printf "%s|%s" "$l" "$t"
    ' _ "$lib" "$mode" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "($mode) the reader failed with status $rc on a large body (21 = _qav_ac_bullet_linenos, 22 = _qav_ac_bullet_block): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$out" = "$want_l|$want_t" ] || [ "$rc" -ne 0 ] || cf "($mode) the reader's answer on a large body was '$(printf '%s' "$out" | cut -c1-100)', want '$want_l|$want_t'"
  done
  # (control) the same bullets with nothing after them: the same answers, so the rows above are about size.
  rc=0
  out="$(bash -c 'set -o pipefail; . "$1" 2>/dev/null; body="$(printf -- "- [ ] AC1 — first bullet\n- [ ] AC2 — second bullet\n")"; printf "%s|%s" "$(_qav_ac_bullet_linenos "$body" AC1)" "$(_qav_ac_bullet_block "$body" AC1)"' _ "$lib" 2>&1)" || rc=$?
  { [ "$rc" -eq 0 ] && [ "$out" = "$want_l|$want_t" ]; } || cf "(control) a small body did not give '$want_l|$want_t' with status 0 (status $rc, got '$(printf '%s' "$out" | cut -c1-100)')"
  finish "$L"
}

# =============================================================================
# CASE — A REPORT WHOSE READER HAS GONE PRINTS NO WRITE ERROR AND KEEPS ITS STATUS.
# `read-verdict.sh <id> 2>&1 | head -3` in a shell that ignores SIGPIPE (an agent's) printed `echo: write error: Broken pipe` for every
# line after the third, into what the caller reads. Operands: the reports that write line by line, read-verdict.sh, check-board.sh --full
# and pack.sh list.
# Rows, for each: (gone) the reader closes before the first line, SIGPIPE ignored and at its default: nothing more on stderr, and the
# status is the one of a run into a file; (whole) a reader that stays gets every line that run wrote.
# =============================================================================
case_a_report_whose_reader_has_gone_prints_no_write_error() {
  cf_reset
  make_sandbox
  local L="read-verdict.sh, check-board.sh --full and pack.sh list, with a reader that has gone, print no write error and end with the status they end with otherwise, SIGPIPE ignored or at its default; a reader that stays gets every line"
  local id="$SB_PREFIX-741" s mode want rc n=0 gone
  seed_issue todo "$id" early-reader chore "A card a report reads"
  if [ -d "$REAL_REPO_ROOT/packs" ]; then cp -R "$REAL_REPO_ROOT/packs" "$SB_WORK/packs"; fi
  publish_sandbox
  # shellcheck disable=SC2086  # the words of $s are the command's
  _er_run() { ( cd "$SB_WORK" && exec env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/records" LC_ALL=C ./scripts/$s </dev/null ); }
  # two runs a second apart differ in check-board.sh's clock and in its minutes since a fetch; only those figures are blanked
  _er_no_clock() { sed -e 's/ @ [0-9-]*T[0-9:]*$/ @ <time>/' -e 's/[0-9][0-9]* minute(s) ago/<n> minute(s) ago/'; }
  for s in "read-verdict.sh $id" "check-board.sh --full" "pack.sh list"; do
    if [ ! -f "$SB_WORK/scripts/${s%% *}" ]; then cf "scripts/${s%% *} is absent from the tree under test"; continue; fi
    want=0; _er_run > "$SB_TMP/er.file" 2> "$SB_TMP/er.file-err" || want=$?
    [ "$(grep -c . "$SB_TMP/er.file")" -ge 1 ] || cf "($s, control) wrote nothing into a file, so a reader that leaves loses nothing"
    n=$((n + 1))
    for mode in ignored default; do
      gone="$SB_TMP/er.gone-$n-$mode"   # there once the reader has closed its end: the writer starts after that
      ( set +e; [ "$mode" = default ] || trap '' PIPE
        { while [ ! -e "$gone" ]; do sleep 0.05; done; _er_run 2> "$SB_TMP/er.err"; echo $? > "$SB_TMP/er.rc"; } | { exec 0</dev/null; : > "$gone"; } )
      rc="$(cat "$SB_TMP/er.rc")"
      cmp -s "$SB_TMP/er.file-err" "$SB_TMP/er.err" || cf "($s, gone, $mode) stderr after the reader had gone: $(tr '\n' '|' < "$SB_TMP/er.err" | cut -c1-200)"
      [ "$rc" = "$want" ] || cf "($s, gone, $mode) exit $rc, and $want into a file"
    done
    _er_run 2> "$SB_TMP/er.err" | _er_no_clock > "$SB_TMP/er.pipe"
    _er_no_clock < "$SB_TMP/er.file" > "$SB_TMP/er.want"
    cmp -s "$SB_TMP/er.want" "$SB_TMP/er.pipe" || cf "($s, whole) a reader that stays did not get what a file gets: $(diff "$SB_TMP/er.want" "$SB_TMP/er.pipe" | head -3 | tr '\n' '|' | cut -c1-200)"
  done
  unset -f _er_run _er_no_clock
  [ "$n" -eq 3 ] || cf "(control) $n of 3 reports were run"
  finish "$L"
  teardown
}
