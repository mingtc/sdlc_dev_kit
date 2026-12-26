# KIT-CLASS: MIXED — self-test harness, landing-script cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/landing-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects in the landing family: the push route (lib/push-retry.sh), the landing script (finish-pr.sh), the
# QA-verdict readers (lib/qa-gate.sh) and the gate runner (verify.sh).
# =============================================================================

# _ln_shim_dir <dir> — an empty directory to put PATH shims in.
_ln_shim_dir() { rm -rf "$1"; mkdir -p "$1"; }

# =============================================================================
# CASE — A PUSH THE REMOTE REFUSES STOPS AT ITS FIRST ATTEMPT AND PRINTS WHAT GIT SAID.
# git_push_with_retry stops at attempt 1 for a refusal known to be final (a hook that declines, a protection rule, a credential, an unreachable
# remote) and prints git's own words: retrying such a push five times under the wrong diagnosis ("remote advanced") hides the remote's message.
# Every other rejection is retried within the bound.
#   (a) a pre-receive hook that refuses: the output carries the hook's own words;
#   (b) one attempt, not five;  (c) the text does not say "remote advanced" for a refusal that is not one.
# =============================================================================
case_a_push_the_remote_refuses_stops_at_its_first_attempt_and_prints_what_git_said() {
  cf_reset
  local L="a push a pre-receive hook refuses stops at attempt 1, prints the hook's own words, and is not called 'remote advanced'"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/push-retry.sh" out rc n
  if [ ! -f "$lib" ]; then skp "$L" "scripts/lib/push-retry.sh absent"; teardown; return; fi
  publish_sandbox
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] local work" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not make the local commit"
  printf '#!/bin/sh\necho "no pushes to this branch today" >&2\nexit 1\n' > "$SB_ORIGIN/hooks/pre-receive"; chmod +x "$SB_ORIGIN/hooks/pre-receive"
  rc=0; out="$( cd "$SB_WORK" && GIT_PUSH_RETRY_SLEEP=0 bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(prereq) a refused push exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'no pushes to this branch today' >/dev/null || cf "(a) the remote's own words are not in the output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  n="$(printf '%s\n' "$out" | grep -c 'attempt [0-9]*/' || true)"
  [ "${n:-0}" -le 1 ] || cf "(b) $n lines name an attempt: a refusal was retried"
  printf '%s\n' "$out" | grep -F 'remote advanced' >/dev/null && cf "(c) a refusal that is not a lost race is called 'remote advanced'"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PUSH THAT LOST A RACE IS RETRIED AFTER A RANDOM PAUSE, WITHIN THE BOUND.
# The retry loop slept for nothing: five attempts in under two seconds against a rejecting remote, and two landings that lost the
# same race retried in step. A rejection that is not known to be final (here, non-fast-forward) is retried after a short random pause (at most GIT_PUSH_RETRY_SLEEP
# seconds, default 1, never between the last attempt and the final failure), and GIT_PUSH_RETRY_MAX still bounds it. Shims on PATH:
# `git` makes the first push lose to a commit another clone lands first, or rejects every push as non-fast-forward; `sleep` records
# what it was asked for and does not sleep.
#   (d) CONTROL: a lost race is still retried, rebased and published;  (e) one pause was taken, within the bound;
#   (f) with GIT_PUSH_RETRY_MAX=3 and a remote that always says non-fast-forward: three attempts, two pauses, then the failure names the bound.
# =============================================================================
case_a_push_that_lost_a_race_is_retried_after_a_random_pause_within_the_bound() {
  cf_reset
  local L="a push that lost a race is retried and published after a random pause, and the retries stop at GIT_PUSH_RETRY_MAX with one pause fewer than attempts"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/push-retry.sh" bin="$SB_TMP/ln-bin" slp="$SB_TMP/ln-sleeps" flag="$SB_TMP/ln-raced" real out rc n d
  if [ ! -f "$lib" ]; then skp "$L" "scripts/lib/push-retry.sh absent"; teardown; return; fi
  publish_sandbox
  real="$(command -v git)"
  git clone --no-local -q "$SB_ORIGIN" "$SB_TMP/ln-other" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not clone the origin"
  git -C "$SB_TMP/ln-other" config user.email t@sandbox.invalid; git -C "$SB_TMP/ln-other" config user.name t
  _ln_shim_dir "$bin"
  cat > "$bin/sleep" <<'SHIM'
#!/bin/sh
echo "$1" >> "$LN_SLEEPS"
SHIM
  cat > "$bin/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *" push "*)
    if [ "${LN_MODE:-}" = always ]; then
      echo " ! [rejected]        HEAD -> $LN_TRUNK (non-fast-forward)" >&2
      echo "error: failed to push some refs to 'origin'" >&2
      exit 1
    fi
    if [ ! -e "$LN_FLAG" ]; then
      : > "$LN_FLAG"
      ( cd "$LN_OTHER" && MSG_OK=1 "$LN_REAL_GIT" commit -q --allow-empty -m "[Dev] raced ahead" && "$LN_REAL_GIT" push -q origin "HEAD:$LN_TRUNK" ) >/dev/null 2>&1
    fi ;;
esac
exec "$LN_REAL_GIT" "$@"
SHIM
  chmod +x "$bin/sleep" "$bin/git"
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] local work" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not make the local commit"
  : > "$slp"
  rc=0; out="$( cd "$SB_WORK" && env MSG_OK=1 PATH="$bin:$PATH" LN_REAL_GIT="$real" LN_FLAG="$flag" LN_OTHER="$SB_TMP/ln-other" LN_TRUNK="$SB_TRUNK" LN_SLEEPS="$slp" GIT_PUSH_RETRY_SLEEP=1 \
    bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d control) a push that lost one race was not published (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'attempt 2/' >/dev/null || cf "(d control) the second attempt is not named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  git -C "$SB_ORIGIN" log --format=%s -4 "$SB_TRUNK" 2>/dev/null | grep -F 'local work' >/dev/null || cf "(d control) the commit did not reach the remote after the retry"
  n="$(grep -c . "$slp" 2>/dev/null || true)"
  [ "${n:-0}" -eq 1 ] || cf "(e) the retry took ${n:-0} pause(s), not 1"
  d="$(head -1 "$slp" 2>/dev/null)"
  case "$d" in ''|*[!0-9.]*) cf "(e) the pause was asked for as '$d', not a number of seconds" ;; *) awk -v d="$d" 'BEGIN { exit !(d > 0 && d <= 1.1) }' || cf "(e) the pause '$d' is outside (0, 1.1] seconds" ;; esac
  : > "$slp"
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] more local work" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env MSG_OK=1 PATH="$bin:$PATH" LN_MODE=always LN_REAL_GIT="$real" LN_FLAG="$flag" LN_TRUNK="$SB_TRUNK" LN_SLEEPS="$slp" GIT_PUSH_RETRY_MAX=3 GIT_PUSH_RETRY_SLEEP=1 \
    bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(f) a remote that always says non-fast-forward exited $rc, not 1"
  printf '%s\n' "$out" | grep -F 'exhausted 3 attempts' >/dev/null || cf "(f) the failure does not name the bound of 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'by hand' >/dev/null && cf "(f) the failure still says to push by hand, where [f2] and kanban-sync-unpushed call the push the operator's act"
  printf '%s\n' "$out" | grep -F "the push is the operator's act" >/dev/null || cf "(f) the failure does not call the push the operator's act: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  n="$(grep -c . "$slp" 2>/dev/null || true)"
  [ "${n:-0}" -eq 2 ] || cf "(f) ${n:-0} pause(s) for 3 attempts, not 2"
  # (g) the conflict path: the remote gained a file the local commit also adds, with other content, so the retry's rebase conflicts.
  : > "$flag"
  ( cd "$SB_TMP/ln-other" && "$real" fetch -q origin && "$real" reset -q --hard "origin/$SB_TRUNK" && printf 'theirs\n' > ln-conflict.txt \
      && "$real" add ln-conflict.txt && MSG_OK=1 "$real" commit -q --no-verify -m "[Dev] theirs" && "$real" push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1 \
    || _fixture_die "landing-nits.sh: could not move the remote for the conflict row"
  printf 'ours\n' > "$SB_WORK/ln-conflict.txt"
  { git -C "$SB_WORK" add ln-conflict.txt && MSG_OK=1 git -C "$SB_WORK" commit -q --no-verify -m "[Dev] ours"; } >/dev/null 2>&1 \
    || _fixture_die "landing-nits.sh: could not make the conflicting local commit"
  rc=0; out="$( cd "$SB_WORK" && env MSG_OK=1 PATH="$bin:$PATH" LN_REAL_GIT="$real" LN_FLAG="$flag" LN_TRUNK="$SB_TRUNK" LN_SLEEPS="$slp" GIT_PUSH_RETRY_MAX=2 GIT_PUSH_RETRY_SLEEP=1 \
    bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(g control) a retry whose rebase conflicts exited $rc, not 1"
  printf '%s\n' "$out" | grep -F 'CONFLICTED' >/dev/null || cf "(g control) the conflict path was not reached: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "Resolving the conflict and the push are the operator's act" >/dev/null \
    || cf "(g) the conflict path does not put resolving the conflict inside the operator's act: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh REFUSES A BRANCH NAME IT CANNOT PRINT INTO A COMMAND.
# The card's `branch:` value (or --branch) went unvalidated into the `Next:` lines of its refusals, several of them with the name
# unquoted: a value like `feature/x;touch HOSTILE` printed a command that does something else when it is pasted. So
# a name git refuses, one with a leading `-` and one holding a single quote (it cannot be printed inside single quotes) are refused before anything moves; any other name git
# allows is printed quoted and lands.
#   (a) a card whose branch is `feature/it's;touch${IFS}HOSTILE` (git's own check passes it; only the quote rule refuses it): refused, nothing created, and the Next: says to rename;  (b) `--branch -x` and `--branch feature/a..b` (a name git itself refuses): refused;
#   (c) CONTROL: a safe name still reaches its dry-run plan;  (d) CONTROL: a name with a shell's characters in it and a non-ASCII one (`feature/x;y`, `feature/café`) are not refused.
# =============================================================================
case_finish_pr_refuses_a_branch_name_it_cannot_print_into_a_command() {
  cf_reset
  local L="finish-pr.sh refuses a branch name with a single quote or a leading dash, from the card or from --branch, before anything moves, and says to rename it; a plain name, a non-ASCII one and one with shell characters still plan"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" out rc n
  if [ ! -f "$fp" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  seed_issue dev_complete "$SB_PREFIX-780" hostile chore "A hostile branch name" "feature/it's;touch"'${IFS}'"HOSTILE"
  seed_issue dev_complete "$SB_PREFIX-781" plain chore "A plain branch name" "feature/$SB_PREFIX-781-plain"
  seed_issue dev_complete "$SB_PREFIX-782" accent chore "A non-ASCII branch name" "feature/$SB_PREFIX-782-café"
  seed_issue dev_complete "$SB_PREFIX-783" shellish chore "A branch name with shell characters" "feature/$SB_PREFIX-783-x;y"
  publish_sandbox
  seed_branch "$SB_PREFIX-781" plain PLAIN.txt
  seed_branch "$SB_PREFIX-782" café ACCENT.txt
  seed_branch "$SB_PREFIX-783" 'x;y' SHELLISH.txt
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-780" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a hostile branch name exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'will not print into a command' >/dev/null || cf "(a) the refusal does not say why the name is refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'git branch -m' >/dev/null || cf "(a) the Next: does not say to rename a branch that really has this name: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$SB_WORK/HOSTILE" ] && [ ! -e "$SB_WORK/.kanban-wt/HOSTILE" ] || cf "(a) the hostile command ran"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-781" --branch -x 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) --branch -x exited $rc, not 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'will not print into a command' >/dev/null || cf "(b) --branch -x is not refused as a name: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-781" --branch 'feature/a..b' 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -F 'will not print into a command' >/dev/null; } || cf "(b) a name git itself refuses (feature/a..b) is not refused as a name (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-781" --dry-run 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -F 'Plan:' >/dev/null; } || cf "(c control) a plain branch name did not reach its plan (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  for n in 782 783; do
    rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-$n" --dry-run 2>&1 )" || rc=$?
    { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -F 'Plan:' >/dev/null; } || cf "(d control) a branch name git allows ($n) did not reach its plan (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh PRINTS NO COMMAND WITH AN UNQUOTED PATH OR BRANCH.
# `${SCRIPT_DIR}/move-issue.sh` and the branch went into printed recovery commands bare, so a project path with a space (or a branch
# with a character a shell reads) printed a line that does not paste. Textual, over the script's own text.
# =============================================================================
case_finish_pr_prints_no_command_with_an_unquoted_path_or_branch() {
  cf_reset
  local L="finish-pr.sh prints its mover path and the branch of a rebase it names in quotes"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" n
  if [ ! -f "$fp" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  n="$(grep -vE '^[[:space:]]*#' "$fp" | grep -cE "[^'\"]\\\$\\{?SCRIPT_DIR\\}?/move-issue\\.sh" || true)"
  [ "${n:-0}" -eq 0 ] || cf "(a) $n line(s) print \$SCRIPT_DIR/move-issue.sh with no quote before it, so a path with a space does not paste: $(grep -vE '^[[:space:]]*#' "$fp" | grep -nE "[^'\"]\\\$\\{?SCRIPT_DIR\\}?/move-issue\\.sh" | head -2 | cut -c1-120 | tr '\n' '|')"
  n="$(grep -vE '^[[:space:]]*#' "$fp" | grep -cE 'rebase --onto [^ ]+ [^ ]+ \$\{?BRANCH\}?([^A-Za-z0-9_]|$)' || true)"
  [ "${n:-0}" -eq 0 ] || cf "(b) $n printed 'git rebase --onto' line(s) name the branch with no quote"
  n="$(grep -vE '^[[:space:]]*#' "$fp" | grep -cE 'git fetch [^ ]+ \$\{?BRANCH\}?:' || true)"
  [ "${n:-0}" -eq 0 ] || cf "(c) $n printed 'git fetch <remote> <branch>:<branch>' line(s) name the branch with no quote"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --dry-run WITH --discard-dirty IS REFUSED AND DISCARDS NOTHING.
# `--discard-dirty` set KWT_DISCARD_DIRTY before the sync, which runs before the dry-run exit, so a dry run that said "no changes made"
# had reset the board worktree over an uncommitted change. The two flags are contradictory: the combination is a usage error.
# =============================================================================
case_finish_pr_dry_run_with_discard_dirty_is_refused_and_discards_nothing() {
  cf_reset
  local L="finish-pr.sh --dry-run --discard-dirty exits 2 saying the flags cannot be combined, and an uncommitted change in the board worktree is still there"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" out rc kwt="$SB_WORK/.kanban-wt"
  if [ ! -f "$fp" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  seed_issue dev_complete "$SB_PREFIX-782" dirty chore "A dry run over a dirty board worktree" "feature/$SB_PREFIX-782-dirty"
  publish_sandbox
  seed_branch "$SB_PREFIX-782" dirty DIRTY.txt
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-782" --dry-run 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "landing-nits.sh: the plain dry run (which creates the board worktree) exited $rc: $out"
  printf 'an uncommitted edit\n' >> "$kwt/README.md"
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-782" --dry-run --discard-dirty 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "(a) --dry-run --discard-dirty exited $rc, not 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -F 'cannot be combined' >/dev/null || cf "(a) the refusal does not say the flags cannot be combined: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -F 'an uncommitted edit' "$kwt/README.md" >/dev/null 2>&1 || cf "(b) the uncommitted change in the board worktree was discarded"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SIGNAL AFTER THE SQUASH LEAVES NO STAGED CODE IN THE BOARD WORKTREE.
# `git merge --squash` stages the branch's whole change in the board worktree and the commit follows a few lines later; a TERM in
# between ended the run with that change staged, where the next board refusal's own "Keep them" recipe publishes it to the trunk. The
# exit hook now resets the worktree when a squash was started and no commit was made. A `git` shim runs the real squash and then
# sends TERM to its own parent, once.
# =============================================================================
case_finish_pr_ended_by_a_signal_after_the_squash_leaves_no_staged_code() {
  cf_reset
  local L="a TERM to finish-pr.sh after its squash leaves the board worktree clean and the lock released, and nothing landed"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" out rc kwt="$SB_WORK/.kanban-wt" bin="$SB_TMP/ln-bin2" real
  if [ ! -f "$fp" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  seed_issue dev_complete "$SB_PREFIX-783" term chore "A landing ended after its squash" "feature/$SB_PREFIX-783-term"
  publish_sandbox
  seed_branch "$SB_PREFIX-783" term TERM.txt
  real="$(command -v git)"
  _ln_shim_dir "$bin"
  cat > "$bin/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *.kanban-wt*" merge --squash "*)
    "$LN_REAL_GIT" "$@"; rc=$?
    kill -TERM "$PPID"
    exit $rc ;;
esac
exec "$LN_REAL_GIT" "$@"
SHIM
  chmod +x "$bin/git"
  rc=0; out="$( cd "$SB_WORK" && env PATH="$bin:$PATH" LN_REAL_GIT="$real" "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-783" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) the landing ended by TERM exited 0"
  [ -d "$kwt" ] || _fixture_die "landing-nits.sh: no board worktree after the run"
  [ -z "$(git -C "$kwt" status --porcelain 2>/dev/null)" ] || cf "(a) the board worktree holds the squash's staged change: $(git -C "$kwt" status --porcelain | tr '\n' '|' | cut -c1-160)"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "(b) the board lock was not released"
  [ -z "$(git -C "$SB_ORIGIN" ls-tree --name-only -r "$SB_TRUNK" 2>/dev/null | grep -x 'TERM.txt')" ] || cf "(c) the change reached the trunk although the landing was ended before its commit"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — finish-pr.sh SAYS SO WHEN THE DECLARED HAT IS NOT THE LANDING SEAT.
# "QA lands, Dev never does" is stated in many places and was enforced by one default role tag: finish-pr.sh never read the hat the
# session declared, so a session wearing Dev landed under [QA]. It reads the declaration (lib/hat-file.sh) and warns, loudly and
# before anything moves, when its first word is not the role the landing signs as. A warning and not a refusal: a hat file is session state, and an
# unattended or hookless run has none.
#   (a) a Dev hat and the default QA landing: a warning naming both;  (b) CONTROL: a QA hat, and no hat file: none.
# =============================================================================
case_finish_pr_says_so_when_the_declared_hat_is_not_the_landing_seat() {
  cf_reset
  local L="finish-pr.sh warns when the session's declared hat differs from the role it lands as, and says nothing for a matching hat or none"
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" out rc hat="$SB_WORK/.kit/session-role"
  if [ ! -f "$fp" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  seed_issue dev_complete "$SB_PREFIX-784" hat chore "A landing under another hat" "feature/$SB_PREFIX-784-hat"
  publish_sandbox
  seed_branch "$SB_PREFIX-784" hat HAT.txt
  mkdir -p "$SB_WORK/.kit"; printf 'Dev\n' > "$hat"
  rc=0; out="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-784" --dry-run 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(prereq) the dry run under a Dev hat exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -E "^Warning: .*'Dev'.*'QA'|^Warning: .*'QA'.*'Dev'" >/dev/null || cf "(a) no warning names the Dev hat and the QA landing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F "A sub-agent declares no hat, so the one named here is the dispatching session's" >/dev/null || cf "(a2) the warning does not say that a sub-agent's hat is the dispatching session's, so a QA sub-agent reads it as a refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"A sub-agent declares no hat"*"stop and hand the landing"*) : ;; *) cf "(a4) the way on for a sub-agent does not stand before the order to stop" ;; esac
  grep -F 'sub-agent declares no hat' "$REAL_REPO_ROOT/process/contracts/landing-gate.md" >/dev/null || cf "(a3) process/contracts/landing-gate.md § 2 does not say that a sub-agent declares no hat, so the hat the script reads is the dispatching session's"
  printf 'QA\n' > "$hat"
  rc=0; out="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-784" --dry-run 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'declared hat' >/dev/null && cf "(b control) a matching hat is warned about"
  printf 'qa extra words\n' > "$hat"
  rc=0; out="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-784" --dry-run 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'declared hat' >/dev/null && cf "(b control) a hat that matches without regard to case, with more words after it, is warned about"
  rm -f "$hat"
  rc=0; out="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-784" --dry-run 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'declared hat' >/dev/null && cf "(b control) no hat file is warned about"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LANDING THAT WOULD LEAVE THE TRUNK WITH NO GATE RUNNER IS REFUSED, HOWEVER IT IS STARTED.
# The trunk's copy of scripts/verify.sh judges a branch that changes it, so a branch that deleted the runner passed its own landing, and the trunk was left
# with none: every later landing and move then had no gate. The check reads the tree that lands (the squash), so it holds from any checkout. Rows:
#   (a) deleted, landed from the trunk's checkout; (b) deleted, landed with --worktree <a checkout that has the runner>; (c) moved to another path;
#   (d) its executable bit taken off; (e) emptied; (g) a folder in its place: each refused as premerge-gate-runner-absent, with nothing moved, though the
#       trunk's own runner, which judges the branch, is green;
#   (j) scripts/verify.sh made a link to a runner whose bit is off, beside an executable file of the same bytes: refused too;
#   (k) a parent whose slice is reviewed: the slice's code reaches the trunk on the parent's branch only, and the parent's landing is refused;
#   (i) CONTROLS that land: a branch that edits the runner, one that replaces its whole content as an upgrade carried on a branch does, one that keeps scripts/verify.sh as a short script that runs a moved runner, one that makes
#       it a link to one, and a branch cut before the trunk had its present runner.
# =============================================================================
_gdr_make() {   # <n> <slug> <change> — a dev_complete card whose pushed branch applies <change> (shell, run on the branch in $SB_WORK)
  id="$SB_PREFIX-$1"; br="feature/$id-$2"
  seed_issue dev_complete "$id" "$2" chore "A branch that changes the gate runner" "$br"
  publish_sandbox
  seed_branch "$id" "$2" "CHANGE$1.txt"
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not check out $br"
  ( cd "$SB_WORK" && eval "$3" ) >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not apply the change of $br"
  before_the_verdict sbcommit -q -m "[Dev] $id: change the gate runner" >/dev/null 2>&1 && git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not publish $br"
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not go back to $SB_TRUNK"
}
_gdr_land() { rc=0; out="$( cd "$SB_WORK" && env FINISH_PR_ROLE=QA KIT_PROGRESS_DIR="$SB_TMP/rec-gdr" ./scripts/finish-pr.sh "$id" "$@" 2>&1 )" || rc=$?; }
_gdr_tail() { printf '%s' "$out" | tail -n 14 | tr '\n' '|' | cut -c1-900; }
case_a_landing_that_leaves_the_trunk_without_its_gate_runner_is_refused_from_every_checkout() {
  cf_reset
  local L="finish-pr.sh refuses a landing whose tree deletes, moves, empties or unsets the executable bit of the scripts/verify.sh the trunk holds, from the main checkout and with --worktree, and still lands a branch that edits the runner or keeps it as the entry to a moved one"
  local id br out rc row tip0 mv='mkdir -p tools && git mv scripts/verify.sh tools/gate.sh'
  make_sandbox
  if [ ! -f "$SB_WORK/scripts/finish-pr.sh" ] || [ ! -f "$SB_WORK/scripts/verify.sh" ]; then skp "$L" "finish-pr.sh or verify.sh absent"; teardown; return; fi
  teardown
  for row in 'a|git rm -q scripts/verify.sh' 'b|git rm -q scripts/verify.sh' "c|$mv" 'd|git update-index --chmod=-x scripts/verify.sh; chmod -x scripts/verify.sh' 'e|: > scripts/verify.sh; git add scripts/verify.sh' \
             'g|git rm -q scripts/verify.sh; mkdir scripts/verify.sh; echo x > scripts/verify.sh/x; git add scripts/verify.sh/x'; do
    make_sandbox
    _gdr_make 791 drop "${row#*|}"; row="${row%%|*}"
    origin_fetch_or_die; tip0="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
    if [ "$row" = b ]; then
      git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/gdr-wt" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the gate checkout"
      _gdr_land --worktree "$SB_TMP/gdr-wt"
    else _gdr_land; fi
    [ "$rc" -eq 1 ] || cf "($row) the landing exited $rc, not 1: $(_gdr_tail)"
    grep -q 'refusal=premerge-gate-runner-absent' "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null || cf "($row) no progress record carries refusal=premerge-gate-runner-absent: $(_gdr_tail)"
    origin_fetch_or_die
    [ "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" = "$tip0" ] || cf "($row) the trunk moved during a refused landing"
    origin_has_path "progress/dev_complete/$id-drop.md" || cf "($row) the card left dev_complete/"
    teardown
  done

  # --- (j) the bit is the linked file's
  make_sandbox
  _gdr_make 795 link "$mv; cp tools/gate.sh tools/copy.sh; git add tools/copy.sh; chmod -x tools/gate.sh; git update-index --chmod=-x tools/gate.sh; ln -s ../tools/gate.sh scripts/verify.sh; git add scripts/verify.sh"
  [ "$(git -C "$SB_WORK" ls-tree "$br" tools/gate.sh | cut -c1-6) $(git -C "$SB_WORK" ls-tree "$br" tools/copy.sh | cut -c1-6)" = "100644 100755" ] || _fixture_die "${FUNCNAME[0]}: (j) the branch does not hold a runner without its bit beside an executable copy"
  _gdr_land
  grep -q 'refusal=premerge-gate-runner-absent' "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null || cf "(j) a link to a runner without its bit was not refused (rc=$rc): $(_gdr_tail)"
  teardown

  # --- (k) a parent whose slice is reviewed
  make_sandbox
  mkdir -p "$SB_WORK/progress/subtasks/$SB_PREFIX-796/qa_complete"
  seed_issue "subtasks/$SB_PREFIX-796/qa_complete" "$SB_PREFIX-796-s1" part chore "A reviewed slice"
  _gdr_make 796 parent 'git rm -q scripts/verify.sh'
  _gdr_land
  grep -q 'refusal=premerge-gate-runner-absent' "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null || cf "(k) the landing of a parent with a slice is not refused as premerge-gate-runner-absent (rc=$rc): $(_gdr_tail)"
  teardown

  # --- (i) controls: these land
  for row in "edit|printf '# a comment\n' >> scripts/verify.sh; git add scripts/verify.sh" \
             "replace|printf '#!/usr/bin/env bash\necho another runner\n' > scripts/verify.sh; git add scripts/verify.sh" \
             "entry|$mv; printf '#!/usr/bin/env bash\nexec \"\$(dirname \"\$0\")/../tools/gate.sh\" \"\$@\"\n' > scripts/verify.sh; chmod +x scripts/verify.sh; git add --chmod=+x scripts/verify.sh" \
             "link|$mv; ln -s ../tools/gate.sh scripts/verify.sh; git add scripts/verify.sh"; do
    make_sandbox
    _gdr_make 793 keep "${row#*|}"; row="${row%%|*}"
    _gdr_land
    { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$id-keep.md"; } || cf "(i, $row) a branch that keeps a runner at scripts/verify.sh did not land (rc=$rc): $(_gdr_tail)"
    teardown
  done
  # the branch was cut from a trunk with no usable runner and does not touch it; the trunk has one since: the squash keeps the trunk's
  make_sandbox
  git -C "$SB_WORK" update-index --chmod=-x scripts/verify.sh; chmod -x "$SB_WORK/scripts/verify.sh"
  _gdr_make 794 old 'echo more > MORE.txt; git add MORE.txt'
  [ "$(git -C "$SB_WORK" ls-tree "$br" scripts/verify.sh | cut -c1-6)" = 100644 ] || _fixture_die "${FUNCNAME[0]}: (i, old) the branch's runner is executable, so the row measures nothing"
  chmod +x "$SB_WORK/scripts/verify.sh"; git -C "$SB_WORK" update-index --chmod=+x scripts/verify.sh
  sbcommit -q -m "[PM] the runner's bit" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (i, old) could not publish the trunk's runner"
  _gdr_land
  { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$id-old.md"; } || cf "(i, old) a branch cut before the trunk had its present runner did not land (rc=$rc): $(_gdr_tail)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A GATE CHECKOUT WITHOUT ITS RUNNER IS REFUSED WITH THE FACT AND ONE NEXT STEP, AND THE COMMANDS THAT STEP NAMES WORK.
# landing-gate-unusable says which it is and names process/contracts/verify-gate.md § 7. The commands are taken from that section's own block, by letter,
# and run as printed in the state the letter is for, each through to a landing:
#   (a) the file missing, edited and staged, or without its bit in a checkout whose HEAD records 100755; the last also under core.fileMode=false, with the chmod the section gives;
#   (b) committed on the branch as 100644, with the hooks on and CODE_GLOBS not naming the runner: alone the hook refuses it; with code, on a branch that changed it beside code, or under MSG_OK=1 it passes; restored after the verdict, the
#       landing asks for a re-read, whose printed route, followed, lands; (e) untracked;
#   (c) deleted on the branch, from the branch's checkout; (d) a main checkout with no runner, the branch holding one;
#   (f) the trunk lost the bit after the branch was cut, whether or not the branch changes the runner, so the branch has nothing to record; (g) the trunk
#       deleted or emptied it after the cut. Each is refused from the branch's checkout, where the commit still holds a good runner.
# =============================================================================
_rbk_cmd() {   # <letter> — that letter's commands in § 7, its blanks filled from $id and $wt
  sed -n '/^## 7\. /,$p' "$REAL_REPO_ROOT/process/contracts/verify-gate.md" | awk -v l="# ($1)" 'index($0,"# (")==1 { p = (index($0,l)==1); next } /^```/ { p = 0 } p' \
    | sed -e "s/<trunk>/$SB_TRUNK/g" -e "s/<id>/$id/g" -e "s#<path>#${wt:-}#g"
}
_rbk_run() {   # <row> <letter> [<checkout>]
  local c; c="$(_rbk_cmd "$2")"; [ -n "$c" ] || cf "($1) § 7 holds no command ($2)"
  ( cd "${3:-$SB_WORK}" && eval "$c" ) > "$SB_TMP/rbk.out" 2>&1 || cf "($1) the commands of § 7 ($2) failed: $(tr '\n' '|' < "$SB_TMP/rbk.out" | cut -c1-600)"
}
_rbk_refused() {   # <row> <refusal id> [<the word of the fact>]
  _gdr_land
  { [ "$rc" -eq 1 ] && grep -q "refusal=$2" "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null; } || cf "($1) not refused as $2 (rc=$rc): $(_gdr_tail)"
  case "$out" in *"${3:-}"*) : ;; *) cf "($1) the refusal does not say $3: $(_gdr_tail)" ;; esac
  [ "$(printf '%s\n' "$out" | sed -n '/^Next:/,$p' | grep -c .)" = 1 ] && printf '%s\n' "$out" | grep '^Next:.*process/contracts/verify-gate.md § 7' >/dev/null || cf "($1) the refusal does not end in one Next that names § 7: $(_gdr_tail)"
  local w="the landing gate is"; [ "$2" = landing-gate-unusable ] || w="pre-merge gate COULD NOT RUN"
  case "$out" in *"$w"*) : ;; *) cf "($1) the refusal does not say '$w'" ;; esac
  for w in "$w" $([ "$2" != landing-gate-unusable ] || printf '%s' "${3// /_}"); do sed -n '/^## 7\. /,$p' "$REAL_REPO_ROOT/process/contracts/verify-gate.md" | grep -F "${w//_/ }" >/dev/null || cf "($1) § 7 does not hold '${w//_/ }', the words on the terminal"; done
  origin_has_path "progress/dev_complete/$id-back.md" || cf "($1) the card left dev_complete/"
}
_rbk_landed() { { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$id-back.md"; } || cf "($1) the landing after the restore did not land (rc=$rc): $(_gdr_tail)"; }
_rbk_reread() {   # <row> — the landing asked for a re-read of the branch changed after the verdict; its Next is followed as printed, to its last line, the landing
  local n cmd card="$SB_WORK/progress/dev_complete/$id-back.md"
  { [ "$rc" -eq 1 ] && grep -q 'refusal=qa-verdict-code-changed' "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null; } || cf "($1) a runner restored after the verdict does not ask for a re-read (rc=$rc): $(_gdr_tail)"
  sed -n '/^## 7\. /,$p' "$REAL_REPO_ROOT/process/contracts/verify-gate.md" | grep -F 'qa-verdict-code-changed' >/dev/null || cf "($1) § 7 does not say that the restore owes a re-read"
  n="$(printf '%s\n' "$out" | sed -n '/^Next:/,$p' | sed 's/^ *//')"
  cmd="$(printf '%s\n' "$n" | grep '^git diff ')"; cmd="$( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd" 2>&1 )"
  case "$cmd" in *scripts/verify.sh*) cf "($1) the printed diff still shows the runner as changed" ;; *'diff --git'*) : ;; *) cf "($1) the refusal prints no diff that shows the branch's change: $(printf '%s' "$cmd" | tail -2 | tr '\n' '|' | cut -c1-200)" ;; esac
  { git -C "$SB_WORK" checkout -q "$SB_TRUNK" && git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK"; } >/dev/null 2>&1 || _fixture_die "_rbk_reread: could not go to the trunk"
  NEW="$(printf '%s\n' "$n" | sed -n 's/^\(Re-read at [0-9a-f]*\): .*/\1/p'): the bit is back, the gate run" perl -pi -e 's/^(\| shadow-check.*)$/$1\n\n$ENV{NEW}/' "$card"
  grep -E '^Re-read at [0-9a-f]{9}: the' "$card" >/dev/null || cf "($1) the refusal prints no line to add: $(_gdr_tail)"
  cmd="$(printf '%s\n' "$n" | grep '^\./scripts/register-commit\.sh ')"; ( cd "$SB_WORK" && eval "$cmd" ) > "$SB_TMP/rbk.out" 2>&1 || cf "($1) the printed command failed: ${cmd:-none printed}: $(tr '\n' '|' < "$SB_TMP/rbk.out" | cut -c1-400)"
  [ "$(printf '%s\n' "$n" | grep '^\./scripts/finish-pr\.sh ')" = "./scripts/finish-pr.sh $id" ] || cf "($1) the refusal does not end its route in the landing: $(_gdr_tail)"
  _gdr_land
}
case_a_gate_checkout_without_its_runner_is_sent_to_the_contract_whose_commands_bring_it_back() {
  cf_reset
  local id br out rc row wt="" x v=scripts/verify.sh
  for row in "missing|MISSING|rm -f scripts/verify.sh" "edited|LOCALLY MODIFIED|echo '# more' >> $v; git add $v" "bit|NOT EXECUTABLE|chmod -x $v" "filemode|NOT EXECUTABLE|git config core.fileMode false; chmod -x $v"; do
    make_sandbox
    _gdr_make 785 back 'echo more > MORE.txt; git add MORE.txt'
    ( cd "$SB_WORK" && git checkout -q "$br" && eval "${row##*|}" ) >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the state $row"
    x="${row#*|}"; _rbk_refused "${row%%|*}" landing-gate-unusable "${x%%|*}"
    _rbk_run "${row%%|*}" a
    [ "${row%%|*}" != filemode ] || chmod +x "$SB_WORK/$v"
    _gdr_land; _rbk_landed "${row%%|*}"
    teardown
  done

  make_sandbox   # (b)
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  _gdr_make 786 back "git update-index --chmod=-x $v; chmod -x $v"
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1; git -C "$SB_WORK" config core.hooksPath scripts/githooks
  _rbk_refused b landing-gate-unusable 'NOT EXECUTABLE'
  _rbk_run b b
  ( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[Dev] $id: the bit" ) >/dev/null 2>&1 && cf "(b) the hook passes the bit committed alone, and § 7 says it refuses"
  mkdir -p "$SB_WORK/src"; echo code > "$SB_WORK/src/more.js"; git -C "$SB_WORK" add src/more.js
  ( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[Dev] $id: code, and the bit" ) >/dev/null 2>&1 || cf "(b) the hook refuses the bit committed with a code change"
  git -C "$SB_WORK" reset -q --soft HEAD^ >/dev/null 2>&1; git -C "$SB_WORK" update-index --chmod=-x $v
  ( cd "$SB_WORK" && MSG_OK=1 git commit -q -m "[Dev] $id: code" && git update-index --chmod=+x $v && env -u MSG_OK git commit -q -m "[Dev] $id: the bit" ) >/dev/null 2>&1 || cf "(b) the hook refuses the bit alone on a branch that changed the runner beside code, and § 7 says it passes"
  sed -n '/^## 7\. /,$p' "$REAL_REPO_ROOT/process/contracts/verify-gate.md" | tr '\n' ' ' | grep -F 'unless the branch changed it beside code' >/dev/null || cf "(b) § 7 does not say when the hook passes the runner committed alone"
  git -C "$SB_WORK" reset -q --soft HEAD~2 >/dev/null 2>&1; git -C "$SB_WORK" reset -q -- src/more.js >/dev/null 2>&1; mv "$SB_WORK/src/more.js" "$SB_TMP/more.js"
  ( cd "$SB_WORK" && MSG_OK=1 git commit -q -m "[Dev] $id: the bit" ) >/dev/null 2>&1 || cf "(b) the commit under MSG_OK=1 failed"
  _rbk_run b a; git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1
  _gdr_land; _rbk_reread b; _rbk_landed b
  teardown

  make_sandbox   # (e) untracked, its bit off
  _gdr_make 787 back "cp -p $v '$SB_TMP/kept'; git rm -q $v"
  ( cd "$SB_WORK" && git checkout -q "$br" && cp -p "$SB_TMP/kept" $v && chmod -x $v ) >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (e) could not make the untracked runner"
  _rbk_refused e landing-gate-unusable 'NOT EXECUTABLE'
  chmod +x "$SB_WORK/$v"; _rbk_refused e landing-gate-unusable 'NOT TRACKED'; chmod -x "$SB_WORK/$v"
  _rbk_run e b; sbcommit -q -m "[Dev] $id: the runner" >/dev/null 2>&1; _rbk_run e a; git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1
  _gdr_land; _rbk_landed e
  teardown

  make_sandbox   # (c)
  _gdr_make 788 back "git rm -q $v"
  git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1
  _rbk_refused c landing-gate-unusable MISSING
  _rbk_run c c; sbcommit -q -m "[Dev] $id: the runner" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$br" >/dev/null 2>&1
  _gdr_land; _rbk_landed c
  teardown

  make_sandbox   # (d) the trunk never held a runner; the branch brings one
  cp -p "$SB_WORK/$v" "$SB_TMP/v"; rm -f "${SB_WORK:?}/${v:?}"
  _gdr_make 789 back "cp -p '$SB_TMP/v' $v; git add $v"
  wt="$SB_TMP/rbk-wt"; git -C "$SB_WORK" worktree add -q "$wt" "$br" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) could not make the branch's checkout"
  _rbk_refused d landing-gate-unusable MISSING
  _rbk_run d d; rc=0; _rbk_landed d
  teardown

  make_sandbox   # (f) the trunk's bit, gone after the branch was cut
  _gdr_make 790 back "echo '# more' >> $v; git add $v"
  chmod -x "$SB_WORK/$v"; git -C "$SB_WORK" update-index --chmod=-x $v; sbcommit -q -m "[PM] the bit goes" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  _rbk_refused f landing-gate-unusable 'NOT EXECUTABLE'
  wt="$SB_TMP/rbk-wt"; git -C "$SB_WORK" worktree add -q "$wt" "$br" >/dev/null 2>&1
  _gdr_land --worktree "$wt"
  grep -q 'refusal=premerge-gate-runner-absent' "$SB_TMP/rec-gdr"/*.tsv 2>/dev/null || cf "(f) a squash that leaves the runner without its bit is not refused (rc=$rc): $(_gdr_tail)"
  git -C "$SB_WORK" worktree remove --force "$wt" >/dev/null 2>&1; _rbk_run f f; _gdr_land; _rbk_landed f
  teardown

  for row in "lost|f|'100644 blob|git update-index --chmod=-x $v; chmod -x $v" "deleted|g f|prints '' for|git rm -q $v" "emptied|g f| 0 scripts/verify.sh|: > $v; git add $v"; do   # the branch leaves the runner alone
    make_sandbox
    _gdr_make 791 back 'echo more > MORE.txt; git add MORE.txt'
    ( cd "$SB_WORK" && eval "${row##*|}" ) >/dev/null 2>&1; sbcommit -q -m "[PM] the runner goes" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not publish the trunk of $row"
    git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1; x="${row#*|}"; x="${x#*|}"
    _rbk_refused "${row%%|*}" premerge-gate-runner-absent "${x%%|*}"
    case "$out" in *"back on '$br'"*) cf "(${row%%|*}) the refusal sends the reader to the branch, whose runner is good" ;; esac
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1; x="${row#*|}"
    for x in ${x%%|*}; do _rbk_run "${row%%|*}" "$x"; done
    git -C "$SB_WORK" checkout -q "$br" >/dev/null 2>&1; _gdr_land; _rbk_landed "${row%%|*}"
    teardown
  done
  finish "finish-pr.sh refuses a gate checkout whose runner is missing, edited, untracked or without its bit with that fact and one Next that names verify-gate.md § 7, and the commands printed there bring the runner back, through to a landing"
  teardown
}

# =============================================================================
# CASE — THE VERDICT-TABLE READER SKIPS AN ALIGNED SEPARATOR AND A HEADER IN ANY CASE.
# kit_qa_verdict_rows dropped the header and the separator with `AC id` (exact case) and `-+`; a table written `AC ID` or aligned with
# colons (`|:---|:---:|`) gave two extra "rows", which the landing then refused under a confusing row name.
# =============================================================================
case_the_verdict_table_reader_skips_an_aligned_separator_and_a_header_in_any_case() {
  cf_reset
  local L="kit_qa_verdict_rows returns only the data rows of a table written with an AC ID header and a colon-aligned separator"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/qa-gate.sh" card="$SB_TMP/ln-card.md" out n
  if [ ! -f "$lib" ]; then skp "$L" "scripts/lib/qa-gate.sh absent"; teardown; return; fi
  printf '%s\n' '# a card' '' '## QA Verdict' '' '| AC ID | Verdict | Evidence |' '|:---|:---:|---:|' '| AC1 | PASS | `x` |' '| shadow-check | PASS | `y` |' '' '## Next' > "$card"
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_rows "$1"' _ "$card" 2>&1 )"
  n="$(printf '%s\n' "$out" | grep -c . || true)"
  [ "${n:-0}" -eq 2 ] || cf "(a) $n rows read from a table with 2 data rows: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -E '^\| AC1 ' >/dev/null || cf "(b) the AC1 row is not among them"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A VERDICT ROW A READER OF THE CARD SEES IS READ: INDENTED, OR WITHOUT ITS OUTER PIPE.
# kit_qa_verdict_rows took a line as a row only with `|` in column 1, so ` | AC1 | FAIL_AC | …` beside a PASS row was dropped and the
# table landed. Rows, each a FAIL row added below a passing table, through kit_qa_verdict_check:
#   (a) indented by one and by three spaces, (b) with no opening `|`: refused as a FAIL row;
#   (c) CONTROLS, still accepted: the same line indented by four spaces (code), after a blank line without an opening `|`, inside a
#       comment line right below the table, and a line of prose with a `|` above the table;
#   (d) a table written with no outer pipes at all is read row for row (its AC1 PASS accepts it);
#   (e) a heading, a list item or a quote right below the table ends it, so a line with a pipe there is no row; an inline tag does not;
#   (g) an indented FAIL row is a row wherever it stands in the section: in a closed fence, under a list item, in one never closed, below a comment.
# =============================================================================
case_a_qa_verdict_row_is_read_when_indented_or_without_its_outer_pipe() {
  cf_reset
  local L="kit_qa_verdict_check refuses a FAIL row indented by one or three spaces, or written without its opening pipe, reads a table with no outer pipes, reads a FAIL row a fence or a comment holds, and does not read a line indented by four or prose as a row"
  make_sandbox
  local id="$SB_PREFIX-786" f c="$SB_TMP/ri.md" n=0 out rc x tail='| test | ARCHIVE.md:1 "condensed index of completed issues" |'
  seed_issue dev_complete "$id" rows chore "Rows as a reader sees them" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-rows.md"
  publish_sandbox
  _ri_gate() {
    n=$((n + 1)); rc=0
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/ri-rec-$n" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$c" "$id" "$SB_WORK" HEAD 2>&1 )" || rc=$?
  }
  _ri_below() {   # <line> — the seeded card with <line> right below its shadow-check row
    LINE="$1" perl -0pe 's/^(\| shadow-check [^\n]*\n)/$1$ENV{LINE}\n/m' "$f" > "$c"
    cmp -s "$f" "$c" && _fixture_die "${FUNCNAME[1]}: nothing was planted below the shadow-check row"
    _ri_gate
  }
  cp "$f" "$c"; _ri_gate
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the seeded table does not pass, so no row measures its subject: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for x in " | AC1 | FAIL_AC $tail" "   | AC1 | FAIL_AC $tail" "AC1 | FAIL_AC $tail" "  AC1 | FAIL_AC $tail" $'<!--\n'"| AC1 | FAIL_AC $tail"$'\n-->'; do
    _ri_below "$x"
    [ "$rc" -ne 0 ] || cf "(a/b) the table with the row [$(printf '%s' "$x" | cut -c1-24)] PASSED the gate"
    case "$out" in *"has FAIL row(s) on a PASS landing: AC1"*) : ;; *) cf "(a/b) the row [$(printf '%s' "$x" | cut -c1-24)] is not refused as a FAIL row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  done
  for x in "    | AC1 | FAIL_AC $tail" $'\n'"AC1 | FAIL_AC $tail"; do
    _ri_below "$x"
    [ "$rc" -eq 0 ] || cf "(c) a line that is no table row [$(printf '%s' "$x" | tr '\n' '~' | cut -c1-24)] is read as one: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  # (e) another block right below the table ends it, so its lines with a pipe are no rows; an inline tag opens no block
  for x in $'### Notes\nThe kinds are test | file:line.' '- The kinds are test | file:line.' '> The kinds are test | file:line.'; do
    _ri_below "$x"
    [ "$rc" -eq 0 ] || cf "(e) a line below the table's end [$(printf '%s' "$x" | tr '\n' '~' | cut -c1-24)] is read as a row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  done
  local th=$' | AC id | verdict | evidence kind | evidence pointer |\n |---|---|---|---|\n' fr=" | AC1 | FAIL_AC $tail"
  while IFS='@' read -r x out; do
    [ -n "$x" ] || continue
    _ri_below "$(printf '%b' "$out" | TH="$th" FR="$fr" perl -pe 's/TH/$ENV{TH}/; s/FR/$ENV{FR}/')"
    case "$rc:$out" in 0:*) cf "(g: $x) the table with an indented FAIL row PASSED the gate" ;; *"has FAIL row(s) on a PASS landing: AC1"*) : ;; *) cf "(g: $x) the row is not refused as a FAIL row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  done <<'RI_ROWS'
a closed fence under a list item@\n- Coverage as printed:\n\n  ```\n FR\n  ```
a fence never closed@\n- x\n\n  ```\n FR
a comment above it@\n<!-- c\n ```\n-->\n\nTHFR
a fence with a row in column 1@\n```\n| AC1 | PASS | test | x |\nFR\n```
RI_ROWS
  _ri_below "<b>AC1</b> | FAIL_AC $tail"
  case "$rc:$out" in 0:*) cf "(e) a row that opens with an inline tag is not read" ;; *"AC1"*) : ;; *) cf "(e) the row that opens with an inline tag is not the one refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  _ri_below $'The kinds are test | file:line.'
  case "$rc:$out" in 0:*) cf "(e) a line with a pipe right below the table is not read as its row" ;; *"a line that is not a row goes after a blank line, and one that opens with a | is indented by four spaces below a blank line"*) : ;; *) cf "(e) the Next does not say where a line that is not a row goes: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  perl -0pe 's/^(## QA Verdict[ \t]*\n)/$1\nA kind is one of test | file:line.\n/m' "$f" > "$c"
  cmp -s "$f" "$c" && _fixture_die "${FUNCNAME[0]}: (c) the prose line was not planted"
  _ri_gate
  [ "$rc" -eq 0 ] || cf "(c) a line of prose with a pipe above the table is read as a row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # (h) the verdict check alone, as read-verdict.sh runs it, refuses a heading a comment of the criteria section holds
  perl -0pe 's/^(## Acceptance Criteria[^\n]*\n)/$1\n<!-- note\n## Old\n-->\n/m' "$f" > "$c"
  cmp -s "$f" "$c" && _fixture_die "${FUNCNAME[0]}: (h) the comment was not planted"
  _ri_gate
  case "$rc:$out" in 0:*) cf "(h) a '## ' line inside a comment of the criteria passed the verdict check" ;; *"with a '## ' heading inside it"*) : ;; *) cf "(h) the hidden heading is not what is refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  perl -ne 'if (/^## /) { $q = /^## QA Verdict\s*$/ } if ($q && /^\|/) { s/^\|\s*//; s/\s*\|\s*$/\n/ } print' "$f" > "$c"
  grep -E '^AC1 \| PASS ' "$c" >/dev/null || _fixture_die "${FUNCNAME[0]}: (d) the table did not lose its outer pipes"
  _ri_gate
  [ "$rc" -eq 0 ] || cf "(d) a table with no outer pipes is not read: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — verify.sh DOES NOT SAY "NOTHING WAS MEASURED" OF A GATE THAT PRINTED ITS OWN RESULTS.
# Any gate exit of 126 or 127 was reported as "the command never executed; NOTHING was measured", including a gate that ran, printed
# "3 checks run" and then met a missing inner tool. The line now says that the gate, or a command inside it, could not be executed, and
# the gate's own output stays above it.
# =============================================================================
case_verify_does_not_say_nothing_was_measured_of_a_gate_that_printed_its_own_results() {
  cf_reset
  local L="verify.sh: a gate that prints and then exits 127 is reported as one whose gate or inner command could not be executed, with its own output kept"
  make_sandbox
  local out rc
  if [ ! -x "$SB_WORK/scripts/verify.sh" ]; then skp "$L" "scripts/verify.sh absent"; teardown; return; fi
  printf '#!/bin/sh\necho "t: 3 checks run"\nnosuchtool-landing-gate\n' > "$SB_WORK/inner-gate"; chmod +x "$SB_WORK/inner-gate"
  _declare_gate 'inner|core|./inner-gate'
  rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 't: 3 checks run' >/dev/null || cf "(prereq) the gate's own output is not in the run: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep '^UNRUNNABLE  inner ' >/dev/null || cf "(prereq) the gate was not reported UNRUNNABLE (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep '^UNRUNNABLE  inner ' | grep -F 'never executed' >/dev/null && cf "(a) the result line says the command never executed, of a gate that printed its own results"
  printf '%s\n' "$out" | grep '^UNRUNNABLE  inner ' | grep -F 'or a command inside it' >/dev/null || cf "(b) the result line does not say the gate or a command inside it could not be executed: $(printf '%s\n' "$out" | grep '^UNRUNNABLE  inner ' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE LANDING SCRIPTS' HEADERS SAY WHAT THEIR EXITS AND REFUSALS DO.
# Four statements that were wrong, held as text: read-verdict.sh names exit 2 (usage) and the trunk-unreadable refusal beside exit 1;
# finish-pr.sh's exit table says a usage error is found after the trunk-copy comparison (so where that refuses the exit is 1);
# its `worktree-not-a-gate-checkout` text no longer says the checkout's tracked verify.sh is what runs; and the landers share "every
# lander", not a count of five typed at its call sites.
# =============================================================================
case_the_landing_scripts_headers_say_what_their_exits_and_refusals_do() {
  cf_reset
  local L="read-verdict.sh and finish-pr.sh headers name their usage exit, the comparison that runs first and no count of landers, and the --worktree refusal does not say the checkout's file runs"
  make_sandbox
  local rv="$SB_WORK/scripts/read-verdict.sh" fp="$SB_WORK/scripts/finish-pr.sh" pr="$SB_WORK/scripts/lib/push-retry.sh"
  if [ ! -f "$rv" ] || [ ! -f "$fp" ]; then skp "$L" "read-verdict.sh or finish-pr.sh absent"; teardown; return; fi
  head -30 "$rv" | grep -F 'exits 2' >/dev/null || cf "(a) read-verdict.sh's header does not name its usage exit (2)"
  head -30 "$rv" | grep -F 'trunk-unreadable' >/dev/null || cf "(a) read-verdict.sh's header does not name trunk-unreadable among its refusals"
  head -30 "$fp" | grep -F 'comparison ran first' >/dev/null || cf "(b) finish-pr.sh's exit table does not say the trunk-copy comparison runs before the options are read"
  grep -F 'is what runs' "$fp" >/dev/null && cf "(c) the worktree-not-a-gate-checkout text still says the checkout's tracked verify.sh is what runs"
  grep -E 'all five landers|the five landers' "$fp" "$pr" >/dev/null 2>&1 && cf "(d) a count of landers is typed in finish-pr.sh or push-retry.sh"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A TERM WHILE THE TRUNK'S QUICK GATE RUNS LEAVES NO WORKTREE BEHIND.
# kit_trunk_gate_check (the gate a move to qa_complete/ runs on the trunk tip when no finish-pr.sh landing vouches for the card) runs it in a
# fresh detached worktree under TMPDIR and removed that worktree only after the gate returned, so a TERM, HUP or INT mid-gate left a full checkout
# and its registration in the repository, run after run. It now removes the worktree on those signals and exits with the signal's status. The caller's
# own signal traps are put back when the check returns.
#   (a) the whole process group is sent TERM while the gate sleeps: TMPDIR holds no move-issue-gate directory and `git worktree list` names none;
#   (b) CONTROL: a gate that passes leaves the same nothing, and the caller's TERM trap is the one it had before.
# =============================================================================
case_a_killed_trunk_gate_leaves_no_worktree_behind() {
  cf_reset
  local L="a TERM to a caller of kit_trunk_gate_check while the trunk's quick gate runs leaves no move-issue-gate worktree in TMPDIR or in git's list; a passing gate leaves none either and restores the caller's TERM trap"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/qa-gate.sh" tmpd="$SB_TMP/tg-tmp" mark="$SB_TMP/tg-started" pid i rc left out
  if [ ! -f "$lib" ] || [ ! -f "$SB_WORK/scripts/verify.sh" ]; then skp "$L" "qa-gate.sh or verify.sh absent"; teardown; return; fi
  mkdir -p "$tmpd"
  printf '#!/usr/bin/env bash\n: > "%s"\nexec sleep 120\n' "$mark" > "$SB_WORK/hang-gate"; chmod +x "$SB_WORK/hang-gate"
  _declare_gate 'hang|core|./hang-gate'
  git -C "$SB_WORK" add -A >/dev/null 2>&1 && sbcommit -q -m "[PM] declare a gate that hangs" >/dev/null 2>&1 \
    || _fixture_die "landing-nits.sh: could not commit the hanging gate"
  ( cd "$SB_WORK" && exec perl -e 'use POSIX; setsid(); exec @ARGV' env -u MOVE_ISSUE_TEST_ALLOW_STUB -u MOVE_ISSUE_GATE_CMD TMPDIR="$tmpd" bash -c '. scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh; kit_trunk_gate_check "$PWD" HEAD "$PWD" "$1" QA' _ "$SB_PREFIX-1" ) > "$SB_TMP/tg.out" 2>&1 &
  pid=$!
  for i in $(seq 1 600); do [ -e "$mark" ] && break; sleep 0.2; done
  if [ ! -e "$mark" ]; then kill -KILL "-$pid" 2>/dev/null; cf "(a) the gate never started within 120 s: $(tail -3 "$SB_TMP/tg.out" | tr '\n' '|' | cut -c1-200)"; finish "$L"; teardown; return; fi
  kill -TERM "-$pid" 2>/dev/null
  for i in $(seq 1 150); do kill -0 "$pid" 2>/dev/null || break; sleep 0.2; done
  if kill -0 "$pid" 2>/dev/null; then kill -KILL "-$pid" 2>/dev/null; cf "(a) the check was still running 30 s after TERM"; fi
  wait "$pid" 2>/dev/null; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a killed check exited 0"
  left="$(ls -d "$tmpd"/move-issue-gate.* 2>/dev/null | tr '\n' ' ')"
  [ -z "$left" ] || cf "(a) the gate's worktree directory was left in TMPDIR: $left"
  git -C "$SB_WORK" worktree list 2>/dev/null | grep 'move-issue-gate' >/dev/null && cf "(a) the gate's worktree is still registered: $(git -C "$SB_WORK" worktree list | grep move-issue-gate | head -1)"
  # (b) a passing gate, and the caller's own TERM trap put back
  _declare_gate 'ok|core|true'
  git -C "$SB_WORK" add -A >/dev/null 2>&1 && sbcommit -q -m "[PM] a gate that passes" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not commit the passing gate"
  mkdir -p "$SB_TMP/tg-tmp2"
  out="$( cd "$SB_WORK" && env -u MOVE_ISSUE_TEST_ALLOW_STUB -u MOVE_ISSUE_GATE_CMD TMPDIR="$SB_TMP/tg-tmp2" bash -c '. scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh; trap "echo CALLER-TERM" TERM; kit_trunk_gate_check "$PWD" HEAD "$PWD" "$1" QA; echo "AFTER: $(trap -p TERM)"' _ "$SB_PREFIX-1" 2>&1 )" || cf "(b control) a passing gate refused the move: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$out" | grep -E "trap -- 'echo CALLER-TERM' (SIG)?TERM" >/dev/null || cf "(b control) the caller's TERM trap is not what it was before the check: $(printf '%s' "$out" | tail -2 | tr '\n' '|' | cut -c1-200)"
  left="$(ls -d "$SB_TMP/tg-tmp2"/move-issue-gate.* 2>/dev/null | tr '\n' ' ')"
  [ -z "$left" ] || cf "(b control) a passing gate left its worktree directory: $left"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PUSH THAT LOSES A REAL SERVER-SIDE RACE IS RETRIED AND LANDS, WHATEVER WORDS THE SERVER USES.
# A lost race is worded by the server: a push whose receive-pack started before another push updated the ref prints
# `! [remote rejected] HEAD -> <trunk> (incorrect old value provided)` on one git, `failed to update ref` or `failed to lock` on another, with none of
# "fetch first", "non-fast-forward" or "cannot lock ref" in it. A retry list of those words stopped such a landing at attempt 1 and left the squash local.
# The rule is inverted: only a refusal known to be final (a hook that declines, a protection, a credential, an unreachable remote) stops at once; everything
# else is retried within the bound.
#   (a) a REAL race: a pre-receive hook holds this push until a second clone's push has landed; this push is retried, rebased and published, whatever git printed;
#   (b) the words a server may use ("incorrect old value provided", "failed to update ref", "failed to lock") and words no list of ours names at all: each is retried once and lands.
# =============================================================================
case_a_push_that_loses_a_real_server_side_race_is_retried_and_lands() {
  cf_reset
  local L="a push held by a pre-receive hook while another clone's push lands is retried and published, and so is a rejection worded 'incorrect old value provided', 'failed to update ref' or 'failed to lock'"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/push-retry.sh" D="$SB_TMP/ln-race" bin="$SB_TMP/ln-bin2" real out rc i apid phrase n
  if [ ! -f "$lib" ]; then skp "$L" "scripts/lib/push-retry.sh absent"; teardown; return; fi
  publish_sandbox
  real="$(command -v git)"
  rm -rf "$D"; mkdir -p "$D"
  git clone --no-local -q "$SB_ORIGIN" "$SB_TMP/ln-other2" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not clone the origin"
  git -C "$SB_TMP/ln-other2" config user.email t@sandbox.invalid; git -C "$SB_TMP/ln-other2" config user.name t
  # (a) the first push to reach the hook takes `held` and waits (at most 30 s) for `go`; any other push passes at once.
  printf '#!/bin/sh\nD=%s\nif mkdir "$D/held" 2>/dev/null; then n=0; while [ ! -e "$D/go" ] && [ "$n" -lt 150 ]; do sleep 0.2; n=$((n+1)); done; fi\nexit 0\n' "'$D'" > "$SB_ORIGIN/hooks/pre-receive"
  chmod +x "$SB_ORIGIN/hooks/pre-receive"
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] local work" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not make the local commit"
  ( cd "$SB_WORK" && env MSG_OK=1 GIT_PUSH_RETRY_SLEEP=0 bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" > "$D/a.out" 2>&1; echo $? > "$D/a.rc" ) &
  apid=$!
  for i in $(seq 1 100); do [ -e "$D/held" ] && break; sleep 0.2; done
  if [ ! -e "$D/held" ]; then touch "$D/go"; kill "$apid" 2>/dev/null; cf "(a) the push under test never reached the hook within 20 s: $(tr '\n' '|' < "$D/a.out" | cut -c1-200)"; finish "$L"; teardown; return; fi
  ( cd "$SB_TMP/ln-other2" && MSG_OK=1 "$real" commit -q --allow-empty -m "[Dev] raced ahead" && "$real" push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1 || cf "(a) the second clone's push did not land"
  : > "$D/go"
  for i in $(seq 1 150); do [ -e "$D/a.rc" ] && break; sleep 0.2; done
  if [ ! -e "$D/a.rc" ]; then kill "$apid" 2>/dev/null; cf "(a) the push under test was still running 30 s after the other landed"; finish "$L"; teardown; return; fi
  wait "$apid" 2>/dev/null
  out="$(cat "$D/a.out")"; rc="$(cat "$D/a.rc")"
  [ "$rc" -eq 0 ] || cf "(a) a push that lost a real race exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  git -C "$SB_ORIGIN" log --format=%s -5 "$SB_TRUNK" 2>/dev/null | grep -F 'local work' >/dev/null || cf "(a) the commit that lost the race did not reach the remote"
  git -C "$SB_ORIGIN" log --format=%s -5 "$SB_TRUNK" 2>/dev/null | grep -F 'raced ahead' >/dev/null || cf "(a) the commit that won the race is gone from the remote"
  # (b) rejections worded in ways no list of ours names: shim `git` to print the words once for the first push, then push for real.
  _ln_shim_dir "$bin"
  cat > "$bin/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *" push "*)
    if [ ! -e "$LN_FLAG" ]; then
      : > "$LN_FLAG"
      echo " ! [remote rejected] HEAD -> $LN_TRUNK ($LN_WORDS)" >&2
      echo "error: failed to push some refs to 'origin'" >&2
      exit 1
    fi ;;
esac
exec "$LN_REAL_GIT" "$@"
SHIM
  chmod +x "$bin/git"
  rm -f "$SB_ORIGIN/hooks/pre-receive"
  for phrase in 'incorrect old value provided' 'failed to update ref' 'failed to lock' 'a rejection whose words no list names'; do
    n="$(printf '%s' "$phrase" | tr -c 'a-z' '_')"
    MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] work after $phrase" >/dev/null 2>&1 || _fixture_die "landing-nits.sh: could not make the local commit"
    rc=0; out="$( cd "$SB_WORK" && env MSG_OK=1 PATH="$bin:$PATH" LN_REAL_GIT="$real" LN_FLAG="$SB_TMP/ln-flag-$n" LN_TRUNK="$SB_TRUNK" LN_WORDS="$phrase" GIT_PUSH_RETRY_SLEEP=0 \
      bash -c '. scripts/lib/push-retry.sh; git_push_with_retry "$PWD" origin "$1"' _ "$SB_TRUNK" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(b) a rejection worded '$phrase' was not retried to a landing (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_ORIGIN" log --format=%s -3 "$SB_TRUNK" 2>/dev/null | grep -F "work after $phrase" >/dev/null || cf "(b) the commit pushed after '$phrase' did not reach the remote"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE CODE QA'S VERDICT WAS GIVEN ON IS THE CODE THAT LANDS. finish-pr.sh read that a PASS exists, never whether the code changed after it. Every commit here carries its own
# date, so the verdict (minute 0) is told from what came before and after it without a sleep. Rows, one card each in one sandbox:
#   (a) a code commit after the PASS: refused, by a landing and by its plan alike, naming what the verdict was given on and the diff to read, not waived by --unchecked; (b) its printed route, followed, lands;
#   (c) an evidence commit after it lands (a document's: the next case); (d) a rebase over a trunk that changed a line beside the branch's, two commits made one: lands;
#   (e) a merge of the trunk that brings another card's code: passes; (e2) the same with a code line of its own in the merge: refused;
#   (f) an amended commit, its author date kept: refused; (g) a reviewed commit taken off the branch: refused; (h) a declared test path alone, under a verdict commit replayed later: refused;
#   (j) git's log of the branch gone, the branch rebased: git cannot tell, refused, also under a --unchecked reason the same-agent check used, unless it names this check: then it lands, the reason in the squash body and on the card; with the log gone too: (k) a merge
#   of the trunk only: passes; (k2) a commit after the PASS: refused, --unchecked or not; (k3) another branch's older code merged in after the PASS: refused;
#   (l) a parent whose slice's code came after the parent's PASS: refused, and passes once the parent's verdict is stated again;
#   (m) a verdict given before the branch had any code: refused; (n) CODE_GLOBS undeclared: a line says the check did not run;
#   (t) a submodule moved after the PASS, where the person's git hides submodules from a diff: refused.
# =============================================================================
_vca_at() { local m="$1" d; shift; d="$((_vca_t0 + m * 60)) +0000"; GIT_AUTHOR_DATE="$d" GIT_COMMITTER_DATE="$d" MSG_OK=1 "$@"; }   # <minute> <command…>, at the case's own clock
_vca_git() { local m="$1"; shift; _vca_at "$m" git -C "$SB_WORK" "$@" >/dev/null 2>&1 || _fixture_die "case_finish_pr_refuses_code_that_changed_after_the_verdict: git $* failed"; }
_vca_put() { mkdir -p "$SB_WORK/$(dirname "$1")"; printf '%s\n' "$2" >> "$SB_WORK/$1"; git -C "$SB_WORK" add "$1" >/dev/null 2>&1; }
_vca_code() { _vca_put "$2" "$3"; _vca_git "$1" commit -q -m "[Dev] $id: ${4:-$3}"; }   # <minute> <path> <line> [<subject>]
_vca_push() { _vca_git "$1" push -q -f origin "$br"; }
_vca_branch() { id="$SB_PREFIX-$1"; br="feature/$id-code"; _vca_git -20 checkout -q -b "$br" "${2:-$SB_TRUNK}"; }   # <n> [<start>]
_vca_verdict() {   # [<pointer and quote>] — the card, its PASS committed at minute 0, on the trunk
  _vca_git 0 checkout -q "$SB_TRUNK"
  seed_issue dev_complete "$id" code chore "Code after the verdict" "$br"
  [ -z "${1:-}" ] || _vca_edit 's/ARCHIVE\.md:1 "[^"]*"/$ENV{NEW}/' "$1"
  printf '\n## Ablation\n\nBroken: the rule\nRed line: not ok 1\n' >> "$SB_WORK/progress/dev_complete/$id-code.md"
  _vca_git 0 add progress; _vca_git 0 commit -q -m "[QA] $id: verdict"; _vca_git 0 push -q origin "$SB_TRUNK"
}
_vca_edit() { NEW="${2:-}" perl -pi -e "$1" "$SB_WORK/progress/dev_complete/$id-code.md"; }   # <perl line> [<$ENV{NEW}>]
_vca_restate() {   # <minute> <perl line> — QA's next commit of the card
  _vca_edit "$2"; _vca_git "$1" commit -q -am "[QA] $id: the table"; _vca_git "$1" push -q origin "$SB_TRUNK"
}
_vca_land() { rm -rf "$SB_TMP/vca-rec"; rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/vca-rec" ./scripts/finish-pr.sh "$id" "$@" 2>&1 )" || rc=$?; }
_vca_tail() { printf '%s' "$out" | grep -vE '^(ABLATION|AGENT|MUTANT)_CHECK' | tr '\n' '|' | cut -c1-600; }
_vca_refused() {   # <row> <rule id>
  [ "$rc" -eq 1 ] || cf "($1) the landing exited $rc, not 1: $(_vca_tail)"
  grep -q "refusal=$2\$" "$SB_TMP/vca-rec"/*.tsv 2>/dev/null || grep -q "refusal=$2[^a-z-]" "$SB_TMP/vca-rec"/*.tsv 2>/dev/null || cf "($1) no progress record carries refusal=$2: $(_vca_tail)"
}
_vca_passes() { { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: PASS' >/dev/null; } || cf "($1) the verdict was not taken as standing (rc=$rc): $(_vca_tail)"; }
_vca_landed() { { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$id-code.md"; } || cf "($1) the card did not land (rc=$rc): $(_vca_tail)"; }
_vca_follow() {   # <row> — runs the command the refusal prints for a local branch that is not the one last fetched
  local cmd; cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(git switch .*\)$/\1/p')"
  { [ -n "$cmd" ] && ( cd "$SB_WORK" && eval "$cmd" ) >/dev/null 2>&1; } || cf "($1) no printed command brings the local branch to the fetched one: ${cmd:-none printed}: $(_vca_tail)"
}
_vca_forget() { rm -f "$SB_WORK/.git/logs/refs/heads/$br" "$SB_WORK/.git/logs/refs/remotes/origin/$br"; [ -z "$(git -C "$SB_WORK" log -g --format=%H "refs/heads/$br" -- 2>/dev/null)" ] || _fixture_die "case_finish_pr_refuses_code_that_changed_after_the_verdict: git still has a log of $br"; }
_vca_many() {   # prints a commit on the trunk that adds more bytes of path than ARG_MAX
  local ix="$SB_TMP/vca-index" blob t n
  blob="$(printf 'x\n' | git -C "$SB_WORK" hash-object -w --stdin)" && n=$(( $(getconf ARG_MAX) / 800 + 100 )) || return 1
  GIT_INDEX_FILE="$ix" git -C "$SB_WORK" read-tree "$SB_TRUNK" || return 1
  LC_ALL=C awk -v b="$blob" -v n="$n" 'BEGIN { d = sprintf("%800s", ""); gsub(/ /, "d", d); for (i = 1; i <= n; i++) printf "100644 %s\tsrc/%s/%d\n", b, d, i }' | GIT_INDEX_FILE="$ix" git -C "$SB_WORK" update-index --index-info || return 1
  t="$(GIT_INDEX_FILE="$ix" git -C "$SB_WORK" write-tree)" && git -C "$SB_WORK" commit-tree -p "$SB_TRUNK" -m many "$t"
}
case_finish_pr_refuses_code_that_changed_after_the_verdict() {
  cf_reset
  local L="finish-pr.sh refuses code that changed after QA's verdict (a new commit, an amended or dropped one, a moved line, a merge with lines of its own, a slice's, all of it removed), in the plan too, prints a route that lands, lands evidence, a rebase and a trunk merge with the same change, and refuses what git cannot tell unless --unchecked says why"
  local id br out rc _vca_t0 tip0 cmd held f
  make_sandbox
  if [ ! -f "$SB_WORK/scripts/finish-pr.sh" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  _vca_t0=$(( $(date +%s) - 7200 ))
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'; _array_set_body "$SB_WORK/scripts/config.sh" TEST_GLOBS '  "test/*"'
  mkdir -p "$SB_WORK/src"; printf '%s\n' one two three four five six seven eight > "$SB_WORK/src/shared.txt"
  _vca_at -60 publish_sandbox

  # (a) and (b)
  _vca_branch 801; _vca_code -10 src/a.txt reviewed; held="$(git -C "$SB_WORK" rev-parse --short=9 HEAD)"; _vca_push -9; _vca_verdict
  _vca_land --dry-run; _vca_passes "a control: nothing after the verdict"
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/a.txt unseen "a late change"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  origin_fetch_or_die; tip0="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
  _vca_land --dry-run; _vca_refused "a, plan" qa-verdict-code-changed
  _vca_land --unchecked "a reason"; _vca_refused "a, --unchecked" qa-verdict-code-changed
  _vca_land; _vca_refused a qa-verdict-code-changed
  origin_fetch_or_die
  { [ "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" = "$tip0" ] && origin_has_path "progress/dev_complete/$id-code.md"; } || cf "(a) a refused landing moved the trunk or the card"
  printf '%s\n' "$out" | grep -F "the branch was at $held and made another change" >/dev/null || cf "(a) the refusal does not say what the verdict was given on: $(_vca_tail)"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(git diff .*\)$/\1/p')"
  ( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd" ) 2>/dev/null | grep -x '+unseen' >/dev/null || cf "(b) the printed diff does not show the late line: ${cmd:-none printed}"
  printf '\n%s: the late change, AC1 walked again\n' "$(printf '%s\n' "$out" | sed -n 's/^ *\(Re-read at [0-9a-f]*\): .*/\1/p')" > "$SB_TMP/vca-line"
  grep -E '^Re-read at [0-9a-f]{9}: the' "$SB_TMP/vca-line" >/dev/null || cf "(b) the refusal prints no line to add: $(_vca_tail)"
  f="$SB_WORK/progress/dev_complete/$id-code.md"
  LC_ALL=C awk -v add="$SB_TMP/vca-line" '{ print } /^\| shadow-check/ { while ((getline l < add) > 0) print l }' "$f" > "$SB_TMP/vca-card" && cat "$SB_TMP/vca-card" > "$f"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(\.\/scripts\/register-commit\.sh .*\)$/\1/p' | sed -n '1p')"
  ( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd" ) >/dev/null 2>&1 || cf "(b) the printed commit of the verdict failed: ${cmd:-none printed}"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1
  _vca_land; _vca_landed b
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1

  # (c) evidence only
  _vca_branch 802; _vca_code -10 src/c.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 11 "dev/evidence/$id/x.txt" proof; _vca_push 12; _vca_git 12 checkout -q "$SB_TRUNK"
  _vca_land; _vca_landed c
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1

  # (d) a rebase, squashed on the way, over a trunk that changed a line two below the branch's and added one above it
  _vca_branch 803; perl -pi -e 's/^three$/THREE/' "$SB_WORK/src/shared.txt"; _vca_git -12 commit -q -am "[Dev] $id: three"; _vca_code -10 src/d.txt reviewed; _vca_push -9; _vca_verdict
  perl -pi -e 's/^one$/zero\none/; s/^five$/FIVE/' "$SB_WORK/src/shared.txt"; _vca_git 10 commit -q -am "[Dev] another card: five"; _vca_git 10 push -q origin "$SB_TRUNK"
  _vca_git 11 checkout -q "$br"; _vca_git 11 rebase -q "$SB_TRUNK"; _vca_git 12 reset -q --soft HEAD~2; _vca_git 12 commit -q -m "[Dev] $id: both"; _vca_push 12; _vca_git 12 checkout -q "$SB_TRUNK"
  [ "$(git -C "$SB_WORK" rev-list --count "$SB_TRUNK..$br")" = 1 ] || _fixture_die "${FUNCNAME[0]}: (d) the branch is not one commit past the trunk"
  _vca_land; _vca_landed d; printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: PASS' >/dev/null || cf "(d) no line says the verdict stands: $(_vca_tail)"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1

  # (e), (e2), (k): a merge of the trunk
  _vca_branch 804; _vca_code -10 src/e.txt reviewed; _vca_push -9; _vca_verdict
  _vca_code 10 src/other.txt "another card's code"; _vca_git 10 push -q origin "$SB_TRUNK"
  _vca_git 11 checkout -q "$br"; _vca_git 11 merge -q --no-edit "$SB_TRUNK"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_passes e
  _vca_forget; _vca_land --dry-run; _vca_passes k
  _vca_branch 805; _vca_code -10 src/e2.txt reviewed; _vca_push -9; _vca_verdict
  _vca_code 10 src/other2.txt "another card's code"; _vca_git 10 push -q origin "$SB_TRUNK"
  _vca_git 11 checkout -q "$br"; _vca_git 11 merge -q --no-edit "$SB_TRUNK"; _vca_put src/e2.txt "a line of the merge's own"; _vca_git 11 commit -q --amend --no-edit; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused e2 qa-verdict-code-changed

  # (f) an amended commit; (g) a dropped one
  _vca_branch 806; _vca_code -10 src/f.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_put src/f.txt unseen; _vca_git 10 commit -q --amend --no-edit --date="$((_vca_t0 - 600)) +0000"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused f qa-verdict-code-changed
  _vca_branch 807; _vca_code -12 src/g.txt first; _vca_code -10 src/g.txt "the fix"; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_git 10 reset -q --hard HEAD~1; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run --unchecked "a reason"; _vca_refused g qa-verdict-code-changed

  # (o) the reviewed line moved; (o2) the same after a merge of a trunk that left this file alone
  _vca_branch 818; perl -pi -e 's/^six$/six\nguard/' "$SB_WORK/src/shared.txt"; _vca_git -10 commit -q -am "[Dev] $id: guard"; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; perl -0pi -e 's/six\nguard\nseven\n/six\nseven\nguard\n/' "$SB_WORK/src/shared.txt"; _vca_git 10 commit -q -am "[Dev] $id: the guard moved"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused o qa-verdict-code-changed
  _vca_code 12 src/other3.txt "another card's code"; _vca_git 12 push -q origin "$SB_TRUNK"
  _vca_git 13 checkout -q "$br"; _vca_git 13 merge -q --no-edit "$SB_TRUNK"; _vca_push 13; _vca_git 13 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused o2 qa-verdict-code-changed

  # (p) a clone that last fetched the branch before Dev's final push, itself before the verdict: it cannot tell; (p2) a commit after the verdict is still refused there;
  # (p3) as (p), the final push an amended commit
  _vca_branch 819; _vca_code -12 src/p.txt first; _vca_push -12; held="$(git -C "$SB_WORK" rev-parse HEAD)"; _vca_code -10 src/p.txt "the fix"; _vca_push -9; _vca_verdict
  _vca_forget; _vca_git 0 update-ref -d "refs/remotes/origin/$br"; _vca_git -11 update-ref --create-reflog -m fetch "refs/remotes/origin/$br" "$held"; _vca_git 5 fetch -q origin
  _vca_land --dry-run; _vca_refused p qa-verdict-code-changed
  printf '%s\n' "$out" | grep "^VERDICT_CODE_CHECK: UNRUNNABLE — this clone had the branch at ${held:0:9}" >/dev/null || cf "(p) nothing says this clone cannot tell: $(_vca_tail)"
  _vca_land --dry-run --unchecked "a reason"; _vca_refused "p, a reason given for the same-agent check" qa-verdict-code-changed
  _vca_land --dry-run --unchecked "VERDICT_CODE_CHECK: a reason"; { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: UNCHECKED — .*a reason' >/dev/null; } || cf "(p, --unchecked) the plan did not pass with the reason (rc=$rc): $(_vca_tail)"
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/p.txt unseen; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; rm -f "$SB_WORK/.git/logs/refs/heads/$br"
  _vca_land --dry-run --unchecked "a reason"; _vca_refused p2 qa-verdict-code-changed
  _vca_branch 825; _vca_code -12 src/p3.txt first; held="$(git -C "$SB_WORK" rev-parse HEAD)"; _vca_put src/p3.txt "the fix"; _vca_git -10 commit -q --amend --no-edit; _vca_push -9; _vca_verdict
  _vca_forget; _vca_git 0 update-ref -d "refs/remotes/origin/$br"; _vca_git -11 update-ref --create-reflog -m fetch "refs/remotes/origin/$br" "$held"; _vca_git 5 fetch -q origin
  _vca_land --dry-run --unchecked "VERDICT_CODE_CHECK: a reason"; { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep "^VERDICT_CODE_CHECK: UNRUNNABLE — this clone had the branch at ${held:0:9}" >/dev/null; } || cf "(p3) a late clone of an amended branch was told that the code changed (rc=$rc): $(_vca_tail)"

  # (s) a local branch left at round one in the clone that fetched, and read, round two: what lands is the local one
  _vca_branch 822; _vca_code -12 src/s.txt "round one"; _vca_push -12; _vca_git -11 checkout -q --detach; _vca_code -10 src/s.txt "round two"; _vca_git -9 push -q origin "HEAD:$br"; _vca_verdict
  _vca_land --dry-run --unchecked "a reason"; _vca_refused s qa-verdict-code-changed
  _vca_follow s; _vca_land --dry-run; _vca_passes "s, after its printed command"
  # (s2) the same where round two replaced round one: the printed command keeps the local commit, and works from the branch's own checkout; (s3) the two logs' entries in one second
  _vca_branch 823; _vca_code -12 src/s2.txt "round one"; held="$(git -C "$SB_WORK" rev-parse HEAD)"; _vca_push -12; _vca_git -11 checkout -q --detach; _vca_git -10 commit -q --amend -m "[Dev] $id: round two"
  _vca_put src/s2.txt "the fix"; _vca_git -10 commit -q --amend --no-edit; _vca_git -9 push -q -f origin "HEAD:$br"; _vca_verdict
  _vca_land --dry-run --unchecked "a reason"; _vca_refused s2 qa-verdict-code-changed
  _vca_git 1 checkout -q "$br"; _vca_land --dry-run; _vca_follow s2; [ -n "$(git -C "$SB_WORK" branch --contains "$held")" ] || cf "(s2) the printed command left the local commit on no branch"
  _vca_git 2 checkout -q "$SB_TRUNK"; _vca_land --dry-run; _vca_passes "s2, after its printed command"
  _vca_branch 824; _vca_code -12 src/s3.txt "round one"; _vca_push -12; _vca_git -12 checkout -q --detach; _vca_code -12 src/s3.txt "round two"; _vca_git -12 push -q origin "HEAD:$br"; _vca_verdict
  _vca_land --dry-run; _vca_refused s3 qa-verdict-code-changed

  # (q) all the code removed, a note left; (q2) a branch of documents alone, one rewritten after the verdict, where git does not know what it held: it cannot tell; (q4) the same of the board's records alone owes nothing
  _vca_branch 820; _vca_code -10 src/q.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_git 10 rm -q src/q.txt; _vca_code 10 docs/q.md "a note"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused q qa-verdict-code-changed
  _vca_branch 821; _vca_code -10 docs/q2.md "a note"; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_put docs/q2.md unread; _vca_git 10 commit -q --amend --no-edit; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_forget
  _vca_land --dry-run; _vca_refused q2 qa-verdict-code-changed
  printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: UNRUNNABLE' >/dev/null || cf "(q2) nothing says the check could not run: $(_vca_tail)"
  _vca_land --dry-run --unchecked "VERDICT_CODE_CHECK: a reason"; { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: UNCHECKED — .*a reason' >/dev/null; } || cf "(q2, --unchecked) the plan did not pass with the reason (rc=$rc): $(_vca_tail)"
  held="$(. "$SB_WORK/scripts/lib/decision-register.sh" && kit_registers_declared "$SB_WORK/scripts/check-board.sh" | sed -n '1s/|.*//p')"
  _vca_branch 827; _vca_put "dev/evidence/$id/x.txt" proof; _vca_put progress.md "a line of the log"; _vca_code -10 "$held" "<!-- a line of the register -->"; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_put "dev/evidence/$id/x.txt" "more proof"; _vca_git 10 commit -q --amend --no-edit; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_forget
  _vca_land --dry-run; _vca_passes q4
  printf '%s\n' "$out" | grep "^VERDICT_CODE_CHECK: PASS — .* changes no code and no document but the board's records" >/dev/null || cf "(q4) the line does not say what was compared: $(_vca_tail)"
  # (q3) a git that fails while it reads the change prints the hash of nothing: that is not "no change"
  out="$( cd "$SB_WORK" && set +eu && . scripts/config.sh && for f in scripts/lib/*.sh; do . "$f"; done >/dev/null 2>&1
    _vcc_change() { git hash-object --stdin < /dev/null; return 1; }
    kit_verdict_code_check "$PWD" "origin/$SB_TRUNK" "$id" "progress/dev_complete/$id-code.md" "$br" "$(git rev-parse "$br")" origin QA 2>&1 )"
  printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: UNRUNNABLE' >/dev/null || cf "(q3) a failed read of the change was taken for no change: $(_vca_tail)"

  # (t) a submodule under CODE_GLOBS moved after the verdict, in a clone whose git hides submodules from a diff
  held="$(git -C "$SB_WORK" rev-parse HEAD)"
  _vca_branch 826; _vca_git -10 update-index --add --cacheinfo "160000,$held,src/sub"; _vca_git -10 commit -q -m "[Dev] $id: a submodule"; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_git 10 update-index --cacheinfo "160000,$(git -C "$SB_WORK" rev-parse HEAD),src/sub"; _vca_git 10 commit -q -m "[Dev] $id: the submodule moved"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_git 11 config diff.ignoreSubmodules all; _vca_land --dry-run; _vca_git 11 config --unset diff.ignoreSubmodules; _vca_refused t qa-verdict-code-changed

  # (r) more paths than one argument list holds, in a commit nothing checks out
  held="$(_vca_many)" || _fixture_die "${FUNCNAME[0]}: (r) the commit of many paths was not made"
  ( . "$SB_WORK/scripts/lib/qa-gate.sh"; _vcc_globs=("src/*"); _vcc_change "$SB_WORK" "$SB_TRUNK" "$held" "$held" ) >/dev/null 2>&1 || cf "(r) git could not read a change of many files"

  # (h) a test path alone, under a verdict whose commit was replayed later (its committer date is minute 15, its author date minute 0)
  _vca_branch 808; _vca_code -10 src/h.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 15 commit -q --amend --no-edit; _vca_git 15 push -q -f origin "$SB_TRUNK"
  _vca_git 10 checkout -q "$br"; _vca_code 10 test/h.txt "a weaker test"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused h qa-verdict-code-changed

  # (j) git's log gone, a rebase; (k2) the same and a new commit
  _vca_branch 813; _vca_code -10 src/j.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_at 11 git -C "$SB_WORK" -c rebase.missingCommitsCheck=ignore rebase -q "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (j) the rebase failed"
  _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_forget
  _vca_land; _vca_refused j qa-verdict-code-changed
  printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: UNRUNNABLE' >/dev/null || cf "(j) nothing says the check could not run: $(_vca_tail)"
  _vca_land --unchecked "QA committed from a terminal"; _vca_refused "j, a reason given for the same-agent check" qa-verdict-code-changed
  { printf '%s\n' "$out" | grep '^AGENT_CHECK: UNCHECKED — QA committed' >/dev/null && printf '%s\n' "$out" | grep -F 'passes AGENT_CHECK too, it names VERDICT_CODE_CHECK' >/dev/null; } || cf "(j) the refusal does not say that the reason was the same-agent check's: $(_vca_tail)"
  _vca_land --unchecked "no hooks here; VERDICT_CODE_CHECK: the old tip's diff was compared by hand"; _vca_landed "j, --unchecked"
  git -C "$SB_ORIGIN" log -1 --format=%b --grep="] $id: .*squash-merge" "$SB_TRUNK" 2>/dev/null | grep -F "VERDICT_CODE_CHECK: UNCHECKED — no hooks here; VERDICT_CODE_CHECK: the old tip's diff was compared by hand" >/dev/null || cf "(j) the squash body does not carry the reason"
  git -C "$SB_ORIGIN" show "$SB_TRUNK:progress/qa_complete/$id-code.md" 2>/dev/null | grep -F "VERDICT_CODE_CHECK: UNCHECKED — no hooks here; VERDICT_CODE_CHECK: the old tip's diff was compared by hand" >/dev/null || cf "(j) the card's Activity does not carry the reason"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1
  _vca_branch 814; _vca_code -10 src/k.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/k.txt unseen; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_forget
  _vca_land --dry-run --unchecked "a reason"; _vca_refused k2 qa-verdict-code-changed

  # (k3) the log gone and a slice's branch, written before the PASS, merged in after it
  _vca_branch 817; _vca_code -10 src/k3.txt reviewed; _vca_push -9; held="$br"
  _vca_git -9 checkout -q -b "$br-side"; _vca_code -8 src/side.txt "never read"; _vca_verdict
  _vca_git 10 checkout -q "$held"; _vca_git 10 merge -q --no-ff --no-edit "$br-side"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_git 11 branch -q -D "$br-side"; _vca_forget
  _vca_land --dry-run; _vca_refused k3 qa-verdict-code-changed

  # (l) a parent and its slices
  mkdir -p "$SB_WORK/progress/subtasks/$SB_PREFIX-815/qa_complete"
  _vca_branch 815; _vca_code -10 src/s1.txt "slice one"; _vca_push -9
  _vca_git -5 checkout -q "$SB_TRUNK"; _seed_subtask "$id" s1 qa_complete one "Slice one" "$br" >/dev/null; _seed_subtask "$id" s2 qa_complete two "Slice two" "$br" >/dev/null; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/s2.txt "slice two"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused l qa-verdict-code-changed
  _vca_restate 15 's/ARCHIVE\.md:1 "condensed index/ARCHIVE.md:1 "index/'
  _vca_land --dry-run; _vca_refused "l, re-quoted alone" qa-verdict-code-changed
  _vca_restate 20 's/assertions removed: none/assertions removed: none, both slices read/'
  _vca_land --dry-run; _vca_passes "l, stated again"

  # (m) a PASS over an empty branch; (n) CODE_GLOBS undeclared
  _vca_branch 816; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/m.txt "all of it"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused m qa-verdict-code-changed
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS; _vca_git 30 commit -q -am "[Dev] undeclare CODE_GLOBS"; _vca_git 30 push -q origin "$SB_TRUNK"
  _vca_git 31 checkout -q "$br"; _vca_git 31 merge -q --no-edit "$SB_TRUNK"; _vca_push 31; _vca_git 31 checkout -q "$SB_TRUNK"
  _vca_land --dry-run
  { [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep '^VERDICT_CODE_CHECK: did not run' >/dev/null; } || cf "(n) with CODE_GLOBS undeclared the plan does not say the check did not run (rc=$rc): $(_vca_tail)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A DOCUMENT THE BRANCH CHANGES IS PART OF WHAT THE VERDICT SAW. The commit guard lets a document the branch already changed commit by itself, so a landing asks of it what it asks
# of code. Same clock and helpers as the case above. Rows:
#   (a) a README the branch changed with its code, edited after the PASS: refused, --unchecked or not, by read-verdict.sh --branch too; the printed route, followed, lands; (b) a document new since the PASS: refused;
#   (c) QA's FAIL on the README, the fix committed on the branch through the hooks, a PASS after it: lands with no conflict, the trunk holding the fix;
#   (d) what a card's branch legitimately gains after a PASS lands: its evidence, progress.md, a declared register's line, its card put back as the merge base had it;
#   (e) a trunk that changed the same document elsewhere, merged in, or (f) rebased over: passes; (g) the merge's own resolution of a line both changed: refused; (h) git's logs gone and a README commit after the PASS: refused.
# =============================================================================
case_finish_pr_refuses_a_document_the_branch_changed_after_the_verdict() {
  cf_reset
  local L="finish-pr.sh refuses a document the branch changed after QA's verdict and prints a route that lands; a README fixed between a FAIL and the next PASS lands with no conflict; evidence, progress.md, a register and a card put back after the PASS, and a trunk merge or rebase that leaves the document's change alone, land without a new verdict"
  local id br out rc _vca_t0 cmd f reg rv v
  make_sandbox
  if [ ! -f "$SB_WORK/scripts/finish-pr.sh" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  _vca_t0=$(( $(date +%s) - 7200 ))
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  reg="$(. "$SB_WORK/scripts/lib/decision-register.sh" && kit_registers_declared "$SB_WORK/scripts/check-board.sh" | sed -n '1s/|.*//p')"
  mkdir -p "$SB_WORK/src"; printf '%s\n' one two three four five six seven eight > "$SB_WORK/GUIDE.md"
  _vca_at -60 publish_sandbox
  _vdc_guide() { perl -pi -e "$2" "$SB_WORK/GUIDE.md"; _vca_git "$1" add GUIDE.md; }   # <minute> <perl line>
  _vdc_card() { _vca_branch "$1"; _vdc_guide -12 's/^three$/THREE/'; _vca_code -10 "src/$1.txt" reviewed; _vca_push -9; }   # <n> — code and the document in one commit
  _vdc_pull() { _vca_git 1 fetch -q origin; _vca_git 1 reset -q --hard "origin/$SB_TRUNK"; }   # whatever the row left, so a red row does not end the case

  # (a)
  _vdc_card 841; _vca_verdict; _vca_land --dry-run; _vca_passes "a control"
  _vca_git 10 checkout -q "$br"; _vdc_guide 10 's/^THREE$/unread/'; _vca_git 10 commit -q -m "[Dev] $id: the guide"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run --unchecked "a reason"; _vca_refused a qa-verdict-code-changed
  rv=0; v="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/vca-rv" ./scripts/read-verdict.sh --check --branch "$id" 2>&1 )" || rv=$?
  { [ "$rv" -eq 3 ] && printf '%s\n' "$v" | grep -F 'would REFUSE this table (qa-verdict-code-changed)' >/dev/null; } || cf "(a) read-verdict.sh --branch does not answer as the landing does (rc=$rv)"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(git diff .*\)$/\1/p')"
  ( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd" ) 2>/dev/null | grep -x '+unread' >/dev/null || cf "(a) the printed diff does not show the document's line: ${cmd:-none printed}"
  printf '\n%s: the guide read again\n' "$(printf '%s\n' "$out" | sed -n 's/^ *\(Re-read at [0-9a-f]*\): .*/\1/p')" > "$SB_TMP/vca-line"
  f="$SB_WORK/progress/dev_complete/$id-code.md"
  LC_ALL=C awk -v add="$SB_TMP/vca-line" '{ print } /^\| shadow-check/ { while ((getline l < add) > 0) print l }' "$f" > "$SB_TMP/vca-card" && cat "$SB_TMP/vca-card" > "$f"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(\.\/scripts\/register-commit\.sh .*\)$/\1/p' | sed -n '1p')"
  ( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd" ) >/dev/null 2>&1 || cf "(a) the printed commit of the verdict failed: ${cmd:-none printed}"
  _vdc_pull; _vca_land; _vca_landed a; _vdc_pull

  # (b)
  _vca_branch 842; _vca_code -10 src/b.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 10 docs/new.md "a note"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused b qa-verdict-code-changed

  # (c) the trunk holds the document as (a) landed it; the FAIL needs no table here, only the fix between the two reads
  _vca_branch 843; _vdc_guide -12 's/^six$/SIXX/'; _vca_code -10 src/c.txt reviewed; _vca_push -9
  _vdc_guide -5 's/^SIXX$/SIX/'
  ( cd "$SB_WORK" && env -u MSG_OK GIT_COMMITTER_DATE="$((_vca_t0 - 300)) +0000" git commit -q -m "[$SB_ROLE] $id: the guide's sentence" ) > "$SB_TMP/vdc-hook" 2>&1 || { cf "(c) the hooks refused the README fix on the branch: $(tr '\n' '|' < "$SB_TMP/vdc-hook" | cut -c1-300)"; _vca_git -5 commit -q -m "[Dev] $id: past the guard"; }
  _vca_push -4; _vca_verdict; _vca_land; _vca_landed c
  git -C "$SB_ORIGIN" show "$SB_TRUNK:GUIDE.md" 2>/dev/null | grep -x SIX >/dev/null || cf "(c) the trunk does not hold the fix"
  _vdc_pull

  # (d)
  _vca_branch 844; _vca_code -10 src/d.txt reviewed; _vca_push -9; _vca_verdict; f="progress/dev_complete/$id-code.md"
  _vca_git 9 checkout -q "$br"; _vca_git 9 merge -q --no-edit "$SB_TRUNK"; _vca_code 10 "dev/evidence/$id/x.txt" proof; _vca_code 10 progress.md "a line of the log"; _vca_code 10 "$reg" "<!-- a line of the register -->"
  _vca_code 10 "$f" "a branch-side line"; _vca_git 11 checkout -q "$SB_TRUNK" -- "$f"; _vca_git 11 commit -q -m "[Dev] $id: the card put back"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_passes "d, the plan"; _vca_land; _vca_landed d; _vdc_pull

  # (e), (f), (g)
  for v in e:845 f:846 g:847; do
    _vca_branch "${v#*:}"; _vdc_guide -12 's/^seven$/SEVEN'"${v#*:}"'/'; _vca_code -10 "src/${v%:*}.txt" reviewed; _vca_push -9; _vca_verdict
    [ "${v%:*}" = g ] && cmd='s/^seven$/the trunk has it/' || cmd='s/^(one|two \d+)$/two '"${v#*:}"'\nadded/'
    _vdc_guide 10 "$cmd"; _vca_git 10 commit -q -m "[Dev] another card: the guide"; _vca_git 10 push -q origin "$SB_TRUNK"; _vca_git 11 checkout -q "$br"
    case "${v%:*}" in
      e) _vca_git 11 merge -q --no-edit "$SB_TRUNK" ;;
      f) _vca_git 11 rebase -q "$SB_TRUNK" ;;
      g) _vca_at 11 git -C "$SB_WORK" merge -q --no-edit "$SB_TRUNK" >/dev/null 2>&1 && _fixture_die "${FUNCNAME[0]}: (g) the merge did not conflict"
         perl -ni -e 'print unless /^(<<<<<<<|=======|>>>>>>>)/' "$SB_WORK/GUIDE.md"; _vca_git 11 commit -q -am "[Dev] $id: merge the trunk" ;;
    esac
    _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_land --dry-run
    if [ "${v%:*}" = g ]; then _vca_refused g qa-verdict-code-changed; else _vca_passes "${v%:*}"; fi
  done

  # (h)
  _vca_branch 848; _vca_code -10 docs/h.md first; _vca_code -10 src/h.txt reviewed; _vca_push -9; _vca_verdict
  _vca_git 10 checkout -q "$br"; _vca_code 10 docs/h.md unread; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"; _vca_forget
  _vca_land --dry-run --unchecked "a reason"; _vca_refused h qa-verdict-code-changed
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A ROW RE-POINTED AFTER THE CODE CHANGED IS NO NEW VERDICT. A line added above a cited one makes the table's quote refusal come first, and the row re-pointed to answer it was read as a
# verdict on the changed code, which then landed with nobody told. Rows, one card each in one sandbox, at the clock of the case above:
#   (a) a line added above the cited one: the quote refusal; the row re-pointed: refused as qa-verdict-code-changed, saying why, and read-verdict.sh --branch says the same; a `Re-read at` line added: it accepts, and the card lands;
#   (b) the cited file renamed and changed, the row's path, line and quote changed before any landing: refused; another word of the table changed: passes, with no `Re-read at` line;
#   (c) the trunk alone moved the cited line, the branch rebased: the row re-pointed alone passes; (d) that landing, its branch held by a worktree outside the project deleted by hand: the plan keeps
#   that registration, a deleted detached worktree's too, and the landing frees and deletes the branch;
#   (e) the row re-pointed to two pointers with a comma, `and` or a dash between them, one with code marks and brackets, or a quote that begins with `word:12`: refused each time (one read as a verdict makes those after it red too); (f) a changed token, a changed
#   word, a new criterion and a `Re-read at` line each state the verdict anew;
#   (g) an `artifact` row whose blob alone is changed after the code changed: refused; (h) the same for each form a `<path> <blob>` pair takes, and a hash outside such a row is still a word.
# =============================================================================
case_finish_pr_takes_a_re_pointed_row_for_no_new_verdict() {
  cf_reset
  local L="finish-pr.sh refuses changed code although QA re-pointed the rows after it (their path, line or quotation), before a landing or after the quote refusal, and lands it once the table states anything more; a row re-pointed over unchanged code lands; read-verdict.sh --branch answers as the landing does; a plan drops no worktree's registration"
  local id br out rc _vca_t0 rv v
  make_sandbox
  if [ ! -f "$SB_WORK/scripts/finish-pr.sh" ]; then skp "$L" "finish-pr.sh absent"; teardown; return; fi
  _vca_t0=$(( $(date +%s) - 7200 ))
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  mkdir -p "$SB_WORK/src"; printf '%s\n' "the first line" "the second line" three four five six > "$SB_WORK/src/shared.txt"
  _vca_at -60 publish_sandbox
  _rpv_read() { rv=0; v="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/vca-rv" ./scripts/read-verdict.sh --check --branch "$id" 2>&1 )" || rv=$?; }
  _rpv_says() { { [ "$rv" -eq "$2" ] && printf '%s\n' "$v" | grep -F "landing gate: would $3" >/dev/null; } || cf "($1) read-verdict.sh --branch exited $rv and does not say $3: $(printf '%s' "$v" | tr '\n' '|' | cut -c1-500)"; }

  # (a)
  _vca_branch 831; _vca_code -10 src/a.txt "the reviewed line"; _vca_push -9; _vca_verdict 'src/a.txt:1 "the reviewed line"'
  _rpv_read; _rpv_says "a control" 0 "ACCEPT this table"
  _vca_git 10 checkout -q "$br"; printf 'unseen\nthe reviewed line\n' > "$SB_WORK/src/a.txt"; _vca_git 10 commit -q -am "[Dev] $id: a line above"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused "a, the quote" qa-verdict-quote-not-found
  _vca_restate 20 's/a\.txt:1 /a.txt:2 /'
  _vca_land --dry-run; _vca_refused "a, re-pointed" qa-verdict-code-changed
  printf '%s\n' "$out" | grep -F 'a row re-pointed since (its path, line, quotation or blob) states no new verdict' >/dev/null || cf "(a) the refusal does not say why the newest commit of the table is no verdict: $(_vca_tail)"
  _rpv_read; _rpv_says "a, re-pointed" 3 "REFUSE this table (qa-verdict-code-changed)"
  _vca_restate 30 's/^(\| shadow-check.*)$/$1\n\nRe-read at the tip: the line above, AC1 walked again/'
  _rpv_read; _rpv_says "a, stated again" 0 "ACCEPT this table"
  _vca_land; _vca_landed "a, stated again"
  git -C "$SB_WORK" pull -q --ff-only >/dev/null 2>&1

  # (b)
  _vca_branch 832; _vca_code -10 src/b.txt "the reviewed line"; _vca_push -9; _vca_verdict 'src/b.txt:1 "the reviewed line"'
  _vca_git 10 checkout -q "$br"; _vca_git 10 rm -q src/b.txt; mkdir -p "$SB_WORK/src"; printf 'unseen\nthe rewritten line\n' > "$SB_WORK/src/b2.txt"; git -C "$SB_WORK" add src/b2.txt >/dev/null 2>&1
  _vca_git 10 commit -q -m "[Dev] $id: renamed"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_restate 20 's/src\/b\.txt:1 "the reviewed line"/src\/b2.txt:2 "the rewritten line"/'
  _vca_land --dry-run; _vca_refused b qa-verdict-code-changed
  _vca_restate 30 's/assertions removed: none/assertions removed: none, b2.txt read whole/'
  _vca_land --dry-run; _vca_passes "b, stated again"

  # (c) and (d)
  _vca_branch 833; perl -pi -e 's/^six$/SIX/' "$SB_WORK/src/shared.txt"; _vca_git -10 commit -q -am "[Dev] $id: six"; _vca_push -9; _vca_verdict 'src/shared.txt:2 "the second line"'
  perl -pi -e 's/^the first line$/zero\nthe first line/' "$SB_WORK/src/shared.txt"; _vca_git 10 commit -q -am "[Dev] another card: zero"; _vca_git 10 push -q origin "$SB_TRUNK"
  _vca_git 11 checkout -q "$br"; _vca_git 11 rebase -q "$SB_TRUNK"; _vca_push 12; _vca_git 12 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused "c, the quote" qa-verdict-quote-not-found
  _vca_restate 20 's/shared\.txt:2 /shared.txt:3 /'
  { git -C "$SB_WORK" worktree add -q "$SB_TMP/rpv-held" "$br" && git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/rpv-loose" && rm -rf "$SB_TMP/rpv-held" "$SB_TMP/rpv-loose"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (d) no deleted worktrees"
  _vca_land --dry-run; _vca_passes c
  [ "$(git -C "$SB_WORK" worktree list --porcelain | grep -c '/rpv-')" -eq 2 ] || cf "(d) the plan dropped a worktree's registration: $(git -C "$SB_WORK" worktree list | tr '\n' '|')"
  _vca_land; _vca_landed c
  git -C "$SB_WORK" rev-parse -q --verify "refs/heads/$br" >/dev/null && cf "(d) a deleted worktree outside the project kept the landed branch: $(_vca_tail)"

  # (e)
  local was='src/e.txt:1 "the reviewed line"' to
  _vca_branch 834; _vca_code -10 src/e.txt "the reviewed line"; _vca_push -9; _vca_verdict "$was"
  _vca_git 10 checkout -q "$br"; printf 'unseen\nthe reviewed line\nmargin:172px at the top\n' > "$SB_WORK/src/e.txt"; _vca_git 10 commit -q -am "[Dev] $id: lines around"; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  for to in 'src/e.txt:2 "the reviewed line", src/e.txt:1 "unseen"' '`src/e.txt:2` ("the reviewed line")' 'src/e.txt:2 "the reviewed line" and src/e.txt:1 "unseen"' \
            'src/e.txt:2 "the reviewed line" — src/e.txt:1 "unseen"' 'src/e.txt:3 "margin:172px at the top"'; do
    WAS="$was" _vca_edit 's/\Q$ENV{WAS}\E/$ENV{NEW}/' "$to"; grep -F "| $to |" "$SB_WORK/progress/dev_complete/$id-code.md" >/dev/null || _fixture_die "${FUNCNAME[0]}: (e) the row was not re-pointed to $to"
    was="$to"; _vca_restate 20 's/^$/$&/'
    _vca_land --dry-run; _vca_refused "e, re-pointed to $to" qa-verdict-code-changed
  done

  # (f)
  _rpv_stated() { bash -c '. "$1/scripts/lib/refuse.sh"; . "$1/scripts/lib/qa-gate.sh"; _vcc_stated "$2"' _ "$SB_WORK" "$1"; }
  local tbl; tbl="$(printf '%s\n' '| AC1 | PASS | file:line | src/e.txt:1 "the reviewed line" |' '| shadow-check | — | — | assertions removed: none |')"
  for to in "${tbl/PASS/FAIL_AC}" "${tbl/none/one, kept}" "$tbl"$'\n| AC2 | PASS | file:line | src/e.txt:1 "the reviewed line" |' "$tbl"$'\n\nRe-read at the tip: the lines around'; do
    { [ -n "$(_rpv_stated "$tbl")" ] && [ "$(_rpv_stated "$to")" != "$(_rpv_stated "$tbl")" ]; } || cf "(f) this is read as the same verdict: $(printf '%s' "$to" | tr '\n' '/')"
  done

  # (g) an artifact row: the code changes, the artefact is committed again and only the row's blob is changed
  local ev sha
  _vca_branch 835; ev="dev/evidence/$id/run.txt"
  _vca_code -10 src/g.txt "the reviewed line"; _vca_push -9
  _vca_git -5 checkout -q "$SB_TRUNK"; mkdir -p "$SB_WORK/dev/evidence/$id"; printf 'run one\n' > "$SB_WORK/$ev"; _vca_git -5 add "$ev"; _vca_git -5 commit -q -m "[QA] $id: the run"
  sha="$(git -C "$SB_WORK" rev-parse "$SB_TRUNK:$ev")"
  _vca_verdict
  _vca_restate 1 "s/^(\\| AC1 .*)\$/\$1\\n| AC2 | PASS | artifact | \`dev\\/evidence\\/$id\\/run.txt\` $sha |/; s/^(- \\[ \\] AC1 .*)\$/\$1\\n- [ ] AC2 — the run is kept./"
  grep -F "| AC2 | PASS | artifact |" "$SB_WORK/progress/dev_complete/$id-code.md" >/dev/null || _fixture_die "${FUNCNAME[0]}: (g) no artifact row"
  _vca_land --dry-run; _vca_passes "g, a control"
  _vca_git 10 checkout -q "$br"; _vca_code 10 src/g.txt unseen; _vca_push 11; _vca_git 11 checkout -q "$SB_TRUNK"
  _vca_land --dry-run; _vca_refused "g, the code changed" qa-verdict-code-changed
  printf 'run two\n' > "$SB_WORK/$ev"; _vca_git 20 add "$ev"
  _vca_restate 20 "s/$sha/$(git -C "$SB_WORK" hash-object "$ev")/"
  _vca_land --dry-run; _vca_refused "g, the blob alone" qa-verdict-code-changed
  _vca_restate 30 's/^(\| shadow-check.*)$/$1\n\nRe-read at the tip: the late line, AC1 and AC2 walked again/'
  _vca_land --dry-run; _vca_passes "g, stated again"

  # (h) the forms a pair takes in a row, and what beside it still states a verdict
  local a b p='dev/evidence/x/run.txt'
  a="$(printf '%040d' 1)"; b="$(printf '%040d' 2)"
  _rpv_row() { printf '| AC1 | PASS | %s | %s |' "$1" "$2"; }
  _rpv_same() {   # <kind> <the cell> <the cell re-pointed>
    { [ -n "$(_rpv_stated "$(_rpv_row "$1" "$2")")" ] && [ "$(_rpv_stated "$(_rpv_row "$1" "$2")")" = "$(_rpv_stated "$(_rpv_row "$1" "$3")")" ]; } \
      || cf "(h) a new verdict is read in a $1 row re-pointed from [$2] to [$3]"
  }
  _rpv_same artifact "$p $a" "$p $b"
  _rpv_same artifact "\`$p\` \`$a\`" "$p $b"
  _rpv_same artifact "$p, $a; q.txt $a" "$p $b"
  _rpv_same artifact "$p $a and q.txt $a" "$p $b"
  _rpv_same artifact "$p $a$(printf '%024d' 3)" "moved/run.txt $b"
  _rpv_same artifact "$p \"the run\" $a" "$p $b"
  _rpv_same '`ruling`' "dev/questions/q.md $a \"said \\\"go\\\"\"" "dev/questions/q.md $b"
  [ "$(_rpv_stated "$(_rpv_row artifact "$p $a")")" != "$(_rpv_stated "$(_rpv_row gate-diff "$p $a")")" ] || cf "(h) the evidence kind is not part of the verdict"
  [ "$(_rpv_stated "$(_rpv_row gate-diff "before $a after $a")")" != "$(_rpv_stated "$(_rpv_row gate-diff "before $a after $b")")" ] || cf "(h) a hash in another kind of row is taken for a pointer"
  [ "$(_rpv_stated "Re-read at $a: the run")" != "$(_rpv_stated "Re-read at $b: the run")" ] || cf "(h) a Re-read line naming a new commit is taken for no new verdict"
  finish "$L"
  teardown
}
