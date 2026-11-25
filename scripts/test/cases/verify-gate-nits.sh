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
