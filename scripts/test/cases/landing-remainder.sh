# KIT-CLASS: MIXED — self-test harness, landing and board remainder cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/landing-remainder.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects of the landing scripts and the board mover that earlier lanes left open.
# =============================================================================

# =============================================================================
# CASE — subtask.sh new REFUSES AN ID A SLICE ALREADY HOLDS, IN ANY COLUMN AND UNDER ANY SLUG.
# `new` checked only that the exact file `<id>-<slug>.md` was absent from todo/, so the same suffix under another slug, or after the first slice had
# moved to another column, minted a second card with the same id, and `move` then moved whichever it found first.
#   (a) a second `new` of the same suffix under another slug: refused, exit 1, the existing card named, no second card;
#   (b) the first slice moved to in_progress, then the same suffix again under a third slug: refused as well;
#   (c) CONTROL: another suffix mints normally.
# =============================================================================
case_subtask_new_refuses_an_id_a_slice_already_holds_in_any_column_and_under_any_slug() {
  cf_reset
  local L="subtask.sh new refuses a suffix whose id a slice already holds, under another slug or after it moved to another column, naming the existing card and minting nothing; another suffix still mints"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  seed_issue todo "$SB_PREFIX-881" parent feature "Parent"
  publish_sandbox
  local out rc n par="$SB_PREFIX-881"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s1 first --title "First" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_subtask_new_refuses_an_id_a_slice_already_holds_in_any_column_and_under_any_slug: the first new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s1 second --title "Second" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) the same suffix under another slug exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"$par-s1-first.md"*) : ;; *) cf "(a) the refusal does not name the existing card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  n="$(find "$SB_WORK/progress/subtasks/$par" -name "$par-s1-*.md" 2>/dev/null | wc -l | tr -d ' ')"
  [ "$n" = 1 ] || cf "(a) $n card(s) hold the id $par-s1 after the refused new, not 1"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh move "$par-s1" in_progress --role "$SB_ROLE" --note "Pickup." 2>&1 )" || rc=$?
  if [ "$rc" -ne 0 ]; then
    cf "(b) (premise) the first slice could not be moved on (exit $rc), which a second card under its id makes impossible: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  else
    rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s1 third --title "Third" 2>&1 )" || rc=$?
    [ "$rc" -eq 1 ] || cf "(b) the same suffix after the first slice moved on exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    n="$(find "$SB_WORK/progress/subtasks/$par" -name "$par-s1-*.md" 2>/dev/null | wc -l | tr -d ' ')"
    [ "$n" = 1 ] || cf "(b) $n card(s) hold the id $par-s1 after the second refused new, not 1"
  fi
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s2 other --title "Other" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a new suffix exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh LEAVES NO SCRATCH DIRECTORY WHEN A SIGNAL ENDS IT MID-CHECK.
# The stale-checkout guard made one `mktemp -d` per path and removed it only on its own return paths, so a TERM between the two left the directory in
# TMPDIR. The run now owns one scratch directory, removed by its EXIT action, which also releases the board lock (bash runs it on a TERM too).
# TMPDIR is private to the case, so "empty" is exact; a shimmed `diff` sends the TERM to the script from inside the guard.
# =============================================================================
case_register_commit_leaves_no_scratch_directory_when_a_signal_ends_it_mid_check() {
  cf_reset
  local L="register-commit.sh ended by a TERM inside its stale-checkout check leaves nothing in TMPDIR, exits 143 and releases the board lock"
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  printf 'one\n' > "$SB_WORK/docs/a.md"
  publish_sandbox
  printf 'two\n' >> "$SB_WORK/docs/a.md"
  local shim="$SB_TMP/diffshim" tmp="$SB_TMP/rc-tmp" out rc left
  mkdir -p "$shim" "$tmp"
  # `diff` runs in a subshell of register-commit.sh: its parent's parent is the script.
  printf '%s\n' '#!/bin/sh' ': > "$SHIM_FIRED"' 'kill -TERM "$(ps -o ppid= -p "$PPID" | tr -d " ")"' 'sleep 2' 'exit 0' > "$shim/diff"
  chmod +x "$shim/diff"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK TMPDIR="$tmp" SHIM_FIRED="$SB_TMP/shim-fired" PATH="$shim:$PATH" ./scripts/register-commit.sh --role PM --message "edit a" docs/a.md 2>&1 )" || rc=$?
  [ -e "$SB_TMP/shim-fired" ] || cf "(premise) the stale-checkout check never ran its diff, so no signal was sent: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ "$rc" -eq 143 ] || cf "a TERM exited $rc, not 143: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  left="$(ls "$tmp" 2>/dev/null)"
  [ -z "$left" ] || cf "a terminated register-commit.sh left in TMPDIR: $(printf '%s' "$left" | tr '\n' ' ')"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "the board lock was still held after the signal"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit a again" docs/a.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the run after the signal did not land (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — subtask.sh new REFUSES A --size THE TEMPLATE DOES NOT ALLOW.
# The slice template allows S, M or L, and `--size banana` wrote `size: banana` into a card that then reached the trunk. The size is checked before
# anything is written (`subtask-size-malformed`, exit 2, a `Next:`); the three sizes still mint.
# =============================================================================
case_subtask_new_refuses_a_size_the_template_does_not_allow() {
  cf_reset
  local L="subtask.sh new refuses a --size other than S, M or L (exit 2, a Next:, nothing minted), and still mints a slice of each of the three"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  seed_issue todo "$SB_PREFIX-882" parent feature "Parent"
  publish_sandbox
  local out rc n par="$SB_PREFIX-882" sz i=0
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s1 bad --title "Bad" --size banana 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "(a) --size banana exited $rc, not the refusal's 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  case "$out" in *Next:*) : ;; *) cf "(a) the refusal gives no Next:" ;; esac
  n="$(find "$SB_WORK/progress/subtasks/$par" -type f 2>/dev/null | wc -l | tr -d ' ')"
  [ "$n" = 0 ] || cf "(a) $n slice card(s) were minted despite the refusal"
  for sz in S M L; do
    i=$((i + 1))
    rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" "s$i" "size-$i" --title "Size $sz" --size "$sz" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) --size $sz exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE DIRTY BOARD-WORKTREE REFUSAL NAMES THE WAY OUT FOR STAGED CODE, AND THE PUSH AND COMMIT REFUSALS DO NOT GUESS.
# A landing cut short after its squash leaves CODE staged in the board worktree, and the refusal's "keep them" recipe commits only `progress/`, so
# following it left the staged code in place and the next op refused again. The refusal now says what to do with a path outside `progress/`. Two other
# messages stated a guess as a fact: a refused push said "remote likely advanced concurrently, or offline" beside git's own reason, and a failed
# put-back said the worktree "still holds the staged change" though the exit action of a signalled landing resets it.
#   (a) staged code outside progress/, the worktree detached: the refusal lists it and its Next: says a path outside progress/ is not taken by the commit
#       and names `reset --hard HEAD` for it;  (b) the same with the worktree attached to a branch;
#   (c) the shipped library names no "remote likely advanced" guess and says "may still hold" where it cannot know.
# =============================================================================
case_the_dirty_board_worktree_refusal_names_the_way_out_for_staged_code_and_the_refusals_do_not_guess() {
  cf_reset
  local L="the dirty board-worktree refusal (detached and attached) tells a staged path outside progress/ to be set aside with reset --hard HEAD, a refused push does not guess the remote advanced, and a failed put-back says the worktree may still hold the change"
  make_sandbox
  seed_issue todo "$SB_PREFIX-883" sandbox chore "Staged code"
  seed_issue todo "$SB_PREFIX-884" sandbox chore "Staged code second"
  publish_sandbox
  local out rc wt me="case_the_dirty_board_worktree_refusal_names_the_way_out_for_staged_code_and_the_refusals_do_not_guess" lib="$REAL_SCRIPTS/lib/kanban-worktree.sh"
  wt="$SB_WORK/.kanban-wt"
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-883" in_progress --role "$SB_ROLE" --note warm ) >/dev/null 2>&1 \
    || _fixture_die "$me: the warm-up move failed"
  _stage_code() { printf 'staged by a cut-short landing\n' > "$wt/zz-staged-code.txt"; git -C "$wt" add zz-code 2>/dev/null; git -C "$wt" add zz-staged-code.txt; }
  _move_again() { rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-884" in_progress --role "$SB_ROLE" --note second 2>&1 )" || rc=$?; }
  _stage_code
  _move_again
  [ "$rc" -eq 1 ] || cf "(a) exit $rc, expected 1: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  case "$out" in *zz-staged-code.txt*) : ;; *) cf "(a) the refusal does not list the staged path" ;; esac
  case "$out" in *"NOT under progress/"*) : ;; *) cf "(a) the Next: does not say a path outside progress/ is not taken by the commit: $(printf '%s' "$out" | tail -9 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"reset --hard HEAD"*) : ;; *) cf "(a) the Next: does not name reset --hard HEAD for staged code" ;; esac
  git -C "$wt" reset -q --hard HEAD >/dev/null 2>&1
  git -C "$wt" switch -q -c side-staged >/dev/null 2>&1 || _fixture_die "$me: could not attach the board worktree"
  _stage_code
  _move_again
  case "$out" in *"NOT under progress/"*) : ;; *) cf "(b) the attached refusal's Next: does not say a path outside progress/ is not taken by the commit: $(printf '%s' "$out" | tail -9 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"reset --hard HEAD"*) : ;; *) cf "(b) the attached refusal does not name reset --hard HEAD for staged code" ;; esac
  grep -F 'remote likely advanced' "$lib" >/dev/null && cf "(c) kanban-worktree.sh still labels a refused push 'remote likely advanced', beside git's own reason"
  grep -F 'it still holds the staged change' "$lib" >/dev/null && cf "(c) kanban-worktree.sh still says the worktree 'still holds the staged change' where the put-back's failure cannot know"
  grep -F 'may still hold the staged change' "$lib" >/dev/null || cf "(c) the failed put-back does not say the worktree 'may still hold the staged change'"
  finish "$L"
  teardown
}
