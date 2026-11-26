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
  seed_issue todo "$SB_PREFIX-885" sandbox chore "Staged code third"
  publish_sandbox
  local out rc wt me="case_the_dirty_board_worktree_refusal_names_the_way_out_for_staged_code_and_the_refusals_do_not_guess" lib="$REAL_SCRIPTS/lib/kanban-worktree.sh"
  wt="$SB_WORK/.kanban-wt"
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-883" in_progress --role "$SB_ROLE" --note warm ) >/dev/null 2>&1 \
    || _fixture_die "$me: the warm-up move failed"
  _lr_stage_code() { printf 'staged by a cut-short landing\n' > "$wt/zz-staged-code.txt"; git -C "$wt" add zz-staged-code.txt; }
  _lr_move_again() { rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-$1" in_progress --role "$SB_ROLE" --note second 2>&1 )" || rc=$?; }
  _lr_stage_code
  _lr_move_again 884
  [ "$rc" -eq 1 ] || cf "(a) exit $rc, expected 1: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  case "$out" in *zz-staged-code.txt*) : ;; *) cf "(a) the refusal does not list the staged path" ;; esac
  case "$out" in *"NOT under progress/"*) : ;; *) cf "(a) the Next: does not say a path outside progress/ is not taken by the commit: $(printf '%s' "$out" | tail -9 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"reset --hard HEAD"*) : ;; *) cf "(a) the Next: does not name reset --hard HEAD for staged code" ;; esac
  git -C "$wt" reset -q --hard HEAD >/dev/null 2>&1
  _lr_move_again 884   # the way out works: with the staged code set aside the op goes through
  [ "$rc" -eq 0 ] || cf "(a) after reset --hard HEAD the op still refused (exit $rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  git -C "$wt" checkout -q -b side-staged >/dev/null 2>&1 || _fixture_die "$me: could not attach the board worktree"
  _lr_stage_code
  _lr_move_again 885
  [ "$rc" -eq 1 ] || cf "(b) the attached refusal exited $rc, not 1: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  case "$out" in *"NOT under progress/"*) : ;; *) cf "(b) the attached refusal's Next: does not say a path outside progress/ is not taken by the commit: $(printf '%s' "$out" | tail -9 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"reset --hard HEAD"*) : ;; *) cf "(b) the attached refusal does not name reset --hard HEAD for staged code" ;; esac
  grep -F 'remote likely advanced' "$lib" >/dev/null && cf "(c) kanban-worktree.sh still labels a refused push 'remote likely advanced', beside git's own reason"
  grep -F 'it still holds the staged change' "$lib" >/dev/null && cf "(c) kanban-worktree.sh still says the worktree 'still holds the staged change' where the put-back's failure cannot know"
  grep -F 'may still hold the staged change' "$lib" >/dev/null || cf "(c) the failed put-back does not say the worktree 'may still hold the staged change'"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SLICE MOVE WRITES ITS TARGET IN THE ACTIVITY ENTRY, AS THE CARD MOVER DOES.
# `move-issue.sh` writes `- DATE [ROLE] → <target>: NOTE`, the shape the drift report reads the last position from; `subtask.sh move` wrote
# `- DATE [ROLE] NOTE`, so a reader of the slice's card alone could not tell where it had been moved to (the commit subject carried it).
# =============================================================================
case_a_slice_move_writes_its_target_in_the_activity_entry() {
  cf_reset
  local L="subtask.sh move appends an Activity entry of the form '- DATE [ROLE] → <target>: NOTE' to the slice's card"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  seed_issue todo "$SB_PREFIX-885" parent feature "Parent"
  publish_sandbox
  local out rc card last par="$SB_PREFIX-885"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$par" s1 floor --title "Floor" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_a_slice_move_writes_its_target_in_the_activity_entry: new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh move "$par-s1" in_progress --role "$SB_ROLE" --note "Pickup." 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_a_slice_move_writes_its_target_in_the_activity_entry: move exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  set -- "$SB_WORK/.kanban-wt/progress/subtasks/$par/in_progress/$par-s1-"*.md   # a glob, never find piped into head (run.sh's PIPEFAIL RULE)
  card="$1"
  [ -f "$card" ] || _fixture_die "case_a_slice_move_writes_its_target_in_the_activity_entry: the moved card is not under in_progress/"
  last="$(grep -v '^[[:space:]]*$' "$card" | tail -1)"
  printf '%s\n' "$last" | grep -E '^- [0-9]{4}-[0-9]{2}-[0-9]{2} \[[^]]+\] → in_progress: Pickup\.$' >/dev/null \
    || cf "the slice's last Activity line is not '- DATE [ROLE] → in_progress: Pickup.': $last"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — archive-progress.sh KEEPS THE UNDATED LINES AT THE TOP OF THE LOG IN progress.md.
# A resume pointer written directly under `## Log` (before the first dated entry) was rotated into history with the oldest entries, so the file the
# next session reads no longer held it. A line before the first entry is kept; a rotation moves entries, never a note that heads the log.
# =============================================================================
case_archive_progress_keeps_the_undated_lines_at_the_top_of_the_log() {
  cf_reset
  local L="archive-progress.sh keeps an undated line written directly under ## Log in progress.md and rotates only the dated entries"
  make_sandbox
  local ap="$SB_WORK/scripts/archive-progress.sh" R="$SB_TMP/aphead" out rc
  [ -f "$ap" ] || { skp "$L" "archive-progress.sh absent"; teardown; return; }
  _mn_ap_repo "$R"
  { echo "# progress.md"; echo ""; echo "## Log"; echo ""; echo "Resume pointer: continue at the second card"; echo ""
    echo '```'; echo "a fenced note"; echo ""; echo "with a blank line inside the fence"; echo '```'; echo ""
    echo "### 2026-08-20 session one"; echo "- 2026-08-20 first"; echo ""
    echo "### 2026-08-21 session two"; echo "- 2026-08-21 second"; echo ""
  } > "$R/progress.md"
  cp "$R/progress.md" "$R/original.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone head --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the rotation exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  # the head, from the heading to the first dated entry, is kept BYTE-EXACT: no blank line of the note (inside its fence too) is dropped or moved to the chunk
  sed -n '1,/^### /p' "$R/original.md" | sed '$d' > "$R/head.want"
  sed -n '1,/^### /p' "$R/progress.md" | sed '$d' > "$R/head.got"
  cmp -s "$R/head.want" "$R/head.got" || cf "the head of the log is not byte-exact after the rotation: $(diff "$R/head.want" "$R/head.got" | head -4 | tr '\n' '|')"
  grep -F 'Resume pointer: continue at the second card' "$R/progress.md" >/dev/null || cf "the resume pointer left progress.md"
  grep -F 'Resume pointer' "$R/progress/history/head.md" >/dev/null && cf "the resume pointer was rotated into history"
  grep -F 'session one' "$R/progress/history/head.md" >/dev/null || cf "(control) the older session was not rotated"
  grep -F 'session two' "$R/progress.md" >/dev/null || cf "(control) the retained session is gone from progress.md"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh SAYS ONCE, NOT ONCE PER PATH, THAT THE CHECKOUT STILL HOLDS COPIES OF WHAT IT LANDED.
# Landing forty-five paths printed forty-five `Note: your checkout still holds …` lines (one discard command each), against the seat brief's single
# reset. Up to three paths still get a line each; more than three get one line per kind of copy, naming the count and the paths.
#   (a) five edited paths: at most one Note line, naming all five;  (b) one edited path: the original line, unchanged.
# =============================================================================
case_register_commit_says_once_that_the_checkout_holds_copies_of_many_landed_paths() {
  cf_reset
  local L="register-commit.sh prints one Note for more than three landed paths the checkout still holds, naming them all, and the per-path line for up to three"
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  local i
  for i in 1 2 3 4 5; do printf 'one\n' > "$SB_WORK/docs/n$i.md"; done
  publish_sandbox
  local out rc n notes
  for i in 1 2 3 4 5; do printf 'two\n' >> "$SB_WORK/docs/n$i.md"; done
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit five" docs/n1.md docs/n2.md docs/n3.md docs/n4.md docs/n5.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_register_commit_says_once_that_the_checkout_holds_copies_of_many_landed_paths: the five-path landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  n="$(printf '%s\n' "$out" | grep -c '^Note: your checkout still holds' || true)"
  [ "$n" -le 1 ] || cf "(a) five landed paths printed $n Note lines, not at most one"
  notes="$(printf '%s\n' "$out" | grep '^Note:' || true)"   # the Paths: line names them all too, so only the Note counts
  for i in 1 2 3 4 5; do case "$notes" in *"docs/n$i.md"*) : ;; *) cf "(a) the single Note does not name docs/n$i.md" ;; esac; done
  printf 'three\n' >> "$SB_WORK/docs/n1.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit one" docs/n1.md 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F "Note: your checkout still holds an edited copy of 'docs/n1.md'; discard it (git checkout -- 'docs/n1.md') or a pull is refused." >/dev/null \
    || cf "(b) a single landed path lost its per-path line: $(printf '%s' "$out" | grep -F 'Note:' | head -2 | tr '\n' '|')"
  finish "$L"
  teardown
}
