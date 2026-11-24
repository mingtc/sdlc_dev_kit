# KIT-CLASS: MIXED — self-test harness, notification and board-worktree cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/notify-kwt.sh — sourced by scripts/test/run.sh, never run on its own.
# Defects in the notifier and its adapters (how the environment file is read, what the watchdog says when its
# notify reaches nobody), in the board worktree library (what an interrupted or failed op leaves and says) and in
# the progress record's read.
# =============================================================================

# _nk_adapter <path> <record> — a recording adapter: what it was sent, and two names it should and should not see.
_nk_adapter() {
  cat > "$1" <<ADAPTER
#!/usr/bin/env bash
case "\${1:-send}" in
  send) { printf 'text=%s\n' "\${NOTIFY_TEXT:-}"; printf 'db=%s\n' "\${DB_PASSWORD-unset}"; printf 'token=%s\n' "\${ZZREC_TOKEN-unset}"; } >> "$2"; exit 0 ;;
  test) exit 0 ;;
esac
ADAPTER
  chmod +x "$1"
}

# =============================================================================
# CASE — notify.sh READS THE ENVIRONMENT FILE AS DATA, NOT AS SHELL.
# It sourced `.env` on every call, before it looked at the backend: a value with a dollar sign aborted a send under
# `set -u`, a command line in the file ran even with notifications off, and every name in the file reached the adapter.
#   (a) a file holding `DB_PASSWORD=abc$xyz9`, a command line, an `export NOTIFY_BACKEND="…"` and a quoted backend
#       credential still sends; the credential arrives whole, the unrelated name does not;
#   (b) the command line did not run;  (c) with the backend none, it still did not run;
#   (d) CONTROL: a name set in the environment and not in the file is used; the file wins over the environment, as
#       sourcing made it;  (e) CONTROL: a backend name holding `..` is refused and its script not run.
# =============================================================================
case_notify_reads_the_env_file_as_data_and_not_as_shell() {
  cf_reset
  local L="notify.sh reads .env as data: a dollar sign in a value or a command line in the file neither aborts a send nor runs, only NOTIFY_* and the backend's own names reach the adapter, and nothing runs when the backend is none"
  if _member_removed scripts/notify.sh; then skp_lived "$L" "scripts/notify.sh was removed from this project"; return; fi
  make_sandbox
  local rec="$SB_TMP/nk-rec.txt" pwn="$SB_TMP/nk-pwned" out rc
  _nk_adapter "$SB_WORK/scripts/notify/zzrec.sh" "$rec"
  {
    printf '%s\n' '# the project environment file'
    printf '%s\n' 'DB_PASSWORD=abc$xyz9'
    printf '%s\n' "touch \"$pwn\""
    printf '%s\n' 'export NOTIFY_BACKEND="zzrec"'
    printf '%s\n' "NOTIFY_WITH_MSG_AND_ALERT='attention'   # loud"
    printf '%s\n' "ZZREC_TOKEN='two words=a'"
  } > "$SB_WORK/.env"
  rc=0; out="$( cd "$SB_WORK" && env -u NOTIFY_BACKEND -u DB_PASSWORD -u ZZREC_TOKEN ./scripts/notify.sh attention "hello" --session s1 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a send with a dollar sign in an unrelated .env value exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  grep -F 'text=' "$rec" 2>/dev/null | grep -F 'hello' >/dev/null || cf "(a) the message was not delivered: $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"
  grep -Fx 'token=two words=a' "$rec" >/dev/null 2>&1 || cf "(a) the backend's own name did not arrive whole: $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"
  grep -Fx 'db=unset' "$rec" >/dev/null 2>&1 || cf "(a) a name that is not the notifier's reached the adapter: $(tr '\n' '|' < "$rec" 2>/dev/null | cut -c1-200)"
  [ ! -e "$pwn" ] || cf "(b) a command line in .env ran"
  rm -f "$pwn" "$rec"
  { printf '%s\n' 'NOTIFY_BACKEND=none'; printf '%s\n' "touch \"$pwn\""; } > "$SB_WORK/.env"
  rc=0; out="$( cd "$SB_WORK" && env -u NOTIFY_BACKEND ./scripts/notify.sh attention "x" --session s1 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a send with the backend none exited $rc: $out"
  [ ! -e "$pwn" ] || cf "(c) a command line in .env ran although the backend is none"
  printf '%s\n' '# nothing here' > "$SB_WORK/.env"
  rc=0; out="$( cd "$SB_WORK" && NOTIFY_BACKEND=zzrec ./scripts/notify.sh attention "from the environment" --session s1 2>&1 )" || rc=$?
  grep -F 'from the environment' "$rec" >/dev/null 2>&1 || cf "(d control) a backend set in the environment alone was not used (exit $rc): $out"
  rm -f "$rec"
  printf '%s\n' 'NOTIFY_BACKEND=none' > "$SB_WORK/.env"
  ( cd "$SB_WORK" && NOTIFY_BACKEND=zzrec ./scripts/notify.sh attention "file wins" --session s1 >/dev/null 2>&1 )
  [ ! -s "$rec" ] || cf "(d control) the environment beat the file; sourcing made the file win"
  rm -f "$pwn"
  printf '#!/usr/bin/env bash\n: > "%s"\n' "$pwn" > "$SB_WORK/scripts/x.sh"; chmod +x "$SB_WORK/scripts/x.sh"
  printf '%s\n' 'NOTIFY_BACKEND=../x' > "$SB_WORK/.env"
  ( cd "$SB_WORK" && env -u NOTIFY_BACKEND ./scripts/notify.sh test >/dev/null 2>&1 )
  [ ! -e "$pwn" ] || cf "(e control) a backend name holding .. ran a script outside scripts/notify/"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — telegram.sh READS ITS TWO NAMES FROM .env AS DATA, AND THE TOKEN IS NOT IN curl's ARGUMENT LIST.
# Run by hand it sourced the whole file (the same abort and the same command line as above), and the bot token sat in
# the URL argument of every curl call, which `ps` shows to any local user for as long as the call runs.
# curl is a recording shim on PATH, so no request leaves the machine.
# =============================================================================
case_telegram_reads_its_names_from_the_env_file_as_data_and_keeps_the_token_out_of_curls_argv() {
  cf_reset
  local L="telegram.sh reads TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID from .env as data and sends with the token on curl's stdin, never in its argument list"
  if _member_removed scripts/notify/telegram.sh; then skp_lived "$L" "scripts/notify/telegram.sh was removed from this project"; return; fi
  make_sandbox
  local bin="$SB_TMP/nk-bin" log="$SB_TMP/nk-curl.log" pwn="$SB_TMP/nk-pwned-tg" out rc
  mkdir -p "$bin"
  cat > "$bin/curl" <<'SHIM'
#!/bin/sh
{ printf 'ARGV:'; for a in "$@"; do printf ' [%s]' "$a"; done; printf '\n'; } >> "$NK_CURL_LOG"
{ printf 'STDIN:'; cat; printf '\n'; } >> "$NK_CURL_LOG"
printf '{"ok":true}\n200'
SHIM
  chmod +x "$bin/curl"
  {
    printf '%s\n' 'DB_PASSWORD=abc$xyz9'
    printf '%s\n' "touch \"$pwn\""
    printf '%s\n' 'TELEGRAM_BOT_TOKEN="123456:SECRETTOKEN"'
    printf '%s\n' 'TELEGRAM_CHAT_ID=42'
  } > "$SB_WORK/.env"
  rc=0; out="$( cd "$SB_WORK" && env -u TELEGRAM_BOT_TOKEN -u TELEGRAM_CHAT_ID PATH="$bin:$PATH" NK_CURL_LOG="$log" NOTIFY_TEXT="hi" \
    ./scripts/notify/telegram.sh send < /dev/null 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) telegram.sh send with credentials in .env exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ ! -e "$pwn" ] || cf "(b) a command line in .env ran"
  [ -s "$log" ] || cf "(prereq) the curl shim was never called, so the argument list was not read"
  grep '^ARGV:' "$log" 2>/dev/null | grep -F 'SECRETTOKEN' >/dev/null && cf "(c) the bot token is in curl's argument list: $(grep '^ARGV:' "$log" | head -1 | cut -c1-200)"
  grep '^ARGV:' "$log" 2>/dev/null | grep -F 'chat_id=42' >/dev/null || cf "(d control) the chat id did not arrive: $(head -2 "$log" | tr '\n' '|' | cut -c1-240)"
  grep '^STDIN:' "$log" 2>/dev/null | grep -F 'SECRETTOKEN' >/dev/null || cf "(c) the token reached curl on its stdin neither: $(tr '\n' '|' < "$log" | cut -c1-240)"
  finish "$L"
  teardown
}

# _nk_stall_remote <name> <committer date as 'epoch +0000'> — a bare remote holding one commit with that date, and a clone of it.
_nk_stall_remote() {
  local bare="$SB_TMP/stall-$1.git" cl="$SB_TMP/stall-$1"
  git init -q --bare "$bare" >/dev/null 2>&1 && git init -q "$cl" >/dev/null 2>&1 || return 1
  GIT_AUTHOR_DATE="$2" GIT_COMMITTER_DATE="$2" git -C "$cl" -c user.name=t -c user.email=t@sandbox.invalid commit -q --allow-empty -m "dated" >/dev/null 2>&1 || return 1
  git -C "$cl" remote add origin "$bare" && git -C "$cl" push -q origin HEAD:refs/heads/work >/dev/null 2>&1 || return 1
  printf '%s' "$cl"
}

# =============================================================================
# CASE — stall.sh SAYS WHEN ITS --notify REACHES NOBODY, TREATS A FUTURE-DATED HEAD AS UNKNOWN, AND LISTS --session.
#   (a) with the backend none a stalled run says the finding was NOT DELIVERED (it printed STALLED and nothing else);
#   (b) CONTROL: with a backend the message is delivered and no such line is printed;
#   (c) a head dated far in the future is UNKNOWN (exit 1) naming the ref, not "moving" for ever; (d) CONTROL: a head a
#       few minutes ahead (clock skew) is still read as moving;  (e) --session is in the usage text.
# =============================================================================
case_stall_says_when_notify_reaches_nobody_and_reads_a_future_dated_head_as_unknown() {
  cf_reset
  local L="stall.sh --notify says NOT DELIVERED when the backend is none, a head dated far ahead is UNKNOWN and a few minutes ahead is moving, and --session is in its usage"
  if _member_removed scripts/notify/stall.sh || _member_removed scripts/notify.sh; then skp_lived "$L" "stall.sh or notify.sh was removed from this project"; return; fi
  make_sandbox
  local st="$SB_WORK/scripts/notify/stall.sh" rec="$SB_TMP/nk-rec2.txt" old fut near out rc soon
  _nk_adapter "$SB_WORK/scripts/notify/zzrec.sh" "$rec"
  old="$(_nk_stall_remote old "1577836800 +0000")" || _fixture_die "case_stall_says_when_notify_reaches_nobody_and_reads_a_future_dated_head_as_unknown: could not make the old remote"
  fut="$(_nk_stall_remote fut "4070908800 +0000")" || _fixture_die "case_stall_says_when_notify_reaches_nobody_and_reads_a_future_dated_head_as_unknown: could not make the future remote"
  soon="$(perl -e 'print time + 300')"
  near="$(_nk_stall_remote near "$soon +0000")" || _fixture_die "case_stall_says_when_notify_reaches_nobody_and_reads_a_future_dated_head_as_unknown: could not make the near remote"
  rc=0; out="$( cd "$old" && env -u NOTIFY_BACKEND "$st" --quiet-minutes 60 --notify 2>&1 )" || rc=$?
  [ "$rc" -eq 3 ] || cf "(prereq) a head dated 2020 was not STALLED (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'NOT DELIVERED' >/dev/null || cf "(a) --notify with no backend says nothing of non-delivery: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$old" && NOTIFY_BACKEND=zzrec NOTIFY_WITH_MSG_AND_ALERT=attention "$st" --quiet-minutes 60 --notify 2>&1 )" || rc=$?
  grep -F 'STALLED' "$rec" >/dev/null 2>&1 || cf "(b control) the finding was not delivered through a backend: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'NOT DELIVERED' >/dev/null && cf "(b control) a delivered finding is also called NOT DELIVERED"
  rc=0; out="$( cd "$fut" && "$st" --quiet-minutes 60 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(c) a head dated 2099 exited $rc, not 1 (UNKNOWN): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'UNKNOWN' | grep -F 'work' >/dev/null || cf "(c) the answer does not say UNKNOWN and name the ref: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$near" && "$st" --quiet-minutes 60 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d control) a head five minutes ahead (clock skew) was not read as moving (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  "$st" --help 2>&1 | grep -F -e '--session' >/dev/null || cf "(e) --session is not in stall.sh's usage text"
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
  git -C "$SB_WORK" remote set-url origin "$url0" >/dev/null 2>&1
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
# `git status` listed it and a blanket `git add -A` would have carried a board worktree's contents into a commit.
# =============================================================================
case_the_unregistered_kanban_worktrees_next_moves_it_where_git_status_does_not_see_it() {
  cf_reset
  local L="the Next of kanban-wt-unregistered sets the directory aside where git status does not list it, loses nothing, and the same command then lands"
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
  KIT_PROGRESS_DIR="$d" bash -c '. "$1"; kit_progress notify.sh status "first line"; kit_progress notify.sh info "second line"' _ "$lib" >/dev/null 2>&1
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
