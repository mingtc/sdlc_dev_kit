# KIT-CLASS: MIXED — self-test harness, remaining-nits cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/rest-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects in the arguments the kit validates and in two instruments: a value tested line by line, a
# gate command's characters, the cold-signal scan's first report on an adopted tree, and the verify.sh header.
# =============================================================================

# =============================================================================
# CASE — A PREFIX, A ROLE LIST, A CARD ID AND A VERSION ARE TESTED AS A WHOLE STRING.
# `grep` reads line by line, so a value with ONE matching line passed a `printf '%s' "$v" | grep -qE '^…$'` test: a
# `--prefix` of `SBX<newline>x` was accepted, and a card id or a version followed by a second line was read as the
# first line alone. Each site now refuses a value that holds a newline.
#   (a) kit-init.sh refuses a --prefix, a --prd-prefix and a --roles value holding a newline, writing nothing;
#   (b) read-verdict.sh refuses a card id holding a newline with its usage error (exit 2);
#   (c) release.sh refuses a version holding a newline as "not an X.Y.Z semver".
# =============================================================================
case_a_prefix_a_roles_list_a_card_id_and_a_version_are_tested_as_a_whole_string() {
  cf_reset
  local L="kit-init.sh refuses a --prefix, --prd-prefix or --roles value holding a newline, read-verdict.sh a card id, and release.sh a version, each by the whole value"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local row before out rc
  local -a args
  for row in prefix prd-prefix roles; do
    kit_init_sandbox
    publish_sandbox
    before="$(git -C "$SB_WORK" rev-parse HEAD)"
    case "$row" in
      prefix)     args=(--prefix $'SBX\nabc' --trunk "$SB_TRUNK") ;;
      prd-prefix) args=(--prefix SBX --prd-prefix $'PRD\nabc' --trunk "$SB_TRUNK") ;;
      roles)      args=(--prefix SBX --roles $'Dev\nabc' --trunk "$SB_TRUNK") ;;
    esac
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" "${args[@]}" 2>&1)" || rc=$?
    [ "$rc" -ne 0 ] || cf "(a) --$row with a newline in its value: kit-init completed"
    printf '%s\n' "$out" | grep -F -e "--$row" >/dev/null || cf "(a) --$row with a newline in its value: the refusal does not name the option, so it was refused for another reason: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(a) --$row with a newline in its value: HEAD moved"
    teardown
  done
  make_sandbox
  publish_sandbox   # a confirmed trunk: without it these scripts stop at the trunk warning, before they read their argument
  if [ -f "$SB_WORK/scripts/read-verdict.sh" ]; then
    rc=0; out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh $'SBX-001\nzz' 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "(b) a card id holding a newline: read-verdict.sh exited $rc, not the usage error 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  fi
  if [ -f "$SB_WORK/scripts/release.sh" ]; then
    rc=0; out="$( cd "$SB_WORK" && ./scripts/release.sh $'1.2.3\nzz' 2>&1 )" || rc=$?
    printf '%s\n' "$out" | grep -F 'not an X.Y.Z semver' >/dev/null || cf "(c) a version holding a newline was not refused as not X.Y.Z: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  fi
  teardown
  finish "$L"
}

# =============================================================================
# CASE — THE COLD-SIGNAL SCAN'S FIRST REPORT ON AN ADOPTED TREE IS NOT THE KIT'S OWN MACHINERY.
# The default exclusions named a project's source, tests and build, but not the kit's own `scripts/test/` or `modules/`, so
# on day 15 of an adopted tree the first report listed sixty-odd files of the kit's self-test and its modules. Both are
# excluded by default now; `--no-excludes` still walks them, so nothing is hidden.
#   (a) a committed, cold, uncited file under scripts/test/ and under modules/ is not reported by default;
#   (b) control: a file of the project's own (docs/) is reported, and both kit files are reported with --no-excludes.
# =============================================================================
case_the_cold_signal_scan_leaves_the_kits_own_test_tree_and_modules_out_by_default() {
  cf_reset
  local L="cold_signal.py leaves scripts/test/ and modules/ out of its default walk, still reports a project's own cold file, and walks both with --no-excludes"
  if ! command -v python3 >/dev/null 2>&1; then skp "$L" "python3 absent: the instruments are advisory and Python is their declared carve-out"; return; fi
  make_sandbox
  local cs="$SB_WORK/scripts/hygiene/cold_signal.py" out all
  if [ ! -f "$cs" ]; then skp "$L" "scripts/hygiene/cold_signal.py absent"; teardown; return; fi
  mkdir -p "$SB_WORK/scripts/test" "$SB_WORK/modules/probe-mod" "$SB_WORK/docs"
  printf 'a kit self-test note nobody cites\n' > "$SB_WORK/scripts/test/zzprobe-note.md"
  printf 'a module readme nobody cites\n' > "$SB_WORK/modules/probe-mod/zzprobe-readme.md"
  printf 'a project note nobody cites\n' > "$SB_WORK/docs/zzprobe-own.md"
  publish_sandbox
  out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$cs" --root "$SB_WORK" --days 0 --limit 0 2>&1 )"
  all="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$cs" --root "$SB_WORK" --days 0 --limit 0 --no-excludes 2>&1 )"
  printf '%s\n' "$all" | grep -F 'docs/zzprobe-own.md' >/dev/null || _fixture_die "case_the_cold_signal_scan_leaves_the_kits_own_test_tree_and_modules_out_by_default: the un-excluded walk did not report the project's own probe file, so this fixture has no subject: $(printf '%s' "$all" | tail -4 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$all" | grep -F 'scripts/test/zzprobe-note.md' >/dev/null || cf "(b) control: --no-excludes did not walk scripts/test/"
  printf '%s\n' "$all" | grep -F 'modules/probe-mod/zzprobe-readme.md' >/dev/null || cf "(b) control: --no-excludes did not walk modules/"
  printf '%s\n' "$out" | grep -F 'docs/zzprobe-own.md' >/dev/null || cf "(b) control: the default walk did not report the project's own cold file"
  printf '%s\n' "$out" | grep -F 'scripts/test/zzprobe-note.md' >/dev/null && cf "(a) the default walk reported a file under scripts/test/"
  printf '%s\n' "$out" | grep -F 'modules/probe-mod/zzprobe-readme.md' >/dev/null && cf "(a) the default walk reported a file under modules/"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — verify.sh's HEADER SAYS WHAT --scope REFUSES AND WHAT IT ONLY NOTES.
# The header read as if `--scope` required a declared GUARD_SET. An empty one prints a NOTE that the run has no
# cross-cutting floor and runs; only a missing `select` gate refuses (exit 2).
#   (a) the header says an EMPTY GUARD_SET does not refuse;  (b) the NOTE the header points at is still printed by the script.
# =============================================================================
case_the_verify_header_says_an_empty_guard_set_runs_with_a_note() {
  cf_reset
  local L="verify.sh's header says an empty GUARD_SET is noted and not refused, and the script still prints that note"
  local v="$REAL_SCRIPTS/verify.sh"
  if [ ! -f "$v" ]; then skp "$L" "scripts/verify.sh absent"; return; fi
  sed -n '1,45p' "$v" | grep -F 'EMPTY GUARD_SET' >/dev/null || cf "(a) the header does not say what an EMPTY GUARD_SET does"
  grep -F 'NO cross-cutting floor' "$v" >/dev/null || cf "(b) the NOTE the header names is not in the script"
  finish "$L"
}

# =============================================================================
# CASE — verify.sh AND kit-init.sh REFUSE THE SAME CHARACTERS IN A GATE COMMAND, QUOTES INCLUDED.
# verify.sh runs a command as plain words, so a quote is a literal character: `printf %s "a b"` printed `"ab"`. It refused
# `& ; < > ( ) $ ` \` and let a quote through, while kit-init refused `"` (and `|`) and let `'` through. Both now refuse both
# quotes, with the same naming of shell syntax.
#   (a) verify.sh refuses a declared gate carrying `"`, and one carrying `'`, with the shell-syntax refusal (exit 2); a `;` control still does;
#   (b) kit-init.sh refuses a --gate-command carrying `'`, writing nothing.
# =============================================================================
case_verify_and_kit_init_refuse_the_same_characters_in_a_gate_command() {
  cf_reset
  local L="verify.sh refuses a gate command carrying a double or a single quote, as it does a semicolon, and kit-init.sh refuses a single quote too"
  if [ ! -f "$REAL_SCRIPTS/verify.sh" ]; then skp "$L" "scripts/verify.sh absent"; return; fi
  local row body out rc before
  for row in 'semicolon:echo a;b' 'double-quote:printf %s \"a b\"' "single-quote:echo 'a b'"; do
    body="${row#*:}"
    make_sandbox
    _declare_gate "q|core|$body"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh --quick 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "(a) ${row%%:*}: verify.sh exited $rc, not 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$out" | grep 'shell syntax' >/dev/null || cf "(a) ${row%%:*}: the refusal did not name shell syntax"
    teardown
  done
  if has_kit_init && has_issue_template; then
    kit_init_sandbox
    publish_sandbox
    before="$(git -C "$SB_WORK" rev-parse HEAD)"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "echo 'a b'" 2>&1)" || rc=$?
    [ "$rc" -ne 0 ] || cf "(b) kit-init.sh accepted a --gate-command carrying a single quote"
    printf '%s\n' "$out" | grep 'shell syntax' >/dev/null || cf "(b) the refusal of a single quote does not name shell syntax, so it was refused for another reason: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(b) HEAD moved during the refusal"
    teardown
  fi
  finish "$L"
}

# =============================================================================
# CASE — THE ACTION-REQUIRED ITEM FOR THE QUOTE REFUSAL CARRIES A Verify: LINE THAT READS THE GATES AS verify.sh READS THEM.
# verify.sh now exits 2 on a gate whose command carries a quote, so a project already running the kit has to act, and the
# release notes say so under Action required with a check the upgrade runs in the adopter's tree. The check reads the GATES
# array through the variable verify.sh reads (the array text is evaluated by bash itself), not with a grep a comment line
# could fool. It exits 0 on a tree whose gates hold no quote and nonzero on a tree that holds one.
#   (a) the item has a Verify: line (under Action required, the only place the gate runs one);
#   (b) as shipped, in a sandbox copy of the day-one verify.sh: exit 0;  (c) a plain declared gate: exit 0;
#   (d) a comment line inside the array that mentions a quote does not trip it: exit 0;
#   (e) a gate carrying a double quote, and a gate carrying a single quote: nonzero.
# =============================================================================
case_the_quote_refusal_verify_line_exits_by_the_gates_it_reads() {
  cf_reset
  local L="the Action required item for the quote refusal has a Verify: line that exits 0 on a day-one table, a plain gate and a comment holding a quote, and nonzero on a gate carrying either quote"
  local notes="$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" line row body rc
  if [ ! -f "$notes" ]; then skp "$L" "process/KIT-RELEASE-NOTES.md absent"; return; fi
  line="$(awk '/^## \[Unreleased\]/ { u = 1; next } /^## \[/ { u = 0 } u && /^### / { act = ($0 == "### Action required") } u && act && /^- \*\*`verify.sh` refuses a gate command that carries a quote/ { f = 1; next } f && /^- / { f = 0 } f && /^[[:space:]]+Verify:[[:space:]]/ { sub(/^[[:space:]]+Verify:[[:space:]]+/, ""); print; exit }' "$notes")"
  if [ -z "$line" ]; then
    cf "(a) no Verify: line under the Action required item that says verify.sh refuses a gate command carrying a quote"
    finish "$L"; return
  fi
  make_sandbox
  [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
  rc=0; ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the day-one verify.sh: the Verify: line exited $rc, not 0"
  for row in 'plain:plain|core|/bin/echo plain-gate' 'comment:' 'double:q|core|printf %s \"a b\"' "single:q|core|echo 'a b'"; do
    teardown; make_sandbox
    case "${row%%:*}" in
      comment)
        awk '{ print } /^GATES=\($/ { print "  # a \"quoted\" word, and an apostrophe: it'"'"'s only a comment" }' "$SB_WORK/scripts/verify.sh" > "$SB_TMP/verify.new" \
          && cat "$SB_TMP/verify.new" > "$SB_WORK/scripts/verify.sh"
        _declare_gate 'plain|core|/bin/echo plain-gate' ;;
      *) _declare_gate "${row#*:}" ;;
    esac
    rc=0; ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
    case "${row%%:*}" in
      plain|comment) [ "$rc" -eq 0 ] || cf "(c/d) ${row%%:*}: the Verify: line exited $rc, not 0" ;;
      double|single) [ "$rc" -ne 0 ] || cf "(e) ${row%%:*}: the Verify: line exited 0 on a gate carrying that quote" ;;
    esac
  done
  finish "$L"
  teardown
}
