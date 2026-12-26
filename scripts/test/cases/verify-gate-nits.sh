# KIT-CLASS: MIXED — self-test harness, verify.sh gate-classification cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/verify-gate-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# What verify.sh says of a gate that could not run, decided from the FILE the command names and not from the shell's exit status alone.
# =============================================================================

# =============================================================================
# CASE — A GATE WHOSE SCRIPT IS MISSING IS SAID TO BE, WHATEVER STATUS ITS SHELL EXITS WITH.
# verify.sh named a missing script only for status 126 or 127, the statuses a bash shell gives. dash (sh on Debian and Ubuntu) exits 2 for a script it cannot
# open, so `sh tests/test_hello.sh` before the file exists read as an ordinary FAIL, with no word that nothing ran. The decision is the file's: when a gate exits
# non-zero and the first operand of its command is a script file (a known script extension) that does not exist, the gate COULD NOT RUN and the file is named;
# 126 and 127 stay as they were (any path-like operand). A shim `sh` that exits 2 stands for dash, so a host whose sh exits 127 holds the same rows.
#   (a) `sh tests/test_hello.sh` with no such file, the shell exiting 2: UNRUNNABLE, the file named, no FAIL line for the gate;
#   (b) CONTROL: the same command with the file PRESENT and the shell exiting 2 is an ordinary FAIL (rc=2), not unrunnable;
#   (c) CONTROL: a missing operand that is not a script file (`sh tests/hello`) with status 2 stays a FAIL: the rule reads the file's kind, not just its absence.
# =============================================================================
case_verify_decides_a_missing_script_from_the_file_not_the_exit_status() {
  cf_reset
  local L="verify.sh names a gate's missing script file and calls the gate unrunnable when the shell exits 2, calls the same command a FAIL when the file is there, and leaves a missing non-script operand a FAIL"
  make_sandbox
  local v="$SB_WORK/scripts/verify.sh" bin="$SB_TMP/vg-bin" out
  [ -f "$v" ] || { skp "$L" "verify.sh absent"; teardown; return; }
  rm -rf "$bin"; mkdir -p "$bin"
  printf '#!/bin/sh\nexit 2\n' > "$bin/sh"; chmod +x "$bin/sh"
  _neu_array "$v" GATES
  _declare_gate 'tests|core|sh tests/test_hello.sh'
  publish_sandbox
  out="$( cd "$SB_WORK" && PATH="$bin:$PATH" "$v" 2>&1 )" || true
  _has_text "$out" "'tests/test_hello.sh', which the command names, does not exist" || cf "(a) the missing script is not named: $(printf '%s\n' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" "UNRUNNABLE  tests" || cf "(a) the gate is not reported UNRUNNABLE: $(printf '%s\n' "$out" | grep -E '^(PASS|FAIL|UNRUNNABLE)' | tr '\n' '|' | cut -c1-200)"
  _has_text "$out" "FAIL  tests" && cf "(a) a gate whose script does not exist is reported FAIL"
  mkdir -p "$SB_WORK/tests"; printf 'exit 1\n' > "$SB_WORK/tests/test_hello.sh"
  out="$( cd "$SB_WORK" && PATH="$bin:$PATH" "$v" 2>&1 )" || true
  _has_text "$out" "FAIL  tests (rc=2)" || cf "(b control) a command whose file is there and exits 2 is not an ordinary FAIL: $(printf '%s\n' "$out" | grep -E '^(PASS|FAIL|UNRUNNABLE)' | tr '\n' '|' | cut -c1-200)"
  _has_text "$out" "does not exist" && cf "(b control) a script that exists is said not to"
  rm -f "$SB_WORK/tests/test_hello.sh"
  _neu_array "$v" GATES
  _declare_gate 'plain|core|sh tests/hello'
  out="$( cd "$SB_WORK" && PATH="$bin:$PATH" "$v" 2>&1 )" || true
  _has_text "$out" "FAIL  plain (rc=2)" || cf "(c control) a missing operand that is not a script file did not stay a FAIL: $(printf '%s\n' "$out" | grep -E '^(PASS|FAIL|UNRUNNABLE)' | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A GLOB IN A GATE COMMAND IS REFUSED, IN THE TABLE AND BY kit-init, AND THE ROUTE THE REFUSAL PRINTS READS EVERY TEST.
# verify.sh split the command unquoted, so bash expanded a glob in it, and with no globstar `**` is `*`: a gate over `src/**/*.test.sh` ran
# one test of three and passed over two that fail. The tests here are three files at three depths, the first and the last of them failing.
#   (a) the record is refused (exit 2, gate-command-shell-syntax), names the glob, runs no test and prints no PASS; so are `?` and `[`;
#   (b) the route as printed (the command in a script, the pattern quoted for the tool that expands it) runs all three and is red;
#   (c) CONTROL: the plain command in the same place runs;
#   (d) kit-init.sh --gate-command refuses each of the three characters, naming the glob and writing nothing.
# =============================================================================
case_verify_refuses_a_glob_in_a_gate_command() {
  cf_reset
  local L="verify.sh and kit-init.sh refuse a gate command that holds a glob (* ? [), which bash expanded with ** as *, so that a gate passed over failing tests; the printed route, a script, runs them all"
  local out rc row before
  make_sandbox
  [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
  mkdir -p "$SB_WORK/src/a/b"
  printf 'exit 1\n' > "$SB_WORK/src/top.test.sh"; printf 'exit 0\n' > "$SB_WORK/src/a/one.test.sh"; printf 'exit 1\n' > "$SB_WORK/src/a/b/two.test.sh"
  # a runner that takes files, or one pattern it expands itself at any depth, as node --test does
  printf '%s\n' '#!/usr/bin/env bash' 'rc=0; n=0' 'case "$1" in *"**"*) set -- $(find src -name "${1##*/}") ;; esac' \
    'for f in "$@"; do n=$((n + 1)); bash "$f" || rc=1; done' 'echo "ran $n test(s)"; exit $rc' > "$SB_WORK/scripts/runner"
  chmod +x "$SB_WORK/scripts/runner"
  for row in 'src/**/*.test.sh' 'src/a/one.test.s?' 'src/a/one.test.s[h]'; do
    _neu_array "$SB_WORK/scripts/verify.sh" GATES
    _declare_gate "unit|core|./scripts/runner $row"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "(a) '$row': verify.sh exited $rc, not 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    _has_text "$out" "a glob" || cf "(a) '$row': the refusal does not name the glob"
    _has_text "$out" "ran " && _has_text "$out" "test(s)" && cf "(a) '$row': the runner ran: $(printf '%s' "$out" | grep 'test(s)')"
    _has_text "$out" "PASS  unit" && cf "(a) '$row': the gate passed over tests it never ran"
    printf '%s\n' "$out" | grep '^Next: put the command in a script' >/dev/null || cf "(a) '$row': no Next: with the script route"
  done
  # (b) the Next, followed: the command in the script it names, the pattern quoted
  printf '%s\n' '#!/usr/bin/env bash' "./scripts/runner 'src/**/*.test.sh'" > "$SB_WORK/scripts/unit.sh"; chmod +x "$SB_WORK/scripts/unit.sh"
  _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate 'unit|core|./scripts/unit.sh'
  rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && _has_text "$out" "ran 3 test(s)"; } || cf "(b) the printed route did not run all three tests and go red (exit $rc): $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-300)"
  _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate 'unit|core|./scripts/runner src/a/one.test.sh'
  rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && _has_text "$out" "ran 1 test(s)"; } || cf "(c control) the plain command did not run and pass (exit $rc)"
  teardown
  if has_kit_init && has_issue_template; then
    kit_init_sandbox; _neu_array "$SB_WORK/scripts/verify.sh" GATES; publish_sandbox   # an empty table, or the flag is refused for that
    before="$(git -C "$SB_WORK" rev-parse HEAD)"
    for row in 'node --test src/**/*.test.js' 'node --test a?.js' 'node --test [a].js'; do
      rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "$row" 2>&1)" || rc=$?
      { [ "$rc" -ne 0 ] && _has_text "$out" "a glob"; } || { cf "(d) kit-init.sh did not refuse --gate-command '$row' for its glob (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"; break; }
      [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(d) HEAD moved during the refusal"
    done
    teardown
  fi
  finish "$L"
}

# =============================================================================
# CASE — THE ACTION-REQUIRED ITEM FOR THE GLOB REFUSAL HAS A Verify: LINE THAT READS THE COMMANDS, NOT THE NAMES OR COMMENTS.
#   exit 0 on the day-one table, on a plain gate, on a gate whose NAME holds `?`, and on a comment holding `*`; nonzero on a command with `*`, `?` or `[`.
#   A row led by a declaring word (`declare -a`, `readonly -a`) has the table opened with it, as bash and so verify.sh read it.
# =============================================================================
case_the_glob_refusal_verify_line_reads_the_gate_commands() {
  cf_reset
  local L="the Action required item for the glob refusal has a Verify: line that exits nonzero on a gate command holding * ? or [, and 0 on a day-one table, a plain gate, a gate's name and a comment"
  local line row rc word
  if [ ! -f "$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" ]; then skp "$L" "process/KIT-RELEASE-NOTES.md absent"; return; fi
  line="$(notes_verify_line '- **Move a gate command that holds a glob')" || line=""
  if [ -z "$line" ]; then cf "no Verify: line under the Action required item on a glob in a gate command"; finish "$L"; return; fi
  for row in '0:' '0:unit|core|/bin/echo plain' '0:unit?|core|/bin/echo plain' '0:comment' '1:u|core|node --test src/**/*.js' '1:u|core|t a?.js' '1:u|core|t a[1].js' \
             '0:declare -a:unit?|core|/bin/echo plain' '1:declare -a:u|core|node --test src/**/*.js' '1:readonly -a:u|core|t a?.js'; do
    make_sandbox
    [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
    word=""; case "$row" in *:*:*) word="${row#*:}"; word="${word%%:*}" ;; esac
    case "${row#*:}" in
      '') _neu_array "$SB_WORK/scripts/verify.sh" GATES ;;
      comment) awk '{ print } /^GATES=\($/ { print "  # not src/*.js here" }' "$SB_WORK/scripts/verify.sh" > "$SB_TMP/v" && cat "$SB_TMP/v" > "$SB_WORK/scripts/verify.sh" ;;
      *) _declare_gate "${row##*:}" ;;
    esac
    if [ -n "$word" ]; then
      sed "s/^GATES=(/$word GATES=(/" "$SB_WORK/scripts/verify.sh" > "$SB_TMP/v" && cat "$SB_TMP/v" > "$SB_WORK/scripts/verify.sh"
      grep "^$word GATES=(" "$SB_WORK/scripts/verify.sh" >/dev/null || _fixture_die "${FUNCNAME[0]}: the table was not respelled with $word"
    fi
    rc=0; ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
    if [ "${row%%:*}" = 0 ]; then [ "$rc" -eq 0 ] || cf "'${row#*:}': the Verify: line exited $rc, not 0"
    else [ "$rc" -ne 0 ] || cf "'${row#*:}': the Verify: line exited 0 on a gate command that holds a glob"; fi
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — A GATE RECORD WITH TWO FIELDS IS MALFORMED, NOT A GATE THAT COULD NOT RUN.
# `unit|core` read its class as its command too, so verify.sh ran `core`, found none and sent the reader to interpreter paths (exit 3).
# =============================================================================
case_verify_refuses_a_gate_record_of_two_fields() {
  cf_reset
  local L="verify.sh refuses a gate record of two fields as malformed (exit 2), and runs nothing" out rc row
  for row in 'unit|core' 'unit|select' 'unit|full'; do
    make_sandbox
    [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
    _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate "$row"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
    { [ "$rc" -eq 2 ] && _has_text "$out" "malformed gate record: '$row'"; } || cf "'$row' exited $rc and is not called malformed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    _has_text "$out" "── GATE:" && cf "'$row': a gate was started"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — WHERE CODE_GLOBS NAMES scripts/verify.sh, A TRUNK WITH NO GATE HAS A WAY OUT, AND THE TWO REFUSALS PRINT IT.
# finish-pr.sh (premerge-gate-refused-to-run) and the mover (qa-complete-gate-refused-to-run) sent the seat to register-commit.sh, which refuses a
# path CODE_GLOBS names and sends it back to finish-pr.sh. The way out is a commit made on the trunk and pushed, the operator's act.
#   (a) the landing's refusal: no register-commit.sh as a step, the operator's act named, one command line; (b) the mover's the same;
#   (c) the printed command, taken from the refusal and run as it stands in a checkout of the trunk with the kit's hooks live, lands the table, and the
#       card then lands; (d) after the mover's command its move goes through; (e) CONTROL: with CODE_GLOBS not naming the file both print register-commit.sh.
# =============================================================================
_vgr_world() {   # <CODE_GLOBS entry> — an empty table on the trunk, a landing with its branch (-881), and a closed one with no branch (-882)
  make_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  _neu_array "$SB_WORK/scripts/config.sh" CODE_GLOBS
  _cb_g_fill_glob_array CODE_GLOBS "  \"$1\""
  seed_issue dev_complete "$SB_PREFIX-881" loop chore "The gate table is code" "feature/$SB_PREFIX-881-loop"
  seed_issue dev_complete "$SB_PREFIX-882" direct chore "Closed with no branch"
  publish_sandbox
  before_the_verdict seed_branch "$SB_PREFIX-881" loop CHANGE881.txt   # the card is seeded with its PASS: a commit a second later would be work QA never read
}
_vgr_cmd() { printf '%s\n' "$1" | sed -n 's/^ *\(git .*git push .*\)$/\1/p'; }
_vgr_follow() {   # <label> <refusal text> — declare a gate in a trunk checkout and run the printed command as it stands, hooks live, a hat declared
  local cmd rel out rc=0; cmd="$(_vgr_cmd "$2")"
  [ -n "$cmd" ] || { cf "$1: the refusal prints no commit-and-push command to follow: $(printf '%s' "$2" | tail -5 | tr '\n' '|' | cut -c1-500)"; return 1; }
  _declare_gate 'first|core|/bin/echo first-gate-green'
  rel="$(_sandbox_hat_file)"; mkdir -p "$SB_WORK/$(dirname "$rel")"; printf 'QA %s\n' "$1" > "$SB_WORK/$rel"
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  out="$( cd "$SB_WORK" && env -u MSG_OK bash -c "$cmd" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "$1: the printed command exited $rc: $cmd: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  git -C "$SB_WORK" config --unset core.hooksPath
}
case_a_gate_table_that_code_globs_names_has_a_printed_way_out() {
  cf_reset
  local L="where the trunk's CODE_GLOBS names scripts/verify.sh, finish-pr.sh and move-issue.sh over an empty gate table print the commit on the trunk that lands it, the operator's act, and not register-commit.sh, which refuses it; the printed command works as printed"
  local out rc who
  make_sandbox; [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }; teardown
  for who in landing mover; do
    _vgr_world 'scripts/*'
    rc=0
    if [ "$who" = landing ]; then out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$SB_PREFIX-881" 2>&1 )" || rc=$?
    else _mvg_run 882; out="$MVG_OUT"; rc="$MVG_RC"; fi
    { [ "$rc" -ne 0 ] && _has_text "$out" "REFUSED TO RUN"; } || cf "($who) not refused on the empty table (exit $rc): $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
    printf '%s\n' "$out" | grep -E 'register-commit\.sh --role|land it with \./scripts/register-commit' >/dev/null && cf "($who) the refusal still sends the reader to register-commit.sh, which refuses the file"
    { _has_text "$out" "operator's act" && _has_text "$out" "verify-gate.md § 7" && _has_text "$out" "'scripts/*'"; } || cf "($who) the refusal does not name the operator's act, the contract's section and the glob"
    rc=0; ( cd "$SB_WORK" && ./scripts/register-commit.sh --role QA --message "x" scripts/verify.sh ) > "$SB_TMP/reg" 2>&1 || rc=$?
    if _vgr_follow "$who" "$out"; then
      if [ "$who" = landing ]; then rc=0; out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$SB_PREFIX-881" 2>&1 )" || rc=$?
      else _mvg_run 882; out="$MVG_OUT"; rc="$MVG_RC"; fi
      [ "$rc" -eq 0 ] || cf "($who) after the printed command the re-run still exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
    fi
    teardown
    _vgr_world 'src/*'
    if [ "$who" = landing ]; then out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$SB_PREFIX-881" 2>&1 )" || true
    else _mvg_run 882; out="$MVG_OUT"; fi
    { _has_text "$out" "REFUSED TO RUN" && _has_text "$out" "./scripts/register-commit.sh"; } || cf "($who control) with CODE_GLOBS not naming the file the refusal lost its register-commit.sh route"
    [ -z "$(_vgr_cmd "$out")" ] || cf "($who control) the trunk commit is printed where register-commit.sh works"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — A LANDING THE TRUNK'S OWN BROKEN TABLE STOPS SAYS THAT THE FIX GOES ON THE TRUNK.
# The trunk's runner judges every branch, so a table with a refused record (a glob, once the kit refuses one) is not mended by a fix on the branch.
#   (a) the refusal names the trunk as the place and verify-gate.md § 7; (b) a fix on the branch is refused as before; (c) the fix landed on the trunk, with
#       the script it names, lands the card.
# =============================================================================
case_finish_pr_sends_a_refused_table_to_the_trunk() {
  cf_reset
  local L="finish-pr.sh over a trunk whose gate table is refused says that the trunk's copy judges and the fix goes there; a fix on the branch does not land, the fix on the trunk does"
  local out rc id="$SB_PREFIX-883" br="feature/$SB_PREFIX-883-tbl"
  make_sandbox
  [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
  _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate 'unit|core|cat src/*.txt'
  seed_issue dev_complete "$id" tbl chore "The trunk's table is refused" "$br"
  publish_sandbox
  seed_branch "$id" tbl CHANGE883.txt
  rc=0; out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
  { [ "$rc" -ne 0 ] && _has_text "$out" "REFUSED TO RUN"; } || cf "(a) the landing was not refused (exit $rc)"
  printf '%s\n' "$out" | grep '^Next:' | grep -F "on $SB_TRUNK" | grep -F 'verify-gate.md § 7' >/dev/null || cf "(a) the Next does not send the fix to the trunk: $(printf '%s\n' "$out" | grep '^Next:' | cut -c1-300)"
  _vgr_fix() { printf '#!/bin/sh\necho unit\n' > "$SB_WORK/scripts/unit.sh"; chmod +x "$SB_WORK/scripts/unit.sh"; _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate 'unit|core|./scripts/unit.sh'; }
  git -C "$SB_WORK" checkout -q "$br"; _vgr_fix
  git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] $id: the table" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
  { [ "$rc" -ne 0 ] && _has_text "$out" "REFUSED TO RUN"; } || cf "(b) a fix on the branch was not refused by the trunk's runner, so the text is wrong (exit $rc)"
  # the section's (f), in a checkout at the trunk's tip, with the script the row names in the same call
  git -C "$SB_WORK" checkout -q "$SB_TRUNK"; _vgr_fix
  rc=0; ( cd "$SB_WORK" && git add --chmod=+x scripts/verify.sh \
    && ./scripts/register-commit.sh --role Dev --message "mend the gate table" scripts/verify.sh scripts/unit.sh \
    && git pull --ff-only && git checkout HEAD -- scripts/verify.sh ) > "$SB_TMP/reg" 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) the commands under (f) did not land the table and its script: $(tail -8 "$SB_TMP/reg" | tr '\n' '|' | cut -c1-600)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) with the table mended on the trunk the card did not land (exit $rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init's SELF-CHECK FAILS WHERE check-board.sh NEVER RAN, AND A MISSING hat-file.sh DOES NOT HIDE ITS REFUSALS.
#   (a) check-board.sh committed without its executable bit, in a tree with no manifest, so the run cannot put it back: exit nonzero, ✗ that says no verdict was printed, no "COMPLETE and PROVEN";
#   (b) a check-board.sh that dies before its verdict, with nothing printed or after its header: the same, and what it printed is shown;
#   (c) CONTROL: the untouched tree is proven;
#   (d) a fresh tree with no commits, no remote and no lib/hat-file.sh: the refusals print, the missing file among them, with no unbound variable.
# =============================================================================
case_kit_init_fails_a_board_check_that_never_ran() {
  cf_reset
  local L="kit-init.sh fails its self-check when check-board.sh prints no verdict (no executable bit, or dead before it), and prints its refusals in a fresh tree that lacks scripts/lib/hat-file.sh"
  local out rc row
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  for row in bit dead header control; do
    kit_init_sandbox
    case "$row" in
      bit)  chmod -x "$SB_WORK/scripts/check-board.sh" ;;
      dead) printf '#!/usr/bin/env bash\necho "board reader broke here" >&2\nexit 7\n' > "$SB_WORK/scripts/check-board.sh" ;;
      header) printf '#!/usr/bin/env bash\necho "── check-board.sh — board-drift report @ now"\nexit 7\n' > "$SB_WORK/scripts/check-board.sh" ;;
    esac
    publish_sandbox
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    if [ "$row" = control ]; then
      { [ "$rc" -eq 0 ] && _has_text "$out" "COMPLETE and PROVEN"; } || cf "(c control) the untouched tree is not proven (exit $rc)"
    else
      [ "$rc" -ne 0 ] || cf "($row) kit-init exited 0 though check-board.sh never gave a verdict"
      _has_text "$out" "COMPLETE and PROVEN" && cf "($row) kit-init says PROVEN though the board was not checked"
      printf '%s\n' "$out" | grep '✗ check-board.sh printed no verdict' >/dev/null || cf "($row) no ✗ line says that check-board.sh printed no verdict"
      [ "$row" != dead ] || _has_text "$out" "board reader broke here" || cf "(dead) what check-board.sh printed is not shown"
      [ "$row" != bit ] || _has_text "$out" "executable bit" || cf "(bit) the missing executable bit is not named"
      [ "$row" = bit ] && printf '%s\n' "$out" | grep -E 'install-kit\.sh|unpack the kit again' >/dev/null && cf "(bit) it names a way out that a stamped tree refuses or that undoes the stamp"
    fi
    teardown
  done
  kit_init_sandbox
  rm -rf "$SB_WORK/.git" "$SB_WORK/scripts/lib/hat-file.sh"
  git init -q "$SB_WORK" >/dev/null 2>&1; git -C "$SB_WORK" symbolic-ref HEAD "refs/heads/$SB_TRUNK"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(d) kit-init accepted a tree with no hat-file.sh"
  _has_text "$out" "unbound variable" && cf "(d) kit-init died on an unbound variable: $(printf '%s' "$out" | grep 'unbound' | cut -c1-200)"
  _has_text "$out" "scripts/lib/hat-file.sh is missing" || cf "(d) the missing library is not named"
  _has_text "$out" "remote add" || cf "(d) the remote recipe is not printed with it"
  { _has_text "$out" "KIT_COMMIT_HAT=" && ! _has_text "$out" "KIT_HAT_ENV="; } || cf "(d) a printed commit sets another variable than the one the hooks read: $(printf '%s\n' "$out" | grep -o '[A-Z_]*=[A-Za-z]* git commit' | sort -u | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — DAY ONE PUTS BACK THE EXECUTABLE BITS A COPY OR AN UNPACK DROPPED, ON THE KIT'S PROGRAMS ALONE.
# Each row commits the lost bits, runs kit-init.sh through bash, and types the two lines a refusal prints, the mend and the run again, as they stand. It ends COMPLETE and
# PROVEN, check-board.sh says clean, and the trunk's commit holds the bits, read in a fresh clone.
#   (all) every bit lost: the one refusal is over scripts/verify.sh, which is named and not repaired; (nomode) the same where core.fileMode is false, so git
#   sees no bit on a file, with two programs that have theirs on the disk and not in git; (gate) that state again, scripts/verify.sh with the bit on the
#   disk alone, and --gate-command, so the run writes the runner itself and refuses nothing; (one) check-board.sh's alone; (none) CONTROL: nothing lost, and no line about it.
# In each, a script the project wrote without the bit, one it wrote with it, and a kit path that is a link keep what they had.
# =============================================================================
case_day_one_puts_back_the_executable_bits_a_copy_dropped() {
  cf_reset
  local L="kit-init.sh puts the executable bit back on the kit's own programs before its commit, so day one ends proven and a fresh clone holds the bits; it names scripts/verify.sh with a line that works as typed, touches no script of the project's, and says nothing when no bit was lost"
  local out rc row line before f n
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  _bits() { git -C "$1" ls-tree -r HEAD -- scripts | awk '$1 == 100755 { print $4 }' | grep -vE '^scripts/(lib/|own-)' | sort; }
  for row in all nomode gate one none; do
    kit_init_sandbox
    while IFS= read -r f; do [ -z "$f" ] || rm -f "$SB_WORK/scripts/$f"; done <<< "$OWN_SCRIPTS"   # the rows plant the project's scripts themselves
    printf 'echo ours\n' > "$SB_WORK/scripts/own-plain.sh"; { echo '#!/bin/sh'; echo 'echo ours'; } | tee "$SB_WORK/scripts/own-shebang.sh" > "$SB_WORK/scripts/own-run.sh"
    chmod +x "$SB_WORK/scripts/own-run.sh"; ln -s own-shebang.sh "$SB_WORK/scripts/own-link.sh"
    ( cd "$SB_WORK" && find scripts -type f ! -name 'own-*' | sort | while IFS= read -r f; do printf '%s  %s  KIT  -\n' "$(_old_sha "$f")" "$f"; done; echo '0  scripts/own-link.sh  KIT  -' ) > "$SB_TMP/man"
    mv "$SB_TMP/man" "$SB_WORK/process/KIT-MANIFEST"
    git -C "$SB_WORK" add -A; before="$(git -C "$SB_WORK" ls-files -s scripts | awk '$1 == 100755 { print $4 }' | grep -vE '^scripts/(lib/|own-)' | sort)"
    [ "$(grep -c . <<< "$before")" -ge 20 ] || _fixture_die "${FUNCNAME[0]}: the sandbox holds almost no executable program, so there is no bit to lose"
    [ "$row" != gate ] || _neu_array "$SB_WORK/scripts/verify.sh" GATES
    case "$row" in
      all|nomode|gate) find "$SB_WORK/scripts" -type f ! -name 'own-*' -exec chmod a-x {} + ;;
      one) chmod a-x "$SB_WORK/scripts/check-board.sh" ;;
    esac
    publish_sandbox
    case "$row" in nomode|gate) git -C "$SB_WORK" config core.fileMode false; chmod +x "$SB_WORK/scripts/next-id.sh" "$SB_WORK/scripts/verify.sh" ;; esac
    _di_run() { rc=0; out="$( cd "$SB_WORK" && if [ "$row" = gate ]; then set -- --gate-command ./scripts/own-run.sh; fi; bash scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" "$@" 2>&1 )" || rc=$?; }
    _di_run
    case "$row" in all|nomode)
      line="$(printf '%s\n' "$out" | sed -n 's/^.*scripts\/verify\.sh is not executable.*commit it:  //p')"
      [ "$rc" -ne 0 ] && [ -n "$line" ] || cf "($row) the runner without its bit is not refused with a line to type (exit $rc)"
      [ -z "$(git -C "$SB_WORK" status --porcelain)" ] && [ ! -x "$SB_WORK/scripts/check-board.sh" ] || cf "($row) the refused run changed the tree or a mode"
      ( cd "$SB_WORK" && env -u MSG_OK bash -c "$line" ) > "$SB_TMP/typed" 2>&1 || cf "($row) the printed line failed: $line -> $(tr '\n' '|' < "$SB_TMP/typed" | cut -c1-300)"
      line="$(_kit_init_rerun_line "$out")"; [ -n "$line" ] || cf "($row) the refusal prints no line that runs kit-init.sh again"
      rc=0; out="$( cd "$SB_WORK" && bash -c "${line:-false}" 2>&1 )" || rc=$? ;;
    esac
    { [ "$rc" -eq 0 ] && _has_text "$out" "COMPLETE and PROVEN"; } || cf "($row) day one is not proven (exit $rc): $(printf '%s\n' "$out" | grep -E '✗|•|Error' | head -4 | tr '\n' '|' | cut -c1-400)"
    n="$(printf '%s\n' "$out" | sed -n 's/^ *executable bit put back on \([0-9]*\) .*/\1/p')"
    case "$row" in
      none) [ -z "$n" ] || cf "(none) a line about bits is printed though none was lost" ;;
      one)  [ "$n" = 1 ] || cf "(one) the run says '$n' programs got their bit back, want 1" ;;
      *)    [ "${n:-0}" -ge 20 ] || cf "($row) the run says '$n' programs got their bit back" ;;
    esac
    out="$( cd "$SB_WORK" && ./scripts/check-board.sh 2>&1 )"; _has_text "$out" "board-drift: clean" || cf "($row) check-board.sh does not end clean: $(printf '%s' "$out" | tail -2 | tr '\n' '|' | cut -c1-300)"
    git clone -q --no-local "$SB_ORIGIN" "$SB_TMP/fresh" >/dev/null 2>&1
    [ "$(_bits "$SB_TMP/fresh")" = "$before" ] || cf "($row) a fresh clone holds other bits than the kit ships: $(diff <(printf '%s\n' "$before") <(_bits "$SB_TMP/fresh") | grep '^[<>]' | head -4 | tr '\n' '|')"
    [ -x "$SB_TMP/fresh/scripts/check-board.sh" ] && [ -x "$SB_TMP/fresh/scripts/githooks/commit-msg" ] || cf "($row) the board report or a git hook is not executable in a fresh clone"
    for f in "$SB_WORK" "$SB_TMP/fresh"; do
      { [ ! -x "$f/scripts/own-plain.sh" ] && [ ! -x "$f/scripts/own-shebang.sh" ] && [ -x "$f/scripts/own-run.sh" ]; } || cf "($row) the mode of a script the project wrote was changed in ${f##*/}"
    done
    teardown
  done
  unset -f _bits _di_run
  finish "$L"
}

# =============================================================================
# CASE — EVERY REFUSAL OVER THE TRUNK'S GATE TABLE HAS PRINTED COMMANDS THAT LAND A NEW SCRIPT WITH THE TABLE.
# The runner's refusal says to write a new script, so the way out has to land that file too: printed for scripts/verify.sh alone, it left the script
# untracked and the next run was UNRUNNABLE. And a table with a refused record had only the register-commit.sh route, which CODE_GLOBS can close.
# Four states of the trunk (an empty table or a record with a glob; CODE_GLOBS naming scripts/* or not), each read by the landing and by the mover, eight rows.
# In each the reader writes scripts/unit.sh (not executable), points the table at it, and runs the printed commands as they stand, hooks live, only the
# placeholder for the new script filled in; the landing, or the move, then goes through with that script run as the gate, and the
# operator's checkout is left clean: a script whose bit is in the index alone stays modified there and stops a later pull that changes it.
# =============================================================================
_vgn_cmds() {   # <refusal text> — the commands it prints, one per line: the indented git and chmod lines, or the register-commit.sh call
  printf '%s\n' "$1" | sed -n -e 's/^         \(git .*\)$/\1/p' -e 's/^         \(chmod .*\)$/\1/p'
}
case_every_refusal_over_the_trunks_gate_table_lands_a_new_script_as_printed() {
  cf_reset
  local L="over an empty gate table and over a refused record, with CODE_GLOBS naming the runner or not, finish-pr.sh and move-issue.sh print a way out that lands the table with the new script it names, and the landing or the move then goes through"
  local who state globs out rc cmds rel tag
  make_sandbox; [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }; teardown
  _vgn_run() { if [ "$who" = landing ]; then rc=0; out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh "$SB_PREFIX-881" 2>&1 )" || rc=$?; else _mvg_run 882; out="$MVG_OUT"; rc="$MVG_RC"; fi; }
  for who in landing mover; do for state in empty glob; do for globs in 'scripts/*' 'src/*'; do
    tag="$who, $state table, CODE_GLOBS $globs"
    _vgr_world "$globs"
    if [ "$state" = glob ]; then
      _declare_gate 'unit|core|cat src/*.txt'
      git -C "$SB_WORK" add -A; sbcommit -q -m "[Dev] a gate" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
    fi
    _vgn_run
    { [ "$rc" -ne 0 ] && _has_text "$out" "REFUSED TO RUN"; } || cf "($tag) not refused (exit $rc)"
    if [ "$globs" = 'scripts/*' ]; then
      { _has_text "$out" "operator's act" && _has_text "$out" "'scripts/*'"; } || cf "($tag) the refusal does not say that CODE_GLOBS closes register-commit.sh, nor whose act the way out is"
      if [ "$state" = glob ]; then _has_text "$out" "the operator declares the gates" && cf "($tag) a table that holds a gate is told to declare one"; fi
    fi
    cmds="$(_vgn_cmds "$out")"
    if [ "$globs" != 'scripts/*' ]; then   # the register-commit.sh route: the call the refusal prints or cites, the new script named in it
      printf '%s\n' "$out" | sed -n '/REFUSED TO RUN/,$p' | grep '^Next:' | grep -F 'register-commit.sh' | grep -F 'script a gate newly names' >/dev/null \
        || printf '%s\n' "$out" | sed -n '/REFUSED TO RUN/,$p' | grep '^Next:' | grep -F 'verify-gate.md § 7' | grep -F 'script a gate newly names' >/dev/null \
        || cf "($tag) the Next does not name the new script beside the table"
      cmds="./scripts/register-commit.sh --role QA --message \"declare the gates\" scripts/verify.sh scripts/unit.sh"
    fi
    [ -n "$cmds" ] || { cf "($tag) the refusal prints no command to follow"; teardown; continue; }
    printf '#!/bin/sh\necho the-new-script-ran\n' > "$SB_WORK/scripts/unit.sh"
    [ "$globs" = 'scripts/*' ] || chmod +x "$SB_WORK/scripts/unit.sh"
    _neu_array "$SB_WORK/scripts/verify.sh" GATES; _declare_gate 'unit|core|./scripts/unit.sh'
    cmds="$(printf '%s\n' "$cmds" | sed 's#<[^>]*script[^>]*>#scripts/unit.sh#g')"
    rel="$(_sandbox_hat_file)"; mkdir -p "$SB_WORK/$(dirname "$rel")"; printf 'QA %s\n' "$who" > "$SB_WORK/$rel"
    git -C "$SB_WORK" config core.hooksPath scripts/githooks
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK bash -e -c "$cmds" ) > "$SB_TMP/way" 2>&1 || rc=$?
    [ "$rc" -eq 0 ] || cf "($tag) the printed commands exited $rc: $(printf '%s' "$cmds" | tr '\n' '|'): $(tail -5 "$SB_TMP/way" | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_WORK" config --unset core.hooksPath
    git -C "$SB_WORK" diff --quiet || cf "($tag) the printed commands leave the checkout modified: $(git -C "$SB_WORK" diff --summary | tr '\n' '|')"
    _vgn_run
    { [ "$rc" -eq 0 ] && _has_text "$out" "the-new-script-ran"; } \
      || cf "($tag) after the printed commands the re-run exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
    teardown
  done; done; done
  finish "$L"
}
