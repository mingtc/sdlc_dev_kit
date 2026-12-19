# KIT-CLASS: MIXED — self-test harness, the HUMAN_NEEDED verdict token: a row QA cannot decide is a question to a human and never a PASS. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/human-needed.sh — sourced by scripts/test/run.sh, never run on its own.
# `HUMAN_NEEDED` is a verdict a row can carry. The one verdict check (lib/qa-gate.sh) refuses it, with its own rule id, in every caller that
# runs the check: the landing, the mover's move to qa_complete/, a slice's move, and read-verdict.sh says so. Every other target carries the card.
# =============================================================================

# _hn_plant <card file> — the card's AC1 row, a PASS with a test pointer, made a HUMAN_NEEDED row with the same pointer, so the one thing
# that differs from a landing that passes is the token (the evidence is unchanged and valid).
_hn_plant() {
  perl -i -pe 's/^(\| AC1 \| )PASS( \| test \|.*\|)$/${1}HUMAN_NEEDED${2}/' "$1"
  grep -qF '| AC1 | HUMAN_NEEDED |' "$1" || _fixture_die "the HUMAN_NEEDED row was not planted in $1"
}

# =============================================================================
# CASE — THE LANDING REFUSES A HUMAN_NEEDED ROW, WITH ITS OWN RULE ID
# =============================================================================
case_finish_pr_qa_verdict_human_needed_refuses() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-681" out rc
  seed_issue dev_complete "$id" ask chore "A row QA could not verify" "feature/$id-work"
  _hn_plant "$SB_WORK/progress/dev_complete/$id-ask.md"
  publish_sandbox
  seed_branch "$id" work CHANGE681.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "a HUMAN_NEEDED row on a landing — finish-pr.sh exited 0"
  origin_has_path "CHANGE681.txt" && cf "the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-ask.md" && cf "the card advanced despite the refusal"
  grep -q 'refusal=qa-verdict-human-needed' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-human-needed: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null | cut -c1-200)"
  case "$out" in *AC1*) : ;; *) cf "the refusal does not name AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  case "$out" in *"ask.sh"*) : ;; *) cf "the refusal's Next does not name the question route (ask.sh): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  # The pointer to the tokens names the section of qa.md that explains them, and that section exists.
  case "$out" in *"qa.md § Definition of Pass vs Fail"*) : ;; *) cf "the refusal does not point at qa.md § Definition of Pass vs Fail: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  [ ! -f "$REAL_REPO_ROOT/.claude/roles/qa.md" ] || grep -qx '## Definition of Pass vs Fail' "$REAL_REPO_ROOT/.claude/roles/qa.md" || cf "qa.md has no '## Definition of Pass vs Fail' heading, so the refusals point nowhere"
  grep -q 'refusal=qa-verdict-token-invalid' "$SB_TMP/rec"/*.tsv 2>/dev/null && cf "the row is still read as an invalid token, not as the HUMAN_NEEDED it is"
  finish "finish-pr.sh refuses a landing whose QA Verdict table has a HUMAN_NEEDED row, naming the row and the question route, with refusal=qa-verdict-human-needed and not qa-verdict-token-invalid, and merges nothing"
  teardown
}

# =============================================================================
# CASE — THE MOVER KNOWS THE TOKEN: qa_complete/ REFUSES IT WITH ITS OWN ID, blocked/ CARRIES THE CARD
# =============================================================================
case_move_issue_human_needed_row_refuses_qa_complete_and_blocked_carries_it() {
  cf_reset
  make_sandbox
  local ida="$SB_PREFIX-682" idb="$SB_PREFIX-683" out rc
  seed_issue dev_complete "$ida" direct chore "A direct-to-trunk card with a HUMAN_NEEDED row" "n/a"
  _hn_plant "$SB_WORK/progress/dev_complete/$ida-direct.md"
  seed_issue dev_complete "$idb" parked chore "The same card parked for the answer" "n/a"
  _hn_plant "$SB_WORK/progress/dev_complete/$idb-parked.md"
  publish_sandbox
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$ida" qa_complete --role QA --note "Review" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) move-issue.sh qa_complete over a HUMAN_NEEDED row exited 0"
  origin_has_path "progress/qa_complete/$ida-direct.md" && cf "(a) the card reached qa_complete/ carrying an open question"
  grep -q 'refusal=qa-verdict-human-needed' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-human-needed: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200)"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$idb" blocked --role QA --note "Waiting for the principal's answer to the AC1 question" 2>&1 )"; rc=$?
  grep -q 'refusal=qa-verdict-' "$SB_TMP/rec-b"/*.tsv 2>/dev/null && cf "(b) a move to blocked/ was refused by the verdict check: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null | cut -c1-200)"
  [ "$rc" -eq 0 ] || cf "(b) the move to blocked/ exited $rc: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)"
  origin_has_path "progress/blocked/$idb-parked.md" || cf "(b) the card is not in blocked/"
  finish "move-issue.sh refuses a move to qa_complete/ over a HUMAN_NEEDED row with refusal=qa-verdict-human-needed, and a move to blocked/ carries the card without a verdict refusal"
  teardown
}

# =============================================================================
# CASE — A SLICE'S qa_complete MOVE REFUSES THE TOKEN TOO (subtask.sh)
# =============================================================================
case_subtask_qa_verdict_human_needed_refuses() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh move <id> qa_complete refuses a slice with a HUMAN_NEEDED row" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local p="$SB_PREFIX-684" f out rc
  _seed_parent "$p"
  f="$(_seed_subtask "$p" s1 dev_complete ask "A slice whose AC cannot be verified")"
  _hn_plant "$f"
  publish_sandbox
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "a slice with a HUMAN_NEEDED row — subtask.sh move exited 0"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-ask.md" && cf "the slice advanced despite the open question"
  grep -q 'refusal=qa-verdict-human-needed' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-human-needed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  finish "subtask.sh move <id> qa_complete refuses a slice whose verdict table has a HUMAN_NEEDED row, with refusal=qa-verdict-human-needed"
  teardown
}

# =============================================================================
# CASE — read-verdict.sh PRINTS THE ROW AND THE GATE'S REFUSAL FOR IT
# =============================================================================
case_read_verdict_prints_a_human_needed_row_and_the_refusal() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-685" out rc
  seed_issue qa_complete "$id" asked chore "A card whose AC1 awaits a human" "n/a"
  _hn_plant "$SB_WORK/progress/qa_complete/$id-asked.md"
  publish_sandbox
  [ -x "$SB_WORK/scripts/read-verdict.sh" ] || { cf "scripts/read-verdict.sh does not exist or is not executable"; finish "read-verdict.sh prints a HUMAN_NEEDED row"; teardown; return; }
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "exit $rc, want 0 — a HUMAN_NEEDED row is printed, not refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -E '^ +AC1 +HUMAN_NEEDED$' >/dev/null || cf "no AC1 HUMAN_NEEDED row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  case "$out" in *"would REFUSE"*"qa-verdict-human-needed"*) : ;; *) cf "no would-REFUSE line naming qa-verdict-human-needed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"Next:"*"ask.sh"*) : ;; *) cf "read-verdict.sh does not print the refusal's Next (the human's route, ask.sh) for a HUMAN_NEEDED row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  # (w1) a row citing no question says so and names the route; (w2) a parked card whose row cites its ask.sh file names that file
  case "$out" in *"waiting on a human: AC1 cites no question"*"ask.sh"*) : ;; *) cf "(w1) a HUMAN_NEEDED row citing no question printed no 'waiting on a human:' line naming the route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  local idq="$SB_PREFIX-686" q="dev/questions/20261219T120000Z-qa-ask.md" sha
  mkdir -p "$SB_WORK/dev/questions"; printf '# Question\n\nDoes AC1 hold on the owner'"'"'s phone?\n' > "$SB_WORK/$q"
  sha="$(git -C "$SB_WORK" hash-object "$SB_WORK/$q")"
  seed_issue blocked "$idq" device chore "A card parked for an owner's device check" "n/a"
  HN_PTR="$q $sha" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | HUMAN_NEEDED | artifact | $ENV{HN_PTR} |/' "$SB_WORK/progress/blocked/$idq-device.md"
  grep -qF "| AC1 | HUMAN_NEEDED | artifact | $q $sha |" "$SB_WORK/progress/blocked/$idq-device.md" || _fixture_die "human-needed.sh: the artifact HUMAN_NEEDED row was not planted"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -m "[QA] park $idq on its question" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idq" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(w2) exit $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"would REFUSE"*) : ;; *) cf "(w2) no would-REFUSE line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"waiting on a human: $q (AC1)"*) : ;; *) cf "(w2) the parked card's HUMAN_NEEDED row did not name its question: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "read-verdict.sh prints a HUMAN_NEEDED row and the gate's would-REFUSE line naming qa-verdict-human-needed, and a 'waiting on a human:' line naming the question the row cites, or that it cites none"
  teardown
}
