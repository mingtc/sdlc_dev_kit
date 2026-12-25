# KIT-CLASS: MIXED — self-test harness, the one measurement of the quick gate that the mover and the landing share. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/gate-run.sh — sourced by scripts/test/run.sh, never run on its own.
# lib/qa-gate.sh's kit_gate_run measures the quick gate in a fresh detached worktree; kit_trunk_gate_check (the mover's call at qa_complete/) and
# finish-pr.sh (the landing's pre-merge gate) each keep their own refusal ids and call it. Two copies of one gate drift; a defect or a fix
# made in the measurement must reach both callers.
# =============================================================================

# _gr_repo <dir> <verify exit status> — a one-commit repository whose scripts/verify.sh exits with the given status
# and answers `--list` as a runner with an empty GATES table does when the status is 2 and <empty> is set.
_gr_repo() {
  local d="$1" rc="$2" empty="${3:-}"
  mkdir -p "$d/scripts"
  { printf '#!/bin/sh\n'
    [ -z "$empty" ] || printf 'case "$1" in --list) echo "the table is empty"; exit 0 ;; esac\n'
    printf 'echo ran-in "$(pwd)"; exit %s\n' "$rc"; } > "$d/scripts/verify.sh"
  chmod +x "$d/scripts/verify.sh"
  git init -q "$d" >/dev/null 2>&1
  git -C "$d" config user.email t@t.invalid; git -C "$d" config user.name t; git -C "$d" config commit.gpgsign false
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" commit -qm base >/dev/null 2>&1
}

# _gr_run <repo> <args…> — kit_gate_run from the sandbox's own library, in <repo>; prints its class and status.
_gr_run() {
  local repo="$1"; shift
  ( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; r="$1"; shift
      kit_gate_run "$r" "$(git -C "$r" rev-parse HEAD)" "$r" gate-run-probe "$@" >"$r/.gr-out" 2>&1; echo "class=$KIT_GATE_CLASS rc=$KIT_GATE_RC prep=$KIT_GATE_PREP_RC"' _ "$repo" "$@" 2>&1 )
}

# =============================================================================
# CASE — THE LANDING AND THE MOVER MEASURE THE GATE WITH ONE FUNCTION
# =============================================================================
case_the_landing_and_the_mover_measure_the_gate_with_one_function() {
  cf_reset
  make_sandbox
  local L="the quick gate is measured by one function (kit_gate_run): the mover's kit_trunk_gate_check and the landing's finish-pr.sh call it and make no fresh worktree of their own, and it classes a runner's exit 0, 1, 2 (and an empty table) and 3, runs in a worktree that is gone afterwards, and stages the trunk's runner for a tip that changes it"
  local qg="$SB_WORK/scripts/lib/qa-gate.sh" fp="$SB_WORK/scripts/finish-pr.sh" r out n
  [ -f "$qg" ] && [ -f "$fp" ] || { _fixture_die "case_the_landing_and_the_mover_measure_the_gate_with_one_function: qa-gate.sh or finish-pr.sh is not in the sandbox."; return; }
  # (a) one function: defined once, called by both
  [ "$(grep -c '^kit_gate_run()' "$qg")" = 1 ] || cf "(a) lib/qa-gate.sh does not define kit_gate_run exactly once"
  grep -F 'kit_gate_run ' "$fp" >/dev/null || cf "(a) finish-pr.sh does not call kit_gate_run"
  sed -n '/^kit_trunk_gate_check()/,/^}/p' "$qg" | grep -F 'kit_gate_run ' >/dev/null || cf "(a) kit_trunk_gate_check does not call kit_gate_run"
  # the one worktree finish-pr.sh still makes is the POST-merge check's, a different question (the landed tip, after the push)
  # (the route a refusal prints, with its .worktrees/<name>, runs nothing and is not counted)
  n="$(grep 'worktree add' "$fp" | grep -vcF 'worktree add --detach .worktrees/<name>')"
  [ "$n" -le 1 ] || cf "(a) finish-pr.sh makes a worktree of its own for the pre-merge gate: $n 'worktree add' lines that run, one is the post-merge check's"
  grep -F '.verify-trunk' "$fp" >/dev/null && cf "(a) finish-pr.sh still stages the trunk's runner itself"
  grep -E 'worktree add' <(sed -n '/^kit_trunk_gate_check()/,/^}/p' "$qg") >/dev/null && cf "(a) kit_trunk_gate_check still makes a worktree of its own"
  # (b) the classes, on a repository per runner status
  for n in 0 1 2 3; do
    r="$SB_TMP/gr$n"; rm -rf "$r"; _gr_repo "$r" "$n"
    out="$(_gr_run "$r")"
    case "$n" in
      0) want="class=pass rc=0 prep=0" ;; 1) want="class=failed rc=1 prep=0" ;; 2) want="class=refused rc=2 prep=0" ;; 3) want="class=could-not-run rc=3 prep=0" ;;
    esac
    [ "$out" = "$want" ] || cf "(b) a runner exiting $n was read as '$out', want '$want'"
    [ "$(git -C "$r" worktree list | grep -c .)" = 1 ] || cf "(b) a worktree is left behind after a runner exiting $n: $(git -C "$r" worktree list | tr '\n' '|')"
    grep -F 'ran-in' "$r/.gr-out" | grep -F '/tree' >/dev/null || cf "(b) the runner did not run in the fresh worktree (exit $n): $(cat "$r/.gr-out")"
  done
  r="$SB_TMP/gre"; rm -rf "$r"; _gr_repo "$r" 2 empty
  out="$(_gr_run "$r")"; [ "$out" = "class=empty-table rc=2 prep=0" ] || cf "(b) an empty GATES table was read as '$out'"
  # (c) a failing prep is its own class, with its status, and the runner is not run
  r="$SB_TMP/grp"; rm -rf "$r"; _gr_repo "$r" 0; mkdir -p "$r/scripts"
  printf "POST_MERGE_PREP='exit 7'\n" > "$r/scripts/config.sh"; git -C "$r" add -A >/dev/null 2>&1; git -C "$r" commit -qm prep >/dev/null 2>&1
  out="$(_gr_run "$r")"; [ "$out" = "class=prep-failed rc=0 prep=7" ] || cf "(c) a POST_MERGE_PREP exiting 7 was read as '$out'"
  # (d) the test seam: the command stands in, nothing is measured
  r="$SB_TMP/grs"; rm -rf "$r"; _gr_repo "$r" 3
  out="$(_gr_run "$r" --stub "exit 1" "$r" --stub-quiet)"; [ "$out" = "class=failed rc=1 prep=0" ] || cf "(d) a stub exiting 1 was read as '$out'"
  # (e) the staging difference is a parameter: a tip that changes scripts/verify.sh is judged by the trunk's copy, in the tip's tree
  r="$SB_TMP/grt"; rm -rf "$r"; _gr_repo "$r" 0
  local base; base="$(git -C "$r" rev-parse --abbrev-ref HEAD)"
  git -C "$r" checkout -q -b branch; printf '#!/bin/sh\nexit 0\n# loosened\n' > "$r/scripts/verify.sh"; chmod +x "$r/scripts/verify.sh"; git -C "$r" commit -qam "branch loosens the gate" >/dev/null 2>&1
  git -C "$r" checkout -q "$base" >/dev/null 2>&1
  printf '#!/bin/sh\nexit 1\n' > "$r/scripts/verify.sh"; chmod +x "$r/scripts/verify.sh"; git -C "$r" commit -qam "trunk runner is red" >/dev/null 2>&1
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; r="$1"
      kit_gate_run "$r" "$(git -C "$r" rev-parse branch)" "$r" gate-run-probe --banner "plain" --staged-banner "staged" >"$r/.gr-out" 2>&1; echo "class=$KIT_GATE_CLASS rc=$KIT_GATE_RC"; cat "$r/.gr-out"' _ "$r" 2>&1 )"
  printf '%s\n' "$out" | grep -x 'class=failed rc=1' >/dev/null || cf "(e) a branch that loosens the gate was not judged by the trunk's red runner: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -x 'staged' >/dev/null || cf "(e) the staged banner was not printed for a tip that changes the runner"
  finish "$L"
  teardown
}
