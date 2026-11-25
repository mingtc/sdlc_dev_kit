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

# _mn_ap_repo <dir> — a progress.md with a log and a rotation index of its own (the shape archive.sh's cases use).
_mn_ap_repo() {
  mkdir -p "$1/progress/history"
  printf '# rotation index\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n' > "$1/progress/history/INDEX.md"
}

# =============================================================================
# CASE — A SESSION WRITTEN IN THE KIT'S OWN SHAPE IS ONE ENTRY.
# archive-progress.sh took a bare or bulleted `YYYY-MM-DD` line under a `### YYYY-MM-DD` session heading as a boundary of its own, so a session was split across the
# cut (its kit-feedback line left behind) and counted more than once. A session heading now owns what follows it, as a `## DATE` heading already did.
#   (a) two sessions, the first with a bare and a bulleted dated line in it: `--keep-last 1` rotates the first whole (the chunk holds its sub-lines; progress.md
#       holds only the second), and the index counts ONE entry;  (c) CONTROL: three flat sessions still rotate by the same rule.
# =============================================================================
case_archive_progress_keeps_a_session_whole_and_leading_lines_in_the_log() {
  cf_reset
  local L="archive-progress.sh rotates a ### session with its bare and bulleted dated lines as ONE entry (counted once), and still rotates flat sessions"
  make_sandbox
  local ap="$SB_WORK/scripts/archive-progress.sh" R="$SB_TMP/apkeep" out rc chunk idx
  [ -f "$ap" ] || { skp "$L" "archive-progress.sh absent"; teardown; return; }
  _mn_ap_repo "$R"
  { echo "# progress.md"; echo ""; echo "## Log"; echo ""
    echo "### 2026-08-20 session one"; echo "2026-08-20 a bare dated line inside the session"; echo "- 2026-08-20 a bulleted dated line inside the session"
    echo "kit-feedback: none for session one"; echo ""
    echo "### 2026-08-21 session two"; echo "- 2026-08-21 the second session's own line"; echo ""
  } > "$R/progress.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone keep --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the rotation exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  chunk="$R/progress/history/keep.md"; idx="$R/progress/history/INDEX.md"
  grep -F 'a bulleted dated line inside the session' "$chunk" >/dev/null || cf "(a) the first session's bulleted line is not in the chunk with its session"
  grep -F 'kit-feedback: none for session one' "$chunk" >/dev/null || cf "(a) the first session's kit-feedback line was left behind"
  grep -F 'inside the session' "$R/progress.md" >/dev/null && cf "(a) a line of the rotated session stayed in progress.md: the session was split"
  grep -F 'the second session' "$R/progress.md" >/dev/null || cf "(a) the retained session's own line is gone from progress.md"
  grep -E '^\| \[`keep.md`\]\(keep.md\) \| [^|]+\| 1 \|' "$idx" >/dev/null || cf "(a) the index does not count ONE entry for the rotated session: $(grep -F 'keep.md' "$idx" | cut -c1-160)"
  rm -rf "$R"; _mn_ap_repo "$R"
  { echo "## Log"; echo "### 2026-08-20 a"; echo "x"; echo "### 2026-08-21 b"; echo "y"; echo "### 2026-08-22 c"; echo "z"; } > "$R/progress.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone flat --keep-last 1 --apply 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && grep -E '^\| \[`flat.md`\]\(flat.md\) \| [^|]+\| 2 \|' "$R/progress/history/INDEX.md" >/dev/null; } || cf "(c control) three flat sessions did not rotate two (exit $rc): $(grep -F 'flat.md' "$R/progress/history/INDEX.md" | cut -c1-160)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE RECOVERY INDEX ROW NAMES THE SAME LOCAL DAY THE NORMAL ROW DOES.
# The Rotated column of a normal rotation is the local calendar day; the row printed for a chunk an interrupted rotation left unindexed took its day from the
# chunk's `archived_at`, a UTC instant, so one rotation could be dated two days. The chunk now carries `rotated_on:` (the local day) and the recovery row reads it;
# a chunk from before it falls back to the UTC date.
#   (a) a rotation writes `rotated_on: <today, local>` into the chunk's header, and its index row carries the same day;
#   (b) an unindexed chunk whose archived_at is UTC day 2026-08-20 and whose rotated_on is 2026-08-21 gets a recovery row dated 2026-08-21;
#   (c) CONTROL: an unindexed chunk with no rotated_on (an older one) still gets the archived_at date.
# =============================================================================
case_the_recovery_index_row_uses_the_local_day_the_chunk_recorded() {
  cf_reset
  local L="a rotation writes rotated_on (the local day) into its chunk, the recovery row for an unindexed chunk reads it, and an older chunk falls back to its archived_at day"
  make_sandbox
  local ap="$SB_WORK/scripts/archive-progress.sh" R="$SB_TMP/aprec" out rc today
  [ -f "$ap" ] || { skp "$L" "archive-progress.sh absent"; teardown; return; }
  today="$(date +%Y-%m-%d)"
  _mn_ap_repo "$R"
  { echo "## Log"; echo "### 2026-08-20 a"; echo "x"; echo "### 2026-08-21 b"; echo "y"; } > "$R/progress.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone rec --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the rotation exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -E "^rotated_on: $today\$" "$R/progress/history/rec.md" >/dev/null || cf "(a) the chunk's header has no rotated_on: $today: $(sed -n 1,7p "$R/progress/history/rec.md" | tr '\n' '|')"
  grep -E "^\| \[\`rec.md\`\]\(rec.md\) \| [^|]+\| 1 \| $today \|" "$R/progress/history/INDEX.md" >/dev/null || cf "(a) the index row does not carry $today"
  rm -rf "$R"; _mn_ap_repo "$R"
  printf '## Log\n### 2026-08-22 c\nz\n' > "$R/progress.md"
  printf -- '---\narchived_at: 2026-08-20T23:30:00Z\ncutoff: 2026-08-19\nsource: progress.md\nrotated_on: 2026-08-21\n---\n\n### 2026-08-19 old\nq\n' > "$R/progress/history/stray.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone later --keep-last 1 --apply 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F '| 2026-08-21 |' >/dev/null || cf "(b) the recovery row is not dated with the chunk's rotated_on, 2026-08-21: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf -- '---\narchived_at: 2026-08-20T23:30:00Z\ncutoff: 2026-08-19\nsource: progress.md\n---\n\n### 2026-08-19 old\nq\n' > "$R/progress/history/stray.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone later --keep-last 1 --apply 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F '| 2026-08-20 |' >/dev/null || cf "(c control) a chunk with no rotated_on did not fall back to its archived_at day: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE ARCHIVE INDEX LINE HOLDS THE TITLE AS WRITTEN, AND A TITLE THAT IS STILL A BLANK IS SAID TO BE ONE.
# The title was read with its YAML escapes (`\"`, `\\`) and written into ARCHIVE.md as they stood, so an index line read `He said \"no\"`; and a card that reached the sweep
# with `title: "<one-line summary>"` was indexed under that placeholder with nothing said. The line now holds the unescaped title, and the preview (which is what a
# person reads before --apply) names a title that still holds an `<angle-bracket>` blank, once, with the card.
#   (a) a title written `"He said \"no\" and a \\ slash"` is indexed as `He said "no" and a \ slash`;  (b) a title `"<one-line summary>"` draws a warning naming the card;
#   (c) CONTROL: a plain title draws none.
# =============================================================================
case_the_archive_index_unescapes_a_title_and_names_a_blank_one() {
  cf_reset
  local L="the archive preview writes a YAML-escaped title unescaped, warns once about a title that is still an <angle-bracket> blank naming the card, and says nothing of a plain title"
  make_sandbox
  local ar="$SB_WORK/scripts/archive.sh" out rc
  [ -f "$ar" ] || { skp "$L" "archive.sh absent"; teardown; return; }
  seed_issue qa_complete "$SB_PREFIX-953" escaped chore '"He said \"no\" and a \\ slash"'
  seed_issue qa_complete "$SB_PREFIX-954" blank chore '"<one-line summary>"'
  seed_issue qa_complete "$SB_PREFIX-955" plain chore "A plain title"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && ./scripts/archive.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the preview exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F -- '- '"$SB_PREFIX"'-953 [chore] He said "no" and a \ slash' >/dev/null || cf "(a) the escaped title is not indexed unescaped: $(printf '%s' "$out" | grep -F "$SB_PREFIX-953" | cut -c1-200)"
  { printf '%s\n' "$out" | grep -F 'Warning: a title below still holds an <angle-bracket> blank' >/dev/null && printf '%s\n' "$out" | grep -F "  $SB_PREFIX-954: <one-line summary>" >/dev/null; } || cf "(b) a title that is still a blank draws no warning naming the card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -E "^  $SB_PREFIX-(953|955): " >/dev/null && cf "(c control) a title that is filled was named in the blank-title warning"
  finish "$L"
  teardown
}
