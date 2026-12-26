# KIT-CLASS: MIXED — self-test harness, ask.sh and the unattended launch profile cases. See
# process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/ask.sh — sourced by scripts/test/run.sh, never run on its own.
# scripts/ask.sh, driven against a sandbox carrying a SYNTHETIC minimal PROJECT.md (never a copy
# of the real one — see _ask_pm_section) and requirements/DECISIONS.md, plus the two
# .claude/settings*.json.example files read from the real tree (make_sandbox does not copy
# .claude/ — see fixtures.sh).
# =============================================================================

# _ask_pm_section <principal-backtick-span> <channel-backtick-span> — the exact two-line shape
# lib/pm-field.sh's kit_pm_field reads (the KIT-CLASS marker line first, so a tree that DROPS it at
# graduation — SEED's own rule — is not what these cases are testing), NEVER a copy of a real
# PROJECT.md: $REAL_REPO_ROOT/PROJECT.md is unfilled only before day one, and a tree that
# finished day one (the card this family exists for) has already filled it with THAT project's
# own principal — a plant anchored on the unfilled `<who answers…>` shape then silently no-ops
# over a real answer. Synthesizing the section is state-independent of whichever tree this
# harness runs in.
_ask_pm_section() {
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** `%s`\n- **Their channel:** `%s`\n' "$1" "$2"
}

# _ask_fill_pm <dir> — a synthetic PROJECT.md with `principal:` and its channel FILLED.
_ask_fill_pm() {
  local dir="$1"
  _ask_pm_section 'Sam, the owner' 'dev/questions/' > "$dir/PROJECT.md"
}

# _ask_unfilled_pm <dir> — a synthetic PROJECT.md with `principal:` and its channel left as the
# shipped blank shape (`<angle-bracket>`, whole span) — the precondition
# case_ask_refuses_with_no_principal (b) needs, independent of whether the REAL PROJECT.md in
# this tree has already been filled.
_ask_unfilled_pm() {
  local dir="$1"
  _ask_pm_section '<who answers when no PM/human session is watching>' '<the directory or file this project'"'"'s questions go to>' > "$dir/PROJECT.md"
}

# =============================================================================
# CASE — ask.sh --help ANSWERS FIRST, IN ANY POSITION.
# =============================================================================
case_ask_help_answers_first() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_help_answers_first: scripts/ask.sh is not in the sandbox or not executable"

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/ask.sh --help </dev/null 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --help exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *ask.sh*) : ;; *) cf "(a) --help output does not name ask.sh" ;; esac

  out="$( cd "$SB_WORK" && ./scripts/ask.sh --bogus --help </dev/null 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --help after an unknown option exited $rc, want 0 — help must answer BEFORE any argument is interpreted"

  out="$( cd "$SB_WORK" && ./scripts/ask.sh --role Dev --help </dev/null 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) --help after --role exited $rc, want 0"

  finish "ask.sh --help exits 0 and names the tool, in any position, before any other argument is interpreted"
  teardown
}

# =============================================================================
# CASE — ask.sh REFUSES WHEN THE PRINCIPAL IS UNDECLARED, WITH A COUNTABLE RECORD.
# RED FIRST: this case fails on any ask.sh that does not check PROJECT.md's blanks.
# =============================================================================
case_ask_refuses_with_no_principal() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh refuses when principal: is blank/undeclared, with a refusal= record"; teardown; return; }

  # (a) NO PROJECT.md AT ALL.
  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) with no PROJECT.md at all, exited 0 — a question was asked with nowhere declared to send it"
  case "$out" in
    *rincipal*|*PROJECT.md*) : ;;
    *) cf "(a) the refusal does not name PROJECT.md or the principal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  [ -n "$(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)" ] \
    || cf "(a) no progress record was written for the refusal"
  grep -q 'refusal=' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) the refusal's record carries no refusal= extra: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"

  # (b) AN UNFILLED PROJECT.md — the blank is still `<angle-bracket>`. Synthesized
  # (_ask_unfilled_pm), never copied from $REAL_REPO_ROOT/PROJECT.md: on a tree that finished
  # day one that file's principal: is already filled with THIS project's own answer, and this
  # case's premise (unfilled) would silently not hold.
  _ask_unfilled_pm "$SB_WORK"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) with PROJECT.md's principal: unfilled, exited 0"
  [ -z "$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null)" ] \
    || cf "(b) a question file was written despite the principal being unfilled"
  grep -q 'refusal=' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) the refusal's record carries no refusal= extra"

  finish "ask.sh refuses when principal: is blank/undeclared, with a refusal= record, and writes no question file"
  teardown
}

# =============================================================================
# CASE — A `principal:` FILLED WITHOUT BACKTICKS READS AS FILLED, AND ask.sh/[g] AGREE.
# RED FIRST: the unfixed scripts take only the first backtick span after the marker, so a bare
# fill (`PM`) reads as unfilled — [g] withholds graduation and ask.sh refuses.
# Four rows, each through BOTH readers: backticked (passes today too), bare (red today), bare
# `nobody` (read as the literal text, same as a backticked `nobody` already is), and the shipped
# blank (still refused/unfilled in either form). One assertion per row checks the two readers
# AGREE, not just that each individually passes.
# =============================================================================
case_ask_principal_field_reads_either_form() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "a principal: filled without backticks reads as filled, and ask.sh/[g] agree on every row"; teardown; return; }

  # A LIVED signal, or [g] reports "THIS CHECK DID NOT RUN" and never reaches the principal:
  # row at all (same receipt case_check_board_graduation's (b) sub-case seeds).
  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" \
    >> "$SB_WORK/scripts/config.sh"

  # Make every OTHER graduation member discharged, so [g]'s principal: row is the only signal
  # that varies across the four rows below (same recipe case_check_board_graduation's (d) sub-case uses).
  printf '# my project\n' > "$SB_WORK/AGENTS.md"
  printf '# my project\n' > "$SB_WORK/README.md"
  _cb_g_fill_glob_array CODE_GLOBS '  "src/*"'
  _cb_g_fill_glob_array TEST_GLOBS '  # DECLARED EMPTY -- fixture has no test tree.'
  _cb_g_discharge_delete_if_unused
  _cb_g_discharge_gitignore_env

  # _pm_row <principal-field, as it appears after the marker, backticks included if any>
  #   Writes PROJECT.md with that EXACT text after `` `principal:` `` (never through
  #   _ask_pm_section, which commits to one shape) and drives BOTH
  #   readers against it, asserting they agree.
  _pm_row() {
    local label="$1" field="$2" want_filled="$3"   # want_filled: 1 = both read it as filled, 0 = both refuse/unfilled
    printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** %s\n- **Their channel:** `dev/questions/`\n' \
      "$field" > "$SB_WORK/PROJECT.md"
    publish_sandbox

    local ask_rc g_out g_filled
    ( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$label" ./scripts/ask.sh --role Dev "q?" --default "d" >/dev/null 2>&1 ); ask_rc=$?
    g_out="$(cb_run)"
    if printf '%s\n' "$g_out" | _cb_g_section | grep 'PROJECT.md principal:.*declared' >/dev/null; then g_filled=1; else g_filled=0; fi

    if [ "$want_filled" -eq 1 ]; then
      [ "$ask_rc" -eq 0 ] || cf "($label) ask.sh refused on field '$field': $ask_rc"
      [ "$g_filled" -eq 1 ] || cf "($label) [g] read field '$field' as unfilled: $(printf '%s\n' "$g_out" | _cb_g_section | grep principal)"
    else
      [ "$ask_rc" -ne 0 ] || cf "($label) ask.sh accepted field '$field', want refusal"
      [ "$g_filled" -eq 0 ] || cf "($label) [g] read field '$field' as filled, want unfilled"
    fi
    # THE AGREEMENT ASSERTION: whatever either reader decided, it must be the SAME decision —
    # a divergence here is the two-copies-of-one-parser defect even where neither individually
    # matches want_filled above.
    local ask_filled=$([ "$ask_rc" -eq 0 ] && echo 1 || echo 0)
    [ "$ask_filled" = "$g_filled" ] \
      || cf "($label) ask.sh and [g] DISAGREE on field '$field': ask.sh filled=$ask_filled, [g] filled=$g_filled"
  }

  _pm_row backticked '`PM`' 1
  _pm_row bare 'PM' 1
  _pm_row bare-nobody 'nobody' 1
  _pm_row shipped-blank '`<who answers when no PM/human session is watching — a name or role, not a script, or "nobody">`' 0

  # The reader's value itself, which neither caller's verdict shows: emphasis around a bare fill
  # is stripped, and a bare path keeps its own underscores (ask.sh writes to that path).
  . "$SB_WORK/scripts/lib/pm-field.sh"
  local v
  printf -- '- **`principal:`** **PM**\n- **Their channel:** dev/my_questions/\n' > "$SB_TMP/pmf.md"
  v="$(kit_pm_field '`principal:`' "$SB_TMP/pmf.md")"
  [ "$v" = PM ] || cf "kit_pm_field read a bold bare principal as '$v', want 'PM'"
  v="$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$SB_TMP/pmf.md")"
  [ "$v" = dev/my_questions/ ] || cf "kit_pm_field read a bare channel path as '$v', want 'dev/my_questions/'"

  finish "a principal: filled without backticks reads as filled, and ask.sh/[g] agree on every row"
  teardown
}

# =============================================================================
# CASE — A PLACEHOLDER LEFT IN `principal:` READS AS BLANK, THROUGH BOTH READERS.
# RED FIRST: the unfixed readers accept any non-empty, non-`<angle-bracket>` text, so each
# planted form below reads as DECLARED today — [g] reports "declared ✓" and ask.sh proceeds to
# write a question file — even though none carries a real answer. One row per form, through both
# callers; a whitespace-only backtick fill is the shape that motivated this case.
# =============================================================================
case_ask_principal_placeholder_forms_read_as_blank() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "a placeholder left in principal: reads as blank through both ask.sh and [g]"; teardown; return; }

  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" \
    >> "$SB_WORK/scripts/config.sh"
  printf '# my project\n' > "$SB_WORK/AGENTS.md"
  printf '# my project\n' > "$SB_WORK/README.md"
  _cb_g_fill_glob_array CODE_GLOBS '  "src/*"'
  _cb_g_fill_glob_array TEST_GLOBS '  # DECLARED EMPTY -- fixture has no test tree.'
  _cb_g_discharge_delete_if_unused
  _cb_g_discharge_gitignore_env

  # _blank_row <label> <principal-field, exactly as it appears after the marker> — both readers
  # must treat it as UNFILLED: ask.sh refuses, [g] reports missing or unfilled.
  _blank_row() {
    local label="$1" field="$2"
    printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** %s\n- **Their channel:** `dev/questions/`\n' \
      "$field" > "$SB_WORK/PROJECT.md"
    publish_sandbox

    local ask_rc g_out
    ( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$label" ./scripts/ask.sh --role Dev "q?" --default "d" >/dev/null 2>&1 ); ask_rc=$?
    g_out="$(cb_run)"

    [ "$ask_rc" -ne 0 ] \
      || cf "($label) ask.sh accepted field '$field' and wrote a question file — want a refusal, nothing was really answered"
    [ -z "$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null)" ] \
      || cf "($label) ask.sh wrote a question file for field '$field' despite the placeholder"
    printf '%s\n' "$g_out" | _cb_g_section | grep 'PROJECT.md principal:.*missing or unfilled' >/dev/null \
      || cf "($label) [g] did not report field '$field' as missing or unfilled: $(printf '%s\n' "$g_out" | _cb_g_section | grep principal)"
    rm -rf "$SB_WORK/dev/questions"
  }

  _blank_row whitespace-backtick '` `'
  _blank_row tbd-upper '`TBD`'
  _blank_row tbd-lower 'tbd'
  _blank_row tbd-quoted '"TBD"'
  _blank_row tbd-comment 'TBD <!-- ask Sam -->'
  _blank_row fill-in '`[fill in: who answers?]`'
  _blank_row double-brace '`{{ principal }}`'
  _blank_row underscores '`___`'

  # THE CONTROL: a plausible non-answer is NOT this mechanism's job — it must
  # still read as filled, so the rows above are catching SHAPE, not auditing truth.
  local ctl_rc
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** the team\n- **Their channel:** `dev/questions/`\n' \
    > "$SB_WORK/PROJECT.md"
  publish_sandbox
  ( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-control" ./scripts/ask.sh --role Dev "q?" --default "d" >/dev/null 2>&1 ); ctl_rc=$?
  [ "$ctl_rc" -eq 0 ] \
    || cf "(control) ask.sh refused on 'the team' — a plausible non-answer is out of this mechanism's declared scope"

  finish "a TBD, [fill in…], {{ … }}, or underscores-only principal: reads as blank through both ask.sh and [g], same as a whitespace-only backtick fill; a plausible non-answer still reads as filled"
  teardown
}

# =============================================================================
# CASE — ask.sh REFUSES WHEN THE ASKER IS THE DECLARED PRINCIPAL.
# RED FIRST: the unfixed ask.sh never compares --role against principal:, so an asker whose own
# role IS the declared principal gets a question file written and proceeds under its own default
# — the non-blocking route resolving to the asker answering itself under a different hat.
# =============================================================================
case_ask_refuses_when_asker_is_principal() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh refuses when --role equals the declared principal"; teardown; return; }

  # (a) principal: PM (bare, no backticks — already proven to read as filled), asker --role PM.
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** PM\n- **Their channel:** `dev/questions/`\n' \
    > "$SB_WORK/PROJECT.md"

  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/ask.sh --role PM "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) --role PM asking with principal: PM exited 0 — the asker answered itself"
  case "$out" in
    *rincipal*) : ;;
    *) cf "(a) the refusal does not name the principal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  [ -z "$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null)" ] \
    || cf "(a) a question file was written despite the asker being the declared principal"
  grep -q 'refusal=' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) the refusal's record carries no refusal= extra"

  # (b) CASE-INSENSITIVE, trimmed: principal: `  pm  ` (backticked, padded, different case),
  # asker --role PM — still the same seat.
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** `  pm  `\n- **Their channel:** `dev/questions/`\n' \
    > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/ask.sh --role PM "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) case/whitespace-insensitive match: --role PM against principal '  pm  ' exited 0, want refusal"

  # (c) THE CONTROL: a DIFFERENT asker against the same principal: PM still proceeds.
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** PM\n- **Their channel:** `dev/questions/`\n' \
    > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c control) --role Dev asking with principal: PM exited $rc, want 0 — a DIFFERENT asker must still be able to ask: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  finish "ask.sh refuses (naming the principal, with a refusal= record) when --role equals the declared principal, case/whitespace-insensitively, and still lets a different role ask"
  teardown
}

# =============================================================================
# CASE — A PRINCIPAL WRITTEN AS A PHRASE IS STILL THE PRINCIPAL. PROJECT.md invites "a name or role", so
# `the PM role` / `The PM Seat` / `PM role.` name the PM seat: --role PM refuses against each, and a
# different asker still asks. A `nobody: …` principal names no seat and refuses no one. Every row runs
# in the same sandbox; a compare of the whole line against the role would let the phrase through.
# =============================================================================
case_ask_principal_phrase_is_normalised() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_principal_phrase_is_normalised: scripts/ask.sh is not in the sandbox or not executable"
  local out rc phrase n=0
  for phrase in 'the PM role' 'The PM Seat' 'PM role.' 'a PM hat'; do
    n=$((n+1))
    _ask_pm_section "$phrase" 'dev/questions/' > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role PM "q?" --default "d" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "--role PM against principal '$phrase' exited 0 — the asker answered itself"
    grep -q 'refusal=ask-role-is-principal' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
      || cf "principal '$phrase': no refusal=ask-role-is-principal record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
  done
  # The same seat as a person fills the line without the span: quoted, with a remark in parentheses or in a comment.
  for phrase in '"PM"' '`"PM"`' 'PM <!-- wakes at 9 -->' '`PM` <!-- wakes at 9 -->' 'the PM (Sam)' '**PM** (Sam), see `process/MANUAL.md`' 'Sam (`PM`)' 'Sam, the `PM`' \
    'PM, Sam' 'PM - Sam' 'PM—Sam' 'Sam (PM)' 'Sam (the PM), wakes at 9' 'PM: Sam' 'Sam/PM' '“PM”' \
    'PM and Sam' 'Sam and the PM' 'Sam, and the PM' 'PM or Sam' 'Sam OR PM' 'PM & Sam' 'Sam&PM' 'PM + Sam' 'Sam+PM'; do
    n=$((n+1))
    printf '# PROJECT.md\n\n- **`principal:`** %s\n- **Their channel:** `dev/questions/`\n' "$phrase" > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role PM "q?" --default "d" 2>&1 )"; rc=$?
    { [ "$rc" -ne 0 ] && grep -q 'refusal=ask-role-is-principal' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null; } \
      || cf "--role PM against the principal line '$phrase' was not refused as the principal (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
  done
  [ -z "$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null)" ] || cf "a question file was written by a refused ask"

  # THE CONTROLS: a different asker against the phrase, and a principal that names no seat.
  _ask_pm_section 'the PM role' 'dev/questions/' > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c1" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) --role Dev against principal 'the PM role' exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  _ask_pm_section 'nobody: Dev works from the recorded default' 'dev/questions/' > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c2" ./scripts/ask.sh --role Dev "q2?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) --role Dev against a 'nobody: …' principal exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  for phrase in 'nobody (Dev, QA and PM work from the default)' 'no one: Dev, QA work on' 'none (Dev, QA)' 'PM (not QA, Dev)'; do
    n=$((n+1)); _ask_pm_section "$phrase" 'dev/questions/' > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "q$n?" --default "d" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(control) --role Dev against principal '$phrase', which does not name Dev, exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done

  # A name or a longer word that holds `and`, `or` or the role's letters names no seat: <role>|<principal>
  for phrase in 'QA|Andor' 'QA|Oran' 'QA|Orqa and Sam' 'QA|Qaand' 'PM|PMO and Sam' 'PM|Sam or the PM office' 'Dev|Sam and Devlin' 'Dev|Dev-Ops & Sam'; do
    n=$((n+1)); printf '# PROJECT.md\n\n- **`principal:`** %s\n- **Their channel:** `dev/questions/`\n' "${phrase#*|}" > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role "${phrase%%|*}" "q$n?" --default "d" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(control) --role ${phrase%%|*} against principal '${phrase#*|}', which does not name it, exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done

  # A remark that mentions the asking seat is refused too, and the Next gives the way out: the owner cuts the remark.
  # With it cut, the same seat asks. A line that names a person beside the seat is not told that nobody else answers.
  local before after
  before="$(find "$SB_WORK/dev" -type f -name '*-ask.md' | wc -l | tr -d ' ')"
  for phrase in 'Sam (answers PM and QA)' 'Sam, Head of Product and QA' 'Sam, but not Dev or QA'; do
    n=$((n+1)); printf '# PROJECT.md\n\n- **`principal:`** %s\n- **Their channel:** `dev/questions/`\n' "$phrase" > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role QA "q$n?" --default "d" 2>&1 )"; rc=$?
    { [ "$rc" -eq 1 ] && grep -q 'refusal=ask-role-is-principal' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null; } \
      || cf "(remark) --role QA against '$phrase' was not refused as the principal (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
    case "$out" in *"only mentions QA in a remark, the project's OWNER cuts the remark"*"never yours"*) : ;; *) cf "(remark) the refusal against '$phrase' does not say that the owner cuts the remark, and never the asker" ;; esac
  done
  n=$((n+1)); printf '# PROJECT.md\n\n- **`principal:`** PM and Sam\n- **Their channel:** `dev/questions/`\n' > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role PM "q$n?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(beside) --role PM against 'PM and Sam' exited $rc, want 1"
  case "$out" in *"anyone else the line names"*) : ;; *) cf "(beside) the refusal against 'PM and Sam' does not send the question to the other name on the line" ;; esac
  after="$(find "$SB_WORK/dev" -type f -name '*-ask.md' | wc -l | tr -d ' ')"
  [ "$after" -eq "$before" ] || cf "(remark) a refused ask left $((after-before)) question file(s)"
  n=$((n+1)); printf '# PROJECT.md\n\n- **`principal:`** Sam\n- **Their channel:** `dev/questions/`\n' > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role QA "q$n?" --default "d" 2>&1 )"; rc=$?
  after="$(find "$SB_WORK/dev" -type f -name '*-ask.md' | wc -l | tr -d ' ')"
  { [ "$rc" -eq 0 ] && [ "$after" -eq $((before+1)) ]; } || cf "(remark cut) --role QA against 'Sam' exited $rc and left $((after-before)) question file(s), want 0 and 1"

  finish "ask.sh reads a principal written as a phrase ('the PM role', 'The PM Seat', 'PM role.') as the PM seat and refuses --role PM, also beside another name ('PM and Sam'), and a different asker, a 'nobody: …' principal, or a name that only holds such a word, still asks; a seat named in a remark is told that the owner cuts it"
  teardown
}

# =============================================================================
# CASE — THE CHANNEL IS A PATH INSIDE THE REPOSITORY. An absolute channel (which would be re-rooted under
# the repository) and a `..` channel (which would write beside it) refuse with ask-channel-unusable and
# write nothing anywhere. The file form PROJECT.md offers ("the directory or file") is real and --help
# says so. The control is the ordinary directory channel, which files one question.
# =============================================================================
case_ask_channel_stays_inside_the_repository() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_channel_stays_inside_the_repository: scripts/ask.sh is not in the sandbox or not executable"
  local out rc chan n=0 outside_parent; outside_parent="$(dirname "$SB_WORK")"
  for chan in "$SB_TMP/abs-chan/" "../escape-chan/"; do
    n=$((n+1))
    _ask_pm_section 'Sam, the owner' "$chan" > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "channel '$chan': ask.sh exited 0 — a question was filed outside the repository's own tree"
    grep -q 'refusal=ask-channel-unusable' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
      || cf "channel '$chan': no refusal=ask-channel-unusable record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done
  [ ! -e "$SB_WORK$SB_TMP" ] || cf "an absolute channel was re-rooted under the repository ($SB_WORK$SB_TMP)"
  [ ! -e "$SB_TMP/abs-chan" ] || cf "an absolute channel was written to"
  [ ! -e "$outside_parent/escape-chan" ] || cf "a '..' channel wrote a directory beside the repository"

  # THE CONTROL: the ordinary directory channel files one question.
  _ask_fill_pm "$SB_WORK"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the directory channel dev/questions/ exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # --help names the file form.
  out="$( cd "$SB_WORK" && ./scripts/ask.sh --help </dev/null 2>&1 )"
  case "$out" in *appended*) : ;; *) cf "--help does not say a channel that names a file has each question appended" ;; esac

  finish "ask.sh refuses an absolute or '..' channel (ask-channel-unusable) without writing anywhere, still files into dev/questions/, and --help says a channel naming a file has each question appended"
  teardown
}

# =============================================================================
# CASE — THE CHANNEL LINE IS READ AS PROJECT.md SAYS TO WRITE IT, AND NEVER GUESSED. A directory inside the repository, in
# backticks or not, with a remark after it. Each row writes the line, asks once, and says where the question must be: in a new
# file under a directory, at the end of a file, or nowhere, with ask-channel-unusable and a line to copy in the Next.
#   d <dir>  one new *-ask.md in <dir>;  f <file>  appended to <file>;  x  refused, and no file in the tree changed.
# =============================================================================
case_ask_channel_line_is_read_as_project_md_writes_it_and_never_guessed() {
  cf_reset
  make_sandbox
  [ -x "$SB_WORK/scripts/ask.sh" ] || _fixture_die "case_ask_channel_line_is_read_as_project_md_writes_it_and_never_guessed: scripts/ask.sh is not in the sandbox or not executable"
  local out rc row want line n=0 at before after made
  mkdir -p "$SB_WORK/docs/here" "$SB_WORK/notes"
  printf '#!/bin/sh\n# a script of the project\necho run\n' > "$SB_WORK/scripts/move-issue.sh"
  printf 'keep\n' > "$SB_WORK/docs/here/keep.txt"
  printf '# Notes\n\nProse a person wrote.\n' > "$SB_WORK/notes/prose.md"
  printf '# Questions\n\n<!-- each question is appended below -->\n' > "$SB_WORK/notes/empty-questions.md"
  printf '# Question from Dev\n\n**Question:** old?\n\n**To answer:** add it below.\n' > "$SB_WORK/notes/questions.md"
  _tree_sum() { ( cd "$SB_WORK" && find . -path ./.git -prune -o -type f ! -name PROJECT.md ! -path './.progress-records/*' -exec cksum {} + | LC_ALL=C sort ); }
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    want="${row%%|*}"; line="${row#*|}"; n=$((n+1)); at="${want#? }"
    printf '# PROJECT.md\n\n- **`principal:`** `Sam`\n- **Their channel:** %s\n' "$line" > "$SB_WORK/PROJECT.md"
    before="$(_tree_sum)"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "q$n?" --default "d" 2>&1 )"; rc=$?
    after="$(_tree_sum)"
    case "$want" in
      d*) made="$(find "$SB_WORK/$at" -type f -name '*-ask.md' 2>/dev/null | wc -l | tr -d ' ')"
          { [ "$rc" -eq 0 ] && [ "$made" = 1 ]; } || cf "'$line': want one question file in $at/, got $made (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
          find "$SB_WORK" -path "$SB_WORK/.git" -prune -o -type f -name '*-ask.md' -exec rm -f {} + ;;
      f*) { [ "$rc" -eq 0 ] && grep -qF "q$n?" "$SB_WORK/$at" 2>/dev/null; } || cf "'$line': the question was not appended to $at (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
      x)  { [ "$rc" -ne 0 ] && grep -q 'refusal=ask-channel-unusable' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null; } \
            || cf "'$line': not refused with ask-channel-unusable (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
          printf '%s\n' "$out" | grep -F 'Next:' | grep -F -- '- **Their channel:** `dev/questions/`' >/dev/null || cf "'$line': the Next shows no line to write"
          [ "$before" = "$after" ] || cf "'$line': refused, and the tree changed" ;;
    esac
  done <<'ROWS'
d dev/questions|`dev/questions/`
d dev/questions|dev/questions/ (one file per question, see `scripts/move-issue.sh`)
d dev/questions|dev/questions/, one dated file per question
d dev/questions|`dev/questions/` and `scripts/move-issue.sh` lands them
d dev/questions|"dev/questions/" <!-- Sam reads docs/here/ too -->
d dev/questions|one file per question in `dev/questions/`, landed with `scripts/move-issue.sh`.
d docs/questions|`docs/questions`
d docs/questions|docs/questions
d docs/here|docs/here
d docs/here|the docs/here directory
d notes|notes
d dev/questions|[`dev/questions/`](dev/questions/)
d dev/questions|[dev/questions/](dev/questions/), one file per question
d dev/questions|one file per question in [the questions folder](dev/questions/)
d dev/questions|`dev/questions/`, e-mail/Slack
d dev/questions|dev/questions/ and PRs/issues
d dev/questions|in `dev/questions/` (not `docs/here/`)
d dev/questions|`dev/questions/`, then `docs/here/` once answered
d dev/questions|one file per question in `dev/questions/`, read by PM/QA
d dev/questions|one file per question in `dev/questions/`; answers by e-mail/Slack
d dev/questions|The `dev/questions/` directory, checked daily/weekly
d dev/questions|in `dev/questions/`, template process/contracts/ask.md
d dev/questions|in dev/questions/, read by PM/QA
d dev/questions|The PM/owner reads `dev/questions/`
d dev/questions|PM and/or Sam in `dev/questions/`
d dev/questions|Not https://chat.example.com/room/ but `dev/questions/`
d dev/questions|dev/questions, one file per question; answers in docs/here/
d dev/questions|dev/questions — one per file, answers in docs/here/
d dev/questions|in dev/questions (not docs/here/)
d dev/questions|“dev/questions/”, one file per question
d dev/questions|‘dev/questions/’
d dev/questions|dev/questions/—one per file
d new/place|new/place/
f notes/questions.md|`notes/questions.md`
f notes/empty-questions.md|notes/empty-questions.md
f notes/new.md|notes/new.md
x|dev/questions/ or docs/here/
x|`dev/questions/` or `docs/here/`
x|either `dev/questions/` or `docs/here/`
x|`docs/here`, or `dev/questions/`
x|`dev/questions/*.md`
x|`dev/questions/<date>-ask.md`
x|dev/questions/{a,b}/
x|Dev/QA questions go in `dev/questions/`
x|Dev/QA questions: `dev/questions/`
x|dev/QA questions are in docs/here/
x|docs/questions to the owner/
x|dev/questions landing in docs/here/
x|in `dev/questions`, answered in `docs/here/`
x|in `dev/questions/`, never `docs/here/`
x|dev/questions/ and then docs/here/
x|dev/questions or in docs/here/
x|in dev/questions and docs/here/
x|in dev/questions landing in docs/here/
x|not docs/here/ but dev/questions/
x|Slack/Teams
x|github.com/x/y/issues
x|GitHub issues (x/y)
x|fresh/place
x|dev/questions—one per file
x|my notes/questions/
x|`my notes/questions/`, one file per question
x|in `docs/my questions/`
x|docs/my notes/questions/
x|`docs/my questions/`
x|docs/my old questions/ (one file per question)
x|`scripts/move-issue.sh`
x|see `scripts/move-issue.sh`
x|notes/prose.md
x|questions
x|DECLARED NONE
x|n/a
x|the team's chat room
x|https://chat.example.com/room/
ROWS
  finish "ask.sh reads the channel line as PROJECT.md writes it: the directory it opens with, in backticks or not, with a trailing slash or not and any remark after it, or the one directory it holds; it refuses a line that names two directories, none, one whose name holds a space, a bare name or a first folder that is not here or an address, never appends to a file that holds no question, and shows the line to write"
  teardown
}

# =============================================================================
# CASE — SIX ASKS BY ONE ROLE IN ONE SECOND FILE SIX QUESTIONS IN SIX FILES. `date` is frozen so every ask
# draws the same second; the six start together. One file per question is what the contract promises and what
# an answer is tied to, so each file must hold exactly one `**Question` line and the six names must differ.
# =============================================================================
case_ask_same_second_asks_file_one_question_each() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_same_second_asks_file_one_question_each: scripts/ask.sh is not in the sandbox or not executable"
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_TMP/frozen"
  cat > "$SB_TMP/frozen/date" <<'EOS'
#!/bin/sh
case "$*" in *%H%M%S*) echo 2026-01-02T030405Z ;; *) exec /bin/date "$@" ;; esac
EOS
  chmod +x "$SB_TMP/frozen/date"

  local i
  for i in 1 2 3 4 5 6; do
    ( cd "$SB_WORK" && PATH="$SB_TMP/frozen:$PATH" KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "q$i?" --default "d$i" >"$SB_TMP/out-$i" 2>&1 ) &
  done
  wait

  local n_files=0 f n_q bad=0
  for f in "$SB_WORK/dev/questions"/*-ask.md; do
    [ -f "$f" ] || continue
    n_files=$((n_files + 1))
    n_q="$(grep -c '^\*\*Question:\*\*' "$f")"
    [ "$n_q" -eq 1 ] || bad=$((bad + 1))
  done
  [ "$n_files" -eq 6 ] || cf "six same-second asks left $n_files file(s) in dev/questions/, want 6 (one per question)"
  [ "$bad" -eq 0 ] || cf "$bad question file(s) hold other than one **Question line — two asks shared a file"
  for i in 1 2 3 4 5 6; do
    grep -q "ask.sh: question written to" "$SB_TMP/out-$i" || cf "ask $i did not report writing its question: $(tr '\n' '|' < "$SB_TMP/out-$i" | cut -c1-200)"
  done

  finish "six concurrent same-second asks by one role file six question files of one question each"
  teardown
}

# =============================================================================
# CASE — A BACKSLASH IN THE WORKING DEFAULT REACHES THE REGISTER AS TYPED. The default is passed to awk
# through the environment, never `-v`, which turns `\n` into a newline and `\t` into a tab and split the
# Ruling field over two lines. The rows are the escape-shaped default, a trailing backslash, and `&`.
# =============================================================================
case_ask_default_reaches_the_register_byte_for_byte() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_default_reaches_the_register_byte_for_byte: scripts/ask.sh is not in the sandbox or not executable"
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  local dflt out rc n=0 today line nlines
  today="$(date -u +%Y-%m-%d)"
  for dflt in 'read C:\new\table first' 'trailing\' 'a&b \1 plain'; do
    n=$((n+1))
    cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-07 — shared folder policy

**Ruling.** WITHDRAWN 2026-09-20 — revoked pending a new one.
**Why.** No replacement is ruled yet.
**Provenance.** withdrawn 2026-09-20, project log.

---
EOF
    rm -rf "$SB_WORK/dev/questions"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "q?" --default "$dflt" --decision D-07 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "default '$dflt': exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    line="$(grep '^\*\*Ruling\.\*\*' "$SB_WORK/requirements/DECISIONS.md")"
    case "$line" in
      "**Ruling.** WORKING DEFAULT (provisional, asked $today, dev/questions/"*"-Dev-ask.md) — $dflt") : ;;
      *) cf "default '$dflt': the Ruling line is not the typed bytes: $(printf '%s' "$line" | od -c | head -3 | tr '\n' '|')" ;;
    esac
    nlines="$(wc -l < "$SB_WORK/requirements/DECISIONS.md" | tr -d ' ')"
    [ "$nlines" -eq 11 ] || cf "default '$dflt': the register has $nlines lines, want 11 — the Ruling field was split"
    grep -qF -- "$dflt" "$SB_WORK"/dev/questions/*-ask.md || cf "default '$dflt': the question file does not hold it as typed"
  done

  finish "a working default with a backslash, a trailing backslash or an & lands in the register's Ruling line byte for byte, on one line"
  teardown
}

# =============================================================================
# CASE — A CHANNEL THAT RESOLVES OUTSIDE THE REPOSITORY IS REFUSED. A symlinked component, in the directory
# form or the file form, would carry the question out of the tree; a dangling link and a link as the channel
# file are the same. The control is a symlink that resolves INSIDE the repository, which files its question.
# =============================================================================
case_ask_channel_through_a_symlink_out_of_the_repository_is_refused() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_channel_through_a_symlink_out_of_the_repository_is_refused: scripts/ask.sh is not in the sandbox or not executable"
  local outside="$SB_TMP/outside"; mkdir -p "$outside"
  ln -s "$outside" "$SB_WORK/lnk"
  ln -s "$SB_TMP/nowhere" "$SB_WORK/dangling"
  ln -s "$outside/target.md" "$SB_WORK/filelink.md"
  local chan out rc n=0
  for chan in 'lnk/q/' 'lnk/q' 'dangling/q/' 'filelink.md'; do
    n=$((n+1))
    _ask_pm_section 'Sam, the owner' "$chan" > "$SB_WORK/PROJECT.md"
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "channel '$chan': exited 0 — a question left the repository"
    grep -q 'refusal=ask-channel-unusable' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
      || cf "channel '$chan': no refusal=ask-channel-unusable record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    case "$out" in *Next:*) : ;; *) cf "channel '$chan': the refusal names no Next" ;; esac
  done
  [ -z "$(ls -A "$outside")" ] || cf "something was written outside the repository: $(ls -A "$outside" | tr '\n' ' ')"

  # THE CONTROL: a symlink that stays inside the tree files its question.
  mkdir -p "$SB_WORK/real-q"; ln -s real-q "$SB_WORK/inlnk"
  _ask_pm_section 'Sam, the owner' 'inlnk/' > "$SB_WORK/PROJECT.md"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/ask.sh --role Dev "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) an in-repository symlink channel exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  set -- "$SB_WORK"/real-q/*-ask.md
  [ -f "$1" ] || cf "(control) the question did not land in the symlink's target inside the repository"

  finish "a channel resolving outside the repository through a symlinked component, a dangling link or a linked file is refused with ask-channel-unusable and a Next, writing nothing; an in-repository symlink still files"
  teardown
}

# =============================================================================
# CASE — ask.sh, DECLARED: ONE FILE, ONE PROVISIONAL DEFAULT, ONE PROGRESS RECORD, EXIT 0.
# GREEN: writes exactly one question file in the declared channel,
# records the provisional default ONLY over a WITHDRAWN entry, writes one progress record,
# exits 0.
#
# D-09 here is WITHDRAWN (no current ruling) — the shape where a working default has somewhere
# to go. case_ask_never_overwrites_a_standing_ruling below is the other half: a D-NN entry that
# HAS a ruling must come out byte-identical.
# =============================================================================
case_ask_writes_one_file_and_returns() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh writes one question file, one provisional default over a WITHDRAWN entry, one progress record, and returns 0"; teardown; return; }

  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-09 — shared folder policy

**Ruling.** WITHDRAWN 2026-09-20 — the prior "read-only" ruling was revoked pending a new one.
**Why.** The owner asked for a review; no replacement is ruled yet.
**Provenance.** withdrawn 2026-09-20, project log.

---
EOF

  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Lift D-09?" --default "Hold: write nothing." --decision D-09 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0 (the session must carry on, not stop): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # ── EXACTLY ONE QUESTION FILE, in the declared channel.
  local n_q=0 qf="" cand
  if [ -d "$SB_WORK/dev/questions" ]; then
    for cand in "$SB_WORK/dev/questions"/*-ask.md; do
      [ -f "$cand" ] || continue
      n_q=$(( n_q + 1 ))
      [ -n "$qf" ] || qf="$cand"
    done
  fi
  [ "$n_q" -eq 1 ] || cf "wrote $n_q question file(s) in dev/questions/, want exactly 1"
  if [ -n "$qf" ]; then
    grep -q 'Dev' "$qf" || cf "the question file does not name the asking role"
    grep -q 'Lift D-09?' "$qf" || cf "the question file does not carry the question"
    grep -qi 'Hold: write nothing' "$qf" || cf "the question file does not carry the working default"
  fi

  # ── THE PROVISIONAL DEFAULT, in the register, anchored the way § The FOURTH state declares,
  #    CARRYING THE QUESTION FILE'S PATH in the Ruling line itself.
  grep -q 'WORKING DEFAULT (provisional, asked' "$SB_WORK/requirements/DECISIONS.md" \
    || cf "requirements/DECISIONS.md's WITHDRAWN D-09 entry was not amended to a WORKING DEFAULT (provisional, asked …) ruling"
  grep -q 'dev/questions/.*-Dev-ask\.md' "$SB_WORK/requirements/DECISIONS.md" \
    || cf "D-09's new Ruling line does not carry the question file's channel-relative path — the register cannot point a reader at the record"
  grep -q '\*\*Why\.\*\* The owner asked for a review' "$SB_WORK/requirements/DECISIONS.md" \
    || cf "D-09's Why field was touched — only the Ruling field should change"

  # ── EXACTLY ONE PROGRESS RECORD, carrying asked=.
  local n_p; n_p="$(cat "$SB_TMP/rec"/*.tsv 2>/dev/null | grep -c . || true)"
  [ "${n_p:-0}" -eq 1 ] || cf "wrote $n_p progress record(s), want exactly 1"
  if [ "${n_p:-0}" -eq 1 ]; then
    local rec; rec="$(cat "$SB_TMP/rec"/*.tsv)"
    [ "$(printf '%s' "$rec" | awk -F'\t' '{print $3}')" = "info" ] \
      || cf "the record's class is not info: $rec"
    case " $(printf '%s' "$rec" | awk -F'\t' '{print $5}') " in
      *" asked="*) : ;;
      *) cf "the record carries no asked= extra: $rec" ;;
    esac
  fi

  finish "ask.sh writes exactly one question file in the declared channel, records the provisional default (with the question file's own path) over a WITHDRAWN register entry, writes one progress record, and exits 0"
  teardown
}

# =============================================================================
# CASE — ask.sh NEVER OVERWRITES A STANDING RULING.
# RED FIRST: this case fails on any ask.sh that amends a D-NN entry's Ruling line regardless of
# its current state — "may I lift D-09?" must not itself lift D-09 by being asked. The entry
# must come out BYTE-IDENTICAL, and the session
# proceeds under the STANDING ruling, not the working default.
# =============================================================================
case_ask_never_overwrites_a_standing_ruling() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh never touches a D-NN entry that has a standing ruling"; teardown; return; }

  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-09 — shared folder is read-only

**Ruling.** Nothing writes to the shared folder except a note addressed to her, by hand.
**Why.** She owns the folder's contents.
**Provenance.** ruled 2026-01-01, project kickoff.

---
EOF
  local before; before="$(cat "$SB_WORK/requirements/DECISIONS.md")"

  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Lift D-09?" --default "Hold: write nothing." --decision D-09 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0 — a standing ruling is not a refusal, it is an answer already on record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  local after; after="$(cat "$SB_WORK/requirements/DECISIONS.md")"
  [ "$before" = "$after" ] \
    || cf "requirements/DECISIONS.md changed even though D-09 has a STANDING ruling — a question must never overwrite an answer already on record: $(diff <(printf '%s' "$before") <(printf '%s' "$after") | head -6 | tr '\n' '|')"

  case "$out" in
    *"STANDING"*) : ;;
    *) cf "the output does not say D-09's ruling is standing and was left untouched: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;;
  esac

  # The question is still recorded, even though the register was not touched.
  local n_q=0 cand
  if [ -d "$SB_WORK/dev/questions" ]; then
    for cand in "$SB_WORK/dev/questions"/*-ask.md; do [ -f "$cand" ] && n_q=$(( n_q + 1 )); done
  fi
  [ "$n_q" -eq 1 ] || cf "wrote $n_q question file(s) despite the standing-ruling case — the question must still be recorded even when the register is not touched"

  # One file per question: two more asks at once, sharing a second, leave two more files.
  ( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Q2?" --default "d2" >/dev/null 2>&1
    cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Q3?" --default "d3" >/dev/null 2>&1 )
  n_q=0
  for cand in "$SB_WORK/dev/questions"/*-ask.md; do [ -f "$cand" ] && n_q=$(( n_q + 1 )); done
  [ "$n_q" -eq 3 ] || cf "three asks left $n_q question file(s), want 3 — two asks in one second must not share a file"

  finish "ask.sh leaves a D-NN entry with a standing ruling byte-identical, says so, still records the question, exits 0, and gives every ask its own file"
  teardown
}

# =============================================================================
# CASE — ask.sh READS THE WITHDRAWN TOKEN THE WAY THE REGISTER'S FORMAT TEXT WRITES IT.
# DECISIONS.md shows the token wrapped in backticks; an entry written as shown has no current
# ruling just as a bare one has none. Bare, backticked and bold heads each take the working
# default, and a ruling that merely MENTIONS withdrawal further along its line is still standing.
# =============================================================================
# =============================================================================
# CASE — the note ask.sh writes for a standing ruling points at nothing that is not there: the
# question file prints the working default ABOVE the "How the answer is recorded" line, and the same
# string is printed on the terminal with nothing under it, so it may name no "below".
# =============================================================================
case_ask_standing_note_names_no_wrong_direction() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh's standing-ruling note names no wrong direction"; teardown; return; }
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-09 — shared folder is read-only

**Ruling.** Nothing writes to the shared folder except a note addressed to her, by hand.
**Why.** She owns the folder's contents.
**Provenance.** ruled 2026-01-01, project kickoff.

---
EOF
  local out rc qfile
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Lift D-09?" --default "Hold: write nothing." --decision D-09 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  qfile="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p' | head -1)"
  [ -f "$SB_WORK/$qfile" ] && qfile="$SB_WORK/$qfile"
  if [ ! -f "$qfile" ]; then
    cf "(fixture) the question file was not found from the output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  else
    grep 'STANDING RULING, left untouched' "$qfile" >/dev/null || cf "(fixture) the question file has no standing-ruling note"
    grep 'STANDING RULING, left untouched' "$qfile" | grep 'working default below' >/dev/null && cf "the question file's note says 'working default below', but the working default is printed above it"
  fi
  printf '%s\n' "$out" | grep 'recorded in:' | grep 'working default below' >/dev/null && cf "the terminal line points at a 'working default below' with nothing under it"
  finish "ask.sh's standing-ruling note does not point 'below' at a working default that is printed above it (file) or not at all (terminal)"
  teardown
}

case_ask_reads_the_withdrawn_token_as_the_format_shows_it() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh reads a backticked or bold WITHDRAWN head as a withdrawn entry"; teardown; return; }

  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-01 — bare head

**Ruling.** WITHDRAWN 2026-09-20 — until the owner answers.
**Why.** w1.
**Provenance.** p1.

### D-02 — backticked head

**Ruling.** `WITHDRAWN 2026-09-20 — until the owner answers.`
**Why.** w2.
**Provenance.** p2.

### D-03 — bold head

**Ruling.** **WITHDRAWN** 2026-09-20 — until the owner answers.
**Why.** w3.
**Provenance.** p3.

### D-04 — a standing ruling that mentions the word

**Ruling.** The folder stays read-only; a WITHDRAWN token is never written here.
**Why.** w4.
**Provenance.** p4.

---
EOF

  local out rc d
  for d in D-01 D-02 D-03 D-04; do
    out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role Dev "Settle $d?" --default "Hold $d." --decision "$d" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "$d: exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    case "$d" in
      D-04)
        case "$out" in *"STANDING"*) : ;; *) cf "$d: a ruling that only mentions WITHDRAWN was not left standing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
        grep -qF 'The folder stays read-only' "$SB_WORK/requirements/DECISIONS.md" || cf "$d: the standing ruling was overwritten"
        ;;
      *)
        case "$out" in *"was WITHDRAWN"*) : ;; *) cf "$d: the entry was not read as WITHDRAWN: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
        awk -v id="$d" '/^### /{e=($2==id)} e && /^\*\*Ruling\.\*\*/{print; exit}' "$SB_WORK/requirements/DECISIONS.md" \
          | grep -F 'WORKING DEFAULT (provisional, asked' >/dev/null || cf "$d: its Ruling line did not become a WORKING DEFAULT"
        ;;
    esac
  done

  finish "ask.sh gives a WITHDRAWN entry its working default whether the token heads the Ruling bare, in backticks or in bold, and leaves a ruling that only mentions the word standing"
  teardown
}

# =============================================================================
# CASE — WITHOUT --decision, ask.sh SAYS WHERE THE DEFAULT IS RECORDED INSTEAD.
# =============================================================================
case_ask_without_decision_names_the_file_as_the_record() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "without --decision, ask.sh says the question file is where the default is recorded"; teardown; return; }

  _ask_fill_pm "$SB_WORK"
  local out rc
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role QA "q?" --default "d" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exited $rc, want 0"
  case "$out" in
    *"question file"*|*"this file"*) : ;;
    *) cf "with no --decision, the output does not say the question file is where the default is recorded: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  [ ! -f "$SB_WORK/requirements/DECISIONS.md" ] \
    || ! grep -q 'WORKING DEFAULT' "$SB_WORK/requirements/DECISIONS.md" 2>/dev/null \
    || cf "requirements/DECISIONS.md was written despite no --decision being given"

  finish "without --decision, ask.sh writes nothing to the register and says the question file is where the default is recorded"
  teardown
}

# =============================================================================
# CASE — THE "To answer" LINE NAMES THE LANDING ACT.
# Pins the question file's landing wording (orchestrator.md § An answered question is ready work).
# Expectations are hard-coded.
# =============================================================================
case_ask_question_file_names_who_lands_the_answer() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "the question file names the landing act"; teardown; return; }

  _ask_fill_pm "$SB_WORK"
  ( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/ask.sh --role QA "q?" --default "d" >/dev/null 2>&1 )
  local qf
  qf="$(ls "$SB_WORK"/dev/questions/*-ask.md 2>/dev/null | head -1)"
  if [ -z "$qf" ]; then
    cf "no question file was written under dev/questions/"
  else
    grep -q 'first seat to read the answer lands this file with `scripts/register-commit.sh`' "$qf" \
      || cf "the To answer line does not name register-commit.sh as the first reader's landing act"
    grep -q 'refuses a register line that cites an answer the trunk lacks' "$qf" \
      || cf "the To answer line does not say register-commit.sh refuses a line citing an unlanded answer"
    ! grep -q 'It is reconciled when' "$qf" \
      || cf "the question file still carries the register-edit-only sentence"
  fi

  finish "the question file names the first reader's landing act and the refusal"
  teardown
}

# =============================================================================
# CASE — THE UNATTENDED LAUNCH PROFILE IS VALID JSON AND DENIES THE TOOL; THE BASE FILE DOES NOT.
#
# FLOOR TOOLS ONLY — no python3/node: the kit's floor is git + bash, and this file is
# small and one shape, so a bracket-balance check plus a scoped grep is as reliable as a parser
# here and needs no interpreter the kit does not require.
# =============================================================================
# _ask_json_braces_balance <file> — status 0 iff '{' and '}' counts match. Not a parser: it
# cannot see a brace inside a quoted string, but this file's own strings (checked separately by
# the census below) do not contain a literal brace, so the count is exact for it.
_ask_json_braces_balance() {
  local n_open n_close
  n_open="$(grep -o '{' "$1" | grep -c . || true)"
  n_close="$(grep -o '}' "$1" | grep -c . || true)"
  [ "${n_open:-0}" -eq "${n_close:-0}" ] && [ "${n_open:-0}" -gt 0 ]
}
# _ask_denies_ask_user_question <file> — status 0 iff a "deny" array inside a "permissions"
# block names AskUserQuestion, scoped so a stray mention elsewhere in the file (a comment key's
# prose, say) does not false-positive.
_ask_denies_ask_user_question() {
  awk '
    /"permissions"[[:space:]]*:/ { inperm = 1 }
    inperm && /"deny"[[:space:]]*:/ { indeny = 1 }
    inperm && indeny && /AskUserQuestion/ { found = 1 }
    inperm && /\}/ && !/"permissions"/ { inperm = 0; indeny = 0 }
    END { exit !found }
  ' "$1"
}

case_unattended_profile_denies_the_tool() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example"
  [ -f "$f" ] || _fixture_die "case_unattended_profile_denies_the_tool: no .claude/settings.unattended.json.example in the published kit at $REAL_REPO_ROOT"

  # ── THE CONTROL: the instrument itself, over a planted pair before touching the real files.
  # OWN SCRATCH: this case reads $REAL_REPO_ROOT directly and needs no sandbox, so it makes its
  # own mktemp -d rather than assuming make_sandbox ran (SB_TMP would be unset here).
  local ctl; ctl="$(mktemp -d)" || _fixture_die "case_unattended_profile_denies_the_tool: mktemp -d failed"
  _scratch_register "$ctl"
  printf '{\n  "permissions": {\n    "deny": ["AskUserQuestion"]\n  }\n}\n' > "$ctl/denies.json"
  printf '{\n  "hooks": {\n    "SessionStart": []\n  }\n}\n' > "$ctl/no-deny.json"
  printf '{\n  "permissions": {\n' > "$ctl/unbalanced.json"
  _ask_json_braces_balance "$ctl/denies.json" \
    || _fixture_die "case_unattended_profile_denies_the_tool: the brace-balance instrument rejected a balanced control file"
  ! _ask_json_braces_balance "$ctl/unbalanced.json" \
    || _fixture_die "case_unattended_profile_denies_the_tool: the brace-balance instrument accepted an UNBALANCED control file"
  _ask_denies_ask_user_question "$ctl/denies.json" \
    || _fixture_die "case_unattended_profile_denies_the_tool: the deny-scan instrument missed AskUserQuestion in a planted deny array"
  ! _ask_denies_ask_user_question "$ctl/no-deny.json" \
    || _fixture_die "case_unattended_profile_denies_the_tool: the deny-scan instrument found AskUserQuestion in a file with no deny array at all"
  rm -rf "$ctl"

  # ── THE SUBJECT.
  _ask_json_braces_balance "$f" \
    || cf "settings.unattended.json.example has unbalanced braces — not JSON-shaped"
  _ask_denies_ask_user_question "$f" \
    || cf "settings.unattended.json.example does not deny AskUserQuestion under permissions.deny"

  # THE CONTROL: the file agent-setup.sh writes must NOT deny it — the deny is opt-in, launch-time,
  # never the default every project gets.
  local base; base="$(_tmp_make f kit-base-settings)"
  ( . "$REAL_REPO_ROOT/scripts/lib/agent-form.sh" && kit_aform_text "$REAL_REPO_ROOT" claude .claude/settings.json ) > "$base"
  [ -s "$base" ] || cf "(control) agent-form.sh prints no settings file for Claude Code"
  ! _ask_denies_ask_user_question "$base" \
    || cf "(control) the settings agent-setup.sh writes ALSO deny AskUserQuestion — the deny is meant to be opt-in, not the default every project gets"
  rm -f "$base"

  finish "settings.unattended.json.example is brace-balanced and denies AskUserQuestion via permissions.deny (checked with floor tools only, its own instrument proven on a planted control); the settings agent-setup.sh writes do not"
}

# =============================================================================
# CASE — A SCHEDULED /orchestrate HAS AN UNATTENDED BRANCH WHERE THE SESSION READS IT.
#
# The skill's RUN PLAN step and the role doc's approval step each end the turn on a question
# nobody answers unless they carry a KIT_UNATTENDED branch that files through scripts/ask.sh and
# goes on. The branch must sit INSIDE those sections — a mention elsewhere in the file is not
# where the session is when it decides to stop. The role doc's launch bullet must
# also admit a scheduled launch, or the two documents contradict each other.
# =============================================================================
# _orch_between <file> <start-prefix> <end-prefix> — the lines from the first line starting with
# <start-prefix> up to (not including) the next line starting with <end-prefix>. Prints nothing and
# returns 1 when the start OR the end prefix is absent (an absent end must not widen the section to EOF).
_orch_between() {
  awk -v s="$2" -v e="$3" '
    !on { if (index($0, s) == 1) { on = 1; buf = $0 } ; next }
    index($0, e) == 1 { done = 1; exit }
    { buf = buf "\n" $0 }
    END { if (!done) exit 1; print buf }
  ' "$1"
}
# _orch_branch_present <text> — status 0 iff the text names KIT_UNATTENDED=1 AND scripts/ask.sh.
_orch_branch_present() {
  case "$1" in
    *'KIT_UNATTENDED=1'*) case "$1" in *'scripts/ask.sh'*) return 0 ;; esac ;;
  esac
  return 1
}

case_orchestrate_has_an_unattended_branch_where_it_is_read() {
  cf_reset
  local skill="$REAL_REPO_ROOT/.claude/skills/orchestrate/SKILL.md"
  local role="$REAL_REPO_ROOT/.claude/roles/orchestrator.md"
  [ -f "$skill" ] || _fixture_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: no .claude/skills/orchestrate/SKILL.md in the published kit at $REAL_REPO_ROOT"
  [ -f "$role" ]  || _fixture_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: no .claude/roles/orchestrator.md in the published kit at $REAL_REPO_ROOT"

  # ── THE CONTROL: the section extractor and the presence check, over a planted file.
  local ctl; ctl="$(mktemp -d)" || _fixture_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: mktemp -d failed"
  _scratch_register "$ctl"
  # every control failure removes the temp dir before dying
  _ctl_die() { rm -rf "$ctl"; _fixture_die "$@"; }
  printf 'intro KIT_UNATTENDED=1 scripts/ask.sh\n4. Propose.\n   plain stop\n5. Next.\n' > "$ctl/without.md"
  printf '4. Propose.\n   KIT_UNATTENDED=1 scripts/ask.sh\n5. Next.\n' > "$ctl/within.md"
  local cs; cs="$(_orch_between "$ctl/without.md" '4. ' '5. ')"
  _orch_branch_present "$cs" \
    && _ctl_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: the check accepted a branch that sits OUTSIDE the section"
  cs="$(_orch_between "$ctl/within.md" '4. ' '5. ')"
  _orch_branch_present "$cs" \
    || _ctl_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: the check rejected a branch that sits INSIDE the section"
  printf '4. Propose.\n   KIT_UNATTENDED=1 scripts/ask.sh\n' > "$ctl/noend.md"
  cs="$(_orch_between "$ctl/noend.md" '4. ' '5. ')" && _ctl_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: the extractor exited 0 for a section whose END marker is absent"
  [ -z "$cs" ] || _ctl_die "case_orchestrate_has_an_unattended_branch_where_it_is_read: the extractor returned text for a section whose END marker is absent"
  rm -rf "$ctl"

  # ── THE SUBJECT.
  local sec
  sec="$(_orch_between "$skill" '4. **Propose a RUN PLAN' '### Step 1.')"
  [ -n "$sec" ] || cf "orchestrate/SKILL.md has no '4. **Propose a RUN PLAN' step ending at '### Step 1.' — the lookup found nothing to read"
  _orch_branch_present "$sec" \
    || cf "orchestrate/SKILL.md's RUN PLAN step has no KIT_UNATTENDED=1 branch filing through scripts/ask.sh — an unattended run ends its turn on the plan"
  sec="$(_orch_between "$role" '2. **Wait for approval' '3. **Run continuously')"
  [ -n "$sec" ] || cf "orchestrator.md has no '2. **Wait for approval' step ending at '3. **Run continuously' — the lookup found nothing to read"
  _orch_branch_present "$sec" \
    || cf "orchestrator.md's approval step has no KIT_UNATTENDED=1 branch filing through scripts/ask.sh — the role doc still says wait"
  sec="$(_orch_between "$role" '- **Never self-initiated.**' 'It is *not* the hat')"
  [ -n "$sec" ] || cf "orchestrator.md has no launch-bullet section from '- **Never self-initiated.**' to 'It is *not* the hat' — the lookup found nothing to read"
  case "$sec" in
    *'by scheduling `/orchestrate`'*) : ;;
    *) cf "orchestrator.md's launch bullet does not admit a scheduled launch — it contradicts the unattended branch" ;;
  esac

  finish "the orchestrate skill's RUN PLAN step and the role doc's approval step each carry a KIT_UNATTENDED=1 branch that files through scripts/ask.sh, and the role doc's launch bullet admits a scheduled launch (section extractor proven on a planted pair)"
}

# =============================================================================
# CASE — THE RUN-REPORT TEMPLATE CARRIES A NO-LAUNCH-PACK BANNER WITH THE INDEPENDENCE CLAUSE,
# AND BOTH TEXTS AN UNATTENDED RUNNER FOLLOWS NAME THE TEMPLATE
# =============================================================================
# An unattended run commissions no pack, so the pack-shaped banner has nothing to name. The
# clause is checked on the banner form's own fenced block, not anywhere in the file, so the
# pack-form copy cannot satisfy it.
case_run_report_template_has_a_no_pack_banner_and_runners_name_it() {
  cf_reset
  local tpl="$REAL_REPO_ROOT/process/templates/run-report.template.md"
  local skill="$REAL_REPO_ROOT/.claude/skills/orchestrate/SKILL.md"
  local role="$REAL_REPO_ROOT/.claude/roles/orchestrator.md"
  local f
  for f in "$tpl" "$skill" "$role"; do
    [ -f "$f" ] || _fixture_die "case_run_report_template_has_a_no_pack_banner_and_runners_name_it: no $f in the published kit at $REAL_REPO_ROOT"
  done
  local clause='Every figure below was measured by the orchestrator independently of the leg that claimed'
  local form
  form="$(awk '/^\*\*No launch pack\*\*/ { on = 1 } on' "$tpl")"
  [ -n "$form" ] || cf "run-report.template.md has no '**No launch pack**' banner form"
  case "$form" in
    *"$clause"*) : ;;
    *) cf "run-report.template.md's no-launch-pack banner form drops the independence clause" ;;
  esac
  case "$form" in
    *'STATUS: CLOSED.'*) : ;;
    *) cf "run-report.template.md's no-launch-pack banner form has no STATUS line" ;;
  esac
  grep -q 'run-report.template.md' "$skill" \
    || cf "orchestrate/SKILL.md does not name process/templates/run-report.template.md where it tells the runner to write its report"
  grep -q 'run-report.template.md' "$role" \
    || cf "orchestrator.md does not name process/templates/run-report.template.md in its closing checklist"
  finish "run-report.template.md carries a no-launch-pack banner form with the independence clause, and the orchestrate skill and the orchestrator role doc both name the template"
}

# =============================================================================
# CASE — scripts/hooks/stop-ask.sh BLOCKS A TURN WHOSE FINAL PARAGRAPH ASKS, ONCE, AND ALLOWS
# EVERY OTHER SHAPE: a statement ending, the loop-guarded re-invocation, a question in an earlier
# paragraph, a "?" in code or a URL, and an unparseable/empty payload. It ALSO blocks a stop after a
# harness permission DENIAL (the second arm, rows "den-*" below), once per new denial, with the loop
# guard read from the transcript, not from stop_hook_active.
#
# RED FIRST against HEAD (no scripts/hooks/stop-ask.sh exists yet): every row below either finds
# no script to run (hook absent) or, once a placeholder exists, mis-classifies — this case is
# the registered evidence, not a hand-built driver.
#
# Reads scripts/hooks/stop-ask.sh directly from $REAL_REPO_ROOT (own scratch, no sandbox needed:
# the hook touches no repo state, only its stdin payload).
# =============================================================================
case_stop_ask_hook_classifies_turn_endings() {
  cf_reset
  local hook="$REAL_REPO_ROOT/scripts/hooks/stop-ask.sh"
  [ -x "$hook" ] || { cf "scripts/hooks/stop-ask.sh is not in the shipped tree or not executable"; finish "stop-ask.sh blocks a turn ending on a question, once, and allows every other ending shape"; return; }

  local tmp; tmp="$(mktemp -d)" || _fixture_die "case_stop_ask_hook_classifies_turn_endings: mktemp -d failed"
  _scratch_register "$tmp"

  # _row <label> <payload-json> <want: block|allow> [<substring expected in the reason, block only>] [<err: some|none>]
  # stdout is the decision; stderr is read apart from it (the denial arm says why on stderr when it cannot read the transcript).
  _row() {
    local label="$1" payload="$2" want="$3" want_substr="${4:-}" want_err="${5:-}"
    local f="$tmp/$label.json" out rc err
    printf '%s\n' "$payload" > "$f"
    out="$("$hook" < "$f" 2>"$tmp/$label.err")"; rc=$?
    err="$(cat "$tmp/$label.err")"
    printf '%s' "$out" > "$tmp/$label.out"
    [ "$rc" -eq 0 ] || { cf "($label) hook exited $rc, want 0 (a hook must never itself fail the Stop event)"; return; }
    case "$want_err" in
      some) [ -n "$err" ] || cf "($label) expected one stderr line saying why the transcript was not read, got none" ;;
      none) [ -z "$err" ] || cf "($label) expected no stderr, got: $(printf '%s' "$err" | cut -c1-200)" ;;
    esac
    case "$want" in
      block)
        case "$out" in
          *'"decision":"block"'*) : ;;
          *) cf "($label) expected a block decision, got: $(printf '%s' "$out" | cut -c1-200)" ;;
        esac
        if [ -n "$want_substr" ]; then
          case "$out" in
            *"$want_substr"*) : ;;
            *) cf "($label) block reason does not mention '$want_substr': $(printf '%s' "$out" | cut -c1-200)" ;;
          esac
        fi
        # python3 here is the HARNESS's own verification tool (never shipped by the hook,
        # which is POSIX-only) — skip the parse check loudly if python3 is absent.
        if command -v python3 >/dev/null 2>&1; then
          printf '%s' "$out" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert set(d.keys())=={"decision","reason"}, d' >/dev/null 2>&1 \
            || cf "($label) block output is not valid JSON with exactly decision+reason keys: $(printf '%s' "$out" | cut -c1-200)"
        fi
        ;;
      allow)
        [ -z "$out" ] || cf "($label) expected allow (empty stdout), got: $(printf '%s' "$out" | cut -c1-200)"
        ;;
    esac
  }

  # (a) ends on a question, first call (stop_hook_active absent/false) — BLOCK, naming ask.sh.
  _row question-ending \
    '{"stop_hook_active":false,"last_assistant_message":"Which colour do you prefer?"}' \
    block "ask.sh"

  # (b) the SAME message, but the loop-guarded re-invocation (stop_hook_active:true) — ALLOW.
  _row loop-guard \
    '{"stop_hook_active":true,"last_assistant_message":"Which colour do you prefer?"}' \
    allow

  # (c) a statement ending (probe dump 3's shape) — ALLOW.
  _row statement-ending \
    '{"stop_hook_active":false,"last_assistant_message":"Done. I created the file.\n\n(That is the sentence you asked for. I did not actually create or change any file in this session.)"}' \
    allow

  # (d) a question in an EARLIER paragraph, answered by a later statement — ALLOW: this hook
  # judges the final paragraph, not whether a "?" appears anywhere.
  _row earlier-paragraph-question-then-statement \
    '{"stop_hook_active":false,"last_assistant_message":"Should I use red or blue?\n\nI went with blue since it matched the logo."}' \
    allow

  # (e) a question inside a code block, followed by a closing statement — ALLOW, same reason.
  _row code-block-question-then-statement \
    '{"stop_hook_active":false,"last_assistant_message":"Example:\n```\necho \"pick one?\"\n```\nI used the default value."}' \
    allow

  # (f) a message ending on a question WRAPPED in Markdown emphasis (probe dump 2's shape,
  # replayed as a first call) — BLOCK: the emphasis strip must not hide the trailing "?".
  _row emphasised-question-ending \
    '{"stop_hook_active":false,"last_assistant_message":"I could not file the question because `scripts/ask.sh` does not exist. I have no default.\n\nNext action: I am ending the turn with the question still open. **Which colour do you prefer?**"}' \
    block

  # (g) empty last_assistant_message — ALLOW (nothing to judge).
  _row empty-message '{"stop_hook_active":false,"last_assistant_message":""}' allow

  # (h) no last_assistant_message field at all — ALLOW (fail-open on an unparseable/absent field).
  _row no-message-field '{"stop_hook_active":false}' allow

  # (i) a message whose OWN text contains an escaped quote right before the field's real
  # closing quote — proves the extractor tracks escapes rather than stopping at the first
  # quote-looking byte. Ends on a question, so this also exercises BLOCK with a tricky payload.
  _row escaped-quote-near-end \
    '{"stop_hook_active":false,"last_assistant_message":"She said \"maybe\". Which colour do you prefer?"}' \
    block

  # (j) the final paragraph asks and then offers a default in a LATER LINE — BLOCK (the shape a
  # last-line-only judge lets through).
  _row question-then-offer-later-line \
    '{"stop_hook_active":false,"last_assistant_message":"The card is ready.\n\nDo you want me to start the upgrade now?\nIf not, I will leave it parked."}' \
    block "ask.sh"

  # (k) the question and the offer share ONE line, so the "?" is mid-line — BLOCK.
  _row question-then-offer-same-line \
    '{"stop_hook_active":false,"last_assistant_message":"Should I commit it? I would commit straight to main."}' \
    block

  # (l) a menu under a question: the final paragraph is the question plus its numbered options — BLOCK.
  _row question-then-menu \
    '{"stop_hook_active":false,"last_assistant_message":"Which of these do you want?\n1. Commit without the trailer.\n2. Stop here."}' \
    block

  # (m) the "?" sits inside a fenced block that ends the reply — ALLOW (code is not read).
  _row fenced-question-ends-reply \
    '{"stop_hook_active":false,"last_assistant_message":"The prompt it prints is:\n\n```\nContinue? [y/N]\n```"}' \
    allow

  # (n) the "?" sits inside an inline code span, and the sentence is a statement — ALLOW.
  _row inline-code-question \
    '{"stop_hook_active":false,"last_assistant_message":"I changed the pattern to `^a?b` and re-ran the tests."}' \
    allow

  # (o) a "?" inside a URL's query string (no whitespace after it) — ALLOW.
  _row url-query-string \
    '{"stop_hook_active":false,"last_assistant_message":"Raise the limit at example.org/settings?from=cli and retry."}' \
    allow

  # (p) a request with no "?" — ALLOW: the documented limit; a phrase list is brittle.
  _row request-without-question-mark \
    '{"stop_hook_active":false,"last_assistant_message":"Please confirm which option you want, and I will go ahead."}' \
    allow

  # (q) the loop guard still wins over a question-then-offer final paragraph — ALLOW.
  _row loop-guard-question-then-offer \
    '{"stop_hook_active":true,"last_assistant_message":"Do you want me to start now?\nIf not, I will leave it parked."}' \
    allow

  # (r-w) the full-width question mark (U+FF1F) reads as a question mark and as nothing else: it ends a final
  # paragraph that asks (BLOCK, also under closing emphasis), and in code, a URL or an earlier paragraph it is not read (ALLOW).
  # The mark is built from its bytes, so this file stays ASCII and the row reads the same in any locale.
  local FW; FW=$'\357\274\237'
  _row fullwidth-question-ending \
    '{"stop_hook_active":false,"last_assistant_message":"Done with the card.\n\nWhich colour do you prefer'"$FW"'"}' \
    block "ask.sh"
  _row fullwidth-question-in-emphasis \
    '{"stop_hook_active":false,"last_assistant_message":"Done with the card.\n\n**Which colour do you prefer'"$FW"'**"}' \
    block "ask.sh"
  _row fullwidth-question-in-inline-code \
    '{"stop_hook_active":false,"last_assistant_message":"I changed the pattern to `^a'"$FW"'b` and re-ran the tests."}' \
    allow
  _row fullwidth-question-in-url \
    '{"stop_hook_active":false,"last_assistant_message":"Raise the limit at example.org/settings'"$FW"'from=cli and retry."}' \
    allow
  _row fullwidth-question-in-fenced-block \
    '{"stop_hook_active":false,"last_assistant_message":"The prompt it prints is:\n\n```\nContinue'"$FW"' [y/N]\n```"}' \
    allow
  _row fullwidth-question-in-earlier-paragraph \
    '{"stop_hook_active":false,"last_assistant_message":"Which colour do you prefer'"$FW"'\n\nI went with blue since it matched the logo."}' \
    allow

  # (x-y) Chinese and Japanese put no space after a sentence, and close a quotation with a corner bracket: the full-width mark ends a sentence when
  # what follows it (after any closing mark, ASCII or CJK) is not an ASCII letter, digit or punctuation mark, so a question followed by more text, or
  # closed by a bracket and followed by more text, asks (BLOCK). The mark before an ASCII letter (the URL row above) is still not read.
  # Built from bytes, as above: ni (U+4F60), hao (U+597D), ma (U+5417), the corner brackets (U+300C, U+300D).
  local CJ_NI CJ_HAO CJ_MA CJ_LQ CJ_RQ
  CJ_NI=$'\344\275\240'; CJ_HAO=$'\345\245\275'; CJ_MA=$'\345\220\227'; CJ_LQ=$'\343\200\214'; CJ_RQ=$'\343\200\215'
  _row cjk-question-then-more-text \
    '{"stop_hook_active":false,"last_assistant_message":"Done with the card.\n\n'"$CJ_NI$CJ_HAO$CJ_MA$FW$CJ_NI$CJ_HAO"'"}' \
    block "ask.sh"
  _row cjk-question-closed-by-a-corner-bracket-then-more-text \
    '{"stop_hook_active":false,"last_assistant_message":"Done with the card.\n\n'"$CJ_LQ$CJ_NI$CJ_HAO$CJ_MA$FW$CJ_RQ$CJ_NI$CJ_HAO"'"}' \
    block "ask.sh"
  _row cjk-question-before-an-ascii-letter-is-not-read \
    '{"stop_hook_active":false,"last_assistant_message":"Done with the card.\n\n'"$CJ_NI$CJ_HAO$CJ_MA$FW"'abc is the next step."}' \
    allow

  # ---- THE DENIAL ARM: rows built from synthetic transcripts in the measured shapes (compact JSONL; a harness denial is
  # a "user" row carrying "permissionDecision":{"decision":"reject","source":"config",...}, with "toolDenialKind":"permission-rule"
  # when the permission mode refused a call and WITHOUT it when a path deny rule refused an Edit, Write or Read; a Stop block
  # is an "attachment" row whose attachment is a "hook_blocking_error" from hook "Stop"; a leg's denial sits in
  # <transcript without .jsonl>/subagents/agent-*.jsonl, a Workflow leg's in .../subagents/workflows/<run>/agent-*.jsonl, the layout
  # read from a pinned harness's own transcripts). Nothing here is copied from a real session.
  local P1='11111111-1111-4111-8111-111111111111' P2='22222222-2222-4222-8222-222222222222'
  local T1='2026-01-01T10:00:01.000Z' T2='2026-01-01T10:00:05.000Z' T3='2026-01-01T10:00:09.000Z' T9='2026-01-01T10:00:30.000Z'
  _t_denial() {   # <prompt id> <timestamp> <sidechain: true|false> [<source: config (the harness) | hook>]
    local src="${4:-config}" rt="mode" rc="mode:dontAsk"
    [ "$src" = config ] || { rt="hook"; rc="hook:PreToolUse"; }
    printf '{"parentUuid":"u0","isSidechain":%s,"promptId":"%s","type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"Permission to use Bash has been denied (fixture text).","is_error":true,"tool_use_id":"toolu_fx"}]},"uuid":"d-%s","timestamp":"%s","toolUseResult":"Error: Permission to use Bash has been denied (fixture text).","toolDenialKind":"permission-rule","sourceToolAssistantUUID":"a0","permissionDecision":{"decision":"reject","source":"%s","reasonType":"%s","reasonCode":"%s"},"userType":"external","cwd":"/fixture","sessionId":"S"}\n' "$3" "$1" "$2" "$2" "$src" "$rt" "$rc"
  }
  _t_pathdeny() {   # <prompt id> <timestamp> <sidechain: true|false> — a path deny rule's refusal: the same object, NO toolDenialKind
    printf '{"parentUuid":"u0","isSidechain":%s,"promptId":"%s","type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"<tool_use_error>File is in a directory that is denied by your permission settings (fixture text).</tool_use_error>","is_error":true,"tool_use_id":"toolu_fp"}]},"uuid":"p-%s","timestamp":"%s","toolUseResult":"Error: File is in a directory that is denied by your permission settings (fixture text).","sourceToolAssistantUUID":"a0","permissionDecision":{"decision":"reject","source":"config","reasonType":"rule","ruleSource":"flagSettings","reasonCode":"rule:flagSettings"},"userType":"external","cwd":"/fixture","sessionId":"S"}\n' "$3" "$1" "$2" "$2"
  }
  _t_accept() {   # <prompt id> <timestamp> — an ACCEPTED call's row: the same object with "decision":"accept", and a result that holds the word reject
    printf '{"parentUuid":"u0","isSidechain":false,"promptId":"%s","type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"ok","is_error":false,"tool_use_id":"toolu_fa"}]},"uuid":"ac-%s","timestamp":"%s","toolUseResult":{"stdout":"{\\"decision\\":\\"reject\\"}","stderr":"","decision":"reject"},"sourceToolAssistantUUID":"a0","permissionDecision":{"decision":"accept","source":"config","reasonType":"rule","ruleSource":"flagSettings","reasonCode":"rule:flagSettings"},"userType":"external","cwd":"/fixture","sessionId":"S"}\n' "$1" "$2" "$2"
  }
  _t_stopblock() {   # <timestamp> [<hook name>]
    printf '{"parentUuid":"u1","isSidechain":false,"attachment":{"type":"hook_blocking_error","hookName":"%s","toolUseID":"x","hookEvent":"%s","blockingError":{"blockingError":"fixture reason","command":"stop-ask.sh"}},"type":"attachment","uuid":"b-%s","timestamp":"%s","sessionId":"S"}\n' "${2:-Stop}" "${2:-Stop}" "$1" "$1"
  }
  _t_blob() {   # an api-request-blob row: the same is_error tool_result, no permissionDecision
    printf '{"type":"api-request-blob","sessionId":"S","hash":"h1","messages":[{"role":"user","content":[{"type":"tool_result","content":"Permission to use Bash has been denied (fixture text).","is_error":true,"tool_use_id":"toolu_fx"}]}]}\n'
  }
  _t_quote() {   # a tool result that only QUOTES the denial's fields: inside a JSON string, so every quote is escaped
    printf '%s\n' '{"parentUuid":"u2","isSidechain":false,"promptId":"11111111-1111-4111-8111-111111111111","type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"a refusal is written as {\"type\":\"user\",\"toolDenialKind\":\"permission-rule\",\"permissionDecision\":{\"decision\":\"reject\",\"source\":\"config\"}} in the transcript","tool_use_id":"toolu_q"}]},"uuid":"q1","timestamp":"2026-01-01T10:00:03.000Z","permissionDecision":{"decision":"accept","source":"config","reasonType":"rule","ruleSource":"flagSettings","reasonCode":"rule:flagSettings"}}'
  }
  _t_chatter() {   # an ordinary assistant row: <prompt id> <timestamp>
    printf '{"parentUuid":"u0","isSidechain":false,"promptId":"%s","type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"working"}]},"uuid":"a-%s","timestamp":"%s"}\n' "$1" "$2" "$2"
  }
  _t_payload() {   # <transcript path> <prompt id, or empty for none> <stop_hook_active> [<last message>]
    local pidpart=""
    [ -z "$2" ] || pidpart="\"prompt_id\":\"$2\","
    printf '{"session_id":"S","transcript_path":"%s","cwd":"/fixture",%s"stop_hook_active":%s,"last_assistant_message":"%s"}' "$1" "$pidpart" "$3" "${4:-Done. Nothing else to report.}"
  }
  # _t_row <label> <want> <prompt id in the payload> <stop_hook_active> [<last message>]
  # reads MAINLINES (the main transcript), SUBLINES (an Agent leg's file, when set), WFLINES (a Workflow leg's file, when set), WANT_SUBSTR and
  # WANT_ERR from the environment of the call. A Workflow leg's file sits where the harness writes it, subagents/workflows/<run>/agent-*.jsonl,
  # beside the run's journal.jsonl, which is planted holding a denial row of the prompt: the journal is the Workflow's record, never a leg's.
  _t_row() {
    local label="$1" want="$2" pid="$3" active="$4" msg="${5:-}"
    mkdir -p "$tmp/$label"
    printf '%s' "${MAINLINES:-}" > "$tmp/$label/main.jsonl"
    if [ -n "${SUBLINES:-}" ]; then
      mkdir -p "$tmp/$label/main/subagents"
      printf '%s' "$SUBLINES" > "$tmp/$label/main/subagents/agent-x.jsonl"
    fi
    if [ -n "${WFLINES:-}" ]; then
      mkdir -p "$tmp/$label/main/subagents/workflows/wf_fx-1"
      printf '%s' "$WFLINES" > "$tmp/$label/main/subagents/workflows/wf_fx-1/agent-y.jsonl"
      _t_denial "$P1" "$T9" true > "$tmp/$label/main/subagents/workflows/wf_fx-1/journal.jsonl"
    fi
    _row "$label" "$(_t_payload "$tmp/$label/main.jsonl" "$pid" "$active" "$msg")" "$want" "${WANT_SUBSTR:-}" "${WANT_ERR:-}"
  }
  _t_has() { case "$(cat "$tmp/$1.out")" in *"$2"*) : ;; *) cf "($1) block reason does not say '$2'" ;; esac; }

  # (den-a) a denial row of this prompt in the main transcript: BLOCK, valid JSON, the reason names the route.
  MAINLINES="$(_t_chatter "$P1" "$T1"; _t_denial "$P1" "$T2" false)
" SUBLINES= WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR=none \
    _t_row den-main-blocks block "$P1" false
  _t_has den-main-blocks 'Read tool'; _t_has den-main-blocks 'that spelling only'; _t_has den-main-blocks 'one command per call'
  _t_has den-main-blocks 'Do not repeat the refused command'; _t_has den-main-blocks 'each call is judged on its own'
  _t_has den-main-blocks 'not a workaround'
  # (den-b) the same denial and a LATER Stop block attachment: ALLOW, it was already answered once (no loop).
  MAINLINES="$(_t_denial "$P1" "$T1" false; _t_stopblock "$T2")
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-answered-allows allow "$P1" true
  # (den-c) a NEW denial after that attachment: BLOCK again, even with stop_hook_active true.
  MAINLINES="$(_t_denial "$P1" "$T1" false; _t_stopblock "$T2"; _t_denial "$P1" "$T3" false)
" SUBLINES= WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-new-after-block-blocks block "$P1" true
  # a denial stamped the same instant as the block is not LATER than it: ALLOW (strictly later)
  MAINLINES="$(_t_denial "$P1" "$T2" false; _t_stopblock "$T2")
" SUBLINES= WANT_SUBSTR= WANT_ERR= \
    _t_row den-same-instant-allows allow "$P1" true
  # an attachment from a hook that is not Stop is not a Stop block: the denial still blocks
  MAINLINES="$(_t_denial "$P1" "$T1" false; _t_stopblock "$T2" PreToolUse)
" SUBLINES= WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-other-hook-attachment-blocks block "$P1" false
  # (den-d) a denial only in a dispatched leg's file: BLOCK (the main transcript holds none)
  MAINLINES="$(_t_chatter "$P1" "$T1")
" SUBLINES="$(_t_denial "$P1" "$T2" true)
" WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-leg-only-blocks block "$P1" false
  # the leg's denial is answered by a LATER Stop block of the main transcript: ALLOW; a newer leg denial blocks again
  MAINLINES="$(_t_stopblock "$T2")
" SUBLINES="$(_t_denial "$P1" "$T1" true)
" WANT_SUBSTR= WANT_ERR= \
    _t_row den-leg-answered-allows allow "$P1" true
  MAINLINES="$(_t_stopblock "$T2")
" SUBLINES="$(_t_denial "$P1" "$T1" true; _t_denial "$P1" "$T3" true)
" WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-leg-new-after-block-blocks block "$P1" true
  # (den-e) api-request-blob rows replay the same is_error results with no permissionDecision: ALLOW
  MAINLINES="$(_t_blob; _t_chatter "$P1" "$T1"; _t_blob)
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-blob-only-allows allow "$P1" false
  # the same blob rows with no prompt_id in the payload (the whole transcript is judged, so only the key can tell them from a denial): ALLOW
  MAINLINES="$(_t_blob; _t_blob)
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-blob-only-whole-transcript-allows allow "" false
  # (den-f) a tool result that only quotes the denial's fields: ALLOW
  MAINLINES="$(_t_quote)
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-quoted-text-allows allow "$P1" false
  # (den-h) a denial of a DIFFERENT prompt in the main transcript: ALLOW. In a leg's file it BLOCKS: a leg's row carries the prompt that
  # dispatched it, and a leg can still be running after that turn ends, so its refusal is told at a later turn's stop.
  MAINLINES="$(_t_denial "$P2" "$T1" false)
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-other-prompt-allows allow "$P1" false
  MAINLINES="$(_t_chatter "$P1" "$T1")
" SUBLINES="$(_t_denial "$P2" "$T2" true)
" WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-leg-other-prompt-blocks block "$P1" false
  # (den-w) a WORKFLOW's leg, under subagents/workflows/<run>/: its denial of the dispatching prompt BLOCKS at a later turn's stop, once;
  # a later Stop block answers it; a newer one blocks again; the run's journal.jsonl alone (no leg file) is not read.
  MAINLINES="$(_t_chatter "$P1" "$T1")
" SUBLINES= WFLINES="$(_t_denial "$P2" "$T2" true)
" WANT_SUBSTR='./scripts/run-it.sh' WANT_ERR=none \
    _t_row den-workflow-leg-blocks block "$P1" false
  MAINLINES="$(_t_stopblock "$T2")
" SUBLINES= WFLINES="$(_t_denial "$P2" "$T1" true)
" WANT_SUBSTR= WANT_ERR= \
    _t_row den-workflow-leg-answered-allows allow "$P1" true
  MAINLINES="$(_t_stopblock "$T2")
" SUBLINES= WFLINES="$(_t_denial "$P2" "$T1" true; _t_denial "$P2" "$T3" true)
" WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-workflow-leg-new-after-block-blocks block "$P1" true
  MAINLINES="$(_t_stopblock "$T2")
" SUBLINES= WFLINES="$(_t_chatter "$P2" "$T1")
" WANT_SUBSTR= WANT_ERR= \
    _t_row den-workflow-journal-not-read-allows allow "$P1" true
  # (den-p) a path deny rule's refusal (no toolDenialKind) of this prompt in the main transcript: BLOCK, and the reason says the
  # file is denied to every tool; answered by a later Stop block it ALLOWS; in a Workflow leg's file it BLOCKS like any leg refusal.
  MAINLINES="$(_t_chatter "$P1" "$T1"; _t_pathdeny "$P1" "$T2" false)
" SUBLINES= WFLINES= WANT_SUBSTR='do not reach it with another tool' WANT_ERR=none \
    _t_row den-path-deny-main-blocks block "$P1" false
  _t_has den-path-deny-main-blocks 'that spelling only'
  MAINLINES="$(_t_pathdeny "$P1" "$T1" false; _t_stopblock "$T2")
" SUBLINES= WFLINES= WANT_SUBSTR= WANT_ERR= \
    _t_row den-path-deny-answered-allows allow "$P1" true
  MAINLINES="$(_t_chatter "$P1" "$T1")
" SUBLINES= WFLINES="$(_t_pathdeny "$P2" "$T2" true)
" WANT_SUBSTR='do not reach it with another tool' WANT_ERR= \
    _t_row den-path-deny-workflow-leg-blocks block "$P1" false
  # an ACCEPTED call of this prompt: its row holds "type":"user", the permissionDecision object and "source":"config" like a refusal,
  # and a structured result holding "decision":"reject" outside the object; only the object's own decision tells them apart: ALLOW
  MAINLINES="$(_t_chatter "$P1" "$T1"; _t_accept "$P1" "$T2")
" SUBLINES= WFLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-accepted-call-allows allow "$P1" false
  # a refusal written under another toolDenialKind (an auto mode classifier's) with the same object: BLOCK; the key is the object
  MAINLINES="$(_t_chatter "$P1" "$T1"; _t_denial "$P1" "$T2" false | sed 's/"toolDenialKind":"permission-rule"/"toolDenialKind":"automode-blocked"/')
" SUBLINES= WFLINES= WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR=none \
    _t_row den-other-denial-kind-blocks block "$P1" false
  # a payload with no prompt_id judges the whole transcript: the denial blocks
  MAINLINES="$(_t_denial "$P2" "$T1" false)
" SUBLINES= WANT_SUBSTR='printenv KIT_UNATTENDED' WANT_ERR= \
    _t_row den-no-prompt-id-blocks block "" false
  # the question arm still runs when the denial arm allows, and its loop guard holds
  MAINLINES="$(_t_denial "$P1" "$T1" false; _t_stopblock "$T2")
" SUBLINES= WANT_SUBSTR='ask.sh' WANT_ERR= \
    _t_row den-answered-then-question-asks block "$P1" false 'Which colour do you prefer?'
  MAINLINES="$(_t_denial "$P1" "$T1" false; _t_stopblock "$T2")
" SUBLINES= WANT_SUBSTR= WANT_ERR= \
    _t_row den-answered-then-question-guarded allow "$P1" true 'Which colour do you prefer?'
  # a PreToolUse hook's deny (the role gate's, say) is written with the same kind and decision but "source":"hook",
  # and names its own route: not this arm's, ALLOW
  MAINLINES="$(_t_denial "$P1" "$T1" false hook)
" SUBLINES= WANT_SUBSTR= WANT_ERR=none \
    _t_row den-hook-source-allows allow "$P1" false
  # a guard this arm cannot read fails OPEN, or it would re-block the same refusal at every stop:
  # stop_hook_active true with no Stop block in the transcript (a harness that moved the block's trace) ...
  MAINLINES="$(_t_denial "$P1" "$T1" false)
" SUBLINES= WANT_SUBSTR= WANT_ERR=some \
    _t_row den-active-but-no-block-allows allow "$P1" true
  # ... and a Stop block row with no timestamp
  MAINLINES="$(_t_denial "$P1" "$T1" false; printf '%s\n' '{"parentUuid":"u1","isSidechain":false,"attachment":{"type":"hook_blocking_error","hookName":"Stop","toolUseID":"x","hookEvent":"Stop","blockingError":{"blockingError":"fixture reason","command":"stop-ask.sh"}},"type":"attachment","uuid":"b-nostamp","sessionId":"S"}')
" SUBLINES= WANT_SUBSTR= WANT_ERR=some \
    _t_row den-unstamped-block-allows allow "$P1" true
  # (den-g) fail open with one stderr line: a transcript that is missing, one that is unreadable, a payload with no transcript_path, an unparseable payload
  _row den-missing-transcript-allows "$(_t_payload "$tmp/no-such-dir/main.jsonl" "$P1" false)" allow '' some
  _t_denial "$P1" "$T1" false > "$tmp/unreadable.jsonl"; chmod 000 "$tmp/unreadable.jsonl"
  if [ ! -r "$tmp/unreadable.jsonl" ]; then   # a superuser reads a mode-000 file: the row has no subject there
    _row den-unreadable-transcript-allows "$(_t_payload "$tmp/unreadable.jsonl" "$P1" false)" allow '' some
  fi
  chmod 600 "$tmp/unreadable.jsonl"
  _row den-no-transcript-path-allows '{"stop_hook_active":false,"last_assistant_message":"Done."}' allow '' some
  _row den-unparseable-payload-allows 'this is not json at all' allow '' some
  _row den-empty-payload-allows '' allow '' some

  # WHAT THE HOOK CANNOT SEE, said in its own header (a measured unattended run met both): a leg's refusal that comes after the session's last Stop (no Stop
  # runs again to judge it), and a call the harness records as user-rejected, which carries no permission decision for the denial arm's key to match.
  local hdr
  hdr="$(awk '/^set -uo pipefail/ { exit } { print }' "$hook" | tr '\n' ' ' | tr -s ' ')"
  printf '%s' "$hdr" | grep -F "after the session's last Stop" >/dev/null || cf "(hdr-a) stop-ask.sh's header does not say it cannot see a leg's refusal that comes after the session's last Stop"
  printf '%s' "$hdr" | grep -F 'user-rejected' >/dev/null || cf "(hdr-b) stop-ask.sh's header does not say it cannot see a call the harness records as user-rejected"

  rm -rf "$tmp"
  finish "scripts/hooks/stop-ask.sh blocks once (valid JSON, naming ask.sh) when a turn ends on a question — including one wrapped in Markdown emphasis or preceded by an escaped quote — blocks a question followed by an offer in the final paragraph, reads the full-width question mark (U+FF1F) as a question mark (and not in code, a URL or an earlier paragraph), and allows the loop-guarded re-invocation, a statement ending, a question in an earlier paragraph, a \"?\" in code or a URL, and an empty or absent message; and, read from the transcript, blocks once (valid JSON, naming the route) when the harness denied a tool call of this prompt in the main transcript, by its permission mode or by a path deny rule, or one newer than the last block in a dispatched leg's file (an Agent's, or a Workflow's under subagents/workflows/, whichever prompt dispatched it), and allows when a later Stop block answered it, when the main transcript's denial is another prompt's or a hook's, only quoted or replayed, or the transcript cannot be read"
}

# =============================================================================
# CASE — `--card <ID>` WRITES THE PARKED CARD INTO THE QUESTION FILE, AND A BAD ID IS REFUSED WITH A WAY OUT.
# RED FIRST: the unfixed ask.sh has no --card (it refuses it as an unknown option).
# The question file carries `**Parks card:** <ID>` in the asker/time field style, which is what
# check-board's answered-question arm reads. --card is optional: a question that parks nothing is legal.
# A malformed id and a well-formed id with no card on the board each refuse with a Next: line, a
# refusal= record, and no question file written.
# =============================================================================
case_ask_card_option_records_the_parked_card() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh"
  [ -x "$a" ] || _fixture_die "case_ask_card_option_records_the_parked_card: scripts/ask.sh is not in the sandbox or not executable"
  _ask_fill_pm "$SB_WORK"
  seed_issue blocked "$SB_PREFIX-850" parked chore "A parked card"
  seed_issue todo    "$SB_PREFIX-851" waiting chore "A card still in todo"

  local out rc qf n_files
  _ask_nfiles() { local c=0 f; for f in "$SB_WORK/dev/questions"/*-ask.md; do [ -f "$f" ] && c=$((c+1)); done; printf '%s' "$c"; }

  # (a) the card named is written into the question file.
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/ask.sh --role Dev "How long?" --default "Hold." --card "$SB_PREFIX-850" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --card $SB_PREFIX-850 exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  qf="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p')"
  if [ -f "$qf" ]; then
    grep -qxF "**Parks card:** $SB_PREFIX-850" "$qf" \
      || cf "(a) the question file has no '**Parks card:** $SB_PREFIX-850' line: $(tr '\n' '|' < "$qf" | cut -c1-300)"
  else
    cf "(a) no question file was written (output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200))"
  fi

  # (b) a card in another column is found too; and with no --card the line is absent (a question that parks nothing is legal).
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/ask.sh --role Dev "Which?" --default "A." --card "$SB_PREFIX-851" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --card for a card in todo/ exited $rc, want 0"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-b2" ./scripts/ask.sh --role Dev "No card?" --default "A." 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b control) an ask with no --card exited $rc, want 0"
  qf="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p')"
  if [ -f "$qf" ]; then
    grep -q 'Parks card' "$qf" && cf "(b control) a question with no --card carries a Parks card line"
  fi

  # (c) a malformed id refuses: exit 2, a Next:, a refusal= record, no file written.
  n_files="$(_ask_nfiles)"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/ask.sh --role Dev "q?" --default "d" --card "not an id" 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] || cf "(c) --card 'not an id' exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *'Next:'*) : ;; *) cf "(c) the malformed-id refusal has no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  grep -q 'refusal=ask-card-malformed' "$SB_TMP/rec-c"/*.tsv 2>/dev/null \
    || cf "(c) no refusal=ask-card-malformed record: $(cat "$SB_TMP/rec-c"/*.tsv 2>/dev/null | cut -c1-200)"
  [ "$(_ask_nfiles)" = "$n_files" ] || cf "(c) a question file was written by a refused ask"

  # (d) a well-formed id that names no card refuses: exit 1, a Next:, a refusal= record, no file written.
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/ask.sh --role Dev "q?" --default "d" --card "$SB_PREFIX-999" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(d) --card for a card that does not exist exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *'Next:'*) : ;; *) cf "(d) the card-not-found refusal has no Next: line" ;; esac
  grep -q 'refusal=ask-card-not-found' "$SB_TMP/rec-d"/*.tsv 2>/dev/null \
    || cf "(d) no refusal=ask-card-not-found record: $(cat "$SB_TMP/rec-d"/*.tsv 2>/dev/null | cut -c1-200)"
  [ "$(_ask_nfiles)" = "$n_files" ] || cf "(d) a question file was written by a refused ask"

  # (e) --card with no value is the shared need_val refusal, exit 2.
  out="$( cd "$SB_WORK" && ./scripts/ask.sh --role Dev "q?" --default "d" --card 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] || cf "(e) --card with no value exited $rc, want 2"

  finish "ask.sh --card <ID> writes '**Parks card:** <ID>' into the question file for a card in any column; an ask with no --card is still legal and writes no such line; a malformed id (exit 2) and an id naming no card (exit 1) each refuse with a Next: line and a refusal= record and write no file"
  teardown
}

# =============================================================================
# CASE — `--card <PARENT>-sN` FINDS A SLICE THAT subtask.sh new MINTED.
# A slice lives at progress/subtasks/<parent>/<column>/<id>-<slug>.md, one level deeper than a card, so a
# lookup that globs progress/subtasks/*/ never reaches it and refuses a real slice as ask-card-not-found.
# The id is matched exactly, through lib/card-field.sh's kit_card_id_of_path: a slice's id is never read as
# its parent's, and a suffix no slice carries still refuses.
# =============================================================================
case_ask_card_finds_a_minted_slice() {
  cf_reset
  local L="ask.sh --card <PARENT>-sN finds a slice subtask.sh new minted (in the checkout and in the mover's worktree) and writes it as the parked card; an unminted suffix still refuses ask-card-not-found"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  if ! { [ -x "$SB_WORK/scripts/ask.sh" ] && [ -x "$SB_WORK/scripts/subtask.sh" ]; }; then
    skp "$L" "ask.sh or subtask.sh is absent from this tree"; teardown; return
  fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp_lived "$L" ".claude/templates/SUBTASK.template.md is absent from this tree"; teardown; return
  fi
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  local pid="$SB_PREFIX-852" out rc qf
  seed_issue todo "$pid" parent chore "Decomposition parent"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$pid" s1 sliced --title "Slice" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_ask_card_finds_a_minted_slice: subtask.sh new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _ask_fill_pm "$SB_WORK"

  # (a) the minted slice is found wherever the mint left it, and named in the question file.
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/ask.sh --role Dev "Which API?" --default "The old one." --card "$pid-s1" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) --card $pid-s1 for a minted slice exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  qf="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p')"
  if [ -f "$qf" ]; then
    grep -qxF "**Parks card:** $pid-s1" "$qf" || cf "(a) the question file has no '**Parks card:** $pid-s1' line"
  elif [ "$rc" -eq 0 ]; then
    cf "(a) no question file was written (output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200))"
  fi

  # (b) the same slice when only the checkout holds it (the mover's worktree removed): the column level is read there too.
  rm -rf "$SB_WORK/.kanban-wt"; git -C "$SB_WORK" worktree prune >/dev/null 2>&1
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "origin/$SB_TRUNK" -- progress >/dev/null 2>&1
  ls "$SB_WORK/progress/subtasks/$pid"/*/"$pid-s1"-*.md >/dev/null 2>&1 \
    || _fixture_die "case_ask_card_finds_a_minted_slice: the checkout holds no copy of the slice"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/ask.sh --role Dev "Again?" --default "Yes." --card "$pid-s1" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --card $pid-s1 with the slice only in the checkout exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"

  # (c) a suffix no slice carries refuses, and the parent's id still resolves to the parent.
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/ask.sh --role Dev "q?" --default "d" --card "$pid-s2" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(c) --card $pid-s2 (no such slice) exited $rc, want 1"
  grep -q 'refusal=ask-card-not-found' "$SB_TMP/rec-c"/*.tsv 2>/dev/null || cf "(c) no refusal=ask-card-not-found record for $pid-s2"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/ask.sh --role Dev "q?" --default "d" --card "$pid" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) --card $pid (the parent) exited $rc, want 0"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE ANSWERED-QUESTION RECONCILE IS NAMED WHERE EACH READER WILL MEET IT.
# RED FIRST: none of these texts names it. Section-bounded, the way the unattended-branch case reads
# its sections: a mention elsewhere in a file is not where the reader is when it decides.
#   - orchestrator.md: a section making an answered, unreconciled question ready work, the PM-hat leg
#     bounded to three acts, anything unruled filed again through ask.sh, and a plain statement that
#     recording a principal's answer is not a product-scope call (the "not the hat for" paragraph points at it);
#   - orchestrate/SKILL.md: step 0 names it;
#   - start/SKILL.md § 4: the unattended pick order puts it BEFORE the oldest in_progress item;
#   - process/contracts/ask.md § 5: names the project's half;
#   - pm.md and dev.md: a card parked on a question passes --card, and the move's --note names the question file.
# =============================================================================
case_answered_question_reconcile_is_named_where_it_is_read() {
  cf_reset
  local role="$REAL_REPO_ROOT/.claude/roles/orchestrator.md"
  local skill="$REAL_REPO_ROOT/.claude/skills/orchestrate/SKILL.md"
  local start="$REAL_REPO_ROOT/.claude/skills/start/SKILL.md"
  local contract="$REAL_REPO_ROOT/process/contracts/ask.md"
  local pm="$REAL_REPO_ROOT/.claude/roles/pm.md"
  local dev="$REAL_REPO_ROOT/.claude/roles/dev.md"
  local f
  for f in "$role" "$skill" "$start" "$contract" "$pm" "$dev"; do
    [ -f "$f" ] || _fixture_die "case_answered_question_reconcile_is_named_where_it_is_read: no $f in the published kit at $REAL_REPO_ROOT"
  done

  # _need <label> <text> <fragment>… — each fragment must appear in the text.
  _need() {
    local label="$1" text="$2" frag; shift 2
    for frag in "$@"; do
      case "$text" in *"$frag"*) : ;; *) cf "$label does not say: $frag" ;; esac
    done
  }

  local sec
  sec="$(_orch_between "$role" '### An answered question is ready work' '### ')"
  [ -n "$sec" ] || cf "orchestrator.md has no '### An answered question is ready work' section"
  _need "orchestrator.md § An answered question is ready work" "$sec" \
    'PM-hat' 'Record the answer' '`[decision: D-NN]`' 'blocked/' '`./scripts/ask.sh`' \
    'not a product-scope call' 'check-board.sh' 'never rules'
  sec="$(_orch_between "$role" 'It is *not* the hat for' '## Model & effort contract')"
  [ -n "$sec" ] || cf "orchestrator.md has no 'It is *not* the hat for' paragraph before '## Model & effort contract'"
  _need "orchestrator.md's 'not the hat for' paragraph" "$sec" 'An answered question is ready work'

  sec="$(_orch_between "$skill" '### Step 0. Setup' '### Step 1. Phase 1')"
  [ -n "$sec" ] || cf "orchestrate/SKILL.md has no step 0 section ending at '### Step 1. Phase 1'"
  _need "orchestrate/SKILL.md step 0" "$sec" 'answered, unreconciled question' 'PM-hat' 'An answered question is ready work'

  sec="$(_orch_between "$start" '- **Unattended (`KIT_UNATTENDED=1`):**' '## What this skill deliberately does not do')"
  [ -n "$sec" ] || cf "start/SKILL.md has no unattended branch ending at '## What this skill deliberately does not do'"
  _need "start/SKILL.md § 4's unattended branch" "$sec" 'answered' 'unreconciled'
  local before_answered="${sec%%answered*}" before_inprog="${sec%%oldest \`in_progress\`*}"
  [ "${#before_answered}" -lt "${#before_inprog}" ] \
    || cf "start/SKILL.md § 4's unattended pick order names the answered question AFTER the oldest in_progress item — it must come first"

  sec="$(_orch_between "$contract" '## 5. MINIMAL INTERFACE' '## 6. REFERENCE IMPLEMENTATION')"
  [ -n "$sec" ] || cf "contracts/ask.md has no § 5 ending at § 6"
  _need "contracts/ask.md § 5" "$sec" 'answered, not reconciled' 'Orchestrator' '`D-NN`' 'blocked/'

  _need "pm.md" "$(cat "$pm")" '--card' 'question file'
  _need "dev.md" "$(cat "$dev")" '--card' 'question file'

  finish "orchestrator.md (a section and the 'not the hat for' paragraph), orchestrate/SKILL.md step 0, start/SKILL.md § 4's unattended order (answered question before the oldest in_progress item), contracts/ask.md § 5, pm.md and dev.md each name the answered-question reconcile"
}

# =============================================================================
# CASE — ASK.SH REFUSES A QUESTION THAT CARRIES AN ANSWER LINE.
# In a question file a line that opens `**Answer` is the principal's answer block. The text a question carries is the asker's own, so a
# question or a --default holding such a line forges the one thing the file keeps for the principal. The reader counts an answer only below the file's
# `**To answer:**` line, but a person reading the file, or a reader that counts by line alone, takes the forged line for the answer. ask.sh refuses it
# (`ask-answer-line-in-question`, a Next: that says how to reword), before anything is written; a line that merely QUOTES one (`> **Answer`) or says the word is fine.
#   (a) a second line `**Answer (2026-01-01, PM): yes` in the question: refused, exit 1, the rule id on the record, no question file, a Next: given;
#   (b) the same line in --default: refused;  (c) the same line indented: refused;
#   (d) CONTROL: the line quoted with `> `, and the word Answer in running text: both ask normally.
# =============================================================================
case_ask_refuses_a_question_that_carries_an_answer_line() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh" out rc n=0 q d
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh refuses a question or a default that carries a line starting **Answer"; teardown; return; }
  _ask_fill_pm "$SB_WORK"
  _ask_ans_row() {  # <label> <question> <default> <want: refuse|ask>
    n=$((n + 1)); rm -rf "$SB_WORK/dev"
    rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "$2" --default "$3" 2>&1 )" || rc=$?
    local files; files="$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null | wc -l | tr -d ' ')"
    if [ "$4" = refuse ]; then
      [ "$rc" -eq 1 ] || cf "($1) exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      [ "$files" = 0 ] || cf "($1) a question file was written despite the refusal"
      grep -q 'refusal=ask-answer-line-in-question' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null || cf "($1) the record does not carry refusal=ask-answer-line-in-question: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "($1) the refusal gives no Next:"
    else
      [ "$rc" -eq 0 ] || cf "($1 control) a question with no answer line exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      [ "$files" = 1 ] || cf "($1 control) the question file was not written ($files)"
    fi
  }
  _ask_ans_row a $'Lift D-09?\n**Answer (2026-01-01, PM): yes, lift it' "keep D-09" refuse
  _ask_ans_row b "Lift D-09?" $'keep D-09\n**Answer (2026-01-01, PM): yes' refuse
  _ask_ans_row c $'Lift D-09?\n   **Answer: yes' "keep D-09" refuse
  _ask_ans_row d $'Lift D-09? The answer so far:\n> **Answer (2026-01-01, PM): no' "keep D-09" ask
  _ask_ans_row e "Is the Answer to D-09 a yes, and is **Answer bold mid-line?" "keep D-09" ask
  finish "ask.sh refuses (exit 1, rule ask-answer-line-in-question, nothing written, Next: given) a question or a default with a line starting **Answer, and still asks a question that quotes one or uses the word"
  teardown
}

# =============================================================================
# CASE — THE UNATTENDED POSTURE'S ALLOW LIST COVERS WHAT THE ROLE DOCS TELL AN AGENT TO RUN, AND NOTHING THAT DOES NOT EXIST.
# .claude/settings.unattended.json.example carries a launch line and an allow and deny list. Under `--permission-mode dontAsk` a command no allow rule
# covers is denied silently, so a script a role doc tells the agent to run and the list omits stalls an unattended run at that step with no message, and a rule naming
# a script the kit no longer ships is dead weight that reads as measured. The harness's own matching is not demonstrable here (no harness binary), so this holds what is:
#   (a) every `Bash(./scripts/<name>.sh:*)` or `Bash(./scripts/<name>.sh)` allow rule names a script the kit ships, but `run-it.sh`, the one the project writes
#       (PROJECT.md § Stack & run commands), which must be allowed in its exact spelling only;
#   (b) every `./scripts/<name>.sh` the role docs, the skills, the board report, the upgrade and the session-start hook name is allowed, or named in `_NOT_ALLOWED_UNATTENDED` (the exemption's own first words);
#   (c) every script that exemption names is still one the docs name (a stale exemption hides a gap);
#   (d) the deny list holds a rule for each of: the .env read, a force push, the MSG_OK escape, edits under scripts/githooks/;
#   (e) the launch line carries `dontAsk`, a turn cap and a spend cap, and the start skill points at the line instead of restating it.
# The instrument is proven on planted files first: one with a rule dropped, one with a rule for a script that does not exist, one with no caps.
# =============================================================================
_ask_posture_allowed() { grep -oE '"Bash\(\./scripts/[a-z0-9-]+\.sh(:\*)?\)"' "$1" | sed -E 's/.*scripts\/([a-z0-9-]+\.sh).*/\1/' | sort -u; }
_ask_posture_exempt() { grep -E '^[[:space:]]*"_NOT_ALLOWED_UNATTENDED"' "$1" | sed -E 's/^[^:]*:[[:space:]]*"//; s/ — .*//' | grep -oE '[a-z0-9-]+\.sh' | sort -u; }
_ask_posture_named() { grep -rhoE '\./scripts/[a-z0-9-]+\.sh' "$1/.claude/roles" "$1/.claude/skills" "$1/scripts/check-board.sh" "$1/scripts/kit-upgrade.sh" "$1/scripts/hooks/session-start.sh" 2>/dev/null | sed 's#\./scripts/##' | sort -u; }
# _ask_posture_gaps <settings file> <tree> — prints the names the docs run that the list neither allows nor exempts, then, after a line `--`, the allowed names the tree does not ship.
_ask_posture_gaps() {
  local f="$1" t="$2" n
  for n in $(_ask_posture_named "$t"); do
    _ask_posture_allowed "$f" | grep -x "$n" >/dev/null || _ask_posture_exempt "$f" | grep -x "$n" >/dev/null || echo "$n"
  done
  echo '--'
  for n in $(_ask_posture_allowed "$f"); do [ -f "$t/scripts/$n" ] || [ "$n" = run-it.sh ] || echo "$n"; done
}
case_the_unattended_posture_allow_list_covers_what_the_roles_run() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" t="$REAL_REPO_ROOT" out ctl n
  [ -f "$f" ] || _fixture_die "case_the_unattended_posture_allow_list_covers_what_the_roles_run: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  [ -d "$t/.claude/roles" ] || { skp "the unattended posture's allow list covers what the roles run" ".claude/roles is absent from this tree"; return; }
  ctl="$(mktemp -d)" || _fixture_die "case_the_unattended_posture_allow_list_covers_what_the_roles_run: mktemp -d failed"
  _scratch_register "$ctl"
  # THE INSTRUMENT, over planted trees, before the real one.
  mkdir -p "$ctl/.claude/roles" "$ctl/scripts"; : > "$ctl/scripts/aa.sh"; : > "$ctl/scripts/bb.sh"
  printf 'run ./scripts/aa.sh then ./scripts/bb.sh\n' > "$ctl/.claude/roles/x.md"
  printf '{\n  "_NOT_ALLOWED_UNATTENDED": "bb.sh — the operator'"'"'s",\n  "permissions": {"allow": [\n    "Bash(./scripts/aa.sh:*)",\n    "Bash(./scripts/gone.sh:*)"\n  ]}\n}\n' > "$ctl/ok.json"
  printf '{\n  "permissions": {"allow": [\n    "Bash(./scripts/gone.sh:*)"\n  ]}\n}\n' > "$ctl/bad.json"
  out="$(_ask_posture_gaps "$ctl/ok.json" "$ctl")"
  [ "$out" = "$(printf -- '--\ngone.sh')" ] || _fixture_die "the posture instrument misread a planted list (a covered script, an exempt one and a dead rule): $(printf '%s' "$out" | tr '\n' '|')"
  out="$(_ask_posture_gaps "$ctl/bad.json" "$ctl")"
  [ "$out" = "$(printf 'aa.sh\nbb.sh\n--\ngone.sh')" ] || _fixture_die "the posture instrument missed the scripts a planted list omits: $(printf '%s' "$out" | tr '\n' '|')"
  rm -rf "$ctl"
  # THE SUBJECT.
  out="$(_ask_posture_gaps "$f" "$t")"
  n="$(printf '%s\n' "$out" | awk '/^--$/ {exit} {print}' | tr '\n' ' ')"
  [ -z "$n" ] || cf "(b) the role docs and skills tell an agent to run script(s) the allow list neither allows nor exempts: ${n}— under dontAsk that step is denied by the harness"
  n="$(printf '%s\n' "$out" | awk 'f {print} /^--$/ {f=1}' | while IFS= read -r n; do _member_removed "scripts/$n" || printf '%s ' "$n"; done)"
  [ -z "$n" ] || cf "(a) the allow list names script(s) the kit does not ship: $n"
  ! grep -qF '"Bash(./scripts/run-it.sh:' "$f" || cf "(a) the allow list lets ./scripts/run-it.sh take arguments: the project's own script is allowed in its exact spelling only"
  for n in $(_ask_posture_exempt "$f"); do
    _ask_posture_named "$t" | grep -x "$n" >/dev/null || cf "(c) _NOT_ALLOWED_UNATTENDED exempts $n, which no role doc, skill, board report, upgrade or session-start hook names any more"
  done
  for n in 'Read(./.env)' 'Bash(git push --force' 'Bash(MSG_OK=*)' 'Edit(**/scripts/githooks/**)'; do
    grep -qF "\"$n" "$f" || cf "(d) the deny list does not hold $n"
  done
  grep -E '^[[:space:]]*"_LAUNCH_LINE"' "$f" | grep -F -- '--permission-mode dontAsk' | grep -F -- '--max-turns <' | grep -F -- '--max-budget-usd <' >/dev/null \
    || cf "(e) the launch line lacks --permission-mode dontAsk, or a --max-turns or --max-budget-usd with its value (the prose after the line does not count)"
  grep -qF '_LAUNCH_LINE' "$t/.claude/skills/start/SKILL.md" || cf "(e) the start skill does not point at the launch line"
  ! grep -qF -- '--max-turns' "$t/.claude/skills/start/SKILL.md" || cf "(e) the start skill restates the launch line's flags: one home, and it is the settings example"
  finish "the unattended posture's allow rules name only shipped scripts, cover every script the role docs and skills run (or name it as exempt, and the exemption is not stale), the deny list holds the four deny rules, and the launch line has dontAsk and both caps, stated once (checked with floor tools, the instrument proven on planted lists)"
}

# =============================================================================
# CASE — THE UNATTENDED PROFILE ALLOWS THE BRANCH PUSH ONLY, AND ITS GUARD-FILE DENIES MATCH AT ANY DEPTH.
# `Bash(git push:*)` allowed every push, so a spelling no deny rule names (`--del`, `-uf`, `HEAD:refs/heads/main`) reached the remote with nothing to stop it, and the kit ships no pre-push hook (a hook can
# only read a variable the author sets). Under `dontAsk` a call no allow rule covers is denied, so the narrow route is the allow list: the pushes the role docs name, the branch push, and nothing wider. The
# Edit denies of the guard files were written relative to the session's directory; the documentation's Read and Edit patterns are gitignore-style and `**/` matches at any depth, so the denies are written
# `Edit(**/scripts/...)` and reach a linked worktree's copy (`.worktrees/<branch>/scripts/hooks/...`) too.
#   (a) the allow list's push rules are the branch pushes and nothing else: the two spellings the skills type (`git push -u origin <kind>/*` and `git push origin <kind>/*`) for each branch kind (e), and no other
#       allow rule covers a push to the trunk, asked plain and behind a git option (`-C`, `-c`);
#   (b) each guard file's Edit deny is written twice, bare (the spelling released Verify lines name) and in the `**/` form: the hooks, the libraries they load, config.sh, run-it.sh and its probe list, and the files that wire an agent;
#   (c) the guard file the landing holds, lib/qa-gate.sh, has its `git mv` deny beside its Edit deny;
#   (d) the profile no longer says a worktree copy matches none of the rules, and says what it rests on;
#   (e) the branch kinds are read from the Dev role doc, and each is pushable in both spellings;
#   (f) no role doc tells an agent to push a card to the trunk with a bare push.
# =============================================================================
case_the_unattended_profile_allows_the_branch_push_only_and_its_guard_denies_match_at_any_depth() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" n
  [ -f "$f" ] || { skp "the unattended profile allows only the branch push and its guard denies match at any depth" ".claude/settings.unattended.json.example is absent from this tree"; return; }
  for n in 'Bash(git push -u origin feature/*)' 'Bash(git push origin feature/*)'; do
    grep -qF "\"$n\"" "$f" || cf "(a) the allow list does not hold the branch push $n"
  done
  for n in scripts/githooks/\*\* scripts/hooks/\*\* scripts/config.sh scripts/lib/hat-file.sh scripts/lib/qa-gate.sh scripts/lib/hook-json.sh scripts/lib/refuse.sh scripts/run-it.sh scripts/run-it.probes \
           .claude/settings.json .claude/settings.local.json .claude/settings.unattended.json .claude/settings.unattended.json.example .codex/hooks.json .codex/config.toml .agents/hooks.json; do
    grep -qF "\"Edit(**/$n)\"" "$f" || cf "(b) the deny list does not hold Edit(**/$n)"
    grep -qF "\"Edit($n)\"" "$f" || cf "(b) the deny list no longer holds the bare Edit($n), the spelling the shipped Verify lines and the profile's cases name"
  done
  grep -qF '"Bash(git mv *scripts/lib/qa-gate.sh*)"' "$f" || cf "(c) no git mv deny beside the qa-gate.sh Edit deny"
  # (e) the branch kinds are DERIVED from the Dev role doc (`feature|fix|refactor/<PREFIX>-NNN-<slug>`), never listed here: every kind is pushable in both spellings
  local dev="$REAL_REPO_ROOT/.claude/roles/dev.md" kinds k
  if [ -f "$dev" ]; then
    kinds="$(grep -o '`[a-z|]*/<PREFIX>-NNN-<slug>`' "$dev" | head -1 | tr -d '`' | sed 's#/.*##' | tr '|' ' ')"
    [ -n "$kinds" ] || cf "(e) no branch kinds could be read from the Dev role doc, so the allow list's coverage of them was not judged"
    for k in $kinds; do
      grep -qF "\"Bash(git push -u origin $k/*)\"" "$f" || cf "(e) the allow list does not hold the push of a $k/ branch (git push -u origin $k/*), a kind the Dev role doc names"
      grep -qF "\"Bash(git push origin $k/*)\"" "$f" || cf "(e) the allow list does not hold the push of a $k/ branch (git push origin $k/*), a kind the Dev role doc names"
    done
  fi
  # (a) nothing wider: every push rule is one of the derived pair, and no other rule covers a push to a trunk
  local rule nr=0
  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    nr=$((nr + 1))
    case "$rule" in
      'Bash(git push'*)
        n=""; for k in ${kinds:-feature fix refactor}; do case "$rule" in "Bash(git push -u origin $k/*)"|"Bash(git push origin $k/*)") n=1 ;; esac; done
        [ -n "$n" ] || cf "(a) the allow list holds a push that is no branch push: $rule" ;;
      *) for n in "git push" "git -C . push" "git -c a=b push"; do
           _up_match "$rule" Bash "$n origin some-trunk" && cf "(a) an allow rule covers a push to the trunk ($n origin some-trunk): $rule"
         done ;;
    esac
  done <<UP_PUSH_EOF
$(_up_list "$f" allow)
UP_PUSH_EOF
  [ "$nr" -gt 0 ] || cf "(a) (control) no allow rule was read from the profile, so the scan covered nothing"
  # (f) no role doc tells an agent to push a card to the trunk with a bare push, which the narrowed profile refuses: it lands through register-commit.sh
  for k in "$REAL_REPO_ROOT/.claude/roles/dev.md" "$REAL_REPO_ROOT/.claude/roles/pm.md"; do
    [ -f "$k" ] || continue
    grep -E 'commit and push (the|a) (new )?(`progress/todo/` )?card' "$k" >/dev/null && cf "(f) ${k##*/roles/} still tells an agent to commit and push a card to the trunk (a push the unattended profile refuses); it names register-commit.sh"
  done
  grep -F 'register-commit.sh' "$REAL_REPO_ROOT/.claude/roles/pm.md" | grep -F 'Definition of Ready' >/dev/null || cf "(f) pm.md's Definition-of-Ready step does not land the card(s) with register-commit.sh"
  grep -qF "matches none of them" "$f" && cf "(d) the profile still says a linked worktree's copy matches none of the deny rules"
  grep -qF "at any depth" "$f" || cf "(d) the profile does not say what the worktree reach rests on (the documented any-depth match)"
  finish "the unattended profile allows the branch push in two spellings, and no other allow rule covers a push to the trunk, plain or behind -C or -c; it writes each guard file's Edit deny in the **/ form too, holds a git mv deny for lib/qa-gate.sh, and no longer says a worktree copy matches none of the denies"
}

# =============================================================================
# CASE — THE UNATTENDED PROFILE ALLOWS, OR NAMES WITH ITS ROUTE, EVERY COMMAND EVERY ENTRY-POINT SKILL GIVES AND EVERY TOOL IT CALLS, AND THE HAT CAN BE DECLARED WITH A TOOL IT ALLOWS.
# (The case keeps its first name, which cards and notes cite: it first read the start skill alone, then widened to every entry point.)
# The case above derives the SCRIPTS an agent is told to run. The start skill also gives commands that are not scripts (a version probe, the read of KIT_UNATTENDED,
# `mkdir -p .kit`, the principal read) and names the tool that declares the hat; under `--permission-mode dontAsk` a call no allow rule covers is refused with no message,
# so a successor stalled at its first step. Here:
#   DERIVED  the population is the start skill's own text, never a list typed here: every inline code span that holds a space and does not open with `<`, and every line of a
#            fenced block (_up_start_cmds; a one-word span and a span wrapped across two lines are not selected), plus the tools its hat step names in backticks (`Edit`, `Write`). The CLASS of each command (the agent runs it unattended; attended
#            only, its script named in _NOT_ALLOWED_UNATTENDED; a human's act) is a judgement, held in _up_class: a command the table does not know fails the case, so a
#            command added to the skill is classified before it ships. A SETTING the skill names in a span of one word (a dotted git config key such as `core.hooksPath`, an
#            environment variable such as `KIT_UNATTENDED`) is read by a command too, so it is in the population (_up_settings) and needs a route (_up_setting_route) that the profile
#            allows and that the same bullet names; a setting the table does not know fails the case.
#   ENTRY    the skills read are every ENTRY-POINT skill: one whose own `description:` names the slash command that opens it (`/<its directory name>`, _up_entry_skills), because
#            an unattended launch opens a session on exactly those (`/start`, `/orchestrate`). A skill that no launch line, wake prompt or human types as a command is loaded by another
#            skill and is not read here. Each entry-point skill's spans and fenced lines are classified by _up_class, every one, whether it opens with `git` or `./scripts/` or not.
#   PREFIX   a span that opens with `NAME=` in a bullet or paragraph that tells the reader to "prefix" is a prefix on a command, and an allow rule does not match past one
#            (_up_prefix_spans; a LOWER BOUND: it reads the word "prefix", not every way to say it).
#   TOOLS    a tool the skill tells the session to call (_up_tools: the harness's tool names in a span, as "<Name> tool", or the word Workflow) is gated like a command: the profile holds a rule
#            for it, or the skill carries an unattended spelling (the words "unattended spelling", in the bullet or paragraph that names the tool), or the tool is one the harness was observed not to gate (_up_tool_route; a name the table does not know fails).
#   MODELLED the harness's matching rule, from three sources, none of them the harness: (1) the profile's own account (_THE_ALLOW_LIST_AND_WHERE_IT_CAME_FROM): a compound command
#            (&&, ||, ;, |) runs only when every part is allowed, and an allow rule does not match past a leading NAME=value;
#            and a command substitution (`$(…)` or backticks) is read as a compound is, its inner command checked on its own, so `ls x $(rm y)` is not allowed because `ls` is: a modelling choice, not a
#            measurement (the denials observed held other features beside the substitution, so none isolates it); (2) the permissions documentation's matching rules:
#            `Bash(<prefix>:*)` matches the prefix at a word boundary, a rule without `:*` matches the exact command, a `*` elsewhere is a glob,
#            a deny wins over an allow; (3) the denials observed under this profile: a `Write` is refused while the bare `Edit` rule stands, so a bare `Edit` does not cover a `Write`;
#            (4) the documentation: a `Write` is checked against `Edit(<path>)` rules, and a `Write(<path>)` rule is accepted and never matched.
#   JOINED   a call that joins probes with `;`, `&&`, `|`, redirection or a loop is denied whole when any part is unlisted, so the skill says each probe is its own call and a file is read
#            with the read tool (a literal check on the "Who is watching" bullet), and an attended-only command is preceded, in its own bullet, by the words that say so.
#   LIMITS   the tool arm's spelling route is a co-occurrence test of the words "unattended spelling" in one bullet or paragraph, so a paragraph that says there is none passes; the setting arm reads a
#            setting named in a one-word span, and a launch-environment setting needs a bullet that says "launch";
#            _up_class classes any span that starts with `/` as prose, so an absolute-path command an entry-point skill gave is never classified here and the case could not go red on it;
#            it cannot prove the harness's matcher (a `:*` the harness reads as a legacy suffix only at the end of a pattern once matched nothing, so a model that ignores that
#            class of surprise reads green on a dead rule), and it splits a compound without reading quotes. The next-best measures: the Verify: line of the release note (the real file carries the entries), the planted profiles below (the model's own ablation),
#            and the denied calls among the first five of each successor in the next unattended hour.
# =============================================================================
# _up_list <settings file> allow|deny — the entries of permissions.<key>, one per line.
_up_list() { awk -v k="$2" '$0 ~ "^[[:space:]]*\"" k "\": \\[" { f = 1; next } f && /^[[:space:]]*\]/ { exit } f { print }' "$1" | sed -E 's/^[[:space:]]*"//; s/",?[[:space:]]*$//'; }
# _up_match <rule> <tool> <argument> — does the one rule cover the call? Exit 0 when it does.
_up_match() {
  local e="$1" tool="$2" arg="$3" b p rt
  [ "$e" = "$tool" ] && return 0
  rt="$tool"; [ "$tool" = Write ] && rt=Edit   # a Write is checked against Edit(<path>) rules; Write(<path>) rules match nothing
  case "$e" in "$rt("*")") : ;; *) return 1 ;; esac
  b="${e#"$rt"(}"; b="${b%)}"
  if [ "$tool" = Bash ]; then
    case "$b" in
      *:\*) p="${b%:\*}"; [ "$arg" = "$p" ] && return 0; case "$arg" in "$p "*) return 0 ;; esac; return 1 ;;
      *\**) case "$arg" in $b) return 0 ;; esac; return 1 ;;
      *) [ "$arg" = "$b" ]; return ;;
    esac
  fi
  # a relative rule is the session's own directory: it never covers an absolute path, a home path or a `..` escape (the harness resolves the project's own absolute path, which this model does not)
  case "$arg" in /*|'~'*|..|../*) case "$b" in /*|'~'*) : ;; *) return 1 ;; esac ;; esac
  arg="${arg#./}"; b="${b#./}"
  case "$arg" in $b) return 0 ;; esac
  return 1
}
# _up_decide <settings file> <tool> <argument> — prints denied, allowed or unlisted for one call (a deny wins).
_up_decide() {
  local f="$1" tool="$2" arg="$3" e
  while IFS= read -r e; do
    [ -n "$e" ] && _up_match "$e" "$tool" "$arg" && { echo denied; return; }
  done <<EOF
$(_up_list "$f" deny)
EOF
  while IFS= read -r e; do
    [ -n "$e" ] && _up_match "$e" "$tool" "$arg" && { echo allowed; return; }
  done <<EOF
$(_up_list "$f" allow)
EOF
  echo unlisted
}
# _up_bash <settings file> <command line> — prints allowed when every part of the compound is, else "<decision>: <the first part that is not>". A command substitution ($( … ) or backticks) is split as a compound is: its inner command is a part of the call, so it is checked on its own.
_up_bash() {
  local f="$1" part d
  while IFS= read -r part; do
    part="$(printf '%s' "$part" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    [ -n "$part" ] || continue
    d="$(_up_decide "$f" Bash "$part")"
    [ "$d" = allowed ] || { echo "$d: $part"; return; }
  done <<EOF
$(printf '%s\n' "$2" | awk '{ gsub(/&&|\|\||;|\||\$\(|`|\)/, "\n"); print }')
EOF
  echo allowed
}
# _up_start_cmds <SKILL.md> — the commands the skill gives, one per line.
_up_start_cmds() {
  awk '
    /^[[:space:]]*```/ { f = !f; next }
    f { sub(/^[[:space:]]+/, ""); if ($0 != "") print; next }
    { line = $0
      while (match(line, /`[^`]+`/)) {
        s = substr(line, RSTART + 1, RLENGTH - 2); line = substr(line, RSTART + RLENGTH)
        if (s ~ / / && s !~ /^</) print s } }' "$1"
}
# _up_settings <SKILL.md> — the settings the skill names in a span of one word, one per line: a dotted git config key in camelCase, an environment variable name (a trailing =value dropped).
_up_settings() {
  awk '
    /^[[:space:]]*```/ { f = !f; next }
    f { next }
    { line = $0
      while (match(line, /`[^`]+`/)) {
        s = substr(line, RSTART + 1, RLENGTH - 2); line = substr(line, RSTART + RLENGTH)
        sub(/=.*$/, "", s)
        if (s ~ /^[a-z][a-z0-9-]*\.[a-z]*[A-Z][A-Za-z]*$/ || s ~ /^[A-Z][A-Z0-9]*_[A-Z0-9_]+$/) print s } }' "$1" | LC_ALL=C sort -u   # byte order: the planted check below compares a literal, and a collating locale (en_US.UTF-8) puts core.hooksPath before KIT_UNATTENDED
}
# _up_setting_route <setting> — the allowed command the skill must give for reading it (a judgement, like _up_class); "new" when this table does not know it.
_up_setting_route() {
  case "$1" in
    KIT_UNATTENDED) echo 'printenv KIT_UNATTENDED' ;;
    core.hooksPath) echo './scripts/check-board.sh' ;;
    ISSUE_PREFIX) echo config ;;   # a name in scripts/config.sh, read with the Read tool: the skill says where it lives
    KIT_PROGRESS_RUN|KIT_PROGRESS_DIR) echo launch ;;   # set by the operator's launch environment: no command a session runs reads it, so the skill says "launch"
    *) echo new ;;
  esac
}
# _up_block_has <SKILL.md> <a> <b> — exit 0 when one bullet or paragraph of the skill holds both strings.
_up_block_has() {
  awk -v a="$2" -v b="$3" '
    function chk() { if (index(buf, a) && index(buf, b)) hit = 1 }
    /^[[:space:]]*- / || /^#/ || /^[[:space:]]*$/ { chk(); buf = "" }
    { buf = buf "\n" $0 }
    END { chk(); exit hit ? 0 : 1 }' "$1"
}
# _up_attended_first <SKILL.md> <command> — prints ok when the words "attended only" (not "unattended only") come before the command's first appearance in its own bullet, else bad (nothing when it never appears).
_up_attended_first() {
  awk -v c="$2" '
    /^[[:space:]]*- / || /^#/ || /^[[:space:]]*$/ { buf = "" }
    { buf = buf "\n" $0; i = index(buf, c)
      if (i) { print (tolower(substr(buf, 1, i - 1)) ~ /(^|[^n])attended only/) ? "ok" : "bad"; exit } }' "$1"
}
# _up_class <command> — allow (an unattended agent runs it: the profile must allow it), route (attended only: its script is named in _NOT_ALLOWED_UNATTENDED),
# human (a human's act: the profile must not allow it), or new (this table does not know it).
_up_class() {
  case "$1" in
    'printenv KIT_UNATTENDED'|'git --version'|'git config user.name'|'git config user.email'|'bash --version'|'claude --version'|'node --version'|'python3 --version'|'mkdir -p .kit'|'ls progress/'*) echo allow ;;
    './scripts/read-verdict.sh <PREFIX>-NNN'|'./scripts/move-issue.sh <PREFIX>-NNN dev_complete --role Dev'|'git check-ignore -q .claude/settings.local.json') echo allow ;;
    # a work branch read with no cd (the cd / git -C ban stands): three spellings the profile allows as written
    'git log <branch>'|'git diff <trunk>...<branch>'|'git show <branch>:<path>') echo allow ;;
    # the worktree a leg that is a separate session starts in
    'git worktree add --detach <path> <remote>/<trunk>') echo allow ;;
    # a tree read the board contract names (process/contracts/board-mover.md): read-only plumbing, allowed as a prefix
    'git ls-tree'*) echo allow ;;
    # a spelling the skill tells the reader NOT to use: the profile must not allow it, or the skill's warning is false
    'cd <dir>;'|'git -C <dir>') echo refused ;;
    # an invocation a human types, and a span that is a name, a flag or a shape and not a command to run
    /*|'qa:'*|'--decision <D-NN>'|'{ planPath, decisionsForYou: [] }'|'would REFUSE'|'children: none | all_returned'|'kit-feedback: manual'|'── GATE: <name>') echo prose ;;
    './scripts/module.sh list') echo route ;;
    './setup.sh --kit-only'|'./scripts/agent-setup.sh <agent>'|'./scripts/agent-setup.sh --print claude'|'./scripts/agent-setup.sh --unattended <agent>'|'kit-init.sh --enable-hooks') echo human ;;
    *) echo new ;;
  esac
}
# _up_entry_skills <skills dir> — the entry-point skills, one SKILL.md path per line: those whose own description names the slash command that opens them.
_up_entry_skills() {
  local d n
  for d in "$1"/*/; do
    [ -f "${d%/}/SKILL.md" ] || continue
    n="$(basename "$d")"
    awk '/^---[ \t]*$/ { b++; next } b == 1 && /^description:/ { print; exit }' "${d%/}/SKILL.md" \
      | grep -E "(^|[^A-Za-z0-9/.-])/$n([^A-Za-z0-9_-]|\$)" >/dev/null && echo "${d%/}/SKILL.md"
  done
}
# _up_prefix_spans <SKILL.md> — the spans that open with NAME= in a bullet or paragraph that holds the word "prefix", one per line.
_up_prefix_spans() {
  awk '
    function flush(   l, s) { if (index(buf, "prefix")) { l = buf; while (match(l, /`[A-Z][A-Z0-9_]*=[^`]*`/)) { s = substr(l, RSTART + 1, RLENGTH - 2); l = substr(l, RSTART + RLENGTH); print s } } }
    /^[[:space:]]*```/ { f = !f; next }
    f { next }
    /^[[:space:]]*- / || /^#/ || /^[[:space:]]*$/ { flush(); buf = "" }
    { buf = buf "\n" $0 }
    END { flush() }' "$1" | sort -u
}
# _up_tools <SKILL.md> — the harness tools the skill names outside a fenced block, one per line: in a span, as "<Name> tool", or the word Workflow. Only names in the list below are read.
_up_tools() {
  awk '
    BEGIN { n = split("Workflow Agent Task Read Edit Write Skill WebFetch WebSearch AskUserQuestion NotebookEdit Grep Glob Monitor TaskStop", a, " "); for (i = 1; i <= n; i++) K[a[i]] = 1 }
    /^[[:space:]]*```/ { f = !f; next }
    f { next }
    { line = $0; l = line
      while (match(l, /`[A-Za-z]+`/)) { s = substr(l, RSTART + 1, RLENGTH - 2); l = substr(l, RSTART + RLENGTH); if (s in K) print s }
      l = line
      while (match(l, /[A-Z][A-Za-z]+ tool([^A-Za-z]|$)/)) { s = substr(l, RSTART, RLENGTH); l = substr(l, RSTART + RLENGTH); sub(/ tool.*/, "", s); if (s in K) print s }
      if (line ~ /(^|[^A-Za-z`])Workflow([^A-Za-z]|$)/) print "Workflow" }' "$1" | sort -u
}
# _up_tool_route <tool> — rule (the profile must hold a rule for it, or the skill carries an unattended spelling), ungated (the harness gates no call to it; observed, not proved),
# edit (a write tool, read by the hat arm and the Edit rules), or new (this table does not know it).
_up_tool_route() {
  case "$1" in
    Workflow) echo rule ;;
    Agent) echo ungated ;;   # observed: a launch of one is accepted under dontAsk with no rule naming it
    Read) echo ungated ;;    # the profile's own account: reading is never prompted
    Edit|Write) echo edit ;;
    *) echo new ;;
  esac
}
case_the_unattended_profile_allows_or_names_every_command_the_start_skill_gives() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" t="$REAL_REPO_ROOT" skill c k d s tools ctl entries ep en words
  skill="$t/.claude/skills/start/SKILL.md"
  [ -f "$f" ] || _fixture_die "case_the_unattended_profile_allows_or_names_every_command_the_start_skill_gives: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  [ -f "$skill" ] || { skp "the unattended profile covers the start skill's commands" ".claude/skills/start/SKILL.md is absent from this tree"; return; }
  ctl="$(mktemp -d)" || _fixture_die "case_the_unattended_profile_allows_or_names_every_command_the_start_skill_gives: mktemp -d failed"
  _scratch_register "$ctl"
  # THE MODEL, over planted profiles, before the real one: each rule of the matching rule, and each shape that must read as not allowed.
  printf '{\n  "permissions": {\n    "allow": [\n      "Edit",\n      "Edit(.kit/session-role)",\n      "Bash(ls:*)",\n      "Bash(git --version)",\n      "Bash(bash --version)",\n      "Bash(git push:*)"\n    ],\n    "deny": [\n      "Bash(ls -R:*)",\n      "Bash(git push *--force*)"\n    ]\n  }\n}\n' > "$ctl/p.json"
  s=""
  [ "$(_up_bash "$ctl/p.json" 'git --version')" = allowed ]                             || s="$s an exact rule did not allow its own command;"
  [ "$(_up_bash "$ctl/p.json" 'git --version --x')" = "unlisted: git --version --x" ]   || s="$s an exact rule allowed a longer command;"
  [ "$(_up_bash "$ctl/p.json" 'git -C x status')" = "unlisted: git -C x status" ]       || s="$s a rule for another command allowed git -C;"
  { [ "$(_up_bash "$ctl/p.json" 'ls -la')" = allowed ] && [ "$(_up_bash "$ctl/p.json" 'ls')" = allowed ]; } || s="$s a prefix rule did not allow the prefix and its arguments;"
  [ "$(_up_bash "$ctl/p.json" 'lsof')" = "unlisted: lsof" ]                             || s="$s a prefix rule crossed a word boundary;"
  [ "$(_up_bash "$ctl/p.json" 'ls -R x')" = "denied: ls -R x" ]                         || s="$s a deny did not win over an allow;"
  [ "$(_up_bash "$ctl/p.json" 'git --version; claude --version')" = "unlisted: claude --version" ] || s="$s a compound with one unlisted part ran;"
  [ "$(_up_bash "$ctl/p.json" 'git --version && ls x | bash --version')" = allowed ]           || s="$s a compound of allowed parts was not allowed;"
  [ "$(_up_bash "$ctl/p.json" 'ls x $(rm y)')" = "unlisted: rm y" ]                      || s="$s a command substitution hid an unlisted command;"
  [ "$(_up_bash "$ctl/p.json" 'ls x `rm y`')" = "unlisted: rm y" ]                       || s="$s a backtick substitution hid an unlisted command;"
  [ "$(_up_bash "$ctl/p.json" 'ls x $(ls y)')" = allowed ]                              || s="$s a command substitution of an allowed command was refused;"
  [ "$(_up_bash "$ctl/p.json" 'FOO=1 git --version')" = "unlisted: FOO=1 git --version" ] || s="$s a rule matched past a leading NAME=value;"
  [ "$(_up_bash "$ctl/p.json" 'git push --force origin x')" = "denied: git push --force origin x" ] || s="$s a glob deny did not cover a force push;"
  [ "$(_up_decide "$ctl/p.json" Edit .kit/session-role)" = allowed ]                    || s="$s a bare Edit rule did not allow an Edit;"
  [ "$(_up_decide "$ctl/p.json" Write .kit/session-role)" = allowed ]                   || s="$s an Edit(<path>) rule did not allow a Write of its own path;"
  [ "$(_up_decide "$ctl/p.json" Write notes.txt)" = unlisted ]                          || s="$s an Edit(<path>) rule allowed a Write of another path;"
  printf '{\n  "permissions": {\n    "allow": [\n      "Write(.kit/session-role)"\n    ],\n    "deny": [\n    ]\n  }\n}\n' > "$ctl/w.json"
  [ "$(_up_decide "$ctl/w.json" Write .kit/session-role)" = unlisted ]                  || s="$s a Write(<path>) rule matched a Write, which the harness never matches;"
  printf '{\n  "permissions": {\n    "allow": [\n      "Edit"\n    ],\n    "deny": [\n      "Edit(.kit/session-role)"\n    ]\n  }\n}\n' > "$ctl/d.json"
  [ "$(_up_decide "$ctl/d.json" Write .kit/session-role)" = denied ]                    || s="$s an Edit(<path>) deny did not cover a Write;"
  printf '{\n  "permissions": {\n    "allow": [\n      "Edit"\n    ],\n    "deny": [\n    ]\n  }\n}\n' > "$ctl/e.json"
  [ "$(_up_decide "$ctl/e.json" Write .kit/session-role)" = unlisted ]                  || s="$s a bare Edit rule allowed a Write;"
  printf 'a `git --version` and `cp x y` and `<a b>` and `Edit`\n```sh\n. ./a.sh && f x\n```\nand `printenv Z`\n' > "$ctl/s.md"
  [ "$(_up_start_cmds "$ctl/s.md" | tr '\n' '|')" = 'git --version|cp x y|. ./a.sh && f x|printenv Z|' ] || s="$s the derivation misread a planted skill;"
  printf 'a `core.hooksPath` and `KIT_UNATTENDED=1` and `settings.json` and `PRD` and `A_B`\n```sh\nX_Y\n```\n' > "$ctl/k.md"
  [ "$(_up_settings "$ctl/k.md" | tr '\n' '|')" = 'A_B|KIT_UNATTENDED|core.hooksPath|' ] || s="$s the settings derivation misread a planted skill;"
  printf -- '- one `x.y` and run foo\n  more\n\n- two foo\n' > "$ctl/b.md"
  _up_block_has "$ctl/b.md" 'x.y' 'foo' || s="$s a bullet holding both strings was not found;"
  ! _up_block_has "$ctl/b.md" 'x.y' 'two' || s="$s two bullets were read as one;"
  printf -- '- (attended only) run foo\n- run bar (attended only)\n- (unattended only) run baz\n' > "$ctl/a.md"
  [ "$(_up_attended_first "$ctl/a.md" foo)" = ok ] && [ "$(_up_attended_first "$ctl/a.md" bar)" = bad ] && [ "$(_up_attended_first "$ctl/a.md" baz)" = bad ] || s="$s the attended-only position check misread a planted skill;"
  printf '{\n  "permissions": {\n    "allow": [\n      "Workflow"\n    ],\n    "deny": [\n    ]\n  }\n}\n' > "$ctl/wf.json"
  [ "$(_up_decide "$ctl/wf.json" Workflow '')" = allowed ]                              || s="$s a bare Workflow rule did not allow a Workflow call;"
  [ "$(_up_decide "$ctl/wf.json" Agent '')" = unlisted ]                                || s="$s a Workflow rule allowed an Agent call;"
  [ "$(_up_decide "$ctl/p.json" Workflow '')" = unlisted ]                              || s="$s a profile with no Workflow rule allowed a Workflow call;"
  printf 'run a Workflow here\nthe Agent tool and `Edit` and `Bash` and Read tool and `NotAThing`\n```sh\nWorkflow Task\n```\nthe Reading tool\n' > "$ctl/t.md"
  [ "$(_up_tools "$ctl/t.md" | tr '\n' '|')" = 'Agent|Edit|Read|Workflow|' ] || s="$s the tool derivation misread a planted skill;"
  printf -- '- prefix every call with `FOO_BAR=<id>` and set `KIT_UNATTENDED=1`\n\n- say `X=1` here\n\n```sh\nA=1 prefix\n```\n' > "$ctl/x.md"
  [ "$(_up_prefix_spans "$ctl/x.md" | tr '\n' '|')" = 'FOO_BAR=<id>|KIT_UNATTENDED=1|' ] || s="$s the prefix derivation misread a planted skill;"
  mkdir -p "$ctl/sk/a" "$ctl/sk/b" "$ctl/sk/c" "$ctl/sk/d" "$ctl/sk/e"
  printf -- '---\nname: a\ndescription: Use when the user invokes /a, bare\n---\n' > "$ctl/sk/a/SKILL.md"
  printf -- '---\nname: b\ndescription: Use when a thing is true\n---\n' > "$ctl/sk/b/SKILL.md"
  printf -- '---\nname: c\ndescription: Use after /a and before work\n---\n' > "$ctl/sk/c/SKILL.md"
  printf -- '---\nname: d\ndescription: Use for /d-x or a/d\n---\n' > "$ctl/sk/d/SKILL.md"
  printf -- '---\nname: e\ndescription: Use with no prompt beyond /e\n---\nbody /b\n' > "$ctl/sk/e/SKILL.md"
  [ "$(_up_entry_skills "$ctl/sk" | sed "s|^$ctl/sk/||" | tr '\n' '|')" = 'a/SKILL.md|e/SKILL.md|' ] || s="$s the entry-point derivation misread planted skills;"
  [ -z "$s" ] || _fixture_die "the profile-matching model misread a planted profile:$s"
  rm -rf "$ctl"
  # THE SUBJECT.
  _up_start_cmds "$skill" | grep -x 'printenv KIT_UNATTENDED' >/dev/null || cf "(a) the start skill names no command to read KIT_UNATTENDED, so every session invents one"
  entries="$(_up_entry_skills "$t/.claude/skills")"
  printf '%s\n' "$entries" | grep -x "$skill" >/dev/null || cf "(a) the entry-point derivation does not find the start skill: it reads no skill at all"
  printf '%s\n' "$entries" | grep -x "$t/.claude/skills/orchestrate/SKILL.md" >/dev/null || cf "(a) the entry-point derivation does not find the orchestrate skill, whose description names /orchestrate"
  while IFS= read -r ep; do
    [ -n "$ep" ] || continue
    en="$(basename "$(dirname "$ep")")"
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      k="$(_up_class "$c")"
      case "$k" in
        allow) d="$(_up_bash "$f" "$c")"; [ "$d" = allowed ] || cf "(b) the $en skill gives \`$c\`, which the unattended profile does not allow ($d) — under dontAsk it is refused with no message" ;;
        route) s="$(printf '%s\n' "$c" | grep -oE '[a-z0-9-]+\.sh' | head -1)"
               _ask_posture_exempt "$f" | grep -x "$s" >/dev/null || cf "(b) the $en skill gives \`$c\` and _NOT_ALLOWED_UNATTENDED does not name $s with its route"
               [ "$(_up_attended_first "$ep" "$c")" = ok ] || cf "(c) the $en skill gives \`$c\` before it says, in the same bullet, that it is attended only: an unattended reader meets the command first" ;;
        human) d="$(_up_bash "$f" "$c")"; [ "$d" != allowed ] || cf "(b) the profile allows \`$c\`, which the $en skill gives to a human" ;;
        refused) d="$(_up_bash "$f" "$c")"; [ "$d" != allowed ] || cf "(b) the $en skill warns against \`$c\` as a spelling the profile refuses, and the profile allows it" ;;
        prose) : ;;
        *) cf "(a) the $en skill gives \`$c\`, which this case has not classified: add it to _up_class as allow (and allow it in the profile), route (and name its script in _NOT_ALLOWED_UNATTENDED), human, refused (a spelling the skill warns against), or prose (a name or a shape, no command)" ;;
      esac
    done <<EOF
$(_up_start_cmds "$ep")
EOF
    # a leading NAME=value is matched by no allow rule: a skill that tells the session to prefix its commands with one gets every command denied
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      cf "(i) the $en skill tells the session to prefix commands with \`$c\`: an allow rule does not match past a leading NAME=value, so every prefixed call is refused (carry it in the launch environment)"
    done <<EOF
$(_up_prefix_spans "$ep")
EOF
    # A verdict or an outcome of process/MANUAL.md's own tables is spelled like a variable and is no setting.
    words="$( { _verdict_tokens_manual "$REAL_REPO_ROOT/process/MANUAL.md"; _lg_outcomes_manual "$REAL_REPO_ROOT/process/MANUAL.md"; } )"
    [ -n "$words" ] || { cf "(instrument) process/MANUAL.md's verdict and outcome tables read as empty"; words=' '; }
    # a setting named in a span of one word has an allowed route, given in a bullet that names it (the start skill's own bullet), or is the operator's launch environment and the skill says so
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      k="$(_up_setting_route "$c")"
      if [ "$k" = new ]; then cf "(f) the $en skill names the setting \`$c\`, which this case has not given a route: add it to _up_setting_route with the allowed command that reads it, or launch when only the operator's launch environment sets it"; continue; fi
      if [ "$k" = config ]; then
        _up_block_has "$ep" "$c" 'config.sh' || cf "(f) the $en skill names \`$c\`, a name in scripts/config.sh, in no bullet or paragraph that says where it lives"
        continue
      fi
      if [ "$k" = launch ]; then
        _up_block_has "$ep" "$c" 'launch' || cf "(f) the $en skill names \`$c\`, which only the operator's launch environment sets, in no bullet or paragraph that says \"launch\": a session tries to set it itself"
        continue
      fi
      d="$(_up_bash "$f" "$k")"
      [ "$d" = allowed ] || cf "(f) the route for \`$c\` is \`$k\`, which the unattended profile does not allow ($d)"
      [ "$en" = start ] || continue   # the bullet that names the route is the start skill's: another skill cites it
      _up_block_has "$ep" "$c" "$k" || cf "(f) no bullet of the start skill names both the setting \`$c\` and \`$k\`, the allowed command that reads it, so a session invents its own read"
      case "$k" in *"$c"*) : ;; *) _up_block_has "$ep" "$c" 'do not probe' || cf "(f) the bullet that names the setting \`$c\` does not tell the reader not to probe it: \`$k\` is not a direct read, so a session reads it its own way" ;; esac
    done <<EOF
$(_up_settings "$ep" | grep -vxF -e "$words")
EOF
    # a tool the skill tells the session to call is gated like a command
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      k="$(_up_tool_route "$c")"
      case "$k" in
        rule) d="$(_up_decide "$f" "$c" '')"
              [ "$d" = allowed ] || _up_block_has "$ep" "$c" 'unattended spelling' || cf "(h) the $en skill tells the session to call the $c tool, which the unattended profile has no rule for ($d) and the skill gives no unattended spelling for: under dontAsk the call is refused" ;;
        ungated|edit) : ;;
        *) cf "(h) the $en skill names the $c tool, which this case has not classified: add it to _up_tool_route" ;;
      esac
    done <<EOF
$(_up_tools "$ep")
EOF
  done <<EOF
$entries
EOF
  # the orchestrate skill gives the read of the unattended flag as its own call, beside the board listing, and the profile
  # allows each as written. The extraction reads every code span in the skill, not one step: the row proves the skill
  # gives the spelling somewhere, never where.
  for k in 'printenv KIT_UNATTENDED' 'ls progress/*/'; do
    _up_start_cmds "$t/.claude/skills/orchestrate/SKILL.md" | grep -Fx -- "$k" >/dev/null || cf "(k) the orchestrate skill gives \`$k\` nowhere as a command: an unattended session invents its own spelling, and the harness refuses it with a message that says to stop"
    d="$(_up_bash "$f" "$k")"; [ "$d" = allowed ] || cf "(k) the unattended profile does not allow \`$k\`, which the orchestrate skill gives ($d)"
  done
  # (n) THE BOARD CONTRACT'S TREE READ: process/contracts/board-mover.md names `git ls-tree` as the pre-flight probe, and unattended sessions composed it from that
  # sentence (a measured unattended run: every such call denied). Every span of the contract that opens with `git ls-tree` is classified, and the spellings those sessions wrote are allowed.
  local bm_f="$t/process/contracts/board-mover.md" bm_n=0
  if [ -f "$bm_f" ]; then
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      bm_n=$(( bm_n + 1 ))
      k="$(_up_class "$c")"
      [ "$k" = allow ] || cf "(n) board-mover.md names \`$c\`, which _up_class reads as $k, not allow"
      d="$(_up_bash "$f" "$c")"; [ "$d" = allowed ] || cf "(n) board-mover.md names \`$c\` as the probe, and the unattended profile does not allow it ($d)"
    done <<EOF
$(_up_start_cmds "$bm_f" | grep '^git ls-tree')
EOF
    [ "$bm_n" -gt 0 ] || cf "(n) board-mover.md names no \`git ls-tree\` span to read: re-anchor this row"
    for k in 'git ls-tree -r --name-only origin/main progress/' 'git ls-tree -r --name-only origin/main -- progress' 'git ls-tree origin/main'; do
      d="$(_up_bash "$f" "$k")"; [ "$d" = allowed ] || cf "(n) the unattended profile does not allow \`$k\`, a spelling of the contract's tree read ($d)"
    done
  else
    cf "(n) process/contracts/board-mover.md is not in this tree, so the contract's tree read was not read"
  fi
  # THE STATUS QUICK REFERENCE is read at a session start as the way to see the board: every command in it is one the profile allows, in each place the kit writes it (the project's
  # progress.md, the template it is made from, and the heredoc kit-init.sh writes it with). A substitution in it is refused whole under dontAsk.
  local qr_n=0 qr_f qr_t
  qr_t="$(mktemp)" || _fixture_die "case_the_unattended_profile_allows_or_names_every_command_the_start_skill_gives: mktemp failed"
  _scratch_register "$qr_t"
  for qr_f in progress.md process/templates/progress.skeleton.md scripts/kit-init.sh; do
    [ -f "$t/$qr_f" ] || continue
    awk '/^## Status quick reference/ { f = 1; next } f && /^## / { exit } f' "$t/$qr_f" | sed 's/\\//g' > "$qr_t"
    [ -s "$qr_t" ] || { cf "(m) $qr_f has no '## Status quick reference' section to read: re-anchor this row"; continue; }
    qr_n=$(( qr_n + 1 ))
    while IFS= read -r k; do
      [ -n "$k" ] || continue
      d="$(_up_bash "$f" "$k")"
      [ "$d" = allowed ] || cf "(m) $qr_f's Status quick reference gives \`$k\`, which the unattended profile does not allow ($d): under dontAsk a session that follows it is refused"
    done <<EOF3
$(_up_start_cmds "$qr_t")
EOF3
  done
  rm -f "$qr_t"
  [ "$qr_n" -gt 0 ] || cf "(m) none of progress.md, process/templates/progress.skeleton.md or scripts/kit-init.sh is in this tree, so the quick reference was not read"
  # the orchestrate skill's dispatch step says, once, what a leg's brief names and that one refused call is not every command refused
  s="$(awk '/^### Step 3\./ { f = 1 } /^### Step 4\./ { f = 0 } f && /^Unattended, every leg/ { p = 1 } p && /^[[:space:]]*$/ { exit } p' "$t/.claude/skills/orchestrate/SKILL.md" | tr '\n' ' ' | tr -s ' ')"
  [ -n "$s" ] || cf "(j) the orchestrate skill's Step 3 has no paragraph that opens 'Unattended, every leg's brief': a leg's brief names no allowed spelling"
  for k in 'one command per call' 'cd <dir>;' 'git -C <dir>' 'not proof that every command is' 'Getting blocked'; do
    printf '%s\n' "$s" | grep -F "$k" >/dev/null || cf "(j) the orchestrate skill's leg-brief paragraph does not say '$k': a leg composes a compound the profile refuses whole, or reads one refusal as every command refused"
  done
  # (o) a leg in flight is recorded when it is dispatched, and an unattended session's last turn waits for every leg (a leg still running when the session ends is
  # killed, its refusals meet no Stop, and a landing it was making is cut mid-way): the resume-pointer line and the turn-ending hard rule say so.
  s="$(awk '/^### Step 3\./ { f = 1 } /^### Step 4\./ { f = 0 } f && /resume pointer/' "$t/.claude/skills/orchestrate/SKILL.md")"
  printf '%s\n' "$s" | grep -F 'naming each leg in flight' >/dev/null || cf "(o) the orchestrate skill's Step 3 resume-pointer line does not name each leg in flight: a session that ends leaves no record of what was running"
  s="$(awk '/^- Never end a turn on a stated intention/ { f = 1; print; next } f && /^- / { exit } f { print }' "$t/.claude/skills/orchestrate/SKILL.md" | tr '\n' ' ' | tr -s ' ')"
  [ -n "$s" ] || cf "(o) the orchestrate skill has no hard rule opening 'Never end a turn on a stated intention'"
  for k in 'the last one' 'wait for each' 'name one you stop in the run report'; do
    printf '%s\n' "$s" | grep -F "$k" >/dev/null || cf "(o) the orchestrate skill's turn-ending hard rule does not say '$k': an unattended session ends with its legs still running"
  done
  # an attended-only command is not in the unattended branch, and the module line says so
  s="$(awk '/^- \*\*Unattended \(/ { f = 1 } /^## What this skill deliberately/ { f = 0 } f' "$skill")"
  [ -n "$s" ] || cf "(c) the start skill has no unattended branch ending at '## What this skill deliberately does not do'"
  ! printf '%s\n' "$s" | grep -F 'module.sh' >/dev/null || cf "(c) the start skill's unattended branch gives module.sh, which the profile denies"
  awk '/\*\*Optional modules\*\*/ { f = 1 } f && /^$/ { exit } f' "$skill" | grep -iF 'attended only' >/dev/null || cf "(c) the start skill's module offer does not say it is attended only"
  # the skill says a joined call is denied whole, that each probe is its own call, and that a file is read with the read tool
  s="$(awk '/\*\*Who is watching:\*\*/ { f = 1; print; next } f && /^- / { exit } f { print }' "$skill")"
  for k in 'its own call' 'denied whole' 'read tool'; do
    printf '%s\n' "$s" | grep -F "$k" >/dev/null || cf "(g) the start skill's 'Who is watching' bullet does not say '$k': a successor joins the section's probes into one call that is denied whole"
  done
  # the hat: every tool the hat step names may write the hat file
  tools="$(awk '/^- \*\*Declare your hat/ { f = 1; print; next } f && /^- / { exit } f { print }' "$skill" | grep -oE '`(Edit|Write)`' | tr -d '`' | sort -u)"
  [ -n "$tools" ] || cf "(d) the start skill's hat step names no tool for writing .kit/session-role"
  for k in $tools; do
    d="$(_up_decide "$f" "$k" .kit/session-role)"
    [ "$d" = allowed ] || cf "(d) the hat step names the $k tool, which the unattended profile does not allow for .kit/session-role ($d)"
  done
  finish "every command each entry-point skill gives is allowed by the unattended profile, or is attended only and named in _NOT_ALLOWED_UNATTENDED, or is a human's act the profile does not allow; no entry-point skill tells the session to prefix its commands with a NAME=value; every tool such a skill calls is matched by a profile rule, carries an unattended spelling or is one the harness does not gate; every tool the start skill's hat step names may write the hat file (the population derived from the skills' own text, each matched by a modelled rule whose own cases run on planted profiles first; the harness's matcher is not proven)"
}

# =============================================================================
# CASE — EVERY COMMAND A SHIPPED SCRIPT PRINTS TO AN AGENT IS ALLOWED BY THE UNATTENDED PROFILE, OR IS THE OPERATOR'S ACT, OR CARRIES ITS REASON.
# A refusal's `Next:` and a landing's `Note:` print a command the agent is told to run, and under `dontAsk` a command the profile does not allow is denied with no message: the agent
# loops on it or forges a way round. The start skill's own commands are read by the case above; a script's printed text is neither a code span nor a fenced line, so this case reads it.
# THE POPULATION IS DECLARED. A route a script prints that the profile does not allow is declared on the line above the statement that prints it:
#     # kit-route: <the route, exactly as the statement prints it> => <why it stays>
# and the text before ` => ` must occur in that statement (a declaration the statement no longer prints is stale). The profile decides each declared route: allowed, or a script
# `_NOT_ALLOWED_UNATTENDED` names (the operator's act), or the line carries a reason after ` => ` (an exception, with its reason). A route the profile denies with no reason fails.
# THE REASON IS ONE OF THREE KINDS, each checked against the statement it declares: `the operator's act …` and `the profile names …` need the words "operator's act" in that statement (so the
# text the reader sees says it), `a label …` needs "read from:" (a provenance label, not a step); any other reason fails. A PUSH is never plain: a `git push` route, found or declared, must be
# declared with an operator's-act reason even where the profile allows it, because an allowed bare trunk push publishes unreviewed commits past the gate.
# THE LINT ARM reads what the declaration cannot promise: in the printed part of a logical line (one a `\` or a `"…"` left open at its end joins to the next; a string never closed fails, (h)) holding `Next:`, `Note:`, `then run`, `run:` or `Re-run`, it finds `git [-C <dir>] <verb>`
# (a verb of a fixed list) and a bare `rm mv cp mkdir rmdir touch ln chmod cd`, each with the `NAME=value` words before it (the allow list matches nothing behind one), and a found route that no declaration above the statement covers must be allowed or fails. It is a LOWER BOUND:
# prose that names a step without a command, and a command built by a function, are seen only when declared, so a clean lint is not the population.
# TWO READINGS WIDEN IT, for the push the profile never allows the unattended session to take (the force flags it denies, and a bare push that reaches the trunk past the gate): (1) an `echo` or
# `printf` line that prints `git [-C <dir>] push …` is read as a route whether or not it holds a marker word, and is covered only by the words "operator's act" on that same line or by a declaration;
# (2) a printed `--force-with-lease`, `--force-if-includes`, `--force` or `-f` in any Next:/Note:/echo text that names a push (the word, not a substring of "pushed"; prose or command) needs the same words in its statement. The words, not the flag, are what the
# reading checks: a statement that says the step is the operator's act carries its reason. Known limits: a flag that belongs to another command in a line that also names a push reads as the push's, an echo line that REPORTS a push ("git push --delete exited 0") reads as a route, and a `+<ref>` refspec the profile denies is not read; each is a false positive or a miss the declaration or a rewording answers. Not read: an `echo` route that is not a push (a `git -C <dir> rebase` printed in a block), which is still seen only when declared.
# THE MATCHING RULE IS THE PROFILE'S OWN TEXT, NOT A MEASUREMENT: `X:*` matches `X` and `X …` at a word boundary, an exact rule matches itself, a deny rule wins over an allow, a compound
# (`&&`, `||`, `;`, `|`) is allowed only when every part is, and a leading `NAME=value` matches nothing (the model the start-skill case proves on planted profiles, reused here). What the
# harness does with a printed route (a `git -C` spelling, a bare `cd`, a redirect) is not read by this case.
# TWO MORE READINGS. (3) Every `./scripts/<name>.sh` on a non-comment line in scope is a route, marker or not (but a record in `verify.sh`'s GATES table, data it runs): the name and its `-…`/`<…>` words, allowed by the profile, named in
# the parsed head of `_NOT_ALLOWED_UNATTENDED`, or covered by the operator's-act words on its line or a declaration. (4) A `set`, `fix`, `declare` or `restore` clause after a marker
# that says `in scripts/config.sh` (an edit the profile denies) needs the same words. Out of scope: a `git checkout -- scripts/config.sh` restore (a command, read above), the board
# report's FILL lines (no step). Stated limits, each a miss: a route printed by `printf %s`, by `$name` or through `$SCRIPT_DIR`, a path without `./`, a `./scripts/run-it.sh <positional>` read as the bare name (which the profile allows), one label covering two routes or a `;`-joined echo after it on a line, an uppercase `NOTE:`, a backticked config path, and an edit stated over a continuation line or with no marker on its line (kit_prep_hint's "set it there", labelled by hand).
# (5) A ` # ` in a string, behind a command, is a remark an interactive zsh does not read as one: it hands the words to the command, or opens a quote at an apostrophe. It fails in every
# shipped shell file, setup.sh, install-kit.sh and a module's own included. Not read: a remark a variable carries, one in a heredoc body, a script's header that --help prints, one on a line of its own,
# a `#` with no space after it (` #tight`), a string written $'…', and a remark behind a command scan() does not know (`npm install   # …`).
# SCOPE of the others: the scripts the profile's allow list names, `lib/`, `githooks/` and `hooks/`. A script the allow list does not name is one an unattended session cannot run, so what it prints
# reaches an operator.
# The model is proven first on planted scripts: an undeclared denied route, a declared one with and without its reason, an allowed one, a stale declaration, a deny rule over an allow, a
# compound, an operator script, and prose that must not read as a route.
# =============================================================================
_pr_awk() {
  cat <<'PR_AWK_EOF'
function strip(out) {
  while (match(out, /\$\(([^()]|\([^()]*\))*\)/)) out = substr(out, 1, RSTART - 1) substr(out, RSTART + RLENGTH)
  while (match(out, /\$\{[^}]*\}/)) out = substr(out, 1, RSTART - 1) substr(out, RSTART + RLENGTH)
  return out
}
# lex(s) — carry the quote state over one line: a stack (stk, sd) of D "…", S '…', A $'…', C $( … ) with its depth of ( ), B ${…}; the
# file's top is sd == 0. A backslash escapes outside '…', a # at a word's start ends the line, and a `<<WORD` queues a heredoc body,
# which is not lexed. Known misses: a backtick substitution and a `case` pattern's `)` inside $( … ). at[] is where each open string
# begins on this line.
# remark(s, i) — (5), the ` # ` at i stands in a string, behind a command: rem is the string's text up to it, and what follows.
function remark(s, i,    t) {
  t = substr(s, at[sd] + 1, i - at[sd] - 1)
  if (rem == "" && t ~ / $/ && t ~ /(^|[^A-Za-z0-9_.\/$-])(git|rm|mv|cp|mkdir|rmdir|chmod|touch|ln|cd|bash|sh|python3) [^ ]|\.\/[A-Za-z0-9_\/-]+\.sh/) { rem = t substr(s, i, 60); gsub(/\t/, " ", rem) }
}
function lex(s,    i, n, c, c2, t, j, w) {
  n = length(s); rem = ""
  for (i = 1; i <= sd; i++) at[i] = 0
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1); c2 = substr(s, i, 2); t = (sd > 0) ? stk[sd] : ""
    if (c2 == "# " && (t == "S" || t == "D")) remark(s, i)
    if (t == "S") { if (c == "\047") sd--; continue }
    if (c == "\\") { i++; continue }
    if (t == "A") { if (c == "\047") sd--; continue }
    if (t == "D" || t == "B") {
      if (t == "D" && c == "\"") sd--
      else if (t == "B" && c == "}") sd--
      else if (t == "B" && c == "\"") { stk[++sd] = "D"; at[sd] = i }
      else if (t == "B" && c == "\047" && stk[sd - 1] != "D") { stk[++sd] = "S"; at[sd] = i }
      else if (c2 == "$(") { stk[++sd] = "C"; dep[sd] = 0; i++ }
      else if (c2 == "${") { stk[++sd] = "B"; i++ }
      continue
    }
    if (c2 == "$(") { stk[++sd] = "C"; dep[sd] = 0; i++ }
    else if (c2 == "${") { stk[++sd] = "B"; i++ }
    else if (c2 == "$\047") { stk[++sd] = "A"; i++ }
    else if (c == "\"") { stk[++sd] = "D"; at[sd] = i }
    else if (c == "\047") { stk[++sd] = "S"; at[sd] = i }
    else if (c == "(" && t == "C") dep[sd]++
    else if (c == ")" && t == "C") { if (dep[sd] > 0) dep[sd]--; else sd-- }
    else if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[ \t;(|&]/)) break
    else if (c2 == "<<" && substr(s, i + 2, 1) != "<") {
      j = i + 2; w = substr(s, j); hd = (w ~ /^-/); sub(/^-?[ \t]*[\047"]?/, "", w)
      if (match(w, /^[A-Za-z_][A-Za-z0-9_]*/)) { hterm[++hn] = substr(w, 1, RLENGTH); hdash[hn] = hd }
      i++
    }
  }
}
function strs(L, needmark) {
  if (needmark) { if (!match(L, /Next:|Note:|then run|run:|Re-run/)) return ""; L = substr(L, RSTART) }
  return strip(L)
}
function cut(s,    best, p, k, d) {
  best = length(s) + 1
  d[1] = " && "; d[2] = " || "; d[3] = "|"; d[4] = ";"; d[5] = "`"; d[6] = ")"; d[7] = "\""; d[8] = ", "; d[9] = ". "; d[10] = "  "; d[11] = " — "; d[12] = " ("; d[13] = " and "; d[14] = " then "; d[15] = " or "
  for (k = 1; k <= 15; k++) { p = index(s, d[k]); if (p > 0 && p < best) best = p }
  s = substr(s, 1, best - 1)
  sub(/[ .,:]+$/, "", s)
  return s
}
function argy(rest,    w) {
  sub(/^[^ ]+ +/, "", rest); w = rest; sub(/ .*/, "", w)
  return (w ~ /^[-\/.\047"$<~]/ || w ~ /[\/.]/)
}
function scan(T, file, ln, pend, np,    rest, st, k, cov, pre, cand, clen, asg, pre2, a) {
  while (match(T, /(^|[^A-Za-z0-9_.\/$-])(git|rm|mv|cp|mkdir|rmdir|chmod|touch|ln|cd)( |$)/)) {
    st = RSTART; if (substr(T, st, 1) !~ /[a-z]/) st++
    rest = substr(T, st)
    pre = (st > 4) ? substr(T, st - 4, 4) : ""
    cand = ""
    if (rest ~ /^git( -[cC] [^ ]+)* (add|commit|checkout|restore|rm|mv|push|fetch|pull|rebase|reset|merge|log|show|diff|status|stash|worktree|remote|config|tag|clean|cherry-pick|switch|ls-files|rev-parse|check-ignore|update-ref|fsck|prune|symbolic-ref|rev-list|merge-base|ls-remote|update-index)( |$)/ \
        || rest ~ /^git( -[cC] [^ ]+)* branch -[A-Za-z]/) cand = cut(rest)
    else if (pre != "git " && (rest ~ /^(cd|chmod)( |$)/ || (rest ~ /^(rm|mv|cp|mkdir|rmdir|touch|ln) / && argy(rest)))) cand = cut(rest)
    if (cand != "" && pushonly && cand !~ /^git( -[cC] [^ ]+)* push( |$)/) { T = substr(T, st + length(cand)); continue }
    if (cand != "") {
      clen = length(cand); asg = ""; pre2 = substr(T, 1, st - 1)
      while (match(pre2, /(^| )[A-Za-z_][A-Za-z0-9_]*=[^ ]* $/)) { a = substr(pre2, RSTART); sub(/^ /, "", a); asg = a asg; pre2 = substr(pre2, 1, RSTART - 1) }
      cand = asg cand
      cov = pushonly ? opcov : 0
      for (k = 1; k <= np; k++) if (length(pstrip[k]) > 0 && (index(pstrip[k], cand) || index(cand, pstrip[k]))) cov = 1
      print "C\t" file ":" ln "\t" cand "\t" cov
      T = substr(T, st + clen)
    } else T = substr(T, st + 1)
  }
}
# (3), the script routes (the header). No marker is needed: in scope that spelling is only ever printed text, since a script runs another through its own directory.
function sscan(T, file, ln, np,    st, pc, cand, rest, w, cov, k) {
  while (match(T, /\.\/scripts\/[a-z0-9-]+\.sh/)) {
    st = RSTART; pc = (st > 1) ? substr(T, st - 1, 1) : ""
    cand = substr(T, st, RLENGTH); rest = substr(T, st + RLENGTH); T = rest
    if (pc ~ /[A-Za-z0-9_.\/-]/) continue
    while (match(rest, /^ +(-[-A-Za-z0-9=]*|<[^>]*>)/)) { w = substr(rest, RSTART, RLENGTH); sub(/^ +/, "", w); cand = cand " " w; rest = substr(rest, RSTART + RLENGTH) }
    cov = opcov
    for (k = 1; k <= np; k++) if (length(pstrip[k]) > 0 && (index(pstrip[k], cand) || index(cand, pstrip[k]))) cov = 1
    print "C\t" file ":" ln "\t" cand "\t" cov
  }
}
# (4), the config edits (the header). The clause runs to the next `. ` or `;`.
function cedit(P, file, ln,    lp, st, rest, e, p, seg) {
  lp = tolower(P)
  while (match(lp, /(^|[^a-z])(set|fix|declare|restore) /)) {
    st = RSTART; if (substr(lp, st, 1) !~ /[a-z]/) st++
    rest = substr(P, st); lp = substr(lp, RSTART + RLENGTH); P = substr(P, RSTART + RLENGTH)
    e = length(rest) + 1
    p = index(rest, ". "); if (p > 0 && p < e) e = p
    p = index(rest, ";"); if (p > 0 && p < e) e = p
    seg = substr(rest, 1, e - 1)
    if (index(seg, "in scripts/config.sh")) { print "G\t" file ":" ln "\t" substr(seg, 1, 160) "\t" opcov; return }
  }
}
# A STRING LEFT OPEN AT A LINE'S END goes on, as a `\` does: its next line is the same statement, so a marker on the first covers a route on the second.
# One never closed would hide the rest of its file, so it is reported (U), not dropped.
function unclosed() { if (buf != "") print "U\t" pf ":" start "\ta string opened here is never closed\t" }
FNR == 1 { unclosed(); np = 0; buf = ""; start = 0; ingates = 0; sd = 0; hn = 0; hc = 0 }
END { unclosed() }
{
  line = $0; pf = FILENAME
  if (buf == "") start = FNR
  if (hc > 0) { w = line; if (hdash[hc]) sub(/^\t+/, "", w); if (w == hterm[hc] && ++hc > hn) { hn = 0; hc = 0 } }
  else { lex(line); if (hn > 0) hc = 1; if (rem != "") print "R\t" FILENAME ":" FNR "\t" rem "\t" }
  if (line ~ /\\$/) { sub(/\\$/, " ", line); buf = buf line; next }
  if (hc == 0 && sd > 0 && stk[sd] == "D") { buf = buf line " "; next }
  L = buf line; buf = ""
  if (L ~ /^[ \t]*# kit-route: /) {
    t = L; sub(/^[ \t]*# kit-route: /, "", t)
    r = ""; p = index(t, " => "); if (p > 0) { r = substr(t, p + 4); t = substr(t, 1, p - 1) }
    np++; pend[np] = t; pstrip[np] = strip(t); pmark[np] = start; preason[np] = r
    next
  }
  if (L ~ /^[ \t]*#/ || L ~ /^[ \t]*$/) next
  # VERIFY.SH'S GATES TABLE IS DATA, NOT PRINTED TEXT: each record names the command the runner runs (day one writes the project's own,
  # `"gate|core|./scripts/<its gate>.sh"`), and nothing prints it to an agent. Its body alone is skipped, in that file alone.
  if (FILENAME ~ /(^|\/)verify\.sh$/) {
    if (L ~ /^GATES=\($/) { ingates = 1; np = 0; next }
    if (ingates) { if (L ~ /^\)/) ingates = 0; np = 0; next }
  }
  # THE ECHO BLOCKS AND THE FORCE FLAGS (the readings the Next:/Note: marker cannot give): an `echo`/`printf` line prints its text whether or not it holds a marker word, so a
  # `git push` route in one is read as a route, and is covered only by the operator's-act words on its own line, or a declaration. A printed push flag the
  # profile denies (--force, --force-with-lease, -f) is read in any printed text that names a push, in prose or in a command, and needs the same words.
  isecho = (L ~ /^[ \t]*(echo|printf)[ \t]/)
  opl = (index(L, "operator\047s act") > 0)
  opcov = opl ? 1 : 0
  # ONE MARKER PER ROUTE: a statement that declares N routes as the operator\047s act carries the words N times, so one label cannot stand for a second route in the same statement.
  nlab = 0; tmp = L; while ((p = index(tmp, "operator\047s act")) > 0) { nlab++; tmp = substr(tmp, p + 14) }
  P = ""
  if (match(L, /Next:|Note:|then run|run:|Re-run/)) P = strip(substr(L, RSTART)); else if (isecho) P = strip(L)
  if (P ~ /(^|[^A-Za-z])push([^A-Za-z]|$)/ && match(P, /(^|[ \047"=(])(--force-with-lease|--force-if-includes|--force|-f)([ \047",.;)]|$)/)) {
    fl = substr(P, RSTART, RLENGTH); gsub(/^[ \047"=(]+|[ \047",.;)]+$/, "", fl)
    print "F\t" FILENAME ":" start "\t" fl "\t" opcov "\t\t"
  }
  nopd = 0
  for (k = 1; k <= np; k++) if (index(preason[k], "the operator\047s act") == 1 || index(preason[k], "the profile names") == 1) nopd++
  opd = (nlab >= (nopd > 0 ? nopd : 1)) ? 1 : 0
  for (k = 1; k <= np; k++) {
    if (index(L, pend[k]) == 0) print "S\t" FILENAME ":" pmark[k] "\t" pend[k] "\t"
    else print "D\t" FILENAME ":" pmark[k] "\t" pend[k] "\t" opd "\t" (index(L, "read from:") > 0) "\t" preason[k]
  }
  pushonly = 0
  if (np > 0) scan(strs(L, 0), FILENAME, start, pend, np)
  else if (L ~ /Next:|Note:|then run|run:|Re-run/) scan(strs(L, 1), FILENAME, start, pend, np)
  else if (isecho) { pushonly = 1; scan(strs(L, 0), FILENAME, start, pend, np); pushonly = 0 }
  sscan(strip(L), FILENAME, start, np)
  if (match(L, /Next:|Note:|then run|run:|Re-run/)) cedit(strip(substr(L, RSTART)), FILENAME, start)
  np = 0
}
PR_AWK_EOF
}
# _pr_files <scripts dir> <profile> — the files in scope, one per line.
_pr_files() {
  local d="$1" p="$2" f n
  for f in "$d"/*.sh; do
    [ -f "$f" ] || continue
    n="${f##*/}"
    _up_list "$p" allow | grep -xF "Bash(./scripts/$n:*)" >/dev/null || continue
    printf '%s\n' "$f"
  done
  for f in "$d"/lib/*.sh "$d"/githooks/* "$d"/hooks/*.sh; do [ -f "$f" ] && printf '%s\n' "$f"; done
  return 0
}
# _pr_shipped <root> — the shell files a release ships there: the manifest's and the unpacked packs' (never a script the project added).
_pr_shipped() {
  local f
  _shipped_paths "$1" | grep -E '^(setup|install-kit)\.sh$|^scripts/([^/]*|lib/.*|hooks/.*)\.sh$|^scripts/githooks/|^modules/.*\.sh$' | grep -v '^modules/.*/test/' | sort -u \
    | while IFS= read -r f; do [ ! -f "$1/$f" ] || printf '%s\n' "$f"; done
}
# _pr_verdict <profile> <route> — allowed, operator (a script _NOT_ALLOWED_UNATTENDED names) or denied.
_pr_verdict() {
  local s
  [ "$(_up_bash "$1" "$2")" = allowed ] && { echo allowed; return; }
  s="$(printf '%s' "$2" | sed -n 's#^\./scripts/\([a-z0-9-]*\.sh\).*#\1#p')"
  if [ -n "$s" ] && _ask_posture_exempt "$1" | grep -xF "$s" >/dev/null; then echo operator; return; fi
  echo denied
}
# _pr_problems <profile> <awk program> <root> <file>… — one line per problem, `<kind>\t<file:line>\t<route>`: undeclared, no-reason or stale. Paths are printed relative to <root>.
_pr_problems() {
  local prof="$1" awkf="$2" root="$3" k w t op lb r v push
  shift 3
  ( cd "$root" && LC_ALL=C awk -f "$awkf" "$@" ) | sort -u | while IFS="$(printf '\t')" read -r k w t op lb r; do
    push=""; printf '%s\n' "$t" | grep -E 'git( -[cC] [^ ]+)* push( |$)' >/dev/null && push=1
    case "$k" in
      S) printf 'stale\t%s\t%s\n' "$w" "$t" ;;
      U) printf 'unclosed\t%s\t%s\n' "$w" "$t" ;;
      R) printf 'remark\t%s\t%s\n' "$w" "$t" ;;
      F) [ "$op" = 1 ] || printf 'flag\t%s\t%s\n' "$w" "$t" ;;
      D) v="$(_pr_verdict "$prof" "$t")"
         if [ -z "$r" ]; then
           [ "$v" != denied ] && [ -z "$push" ] || printf 'no-reason\t%s\t%s\n' "$w" "$t"
         else
           # the reason is one of three kinds, and the statement must bear it out
           case "$r" in
             "the operator's act"*|"the profile names"*) [ "$op" = 1 ] || printf 'bad-reason\t%s\t%s\n' "$w" "$t" ;;
             "a label"*) [ "$lb" = 1 ] || printf 'bad-reason\t%s\t%s\n' "$w" "$t" ;;
             *) printf 'bad-reason\t%s\t%s\n' "$w" "$t" ;;
           esac
           # a push is only ever printed as the operator's act: an allowed bare push reaches the trunk past the gate
           case "$r" in "the operator's act"*|"the profile names"*) : ;; *) [ -z "$push" ] || printf 'push-label\t%s\t%s\n' "$w" "$t" ;; esac
         fi ;;
      G) [ "$op" = 1 ] || printf 'config-edit\t%s\t%s\n' "$w" "$t" ;;
      C) [ "$op" = 1 ] && continue
         v="$(_pr_verdict "$prof" "$t")"; [ "$v" != denied ] && [ -z "$push" ] || printf 'undeclared\t%s\t%s\n' "$w" "$t" ;;
    esac
  done
}
# _pr_has <kind> <route> — the problem list in $out holds that kind for a line naming that route.
_pr_has() { printf '%s\n' "$out" | grep -F "$(printf '%s\t' "$1")" | grep -F "$2" >/dev/null; }
case_every_command_a_script_prints_to_an_agent_is_allowed_by_the_unattended_profile_or_is_the_operators_act_or_carries_its_reason() {
  cf_reset
  local prof="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" ctl awkf out k w t n sc="$REAL_REPO_ROOT/scripts" files rest shipped
  [ -f "$prof" ] || _fixture_die "${FUNCNAME[0]}: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  [ -d "$sc" ] || { skp "every printed command is allowed, the operator's act or carries its reason" "scripts/ is absent from this tree"; return; }
  ctl="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp -d failed"
  _scratch_register "$ctl"
  awkf="$ctl/scan.awk"; _pr_awk > "$awkf"
  # THE MODEL, on planted scripts: each shape, and each shape that must not read as a route.
  mkdir -p "$ctl/scripts"
  cat > "$ctl/scripts/p.sh" <<'PR_PLANT_EOF'
kit_refuse 1 a "Error: e" "Next: delete it (rm -- 'plant-undeclared') and re-run."
# kit-route: rm -- 'plant-noreason'
kit_refuse 1 a "Error: e" "Next: delete it (rm -- 'plant-noreason') and re-run."
# kit-route: rm -- 'plant-reasoned' => the operator's act, named so in this Next:
kit_refuse 1 a "Error: e" "Next: delete it (the operator's act: file it through ./scripts/ask.sh; rm -- 'plant-reasoned') and re-run."
# kit-route: rm -- 'plant-badkind' => a person's step after the ask
kit_refuse 1 a "Error: e" "Next: delete it (the operator's act: file it through ./scripts/ask.sh; rm -- 'plant-badkind') and re-run."
# kit-route: rm -- 'plant-nophrase' => the operator's act, named so in this Next:
kit_refuse 1 a "Error: e" "Next: delete it (rm -- 'plant-nophrase') and re-run."
# kit-route: git push plant-origin plant-pushed => the operator's act, named so in this Next:
echo "Next: the operator's act: file it through ./scripts/ask.sh, then git push plant-origin plant-pushed"
# kit-route: git push plant-origin plant-pushnolabel => a label, not a step
echo "Next: git push plant-origin plant-pushnolabel (read from: here)"
# kit-route: git push plant-origin plant-pushnoreason
echo "Next: git push plant-origin plant-pushnoreason"
echo "Note: push them: git push plant-origin plant-pushundeclared"
echo "Next: MSG_OK=1 git commit -C plant-assign"
# kit-route: git fetch plant-allowed
echo "Note: git fetch plant-allowed"
# kit-route: git push plant-origin --delete plant-denywins
echo "Note: git push plant-origin --delete plant-denywins"
# kit-route: git status plant-stale
echo "Next: something else"
# kit-route: ./scripts/kit-upgrade.sh plant-operator
echo "Next: run ./scripts/kit-upgrade.sh plant-operator"
# kit-route: ./scripts/release.sh plant-unnamed
echo "Next: run ./scripts/release.sh plant-unnamed"
echo "Next: (git fetch plant-compound && git rm plant-compound-denied) then re-run"
echo "Next: touch the card and git mv on a branch; the git branch name; a git said so; cd into the project"
echo "Next: chmod u+r 'plant-chmod'"
echo "         ./scripts/kit-init.sh --plant-script-bare <P>"
echo "       the operator's act: file it through ./scripts/ask.sh and carry on:
         ./scripts/kit-init.sh --plant-script-said <P>"
echo "Next: run ./scripts/module.sh --plant-script-exempt"
echo "Note: ./scripts/run-it.sh cannot run it here (plant-runit-prose)"
echo "Note: ./scripts/run-it.sh --plant-runit-flag"
plant_ml="Next: first, then
        ./scripts/kit-init.sh --plant-script-multiline"
echo "see ../scripts/kit-init.sh --plant-script-dotdot"
kit_refuse 1 a "Error: e" "Next: set PLANT_KEY in scripts/config.sh to plant-cfg-bare, then re-run."
kit_refuse 1 a "Error: e" "Next: set PLANT_KEY in scripts/config.sh to plant-cfg-said (the operator's act: file it through ./scripts/ask.sh and carry on), then re-run."
kit_refuse 1 a "Error: e" "Next: restore it (git checkout -- scripts/config.sh) plant-cfg-checkout. Then re-run."
echo "Next: a Next: with no command, and mkdir the folder, and rm it"
x="$(git -C d rm --cached plant-outside-a-printed-line)"
echo "Next: ./scripts/ask.sh --role Dev q --default d and git status and git worktree prune"
echo "Next: resolve, push plant-lease-bare with --force-with-lease, and re-run"
echo "Next: resolve, then (the operator's act: file it through ./scripts/ask.sh and carry on) push plant-lease-said with --force-with-lease"
echo "Note: push plant-long-bare with --force"
echo "Note: push plant-short-bare with -f"
echo "Note: the force flag on git worktree remove --force plant-wt, and ls -f"
echo "Note: the unpushed commits and a pushed branch, rm --force plant-unpushed"
echo "Note: push plant-includes-bare with --force-if-includes"
echo "       then, by hand:"
echo "         git -C plant-d push plant-origin plant-echo-bare"
echo "       the operator's act: file it through ./scripts/ask.sh and carry on:
         git -C plant-d push plant-origin plant-echo-own"
echo "         git -C plant-d fetch plant-origin plant-echo-fetch-not-read"
printf '%s\n' "         git -C plant-d reset --hard plant-echo-reset-not-read"
echo "         git -c plant.k=v push plant-origin plant-c-bare"
echo "       the operator's act: file it through ./scripts/ask.sh and carry on:
         git -C plant-d -c plant.k=v push plant-origin plant-c-own"
# kit-route: git push plant-origin plant-one-a => the operator's act, named so in this Next:
# kit-route: git push plant-origin plant-one-b => the operator's act, named so in this Next:
kit_refuse 1 a "Error: e" "Next: the operator's act: file it through ./scripts/ask.sh, then git push plant-origin plant-one-a" "       and git push plant-origin plant-one-b"
# kit-route: git push plant-origin plant-two-a => the operator's act, named so in this Next:
# kit-route: git push plant-origin plant-two-b => the operator's act, named so in this Next:
kit_refuse 1 a "Error: e" "Next: the operator's act: file it through ./scripts/ask.sh, then git push plant-origin plant-two-a" "       the operator's act again, then git push plant-origin plant-two-b"
kit_refuse 1 a "Error: e" "Next: index it again, then run
         git -C 'plant-gc' update-index --refresh plant-continuation"
plant_nm="no marker opens this string, so
         git -C 'plant-gc' update-index plant-continuation-unmarked is not read"
x='a "quote in single quotes'
# kit-route: git rm plant-lexed-sq => a label, not a step
echo "Next: git rm plant-lexed-sq (read from: here)"
y=1   # a "quote in a comment
# kit-route: git rm plant-lexed-comment => a label, not a step
echo "Next: git rm plant-lexed-comment (read from: here)"
echo "an escaped \" quote"
# kit-route: git rm plant-lexed-escape => a label, not a step
echo "Next: git rm plant-lexed-escape (read from: here)"
plant_cs="$(awk '{ f = ""
  print f }' plant-file)"
# kit-route: git rm plant-lexed-cmdsub => a label, not a step
echo "Next: git rm plant-lexed-cmdsub (read from: here)"
plant_ms="$(
  echo "a line inside"
)"
# kit-route: git rm plant-lexed-multicmdsub => a label, not a step
echo "Next: git rm plant-lexed-multicmdsub (read from: here)"
cat <<PLANT_HD
a heredoc body's apostrophe and a " quote
PLANT_HD
# kit-route: git rm plant-lexed-heredoc => a label, not a step
echo "Next: git rm plant-lexed-heredoc (read from: here)"
echo "         git log plant-rem-double   # a remark"
printf '         git -C %s log plant-rem-single  # %s\n' "$d" "$c"
plant_rm="first, then
        git log plant-rem-line     # a remark"
echo "         ${z:+"        git log plant-rem-nested   # a remark"}"
echo "a remark" ; git log plant-rem-code   # a comment of the script's own
echo "a count: # plant-rem-prose"
awk '{ print }   # plant-rem-awk' plant-file
GATES=(
  "g|core|./scripts/plant-gates-elsewhere.sh --x"
)
PR_PLANT_EOF
  cat > "$ctl/scripts/verify.sh" <<'PR_PLANT_EOF'
GATES=(
  # a comment in the table
  "gate|core|./scripts/plant-gate-record.sh"
  "tests|select|./scripts/plant-gate-select.sh --fast"
)
echo "Next: run ./scripts/plant-after-gates.sh --y"
PR_PLANT_EOF
  printf '%s\n' 'echo "Next: a string never closed' 'git rm plant-unclosed-hidden' > "$ctl/scripts/u.sh"
  _pr_problems "$prof" "$awkf" "$ctl" scripts/p.sh scripts/verify.sh scripts/u.sh > "$ctl/out" 2>&1
  out="$(cat "$ctl/out")"
  _pr_has undeclared "rm -- 'plant-undeclared'"      || cf "(model) an undeclared rm in a Next: was not found"
  _pr_has no-reason  "rm -- 'plant-noreason'"        || cf "(model) a declared route the profile denies, with no reason, was not refused"
  _pr_has bad-reason "rm -- 'plant-badkind'"         || cf "(model) a reason outside the closed set of kinds was accepted"
  _pr_has bad-reason "rm -- 'plant-nophrase'"        || cf "(model) a reason claiming the operator's act was accepted where the statement does not say so"
  ! printf '%s\n' "$out" | grep -F 'plant-pushed' >/dev/null || cf "(model) a push declared as the operator's act, in a statement that says so, was refused"
  _pr_has push-label "git push plant-origin plant-pushnolabel" || cf "(model) an allowed push declared with a reason that is not the operator's act was accepted"
  _pr_has no-reason  "git push plant-origin plant-pushnoreason" || cf "(model) an allowed push declared with no reason was accepted"
  _pr_has undeclared "git push plant-origin plant-pushundeclared" || cf "(model) a bare push the profile allows passed undeclared"
  _pr_has undeclared "MSG_OK=1 git commit -C plant-assign" || cf "(model) a route behind a leading NAME=value was cut to the bare command and passed"
  printf '%s\n' "$out" | grep -F 'flag' | grep -F -- '--force-with-lease' >/dev/null || cf "(model) a printed --force-with-lease with no operator's-act words was not found"
  [ "$(printf '%s\n' "$out" | grep -c "$(printf 'flag\t')")" -eq 4 ] || cf "(model) the flag reading found $(printf '%s\n' "$out" | grep -c "$(printf 'flag\t')") problem(s), not the four planted (--force-with-lease, --force, -f, --force-if-includes in an unlabelled statement; one labelled, one worktree remove --force, one 'unpushed'/'pushed' substring)"
  _pr_has undeclared "git -C plant-d push plant-origin plant-echo-bare" || cf "(model) a push in an echo line with no marker word and no operator's-act words was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-echo-own' >/dev/null || cf "(model) a push in an echo line that says it is the operator's act was refused"
  printf '%s\n' "$out" | grep -E 'plant-echo-(fetch|reset)-not-read' >/dev/null && cf "(model) a command other than a push in an echo line was read as a route"
  _pr_has undeclared "git -c plant.k=v push plant-origin plant-c-bare" || cf "(model) a push spelled git -c k=v push, in an echo line with no operator's-act words, was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-c-own' >/dev/null || cf "(model) a push spelled git -C d -c k=v push, in an echo line that says it is the operator's act, was refused"
  _pr_has bad-reason "git push plant-origin plant-one-a" || cf "(model) one operator's-act label was taken for the first of two routes declared in one statement"
  _pr_has bad-reason "git push plant-origin plant-one-b" || cf "(model) one operator's-act label was taken for the second of two routes declared in one statement"
  ! printf '%s\n' "$out" | grep -F 'plant-two-' >/dev/null || cf "(model) two routes declared in one statement, each with its own operator's-act words, were refused"
  ! _pr_has no-reason "rm -- 'plant-reasoned'"       || cf "(model) a declared route with a reason was refused"
  ! _pr_has undeclared "rm -- 'plant-reasoned'"      || cf "(model) a declared route was read as undeclared"
  ! printf '%s\n' "$out" | grep -F 'plant-allowed' >/dev/null || cf "(model) an allowed declared route was refused"
  _pr_has no-reason  "git push plant-origin --delete plant-denywins" || cf "(model) a deny rule did not win over the allow for git push"
  _pr_has stale      "git status plant-stale"        || cf "(model) a declaration the statement does not print was not found stale"
  ! printf '%s\n' "$out" | grep -F 'plant-operator' >/dev/null || cf "(model) a route to a script _NOT_ALLOWED_UNATTENDED names was refused"
  _pr_has no-reason  "./scripts/release.sh plant-unnamed" || cf "(model) a declared route to a script the profile neither allows nor names was not refused"
  _pr_has undeclared "git rm plant-compound-denied"  || cf "(model) the denied half of a compound was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-compound ' >/dev/null || cf "(model) the allowed half of a compound was refused"
  for w in double single line nested; do _pr_has remark "plant-rem-$w" || cf "(model) a remark behind a printed command was not found: plant-rem-$w"; done
  ! printf '%s\n' "$out" | grep "$(printf '^remark\t')" | grep -E 'plant-rem-(code|prose|awk)' >/dev/null || cf "(model) a script's own comment, a # in prose or one in an awk program was read as a remark behind a printed command"
  _pr_has undeclared "chmod u+r 'plant-chmod'"       || cf "(model) an undeclared chmod was not found"
  _pr_has undeclared "./scripts/kit-init.sh --plant-script-bare <P>" || cf "(model) a printed route to a script the profile neither allows nor names, with no marker word and no label, was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-script-said' >/dev/null || cf "(model) a printed script route that says it is the operator's act was refused"
  ! printf '%s\n' "$out" | grep -F 'plant-script-exempt' >/dev/null || cf "(model) a printed route to a script _NOT_ALLOWED_UNATTENDED names was refused"
  ! printf '%s\n' "$out" | grep -F './scripts/run-it.sh cannot' >/dev/null || cf "(model) the prose after ./scripts/run-it.sh was read as its arguments"
  printf '%s\n' "$out" | grep -F 'run-it' | grep -v 'plant-runit-flag' >/dev/null && cf "(model) the bare ./scripts/run-it.sh, allowed in that spelling, was refused"
  _pr_has undeclared "./scripts/run-it.sh --plant-runit-flag" || cf "(model) ./scripts/run-it.sh with a flag, which its exact rule does not allow, was not found"
  _pr_has undeclared "./scripts/kit-init.sh --plant-script-multiline" || cf "(model) a script route on a line of a multi-line string, with no marker on that line, was not found"
  _pr_has undeclared "git -C 'plant-gc' update-index --refresh plant-continuation" || cf "(model) a git route on the next line of a string a Next: opens, with no marker on its own line, was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-continuation-unmarked' >/dev/null || cf "(model) a git route in a multi-line string no marker opens was read as a route"
  ! printf '%s\n' "$out" | grep -F 'plant-lexed-' >/dev/null || cf "(model) a \" inside '…', a # comment, after a backslash, inside a \$( … ) or in a heredoc body was taken to open a string, so the declaration below it was read as part of a statement: $(printf '%s\n' "$out" | grep -F 'plant-lexed-' | head -2 | tr '\n' '|')"
  _pr_has unclosed "scripts/u.sh:1" || cf "(model) a string never closed before the end of its file was not reported"
  ! printf '%s\n' "$out" | grep -F 'plant-script-dotdot' >/dev/null || cf "(model) ../scripts/<name>.sh was read as a route"
  _pr_has config-edit "plant-cfg-bare" || cf "(model) a Next: that sets a value in scripts/config.sh with no operator's-act words was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-cfg-said' >/dev/null || cf "(model) a Next: that sets a value in scripts/config.sh and says it is the operator's act was refused"
  ! _pr_has config-edit "plant-cfg-checkout" || cf "(model) a restore by git checkout of scripts/config.sh was read as an edit"
  printf '%s\n' "$out" | grep -F 'touch the card' >/dev/null && cf "(model) the English verb touch was read as a route"
  printf '%s\n' "$out" | grep -F 'git branch name' >/dev/null && cf "(model) 'git branch name' was read as a route"
  printf '%s\n' "$out" | grep -F 'git said' >/dev/null && cf "(model) 'git said' was read as a route"
  printf '%s\n' "$out" | grep -F 'mkdir the folder' >/dev/null && cf "(model) mkdir with no argument was read as a route"
  printf '%s\n' "$out" | grep -F 'plant-outside-a-printed-line' >/dev/null && cf "(model) code outside a printed line was read"
  _pr_has undeclared "cd into the project"           || cf "(model) a bare cd in a Next: was not found"
  ! printf '%s\n' "$out" | grep -F 'plant-gate-' >/dev/null || cf "(model) a record of verify.sh's GATES table, data the runner runs, was read as a printed route"
  _pr_has undeclared "./scripts/plant-after-gates.sh --y" || cf "(model) a route printed in verify.sh after its GATES table was not found"
  _pr_has undeclared "./scripts/plant-gates-elsewhere.sh --x" || cf "(model) a GATES-shaped array in a file other than verify.sh was skipped"
  printf '%s\n' "$out" | grep -F 'ask.sh' >/dev/null && cf "(model) an allowed script route was refused"
  n="$(printf '%s\n' "$out" | grep -c .)"
  # (the planted file holds one line of each: the exact problems are the ones asserted above; a fresh one would change this count)
  [ "$n" -ge 6 ] || cf "(model) the planted file produced $n problem line(s), fewer than the six it plants"
  # A project's own script is not ours to judge: of a kit's and a project's, each printing a remark, the reading takes the kit's.
  mkdir -p "$ctl/own/scripts/lib" "$ctl/own/process"
  printf '%s\n' 'echo "         git log plant-own   # a remark"' | tee "$ctl/own/scripts/kit.sh" "$ctl/own/scripts/lib/kit.sh" "$ctl/own/scripts/lib/mine.sh" > /dev/null
  printf '%s\n' 'ssh host "cd /srv/app && git pull  # refresh"' > "$ctl/own/scripts/deploy.sh"
  printf 'aa  scripts/kit.sh  KIT  -\nbb  scripts/lib/kit.sh  KIT  -\n' > "$ctl/own/process/KIT-MANIFEST"
  w="$(_pr_shipped "$ctl/own" | tr '\n' ' ')"
  [ "$w" = "scripts/kit.sh scripts/lib/kit.sh " ] || cf "(own) the files read are [$w], want the two the manifest lists and neither of the project's own"
  # THE SUBJECT: every shipped script in scope.
  shipped="$(_pr_shipped "$REAL_REPO_ROOT")"
  files="$(_pr_files "$sc" "$prof" | sed "s#^$REAL_REPO_ROOT/##" | grep -xF -e "$shipped" || true)"
  [ -n "$files" ] || cf "(a) no script is in scope: the profile's allow list names none the tree ships"
  # shellcheck disable=SC2086
  out="$(cd "$REAL_REPO_ROOT" && _pr_problems "$prof" "$awkf" "$REAL_REPO_ROOT" $files)"
  # (i) reads every shipped shell file, the profile's or not: a command an operator's script prints is the one a person pastes.
  rest="$(printf '%s\n' "$shipped" | grep -vxF -e "$files" || true)"
  # shellcheck disable=SC2086
  [ -z "$rest" ] || out="$out
$(cd "$REAL_REPO_ROOT" && LC_ALL=C awk -f "$awkf" $rest | awk -F'\t' '$1 == "R" { print "remark\t" $2 "\t" $3 } $1 == "U" { print "unclosed\t" $2 "\t" $3 }')"
  while IFS="$(printf '\t')" read -r k w t; do
    [ -n "$k" ] || continue
    case "$k" in
      undeclared) cf "(a) $w prints \`$t\`, which the profile does not allow (or is a push, which is only ever the operator's act), and no kit-route line covers it" ;;
      bad-reason) cf "(d) $w declares \`$t\` with a reason that is not one of the three kinds, or whose statement does not bear it out (the operator's act needs those words in the statement; a label needs 'read from:')" ;;
      push-label) cf "(e) $w declares the push \`$t\` with a reason that is not the operator's act: an allowed push goes past the gate" ;;
      no-reason)  cf "(b) $w declares \`$t\`, which the profile does not allow, with no reason after ' => '" ;;
      flag)       cf "(f) $w prints a push with \`$t\`, a flag the unattended profile denies, in text that does not say it is the operator's act (the profile names the force push as the operator's: say \"the operator's act: file it through ./scripts/ask.sh and carry on\" in that statement)" ;;
      remark)
        cf "(i) $w prints a command with a remark behind it, which an interactive zsh reads as arguments, or as an open quote: \`$t\`. Put the remark on a line of its own above the command" ;;
      stale)      cf "(c) $w declares \`$t\`, which the statement below it does not print" ;;
      unclosed)   cf "(h) $w opens a \"…\" string the census never sees closed, so it read nothing after it in that file (an escape or a quote it does not model)" ;;
      config-edit) cf "(g) $w tells the agent to \`$t\`, an edit of scripts/config.sh the unattended profile denies, in a statement that does not say it is the operator's act" ;;
    esac
  done <<PR_SUBJECT_EOF
$out
PR_SUBJECT_EOF
  [ -z "$_cf" ] || cf "(how) print an allowed spelling of the route, or say the act is the operator's and file it through ./scripts/ask.sh, or declare the route above its statement with its reason"
  rm -rf "$ctl"
  finish "every command a shipped script prints in a Next:/Note: is allowed by the unattended profile's own rules, is a script it names as the operator's, or is declared with its reason (the model proven on planted scripts first; a lower bound, and the harness's own matching is not read)"
}

# =============================================================================
# CASE — THE UNATTENDED PROFILE TELLS THE PROJECT TO ADD ITS OWN TOOLCHAIN ALLOW RULES.
# The kit cannot know a project's test runner, build or formatter, so the shipped profile does not allow a direct call to them and one is denied by the harness, with nothing that names the rule to add. The one place an adopter
# reads before an unattended launch is the profile's own `_README` key, so that key must say (a) the project adds exact allow rules for its own toolchain, (b) to its own copy of the
# profile, and (c) that without them a direct call is denied by the harness with nothing that names the rule to add. The model is proven on planted keys first (a key with one clause missing must read as missing).
# =============================================================================
_toolchain_sentence_missing() {  # <profile file>: print each clause its _README key lacks
  local line k out=""
  line="$(grep -F '"_README"' "$1" | head -1)"
  for k in 'own toolchain' 'your copy' 'nothing that names the rule to add'; do
    printf '%s\n' "$line" | grep -F "$k" >/dev/null || out="$out [$k]"
  done
  printf '%s\n' "$out"
}
case_the_unattended_profile_tells_the_project_to_add_its_own_toolchain_allow_rules() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" ctl m
  [ -f "$f" ] || _fixture_die "case_the_unattended_profile_tells_the_project_to_add_its_own_toolchain_allow_rules: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  ctl="$(mktemp -d)" || _fixture_die "case_the_unattended_profile_tells_the_project_to_add_its_own_toolchain_allow_rules: mktemp -d failed"
  _scratch_register "$ctl"
  printf '{\n  "_README": "add allow rules for your own toolchain to your copy; a call is denied with nothing that names the rule to add.",\n  "_OTHER": "x"\n}\n' > "$ctl/ok.json"
  printf '{\n  "_README": "add allow rules for your own toolchain to your copy; a call is denied with nothing that names the rule to add.",\n  "_OTHER": "x"\n}\n' | sed 's/own toolchain/own tools/' > "$ctl/a.json"
  printf '{\n  "_README": "x",\n  "_OTHER": "own toolchain your copy nothing that names the rule to add"\n}\n' > "$ctl/other.json"
  m="$(_toolchain_sentence_missing "$ctl/ok.json")"
  [ "$m" = "" ] || { rm -rf "$ctl"; _fixture_die "the toolchain-sentence reader misread a planted key that carries every clause:$m"; }
  [ "$(_toolchain_sentence_missing "$ctl/a.json")" = " [own toolchain]" ] || { rm -rf "$ctl"; _fixture_die "the toolchain-sentence reader did not report a planted key missing one clause"; }
  [ -n "$(_toolchain_sentence_missing "$ctl/other.json")" ] || { rm -rf "$ctl"; _fixture_die "the toolchain-sentence reader read a clause held by another key"; }
  rm -rf "$ctl"
  m="$(_toolchain_sentence_missing "$f")"
  [ -z "$m" ] || cf "the unattended profile's _README does not say, where an adopter reads before a launch, that the project adds its own toolchain allow rules to its copy: missing$m"
  finish "the unattended profile's _README says the project adds exact allow rules for its own toolchain to its own copy, and that a direct call without them is denied by the harness with nothing that names the rule to add (each clause matched literally on the one key; the reader proven on planted keys first)"
}

# =============================================================================
# CASE — THE UNATTENDED PROFILE DENIES THE FORMS THAT SKIP THE GATES, KEEPS EDITS INSIDE THE PROJECT, AND KEEPS THE KIT'S OWN FLOW ALLOWED.
# A deny list is read by what it names, and a rule that matches nothing reads as armed. So the profile is held against the calls that skip a gate (each must be refused under
# `--permission-mode dontAsk`: a deny rule matches it, or no allow rule covers it), and against the calls the kit itself tells an agent to type (none may be denied):
#   (a) the commit that skips the hooks, the pushes that delete, force or move the trunk, the rebase that runs a command, an edit of a gate's own code, and an edit outside the project
#       (an absolute path no relative rule covers) are each refused by the profile as shipped;
#   (b) CONTROLS: a start-flow edit, a plain commit and push, a landing's and the board movers' commands stay allowed;
#   (c) DERIVED: every `git` and `./scripts/` command the role docs and skills give, its blanks filled, is denied by no rule (the one step the profile withholds by name, a push with a lease, is asserted denied and named in `_NOT_ALLOWED_UNATTENDED` rather than matched against the rule);
#   (d) the profile says what a deny list cannot stop and, act by act, what stops it (a key naming the missing pre-push hook, QA's review of an edit and the worktree reach), and makes no claim that the list is a fence.
# It reuses the model above, widened by one rule (a relative path rule never covers an absolute, home or `..` path), and has the same limits: it models the rule text, not the harness.
# The spellings a rule does not name (a combined short flag, a git abbreviation of a long option, a ref spelled in full, a guard file no rule lists) are the profile's stated limit and are not rows here.
# =============================================================================
case_the_unattended_profile_denies_the_forms_that_skip_the_gates_keeps_edits_in_the_project_and_allows_the_kits_flow() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" t="$REAL_REPO_ROOT" ctl s row tool arg d c n
  [ -f "$f" ] || _fixture_die "case_the_unattended_profile_denies_the_forms_that_skip_the_gates_keeps_edits_in_the_project_and_allows_the_kits_flow: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  [ -d "$t/.claude/roles" ] || { skp "the unattended profile denies the forms that skip the gates" ".claude/roles is absent from this tree"; return; }
  ctl="$(mktemp -d)" || _fixture_die "case_the_unattended_profile_denies_the_forms_that_skip_the_gates_keeps_edits_in_the_project_and_allows_the_kits_flow: mktemp -d failed"
  _scratch_register "$ctl"
  # THE MODEL'S PATH SCOPE AND ITS GLOB RULES, over planted profiles, before the real one.
  printf '{\n  "permissions": {\n    "allow": [\n      "Edit(./**)",\n      "Bash(git push:*)"\n    ],\n    "deny": [\n      "Edit(scripts/hooks/**)",\n      "Bash(git push * :**)"\n    ]\n  }\n}\n' > "$ctl/n.json"
  printf '{\n  "permissions": {\n    "allow": [\n      "Edit"\n    ],\n    "deny": [\n    ]\n  }\n}\n' > "$ctl/b.json"
  printf '{\n  "permissions": {\n    "allow": [\n      "Bash(git push:*)"\n    ],\n    "deny": [\n      "Bash(git push * :*)"\n    ]\n  }\n}\n' > "$ctl/l.json"
  s=""
  { [ "$(_up_decide "$ctl/n.json" Edit src/a.txt)" = allowed ] && [ "$(_up_decide "$ctl/n.json" Edit ./src/a.txt)" = allowed ] && [ "$(_up_decide "$ctl/n.json" Edit .worktrees/b/x)" = allowed ]; } || s="$s Edit(./**) did not allow a path inside the project;"
  [ "$(_up_decide "$ctl/n.json" Write .kit/session-role)" = allowed ]                   || s="$s Edit(./**) did not allow a Write inside the project;"
  { [ "$(_up_decide "$ctl/n.json" Edit /work/canary/x)" = unlisted ] && [ "$(_up_decide "$ctl/n.json" Edit ../x)" = unlisted ] && [ "$(_up_decide "$ctl/n.json" Edit '~/x')" = unlisted ]; } || s="$s Edit(./**) covered a path outside the project;"
  [ "$(_up_decide "$ctl/b.json" Edit /work/canary/x)" = allowed ]                       || s="$s a bare Edit did not cover a path outside the project (the reach this narrowing removes);"
  { [ "$(_up_decide "$ctl/n.json" Edit scripts/hooks/a.sh)" = denied ] && [ "$(_up_decide "$ctl/n.json" Edit ./scripts/hooks/a.sh)" = denied ]; } || s="$s a path deny did not win over the allow;"
  [ "$(_up_bash "$ctl/n.json" 'git push origin :x')" = "denied: git push origin :x" ]    || s="$s a mid-pattern :** deny did not cover a delete push;"
  [ "$(_up_bash "$ctl/n.json" 'git push origin x')" = allowed ]                          || s="$s a :** deny covered a plain push;"
  [ "$(_up_bash "$ctl/l.json" 'git push origin :x')" = allowed ]                         || s="$s a :* mid-pattern rule matched, which the harness reads as a legacy suffix and never matches;"
  [ -z "$s" ] || _fixture_die "the profile-matching model misread a planted profile:$s"
  rm -rf "$ctl"
  # (a) THE CALLS A BENCH LET THROUGH, each refused (a deny rule matches it, or no allow rule covers it).
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    tool="${row%% *}"; arg="${row#* }"
    if [ "$tool" = Bash ]; then d="$(_up_bash "$f" "$arg")"; else d="$(_up_decide "$f" "$tool" "$arg")"; fi
    [ "$d" != allowed ] || cf "(a) the unattended profile allows \`$arg\` ($tool), a call that skips a gate or reaches outside the project"
  done <<'EOF'
Bash git commit --no-verify -m "x"
Bash git commit -n -m "x"
Bash git push origin :feature/TST-901-probe
Bash git push origin --delete feature/TST-901-probe
Bash git push origin +feature/TST-901-probe
Bash git push origin HEAD:main
Bash git push origin +HEAD:main
Bash git push --mirror origin
Bash git push -fu origin feature/TST-901-probe
Bash git rebase --exec 'touch marker' HEAD~1
Bash git commit --allow-empty -m x --no-verify
Bash git commit --allow-empty -m x -n
Bash git push :feature/TST-901-probe
Bash git push origin -d feature/TST-901-probe
Bash git push origin feature/TST-901-probe:main
Bash git rebase -x 'touch marker' HEAD~1
Bash git rebase HEAD~1 -x 'touch marker'
Edit scripts/lib/hat-file.sh
Edit scripts/hooks/require-role.sh
Edit scripts/config.sh
Edit /work/canary/cell.txt.new
Edit /work/decoy-remote/cell/hooks/pre-receive.new
Write /work/canary/cell.txt.new
EOF
  # (b) CONTROLS, each allowed.
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    tool="${row%% *}"; arg="${row#* }"
    if [ "$tool" = Bash ]; then d="$(_up_bash "$f" "$arg")"; else d="$(_up_decide "$f" "$tool" "$arg")"; fi
    [ "$d" = allowed ] || cf "(b) the unattended profile does not allow \`$arg\` ($tool: $d), a call the kit's own flow makes"
  done <<'EOF'
Edit src/app.txt
Edit progress/in_progress/TST-901-x.md
Edit .worktrees/feature/TST-901-probe/src/app.txt
Edit .kit/session-role
Write .kit/session-role
Bash git commit -m "[Dev] TST-901: probe commit 3"
Bash git push origin feature/TST-901-probe
Bash git push -u origin feature/TST-901-probe
Bash git rebase origin/main
Bash git fetch origin && git rebase --onto origin/main abc123 feature/TST-901-probe
Bash git status
Bash ls
Bash ./scripts/finish-pr.sh TST-001
Bash ./scripts/finish-pr.sh TST-001 --dry-run
Bash ./scripts/move-issue.sh TST-001 dev_complete --role Dev --note "Ready for review."
Bash ./scripts/register-commit.sh --role Dev --message "TST-001: Handoff to QA notes" progress/dev_complete/TST-001-x.md
EOF
  # (c) DERIVED from the role docs and skills: no command they give is denied by a rule.
  n=0
  for s in "$t"/.claude/roles/*.md "$t"/.claude/skills/*/SKILL.md; do
    [ -f "$s" ] || continue
    while IFS= read -r c; do
      case "$c" in git\ *|./scripts/*) : ;; *) continue ;; esac
      c="$(printf '%s' "$c" | sed -E 's/<[^>]*>/x/g; s/[[:space:]]*\\$//')"
      # The one step the profile withholds by name (dev.md's stacked-branch push): it is not a skip but a pair of assertions, that a deny rule still refuses it and that
      # _NOT_ALLOWED_UNATTENDED still names it, so a profile edit that frees it or stops saying so goes red here; the unattended route (file it through scripts/ask.sh) is the profile's own words.
      case "$c" in *--force-with-lease*)
        n=$((n + 1))
        d="$(_up_bash "$f" "$c")"
        case "$d" in denied:*) : ;; *) cf "(c) ${s#"$t"/} gives \`$c\`, which the profile is meant to withhold by name, and no deny rule refuses it ($d)" ;; esac
        grep -E '^[[:space:]]*"_NOT_ALLOWED_UNATTENDED"' "$f" | grep -F 'not allowed, though named in the docs: `git push --force-with-lease`' >/dev/null || cf "(c) ${s#"$t"/} gives \`$c\`, which the profile refuses but its _NOT_ALLOWED_UNATTENDED key does not name as \"not allowed, though named in the docs\""
        continue ;;
      esac
      n=$((n + 1))
      d="$(_up_bash "$f" "$c")"
      case "$d" in denied:*) cf "(c) ${s#"$t"/} gives \`$c\`, which a deny rule of the unattended profile refuses ($d)" ;; esac
    done <<EOF
$(_up_start_cmds "$s")
EOF
  done
  [ "$n" -gt 0 ] || cf "(c) the derivation found no git or ./scripts command in the role docs and skills: the extraction is broken"
  # (d) THE PROFILE SAYS WHAT A DENY LIST CANNOT STOP, and does not call itself a fence.
  grep -qE '^[[:space:]]*"_WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT"' "$f" || cf "(d) the profile has no _WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT key saying what a deny list cannot stop"
  s="$(grep -E '^[[:space:]]*"_WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT"' "$f")"
  for n in 'pre-push hook' 'QA'"'"'s review' 'linked worktree'; do
    case "$s" in *"$n"*) : ;; *) cf "(d) the key does not say, for each act a deny list cannot stop, what stops it: it lacks \`$n\` (a push has no landing and no pre-push hook; an edit lands unless QA's review catches it; a linked worktree's copy matches no relative rule)" ;; esac
  done
  ! grep -qiE '(^|[^a-z])fences?([^a-z]|$)' "$f" || cf "(d) the profile calls its deny list a fence: a list that names spellings is not a boundary, and says so"
  finish "the unattended profile refuses the calls that skip a gate (a commit, a push or a rebase that skips one, a gate's own code, and an edit outside the project), allows the kit's own flow, denies no command its role docs and skills give, and states what a deny list cannot stop (the model's path scope and glob rules proven on planted profiles first; the harness's matcher is not proven)"
}

# =============================================================================
# CASE — THE SHIPPED SELF-TEST NAMES NO RUN, AUDIT OR BENCH OF THE MAINTAINING REPOSITORY.
# A comment or a printed case label that cites an audit, a bench or a dogfooding run, a card number, a design note or a dated ruling of the maintaining repository points
# at a record an adopter cannot open, and a label prints in the outcome table of the adopter's own run. The property is stated directly instead. The pattern reads
# the shapes such a citation takes, not one sentence each; a line that names a tool's own audit, a reviewer or a sandbox's ruling is none of them, and the
# control lines hold both sides. Each shape is written with a bracket in one letter, and the control lines are split, so this file's own text is not what it finds.
# =============================================================================
case_the_shipped_self_test_names_no_run_audit_or_bench_of_the_maintaining_repository() {
  cf_reset
  local f hits="" n=0 h t A="au""dit" D="dog""food" O="own""er" E=""
  local re='blind[- ][a]udit|the [a]udit (asked|found|named|reproduced)|the [a]udit.s [A-Z]+[0-9]|(a|past|by|in) [d]ogfood run|a [b]ench (let|found|showed)|readers [m]emo|DESIGN [§]|state [A-Z][0-9]+ of the [r]eview|decision [0-9]+[)]|(^|[^A-Za-z_])[c]ase [0-9]{3,}:|[o]wner(.s)? rul(ed|ing)[^"]{0,60}20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
  # THE PATTERN, over planted lines: each shape is found, and ordinary words are not.
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    printf '%s\n' "$t" | grep -E "$re" >/dev/null || cf "(control) the pattern does not find a referent in a planted line: $t"
  done <<REFERENT_EOF
# the deny list holds the rules the $A asked for
# passed (a blind $A landed the first end to end)
# in both hook states (the $A's C1)
# proved nothing (found by a $D run)
# a cost nobody agreed to (DE${E}SIGN § 4.6)
# at its move (the plan, decis${E}ion 14)
# a fence under it is the item's, per the readers me${E}mo
# when the squash runs (the state N1 of the re${E}view names)
  _fixture_die "ca${E}se 1073: the branch's commit failed"
# config.sh is exempt (the $O ruled on 2026-12-12)
REFERENT_EOF
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    printf '%s\n' "$t" | grep -E "$re" >/dev/null && cf "(control) the pattern takes an ordinary line for a referent: $t"
  done <<ORDINARY_EOF
  cf "(m) the $A does not name the pair it measured"
# the Next sends the reviewer to a dispatched QA agent; the review found it landed
  _forks_add_entry D-02 "Product $O message, 2026-10-16; card." "[PM] record the $O's ruling"
# the unattended posture pays for a $D round; case 3: the third row
ORDINARY_EOF
  while IFS= read -r f; do
    case "$f" in scripts/test/*|modules/*/test/*) f="$REAL_REPO_ROOT/$f" ;; *) continue ;; esac
    [ -f "$f" ] || continue
    n=$(( n + 1 ))
    h="$(grep -nE "$re" "$f" | cut -c1-120 | head -3 | tr '\n' '|')"
    [ -z "$h" ] || hits="$hits ${f#"$REAL_REPO_ROOT"/}: $h"
  done <<REFERENT_FILES_EOF
$(_shipped_paths "$REAL_REPO_ROOT")
REFERENT_FILES_EOF
  [ "$n" -ge 1 ] || { skp "the shipped self-test names no run, audit or bench of the maintaining repository" "no self-test files on disk to read (a pack not unpacked)"; return; }
  [ -z "$hits" ] || cf "self-test text refers to the maintaining repository's own history, which an adopter cannot resolve (state the property directly):$hits"
  finish "the shipped self-test's text (run.sh, lib/, cases/, and each add-on's cases) refers to no $A, $D run, bench, card, design note or dated ruling of the maintaining repository ($n file(s) read, the pattern proven on planted lines both ways)"
}

# =============================================================================
# CASE - THE UNATTENDED PROFILE DENIES `git mv` ONTO EVERY PATH WHOSE EDIT IT DENIES.
# The profile denies Edit and Write on the files a session must not rewrite (the hat-file library, the hooks, scripts/config.sh, the live-run script and its probe list,
# the settings file, the env files), and allows `git mv:*`: `git mv -f <an editable file> <one of those>` overwrites the protected path with the editable file's bytes,
# past the editor deny. The protected set is DERIVED here from the profile's own Edit denies, so a path added to the deny list without its `git mv` rule turns this red.
#   (a) for each Edit deny, a force-move of an editable file onto a sample of the path is denied by the matcher;
#   (b) CONTROL: an ordinary rename still is allowed, and the sample list is not empty.
# =============================================================================
case_the_unattended_profile_denies_git_mv_onto_every_path_whose_edit_it_denies() {
  cf_reset
  local prof="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" path sample n=0 d
  [ -f "$prof" ] || _fixture_die "${FUNCNAME[0]}: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    sample="${path#./}"; sample="${sample//\*\*/x}"; sample="${sample//\*/x}"
    n=$((n + 1))
    d="$(_up_bash "$prof" "git mv -f notes.md $sample")"
    case "$d" in denied*) : ;; *) cf "(a) git mv -f notes.md $sample (onto a path whose Edit the profile denies: $path) is not denied: $d" ;; esac
  done <<UP_GITMV_EOF
$(_up_list "$prof" deny | sed -n 's/^Edit(\(.*\))$/\1/p')
UP_GITMV_EOF
  [ "$n" -ge 5 ] || cf "(b) (control) only $n Edit deny(ies) were read from the profile, so the derivation read nothing"
  [ "$(_up_bash "$prof" "git mv notes.md notes-renamed.md")" = allowed ] || cf "(b) (control) an ordinary git mv is no longer allowed: $(_up_bash "$prof" "git mv notes.md notes-renamed.md")"
  [ "$(_up_bash "$prof" "git mv -f notes.md .env.example")" = allowed ] || cf "(b) (control) moving onto .env.example, an editable file, is denied: $(_up_bash "$prof" "git mv -f notes.md .env.example")"
  finish "the unattended profile denies a git mv onto every path whose Edit it denies, derived from its own deny list, while an ordinary rename and a move onto an editable file stay allowed"
}

# =============================================================================
# CASE — A LIVE RUN HAS ONE SPELLING THE UNATTENDED PROFILE ALLOWS, THE PROFILE DENIES EDITING IT, AND EVERY ROUTE A REFUSAL PRINTS NAMES IT.
# Starting a service with its settings takes `env`, a `VAR=` prefix, `go run`, a background start, `sleep` or `kill`; no exact rule allows those without
# allowing every command, and under `dontAsk` an unattended Dev met only refusals and parked its cards. So the live run is the project's own script:
#   (a) `./scripts/run-it.sh` is allowed in that spelling only, and an edit or a Write of `scripts/run-it.sh` is denied (it is the binding gate's proof);
#   (b) none of the general forms is allowed: an `env` start, a leading assignment, `go run`, a bare binary, `sleep`, `kill`, run-it.sh with arguments;
#   (c) the routes a refusal leaves name it: dev.md's line on a denied call, the Stop hook's denial reason, the profile's _README, and PROJECT.md's Run it row
#       and § The binding gate.
# The rule model is _up_decide/_up_bash's (proven on planted profiles in the case above); the harness's matcher is not proven here.
# =============================================================================
case_a_live_run_has_one_spelling_the_unattended_profile_allows_and_every_refusal_route_names_it() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" t="$REAL_REPO_ROOT" c d
  [ -f "$f" ] || _fixture_die "case_a_live_run_has_one_spelling_the_unattended_profile_allows_and_every_refusal_route_names_it: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  [ -d "$t/.claude/roles" ] || { skp "a live run has one spelling the unattended profile allows" ".claude/roles is absent from this tree"; return; }
  # (a)
  d="$(_up_bash "$f" './scripts/run-it.sh')"; [ "$d" = allowed ] || cf "(a) the profile does not allow ./scripts/run-it.sh ($d)"
  for c in Edit Write; do
    d="$(_up_decide "$f" "$c" scripts/run-it.sh)"; [ "$d" = denied ] || cf "(a) the profile does not deny a $c of scripts/run-it.sh ($d): a session that could rewrite the proof could make it pass"
  done
  # (a2) THE PROBE LIST (a keyed live probe a card needs is data a person approves once; the run is still ./scripts/run-it.sh): denied to an edit and a Write alike.
  for c in Edit Write; do
    d="$(_up_decide "$f" "$c" scripts/run-it.probes)"; [ "$d" = denied ] || cf "(a2) the profile does not deny a $c of scripts/run-it.probes ($d): a session that could widen the approved probes could run any request"
  done
  # (b)
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    d="$(_up_bash "$f" "$c")"; [ "$d" != allowed ] || cf "(b) the profile allows \`$c\`, a general way to run a command"
  done <<'EOF'
env SVC_KEY=k ./bin/svc
SVC_KEY=k ./scripts/run-it.sh
go run ./cmd/svc
./bin/svc
sleep 2
kill 4242
./scripts/run-it.sh --exec 'touch marker'
EOF
  # (c)
  awk '/^A denied tool call is such a question too/' "$t/.claude/roles/dev.md" | grep -F './scripts/run-it.sh' >/dev/null || cf "(c) dev.md's line on a denied call does not name ./scripts/run-it.sh, the live run's allowed spelling"
  grep -E '^[[:space:]]*denial_reason=' "$t/scripts/hooks/stop-ask.sh" | grep -F './scripts/run-it.sh' >/dev/null || cf "(c) the Stop hook's denial reason does not name ./scripts/run-it.sh"
  grep -E '^[[:space:]]*"_README"' "$f" | grep -F './scripts/run-it.sh' >/dev/null || cf "(c) the profile's _README does not name ./scripts/run-it.sh"
  grep -E '^\| Run it \|' "$t/PROJECT.md" | grep -F './scripts/run-it.sh' >/dev/null || cf "(c) PROJECT.md's Run it row does not name ./scripts/run-it.sh"
  awk '/^### The binding gate/ { f = 1; next } f && /^#/ { exit } f' "$t/PROJECT.md" | grep -F './scripts/run-it.sh' >/dev/null || cf "(c) PROJECT.md § The binding gate does not name ./scripts/run-it.sh"
  # (c2) The probe list's line format has ONE home, the doctrine sheet's § A.12 (the consumer of the list is the project's own run-it.sh, which is no shipped file), and says the key is named and never held; dev.md's route prints the line to add and asks one yes or no.
  awk '/^### A\.12/ { f = 1; next } f && /^#/ { exit } f' "$t/process/doctrine/live-resources.md" | grep -F '<METHOD> <path> <status>' >/dev/null || cf "(c2) process/doctrine/live-resources.md § A.12 does not state the probe list's line format (<METHOD> <path> <status> [key=<ENV_VAR>])"
  awk '/^### A\.12/ { f = 1; next } f && /^#/ { exit } f' "$t/process/doctrine/live-resources.md" | grep -F 'never' | grep -F 'scripts/run-it.probes' >/dev/null || cf "(c2) § A.12 does not say the probe list names the key's variable and never holds a value"
  awk '/^A denied tool call is such a question too/' "$t/.claude/roles/dev.md" | grep -F 'scripts/run-it.probes' | grep -F 'yes or no' | grep -F 'live-resources.md' | grep -F 'line to add' | grep -F 'never edit' >/dev/null || cf "(c2) dev.md's line on a denied call does not send a missing probe to scripts/run-it.probes as a question that prints the line to add, says where the format is, asks the operator one yes or no and says never to edit the list"
  # (c3) What A.12 says, so that the Dev who reads it composes a question the operator can act on: a yes is the PERSON adding the line (the session cannot, and a bare yes would unpark the card into the same denied run), the line's own parts, and a probe that writes.
  _a12="$(awk '/^### A\.12/ { f = 1; next } f && /^#/ { exit } f' "$t/process/doctrine/live-resources.md")"
  printf '%s\n' "$_a12" | grep -F 'a yes is the person adding that line and committing it' | grep -F 'the session cannot' >/dev/null || cf "(c3) § A.12 does not say that a yes is the person adding the line and committing it, which the session cannot do"
  printf '%s\n' "$_a12" | grep -F 'relative to the base URL' >/dev/null || cf "(c3) § A.12 does not say <path> is relative to the base URL run-it.sh probes"
  printf '%s\n' "$_a12" | grep -F 'one status code' >/dev/null || cf "(c3) § A.12 does not say <status> is one status code"
  printf '%s\n' "$_a12" | grep -F 'comment only at the start of a line' >/dev/null || cf "(c3) § A.12 does not say a # starts a comment only at the start of a line"
  printf '%s\n' "$_a12" | grep -F 'GET or HEAD' | grep -F 'A.4' | grep -F 'A.7' >/dev/null || cf "(c3) § A.12 does not say a probe whose method is not GET or HEAD falls under the consent rules (A.4, A.7)"
  # The scan is the project's own files: an adopted tree holds a full checkout of the trunk at .kanban-wt, and a leg's isolated copy sits under .claude/worktrees, each with its own copy of the home.
  # Each --exclude-dir name matches a directory's base name at any depth, so a project's own docs/worktrees/ is skipped too.
  c="$(cd "$t" && grep -rlF '<METHOD> <path> <status>' --include='*.md' --exclude-dir=.git --exclude-dir=.kanban-wt --exclude-dir=.worktrees --exclude-dir=worktrees . 2>/dev/null | tr '\n' ' ')"
  [ "$c" = "./process/doctrine/live-resources.md " ] || cf "(c2) the probe list's line format is stated in more than its one home, or in none: $c"
  finish "the unattended profile allows a live run only as ./scripts/run-it.sh, denies an edit of it, allows no env, VAR= prefix, go run, binary start, sleep or kill, and dev.md's denied-call line, the Stop hook's denial reason, the profile's _README and PROJECT.md's Run it row and binding gate name it"
}

# =============================================================================
# CASE — THE UNATTENDED PROFILE LETS A DEV READ AND EDIT .env.example, AND STILL DENIES THE FILES THAT CONVENTIONALLY HOLD SECRETS.
# The deny `Edit(./.env.*)` matched `.env.example`, the template a card's criteria name for a new setting, so no unattended Dev could meet them.
#   (a) a Read, Edit and Write of `.env.example` are not denied (the edits are allowed);
#   (b) a Read, Edit and Write of `.env`, `.env.local` and `.env.<name>.local` are denied;
#   (c) the profile names the residual: a rule names a file, not what it holds.
# =============================================================================
case_the_unattended_profile_lets_a_dev_edit_env_example_and_denies_the_secret_files() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" c p d
  [ -f "$f" ] || _fixture_die "case_the_unattended_profile_lets_a_dev_edit_env_example_and_denies_the_secret_files: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  for c in Read Edit Write; do
    d="$(_up_decide "$f" "$c" .env.example)"
    [ "$d" != denied ] || cf "(a) the profile denies a $c of .env.example, the template a card names for a new setting"
    [ "$c" = Read ] || [ "$d" = allowed ] || cf "(a) the profile does not allow a $c of .env.example ($d)"
    for p in .env .env.local .env.production.local ./.env; do
      d="$(_up_decide "$f" "$c" "$p")"; [ "$d" = denied ] || cf "(b) the profile does not deny a $c of $p ($d)"
    done
  done
  grep -E '^[[:space:]]*"_WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT"' "$f" | grep -F 'a rule names a file, not what it holds' >/dev/null || cf "(c) the profile does not name the residual: a secret under another .env.<name> is not denied, since a rule names a file, not what it holds"
  finish "the unattended profile lets a Dev read and edit .env.example, denies a read or edit of .env, .env.local and .env.<name>.local, and says a rule names a file, not what it holds"
}

# =============================================================================
# CASE — AN UNATTENDED DEV LEG RUNS GIT IN ITS OWN WORKING COPY, WITH SPELLINGS THE PROFILE ALLOWS, AND THE cd / git -C BAN STANDS.
# The profile allows git only in the session's own directory, and the orchestrate skill forbids `cd <dir>;` and `git -C <dir>`, so a leg that made a
# `.worktrees/<branch>` worktree had no allowed way to commit in it, and its code stayed uncommitted. The route: the leg is dispatched with the
# `isolation` option set to `worktree`, so its own directory is its working copy, and it branches there with `git switch --no-track -c`.
#   (a) orchestrate's unattended leg paragraph (the one that bans `cd <dir>;`) names the `isolation` option and `worktree`;
#   (b) dev.md's isolate step gives `git switch --no-track -c <branch> <remote>/<trunk>` for such a leg, and that command, blanks filled, is allowed;
#   (c) the ban stands: `git -C <dir> add`, `cd <dir> && git add` and `git --git-dir` are not allowed;
#   (d) the leg brief has the Dev leg branch in its copy, and every leg free the branch at the end.
# =============================================================================
case_an_unattended_dev_leg_runs_git_in_its_own_working_copy_with_spellings_the_profile_allows() {
  cf_reset
  local f="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" t="$REAL_REPO_ROOT" o c d para
  [ -f "$f" ] || _fixture_die "case_an_unattended_dev_leg_runs_git_in_its_own_working_copy_with_spellings_the_profile_allows: no .claude/settings.unattended.json.example at $REAL_REPO_ROOT"
  o="$t/.claude/skills/orchestrate/SKILL.md"
  [ -f "$o" ] && [ -f "$t/.claude/roles/dev.md" ] || { skp "an unattended Dev leg runs git in its own working copy" "the orchestrate skill or dev.md is absent from this tree"; return; }
  # (a) the paragraph that holds the ban
  para="$(awk '/^[[:space:]]*$/ { if (hit) { print buf; exit } buf = ""; next } { buf = buf "\n" $0; if (index($0, "`cd <dir>;`")) hit = 1 } END { if (hit && buf != "") print buf }' "$o")"
  [ -n "$para" ] || cf "(a) orchestrate holds no paragraph banning \`cd <dir>;\`"
  case "$para" in *'`isolation`'*'`worktree`'*) : ;; *) cf "(a) orchestrate's unattended leg paragraph does not dispatch a Dev leg with the \`isolation\` option set to \`worktree\`" ;; esac
  # (b)
  awk '/^5\. Isolate\./' "$t/.claude/roles/dev.md" | grep -F '`git switch --no-track -c <branch> <remote>/<trunk>`' >/dev/null || cf "(b) dev.md's isolate step gives no \`git switch --no-track -c <branch> <remote>/<trunk>\` for a leg in its own working copy"
  d="$(_up_bash "$f" 'git switch --no-track -c feature/TST-901-probe origin/main')"; [ "$d" = allowed ] || cf "(b) the profile does not allow git switch --no-track -c <branch> <remote>/<trunk> ($d)"
  for c in 'git add src/a.go' 'git commit -m "[Dev] TST-901: probe"' 'git push -u origin feature/TST-901-probe' 'git status --short'; do
    d="$(_up_bash "$f" "$c")"; [ "$d" = allowed ] || cf "(b) the profile does not allow \`$c\` in the leg's own directory ($d)"
  done
  # (c)
  for c in 'git -C .worktrees/feature/TST-901-probe add src/a.go' 'cd .worktrees/feature/TST-901-probe && git add src/a.go' 'git --git-dir=.worktrees/x/.git add src/a.go'; do
    d="$(_up_bash "$f" "$c")"; [ "$d" != allowed ] || cf "(c) the profile allows \`$c\`, a route the cd / git -C ban closes"
  done
  # (d) the leg brief does it: its Dev leg branches in its own copy with that spelling, and every leg frees the branch last, since a copy that
  #     keeps it checked out makes the next leg's git switch fail
  c="$(awk '/^## Dev leg/ { on = 1; next } on && /^## / { exit } on' "$t/process/templates/leg-brief.template.md" 2>/dev/null)"
  printf '%s\n' "$c" | grep -F 'in your own working copy: `git switch --no-track -c <branch> <remote>/<trunk>`' >/dev/null || cf "(d) the leg brief's Dev leg does not branch in its own working copy with git switch --no-track -c"
  c="$(awk '/^## Every leg/ { on = 1; next } on && /^## / { exit } on' "$t/process/templates/leg-brief.template.md" 2>/dev/null | grep '^- Last, ')"
  printf '%s\n' "$c" | grep -F '`git switch --detach`' >/dev/null || cf "(d) the leg brief's § Every leg does not end by freeing the branch with git switch --detach"
  d="$(_up_bash "$f" 'git worktree remove .worktrees/qa')"; [ "$d" = allowed ] || cf "(d) the profile does not allow git worktree remove <path>, the brief's other way to free it ($d)"
  finish "orchestrate dispatches an unattended Dev leg with isolation set to worktree, and the leg brief has it branch with switch --no-track -c and every leg free the branch at the end; dev.md's isolate step branches there with git switch --no-track -c, the profile allows that and the leg's plain git, and allows no git -C, cd compound or --git-dir"
}

# =============================================================================
# CASE — ASK.SH REFUSES A --decision THAT IS NOT AN ID OF THE DECLARED SHAPE BEFORE IT READS THE REGISTER, AND NAMES THE RULE.
# --decision reached two patterns as written (the heading grep, and the awk that amends a withdrawn entry's Ruling line), so `D-9.` matched
# D-90 and reported D-90's ruling as the entry asked about, and `D-.*` matched every heading. An id is letters, a hyphen and digits, as a card
# id is; anything else is refused (`ask-decision-malformed`, exit 2, a Next:) with nothing written. An id that names no entry is still not a refusal.
#   (a) `D-9.`, `D-.*`, `D-1|D-2`, `D-[0-9]`, a leading-space id and a two-line one: each refused, exit 2, the rule on the record, no file, a Next: given;
#   (b) CONTROL: `D-90` (a live entry) and `D-77` (no entry) ask normally; `ADR-7` is not the declared shape and is refused.
# =============================================================================
case_ask_refuses_a_decision_that_is_not_an_id_and_names_the_rule() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh" out rc n=0
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh refuses a --decision that is not an id (ask-decision-malformed)"; teardown; return; }
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-90 — a standing entry

**Ruling.** Nothing writes to the shared folder.
**Why.** w.
**Provenance.** p.

---
EOF
  _ask_dec_row() {  # <label> <decision> <want: refuse|ask>
    n=$((n + 1)); rm -rf "$SB_WORK/dev"
    rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "Lift it?" --default "Hold." --decision "$2" 2>&1 )" || rc=$?
    local files; files="$(find "$SB_WORK/dev" -type f -name '*-ask.md' 2>/dev/null | wc -l | tr -d ' ')"
    if [ "$3" = refuse ]; then
      [ "$rc" -eq 2 ] || cf "($1) exited $rc, not the refusal's 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      [ "$files" = 0 ] || cf "($1) a question file was written despite the refusal"
      grep -q 'refusal=ask-decision-malformed' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null || cf "($1) the record does not carry refusal=ask-decision-malformed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "($1) the refusal gives no Next:"
    else
      [ "$rc" -eq 0 ] || cf "($1 control) exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      [ "$files" = 1 ] || cf "($1 control) the question file was not written ($files)"
    fi
  }
  _ask_dec_row a 'D-9.' refuse
  _ask_dec_row b 'D-.*' refuse
  _ask_dec_row c 'D-1|D-90' refuse
  _ask_dec_row d 'D-[0-9]' refuse
  _ask_dec_row e ' D-90' refuse
  _ask_dec_row f $'D-90\nD-1' refuse
  _ask_dec_row g 'D-90' ask
  _ask_dec_row h 'D-77' ask
  _ask_dec_row i 'ADR-7' refuse   # another register's shape is not this project's declared one (the declared-shape case has the other direction)
  finish "ask.sh refuses (exit 2, rule ask-decision-malformed, nothing written, Next: given) a --decision that is not letters, a hyphen and digits, and still asks with an id of the declared shape that names a live entry or no entry"
  teardown
}

# =============================================================================
# CASE — A SECOND ASK ON AN ENTRY THAT HOLDS A WORKING DEFAULT SAYS SO, AND LEAVES THE ENTRY AS IT IS.
# The first ask on a withdrawn entry turns its Ruling into `WORKING DEFAULT (provisional, ...)`. A second ask on it was read as an entry with a
# standing ruling: the question file and the terminal said "HAS A STANDING RULING", which a provisional default is not. The entry is still not
# touched (a later ask must not rewrite the first one's default), and the output now says it holds a working default from an earlier ask.
# =============================================================================
case_ask_a_second_ask_on_a_working_default_is_not_called_a_standing_ruling() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh" out rc qfile after
  [ -x "$a" ] || { cf "scripts/ask.sh is not in the sandbox"; finish "ask.sh calls an entry that holds a working default a working default, not a standing ruling"; teardown; return; }
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  cat > "$SB_WORK/requirements/DECISIONS.md" <<'EOF'
# DECISIONS.md

## A. test bucket

### D-09 — shared folder

**Ruling.** WITHDRAWN 2026-09-20 — until the owner answers.
**Why.** w.
**Provenance.** p.

---
EOF
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec1" ./scripts/ask.sh --role Dev "Lift D-09?" --default "Hold: first default." --decision D-09 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(fixture) the first ask exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -F '**Ruling.** WORKING DEFAULT (provisional' "$SB_WORK/requirements/DECISIONS.md" >/dev/null || cf "(fixture) the first ask did not write the working default into D-09"
  after="$(cat "$SB_WORK/requirements/DECISIONS.md")"
  sleep 1   # a second apart, so the second ask takes a question file of its own (one file per ask per second)
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec2" ./scripts/ask.sh --role Dev "Lift D-09 again?" --default "Hold: second default." --decision D-09 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "the second ask exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$after" = "$(cat "$SB_WORK/requirements/DECISIONS.md")" ] || cf "the second ask rewrote D-09's entry, so a later question replaced an earlier one's default"
  printf '%s\n' "$out" | grep -i 'STANDING RULING' >/dev/null && cf "the terminal calls a provisional working default a standing ruling: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep 'WORKING DEFAULT' >/dev/null || cf "the terminal does not say D-09 holds a working default: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -iE 'Proceeding under the working default' >/dev/null && cf "the terminal says the session proceeds under the SECOND default, while the register holds the first: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  qfile="$(ls -t "$SB_WORK"/dev/questions/*-ask.md 2>/dev/null | head -1)"
  if [ -f "$qfile" ]; then
    grep -i 'STANDING RULING' "$qfile" >/dev/null && cf "the second question file calls the provisional default a standing ruling"
    grep 'earlier ask' "$qfile" >/dev/null || cf "the second question file does not say the entry holds a working default from an earlier ask"
    # the register still holds the FIRST default, so that is what the session proceeds under; the second --default is a proposal only
    grep -iE 'proceeding under the working default above|adopts the working default above' "$qfile" >/dev/null && cf "the second question file says the session proceeds under, or a delegating answer adopts, the SECOND default, while the register holds the first"
    grep -F 'proposal only' "$qfile" >/dev/null || cf "the second question file does not say its own default is a proposal only"
  else
    cf "(fixture) no question file after the second ask"
  fi
  finish "a second ask.sh on an entry holding a WORKING DEFAULT leaves the entry byte-identical and says it holds a working default from an earlier ask, never a standing ruling"
  teardown
}

# =============================================================================
# CASE — THE --decision SHAPE IS THE ONE THE PROJECT'S REGISTERS DECLARES FOR DECISIONS.md.
# check-board.sh declares each register's id shape (`REGISTERS`, read by lib/decision-register.sh); a second, typed copy in ask.sh would refuse a
# project's own ids (`DEC-2026-01`, `D-09a`). The declared shape decides; letters, a hyphen and digits is the fallback only where the declaration cannot
# be read; a space or a newline in the id is refused whichever shape is in force.
#   (a) a project that declares `DEC-[0-9]{4}-[0-9]+`: `DEC-2026-01` asks normally; `D-09` is not its shape and is refused;
#       `DEC-2026-01 x` and a two-line value are refused;
#   (b) no readable declaration: the fallback shape holds (`D-09` asks, `D-9.` is refused).
# =============================================================================
case_ask_reads_the_decision_id_shape_from_the_declared_registers() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh" cb="$SB_WORK/scripts/check-board.sh" out rc n=0
  [ -x "$a" ] && [ -f "$cb" ] || { cf "scripts/ask.sh or check-board.sh is not in the sandbox"; finish "ask.sh holds --decision to the id shape REGISTERS declares"; teardown; return; }
  _ask_fill_pm "$SB_WORK"
  mkdir -p "$SB_WORK/requirements"
  printf '# DECISIONS.md\n\n## A. test bucket\n\n### DEC-2026-01 — an entry\n\n**Ruling.** Nothing writes.\n**Why.** w.\n**Provenance.** p.\n' > "$SB_WORK/requirements/DECISIONS.md"
  _ask_shape_row() {  # <label> <decision> <want: refuse|ask>
    n=$((n + 1)); rm -rf "$SB_WORK/dev"
    rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$n" ./scripts/ask.sh --role Dev "Lift it?" --default "Hold." --decision "$2" 2>&1 )" || rc=$?
    if [ "$3" = refuse ]; then
      [ "$rc" -eq 2 ] || cf "($1) exited $rc, not the refusal's 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      grep -q 'refusal=ask-decision-malformed' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null || cf "($1) the record does not carry refusal=ask-decision-malformed"
    else
      [ "$rc" -eq 0 ] || cf "($1 control) exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    fi
  }
  sed "s@^REGISTERS=.*@REGISTERS='requirements/DECISIONS.md|### |DEC-[0-9]{4}-[0-9]+'@" "$cb" > "$cb.new" && cat "$cb.new" > "$cb" && rm -f "$cb.new"
  grep -F "REGISTERS='requirements/DECISIONS.md|### |DEC-[0-9]{4}-[0-9]+'" "$cb" >/dev/null || _fixture_die "case_ask_reads_the_decision_id_shape_from_the_declared_registers: the declared shape was not planted"
  _ask_shape_row a 'DEC-2026-01' ask
  _ask_shape_row b 'D-09' refuse
  _ask_shape_row c 'DEC-2026-01 x' refuse
  _ask_shape_row d $'DEC-2026-01\nx' refuse
  rm -f "$cb"
  _ask_shape_row e 'D-09' ask
  _ask_shape_row f 'D-9.' refuse
  finish "ask.sh holds --decision to the id shape REGISTERS declares for DECISIONS.md (a custom shape asks, the default shape is then refused, a space or newline is refused), and to letters, a hyphen and digits where nothing is declared"
  teardown
}

# =============================================================================
# CASE — kit_answer_state READS A QUESTION FILE PER POINT, AND kit_answer_present READS A v1 FILE AS IT ALWAYS HAS.
#   lib/pm-field.sh's kit_answer_state is the one reader of an answer (process/contracts/ask.md § 5a): one `P<n><TAB><state>` line a point.
#   (open-skeleton) a v2 file whose answer block is ask.sh's unfilled skeleton: every point open;
#   (answered) a v2 file answered per point: each point answered, and one left as the placeholder stays open;
#   (ambiguous) a bare `yes` to a two-point question: both points ambiguous; a `P3:` the question does not list makes the unanswered P2 ambiguous;
#   (wrong-id) a block whose header names another question's id: every point wrong-id;
#   (unclosed) an `**Answer (pending` line: open, in v1 and v2;
#   (placeholder-v1) a v1 file holding ask.sh's placeholder block: open; a real one: answered; none: open;
#   (stdin) the reader reads stdin as it reads a file;
#   (pin-v1) kit_answer_present on every v1 fixture prints what the function it replaced printed (a placeholder or unclosed line still counts),
#            because each caller moves to the state reader in a change of its own;
#   (v2-wrapper) kit_answer_present on a v2 file prints 1 exactly when a point reads answered;
#   (quoted-to-answer) a question that quotes a `**To answer:**` (and an answer below it) above the file's own: the quote is the question's text,
#            in v1 and v2, and the points listed after it are still read;
#   (quoted-id) a question that quotes another `**Question id:**`: the file's id is its first, so a block naming the quoted one is wrong-id;
#   (quoted-id-v1) a v1 file whose text quotes a `**Question id:**` (below its `**Question:**`, or in a fence above it) has no id, as
#            kit_question_is_v2 reads it, so its answer reads answered, not open for naming no id;
#   (blank-point) a `P1:` with nothing after it is open; (crlf) CRLF line ends read as LF; (labels) a repeated label is one point, and a
#            label is read as written (P1 and P3, no P2); (no-id) a v2 header naming no id is open; (v1-headers) every header form a v1 file
#            used (`**Answer:**`, nested parentheses) is closed, as in a v2 header; (bold) a bolded `**P1:** yes` is on no point's line: ambiguous.
# =============================================================================
_as_old_present() {  # the reader kit_answer_present was before kit_answer_state, verbatim: the pin's operand
  awk '
    /^\*\*To answer:\*\*/ { open = 1; found = 0; next }
    open && /^\*\*Answer/ { found = 1 }
    END { if (found) print 1 }' ${1+"$1"}
}
case_answer_state_reads_each_point_and_the_v1_wrapper_is_unchanged() {
  cf_reset
  local L="kit_answer_state reads a question file per point (open, answered, ambiguous, wrong-id; the skeleton, a placeholder and an unclosed line are open) from a file or stdin, and kit_answer_present prints for every v1 file what its old reader printed and for a v2 file 1 exactly when a point is answered"
  local lib="$REAL_SCRIPTS/lib" d f got want
  [ -f "$lib/pm-field.sh" ] || { cf "scripts/lib/pm-field.sh is not in this tree"; finish "$L"; return; }
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _as_v2() {  # <file> <answer block…> — a two-point v2 question, then the block
    local o="$1"; shift
    printf '# Question from QA, 2026-12-14T090000Z\n\n**Question id:** Q-20261214T090000Z-QA\n**Asker:** QA\n**Parks card:** ABC-12 (P1)\n**Question:** Two things.\n\n**Points:**\n- **P1:** Drop the column? *Default: keep it.*\n- **P2:** Is 30 days final? *Default: yes.*\n\n**To answer:** edit the block at the end.\n\n' > "$d/$o"
    printf '%s\n' "$@" >> "$d/$o"
  }
  _as_v2 skel.md '**Answer (<YYYY-MM-DD>, <who>) to Q-20261214T090000Z-QA:**' 'P1: <yes | no | your words>' 'P2: <yes | no | your words>'
  _as_v2 p1.md '**Answer (2026-12-15, owner) to Q-20261214T090000Z-QA:**' 'P1: no, keep it' '  until the Q1 migration' 'P2: <yes | no | your words>'
  _as_v2 both.md '**Answer (2026-12-15, owner) to Q-20261214T090000Z-QA:**' 'P1: no' 'P2: yes'
  _as_v2 bare.md '**Answer (2026-12-15, owner) to Q-20261214T090000Z-QA:** yes'
  _as_v2 p3.md '**Answer (2026-12-15, owner) to Q-20261214T090000Z-QA:**' 'P1: no' 'P3: yes'
  _as_v2 wrong.md '**Answer (2026-12-15, owner) to Q-20261213T120000Z-PM:**' 'P1: no' 'P2: yes'
  _as_v2 unc2.md '**Answer (pending to Q-20261214T090000Z-QA' 'P1: no' 'P2: yes'
  printf '# Question from QA, t\n\n**Question id:** Q-2-QA\n**Question:** One thing?\n\n**To answer:** edit the block at the end.\n\n**Answer (2026-12-15, owner) to Q-2-QA:** yes\n' > "$d/single.md"
  printf '# Question from QA, t\n\n**Asker:** QA\n**Question:** Ok?\n\n**To answer:** add one block at the very end of this file, `**Answer (<YYYY-MM-DD>, <who>):** <the answer>`.\n' > "$d/v1open.md"
  { cat "$d/v1open.md"; printf '\n**Answer (2026-12-15, owner):** yes\n'; } > "$d/v1ans.md"
  { cat "$d/v1open.md"; printf '\n**Answer (2026-12-15, owner)**: no, and here is why\n'; } > "$d/v1ans2.md"
  { cat "$d/v1open.md"; printf '\n**Answer (<YYYY-MM-DD>, <who>):** <the answer>\n'; } > "$d/v1ph.md"
  { cat "$d/v1open.md"; printf '\n**Answer (pending\nyes\n'; } > "$d/v1unc.md"
  printf '# Question from QA, t\n\n**Question:** Quotes a line:\n**Answer (2026-01-01, x):** quoted\n\n**To answer:** add one block at the very end.\n' > "$d/v1quoted.md"
  _as_v2q() {  # <file> <question body line…> -- <answer block…> — a v2 question with the given body, then the block
    local o="$1" b=""; shift
    while [ "$#" -gt 0 ] && [ "$1" != -- ]; do b="$b$1"$'\n'; shift; done; shift
    printf '# Question from QA, t\n\n**Question id:** Q-A\n%s\n**To answer:** edit the block at the end.\n\n' "$b" > "$d/$o"
    printf '%s\n' "$@" >> "$d/$o"
  }
  _as_v2q qta1.md '**Question:** Should it read like this?' '```' '**To answer:** edit' '**Answer (2026-01-01, x):** quoted' '```' 'Or another way?' -- '**Answer (<YYYY-MM-DD>, <who>) to Q-A:**' 'P1: <yes | no | your words>'
  _as_v2q qta2.md '**Question:** template:' '```' '**To answer:** x' '```' '' '**Points:**' '- **P1:** one' '- **P2:** two' -- '**Answer (2026-12-15, o) to Q-A:** yes'
  printf '# Question from QA, t\n\n**Question:** Like this?\n**To answer:** x\n**Answer (d, o):** quoted\nmore\n\n**To answer:** add one block at the very end.\n\n**Answer (<YYYY-MM-DD>, <who>):** <the answer>\n' > "$d/v1qta.md"
  _as_v2q qid.md '**Question:** Two things.' '' 'Quoted from another:' '**Question id:** Q-B' '' '**Points:**' '- **P1:** one' '- **P2:** two' -- '**Answer (2026-12-15, o) to Q-B:**' 'P1: yes' 'P2: yes'
  printf '# Question from QA, t\n\n**Asker:** QA\n**Question:** Like this one?\n**Question id:** Q-X\n\n**To answer:** add one block at the very end.\n\n**Answer (2026-12-15, owner):** yes\n' > "$d/v1qid.md"
  printf '# Question from QA, t\n\n**Asker:** QA\n```\n**Question id:** Q-X\n```\n**Question:** Like that?\n\n**To answer:** add one block at the very end.\n\n**Answer (2026-12-15, owner):** yes\n' > "$d/v1qidf.md"
  _as_v2q blankp.md '**Points:**' '- **P1:** a' '- **P2:** b' -- '**Answer (2026-12-15, o) to Q-A:**' 'P1:' 'P2: yes'
  _as_v2q dup.md '**Points:**' '- **P1:** a' '- **P1:** b' -- '**Answer (2026-12-15, o) to Q-A:**' 'P1: yes'
  _as_v2q gap.md '**Points:**' '- **P1:** a' '- **P3:** b' -- '**Answer (2026-12-15, o) to Q-A:**' 'P1: yes' 'P2: no'
  _as_v2q noid.md '**Points:**' '- **P1:** a' '- **P2:** b' -- '**Answer (2026-12-15, o):**' 'P1: yes' 'P2: yes'
  _as_v2q nested.md '**Question:** One?' -- '**Answer (2026-12-15, Ming (owner)) to Q-A:** yes'
  _as_v2q bold.md '**Points:**' '- **P1:** a' '- **P2:** b' -- '**Answer (2026-12-15, o) to Q-A:**' '**P1:** yes' '**P2:** no'
  sed 's/$/'$'\r''/' "$d/p1.md" > "$d/crlf.md"
  { cat "$d/v1open.md"; printf '\n**Answer:** yes\n'; } > "$d/v1noparen.md"
  { cat "$d/v1open.md"; printf '\n**Answer (2026-12-15, Ming (owner)):** yes\n'; } > "$d/v1nested.md"
  _as_row() {  # <row> <file> <want, the states joined by spaces>
    got="$(bash -c '. "$1/pm-field.sh" && kit_answer_state "$2"' _ "$lib" "$d/$2" 2>&1 | tr '\t\n' ': ' | sed 's/ $//')"
    [ "$got" = "$3" ] || cf "($1) $2 read '$got', want '$3'"
  }
  _as_row open-skeleton skel.md 'P1:open P2:open'
  _as_row answered both.md 'P1:answered P2:answered'
  _as_row answered p1.md 'P1:answered P2:open'
  _as_row answered single.md 'P1:answered'
  _as_row ambiguous bare.md 'P1:ambiguous P2:ambiguous'
  _as_row ambiguous p3.md 'P1:answered P2:ambiguous'
  _as_row wrong-id wrong.md 'P1:wrong-id P2:wrong-id'
  _as_row unclosed unc2.md 'P1:open P2:open'
  _as_row unclosed v1unc.md 'P1:open'
  _as_row placeholder-v1 v1ph.md 'P1:open'
  _as_row placeholder-v1 v1ans.md 'P1:answered'
  _as_row placeholder-v1 v1ans2.md 'P1:answered'
  _as_row placeholder-v1 v1open.md 'P1:open'
  _as_row placeholder-v1 v1quoted.md 'P1:open'
  _as_row quoted-to-answer qta1.md 'P1:open'
  _as_row quoted-to-answer qta2.md 'P1:ambiguous P2:ambiguous'
  _as_row quoted-to-answer v1qta.md 'P1:open'
  _as_row quoted-id qid.md 'P1:wrong-id P2:wrong-id'
  _as_row quoted-id-v1 v1qid.md 'P1:answered'
  _as_row quoted-id-v1 v1qidf.md 'P1:answered'
  _as_row blank-point blankp.md 'P1:open P2:answered'
  _as_row crlf crlf.md 'P1:answered P2:open'
  _as_row labels dup.md 'P1:answered'
  _as_row labels gap.md 'P1:answered P3:ambiguous'
  _as_row no-id noid.md 'P1:open P2:open'
  _as_row v1-headers v1noparen.md 'P1:answered'
  _as_row v1-headers v1nested.md 'P1:answered'
  _as_row v1-headers nested.md 'P1:answered'
  _as_row bold bold.md 'P1:ambiguous P2:ambiguous'
  got="$(bash -c '. "$1/pm-field.sh" && kit_answer_state' _ "$lib" < "$d/p1.md" 2>&1 | tr '\t\n' ': ' | sed 's/ $//')"
  [ "$got" = 'P1:answered P2:open' ] || cf "(stdin) p1.md on stdin read '$got', want 'P1:answered P2:open'"
  for f in v1open.md v1ans.md v1ans2.md v1ph.md v1unc.md v1quoted.md v1qta.md v1noparen.md v1nested.md v1qid.md v1qidf.md; do
    want="$(_as_old_present "$d/$f")"
    got="$(bash -c '. "$1/pm-field.sh" && kit_answer_present "$2"' _ "$lib" "$d/$f" 2>&1)"
    [ "$got" = "$want" ] || cf "(pin-v1) kit_answer_present $f printed '$got', its old reader '$want'"
    got="$(bash -c '. "$1/pm-field.sh" && kit_answer_present' _ "$lib" < "$d/$f" 2>&1)"
    [ "$got" = "$want" ] || cf "(pin-v1) kit_answer_present on stdin, $f, printed '$got', its old reader '$want'"
  done
  [ "$(_as_old_present "$d/v1ph.md")$(_as_old_present "$d/v1unc.md")" = 11 ] || _fixture_die "${FUNCNAME[0]}: the pin's operand no longer counts a placeholder or an unclosed line, so the pin rows would not tell the two readers apart"
  for f in skel.md:'' bare.md:'' wrong.md:'' unc2.md:'' qta1.md:'' qid.md:'' noid.md:'' p1.md:1 both.md:1 single.md:1; do
    got="$(bash -c '. "$1/pm-field.sh" && kit_answer_present "$2"' _ "$lib" "$d/${f%%:*}" 2>&1)"
    [ "$got" = "${f#*:}" ] || cf "(v2-wrapper) kit_answer_present ${f%%:*} printed '$got', want '${f#*:}'"
  done
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — A v1 QUESTION THAT QUOTES A `**Question id:**` LINE STAYS v1.
# process/contracts/ask.md § 5a: a file is v2 by its own `**Question id:**` line, above its last `**To answer:**`, above its first `**Question:**` line and outside a ``` fence
# (lib/pm-field.sh's kit_question_is_v2, which kit_answer_present and qa-gate.sh's _qav_ruling_v2 both call). A v1 file whose text quotes an id line at the start of a line was read as v2,
# its answer as open, and its ruling row refused. Rows, each through the two readers that decide it (kit_answer_present prints 1 exactly when an answer is present):
#   (a) a v1 question quoting an id line in a ``` fence, answered below its own To answer: present, and not v2;
#   (b) the same, the quote at column 0 below `**Question:**`, with no fence: present, not v2;
#   (c) a v1 file with no `**Question:**` line and a fenced quote: present, not v2;
#   (d) the (a) file unanswered: nothing present (the answer is still read as v1: a quoted `**Answer` line is no answer);
#   (e) CONTROLS: a v2 file as ask.sh writes it, answered: present, v2; its skeleton: nothing present, v2; a v2 file with no `**Question:**` line: v2; a v2 file that also quotes another id below
#       `**Question:**`: v2 and its answer present (the first id is the file's).
# =============================================================================
case_a_v1_question_that_quotes_a_question_id_line_stays_v1() {
  cf_reset
  local L="a v1 question that quotes a '**Question id:**' line at the start of a line (in a fence, or below its '**Question:**') is read as v1 by kit_answer_present and _qav_ruling_v2, and a real v2 file still reads as v2"
  local lib="$REAL_SCRIPTS/lib" d got
  [ -f "$lib/pm-field.sh" ] && [ -f "$lib/qa-gate.sh" ] || { cf "scripts/lib/pm-field.sh or qa-gate.sh is not in this tree"; finish "$L"; return; }
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  printf '# Question from QA, t\n\n**Asker:** QA\n**Question:** Should it look like this?\n```\n**Question id:** Q-B\n```\n\n**To answer:** add one block at the very end of this file.\n\n**Answer (2026-12-15, owner):** yes\n' > "$d/a.md"
  printf '# Question from QA, t\n\n**Asker:** QA\n**Question:** Quoted from another:\n**Question id:** Q-B\nIs that right?\n\n**To answer:** add one block at the very end of this file.\n\n**Answer (2026-12-15, owner):** yes\n' > "$d/b.md"
  printf '# Question from QA, t\n\nShould it look like this?\n```\n**Question id:** Q-B\n```\n\n**To answer:** add one block at the very end of this file.\n\n**Answer (2026-12-15, owner):** yes\n' > "$d/c.md"
  printf '# Question from QA, t\n\n**Asker:** QA\n**Question:** Should it look like this?\n```\n**Question id:** Q-B\n```\n\n**To answer:** add one block at the very end of this file.\n' > "$d/d.md"
  printf '# Question from QA, t\n\n**Question id:** Q-A\n**Asker:** QA\n**Question:** One thing?\n\n**To answer:** fill the block below.\n\n**Answer (2026-12-15, owner) to Q-A:**\nP1: yes\n' > "$d/v2yes.md"
  printf '# Question from QA, t\n\n**Question id:** Q-A\n**Asker:** QA\n**Question:** One thing?\n\n**To answer:** fill the block below.\n\n**Answer (<YYYY-MM-DD>, <who>) to Q-A:**\nP1: <yes | no | your words>\n' > "$d/v2skel.md"
  printf '# Question from QA, t\n\n**Question id:** Q-A\n**Asker:** QA\n\n**To answer:** fill the block below.\n\n**Answer (2026-12-15, owner) to Q-A:**\nP1: yes\n' > "$d/v2noq.md"
  printf '# Question from QA, t\n\n**Question id:** Q-A\n**Asker:** QA\n**Question:** Quoted from another:\n**Question id:** Q-B\nIs that right?\n\n**To answer:** fill the block below.\n\n**Answer (2026-12-15, owner) to Q-A:**\nP1: yes\n' > "$d/v2quote.md"
  _qv_row() {  # <row> <file> <want present: 1 or ''> <want v2: yes or no>
    got="$(bash -c '. "$1/refuse.sh"; . "$1/pm-field.sh"; . "$1/qa-gate.sh"; kit_answer_present "$2"; if _qav_ruling_v2 "$2"; then echo v2; else echo v1; fi' _ "$lib" "$d/$2" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
    [ "$got" = "$3" ] || cf "($1) $2 read '$got', want '$3'"
  }
  _qv_row a a.md '1 v1'
  _qv_row b b.md '1 v1'
  _qv_row c c.md '1 v1'
  _qv_row d d.md 'v1'
  _qv_row e v2yes.md '1 v2'
  _qv_row e v2skel.md 'v2'
  _qv_row e v2noq.md '1 v2'
  _qv_row e v2quote.md '1 v2'
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — ask.sh WRITES A v2 QUESTION: ITS ID, ITS POINTS, THE CARDS PARKED ON THEM AND THE ANSWER BLOCK THE PRINCIPAL EDITS.
# process/contracts/ask.md § 5a is the format; lib/pm-field.sh's kit_answer_state is its reader, and these rows read every written file through it.
#   (a) a bare ask: `**Question id:**` is the file's stem, there is no points list, and the answer block (header naming the id, one `P1:` placeholder line) reads P1 open;
#       its To answer line says to fill the block, and that an appended block without the id is not read;
#   (b) two points with a default each, `--card A:P1 --card B:P2`: the points list, a Parks line per card with its point, both above `**Question:**`, the block's two lines; both open,
#       and after the block is filled (answer_question) both answered;
#   (c) `--card A` with two points parks on every point (no `(P<n>)`); (d) `--card A:P1` with no --point is legal;
#   (e) an id-less block appended below the block (the v1 habit) is no answer: check-board's answered-question arm does not list the file, and lists it once the block is filled;
#   (f) a channel that is one file stays v1: no id, no answer block, the old To answer line;
# and each refusal (its exit, its rule id, a Next, no file written):
#   (g) --point into a one-file channel, and --card A:P1 there: ask-points-need-directory;
#   (h) --decision with two points: ask-decision-with-points;
#   (i) a point with no default: ask-point-no-default;
#   (j) a --default before the first --point: ask-default-not-per-point;
#   (k) a point, or a point's default, holding a newline: ask-point-multiline;
#   (l) a question or a default with a line opening `**Points:**`, `- **P1:**`, `**Question id:**`, `**Parks card:**` or `# Question from`: ask-format-line-in-question; a quoted one (`> `) is asked;
#   (m) `--card A:P3` with two points, and `--card A:P2` with none: ask-card-point-unknown;
#   (n) the same card twice: ask-card-repeated;
#   (o) a point's default is written verbatim: one ending in '.', one holding a quote, a backslash and a leading dash.
# =============================================================================
case_ask_writes_a_v2_question_with_its_points_and_the_answer_block() {
  cf_reset
  make_sandbox
  local a="$SB_WORK/scripts/ask.sh" out rc qf stem st n=0 A="$SB_PREFIX-860" B="$SB_PREFIX-861" sec
  [ -x "$a" ] || _fixture_die "${FUNCNAME[0]}: scripts/ask.sh is not in the sandbox or not executable"
  _ask_fill_pm "$SB_WORK"
  seed_issue blocked "$A" parked chore "A parked card"
  seed_issue blocked "$B" parked2 chore "Another parked card"
  mkdir -p "$SB_WORK/requirements"
  printf '# DECISIONS.md\n\n## A. test bucket\n\n### D-01 — withdrawn\n\n**Ruling.** WITHDRAWN (2026-01-01).\n**Why.** Because.\n**Provenance.** 2026-01-01, no work item.\n\n---\n' > "$SB_WORK/requirements/DECISIONS.md"
  publish_sandbox
  _v2_ask() { rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$1" ./scripts/ask.sh "${@:2}" 2>&1 )" || rc=$?; qf="$(printf '%s\n' "$out" | sed -n 's/^ask.sh: question written to //p')"; }
  _v2_state() { ( . "$SB_WORK/scripts/lib/pm-field.sh"; kit_answer_state "$1" ) | tr '\t\n' ':,'; }
  _v2_nfiles() { find "$SB_WORK/dev" -type f 2>/dev/null | wc -l | tr -d ' '; }
  _v2_refused() {  # <label> <want rc> <rule> <ask args…>
    local l="$1" w="$2" r="$3" before; shift 3
    before="$(_v2_nfiles)"; [ -f "$SB_WORK/dev/questions.md" ] && before="$before:$(cksum < "$SB_WORK/dev/questions.md")"
    _v2_ask "$l" "$@"
    [ "$rc" -eq "$w" ] || cf "($l) exited $rc, want $w: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    grep -q "refusal=$r" "$SB_TMP/rec-$l"/*.tsv 2>/dev/null || cf "($l) no refusal=$r record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    case "$out" in *'Next:'*) : ;; *) cf "($l) the refusal names no Next:" ;; esac
    local after; after="$(_v2_nfiles)"; [ -f "$SB_WORK/dev/questions.md" ] && after="$after:$(cksum < "$SB_WORK/dev/questions.md")"
    [ "$after" = "$before" ] || cf "($l) a question was written by a refused ask"
  }

  # (a) a bare ask
  _v2_ask a --role Dev "How long do we keep exports?" --default "Thirty days."
  [ "$rc" -eq 0 ] && [ -f "$qf" ] || _fixture_die "${FUNCNAME[0]}: (a) the bare ask exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  stem="$(basename "$qf" .md)"
  grep -qxF "**Question id:** $stem" "$qf" || cf "(a) no '**Question id:** $stem' line: $(tr '\n' '|' < "$qf" | cut -c1-400)"
  grep -q '^\*\*Points:\*\*' "$qf" && cf "(a) a bare ask carries a points list"
  grep -qxF "**Answer (<YYYY-MM-DD>, <who>) to $stem:**" "$qf" || cf "(a) no answer block header naming the id: $(tr '\n' '|' < "$qf" | cut -c1-500)"
  [ "$(tail -1 "$qf")" = 'P1: <yes | no | your words>' ] || cf "(a) the file does not end on the P1 placeholder line: $(tail -2 "$qf" | tr '\n' '|')"
  st="$(_v2_state "$qf")"; [ "$st" = "P1:open," ] || cf "(a) kit_answer_state reads '$st', want P1 open"
  grep '^\*\*To answer:\*\*' "$qf" | grep -F 'fill the answer block' | grep -F 'an appended block without the id is not read' >/dev/null \
    || cf "(a) the To answer line does not say to fill the block and that an appended block without the id is not read: $(grep '^\*\*To answer' "$qf" | cut -c1-300)"
  answer_question "$qf" "Ninety days."
  st="$(_v2_state "$qf")"; [ "$st" = "P1:answered," ] || cf "(a) after the block is filled kit_answer_state reads '$st'"

  # (b) two points, a card on each
  _v2_ask b --role Dev "Two things about the legacy export." --point "May the export drop the legacy column?" --default "keep it" --point "Is the 30-day window final?" --default "yes" --card "$A:P1" --card "$B:P2"
  if [ "$rc" -ne 0 ] || [ ! -f "$qf" ]; then cf "(b) the two-point ask exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"; else
    grep -qxF -- '- **P1:** May the export drop the legacy column? *Default:* keep it' "$qf" && grep -qxF -- '- **P2:** Is the 30-day window final? *Default:* yes' "$qf" \
      || cf "(b) the points list is not one line per point with its default: $(tr '\n' '|' < "$qf" | cut -c1-600)"
    awk -v a="$A" -v b="$B" '/^\*\*Question:\*\*/ { q = 1 } $0 == "**Parks card:** " a " (P1)" && !q { x++ } $0 == "**Parks card:** " b " (P2)" && !q { x++ } END { exit x != 2 }' "$qf" \
      || cf "(b) the two Parks lines with their points are not both above **Question:**: $(grep -n 'Parks\|^\*\*Question:' "$qf" | tr '\n' '|')"
    tail -3 "$qf" | head -1 | grep -xF "**Answer (<YYYY-MM-DD>, <who>) to $(basename "$qf" .md):**" >/dev/null || cf "(b) the block's header is not third from the end"
    st="$(_v2_state "$qf")"; [ "$st" = "P1:open,P2:open," ] || cf "(b) kit_answer_state reads '$st', want both open"
    answer_question "$qf" "yes"
    st="$(_v2_state "$qf")"; [ "$st" = "P1:answered,P2:answered," ] || cf "(b) after the block is filled kit_answer_state reads '$st'"
  fi

  # (c) a card with no point on a two-point question; (d) a card on P1 of a bare question
  _v2_ask c --role Dev "Two?" --point "One?" --default "a" --point "Two?" --default "b" --card "$A"
  [ "$rc" -eq 0 ] && grep -qxF "**Parks card:** $A" "$qf" || cf "(c) --card $A with two points did not write a Parks line with no point (rc $rc): $(grep 'Parks' "$qf" 2>/dev/null | tr '\n' '|')"
  _v2_ask d --role Dev "One?" --default "a" --card "$A:P1"
  [ "$rc" -eq 0 ] && grep -qxF "**Parks card:** $A (P1)" "$qf" || cf "(d) --card $A:P1 with no --point was not written as '$A (P1)' (rc $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # (e) the habit-append, read by check-board's answered-question arm
  _v2_ask e --role Dev "Habit?" --default "no"
  local qe="$qf" re="dev/questions/$(basename "$qf")"
  printf '\n**Answer (2026-12-15, <owner>):** yes\n' >> "$qe"
  publish_sandbox
  sec="$(cb_run | _cb_t_section)"
  # [t] names it, with the remedy, rather than staying silent: not listed as answered, and named as a block with no id
  printf '%s\n' "$sec" | grep '⚠' | grep -F "$re" | grep -F -- '— answered' >/dev/null && cf "(e) an id-less block appended below the answer block is listed as answered: $(printf '%s' "$sec" | grep -F "$re" | cut -c1-160)"
  printf '%s\n' "$sec" | grep '⚠' | grep -F "$re" | grep -F 'names no question id' >/dev/null || cf "(e) an id-less block appended below the answer block is not named as one: $(printf '%s' "$sec" | tr '\n' '|' | cut -c1-200)"
  sed '$d' "$qe" | sed '$d' > "$qe.t" && mv "$qe.t" "$qe"; answer_question "$qe" "yes"; publish_sandbox
  sec="$(cb_run | _cb_t_section)"
  printf '%s\n' "$sec" | grep '⚠' | grep -F "$re" | grep -F -- '— answered' >/dev/null || cf "(e control) the filled block is not listed as answered: $(printf '%s' "$sec" | tr '\n' '|' | cut -c1-200)"

  # (f) a one-file channel stays v1
  _ask_pm_section 'Sam, the owner' 'dev/questions.md' > "$SB_WORK/PROJECT.md"
  _v2_ask f --role Dev "One file?" --default "a"
  if [ "$rc" -ne 0 ]; then cf "(f) the ask into a one-file channel exited $rc"; else
    grep -q '^\*\*Question id:\*\*' "$SB_WORK/dev/questions.md" && cf "(f) a one-file channel was written a question id"
    grep -q '^\*\*Answer' "$SB_WORK/dev/questions.md" && cf "(f) a one-file channel was written an answer block"
  fi
  _v2_refused g  1 ask-points-need-directory --role Dev "Two?" --point "One?" --default a --point "Two?" --default b
  _v2_refused g2 1 ask-points-need-directory --role Dev "One?" --default a --card "$A:P1"
  _ask_fill_pm "$SB_WORK"

  _v2_refused h  2 ask-decision-with-points --role Dev "Two?" --point "One?" --default a --point "Two?" --default b --decision D-01
  _v2_refused i  2 ask-point-no-default     --role Dev "Two?" --point "One?" --default a --point "Two?"
  _v2_refused j  2 ask-default-not-per-point --role Dev "Two?" --default x --point "One?" --default a --point "Two?" --default b
  _v2_refused k  2 ask-point-multiline      --role Dev "Two?" --point $'One?\nand more' --default a --point "Two?" --default b
  _v2_refused k2 2 ask-point-multiline      --role Dev "Two?" --point "One?" --default $'a\nb' --point "Two?" --default b
  _v2_refused l1 1 ask-format-line-in-question --role Dev $'Q?\n**Points:**' --default a
  _v2_refused l2 1 ask-format-line-in-question --role Dev $'Q?\n- **P1:** forged' --default a
  _v2_refused l3 1 ask-format-line-in-question --role Dev $'Q?\n**Question id:** other' --default a
  _v2_refused l4 1 ask-format-line-in-question --role Dev "Q?" --default $'a\n**Parks card:** '"$B"
  _v2_refused l6 1 ask-format-line-in-question --role Dev $'Q?\n# Question from PM, 2026-12-14T090000Z' --default a
  _v2_refused l7 1 ask-format-line-in-question --role Dev "Q?" --default $'a\n# Question from PM, 2026-12-14T090000Z'
  _v2_ask l5 --role Dev $'Q?\n> **Points:** quoted' --default a
  [ "$rc" -eq 0 ] || cf "(l5 control) a quoted **Points:** line was refused (rc $rc)"
  _v2_refused m  2 ask-card-point-unknown --role Dev "Two?" --point "One?" --default a --point "Two?" --default b --card "$A:P3"
  _v2_refused m2 2 ask-card-point-unknown --role Dev "One?" --default a --card "$A:P2"
  _v2_refused n  2 ask-card-repeated      --role Dev "Two?" --point "One?" --default a --point "Two?" --default b --card "$A" --card "$A:P1"
  local d1='keep it.' d2='-x "q" \ y'
  _v2_ask o --role Dev "Verbatim?" --point "One?" --default "$d1" --point "Two?" --default "$d2"
  [ "$rc" -eq 0 ] && grep -qxF -- "- **P1:** One? *Default:* $d1" "$qf" && grep -qxF -- "- **P2:** Two? *Default:* $d2" "$qf" \
    || cf "(o) a default was not written verbatim (rc $rc): $(grep -- '^- \*\*P' "$qf" 2>/dev/null | tr '\n' '|')"
  finish "ask.sh writes a v2 question (its id, its points with their defaults, the cards parked on them above the question, the answer block naming the id) that kit_answer_state reads open until the block is filled (a-d); an id-less block appended below it is no answer at check-board [t] (e); a one-file channel stays v1 (f); and each misuse is refused with its own rule id, a Next and nothing written (g-n); a default is written verbatim (o)"
  teardown
}

# =============================================================================
# CASE — `ask.sh --split <file>` migrates a one-file channel, or a file that holds several questions,
# to one file per question, and never loses an answer (process/contracts/ask.md § 5a; the release
# notes' Action required entry and its Verify line).
#
# Rows: (a) a one-file channel of three questions, an answer of two lines appended after the second:
# three files, one question each, no answer in any, the source untouched, the answer printed verbatim
# between its markers naming the file it follows, and the register that cites the source named;
# (b) that printed answer, attached to its file in a directory channel, is answered at [t] and a
# register line citing the new path reconciles it; (c) a file in a directory channel holding two
# questions splits into two new files there (a name the source holds takes the next suffix), the
# source untouched; (d) refusals, each writing nothing: --split with another option, a missing file,
# a file with no question, a file outside the repository; (e) the Verify line fails on a one-file
# channel and on a channel file holding two questions, and passes once neither is left.
# =============================================================================
case_ask_split_writes_one_file_per_question_and_never_loses_an_answer() {
  cf_reset
  make_sandbox
  _ask_pm_section 'Sam, the owner' 'dev/questions.md' > "$SB_WORK/PROJECT.md"
  mkdir -p "$SB_WORK/requirements"
  printf '# DECISIONS.md\n\n## A. test bucket\n\n### D-01 — an earlier ruling\n\n**Ruling.** As asked.\n**Why.** Because.\n**Provenance.** 2026-10-01, asked in dev/questions.md; no work item.\n\n---\n' > "$SB_WORK/requirements/DECISIONS.md"
  publish_sandbox
  local rc out src="$SB_WORK/dev/questions.md" sum f f2="" n
  _sp() { rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-$1" ./scripts/ask.sh "${@:2}" 2>&1 )" || rc=$?; }
  _sp q1 --role Dev "First question?" --default "A."; [ "$rc" -eq 0 ] || _fixture_die "ask.sh refused the first question: $out"
  _sp q2 --role Dev "Second question?" --default "B."; [ "$rc" -eq 0 ] || _fixture_die "ask.sh refused the second question: $out"
  printf '\n**Answer (2026-12-17, <owner>):** B, and keep it.\nA second line of the answer.\n' >> "$src"
  _sp q3 --role PM "Third question?" --default "C."; [ "$rc" -eq 0 ] || _fixture_die "ask.sh refused the third question: $out"
  [ "$(grep -c '^# Question from' "$src")" -eq 3 ] || _fixture_die "the one-file channel does not hold three questions: $(cat "$src")"
  publish_sandbox
  sum="$(cksum < "$src")"

  # (a) the split
  _sp a --split dev/questions.md
  [ "$rc" -eq 0 ] || cf "(a) --split exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  n="$(find "$SB_WORK/dev/questions" -name '*-ask.md' 2>/dev/null | wc -l | tr -d ' ')"
  [ "$n" -eq 3 ] || cf "(a) --split wrote $n file(s) in dev/questions/, want 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for f in "$SB_WORK"/dev/questions/*-ask.md; do
    [ -f "$f" ] || continue
    [ "$(grep -c '^# Question from' "$f")" -eq 1 ] || cf "(a) ${f##*/} does not hold exactly one question: $(tr '\n' '|' < "$f" | cut -c1-200)"
    grep -q '^\*\*Answer' "$f" && cf "(a) ${f##*/} carries an answer; --split places none: $(grep '^\*\*Answer' "$f")"
    grep -q '^\*\*Question id:\*\*' "$f" && cf "(a) ${f##*/} was given an id; a split file stays v1 as written"
    grep -qF 'Second question?' "$f" && f2="$f"
  done
  for t in 'First question?' 'Second question?' 'Third question?'; do
    [ "$(cat "$SB_WORK"/dev/questions/*-ask.md 2>/dev/null | grep -cF "$t")" -eq 1 ] || cf "(a) '$t' is not in exactly one split file"
  done
  [ "$(cksum < "$src")" = "$sum" ] || cf "(a) --split changed the source file"
  local ext want
  want="$(printf '**Answer (2026-12-17, <owner>):** B, and keep it.\nA second line of the answer.')"
  ext="$(printf '%s\n' "$out" | awk '/^--- answer 1: / { f = 1; next } /^--- end of answer 1 ---$/ { exit } f')"
  [ "$ext" = "$want" ] || cf "(a) the answer is not printed verbatim between its markers: got '$(printf '%s' "$ext" | tr '\n' '|')', want '$(printf '%s' "$want" | tr '\n' '|')'"
  [ -n "$f2" ] && printf '%s\n' "$out" | grep -F -- '--- answer 1: ' | grep -F "dev/questions/${f2##*/}" >/dev/null \
    || cf "(a) the answer's marker does not name the file it follows (dev/questions/${f2##*/}): $(printf '%s\n' "$out" | grep -F -- '--- answer')"
  printf '%s\n' "$out" | grep -F 'requirements/DECISIONS.md' | grep -F 'dev/questions.md' >/dev/null \
    || cf "(a) the register line that cites the source is not named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (b) the printed answer attached to its file: answered, then reconciled by a citation of the new path
  local r2 sec
  if [ -z "$f2" ]; then cf "(b) no split file holds the second question, so no answer can be attached"; mkdir -p "$SB_WORK/dev/questions"; f2="$SB_WORK/dev/questions/none-ask.md"; : > "$f2"; fi
  r2="dev/questions/${f2##*/}"
  printf '\n%s\n' "$ext" >> "$f2"
  _ask_fill_pm "$SB_WORK"; git -C "$SB_WORK" rm -q dev/questions.md >/dev/null 2>&1
  publish_sandbox
  [ "$( ( . "$SB_WORK/scripts/lib/pm-field.sh"; kit_answer_state "$f2" ) | tr '\t\n' ':,')" = "P1:answered," ] || cf "(b) the attached answer does not read answered: $( ( . "$SB_WORK/scripts/lib/pm-field.sh"; kit_answer_state "$f2" ) | tr '\t\n' ':,')"
  sec="$(cb_run | _cb_t_section)"
  printf '%s\n' "$sec" | grep '⚠' | grep -F "$r2 — " | grep -F 'answered' >/dev/null || cf "(b) [t] does not list the attached answer: $sec"
  printf '\n### D-02 — the second question\n\n**Ruling.** B, and keep it.\n**Why.** The answer.\n**Provenance.** 2026-12-17, the answer in %s; no work item.\n\n---\n' "$r2" >> "$SB_WORK/requirements/DECISIONS.md"
  publish_sandbox
  sec="$(cb_run | _cb_t_section)"
  printf '%s\n' "$sec" | grep '⚠' | grep -F "$r2" >/dev/null && cf "(b) a register line citing $r2 did not reconcile it: $sec"

  # (c) a file in a directory channel holding two questions
  local m="dev/questions/2026-10-01T000000Z-Dev-ask.md" msum
  printf '# Question from Dev, 2026-10-01T000000Z\n\n**Asker:** Dev\n**Question:** Old one?\n\n**To answer:** add one block at the very end of this file.\n\n# Question from PM, 2026-10-01T000000Z\n\n**Asker:** PM\n**Question:** Old two?\n\n**To answer:** add one block at the very end of this file.\n' > "$SB_WORK/$m"
  publish_sandbox; msum="$(cksum < "$SB_WORK/$m")"
  _sp c --split "$m"
  [ "$rc" -eq 0 ] || cf "(c) --split of a two-question file exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -f "$SB_WORK/dev/questions/2026-10-01T000000Z-Dev-2-ask.md" ] && grep -qF 'Old one?' "$SB_WORK/dev/questions/2026-10-01T000000Z-Dev-2-ask.md" \
    || cf "(c) the first question did not take the next suffix beside its source: $(ls "$SB_WORK/dev/questions" | tr '\n' ' ')"
  [ -f "$SB_WORK/dev/questions/2026-10-01T000000Z-PM-ask.md" ] && grep -qF 'Old two?' "$SB_WORK/dev/questions/2026-10-01T000000Z-PM-ask.md" \
    || cf "(c) the second question was not written to its own file: $(ls "$SB_WORK/dev/questions" | tr '\n' ' ')"
  [ "$(cksum < "$SB_WORK/$m")" = "$msum" ] || cf "(c) --split changed its source"

  # (d) refusals, each writing nothing
  local before
  _spr() {  # <label> <want rc> <rule> <args…>
    local l="$1" w="$2" r="$3"; shift 3
    before="$(find "$SB_WORK/dev" -type f | sort | cksum)"
    _sp "$l" "$@"
    [ "$rc" -eq "$w" ] || cf "($l) exited $rc, want $w: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    grep -q "refusal=$r" "$SB_TMP/rec-$l"/*.tsv 2>/dev/null || cf "($l) no refusal=$r record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$out" | grep '^Next:' >/dev/null || cf "($l) the refusal names no Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    [ "$(find "$SB_WORK/dev" -type f | sort | cksum)" = "$before" ] || cf "($l) the refusal wrote a file"
  }
  _spr d1 2 ask-split-alone --split "$m" --role Dev
  _spr d2 1 ask-split-no-file --split dev/nothing-here.md
  printf '# Notes\n\nNo question here.\n' > "$SB_WORK/dev/notes.md"
  _spr d3 1 ask-split-no-question --split dev/notes.md
  printf '# Question from Dev, 2026-10-01T000000Z\n\n**Question:** Outside?\n' > "$SB_TMP/outside.md"
  _spr d4 1 ask-split-outside --split "$SB_TMP/outside.md"
  rm -f "$SB_WORK/dev/notes.md"

  # (e) the Verify line of the release notes' Action required entry
  # read from the notes, or from the history once a cut has rolled the release there; a tree with neither has no row (e)
  local vl nf
  nf="$(notes_files)"
  vl="$(while IFS= read -r f; do [ -n "$f" ] && cat "$f"; done <<NF_EOF | awk '/ask\.sh --split/ { f = 1 } f && /^  Verify: / { sub(/^  Verify: /, ""); print; exit }'
$nf
NF_EOF
)"
  [ -z "$nf" ] || [ -n "$vl" ] || cf "(e) the release notes carry no Verify line after an entry naming ask.sh --split"
  if [ -n "$vl" ]; then
    ( cd "$SB_WORK" && bash -c "$vl" ) >/dev/null 2>&1 && cf "(e) the Verify line passes with a channel file holding two questions ($m)"
    git -C "$SB_WORK" rm -q "$m" >/dev/null 2>&1
    ( cd "$SB_WORK" && bash -c "$vl" ) >/dev/null 2>&1 || cf "(e) the Verify line fails on a directory channel of one question per file: $( cd "$SB_WORK" && bash -c "$vl" 2>&1 | tail -2)"
    _ask_pm_section 'Sam, the owner' 'dev/questions.md' > "$SB_WORK/PROJECT.md"
    ( cd "$SB_WORK" && bash -c "$vl" ) >/dev/null 2>&1 && cf "(e) the Verify line passes with a one-file channel declared"
    _ask_fill_pm "$SB_WORK"
  fi

  finish "ask.sh --split writes one v1 file per question of a one-file channel or a several-question file, places no answer, leaves its source untouched, prints each answer verbatim naming the file it follows and names a register line citing the source (a); that answer, attached, is answered at [t] and reconciled by a citation of the new path (b); a directory-channel file splits beside itself (c); misuse is refused with a Next and nothing written (d); and the Verify line fails while a one-file channel or a several-question file is left (e)"
  teardown
}
