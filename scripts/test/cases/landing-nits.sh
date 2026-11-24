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
# git_push_with_retry sent the push's stderr to /dev/null and called EVERY rejection "remote advanced": a hook or a protection
# rule that refuses the push was retried five times, each time with the wrong diagnosis, and the remote's own message never reached
# the reader. A push is retried only when git says it was rejected because the remote is ahead (non-fast-forward, fetch first).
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
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] local work" >/dev/null 2>&1 || _fixture_die "case_a_push_the_remote_refuses: could not make the local commit"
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
# same race retried in step. A rejection for non-fast-forward is retried after a short random pause (at most GIT_PUSH_RETRY_SLEEP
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
  git clone -q "$SB_ORIGIN" "$SB_TMP/ln-other" >/dev/null 2>&1 || _fixture_die "case_a_push_that_lost_a_race: could not clone the origin"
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
  MSG_OK=1 git -C "$SB_WORK" commit -q --allow-empty -m "[Dev] local work" >/dev/null 2>&1 || _fixture_die "case_a_push_that_lost_a_race: could not make the local commit"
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
  n="$(grep -c . "$slp" 2>/dev/null || true)"
  [ "${n:-0}" -eq 2 ] || cf "(f) ${n:-0} pause(s) for 3 attempts, not 2"
  finish "$L"
  teardown
}
