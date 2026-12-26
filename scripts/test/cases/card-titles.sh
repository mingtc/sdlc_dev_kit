# KIT-CLASS: MIXED — self-test harness, card-title cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/card-titles.sh — sourced by scripts/test/run.sh, never run on its own.
# Pins the card `title:` rules across the templates, the one reader and subtask.sh. Plus the day-one homes and role exceptions that ride with them.
# =============================================================================

# CASE — the five card templates ship a QUOTED title placeholder, and the reader returns the bare text.
# The expected values are typed here, never derived from the card read.
case_card_title_templates_quote_and_the_reader_strips() {
  cf_reset
  local t f got lib="$REAL_REPO_ROOT/scripts/lib/card-field.sh" d row want
  for t in ISSUE BUG REFACTOR SUBTASK PRD; do
    f="$REAL_REPO_ROOT/.claude/templates/$t.template.md"
    [ -f "$f" ] || { _member_removed ".claude/templates/$t.template.md" || cf "(precondition) no $t.template.md in this tree"; continue; }
    grep -E '^title: "<[^>]+>"$' "$f" >/dev/null || cf "$t.template.md: the title: line is not a quoted <placeholder>"
  done
  d="$(mktemp -d)"; _scratch_register "$d"
  # row: <title line> | <wanted --raw value>
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    want="${row#*@@}"; printf -- '---\nid: X-1\n%s\n---\nbody\n' "${row%%@@*}" > "$d/c.md"
    got="$( . "$lib"; kit_card_field "$d/c.md" title --raw )"
    [ "$got" = "$want" ] || cf "reader: '${row%%@@*}' returned '$got', want '$want'"
  done <<'ROWS'
title: "Today list: sort"@@Today list: sort
title: Plain@@Plain
title: "a \"b\""@@a "b"
title: "keeps # hash"@@keeps # hash
title: He said "hi"@@He said "hi"
title: "unterminated@@"unterminated
title: "<one-line summary>"@@<one-line summary>
ROWS
  rm -rf "$d"
  finish "card templates quote title:, and kit_card_field --raw strips one pair of outer double quotes (and \\\") and leaves an unquoted title unchanged"
}

# CASE — archive.sh prints a quoted-title card's bare title, with no quote marks.
case_archive_index_row_carries_the_bare_title() {
  cf_reset
  make_sandbox
  seed_issue qa_complete "$SB_PREFIX-270" colon chore '"Today list: sort by due date"'
  publish_sandbox
  local out
  out="$( cd "$SB_WORK" && "$SB_WORK/scripts/archive.sh" --dry-run 2>&1 )"
  printf '%s\n' "$out" | grep -F "$SB_PREFIX-270 [chore] Today list: sort by due date" >/dev/null \
    || cf "the index row does not carry the bare title: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F '"Today list' >/dev/null && cf "the index row carries the title's quote marks"
  finish "archive.sh --dry-run prints a quoted title without its quote marks"
  teardown
}

# CASE — subtask.sh new writes a title holding ': ', a quote and a backslash as a YAML-valid line.
case_subtask_new_quotes_a_colon_title() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh new quotes a colon title" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  seed_issue todo "$SB_PREFIX-880" parent feature "Parent"
  publish_sandbox
  local out rc=0 card want='Floor: say "hi" \ done'
  out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-880" s1 floor --title "$want" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || { cf "subtask.sh new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; finish "subtask title quoting"; teardown; return; }
  card="$(ls "$SB_WORK"/progress/subtasks/"$SB_PREFIX-880"/todo/*-s1-*.md 2>/dev/null | head -1)"
  [ -f "$card" ] || cf "no slice card was written"
  grep -F -x 'title: "Floor: say \"hi\" \\ done"' "$card" >/dev/null || cf "the title: line is not the quoted, escaped form: $(grep '^title:' "$card")"
  [ "$( . "$REAL_REPO_ROOT/scripts/lib/card-field.sh"; kit_card_field "$card" title --raw )" = "$want" ] \
    || cf "kit_card_field does not read the title back as typed"
  finish "subtask.sh new writes a colon-bearing title double-quoted with \\ and \" escaped, and the reader returns it as typed"
  teardown
}

# CASE — the day-one homes and role exceptions exist where their readers look.
case_day_one_homes_and_role_exception_wordings() {
  cf_reset
  local r="$REAL_REPO_ROOT"
  # PROJECT.md's blank is the adopter's to fill: judged only while the shipped blank is still there.
  if grep -F 'Read vs write separation' "$r/PROJECT.md" | grep -F '<which credential' >/dev/null; then
    grep -F 'Read vs write separation' "$r/PROJECT.md" | grep -F 'requirements/DECISIONS.md' >/dev/null \
      || cf "PROJECT.md's read/write-separation blank does not name requirements/DECISIONS.md"
  fi
  grep -E '^\| \*\*6\*\*' "$r/process/SEED.md" | grep -E 'verbatim' | grep -F 'dev/README.md' >/dev/null \
    || cf "SEED step 6 does not say to save the brief verbatim and index it in dev/README.md"
  grep -F 'dated status snapshot' "$r/.claude/roles/qa.md" >/dev/null || cf "qa.md has no status-snapshot sentence"
  grep -F "rewrites that AC" "$r/.claude/roles/pm.md" | grep -F 'todo/' | grep -F 'new story' >/dev/null \
    || cf "pm.md's Out-of-scope sentence does not scope itself to todo/ and name a new story for delivered work"
  finish "PROJECT.md names the register home, SEED step 6 saves the brief, qa.md separates a snapshot from a promise, pm.md says an Out-of-scope line rewrites an AC in todo/"
}
