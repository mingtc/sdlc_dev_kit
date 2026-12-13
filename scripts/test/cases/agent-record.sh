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
  git clone -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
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

  # (f) Every snapshot a post consumed is gone.
  local left
  left="$(ls -A "$SB_WORK/.git/kit-agent-pending" 2>/dev/null)"
  [ -z "$left" ] || cf "(f) snapshots left behind after their post ran: $left"

  finish "agent-record.sh records main and a dispatched agent for the commits each created, nothing for a pulled commit, both claims for overlapping calls, and never prints or fails"
  teardown
}

# _ar_landing <id> <dev-agent[@session]|none> <qa-agent[@session]|none> — the real order: the card is in
# dev_complete/ with no verdict yet; Dev commits on the branch; QA writes the ## QA Verdict table
# on the trunk and pushes it. `none` runs that step with no hook (no record). Sets AR_OUT, AR_RC.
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

  if [ "$dev" = none ]; then seed_branch "$id" agentcheck "agentcheck.txt"
  else _ar_call "$dev" "tu-dev-$id" seed_branch "$id" agentcheck "agentcheck.txt"; fi

  _ar_qa_verdict() { cp "$full" "$card" && git add "$card" && MSG_OK=1 git commit -q -m "[QA] $id: QA verdict" && git push -q origin "$SB_TRUNK"; }
  if [ "$qa" = none ]; then ( cd "$SB_WORK" && _ar_qa_verdict ) >/dev/null 2>&1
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
  AR_OUT="$( cd "$runin" && env -u FINISH_PR_ROLE "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" 2>&1 )"; AR_RC=$?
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

  # (e) No record on either side (hooks not wired): UNRUNNABLE printed, and it lands.
  id="$SB_PREFIX-864"
  _ar_landing "$id" none none
  [ "$AR_RC" -eq 0 ] || cf "(e) no records: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(e) no records, and no 'AGENT_CHECK: UNRUNNABLE' line — a check that did not run must say so" ;; esac
  case "$AR_OUT" in *"Next: wire the harness hooks"*) : ;; *) cf "(e) no records, and the UNRUNNABLE line names no Next" ;; esac
  teardown

  # (f) The verdict is recorded and the code is not: UNRUNNABLE, lands.
  id="$SB_PREFIX-865"
  _ar_landing "$id" none agent-qa-2@sess-x
  [ "$AR_RC" -eq 0 ] || cf "(f) code unrecorded: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5)"
  case "$AR_OUT" in *"AGENT_CHECK: UNRUNNABLE"*) : ;; *) cf "(f) code commits unrecorded, and no 'AGENT_CHECK: UNRUNNABLE' line" ;; esac
  case "$AR_OUT" in *"Next: wire the harness hooks"*) : ;; *) cf "(f) code commits unrecorded, and the UNRUNNABLE line names no Next" ;; esac
  teardown

  finish "finish-pr.sh refuses a verdict whose (session, agent) committed the branch's code (a1/X twice, main/X twice), lands a1/X vs a2/X and main/X vs main/Y and pushes the records, and prints UNRUNNABLE when either side has no record"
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
# ARMS6's QA leg could not land its verdict; the Orchestrator transcribed it and landed it as `--role QA` from an `Orchestrator` hat, and the only
# word the kit had for that was a warning. A dispatched leg DECLARES NO HAT and inherits the seat's (process/contracts/role-gate.md § 2), so the hat
# alone cannot tell a leg's landing from the seat's own: the refusal needs both halves. The declared hat is not the role the landing signs as, AND the
# verdict commit's agent record is `agent=main`, the session's own thread. A verdict a dispatched leg committed lands under the seat's hat, as it did.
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
  case "$AR_OUT" in *"lands it itself"*) : ;; *) cf "(a) the refusal does not name the route a separate QA session's verdict takes: the QA session that wrote it lands it itself" ;; esac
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

  # (f) CONTROL: no agent record at all is UNRUNNABLE and lands, whatever the hat says; the check cannot say who wrote the verdict.
  id="$SB_PREFIX-876"
  _ar_landing "$id" none none Orchestrator
  [ "$AR_RC" -eq 0 ] || cf "(f) no records under an Orchestrator hat: finish-pr exited $AR_RC, want 0: $(printf '%s' "$AR_OUT" | tail -5 | tr '\n' '|')"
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
# lib/agent-record.sh sources lib/hat-file.sh from its own directory for the hat file's path. In a tree where that file is missing the path is unknown, and the Next used to say
# "the hat file named in lib/hat-file.sh": the missing file, without the scripts/ prefix every other refusal uses and with no way back. It names the file by its path and the
# command that restores it. (The refusal is driven through the library, with agent-record.sh copied ALONE into a directory: finish-pr.sh loads hat-file.sh itself.)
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
# ARMS6's leg ran in the isolated worktree its dispatch made, cut while the card was still in in_progress/. The card reached dev_complete/ on the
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
# a line must land, as it did before the index copy became a base. With the staged file itself as the base, the dropped line read as one the trunk gained.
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
  origin_file_contains "$f" 'the handover line' || cf "(S2b) the trunk lost its handover line"
  finish "a leg that takes the trunk's card by the printed route and then writes its whole stale copy over it is refused, and told to keep the lines it changed"
  teardown
}
