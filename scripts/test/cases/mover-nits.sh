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
  local L="validate_slug refuses a slug holding a newline or past 60 characters, validate_issue_id refuses an id holding a newline, each naming why, and both still pass a slug of 60 and a good id"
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
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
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
# CASE — A SESSION WRITTEN IN THE KIT'S OWN SHAPE IS ONE ENTRY, AND A NEWER FLAT ENTRY AFTER IT IS JUDGED BY ITS OWN DATE.
# archive-progress.sh took a bare or bulleted `YYYY-MM-DD` line under a `### YYYY-MM-DD` session heading as a boundary of its own, so a session was split across the
# cut (its kit-feedback line left behind) and counted more than once. A session heading now owns what follows it, as a `## DATE` heading already did.
#   (a) two sessions, the first with a bare and a bulleted dated line in it: `--keep-last 1` rotates the first whole (the chunk holds its sub-lines; progress.md
#       holds only the second), and the index counts ONE entry;  (c) CONTROL: three flat sessions still rotate by the same rule;  (d) the review's probe: a 2026-01-05 session
#       followed by flat entries dated in November, `--before 2026-02-01`: the session rotates, both November lines stay;  (e) the recovery row counts such a session once.
# =============================================================================
case_archive_progress_counts_a_session_once_and_judges_a_newer_flat_entry_by_its_own_date() {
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
  # (d) A session ends at the next flat dated line NEWER than it, which is then judged by its own date. A `### 2026-01-05` session followed by
  # flat entries dated in November: `--before 2026-02-01` rotates the session and leaves both November lines in progress.md.
  rm -rf "$R"; _mn_ap_repo "$R"
  { echo "## Log"; echo "### 2026-01-05 old session"; echo "x"; echo ""; echo "2026-11-20 a newer flat entry"; echo "- 2026-11-24 newest flat entry"; } > "$R/progress.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone probe --before 2026-02-01 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the probe's rotation exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -F '2026-11-20 a newer flat entry' "$R/progress.md" >/dev/null || cf "(d) the flat entry of 2026-11-20 left progress.md with the old session"
  grep -F '2026-11-24 newest flat entry' "$R/progress.md" >/dev/null || cf "(d) the flat entry of 2026-11-24 left progress.md with the old session"
  grep -F 'old session' "$R/progress/history/probe.md" >/dev/null || cf "(d) the old session was not rotated"
  grep -F 'newer flat entry' "$R/progress/history/probe.md" >/dev/null && cf "(d) a November flat entry reached the chunk"
  grep -E '^\| \[`probe.md`\]\(probe.md\) \| [^|]+\| 1 \|' "$R/progress/history/INDEX.md" >/dev/null || cf "(d) the index does not count one rotated entry: $(grep -F 'probe.md' "$R/progress/history/INDEX.md" | cut -c1-160)"
  # (e) the recovery row for an unindexed chunk counts a session with its own-day sub-lines once, by the same rule
  rm -rf "$R"; _mn_ap_repo "$R"
  printf '## Log\n### 2026-08-22 c\nz\n' > "$R/progress.md"
  printf -- '---\narchived_at: 2026-08-20T23:30:00Z\ncutoff: 2026-08-19\nsource: progress.md\nrotated_on: 2026-08-21\n---\n\n### 2026-08-19 old\n- 2026-08-19 a sub-line of the session\n2026-08-19 another\n' > "$R/progress/history/stray.md"
  rc=0; out="$( "$ap" --repo-root "$R" --milestone later --keep-last 1 --apply 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -E '\| 1 \| 2026-08-21 \|' >/dev/null || cf "(e) the recovery row does not count the session once: $(printf '%s' "$out" | grep -F 'stray.md' | tr '\n' '|' | cut -c1-240)"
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
#   (c) CONTROL: a plain title draws none;  (d) ids 999 and 1000 are listed in numeric order, 1000 first.
# =============================================================================
case_the_archive_index_unescapes_a_title_and_names_a_blank_one() {
  cf_reset
  local L="the archive preview writes a YAML-escaped title unescaped, warns about a title that is still an <angle-bracket> blank naming the card, and says nothing of a plain title"
  make_sandbox
  local ar="$SB_WORK/scripts/archive.sh" out rc
  [ -f "$ar" ] || { skp "$L" "archive.sh absent"; teardown; return; }
  seed_issue qa_complete "$SB_PREFIX-953" escaped chore '"He said \"no\" and a \\ slash"'
  seed_issue qa_complete "$SB_PREFIX-954" blank chore '"<one-line summary>"'
  seed_issue qa_complete "$SB_PREFIX-955" plain chore "A plain title"
  seed_issue qa_complete "$SB_PREFIX-999" nines chore "Id nine ninety-nine"
  seed_issue qa_complete "$SB_PREFIX-1000" thousand chore "Id one thousand"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && ./scripts/archive.sh 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the preview exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F -- '- '"$SB_PREFIX"'-953 [chore] He said "no" and a \ slash' >/dev/null || cf "(a) the escaped title is not indexed unescaped: $(printf '%s' "$out" | grep -F "$SB_PREFIX-953" | cut -c1-200)"
  { printf '%s\n' "$out" | grep -F 'Warning: a title below still holds an <angle-bracket> blank' >/dev/null && printf '%s\n' "$out" | grep -F "  $SB_PREFIX-954: <one-line summary>" >/dev/null; } || cf "(b) a title that is still a blank draws no warning naming the card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -E "^  $SB_PREFIX-(953|955): " >/dev/null && cf "(c control) a title that is filled was named in the blank-title warning"
  # (d) the swept files are listed by the id's NUMBER, so id 1000 comes before id 999 (a name sort put 999 first)
  [ "$(printf '%s\n' "$out" | grep -nE "^- $SB_PREFIX-1000 " | cut -d: -f1)" -lt "$(printf '%s\n' "$out" | grep -nE "^- $SB_PREFIX-999 " | cut -d: -f1)" ] 2>/dev/null || cf "(d) id 1000 is not listed before id 999: $(printf '%s' "$out" | grep -E "^- $SB_PREFIX-(999|1000) " | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MOVER SAYS SO WHEN IT IS RUN FROM A DIFFERENT PROJECT THAN ITS OWN.
# move-issue.sh acts on the repository of the WORKING DIRECTORY, not the one its own scripts/ sits in (a design several board scripts share, stated only in code
# comments). Run by path from another repository it refused for the trunk it could not find there, with a Next: that sent the reader to fetch a trunk in the wrong
# repository. The refusal now names both: the project this copy belongs to, and the repository it was run in.
#   (a) run from a repository with no trunk to read: refused, rc 1, and the output says the working directory is not the project the tool belongs to, naming both paths;
#   (b) CONTROL: --help from the same place still exits 0 (a usage request always succeeds).
# =============================================================================
case_the_mover_names_the_project_when_run_from_another_repository() {
  cf_reset
  local L="move-issue.sh run from another repository refuses saying the working directory is not the project its scripts/ belongs to, naming both, and --help still exits 0 there"
  make_sandbox
  local mv="$SB_WORK/scripts/move-issue.sh" other="$SB_TMP/otherrepo" out rc work_p other_p
  [ -f "$mv" ] || { skp "$L" "move-issue.sh absent"; teardown; return; }
  mkdir -p "$other"; git -C "$other" init -q >/dev/null 2>&1; git -C "$other" config user.email t@sandbox.invalid; git -C "$other" config user.name t
  : > "$other/f"; git -C "$other" add f >/dev/null 2>&1; MSG_OK=1 git -C "$other" commit -q -m "[PM] a repository that is not the project" >/dev/null 2>&1 || _fixture_die "mover-nits.sh: could not commit in the other repository"
  work_p="$(cd "$SB_WORK" && pwd -P)"; other_p="$(cd "$other" && pwd -P)"   # the mover prints pwd -P: a symlinked TMPDIR (macOS /var) differs as written
  rc=0; out="$( cd "$other" && "$mv" "$SB_PREFIX-1" in_progress --role Dev 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) run from another repository exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'is not the project this copy of the tool belongs to' >/dev/null || cf "(a) the refusal does not say the working directory is not the tool's project: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "$other_p" >/dev/null || cf "(a) the refusal does not name the repository it was run in ($other_p)"
  printf '%s\n' "$out" | grep -F "$work_p" >/dev/null || cf "(a) the refusal does not name the project the tool belongs to ($work_p)"
  rc=0; ( cd "$other" && "$mv" --help >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 0 ] || cf "(b control) --help from another repository exited $rc"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — WHAT THE MOVER'S HEADER AND ITS NEIGHBOURS SAY, HELD TO WHAT THEY DO.
# Five small statements the code had drifted from, held as one textual case because each is a sentence over a fact the scripts and contracts already carry:
#   (a) `--landed-at` is "normally passed by finish-pr.sh", since the recovery finish-pr.sh prints after its own checks has the operator pass it by hand (the sha is verified either way);
#   (b) no script types the count of landers ("all five landers"): it says "every lander" (finish-pr.sh and push-retry.sh already do);
#   (c) move-issue.sh does not source progress-record.sh a second time (lib/refuse.sh loads it) and keeps only the no-op fallback;
#   (d) lib/config-lib.sh says QA_COMPLETE_THRESHOLD and PRD_PREFIX are read from scripts/config.sh's text by check-board.sh, so an environment override does not reach them;
#   (e) board-mover.md calls the folder names it uses the reference implementation's defaults, and lists a note holding a newline among its refusals.
# =============================================================================
case_the_movers_header_and_neighbours_say_what_they_do() {
  cf_reset
  local L="move-issue.sh's --landed-at is said to be normally passed by finish-pr.sh; no mover script types a count of landers; move-issue.sh does not re-source progress-record.sh; config-lib.sh names the two knobs check-board reads from text; board-mover.md says its folder names are defaults and lists the newline refusal"
  make_sandbox
  local mv="$SB_WORK/scripts/move-issue.sh" ar="$SB_WORK/scripts/archive.sh" cl="$SB_WORK/scripts/lib/config-lib.sh" bm="$REAL_REPO_ROOT/process/contracts/board-mover.md" n cov=""
  [ -f "$mv" ] && [ -f "$cl" ] || { skp "$L" "move-issue.sh or config-lib.sh absent"; teardown; return; }
  grep -F 'For finish-pr.sh only' "$mv" >/dev/null && cf "(a) the usage still says --landed-at is 'For finish-pr.sh only'"
  grep -F 'Normally passed by finish-pr.sh' "$mv" >/dev/null || cf "(a) the usage does not say --landed-at is normally passed by finish-pr.sh"
  n="$(grep -c 'all five landers' "$mv" "$ar" 2>/dev/null | awk -F: '{ s += $2 } END { print s + 0 }')"
  [ "$n" -eq 0 ] || cf "(b) $n line(s) of move-issue.sh and archive.sh still type 'all five landers'"
  n="$(grep -cE '^[[:space:]]*(if .*)?\. "\$SCRIPT_DIR/lib/progress-record\.sh"' "$mv" || true)"
  [ "${n:-0}" -eq 0 ] || cf "(c) move-issue.sh still sources lib/progress-record.sh itself ($n line(s)); lib/refuse.sh loads it"
  grep -E 'command -v kit_progress.*\|\| *kit_progress\(\)' "$mv" >/dev/null || cf "(c) move-issue.sh has no 'command -v kit_progress || kit_progress() { :; }' fallback"
  grep -F 'read by check-board.sh from scripts/config.sh' "$cl" >/dev/null || cf "(d) config-lib.sh does not say check-board.sh reads QA_COMPLETE_THRESHOLD and PRD_PREFIX from scripts/config.sh's text"
  if [ -f "$bm" ]; then
    grep -F "reference implementation's defaults" "$bm" >/dev/null || cf "(e) board-mover.md does not call its folder names the reference implementation's defaults"
    grep -F 'holds a newline' "$bm" >/dev/null || cf "(e) board-mover.md does not list a note holding a newline among its refusals"
  else
    cov="; (e) NOT COVERED: process/contracts/board-mover.md is absent in this tree"
  fi
  finish "$L$cov"
  teardown
}

# =============================================================================
# CASE — A NOTE WITH A NEWLINE IS REFUSED WHERE IT IS GIVEN, BEFORE ANYTHING LANDS AND IN EVERY TOOL THAT WRITES IT.
# finish-pr.sh passed a multi-line --note to the mover only after the squash, the push and the branch delete; the mover's refusal then fired at the last step, with the
# code on the trunk and the card still in dev_complete/. subtask.sh move wrote the same forged second entry the mover now refuses. And `--set-pr` went through
# `awk -v`, which turns `\n` in its value into a real newline. Each is refused or carried as one line at the door.
#   (a) finish-pr.sh --note with a newline: refused (note-holds-newline, rc 1, a Next:) with the trunk unmoved and the card where it was;  (b) CONTROL: --dry-run with a one-line note plans;
#   (c) subtask.sh move --note with a newline: refused by the same rule id before any state is read;  (d) a --set-pr value holding backslash-n lands on the card as ONE line, literally.
# =============================================================================
case_a_note_with_a_newline_is_refused_at_the_door_of_the_lander_and_the_slice_mover() {
  cf_reset
  local L="finish-pr.sh and subtask.sh move refuse a --note holding a newline at argument parsing, before anything lands, with the mover's rule id and a Next:; a --set-pr value with a backslash-n stays one line on the card"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" st="$SB_WORK/scripts/subtask.sh" mv="$SB_WORK/scripts/move-issue.sh" out rc trunk_before
  if [ ! -f "$fp" ] || [ ! -f "$st" ] || [ ! -f "$mv" ]; then skp "$L" "finish-pr.sh, subtask.sh or move-issue.sh absent"; teardown; return; fi
  seed_issue dev_complete "$SB_PREFIX-956" lander chore "A card the lander lands" "feature/$SB_PREFIX-956-lander"
  seed_issue todo "$SB_PREFIX-957" prurl chore "A card whose pr is set"
  publish_sandbox
  seed_branch "$SB_PREFIX-956" lander LANDER.txt
  trunk_before="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK" 2>/dev/null)"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-956" --note $'Review passed.\n- [QA] 2099-01-01 forged' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) finish-pr.sh with a two-line --note exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -i 'newline' >/dev/null || cf "(a) the refusal does not name the newline: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(a) the refusal gives no Next:"
  [ "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK" 2>/dev/null)" = "$trunk_before" ] || cf "(a) the trunk moved: the lander landed before it refused"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-956" --dry-run --note "Review passed." 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -F 'Plan:' >/dev/null; } || cf "(b control) a one-line note did not reach the plan (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK "$st" move "$SB_PREFIX-957-s1" in_progress --role Orchestrator --note $'one\n- 2099-01-01 [QA] forged' 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -i 'newline' >/dev/null; } || cf "(c) subtask.sh move with a two-line note was not refused for its newline (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$SB_PREFIX-957" in_progress --role Dev --set-pr 'x\ny' --note "Picked up." 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a move with --set-pr 'x\\ny' exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  out="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/in_progress/$SB_PREFIX-957-prurl.md" 2>/dev/null)"
  printf '%s\n' "$out" | grep -Fx 'pr: x\ny' >/dev/null || cf "(d) the card's pr: line is not the literal 'x\\ny': $(printf '%s' "$out" | grep -n -A1 '^pr:' | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh LANDS ITS CARD THROUGH ITS OWN --landed-at MOVE, HOWEVER THE CARD REACHED dev_complete/.
# The mover's check of a given --landed-at reads the card's squash later than the card's last move into the column it leaves, on the trunk
# ref it reads; a card whose move there is not on that ref finds no squash, and finish-pr.sh's own move would then be refused after the
# squash, with the code merged and the card in dev_complete/. This pins the route end to end for each way a card reaches dev_complete/.
#   (s) a card created in dev_complete/;  (m) a card moved there by move-issue.sh as Dev;  (r) a card sent back to in_progress/ and moved
#   there again;  (n) a card whose branch renames its file inside dev_complete/, so the squash is the commit that adds the path the mover reads.
#   Each: finish-pr.sh exits 0, the card is in qa_complete/ on the trunk, the mover says it skipped the check, and the record
#   carries qa_check=skipped-landed-at:<the squash finish-pr.sh wrote, 12 characters>.
# =============================================================================
_mn_fpr_lands() {  # <row> <id> <slug> [<slug the card lands under>] — run finish-pr.sh on the card and check the landing and its record
  local row="$1" id="$2" slug="$3" at="${4:-$3}" out rc sq
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$row" ./scripts/finish-pr.sh "$id" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || { cf "($row) finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"; return; }
  origin_has_path "progress/qa_complete/$id-$at.md" || cf "($row) the card is not in qa_complete/ on the trunk"
  case "$out" in *"QA Verdict check skipped"*) : ;; *) cf "($row) the mover did not say it skipped the check: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)" ;; esac
  sq="$(git -C "$SB_WORK" log "origin/$SB_TRUNK" --fixed-strings --grep="(squash-merge feature/$id-$slug)" --format=%H -1 2>/dev/null)"
  [ -n "$sq" ] || { cf "($row) no squash commit of feature/$id-$slug on the trunk"; return; }
  grep -F "qa_check=skipped-landed-at:${sq:0:12}" "$SB_TMP/rec-$row"/*.tsv >/dev/null 2>&1 \
    || cf "($row) no record carries qa_check=skipped-landed-at:${sq:0:12}: $(cat "$SB_TMP/rec-$row"/*.tsv 2>/dev/null | grep -F 'event=move' | cut -c1-300)"
}

case_finish_pr_lands_through_its_own_landed_at_move_however_the_card_reached_dev_complete() {
  cf_reset
  local L="finish-pr.sh lands a card created in dev_complete/, one moved there by the mover, one sent back and moved there again, and one whose branch renames its file there, each through its own --landed-at move: exit 0, the card in qa_complete/, the skip said and recorded with the squash it wrote"
  make_sandbox
  local ids="$SB_PREFIX-1001" idm="$SB_PREFIX-1002" idr="$SB_PREFIX-1003" idn="$SB_PREFIX-1004" out rc t
  seed_issue dev_complete "$ids" seeded chore "Created in dev_complete" "feature/$ids-seeded"
  seed_issue in_progress "$idm" moved chore "Moved into dev_complete" "feature/$idm-moved"
  seed_issue in_progress "$idr" recut chore "Sent back and moved again" "feature/$idr-recut"
  seed_issue dev_complete "$idn" renamed chore "Renamed on its branch" "feature/$idn-renamed"
  publish_sandbox
  git -C "$SB_WORK" checkout -q -b "feature/$idn-renamed" "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (n) no branch"
  git -C "$SB_WORK" mv "progress/dev_complete/$idn-renamed.md" "progress/dev_complete/$idn-renamed-file.md" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (n) the rename failed"
  echo "a real change" > "$SB_WORK/PIN-$idn.txt"; git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m "[Dev] $idn: rename the card and add a real change" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (n) the branch commit failed"
  git -C "$SB_WORK" push -q -u origin "feature/$idn-renamed" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (n) the branch push failed"
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  seed_branch "$ids" seeded "PIN-$ids.txt"
  seed_branch "$idm" moved "PIN-$idm.txt"
  seed_branch "$idr" recut "PIN-$idr.txt"
  _mn_fpr_lands s "$ids" seeded
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$idm" dev_complete --role Dev --note "ready" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: (m) the move into dev_complete/ failed (exit $rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (m) the pull after the move failed"
  _mn_fpr_lands m "$idm" moved
  for t in dev_complete in_progress dev_complete; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$idr" "$t" --role Dev --note "re-cut: $t" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: (r) the move into $t/ failed (exit $rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (r) the pull after the move failed"
  done
  _mn_fpr_lands r "$idr" recut
  _mn_fpr_lands n "$idn" renamed renamed-file
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A BARE MOVE OF A LANDED CARD RECORDS ITS SQUASH; A SECOND LANDING REFUSES; A GIVEN --landed-at MUST BE ONE OF THE CARD'S OWN.
# A card landed by a squash in finish-pr.sh's form and moved to qa_complete/ with no --landed-at left no record of the landing. The mover now reads
# every squash of the card later than its last move into the column it leaves (lib/branch-rev.sh kit_landed_squashes): one is recorded and named
# in a Note while every check a bare move runs still runs; two or more refuse; a given --landed-at is accepted only when it is one of them.
#   (a) one squash, a filled verdict, a bare move: the Note, qa_check=verdict-checked, landed_at=derived:<sha12>, the card in qa_complete/;
#   (a2) one squash, the verdict table the template: the Note, then the verdict check's refusal, nothing moved;
#   (b) two squashes: landed-at-ambiguous, exit 1, nothing moved, a ./scripts/move-issue.sh … --squash line per squash; one printed line lands it,
#       every check run (qa_check=verdict-checked, landed_at=chosen:<sha12>);
#   (b2) two squashes and the template table: the printed --squash line is still refused by the verdict check;
#       (b) and (b2) follow a line each with a late writer (_mn_late_writer), so one of the two finds its squash before its list is written out;
#   (c) CONTROL, no squash: no Note, qa_check=verdict-checked, no landed_at;
#   (d) a squash older than the card's last move into dev_complete/ (a re-cut card): --landed-at it refuses landed-at-unverified, and the bare
#       move takes (c)'s path;
#   (e) --landed-at naming another card's squash whose title quotes this id refuses landed-at-unverified;
#   (f) --landed-at naming the one squash is accepted: qa_check=skipped-landed-at, landed_at=given:<sha12>;
#   (g) a red trunk gate refuses a derived move and a --squash move;  (h) a refusing move check on the trunk refuses both;
#   (i) in a shallow clone, a bare move that finds no squash and a --landed-at refusal each say the clone is shallow and name git fetch --deepen.
# =============================================================================
_mn_squash() {  # <id> <title> <branch> — a squash commit in finish-pr.sh's form on the trunk, pushed; prints its sha
  sbcommit --allow-empty -q -m "[QA] $1: $2 (squash-merge $3)" >/dev/null 2>&1 || _fixture_die "_mn_squash: the commit for $1 failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "_mn_squash: the push for $1 failed"
  git -C "$SB_WORK" rev-parse HEAD
}
_mn_move() {  # <row> <id> [args…] — a move to qa_complete as QA; sets _MN_OUT and _MN_RC
  local row="$1" id="$2"; shift 2
  _MN_RC=0; _MN_OUT="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-$row" ./scripts/move-issue.sh "$id" qa_complete --role QA --note "Review PASS" "$@" 2>&1 )" || _MN_RC=$?
  git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1 || true
}
_mn_rec() { cat "$SB_TMP/rec-$1"/*.tsv 2>/dev/null | grep -F 'event=move'; }   # <row> — the row's move records
_mn_short() { printf '%s' "$1" | tr '\n' '|' | cut -c1-400; }
_mn_late_writer() {  # <file> — a BASH_ENV whose printf sends the last line of a text down a pipe late: a reader that stopped early is gone by then, as on a loaded machine
  cat > "$1" <<'LATE'
printf() {
  if [ "$1" != -v ] && [ -p /dev/stdout ]; then
    local o b; o="$(builtin printf "$@"; echo x)"; o="${o%x}"; b="${o%$'\n'}"
    case "$b" in *$'\n'*) builtin printf '%s\n' "${b%$'\n'*}"; sleep 0.05; builtin printf '%s' "${b##*$'\n'}${o#"$b"}"; return ;; esac
    builtin printf '%s' "$o"; return
  fi
  builtin printf "$@"
}
LATE
}

case_a_bare_move_of_a_landed_card_records_its_squash_and_a_given_landed_at_must_be_its_own() {
  cf_reset
  local L="move-issue.sh qa_complete with no --landed-at records the card's one squash later than its move into dev_complete/ (a Note, landed_at=derived) and runs every check (a, a2, g, h); two refuse with a --squash route per squash that runs every check too (b, b2, g, h); none is older than a re-cut (d); a given --landed-at must be one of the card's own squashes (d, e) and is recorded (f); a shallow clone is named (i)"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local p="$SB_PREFIX" sa sa2 sb1 sb2 sd se sf out rc cmd n t s
  local ida="$p-1011" ida2="$p-1012" idb="$p-1013" idc="$p-1014" idd="$p-1015" ide="$p-1016" idf="$p-1017"
  local idb2="$p-1020" idg="$p-1021" idg2="$p-1022" idh="$p-1023" idh2="$p-1024" idi="$p-1025" sb21 sb22 sg sg2 sh sh2 si
  seed_issue dev_complete "$ida" one chore "One squash" "feature/$ida-one"
  _mvq_seed_template "$ida2" tmpl "One squash, template table"
  seed_issue dev_complete "$idb" two chore "Two squashes" "feature/$idb-two"
  seed_issue dev_complete "$idc" none chore "No squash"
  seed_issue dev_complete "$idd" recut chore "Re-cut after its squash" "feature/$idd-recut"
  seed_issue dev_complete "$ide" quoted chore "Quoted by another card's squash" "feature/$ide-quoted"
  seed_issue dev_complete "$idf" given chore "Given its squash" "feature/$idf-given"
  _mvq_seed_template "$idb2" tmpl2 "Two squashes, template table"
  seed_issue dev_complete "$idg" gate chore "Derived, red gate"
  seed_issue dev_complete "$idg2" gate2 chore "Chosen, red gate"
  seed_issue dev_complete "$idh" check chore "Derived, move check"
  seed_issue dev_complete "$idh2" check2 chore "Chosen, move check"
  seed_issue dev_complete "$idi" shallow chore "In a shallow clone"
  publish_sandbox
  sa="$(_mn_squash "$ida" "One squash" "feature/$ida-one")"
  sa2="$(_mn_squash "$ida2" "One squash, template table" "feature/$ida2-tmpl")"
  sb1="$(_mn_squash "$idb" "Two squashes" "feature/$idb-two")"
  sb2="$(_mn_squash "$idb" "Two squashes again" "feature/$idb-two-b")"
  sd="$(_mn_squash "$idd" "Re-cut after its squash" "feature/$idd-recut")"
  se="$(_mn_squash "$p-1019" "Mentions [x] $ide: in its title" "feature/$p-1019-other")"
  sf="$(_mn_squash "$idf" "Given its squash" "feature/$idf-given")"
  sb21="$(_mn_squash "$idb2" "Two squashes, template table" "feature/$idb2-tmpl2")"
  sb22="$(_mn_squash "$idb2" "Two squashes, template table, again" "feature/$idb2-tmpl2-b")"
  sg="$(_mn_squash "$idg" "Derived, red gate" "feature/$idg-gate")"
  _mn_squash "$idg2" "Chosen, red gate" "feature/$idg2-gate2" >/dev/null
  sg2="$(_mn_squash "$idg2" "Chosen, red gate, again" "feature/$idg2-gate2-b")"
  sh="$(_mn_squash "$idh" "Derived, move check" "feature/$idh-check")"
  _mn_squash "$idh2" "Chosen, move check" "feature/$idh2-check2" >/dev/null
  sh2="$(_mn_squash "$idh2" "Chosen, move check, again" "feature/$idh2-check2-b")"
  si="$(_mn_squash "$idi" "In a shallow clone" "feature/$idi-shallow")"
  for t in in_progress dev_complete; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$idd" "$t" --role Dev --note "re-cut: $t" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: (d) the re-cut move into $t/ failed (exit $rc): $(_mn_short "$out")"
    git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) the pull after the re-cut failed"
  done

  # (a)
  _mn_move a "$ida"
  [ "$_MN_RC" -eq 0 ] || cf "(a) the bare move of a landed card exited $_MN_RC: $(_mn_short "$_MN_OUT")"
  case "$_MN_OUT" in *"Note: found $ida's squash ${sa:0:12} "*) : ;; *) cf "(a) no Note naming the squash ${sa:0:12}: $(_mn_short "$_MN_OUT")" ;; esac
  _mn_rec a | grep -F 'qa_check=verdict-checked' >/dev/null || cf "(a) the record does not say the verdict was checked: $(_mn_rec a | cut -c1-300)"
  _mn_rec a | grep -F "landed_at=derived:${sa:0:12}" >/dev/null || cf "(a) the record carries no landed_at=derived:${sa:0:12}: $(_mn_rec a | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-one.md" || cf "(a) the card is not in qa_complete/"
  # (a2)
  _mn_move a2 "$ida2"
  [ "$_MN_RC" -ne 0 ] || cf "(a2) a template verdict landed on a derived squash: the derived landing took the --landed-at exemption"
  case "$_MN_OUT" in *"Note: found $ida2's squash ${sa2:0:12} "*) : ;; *) cf "(a2) no Note naming the squash ${sa2:0:12} before the refusal: $(_mn_short "$_MN_OUT")" ;; esac
  grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-a2"/*.tsv 2>/dev/null || cf "(a2) the verdict check did not refuse: $(_mn_short "$_MN_OUT")"
  origin_has_path "progress/dev_complete/$ida2-tmpl.md" || cf "(a2) the card left dev_complete/"
  # (b)
  _mn_late_writer "$SB_TMP/late.sh"
  _mn_move b "$idb"
  [ "$_MN_RC" -eq 1 ] || cf "(b) two squashes: the move exited $_MN_RC, not 1: $(_mn_short "$_MN_OUT")"
  grep -q 'refusal=landed-at-ambiguous' "$SB_TMP/rec-b"/*.tsv 2>/dev/null || cf "(b) no record carries refusal=landed-at-ambiguous: $(_mn_short "$_MN_OUT")"
  origin_has_path "progress/dev_complete/$idb-two.md" || cf "(b) the card left dev_complete/"
  for s in "$sb1" "$sb2"; do
    n="$(printf '%s\n' "$_MN_OUT" | grep -cF "./scripts/move-issue.sh $idb qa_complete --role QA --squash $s")"
    [ "$n" -ge 1 ] || cf "(b) no ./scripts/move-issue.sh line names --squash ${s:0:12}: $(_mn_short "$_MN_OUT")"
  done
  case "$_MN_OUT" in *"--landed-at $sb1"*|*"--landed-at $sb2"*) cf "(b) the refusal prints a --landed-at route, which skips the checks: $(_mn_short "$_MN_OUT")" ;; esac
  cmd="$(printf '%s\n' "$_MN_OUT" | sed -n "s|.*\(\./scripts/move-issue.sh $idb qa_complete --role QA --squash $sb2\)[[:space:]]*$|\1|p" | head -1)"
  if [ -n "$cmd" ]; then
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-b1" BASH_ENV="$SB_TMP/late.sh" bash -c "$cmd --note 'Review PASS'" ) >"$SB_TMP/follow-b.out" 2>&1 </dev/null || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) the printed line failed (exit $rc): $(_mn_short "$(cat "$SB_TMP/follow-b.out")")"
    origin_has_path "progress/qa_complete/$idb-two.md" || cf "(b) the printed line did not land the card"
    _mn_rec b1 | grep -F 'qa_check=verdict-checked' >/dev/null || cf "(b) the --squash move did not run the verdict check: $(_mn_rec b1 | cut -c1-300)"
    _mn_rec b1 | grep -F "landed_at=chosen:${sb2:0:12}" >/dev/null || cf "(b) the record carries no landed_at=chosen:${sb2:0:12}: $(_mn_rec b1 | cut -c1-300)"
  else
    cf "(b) no printed --squash line to follow, whole, in: $(_mn_short "$_MN_OUT")"
  fi
  # (b2)
  _mn_move b2 "$idb2"
  cmd="$(printf '%s\n' "$_MN_OUT" | sed -n "s|.*\(\./scripts/move-issue.sh $idb2 qa_complete --role QA --squash $sb21\)[[:space:]]*$|\1|p" | head -1)"
  if [ -n "$cmd" ]; then
    rc=0; ( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-b2f" BASH_ENV="$SB_TMP/late.sh" bash -c "$cmd --note 'Review PASS'" ) >"$SB_TMP/follow-b2.out" 2>&1 </dev/null || rc=$?
    [ "$rc" -ne 0 ] || cf "(b2) the printed --squash line landed a template verdict: it took the --landed-at exemption"
    grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-b2f"/*.tsv 2>/dev/null || cf "(b2) the verdict check did not refuse the --squash move: $(_mn_short "$(cat "$SB_TMP/follow-b2.out")")"
    origin_has_path "progress/dev_complete/$idb2-tmpl2.md" || cf "(b2) the card left dev_complete/"
  else
    cf "(b2) no printed --squash line to follow in: $(_mn_short "$_MN_OUT")"
  fi
  # (c)
  _mn_move c "$idc"
  [ "$_MN_RC" -eq 0 ] || cf "(c) the control move exited $_MN_RC: $(_mn_short "$_MN_OUT")"
  case "$_MN_OUT" in *"Note: found "*) cf "(c) a card with no squash got a landing Note: $(_mn_short "$_MN_OUT")" ;; esac
  _mn_rec c | grep -F 'qa_check=verdict-checked' >/dev/null || cf "(c) the record does not say the verdict was checked: $(_mn_rec c | cut -c1-300)"
  _mn_rec c | grep -F 'landed_at=' >/dev/null && cf "(c) a card with no squash records a landed_at: $(_mn_rec c | cut -c1-300)"
  # (d)
  _mn_move d1 "$idd" --landed-at "$sd"
  [ "$_MN_RC" -ne 0 ] || cf "(d) --landed-at naming a squash older than the card's last move into dev_complete/ was accepted"
  grep -q 'refusal=landed-at-unverified' "$SB_TMP/rec-d1"/*.tsv 2>/dev/null || cf "(d) no record carries refusal=landed-at-unverified: $(_mn_short "$_MN_OUT")"
  _mn_move d2 "$idd"
  [ "$_MN_RC" -eq 0 ] || cf "(d) the bare move of the re-cut card exited $_MN_RC: $(_mn_short "$_MN_OUT")"
  case "$_MN_OUT" in *"Note: found "*) cf "(d) the re-cut card's older squash was taken as its landing: $(_mn_short "$_MN_OUT")" ;; esac
  _mn_rec d2 | grep -F 'landed_at=' >/dev/null && cf "(d) the re-cut card records a landed_at: $(_mn_rec d2 | cut -c1-300)"
  # (e)
  _mn_move e "$ide" --landed-at "$se"
  [ "$_MN_RC" -ne 0 ] || cf "(e) --landed-at naming another card's squash that quotes $ide was accepted"
  grep -q 'refusal=landed-at-unverified' "$SB_TMP/rec-e"/*.tsv 2>/dev/null || cf "(e) no record carries refusal=landed-at-unverified: $(_mn_short "$_MN_OUT")"
  origin_has_path "progress/dev_complete/$ide-quoted.md" || cf "(e) the card left dev_complete/"
  # (f)
  _mn_move f "$idf" --landed-at "$sf"
  [ "$_MN_RC" -eq 0 ] || cf "(f) --landed-at naming the card's one squash exited $_MN_RC: $(_mn_short "$_MN_OUT")"
  # What the mover says it knows: the checks are skipped on the flag's word; not that finish-pr.sh checked this card.
  case "$_MN_OUT" in *"finish-pr.sh checked $idf"*) cf "(f) the mover says finish-pr.sh checked the card, which it does not know: $(_mn_short "$_MN_OUT")" ;; esac
  [ "$(printf '%s\n' "$_MN_OUT" | grep -cF 'skipped: --landed-at says finish-pr.sh ran ')" = 2 ] || cf "(f) the two skips do not each say they rest on --landed-at's word: $(_mn_short "$_MN_OUT")"
  _mn_rec f | grep -F "qa_check=skipped-landed-at:${sf:0:12}" >/dev/null || cf "(f) the record does not say the check was skipped: $(_mn_rec f | cut -c1-300)"
  _mn_rec f | grep -F "landed_at=given:${sf:0:12}" >/dev/null || cf "(f) the record carries no landed_at=given:${sf:0:12}: $(_mn_rec f | cut -c1-300)"
  # (g) a red trunk gate: the derived and the chosen landing both run it.
  MOVE_ISSUE_GATE_CMD=false _mn_move g "$idg"
  [ "$_MN_RC" -ne 0 ] || cf "(g) a red trunk gate did not refuse a derived move"
  grep -q 'refusal=qa-complete-gate-' "$SB_TMP/rec-g"/*.tsv 2>/dev/null || cf "(g) the derived move was not refused by the trunk gate: $(_mn_short "$_MN_OUT")"
  MOVE_ISSUE_GATE_CMD=false _mn_move g2 "$idg2" --squash "$sg2"
  [ "$_MN_RC" -ne 0 ] || cf "(g) a red trunk gate did not refuse a --squash move"
  grep -q 'refusal=qa-complete-gate-' "$SB_TMP/rec-g2"/*.tsv 2>/dev/null || cf "(g) the --squash move was not refused by the trunk gate: $(_mn_short "$_MN_OUT")"
  : "$sg"
  # (h) a refusing move check on the trunk: the derived and the chosen landing both run it.
  mkdir -p "$SB_WORK/scripts/move-check.d/qa_complete"
  printf '%s\n' '#!/usr/bin/env bash' "echo 'PROBE-MN-CHECK refuses every move'" 'exit 3' > "$SB_WORK/scripts/move-check.d/qa_complete/10-never.sh"
  chmod +x "$SB_WORK/scripts/move-check.d/qa_complete/10-never.sh"
  git -C "$SB_WORK" add -A scripts >/dev/null 2>&1
  sbcommit -q -m "[Dev] $p-1026: a move check that refuses" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (h) the move check commit failed"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (h) the move check push failed"
  _mn_move h "$idh"
  { [ "$_MN_RC" -ne 0 ] && grep -q 'refusal=move-check-refused' "$SB_TMP/rec-h"/*.tsv 2>/dev/null; } || cf "(h) the move check did not refuse a derived move (exit $_MN_RC): $(_mn_short "$_MN_OUT")"
  _mn_move h2 "$idh2" --squash "$sh2"
  { [ "$_MN_RC" -ne 0 ] && grep -q 'refusal=move-check-refused' "$SB_TMP/rec-h2"/*.tsv 2>/dev/null; } || cf "(h) the move check did not refuse a --squash move (exit $_MN_RC): $(_mn_short "$_MN_OUT")"
  : "$sh"
  git -C "$SB_WORK" rm -q -f "scripts/move-check.d/qa_complete/10-never.sh" >/dev/null 2>&1
  sbcommit -q -m "[Dev] $p-1026: remove the move check" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (h) the move check removal push failed"
  # (i) a shallow clone of the trunk: the card's squash is past its history.
  local shc="$SB_TMP/shallow" sho
  git clone -q --depth 1 --branch "$SB_TRUNK" "file://$SB_ORIGIN" "$shc" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (i) the shallow clone failed"
  git -C "$shc" config user.email t@example.com; git -C "$shc" config user.name t
  git -C "$shc" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
  [ "$(git -C "$shc" rev-parse --is-shallow-repository 2>/dev/null)" = true ] || _fixture_die "${FUNCNAME[0]}: (i) the clone is not shallow"
  for t in i1 i2; do
    rc=0
    if [ "$t" = i1 ]; then sho="$( cd "$shc" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-$t" ./scripts/move-issue.sh "$idi" qa_complete --role QA --note "Review PASS" --landed-at "$si" 2>&1 )" || rc=$?
    else sho="$( cd "$shc" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/rec-$t" ./scripts/move-issue.sh "$idi" qa_complete --role QA --note "Review PASS" 2>&1 )" || rc=$?; fi
    { printf '%s\n' "$sho" | grep -i 'shallow' >/dev/null && printf '%s\n' "$sho" | grep -F 'git fetch --deepen' >/dev/null; } \
      || cf "(i) $t in a shallow clone does not say the clone is shallow and name git fetch --deepen (exit $rc): $(_mn_short "$sho")"
  done
  finish "$L"
  teardown
}
