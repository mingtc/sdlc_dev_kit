# KIT-CLASS: MIXED — self-test harness, a write that fails part-way. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/partial-writes.sh — sourced by scripts/test/run.sh, never run on its own.
# One class: a sequence of writes where a later one fails (a hook refusal, an unwritable path, an
# ignored path). The script must say so, leave the state it found or name the exit from the state it
# left, and never print the success line of a write that did not happen.
# Faults are made with chmod and a directory in a file's place; a run as root cannot fail that way,
# so the cases that need it say so and skip.
# =============================================================================

_pw_is_root() { [ "$(id -u)" = 0 ]; }

# _pw_kwt_clean — status 0 when the kanban worktree holds no staged or modified path.
_pw_kwt_clean() { [ -z "$(git -C "$SB_WORK/.kanban-wt" status --porcelain --untracked-files=no 2>/dev/null)" ]; }

# =============================================================================
# CASE — register-commit.sh: A PATH THAT FAILS AFTER THE FIRST IS STAGED LEAVES THE KANBAN WORKTREE
# AS IT FOUND IT, AND THE REFUSAL NAMES A NEXT.
# Five faults, each behind a first path that stages cleanly: a gitignored path, a directory, an
# unreadable file, a path outside the project, and a message the commit hook refuses. After each, the
# kanban worktree is clean, a Next is printed, and the next call lands. The outside path writes nothing.
# =============================================================================
case_register_commit_leaves_the_kanban_worktree_as_found_when_a_later_write_fails() {
  cf_reset
  local L="register-commit.sh refuses a later path that is ignored, a directory, unreadable or outside the project, and a message the hook refuses, each with a Next, the kanban worktree clean and nothing written outside"
  if _pw_is_root; then skp "$L" "running as root: chmod cannot make a file unreadable"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/docs"
  printf 'one\n' > "$SB_WORK/docs/a.md"
  printf 'ignored.txt\n' > "$SB_WORK/.gitignore"
  publish_sandbox
  local out rc n=0 fault
  printf 'two\n' >> "$SB_WORK/docs/a.md"
  printf 'x\n' > "$SB_WORK/ignored.txt"
  printf 'x\n' > "$SB_WORK/docs/b.md"; chmod 000 "$SB_WORK/docs/b.md"
  printf 'MINE\nextra\n' > "$SB_TMP/outsider.txt"   # holds every line of the user's file below, so the stale guard lets it through
  printf 'MINE\n' > "$SB_WORK/outsider.txt"   # the user's own file where the worktree's ../outsider.txt lands
  for fault in ignored dir unreadable outside trailer; do
    n=$((n + 1))
    local args=(docs/a.md) msg="m$n"
    case "$fault" in
      ignored)    args+=(ignored.txt) ;;
      dir)        args+=(docs) ;;
      unreadable) args+=(docs/b.md) ;;
      outside)    args+=(../outsider.txt) ;;
      trailer)    msg=$'trailer\n\nCo-Authored-By: Claude <noreply@example.invalid>' ;;
    esac
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "$msg" "${args[@]}" 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] || cf "($fault) exited 0 on a write that cannot land: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "($fault) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    if [ -d "$SB_WORK/.kanban-wt" ]; then
      _pw_kwt_clean || cf "($fault) the kanban worktree holds staged changes: $(git -C "$SB_WORK/.kanban-wt" status --short | tr '\n' '|')"
    fi
  done
  [ "$(cat "$SB_WORK/outsider.txt" 2>/dev/null)" = MINE ] || cf "(outside) the user's own $SB_WORK/outsider.txt was overwritten or deleted"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "control" docs/a.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the call after the refusals did not land (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  chmod 644 "$SB_WORK/docs/b.md" 2>/dev/null
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh RECORDS `landed` ONLY AFTER THE PUBLISH.
# A pre-receive hook on the remote refuses the push: the commit stays local, and no record says it landed.
# =============================================================================
case_register_commit_records_landed_only_after_the_push() {
  cf_reset
  local L="register-commit.sh writes its landed record after the publish, so a refused push leaves no record that anything landed"
  make_sandbox
  printf 'one\n' > "$SB_WORK/note.md"
  publish_sandbox
  printf '#!/bin/sh\nexit 1\n' > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  printf 'two\n' >> "$SB_WORK/note.md"
  local out rc
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/records" ./scripts/register-commit.sh --role PM --message "refused push" note.md 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) the push was not refused, so the premise is gone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  if cat "$SB_TMP"/records/*.tsv 2>/dev/null | grep -F 'landed 1 metadata' >/dev/null; then
    cf "a landed record exists for a commit the remote refused"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — move-issue.sh AND subtask.sh: A COMMIT THE HOOK REFUSES UNDOES THE MOVE, SAYS SO, AND PRINTS
# NO `Moved:` LINE. The next move is not refused for a dirty worktree.
# =============================================================================
case_a_refused_board_commit_undoes_the_move_and_says_so() {
  cf_reset
  local L="move-issue.sh and subtask.sh, when the commit hook refuses the note, print no Moved: line, put the kanban worktree back, print a Next, and the next move lands"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-871" q="$SB_PREFIX-872" out rc bad=$'bad\n\nCo-Authored-By: Claude <noreply@example.invalid>'
  seed_issue todo "$id" hookmv chore "A card the hook refuses to move"
  seed_issue in_progress "$q" parent chore "Parent in progress"
  mkdir -p "$SB_WORK/progress/subtasks/$q/todo"
  seed_issue "subtasks/$q/todo" "$q-s1" slice chore "A slice"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "$bad" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(move-issue) exited 0 on a refused commit"
  printf '%s\n' "$out" | grep -E '^Moved:' >/dev/null && cf "(move-issue) printed Moved: for a move that did not happen"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(move-issue) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _pw_kwt_clean || cf "(move-issue) the kanban worktree holds the staged move: $(git -C "$SB_WORK/.kanban-wt" status --short | tr '\n' '|')"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "clean" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(move-issue control) the next move was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/subtask.sh move "$q-s1" in_progress --note "$bad" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(subtask) exited 0 on a refused commit"
  printf '%s\n' "$out" | grep -E '^Moved:' >/dev/null && cf "(subtask) printed Moved: for a move that did not happen"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(subtask) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _pw_kwt_clean || cf "(subtask) the kanban worktree holds the staged move: $(git -C "$SB_WORK/.kanban-wt" status --short | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — archive.sh: A COMMIT THE HOOK REFUSES LEAVES NO SWEEP STAGED. A pre-commit hook refuses the
# sweep's commit: the kanban worktree is clean, a Next is printed, no "Commit:" or "Published:" line is,
# and the sweep lands once the hook allows it.
# =============================================================================
case_a_refused_archive_commit_leaves_the_kanban_worktree_clean_and_says_so() {
  cf_reset
  local L="archive.sh --apply, when the commit hook refuses the sweep, prints a Next and no Commit: or Published: line, leaves the kanban worktree clean, and the next sweep lands"
  make_sandbox
  seed_issue qa_complete "$SB_PREFIX-873" arch chore "A card the hook refuses to archive"
  publish_sandbox
  local hooks="$SB_TMP/refusing-hooks" out rc
  mkdir -p "$hooks"; printf '#!/bin/sh\necho "hook: no commits today" >&2\nexit 1\n' > "$hooks/pre-commit"; chmod +x "$hooks/pre-commit"
  git -C "$SB_WORK" config core.hooksPath "$hooks"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/archive.sh --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "exited 0 on a refused commit"
  printf '%s\n' "$out" | grep -E '^(Commit|Published):' >/dev/null && cf "printed a Commit:/Published: line for a sweep that did not commit"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'archive.sh --apply again' >/dev/null || cf "the Next is the generic one, not the sweep's: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _pw_kwt_clean || cf "the kanban worktree holds the staged sweep: $(git -C "$SB_WORK/.kanban-wt" status --short | tr '\n' '|')"
  git -C "$SB_WORK" config core.hooksPath "$SB_WORK/scripts/githooks"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/archive.sh --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the next sweep was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ -f "$SB_WORK/progress/done/$SB_PREFIX-873-arch.md" ] || cf "(control) the card was not swept once the hook allowed it"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a board op TERMINATED BETWEEN ITS LOCAL COMMIT AND ITS PUSH. A pre-receive hook holds the
# push; the op's process group gets TERM. The exit prints the unpushed commit and a Next that, run as
# printed, publishes it; the next op then lands.
# =============================================================================
case_a_board_op_terminated_in_its_push_names_the_unpushed_commit_and_how_to_publish_it() {
  cf_reset
  local L="a board op terminated between its commit and its push prints the unpushed commit and a Next that publishes it, and the next op lands"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-874" out ref rc=0 pid i hold="$SB_TMP/in-hook" cmds sha
  seed_issue todo "$id" termmv chore "A card whose move is terminated in its push"
  publish_sandbox
  printf '#!/bin/sh\ntouch "%s"\nsleep 30\nexit 1\n' "$hold" > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "terminated" ) > "$SB_TMP/term.out" 2>&1 &
  pid=$!
  for i in $(seq 1 60); do [ -e "$hold" ] && break; sleep 1; done
  [ -e "$hold" ] || cf "(prereq) the push never reached the hook, so the premise is gone: $(tr '\n' '|' < "$SB_TMP/term.out" | cut -c1-200)"
  kill -TERM -- "-$pid" 2>/dev/null
  wait "$pid" 2>/dev/null
  out="$(cat "$SB_TMP/term.out")"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "the terminated op printed no Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK/.kanban-wt" rev-list --count "origin/$SB_TRUNK..HEAD" 2>/dev/null)" = 1 ] || cf "(prereq) no unpushed commit in the kanban worktree"
  sha="$(git -C "$SB_WORK/.kanban-wt" rev-parse --short HEAD 2>/dev/null)"
  printf '%s\n' "$out" | grep -F "$sha" >/dev/null || cf "the exit text does not name the unpushed commit $sha: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'may or may not' >/dev/null || cf "the exit text does not hedge whether the push landed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  rm -f "$SB_ORIGIN/hooks/pre-receive"
  # This case holds the refusal of a commit no record names; a recorded one is published by the next sync, which landing-remainder.sh's case covers.
  rm -f "$(git -C "$SB_WORK/.kanban-wt" rev-parse --absolute-git-dir)/kit-pending"
  # The next op's refusal over that commit accepts the exit text as the word that it was not pushed.
  rc=0; ref="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" qa_complete --role Dev --note "meanwhile" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "the next op ran over the unpushed commit"
  printf '%s\n' "$ref" | grep -F 'exit text of an op that ended after its commit while its push was still to run or in flight' >/dev/null || cf "the sync's refusal does not accept the exit text as the word the commit is unpublished: $(printf '%s' "$ref" | tr '\n' '|' | cut -c1-300)"
  cmds="$(printf '%s\n' "$out" | sed -n 's/^ *\(git -C .*\)$/\1/p')"
  if [ -z "$cmds" ]; then cf "the exit text prints no git command on a line of its own"; else
    bash -c "$cmds" >/dev/null 2>&1 || cf "a printed command failed: $cmds"
  fi
  git -C "$SB_ORIGIN" log --format=%s -3 "$SB_TRUNK" 2>/dev/null | grep -F 'terminated' >/dev/null || cf "the printed commands did not publish the commit"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" dev_complete --role Dev --note "after" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the next op after the printed Next was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — a TERM TO THE OP'S OWN PID, not its group, during a push that lands: the op waits for the push, and its exit text
# says the push returned success and what the local tracking ref shows. It neither hedges ("may or may not") nor says the commit is unpublished, prints
# a next action for the steps it did not reach, and leaves no lock; the next op lands.
# =============================================================================
case_a_term_to_the_ops_pid_alone_does_not_report_a_landing_push_as_unpublished() {
  cf_reset
  local L="a board op sent TERM to its own pid while its push lands says the push returned success and what the tracking ref holds, neither hedging nor calling it unpublished, names what did not run and what to do, leaves no lock, and the next op lands"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-875" out rc=0 pid i hold="$SB_TMP/in-hook2" cmds
  seed_issue todo "$id" termpid chore "A card whose op is terminated while its push lands"
  publish_sandbox
  printf '#!/bin/sh\ntouch "%s"\nsleep 6\nexit 0\n' "$hold" > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "landed anyway" ) > "$SB_TMP/term2.out" 2>&1 &
  pid=$!
  for i in $(seq 1 60); do [ -e "$hold" ] && break; sleep 1; done
  [ -e "$hold" ] || cf "(prereq) the push never reached the hook, so the premise is gone: $(tr '\n' '|' < "$SB_TMP/term2.out" | cut -c1-200)"
  kill -TERM "$pid" 2>/dev/null
  _tw_reap "$pid"
  out="$(cat "$SB_TMP/term2.out")"
  printf '%s\n' "$out" | grep -E 'NOT on |is not on ' >/dev/null && cf "the exit text states the commit is unpublished, which the orphaned push disproves: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'may or may not' >/dev/null && cf "the exit text hedges over a push that returned success: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'as this clone last saw it' >/dev/null || cf "the exit text does not say what the claim rests on: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "the exit text names no next action for the steps the op did not reach: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'pull --ff-only' >/dev/null || cf "the exit text does not say how to bring the main checkout up to the trunk"
  printf '%s\n' "$out" | grep -F 'progress record' >/dev/null || cf "the exit text does not name the progress record among what did not run: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F -e '--delete <branch> --force-with-lease=<branch>:' >/dev/null || cf "the exit text does not say to delete the landed branch on the remote too, naming the tip: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_ORIGIN" log --format=%s -3 "$SB_TRUNK" 2>/dev/null | grep -F 'landed anyway' >/dev/null || cf "the push had not landed when the op ended"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "the lock is still there after the op ended"
  cmds="$(printf '%s\n' "$out" | sed -n 's/^ *\(git pull --ff-only.*\)$/\1/p')"
  if [ -z "$cmds" ]; then cf "the exit text prints no pull --ff-only command on a line of its own"; else
    (cd "$SB_WORK" && bash -c "$cmds") >/dev/null 2>&1 || cf "the printed pull failed from the main checkout: $cmds"
  fi
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" dev_complete --role Dev --note "after" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the next op was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — set-models.sh: A WRITE IT CANNOT MAKE IS REFUSED BEFORE THE FIRST WRITE; NO SUCCESS LINE, NO RECORD.
# A directory where a rewrite's scratch file goes, for the pin and for the ladder; and a pin directory
# the user cannot write to. Nothing changes, a Next is printed, and the control still sets.
# =============================================================================
case_set_models_refuses_a_write_it_cannot_make_and_prints_no_success_line() {
  cf_reset
  local L="set-models.sh refuses before writing when a pin, the ladder or their directory cannot be written, prints no success line, records nothing and names a Next"
  make_sandbox
  local ad lad
  local _seeded; _seeded="$(_seed_provisioning_sandbox)" || _fixture_die "_seed_provisioning_sandbox died; its message is above"; read -r ad lad <<<"$_seeded"
  if [ -z "$ad" ]; then skp "$L" "no .claude/agents + roles/orchestrator.md in the real tree"; teardown; return; fi
  local sm="$SB_WORK/scripts/set-models.sh" out rc fault before after
  before="$(cat "$ad/dev-worker.md" "$lad")"
  for fault in pin-new ladder-new agents-dir; do
    case "$fault" in
      pin-new)    mkdir "$ad/dev-worker.md.new" ;;
      ladder-new) mkdir "$lad.new" ;;
      agents-dir) if _pw_is_root; then continue; fi; chmod 555 "$ad" ;;
    esac
    rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model mX --effort high 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] || cf "($fault) exited 0 on a write that cannot be made: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    printf '%s\n' "$out" | grep -E '^set-models: dev -> ' >/dev/null && cf "($fault) printed the success line for a write that did not happen"
    printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "($fault) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    after="$(cat "$ad/dev-worker.md" "$lad")"
    [ "$before" = "$after" ] || cf "($fault) the pin or the ladder changed although the run refused"
    grep -F 'dev-worker.md' "$SB_WORK/.claude/model-pins.record" 2>/dev/null | grep -F mX >/dev/null && cf "($fault) the record names the pin the run did not write"
    case "$fault" in
      pin-new)    rmdir "$ad/dev-worker.md.new" ;;
      ladder-new) rmdir "$lad.new" ;;
      agents-dir) chmod 755 "$ad" ;;
    esac
  done
  rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model mX --effort high 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the write that can be made was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  # the record of what was written: read-only, it is refused before any write like the files it sits beside
  if ! _pw_is_root && [ -f "$SB_WORK/.claude/model-pins.record" ]; then
    before="$(cat "$ad/dev-worker.md" "$lad")"
    chmod 444 "$SB_WORK/.claude/model-pins.record"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/set-models.sh --class dev --model mY --effort medium 2>&1 )" || rc=$?
    chmod 644 "$SB_WORK/.claude/model-pins.record"
    [ "$rc" -ne 0 ] || cf "(record) exited 0 although the record cannot be written"
    printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(record) no Next: line"
    [ "$before" = "$(cat "$ad/dev-worker.md" "$lad")" ] || cf "(record) a pin or the ladder changed although the run refused"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — module.sh disable: A REMOVAL THAT FAILS IS NOT COUNTED, THE RECORD IS NOT DROPPED, AND THE
# REFUSAL IS TRUE ABOUT WHAT WAS CHANGED. Three shapes: a placed file in a directory the user cannot
# write to, a block host the user cannot write, and a dangling symlink at a placed path. After the
# first two a re-run recovers; the third is kept and named.
# =============================================================================
case_module_disable_does_not_count_a_removal_that_failed() {
  cf_reset
  local L="module.sh disable keeps the record and names the path when a removal fails, does not say NOTHING WAS CHANGED after removing others, recovers on a re-run, and names a dangling link instead of calling it gone"
  if ! _md_have_example; then skp_lived "$L" "$(_md_gone_reason)"; return; fi
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum): enable refuses without one"; return; }
  if _pw_is_root; then skp "$L" "running as root: chmod cannot make a path unwritable"; return; fi
  _md_sandbox
  local d="$SB_WORK/process/roles.d" f
  # (a) a placed file in a directory that cannot be written.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "(prereq) enable exited $_md_rc: $_md_out"; finish "$L"; teardown; return; }
  chmod 555 "$d"
  _md_mod disable example
  [ "$_md_rc" -ne 0 ] || cf "(a) disable exited 0 although process/roles.d/example could not be removed: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$_md_out" | grep -F 'process/roles.d/example' >/dev/null || cf "(a) the output does not name the path that stayed: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$_md_out" | grep -F 'record dropped' >/dev/null && cf "(a) said the record was dropped with a file still on disk"
  printf '%s\n' "$_md_out" | grep -F 'Next:' >/dev/null || cf "(a) no Next: line"
  _md_mod status example
  printf '%s\n' "$_md_out" | grep -F 'not enabled' >/dev/null && cf "(a) status says the module is not enabled while its role layer still acts"
  chmod 755 "$d"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(a) the re-run after the fix exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  [ ! -e "$d/example" ] || cf "(a) the re-run left process/roles.d/example"

  # (b) a block host that cannot be written.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "(prereq b) enable exited $_md_rc: $_md_out"; finish "$L"; teardown; return; }
  chmod 444 "$SB_WORK/PROJECT.md"
  _md_mod disable example
  [ "$_md_rc" -ne 0 ] || cf "(b) disable exited 0 although PROJECT.md could not be rewritten"
  printf '%s\n' "$_md_out" | grep -F 'NOTHING WAS CHANGED' >/dev/null && cf "(b) said NOTHING WAS CHANGED after removing the module's other files: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$_md_out" | grep -F 'PROJECT.md' >/dev/null || cf "(b) the output does not name PROJECT.md"
  [ -z "$(ls "$SB_WORK"/PROJECT.md.kit-mb.* 2>/dev/null)" ] || cf "(b) a scratch copy was left beside PROJECT.md"
  chmod 644 "$SB_WORK/PROJECT.md"
  _md_mod disable example
  [ "$_md_rc" -eq 0 ] || cf "(b) the re-run after the fix exited $_md_rc: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-240)"
  grep -F 'The example module' "$SB_WORK/PROJECT.md" >/dev/null && cf "(b) the block is still in PROJECT.md after the re-run"

  # (c) a dangling symlink at a placed path.
  _md_mod enable example
  [ "$_md_rc" -eq 0 ] || { cf "(prereq c) enable exited $_md_rc: $_md_out"; finish "$L"; teardown; return; }
  f="$SB_WORK/.claude/skills/example-skill/SKILL.md"
  rm -f "$f" && ln -s "$SB_TMP/nowhere" "$f"
  _md_mod disable example
  [ -L "$f" ] || cf "(c) the dangling link was removed without being judged"
  printf '%s\n' "$_md_out" | grep -F '.claude/skills/example-skill/SKILL.md' >/dev/null || cf "(c) the output does not name the link it left: $(printf '%s' "$_md_out" | tr '\n' '|' | cut -c1-300)"
  rm -f "$f"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh: A STRAY .gitkeep UNDER progress/ DOES NOT FAIL THE RUN AFTER IT STAMPED, AND A
# --prefix THE KIT SHIPS IS REFUSED BEFORE ANYTHING IS WRITTEN.
# =============================================================================
case_kit_init_does_not_fail_after_stamping_on_what_the_preflight_could_see() {
  cf_reset
  local L="kit-init.sh completes over a .gitkeep the project keeps under progress/, and refuses a --prefix equal to the shipped placeholder before it writes"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local shipped out rc head
  shipped="$(sed -n 's/^ISSUE_PREFIX="\${ISSUE_PREFIX:-\([^}]*\)}"/\1/p' "$SB_WORK/scripts/config.sh" | head -1)"
  [ -n "$shipped" ] || _fixture_die "case_kit_init_does_not_fail_after_stamping_on_what_the_preflight_could_see: could not read the shipped prefix from scripts/config.sh"
  publish_sandbox
  head="$(git -C "$SB_WORK" rev-parse HEAD)"
  # (a) the shipped prefix: refused in the preflight, nothing written.
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix "$shipped" --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) --prefix $shipped was accepted"
  printf '%s\n' "$out" | grep -F 'NOTHING WAS WRITTEN' >/dev/null || cf "(a) the refusal does not say nothing was written: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head" ] || cf "(a) HEAD moved on a refused run"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(a) the tree changed on a refused run: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|')"
  # (a2) the stamp phrase in the MIDDLE of a committed comment is not the stamp: the prefix is still refused
  printf "# note: the line '%s on <date>' is what kit-init writes\n" "$KIT_STAMP_MARK" >> "$SB_WORK/scripts/config.sh"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m "a comment that quotes the stamp" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  head="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix "$shipped" --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a2) --prefix $shipped was accepted over a comment that quotes the stamp"
  printf '%s\n' "$out" | grep -F 'placeholder the kit ships' >/dev/null || cf "(a2) the shipped prefix was not refused as the placeholder: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head" ] || cf "(a2) HEAD moved on a refused run"
  # (b) a stray .gitkeep of the project's own, committed.
  mkdir -p "$SB_WORK/progress/todo/parked"
  : > "$SB_WORK/progress/todo/parked/.gitkeep"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m "project keeps a parked folder" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a stray .gitkeep failed the run after the stamp (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh: A RUN CUT OFF BEFORE ITS COMMIT IS TOLD A RECOVERY THAT WORKS AS PRINTED.
# Two windows, built by hand: the stamp's first write (config.sh modified, its .bak beside it, no stamp
# line) and the stamp present with no commit. The refusal prints a stash command on its own line; running
# it and re-running kit-init completes. The first window's text does not tell the user to commit.
# =============================================================================
case_kit_init_names_the_recovery_from_a_run_cut_off_before_its_commit() {
  cf_reset
  local L="kit-init.sh, over a half-run that never committed, prints a stash command that clears it and a re-run completes; it does not say to commit a half-stamped tree"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local window out rc cmd
  for window in w1 w2; do
    kit_init_sandbox
    publish_sandbox
    cp "$SB_WORK/scripts/config.sh" "$SB_WORK/scripts/config.sh.bak"
    sed -i.tmp -e 's|^ISSUE_PREFIX=.*|ISSUE_PREFIX="${ISSUE_PREFIX:-SBX}"|' "$SB_WORK/scripts/config.sh"; rm -f "$SB_WORK/scripts/config.sh.tmp"
    if [ "$window" = w2 ]; then
      printf '\n%s on 2026-01-01 — prefix SBX, trunk %s (kit-init.sh --help explains the re-run refusal).\n' "$KIT_STAMP_MARK" "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
    fi
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
    [ "$rc" -ne 0 ] || cf "($window) kit-init ran over a half-stamped tree"
    case "$out" in *"placeholder the kit ships"*) cf "($window) refuses the user's own prefix as the shipped placeholder: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    if [ "$window" = w1 ]; then
      case "$out" in *"commit or stash"*|*"commit them"*) cf "(w1) tells the user to commit a half-stamped tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    else
      case "$out" in *"revert the initialization commit"*) cf "(w2) names an initialization commit that does not exist: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    fi
    cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(git stash push --include-untracked.*\)$/\1/p' | head -1)"
    if [ -z "$cmd" ]; then
      cf "($window) the refusal prints no stash command on a line of its own: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    else
      ( cd "$SB_WORK" && bash -c "$cmd" ) >/dev/null 2>&1 || cf "($window) the printed command failed: $cmd"
      rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
      [ "$rc" -eq 0 ] || cf "($window) after the printed command the re-run did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
    fi
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — kit-init.sh CUT OFF AFTER ITS COMMITS: the commits are pushed and the scratch card sits in
# dev_complete. The re-run refuses as lived and its Next must name every commit the newest run made, and
# none of an earlier run already undone; the commands, run as printed, reach a state the re-run accepts and
# the board check reads clean. Two rounds: the second cut-off follows the first run's undo.
# =============================================================================
case_kit_init_killed_after_its_commits_names_every_commit_to_revert() {
  cf_reset
  local L="kit-init.sh, over a run cut off after its commits, prints a Next that names every commit it made and, run as printed, lets the re-run complete"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmds n sha round since="" earlier="" mine bl usr=""
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  for round in 1 2; do
    # Cut off before the scratch card was removed: that commit is undone, locally and on the remote.
    git -C "$SB_WORK" reset -q --hard HEAD~1 && git -C "$SB_WORK" push -q -f origin "HEAD:$SB_TRUNK"
    # A user's own commit that merely names kit-init's self-check lies on top of the first cut-off run; it is not kit-init's.
    if [ "$round" = 1 ]; then
      ( cd "$SB_WORK" && MSG_OK=1 git commit -q --allow-empty -m "[Dev] kit-init self-check notes for the team" && git push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1
      usr="$(git -C "$SB_WORK" rev-parse --short HEAD)"
    fi
    [ -n "$(ls "$SB_WORK/progress/dev_complete" 2>/dev/null | grep -v '^\.')" ] || cf "(round $round, prereq) no scratch card in dev_complete, so the window is not the one under test"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    [ "$rc" -ne 0 ] || cf "(round $round) the re-run did not refuse over a lived board"
    printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(round $round) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    # The commits of THIS run: kit-init's own role-tagged subjects above the last undo.
    mine="$(git -C "$SB_WORK" log --format='%h %s' ${since:+"$since..HEAD"} | grep -E '^[0-9a-f]+ \[[^]]*\] (kit-init: initialize the kit — prefix [^ ]+, trunk [^ ]+|kit-init self-check: (mint scratch card [^ ]+|commit-msg hook accepts a role-tagged subject|remove the scratch card — the board is yours, empty)|[^ ]+ → [a-z_]+: kit-init self-check → [a-z_]+)$' | cut -d' ' -f1)"
    n="$(printf '%s\n' "$mine" | grep -c .)"
    cmds="$(printf '%s\n' "$out" | sed -n -E 's/^ *(([A-Z_]+=[A-Za-z]+ )?git .*)$/\1/p')"
    if [ -z "$cmds" ]; then cf "(round $round) the refusal prints no git command on a line of its own: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; break; fi
    for sha in $mine; do
      printf '%s\n' "$cmds" | grep -F "$sha" >/dev/null || cf "(round $round) the printed commands omit kit-init's commit $sha ($n made)"
    done
    printf '%s\n' "$cmds" | grep -F "$usr" >/dev/null && cf "(round $round) the printed commands revert $usr, a user's commit that only names kit-init's self-check"
    for sha in $earlier; do
      printf '%s\n' "$cmds" | grep -F "$sha" >/dev/null && cf "(round $round) the printed commands revert $sha, a commit of a run already undone"
    done
    ( cd "$SB_WORK" && bash -c "$cmds" ) >/dev/null 2>&1 || cf "(round $round) a printed command failed: $cmds"
    earlier="$earlier $mine"; since="$(git -C "$SB_WORK" rev-parse --short HEAD)"
    bl="$(cd "$SB_WORK" && ./scripts/check-board.sh --full 2>&1 | grep -F 'lacks a [Role] prefix')" || bl=""
    [ -z "$bl" ] || cf "(round $round) the board check reads the undo commit as unprefixed: $bl"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || { cf "(round $round) after the printed commands the re-run did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; break; }
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh CUT OFF AROUND A COMMIT OF ITS SCRATCH CARD: the refusal's printed steps, run as printed, let the re-run complete.
# Rows: (written) the card is on disk and in no index; (staged) it is in the index and in no commit, so a revert leaves it and the
# undo's commit would take it; (removed) it is out of the index and still in HEAD, so a revert of its moves conflicts; (moved) its
# move is staged, which git lists as a rename and not as a removal. In each the
# undo's commit holds no scratch card, and an uncommitted file of the owner's is as it was. The owner has a file staged too, with the
# card's own bytes (git reads the pair as a rename), and commits it, by a plain commit, where the steps say to: the walk goes line by
# line, prose included. No printed command carries a remark: an interactive zsh reads no # as a comment.
# =============================================================================
case_kit_init_cut_off_around_a_commit_of_its_scratch_card_prints_an_undo_that_runs() {
  cf_reset
  local L="kit-init.sh, over a run cut off with its scratch card written, staged, removed or moved and not committed, prints steps that, run as printed and in the order printed, the owner's staged work committed where they say, commit no scratch card, leave an uncommitted file of the owner's and let the re-run complete; no command carries a # remark"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc row step steps mint card said
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  for row in written staged removed moved; do
    mint="$(git -C "$SB_WORK" log --format='%h %s' | grep -F 'self-check: mint scratch card' | sed -n '1s/ .*//p')"
    card="$(git -C "$SB_WORK" show --format= --name-only "$mint")"
    if [ "$row" = removed ] || [ "$row" = moved ]; then
      git -C "$SB_WORK" reset -q --hard HEAD~1
      [ "$row" = removed ] || git -C "$SB_WORK" mv "progress/dev_complete/${card##*/}" progress/in_progress/ >/dev/null 2>&1 || cf "($row) (premise) the scratch card did not move"
      [ "$row" = moved ] || git -C "$SB_WORK" rm -q "$(git -C "$SB_WORK" ls-files -- "progress/dev_complete/${card##*/}")" >/dev/null 2>&1 || cf "($row) (premise) no scratch card in dev_complete"
    else
      rm -rf "$SB_WORK/.kanban-wt"; git -C "$SB_WORK" worktree prune   # a run cut off here has made no board worktree yet
      git -C "$SB_WORK" reset -q --hard "$mint~1"; git -C "$SB_WORK" show "$mint:$card" > "$SB_WORK/$card"
      [ "$row" = written ] || git -C "$SB_WORK" add "$card"
    fi
    git -C "$SB_WORK" push -q -f origin "HEAD:$SB_TRUNK" >/dev/null 2>&1
    printf 'mine\n' > "$SB_WORK/owner-note.txt"
    git -C "$SB_WORK" show "$mint:$card" > "$SB_WORK/owner-staged-$row.md"
    [ "$row" = written ] || [ "$row" = staged ] || git -C "$SB_WORK" show "HEAD:progress/dev_complete/${card##*/}" > "$SB_WORK/owner-staged-$row.md"
    git -C "$SB_WORK" add "owner-staged-$row.md"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "($row) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    steps="$(printf '%s\n' "$out" | sed -n '/^Next: /,$p' | grep -E '^        (cd|git|rm|[A-Z_]+=[^ ]+ git) |commit or unstage' | sed 's/^ *//')"; said=""
    printf '%s\n' "$steps" | grep ' # ' >/dev/null && cf "($row) a printed command carries a remark, which an interactive zsh runs: $(printf '%s\n' "$steps" | grep ' # ' | tr '\n' '|')"
    [ -n "$steps" ] || { cf "($row) the refusal prints no command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; break; }
    while IFS= read -r step; do
      case "$step" in *"commit or unstage"*)
        [ -z "$said" ] || continue
        said=1; ( cd "$SB_WORK" && MSG_OK=1 git commit -q -m "[Dev] work of mine" ) >"$SB_TMP/step.out" 2>&1 || cf "($row) the owner's commit failed where the steps ask for it: $(tr '\n' '|' < "$SB_TMP/step.out" | cut -c1-300)"
        continue ;;
      esac
      ( cd "$SB_WORK/scripts" && bash -c "$step" ) >"$SB_TMP/step.out" 2>&1 </dev/null || cf "($row) the printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/step.out" | cut -c1-300)"
    done <<KI_CUT_EOF
$steps
KI_CUT_EOF
    [ -n "$said" ] || cf "($row) the steps do not say to commit or unstage work of the owner's"
    git -C "$SB_WORK" cat-file -e "HEAD:owner-staged-$row.md" 2>/dev/null || cf "($row) the owner's own commit is not in HEAD"
    git -C "$SB_WORK" show --format= --name-only HEAD | grep -F owner-staged >/dev/null && cf "($row) the undo's commit took the owner's staged file"
    [ -z "$(git -C "$SB_WORK" ls-tree -r --name-only HEAD -- progress | grep -F "${card##*/}")" ] || cf "($row) the undo's commit holds the scratch card"
    [ "$(cat "$SB_WORK/owner-note.txt" 2>/dev/null)" = mine ] || cf "($row) the printed steps took an uncommitted file of the owner's"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || { cf "($row) after the printed steps the re-run did not complete (rc=$rc): $(printf '%s' "$out" | grep -E '✗|•' | head -4 | tr '\n' '|' | cut -c1-300)"; break; }
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UNDO AFTER A CUT AT THE COMMIT OF A SELF-CHECK MOVE CLEARS THE BOARD WORKTREE TOO.
# The move is staged in .kanban-wt/, which no other step touches, so the next run's first move refused over it, round after round.
# Rows: (first) cut at the move to in_progress/; (second) cut at the move to dev_complete/; (other) a second file changed there,
# which is not kit-init's to clear: no step for that folder is printed. A cut one step earlier is the case above's.
# =============================================================================
case_kit_init_cut_off_at_a_self_check_move_prints_an_undo_that_clears_the_board_worktree() {
  cf_reset
  local L="kit-init.sh, over a run cut off with a self-check move staged in the board worktree, prints steps that, run as printed, let the re-run complete, and prints none for that worktree where another file is changed there"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc row step steps sha from to card wt="$SB_WORK/.kanban-wt"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  for row in first second other; do
    if [ "$row" = second ]; then from=in_progress; to=dev_complete; step='→ in_progress: kit-init self-check'
    else from=todo; to=in_progress; step='self-check: mint scratch card'; fi
    sha="$(git -C "$SB_WORK" log --format='%h %s' | grep -F -- "$step" | sed -n '1s/ .*//p')"
    card="$(git -C "$SB_WORK" ls-tree -r --name-only "$sha" -- "progress/$from" | grep -F 'kit-init-self-check')"
    [ -n "$card" ] || _fixture_die "${FUNCNAME[0]}: no scratch card in $from at $sha"
    git -C "$SB_WORK" reset -q --hard "$sha" && git -C "$SB_WORK" push -q -f origin "HEAD:$SB_TRUNK" >/dev/null 2>&1
    git -C "$wt" checkout -q -f --detach "$sha" && git -C "$wt" mv "$card" "progress/$to/" || _fixture_die "${FUNCNAME[0]}: the board worktree did not take the move"
    printf '%s\n' "- moved" >> "$wt/progress/$to/${card##*/}"; git -C "$wt" add "progress/$to/${card##*/}"
    [ "$row" != other ] || printf 'another session wrote this\n' >> "$wt/progress.md"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "($row) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    steps="$(printf '%s\n' "$out" | sed -n '/^Next: /,$p' | grep -E '^        (cd|git|rm|[A-Z_]+=[^ ]+ git) ' | sed 's/^ *//')"
    if [ "$row" = other ]; then
      printf '%s\n' "$steps" | grep -F '.kanban-wt' >/dev/null && cf "(other) a step for the board worktree is printed though another file is changed there: $(printf '%s\n' "$steps" | grep -F '.kanban-wt')"
      break
    fi
    while IFS= read -r step; do
      ( cd "$SB_WORK/scripts" && bash -c "$step" ) >"$SB_TMP/step.out" 2>&1 </dev/null || cf "($row) the printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/step.out" | cut -c1-300)"
    done <<KI_MOVE_EOF
$steps
KI_MOVE_EOF
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || { cf "($row) after the printed steps the re-run did not complete (rc=$rc): $(printf '%s' "$out" | grep -E '✗|•|Error' | head -4 | tr '\n' '|' | cut -c1-300)"; break; }
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — day one KILLED INSIDE A BOARD MOVE OF THE SELF-CHECK ENDS FINISHED. A git stand-in first on PATH ends the whole
# process group at the move's commit, at its fetches and at its push, so what .kanban-wt holds is what a real cut leaves:
# the move staged, or committed and not pushed. Every printed line is run and kit-init run again. (kept) and (dirty) are
# the controls: with a commit of another file also unpushed in that folder, or a change to one not committed, no reset of
# it is printed.
# =============================================================================
case_kit_init_killed_inside_a_self_check_move_ends_finished_after_its_printed_undo() {
  cf_reset
  local L="kit-init.sh, killed at the commit, a fetch or the push of either self-check move, completes after at most two runs of the undo it prints with no other failed run between, and prints no reset of the board worktree over another commit or another change there"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if ! command -v perl >/dev/null 2>&1; then skp "$L" "no perl to give the killed run a process group of its own"; return; fi
  local point verb nth out rc steps step undos r shim real
  real="$(command -v git)"
  # The Nth such call in the board worktree: 1 and 2 of commit and push are the two moves; fetch 2 and 5 follow a move's commit, 4 opens the second.
  for point in commit:1 fetch:2 push:1 commit:2 fetch:4 fetch:5 push:2 kept dirty; do
    verb="${point%:*}"; nth="${point#*:}"; case "$point" in kept|dirty) verb=push; nth=2 ;; esac
    kit_init_sandbox
    publish_sandbox
    shim="$SB_TMP/shim"; mkdir -p "$shim"
    cat > "$shim/git" <<'KI_SHIM_EOF'
#!/bin/sh
wt=0; verb=""; prev=""
for a in "$@"; do
  if [ "$prev" = -C ]; then case "$a" in */.kanban-wt) wt=1 ;; esac
  elif [ "$wt" = 1 ] && [ -z "$verb" ]; then case "$a" in -*|*=*) ;; *) verb="$a" ;; esac; fi
  prev="$a"
done
case "$verb $*" in "push "*" HEAD:"*) ;; "push "*) verb=other ;; esac
if [ "$wt" = 1 ] && [ "$verb" = "$KILL_VERB" ]; then
  n=$(( $(cat "$KILL_COUNT" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$KILL_COUNT"
  [ "$n" != "$KILL_NTH" ] || kill -9 0
fi
exec "$REAL_GIT" "$@"
KI_SHIM_EOF
    chmod +x "$shim/git"
    rc=0; ( cd "$SB_WORK" && exec env PATH="$shim:$PATH" REAL_GIT="$real" KILL_VERB="$verb" KILL_NTH="$nth" KILL_COUNT="$SB_TMP/count" \
      perl -e 'use POSIX; setsid(); exec @ARGV' ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" ) >"$SB_TMP/killed.out" 2>&1 || rc=$?
    [ "$rc" -eq 137 ] || { cf "($point, premise) the run was not killed (rc=$rc): $(tail -3 "$SB_TMP/killed.out" | tr '\n' '|' | cut -c1-300)"; teardown; continue; }
    if [ "$point" = kept ] || [ "$point" = dirty ]; then
      printf 'another session wrote this\n' >> "$SB_WORK/.kanban-wt/progress.md"
      [ "$point" = dirty ] || git -C "$SB_WORK/.kanban-wt" -c core.hooksPath=/dev/null commit -q -m "[PM] a note of another session" -- progress.md \
        || _fixture_die "${FUNCNAME[0]}: no second commit"
      out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"
      printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "($point, premise) the re-run did not refuse as lived"
      printf '%s\n' "$out" | grep -F '.kanban-wt reset' >/dev/null && cf "($point) a reset of the board worktree is printed over another session's work there"
      teardown; continue
    fi
    undos=0
    for r in 1 2 3 4 5 6; do
      rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
      [ "$rc" -ne 0 ] || break
      printf '%s\n' "$out" | grep 'already lived' >/dev/null \
        || { cf "($point) a run after the cut failed: $(printf '%s' "$out" | grep -E '✗|Error' | sed -n '1,2p' | tr '\n' '|' | cut -c1-200)"; continue; }
      undos=$((undos+1))
      steps="$(printf '%s\n' "$out" | sed -n '/^Next: /,$p' | grep -E '^        (cd|git|rm|[A-Z_]+=[^ ]+ git) ' | sed 's/^ *//')"
      while IFS= read -r step; do
        ( cd "$SB_WORK" && bash -c "$step" ) >>"$SB_TMP/step.out" 2>&1 </dev/null || cf "($point) a printed step failed: $step"
      done <<KI_KILL_EOF
$steps
KI_KILL_EOF
    done
    [ "$rc" -eq 0 ] && [ "$undos" -le 2 ] || cf "($point) not finished after $undos undo(s), rc=$rc: $(printf '%s' "$out" | grep -E '✗|Error' | head -3 | tr '\n' '|' | cut -c1-300)"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — day one KILLED INSIDE THE MINT OF ITS SCRATCH CARD: the work file it leaves is named as a cut run's leftover, never as a file of
# the person's, and the command printed for it deletes it and nothing else. A mv stand-in first on PATH ends the run as it puts a file in place:
# (work) the mint's `.mint.*` file; (rewrite) the scratch card's `.md.new`. A file of the person's beside it is still asked about, on its
# own line, and no step of the undo touches the work file, which may be another card's mint in progress.
# =============================================================================
case_kit_init_killed_inside_its_mint_names_the_leftover_as_its_own() {
  cf_reset
  local L="kit-init.sh, killed while it wrote its scratch card, completes after the undo it prints and one command that deletes only the work file left behind, which it does not call a file of the person's"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if ! command -v perl >/dev/null 2>&1; then skp "$L" "no perl to give the killed run a process group of its own"; return; fi
  local row at out rc steps step left r real
  real="$(command -v mv)"
  for row in work rewrite; do
    case "$row" in work) at='/.mint.' ;; *) at='.md.new' ;; esac
    kit_init_sandbox
    publish_sandbox
    mkdir -p "$SB_TMP/shim"
    printf '%s\n' '#!/bin/sh' 'case "$*" in *"$KILL_AT"*) kill -9 0 ;; esac' 'exec "$REAL_MV" "$@"' > "$SB_TMP/shim/mv"; chmod +x "$SB_TMP/shim/mv"
    rc=0; ( cd "$SB_WORK" && exec env PATH="$SB_TMP/shim:$PATH" REAL_MV="$real" KILL_AT="$at" \
      perl -e 'use POSIX; setsid(); exec @ARGV' ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" ) >"$SB_TMP/killed.out" 2>&1 || rc=$?
    left="$(git -C "$SB_WORK" ls-files --others --exclude-standard -- progress | grep -F -- "$at" | sed -n 1p)"
    [ "$rc" -eq 137 ] && [ -n "$left" ] || { cf "($row, premise) the run was not killed with its work file on disk (rc=$rc): $(tail -3 "$SB_TMP/killed.out" | tr '\n' '|' | cut -c1-300)"; teardown; continue; }
    printf 'mine\n' > "$SB_WORK/progress/todo/my note.txt"
    for r in 1 2 3; do
      rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
      [ "$rc" -ne 0 ] || break
      steps="$(printf '%s\n' "$out" | grep -E '^        +(cd|git|rm|[A-Z_]+=[^ ]+ git) ' | sed 's/^ *//')"
      if [ "$r" = 1 ]; then
        printf '%s\n' "$steps" | grep -F -- "$at" >/dev/null && cf "($row) the undo deletes $left, which may be another card's"
      else
        printf '%s\n' "$out" | grep 'untracked file(s) of yours' | grep -F -- "$left" >/dev/null && cf "($row) the run calls its own leftover a file of the person's: $left"
        printf '%s\n' "$out" | grep "untracked file(s) of yours.*'progress/todo/my note.txt'" >/dev/null || cf "($row) the person's own untracked file is not named"
      fi
      while IFS= read -r step; do
        [ -n "$step" ] || continue
        ( cd "$SB_WORK/scripts" && bash -c "$step" ) >"$SB_TMP/step.out" 2>&1 </dev/null || cf "($row) a printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/step.out" | cut -c1-200)"
      done <<KI_MINT_EOF
$steps
KI_MINT_EOF
      if [ "$r" = 2 ]; then
        [ ! -e "$SB_WORK/$left" ] || cf "($row) the printed command did not delete $left"
        [ -f "$SB_WORK/progress/todo/my note.txt" ] || cf "($row) the printed command took a file of the person's"
        rm -f "$SB_WORK/progress/todo/my note.txt"
      fi
    done
    [ "$rc" -eq 0 ] || cf "($row) not finished after the undo and the deletion (rc=$rc): $(printf '%s\n' "$out" | grep -E '✗|•' | head -3 | tr '\n' '|' | cut -c1-300)"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — archive-progress.sh: --apply CHECKS WHAT IT WILL WRITE BEFORE IT WRITES, AND AGREES WITH ITSELF
# ABOUT THE INDEX HEADER. A read-only progress.md, an indented index header, and a --milestone with a
# path separator each refuse with a Next and write nothing, including outside the history directory.
# The first one's Next, typed in another folder, makes the file writable, with a space and an apostrophe in the path.
# =============================================================================
case_archive_progress_refuses_before_the_first_write() {
  cf_reset
  local L="archive-progress.sh --apply refuses a read-only progress.md, an indented index header and a milestone with a path separator, each with a Next and no chunk, no rewrite and nothing outside progress/history"
  if _pw_is_root; then skp "$L" "running as root: chmod cannot make a file read-only"; return; fi
  make_sandbox
  local R="$SB_TMP/ming's apw" out rc cmd
  mkdir -p "$R/progress/history"
  _ap_seed_small_log "$R"
  printf '# rotation index\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n' > "$R/progress/history/INDEX.md"
  cp "$R/progress.md" "$SB_TMP/progress.before"
  # (a) progress.md read-only
  chmod 444 "$R/progress.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone ro --keep-last 1 --apply 2>&1 )" || rc=$?
  cmd="$(printf '%s\n' "$out" | sed -n 's/^Next: .*(\(chmod .*\)), then.*/\1/p')"
  ( cd "$SB_TMP" && bash -c "${cmd:-false}" ) >/dev/null 2>&1 && [ -w "$R/progress.md" ] || cf "(a) the printed chmod, typed in another folder, does not make progress.md writable: [$cmd]"
  chmod 644 "$R/progress.md"
  [ "$rc" -ne 0 ] || cf "(a) exited 0 although progress.md could not be rewritten"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(a) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ ! -e "$R/progress/history/ro.md" ] || cf "(a) the chunk was written before the failure, so the re-run says chunk-exists"
  cmp -s "$SB_TMP/progress.before" "$R/progress.md" || cf "(a) progress.md changed"
  # (b) an indented header: the precheck and the insert must agree
  printf '# rotation index\n\n  | Chunk | Covers | Entries | Rotated | Cut |\n  |---|---|---|---|---|\n' > "$R/progress/history/INDEX.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone ind --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) an indented header passed the precheck: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'one row added' >/dev/null && cf "(b) said one row was added to an index it could not insert into"
  [ ! -e "$R/progress/history/ind.md" ] || cf "(b) the chunk was written"
  cmp -s "$SB_TMP/progress.before" "$R/progress.md" || cf "(b) progress.md changed"
  # (c) a milestone with a path separator
  printf '# rotation index\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n' > "$R/progress/history/INDEX.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone ../../escaped --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a milestone with a path separator was accepted"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(c) no Next: line"
  [ ! -e "$R/escaped.md" ] || cf "(c) a file was written outside progress/history"
  # (c2) the last file to be staged cannot be: the chunk and the log are not touched either
  mkdir "$R/progress/history/INDEX.md.new"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone stg --keep-last 1 --apply 2>&1 )" || rc=$?
  rm -rf "$R/progress/history/INDEX.md.new"   # cp -p put the index inside it
  [ "$rc" -ne 0 ] || cf "(c2) exited 0 although the index could not be staged"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(c2) no Next: line"
  [ ! -e "$R/progress/history/stg.md" ] || cf "(c2) the chunk was written before the index was staged, so the re-run says chunk-exists"
  cmp -s "$SB_TMP/progress.before" "$R/progress.md" || cf "(c2) progress.md was rewritten before the index was staged"
  # (c3) a kill between the log's rename and the index's: the log is rotated, the chunk is there, the index lacks it
  printf '# progress.md\n\n## Log\n\n## 2026-08-21 [Dev] two\nbody\n\n' > "$R/progress.md"
  printf -- '---\narchived_at: x\n---\n\n## 2026-08-20 [Dev] one\nbody\n\n' > "$R/progress/history/killed.md"
  touch -t 203001010000 "$R/progress/history/killed.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone later --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c3) a rotated log with an unindexed chunk was reported as nothing to do: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'killed.md' >/dev/null || cf "(c3) the output does not name the unindexed chunk"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(c3) no Next: line"
  rm -f "$R/progress/history/killed.md"
  cp "$SB_TMP/progress.before" "$R/progress.md"
  # (d) the control still rotates
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone ok --keep-last 1 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] && [ -s "$R/progress/history/ok.md" ] || cf "(d) the control rotation failed (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — register-commit.sh REFUSES A PATH THROUGH A SYMBOLIC LINK ON THE TRUNK, AND NO ROLLBACK FOLLOWS ONE.
# A link inside the repository and a link that leads out of the kanban worktree. After each: a Next, the kanban
# worktree clean, the user's own file where the link leads unchanged, and a later call lands.
# =============================================================================
case_register_commit_refuses_a_path_through_a_link() {
  cf_reset
  local L="register-commit.sh refuses a path whose part is a symbolic link on the trunk, with a Next, the kanban worktree clean and the file the link leads to untouched, and a later call lands"
  make_sandbox
  mkdir -p "$SB_WORK/docs" "$SB_WORK/other" "$SB_TMP/other"
  printf 'one\n' > "$SB_WORK/docs/a.md"
  ln -s docs "$SB_WORK/dl"
  ln -s ../other "$SB_WORK/lnk"
  printf 'USER\n' > "$SB_WORK/other/x"
  ln -s a.md "$SB_WORK/docs/f.md"
  publish_sandbox
  printf 'USER\nmore\n' > "$SB_TMP/other/x"   # what the caller's own lnk/x holds
  printf 'two\n' >> "$SB_WORK/docs/a.md"
  local out rc via
  for via in dl/a.md lnk/x; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "via link" "$via" 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] || cf "($via) exited 0 through a link"
    printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "($via) no Next: line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    if [ -d "$SB_WORK/.kanban-wt" ]; then
      _pw_kwt_clean || cf "($via) the kanban worktree is not clean: $(git -C "$SB_WORK/.kanban-wt" status --short | tr '\n' '|')"
    fi
    [ "$(cat "$SB_WORK/other/x")" = USER ] || cf "($via) the file the link leads to was changed or deleted"
    [ -f "$SB_WORK/docs/a.md" ] || cf "($via) docs/a.md was deleted"
  done
  # (delete) a tracked link is removed by naming it once it is gone from the checkout; nothing it leads to is touched
  rm -f "$SB_WORK/docs/f.md"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "delete a link" --delete docs/f.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(delete) deleting a tracked link was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -z "$(git -C "$SB_ORIGIN" ls-tree "$SB_TRUNK" -- docs/f.md)" ] || cf "(delete) the link is still on the trunk"
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:docs/a.md")" = one ] || cf "(delete) the file the link led to changed on the trunk"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "control" docs/a.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) a later call was stuck (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — archive-progress.sh FINDS A CUT-OFF ROTATION ON EVERY RUN, AND THE ROW IT PRINTS IS THE ROW A ROTATION WRITES.
# The state a kill leaves after the log's rename is built from a real rotation. The printed row's Covers, Entries
# and Cut equal the real row's. A grown log and another milestone do not lose the unindexed chunk. A chunk whose
# entries are still in the log (a kill after the chunk's rename) is refused with the command that deletes it.
# =============================================================================
case_archive_progress_finds_a_cut_off_rotation_and_prints_the_row_a_rotation_writes() {
  cf_reset
  local L="archive-progress.sh refuses a chunk the index lacks on every run, prints the row a real rotation writes, and names the delete for a chunk whose entries are still in the log"
  make_sandbox
  local R="$SB_TMP/apk" R2="$SB_TMP/apk2" R3="$SB_TMP/apk3" out rc real printed a b
  local hdr='# idx\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n'
  local d
  for d in "$R" "$R2" "$R3"; do
    mkdir -p "$d/progress/history"
    { echo "# progress.md"; echo ""; echo "## Log"; echo ""
      for n in 1 2 3 4 5 6; do echo "## 2026-08-0$n [Dev] e$n"; echo "body"; echo ""; done
    } > "$d/progress.md"
    printf "$hdr" > "$d/progress/history/INDEX.md"
  done
  # the real rotation
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R2" --milestone q3 --keep-last 2 --apply 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the real rotation failed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  real="$(grep -F 'q3.md' "$R2/progress/history/INDEX.md" | head -1)"
  # the state a kill after the log's rename leaves: the rotated log, the chunk, the index as it was
  cp "$R2/progress.md" "$R/progress.md"; cp "$R2/progress/history/q3.md" "$R/progress/history/q3.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone later --keep-last 5 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) the cut-off rotation was reported as nothing to do"
  printed="$(printf '%s\n' "$out" | grep -F '| [`q3.md`]' | head -1)"
  [ -n "$printed" ] || cf "(a) no index row printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for a in 3 4 6; do
    b="$(printf '%s' "$real" | awk -F'|' -v f=$a '{ gsub(/^ +| +$/, "", $f); print $f }')"
    c="$(printf '%s' "$printed" | awk -F'|' -v f=$a '{ gsub(/^ +| +$/, "", $f); print $f }')"
    [ "$b" = "$c" ] || cf "(a) column $a of the printed row is [$c], a real rotation writes [$b]"
  done
  # a grown log and another milestone: the chunk is still found
  { echo "## 2026-08-07 [Dev] e7"; echo "body"; echo ""; } >> "$R/progress.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone q5 --keep-last 2 --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a rotation ran over an unindexed chunk"
  printf '%s\n' "$out" | grep -F 'q3.md' >/dev/null || cf "(b) the refusal does not name q3.md"
  [ ! -e "$R/progress/history/q5.md" ] || cf "(b) a second chunk was written over the unindexed one"
  # a kill after the chunk's rename: the entries are still in the log
  cp "$R2/progress/history/q3.md" "$R3/progress/history/q3.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R3" --milestone other --keep-last 2 --apply 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a rotation ran over a chunk whose entries are still in the log"
  printf '%s\n' "$out" | grep -E "rm '[^']*progress/history/q3\.md'" >/dev/null || cf "(c) no delete command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$R3/progress/history/other.md" ] || cf "(c) a duplicate chunk was written"
  # a file the tool did not write (a note, a README, a child index) has no chunk header: it is not a chunk and is left alone
  printf '# my notes\n' > "$R3/progress/history/NOTES.md"
  printf -- '---\ntitle: readme\n---\n\n## 2026-08-01 [Dev] e1\n' > "$R3/progress/history/README.md"
  rm -f "$R3/progress/history/q3.md"
  rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R3" --milestone other --keep-last 2 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -E 'NOTES\.md|README\.md' >/dev/null && cf "(e) a file with no chunk header was refused as a cut-off chunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$rc" -eq 0 ] || cf "(e) the dry run over a history directory holding notes failed (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE REMOVAL OF A CHUNK IS PRINTED ONLY WHERE THE LOG HOLDS THE WHOLE CHUNK.
# A rotation killed after the log's rename leaves a chunk that is the checkout's only copy of its entries. The next run judged it by its first heading line alone, so an entry kept
# under the same line had it print `rm` for that copy.
#   (same line) two entries under one heading line, the older one rotated: refused rotation-chunk-unindexed, with the index row and no `rm`;
#   (other order) every line of the chunk stands in the log, its body only above the heading: the same;
#   (scattered) the chunk's heading and its body both stand in the log, in order, under different entries: the same;
#   (second lost) a chunk of two entries, of which the log holds the first alone; (swapped) it holds both, in the other order: the same;
#   (rule spaced), (rule gone) the chunk's closing `---` was edited or lost, and an entry holds a `---` of its own: the log holds what follows that one, and nothing holds what stands above it: no `rm`;
#   (head edited) the log holds every entry, and the chunk's `source:` line was altered, which no comparison with the log reads: no `rm`;
#   (nul) a line of an entry holds a NUL byte and then text the log lacks, which an awk that ends a line at the NUL does not see: no `rm`;
#   (whole) CONTROL: the kill came before the log's rename, so the log holds the whole chunk: refused rotation-chunk-orphan, with the `rm`;
#   (apart) CONTROL: the same, where a --before cut took two entries with a kept one between them.
# An entry whose whole text opens a newer one is not that newer one. The older is rotated, the newer kept, and the chunk is the older one's only copy: no `rm`:
#   (opens heading) the older is a heading alone, the newer that heading with a body; (opens line) heading and first line, and the newer goes on; (opens gap) it goes on after a blank line;
#   (opens day), (opens session) it goes on with a dated line that the rotation counts into the entry it stands in: a `### ` under a dated `## `, a flat line of the session's own date.
#   (above log), (below log) the chunk's text stands in progress.md outside § Log alone, before the heading or in the section after: the same.
#   CONTROLS, the kill before the log's rename, so the `rm`: (last) the chunk's last entry is the file's last; (gaps) blank lines follow each entry and end the file; (tail) another section follows the
#   log; (crlf) the lines end in a carriage return; (flat) entries of one line; (twice) an older entry equal in full to a kept one is read as held, by decision: only a duplicate goes.
# =============================================================================
_ap_killed() {   # <row> <rotated|unrotated: the log the kill left> <the log's entries> <knife>… — a real rotation put back to the state of a kill, then the next run; sets AP_OUT, AP_ID. AP_ABOVE, where set, stands before § Log. AP_CHUNK_SED and AP_LOG_SED, where set, edit the chunk and the log after the kill; a byte 1 in the first is written as a NUL
  local row="$1" left="$2" R="$SB_TMP/apw-$1" rc=0; local h="$R/progress/history"
  mkdir -p "$h"
  printf '# idx\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n' > "$h/INDEX.md"; cp "$h/INDEX.md" "$R/index-before"
  printf '# progress.md\n\n%b## Log\n\n%b' "${AP_ABOVE:-}" "$3" > "$R/progress.md"; cp "$R/progress.md" "$R/log-before"
  shift 3
  AP_OUT="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone q3 "$@" --apply 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && [ -s "$h/q3.md" ]; } || _fixture_die "_ap_killed: ($row) the real rotation failed (exit $rc): $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)"
  cp "$R/index-before" "$h/INDEX.md"
  [ "$left" = rotated ] || cp "$R/log-before" "$R/progress.md"
  [ -z "${AP_CHUNK_SED:-}" ] || { sed "$AP_CHUNK_SED" "$h/q3.md" | tr '\001' '\000' > "$R/edited" && ! cmp -s "$R/edited" "$h/q3.md" && cat "$R/edited" > "$h/q3.md"; } || _fixture_die "_ap_killed: ($row) the edit of the chunk changed nothing"
  [ -z "${AP_LOG_SED:-}" ] || { sed "$AP_LOG_SED" "$R/progress.md" > "$R/edited" && ! cmp -s "$R/edited" "$R/progress.md" && cat "$R/edited" > "$R/progress.md"; } || _fixture_die "_ap_killed: ($row) the edit of the log changed nothing"
  AP_OUT="$( KIT_PROGRESS_DIR="$SB_TMP/apw-rec-$row" "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone later --keep-last 9 2>&1 )" || true
  AP_ID="$(cat "$SB_TMP/apw-rec-$row"/*.tsv 2>/dev/null | sed -n 's/.*refusal=\([a-z-]*\).*/\1/p' | sed -n 1p)"
}
_ap_rm() { printf '%s\n' "$AP_OUT" | sed -n -e "s/^.*[( ]\(rm .*'\).*$/\1/p" -e "s/^\(rm .*'\).*$/\1/p" | sed -n 1p; }   # the removal a refusal prints: from `rm ` to its closing quote
_ap_keeps() {   # <row> — the chunk is the only copy: the row to add, never the removal
  case "$(_ap_rm)" in ?*) cf "($1) the removal is printed for a chunk the log does not hold: $(printf '%s\n' "$AP_OUT" | grep '^Next:' | cut -c1-200)" ;; esac
  [ "$AP_ID" = rotation-chunk-unindexed ] || cf "($1) refused as [$AP_ID], want rotation-chunk-unindexed"
  case "$AP_OUT" in *'| [`q3.md`](q3.md) |'*) : ;; *) cf "($1) the index row to add is not printed" ;; esac
}
_ap_removes() {   # <row> — the log still holds every line: the chunk is a stray copy
  [ "$AP_ID" = rotation-chunk-orphan ] || cf "($1, control) refused as [$AP_ID], want rotation-chunk-orphan"
  case "$(_ap_rm)" in *"/progress/history/q3.md'") : ;; *"progress/history/q3.md'") : ;; *) cf "($1, control) the removal is not printed: $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)" ;; esac
}
case_archive_progress_prints_a_chunks_removal_only_where_the_log_holds_the_whole_chunk() {
  cf_reset
  local h='### 2026-08-01 [Dev] pickup' AP_OUT AP_ID AP_CHUNK_SED="" AP_ABOVE="" two row
  make_sandbox
  two="$h\nthe first body\n\n$h\nthe second body\n\n### 2026-08-03 [QA] review\npass\n"
  _ap_killed same-line rotated "$two" --keep-last 2; _ap_keeps "same line"
  _ap_killed other-order rotated "$h\nshared body\n\n### 2026-08-02 [QA] review\nshared body\n\n$h\nanother body\n" --keep-last 2; _ap_keeps "other order"
  _ap_killed scattered rotated "$h\nthe first body\n\n$h\nanother body\n\n### 2026-08-03 [QA] review\nthe first body\n" --keep-last 2; _ap_keeps scattered
  _ap_killed second-lost rotated "$h\nthe first body\n\n### 2026-08-02 [QA] review\npass\n\n$h\nthe first body\n\n### 2026-08-03 [PM] filed\nnew\n" --keep-last 2; _ap_keeps "second lost"
  _ap_killed swapped rotated "$h\nthe first body\n\n### 2026-08-02 [QA] review\npass\n\n### 2026-08-02 [QA] review\npass\n\n$h\nthe first body\n\n### 2026-08-03 [PM] filed\nnew\n" --keep-last 3; _ap_keeps swapped
  for row in "rule-spaced|6s/\$/ /" "rule-gone|6d"; do   # line 6 closes the chunk's own head
    AP_CHUNK_SED="${row#*|}"; row="${row%%|*}"
    _ap_killed "$row" rotated "$h\nonly the chunk holds this\n---\nshared tail\n\n### 2026-08-02 [QA] review\nshared tail\n\n### 2026-08-03 [PM] filed\nnew\n" --keep-last 2
    case "$(_ap_rm)" in ?*) cf "($row) the removal is printed, and nothing but the chunk holds what stands above the entry's own rule" ;; esac
    [ -n "$AP_ID" ] || cf "($row) the run is not refused: $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)"
  done
  AP_CHUNK_SED='s/^source: .*/source: only the chunk holds this/'; _ap_killed head-edited unrotated "$two" --keep-last 2; _ap_keeps "head edited"
  AP_CHUNK_SED=$'s/^the first body$/&\001only the chunk holds this/'; _ap_killed nul unrotated "$two" --keep-last 2; _ap_keeps nul
  AP_CHUNK_SED=""
  _ap_killed whole unrotated "$two" --keep-last 2; _ap_removes whole
  _ap_killed apart unrotated "$h\nold\n\n### 2026-08-05 [QA] review\nkept\n\n### 2026-08-02 [PM] filed\nold too\n" --before 2026-08-03; _ap_removes apart
  _ap_killed opens-heading rotated "$h\n\n$h\nbody two\n" --keep-last 1; _ap_keeps "opens heading"
  _ap_killed opens-line rotated "$h\n12 pass\n\n$h\n12 pass\n1 fails after the merge\n" --keep-last 1; _ap_keeps "opens line"
  _ap_killed opens-gap rotated "$h\n12 pass\n\n$h\n12 pass\n\nand 1 fails after the merge\n" --keep-last 1; _ap_keeps "opens gap"
  _ap_killed opens-day rotated "## 2026-08-01\nstarted\n\n## 2026-08-01\nstarted\n\n### 2026-08-01 [Dev] stopped\n" --keep-last 1; _ap_keeps "opens day"
  _ap_killed opens-session rotated "$h\n12 pass\n\n$h\n12 pass\n- 2026-08-01 1 fails after the merge\n" --keep-last 1; _ap_keeps "opens session"
  AP_ABOVE="$h\nthe first body\n\n"; _ap_killed above-log rotated "$h\nthe first body\n\n### 2026-08-03 [PM] filed\nnew\n" --keep-last 1; _ap_keeps "above log"; AP_ABOVE=""
  _ap_killed below-log rotated "$h\nthe first body\n\n### 2026-08-03 [PM] filed\nnew\n\n## Notes\n\n$h\nthe first body\n" --keep-last 1; _ap_keeps "below log"
  _ap_killed last unrotated "$two" --keep-last 0; _ap_removes last
  _ap_killed gaps unrotated "$h\nthe first body\n\n\n\n### 2026-08-03 [QA] review\npass\n\n\n" --keep-last 0; _ap_removes gaps
  _ap_killed tail unrotated "$h\nthe first body\n\n\n## Notes\n\nkept\n" --keep-last 0; _ap_removes tail
  _ap_killed crlf unrotated "$h\r\nthe first body\r\n\r\n### 2026-08-03 [QA] review\r\npass\r\n" --keep-last 1; _ap_removes crlf
  _ap_killed flat unrotated "- 2026-08-01 [Dev] pickup\n- 2026-08-02 [QA] review\n- 2026-08-03 [PM] filed\n" --keep-last 1; _ap_removes flat
  _ap_killed twice rotated "$h\n12 pass\n\n$h\n12 pass\n" --keep-last 1; _ap_removes twice
  finish "archive-progress.sh, after a rotation cut off between its writes, prints a chunk's removal only where § Log holds each of its entries whole, as one unbroken block that ends where the entry does, and the index row to add where it does not"
  teardown
}

# =============================================================================
# CASE — THE PRINTED REMOVAL OF A CHUNK, TYPED IN ANOTHER PROJECT'S FOLDER, REMOVES THAT CHUNK AND NOTHING ELSE.
# Two projects, in folders whose names hold a space, each rotated under one milestone name; the second one's rotation was killed before the log's rename. The next run is made from the first
# project's folder with --repo-root (relative), the `rm` it prints is typed there as it stands, and the run is repeated: every other file of both projects is as it was, that run ends 0, and the rotation runs again.
#   (plain) a name the first project has a finished chunk of; (apostrophe) a name with an apostrophe; (elsewhere) the `rm` is typed in a folder the relative --repo-root does not hold for.
# =============================================================================
_apt_run() { AP_OUT="$( cd "$SB_TMP/apt $1/one" && "$SB_WORK/scripts/archive-progress.sh" --repo-root "../project two" "${@:2}" 2>&1 )"; }   # <row> <argument>…, from the first project's folder
_apt_sums() { ( cd "$SB_TMP/apt $1" && find . -type f ! -path "./project two/progress/history/$2.md" -exec cksum {} + | sort ); }   # <row> <milestone> — every file but the stray chunk
case_archive_progress_prints_a_removal_that_works_from_another_projects_folder() {
  cf_reset
  local row name d h was cmd at AP_OUT
  make_sandbox
  for row in plain apostrophe elsewhere; do
    name=q3; [ "$row" != apostrophe ] || name="ming's"
    at="$SB_TMP/apt $row/one"; [ "$row" != elsewhere ] || at="$SB_TMP"
    for d in "$SB_TMP/apt $row/one" "$SB_TMP/apt $row/project two"; do
      h="$d/progress/history"; mkdir -p "$h"
      printf '# idx\n\n| Chunk | Covers | Entries | Rotated | Cut |\n|---|---|---|---|---|\n' > "$h/INDEX.md"
      printf '# progress.md\n\n## Log\n\n### 2026-08-01 [Dev] pickup in %s\nbody\n\n### 2026-08-02 [QA] review\npass\n' "${d##*/}" > "$d/progress.md"
      cp "$h/INDEX.md" "$SB_TMP/apt-index"; cp "$d/progress.md" "$SB_TMP/apt-log"
      "$SB_WORK/scripts/archive-progress.sh" --repo-root "$d" --milestone "$name" --keep-last 1 --apply >/dev/null 2>&1 && [ -s "$h/$name.md" ] || _fixture_die "${FUNCNAME[0]}: ($row) the rotation of ${d##*/} failed"
    done
    cat "$SB_TMP/apt-index" > "$h/INDEX.md"; cat "$SB_TMP/apt-log" > "$d/progress.md"   # the kill, in the second project
    was="$(_apt_sums "$row" "$name")"
    _apt_run "$row" --milestone later --keep-last 9 && _fixture_die "${FUNCNAME[0]}: ($row) a stray chunk is not refused"
    cmd="$(_ap_rm)"; [ -n "$cmd" ] || { cf "($row) no removal is printed: $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)"; continue; }
    ( cd "$at" && bash -c "$cmd" ) >/dev/null 2>&1 || cf "($row) the printed removal fails: $cmd"
    [ ! -e "$h/$name.md" ] || cf "($row) the printed removal [$cmd] leaves the stray chunk"
    [ "$(_apt_sums "$row" "$name")" = "$was" ] || cf "($row) the printed removal [$cmd] touches another file: $(ls "$SB_TMP/apt $row/one/progress/history" | tr '\n' ' ') is left in the project it was typed in"
    _apt_run "$row" --milestone later --keep-last 9 || cf "($row) after the printed removal the next run is refused: $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)"
    _apt_run "$row" --milestone "$name" --keep-last 1 --apply || cf "($row) after the printed removal the rotation cannot be made again: $(printf '%s' "$AP_OUT" | tr '\n' '|' | cut -c1-300)"
  done
  finish "archive-progress.sh prints a stray chunk's removal so that, typed as printed in another project's folder, it removes that chunk alone, with a space in the path and an apostrophe in the milestone's name, and the next run ends 0"
  teardown
}

# =============================================================================
# CASE — WHERE THE LOG DOES NOT HOLD THE WHOLE CHUNK, THE REFUSAL IS TRUE IN BOTH STATES AND GIVES THE ACT FOR EACH.
# Either the log was rewritten, so the chunk is the only copy, or it was not, and the log's own copy was edited after the kill. The run cannot tell them apart. The refusal says so by claiming neither,
# says what to compare (the chunk and progress.md), and gives both acts: the index row to add, and `delete the chunk` (in words: the `rm` is printed only where the log holds all of it).
# Each row then takes the act for its state and ends with every entry in one place and one index row:
#   (rewritten) the row is added; (edited) one word of the log's copy was changed: the chunk is deleted and the rotation run again. Where no deletion is spoken of, the one printed act is taken.
# =============================================================================
case_archive_progress_says_what_is_true_and_what_to_do_where_the_log_lacks_part_of_a_chunk() {
  cf_reset
  local log='### 2026-08-01 [Dev] pickup\nthe first body\n\n### 2026-08-02 [QA] review\npass\n\n### 2026-08-03 [PM] filed\nnew\n' AP_OUT AP_ID AP_LOG_SED="" row left R out rc n
  make_sandbox
  for row in rewritten edited; do
    left=rotated; [ "$row" = rewritten ] || { left=unrotated; AP_LOG_SED='s/^the first body$/the first draft/'; }
    _ap_killed "$row" "$left" "$log" --keep-last 2; _ap_keeps "$row"; R="$SB_TMP/apw-$row"
    case "$AP_OUT" in *"after it rewrote the log"*|*"The log is already rotated"*) cf "($row) the refusal claims that the log was rewritten, which it cannot know" ;; esac
    { printf '%s\n' "$AP_OUT" | grep -i 'compare' >/dev/null && printf '%s\n' "$AP_OUT" | grep -F 'progress.md' >/dev/null; } || cf "($row) the refusal does not say to compare the chunk with progress.md"
    case "$AP_OUT" in *"elete the chunk"*) : ;; *) cf "($row) the refusal does not say when to delete the chunk" ;; esac
    if [ "$row" = edited ] && printf '%s\n' "$AP_OUT" | grep -F 'elete the chunk' >/dev/null; then
      rm -f "$R/progress/history/q3.md"
      rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone q3 --keep-last 2 --apply 2>&1 )" || rc=$?
    else
      ROW="$(printf '%s\n' "$AP_OUT" | sed -n 's/^ *\(| \[`q3\.md`\].*\)/\1/p' | sed -n 1p)" awk '{ print } /^\|---/ && !d { print ENVIRON["ROW"]; d = 1 }' "$R/index-before" > "$R/progress/history/INDEX.md"
      rc=0; out="$( "$SB_WORK/scripts/archive-progress.sh" --repo-root "$R" --milestone later --keep-last 9 2>&1 )" || rc=$?
    fi
    [ "$rc" -eq 0 ] || cf "($row) after the act the run exits $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    n="$(cat "$R/progress.md" "$R"/progress/history/*.md | grep -c '^### ')"
    [ "$n" -eq 3 ] || cf "($row) after the act the three entries stand in $n places"
    n="$(grep -cF '(q3.md)' "$R/progress/history/INDEX.md")"
    [ "$n" -eq 1 ] || cf "($row) after the act the index names the chunk $n times"
  done
  finish "archive-progress.sh, where the log does not hold a whole unindexed chunk, claims neither that the log was rewritten nor that it was not, says what to compare and gives the act for each state, which leaves every entry in one place and one index row"
  teardown
}

# _tw_reap <pid> — waits at most 60 s for the op to end, then kills it; sets TW_RC to its status, or hung. A row whose op never ends
# (the ablated form: a push held for ever) fails on its own instead of hanging the run.
_tw_reap() {
  local p="$1" i rc=0
  for i in $(seq 1 60); do kill -0 "$p" 2>/dev/null || break; sleep 1; done
  if kill -0 "$p" 2>/dev/null; then kill -KILL "$p" 2>/dev/null; wait "$p" 2>/dev/null; TW_RC=hung; return 0; fi
  wait "$p" 2>/dev/null; rc=$?
  TW_RC="$rc"
}

# =============================================================================
# CASE — A TERM TO THE OP'S OWN PID WAITS FOR THE GIT COMMAND IT IS RUNNING BEFORE THE LOCK IS RELEASED.
# bash runs a trap after its foreground command, so the signal is answered once the git command has returned:
# (push) a pre-receive hook holds the push for six seconds; TERM goes to the op's pid alone. Two seconds later the
#   op is alive and holds the lock; after it ends (143) the push has landed and the lock is gone.
# (rebase) the push is rejected because the trunk moved; the retry's rebase is held by a pre-rebase hook; TERM goes
#   to the op's pid alone. The lock is held until the rebase has finished, the worktree is not left mid-rebase,
#   and the rebased commit sits on the trunk's new tip.
# =============================================================================
case_a_term_to_the_ops_pid_waits_for_its_push_and_its_rebase_before_the_lock_goes() {
  cf_reset
  local L="a board op sent TERM to its own pid keeps the lock until the push or the retry's rebase it is running has returned, leaves no rebase in progress, and then exits 143"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-876" id2="$SB_PREFIX-877" out rc=0 pid i hold="$SB_TMP/in-hook3" lock="$SB_WORK/.kanban-wt.lock" other="$SB_TMP/other"
  seed_issue todo "$id" termwait chore "A card whose op is terminated while its push is held"
  seed_issue todo "$id2" termrebase chore "A card whose op is terminated during its retry's rebase"
  publish_sandbox
  # (push)
  printf '#!/bin/sh\ntouch "%s"\nsleep 6\nexit 0\n' "$hold" > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "waited for its push" ) > "$SB_TMP/term3.out" 2>&1 &
  pid=$!
  for i in $(seq 1 60); do [ -e "$hold" ] && break; sleep 1; done
  [ -e "$hold" ] || cf "(prereq, push) the push never reached the hook: $(tr '\n' '|' < "$SB_TMP/term3.out" | cut -c1-200)"
  kill -TERM "$pid" 2>/dev/null
  sleep 2
  kill -0 "$pid" 2>/dev/null || cf "(push) the op ended while its push was still held by the hook"
  [ -d "$lock" ] || cf "(push) the lock was released while the push was still in flight"
  _tw_reap "$pid"; rc="$TW_RC"
  [ "$rc" = 143 ] || cf "(push) the op ended with status $rc, not 143"
  [ ! -d "$lock" ] || cf "(push) the lock is still there after the op ended"
  git -C "$SB_ORIGIN" log --format=%s -3 "$SB_TRUNK" 2>/dev/null | grep -F 'waited for its push' >/dev/null || cf "(push) the push had not landed by the time the lock was released"
  rm -f "$SB_ORIGIN/hooks/pre-receive"
  # (rebase): the first push is held until the trunk has moved, then rejected; the retry's rebase is held too
  local gate="$SB_TMP/gate" go="$SB_TMP/go" rbhold="$SB_TMP/in-rebase"
  printf '#!/bin/sh\nif mkdir "%s" 2>/dev/null; then touch "%s"; n=0; while [ ! -e "%s" ] && [ $n -lt 60 ]; do sleep 1; n=$((n+1)); done; echo "rejected (fetch first): a stand-in for a lost race" >&2; exit 1; fi\nexit 0\n' "$gate" "$hold.2" "$go" > "$SB_ORIGIN/hooks/pre-receive"
  chmod +x "$SB_ORIGIN/hooks/pre-receive"
  printf '#!/bin/sh\nif mkdir "%s.d" 2>/dev/null; then touch "%s"; sleep 6; fi\nexit 0\n' "$rbhold" "$rbhold" > "$SB_WORK/scripts/githooks/pre-rebase"; chmod +x "$SB_WORK/scripts/githooks/pre-rebase"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK ./scripts/move-issue.sh "$id2" in_progress --role Dev --note "rebased then ended" ) > "$SB_TMP/term4.out" 2>&1 &
  pid=$!
  for i in $(seq 1 60); do [ -e "$hold.2" ] && break; sleep 1; done
  [ -e "$hold.2" ] || cf "(prereq, rebase) the push never reached the hook: $(tr '\n' '|' < "$SB_TMP/term4.out" | cut -c1-200)"
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
  printf 'moved\n' > "$other/OTHER-LANE.txt"
  git -C "$other" add OTHER-LANE.txt >/dev/null 2>&1
  git -C "$other" -c user.email=o@kit.invalid -c user.name=other -c commit.gpgsign=false commit -q -m "[PM] another lane moves the trunk" >/dev/null 2>&1
  git -C "$other" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || cf "(prereq, rebase) the second clone could not move the trunk"
  touch "$go"
  for i in $(seq 1 60); do [ -e "$rbhold" ] && break; sleep 1; done
  [ -e "$rbhold" ] || cf "(prereq, rebase) the retry never reached its rebase: $(tr '\n' '|' < "$SB_TMP/term4.out" | cut -c1-300)"
  kill -TERM "$pid" 2>/dev/null
  sleep 2
  kill -0 "$pid" 2>/dev/null || cf "(rebase) the op ended while its rebase was still held"
  [ -d "$lock" ] || cf "(rebase) the lock was released while the rebase was still running"
  _tw_reap "$pid"; rc="$TW_RC"
  [ "$rc" = 143 ] || cf "(rebase) the op ended with status $rc, not 143"
  [ ! -d "$lock" ] || cf "(rebase) the lock is still there after the op ended"
  [ ! -d "$(git -C "$SB_WORK/.kanban-wt" rev-parse --git-path rebase-merge 2>/dev/null)" ] || cf "(rebase) the kanban worktree is left mid-rebase"
  [ ! -d "$(git -C "$SB_WORK/.kanban-wt" rev-parse --git-path rebase-apply 2>/dev/null)" ] || cf "(rebase) the kanban worktree is left mid-rebase (apply)"
  git -C "$SB_WORK/.kanban-wt" log --format=%s -3 2>/dev/null | grep -F 'another lane moves the trunk' >/dev/null || cf "(rebase) the op's commit was not rebased onto the trunk's new tip: $(git -C "$SB_WORK/.kanban-wt" log --format=%s -3 2>/dev/null | tr '\n' '|')"
  rm -f "$SB_ORIGIN/hooks/pre-receive" "$SB_WORK/scripts/githooks/pre-rebase"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A KANBAN LOCK WHOSE HOLDER IS A ZOMBIE IS REAPED.
# A holder that has exited and that its parent has not reaped (a container started without an init) still
# answers kill -0 and ps -p; ps -o stat= names it with a Z. The next op on the same host reaps the lock and
# moves the card; read as alive, the holder would make it wait KWT_LOCK_WAIT and refuse kanban-lock-held.
# The control runs the library's own probe, taken from the sandbox's copy, on a live holder (held) and a
# reaped one (abandoned).
# =============================================================================
case_a_kanban_lock_held_by_a_zombie_is_reaped() {
  cf_reset
  local L="a kanban lock whose holder on this host is a zombie is reaped by the next op, which moves the card; the same probe reads a live holder as holding the lock and a reaped one as gone"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  [ -n "$(ps_stat "$$")" ] || { skp "$L" "ps -o stat= names no state on this machine, so a zombie cannot be told"; return; }
  make_sandbox
  local id="$SB_PREFIX-892" out rc=0 lock="$SB_WORK/.kanban-wt.lock" lib="$SB_WORK/scripts/lib/kanban-worktree.sh" fn pid ans st
  seed_issue todo "$id" zombie chore "A card moved past a zombie's lock"
  publish_sandbox
  if ! zombie_start; then
    st="$(ps_stat "${ZOMBIE_PID:-x}")"; zombie_stop; teardown
    _fixture_die "case_a_kanban_lock_held_by_a_zombie_is_reaped: no zombie within five seconds (pid '$ZOMBIE_PID', ps says '$st')."
  fi
  mkdir "$lock" && printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=%s\n' "$ZOMBIE_PID" "$(date +%s)" "$(hostname 2>/dev/null || echo '?')" "$ZOMBIE_PID.zombie" > "$lock/info" \
    || { zombie_stop; teardown; _fixture_die "case_a_kanban_lock_held_by_a_zombie_is_reaped: could not plant the lock at $lock."; }
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "moved past a zombie's lock" 2>&1 )" || rc=$?
  st="$(ps_stat "$ZOMBIE_PID")"
  case "$st" in Z*) ;; *) cf "(instrument) the holder was no longer a zombie when the op ended (ps says '$st'), so the rows below prove nothing" ;; esac
  zombie_stop
  [ "$rc" -eq 0 ] || cf "the op did not move the card past a zombie's lock (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'looked abandoned' >/dev/null || cf "the op did not say it reaped the lock: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'looked abandoned' | grep -F 'kanban-sync-unpushed' | grep -F 're-run once first' >/dev/null \
    || cf "the reap line does not say a refusal may follow and to re-run once first: $(printf '%s' "$out" | grep -F 'looked abandoned' | cut -c1-300)"
  origin_has_path "progress/in_progress/$id-zombie.md" || cf "the card did not reach in_progress/ on the trunk"
  [ ! -e "$lock" ] || cf "the lock is still there after the op ended"
  # The control: the same probe on a live holder and on a reaped one.
  fn="$(sed -n '/^kwt__lock_abandoned() {$/,/^}$/p' "$lib")"
  [[ "$fn" == *'kill -0'* ]] \
    || { teardown; _fixture_die "case_a_kanban_lock_held_by_a_zombie_is_reaped: no kwt__lock_abandoned() with a kill -0 probe in $lib."; }
  mkdir -p "$lock"
  sleep 60 & pid=$!
  printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=live\n' "$pid" "$(date +%s)" "$(hostname 2>/dev/null || echo '?')" > "$lock/info"
  ans="$( eval "$fn"; KWT_LOCK="$lock"; KWT_LOCK_STALE=120; kwt__lock_abandoned 2>&1 )"
  [ -z "$ans" ] || cf "(control) the probe read a live holder as abandoned: '$ans'"
  kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  ans="$( eval "$fn"; KWT_LOCK="$lock"; KWT_LOCK_STALE=120; kwt__lock_abandoned 2>&1 )"
  [ "$ans" = yes ] || cf "(control) the probe did not read a reaped holder as abandoned: '$ans'"
  rm -rf "$lock"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh CUT OFF AFTER A PUSHED SELF-CHECK MOVE, BEFORE THE CHECKOUT CAUGHT UP: the trunk holds commits the
# checkout does not. The re-run refuses as lived and its Next must name every commit the run made on the trunk, newest
# included, and bring the checkout up to the trunk first; run as printed, the commands let the re-run complete.
# =============================================================================
case_kit_init_cut_off_before_the_checkout_caught_up_names_the_trunks_commits() {
  cf_reset
  local L="kit-init.sh, over a run whose newest commits are on the trunk but not in the checkout, prints a Next that brings the checkout to the trunk and names every commit the run made there, and, run as printed, lets the re-run complete"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmds sha mine
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  # The trunk keeps the whole run; the checkout is two commits behind it, as when the run was cut off before its fast-forward.
  mine="$(git -C "$SB_WORK" log --format='%h %s' "origin/$SB_TRUNK" | grep -E '^[0-9a-f]+ \[[^]]*\] (kit-init: initialize the kit — prefix [^ ]+, trunk [^ ]+|kit-init self-check: (mint scratch card [^ ]+|commit-msg hook accepts a role-tagged subject|remove the scratch card — the board is yours, empty)|[^ ]+ → [a-z_]+: kit-init self-check → [a-z_]+)$' | cut -d' ' -f1)"
  git -C "$SB_WORK" reset -q --hard HEAD~2 || cf "(prereq) could not set the checkout back"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" != "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" ] || cf "(prereq) the checkout is not behind the trunk"
  [ -n "$(ls "$SB_WORK/progress/dev_complete" 2>/dev/null | grep -v '^\.')" ] || cf "(prereq) no scratch card in dev_complete, so the window is not the one under test"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "the re-run did not refuse over a lived board"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmds="$(printf '%s\n' "$out" | sed -n -E 's/^ *(([A-Z_]+=[A-Za-z]+ )?git .*)$/\1/p')"
  if [ -z "$cmds" ]; then cf "the refusal prints no git command on a line of its own: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; finish "$L"; teardown; return; fi
  for sha in $mine; do
    printf '%s\n' "$cmds" | grep -F "$sha" >/dev/null || cf "the printed commands omit kit-init's commit $sha, which is on the trunk"
  done
  ( cd "$SB_WORK" && bash -c "$cmds" ) >/dev/null 2>&1 || cf "a printed command failed: $cmds"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "after the printed commands the re-run did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE ALREADY-LIVED NEXT OFF THE TRUNK, AND OVER A DIVERGED CHECKOUT.
# The checkout is two commits behind a trunk that holds a whole kit-init run.
# (branch) on another branch, and on a detached HEAD, the Next prints no `git merge`: pasting it would move that branch.
# (diverged) after one unrelated commit on the stale trunk checkout, the Next prints no `git merge` either, says to
#   `git pull --rebase` the remote's trunk and run kit-init again, and prints no step of the undo.
# =============================================================================
case_kit_init_lived_refusal_off_the_trunk_and_on_a_diverged_checkout_prints_no_merge() {
  cf_reset
  local L="kit-init.sh, over a lived checkout behind the trunk that is on another branch, on a detached HEAD or diverged from the trunk, prints no git merge line; a diverged one says to pull --rebase first and prints no step of the undo"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmds
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  git -C "$SB_WORK" reset -q --hard HEAD~2 || cf "(prereq) could not set the checkout back"
  # (branch) another branch, then a detached HEAD
  git -C "$SB_WORK" checkout -q -b side-branch || cf "(prereq) could not leave the trunk"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(branch) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'git merge' >/dev/null && cf "(branch) the Next prints a git merge line on a checkout that is not on the trunk"
  git -C "$SB_WORK" checkout -q --detach || cf "(prereq) could not detach"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(detached) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'git merge' >/dev/null && cf "(detached) the Next prints a git merge line on a detached HEAD"
  # (diverged) back on the trunk, one commit of its own that the trunk does not have
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" || cf "(prereq) could not return to the trunk"
  printf 'x\n' > "$SB_WORK/unrelated.txt"
  git -C "$SB_WORK" add unrelated.txt
  ( cd "$SB_WORK" && MSG_OK=1 git commit -q -m "[Dev] an unrelated change on the stale checkout" ) >/dev/null 2>&1 || cf "(prereq) could not commit the unrelated file"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(diverged) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'git merge' >/dev/null && cf "(diverged) the Next prints a git merge line over a diverged checkout"
  cmds="$(printf '%s\n' "$out" | sed -n -E 's/^ *(([A-Z_]+=[A-Za-z]+ )?git .*)$/\1/p')"
  printf '%s\n' "$cmds" | grep -E 'git (revert|commit|push|checkout) ?' >/dev/null && cf "(diverged) the Next prints a step of the undo before the checkout is up to date: $(printf '%s\n' "$cmds" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$cmds" | grep -F "git pull --rebase origin $SB_TRUNK" >/dev/null || cf "(diverged) the Next does not say to git pull --rebase origin $SB_TRUNK: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh KILLED AFTER THE REMOTE ACCEPTED A SELF-CHECK PUSH AND BEFORE THE CLIENT WROTE ITS TRACKING REF: the
# remote holds the whole run, and the checkout AND refs/remotes/origin/<trunk> are both still at the commit before the
# newest ones. The refusal's list must name the remote's own tip and the commands it prints must end in a push the remote
# accepts (the earlier case sets the checkout back behind a ref that already moved; here the ref itself is stale).
# =============================================================================
case_kit_init_lived_refusal_names_the_remotes_tip_when_the_tracking_ref_is_stale() {
  cf_reset
  local L="kit-init.sh, over a lived repository whose remote-tracking trunk is behind the remote's own trunk (a push the remote accepted and the client never recorded), prints a Next that names every commit the run made on the remote, and, run as printed, ends in a push the remote accepts"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmds sha mine remote_tip
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  remote_tip="$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")"
  mine="$(git -C "$SB_ORIGIN" log --format='%h %s' "$SB_TRUNK" | grep -E '^[0-9a-f]+ \[[^]]*\] (kit-init: initialize the kit — prefix [^ ]+, trunk [^ ]+|kit-init self-check: (mint scratch card [^ ]+|commit-msg hook accepts a role-tagged subject|remove the scratch card — the board is yours, empty)|[^ ]+ → [a-z_]+: kit-init self-check → [a-z_]+)$' | cut -d' ' -f1)"
  # The killed push: the remote keeps the move, the client's ref and checkout stay where they were two commits earlier.
  git -C "$SB_WORK" reset -q --hard HEAD~2 || cf "(prereq) could not set the checkout back"
  git -C "$SB_WORK" update-ref "refs/remotes/origin/$SB_TRUNK" HEAD || cf "(prereq) could not set the tracking ref back"
  [ "$(git -C "$SB_WORK" rev-parse "refs/remotes/origin/$SB_TRUNK")" != "$remote_tip" ] || cf "(prereq) the tracking ref is not behind the remote"
  [ "$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")" = "$remote_tip" ] || cf "(prereq) the remote's trunk moved"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "the re-run did not refuse over a lived board"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmds="$(printf '%s\n' "$out" | sed -n -E 's/^ *(([A-Z_]+=[A-Za-z]+ )?git .*)$/\1/p')"
  if [ -z "$cmds" ]; then cf "the refusal prints no git command on a line of its own: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; finish "$L"; teardown; return; fi
  for sha in $mine; do
    printf '%s\n' "$cmds" | grep -F "$sha" >/dev/null || cf "the printed commands omit kit-init's commit $sha, which is on the remote"
  done
  ( cd "$SB_WORK" && bash -c "$cmds" ) >/dev/null 2>&1 || cf "a printed command failed (the push the remote rejects ends the list): $cmds"
  [ "$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")" != "$remote_tip" ] || cf "the remote's trunk did not move: the printed undo was not pushed"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "after the printed commands the re-run did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE REMOTE HOLDS A COMMIT THIS REPOSITORY NEVER FETCHED (another clone's push). The list read here is short and its
# push would be rejected, so the refusal's Next is the fetch and a re-run for the full list, with no revert or push line;
# the fetch it prints names its refspec (the remote below has none for the trunk, which would write FETCH_HEAD only),
# and after it the re-run's own Next completes.
# =============================================================================
case_kit_init_lived_refusal_says_to_fetch_when_the_remotes_tip_is_not_in_the_repository() {
  cf_reset
  local L="kit-init.sh, over a lived repository whose remote trunk holds a commit this repository does not have, prints a Next that is a fetch (with its refspec) and a re-run, and no revert or push; after the fetch the re-run's Next, run as printed, ends in a push the remote accepts"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmds other="$SB_TMP/other" fetchline
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1 || cf "(prereq) could not clone the remote"
  printf 'x\n' > "$other/from-elsewhere.txt"
  git -C "$other" add from-elsewhere.txt
  git -C "$other" -c core.hooksPath=/dev/null -c user.name=other -c user.email=other@example.invalid commit -q -m "[Dev] a push from another clone" >/dev/null 2>&1 || cf "(prereq) could not commit in the other clone"
  git -C "$other" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || cf "(prereq) the other clone could not push"
  git -C "$SB_WORK" config --unset-all remote.origin.fetch >/dev/null 2>&1
  if git -C "$SB_WORK" cat-file -e "$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")^{commit}" 2>/dev/null; then cf "(prereq) the remote's tip is already in the repository"; fi
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] || cf "the re-run did not refuse over a lived board"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  fetchline="git fetch origin +refs/heads/$SB_TRUNK:refs/remotes/origin/$SB_TRUNK"
  printf '%s\n' "$out" | grep -F "$fetchline" >/dev/null || cf "the Next does not print the fetch with its refspec ($fetchline): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  printf '%s\n' "$out" | grep -E 'git (revert|push)' >/dev/null && cf "the Next prints a revert or a push over a list it knows is short"
  printf '%s\n' "$out" | grep -F 'If kit-init ran in this repository' >/dev/null || cf "the Next states a short list as fact, though kit-init may never have run here: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  ( cd "$SB_WORK" && bash -c "$fetchline" ) >/dev/null 2>&1 || cf "the printed fetch failed"
  [ "$(git -C "$SB_WORK" rev-parse "refs/remotes/origin/$SB_TRUNK")" = "$(git -C "$SB_ORIGIN" rev-parse "refs/heads/$SB_TRUNK")" ] || cf "the printed fetch did not move the tracking ref"
  git -C "$SB_WORK" config --add remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"   # the refspec the rest of the run expects
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "after the fetch the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmds="$(printf '%s\n' "$out" | sed -n -E 's/^ *(([A-Z_]+=[A-Za-z]+ )?git .*)$/\1/p')"
  printf '%s\n' "$cmds" | grep -F 'git revert --no-commit' >/dev/null || cf "after the fetch the Next prints no revert: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  ( cd "$SB_WORK" && bash -c "$cmds" ) >/dev/null 2>&1 || cf "a printed command failed after the fetch: $cmds"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "after the printed commands the re-run did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE LIVED REFUSAL'S ASK OF THE REMOTE IS ON THE TRUNK CHECKOUT ONLY AND CANNOT PROMPT. The remote is an ssh URL and
# `ssh` on PATH is a stand-in that records its arguments and fails. (branch) on another branch the refusal does not ask the
# remote for the trunk at all. (trunk) on the trunk it asks, with BatchMode=yes and a ConnectTimeout, and still refuses
# from the tracking ref. (own) with GIT_SSH_COMMAND set the person's command is used as it is, no option added.
# =============================================================================
case_kit_init_lived_refusal_asks_the_remote_only_on_the_trunk_and_never_prompts() {
  cf_reset
  local L="kit-init.sh's lived refusal asks the remote for its trunk only on the trunk checkout, over ssh with BatchMode=yes and a ConnectTimeout unless the person set their own ssh command, which it leaves alone; unreachable, it still refuses"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc log="$SB_TMP/ssh.log" bin="$SB_TMP/fakebin" mine base arm n
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(prereq) kit-init did not complete (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  mkdir -p "$bin"
  printf '#!/bin/sh\necho "ssh $*" >> "%s"\nexit 1\n' "$log" > "$bin/ssh"; chmod +x "$bin/ssh"
  git -C "$SB_WORK" remote set-url origin "ssh://nohost.invalid/repo.git" || cf "(prereq) could not point origin at an ssh url"
  # (branch)
  git -C "$SB_WORK" checkout -q -b side-branch || cf "(prereq) could not leave the trunk"
  : > "$log"
  rc=0; out="$(PATH="$bin:$PATH" env -u GIT_SSH_COMMAND -u GIT_SSH "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(branch) the re-run did not refuse as lived: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # The preflight's own ask of the remote (its HEAD) runs bare; only this ask carries BatchMode.
  ! grep -F "BatchMode" "$log" >/dev/null 2>&1 || cf "(branch) the refusal asked the remote for the trunk off the trunk: $(tr '\n' '|' < "$log" | cut -c1-300)"
  base="$(grep -c 'git-upload-pack' "$log" 2>/dev/null || true)"   # the preflight's own ask alone: the refusal's ask is the one more
  # (trunk)
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" || cf "(prereq) could not return to the trunk"
  : > "$log"
  rc=0; out="$(PATH="$bin:$PATH" env -u GIT_SSH_COMMAND -u GIT_SSH "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "(trunk) an unreachable remote stopped the refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  mine="$(grep -F "git-upload-pack" "$log" 2>/dev/null | grep -F "BatchMode" || true)"
  [ -n "$mine" ] || cf "(trunk) the refusal did not ask the remote for the trunk with BatchMode: $(tr '\n' '|' < "$log" | cut -c1-300)"
  printf '%s\n' "$mine" | grep -F 'BatchMode=yes' >/dev/null || cf "(trunk) the ask is not non-interactive: $(printf '%s' "$mine" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$mine" | grep -F 'ConnectTimeout=' >/dev/null || cf "(trunk) the ask has no connect timeout: $(printf '%s' "$mine" | tr '\n' '|' | cut -c1-300)"
  # (own)
  printf '#!/bin/sh\necho "own $*" >> "%s"\nexit 1\n' "$log" > "$bin/own-ssh"; chmod +x "$bin/own-ssh"
  : > "$log"
  rc=0; out="$(GIT_SSH_COMMAND="$bin/own-ssh" "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  mine="$(grep -F "git-upload-pack" "$log" 2>/dev/null || true)"
  printf '%s\n' "$mine" | grep -F 'own ' >/dev/null || cf "(own) the person's GIT_SSH_COMMAND was not used: $(tr '\n' '|' < "$log" | cut -c1-300)"
  ! printf '%s\n' "$mine" | grep -F 'BatchMode' >/dev/null || cf "(own) an option was added to the person's own ssh command"
  # The setup's own ask logs the same line through the same command, so "used" alone cannot tell that the refusal ASKED: it adds one more.
  n="$(printf '%s\n' "$mine" | grep -c 'own ' || true)"
  [ "$n" -eq $((base + 1)) ] || cf "(own) the refusal's own ask did not run through the person's command: $n upload-pack line(s), want $((base + 1))"
  # (own, GIT_SSH) and (own, core.sshCommand): the other two ways a person names the ssh command, each left alone and each used.
  for arm in GIT_SSH core.sshCommand; do
    : > "$log"
    case "$arm" in
      GIT_SSH) rc=0; out="$(env -u GIT_SSH_COMMAND GIT_SSH="$bin/own-ssh" "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$? ;;
      *) git -C "$SB_WORK" config core.sshCommand "$bin/own-ssh"
         rc=0; out="$(env -u GIT_SSH_COMMAND -u GIT_SSH "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
         git -C "$SB_WORK" config --unset core.sshCommand ;;
    esac
    mine="$(grep -F "git-upload-pack" "$log" 2>/dev/null || true)"
    printf '%s\n' "$mine" | grep -F 'own ' >/dev/null || cf "(own, $arm) the person's command was not used: $(tr '\n' '|' < "$log" | cut -c1-300)"
    ! printf '%s\n' "$mine" | grep -F 'BatchMode' >/dev/null || cf "(own, $arm) an option was added to the person's own ssh command"
    n="$(printf '%s\n' "$mine" | grep -c 'own ' || true)"
    [ "$n" -eq $((base + 1)) ] || cf "(own, $arm) the refusal's own ask did not run through the person's command: $n upload-pack line(s), want $((base + 1))"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REBASE A PERSON STARTED BY HAND IN THE BOARD WORKTREE SURVIVES THE OP'S ENDING.
# The op holds the lock with its push held at the hook; a person opens a rebase over an older commit (one the op did
# not make) and stops it with `edit`; TERM goes to the op's pid alone. The exit aborts only a rebase of the op's own
# commit, so the person's rebase is still open afterwards, and the op still exits 143 with the lock gone.
# =============================================================================
case_a_rebase_started_by_hand_in_the_board_worktree_survives_the_ops_exit() {
  cf_reset
  local L="a board op sent TERM to its own pid leaves a rebase a person opened by hand over another commit in the board worktree open, ends 143 and releases the lock"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-964" rc=0 pid i hold="$SB_TMP/in-hook6" lock="$SB_WORK/.kanban-wt.lock" wt="$SB_WORK/.kanban-wt" rmd rad
  seed_issue todo "$id" handrebase chore "A card whose op ends while a person rebases by hand in the board worktree"
  publish_sandbox
  printf '#!/bin/sh\ntouch "%s"\nsleep 6\nexit 0\n' "$hold" > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "ended over a hand rebase" ) > "$SB_TMP/term6.out" 2>&1 &
  pid=$!
  for i in $(seq 1 60); do [ -e "$hold" ] && break; sleep 1; done
  [ -e "$hold" ] || cf "(prereq) the push never reached the hook: $(tr '\n' '|' < "$SB_TMP/term6.out" | cut -c1-200)"
  # the person's rebase: over the commit before the op's, stopped by `edit`
  git -C "$wt" checkout -q --detach HEAD~1 >/dev/null 2>&1 || cf "(prereq) the board worktree could not be moved to the commit before the op's"
  GIT_SEQUENCE_EDITOR='sed -i.bak s/^pick/edit/' git -C "$wt" -c user.email=p@kit.invalid -c user.name=person -c commit.gpgsign=false rebase -q -i --root > "$SB_TMP/handrebase.out" 2>&1 || true
  rmd="$(git -C "$wt" rev-parse --absolute-git-dir 2>/dev/null)"; rad="$rmd/rebase-apply"; rmd="$rmd/rebase-merge"
  { [ -d "$rmd" ] || [ -d "$rad" ]; } || cf "(prereq) the hand rebase did not stop open: $(tr '\n' '|' < "$SB_TMP/handrebase.out" | cut -c1-300)"
  kill -TERM "$pid" 2>/dev/null
  _tw_reap "$pid"; rc="$TW_RC"
  [ "$rc" = 143 ] || cf "the op ended with status $rc, not 143"
  [ ! -d "$lock" ] || cf "the lock is still there after the op ended"
  { [ -d "$rmd" ] || [ -d "$rad" ]; } || cf "the rebase the person started by hand was aborted at the op's exit"
  rm -f "$SB_ORIGIN/hooks/pre-receive"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SIGNAL DURING A REBASE THAT CONFLICTS LEAVES NO REBASE IN PROGRESS, AND SAYS NOTHING FALSE.
# The first push is rejected because another clone moved the same card to another column, so the retry's rebase hits a
# rename conflict; a pre-rebase hook holds it. TERM goes to the op's pid alone. The op waits for the rebase to stop, then
# ends 143 with the lock gone. In each variant the exit text hedges ("may or may not") and never says the remote already
# holds the commit:
# (abort) the worktree is not left in `rebase-merge` or `rebase-apply`, so the fetch-and-rebase it prints can run.
# (stuck) the abort cannot run (a `git` that fails it): HEAD is then the remote's tip, which holds no commit of the op's.
# (second) a second TERM arrives while the exit is aborting the rebase: it is ignored, the hedge is printed and the lock goes.
# =============================================================================
case_a_signal_during_a_conflicting_rebase_leaves_no_rebase_in_progress() {
  cf_reset
  local L="a board op sent TERM to its own pid while the retry's rebase conflicts ends 143 with the lock gone, the worktree not mid-rebase, the hedge printed and no false claim that the remote holds the commit; a failed abort and a second TERM change none of that but the rebase state"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local v rc pid i out id="$SB_PREFIX-878" real
  for v in abort stuck second; do
    make_sandbox
    local hold="$SB_TMP/in-hook5" lock="$SB_WORK/.kanban-wt.lock" other="$SB_TMP/other2" wt="$SB_WORK/.kanban-wt" f
    local gate="$SB_TMP/gate2" go="$SB_TMP/go2" rbhold="$SB_TMP/in-rebase2" shim="$SB_TMP/shim5" abhit="$SB_TMP/abort-hit"
    seed_issue todo "$id" conflictrb chore "A card whose op is terminated while its rebase conflicts"
    publish_sandbox
    printf '#!/bin/sh\nif mkdir "%s" 2>/dev/null; then touch "%s"; n=0; while [ ! -e "%s" ] && [ $n -lt 60 ]; do sleep 1; n=$((n+1)); done; echo "rejected (fetch first): a stand-in for a lost race" >&2; exit 1; fi\nexit 0\n' "$gate" "$hold" "$go" > "$SB_ORIGIN/hooks/pre-receive"
    chmod +x "$SB_ORIGIN/hooks/pre-receive"
    printf '#!/bin/sh\nif mkdir "%s.d" 2>/dev/null; then touch "%s"; sleep 6; fi\nexit 0\n' "$rbhold" "$rbhold" > "$SB_WORK/scripts/githooks/pre-rebase"; chmod +x "$SB_WORK/scripts/githooks/pre-rebase"
    real="$(command -v git)"; mkdir -p "$shim"
    case "$v" in
      stuck)  printf '#!/bin/sh\ncase "$*" in *" rebase --abort"*) exit 1 ;; esac\nexec %s "$@"\n' "$real" > "$shim/git" ;;
      second) printf '#!/bin/sh\ncase "$*" in *" rebase --abort"*) touch "%s"; sleep 4 ;; esac\nexec %s "$@"\n' "$abhit" "$real" > "$shim/git" ;;
      *)      printf '#!/bin/sh\nexec %s "$@"\n' "$real" > "$shim/git" ;;
    esac
    chmod +x "$shim/git"
    ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MSG_OK PATH="$shim:$PATH" ./scripts/move-issue.sh "$id" in_progress --role Dev --note "conflicting rebase" ) > "$SB_TMP/term5.out" 2>&1 &
    pid=$!
    for i in $(seq 1 60); do [ -e "$hold" ] && break; sleep 1; done
    [ -e "$hold" ] || cf "($v, prereq) the push never reached the hook: $(tr '\n' '|' < "$SB_TMP/term5.out" | cut -c1-200)"
    git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
    f="$(ls "$other/progress/todo" | grep -F "$id" | head -1)"
    mkdir -p "$other/progress/blocked"
    git -C "$other" mv "progress/todo/$f" "progress/blocked/$f" >/dev/null 2>&1 || cf "($v, prereq) the second clone could not move the card"
    git -C "$other" -c user.email=o@kit.invalid -c user.name=other -c commit.gpgsign=false commit -q -m "[PM] another lane blocks the card" >/dev/null 2>&1
    git -C "$other" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || cf "($v, prereq) the second clone could not move the trunk"
    touch "$go"
    for i in $(seq 1 60); do [ -e "$rbhold" ] && break; sleep 1; done
    [ -e "$rbhold" ] || cf "($v, prereq) the retry never reached its rebase: $(tr '\n' '|' < "$SB_TMP/term5.out" | cut -c1-300)"
    kill -TERM "$pid" 2>/dev/null
    if [ "$v" = second ]; then
      for i in $(seq 1 60); do [ -e "$abhit" ] && break; sleep 1; done
      [ -e "$abhit" ] || cf "(second, prereq) the exit never reached its abort"
      kill -TERM "$pid" 2>/dev/null
    fi
    _tw_reap "$pid"; rc="$TW_RC"
    out="$(cat "$SB_TMP/term5.out")"
    [ "$rc" = 143 ] || cf "($v) the op ended with status $rc, not 143"
    [ ! -d "$lock" ] || cf "($v) the lock is still there after the op ended"
    printf '%s\n' "$out" | grep -F 'as this clone last saw it' >/dev/null && cf "($v) the exit text says the tracking ref holds the commit, which it does not: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    printf '%s\n' "$out" | grep -F 'may or may not' >/dev/null || cf "($v) the exit text does not hedge: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    if [ "$v" != stuck ]; then
      [ ! -d "$(git -C "$wt" rev-parse --git-path rebase-merge 2>/dev/null)" ] || cf "($v) the kanban worktree is left in rebase-merge"
      [ ! -d "$(git -C "$wt" rev-parse --git-path rebase-apply 2>/dev/null)" ] || cf "($v) the kanban worktree is left in rebase-apply"
    fi
    rm -f "$SB_ORIGIN/hooks/pre-receive" "$SB_WORK/scripts/githooks/pre-rebase"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — A BOARD OP OVER A REBASE A HUMAN IS RESOLVING REFUSES, AND LEAVES THE RESOLUTION ALONE.
# The kit's own Next lines send a human into the board worktree to resolve a rebase. With that rebase stopped and the
# resolution staged, a board op refuses naming the rebase in progress, and neither the rebase nor the staged file changes.
# =============================================================================
case_a_board_op_over_a_rebase_in_progress_refuses_and_keeps_the_resolution() {
  cf_reset
  local L="a board op run while the kanban worktree is mid-rebase with a staged resolution refuses naming the rebase in progress, and the rebase and the staged resolution are still there afterwards"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id1="$SB_PREFIX-879" id2="$SB_PREFIX-880" id3="$SB_PREFIX-881" out rc wt="$SB_WORK/.kanban-wt" other="$SB_TMP/other3" f
  seed_issue todo "$id1" first chore "The card that creates the board worktree"
  seed_issue todo "$id2" handrb chore "A card whose file is rebased by hand"
  seed_issue todo "$id3" third chore "A card moved while the rebase is open"
  publish_sandbox
  ( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id1" in_progress --role Dev --note first ) >/dev/null 2>&1 || cf "(prereq) the first op failed"
  f="$(ls "$wt/progress/todo" | grep -F "$id2" | head -1)"
  printf 'human line\n' >> "$wt/progress/todo/$f"
  git -C "$wt" add "progress/todo/$f" >/dev/null 2>&1
  MSG_OK=1 git -C "$wt" -c user.email=h@kit.invalid -c user.name=human -c commit.gpgsign=false commit -q -m "[Dev] a hand edit" >/dev/null 2>&1
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
  printf 'other line\n' >> "$other/progress/todo/$f"
  git -C "$other" -c user.email=o@kit.invalid -c user.name=other -c commit.gpgsign=false commit -q -am "[PM] another edit" >/dev/null 2>&1
  git -C "$other" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || cf "(prereq) the second clone could not move the trunk"
  git -C "$wt" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  MSG_OK=1 git -C "$wt" -c user.email=h@kit.invalid -c user.name=human rebase "origin/$SB_TRUNK" >/dev/null 2>&1 && cf "(prereq) the hand rebase did not stop on a conflict"
  printf 'resolved by hand\n' > "$wt/progress/todo/$f"
  git -C "$wt" add "progress/todo/$f" >/dev/null 2>&1
  [ -d "$(git -C "$wt" rev-parse --git-path rebase-merge 2>/dev/null)" ] || cf "(prereq) no rebase is in progress"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id3" in_progress --role Dev --note "while a rebase is open" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "the op ran over a rebase in progress"
  printf '%s\n' "$out" | grep -Ei 'rebase (is )?in progress' >/dev/null || cf "the refusal does not name the rebase in progress: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ -d "$(git -C "$wt" rev-parse --git-path rebase-merge 2>/dev/null)" ] || cf "the op aborted the hand rebase"
  [ "$(cat "$wt/progress/todo/$f" 2>/dev/null)" = "resolved by hand" ] || cf "the staged resolution is gone: $(cat "$wt/progress/todo/$f" 2>/dev/null | head -3 | tr '\n' '|')"
  git -C "$wt" diff --cached --name-only 2>/dev/null | grep -F "$f" >/dev/null || cf "the resolution is no longer staged"
  finish "$L"
  teardown
}
