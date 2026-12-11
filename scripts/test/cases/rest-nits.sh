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
# on an adopted tree the first report listed the kit's own self-test and modules. Both are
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
#   (a) the header says an EMPTY GUARD_SET does not refuse;  (b) a scoped run with a `select` gate and the shipped empty GUARD_SET is
#   driven: it exits 0 and prints the NOTE, so the sentence the header says is the behaviour and not a string in the source.
# =============================================================================
case_the_verify_header_says_an_empty_guard_set_runs_with_a_note() {
  cf_reset
  local L="the first 45 lines of the project's scripts/verify.sh name an EMPTY GUARD_SET, and a scoped run with a select gate and an empty GUARD_SET exits 0 and prints the NOTE that it has no cross-cutting floor"
  local v="$REAL_SCRIPTS/verify.sh" out rc
  if [ ! -f "$v" ]; then skp "$L" "scripts/verify.sh absent"; return; fi
  if ! sed -n '1,45p' "$v" | grep -F 'KIT-DISPOSITION' >/dev/null; then skp "$L" "the project's own scripts/verify.sh has no kit disposition line in its header: it is the project's file now, and its header is not the shipped one"; return; fi
  sed -n '1,45p' "$v" | grep -F 'EMPTY GUARD_SET' >/dev/null || cf "(a) the header does not say what an EMPTY GUARD_SET does"
  make_sandbox
  _declare_gate 'sandbox gate|select|/bin/echo sandbox-gate-green'
  rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh --scope some/item 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a scoped run with an empty GUARD_SET exited $rc, not 0 — the header says it does not refuse: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'NO cross-cutting floor' >/dev/null || cf "(b) the scoped run did not print the NOTE that it has no cross-cutting floor: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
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
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "echo it's" 2>&1)" || rc=$?
    printf '%s\n' "$out" | grep -F -e "--gate-command echo\\ it\\'s contains shell syntax" >/dev/null || cf "(c) the refusal does not print the value as a shell would read it back (echo\\ it\\'s): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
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
  line="$(notes_verify_line '- **`verify.sh` refuses a gate command that carries a quote')"
  if [ -z "$line" ]; then
    cf "(a) no Verify: line under the Action required item that says verify.sh refuses a gate command carrying a quote"
    finish "$L"; return
  fi
  make_sandbox
  [ -f "$SB_WORK/scripts/verify.sh" ] || { skp "$L" "scripts/verify.sh absent"; teardown; return; }
  rc=0; ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the day-one verify.sh: the Verify: line exited $rc, not 0"
  # (f) the other layouts verify.sh reads: a one-line table, a table opened with a trailing comment, GATES+= blocks, and a file with no column-0 `)`
  local lay
  for lay in 'oneline:1' 'trailing:1' 'plusequals:1' 'unterminated:0' 'oneline-clean:0'; do
    teardown; make_sandbox
    case "${lay%%:*}" in
      oneline)       printf 'GATES=( "t|core|echo \\"x\\"" )\nGUARD_SET=(\n  "x"\n)\n' > "$SB_WORK/scripts/verify.sh" ;;
      trailing)      printf 'GATES=( # the table\n  "t|core|echo \\"x\\""\n)\n' > "$SB_WORK/scripts/verify.sh" ;;
      plusequals)    printf 'GATES=(\n  "a|core|/bin/echo a"\n)\nGATES+=(\n  "t|core|echo \\"x\\""\n)\n' > "$SB_WORK/scripts/verify.sh" ;;
      unterminated)  printf 'GATES=(\n  "a|core|/bin/echo a"\n' > "$SB_WORK/scripts/verify.sh" ;;
      oneline-clean) printf 'GATES=( "t|core|/bin/echo x" )\n' > "$SB_WORK/scripts/verify.sh" ;;
    esac
    rc=0; ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
    if [ "${lay##*:}" = 1 ]; then [ "$rc" -ne 0 ] || cf "(f) ${lay%%:*}: the Verify line exited 0 on a quoted gate in that layout"
    else [ "$rc" -eq 0 ] || cf "(f) ${lay%%:*}: the Verify line exited $rc, not 0 (a table it cannot read, or one with no quote, is not a finding)"; fi
  done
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

# =============================================================================
# CASE — AN OLDER HOOK BESIDE THE NEW READER STILL REFUSES A TOOL'S TRAILER, AND THE DRIFT REPORT SAYS IT IS DEGRADED.
# commit-msg is the project's (it is edited to add a marker) and lib/attrib-trailer.sh is the kit's, so an upgrade can put the new
# reader beside a hook that has no TOOL_NAME_WORDS line, and that hook's own guard checks only the wordings. The reader returned
# nothing then, and rule (2) was off until the hook was merged. It now fails closed: with the words unreadable, a name holding a
# marker is a tool's whatever its other words are (so `Claude Monet` is refused too, in that degraded state, and that is a refusal).
#   (a) such a hook refuses `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (exit 1) and a plain `Claude Monet`;
#   (b) it still accepts a trailer with no marker in it;  (c) check-board arm [h] says it is degraded.
# =============================================================================
case_an_older_hook_beside_the_new_reader_still_refuses_a_tool_trailer() {
  cf_reset
  local L="a commit-msg without TOOL_NAME_WORDS beside the new attrib-trailer.sh refuses a tool's trailer (and, degraded, any name holding a marker), accepts one with no marker, and check-board [h] says it is degraded"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" role rc out
  if [ ! -x "$hook" ] || ! command -v perl >/dev/null 2>&1; then skp "$L" "commit-msg or perl absent"; teardown; return; fi
  # THE CANONICAL EXPRESSION, byte-identical to lib/role-set.sh's _kit_role_base. FALLBACK POLICY HERE: _fixture_die (the role builds the message
  # under test, so an unreadable hook leaves nothing to assert).
  role="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$hook" | head -1)"; role="${role%%|*}"
  [ -n "$role" ] || _fixture_die "case_an_older_hook_beside_the_new_reader_still_refuses_a_tool_trailer: could not derive a role from the hook's ROLE_PREFIXES"
  perl -0pi -e 's/ \\\n\s*&& \[ "\$\(kit_tool_name_words "\$ATTRIB_ROOT"\)" = "\$TOOL_NAME_WORDS" \]; then/; then/; s/^TOOL_NAME_WORDS=.*\n//m' "$hook"
  grep -E '^TOOL_NAME_WORDS=|kit_tool_name_words' "$hook" >/dev/null && _fixture_die "case_an_older_hook_beside_the_new_reader_still_refuses_a_tool_trailer: could not strip the TOOL_NAME_WORDS declaration and its guard from the sandbox's hook, so there is no older hook to test"
  _hn_run() { printf '[%s] x\n\n%s\n' "$role" "$1" > "$SB_TMP/hn-old.txt"; rc=0; out="$( env -u MSG_OK "$hook" "$SB_TMP/hn-old.txt" 2>&1 )" || rc=$?; }
  _hn_run "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
  [ "$rc" -eq 1 ] || cf "(a) the older hook accepted a tool's trailer beside the new reader (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  _hn_run "Co-Authored-By: Claude Monet <monet@example.com>"
  [ "$rc" -eq 1 ] || cf "(a) degraded, a name holding a marker was accepted (exit $rc): the reader did not fail closed"
  _hn_run "Co-Authored-By: Jane Doe <jane@example.com>"
  [ "$rc" -eq 0 ] || cf "(b) a trailer with no marker in it was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "init" >/dev/null 2>&1; publish_sandbox
  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F '[h] generated-trailer scan' | grep -F 'DEGRADED' >/dev/null || cf "(c) check-board [h] does not say it is degraded when the hook declares no TOOL_NAME_WORDS: $(printf '%s' "$out" | grep -F '[h]' | head -2 | cut -c1-240)"
  finish "$L"
  teardown
}
