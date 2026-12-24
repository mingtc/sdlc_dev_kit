# KIT-CLASS: MIXED — self-test harness, the module lifecycle (enable, disable, resume). See
# process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/modules.sh — sourced by scripts/test/run.sh, never run on its own.
# scripts/module.sh and scripts/lib/modules.sh, driven over the module the kit ships as its template
# (modules/example) and over small fabricated ones. Each case enables as an adopter would, looks at what
# was placed and recorded, takes it back, and proves the tree is as it was. The helpers are in
# lib/modules.sh. A project that deleted modules/example/ has its example cases N/A (the file named in
# the reason); the program being absent is never N/A, because it ships with the kit.
# =============================================================================

# =============================================================================
# CASE — DISABLE KEEPS, AND NAMES, WHAT THE PROJECT EDITED; A KEPT FILE BLOCKS A RE-ENABLE UNTIL IT IS DEALT WITH.
# =============================================================================
case_module_disable_reports_and_keeps_an_edited_file() {
  cf_reset
  local L="module.sh disable removes each file and block still byte-equal to what enable wrote, keeps and names an edited file and an edited block, records what it kept, and a re-enable then refuses before writing, naming the leftovers as its own"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local s1="$SB_TMP/snap1" s2="$SB_TMP/snap2" f
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "enable exited $_md_rc: $_md_out"; finish "$L"; teardown; return; }
  printf 'a line the project added\n' >> "$SB_WORK/.claude/roles/example.md"
  perl -pi -e 's/^(\| The example module.s gate.*)$/$1\n| the project row | `x` | y |/' "$SB_WORK/PROJECT.md"
  grep -F 'the project row' "$SB_WORK/PROJECT.md" >/dev/null || _fixture_die "${FUNCNAME[0]}: the block edit was not planted."
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -E '^  edited +\.claude/roles/example.md' >/dev/null || cf "(a) status does not show the edited role doc as edited: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -E '^  edited +PROJECT.md' >/dev/null || cf "(a) status does not show the edited block as edited"

  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(b) disable exited $_md_rc: $_md_out"
  printf '%s\n' "$_md_out" | grep -F 'KEPT' >/dev/null || cf "(b) disable does not say it kept anything: $_md_out"
  printf '%s\n' "$_md_out" | grep -F '.claude/roles/example.md' >/dev/null || cf "(b) disable does not name the kept role doc"
  printf '%s\n' "$_md_out" | grep -F 'PROJECT.md' >/dev/null || cf "(b) disable does not name the kept block"
  grep -F 'a line the project added' "$SB_WORK/.claude/roles/example.md" >/dev/null || cf "(b) the edited role doc was changed or deleted"
  grep -F 'the project row' "$SB_WORK/PROJECT.md" >/dev/null || cf "(b) the edited block was changed or deleted"
  for f in .claude/skills/example-skill/SKILL.md scripts/check-board.d/50-example.sh process/roles.d/example process/evidence-kinds.d/example scripts/move-check.d/in_progress/50-example.sh; do
    [ -e "$SB_WORK/$f" ] && cf "(b) $f, still byte-equal to what enable wrote, was not removed"
  done
  grep -E '^kept example ' "$SB_WORK/process/MODULES" >/dev/null || cf "(b) process/MODULES keeps no 'kept example' record of the two files disable left"
  grep -E '^module example ' "$SB_WORK/process/MODULES" >/dev/null && cf "(b) process/MODULES still records example as enabled"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -F 'not enabled' >/dev/null || cf "(b) the module is still recorded as enabled after disable"

  # (c) a re-enable refuses on the kept files, writing nothing.
  _md_snap "$SB_WORK" > "$s1"
  _md_mod enable example
  [ "$_md_rc" -ne 0 ] || cf "(c) enable took over an edited file the module no longer owns (exit 0)"
  printf '%s\n' "$_md_out" | grep -F 'Next:' >/dev/null || cf "(c) the refusal carries no Next: line: $_md_out"
  printf '%s\n' "$_md_out" | grep -F '.claude/roles/example.md' >/dev/null || cf "(c) the refusal does not name the file in the way"
  printf '%s\n' "$_md_out" | grep -F 'left by an earlier disable' >/dev/null || cf "(c) the refusal does not say the file is a leftover of this module's own disable: $_md_out"
  _md_snap "$SB_WORK" > "$s2"
  cmp -s "$s1" "$s2" || cf "(c) the refused enable changed the tree"
  [ "$(_md_recs module-enable-conflict)" -ge 1 ] || cf "(c) the refusal left no refusal=module-enable-conflict record"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — ENABLE REFUSES BEFORE IT WRITES, NAMES THE NEXT STEP, AND THE CLI SHAPE HOLDS.
#   One arm per refusal the contract names; each asserts the tree did not move and a record was left.
# =============================================================================
case_module_enable_refuses_before_writing_and_names_the_next_step() {
  cf_reset
  local L="module.sh enable refuses an unknown module, a path that is not the module's, a core file, a missing slot, a host with no final newline and a manifest that does not read — each with a Next: line, a record and nothing written — and refuses a bad option with status 2"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1"
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  _md_snap "$SB_WORK" > "$s0"
  # _md_refused <tag> <fragment the message must carry> <rule>
  _md_refused() {
    [ "$_md_rc" -eq 1 ] || cf "($1) exited $_md_rc, want 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F 'Next:' >/dev/null || cf "($1) no Next: line"
    printf '%s\n' "$_md_out" | grep -F -- "$2" >/dev/null || cf "($1) the message does not carry '$2': $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    [ "$(_md_recs "$3")" -ge 1 ] || cf "($1) no refusal=$3 record"
    _md_snap "$SB_WORK" > "$s1"
    cmp -s "$s0" "$s1" || cf "($1) the refusal changed the tree: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"
  }

  _md_mod enable no-such-module;                                   _md_refused unknown "no-such-module" module-unknown
  _md_mod enable Bad_Name;                                         _md_refused badname "Bad_Name" module-name-bad

  # a path that exists and differs
  mkdir -p "$SB_WORK/.claude/roles"; printf 'mine\n' > "$SB_WORK/.claude/roles/example.md"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused conflict ".claude/roles/example.md" module-enable-conflict
  rm -f "$SB_WORK/.claude/roles/example.md"; rmdir "$SB_WORK/.claude/roles" 2>/dev/null

  # a file the kit itself ships
  mkdir -p "$SB_WORK/process"
  printf '%s  %s  KIT\n' "$(printf '%064d' 0)" ".claude/roles/example.md" > "$SB_WORK/process/KIT-MANIFEST"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused core "one of the kit's own files" module-enable-conflict
  rm -f "$SB_WORK/process/KIT-MANIFEST"

  # a missing slot
  cp "$SB_WORK/PROJECT.md" "$SB_TMP/PROJECT.keep"; grep -v 'KIT-MODULES:gates' "$SB_TMP/PROJECT.keep" > "$SB_WORK/PROJECT.md"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused slot "KIT-MODULES:gates" module-enable-conflict
  # a host with no final newline
  printf '# PROJECT.md (sandbox)\n\n<!-- KIT-MODULES:gates the slot -->' > "$SB_WORK/PROJECT.md"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused newline "does not end with a newline" module-enable-conflict
  cp "$SB_TMP/PROJECT.keep" "$SB_WORK/PROJECT.md"

  # a manifest that does not read: an unknown key; a source carrying an armed name; two entries on one path
  cp "$SB_WORK/modules/example/module.manifest" "$SB_TMP/manifest.keep"
  printf 'frobnicate: yes\n' >> "$SB_WORK/modules/example/module.manifest"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused key "frobnicate" module-manifest-bad
  mkdir -p "$SB_WORK/modules/example/.claude"; printf 'x\n' > "$SB_WORK/modules/example/.claude/f.md"
  cp "$SB_TMP/manifest.keep" "$SB_WORK/modules/example/module.manifest"; printf 'file: .claude/f.md -> docs-example/f.md\n' >> "$SB_WORK/modules/example/module.manifest"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused armed "a harness reads" module-manifest-bad
  rm -rf "$SB_WORK/modules/example/.claude"
  cp "$SB_TMP/manifest.keep" "$SB_WORK/modules/example/module.manifest"; printf 'file: gates.md -> process/roles.d/example\n' >> "$SB_WORK/modules/example/module.manifest"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example;                                          _md_refused dup "process/roles.d/example" module-manifest-bad
  cp "$SB_TMP/manifest.keep" "$SB_WORK/modules/example/module.manifest"

  # the CLI shape
  _md_mod --not-a-real-flag
  [ "$_md_rc" -eq 2 ] || cf "(shape) an unknown option exited $_md_rc, want 2"
  printf '%s\n' "$_md_out" | grep -F -- '--not-a-real-flag' >/dev/null || cf "(shape) the refusal does not name the option"
  _md_mod enable
  [ "$_md_rc" -eq 2 ] || cf "(shape) enable with no name exited $_md_rc, want 2"
  _md_mod frobnicate
  [ "$_md_rc" -eq 2 ] || cf "(shape) an unknown command exited $_md_rc, want 2"
  _md_mod list extra
  [ "$_md_rc" -eq 1 ] || cf "(shape) a surplus positional exited $_md_rc, want 1"
  _md_mod --help list extra
  [ "$_md_rc" -eq 0 ] || cf "(shape) --help after other arguments exited $_md_rc, want 0"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — ENABLE REFUSES, BEFORE WRITING, A MODULE WHOSE EXTENSION POINT HAS NO READER IN THIS PROJECT'S COPY OF THE KIT.
#   A project that took an older kit and then enabled a module would get a check that is placed and never
#   run. For each point a module can use, the file that reads it is damaged in the sandbox (its token cut
#   out), and enable must refuse naming that file, with a Next: line and nothing written; restored, the
#   same enable succeeds. The ablation is the whole case: it is the question "does the reader exist" asked
#   of one file at a time.
# =============================================================================
case_module_enable_refuses_a_point_whose_reader_is_missing_from_this_copy_of_the_kit() {
  cf_reset
  local L="module.sh enable refuses, naming the file to merge, with a Next: line and nothing written, when this project's copy of the kit lacks the reader of a point the module uses (the hook's role layer, the QA gate's kinds and cell checks, check-board's arm loop, the mover's checks, the mint's fragments, the template's slot line) — and enables once the reader is back"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" row file token keep="$SB_TMP/reader.keep"
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  # <file>|<token the reader carries> — the readers example's points need. Each file is cut at its token.
  local readers="scripts/githooks/commit-msg|kit_role_extend
scripts/check-board.sh|kit_role_extend
scripts/lib/role-set.sh|roles.d
scripts/lib/qa-gate.sh|kit_qa_evidence_kinds
scripts/lib/qa-gate.sh|qa-cell.d
scripts/lib/addon-check.sh|kit_move_checks
scripts/lib/addon-check.sh|kit_addon_check_run
scripts/lib/card-head.sh|kit_card_fragments
scripts/check-board.sh|check-board.d
scripts/move-issue.sh|kit_move_checks
scripts/subtask.sh|kit_move_checks
scripts/new-prd.sh|kit_card_fragments
scripts/new-issue.sh|kit_card_fragments
scripts/new-bug.sh|kit_card_fragments
scripts/new-refactor.sh|kit_card_fragments
scripts/subtask.sh|kit_card_fragments
.claude/templates/PRD.template.md|KIT-MODULES:story-fields"
  # (control) with every reader in place the module enables, so every refusal below is the damage's.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "(control) enable refused with every reader in place (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"; finish "$L"; teardown; return; }
  _md_mod disable example
  _md_snap "$SB_WORK" > "$s0"
  while IFS='|' read -r file token; do
    [ -n "$file" ] || continue
    [ -f "$SB_WORK/$file" ] || _fixture_die "${FUNCNAME[0]}: $file is not in the sandbox, so its reader cannot be damaged."
    grep -qF -- "$token" "$SB_WORK/$file" || _fixture_die "${FUNCNAME[0]}: $file does not carry '$token' to begin with."
    cp "$SB_WORK/$file" "$keep"
    # Cut every occurrence of the token, leaving the file otherwise as it was.
    TOKEN="$token" perl -pi -e 'BEGIN { $t = $ENV{TOKEN} } s/\Q$t\E/CUT-BY-THE-CASE/g' "$SB_WORK/$file"
    grep -qF -- "$token" "$SB_WORK/$file" && _fixture_die "${FUNCNAME[0]}: the token '$token' survived the cut in $file."
    _md_snap "$SB_WORK" > "$s0"
    _md_mod enable example
    row="$file ($token)"
    [ "$_md_rc" -eq 1 ] || cf "($row) enable was not refused with status 1 (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F "$file" >/dev/null || cf "($row) the refusal does not name $file"
    printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null || cf "($row) the refusal carries no Next: line"
    printf '%s\n' "$_md_out" | grep -F 'NOTHING WAS CHANGED' >/dev/null || cf "($row) the refusal does not say nothing was changed"
    [ "$(_md_recs module-reader-missing)" -ge 1 ] || cf "($row) no refusal=module-reader-missing record"
    _md_snap "$SB_WORK" > "$s1"
    cmp -s "$s0" "$s1" || cf "($row) the refused enable changed the tree: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"
    cp "$keep" "$SB_WORK/$file"
    rm -rf "$SB_TMP/records"
  done <<READERS_EOF
$readers
READERS_EOF

  # A reader that is absent altogether is the same refusal.
  cp "$SB_WORK/scripts/lib/addon-check.sh" "$keep"; rm -f "$SB_WORK/scripts/lib/addon-check.sh"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'scripts/lib/addon-check.sh is absent' >/dev/null; } || cf "(absent) a missing reader file was not refused by name (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  cp "$keep" "$SB_WORK/scripts/lib/addon-check.sh"

  # The refactor route is an option day one lets a project delete: the manifest marks its script, and its absence stops nothing. The mark is what
  # decides: with none, and for a script it does not carry, an absent reader is refused; the route's script back in an older copy is refused too.
  local man="$SB_WORK/process/KIT-MANIFEST"
  cp "$SB_WORK/scripts/new-refactor.sh" "$keep"; rm -f "$SB_WORK/scripts/new-refactor.sh" "$man"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'scripts/new-refactor.sh is absent' >/dev/null; } || cf "(option) with no manifest an absent new-refactor.sh was not refused (exit $_md_rc)"
  printf '0  scripts/new-refactor.sh  KIT  DELETE-IF-UNUSED\n0  scripts/new-bug.sh  KIT  -\n' > "$man"
  _md_mod enable example
  { [ "$_md_rc" -eq 0 ] && printf '%s\n' "$_md_out" | grep -F "scripts/new-refactor.sh was deleted as unused. If it comes back, take it from this kit's release" >/dev/null; } \
    || cf "(option) with new-refactor.sh deleted as unused, enable exited $_md_rc or does not say what its return needs: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  cp "$keep" "$SB_WORK/scripts/new-refactor.sh"
  ( cd "$SB_WORK" && ./scripts/new-refactor.sh back --id "$SB_PREFIX-739" --prd n/a ) >/dev/null 2>&1
  grep -F "$(sed -n '/./{p;q;}' "$SB_WORK/modules/example/fragments/issue-sign-off.txt")" "$SB_WORK/progress/todo/$SB_PREFIX-739-back.md" >/dev/null 2>&1 || cf "(option) the script back from this kit writes a card without the module's text"
  rm -f "$SB_WORK/progress/todo/$SB_PREFIX-739-back.md"
  _md_mod disable example
  sed 's/kit_card_fragments/cut/g' "$keep" > "$SB_WORK/scripts/new-refactor.sh"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'scripts/new-refactor.sh does not carry' >/dev/null; } || cf "(option) an older copy of new-refactor.sh was not refused (exit $_md_rc)"
  cp "$keep" "$SB_WORK/scripts/new-refactor.sh"
  cp "$SB_WORK/scripts/new-bug.sh" "$keep"; rm -f "$SB_WORK/scripts/new-bug.sh"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'scripts/new-bug.sh is absent' >/dev/null; } || cf "(option) an absent new-bug.sh, which is no option, was not refused (exit $_md_rc)"
  cp "$keep" "$SB_WORK/scripts/new-bug.sh"; rm -f "$man"

  # A move check for done/ needs the archive sweep to run it: archive.sh is a reader like the others.
  mkdir -p "$SB_WORK/modules/dn"
  printf 'name: dn\nversion: 0.1.0\npurpose: A fabricated module with a done/ move check.\nmove-check: c.sh -> done/50-x.sh\n' > "$SB_WORK/modules/dn/module.manifest"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$SB_WORK/modules/dn/c.sh"
  cp "$SB_WORK/scripts/archive.sh" "$keep"
  TOKEN=kit_move_checks perl -pi -e 'BEGIN { $t = $ENV{TOKEN} } s/\Q$t\E/CUT-BY-THE-CASE/g' "$SB_WORK/scripts/archive.sh"
  _md_mod enable dn
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'scripts/archive.sh' >/dev/null && printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null; } \
    || cf "(done) a done/ move check was not refused when archive.sh does not run it (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  cp "$keep" "$SB_WORK/scripts/archive.sh"
  _md_mod enable dn
  [ "$_md_rc" -eq 0 ] || cf "(done) the done/ move check was refused with archive.sh's reader back (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod disable dn

  # A module that uses none of the points needs none of the readers: a plain file module enables over a
  # project whose copy of the kit has none of them.
  mkdir -p "$SB_WORK/modules/plain"
  printf 'name: plain\nversion: 0.1.0\npurpose: A fabricated module with one file.\nfile: f.txt -> plain/f.txt\n' > "$SB_WORK/modules/plain/module.manifest"
  printf 'f\n' > "$SB_WORK/modules/plain/f.txt"
  TOKEN=kit_role_extend perl -pi -e 'BEGIN { $t = $ENV{TOKEN} } s/\Q$t\E/CUT/g' "$SB_WORK/scripts/githooks/commit-msg"
  _md_mod enable plain
  [ "$_md_rc" -eq 0 ] || cf "(plain) a module using no extension point was refused for a reader it does not need (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod disable plain

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE KILL STAND-INS KILL THE PROCESS UNDER TEST, NOT EVERY ANCESTOR WHOSE COMMAND TEXT NAMES A SCRIPT.
#   An ancestor whose command line only names a script is not the program under test, and a stand-in that matched
#   on command text killed it too. The stand-in kills the process the case MARKED (the pid it recorded) and the
#   processes between it and the stand-in, and nothing above. The decoy here is a script whose file name carries
#   the text, run as the marked program's parent.
# =============================================================================
case_the_kill_stand_ins_kill_only_the_marked_process_and_its_branch() {
  cf_reset
  local L="a kill stand-in SIGKILLs the process the case marked and the processes between it and the stand-in, not an ancestor above it whose command line only names kit-upgrade.sh, and does not kill when the marked process is not an ancestor"
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the stand-in cannot walk the process tree"; return; }
  make_sandbox
  local kd="$SB_TMP/kd" st
  mkdir -p "$kd"; : > "$kd/a.txt"
  _md_make_kill_shim
  # the program under test: one move the stand-in aims at, then a mark that must never be written
  cat > "$kd/under-test.sh" <<'UT_EOF'
#!/bin/bash
mv "$KD/a.txt" "$KD/target"
echo ran-on > "$KD/after"
UT_EOF
  # the decoy: its file name carries the text a text-matching stand-in looks for; it runs the marked program
  cat > "$kd/decoy-kit-upgrade.sh" <<'DC_EOF'
#!/bin/bash
rc=0
env KD="$KD" KILL_PID_FILE="$KD/pid" KILL_ON=target PATH="$KD/shim:$PATH" \
  bash -c 'echo $$ > "$KILL_PID_FILE"; exec "$@"' _ bash "$KD/under-test.sh" || rc=$?
echo "$rc" > "$KD/decoy-status"
DC_EOF
  ln -s "$SB_TMP/shim" "$kd/shim"
  (cd "$kd" && KD="$kd" bash "$kd/decoy-kit-upgrade.sh" >/dev/null 2>&1) || true
  [ -f "$kd/decoy-status" ] || cf "(a) the ancestor whose command line names kit-upgrade.sh was killed with the program under test"
  [ "$(cat "$kd/decoy-status" 2>/dev/null)" = 137 ] || cf "(a) the marked program did not die by SIGKILL (status '$(cat "$kd/decoy-status" 2>/dev/null)', want 137)"
  [ -e "$kd/after" ] && cf "(a) the marked program kept running after the move the stand-in aims at"
  [ -e "$kd/target" ] && cf "(a) the move the stand-in aims at was made, so nothing was killed before it"

  # (b) a mark that is not an ancestor: nothing is killed, and the move goes through.
  rm -f "$kd/after" "$kd/target" "$kd/decoy-status"; : > "$kd/a.txt"
  echo 999999 > "$kd/pid2"
  st=0
  env KD="$kd" KILL_PID_FILE="$kd/pid2" KILL_ON=target PATH="$kd/shim:$PATH" bash "$kd/under-test.sh" >/dev/null 2>&1 || st=$?
  [ "$st" -eq 0 ] || cf "(b) the program was killed or failed (status $st) though the marked pid is not one of its ancestors"
  [ -e "$kd/after" ] || cf "(b) the program did not run to its end though the marked pid is not one of its ancestors"
  [ -e "$kd/target" ] || cf "(b) the move was not made though the marked pid is not one of its ancestors"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A KILLED ENABLE IS FINISHED BY RUNNING IT AGAIN, OR TAKEN BACK BY DISABLE, AND LEAVES NOTHING TO DELETE BY HAND.
#   The kill is real: a stand-in for mv, first on PATH, SIGKILLs the module.sh process tree at the move that
#   would place a chosen file, so nothing runs after it (no trap, no cleanup). Enable writes its record
#   ahead of the files, as `pending`, one row before each path; the rerun trusts those rows, and only
#   those, to tell its own files from the project's.
# =============================================================================
case_a_killed_enable_is_finished_by_enable_or_taken_back_by_disable() {
  cf_reset
  local L="an enable killed part-way (SIGKILL at the move of one file) leaves a pending record and a part-placed tree; running enable again finishes it to the tree a clean enable leaves; disable takes it back to the bytes from before; a file the project changed meanwhile is refused by name, not adopted, and kept by disable; no stray temporary file remains"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the stand-in cannot find the process tree to kill"; return; }
  _md_sandbox
  local s0="$SB_TMP/snap0" sr="$SB_TMP/snap-resumed" sc="$SB_TMP/snap-clean" s1="$SB_TMP/snap1" shim="$SB_TMP/shim" victim="scripts/check-board.d/50-example.sh"
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  _md_make_kill_shim
  _md_snap "$SB_WORK" > "$s0"

  # (a) the kill: the process died by a signal (not a refusal), and left a pending record.
  _md_kill_enable "$victim"
  [ "$_md_rc" -ge 128 ] || cf "(a) the stand-in did not kill the enable (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  grep -E '^pending example ' "$SB_WORK/process/MODULES" >/dev/null || { cf "(a) a killed enable left no 'pending example' record: $(cat "$SB_WORK/process/MODULES" 2>/dev/null | tr '\n' '|' | cut -c1-200)"; finish "$L"; teardown; return; }
  grep -E '^module example ' "$SB_WORK/process/MODULES" >/dev/null && cf "(a) the killed enable is already recorded as enabled"
  [ -f "$SB_WORK/.claude/roles/example.md" ] || cf "(a) the premise failed: nothing was placed before the kill, so there is nothing to resume"
  [ -e "$SB_WORK/$victim" ] && cf "(a) the premise failed: the file the kill was aimed at was placed"
  grep -F "$victim" "$SB_WORK/process/MODULES" >/dev/null || cf "(a) the pending record does not name the file the run had reached ($victim)"
  grep -F 'scripts/check-board.d/' "$SB_WORK/process/MODULES" >/dev/null && :
  grep -F 'process/roles.d/example' "$SB_WORK/process/MODULES" >/dev/null && cf "(a) the pending record names a path the run never reached"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -F 'did not finish' >/dev/null || cf "(a) status does not say the enable did not finish: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod list
  printf '%s\n' "$_md_out" | grep -E '^  example .*UNFINISHED' >/dev/null || cf "(a) list does not mark the module as unfinished: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"

  # (b) enable again finishes it, to the tree a clean enable leaves.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(b) the rerun of a killed enable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'did not finish' >/dev/null || cf "(b) the rerun does not say it is finishing an earlier enable"
  grep -E '^module example ' "$SB_WORK/process/MODULES" >/dev/null || cf "(b) the finished enable is not recorded as enabled"
  grep -E '^pending ' "$SB_WORK/process/MODULES" >/dev/null && cf "(b) the pending record survived the finish"
  [ -z "$(find "$SB_WORK" -name '*.kit-mod-new' -not -path "$SB_WORK/.git/*" 2>/dev/null)" ] || cf "(b) a temporary file of the killed run remains: $(find "$SB_WORK" -name '*.kit-mod-new' -not -path "$SB_WORK/.git/*" | tr '\n' ' ')"
  _md_snap "$SB_WORK" > "$sr"
  _md_mod disable example
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(b) disable after a finished resume left the tree different from before: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"
  _md_mod enable example
  _md_snap "$SB_WORK" > "$sc"
  cmp -s "$sr" "$sc" || cf "(b) the tree a resumed enable left is not the tree a clean enable leaves: $(diff "$sr" "$sc" | tr '\n' '|' | cut -c1-240)"
  _md_mod disable example

  # (c) disable takes back an enable that never finished.
  _md_kill_enable "$victim"
  [ "$_md_rc" -ge 128 ] || { cf "(kill) the second enable was not killed by the stand-in (exit $_md_rc)"; finish "$L"; teardown; return; }
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(c) disable of an unfinished enable exited $_md_rc: $_md_out"
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(c) disable of an unfinished enable did not return the tree to its bytes: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"
  [ ! -e "$SB_WORK/process/MODULES" ] || cf "(c) process/MODULES remains after the unfinished enable was taken back"

  # (d) a file the project changed meanwhile is not adopted by the rerun, and is kept by disable.
  _md_kill_enable "$victim"
  [ "$_md_rc" -ge 128 ] || { cf "(kill) the third enable was not killed by the stand-in (exit $_md_rc)"; finish "$L"; teardown; return; }
  printf 'the project edited this\n' >> "$SB_WORK/.claude/roles/example.md"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F '.claude/roles/example.md' >/dev/null && printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null; } \
    || cf "(d) the rerun adopted or ignored a placed file the project had changed (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(d) the refused rerun changed the tree"
  _md_mod disable example
  grep -F 'the project edited this' "$SB_WORK/.claude/roles/example.md" >/dev/null || cf "(d) disable deleted the file the project had edited"
  printf '%s\n' "$_md_out" | grep -F 'KEPT' >/dev/null || cf "(d) disable did not report the kept file"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A WRITE THAT FAILS PART-WAY TAKES BACK WHAT THE RUN HAD PLACED AND LEAVES NO RECORD.
#   The directory a later file belongs in is made unwritable, so the earlier files are placed and the
#   later one cannot be. The refusal says nothing was changed, and that has to be true: the tree is the
#   snapshot from before, with no pending record to resume from.
# =============================================================================
case_module_enable_takes_back_what_it_placed_when_a_write_fails() {
  cf_reset
  local L="when a file cannot be written part-way through an enable, the run takes back every file and block it had placed, drops its pending record and refuses with module-write-failed and a Next: line, so the tree is the one from before and a second enable starts clean"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  [ "$(id -u)" != 0 ] || { skp "$L" "running as root, which writes into a directory chmod made unwritable"; return; }
  _md_sandbox
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" dir="$SB_WORK/scripts/check-board.d"
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  [ -d "$dir" ] || _fixture_die "${FUNCNAME[0]}: scripts/check-board.d is not in the sandbox, so there is no directory to make unwritable."
  _md_snap "$SB_WORK" > "$s0"
  chmod 555 "$dir"
  _md_mod enable example
  chmod 755 "$dir"
  [ "$_md_rc" -eq 1 ] || cf "(a) the enable was not refused (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'scripts/check-board.d/50-example.sh' >/dev/null || cf "(a) the refusal does not name the file it could not write"
  printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null || cf "(a) the refusal carries no Next: line"
  [ "$(_md_recs module-write-failed)" -ge 1 ] || cf "(a) no refusal=module-write-failed record"
  [ -f "$SB_WORK/.claude/roles/example.md" ] && cf "(b) a file the run had placed before the failure was not taken back"
  [ -e "$SB_WORK/process/MODULES" ] && cf "(b) a record remains after the failed enable: $(tr '\n' '|' < "$SB_WORK/process/MODULES" | cut -c1-200)"
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(b) the tree is not the one from before the failed enable: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(c) the enable after the failure's cause was removed exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod disable example

  finish "$L"
  teardown
}

# =============================================================================
# CASE — DISABLE ASKS BEFORE IT REMOVES, AND KEEPS A ROLE LAYER THAT HISTORY USES.
#   (1) A shared file disable cannot rewrite (no final newline, as an editor may save it) is found before the
#   first removal: the refusal says nothing was changed and that is so, the record still says enabled and
#   every placed thing is intact. (2) A role the trunk's history carries is not withdrawn: check-board's [e]
#   judges each trunk commit against today's role set, so disable keeps the layer, says so and names how to
#   retire the role; the control with no such commit removes it. (3) The kept layer is the module's own: put
#   back as it was, a re-enable takes it up; still edited, the refusal says what to do.
# =============================================================================
case_module_disable_checks_before_it_removes_and_keeps_a_role_layer_that_history_uses() {
  cf_reset
  local L="disable of a module whose block sits in a file with no final newline refuses before removing anything (rule module-disable-blocked, a Next: line, the record and every placed thing untouched) and succeeds once the newline is back; a role layer whose role a trunk commit carries is kept and named with the way to retire it, check-board's [e] stays clean, and a layer no commit uses is removed; a kept file put back as it was is taken up by the next enable, and one still changed is refused with an act that works"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" s2="$SB_TMP/snap2" out rec0 id="$_MD_ID" role dis
  role="$(sed -n 's/^role:[[:space:]]*\([A-Za-z0-9_-]*\).*/\1/p' "$SB_WORK/modules/example/module.manifest" | sed -n '1p')"
  [ -n "$role" ] || _fixture_die "${FUNCNAME[0]}: the example module's manifest declares no role."
  _md_snap "$SB_WORK" > "$s0"

  # (1) a block host with no final newline.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "(1) enable exited $_md_rc: $_md_out"; finish "$L"; teardown; return; }
  printf '%s' "$(cat "$SB_WORK/PROJECT.md")" > "$SB_WORK/PROJECT.md"
  _md_snap "$SB_WORK" > "$s1"; rec0="$(cat "$SB_WORK/process/MODULES")"
  _md_mod disable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'PROJECT.md does not end with a newline' >/dev/null && printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null && printf '%s\n' "$_md_out" | grep -F 'NOTHING WAS CHANGED' >/dev/null; } \
    || cf "(1) a disable over a host with no final newline was not refused naming it, with a Next: line (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  [ "$(_md_recs module-disable-blocked)" -ge 1 ] || cf "(1) no refusal=module-disable-blocked record"
  _md_snap "$SB_WORK" > "$s2"
  cmp -s "$s1" "$s2" || cf "(1) the refused disable changed the tree: $(diff "$s1" "$s2" | tr '\n' '|' | cut -c1-240)"
  [ "$rec0" = "$(cat "$SB_WORK/process/MODULES")" ] || cf "(1) the refused disable changed the record"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -E 'missing' >/dev/null && cf "(1) after the refused disable a placed thing is missing: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  printf '\n' >> "$SB_WORK/PROJECT.md"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(1) disable after the newline was restored exited $_md_rc: $_md_out"
  _md_snap "$SB_WORK" > "$s2"
  cmp -s "$s0" "$s2" || cf "(1) the tree is not the one from before enable: $(diff "$s0" "$s2" | tr '\n' '|' | cut -c1-240)"

  # (2) a role the trunk's history carries.
  _md_mod enable example
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] $id: enable the example module" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "[$role] $id: a commit by the seat" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$( cb_run )"
  printf '%s\n' "$out" | grep -F 'lacks a [Role] prefix' | grep -F '[Example]' >/dev/null && cf "(2) (control) check-board flags the [Example] commit while the module is enabled"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(2) disable exited $_md_rc: $_md_out"
  [ -f "$SB_WORK/process/roles.d/example" ] || cf "(2) the role layer was removed though a trunk commit carries [Example]"
  dis="$_md_out"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -F 'because you had edited' >/dev/null && cf "(2) status says a role layer kept for history was kept because it was edited: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'history' >/dev/null || cf "(2) status does not give history as a reason a role layer is kept: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$dis" | grep -F '[Example]' >/dev/null && printf '%s\n' "$dis" | grep -F 'process/ROLES' >/dev/null || cf "(2) disable does not name the role and how to retire it: $(printf '%s' "$dis" | tr '\n' '|' | cut -c1-300)"
  [ -e "$SB_WORK/.claude/roles/example.md" ] && cf "(2) the module's role doc was kept though nothing needs it"
  grep -E '^kept example ' "$SB_WORK/process/MODULES" >/dev/null || cf "(2) the kept layer is not recorded under 'kept example'"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] $id: disable the example module" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$( cb_run )"
  printf '%s\n' "$out" | grep -F 'lacks a [Role] prefix' | grep -F '[Example]' >/dev/null && cf "(2) check-board flags the [Example] commit after the disable: $(printf '%s' "$out" | grep -F '[Example]' | head -2 | tr '\n' '|')"
  # (2b) the layer is the project's once kept: deleting it on purpose is what the board then reports.
  rm -f "$SB_WORK/process/roles.d/example"; git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] $id: retire the role" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$( cb_run )"
  printf '%s\n' "$out" | grep -F 'lacks a [Role] prefix' | grep -F '[Example]' >/dev/null || cf "(2b) (control) check-board does not flag [Example] once the layer is deleted, so the premise of the keep is not shown"

  # (3) a kept file, put back as it was, is taken up; still changed, the refusal's act works.
  teardown
  _md_sandbox
  _md_mod enable example
  cp "$SB_WORK/.claude/roles/example.md" "$SB_TMP/role.orig"
  printf 'a line the project added\n' >> "$SB_WORK/.claude/roles/example.md"
  _md_mod disable example
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'restore the module' >/dev/null; } || cf "(3) a re-enable over a still-edited kept file was not refused with the restore act (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  cp "$SB_TMP/role.orig" "$SB_WORK/.claude/roles/example.md"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(3) the Next: act of the refusal (restore the module's copy) did not make enable succeed (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -E 'edited|missing' >/dev/null && cf "(3) status after the re-enable reports an edited or missing thing"
  grep -E '^kept ' "$SB_WORK/process/MODULES" >/dev/null && cf "(3) the kept record survived the re-enable"
  _md_mod disable example
  [ ! -e "$SB_WORK/.claude/roles/example.md" ] || cf "(3) the taken-up file was not removed by the next disable"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A KILLED ENABLE LEAVES NO STRAY FILE AND NO EMPTY .gitignore, AND A RESUME RECORDS THE BYTES IT WRITES.
#   Kill at the move of a block host (marker-block's side file is the stray) and at the move of a .gitignore
#   the enable creates (the file must not exist half-made); kill, change the module's source, and resume (the
#   record's sha is the new bytes, so nothing reads as edited).
# =============================================================================
case_a_kill_leaves_no_stray_file_and_a_resume_records_the_bytes_it_writes() {
  cf_reset
  local L="a hard kill at a block host's move leaves no marker-block side file after the resume or the disable, a kill while a missing .gitignore is created leaves no empty .gitignore, and a resume after the module's source changed places the new bytes and records their sha, so status reports nothing edited and disable keeps nothing, and a record side file left with nothing enabled is named by status, which leaves it, and removed by enable and by disable, also when the name is refused, and disable also removes the directories of a placed file the project had removed"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the stand-in cannot find the process tree to kill"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  _md_make_kill_shim
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" st

  # (a) kill while PROJECT.md's block is moved in.
  _md_snap "$SB_WORK" > "$s0"
  _md_kill_enable PROJECT.md
  [ "$_md_rc" -ge 128 ] || { cf "(a) the stand-in did not kill the enable (exit $_md_rc)"; finish "$L"; teardown; return; }
  [ -n "$(_md_strays "$SB_WORK")" ] || cf "(a) (premise) the kill left no side file, so the sweep below is untested"
  # The killed run's scratch outside the project is the harness's to remove: it is in the sandbox (_md_kill_tmp).
  [ -n "$(find "$SB_TMP/tmp" -mindepth 1 -maxdepth 1 -name 'kit-module.*' 2>/dev/null)" ] \
    || cf "(a) the killed enable's scratch (kit-module.*) is not in the sandbox's temp directory: the run was not given it, so the scratch is left in the machine's temp directory, which nothing empties (or enable no longer makes one)"
  [ -n "$(find "$SB_TMP/tmp" -mindepth 1 -maxdepth 1 -name 'kit-mb.*' 2>/dev/null)" ] \
    || cf "(a) the killed enable's marker-block scratch (kit-mb.*) is not in the sandbox's temp directory: a bare mktemp ignores TMPDIR on macOS, so the scratch is left in the machine's temp directory (or marker-block no longer makes one)"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(a) the resume exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  st="$(_md_strays "$SB_WORK")"; [ -z "$st" ] || cf "(a) a stray file remains after the resume: $(printf '%s' "$st" | tr '\n' ' ')"
  _md_mod disable example
  _md_snap "$SB_WORK" > "$s1"; cmp -s "$s0" "$s1" || cf "(a) the tree after the resume and the disable is not the one from before: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"
  # and the disable of a run killed there takes the side file too
  _md_kill_enable PROJECT.md
  _md_mod disable example
  st="$(_md_strays "$SB_WORK")"; [ -z "$st" ] || cf "(a) a stray file remains after the disable of a killed enable: $(printf '%s' "$st" | tr '\n' ' ')"
  _md_snap "$SB_WORK" > "$s1"; cmp -s "$s0" "$s1" || cf "(a) the disable of a killed enable did not restore the tree: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"

  # (b) kill while the .gitignore (absent before) is created.
  [ ! -e "$SB_WORK/.gitignore" ] || _fixture_die "${FUNCNAME[0]}: the sandbox already has a .gitignore, so the creation cannot be killed."
  _md_kill_enable .gitignore
  [ "$_md_rc" -ge 128 ] || { cf "(b) the stand-in did not kill the enable (exit $_md_rc)"; finish "$L"; teardown; return; }
  { [ ! -e "$SB_WORK/.gitignore" ] || [ -s "$SB_WORK/.gitignore" ]; } || cf "(b) the kill left an EMPTY .gitignore that disable would not remove"
  _md_mod disable example
  [ -e "$SB_WORK/.gitignore" ] && cf "(b) disable left a .gitignore the module's enable created"
  st="$(_md_strays "$SB_WORK")"; [ -z "$st" ] || cf "(b) a stray file remains: $(printf '%s' "$st" | tr '\n' ' ')"
  _md_snap "$SB_WORK" > "$s1"; cmp -s "$s0" "$s1" || cf "(b) the tree is not the one from before: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-240)"

  # (c) kill, change the module's sources (one placed already, one not), resume.
  _md_kill_enable scripts/check-board.d/50-example.sh
  [ "$_md_rc" -ge 128 ] || { cf "(c) the stand-in did not kill the enable (exit $_md_rc)"; finish "$L"; teardown; return; }
  printf '# changed upstream\n' >> "$SB_WORK/modules/example/check-board.d/50-example.sh"
  printf '\nA line the module gained.\n' >> "$SB_WORK/modules/example/_claude/roles/example.md"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(c) the resume after a source change exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  grep -F 'changed upstream' "$SB_WORK/scripts/check-board.d/50-example.sh" >/dev/null || cf "(c) the arm was not placed from the changed source"
  grep -F 'A line the module gained.' "$SB_WORK/.claude/roles/example.md" >/dev/null || cf "(c) the role doc placed before the kill was not refreshed from the changed source"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -E 'edited|missing' >/dev/null && cf "(c) status reports a thing edited or missing that nobody touched: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod disable example
  printf '%s\n' "$_md_out" | grep -F 'KEPT' >/dev/null && cf "(c) disable kept a file the module wrote: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_snap "$SB_WORK" > "$s1"
  diff "$s0" "$s1" | grep -v 'modules/example' | grep '^[<>]' >/dev/null && cf "(c) disable did not return the tree: $(diff "$s0" "$s1" | grep -v 'modules/example' | tr '\n' '|' | cut -c1-240)"

  # (d) a side file of the record left by a kill, with no module enabled: status leaves it and names it, disable
  # takes it; planted here rather than killed for, so this adds no kill.
  printf 'half a record\n' > "$SB_WORK/process/MODULES.kit-mod-new"
  _md_mod status example
  [ -e "$SB_WORK/process/MODULES.kit-mod-new" ] || cf "(d) status removed the record's side file; it changes no byte"
  printf '%s\n' "$_md_out" | grep -F 'MODULES.kit-mod-new' | grep -F 'enable' >/dev/null || cf "(d) status does not name the leftover and what removes it: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'MODULES.kit-mod-new' | grep -E 'disable <|take it back' >/dev/null && cf "(d) the note advises a disable, which would take out a working module"
  _md_mod status
  [ -e "$SB_WORK/process/MODULES.kit-mod-new" ] || cf "(d) status with no name removed the record's side file"
  [ "$(printf '%s\n' "$_md_out" | grep -cF 'MODULES.kit-mod-new')" -eq 1 ] || cf "(d) status with no name does not name the leftover exactly once: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf 'half a record\n' > "$SB_WORK/process/MODULES.kit-mod-new"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(d) disable of a module that is not enabled exited $_md_rc"
  [ ! -e "$SB_WORK/process/MODULES.kit-mod-new" ] || cf "(d) disable left the record's side file when nothing was enabled"
  printf 'half a record\n' > "$SB_WORK/process/MODULES.kit-mod-new"
  _md_mod disable ../x
  [ "$_md_rc" -ne 0 ] || cf "(d) (premise) disable of a name that is no module name exited 0"
  [ ! -e "$SB_WORK/process/MODULES.kit-mod-new" ] || cf "(d) a disable refused for its name left the record's side file, which enable removes before any refusal of a named run"

  # (e0) enable of a module takes the leftover too, also when that module is already enabled, and status names it once.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(e0) (premise) enable exited $_md_rc"
  printf 'half a record\n' > "$SB_WORK/process/MODULES.kit-mod-new"
  _md_mod status example
  [ "$(printf '%s\n' "$_md_out" | grep -cF 'MODULES.kit-mod-new')" -eq 1 ] || cf "(e0) status of an enabled module does not name the leftover exactly once: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod status
  [ "$(printf '%s\n' "$_md_out" | grep -cF 'MODULES.kit-mod-new')" -eq 1 ] || cf "(e0) status of every enabled module names the leftover other than once: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod enable example
  printf '%s\n' "$_md_out" | grep -F 'already enabled' >/dev/null || cf "(e0) (premise) the second enable was not the already-enabled route: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ ! -e "$SB_WORK/process/MODULES.kit-mod-new" ] || cf "(e0) enable of an already-enabled module left the record's side file"
  _md_mod disable example

  # (e) a placed file the project removed is 'already gone', and the directories it leaves empty go with it.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(e) (premise) enable exited $_md_rc"
  rm -f "$SB_WORK/scripts/qa-cell.d/example-note/50-example.sh" "$SB_WORK/scripts/move-check.d/in_progress/50-example.sh"
  _md_mod disable example
  [ ! -d "$SB_WORK/scripts/qa-cell.d" ] || cf "(e) disable left the empty directory of a placed file the project had removed: $(find "$SB_WORK/scripts/qa-cell.d" | tr '\n' ' ')"
  [ ! -d "$SB_WORK/scripts/move-check.d" ] || cf "(e) disable left the empty directory of a placed file the project had removed: $(find "$SB_WORK/scripts/move-check.d" | tr '\n' ' ')"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — ENABLE BEFORE kit-init REFUSES A MODULE WHOSE FILES CARRY THE PROJECT'S BLANKS.
#   Placed with the blanks open, the files would be filled by kit-init's later stamp and then read as the
#   project's own edit, kept by every disable. The refusal names kit-init; a module with no blank enables.
# =============================================================================
case_module_enable_before_kit_init_refuses_a_module_whose_files_carry_blanks() {
  cf_reset
  local L="on a tree kit-init has not stamped, module.sh enable refuses a module whose files carry <PREFIX>, <trunk> or <project name>, naming the files and kit-init (rule module-before-kit-init, a Next: line, nothing written), enables a module with no blank, and enables the first once the stamp is there with the values in its files"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" cfg="$SB_WORK/scripts/config.sh"
  cp "$cfg" "$SB_TMP/config.stamped"
  grep -v '^# Stamped by scripts/kit-init.sh' "$SB_TMP/config.stamped" > "$cfg"
  grep -F 'Stamped by scripts/kit-init.sh' "$cfg" >/dev/null && _fixture_die "${FUNCNAME[0]}: the stamp line was not taken out of config.sh."
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example
  { [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F '.claude/roles/example.md' >/dev/null && printf '%s\n' "$_md_out" | grep -F 'kit-init' >/dev/null && printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null; } \
    || cf "(a) enable on an unstamped tree was not refused naming the file and kit-init (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  [ "$(_md_recs module-before-kit-init)" -ge 1 ] || cf "(a) no refusal=module-before-kit-init record"
  _md_snap "$SB_WORK" > "$s1"; cmp -s "$s0" "$s1" || cf "(a) the refusal changed the tree"
  mkdir -p "$SB_WORK/modules/blankless"
  printf 'name: blankless\nversion: 0.1.0\npurpose: A fabricated module with no blank.\nfile: f.txt -> blankless/f.txt\n' > "$SB_WORK/modules/blankless/module.manifest"
  printf 'plain\n' > "$SB_WORK/modules/blankless/f.txt"
  _md_mod enable blankless
  [ "$_md_rc" -eq 0 ] || cf "(b) a module with no blank was refused on an unstamped tree (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod disable blankless
  cp "$SB_TMP/config.stamped" "$cfg"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(c) enable after the stamp exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  grep -F "$SB_PREFIX-NNN" "$SB_WORK/.claude/roles/example.md" >/dev/null || cf "(c) the role doc does not carry the project's prefix"
  grep -F '<PREFIX>' "$SB_WORK/.claude/roles/example.md" >/dev/null && cf "(c) the role doc still carries <PREFIX>"
  _md_mod disable example

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE'S <project name> BLANK IS FILLED FROM THE NAME config.sh GIVES, OR LEFT OPEN WITH ONE NOTE.
#   The modules library read the name with one sed matching only the line kit-init writes, so a re-spelled line put
#   nothing where the blank was. A fabricated module places a file carrying `<project name>` and `<PREFIX>` on a
#   stamped sandbox. Rows, config.sh's PROJECT_NAME line spelled: (q) plain quotes; (x) with export; (s) single quotes;
#   (c) kit-init's form with a trailing comment; (k) kit-init's own form (the control); (e) kit-init's form while the
#   environment exports another name: the file's name wins, because the variable is cleared before config.sh is read (a
#   plain assignment would win either way and test nothing). (o) empty, and (l) kit-init's form still holding the literal
#   blank: the blank stays open, the prefix is filled, and the run prints one note naming PROJECT_NAME.
# =============================================================================
case_a_modules_project_name_blank_is_filled_from_the_name_config_sh_gives() {
  cf_reset
  local L="module.sh enable fills a module's <project name> from scripts/config.sh's PROJECT_NAME however the line is spelled (plain, export, single quotes, a trailing comment, kit-init's form), takes the file's value over the environment's, and with the name empty or still the blank leaves <project name> open and prints one note naming PROJECT_NAME"
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || { cf "(prereq) scripts/module.sh is absent from the tree under test"; finish "$L"; teardown; return; }
  local cfg="$SB_WORK/scripts/config.sh" row line want got notes
  grep -F 'Stamped by scripts/kit-init.sh' "$cfg" >/dev/null || _fixture_die "${FUNCNAME[0]}: the sandbox's config.sh carries no stamp line."
  mkdir -p "$SB_WORK/modules/pn"
  printf 'name: pn\nversion: 0.1.0\npurpose: A fabricated module whose file carries the name blank.\nfile: f.txt -> pn/f.txt\n' > "$SB_WORK/modules/pn/module.manifest"
  printf 'Name: <project name>. Ids: <PREFIX>-NNN.\n' > "$SB_WORK/modules/pn/f.txt"
  cp "$cfg" "$SB_TMP/config.orig"
  # <row>@<the PROJECT_NAME line>@<the name the file must carry, or OPEN>
  while IFS='@' read -r row line want; do
    [ -n "$row" ] || continue
    awk -v l="$line" '/^(export )?PROJECT_NAME=/ { if (!d++) print l; next } { print }' "$SB_TMP/config.orig" > "$cfg"
    grep -Fx -- "$line" "$cfg" >/dev/null || _fixture_die "${FUNCNAME[0]}: ($row) the PROJECT_NAME line was not written into config.sh."
    if [ "$row" = e ]; then
      rm -rf "$SB_TMP/records"; _md_rc=0
      _md_out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR PROJECT_NAME='Other Name' KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh enable pn 2>&1 </dev/null )" || _md_rc=$?
    else
      _md_mod enable pn
    fi
    [ "$_md_rc" -eq 0 ] || { cf "($row) enable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"; continue; }
    got="$(cat "$SB_WORK/pn/f.txt" 2>/dev/null)"
    notes="$(printf '%s\n' "$_md_out" | grep -c 'PROJECT_NAME' || true)"
    if [ "$want" = OPEN ]; then
      [ "$got" = "Name: <project name>. Ids: $SB_PREFIX-NNN." ] || cf "($row) the placed file is not the blank left open with the prefix filled: '$got'"
      [ "$notes" -eq 1 ] || cf "($row) $notes line(s) name PROJECT_NAME, want the one note: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
    else
      [ "$got" = "Name: $want. Ids: $SB_PREFIX-NNN." ] || cf "($row) the placed file does not carry the name '$want': '$got'"
      [ "$notes" -eq 0 ] || cf "($row) a note names PROJECT_NAME though the name was read: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
    fi
    _md_mod disable pn
    [ "$_md_rc" -eq 0 ] || cf "($row) disable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  done <<'PN_ROWS'
q@PROJECT_NAME="Acme Widgets"@Acme Widgets
x@export PROJECT_NAME="Acme Widgets"@Acme Widgets
s@PROJECT_NAME='Acme Widgets'@Acme Widgets
c@PROJECT_NAME="${PROJECT_NAME:-Acme Widgets}"   # the product's name@Acme Widgets
k@PROJECT_NAME="${PROJECT_NAME:-Acme Widgets}"@Acme Widgets
e@PROJECT_NAME="${PROJECT_NAME:-Acme Widgets}"@Acme Widgets
o@PROJECT_NAME=""@OPEN
l@PROJECT_NAME="${PROJECT_NAME:-<project name>}"@OPEN
PN_ROWS
  cp "$SB_TMP/config.orig" "$cfg"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MANIFEST KEYS FOR THE FRAGMENT, MOVE-CHECK AND QA-CELL POINTS PLACE THEIR FILES WHERE EACH POINT'S READER LOOKS,
# AND A VALUE THAT COULD NEVER BE READ THERE IS REFUSED.
# =============================================================================
case_the_manifest_keys_for_fragments_move_checks_and_cell_checks_place_and_refuse() {
  cf_reset
  local L="a manifest's fragment:, move-check: and qa-cell: lines place their sources at process/fragments.d/<template>/<module>.<mode>, scripts/move-check.d/<status folder>/ and scripts/qa-cell.d/<kind>/, and a template that is neither PRD nor ISSUE, a mode that is none, a status folder the project does not have, a file name that is no NN-<name>.sh and a second fragment for one place are each refused with a Next: line and nothing written"
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" d="$SB_WORK/modules/mk" f
  mkdir -p "$d"
  printf 'x\n' > "$d/a.txt"; printf '#!/usr/bin/env bash\nexit 0\n' > "$d/c.sh"
  _mk_manifest() { { printf 'name: mk\nversion: 0.1.0\npurpose: A fabricated module.\n'; printf '%s\n' "$@"; } > "$d/module.manifest"; }

  # (a) a good manifest places each file at its point's directory.
  _mk_manifest 'fragment: PRD frontmatter a.txt' 'fragment: PRD slot-story-fields a.txt' 'fragment: ISSUE body-end a.txt' 'move-check: c.sh -> blocked/20-x.sh' 'qa-cell: c.sh -> example-note/20-x.sh'
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable mk
  [ "$_md_rc" -eq 0 ] || cf "(a) a good manifest was refused (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  for f in process/fragments.d/PRD/mk.frontmatter process/fragments.d/PRD/mk.slot-story-fields process/fragments.d/ISSUE/mk.body-end scripts/move-check.d/blocked/20-x.sh scripts/qa-cell.d/example-note/20-x.sh; do
    [ -f "$SB_WORK/$f" ] || cf "(a) $f was not placed"
  done
  _md_mod disable mk
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(a) disable did not return the tree to its bytes: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"

  # (b) each bad value is refused with the manifest rule, a Next: line, a record and nothing written.
  _mk_bad() {  # <tag> <fragment the message must carry> <manifest line>…
    local tag="$1" want="$2"; shift 2
    _mk_manifest "$@"
    rm -rf "$SB_TMP/records"
    _md_snap "$SB_WORK" > "$s0"
    _md_mod enable mk
    [ "$_md_rc" -eq 1 ] || cf "($tag) was not refused (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F -- "$want" >/dev/null || cf "($tag) the message does not carry '$want': $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null || cf "($tag) no Next: line"
    [ "$(_md_recs module-manifest-bad)" -ge 1 ] || cf "($tag) no refusal=module-manifest-bad record"
    _md_snap "$SB_WORK" > "$s1"
    cmp -s "$s0" "$s1" || cf "($tag) the refusal changed the tree"
  }
  _mk_bad template   "is not PRD or ISSUE"           'fragment: BUG body-end a.txt'
  _mk_bad mode       "is not frontmatter, body-end"  'fragment: PRD middle a.txt'
  _mk_bad slotname   "names no slot"                 'fragment: PRD slot- a.txt'
  _mk_bad shape      "is not '<PRD|ISSUE>"           'fragment: PRD body-end'
  _mk_bad twice      "two entries write"             'fragment: PRD body-end a.txt' 'fragment: PRD body-end a.txt'
  _mk_bad casedup    "two entries write"             'file: a.txt -> docs/Note.md' 'file: a.txt -> docs/note.md'
  _mk_bad blockgit   "inside modules/ or .git/"      'block: .GIT/config s a.txt'
  _mk_bad blockrec   "own bookkeeping"               'block: PROCESS/modules s a.txt'
  _mk_bad folder     "no status folder"              'move-check: c.sh -> nowhere/20-x.sh'
  _mk_bad checkname  "is not <status folder>/NN-"    'move-check: c.sh -> blocked/x.sh'
  _mk_bad cellname   "is not <evidence kind>/NN-"    'qa-cell: c.sh -> Bad_Kind/20-x.sh'
  _mk_bad arm        "has no '# check-board-arm:"    'arm: c.sh -> 20-x.sh'

  finish "$L"
  teardown
}

# =============================================================================
# CASE — ENABLE REFUSES A FRAGMENT EVERY MINT OF ITS TEMPLATE WOULD REFUSE, BEFORE IT WRITES.
#   A fragment source carrying a KIT-MODULES slot line of its own or a control byte (octal 035 to 037) would be
#   placed, and every mint of its template would then refuse. Enable asks the mint's own question of each
#   fragment it would place and names the module's source to fix.
# =============================================================================
case_module_enable_refuses_a_fragment_every_mint_would_refuse() {
  cf_reset
  local L="enable refuses a module whose fragment source carries a KIT-MODULES slot line or a control byte (octal 035, 036 or 037), with module-fragment-bad, naming the source under modules/<name>/ and the place it would go and only that one, NOTHING WAS CHANGED and a Next: line, and the tree unchanged; the same module with the fragment clean enables"
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  [ -f "$SB_WORK/scripts/module.sh" ] || cf "(prereq) scripts/module.sh is absent from the tree under test"
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" d="$SB_WORK/modules/mf" b
  mkdir -p "$d/fragments"
  printf 'name: mf\nversion: 0.1.0\npurpose: A fabricated module.\nfragment: ISSUE body-end fragments/end.txt\nfragment: PRD slot-story-fields fragments/story.txt\n' > "$d/module.manifest"
  printf '**MF:** story\n' > "$d/fragments/story.txt"
  _mf_bad() {  # <tag> <text of fragments/end.txt> <what the line must say>
    printf '%s\n' "$2" > "$d/fragments/end.txt"
    _md_snap "$SB_WORK" > "$s0"
    _md_mod enable mf
    [ "$_md_rc" -eq 1 ] || cf "($1) enable was not refused (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    _md_snap "$SB_WORK" > "$s1"
    cmp -s "$s0" "$s1" || cf "($1) the refusal changed the tree: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"
    [ "$(_md_recs module-fragment-bad)" -ge 1 ] || cf "($1) no refusal=module-fragment-bad record: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$_md_out" | grep -F "modules/mf/fragments/end.txt (placed as process/fragments.d/ISSUE/mf.body-end) $3" >/dev/null \
      || cf "($1) the refusal does not name the source, the place it would go and '$3': $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$_md_out" | grep -F 'fragments/story.txt' >/dev/null && cf "($1) the refusal names the clean fragment too"
    printf '%s\n' "$_md_out" | grep -F 'NOTHING WAS CHANGED' >/dev/null || cf "($1) the refusal does not say NOTHING WAS CHANGED"
    printf '%s\n' "$_md_out" | grep '^Next:.*modules/mf/.*module.sh enable mf' >/dev/null || cf "($1) no Next: line naming modules/mf/ and enable again"
    [ "$_md_rc" -ne 0 ] || _md_mod disable mf   # an enable that went through is taken back, so the next row starts from the same tree
  }
  _mf_bad markers '<!-- KIT-MODULES:story-fields leaked -->' 'carries a KIT-MODULES slot line'
  for b in 035 036 037; do _mf_bad "control $b" "one$(printf "\\$b")two" 'holds a control byte'; done
  unset -f _mf_bad
  # (control) the same module with the fragment clean enables and places it.
  printf 'MF-END\n' > "$d/fragments/end.txt"
  _md_mod enable mf
  [ "$_md_rc" -eq 0 ] || cf "(control) enable of the clean module exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  [ -f "$SB_WORK/process/fragments.d/ISSUE/mf.body-end" ] || cf "(control) the clean fragment was not placed"
  _md_mod disable mf
  finish "$L"
  teardown
}

# =============================================================================
# CASE — ENABLE TAKES ONLY WHAT IT WROTE; A MODULE'S BLOCKS ARE PER SLOT; DISABLE'S LEFTOVERS STAY RECORDED.
#   A file that already equals the module's copy is not adopted (disable would delete it); two blocks of one
#   module in one file, one per slot, are two blocks; a path in a non-canonical spelling is refused; a disable
#   that keeps an edited file leaves the record that says whose it was.
# =============================================================================
_mx_proj() {  # <dir> — a project that holds module.sh and its libraries, a PROJECT.md and a CORPUS.md with their slots
  mkdir -p "$1/scripts/lib" "$1/requirements" "$1/modules"
  cp "$REAL_SCRIPTS/module.sh" "$1/scripts/"
  local l
  for l in $(script_libs "$REAL_SCRIPTS/module.sh"); do cp "$REAL_SCRIPTS/lib/$l" "$1/scripts/lib/"; done
  printf '# PROJECT.md\n\n| Gate | C |\n|---|---|\n| g | `x` |\n\n<!-- KIT-MODULES:gates the slot -->\n\ntail\n' > "$1/PROJECT.md"
  printf '# CORPUS\n\n<!-- KIT-MODULES:corpus-manifest the slot -->\n\nmid\n\n<!-- KIT-MODULES:corpus-buckets the slot -->\n' > "$1/requirements/CORPUS.md"
}
_mx_put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; }   # <path> <content>
_mx_mod() {  # <kit dir> <name> <version> <manifest line>… — modules/<name>/module.manifest; the caller writes the files
  local d="$1/modules/$2"; mkdir -p "$d"
  { printf 'name: %s\nversion: %s\npurpose: A fabricated module.\n' "$2" "$3"; shift 3; printf '%s\n' "$@"; } > "$d/module.manifest"
}
_mx_rc=0; _mx_out=""
_mx_run() { _mx_rc=0; _mx_out="$( cd "$1" && shift && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh "$@" 2>&1 </dev/null )" || _mx_rc=$?; }

# =============================================================================
# CASE — THE FIXTURES' LIBRARY LISTS FOLLOW THE SCRIPTS' OWN SOURCE LINES.
#   Operand: a copy of the scripts under test whose module.sh sources one more library. _mx_proj copies
#   it into the project it builds (and module.sh runs there), and each of the three prerequisite checks
#   (_md_missing_program, _mq_subject_ok, _mu_subject_ok) names it when the copy lacks it. On the real
#   tree the checks are quiet.
# =============================================================================
case_fixture_library_lists_follow_the_scripts_source_lines() {
  cf_reset
  local L="the fixtures that copy or check module.sh's libraries take the list from the scripts' source lines: a library module.sh gains is copied by _mx_proj and named as missing by each prerequisite check"
  [ -f "$REAL_SCRIPTS/module.sh" ] || { cf "scripts/module.sh is absent from the tree under test"; finish "$L"; return; }
  make_sandbox
  local K="$SB_TMP/fl-kit" P="$SB_TMP/fl-proj" got
  mkdir -p "$K"; cp -R "$REAL_SCRIPTS" "$K/scripts"
  printf 'kit_fl_probe() { :; }\n' > "$K/scripts/lib/fl-probe.sh"
  awk '{ print } $0 == ". \"$SCRIPT_DIR/lib/modules.sh\"" { print ". \"$SCRIPT_DIR/lib/fl-probe.sh\"" }' "$REAL_SCRIPTS/module.sh" > "$K/scripts/module.sh"
  grep -qF '. "$SCRIPT_DIR/lib/fl-probe.sh"' "$K/scripts/module.sh" || _fixture_die "case_fixture_library_lists_follow_the_scripts_source_lines: the new source line did not land in module.sh"
  chmod +x "$K/scripts/module.sh"
  # (copy) _mx_proj copies the new library, and module.sh runs in the project it builds.
  ( REAL_REPO_ROOT="$K"; REAL_SCRIPTS="$K/scripts"; _mx_proj "$P" )
  [ -f "$P/scripts/lib/fl-probe.sh" ] || cf "(_mx_proj) the project lacks scripts/lib/fl-probe.sh, which its module.sh sources"
  _mx_run "$P" list
  [ "$_mx_rc" -eq 0 ] || cf "(_mx_proj) module.sh list in the built project exited $_mx_rc: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  # (checks) the copy lacks the library: each prerequisite check names it.
  rm -f "$K/scripts/lib/fl-probe.sh"
  got="$( REAL_REPO_ROOT="$K"; REAL_SCRIPTS="$K/scripts"; _md_missing_program )"
  [ "$got" = scripts/lib/fl-probe.sh ] || cf "(_md_missing_program) named '$got', not scripts/lib/fl-probe.sh"
  got="$( REAL_REPO_ROOT="$K"; REAL_SCRIPTS="$K/scripts"; _cf=""; _mq_subject_ok; printf '%s' "$_cf" )"
  case "$got" in *scripts/lib/fl-probe.sh*) ;; *) cf "(_mq_subject_ok) did not name scripts/lib/fl-probe.sh: '$got'" ;; esac
  got="$( REAL_REPO_ROOT="$K"; REAL_SCRIPTS="$K/scripts"; _cf=""; _mu_subject_ok; printf '%s' "$_cf" )"
  case "$got" in *scripts/lib/fl-probe.sh*) ;; *) cf "(_mu_subject_ok) did not name scripts/lib/fl-probe.sh: '$got'" ;; esac
  # (spellings) script_libs reads each way a script sources a library, and names a line it cannot read.
  printf '%s\n' '. "$SCRIPT_DIR/lib/a-one.sh"' '. "${SCRIPT_DIR}/lib/a-two.sh"' '. "$SCRIPT_DIR/../lib/a-three.sh"' \
    '. "$ROOT/scripts/lib/a-four.sh"' '. "${ROOT}/scripts/lib/a-five.sh" || exit 1' \
    '. "$(dirname "${BASH_SOURCE[0]}")/a-six.sh" || return 1' '# . "$SCRIPT_DIR/lib/a-commented.sh"' \
    '[ -f "$X_LIB_DIR/a-seven.sh" ] && . "$X_LIB_DIR/a-seven.sh" 2>/dev/null || true' \
    '. "$ROOT/scripts/config.sh"' > "$SB_TMP/fl-spell.sh"
  got="$(script_libs "$SB_TMP/fl-spell.sh" | tr '\n' ' ')"
  [ "$got" = "a-one.sh a-two.sh a-three.sh a-four.sh a-five.sh a-six.sh a-seven.sh " ] || cf "(script_libs spellings) read '$got', not the seven spelled libraries in order"
  printf '%s\n' '. "$SB_ROOT/scripts/lib/a-odd.sh"' > "$SB_TMP/fl-odd.sh"
  got="$(script_libs "$SB_TMP/fl-odd.sh")"
  [ "$got" = 'UNPARSED: . "$SB_ROOT/scripts/lib/a-odd.sh"' ] || cf "(script_libs unparsed) a source line in an unlisted spelling came out as '$got', not UNPARSED: <line>"
  # (two on a line) a line that sources two libraries names both, and a `;` or `||` joins them as `&&` does.
  printf '%s\n' 'f() { [ -f "$SCRIPT_DIR/lib/t-one.sh" ] \' '  && . "$SCRIPT_DIR/lib/t-two.sh" && . "$SCRIPT_DIR/lib/t-three.sh"; }' \
    '. "$SCRIPT_DIR/lib/t-four.sh"; . "$SCRIPT_DIR/lib/t-five.sh" || . "$SCRIPT_DIR/lib/t-six.sh"' > "$SB_TMP/fl-two.sh"
  got="$(script_libs "$SB_TMP/fl-two.sh" | tr '\n' ' ')"
  [ "$got" = "t-two.sh t-three.sh t-four.sh t-five.sh t-six.sh " ] || cf "(script_libs two on a line) read '$got', not every library the lines source"
  # (nested) a library found through `../lib` is read in turn, from the directory that spelling names.
  mkdir -p "$SB_TMP/fl-n/sub" "$SB_TMP/fl-n/lib"
  printf '%s\n' '. "$SCRIPT_DIR/../lib/n-one.sh"' > "$SB_TMP/fl-n/sub/t.sh"
  printf '%s\n' '. "$(dirname "${BASH_SOURCE[0]}")/n-two.sh"' > "$SB_TMP/fl-n/lib/n-one.sh"
  got="$(script_libs "$SB_TMP/fl-n/sub/t.sh" | tr '\n' ' ')"
  [ "$got" = "n-one.sh n-two.sh " ] || cf "(script_libs nested) a ../lib library's own library was dropped: '$got'"
  # (lib dir variable) a library sourced through a lib-dir variable on a guarded line is named, and an unlisted spelling on such a line is UNPARSED.
  printf '%s\n' '[ -f "$Y_LIB_DIR/b.sh" ] && ! . "$Y_LIB_DIR/b.sh"' '[ -f "$Z_LIB_DIR/c.sh" ] && source "$Z_LIB_DIR/c.sh"' > "$SB_TMP/fl-g.sh"
  got="$(script_libs "$SB_TMP/fl-g.sh" | tr '\n' ' ')"
  case "$got" in "b.sh UNPARSED: "*) ;; *) cf "(script_libs guarded) read '$got', not b.sh then an UNPARSED line for the source form" ;; esac
  # (control) the real tree: every check is quiet.
  got="$(_md_missing_program)"; [ -z "$got" ] || cf "(control) _md_missing_program names $got on the real tree"
  got="$( _cf=""; _mq_subject_ok; _mu_subject_ok; printf '%s' "$_cf" )"; [ -z "$got" ] || cf "(control) a prerequisite check fails on the real tree: $got"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REFUSAL INSIDE module.sh list's LOOP ENDS THE COMMAND WITH ITS CODE.
#   Operand: module.sh list in a project whose lib/modules.sh is made to refuse while listing one
#   module, in a call the loop makes itself (not inside a command substitution, whose exit is its
#   own), and again in each helper it reads through a command substitution. The refusal is the
#   command's exit status and nothing is listed after it; without the stand-in, the same project lists
#   both modules and exits 0.
# =============================================================================
case_module_list_ends_with_a_refusal_made_inside_its_loop() {
  cf_reset
  local L="a refusal made while module.sh list reads its modules ends the command with the refusal's exit status, and nothing is listed after it"
  [ -f "$REAL_SCRIPTS/module.sh" ] || { cf "scripts/module.sh is absent from the tree under test"; finish "$L"; return; }
  make_sandbox
  local P="$SB_TMP/ml"
  _mx_proj "$P"
  _mx_mod "$P" ma 0.1.0 'file: h.sh -> tools/ma.sh'; _mx_put "$P/modules/ma/h.sh" 'echo a'
  _mx_mod "$P" mz 0.1.0 'file: h.sh -> tools/mz.sh'; _mx_put "$P/modules/mz/h.sh" 'echo z'
  # (control) as shipped: both listed, exit 0.
  _mx_run "$P" list
  [ "$_mx_rc" -eq 0 ] || cf "(control) module.sh list exited $_mx_rc: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  case "$_mx_out" in *" ma "*" mz "*"Enable one with"*) ;; *) cf "(control) module.sh list did not list ma and mz: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)" ;; esac
  cp "$P/scripts/lib/modules.sh" "$P/scripts/lib/modules.sh.orig"
  # (refusal) listing mz refuses: exit 3, the refusal printed, and the list stops there.
  printf '%s\n' 'kit_mod_is_enabled() { [ "$1" != mz ] || kit_refuse 3 module-list-probe "Error: the probe refuses to list mz." "Next: none; this is the self-test'"'"'s stand-in."; return 1; }' >> "$P/scripts/lib/modules.sh"
  _mx_run "$P" list
  [ "$_mx_rc" -eq 3 ] || cf "(refusal) module.sh list exited $_mx_rc, not the refusal's 3: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  case "$_mx_out" in *"the probe refuses to list mz"*) ;; *) cf "(refusal) the refusal is not in the output: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$_mx_out" in *"Enable one with"*) cf "(refusal) module.sh list went on past the refusal: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)" ;; esac
  # (substitution) a refusal inside a helper the loop reads through a command substitution ends the command too.
  local h
  for h in kit_mod_kept_version kit_mod_needs; do
    cp "$P/scripts/lib/modules.sh.orig" "$P/scripts/lib/modules.sh"
    printf '%s\n' "$h() { [ \"\$1\" != mz ] || kit_refuse 3 module-list-probe \"Error: the probe refuses $h for mz.\" \"Next: none; this is the self-test's stand-in.\"; return 0; }" >> "$P/scripts/lib/modules.sh"
    _mx_run "$P" list
    [ "$_mx_rc" -eq 3 ] || cf "(substitution $h) module.sh list exited $_mx_rc, not the refusal's 3: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
    case "$_mx_out" in *"Enable one with"*) cf "(substitution $h) module.sh list went on past the refusal: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)" ;; esac
  done
  finish "$L"
  teardown
}

case_module_enable_takes_only_what_it_wrote_and_blocks_are_per_slot() {
  cf_reset
  local L="enable refuses a target that already exists even when byte-equal (so disable cannot delete a file the project or another module had), puts one block per slot of a file for one module and takes each back, refuses './' and '//' spellings, refuses a record row that leaves the project, and a disable that keeps an edited file leaves it recorded under 'kept' for status, list and a re-enable"
  [ -f "$REAL_SCRIPTS/module.sh" ] && [ -f "$REAL_SCRIPTS/lib/modules.sh" ] || { cf "scripts/module.sh or scripts/lib/modules.sh is absent from the tree under test"; finish "$L"; return; }
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  make_sandbox
  local P="$SB_TMP/mx-e" s0="$SB_TMP/mx-e.s0" s1="$SB_TMP/mx-e.s1"

  _mx_proj "$P"
  _mx_mod "$P" ma 0.1.0 'file: h.sh -> tools/h.sh'; _mx_put "$P/modules/ma/h.sh" 'echo h'
  _mx_mod "$P" mx 0.1.0 'file: h.sh -> tools/h.sh'; _mx_put "$P/modules/mx/h.sh" 'echo h'
  _mx_mod "$P" mc 0.1.0 'block: requirements/CORPUS.md corpus-manifest a.md' 'block: requirements/CORPUS.md corpus-buckets b.md'
  printf '| A | B |\n|---|---|\n| AAA row | x |\n' > "$P/modules/mc/a.md"; printf '| C | D |\n|---|---|\n| BBB row | y |\n' > "$P/modules/mc/b.md"

  # (a) a second module whose file is byte-equal to the first's is refused, and the first's file survives its disable.
  _mx_run "$P" enable ma
  [ "$_mx_rc" -eq 0 ] || { cf "enable ma exited $_mx_rc: $_mx_out"; finish "$L"; teardown; return; }
  _md_snap "$P" > "$s0"
  _mx_run "$P" enable mx
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'tools/h.sh' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null \
    || cf "(a) enabling a module whose file is byte-equal to another module's was not refused naming tools/h.sh with a Next: line (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-240)"
  _md_snap "$P" > "$s1"; cmp -s "$s0" "$s1" || cf "(a) the refused enable changed the tree"
  grep -F 'module mx' "$P/process/MODULES" >/dev/null && cf "(a) mx is recorded though it was refused"
  _mx_run "$P" status ma
  printf '%s\n' "$_mx_out" | grep -E '^  intact +tools/h.sh' >/dev/null || cf "(a) ma's file is not intact after the refused enable: $_mx_out"
  # a file the project already had, identical to the module's copy, is refused the same way
  _mx_run "$P" disable ma; [ -e "$P/tools/h.sh" ] && cf "(a) (control) ma's file survived its own disable"
  _mx_put "$P/tools/h.sh" 'echo h'
  _mx_run "$P" enable mx
  [ "$_mx_rc" -eq 1 ] || cf "(a) enable took a file the project already had, byte-equal to the module's copy (exit $_mx_rc): $_mx_out"
  [ -f "$P/tools/h.sh" ] || cf "(a) the project's own file was removed"
  rm -f "$P/tools/h.sh"; rmdir "$P/tools" 2>/dev/null

  # (b) two blocks of one module in one file, one per slot, are two blocks.
  _mx_run "$P" enable mc
  [ "$_mx_rc" -eq 0 ] || cf "(b) enable of a module with a block in each slot of one file exited $_mx_rc: $_mx_out"
  grep -F 'AAA row' "$P/requirements/CORPUS.md" >/dev/null && grep -F 'BBB row' "$P/requirements/CORPUS.md" >/dev/null \
    || cf "(b) the file does not hold both blocks (the second replaced the first): $(tr '\n' '|' < "$P/requirements/CORPUS.md")"
  [ "$(grep -n 'AAA row' "$P/requirements/CORPUS.md" | cut -d: -f1)" -lt "$(grep -n 'KIT-MODULES:corpus-manifest' "$P/requirements/CORPUS.md" | cut -d: -f1)" ] || cf "(b) the first block is not before its own slot"
  _mx_run "$P" status mc
  [ "$(printf '%s\n' "$_mx_out" | grep -cE '^  intact +requirements/CORPUS.md')" = 2 ] || cf "(b) status does not show both blocks intact: $_mx_out"
  # edit the second block: disable removes the first, KEEPS the second, and names the right slot
  perl -pi -e 's/^(\| BBB row.*)$/$1\n| the project row | z |/' "$P/requirements/CORPUS.md"
  _mx_run "$P" disable mc
  grep -F 'AAA row' "$P/requirements/CORPUS.md" >/dev/null && cf "(b) the unedited first block was not removed"
  grep -F 'BBB row' "$P/requirements/CORPUS.md" >/dev/null || cf "(b) the edited second block was removed"
  printf '%s\n' "$_mx_out" | grep -F 'slot corpus-buckets' >/dev/null || cf "(b) disable does not name the kept block's slot: $_mx_out"

  # (c) THE KEPT RECORD: status, list and a re-enable say whose leftovers these are.
  grep -E '^kept mc 0\.1\.0$' "$P/process/MODULES" >/dev/null || cf "(c) process/MODULES has no 'kept mc' record after a disable that kept a block: $(tr '\n' '|' < "$P/process/MODULES" 2>/dev/null | cut -c1-200)"
  grep -E '^module mc ' "$P/process/MODULES" >/dev/null && cf "(c) mc is still recorded as enabled"
  _mx_run "$P" status mc
  printf '%s\n' "$_mx_out" | grep -F 'kept' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'requirements/CORPUS.md' >/dev/null || cf "(c) status of a disabled module with kept files does not say so: $_mx_out"
  _mx_run "$P" list
  printf '%s\n' "$_mx_out" | grep -E '^  mc .*kept' >/dev/null || cf "(c) list does not mark the module that left files behind: $_mx_out"
  _mx_run "$P" enable mc
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null || cf "(c) a re-enable over the kept block was not refused with a Next: line (exit $_mx_rc): $_mx_out"
  # clearing the leftover and enabling again works, and drops the kept record
  rm -f "$P/requirements/CORPUS.md"; printf '# CORPUS\n\n<!-- KIT-MODULES:corpus-manifest the slot -->\n\nmid\n\n<!-- KIT-MODULES:corpus-buckets the slot -->\n' > "$P/requirements/CORPUS.md"
  _mx_run "$P" enable mc
  [ "$_mx_rc" -eq 0 ] || cf "(c) enable after the leftover was cleared exited $_mx_rc: $_mx_out"
  grep -E '^kept ' "$P/process/MODULES" >/dev/null && cf "(c) the kept record survived a successful enable"
  _mx_run "$P" disable mc

  # (e) A RECORD ROW whose path leaves the project is refused, never acted on: process/MODULES is tracked, so a merge
  #     or a hand edit can put anything in it, and disable removes the file a row names when its sha matches.
  _mx_run "$P" enable ma
  [ "$_mx_rc" -eq 0 ] || { cf "enable ma exited $_mx_rc: $_mx_out"; finish "$L"; teardown; return; }
  printf 'outside\n' > "$SB_TMP/outside.txt"
  printf 'file %s ../outside.txt\n' "$(_old_sha "$SB_TMP/outside.txt")" >> "$P/process/MODULES"
  _mx_run "$P" disable ma
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null || cf "(e) a record row naming ../outside.txt was not refused with a Next: line (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  [ -f "$SB_TMP/outside.txt" ] || cf "(e) disable deleted a file outside the project because a record row named it"
  sed -i.bak '/outside.txt/d' "$P/process/MODULES"; rm -f "$P/process/MODULES.bak"
  _mx_run "$P" disable ma

  # (d) PATHS in one canonical form: './' and '//' and a '.' component are refused before anything is written.
  local bad
  for bad in './.git/hooks/post-checkout' 'process//KIT-VERSION' 'a/./b' 'dir/' '.GIT/hooks/post-commit' '.Git' 'Process/modules' 'MODULES/x'; do
    _mx_mod "$P" mp 0.1.0 "file: p.txt -> $bad"; _mx_put "$P/modules/mp/p.txt" p
    _md_snap "$P" > "$s0"
    _mx_run "$P" enable mp
    [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null || cf "(d) the target '$bad' was not refused with a Next: line (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
    _md_snap "$P" > "$s1"; cmp -s "$s0" "$s1" || cf "(d) the refused target '$bad' changed the tree"
  done
  [ -e "$P/.git/hooks/post-checkout" ] && cf "(d) a module placed a git hook through './.git/'"

  # (f) A SYMBOLIC LINK: a block target under a linked directory, or a linked host, is refused and the file
  #     it points at is untouched, as a file target under a linked directory already was.
  local out_dir="$SB_TMP/outside-dir"
  mkdir -p "$out_dir"; printf '# host\n\n<!-- KIT-MODULES:s the slot -->\n' > "$out_dir/t.md"
  ln -s "$out_dir" "$P/shared"; ln -s "$out_dir/t.md" "$P/linked.md"
  mkdir -p "$P/modules/ml"; printf '| X |\n|---|\n| row |\n' > "$P/modules/ml/b.md"
  cp "$out_dir/t.md" "$SB_TMP/t.before"
  for bad in 'shared/t.md' 'linked.md'; do
    _mx_mod "$P" ml 0.1.0 "block: $bad s b.md"
    _md_snap "$P" > "$s0"
    _mx_run "$P" enable ml
    [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'symbolic link' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null \
      || cf "(f) a block target '$bad' through a symbolic link was not refused naming the link (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-240)"
    cmp -s "$SB_TMP/t.before" "$out_dir/t.md" || cf "(f) the file outside the project was written through '$bad'"
  done

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE'S IGNORE LINES ARE A BLOCK AT THE END OF .gitignore, WRITTEN IN `#` COMMENTS, CREATED WITH THE FILE
# AND TAKEN BACK WITH IT.
#   Operand: a byte snapshot. Enable into an existing .gitignore and disable restore it; enable with no .gitignore
#   and disable leave none; a .gitignore with no final newline is refused with nothing written; an edited block is
#   kept and named; the slot name is reserved; one `gitignore:` line a module.
# =============================================================================
case_module_gitignore_block_is_appended_to_gitignore_and_taken_back() {
  cf_reset
  local L="a manifest's gitignore: line puts a block in # comments at the end of .gitignore (created when absent), records it, takes it back so the file is byte-equal or gone, refuses a .gitignore with no final newline before writing, keeps an edited block and names it, and refuses 'gitignore' as a block slot and a second gitignore: line"
  [ -f "$REAL_SCRIPTS/module.sh" ] && [ -f "$REAL_SCRIPTS/lib/modules.sh" ] || { cf "scripts/module.sh or scripts/lib/modules.sh is absent from the tree under test"; finish "$L"; return; }
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  make_sandbox
  local P="$SB_TMP/mx-g" s0="$SB_TMP/mx-g.s0" s1="$SB_TMP/mx-g.s1" orig

  _mx_proj "$P"
  _mx_mod "$P" mg 0.1.0 'file: f.md -> mg/f.md' 'gitignore: ig.txt'
  _mx_put "$P/modules/mg/f.md" f1
  printf '# the mg module cache\n.mg-cache/\n' > "$P/modules/mg/ig.txt"

  # (a) no .gitignore: enable creates it, in # comments, and disable leaves none.
  _md_snap "$P" > "$s0"
  _mx_run "$P" enable mg
  [ "$_mx_rc" -eq 0 ] || { cf "(a) enable of a module with a gitignore: line exited $_mx_rc: $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-240)"; finish "$L"; teardown; return; }
  [ -f "$P/.gitignore" ] || cf "(a) enable did not create .gitignore"
  [ "$(sed -n 1p "$P/.gitignore")" = '# KIT-MODULE:mg:gitignore BEGIN' ] || cf "(a) .gitignore does not open with the block's # marker: $(tr '\n' '|' < "$P/.gitignore" | cut -c1-200)"
  grep -F '<!--' "$P/.gitignore" >/dev/null && cf "(a) a <!-- marker is in .gitignore, where it is a pattern"
  grep -qxF '.mg-cache/' "$P/.gitignore" || cf "(a) the module's ignore line is not in .gitignore"
  grep -E '^block [0-9a-f]{64} \.gitignore gitignore$' "$P/process/MODULES" >/dev/null || cf "(a) process/MODULES does not record the .gitignore block: $(tr '\n' '|' < "$P/process/MODULES" | cut -c1-240)"
  _mx_run "$P" status mg
  printf '%s\n' "$_mx_out" | grep -E '^  intact +\.gitignore \(block, slot gitignore\)' >/dev/null || cf "(a) status does not show the .gitignore block intact: $_mx_out"
  _mx_run "$P" disable mg
  [ -e "$P/.gitignore" ] && cf "(a) disable left the .gitignore enable created: $(tr '\n' '|' < "$P/.gitignore")"
  _md_snap "$P" > "$s1"; cmp -s "$s0" "$s1" || cf "(a) the tree is not as it was before enable: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"

  # (b) an existing .gitignore: the block goes last, the lines above are untouched, a second enable moves nothing, and disable restores the bytes.
  printf 'node_modules/\n.env\n' > "$P/.gitignore"; orig="$(cat "$P/.gitignore")"
  _md_snap "$P" > "$s0"
  _mx_run "$P" enable mg
  [ "$_mx_rc" -eq 0 ] || cf "(b) enable into an existing .gitignore exited $_mx_rc: $_mx_out"
  [ "$(sed -n '1,2p' "$P/.gitignore")" = "$orig" ] || cf "(b) the project's own lines were changed: $(tr '\n' '|' < "$P/.gitignore" | cut -c1-200)"
  [ "$(sed -n 3p "$P/.gitignore")" = '# KIT-MODULE:mg:gitignore BEGIN' ] || cf "(b) the block is not appended after the project's lines"
  cp "$P/.gitignore" "$SB_TMP/mx-g.once"
  _mx_run "$P" enable mg
  printf '%s\n' "$_mx_out" | grep -F 'already enabled' >/dev/null || cf "(b) the second enable does not say it is already enabled: $_mx_out"
  cmp -s "$SB_TMP/mx-g.once" "$P/.gitignore" || cf "(b) the second enable changed .gitignore"
  _mx_run "$P" disable mg
  _md_snap "$P" > "$s1"; cmp -s "$s0" "$s1" || cf "(b) disable did not restore .gitignore byte for byte: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"

  # (c) no final newline: refused before anything is written, with a Next: line.
  printf 'node_modules/' > "$P/.gitignore"
  _md_snap "$P" > "$s0"
  _mx_run "$P" enable mg
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F '.gitignore' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'newline' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null \
    || cf "(c) a .gitignore with no final newline was not refused naming it and the newline, with a Next: line (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-240)"
  _md_snap "$P" > "$s1"; cmp -s "$s0" "$s1" || cf "(c) the refused enable changed the tree"
  [ -e "$P/mg/f.md" ] && cf "(c) a file was placed before the .gitignore refusal"

  # (d) an edited block is kept, named, and still acts.
  printf 'node_modules/\n' > "$P/.gitignore"
  _mx_run "$P" enable mg
  perl -pi -e 's/^(\.mg-cache\/)$/$1\n.mine\//' "$P/.gitignore"
  _mx_run "$P" status mg
  printf '%s\n' "$_mx_out" | grep -E '^  edited +\.gitignore \(block, slot gitignore\)' >/dev/null || cf "(d) status does not call the edited block edited: $_mx_out"
  _mx_run "$P" disable mg
  grep -qxF '.mine/' "$P/.gitignore" || cf "(d) disable removed an edited block"
  printf '%s\n' "$_mx_out" | grep -F '.gitignore' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'KEPT' >/dev/null || cf "(d) disable does not name the kept .gitignore: $_mx_out"

  # (e) the slot name is reserved, and a module has one gitignore: line.
  rm -f "$P/.gitignore" "$P/process/MODULES" "$P/mg/f.md"
  _mx_mod "$P" mh 0.1.0 'block: .gitignore gitignore ig.txt'; printf '.x/\n' > "$P/modules/mh/ig.txt"
  _mx_run "$P" enable mh
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'reserved' >/dev/null && printf '%s\n' "$_mx_out" | grep -F 'Next:' >/dev/null \
    || cf "(e) 'block: .gitignore gitignore' was not refused as reserved (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  _mx_mod "$P" mi 0.1.0 'gitignore: ig.txt' 'gitignore: ig2.txt'; printf '.x/\n' > "$P/modules/mi/ig.txt"; printf '.y/\n' > "$P/modules/mi/ig2.txt"
  _mx_run "$P" enable mi
  [ "$_mx_rc" -eq 1 ] && printf '%s\n' "$_mx_out" | grep -F 'two entries' >/dev/null || cf "(e) two gitignore: lines were not refused (exit $_mx_rc): $(printf '%s' "$_mx_out" | tr '\n' '|' | cut -c1-200)"
  [ -e "$P/.gitignore" ] && cf "(e) a refused enable created .gitignore"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MANIFEST THAT NAMES A HOST OR A DIRECTORY IN ANOTHER CASE THAN THE PROJECT'S, OR A ROLE THE BASE SET CARRIES, IS REFUSED.
#   Placed as written, the first is recorded in a spelling the project does not use (a row `status` then calls missing and
#   `disable` ignores), and the second is kept by every disable for as long as history carries the tag. Each is met at
#   enable, before anything is written; the same manifest spelt as the project spells it enables.
# =============================================================================
case_module_enable_refuses_a_host_or_directory_in_another_case_and_a_role_the_base_set_carries() {
  cf_reset
  local L="module.sh enable refuses, before it writes and with a Next: line, a block host spelt in another case than the file the project has, a new file under a directory spelt in another case, a role tag the base role set carries (in either case) and one process/ROLES carries; the same module spelt as the project spells it, with a role of its own, enables"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" d="$SB_WORK/modules/fab"
  mkdir -p "$d" "$SB_WORK/docs"; printf 'x\n' > "$d/f.txt"; printf 'a row\n' > "$d/g.md"; printf 'mine\n' > "$SB_WORK/docs/keep.md"
  # _fab <manifest lines…> — the fabricated module's manifest, with the header every row shares.
  _fab() { { printf 'name: fab\nversion: 0.1.0\npurpose: A fixture module.\n'; printf '%s\n' "$@"; } > "$d/module.manifest"; }
  # _row <label> <must name…> -- <manifest lines…>: refused, naming every word, a Next: line, nothing written.
  _row() {
    local label="$1" want; shift
    local names=()
    while [ "$1" != -- ]; do names+=("$1"); shift; done; shift
    _fab "$@"; _md_snap "$SB_WORK" > "$s0"
    _md_mod enable fab
    [ "$_md_rc" -eq 1 ] || cf "($label) exit $_md_rc, want 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    printf '%s\n' "$_md_out" | grep '^Next:' >/dev/null || cf "($label) no Next: line"
    for want in "${names[@]}"; do
      printf '%s\n' "$_md_out" | grep -F -- "$want" >/dev/null || cf "($label) the refusal does not name '$want': $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
    done
    _md_snap "$SB_WORK" > "$s1"
    cmp -s "$s0" "$s1" || cf "($label) the refusal changed the tree: $(diff "$s0" "$s1" | tr '\n' '|' | cut -c1-200)"
    if [ "$_md_rc" -eq 0 ]; then _md_mod disable fab; fi   # a row that was not refused leaves the module enabled; the next row starts clean
  }
  _row "a block host in another case" "project.md" "PROJECT.md" -- "block: project.md gates g.md"
  _row "a new file under a directory in another case" "DOCS/new.md" "docs" -- "file: f.txt -> DOCS/new.md"
  _row "a role the base set carries" "PM" "role" -- "role: PM   a seat" "file: f.txt -> docs/new.md"
  _row "a role the base set carries, in another case" "Pm" "role" -- "role: Pm   a seat" "file: f.txt -> docs/new.md"
  mkdir -p "$SB_WORK/process"; printf 'Keeper   a seat the project declared\n' > "$SB_WORK/process/ROLES"
  _row "a role process/ROLES carries" "Keeper" "role" -- "role: Keeper   a seat" "file: f.txt -> docs/new.md"
  # (control) the project's spelling and a role of its own
  _fab "block: PROJECT.md gates g.md" "role: Fabber   a seat" "file: f.txt -> docs/new.md"
  _md_mod enable fab
  [ "$_md_rc" -eq 0 ] || cf "(control) the same module spelt as the project spells it exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  [ -f "$SB_WORK/docs/new.md" ] || cf "(control) the file was not placed"
  # (control, case-sensitive) where `docs` and `Docs` are two directories, the exact spelling is the project's and enables
  _md_mod disable fab
  if [ ! -e "$SB_WORK/Docs" ]; then
    mkdir "$SB_WORK/Docs"
    if [ -d "$SB_WORK/Docs" ] && [ "$(ls -A "$SB_WORK" | grep -c '^[Dd]ocs$')" = 2 ]; then
      _fab "file: f.txt -> docs/two.md"
      _md_mod enable fab
      [ "$_md_rc" -eq 0 ] || cf "(control, case-sensitive) docs/two.md, where docs and Docs are both directories, exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
    fi
  fi
  unset -f _row _fab
  # (case-blindness) two spellings are one path only where the filesystem reads them as one: a project's `.git` found under
  # `.GIT` says so, and a directory a project made and named `.GIT` beside it, on a filesystem that tells the two apart, does not
  local cb="$SB_TMP/case-probe" ans
  rm -rf "$cb"; mkdir -p "$cb/.git"
  if [ -e "$cb/.GIT" ]; then ans=same; else mkdir -p "$cb/.GIT"; ans=apart; fi
  if ( KIT_MOD_ROOT="$cb"; . "$SB_WORK/scripts/lib/modules.sh" && _kit_mod_same_path docs/a.txt docs/A.txt ); then
    [ "$ans" = same ] || cf "(case-blindness) a directory named .GIT beside .git, on a filesystem that keeps them apart, made docs/a.txt and docs/A.txt one path"
  else
    [ "$ans" = apart ] || cf "(case-blindness) on a filesystem that reads .GIT as .git, docs/a.txt and docs/A.txt were two paths"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MODULE-LESS SKIP NAMES A FILE THAT IS ABSENT, AND THE SHAPE TEST READS A MANIFEST AS A FILE.
#   Operand: the two reasons the module cases give when the example module has no manifest (_md_gone_reason, _mu_example_reason), run
#   against a tree that keeps modules/example/ with its notes and setup steps and has no manifest. A reason that names a file that is
#   present there is false, and _lived_names_a_file must read a manifest as a file.
# =============================================================================
case_the_module_less_skip_reason_names_a_file_that_is_absent_and_the_shape_test_reads_a_manifest() {
  cf_reset
  local L="when a tree keeps modules/ and has deleted the manifests, the skip reason of the module cases names a file that is absent there (the manifest), not one that is present, and the shape test skp_lived applies reads a manifest as a file"
  local root fn r named n
  root="$(mktemp -d)" || { cf "(prereq) no scratch directory"; finish "$L"; return; }
  _scratch_register "$root"
  mkdir -p "$root/modules/example"
  : > "$root/modules/example/RELEASE-NOTES.md"; : > "$root/modules/example/SETUP.md"
  for fn in _md_gone_reason _mu_example_reason; do
    r="$(REAL_REPO_ROOT="$root" "$fn")"
    [ -n "$r" ] || { cf "($fn) gives no reason on a tree with no manifest"; continue; }
    _lived_names_a_file "$r" || cf "($fn) its reason names no file the shape test reads: $r"
    n=0
    for named in $(printf '%s' "$r" | grep -oE '[A-Za-z0-9_./-]+\.(md|sh|json|js|py|txt|yml|yaml|example|skeleton|template|manifest)'); do
      n=$((n + 1))
      [ ! -e "$root/$named" ] || cf "($fn) its reason names $named, which is present in the tree it judged: $r"
    done
    [ "$n" -gt 0 ] || cf "($fn) its reason names no file at all: $r"
  done
  _lived_names_a_file "modules/example/module.manifest is absent from this tree" || cf "(shape) a reason naming module.manifest is not read as naming a file"
  rm -rf "$root"
  finish "$L"
}

# =============================================================================
# CASE — THE MODULE FILE WRITER REFUSES A DIRECTORY ABOVE ITS DESTINATION THAT IS A LINK, AND WRITES NOTHING THROUGH IT.
#   Operand: _kit_mod_place_file called directly (the scans refuse such a path first, so no command reaches it) with a
#   destination under a directory that is a link to one outside the project, and under a plain directory. The link: exit 1,
#   the rule's record, a Next line, nothing outside. The plain one: the file is placed.
# =============================================================================
case_the_module_file_writer_refuses_a_linked_directory_above_its_destination() {
  cf_reset
  local L="the module file writer refuses a destination whose parent directory is a symbolic link (exit 1, a record, a Next line, nothing written where the link points) and places a file under a plain directory"
  [ -f "$REAL_SCRIPTS/lib/modules.sh" ] || { cf "scripts/lib/modules.sh is absent from the tree under test"; finish "$L"; return; }
  make_sandbox
  local P="$SB_TMP/pf" o="$SB_TMP/pf-out" out rc
  mkdir -p "$P/scripts/lib" "$P/plain" "$o"
  cp "$REAL_SCRIPTS"/lib/*.sh "$P/scripts/lib/"
  printf 'new\n' > "$SB_TMP/pf-rend"
  ln -s "$o" "$P/linked" 2>/dev/null || { skp "$L" "this filesystem takes no symbolic link"; teardown; return; }
  _pf() { ( cd "$P" && . ./scripts/lib/modules.sh && KIT_MOD_ROOT="$P" KIT_PROGRESS_DIR="$SB_TMP/pf-records" _kit_mod_place_file "$SB_TMP/pf-rend" "$P/$1" - ) 2>&1; }
  out="$(_pf linked/sub/f.txt)"; rc=$?
  [ "$rc" -eq 1 ] || cf "(link) the writer exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"Next:"*) ;; *) cf "(link) the refusal has no Next line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  [ -z "$(ls -A "$o")" ] || cf "(link) something was written where the link points: $(ls -A "$o" | tr '\n' ' ')"
  [ "$(cat "$SB_TMP"/pf-records/*.tsv 2>/dev/null | grep -c 'refusal=module-path-through-link')" -eq 1 ] || cf "(link) no single refusal=module-path-through-link record"
  out="$(_pf plain/sub/f.txt)"; rc=$?
  { [ "$rc" -eq 0 ] && [ "$(cat "$P/plain/sub/f.txt" 2>/dev/null)" = new ]; } || cf "(control) the writer did not place a file under a plain directory: rc $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE THE KIT SHIPS PACKED IS READ IN PLACE: ENABLE PLACES WHAT A LOOSE COPY PLACES, AND DISABLE IS ITS INVERSE.
#   Operand: the shipped example module, as a pack built in the sandbox (modules/example is removed from it) against a
#   loose control. The pack is unpacked nowhere in the project: after enable no modules/ directory holds the module.
# =============================================================================

# _mp_pack_example — in the sandbox, modules/example becomes a module pack of its own name, committed.
_mp_pack_example() {
  local names pdir pext
  names="$(_pkc_names)"; pdir="${names%% *}"; pext="${names#* }"; pext="${pext%% *}"
  mkdir -p "$SB_TMP/psrc/modules" "$SB_WORK/$pdir" || return 1
  cp -R "$SB_WORK/modules/example" "$SB_TMP/psrc/modules/example" || return 1
  sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/psrc" "$SB_WORK/$pdir/example.$pext" example 1700000000 >/dev/null 2>&1 || return 1
  rm -rf "$SB_WORK/modules/example"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] ship the example module packed" --quiet >/dev/null 2>&1
}
# _mp_snap_without_module — _md_snap of the sandbox, less the module's own source (its loose directory, or the packs).
_mp_snap_without_module() { _md_snap "$SB_WORK" | grep -v -e '  \./modules/example/' -e '  \./packs/' || true; }

case_module_enable_reads_a_pack_and_disable_is_its_inverse() {
  cf_reset
  local L="module.sh enable reads a module out of its pack and places the files, the record and the git status a loose copy places, unpacking nothing into the project, and disable leaves the tree byte-identical to before"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  local ctl_snap ctl_status ctl_rec pre post st
  _md_sandbox
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(control) the loose enable exited $_md_rc: $_md_out"
  ctl_snap="$(_mp_snap_without_module)"; ctl_status="$(git -C "$SB_WORK" status --short)"; ctl_rec="$(cat "$SB_WORK/process/MODULES" 2>/dev/null)"
  teardown
  _md_sandbox
  _mp_pack_example || _fixture_die "${FUNCNAME[0]}: the example module was not packed"
  [ ! -e "$SB_WORK/modules/example" ] || _fixture_die "${FUNCNAME[0]}: the loose copy is still in the sandbox"
  pre="$(_md_snap "$SB_WORK")"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(a) enable exited $_md_rc on a packed module: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  post="$(_mp_snap_without_module)"
  [ "$post" = "$ctl_snap" ] || cf "(a) the files enable placed differ from the loose control's: $(diff <(printf '%s\n' "$ctl_snap") <(printf '%s\n' "$post") | head -4 | tr '\n' '|')"
  [ "$(git -C "$SB_WORK" status --short)" = "$ctl_status" ] || cf "(a) git status differs from the loose control's"
  [ "$(cat "$SB_WORK/process/MODULES" 2>/dev/null)" = "$ctl_rec" ] || cf "(a) process/MODULES differs from the loose control's"
  [ ! -e "$SB_WORK/modules/example" ] || cf "(a) enable left a modules/example directory in the project"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(b) disable exited $_md_rc: $_md_out"
  st="$(git -C "$SB_WORK" status --short)"
  [ -z "$st" ] || cf "(b) git status is not clean after disable: $(printf '%s' "$st" | tr '\n' '|' | cut -c1-200)"
  [ "$(_md_snap "$SB_WORK")" = "$pre" ] || cf "(b) the tree after disable is not the tree before enable"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REFUSAL OVER A PACKED MODULE'S FILE SAYS WHERE TO FIX IT: A PACK HOLDS NO modules/<name>/ TO EDIT.
#   The same unreadable manifest, once in a loose module and once in the module's pack. Both refuse the same way and
#   change nothing; the loose refusal sends the reader to modules/<name>/, the packed one to eject the module first.
# =============================================================================
case_a_packed_modules_manifest_refusal_says_to_eject_the_module_before_fixing_it() {
  cf_reset
  local L="module.sh enable on an unreadable manifest names modules/<name>/ for a loose module, and for a packed one says ./scripts/pack.sh unpack <name> ejects the editable copy first; both refuse (exit 1) and the unreadable-manifest record is the same"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  local loose_out
  _md_sandbox
  printf 'frobnicate: yes\n' >> "$SB_WORK/modules/example/module.manifest"
  _md_mod enable example
  [ "$_md_rc" -eq 1 ] || cf "(loose) enable exited $_md_rc on an unreadable manifest, not 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  loose_out="$_md_out"
  printf '%s\n' "$loose_out" | grep -F 'Next: fix the manifest in modules/example/ (' >/dev/null \
    || cf "(loose) the Next: line does not send the reader to modules/example/: $(printf '%s' "$loose_out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$loose_out" | grep -F 'pack.sh unpack' >/dev/null && cf "(loose) a loose module's refusal talks of unpacking a pack"
  teardown
  _md_sandbox
  printf 'frobnicate: yes\n' >> "$SB_WORK/modules/example/module.manifest"
  _mp_pack_example || _fixture_die "${FUNCNAME[0]}: the example module was not packed"
  _md_mod enable example
  [ "$_md_rc" -eq 1 ] || cf "(packed) enable exited $_md_rc on an unreadable manifest, not 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F "Next: fix the manifest in modules/example/, after ./scripts/pack.sh unpack example ejects it" >/dev/null \
    || cf "(packed) the Next: line does not say to eject the module before fixing its manifest: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  [ "$(_md_recs module-manifest-bad)" = 1 ] || cf "(packed) no single refusal=module-manifest-bad record"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — module.sh list SHOWS A PACKED MODULE, READS A LOOSE COPY OF IT FIRST AND SAYS SO, AND PASSES OVER A PACK THAT IS NOT ONE.
#   A tree pack beside the module pack is not listed and not read past its member list; a pack git cannot read is
#   named with the command that says why, and the listing still shows the module.
# =============================================================================
case_module_list_shows_a_packed_module() {
  cf_reset
  local L="module.sh list shows a packed module with its version and 'disabled', reads a loose copy of it first and says so, lists no pack that holds no module, and names a pack it cannot read without losing the listing"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _md_sandbox
  local names pdir pext line exv exre
  names="$(_pkc_names)"; pdir="${names%% *}"; pext="${names#* }"; pext="${pext%% *}"
  cp -R "$SB_WORK/modules/example" "$SB_TMP/loose-example"
  exv="$(sed -n 's/^version: *//p' "$SB_TMP/loose-example/module.manifest" | sed -n 1p)"; exre="${exv//./\\.}"   # the example's own version, read, not typed
  [ -n "$exv" ] || _fixture_die "${FUNCNAME[0]}: the example module's version was not found in its module.manifest"
  _mp_pack_example || _fixture_die "${FUNCNAME[0]}: the example module was not packed"
  mkdir -p "$SB_TMP/tsrc/docs" && printf 'x\n' > "$SB_TMP/tsrc/docs/x.md" \
    && sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/tsrc" "$SB_WORK/$pdir/notmodule.$pext" notmodule 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the tree pack was not built"
  _md_mod list
  [ "$_md_rc" -eq 0 ] || cf "(a) list exited $_md_rc: $_md_out"
  line="$(printf '%s\n' "$_md_out" | grep -E "^  example +$exre +disabled" || true)"
  [ -n "$line" ] || cf "(a) list does not show the packed example module with its version and 'disabled': $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'notmodule' >/dev/null && cf "(b) list names a pack that holds no module"
  printf '%s\n' "$_md_out" | grep -F 'loose copy' >/dev/null && cf "(a) list prints a shadow note with no loose copy"
  printf 'not a bundle\n' > "$SB_WORK/$pdir/broken.$pext"
  _md_mod list
  [ "$_md_rc" -eq 0 ] || cf "(c) list exited $_md_rc beside an unreadable pack: $_md_out"
  printf '%s\n' "$_md_out" | grep -E "^  example +$exre +disabled" >/dev/null || cf "(c) the listing lost the module beside an unreadable pack"
  printf '%s\n' "$_md_out" | grep -F 'pack.sh verify broken' >/dev/null || cf "(c) the unreadable pack is not named with the command that says why: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  rm -f "$SB_WORK/$pdir/broken.$pext"
  # (c2) a pack whose own ref names another pack is refused as pack.sh refuses it: not listed, named with the command that says why.
  mkdir -p "$SB_TMP/msrc/modules" && cp -R "$SB_TMP/loose-example" "$SB_TMP/msrc/modules/mislabeled" \
    && sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/msrc" "$SB_WORK/$pdir/mislabeled.$pext" other 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the mislabelled pack was not built"
  _md_mod list
  printf '%s\n' "$_md_out" | grep -E '^  mislabeled ' >/dev/null && cf "(c2) list shows a module from a pack whose ref names another pack: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'pack.sh verify mislabeled' >/dev/null || cf "(c2) the mislabelled pack is not named with the command that says why: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -E "^  example +$exre +disabled" >/dev/null || cf "(c2) the listing lost the module beside the mislabelled pack"
  rm -f "$SB_WORK/$pdir/mislabeled.$pext"
  cp -R "$SB_TMP/loose-example" "$SB_WORK/modules/example"
  sed -i.bak 's/^version:.*/version: 9.9.9/' "$SB_WORK/modules/example/module.manifest"; rm -f "$SB_WORK/modules/example/module.manifest.bak"
  _md_mod list
  printf '%s\n' "$_md_out" | grep -E '^  example +9\.9\.9 ' >/dev/null || cf "(d) list does not read the loose copy of a module that is also packed: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'a loose copy of it is read' >/dev/null || cf "(d) list does not say the loose copy is the one read"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(d) enable exited $_md_rc with a loose and a packed copy: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  grep -F '9.9.9' "$SB_WORK/process/MODULES" >/dev/null || cf "(d) enable did not read the loose copy: process/MODULES does not record its version"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE IS REFUSED A PATH A PACK THE MANIFEST LISTS HOLDS, AS IT IS ONE A LOOSE CORE FILE HOLDS.
#   The manifest lists the pack, not its members: the pack's files are the kit's own all the same, whether it is unpacked
#   (the path is taken) or not (a later unpack would collide with what the module placed). Operand: the example module
#   places .claude/roles/example.md; the fixture pack holds `.claude/roles/Example.md` (capital E), the one member that names it, and the
#   comparison folds the case, so the pack holds that path as far as a case-folding tree is concerned.
# =============================================================================
case_module_enable_refuses_a_path_a_listed_pack_holds() {
  cf_reset
  local L="module.sh enable refuses a path a pack listed in the shipped manifest holds, as the kit's own file, with a Next line, a record and nothing written, and a manifest that lists no such pack refuses nothing"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local names pdir pext s0="$SB_TMP/snap0" s1="$SB_TMP/snap1"
  names="$(_pkc_names)"; pdir="${names%% *}"; pext="${names#* }"; pext="${pext%% *}"
  mkdir -p "$SB_TMP/psrc/.claude/roles" "$SB_WORK/$pdir" "$SB_WORK/process" || _fixture_die "${FUNCNAME[0]}: no fixture directory"
  printf 'the kit own role doc\n' > "$SB_TMP/psrc/.claude/roles/Example.md"
  sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/psrc" "$SB_WORK/$pdir/fix.$pext" fix 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the pack was not built"
  printf '%s  %s  KIT  -\n' "$(printf '%064d' 0)" "$pdir/fix.$pext" > "$SB_WORK/process/KIT-MANIFEST"
  _md_snap "$SB_WORK" > "$s0"
  _md_mod enable example
  [ "$_md_rc" -eq 1 ] || cf "(a) enable exited $_md_rc, want 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F "one of the kit's own files" >/dev/null || cf "(a) the refusal does not say the path is one of the kit's own files: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F '.claude/roles/example.md' >/dev/null || cf "(a) the refusal does not name the path"
  printf '%s\n' "$_md_out" | grep -F 'Next:' >/dev/null || cf "(a) no Next: line"
  [ "$(_md_recs module-enable-conflict)" -ge 1 ] || cf "(a) no refusal=module-enable-conflict record"
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(a) the refusal changed the tree"
  # (b) control: a pack that does not hold the path.
  rm -f "$SB_WORK/$pdir/fix.$pext"
  mkdir -p "$SB_TMP/psrc2/docs" && printf 'x\n' > "$SB_TMP/psrc2/docs/x.md" \
    && sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/psrc2" "$SB_WORK/$pdir/fix.$pext" fix 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the control pack was not built"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(b) enable refused when no pack the manifest lists holds the path (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  # (c) a pack whose own ref names another pack is read as nothing, as pack.sh and the module reader read it: the path it holds is taken.
  _md_mod disable example >/dev/null 2>&1 || true
  rm -f "$SB_WORK/$pdir/fix.$pext"
  sh "$SB_WORK/scripts/lib/kitpack.sh" build "$SB_TMP/psrc" "$SB_WORK/$pdir/fix.$pext" other 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the mis-named pack was not built"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(c) a pack named fix by its file and other by its own ref was read as fix (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — NO FILE A PACKED MODULE PLACES, AND NO LINE ENABLE PRINTS FOR IT, POINTS INTO A modules/<name>/ THE PROJECT LACKS.
#   A module read from its pack leaves no modules/<name>/ in the project, so a path into it that does not say how to
#   unpack it (./scripts/pack.sh unpack <name>) leads nowhere. Read: each source the manifest places, the SETUP.md enable
#   prints, and enable's own output on a packed module (the example module, packed). The control is a planted module.
# =============================================================================
_pm_sources() {  # <module dir> — each source file the manifest places, and SETUP.md
  sed -n -e 's/^file: *\([^ ]*\) -> .*/\1/p' -e 's/^arm: *\([^ ]*\) -> .*/\1/p' -e 's/^move-check: *\([^ ]*\) -> .*/\1/p' \
    -e 's/^qa-cell: *\([^ ]*\) -> .*/\1/p' -e 's/^fragment: *[A-Za-z]* *[^ ]* *\([^ ]*\).*/\1/p' \
    -e 's/^block: *[^ ]* *[^ ]* *\([^ ]*\).*/\1/p' -e 's/^gitignore: *\([^ ]*\).*/\1/p' "$1/module.manifest"
  echo SETUP.md
}
_pm_dangling() {  # <module dir> <name> — "<file>:<line>" for each placed source or printed SETUP.md line naming modules/<name> without the unpack command
  local d="$1" n="$2" f
  while IFS= read -r f; do
    [ -f "$d/$f" ] || continue
    # enable prints SETUP.md without its KIT-CLASS marker, which says where the file stays in the kit.
    { if [ "$f" = SETUP.md ]; then sed '/^<!-- KIT-CLASS:.*-->$/d' "$d/$f"; else cat "$d/$f"; fi; } \
      | grep -n -F -e "modules/$n" | grep -v -F -e "pack.sh unpack $n" | sed "s|^|$f:|" || true
  done <<PM_SRC_EOF
$(_pm_sources "$d")
PM_SRC_EOF
  return 0
}
case_a_packed_module_names_no_path_a_packed_project_lacks() {
  cf_reset
  local L="no source file a module places, no SETUP.md and no line enable prints on a packed module names a modules/<name>/ path without the command that unpacks it, in the example module packed and in each module pack the kit ships"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  local t got kp="$REAL_SCRIPTS/lib/kitpack.sh" pack n members
  t="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$t"
  # THE CONTROL: one placed file and a SETUP.md that point into the module, one line that says how to unpack it.
  mkdir -p "$t/c"
  printf 'name: pk\nfile: a.md -> .claude/a.md\nfile: b.md -> .claude/b.md\n' > "$t/c/module.manifest"
  printf 'see modules/pk/SETUP.md\n' > "$t/c/a.md"; printf 'run ./scripts/pack.sh unpack pk, then modules/pk/x\n' > "$t/c/b.md"
  printf 'read modules/pk/README.md\n' > "$t/c/SETUP.md"
  got="$(_pm_dangling "$t/c" pk | tr '\n' '|')"
  [ "$got" = "a.md:1:see modules/pk/SETUP.md|SETUP.md:1:read modules/pk/README.md|" ] || cf "(instrument) the scan read its planted module as [$got]; the verdict below is untrustworthy"
  rm -rf "$t"
  _md_sandbox
  got="$(_pm_dangling "$SB_WORK/modules/example" example)"
  [ -z "$got" ] || cf "(a) the example module's own files point into modules/example/ without the unpack command: $(printf '%s' "$got" | tr '\n' '|' | cut -c1-240)"
  _mp_pack_example || _fixture_die "${FUNCNAME[0]}: the example module was not packed"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(b) enable exited $_md_rc on a packed module: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  got="$(printf '%s\n' "$_md_out" | grep -F -e 'modules/example' | grep -v -F -e 'pack.sh unpack example' || true)"
  [ -z "$got" ] || cf "(b) enable's output on a packed module points into modules/example/ without the unpack command: $(printf '%s' "$got" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'pack.sh unpack example' >/dev/null || cf "(b) enable's output does not say how to get the module's setup script out of the pack"
  # THE SHIPPED PACKS: each module pack this tree holds, read for the same.
  t="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$t"
  for pack in "$REAL_REPO_ROOT"/packs/*.kitpack; do
    [ -f "$pack" ] || continue
    n="${pack##*/}"; n="${n%.*}"
    members="$(sh "$kp" ls "$pack" 2>/dev/null </dev/null)" || { cf "(c) the pack $n cannot be read: ./scripts/pack.sh verify $n says why"; continue; }
    grep -q "^[0-7]* modules/$n/module.manifest\$" <<< "$members" || continue
    mkdir -p "$t/$n" && sh "$kp" unpack "$pack" "$t/$n" >/dev/null 2>&1 </dev/null || { cf "(c) the pack $n was not unpacked"; continue; }
    got="$(_pm_dangling "$t/$n/modules/$n" "$n")"
    [ -z "$got" ] || cf "(c) the module pack $n places or prints a pointer into modules/$n/ that a packed project lacks: $(printf '%s' "$got" | tr '\n' '|' | cut -c1-240)"
  done
  rm -rf "$t"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE OUTCOME LINES CARRY NO COLOUR CODE WHEN STDOUT IS NOT A TERMINAL.
# PASS, FAIL, SKIP and N/A lines written to a file, a pipe or a CI log hold the plain words. (The recorders run in a subshell here,
# so the counters they keep are not read.)
# =============================================================================
case_the_outcome_lines_carry_no_colour_code_off_a_terminal() {
  cf_reset
  local L="the outcome recorders print plain PASS, FAIL, SKIP and N/A lines when stdout is a file, with no colour code on any of them" f out
  make_sandbox
  f="$SB_TMP/outcome-lines"
  ( ok "c-pass"; bad "c-fail" "why"; skp "c-skip" "why"; skp_lived "c-lived" "needs CLAUDE.md" ) > "$f" 2>&1
  [ -s "$f" ] || cf "(a) the recorders printed nothing"
  out="$(tr -d '\033' < "$f" | cmp - "$f" >/dev/null 2>&1 && echo plain)"
  [ "$out" = plain ] || cf "(a) an escape character reached the file: $(sed -n l "$f" | head -2 | tr '\n' '|')"
  [ "$(grep -c -E '^  (PASS|FAIL|SKIP|N/A) ' "$f")" = 4 ] || cf "(b) the four lines are not '  <WORD> <name>': $(head -4 "$f" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — module.sh list LEAVES QUIETLY WHEN ITS READER HAS GONE, AND SHOWS A WRITE THAT REALLY FAILS.
#   Operand: module.sh list into `grep -q` on its first line, with a read of a module's kept version that
#   takes a second (so the reader has gone before the next line is written), SIGPIPE ignored and at its default.
#   The control opens standard output read-only (any write to it fails): the failure is shown.
# =============================================================================
case_module_list_leaves_quietly_when_its_reader_closes_and_shows_a_failed_write() {
  cf_reset
  local L="module.sh list into a reader that has gone says nothing and exits 0, with SIGPIPE ignored or at its default, and a standard output that cannot be written is reported on stderr with a nonzero exit"
  [ -f "$REAL_SCRIPTS/module.sh" ] || { cf "scripts/module.sh is absent from the tree under test"; finish "$L"; return; }
  make_sandbox
  local P="$SB_TMP/mq" mode err rc
  _mx_proj "$P"
  _mx_mod "$P" ma 0.1.0 'file: h.sh -> tools/ma.sh'; _mx_put "$P/modules/ma/h.sh" 'echo a'
  printf '%s\n' 'kit_mod_kept_version() { sleep 1; return 0; }' >> "$P/scripts/lib/modules.sh"
  for mode in default ignored; do
    err="$SB_TMP/mq-$mode.err"; rc=0
    ( cd "$P" && [ "$mode" = default ] || trap '' PIPE
      set -o pipefail
      env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh list 2>"$err" </dev/null | { IFS= read -r _l && case "$_l" in *'modules this kit ships'*) ;; *) false ;; esac; } ) || rc=$?
    [ "$rc" -eq 0 ] || cf "($mode) module.sh list into a reader that stopped after the first line made the pipeline exit $rc"
    [ ! -s "$err" ] || cf "($mode) module.sh list wrote to stderr after its reader had gone: $(tr '\n' '|' < "$err" | cut -c1-200)"
  done
  err="$SB_TMP/mq-closed.err"; rc=0
  ( cd "$P" && env -u CLAUDE_PROJECT_DIR LC_ALL=C KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh list 2>"$err" 1</dev/null ) || rc=$?   # LC_ALL=C: the words are the shell builtin's own, which a catalog would translate
  [ "$rc" -ne 0 ] || cf "(control) module.sh list with an unwritable standard output exited 0"
  grep -F 'write error' "$err" >/dev/null || cf "(control) module.sh list with an unwritable standard output did not report the failed write: $(tr '\n' '|' < "$err" | cut -c1-200)"
  err="$SB_TMP/mq-shut.err"; rc=0
  ( cd "$P" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh list 2>"$err" >&- </dev/null ) || rc=$?
  [ "$rc" -ne 0 ] || cf "(closed) module.sh list with standard output closed exited 0"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PROJECT THAT DELETED AN ADD-ON'S DIRECTORY KEEPS ITS MANIFEST ROWS, AND THE CASES THAT READ THE MANIFEST SAY SO.
#
# process/MODULES.md lets a project delete an add-on's directory and keep its row. The self-test cases that walk the shipped
# manifest (the paths exist; the cited case names are defined) must then read the add-on's files as removed, not as a tree
# that lost them, or the first self-test run after that deletion is red for no defect. The add-on's directory is recognised
# by the one row only an add-on's directory holds, its module.manifest; a path under any other missing directory is not
# excused, a path under a PRESENT add-on directory is not excused, and an unadopted tree excuses nothing (its absence is a
# defect there). Rows are known-correct answers on a fabricated root; the expectation is typed here because deriving it from
# the manifest under test would agree with a broken reader.
# =============================================================================
case_a_deleted_add_on_directory_is_read_as_removed_in_an_adopted_tree() {
  cf_reset
  make_sandbox
  local L="a path under an add-on directory that a project deleted (its module.manifest row kept) is read as removed on an adopted tree and as a defect on an unadopted one; a path under a missing directory that holds no module.manifest row, and a path under an add-on directory that is present, are never excused"
  local r="$SB_TMP/fab" h; h="$(printf '%064d' 0)"
  mkdir -p "$r/process" "$r/scripts" "$r/modules/kept/test"
  : > "$r/modules/kept/module.manifest"
  {
    printf '%s  %s  %s  %s\n' "$h" modules/gone/module.manifest KIT -
    printf '%s  %s  %s  %s\n' "$h" modules/gone/test/cases/gone.sh KIT -
    printf '%s  %s  %s  %s\n' "$h" modules/kept/module.manifest KIT -
    printf '%s  %s  %s  %s\n' "$h" modules/kept/test/cases/kept.sh KIT -
    printf '%s  %s  %s  %s\n' "$h" process/deeper/file.md KIT -
  } > "$r/process/KIT-MANIFEST"
  _member_removed_in "$r" modules/gone/test/cases/gone.sh || cf "a file under a deleted add-on directory (its module.manifest row kept) was not read as removed"
  _member_removed_in "$r" modules/gone/module.manifest || cf "the deleted add-on's own module.manifest row was not read as removed"
  _member_removed_in "$r" modules/kept/test/cases/kept.sh && cf "a file missing from an add-on directory that is still PRESENT was excused"
  _member_removed_in "$r" process/deeper/file.md && cf "a file under a missing directory that holds no add-on row was excused: an accidental deletion would pass"
  local real_root="$REAL_REPO_ROOT" real_scripts="$REAL_SCRIPTS"
  REAL_REPO_ROOT="$r"; REAL_SCRIPTS="$r/scripts"
  _member_removed modules/gone/test/cases/gone.sh && cf "an unadopted tree excused a deleted add-on's file: its absence is a defect there"
  printf '%s\n' "$KIT_STAMP_MARK" > "$r/scripts/config.sh"
  _member_removed modules/gone/test/cases/gone.sh || cf "an adopted tree (kit-init's stamp receipt present) did not read a deleted add-on's file as removed"
  _member_removed process/deeper/file.md && cf "an adopted tree excused a file under a missing directory that is no add-on's"
  REAL_REPO_ROOT="$real_root"; REAL_SCRIPTS="$real_scripts"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — disable AND status OF A NAME THE KIT SHIPS NO MODULE FOR AND THE PROJECT'S RECORD DOES NOT KNOW ARE REFUSED, AS enable IS.
#   The contract refuses an unknown module, pointing at the list. A name the record holds (enabled, unfinished or kept) stays
#   reachable when the kit no longer holds its directory, since disable is how a project takes such a record back. Operand: a
#   name nothing holds (refused, nothing changes), a shipped module that was never enabled (nothing to do, exit 0) and an
#   enabled example module whose directory was then deleted (status and disable both work).
# =============================================================================
case_disable_and_status_refuse_a_module_nothing_holds_and_reach_a_recorded_one() {
  cf_reset
  local L="module.sh disable and status refuse (exit 1, module-unknown, a Next: line, nothing changed) a name the kit ships no module for and process/MODULES does not record, say 'nothing to do' for a shipped module never enabled, and still reach a recorded module whose directory was deleted, where disable's commit hint carries the trunk caveat enable's does"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  local cmd s0="$SB_TMP/snap0" s1
  _md_sandbox
  s0="$SB_TMP/snap-a"; _md_snap "$SB_WORK" > "$s0"
  for cmd in disable status; do
    _md_mod "$cmd" no-such-module
    [ "$_md_rc" -eq 1 ] || cf "($cmd) an unknown name exited $_md_rc, not 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F "no module 'no-such-module'" >/dev/null || cf "($cmd) the refusal does not name the module: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F 'Next:' >/dev/null || cf "($cmd) no Next: line"
    [ "$(_md_recs module-unknown)" = 1 ] || cf "($cmd) no single refusal=module-unknown record"
  done
  s1="$SB_TMP/snap-b"; _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "an unknown name changed the tree"
  _md_mod disable example
  { [ "$_md_rc" -eq 0 ] && printf '%s\n' "$_md_out" | grep -F 'not enabled; nothing to do' >/dev/null; } || cf "(control) disable of a shipped module never enabled did not say there is nothing to do (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable: $_md_out"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] the example module enabled" >/dev/null 2>&1
  rm -rf "$SB_WORK/modules/example"
  _md_mod status example
  { [ "$_md_rc" -eq 0 ] && printf '%s\n' "$_md_out" | grep -F 'enabled' >/dev/null; } || cf "(recorded) status of an enabled module whose directory was deleted did not report it (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(recorded) disable of an enabled module whose directory was deleted exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$_md_out" | grep -F 'read the TRUNK' | grep -F 'keeps acting' >/dev/null \
    || cf "(trunk) disable does not say what the module added keeps acting until the commit is pushed, as enable says it acts only once pushed: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-260)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE git add LINE A DISABLE PRINTS NAMES ONLY PATHS GIT CAN ADD.
#   An enable that was never committed leaves git no record of the files; a disable then removes them, and a printed
#   `git add -A -- <path>` over a path that is neither on disk nor in the index is a pathspec error. Operand: the example
#   module enabled and disabled with nothing committed in between (the line is not printed; the output says there is
#   nothing to commit), and enabled, committed, then disabled (the line is printed, and running it succeeds).
# =============================================================================
case_the_commit_line_a_disable_prints_names_only_paths_git_can_add() {
  cf_reset
  local L="module.sh disable prints no git add line, and says there is nothing to commit, when the enable it takes back was never committed, and prints one that runs without a pathspec error when it was"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  local line rc
  _md_sandbox
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] the sandbox before the enable" >/dev/null 2>&1
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable: $_md_out"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(uncommitted) disable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$_md_out" | grep -F 'git add -A --' >/dev/null && cf "(uncommitted) disable printed a git add line for files git never held: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$_md_out" | grep -F 'nothing to commit' >/dev/null || cf "(uncommitted) disable does not say there is nothing to commit: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod enable example
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] the example module enabled" >/dev/null 2>&1
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(committed) disable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  line="$(printf '%s\n' "$_md_out" | grep -F 'git add -A --' | sed -n '1p')"
  [ -n "$line" ] || cf "(committed) disable printed no git add line for files git holds: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  if [ -n "$line" ]; then
    rc=0; ( cd "$SB_WORK" && sh -c "$line" ) >/dev/null 2>&1 || rc=$?
    [ "$rc" -eq 0 ] || cf "(committed) the printed line failed (exit $rc): $line"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — enable's HINT SAYS THE ENABLE IS THE PERSON'S YES, RECORDED IN THE DECISION REGISTER IN THE SAME COMMIT.
#   process/MODULES.md says it once; the agent that runs enable reads what enable prints, so the line is printed there, and
#   it names the file the register is. A disable's hint does not carry it: taking a module back is not the yes.
# =============================================================================
case_enable_says_to_record_the_persons_yes_in_the_decision_register() {
  cf_reset
  local L="module.sh enable prints that the enable is the person's yes, to be recorded in requirements/DECISIONS.md in the same commit, and disable does not"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable: $_md_out"
  printf '%s\n' "$_md_out" | grep -F 'requirements/DECISIONS.md' | grep -F "person's yes" >/dev/null \
    || cf "(enable) the hint does not say to record the person's yes in requirements/DECISIONS.md: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  [ -f "$REAL_REPO_ROOT/requirements/DECISIONS.md" ] || cf "(control) requirements/DECISIONS.md, the file the hint names, is not in this tree"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] the example module enabled" >/dev/null 2>&1
  _md_mod disable example
  printf '%s\n' "$_md_out" | grep -F 'DECISIONS.md' >/dev/null && cf "(disable) a disable's hint carries the enable's decision line"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — TWO enable OR disable RUNS IN ONE PROJECT DO NOT OVERLAP: THE SECOND REFUSES WHILE THE FIRST LIVES, AND A DEAD HOLDER'S LOCK IS TAKEN OVER.
#   A pair of enables of one module, run together, shared one side file of the record and each took out the other's writes,
#   leaving the module recorded as enabled with files missing. The lock is a directory in the git directory holding its
#   holder's pid. Operand: a lock held by a live process (the run refuses module-busy, exit 1, a Next: line, nothing
#   written), a lock held by a pid that is gone (taken over; the run completes), a lock with no pid yet and a fresh
#   directory (refused: its holder is between two statements), and a plain run (no lock left behind).
# =============================================================================
case_a_second_enable_or_disable_refuses_while_the_first_holds_the_project_lock() {
  cf_reset
  local L="module.sh enable and disable refuse (exit 1, module-busy, a Next: line, nothing written) while another run's lock is held by a live process or is brand new with no pid, take over the lock of a process that is gone, clear a claim a killed run leaked, refuse a lock directory that cannot be made as module-no-lock, and leave no lock after a plain run"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  _md_sandbox
  local gd lock live dead s0="$SB_TMP/snap0" s1="$SB_TMP/snap1" cmd
  gd="$(git -C "$SB_WORK" rev-parse --git-dir)"; case "$gd" in /*) ;; *) gd="$SB_WORK/$gd" ;; esac
  lock="$gd/kit-module.lock"
  sleep 60 & live=$!
  local _try=0
  while :; do   # a pid that is gone: probe it, because a reaped pid can be handed to a new process at once
    ( exit 0 ) & dead=$!; wait "$dead" 2>/dev/null
    kill -0 "$dead" 2>/dev/null || break
    _try=$((_try + 1)); [ "$_try" -lt 20 ] || _fixture_die "${FUNCNAME[0]}: no pid that is gone could be found"
  done
  _md_snap "$SB_WORK" > "$s0"
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"
  for cmd in enable disable; do
    _md_mod "$cmd" example
    [ "$_md_rc" -eq 1 ] || cf "(live, $cmd) the run exited $_md_rc, not 1: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F "pid $live" >/dev/null || cf "(live, $cmd) the refusal does not name the holder's pid: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$_md_out" | grep -F 'Next:' | grep -F "$lock" >/dev/null || cf "(live, $cmd) the Next: line does not name the lock to remove"
    [ "$(_md_recs module-busy)" = 1 ] || cf "(live, $cmd) no single refusal=module-busy record"
  done
  _md_snap "$SB_WORK" > "$s1"
  cmp -s "$s0" "$s1" || cf "(live) a refused run changed the tree"
  [ -d "$lock" ] || cf "(live) a refused run removed the other run's lock"
  kill "$live" 2>/dev/null; wait "$live" 2>/dev/null
  rm -rf "$lock"; mkdir "$lock"
  _md_mod enable example
  [ "$_md_rc" -eq 1 ] || cf "(fresh, no pid) a lock with no pid yet was taken over at once (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  rm -rf "$lock"; mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(dead) the lock of a process that is gone was not taken over (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ ! -e "$lock" ] || cf "(dead) the run left its lock behind"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] && [ ! -e "$lock" ] || cf "(plain) a plain disable exited $_md_rc or left a lock behind"
  # a claim a killed run leaked, over a dead holder's lock: the claim is old, so it is cleared and the run completes
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; touch -t 200001010000 "$lock.reap"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(leaked claim) a claim of a killed run, a minute old, stopped the run (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ ! -e "$lock" ] && [ ! -e "$lock.reap" ] || cf "(leaked claim) the run left the lock or the claim behind"
  _md_mod disable example
  # a claim a run killed between making it and removing the lock: young, but it names a pid that is gone, so it is cleared at once and the run
  # completes without waiting the claim out (a young claim of a live run is still waited for, and refused when it outlasts the tries)
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; printf '%s\n' "$dead" > "$lock.reap/pid"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(dead claim) a young claim naming a pid that is gone stopped the run (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ ! -e "$lock" ] && [ ! -e "$lock.reap" ] || cf "(dead claim) the run left the lock or the claim behind"
  _md_mod disable example
  # a lock directory that cannot be made (a read-only git directory) is its own refusal, not a busy one
  if [ "$(id -u)" -ne 0 ]; then
    chmod 555 "$gd"
    _md_mod enable example
    chmod 755 "$gd"
    [ "$_md_rc" -eq 1 ] && printf '%s\n' "$_md_out" | grep -F 'could not make the lock directory' >/dev/null \
      || cf "(read-only) a git directory that cannot be written was not refused as module-no-lock (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
    [ "$(_md_recs module-no-lock)" = 1 ] || cf "(read-only) no single refusal=module-no-lock record"
    printf '%s\n' "$_md_out" | grep -F 'module-busy' >/dev/null && cf "(read-only) the refusal says busy"
  else L="$L — NOT COVERED as root, who writes into a read-only directory: the lock directory that cannot be made"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A RUN TAKING OVER A DEAD HOLDER'S MODULE LOCK NEVER REMOVES ANOTHER RUN'S LIVE CLAIM, SO TWO RUNS CANNOT BOTH HOLD.
#   The interleavings are made exact, not raced: run B is the library's _kit_mod_lock in a subshell with `kill` and `cat`
#   shadowed, and a stand-in run A acts at a chosen call of B's. Rows:
#   (r) a live claim file A makes while B judges the dead lock (at B's first `kill -0` of the dead pid): A's claim survives,
#       B stays out and refuses module-busy, the stale lock is left;
#   (d) an older kit's run A makes its live takeover directory `<lock>.reap` while B judges a dead claim (B's second
#       `kill -0`): the directory survives and B stays out;
#   (m) an older kit's run A tries for `<lock>.reap` as B reads the lock's pid again (B's second read of it): A must not get
#       it, or A and B would both go on to hold the lock;
#   (s) a live claim made before B starts: B leaves it and the stale lock alone, refuses module-busy naming that claim's
#       pid, and leaves no claim of its own;
#   (k) a killed run's claim over a dead lock: removed, B takes the lock, no claim is left;
#   (l) an older kit's takeover directory with a pid that is gone: cleared, B takes the lock;
#   (n) an older kit's takeover directory with no pid: over a minute old it is cleared and B takes the lock; young, B stays
#       out;
#   (w) a plain take with a killed run's claim and a live one beside the free lock: the dead claim is removed, the live one
#       kept;
#   (u) _kit_mod_unlock takes back the claim file and the takeover directory a signal left.
# =============================================================================
case_a_module_lock_takeover_never_removes_another_runs_live_claim() {
  cf_reset
  local L="_kit_mod_lock's takeover of a dead holder's lock removes only claims whose pid is gone and goes on only with no other live claim and the takeover directory its own: a live claim made while it judged the dead lock stops it (r), so does an older kit's live takeover directory (d) and one made as it reads again (m) or before it starts (s); a killed run's claim (k), an older kit's dead directory (l) or one with no pid over a minute old (n) is cleared; a take removes dead claims (w); the unlock takes back what a signal left (u)"
  make_sandbox
  local gd lock live dead _try=0 out
  gd="$(git -C "$SB_WORK" rev-parse --git-dir)"; case "$gd" in /*) ;; *) gd="$SB_WORK/$gd" ;; esac
  lock="$gd/kit-module.lock"
  [ -f "$SB_WORK/scripts/lib/modules.sh" ] || _fixture_die "${FUNCNAME[0]}: no scripts/lib/modules.sh in the sandbox"
  sleep 120 & live=$!
  while :; do   # a pid that is gone: probe it, because a reaped pid can be handed to a new process at once
    ( exit 0 ) & dead=$!; wait "$dead" 2>/dev/null
    kill -0 "$dead" 2>/dev/null || break
    _try=$((_try + 1)); [ "$_try" -lt 20 ] || _fixture_die "${FUNCNAME[0]}: no pid that is gone could be found"
  done
  # _ml_run <inject: r, d, m or empty> — run B; prints `took=<lock or empty>` after B's own output
  _ml_run() {
    : > "$SB_TMP/ml.n"; : > "$SB_TMP/ml.c"; rm -f "$SB_TMP/ml.A"
    ( cd "$SB_WORK" || exit 9
      KIT_MOD_ROOT="$SB_WORK"; KIT_PROGRESS_DIR="$SB_TMP/rec-ml"; export KIT_PROGRESS_DIR
      . scripts/lib/refuse.sh; . scripts/lib/modules.sh
      kill() {
        if [ "$1" = -0 ] && [ "$2" = "$dead" ] && [ -n "$ML_INJECT" ]; then
          echo x >> "$SB_TMP/ml.n"
          case "$ML_INJECT:$(wc -l < "$SB_TMP/ml.n" | tr -d ' ')" in
            r:1) : > "$lock.reap.$live"; : > "$SB_TMP/ml.A" ;;
            d:2) mkdir "$lock.reap" && printf '%s\n' "$live" > "$lock.reap/pid" && : > "$SB_TMP/ml.A" ;;
          esac
        fi
        command kill "$@"
      }
      cat() {
        if [ "$1" = "$lock/pid" ] && [ "$ML_INJECT" = m ]; then
          echo x >> "$SB_TMP/ml.c"
          if [ "$(wc -l < "$SB_TMP/ml.c" | tr -d ' ')" -eq 2 ] && command mkdir "$lock.reap" 2>/dev/null; then
            printf '%s\n' "$live" > "$lock.reap/pid"; : > "$SB_TMP/ml.A"
          fi
        fi
        command cat "$@"
      }
      ML_INJECT="$1"
      _kit_mod_lock
      echo "took=$KIT_MOD_LOCK"
    ) 2>&1
  }
  _ml_reset() { rm -rf "$lock" "$lock.reap"; rm -f "$lock".reap.*; rm -rf "$SB_TMP/rec-ml"; }
  _ml_flat() { printf '%s' "$out" | tr '\n' '|' | cut -c1-240; }
  _ml_old() { perl -e 'utime(time - 300, time - 300, $ARGV[0]) or exit 1' "$1" || _fixture_die "${FUNCNAME[0]}: could not age $1"; }

  # (r) a live claim file made while B judges the dead lock
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"
  out="$(_ml_run r)"
  [ -f "$SB_TMP/ml.A" ] || _control_did_not_run "(r) reach B's check of the dead lock: $(_ml_flat)"
  [ -f "$lock.reap.$live" ] || cf "(r) B removed the live claim file run A made while B judged the dead lock: $(_ml_flat)"
  case "$out" in *"took=$lock"*) cf "(r) B took the lock while run A's live claim stood: $(_ml_flat)" ;; esac
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$dead" ] || cf "(r) B removed the stale lock while run A's live claim stood"

  # (d) an older kit's live takeover directory made while B judges a dead claim
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; : > "$lock.reap.$dead"
  out="$(_ml_run d)"
  [ -f "$SB_TMP/ml.A" ] || _control_did_not_run "(d) reach B's check of the dead claim (B made $(wc -l < "$SB_TMP/ml.n" | tr -d ' ') kill -0 call(s) of the dead pid): $(_ml_flat)"
  [ "$(cat "$lock.reap/pid" 2>/dev/null)" = "$live" ] || cf "(d) B removed the live takeover directory an older kit's run made while B judged the dead claim: $(_ml_flat)"
  case "$out" in *"took=$lock"*) cf "(d) B took the lock while an older kit's run held the takeover directory: $(_ml_flat)" ;; esac
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$dead" ] || cf "(d) B removed the stale lock while an older kit's run held the takeover directory"

  # (m) an older kit's run tries for the takeover directory as B reads the lock's pid again
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"
  out="$(_ml_run m)"
  [ "$(wc -l < "$SB_TMP/ml.c" | tr -d ' ')" -ge 2 ] || _control_did_not_run "(m) reach B's second read of the lock's pid: $(_ml_flat)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(m) B did not take the dead lock: $(_ml_flat)" ;; esac
  [ ! -f "$SB_TMP/ml.A" ] || cf "(m) an older kit's run made the takeover directory while B was taking the lock over, so both would go on to hold it: $(_ml_flat)"

  # (s) a live claim made before B starts
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; : > "$lock.reap.$live"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) cf "(s) B took the lock while run A's live claim stood beside the stale lock: $(_ml_flat)" ;; esac
  printf '%s\n' "$out" | grep -F 'Error:' >/dev/null && grep -q 'refusal=module-busy' "$SB_TMP/rec-ml"/*.tsv 2>/dev/null \
    || cf "(s) B did not refuse module-busy: $(_ml_flat)"
  printf '%s\n' "$out" | grep -F 'Error:' | grep -F "pid $live" >/dev/null || cf "(s) the refusal does not name the live claim's pid ($live): $(_ml_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$dead" ] || cf "(s) B removed the stale lock while another run's live claim stood"
  [ -f "$lock.reap.$live" ] || cf "(s) B removed run A's live claim"
  [ -z "$(ls -d "$lock".reap.* 2>/dev/null | grep -v "\.reap\.$live\$")" ] || cf "(s) B left a claim of its own: $(ls -d "$lock".reap.* 2>/dev/null | tr '\n' ' ')"

  # (k) a killed run's claim file over a dead lock
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; : > "$lock.reap.$dead"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) : ;; *) cf "(k) a killed run's claim stopped the takeover: $(_ml_flat)" ;; esac
  [ -z "$(ls -d "$lock".reap.* 2>/dev/null)" ] || cf "(k) a claim is left: $(ls -d "$lock".reap.* 2>/dev/null | tr '\n' ' ')"

  # (l) an older kit's takeover directory with a pid that is gone
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; printf '%s\n' "$dead" > "$lock.reap/pid"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) : ;; *) cf "(l) an older kit's dead takeover directory stopped the takeover: $(_ml_flat)" ;; esac
  [ ! -e "$lock.reap" ] || cf "(l) the older kit's dead takeover directory is left"

  # (n) an older kit's takeover directory with no pid: old, then young
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; _ml_old "$lock.reap"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) : ;; *) cf "(n) an older kit's takeover directory with no pid, five minutes old, stopped the takeover: $(_ml_flat)" ;; esac
  [ ! -e "$lock.reap" ] || cf "(n) the older kit's old takeover directory with no pid is left"
  _ml_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) cf "(n) B took the lock while a young takeover directory with no pid stood: $(_ml_flat)" ;; esac
  [ -d "$lock.reap" ] || cf "(n) B removed a young takeover directory with no pid"

  # (w) a plain take sweeps the dead claims and keeps a live one
  _ml_reset
  : > "$lock.reap.$dead"; : > "$lock.reap.$live"
  out="$(_ml_run "")"
  case "$out" in *"took=$lock"*) : ;; *) cf "(w) B did not take the free lock: $(_ml_flat)" ;; esac
  [ ! -e "$lock.reap.$dead" ] || cf "(w) a take left a killed run's claim beside the lock it took"
  [ -f "$lock.reap.$live" ] || cf "(w) a take removed a live claim"

  # (u) the unlock takes back what a signal left
  _ml_reset
  out="$( cd "$SB_WORK" || exit 9
    KIT_MOD_ROOT="$SB_WORK"; . scripts/lib/refuse.sh; . scripts/lib/modules.sh
    mkdir "$lock.reap"; printf '%s\n' "$$" > "$lock.reap/pid"; : > "$lock.reap.$$"
    KIT_MOD_CLAIM="$lock.reap.$$"; KIT_MOD_REAP="$lock.reap"
    _kit_mod_unlock
    ls -d "$lock".reap* 2>/dev/null )"
  [ -z "$out" ] || cf "(u) _kit_mod_unlock left what a signal left mid-takeover: $(_ml_flat)"

  _ml_reset
  kill "$live" 2>/dev/null; wait "$live" 2>/dev/null
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE LOCK, CLAIM OR TAKEOVER DIRECTORY WHOSE PID IS ANOTHER USER'S LIVE RUN IS NOT TAKEN FOR A KILLED RUN'S.
#   `kill -0` fails with EPERM for a live process of another user, and _kit_mod_lock read every failure as a pid that is
#   gone, so it took over a live run's lock (and two runs wrote the record together) or removed its claim. Run B is the
#   library's _kit_mod_lock in a subshell with `kill` shadowed to answer `kill -0 <other>` as EPERM does (status 1), where
#   <other> is this case's own sleep, so `ps -p` still finds it. Rows, one per place the lock reads a pid:
#   (h) a lock whose holder is <other>: B refuses module-busy naming that pid, the lock is left, and the Next: line says to remove it
#       only if that pid is not a module.sh or kit-upgrade.sh run (a reused pid reads as live when no start time is recorded);
#   (y) a young lock with no pid: module-busy, and the Next: line keeps "If no such process is running";
#   (c) a claim of <other> beside a dead lock: the claim and the lock are left, and B refuses module-busy;
#   (w) a claim of <other> beside the free lock: B takes the lock and keeps the claim;
#   (t) a takeover directory of <other> beside a dead lock: the directory and the lock are left, and B stays out;
#   (g) `ps` failing too: a dead holder's lock is still taken over, so the second probe adds no module-busy of its own,
#       and so is <other>'s, the limit lib/modules.sh and the contract state (without `ps`, `kill -0` alone decides).
# =============================================================================
case_a_module_lock_held_by_another_users_live_run_is_not_taken_over() {
  cf_reset
  local L="_kit_mod_lock reads a pid that kill -0 refuses with EPERM but ps -p finds as alive: another user's live lock (h), its claim beside a dead lock (c) or beside the free one (w), and its takeover directory (t) are left and B stays out or keeps them, the refusal's Next names the pid to check before the lock is removed (h, y), while a dead holder is still taken over and, with no ps, kill -0 alone decides (g)"
  if ! command -v ps >/dev/null 2>&1; then skp "$L" "no ps on this machine, so the second probe cannot answer and the rows could not fail"; return; fi
  make_sandbox
  local gd lock other dead _try=0 out
  gd="$(git -C "$SB_WORK" rev-parse --git-dir)"; case "$gd" in /*) ;; *) gd="$SB_WORK/$gd" ;; esac
  lock="$gd/kit-module.lock"
  [ -f "$SB_WORK/scripts/lib/modules.sh" ] || _fixture_die "${FUNCNAME[0]}: no scripts/lib/modules.sh in the sandbox"
  sleep 120 & other=$!
  while :; do   # a pid that is gone: probe it, because a reaped pid can be handed to a new process at once
    ( exit 0 ) & dead=$!; wait "$dead" 2>/dev/null
    kill -0 "$dead" 2>/dev/null || ps -p "$dead" >/dev/null 2>&1 || break
    _try=$((_try + 1)); [ "$_try" -lt 20 ] || _fixture_die "${FUNCNAME[0]}: no pid that is gone could be found"
  done
  ps -p "$other" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: ps -p does not find this case's own sleep ($other)"
  # _me_run <ps: on or off> — run B with `kill -0 <other>` failing as EPERM does; prints `took=<lock or empty>` after B's output
  _me_run() {
    rm -rf "$SB_TMP/rec-me"
    ( cd "$SB_WORK" || exit 9
      KIT_MOD_ROOT="$SB_WORK"; KIT_PROGRESS_DIR="$SB_TMP/rec-me"; export KIT_PROGRESS_DIR
      . scripts/lib/refuse.sh; . scripts/lib/modules.sh
      kill() {
        if [ "$1" = -0 ] && [ "$2" = "$other" ]; then echo "kill: ($2) - Operation not permitted" >&2; return 1; fi
        command kill "$@"
      }
      if [ "$1" != on ]; then ps() { return 1; }; fi
      _kit_mod_lock
      echo "took=$KIT_MOD_LOCK"
    ) 2>&1
  }
  _me_reset() { rm -rf "$lock" "$lock.reap"; rm -f "$lock".reap.*; rm -rf "$SB_TMP/rec-me"; }
  _me_flat() { printf '%s' "$out" | tr '\n' '|' | cut -c1-240; }
  _me_busy() { grep -q 'refusal=module-busy' "$SB_TMP/rec-me"/*.tsv 2>/dev/null; }

  # (h) a lock whose holder is another user's live run
  _me_reset
  mkdir "$lock"; printf '%s\n' "$other" > "$lock/pid"
  out="$(_me_run on)"
  case "$out" in *"took=$lock"*) cf "(h) B took over the lock of a live run whose pid kill -0 refuses with EPERM: $(_me_flat)" ;; esac
  _me_busy || cf "(h) B did not refuse module-busy: $(_me_flat)"
  printf '%s\n' "$out" | grep -F 'Error:' | grep -F "pid $other" >/dev/null || cf "(h) the refusal does not name the holder's pid ($other): $(_me_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$other" ] || cf "(h) B removed the live holder's lock"
  printf '%s\n' "$out" | grep -F 'Next:' | grep -F "If pid $other is not a module.sh or kit-upgrade.sh run, remove $lock" >/dev/null \
    || cf "(h) the Next: line does not say to check what pid $other runs before removing the lock (a reused pid reads as live when no start time is recorded): $(_me_flat)"

  # (y) a young lock with no pid yet: the Next: line has no pid to name, and says so as before
  _me_reset
  mkdir "$lock"
  out="$(_me_run on)"
  _me_busy || cf "(y) B did not refuse module-busy over a young lock with no pid: $(_me_flat)"
  printf '%s\n' "$out" | grep -F 'Next:' | grep -F "If no such process is running, remove $lock" >/dev/null \
    || cf "(y) the Next: line over a lock with no pid does not keep its wording: $(_me_flat)"

  # (c) a claim of another user's live run beside a dead lock
  _me_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; : > "$lock.reap.$other"
  out="$(_me_run on)"
  case "$out" in *"took=$lock"*) cf "(c) B took the lock while a live run's claim stood beside it: $(_me_flat)" ;; esac
  [ -f "$lock.reap.$other" ] || cf "(c) B removed the claim of a live run whose pid kill -0 refuses with EPERM: $(_me_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$dead" ] || cf "(c) B removed the stale lock while a live run's claim stood"
  _me_busy || cf "(c) B did not refuse module-busy: $(_me_flat)"

  # (w) a plain take keeps another user's live claim
  _me_reset
  : > "$lock.reap.$other"
  out="$(_me_run on)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(w) B did not take the free lock: $(_me_flat)" ;; esac
  [ -f "$lock.reap.$other" ] || cf "(w) a take removed the claim of a live run whose pid kill -0 refuses with EPERM"

  # (t) another user's live takeover directory beside a dead lock
  _me_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; printf '%s\n' "$other" > "$lock.reap/pid"
  out="$(_me_run on)"
  case "$out" in *"took=$lock"*) cf "(t) B took the lock while a live run held the takeover directory: $(_me_flat)" ;; esac
  [ "$(cat "$lock.reap/pid" 2>/dev/null)" = "$other" ] || cf "(t) B removed the takeover directory of a live run whose pid kill -0 refuses with EPERM: $(_me_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$dead" ] || cf "(t) B removed the stale lock while a live run held the takeover directory"

  # (g) no ps: a dead holder is still taken over, and kill -0 alone decides (the stated limit)
  _me_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"
  out="$(_me_run off)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(g) with ps failing, a dead holder's lock was not taken over: $(_me_flat)" ;; esac
  _me_reset
  mkdir "$lock"; printf '%s\n' "$other" > "$lock/pid"
  out="$(_me_run off)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(g) with ps failing, kill -0 did not decide alone as the contract states (the EPERM holder's lock was not taken over): $(_me_flat)" ;; esac

  _me_reset
  kill "$other" 2>/dev/null; wait "$other" 2>/dev/null
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE SAME WITH A REAL EPERM: A MODULE LOCK WHOSE HOLDER IS PID 1 IS NOT TAKEN OVER BY A RUN THAT MAY NOT SIGNAL IT.
#   No shadowed command: `kill -0 1` fails with EPERM for every user but root, and `ps -p 1` finds it. Where `kill -0 1`
#   succeeds (a run as root, or a pid namespace whose pid 1 is this user's) there is no EPERM to read, and the case says SKIP.
# =============================================================================
case_a_module_lock_whose_holder_is_pid_1_is_not_taken_over_by_a_run_that_may_not_signal_it() {
  cf_reset
  local L="a module lock whose pid is 1, which kill -0 refuses with EPERM to a user who is not root and ps -p finds, is not taken over: _kit_mod_lock refuses module-busy naming pid 1 and leaves the lock"
  if kill -0 1 2>/dev/null; then skp "$L" "kill -0 1 succeeds for this user (uid $(id -u)), so there is no EPERM here to read"; return; fi
  if ! ps -p 1 >/dev/null 2>&1; then skp "$L" "ps -p 1 finds nothing on this machine, so the second probe cannot answer"; return; fi
  make_sandbox
  local gd lock out
  gd="$(git -C "$SB_WORK" rev-parse --git-dir)"; case "$gd" in /*) ;; *) gd="$SB_WORK/$gd" ;; esac
  lock="$gd/kit-module.lock"
  [ -f "$SB_WORK/scripts/lib/modules.sh" ] || _fixture_die "${FUNCNAME[0]}: no scripts/lib/modules.sh in the sandbox"
  mkdir "$lock"; printf '%s\n' 1 > "$lock/pid"
  out="$( ( cd "$SB_WORK" || exit 9
    KIT_MOD_ROOT="$SB_WORK"; KIT_PROGRESS_DIR="$SB_TMP/rec-p1"; export KIT_PROGRESS_DIR
    . scripts/lib/refuse.sh; . scripts/lib/modules.sh
    _kit_mod_lock
    echo "took=$KIT_MOD_LOCK" ) 2>&1 )"
  case "$out" in *"took=$lock"*) cf "a run took over the lock held by pid 1, which it may not signal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  grep -q 'refusal=module-busy' "$SB_TMP/rec-p1"/*.tsv 2>/dev/null || cf "no module-busy refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'Error:' | grep -F "pid 1," >/dev/null || cf "the refusal does not name pid 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = 1 ] || cf "the lock held by pid 1 was removed"
  rm -rf "$lock"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A MODULE LOCK, CLAIM OR TAKEOVER DIRECTORY WHOSE PID IS A ZOMBIE, OR A PID YOUNGER THAN ITS RECORDED START TIME, IS A KILLED RUN'S.
#   A holder that has exited and that its parent has not reaped still answers kill -0 and ps -p, and a pid handed to a new
#   process answers both too; read as alive, either kept the lock refused module-busy until someone removed it by hand.
#   lib/kanban-worktree.sh's lock reads a Z state as dead and a pid that began after its lock as reused; the module lock now
#   does the same, against the start time it records beside each pid. Run B is the library's _kit_mod_lock in a subshell,
#   nothing shadowed. Rows:
#   (z) a lock whose holder is a zombie: B takes it over;
#   (r) a lock whose holder is a live process that began an hour after the lock's recorded start: B takes it over;
#   (l) a lock whose holder is live and began before its recorded start: module-busy, naming the pid, the lock left;
#   (o) a lock with no start time (an older kit's) whose holder is live: module-busy, the lock left;
#   (c) a zombie's claim, and (y) a claim whose live pid began after the time it records, beside a dead lock: cleared, B takes it;
#   (t) a takeover directory whose pid is a zombie, beside a dead lock: cleared, B takes the lock;
#   (e) a lock B takes records its start time beside its pid.
# =============================================================================
case_a_module_lock_whose_pid_is_a_zombie_or_was_reused_is_taken_over() {
  cf_reset
  local L="_kit_mod_lock reads a pid ps names with a Z (z, c, t) or one that began after the start time recorded beside it (r, y) as a killed run's and takes over, while a live holder that began before its recorded start (l), within its slack of it (s), or with none recorded or none readable (o, n), is still refused module-busy; a lock it takes records its start time (e)"
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps on this machine, so neither a Z state nor a start time can be read"; return; }
  [ -n "$(ps_stat "$$")" ] || { skp "$L" "ps -o stat= names no state on this machine, so a zombie cannot be told"; return; }
  [ -n "$(ps -o etime= -p "$$" 2>/dev/null | tr -d ' \t')" ] || { skp "$L" "ps -o etime= gives nothing on this machine, so a start time cannot be read"; return; }
  make_sandbox
  local gd lock live dead _try=0 out now
  gd="$(git -C "$SB_WORK" rev-parse --git-dir)"; case "$gd" in /*) ;; *) gd="$SB_WORK/$gd" ;; esac
  lock="$gd/kit-module.lock"
  [ -f "$SB_WORK/scripts/lib/modules.sh" ] || _fixture_die "${FUNCNAME[0]}: no scripts/lib/modules.sh in the sandbox"
  sleep 120 & live=$!
  while :; do   # a pid that is gone: probe it, because a reaped pid can be handed to a new process at once
    ( exit 0 ) & dead=$!; wait "$dead" 2>/dev/null
    kill -0 "$dead" 2>/dev/null || ps -p "$dead" >/dev/null 2>&1 || break
    _try=$((_try + 1)); [ "$_try" -lt 20 ] || _fixture_die "${FUNCNAME[0]}: no pid that is gone could be found"
  done
  if ! zombie_start; then
    out="$(ps_stat "${ZOMBIE_PID:-x}")"; zombie_stop; kill "$live" 2>/dev/null; wait "$live" 2>/dev/null; teardown
    _fixture_die "${FUNCNAME[0]}: no zombie within five seconds (pid '$ZOMBIE_PID', ps says '$out')."
  fi
  _mz_run() {
    rm -rf "$SB_TMP/rec-mz"
    ( cd "$SB_WORK" || exit 9
      KIT_MOD_ROOT="$SB_WORK"; KIT_PROGRESS_DIR="$SB_TMP/rec-mz"; export KIT_PROGRESS_DIR
      . scripts/lib/refuse.sh; . scripts/lib/modules.sh
      _kit_mod_lock
      echo "took=$KIT_MOD_LOCK"
      [ -z "$KIT_MOD_LOCK" ] || echo "epoch=$(cat "$KIT_MOD_LOCK/epoch" 2>/dev/null)"
    ) 2>&1
  }
  _mz_reset() { rm -rf "$lock" "$lock.reap"; rm -f "$lock".reap.*; rm -rf "$SB_TMP/rec-mz"; }
  _mz_flat() { printf '%s' "$out" | tr '\n' '|' | cut -c1-240; }
  _mz_busy() { grep -q 'refusal=module-busy' "$SB_TMP/rec-mz"/*.tsv 2>/dev/null; }
  now="$(date +%s)"

  # (z) a zombie holds the lock
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$ZOMBIE_PID" > "$lock/pid"; printf '%s\n' "$now" > "$lock/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(z) a lock whose holder is a zombie (ps says '$(ps_stat "$ZOMBIE_PID")') was not taken over: $(_mz_flat)" ;; esac

  # (r) a live holder that began an hour after the lock's recorded start: its pid was reused
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"; printf '%s\n' "$((now - 3600))" > "$lock/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(r) a lock whose pid began an hour after its recorded start was not taken over: $(_mz_flat)" ;; esac

  # (l) a live holder that began before its recorded start: busy
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"; date +%s > "$lock/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) cf "(l) B took over a live holder's lock recorded after the holder began: $(_mz_flat)" ;; esac
  _mz_busy || cf "(l) B did not refuse module-busy: $(_mz_flat)"
  printf '%s\n' "$out" | grep -F 'Error:' | grep -F "pid $live" >/dev/null || cf "(l) the refusal does not name the holder's pid ($live): $(_mz_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$live" ] || cf "(l) B removed the live holder's lock"

  # (o) an older kit's lock (no start time) whose holder is live: busy
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) cf "(o) B took over a live holder's lock that records no start time: $(_mz_flat)" ;; esac
  _mz_busy || cf "(o) B did not refuse module-busy: $(_mz_flat)"

  # (n) a start time that is not a plain decimal (08 is not octal) reads as none recorded: busy, and the run lives to say so
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"; printf '08\n' > "$lock/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) cf "(n) B took over a live holder's lock whose start time reads 08: $(_mz_flat)" ;; esac
  _mz_busy || cf "(n) B did not refuse module-busy over a start time of 08 (did the run die?): $(_mz_flat)"
  [ "$(cat "$lock/pid" 2>/dev/null)" = "$live" ] || cf "(n) B removed the live holder's lock"

  # (s) a live holder that began 3 s after its recorded start is inside the slack: busy
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$live" > "$lock/pid"
  out="$(ps -o etime= -p "$live" 2>/dev/null | tr -d ' \t' | awk -F'[-:]' '{ n=NF; if (n==2) s=$1*60+$2; else if (n==3) s=$1*3600+$2*60+$3; else if (n==4) s=$1*86400+$2*3600+$3*60+$4; else s=-1; print s }')"
  case "$out" in ''|-*|*[!0-9]*) _fixture_die "${FUNCNAME[0]}: (s) cannot read the holder's etime ('$out')" ;; esac
  printf '%s\n' "$(( $(date +%s) - out - 3 ))" > "$lock/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) cf "(s) B took over a live holder that began 3 s after its recorded start, inside the slack: $(_mz_flat)" ;; esac
  _mz_busy || cf "(s) B did not refuse module-busy: $(_mz_flat)"

  # (c) a zombie's claim beside a dead lock
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; printf '%s\n' "$now" > "$lock.reap.$ZOMBIE_PID"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(c) a zombie's claim stopped the takeover: $(_mz_flat)" ;; esac
  [ ! -e "$lock.reap.$ZOMBIE_PID" ] || cf "(c) the zombie's claim was left"

  # (y) a claim whose live pid began after the time it records, beside a dead lock
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; printf '%s\n' "$((now - 3600))" > "$lock.reap.$live"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(y) a claim whose pid was reused stopped the takeover: $(_mz_flat)" ;; esac
  [ ! -e "$lock.reap.$live" ] || cf "(y) the reused pid's claim was left"

  # (t) a takeover directory whose pid is a zombie, beside a dead lock
  _mz_reset
  mkdir "$lock"; printf '%s\n' "$dead" > "$lock/pid"; mkdir "$lock.reap"; printf '%s\n' "$ZOMBIE_PID" > "$lock.reap/pid"; printf '%s\n' "$now" > "$lock.reap/epoch"
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(t) a zombie's takeover directory stopped the takeover: $(_mz_flat)" ;; esac

  # (e) a lock B takes records its start time beside its pid
  _mz_reset
  out="$(_mz_run)"
  case "$out" in *"took=$lock"*) : ;; *) cf "(e) B did not take the free lock: $(_mz_flat)" ;; esac
  case "$out" in *"epoch="[0-9]*) : ;; *) cf "(e) the lock B took records no start time beside its pid: $(_mz_flat)" ;; esac

  case "$(ps_stat "$ZOMBIE_PID")" in Z*) ;; *) cf "(instrument) the holder was no longer a zombie when the rows ended (ps says '$(ps_stat "$ZOMBIE_PID")'), so rows z, c and t prove nothing" ;; esac
  _mz_reset
  zombie_stop
  kill "$live" 2>/dev/null; wait "$live" 2>/dev/null
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN ENABLE OVER FILES AN EARLIER DISABLE KEPT DOES NOT LOSE THE RECORD OF THEM WHEN IT IS KILLED OR FAILS A WRITE.
#   A disable keeps a role layer while commits carry its role, and records it under `kept <name>`. An enable begun over it
#   wrote its own `pending` section in the place of that one, so a kill and then a disable left the role layer in force
#   with nothing recording whose it was, and the next enable was refused over the orphan. Operand: the example module,
#   a commit that carries its role, a disable (the layer is kept), then an enable killed at the move of one file
#   (a disable then must keep the layer recorded; a rerun of the enable must finish), and an enable that fails a write
#   (the kept record is put back).
# =============================================================================
case_an_enable_over_kept_files_keeps_their_record_when_killed_or_failed() {
  cf_reset
  local L="a re-enable of a module whose role layer a disable kept, killed part-way or failing a write, leaves the kept record in place: a disable after the kill still records the layer as kept, the rerun of the enable finishes, and a failed write puts the kept record back"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the stand-in cannot find the process tree to kill"; return; }
  _md_sandbox
  local role victim="scripts/check-board.d/50-example.sh" rec="$SB_WORK/process/MODULES"
  role="$(sed -n 's/^role:[[:space:]]*\([A-Za-z0-9_-]*\).*/\1/p' "$SB_WORK/modules/example/module.manifest" | sed -n '1p')"
  [ -n "$role" ] || _fixture_die "${FUNCNAME[0]}: the example module declares no role, so a disable has no layer to keep"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable: $_md_out"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[$role] $SB_PREFIX-731: uses the role" >/dev/null 2>&1
  _md_mod disable example
  grep -E '^kept example ' "$rec" >/dev/null || { cf "(premise) the disable did not keep the role layer (no 'kept example' record): $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"; finish "$L"; teardown; return; }

  # (a) the kill.
  _md_make_kill_shim
  _md_kill_enable "$victim"
  [ "$_md_rc" -ge 128 ] || cf "(a) the stand-in did not kill the re-enable (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  grep -E '^pending example ' "$rec" >/dev/null || cf "(a) the killed re-enable left no pending record"
  grep -E '^kept example ' "$rec" >/dev/null || cf "(a) the killed re-enable's pending record took out the kept record"
  # (b) a disable after the kill.
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(b) disable after the kill exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ -f "$SB_WORK/process/roles.d/example" ] || cf "(b) the premise failed: the kept role layer is gone from the tree"
  grep -E '^kept example ' "$rec" >/dev/null || cf "(b) the role layer is in force and no record names it: $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -F 'roles.d/example' >/dev/null || cf "(b) status does not name the kept role layer: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || cf "(b) an enable after that disable was refused (exit $_md_rc): $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  _md_mod disable example

  # (c) a re-enable that fails a write is taken back with the kept record in place.
  if [ "$(id -u)" -ne 0 ]; then
    chmod 555 "$SB_WORK/scripts/check-board.d"
    _md_mod enable example
    chmod 755 "$SB_WORK/scripts/check-board.d"
    [ "$_md_rc" -eq 1 ] || cf "(c) the premise failed: an enable into a directory that cannot be written exited $_md_rc"
    grep -E '^kept example ' "$rec" >/dev/null || cf "(c) the failed re-enable took out the kept record: $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"
    grep -E '^pending example ' "$rec" >/dev/null && cf "(c) the failed re-enable left a pending record"
  else L="$L — NOT COVERED as root, who writes into a read-only directory: row (c)"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A COMMIT SUBJECT COUNTS AS USING A ROLE ONLY WHEN THE TAG OPENS IT.
#   A disable keeps a module's role layer while history uses its role; the commit hook and the board read a role as the
#   tag that opens a subject. A subject that merely names `[<Role>] ` further in does not use it.
# =============================================================================
case_history_uses_a_role_only_when_the_tag_opens_a_subject() {
  cf_reset
  local L="module.sh disable keeps a role layer for a commit subject that opens with the role's tag and removes it when the tag only appears inside a subject, whatever the remote is named"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  local role
  _md_sandbox
  role="$(sed -n 's/^role:[[:space:]]*\([A-Za-z0-9_-]*\).*/\1/p' "$SB_WORK/modules/example/module.manifest" | sed -n '1p')"
  [ -n "$role" ] || _fixture_die "${FUNCNAME[0]}: the example module declares no role"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable: $_md_out"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m "[PM] $SB_PREFIX-740: the module is enabled" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "[PM] $SB_PREFIX-741: a note that names [$role] [$role] in passing" >/dev/null 2>&1
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(mid) disable exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ -f "$SB_WORK/process/roles.d/example" ] && cf "(mid) a subject that names the tag inside it kept the role layer"
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the example module did not enable again: $_md_out"
  sbcommit -q --allow-empty -m "[$role] $SB_PREFIX-742: a commit that uses the role" >/dev/null 2>&1
  _md_mod disable example
  [ -f "$SB_WORK/process/roles.d/example" ] || cf "(open) a subject that opens with the tag did not keep the role layer"
  # (remote) only the trunk of a remote not named origin holds the commit that uses the role.
  git -C "$SB_WORK" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 && git -C "$SB_WORK" remote rename origin upstream >/dev/null 2>&1 \
    && git -C "$SB_WORK" fetch -q upstream && git -C "$SB_WORK" remote set-head upstream "$SB_TRUNK" >/dev/null 2>&1 && git -C "$SB_WORK" reset -q --hard HEAD~1 \
    || _fixture_die "${FUNCNAME[0]}: the remote named upstream was not made"
  _md_mod enable example
  git -C "$SB_WORK" log --format=%s | grep -F "[$role] $SB_PREFIX-742" >/dev/null && _fixture_die "${FUNCNAME[0]}: the branch still holds the commit that uses the role"
  _md_out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR KWT_REMOTE=upstream KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/module.sh disable example 2>&1 </dev/null )" \
    || cf "(remote) disable exited nonzero: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-200)"
  [ -f "$SB_WORK/process/roles.d/example" ] || cf "(remote) a role only upstream's trunk uses did not keep the role layer"
  finish "$L"
  teardown
}
