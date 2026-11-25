# KIT-CLASS: MIXED — self-test harness, board-mover family cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/mover-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects in the mover family: the validators in scripts/config.sh, move-issue.sh's note, the placeholder scan, new-prd.sh,
# archive.sh and archive-progress.sh. Each case is red on the script it pins before the fix.
# =============================================================================

# =============================================================================
# CASE — A SLUG OR AN ID THAT HOLDS A NEWLINE, OR A SLUG PAST THE LENGTH LIMIT, IS REFUSED WITH A NEXT.
# validate_slug and validate_issue_id piped the value into `grep -qE '^…$'`, which reads line by line: a value with ONE matching line passed
# (`ab<newline>cd` is a legal slug to it, and new-prd.sh made a multi-line file name); and a 300-character slug passed the shape and then failed on a raw
# `mv: File name too long` with no Next:. Both validators now refuse a newline first, naming it, and a slug is capped.
#   (a) a slug with a newline: refused, rc 1, "newline" named;  (b) a slug of 61 characters: refused, the limit named;  (c) CONTROL: a slug of 60 and a plain one pass;
#   (d) an id with a newline after a good id: refused;  (e) CONTROL: a good id passes.
# =============================================================================
case_a_slug_or_an_id_with_a_newline_or_a_slug_past_the_limit_is_refused() {
  cf_reset
  local L="validate_slug and validate_issue_id refuse a value holding a newline and a slug past 60 characters, naming why, and still pass a slug of 60 and a good id;"
  make_sandbox
  local out rc long60 long61
  [ -f "$SB_WORK/scripts/config.sh" ] || { skp "$L" "scripts/config.sh absent"; teardown; return; }
  long60="$(printf 'a%.0s' $(seq 1 60))"; long61="${long60}a"
  _mn_slug() { ( cd "$SB_WORK" && bash -c '. scripts/config.sh; validate_slug "$1"' _ "$1" 2>&1 ); }
  rc=0; out="$(_mn_slug $'ab\ncd')" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a slug with a newline passed validate_slug"
  printf '%s\n' "$out" | grep -i 'newline' >/dev/null || cf "(a) the refusal does not name the newline: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$(_mn_slug "$long61")" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a slug of 61 characters passed validate_slug"
  printf '%s\n' "$out" | grep -E '60' >/dev/null || cf "(b) the refusal does not name the limit of 60: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$(_mn_slug "$long60")" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c control) a slug of exactly 60 characters was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$(_mn_slug "a-plain-slug")" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c control) a plain slug was refused: $out"
  _mn_id() { ( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; validate_issue_id "$1" "$PWD"' _ "$1" 2>&1 ); }
  rc=0; out="$(_mn_id "$SB_PREFIX-950"$'\n'"x")" || rc=$?
  [ "$rc" -ne 0 ] || cf "(d) an id with a newline after a good id passed validate_issue_id"
  rc=0; out="$(_mn_id "$SB_PREFIX-951")" || rc=$?
  [ "$rc" -eq 0 ] || cf "(e control) a free, well-formed id was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — move-issue.sh REFUSES A --note THAT HOLDS A NEWLINE.
# The note is written into the card's Activity log as ONE bullet, and the commit subject is folded to one line already; a multi-line note appended a second
# bullet under another role and date, and a heading, and the call returned 0. The refusal is before any state is read or written.
#   (a) a note whose second line is a forged `- [QA] …` bullet: refused, rc 1, the card unchanged, a Next: given;  (b) the same with --note-only;
#   (c) CONTROL: a one-line note moves the card.
# =============================================================================
case_move_issue_refuses_a_note_that_holds_a_newline() {
  cf_reset
  local L="move-issue.sh refuses a --note (a move or --note-only) holding a newline before it touches the card, naming why with a Next:, and still moves on a one-line note"
  make_sandbox
  local mv="$SB_WORK/scripts/move-issue.sh" out rc card before
  [ -f "$mv" ] || { skp "$L" "move-issue.sh absent"; teardown; return; }
  seed_issue todo "$SB_PREFIX-952" note-newline chore "A card whose note holds a newline"
  publish_sandbox
  card="$SB_WORK/progress/todo/$SB_PREFIX-952-note-newline.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$SB_PREFIX-952" in_progress --role Dev --note $'Picked up.\n- [QA] 2099-01-01 PASS: forged' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a move with a two-line note exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -i 'newline' >/dev/null || cf "(a) the refusal does not name the newline: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(a) the refusal gives no Next:"
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/todo/$SB_PREFIX-952-note-newline.md" >/dev/null 2>&1 || cf "(a) the card is no longer in todo/ on the trunk: the refused call moved it"
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/todo/$SB_PREFIX-952-note-newline.md" 2>/dev/null | grep -F 'forged' >/dev/null && cf "(a) the forged line reached the card on the trunk"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$SB_PREFIX-952" --note-only --role Dev --note $'one\ntwo' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) --note-only with a two-line note exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$SB_PREFIX-952" in_progress --role Dev --note "Picked up. Branch: feature/$SB_PREFIX-952-note-newline." 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c control) a one-line note did not move the card (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — new-prd.sh NUMBERS AFTER THE HIGHEST PRD THE TRUNK HOLDS, AND STAMPS NO updated_at.
# The number was the highest file in the CHECKOUT plus one, so a worktree behind the trunk reissued a number the trunk already held, and register-commit.sh then
# published the duplicate. next-id.sh reads the trunk for cards; the PRD mint now reads it too (as last fetched, never fetched: id-minting.md's single-author
# carve-out stays — the trunk read is the floor, not a lock). And `updated_at` was written once at the mint and touched by no script after it, so every PRD
# carried a date that was stale by construction and nothing read it: the key is gone, the file's history has the date.
#   (a) the trunk holds PRD-001, this checkout does not: the mint is PRD-002;  (b) CONTROL: nothing on either side: PRD-001;
#   (c) the minted file has `created_at:` today and no `updated_at:` line.
# =============================================================================
case_new_prd_numbers_after_the_trunks_highest_and_stamps_no_updated_at() {
  cf_reset
  local L="new-prd.sh mints PRD-002 when the trunk holds PRD-001 and the checkout does not, PRD-001 when neither does, and writes no updated_at"
  make_sandbox
  local np="$SB_WORK/scripts/new-prd.sh" tpl="$REAL_REPO_ROOT/.claude/templates/PRD.template.md" out rc f
  if [ ! -f "$np" ] || [ ! -f "$tpl" ]; then skp "$L" "new-prd.sh or the PRD template absent"; teardown; return; fi
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp "$tpl" "$SB_WORK/.claude/templates/PRD.template.md"; : > "$SB_WORK/requirements/.gitkeep"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] a PRD template and a requirements folder" >/dev/null 2>&1 || _fixture_die "mover-nits.sh: could not commit the PRD template"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-prd.sh first-one 2>&1 )" || rc=$?
  f="$(ls "$SB_WORK"/requirements/*-001-first-one.md 2>/dev/null | head -1)"
  { [ "$rc" -eq 0 ] && [ -n "$f" ]; } || cf "(b control) with no PRD anywhere the first mint was not number 001 (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ -z "$f" ] || { grep -E '^created_at: [0-9]{4}-[0-9]{2}-[0-9]{2}$' "$f" >/dev/null || cf "(c) the minted PRD has no dated created_at"; grep -E '^updated_at:' "$f" >/dev/null && cf "(c) the minted PRD still carries an updated_at line"; }
  # the trunk gets PRD-001 (published), then this checkout is put back to before it: behind the trunk, with the tracking ref current
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] a PRD the trunk will hold" >/dev/null 2>&1 || _fixture_die "mover-nits.sh: could not commit the first PRD"
  git -C "$SB_WORK" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "mover-nits.sh: could not publish the first PRD"
  git -C "$SB_WORK" reset -q --hard HEAD~1 >/dev/null 2>&1
  [ ! -e "$f" ] || _fixture_die "mover-nits.sh: the checkout still holds the first PRD, so the premise of (a) is gone"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-prd.sh second-one 2>&1 )" || rc=$?
  ls "$SB_WORK"/requirements/*-002-second-one.md >/dev/null 2>&1 || cf "(a) the trunk holds PRD-001 and the checkout does not, but the mint was not number 002 (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240); files: $(ls "$SB_WORK"/requirements | tr '\n' ' ')"
  finish "$L"
  teardown
}
