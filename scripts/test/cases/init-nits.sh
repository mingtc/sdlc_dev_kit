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
  # (c) the initializer's own two files are not the adopter's: an untracked .gitignore, and a settings.json equal to what it writes, are not refused;
  # (d) a settings.json that differs is the project's own and is named.
  teardown
  kit_init_sandbox
  publish_sandbox
  printf '%s\n' '.env' > "$SB_WORK/.gitignore"
  ( . "$SB_WORK/scripts/lib/agent-form.sh" && kit_aform_put "$SB_WORK" claude .claude/settings.json ) || _fixture_die "init-nits: Claude's settings file could not be written"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) an untracked .gitignore and a settings.json equal to what it writes refused the run (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  teardown
  kit_init_sandbox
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
  local dir="$REAL_SCRIPTS/test/cases" hits pat f files=()
  if [ ! -d "$dir" ]; then skp "$L" "scripts/test/cases/ absent (the cases are in a pack that is not unpacked)"; return; fi
  pat='(^|[[:space:];])(local L=|finish |skp )"([^"`\\]|\\.)*`'
  while IFS= read -r f; do case "$f" in "$dir"/*) files+=("$f") ;; esac; done <<< "$(_harness_kit_sources)"
  hits="$(grep -nE "$pat" /dev/null ${files[@]+"${files[@]}"} 2>/dev/null | cut -c1-160)" || true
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

# =============================================================================
# CASE — install-kit.sh COPIES EVERY DOTFILE, NEVER OVERWRITES, AND CHECKS THE COPY AGAINST THE MANIFEST.
# A Finder, drag or `cp -R kit/* <target>` copy drops every path that starts with a dot, /start's own .claude/ among them. The
# installer copies by process/KIT-MANIFEST's rows instead. Operand: the shipped install-kit.sh, run from a miniature kit (dotfiles,
# an executable, a manifest of real rows) so a tree that has lived does not move its subject:
#   (a) into an absent folder: exit 0, every row there with its bytes, the dotfiles and .claude/skills/start/SKILL.md among them,
#       the executable still executable, the manifest copied;
#   (b) into a folder that holds one row's path: refused, that path named with both routes and the .gitignore advice, nothing
#       written, the adopter's file unchanged;
#   (c) from a lossy copy of the kit (a glob copy, no dotfiles): refused, a missing dotfile named, unzip named, the target not made;
#   (d) with no sha256 tool on PATH: exit 0, and it says the hashes were not compared;
#   (e) a source file whose bytes differ from its row (where a sha256 tool exists): refused, the file named;
#   (f) the bootstrap AGENTS.md, while the tree has not lived, names .claude/skills/start/SKILL.md and install-kit.sh;
#   (g) THE STUB'S SCENARIO: a folder holding every non-dot row, identical, and no dotfiles: exit 0, the dotfiles installed, the
#       identical files said to be already in place;
#   (h) a folder holding one row that differs from the kit's: refused, that row named and no identical one, nothing written;
#   (i) a sha256 tool that runs and hashes nothing (where one is on PATH): refused before anything is written, never "matches".
# =============================================================================
case_install_kit_copies_every_dotfile_never_overwrites_and_checks_the_copy() {
  cf_reset
  local L="install-kit.sh copies every manifest row (dotfiles included, modes kept) into an absent folder and checks it, refuses with both routes a folder holding a row's path, refuses a lossy source naming unzip, checks presence only without a sha256 tool, refuses a source that differs from its row, installs beside identical rows and refuses a differing one, refuses a sha256 tool that hashes nothing, and the bootstrap AGENTS.md names the check"
  local inst="$REAL_REPO_ROOT/install-kit.sh" d src out rc p sha="" t
  if [ ! -f "$inst" ]; then
    if _member_removed install-kit.sh; then skp_lived "$L" "install-kit.sh was deleted by this project (DELETE-IF-UNUSED)"; return; fi
    cf "install-kit.sh is not at the tree's root"; finish "$L"; return
  fi
  d="$(_tmp_make d kit-install-kit)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$d"
  src="$d/src"
  mkdir -p "$src/.claude/skills/start" "$src/scripts" "$src/process" || _fixture_die "${FUNCNAME[0]}: the miniature kit was not made"
  printf '# start\n' > "$src/.claude/skills/start/SKILL.md"
  printf '.env\n' > "$src/.gitignore"
  printf '# readme\n' > "$src/README.md"
  printf '#!/usr/bin/env bash\necho tool\n' > "$src/scripts/tool.sh"; chmod +x "$src/scripts/tool.sh"
  cp "$inst" "$src/install-kit.sh"; chmod +x "$src/install-kit.sh"
  if command -v shasum >/dev/null 2>&1; then sha="shasum -a 256"; elif command -v sha256sum >/dev/null 2>&1; then sha="sha256sum"; fi
  { printf '# the miniature manifest\n'
    for p in .claude/skills/start/SKILL.md .gitignore README.md install-kit.sh scripts/tool.sh; do
      if [ -n "$sha" ]; then t="$(cd "$src" && $sha "$p" | awk '{ print $1 }')"; else t="0000"; fi
      printf '%s  %s  KIT  -\n' "$t" "$p"
    done; } > "$src/process/KIT-MANIFEST"

  # (a) an absent folder
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-a" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the install into an absent folder exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for p in .claude/skills/start/SKILL.md .gitignore README.md install-kit.sh scripts/tool.sh process/KIT-MANIFEST; do
    cmp -s "$src/$p" "$d/t-a/$p" || cf "(a) $p is not in the target with the source's bytes"
  done
  [ -x "$d/t-a/scripts/tool.sh" ] || cf "(a) an executable row lost its executable bit"

  # (quoted) the commands it prints run as printed for a folder whose name holds a space and an apostrophe
  local nx
  rc=0; out="$(bash "$src/install-kit.sh" "$d/the owner's app" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(quoted) the install exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  nx="$(printf '%s\n' "$out" | sed -n 's/^Next: \(cd .*\)/\1/p')"
  [ -n "$nx" ] && ( eval "$nx" && [ -f process/KIT-MANIFEST ] ) >/dev/null 2>&1 || cf "(quoted) the closing cd fails as printed: $(printf '%s\n' "$out" | tail -1)"
  mkdir -p "$d/lossy-q"; cp -R "$src"/* "$d/lossy-q/"
  out="$(bash "$d/lossy-q/install-kit.sh" "$d/my new app" 2>&1)"
  nx="$(printf '%s\n' "$out" | sed -n 's/.*<that folder>\/install-kit.sh \(.*\)$/\1/p' | tail -1)"
  [ "$(eval "set -- $nx"; printf '%s:%s' "$#" "${1:-}")" = "1:$d/my new app" ] || cf "(quoted) the re-unzip route does not pass the folder as one argument: $nx"

  # (b) a folder that holds one row's path
  mkdir -p "$d/t-b"; printf 'mine\n' > "$d/t-b/.gitignore"
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-b" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) a folder holding a kit path exited $rc, want the refusal's 1"
  printf '%s\n' "$out" | grep -Fx '    .gitignore' >/dev/null || cf "(b) the refusal does not name .gitignore: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next: either install into an empty folder' >/dev/null || cf "(b) the Next: does not offer an empty folder"
  printf '%s\n' "$out" | grep -F 'or move the paths above out of' >/dev/null || cf "(b) the Next: does not offer moving the paths out"
  printf '%s\n' "$out" | grep -F 'keep yours, and add the kit' >/dev/null || cf "(b) the refusal does not say what to do with a .gitignore"
  [ "$(cat "$d/t-b/.gitignore")" = "mine" ] || cf "(b) the adopter's .gitignore was changed"
  [ ! -e "$d/t-b/README.md" ] && [ ! -e "$d/t-b/.claude" ] || cf "(b) a refused install wrote into the folder"

  # (c) a lossy source: what a glob copy leaves
  mkdir -p "$d/lossy"; cp -R "$src"/* "$d/lossy/"
  [ ! -e "$d/lossy/.claude" ] || _fixture_die "${FUNCNAME[0]}: the glob copy kept .claude/, so (c) has no subject"
  rc=0; out="$(bash "$d/lossy/install-kit.sh" "$d/t-c" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(c) a lossy source exited $rc, want the refusal's 1"
  printf '%s\n' "$out" | grep -F 'missing  .claude/skills/start/SKILL.md' >/dev/null || cf "(c) the refusal does not name the missing .claude/skills/start/SKILL.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -E '^Next: .*unzip' >/dev/null || cf "(c) the Next: does not name unzip"
  [ ! -e "$d/t-c" ] || cf "(c) a refused install made the target"

  # (d) no sha256 tool: a PATH of the tools the installer names, and nothing else
  mkdir -p "$d/bin"
  for t in bash awk sed grep cp mv rm mkdir dirname cat cmp; do   # mv and rm: each file is copied to a temporary name, then moved into place
    p="$(command -v "$t")" && ln -s "$p" "$d/bin/$t" || _fixture_die "${FUNCNAME[0]}: no $t on PATH for (d)"
  done
  rc=0; out="$(PATH="$d/bin" "$d/bin/bash" "$src/install-kit.sh" "$d/t-d" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the install with no sha256 tool exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'its sha256 was not compared' >/dev/null || cf "(d) a presence-only check did not say so"
  [ -f "$d/t-d/.claude/skills/start/SKILL.md" ] || cf "(d) the install with no sha256 tool did not copy the dotfiles"

  # (e) a source that differs from its row
  if [ -n "$sha" ]; then
    printf '# changed\n' > "$src/README.md"
    rc=0; out="$(bash "$src/install-kit.sh" "$d/t-e" 2>&1)" || rc=$?
    [ "$rc" -eq 1 ] || cf "(e) a source that differs from its row exited $rc, want the refusal's 1"
    printf '%s\n' "$out" | grep -F 'differs  README.md' >/dev/null || cf "(e) the refusal does not name README.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ ! -e "$d/t-e" ] || cf "(e) a refused install made the target"
    printf '# readme\n' > "$src/README.md"
  fi

  # (g) the stub's scenario: what a glob copy left, then the installer run into it
  mkdir -p "$d/t-g"; cp -R "$src"/* "$d/t-g/"
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-g" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(g) an install into a folder holding the kit's non-dot rows, identical, exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -f "$d/t-g/.claude/skills/start/SKILL.md" ] && [ -f "$d/t-g/.gitignore" ] || cf "(g) the dotfiles were not installed beside the identical rows"
  printf '%s\n' "$out" | grep -F 'already in place' >/dev/null || cf "(g) the identical rows were not said to be already in place: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (h) one row that differs: still in the way, and only it is named
  mkdir -p "$d/t-h"; cp -R "$src"/* "$d/t-h/"; printf '# the adopters own\n' > "$d/t-h/README.md"
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-h" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(h) a folder holding a differing row exited $rc, want the refusal's 1"
  printf '%s\n' "$out" | grep -Fx '    README.md' >/dev/null || cf "(h) the refusal does not name the differing README.md: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -Fx '    scripts/tool.sh' >/dev/null && cf "(h) the refusal names an identical row as in the way"
  [ ! -e "$d/t-h/.claude" ] || cf "(h) a refused install wrote into the folder"

  # (i) a sha256 tool that exits 0 and hashes nothing
  if [ -n "$sha" ]; then
    mkdir -p "$d/fakesha"; printf '#!/bin/sh\nexit 0\n' > "$d/fakesha/shasum"; cp "$d/fakesha/shasum" "$d/fakesha/sha256sum"
    chmod +x "$d/fakesha/shasum" "$d/fakesha/sha256sum"
    rc=0; out="$(PATH="$d/fakesha:$PATH" bash "$src/install-kit.sh" "$d/t-i" 2>&1)" || rc=$?
    [ "$rc" -eq 1 ] || cf "(i) a sha256 tool that hashed nothing let the install exit $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    printf '%s\n' "$out" | grep -F 'matches its sha256' >/dev/null && cf "(i) the install claimed a sha256 match the tool never computed"
    [ ! -e "$d/t-i" ] || cf "(i) the install wrote before finding the tool hashed nothing"
  fi

  # (f) the stub's check, while the stub is the shipped one
  if [ -z "$(_tree_has_lived)" ]; then
    [ -n "$(awk 'BEGIN { RS = "" } index($0, ".claude/skills/start/SKILL.md") && index($0, "install-kit.sh") { print "y"; exit }' "$REAL_REPO_ROOT/AGENTS.md")" ] \
      || cf "(f) the bootstrap AGENTS.md has no paragraph naming .claude/skills/start/SKILL.md and install-kit.sh"
  fi
  rm -rf "${d:?}"
  [ -n "$sha" ] || L="$L (no sha256 tool on this host: (a) read presence only, (e) and (i) did not run)"
  finish "$L"
}

# =============================================================================
# CASE — AN EXPORTED CDPATH DOES NOT MISLEAD install-kit.sh OR setup.sh.
# bash searches CDPATH for a relative path and prints where it went, so a path captured from `cd` comes back twice, or names a
# folder of the same name elsewhere. Rows: (a) a relative script and target; (b) an absolute script and a relative target; (c) a
# CDPATH whose one entry holds a folder of the target's name; (d) setup.sh run as <folder>/setup.sh.
# =============================================================================
case_an_exported_cdpath_misleads_neither_install_kit_nor_setup() {
  cf_reset
  local L="install-kit.sh installs into the named relative folder and nowhere else, and setup.sh runs from a relative path, with CDPATH exported"
  local d src out rc p sha="" t row target cdp
  if [ ! -f "$REAL_REPO_ROOT/install-kit.sh" ] && _member_removed install-kit.sh; then skp_lived "$L" "install-kit.sh was deleted by this project (DELETE-IF-UNUSED)"; return; fi
  d="$(_tmp_make d kit-cdpath)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$d"
  d="$(cd "$d" && pwd -P)"
  src="$d/src"
  mkdir -p "$src/process" "$d/home" "$d/other/t-c" || _fixture_die "${FUNCNAME[0]}: the miniature kit was not made"
  printf '# readme\n' > "$src/README.md"
  cp "$REAL_REPO_ROOT/install-kit.sh" "$src/install-kit.sh"; chmod +x "$src/install-kit.sh"
  if command -v shasum >/dev/null 2>&1; then sha="shasum -a 256"; elif command -v sha256sum >/dev/null 2>&1; then sha="sha256sum"; fi
  { printf '# the miniature manifest\n'
    for p in README.md install-kit.sh; do
      if [ -n "$sha" ]; then t="$(cd "$src" && $sha "$p" | awk '{ print $1 }')"; else t="0000"; fi
      printf '%s  %s  KIT  -\n' "$t" "$p"
    done; } > "$src/process/KIT-MANIFEST"
  for row in a b c; do
    target="t-$row"; cdp=".:$d/home"; p=src/install-kit.sh
    [ "$row" != b ] || p="$src/install-kit.sh"
    [ "$row" != c ] || cdp="$d/other"
    rc=0; out="$(cd "$d" && CDPATH="$cdp" bash "$p" "$target" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "($row) the install exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ -f "$d/$target/README.md" ] && [ -f "$d/$target/process/KIT-MANIFEST" ] || cf "($row) the files are not in $target"
  done
  [ -z "$(cd "$d" && find . -name "*
*" -prune)" ] || cf "a folder whose name holds a newline was made"
  [ -z "$(ls -A "$d/other/t-c")" ] || cf "(c) the install wrote into the folder of the same name that CDPATH holds"
  # (d) setup.sh
  make_sandbox
  if [ -f "$SB_WORK/setup.sh" ]; then
    mkdir -p "$SB_TMP/x" && cp -R "$SB_WORK" "$SB_TMP/x/proj1" || _fixture_die "${FUNCNAME[0]}: no copy of the sandbox"
    printf '# progress\n\n## Log\n' > "$SB_TMP/x/proj1/progress.md"   # the sandbox has none, and setup.sh refuses a board without it
    rc=0; out="$(cd "$SB_TMP/x" && CDPATH=".:$d/home" bash proj1/setup.sh --kit-only 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "(d) setup.sh --kit-only exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ "$(git -C "$SB_TMP/x/proj1" config --get core.hooksPath)" = scripts/githooks ] || cf "(d) setup.sh did not wire the hooks"
  fi
  teardown
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — kit-init.sh --gate-command true SAYS THAT THE GATE CHECKS NOTHING.
# A gate that always exits 0 stamps and lands like a real one; the gate is the landing's control, so the closing output says
# so once, and names where a real gate goes. A real command draws no such line (the control).
# =============================================================================
case_kit_init_says_a_gate_of_true_checks_nothing() {
  cf_reset
  local L="kit-init.sh --gate-command true completes with one line saying the gate checks nothing and naming the GATES table, and a real command draws no such line"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc g
  for g in true /bin/echo; do
    kit_init_sandbox
    _neu_array "$SB_WORK/scripts/verify.sh" GATES
    publish_sandbox
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "$g" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "kit-init --gate-command $g exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
    if [ "$g" = true ]; then
      printf '%s\n' "$out" | grep -F 'checks nothing' | grep -F 'GATES' >/dev/null \
        || cf "--gate-command true drew no line saying the gate checks nothing and naming GATES: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-400)"
    else
      printf '%s\n' "$out" | grep -F 'checks nothing' >/dev/null && cf "(control) a real gate command drew the checks-nothing line"
    fi
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — A kit-init.sh WHOSE FIRST PUSH IS REFUSED SAYS WHAT COMES NEXT.
# A remote that refuses the trunk push (a protected branch, a pre-receive rule) stops kit-init after its
# initialization commit, with the self-check unrun, and a re-run refuses as "already lived". So the stop names
# the route: do not re-run, push by hand (the operator's act), then check-board.sh and the self-test, and the
# blocked-push regime (GIT-HOSTING.md § 6) and the kit's scope (§ 2). Rows: (a) a pre-receive that exits 1:
# exit 1, each part of the route, the commit local and not on the remote; (b) control, a remote that takes the
# push: exit 0 and none of the route.
# =============================================================================
case_kit_init_names_the_route_when_its_first_push_is_refused() {
  cf_reset
  local L="kit-init.sh whose first push the remote refuses exits 1 naming the route (do not re-run, the hand push as the operator's act, check-board.sh and the self-test, GIT-HOSTING.md § 6 and § 2), the commit kept local; a remote that takes the push prints none of it"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc pre row k
  for row in a b; do
    kit_init_sandbox
    publish_sandbox
    pre="$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")"
    if [ "$row" = a ]; then
      printf '#!/bin/sh\necho "protected branch: this fixture refuses every push" >&2\nexit 1\n' > "$SB_ORIGIN/hooks/pre-receive"
      chmod +x "$SB_ORIGIN/hooks/pre-receive"
    fi
    rc=0; out="$( cd "$SB_WORK" && ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
    if [ "$row" = a ]; then
      [ "$rc" -eq 1 ] || cf "(a) a refused first push exited $rc, not 1: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
      for k in 'Do not re-run kit-init.sh' "git -C '" "push origin $SB_TRUNK" "the operator's act" './scripts/check-board.sh' './scripts/test/run.sh' 'GIT-HOSTING.md § 6' 'GIT-HOSTING.md § 2'; do
        printf '%s\n' "$out" | grep -iF -- "$k" >/dev/null || cf "(a) the stop does not say '$k': $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-500)"
      done
      git -C "$SB_WORK" log -1 --format=%s 2>/dev/null | grep -F 'kit-init: initialize the kit' >/dev/null || cf "(a) the initialization commit is not the checkout's HEAD: $(git -C "$SB_WORK" log -1 --format=%s 2>/dev/null)"
      [ "$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")" = "$pre" ] || cf "(a) the remote's trunk moved although its pre-receive refuses every push"
    else
      [ "$rc" -eq 0 ] || cf "(b) control: kit-init exited $rc with a remote that takes the push: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
      printf '%s\n' "$out" | grep -iF 'Do not re-run kit-init.sh' >/dev/null && cf "(b) control: a push that succeeded printed the refused-push route"
    fi
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — kit-init.sh's day-one nits: a gate command that opens with an assignment, a
# tracked hat file, the first mint, the half-run recipe, a remote HEAD that names no branch, the help's exit 2.
#   (a) --gate-command "FOO=1 true" is refused at the preflight (exit 1), naming the assignment, HEAD unmoved;
#   (b) a hat file the repository tracks (committed, unmodified) is named by the self-check as tracked;
#   (c) a run's closing Next: mints the first issue from its stories: new-issue.sh with --prd and --stories;
#   (d) the half-run recipe (scripts/config.sh.bak left, a tracked change) says the stash takes the other
#       untracked files, and names git stash pop;
#   (e) a remote whose HEAD names a branch that does not exist: the refusal says so, beside the URL and access;
#   (f) --help's exit-2 sentence says any other bad value is refused with 1.
# =============================================================================
case_kit_init_day_one_nits_name_what_they_mean() {
  cf_reset
  local L="kit-init.sh refuses a gate command opening with an assignment, finds a tracked hat file, prints the first mint with --prd and --stories, says what the half-run stash takes and how it comes back, names a remote HEAD that names no branch, and its help says what exits 2"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc before

  # (a) a leading assignment: verify.sh would run FOO=1 as the command.
  kit_init_sandbox; _neu_array "$SB_WORK/scripts/verify.sh" GATES; publish_sandbox
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "FOO=1 true" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) --gate-command 'FOO=1 true' exited $rc, want the refusal's 1: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'FOO=1' | grep -F 'assignment' >/dev/null || cf "(a) the refusal does not name the leading assignment: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(a) HEAD moved during a refusal"
  teardown

  # (b) a tracked hat file, and (c) the closing Next: of the same run.
  kit_init_sandbox; _neu_array "$SB_WORK/scripts/verify.sh" GATES
  mkdir -p "$SB_WORK/.kit"; printf 'Dev\n' > "$SB_WORK/.kit/session-role"; git -C "$SB_WORK" add -f .kit/session-role >/dev/null 2>&1
  publish_sandbox
  git -C "$SB_WORK" ls-files --error-unmatch .kit/session-role >/dev/null 2>&1 || cf "(control) .kit/session-role is not tracked, so (b) has no subject"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command true 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep -F 'a hat declaration is invisible to git status' >/dev/null && cf "(b) a tracked hat file was reported invisible to git status"
  printf '%s\n' "$out" | grep -F '.kit/session-role' | grep -F 'is tracked' >/dev/null || cf "(b) the self-check does not name the tracked hat file: $(printf '%s' "$out" | grep -i 'hat' | tr '\n' '|' | cut -c1-300)"
  teardown
  kit_init_sandbox; _neu_array "$SB_WORK/scripts/verify.sh" GATES; publish_sandbox
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command true 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) control: kit-init --gate-command true exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F './scripts/new-issue.sh <slug> --id SBX-001' | grep -F -- '--prd PRD-001' | grep -F -- '--stories PRD-001-F1-S1' >/dev/null \
    || cf "(c) the first mint is not printed with --prd and --stories: $(printf '%s' "$out" | grep -F 'new-issue.sh' | tr '\n' '|' | cut -c1-300)"
  teardown

  # (d) the half-run recipe.
  kit_init_sandbox; publish_sandbox
  cp "$SB_WORK/scripts/config.sh" "$SB_WORK/scripts/config.sh.bak"; printf '# a stamp cut off\n' >> "$SB_WORK/scripts/config.sh"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep -F "git stash push --include-untracked -m 'kit-init half-run'" >/dev/null || cf "(d) control: the half-run recipe was not printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)"
  printf '%s\n' "$out" | grep -F 'git stash pop' >/dev/null || cf "(d) the half-run recipe does not name git stash pop"
  printf '%s\n' "$out" | grep -F 'other untracked files' >/dev/null || cf "(d) the half-run recipe does not say the stash takes the other untracked files"
  teardown

  # (e) a remote whose HEAD names a branch that does not exist.
  kit_init_sandbox; publish_sandbox
  git -C "$SB_ORIGIN" symbolic-ref HEAD refs/heads/no-such-branch >/dev/null 2>&1
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(e) control: kit-init accepted a remote whose HEAD names no branch"
  printf '%s\n' "$out" | grep -F "cannot read the remote's own HEAD" | grep -F 'does not exist yet' >/dev/null \
    || cf "(e) the refusal does not say the remote's HEAD may name a branch that does not exist yet: $(printf '%s' "$out" | grep -F "own HEAD" | tr '\n' '|' | cut -c1-300)"
  teardown

  # (f) --help's exit 2.
  kit_init_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --help 2>&1)"
  printf '%s\n' "$out" | grep -F 'Exit status:' | grep -F 'any other bad value' >/dev/null \
    || cf "(f) --help's exit-2 sentence does not say any other bad value is refused with 1: $(printf '%s' "$out" | grep -F 'Exit status:' | cut -c1-300)"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — install-kit.sh REQUIRES THE SCRIPTS EXECUTABLE, AND A COPY CUT SHORT LEAVES NO PARTIAL FILE.
# Operand: the shipped install-kit.sh, run from a miniature kit (a script, a hook, a README, a manifest of real rows).
#   (a) the source's scripts/tool.sh lost its executable bit (a lossy unpack): refused before anything is written,
#       naming it as not executable; the target not made;
#   (b) a copy cut short at README.md (a cp that writes part of the file and fails): no partial README.md is left
#       in the target, and a run again completes the install, exit 0, README.md with the kit's bytes.
# =============================================================================
case_install_kit_requires_the_scripts_executable_and_a_cut_short_copy_leaves_no_partial_file() {
  cf_reset
  local L="install-kit.sh refuses a source whose scripts lost their executable bit, naming it, and a copy cut short leaves no partial file, so a run again completes it"
  local inst="$REAL_REPO_ROOT/install-kit.sh" d src out rc p sha="" t realcp
  if [ ! -f "$inst" ]; then
    if _member_removed install-kit.sh; then skp_lived "$L" "install-kit.sh was deleted by this project (DELETE-IF-UNUSED)"; return; fi
    cf "install-kit.sh is not at the tree's root"; finish "$L"; return
  fi
  d="$(_tmp_make d kit-install-bits)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$d"
  src="$d/src"
  mkdir -p "$src/scripts/githooks" "$src/process" || _fixture_die "${FUNCNAME[0]}: the miniature kit was not made"
  printf '# readme\n%s\n' "$(printf 'line %s\n' 1 2 3 4 5 6 7 8)" > "$src/README.md"
  printf '#!/usr/bin/env bash\necho tool\n' > "$src/scripts/tool.sh"; chmod +x "$src/scripts/tool.sh"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$src/scripts/githooks/pre-commit"; chmod +x "$src/scripts/githooks/pre-commit"
  cp "$inst" "$src/install-kit.sh"; chmod +x "$src/install-kit.sh"
  if command -v shasum >/dev/null 2>&1; then sha="shasum -a 256"; elif command -v sha256sum >/dev/null 2>&1; then sha="sha256sum"; fi
  { printf '# the miniature manifest\n'
    for p in README.md install-kit.sh scripts/tool.sh scripts/githooks/pre-commit; do
      if [ -n "$sha" ]; then t="$(cd "$src" && $sha "$p" | awk '{ print $1 }')"; else t="0000"; fi
      printf '%s  %s  KIT  -\n' "$t" "$p"
    done; } > "$src/process/KIT-MANIFEST"

  # (a) a script that lost its executable bit in the source.
  chmod -x "$src/scripts/tool.sh"
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-a" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a source whose script lost its executable bit exited $rc, want the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'not executable  scripts/tool.sh' >/dev/null || cf "(a) the refusal does not name scripts/tool.sh as not executable: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$d/t-a" ] || cf "(a) a refused install made the target"
  chmod +x "$src/scripts/tool.sh"

  # (b) a copy cut short: a cp that writes the first line of README.md and fails.
  realcp="$(command -v cp)" || _fixture_die "${FUNCNAME[0]}: no cp on PATH"
  mkdir -p "$d/cutcp"
  printf '#!/bin/sh\nfor a in "$@"; do last="$a"; done\ncase "$*" in *README.md*) head -1 "%s/README.md" > "$last"; exit 1 ;; esac\nexec "%s" "$@"\n' "$src" "$realcp" > "$d/cutcp/cp"
  chmod +x "$d/cutcp/cp"
  rc=0; out="$(PATH="$d/cutcp:$PATH" bash "$src/install-kit.sh" "$d/t-b" 2>&1)" || rc=$?
  [ "$rc" -eq 3 ] || cf "(b) control: the cut-short copy exited $rc, want the copy step's 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$d/t-b/README.md" ] || cf "(b) a copy cut short left a partial README.md in the target"
  rc=0; out="$(bash "$src/install-kit.sh" "$d/t-b" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a run again after a copy cut short exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$src/README.md" "$d/t-b/README.md" || cf "(b) the run again did not leave README.md with the kit's bytes"
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — setup.sh WIRES NO HOOKS FROM A KIT BELOW THE REPOSITORY'S ROOT.
# core.hooksPath is the whole repository's: a kit in a subfolder of another repository would set it for files that are
# not the kit's (kit-init refuses the same state). Rows: (a) a kit folder inside an outer repository: setup.sh --kit-only
# leaves the outer core.hooksPath unset and names the repository root; (b) control: at the repository's root it wires it.
# =============================================================================
case_setup_wires_no_hooks_from_a_kit_below_the_repository_root() {
  cf_reset
  local L="setup.sh --kit-only sets core.hooksPath only where the kit's root is the repository's root, and names the root where it is not"
  make_sandbox
  if [ ! -f "$SB_WORK/setup.sh" ]; then skp "$L" "setup.sh absent"; teardown; return; fi
  local outer="$SB_TMP/outer" out
  git init -q "$outer" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: no outer repository"
  cp -R "$SB_WORK" "$outer/kit"; rm -rf "$outer/kit/.git"
  out="$( cd "$outer/kit" && ./setup.sh --kit-only 2>&1 )"
  [ -z "$(git -C "$outer" config --get core.hooksPath 2>/dev/null)" ] || cf "(a) setup.sh set core.hooksPath on a repository whose root is not the kit's: $(git -C "$outer" config --get core.hooksPath)"
  printf '%s\n' "$out" | grep -F 'is not the repository root' >/dev/null || cf "(a) setup.sh does not name the repository root: $(printf '%s' "$out" | grep -i 'hook' | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" config --unset core.hooksPath >/dev/null 2>&1 || true
  out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )"
  [ "$(git -C "$SB_WORK" config --get core.hooksPath 2>/dev/null)" = scripts/githooks ] || cf "(b) control: setup.sh did not wire core.hooksPath at the repository's root: $(printf '%s' "$out" | grep -i 'hook' | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — check-board.sh IN NO GIT REPOSITORY SAYS SO AND NAMES git init.
# A report about a folder with no repository reads nothing; its arms skip one by one and no line says why.
# Rows: (a) a copy of the scripts in a folder that is no repository: the header says so and names git init;
# (b) control: in the sandbox's repository, no such line.
# =============================================================================
case_check_board_in_no_repository_names_git_init() {
  cf_reset
  local L="check-board.sh run from a folder that is no git repository says so in its header and names git init, and a repository's report has no such line"
  make_sandbox
  publish_sandbox
  local loose="$SB_TMP/loose" out
  mkdir -p "$loose"; cp -R "$SB_WORK/scripts" "$loose/scripts"
  if git -C "$loose" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    cf "(control) the scratch directory is inside a repository, so (a) has no subject"
  else
    out="$(env -u CLAUDE_PROJECT_DIR "$loose/scripts/check-board.sh" 2>&1)"
    printf '%s\n' "$out" | sed -n '1,8p' | grep -F 'NOT A GIT REPOSITORY' | grep -F 'git init' >/dev/null \
      || cf "(a) the header does not say there is no repository and name git init: $(printf '%s' "$out" | sed -n '1,6p' | tr '\n' '|' | cut -c1-400)"
  fi
  # (a2) the arms do read the folder's files, so the header does not say they read nothing
  [ -z "${out:-}" ] || printf '%s\n' "$out" | grep -F 'NOT A GIT REPOSITORY' | grep -F "this folder's files only" >/dev/null \
    || cf "(a2) the header does not say what the arms read in a folder with no repository: $(printf '%s' "$out" | sed -n '1,6p' | tr '\n' '|' | cut -c1-400)"
  out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/check-board.sh 2>&1 )"
  printf '%s\n' "$out" | grep -F 'NOT A GIT REPOSITORY' >/dev/null && cf "(b) a repository's report says it is no repository"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE FOUR SCRIPTS A PERSON RUNS FIRST STOP IN A WINDOWS SHELL, NAME WSL 2 AND CHANGE NOTHING.
# In Git Bash git writes a folder as C:/x where bash calls it /c/x, so day one stopped half way, with commits made. Operands: install-kit.sh, setup.sh,
# scripts/kit-init.sh and scripts/kit-upgrade.sh, with a stand-in `uname` first on PATH:
#   (a) uname -s of Git Bash, MSYS2 and Cygwin: exit 1, the shell named, a Next: with wsl --install, ~/ and /mnt/c;  (b) the same with a uname that is
#   absent or fails and bash's own OSTYPE msys;  (c) nothing written: no commit, no hooks path, no change in the tree, no target folder;
#   (d) --help is still answered;  (e) control: uname -s Linux, and kit-init and setup.sh go on to their own checks.
# =============================================================================
case_the_first_scripts_stop_in_a_windows_shell_and_name_wsl_2() {
  cf_reset
  local L="install-kit.sh, setup.sh, kit-init.sh and kit-upgrade.sh, started in Git Bash, MSYS2 or Cygwin (uname -s, or bash's OSTYPE where uname does not answer), exit 1 before anything is written and name WSL 2 as the route; --help is answered there, and on Linux none of them says it"
  make_sandbox
  publish_sandbox   # committed, so that (c) sees a change inside a folder
  local bin="$SB_TMP/uname-bin" new="$SB_TMP/new-project" head hp st sys ost s out rc inst=""
  mkdir -p "$bin"
  if [ -f "$REAL_REPO_ROOT/install-kit.sh" ]; then inst=install; elif ! _member_removed install-kit.sh; then cf "install-kit.sh is not at the tree's root"; fi
  _win_uname() { if [ -n "$1" ]; then printf '#!/bin/sh\necho %s\n' "$1"; else printf '#!/bin/sh\nexit 127\n'; fi > "$bin/uname"; chmod +x "$bin/uname"; }
  _win_run() {   # <script> <OSTYPE> [--help] -> out, rc
    local -a c=()
    case "$1" in
      install) c=(bash "$REAL_REPO_ROOT/install-kit.sh" "${3:-$new}") ;;
      setup)   c=(./setup.sh "${3:---kit-only}") ;;
      init)    c=(./scripts/kit-init.sh --trunk "$SB_TRUNK" ${3:+"$3"}) ;;
      upgrade) c=(./scripts/kit-upgrade.sh --into "$SB_WORK" ${3:+"$3"}) ;;
    esac
    rc=0; out="$( cd "$SB_WORK" && PATH="$bin:$PATH" OSTYPE="$2" "${c[@]}" </dev/null 2>&1 )" || rc=$?
  }
  head="$(git -C "$SB_WORK" rev-parse HEAD)"; hp="$(git -C "$SB_WORK" config core.hooksPath || true)"; st="$(git -C "$SB_WORK" status --porcelain)"
  while IFS='|' read -r sys ost; do
    _win_uname "$sys"
    for s in $inst setup init upgrade; do
      _win_run "$s" "$ost"
      [ "$rc" -eq 1 ] || cf "(a,b) $s with uname '$sys', OSTYPE '$ost': exit $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      case "$out" in *"Git Bash"*"Nothing was changed"*"Next: "*"wsl --install"*"~/"*"/mnt/c"*) ;; *) cf "(a,b) $s with uname '$sys', OSTYPE '$ost' does not name the shell and the route to WSL 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
    done
  done <<'EOF'
MINGW64_NT-10.0-26100|linux-gnu
MSYS_NT-10.0-26100|linux-gnu
CYGWIN_NT-10.0-26100|linux-gnu
|msys
|cygwin
EOF
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head" ] || cf "(c) a commit was made"
  [ "$(git -C "$SB_WORK" config core.hooksPath || true)" = "$hp" ] || cf "(c) core.hooksPath was set"
  [ "$(git -C "$SB_WORK" status --porcelain)" = "$st" ] || cf "(c) the tree changed: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|' | cut -c1-200)"
  [ ! -e "$new" ] || cf "(c) install-kit.sh made its target folder"
  _win_uname MINGW64_NT-10.0-26100
  for s in $inst setup init upgrade; do
    _win_run "$s" msys --help
    [ "$rc" -eq 0 ] || cf "(d) $s --help in Git Bash: exit $rc, want 0"
  done
  _win_uname Linux
  for s in setup init; do
    _win_run "$s" linux-gnu
    case "$out" in *"Git Bash"*) cf "(e) $s on Linux says it is in Git Bash" ;; esac
  done
  case "$out" in *"--prefix is required"*) ;; *) cf "(e) kit-init.sh on Linux did not reach its own preflight (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  unset -f _win_uname _win_run
  finish "$L"
  teardown
}
