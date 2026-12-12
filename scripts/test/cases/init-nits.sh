# KIT-CLASS: MIXED — self-test harness, initializer cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/init-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects of the initializer (scripts/kit-init.sh) and of the text it leaves in the hooks it wires.
# =============================================================================

# =============================================================================
# CASE — THE INIT COMMIT CARRIES WHAT THE RUN WROTE, AND A REPOSITORY WITH THE ADOPTER'S OWN UNTRACKED FILES IN ITS PATHS IS REFUSED FIRST.
# `git add -A` over the directories kit-init commits swept the adopter's untracked, non-ignored files into the init commit and
# pushed them, while the script and the contract say it commits only what it writes. The preflight now names them and refuses,
# before anything is written; a file outside those paths, or an ignored one, is not the commit's and is not refused.
#   (a) an untracked file under scripts/ is refused, named, and the tree and HEAD are as they were;
#   (b) an untracked file at the root, outside the paths, does not refuse, and the init commit does not hold it.
# =============================================================================
case_kit_init_refuses_the_adopters_untracked_files_in_the_paths_it_commits_and_names_them() {
  cf_reset
  local L="kit-init.sh refuses, naming it, an untracked file under a path it commits (nothing written), and a run with an untracked file outside those paths commits without it"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc before
  kit_init_sandbox
  publish_sandbox
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  printf 'echo mine\n' > "$SB_WORK/scripts/zz-adopters-own-tool.sh"
  local st0; st0="$(git -C "$SB_WORK" status --porcelain 2>&1)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) kit-init completed over an untracked file under scripts/"
  printf '%s\n' "$out" | grep -F 'scripts/zz-adopters-own-tool.sh' >/dev/null || cf "(a) the refusal does not name the file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "'scripts/zz-adopters-own-tool.sh'" >/dev/null || cf "(a) the refusal does not quote the name, so a name with a space prints ambiguously: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'add them to .gitignore and commit that file' >/dev/null || cf "(a) the route does not say to commit the .gitignore it names, so a second refusal follows"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(a) HEAD moved: the init commit swept the file in"
  [ "$(git -C "$SB_WORK" status --porcelain 2>&1)" = "$st0" ] || cf "(a) the refused run changed the tree, which it must leave as it found it: $(git -C "$SB_WORK" status --porcelain 2>&1 | head -3 | tr '\n' '|')"
  git -C "$SB_WORK" ls-files --error-unmatch scripts/zz-adopters-own-tool.sh >/dev/null 2>&1 && cf "(a) the adopter's file was committed"
  teardown
  kit_init_sandbox
  publish_sandbox
  printf 'notes\n' > "$SB_WORK/zz-notes-outside-the-paths.txt"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) an untracked file outside the committed paths refused the run (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" ls-files --error-unmatch zz-notes-outside-the-paths.txt >/dev/null 2>&1 && cf "(b) the init commit holds a file outside its paths"
  # (c) the initializer's own two files are not the adopter's: an untracked .gitignore, and a settings.json equal to the example, are not refused;
  # (d) a settings.json that differs from the example is the project's own and is named.
  teardown
  if [ ! -f "$REAL_REPO_ROOT/.claude/settings.json.example" ]; then
    finish "$L — NOT COVERED on this tree: rows (c) and (d) need .claude/settings.json.example, which it does not carry"
    return
  fi
  kit_init_sandbox
  cp "$REAL_REPO_ROOT/.claude/settings.json.example" "$SB_WORK/.claude/settings.json.example" 2>/dev/null || true
  publish_sandbox
  printf '%s\n' '.env' > "$SB_WORK/.gitignore"
  [ ! -f "$SB_WORK/.claude/settings.json.example" ] || cp "$SB_WORK/.claude/settings.json.example" "$SB_WORK/.claude/settings.json"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) an untracked .gitignore and a settings.json equal to the example refused the run (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  teardown
  kit_init_sandbox
  cp "$REAL_REPO_ROOT/.claude/settings.json.example" "$SB_WORK/.claude/settings.json.example" 2>/dev/null || true
  publish_sandbox
  printf '{"mine": true}\n' > "$SB_WORK/.claude/settings.json"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(d) kit-init completed over an untracked .claude/settings.json that differs from the example"
  printf '%s\n' "$out" | grep -F '.claude/settings.json' >/dev/null || cf "(d) the refusal does not name the project's own settings.json: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN EMPTY --gate-command IS REFUSED, AND --help NAMES WHAT THE RUN READS FROM THE ENVIRONMENT AND THE REMOTE.
# `--gate-command ''` took the same arm as no flag at all and the run went on with the frame empty. It is a usage error (exit 2) now.
# --help named KIT_INIT_ROLE and not KWT_REMOTE, which changes the remote the whole run uses, and said --trunk is cross-checked against
# <remote>/HEAD without saying the remote's own HEAD is read too, so the remote must be reachable.
#   (a) --gate-command '' exits 2 and writes nothing;  (b) --help names KWT_REMOTE and the remote's own HEAD;  (c) --help says what --prep-command does on a tree with no lockfile or manifest yet.
# =============================================================================
case_kit_init_refuses_an_empty_gate_command_and_help_names_kwt_remote_and_the_remote_head() {
  cf_reset
  local L="kit-init.sh --gate-command '' exits 2 writing nothing, and --help names KWT_REMOTE and says the remote's own HEAD is read"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc before
  kit_init_sandbox
  publish_sandbox
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '' 2>&1)" || rc=$?
  [ "$rc" -eq 2 ] || cf "(a) an empty --gate-command exited $rc, not 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -i 'gate-command' | grep -i 'empty' >/dev/null || cf "(a) the refusal does not say the --gate-command value is empty"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(a) HEAD moved during a refusal"
  out="$("$SB_WORK/scripts/kit-init.sh" --help 2>&1)"
  printf '%s\n' "$out" | grep -F 'KWT_REMOTE' >/dev/null || cf "(b) --help does not name KWT_REMOTE"
  printf '%s\n' "$out" | grep -F "remote's own HEAD" >/dev/null || cf "(b) --help does not say the remote's own HEAD is read"
  printf '%s\n' "$out" | tr -s ' \n' '  ' | grep -F 'with no lockfile or manifest yet, leave the flag out' >/dev/null || cf "(c) --help does not say what --prep-command does on a tree with no lockfile or manifest yet"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE REFUSALS OF A DIRECTORY THAT IS NOT A REPOSITORY, AND OF A REPOSITORY WITH NO COMMIT AND NO --trunk, SAY WHAT IS TRUE.
# In a plain unpacked directory the refusal also listed "this checkout is on 'a detached HEAD', not the trunk", because the branch test
# ran whatever the work-tree test said; and the refusal said NOTHING WAS WRITTEN over a `.progress-records/` directory it had just made
# (the refusal's own record, which git ignores). With no commit and no --trunk the first-commit instruction named the branch ''.
#   (a) a non-repository: no branch bullet; the head line says the refusal's own record is the one thing written;
#   (b) no commit and no --trunk: the instruction names <your-trunk>, not ''.
# =============================================================================
case_kit_init_names_no_branch_outside_a_repository_and_no_empty_trunk_before_the_first_commit() {
  cf_reset
  local L="kit-init.sh in a directory that is not a repository lists no detached-HEAD bullet and names its own record, and before the first commit with no --trunk it names <your-trunk>, not ''"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc d
  kit_init_sandbox
  d="$SB_TMP/nongit"; cp -R "$SB_WORK" "$d" && rm -rf "$d/.git"
  rc=0; out="$( cd "$d" && ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) kit-init completed outside a repository"
  printf '%s\n' "$out" | grep -F 'not a git repository' >/dev/null || cf "(a) no 'not a git repository' bullet: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'detached HEAD' >/dev/null && cf "(a) the refusal still lists a detached HEAD outside a repository"
  # the head line is a constant, so it is asserted whether or not this run made the directory: a check made only when the directory
  # exists passes with the sentence gone
  printf '%s\n' "$out" | grep -F 'NOTHING WAS WRITTEN' | grep -F '.progress-records' >/dev/null \
    || cf "(a) the head line says NOTHING WAS WRITTEN without naming the refusal's own record, .progress-records/: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  teardown
  kit_init_sandbox
  d="$SB_TMP/nocommit"; cp -R "$SB_WORK" "$d" && rm -rf "$d/.git" && git -C "$d" init -q -b "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$( cd "$d" && ./scripts/kit-init.sh --prefix SBX 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F "first commit on ''" >/dev/null && cf "(b) the instruction names the branch '' when --trunk is omitted"
  printf '%s\n' "$out" | grep -F '<your-trunk>' >/dev/null || cf "(b) the instruction does not name <your-trunk>: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE GENERATED RUNNER CARRIES NO DEAD LOOP, AND THE SELF-CHECK-FAILED EXIT NAMES THE UNDO; NO DEAD BRANCH OR VARIABLE REMAINS.
# The runner kit-init writes for a --gate-command ran a `for a in "$@"` loop whose arms were empty (a comment says --quick and --scope are
# ignored, and a loop that does nothing is the same ignoring). The self-check-failed exit said "re-run the individual scripts by hand" and
# not that a re-run of kit-init prints the exact revert recipe. The "nothing to commit (tree already matches)" branch could not be reached
# (the stamp always changes config.sh), and one local variable of the board-properties library was written and never read.
# =============================================================================
case_the_generated_runner_has_no_dead_loop_the_failed_self_check_names_the_undo_and_dead_code_is_gone() {
  cf_reset
  local L="read from the source, none of it driven: kit-init.sh no longer holds the runner text for a in \"\$@\" or the text nothing to commit (tree already matches), it holds the text re-run kit-init to see the exact undo, and lib/board-properties.sh no longer holds the name q_reopen_hits"
  local ki="$REAL_SCRIPTS/kit-init.sh" bp="$REAL_SCRIPTS/lib/board-properties.sh"
  if [ ! -f "$ki" ] || [ ! -f "$bp" ]; then skp "$L" "kit-init.sh or lib/board-properties.sh absent"; return; fi
  # the runner is a heredoc of kit-init.sh, so its text is read where it is written
  grep -F 'for a in "\$@"' "$ki" >/dev/null && cf "(a) the runner kit-init writes still carries the empty-armed argument loop"
  grep -F 're-run kit-init to see the exact undo' "$ki" >/dev/null || cf "(b) the self-check-failed exit does not name the undo"
  grep -F 'nothing to commit (tree already matches)' "$ki" >/dev/null && cf "(c) the unreachable 'nothing to commit' branch is still in kit-init.sh"
  grep -F 'q_reopen_hits' "$bp" >/dev/null && cf "(c) lib/board-properties.sh still declares the unread q_reopen_hits"
  finish "$L"
}

# =============================================================================
# CASE — NO CASE LABEL IS A DOUBLE-QUOTED STRING HOLDING AN UNESCAPED BACKTICK SPAN.
# A label that holds a backtick span inside a double-quoted string, whether it is assigned to L or handed to finish or skp, is run by
# bash as a command substitution when the case runs: the quoted text is lost from the label and the shell prints a syntax error to the log.
# A backtick in a label is written with a backslash in front of it, or the text is written without backticks.
#   (a) no line of any file under scripts/test/cases/ opens a label in double quotes and reaches an unescaped backtick before the string closes.
# =============================================================================
case_no_case_label_holds_an_unescaped_backtick_span_in_double_quotes() {
  cf_reset
  local L="no line under scripts/test/cases/ that opens a label (local L=, finish or skp) in double quotes holds an unescaped backtick before the string closes"
  local dir="$REAL_SCRIPTS/test/cases" hits pat
  if [ ! -d "$dir" ]; then skp "$L" "scripts/test/cases/ absent (the cases are in a pack that is not unpacked)"; return; fi
  pat='(^|[[:space:];])(local L=|finish |skp )"([^"`\\]|\\.)*`'
  hits="$(grep -nE "$pat" "$dir"/*.sh 2>/dev/null | cut -c1-160)" || true
  [ -z "$hits" ] || cf "(a) a label runs a command substitution when the case runs: $(printf '%s' "$hits" | head -3 | tr '\n' '|')"
  finish "$L"
}

# =============================================================================
# CASE — A REFUSAL OF THE COMMIT HOOKS SHOWS THE PROJECT'S OWN PREFIX IN ITS EXAMPLE, NOT THE PLACEHOLDER.
# After `kit-init.sh --prefix XYZ` the refusals still printed `[Dev] <PREFIX>-001: …` and `Dev <PREFIX>-001`; an agent copying the example
# wrote the placeholder. The two hooks read ISSUE_PREFIX from scripts/config.sh for the example, and keep `<PREFIX>` while it is the
# shipped placeholder.
#   (a) commit-msg's refusal of a prefix-less subject shows SBX-001, not <PREFIX>-001;  (b) pre-commit's hatless refusal shows `Dev SBX-001`.
# =============================================================================
case_the_hooks_refusal_examples_carry_the_stamped_prefix() {
  cf_reset
  local L="after kit-init stamped a prefix the commit-msg and pre-commit refusals show that prefix in their examples, not <PREFIX>"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc msg
  kit_init_sandbox
  publish_sandbox
  msg="$SB_TMP/ex-msg.txt"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --skip-self-check 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_the_hooks_refusal_examples_carry_the_stamped_prefix: kit-init did not complete (rc=$rc)"
  printf 'a subject with no role tag\n' > "$msg"
  out="$( cd "$SB_WORK" && env -u MSG_OK scripts/githooks/commit-msg "$msg" 2>&1 )" || true
  printf '%s\n' "$out" | grep -F 'SBX-001' >/dev/null || cf "(a) commit-msg's example does not carry the stamped prefix: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F '<PREFIX>-001' >/dev/null && cf "(a) commit-msg's example still shows <PREFIX>-001"
  rm -f "$SB_WORK/.kit/session-role"
  echo x >> "$SB_WORK/ARCHIVE.md"; git -C "$SB_WORK" add ARCHIVE.md >/dev/null 2>&1
  out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT scripts/githooks/pre-commit 2>&1 )" || true
  printf '%s\n' "$out" | grep -F 'Dev SBX-001' >/dev/null || cf "(b) pre-commit's example does not carry the stamped prefix: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F '<PREFIX>' >/dev/null && cf "(b) pre-commit's refusal still shows <PREFIX>"
  finish "$L"
  teardown
}
