# KIT-CLASS: MIXED — self-test harness, portability cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/portability.sh — sourced by scripts/test/run.sh, never run on its own.
# One class: a shipped program means something different on another platform than on the one it was
# written on. A bash 3.2 pattern range that matches capitals under a UTF-8 locale, a checkout whose
# line endings a git setting rewrites, and an awk that reads `{4}` as the text `{4}`.
# =============================================================================

# _pt_utf8_locale — prints the name `locale -a` gave for an installed UTF-8 locale with a collation (en_US first), or nothing. glibc spells it `en_US.utf8`, macOS `en_US.UTF-8`:
# a name matches under either spelling and any case, and is printed as listed.
_pt_utf8_locale() {
  local want l low avail
  avail="$(locale -a 2>/dev/null)" || true
  for want in en_us en_gb c; do
    while IFS= read -r l; do
      low="$(printf '%s' "$l" | LC_ALL=C tr 'A-Z' 'a-z')"
      case "$low" in "$want.utf-8"|"$want.utf8") printf '%s' "$l"; return 0 ;; esac
    done <<< "$avail"
  done
  return 1
}

# =============================================================================
# CASE — THE UTF-8 LOCALE PROBE FINDS A LOCALE UNDER EITHER SPELLING `locale -a` USES. glibc lists `en_US.utf8` and `C.utf8`, macOS lists `en_US.UTF-8`; a probe that
# matched one spelling skipped the validators' case on every glibc host with "no UTF-8 locale is installed" while one was. It returns the name `locale -a` gave, en_US first.
#   (a) a glibc list (`C`, `C.utf8`, `en_US.utf8`, `POSIX`) gives `en_US.utf8`; a macOS list (`en_US.UTF-8`) gives `en_US.UTF-8`;
#   (b) a list with only `C.utf8` gives it, and one with en_GB and C gives en_GB; (c) a list with no UTF-8 locale gives nothing and returns 1.
# =============================================================================
case_the_utf_8_locale_probe_finds_a_locale_under_either_spelling_locale_a_uses() {
  cf_reset
  local L="the UTF-8 locale probe returns the name locale -a gave for en_US, en_GB or C, whether it is spelled .UTF-8 or .utf8, en_US first, and nothing, with status 1, where none is installed"
  local got rc
  got="$( locale() { printf 'C\nC.utf8\nen_US.utf8\nPOSIX\n'; }; _pt_utf8_locale )" || true
  [ "$got" = "en_US.utf8" ] || cf "(a) a glibc list gave '$got', want en_US.utf8"
  got="$( locale() { printf 'C\nen_US.UTF-8\nPOSIX\n'; }; _pt_utf8_locale )" || true
  [ "$got" = "en_US.UTF-8" ] || cf "(a) a macOS list gave '$got', want en_US.UTF-8"
  got="$( locale() { printf 'C\nC.utf8\nPOSIX\n'; }; _pt_utf8_locale )" || true
  [ "$got" = "C.utf8" ] || cf "(b) a list with only C.utf8 gave '$got', want C.utf8"
  got="$( locale() { printf 'C\nC.UTF-8\nen_GB.utf8\nPOSIX\n'; }; _pt_utf8_locale )" || true
  [ "$got" = "en_GB.utf8" ] || cf "(b) a list with en_GB and C gave '$got', want en_GB.utf8"
  rc=0; got="$( locale() { printf 'C\nPOSIX\nfr_FR.ISO8859-1\n'; }; _pt_utf8_locale )" || rc=$?
  { [ -z "$got" ] && [ "$rc" -eq 1 ]; } || cf "(c) a list with no UTF-8 locale gave '$got' with status $rc, want nothing and 1"
  finish "$L"
}

# =============================================================================
# CASE — THE LOWERCASE-NAME VALIDATORS REFUSE A CAPITAL UNDER A UTF-8 LOCALE. Under bash 3.2 with a UTF-8
# locale `case A in [a-z])` matches, so a name or an id spelled with a capital passed each validator. The
# shipped self-test was red on stock macOS for that reason alone. A name is lowercase letters, digits and
# `-`, starting with a letter; each predicate is run in a fresh shell under the locale.
# Rows: a lowercase name is accepted and a capital anywhere is refused, for the module-name predicate, the
# marker-block predicate and the rule-id check in kit_refuse, and a placeholder test that begins at a capital is not one.
# =============================================================================
case_the_lowercase_name_validators_refuse_a_capital_under_a_utf_8_locale() {
  cf_reset
  local L="the module-name, marker-block and rule-id validators accept a lowercase name and refuse a capital anywhere in it, and a placeholder that begins at a capital is not one, each in a fresh shell under an installed UTF-8 locale"
  local loc; loc="$(_pt_utf8_locale)" || { skp "$L" "no en_US, en_GB or C UTF-8 locale is installed (locale -a lists none), so the shell below could not run under one"; return; }
  local lib="$REAL_SCRIPTS/lib" out rc n
  # (0) THE FIXTURE BITES: under bash >= 4.3, or C.UTF-8, `[a-z]` never matches a capital, so every row below passes whatever the
  # validators do. The case runs only where a capital matches, and says so where it does not.
  out="$(LC_ALL="$loc" LANG="$loc" bash -c 'case A in [a-z]) echo MATCH ;; esac' 2>&1)"
  [ "$out" = MATCH ] || { skp "$L" "[a-z] does not match a capital under $loc in this bash ($BASH_VERSION), so the rows below could not fail whatever the validators do"; return; }
  for n in Foo fOO foo-Bar a-B; do
    rc=0; out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/modules.sh" 2>/dev/null; _kit_mod_name_ok "$2" && echo ACCEPTED' _ "$lib" "$n" 2>&1)" || rc=$?
    [[ "$out" != *ACCEPTED* ]] || cf "(a) _kit_mod_name_ok accepted '$n' under $loc"
    rc=0; out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/marker-block.sh" 2>/dev/null; _kit_mb_valid "$2" && echo ACCEPTED' _ "$lib" "$n" 2>&1)" || rc=$?
    [[ "$out" != *ACCEPTED* ]] || cf "(b) _kit_mb_valid accepted '$n' under $loc"
    rc=0; out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/refuse.sh" 2>/dev/null; kit_refuse 1 "$2" "Error: x" "Next: y"' _ "$lib" "$n" 2>&1)" || rc=$?
    [[ "$out" == *"not kebab-case"* ]] || cf "(d) kit_refuse took the rule id '$n' under $loc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done
  # (c) the placeholder test starts at the first letter: <Foo> is not a placeholder, <foo> is.
  for n in Foo FOO Zed; do
    out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/pm-field.sh" 2>/dev/null; kit_pm_blank "<$2>" && echo BLANK' _ "$lib" "$n" 2>&1)"
    [[ "$out" != *BLANK* ]] || cf "(c) kit_pm_blank read '<$n>' as a placeholder under $loc"
  done
  # (e) controls: a lowercase name is accepted by each, so a predicate that refuses everything fails here.
  out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/modules.sh" 2>/dev/null; _kit_mod_name_ok foo-2 && echo ACCEPTED' _ "$lib" 2>&1)"
  [[ "$out" == *ACCEPTED* ]] || cf "(e) control: _kit_mod_name_ok refused 'foo-2' under $loc"
  out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/marker-block.sh" 2>/dev/null; _kit_mb_valid foo-2 && echo ACCEPTED' _ "$lib" 2>&1)"
  [[ "$out" == *ACCEPTED* ]] || cf "(e) control: _kit_mb_valid refused 'foo-2' under $loc"
  out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/pm-field.sh" 2>/dev/null; kit_pm_blank "<foo>" && echo BLANK' _ "$lib" 2>&1)"
  [[ "$out" == *BLANK* ]] || cf "(e) control: kit_pm_blank did not read '<foo>' as a placeholder under $loc"
  out="$(LC_ALL="$loc" LANG="$loc" bash -c '. "$1/refuse.sh" 2>/dev/null; kit_refuse 1 foo-bar "Error: x" "Next: y"' _ "$lib" 2>&1)"
  [[ "$out" != *"not kebab-case"* ]] || cf "(e) control: kit_refuse refused the rule id 'foo-bar' under $loc"
  finish "$L"
}

# =============================================================================
# CASE — A CHECKOUT THROUGH core.autocrlf=true STILL RUNS EVERY SHIPPED SHELL PROGRAM. No `.gitattributes`
# shipped, so a clone with `core.autocrlf=true` (Git for Windows' default) wrote CRLF into every script,
# `#!/usr/bin/env bash` became `bash\r`, and `./scripts/kit-init.sh --help` died with `env: bash\r: No such
# file or directory`. The shipped `.gitattributes` pins them to LF.
# Rows: with the shipped file the clone holds no carriage return in setup.sh, a script, or a hook, and
# `scripts/kit-init.sh --help` runs; without it (control) the clone does hold CRLF, so the fixture bites.
# =============================================================================
case_a_checkout_through_autocrlf_runs_every_shipped_shell_program() {
  cf_reset
  local L="a clone made with core.autocrlf=true holds no carriage return in setup.sh, a script or a hook and runs scripts/kit-init.sh --help, because the shipped .gitattributes pins them to LF; without it the clone does hold CRLF"
  local attr="$REAL_REPO_ROOT/.gitattributes"
  if [ ! -f "$attr" ]; then bad "$L" "no .gitattributes ships at the project root ($attr)"; return; fi
  local d src crlf one; d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  local with="$d/with" without="$d/without" f n
  _pt_make() {  # <dir> <1 to include .gitattributes>
    mkdir -p "$1"
    ( cd "$REAL_REPO_ROOT" && tar cf - --exclude=scripts/test setup.sh scripts consumers/hooks ) | ( cd "$1" && tar xf - )
    [ "$2" = 1 ] && cp "$attr" "$1/.gitattributes"
    # No automatic maintenance on this commit: on a git that runs it (2.54.0 measured), the commit detaches a `repack -d` that
    # packs and deletes the loose objects while the local clone below copies them, and the clone fails ("unable to read tree")
    # on a race the kit's scripts play no part in. gc.auto=0 is the same switch for a git that predates maintenance.
    ( cd "$1" && git init -q . && git config user.email t@example.invalid && git config user.name t && git add -A && git -c maintenance.auto=false -c gc.auto=0 commit -q -m fixture )
  }
  _pt_clone() {  # <src> <dst> <with|without>: a failed clone keeps git's own reason, removes the scratch and aborts the run
    local why
    git -c core.autocrlf=true clone --no-local -q "$1" "$2" 2>"$d/clone-$3.err" && return 0
    why="$(head -3 "$d/clone-$3.err" | tr '\n' '|' | cut -c1-300)"; rm -rf "${d:?}"
    _fixture_die "case_a_checkout_through_autocrlf_runs_every_shipped_shell_program: the clone $3 .gitattributes failed: ${why:-git printed nothing}"
  }
  _pt_make "$with" 1; _pt_make "$without" 0
  _pt_clone "$with" "$d/clone-with" with
  _pt_clone "$without" "$d/clone-without" without
  # (a) with the file: no carriage return in setup.sh, in one script, or in a hook (LC_ALL=C: the bytes, not the locale).
  for f in setup.sh scripts/kit-init.sh scripts/githooks/commit-msg; do
    [ -f "$d/clone-with/$f" ] || continue
    n="$(LC_ALL=C grep -c "$(printf '\r')" "$d/clone-with/$f" || true)"
    [ "${n:-0}" -eq 0 ] || cf "(a) the autocrlf clone with .gitattributes holds $n carriage-return line(s) in $f"
  done
  # (b) and it runs.
  one="$( cd "$d/clone-with" && chmod +x scripts/kit-init.sh && ./scripts/kit-init.sh --help 2>&1 )" || cf "(b) scripts/kit-init.sh --help exited nonzero in the autocrlf clone: $(printf '%s' "$one" | head -2 | tr '\n' '|' | cut -c1-200)"
  [[ "$one" != *'bash\r'* && "$one" != *'No such file or directory'* ]] || cf "(b) scripts/kit-init.sh --help was refused by the interpreter line: $(printf '%s' "$one" | head -2 | tr '\n' '|' | cut -c1-200)"
  # (c) control: without the file the same clone holds CRLF in setup.sh.
  crlf="$(LC_ALL=C grep -c "$(printf '\r')" "$d/clone-without/setup.sh" || true)"
  [ "${crlf:-0}" -gt 0 ] || cf "(c) control: the autocrlf clone WITHOUT .gitattributes holds no CRLF, so this fixture cannot tell the file from its absence (git config or platform?)"
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — NO AWK PROGRAM IN A SHIPPED SHELL PROGRAM USES AN INTERVAL EXPRESSION. mawk (the default `awk` of
# Debian 11 and 12 and of Ubuntu 20.04 and 22.04) before 1.3.4-20200717 reads `[0-9]{4}` as the text `{4}`
# and never matches a date; a gate then refuses with a route that cannot lead out. `grep -E`, `sed -E`,
# bash `=~` and python read intervals everywhere, so only a program given to `awk` is read: its single-
# quoted text, from the line that names `awk` (or the line it continues) to the closing quote.
# Rows: no shipped shell program carries one (the population is every file with a sh or bash shebang under
# scripts/, consumers/, modules/ and .claude/skills/); and the scan itself finds `{4}` in a one-line and a multi-line program, and
# passes a `grep -E` interval, a `${1}` expansion and a comment line, so a scan that finds nothing fails.
# =============================================================================
_pt_awk_intervals() {  # <file>... — prints file:line: text for each awk-program line holding an interval
  local f
  for f in "$@"; do
    awk '
      function chk(s) { if (s ~ /(^|[^$])\{[0-9]+(,[0-9]*)?\}/) print FILENAME ":" FNR ": " s }
      /^[ \t]*#/ { next }
      { line = $0; ctx = cont; cont = (line ~ /\\[ \t]*$/)
        if (!inprog && !ctx && line !~ /awk/) next
        pos = 0
        if (!inprog && !ctx) { pos = index(line, "awk") + 3 }
        rest = substr(line, pos + 1); n = split(rest, p, "\047")
        for (i = 1; i <= n; i++) { inside = inprog ? (i % 2 == 1) : (i % 2 == 0); if (inside) chk(p[i]) }
        if ((n - 1) % 2 == 1) inprog = !inprog
        if (!inprog && !ctx && line !~ /awk/) cont = 0
        if (!inprog && ctx) cont = (line ~ /\\[ \t]*$/)
      }' "$f"
  done
}
case_no_awk_program_in_a_shipped_shell_program_uses_an_interval_expression() {
  cf_reset
  local L="no awk program in a shipped shell program carries a {n} interval expression, and the scan finds one in a one-line and a multi-line program while passing a grep -E interval, a \${1} expansion and a comment"
  local d hits f n=0 pop=""; d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  # (a) the scan finds what it should and passes what it should.
  printf '%s\n' "awk '/^[0-9]{4}/ { print }' \"\$1\"" > "$d/one.sh"
  printf '%s\n' "x=\$(awk -v a=1 \\" "    -v b=2 '" "  /^## [0-9]{2}-x/ { n++ }" "  END { print n }' \"\$1\")" > "$d/multi.sh"
  printf '%s\n' "grep -E '^[0-9]{4}' \"\$1\" | awk 'NR<=3 { print }'" "echo \"\${1}\" | awk '{ print }'" "# awk '/[0-9]{4}/'" > "$d/clean.sh"
  [ "$(_pt_awk_intervals "$d/one.sh" | wc -l | tr -d ' ')" -eq 1 ] || cf "(a) the scan did not find the interval in a one-line awk program"
  [ "$(_pt_awk_intervals "$d/multi.sh" | wc -l | tr -d ' ')" -eq 1 ] || cf "(a) the scan did not find the interval in a multi-line awk program started by a continued line"
  [ -z "$(_pt_awk_intervals "$d/clean.sh")" ] || cf "(a) the scan flagged a grep -E interval, a \${1} expansion or a comment: $(_pt_awk_intervals "$d/clean.sh" | head -2 | tr '\n' '|')"
  # (b) the shipped population.
  while IFS= read -r f; do
    [ -n "$f" ] || continue; n=$(( n + 1 )); pop="$pop$f"$'\n'
    hits="$(_pt_awk_intervals "$f")"
    [ -z "$hits" ] || cf "(b) an awk program holds an interval expression, which mawk reads as text: $(printf '%s' "$hits" | head -2 | cut -c1-200 | tr '\n' '|')"
  # THE POPULATION IS THE FILES WITH A SHELL SHEBANG, not the files named `*.sh`: the hooks (`githooks/*`, `consumers/hooks/*`) and the
  # skills' scripts have no extension. A file counts when its first line is `#!` naming sh or bash.
  done < <( { find "$REAL_REPO_ROOT/scripts" "$REAL_REPO_ROOT/consumers" "$REAL_REPO_ROOT/modules" "$REAL_REPO_ROOT/.claude/skills" -type f -not -path '*/test/*' 2>/dev/null; [ -f "$REAL_REPO_ROOT/setup.sh" ] && echo "$REAL_REPO_ROOT/setup.sh"; [ -f "$REAL_REPO_ROOT/install-kit.sh" ] && echo "$REAL_REPO_ROOT/install-kit.sh"; } |
    while IFS= read -r f; do
      head -n 1 "$f" 2>/dev/null | grep -aE '^#!.*(/|[[:space:]])(ba)?sh([[:space:]]|$)' >/dev/null && printf '%s\n' "$f"
    done | _only_kit_text | sort )
  [ "$n" -gt 5 ] || cf "(b) the scan read only $n shell program(s): the population was not found"
  # (c) the population is every file with a shell shebang, not the files named *.sh: the hooks and the skills' scripts too.
  for f in githooks/prepare-commit-msg githooks/commit-msg githooks/post-commit githooks/post-merge consumers/hooks/post-merge; do
    printf '%s\n' "$pop" | grep -F "/$f" >/dev/null || [ ! -f "$REAL_REPO_ROOT/scripts/$f" -a ! -f "$REAL_REPO_ROOT/$f" ] || cf "(c) the scan's population does not include $f"
  done
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — AN EXPORTED CDPATH MISLEADS NO SCRIPT AND NO HOOK OF A PROJECT. `export CDPATH=.:~` is common in dotfiles, and bash and sh then PRINT the folder a relative
# `cd` lands in, so `$(cd "$(dirname "$0")" && pwd)` holds two lines. Every program is run by the relative path a person or git gives it (`scripts/x.sh`, never `./`).
# Rows: (a) a hand commit through the hooks; (b) a mint; (c) a move; (d) a landing; (e) check-board.sh; (f) a cherry-pick of an untagged commit is refused;
# (g) another agent's edit with no hat is refused and not passed over as unread; (h) the record hook leaves its snapshot in the git directory; (i) nothing under
# the project has a name that holds a newline.
# =============================================================================
_pt_cdp() {   # <command…> — run in the sandbox with CDPATH exported. Sets PT_OUT, PT_RC.
  PT_RC=0; PT_OUT="$( cd "$SB_WORK" && env CDPATH=".:$HOME" "${FPR_STUB[@]}" "$@" 2>&1 )" || PT_RC=$?
}
_pt_said() { printf '%s' "$PT_OUT" | tr '\n' '|' | cut -c1-300; }
case_an_exported_cdpath_misleads_no_script_or_hook_of_a_project() {
  cf_reset
  local L="with CDPATH naming . exported, a hand commit, a mint, a move, a landing, check-board.sh, a refused replay, another agent's refused edit and the record hook all work, and no path holds a newline"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  sandbox_hat_declare
  seed_issue dev_complete "$SB_PREFIX-502" landing chore "Land under CDPATH" "feature/$SB_PREFIX-502-work"
  publish_sandbox
  seed_branch "$SB_PREFIX-502" work CHANGE.txt
  git -C "$SB_WORK" config core.hooksPath scripts/githooks

  printf 'x\n' > "$SB_WORK/note.txt"; git -C "$SB_WORK" add note.txt
  _pt_cdp git commit -q -m "[PM] a hand commit"
  [ "$PT_RC" -eq 0 ] || cf "(a) a hand commit exited $PT_RC: $(_pt_said)"
  git -C "$SB_WORK" reset -q 2>/dev/null || true

  _pt_cdp scripts/new-issue.sh cdpath-card --id "$SB_PREFIX-501" --prd n/a
  [ "$PT_RC" -eq 0 ] || cf "(b) new-issue.sh exited $PT_RC: $(_pt_said)"
  [ -f "$SB_WORK/progress/todo/$SB_PREFIX-501-cdpath-card.md" ] || cf "(b) the minted card is not in progress/todo/"
  ( cd "$SB_WORK" && git add progress/todo && MSG_OK=1 git commit -q -m "[PM] mint" && git push -q origin "$SB_TRUNK" ) >/dev/null 2>&1

  _pt_cdp scripts/move-issue.sh "$SB_PREFIX-501" in_progress --role Dev
  [ "$PT_RC" -eq 0 ] || cf "(c) move-issue.sh exited $PT_RC: $(_pt_said)"
  origin_has_path "progress/in_progress/$SB_PREFIX-501-cdpath-card.md" || cf "(c) the card is not in in_progress/ on the trunk"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1 || true

  _pt_cdp scripts/finish-pr.sh "$SB_PREFIX-502"
  [ "$PT_RC" -eq 0 ] || cf "(d) finish-pr.sh exited $PT_RC: $(_pt_said)"
  origin_has_path "CHANGE.txt" || cf "(d) the landed change is not on the trunk"

  _pt_cdp scripts/check-board.sh
  local board_rc="$PT_RC" board="$PT_OUT" plain plain_rc=0
  plain="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" scripts/check-board.sh 2>&1 )" || plain_rc=$?
  [ "$board_rc" -eq "$plain_rc" ] || cf "(e) check-board.sh exited $board_rc under CDPATH and $plain_rc without it: $(printf '%s' "$board" | tr '\n' '|' | cut -c1-300)"
  _pt_undated() { printf '%s\n' "$1" | sed -e 's/ report @ [0-9T:-]*//' -e 's/[0-9]* minute(s) ago/N minute(s) ago/'; }
  [ "$(_pt_undated "$board")" = "$(_pt_undated "$plain")" ] || cf "(e) check-board.sh reports otherwise under CDPATH: $(diff <(_pt_undated "$plain") <(_pt_undated "$board") | tr '\n' '|' | cut -c1-400)"
  unset -f _pt_undated
  [[ "$board" != *'No such file or directory'* ]] || cf "(e) check-board.sh named a path that is not there: $(printf '%s' "$board" | grep -F 'No such file or directory' | cut -c1-200)"

  local tip; git -C "$SB_WORK" checkout -q -b cdpath-side >/dev/null 2>&1
  printf 'y\n' > "$SB_WORK/side.txt"; git -C "$SB_WORK" add side.txt
  MSG_OK=1 git -C "$SB_WORK" commit -q -m "no role tag here" >/dev/null 2>&1
  tip="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  _pt_cdp git cherry-pick "$tip"
  [ "$PT_RC" -ne 0 ] || cf "(f) a cherry-pick of a commit with no role tag was accepted: $(_pt_said)"
  git -C "$SB_WORK" cherry-pick --abort >/dev/null 2>&1 || true

  sandbox_hat_clear
  local msg
  msg='{"session_id":"s1","cwd":"'"$SB_WORK"'","tool_name":"apply_patch","tool_use_id":"c1","tool_input":{"command":"*** Begin Patch\n*** Add File: one.txt\n+x\n*** End Patch"}}'
  _pt_cdp scripts/hooks/agent-message.sh codex require-role.sh <<< "$msg"
  [ "$PT_RC" -eq 2 ] || cf "(g) an edit with no hat through agent-message.sh exited $PT_RC, not 2: $(_pt_said)"
  msg='{"session_id":"s1","cwd":"'"$SB_WORK"'","tool_name":"Bash","tool_use_id":"c2","tool_input":{"command":"ls"}}'
  _pt_cdp scripts/hooks/agent-record.sh pre <<< "$msg"
  [ -f "$SB_WORK/.git/kit-agent-pending/c2" ] || cf "(h) agent-record.sh pre left no snapshot in the git directory (rc $PT_RC): $(_pt_said)"

  local odd; odd="$(cd "$SB_TMP" && find . -name "*
*")"
  [ -z "$odd" ] || cf "(i) a name holds a newline: $(printf '%s' "$odd" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — DAY ONE RUNS UNDER AN EXPORTED CDPATH, AND SO DOES THE GATE RUNNER IT WRITES. kit-init.sh commits through the hooks it wires, and where
# scripts/verify.sh is absent it writes one, a program of its own that captures a `cd`.
# =============================================================================
case_day_one_and_the_gate_runner_it_writes_run_under_an_exported_cdpath() {
  cf_reset
  local L="with CDPATH naming . exported, kit-init.sh finishes day one and the scripts/verify.sh it writes passes its gate"
  if ! has_kit_init || ! has_issue_template; then skp "$L" "kit-init.sh or the issue template is absent"; return; fi
  kit_init_sandbox
  rm -f "$SB_WORK/scripts/verify.sh"
  publish_sandbox
  _pt_cdp scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --gate-command true
  [ "$PT_RC" -eq 0 ] || cf "kit-init.sh exited $PT_RC: $(_pt_said)"
  _pt_cdp scripts/verify.sh
  [ "$PT_RC" -eq 0 ] || cf "the written scripts/verify.sh exited $PT_RC: $(_pt_said)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY SHIPPED SHELL PROGRAM THAT CHANGES DIRECTORY UNSETS CDPATH FIRST (scripts/lib/config-lib.sh says why). The population is every file with a sh or bash
# shebang, as the awk case above derives it, read from the tree, so a new script is caught. Left out: the libraries (scripts/lib/), which the program that sources
# them covers, unless a library's own text says to run it (`sh scripts/lib/<its name>`), the self-test's own files but its runner, and scripts/config.sh, the project's values, which is only ever sourced. A program changes directory
# when a line of it holds `cd`, or names a library that does. A second shebang at column 0 is a program the file writes, held to the same rule.
# JUDGED ARE THE KIT'S OWN FILES AS SHIPPED, programs and libraries both: the content is the one process/KIT-MANIFEST records, or a pack it records holds. A
# file of the project's own, or a kit file it filled or changed, is its business and does not redden its self-test. No file left to judge is a FAIL.
# =============================================================================
_pt_cdpath_unset_late() {   # <libraries that cd, as a|b|c> <file>... — prints file:line: text for the first such line of each program with no `unset CDPATH` above it
  local libs="$1" f; shift
  for f in "$@"; do
    awk -v libs="$libs" '
      /^#!/ { done = 0; said = 0 }
      /^[ \t]*#/ { next }
      /^unset CDPATH$/ { done = 1; next }
      !done && !said && (/(^|[^A-Za-z0-9_.\/$-])(cd|pushd)[ \t]/ || (libs != "" && $0 ~ ("lib/(" libs ")\\.sh"))) { print FILENAME ":" FNR ": " $0; said = 1 }
    ' "$f"
  done
}
_pt_as_shipped() {   # <root> <path from the root> — status 0 when the file there is byte for byte what the kit shipped
  local man="$1/process/KIT-MANIFEST" kp="$1/scripts/lib/kitpack.sh" dir ext pk
  [ -f "$man" ] || return 1
  if _manifest_names_row "$man" "$2"; then grep -F "$(_kit_manifest_sha256 "$1/$2")  $2  " "$man" >/dev/null; return; fi
  # A file a pack holds is no row of its own: the pack is, and the pack holds the file's bytes.
  read -r dir ext <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 1
  for pk in "$1/$dir"/*."$ext"; do
    [ -f "$pk" ] && _manifest_names_row "$man" "${pk#"$1/"}" && _pt_as_shipped "$1" "${pk#"$1/"}" || continue
    sh "$kp" cat "$pk" "$2" </dev/null 2>/dev/null | cmp -s - "$1/$2" && return 0
  done
  return 1
}
case_every_shipped_shell_program_unsets_cdpath_before_it_changes_directory() {
  cf_reset
  local L="every shipped shell program that changes directory, or sources a library that does, unsets CDPATH before it, and the scan finds the line missing, late, and missing from a program a file writes"
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): no file can be compared with process/KIT-MANIFEST"; return; }
  local d f hits n=0 pop="" libs=""; d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  . "$REAL_SCRIPTS/lib/kit-manifest.sh" || _fixture_die "${FUNCNAME[0]}: scripts/lib/kit-manifest.sh did not load"
  printf '%s\n' '#!/bin/sh' 'here="$(cd "$(dirname "$0")" && pwd)"' > "$d/none.sh"
  printf '%s\n' '#!/bin/sh' 'here="$(cd x && pwd)"' 'unset CDPATH' > "$d/late.sh"
  printf '%s\n' '#!/bin/sh' 'unset CDPATH' 'cd x' 'cat > y <'\<'E' '#!/bin/sh' 'r="\$(cd x && pwd)"' 'E' > "$d/written.sh"
  printf '%s\n' '#!/bin/sh' '. "$d/lib/moves.sh"' > "$d/sourced.sh"
  printf '%s\n' '#!/bin/sh' '# cd x' 'unset CDPATH' 'here="$(cd x && pwd)"' > "$d/clean.sh"
  for f in none late written sourced; do
    [ -n "$(_pt_cdpath_unset_late moves "$d/$f.sh")" ] || cf "(a) the scan passed $f.sh"
  done
  hits="$(_pt_cdpath_unset_late moves "$d/clean.sh")"
  [ -z "$hits" ] || cf "(a) the scan flagged a program that unsets CDPATH first: $hits"
  for f in "$REAL_SCRIPTS"/lib/*.sh; do
    _pt_as_shipped "$REAL_REPO_ROOT" "${f#"$REAL_REPO_ROOT/"}" || continue
    [ -z "$(_pt_cdpath_unset_late "" "$f")" ] || { f="${f##*/}"; libs="${libs:+$libs|}${f%.sh}"; }
  done
  [ -n "$libs" ] || cf "(b) no library was found to change directory: the scan's operand is gone"
  while IFS= read -r f; do
    [ -n "$f" ] || continue; pop="$pop$f"$'\n'
    _pt_as_shipped "$REAL_REPO_ROOT" "${f#"$REAL_REPO_ROOT/"}" || continue
    n=$(( n + 1 ))
    hits="$(_pt_cdpath_unset_late "$libs" "$f")"
    [ -z "$hits" ] || cf "(b) ${f#"$REAL_REPO_ROOT/"} changes directory with CDPATH still set: $(printf '%s' "${hits#"$f":}" | cut -c1-120)"
  done < <( { find "$REAL_REPO_ROOT/scripts" "$REAL_REPO_ROOT/consumers" "$REAL_REPO_ROOT/modules" "$REAL_REPO_ROOT/.claude/skills" -type f -not -path '*/test/*' -not -path '*/scripts/lib/*' 2>/dev/null
              for f in "$REAL_SCRIPTS"/lib/*.sh; do ! grep -F "sh scripts/lib/${f##*/} " "$f" >/dev/null || echo "$REAL_REPO_ROOT/scripts/lib/${f##*/}"; done
              for f in scripts/test/run.sh setup.sh install-kit.sh; do [ ! -f "$REAL_REPO_ROOT/$f" ] || echo "$REAL_REPO_ROOT/$f"; done; } |
    while IFS= read -r f; do
      [ "$f" != "$REAL_REPO_ROOT/scripts/config.sh" ] || continue
      head -n 1 "$f" 2>/dev/null | grep -aE '^#!.*(/|[[:space:]])(ba)?sh([[:space:]]|$)' >/dev/null && printf '%s\n' "$f"
    done | sort )
  [ "$n" -gt 0 ] || cf "(b) no shell program is as the kit shipped it, so nothing was judged: process/KIT-MANIFEST is absent, or records none of these files"
  for f in scripts/githooks/pre-commit scripts/hooks/agent-record.sh scripts/move-issue.sh scripts/test/run.sh scripts/lib/kitpack.sh; do
    [[ "$pop" == *"/$f"$'\n'* ]] || cf "(c) the scan's population does not include $f"
  done
  rm -rf "${d:?}"
  finish "$L"
}
