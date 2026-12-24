# KIT-CLASS: KIT — self-test cases: the agent record (scripts/hooks/agent-record.sh) and
# finish-pr.sh's same-agent refusal. See process/contracts/agent-record.md.
#
# The harness cannot dispatch harness agents, so the hook is driven with the payloads the harness
# sends (tool_use_id, cwd, session_id, and agent_id for a dispatched agent), Pre before and Post
# after real git work in a sandbox — the order the harness runs them in.

# _ar_call <agent|main>[@<session>] <tool-use-id> <command…> — runs <command…> in $SB_WORK between
# the hook's pre and post, as one Bash call of <agent> in <session> (default sess-1) would be. Fails
# the case if the hook printed or exited non-zero.
_ar_call() {
  local agent="${1%@*}" session="sess-1" tuid="$2" hook="$SB_WORK/scripts/hooks/agent-record.sh" payload out rc
  case "$1" in *@*) session="${1#*@}" ;; esac
  shift 2
  if [ "$agent" = main ]; then
    payload="{\"session_id\":\"$session\",\"tool_use_id\":\"$tuid\",\"cwd\":\"$SB_WORK\",\"tool_name\":\"Bash\"}"
  else
    payload="{\"session_id\":\"$session\",\"tool_use_id\":\"$tuid\",\"agent_id\":\"$agent\",\"cwd\":\"$SB_WORK\",\"tool_name\":\"Bash\"}"
  fi
  out="$(printf '%s' "$payload" | "$hook" pre 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "($tuid) the pre hook exited $rc or printed: $out"
  ( cd "$SB_WORK" && "$@" ) >/dev/null 2>&1
  out="$(printf '%s' "$payload" | "$hook" post 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "($tuid) the post hook exited $rc or printed: $out"
}

# _ar_agents <sha> — the agents recorded for <sha>, space-separated (empty: no record).
_ar_agents() {
  local ref="refs/kit-agent/$1"
  git -C "$SB_WORK" rev-parse -q --verify "$ref" >/dev/null 2>&1 || return 0
  git -C "$SB_WORK" cat-file blob "$ref" | sed -n 's/^agent=\([^ ]*\).*/\1/p' | tr '\n' ' ' | sed 's/ $//'
}

_ar_commit() {   # <file> <message> — a commit the role-prefix hook lets through
  echo "$1" > "$1" && git add "$1" && MSG_OK=1 git commit -q -m "$2"
}

# =============================================================================
# CASE — THE HOOK RECORDS THE AGENT THAT CREATED A COMMIT, AND NOTHING IT MERELY RECEIVED.
# =============================================================================
case_agent_record_hook_attributes_created_commits() {
  cf_reset
  [ -x "$REAL_REPO_ROOT/scripts/hooks/agent-record.sh" ] || {
    cf "scripts/hooks/agent-record.sh is not in the shipped tree or not executable"
    finish "agent-record.sh records main and a dispatched agent for the commits each created, nothing for a pulled commit, and never prints or fails"
    return
  }
  make_sandbox
  publish_sandbox
  local c_main c_sub c_theirs c_both other="$SB_TMP/other" out rc

  # (a) The session's own thread: no agent_id in the payload → agent=main.
  _ar_call main tu-a _ar_commit a.txt "[Dev] main thread commit"
  c_main="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ar_agents "$c_main")" = main ] || cf "(a) a main-thread commit records '$(_ar_agents "$c_main")', want 'main'"

  # (b) A dispatched agent: its agent_id is the record.
  _ar_call agent-dev-7 tu-b _ar_commit b.txt "[Dev] subagent commit"
  c_sub="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ar_agents "$c_sub")" = agent-dev-7 ] || cf "(b) a dispatched agent's commit records '$(_ar_agents "$c_sub")', want 'agent-dev-7'"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1

  # (c) A commit made elsewhere and PULLED in this call is not this caller's: no record.
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
  ( cd "$other" && git config user.email o@sandbox.invalid && git config user.name O \
      && _ar_commit c.txt "[Dev] someone else's commit" && git push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1
  c_theirs="$(git -C "$other" rev-parse HEAD)"
  _ar_call agent-qa-3 tu-c git pull -q --ff-only origin "$SB_TRUNK"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$c_theirs" ] \
    || _control_did_not_run "pull the other clone's commit into the sandbox"
  [ -z "$(_ar_agents "$c_theirs")" ] || cf "(c) a pulled commit was recorded as '$(_ar_agents "$c_theirs")' — a pull is not authorship"

  # (d) Two calls running at once both see one commit appear: both claims are kept (ambiguous),
  #     neither overwrites the other.
  local hook="$SB_WORK/scripts/hooks/agent-record.sh"
  printf '{"session_id":"s","tool_use_id":"tu-d1","agent_id":"agent-x","cwd":"%s"}' "$SB_WORK" | "$hook" pre
  printf '{"session_id":"s","tool_use_id":"tu-d2","agent_id":"agent-y","cwd":"%s"}' "$SB_WORK" | "$hook" pre
  ( cd "$SB_WORK" && _ar_commit d.txt "[Dev] overlapping calls" ) >/dev/null 2>&1
  printf '{"session_id":"s","tool_use_id":"tu-d1","agent_id":"agent-x","cwd":"%s"}' "$SB_WORK" | "$hook" post
  printf '{"session_id":"s","tool_use_id":"tu-d2","agent_id":"agent-y","cwd":"%s"}' "$SB_WORK" | "$hook" post
  c_both="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ar_agents "$c_both")" = "agent-x agent-y" ] || cf "(d) overlapping calls recorded '$(_ar_agents "$c_both")', want both 'agent-x agent-y'"

  # (e) A payload it cannot read, and a cwd outside any repository: exit 0, silent, nothing written.
  out="$(printf 'not json' | "$hook" post 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "(e) an unreadable payload: exit $rc, output '$out' — want 0 and silence"
  out="$(printf '{"tool_use_id":"tu-e","cwd":"%s"}' "$SB_TMP" | "$hook" pre 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "(e) a cwd outside a repository: exit $rc, output '$out' — want 0 and silence"

  # (g) A worktree with no commit yet, whose HEAD git lists as zeros: the repository's very first commit is recorded, and a commit made beside such a worktree is too.
  local fresh="$SB_TMP/fresh"
  git init -q "$fresh" && git -C "$fresh" config user.email o@sandbox.invalid && git -C "$fresh" config user.name O || _control_did_not_run "make a repository with no commit"
  _ar_in_call() {   # <folder> <tool-use id> <file> — one commit inside one call there
    printf '{"session_id":"s","tool_use_id":"%s","cwd":"%s"}' "$2" "$1" | "$hook" pre
    ( cd "$1" && _ar_commit "$3" "[Dev] $3" ) >/dev/null 2>&1
    printf '{"session_id":"s","tool_use_id":"%s","cwd":"%s"}' "$2" "$1" | "$hook" post
    [ "$(git -C "$1" cat-file blob "refs/kit-agent/$(git -C "$1" rev-parse HEAD)" 2>/dev/null)" = "agent=main session=s" ]
  }
  _ar_in_call "$fresh" tu-g1 one.txt || cf "(g) the first commit of a repository is not recorded"
  git -C "$fresh" worktree add -q --detach "$SB_TMP/unborn" >/dev/null 2>&1 && git -C "$SB_TMP/unborn" checkout -q --orphan none-yet >/dev/null 2>&1
  case "$(git -C "$fresh" worktree list --porcelain)" in *"HEAD 0000000"*) : ;; *) _control_did_not_run "leave a worktree on a branch with no commit" ;; esac
  _ar_in_call "$fresh" tu-g2 two.txt || cf "(g) a commit made beside a worktree with no commit yet is not recorded"

  # (h) The hooks' JSON reader without jq cuts its tokens from a window on the message: each kind of token read whole wherever the window ends, a string longer than the window, and (h2) a message of many edits in
  #     time that grows with its length (it grew with the square: the hook ran past a harness's patience).
  _ar_json() { ( . "$SB_WORK/scripts/lib/hook-json.sh"; KIT_JSON_NO_JQ=1 kit_json_get a; echo ":$?" ); }
  local pad digits n
  digits="$(printf '%070d' 0 | tr 0 7)"
  for n in $(awk 'BEGIN { for (n = 850; n < 1030; n += 3) print n; print 3000 }'); do
    pad="$(printf '%*s' "$n" '' | tr ' ' x)"
    out="$(printf '{"p":"%s","n":[%s,true , "\\"%s"],"a":"x"}' "$pad" "$digits" "$pad" | _ar_json)"
    [ "$out" = "x"$'\n'":0" ] || { cf "(h) a message whose first string is $n long: the reader gives [$out], want x and status 0"; break; }
  done
  awk 'BEGIN { printf "{\"e\":["; for (n = 1; n <= 1200; n++) printf "%s{\"old_string\":\"line %d %070d\",\"new_string\":\"line %d %070d\",\"replace_all\":false}", (n > 1 ? "," : ""), n, 0, n, 1; printf "],\"a\":\"x\"}" }' > "$SB_TMP/edits.json"
  [ "$(_ar_json < "$SB_TMP/edits.json")" = "x"$'\n'":0" ] || cf "(h2) a message of 1200 edits is not read"
  out="$( ( TIMEFORMAT=%U; time _ar_json < "$SB_TMP/edits.json" >/dev/null 2>&1 ) 2>&1 )"; n="${out%%[.,]*}"
  case "$n" in ''|*[!0-9]*) _control_did_not_run "time the reader (got '$out')" ;; esac
  [ "$n" -lt 5 ] || cf "(h2) a message of 1200 edits took the reader $out s of processor time, want under 5"

  # (f) Every snapshot a post consumed is gone.
  local left
  left="$(ls -A "$SB_WORK/.git/kit-agent-pending" 2>/dev/null)"
  [ -z "$left" ] || cf "(f) snapshots left behind after their post ran: $left"

  finish "agent-record.sh records main and a dispatched agent for the commits each created, nothing for a pulled commit, both claims for overlapping calls, a repository's first commit and one beside a worktree with no commit, and never prints or fails"
  teardown
}

# =============================================================================
# CASE — A CALL OF ANOTHER SESSION THAT OVERLAPS THE COMMIT DOES NOT CLAIM IT, WHERE THE GIT RECORD SAYS WHOSE IT IS.
# Two Bash calls running at once both saw one commit appear and both claimed it, so the commit was ambiguous and its landing refused, whenever two
# sessions worked one repository (a wave of seats, a reviewer beside the author). The post-commit hook keys the commit by its committer's lineage
# inside the committing call, with every stable ancestor's key beneath it, and the Claude hook has a lineage of its own: its post skips a commit whose
# git record holds a stable key when its own is none of the record's keys.
# A fake `ps` stands for two sessions: any pid it does not know is a shell whose parent is $BA_ROOT, one of two `claude` rows older than ten minutes,
# or a `make` older than ten minutes under session A's.
#   (a) session A commits while a call of session B overlaps it: the record holds A's claim alone (red before: both);
#   (b) two dispatched agents of ONE session overlap it: both claim, ambiguous, as before (one key, so the git record cannot part them; the landing refuses it);
#   (c) the git record is `unstable`: both sessions claim, as before;
#   (d) the commit has no git record: both claim, as before;
#   (e) B's own key is unstable (a session younger than ten minutes): B claims, as before, since it cannot say the commit is not its own;
#   (f) session A commits through its long-lived `make`, whose key is the record's identity: A's call still claims it (A's key is on the record's lineage), B's does not;
#   (g) one session's main thread commits the code through that `make` and the verdict plainly: the landing refuses qa-verdict-same-agent (with the identity
#       alone, the session skipped its own code commit, and the git records, the `make`'s and the session's, differed, so it landed).
# =============================================================================
_ba_setup() {   # BA_DIR: a fake ps over a table of two sessions and a `make`, a ps that answers nothing, and a planted machine id
  BA_DIR="$(mktemp -d)"; _scratch_register "$BA_DIR"
  mkdir -p "$BA_DIR/baps" "$BA_DIR/nops"; printf '#!/bin/sh\nexit 1\n' > "$BA_DIR/nops/ps"; chmod +x "$BA_DIR/nops/ps"
  printf 'ba-machine-0001\n' > "$BA_DIR/mid"
  # pids above any pid_max, so no real process is one of them
  cat > "$BA_DIR/batable" <<'BAT'
9900102|9900103|Sat Nov 28 15:58:06 2026|16-07:00:00|claude
9900122|9900103|Tue Dec  8 12:50:00 2026|06-10:00:00|claude
9900150|9900102|Mon Dec 14 22:00:00 2026|01:00:00|make
9900103|1|Sun Nov 22 13:53:45 2026|22-09:00:00|Code Helper (Plugin)
BAT
  cat > "$BA_DIR/baps/ps" <<'BAPS'
#!/bin/sh
last=""; for a in "$@"; do last="$a"; done
awk -F'|' -v p="$last" -v mode="$*" -v root="$BA_ROOT" '$1 == p { if (mode ~ /etime/) print $4; else print $2 " " $3 " " $5; found = 1 }
  END { if (!found) { if (mode ~ /etime/) print "00:01"; else print root " Mon Dec 14 23:00:00 2026 bash" } }' "$BA_TABLE"
BAPS
  chmod +x "$BA_DIR/baps/ps"
}
_ba_env() {   # <claude or make pid of the table | nops> <command…> — runs <command…> with the lineage of that session's processes, and no session variables
  local root="$1" ps="$BA_DIR/baps/ps"; shift
  [ "$root" = nops ] && ps="$BA_DIR/nops/ps"
  env -u KIT_SESSION_ID -u KIT_AGENT_ID KIT_AGENT_PS="$ps" BA_TABLE="$BA_DIR/batable" BA_ROOT="$root" KIT_AGENT_MACHINE_ID_FILES="$BA_DIR/mid" "$@"
}
_ba_through_make() {   # <command…> — runs <command…> as a child of session A's long-lived `make` (the AR_DEV_WRAP of row (g))
  BA_ROOT=9900150; export BA_ROOT; "$@"
}
_ba_hook() {   # <pre|post> <agent|main> <session> <tool-use-id> <claude pid | nops> — one run of the Claude hook, as that session's call
  local mode="$1" agent="$2" session="$3" tuid="$4" root="$5" payload out rc
  payload="{\"session_id\":\"$session\",\"tool_use_id\":\"$tuid\",\"cwd\":\"$SB_WORK\",\"tool_name\":\"Bash\"}"
  [ "$agent" = main ] || payload="{\"session_id\":\"$session\",\"tool_use_id\":\"$tuid\",\"agent_id\":\"$agent\",\"cwd\":\"$SB_WORK\",\"tool_name\":\"Bash\"}"
  out="$(printf '%s' "$payload" | _ba_env "$root" "$SB_WORK/scripts/hooks/agent-record.sh" "$mode" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$out" ] || cf "($tuid) the $mode hook exited $rc or printed: $out"
}
_ba_commit() {   # <claude pid | nops> <file> — a commit made in that session; the post-commit hook records it
  ( cd "$SB_WORK" && _ba_env "$1" bash -c 'echo "$1" > "$1" && git add "$1" && MSG_OK=1 git commit -q -m "[Dev] $1"' _ "$2" ) >/dev/null 2>&1
}
_ba_claims() {   # <sha> — the Claude record's lines, `;`-joined (empty: no record)
  git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent/$1" >/dev/null 2>&1 || return 0
  git -C "$SB_WORK" cat-file blob "refs/kit-agent/$1" | tr '\n' ';'
}
case_a_call_of_another_session_does_not_claim_a_commit_the_git_record_says_is_not_its_own() {
  cf_reset
  local L="the Claude hook's post skips a commit whose git record holds another session's stable lineage key, claims its own session's commit made through a long-lived program, and claims as before where the record is unstable or absent, where its own key is unstable, and for two agents of one session; the landing refuses one session's code made through that program"
  local hook A=9900102 B=9900122 M=9900150 sha body old_ps
  make_sandbox   # wires core.hooksPath to the sandbox's githooks
  hook="$SB_WORK/scripts/hooks/agent-record.sh"
  [ -x "$hook" ] && [ -x "$SB_WORK/scripts/githooks/post-commit" ] || { cf "scripts/hooks/agent-record.sh or scripts/githooks/post-commit is absent or not executable in the sandbox"; finish "$L"; teardown; return; }
  publish_sandbox
  _ba_setup

  # (a) two sessions: A commits, B's call overlaps it
  _ba_hook pre main sess-A tu-a1 "$A"; _ba_hook pre main sess-B tu-b1 "$B"
  _ba_commit "$A" a.txt
  _ba_hook post main sess-A tu-a1 "$A"; _ba_hook post main sess-B tu-b1 "$B"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  case "$body" in "agent=git session=$A@"*) : ;; *) _control_did_not_run "(a) key session A's commit by its lineage: the git record is [$body]" ;; esac
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;" ] || cf "(a) a commit of session A, overlapped by a call of session B, is claimed [$(_ba_claims "$sha")], want session A's claim alone"

  # (b) two dispatched agents of one session: ambiguous, as before
  _ba_hook pre agent-x sess-A tu-b-x "$A"; _ba_hook pre agent-y sess-A tu-b-y "$A"
  _ba_commit "$A" b.txt
  _ba_hook post agent-x sess-A tu-b-x "$A"; _ba_hook post agent-y sess-A tu-b-y "$A"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ba_claims "$sha")" = "agent=agent-x session=sess-A;agent=agent-y session=sess-A;" ] || cf "(b) two agents of one session overlapping a commit claimed [$(_ba_claims "$sha")], want both (one key cannot part them)"

  # (c) the git record is unstable: both claim
  _ba_hook pre main sess-A tu-c-a "$A"; _ba_hook pre main sess-B tu-c-b "$B"
  _ba_commit nops c.txt
  _ba_hook post main sess-A tu-c-a "$A"; _ba_hook post main sess-B tu-c-b "$B"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  [ "$body" = "agent=git session=unstable" ] || _control_did_not_run "(c) record a commit as unstable: the git record is [$body]"
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;agent=main session=sess-B;" ] || cf "(c) a commit whose git record is unstable was claimed [$(_ba_claims "$sha")], want both sessions' claims"

  # (d) no git record: both claim
  _ba_hook pre main sess-A tu-d-a "$A"; _ba_hook pre main sess-B tu-d-b "$B"
  ( cd "$SB_WORK" && _ba_env "$A" bash -c 'echo d > d.txt && git add d.txt && MSG_OK=1 git -c core.hooksPath=/nonexistent commit -q -m "[Dev] d.txt"' ) >/dev/null 2>&1
  _ba_hook post main sess-A tu-d-a "$A"; _ba_hook post main sess-B tu-d-b "$B"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent-git/$sha" >/dev/null 2>&1 && _control_did_not_run "(d) make a commit with no git record"
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;agent=main session=sess-B;" ] || cf "(d) a commit with no git record was claimed [$(_ba_claims "$sha")], want both sessions' claims"

  # (e) B's own key is unstable: B cannot tell, so it claims
  _ba_hook pre main sess-A tu-e-a "$A"; _ba_hook pre main sess-B tu-e-b nops
  _ba_commit "$A" e.txt
  _ba_hook post main sess-A tu-e-a "$A"; _ba_hook post main sess-B tu-e-b nops
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;agent=main session=sess-B;" ] || cf "(e) a post whose own key is unstable claimed [$(_ba_claims "$sha")], want both sessions' claims"

  # (f) session A commits through its long-lived make, overlapped by session B
  _ba_hook pre main sess-A tu-f-a "$A"; _ba_hook pre main sess-B tu-f-b "$B"
  _ba_commit "$M" f.txt
  _ba_hook post main sess-A tu-f-a "$A"; _ba_hook post main sess-B tu-f-b "$B"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  case "$body" in "agent=git session=$M@"*) : ;; *) _control_did_not_run "(f) key a commit made through make by the make: the git record is [$(printf '%s' "$body" | tr '\n' ';')]" ;; esac
  case "$body" in *"lineage=$A@"*) : ;; *) cf "(f) the git record of a commit made through session A's make does not hold session A's key as a lineage line: [$(printf '%s' "$body" | tr '\n' ';')]" ;; esac
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;" ] || cf "(f) a commit session A made through its make, overlapped by session B, is claimed [$(_ba_claims "$sha")], want session A's claim alone"
  teardown

  # (g) the landing: one session's main thread, its code committed through its make and its verdict plainly
  old_ps="${KIT_AGENT_PS-}"
  export KIT_AGENT_PS="$BA_DIR/baps/ps" BA_TABLE="$BA_DIR/batable" BA_ROOT="$A" KIT_AGENT_MACHINE_ID_FILES="$BA_DIR/mid"
  AR_DEV_WRAP=_ba_through_make _ar_landing "$SB_PREFIX-867" main@sess-A main@sess-A QA
  export KIT_AGENT_PS="$old_ps"; unset BA_TABLE BA_ROOT KIT_AGENT_MACHINE_ID_FILES
  [ "$AR_RC" -eq 1 ] || cf "(g) one session's code (through its make) and verdict: finish-pr exited $AR_RC, want the refusal's 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  case "$AR_OUT" in *"same agent, in the same session"*) : ;; *) cf "(g) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')" ;; esac

  finish "$L"
  teardown
}

# _ar_landing <id> <dev-agent[@session]|none> <qa-agent[@session]|none> — the real order: the card is in
# dev_complete/ with no verdict yet; Dev commits on the branch; QA writes the ## QA Verdict table
# on the trunk and pushes it. `none` runs that step with no hook (no record). Sets AR_OUT, AR_RC.
# AR_DEV_WRAP, when set, names a function the Dev step's commit runs through (a lineage a case plants).
_ar_landing() {
  local id="$1" dev="$2" qa="$3" hat="${4:-}" wthat="${5:-}" card full runin
  make_sandbox
  runin="$SB_WORK"
  seed_issue dev_complete "$id" agentcheck chore "Agent check" "feature/$id-agentcheck"
  card="$SB_WORK/progress/dev_complete/$id-agentcheck.md"
  full="$SB_TMP/card-with-verdict.md"
  cp "$card" "$full"
  awk '/^## QA Verdict/ { skip = 1; next } skip && /^## / { skip = 0 } !skip { print }' "$full" > "$card"
  publish_sandbox

  if [ "$dev" = none ]; then ( export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null; seed_branch "$id" agentcheck "agentcheck.txt" )
  else _ar_call "$dev" "tu-dev-$id" ${AR_DEV_WRAP:+"$AR_DEV_WRAP"} seed_branch "$id" agentcheck "agentcheck.txt"; fi

  _ar_qa_verdict() { cp "$full" "$card" && { [ -z "${AR_VERDICT_CRLF:-}" ] || perl -pi -e 's/^(## QA Verdict)[ \t]*$/$1\r/' "$card"; } && git add "$card" && MSG_OK=1 git commit -q -m "[QA] $id: QA verdict" && git push -q origin "$SB_TRUNK"; }
  if [ "$qa" = none ]; then ( cd "$SB_WORK" && export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null && _ar_qa_verdict ) >/dev/null 2>&1
  else _ar_call "$qa" "tu-qa-$id" _ar_qa_verdict; fi

  # A landing session's declared hat (lib/hat-file.sh), written after the commits above and before the landing.
  # The sandbox declares "Dev sandbox" by default; "none" removes the file.
  if [ "$hat" = none ]; then sandbox_hat_clear
  elif [ -n "$hat" ]; then sandbox_hat_declare && printf '%s\n' "$hat" > "$SB_WORK/$(_sandbox_hat_file)"; fi
  # A fifth argument is the hat declared in a LINKED worktree the landing runs from, beside the main checkout's own (the caller's own declaration counts).
  if [ -n "$wthat" ]; then
    runin="$SB_TMP/qa-wt"
    git -C "$SB_WORK" worktree add -q --detach "$runin" "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "_ar_landing: could not cut the linked worktree."
    mkdir -p "$runin/$(dirname "$(_sandbox_hat_file)")" && printf '%s\n' "$wthat" > "$runin/$(_sandbox_hat_file)"
  fi
  if [ -n "${AR_SETTINGS:-}" ]; then   # a settings file that wires the harness hook, kept out of the tree the landing judges
    mkdir -p "$SB_WORK/.claude"; printf '%s\n' '.claude/settings.json' >> "$SB_WORK/.git/info/exclude"
    printf '%s\n' '{"hooks":{"PostToolUse":[{"hooks":[{"type":"command","command":"scripts/hooks/agent-record.sh post"}]}]}}' > "$SB_WORK/.claude/settings.json"
  fi
  [ -z "${AR_BEFORE_LAND:-}" ] || "$AR_BEFORE_LAND" "$id"   # a function a case runs on the records before the landing reads them
  AR_OUT="$( cd "$runin" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" ${AR_ARGS[@]+"${AR_ARGS[@]}"} 2>&1 )"; AR_RC=$?
}

_ar_ev() {   # <id> — in $SB_WORK: the probe log committed on the card's branch and pushed, then back to the trunk
  git checkout -q "feature/$1-agentcheck" && mkdir -p "dev/evidence/$1" && echo "probe output" > "dev/evidence/$1/AC1-probe.log" \
    && echo "a name git would quote" > "dev/evidence/$1/AC1-$GQ_E.log" && git add "dev/evidence/$1" && MSG_OK=1 git commit -q -m "[QA] $1: probe output" \
    && git push -q origin "feature/$1-agentcheck"
  git checkout -q "$SB_TRUNK"
}
# _ar_qa_evidence_on_branch <id> — agent-qa-2 in sess-x commits a probe log under dev/evidence/<id>/ on the card's branch and pushes it.
_ar_qa_evidence_on_branch() {
  _ar_call agent-qa-2@sess-x "tu-ev-$1" _ar_ev "$1"
}
# _ar_qa_evidence_overlapped <id> — the same, while a call of agent-x in sess-x overlaps it, so both claim the evidence commit.
_ar_qa_evidence_overlapped() {
  local hook="$SB_WORK/scripts/hooks/agent-record.sh"
  printf '{"session_id":"sess-x","tool_use_id":"tu-ov-q","agent_id":"agent-qa-2","cwd":"%s"}' "$SB_WORK" | "$hook" pre
  printf '{"session_id":"sess-x","tool_use_id":"tu-ov-x","agent_id":"agent-x","cwd":"%s"}' "$SB_WORK" | "$hook" pre
  ( cd "$SB_WORK" && _ar_ev "$1" ) >/dev/null 2>&1
  printf '{"session_id":"sess-x","tool_use_id":"tu-ov-q","agent_id":"agent-qa-2","cwd":"%s"}' "$SB_WORK" | "$hook" post
  printf '{"session_id":"sess-x","tool_use_id":"tu-ov-x","agent_id":"agent-x","cwd":"%s"}' "$SB_WORK" | "$hook" post
}

# =============================================================================
# CASE — finish-pr.sh REFUSES A QA VERDICT COMMITTED BY THE IDENTITY (session, agent) THAT WROTE
#        THE CODE.
# =============================================================================
case_finish_pr_refuses_a_verdict_by_the_code_agent() {
  cf_reset
  local id

  # (a) One dispatched agent, one session, wrote the code and the verdict: refused, nothing moved.
  id="$SB_PREFIX-861"
  _ar_landing "$id" agent-dev-1@sess-x agent-dev-1@sess-x
  [ "$AR_RC" -eq 1 ] || cf "(a) a1/X both sides: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"same agent, in the same session"*) : ;; *) cf "(a) the refusal does not say the verdict's agent and session wrote the code" ;; esac
  git -C "$SB_WORK" rev-parse -q --verify "refs/heads/feature/$id-agentcheck" >/dev/null 2>&1 \
    || cf "(a) the branch is gone — the refusal ran after something moved"
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(a) the card left dev_complete/ on a refused landing"
  teardown

  case "$AR_OUT" in *"touches only dev/evidence/"*) cf "(a) the agent committed code, yet the Next names QA evidence committed on the branch" ;; esac
  teardown

  # (g) Dev wrote the code; the verdict's agent committed only its own evidence on the branch, as a brief that put QA's evidence there had it: still
  #     refused (the count is unchanged); the Next names that cause and QA evidence's trunk home, keeps the re-walk as the route, and offers dropping
  #     those commits (a force push) as the operator's act.
  id="$SB_PREFIX-896"
  AR_BEFORE_LAND=_ar_qa_evidence_on_branch _ar_landing "$id" agent-dev-1@sess-x agent-qa-2@sess-x
  [ "$(git -C "$SB_WORK" log --format=%s "feature/$id-agentcheck" -1)" = "[QA] $id: probe output" ] \
    || _control_did_not_run "commit QA's evidence on the branch (the branch tip is not the evidence commit)"
  [ "$AR_RC" -eq 1 ] || cf "(g) QA's evidence on the branch: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"touches only dev/evidence/$id/"*"register-commit.sh --role QA, never on the work branch"*) : ;;
    *) cf "(g) the Next does not name QA's evidence on the branch and its trunk route: $(printf '%s' "$AR_OUT" | grep -F 'Next:' | cut -c1-300)" ;; esac
  case "$AR_OUT" in *"So: have a dispatched QA agent, or a fresh session"*"Or drop those commits instead (the operator's act: file it through ./scripts/ask.sh and carry on)"*"--force-with-lease"*) : ;;
    *) cf "(g) the Next does not keep the re-walk as the route and offer dropping the commits, a force push, as the operator's act" ;; esac
  teardown

  # (h) Control: the verdict's agent committed evidence AND code on the branch: refused, and the Next does not call it evidence.
  id="$SB_PREFIX-897"
  AR_BEFORE_LAND=_ar_qa_evidence_on_branch _ar_landing "$id" agent-qa-2@sess-x agent-qa-2@sess-x
  [ "$AR_RC" -eq 1 ] || cf "(h) code and evidence by the verdict's agent: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"touches only dev/evidence/"*|*"Or drop those commits"*) cf "(h) the agent also committed code, yet the Next names only QA evidence on the branch" ;; esac
  teardown

  # (i) The evidence commit of (g) was claimed by two calls (the verdict's agent's and another's): the several-claimants refusal names
  #     the same cause and keeps its own re-walk as the route.
  id="$SB_PREFIX-898"
  AR_BEFORE_LAND=_ar_qa_evidence_overlapped _ar_landing "$id" agent-dev-1@sess-x agent-qa-2@sess-x
  [ "$(git -C "$SB_WORK" log --format=%s "feature/$id-agentcheck" -1)" = "[QA] $id: probe output" ] \
    || _control_did_not_run "commit QA's evidence on the branch under two overlapping calls (the branch tip is not the evidence commit)"
  [ "$AR_RC" -eq 1 ] || cf "(i) overlapped evidence commit: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"one of the identities that claimed code commit"*) : ;; *) cf "(i) the refusal is not the several-claimants one: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$AR_OUT" in *"touches only dev/evidence/$id/"*"So: have a dispatched QA agent, or a fresh session"*"Its calls must not have run while"*"Or drop those commits instead (the operator's act"*) : ;;
    *) cf "(i) the several-claimants Next does not name QA's evidence on the branch, keep its re-walk and offer the drop as the operator's act" ;; esac
  teardown

  # (b) The session's own thread wrote both, in ONE session: refused.
  id="$SB_PREFIX-862"
  _ar_landing "$id" main@sess-x main@sess-x
  [ "$AR_RC" -eq 1 ] || cf "(b) main/X both sides: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  teardown

  # (c) Control: two dispatched agents of one session (an orchestrated run's Dev and QA legs) —
  #     lands, and the records reach the remote with the trunk push.
  id="$SB_PREFIX-863"
  _ar_landing "$id" agent-dev-1@sess-x agent-qa-2@sess-x
  [ "$AR_RC" -eq 0 ] || cf "(c) a1/X vs a2/X: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5)"
  origin_has_path "progress/qa_complete/$id-agentcheck.md" || cf "(c) a1/X vs a2/X: the card did not reach qa_complete/"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(c) both sides carry a record, yet the check printed UNRUNNABLE" ;; esac
  [ -n "$(git -C "$SB_WORK" ls-remote origin 'refs/kit-agent/*' 2>/dev/null)" ] \
    || cf "(c) no refs/kit-agent/* on the remote after the landing pushed the trunk"
  teardown

  # (d) Control: the session's own thread in two DIFFERENT sessions (a fresh top-level QA session)
  #     — lands.
  id="$SB_PREFIX-866"
  _ar_landing "$id" main@sess-x main@sess-y QA
  [ "$AR_RC" -eq 0 ] || cf "(d) main/X vs main/Y: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(d) both sides carry a record, yet the check printed UNRUNNABLE" ;; esac
  teardown

  # (e) No record on either side (hooks not wired): the check did not run, and the landing REFUSES (agent-check-unrunnable), naming UNRUNNABLE and the route.
  id="$SB_PREFIX-864"
  _ar_landing "$id" none none
  [ "$AR_RC" -eq 1 ] || cf "(e) no records: finish-pr exited $AR_RC, want the refusal's 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(e) no records, and no 'AGENT_CHECK: UNRUNNABLE' line — a check that did not run must say so" ;; esac
  case "$AR_OUT" in *"setup.sh --kit-only"*) : ;; *) cf "(e) no records, and the refusal names no route" ;; esac
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(e) the card left dev_complete/ on a refused landing"
  teardown

  # (crlf) The verdict's heading line ends in CRLF, which the gate's own heading pattern reads: the agent check finds the verdict commit too, so
  #     one agent's code and verdict is refused qa-verdict-same-agent, not agent-check-unrunnable for a verdict it could not find.
  id="$SB_PREFIX-899"
  AR_VERDICT_CRLF=1 _ar_landing "$id" agent-dev-1@sess-x agent-dev-1@sess-x
  git -C "$SB_WORK" show "$SB_TRUNK:progress/dev_complete/$id-agentcheck.md" 2>/dev/null | LC_ALL=C grep -c $'^## QA Verdict\r$' >/dev/null \
    || _control_did_not_run "commit a verdict whose heading line ends in CRLF"
  [ "$AR_RC" -eq 1 ] || cf "(crlf) CRLF heading: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"same agent, in the same session"*) : ;; *) cf "(crlf) a verdict under a CRLF heading is not read as the verdict (the refusal is not qa-verdict-same-agent): $(printf '%s' "$AR_OUT" | grep -E 'UNRUNNABLE|Error:' | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown

  # (f) The verdict is recorded and the code is not: UNRUNNABLE, refused.
  id="$SB_PREFIX-865"
  _ar_landing "$id" none agent-qa-2@sess-x
  [ "$AR_RC" -eq 1 ] || cf "(f) code unrecorded: finish-pr exited $AR_RC, want the refusal's 1: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(f) code commits unrecorded, and no 'AGENT_CHECK: UNRUNNABLE' line" ;; esac
  teardown

  finish "finish-pr.sh refuses a verdict whose (session, agent) committed the branch's code (a1/X twice, main/X twice; a Next that names QA's own evidence on the branch only when that is all the agent committed there), lands a1/X vs a2/X and main/X vs main/Y and pushes the records, and refuses (naming UNRUNNABLE) when either side has no record"
}

# =============================================================================
# CASE — subtask.sh move <slice> qa_complete APPLIES THE SAME CHECK TO A SLICE'S OWN VERDICT.
#        The real order: the slice card is in dev_complete/ with no verdict; Dev commits on the
#        slice's branch; QA writes the slice's ## QA Verdict on the trunk; then the move.
# =============================================================================
case_subtask_move_refuses_a_verdict_by_the_code_agent() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh move <slice> qa_complete refuses a slice verdict committed by the identity that wrote its code" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local p row qa want f full sb out rc
  for row in 867:agent-dev-1@sess-x:1 868:agent-qa-2@sess-x:0; do
    p="$SB_PREFIX-${row%%:*}"; qa="${row#*:}"; want="${qa##*:}"; qa="${qa%:*}"
    make_sandbox
    _seed_parent "$p"
    sb="feature/${p}-s1-agent"
    f="$(_seed_subtask "$p" s1 dev_complete agent "A slice under the agent check" "$sb")"
    full="$SB_TMP/slice-with-verdict.md"
    cp "$f" "$full"
    awk '/^## QA Verdict/ { skip = 1; next } skip && /^## / { skip = 0 } !skip { print }' "$full" > "$f"
    publish_sandbox
    _ar_slice_dev() { git checkout -q -b "$sb" "$SB_TRUNK" && _ar_commit "slice${p##*-}.txt" "[Dev] ${p}-s1: a real change" && git push -q -u origin "$sb" && git checkout -q "$SB_TRUNK"; }
    _ar_call agent-dev-1@sess-x "tu-sdev-$p" _ar_slice_dev
    _ar_slice_qa() { cp "$full" "$f" && git add "$f" && MSG_OK=1 git commit -q -m "[QA] ${p}-s1: QA verdict" && git push -q origin "$SB_TRUNK"; }
    _ar_call "$qa" "tu-sqa-$p" _ar_slice_qa
    out="$( cd "$SB_WORK" && "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
    if [ "$want" = 1 ]; then
      [ "$rc" -eq 1 ] || cf "(${qa}) same identity on the slice's code and verdict: subtask.sh move exited $rc, want 1: $(printf '%s' "$out" | tail -5 | tr '\n' '|')"
      origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-agent.md" || cf "(${qa}) the slice moved on a refused check"
      case "$out" in *"same agent, in the same session"*) : ;; *) cf "(${qa}) the refusal is not the same-agent one: $(printf '%s' "$out" | tail -3 | tr '\n' '|')" ;; esac
    else
      [ "$rc" -eq 0 ] || cf "(${qa}) different identities: subtask.sh move exited $rc, want 0: $(printf '%s' "$out" | tail -5 | tr '\n' '|')"
      origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-agent.md" || cf "(${qa}) the slice did not advance to qa_complete/"
      case "$out" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(${qa}) both sides carry a record, yet the check printed UNRUNNABLE" ;; esac
    fi
    teardown
  done
  finish "subtask.sh move <slice> qa_complete refuses a slice verdict committed by the (session, agent) that committed the slice branch's code, and moves one committed by another agent"
}

# =============================================================================
# CASE — A QA VERDICT THE SEAT TRANSCRIBED UNDER ANOTHER HAT IS REFUSED, NOT WARNED.
# A QA leg's verdict that the Orchestrator transcribes and lands as `--role QA` from an `Orchestrator` hat is refused; a warning is
# too weak a word for that. A dispatched leg DECLARES NO HAT and inherits the seat's (process/contracts/role-gate.md § 2), so the hat
# alone cannot tell a leg's landing from the seat's own: the refusal needs both halves. The declared hat is not the role the landing signs as, AND the
# verdict commit's agent record is `agent=main`, the session's own thread. A verdict a dispatched leg committed lands under the seat's hat.
# =============================================================================
case_finish_pr_refuses_a_qa_verdict_the_seat_wrote_under_another_hat() {
  cf_reset
  local id
  # (a) The seat (hat Orchestrator, thread `main`) wrote the verdict a Dev leg's code is judged by: refused, nothing moved, both routes named.
  id="$SB_PREFIX-871"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-x Orchestrator
  [ "$AR_RC" -eq 1 ] || cf "(a) the seat's own verdict under an Orchestrator hat: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  case "$AR_OUT" in *"own thread, this one or another"*"declared hat is 'Orchestrator'"*) : ;; *) cf "(a) the refusal does not say a session's own thread wrote the verdict under an Orchestrator hat: $(printf '%s' "$AR_OUT" | tail -6 | tr '\n' '|')" ;; esac
  case "$AR_OUT" in *"dispatch"*"declare"*|*"declare"*"dispatch"*) : ;; *) cf "(a) the refusal's Next names no dispatch route and no declare route" ;; esac
  case "$AR_OUT" in *"this one or another"*) : ;; *) cf "(a) the refusal says the verdict is this session's own thread's, which the arm cannot tell from another session's: it must say \"this one or another\"" ;; esac
  case "$AR_OUT" in *"is landed by that QA session"*) : ;; *) cf "(a) the refusal does not name the route a separate QA session's verdict takes: it is landed by the QA session that wrote it" ;; esac
  git -C "$SB_WORK" rev-parse -q --verify "refs/heads/feature/$id-agentcheck" >/dev/null 2>&1 || cf "(a) the branch is gone: the refusal ran after something moved"
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(a) the card left dev_complete/ on a refused landing"
  teardown

  # (b) CONTROL: a dispatched QA leg's verdict lands under the seat's inherited Orchestrator hat, and the warning about the hat still prints.
  id="$SB_PREFIX-872"
  _ar_landing "$id" agent-dev-1@sess-x agent-qa-2@sess-x Orchestrator
  [ "$AR_RC" -eq 0 ] || cf "(b) a leg's verdict under the seat's hat: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  case "$AR_OUT" in *"declared hat"*) : ;; *) cf "(b) the warning about a hat that is not the landing's was dropped for a leg's verdict" ;; esac
  teardown

  # (c) CONTROL: a QA hat with the verdict on the session's own thread (a fresh QA session): lands.
  id="$SB_PREFIX-873"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-y QA
  [ "$AR_RC" -eq 0 ] || cf "(c) a QA hat, verdict by main in another session: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  teardown

  # (d) CONTROL: the first word is read without regard to case, and more words after it do not matter.
  id="$SB_PREFIX-874"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-y "qa extra words"
  [ "$AR_RC" -eq 0 ] || cf "(d) a hat spelled 'qa extra words': finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  teardown

  # (e) CONTROL: no hat file (an unattended or hookless run): nothing to compare, lands.
  id="$SB_PREFIX-875"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-y none
  [ "$AR_RC" -eq 0 ] || cf "(e) no hat file: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  teardown

  # (f) CONTROL: no agent record at all is UNRUNNABLE and the landing refuses for that, whatever the hat says; the check cannot say who wrote the verdict, and the refusal is not the hat's.
  id="$SB_PREFIX-876"
  _ar_landing "$id" none none Orchestrator
  [ "$AR_RC" -eq 1 ] || cf "(f) no records under an Orchestrator hat: finish-pr exited $AR_RC, want the refusal's 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(f) no records, and no UNRUNNABLE line" ;; esac
  teardown

  # (g) CONTROL: a hat file written with a CRLF ending reads as QA.
  id="$SB_PREFIX-879"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-y "$(printf 'QA\r')"
  [ "$AR_RC" -eq 0 ] || cf "(g) a hat file ending in CRLF: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  teardown

  # (h) The caller's OWN worktree declaration is read before the main checkout's: a QA session in a linked worktree, with an Orchestrator hat left in the
  #     main checkout, lands its own verdict. Read the other way round its verdict was refused under a hat it never wore, and the route looped.
  id="$SB_PREFIX-880"
  _ar_landing "$id" agent-dev-1@sess-x main@sess-y Orchestrator QA
  [ "$AR_RC" -eq 0 ] || cf "(h) a QA hat in the linked worktree the landing runs from, an Orchestrator hat in the main checkout: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
  teardown

  finish "finish-pr.sh refuses a QA verdict committed by a session's own thread when the declared hat is not the landing's role, and lands a leg's verdict under the seat's hat, a QA hat, no hat file, a hat spelled in another case or with a CRLF, the caller's own worktree hat over the main checkout's, and a landing with no agent record"
}

# =============================================================================
# CASE - THE SEAT-HAT REFUSAL NAMES scripts/lib/hat-file.sh AND ITS RESTORE ROUTE WHEN THAT LIBRARY FAILED TO LOAD.
# lib/agent-record.sh sources lib/hat-file.sh from its own directory for the hat file's path. In a tree where that file is missing the path is unknown, so the Next
# names the library by its path with the scripts/ prefix every other refusal uses, and the command that restores it: "the hat file named in lib/hat-file.sh" alone would
# point at the missing file with no way back. (The refusal is driven through the library, with agent-record.sh copied ALONE into a directory: finish-pr.sh loads hat-file.sh itself.)
# =============================================================================
case_the_seat_hat_refusal_names_the_hat_file_library_and_its_restore_route_when_it_failed_to_load() {
  cf_reset
  local id="$SB_PREFIX-878" d br out rc
  _ar_landing "$id" agent-dev-1@sess-x main@sess-x Orchestrator
  [ "$AR_RC" -eq 1 ] || cf "(premise) the seat's own verdict under an Orchestrator hat: finish-pr exited $AR_RC, want 1"
  d="$SB_TMP/lone-agent-record"; mkdir -p "$d"
  cp "$SB_WORK/scripts/lib/agent-record.sh" "$d/agent-record.sh"
  br="$(git -C "$SB_WORK" rev-parse "refs/heads/feature/$id-agentcheck" 2>/dev/null)"
  rc=0; out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh && . "$1/agent-record.sh" && kit_agent_landing_check "$2" "origin/$3" "$4" "$5" progress Orchestrator QA' _ "$d" "$SB_WORK" "$SB_TRUNK" "$id" "$br" 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) the library alone (no hat-file.sh beside it) did not refuse the seat's verdict: exit $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' | grep -F 'declare the QA hat first' >/dev/null || cf "(a) (control) the refusal's Next is not the seat-hat one: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'scripts/lib/hat-file.sh' >/dev/null || cf "(a) the Next does not name scripts/lib/hat-file.sh by its path when the library failed to load: $(printf '%s' "$out" | grep -F 'Next:' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'git checkout -- scripts/lib/hat-file.sh' >/dev/null || cf "(a) the Next does not give the route that restores scripts/lib/hat-file.sh"
  # the healthy tree: hat-file.sh beside it, so the path is named, and no word about a library that failed to load
  cp "$SB_WORK/scripts/lib/hat-file.sh" "$d/hat-file.sh"
  rc=0; out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh && . "$1/agent-record.sh" && kit_agent_landing_check "$2" "origin/$3" "$4" "$5" progress Orchestrator QA' _ "$d" "$SB_WORK" "$SB_TRUNK" "$id" "$br" 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep -F "$(_sandbox_hat_file)" >/dev/null || cf "(b) (control) with hat-file.sh beside it the Next does not name the hat file's own path: $(printf '%s' "$out" | grep -F 'Next:' | cut -c1-400)"
  printf '%s\n' "$out" | grep -F 'failed to load' >/dev/null && cf "(b) with hat-file.sh beside it the Next still talks of a library that failed to load"
  finish "the seat-hat refusal names the hat file's path from lib/hat-file.sh when it loads, and names scripts/lib/hat-file.sh with the command that restores it when it did not"
  teardown
}

# =============================================================================
# CASE — A QA LEG IN AN ISOLATED COPY CUT BEFORE ITS CARD MOVED CAN LAND ITS OWN VERDICT BY THE ROUTE THE REFUSAL PRINTS.
# A QA leg ran in the isolated worktree its dispatch made, cut while the card was still in in_progress/. The card reached dev_complete/ on the
# trunk afterwards, so the copy's HEAD and merge-base hold no such path. The leg followed the printed route exactly (`git fetch`, `git checkout
# <remote>/<trunk> -- <path>`), filled the verdict table, and register-commit.sh refused again: with no base copy to derive from, every line the
# trunk's card holds that the edit REPLACED (the table's placeholder rows) read as a line the trunk gained. The route led back to its own refusal.
#   (a) CONTROL: a card hand-made in the copy, never taken from the trunk, is still refused (the guard stays armed);
#   (b) the printed route, then the verdict, lands, and the line the trunk gained after the cut survives.
# =============================================================================
case_a_qa_leg_in_an_isolated_copy_cut_before_the_card_moved_lands_its_verdict_by_the_printed_route() {
  cf_reset
  local id="$SB_PREFIX-877" slug=leg leg out rc f
  f="progress/dev_complete/$id-$slug.md"
  make_sandbox
  seed_issue in_progress "$id" "$slug" chore "A verdict landed from an isolated copy" "feature/$id-$slug"
  publish_sandbox
  # The dispatch's isolated copy, cut now: the card is in in_progress/ here.
  leg="$SB_WORK/.claude/worktrees/agent-leg1"
  mkdir -p "$SB_WORK/.claude/worktrees"
  git -C "$SB_WORK" worktree add -q --detach "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_a_qa_leg_in_an_isolated_copy: could not cut the leg's copy."
  # The trunk moves on: the Dev leg hands the card over, with the verdict table to fill and a line the copy never saw.
  git -C "$SB_WORK" mv "progress/in_progress/$id-$slug.md" "$f" >/dev/null 2>&1
  awk '/^## QA Verdict/ { print; print ""; print "| AC id | verdict | evidence kind | evidence pointer |"; print "|---|---|---|---|"; print "| AC1 | `<placeholder>` | `<placeholder>` | `<placeholder>` |"; print "| shadow-check | `<placeholder>` | `<placeholder>` | `<placeholder>` |"; skip = 1; next }
       skip && /^## / { skip = 0 } !skip { print }' "$SB_WORK/$f" > "$SB_TMP/handover.md" && cp "$SB_TMP/handover.md" "$SB_WORK/$f"
  echo "- 2026-01-02 [Dev] Ready for review: the handover line the leg's copy never saw." >> "$SB_WORK/$f"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[Dev] $id → dev_complete: ready for review" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_a_qa_leg_in_an_isolated_copy: could not push the handover."
  origin_has_path "$f" || _fixture_die "case_a_qa_leg_in_an_isolated_copy: the handover did not reach the trunk."

  # (a) CONTROL: a card the leg wrote by hand, never taken from the trunk, lacks the trunk's lines: refused, the trunk unchanged.
  mkdir -p "$leg/progress/dev_complete"
  { printf -- '---\nid: %s\ntype: chore\ntitle: x\nbranch: n/a\npr: null\ncreated_at: 2026-01-01\ncreated_by: PM\nforks: none\n---\n\n# %s — x\n\n## QA Verdict\n\n' "$id" "$id"
    printf '| AC id | verdict | evidence kind | evidence pointer |\n|---|---|---|---|\n| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |\n'; } > "$leg/$f"
  rc=0; out="$( cd "$leg" && ./scripts/register-commit.sh --role QA --message "$id: QA verdict" "$f" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a control) a card written by hand in the copy, lacking the trunk's lines, landed with exit 0"
  origin_file_contains "$f" 'the handover line' || cf "(a control) the refused landing removed the handover line from the trunk"
  mv "$leg/$f" "$SB_TMP/handmade-card.md"
  # (b) The printed route: fetch, take the trunk's copy, fill the table, land.
  git -C "$leg" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$leg" checkout -q "origin/$SB_TRUNK" -- "$f" >/dev/null 2>&1 || _fixture_die "case_a_qa_leg_in_an_isolated_copy: the leg could not check the trunk's card out."
  sed -e 's#^| AC1 | .*#| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |#' \
      -e 's#^| shadow-check | .*#| shadow-check | — | — | assertions removed: none |#' "$leg/$f" > "$SB_TMP/filled.md" && cp "$SB_TMP/filled.md" "$leg/$f"
  rc=0; out="$( cd "$leg" && ./scripts/register-commit.sh --role QA --message "$id: QA verdict" "$f" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the leg took the trunk's card by the route the refusal prints, filled the verdict table and was refused again (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_file_contains "$f" '^| AC1 | PASS |' || cf "(b) the verdict did not reach the trunk"
  origin_file_contains "$f" 'the handover line' || cf "(b) the handover line the trunk gained after the cut did not survive the landing"
  # (c) CONTROL: the same hand-made stale copy, `git add`ed by hand, is still refused. The index copy is a base only where nothing else is, and a base
  #     that is the file itself leaves every trunk line the file lacks reading as a line the copy would delete.
  git -C "$leg" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$leg" reset -q >/dev/null 2>&1; git -C "$leg" checkout -q -- . >/dev/null 2>&1
  git -C "$leg" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  { printf -- '---\nid: %s\ntype: chore\ntitle: x\nbranch: n/a\npr: null\ncreated_at: 2026-01-01\ncreated_by: PM\nforks: none\n---\n\n# %s — x\n\n## QA Verdict\n\n| AC id | verdict | evidence kind | evidence pointer |\n|---|---|---|---|\n| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |\n' "$id" "$id"; } > "$SB_TMP/stale-card.md"
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/old-leg" "$(git -C "$SB_WORK" rev-list --max-parents=0 HEAD | tail -1)" >/dev/null 2>&1 || _fixture_die "case_a_qa_leg_in_an_isolated_copy: could not cut the oldest copy."
  mkdir -p "$SB_TMP/old-leg/progress/dev_complete"; cp "$SB_TMP/stale-card.md" "$SB_TMP/old-leg/$f"; git -C "$SB_TMP/old-leg" add "$f" >/dev/null 2>&1
  rc=0; out="$( cd "$SB_TMP/old-leg" && ./scripts/register-commit.sh --role QA --message "$id: stale" "$f" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c control) a stale copy of a path the checkout never held, staged by hand, landed with exit 0"
  printf '%s' "$out" | grep -F 'lacks a line the trunk gained' >/dev/null || cf "(c control) the refusal of a hand-staged stale copy is not the stale-checkout one: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "a QA leg in an isolated copy cut before its card reached dev_complete/ lands its verdict by the route register-commit.sh's refusal prints, and a hand-made copy that lacks the trunk's lines, staged or not, is still refused"
  teardown
}

# =============================================================================
# CASE — THE INDEX COPY IS A BASE ONLY WHERE NO OTHER BASE EXISTS.
# A path this checkout's HEAD deleted after the merge-base still has the merge-base's copy to derive from; a file staged over it that deliberately drops
# a line must land. With the staged file itself as the base, the dropped line would read as one the trunk gained.
# =============================================================================
case_the_index_copy_is_a_stale_guard_base_only_where_no_other_base_exists() {
  cf_reset
  local id="$SB_PREFIX-878" slug=drop leg out rc f
  f="progress/dev_complete/$id-$slug.md"
  make_sandbox
  seed_issue dev_complete "$id" "$slug" chore "A deliberate removal from a copy whose HEAD lacks the path" "feature/$id-$slug"
  echo "- 2026-01-02 [Dev] A line the leg means to drop." >> "$SB_WORK/$f"
  publish_sandbox
  leg="$SB_WORK/.claude/worktrees/agent-leg2"
  mkdir -p "$SB_WORK/.claude/worktrees"
  git -C "$SB_WORK" worktree add -q --detach "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_the_index_copy: could not cut the leg's copy."
  # The copy's HEAD deletes the card after the merge-base, locally.
  git -C "$leg" rm -q "$f" >/dev/null 2>&1 || _fixture_die "case_the_index_copy: could not remove the card in the leg's copy."
  MSG_OK=1 git -C "$leg" commit -q --no-verify -m "[QA] $id: drop the copy" >/dev/null 2>&1 || _fixture_die "case_the_index_copy: could not commit the removal."
  # The route puts the trunk's card back and stages it; the leg drops one line on purpose and stages that.
  git -C "$leg" checkout -q "origin/$SB_TRUNK" -- "$f" >/dev/null 2>&1 || _fixture_die "case_the_index_copy: could not check the trunk's card out."
  grep -v 'A line the leg means to drop' "$leg/$f" > "$SB_TMP/dropped.md" && cp "$SB_TMP/dropped.md" "$leg/$f"
  git -C "$leg" add "$f" >/dev/null 2>&1
  rc=0; out="$( cd "$leg" && ./scripts/register-commit.sh --role QA --message "$id: drop a line" "$f" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "a deliberate removal, staged over a path the copy's HEAD deleted, was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  origin_file_contains "$f" 'A line the leg means to drop' && cf "the removal did not reach the trunk"
  finish "a deliberate removal staged over a path the copy's HEAD deleted after the merge-base lands, because the merge-base's copy is the base and the index copy is used only where no other base exists"
  teardown
}

# =============================================================================
# CASE — A LEG THAT TAKES THE TRUNK'S COPY BY THE PRINTED ROUTE AND THEN WRITES ITS WHOLE STALE COPY OVER IT IS STILL REFUSED.
# `git checkout <remote>/<trunk> -- <path>` leaves the trunk's copy in the INDEX, so the index is a genuine trunk blob and as a base it says nothing
# was gained. A leg that then writes back what it kept (its stale copy, plus its edit) would delete every trunk line the copy lacks. Only the index
# lines the file REPLACED are excused (a verdict table's placeholder rows); a line the file dropped, or never had, still reads as one the trunk gained.
# =============================================================================
case_a_leg_that_writes_its_whole_stale_copy_over_the_trunks_after_the_route_is_still_refused() {
  cf_reset
  local id="$SB_PREFIX-881" slug=keep leg out rc f
  f="progress/dev_complete/$id-$slug.md"
  make_sandbox
  seed_issue in_progress "$id" "$slug" chore "A stale copy written back over the trunk's" "feature/$id-$slug"
  publish_sandbox
  leg="$SB_WORK/.claude/worktrees/agent-leg3"
  mkdir -p "$SB_WORK/.claude/worktrees"
  git -C "$SB_WORK" worktree add -q --detach "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_a_leg_that_writes_its_whole_stale_copy: could not cut the leg's copy."
  cp "$leg/progress/in_progress/$id-$slug.md" "$SB_TMP/kept.md"
  git -C "$SB_WORK" mv "progress/in_progress/$id-$slug.md" "$f" >/dev/null 2>&1
  awk '/^## QA Verdict/ { print; print ""; print "| AC id | verdict | evidence kind | evidence pointer |"; print "|---|---|---|---|"; print "| AC1 | `<placeholder>` | `<placeholder>` | `<placeholder>` |"; print "| shadow-check | `<placeholder>` | `<placeholder>` | `<placeholder>` |"; skip = 1; next }
       skip && /^## / { skip = 0 } !skip { print }' "$SB_WORK/$f" > "$SB_TMP/handover.md" && cp "$SB_TMP/handover.md" "$SB_WORK/$f"
  echo "- 2026-01-02 [Dev] Ready for review: the handover line the kept copy never saw." >> "$SB_WORK/$f"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[Dev] $id → dev_complete: ready for review" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_a_leg_that_writes_its_whole_stale_copy: could not push the handover."
  # The route, then the leg writes back the whole text it kept, with its own edit of the table.
  git -C "$leg" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$leg" checkout -q "origin/$SB_TRUNK" -- "$f" >/dev/null 2>&1 || _fixture_die "case_a_leg_that_writes_its_whole_stale_copy: the leg could not check the trunk's card out."
  sed -e 's#^| AC1 | .*#| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |#' "$SB_TMP/kept.md" > "$leg/$f"
  rc=0; out="$( cd "$leg" && ./scripts/register-commit.sh --role QA --message "$id: QA verdict" "$f" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(S2b) the leg wrote its whole stale copy over the trunk's card after the route, and the landing deleted the trunk's handover line (exit 0)"
  printf '%s' "$out" | grep -F 'lacks a line the trunk gained' >/dev/null || cf "(S2b) the refusal is not the stale-checkout one: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F 'keep the lines you changed, not the whole file' >/dev/null || cf "(S2b) the refusal's Next does not say to keep the lines you changed, not the whole file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F 'its HEAD lacks the path' | grep -F 'until the landing has printed that it Cleared the copy' >/dev/null || cf "(S2b) the refusal, in a checkout whose HEAD lacks the path, does not say which line ends the wait to commit code: $(printf '%s' "$out" | grep -F 'Next:' | cut -c1-900)"
  origin_file_contains "$f" 'the handover line' || cf "(S2b) the trunk lost its handover line"
  finish "a leg that takes the trunk's card by the printed route and then writes its whole stale copy over it is refused, and told to keep the lines it changed"
  teardown
}

# =============================================================================
# CASE — A CORRECTION OF A LINE THE TRUNK GAINED LANDS BY THE ROUTE THE REFUSAL PRINTS FOR IT, AND NOBODY'S LINE IS LOST.
# A branch worktree whose HEAD holds the card corrects a line landed after the cut. Another session has since added a line the worktree's file lacks, and the
# local trunk is behind that landing.
#   (a) CONTROL: the route for an edit that only adds lines ends in the refusal again (the guard is what stands between a stale copy and the trunk);
#   (b) the worktree command, run as printed, holds the other session's line, and the correction made in that copy lands beside it.
# =============================================================================
case_a_correction_of_a_line_the_trunk_gained_lands_by_the_printed_route_and_no_other_line_is_lost() {
  cf_reset
  local id="$SB_PREFIX-884" slug=correct leg other f out rc cmd dir
  f="progress/in_progress/$id-$slug.md"
  make_sandbox
  seed_issue in_progress "$id" "$slug" chore "A line corrected after it landed" "feature/$id-$slug"
  publish_sandbox
  leg="$SB_TMP/leg-correct"; other="$SB_TMP/other"
  git -C "$SB_WORK" worktree add -q -b "feature/$id-$slug" "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not cut the branch's worktree."
  git -C "$SB_WORK" worktree add -q --detach "$other" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not make the other session's checkout."
  # Pushed from the other checkout, so the local trunk stays behind.
  _ccl_push() { echo "$1" >> "$other/$f"; git -C "$other" add -A >/dev/null 2>&1; MSG_OK=1 git -C "$other" commit -q --no-verify -m "[PM] $id: a note" >/dev/null 2>&1; git -C "$other" push -q origin "HEAD:refs/heads/$SB_TRUNK" >/dev/null 2>&1; origin_file_contains "$f" "^$1" || _fixture_die "${FUNCNAME[0]}: '$1' did not reach the trunk."; }
  _ccl_fix() { sed 's/^The count is 12/The count is 13/' "$1/$f" > "$SB_TMP/ccl.md" && cp "$SB_TMP/ccl.md" "$1/$f"; }
  _ccl_land() { rc=0; out="$( cd "$1" && ./scripts/register-commit.sh --role Dev --message "$id: correct the count" "$f" 2>&1 )" || rc=$?; }
  _ccl_push "The count is 12, says the note."
  git -C "$leg" show "origin/$SB_TRUNK:$f" > "$leg/$f"; _ccl_fix "$leg"
  _ccl_push "The other session's line."
  [ "$(git -C "$SB_WORK" rev-parse "$SB_TRUNK")" != "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")" ] || _fixture_die "${FUNCNAME[0]}: the local trunk is not behind."
  _ccl_land "$leg"
  [ "$rc" -eq 1 ] || cf "a stale copy that corrects one line and lacks another was not refused (exit $rc)"
  # (a)
  git -C "$leg" checkout -q "origin/$SB_TRUNK" -- "$f" >/dev/null 2>&1; _ccl_fix "$leg"; _ccl_land "$leg"
  [ "$rc" -eq 1 ] || cf "(a control) the trunk's copy checked out in the branch's worktree, a line of it changed, was not refused (exit $rc)"
  # (b)
  printf '%s\n' "$out" | grep "If your edit only adds lines, .* git checkout .*If your edit changes or removes a line, .* git worktree add .* there, in the trunk's copy" >/dev/null \
    || cf "(b) the refusal does not give each kind of edit its route, the second one made in the trunk's copy: $(printf '%s' "$out" | grep -F 'Next:' | cut -c1-900)"
  cmd="$(printf '%s\n' "$out" | grep -oE 'git worktree add --detach [^ ]+ [^ ,]+' | sed 's/<[a-z]*>/fix/')"
  dir="$leg/$(printf '%s\n' "$cmd" | awk '{ print $5 }')"
  ( cd "$leg" && eval "$cmd" ) >/dev/null 2>&1 || cf "(b) the printed worktree command failed: ${cmd:-none was printed}"
  grep -F "The other session's line." "$dir/$f" >/dev/null 2>&1 || cf "(b) the copy the printed command makes ($cmd) lacks the line another session landed"
  _ccl_fix "$dir"; _ccl_land "$dir"
  [ "$rc" -eq 0 ] || cf "(b) the correction made in the copy the printed command makes was refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_file_contains "$f" '^The count is 13, says the note' || cf "(b) the correction did not reach the trunk"
  origin_file_contains "$f" '^The count is 12' && cf "(b) the trunk still holds the line that was corrected"
  origin_file_contains "$f" "^The other session's line" || cf "(b) the trunk lost the other session's line"
  unset -f _ccl_push _ccl_fix _ccl_land
  finish "a correction of a line the trunk gained after the cut lands by the worktree command the refusal prints, with the local trunk behind, and another session's line stays"
  teardown
}

# =============================================================================
# CASE — A BLANK FILLED IN THE TRUNK'S COPY OF A CARD THAT MOVED AFTER THE CHECKOUT WAS CUT LANDS, AND NOTHING ANOTHER SESSION WROTE IS LOST.
# dev.md's handoff copies the card with `git show <remote>/<trunk>:<card> > <card>`, which leaves no copy in the index. Where the card reached dev_complete/ after the
# branch was cut, HEAD and the merge-base hold it at in_progress/ only, and the filled `Broken: <placeholder>` read as a line the trunk gained.
#   Refused, the trunk's text intact: (a) a blank dropped; (b) one blank filled and its neighbour dropped; (c) a line another session added beside the blank after the copy was
#   taken; (d) that line, which holds an angle bracket itself, written over in a fresh copy; (e) a sentence without a blank that stood at the cut, written over;
#   (g) a blank another session filled first; (i) a second blank of the same words, added after the copy was taken. (f) The recipe on a fresh copy lands and keeps the neighbours. (h) The token is KIT_TEMPLATE_TOKEN.
# =============================================================================
case_a_card_filled_after_its_move_lands_and_no_line_another_session_wrote_is_lost() {
  cf_reset
  local id="$SB_PREFIX-882" slug=blank leg leg2 f out rc t r
  f="progress/dev_complete/$id-$slug.md"
  make_sandbox
  seed_issue in_progress "$id" "$slug" chore "A blank filled after the move" "feature/$id-$slug"
  printf '\n## Ablation\n\nThe old sentence the PM wrote.\nBroken: <placeholder>\nRed line: <placeholder>\n\n## Notes\n\n' >> "$SB_WORK/progress/in_progress/$id-$slug.md"
  publish_sandbox
  leg="$SB_TMP/leg-a"; leg2="$SB_TMP/leg-b"
  for t in "$leg" "$leg2"; do
    git -C "$SB_WORK" worktree add -q --detach "$t" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not cut a leg's copy."
    mkdir -p "$t/progress/dev_complete"
  done
  git -C "$SB_WORK" mv "progress/in_progress/$id-$slug.md" "$f" >/dev/null 2>&1
  echo "- 2026-01-02 [Dev] The move's own line." >> "$SB_WORK/$f"
  sbcommit -am "[Dev] $id → dev_complete: ready" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  origin_has_path "$f" || _fixture_die "${FUNCNAME[0]}: the move did not reach the trunk."
  _cfl_take() { git -C "$1" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$1" show "origin/$SB_TRUNK:$f" > "$1/$f"; }
  _cfl_edit() { sed "$@" "$leg/$f" > "$SB_TMP/cfl.md" && cp "$SB_TMP/cfl.md" "$leg/$f"; }
  _cfl_land() { rc=0; out="$( cd "$1" && ./scripts/register-commit.sh --role Dev --message "$id: Handoff to QA notes" "$f" 2>&1 )" || rc=$?; }
  _cfl_refused() {   # $1 = row, $2 = the trunk line that must be there still
    [ "$rc" -eq 1 ] || cf "$1 landed or failed otherwise (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    case "$out" in *'lacks a line the trunk gained'*"$2"*) ;; *) cf "$1 the refusal does not name '$2': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    origin_file_contains "$f" "^$2" || cf "$1 the trunk lost '$2'"
  }
  _cfl_take "$leg"; cp "$leg/$f" "$SB_TMP/before.md"
  _cfl_edit -e '/^Broken: /d'; _cfl_land "$leg"; _cfl_refused "(a) a blank dropped" 'Broken: <placeholder>'
  cp "$SB_TMP/before.md" "$leg/$f"
  _cfl_edit -e '/^Broken: /d' -e 's/^Red line: .*/Red line: mine/'; _cfl_land "$leg"; _cfl_refused "(b) one blank filled, its neighbour dropped" 'Broken: <placeholder>'

  # (i) Another session adds a blank that reads as one of the first two.
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1; git -C "$SB_WORK" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  echo 'Red line: <placeholder>' >> "$SB_WORK/$f"
  sbcommit -am "[PM] $id: a second red line to fill" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  [ "$(git -C "$SB_WORK" show "origin/$SB_TRUNK:$f" | grep -c '^Red line: <placeholder>')" = 2 ] || _fixture_die "${FUNCNAME[0]}: the second blank did not reach the trunk."
  cp "$SB_TMP/before.md" "$leg/$f"
  _cfl_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Red line: .*/Red line: mine/'; _cfl_land "$leg"; _cfl_refused "(i) an older copy that lacks the second of two like blanks" 'Red line: <placeholder>'

  # That blank goes again, and a line comes between the first two.
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1; git -C "$SB_WORK" reset -q --hard "origin/$SB_TRUNK" >/dev/null 2>&1
  sed '$d' "$SB_WORK/$f" > "$SB_TMP/cfl.md" && cp "$SB_TMP/cfl.md" "$SB_WORK/$f"
  awk '/^Red line: /{ print "Run it on <host> only, says the other session." } { print }' "$SB_WORK/$f" > "$SB_TMP/cfl.md" && cp "$SB_TMP/cfl.md" "$SB_WORK/$f"
  sbcommit -am "[PM] $id: a line beside the blank" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  origin_file_contains "$f" '^Run it on <host>' || _fixture_die "${FUNCNAME[0]}: the other session's line did not reach the trunk."
  cp "$SB_TMP/before.md" "$leg/$f"
  _cfl_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Red line: .*/Red line: mine/'; _cfl_land "$leg"; _cfl_refused "(c) both blanks filled in a copy older than the line beside them" 'Run it on <host> only'
  _cfl_take "$leg"
  _cfl_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Run it on .*/a line of mine/' -e 's/^Red line: .*/Red line: mine/'; _cfl_land "$leg"; _cfl_refused "(d) the other session's line written over" 'Run it on <host> only'
  _cfl_take "$leg"
  _cfl_edit -e 's/^The old sentence.*/a line of mine/' -e 's/^Broken: .*/Broken: mine/'; _cfl_land "$leg"; _cfl_refused "(e) a sentence that stood at the cut written over" 'The old sentence the PM wrote'

  # (f) The recipe: a fresh copy, both blanks filled, the handoff added.
  _cfl_take "$leg"; cp "$leg/$f" "$SB_TMP/before.md"
  _cfl_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Red line: .*/Red line: mine/'; printf '\n## Handoff to QA\n\nMy notes.\n' >> "$leg/$f"; _cfl_land "$leg"
  [ "$rc" -eq 0 ] || cf "(f) the blanks filled in a fresh copy of the trunk's card were refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for t in 'Broken: mine' 'Red line: mine' 'My notes' 'Run it on <host> only' 'The old sentence the PM wrote' "- 2026-01-02 .Dev. The move's own line"; do
    origin_file_contains "$f" "^$t" || cf "(f) after the landing the trunk lacks '$t'"
  done
  # (g) A second leg that filled the same blanks in a copy taken before that landing.
  sed -e 's/^Broken: .*/Broken: theirs/' -e 's/^Red line: .*/Red line: theirs/' "$SB_TMP/before.md" > "$leg2/$f"; _cfl_land "$leg2"; _cfl_refused "(g) the same blanks filled by another session first" 'Broken: mine'
  # (h)
  t="$(sed -n "s/^KIT_TEMPLATE_TOKEN='\(.*\)'\$/\1/p" "$SB_WORK/scripts/lib/qa-gate.sh")"; r="$(sed -n "s/^ *blank='\([^']*\)'.*/\1/p" "$SB_WORK/scripts/register-commit.sh")"
  [ -n "$t" ] && [ "$t" = "$r" ] || cf "(h) register-commit.sh's blank ('$r') is not lib/qa-gate.sh's KIT_TEMPLATE_TOKEN ('$t')"
  unset -f _cfl_take _cfl_edit _cfl_land _cfl_refused
  finish "a card filled in the trunk's copy after it changed column lands from a branch cut before the move, and a blank dropped or a line another session wrote is still refused"
  teardown
}

# =============================================================================
# CASE — THE SAME COPY FROM A BRANCH CUT BEFORE THE CARD WAS FILED.
# The merge-base holds the card at no path, so the blanks are those of the commit that filed it. Refused as before: (a) a blank dropped,
# (b) a copy older than a line another session wrote, (c) a blank another session added after the filing, written over, (d) a
# sentence of the filed card written over. (e) The recipe lands and keeps every line of another session.
# =============================================================================
case_a_card_filled_from_a_branch_cut_before_it_was_filed_lands_and_no_other_line_is_lost() {
  cf_reset
  local id="$SB_PREFIX-883" slug=late leg f out rc t
  f="progress/dev_complete/$id-$slug.md"
  make_sandbox
  publish_sandbox
  leg="$SB_TMP/leg-late"
  git -C "$SB_WORK" worktree add -q --detach "$leg" "origin/$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: could not cut the leg's copy."
  seed_issue in_progress "$id" "$slug" chore "Filed after the cut" "feature/$id-$slug"
  printf '\n## Ablation\n\nThe old sentence the PM wrote.\nBroken: <placeholder>\nRed line: <placeholder>\n\n## Notes\n\n' >> "$SB_WORK/progress/in_progress/$id-$slug.md"
  publish_sandbox
  mkdir -p "$SB_WORK/progress/dev_complete" "$leg/progress/dev_complete"
  git -C "$SB_WORK" mv "progress/in_progress/$id-$slug.md" "$f" >/dev/null 2>&1
  _clf_push() { sbcommit -am "$1" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; }
  _clf_push "[Dev] $id → dev_complete: ready"
  origin_has_path "$f" || _fixture_die "${FUNCNAME[0]}: the move did not reach the trunk."
  [ -z "$(git -C "$leg" ls-files "progress/*/$id-*")" ] || _fixture_die "${FUNCNAME[0]}: the leg's branch holds the card, so it was not cut before the filing."
  _clf_take() { git -C "$leg" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$leg" show "origin/$SB_TRUNK:$f" > "$leg/$f"; }
  _clf_edit() { sed "$@" "$leg/$f" > "$SB_TMP/clf.md" && cp "$SB_TMP/clf.md" "$leg/$f"; }
  _clf_land() { rc=0; out="$( cd "$leg" && ./scripts/register-commit.sh --role Dev --message "$id: Handoff to QA notes" "$f" 2>&1 )" || rc=$?; }
  _clf_refused() {   # $1 = row, $2 = the trunk line that must be there still
    [ "$rc" -eq 1 ] || cf "$1 landed or failed otherwise (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    case "$out" in *'lacks a line the trunk gained'*"$2"*) ;; *) cf "$1 the refusal does not name '$2': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    origin_file_contains "$f" "^$2" || cf "$1 the trunk lost '$2'"
  }
  _clf_take; cp "$leg/$f" "$SB_TMP/late-before.md"
  _clf_edit -e '/^Broken: /d'; _clf_land; _clf_refused "(a) a blank dropped" 'Broken: <placeholder>'

  awk '/^Red line: /{ print "Run it on <host> only, says the other session." } { print }' "$SB_WORK/$f" > "$SB_TMP/clf.md" && cp "$SB_TMP/clf.md" "$SB_WORK/$f"
  _clf_push "[PM] $id: a line beside the blank"
  origin_file_contains "$f" '^Run it on <host>' || _fixture_die "${FUNCNAME[0]}: the other session's line did not reach the trunk."
  cp "$SB_TMP/late-before.md" "$leg/$f"
  _clf_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Red line: .*/Red line: mine/'; _clf_land; _clf_refused "(b) a copy older than the other session's line" 'Run it on <host> only'
  _clf_take
  _clf_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Run it on .*/a line of mine/' -e 's/^Red line: .*/Red line: mine/'; _clf_land; _clf_refused "(c) the other session's blank written over" 'Run it on <host> only'
  _clf_take
  _clf_edit -e 's/^The old sentence.*/a line of mine/' -e 's/^Broken: .*/Broken: mine/'; _clf_land; _clf_refused "(d) a sentence of the filed card written over" 'The old sentence the PM wrote'
  _clf_take
  _clf_edit -e 's/^Broken: .*/Broken: mine/' -e 's/^Red line: .*/Red line: mine/'; printf '\n## Handoff to QA\n\nMy notes.\n' >> "$leg/$f"; _clf_land
  [ "$rc" -eq 0 ] || cf "(e) the blanks filled in a fresh copy of the trunk's card were refused (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for t in 'Broken: mine' 'Red line: mine' 'My notes' 'Run it on <host> only' 'The old sentence the PM wrote'; do
    origin_file_contains "$f" "^$t" || cf "(e) after the landing the trunk lacks '$t'"
  done
  unset -f _clf_push _clf_take _clf_edit _clf_land _clf_refused
  finish "a card filled in the trunk's copy lands from a branch cut before the card was filed, and a blank dropped or a line another session wrote is still refused"
  teardown
}

# =============================================================================
# CASE — THE LINEAGE KEY NAMES THE SESSION A COMMIT CAME FROM, WITHOUT THE HARNESS, AND SAYS `unstable` WHERE IT CANNOT.
# lib/agent-record.sh's kit_agent_lineage_key walks the ancestors of the process that made a commit (the post-commit hook passes its parent, git) and keys the commit by the NEAREST ancestor that
# is not a shell, git or a transparent wrapper: `<pid>@<start time>@<host>`. A key is never read from anything the author types. An ancestor younger than 600 s is not a session (every
# intermediate that holds a git command for one tool call lives no longer than the harness's own foreground limit), so the key is `unstable`, which the landing reads as UNRUNNABLE and never as
# a second agent. A fake `ps` answers from a table of `pid|ppid|start|etime|comm` rows, so each ancestry is exact.
#   (a) git -> bash -> claude (old) -> its host: the key names claude; a second chain through another shell gives the same key;
#   (b) a transparent wrapper (timeout, env, nohup, xargs, nice, stdbuf, sudo) between the shell and claude: the same key as (a);
#   (c) a python3 child that is seconds old between the commit and claude: `unstable`, never claude's key (the dangerous direction: one session's code commit through a python3 -c, its verdict through a plain shell);
#   (d) a WSL-shaped chain (a per-call Relay, a SessionLeader, init): `unstable`; a comm with a (pid) suffix is matched by its name, so `Relay(348)` is not a wrapper;
#   (e) only shells up to init: `unstable`;
#   (f) two sessions under one shared host give two keys;
#   (g) a harness that exports KIT_SESSION_ID (and KIT_AGENT_ID) is read first, with no walk.
# =============================================================================
_gl_fake_ps() {   # <dir> — a ps in <dir> answering `-o ppid=,lstart=,comm= -p N` and `-o etime= -p N` from $GL_TABLE rows `pid|ppid|start|etime|comm`
  mkdir -p "$1"
  cat > "$1/ps" <<'GLPS'
#!/bin/sh
last=""; for a in "$@"; do last="$a"; done
awk -F'|' -v p="$last" -v mode="$*" '$1 == p { if (mode ~ /etime/) print $4; else print $2 " " $3 " " $5; found = 1 } END { exit !found }' "$GL_TABLE"
GLPS
  chmod +x "$1/ps"; echo mid-for-the-self-test > "$1/mid"   # the machine's id, planted: a container may have none, and the key is then rightly unstable
}
_gl_key() {   # <start pid> — the lineage key for the chain beginning there, from $GL_TABLE through the fake ps
  KIT_AGENT_PS="$SB_TMP/glps/ps" KIT_AGENT_MACHINE_ID_FILES="$SB_TMP/glps/mid" GL_TABLE="$GL_TABLE" bash -c '. "$1"; kit_agent_lineage_key "$2"' _ "$REAL_SCRIPTS/lib/agent-record.sh" "$1" 2>/dev/null
}
case_the_lineage_key_names_the_nearest_session_ancestor_and_is_unstable_where_it_cannot_be_trusted() {
  cf_reset
  local L="kit_agent_lineage_key keys a commit by the nearest ancestor that is not a shell, git or a transparent wrapper, gives the same key through a wrapper, says unstable for an ancestor younger than 600 s, for a per-call Relay and for a chain of shells, separates two sessions under one host, and reads KIT_SESSION_ID first"
  local lib="$REAL_SCRIPTS/lib/agent-record.sh" ka kb kc
  [ -f "$lib" ] || { skp "$L" "scripts/lib/agent-record.sh is absent from this tree"; return; }
  SB_TMP="$(mktemp -d)"; _scratch_register "$SB_TMP"; _gl_fake_ps "$SB_TMP/glps"; GL_TABLE="$SB_TMP/table"
  grep -q 'kit_agent_lineage_key' "$lib" || cf "scripts/lib/agent-record.sh has no kit_agent_lineage_key"
  # (a) two plain chains under one claude, and (f) a second session under the same host
  cat > "$GL_TABLE" <<'GLT'
100|101|Mon Dec 14 23:00:00 2026|00:00|git
101|102|Mon Dec 14 23:00:00 2026|00:01|bash
102|103|Sat Nov 28 15:58:06 2026|16-07:00:00|claude
103|104|Sun Nov 22 13:53:45 2026|22-09:00:00|Code Helper (Plugin)
104|1|Sun Nov 22 13:52:39 2026|22-09:00:00|Code
110|111|Mon Dec 14 23:10:00 2026|00:00|git
111|102|Mon Dec 14 23:10:00 2026|00:01|zsh
120|121|Mon Dec 14 23:10:00 2026|00:00|git
121|122|Mon Dec 14 23:10:00 2026|00:01|bash
122|103|Tue Dec  8 12:50:00 2026|06-10:00:00|claude
GLT
  ka="$(_gl_key 100)"; kb="$(_gl_key 110)"; kc="$(_gl_key 120)"
  case "$ka" in *"102"*) : ;; *) cf "(a) the key does not name the claude ancestor (pid 102): [$ka]" ;; esac
  [ "$ka" != unstable ] && [ -n "$ka" ] || cf "(a) a plain chain under an old session read as [$ka], want its key"
  [ "$ka" = "$kb" ] || cf "(a) a second chain through another shell gave another key: [$ka] [$kb]"
  [ -n "$kc" ] && [ "$kc" != unstable ] && [ "$kc" != "$ka" ] || cf "(f) two sessions under one shared host did not give two keys: [$ka] [$kc]"
  # (b) each transparent wrapper between the shell and claude gives the same key as (a)
  local w
  for w in timeout gtimeout env nohup xargs nice stdbuf sudo; do
    cat > "$GL_TABLE" <<GLT
200|201|Mon Dec 14 23:20:00 2026|00:00|git
201|202|Mon Dec 14 23:20:00 2026|00:01|$w
202|203|Mon Dec 14 23:20:00 2026|00:01|bash
203|103|Sat Nov 28 15:58:06 2026|16-07:00:00|claude
103|104|Sun Nov 22 13:53:45 2026|22-09:00:00|Code Helper (Plugin)
104|1|Sun Nov 22 13:52:39 2026|22-09:00:00|Code
GLT
    kb="$(_gl_key 200)"
    case "$kb" in *"203@"*) : ;; *) cf "(b) a $w between the shell and claude gave [$kb], not claude's key (pid 203)" ;; esac
  done
  # (c) a python3 child seconds old: unstable
  cat > "$GL_TABLE" <<'GLT'
300|301|Mon Dec 14 23:30:00 2026|00:00|git
301|302|Mon Dec 14 23:30:00 2026|00:05|python3
302|303|Mon Dec 14 23:29:55 2026|00:10|bash
303|103|Sat Nov 28 15:58:06 2026|16-07:00:00|claude
103|1|Sun Nov 22 13:53:45 2026|22-09:00:00|Code Helper (Plugin)
GLT
  kb="$(_gl_key 300)"; [ "$kb" = unstable ] || cf "(c) a python3 child seconds old between the commit and claude gave [$kb], want unstable"
  # (d) a WSL-shaped chain: a per-call Relay(348), a SessionLeader, init
  cat > "$GL_TABLE" <<'GLT'
400|401|Mon Dec 14 23:40:00 2026|00:00|git
401|402|Mon Dec 14 23:40:00 2026|00:00|bash
402|403|Mon Dec 14 23:40:00 2026|00:00|Relay(348)
403|404|Mon Dec 14 23:40:00 2026|00:00|SessionLeader
404|2|Mon Dec 14 22:00:00 2026|01:40:00|init
2|1|Mon Dec 14 22:00:00 2026|01:40:00|init-systemd
GLT
  kb="$(_gl_key 400)"; [ "$kb" = unstable ] || cf "(d) a per-call Relay chain gave [$kb], want unstable"
  # (e) only shells up to init
  cat > "$GL_TABLE" <<'GLT'
500|501|Mon Dec 14 23:50:00 2026|00:00|git
501|502|Mon Dec 14 23:50:00 2026|00:01|bash
502|1|Mon Dec 14 22:00:00 2026|01:50:00|zsh
GLT
  kb="$(_gl_key 500)"; [ "$kb" = unstable ] || cf "(e) a chain of shells up to init gave [$kb], want unstable"
  # (g) the harness's own variables win
  kb="$(KIT_AGENT_PS="$SB_TMP/glps/ps" GL_TABLE="$GL_TABLE" KIT_SESSION_ID=sess-9 KIT_AGENT_ID=agent-4 bash -c '. "$1"; kit_agent_git_identity "$2"' _ "$lib" 500 2>/dev/null)"
  [ "$kb" = "agent=agent-4 session=sess-9" ] || cf "(g) KIT_SESSION_ID and KIT_AGENT_ID were not read first: [$kb]"
  kb="$(KIT_AGENT_PS="$SB_TMP/glps/ps" GL_TABLE="$GL_TABLE" KIT_SESSION_ID=sess-9 bash -c '. "$1"; kit_agent_git_identity "$2"' _ "$lib" 500 2>/dev/null)"
  [ "$kb" = "agent=main session=sess-9" ] || cf "(g) KIT_SESSION_ID alone did not read as the session's own thread: [$kb]"
  finish "$L"
}

# =============================================================================
# CASE — THE post-commit HOOK RECORDS A COMMIT BY ITS LINEAGE OR THE HARNESS'S VARIABLES, AND NEVER FAILS A COMMIT.
# scripts/githooks/post-commit writes refs/kit-agent-git/<sha> (the record the landing reads where the Claude hooks wrote none). It is wired like the other githooks, by core.hooksPath.
#   (a) a commit made with KIT_SESSION_ID and KIT_AGENT_ID exported: the record holds `agent=<id> session=<id>`;
#   (b) a commit where `ps` answers nothing: the record is `agent=git session=unstable`, never absent;
#   (c) the library missing (a tree that lost it): the commit still succeeds and no record is written.
# =============================================================================
case_the_post_commit_hook_records_the_commit_and_never_fails_it() {
  cf_reset
  local L="the post-commit githook records refs/kit-agent-git/<sha> from KIT_SESSION_ID and KIT_AGENT_ID, records session=unstable where ps answers nothing, and never fails a commit, whatever it could not read"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/post-commit" sha body
  [ -x "$hook" ] || { cf "scripts/githooks/post-commit is absent or not executable in the sandbox"; finish "$L"; teardown; return; }
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  seed_issue dev_complete "$SB_PREFIX-871" hook chore "A card for the hook" "feature/$SB_PREFIX-871-hook"
  publish_sandbox
  # (a)
  ( cd "$SB_WORK" && echo a > a.txt && git add a.txt && env KIT_SESSION_ID=sess-9 KIT_AGENT_ID=agent-4 MSG_OK=1 git commit -q -m "[Dev] a" ) >/dev/null 2>&1 || cf "(a) the commit failed"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  [ "$body" = "agent=agent-4 session=sess-9" ] || cf "(a) the record is [$body], want agent=agent-4 session=sess-9"
  # (b) ps answers nothing
  mkdir -p "$SB_TMP/nops"; printf '#!/bin/sh\nexit 1\n' > "$SB_TMP/nops/ps"; chmod +x "$SB_TMP/nops/ps"
  ( cd "$SB_WORK" && echo b > b.txt && git add b.txt && env -u KIT_SESSION_ID -u KIT_AGENT_ID KIT_AGENT_PS="$SB_TMP/nops/ps" MSG_OK=1 git commit -q -m "[Dev] b" ) >/dev/null 2>&1 || cf "(b) the commit failed"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  [ "$body" = "agent=git session=unstable" ] || cf "(b) the record is [$body], want agent=git session=unstable"
  # (b2) --no-verify skips only pre-commit and commit-msg, so the record is still written
  ( cd "$SB_WORK" && echo n > n.txt && git add n.txt && env KIT_SESSION_ID=sess-9 git commit -q --no-verify -m "no verify" ) >/dev/null 2>&1 || cf "(b2) the --no-verify commit failed"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  [ "$body" = "agent=main session=sess-9" ] || cf "(b2) a --no-verify commit has the record [$body], want agent=main session=sess-9 (the hook runs after it)"
  # (c) the library gone
  rm -f "$SB_WORK/scripts/lib/agent-record.sh"
  ( cd "$SB_WORK" && echo c > c.txt && git add c.txt && env KIT_SESSION_ID=sess-9 MSG_OK=1 git commit -q -m "[Dev] c" ) >/dev/null 2>&1 || cf "(c) a commit failed because the hook could not load its library"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent-git/$sha" >/dev/null 2>&1 && cf "(c) a record was written with no library"
  finish "$L"
  teardown
}

# _gr_commit <session|-> <command…> — runs <command…> in $SB_WORK as a bare shell would, with KIT_SESSION_ID set (none for -), so the post-commit hook records the commit and the Claude hooks are not involved.
_gr_commit() {
  local s="$1"; shift
  mkdir -p "$SB_TMP/nops"; printf '#!/bin/sh\nexit 1\n' > "$SB_TMP/nops/ps"; chmod +x "$SB_TMP/nops/ps"   # a ps that answers nothing: no usable session
  (
    cd "$SB_WORK" && unset KIT_AGENT_ID
    if [ "$s" = - ]; then unset KIT_SESSION_ID; export KIT_AGENT_PS="$SB_TMP/nops/ps"; else export KIT_SESSION_ID="$s" KIT_AGENT_ID=gr-leg; fi
    "$@"
  ) >/dev/null 2>&1
}

# =============================================================================
# CASE — THE LANDING READS THE GIT RECORD WHERE THE CLAUDE HOOKS WROTE NONE.
# With the hooks off the same-agent check had nothing to read. The post-commit record gives it a session per commit; the landing compares them as it compares the Claude record's.
#   (a) code and verdict from ONE session, no Claude record: refused qa-verdict-same-agent (this landed with AGENT_CHECK: UNRUNNABLE before);
#   (b) code and verdict from two sessions: lands, with no UNRUNNABLE line;
#   (c) a commit with no record at all (neither the Claude hooks nor a git session): UNRUNNABLE is still named.
# =============================================================================
case_the_landing_reads_the_git_record_where_the_claude_hooks_wrote_none() {
  cf_reset
  local id
  _gr_landing() {   # <id> <dev session|-> <qa session|-> — the real order, with no Claude hooks: the commits are made by a bare shell and recorded by the post-commit hook
    local gid="$1" dev="$2" qa="$3" card full
    make_sandbox
    git -C "$SB_WORK" config core.hooksPath scripts/githooks
    seed_issue dev_complete "$gid" agentcheck chore "Agent check" "feature/$gid-agentcheck"
    card="$SB_WORK/progress/dev_complete/$gid-agentcheck.md"; full="$SB_TMP/card-with-verdict.md"
    cp "$card" "$full"; awk '/^## QA Verdict/ { skip = 1; next } skip && /^## / { skip = 0 } !skip { print }' "$full" > "$card"
    publish_sandbox
    _gr_commit "$dev" seed_branch "$gid" agentcheck "agentcheck.txt"
    _gr_qa() { cp "$full" "$card" && git add "$card" && MSG_OK=1 git commit -q -m "[QA] $gid: QA verdict" && git push -q origin "$SB_TRUNK"; }
    _gr_commit "$qa" _gr_qa
    GR_OUT="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$gid" 2>&1 )"; GR_RC=$?
  }
  [ -x "$REAL_SCRIPTS/githooks/post-commit" ] || cf "scripts/githooks/post-commit is absent or not executable, so no commit can be recorded by git"
  id="$SB_PREFIX-872"; _gr_landing "$id" sess-one sess-one
  [ "$GR_RC" -eq 1 ] || cf "(a) one git session made the code and the verdict: finish-pr exited $GR_RC, want 1: $(printf '%s' "$GR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$GR_OUT" in *"qa-verdict-same-agent"*|*"same agent, in the same session"*) : ;; *) cf "(a) the refusal is not qa-verdict-same-agent: $(printf '%s' "$GR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(a) the card left dev_complete/ on a refused landing"
  teardown
  id="$SB_PREFIX-873"; _gr_landing "$id" sess-one sess-two
  [ "$GR_RC" -eq 0 ] || cf "(b) two git sessions: finish-pr exited $GR_RC, want 0: $(printf '%s' "$GR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$GR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(b) two recorded sessions still printed UNRUNNABLE" ;; esac
  teardown
  id="$SB_PREFIX-874"
  _gr_landing "$id" - -
  case "$GR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(c) two commits with no session printed no AGENT_CHECK: UNRUNNABLE: $(printf '%s' "$GR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  finish "the landing compares the post-commit record's sessions where the Claude hooks wrote none: one session for code and verdict is refused qa-verdict-same-agent, two sessions land without an UNRUNNABLE line, and a commit recorded with no usable session still names UNRUNNABLE"
}

# =============================================================================
# CASE — kit_agent_of READS THE CLAUDE RECORD ALONE WHERE IT EXISTS, AND THE GIT RECORD ONLY WHERE IT DOES NOT.
# The Claude record separates dispatched legs by agent id; the git record separates sessions and terminals only. Mixing the two namespaces in one comparison would read one commit as two identities, so
# a commit with a Claude record is read by it alone, and one without falls back to the git record (refs/kit-agent-git/, and its fetched copy refs/kit-agent-git-remote/).
# =============================================================================
case_kit_agent_of_reads_the_claude_record_alone_where_it_exists_and_the_git_record_where_it_does_not() {
  cf_reset
  local L="kit_agent_of prints the Claude record alone for a commit that has one, the git record for a commit that has none, and nothing for a commit with neither"
  local lib="$REAL_SCRIPTS/lib/agent-record.sh" sha got
  make_sandbox
  sha="$(git -C "$SB_WORK" rev-parse HEAD 2>/dev/null)"; [ -n "$sha" ] || { echo x > "$SB_WORK/x" && git -C "$SB_WORK" add x && MSG_OK=1 git -C "$SB_WORK" commit -q -m "[Dev] x"; sha="$(git -C "$SB_WORK" rev-parse HEAD)"; }
  got="$(bash -c '. "$1"; kit_agent_claim "$2" "$3" agent-1 sess-1; kit_agent_claim "$2" "$3" git sess-g refs/kit-agent-git; kit_agent_of "$2" "$3"' _ "$lib" "$SB_WORK" "$sha" 2>/dev/null)"
  [ "$got" = "agent=agent-1 session=sess-1" ] || cf "(a) a commit with both records read [$got], want the Claude record alone"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent/$sha"
  got="$(bash -c '. "$1"; kit_agent_of "$2" "$3"' _ "$lib" "$SB_WORK" "$sha" 2>/dev/null)"
  [ "$got" = "agent=git session=sess-g" ] || cf "(b) a commit with only a git record read [$got], want agent=git session=sess-g"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent-git/$sha"
  got="$(bash -c '. "$1"; kit_agent_of "$2" "$3"' _ "$lib" "$SB_WORK" "$sha" 2>/dev/null)"
  [ -z "$got" ] || cf "(c) a commit with no record read [$got]"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE LANDING REFUSES WHEN THE SAME-AGENT CHECK CANNOT RUN, THE REFUSAL SAYS WHY BY CAUSE, AND `--unchecked "<reason>"` IS THE ONE NAMED ROUTE.
# AGENT_CHECK: UNRUNNABLE used to print and land, so a default install (hooks off) never saw the boundary hold. It is a refusal now (agent-check-unrunnable, its id on the Error line, not only in the
# progress record), and its Next names the cause: no settings file (wire the hooks), a wired project (the commit was made outside a recorded call), and always the override. The override is a flag, never
# an environment variable; it needs a reason, writes `AGENT_CHECK: UNCHECKED — <reason>` into the squash body and the card's Activity line, and never waives a same-agent refusal.
#   (a) no record on either side, no settings file: refused, `(agent-check-unrunnable)` on the Error line, the Next says to wire the hooks and names --unchecked; the card stays in dev_complete/;
#   (b) the same with a settings file that wires agent-record.sh: the Next says the commit was made outside a recorded call, not to wire what is wired;
#   (c) `--unchecked "legacy card"`: lands, the squash body and the card's Activity line carry the reason;
#   (d) `--unchecked ""`: usage refusal (exit 2, unchecked-reason-missing), nothing changed;
#   (e) `--unchecked "r"` on a verdict the same agent made: still refused qa-verdict-same-agent.
# =============================================================================
case_finish_pr_refuses_on_unrunnable_by_cause_and_unchecked_is_the_one_named_route() {
  cf_reset
  local id rc
  id="$SB_PREFIX-891"
  CLAUDE_CODE_SESSION_ID=ar-c1 _ar_landing "$id" none none
  [ "$AR_RC" -eq 1 ] || cf "(a) no records: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AR_OUT" in *"(agent-check-unrunnable)"*) : ;; *) cf "(a) the Error line does not print the rule id (agent-check-unrunnable): $(printf '%s' "$AR_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$AR_OUT" in *"run ./scripts/agent-setup.sh claude"*) : ;; *) cf "(a) in a Claude session with no settings file the Next does not say to wire the hooks" ;; esac
  case "$AR_OUT" in *"--unchecked"*) : ;; *) cf "(a) the Next does not name --unchecked" ;; esac
  teardown
  id="$SB_PREFIX-892"
  AR_SETTINGS=1 _ar_landing "$id" none none
  [ "$AR_RC" -eq 1 ] || cf "(b) a wired project, no records: finish-pr exited $AR_RC, want 1"
  case "$AR_OUT" in *"outside a recorded call"*) : ;; *) cf "(b) a wired project's Next does not say the commit was made outside a recorded call: $(printf '%s' "$AR_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$AR_OUT" in *"agent-setup.sh"*) cf "(b) a wired project is told to wire the hooks again" ;; esac
  teardown
  id="$SB_PREFIX-893"
  AR_ARGS=(--unchecked "legacy card"); _ar_landing "$id" none none; AR_ARGS=()
  [ "$AR_RC" -eq 0 ] || cf "(c) --unchecked with a reason: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  # the SQUASH commit's own body, not the last few commits (the mover's commit message carries the Activity note, which also names the reason)
  git -C "$SB_WORK" log "origin/$SB_TRUNK" --grep='squash-merge' --format=%B -n 1 2>/dev/null | grep -F 'AGENT_CHECK: UNCHECKED — legacy card' >/dev/null || cf "(c) the squash commit's body does not carry the unchecked reason"
  origin_file_contains "progress/qa_complete/$id-agentcheck.md" 'UNCHECKED — legacy card' || cf "(c) the card's Activity line does not carry the unchecked reason"
  teardown
  id="$SB_PREFIX-894"
  AR_ARGS=(--unchecked ""); _ar_landing "$id" none none; AR_ARGS=()
  [ "$AR_RC" -eq 2 ] || cf "(d) --unchecked with an empty reason: finish-pr exited $AR_RC, want the usage refusal's 2: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AR_OUT" in *"unchecked-reason-missing"*|*"needs a reason"*) : ;; *) cf "(d) the refusal does not say --unchecked needs a reason" ;; esac
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(d) the card left dev_complete/ on a refused call"
  teardown
  id="$SB_PREFIX-895"
  AR_ARGS=(--unchecked "r"); _ar_landing "$id" agent-dev-1@sess-x agent-dev-1@sess-x; AR_ARGS=()
  [ "$AR_RC" -eq 1 ] || cf "(e) --unchecked on a same-agent verdict: finish-pr exited $AR_RC, want 1"
  case "$AR_OUT" in *"same agent, in the same session"*|*"qa-verdict-same-agent"*) : ;; *) cf "(e) --unchecked changed a same-agent refusal into something else: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  finish "finish-pr.sh refuses a landing whose same-agent check could not run (agent-check-unrunnable, id on the Error line, a Next by cause), lands with --unchecked '<reason>' writing the reason into the squash body and the card's Activity, refuses an empty reason (exit 2), and never lets --unchecked waive a same-agent refusal"
}

# =============================================================================
# CASE — THE LANDING COMPARES WITHIN ONE RECORD NAMESPACE, AND ITS NEXT FOR A GIT RECORD NAMES A ROUTE A GIT RECORD CAN TAKE.
# A commit has a Claude record (the hooks saw the call) or a git record (the post-commit hook saw the commit), and a call the hook misses (a run_in_background Bash call fires its post hook at launch) leaves a commit with
# only the second. Comparing a Claude identity with a git identity as strings never matches, so a verdict and a code commit of ONE session passed in silence. The check compares in one namespace: the Claude records if
# the verdict commit and EVERY code commit has one, or a match in them on any one; else the git records if all of them have one, else it is UNRUNNABLE; the namespaces are never ORed (contracts/agent-record.md § 2).
#   (a) the verdict and the code commit have a git record each and no Claude record, one session behind both: refused qa-verdict-same-agent, and the Next does not send the reviewer to a dispatched leg,
#       which shares the session's lineage and would be refused again: it names a separate session or terminal, or wiring the hooks (KIT_SESSION_ID under another harness);
#   (b) the verdict has only a git record and the code commit only a Claude record: UNRUNNABLE, refused agent-check-unrunnable, never a pass; (b2) where the code's git record names no session, the Next does
#       not say it of the verdict; (b3) the other way round, with the hooks wired: the Next names setup.sh, not a verdict made outside a recorded call, and (b4) as (b) with them wired it names that call;
#   (c) the verdict has both records, the code commit only a git record, one session behind both: never a pass, and UNRUNNABLE, not a refusal --unchecked cannot waive (the case below has the rule).
# =============================================================================
_ag_blames() {   # <row> <the Next's words for the state> <words that would blame the wrong commit> — over AG_OUT
  local next; next="$(printf '%s\n' "$AG_OUT" | grep '^Next')"
  [ "$AG_RC" -eq 1 ] || cf "($1) finish-pr exited $AG_RC, want 1"
  case "$next" in *"$2"*) : ;; *) cf "($1) the Next does not say '$2': $(printf '%s' "$next" | cut -c1-300)" ;; esac
  case "$next" in *"$3"*) cf "($1) the Next blames the wrong record: '$3'" ;; esac
}
_ag_setup() {   # <id> — a sandbox in the real landing order up to the verdict: the card in dev_complete/ without its table, published; sets AG_ID, AG_CARD, AG_FULL
  AG_ID="$1"
  make_sandbox
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  seed_issue dev_complete "$AG_ID" agentcheck chore "Agent check" "feature/$AG_ID-agentcheck"
  AG_CARD="$SB_WORK/progress/dev_complete/$AG_ID-agentcheck.md"; AG_FULL="$SB_TMP/card-with-verdict.md"
  cp "$AG_CARD" "$AG_FULL"; awk '/^## QA Verdict/ { skip = 1; next } skip && /^## / { skip = 0 } !skip { print }' "$AG_FULL" > "$AG_CARD"
  publish_sandbox
}
_ag_qa() { cp "$AG_FULL" "$AG_CARD" && git add "$AG_CARD" && MSG_OK=1 git commit -q -m "[QA] ${AG_ID}: QA verdict" && git push -q origin "$SB_TRUNK"; }
_ag_with_session() { local s="$1"; shift; ( export KIT_SESSION_ID="$s" KIT_AGENT_ID=gr-leg; "$@" ); }
_ag_land() { AG_OUT="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$AG_ID" 2>&1 )"; AG_RC=$?; }
case_the_landing_compares_within_one_record_namespace_and_a_git_records_next_names_a_route_it_can_take() {
  cf_reset
  local id="$SB_PREFIX-896"
  _ag_setup "$id"
  _gr_commit sess-s seed_branch "$id" agentcheck agentcheck.txt                    # the code commit: a git record only (session sess-s)
  _gr_commit sess-s _ag_qa                                                          # the verdict: a git record of the same session
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(a) a verdict and a code commit of one session, git records alone: finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"same agent, in the same session"*|*"qa-verdict-same-agent"*) : ;; *) cf "(a) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"dispatched QA agent"*) cf "(a) the Next sends the reviewer to a dispatched QA agent, which shares the lineage and is refused again" ;; esac
  case "$AG_OUT" in *"a fresh session, or a terminal"*) : ;; *) cf "(a) the Next does not name a separate session or terminal for a git record: $(printf '%s' "$AG_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"wire the Claude hooks"*) cf "(a) outside a Claude session the git record's Next says to wire the Claude hooks" ;; esac
  case "$AG_OUT" in *KIT_SESSION_ID*) : ;; *) cf "(a) the git record's Next does not name KIT_SESSION_ID" ;; esac
  CLAUDE_CODE_SESSION_ID=ag-c1 _ag_land
  case "$AG_OUT" in *"wire the Claude hooks"*) : ;; *) cf "(a) in a Claude session with no settings file the git record's Next does not say to wire the Claude hooks" ;; esac
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(a) the card left dev_complete/ on a refused landing"
  teardown
  id="$SB_PREFIX-897"
  _ag_setup "$id"
  ( export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null; _ar_call agent-dev-1@sess-x tu-d seed_branch "$id" agentcheck agentcheck.txt )   # the code commit: a Claude record only
  _gr_commit sess-t _ag_qa                                                          # the verdict: a git record only
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(b) a Claude-only code commit and a git-only verdict: finish-pr exited $AG_RC, want the refusal's 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"(agent-check-unrunnable)"*) : ;; *) cf "(b) the refusal is not agent-check-unrunnable: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  ( cd "$SB_WORK" && . scripts/lib/agent-record.sh && kit_agent_claim . "$(git rev-parse "feature/$id-agentcheck")" git unstable refs/kit-agent-git ) || _control_did_not_run "give the code commit a git record that names no session"
  _ag_land; _ag_blames b2 "a commit named no session" "the verdict's commit named"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent-git/$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"; _cl_wire
  _ag_land; _ag_blames b4 "the verdict was committed outside a recorded call" "setup.sh"
  teardown
  id="$SB_PREFIX-899"
  _ag_setup "$id"
  _gr_commit sess-s seed_branch "$id" agentcheck agentcheck.txt                     # the code commit: a git record only
  ( export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null; _ar_call agent-qa-2@sess-x tu-q _ag_qa )   # the verdict: a Claude record only
  _cl_wire
  _ag_land; _ag_blames b3 "run ./setup.sh --kit-only" "outside a recorded call"
  teardown
  id="$SB_PREFIX-898"
  _ag_setup "$id"
  _gr_commit sess-s seed_branch "$id" agentcheck agentcheck.txt
  _ar_call agent-qa-2@sess-x tu-q _ag_with_session sess-s _ag_qa                    # a Claude record of a leg AND a git record of the same session
  _ag_land
  _sm_unrunnable c
  teardown
  finish "the landing compares in one namespace, never one record against the other: one session behind a verdict and code with git records alone is refused, with a Next that names a separate session or terminal; a mixed verdict and code of one session, and two that share no namespace, are UNRUNNABLE, never a pass"
}

# =============================================================================
# CASE — KIT_SESSION_ID SET PARTWAY THROUGH A CARD DOES NOT MAKE ONE SESSION TWO.
# A commit made with KIT_SESSION_ID set is recorded by it, one made without by its process. The landing compared the two as strings, which never match, so one session that set (or dropped) the variable between
# its code and its verdict landed its own review in silence. Beneath an identity from the variable the git record now holds the committer's process keys, its nearest as `key=`, and two identities of
# different kinds are compared by them: one nearest process is one session; one inside the other's chain, or a commit with no key, cannot be told; two chains apart are two sessions.
# The lineages are _ba_setup's fake ps (sessions A and B under one editor, a `make` under A).
#   (a0) code and verdict by A's process: refused, and the Next says the variable set now does not make this session a second one; (a) A sets it, commits a changed table and lands again: refused the
#       same way (landed before); (a3) session B commits a changed table: lands; (a2) the code with the variable, the verdict without: refused;
#   (b) code by A's process, verdict by B with the variable set: lands, though A and B share the editor's key; (b2) the other way round;
#   (c) code through A's `make`, verdict by A with the variable: agent-check-unrunnable, and the Next names how the code was recorded; (c2) the same with --unchecked: lands; (c3) the other way round;
#   (d) code by A's process, verdict with the variable where ps answers nothing: agent-check-unrunnable; (d2) B follows the Next: lands; (d3), (d4) the other way round, a record like those written
#       before the `key=` line;
#   (g) the code through A's `make` and the verdict with the variable, each recorded by the harness for an agent of its own, and a second code commit by B with no such record: lands, since the harness has
#       told the first two apart; (h) the same agent on both, and the second code commit through A's `make`: refused, and the Next offers no agent dispatched from this session;
#   (i) code and verdict by A's process, and a second code commit with the variable and no key: refused, and --unchecked does not waive it: one certain match is enough;
#   (j) two sessions one process runs (an editor, a server), the reviewer with a variable of its own: refused, since git cannot tell them apart, and the Next says so and that the variable is for the cards
#       after this one; (j2) a session outside that process follows the Next: lands;
#   (l) the code with the variable and the verdict without, one process: refused, and the Next asks for a session with a value of its own, not for another process; (l2) one in the same process follows it: lands;
#   (m) the code committed where no process can be read (a session's first ten minutes), the verdict by B: agent-check-unrunnable, and the Next names the code commit, says a new verdict does not change it and
#       gives --unchecked first; (m2) followed: lands;
#   (k) as (a), in a clone that holds only the fetched records: refused;
#   (e) both with the variable, two values, one process: lands (a harness that names its own sessions is believed, as before);
#   (f) session B's call overlaps a commit A makes with the variable set: A's claim alone (both before).
# =============================================================================
_mk_commit() {   # <pid of _ba_setup's table | nops> <KIT_SESSION_ID | -> <command…> — runs the command in $SB_WORK as that session's, with the variable set or not
  local root="$1" var="$2"; shift 2
  ( cd "$SB_WORK" && unset KIT_SESSION_ID KIT_AGENT_ID
    export KIT_AGENT_PS="$BA_DIR/baps/ps" BA_TABLE="$BA_DIR/batable" BA_ROOT="$root" KIT_AGENT_MACHINE_ID_FILES="$BA_DIR/mid"
    [ "$root" != nops ] || export KIT_AGENT_PS="$BA_DIR/nops/ps"
    [ "$var" = - ] || export KIT_SESSION_ID="$var"
    "$@" ) >/dev/null 2>&1
}
_mk_rewalk() { awk '{ print } /^## QA Verdict$/ { print ""; print "Walked again." }' "$AG_FULL" > "$AG_FULL.2" && mv "$AG_FULL.2" "$AG_FULL" && _ag_qa; }   # a changed table, committed on the trunk
_mk_land() {   # <row> <lands|same|cannot> [<finish-pr argument>…]
  local row="$1" want="$2" rc tail5
  shift 2
  MK_OUT="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$AG_ID" "$@" 2>&1 )"; rc=$?
  tail5="$(printf '%s' "$MK_OUT" | tail -5 | tr '\n' '|' | cut -c1-400)"
  case "$want" in
    lands) [ "$rc" -eq 0 ] || cf "($row) want a landing, finish-pr exited $rc: $tail5" ;;
    same) [ "$rc" -eq 1 ] || cf "($row) one session's code and verdict: finish-pr exited $rc, want 1: $tail5"
          case "$MK_OUT" in *"same agent, in the same session"*) : ;; *) cf "($row) the refusal is not qa-verdict-same-agent: $tail5" ;; esac ;;
    cannot) [ "$rc" -eq 1 ] || cf "($row) want agent-check-unrunnable, finish-pr exited $rc: $tail5"
          case "$MK_OUT" in *"(agent-check-unrunnable)"*) : ;; *) cf "($row) the refusal is not agent-check-unrunnable: $tail5" ;; esac ;;
  esac
}
_mk_says() { case "$MK_OUT" in *"$2"*) : ;; *) cf "($1) the refusal does not say '$2': $(printf '%s' "$MK_OUT" | grep '^Next' | cut -c1-300)" ;; esac; }   # <row> <text>
_mk_only_fetched() {   # the git records as a second clone holds them: under the fetched refs alone
  local sha ref
  git -C "$SB_WORK" for-each-ref --format='%(objectname) %(refname)' refs/kit-agent-git/ | while read -r sha ref; do
    git -C "$SB_WORK" update-ref "refs/kit-agent-git-remote/${ref#refs/kit-agent-git/}" "$sha" && git -C "$SB_WORK" update-ref -d "$ref"; done
  [ -z "$(git -C "$SB_WORK" for-each-ref refs/kit-agent-git/)" ] && [ -n "$(git -C "$SB_WORK" for-each-ref refs/kit-agent-git-remote/)" ] || _control_did_not_run "leave only the fetched git records"
}
_mk_claims() {   # <agent of the card's first code commit> <agent of its verdict> — the Claude record's lines, as one session's two calls would leave them
  ( cd "$SB_WORK" && . scripts/lib/agent-record.sh && kit_agent_claim . "$(git rev-parse "feature/$AG_ID-agentcheck~1")" "$1" sess-1 && kit_agent_claim . "$(git rev-parse "$SB_TRUNK")" "$2" sess-1 ) || _control_did_not_run "plant the Claude claims of $AG_ID"
}
_mk_card() {   # <card number> <code pid> <code var> <verdict pid> <verdict var> — the card, its code and its verdict, ready to land; the caller tears it down
  local id="$SB_PREFIX-$1"
  _ag_setup "$id"
  _mk_commit "$2" "$3" seed_branch "$id" agentcheck agentcheck.txt
  _mk_commit "$4" "$5" _ag_qa
  sandbox_hat_declare; printf 'QA %s\n' "$id" > "$SB_WORK/$(_sandbox_hat_file)"   # the landing seat wears QA's hat, so the seat-hat arm has nothing to say
}
case_a_session_variable_set_partway_through_a_card_does_not_make_one_session_two() {
  cf_reset
  local A=9900102 B=9900122 M=9900150 sha
  _ba_setup
  _mk_card 881 "$A" - "$A" -; _mk_land a0 same
  _mk_says a0 "set now, it does not make this session a second one"
  _mk_commit "$A" late _mk_rewalk; _mk_land a same; _mk_says a "does not make them two sessions"
  _mk_commit "$B" - _mk_rewalk; _mk_land a3 lands; teardown
  _mk_card 882 "$A" early "$A" -; _mk_land a2 same; teardown
  _mk_card 883 "$A" - "$B" qa-own; _mk_land b lands; teardown
  _mk_card 884 "$A" dev-own "$B" -; _mk_land b2 lands; teardown
  _mk_card 885 "$M" - "$A" late; _mk_land c cannot; _mk_says c "once it has run ten minutes"; _mk_says c "inside the other's process"
  _mk_land c2 lands --unchecked "the review was a second session's"; teardown
  _mk_card 886 "$A" early "$M" -; _mk_land c3 cannot; teardown
  _mk_card 887 "$A" - nops qa-own; _mk_land d cannot
  _mk_commit "$B" - _mk_rewalk; _mk_land d2 lands; teardown
  _mk_card 889 nops dev-own "$B" -; _mk_land d3 cannot; _mk_says d3 "with a KIT_SESSION_ID of its own"
  _mk_commit "$B" qa-own _mk_rewalk; _mk_land d4 lands; teardown
  _mk_card 892 "$A" - "$A" -; _mk_commit nops dev-own _sm_second; _mk_land i same --unchecked "the second commit"; teardown
  _mk_card 893 "$A" - "$A" qa-own; _mk_land j same; _mk_says j "not one the same editor or server process runs"; _mk_says j "for the cards after this one"
  _mk_commit "$B" qa-own _mk_rewalk; _mk_land j2 lands; teardown
  _mk_card 895 "$A" dev-own "$A" -; _mk_land l same; _mk_says l "with a KIT_SESSION_ID of its own"
  case "$MK_OUT" in *"the same editor or server process"*) cf "(l) the code carries the variable, and the Next still sends the review out of the process" ;; esac
  _mk_commit "$A" qa-own _mk_rewalk; _mk_land l2 lands; teardown
  _mk_card 894 "$A" - "$A" late; _mk_only_fetched; _mk_land k same; teardown
  _mk_card 896 nops - "$B" -; _mk_land m cannot
  case "$MK_OUT" in *"Next: code commit $(git -C "$SB_WORK" rev-parse --short=9 "feature/$AG_ID-agentcheck") has no usable record"*"no new verdict changes that"*"--unchecked"*"Otherwise"*) : ;;
    *) cf "(m) the Next does not name the unreadable code commit, say a new verdict does not change it, and give --unchecked first: $(printf '%s' "$MK_OUT" | grep '^Next' | cut -c1-400)" ;; esac
  _mk_land m2 lands --unchecked "a second session reviewed it"; teardown
  _mk_card 888 "$A" dev-own "$A" qa-own; _mk_land e lands; teardown
  # (g), (h): the harness's record beside git's. The code by agent dev, a second code commit it saw no agent for, the verdict.
  _mk_card 890 "$M" - "$A" qa-own; _mk_commit "$B" - _sm_second; _mk_claims dev qa
  _mk_land g lands; teardown
  _mk_card 891 "$A" - "$A" qa-own; _mk_commit "$M" - _sm_second; _mk_claims dev dev
  _mk_land h same; _mk_says h "Not an agent dispatched from this session"; teardown
  make_sandbox; publish_sandbox
  _ba_hook pre main sess-A tu-mk-a "$A"; _ba_hook pre main sess-B tu-mk-b "$B"
  _mk_commit "$A" sess-A _ar_commit f.txt "[Dev] f"
  _ba_hook post main sess-A tu-mk-a "$A"; _ba_hook post main sess-B tu-mk-b "$B"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  case "$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)" in *"agent=main session=sess-A"*) : ;; *) _control_did_not_run "(f) record a commit by the variable" ;; esac
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;" ] || cf "(f) a commit A made with the variable set, overlapped by B's call, is claimed [$(_ba_claims "$sha")], want A's claim alone"
  teardown
  finish "KIT_SESSION_ID set or dropped between a card's code and its verdict does not make one session two: one nearest process is refused qa-verdict-same-agent, two sessions under one editor land, a chain inside the other or a commit with no key is agent-check-unrunnable with a Next that says how the code was recorded, and another session's overlapping call does not claim the commit"
}

# =============================================================================
# CASE — A COMMIT IS RECORDED BY THE AGENT'S OWN SESSION VARIABLE, WITH NO `ps` AND NOTHING TO CONFIGURE.
# Only KIT_SESSION_ID was read, which no harness sets by itself, so a session was told by its process: in a sandbox that refuses `ps`, or in a session's first ten minutes, a landing was refused
# agent-check-unrunnable, and the refusal's advice (run ten minutes, copy Claude's settings) could not help there. The variables are a table in lib/agent-record.sh (KIT_AGENT_TABLE).
#   (a) one commit under each agent's variables, ps answering nothing: the record is that agent's name and id, `main` or the leg where the agent names its legs, `git` where it does not;
#   (b) one Claude id on code and verdict: refused qa-verdict-same-agent; (b2) two ids: lands; both with no ps;
#   (c) one Antigravity session, code by its sub-agent and verdict by itself: lands; (c2) both by the sub-agent: refused;
#   (d) Claude's and Codex's variables together (Codex started from Claude's shell): both are in the record, in the table's order; (d2) KIT_SESSION_ID is read before any of them;
#   (e) two Claude sessions whose calls overlap, no ps: the commit is claimed by the one that made it; the ids are in the record and in the hooks' messages;
#   (f) code by A's process and verdict by A with Claude's variable (a card in flight when the kit is upgraded): refused; (f2) code with Claude's variable, verdict by A with KIT_SESSION_ID: refused;
#       (f3) the same verdict by B: lands; (f4) as (f2) with no ps: agent-check-unrunnable;
#   (h) Claude in one pane and a person in another, whose nearest process is the server both run in: lands, (h2) either way round; (h3) the process BENEATH Claude's: agent-check-unrunnable;
#   (i) one Claude, a second agent's variable set for the code alone: refused, (i2) or for the verdict alone; (i3) with no ps: agent-check-unrunnable; (i4) Codex started by that Claude, in a process of its own: lands;
#   (k) Claude's code, and the verdict by an older tool Claude started, which has no variable of its own and so carries Claude's: agent-check-unrunnable, waivable, (k2) either way round (k3) with --unchecked it lands; (k4) one process: refused; (k5), (k6) a process recorded for one of the two alone: agent-check-unrunnable;
#   (a-generic) a variable any program may set (AGENT_SESSION_ID) names no session;
#   (g) no variable and no ps: the refusal does not say to wait ten minutes, nor to copy Claude's settings; (g2) ps answers and the session is young: it says ten minutes; (g3) a Claude session: it names the settings.
# =============================================================================
_tv_commit() { local vars="$1"; shift; ( [ -z "$vars" ] || export $vars; _mk_commit "$@" ); }   # <"VAR=value …"> <_mk_commit's arguments…>
_tv_card() {   # <card number> <code's variables> <code pid> <code KIT_SESSION_ID> <verdict's variables> <verdict pid> <verdict KIT_SESSION_ID>
  _ag_setup "$SB_PREFIX-$1"
  _tv_commit "$2" "$3" "$4" seed_branch "$AG_ID" agentcheck agentcheck.txt
  _tv_commit "$5" "$6" "$7" _ag_qa
  sandbox_hat_declare; printf 'QA %s\n' "$AG_ID" > "$SB_WORK/$(_sandbox_hat_file)"
}
_tv_record() {   # <row> <variables> <KIT_SESSION_ID | -> <want> — one commit with no ps, and its whole record
  local got
  _tv_commit "$2" nops "$3" _ar_commit "tv-$1.txt" "[Dev] $1"
  got="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$(git -C "$SB_WORK" rev-parse HEAD)" 2>/dev/null)"
  [ "$got" = "$4" ] || cf "($1) a commit with $2 is recorded [$got], want [$4]"
}
case_a_commit_is_recorded_by_the_agents_own_session_variable_and_two_ways_of_naming_a_session_are_compared() {
  cf_reset
  local A=9900102 B=9900122 M=9900150 S=9900103 sha
  _ba_setup
  make_sandbox; publish_sandbox
  _tv_record a-claude "CLAUDE_CODE_SESSION_ID=c1" - "agent=git session=claude:c1"
  _tv_record a-codex "CODEX_SESSION_ID=x1 CODEX_THREAD_ID=t1" - "agent=codex:t1 session=codex:x1"
  _tv_record a-agy "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g1" - "agent=main session=antigravity:g1"
  _tv_record a-agy-leg "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g2" - "agent=antigravity:g2 session=antigravity:g1"
  _tv_record a-opencode "OPENCODE_SESSION_ID=o1" - "agent=git session=opencode:o1"
  _tv_record a-qwen "QWEN_CODE_SESSION_ID=q1" - "agent=git session=qwen:q1"
  _tv_record a-qwen-leg "QWEN_CODE_SESSION_ID=q1 QWEN_CODE_AGENT_ID=q2" - "agent=qwen:q2 session=qwen:q1"
  _tv_record a-generic "AGENT_SESSION_ID=dev" - "agent=git session=unstable"
  _tv_record d "CODEX_SESSION_ID=x1 CLAUDE_CODE_SESSION_ID=c1" - "agent=git session=claude:c1+codex:x1"
  _tv_record d2 "CLAUDE_CODE_SESSION_ID=c1" kit-1 "agent=main session=kit-1"
  _ba_hook pre main sess-A tu-tv-a nops; _ba_hook pre main sess-B tu-tv-b nops
  _tv_commit "CLAUDE_CODE_SESSION_ID=sess-A" nops - _ar_commit f.txt "[Dev] f"
  _ba_hook post main sess-A tu-tv-a nops; _ba_hook post main sess-B tu-tv-b nops
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;" ] || cf "(e) a commit of Claude session A, overlapped by B's call, is claimed [$(_ba_claims "$sha")], want A's claim alone"
  teardown
  _tv_card 901 "CLAUDE_CODE_SESSION_ID=c1" nops - "CLAUDE_CODE_SESSION_ID=c1" nops -; _mk_land b same; _mk_says b "with KIT_SESSION_ID unset, as it was for that commit"; teardown
  _tv_card 902 "CLAUDE_CODE_SESSION_ID=c1" nops - "CLAUDE_CODE_SESSION_ID=c2" nops -; _mk_land b2 lands; teardown
  _tv_card 903 "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g2" nops - "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g1" nops -; _mk_land c lands; teardown
  _tv_card 904 "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g2" nops - "ANTIGRAVITY_ROOT_CONVERSATION_ID=g1 ANTIGRAVITY_CONVERSATION_ID=g2" nops -; _mk_land c2 same; teardown
  _tv_card 905 "" "$A" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land f same; teardown
  _tv_card 906 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1" "$A" late; _mk_land f2 same; teardown
  _tv_card 907 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c2" "$B" qa-own; _mk_land f3 lands; teardown
  _tv_card 908 "CLAUDE_CODE_SESSION_ID=c1" nops - "CLAUDE_CODE_SESSION_ID=c1" nops late; _mk_land f4 cannot; _mk_says f4 "with KIT_SESSION_ID unset, as it was for that commit"; teardown
  _tv_card 910 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "" "$S" -; _mk_land h lands; teardown
  _tv_card 911 "" "$S" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land h2 lands; teardown
  _tv_card 912 "" "$M" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land h3 cannot; teardown
  _tv_card 913 "CLAUDE_CODE_SESSION_ID=c1 OPENCODE_SESSION_ID=o1" "$A" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land i same; _mk_says i "a variable set for one of the two"; teardown
  _tv_card 914 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1 OPENCODE_SESSION_ID=o1" "$A" -; _mk_land i2 same; teardown
  _tv_card 915 "CLAUDE_CODE_SESSION_ID=c1 OPENCODE_SESSION_ID=o1" nops - "CLAUDE_CODE_SESSION_ID=c1" nops -; _mk_land i3 cannot; teardown
  _tv_card 916 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1 CODEX_SESSION_ID=x1 CODEX_THREAD_ID=t1" "$M" -; _mk_land i4 lands; teardown
  _tv_card 917 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1" "$M" -; _mk_land k cannot; _mk_says k "one was made inside the other's process"; _mk_land k3 lands --unchecked "a tool with no variable reviewed it"; teardown
  _tv_card 918 "CLAUDE_CODE_SESSION_ID=c1" "$M" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land k2 cannot; teardown
  _tv_card 919 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land k4 same; teardown
  _tv_card 920 "CLAUDE_CODE_SESSION_ID=c1" "$A" - "CLAUDE_CODE_SESSION_ID=c1" nops -; _mk_land k5 cannot; _mk_says k5 "whose session id code commit"; teardown
  _tv_card 921 "CLAUDE_CODE_SESSION_ID=c1" nops - "CLAUDE_CODE_SESSION_ID=c1" "$A" -; _mk_land k6 cannot; teardown
  _tv_card 909 "" nops - "" nops -; _mk_land g cannot; _mk_says g "KIT_SESSION_ID"
  case "$MK_OUT" in *"ten minutes"*|*agent-setup.sh*) cf "(g) with no ps and no Claude session the Next advises ten minutes or Claude's settings: $(printf '%s' "$MK_OUT" | grep '^Next' | cut -c1-300)" ;; esac
  KIT_AGENT_PS="$BA_DIR/baps/ps" BA_TABLE="$BA_DIR/batable" BA_ROOT="$A" _mk_land g2 cannot; _mk_says g2 "ten minutes"
  CLAUDE_CODE_SESSION_ID=c9 _mk_land g3 cannot; _mk_says g3 "agent-setup.sh claude"; teardown
  finish "a commit is recorded by the agent's own session variable, with its leg where the agent names one and every agent's where several are set, KIT_SESSION_ID first; one id on code and verdict is refused and two land with no ps; an overlapping session does not claim it; a session named two ways is compared by process; and the refusal's Next offers only what can help there"
}

# =============================================================================
# CASE — A CODE COMMIT TWO LEGS CLAIMED IS READ AS ITS SET OF CLAIMANTS, NEVER THROUGH THE GIT RECORD.
# Two legs of one session whose Bash calls ran while a commit was made both claim it. The check sent such a commit to the git record, which cannot tell one session's legs apart, so a third leg's verdict was
# refused qa-verdict-same-agent, which --unchecked does not waive. The commit's author is one of its claimants, so it is compared as the set: a verdict by anyone outside it lands, one inside it is refused.
#   (i) code claimed by dev-1 and dev-2, verdict by qa-1: lands, no same-agent refusal (refused "as git recorded it" before);
#   (ii) the same, verdict by dev-2: refused qa-verdict-same-agent, naming the commit's claimants;
#   (iv) two such commits on the branch, verdict by dev-2: refused naming both, so a re-walk is not refused again on the older one;
#   (iii) the Claude hooks wired, code and verdict with only a git record, one session behind both: the git record's refusal says the hooks are wired and names the commits with no Claude
#         record, never "wire the Claude hooks" (case_the_landing_compares_within_one_record_namespace_and_a_git_records_next_names_a_route_it_can_take holds the unwired Next).
# =============================================================================
_cl_two_legs() {   # <id> — two legs' calls of sess-1 running at once around one commit on the branch: both claim it
  local hook="$SB_WORK/scripts/hooks/agent-record.sh" a
  for a in dev-1:tu-c1 dev-2:tu-c2; do printf '{"session_id":"sess-1","tool_use_id":"%s","agent_id":"%s","cwd":"%s","tool_name":"Bash"}' "${a#*:}" "${a%%:*}" "$SB_WORK" | "$hook" pre; done
  ( cd "$SB_WORK" && seed_branch "$1" agentcheck agentcheck.txt ) >/dev/null 2>&1
  for a in dev-1:tu-c1 dev-2:tu-c2; do printf '{"session_id":"sess-1","tool_use_id":"%s","agent_id":"%s","cwd":"%s","tool_name":"Bash"}' "${a#*:}" "${a%%:*}" "$SB_WORK" | "$hook" post; done
}
_cl_two_legs_again() {   # <id> — the same, around a second commit on the branch _cl_two_legs made
  local hook="$SB_WORK/scripts/hooks/agent-record.sh" a
  for a in dev-1:tu-c3 dev-2:tu-c4; do printf '{"session_id":"sess-1","tool_use_id":"%s","agent_id":"%s","cwd":"%s","tool_name":"Bash"}' "${a#*:}" "${a%%:*}" "$SB_WORK" | "$hook" pre; done
  ( cd "$SB_WORK" && git checkout -q "feature/$1-agentcheck" && printf 'a second change\n' > agentcheck2.txt && git add agentcheck2.txt \
      && sbcommit -m "[Dev] $1: a second change" --quiet && git push -q origin "feature/$1-agentcheck" && git checkout -q "$SB_TRUNK" ) >/dev/null 2>&1
  for a in dev-1:tu-c3 dev-2:tu-c4; do printf '{"session_id":"sess-1","tool_use_id":"%s","agent_id":"%s","cwd":"%s","tool_name":"Bash"}' "${a#*:}" "${a%%:*}" "$SB_WORK" | "$hook" post; done
}
_cl_wire() {   # a settings file that wires the harness hook, kept out of the tree the landing judges
  mkdir -p "$SB_WORK/.claude"; printf '%s\n' '.claude/settings.json' >> "$SB_WORK/.git/info/exclude"
  printf '%s\n' '{"hooks":{"PostToolUse":[{"hooks":[{"type":"command","command":"scripts/hooks/agent-record.sh post"}]}]}}' > "$SB_WORK/.claude/settings.json"
}
case_a_code_commit_two_legs_claimed_is_read_as_its_set_of_claimants() {
  cf_reset
  local id code
  id="$SB_PREFIX-1821"
  _ag_setup "$id"; _cl_two_legs "$id"
  code="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  [ "$(_ar_agents "$code")" = "dev-1 dev-2" ] || _control_did_not_run "have two legs' overlapping calls both claim the code commit (got '$(_ar_agents "$code")')"
  _ar_call qa-1@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(i) code claimed by dev-1 and dev-2, verdict by qa-1: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"same agent"*|*"one of the identities"*) cf "(i) a verdict by a leg outside the commit's claimants was refused as the same agent" ;; esac
  teardown
  id="$SB_PREFIX-1822"
  _ag_setup "$id"; _cl_two_legs "$id"
  code="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  _ar_call dev-2@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(ii) code claimed by dev-1 and dev-2, verdict by dev-2: finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"one of the identities that claimed code commit ${code:0:9}"*"agent=dev-1 session=sess-1;agent=dev-2 session=sess-1"*) : ;;
    *) cf "(ii) the refusal does not name the commit and its claimants: $(printf '%s' "$AG_OUT" | grep -F 'Error:' | head -1 | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"as git recorded it"*) cf "(ii) the claimant set was read through the git record" ;; esac
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(ii) the card left dev_complete/ on a refused landing"
  case "$AG_OUT" in *"code commits on the branch in all"*) cf "(ii) one claimed commit is reported as several" ;; esac
  teardown
  id="$SB_PREFIX-1824"
  local older newer
  _ag_setup "$id"; _cl_two_legs "$id"
  older="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  _cl_two_legs_again "$id"
  newer="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  [ "$newer" != "$older" ] && [ "$(_ar_agents "$newer")" = "dev-1 dev-2" ] \
    || _control_did_not_run "make a second code commit both legs claim (got '$(_ar_agents "$newer")' on ${newer:0:9})"
  _ar_call dev-2@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(iv) two claimed commits, verdict by dev-2: finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"claimed code commit ${newer:0:9}"*"2 code commits on the branch in all: ${newer:0:9}, ${older:0:9}"*) : ;;
    *) cf "(iv) the refusal does not name both claimed commits: $(printf '%s' "$AG_OUT" | grep -F -v 'NOTHING' | head -4 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$AG_OUT" in *"Next:"*"${newer:0:9}, ${older:0:9} were made"*) : ;;
    *) cf "(iv) the Next does not ask for an agent that ran during neither commit: $(printf '%s' "$AG_OUT" | grep -F 'Next:' | head -1 | cut -c1-300)" ;; esac
  teardown
  id="$SB_PREFIX-1823"
  _ag_setup "$id"
  _gr_commit sess-s seed_branch "$id" agentcheck agentcheck.txt
  code="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  _gr_commit sess-s _ag_qa
  _cl_wire
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(iii) one session behind a code commit and a verdict with git records alone: finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"Claude hooks are wired here"*"carry no Claude record: "*"${code:0:9}"*) : ;;
    *) cf "(iii) a wired project's git-record Next does not say so and name the code commit with no Claude record: $(printf '%s' "$AG_OUT" | grep -F 'Next:' | head -1 | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"Next:"*"a session started outside the project's folder or before the hooks were wired"*"Start the fresh session in the project's folder"*) : ;; *) cf "(iii) the Next does not name a session started in another folder, nor say where to start the fresh one" ;; esac
  case "$AG_OUT" in *"agent-setup.sh"*) cf "(iii) a wired project is told to wire the Claude hooks" ;; esac
  teardown
  finish "a code commit two legs of one session claimed is compared as its set of claimants: a third leg's verdict lands, a claimant's is refused naming the claimants and every commit it claimed, and a wired project's git-record refusal names the commit with no Claude record instead of telling it to wire the hooks"
}

# =============================================================================
# CASE — THE CLAUDE RECORD DECIDES WHERE IT CAN, AND A GIT MATCH REFUSES ONLY WHERE NO LEG IS IN PLAY.
# One code commit with no Claude record sent the whole check to the git record, and a Claude match already found on another commit went with it: a self-reviewed card landed,
# or was UNRUNNABLE, which --unchecked waives; and two legs of one session, Dev and QA, were refused as one agent over that commit, which --unchecked does not waive.
#   (a) code c1 and the verdict by dev-1, c2 with a git record only, three git sessions: refused qa-verdict-same-agent, naming the agent (landed before), and its Next offers an agent dispatched from the verdict's own session; (a1) its verdict lands;
#   (a2) the same, c2 in the verdict's git session: the Next names c2 and a fresh session or a terminal only, since an agent dispatched from this session would be refused again; (a3) its verdict lands;
#   (b) (a) with no record at all on c2, landed with --unchecked: still refused qa-verdict-same-agent (UNCHECKED before), and the Next says the re-run will need --unchecked;
#   (c) CONTROL: (a) with the verdict by qa-1: lands through the git record, as it did;
#   (d) CONTROL: a verdict and c1 of one git session with no Claude record, c2 with no record: UNRUNNABLE, not a refusal --unchecked cannot waive;
#   (e) c1 claimed by dev-1 and dev-2, c2 with no record, the verdict by dev-2: refused naming c1's claimants, the Next as in (b);
#   (f) c1 by dev-1, c2 with a git record only, the verdict by qa-1, ONE git session behind all three: UNRUNNABLE, its Next names a separate session and --unchecked (refused as the same agent before);
#   (g) the same landed with --unchecked: lands;
#   (h) CONTROL: every code commit by dev-1, the verdict by qa-1, one git session: lands on the Claude record, the git record not read;
#   (i) c1 by dev-1, the verdict with a git record only, one git session: UNRUNNABLE;
#   (j) c1 by dev-1 and the verdict by qa-1 in one git session, c2 with a git record only from another (the owner's terminal): lands, c1 being told apart by its Claude record (UNRUNNABLE before);
#   (k) (j) with the git sessions of c1 and c2 swapped: UNRUNNABLE, c2 being told apart by neither record.
# A git match with no Claude record anywhere is refused: row (a) of the case above on one record namespace.
# =============================================================================
_sm_second() {   # a second code commit on the card's branch, pushed, then back to the trunk
  git checkout -q "feature/$AG_ID-agentcheck" && printf 'a second change\n' > agentcheck2.txt && git add agentcheck2.txt \
    && MSG_OK=1 git commit -q -m "[Dev] $AG_ID: a second change" && git push -q origin "feature/$AG_ID-agentcheck" && git checkout -q "$SB_TRUNK"
}
_sm_bare() { ( export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null; cd "$SB_WORK" && "$@" ) >/dev/null 2>&1; }   # with no hook, so no record
_sm_recs() {   # <want> — the control that a row planted what it says: per branch commit, newest first, `<claude>/<git>` as 1 (a record) or 0
  local c g sha out=""
  for sha in $(git -C "$SB_WORK" rev-list "$SB_TRUNK..feature/$AG_ID-agentcheck"); do
    c=0; g=0
    git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent/$sha" >/dev/null 2>&1 && c=1
    git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent-git/$sha" >/dev/null 2>&1 && g=1
    out="$out$c/$g "
  done
  [ "$out" = "$1" ] || _control_did_not_run "plant the branch's records [$1], newest first, Claude/git (got [$out])"
}
_sm_refused() {   # <row> <text the refusal must hold>
  [ "$AG_RC" -eq 1 ] || cf "($1) finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"same agent, in the same session"*|*"one of the identities"*) : ;; *) cf "($1) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AG_OUT" | grep -F 'Error:' | head -1 | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"$2"*) : ;; *) cf "($1) the refusal does not hold '$2': $(printf '%s' "$AG_OUT" | grep -F 'Error:' | head -1 | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"as git recorded it"*) cf "($1) the match was read through the git record" ;; esac
  origin_has_path "progress/dev_complete/$AG_ID-agentcheck.md" || cf "($1) the card left dev_complete/ on a refused landing"
}
_sm_unrunnable() {   # <row>
  [ "$AG_RC" -eq 1 ] || cf "($1) finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"(agent-check-unrunnable)"*) : ;; *) cf "($1) the refusal is not agent-check-unrunnable: $(printf '%s' "$AG_OUT" | grep -F 'Error:' | head -1 | cut -c1-300)" ;; esac
  case "$AG_OUT" in *"Next:"*"a fresh session"*"--unchecked"*) : ;; *) cf "($1) the Next does not name a fresh session and --unchecked: $(printf '%s' "$AG_OUT" | grep -F 'Next:' | head -1 | cut -c1-300)" ;; esac
}
_sm_route() {   # <row> <the code commit with no Claude record> [unc] — the refusal's Next offers no dispatched agent, names the commit, and with `unc` says the re-run needs --unchecked
  local next; next="$(printf '%s' "$AG_OUT" | grep -F 'Next:' | head -1)"
  case "$next" in *"dispatched QA agent"*) cf "($1) the Next offers a dispatched QA agent, which is refused again" ;; esac
  case "$next" in *"have a fresh session, or a terminal"*"Not an agent dispatched from this session"*"${2:0:9}"*) : ;; *) cf "($1) the Next does not name a fresh session and ${2:0:9}: $(printf '%s' "$next" | cut -c1-400)" ;; esac
  case "${3:-}:$next" in unc:*"will then need --unchecked"*"${2:0:9}"*|:*) : ;; *) cf "($1) the Next does not say the re-run will need --unchecked: $(printf '%s' "$next" | cut -c1-500)" ;; esac
  [ -n "${3:-}" ] || case "$next" in *"will then need"*) cf "($1) the Next says the re-run will need --unchecked, and it will not" ;; esac
}
_sm_tip() { git -C "$SB_WORK" rev-parse "feature/$AG_ID-agentcheck"; }
case_a_same_agent_match_on_one_code_commit_is_final_whatever_another_commit_lacks() {
  cf_reset
  local hat
  _sm_rewalk() { git pull -q --ff-only origin "$SB_TRUNK"; awk '/^## QA Verdict/ { print; print ""; print "Re-walked."; next } { print }' "$AG_CARD" > "$SB_TMP/re.md" && cp "$SB_TMP/re.md" "$AG_CARD" && git add "$AG_CARD" && MSG_OK=1 git commit -q -m "[QA] ${AG_ID}: re-walk" && git push -q origin "$SB_TRUNK"; }
  _ag_setup "$SB_PREFIX-1831"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-2 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call dev-1@sess-1 tu-q _ag_with_session git-3 _ag_qa
  _ag_land
  _sm_refused a "agent=dev-1 session=sess-1"
  case "$AG_OUT" in *"Next:"*"a dispatched QA agent, from the session that committed this verdict,"*) : ;; *) cf "(a) the Next does not offer an agent dispatched from the verdict's session, the one whose verdict lands: $(printf '%s' "$AG_OUT" | grep -F 'Next:' | head -1 | cut -c1-300)" ;; esac
  _ar_call qa-1@sess-1 tu-r _ag_with_session git-3 _sm_rewalk
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(a1) the Next's route, an agent dispatched from the verdict's session: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | grep -F 'Error' | head -1 | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1839"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-3 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call dev-1@sess-1 tu-q _ag_with_session git-3 _ag_qa
  _ag_land
  _sm_refused a2 "agent=dev-1 session=sess-1"
  _sm_route a2 "$(_sm_tip)"
  # Followed as a fresh session reads it: its own thread commits, and it lands under the hat the text gives, wherever the seat's stood.
  _ar_call main@sess-9 tu-r _ag_with_session git-9 _sm_rewalk
  hat="$(printf '%s' "$AG_OUT" | sed -n 's/.*hat declared ("\([^"]*\)" in \([^)]*\)).*/\1|\2/p' | head -1)"
  [ "$hat" = "QA $AG_ID|$(_sandbox_hat_file)" ] || cf "(a3) the Next does not give the hat the fresh session lands under, and its file: [$hat]"
  sandbox_hat_declare; printf '%s\n' "${hat%%|*}" > "$SB_WORK/$(_sandbox_hat_file)"; [ -n "$hat" ] || printf 'Orchestrator\n' > "$SB_WORK/$(_sandbox_hat_file)"
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(a3) the Next's route, a re-walk from a fresh session: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | grep -F 'Error' | head -1 | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1832"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _sm_bare _sm_second
  _sm_recs "0/0 1/1 "
  _ar_call dev-1@sess-1 tu-q _ag_with_session git-3 _ag_qa
  AG_OUT="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$AG_ID" --unchecked "a terminal commit" 2>&1 )"; AG_RC=$?
  _sm_refused b "agent=dev-1 session=sess-1"
  _sm_route b "$(_sm_tip)" unc
  teardown
  _ag_setup "$SB_PREFIX-1833"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-2 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call qa-1@sess-1 tu-q _ag_with_session git-3 _ag_qa
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(c) a verdict by another agent, one code commit with a git record only: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1834"
  _gr_commit git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _sm_bare _sm_second
  _sm_recs "0/0 0/1 "
  _gr_commit git-1 _ag_qa
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(d) a git-only match beside a commit with no record: finish-pr exited $AG_RC, want 1"
  case "$AG_OUT" in *"(agent-check-unrunnable)"*) : ;; *) cf "(d) a partial match in the git record is not UNRUNNABLE: $(printf '%s' "$AG_OUT" | grep -F 'Error:' | head -1 | cut -c1-300)" ;; esac
  teardown
  _ag_setup "$SB_PREFIX-1835"; _cl_two_legs "$AG_ID"
  _sm_bare _sm_second
  _ar_call dev-2@sess-1 tu-q _ag_qa
  _ag_land
  _sm_refused e "agent=dev-1 session=sess-1;agent=dev-2 session=sess-1"
  _sm_route e "$(_sm_tip)" unc
  teardown
  _ag_setup "$SB_PREFIX-1836"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-1 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call qa-1@sess-1 tu-q _ag_with_session git-1 _ag_qa
  _ag_land
  _sm_unrunnable f
  AG_OUT="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$AG_ID" --unchecked "qa-1 is a leg of its own" 2>&1 )"; AG_RC=$?
  [ "$AG_RC" -eq 0 ] || cf "(g) two legs of one session, landed with --unchecked: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1837"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _ar_call dev-1@sess-1 tu-d _ag_with_session git-1 _sm_second
  _sm_recs "1/1 1/1 "
  _ar_call qa-1@sess-1 tu-q _ag_with_session git-1 _ag_qa
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(h) two legs of one session, every commit with a Claude record: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1838"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _sm_recs "1/1 "
  _gr_commit git-1 _ag_qa
  _ag_land
  _sm_unrunnable i
  teardown
  _ag_setup "$SB_PREFIX-1840"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-1 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-2 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call qa-1@sess-1 tu-q _ag_with_session git-1 _ag_qa
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(j) two legs of one session and a commit from another session's terminal: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | grep -F 'Error' | head -1 | cut -c1-300)"
  teardown
  _ag_setup "$SB_PREFIX-1841"
  _ar_call dev-1@sess-1 tu-c _ag_with_session git-2 seed_branch "$AG_ID" agentcheck agentcheck.txt
  _gr_commit git-1 _sm_second
  _sm_recs "0/1 1/1 "
  _ar_call qa-1@sess-1 tu-q _ag_with_session git-1 _ag_qa
  _ag_land
  _sm_unrunnable k
  teardown
  finish "a verdict by an agent the Claude record names on one code commit is refused qa-verdict-same-agent, --unchecked included, whatever record another commit lacks; two legs of one session land where the Claude record covers every commit, and are UNRUNNABLE, never refused as one agent, where only git recorded one of them and names their session; the refusal's Next offers a dispatched agent only where its verdict would land; another session's verdict lands through the git record"
}

# =============================================================================
# CASE — A MERGE COMMIT IS RECORDED IN BOTH NAMESPACES, AND COMPARED.
# Git runs no post-commit for a merge commit `git merge` or `git pull` makes, and the Claude hook took only commit, cherry-pick, revert, am and a rebase's pick from the reflog, so a trunk merged into
# the branch left a commit with no record and every landing of that branch was UNRUNNABLE. Both hooks record it now: the Claude hook the merge commit only (never what a pull fetched), and the
# post-merge githook hands it to post-commit, except after a fast-forward. Recording it only in the git namespace would send the check to the git record, which reads one session's legs as one.
#   (i) dev-1 merges the trunk into its branch, qa-1 commits the verdict: the merge carries dev-1's Claude record and a git record, and the landing passes the check (UNRUNNABLE before);
#   (ii) the merge made by qa-1's call: refused qa-verdict-same-agent (the merge is compared);
#   (iii) a fast-forward merge: no record for the trunk's commit in either namespace;
#   (iv) a pull that fetches a commit and merges: the merge commit is claimed, the fetched commit is not;
#   (iv-b) the same pull from a URL with a colon (`file://…`, as an scp or https remote, or a src:dst refspec, has one): still claimed and recorded, since the hooks read git's fixed suffix;
#   (v) post-merge with the library gone: the merge succeeds and nothing is recorded;
#   (v-b) `merge --squash` (post-merge gets 1, HEAD unmoved, its newest reflog entry still a `Merge made by`): the squashing session is not added to HEAD's git record;
#   (vi) a merge made outside a recorded call with post-merge off: UNRUNNABLE, and the reason names the merge commit.
# =============================================================================
_mg_trunk_change() {   # a trunk commit no hook records, pushed: the change the branch then merges
  ( cd "$SB_WORK" && export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null \
      && echo t > trunk-change.txt && git add trunk-change.txt && MSG_OK=1 git commit -q -m "[PM] a trunk change" && git push -q origin "$SB_TRUNK" ) >/dev/null 2>&1
}
_mg_merge() { git checkout -q "feature/$AG_ID-agentcheck" && git merge -q --no-edit "$SB_TRUNK" && git push -q origin "feature/$AG_ID-agentcheck" && git checkout -q "$SB_TRUNK"; }
_mg_merge_unhooked() { ( export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null; cd "$SB_WORK" && _mg_merge ) >/dev/null 2>&1; }
_mg_git_record() { git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent-git/$1" >/dev/null 2>&1; }
case_a_merge_commit_is_recorded_in_both_namespaces_and_compared() {
  cf_reset
  local id m t c other
  [ -x "$REAL_SCRIPTS/githooks/post-merge" ] || cf "scripts/githooks/post-merge is absent or not executable, so git records no merge commit"
  id="$SB_PREFIX-1824"
  _ag_setup "$id"
  _ar_call dev-1@sess-1 tu-d seed_branch "$id" agentcheck agentcheck.txt
  _mg_trunk_change
  _ar_call dev-1@sess-1 tu-m _mg_merge
  m="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 || _control_did_not_run "make a merge commit on the branch"
  [ "$(_ar_agents "$m")" = dev-1 ] || cf "(i) the merge commit's Claude record is '$(_ar_agents "$m")', want dev-1"
  _mg_git_record "$m" || cf "(i) the merge commit has no git record (post-merge wrote none)"
  _ar_call qa-1@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 0 ] || cf "(i) a merge by dev-1, verdict by qa-1: finish-pr exited $AG_RC, want 0: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(i) a branch whose merge commit is recorded still printed UNRUNNABLE" ;; esac
  teardown
  id="$SB_PREFIX-1825"
  _ag_setup "$id"
  _ar_call dev-1@sess-1 tu-d seed_branch "$id" agentcheck agentcheck.txt
  _mg_trunk_change
  _ar_call qa-1@sess-1 tu-m _mg_merge
  _ar_call qa-1@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(ii) a merge by qa-1, verdict by qa-1: finish-pr exited $AG_RC, want 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"same agent, in the same session"*) : ;; *) cf "(ii) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  # (iii) a fast-forward: post-merge runs with HEAD on the trunk's commit, and records nothing
  make_sandbox; publish_sandbox
  _mg_trunk_change
  t="$(git -C "$SB_WORK" rev-parse "$SB_TRUNK")"
  git -C "$SB_WORK" checkout -q -b ff-branch "$t~1" >/dev/null 2>&1
  _ar_call dev-1@sess-1 tu-f git merge -q "$SB_TRUNK"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$t" ] || _control_did_not_run "fast-forward ff-branch to the trunk's commit"
  [ -z "$(_ar_agents "$t")" ] || cf "(iii) a fast-forward claimed the trunk's commit for '$(_ar_agents "$t")'"
  _mg_git_record "$t" && cf "(iii) post-merge wrote a git record for the commit a fast-forward moved to"
  # (iv) a pull that fetches a commit and merges: only the merge is the caller's
  git -C "$SB_WORK" checkout -q -b pull-branch >/dev/null 2>&1
  ( cd "$SB_WORK" && echo p > p.txt && git add p.txt && MSG_OK=1 git commit -q -m "[Dev] pull-branch" ) >/dev/null 2>&1
  other="$SB_TMP/other"
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
  ( cd "$other" && git config user.email o@sandbox.invalid && git config user.name O && git config core.hooksPath /dev/null \
      && echo o > o.txt && git add o.txt && git commit -q -m "[Dev] someone else's commit" && git push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1
  c="$(git -C "$other" rev-parse HEAD)"
  _ar_call dev-1@sess-1 tu-p git pull -q --no-rebase --no-edit origin "$SB_TRUNK"
  m="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 && [ "$(git -C "$SB_WORK" rev-parse "$m^2")" = "$c" ] || _control_did_not_run "pull the other clone's commit and merge it"
  [ "$(_ar_agents "$m")" = dev-1 ] || cf "(iv) the pull's merge commit's Claude record is '$(_ar_agents "$m")', want dev-1"
  [ -z "$(_ar_agents "$c")" ] || cf "(iv) the fetched commit was claimed by '$(_ar_agents "$c")'; a pull is not authorship"
  _mg_git_record "$m" || cf "(iv) the pull's merge commit has no git record"
  _mg_git_record "$c" && cf "(iv) the fetched commit was given a git record"
  # (iv-b) a colon in the pull's arguments: the reflog subject holds the URL as typed
  ( cd "$other" && echo o2 > o2.txt && git add o2.txt && git commit -q -m "[Dev] someone else's second commit" && git push -q origin "HEAD:$SB_TRUNK" ) >/dev/null 2>&1
  c="$(git -C "$other" rev-parse HEAD)"
  ( cd "$SB_WORK" && echo p2 > p2.txt && git add p2.txt && MSG_OK=1 git commit -q -m "[Dev] pull-branch 2" ) >/dev/null 2>&1
  _ar_call dev-1@sess-1 tu-p2 git pull -q --no-rebase --no-edit "file://$SB_ORIGIN" "$SB_TRUNK"
  m="$(git -C "$SB_WORK" rev-parse HEAD)"
  case "$(git -C "$SB_WORK" reflog show -n 1 --format=%gs HEAD 2>/dev/null)" in "pull "*"file://"*": Merge made by"*) : ;; *) _control_did_not_run "pull from a file:// URL and merge (reflog: $(git -C "$SB_WORK" reflog show -n 1 --format=%gs HEAD 2>/dev/null))" ;; esac
  [ "$(git -C "$SB_WORK" rev-parse -q --verify "$m^2" 2>/dev/null)" = "$c" ] || _control_did_not_run "merge the second fetched commit"
  [ "$(_ar_agents "$m")" = dev-1 ] || cf "(iv-b) a pull merge whose arguments hold a colon has the Claude record '$(_ar_agents "$m")', want dev-1"
  _mg_git_record "$m" || cf "(iv-b) a pull merge whose arguments hold a colon has no git record"
  # (v) the library gone: the merge still succeeds, and post-merge records nothing
  git -C "$SB_WORK" checkout -q -b lib-branch HEAD~1 >/dev/null 2>&1
  ( cd "$SB_WORK" && echo l > l.txt && git add l.txt && MSG_OK=1 git commit -q -m "[Dev] lib-branch" ) >/dev/null 2>&1
  mv "$SB_WORK/scripts/lib/agent-record.sh" "$SB_TMP/agent-record.sh.away"
  ( cd "$SB_WORK" && git merge -q --no-edit pull-branch ) >/dev/null 2>&1 || cf "(v) a merge failed because post-merge could not load the library"
  m="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 || cf "(v) no merge commit was made"
  _mg_git_record "$m" && cf "(v) a git record was written with no library"
  mv "$SB_TMP/agent-record.sh.away" "$SB_WORK/scripts/lib/agent-record.sh"
  # (v-b) a squash merge on top of a recorded merge commit: HEAD does not move, and its git record gains nobody. sq-src is made with plumbing, which writes nothing to HEAD's reflog, so HEAD's
  #       newest entry is still the merge's `Merge made by` when the squash runs.
  ( cd "$SB_WORK" && export GIT_INDEX_FILE="$SB_TMP/sq-index" && git read-tree "$SB_TRUNK" \
      && git update-index --add --cacheinfo "100644,$(echo s | git hash-object -w --stdin),s.txt" \
      && git branch -q sq-src "$(git commit-tree "$(git write-tree)" -p "$SB_TRUNK" -m "[Dev] sq-src")" ) >/dev/null 2>&1
  git -C "$SB_WORK" rev-parse -q --verify sq-src >/dev/null 2>&1 || _control_did_not_run "make the branch to squash"
  git -C "$SB_WORK" checkout -q -b sq-base HEAD~1 >/dev/null 2>&1
  ( cd "$SB_WORK" && KIT_SESSION_ID=sess-m git merge -q --no-edit pull-branch ) >/dev/null 2>&1
  m="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$m" 2>/dev/null | grep -x 'agent=main session=sess-m' >/dev/null || _control_did_not_run "record a merge commit as session sess-m"
  ( cd "$SB_WORK" && KIT_SESSION_ID=sess-sq git merge -q --squash sq-src ) >/dev/null 2>&1
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$m" ] || _control_did_not_run "squash-merge without moving HEAD"
  git -C "$SB_WORK" diff --cached --quiet && _control_did_not_run "stage the squash"
  git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$m" 2>/dev/null | grep -F 'session=sess-sq' >/dev/null && cf "(v-b) a squash merge added the squashing session to the unmoved HEAD's git record: $(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$m" | tr '\n' ';')"
  git -C "$SB_WORK" reset -q --hard >/dev/null 2>&1
  teardown
  # (vi) a merge no hook saw: UNRUNNABLE names it
  id="$SB_PREFIX-1826"
  _ag_setup "$id"
  _ar_call dev-1@sess-1 tu-d seed_branch "$id" agentcheck agentcheck.txt
  _mg_trunk_change
  _mg_merge_unhooked
  m="$(git -C "$SB_WORK" rev-parse "feature/$id-agentcheck")"
  git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 || _control_did_not_run "make an unrecorded merge commit on the branch"
  _ar_call qa-1@sess-1 tu-q _ag_qa
  _ag_land
  [ "$AG_RC" -eq 1 ] || cf "(vi) an unrecorded merge: finish-pr exited $AG_RC, want the refusal's 1: $(printf '%s' "$AG_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AG_OUT" in *"AGENT_CHECK: UNRUNNABLE"*"code commit ${m:0:9} has no record at all"*) : ;;
    *) cf "(vi) the UNRUNNABLE reason does not name the unrecorded merge ${m:0:9}: $(printf '%s' "$AG_OUT" | grep -F 'AGENT_CHECK: UNRUNNABLE' | head -1 | cut -c1-300)" ;; esac
  teardown
  finish "a merge commit is recorded by the Claude hook (the merge only, never what a pull fetched) and by the post-merge githook (never after a fast-forward), so a merge by the code's leg lands under another leg's verdict and one by the verdict's leg is refused; a pull whose arguments hold a colon is recorded the same; post-merge never fails a merge and records nothing for a squash; and a merge no hook saw is named in the UNRUNNABLE reason"
}

# =============================================================================
# CASE — A MERGE MADE HERE IS READ BY THE SUFFIX OF GIT'S OWN SUBJECT, AND A RESET OR FAST-FORWARD ONTO ONE IS NOT.
#   Both merge hooks read lib/agent-record.sh's kit_agent_merges_made_here: two parents, and a subject ending
#   `: Merge made by the '<strategy>' strategy.` or `: In-index merge`, whatever the action before the colon.
#   (a) `git merge -s resolve` writes `In-index merge`: the merge has a Claude record and a git record.
#   (b) a merge whose action prefix GIT_REFLOG_ACTION sets to a word of its own: both records.
#   (c) a reset --hard onto a merge another identity made in another clone, fetched in the same call: neither the merge
#       nor the commit it merged is claimed.
#   (d) a fast-forward onto a merge made in another clone: neither record's (post-merge runs on it).
# =============================================================================
_mh_other() {   # <dir> <name> <email> <side file> — in a clone of origin: a side commit, merged --no-ff into the trunk and pushed
  ( cd "$1" && git config user.name "$2" && git config user.email "$3" && git config core.hooksPath /dev/null \
      && git checkout -q "$SB_TRUNK" && git pull -q --ff-only \
      && git checkout -q -b "side-$4" && echo "$4" > "$4" && git add "$4" && git commit -q -m "[Dev] $4" \
      && git checkout -q "$SB_TRUNK" && git merge -q --no-ff --no-edit "side-$4" \
      && git push -q origin "$SB_TRUNK" ) >/dev/null 2>&1
}
case_a_merge_made_here_is_read_by_the_suffix_of_gits_own_subject_and_a_reset_or_fast_forward_onto_one_is_not() {
  cf_reset
  local m s other subj
  make_sandbox; publish_sandbox
  git -C "$SB_WORK" config core.hooksPath scripts/githooks
  # (a) -s resolve
  git -C "$SB_WORK" checkout -q -b side-a "$SB_TRUNK" >/dev/null 2>&1
  ( cd "$SB_WORK" && _ar_commit side-a.txt "[Dev] side a" ) >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q -b mh-a "$SB_TRUNK" >/dev/null 2>&1
  ( cd "$SB_WORK" && _ar_commit mh-a.txt "[Dev] mh a" ) >/dev/null 2>&1
  _ar_call dev-1@sess-1 tu-a git merge -q --no-edit -s resolve side-a
  m="$(git -C "$SB_WORK" rev-parse HEAD)"; subj="$(git -C "$SB_WORK" reflog show -n 1 --format=%gs HEAD 2>/dev/null)"
  { git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 && [ "$subj" = "merge side-a: In-index merge" ]; } \
    || _control_did_not_run "merge with -s resolve and write In-index merge (reflog: $subj)"
  [ "$(_ar_agents "$m")" = dev-1 ] || cf "(a) an In-index merge's Claude record is '$(_ar_agents "$m")', want dev-1"
  _mg_git_record "$m" || cf "(a) an In-index merge has no git record (post-merge wrote none)"
  # (b) an action prefix of GIT_REFLOG_ACTION's own
  git -C "$SB_WORK" checkout -q -b side-b "$SB_TRUNK" >/dev/null 2>&1
  ( cd "$SB_WORK" && _ar_commit side-b.txt "[Dev] side b" ) >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q -b mh-b "$SB_TRUNK" >/dev/null 2>&1
  ( cd "$SB_WORK" && _ar_commit mh-b.txt "[Dev] mh b" ) >/dev/null 2>&1
  _ar_call dev-1@sess-1 tu-b env GIT_REFLOG_ACTION="sync side-b" git merge -q --no-edit side-b
  m="$(git -C "$SB_WORK" rev-parse HEAD)"; subj="$(git -C "$SB_WORK" reflog show -n 1 --format=%gs HEAD 2>/dev/null)"
  { git -C "$SB_WORK" rev-parse -q --verify "$m^2" >/dev/null 2>&1 && case "$subj" in "sync side-b: Merge made by the '"*"' strategy.") true ;; *) false ;; esac; } \
    || _control_did_not_run "merge under a reflog action of its own (reflog: $subj)"
  [ "$(_ar_agents "$m")" = dev-1 ] || cf "(b) a merge under GIT_REFLOG_ACTION's own prefix has the Claude record '$(_ar_agents "$m")', want dev-1"
  _mg_git_record "$m" || cf "(b) a merge under GIT_REFLOG_ACTION's own prefix has no git record"
  # (c) a reset onto a merge another identity made
  other="$SB_TMP/mh-other"
  git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q -b mh-c "$SB_TRUNK" >/dev/null 2>&1
  _mh_other "$other" O o@sandbox.invalid side-c
  m="$(git -C "$other" rev-parse HEAD)"; s="$(git -C "$other" rev-parse HEAD^2)"
  [ "$(git -C "$other" rev-parse HEAD^1)" = "$(git -C "$SB_WORK" rev-parse HEAD)" ] || _control_did_not_run "make another clone's merge whose first parent is mh-c's HEAD"
  _ar_call dev-1@sess-1 tu-c sh -c "git fetch -q origin && git reset -q --hard origin/$SB_TRUNK"
  { [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$m" ] && [ "$(git -C "$SB_WORK" rev-parse 'HEAD@{1}')" = "$(git -C "$SB_WORK" rev-parse HEAD^1)" ]; } \
    || _control_did_not_run "reset mh-c onto the other clone's merge, from its first parent"
  [ -z "$(_ar_agents "$m")" ] || cf "(c) a reset onto a merge another identity made claimed it for '$(_ar_agents "$m")'"
  [ -z "$(_ar_agents "$s")" ] || cf "(c) a reset onto a merge another identity made claimed the commit it merged for '$(_ar_agents "$s")'"
  # (d) a fast-forward onto a merge made in another clone
  git -C "$SB_WORK" checkout -q -b mh-d HEAD >/dev/null 2>&1
  _mh_other "$other" O o@sandbox.invalid side-d
  m="$(git -C "$other" rev-parse HEAD)"
  [ "$(git -C "$other" rev-parse HEAD^1)" = "$(git -C "$SB_WORK" rev-parse HEAD)" ] || _control_did_not_run "make another clone's merge whose first parent is mh-d's HEAD"
  _ar_call dev-1@sess-1 tu-d sh -c "git fetch -q origin && git merge -q --ff-only origin/$SB_TRUNK"
  subj="$(git -C "$SB_WORK" reflog show -n 1 --format=%gs HEAD 2>/dev/null)"
  { [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$m" ] && case "$subj" in *": Fast-forward") true ;; *) false ;; esac; } \
    || _control_did_not_run "fast-forward mh-d onto that merge (reflog: $subj)"
  [ -z "$(_ar_agents "$m")" ] || cf "(d) a fast-forward onto a merge made elsewhere claimed it for '$(_ar_agents "$m")'"
  _mg_git_record "$m" && cf "(d) post-merge wrote a git record for a fast-forward onto a merge made elsewhere"
  teardown
  finish "a merge made here is read by the suffix of git's own subject: an -s resolve merge (In-index merge) and one under GIT_REFLOG_ACTION's own prefix have both records; a reset onto another identity's merge and a fast-forward onto a merge made elsewhere claim nothing"
}

# =============================================================================
# CASE — THE LINEAGE KEY DOES NOT MOVE WITH THE CALLER'S LOCALE, TIME ZONE OR HOSTNAME.
# `ps -o lstart=` prints in the caller's TZ and LC_ALL on macOS, and a Mac's hostname moves with its network, so one session that committed the verdict under `TZ=UTC` or `env -i` got a second key and landed. The key is read
# with `ps` run under LC_ALL=C TZ=UTC from an absolute path, and names the machine by a stable id (the machine-id file, or the platform UUID read by an absolute path to the tool) where there is one; with none the
# key is unstable, never a hostname, which moves with the network and stands in for a tool a short PATH could not find. A fake ps that prints the TZ and LC_ALL it was run under, as its start time, proves the first: a key that holds anything but UTC and C moved with the caller.
#   (a) the same chain under TZ=Asia/Tokyo, LC_ALL=de_DE.UTF-8 and with neither set: one key;
#   (b) the machine id under a bare environment (env -i) and under PATH=/usr/bin:/bin: the same as under the caller's;
#   (c) no id file and no platform tool: the key is unstable;
#   (d) this run's own ancestry plain, under env -i and under a short PATH: one key or unstable, never two stable keys.
# =============================================================================
case_the_lineage_key_does_not_move_with_the_callers_locale_time_zone_or_hostname() {
  cf_reset
  local L="kit_agent_lineage_key gives one key for one chain whatever TZ, LC_ALL, PATH or environment the caller has, names the machine by a stable id read by absolute path, and is unstable where there is none"
  local lib="$REAL_SCRIPTS/lib/agent-record.sh" k1 k2 k3 k4 k5 d m1 m2 m3 p1 p2 p3 has=""
  [ -f "$lib" ] || { skp "$L" "scripts/lib/agent-record.sh is absent from this tree"; return; }
  SB_TMP="$(mktemp -d)"; _scratch_register "$SB_TMP"; d="$SB_TMP/glps"; mkdir -p "$d"
  cat > "$d/ps" <<'GLPS'
#!/bin/sh
last=""; for a in "$@"; do last="$a"; done
case "$*" in
  *etime*) awk -F'|' -v p="$last" '$1 == p { print $4 }' "$GL_TABLE" ;;
  *) awk -F'|' -v p="$last" -v tz="${TZ:-none}" -v lc="${LC_ALL:-none}" '$1 == p { print $2 " Sat " tz " " lc " 15:58:06 2026 " $5 }' "$GL_TABLE" ;;
esac
GLPS
  chmod +x "$d/ps"; echo mid-for-the-self-test > "$d/mid"
  GL_TABLE="$SB_TMP/table"
  cat > "$GL_TABLE" <<'GLT'
100|101|Mon Dec 14 23:00:00 2026|00:00|git
101|102|Mon Dec 14 23:00:00 2026|00:01|bash
102|103|Sat Nov 28 15:58:06 2026|16-07:00:00|claude
103|1|Sun Nov 22 13:53:45 2026|22-09:00:00|Code Helper (Plugin)
GLT
  k1="$(KIT_AGENT_PS="$d/ps" KIT_AGENT_MACHINE_ID_FILES="$d/mid" GL_TABLE="$GL_TABLE" bash -c '. "$1"; kit_agent_lineage_key 100' _ "$lib" 2>/dev/null)"
  k2="$(KIT_AGENT_PS="$d/ps" KIT_AGENT_MACHINE_ID_FILES="$d/mid" GL_TABLE="$GL_TABLE" TZ=Asia/Tokyo bash -c '. "$1"; kit_agent_lineage_key 100' _ "$lib" 2>/dev/null)"
  k3="$(KIT_AGENT_PS="$d/ps" KIT_AGENT_MACHINE_ID_FILES="$d/mid" GL_TABLE="$GL_TABLE" LC_ALL=de_DE.UTF-8 bash -c '. "$1"; kit_agent_lineage_key 100' _ "$lib" 2>/dev/null)"
  [ -n "$k1" ] && [ "$k1" != unstable ] || cf "(a) the baseline chain gave [$k1], want a key"
  [ "$k1" = "$k2" ] || cf "(a) the key moved with TZ: [$k1] [$k2]"
  [ "$k1" = "$k3" ] || cf "(a) the key moved with LC_ALL: [$k1] [$k3]"
  # (b) the machine's name: the same under a bare environment and a short PATH, where a tool named without its directory is not found (ioreg lives in /usr/sbin on macOS)
  # On a machine with no id all three are empty and the row proves nothing, which the label says. Whether this one has an id is asked
  # of the machine: the library's own empty answer is also what a library that cannot read one gives.
  m1="$(env -u KIT_AGENT_MACHINE_ID_FILES -u KIT_AGENT_IOREG /bin/bash -c '. "$1"; _kit_agent_machine_id' _ "$lib" 2>/dev/null)"
  m2="$(env -i /bin/bash -c '. "$1"; _kit_agent_machine_id' _ "$lib" 2>/dev/null)"
  m3="$(env -u KIT_AGENT_MACHINE_ID_FILES -u KIT_AGENT_IOREG PATH=/usr/bin:/bin /bin/bash -c '. "$1"; _kit_agent_machine_id' _ "$lib" 2>/dev/null)"
  for k5 in /etc/machine-id /var/lib/dbus/machine-id; do [ -s "$k5" ] && [ -r "$k5" ] && has=1; done
  /usr/sbin/ioreg -rd1 -c IOPlatformExpertDevice 2>/dev/null | grep IOPlatformUUID >/dev/null && has=1
  if [ -z "$has" ]; then L="$L — NOT COVERED on this host: row (b), which has no machine id to read"
  elif [ -z "$m1" ]; then cf "(b) this machine has an id and the library read none"; fi
  [ "$m1" = "$m2" ] || cf "(b) the machine id moved under env -i: [$m1] [$m2] (a hostname stands in for a tool that was not found)"
  [ "$m1" = "$m3" ] || cf "(b) the machine id moved under PATH=/usr/bin:/bin: [$m1] [$m3]"
  # (b2) the id files are named one a line, so a path may hold a space; the first that holds an id is read
  mkdir -p "$d/a folder"; echo mid-in-a-folder > "$d/a folder/mid"
  m2="$(KIT_AGENT_MACHINE_ID_FILES="$d/absent"$'\n'"$d/a folder/mid"$'\n'"$d/mid" KIT_AGENT_IOREG=/nonexistent bash -c '. "$1"; _kit_agent_machine_id' _ "$lib" 2>/dev/null)"
  [ "$m2" = mid-in-a-folder ] || cf "(b2) the second of three id files, whose path holds a space, was not read: [$m2]"
  # (c) no stable machine id (no id file, no platform tool): the key is unstable, never a name that moves with the network
  k4="$(KIT_AGENT_PS="$d/ps" GL_TABLE="$GL_TABLE" KIT_AGENT_MACHINE_ID_FILES=/nonexistent KIT_AGENT_IOREG=/nonexistent bash -c '. "$1"; kit_agent_lineage_key 100' _ "$lib" 2>/dev/null)"
  [ "$k4" = unstable ] || cf "(c) with no machine id the key was [$k4], want unstable"
  # (d) the real ancestry of this run, read plainly, under env -i and under a short PATH: one key, or unstable on any side, and NEVER two different stable keys (a self-review that landed read as two agents)
  # run.sh exports KIT_AGENT_PS at a ps that answers nothing (no sandbox commit carries the launcher's identity); this row is about the real walk, so it drops it
  p1="$(env -u KIT_AGENT_PS /bin/bash -c '. "$1"; kit_agent_lineage_key $$' _ "$lib" 2>/dev/null)"
  p2="$(env -i /bin/bash -c '. "$1"; kit_agent_lineage_key $$' _ "$lib" 2>/dev/null)"
  p3="$(env -u KIT_AGENT_PS PATH=/usr/bin:/bin /bin/bash -c '. "$1"; kit_agent_lineage_key $$' _ "$lib" 2>/dev/null)"
  for k5 in "$p2" "$p3"; do
    [ "$k5" = "$p1" ] || [ "$k5" = unstable ] || [ "$p1" = unstable ] || cf "(d) one session read as two stable keys: [$p1] and [$k5]"
  done
  finish "$L"
}

# =============================================================================
# CASE — THE HARNESS GIVES ITS SANDBOX COMMITS NO IDENTITY OF THE SESSION THAT LAUNCHED IT.
# The post-commit hook keys a commit by an exported KIT_SESSION_ID, else by the nearest ancestor older than 600 s that is not a shell or a
# wrapper. In a sandbox that ancestor is whatever launched the run: from a Claude session or a terminal older than ten minutes, every sandbox
# commit carried ONE stable key, so a case's Dev commit and its QA verdict read as one agent and the landing was refused qa-verdict-same-agent,
# on that host only (a host with no stable ancestor read unstable and passed). run.sh hands every case no session variables and a `ps` that
# answers nothing, so a commit a case does not attribute itself is unstable on every host; the agent-record cases set their own identity.
#   (a) the cases run with no KIT_SESSION_ID and no KIT_AGENT_ID, whatever the launcher exported;
#   (b) a sandbox commit made with nothing set by the case is recorded agent=git session=unstable.
# Without the fix, (a) is red only where the launcher exports KIT_SESSION_ID or KIT_AGENT_ID, and (b) only where the launcher has a stable
# ancestor (a session or terminal older than ten minutes, on a machine with a machine id); a host with neither passes both unfixed.
# =============================================================================
case_the_harness_gives_its_sandbox_commits_no_identity_of_the_session_that_launched_it() {
  cf_reset
  local L="the self-test's cases run with no KIT_SESSION_ID or KIT_AGENT_ID from the launcher, and a sandbox commit a case does not attribute itself is recorded agent=git session=unstable, whatever session launched the run"
  local sha body
  [ -z "${KIT_SESSION_ID:-}" ] || cf "(a) the cases run with KIT_SESSION_ID=[$KIT_SESSION_ID] from the launcher: every sandbox commit is the launcher's own thread"
  [ -z "${KIT_AGENT_ID:-}" ] || cf "(a) the cases run with KIT_AGENT_ID=[$KIT_AGENT_ID] from the launcher"
  local v
  for v in $(. "$REAL_REPO_ROOT/scripts/lib/agent-record.sh" && kit_agent_session_vars); do [ -z "${!v:-}" ] || cf "(a) the cases run with $v=[${!v}] from the launcher"; done
  [ "$(. "$REAL_REPO_ROOT/scripts/lib/agent-record.sh" && kit_agent_session_vars | grep -c '^CLAUDE_CODE_SESSION_ID$')" = 1 ] || cf "(a) kit_agent_session_vars does not name Claude's variable, so the row above read nothing"
  make_sandbox   # wires core.hooksPath to the sandbox's githooks
  [ -x "$SB_WORK/scripts/githooks/post-commit" ] || { cf "scripts/githooks/post-commit is absent or not executable in the sandbox"; finish "$L"; teardown; return; }
  # (b) a commit as a fixture makes one: nothing about identity set here (MSG_OK skips the pre-commit guard, not the post-commit record)
  ( cd "$SB_WORK" && echo a > ident.txt && git add ident.txt && MSG_OK=1 git commit -q -m "[Dev] ident" ) >/dev/null 2>&1 || cf "(b) the commit failed"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  body="$(git -C "$SB_WORK" cat-file blob "refs/kit-agent-git/$sha" 2>/dev/null)"
  [ "$body" = "agent=git session=unstable" ] || cf "(b) a sandbox commit is recorded [$body], want agent=git session=unstable: the launching session's identity reached it"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TEST SEAM THAT LETS AN UNRUNNABLE CHECK LAND NEEDS THE STUB-GATE MARKER, AND A BRANCH WITH NO COMMIT IS NOT APPLICABLE ONLY TO A SLICE.
# KIT_AGENT_CHECK_LENIENT=1 let a landing through that the check could not judge, behind one of two test-stub variables that production refuses neither alone, with no trace in the squash or the Activity line: an environment
# variable doing what --unchecked exists to name. It is honoured only where the landing is already marked a stub (the stub gate command beside its stub variable), and when it fires the landing says so (UNCHECKED, the reason
# "the self-test's lenient seam"). And a branch with no commit beyond the trunk has no code to compare: for a slice (worked on its parent's branch, or none) that is `not applicable`; for a landing it stays UNRUNNABLE.
#   (a) the seam variable with MOVE_ISSUE_TEST_ALLOW_STUB alone (no stub gate command): refused agent-check-unrunnable;
#   (b) with the stub variable and the stub gate command both: it lands and prints an UNCHECKED line naming the seam;
#   (c) a branch equal to the trunk, asked as a landing (root progress): refused; asked as a slice (root progress/subtasks/<parent>): not applicable, exit 0;
#   (d) a branch git cannot resolve and a card with no verdict, under set -e: refused agent-check-unrunnable, not git's silent 128; (e) with --unchecked the route no refusal prints is not computed.
# =============================================================================
case_the_lenient_test_seam_needs_the_stub_gate_marker_and_marks_what_it_lets_through() {
  cf_reset
  local id="$SB_PREFIX-898" out rc lib
  _ag_setup "$id"
  _gr_commit - seed_branch "$id" agentcheck agentcheck.txt
  _gr_commit - _ag_qa
  lib="$SB_WORK/scripts/lib"
  rc=0; out="$( cd "$SB_WORK" && env -u MOVE_ISSUE_GATE_CMD KIT_AGENT_CHECK_LENIENT=1 MOVE_ISSUE_TEST_ALLOW_STUB=1 bash -c '. "$1/refuse.sh"; . "$1/agent-record.sh"; kit_agent_landing_check "$2" "origin/$3" "$4" "feature/$4-agentcheck" progress' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) the lenient seam with MOVE_ISSUE_TEST_ALLOW_STUB alone let an UNRUNNABLE check through: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=1 MOVE_ISSUE_TEST_ALLOW_STUB=1 MOVE_ISSUE_GATE_CMD=true bash -c '. "$1/refuse.sh"; . "$1/agent-record.sh"; kit_agent_landing_check "$2" "origin/$3" "$4" "feature/$4-agentcheck" progress' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the lenient seam beside the stub gate command refused (exit $rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  case "$out" in *"UNCHECKED"*"lenient seam"*) : ;; *) cf "(b) the seam let the landing through without an UNCHECKED line naming it: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)" ;; esac
  rc=0; out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=0 bash -c '. "$1/refuse.sh"; . "$1/agent-record.sh"; kit_agent_landing_check "$2" "origin/$3" "$4" "origin/$3" progress' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a landing whose branch equals the trunk read as not applicable (exit 0): $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)"
  rc=0; out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=0 bash -c '. "$1/refuse.sh"; . "$1/agent-record.sh"; kit_agent_landing_check "$2" "origin/$3" "$4" "origin/$3" progress/subtasks/PARENT' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a slice whose branch equals the trunk was refused (exit $rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)"
  case "$out" in *"not applicable"*) : ;; *) cf "(c) a slice with no commit of its own did not say the check is not applicable: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)" ;; esac
  rc=0; out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=0 bash -c 'set -e; . "$1/refuse.sh"; . "$1/agent-record.sh"; kit_agent_landing_check "$2" "origin/$3" "$4-none" "no-such-branch" progress' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  case "$rc:$out" in 1:*"(agent-check-unrunnable)"*) : ;; *) cf "(d) an unresolvable branch and no verdict: exit $rc, want 1 and agent-check-unrunnable: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)" ;; esac
  rc=0; out="$( cd "$SB_WORK" && env KIT_AGENT_CHECK_LENIENT=0 bash -c '. "$1/refuse.sh"; . "$1/agent-record.sh"; _kit_agent_route() { echo ROUTE-COMPUTED; }; kit_agent_landing_check "$2" "origin/$3" "$4" "feature/$4-agentcheck" progress "" "" "a reason"' _ "$lib" "$SB_WORK" "$SB_TRUNK" "$id" 2>&1 )" || rc=$?
  case "$rc:$out" in *ROUTE-COMPUTED*) cf "(e) a landing that prints no refusal computed the route, which reads every code commit" ;; 0:*UNCHECKED*) : ;; *) cf "(e) (control) the --unchecked landing did not go through: exit $rc: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)" ;; esac
  finish "the lenient seam lets an UNRUNNABLE check land only beside the stub gate command and says UNCHECKED when it does; a branch with no commit is not applicable to a slice and stays UNRUNNABLE for a landing"
  teardown
}

# =============================================================================
# CASE — A NEWLINE IN --unchecked IS REFUSED BEFORE ANYTHING MOVES, BY THE LANDING AND BY THE SLICE'S MOVE.
# The reason becomes part of one Activity line, which the mover refuses to hold a newline (note-holds-newline); finish-pr.sh checked the reason only for blank and appended it after the squash and the push, so a newline landed the
# code and left the card in dev_complete/ (exit 3). It is refused at parse time, as --note is.
#   (a) finish-pr.sh <ID> --unchecked $'a\nb': refused unchecked-holds-newline, exit 1, nothing moved;
#   (b) subtask.sh move <slice> qa_complete --unchecked $'a\nb': the same.
# =============================================================================
case_a_newline_in_unchecked_is_refused_before_anything_moves() {
  cf_reset
  if ! has_issue_template; then skp "a newline in --unchecked is refused at parse time by finish-pr.sh and subtask.sh move" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local id="$SB_PREFIX-899" rc out p="$SB_PREFIX-889" sf
  _ag_setup "$id"
  _gr_commit - seed_branch "$id" agentcheck agentcheck.txt
  _gr_commit - _ag_qa
  rc=0; out="$( cd "$SB_WORK" && env -u FINISH_PR_ROLE KIT_PROGRESS_DIR="$SB_TMP/rec-nl" KIT_AGENT_CHECK_LENIENT=0 "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --unchecked $'legacy\ncard' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a newline in --unchecked: finish-pr exited $rc, want the refusal's 1: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=unchecked-holds-newline' "$SB_TMP/rec-nl"/*.tsv 2>/dev/null || cf "(a) no progress record carries refusal=unchecked-holds-newline"
  origin_has_path "progress/dev_complete/$id-agentcheck.md" || cf "(a) the card left dev_complete/"
  origin_has_path "agentcheck.txt" && cf "(a) the code reached the trunk although the call was refused"
  teardown
  make_sandbox
  _seed_parent "$p"; sf="$(_seed_subtask "$p" s1 dev_complete work "A slice for the newline row")"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-nl2" ./scripts/subtask.sh move "${p}-s1" qa_complete --unchecked $'legacy\ncard' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) a newline in --unchecked: subtask.sh move exited $rc, want 1: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  grep -q 'refusal=unchecked-holds-newline' "$SB_TMP/rec-nl2"/*.tsv 2>/dev/null || cf "(b) no progress record carries refusal=unchecked-holds-newline"
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-work.md" || cf "(b) the slice left dev_complete/"
  # (c) a target that reads no --unchecked: refused, never dropped without a word; (control) the same move without it is made
  rc=0; out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-nl3" ./scripts/subtask.sh move "${p}-s1" in_progress --unchecked "legacy card" 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && grep -q 'refusal=unchecked-wrong-target' "$SB_TMP/rec-nl3"/*.tsv 2>/dev/null; } || cf "(c) --unchecked on a move to in_progress was not refused unchecked-wrong-target (exit $rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s1-work.md" || cf "(c) the slice left dev_complete/"
  rc=0; out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-nl4" ./scripts/subtask.sh move "${p}-s1" in_progress 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) (control) the same move without --unchecked exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-240)"
  finish "--unchecked is refused on a slice's move to any target but qa_complete, and a newline in --unchecked is refused at parse time (unchecked-holds-newline, exit 1) by finish-pr.sh and subtask.sh move, with nothing moved and no code on the trunk"
  teardown
}

# =============================================================================
# CASE — THE ACTION-REQUIRED VERIFY LINE FOR THE HOOKS BINDS ONLY WHAT EVERY PROJECT MUST HAVE.
# `kit-upgrade.sh --finish` runs every Verify line and refuses while one fails, so a line that required .claude/settings.json to wire agent-record.sh failed forever for a project that chose --no-hooks or runs another harness,
# which the entry itself says the git record covers. The line checks the git half every project has (post-commit present and executable, core.hooksPath set); the settings file stays in the prose.
#   (a) hooksPath set, post-commit executable, no settings file: exit 0; (b) hooksPath unset: exit 1; (c) post-commit not executable: exit 1.
# =============================================================================
case_the_hooks_verify_line_binds_only_what_every_project_has() {
  cf_reset
  local L="the release notes' Verify line for the hooks passes with no .claude/settings.json when core.hooksPath is scripts/githooks, or a full path to it, and post-commit is executable, and fails when either is missing"
  local line d rc
  [ -n "$(notes_files)" ] || { skp "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  line="$(notes_verify_line '- **On Claude Code, turn the hooks on')" || line=""
  case "$line" in *scripts/githooks/post-commit*) : ;; *) cf "neither the notes nor the history carries a Verify line that reads scripts/githooks/post-commit"; finish "$L"; return ;; esac
  d="$(mktemp -d)"; _scratch_register "$d"
  git init -q "$d" >/dev/null 2>&1; mkdir -p "$d/scripts/githooks"; printf '#!/bin/sh\n' > "$d/scripts/githooks/post-commit"; chmod +x "$d/scripts/githooks/post-commit"
  git -C "$d" config core.hooksPath scripts/githooks
  rc=0; ( cd "$d" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a project with the git half and no settings file failed the line (exit $rc)"
  git -C "$d" config --unset core.hooksPath
  rc=0; ( cd "$d" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) core.hooksPath unset passed the line"
  git -C "$d" config core.hooksPath scripts/githooks; chmod -x "$d/scripts/githooks/post-commit"
  rc=0; ( cd "$d" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a post-commit that is not executable passed the line"
  chmod +x "$d/scripts/githooks/post-commit"
  # A full path to the same folder runs the same hooks, and check-board.sh [g] reads it as wired; one whose folder is gone runs none.
  git -C "$d" config core.hooksPath "$d/scripts/githooks"
  rc=0; ( cd "$d" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) core.hooksPath as a full path to scripts/githooks failed the line (exit $rc)"
  git -C "$d" config core.hooksPath "$d/gone/scripts/githooks"
  rc=0; ( cd "$d" && bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a full path to a folder that is not there passed the line"
  finish "$L"
}

# =============================================================================
# CASE — A REMOTE THAT REFUSES THE AGENT-RECORD REFS IS NAMED AS THE CAUSE, AND THE PUSH STAYS NON-FATAL.
# An agent record is a ref at a blob; a host that takes only commits at refs outside refs/tags (GitHub: "fatal error in commit_refs_rules") rejects it, and kit_agent_records_push discarded the push's words and blamed
# a different record or a failed push. The Note now says the remote refuses the refs, that the records stay local, and that a landing from another clone reads UNRUNNABLE and needs --unchecked.
# Every form ends with the leg's act, which is nothing (the Note follows a trunk push that succeeded), then the consequence for a landing from another clone, and none reads as a refusal (no Error, no Next:).
#   (a) a remote whose update hook rejects refs/kit-agent/* and refs/kit-agent-git/* with GitHub's words: exit 0, the Note names the commits-only cause, the --unchecked route and refs/tags, and not the old two causes;
#   (b) control, a remote that accepts them: exit 0, nothing printed, both refs on the remote;
#   (c) a push that fails for another cause (no such remote): exit 0, the generic Note quoting git's own fatal line, no guess between two causes, and not the commits-only cause;
#   (d) a remote that rejects them for a reason of its own (a hook saying "permission denied"): exit 0, git's own rejected line quoted, the same consequence, and no claim that the remote takes only commits;
#   (e) a remote that holds a different record for the same commit: exit 0, the generic Note quoting git's own [rejected] line for that ref.
# =============================================================================
case_a_remote_that_refuses_the_agent_record_refs_is_named_as_the_cause_and_the_push_stays_non_fatal() {
  cf_reset
  local L="kit_agent_records_push names a remote's refusal of the agent-record refs (records stay local, a landing elsewhere is UNRUNNABLE and needs --unchecked), prints nothing to a remote that accepts them, quotes git's own line for another failure, ends every form with nothing to do and the --unchecked consequence and never reads as a refusal, and returns 0 in each"
  local lib="$REAL_SCRIPTS/lib/agent-record.sh" d sha out rc
  [ -f "$lib" ] || { skp "$L" "scripts/lib/agent-record.sh is absent from this tree"; return; }
  d="$(mktemp -d)"; _scratch_register "$d"
  git init -q "$d/work" >/dev/null 2>&1
  ( cd "$d/work" && echo x > x && git add x && git -c user.name=t -c user.email=t@t commit -q -m seed ) >/dev/null 2>&1
  sha="$(git -C "$d/work" rev-parse HEAD)"
  git -C "$d/work" update-ref "refs/kit-agent/$sha" "$(printf 'agent=a1 session=s1\n' | git -C "$d/work" hash-object -w --stdin)"
  git -C "$d/work" update-ref "refs/kit-agent-git/$sha" "$(printf 'agent=git session=g1\n' | git -C "$d/work" hash-object -w --stdin)"
  git init -q --bare "$d/refuse.git" >/dev/null 2>&1; git init -q --bare "$d/ok.git" >/dev/null 2>&1
  printf '#!/bin/sh\ncase "$1" in refs/kit-agent/*|refs/kit-agent-git/*) echo "fatal error in commit_refs_rules" >&2; exit 1 ;; esac\nexit 0\n' > "$d/refuse.git/hooks/update"
  chmod +x "$d/refuse.git/hooks/update"
  git init -q --bare "$d/deny.git" >/dev/null 2>&1
  printf '#!/bin/sh\ncase "$1" in refs/kit-agent/*|refs/kit-agent-git/*) echo "permission denied" >&2; exit 1 ;; esac\nexit 0\n' > "$d/deny.git/hooks/update"
  chmod +x "$d/deny.git/hooks/update"
  git -C "$d/work" remote add refuse "$d/refuse.git"; git -C "$d/work" remote add ok "$d/ok.git"; git -C "$d/work" remote add deny "$d/deny.git"

  rc=0; out="$(bash -c '. "$1"; kit_agent_records_push "$2" "$3"' _ "$lib" "$d/work" refuse 2>&1 >/dev/null)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a refusing remote made the push exit $rc, want 0"
  case "$out" in *"accepts only commits"*"refs/tags"*"UNRUNNABLE"*"--unchecked"*) : ;; *) cf "(a) the Note does not name the commits-only cause, refs/tags, UNRUNNABLE and --unchecked: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"holds a different record"*) cf "(a) the old two-cause Note was printed for a refusing remote" ;; esac
  [ -z "$(git -C "$d/refuse.git" for-each-ref refs/kit-agent/ refs/kit-agent-git/)" ] || cf "(a) the refusing remote holds a record, so the fixture refused nothing"
  _ar_note_act a "$out"

  rc=0; out="$(bash -c '. "$1"; kit_agent_records_push "$2" "$3"' _ "$lib" "$d/work" ok 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a remote that accepts exited $rc, want 0"
  [ -z "$out" ] || cf "(b) a remote that accepts the records drew output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  [ "$(git -C "$d/ok.git" for-each-ref refs/kit-agent/ refs/kit-agent-git/ | wc -l | tr -d ' ')" = 2 ] || cf "(b) the accepting remote does not hold both refs, so this control cannot tell a refusal from a no-op"

  rc=0; out="$(bash -c '. "$1"; kit_agent_records_push "$2" "$3"' _ "$lib" "$d/work" "$d/nowhere.git" 2>&1 >/dev/null)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a failing push exited $rc, want 0"
  case "$out" in *"did not reach"*"git said: fatal: "*"does not appear to be a git repository"*) : ;; *) cf "(c) another failure's Note does not quote git's own fatal line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"holds a different record"*|*"or the push failed"*) cf "(c) the generic Note still guesses between two causes" ;; esac
  case "$out" in *"refs/tags"*) cf "(c) another failure was named as a remote's refusal of the refs" ;; esac
  _ar_note_act c "$out"

  rc=0; out="$(bash -c '. "$1"; kit_agent_records_push "$2" "$3"' _ "$lib" "$d/work" deny 2>&1 >/dev/null)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a remote rejecting for its own reason made the push exit $rc, want 0"
  case "$out" in *"[remote rejected] refs/kit-agent"*"UNRUNNABLE"*"--unchecked"*) : ;; *) cf "(d) the Note does not quote git's rejected line and name UNRUNNABLE and --unchecked: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"accepts only commits"*|*"refs/tags"*) cf "(d) a rejection for another reason was named as the commits-only cause" ;; esac
  case "$out" in *"holds a different record"*) cf "(d) the old two-cause Note was printed for a rejecting remote" ;; esac
  _ar_note_act d "$out"

  git -C "$d/work" update-ref "refs/kit-agent/$sha" "$(printf 'agent=a2 session=s2\n' | git -C "$d/work" hash-object -w --stdin)"
  rc=0; out="$(bash -c '. "$1"; kit_agent_records_push "$2" "$3"' _ "$lib" "$d/work" ok 2>&1 >/dev/null)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(e) a remote holding a different record made the push exit $rc, want 0"
  [ -n "$out" ] || cf "(e) (premise) a remote holding a different record drew no Note, so the push did not fail"
  case "$out" in *"did not reach"*"git said: [rejected]"*"refs/kit-agent/$sha"*) : ;; *) cf "(e) the Note does not quote git's own [rejected] line for the ref: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"accepts only commits"*|*"refs/tags"*) cf "(e) a different record was named as the commits-only cause" ;; esac
  _ar_note_act e "$out"
  finish "$L"
}
# _ar_note_act <row> <note> — the Note ends with the leg's act (nothing), then the consequence for a landing from another clone, and reads as no refusal.
_ar_note_act() {
  case "$2" in *"Nothing to do here: the trunk push succeeded"*"another clone"*"--unchecked \"<reason>\""*) : ;; *) cf "($1) the Note does not end with nothing to do and the --unchecked consequence: $(printf '%s' "$2" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$2" in *"Error"*|*"Next:"*) cf "($1) the Note reads as a refusal (Error or Next:): $(printf '%s' "$2" | tr '\n' '|' | cut -c1-300)" ;; esac
  [ "$(printf '%s\n' "$2" | grep -c .)" -eq 1 ] || cf "($1) the Note is not one line: $(printf '%s' "$2" | tr '\n' '|' | cut -c1-300)"
}

# =============================================================================
# CASE — A RECORD IN THE COMMIT FORM IS READ AS A BLOB RECORD IS, IN BOTH NAMESPACES AND THEIR FETCHED COPIES.
# A host that takes only commits at refs outside refs/tags (GitHub) refuses a ref at a blob, so a later release writes each record
# as a parentless commit whose tree holds it as `record`. Every reader reads both forms first (an older reader takes the commit form
# for no record, and its landing refuses UNRUNNABLE), deciding by the object's type; anything else is no record.
#   (a) refs/kit-agent/ in the commit form is read; (b) a blob record and a commit-form fetched copy are read together, one line each;
#   (c) refs/kit-agent-git/ and its fetched copy in the commit form are read where no Claude record is; (d) a claim onto a commit-form
#   record keeps its line; (e) a ref at a tree, at a tag, or at a commit with no `record` is no record;
#   (f) one identity's code (a blob record) and verdict (the commit form) are refused qa-verdict-same-agent; (g) two identities, both
#   records in the commit form, land without UNRUNNABLE and the commit-form records reach the remote; (h) a verdict record only the
#   remote holds, in the commit form, is fetched and read: refused qa-verdict-same-agent;
#   (i) the Claude hook reads a commit-form git record to tell another session's commit: session B's overlapping call does not claim it;
#   (j) a fetched copy of a code commit's record at a tree, a tag, or a commit with no `record`, beside its blob record: the landing reads
#   the blob and lands (the reader's non-zero for that ref, the loop's last status under pipefail, exited finish-pr.sh with nothing printed).
# =============================================================================
_cw_wrap() {   # <repo> <ref> — rewrites the blob record at <ref> into the commit form: a parentless commit whose tree holds it as `record`
  local repo="$1" ref="$2" blob tree commit
  blob="$(git -C "$repo" rev-parse -q --verify "$ref^{blob}" 2>/dev/null)" || _fixture_die "_cw_wrap: no blob record at $ref"
  tree="$(printf '100644 blob %s\trecord\n' "$blob" | git -C "$repo" mktree 2>/dev/null)" || _fixture_die "_cw_wrap: mktree failed for $ref"
  commit="$(git -C "$repo" -c user.name=kit -c user.email=kit@example.invalid commit-tree "$tree" -m "agent record" </dev/null 2>/dev/null)" \
    || _fixture_die "_cw_wrap: commit-tree failed for $ref"
  git -C "$repo" update-ref "$ref" "$commit" "$blob" >/dev/null 2>&1 || _fixture_die "_cw_wrap: could not move $ref to the commit form"
  [ "$(git -C "$repo" cat-file -t "$ref" 2>/dev/null)" = commit ] || _fixture_die "_cw_wrap: $ref is not a commit after the rewrite"
}
_cw_wrap_verdict() {   # <id> — the AR_BEFORE_LAND of (f): the verdict commit's Claude record into the commit form
  _cw_wrap "$SB_WORK" "refs/kit-agent/$(git -C "$SB_WORK" rev-parse HEAD)"
}
_cw_wrap_both() {   # <id> — the AR_BEFORE_LAND of (g): the verdict's and the code tip's Claude records into the commit form
  _cw_wrap "$SB_WORK" "refs/kit-agent/$(git -C "$SB_WORK" rev-parse HEAD)"
  _cw_wrap "$SB_WORK" "refs/kit-agent/$(git -C "$SB_WORK" rev-parse "refs/heads/feature/$1-agentcheck")"
}
_cw_verdict_remote_only() {   # <id> — the AR_BEFORE_LAND of (h): the verdict's Claude record lives on the remote alone, in the commit form
  local v; v="$(git -C "$SB_WORK" rev-parse HEAD)"
  _cw_wrap "$SB_WORK" "refs/kit-agent/$v"
  git -C "$SB_WORK" push -q origin "refs/kit-agent/$v:refs/kit-agent/$v" >/dev/null 2>&1 || _fixture_die "_cw_verdict_remote_only: could not push the record"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent/$v" >/dev/null 2>&1; git -C "$SB_WORK" update-ref -d "refs/kit-agent-remote/$v" >/dev/null 2>&1
  git -C "$SB_WORK" update-ref -d "refs/kit-agent-git/$v" >/dev/null 2>&1
}
_cw_remote_junk() {   # <id> — the AR_BEFORE_LAND of (j): the code tip's fetched copy at a $CW_KIND (tree, tag, norecord)
  local c blob obj
  c="$(git -C "$SB_WORK" rev-parse "refs/heads/feature/$1-agentcheck")"
  blob="$(git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent/$c^{blob}" 2>/dev/null)" || _fixture_die "_cw_remote_junk: the code tip has no blob record"
  case "$CW_KIND" in
    tree) obj="$(git -C "$SB_WORK" rev-parse "$c^{tree}")" ;;
    tag) git -C "$SB_WORK" -c user.name=kit -c user.email=kit@example.invalid tag -a -m t "cw-$1" "$blob" >/dev/null 2>&1 && obj="$(git -C "$SB_WORK" rev-parse "refs/tags/cw-$1")" ;;
    norecord) obj="$c" ;;
  esac
  [ -n "${obj:-}" ] && git -C "$SB_WORK" update-ref "refs/kit-agent-remote/$c" "$obj" >/dev/null 2>&1 || _fixture_die "_cw_remote_junk: could not plant a $CW_KIND at the fetched copy"
}
case_a_commit_wrapped_record_is_read_as_a_blob_record_is_in_both_namespaces_and_their_fetched_copies() {
  cf_reset
  local L="a record in the commit form (a parentless commit whose tree holds it as record) is read as a blob record is, by kit_agent_of, a claim, the landing's same-agent check and the Claude hook, in refs/kit-agent/, refs/kit-agent-git/ and their fetched copies; a ref at any other object is no record, and beside a readable record does not stop the landing"
  local lib="$REAL_SCRIPTS/lib/agent-record.sh" sha got t CW_KIND A=9900102 B=9900122
  _cw_of() { bash -c '. "$1"; kit_agent_of "$2" "$3"' _ "$lib" "$SB_WORK" "$1" 2>/dev/null; }
  make_sandbox
  echo x > "$SB_WORK/cw.txt" && git -C "$SB_WORK" add cw.txt && MSG_OK=1 git -C "$SB_WORK" -c core.hooksPath=/dev/null commit -q -m "[Dev] cw"
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  bash -c '. "$1"; kit_agent_claim "$2" "$3" agent-1 sess-1' _ "$lib" "$SB_WORK" "$sha" >/dev/null 2>&1
  _cw_wrap "$SB_WORK" "refs/kit-agent/$sha"
  got="$(_cw_of "$sha")"
  [ "$got" = "agent=agent-1 session=sess-1" ] || cf "(a) a commit-form record in refs/kit-agent/ read [$got], want agent=agent-1 session=sess-1"
  git -C "$SB_WORK" update-ref "refs/kit-agent-remote/$sha" "refs/kit-agent/$sha" >/dev/null 2>&1
  git -C "$SB_WORK" update-ref -d "refs/kit-agent/$sha" >/dev/null 2>&1
  bash -c '. "$1"; kit_agent_claim "$2" "$3" agent-2 sess-1' _ "$lib" "$SB_WORK" "$sha" >/dev/null 2>&1
  [ "$(git -C "$SB_WORK" cat-file -t "refs/kit-agent/$sha" 2>/dev/null)" = blob ] || _control_did_not_run "(b) write a blob record beside the commit-form fetched copy"
  got="$(_cw_of "$sha" | tr '\n' ';')"
  [ "$got" = "agent=agent-1 session=sess-1;agent=agent-2 session=sess-1;" ] || cf "(b) a blob record and a commit-form fetched copy read [$got], want both lines"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent/$sha" >/dev/null 2>&1; git -C "$SB_WORK" update-ref -d "refs/kit-agent-remote/$sha" >/dev/null 2>&1
  bash -c '. "$1"; kit_agent_claim "$2" "$3" git sess-g refs/kit-agent-git' _ "$lib" "$SB_WORK" "$sha" >/dev/null 2>&1
  _cw_wrap "$SB_WORK" "refs/kit-agent-git/$sha"
  got="$(_cw_of "$sha")"
  [ "$got" = "agent=git session=sess-g" ] || cf "(c) a commit-form git record read [$got], want agent=git session=sess-g"
  git -C "$SB_WORK" update-ref "refs/kit-agent-git-remote/$sha" "refs/kit-agent-git/$sha" >/dev/null 2>&1
  git -C "$SB_WORK" update-ref -d "refs/kit-agent-git/$sha" >/dev/null 2>&1
  got="$(_cw_of "$sha")"
  [ "$got" = "agent=git session=sess-g" ] || cf "(c) a commit-form fetched git record read [$got], want agent=git session=sess-g"
  git -C "$SB_WORK" update-ref -d "refs/kit-agent-git-remote/$sha" >/dev/null 2>&1
  bash -c '. "$1"; kit_agent_claim "$2" "$3" agent-1 sess-1' _ "$lib" "$SB_WORK" "$sha" >/dev/null 2>&1
  _cw_wrap "$SB_WORK" "refs/kit-agent/$sha"
  bash -c '. "$1"; kit_agent_claim "$2" "$3" agent-3 sess-3' _ "$lib" "$SB_WORK" "$sha" >/dev/null 2>&1
  got="$(_cw_of "$sha" | tr '\n' ';')"
  [ "$got" = "agent=agent-1 session=sess-1;agent=agent-3 session=sess-3;" ] || cf "(d) a claim onto a commit-form record left [$got], want its line and the new one"
  for t in tree tag norecord; do
    git -C "$SB_WORK" update-ref -d "refs/kit-agent/$sha" >/dev/null 2>&1
    case "$t" in
      tree) git -C "$SB_WORK" update-ref "refs/kit-agent/$sha" "$(git -C "$SB_WORK" rev-parse HEAD^{tree})" ;;
      tag) git -C "$SB_WORK" -c user.name=kit -c user.email=kit@example.invalid tag -a -m t cw-tag "$(printf 'agent=agent-9 session=sess-9\n' | git -C "$SB_WORK" hash-object -w --stdin)" \
             && git -C "$SB_WORK" update-ref "refs/kit-agent/$sha" refs/tags/cw-tag ;;
      norecord) git -C "$SB_WORK" update-ref "refs/kit-agent/$sha" "$sha" ;;
    esac >/dev/null 2>&1
    git -C "$SB_WORK" rev-parse -q --verify "refs/kit-agent/$sha" >/dev/null 2>&1 || _control_did_not_run "(e) plant a ref at a $t"
    got="$(_cw_of "$sha")"
    [ -z "$got" ] || cf "(e) a ref at a $t read as the record [$got], want no record"
  done
  teardown

  # (i) the Claude hook: session A commits, session B's call overlaps it, and A's git record is in the commit form
  make_sandbox
  publish_sandbox
  _ba_setup
  _ba_hook pre main sess-A tu-i-a "$A"; _ba_hook pre main sess-B tu-i-b "$B"
  _ba_commit "$A" i.txt
  sha="$(git -C "$SB_WORK" rev-parse HEAD)"
  case "$(git -C "$SB_WORK" cat-file -p "refs/kit-agent-git/$sha" 2>/dev/null)" in "agent=git session=$A@"*) : ;; *) _control_did_not_run "(i) key session A's commit by its lineage" ;; esac
  _cw_wrap "$SB_WORK" "refs/kit-agent-git/$sha"
  _ba_hook post main sess-A tu-i-a "$A"; _ba_hook post main sess-B tu-i-b "$B"
  [ "$(_ba_claims "$sha")" = "agent=main session=sess-A;" ] || cf "(i) with A's git record in the commit form, the commit is claimed [$(_ba_claims "$sha")], want session A's claim alone"
  teardown

  AR_BEFORE_LAND=_cw_wrap_verdict _ar_landing "$SB_PREFIX-881" main@sess-x main@sess-x QA
  [ "$AR_RC" -eq 1 ] || cf "(f) one identity, the verdict's record in the commit form: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AR_OUT" in *"same agent, in the same session"*) : ;; *) cf "(f) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  AR_BEFORE_LAND=_cw_wrap_both _ar_landing "$SB_PREFIX-882" main@sess-x main@sess-y QA
  [ "$AR_RC" -eq 0 ] || cf "(g) two identities, both records in the commit form: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(g) both records in the commit form, yet the check printed UNRUNNABLE" ;; esac
  got="$(git -C "$SB_WORK" ls-remote origin 'refs/kit-agent/*' 2>/dev/null | cut -f1)"
  t=""; for sha in $got; do [ "$(git -C "$SB_WORK" cat-file -t "$sha" 2>/dev/null)" = commit ] && t=1; done
  [ -n "$t" ] || cf "(g) no commit-form record reached the remote with the landing's push"
  teardown
  AR_BEFORE_LAND=_cw_verdict_remote_only _ar_landing "$SB_PREFIX-883" main@sess-x main@sess-x QA
  [ "$AR_RC" -eq 1 ] || cf "(h) one identity, the verdict's record on the remote alone in the commit form: finish-pr exited $AR_RC, want 1: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  case "$AR_OUT" in *"same agent, in the same session"*) : ;; *) cf "(h) the refusal is not qa-verdict-same-agent: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown
  t=884
  for CW_KIND in tree tag norecord; do
    AR_BEFORE_LAND=_cw_remote_junk _ar_landing "$SB_PREFIX-$t" main@sess-x main@sess-y QA
    [ "$AR_RC" -eq 0 ] || cf "(j) the code's fetched copy at a $CW_KIND: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -3 | tr '\n' '|' | cut -c1-300)"
    case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) cf "(j) the code's fetched copy at a $CW_KIND: the check printed UNRUNNABLE beside a readable blob record" ;; esac
    origin_has_path "progress/qa_complete/$SB_PREFIX-$t-agentcheck.md" || cf "(j) the code's fetched copy at a $CW_KIND: the card did not reach qa_complete/"
    teardown; t=$((t + 1))
  done
  finish "$L"
}
