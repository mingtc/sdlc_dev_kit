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
#   (c) read from the library's source, not driven (a refused push and a failed put-back are not staged here): it holds no
#       "remote likely advanced" or "it still holds the staged change", and holds "may still hold the staged change".
# =============================================================================
case_the_dirty_board_worktree_refusal_names_the_way_out_for_staged_code_and_the_refusals_do_not_guess() {
  cf_reset
  local L="the dirty board-worktree refusal (detached and attached) tells a staged path outside progress/ to be set aside with reset --hard HEAD, and, read from kanban-worktree.sh's source and not driven, it holds neither the text 'remote likely advanced' nor 'it still holds the staged change', and holds 'may still hold the staged change'"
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
  # register-commit.sh stages metadata outside progress/ in the same worktree, so a killed one leaves the same state and is no landing's code
  case "$out" in *"by a register-commit.sh cut short"*) : ;; *) cf "(a) the Next: calls every path outside progress/ a landing's code" ;; esac
  git -C "$wt" reset -q --hard HEAD >/dev/null 2>&1
  _lr_move_again 884   # the way out works: with the staged code set aside the op goes through
  [ "$rc" -eq 0 ] || cf "(a) after reset --hard HEAD the op still refused (exit $rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  git -C "$wt" checkout -q -b side-staged >/dev/null 2>&1 || _fixture_die "$me: could not attach the board worktree"
  _lr_stage_code
  _lr_move_again 885
  [ "$rc" -eq 1 ] || cf "(b) the attached refusal exited $rc, not 1: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  case "$out" in *"NOT under progress/"*) : ;; *) cf "(b) the attached refusal's Next: does not say a path outside progress/ is not taken by the commit: $(printf '%s' "$out" | tail -9 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"reset --hard HEAD"*) : ;; *) cf "(b) the attached refusal does not name reset --hard HEAD for staged code" ;; esac
  case "$out" in *"by a register-commit.sh cut short"*) : ;; *) cf "(b) the attached refusal calls every path outside progress/ a landing's code" ;; esac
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
# CASE — register-commit.sh SAYS ONCE, NOT ONCE PER PATH, THAT ANOTHER CHECKOUT STILL HOLDS COPIES OF WHAT IT LANDED.
# Landing many paths printed one `Note: your checkout still holds …` line per path (one command each), against a single
# reset. Up to three paths still get a line each; more than three get one line per kind of copy, naming the count and the paths. The copies are in a linked
# worktree: the main checkout's copy of a landed path is cleared by the landing and prints nothing.
#   (a) five edited paths: at most one Note line, naming all five;  (b) one edited path: the per-path line.
# =============================================================================
case_register_commit_says_once_that_the_checkout_holds_copies_of_many_landed_paths() {
  cf_reset
  local L="register-commit.sh prints one Note for more than three landed paths a checkout still holds, naming them all, and the per-path line for up to three; a copy that is exactly what landed is named so, not as work the trunk lacks, and a staged copy the trunk lacks keeps its warning"
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  local i wt="$SB_TMP/side"
  for i in 1 2 3 4 5; do printf 'one\n' > "$SB_WORK/docs/n$i.md"; done
  publish_sandbox
  git -C "$SB_WORK" worktree add -q -b side "$wt" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make a linked worktree"
  local out rc n notes
  for i in 1 2 3 4 5; do printf 'two\n' >> "$wt/docs/n$i.md"; done
  rc=0; out="$( cd "$wt" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit five" docs/n1.md docs/n2.md docs/n3.md docs/n4.md docs/n5.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_register_commit_says_once_that_the_checkout_holds_copies_of_many_landed_paths: the five-path landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  n="$(printf '%s\n' "$out" | grep -c '^Note: your checkout still holds' || true)"
  [ "$n" -le 1 ] || cf "(a) five landed paths printed $n Note lines, not at most one"
  notes="$(printf '%s\n' "$out" | grep '^Note:' || true)"   # the Paths: line names them all too, so only the Note counts
  for i in 1 2 3 4 5; do case "$notes" in *"docs/n$i.md"*) : ;; *) cf "(a) the single Note does not name docs/n$i.md" ;; esac; done
  # each copy is exactly what landed (it was landed from this checkout): none is work the trunk lacks
  printf '%s\n' "$notes" | grep -F 'holds work the trunk lacks' >/dev/null && cf "(a) copies that are exactly what landed are called work the trunk lacks: $(printf '%s' "$notes" | tr '\n' '|' | cut -c1-240)"
  git -C "$wt" fetch -q origin >/dev/null 2>&1
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  printf 'three\n' >> "$wt/docs/n1.md"
  rc=0; out="$( cd "$wt" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit one" docs/n1.md 2>&1 )" || rc=$?
  # re-baselined: this copy is byte for byte what landed and differs only from the side worktree's older HEAD, so it is named as such, never as work the trunk lacks;
  # and re-baselined again: side is a branch of its own, where the clear is the branch's own copy (git checkout HEAD --), which stages nothing
  printf '%s\n' "$out" | grep -F "Note: your checkout's copy of 'docs/n1.md' is exactly what was landed" | grep -F "(git checkout HEAD -- 'docs/n1.md')" >/dev/null \
    || cf "(b) a single landed path that is exactly what landed lost its per-path line: $(printf '%s' "$out" | grep -F 'Note:' | head -2 | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F 'holds work the trunk lacks' >/dev/null && cf "(b) a copy that is exactly what landed is said to hold work the trunk lacks: $(printf '%s' "$out" | grep -F 'Note:' | tr '\n' '|' | cut -c1-240)"
  # (c) CONTROL: a copy staged as one version and then edited lands the edit; its index holds a version the trunk lacks, so the warning stays
  git -C "$wt" fetch -q origin >/dev/null 2>&1
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  printf 'staged\n' >> "$wt/docs/n2.md"; git -C "$wt" add docs/n2.md >/dev/null 2>&1; printf 'then edited\n' >> "$wt/docs/n2.md"
  rc=0; out="$( cd "$wt" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit two" docs/n2.md 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F "Note: your checkout still holds a staged copy of 'docs/n2.md'." | grep -F 'holds work the trunk lacks' >/dev/null \
    || cf "(c) a staged copy whose index differs from what landed lost its warning (rc $rc): $(printf '%s' "$out" | grep -F 'Note:' | head -2 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh TAKES NOTHING THE CALLER DID NOT SAY: A PATH ABSENT FROM THE CHECKOUT IS REFUSED UNLESS THE CALL PASSES --delete.
#   A checkout that lacks a path the trunk holds (cut before it landed, or the file removed by hand) used to land as a deletion, exit 0, with
#   nothing saying so.
#   (a) an absent path, with an edited path beside it: refused as register-path-absent, exit 1, a Next naming --delete and the way to bring the
#       trunk's copy in, the trunk and the kanban worktree untouched (the edited path did not land either);
#   (b) CONTROL: the same call with --delete lands, prints a `Deleted:` line naming the path, and the edited path lands with it;
#   (c) a path the trunk does not hold and the checkout lacks is still path-not-found, with or without --delete;
#   (d) a symbolic link to nothing is absent; (e) the printed route, followed from a branch cut before a card was filed, lands an edit that
#       fills one of the card's blanks.
# =============================================================================
case_register_commit_refuses_an_absent_path_unless_the_call_passes_delete() {
  cf_reset
  local L="register-commit.sh refuses a path absent from the checkout and present on the trunk (register-path-absent) with a Next naming --delete, landing nothing; the same call with --delete lands and prints a Deleted: line"
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  printf 'one\n' > "$SB_WORK/docs/a.md"
  printf 'one\n' > "$SB_WORK/docs/b.md"
  publish_sandbox
  printf 'two\n' >> "$SB_WORK/docs/a.md"
  rm -f "$SB_WORK/docs/b.md"
  local out rc rec="$SB_TMP/rec-absent"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role PM --message "edit a" docs/a.md docs/b.md 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) an absent path landed or was refused with exit $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=register-path-absent' "$rec"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=register-path-absent: $(cat "$rec"/*.tsv 2>/dev/null | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'docs/b.md' >/dev/null || cf "(a) the refusal does not name docs/b.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -E '^Next:.*--delete' >/dev/null || cf "(a) the Next: line does not name --delete: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path docs/b.md || cf "(a) the refused call deleted docs/b.md from the trunk"
  origin_file_contains docs/a.md '^two$' && cf "(a) the edit beside the absent path reached the trunk although the call was refused"
  if [ -d "$SB_WORK/.kanban-wt" ]; then
    [ -z "$(git -C "$SB_WORK/.kanban-wt" status --porcelain --untracked-files=no 2>/dev/null)" ] || cf "(a) the refusal left the kanban worktree dirty"
  fi
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "edit a, retire b" --delete docs/a.md docs/b.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the call with --delete was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -E '^Deleted:.*docs/b\.md' >/dev/null || cf "(b) no Deleted: line names docs/b.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -E '^Deleted:.*docs/a\.md' >/dev/null && cf "(b) the Deleted: line names docs/a.md, which was published, not deleted"
  origin_has_path docs/b.md && cf "(b) docs/b.md is still on the trunk after --delete"
  origin_file_contains docs/a.md '^two$' || cf "(b) the edit beside the deletion did not land"
  # (d) a symbolic link to nothing in the checkout where the trunk holds a file is absent to the guard, and the refusal says it is a link.
  printf 'c\n' > "$SB_WORK/docs/c.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "add c" docs/c.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d premise) docs/c.md did not land (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rm -f "$SB_WORK/docs/c.md"; ln -s "$SB_TMP/nowhere" "$SB_WORK/docs/c.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "link c" docs/c.md 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(d) a dangling link in place of a trunk file exited $rc, want the refusal's 1"
  printf '%s\n' "$out" | grep -F 'docs/c.md' | grep -F 'symbolic link to nothing' >/dev/null || cf "(d) a dangling link in place of a trunk file is not named as one in the refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for rc in "" --delete; do
    out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "ghost" ${rc:+"$rc"} docs/ghost.md 2>&1 )" && cf "(c) a path in neither place landed${rc:+ with $rc}"
    printf '%s\n' "$out" | grep -F 'exists in neither' >/dev/null || cf "(c) a path in neither place is not path-not-found${rc:+ with $rc}: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done
  local leg="$SB_TMP/leg" card="progress/todo/$SB_PREFIX-088-late.md" route
  git -C "$SB_WORK" worktree add -q -b feature/late "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: no worktree for row (e)"
  mkdir -p "$SB_WORK/progress/todo"; printf -- '---\nid: %s\ntitle: "<one-line summary>"\ntype: chore\n---\n\n# %s\n\nA line.\n' "$SB_PREFIX-088" "$SB_PREFIX-088" > "$SB_WORK/$card"
  ( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "$SB_PREFIX-088: file it" "$card" ) >/dev/null 2>&1; origin_has_path "$card" || _fixture_die "${FUNCNAME[0]}: the card of row (e) did not land"
  out="$( cd "$leg" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "$SB_PREFIX-088: fill" "$card" 2>&1 )" && cf "(e) a card absent from the checkout landed"
  route="$(printf '%s\n' "$out" | sed -n 's/^Next:.*or  \(git fetch [^ ]*\)  and then  \([^(]*[^( ]\)  .*/\1 \&\& \2/p')"
  [ -n "$route" ] || cf "(e) the refusal prints no route for a checkout that is not at the trunk's tip: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)"
  mkdir -p "$leg/progress/todo"; ( cd "$leg" && eval "${route//<path>/$card}" ) >/dev/null 2>&1 || cf "(e) the printed route failed: $route"
  sed 's/^title:.*/title: "Late"/' "$leg/$card" > "$SB_TMP/late" 2>/dev/null && cp "$SB_TMP/late" "$leg/$card"
  rc=0; out="$( cd "$leg" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "$SB_PREFIX-088: fill" "$card" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] && origin_file_contains "$card" '^title: "Late"$' || cf "(e) the edit made after the printed route did not land (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ -z "$(git -C "$leg" diff --cached --name-only)" ] || cf "(e) the landing left the card staged on the work branch"
  git -C "$SB_WORK" worktree remove -f "$leg" >/dev/null 2>&1
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh CARRIES AN EXECUTABLE BIT THE CALLER CHANGED, AND ONLY ONE IT CHANGED.
#   It compared bytes alone and copied them with a plain `cp`, which keeps an existing file's mode: a call that changed only the bit had
#   nothing to publish, and one that changed bytes and bit published the bytes without it. The caller's bit is the one `git add` would
#   record (the file's under core.fileMode=true, the index's under false); it is carried when it differs from the copy at the merge base of
#   the checkout's HEAD and the trunk's tip, and always for a path the trunk lacks.
#   (a) `chmod +x` alone on a tracked 644 file: lands, exit 0, the trunk records 100755;
#   (b) bytes and `chmod +x` on a 644 file: the trunk records the new bytes at 100755;
#   (c) CONTROL: bytes alone on a 755 file: the trunk keeps 100755;
#   (d) `chmod -x` alone on that file: the trunk records 100644;
#   (e) under core.fileMode=false, `git update-index --chmod=+x` alone: the trunk records 100755;
#   (f) CONTROL: a checkout whose HEAD predates another clone's `chmod +x` on the trunk lands a byte edit and the trunk keeps 100755;
#   (g) a linked worktree whose branch committed `chmod +x` (HEAD and file both 100755): the trunk records 100755;
#   (h) under core.fileMode=false, a 100755 file another clone deleted from the trunk, landed again from a checkout whose HEAD and
#       index still hold it: the trunk records 100755 (`git add` of a path new to the index records 100644 under that setting);
#   (i) a branch that committed a trunk 100755 file as 100644, then `git add --chmod=+x` (staged, not on the file): the bit is the
#       caller's, equal to the trunk's, so the call has nothing to commit and the trunk keeps 100755;
#   (j) `git add --chmod=-x` alone, the file on disk still executable: the trunk records 100644;
#   (d) and (i2), the same branch with nothing staged: the bit goes, and the output names the path and how to put it back; that route,
#       run from a checkout at the trunk's tip, does. (a) says no such thing.
# =============================================================================
case_register_commit_carries_an_executable_bit_the_caller_changed() {
  cf_reset
  local L="register-commit.sh lands a mode-only chmod (+x and -x, and under core.fileMode=false the index's bit), keeps the bit beside a byte edit, and leaves a trunk's bit alone when the checkout did not change it"
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  printf 'm\n' > "$SB_WORK/docs/m.txt"; printf 'b\n' > "$SB_WORK/docs/b.txt"; printf 'x\n' > "$SB_WORK/docs/x.txt"
  printf 'f\n' > "$SB_WORK/docs/f.txt"; printf 's\n' > "$SB_WORK/docs/s.txt"
  printf 'g\n' > "$SB_WORK/docs/g.txt"; printf 'h\n' > "$SB_WORK/docs/h.txt"
  chmod +x "$SB_WORK/docs/x.txt" "$SB_WORK/docs/h.txt"
  publish_sandbox
  local out rc mode cl="$SB_TMP/other-clone"
  _rcx_land() {  # <row> <message> <path> — lands <path> as PM; a refusal is the row's failure
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "$2" "$3" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "($1) the call exited $rc, want 0: $(printf '%s' "$out" | grep -v '^NOTE: CODE_GLOBS' | tr '\n' '|' | cut -c1-240)"
  }
  _rcx_mode() {  # <path> — the mode the trunk's tip records for it
    origin_fetch_or_die
    mode="$(git -C "$SB_WORK" ls-tree "origin/$SB_TRUNK" -- "$1" 2>/dev/null)"; mode="${mode%% *}"
  }
  chmod +x "$SB_WORK/docs/m.txt"
  _rcx_land a "chmod m" docs/m.txt; _rcx_mode docs/m.txt
  [ "$mode" = 100755 ] || cf "(a) after a chmod +x alone the trunk records docs/m.txt as $mode, want 100755"
  case "$out" in *"LOSES ITS EXECUTABLE BIT"*) cf "(a) a call that adds a bit says the trunk loses one" ;; esac
  printf 'b2\n' >> "$SB_WORK/docs/b.txt"; chmod +x "$SB_WORK/docs/b.txt"
  _rcx_land b "edit and chmod b" docs/b.txt; _rcx_mode docs/b.txt
  [ "$mode" = 100755 ] || cf "(b) after bytes and chmod +x the trunk records docs/b.txt as $mode, want 100755"
  origin_file_contains docs/b.txt '^b2$' || cf "(b) the byte edit beside the chmod did not land"
  printf 'x2\n' >> "$SB_WORK/docs/x.txt"
  _rcx_land c "edit x" docs/x.txt; _rcx_mode docs/x.txt
  [ "$mode" = 100755 ] || cf "(c) after a byte edit alone the trunk records the executable docs/x.txt as $mode, want 100755"
  chmod -x "$SB_WORK/docs/x.txt"
  _rcx_land d "chmod -x x" docs/x.txt; _rcx_mode docs/x.txt
  [ "$mode" = 100644 ] || cf "(d) after a chmod -x alone the trunk records docs/x.txt as $mode, want 100644"
  case "$out" in *"docs/x.txt LOSES ITS EXECUTABLE BIT on $SB_TRUNK"*) : ;; *) cf "(d) the trunk's bit went and the output does not say so: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  # (f) before (e): another clone makes docs/s.txt executable on the trunk; this checkout's HEAD still records 100644.
  git clone --no-local -q "$SB_ORIGIN" "$cl" >/dev/null 2>&1 \
    && git -C "$cl" checkout -q "$SB_TRUNK" >/dev/null 2>&1 \
    && chmod +x "$cl/docs/s.txt" && git -C "$cl" add docs/s.txt \
    && git -C "$cl" -c user.name=other -c user.email=other@example.invalid commit -q --no-verify -m "chmod s elsewhere" >/dev/null 2>&1 \
    && git -C "$cl" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make docs/s.txt executable from another clone"
  printf 's2\n' >> "$SB_WORK/docs/s.txt"
  _rcx_land f "edit s" docs/s.txt; _rcx_mode docs/s.txt
  [ "$mode" = 100755 ] || cf "(f) a byte edit from a checkout whose HEAD predates the trunk's chmod +x left docs/s.txt as $mode, want 100755"
  local leg="$SB_TMP/leg-g"
  git -C "$SB_WORK" worktree add -q -b mode-branch "$leg" "$SB_TRUNK" >/dev/null 2>&1 \
    && chmod +x "$leg/docs/g.txt" && git -C "$leg" add docs/g.txt \
    && git -C "$leg" -c core.hooksPath=/dev/null -c user.name=leg -c user.email=leg@example.invalid commit -q --no-verify -m "chmod g on the branch" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: could not commit chmod +x on a branch in a linked worktree"
  rc=0; out="$( cd "$leg" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "land g's bit" docs/g.txt 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(g) the call from the branch worktree exited $rc, want 0: $(printf '%s' "$out" | grep -v '^NOTE: CODE_GLOBS' | tr '\n' '|' | cut -c1-240)"
  _rcx_mode docs/g.txt
  [ "$mode" = 100755 ] || cf "(g) a chmod +x the branch committed left docs/g.txt as $mode on the trunk, want 100755"
  local li="$SB_TMP/leg-i" back
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" worktree add -q -b bitless-branch "$li" "origin/$SB_TRUNK" >/dev/null 2>&1 \
    && [ "$(git -C "$li" ls-tree HEAD docs/b.txt | cut -c1-6)" = 100755 ] && chmod -x "$li/docs/b.txt" && git -C "$li" add docs/b.txt \
    && git -C "$li" -c core.hooksPath=/dev/null -c user.name=leg -c user.email=leg@example.invalid commit -q --no-verify -m "b without its bit" >/dev/null 2>&1 \
    && git -C "$li" add --chmod=+x docs/b.txt \
    || _fixture_die "${FUNCNAME[0]}: (i) could not make the branch that lost the bit and staged it back"
  rc=0; out="$( cd "$li" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "b's bit" docs/b.txt 2>&1 )" || rc=$?
  _rcx_mode docs/b.txt
  [ "$mode" = 100755 ] || cf "(i) a bit staged with git add --chmod=+x on a branch that lost it left docs/b.txt as $mode on the trunk, want 100755"
  case "$out" in *"Nothing to commit"*) : ;; *) cf "(i) the staged bit equals the trunk's and the call is not refused as nothing to commit (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  git -C "$li" reset -q -- docs/b.txt
  rc=0; out="$( cd "$li" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "b without its bit" docs/b.txt 2>&1 )" || rc=$?
  _rcx_mode docs/b.txt
  [ "$rc" -eq 0 ] && [ "$mode" = 100644 ] || cf "(i2 premise) the branch's committed 100644 did not land (exit $rc, mode $mode)"
  case "$out" in *"docs/b.txt LOSES ITS EXECUTABLE BIT on $SB_TRUNK"*) : ;; *) cf "(i2) the trunk's bit went and the output does not say so: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  back="$(printf '%s\n' "$out" | sed -n 's/^Note: .*new tip:  \(git add --chmod=+x .*\)  then this script.*/\1/p' | sed -n '1p')"
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/leg-back" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (i2) no checkout at the trunk's tip"
  ( cd "$SB_TMP/leg-back" && eval "${back:-false}" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "b's bit back" docs/b.txt ) >/dev/null 2>&1 || cf "(i2) the printed way back failed: ${back:-none printed}"
  _rcx_mode docs/b.txt
  [ "$mode" = 100755 ] || cf "(i2) after the printed way back the trunk records docs/b.txt as $mode, want 100755"
  li="$SB_TMP/leg-j"
  git -C "$SB_WORK" worktree add -q --detach "$li" "origin/$SB_TRUNK" >/dev/null 2>&1 && git -C "$li" add --chmod=-x docs/b.txt && [ -x "$li/docs/b.txt" ] \
    || _fixture_die "${FUNCNAME[0]}: (j) could not stage a chmod -x that the file on disk does not have"
  rc=0; out="$( cd "$li" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "b's bit off, staged" docs/b.txt 2>&1 )" || rc=$?
  _rcx_mode docs/b.txt
  [ "$rc" -eq 0 ] && [ "$mode" = 100644 ] || cf "(j) a bit taken off with git add --chmod=-x was dropped (exit $rc, the trunk records $mode, want 100644): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" config core.fileMode false
  git -C "$SB_WORK" update-index --chmod=+x docs/f.txt
  _rcx_land e "chmod f in the index" docs/f.txt; _rcx_mode docs/f.txt
  [ "$mode" = 100755 ] || cf "(e) under core.fileMode=false, after update-index --chmod=+x alone the trunk records docs/f.txt as $mode, want 100755"
  out="$( { git -C "$cl" pull -q --ff-only origin "$SB_TRUNK" && git -C "$cl" rm -q docs/h.txt \
    && git -C "$cl" -c user.name=other -c user.email=other@example.invalid commit -q --no-verify -m "delete h elsewhere" \
    && git -C "$cl" push -q origin "$SB_TRUNK"; } 2>&1 )" || _fixture_die "${FUNCNAME[0]}: could not delete docs/h.txt from another clone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _rcx_land h "land h again" docs/h.txt; _rcx_mode docs/h.txt
  [ "$mode" = 100755 ] || cf "(h) under core.fileMode=false, a 100755 file landed again after the trunk deleted it records as ${mode:-absent}, want 100755"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A DIRECTORY GIVEN TO register-commit.sh IS REFUSED WITH A LISTING ROUTE, AND THE ROUTE LISTS THE FILES CHANGED IN IT.
#   The refusal said only "name the files inside it that you changed", so an unattended leg had to guess how to list them. The
#   directory is not expanded (each path keeps its own checks); the Next names a read-only command the unattended profile allows.
#   (a) a directory holding an unchanged file, an edited one and a new one: refused register-path-is-directory, exit 1, nothing
#       landed, and the Next names `git status --porcelain -uall -- ':/<dir>'`;
#   (b) that command, run as printed, lists the edited and the new file and not the unchanged one;
#   (c) the same command run from a subdirectory lists the same paths, from the checkout's root, as register-commit.sh takes them;
#   (d) a directory whose name opens with a character git reads after `:/` as more of the pattern (`_top`, `~top`, `@top`): the printed command runs and lists the file.
# =============================================================================
case_register_commit_directory_refusal_names_a_listing_route() {
  cf_reset
  local L="register-commit.sh refuses a directory (register-path-is-directory) with a Next naming git status --porcelain -uall -- ':/<dir>', landing nothing, and that command lists the files changed in it, from the checkout's root wherever it is run"
  make_sandbox
  local d="dev/evidence/$SB_PREFIX-970" out rc rec="$SB_TMP/rec-dir" route
  mkdir -p "$SB_WORK/$d"
  printf 'one\n' > "$SB_WORK/$d/same.txt"
  printf 'one\n' > "$SB_WORK/$d/edited.txt"
  publish_sandbox
  printf 'two\n' >> "$SB_WORK/$d/edited.txt"
  printf 'new\n' > "$SB_WORK/$d/new.txt"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role QA --message "land the evidence" "$d" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a directory landed or was refused with exit $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=register-path-is-directory' "$rec"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=register-path-is-directory: $(cat "$rec"/*.tsv 2>/dev/null | cut -c1-200)"
  route="git status --porcelain -uall -- ':/$d'"
  printf '%s\n' "$out" | grep -E '^Next:' | grep -F -- "$route" >/dev/null \
    || cf "(a) the Next: line does not name the listing route $route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_has_path "$d/new.txt" && cf "(a) the refused call landed $d/new.txt"
  origin_file_contains "$d/edited.txt" '^two$' && cf "(a) the refused call landed the edit of $d/edited.txt"
  out="$( cd "$SB_WORK" && eval "$route" 2>&1 )"
  case "$out" in *"$d/edited.txt"*) : ;; *) cf "(b) the printed route does not list the edited file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"$d/new.txt"*) : ;; *) cf "(b) the printed route does not list the new file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"$d/same.txt"*) cf "(b) the printed route lists the unchanged file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  out="$( cd "$SB_WORK/dev" && eval "$route" 2>&1 )"
  case "$out" in *"../"*) cf "(c) from a subdirectory the printed route lists paths relative to it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *" $d/edited.txt"*) : ;; *) cf "(c) from a subdirectory the printed route does not list the edited file from the root: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"?? $d/new.txt"*) : ;; *) cf "(c) from a subdirectory the printed route does not list the new file from the root: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  for d in _top '~top' @top; do
    mkdir -p "$SB_WORK/$d"; printf 'new\n' > "$SB_WORK/$d/one.txt"
    out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role QA --message "land it" "$d" 2>&1 )" && cf "(d) $d: a directory landed"
    route="$(printf '%s\n' "$out" | sed -n 's/^Next: .*(\(git status .*\) lists them.*/\1/p')"; [ -n "$route" ] || cf "(d) $d: no listing route is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    rc=0; out="$( cd "$SB_WORK/dev" && eval "${route:-false}" 2>&1 )" || rc=$?
    case "$rc:$out" in "0:?? $d/one.txt") : ;; *) cf "(d) $d: the printed route, $route, exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh REFUSES A CARD MOVED BETWEEN COLUMNS BY HAND, WITH OR WITHOUT --delete, AND NAMES THE MOVER; A RENAME WITHIN A COLUMN NEEDS --delete.
#   A card moved by hand through this script reaches a column with whatever its table holds; the mover reads the table, this does not.
#   (a) the old path absent, the same card present under another column, one call, no flag: register-card-column-move, the Next names move-issue.sh;
#   (b) the same with --delete: refused as well; the trunk still holds the card at its old column and not at the new one;
#   (c) a rename inside the column: refused without --delete (register-path-absent), lands with it, the old path gone and the new one on the trunk.
# =============================================================================
case_register_commit_refuses_a_card_moved_between_columns_by_hand_and_a_rename_needs_delete() {
  cf_reset
  local L="register-commit.sh refuses a card moved between progress/ columns in one call, with or without --delete (register-card-column-move, Next names move-issue.sh); a rename inside a column is refused without --delete and lands with it"
  make_sandbox
  local id="$SB_PREFIX-901" old new out rc rec="$SB_TMP/rec-move" flag
  seed_issue in_progress "$id" move-me chore "A card moved by hand" "feature/$id-move-me"
  publish_sandbox
  old="progress/in_progress/$id-move-me.md"; new="progress/dev_complete/$id-move-me.md"
  mkdir -p "$SB_WORK/progress/dev_complete"
  mv "$SB_WORK/$old" "$SB_WORK/$new"
  for flag in "" --delete; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role Dev --message "$id: move by hand" ${flag:+"$flag"} "$old" "$new" 2>&1 )" || rc=$?
    [ "$rc" -eq 1 ] || cf "(a${flag:+/b}) a hand move between columns exited $rc, want 1${flag:+ with $flag}: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep -E '^Next:.*move-issue\.sh' >/dev/null || cf "(a${flag:+/b}) the Next: line does not name move-issue.sh: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep -F 'two separate calls' >/dev/null || cf "(a${flag:+/b}) the Next: does not say how to drop a stale copy and edit the live one (two separate calls): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    origin_has_path "$old" || cf "(a${flag:+/b}) the card left $old on the trunk although the call was refused"
    origin_has_path "$new" && cf "(a${flag:+/b}) the card reached $new on the trunk although the call was refused"
  done
  grep -q 'refusal=register-card-column-move' "$rec"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=register-card-column-move: $(cat "$rec"/*.tsv 2>/dev/null | cut -c1-200)"
  mv "$SB_WORK/$new" "$SB_WORK/progress/in_progress/$id-renamed.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-rename" ./scripts/register-commit.sh --role Dev --message "$id: rename" "$old" "progress/in_progress/$id-renamed.md" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(c) a rename without --delete exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=register-path-absent' "$SB_TMP/rec-rename"/*.tsv 2>/dev/null || cf "(c) the refusal is not register-path-absent"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "$id: rename" --delete "$old" "progress/in_progress/$id-renamed.md" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a rename inside the column with --delete was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path "progress/in_progress/$id-renamed.md" || cf "(c) the renamed card did not reach the trunk"
  origin_has_path "$old" && cf "(c) the old path survived the rename"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh REFUSES A PATH UNDER CODE_GLOBS, AND SAYS ONCE WHERE CODE_GLOBS IS NOT DECLARED.
#   register-commit.sh lands whole files on the trunk with no card and no gate, and read no CODE_GLOBS: `register-commit.sh --role Dev --message x src/c1.txt` published code to the trunk
#   in both hook states. Its header said the refusal belonged to the pre-commit hook, which exits early in the board worktree. The script now reads the trunk's CODE_GLOBS:
#   (a) a path that matches a declared CODE_GLOBS entry: refused register-code-path, the Next names a branch and finish-pr.sh, nothing on the trunk;
#   (b) the same path beside a metadata path in one call: the whole call is refused, the metadata path not landed either;
#   (c) CONTROL: a metadata path alone lands;
#   (d) CODE_GLOBS undeclared (a project that has not said): the code path lands, with one NOTE: line that names CODE_GLOBS (the state of a fresh project).
# =============================================================================
case_register_commit_refuses_a_path_under_code_globs_and_says_once_when_code_globs_is_not_declared() {
  cf_reset
  local L="register-commit.sh refuses a path under the trunk's CODE_GLOBS (register-code-path, the Next names a branch and finish-pr.sh), refuses the whole call that holds one, lands a metadata path, and where CODE_GLOBS is not declared lands the path with one NOTE: line naming CODE_GLOBS"
  local out rc rec
  make_sandbox
  rec="$SB_TMP/rec-code"
  mkdir -p "$SB_WORK/src" "$SB_WORK/docs"
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  publish_sandbox
  printf 'code\n' > "$SB_WORK/src/x.sh"; printf 'doc\n' > "$SB_WORK/docs/a.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role Dev --message "add code" src/x.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a path under CODE_GLOBS exited $rc, want the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=register-code-path' "$rec"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=register-code-path: $(cat "$rec"/*.tsv 2>/dev/null | cut -c1-200)"
  printf '%s\n' "$out" | grep -E '^Next:.*finish-pr\.sh' >/dev/null || cf "(a) the Next: line does not name finish-pr.sh: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path src/x.sh && cf "(a) the code path reached the trunk although the call was refused"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-both" ./scripts/register-commit.sh --role Dev --message "add both" docs/a.md src/x.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) a call holding a code path beside a metadata path exited $rc, want 1"
  origin_has_path docs/a.md && cf "(b) the metadata path landed although the call held a code path"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-doc" ./scripts/register-commit.sh --role Dev --message "add doc" docs/a.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a metadata path was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path docs/a.md || cf "(c) the metadata path did not land"
  teardown
  make_sandbox
  # Forced undeclared: an adopted tree's config declares CODE_GLOBS empty on purpose, which says nothing, and make_sandbox keeps that.
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS
  mkdir -p "$SB_WORK/src"; publish_sandbox
  printf 'code\n' > "$SB_WORK/src/y.sh"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-undeclared" ./scripts/register-commit.sh --role Dev --message "add code" src/y.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) with CODE_GLOBS undeclared the call was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ "$(printf '%s\n' "$out" | grep -c '^NOTE:.*CODE_GLOBS')" -eq 1 ] || cf "(d) with CODE_GLOBS undeclared the call did not print exactly one NOTE: line naming CODE_GLOBS: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_has_path src/y.sh || cf "(d) the code path did not land where CODE_GLOBS is undeclared"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh LANDS scripts/config.sh THOUGH CODE_GLOBS COVERS scripts/*.
# The QA verdict gate's own printed route for a project's declaration is `register-commit.sh … scripts/config.sh`, and a Dev legitimately edits CODE_GLOBS there (config.sh is not a held tool file). A project
# whose CODE_GLOBS holds scripts/* would meet the code-path refusal on that route, one the kit prints. config.sh is the one path exempt from it.
#   (a) CODE_GLOBS holds scripts/*: scripts/config.sh lands; (b) another path under scripts/ is still refused register-code-path.
# =============================================================================
case_register_commit_lands_config_sh_though_code_globs_covers_scripts() {
  cf_reset
  local out rc
  make_sandbox
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "scripts/*"'
  publish_sandbox
  printf '\n# a declaration edit\n' >> "$SB_WORK/scripts/config.sh"; printf 'x\n' > "$SB_WORK/scripts/other.sh"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/register-commit.sh --role Dev --message "edit the declaration" scripts/other.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) another path under scripts/ exited $rc, want the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=register-code-path' "$SB_TMP/rec-b"/*.tsv 2>/dev/null || cf "(b) no progress record carries refusal=register-code-path"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/register-commit.sh --role Dev --message "edit the declaration" scripts/config.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) scripts/config.sh, the route the gate prints, was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  origin_file_contains scripts/config.sh 'a declaration edit' || cf "(a) the declaration edit did not reach the trunk"
  finish "register-commit.sh lands scripts/config.sh where CODE_GLOBS covers scripts/*, and still refuses another path under it (register-code-path)"
  teardown
}

# _lr_bad_mover_token <line> — prints the first word of the line that names move-issue.sh in any spelling but `./scripts/move-issue.sh`, nothing when every one is that.
# The TOKEN is judged, not the line: a quote or a path elsewhere on it (the branch's own `'feature/…'`) is not the mover's spelling. Reads all of its input.
_lr_bad_mover_token() {
  printf '%s\n' "$1" | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /move-issue\.sh/ && $i != "./scripts/move-issue.sh" && !f) { print $i; f = 1 } }'
}

# =============================================================================
# CASE — A LANDING KILLED AFTER THE BRANCH DELETE: finish-pr.sh RE-RUN BY A SESSION THAT SAW NO RECOVERY TEXT NAMES THE MOVE THAT RECORDS THE LANDING.
#   The landing is two trunk commits with the branch deleted, here and on the remote, between: a re-run finds no branch while the work is on the trunk.
#   (a) the squash commit on the trunk, the branch gone in both places, the card in dev_complete/: refused as branch-not-found, the Next names the
#       `--squash <that commit>` move to qa_complete and does not send the card back to in_progress; the printed move, run as printed, lands the card;
#   (b) CONTROL: the same state with no squash commit on the trunk keeps the send-back route and names no squash;
#   (c) CONTROL: a trunk commit of another branch that quotes this card's id in its title is not this card's squash: the send-back stays;
#   (d) a card landed once and re-cut with the same branch name, its branch gone: the squash older than its last move into dev_complete/ is
#       not this landing, so the send-back stays and no --squash is offered (the search is bounded as [f7]'s and the mover's are).
# =============================================================================
case_finish_pr_a_landing_killed_after_the_branch_delete_names_the_landed_at_move() {
  cf_reset
  local L="finish-pr.sh re-run after a landing killed past the branch delete (squash on the trunk, branch gone here and on the remote) names the move qa_complete --squash <the squash>, not a send-back; with no squash on the trunk, or only one older than the card's last move into dev_complete/, it keeps the send-back; the printed move lands the card"
  make_sandbox
  local ida="$SB_PREFIX-961" idb="$SB_PREFIX-962" idc="$SB_PREFIX-964" idd="$SB_PREFIX-966" br out rc cmd sha bad t
  seed_issue dev_complete "$ida" killed chore "Killed after the delete" "feature/$ida-killed"
  seed_issue dev_complete "$idd" recut chore "Landed once, then re-cut" "feature/$idd-recut"
  seed_issue dev_complete "$idb" unlanded chore "Never landed" "feature/$idb-unlanded"
  seed_issue dev_complete "$idc" quoted chore "Quoted by another squash" "feature/$idc-quoted"
  publish_sandbox
  seed_branch "$ida" killed "KL-$ida.txt"
  br="feature/$ida-killed"
  # The landing's own two trunk commits: the squash, pushed; then the branch deleted in both places.
  git -C "$SB_WORK" merge --squash "$br" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash of $br failed"
  MSG_OK=1 git -C "$SB_WORK" commit -q -m "[QA] $ida: Killed after the delete (squash-merge $br)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash commit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash push failed"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" branch -q -D "$br" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin --delete "$br" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the remote branch delete failed"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/finish-pr.sh "$ida" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) the re-run exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=branch-not-found' "$SB_TMP/rec-a"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=branch-not-found"
  case "$out" in *"--squash ${sha}"*) : ;; *) cf "(a) the Next does not name --squash ${sha:0:9}: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"in_progress"*) cf "(a) the Next still sends a landed card back to in_progress: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  # ONE READING: the refusal's first line says the card landed, as its Next does, and not that the branch is merely missing and is to be checked out.
  case "$out" in *"check it out first"*) cf "(a) the Error line still says the branch is not found and is to be checked out, above a Next that says ${ida} has landed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"Error: "*"already landed"*) : ;; *) cf "(a) the Error line does not say ${ida} has already landed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  # The route as printed: from the move-issue.sh word to the end of its line, in the spelling the unattended profile's allow rules match
  # (`./scripts/move-issue.sh`, never a path to the script's directory).
  cmd="$(printf '%s\n' "$out" | sed -n "s|.*[[:space:]]\(\./scripts/move-issue.sh ${ida} qa_complete .*\)$|\1|p" | head -1)"
  [ -n "$cmd" ] || cf "(a) no ./scripts/move-issue.sh ${ida} qa_complete line to follow in: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  bad="$(_lr_bad_mover_token "$(printf '%s\n' "$out" | awk '/qa_complete --role/ && !f { print; f = 1 }')")"
  [ -z "$bad" ] || cf "(a) the printed move names the mover as '$bad', not ./scripts/move-issue.sh, which the unattended profile does not allow"
  if [ -n "$cmd" ]; then
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK bash -c "$cmd" ) >"$SB_TMP/follow-a.out" 2>&1 </dev/null || rc=$?
    [ "$rc" -eq 0 ] || cf "(a) the printed move failed (exit $rc): $(tr '\n' '|' < "$SB_TMP/follow-a.out" | cut -c1-300)"
    origin_has_path "progress/qa_complete/$ida-killed.md" || cf "(a) after the printed move the card is not in qa_complete/ on the trunk"
  fi
  # (b) control: no squash on the trunk for this card.
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/finish-pr.sh "$idb" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) the control exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"move-issue.sh ${idb} in_progress"*) : ;; *) cf "(b) with nothing landed the send-back route is gone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"--squash"*|*"--landed-at"*) cf "(b) a card with no squash on the trunk is told of one" ;; esac
  case "$out" in *"not found. Pass --branch or check it out first"*) : ;; *) cf "(b) with nothing landed the Error line no longer says the branch is not found: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  # (c) another branch's squash whose title quotes this card's id.
  sbcommit --allow-empty -q -m "[QA] $SB_PREFIX-965: Mentions [x] $idc: in its title (squash-merge feature/$SB_PREFIX-965-other)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the quoting commit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the quoting commit's push failed"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/finish-pr.sh "$idc" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(c) the control exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"move-issue.sh ${idc} in_progress"*) : ;; *) cf "(c) another branch's squash that quotes the id replaced the send-back: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"--squash"*|*"--landed-at"*) cf "(c) another branch's squash that quotes the id is offered as its landing" ;; esac
  # (d) a card landed once and re-cut with the same branch name, its branch gone in both places: the older squash is not this landing.
  sbcommit --allow-empty -q -m "[QA] $idd: Landed once, then re-cut (squash-merge feature/$idd-recut)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) the squash commit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) the squash push failed"
  for t in in_progress dev_complete; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$idd" "$t" --role Dev --note "re-cut: $t" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: (d) the re-cut move into $t/ failed (exit $rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) the pull after the re-cut failed"
  done
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-e" ./scripts/finish-pr.sh "$idd" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(d) the re-cut card exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"--squash"*|*"--landed-at"*) cf "(d) a re-cut card is offered its older squash as its landing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"move-issue.sh ${idd} in_progress"*) : ;; *) cf "(d) the re-cut card is not given the send-back route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MOVE A LANDED CARD IS GIVEN READS ITS VERDICT, AND STILL FINISHES A KILLED LANDING.
#   A squash-form subject on the trunk does not show that finish-pr.sh made the commit, so the three places that find one and print the move ([f7], and
#   finish-pr.sh for a branch still there and for one that is gone) print --squash, never --landed-at, which skips the checks. Each line is run as printed.
#   (u) a plain commit in the squash form, the card's table the template: [f7]'s line is refused by the verdict check, the card stays;
#   (b) a branch squashed by hand, the table the template, the branch still there: the same for finish-pr.sh's line;
#   (g) the same with the branch gone here and on the remote;
#   (o) a filled verdict and a hand squash under a subject that is not finish-pr.sh's: the mover reads no squash there, so the line names none, and it lands;
#   (n) the same with the branch gone here and on the remote: beside the send-back the refusal offers the bare move, and it lands;
#   (s) a killed landing whose verdict cites a line the trunk moved since: [f7]'s line is refused, the table is corrected through register-commit.sh as the
#       refusal says, and the same line then lands the card, with its checks recorded as run and the revision in its Activity entry.
# =============================================================================
case_the_move_printed_for_a_landed_card_reads_its_verdict_and_still_finishes_a_killed_landing() {
  cf_reset
  local L="the move [f7] and finish-pr.sh print for a card whose squash is on the trunk is refused where no verdict was filed (u, b, g), lands a reviewed card squashed under another subject (o, n), and lands a killed landing whose stale verdict is corrected as the refusal says (s)"
  make_sandbox
  local p="$SB_PREFIX" row id slug out rc cmd sha f
  local idu="$p-971" idb="$p-972" idg="$p-973" ids="$p-974" ido="$p-976" idn="$p-977"
  for row in "$idu docs" "$idb byhand" "$idg gone" "$ids stale" "$ido other" "$idn othergone"; do
    id="${row% *}"; slug="${row#* }"
    seed_issue dev_complete "$id" "$slug" chore "Landed $slug" "feature/$id-$slug"
    f="$SB_WORK/progress/dev_complete/$id-$slug.md"
    if [ "$id" = "$ids" ]; then
      KIT_ROW="| AC1 | PASS | file:line | LP-$ids.txt:1 \"a real change\" |" perl -i -pe 's/^\| AC1 \| PASS \|.*$/$ENV{KIT_ROW}/' "$f"
      grep -qF "LP-$ids.txt:1" "$f" || _fixture_die "${FUNCNAME[0]}: (s) the pointer was not planted"
    elif [ "$id" != "$ido" ] && [ "$id" != "$idn" ]; then _mvq_template_table "$f"; fi
  done
  publish_sandbox
  sbcommit --allow-empty -q -m "[PM] $idu: a note on the docs (squash-merge feature/anything)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (u) the commit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (u) the push failed"
  for row in "$idb byhand" "$idg gone" "$ids stale"; do
    id="${row% *}"; slug="${row#* }"
    seed_branch "$id" "$slug" "LP-$id.txt"
    git -C "$SB_WORK" merge --squash "feature/$id-$slug" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash of $id failed"
    sbcommit -q -m "[QA] $id: Landed $slug (squash-merge feature/$id-$slug)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash commit of $id failed"
    git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the push of $id failed"
    [ "$id" != "$ids" ] || sha="$(git -C "$SB_WORK" rev-parse HEAD)"
    [ "$id" != "$idb" ] || continue
    git -C "$SB_WORK" branch -q -D "feature/$id-$slug" >/dev/null 2>&1
    git -C "$SB_WORK" push -q origin --delete "feature/$id-$slug" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the delete of $id's branch failed"
  done
  for row in "$ido other" "$idn othergone"; do
    id="${row% *}"; slug="${row#* }"
    seed_branch "$id" "$slug" "LP-$id.txt"
    git -C "$SB_WORK" merge --squash "feature/$id-$slug" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash of $id failed"
    sbcommit -q -m "Landed $slug (#12)" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the squash commit of $id failed"
    git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the push of $id failed"
  done
  git -C "$SB_WORK" branch -q -D "feature/$idn-othergone" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin --delete "feature/$idn-othergone" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (n) the delete of the branch failed"
  # (s) the trunk moves the line the verdict cites, after the landing
  printf 'a line above\na real change\n' > "$SB_WORK/LP-$ids.txt"
  sbcommit -q -a -m "[Dev] $p-975: a line above" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (s) the trunk edit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (s) the trunk edit's push failed"
  _lr_follow() {  # <row> <id> <text that prints the move> — run the printed move as printed; sets cmd and rc, its output in $SB_TMP/lp-<row>.out
    cmd="$(printf '%s\n' "$3" | sed -n "s|.*[[:space:]]\(\./scripts/move-issue.sh $2 qa_complete .*\)$|\1|p" | sed -n 1p)"
    [ -n "$cmd" ] || { cf "($1) no ./scripts/move-issue.sh $2 qa_complete line to follow in: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-500)"; rc=99; return; }
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-lp-$1" bash -c "$cmd" ) > "$SB_TMP/lp-$1.out" 2>&1 </dev/null || rc=$?
  }
  _lr_refused() {  # <row> <id> <slug> <rule>
    [ "$rc" -eq 1 ] || cf "($1) the printed move exited $rc, not the verdict check's refusal: $cmd: $(tail -4 "$SB_TMP/lp-$1.out" 2>/dev/null | tr '\n' '|' | cut -c1-300)"
    grep -F "refusal=$4" "$SB_TMP/rec-lp-$1"/*.tsv >/dev/null 2>&1 || cf "($1) no record carries refusal=$4: $(tail -6 "$SB_TMP/lp-$1.out" 2>/dev/null | tr '\n' '|' | cut -c1-400)"
    origin_has_path "progress/dev_complete/$2-$3.md" || cf "($1) the card left dev_complete/ through the printed move"
  }
  out="$(cb_run)"
  _lr_follow u "$idu" "$out"; _lr_refused u "$idu" docs qa-verdict-evidence-missing
  _lr_follow s "$ids" "$out"; _lr_refused s "$ids" stale qa-verdict-quote-not-found
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$idb" 2>&1 )"
  _lr_follow b "$idb" "$out"; _lr_refused b "$idb" byhand qa-verdict-evidence-missing
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$idg" 2>&1 )"
  _lr_follow g "$idg" "$out"; _lr_refused g "$idg" gone qa-verdict-evidence-missing
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$ido" 2>&1 )"
  _lr_follow o "$ido" "$out"
  [ "$rc" -eq 0 ] || cf "(o) the printed move exited $rc: $cmd: $(tail -4 "$SB_TMP/lp-o.out" 2>/dev/null | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ido-other.md" || cf "(o) the reviewed card is not in qa_complete/ after the printed move"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$idn" 2>&1 )"
  _lr_follow n "$idn" "$out"
  [ "$rc" -eq 0 ] || cf "(n) the printed move exited $rc: $cmd: $(tail -4 "$SB_TMP/lp-n.out" 2>/dev/null | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idn-othergone.md" || cf "(n) the reviewed card is not in qa_complete/ after the printed move"
  # (s) the way the refusal names: the pointer corrected, the card committed by register-commit.sh, the same command again
  f="progress/dev_complete/$ids-stale.md"
  perl -i -pe 's/\.txt:1 "/.txt:2 "/' "$SB_WORK/$f"
  ( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role QA --message "$ids: the verdict's pointer read again" "$f" ) > "$SB_TMP/lp-rc.out" 2>&1 </dev/null \
    || cf "(s) register-commit.sh did not take the corrected table: $(tail -4 "$SB_TMP/lp-rc.out" | tr '\n' '|' | cut -c1-300)"
  _lr_follow s2 "$ids" "$(cb_run)"
  [ "$rc" -eq 0 ] || cf "(s) the same move after the correction exited $rc: $(tail -6 "$SB_TMP/lp-s2.out" 2>/dev/null | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$ids-stale.md" || cf "(s) the killed landing's card is not in qa_complete/"
  grep -F 'qa_check=verdict-checked' "$SB_TMP/rec-lp-s2"/*.tsv 2>/dev/null | grep -F "landed_at=chosen:${sha:0:12}" >/dev/null \
    || cf "(s) the record does not say the checks ran and name the squash: $(cat "$SB_TMP/rec-lp-s2"/*.tsv 2>/dev/null | cut -c1-300)"
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$ids-stale.md" 2>/dev/null | grep -F 'qa_complete: ' | grep -F '(verdict read at ' >/dev/null \
    || cf "(s) the Activity entry does not name the revision the verdict was read at"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SQUASH CONFLICT HANDS THE BRANCH BACK TO ITS DEV; IT DOES NOT SEND QA INTO THE BOARD WORKTREE.
#   A merge by hand in the kanban worktree, pushed to the trunk, is a merge no gate read, in a worktree the contract says is no workspace, and
#   QA does not rewrite a branch it reviewed: the branch goes back to its Dev.
#   (a) a branch that conflicts with the trunk: refused as squash-conflict; the Next names the Dev's rebase on the trunk and the re-run of finish-pr.sh,
#       and names no `.kanban-wt` merge, commit or push; nothing reached the trunk;
#   (b) the route as printed, with the Dev's part played (the move back to in_progress, the rebase resolved, the push, the move to dev_complete),
#       then the re-run: the branch lands.
# =============================================================================
case_finish_pr_squash_conflict_hands_the_branch_back_to_its_dev() {
  cf_reset
  local L="finish-pr.sh's squash-conflict Next hands the branch back to its Dev to rebase on the trunk and names the re-run, with no kanban-worktree merge, commit or push; the printed route, followed, lands the branch"
  make_sandbox
  local id="$SB_PREFIX-963" br out rc mvback handback rebase nxt devline park bad
  seed_issue dev_complete "$id" clash chore "A squash conflict" "feature/$id-clash"
  publish_sandbox
  seed_branch "$id" clash "conf-$id.txt"   # the branch adds conf-$id.txt ("a real change")
  br="feature/$id-clash"
  printf 'trunk side\n' > "$SB_WORK/conf-$id.txt"   # the trunk adds the same path with other content after the branch was cut
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] $id: the trunk edit" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  # THE DRY-RUN PLAN READS THE CONFLICT: the plan of a branch the real run would refuse is not a green one (nothing is changed either way).
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc=$?
  case "$out" in *"Conflict check: not run"*) : ;; *"Conflict check: WARNING"*"squash-conflict"*"conf-$id.txt"*) : ;; *) cf "(a0) the --dry-run Plan of a branch that conflicts with the trunk does not say so (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"Conflict check: "*) : ;; *) cf "(a0) the --dry-run Plan carries no conflict check line at all: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) the conflicting landing exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=squash-conflict' "$SB_TMP/rec-c"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=squash-conflict: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  nxt="$(printf '%s\n' "$out" | awk '/^Next:/{b=""} {b=b $0 "\n"} END{printf "%s", b}')"   # from the refusal's own Next: line (an earlier notice carries one too)
  case "$nxt" in *"Dev"*) : ;; *) cf "(a) the Next does not hand the branch to its Dev: $(printf '%s' "$nxt" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$nxt" in *"git rebase origin/$SB_TRUNK"*) : ;; *) cf "(a) the Next does not name the rebase on origin/$SB_TRUNK: $(printf '%s' "$nxt" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$nxt" in *"where the code or a document changed, commits its verdict again:  ./scripts/finish-pr.sh ${id}"*) : ;; *) cf "(a) the Next does not name the new verdict and the re-run of finish-pr.sh ${id}" ;; esac
  case "$nxt" in *".kanban-wt"*|*"merge --squash"*|*"HEAD:${SB_TRUNK}"*|*"git -C '"*) cf "(a) the Next still names the kanban-worktree merge or push: $(printf '%s' "$nxt" | tr '\n' '|' | cut -c1-500)" ;; esac
  # THE ORDER the Dev step prints: the force push is the operator's act (the profile denies it), so an unattended Dev files the ask, PARKS the card in blocked/ with a note naming the question (dev.md
  # § Getting blocked, step 1: a card left in in_progress with no note is one nobody is woken for) and carries on; the card goes on to dev_complete only once the push has landed, or QA would re-run against the old remote tip.
  devline="$(printf '%s\n' "$nxt" | grep -E '^ *Dev: ' | head -1)"
  case "$devline" in *"--force-with-lease"*"operator's act"*"./scripts/ask.sh"*"move-issue.sh ${id} blocked --role Dev --note"*"carry on"*"push has landed"*"${id} to dev_complete"*) : ;; *) cf "(a) the Dev step does not say, in this order, that the force push is the operator's act, that the Dev files the ask and parks ${id} in blocked/ with a --note, carries on, and moves it to dev_complete once the push has landed: $(printf '%s' "$devline" | cut -c1-600)" ;; esac
  case "$devline" in *"in in_progress"*) cf "(a) the Dev step leaves ${id} in in_progress while it waits on the operator's act" ;; esac
  origin_has_path "conf-$id.txt" && [ "$(git -C "$SB_WORK" show "origin/$SB_TRUNK:conf-$id.txt")" = "trunk side" ] || cf "(a) the trunk's copy changed although the landing was refused"
  # (b) the route as printed. The send-back, then the Dev's rebase (conflict resolved), push and hand-off, then the re-run.
  # THE SPELLING the unattended profile's allow rules match: the hand-back reads `./scripts/move-issue.sh`, never a path to the script's directory.
  handback="$(printf '%s\n' "$nxt" | grep -F 'in_progress --role' | head -1)"
  mvback="$(printf '%s\n' "$nxt" | sed -n "s|.*[[:space:]]\(\./scripts/move-issue.sh ${id} in_progress .*\)$|\1|p" | head -1)"
  [ -n "$mvback" ] || cf "(b) no ./scripts/move-issue.sh ${id} in_progress line to follow in the Next: $(printf '%s' "$handback" | cut -c1-300)"
  bad="$(_lr_bad_mover_token "$handback")"
  [ -z "$bad" ] || cf "(b) the send-back names the mover as '$bad', not ./scripts/move-issue.sh, which the unattended profile does not allow: $(printf '%s' "$handback" | cut -c1-300)"
  if [ -n "$mvback" ]; then
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK bash -c "$mvback" ) >"$SB_TMP/follow-c1.out" 2>&1 </dev/null || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) the printed send-back failed (exit $rc): $(tr '\n' '|' < "$SB_TMP/follow-c1.out" | cut -c1-300)"
  fi
  park="$(printf '%s\n' "$devline" | sed -n "s|.*(\(\./scripts/move-issue.sh ${id} blocked --role Dev --note \"[^\"]*\"\)).*|\1|p" | head -1)"
  [ -n "$park" ] || cf "(b) no parenthesised move-issue.sh ${id} blocked line to follow in the Dev step"
  if [ -n "$park" ]; then
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK bash -c "$park" ) >"$SB_TMP/follow-c2.out" 2>&1 </dev/null || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) the printed park of the card in blocked/ failed (exit $rc): $(tr '\n' '|' < "$SB_TMP/follow-c2.out" | cut -c1-300)"
  fi
  rebase="$(printf '%s\n' "$nxt" | sed -n "s|^ *\(git fetch origin && git rebase origin/$SB_TRUNK .*\)\$|\1|p" | head -1)"
  [ -n "$rebase" ] || cf "(b) no 'git fetch origin && git rebase origin/$SB_TRUNK …' line to follow in the Next"
  if [ -n "$rebase" ]; then
    ( cd "$SB_WORK" && env -u MSG_OK GIT_EDITOR=true bash -c "$rebase" ) >/dev/null 2>&1 </dev/null || :   # stops on the conflict, as a Dev meets it
    printf 'both\n' > "$SB_WORK/conf-$id.txt"
    git -C "$SB_WORK" add "conf-$id.txt" >/dev/null 2>&1
    MSG_OK=1 GIT_EDITOR=true git -C "$SB_WORK" rebase --continue >/dev/null 2>&1 || cf "(b) the Dev's rebase did not finish after the conflict was resolved"
    git -C "$SB_WORK" push -q --force-with-lease origin "$br" >/dev/null 2>&1 || cf "(b) the Dev could not push the rebased branch"
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
    ( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" dev_complete --role Dev --note "rebased" ) >/dev/null 2>&1 || cf "(b) the Dev's hand-off to dev_complete failed"
    rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc=$?
    case "$out" in *"Conflict check: WARNING"*) cf "(b) the --dry-run Plan of the rebased branch still warns of a conflict: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
    rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) the re-run after the rebase exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
    origin_has_path "progress/qa_complete/$id-clash.md" || cf "(b) the card is not in qa_complete/ after the re-run"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh WARNS, AND REFUSES NOTHING NEW, WHEN THE LOCAL BRANCH AND ITS FETCHED REMOTE-TRACKING TIP DIFFER.
#   The landing reads and merges the LOCAL branch only. A QA in a separate clone holds the Dev's force-push as a remote-tracking ref alone, so its stale local
#   branch lands unannounced. One helper (lib/branch-rev.sh: kit_branch_remote_drift) says so once, after the branch resolves, ahead of every check that reads it.
#   (a) CONTROL: the local branch is the fetched tip: no warning, and the --dry-run exits as the others below do;
#   (b) the local branch is BEHIND the fetched tip (the Dev pushed on): the warning names the branch, both short shas and BEHIND; the exit status is the control's;
#   (c) the local branch is AHEAD (commits not pushed): the warning says AHEAD; (d) the two DIVERGED (a force-push): the warning says DIVERGED;
#   (e) the helper alone: silent for a branch with no remote-tracking ref, for one that agrees, and for `n/a`; it is a function the library defines.
# RED FIRST: fails on a tree whose finish-pr.sh and lib/branch-rev.sh carry no such helper (rows b, c, d: no "Warning: local branch" line; row e: no such function).
# =============================================================================
case_finish_pr_warns_when_the_local_branch_and_its_fetched_remote_tip_differ() {
  cf_reset
  local L="finish-pr.sh warns once (naming the branch, both short shas and which side is ahead) when the local branch and its fetched remote-tracking tip differ, behind, ahead or diverged, with the same exit status as when they agree and no warning when they agree; the helper is silent for an absent remote ref, an agreeing one and n/a"
  make_sandbox
  local id="$SB_PREFIX-967" br out rc rc0 old lib="$REAL_SCRIPTS/lib/branch-rev.sh"
  seed_issue dev_complete "$id" drift chore "A drifted branch" "feature/$id-drift"
  publish_sandbox
  seed_branch "$id" drift "DR-$id.txt"
  br="feature/$id-drift"
  old="$(git -C "$SB_WORK" rev-parse "refs/heads/$br")"
  # (a) the control.
  rc0=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc0=$?
  case "$out" in *"Warning: local branch '${br}'"*) cf "(a) a local branch that is the fetched tip drew the drift warning: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  # (b) the Dev pushed on; this clone's local branch stayed (the shape of a QA's stale local branch).
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1
  echo "dev pushed on" > "$SB_WORK/DR2-$id.txt"; git -C "$SB_WORK" add "DR2-$id.txt" >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: pushed on" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the Dev's push failed"
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" branch -q -f "$br" "$old" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not put the local branch back"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc=$?
  case "$out" in *"Warning: local branch '${br}' is at ${old:0:9}, but origin/${br} (as last fetched) is at "*"BEHIND"*) : ;; *) cf "(b) no BEHIND warning for a local branch behind the fetched tip (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$rc" -eq "$rc0" ] || cf "(b) the warning changed the exit status: $rc, the control's was $rc0"
  [ "$(printf '%s\n' "$out" | grep -c 'Warning: local branch')" -le 1 ] || cf "(b) the drift was warned of more than once"
  # (c) ahead: the local branch carries a commit the remote does not.
  git -C "$SB_WORK" branch -q -f "$br" "origin/$br" >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1
  echo "local only" > "$SB_WORK/DR3-$id.txt"; git -C "$SB_WORK" add "DR3-$id.txt" >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: not pushed" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc=$?
  case "$out" in *"Warning: local branch '${br}'"*"AHEAD"*) : ;; *) cf "(c) no AHEAD warning for a local branch with unpushed commits (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$rc" -eq "$rc0" ] || cf "(c) the warning changed the exit status: $rc, the control's was $rc0"
  # (d) diverged: the local branch and the fetched tip each hold a commit the other lacks.
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1
  git -C "$SB_WORK" reset -q --hard "$old" >/dev/null 2>&1
  echo "other side" > "$SB_WORK/DR4-$id.txt"; git -C "$SB_WORK" add "DR4-$id.txt" >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: the other side" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )" || rc=$?
  case "$out" in *"Warning: local branch '${br}'"*"DIVERGED"*) : ;; *) cf "(d) no DIVERGED warning for a local branch and a fetched tip that parted (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$rc" -eq "$rc0" ] || cf "(d) the warning changed the exit status: $rc, the control's was $rc0"
  # (e) the helper alone.
  if ( . "$lib" && declare -F kit_branch_remote_drift >/dev/null ); then
    out="$( . "$lib"; kit_branch_remote_drift "$SB_WORK" "$SB_TRUNK" nowhere; kit_branch_remote_drift "$SB_WORK" "$SB_TRUNK" origin; kit_branch_remote_drift "$SB_WORK" n/a origin; kit_branch_remote_drift "$SB_WORK" no-such-branch origin )"
    [ -z "$out" ] || cf "(e) the helper printed for an absent remote ref, an agreeing one, n/a or an absent branch: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  else
    cf "(e) scripts/lib/branch-rev.sh defines no kit_branch_remote_drift"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SUCCESSOR WITH NO MEMORY OF THE FAILED OP GETS OUT OF A COMMIT STRANDED IN THE BOARD WORKTREE.
#   After a push the remote refused, each move commits in the board worktree and exits 1; the next op refuses until the commits are published or discarded.
#   A session that saw no failed op has no "Commits that did NOT land" list to name, so the refusal reads each commit's content and, when every one is a
#   plain board move, prints the replay. These commits carry no record line (the case removes it): a commit an op recorded is published by the next sync instead,
#   which the case after this one covers.
#   (a) two moves stranded by a remote that was down, the remote back, a successor's op refused: the Next prints a replay (the discard, then each move through
#       the mover, oldest first); run as printed, both cards reach the trunk through the mover and the successor's own op then works;
#   (b) a stranded move beside a commit made by hand: no replay is printed (the discard would lose the hand commit), the ask is still there;
#   (c) a card's real move plus one more changed file, under the move's own subject: no replay either, whatever its subject says;
#   (d) a move into a column whose name is not a plain name (it would be printed into a command): no replay block and no replayed move.
# =============================================================================
_strand_move() {  # <id> — a move whose push fails: the remote is pointed at nothing, the move commits in the board worktree and exits 1
  local url
  url="$(git -C "$SB_WORK" remote get-url origin)"
  git -C "$SB_WORK" remote set-url origin "file://$SB_TMP/gone-$RANDOM.git" >/dev/null 2>&1
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$1" in_progress --role Dev --note "start $1" ) >/dev/null 2>&1 \
    && _fixture_die "_strand_move: the move of $1 with the remote gone exited 0, so no commit is stranded"
  git -C "$SB_WORK" remote set-url origin "$url" >/dev/null 2>&1
}
case_a_successor_gets_out_of_a_commit_stranded_in_the_board_worktree_by_replaying_it() {
  cf_reset
  local L="a successor's op refused over board-worktree commits that are plain moves is told to discard them and replay each through the mover, oldest first; run as printed it lands both and the successor's op works; a hand commit, or a commit that changed more than a move does, gets no replay"
  make_sandbox
  local p="$SB_PREFIX" out rc wt replay line n
  seed_issue todo "$p-971" sandbox chore "Stranded one"
  seed_issue todo "$p-972" "$GQ_E" chore "Stranded two, a card whose name git would quote"
  seed_issue todo "$p-973" sandbox chore "Successor's own"
  seed_issue todo "$p-974" sandbox chore "Stranded with a hand commit"
  seed_issue todo "$p-975" sandbox chore "Edited"
  seed_issue todo "$p-976" sandbox chore "Unsafe column"
  publish_sandbox
  wt="$SB_WORK/.kanban-wt"
  ( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" in_progress --role Dev --note warm ) >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: the warm-up move failed"
  [ -d "$wt" ] || _fixture_die "${FUNCNAME[0]}: no board worktree after the warm-up move"
  _strand_move "$p-971"
  _strand_move "$p-972"
  # A successor whose worktree holds no record of them (they were made by a kit that wrote none, or the record is gone): the refusal and its replay are what is left.
  rm -f "$(git -C "$wt" rev-parse --absolute-git-dir)/kit-pending"
  [ "$(git -C "$wt" log "origin/$SB_TRUNK..HEAD" --format=%s | wc -l | tr -d ' ')" = 2 ] || _fixture_die "${FUNCNAME[0]}: the board worktree does not hold the two stranded commits"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" dev_complete --role Dev --note "successor" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(control) the successor's op exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(control) the unpushed-commit refusal did not fire: $(printf '%s' "$out" | tail -4 | tr '\n' '|')"
  # (a) the replay block: the lines under the sentence that names it, as printed.
  replay="$(printf '%s\n' "$out" | awk '/replay them through the mover/{on=1; next} on && /^        (git -C|\.\/scripts\/move-issue\.sh) /{sub(/^ +/, ""); print; next} on{exit}')"
  [ -n "$replay" ] || cf "(a) the refusal prints no replay route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)"
  # The discard in it is the operator's act, as the Next: above it says; the sentence names who does it.
  printf '%s\n' "$out" | grep -F 'The operator may discard them and replay them through the mover' >/dev/null \
    || cf "(a) the replay route does not name the discard as the operator's: $(printf '%s' "$out" | grep -F 'replay them through the mover' | cut -c1-300)"
  if [ -n "$replay" ]; then
    n="$(printf '%s\n' "$replay" | wc -l | tr -d ' ')"
    [ "$n" = 3 ] || cf "(a) the replay is $n lines, not the discard and two moves: $replay"
    case "$(printf '%s\n' "$replay" | sed -n 1p)" in "git -C '"*"' reset --hard origin/$SB_TRUNK") : ;; *) cf "(a) the replay does not start with the discard: $replay" ;; esac
    case "$(printf '%s\n' "$replay" | sed -n 2p)" in *"$p-971 in_progress --role Dev --note 'start $p-971'") : ;; *) cf "(a) the first replayed move is not ${p}-971's, oldest first: $replay" ;; esac
    case "$(printf '%s\n' "$replay" | sed -n 3p)" in *"$p-972 in_progress --role Dev --note 'start $p-972'") : ;; *) cf "(a) the second replayed move is not ${p}-972's: $replay" ;; esac
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      rc=0; ( cd "$SB_WORK" && env -u MSG_OK bash -c "$line" ) >"$SB_TMP/replay.out" 2>&1 </dev/null || rc=$?
      [ "$rc" -eq 0 ] || cf "(a) the printed line failed (exit $rc): $line :: $(tr '\n' '|' < "$SB_TMP/replay.out" | cut -c1-300)"
    done <<< "$replay"
    origin_has_path "progress/in_progress/$p-971-sandbox.md" || cf "(a) ${p}-971 did not reach the trunk in in_progress/"
    origin_has_path "progress/in_progress/$p-972-$GQ_E.md" || cf "(a) ${p}-972 did not reach the trunk in in_progress/"
    [ -z "$(git -C "$wt" log "origin/$SB_TRUNK..HEAD" --format=%s)" ] || cf "(a) the board worktree still holds unpublished commits after the replay"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" dev_complete --role Dev --note "successor" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(a) the successor's own op still fails after the replay (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  fi
  # (b) a stranded move beside a hand commit.
  _strand_move "$p-974"
  MSG_OK=1 git -C "$wt" commit -q --allow-empty -m "[Dev] my own unpushed work" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the hand commit"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" in_progress --role Dev --note "again" 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(b) (premise) the unpushed-commit refusal did not fire"
  printf '%s\n' "$out" | grep -F 'replay them through the mover' >/dev/null && cf "(b) a replay is offered over a hand commit, which the discard would lose"
  printf '%s\n' "$out" | grep -F 'ask.sh' >/dev/null || cf "(b) the ask is gone from the refusal"
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  # (c) a card's real move under its own subject, plus one more changed file.
  git -C "$wt" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  mkdir -p "$wt/progress/in_progress"
  git -C "$wt" mv "progress/todo/$p-975-sandbox.md" "progress/in_progress/$p-975-sandbox.md" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not move ${p}-975 in the board worktree"
  printf -- '- %s [Dev] → in_progress: start %s\n' "$(date +%Y-%m-%d)" "$p-975" >> "$wt/progress/in_progress/$p-975-sandbox.md"
  printf 'smuggled\n' > "$wt/smuggled.txt"
  git -C "$wt" add -A >/dev/null 2>&1
  MSG_OK=1 git -C "$wt" commit -q -m "[Dev] $p-975 → in_progress: start $p-975" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the move-plus-file commit"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" in_progress --role Dev --note "again" 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(c) (premise) the unpushed-commit refusal did not fire"
  printf '%s\n' "$out" | grep -F 'replay them through the mover' >/dev/null && cf "(c) a replay is offered for a move that also changed another file"
  # (d) a move into a column whose name carries shell syntax.
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  mkdir -p "$wt/progress/x;y"
  git -C "$wt" mv "progress/todo/$p-976-sandbox.md" "progress/x;y/$p-976-sandbox.md" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not move ${p}-976 in the board worktree"
  printf -- '- %s [Dev] → x;y: hi\n' "$(date +%Y-%m-%d)" >> "$wt/progress/x;y/$p-976-sandbox.md"
  git -C "$wt" add -A >/dev/null 2>&1
  MSG_OK=1 git -C "$wt" commit -q -m "[Dev] $p-976 → x;y: hi" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the unsafe-column commit"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$p-973" in_progress --role Dev --note "again" 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(d) (premise) the unpushed-commit refusal did not fire"
  printf '%s\n' "$out" | grep -F 'replay them through the mover' >/dev/null && cf "(d) a replay is offered for a column that is not a plain name"
  printf '%s\n' "$out" | grep -E '^ +\./scripts/move-issue\.sh' >/dev/null && cf "(d) a replay line is printed for a column that is not a plain name"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SUCCESSOR'S SYNC PUBLISHES WHAT AN EARLIER OP RECORDED AND LEFT IN THE BOARD WORKTREE, AND NOTHING ELSE.
#   Every board op that commits writes one line to the record in the board worktree's own git directory; its sync, finding commits past the trunk,
#   publishes them itself when every one of them is a commit a record line names, and keeps the refusal for anything else. It never discards.
#   (a) two kinds of strand that no replay covers: a move carrying --set-pr (it also edits the card), a landing through register-commit.sh, and a squash
#       commit finish-pr.sh made: each left by a push the remote refused; the next op's sync publishes it, the op goes on, and the record is empty;
#   (b) a move stranded offline, then the remote back: the same, the record line naming the commit and the op;
#   (c) CONTROL: a commit made by hand under a move's own subject, no record line: refused as before, nothing published, the commit kept;
#   (d) CONTROL: a record line naming a commit the worktree does not hold: ignored and struck, the op goes on;
#   (e) CONTROL: a recorded commit beside a hand commit: refused, and the recorded one is not published either;
#   (f) CONTROL: a recorded commit whose rebase onto a moved trunk conflicts: refused with the commit kept, no rebase left open, nothing published;
#   (g) an offline op given --discard-dirty over a staged leftover discards it: no commit holds it and no later sync publishes it;
#   (h) a publish whose retry rebased the commit and was then refused leaves the commit as it was found, the record still naming it;
#   (i) CONTROL: a record line made for another trunk is not published;
#   (j) an op whose own push lost a race and whose retry was refused leaves the commit it recorded, and the next op publishes it.
# =============================================================================
_ks_shim() {  # <bindir> — a git that refuses a push of HEAD while $KS_DOWN exists, in the words of a remote that cannot be reached; while $KS_RACE exists, the first such push loses to a commit another clone lands first and the remote is down after it; every other call goes to the real git
  rm -rf "$1"; mkdir -p "$1"
  cat > "$1/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *" push "*"HEAD:"*)
    if [ -e "$KS_RACE" ]; then
      rm -f "$KS_RACE"
      ( cd "$KS_OTHER" && "$KS_REAL" fetch -q origin && "$KS_REAL" reset -q --hard "origin/$KS_TRUNK" && echo race > "ks-race-$$.txt" \
          && "$KS_REAL" add "ks-race-$$.txt" && MSG_OK=1 "$KS_REAL" commit -q --no-verify -m "[Dev] raced ahead" && "$KS_REAL" push -q origin "HEAD:$KS_TRUNK" ) >/dev/null 2>&1
      : > "$KS_DOWN"
    elif [ -e "$KS_DOWN" ]; then
      echo "fatal: unable to access 'origin': Connection refused" >&2
      exit 1
    fi ;;
esac
exec "$KS_REAL" "$@"
SHIM
  chmod +x "$1/git"
}
_ks_shimmed() {  # <command…> — the command with the refusing git first on PATH; prints its output
  ( cd "$SB_WORK" && env -u MSG_OK PATH="$KS_BIN:$PATH" KS_DOWN="$KS_DOWN" KS_RACE="$KS_RACE" KS_OTHER="$KS_OTHER" KS_TRUNK="$SB_TRUNK" KS_REAL="$KS_REAL" "$@" 2>&1 )
}
_ks_note() {  # <n> — a successor's op: a note on the warm card, which syncs first and then makes its own commit
  ( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$KS_WARM" --note-only --role Dev --note "successor $1" 2>&1 )
}
_ks_ahead() {  # the number of commits the board worktree holds past origin's trunk as it last fetched it
  git -C "$SB_WORK/.kanban-wt" rev-list --count "origin/$SB_TRUNK..HEAD" 2>/dev/null
}
case_a_successor_publishes_what_an_earlier_op_recorded_and_left_in_the_board_worktree_and_nothing_else() {
  cf_reset
  local L="a successor's sync publishes the commits an earlier op recorded and left in the board worktree (a --set-pr move, a landing, a squash, a move stranded offline) and goes on; a hand commit, a hand commit beside a recorded one, and a recorded commit that conflicts are refused with nothing published and nothing discarded; a record line for a commit the worktree lacks is struck"
  make_sandbox
  local p="$SB_PREFIX" out rc wt rec sha tip other n
  local KS_BIN="$SB_TMP/ks-bin" KS_DOWN="$SB_TMP/ks-down" KS_RACE="$SB_TMP/ks-race" KS_OTHER="$SB_TMP/ks-other2" KS_REAL KS_WARM="$p-981" url
  KS_REAL="$(command -v git)"
  seed_issue todo "$p-981" warm chore "The successor's card"
  seed_issue todo "$p-982" setpr chore "Moved with a pull request"
  seed_issue todo "$p-983" plain chore "Stranded offline"
  seed_issue dev_complete "$p-984" land chore "Squashed" "feature/$p-984-land"
  seed_issue todo "$p-985" hand chore "Beside a hand commit"
  seed_issue todo "$p-986" clash chore "Moved on the trunk meanwhile"
  seed_issue todo "$p-987" raced chore "Rebased by a retry and then refused"
  seed_issue todo "$p-988" other chore "Recorded for another trunk"
  publish_sandbox
  seed_branch "$p-984" land "KS-984.txt"
  ( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$KS_WARM" in_progress --role Dev --note warm ) >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: the warm-up move failed"
  wt="$SB_WORK/.kanban-wt"
  [ -d "$wt" ] || _fixture_die "${FUNCNAME[0]}: no board worktree after the warm-up move"
  rec="$(git -C "$wt" rev-parse --absolute-git-dir)/kit-pending"
  _ks_shim "$KS_BIN"
  : > "$KS_DOWN"
  # (b) a move stranded offline, the remote back.
  _strand_move "$p-983"
  sha="$(git -C "$wt" rev-parse HEAD)"
  { [ -f "$rec" ] && grep -F "$sha" "$rec" | grep -F 'move-issue.sh' >/dev/null; } || cf "(b) (premise) the stranded move left no record line naming its commit and its op: $(cat "$rec" 2>/dev/null | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$(_ks_note b)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the successor's op exited $rc over a commit an earlier op recorded: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'an earlier op of this tool left' >/dev/null || cf "(b) the sync published without saying so: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/in_progress/$p-983-plain.md" || cf "(b) the stranded move did not reach the trunk"
  [ "$(_ks_ahead)" = 0 ] || cf "(b) the board worktree still holds $(_ks_ahead) unpublished commit(s)"
  [ ! -s "$rec" ] || cf "(b) the record still holds lines after both commits are on the trunk: $(tr '\n' '|' < "$rec" | cut -c1-200)"
  # (a1) a move that also edits the card (--set-pr): not a plain move, so no replay covers it.
  rc=0; out="$(_ks_shimmed ./scripts/move-issue.sh "$p-982" in_progress --role Dev --note "pr" --set-pr 'https://example.invalid/pr/982')" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a1) (premise) the move with the push refused exited 0"
  [ "$(_ks_ahead)" = 1 ] || cf "(a1) (premise) the board worktree holds $(_ks_ahead) unpublished commit(s), not the one"
  rc=0; out="$(_ks_note a1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a1) the successor's op exited $rc over a stranded --set-pr move: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/in_progress/$p-982-setpr.md" || cf "(a1) the --set-pr move did not reach the trunk"
  origin_file_contains "progress/in_progress/$p-982-setpr.md" 'pr/982' || cf "(a1) the pull request address the move wrote is not on the trunk"
  [ "$(_ks_ahead)" = 0 ] || cf "(a1) the board worktree still holds unpublished commits"
  # (a2) a landing through register-commit.sh, and the next landing is the successor.
  mkdir -p "$SB_WORK/docs"; printf 'one\n' > "$SB_WORK/docs/ks-1.md"; printf 'two\n' > "$SB_WORK/docs/ks-2.md"
  rc=0; out="$(_ks_shimmed ./scripts/register-commit.sh --role PM --message "ks one" docs/ks-1.md)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a2) (premise) the landing with the push refused exited 0"
  [ "$(_ks_ahead)" = 1 ] || cf "(a2) (premise) the board worktree holds $(_ks_ahead) unpublished commit(s), not the landing's one"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "ks two" docs/ks-2.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a2) the next landing exited $rc over the stranded landing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_has_path "docs/ks-1.md" || cf "(a2) the stranded landing did not reach the trunk"
  origin_has_path "docs/ks-2.md" || cf "(a2) the successor's own landing did not reach the trunk"
  # (a3) the squash commit finish-pr.sh made: published, and the card is still where the landing left it.
  rc=0; out="$(_ks_shimmed env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$p-984")" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a3) (premise) the landing with the push refused exited 0"
  [ "$(_ks_ahead)" = 1 ] || cf "(a3) (premise) the board worktree holds $(_ks_ahead) unpublished commit(s), not the squash"
  rc=0; out="$(_ks_note a3)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a3) the successor's op exited $rc over a stranded squash commit: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_log_has_subject "squash-merge feature/$p-984-land" || cf "(a3) the squash commit did not reach the trunk"
  origin_has_path "progress/dev_complete/$p-984-land.md" || cf "(a3) the publication moved the card: the landing's own steps are not the sync's"
  # (c) a hand commit under a move's own subject, no record line.
  MSG_OK=1 git -C "$wt" commit -q --allow-empty -m "[Dev] $p-985 → in_progress: start $p-985" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the hand commit"
  tip="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")"
  rc=0; out="$(_ks_note c)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(c) the successor's op over a hand commit exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(c) the unpushed-commit refusal did not fire over a hand commit"
  [ "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")" = "$tip" ] || cf "(c) something was published over a hand commit"
  [ "$(_ks_ahead)" = 1 ] || cf "(c) the hand commit was not kept in the board worktree ($(_ks_ahead) ahead)"
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  # (d) a record line for a commit the worktree does not hold.
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' 7777777777777777777777777777777777777777 8888888888888888888888888888888888888888 1 move-issue.sh origin "$SB_TRUNK" 'a commit nobody holds' > "$rec"
  rc=0; out="$(_ks_note d)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the successor's op exited $rc over a record line for an absent commit: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  ! grep -F 7777777777777777777777777777777777777777 "$rec" >/dev/null 2>&1 || cf "(d) the record line for a commit the worktree does not hold was not struck"
  # (e) a recorded commit beside a hand commit: all or nothing.
  _strand_move "$p-985"
  MSG_OK=1 git -C "$wt" commit -q --allow-empty -m "[Dev] my own unpushed work" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the hand commit beside the recorded one"
  tip="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")"
  rc=0; out="$(_ks_note e)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(e) the successor's op over a recorded commit and a hand commit exited $rc, not 1"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(e) the unpushed-commit refusal did not fire"
  [ "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")" = "$tip" ] || cf "(e) the recorded commit was published beside a hand commit"
  [ "$(_ks_ahead)" = 2 ] || cf "(e) the two commits are not both kept ($(_ks_ahead) ahead)"
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  # (f) a recorded commit that conflicts with a move made on the trunk meanwhile.
  _strand_move "$p-986"
  sha="$(git -C "$wt" rev-parse HEAD)"
  other="$SB_TMP/ks-other"
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not clone the origin"
  git -C "$other" config user.email t@sandbox.invalid; git -C "$other" config user.name t
  mkdir -p "$other/progress/dev_complete"
  { git -C "$other" mv "progress/todo/$p-986-clash.md" "progress/dev_complete/$p-986-clash.md" \
      && MSG_OK=1 git -C "$other" commit -q --no-verify -m "[Dev] $p-986 → dev_complete: elsewhere" \
      && git -C "$other" push -q origin "HEAD:$SB_TRUNK"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not move ${p}-986 on the trunk from another clone"
  tip="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")"
  rc=0; out="$(GIT_PUSH_RETRY_SLEEP=0 _ks_note f)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(f) the successor's op over a recorded commit that conflicts exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(f) the unpushed-commit refusal did not fire over a conflicting commit"
  [ "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")" = "$tip" ] || cf "(f) the trunk moved: something was published over a conflict"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$sha" ] || cf "(f) the recorded commit is not where it was left (a rebase or a reset moved it)"
  n="$(git -C "$wt" rev-parse --absolute-git-dir)"
  { [ ! -d "$n/rebase-merge" ] && [ ! -d "$n/rebase-apply" ]; } || cf "(f) a rebase was left open in the board worktree"
  # (g) an offline op given --discard-dirty over a staged leftover: the leftover is discarded, never committed as the op's own and published by a later sync.
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  printf 'leftover\n' > "$wt/leftover.txt"
  git -C "$wt" add leftover.txt >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not stage the leftover"
  url="$(git -C "$SB_WORK" remote get-url origin)"
  git -C "$SB_WORK" remote set-url origin "file://$SB_TMP/gone-$RANDOM.git" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$KS_WARM" --note-only --role Dev --note "offline discard" --discard-dirty 2>&1 )" || rc=$?
  git -C "$SB_WORK" remote set-url origin "$url" >/dev/null 2>&1
  [ "$rc" -ne 0 ] || cf "(g) (premise) the offline op exited 0"
  git -C "$wt" show --name-only --format= HEAD 2>/dev/null | grep -F leftover.txt >/dev/null && cf "(g) the offline op with --discard-dirty committed the leftover it was told to discard"
  rc=0; out="$(_ks_note g)" || rc=$?
  origin_has_path "leftover.txt" && cf "(g) a later sync published the leftover that --discard-dirty was to discard"
  # (h) a publish whose retry rebased the commit and was then refused: the commit is back where it was, and the record still names it.
  _strand_move "$p-987"
  sha="$(git -C "$wt" rev-parse HEAD)"
  git clone --no-local -q "$SB_ORIGIN" "$KS_OTHER" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not clone the origin for the race"
  git -C "$KS_OTHER" config user.email t@sandbox.invalid; git -C "$KS_OTHER" config user.name t
  rm -f "$KS_DOWN"; : > "$KS_RACE"
  rc=0; out="$(GIT_PUSH_RETRY_SLEEP=0 _ks_shimmed ./scripts/move-issue.sh "$KS_WARM" --note-only --role Dev --note "raced")" || rc=$?
  [ ! -e "$KS_RACE" ] || cf "(h) (premise) the race never fired, so the push was not rejected and retried"
  [ "$rc" -eq 1 ] || cf "(h) the successor's op exited $rc, not 1, over a publish its retry could not finish: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$sha" ] || cf "(h) the recorded commit was left rebased: the worktree is not as it was found"
  grep -F "$sha" "$rec" >/dev/null 2>&1 || cf "(h) the record no longer names the commit"
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  # (i) a record line made for another remote or trunk is not this worktree's to publish.
  : > "$KS_DOWN"; rm -f "$KS_RACE"
  _strand_move "$p-988"
  sha="$(git -C "$wt" rev-parse HEAD)"
  awk -F'\t' -v OFS='\t' '{ $6 = "elsewhere"; print }' "$rec" > "$rec.new" && mv -f "$rec.new" "$rec"
  tip="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")"
  rc=0; out="$(_ks_note i)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(i) the successor's op exited $rc, not 1, over a line recorded for another trunk"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(i) the unpushed-commit refusal did not fire"
  [ "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")" = "$tip" ] || cf "(i) a commit recorded for another trunk was published"
  git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  # (j) the op's OWN push loses a race and its retry is refused: the commit it leaves is the one it recorded, so the next op publishes it.
  rm -f "$KS_DOWN"; : > "$KS_RACE"
  rc=0; out="$(GIT_PUSH_RETRY_SLEEP=0 _ks_shimmed ./scripts/move-issue.sh "$KS_WARM" --note-only --role Dev --note "raced own")" || rc=$?
  [ ! -e "$KS_RACE" ] || cf "(j) (premise) the race never fired, so the op's push was not rejected and retried"
  [ "$rc" -ne 0 ] || cf "(j) (premise) the op whose retry was refused exited 0"
  sha="$(git -C "$wt" rev-parse HEAD)"
  grep -F "$sha" "$rec" >/dev/null 2>&1 || cf "(j) the commit the refused op left is not one its record names: its retry's rebase was left in place"
  rm -f "$KS_DOWN"
  rc=0; out="$(_ks_note j)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(j) the next op exited $rc over the commit a refused retry left: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_log_has_subject 'raced own' || cf "(j) the commit of the op whose retry was refused did not reach the trunk"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LANDING CLEARS THE COPIES IT JUST LANDED, AND ITS NOTES PRINT ONLY ROUTES THE UNATTENDED PROFILE ALLOWS.
# The main checkout's copy of each landed path (untracked, staged or edited) is put back to HEAD, or removed where HEAD lacks the path, only when its bytes equal what was
# landed, and the checkout is fast-forwarded; a copy that differs is never touched. Under the unattended profile `rm` and `git restore` are denied, so every command a Note prints
# must match an allow rule of the shipped profile, by the matcher the start-skill case proves (`_up_bash`: a deny rule wins, a compound is allowed only when every part is).
#   (a) a question filed and landed from the checkout: the checkout is at the trunk tip, clean, no Note, and a pull is a no-op;
#   (b) an Answer appended to the now-tracked copy and landed, once edited and once staged: clean at the tip, the answer on the trunk and in the file;
#   (c) a landing from a linked worktree while the main checkout holds a DIFFERENT untracked copy of the path: the main copy survives with its bytes, the pull is
#       refused, every printed command is allowed by the profile, and running the route clears the pull; the worktree's own exact copy, a path its HEAD lacks, is cleared;
#   (d) CONTROL: the matcher says no to `rm`, and yes to the route;
#   (e) a clean filter that drops lines, and a main-checkout copy holding MORE than the landed blob: the copy hashes equal through the filter and is still not what was
#       landed, so it survives;
#   (f) a path holding a quote: the printed route runs as printed;
#   (g) a landed path holding a newline, with an exact copy in the main checkout and an unrelated untracked file named like its first line: nothing is cleared and
#       the unrelated file survives.
# =============================================================================
_lr_printed_routes() {   # the `git checkout …` and `git pull …` commands a landing's Notes print, one a line
  printf '%s\n' "$1" | grep '^Note:' | sed -n -e "s/.*(\(git checkout [^)]*\)).*/\1/p" -e "s/.*clear it with  \(git checkout .*\)  and run  \(git pull --ff-only \. [^ ]*\)  .*/\1\n\2/p"
}
case_a_landing_clears_the_copies_it_landed_and_its_notes_print_only_routes_the_unattended_profile_allows() {
  cf_reset
  local L="a landing clears the main checkout's copy of what it landed when the bytes are equal (untracked, edited or staged), never one that differs, and the routes its Notes print match the shipped unattended profile's allow list"
  local prof="$REAL_REPO_ROOT/.claude/settings.unattended.json.example"
  [ -f "$prof" ] || _fixture_die "${FUNCNAME[0]}: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  make_sandbox
  _ask_fill_pm "$SB_WORK"
  printf '*.flt filter=lossy\n' > "$SB_WORK/.gitattributes"
  git -C "$SB_WORK" config filter.lossy.clean "grep -v '^OUT:'"
  git -C "$SB_WORK" config filter.lossy.smudge cat
  publish_sandbox
  local out rc q rel p n c routes wt="$SB_TMP/side" qn="notes/it's.md"
  # (d) the matcher, before the subject.
  [ "$(_up_bash "$prof" "rm -- 'dev/questions/x.md'")" = allowed ] && cf "(d) the matcher allows the rm the old Note printed"
  [ "$(_up_bash "$prof" "git checkout origin/$SB_TRUNK -- 'dev/questions/x.md'")" = allowed ] || cf "(d) the matcher denies git checkout <remote>/<trunk> -- <path>, which the profile allows"
  [ "$(_up_bash "$prof" "git checkout origin/$SB_TRUNK -- 'x.md' && rm -- 'y.md'")" = allowed ] && cf "(d) the matcher allows a compound with a denied part"
  [ "$(_up_bash "$prof" "git push origin --delete x")" = allowed ] && cf "(d) the matcher lets an allow rule win over a deny rule"
  # (a) a question filed in the checkout and landed from it.
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec1" ./scripts/ask.sh --role Dev "Which of A or B?" --default "A." 2>&1 )" \
    || _fixture_die "${FUNCNAME[0]}: ask.sh refused: $out"
  q="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p')"; rel="dev/questions/${q#*/dev/questions/}"
  [ -f "$SB_WORK/$rel" ] || _fixture_die "${FUNCNAME[0]}: ask.sh wrote no question file at $q"
  [ "$(git -C "$SB_WORK" status --porcelain -- "$rel" | cut -c1-2)" = '??' ] || _fixture_die "${FUNCNAME[0]}: the question file is not untracked, so the premise of (a) is gone"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "question recorded: $rel" "$rel" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_has_path "$rel" || _fixture_die "${FUNCNAME[0]}: the question file did not reach the trunk"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(a) the checkout is not clean after the landing: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|')"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" ] || cf "(a) the checkout is not at the trunk tip"
  printf '%s\n' "$out" | grep '^Note:' >/dev/null && cf "(a) the landing still prints a Note: $(printf '%s' "$out" | grep '^Note:' | tr '\n' '|' | cut -c1-300)"
  rc=0; git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a pull is refused after the landing (exit $rc)"
  # (b) the answer, appended to the now-tracked copy: once edited, once staged.
  for p in edited staged; do
    printf '\n**Answer (2026-12-06, the owner):** %s.\n' "$p" >> "$SB_WORK/$rel"
    [ "$p" = staged ] && git -C "$SB_WORK" add -- "$rel"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role Orchestrator --message "answer recorded: $rel" "$rel" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the $p answer landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    origin_file_contains "$rel" "Answer (2026-12-06, the owner):\*\* $p" || cf "(b) the $p answer did not reach the trunk"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(b) the checkout is not clean after the $p answer landed: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|')"
    grep -F "the owner):** $p." "$SB_WORK/$rel" >/dev/null || cf "(b) the file in the checkout lost the $p answer"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" ] || cf "(b) the checkout is not at the trunk tip after the $p answer"
  done
  # (c) a landing from a linked worktree, the main checkout holding a different untracked copy of the path.
  git -C "$SB_WORK" worktree add -q -b side "$wt" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make a linked worktree"
  mkdir -p "$wt/notes" "$SB_WORK/notes"
  printf 'what the side landed\n' > "$wt/$qn"
  printf 'what only the main checkout holds\n' > "$SB_WORK/$qn"
  rc=0; out="$( cd "$wt" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "side note" "$qn" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the landing from the linked worktree exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_file_contains "$qn" '^what the side landed$' || _fixture_die "${FUNCNAME[0]}: $qn did not reach the trunk"
  [ "$(cat "$SB_WORK/$qn")" = 'what only the main checkout holds' ] || cf "(c) the main checkout's differing copy was changed or removed"
  git -C "$SB_WORK" merge --ff-only "origin/$SB_TRUNK" >/dev/null 2>&1 && cf "(c) (premise) the pull was not refused for the differing copy"
  routes="$(_lr_printed_routes "$out")"
  n=0
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    n=$((n + 1))
    [ "$(_up_bash "$prof" "$c")" = allowed ] || cf "(c) a printed route is not allowed by the shipped profile: $c"
  done <<LR_ROUTES_EOF
$routes
LR_ROUTES_EOF
  [ "$n" -ge 2 ] || cf "(c) (control) the Notes printed $n route(s) to read, not the main checkout's two (its git checkout and its git pull --ff-only): $(printf '%s' "$out" | grep '^Note:' | tr '\n' '|' | cut -c1-400)"
  # the linked worktree's own copy is a path its HEAD lacks holding exactly what it landed: cleared, with a line, never given the checkout route (it would stage it)
  [ ! -e "$wt/$qn" ] || cf "(c) the linked worktree's exact copy of a path its HEAD lacks was not cleared"
  printf '%s\n' "$out" | grep -F "Cleared 'notes/it" >/dev/null || cf "(c) no line names the clearing of the linked worktree's copy: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -E "(rm|git restore|mv|cp) " >/dev/null && cf "(c) a Note still names rm, git restore, mv or cp: $(printf '%s' "$out" | grep -E '(rm|git restore|mv|cp) ' | tr '\n' '|' | cut -c1-300)"
  # (f) the printed routes, run as printed (a path holding a quote is one word), clear the pull.
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    ( cd "$SB_WORK" && eval "$c" ) >/dev/null 2>&1 || cf "(f) a printed route did not run as printed: $c"
  done <<LR_RUN_EOF
$routes
LR_RUN_EOF
  git -C "$SB_WORK" merge --ff-only "origin/$SB_TRUNK" >/dev/null 2>&1 || cf "(f) the pull is still refused after the printed routes"
  # (e) a copy that hashes equal through a clean filter that drops lines, but holds more than was landed, survives the landing: the main checkout's, and the
  # landing checkout's own (a path its HEAD lacks, so the clear the landing script runs on it reads it; only the raw-bytes comparison stops that clear).
  git -C "$wt" fetch -q origin >/dev/null 2>&1; git -C "$wt" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  mkdir -p "$wt/flt" "$SB_WORK/flt"
  printf 'landed line\nOUT: the landing checkout holds this too\n' > "$wt/flt/y.flt"
  printf 'landed line\nOUT: only the main checkout holds this\n' > "$SB_WORK/flt/y.flt"
  [ "$(git -C "$SB_WORK" hash-object -- flt/y.flt)" = "$(git -C "$wt" hash-object -- flt/y.flt)" ] || _fixture_die "${FUNCNAME[0]}: the clean filter did not make the two hash equal, so the premise of (e) is gone"
  rc=0; out="$( cd "$wt" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "filtered note" flt/y.flt 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the filtered landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -F 'OUT: only the main checkout holds this' "$SB_WORK/flt/y.flt" >/dev/null || cf "(e) the main checkout's copy lost the line the clean filter drops: it was cleared though it held more than was landed"
  grep -F 'OUT: the landing checkout holds this too' "$wt/flt/y.flt" >/dev/null || cf "(e) the landing checkout's own copy lost the line the clean filter drops: it was cleared though it held more than was landed"
  printf '%s\n' "$out" | grep -F "Cleared 'flt/y.flt'" >/dev/null && cf "(e) a copy holding more than was landed was named as cleared"
  # (g) a landed path holding a newline (register-commit.sh refuses such a name, so the landing is driven through the library, as the mover would).
  local nl=$'new\nline.md'
  rm -f "$SB_WORK/flt/y.flt"
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" merge -q --ff-only "origin/$SB_TRUNK" >/dev/null 2>&1 \
    || { cf "(g) (premise) the main checkout could not be brought to the tip before (g): $(git -C "$SB_WORK" status --porcelain | tr '\n' '|' | cut -c1-200)"; finish "$L"; teardown; return; }
  printf 'landed with a newline in its name\n' > "$SB_WORK/$nl"
  printf 'an unrelated untracked file\n' > "$SB_WORK/new"
  rc=0; out="$( cd "$SB_WORK" && MSG_OK=1 bash -c '. scripts/lib/kanban-worktree.sh || exit 9
    kwt_resolve; kwt_lock; kwt_bootstrap; kwt_sync
    printf "landed with a newline in its name\n" > "$KWT/$1"; git -C "$KWT" add -- "$1"
    git -C "$KWT" commit -q -m "[PM] newline name"
    kwt_finalize' _ "$nl" 2>&1 )" || rc=$?
  git -C "$SB_WORK" cat-file -e "origin/$SB_TRUNK:$nl" 2>/dev/null || _fixture_die "${FUNCNAME[0]}: the newline-named path did not reach the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(cat "$SB_WORK/new" 2>/dev/null)" = 'an unrelated untracked file' ] || cf "(g) an untracked file named like the first line of a landed path was removed or changed"
  printf '%s\n' "$out" | grep -F 'Cleared' >/dev/null && cf "(g) a copy was cleared although a landed path holds a newline"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - THE CLEAR OF A PATH THE CHECKOUT'S HEAD LACKS NEVER LEAVES A HALF-STATE, NAMES A STAGED COPY WHOSE FILE IS GONE, AND A NOTE SAYS WHOSE CLEAR IT IS.
# kwt__clear_absent_copies removes a copy of a landed path that the checkout's HEAD lacks, when the copy is the landed blob: the index entry (git rm --cached), then the file.
#   (a) the file cannot be removed (its directory is read-only): the entry it just dropped is put back and a line says the copy was left, so the checkout is as it was and
#       register-commit.sh's later Note does not call an exact, untracked copy "not exactly what landed";
#   (b) a staged entry of exactly the landed blob whose file is gone (`AD`) is cleared, with a line, because a pull that does not change the path leaves it behind as a deletion, and a later one that does is refused for it;
#       (b2) CONTROL: a staged entry of ANOTHER blob whose file is gone is left;
#   (c) a landing run from a linked worktree, the main checkout holding exactly what landed and also a local change (so it is left untouched): the Note it prints says the
#       clear of an exact copy is the one in the checkout the landing ran in, not this one's.
# (a) and (b) drive the library function directly, as case (g) above drives kwt_finalize: the landing route stages no such state.
# =============================================================================
case_a_clear_of_a_copy_the_head_lacks_leaves_no_half_state_and_names_a_staged_entry_whose_file_is_gone() {
  cf_reset
  local L="kwt__clear_absent_copies puts back the entry it dropped when the file cannot be removed and says so, clears a staged exact entry whose file is gone (leaving another blob's), and kwt_finalize's Note says the clear of an exact copy is the landing checkout's"
  make_sandbox
  publish_sandbox
  local out rc c wt="$SB_TMP/side-a" wt2="$SB_TMP/side-c" rel stg first tracked probe="$SB_TMP/ro-probe"
  # Row (a) needs a directory this user cannot remove a file from: root can, so the case is skipped there, with its reason.
  mkdir -p "$probe" && : > "$probe/f" && chmod a-w "$probe"; rm -f "$probe/f" 2>/dev/null
  if [ ! -e "$probe/f" ]; then chmod u+w "$probe"; skp "$L" "this user can remove a file from a read-only directory (root, or a filesystem that ignores the mode), so the half-state of row (a) cannot be made"; teardown; return; fi
  chmod u+w "$probe"
  first="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
  mkdir -p "$SB_WORK/ro" "$SB_WORK/notes"
  printf 'landed in a directory the checkout cannot write\n' > "$SB_WORK/ro/seed.md"
  printf 'landed, and named by the ignore rules of the checkout it is cleared from\n' > "$SB_WORK/ro/seed2.ign"
  printf 'landed and then deleted from the checkout\n' > "$SB_WORK/notes/gone.md"
  printf 'landed, and the checkout stages another blob\n' > "$SB_WORK/notes/other.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "four notes" ro/seed.md ro/seed2.ign notes/gone.md notes/other.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the landing exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  c="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
  [ "$c" != "$first" ] || _fixture_die "${FUNCNAME[0]}: the trunk did not move"
  # a checkout whose HEAD lacks the three paths (the commit before), with the states under test
  git -C "$SB_WORK" worktree add -q --detach "$wt" "$first" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the linked worktree at the commit before"
  mkdir -p "$wt/ro" "$wt/notes"
  git -C "$SB_WORK" show "$c:ro/seed.md" > "$wt/ro/seed.md"
  git -C "$SB_WORK" show "$c:ro/seed2.ign" > "$wt/ro/seed2.ign"
  git -C "$SB_WORK" show "$c:notes/gone.md" > "$wt/notes/gone.md"
  printf 'a blob the landing did not write\n' > "$wt/notes/other.md"
  git -C "$wt" add -- ro/seed.md notes/gone.md notes/other.md
  printf '*.ign\n' >> "$wt/.gitignore"; git -C "$wt" add -f -- ro/seed2.ign   # an ignored path, staged with -f: git add refuses it once its entry is dropped
  rm -f "$wt/notes/gone.md" "$wt/notes/other.md"
  [ "$(git -C "$wt" status --porcelain -- notes/gone.md | cut -c1-2)" = 'AD' ] || _fixture_die "${FUNCNAME[0]}: the premise of (b), a staged entry whose file is gone, is not state AD"
  chmod a-w "$wt/ro"
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/kanban-worktree.sh || exit 9; kwt_resolve; kwt__clear_absent_copies "$1" "$2"' _ "$wt" "$c" 2>&1 )"
  chmod u+w "$wt/ro"
  # (a) the file stayed (a read-only directory: skipped when this user can write there anyway)
  if [ -e "$wt/ro/seed.md" ]; then
    stg="$(git -C "$wt" ls-files --stage -- ro/seed.md | awk '{ print $2 }')"
    [ "$stg" = "$(git -C "$SB_WORK" rev-parse "$c:ro/seed.md")" ] || cf "(a) the file could not be removed and its staged entry was dropped anyway (half-state: unstaged, but still there): entry=[$stg]"
    printf '%s\n' "$out" | grep -F "ro/seed.md" | grep -F 'left' >/dev/null || cf "(a) no line says the copy of ro/seed.md was left because it could not be removed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  else
    cf "(a) (control) the read-only directory did not stop the removal, so the half-state was not reached (the file is gone)"
  fi
  # (a2) the same for a path the ignore rules name: its entry must come back too, and the line must not claim it did if it did not
  stg="$(git -C "$wt" ls-files --stage -- ro/seed2.ign | awk '{ print $2 }')"
  [ "$stg" = "$(git -C "$SB_WORK" rev-parse "$c:ro/seed2.ign")" ] || cf "(a2) the entry of an ignored path was not put back (git add refuses such a path): entry=[$stg]"
  printf '%s\n' "$out" | grep -F 'ro/seed2.ign' | grep -F 'staged as it was' >/dev/null || cf "(a2) no line says the ignored path was left staged as it was: $(printf '%s' "$out" | grep -F seed2 | cut -c1-300)"
  # (b) the staged exact entry with no file is cleared, with a line; (b2) another blob's entry is left
  [ -z "$(git -C "$wt" ls-files --stage -- notes/gone.md)" ] || cf "(b) the staged entry of exactly the landed blob, whose file is gone, was not cleared"
  printf '%s\n' "$out" | grep -F "notes/gone.md" >/dev/null || cf "(b) no line names notes/gone.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ -n "$(git -C "$wt" ls-files --stage -- notes/other.md)" ] || cf "(b2) a staged entry of ANOTHER blob was cleared"
  printf '%s\n' "$out" | grep -F "notes/other.md" >/dev/null && cf "(b2) a line names notes/other.md, a staged entry of another blob that was left"
  git -C "$SB_WORK" worktree remove --force "$wt" >/dev/null 2>&1
  # (c) the Note: the main checkout holds exactly what a landing from a linked worktree writes, and a local change, so it is left untouched
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1; git -C "$SB_WORK" merge -q --ff-only "origin/$SB_TRUNK" >/dev/null 2>&1 \
    || { cf "(c) (premise) the main checkout could not be brought to the tip: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|' | cut -c1-200)"; finish "$L"; teardown; return; }
  git -C "$SB_WORK" worktree add -q -b side-c "$wt2" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the second linked worktree"
  rel="notes/exact.md"
  mkdir -p "$wt2/notes" "$SB_WORK/notes"
  printf 'what the linked worktree lands\n' > "$wt2/$rel"
  printf 'what the linked worktree lands\n' > "$SB_WORK/$rel"
  tracked="$(git -C "$SB_WORK" ls-files | grep -v '^scripts/' | head -1)"
  [ -n "$tracked" ] || _fixture_die "${FUNCNAME[0]}: the sandbox tracks no file outside scripts/ to make a local change in"
  printf '\nA local change in the main checkout.\n' >> "$SB_WORK/$tracked"
  rc=0; out="$( cd "$wt2" && env -u MSG_OK ./scripts/register-commit.sh --role Dev --message "exact note" "$rel" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the landing from the second linked worktree exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'main checkout is on' | grep -F 'left untouched' >/dev/null || _fixture_die "${FUNCNAME[0]}: no Note says the main checkout was left untouched, so the premise of (c) is gone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'from the checkout it was run in, not from this one' >/dev/null \
    || cf "(c) the Note says register-commit.sh removes a copy holding exactly what it landed without saying it is the landing checkout's copy it removes, not the main checkout's: $(printf '%s' "$out" | grep -F 'main checkout is on' | cut -c1-500)"
  [ -f "$SB_WORK/$rel" ] || cf "(c) (control) the main checkout's copy was removed although the checkout is dirty and was left untouched"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh PRINTS THE MOVER AS `./scripts/move-issue.sh` WHEREVER A ROUTE NAMES IT.
# The unattended profile's allow rules match the `./scripts/` spelling; a printed path to the script's own directory (quoted or not) is denied, and a seat that copies the
# route verbatim is refused. The squash-conflict hand-back and the two routes that record a landing are held by the cases above and in landing.sh, which read the printed text; the
# routes only a push failure, a killed landing or a failed move print are not reachable by a fixture, so this case reads the script: no line but the one that runs the mover
# names it through the script's directory. (The control is that the running call is still there, so a grep that finds nothing cannot read as a pass.)
# =============================================================================
case_finish_pr_prints_the_mover_as_dot_scripts_wherever_it_names_it() {
  cf_reset
  local L="finish-pr.sh names move-issue.sh through its own directory only where it runs it, never in a printed route"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" bad
  [ -f "$fp" ] || { skp "$L" "finish-pr.sh absent from this tree"; teardown; return; }
  grep -E '^if ! "\$SCRIPT_DIR/move-issue\.sh"' "$fp" >/dev/null || _control_did_not_run "find the line that runs the mover through the script's directory"
  bad="$(grep -nE 'SCRIPT_DIR\}?/move-issue\.sh' "$fp" | grep -vE '^[0-9]+:if ! "\$SCRIPT_DIR/move-issue\.sh"' || true)"
  [ -z "$bad" ] || cf "a printed route names the mover through the script's directory: $(printf '%s' "$bad" | cut -c1-110 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - A CARD THAT STILL CARRIES THE TEMPLATE'S OWN TITLE OR ACCEPTANCE BULLET IS REFUSED AT THE HAND-OFF AND AT THE LANDING.
# The placeholder lint at the move to dev_complete/ only warned, and a card whose `title:` was `"<one-line summary>"` or whose AC bullet was `- [ ] AC1 - from <story id>:
# <statement>` landed on the trunk, into the squash subject and the archive index. The compare is by exact string
# against the lines the trunk's own card templates hold (the title line and the checklist bullets that carry angle-bracket text), so no card that was written can match.
#   (a) move-issue.sh to dev_complete/ refuses a card whose title is the template's: refusal=card-template-placeholder, the card stays in in_progress/;
#   (b) the same for an AC bullet that is the template's;
#   (c) CONTROL: a card with a real title and real bullets moves;
#   (d) finish-pr.sh refuses a card in dev_complete/ that carries the template's AC bullet (a hand-made move), merging nothing;
#   (e) subtask.sh move <slice> dev_complete refuses a slice whose AC bullet is the SUBTASK template's own line, as (b) does a card: the slice stays in in_progress/;
#   (f) CONTROL: a slice with its own bullets moves.
# =============================================================================
case_a_card_with_the_templates_own_title_or_ac_line_is_refused_at_the_move_and_the_landing() {
  cf_reset
  local L="a card whose title or AC bullet is the template's own line is refused (card-template-placeholder) at the move to dev_complete/ and at the landing, and a slice at its move to dev_complete/, leaving the card, the slice and the trunk as they were, and a card or a slice with its own text moves"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  # The sandbox's trunk carries no templates unless the case puts them there; the check compares a card with the TRUNK's templates, so without these it has nothing to compare and rightly says nothing.
  mkdir -p "$SB_WORK/.claude"
  cp -R "$REAL_REPO_ROOT/.claude/templates" "$SB_WORK/.claude/templates" || _fixture_die "${FUNCNAME[0]}: could not copy the templates into the sandbox"
  local a="$SB_PREFIX-141" b="$SB_PREFIX-142" c="$SB_PREFIX-143" d="$SB_PREFIX-144" p="$SB_PREFIX-145" out rc tip0 f
  seed_issue in_progress "$a" title chore '"<one-line summary>"'
  # (e) and (f): two slices of one parent, each in in_progress/. (e)'s AC bullet is the SUBTASK template's own line, read from the template the trunk holds, so the row follows the template.
  seed_issue in_progress "$p" parent chore "A decomposed parent"
  mkdir -p "$SB_WORK/progress/subtasks/$p/in_progress"
  seed_issue "subtasks/$p/in_progress" "$p-s1" unwritten chore "A slice whose criterion is the template's"
  seed_issue "subtasks/$p/in_progress" "$p-s2" written chore "A slice with its own criterion"
  local stl; stl="$(grep -m1 -E '^- \[ \] .*<' "$SB_WORK/.claude/templates/SUBTASK.template.md")" || _fixture_die "${FUNCNAME[0]}: the SUBTASK template holds no placeholder AC bullet"
  f="$SB_WORK/progress/subtasks/$p/in_progress/$p-s1-unwritten.md"
  STL="$stl" LC_ALL=C awk '/^- \[ \] AC1 / { print ENVIRON["STL"]; next } { print }' "$f" > "$f.new" && mv "$f.new" "$f"
  grep -qxF -- "$stl" "$f" || _fixture_die "${FUNCNAME[0]}: (e)'s slice does not carry the SUBTASK template's AC bullet"
  seed_issue in_progress "$b" ac chore "A real title"
  sed -i.bak 's/^- \[ \] AC1 — .*/- [ ] AC1 — from <story id>: <statement>/' "$SB_WORK/progress/in_progress/$b-ac.md" && rm -f "$SB_WORK/progress/in_progress/$b-ac.md.bak"
  seed_issue in_progress "$c" ok chore "A real title and real bullets"
  seed_issue dev_complete "$d" landing chore "A real title" "feature/$d-landing"
  f="$SB_WORK/progress/dev_complete/$d-landing.md"
  sed -i.bak 's/^- \[ \] AC1 — .*/- [ ] AC1 — from <story id>: <statement>/' "$f" && rm -f "$f.bak"
  publish_sandbox
  seed_branch "$d" landing "CHANGE.txt"
  for x in "$a:title" "$b:ac"; do
    out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-${x#*:}" ./scripts/move-issue.sh "${x%%:*}" dev_complete --role Dev --note "ready" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "(${x#*:}) a card carrying the template's own line moved to dev_complete/ (exit 0)"
    grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-${x#*:}"/*.tsv 2>/dev/null || cf "(${x#*:}) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
    origin_has_path "progress/in_progress/${x%%:*}-${x#*:}.md" || cf "(${x#*:}) the card left in_progress/ on a refused move"
  done
  out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$c" dev_complete --role Dev --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a card with its own title and bullets was refused (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  origin_fetch_or_die; tip0="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/finish-pr.sh "$d" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) a card carrying the template's AC bullet was landed (exit 0)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-d"/*.tsv 2>/dev/null || cf "(d) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/dev_complete/$d-landing.md" || cf "(d) the card left dev_complete/ on a refused landing"
  [ "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" = "$tip0" ] || cf "(d) the trunk moved on a refused landing"
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-e" ./scripts/subtask.sh move "$p-s1" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a slice carrying the SUBTASK template's own AC bullet moved to dev_complete/ (exit 0)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-e"/*.tsv 2>/dev/null || cf "(e) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  origin_fetch_or_die
  origin_has_path "progress/subtasks/$p/in_progress/$p-s1-unwritten.md" || cf "(e) the slice left in_progress/ on a refused move"
  out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/subtask.sh move "$p-s2" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(f) a slice with its own criterion was refused (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  origin_fetch_or_die
  origin_has_path "progress/subtasks/$p/dev_complete/$p-s2-written.md" || cf "(f) the slice is not in dev_complete/ on the trunk"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE ROUTE THE PLACEHOLDER REFUSAL PRINTS LEADS TO THE LANDING, AND NOT BACK TO ITS OWN REFUSAL.
# A card minted from the template and moved to in_progress/ with its text unwritten is refused at the move to dev_complete/ (card-template-placeholder), whose Next says to write the
# title and the acceptance lines and land the card. The AC-drift check that runs first read that writing as a changed criterion (forks-ac-changed-uncited), and its own Next asked for
# the placeholder back. A criterion that was only the template's text was never a ruling, so replacing it, and deleting the placeholder criteria the card does not use, is authoring.
#   (a) the move is refused with card-template-placeholder;  (b) the title and AC1 written, AC2 and AC3 deleted, the card landed with register-commit.sh: the same move now lands;
#   (c) CONTROL: a real criterion reworded after the card left todo/, with no citation, is still refused (forks-ac-changed-uncited): the exemption is the placeholder's alone.
# =============================================================================
case_a_card_minted_from_the_template_follows_the_placeholder_refusals_route_to_dev_complete() {
  cf_reset
  local L="a card minted from the template, refused as a placeholder card, then written and landed with register-commit.sh, moves to dev_complete/ (no forks-ac-changed-uncited), and a real criterion reworded without a citation is still refused"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local a="$SB_PREFIX-151" b="$SB_PREFIX-152" out rc card x
  for x in "$a:route" "$b:control"; do
    out="$( cd "$SB_WORK" && ./scripts/new-issue.sh "${x#*:}" --id "${x%%:*}" --prd n/a 2>&1 )" || _fixture_die "${FUNCNAME[0]}: new-issue.sh did not mint ${x%%:*}: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  # (c)'s card is written before it leaves todo/, so its criterion is a real ruling from then on.
  card="$SB_WORK/progress/todo/$b-control.md"
  LC_ALL=C awk '/^title:/ && /</ { print "title: \"A written title\""; next } /^- \[ \] AC1 / && /</ { print "- [ ] AC1 — a written criterion"; next } /^- \[ \] AC[23] / && /</ { next } { print }' "$card" > "$card.new" && mv "$card.new" "$card"
  publish_sandbox
  for x in "$a" "$b"; do
    out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$x" in_progress --role "$SB_ROLE" --note "picked up" 2>&1 )" || _fixture_die "${FUNCNAME[0]}: moving $x to in_progress failed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$a" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a card minted from the template and never written moved to dev_complete/ (exit 0)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-a"/*.tsv 2>/dev/null || cf "(a) the first refusal is not card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  card="$SB_WORK/progress/in_progress/$a-route.md"
  LC_ALL=C awk '/^title:/ && /</ { print "title: \"A written title\""; next } /^- \[ \] AC1 / && /</ { print "- [ ] AC1 — a written criterion"; next } /^- \[ \] AC[23] / && /</ { next } { print }' "$card" > "$card.new" && mv "$card.new" "$card"
  ! grep -q '<story id>' "$card" || _fixture_die "${FUNCNAME[0]}: the card still holds the AC placeholder after the fill"
  out="$( cd "$SB_WORK" && ./scripts/register-commit.sh --role "$SB_ROLE" --message "$a: write the card" "progress/in_progress/$a-route.md" 2>&1 )" || cf "(b) register-commit.sh would not land the written card: $(printf '%s' "$out" | tail -n 5 | tr '\n' '|' | cut -c1-400)"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$a" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the route the refusal printed ended in another refusal (exit $rc): $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-600)"
  grep -q 'refusal=forks-ac-changed-uncited' "$SB_TMP/rec-b"/*.tsv 2>/dev/null && cf "(b) writing the card's placeholder criteria was read as a changed criterion (forks-ac-changed-uncited)"
  origin_fetch_or_die
  origin_has_path "progress/dev_complete/$a-route.md" || cf "(b) the card is not in dev_complete/ on the trunk"
  card="$SB_WORK/progress/in_progress/$b-control.md"
  sed -i.bak 's/^- \[ \] AC1 — .*/- [ ] AC1 — a criterion reworded after the card left todo\/ with no ruling cited/' "$card" && rm -f "$card.bak"
  out="$( cd "$SB_WORK" && ./scripts/register-commit.sh --role "$SB_ROLE" --message "$b: reword the criterion" "progress/in_progress/$b-control.md" 2>&1 )" || _fixture_die "${FUNCNAME[0]}: register-commit.sh would not land the reworded card: $(printf '%s' "$out" | tail -n 5 | tr '\n' '|' | cut -c1-300)"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/move-issue.sh "$b" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a real criterion reworded after todo/ without a citation moved to dev_complete/ (exit 0)"
  grep -q 'refusal=forks-ac-changed-uncited' "$SB_TMP/rec-c"/*.tsv 2>/dev/null || cf "(c) the reworded criterion was not refused as forks-ac-changed-uncited: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TEMPLATE COMPARE READS A CARD THROUGH CARRIAGE RETURNS AND TRAILING BLANKS.
# A card saved with CRLF line ends, or with a blank after the placeholder, is still a card nobody wrote; a compare that fails open on either makes the refusal a thing a checkout setting
# turns off. Each side is normalised the same way: carriage returns gone, runs of blanks one space, none at the ends.
# =============================================================================
case_the_template_compare_reads_through_carriage_returns_and_trailing_blanks() {
  cf_reset
  local L="a card whose title or AC placeholder line ends in a carriage return or a blank is refused as a template-placeholder card, and a written card with those line ends is not"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude"
  cp -R "$REAL_REPO_ROOT/.claude/templates" "$SB_WORK/.claude/templates" || _fixture_die "${FUNCNAME[0]}: could not copy the templates into the sandbox"
  local a="$SB_PREFIX-153" b="$SB_PREFIX-154" c="$SB_PREFIX-155" out rc f cr x
  seed_issue in_progress "$a" crlf chore '"<one-line summary>"'
  seed_issue in_progress "$b" blank chore "A real title"
  seed_issue in_progress "$c" written chore "A real title"
  cr="$(printf '\r')"
  f="$SB_WORK/progress/in_progress/$a-crlf.md"; sed -i.bak "s/^\(title: .*\)\$/\1$cr/" "$f" && rm -f "$f.bak"
  f="$SB_WORK/progress/in_progress/$b-blank.md"; sed -i.bak 's/^- \[ \] AC1 — .*/- [ ] AC1 — from <story id>: <statement>   /' "$f" && rm -f "$f.bak"
  f="$SB_WORK/progress/in_progress/$c-written.md"; sed -i.bak -e "s/^\(title: .*\)\$/\1$cr/" -e "s/^\(- \[ \] AC1 — .*\)\$/\1$cr/" "$f" && rm -f "$f.bak"
  grep -q "$cr\$" "$f" || _fixture_die "${FUNCNAME[0]}: the written card holds no carriage return, so row (c) proves nothing"
  publish_sandbox
  for x in "$a:crlf" "$b:blank"; do
    out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-${x#*:}" ./scripts/move-issue.sh "${x%%:*}" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "(${x#*:}) a placeholder line with a carriage return or a trailing blank moved to dev_complete/ (exit 0)"
    grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-${x#*:}"/*.tsv 2>/dev/null || cf "(${x#*:}) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  done
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/move-issue.sh "$c" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a written card with CRLF line ends did not move to dev_complete/ (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A TEMPLATE LINE WHOSE `<` IS PROSE IS THE PROJECT'S OWN TEXT, NOT A PLACEHOLDER.
# A project's customised template can carry a fixed criterion or title whose `<` is a comparison (`latency < 200ms`). The compare kept every template line holding a `<`, so a card
# carrying that line word for word was refused as a card nobody wrote, and the AC-drift check read a change to that criterion as the writing of a placeholder, not as a changed ruling.
# Only a line holding a placeholder token (process/contracts/landing-gate.md § 3 defines it) is a placeholder line now. The sandbox's ISSUE template gains a fixed AC4 and its BUG
# template a fixed title, each with a prose `<`:
#   (a) a card carrying the fixed title and the fixed AC4 word for word, its own AC1 written, moves to dev_complete/, with no card-template-placeholder record;
#   (b) CONTROL: a card whose AC1 is still the placeholder is refused card-template-placeholder, naming that line and not the fixed AC4;
#   (c) the AC-drift side: a card whose fixed AC4 is reworded after it left todo/, with no citation, is refused forks-ac-changed-uncited: the fixed line was a ruling;
#   (d) the readers the landing and the drift check share, at the trunk: kit_card_placeholder_check passes (a)'s card silently, and _kit_template_ac_texts lists the
#       placeholder criterion and not the fixed one;
#   (e) the release notes' Verify line, in the project's root: exit 1, naming (b)'s card and not (a)'s;
#   (f) the token's shape, kit_card_placeholder_check over a template of its own: `<état>`, `<名前>`, `<…>`, `<...>` and `<_name_>` are placeholders (a card carrying
#       one is refused), and `< 200ms`, `<200ms`, `a < b > c`, `<=`, `<-` and `<!--` are not (a card carrying one passes silently).
# =============================================================================
case_a_template_line_whose_angle_bracket_is_prose_is_not_a_placeholder() {
  cf_reset
  local L="a customised template's fixed title or criterion whose < is prose is not a placeholder line: a card carrying it moves, a real placeholder is still refused, a change to the fixed criterion is a changed ruling, and the notes' Verify line agrees"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local vline
  [ -n "$(notes_files)" ] || { skp "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  vline="$(notes_verify_line '- **Replace any template text left in the title')" || vline=""
  case "$vline" in *"cards still carrying a template"*) : ;; *) cf "neither the notes nor the history carries a Verify line that lists the cards still carrying a template's own text"; finish "$L"; return ;; esac
  kit_init_sandbox
  local fac='- [ ] AC4 — p95 latency < 200ms on the search page' fti='title: "Search stays under p95 < 200ms"'
  local it="$SB_WORK/.claude/templates/ISSUE.template.md" bt="$SB_WORK/.claude/templates/BUG.template.md"
  local a="$SB_PREFIX-161" b="$SB_PREFIX-162" c="$SB_PREFIX-163" out rc card x keep lib="$SB_WORK/scripts/lib"
  FAC="$fac" LC_ALL=C awk '{ print } /^- \[ \] AC3 / { print ENVIRON["FAC"] }' "$it" > "$it.new" && mv "$it.new" "$it"
  FTI="$fti" LC_ALL=C awk '/^title:/ { print ENVIRON["FTI"]; next } { print }' "$bt" > "$bt.new" && mv "$bt.new" "$bt"
  grep -qxF -- "$fac" "$it" && grep -qxF -- "$fti" "$bt" || _fixture_die "${FUNCNAME[0]}: the fixed lines were not planted in the sandbox's templates"
  for x in "$a:prose" "$b:unwritten" "$c:ruling"; do
    out="$( cd "$SB_WORK" && ./scripts/new-issue.sh "${x#*:}" --id "${x%%:*}" --prd n/a 2>&1 )" || _fixture_die "${FUNCNAME[0]}: new-issue.sh did not mint ${x%%:*}: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  # Each card is written before it leaves todo/: (a) takes the fixed title, (b) keeps AC1's placeholder, (c) is (a) with a title of its own. All three keep the fixed AC4.
  for x in "$a:prose:fixed" "$b:unwritten:own" "$c:ruling:own"; do
    card="$SB_WORK/progress/todo/${x%%:*}-$(printf '%s' "$x" | cut -d: -f2).md"
    grep -qxF -- "$fac" "$card" || _fixture_die "${FUNCNAME[0]}: ${x%%:*} was not minted with the fixed AC4"
    keep=""; [ "${x%%:*}" != "$b" ] || keep=1
    FTI="$fti" KEEP="$keep" OWN="${x##*:}" LC_ALL=C awk '
      /^title:/ && /</ { print (ENVIRON["OWN"] == "fixed" ? ENVIRON["FTI"] : "title: \"A written title\""); next }
      /^- \[ \] AC1 / && /</ { print (ENVIRON["KEEP"] == "1" ? $0 : "- [ ] AC1 — a written criterion"); next }
      /^- \[ \] AC[23] / && /</ { next } { print }' "$card" > "$card.new" && mv "$card.new" "$card"
  done
  grep -qxF -- "$fti" "$SB_WORK/progress/todo/$a-prose.md" || _fixture_die "${FUNCNAME[0]}: (a)'s card does not carry the fixed title"
  grep -qF '<story id>' "$SB_WORK/progress/todo/$b-unwritten.md" || _fixture_die "${FUNCNAME[0]}: (b)'s card lost its placeholder AC1"
  publish_sandbox
  for x in "$a" "$b" "$c"; do
    out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$x" in_progress --role "$SB_ROLE" --note "picked up" 2>&1 )" || _fixture_die "${FUNCNAME[0]}: moving $x to in_progress failed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  card="$SB_WORK/progress/in_progress/$c-ruling.md"
  sed -i.bak 's/^- \[ \] AC4 — p95 latency < 200ms/- [ ] AC4 — p95 latency < 150ms/' "$card" && rm -f "$card.bak"
  grep -qF 'p95 latency < 150ms' "$card" || _fixture_die "${FUNCNAME[0]}: (c)'s AC4 was not reworded"
  out="$( cd "$SB_WORK" && ./scripts/register-commit.sh --role "$SB_ROLE" --message "$c: reword the fixed criterion" "progress/in_progress/$c-ruling.md" 2>&1 )" || _fixture_die "${FUNCNAME[0]}: register-commit.sh would not land (c)'s card: $(printf '%s' "$out" | tail -n 5 | tr '\n' '|' | cut -c1-300)"
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$a" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a card carrying the template's fixed lines whose < is prose was refused (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-a"/*.tsv 2>/dev/null && cf "(a) the fixed lines were read as the template's placeholder lines (card-template-placeholder)"
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$b" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a card whose AC1 is the template's placeholder moved to dev_complete/ (exit 0)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-b"/*.tsv 2>/dev/null || cf "(b) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"<story id>: <statement>"*) : ;; *) cf "(b) the refusal does not name the placeholder AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"p95 latency"*) cf "(b) the refusal names the fixed AC4 as a placeholder line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/move-issue.sh "$c" dev_complete --role "$SB_ROLE" --note "ready" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a fixed criterion reworded after todo/ with no citation moved to dev_complete/ (exit 0): it was read as a placeholder's writing"
  grep -q 'refusal=forks-ac-changed-uncited' "$SB_TMP/rec-c"/*.tsv 2>/dev/null || cf "(c) the reworded fixed criterion was not refused as forks-ac-changed-uncited: $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  origin_fetch_or_die
  card="$SB_WORK/progress/dev_complete/$a-prose.md"
  if [ -f "$card" ]; then
    rc=0; out="$(bash -c '. "$1/refuse.sh"; . "$1/decision-register.sh"; . "$1/qa-gate.sh"; kit_card_placeholder_check "$2" X "$3" "$4"' _ "$lib" "$card" "$SB_WORK" "origin/$SB_TRUNK" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "(d) kit_card_placeholder_check, the landing's call, did not pass (a)'s card silently (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  fi
  out="$(bash -c '. "$1/refuse.sh"; . "$1/decision-register.sh"; . "$1/qa-gate.sh"; _kit_template_ac_texts "$2" "$3"' _ "$lib" "$SB_WORK" "origin/$SB_TRUNK" 2>&1)"
  printf '%s\n' "$out" | grep -xF 'from <story id>: <statement>' >/dev/null || cf "(d) the template's AC texts do not list the placeholder criterion: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"p95 latency"*) cf "(d) the template's AC texts list the fixed criterion as text nobody wrote" ;; esac
  rc=0; out="$( cd "$SB_WORK" && bash -c "$vline" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(e) the notes' Verify line exited $rc with (b)'s placeholder card in flight, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"$b-unwritten.md"*) : ;; *) cf "(e) the notes' Verify line does not name (b)'s card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"$a-prose.md"*) cf "(e) the notes' Verify line names (a)'s card, whose only template lines are prose: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  # (f) the token's shape, at the landing's own call, over a template of its own: a blank that opens with a character that is not an ASCII letter is still a
  # placeholder, and each prose shape is still not one. One card per line, at the commit that holds the template.
  local tok="$SB_TMP/tok" ln n=0 ph pr
  ph='- [ ] AC1 — <état>|- [ ] AC2 — <名前>|- [ ] AC3 — <…>|- [ ] AC4 — <...>|- [ ] AC5 — <_name_>'
  pr='- [ ] AC6 — p95 latency < 200ms|- [ ] AC7 — under <200ms|- [ ] AC8 — a < b > c|- [ ] AC9 — x <= y|- [ ] AC10 — a <- b|- [ ] AC11 — <!-- a note -->'
  mkdir -p "$tok/.claude/templates" && git init -q "$tok" || _fixture_die "${FUNCNAME[0]}: could not make the token repository"
  { echo '---'; echo 'title: "A fixed title"'; echo '---'; printf '%s\n' "$ph" "$pr" | tr '|' '\n'; } > "$tok/.claude/templates/ISSUE.template.md"
  git -C "$tok" add -A && git -C "$tok" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null commit -q -m tok \
    || _fixture_die "${FUNCNAME[0]}: could not commit the token template"
  while IFS= read -r ln; do
    [ -n "$ln" ] || continue
    n=$((n + 1)); printf -- '---\ntitle: "A written title"\n---\n%s\n' "$ln" > "$SB_TMP/tok-card-$n.md"
    rc=0; out="$(KIT_PROGRESS_DIR="$SB_TMP/rec-f$n" bash -c '. "$1/refuse.sh"; . "$1/decision-register.sh"; . "$1/qa-gate.sh"; kit_card_placeholder_check "$2" X "$3" HEAD' _ "$lib" "$SB_TMP/tok-card-$n.md" "$tok" 2>&1)" || rc=$?
    case "|$ph|" in
      *"|$ln|"*) [ "$rc" -ne 0 ] && grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-f$n"/*.tsv 2>/dev/null \
                   || cf "(f) a card carrying the placeholder line '$ln' was not refused card-template-placeholder (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
      *) [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "(f) a card carrying the prose line '$ln' was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
    esac
  done <<EOF
$(printf '%s\n' "$ph" "$pr" | tr '|' '\n')
EOF
  [ "$n" -eq 11 ] || _fixture_die "${FUNCNAME[0]}: (f) read $n token lines, not 11"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY READER OF A TEMPLATE'S BLANKS READS THE ONE TOKEN, AND THE PLACEHOLDER CHECK NEEDS NO FILE.
# kit_card_placeholder_check made a temporary file for the template's lines and, when it could not, passed the card silently: card-template-placeholder did not run and
# nothing said so. _kit_template_ac_texts stripped an AC lead whose id is letters and digits, so SUBTASK's `AC<n>` kept its lead and a slice whose author numbered it read
# its own placeholder text as a changed ruling. kit-init.sh's self-check rewrote the template's lines with a bare `<`, not the token. Rows:
#   (a) with a stand-in mktemp first on PATH that always fails (a control row proves it fails), a card carrying the template's own title is refused
#       card-template-placeholder, naming the line;
#   (b) the AC texts of a SUBTASK template list its criterion without the `AC<n> — ` lead, as a card's numbered `AC1 — ` reads;
#   (c) kit-init.sh's self-check carries lib/qa-gate.sh's KIT_TEMPLATE_TOKEN byte for byte.
# =============================================================================
case_template_blank_readers_share_one_token_and_the_placeholder_check_needs_no_file() {
  cf_reset
  local L="kit_card_placeholder_check refuses a card carrying the template's own text when no temporary file can be made; SUBTASK's AC<n> lead is stripped from the template's AC texts; kit-init.sh's self-check reads the one placeholder token"
  make_sandbox
  local lib="$SB_WORK/scripts/lib" tok="$SB_TMP/tok" nomk="$SB_TMP/nomk" out rc t ki
  mkdir -p "$tok/.claude/templates" "$nomk" && git init -q "$tok" || _fixture_die "${FUNCNAME[0]}: could not make the token repository"
  printf -- '---\ntitle: "<one-line summary>"\n---\n- [ ] AC1 — from <story id>: <statement>\n' > "$tok/.claude/templates/ISSUE.template.md"
  printf -- '---\ntitle: "<one-line summary of this slice>"\n---\n- [ ] AC<n> — from <story id> (parent AC<n>): <statement>\n' > "$tok/.claude/templates/SUBTASK.template.md"
  git -C "$tok" add -A && git -C "$tok" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null commit -q -m tok \
    || _fixture_die "${FUNCNAME[0]}: could not commit the token templates"

  # (a) no temporary file can be made: the check still runs.
  printf '#!/bin/sh\nexit 1\n' > "$nomk/mktemp" && chmod +x "$nomk/mktemp"
  if PATH="$nomk:$PATH" mktemp "${TMPDIR:-/tmp}/probe.XXXXXX" >/dev/null 2>&1; then
    cf "(control) the stand-in mktemp made a file, so (a) proves nothing"
  fi
  printf -- '---\ntitle: "<one-line summary>"\n---\n- [ ] AC1 — a written criterion\n' > "$SB_TMP/card-a.md"
  rc=0; out="$(PATH="$nomk:$PATH" KIT_PROGRESS_DIR="$SB_TMP/rec-a" bash -c '. "$1/refuse.sh"; . "$1/decision-register.sh"; . "$1/qa-gate.sh"; kit_card_placeholder_check "$2" X "$3" HEAD' _ "$lib" "$SB_TMP/card-a.md" "$tok" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) with no temporary file to be made, a card carrying the template's own title passed (exit 0): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=card-template-placeholder' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=card-template-placeholder: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *'line 2: title: "<one-line summary>"'*) : ;; *) cf "(a) the refusal does not name the title line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  # (b) SUBTASK's numbered-by-its-author lead.
  out="$(bash -c '. "$1/refuse.sh"; . "$1/decision-register.sh"; . "$1/qa-gate.sh"; _kit_template_ac_texts "$2" HEAD' _ "$lib" "$tok" 2>&1)"
  printf '%s\n' "$out" | grep -xF 'from <story id> (parent AC<n>): <statement>' >/dev/null \
    || cf "(b) the SUBTASK criterion is not listed without its AC<n> lead: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'AC<n> — ' >/dev/null && cf "(b) a template AC text still carries its AC<n> lead: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -xF 'from <story id>: <statement>' >/dev/null \
    || cf "(b) (control) the ISSUE criterion, AC1's, is not listed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (c) kit-init.sh's copy of the token.
  t="$(sed -n "s/^KIT_TEMPLATE_TOKEN='\(.*\)'\$/\1/p" "$lib/qa-gate.sh" | head -1)"
  ki="$(sed -n "s/^ *ki_tok='\(.*\)'\$/\1/p" "$SB_WORK/scripts/kit-init.sh" | head -1)"
  [ -n "$t" ] || cf "(c) lib/qa-gate.sh defines no KIT_TEMPLATE_TOKEN"
  [ -n "$ki" ] && [ "$ki" = "$t" ] || cf "(c) kit-init.sh's self-check token ('$ki') is not lib/qa-gate.sh's KIT_TEMPLATE_TOKEN ('$t')"

  finish "$L"
  teardown
}
