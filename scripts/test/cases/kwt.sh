# KIT-CLASS: MIXED — self-test harness, watchdog and board-worktree cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/kwt.sh — sourced by scripts/test/run.sh, never run on its own.
# Defects in the stall watchdog (what it says of a future-dated head), in the board worktree library (what an
# interrupted or failed op leaves and says) and in the progress record's read.
# =============================================================================

# _kwt_stall_remote <name> <committer date as 'epoch +0000'> — a bare remote holding one commit with that date, and a clone of it.
_kwt_stall_remote() {
  local bare="$SB_TMP/stall-$1.git" cl="$SB_TMP/stall-$1"
  git init -q --bare "$bare" >/dev/null 2>&1 && git init -q "$cl" >/dev/null 2>&1 || return 1
  GIT_AUTHOR_DATE="$2" GIT_COMMITTER_DATE="$2" git -C "$cl" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m "dated" >/dev/null 2>&1 || return 1
  git -C "$cl" remote add origin "$bare" && git -C "$cl" push -q origin HEAD:refs/heads/work >/dev/null 2>&1 || return 1
  printf '%s' "$cl"
}

# =============================================================================
# CASE — stall.sh TREATS A FUTURE-DATED HEAD AS UNKNOWN AND REFUSES THE OPTIONS IT DOES NOT HAVE.
#   (a) a head dated far in the future is UNKNOWN (exit 1) naming the ref, not "moving" for ever; (b) CONTROL: a head a
#       few minutes ahead (clock skew) is still read as moving;  (c) it reports on its own output and takes no
#       --notify or --session: both are refused as unknown options, exit 2.
# =============================================================================
case_stall_reads_a_future_dated_head_as_unknown_and_refuses_an_unknown_option() {
  cf_reset
  local L="stall.sh reads a head dated far ahead as UNKNOWN and a few minutes ahead as moving, and refuses --notify and --session as unknown options"
  make_sandbox
  local st="$SB_WORK/scripts/stall.sh" old fut near out rc soon
  old="$(_kwt_stall_remote old "1577836800 +0000")" || _fixture_die "case_stall_reads_a_future_dated_head_as_unknown_and_refuses_an_unknown_option: could not make the old remote"
  fut="$(_kwt_stall_remote fut "4070908800 +0000")" || _fixture_die "case_stall_reads_a_future_dated_head_as_unknown_and_refuses_an_unknown_option: could not make the future remote"
  soon="$(perl -e 'print time + 300')"
  near="$(_kwt_stall_remote near "$soon +0000")" || _fixture_die "case_stall_reads_a_future_dated_head_as_unknown_and_refuses_an_unknown_option: could not make the near remote"
  rc=0; out="$( cd "$old" && "$st" --quiet-minutes 60 2>&1 )" || rc=$?
  [ "$rc" -eq 3 ] || cf "(prereq) a head dated 2020 was not STALLED (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$fut" && "$st" --quiet-minutes 60 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a head dated 2099 exited $rc, not 1 (UNKNOWN): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'UNKNOWN' | grep -F 'work' >/dev/null || cf "(a) the answer does not say UNKNOWN and name the ref: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$near" && "$st" --quiet-minutes 60 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b control) a head five minutes ahead (clock skew) was not read as moving (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  local opt
  for opt in "--notify" "--session s"; do
    rc=0; out="$( cd "$old" && "$st" --quiet-minutes 60 $opt 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "(c) '$opt' exited $rc, not the unknown option's 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — stall.sh READS --quiet-minutes WITH LEADING ZEROS AS DECIMAL.
#   Shell arithmetic reads a number with a leading 0 as octal: 08 aborted the run ("value too great for base") and
#   ten written with a leading zero was eight minutes. The head is dated nine minutes ago: (a) 08 is STALLED (exit 3),
#   as 8 is; (b) ten with a leading zero is moving (exit 0); (c) zero, alone or as three zeros, is STALLED.
# =============================================================================
case_stall_reads_quiet_minutes_with_leading_zeros_as_decimal() {
  cf_reset
  local L="stall.sh reads --quiet-minutes 08 as eight minutes and 010 as ten, not as octal, so a head nine minutes old is stalled under 08 and moving under 010"
  make_sandbox
  local st="$SB_WORK/scripts/stall.sh" cl out rc v
  cl="$(_kwt_stall_remote nine "$(( $(date +%s) - 540 )) +0000")" || _fixture_die "case_stall_reads_quiet_minutes_with_leading_zeros_as_decimal: could not make the remote"
  rc=0; out="$( cd "$cl" && "$st" --quiet-minutes 8 2>&1 )" || rc=$?
  [ "$rc" -eq 3 ] || cf "(prereq) a head nine minutes old was not STALLED under 8 (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$cl" && "$st" --quiet-minutes 08 2>&1 )" || rc=$?
  [ "$rc" -eq 3 ] || cf "(a) --quiet-minutes 08 exited $rc, not STALLED's 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$cl" && "$st" --quiet-minutes 010 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --quiet-minutes 010 exited $rc, not moving's 0 (read as eight minutes?): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  for v in 0 000; do
    rc=0; out="$( cd "$cl" && "$st" --quiet-minutes "$v" 2>&1 )" || rc=$?
    [ "$rc" -eq 3 ] || cf "(c) --quiet-minutes $v exited $rc, not STALLED's 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A TERM THAT ENDS AN OP INSIDE `git commit` STILL PRINTS THE UNPUSHED COMMIT.
# kwt_commit records the commit it made after `git commit` returns, so a TERM that landed in that window exited 143
# with a commit in the board worktree and not one word about it. A git shim runs the real commit and then sends TERM to
# the op's own pid, once, for a commit in the board worktree; bash runs the trap when that command returns.
# =============================================================================
case_a_term_inside_the_boards_commit_names_the_unpushed_commit() {
  cf_reset
  local L="a board op ended by TERM while its commit runs prints the unpushed commit and a Next that publishes it, and the next op lands"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-876" out rc=0 bin="$SB_TMP/nk-gitbin" flag="$SB_TMP/nk-termed" real cmds sha
  seed_issue todo "$id" termcommit chore "A card whose op is ended inside its commit"
  publish_sandbox
  real="$(command -v git)"
  mkdir -p "$bin"
  cat > "$bin/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *.kanban-wt*" commit "*)
    if [ ! -e "$NK_FLAG" ]; then
      : > "$NK_FLAG"
      "$NK_REAL_GIT" "$@"; rc=$?
      kill -TERM "$PPID"
      exit $rc
    fi ;;
esac
exec "$NK_REAL_GIT" "$@"
SHIM
  chmod +x "$bin/git"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$bin:$PATH" NK_REAL_GIT="$real" NK_FLAG="$flag" ./scripts/move-issue.sh "$id" in_progress --role Dev --note "ended in its commit" 2>&1 )" || rc=$?
  [ -e "$flag" ] || _fixture_die "case_a_term_inside_the_boards_commit_names_the_unpushed_commit: the shim never saw the board commit, so no TERM was sent"
  [ "$rc" -ne 0 ] || cf "(prereq) the op ended by TERM exited 0"
  [ "$(git -C "$SB_WORK/.kanban-wt" rev-list --count "origin/$SB_TRUNK..HEAD" 2>/dev/null)" = 1 ] || cf "(prereq) no unpushed commit in the kanban worktree, so the TERM did not land after the commit"
  sha="$(git -C "$SB_WORK/.kanban-wt" rev-parse --short HEAD 2>/dev/null)"
  printf '%s\n' "$out" | grep -F "$sha" >/dev/null || cf "the exit text does not name the unpushed commit $sha: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "the exit text prints no Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmds="$(printf '%s\n' "$out" | sed -n 's/^ *\(git -C .*\)$/\1/p' | grep -v 'reset --hard')"
  if [ -z "$cmds" ]; then cf "the exit text prints no git command on a line of its own"; else
    bash -c "$cmds" >/dev/null 2>&1 || cf "a printed command failed: $cmds"
  fi
  git -C "$SB_ORIGIN" log --format=%s -3 "$SB_TRUNK" 2>/dev/null | grep -F 'ended in its commit' >/dev/null || cf "the printed commands did not publish the commit"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "the lock is still there after the op ended"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A BOARD LOCK THAT RECORDS NO HOLDER IS REAPED BY AGE, AND A YOUNG ONE IS LEFT AND NAMES ITS AGE.
# kwt_lock makes the lock with mkdir and then stamps info; a holder killed between the two left a lock with no info, which
# kwt__lock_abandoned never read as abandoned (no pid, host or epoch), while the refusal said age would reap it and to leave it
# alone. The lock directory's own time is now the age when info gives no number. `touch -t` sets that time, on GNU and BSD alike.
#   (a) no info, created long ago: the next move reaps it and lands;  (b) an info from another host whose epoch is not a number,
#   long ago: reaped;  (c) CONTROL: a fresh lock with no info is left in place, and the refusal names its age and prints no removal;
#   (d) an old lock with no info that the reaper cannot remove, though it takes one entry (which resets the directory's time): the
#   refusal says so, prints the removal, the operator's act, and gives the lock's age from before the reap;
#   (e) a reap fails, then the lock is replaced by a live op's: the refusal neither calls it abandoned nor prints its removal;
#   (f) the holder dies mid-wait and the reap then fails part-way (it takes info, so the lock reads young and unrecorded): the
#   removal warning is printed once, and the refusal still names the failed reap and its removal;  (g) the lock the op just made is
#   already stamped by another op: the stamp is not overwritten and the op does not go on.
# =============================================================================
case_a_board_lock_that_records_no_holder_is_reaped_by_age_and_a_young_one_names_its_age() {
  cf_reset
  local L="a board lock with no holder recorded is reaped once old by the lock directory's time, a young one stays and the refusal names its age, one the reaper cannot remove prints the removal while it still reads abandoned and not once a live op holds it, the failed removal warns once whenever it happens, and a lock already stamped is never stamped over"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local a="$SB_PREFIX-881" b="$SB_PREFIX-882" c="$SB_PREFIX-883" d="$SB_PREFIX-884" out rc lock="$SB_WORK/.kanban-wt.lock" root=""
  seed_issue todo "$a" unstamped chore "A card behind a lock with no info"
  seed_issue todo "$b" corrupt chore "A card behind another host's lock with no epoch"
  seed_issue todo "$c" young chore "A card behind a fresh lock with no info"
  seed_issue todo "$d" stuck chore "A card behind a lock the reaper cannot remove"
  publish_sandbox

  # (a) no info, created long ago.
  mkdir "$lock" && touch -t 200001010000 "$lock" || _fixture_die "${FUNCNAME[0]}: (a) could not plant an old lock with no info"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KWT_LOCK_WAIT=3 ./scripts/move-issue.sh "$a" in_progress --role Dev --note "past a lock with no info" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) an old lock with no info was not reaped (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'looked abandoned' >/dev/null || cf "(a) the op did not say it reaped the lock: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/in_progress/$a-unstamped.md" || cf "(a) the card did not reach in_progress/ on the trunk"
  [ ! -e "$lock" ] || cf "(a) the lock is still there after the op ended"
  rm -rf "$lock"   # a lock (a) left must not stand in for (b)'s

  # (b) another host's info with an epoch that is not a number, long ago.
  mkdir "$lock" && printf 'pid=999999\nepoch=x\nhost=elsewhere.invalid\ntoken=x\n' > "$lock/info" && touch -t 200001010000 "$lock" \
    || _fixture_die "${FUNCNAME[0]}: (b) could not plant the lock"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KWT_LOCK_WAIT=3 ./scripts/move-issue.sh "$b" in_progress --role Dev --note "past a corrupt lock" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) an old other-host lock with no usable epoch was not reaped (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/in_progress/$b-corrupt.md" || cf "(b) the card did not reach in_progress/ on the trunk"
  rm -rf "$lock"

  # (c) CONTROL: a fresh lock with no info.
  mkdir "$lock" || _fixture_die "${FUNCNAME[0]}: (c) could not plant a fresh lock"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KWT_LOCK_WAIT=1 KWT_LOCK_STALE=120 ./scripts/move-issue.sh "$c" in_progress --role Dev --note "behind a fresh lock" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a fresh lock with no info was reaped: a holder between its mkdir and its stamp would lose its lock"
  [ -d "$lock" ] || cf "(c) the fresh lock is gone"
  printf '%s\n' "$out" | grep -F 'UNRECORDED' >/dev/null || cf "(c) the refusal does not say the holder is unrecorded: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -E "created [0-9]+s ago, by the lock directory's time" >/dev/null || cf "(c) the refusal does not name the lock's age by the directory's time: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'rm -rf' >/dev/null && cf "(c) a fresh lock is offered for removal: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  rm -rf "$lock"

  # (d) an old lock with no info that the reaper cannot remove (a directory inside it that cannot be emptied).
  if [ "$(id -u)" = 0 ]; then
    root=" — NOT COVERED as root, who removes the lock whatever the modes say: rows (d), (e) and (f)"
  else
    # `gone` is an entry the removal does take, which resets the directory's time: the ages printed are still the lock's from before the reap.
    mkdir -p "$lock/held" && : > "$lock/held/f" && : > "$lock/gone" && chmod 555 "$lock/held" && touch -t 200001010000 "$lock" \
      || _fixture_die "${FUNCNAME[0]}: (d) could not plant a lock the reaper cannot remove"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK KWT_LOCK_WAIT=2 ./scripts/move-issue.sh "$d" in_progress --role Dev --note "behind a stuck lock" 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] || cf "(d) the op moved past a lock that is still there"
    [ ! -e "$lock/gone" ] || _fixture_die "${FUNCNAME[0]}: (d) the reap took no entry, so the row measures nothing"
    printf '%s\n' "$out" | grep -F 'records no holder' | grep -F 'yet the reaper did not remove it' >/dev/null || cf "(d) the refusal does not say the reaper could not remove an unrecorded lock: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-500)"
    { printf '%s\n' "$out" | grep -E '[0-9]{6,}s old\)' >/dev/null && printf '%s\n' "$out" | grep -E 'created [0-9]{6,}s ago' >/dev/null; } \
      || cf "(d) after a reap that took an entry, the refusal gives the lock's age from the time the removal reset, not from before it: $(printf '%s' "$out" | grep -E 's old|s ago' | tr '\n' '|' | cut -c1-400)"
    [ "$(printf '%s\n' "$out" | grep -c 'looked abandoned')" -le 1 ] || cf "(d) the reap warning repeats once a second: $(printf '%s\n' "$out" | grep -c 'looked abandoned') times"
    printf '%s\n' "$out" | grep -E "rm -rf '[^']*\.kanban-wt\.lock'" >/dev/null || cf "(d) the refusal prints no removal command: $(printf '%s' "$out" | grep -F 'Next:' | tail -1 | cut -c1-400)"
    printf '%s\n' "$out" | grep -F 'leave' | grep -F 'alone' >/dev/null && cf "(d) the refusal still says to leave a lock the reaper cannot remove alone"
    chmod 755 "$lock/held"; rm -rf "$lock"
  fi

  # Rows (e)-(g) drive the wait through shims on PATH: `sleep 1` is kwt_lock's wait step and nothing else a plain move runs, and a
  # `mkdir` of the lock path alone is kwt_lock's create. A live holder is a sleep this case started, on this host.
  local sh_dir="$SB_TMP/nk-lock-shims" live real_sleep real_mkdir e="$SB_PREFIX-885" f="$SB_PREFIX-886" g="$SB_PREFIX-887"
  real_sleep="$(command -v sleep)"; real_mkdir="$(command -v mkdir)"
  seed_issue todo "$e" replaced chore "A card behind a lock replaced after a failed reap"
  seed_issue todo "$f" diesmid chore "A card behind a lock whose holder dies mid-wait"
  seed_issue todo "$g" prestamped chore "A card whose claimed lock is already stamped"
  publish_sandbox
  if [ "$(id -u)" != 0 ]; then
    # (e) a reap fails, then the lock is removed by hand and made again by a live op: the refusal must not call that op's lock
    # abandoned or print its removal (the failed reap is about a lock that is gone).
    rm -rf "$sh_dir"; "$real_mkdir" -p "$sh_dir"
    cat > "$sh_dir/sleep" <<'SHIM'
#!/bin/sh
if [ "$*" = 1 ] && [ ! -e "$NK_FLAG" ] && [ -d "$NK_LOCK/held" ]; then
  : > "$NK_FLAG"
  chmod 755 "$NK_LOCK/held"; rm -rf "$NK_LOCK"; mkdir "$NK_LOCK"
  printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=live\n' "$NK_LIVE" "$(date +%s)" "$(hostname 2>/dev/null || echo '?')" > "$NK_LOCK/info"
fi
exec "$NK_REAL_SLEEP" "$@"
SHIM
    chmod +x "$sh_dir/sleep"
    "$real_sleep" 300 & live=$!
    mkdir -p "$lock/held" && : > "$lock/held/f" && chmod 555 "$lock/held" && touch -t 200001010000 "$lock" \
      || _fixture_die "${FUNCNAME[0]}: (e) could not plant a lock the reaper cannot remove"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$sh_dir:$PATH" NK_FLAG="$SB_TMP/nk-e.flag" NK_LOCK="$lock" NK_LIVE="$live" NK_REAL_SLEEP="$real_sleep" KWT_LOCK_WAIT=3 \
      ./scripts/move-issue.sh "$e" in_progress --role Dev --note "behind a replaced lock" 2>&1 )" || rc=$?
    [ -e "$SB_TMP/nk-e.flag" ] || _fixture_die "${FUNCNAME[0]}: (e) the sleep shim never replaced the lock"
    [ "$rc" -ne 0 ] || cf "(e) the op moved past a live op's lock"
    printf '%s\n' "$out" | grep -F 'could not be removed' >/dev/null || cf "(e) the reap did not fail first, so the row measured nothing: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
    printf '%s\n' "$out" | grep -F 'Next:' | grep -F 'rm -rf' >/dev/null && cf "(e) the refusal prints the removal of a live op's lock: $(printf '%s' "$out" | grep -F 'Next:' | tail -1 | cut -c1-400)"
    printf '%s\n' "$out" | grep -F 'yet the reaper did not remove it' >/dev/null && cf "(e) the refusal calls a live op's lock abandoned"
    grep -Fx 'token=live' "$lock/info" >/dev/null 2>&1 || cf "(e) the live op's lock was touched: $(cat "$lock/info" 2>/dev/null | tr '\n' '|')"
    kill "$live" 2>/dev/null; wait "$live" 2>/dev/null; rm -rf "$lock"

    # (f) the holder dies mid-wait and the reap then fails: the removal warning is printed (once), not only on a first-second failure.
    rm -rf "$sh_dir"; "$real_mkdir" -p "$sh_dir"
    cat > "$sh_dir/sleep" <<'SHIM'
#!/bin/sh
if [ "$*" = 1 ] && [ ! -e "$NK_FLAG" ]; then : > "$NK_FLAG"; kill -9 "$NK_LIVE" 2>/dev/null; fi
exec "$NK_REAL_SLEEP" "$@"
SHIM
    chmod +x "$sh_dir/sleep"
    "$real_sleep" 300 & live=$!
    mkdir -p "$lock/held" && : > "$lock/held/f" && chmod 555 "$lock/held" \
      && printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=dies\n' "$live" "$(date +%s)" "$(hostname 2>/dev/null || echo '?')" > "$lock/info" \
      || _fixture_die "${FUNCNAME[0]}: (f) could not plant a live holder's lock the reaper cannot remove"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$sh_dir:$PATH" NK_FLAG="$SB_TMP/nk-f.flag" NK_LIVE="$live" NK_REAL_SLEEP="$real_sleep" KWT_LOCK_WAIT=3 \
      ./scripts/move-issue.sh "$f" in_progress --role Dev --note "behind a holder that dies" 2>&1 )" || rc=$?
    [ -e "$SB_TMP/nk-f.flag" ] || _fixture_die "${FUNCNAME[0]}: (f) the sleep shim never ended the holder"
    [ "$rc" -ne 0 ] || cf "(f) the op moved past a lock that is still there"
    [ "$(printf '%s\n' "$out" | grep -c 'could not be removed')" -eq 1 ] || cf "(f) a reap that failed after the first second warned $(printf '%s\n' "$out" | grep -c 'could not be removed') times, not once"
    printf '%s\n' "$out" | grep -F 'yet the reaper did not remove it' >/dev/null || cf "(f) the refusal does not say the reaper could not remove the dead holder's lock: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-400)"
    wait "$live" 2>/dev/null; chmod 755 "$lock/held"; rm -rf "$lock"
  fi

  # (g) the lock this op just made is already stamped by another op (the reaped-and-remade race, made deterministic by a mkdir
  # shim that stamps it): the op must not overwrite that stamp or go on.
  rm -rf "$sh_dir"; "$real_mkdir" -p "$sh_dir"
  cat > "$sh_dir/mkdir" <<'SHIM'
#!/bin/sh
case "$1" in */.kanban-wt.lock) is_lock=1 ;; *) is_lock=0 ;; esac
if [ "$#" -eq 1 ] && [ "$is_lock" = 1 ] && [ ! -e "$NK_FLAG" ]; then
  "$NK_REAL_MKDIR" "$1" || exit 1
  : > "$NK_FLAG"
  printf 'pid=%s\nepoch=%s\nhost=%s\ntoken=other\n' "$NK_LIVE" "$(date +%s)" "$(hostname 2>/dev/null || echo '?')" > "$1/info"
  exit 0
fi
exec "$NK_REAL_MKDIR" "$@"
SHIM
  chmod +x "$sh_dir/mkdir"
  "$real_sleep" 300 & live=$!
  rm -rf "$lock"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$sh_dir:$PATH" NK_FLAG="$SB_TMP/nk-g.flag" NK_LIVE="$live" NK_REAL_MKDIR="$real_mkdir" KWT_LOCK_WAIT=2 \
    ./scripts/move-issue.sh "$g" in_progress --role Dev --note "into a stamped lock" 2>&1 )" || rc=$?
  [ -e "$SB_TMP/nk-g.flag" ] || _fixture_die "${FUNCNAME[0]}: (g) the mkdir shim never saw the lock's create"
  [ "$rc" -ne 0 ] || cf "(g) the op went on in a lock another op had already stamped"
  grep -Fx 'token=other' "$lock/info" >/dev/null 2>&1 || cf "(g) the op overwrote another op's stamp: $(cat "$lock/info" 2>/dev/null | tr '\n' '|')"
  origin_has_path "progress/in_progress/$g-prestamped.md" && cf "(g) the card reached the trunk under another op's lock"
  kill "$live" 2>/dev/null; wait "$live" 2>/dev/null; rm -rf "$lock" "$sh_dir"
  finish "$L$root"
  teardown
}

# _nk_before_commit_shim <dir> — a git that, the first time it is asked to commit in the board worktree, sends TERM to its parent
# (the op) and fails, so the op ends after it staged its change and before any commit; every other call is the real git.
_nk_before_commit_shim() {
  mkdir -p "$1"
  cat > "$1/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *.kanban-wt*" commit "*)
    if [ ! -e "$NK_FLAG" ]; then
      : > "$NK_FLAG"
      kill -TERM "$PPID"
      exit 1
    fi ;;
esac
exec "$NK_REAL_GIT" "$@"
SHIM
  chmod +x "$1/git"
}

# _nk_put_back <label> <out> <rc> — the assertions every signal row makes: the op did not succeed, the board worktree holds no
# uncommitted tracked change, it said so, and the lock is released.
_nk_put_back() {
  [ -e "$NK_FLAG" ] || _fixture_die "${FUNCNAME[1]}: ($1) the shim never saw the board commit, so no TERM was sent"
  [ "$3" -ne 0 ] || cf "($1) the op ended by TERM before its commit exited 0"
  [ -z "$(git -C "$SB_WORK/.kanban-wt" status --porcelain --untracked-files=no 2>/dev/null)" ] \
    || cf "($1) the board worktree still holds the op's uncommitted change: $(git -C "$SB_WORK/.kanban-wt" status --porcelain --untracked-files=no | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$2" | grep -F 'put back as its sync left it' >/dev/null || cf "($1) the op did not say it put the board worktree back: $(printf '%s' "$2" | tail -4 | tr '\n' '|' | cut -c1-300)"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "($1) the lock is still there after the op ended"
}

# =============================================================================
# CASE — A BOARD OP ENDED BEFORE ITS COMMIT PUTS THE BOARD WORKTREE BACK, AND NEVER STATE IT FOUND.
# A TERM between an op's first write into the board worktree (a git mv, a copied path) and its commit left that change staged, and
# every later board op refused kanban-sync-dirty, whose Next gave only hand routes. kwt_unlock now resets the board worktree on the way
# out when the op's own sync left it clean; a sync that refused over what it found never arms that, and the refusal names --discard-dirty.
#   (a) move-issue.sh, (b) subtask.sh move, (c) register-commit.sh: ended before the commit, the worktree is clean, the lock released,
#   nothing reached the trunk, and the next op lands without --discard-dirty;  (d) CONTROL: dirt made before an op is refused and left
#   exactly as it was, and the Next names --discard-dirty for move-issue.sh and archive.sh --apply, and the commands that take it for
#   archive.sh's preview, which does not (refused as a usage error); the flag then clears it;  (e) CONTROL: finish-pr.sh ended after its squash is still put back by its own _squash_reset, before
#   kwt_unlock, which then finds nothing to drop.
# =============================================================================
case_a_board_op_ended_before_its_commit_puts_the_board_worktree_back_and_never_state_it_found() {
  cf_reset
  local L="a board op ended by TERM before its commit leaves the board worktree as its sync left it and the next op lands, dirt made before an op is refused and kept with a Next naming --discard-dirty, and finish-pr.sh's squash reset is unchanged"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/docs"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  printf 'one\n' > "$SB_WORK/docs/a.md"
  local id="$SB_PREFIX-885" id2="$SB_PREFIX-886" pid="$SB_PREFIX-887" out rc bin="$SB_TMP/nk-before-commit" real kw="$SB_WORK/.kanban-wt" dirt
  seed_issue todo "$id" "$GQ_E" chore "A card whose move is ended before its commit"
  seed_issue todo "$id2" afterdirt chore "A card moved over dirt made before the op"
  seed_issue todo "$pid" parent chore "A parent whose slice move is ended before its commit"
  publish_sandbox
  real="$(command -v git)"
  _nk_before_commit_shim "$bin"

  # (a) move-issue.sh
  NK_FLAG="$SB_TMP/nk-flag-a"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$bin:$PATH" NK_REAL_GIT="$real" NK_FLAG="$NK_FLAG" ./scripts/move-issue.sh "$id" in_progress --role Dev --note "ended before its commit" 2>&1 )" || rc=$?
  _nk_put_back a "$out" "$rc"
  printf '%s\n' "$out" | grep -F 'put back as its sync left it' | grep -F "progress/todo/$id-$GQ_E.md" >/dev/null || cf "(a) the note does not name the dropped change's card, whose name git would quote, as it is on disk: $(printf '%s' "$out" | grep -F 'put back' | cut -c1-300)"
  origin_has_path "progress/todo/$id-$GQ_E.md" || cf "(a) the card left todo/ on the trunk although the move was ended before its commit"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "the move again" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the next move was refused (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/in_progress/$id-$GQ_E.md" || cf "(a) the next move did not reach in_progress/ on the trunk"

  # (b) subtask.sh move. Each row starts from a clean board worktree, so a row that fails cannot abort the next one's set-up.
  git -C "$kw" reset -q --hard HEAD >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/subtask.sh new "$pid" s1 slice --title "A slice" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: (b) subtask.sh new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  NK_FLAG="$SB_TMP/nk-flag-b"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$bin:$PATH" NK_REAL_GIT="$real" NK_FLAG="$NK_FLAG" ./scripts/subtask.sh move "$pid-s1" in_progress --role Dev --note "ended before its commit" 2>&1 )" || rc=$?
  _nk_put_back b "$out" "$rc"
  origin_has_path "progress/subtasks/$pid/todo/$pid-s1-slice.md" || cf "(b) the slice left todo/ on the trunk although its move was ended before its commit"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/subtask.sh move "$pid-s1" in_progress --role Dev --note "the move again" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the next slice move was refused (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"

  # (c) register-commit.sh
  git -C "$kw" reset -q --hard HEAD >/dev/null 2>&1
  git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1
  printf 'two\n' >> "$SB_WORK/docs/a.md"
  NK_FLAG="$SB_TMP/nk-flag-c"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK PATH="$bin:$PATH" NK_REAL_GIT="$real" NK_FLAG="$NK_FLAG" ./scripts/register-commit.sh --role PM --message "ended before its commit" docs/a.md 2>&1 )" || rc=$?
  _nk_put_back c "$out" "$rc"
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:docs/a.md" 2>/dev/null)" = one ] || cf "(c) the trunk's docs/a.md changed although the landing was ended before its commit"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/register-commit.sh --role PM --message "the landing again" docs/a.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) the next register-commit.sh was refused (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"

  # (d) CONTROL: dirt made before the op is the op's to refuse over and leave.
  git -C "$kw" reset -q --hard HEAD >/dev/null 2>&1
  dirt="progress/todo/$id2-afterdirt.md"
  [ -f "$kw/$dirt" ] || _fixture_die "${FUNCNAME[0]}: (d) no $dirt in the board worktree to dirty"
  printf 'a hand edit made before the op\n' >> "$kw/$dirt"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id2" in_progress --role Dev --note "over dirt" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(d) the move ran over dirt made before it"
  printf '%s\n' "$out" | grep -F 'uncommitted tracked changes' >/dev/null || cf "(d) the move did not refuse over the dirt (kanban-sync-dirty): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  git -C "$kw" diff -- "$dirt" 2>/dev/null | grep -F 'a hand edit made before the op' >/dev/null || cf "(d) the dirt made before the op is gone: the op reset state it found"
  printf '%s\n' "$out" | grep -F 'put back as its sync left it' >/dev/null && cf "(d) the refused op says it put the board worktree back"
  printf '%s\n' "$out" | grep -F 're-run this same command with --discard-dirty' >/dev/null || cf "(d) the refusal's Next does not name --discard-dirty for move-issue.sh: $(printf '%s' "$out" | grep -F 'no other lane' | cut -c1-300)"
  # archive.sh --apply takes the flag (its own killed sweep has no other op to re-run); its preview, which changes nothing, does not, and names those that do.
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ARCHIVE_ROLE=PM ./scripts/archive.sh --apply 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'uncommitted tracked changes' >/dev/null || cf "(d) archive.sh --apply did not refuse over the dirt: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 're-run this same command with --discard-dirty' >/dev/null \
    || cf "(d) archive.sh --apply's refusal does not name --discard-dirty for itself: $(printf '%s' "$out" | grep -F 'no other lane' | cut -c1-300)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/archive.sh 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F 'this command does not take --discard-dirty; move-issue.sh, finish-pr.sh, register-commit.sh, subtask.sh and archive.sh --apply do' >/dev/null \
    || cf "(d) archive.sh's preview does not name the commands that take --discard-dirty: $(printf '%s' "$out" | grep -F 'no other lane' | cut -c1-300)"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/archive.sh --discard-dirty 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "(d) archive.sh --discard-dirty without --apply was not refused as a usage error (rc=$rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-300)"
  git -C "$kw" diff -- "$dirt" 2>/dev/null | grep -F 'a hand edit made before the op' >/dev/null || cf "(d) archive.sh reset the dirt it found"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ARCHIVE_ROLE=PM ./scripts/archive.sh --apply --discard-dirty 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) archive.sh --apply --discard-dirty, the route its refusal names, was refused (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  git -C "$kw" diff --quiet -- "$dirt" 2>/dev/null || cf "(d) archive.sh --apply --discard-dirty left the dirt"
  printf 'a hand edit made before the op\n' >> "$kw/$dirt"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id2" in_progress --role Dev --note "over dirt, discarded" --discard-dirty 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the named route, the same command with --discard-dirty, was refused (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-300)"
  teardown

  # (e) CONTROL: finish-pr.sh ended after its squash.
  make_sandbox
  local fp="$SB_WORK/scripts/finish-pr.sh" bin2="$SB_TMP/nk-squash"
  seed_issue dev_complete "$SB_PREFIX-888" squashterm chore "A landing ended after its squash" "feature/$SB_PREFIX-888-squashterm"
  publish_sandbox
  seed_branch "$SB_PREFIX-888" squashterm SQUASHTERM.txt
  real="$(command -v git)"
  mkdir -p "$bin2"
  cat > "$bin2/git" <<'SHIM'
#!/bin/sh
case " $* " in
  *.kanban-wt*" merge --squash "*)
    "$NK_REAL_GIT" "$@"; rc=$?
    kill -TERM "$PPID"
    exit $rc ;;
esac
exec "$NK_REAL_GIT" "$@"
SHIM
  chmod +x "$bin2/git"
  rc=0; out="$( cd "$SB_WORK" && env PATH="$bin2:$PATH" NK_REAL_GIT="$real" "${FPR_STUB[@]}" "$fp" "$SB_PREFIX-888" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(e) the landing ended by TERM exited 0"
  [ -z "$(git -C "$SB_WORK/.kanban-wt" status --porcelain 2>/dev/null)" ] || cf "(e) the board worktree holds the squash's staged change"
  printf '%s\n' "$out" | grep -F 'put back as its sync left it' >/dev/null && cf "(e) kwt_unlock found the squash to drop: finish-pr.sh's own _squash_reset did not run first"
  [ ! -d "$SB_WORK/.kanban-wt.lock" ] || cf "(e) the board lock was not released"
  git -C "$SB_ORIGIN" ls-tree --name-only -r "$SB_TRUNK" 2>/dev/null | grep -x 'SQUASHTERM.txt' >/dev/null && cf "(e) the change reached the trunk although the landing was ended before its commit"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE FAILED-PUBLISH TEXT AND THE UNPUSHED-COMMIT REFUSAL NAME THE ROUTE THAT DISCARDS AN OP'S OWN COMMIT.
# After a push that failed, the only named routes were a hand rebase and `ask`; the command that lets a re-run succeed,
# `reset --hard <remote>/<trunk>` on the board worktree, was never printed, so a successor stalled on a commit that was
# the failed op's own. The route is offered only for commits that are one op's own and whose command is still known.
#   (a) the failed op's text carries it;  (b) so does the next op's refusal over that commit;
#   (c) CONTROL: run as printed, then the same command again, the move lands.
# =============================================================================
case_a_failed_publish_and_the_unpushed_refusal_name_the_discard_route() {
  cf_reset
  local L="a failed publish and the next op's unpushed-commit refusal both print the command that discards the op's own commit, and running it lets the same command land"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-877" out rc url0 cmd
  seed_issue todo "$id" discard chore "A card whose publish fails"
  publish_sandbox
  url0="$(git -C "$SB_WORK" remote get-url origin)"
  git -C "$SB_WORK" remote set-url origin "file://$SB_TMP/gone-$RANDOM.git" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "the push fails" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) the move with an unreachable remote exited 0"
  printf '%s\n' "$out" | grep -E "reset --hard origin/$SB_TRUNK" >/dev/null || cf "(a) the failed-publish text names no discard route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  { printf '%s\n' "$out" | grep -F "the operator's act is to discard them" >/dev/null && printf '%s\n' "$out" | grep -F 'and yours then to run that command again' >/dev/null; } \
    || cf "(a) the failed-publish text does not say the discard is the operator's and the re-run the reader's: $(printf '%s' "$out" | grep -F 'one op' | cut -c1-300)"
  git -C "$SB_WORK" remote set-url origin "$url0" >/dev/null 2>&1
  # This case holds the refusal of a commit no record names (an op of an earlier kit, or a lost record); a recorded one is published by the next sync, which landing-remainder.sh's case covers.
  rm -f "$(git -C "$SB_WORK/.kanban-wt" rev-parse --absolute-git-dir)/kit-pending"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "the push fails" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) the next op ran over the unpushed commit"
  printf '%s\n' "$out" | grep -F 'NOT on origin' >/dev/null || cf "(prereq) the unpushed-commit refusal did not fire: $(printf '%s' "$out" | tail -4 | tr '\n' '|')"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(git -C .*reset --hard .*\)$/\1/p' | head -1)"
  if [ -z "$cmd" ]; then cf "(b) the unpushed-commit refusal names no discard route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; else
    bash -c "$cmd" >/dev/null 2>&1 || cf "(c) the printed discard command failed: $cmd"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "the push fails" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(c control) the same command after the discard was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE NEXT THAT SETS AN UNREGISTERED .kanban-wt ASIDE DOES NOT LEAVE AN UNTRACKED, UNIGNORED DIRECTORY.
# It moved the directory to `.kanban-wt.stale-<time>` at the repository root, which no ignore line covers, so the next
# `git status` listed it and a blanket `git add -A` would have carried a board worktree's contents into a commit. After a project folder rename
# the registration holds the only reference to a commit the board worktree never published, and an op that prunes it loses the commit:
#   (r) the folder renamed: the next op links the board worktree again (git lists it where it now is), publishes the commit and lands, and leaves another worktree's registration to be repaired;
#   (s) renamed, and the board worktree's .git file lost, so nothing can be linked: refused, the SAME way twice, naming the commit and the branch that keeps
#       it; the commit is still registered after both; the printed commands run, the op lands and the branch holds the commit;
#   (t) the board worktree's folder deleted over an unpublished commit: refused, and `git worktree prune`, as printed, lets the op land;
#   (u) a COPIED project folder whose original is still there: the original's board worktree stays the original's;
#   (v) that copy, with its own remote and its own board worktree, renamed: it is linked again, and the original's next op still publishes to the original's remote;
#   (x) that copy with a sound board worktree of its own, whose registry still holds the renamed original's, with a commit unpublished when it was copied: it is not
#       refused, and the registration stays;
#   (y) a symbolic link left at the project's old path: the op goes on, as `check-board.sh` [f2] reads it;
#   (w) a link cut short after its first half (the .git file written, the registry not): the next op finishes it, and git lists the board worktree where it now is.
# =============================================================================
case_the_unregistered_kanban_worktrees_next_moves_it_where_git_status_does_not_see_it() {
  cf_reset
  local L="the Next of kanban-wt-unregistered sets the directory aside where git status does not list it, loses nothing it still holds, and the same command then lands; after a project folder rename the op links the board worktree again and publishes its commit, and where it cannot, or the folder is gone, every refusal names that commit and how to keep it, and nothing prunes it"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-878" out rc cmd dest st
  seed_issue todo "$id" stale chore "A card moved with a stray worktree directory"
  publish_sandbox
  mkdir -p "$SB_WORK/.kanban-wt" && printf 'left behind\n' > "$SB_WORK/.kanban-wt/note.txt"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "stray" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) an unregistered .kanban-wt did not stop the op"
  cmd="$(printf '%s\n' "$out" | sed -n "s/.*\(mv '[^']*' '[^']*'\).*/\1/p" | head -1)"
  if [ -z "$cmd" ]; then cf "(prereq) the Next prints no mv command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; else
    bash -c "$cmd" >/dev/null 2>&1 || cf "the printed mv failed: $cmd"
    dest="$(printf '%s' "$cmd" | sed "s/^mv '[^']*' '\([^']*\)'.*/\1/")"
    [ -f "$dest/note.txt" ] || cf "the directory's contents are not where the Next said it put them: $dest"
    st="$(git -C "$SB_WORK" status --porcelain --untracked-files=all 2>/dev/null | grep -F 'stale' || true)"
    [ -z "$st" ] || cf "git status lists the set-aside directory: $st"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" in_progress --role Dev --note "stray" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(control) the op after the printed mv was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  # (r) renamed: linked again, and the commit the registration alone held is on the trunk with the op's own
  local kw="$SB_WORK/.kanban-wt" lost lostx ren="$SB_WORK-renamed" cp="$SB_WORK-copied" n k1="" k2=""
  _kwt_strand() {   # <dir> — a card's board change committed in the board worktree and never pushed
    printf -- '- 2026-01-02 [Dev] %s\n' "$2" >> "$1/.kanban-wt/progress/in_progress/$id-stale.md"
    MSG_OK=1 git -C "$1/.kanban-wt" commit -q --no-verify -am "[Dev] $id: $2" >/dev/null 2>&1 || _fixture_die "case_the_unregistered_kanban_worktrees_next: could not commit in the board worktree"
    lost="$(git -C "$1/.kanban-wt" rev-parse HEAD)"
    printf '%s\t%s\t1\tmove-issue.sh\torigin\t%s\tx\n' "$lost" "$lost~1" "$SB_TRUNK" >> "$(git -C "$1/.kanban-wt" rev-parse --absolute-git-dir)/kit-pending"
  }
  _kwt_linked() {   # <dir> <row> — the registry's half of the link: git lists the board worktree where it now is, and not as prunable
    local l at="" got=no
    while IFS= read -r l; do
      case "$l" in
        "worktree "*) at=""; [ ! "${l#worktree }" -ef "$1/.kanban-wt" ] || { at=1; got=yes; } ;;
        prunable*)    [ -z "$at" ] || got=prunable ;;
      esac
    done <<< "$(git -C "$1" worktree list --porcelain 2>/dev/null)"
    [ "$got" = yes ] || cf "($2) after the op git does not list the board worktree at $1/.kanban-wt, or calls it prunable ($got): $(git -C "$1" worktree list --porcelain 2>&1 | grep -E '^(worktree|prunable)' | tr '\n' '|' | cut -c1-400)"
  }
  _kwt_strand "$SB_WORK" "stranded r"
  git -C "$SB_WORK" worktree add -q --detach "$SB_WORK/.worktrees/leg" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (r) no second worktree"
  mv "$SB_WORK" "$ren" || _fixture_die "${FUNCNAME[0]}: (r) could not rename the project folder"
  rc=0; out="$( cd "$ren" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after a rename" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(r) an op after the project folder was renamed exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'Note: the project folder was renamed or moved' >/dev/null || cf "(r) the op does not say it linked the board worktree again: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$ren" merge-base --is-ancestor "$lost" "origin/$SB_TRUNK" 2>/dev/null || cf "(r) the commit the board worktree had not published is not on the trunk after the op"
  _kwt_linked "$ren" r
  printf '%s\n' "$out" | grep -F 'git worktree repair <its path>' >/dev/null || cf "(r) the op does not say what the folder's other worktrees need"
  git -C "$ren" worktree list --porcelain | grep -F '/.worktrees/leg' >/dev/null || cf "(r) the op dropped the registration of another worktree inside the renamed folder"
  if [ ! -f "$ren/.kanban-wt/.git" ] || ! git -C "$ren/.kanban-wt" rev-parse HEAD >/dev/null 2>&1; then   # (r) failed: a fresh board worktree, so (s) and (t) are still read
    rm -rf "$ren/.kanban-wt"; git -C "$ren" worktree prune
    ( cd "$ren" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "fresh" ) >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: no fresh board worktree for (s)"
  fi
  # (s) renamed, and nothing left to link with
  _kwt_strand "$ren" "stranded s"
  rm -rf "$SB_WORK"; mv "$ren" "$SB_WORK" && rm -f "$kw/.git" || _fixture_die "${FUNCNAME[0]}: (s) could not rename the project folder back"
  for n in 1 2; do
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after s" 2>&1 )" || rc=$?
    [ "$rc" -eq 1 ] || cf "(s) op $n over a board worktree that cannot be linked exited $rc, not 1"
    printf '%s\n' "$out" | grep -F 'Error:' | grep -F "$lost" >/dev/null || cf "(s) refusal $n does not name the commit only the registration holds ($lost): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
    printf '%s\n' "$out" | grep -F "git branch kanban-wt-rescue-${lost:0:9} $lost" >/dev/null || cf "(s) refusal $n does not print the branch that keeps the commit"
    printf '%s\n' "$out" | grep -E "git branch kanban-wt-rescue-[0-9a-f]+ $lost\$" >/dev/null || cf "(s) refusal $n runs its branch command into the text after it"
    printf '%s\n' "$out" | grep -F 'loses nothing' >/dev/null && cf "(s) refusal $n says moving the folder aside loses nothing, over a commit that would be lost"
    git -C "$SB_WORK" worktree list --porcelain | grep -F "HEAD $lost" >/dev/null || cf "(s) after refusal $n git no longer has the registration that holds $lost"
  done
  k1="$(printf '%s\n' "$out" | sed -n 's/.*\(git branch kanban-wt-rescue-[0-9a-f]* [0-9a-f]*\).*/\1/p' | head -1)"
  k2="$(printf '%s\n' "$out" | sed -n "s/.*\(mv '[^']*' '[^']*'\).*/\1/p" | head -1)"
  if [ -z "$k1" ] || [ -z "$k2" ]; then cf "(s) the Next prints no branch or no mv command"; else
    ( cd "$SB_WORK" && bash -c "$k1" && bash -c "$k2" ) >/dev/null 2>&1 || cf "(s) the printed commands failed: $k1; $k2"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after s" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(s) the op after the printed commands was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ "$(git -C "$SB_WORK" rev-parse -q --verify "kanban-wt-rescue-${lost:0:9}")" = "$lost" ] || cf "(s) no branch holds the commit after the printed commands"
  fi
  # (t) the folder deleted over a commit nothing else holds
  if [ -f "$kw/.git" ]; then
    _kwt_strand "$SB_WORK" "stranded t"; rm -rf "$kw"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after t" 2>&1 )" || rc=$?
    { [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -F 'Error:' | grep -F "$lost" >/dev/null; } || cf "(t) an op over a deleted board worktree that held an unpublished commit exited $rc and did not name it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    printf '%s\n' "$out" | grep -F 'git worktree prune' >/dev/null || cf "(t) the refusal does not say how to drop the commit instead"
    git -C "$SB_WORK" worktree prune
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after t" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(t) the op after the printed prune was refused (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    # (u) a copy beside its original, taken over an unpublished commit
    _kwt_strand "$SB_WORK" "stranded x"; lostx="$lost"
    cp -R "$SB_WORK" "$cp"
    rc=0; out="$( cd "$cp" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "in the copy" 2>&1 )" || rc=$?
    printf '%s\n' "$out" | grep -F 'exists but is not a registered worktree' >/dev/null || cf "(u) an op in a copied project folder did not refuse over the copied board worktree (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_WORK" worktree list --porcelain | grep -F "/${SB_WORK##*/}/.kanban-wt" >/dev/null || cf "(u) the original project no longer has its own board worktree registered"
    # (v) the copy renamed: its registry still lists the original's worktrees
    local orem="$SB_TMP/copied.remote.git" cp2="$cp-renamed" adm oid
    cp -R "$(git -C "$SB_WORK" remote get-url origin)" "$orem" && git -C "$cp" remote set-url origin "$orem" || _fixture_die "${FUNCNAME[0]}: (v) no remote for the copy"
    cmd="$(printf '%s\n' "$out" | sed -n "s/.*\(mv '[^']*' '[^']*'\).*/\1/p" | head -1)"
    ( cd "$cp" && bash -c "${cmd:-false}" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "in the copy" ) >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (v) the copy got no board worktree of its own"
    oid="$(cat "$kw/.git")"
    mv "$cp" "$cp2"
    rc=0; out="$( cd "$cp2" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "in the renamed copy" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(v) an op in the renamed copy exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ "$(cat "$kw/.git")" = "$oid" ] || cf "(v) an op in the renamed copy re-pointed the original's board worktree: '$oid' became '$(cat "$kw/.git")'"
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "only the original" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(v) the original's next op exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    git -C "$(git -C "$SB_WORK" remote get-url origin)" grep -qF "only the original" "$SB_TRUNK" -- progress/ || cf "(v) the original's op exited $rc and its own remote does not hold the change"
    git -C "$orem" grep -qF "only the original" "$SB_TRUNK" -- progress/ && cf "(v) the original's op published on the copy's remote"
    # (x) the original renamed away from under the copy's registry
    mv "$SB_WORK" "$ren"
    rc=0; out="$( cd "$cp2" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "in the sound copy" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(x) a copy with a sound board worktree exited $rc once its original was renamed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    git -C "$cp2" worktree list --porcelain | grep -F "HEAD $lostx" >/dev/null || cf "(x) the op dropped the registration that holds $lostx in the copy"
    # (y) a link at the old path
    ln -s "$ren" "$SB_WORK"
    rc=0; out="$( cd "$ren" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "beside a link" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(y) an op beside a link at the project's old path exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    rm -f "$SB_WORK"; mv "$ren" "$SB_WORK" || _fixture_die "${FUNCNAME[0]}: (y) could not rename the project folder back"
    # (w) a link cut short between its two halves, at a path no registry has named: at $cp, where (v) made it, an entry never written would read right
    local cp3="$cp-cut"
    _kwt_strand "$cp2" "stranded w"
    mv "$cp2" "$cp3"; adm="$(git -C "$cp3" rev-parse --absolute-git-dir)/worktrees/$(sed -n 's#^gitdir: .*/##p' "$cp3/.kanban-wt/.git")"
    [ -f "$adm/gitdir" ] && printf 'gitdir: %s\n' "$adm" > "$cp3/.kanban-wt/.git" || _fixture_die "${FUNCNAME[0]}: (w) could not plant the half link"
    rc=0; out="$( cd "$cp3" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "after w" 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(w) an op over a half-made link exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    git -C "$orem" merge-base --is-ancestor "$lost" "$SB_TRUNK" 2>/dev/null || cf "(w) the commit the board worktree had not published is not on the trunk after the op"
    _kwt_linked "$cp3" w
    rm -rf "$cp3"
  else
    cf "(t) (control) no board worktree to delete"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LINKED WORKTREE DELETED BY HAND DOES NOT KEEP ITS BRANCH PAST THE NEXT BOARD OP.
# git keeps it registered, and refuses to switch to, check out or delete the branch it held. Beside a sound board worktree an op prunes nothing, so that
# `git worktree repair` still works after a rename; it drops the registration of a folder deleted inside the project, and no other:
#   (a) a deleted folder whose name holds spaces: its branch is free after one op;  (b) deleted, with a commit no ref holds: still registered;
#   (c) deleted outside the project folder: still registered;  (d) the project renamed, a link left at its old path: (a) holds there too;
#   (e) a project folder moved up into its parent: a worktree that moved with it is still registered, one that was deleted is not;
#   (f) the board worktree locked, then deleted: the refusal prints the unlock, and the op then lands;
#   (g) another worktree moved into the board worktree's place: its registration, listed at the folder it left, stays;
#   (h) .worktrees moved to another disk, a link left in its place, the disk away: still registered, its staged work there when the disk is back.
# =============================================================================
case_a_board_op_frees_the_branch_of_a_worktree_deleted_by_hand() {
  cf_reset
  local L="a board op drops the registration of a worktree deleted by hand inside the project, so its branch is free, by a link at the project's old path too; it keeps one whose commit no ref holds, one outside the project and one that moved with the project; a locked board worktree that was deleted is refused with the unlock to run; a worktree moved into the board worktree's place keeps its registration, and so does one behind a link to a disk that is away"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local id="$SB_PREFIX-879" out rc cmd loose w="$SB_WORK/.worktrees" ren="$SB_WORK-renamed" f="$SB_TMP/flat"
  seed_issue todo "$id" legs chore "A card moved beside deleted worktrees"
  publish_sandbox
  _kwt_op() { rc=0; out="$( cd "$1" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "$2" 2>&1 )" || rc=$?; [ "$rc" -eq 0 ] || cf "$2: the op exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; }
  _kwt_op "$SB_WORK" "(control) first op"
  git -C "$SB_WORK" worktree add -q -b "feature/$id-legs" "$w/a  lane" >/dev/null 2>&1 \
    && git -C "$SB_WORK" worktree add -q --detach "$w/loose" >/dev/null 2>&1 \
    && MSG_OK=1 git -C "$w/loose" commit -q --no-verify --allow-empty -m "[Dev] $id: held here alone" >/dev/null 2>&1 \
    && git -C "$SB_WORK" worktree add -q -b outside "$SB_TMP/outside" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: no worktrees to delete"
  loose="$(git -C "$w/loose" rev-parse HEAD)"
  rm -rf "$w" "$SB_TMP/outside"
  git -C "$SB_WORK" branch -D "feature/$id-legs" >/dev/null 2>&1 && _fixture_die "${FUNCNAME[0]}: git no longer holds the branch of a deleted worktree, so (a) measures nothing"
  _kwt_op "$SB_WORK" "(a) after the deletes"
  out="$(git -C "$SB_WORK" branch -D "feature/$id-legs" 2>&1)" || cf "(a) the deleted worktree still holds its branch after a board op: $out"
  git -C "$SB_WORK" worktree list --porcelain | grep -F "HEAD $loose" >/dev/null || cf "(b) the op dropped the registration that alone holds $loose"
  git -C "$SB_WORK" worktree list --porcelain | grep -F "/outside" >/dev/null || cf "(c) the op dropped the registration of a worktree outside the project folder"
  # (d) the deleted one is listed under the old path, which a link keeps
  git -C "$SB_WORK" worktree add -q -b linked "$w/linked" >/dev/null 2>&1 && mv "$SB_WORK" "$ren" && ln -s "$ren" "$SB_WORK" && rm -rf "$ren/.worktrees" || _fixture_die "${FUNCNAME[0]}: (d) no link at the old path"
  _kwt_op "$ren" "(d) beside a link"
  out="$(git -C "$ren" branch -D linked 2>&1)" || cf "(d) a deleted worktree listed under a link at the project's old path still holds its branch: $out"
  rm -f "$SB_WORK"; mv "$ren" "$SB_WORK" || _fixture_die "${FUNCNAME[0]}: (d) could not rename the project folder back"
  # (e) by the function, in a repository of its own
  { mkdir "$f" && git init -q "$f/p" && MSG_OK=1 git -C "$f/p" -c user.name=t -c user.email=test@sandbox.invalid commit -q --no-verify --allow-empty -m x && git -C "$f/p" worktree add -q -b moved "$f/p/.worktrees/moved" \
    && git -C "$f/p" worktree add -q -b gone "$f/p/.worktrees/gone" && rm -rf "$f/p/.worktrees/gone" && mv "$f/p" "$f.up" && rmdir "$f" && mv "$f.up" "$f" \
    && git -C "$f" worktree add -q --detach "$f/.kanban-wt"; } >"$SB_TMP/moved.out" 2>&1 || _fixture_die "${FUNCNAME[0]}: (e) no moved repository: $(tr '\n' '|' < "$SB_TMP/moved.out" | cut -c1-300)"
  ( . "$SB_WORK/scripts/lib/kanban-worktree.sh" && cd "$f" && MAIN_ROOT="$(pwd -P)" && KWT="$MAIN_ROOT/.kanban-wt" && kwt__drop_deleted ) >/dev/null 2>&1 || cf "(e) kwt__drop_deleted failed or is not there"
  git -C "$f" worktree list --porcelain | grep -F 'branch refs/heads/moved' >/dev/null || cf "(e) the registration of a worktree that moved with its project was dropped, so git worktree repair has nothing to link"
  git -C "$f" worktree list --porcelain | grep -F 'branch refs/heads/gone' >/dev/null && cf "(e) a deleted worktree of a project moved up into its parent is still registered"
  # (h) a disk that is away for a moment; before (f), which leaves the board worktree changed
  { rm -rf "$w" && git -C "$SB_WORK" worktree add -q -b away "$w/away" && mv "$w" "$SB_TMP/disk" && ln -s "$SB_TMP/disk" "$w" \
    && printf 'x\n' > "$w/away/staged.txt" && git -C "$w/away" add staged.txt && mv "$SB_TMP/disk" "$SB_TMP/disk.off"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (h) no worktree behind a link"
  _kwt_op "$SB_WORK" "(h) the disk away"
  mv "$SB_TMP/disk.off" "$SB_TMP/disk"
  [ "$(git -C "$w/away" diff --cached --name-only 2>/dev/null)" = staged.txt ] || cf "(h) a board op while the disk behind .worktrees was away dropped the registration of the worktree on it, and its index with it"
  rm -f "$w"
  # (f) the board worktree itself
  _kwt_op "$SB_WORK" "(f control) back at its place"
  git -C "$SB_WORK" worktree lock .kanban-wt >/dev/null 2>&1 && rm -rf "$SB_WORK/.kanban-wt" || _fixture_die "${FUNCNAME[0]}: (f) no locked board worktree"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "locked" 2>&1 )" || rc=$?
  cmd="$(printf '%s\n' "$out" | sed -n "s/.*\(git worktree unlock '[^']*'\).*/\1/p" | head -1)"
  { [ "$rc" -eq 1 ] && [ -n "$cmd" ]; } || cf "(f) an op over a locked, deleted board worktree exited $rc and prints no unlock: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  ( cd "$SB_WORK" && bash -c "${cmd:-false}" ) >/dev/null 2>&1 || cf "(f) the printed unlock failed: $cmd"
  _kwt_op "$SB_WORK" "(f) after the printed unlock"
  # (g) a worktree moved into its place
  { git -C "$SB_WORK" worktree remove --force .kanban-wt && git -C "$SB_WORK" worktree add -q -b taken "$w/taken" && mv "$w/taken" "$SB_WORK/.kanban-wt"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (g) no worktree in the board worktree's place"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK ./scripts/move-issue.sh "$id" --note-only --role Dev --note "taken" 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -F "ATTACHED to 'taken'" >/dev/null && git -C "$SB_WORK/.kanban-wt" rev-parse HEAD >/dev/null 2>&1; } || cf "(g) an op dropped the registration of the worktree standing in the board worktree's place (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit_progress_tail READS A DIRECTORY WHOSE PATH HAS A SPACE, AND THE LIBRARY RUNS AS A `tail` COMMAND.
# `cat $(ls "$dir"/*.tsv)` split the path at the space and printed nothing with exit 0 while the write had succeeded,
# and the function had no caller anywhere: a person with a terminal had nothing to type. `bash scripts/lib/progress-record.sh
# tail [n]` is that command; sourcing the file is unchanged.
# =============================================================================
case_progress_tail_reads_a_directory_with_a_space_and_the_library_runs_as_a_tail_command() {
  cf_reset
  local L="kit_progress_tail prints the records of a directory whose path holds a space, bash progress-record.sh tail [n] prints the last n, an unknown word is a usage error, and sourcing the file prints nothing"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/progress-record.sh" d="$SB_TMP/records with space" out rc
  if [ ! -f "$lib" ]; then skp "$L" "scripts/lib/progress-record.sh absent"; teardown; return; fi
  mkdir -p "$d"
  KIT_PROGRESS_DIR="$d" bash -c '. "$1"; kit_progress verify.sh status "first line"; kit_progress verify.sh info "second line"' _ "$lib" >/dev/null 2>&1
  out="$( KIT_PROGRESS_DIR="$d" bash -c '. "$1"; kit_progress_tail 5' _ "$lib" 2>&1 )"
  [ "$(printf '%s\n' "$out" | grep -c .)" -eq 2 ] || cf "(a) kit_progress_tail printed $(printf '%s\n' "$out" | grep -c .) line(s) for two records in a path with a space: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( KIT_PROGRESS_DIR="$d" bash "$lib" tail 1 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) bash progress-record.sh tail 1 exited $rc: $out"
  { [ "$(printf '%s\n' "$out" | grep -c .)" -eq 1 ] && printf '%s\n' "$out" | grep -F 'second line' >/dev/null; } || cf "(b) tail 1 is not the last record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( KIT_PROGRESS_DIR="$d" bash "$lib" nonsense 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "(c) an unknown word exited $rc, not 2"
  printf '%s\n' "$out" | grep -F 'tail' >/dev/null || cf "(c) the usage error does not name tail: $out"
  out="$( KIT_PROGRESS_DIR="$d" bash -c '. "$1"' _ "$lib" 2>&1 )"
  [ -z "$out" ] || cf "(d control) sourcing the library printed something: $out"
  finish "$L"
  teardown
}
