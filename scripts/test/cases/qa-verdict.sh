# KIT-CLASS: MIXED — self-test harness, the '## QA Verdict' landing precondition. See
# process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/qa-verdict.sh — sourced by scripts/test/run.sh, never run on its own.
# finish-pr.sh refuses a PASS landing whose card carries no '## QA Verdict' table, a row with no
# usable evidence, a row whose own verdict is FAIL_AC/FAIL_REGRESSION, a table whose AC ids do not
# match the card's own AC checklist one for one, or no filled 'shadow-check' row.
# =============================================================================

# =============================================================================
# CASE — NO '## QA Verdict' HEADING AT ALL REFUSES, NAMED, WITH A COUNTABLE RECORD.
# RED FIRST: fails on any finish-pr.sh that does not look for the table.
# =============================================================================
case_finish_pr_qa_verdict_missing_table_refuses() {
  cf_reset
  make_sandbox

  local id="$SB_PREFIX-651"
  seed_issue dev_complete "$id" notable chore "No QA Verdict table" "feature/$id-work"
  local f="$SB_WORK/progress/dev_complete/$id-notable.md"
  perl -0pi -e 's/## QA Verdict\n.*?\n\n(?=## Activity)//s' "$f"
  grep -qE '^## QA Verdict' "$f" \
    && _fixture_die "case_finish_pr_qa_verdict_missing_table_refuses: the '## QA Verdict' heading survived the strip"
  publish_sandbox
  seed_branch "$id" work CHANGE651.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "no '## QA Verdict' table — finish-pr.sh exited 0"
  case "$out" in *"QA Verdict"*) : ;; *) cf "the refusal does not name 'QA Verdict': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE651.txt" && cf "the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-notable.md" && cf "the card advanced despite the refusal"
  grep -q 'refusal=qa-verdict-missing' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-missing: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a landing whose card has no '## QA Verdict' table, before the merge, with a countable refusal=qa-verdict-missing record"
  teardown
}

# =============================================================================
# CASE — A ROW WITH NO USABLE EVIDENCE (bad kind, or an empty/placeholder pointer) REFUSES.
# =============================================================================
case_finish_pr_qa_verdict_evidence_missing_refuses() {
  cf_reset
  make_sandbox

  # (a) evidence kind outside the closed list.
  local ida="$SB_PREFIX-652"
  seed_issue dev_complete "$ida" badkind chore "Bad evidence kind" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-badkind.md"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | prose | it looked fine |/' "$fa"
  grep -qF '| AC1 | PASS | prose | it looked fine |' "$fa" \
    || _fixture_die "case_finish_pr_qa_verdict_evidence_missing_refuses: (a) the bad-kind row was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE652A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) evidence kind 'prose' — finish-pr.sh exited 0"
  case "$out" in *AC1*) : ;; *) cf "(a) the refusal does not name AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE652A.txt" && cf "(a) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-evidence-missing: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"

  # (b) pointer is the template's own placeholder text.
  local idb="$SB_PREFIX-653"
  seed_issue dev_complete "$idb" placeholder chore "Placeholder pointer" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-placeholder.md"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | test | <placeholder> |/' "$fb"
  grep -qF '| AC1 | PASS | test | <placeholder> |' "$fb" \
    || _fixture_die "case_finish_pr_qa_verdict_evidence_missing_refuses: (b) the placeholder row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE652B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) placeholder evidence pointer — finish-pr.sh exited 0"
  origin_has_path "CHANGE652B.txt" && cf "(b) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries refusal=qa-verdict-evidence-missing: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a landing whose QA Verdict table has a row with no usable evidence — an evidence kind outside test|file:line|gate-diff|fixture-diff|artifact, or an empty/placeholder pointer — naming the row, with a refusal=qa-verdict-evidence-missing record"
  teardown
}

# =============================================================================
# CASE — ONE REFUSAL NAMES EVERY ROW CLASS THE TABLE BREAKS.
# kit_qa_verdict_check read the whole table and then refused class by class, each kit_refuse exiting, so a table with three defects
# took three refusals, and three trunk commits, to learn of them. The row classes are now collected and refused once (lib/refuse.sh
# § COLLECTING SEVERAL REFUSALS INTO ONE), with the first class's id on the record.
#   (a) three defects (no usable evidence, a self-pointer, a pointer with no quote) beside a good row: one refusal, exit 1, a head line
#       naming the three ids in the gate's order, each class's own Error line, ONE record, refusal=qa-verdict-evidence-missing
#       (red before: the first class alone);
#   (b) one defect: no head line, its Error line first, one record (the output one class has always had);
#   (c) no table: qa-verdict-missing at once, alone;
#   (d) a broken cell check beside a row with no usable evidence: qa-verdict-cell-check-broken at once, alone (red before: the
#       evidence refusal came first);
#   (e) the landing: finish-pr.sh refuses the three-defect card once, naming all three, and merges nothing (red before);
#   (f) the pre-commit hook, given a hand move of that card into qa_complete/, prints every class's reason and none of the
#       library's Next: lines, which it replaces with its own (red on the hook that kept only what came before the first Next:);
#   (g) read-verdict.sh, on a card whose first class is HUMAN_NEEDED and whose second is a missing shadow-check row, prints the
#       head line, both classes' Error lines and the HUMAN_NEEDED Next, and not the second class's Next (red on the reader that
#       printed from the first Next: to the end);
#   (h) move-issue.sh <id> qa_complete on a direct-to-trunk card with the three defects: refused once, naming all three, one record,
#       the card still in dev_complete/;
#   (i) read-verdict.sh's deferred-landing note, on dev_complete/ cards whose first class is qa-verdict-pointer-unresolved: withheld
#       beside a missing quote (a real defect), given beside a quote not found (both deferred, their lines on the card's branch);
#   (j) a refuse.sh with no kit_refuse_flush: the collected table fails closed (exit 1, a plain Error), never returns 0;
#   (k) kit_refuse_flush prints its head as text, a % in it as itself; (l) a call that refuses at once removes the collector's file.
# =============================================================================
case_one_refusal_names_every_row_class_the_qa_verdict_table_breaks() {
  cf_reset
  local L="kit_qa_verdict_check names every row class a table breaks in one refusal, with the first class's id on its one record, prints one class exactly as before, still refuses a missing table and a broken cell check at once, the landing, the mover and the hook refuse a three-defect card once naming all three, read-verdict.sh reads the longer refusal, and the collector fails closed and cleans up"
  make_sandbox
  local id="$SB_PREFIX-731" idg="$SB_PREFIX-733" idm="$SB_PREFIX-734" idr="$SB_PREFIX-735" idd="$SB_PREFIX-736"
  local card="$SB_TMP/card.md" one="$SB_TMP/one.md" none="$SB_TMP/none.md" n=0 out rc f head0 x
  seed_issue dev_complete "$id" three chore "Three defects in one table" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-three.md"
  seed_issue dev_complete "$idm" direct chore "Three defects in one table"
  seed_issue dev_complete "$idr" real chore "A deferred pointer beside a real defect" "feature/$idr-work"
  seed_issue dev_complete "$idd" deferred chore "Two deferred pointers" "feature/$idd-work"
  # (i)'s plants: AC2 a pointer past the end of the trunk's file (unresolved, the first class), AC3 a missing quote (real) or a quote not on the trunk's line
  # (deferred). Each card's branch holds the lines cited.
  for x in "$idr-real|| AC3 | PASS | test | ARCHIVE.md:1 |" "$idd-deferred|| AC3 | PASS | test | ARCHIVE.md:1 \"this text is on the branch alone\" |"; do
    KIT_R="${x#*|}" perl -0pi -e 's/(- \[ \] AC1 — [^\n]*\n)/$1- [ ] AC2 — the second behaviour holds.\n- [ ] AC3 — the third behaviour holds.\n/; s/^(\| AC1 \| PASS \| test \|[^\n]*\|)$/$1\n| AC2 | PASS | test | ARCHIVE.md:999 "a line past the end of the file" |\n$ENV{KIT_R}/m' "$SB_WORK/progress/dev_complete/${x%%|*}.md"
    grep -qF '| AC2 | PASS | test | ARCHIVE.md:999' "$SB_WORK/progress/dev_complete/${x%%|*}.md" || _fixture_die "${FUNCNAME[0]}: (i)'s rows were not planted in ${x%%|*}"
  done
  seed_issue qa_complete "$idg" asked chore "A question to a human, and no shadow-check row" "n/a"
  perl -0pi -e 's/^(\| AC1 \| )PASS( \| test \|[^\n]*\|)$/${1}HUMAN_NEEDED${2}/m; s/^\| shadow-check \|[^\n]*\n//m' "$SB_WORK/progress/qa_complete/$idg-asked.md"
  grep -qF '| AC1 | HUMAN_NEEDED |' "$SB_WORK/progress/qa_complete/$idg-asked.md" && ! grep -q '^| shadow-check |' "$SB_WORK/progress/qa_complete/$idg-asked.md" \
    || _fixture_die "${FUNCNAME[0]}: the HUMAN_NEEDED card was not planted"
  publish_sandbox
  for x in "$idr" "$idd"; do
    git -C "$SB_WORK" checkout -q -b "feature/$x-work" "$SB_TRUNK" >/dev/null 2>&1
    awk 'NR == 1 { print $0 " this text is on the branch alone"; next } { print } END { for (i = NR + 1; i < 999; i++) print "pad " i; print "a line past the end of the file" }' "$SB_WORK/ARCHIVE.md" > "$SB_TMP/archive"
    cat "$SB_TMP/archive" > "$SB_WORK/ARCHIVE.md"; echo "a real change" > "$SB_WORK/CHANGE-$x.txt"; git -C "$SB_WORK" add ARCHIVE.md "CHANGE-$x.txt"
    sbcommit -q -m "[Dev] $x: the change and the lines its rows cite" >/dev/null 2>&1 && [ "$(git -C "$SB_WORK" show "HEAD:ARCHIVE.md" | sed -n 999p)" = "a line past the end of the file" ] || _fixture_die "${FUNCNAME[0]}: (i)'s branch of $x was not made"
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  done
  _qvc_gate() {   # <card file> — the gate on it at HEAD; out, rc, and the records in $SB_TMP/qvc-rec-<n>
    n=$((n + 1))
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/qvc-rec-$n" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$1" "$id" "$SB_WORK" HEAD 2>&1 )"; rc=$?
  }
  _qvc_records() { cat "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null | grep -c 'refusal=' || true; }
  _qvc_plant3() {   # <card file> [<its path in the repo>] — AC1 no usable evidence, AC2 the card itself, AC3 a pointer with no quote, AC4 a good row
    perl -0pi -e 's/(- \[ \] AC1 — [^\n]*\n)/$1- [ ] AC2 — the second behaviour holds.\n- [ ] AC3 — the third behaviour holds.\n- [ ] AC4 — the fourth behaviour holds.\n/' "$1"
    KIT_P="${2:-progress/dev_complete/$id-three.md}" perl -0pi -e 's/^\| AC1 \| PASS \| test \| (ARCHIVE[^\n]*) \|$/| AC1 | PASS | prose | it looked fine |\n| AC2 | PASS | file:line | $ENV{KIT_P}:4 "Three defects in one table" |\n| AC3 | PASS | test | ARCHIVE.md:1 |\n| AC4 | PASS | test | $1 |/m' "$1"
    grep -qF '| AC4 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |' "$1" && grep -qF '| AC3 | PASS | test | ARCHIVE.md:1 |' "$1" \
      || _fixture_die "${FUNCNAME[0]}: the three-defect table was not planted"
  }

  # (a) three defects, one refusal
  cp "$f" "$card"; _qvc_plant3 "$card"
  _qvc_gate "$card"
  [ "$rc" -eq 1 ] || cf "(a) three defects: the gate exited $rc, want 1"
  printf '%s\n' "$out" | grep -xF "Error: $id's QA Verdict table has 3 problems: qa-verdict-evidence-missing, qa-verdict-self-pointer, qa-verdict-quote-missing." >/dev/null \
    || cf "(a) no head line naming the three classes in the gate's order: $(printf '%s' "$out" | grep -F 'Error:' | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"has row(s) with no usable evidence"*) : ;; *) cf "(a) the evidence class's own Error line is not printed" ;; esac
  case "$out" in *"whose evidence pointer is the card itself"*) : ;; *) cf "(a) the self-pointer class's own Error line is not printed" ;; esac
  case "$out" in *"with a pointer that has no quote of its own"*) : ;; *) cf "(a) the quote-missing class's own Error line is not printed" ;; esac
  [ "$(_qvc_records)" = 1 ] || cf "(a) three defects left $(_qvc_records) refusal record(s), want one"
  grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null || cf "(a) the record is not refusal=qa-verdict-evidence-missing, the first class: $(cat "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null | tr '\n' '|')"

  # (b) one defect: exactly as before. AC1 stays a good row: a table whose only row is prose also has no observed row
  # (qa-verdict-no-observed), which is a second class and is now named with the first.
  cp "$f" "$one"
  perl -0pi -e 's/(- \[ \] AC1 — [^\n]*\n)/$1- [ ] AC2 — the second behaviour holds.\n/; s/^(\| AC1 \| PASS \| test \|[^\n]*\|)$/$1\n| AC2 | PASS | prose | it looked fine |/m' "$one"
  grep -qF '| AC2 | PASS | prose | it looked fine |' "$one" || _fixture_die "${FUNCNAME[0]}: the one-defect row was not planted"
  _qvc_gate "$one"
  [ "$rc" -eq 1 ] || cf "(b) one defect: the gate exited $rc, want 1"
  case "$out" in *"problems:"*) cf "(b) one defect printed a head line: $(printf '%s' "$out" | head -1)" ;; esac
  [ "$(printf '%s\n' "$out" | head -1)" = "Error: $id's QA Verdict table has row(s) with no usable evidence: AC2 (evidence kind 'prose')" ] || cf "(b) one defect: the first line is not the class's own Error line: $(printf '%s' "$out" | head -1)"
  [ "$(_qvc_records)" = 1 ] && grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null || cf "(b) one defect: not one refusal=qa-verdict-evidence-missing record"

  # (c) no table: at once, alone
  cp "$f" "$none"; perl -0pi -e 's/## QA Verdict\n.*?(?=\n## Activity)//s' "$none"
  grep -q '^## QA Verdict' "$none" && _fixture_die "${FUNCNAME[0]}: the table was not removed"
  _qvc_gate "$none"
  [ "$rc" -eq 1 ] || cf "(c) no table: the gate exited $rc, want 1"
  case "$out" in *"problems:"*) cf "(c) no table printed a head line" ;; esac
  [ "$(_qvc_records)" = 1 ] && grep -q 'refusal=qa-verdict-missing' "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null || cf "(c) no table: not one refusal=qa-verdict-missing record"

  # (g) read-verdict.sh: HUMAN_NEEDED first, a missing shadow-check row second
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idg" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(g) read-verdict.sh exited $rc, want 0"
  case "$out" in *"would REFUSE"*"qa-verdict-human-needed"*) : ;; *) cf "(g) no would-REFUSE line naming qa-verdict-human-needed, the first class: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"has 2 problems: qa-verdict-human-needed, qa-verdict-shadow-missing."*) : ;; *) cf "(g) the head line naming both classes is not printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"Next: the principal answers the question"*) : ;; *) cf "(g) the HUMAN_NEEDED Next is not printed" ;; esac
  case "$out" in *"Error: $idg's QA Verdict table has HUMAN_NEEDED row(s)"*"Error: $idg's QA Verdict table has no filled 'shadow-check' row."*) : ;; *) cf "(g) the two classes' Error lines are not both printed, in order: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"fill the shadow-check row"*) cf "(g) the second class's Next rides under the HUMAN_NEEDED Next: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)" ;; esac

  # (i) the deferred-landing note: withheld beside a real defect, given when every class is a deferred one
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idr" 2>&1 )"; rc=$?
  case "$out" in *"has 2 problems: qa-verdict-pointer-unresolved, qa-verdict-quote-missing."*) : ;; *) cf "(i) the real-defect card is not refused for an unresolved pointer and a missing quote: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"expected until the landing merges"*) cf "(i) the deferred-landing note is given beside a missing quote, a real defect" ;; esac
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idd" 2>&1 )"; rc=$?
  case "$out" in *"has 2 problems: qa-verdict-pointer-unresolved, qa-verdict-quote-not-found."*) : ;; *) cf "(i) the deferred card is not refused for an unresolved pointer and a quote not found: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"expected until the landing merges"*) : ;; *) cf "(i) the deferred-landing note is withheld when both classes are deferred ones and the branch holds the lines" ;; esac

  # (h) move-issue.sh qa_complete on a direct-to-trunk card with the three defects
  _qvc_plant3 "$SB_WORK/progress/dev_complete/$idm-direct.md" "progress/dev_complete/$idm-direct.md"
  publish_sandbox
  n=$((n + 1))
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/qvc-rec-$n" ./scripts/move-issue.sh "$idm" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(h) move-issue.sh qa_complete moved a card with three verdict-table defects"
  case "$out" in *"Error: $idm's QA Verdict table has 3 problems: qa-verdict-evidence-missing, qa-verdict-self-pointer, qa-verdict-quote-missing."*) : ;; *) cf "(h) the mover's refusal does not name the three classes: $(printf '%s' "$out" | grep -F 'Error:' | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$(_qvc_records)" = 1 ] && grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null || cf "(h) not one refusal=qa-verdict-evidence-missing record: $(cat "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null | tr '\n' '|')"
  origin_has_path "progress/dev_complete/$idm-direct.md" || cf "(h) the card left dev_complete/ during the refusal"

  # (j) a refuse.sh with no kit_refuse_flush (mixed libraries): the three-defect table fails closed, never returns 0
  n=$((n + 1))
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/qvc-rec-$n" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; unset -f kit_refuse_flush; kit_qa_verdict_check "$@"; echo "RETURNED $?"' _ "$card" "$id" "$SB_WORK" HEAD 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(j) with no kit_refuse_flush the check exited $rc, want 1"
  case "$out" in *"RETURNED"*) cf "(j) with no kit_refuse_flush the check returned: $(printf '%s' "$out" | tail -2 | tr '\n' '|')" ;; esac
  case "$out" in *"has no kit_refuse_flush to say why"*) : ;; *) cf "(j) the fail-closed message is not printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  # (k) the head is text: a % in it prints as itself; (l) a call that does not collect removes the collector's file
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; kit_progress() { :; }; c="$(mktemp)"; printf "R 1 rule-a\nM Error: a\nR 1 rule-b\nM Error: b\n" > "$c"; kit_refuse_flush "$c" "Error: X%sY%d has <n> problems: <rule ids>."' 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] && [ "$(printf '%s\n' "$out" | head -1)" = "Error: X%sY%d has 2 problems: rule-a, rule-b." ] || cf "(k) the head line is not printed as text (exit $rc): $(printf '%s' "$out" | head -1)"
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; kit_progress() { :; }; _KIT_REFUSE_COLLECT="$(mktemp)"; printf "%s\n" "$_KIT_REFUSE_COLLECT"; r=kit_refuse; "$r" 1 rule-a "Error: no route named"' 2>&1 )"; rc=$?   # the helper by a variable: not a refusal of the kit's, for the censuses that read call sites
  x="$(printf '%s\n' "$out" | head -1)"
  [ "$rc" -eq 1 ] || cf "(l) a call with no Next: under a collector exited $rc, want 1 (it refuses at once)"
  [ -n "$x" ] && [ ! -e "$x" ] || cf "(l) a call that refused at once left the collector's file $x"

  # (e) the landing: the three defects on the card itself
  _qvc_plant3 "$f"
  publish_sandbox

  # (f) the pre-commit hook: a hand move of that card into qa_complete/
  head0="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" mv "progress/dev_complete/$id-three.md" progress/qa_complete/
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[QA] $id → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(f) a hand move of a three-defect card into qa_complete/ committed"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] || cf "(f) HEAD moved despite the refusal"
  case "$out" in *"has 3 problems: qa-verdict-evidence-missing, qa-verdict-self-pointer, qa-verdict-quote-missing."*) : ;; *) cf "(f) the hook's refusal does not carry the head line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"has row(s) with no usable evidence"*) : ;; *) cf "(f) the hook does not print the evidence class's reason" ;; esac
  case "$out" in *"whose evidence pointer is the card itself"*) : ;; *) cf "(f) the hook does not print the self-pointer class's reason" ;; esac
  case "$out" in *"with a pointer that has no quote of its own"*) : ;; *) cf "(f) the hook does not print the quote-missing class's reason" ;; esac
  case "$out" in *"re-walk the row(s) named above"*|*"cite the content the AC is about"*) cf "(f) a library Next: line rides in the hook's reason" ;; esac
  git -C "$SB_WORK" reset -q --hard HEAD >/dev/null 2>&1
  [ -f "$f" ] || _fixture_die "${FUNCNAME[0]}: (f)'s reset did not put the card back"

  seed_branch "$id" work CHANGE731.txt
  n=$((n + 1))
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/qvc-rec-$n" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e) finish-pr.sh landed a card with three verdict-table defects"
  case "$out" in *"has 3 problems: qa-verdict-evidence-missing, qa-verdict-self-pointer, qa-verdict-quote-missing."*) : ;; *) cf "(e) the landing's refusal does not name the three classes: $(printf '%s' "$out" | grep -F 'Error:' | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$(_qvc_records)" = 1 ] || cf "(e) the landing left $(_qvc_records) refusal record(s), want one"
  origin_has_path "CHANGE731.txt" && cf "(e) the branch was merged before the refusal"

  # (d) a broken cell check beside a row with no usable evidence: at once, alone
  mkdir -p "$SB_WORK/scripts/qa-cell.d/test"
  printf '#!/usr/bin/env bash\necho "BROKEN-CELL cannot look"\nexit 5\n' > "$SB_WORK/scripts/qa-cell.d/test/10-broken.sh"
  chmod +x "$SB_WORK/scripts/qa-cell.d/test/10-broken.sh"
  git -C "$SB_WORK" add scripts/qa-cell.d >/dev/null 2>&1
  sbcommit -qm "[Dev] $id: a broken cell check" >/dev/null 2>&1
  git -C "$SB_WORK" cat-file -e "HEAD:scripts/qa-cell.d/test/10-broken.sh" 2>/dev/null || _fixture_die "${FUNCNAME[0]}: the broken cell check was not committed"
  _qvc_gate "$one"   # AC1 a test row the broken check runs on, AC2 no usable evidence
  [ "$rc" -eq 1 ] || cf "(d) a broken cell check: the gate exited $rc, want 1"
  case "$out" in *"problems:"*|*"no usable evidence"*) cf "(d) a broken cell check was collected with the evidence class, not refused at once: $(printf '%s' "$out" | grep -F 'Error:' | tr '\n' '|' | cut -c1-300)" ;; esac
  [ "$(_qvc_records)" = 1 ] && grep -q 'refusal=qa-verdict-cell-check-broken' "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null || cf "(d) a broken cell check: not one refusal=qa-verdict-cell-check-broken record: $(cat "$SB_TMP/qvc-rec-$n"/*.tsv 2>/dev/null | tr '\n' '|')"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE VERDICT TABLE'S READER COMPARES A TOKEN BY EQUALITY, KEEPS EVERY ROW THAT HOLDS ANYTHING, AND READS ONE TABLE.
# Three ways a table that should refuse passed (the first landed end to end), and one good table refused:
#   (a) a cell reading `FAIL_AC FAIL_REGRESSION` matched the token list as a substring, so it was neither a FAIL row nor a bad token:
#       refused qa-verdict-token-invalid; so is `PASS_AC_CORRECTED FAIL_AC`; and the landing refuses the first (red before: it landed);
#   (b) a FAIL row whose id is `-` was dropped by the reader's first-cell separator filter, and one with an empty id was skipped:
#       both are refused, qa-verdict-fail and qa-verdict-ac-mismatch naming the row(s) with no AC id; a `—` id is one too; at the
#       reader, the dash row is kept and an all-separator, an aligned and an all-blank row are still skipped;
#   (c) a second `## QA Verdict` heading (a FAIL table below another section, which was not read): refused at once and alone,
#       qa-verdict-heading-duplicate, naming both lines, its Next naming the fence case (the first table carries a bad token too,
#       so a collected refusal would print 'problems:' and name it); a heading quoted in a fence counts too; so does a second
#       heading that starts 'QA Verdict' at another level or with more text ('### QA Verdict', '## QA Verdict (re-review)'),
#       and lib/agent-record.sh's section reader reads the exact heading the gate reads, not a '## QA Verdict (draft)' above it;
#   (d) a URL in a gate-diff cell was read as a path:line and refused unresolved: it passes, bare and inside <>, [] or quotes; a
#       file:line row whose only token is a URL is still refused (the control: nothing that needed a pointer loses the need); and a
#       path glued to a URL on either side ('nope.js:99;http://h:1', 'http://h:1;nope.js:99', each one token) is read and
#       refused, not skipped as a URL;
#   (e) the AC-mismatch Next says an id-shaped checklist bullet above the table is an AC id;
#   (f) a table under a later heading is not read: a FAIL one does not refuse a sound card, a PASS one does not stand in for the table.
# =============================================================================
case_the_qa_verdict_reader_compares_a_token_by_equality_keeps_every_row_and_reads_one_table() {
  cf_reset
  local L="kit_qa_verdict_check refuses a verdict cell holding two tokens, a FAIL row with a dash or empty id, and a second QA Verdict heading, passes a URL in a gate-diff cell, reads no table under a later heading, and the landing refuses the two-token cell"
  make_sandbox
  local id="$SB_PREFIX-771" f c="$SB_TMP/qr.md" n=0 out rc
  seed_issue dev_complete "$id" reader chore "A table the reader must read whole" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-reader.md"
  grep -qE '^\| AC1 \| PASS \| test \| ARCHIVE\.md:1 ' "$f" || _fixture_die "${FUNCNAME[0]}: the seeded table's AC1 row is not the test row this case edits"
  publish_sandbox
  _qr_gate() {   # <card file> — the gate on it at HEAD; out, rc, and the records in $SB_TMP/qr-rec-<n>
    n=$((n + 1)); rc=0
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/qr-rec-$n" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$1" "$id" "$SB_WORK" HEAD 2>&1 )" || rc=$?
  }
  _qr_one() { printf '%s' "$out" | tr '\n' '|' | cut -c1-400; }
  _qr_add() {   # <perl substitution> — applied to a fresh copy of the card in $c
    cp "$f" "$c"; perl -0pi -e "$1" "$c"
  }
  local ac2='s/(- \[ \] AC1 — [^\n]*\n)/$1- [ ] AC2 — the second behaviour holds.\n/'

  # control: the seeded table passes as it stands
  cp "$f" "$c"; _qr_gate "$c"
  [ "$rc" -eq 0 ] || _fixture_die "${FUNCNAME[0]}: the seeded table does not pass, so no row below measures its subject: $(_qr_one)"

  # (a) two tokens in the verdict cell
  _qr_add 's/^\| AC1 \| PASS \|/| AC1 | FAIL_AC FAIL_REGRESSION |/m'; grep -qF '| AC1 | FAIL_AC FAIL_REGRESSION |' "$c" || _fixture_die "${FUNCNAME[0]}: (a) not planted"
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(a) a verdict cell reading 'FAIL_AC FAIL_REGRESSION' PASSED the gate"
  case "$out" in *"qa-verdict-token-invalid"*|*"verdict 'FAIL_AC FAIL_REGRESSION'"*) : ;; *) cf "(a) the cell 'FAIL_AC FAIL_REGRESSION' is not refused as a bad token: $(_qr_one)" ;; esac
  _qr_add 's/^\| AC1 \| PASS \|/| AC1 | `PASS_AC_CORRECTED FAIL_AC` |/m'
  _qr_gate "$c"
  case "$out" in *"verdict 'PASS_AC_CORRECTED FAIL_AC'"*) : ;; *) cf "(a) the cell 'PASS_AC_CORRECTED FAIL_AC' is not refused as a bad token (exit $rc): $(_qr_one)" ;; esac

  # (b) a FAIL row with a dash, an empty or an em-dash id, beside the full PASS table
  local row='"condensed index of completed issues"' x
  for x in '-' '' '—'; do
    _qr_add "s/^(\\| AC1 \\| PASS \\|[^\\n]*\\|)\$/\$1\\n| $x | FAIL_REGRESSION | test | ARCHIVE.md:1 $row |/m"
    grep -qF "| $x | FAIL_REGRESSION |" "$c" || _fixture_die "${FUNCNAME[0]}: (b) the row with id '$x' was not planted"
    _qr_gate "$c"
    [ "$rc" -ne 0 ] || cf "(b) a FAIL_REGRESSION row with the id '$x' beside a PASS table PASSED the gate"
    case "$out" in *"has FAIL row(s) on a PASS landing:"*) : ;; *) cf "(b) the FAIL_REGRESSION row with the id '$x' is not refused as a FAIL row: $(_qr_one)" ;; esac
    case "$out" in *"row(s) with no AC id"*) : ;; *) cf "(b) the mismatch refusal does not name the row with the id '$x' as one with no AC id: $(_qr_one)" ;; esac
  done
  # at the reader: the dash row is kept; an all-separator, an aligned and an all-blank row are skipped, and so is the header
  printf '%s\n' '# a card' '' '## QA Verdict' '' '| AC id | verdict | evidence kind | evidence pointer |' '|---|---|---|---|' '|:---|:---:|---:|---|' \
    '| AC1 | PASS | test | `x` |' '| - | FAIL_AC | test | `y` |' '|  |  |  |  |' '| shadow-check | — | — | `z` |' '' '## Next' > "$c"
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_rows "$1"' _ "$c" 2>&1 )"
  [ "$(printf '%s\n' "$out" | grep -c . || true)" = 3 ] || cf "(b) the reader did not return exactly the three data rows (AC1, the dash row, shadow-check): $(_qr_one)"
  case "$out" in *'| - | FAIL_AC |'*) : ;; *) cf "(b) the reader dropped the row whose id is '-': $(_qr_one)" ;; esac

  # (c) a second QA Verdict heading, a FAIL table below another section; the first table's AC1 carries a bad token, which a
  #     refusal at once never reaches
  _qr_add 's/^\| AC1 \| PASS \|/| AC1 | PASS PASS |/m'; grep -qF '| AC1 | PASS PASS |' "$c" || _fixture_die "${FUNCNAME[0]}: (c) the bad token was not planted"
  printf '%s\n' '' '## QA Verdict' '' '| AC id | verdict | evidence kind | evidence pointer |' '|---|---|---|---|' \
    "| AC1 | FAIL_AC | test | ARCHIVE.md:1 $row |" '| shadow-check | — | — | `assertions removed: none` |' >> "$c"
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(c) a card with a second '## QA Verdict' table holding a FAIL row PASSED the gate"
  case "$out" in *"problems:"*|*"verdict 'PASS PASS'"*) cf "(c) the second heading was collected with other classes, not refused at once and alone: $(_qr_one)" ;; esac
  [ "$(cat "$SB_TMP/qr-rec-$n"/*.tsv 2>/dev/null | grep -c 'refusal=qa-verdict-heading-duplicate' || true)" = 1 ] || cf "(c) not one refusal=qa-verdict-heading-duplicate record: $(cat "$SB_TMP/qr-rec-$n"/*.tsv 2>/dev/null | tr '\n' '|')"
  case "$out" in *"fence"*"## "*) : ;; *) cf "(c) the refusal's Next does not name a heading quoted inside a fence: $(_qr_one)" ;; esac
  cp "$f" "$c"; printf '%s\n' '' '```' '## QA Verdict' '```' >> "$c"
  _qr_gate "$c"
  [ "$(cat "$SB_TMP/qr-rec-$n"/*.tsv 2>/dev/null | grep -c 'refusal=qa-verdict-heading-duplicate' || true)" = 1 ] || cf "(c) a heading quoted inside a fence is not counted (exit $rc): $(_qr_one)"
  local hv
  for hv in '### QA Verdict' '## QA Verdict (re-review)'; do
    cp "$f" "$c"; printf '%s\n' '' "$hv" '' '| AC id | verdict | evidence kind | evidence pointer |' '|---|---|---|---|' \
      "| AC1 | FAIL_AC | test | ARCHIVE.md:1 $row |" >> "$c"
    _qr_gate "$c"
    [ "$rc" -ne 0 ] || cf "(c) a second table under '$hv' holding a FAIL row PASSED the gate"
    [ "$(cat "$SB_TMP/qr-rec-$n"/*.tsv 2>/dev/null | grep -c 'refusal=qa-verdict-heading-duplicate' || true)" = 1 ] || cf "(c) a second heading '$hv' is not refused qa-verdict-heading-duplicate (exit $rc): $(_qr_one)"
  done
  # the agent check's section reader: a '## QA Verdict (draft)' above the table is no section, as the gate reads it
  cp "$f" "$SB_TMP/qr-keep.md"
  perl -0pi -e 's/^## QA Verdict[ \t]*\n/## QA Verdict (draft)\n\nnot the table\n\n## QA Verdict\n/m' "$f"
  grep -qF '## QA Verdict (draft)' "$f" || _fixture_die "${FUNCNAME[0]}: (c) the draft heading was not planted"
  git -C "$SB_WORK" add -A progress >/dev/null 2>&1; sbcommit -m "a draft heading" --quiet >/dev/null 2>&1
  out="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh; . scripts/lib/agent-record.sh; _kit_agent_verdict_section "$1" HEAD "$2" progress' _ "$SB_WORK" "$id" 2>&1 )"
  case "$out" in "## QA Verdict"$'\n'*) : ;; *) cf "(c) the agent check's section reader does not start at the exact '## QA Verdict' heading: $(_qr_one)" ;; esac
  case "$out" in *"(draft)"*|*"not the table"*) cf "(c) the agent check's section reader took '## QA Verdict (draft)' for the section: $(_qr_one)" ;; esac
  git -C "$SB_WORK" reset -q --hard HEAD~1 >/dev/null 2>&1; cmp -s "$f" "$SB_TMP/qr-keep.md" || _fixture_die "${FUNCNAME[0]}: (c) the card was not restored after the draft-heading row"

  # (d) a URL in a gate-diff cell passes; a file:line row whose only token is a URL is still refused
  _qr_add "$ac2"'; s/^(\| AC1 \| PASS \|[^\n]*\|)$/$1\n| AC2 | PASS | gate-diff | curl http:\/\/localhost:3000\/health returned 200 |/m'
  grep -qF '| AC2 | PASS | gate-diff | curl http://localhost:3000/health returned 200 |' "$c" || _fixture_die "${FUNCNAME[0]}: (d) not planted"
  _qr_gate "$c"
  [ "$rc" -eq 0 ] || cf "(d) a gate-diff row whose evidence holds a URL was refused: $(_qr_one)"
  _qr_add "$ac2"'; s/^(\| AC1 \| PASS \|[^\n]*\|)$/$1\n| AC2 | PASS | file:line | http:\/\/localhost:3000 "condensed index" |/m'
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(d) control: a file:line row whose only token is a URL PASSED the gate"
  _qr_add "$ac2"'; s/^(\| AC1 \| PASS \|[^\n]*\|)$/$1\n| AC2 | PASS | gate-diff | <http:\/\/localhost:3000\/health>, [http:\/\/localhost:3000] and \x27http:\/\/localhost:3000\x27 returned 200 |/m'
  grep -qF "| AC2 | PASS | gate-diff | <http://localhost:3000/health>, [http://localhost:3000] and 'http://localhost:3000' returned 200 |" "$c" || _fixture_die "${FUNCNAME[0]}: (d) the bracketed URLs were not planted"
  _qr_gate "$c"
  [ "$rc" -eq 0 ] || cf "(d) a gate-diff row whose URLs sit inside <>, [] or quotes was refused: $(_qr_one)"
  _qr_add "$ac2"'; s/^(\| AC1 \| PASS \|[^\n]*\|)$/$1\n| AC2 | PASS | gate-diff | nope.js:99;http:\/\/localhost:3000 |/m'
  grep -qF '| AC2 | PASS | gate-diff | nope.js:99;http://localhost:3000 |' "$c" || _fixture_die "${FUNCNAME[0]}: (d) the glued cell was not planted"
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(d) a path glued to a URL ('nope.js:99;http://localhost:3000') PASSED the gate: its pointer was skipped as a URL"
  _qr_add "$ac2"'; s/^(\| AC1 \| PASS \|[^\n]*\|)$/$1\n| AC2 | PASS | gate-diff | http:\/\/localhost:3000;nope.js:99 |/m'
  grep -qF '| AC2 | PASS | gate-diff | http://localhost:3000;nope.js:99 |' "$c" || _fixture_die "${FUNCNAME[0]}: (d) the URL-first glued cell was not planted"
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(d) a URL glued to a path ('http://localhost:3000;nope.js:99') PASSED the gate: its pointer was skipped as a URL"

  # (e) a plan checklist above the table: refused, and the Next says why
  _qr_add 's/(## QA Verdict\n)/## Spec \/ Plan\n\n- [ ] Tests: add unit tests\n\n$1/'
  _qr_gate "$c"
  case "$out" in *"Missing from the table: Tests"*) : ;; *) cf "(e) the plan checklist bullet is not read as the AC id 'Tests' (exit $rc): $(_qr_one)" ;; esac
  case "$out" in *"below the table"*) : ;; *) cf "(e) the mismatch Next does not say an id-shaped checklist bullet above the table is an AC id: $(_qr_one)" ;; esac

  # (f) a table below a later heading is no part of the verdict: a FAIL one there does not refuse a sound card, and a PASS one there does
  #     not stand in for the missing table
  local old=('' '## An older round' '' '| AC id | verdict | evidence kind | evidence pointer |' '|---|---|---|---|')
  cp "$f" "$c"; printf '%s\n' "${old[@]}" "| AC1 | FAIL_AC | test | ARCHIVE.md:1 $row |" >> "$c"
  _qr_gate "$c"
  [ "$rc" -eq 0 ] || cf "(f) a FAIL table under a later heading refused a card whose own table passes: $(_qr_one)"
  _qr_add 's/^## QA Verdict\n/## QA Verdict\n\nNot walked yet.\n\n## An older round\n/m'; grep -qF 'Not walked yet.' "$c" || _fixture_die "${FUNCNAME[0]}: (f) the table was not moved below a later heading"
  _qr_gate "$c"
  [ "$rc" -ne 0 ] || cf "(f) a card whose only table stands under a later heading PASSED the gate"
  case "$out" in *"Missing from the table: AC1"*) : ;; *) cf "(f) the refusal does not say that the verdict has no row for AC1: $(_qr_one)" ;; esac

  # (a) end to end: the landing refuses the two-token cell and merges nothing
  perl -0pi -e 's/^\| AC1 \| PASS \|/| AC1 | FAIL_AC FAIL_REGRESSION |/m' "$f"
  publish_sandbox
  seed_branch "$id" work CHANGE771.txt
  rc=0; out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/qr-rec-land" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) finish-pr.sh landed a card whose only AC row reads 'FAIL_AC FAIL_REGRESSION'"
  grep -q 'refusal=qa-verdict-token-invalid' "$SB_TMP/qr-rec-land"/*.tsv 2>/dev/null || cf "(a) the landing did not refuse the two-token cell as qa-verdict-token-invalid (exit $rc): $(_qr_one)"
  origin_has_path "CHANGE771.txt" && cf "(a) the branch was merged"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A ROW THAT FOUND A MISMATCH (FAIL_AC, WITH REAL EVIDENCE) BUT THE
# CARD STILL SHIPS AS AN OVERALL PASS. This is the card's motivating case: an evidence-present
# check alone lets it through, so finish-pr.sh must also refuse on the row's OWN verdict.
# =============================================================================
case_finish_pr_qa_verdict_fail_row_on_pass_refuses() {
  cf_reset
  make_sandbox

  local id="$SB_PREFIX-654"
  seed_issue dev_complete "$id" mismatch chore "A FAIL row that still shipped PASS" "feature/$id-work"
  local f="$SB_WORK/progress/dev_complete/$id-mismatch.md"
  # Verdict FAIL_AC, but the pointer itself still resolves with a real quote — isolates the row's
  # OWN-verdict check (qa-verdict-fail) from the pointer/quote checks items 1-2 added.
  perl -i -pe 's/^(\| AC1 \| )PASS( \| test \|.*\|)$/${1}FAIL_AC${2}/' "$f"
  grep -qF 'FAIL_AC' "$f" \
    || _fixture_die "case_finish_pr_qa_verdict_fail_row_on_pass_refuses: the FAIL_AC row was not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE654.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "a FAIL_AC row with real evidence, on a PASS landing — finish-pr.sh exited 0"
  case "$out" in *AC1*) : ;; *) cf "the refusal does not name AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE654.txt" && cf "the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-mismatch.md" && cf "the card advanced despite the refusal"
  grep -q 'refusal=qa-verdict-fail' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-fail: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a PASS landing whose QA Verdict table has a row that is itself FAIL_AC or FAIL_REGRESSION — evidence alone is not enough, the row's own verdict is checked too — naming the row, with a refusal=qa-verdict-fail record"
  teardown
}

# =============================================================================
# CASE — THE TABLE'S AC IDS MUST MATCH THE CARD'S AC CHECKLIST ONE FOR ONE.
# (a) the card's AC checklist grew an id the table never gained; (b) the table names an id the
# checklist does not have.
# =============================================================================
case_finish_pr_qa_verdict_ac_mismatch_refuses() {
  cf_reset
  make_sandbox

  # (a) MISSING — a second AC bullet with no matching table row.
  local ida="$SB_PREFIX-655"
  seed_issue dev_complete "$ida" missingrow chore "AC2 has no table row" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-missingrow.md"
  # ^...$ anchors the match to the bullet's OWN line — seed_issue's QA Verdict row now quotes this
  # same text verbatim, and an unanchored match would also fire inside that quoted cell.
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC2 — a second criterion with no QA Verdict row./' "$fa"
  grep -qF 'AC2' "$fa" || _fixture_die "case_finish_pr_qa_verdict_ac_mismatch_refuses: (a) AC2 bullet was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE655A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) an AC bullet with no table row — finish-pr.sh exited 0"
  case "$out" in *AC2*) : ;; *) cf "(a) the refusal does not name AC2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE655A.txt" && cf "(a) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-ac-mismatch' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-ac-mismatch: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"

  # (b) EXTRA — the table has a row for an id the AC checklist does not carry. Its own pointer
  # still resolves with a real quote (ARCHIVE.md's first line), so the extra row is refused for
  # the AC mismatch, not for a pointer/quote problem of its own.
  local idb="$SB_PREFIX-656"
  seed_issue dev_complete "$idb" extrarow chore "Table names AC9, no such AC" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-extrarow.md"
  perl -i -pe 's#^(\| AC1 \| PASS \| test \|.*\|)$#$1\n| AC9 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |#' "$fb"
  grep -qF 'AC9' "$fb" || _fixture_die "case_finish_pr_qa_verdict_ac_mismatch_refuses: (b) AC9 row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE655B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) an extra table row with no matching AC bullet — finish-pr.sh exited 0"
  case "$out" in *AC9*) : ;; *) cf "(b) the refusal does not name AC9: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE655B.txt" && cf "(b) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-ac-mismatch' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries refusal=qa-verdict-ac-mismatch: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a landing whose QA Verdict table's AC ids do not match the card's own AC checklist one for one — missing (a) or extra (b) — naming the mismatch, with a refusal=qa-verdict-ac-mismatch record"
  teardown
}

# =============================================================================
# CASE — THE 'shadow-check' ROW IS REQUIRED, AND MUST BE FILLED.
# =============================================================================
case_finish_pr_qa_verdict_shadow_check_required() {
  cf_reset
  make_sandbox

  # (a) ABSENT — no shadow-check row at all.
  local ida="$SB_PREFIX-657"
  seed_issue dev_complete "$ida" noshadow chore "No shadow-check row" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-noshadow.md"
  perl -ni -e 'print unless /^\| shadow-check \|/' "$fa"
  grep -qE '^\| shadow-check \|' "$fa" \
    && _fixture_die "case_finish_pr_qa_verdict_shadow_check_required: (a) the shadow-check row survived the strip"
  publish_sandbox
  seed_branch "$ida" work CHANGE657A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) no shadow-check row — finish-pr.sh exited 0"
  case "$out" in *shadow-check*) : ;; *) cf "(a) the refusal does not name 'shadow-check': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE657A.txt" && cf "(a) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-shadow-missing' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-shadow-missing: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"

  # (b) EMPTY — the row exists but its pointer is blank.
  local idb="$SB_PREFIX-658"
  seed_issue dev_complete "$idb" emptyshadow chore "Empty shadow-check pointer" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-emptyshadow.md"
  perl -i -pe 's/\| shadow-check \| — \| — \| assertions removed: none \|/| shadow-check | — | — |  |/' "$fb"
  grep -qF '| shadow-check | — | — |  |' "$fb" \
    || _fixture_die "case_finish_pr_qa_verdict_shadow_check_required: (b) the empty shadow-check row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE657B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) an empty shadow-check pointer — finish-pr.sh exited 0"
  origin_has_path "CHANGE657B.txt" && cf "(b) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-shadow-missing' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries refusal=qa-verdict-shadow-missing: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a landing whose QA Verdict table has no 'shadow-check' row, or one with an empty pointer — the required non-AC shadow-check row — with a refusal=qa-verdict-shadow-missing record"
  teardown
}

# =============================================================================
# CASE — THE SHIPPED 'shadow-check' ROW, LEFT UNTOUCHED BY QA, IS REFUSED.
# The row each card template ships is the operand the gate judges: a row that ships already
# answered ("assertions removed: none") passes untouched, so a QA who never read the diff lands.
# The route is the real one — a card carrying the template's row byte for byte, a branch, and
# finish-pr.sh — for every card template the kit ships, the row read from the SHIPPED templates.
# NOT COVERED: whether a QA's filled-in answer is true; the gate reads that a cell was written.
# =============================================================================
case_finish_pr_qa_verdict_shipped_shadow_row_refuses_untouched() {
  cf_reset
  make_sandbox

  local tdir="$REAL_REPO_ROOT/.claude/templates" t tf row n=0 cards=0 id=880 f out rc
  if [ ! -d "$tdir" ]; then
    skp "the shipped shadow-check row is refused untouched" ".claude/templates/ is absent from this tree"
    teardown; return
  fi

  # The population is derived from the scripts, never from the templates: every template a present script reads must
  # exist, and each one except the template a creator mints into requirements/ is a card template, which must carry a
  # frontmatter `type:` line and be judged. A deleted or typeless template stays in the population and fails; the
  # Refactorer's template leaves it exactly when new-refactor.sh is removed with the Refactorer.
  local sc tn tlist=""
  for sc in "$REAL_REPO_ROOT"/scripts/*.sh; do
    [ -f "$sc" ] || continue
    grep -q 'DEST_DIR="\$ROOT/requirements"' "$sc" && continue
    for tn in $(sed -n 's|.*TEMPLATE="\$[A-Za-z_]*/\.claude/templates/\([A-Z]*\)\.template\.md".*|\1|p' "$sc"); do
      case " $tlist " in *" $tn "*) ;; *) tlist="$tlist $tn" ;; esac
    done
  done
  # The other direction: a card template (one with a `type:` line) that no script reads means a creator stopped
  # matching the read above, or a template outlived its creator.
  for tf in "$tdir"/*.template.md; do
    [ -f "$tf" ] || continue
    tn="${tf##*/}"; tn="${tn%.template.md}"
    grep -qE '^type:[[:space:]]' "$tf" || continue
    case " $tlist " in *" $tn "*) ;; *) cf "$tn.template.md is a card template no shipped script reads" ;; esac
  done
  for tn in $tlist; do
    tf="$tdir/$tn.template.md"
    [ -f "$tf" ] || { cf "$tn.template.md is read by a shipped script but is not in $tdir"; cards=$((cards + 1)); continue; }
    grep -qE '^type:[[:space:]]' "$tf" || { cf "$tn.template.md has no frontmatter type: line"; cards=$((cards + 1)); continue; }
    t="${tf##*/}"; t="${t%.template.md}"; cards=$((cards + 1))
    row="$(grep -E '^\| shadow-check \|' "$tf" || true)"
    # INSTRUMENT CHECK: exactly one row, or the loop below judges nothing.
    [ "$(printf '%s\n' "$row" | grep -c .)" -eq 1 ] \
      || { cf "$t.template.md carries $(printf '%s\n' "$row" | grep -c .) shadow-check rows, expected exactly one"; continue; }
    n=$((n + 1)); id=$((id + 1))
    local cid="$SB_PREFIX-$id" slug; slug="untouched-$(printf '%s' "$t" | tr 'A-Z' 'a-z')"
    seed_issue dev_complete "$cid" "$slug" chore "Shadow row left as shipped ($t)" "feature/$cid-work"
    f="$SB_WORK/progress/dev_complete/$cid-$slug.md"
    ROW="$row" perl -i -pe 'BEGIN { $r = $ENV{ROW} } $_ = "$r\n" if /^\| shadow-check \|/' "$f"
    grep -qxF -- "$row" "$f" \
      || _fixture_die "case_finish_pr_qa_verdict_shipped_shadow_row_refuses_untouched: the $t row was not planted verbatim"
    publish_sandbox
    seed_branch "$cid" work "CHANGE$id.txt"

    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$t" "$SB_WORK/scripts/finish-pr.sh" "$cid" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "$t: a card whose shadow-check row is the template's, untouched, landed (exit 0)"
    origin_has_path "CHANGE$id.txt" && cf "$t: the branch was merged although the shadow-check row was never filled"
    grep -q 'refusal=qa-verdict-shadow-missing' "$SB_TMP/rec-$t"/*.tsv 2>/dev/null \
      || cf "$t: no progress record carries refusal=qa-verdict-shadow-missing (output: $(printf '%s' "$out" | tail -3 | tr '\n' '|' | cut -c1-200))"
  done
  [ "$cards" -ge 1 ] || cf "no card template is read by a shipped script, so nothing was judged"
  [ "$n" -eq "$cards" ] || cf "judged $n of the $cards shipped card templates"

  finish "finish-pr.sh refuses a landing whose shadow-check row is still the one the card template ships — for each of the $n shipped card templates, the row read from the template itself, so an unread row cannot pass"
  teardown
}

# =============================================================================
# CASE — THE GREEN PATH: A WELL-FORMED TABLE LANDS.
# seed_issue's own default table (one AC row, PASS, real evidence, plus a filled shadow-check
# row) is the happy path every other landing case already exercises; this leg names it directly
# and also proves a MULTI-row, all-PASS table with a real shadow-check note lands too.
# =============================================================================
case_finish_pr_qa_verdict_well_formed_lands() {
  cf_reset
  make_sandbox

  # (a) seed_issue's own default: one AC row, PASS, real evidence, shadow-check: none.
  local ida="$SB_PREFIX-659"
  seed_issue dev_complete "$ida" clean chore "A well-formed QA Verdict table" "feature/$ida-work"
  publish_sandbox
  seed_branch "$ida" work CHANGE659A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a well-formed table — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
  origin_has_path "progress/qa_complete/$ida-clean.md" || cf "(a) the card did not advance to qa_complete/"
  origin_has_path "CHANGE659A.txt" || cf "(a) the squash-merged change is not on the trunk"

  # (b) two AC rows beside a plain prose line, PASS_AC_CORRECTED alongside PASS, a shadow-check naming a real
  #     removed assertion — the closed list and the FAIL check both stay quiet on a genuine PASS.
  local idb="$SB_PREFIX-660"
  seed_issue dev_complete "$idb" tworow chore "Two AC rows, one PASS_AC_CORRECTED" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-tworow.md"
  # A line of prose is not an AC (a non-id checklist line in the AC section is refused, not skipped). ^...$ anchors to the
  # bullet's OWN line, never the QA Verdict row that now quotes this same text verbatim.
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC2 — a second, independently graded criterion.\nTests pass locally./' "$fb"
  # AC1's pointer: CHANGE659A.txt:1 — a real file already on $SB_TRUNK (merged by (a)'s landing,
  # above, before this branch is cut from it), line 1 is "a real change" (seed_branch's own
  # marker content), quoted verbatim. AC2 is gate-diff, exempt from the quote by item 2.
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS_AC_CORRECTED | file:line | CHANGE659A.txt:1 "a real change" |\n| AC2 | PASS | gate-diff | sandbox gate ran clean before and after |/' "$fb"
  perl -i -pe 's/\| shadow-check \| — \| — \| assertions removed: none \|/| shadow-check | — | — | removed the old smoke-only check; replaced by AC2'"'"'s gate-diff |/' "$fb"
  grep -qF 'PASS_AC_CORRECTED' "$fb" || _fixture_die "case_finish_pr_qa_verdict_well_formed_lands: (b) the two-row table was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE659B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a two-row table with PASS_AC_CORRECTED — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
  origin_has_path "progress/qa_complete/$idb-tworow.md" || cf "(b) the card did not advance to qa_complete/"
  origin_has_path "CHANGE659B.txt" || cf "(b) the squash-merged change is not on the trunk"

  finish "finish-pr.sh lands a card whose QA Verdict table is well-formed — every AC id covered exactly once with real evidence, no FAIL row, and a filled shadow-check row — whether the card carries one AC or several, and whether every row is PASS or a mix of PASS/PASS_AC_CORRECTED"
  teardown
}

# =============================================================================
# CASE — A HAND-MADE CARD MOVE INTO qa_complete/ GETS THE QA VERDICT TABLE CHECK, AT COMMIT TIME.
# The pre-commit hook reads the staged card. Rows: (a) a bad table is refused on the trunk checkout and the
# printed undo and the printed move-issue command are RUN; (b) a good table, (c) an edit to a card already
# there and (d) a move into another column commit; (e) a conflicted merge and (f) a cherry-pick that bring a
# tool-made move commit, while a hand move made during the merge is still refused; (g) the same bad move is
# refused on a feature branch; (h) a library that cannot load is refused under its own rule, not as a
# table finding; (i) the kanban worktree is exempt; (j) a slug holding a quote prints a Next that runs.
# RED FIRST: on a hook with no such check, (a) commits.
# =============================================================================
case_pre_commit_judges_a_hand_move_into_qa_complete() {
  cf_reset
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/pre-commit"
  [ -x "$hook" ] \
    || { skp "pre-commit judges a hand move into qa_complete/" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }

  local ida="$SB_PREFIX-817" idb="$SB_PREFIX-818" idc="$SB_PREFIX-819" idd="$SB_PREFIX-820" ide="$SB_PREFIX-821" idq="$SB_PREFIX-822"
  local f
  seed_issue dev_complete "$ida" bad chore "Hand-moved, no usable evidence" "feature/$ida-work"
  seed_issue dev_complete "$idb" good chore "Hand-moved, well-formed" "feature/$idb-work"
  seed_issue dev_complete "$idc" badc chore "Bad, tool-made on the trunk" "feature/$idc-work"
  seed_issue dev_complete "$idd" badd chore "Bad, moved by hand during a merge" "feature/$idd-work"
  seed_issue dev_complete "$ide" bade chore "Bad, tool-made, cherry-picked" "feature/$ide-work"
  seed_issue dev_complete "$idq" "it's-q" chore "Bad, quote in the slug" "feature/$idq-work"
  for f in "$SB_WORK/progress/dev_complete/$ida-bad.md" "$SB_WORK/progress/dev_complete/$idc-badc.md" \
           "$SB_WORK/progress/dev_complete/$idd-badd.md" "$SB_WORK/progress/dev_complete/$ide-bade.md" \
           "$SB_WORK/progress/dev_complete/$idq-it's-q.md"; do
    perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | prose | it looked fine |/' "$f"
    grep -qF '| AC1 | PASS | prose | it looked fine |' "$f" \
      || _fixture_die "case_pre_commit_judges_a_hand_move_into_qa_complete: the bad-kind row was not planted in $f"
  done
  publish_sandbox

  local out rc head0 mvcmd undo
  local W="$SB_WORK" dc="progress/dev_complete" qc="progress/qa_complete"

  # (a) the bad table, with an edit the QA made and other staged work: refused, nothing committed.
  head0="$(git -C "$W" rev-parse HEAD)"
  git -C "$W" mv "$dc/$ida-bad.md" "$qc/"
  printf '\nQA-EDIT-MARKER-817\n' >> "$W/$qc/$ida-bad.md"
  git -C "$W" add "$qc/$ida-bad.md"
  echo other > "$W/other-staged.txt"; git -C "$W" add other-staged.txt
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $ida → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a hand move of a card with an unusable QA Verdict row into qa_complete/ committed"
  [ "$(git -C "$W" rev-parse HEAD)" = "$head0" ] || cf "(a) HEAD moved despite the refusal"
  case "$out" in *"AC1"*) : ;; *) cf "(a) the refusal does not name the failing row AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"pre-commit-qa-verdict"*|*"QA Verdict"*) : ;; *) cf "(a) the refusal does not name the QA Verdict check" ;; esac
  mvcmd="$(printf '%s\n' "$out" | sed -n 's/^    \(\.\/scripts\/move-issue\.sh .*\)$/\1/p' | head -1)"
  undo="$(printf '%s\n' "$out" | sed -n 's/^    \(git mv .*\)$/\1/p' | head -1)"
  [ -n "$undo" ] || cf "(a) the Next prints no git mv undo: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ -n "$mvcmd" ] || cf "(a) the Next prints no move-issue.sh command on its own line"
  # RUN the printed undo: the card, with the QA's edit, is back at its old path; other staged work is still staged.
  if [ -n "$undo" ]; then
    ( cd "$W" && bash -c "$undo" ) >/dev/null 2>&1 || cf "(a) the printed undo failed: $undo"
    grep -qF 'QA-EDIT-MARKER-817' "$W/$dc/$ida-bad.md" 2>/dev/null || cf "(a) after the printed undo the card (with the QA's edit) is not at $dc/"
    [ ! -e "$W/$qc/$ida-bad.md" ] || cf "(a) after the printed undo a copy is still in qa_complete/"
    case "$(git -C "$W" diff --cached --name-only)" in *other-staged.txt*) : ;; *) cf "(a) the printed undo unstaged the user's other staged work" ;; esac
  fi
  # RUN the printed move-issue command: it must pass its argument and role checks and reach its own QA Verdict check.
  if [ -n "$mvcmd" ]; then
    out="$( cd "$W" && bash -c "$mvcmd" 2>&1 )"; rc=$?
    case "$out" in *"--role is required"*|*"unknown option"*|*"Unknown arg"*) cf "(a) the printed move-issue.sh command is refused at its argument check: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  fi
  git -C "$W" reset -q HEAD -- other-staged.txt >/dev/null 2>&1; rm -f "$W/other-staged.txt"
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  # (b) the well-formed table commits.
  git -C "$W" mv "$dc/$idb-good.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idb → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a well-formed hand move into qa_complete/ was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (c) an edit to a card already in qa_complete/ is not an entry: even a spoiled table commits.
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | prose | it looked fine |/' "$W/$qc/$idb-good.md"
  git -C "$W" add "$qc/$idb-good.md"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idb: touch" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) an edit to a card already in qa_complete/ was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (d) a move into a column the hook does not judge commits, bad table or not.
  git -C "$W" mv "$dc/$ida-bad.md" progress/todo/
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $ida → todo: back" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) a move into todo/ was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (e) and (f): the trunk gains a tool-made move (committed with the escape, as a tool's commit in the board
  # worktree is); a branch whose own commit conflicts with it concludes a merge, and another a cherry-pick.
  local base; base="$(git -C "$W" rev-parse HEAD)"
  git -C "$W" checkout -q -b feat1 "$base"; echo A > "$W/conflict.txt"; git -C "$W" add conflict.txt
  MSG_OK=1 git -C "$W" commit -q -m "[PM] feat1 side"
  git -C "$W" checkout -q -b feat2 "$base"; echo A2 > "$W/conflict.txt"; git -C "$W" add conflict.txt
  MSG_OK=1 git -C "$W" commit -q -m "[PM] feat2 side"
  git -C "$W" checkout -q "$SB_TRUNK"
  echo B > "$W/conflict.txt"
  git -C "$W" mv "$dc/$idc-badc.md" "$qc/"; git -C "$W" mv "$dc/$ide-bade.md" "$qc/"
  git -C "$W" add conflict.txt
  MSG_OK=1 git -C "$W" commit -q -m "[QA] $idc → qa_complete: board tool"
  local tip; tip="$(git -C "$W" rev-parse HEAD)"
  git -C "$W" checkout -q feat1
  git -C "$W" merge -q "$SB_TRUNK" >/dev/null 2>&1
  [ -e "$W/.git/MERGE_HEAD" ] || _fixture_die "case_pre_commit_judges_a_hand_move_into_qa_complete: the merge did not conflict"
  echo C > "$W/conflict.txt"; git -C "$W" add conflict.txt
  # a hand move absent from both parents, made during the merge, is still judged
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q --no-edit 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a hand move made during a merge, absent from both parents, committed"
  git -C "$W" mv "$qc/$idd-badd.md" "$dc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q --no-edit 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(e) a conflicted merge concluded by commit, bringing a tool-made move, was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$W" merge --abort >/dev/null 2>&1; git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  git -C "$W" checkout -q -f feat2
  git -C "$W" cherry-pick "$tip" >/dev/null 2>&1
  [ -e "$W/.git/CHERRY_PICK_HEAD" ] || _fixture_die "case_pre_commit_judges_a_hand_move_into_qa_complete: the cherry-pick did not conflict"
  echo C2 > "$W/conflict.txt"; git -C "$W" add conflict.txt
  out="$( cd "$W" && env -u MSG_OK GIT_EDITOR=true git cherry-pick --continue 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(f) a cherry-pick --continue carrying a tool-made move was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  # (e2) a merge whose incoming head carries the card at the same path, but the staged card differs from it: refused.
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  git -C "$W" checkout -q -f -b feat4 "$base"; echo A4 > "$W/conflict.txt"; git -C "$W" add conflict.txt
  MSG_OK=1 git -C "$W" commit -q -m "[PM] feat4 side"
  git -C "$W" merge -q "$SB_TRUNK" >/dev/null 2>&1
  [ -e "$W/.git/MERGE_HEAD" ] || _fixture_die "case_pre_commit_judges_a_hand_move_into_qa_complete: the (e2) merge did not conflict"
  echo C4 > "$W/conflict.txt"; git -C "$W" add conflict.txt
  printf '\nEDITED-AFTER-THE-TRUNK-MOVE\n' >> "$W/$qc/$idc-badc.md"; git -C "$W" add "$qc/$idc-badc.md"
  out="$( cd "$W" && env -u MSG_OK git commit -q --no-edit 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e2) a merge whose incoming head carries the card at the same path, with the staged card differing, committed"
  git -C "$W" merge --abort >/dev/null 2>&1; git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  # (g) the same hand move on a feature branch is refused too.
  git -C "$W" checkout -q -b feat3 "$base"
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(g) a hand move into qa_complete/ on a feature branch committed"
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  # (h) a library that cannot load: refused under its own rule, never told to fix the table.
  mv "$W/scripts/lib/qa-gate.sh" "$SB_TMP/qa-gate.sh.aside"
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: pass" 2>&1 )"; rc=$?
  mv "$SB_TMP/qa-gate.sh.aside" "$W/scripts/lib/qa-gate.sh"
  [ "$rc" -ne 0 ] || cf "(h) with qa-gate.sh unreadable the move committed (the check must fail closed)"
  case "$out" in *"could not give an answer"*) : ;; *) cf "(h) the refusal does not say the check could not answer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"fix the table"*|*"Fill the card"*) cf "(h) an internal failure told the user to fix the table" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  # (i) the standing kanban worktree is exempt: its commits follow the board tool's own check.
  git -C "$W" worktree remove --force "$W/.kanban-wt" >/dev/null 2>&1; rm -rf "$W/.kanban-wt"; git -C "$W" worktree prune >/dev/null 2>&1
  out="$(git -C "$W" worktree add -q --detach "$W/.kanban-wt" HEAD 2>&1)" \
    || _fixture_die "case_pre_commit_judges_a_hand_move_into_qa_complete: could not add .kanban-wt: $out"
  git -C "$W/.kanban-wt" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W/.kanban-wt" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: board tool" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(i) a move committed in the standing kanban worktree was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  git -C "$W" worktree remove --force "$W/.kanban-wt" >/dev/null 2>&1

  # (j) a quote in the slug: the printed undo still runs.
  git -C "$W" checkout -q "$SB_TRUNK"
  git -C "$W" mv "$dc/$idq-it's-q.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idq → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(j) a hand move of a card whose slug holds a quote committed"
  undo="$(printf '%s\n' "$out" | sed -n 's/^    \(git mv .*\)$/\1/p' | head -1)"
  if [ -n "$undo" ]; then
    ( cd "$W" && bash -c "$undo" ) >/dev/null 2>&1 || cf "(j) the printed undo for a slug holding a quote failed: $undo"
    [ -e "$W/$dc/$idq-it's-q.md" ] || cf "(j) after the printed undo the card is not back at $dc/"
  else
    cf "(j) no git mv undo was printed for a slug holding a quote"
  fi

  # (k) a brand-new card file: every printed command line runs as printed, and the file stays on disk.
  git -C "$W" checkout -q -f "$SB_TRUNK"
  cp "$W/$dc/$idd-badd.md" "$W/$qc/$SB_PREFIX-823-new card.md"
  git -C "$W" add "$qc/$SB_PREFIX-823-new card.md"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $SB_PREFIX-823: add" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(k) a brand-new card file with a bad table in qa_complete/ committed"
  local line nrun=0
  while IFS= read -r line; do
    nrun=$((nrun+1))
    ( cd "$W" && bash -c "$line" ) >/dev/null 2>&1 || cf "(k) the printed line does not run as printed: $line"
  done <<K_LINES
$(printf '%s\n' "$out" | sed -n 's/^    \(git .*\)$/\1/p')
K_LINES
  [ "$nrun" -ge 1 ] || cf "(k) no command line was printed for a brand-new card file"
  [ -e "$W/$qc/$SB_PREFIX-823-new card.md" ] || cf "(k) the printed undo removed the file from disk"
  case "$(git -C "$W" diff --cached --name-only)" in *823-new*) cf "(k) the printed undo left the card staged" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1; rm -f "$W/$qc/$SB_PREFIX-823-new card.md"

  # (l) the library failing another way than a card finding (a stub exiting 127) is the check-broken rule, not a table finding;
  #     (m) its own cell-check refusal keeps the library's Next and is not turned into "fill the table".
  cp "$W/scripts/lib/qa-gate.sh" "$SB_TMP/qa-gate.sh.keep"
  printf 'kit_qa_verdict_check() { nosuchcommand_817; }\n' > "$W/scripts/lib/qa-gate.sh"
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(l) a library exiting 127 let the move commit"
  case "$out" in *"could not give an answer"*) : ;; *) cf "(l) a 127 is not reported as an unanswered check: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"Fill the card"*|*"move the card back"*) cf "(l) a 127 told the user to fix the table" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  printf 'kit_qa_verdict_check() { kit_refuse 2 qa-verdict-cell-check-broken "Error: a cell check did not run" "Next: LIBRARY-OWN-NEXT-817"; }\n' > "$W/scripts/lib/qa-gate.sh"
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(m) a cell-check-broken refusal let the move commit"
  case "$out" in *"LIBRARY-OWN-NEXT-817"*) : ;; *) cf "(m) the library's own Next was dropped: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"Fill the card"*|*"move the card back"*) cf "(m) a cell-check-broken refusal told the user to fix the table" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  # (n) a cell check's own step, which the library puts on its Next: line prefixed with the AC id, reaches the refusal.
  printf 'kit_qa_verdict_check() { kit_refuse 1 qa-verdict-cell-refused "Error: a cell check refused" "Next: AC1: CELL-STEP-817 move the note under dev/; then commit the card" "       NOTHING WAS CHANGED."; }\n' > "$W/scripts/lib/qa-gate.sh"
  git -C "$W" mv "$dc/$idd-badd.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idd → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(n) a cell-check refusal let the move commit"
  case "$out" in *"AC1: CELL-STEP-817 move the note under dev/"*) : ;; *) cf "(n) the check's own step, with its AC id, did not reach the refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  cp "$SB_TMP/qa-gate.sh.keep" "$W/scripts/lib/qa-gate.sh"

  # (o) a record only the card's own branch holds: HEAD is not a card's branch, so it is refused, by its absence and by its quote; the
  #     refusal says it is read at the trunk alone and names the route, and the hand move commits once that route is run.
  local ido="$SB_PREFIX-824"
  git -C "$W" checkout -q -f "$SB_TRUNK"
  seed_issue dev_complete "$ido" rec chore "Hand-moved, its record on its branch" "feature/$ido-work"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | file:line | docs\/rec-824.md:1 "a record of the hand move" |/' "$W/$dc/$ido-rec.md"
  grep -qF 'docs/rec-824.md:1 "a record' "$W/$dc/$ido-rec.md" || _fixture_die "${FUNCNAME[0]}: (o) the row was not planted"
  _array_set_body "$W/scripts/config.sh" CODE_GLOBS '  "CHANGE*"'
  git -C "$W" add -A "$dc" scripts/config.sh; MSG_OK=1 git -C "$W" commit -q -m "[PM] $ido: a card whose record is on its branch" && git -C "$W" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: (o) the trunk was not published"
  git -C "$W" checkout -q -b "feature/$ido-work"; mkdir -p "$W/docs"; echo "a record of the hand move" > "$W/docs/rec-824.md"; echo x > "$W/CHANGE824.txt"
  git -C "$W" add docs/rec-824.md CHANGE824.txt; MSG_OK=1 git -C "$W" commit -q -m "[Dev] $ido: a change and its record" || _fixture_die "${FUNCNAME[0]}: (o) the branch commit failed"
  git -C "$W" mv "$dc/$ido-rec.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $ido → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(o) a hand move citing a record only its branch holds committed"
  case "$out" in *"docs/rec-824.md:1"*"read at the trunk alone"*"register-commit.sh --role QA --message"*"push the trunk"*) : ;; *) cf "(o) the refusal does not say the record is read at the trunk alone and name the route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)" ;; esac
  git -C "$W" mv "$qc/$ido-rec.md" "$dc/"
  out="$( cd "$W" && ./scripts/register-commit.sh --role QA --message "the record the hand move cites" docs/rec-824.md 2>&1 )" || cf "(o) the printed route did not run: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  git -C "$W" checkout -q "$SB_TRUNK" || _fixture_die "${FUNCNAME[0]}: (o) could not return to the trunk"   # the branch's own guard refuses a commit of a card alone
  git -C "$W" mv "$dc/$ido-rec.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $ido → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(o) after the printed route the hand move is still refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  git -C "$W" mv "$qc/$ido-rec.md" "$dc/"; perl -i -pe 's/"a record of the hand move"/"a line the trunk does not show"/' "$W/$dc/$ido-rec.md"; git -C "$W" add "$dc"
  MSG_OK=1 git -C "$W" commit -q -m "[QA] $ido: another quote"; git -C "$W" mv "$dc/$ido-rec.md" "$qc/"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $ido → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(o) a hand move whose quote is not on the trunk's line committed"
  case "$out" in *"is not on the cited line"*"read at the trunk alone"*) : ;; *) cf "(o) the quote refusal does not say the record is read at the trunk alone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  # (p) the same with a cell-check folder on the trunk, for which the gate resolves HEAD to a commit first: still no card's branch.
  local idp="$SB_PREFIX-825"
  git -C "$W" checkout -q -f "$SB_TRUNK"
  seed_issue dev_complete "$idp" cell chore "Hand-moved, a cell-check folder on the trunk" "feature/$idp-work"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | file:line | docs\/rec-825.md:1 "a record of this hand move" |/' "$W/$dc/$idp-cell.md"
  grep -qF 'docs/rec-825.md:1 "a record' "$W/$dc/$idp-cell.md" || _fixture_die "${FUNCNAME[0]}: (p) the row was not planted"
  mkdir -p "$W/scripts/qa-cell.d"; echo "cell checks" > "$W/scripts/qa-cell.d/README.md"
  git -C "$W" add -A "$dc" scripts/qa-cell.d; MSG_OK=1 git -C "$W" commit -q -m "[PM] $idp: a card, and the cell-check folder" && git -C "$W" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: (p) the trunk was not published"
  git -C "$W" checkout -q -b "feature/$idp-work"; mkdir -p "$W/docs"; echo "a record of this hand move" > "$W/docs/rec-825.md"; echo x > "$W/CHANGE825.txt"
  git -C "$W" add docs/rec-825.md CHANGE825.txt; MSG_OK=1 git -C "$W" commit -q -m "[Dev] $idp: a change and its record" || _fixture_die "${FUNCNAME[0]}: (p) the branch commit failed"
  git -C "$W" mv "$dc/$idp-cell.md" "$qc/"
  # the gate itself first: the branch's own guard refuses a commit of a card alone, whatever the table says
  out="$( cd "$W" && bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$W/$qc/$idp-cell.md" "$idp" "$W" HEAD "origin/$SB_TRUNK" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(p) with scripts/qa-cell.d on the trunk, the gate at HEAD passes a record only the branch holds"
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $idp → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(p) with scripts/qa-cell.d on the trunk, a hand move citing a record only its branch holds committed"
  case "$out" in *"docs/rec-825.md:1"*"read at the trunk alone"*) : ;; *) cf "(p) the refusal does not say the record is read at the trunk alone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)" ;; esac
  case "$out" in *"and at the branch tip only"*) cf "(p) the refusal of a hand move speaks of a reading at the branch tip" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1

  finish "pre-commit gives a hand-made move into qa_complete/ the QA Verdict table check on the staged card: a failing table is refused with an undo that keeps the edit and the other staged work and a move-issue command that passes its role check; a good table, an edit, another column, a conflicted merge or cherry-pick bringing a tool-made move, and the kanban worktree commit; a hand move during a merge is refused; a library that cannot load is refused as its own rule"
  teardown
}

# =============================================================================
# CASE — A path:line TOKEN THAT DOES NOT RESOLVE AT THE REVISION BEING LANDED REFUSES: (a) the
# named file does not exist at all; (b) the file exists but the cited line is past its length.
# Both are "real-looking and wrong" pointers — never exercised against the caller's own working
# tree, always against $BRANCH (the revision finish-pr.sh is about to land).
# =============================================================================
case_finish_pr_qa_verdict_pointer_unresolved_refuses() {
  cf_reset
  make_sandbox

  # (a) the file does not exist on the branch at all.
  local ida="$SB_PREFIX-676"
  seed_issue dev_complete "$ida" absent chore "Pointer names a file that does not exist" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-absent.md"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | file:line | test\/does-not-exist.test.js:1 "anything" |/' "$fa"
  grep -qF 'does-not-exist.test.js' "$fa" \
    || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: (a) the absent-file row was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE676A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a pointer naming a file absent from the branch — finish-pr.sh exited 0"
  case "$out" in *AC1*) : ;; *) cf "(a) the refusal does not name AC1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  origin_has_path "CHANGE676A.txt" && cf "(a) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-pointer-unresolved' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-pointer-unresolved: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"

  # (b) the file exists but the cited line is past its own length.
  local idb="$SB_PREFIX-677"
  seed_issue dev_complete "$idb" pastend chore "Pointer names a line past the file's end" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-pastend.md"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | file:line | README.md:99999 "anything" |/' "$fb"
  grep -qF 'README.md:99999' "$fb" \
    || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: (b) the past-EOF row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE677B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a pointer whose line is past the file's end — finish-pr.sh exited 0"
  origin_has_path "CHANGE677B.txt" && cf "(b) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-pointer-unresolved' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries refusal=qa-verdict-pointer-unresolved: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null)"

  # (c) a number written with a colon in the cell's prose (a contrast ratio) is read as a path:line token and refused, and the Next names the way to write it;
  #     (a)'s Next, a real path, does not. (d) CONTROL: the same row with the number written without the bare colon lands, so the route the Next names leads out.
  local idc="$SB_PREFIX-678" idd="$SB_PREFIX-679" x fx num="written with a colon"
  for x in "$idc:6.02:1" "$idd:6.02 to 1"; do
    seed_issue dev_complete "${x%%:*}" ratio chore "A row whose prose carries a ratio" "feature/${x%%:*}-work"
    fx="$SB_WORK/progress/dev_complete/${x%%:*}-ratio.md"
    KIT_RATIO="${x#*:}" perl -i -pe 's/^(\| AC1 \| PASS \| test \| .*") \|$/$1 at a contrast of $ENV{KIT_RATIO} |/' "$fx"
    grep -qF "at a contrast of ${x#*:} |" "$fx" \
      || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: the ratio row was not planted in ${x%%:*}"
  done
  publish_sandbox
  seed_branch "$idc" work CHANGE678C.txt
  seed_branch "$idd" work CHANGE679D.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/finish-pr.sh" "$idc" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a ratio read as a path:line token — finish-pr.sh exited 0"
  grep -q 'refusal=qa-verdict-pointer-unresolved' "$SB_TMP/rec-c"/*.tsv 2>/dev/null \
    || cf "(c) no progress record carries refusal=qa-verdict-pointer-unresolved: $(cat "$SB_TMP/rec-c"/*.tsv 2>/dev/null)"
  case "$out" in *"Next:"*"$num"*) : ;; *) cf "(c) the Next does not say how to write a number $num: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-600)" ;; esac
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a2" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )" || true
  case "$out" in *"$num"*) cf "(a) a pointer naming a real path is told how to write a number $num" ;; esac
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/finish-pr.sh" "$idd" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the ratio written without the bare colon was still refused (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"

  # (e) a word, a colon and digits in the prose (a CSS bottom:172px) is read as a pointer, bottom:172, a file at neither revision: refused, and
  #     the Next names the token and the cure, as it does for (a)'s absent path. (f) CONTROL: the colon dropped, it lands. (g) a record the
  #     trunk took after the branch was cut, read at the tip (the sandbox's CODE_GLOBS is empty): refused, but a file at the trunk, so no cure.
  local ide="$SB_PREFIX-680" idf="$SB_PREFIX-681" idg="$SB_PREFIX-682" cure="drop the colon"
  for x in "$ide:bottom:172px" "$idf:bottom 172px"; do
    seed_issue dev_complete "${x%%:*}" css chore "A row whose prose carries a CSS length" "feature/${x%%:*}-work"
    fx="$SB_WORK/progress/dev_complete/${x%%:*}-css.md"
    KIT_CSS="${x#*:}" perl -i -pe 's/^(\| AC1 \| PASS \| test \| .*") \|$/$1 at $ENV{KIT_CSS} |/' "$fx"
    grep -qF "at ${x#*:} |" "$fx" || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: the CSS row was not planted in ${x%%:*}"
  done
  seed_issue dev_complete "$idg" late chore "A row citing a record the trunk took late" "feature/$idg-work"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | file:line | late-record.txt:1 "a record the trunk took late" |/' "$SB_WORK/progress/dev_complete/$idg-late.md"
  grep -qF 'late-record.txt:1' "$SB_WORK/progress/dev_complete/$idg-late.md" || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: (g) the late-record row was not planted"
  publish_sandbox
  seed_branch "$ide" work CHANGE680E.txt
  seed_branch "$idf" work CHANGE681F.txt
  seed_branch "$idg" work CHANGE682G.txt
  printf 'a record the trunk took late\n' > "$SB_WORK/late-record.txt"
  git -C "$SB_WORK" add late-record.txt >/dev/null 2>&1; sbcommit -m "[QA] $idg: a late record" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" cat-file -e "origin/$SB_TRUNK:late-record.txt" 2>/dev/null \
    || _fixture_die "case_finish_pr_qa_verdict_pointer_unresolved_refuses: (g) the late record is not on the trunk"

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-e" "$SB_WORK/scripts/finish-pr.sh" "$ide" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a CSS length read as a path:line token — finish-pr.sh exited 0"
  case "$out" in *"Next:"*"bottom:172 names a file at neither"*"$cure"*) : ;; *) cf "(e) the Next does not name bottom:172 as a file at neither revision with the cure: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-700)" ;; esac
  case "$out" in *"$num"*) cf "(e) a word token is told how to write a number $num" ;; esac
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a3" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )" || true
  case "$out" in *"test/does-not-exist.test.js:1 names a file at neither"*) : ;; *) cf "(a) the Next does not name the absent path as a file at neither revision: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-f" "$SB_WORK/scripts/finish-pr.sh" "$idf" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(f) the CSS length written without the colon was still refused (exit $rc): $(printf '%s' "$out" | tail -n 6 | tr '\n' '|' | cut -c1-400)"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-g" "$SB_WORK/scripts/finish-pr.sh" "$idg" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(g) control: a pointer to a record only the trunk holds, read at the tip, landed"
  case "$out" in *"late-record.txt:1"*) : ;; *) cf "(g) control: the refusal does not name late-record.txt:1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"$cure"*) cf "(g) a pointer to a file the trunk holds is told to drop the colon: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac

  finish "finish-pr.sh refuses a landing whose QA Verdict table has a path:line pointer that does not resolve at the revision being landed — the file absent (a) or the line past the file's length (b) — with a refusal=qa-verdict-pointer-unresolved record; a number written with a colon (c) is refused the same, and only its Next says how to write it, which then lands (d); a word, a colon and digits (e), like an absent path (a), is named in the Next as a file at neither revision with the cure, which then lands (f), and a file the trunk holds is not (g)"
  teardown
}

# =============================================================================
# CASE — A path:line POINTER TO THE LAST LINE OF A FILE WITH NO FINAL NEWLINE RESOLVES. The bound a pointer
# is checked against counts that line, as the reader of the quote's range does; QA re-reading the code
# cannot fix a count that leaves it out. A file that ends in a newline counts as before, and a line past
# the end of either is still refused.
# =============================================================================
case_a_pointer_to_the_last_line_of_a_file_with_no_final_newline_resolves() {
  cf_reset
  local r row cell want ev
  r="$(mktemp -d)" || _fixture_die "case_a_pointer_to_the_last_line_of_a_file_with_no_final_newline_resolves: mktemp -d failed"
  _scratch_register "$r"
  printf 'first\nthe product line' > "$r/two.txt"
  printf 'the only line' > "$r/one.txt"
  printf 'first\nsecond\n' > "$r/ends.txt"
  : > "$r/empty.txt"
  { git -C "$r" init -q && git -C "$r" add -A \
      && git -C "$r" -c user.name=t -c user.email=t@example.invalid commit -q -m seed; } >/dev/null 2>&1 \
    || _fixture_die "case_a_pointer_to_the_last_line_of_a_file_with_no_final_newline_resolves: the fixture repository was not made"
  # <row>@<cell>@<an event _qav_cell_events must print>
  while IFS='@' read -r row cell want; do
    [ -n "$row" ] || continue
    ev="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_cell_events "$2" HEAD "$3" file:line' _ "$REAL_SCRIPTS" "$r" "$cell" 2>&1)"
    case "$ev" in *"$want"*) : ;; *) cf "($row) the pointer '$cell' read as '$(printf '%s' "$ev" | tr '\n' '|')', not '$want'" ;; esac
  done <<'NL_ROWS'
last of two, no newline@two.txt:2 "the product line"@P two.txt:2 OK 2 2
both of two, no newline@two.txt:1-2 "first"@P two.txt:1-2 OK 1 2
one line, no newline@one.txt:1 "the only line"@P one.txt:1 OK 1 1
past the end, no newline@two.txt:3 "x"@P two.txt:3 BAD line 3 is past two.txt's 2 line(s)
control: ends in a newline@ends.txt:2 "second"@P ends.txt:2 OK 2 2
control: past one that ends in a newline@ends.txt:3 "x"@P ends.txt:3 BAD line 3 is past ends.txt's 2 line(s)
control: an empty file@empty.txt:1 "x"@P empty.txt:1 BAD line 1 is past empty.txt's 0 line(s)
NL_ROWS
  # The quote on that last line is found where the pointer says, so the row passes as a whole.
  bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_quote_in_range "$2" HEAD two.txt 2 2 "the product line"' _ "$REAL_SCRIPTS" "$r" \
    || cf "(last of two, no newline) the quote 'the product line' is not found at two.txt:2"
  rm -rf "$r"
  finish "a path:line pointer to the last line of a file with no final newline resolves, and its quote is found there; one line past it is refused with the count that includes it, and a file that ends in a newline or is empty counts as before"
}

# =============================================================================
# CASE — A QUOTE ABSENT FROM A test/file:line ROW REFUSES (qa-verdict-quote-missing); A QUOTE
# PRESENT BUT NOT ON THE CITED LINE REFUSES (qa-verdict-quote-not-found) — made concrete: a pointer
# that is real and resolves, but does not show the claim.
# =============================================================================
case_finish_pr_qa_verdict_quote_checks_refuse() {
  cf_reset
  make_sandbox

  # (a) a file:line pointer that resolves (ARCHIVE.md line 1 — always present in the sandbox), with
  # no quote at all.
  local ida="$SB_PREFIX-678"
  seed_issue dev_complete "$ida" noquote chore "A resolving pointer with no quote" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-noquote.md"
  perl -i -pe 's#^\| AC1 \| PASS \| test \|.*\|$#| AC1 | PASS | file:line | ARCHIVE.md:1 |#' "$fa"
  grep -qF '| AC1 | PASS | file:line | ARCHIVE.md:1 |' "$fa" \
    || _fixture_die "case_finish_pr_qa_verdict_quote_checks_refuse: (a) the unquoted row was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE678A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a resolving pointer with no quote — finish-pr.sh exited 0"
  origin_has_path "CHANGE678A.txt" && cf "(a) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-quote-missing' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-quote-missing: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"
  printf '%s\n' "$out" | grep -F 'A pipe inside a quote is written' >/dev/null \
    || cf "(a2) the refusal does not say that a pipe inside a quote is written \\|, so a reader whose quote holds one (a Go ||) is told only that a quote is missing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -F 'in the quote a pipe is written' "$REAL_REPO_ROOT/.claude/roles/qa.md" >/dev/null \
    || cf "(a3) qa.md step 4, which every card template cites, does not say that a pipe inside a quote is written \\|"

  # (b) a resolving pointer whose quote is real text, but not present on the cited line — the
  # motivating shape: real-looking, resolves, and does not show the claim. Line 1 is the archive's
  # heading; the quote names a sentence that is not that line's text.
  local idb="$SB_PREFIX-679"
  seed_issue dev_complete "$idb" wrongline chore "A quote that is not on the cited line" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-wrongline.md"
  perl -i -pe 's#^\| AC1 \| PASS \| test \|.*\|$#| AC1 | PASS | file:line | ARCHIVE.md:1 "this exact sentence is not on line 1" |#' "$fb"
  grep -qF 'not on line 1' "$fb" \
    || _fixture_die "case_finish_pr_qa_verdict_quote_checks_refuse: (b) the mismatched-quote row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE679B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a quote not found on the cited line — finish-pr.sh exited 0"
  origin_has_path "CHANGE679B.txt" && cf "(b) the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-quote-not-found' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries refusal=qa-verdict-quote-not-found: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh refuses a landing whose QA Verdict table has a test/file:line row with no quoted evidence (a, refusal=qa-verdict-quote-missing) or a quote that is not on the cited line (b, refusal=qa-verdict-quote-not-found)"
  teardown
}

# =============================================================================
# CASE — A TABLE OF ONLY UNQUOTED-KIND ROWS REFUSES (qa-verdict-no-observed); one quoted-kind row
# beside them lands. Kinds: kit_qa_evidence_kinds in scripts/lib/qa-gate.sh. The line its Next names
# lands when cited: the branch's code with CODE_GLOBS empty (a), the question file's with it declared (c).
# =============================================================================
case_finish_pr_qa_verdict_unquoted_kinds_only_refuses() {
  cf_reset
  make_sandbox

  # (a) every AC row is gate-diff: a real, non-placeholder pointer, nothing the gate can check.
  local ida="$SB_PREFIX-690"
  seed_issue dev_complete "$ida" gateonly chore "Only gate-diff rows" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-gateonly.md"
  perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/| AC1 | PASS | gate-diff | verify.sh was green before and after |/' "$fa"
  grep -qF '| AC1 | PASS | gate-diff |' "$fa" \
    || _fixture_die "case_finish_pr_qa_verdict_unquoted_kinds_only_refuses: (a) the gate-diff-only row was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE690A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a table of only gate-diff rows — finish-pr.sh exited 0"
  origin_has_path "CHANGE690A.txt" && cf "(a) the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$ida-gateonly.md" && cf "(a) the card advanced despite the refusal"
  grep -q 'refusal=qa-verdict-no-observed' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-no-observed: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null)"
  case "$out" in *"question file's line"*) cf "(a) CODE_GLOBS is empty and the Next names the question file's line, which the branch tip may not hold" ;; *"a table of ruling rows cites a line of the branch's code"*) : ;; *) cf "(a) the Next does not name the branch's code: $(printf '%s' "$out" | grep '^Next:' | cut -c1-500)" ;; esac
  perl -i -pe 's/^(\| AC1 \| PASS \| gate-diff \| .*) \|$/$1; CHANGE690A.txt:1 "a real change" |/' "$fa"
  publish_sandbox
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$ida-gateonly.md"; } || cf "(a) the row ended as the Next says does not land (exit $rc): $(printf '%s' "$out" | tail -8 | tr '\n' '|')"

  # (b) CONTROL: the same gate-diff row beside one file:line row that quotes the cited line lands.
  local idb="$SB_PREFIX-691"
  seed_issue dev_complete "$idb" mixed chore "A gate-diff row beside a quoted row" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-mixed.md"
  local ac2="- [ ] AC2 — a second criterion, graded by a quoted line." ac2l
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC2 — a second criterion, graded by a quoted line./' "$fb"
  ac2l="$(grep -nF -- "$ac2" "$fb" | head -1 | cut -d: -f1)"
  [ -n "$ac2l" ] || _fixture_die "case_finish_pr_qa_verdict_unquoted_kinds_only_refuses: (b) the AC2 bullet was not planted"
  perl -i -pe 's#^\| AC1 \| PASS \| test \|.*\|$#| AC1 | PASS | gate-diff | verify.sh was green before and after |\n| AC2 | PASS | file:line | ARCHIVE.md:1 "condensed index of completed issues" |#' "$fb"
  grep -qF "| AC2 | PASS | file:line |" "$fb" \
    || _fixture_die "case_finish_pr_qa_verdict_unquoted_kinds_only_refuses: (b) the mixed table was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE690B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a gate-diff row beside a quoted file:line row — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
  origin_has_path "progress/qa_complete/$idb-mixed.md" || cf "(b) the card did not advance to qa_complete/"

  # (c) CODE_GLOBS declared, one ruling row, its question answered on the trunk after the branch was cut.
  local idc="$SB_PREFIX-692" q=dev/questions/c-ask.md fc ln
  git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "CHANGE*"'; _qvr_project dev/questions/
  seed_issue dev_complete "$idc" ruled chore "Only a ruling row" "feature/$idc-work"; fc="$SB_WORK/progress/dev_complete/$idc-ruled.md"
  publish_sandbox
  seed_branch "$idc" work CHANGE692.txt
  mkdir -p "$SB_WORK/dev/questions"; _qvr_q "$idc" text > "$SB_WORK/$q"; ln="$(grep -n 'Yes, drop it' "$SB_WORK/$q" | cut -d: -f1)"
  KIT_ROW="| AC1 | PASS | ruling | $q $(git -C "$SB_WORK" hash-object "$SB_WORK/$q") |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$fc"
  publish_sandbox
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/finish-pr.sh" "$idc" 2>&1 )"
  grep -q 'refusal=qa-verdict-no-observed' "$SB_TMP/rec-c"/*.tsv 2>/dev/null || cf "(c) a table of one ruling row is not refused qa-verdict-no-observed: $(printf '%s' "$out" | head -4 | tr '\n' '|')"
  case "$out" in *"a table of ruling rows, the question file's line with the answer"*) : ;; *) cf "(c) the Next does not name the question file's line: $(printf '%s' "$out" | grep '^Next:' | cut -c1-500)" ;; esac
  KIT_END="; $q:$ln \"Yes, drop it.\" |" perl -i -pe 's/^(\| AC1 \| PASS \| ruling \| .*) \|$/$1$ENV{KIT_END}/' "$fc"
  publish_sandbox
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$idc" 2>&1 )"; rc=$?
  { [ "$rc" -eq 0 ] && origin_has_path "progress/qa_complete/$idc-ruled.md"; } || cf "(c) the row ended as the Next says does not land (exit $rc): $(printf '%s' "$out" | tail -8 | tr '\n' '|')"

  finish "finish-pr.sh refuses a landing whose QA Verdict table has no test/file:line row (a, refusal=qa-verdict-no-observed) and lands one that has a quoted row beside its gate-diff row (b)"
  teardown
}

# =============================================================================
# CASE — EVERY STOCK NON-ANSWER IS REFUSED AS A PLACEHOLDER, WHOLE-CELL, CASE-INSENSITIVE, NOT
# JUST THE TEMPLATE'S OWN '<placeholder>' TOKEN.
# =============================================================================
case_finish_pr_qa_verdict_placeholder_forms_refuse() {
  cf_reset
  make_sandbox

  local forms=('n/a' 'NA' 'None' 'TBD' 'see above' 'SEE BELOW' '-' '—' 'x' '...' '?' '<anything>')
  local n=680
  local form id f out rc
  for form in "${forms[@]}"; do
    id="$SB_PREFIX-$n"
    seed_issue dev_complete "$id" "ph$n" chore "Placeholder form '${form}'" "feature/$id-work"
    f="$SB_WORK/progress/dev_complete/$id-ph$n.md"
    perl -i -pe "s#^\\| AC1 \\| PASS \\| test \\|.*\\|\$#| AC1 | PASS | test | ${form} |#" "$f"
    publish_sandbox
    seed_branch "$id" work "CHANGE${n}.txt"

    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$n" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "'${form}' — finish-pr.sh exited 0"
    origin_has_path "CHANGE${n}.txt" && cf "'${form}' — the branch was merged before the refusal"
    grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
      || cf "'${form}' — no progress record carries refusal=qa-verdict-evidence-missing"
    n=$((n+1))
  done

  finish "finish-pr.sh refuses a landing whose QA Verdict pointer cell is a stock non-answer (n/a, na, none, tbd, see above, see below, -, —, x, ..., ?, or any <...> span — case-insensitive, whole cell) with a refusal=qa-verdict-evidence-missing record"
  teardown
}

# =============================================================================
# CASE — AN AC BULLET USING A HYPHEN OR COLON SEPARATOR (not only the em-dash separator) IS READ INTO THE POPULATION, so an AC hiding behind either
# separator with no table row still refuses, instead of shipping silently.
# =============================================================================
case_finish_pr_qa_verdict_ac_separator_forms_refuse() {
  cf_reset
  make_sandbox

  # AC7 with a hyphen separator, AC8 with a colon separator — both missing their own table row.
  local id="$SB_PREFIX-692"
  seed_issue dev_complete "$id" seps chore "AC7 (hyphen) and AC8 (colon) have no table row" "feature/$id-work"
  local f="$SB_WORK/progress/dev_complete/$id-seps.md"
  # ^...$ anchors to the bullet's OWN line, never the QA Verdict row that quotes this text verbatim.
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC7 - a criterion separated by a hyphen, with no QA Verdict row.\n- [ ] AC8: a criterion separated by a colon, with no QA Verdict row./' "$f"
  grep -qF 'AC7 - a criterion' "$f" && grep -qF 'AC8: a criterion' "$f" \
    || _fixture_die "case_finish_pr_qa_verdict_ac_separator_forms_refuse: AC7/AC8 bullets were not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE692.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "AC7 (hyphen) and AC8 (colon) with no table rows — finish-pr.sh exited 0"
  case "$out" in *AC7*AC8*|*AC8*AC7*) : ;; *) cf "the refusal does not name both AC7 and AC8: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "CHANGE692.txt" && cf "the branch was merged before the refusal"
  grep -q 'refusal=qa-verdict-ac-mismatch' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-ac-mismatch: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null)"

  finish "finish-pr.sh reads an AC bullet separated by a hyphen or a colon (not only the em-dash) into the one-for-one population, so AC7 (hyphen) and AC8 (colon) with no QA Verdict row both refuse the landing, naming both, with a refusal=qa-verdict-ac-mismatch record"
  teardown
}

# =============================================================================
# CASE — A CHECKLIST BULLET INSIDE A CODE FENCE IS AN EXAMPLE, NOT AN AC: THE TABLE NEEDS NO ROW FOR IT.
# The stray-bullet check already skips a fenced line; the id reader
# the table is matched against did too late. The id reader keeps reading the whole body above the table
# (not only '## Acceptance Criteria'), because a refactor or bug card keeps its criteria under another
# heading. Rows: (a) a fenced example 'AC12' beside the real AC1 lands with a one-row table (a ~~~ fence
# too); (b) the same bullet outside a fence is refused naming AC12; (c) a bullet under '## Context' is
# still an AC and is refused; (d) the bullet-text readers skip a fenced bullet that precedes the real one.
# RED FIRST: (a) is refused qa-verdict-ac-mismatch while a fenced bullet is an id.
# =============================================================================
case_finish_pr_qa_verdict_a_fenced_example_bullet_is_not_an_ac() {
  cf_reset
  make_sandbox
  local out rc id f

  # (a) a fenced example, backtick and tilde.
  id="$SB_PREFIX-844"
  seed_issue dev_complete "$id" fenced chore "A fenced example AC" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-fenced.md"
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n\nAn AC is written like this:\n\n```\n- [ ] AC12 — an example with no QA Verdict row.\n```\n\n~~~\n1. [ ] AC13 — a second example.\n~~~/' "$f"
  grep -qF 'AC12 — an example' "$f" || _fixture_die "case_finish_pr_qa_verdict_a_fenced_example_bullet_is_not_an_ac: (a) the fenced example was not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE844A.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a fenced example bullet was read as an AC — finish-pr.sh exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$id-fenced.md" || cf "(a) the card did not advance to qa_complete/"
  teardown

  # (b) the same bullet, unfenced: still an AC with no row.
  make_sandbox
  id="$SB_PREFIX-845"
  seed_issue dev_complete "$id" unfenced chore "The same example, unfenced" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-unfenced.md"
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC12 — an example with no QA Verdict row./' "$f"
  grep -qF 'AC12 — an example' "$f" || _fixture_die "case_finish_pr_qa_verdict_a_fenced_example_bullet_is_not_an_ac: (b) AC12 was not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE844B.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) an unfenced AC12 with no table row — finish-pr.sh exited 0"
  case "$out" in *AC12*) : ;; *) cf "(b) the refusal does not name AC12: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown

  # (c) a checklist bullet outside '## Acceptance Criteria' and outside a fence is still graded.
  make_sandbox
  id="$SB_PREFIX-846"
  seed_issue dev_complete "$id" context chore "A bullet under Context" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-context.md"
  perl -i -pe 's/^(## Acceptance Criteria)$/## Context\n\n- [ ] AC12 — a criterion kept under another heading.\n\n$1/' "$f"
  grep -qF 'AC12 — a criterion' "$f" || _fixture_die "case_finish_pr_qa_verdict_a_fenced_example_bullet_is_not_an_ac: (c) AC12 was not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE844C.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a graded bullet outside '## Acceptance Criteria' with no table row — finish-pr.sh exited 0"
  case "$out" in *AC12*) : ;; *) cf "(c) the refusal does not name AC12: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  # (d) the reader of a bullet's own text skips a fenced line too: a fenced 'AC1' before the real one is not AC1's wording.
  local body got_t got_b
  body="$(printf '%s\n' '```' '- [ ] AC1 — the fenced wording.' '```' '- [ ] AC1 — the real wording.' '  and its continuation.')"
  got_t="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_bullet_text "$2" AC1' _ "$REAL_SCRIPTS" "$body" 2>&1)"
  got_b="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_bullet_block "$2" AC1' _ "$REAL_SCRIPTS" "$body" 2>&1)"
  [ "$got_t" = "the real wording." ] || cf "(d) the bullet text of AC1 read '$got_t' where the fenced example precedes the real bullet: want 'the real wording.'"
  [ "$got_b" = "the real wording. and its continuation." ] || cf "(d) the bullet block of AC1 read '$got_b': want 'the real wording. and its continuation.'"

  finish "a checklist bullet inside a code fence (backtick or tilde) is an example and needs no QA Verdict row (a); the same bullet outside a fence is refused naming it (b), and so is one outside '## Acceptance Criteria' (c), because the id reader reads the whole body above the table; the reader of a bullet's own text skips a fenced line too (d)"
  teardown
}


# _fence_shape_ids <name> — the ids the core reads from that shape: the set CommonMark's fence rule gives, written
# out here.
_fence_shape_ids() {
  case "$1" in
    nested-tilde|longer-outer|in-item|tab-indented|inline-span|trailing-text) echo "AC1 AC2" ;;
    four-indented) echo "AC1 AC2 AC3" ;;
    unclosed) echo "AC1" ;;
    item-four|item-five|item-tab|top-tab|top-tab-code) echo "AC1 AC2" ;;
    item-unclosed) echo "AC1 AC3" ;;
    quote-fence|quote-open|deep-nested|deep-unclosed|frontmatter|doctest|shell-continue|gt-in-fence|quote-item-open|quote-bare-end) echo "AC1 AC2" ;;
    ten-item) echo "AC1 AC3 AC4" ;;
    item-fence|item-tilde-open|numbered-fence|item-quote-fence|ten-quote-fence|two-markers|quote-item-fence|item-task-box|item-code-five|item-info-tick|item-ends-quote-fence) echo "AC1 AC2" ;;
    hr-dashes|hr-stars|quote-tab-card|quote-tab-body|quote-space-tab|quote-tab-two|marker-tab|quote-bare-gt|quote-blank-deep|quote-bare-same) echo "AC1 AC2" ;;
    quote-blank-hole) echo "AC1 AC2 AC9" ;;
    context-open) echo "" ;;
  esac
}

# =============================================================================
# CASE — THE FENCE RULE IS COMMONMARK'S: an opener indented by at most three spaces (relative to the item, inside a
# list item, so an AC's own fence may sit deeper), a closer of the same
# character at least as long with nothing after it, no backtick in a backtick fence's info string; an unclosed fence
# runs to the end of the card. One rule for the id reader, the bullet readers and the section reader.
# Rows: each shape's ids against the expected set (a module's reader case may read the
# same shapes); (r) the fence flags mark every line after an unclosed fence as inside it; (s) they mark a
# '## Out of Scope' inside a longer outer fence as inside it; (t) a fence an AC's item holds, up to six columns in (four
# spaces, five, a tab), hides the checklist-looking line it holds from the stray check; (u) a fence never closed is
# found, by the line that opened it, in a card where it sits in an item, in Context or at the top level, and in none
# of the cards that close theirs; a tab line after a lazy line is in the item (top-tab: a fence the next item ends),
# and one after a blank and a top-level paragraph is indented code (top-tab-code: no fence).
# RED FIRST: nested-tilde, four-indented, tab-indented, inline-span, trailing-text and longer-outer read other ids
# under a plain any-indent toggle.
# =============================================================================
case_qa_gate_fence_rule_shapes() {
  cf_reset
  local shape want got
  for shape in $_fence_shapes; do
    want="$(_fence_shape_ids "$shape")"
    got="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_ids "$2"' _ "$REAL_SCRIPTS" "$(_fence_shape "$shape")" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
    [ "$got" = "$want" ] || cf "($shape) the core reads the ids '$got' from this shape: want '$want'"
  done
  # (x) the fence lines themselves, for the shapes CommonMark answers in flags: a reader can hide an AC with no refusal
  # and show the same ids, so the ids above do not say
  local cm want_f got_f
  for shape in $_fence_shapes; do
    cm="$(_fence_shape_cm "$shape")"; [ -n "$cm" ] || continue
    want_f="${cm%% *}"
    got_f="$(_fence_shape "$shape" | bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_fence_flags' _ "$REAL_SCRIPTS" 2>&1 | tr -d '\n')"
    [ "$got_f" = "$want_f" ] || cf "(x, $shape) the core reads the fence lines as '$got_f': CommonMark has '$want_f'"
  done
  # the fence flags, line by line: 1 for a fence delimiter or a line inside one
  local f="\`\`\`" flags
  flags="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; printf "%s\n" "$2" "## Out of Scope" "- x" | _qav_fence_flags | tr "\n" " "' _ "$REAL_SCRIPTS" "$f" 2>&1)"
  [ "$flags" = "1 1 1 " ] || cf "(r) a heading after an unclosed fence is not flagged as inside it: flags '$flags', want '1 1 1 '"
  flags="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; printf "%s\n" "\`\`\`\`" "\`\`\`" "## Out of Scope" "\`\`\`" "\`\`\`\`" "## Activity" | _qav_fence_flags | tr "\n" " "' _ "$REAL_SCRIPTS" 2>&1)"
  [ "$flags" = "1 1 1 1 1 0 " ] || cf "(s) a heading inside a longer outer fence is not flagged as inside it: flags '$flags', want '1 1 1 1 1 0 '"
  # a '>' line that ends an item, and the item's fence with it, is read again as a quote, so it opens a fence there
  flags="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; printf "%s\n" "- \`\`\`" "> \`\`\`" "> x" "> \`\`\`" "after" | _qav_fence_flags | tr "\n" " "' _ "$REAL_SCRIPTS" 2>&1)"
  [ "$flags" = "1 1 1 1 0 " ] || cf "(y) the fence in a quote that ends an item's fence is not read: flags '$flags', want '1 1 1 1 0 '"
  # (t) a fence inside an AC's item, deeper than three spaces, hides what it holds from the stray check
  local st
  for shape in item-four item-five item-tab deep-nested ten-item quote-fence; do
    st="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_stray_bullets "$2"' _ "$REAL_SCRIPTS" "$(_fence_shape "$shape")" 2>&1)"
    [ -z "$st" ] || cf "(t, $shape) a checklist-looking line inside an AC item's fence is a stray: $st"
  done
  # (u) the line that opened a fence nothing closes
  local ul wantl
  for shape in $_fence_shapes item-unclosed; do
    ul="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_unclosed_fence "$2"' _ "$REAL_SCRIPTS" "$(_fence_shape "$shape")" 2>&1)"
    cm="$(_fence_shape_cm "$shape")"
    if [ -n "$cm" ]; then case "$cm" in *' '*) wantl="${cm#* }" ;; *) wantl="" ;; esac
    else case "$shape" in
      unclosed|context-open|item-unclosed|quote-open|deep-unclosed|quote-item-open) wantl="$(_fence_shape "$shape" | grep -n '^[ >]*```' | head -1 | cut -d: -f1)" ;;
      # a lazy line keeps AC1's item, so the tab line, two columns past its text, opens a fence there that AC2's item ends:
      # markdown-it's commonmark preset reads one fence token in the item, ended unclosed (top-tab-code is the top-level tab)
      top-tab) wantl="$(_fence_shape "$shape" | grep -n "$(printf '\t')\`\`\`" | head -1 | cut -d: -f1)" ;;
      four-indented|tab-indented) continue ;;   # an item's fence the next item ends: found too, by the first opener
      *) wantl="" ;;
    esac; fi
    [ "${ul%% *}" = "$wantl" ] || cf "(u, $shape) the unclosed fence is reported at line '$ul': want '$wantl'"
  done
  # (v) the line a container ended a fence on: the unclosed fence's second number is the first line past the item or
  # quote that held it, and a fence the text ends on has none; (w) the refusal names that line, and says to indent
  local uo ue wante msg
  for shape in unclosed item-unclosed quote-open deep-unclosed quote-item-open top-tab; do
    read -r uo ue <<< "$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_unclosed_fence "$2"' _ "$REAL_SCRIPTS" "$(_fence_shape "$shape")" 2>&1)"
    case "$shape" in
      unclosed) wante="" ;;
      quote-open) wante="$(_fence_shape "$shape" | grep -n '^$' | tail -1 | cut -d: -f1)" ;;   # a quote ends on the first line without '>': the blank one
      *) wante="$(_fence_shape "$shape" | grep -n '^- \[ \] AC' | tail -1 | cut -d: -f1)" ;;
    esac
    [ "$ue" = "$wante" ] || cf "(v, $shape) the line the container ended the fence on is '$ue': want '$wante'"
  done
  read -r uo ue <<< "$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_unclosed_fence "$2"' _ "$REAL_SCRIPTS" "$(_fence_shape quote-open)" 2>&1)"
  msg="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_refuse_unclosed_fence X-1 "$2"' _ "$REAL_SCRIPTS" "$uo $ue" 2>&1)"
  case "$msg" in *"opens on line $uo inside a list item or quote that ends on line $ue"*) : ;; *) cf "(w) the refusal for a fence its quote ended does not name lines $uo and $ue: $(printf '%s' "$msg" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$msg" in *"Next:"*"'>' markers"*) : ;; *) cf "(w) the Next: for a fence its quote ended does not name the '>' markers: $(printf '%s' "$msg" | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "the fence rule reads these shapes the way CommonMark does (a ~~~ block holding a backtick line, a longer outer fence, an unclosed fence, a four-space and a tab indent, an inline span, a closing line with trailing text, a fence inside a list item, an unclosed fence in Context, and a fence four spaces, five spaces and a tab deep inside an AC item), the fence flags mark a heading after an unclosed fence, and one inside a longer outer fence, as inside it, a checklist-looking line inside an AC item's deep fence is no stray, and the line that opened a fence nothing closes is found"
}

# =============================================================================
# CASE — AN AC'S BULLET TEXT, as _qav_ac_bullet_block reads it, is its list item. Pairs of old and new bodies:
# equal for a blank line inserted inside the item, a re-wrap, a dedent into a lazy line, a CRLF file with a
# whitespace-only line, a changed paragraph after the item, a next bullet's change; different for a changed
# word, a fenced body, an added lazy line, an added blank-separated paragraph, an HTML comment.
# RED FIRST: the block ends at a blank line, an unindented line or a fence, so the fenced body and the lazy and
# paragraph rows read equal, and the blank-line and dedent rows read different.
# =============================================================================
case_qa_gate_ac_bullet_block_is_the_list_item() {
  cf_reset
  local f="\`\`\`" n=0 a b ta tb row
  _blk() { bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_bullet_block "$2" AC1' _ "$REAL_SCRIPTS" "$1" 2>&1; }
  _pair() {  # <want same|diff> <label> <old> <new>
    ta="$(_blk "$3")"; tb="$(_blk "$4")"
    if [ "$1" = same ]; then [ "$ta" = "$tb" ] || cf "($2) read as a change: '$ta' vs '$tb'"
    else [ "$ta" != "$tb" ] || cf "($2) read as no change: '$ta'"; fi
  }
  local line='- [ ] AC1 — the response is:'
  _pair same "blank line inserted" "$(printf '%s\n%s' "$line" "  only when beta.")" "$(printf '%s\n\n%s' "$line" "  only when beta.")"
  _pair same "re-wrap" "$(printf '%s\n%s' "$line" "  only when beta.")" "$(printf '%s\n%s\n%s' "$line" "  only when" "  beta.")"
  _pair same "dedent into a lazy line" "$(printf '%s\n%s' "$line" "  only when beta.")" "$(printf '%s\n%s' "$line" "only when beta.")"
  _pair same "CRLF with a whitespace-only line, then a paragraph" "$(printf '%s\r\n%s\r\n' "$line" "  only when beta.")" "$(printf '%s\r\n%s\r\n   \r\n%s\r\n' "$line" "  only when beta." "Notes.")"
  _pair same "a plain list item after the item changed" "$(printf '%s\n%s' "$line" "- note one")" "$(printf '%s\n%s' "$line" "- note two")"
  _pair same "a heading after the item changed" "$(printf '%s\n%s' "$line" "### Notes one")" "$(printf '%s\n%s' "$line" "### Notes two")"
  _pair same "a quote after the item changed" "$(printf '%s\n%s' "$line" "> note one")" "$(printf '%s\n%s' "$line" "> note two")"
  _pair same "a paragraph after the item changed" "$(printf '%s\n\n%s' "$line" "Notes one.")" "$(printf '%s\n\n%s' "$line" "Notes two.")"
  _pair same "the next bullet changed" "$(printf '%s\n%s' "$line" "- [ ] AC2 — one.")" "$(printf '%s\n%s' "$line" "- [ ] AC2 — two.")"
  _pair same "a comment block after the item changed" "$(printf '%s\n%s' "$line" "<!-- note one -->")" "$(printf '%s\n%s' "$line" "<!-- note two -->")"
  _pair diff "a checklist-looking line in a fenced body changed" "$(printf '%s\n%s\n%s\n%s' "$line" "  $f" "  - [ ] step one" "  $f")" "$(printf '%s\n%s\n%s\n%s' "$line" "  $f" "  - [ ] step two" "  $f")"
  _pair diff "a quoted AC's continuation changed" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — the response is:' '>   only when beta.' '> - [ ] AC2 — x')" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — the response is:' '>   only when NOT beta.' '> - [ ] AC2 — x')"
  _pair diff "a quote nested in the item changed" "$(printf '%s\n%s\n%s' '- [ ] AC1 — the banner reads:' '  > Your session expired.' '- [ ] AC2 — x')" "$(printf '%s\n%s\n%s' '- [ ] AC1 — the banner reads:' '  > Your session has ended.' '- [ ] AC2 — x')"
  _pair diff "a quote nested in a quoted AC changed" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — one' '>   > inner one' '- [ ] AC2 — x')" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — one' '>   > inner two' '- [ ] AC2 — x')"
  _pair diff "a fence nested in a quoted AC changed" "$(printf '%s\n%s\n%s\n%s\n%s' '> - [ ] AC1 — one' ">   $f" '>   code one' ">   $f" '- [ ] AC2 — x')" "$(printf '%s\n%s\n%s\n%s\n%s' '> - [ ] AC1 — one' ">   $f" '>   code two' ">   $f" '- [ ] AC2 — x')"
  _pair same "the bullet after a nested quote changed" "$(printf '%s\n%s\n%s' "$line" '  > a banner' '- [ ] AC2 — one')" "$(printf '%s\n%s\n%s' "$line" '  > a banner' '- [ ] AC2 — two')"
  _pair diff "a doctest line in the item's fence changed" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" "  ${f}python" '  >>> f(2)' '  4' "  $f")" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" "  ${f}python" '  >>> f(2)' '  5' "  $f")"
  _pair same "a line under the closing fence of an item that holds a quote changed" "$(printf '%s\n%s\n%s\n%s\n%s\n%s' '- [ ] AC1 — the banner reads:' '  > Your session expired.' "  $f" '  GET /session -> 401' "  $f" 'Trailing note.')" "$(printf '%s\n%s\n%s\n%s\n%s\n%s' '- [ ] AC1 — the banner reads:' '  > Your session expired.' "  $f" '  GET /session -> 401' "  $f" 'Trailing note, edited.')"
  _pair same "a line of bare quote markers ends the item" "$line" "$(printf '%s\n%s\n%s' "$line" '>' '  > y')"
  _pair diff "a list-looking line four columns past a quoted AC's container is a lazy line, and it changed" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — x' '      - not a list, lazy' '- [ ] AC2 — y')" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — x' '      - not a list, edited' '- [ ] AC2 — y')"
  _pair diff "a fence-looking line four columns past a quoted AC's container is a lazy line, and it changed" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — x' "        $f" '- [ ] AC2 — y')" "$(printf '%s\n%s\n%s' '> - [ ] AC1 — x' "        $f changed" '- [ ] AC2 — y')"
  _pair diff "a nested sub-item changed" "$(printf '%s\n%s\n%s' "$line" '  - [ ] step one' '- [ ] AC2 — x')" "$(printf '%s\n%s\n%s' "$line" '  - [ ] step two' '- [ ] AC2 — x')"
  _pair diff "a lazy line starting with a number other than 1 changed" "$(printf '%s\n%s' "$line" '14. only when beta.')" "$(printf '%s\n%s' "$line" '14. only when NOT beta.')"
  _pair same "a line starting 1. after the item changed (it opens a list)" "$(printf '%s\n%s' "$line" '1. note one')" "$(printf '%s\n%s' "$line" '1. note two')"
  _pair diff "a word changed" "$(printf '%s\n%s' "$line" "  only when beta.")" "$(printf '%s\n%s' "$line" "  only when NOT beta.")"
  _pair diff "a fenced body changed" "$(printf '%s\n%s\n%s\n%s' "$line" "  $f" "  200 OK" "  $f")" "$(printf '%s\n%s\n%s\n%s' "$line" "  $f" "  500 Error" "  $f")"
  _pair diff "a fenced body with a blank line and an unindented-looking heading changed" "$(printf '%s\n%s\n%s\n%s\n%s\n%s' "$line" "  $f" "  a" "" "  # b" "  $f")" "$(printf '%s\n%s\n%s\n%s\n%s\n%s' "$line" "  $f" "  a" "" "  # c" "  $f")"
  _pair diff "a lazy line added" "$line" "$(printf '%s\n%s' "$line" "Only when beta.")"
  _pair diff "a blank-separated indented paragraph added" "$line" "$(printf '%s\n\n%s' "$line" "  Another paragraph.")"
  _pair diff "an HTML comment added" "$(printf '%s\n%s' "$line" "  only when beta.")" "$(printf '%s\n%s' "$line" "  only when beta. <!-- x -->")"
  # An ordered AC list: a sibling of the AC's own list ends the item whatever its number; a line that is no sibling stays in it.
  local n1='1. [ ] AC1 — x'
  _pair same "a numbered sibling after a numbered AC changed" "$(printf '%s\n%s' "$n1" '2. [ ] AC2 — one')" "$(printf '%s\n%s' "$n1" '2. [ ] AC2 — two')"
  _pair same "the third item of a numbered list changed" "$(printf '%s\n%s\n%s' "$n1" '2. [ ] AC2 — two' '3. [ ] AC3 — one')" "$(printf '%s\n%s\n%s' "$n1" '2. [ ] AC2 — two' '3. [ ] AC3 — two')"
  _pair same "a numbered sibling added after a numbered AC" "$n1" "$(printf '%s\n%s' "$n1" '2. [ ] AC2 — y')"
  _pair same "a sibling of a ')' list changed" "$(printf '%s\n%s' '1) [ ] AC1 — x' '2) [ ] AC2 — one')" "$(printf '%s\n%s' '1) [ ] AC1 — x' '2) [ ] AC2 — two')"
  _pair same "a numbered line that is no checklist item, after a numbered AC, changed" "$(printf '%s\n%s' "$n1" '2. note one')" "$(printf '%s\n%s' "$n1" '2. note two')"
  _pair same "a numbered sibling of a quoted numbered AC changed" "$(printf '%s\n%s' '> 1. [ ] AC1 — x' '> 2. [ ] AC2 — one')" "$(printf '%s\n%s' '> 1. [ ] AC1 — x' '> 2. [ ] AC2 — two')"
  _pair same "a numbered sibling after a continuation line of a numbered AC changed" "$(printf '%s\n%s\n%s' "$n1" '   the first condition.' '2. [ ] AC2 — one')" "$(printf '%s\n%s\n%s' "$n1" '   the first condition.' '2. [ ] AC2 — two')"
  _pair diff "a continuation line of a numbered AC changed" "$(printf '%s\n%s\n%s' "$n1" '   the first condition.' '2. [ ] AC2 — y')" "$(printf '%s\n%s\n%s' "$n1" '   the first condition, widened.' '2. [ ] AC2 — y')"
  _pair diff "a numbered line indented to a numbered AC's text, after a nested item, changed" "$(printf '%s\n%s\n%s' "$n1" '   - [ ] step' '   2. note one')" "$(printf '%s\n%s\n%s' "$n1" '   - [ ] step' '   2. note two')"
  _pair diff "a lazy line opening with a year, under a bullet AC, changed" "$(printf '%s\n%s' "$line" '2024. was the year')" "$(printf '%s\n%s' "$line" '2025. was the year')"
  _pair diff "a lazy line with the other delimiter, under a numbered AC, changed" "$(printf '%s\n%s' "$n1" '14) only when beta.')" "$(printf '%s\n%s' "$n1" '14) only when NOT beta.')"
  _pair diff "an unquoted numbered line after a quoted numbered AC is a lazy line, and it changed" "$(printf '%s\n%s' '> 1. [ ] AC1 — x' '2. only when beta.')" "$(printf '%s\n%s' '> 1. [ ] AC1 — x' '2. only when NOT beta.')"
  # A thematic break, a setext underline and an HTML block start (CommonMark's types 1 to 6) end the item's paragraph, so the
  # line after one is no lazy line of it; '===' is no underline from a lazy position, and an HTML start of type 7 ('<span>')
  # cannot interrupt a paragraph, so each of those lines stays in the item.
  local hl='- [ ] AC1 — last.' hb
  for hb in '---' '***' '___' '- - -'; do
    _pair same "a line after a '$hb' directly under the AC changed" "$(printf '%s\n%s\n%s' "$hl" "$hb" 'Footer text.')" "$(printf '%s\n%s\n%s' "$hl" "$hb" 'Footer text, edited.')"
  done
  _pair same "a line after an underline indented to the item changed" "$(printf '%s\n%s\n%s' "$hl" '  ---' 'Footer text.')" "$(printf '%s\n%s\n%s' "$hl" '  ---' 'Footer text, edited.')"
  _pair diff "a line after '===' under the AC is a lazy line, and it changed" "$(printf '%s\n%s\n%s' "$hl" '===' 'Footer text.')" "$(printf '%s\n%s\n%s' "$hl" '===' 'Footer text, edited.')"
  local hh
  for hh in '<div>' '<pre>' '<script>' '<DETAILS>' '<!DOCTYPE html>' '<?php x ?>' '<style>' '<![CDATA[' '</div>' '<p>'; do
    _pair same "a line after $hh directly under the AC changed" "$(printf '%s\n%s\n%s' "$line" "$hh" 'x')" "$(printf '%s\n%s\n%s' "$line" "$hh" 'y')"
    _pair same "the HTML start $hh itself, directly under the AC, changed" "$(printf '%s\n%s' "$line" "$hh a")" "$(printf '%s\n%s' "$line" "$hh b")"
  done
  _pair diff "a '<span>' line (type 7) under the AC is a lazy line, and it changed" "$(printf '%s\n%s' "$line" '<span> one')" "$(printf '%s\n%s' "$line" '<span> two')"
  _pair diff "a '<divx>' line (no such block name) under the AC is a lazy line, and it changed" "$(printf '%s\n%s' "$line" '<divx> one')" "$(printf '%s\n%s' "$line" '<divx> two')"
  # A lazy line two items down keeps the whole chain open, and a break or an HTML start under a nested item ends it
  _pair diff "a lazy line under a nested item stays in the AC, and it changed" "$(printf '%s\n%s\n%s' "$line" '  - sub' 'lazy one')" "$(printf '%s\n%s\n%s' "$line" '  - sub' 'lazy two')"
  # A lazy line keeps the item open, so a fence below it indented to the item's text is the item's, as
  # CommonMark reads it; a blank line and an unindented paragraph end the item, and the fence is not.
  _pair diff "a fence under a lazy line is the item's, and its body changed" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" 'lazy text.' "  $f" '  body one' "  $f")" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" 'lazy text.' "  $f" '  body two' "  $f")"
  _pair same "a fence under a blank-separated unindented paragraph is not the item's, and its body changed" "$(printf '%s\n\n%s\n%s\n%s\n%s' "$line" 'Notes.' "  $f" '  body one' "  $f")" "$(printf '%s\n\n%s\n%s\n%s\n%s' "$line" 'Notes.' "  $f" '  body two' "  $f")"
  _pair same "a line after an HTML start under a nested item changed" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" '  - sub' '    - subsub' '<div>' 'x')" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" '  - sub' '    - subsub' '<div>' 'y')"
  _pair same "a line after a break under a nested item changed" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" '  - sub' '    - subsub' '---' 'foo')" "$(printf '%s\n%s\n%s\n%s\n%s' "$line" '  - sub' '    - subsub' '---' 'bar')"
  finish "an AC's bullet text is its list item: equal for a blank line inserted inside it, a re-wrap, a dedent into a lazy line, a CRLF file with a whitespace-only line, a paragraph after it and the next bullet; different for a changed word, a changed fenced body, an added lazy line, an added blank-separated paragraph and an added HTML comment"
}

# =============================================================================
# CASE — A FENCE NEVER CLOSED ABOVE '## QA Verdict' IS REFUSED BY ITS LINE, AND A FENCE AN AC'S ITEM HOLDS LANDS.
# (a) a card whose AC1 item opens a fence nothing closes, with a criterion below it that nobody grades, is refused
# before the merge naming the line the fence opened on and saying to close it (refusal=forks-ac-unclosed-fence), and
# not as a card with no criterion, also when the fence sits in Context and hides every criterion (e); (b) a fence indented four spaces, (c) five and (d) a tab, inside AC1's item and
# holding a checklist-looking line, lands with its one-row table; (f) a fence the list item holding it ends before it
# closes, as a traceback pasted at column 0 under a bullet does, is refused naming the line the item ended on, with a
# Next to indent the fence's lines and not to add a closer; (g) the same paste indented to the item's text lands.
# RED FIRST: (a) lands, with AC3 ungraded; (b), (c), (d) are refused forks-ac-ungraded for the line they hold.
# =============================================================================
case_finish_pr_qa_verdict_fence_in_an_ac_item() {
  cf_reset
  local out rc id f txt n

  # (a) the unclosed fence
  make_sandbox
  id="$SB_PREFIX-860"
  seed_issue dev_complete "$id" unclosed chore "An unclosed fence in an AC item" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-unclosed.md"
  txt="$(printf '%s\n%s\n%s' "  \`\`\`" '  make test' '- [ ] AC3 — a criterion nobody grades.')"
  NEWTXT="$txt" perl -i -pe 'BEGIN { $t = $ENV{NEWTXT} } s/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n$t/' "$f"
  grep -qF 'AC3 — a criterion nobody grades.' "$f" || _fixture_die "case_finish_pr_qa_verdict_fence_in_an_ac_item: (a) the unclosed fence was not planted"
  n="$(grep -n '^  ```' "$f" | head -1 | cut -d: -f1)"
  publish_sandbox
  seed_branch "$id" work CHANGE860.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a fence nothing closes hid AC3 and the card landed — finish-pr.sh exited 0"
  case "$out" in *"line $n"*) : ;; *) cf "(a) the refusal does not name line $n: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"Next:"*"close"*) : ;; *) cf "(a) the Next: does not say to close the fence: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  grep -q 'refusal=forks-ac-unclosed-fence' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=forks-ac-unclosed-fence: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "CHANGE860.txt" && cf "(a) the branch was merged before the refusal"
  teardown

  # (e) the fence in Context hides every criterion: the unclosed fence is the refusal, not a card with no criterion
  make_sandbox
  id="$SB_PREFIX-864"
  seed_issue dev_complete "$id" ctxopen chore "An unclosed fence in Context" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-ctxopen.md"
  perl -i -pe 's/^(## Acceptance Criteria)$/## Context\n\n```sh\nmake test\n\n$1/' "$f"
  grep -qF 'make test' "$f" || _fixture_die "case_finish_pr_qa_verdict_fence_in_an_ac_item: (e) the Context fence was not planted"
  publish_sandbox
  seed_branch "$id" work CHANGE864.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-e" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a fence in Context hid every criterion and the card landed — finish-pr.sh exited 0"
  case "$out" in *"Next:"*"quotes that heading, quote the heading without its leading '#'s"*) : ;; *) cf "(e) the Next: does not give the way out for a closed fence that quotes the heading: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  grep -q 'refusal=forks-ac-unclosed-fence' "$SB_TMP/rec-e"/*.tsv 2>/dev/null \
    || cf "(e) the refusal is not forks-ac-unclosed-fence: $(cat "$SB_TMP/rec-e"/*.tsv 2>/dev/null | cut -c1-200)"
  teardown

  # (f), (g) the BUG template's shape: a traceback pasted under a bullet, its first line at column 0
  local tb
  make_sandbox
  id="$SB_PREFIX-865"
  seed_issue dev_complete "$id" tbflush chore "A traceback at column 0 in a fence under a bullet" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-tbflush.md"
  perl -i -pe 's/^(## Acceptance Criteria)$/## Context\n\n- **Actual:** the import fails:\n  ```\nTraceback (most recent call last):\n  File "x.py", line 1\n  ```\n\n$1/' "$f"
  grep -qF 'Traceback (most recent call last):' "$f" || _fixture_die "case_finish_pr_qa_verdict_fence_in_an_ac_item: (f) the traceback was not planted"
  tb="$(grep -n '^Traceback' "$f" | head -1 | cut -d: -f1)"
  publish_sandbox
  seed_branch "$id" work CHANGE865.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-f" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(f) a fence its list item ends before closing landed — finish-pr.sh exited 0"
  case "$out" in *"ends on line $tb"*) : ;; *) cf "(f) the refusal does not name line $tb, where the item ends: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"Next:"*"indent"*) : ;; *) cf "(f) the Next: does not say to indent the fence's lines: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"holding only its backticks"*) cf "(f) the Next: still asks for a closing line, which does not close a fence its item ended" ;; esac
  teardown
  make_sandbox
  id="$SB_PREFIX-866"
  seed_issue dev_complete "$id" tbindent chore "The same traceback indented to the item's text" "feature/$id-work"
  f="$SB_WORK/progress/dev_complete/$id-tbindent.md"
  perl -i -pe 's/^(## Acceptance Criteria)$/## Context\n\n- **Actual:** the import fails:\n  ```\n  Traceback (most recent call last):\n    File "x.py", line 1\n  ```\n\n$1/' "$f"
  publish_sandbox
  seed_branch "$id" work CHANGE866.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-g" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(g) the traceback indented to the item, as the Next says, was refused — finish-pr.sh exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$id-tbindent.md" || cf "(g) the card did not advance to qa_complete/"
  teardown

  # (b), (c), (d) a deep fence inside the item
  local lbl ind
  for lbl in four five tab; do
    case "$lbl" in four) ind="    ";; five) ind="     ";; tab) ind="$(printf '\t')";; esac
    make_sandbox
    case "$lbl" in four) id="$SB_PREFIX-861";; five) id="$SB_PREFIX-862";; tab) id="$SB_PREFIX-863";; esac
    seed_issue dev_complete "$id" "fence$lbl" chore "A $lbl-column fence in an AC item" "feature/$id-work"
    f="$SB_WORK/progress/dev_complete/$id-fence$lbl.md"
    txt="$(printf '%s\n%s\n%s\n%s' '  The page shows:' "$ind\`\`\`" "$ind- [ ] step one" "$ind\`\`\`")"
    NEWTXT="$txt" perl -i -pe 'BEGIN { $t = $ENV{NEWTXT} } s/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n$t/' "$f"
    grep -qF -- '- [ ] step one' "$f" || _fixture_die "case_finish_pr_qa_verdict_fence_in_an_ac_item: ($lbl) the fenced step was not planted"
    publish_sandbox
    seed_branch "$id" work "CHANGE-$lbl.txt"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$lbl" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "($lbl) a checklist-looking line inside a fence in AC1's item was refused — finish-pr.sh exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    origin_has_path "progress/qa_complete/$id-fence$lbl.md" || cf "($lbl) the card did not advance to qa_complete/"
    teardown
  done

  finish "a fence never closed above the QA Verdict is refused by the line it opened on, with a Next: to close it and a countable refusal=forks-ac-unclosed-fence, before the merge; a fence indented four spaces, five or a tab inside an AC's item, holding a checklist-looking line, lands"
}

# =============================================================================
# CASE — A CARD HAND-MOVED INTO qa_complete/ WITH A FENCE NOTHING CLOSES IS REFUSED AT COMMIT TIME, BY ITS LINE.
# The pre-commit hook judges a hand move with the verdict-table reader, which reads the AC ids a fence hides;
# it refuses the fence first, as the landing does. (a) a fence opened in Context and never closed: refused, the
# output naming its line; (b) the same card with the fence closed commits.
# RED FIRST: (a) commits while the hook does not look for the fence.
# =============================================================================
case_pre_commit_refuses_a_hand_move_with_an_unclosed_fence() {
  cf_reset
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/pre-commit"
  [ -x "$hook" ] \
    || { skp "pre-commit refuses an unclosed fence on a hand move" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }
  local id="$SB_PREFIX-867" f W="$SB_WORK" out rc n
  seed_issue dev_complete "$id" fence chore "A hand move with an unclosed fence" "feature/$id-work"
  f="$W/progress/dev_complete/$id-fence.md"
  perl -i -pe 's/^(## Acceptance Criteria)$/## Context\n\n```sh\nmake test\n\n$1/' "$f"
  grep -qF 'make test' "$f" || _fixture_die "case_pre_commit_refuses_a_hand_move_with_an_unclosed_fence: the fence was not planted"
  n="$(grep -n '^```sh' "$f" | head -1 | cut -d: -f1)"
  publish_sandbox
  git -C "$W" mv "progress/dev_complete/$id-fence.md" progress/qa_complete/
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $id → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a hand move of a card with a fence nothing closes committed"
  case "$out" in *"line $n"*) : ;; *) cf "(a) the refusal does not name line $n: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  git -C "$W" reset -q --hard HEAD >/dev/null 2>&1
  perl -i -pe 's/^make test$/make test\n```/' "$f"
  git -C "$W" add "progress/dev_complete/$id-fence.md"; MSG_OK=1 git -C "$W" commit -q -m "[Dev] $id: close the fence" >/dev/null 2>&1
  git -C "$W" mv "progress/dev_complete/$id-fence.md" progress/qa_complete/
  out="$( cd "$W" && env -u MSG_OK git commit -q -m "[QA] $id → qa_complete: pass" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the same card with its fence closed was refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "a hand move into qa_complete/ of a card whose fence nothing closes is refused at commit time naming the fence's line (a), and the same card with the fence closed commits (b)"
  teardown
}

# _fmt_token <card number> — the verdict-cell spelling planted in that card.
_fmt_token() {
  case "$1" in
    811) printf '%s' '`FAIL_AC`' ;;
    812) printf '%s' '`FAIL_REGRESSION`' ;;
    813) printf '%s' '**FAIL_AC**' ;;
    814) printf '%s' 'FAIL_REGRESSION' ;;
    *)   printf '%s' '`PASS`' ;;
  esac
}

# =============================================================================
# CASE — A FAIL VERDICT WRITTEN THE WAY THE CARD TEMPLATES SHOW IT IS STILL A FAIL. The templates
# and the QA role doc write the verdict tokens in backticks; the gate strips them from the other
# cells, so it strips them here: `FAIL_AC`, `FAIL_REGRESSION` and **FAIL_AC** each refuse a PASS
# landing exactly as the bare token does, and a backticked `PASS` still lands. One sandbox per
# spelling, each in the roles' order: card seeded and planted, published, branch cut, landing run.
# =============================================================================
case_finish_pr_qa_verdict_fail_token_formatting_refuses() {
  cf_reset
  local n tok f out rc
  for n in 811 812 813 814 815; do
    tok="$(_fmt_token "$n")"
    make_sandbox
    seed_issue dev_complete "$SB_PREFIX-$n" fmt chore "Verdict spelling $n" "feature/$SB_PREFIX-$n-work"
    f="$SB_WORK/progress/dev_complete/$SB_PREFIX-$n-fmt.md"
    TOK="$tok" perl -i -pe 's/^(\| AC1 \| )PASS( \| test \|.*\|)$/$1.$ENV{TOK}.$2/e' "$f"
    grep -qF -- "| AC1 | ${tok} |" "$f" \
      || _fixture_die "case_finish_pr_qa_verdict_fail_token_formatting_refuses: the verdict ${tok} was not planted in $SB_PREFIX-$n"
    publish_sandbox
    seed_branch "$SB_PREFIX-$n" work "CHANGE$n.txt"

    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$SB_PREFIX-$n" 2>&1 )"; rc=$?
    if [ "$n" = 815 ]; then
      [ "$rc" -eq 0 ] || cf "a backticked PASS verdict — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
      origin_has_path "progress/qa_complete/$SB_PREFIX-$n-fmt.md" || cf "the card with a backticked PASS did not advance to qa_complete/"
    else
      [ "$rc" -ne 0 ] || cf "a verdict written ${tok} on a PASS landing — finish-pr.sh exited 0"
      grep -q 'refusal=qa-verdict-fail' "$SB_TMP/rec"/*.tsv 2>/dev/null \
        || cf "the verdict ${tok} left no refusal=qa-verdict-fail record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      origin_has_path "CHANGE$n.txt" && cf "the verdict ${tok}: the branch was merged before the refusal"
    fi
    teardown
  done

  finish "finish-pr.sh reads a verdict written in backticks or bold as the token it spells: \`FAIL_AC\`, \`FAIL_REGRESSION\` and **FAIL_AC** refuse a PASS landing with a refusal=qa-verdict-fail record, and a backticked \`PASS\` lands"
}

# _tok_token <card number> — the verdict-cell spelling planted in that card.
_tok_token() {
  case "$1" in
    841) printf '%s' 'FAIL' ;;
    842) printf '%s' 'Fail_AC' ;;
    843) printf '%s' 'FAILED' ;;
    844) printf '%s' '<placeholder>' ;;
    *)   printf '%s' '`PASS_AC_CORRECTED`' ;;
  esac
}

# =============================================================================
# CASE — A VERDICT CELL THAT IS NOT ONE OF THE FOUR TOKENS REFUSES (qa-verdict-token-invalid). The gate
# compares the cell with the four tokens exactly; a mistyped FAIL would otherwise read as a pass. FAIL,
# Fail_AC, FAILED and an unfilled placeholder each refuse a PASS landing with a record and leave the
# trunk untouched; a backticked PASS_AC_CORRECTED lands. One sandbox per spelling, each in the roles'
# order: card seeded and planted, published, branch cut, landing run.
# =============================================================================
case_finish_pr_qa_verdict_token_invalid_refuses() {
  cf_reset
  local n tok f out rc
  for n in 841 842 843 844 845; do
    tok="$(_tok_token "$n")"
    make_sandbox
    seed_issue dev_complete "$SB_PREFIX-$n" tok chore "Verdict token $n" "feature/$SB_PREFIX-$n-work"
    f="$SB_WORK/progress/dev_complete/$SB_PREFIX-$n-tok.md"
    TOK="$tok" perl -i -pe 's/^(\| AC1 \| )PASS( \| test \|.*\|)$/$1.$ENV{TOK}.$2/e' "$f"
    grep -qF -- "| AC1 | ${tok} |" "$f" \
      || _fixture_die "case_finish_pr_qa_verdict_token_invalid_refuses: the verdict ${tok} was not planted in $SB_PREFIX-$n"
    publish_sandbox
    seed_branch "$SB_PREFIX-$n" work "CHANGE$n.txt"

    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$SB_PREFIX-$n" 2>&1 )"; rc=$?
    if [ "$n" = 845 ]; then
      [ "$rc" -eq 0 ] || cf "a backticked PASS_AC_CORRECTED verdict — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
      origin_has_path "progress/qa_complete/$SB_PREFIX-$n-tok.md" || cf "the card with a backticked PASS_AC_CORRECTED did not advance to qa_complete/"
    else
      [ "$rc" -ne 0 ] || cf "a verdict cell ${tok} on a PASS landing — finish-pr.sh exited 0"
      grep -q 'refusal=qa-verdict-token-invalid' "$SB_TMP/rec"/*.tsv 2>/dev/null \
        || cf "the verdict cell ${tok} left no refusal=qa-verdict-token-invalid record: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      case "$out" in
        *PASS_AC_CORRECTED*) : ;;
        *) cf "the refusal for ${tok} does not name the four tokens: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;;
      esac
      origin_has_path "CHANGE$n.txt" && cf "the verdict cell ${tok}: the branch was merged before the refusal"
    fi
    teardown
  done

  finish "finish-pr.sh refuses a verdict cell outside PASS / PASS_AC_CORRECTED / FAIL_AC / FAIL_REGRESSION (FAIL, Fail_AC, FAILED, an unfilled placeholder) with a refusal=qa-verdict-token-invalid record naming the four, and lands a backticked PASS_AC_CORRECTED"
}

# =============================================================================
# CASE — THE GATE'S TOKEN SET IS THE SET MANUAL.md STEP 6 RATIFIES. qa-gate.sh holds KIT_QAV_VERDICTS;
# the ratifying table in process/MANUAL.md is the authoring site. Both are re-read from the shipped
# files (never restated here); the instrument is controlled first: an empty extraction on either side
# would make the comparison vacuous.
# =============================================================================
case_qa_gate_verdict_set_is_the_ratified_set() {
  cf_reset
  local manual="$REAL_REPO_ROOT/process/MANUAL.md" lib="$REAL_SCRIPTS/lib/qa-gate.sh" ratified gate n_ratified n_gate
  [ -f "$manual" ] || { skp "qa-gate.sh's verdict set is the set MANUAL step 6 ratifies" "process/MANUAL.md absent"; return; }
  ratified="$(_verdict_tokens_manual "$manual")"
  gate="$(sed -n "s/^KIT_QAV_VERDICTS='\\(.*\\)'\$/\\1/p" "$lib" | tr ' ' '\n' | grep . | sort || true)"
  n_ratified="$(printf '%s\n' "$ratified" | grep -c . || true)"
  n_gate="$(printf '%s\n' "$gate" | grep -c . || true)"
  [ "$n_ratified" -gt 0 ] || cf "no ratified verdict tokens were extracted from MANUAL.md — the comparison would be vacuous"
  [ "$n_gate" -gt 0 ] || cf "no KIT_QAV_VERDICTS declaration was found in qa-gate.sh — the comparison would be vacuous"
  [ "$gate" = "$ratified" ] \
    || cf "qa-gate.sh's KIT_QAV_VERDICTS [$(printf '%s' "$gate" | tr '\n' ' ')] is not the ratified set [$(printf '%s' "$ratified" | tr '\n' ' ')]"
  finish "qa-gate.sh's KIT_QAV_VERDICTS is exactly the verdict set process/MANUAL.md step 6 ratifies"
}

# =============================================================================
# CASE — A MARKDOWN-ESCAPED PIPE (\|) INSIDE A VERDICT-TABLE CELL IS PART OF THE CELL.
# (a) the shipped template's own unfilled row refuses for the cells that are actually wrong — the
#     evidence kind and the pointer are '<placeholder>', and no cell reads 'PASS_AC_CORRECTED \';
# (b) a filled row whose quote contains \| lands when the cited line holds the pipe.
# =============================================================================
case_finish_pr_qa_verdict_escaped_pipe_is_one_cell() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-970" tpl='| AC1 | `<PASS \| PASS_AC_CORRECTED \| FAIL_AC \| FAIL_REGRESSION>` | `<placeholder>` | `<placeholder>` |'
  seed_issue dev_complete "$ida" tplrow chore "The template's unfilled row" "feature/$ida-work"
  local fa="$SB_WORK/progress/dev_complete/$ida-tplrow.md"
  KIT_ROW="$tpl" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$fa"
  grep -qF -- "$tpl" "$fa" || _fixture_die "case_finish_pr_qa_verdict_escaped_pipe_is_one_cell: (a) the template row was not planted"
  publish_sandbox
  seed_branch "$ida" work CHANGE970A.txt

  local out rc
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) the template's unfilled row — finish-pr.sh exited 0"
  case "$out" in *"AC1 (evidence kind '<placeholder>')"*) : ;; *) cf "(a) the refusal does not name the evidence kind '<placeholder>': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"AC1 (empty or placeholder pointer)"*) : ;; *) cf "(a) the refusal does not name AC1's placeholder pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *'PASS_AC_CORRECTED \'*) cf "(a) the refusal still reports a cell cut at the escaped pipe: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "CHANGE970A.txt" && cf "(a) the branch was merged before the refusal"

  # (b) a quote with an escaped pipe, on a cited line that holds the pipe.
  local idb="$SB_PREFIX-971"
  seed_issue dev_complete "$idb" pipequote chore "A quote containing a pipe" "feature/$idb-work"
  local fb="$SB_WORK/progress/dev_complete/$idb-pipequote.md"
  printf '%s\n' 'use a | b to pipe' > "$SB_WORK/EVIDENCE971.txt"
  grep -qF -- 'use a | b to pipe' "$SB_WORK/EVIDENCE971.txt" || _fixture_die "case_finish_pr_qa_verdict_escaped_pipe_is_one_cell: (b) the pipe line was not planted"
  KIT_ROW="| AC1 | PASS | file:line | EVIDENCE971.txt:1 \"use a \\| b to pipe\" |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$fb"
  grep -qF -- '"use a \| b to pipe"' "$fb" || _fixture_die "case_finish_pr_qa_verdict_escaped_pipe_is_one_cell: (b) the escaped-pipe quote row was not planted"
  publish_sandbox
  seed_branch "$idb" work CHANGE971B.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) a quote written \"use a \\| b to pipe\" on a line holding 'use a | b to pipe' — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
  origin_has_path "progress/qa_complete/$idb-pipequote.md" || cf "(b) the card did not advance to qa_complete/"

  finish "finish-pr.sh reads a markdown-escaped pipe as part of its cell: the template's unfilled row is refused for its placeholder kind and pointer (a), and a quote written with \\| lands when the cited line holds the pipe (b)"
  teardown
}

# =============================================================================
# _qvp_land <id> <slug> <row template>  — land a card whose AC1 row is the template, and leave the
# result in _QVP_OUT / _QVP_RC. In the template @CHG@ is the branch's own marker file (its line 1
# is "a real change") and @EV@ / @L@ are an evidence file (a copy of the card's text, never the card
# itself: the gate refuses a pointer to the card) and the line of its AC1 bullet (which holds
# "seeded behaviour holds"), so a quote is true or false on a line the fixture controls.
# An optional 4th argument is appended to the evidence file as a line of its own, @X@ being its line number.
# The card is cut, published and landed in the order the roles do it: seeded in dev_complete/,
# published to the trunk, the branch cut from it, finish-pr.sh run.
# =============================================================================
_QVP_OUT=""; _QVP_RC=0
_qvp_land() {
  local id="$1" slug="$2" tpl="$3" f="$SB_WORK/progress/dev_complete/$1-$2.md" ev="EVIDENCE${1##*-}.md" l x="" row chg
  chg="CHANGE${id##*-}.txt"
  seed_issue dev_complete "$id" "$slug" chore "Pointer-by-pointer row $id" "feature/$id-work"
  cp "$f" "$SB_WORK/$ev"
  l="$(grep -nF -- '- [ ] AC1 —' "$SB_WORK/$ev" | head -1 | cut -d: -f1)"
  [ -n "$l" ] || _fixture_die "_qvp_land: the AC1 bullet of $id was not found"
  # An optional 4th argument is a line appended to the evidence file; @X@ is its line number (so the
  # row template must be a single line).
  if [ -n "${4:-}" ]; then
    printf '%s\n' "$4" >> "$SB_WORK/$ev"
    x="$(wc -l < "$SB_WORK/$ev" | tr -d ' ')"
  fi
  row="${tpl//@CHG@/$chg}"; row="${row//@EV@/$ev}"; row="${row//@L@/$l}"; row="${row//@X@/$x}"
  KIT_ROW="$row" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$f"
  grep -qF -- "$(printf '%s' "$row" | head -1)" "$f" || _fixture_die "_qvp_land: the row of $id was not planted"
  publish_sandbox
  seed_branch "$id" work "$chg"
  _QVP_OUT="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$id" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; _QVP_RC=$?
}

# _qvp_refused <label> <id> <slug> <rule> — the last _qvp_land was refused with <rule> and left the card where it was.
_qvp_refused() {
  [ "$_QVP_RC" -ne 0 ] || cf "$1: finish-pr.sh exited 0"
  grep -q "refusal=$4" "$SB_TMP/rec-$2"/*.tsv 2>/dev/null \
    || cf "$1: no progress record carries refusal=$4: $(cat "$SB_TMP/rec-$2"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "progress/qa_complete/$2-$3.md" && cf "$1: the card advanced despite the refusal"
  return 0
}

# =============================================================================
# CASE — A CARD LONGER THAN A PIPE IS READ LIKE ANY OTHER.
# The rows are read from a pipe, so a reader that leaves at the next heading ends its writer by SIGPIPE once the rest does not fit, and
# pipefail ends the landing: exit 141, nothing printed. (a) a sound card with 200 KB below its table lands; (b) the same length
# below a FAIL_AC row is refused, by its rule.
# =============================================================================
case_finish_pr_reads_the_verdict_of_a_card_longer_than_a_pipe() {
  cf_reset
  make_sandbox
  local ida="$SB_PREFIX-974" idb="$SB_PREFIX-975" f
  seed_issue dev_complete "$ida" longpass chore "A long card" "feature/$ida-work"
  _qvt_card "$idb" longfail '| AC1 | FAIL_AC | file:line | CHANGE975.txt:1 "a real change" |'
  for f in "$SB_WORK/progress/dev_complete/$ida-longpass.md" "$SB_WORK/progress/dev_complete/$idb-longfail.md"; do
    awk 'BEGIN { print "\n## Long notes\n"; for (i = 1; i <= 2500; i++) print "- line " i " of the notes somebody kept on this card, long enough to look like one" }' >> "$f"
    [ "$(wc -c < "$f")" -gt 150000 ] || _fixture_die "${FUNCNAME[0]}: $f is not longer than a pipe"
  done
  publish_sandbox
  seed_branch "$ida" work CHANGE974.txt
  seed_branch "$idb" work CHANGE975.txt

  _qvt_land "$ida"
  [ "$_QVP_RC" -eq 0 ] || cf "(a) a sound card of 200 KB: finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -5 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-longpass.md" || cf "(a) the card did not advance to qa_complete/"
  _qvt_land "$idb"
  _qvp_refused "(b) a FAIL_AC row above 200 KB of notes" "$idb" longfail qa-verdict-fail

  finish "finish-pr.sh reads the QA Verdict of a card longer than a pipe: a sound one lands (a), and a FAIL_AC row above the long text is refused by its rule (b)"
  teardown
}

# =============================================================================
# CASE — A ROW THAT CITES SEVERAL LOCATIONS IS CHECKED POINTER BY POINTER.
# Each quote is read against the path:line it follows: (a)/(b) two true pointers land in either
# order; (c) a false quote on the second pointer is refused naming THAT pointer; (d) a fabricated
# quote on the FIRST pointer is refused naming the first pointer (the last quote being true does not
# carry it); (e) a pointer with no quote of its own is qa-verdict-quote-missing, naming it.
# =============================================================================
case_finish_pr_qa_verdict_pointers_are_checked_one_by_one() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-980" idb="$SB_PREFIX-981" idc="$SB_PREFIX-982" idd="$SB_PREFIX-983" ide="$SB_PREFIX-984"

  _qvp_land "$ida" truefirst '| AC1 | PASS | file:line | @CHG@:1 "a real change"; @EV@:@L@ "seeded behaviour holds" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(a) two true pointers, each with its own true quote — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-truefirst.md" || cf "(a) the card did not advance to qa_complete/"

  _qvp_land "$idb" swapped '| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds"; @CHG@:1 "a real change" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(b) the same two true pointers in the other order — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idb-swapped.md" || cf "(b) the card did not advance to qa_complete/"

  _qvp_land "$idc" falsesecond '| AC1 | PASS | file:line | @CHG@:1 "a real change"; @EV@:@L@ "this sentence is on no line of the card" |'
  _qvp_refused "(c) a false quote on the second pointer" "$idc" falsesecond qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"this sentence is on no line of the card" not found at EVIDENCE'"${idc##*-}"'.md:'*) : ;; *) cf "(c) the refusal does not name the second pointer for its quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$_QVP_OUT" in *"not found at CHANGE982.txt"*) cf "(c) the refusal names the first pointer, which holds its quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$idd" fabricatedfirst '| AC1 | PASS | file:line | @CHG@:1 "kit-init refuses a blank principal"; @EV@:@L@ "seeded behaviour holds" |'
  _qvp_refused "(d) a fabricated quote on the first pointer, the last quote true" "$idd" fabricatedfirst qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"kit-init refuses a blank principal" not found at CHANGE983.txt:1-1'*) : ;; *) cf "(d) the refusal does not name the first pointer for its quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$ide" noquote '| AC1 | PASS | file:line | @CHG@:1 "a real change"; @EV@:@L@ (same claim, no quote) |'
  _qvp_refused "(e) a second pointer whose quote was deleted" "$ide" noquote qa-verdict-quote-missing
  case "$_QVP_OUT" in *"AC1 (EVIDENCE${ide##*-}.md:"*) : ;; *) cf "(e) the refusal does not name the pointer that has no quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$_QVP_OUT" in *"AC1 (CHANGE984.txt"*) cf "(e) the refusal names the first pointer, which has its quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  finish "finish-pr.sh reads each quote of a multi-pointer row against the path:line it follows: two true pointers land in either order (a, b); a false quote is refused naming its own pointer, whichever pointer holds it (c, d); a pointer with no quote of its own is qa-verdict-quote-missing naming that pointer (e)"
  teardown
}

# =============================================================================
# CASE — A VERDICT ROW'S path:line IS READ AT THE REVISION ITS PATH BELONGS TO.
# A path the trunk's CODE_GLOBS names is code, read at the branch tip being landed; any other path (a record, a doc, QA's
# evidence) is metadata, which the code-vs-metadata rule puts on the trunk, so it is read at the trunk. QA writes its evidence
# after Dev's push, so a branch cut before that commit does not hold it. Each card's branch is cut, then the trunk gains what
# QA committed after it. (a) an artifact row whose tail cites a doc only the trunk holds lands; (b) the same, its tail citing
# the artifact's own file; (c) a pointer to a doc line that moved on the trunk, written as the trunk reads, lands, and
# read-verdict.sh agrees; (d) the same pointer written as the stale branch reads is refused, with the line it is at now, as
# read-verdict.sh says; (e) CONTROL: a code pointer is still read at the branch tip, where alone the file is; (f) a doc neither
# the trunk nor the branch holds: refused, and the Next names the trunk route, not a send-back to Dev; (g) a code pointer the branch lacks keeps the send-back. (h) In a project with CODE_GLOBS undeclared every
# pointer is read at the tip as before, and the refusal says why and how to declare it. (i) A code line the trunk changed after
# the branch was cut passes at the tip, and the landing then says, never refusing, that the table reads otherwise at the landed
# commit; (e)'s landing, where nothing moved, says nothing of the kind. (j) A branch that adds `docs/*` to its own CODE_GLOBS
# does not make a doc it left alone code: the trunk's declaration decides, and (d)'s stale line is refused from it too. A record that does
# not hold at the trunk and that the branch's own commits changed is read at the tip: (k) a doc only the branch holds, and (l) a line the code
# commit added to a register the trunk holds (MANUAL.md's metadata that rides its code), land. (m) The trunk is read first: a line cited as the
# trunk reads it lands though the branch changed the same file and holds the line elsewhere. (n) A line neither shows is refused though the
# branch changed the file. A row of another kind owes no quote, so a quoted note beside its record pointer decides nothing: (p) a doc only the
# branch holds, with a note, and (q) a doc line the branch reworded, quoted, with a note after it (the row the gate re-reads), land; (r) a line
# past the end of the branch's doc is refused, and the refusal does not say that no revision shows it. (s) A quote on the branch's line and too
# short is refused, and the Next names the length. (t) A branch that changes only a doc's mode does not get its older copy read. (o) HEAD, the pre-commit hook's hand move, is no card's branch: (k)'s row read there against the trunk is refused. (h2) A trunk that
# declares CODE_GLOBS empty on purpose reads every pointer at the tip, and the refusal says it was declared empty, not undeclared.
# =============================================================================
_qvt_card() {   # <id> <slug> <row> — a dev_complete card whose AC1 row is <row>, on a branch feature/<id>-work
  local f="$SB_WORK/progress/dev_complete/$1-$2.md"
  seed_issue dev_complete "$1" "$2" chore "Where a pointer is read $1" "feature/$1-work"
  KIT_ROW="$3" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$f"
  grep -qF -- "$3" "$f" || _fixture_die "_qvt_card: the row of $1 was not planted"
}
_qvt_land() {   # <id> — the landing, its output and status in _QVP_OUT/_QVP_RC, its record under rec-<id>
  _QVP_OUT="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$1" "$SB_WORK/scripts/finish-pr.sh" "$1" 2>&1 )"; _QVP_RC=$?
}
_qvt_trunk_commit() {   # <message> <path>… — a commit on the trunk, pushed, as QA's register-commit.sh leaves one
  local m="$1"; shift
  git -C "$SB_WORK" add -- "$@" >/dev/null 2>&1
  sbcommit -q -m "$m" >/dev/null 2>&1 || _fixture_die "_qvt_trunk_commit: '$m' did not commit"
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "_qvt_trunk_commit: '$m' did not push"
}
case_a_verdict_pointer_is_read_at_the_trunk_for_metadata_and_at_the_branch_for_code() {
  cf_reset
  make_sandbox
  local ida="$SB_PREFIX-731" idb="$SB_PREFIX-732" idc="$SB_PREFIX-733" idd="$SB_PREFIX-734" ide="$SB_PREFIX-735" idf="$SB_PREFIX-736" idg="$SB_PREFIX-737" idi="$SB_PREFIX-739" idj="$SB_PREFIX-740" idk="$SB_PREFIX-741" idl="$SB_PREFIX-742" idm="$SB_PREFIX-743" idn="$SB_PREFIX-744" idp="$SB_PREFIX-745" idq="$SB_PREFIX-746" idr="$SB_PREFIX-747" ids="$SB_PREFIX-748" idt="$SB_PREFIX-749"
  local shot='screenshot bytes of the phone' note='owner report on the phone' one='alpha line one of the guide' two='beta line two of the guide'
  local eva="dev/evidence/$ida/AC1.txt" evb="dev/evidence/$idb/AC1.txt" sha rv out
  sha="$(printf '%s\n' "$shot" | git hash-object --stdin)"
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "CHANGE*"'
  mkdir -p "$SB_WORK/docs"
  printf '%s\n%s\n' "$one" "$two" > "$SB_WORK/docs/guide.md"
  echo "alpha code line of the base" > "$SB_WORK/CHANGEbase-739.txt"
  _qvt_card "$ida" notetail "| AC1 | PASS | artifact | $eva $sha; docs/note-731.md:1 \"$note\" |"
  _qvt_card "$idb" owntail "| AC1 | PASS | artifact | $evb $sha; $evb:1 \"$shot\" |"
  _qvt_card "$idc" movedtrunk "| AC1 | PASS | file:line | docs/guide.md:2 \"$one\" |"
  _qvt_card "$idd" movedtip "| AC1 | PASS | file:line | docs/guide.md:1 \"$one\" |"
  _qvt_card "$ide" codetip "| AC1 | PASS | file:line | CHANGE735.txt:1 \"a real change\" |"
  printf 'register line one\n' > "$SB_WORK/docs/register.md"; printf 'long %s of the file\n' one two three four five six > "$SB_WORK/docs/long.md"
  _qvt_card "$idf" nodoc "| AC1 | PASS | file:line | docs/nowhere-736.md:1 \"a record nobody committed\" |"
  _qvt_card "$idk" branchdoc "| AC1 | PASS | file:line | docs/branch-741.md:1 \"a record only the branch holds\" |"
  _qvt_card "$idl" register "| AC1 | PASS | file:line | docs/register.md:2 \"a register line for the change\" |"
  _qvt_card "$idm" trunkfirst "| AC1 | PASS | file:line | docs/long.md:3 \"long two of the file\" |"
  _qvt_card "$idn" neither "| AC1 | PASS | file:line | docs/branch-744.md:1 \"a line nobody wrote there\" |"
  printf 'the old wording of the guide\n' > "$SB_WORK/docs/branch-746.md"
  _qvt_card "$idp" notequoted "| AC1 | PASS | gate-diff | CHANGE745.txt:1 \"a real change\"; docs/branch-745.md:1 now says \"how to call it\"; the docs gate is green |"
  _qvt_card "$idq" quoteandnote "| AC1 | PASS | gate-diff | docs/branch-746.md:1 \"a record only the branch holds\" \"the docs gate is green\" |"
  _qvt_card "$idr" pastend "| AC1 | PASS | gate-diff | CHANGE747.txt:1 \"a real change\"; docs/branch-747.md:9 now says \"how to call it\" |"
  _qvt_card "$ids" shortquote "| AC1 | PASS | file:line | docs/branch-748.md:1 \"only\" |"
  echo "a mode line as the branch was cut" > "$SB_WORK/docs/mode-749.md"
  _qvt_card "$idt" modeonly "| AC1 | PASS | file:line | docs/mode-749.md:1 \"a mode line as the branch was cut\" |"
  _qvt_card "$idg" codegone "| AC1 | PASS | file:line | CHANGE-gone-737.txt:1 \"a real change\" |"
  _qvt_card "$idj" widened "| AC1 | PASS | file:line | docs/guide.md:1 \"$one\" |"
  _qvt_card "$idi" codemoved "| AC1 | PASS | file:line | CHANGEbase-739.txt:1 \"alpha code line of the base\" |"
  publish_sandbox
  local x
  for x in "$ida" "$idb" "$idc" "$idd" "$ide" "$idg" "$idi"; do seed_branch "$x" work "CHANGE${x##*-}.txt"; done
  seed_branch "$idf" work CHANGE736.txt
  # These branches carry a doc beside their code: the commit is not metadata alone, so the hook lets it ride the branch.
  for x in "$idk" "$idl" "$idm" "$idn" "$idp" "$idq" "$idr" "$ids" "$idt"; do
    git -C "$SB_WORK" checkout -q -b "feature/$x-work" "$SB_TRUNK" >/dev/null 2>&1
    echo "a real change" > "$SB_WORK/CHANGE${x##*-}.txt"
    case "$x" in
      "$idl") echo "a register line for the change" >> "$SB_WORK/docs/register.md" ;;
      "$idm") echo "a last line from the branch" >> "$SB_WORK/docs/long.md" ;;
      "$idt") chmod +x "$SB_WORK/docs/mode-749.md" ;;
      *) echo "a record only the branch holds" > "$SB_WORK/docs/branch-${x##*-}.md" ;;
    esac
    git -C "$SB_WORK" add "CHANGE${x##*-}.txt" docs >/dev/null 2>&1
    [ "$x" != "$idt" ] || git -C "$SB_WORK" update-index --chmod=+x docs/mode-749.md
    sbcommit -q -m "[Dev] $x: a change and the doc it makes true" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: $x's branch commit failed"
    git -C "$SB_WORK" push -q -u origin "feature/$x-work" >/dev/null 2>&1
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  done
  # (j)'s branch widens CODE_GLOBS to docs/* in its own config.sh, beside another doc and a code change; it leaves the doc it cites alone.
  git -C "$SB_WORK" checkout -q -b "feature/$idj-work" "$SB_TRUNK" >/dev/null 2>&1
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "CHANGE*"' '  "docs/*"'
  echo "a real change" > "$SB_WORK/CHANGE740.txt"; echo "a record the branch declared code" > "$SB_WORK/docs/forged-740.md"
  git -C "$SB_WORK" add scripts/config.sh CHANGE740.txt docs/forged-740.md >/dev/null 2>&1
  sbcommit -q -m "[Dev] $idj: a change, a record, and docs/* declared code" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (j)'s branch commit failed"
  git -C "$SB_WORK" push -q -u origin "feature/$idj-work" >/dev/null 2>&1
  out="$(git -C "$SB_WORK" show "origin/feature/$idj-work:scripts/config.sh" 2>/dev/null)"
  case "$out" in *'"docs/*"'*) : ;; *) _fixture_die "${FUNCNAME[0]}: (j)'s branch does not declare docs/* code" ;; esac
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  # After every branch is cut, QA's evidence and the owner's note reach the trunk, and the guide gains a line at its top.
  mkdir -p "$SB_WORK/dev/evidence/$ida" "$SB_WORK/dev/evidence/$idb"
  printf '%s\n' "$shot" > "$SB_WORK/$eva"; printf '%s\n' "$shot" > "$SB_WORK/$evb"
  printf '%s\n' "$note" > "$SB_WORK/docs/note-731.md"
  printf 'a line the trunk added later\n%s\n%s\n' "$one" "$two" > "$SB_WORK/docs/guide.md"
  { echo "a top line the trunk added"; printf 'long %s of the file\n' one two three four five six; } > "$SB_WORK/docs/long.md"
  echo "omega code line the trunk wrote later" > "$SB_WORK/CHANGEbase-739.txt"
  echo "a mode line the trunk wrote later" > "$SB_WORK/docs/mode-749.md"
  case "$(git -C "$SB_WORK" diff --summary "origin/$SB_TRUNK" "origin/feature/$idt-work" -- docs)" in *"=> 100755 docs/mode-749.md"*) : ;; *) _fixture_die "${FUNCNAME[0]}: (t)'s branch does not change the doc's mode" ;; esac
  _qvt_trunk_commit "[QA] evidence and notes after the branches were cut" docs/mode-749.md docs/long.md "$eva" "$evb" docs/note-731.md docs/guide.md CHANGEbase-739.txt
  [ "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK:$eva")" = "$sha" ] || _fixture_die "${FUNCNAME[0]}: the artifact's blob on the trunk is not the sha the rows cite"

  # (c)/(d) read-verdict.sh reads the trunk: what it says is what the landing must do.
  rv="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idc" 2>&1 )"
  case "$rv" in *"would ACCEPT"*) : ;; *) cf "(c) read-verdict.sh does not accept the pointer written as the trunk reads: $(printf '%s' "$rv" | tr '\n' '|' | cut -c1-300)" ;; esac
  rv="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$idd" 2>&1 )"
  case "$rv" in *"would REFUSE"*"qa-verdict-quote-not-found"*) : ;; *) cf "(d) read-verdict.sh does not refuse the stale pointer: $(printf '%s' "$rv" | tr '\n' '|' | cut -c1-300)" ;; esac

  _qvt_land "$ida"
  [ "$_QVP_RC" -eq 0 ] || cf "(a) an artifact row whose tail cites a doc only the trunk holds was refused (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  _qvt_land "$idb"
  [ "$_QVP_RC" -eq 0 ] || cf "(b) an artifact row whose tail cites the artifact's own file was refused (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  _qvt_land "$idc"
  [ "$_QVP_RC" -eq 0 ] || cf "(c) a doc pointer written as the trunk reads was refused, while read-verdict.sh accepts it (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  _qvt_land "$idd"
  _qvp_refused "(d) a doc pointer written as the stale branch reads, which read-verdict.sh refuses" "$idd" movedtip qa-verdict-quote-not-found
  case "$(printf '%s' "$_QVP_OUT" | tr -s '\n ' ' ')" in *"any other path at the trunk, else at that revision if the branch changed it"*) : ;; *) cf "(d) the refusal does not say the trunk is read first and the branch's revision only for a file it changed: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-600)" ;; esac
  case "$_QVP_OUT" in *"it is at docs/guide.md:2 now"*) : ;; *) cf "(d) the refusal does not name the line the quote is at on the trunk: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  _qvt_land "$ide"
  [ "$_QVP_RC" -eq 0 ] || cf "(e) a code pointer, whose file only the branch holds, was refused (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  case "$_QVP_OUT" in *"Note: read at the landed commit"*) cf "(e) a landing where nothing moved says the table reads otherwise at the landed commit: $(printf '%s' "$_QVP_OUT" | grep -A2 'Note: read at the landed' | tr '\n' '|' | cut -c1-300)" ;; esac
  _qvt_land "$idf"
  _qvp_refused "(f) a doc neither the trunk nor the branch holds" "$idf" nodoc qa-verdict-pointer-unresolved
  out="$(printf '%s' "$_QVP_OUT" | tr '\n' ' ')"
  case "$out" in *"any other path at the trunk, else at that revision if the branch changed it"*) : ;; *) cf "(f) the refusal does not say the trunk is read first and the branch's revision only for a file it changed: $(printf '%s' "$out" | cut -c1-900)" ;; esac
  case "$out" in *"does not exist at origin/$SB_TRUNK: docs/nowhere-736.md:1"*) : ;; *) cf "(f) the refusal does not say the doc was read at the trunk: $(printf '%s' "$out" | cut -c1-400)" ;; esac
  case "$out" in *"send the card back to Dev"*) cf "(f) the Next sends a trunk-only record back to Dev: $(printf '%s' "$out" | sed -n 's/.*\(Next:.*\)/\1/p' | cut -c1-400)" ;; esac
  case "$out" in *"Next:"*"read at the trunk"*"register-commit.sh"*) : ;; *) cf "(f) the Next does not name the trunk route for a record: $(printf '%s' "$out" | sed -n 's/.*\(Next:.*\)/\1/p' | cut -c1-500)" ;; esac
  _qvt_land "$idg"
  _qvp_refused "(g) a code pointer the branch lacks" "$idg" codegone qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"send the card back to Dev"*) : ;; *) cf "(g) a code file missing from the branch lost its send-back to Dev: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | sed -n 's/.*\(Next:.*\)/\1/p' | cut -c1-400)" ;; esac
  _qvt_land "$idj"
  _qvp_refused "(j) a doc the branch declared code in its own CODE_GLOBS and did not change" "$idj" widened qa-verdict-quote-not-found
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-o" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; git checkout -q --detach "$4" 2>/dev/null; kit_qa_verdict_check "$1" "$2" "$3" HEAD "$5"' _ "$SB_WORK/progress/dev_complete/$idk-branchdoc.md" "$idk" "$SB_WORK" "origin/feature/$idk-work" "origin/$SB_TRUNK" 2>&1 )" && cf "(o) a record only HEAD holds, read against the trunk with no branch being landed, passed"
  case "$out" in *"does not exist at origin/$SB_TRUNK: docs/branch-741.md:1"*) : ;; *) cf "(o) the record was not read at the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: (o) could not return to the trunk"
  _qvt_land "$idn"
  _qvp_refused "(n) a line neither the trunk nor the branch shows, in a doc the branch changed" "$idn" neither qa-verdict-pointer-unresolved
  _qvt_land "$ids"
  _qvp_refused "(s) a quote on the branch's line and shorter than the floor" "$ids" shortquote qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"with its quotes, each of 8 characters or more"*) : ;; *) cf "(s) the Next does not name the length of the quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | sed -n 's/.*\(Next:.*\)/\1/p' | cut -c1-600)" ;; esac
  _qvt_land "$idt"
  _qvp_refused "(t) a line only the branch's older copy holds, in a doc whose mode alone the branch changed" "$idt" modeonly qa-verdict-quote-not-found
  _qvt_land "$idr"
  _qvp_refused "(r) a gate-diff row whose doc line is past the end of the branch's doc" "$idr" pastend qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"neither shows it"*) cf "(r) the refusal says neither revision shows the line, which it did not measure" ;; *"it resolves at neither"*) : ;; *) cf "(r) the Next does not say how the pointer was read: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | sed -n 's/.*\(Next:.*\)/\1/p' | cut -c1-600)" ;; esac
  for x in "$idk" "$idl" "$idm" "$idp" "$idq"; do
    _qvt_land "$x"
    [ "$_QVP_RC" -eq 0 ] || cf "($x) a record the branch changed (k: a new doc, l: a register line, p: a gate-diff row's doc with a quoted note, q: a quoted line and a note), or one the trunk shows as cited (m), was refused (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  done
  _qvt_land "$idi"
  [ "$_QVP_RC" -eq 0 ] || cf "(i) a code line the trunk changed after the cut, true at the tip, was refused (exit $_QVP_RC): $(printf '%s' "$_QVP_OUT" | grep -E 'Error|AC1' | head -3 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$idi-codemoved.md" || cf "(i) the card did not advance to qa_complete/"
  out="$(printf '%s' "$_QVP_OUT" | tr '\n' ' ')"
  case "$out" in *"Note: read at the landed commit"*"would be refused (qa-verdict-quote-not-found)"*"read-verdict.sh $idi"*) : ;; *) cf "(i) the landing did not say the table reads otherwise at the landed commit: $(printf '%s' "$_QVP_OUT" | grep -A3 'Published:' | tr '\n' '|' | cut -c1-500)" ;; esac
  teardown

  # (h) CODE_GLOBS undeclared: (a)'s row is read at the tip, as before, and refused; the refusal says why and names the declaration.
  # The sandbox's config.sh is planted with an array that holds nothing, not even the DECLARED EMPTY marker, since a tree that has
  # lived through day one declares it empty on purpose and (h) would otherwise read (h2)'s premise.
  make_sandbox
  local idh="$SB_PREFIX-738" evh="dev/evidence/$SB_PREFIX-738/AC1.txt"
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS
  rv="$(bash -c '. "$1/scripts/lib/glob-array.sh" && kit_glob_array CODE_GLOBS "$1/scripts/config.sh"' _ "$SB_WORK" 2>&1)"
  [ -z "$rv" ] || _control_did_not_run "plant an undeclared CODE_GLOBS for (h): kit_glob_array read [$rv]"
  _qvt_card "$idh" undeclared "| AC1 | PASS | artifact | $evh $sha; docs/note-738.md:1 \"$note\" |"
  publish_sandbox
  seed_branch "$idh" work CHANGE738.txt
  mkdir -p "$SB_WORK/dev/evidence/$idh" "$SB_WORK/docs"
  printf '%s\n' "$shot" > "$SB_WORK/$evh"; printf '%s\n' "$note" > "$SB_WORK/docs/note-738.md"
  _qvt_trunk_commit "[QA] evidence after the branch was cut" "$evh" docs/note-738.md
  _qvt_land "$idh"
  _qvp_refused "(h) CODE_GLOBS undeclared, a doc only the trunk holds" "$idh" undeclared qa-verdict-pointer-unresolved
  out="$(printf '%s' "$_QVP_OUT" | tr '\n' ' ')"
  case "$out" in *"CODE_GLOBS"*"undeclared"*"branch tip"*) : ;; *) cf "(h) the refusal does not say every pointer was read at the branch tip because CODE_GLOBS is undeclared: $(printf '%s' "$out" | cut -c1-500)" ;; esac
  # (h2) the trunk declares CODE_GLOBS empty on purpose: still the tip, and the refusal names the declaration, not its absence.
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  # DECLARED EMPTY — no branch-gated code in this fixture'
  _qvt_trunk_commit "[PM] declare CODE_GLOBS empty on purpose" scripts/config.sh
  _qvt_land "$idh"
  _qvp_refused "(h2) CODE_GLOBS declared empty, a doc only the trunk holds" "$idh" undeclared qa-verdict-pointer-unresolved
  out="$(printf '%s' "$_QVP_OUT" | tr '\n' ' ')"
  case "$out" in *"CODE_GLOBS is declared empty on purpose"*"branch tip"*) : ;; *) cf "(h2) the refusal does not say CODE_GLOBS is declared empty: $(printf '%s' "$out" | cut -c1-500)" ;; esac
  case "$out" in *"CODE_GLOBS is undeclared"*) cf "(h2) a declared-empty CODE_GLOBS is called undeclared" ;; esac

  finish "a QA Verdict pointer into metadata is read at the trunk and one into code at the branch tip, by the trunk's CODE_GLOBS: trunk-only evidence lands (a, b), a doc line that moved on the trunk lands as the trunk reads it and is refused as the stale branch reads it, as read-verdict.sh says (c, d), code stays at the tip (e), a record neither holds is refused with the trunk route and code missing from the branch with the send-back to Dev (f, g); with CODE_GLOBS undeclared the tip is read as before and the refusal says why, naming a declared-empty one as such (h, h2); a branch cannot widen CODE_GLOBS for its own pointers (j); a record the trunk does not show and the branch's own commits changed is read at the branch (k, l), the trunk first (m), a quoted note in a gate-diff row deciding nothing (p, q), never where neither shows it (n, r) nor at a bare HEAD (o); a landing whose table reads otherwise at the landed commit says so and still lands (i)"
  teardown
}

# =============================================================================
# CASE — ONE ROW PER AC ID, AND A QUOTE OF AT LEAST EIGHT CHARACTERS.
# (a) two rows for one AC id are refused (qa-verdict-ac-duplicate) with the id named and the legitimate
#     shape (one row, several pointers) in the Next line; (b) a seven-character quote that is on its
#     line is refused (qa-verdict-quote-too-short) naming its pointer; (c) the same line quoted at
#     eight characters lands; (d) a quote shorter than eight that is the cited line's whole text lands
#     (a version stamp is a short line).
# =============================================================================
case_finish_pr_qa_verdict_one_row_per_ac_and_quote_floor() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-985" idb="$SB_PREFIX-986" idc="$SB_PREFIX-987" idd="$SB_PREFIX-988"

  _qvp_land "$ida" duplicate '| AC1 | PASS | file:line | @CHG@:1 "a real change" |
| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds" |'
  _qvp_refused "(a) two rows for AC1" "$ida" duplicate qa-verdict-ac-duplicate
  case "$_QVP_OUT" in *"more than one row"*AC1*) : ;; *) cf "(a) the refusal does not name AC1 as repeated: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$_QVP_OUT" in *"Next:"*"one row"*"every pointer"*) : ;; *) cf "(a) the Next line does not name the one-row shape: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$idb" sevenchars '| AC1 | PASS | file:line | @CHG@:1 "real ch" |'
  _qvp_refused "(b) a seven-character quote" "$idb" sevenchars qa-verdict-quote-too-short
  case "$_QVP_OUT" in *'AC1 (CHANGE986.txt:1 "real ch")'*) : ;; *) cf "(b) the refusal does not name the short quote and its pointer: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$idc" eightchars '| AC1 | PASS | file:line | @CHG@:1 "real cha" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(c) an eight-character quote on its line — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idc-eightchars.md" || cf "(c) the card did not advance to qa_complete/"

  # The card's own line 1 is the frontmatter fence: three characters, and the whole line.
  _qvp_land "$idd" wholeline '| AC1 | PASS | file:line | @EV@:1 "---" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(d) a short quote that is the cited line's whole text — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idd-wholeline.md" || cf "(d) the card did not advance to qa_complete/"

  finish "finish-pr.sh refuses a table with two rows for one AC id (a, qa-verdict-ac-duplicate) and a quote shorter than eight characters (b, qa-verdict-quote-too-short), lands the same line quoted at eight (c) and lands a shorter quote that is the cited line's whole text (d)"
  teardown
}

# =============================================================================
# CASE — A VERBATIM QUOTE OF A BACKTICKED LINE LANDS.
# The evidence cell is read with its backticks removed, so the cited line is read without them too.
# (a) the quote written verbatim, backticks and all; (b) the same quote with the backticks dropped;
# (c) a quote that differs from the line by a word is still refused; (d) a short quote that is a
# backticked line's whole text lands.
# =============================================================================
case_finish_pr_qa_verdict_quote_of_a_backticked_line() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-990" idb="$SB_PREFIX-991" idc="$SB_PREFIX-992" idd="$SB_PREFIX-993"
  local line='- 2026-01-02 [PM] the `statement`, `offer-notes` and `tenure` are listed:'

  _qvp_land "$ida" verbatim '| AC1 | PASS | file:line | @EV@:@X@ "the `statement`, `offer-notes` and `tenure` are listed:" |' "$line"
  [ "$_QVP_RC" -eq 0 ] || cf "(a) a quote of a backticked line, written verbatim — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-verbatim.md" || cf "(a) the card did not advance to qa_complete/"

  _qvp_land "$idb" stripped '| AC1 | PASS | file:line | @EV@:@X@ "the statement, offer-notes and tenure are listed:" |' "$line"
  [ "$_QVP_RC" -eq 0 ] || cf "(b) the same quote written without its backticks — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idb-stripped.md" || cf "(b) the card did not advance to qa_complete/"

  _qvp_land "$idc" otherword '| AC1 | PASS | file:line | @EV@:@X@ "the `statement`, `offer-notes` and `lease` are listed:" |' "$line"
  _qvp_refused "(c) a quote that differs from the backticked line by a word" "$idc" otherword qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"the statement, offer-notes and lease are listed:" not found at EVIDENCE'"${idc##*-}"'.md:'*) : ;; *) cf "(c) the refusal does not name the quote and its pointer: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$idd" wholeline '| AC1 | PASS | file:line | @EV@:@X@ "`tag-1`" |' '`tag-1`'
  [ "$_QVP_RC" -eq 0 ] || cf "(d) a short quote that is a backticked line's whole text — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idd-wholeline.md" || cf "(d) the card did not advance to qa_complete/"

  finish "finish-pr.sh compares a quote and the cited line without backticks: a verbatim quote of a backticked line lands (a), so does the same quote written without them (b), a quote that differs by a word is qa-verdict-quote-not-found (c), and a short quote that is a backticked line's whole text lands (d)"
  teardown
}

# =============================================================================
# CASE — ONLY A POINTER'S OWN QUOTES ARE READ; A QUOTED PHRASE IN PROSE IS NOT.
# The first double-quoted string after a pointer is its quote; a later one is a quote only when it
# follows the previous quote with whitespace or `;` alone between. (a) prose after a pointer and its
# quote, with a quoted phrase the line lacks, lands; (b) a word between the pointer and its quote
# lands; (c) two adjacent quotes, the second absent from the line, are refused; (d) the same with a
# `;` between; (e) a fabricated first quote is refused whatever follows it; (f) a quoted phrase
# after prose that follows an adjacent pair is not read, and the pair is.
# =============================================================================
case_finish_pr_qa_verdict_prose_quotes_are_not_read() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-920" idb="$SB_PREFIX-921" idc="$SB_PREFIX-922" idd="$SB_PREFIX-923" ide="$SB_PREFIX-924" idf="$SB_PREFIX-925"

  _qvp_land "$ida" proseafter '| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds" and grep finds no "not available" anywhere |'
  [ "$_QVP_RC" -eq 0 ] || cf "(a) a pointer, its true quote, then prose quoting a phrase the line lacks — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-proseafter.md" || cf "(a) the card did not advance to qa_complete/"

  _qvp_land "$idb" wordbefore '| AC1 | PASS | file:line | @EV@:@L@ says "seeded behaviour holds" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(b) a word between the pointer and its quote — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idb-wordbefore.md" || cf "(b) the card did not advance to qa_complete/"

  _qvp_land "$idc" adjacent '| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds" "a sentence on no line of the card" |'
  _qvp_refused "(c) an adjacent second quote the line lacks" "$idc" adjacent qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"a sentence on no line of the card" not found at EVIDENCE'"${idc##*-}"'.md:'*) : ;; *) cf "(c) the refusal does not name the second quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$idd" semicolon '| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds"; "a sentence on no line of the card" |'
  _qvp_refused "(d) a second quote after a semicolon, the line lacks it" "$idd" semicolon qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"a sentence on no line of the card" not found at EVIDENCE'"${idd##*-}"'.md:'*) : ;; *) cf "(d) the refusal does not name the second quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$ide" fabricatedfirst '| AC1 | PASS | file:line | @CHG@:1 "kit-init refuses a blank principal" and also "a real change" |'
  _qvp_refused "(e) a fabricated first quote with a true phrase after it" "$ide" fabricatedfirst qa-verdict-quote-not-found
  case "$_QVP_OUT" in *'"kit-init refuses a blank principal" not found at CHANGE924.txt:1-1'*) : ;; *) cf "(e) the refusal does not name the first quote: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-400)" ;; esac

  _qvp_land "$idf" pairthenprose '| AC1 | PASS | file:line | @EV@:@L@ "seeded behaviour holds" "the sandbox" then "not available" |'
  [ "$_QVP_RC" -eq 0 ] || cf "(f) an adjacent true pair, then a quoted phrase after prose — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idf-pairthenprose.md" || cf "(f) the card did not advance to qa_complete/"

  finish "finish-pr.sh reads a pointer's first quote and each quote that follows the previous one with only whitespace or ';' between, and nothing else in double quotes: prose after a quote (a) and a word before the first quote (b) land; an adjacent second quote the line lacks is refused with or without a ';' (c, d); a fabricated first quote is refused whatever follows (e); an adjacent true pair then a prose phrase lands (f)"
  teardown
}

# =============================================================================
# CASE — A QUOTE MAY CONTAIN A DOUBLE QUOTE, WRITTEN \".
# The cited line holds string literals. (a) the line quoted whole with each inner " escaped lands;
# (b) the same quote with the inner " bare is read as ending at the first one, is too short, and the
# refusal names both routes (escape it, or quote a substring with no "); (c) an escaped quote that
# differs from the line by a word is refused as not found; (d) a quote-free substring of the line lands.
# =============================================================================
case_finish_pr_qa_verdict_quote_with_an_inner_double_quote() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-966" idb="$SB_PREFIX-967" idc="$SB_PREFIX-968" idd="$SB_PREFIX-969"
  local line='{"return_8th_0p", 8, 0},'

  _qvp_land "$ida" escaped '| AC1 | PASS | file:line | @EV@:@X@ "{\"return_8th_0p\", 8, 0}" |' "$line"
  [ "$_QVP_RC" -eq 0 ] || cf "(a) a quote with its inner double quotes escaped — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ida-escaped.md" || cf "(a) the card did not advance to qa_complete/"

  _qvp_land "$idb" bare '| AC1 | PASS | file:line | @EV@:@X@ "{"return_8th_0p", 8, 0}" |' "$line"
  _qvp_refused "(b) a quote with a bare inner double quote" "$idb" bare qa-verdict-quote-too-short
  case "$_QVP_OUT" in *'escape'*'\"'*'no double quote'*) : ;; *) cf "(b) the refusal does not name both routes: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-600)" ;; esac

  _qvp_land "$idc" otherword '| AC1 | PASS | file:line | @EV@:@X@ "{\"return_9th_0p\", 8, 0}" |' "$line"
  _qvp_refused "(c) an escaped quote that differs from the line by a word" "$idc" otherword qa-verdict-quote-not-found

  _qvp_land "$idd" substring '| AC1 | PASS | file:line | @EV@:@X@ "return_8th_0p" |' "$line"
  [ "$_QVP_RC" -eq 0 ] || cf "(d) a quote-free substring of the line — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idd-substring.md" || cf "(d) the card did not advance to qa_complete/"

  finish "finish-pr.sh reads \\\" inside a quote as a double quote: the whole line with escaped quotes lands (a), the bare form is refused as too short naming both routes (b), an escaped quote that differs by a word is refused as not found (c), and a quote-free substring lands (d)"
  teardown
}

# =============================================================================
# CASE — move-issue.sh <ID> qa_complete READS THE QA VERDICT TABLE AT THE TRUNK TIP.
# The direct-to-trunk route (no branch, no finish-pr.sh) and the by-hand landing both end in this
# move, so it runs the landing's own check. Each card is the real workflow's order: seeded in
# dev_complete/, the table either left as the template or filled, then moved as QA.
# (a) the template table, committed to the trunk: refused, naming register-commit.sh, nothing moved;
# (b) the Subject's own sequence — the table filled in a LOCAL commit that was not pushed — is
#     refused (the mover reads the trunk), and lands once that commit is on the trunk;
# (c) finish-pr.sh's own landing of a filled card still succeeds and says it skipped the check;
# (d) the skip cannot be passed by hand: --landed-at with a commit that is not that card's
#     squash on the trunk is refused, and the card stays put.
# =============================================================================
_mvq_template_table() {  # <card file> — the QA Verdict rows as the card templates ship them
  KIT_ROW='| AC1 | `<PASS \| PASS_AC_CORRECTED \| FAIL_AC \| FAIL_REGRESSION>` | `<placeholder>` | `<placeholder>` |' \
    perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$1"
  KIT_ROW='| shadow-check | — | — | `<assertions removed: none — or each removed or weakened assertion, with its replacement>` |' \
    perl -i -pe 's/^\| shadow-check \|.*\|$/$ENV{KIT_ROW}/' "$1"
  grep -qF '`<placeholder>`' "$1" && grep -qF '<assertions removed: none' "$1" \
    || _fixture_die "_mvq_template_table: the template rows were not planted in $1"
}

_mvq_seed_template() {  # <id> <slug> <title> [<path to keep the filled card at>] — a dev_complete card whose table is the template
  seed_issue dev_complete "$1" "$2" chore "$3"
  [ -z "${4:-}" ] || cp "$SB_WORK/progress/dev_complete/$1-$2.md" "$4"
  _mvq_template_table "$SB_WORK/progress/dev_complete/$1-$2.md"
}

case_move_issue_qa_complete_runs_the_verdict_check() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-694" idb="$SB_PREFIX-695" idc="$SB_PREFIX-696" idd="$SB_PREFIX-697"
  local out rc fb="$SB_WORK/progress/dev_complete/$SB_PREFIX-695-subject.md"

  # (c) a filled card with a branch, for finish-pr.sh.
  seed_issue dev_complete "$idc" landed chore "Filled card, landed by finish-pr.sh" "feature/$idc-work"
  # (a) a direct-to-trunk card whose table is the template, on the trunk; (b) the Subject's card,
  # its filled table kept aside for the local commit; (d) a template card for the forged-flag rows.
  _mvq_seed_template "$ida" direct "Direct to trunk, template table"
  _mvq_seed_template "$idb" subject "Table filled locally, not pushed" "$SB_TMP/$idb.filled"
  _mvq_seed_template "$idd" forged "Template table, forged skip"
  publish_sandbox
  seed_branch "$idc" work CHANGE696.txt

  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$ida" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a template table — move-issue.sh qa_complete exited 0"
  case "$out" in *register-commit.sh*) : ;; *) cf "(a) the refusal's Next does not name register-commit.sh: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  grep -q 'refusal=qa-verdict-evidence-missing' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-evidence-missing: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "progress/qa_complete/$ida-direct.md" && cf "(a) the card reached qa_complete/ despite the refusal"
  origin_has_path "progress/dev_complete/$ida-direct.md" || cf "(a) the card left dev_complete/ during the refusal"

  # (b) filled in the checkout, NOT published (a local commit on the trunk is refused earlier, as an unpushed trunk).
  cp "$SB_TMP/$idb.filled" "$fb"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$idb" qa_complete --role QA --note "Review PASS" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) the table filled in an unpublished commit — the move exited 0"
  origin_has_path "progress/qa_complete/$idb-subject.md" && cf "(b) the card reached qa_complete/ with the template table on the trunk"
  grep -q 'refusal=qa-verdict-' "$SB_TMP/rec-b"/*.tsv 2>/dev/null \
    || cf "(b) no progress record carries a qa-verdict refusal: $(cat "$SB_TMP/rec-b"/*.tsv 2>/dev/null | cut -c1-200)"
  # publish it the way the refusal says (a commit to the trunk, then a push); a failed push means the trunk moved on, which only an unrefused move above can cause
  git -C "$SB_WORK" add "progress/dev_complete/$idb-subject.md" >/dev/null 2>&1
  sbcommit -m "[QA] $idb: fill the verdict" --quiet >/dev/null 2>&1
  if git -C "$SB_WORK" push origin "$SB_TRUNK" --quiet >/dev/null 2>&1; then
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b2" ./scripts/move-issue.sh "$idb" qa_complete --role QA --note "Review PASS" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(b) the same move after publishing the table exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
    origin_has_path "progress/qa_complete/$idb-subject.md" || cf "(b) the card did not reach qa_complete/ once its table was on the trunk"
  else
    cf "(b) the filled table could not be published: the trunk had moved on"
  fi

  # (c) finish-pr.sh lands a filled card and the mover it calls skips the check, saying so.
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/finish-pr.sh" "$idc" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) finish-pr.sh on a filled card exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idc-landed.md" || cf "(c) the card did not reach qa_complete/"
  case "$out" in *"QA Verdict check skipped"*) : ;; *) cf "(c) the move did not say it skipped the check: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-300)" ;; esac

  # (d) the skip is not a flag a seat can pass by hand: a trunk commit that is not this card's squash.
  local other
  other="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK~1")"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/move-issue.sh "$idd" qa_complete --role QA --note "Review PASS" --landed-at "$other" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) --landed-at naming a commit that is not the card's squash — the move exited 0"
  grep -q 'refusal=landed-at-unverified' "$SB_TMP/rec-d"/*.tsv 2>/dev/null \
    || cf "(d) no progress record carries refusal=landed-at-unverified: $(cat "$SB_TMP/rec-d"/*.tsv 2>/dev/null | cut -c1-200)"
  case "$out" in *"Next:"*) : ;; *) cf "(d) the refusal names no next action: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-d2" ./scripts/move-issue.sh "$idd" qa_complete --role QA --note "Review PASS" --landed-at not-a-commit 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) --landed-at naming no commit — the move exited 0"
  origin_has_path "progress/qa_complete/$idd-forged.md" && cf "(d) the template card reached qa_complete/ through a forged --landed-at"

  finish "move-issue.sh <ID> qa_complete refuses a card whose QA Verdict table is the template on the trunk (a), including the table filled in the checkout but not published (b, which lands once published); finish-pr.sh's own landing of a filled card still succeeds and the mover says it skipped the check (c); --landed-at is verified against the card's squash on the trunk and a hand-passed value is refused (d)"
  teardown
}

# =============================================================================
# CASE — THE LANDING'S ACTIVITY ENTRY NAMES THE REVISIONS IT READ. A pointer is a coordinate in a
# tree that moves, so the card records which tree the QA Verdict was read in:
# (a) finish-pr.sh's entry names the branch tip the verdict gate read and the squash commit it
#     landed — both resolve in the repository, and the read one is the branch tip (the squash is not);
# (b) a direct-to-trunk move-issue.sh ... qa_complete names the trunk tip it read, and it resolves
#     to the commit the trunk stood at before the move.
# =============================================================================
case_qa_landing_activity_names_the_revision_read() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-698" idb="$SB_PREFIX-699"
  seed_issue dev_complete "$ida" landed chore "Landed by finish-pr.sh" "feature/$ida-work"
  seed_issue dev_complete "$idb" direct chore "Direct to trunk"
  publish_sandbox
  seed_branch "$ida" work CHANGE698.txt
  local tip entry out rc fa fb
  tip="$(git -C "$SB_WORK" rev-parse "feature/$ida-work")"

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  fa="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$ida-landed.md" 2>/dev/null)"
  entry="$(printf '%s\n' "$fa" | grep -F 'Review — PASS. Squash-merged' | tail -1)"
  [ -n "$entry" ] || cf "(a) the card carries no 'Review — PASS. Squash-merged' entry"
  # every 7+ hex token on the entry's line must resolve; the branch tip must be one, and the squash another
  local tok seen_tip=0 seen_other=0 n=0
  for tok in $(printf '%s\n' "$entry" | grep -oE "[0-9a-f]{7,40}"); do
    n=$((n + 1))
    git -C "$SB_WORK" cat-file -e "${tok}^{commit}" 2>/dev/null || { cf "(a) '$tok' on the entry does not resolve to a commit"; continue; }
    if [ "$(git -C "$SB_WORK" rev-parse "${tok}^{commit}")" = "$tip" ]; then seen_tip=1; else seen_other=1; fi
  done
  [ "$seen_tip" -eq 1 ] || cf "(a) the entry does not name the branch tip the gate read ($tip): $entry"
  [ "$seen_other" -eq 1 ] || cf "(a) the entry names no squash commit besides the branch tip: $entry"
  [ "$n" -ge 2 ] || cf "(a) the entry names fewer than two revisions: $entry"
  case "$entry" in *$'\n'*) cf "(a) the entry is not one line" ;; esac

  # (b) the trunk tip the move reads
  local before
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  before="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK")"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" ./scripts/move-issue.sh "$idb" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  fb="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$idb-direct.md" 2>/dev/null)"
  entry="$(printf '%s\n' "$fb" | grep -F 'direct to trunk' | tail -1)"
  [ -n "$entry" ] || cf "(b) the card carries no entry for the move"
  seen_tip=0
  for tok in $(printf '%s\n' "$entry" | grep -oE "[0-9a-f]{7,40}"); do
    git -C "$SB_WORK" cat-file -e "${tok}^{commit}" 2>/dev/null || { cf "(b) '$tok' on the entry does not resolve to a commit"; continue; }
    [ "$(git -C "$SB_WORK" rev-parse "${tok}^{commit}")" = "$before" ] && seen_tip=1
  done
  [ "$seen_tip" -eq 1 ] || cf "(b) the entry does not name the trunk tip the move read ($before): $entry"

  finish "finish-pr.sh's Activity entry names the branch tip the verdict gate read and the squash commit it landed (a), and a direct-to-trunk move to qa_complete names the trunk tip it read (b); every revision named resolves in the repository"
  teardown
}

# =============================================================================
# CASE — EVERY LANDING WRITES THE REVISION CLAUSE, ONE STRING ON BOTH ROUTES.
# The clause is "(verdict read at <short sha>)": finish-pr.sh appends it to an operator's --note
# instead of letting the note replace it, writes it alone when there is no note, and the direct-to-
# trunk move writes the same string. Each card is the real workflow's order: seeded in dev_complete/,
# published, the branch cut from the trunk where there is one, then the route run.
# (a) finish-pr.sh with --note: the entry holds the note's words and the clause, with the branch tip;
# (b) finish-pr.sh without --note: the clause is there, as the default note composes it;
# (c) move-issue.sh ... qa_complete, no branch: the same clause, with the trunk tip it read.
# =============================================================================
case_landing_note_always_carries_the_revision_clause() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-940" idb="$SB_PREFIX-941" idc="$SB_PREFIX-942"
  seed_issue dev_complete "$ida" withnote chore "Landed with an operator note" "feature/$ida-work"
  seed_issue dev_complete "$idb" nonote chore "Landed without a note" "feature/$idb-work"
  seed_issue dev_complete "$idc" direct chore "Direct to trunk"
  publish_sandbox
  seed_branch "$ida" work CHANGE940.txt
  seed_branch "$idb" work CHANGE941.txt
  local tipa tipb before out rc entry
  tipa="$(git -C "$SB_WORK" rev-parse --short "feature/$ida-work")"
  tipb="$(git -C "$SB_WORK" rev-parse --short "feature/$idb-work")"

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" --note "Reviewed by hand, all rows hold." 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) finish-pr.sh --note exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  entry="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$ida-withnote.md" 2>/dev/null | grep -F '→ qa_complete' | tail -1)"
  case "$entry" in *"Reviewed by hand, all rows hold."*) : ;; *) cf "(a) the operator's words are not on the entry: $entry" ;; esac
  case "$entry" in *"(verdict read at $tipa)"*) : ;; *) cf "(a) the entry does not hold '(verdict read at $tipa)': $entry" ;; esac
  # The plan shows the note as it will be written, clause included; the run's local-commit line does
  # not read as a failure on a run that then publishes.
  printf '%s\n' "$out" | grep -F 'Activity: "Reviewed by hand, all rows hold. (verdict read at '"$tipa"')' >/dev/null \
    || cf "(a) the Plan: line does not show the note with its revision clause: $(printf '%s\n' "$out" | grep -F 'Activity:' | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'NOT yet published' >/dev/null \
    && cf "(a) finish-pr.sh's local-commit line still says NOT yet published on a run that publishes: $(printf '%s\n' "$out" | grep -F 'NOT yet published' | tr '\n' '|')"

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) finish-pr.sh without --note exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  entry="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$idb-nonote.md" 2>/dev/null | grep -F '→ qa_complete' | tail -1)"
  case "$entry" in *"Squash-merged"*"(verdict read at $tipb)"*) : ;; *) cf "(b) the default entry does not hold '(verdict read at $tipb)': $entry" ;; esac

  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  before="$(git -C "$SB_WORK" rev-parse --short "origin/$SB_TRUNK")"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c" ./scripts/move-issue.sh "$idc" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" fetch origin --quiet >/dev/null 2>&1
  entry="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/qa_complete/$idc-direct.md" 2>/dev/null | grep -F '→ qa_complete' | tail -1)"
  case "$entry" in *"Review PASS, direct to trunk (verdict read at $before)"*) : ;; *) cf "(c) the direct move does not end '(verdict read at $before)': $entry" ;; esac
  printf '%s\n' "$out" | grep -F 'NOT yet published' >/dev/null \
    && cf "(c) move-issue.sh's local-commit line still says NOT yet published on a run that publishes: $(printf '%s\n' "$out" | grep -F 'NOT yet published' | tr '\n' '|')"

  finish "a landing's Activity entry carries '(verdict read at <sha>)' on both routes: finish-pr.sh appends it to an operator --note (a) and writes it in the default note (b), and the direct-to-trunk move writes the same string (c)"
  teardown
}

# =============================================================================
# CASE — A QA VERDICT ROW WHOSE EVIDENCE POINTER IS THE CARD'S OWN FILE REFUSES, ON EVERY ROUTE.
# The card records the review; it is not the content reviewed, and its path changes at every board
# move: a pointer written at progress/dev_complete/<card>.md resolves before the move and not after.
# Each card is the real workflow's order: seeded in dev_complete/, its table pointing at the card,
# published to the trunk, the branch cut from it where there is one, then the route run.
# This case is the landing route; the next is the direct-to-trunk mover and the reader.
# =============================================================================
_qsp_point() {  # <card file> <repo-relative target> — the AC1 row quotes the target's first line
  local f="$1" target="$2" l
  l="$(sed -n 1p "$SB_WORK/$target" 2>/dev/null)"
  [ -n "$l" ] || _fixture_die "_qsp_point: $target has no first line to quote"
  KIT_ROW="| AC1 | PASS | file:line | ${target}:1 \"${l}\" |" perl -i -pe 's/^\| AC1 \| PASS \| (?:test|file:line) \|.*\|$/$ENV{KIT_ROW}/' "$f"
  grep -qF -- "| AC1 | PASS | file:line | ${target}:1 " "$f" || _fixture_die "_qsp_point: the row was not planted in $f"
}

case_finish_pr_qa_verdict_self_pointer_refuses() {
  cf_reset
  make_sandbox

  local id="$SB_PREFIX-792" out rc
  seed_issue dev_complete "$id" landed chore "Landed by the script, row points at the card" "feature/$id-work"
  _qsp_point "$SB_WORK/progress/dev_complete/$id-landed.md" "progress/dev_complete/$id-landed.md"
  publish_sandbox
  seed_branch "$id" work CHANGE792.txt

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "a row naming the card's own file — finish-pr.sh exited 0"
  case "$out" in *"cite the content the AC is about, not the card"*) : ;; *) cf "the refusal's Next: does not say to cite the content, not the card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"progress/dev_complete/$id-landed.md:"*) : ;; *) cf "the refusal does not name the pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  grep -q 'refusal=qa-verdict-self-pointer' "$SB_TMP/rec"/*.tsv 2>/dev/null \
    || cf "no progress record carries refusal=qa-verdict-self-pointer: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "CHANGE792.txt" && cf "the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-landed.md" && cf "the card advanced despite the refusal"

  finish "the landing script refuses a QA Verdict row whose evidence pointer is the card's own file, before the merge, naming the pointer and the Next: line (cite the content, not the card), with a countable refusal=qa-verdict-self-pointer record"
  teardown
}

# =============================================================================
# CASE — THE SAME ROW REFUSES AT THE DIRECT-TO-TRUNK MOVE AND IN THE READER, AND ONLY THAT ROW.
# (a) move-issue.sh <ID> qa_complete, the pointer at the card's pre-move path (the shape of the run
#     that found it): refused with a record and a Next: line, the card stays in dev_complete/;
# (b) read-verdict.sh on a card already in qa_complete/ whose row names its old dev_complete/ path
#     (also unresolved there) and on one naming its current path: the gate's would-REFUSE line
#     names qa-verdict-self-pointer for both;
# (c) CONTROLS: a row pointing at another card's file lands, one pointing at ordinary content lands,
#     and the refused card lands once re-pointed at the content its AC is about.
# =============================================================================
case_qa_verdict_self_pointer_refuses_at_the_move_and_the_reader() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-791" idc="$SB_PREFIX-793" idc2="$SB_PREFIX-794" idd="$SB_PREFIX-795" ide="$SB_PREFIX-796" idf="$SB_PREFIX-797"
  local out rc id

  seed_issue dev_complete "$ida" direct chore "Direct to trunk, row points at the card" "n/a"
  _qsp_point "$SB_WORK/progress/dev_complete/$ida-direct.md" "progress/dev_complete/$ida-direct.md"
  # (b) cards already in qa_complete/: one names its old path, one its current path.
  seed_issue qa_complete "$idc" moved chore "In qa_complete/, row names the old path" "n/a"
  KIT_ROW="| AC1 | PASS | file:line | progress/dev_complete/$idc-moved.md:1 \"---\" |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$SB_WORK/progress/qa_complete/$idc-moved.md"
  seed_issue qa_complete "$idc2" here chore "In qa_complete/, row names the current path" "n/a"
  KIT_ROW="| AC1 | PASS | file:line | progress/qa_complete/$idc2-here.md:1 \"---\" |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$SB_WORK/progress/qa_complete/$idc2-here.md"
  grep -qF "progress/dev_complete/$idc-moved.md:1" "$SB_WORK/progress/qa_complete/$idc-moved.md" \
    && grep -qF "progress/qa_complete/$idc2-here.md:1" "$SB_WORK/progress/qa_complete/$idc2-here.md" \
    || _fixture_die "case_qa_verdict_self_pointer_refuses_at_the_move_and_the_reader: the (b) rows were not planted"
  # (c) controls: another card's file, ordinary content (the seed's default).
  seed_issue dev_complete "$idd" other chore "The card another card's row points at" "n/a"
  seed_issue dev_complete "$ide" cites chore "Row points at another card's file" "n/a"
  _qsp_point "$SB_WORK/progress/dev_complete/$ide-cites.md" "progress/dev_complete/$idd-other.md"
  seed_issue dev_complete "$idf" plain chore "Row points at ordinary content" "n/a"
  publish_sandbox

  # (a) the direct-to-trunk mover, at the pre-move path.
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" ./scripts/move-issue.sh "$ida" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a row naming the card's own pre-move path — move-issue.sh qa_complete exited 0"
  case "$out" in *"cite the content the AC is about, not the card"*) : ;; *) cf "(a) the refusal's Next: does not say to cite the content, not the card: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"progress/dev_complete/$ida-direct.md:"*) : ;; *) cf "(a) the refusal does not name the pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  grep -q 'refusal=qa-verdict-self-pointer' "$SB_TMP/rec-a"/*.tsv 2>/dev/null \
    || cf "(a) no progress record carries refusal=qa-verdict-self-pointer: $(cat "$SB_TMP/rec-a"/*.tsv 2>/dev/null | cut -c1-200)"
  origin_has_path "progress/qa_complete/$ida-direct.md" && cf "(a) the card reached qa_complete/ despite the refusal"
  origin_has_path "progress/dev_complete/$ida-direct.md" || cf "(a) the card left dev_complete/ during the refusal"

  # (b) read-verdict.sh names the rule for both spellings.
  for id in "$idc" "$idc2"; do
    out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$id" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(b) $id: read-verdict.sh exited $rc, want 0"
    case "$out" in *"would REFUSE this table (qa-verdict-self-pointer)"*) : ;; *) cf "(b) $id: the would-REFUSE line does not name qa-verdict-self-pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  done

  # (c) controls.
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c1" ./scripts/move-issue.sh "$ide" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a row pointing at another card's file — move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$ide-cites.md" || cf "(c) the card pointing at another card's file did not reach qa_complete/"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c2" ./scripts/move-issue.sh "$idf" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a row pointing at ordinary content — move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idf-plain.md" || cf "(c) the card pointing at ordinary content did not reach qa_complete/"

  # (c, last) the refused card, re-pointed at content and published, lands. A mover that let (a)
  # through has already moved it, which (a) reports.
  git -C "$SB_WORK" pull --ff-only --quiet >/dev/null 2>&1 || _fixture_die "case_qa_verdict_self_pointer_refuses_at_the_move_and_the_reader: the work checkout could not fast-forward to the trunk"
  if [ -f "$SB_WORK/progress/dev_complete/$ida-direct.md" ]; then
    _qsp_point "$SB_WORK/progress/dev_complete/$ida-direct.md" "ARCHIVE.md"
    git -C "$SB_WORK" add "progress/dev_complete/$ida-direct.md" >/dev/null 2>&1
    sbcommit -m "[QA] $ida: cite the content the AC is about" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || cf "(c) the re-pointed row could not be published"
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-c3" ./scripts/move-issue.sh "$ida" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "(c) the card re-pointed at content — move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
    origin_has_path "progress/qa_complete/$ida-direct.md" || cf "(c) the re-pointed card did not reach qa_complete/"
  else
    cf "(c) the refused card is not in dev_complete/ to be re-pointed"
  fi

  finish "a QA Verdict row whose evidence pointer is the card's own file is refused at the direct-to-trunk move to qa_complete/ at the card's pre-move path (a), with the Next: line and a countable record, and read-verdict.sh's would-REFUSE line names qa-verdict-self-pointer for the old path and the current path (b); a row pointing at another card's file or at ordinary content, and the refused card once re-pointed, still lands (c)"
  teardown
}

# =============================================================================
# CASE — THE RELEASE NOTES' SELF-POINTER `Verify:` LINE JUDGES WHAT THE GATE JUDGES.
# The line is read out of the shipped notes the way `kit-upgrade.sh --finish` reads it (that script's
# own notes_items reader, extracted at run time) and run under `bash -c` in the project root.
# Rows, in the real order (cards seeded, published to the trunk, then the line run):
#   (a) a clean tree: an in-flight card whose TABLE points at ordinary content            -> exit 0;
#   (b) an in-flight card whose PROSE names its own file plus `:` (a table that does not)   -> exit 0;
#   (c) a card in qa_complete/ whose table names its own file (not in flight)               -> exit 0;
#   (d) a planted self-pointer row on an in-flight card                                     -> exit 1;
#   (e) a project with no progress/ at all                                                  -> exit 0.
# =============================================================================
case_release_notes_self_pointer_verify_judges_what_the_gate_judges() {
  cf_reset
  make_sandbox
  local notes="$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" hist="$REAL_REPO_ROOT/process/KIT-RELEASE-HISTORY.md" ku="$SB_WORK/scripts/kit-upgrade.sh"
  [ -f "$notes" ] && [ -f "$ku" ] \
    || { skp "the self-pointer Verify: line judges what the gate judges" "process/KIT-RELEASE-NOTES.md or scripts/kit-upgrade.sh is absent from this tree"; teardown; return; }
  local fn="$SB_TMP/notes-items.sh" rows cmd
  sed -n '/^notes_items() {/,/^}/p' "$ku" > "$fn"
  [ -s "$fn" ] || _fixture_die "case_release_notes_self_pointer_verify_judges_what_the_gate_judges: scripts/kit-upgrade.sh has no notes_items reader to extract"
  rows="$( . "$fn"; if [ -f "$hist" ]; then notes_items "$notes" "$hist"; else notes_items "$notes"; fi )"
  cmd="$(printf '%s\n' "$rows" | awk -F'\t' '$3 ~ /points at its own card/ { print $5; exit }')"
  if [ -z "$cmd" ]; then
    skp "the self-pointer Verify: line judges what the gate judges" "no Action required item about a QA Verdict row pointing at its own card carries a Verify: line in the shipped notes"
    teardown; return
  fi

  local ida="$SB_PREFIX-781" idb="$SB_PREFIX-782" idc="$SB_PREFIX-783" idd="$SB_PREFIX-784" out rc
  seed_issue dev_complete "$ida" plain chore "Table points at ordinary content" "n/a"
  seed_issue in_progress "$idb" prose chore "Prose names its own file" "n/a"
  printf '\nSee progress/in_progress/%s-prose.md:12 for the earlier note.\n' "$idb" >> "$SB_WORK/progress/in_progress/$idb-prose.md"
  seed_issue qa_complete "$idc" landed chore "Landed card, table names its own file" "n/a"
  KIT_ROW="| AC1 | PASS | file:line | progress/qa_complete/$idc-landed.md:1 \"---\" |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROW}/' "$SB_WORK/progress/qa_complete/$idc-landed.md"
  grep -qF "progress/qa_complete/$idc-landed.md:1" "$SB_WORK/progress/qa_complete/$idc-landed.md" \
    || _fixture_die "case_release_notes_self_pointer_verify_judges_what_the_gate_judges: the qa_complete row was not planted"
  publish_sandbox
  _run() { ( cd "$1" && env -u KIT_PROGRESS_DIR bash -c "$cmd" </dev/null >"$SB_TMP/verify.out" 2>&1 ); }

  _run "$SB_WORK"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a,b,c) the line exited $rc on a tree with no in-flight self-pointer (a clean table, a card whose prose names its own file, a landed card): $(tr '\n' '|' < "$SB_TMP/verify.out" | cut -c1-300)"

  seed_issue dev_complete "$idd" planted chore "Table points at its own card" "n/a"
  _qsp_point "$SB_WORK/progress/dev_complete/$idd-planted.md" "progress/dev_complete/$idd-planted.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[QA] $idd: plant a self-pointer" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_release_notes_self_pointer_verify_judges_what_the_gate_judges: the planted card could not be published"
  _run "$SB_WORK"; rc=$?
  [ "$rc" -eq 1 ] || cf "(d) the line exited $rc, want 1, on an in-flight card whose QA Verdict row points at its own file: $(tr '\n' '|' < "$SB_TMP/verify.out" | cut -c1-300)"

  mkdir -p "$SB_TMP/bare-project"
  _run "$SB_TMP/bare-project"; rc=$?
  [ "$rc" -eq 0 ] || cf "(e) the line exited $rc in a project with no progress/: $(tr '\n' '|' < "$SB_TMP/verify.out" | cut -c1-300)"

  finish "the release notes' self-pointer Verify: line, run as kit-upgrade.sh --finish runs it, exits 0 on a clean tree, on an in-flight card whose prose names its own file and on a landed card, 1 on an in-flight card whose QA Verdict row points at its own file, and 0 where there is no progress/"
  teardown
}

# =============================================================================
# CASE — WHAT COUNTS AS THE CARD'S OWN FILE. The gate finds the card by its id under a progress/
# directory, not by the path of the file it was handed (read-verdict.sh hands it a scratch copy):
# every column's spelling, a leading ./, a slice's subtasks/ column and a different slug are the
# card; another card's id (including one that begins with this id's digits), a parent's slice, and a
# file outside progress/ that happens to share the card's name are not. The rows are checked through
# the gate itself, handed a copy of the card under another name.
# =============================================================================
case_qa_gate_self_pointer_spellings() {
  cf_reset
  make_sandbox

  local id="$SB_PREFIX-798" near="$SB_PREFIX-7980" other="$SB_PREFIX-799" col n=0 out rc q card="$SB_TMP/card.md"
  seed_issue dev_complete "$id" subject chore "The card under test" "n/a"
  seed_issue dev_complete "$near" nearid chore "Another id that begins with this id" "n/a"
  seed_issue dev_complete "$other" another chore "Another card" "n/a"
  mkdir -p "$SB_WORK/progress/subtasks/$id/dev_complete" "$SB_WORK/docs"
  printf '%s\n' '---' > "$SB_WORK/progress/subtasks/$id/dev_complete/$id-s1-slice.md"
  printf '%s\n' '---' > "$SB_WORK/docs/$id-subject.md"
  publish_sandbox
  cp "$SB_WORK/progress/dev_complete/$id-subject.md" "$card"

  _qsg_check() {  # <label> <pointer path> <self|notself>
    n=$((n + 1))
    q="$(git -C "$SB_WORK" show "HEAD:${2#./}" 2>/dev/null | sed -n 1p)"; [ -n "$q" ] || q='---'
    KIT_ROW="| AC1 | PASS | file:line | ${2}:1 \"${q}\" |" perl -i -pe 's/^\| AC1 \| PASS \| (?:test|file:line) \|.*\|$/$ENV{KIT_ROW}/' "$card"
    grep -qF -- "| AC1 | PASS | file:line | ${2}:1 " "$card" || _fixture_die "_qsg_check: the row for $1 was not planted"
    out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-$n" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$card" "$id" "$SB_WORK" HEAD 2>&1 )"; rc=$?
    case "$3" in
      self)
        [ "$rc" -ne 0 ] || cf "$1: $2 is the card's own file — the gate exited 0"
        grep -q 'refusal=qa-verdict-self-pointer' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
          || cf "$1: $2 — no record carries refusal=qa-verdict-self-pointer (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;;
      *)
        [ "$rc" -eq 0 ] || cf "$1: $2 is not the card's own file — the gate exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
        grep -q 'refusal=qa-verdict-self-pointer' "$SB_TMP/rec-$n"/*.tsv 2>/dev/null \
          && cf "$1: $2 is not the card's own file — it was refused as a self-pointer" ;;
    esac
  }

  for col in todo in_progress dev_complete qa_complete blocked done declined; do
    _qsg_check "(a) $col" "progress/$col/$id-subject.md" self
  done
  _qsg_check "(b) leading ./" "./progress/dev_complete/$id-subject.md" self
  _qsg_check "(c) a slice's own column" "progress/subtasks/$id/dev_complete/$id-s1-slice.md" notself
  _qsg_check "(d) another slug" "progress/qa_complete/$id-renamed-slug.md" self
  _qsg_check "(e) another card" "progress/dev_complete/$other-another.md" notself
  _qsg_check "(f) an id that begins with this id" "progress/dev_complete/$near-nearid.md" notself
  _qsg_check "(g) outside progress/" "docs/$id-subject.md" notself
  _qsg_check "(h) ordinary content" "ARCHIVE.md" notself

  finish "the gate takes the card's own file to be any file named <card id>-*.md under a progress/ directory — every column, a leading ./, a different slug — found by id and not by the path it was handed (a scratch copy here), and takes another card, an id that merely begins with this id, a parent's slice and a same-named file outside progress/ to be content"
  teardown
}

# =============================================================================
# CASE — AN `artifact` ROW CITES A FILE QA COMMITTED ON THE TRUNK, BY PATH AND FULL BLOB SHA, AND IT
# IS READ ON THE TRUNK, NEVER ON THE BRANCH BEING LANDED. The branch is cut BEFORE the artefact is
# committed (the ordinary order: QA writes on the trunk, reads on the branch), so a pointer read at
# the branch tip cannot find it. The two blob shas are written out, not derived from the tree the
# gate judges: 'render one\n' hashes to c13971e4…, 'a real change\n' (seed_branch's content) to 2ca9296c….
#   (a) LANDS: the artefact is on the trunk and the sha is its blob's (RED on a gate with no such kind);
#   (b) a sha that is not the blob's                   -> qa-verdict-pointer-unresolved, Next: names git rev-parse;
#   (c) a 12-hex prefix of the right sha                -> qa-verdict-pointer-unresolved, "not the full";
#   (d) the file exists on the BRANCH only              -> qa-verdict-pointer-unresolved (the branch cannot self-attest);
#   (e) the card's own file                             -> qa-verdict-self-pointer;
#   (f) every AC row is an artifact                     -> qa-verdict-no-observed;
#   (g) an unknown kind, `screenshot`                   -> qa-verdict-evidence-missing;
#   (h) the path is a directory                         -> qa-verdict-pointer-unresolved;
#   (i) the path is on neither side                     -> qa-verdict-pointer-unresolved;
#   (j) a path:line token beside a good pair, naming a file that is not there -> qa-verdict-pointer-unresolved;
#   (k) move-issue.sh <ID> qa_complete, direct to the trunk, accepts the row (a)'s landing accepted.
# =============================================================================
_qva_add_ac2() {  # <card file> <ac2 evidence kind> <ac2 evidence pointer> [<ac1 kind> <ac1 pointer>] — adds an AC2 bullet and its row
  local f="$1" row1='| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |'
  if [ -n "${4:-}" ]; then row1="| AC1 | PASS | ${4} | ${5} |"; fi
  perl -i -pe 's/^(- \[ \] AC1 — the sandbox.s seeded behaviour holds\.)$/$1\n- [ ] AC2 — a rendered screen shows the state./' "$f"
  KIT_ROWS="${row1}"$'\n'"| AC2 | PASS | ${2} | ${3} |" perl -i -pe 's/^\| AC1 \| PASS \| test \|.*\|$/$ENV{KIT_ROWS}/' "$f"
  grep -qF -- "| AC2 | PASS | ${2} | ${3} |" "$f" && grep -qF -- "- [ ] AC2 — a rendered screen" "$f" \
    || _fixture_die "_qva_add_ac2: the AC2 bullet and row were not planted in $f"
}
_qva_refused() {  # <label> <id> <rule> <out> <rc> <rec dir> — a refusal before the merge, with a record and a Next:
  local label="$1" id="$2" rule="$3" out="$4" rc="$5" rec="$6"
  [ "$rc" -ne 0 ] || cf "($label) finish-pr.sh exited 0"
  grep -q "refusal=$rule" "$rec"/*.tsv 2>/dev/null \
    || cf "($label) no progress record carries refusal=$rule: $(cat "$rec"/*.tsv 2>/dev/null | cut -c1-200)"
  case "$out" in *"Next:"*) : ;; *) cf "($label) the refusal names no Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  origin_has_path "CHANGE$id.txt" && cf "($label) the branch was merged before the refusal"
  origin_has_path "progress/qa_complete/$id-card.md" && cf "($label) the card advanced despite the refusal"
  return 0
}
case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk() {
  cf_reset
  make_sandbox

  local ok="c13971e4a02e4dd28792b6a4756b144ebaf30bca" other="0676ef193f605ad8a09540f9c1317bb820a4b436" branchonly="2ca9296cbd930919caf43554f685690dfb1d59af"
  local ida="$SB_PREFIX-880" idb="$SB_PREFIX-881" idc="$SB_PREFIX-882" idd="$SB_PREFIX-883" ide="$SB_PREFIX-884" idf="$SB_PREFIX-885"
  local idg="$SB_PREFIX-886" idh="$SB_PREFIX-887" idi="$SB_PREFIX-888" idj="$SB_PREFIX-889" idk="$SB_PREFIX-890" id out rc
  local ev="dev/evidence"

  for id in "$ida" "$idb" "$idc" "$idd" "$ide" "$idf" "$idg" "$idh" "$idi" "$idj"; do
    seed_issue dev_complete "$id" card chore "artifact row $id" "feature/$id-work"
  done
  seed_issue dev_complete "$idk" card chore "artifact row $idk" "n/a"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ida-card.md" artifact "$ev/$ida/render.png $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idb-card.md" artifact "$ev/$idb/render.png $other"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idc-card.md" artifact "$ev/$idc/render.png ${ok:0:12}"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idd-card.md" artifact "$ev/$idd/render.png $branchonly"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ide-card.md" artifact "progress/dev_complete/$ide-card.md $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idf-card.md" artifact "$ev/$idf/two.png $ok" artifact "$ev/$idf/render.png $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idg-card.md" screenshot "$ev/$idg/render.png $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idh-card.md" artifact "$ev/$idh $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idi-card.md" artifact "$ev/$idi/render.png $ok"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idj-card.md" artifact "$ev/$idj/render.png $ok nosuch.txt:3"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idk-card.md" artifact "$ev/$idk/render.png $ok"
  publish_sandbox
  # The branches are cut from the trunk as it stands now; (d)'s own file is the branch's marker.
  for id in "$ida" "$idb" "$idc" "$ide" "$idf" "$idg" "$idh" "$idi" "$idj"; do seed_branch "$id" work "CHANGE$id.txt"; done
  mkdir -p "$SB_WORK/$ev/$idd"
  seed_branch "$idd" work "$ev/$idd/render.png"
  # QA's artefacts reach the trunk AFTER every branch was cut: one metadata commit, as QA lands it.
  # Each cited artefact holds 'render one' (hash c13971e4…); (i)'s is nowhere, (h)'s is a directory.
  for id in "$ida" "$idb" "$idc" "$idf" "$idg" "$idj" "$idk"; do
    mkdir -p "$SB_WORK/$ev/$id"; printf 'render one\n' > "$SB_WORK/$ev/$id/render.png"
  done
  printf 'render one\n' > "$SB_WORK/$ev/$idf/two.png"
  mkdir -p "$SB_WORK/$ev/$idh"; printf 'render one\n' > "$SB_WORK/$ev/$idh/render.png"
  git -C "$SB_WORK" add "$ev" >/dev/null 2>&1
  sbcommit -m "[QA] commit the evidence artefacts" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk: the artefacts could not be published"
  origin_has_path "$ev/$ida/render.png" || _fixture_die "case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk: the artefact is not on the trunk"
  origin_has_path "$ev/$idd/render.png" && _fixture_die "case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk: (d)'s file reached the trunk, so it is not branch-only"

  local -a rows=("b|$idb|qa-verdict-pointer-unresolved|sha does not match|git rev-parse"
                 "c|$idc|qa-verdict-pointer-unresolved|not the full|git rev-parse"
                 "d|$idd|qa-verdict-pointer-unresolved|does not exist at|git rev-parse"
                 "e|$ide|qa-verdict-self-pointer||"
                 "f|$idf|qa-verdict-no-observed||"
                 "g|$idg|qa-verdict-evidence-missing|evidence kind 'screenshot'|"
                 "h|$idh|qa-verdict-pointer-unresolved|not a file|git rev-parse"
                 "i|$idi|qa-verdict-pointer-unresolved|does not exist at|git rev-parse"
                 "j|$idj|qa-verdict-pointer-unresolved|nosuch.txt:3|")
  local row label rid rule need next
  for row in "${rows[@]}"; do
    IFS='|' read -r label rid rule need next <<< "$row"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$rid" 2>&1 )"; rc=$?
    _qva_refused "$label" "$rid" "$rule" "$out" "$rc" "$SB_TMP/rec-$label"
    if [ -n "$need" ]; then
      case "$out" in *"$need"*) : ;; *) cf "($label) the refusal does not say '$need': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
    fi
    if [ -n "$next" ]; then
      case "$out" in *"$next"*) : ;; *) cf "($label) the Next: does not name '$next': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
    fi
  done

  # (a) the good row lands, and the control for the unquoted kinds is case_finish_pr_qa_verdict_unquoted_kinds_only_refuses.
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) an artifact row on the trunk — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$ida-card.md" || cf "(a) the card did not advance to qa_complete/"
  origin_has_path "CHANGE$ida.txt" || cf "(a) the squash-merged change is not on the trunk"

  # (k) the direct-to-trunk move reads the same row the same way.
  git -C "$SB_WORK" pull --ff-only --quiet >/dev/null 2>&1 || _fixture_die "case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk: the work checkout could not fast-forward to the trunk"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-k" ./scripts/move-issue.sh "$idk" qa_complete --role QA --note "Review PASS, direct to trunk" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(k) the same row on a direct-to-trunk card — move-issue.sh qa_complete exited $rc: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  origin_has_path "progress/qa_complete/$idk-card.md" || cf "(k) the card did not reach qa_complete/"

  finish "an artifact row (path plus full blob sha) resolves on the trunk and lands through finish-pr.sh although the branch was cut before the artefact existed (a) and through the direct-to-trunk move (k); a wrong sha (b), a short sha (c), a file on the branch only (d), the card's own file (e), a table of only artifact rows (f), an unknown kind (g), a directory (h), an absent path (i) and an unresolved path:line beside a good pair (j) are each refused before the merge with a countable rule and a Next:"
  teardown
}

# _qvr_project <channel> — PROJECT.md at the sandbox root, declaring the question channel on the line scripts/ask.sh and check-board.sh read it from.
_qvr_project() {
  printf '<!-- KIT-CLASS: KIT -->\n# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** `owner`\n- **Their channel:** `%s`\n' "$1" > "$SB_WORK/PROJECT.md"
}
# _qvr_q <parked card, or -> <answer mode> [<text>] — ONE question block on stdout, in the shape scripts/ask.sh writes (the heading, the Parks line, the To answer line), and then the
# answer the mode names: none, text (a block with the text), empty (the marker and nothing after it), pending (an unclosed `**Answer (pending`) or placeholder (the template's own text).
_qvr_q() {
  printf '# Question from QA, 2026-12-14T09:00:00Z\n\n**Asker:** QA\n**Time:** 2026-12-14T09:00:00Z\n'
  [ "$1" = - ] || printf '**Parks card:** %s\n' "$1"
  printf '**Question:** may the export drop the legacy column?\n\n**Working default (provisional):** keep it.\n\n'
  printf '**To answer:** add one block at the very end of this file, `**Answer (<YYYY-MM-DD>, <who>):** <the answer>`.\n'
  case "$2" in
    text)        printf '\n**Answer (2026-12-14, owner):** %s\n' "${3:-Yes, drop it.}" ;;
    empty)       printf '\n**Answer (2026-12-14, owner):**\n' ;;
    pending)     printf '\n**Answer (pending\n' ;;
    placeholder) printf '\n**Answer (2026-12-14, owner):** <the answer>\n' ;;
  esac
}

# =============================================================================
# CASE — A `ruling` ROW IS EVIDENCE ONLY WHEN THE QUESTION IT CITES IS ON THE TRUNK, ANSWERED, AT THAT BLOB, AND PARKED THIS CARD.
# A HUMAN_NEEDED row is refused by the landing; the way out is a human's answer, and until now nothing read whether one was given: QA changed the row to an ordinary PASS on other
# evidence and the trail was a commit nobody read. The `ruling` kind makes "a human ruled" something the gate reads. Its pointer is `<question file> <full blob sha>` (the artifact kind's
# own form, read at the trunk, so a branch cannot carry the answer), and the file must hold a non-empty `**Answer (` block and name this card on its `**Parks card:**` line.
#   (a) an answered question for this card, at the blob the row names: the card lands;
#   (b) a question with no Answer block: refused, the file named;
#   (c) an answered question that parks another card: refused, the other card named;
#   (d) an answered question edited AFTER the row named its blob (a later edit of an answered file): refused, the sha does not match;
#   (e) a question file that exists only on the branch: refused, it does not exist at the trunk;
#   (f) a question whose Answer block is empty (the marker and nothing after it): refused as unanswered;
#   (u) an answered question for this card with a `<!--` above its Answer block and no `-->`: refused, the unclosed comment named
#       (it hid the Answer from this reading, and the board, which strips no comment, reads it answered).
# Every refusal is qa-verdict-pointer-unresolved, carries a Next, and says the file must be on the trunk (the trunk-only rule).
# =============================================================================
case_finish_pr_qa_verdict_ruling_kind_reads_the_question_on_the_trunk() {
  cf_reset
  make_sandbox
  local ida="$SB_PREFIX-891" idb="$SB_PREFIX-892" idc="$SB_PREFIX-893" idd="$SB_PREFIX-894" ide="$SB_PREFIX-895" idf="$SB_PREFIX-896" idu="$SB_PREFIX-897" id out rc
  local q="dev/questions" sha_a sha_d sha_e
  for id in "$ida" "$idb" "$idc" "$idd" "$ide" "$idf" "$idu"; do seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/$q"
  _qvr_project "$q/"
  _qvr_q "$ida" text > "$SB_WORK/$q/a-ask.md"
  _qvr_q "$idb" none > "$SB_WORK/$q/b-ask.md"
  _qvr_q "$SB_PREFIX-999" text > "$SB_WORK/$q/c-ask.md"
  _qvr_q "$idd" text > "$SB_WORK/$q/d-ask.md"
  _qvr_q "$idf" empty > "$SB_WORK/$q/f-ask.md"; { _qvr_q "$idu" none; printf '\n<!-- a draft note, never closed\n\n**Answer (2026-12-14, owner):** Yes, drop it.\n'; } > "$SB_WORK/$q/u-ask.md"
  sha_a="$(git -C "$SB_WORK" hash-object "$SB_WORK/$q/a-ask.md")"; sha_d="$(git -C "$SB_WORK" hash-object "$SB_WORK/$q/d-ask.md")"
  _qvr_q "$ide" text > "$SB_WORK/$q/e-ask.md"; sha_e="$(git -C "$SB_WORK" hash-object "$SB_WORK/$q/e-ask.md")"; mv "$SB_WORK/$q/e-ask.md" "$SB_TMP/e-ask.md"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ida-card.md" ruling "$q/a-ask.md $sha_a"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idb-card.md" ruling "$q/b-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/b-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idc-card.md" ruling "$q/c-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/c-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idd-card.md" ruling "$q/d-ask.md $sha_d"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ide-card.md" ruling "$q/e-ask.md $sha_e"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idf-card.md" ruling "$q/f-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/f-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idu-card.md" ruling "$q/u-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/u-ask.md")"
  publish_sandbox
  for id in "$ida" "$idb" "$idc" "$idd" "$idf" "$idu"; do seed_branch "$id" work "CHANGE$id.txt"; done
  mkdir -p "$SB_WORK/$q"; cp "$SB_TMP/e-ask.md" "$SB_WORK/$q/e-ask.md"
  seed_branch "$ide" work "$q/e-ask.md"
  # (d) the answered file is edited on the trunk after the row named its blob.
  printf '\n(a later edit of the answered file)\n' >> "$SB_WORK/$q/d-ask.md"
  git -C "$SB_WORK" add "$q/d-ask.md" >/dev/null 2>&1; sbcommit -m "[PM] edit the answered question" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_finish_pr_qa_verdict_ruling_kind_reads_the_question_on_the_trunk: the edit could not be published"
  origin_has_path "$q/a-ask.md" || _fixture_die "case_finish_pr_qa_verdict_ruling_kind_reads_the_question_on_the_trunk: the question is not on the trunk"
  origin_has_path "$q/e-ask.md" && _fixture_die "case_finish_pr_qa_verdict_ruling_kind_reads_the_question_on_the_trunk: (e)'s question reached the trunk, so it is not branch-only"

  local -a rows=("b|$idb|has no Answer block"
                 "c|$idc|parks $SB_PREFIX-999"
                 "d|$idd|sha does not match"
                 "e|$ide|does not exist at"
                 "f|$idf|has no Answer block"
                 "u|$idu|with no \`-->\` or \`--!>\` after it")
  local row label rid need
  for row in "${rows[@]}"; do
    IFS='|' read -r label rid need <<< "$row"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$rid" 2>&1 )"; rc=$?
    _qva_refused "$label" "$rid" qa-verdict-pointer-unresolved "$out" "$rc" "$SB_TMP/rec-$label"
    case "$out" in *"$need"*) : ;; *) cf "($label) the refusal does not say '$need': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
    case "$out" in *"ruling"*"trunk"*) : ;; *) cf "($label) the Next does not say a ruling row cites a question that is on the trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  done
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) an answered ruling row for this card on the trunk — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$ida-card.md" || cf "(a) the card did not advance to qa_complete/"
  finish "a ruling row lands when its question is on the trunk, answered, at the named blob and parks this card (a), and is refused (qa-verdict-pointer-unresolved, a Next naming the trunk-only rule) for a question with no Answer block (b), one parking another card (c), an answered file edited after the row named it (d), a branch-only file (e) and an empty Answer block (f), and a file with an unclosed \`<!--\` (u), named as such"
  teardown
}

# =============================================================================
# CASE — A `ruling` ROW READS THE ONE QUESTION THIS CARD PARKED, IN THE CHANNEL THE PROJECT DECLARES, AND NOTHING ELSE IN THE FILE.
# scripts/ask.sh writes one question per file in a directory channel. The reader took the file's FIRST Parks line and ANY `**Answer (` block anywhere in it, so a card whose question was
# unanswered passed on another card's answer. A file that holds more than one `# Question from` block is refused whatever the channel (an answer is added at the very end of a file whichever
# question it is for, so in such a file none can be tied to its question: a hand-assembled file, or an old one-file channel moved into the directory), and the one question left is read as a block.
# A directory channel, the rows of a file holding two questions, then of single-question files:
#   (g) this card's question unanswered, ANOTHER card's answered, below it: refused, the file said to hold two questions;
#   (h) the reverse order, another card's question unanswered above this card's answered one: refused the same (this row landed before the count check);
#   (t) two questions and ONE answer appended at the very end, the first question's by intent, read as the second's by position: the second question's card is refused;
#   (i) the template's own placeholder answer (`<the answer>`): refused as unanswered;
#   (j) an unclosed `**Answer (pending`: refused as unanswered;
#   (k) a `**Parks card:**` line for this card inside an HTML comment, the real one naming another card: refused, the other card named;
#   (l) an answered question for this card in a file that is not in the declared channel (README-notq.md at the root): refused, the channel named;
#   (m) a card id that is a prefix of the id its question parks, and the reverse: each refused, the other id named (the card is compared whole, never as a substring).
# =============================================================================
case_finish_pr_qa_verdict_ruling_reads_this_cards_own_question_in_the_declared_channel() {
  cf_reset
  make_sandbox
  local q="dev/questions" id out rc row label rid need other="$SB_PREFIX-999"
  local idt="$SB_PREFIX-877" idg="$SB_PREFIX-871" idh="$SB_PREFIX-872" idi="$SB_PREFIX-873" idj="$SB_PREFIX-874" idk="$SB_PREFIX-875" idl="$SB_PREFIX-876" idm1="$SB_PREFIX-81" idm2="$SB_PREFIX-810"
  for id in "$idg" "$idh" "$idi" "$idj" "$idk" "$idl" "$idm1" "$idm2" "$idt"; do seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/$q"
  _qvr_project "$q/"
  { _qvr_q "$idg" none; echo; _qvr_q "$other" text; } > "$SB_WORK/$q/g-ask.md"
  { _qvr_q "$other" none; echo; _qvr_q "$idh" text; } > "$SB_WORK/$q/h-ask.md"
  { _qvr_q "$other" none; echo; _qvr_q "$idt" none; printf '\n**Answer (2026-12-14, owner):** Yes, drop it.\n'; } > "$SB_WORK/$q/t-ask.md"
  _qvr_q "$idi" placeholder > "$SB_WORK/$q/i-ask.md"
  _qvr_q "$idj" pending > "$SB_WORK/$q/j-ask.md"
  { printf '# Question from QA, 2026-12-14T09:00:00Z\n\n<!--\n**Parks card:** %s\n-->\n**Asker:** QA\n**Parks card:** %s\n**Question:** may the export drop the legacy column?\n\n' "$idk" "$other"
    printf '**To answer:** add one block at the very end of this file.\n\n**Answer (2026-12-14, owner):** Yes, drop it.\n'; } > "$SB_WORK/$q/k-ask.md"
  _qvr_q "$idl" text > "$SB_WORK/README-notq.md"
  _qvr_q "$idm2" text > "$SB_WORK/$q/m1-ask.md"   # parks the longer id, cited by the card with the shorter (the card id is a prefix of the parked one)
  _qvr_q "$idm1" text > "$SB_WORK/$q/m2-ask.md"   # parks the shorter id, cited by the card with the longer (the parked id is a prefix of the card's)
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idg-card.md" ruling "$q/g-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/g-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idh-card.md" ruling "$q/h-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/h-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idt-card.md" ruling "$q/t-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/t-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idi-card.md" ruling "$q/i-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/i-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idj-card.md" ruling "$q/j-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/j-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idk-card.md" ruling "$q/k-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/k-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idl-card.md" ruling "README-notq.md $(git -C "$SB_WORK" hash-object "$SB_WORK/README-notq.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idm1-card.md" ruling "$q/m1-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/m1-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idm2-card.md" ruling "$q/m2-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/m2-ask.md")"
  publish_sandbox
  for id in "$idg" "$idh" "$idi" "$idj" "$idk" "$idl" "$idm1" "$idm2" "$idt"; do seed_branch "$id" work "CHANGE$id.txt"; done
  local -a rows=("g|$idg|holds 2 questions"
                 "h|$idh|holds 2 questions"
                 "t|$idt|holds 2 questions"
                 "i|$idi|has no Answer block"
                 "j|$idj|has no Answer block"
                 "k|$idk|parks $other"
                 "l|$idl|question channel"
                 "m1|$idm1|parks $idm2"
                 "m2|$idm2|parks $idm1")
  for row in "${rows[@]}"; do
    IFS='|' read -r label rid need <<< "$row"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$rid" 2>&1 )"; rc=$?
    _qva_refused "$label" "$rid" qa-verdict-pointer-unresolved "$out" "$rc" "$SB_TMP/rec-$label"
    case "$out" in *"$need"*) : ;; *) cf "($label) the refusal does not say '$need': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  done
  finish "a ruling row is refused for a file that holds two questions whichever is answered (g, h) and for an answer appended at the end (t), and, in a file of one question, for the template's placeholder answer (i), an unclosed Answer (j), a Parks line inside a comment (k), a file outside the declared channel (l) and a card id that is a prefix of the parked one or the reverse (m)"
  teardown
}

# =============================================================================
# CASE — A `ruling` ROW IS REFUSED WHERE THE DECLARED CHANNEL IS A SINGLE FILE.
# A channel that names a file has each question appended to it (scripts/ask.sh), and every question's `**To answer:**` line says to add the answer "at the very end of this file": the answers
# of several questions all land in the LAST question's block, so no answer in such a file can be tied to the question it is for (check-board.sh's answered-question arm says the same and lists
# nothing). The reader does not guess: it refuses every ruling row cited from a one-file channel, saying so and naming the route (a directory channel, one file per question).
#   (n) this card's question unanswered and another card's answered further down the same file: refused;
#   (o) this card's question the answered one, below another card's unanswered one (the layout a block reading would have let through): refused;
#   (p) a file that is not the declared one (dev/other.md), answered for this card: refused, the one-file channel named;
#   (q) two questions and ONE answer appended at the very end, which is the first question's by intent and is read as the second's by position: BOTH cards are refused.
# =============================================================================
case_finish_pr_qa_verdict_ruling_is_refused_where_the_channel_is_one_file() {
  cf_reset
  make_sandbox
  local ch="dev/questions.md" id out rc row label rid other="$SB_PREFIX-999"
  local idn="$SB_PREFIX-861" ido="$SB_PREFIX-862" idp="$SB_PREFIX-863" idq1="$SB_PREFIX-864" idq2="$SB_PREFIX-865"
  _qvr_refused_one_file() {  # <label> <card id> — the landing is refused for the pointer, the channel is named as one file, and a directory channel is the route
    local l="$1" r="$2" o rc2
    o="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$l" "$SB_WORK/scripts/finish-pr.sh" "$r" 2>&1 )"; rc2=$?
    _qva_refused "$l" "$r" qa-verdict-pointer-unresolved "$o" "$rc2" "$SB_TMP/rec-$l"
    case "$o" in *"one file"*) : ;; *) cf "($l) the refusal does not say the channel is one file: $(printf '%s' "$o" | tr '\n' '|' | cut -c1-400)" ;; esac
    case "$o" in *"directory"*) : ;; *) cf "($l) the Next does not name the route, a directory channel with one file per question: $(printf '%s' "$o" | tr '\n' '|' | cut -c1-400)" ;; esac
  }
  for id in "$idn" "$ido" "$idp"; do seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/dev"
  _qvr_project "$ch"
  { _qvr_q "$idn" none; echo; _qvr_q "$other" text; echo; _qvr_q "$ido" text; } > "$SB_WORK/$ch"
  _qvr_q "$idp" text > "$SB_WORK/dev/other.md"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idn-card.md" ruling "$ch $(git -C "$SB_WORK" hash-object "$SB_WORK/$ch")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ido-card.md" ruling "$ch $(git -C "$SB_WORK" hash-object "$SB_WORK/$ch")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idp-card.md" ruling "dev/other.md $(git -C "$SB_WORK" hash-object "$SB_WORK/dev/other.md")"
  publish_sandbox
  for id in "$idn" "$ido" "$idp"; do seed_branch "$id" work "CHANGE$id.txt"; done
  _qvr_refused_one_file n "$idn"
  _qvr_refused_one_file o "$ido"
  _qvr_refused_one_file p "$idp"
  teardown
  # (q) the channel file itself: two questions, then ONE answer appended at the very end (the first question's, by intent)
  make_sandbox
  for id in "$idq1" "$idq2"; do seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/dev"
  _qvr_project "$ch"
  { _qvr_q "$idq1" none; echo; _qvr_q "$idq2" none; printf '\n**Answer (2026-12-14, owner):** Yes, drop it.\n'; } > "$SB_WORK/$ch"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idq1-card.md" ruling "$ch $(git -C "$SB_WORK" hash-object "$SB_WORK/$ch")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idq2-card.md" ruling "$ch $(git -C "$SB_WORK" hash-object "$SB_WORK/$ch")"
  publish_sandbox
  for id in "$idq1" "$idq2"; do seed_branch "$id" work "CHANGE$id.txt"; done
  _qvr_refused_one_file q1 "$idq1"
  _qvr_refused_one_file q2 "$idq2"
  teardown
  # (r) a line that names two directories names no channel: the row is refused for that, though its file sits in the first of them
  make_sandbox
  id="$SB_PREFIX-866"; seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"
  mkdir -p "$SB_WORK/dev/questions"
  printf '# PROJECT.md\n\n- **`principal:`** `owner`\n- **Their channel:** `dev/questions/` or `docs/questions/`\n' > "$SB_WORK/PROJECT.md"
  _qvr_q "$id" text > "$SB_WORK/dev/questions/a-ask.md"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$id-card.md" ruling "dev/questions/a-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/dev/questions/a-ask.md")"
  publish_sandbox; seed_branch "$id" work "CHANGE$id.txt"
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-r" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
  _qva_refused r "$id" qa-verdict-pointer-unresolved "$out" "$rc" "$SB_TMP/rec-r"
  case "$out" in *"names no path, or more than one"*) : ;; *) cf "(r) the refusal does not say the channel line names two: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  finish "a ruling row cited from a project whose declared channel is a single file is refused, whichever question of the file is answered and wherever the one appended answer sits (the second question's card is not given the first's answer), with the channel named as one file and a directory channel named as the route"
  teardown
}

# _qvr_q2 <stem> <points: 0 or 2> <parks lines, ';'-separated, '-' for none> <header id, '-' for none, 'none' for no block> <answer body, \n-separated> — ONE v2 question
# (process/contracts/ask.md § 5a) in the shape scripts/ask.sh writes: the id (the file's stem), the Parks lines above `**Question:**`, the points, the To answer line, then the answer block.
_qvr_q2() {
  local stem="$1" np="$2" parks="$3" hid="$4" body="$5" p
  printf '# Question from QA, 2026-12-14T090000Z\n\n**Question id:** %s\n**Asker:** QA\n**Time:** 2026-12-14T090000Z\n' "$stem"
  if [ "$parks" != - ]; then
    printf '%s\n' "$parks" | tr ';' '\n' | while IFS= read -r p; do printf '**Parks card:** %s\n' "$p"; done
  fi
  printf '**Question:** two things about the legacy export.\n\n'
  [ "$np" -eq 0 ] || printf '**Points:**\n- **P1:** May the export drop the legacy column? *Default: keep it.*\n- **P2:** Is the 30-day retention window final? *Default: yes.*\n\n'
  printf '**To answer:** edit the block at the end.\n\n'
  case "$hid" in
    none) : ;;
    -) printf '**Answer (2026-12-15, owner):**\n' ;;
    *) printf '**Answer (2026-12-15, owner) to %s:**\n' "$hid" ;;
  esac
  [ -z "$body" ] || printf '%b\n' "$body"
}

# =============================================================================
# CASE — A `ruling` ROW ON A v2 QUESTION READS THE POINTS ITS CARD PARKS, AND NOTHING ELSE.
# A v2 question (process/contracts/ask.md § 5a) carries an id, its points and an answer block that names the id; a card parks on the points its `**Parks card:**` lines name (several
# lines are the union; a line with no `(P<n>)` parks on every point). The gate reads the state of THOSE points through lib/pm-field.sh's kit_answer_state. A v1 file reads as it always
# has (the cases above are its pin). Every refusal is qa-verdict-pointer-unresolved with a Next sentence of its own:
#   (a) P1 answered, P2 still the skeleton's placeholder, the card parks P1: lands;
#   (b) the same file shape, the card parks P2: refused, P2 named open;
#   (c) a bare answer on no point's line in a two-point question, the card parks P1: refused as ambiguous, the Next asks for an answer per point;
#   (d) the header names another question's id: refused, the Next says the block answers another question;
#   (e) the card parks every point (no `(P<n>)`), P2 open: refused, P2 named;
#   (f) the card parks every point and both are answered: lands;
#   (g) the card parks P3, which the question does not list: refused, P3 named;
#   (h) the card on two Parks lines (P1, P2), P2 open: refused, P2 named (the union);
#   (i) a single-point v2 question with `P1: yes`: lands;
#   (j) a single-point v2 question answered on the header line: lands;
#   (k) THE HABIT-APPEND: the skeleton left as written and an id-less `**Answer` block appended below it: refused, the Next says to fill the answer block above and that an appended
#       block without the id is not read;
#   (l) a Parks line naming this card forged inside the question text (below `**Question:**`), the real one parking another card: refused, the other card named;
#   (m) the card parks P1 and P2 on two lines, both answered: lands;
#   (s) a pm-field.sh without kit_question_is_v2 (older than qa-gate.sh), a ruling row that would land: refused `qa-verdict-library-mixed`, naming the function and the fix.
#   (n)-(r) a Parks line for this card whose point is not `P<n>`, with P2 open: `( )`, a TAB, `( )` with CRLF, `(P?)` with a file named P1 where the gate runs (a glob), `(Px)`:
#       each refused as malformed, the point text named (read as no point at all, it parked the card on nothing, and the row landed).
# =============================================================================
case_a_ruling_row_on_a_v2_question_reads_the_points_its_card_parks() {
  cf_reset
  make_sandbox
  local q="dev/questions" id out rc row label rid need other="$SB_PREFIX-999" f
  local ida="$SB_PREFIX-701" idb="$SB_PREFIX-702" idc="$SB_PREFIX-703" idd="$SB_PREFIX-704" ide="$SB_PREFIX-705" idf="$SB_PREFIX-706" idg="$SB_PREFIX-707"
  local idh="$SB_PREFIX-708" idi="$SB_PREFIX-709" idj="$SB_PREFIX-710" idk="$SB_PREFIX-711" idl="$SB_PREFIX-712" idm="$SB_PREFIX-713"
  local idn="$SB_PREFIX-714" ido="$SB_PREFIX-715" idp="$SB_PREFIX-716" idq="$SB_PREFIX-717" idr="$SB_PREFIX-718" ids="$SB_PREFIX-719"
  local skel2='P1: <yes | no | your words>\nP2: <yes | no | your words>' p1only='P1: no, keep it until the Q1 migration\nP2: <yes | no | your words>' both='P1: no, keep it\nP2: yes'
  for id in "$ida" "$idb" "$idc" "$idd" "$ide" "$idf" "$idg" "$idh" "$idi" "$idj" "$idk" "$idl" "$idm" "$idn" "$ido" "$idp" "$idq" "$idr" "$ids"; do seed_issue dev_complete "$id" card chore "ruling row $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/$q"
  _qvr_project "$q/"
  _qvr_q2 a-ask 2 "$ida (P1)" a-ask "$p1only" > "$SB_WORK/$q/a-ask.md"
  _qvr_q2 b-ask 2 "$idb (P2)" b-ask "$p1only" > "$SB_WORK/$q/b-ask.md"
  _qvr_q2 c-ask 2 "$idc (P1)" c-ask 'yes' > "$SB_WORK/$q/c-ask.md"
  _qvr_q2 d-ask 2 "$idd (P1)" 2026-12-01T000000Z-PM-ask "$both" > "$SB_WORK/$q/d-ask.md"
  _qvr_q2 e-ask 2 "$ide" e-ask "$p1only" > "$SB_WORK/$q/e-ask.md"
  _qvr_q2 f-ask 2 "$idf" f-ask "$both" > "$SB_WORK/$q/f-ask.md"
  _qvr_q2 g-ask 2 "$idg (P3)" g-ask "$both" > "$SB_WORK/$q/g-ask.md"
  _qvr_q2 h-ask 2 "$idh (P1);$idh (P2)" h-ask "$p1only" > "$SB_WORK/$q/h-ask.md"
  _qvr_q2 i-ask 0 "$idi" i-ask 'P1: yes' > "$SB_WORK/$q/i-ask.md"
  { _qvr_q2 j-ask 0 "$idj" none ''; printf '**Answer (2026-12-15, owner) to j-ask:** yes, drop it\n'; } > "$SB_WORK/$q/j-ask.md"
  { _qvr_q2 k-ask 2 "$idk (P1)" k-ask "$skel2"; printf '\n**Answer (2026-12-15, owner):** P1: yes\n'; } > "$SB_WORK/$q/k-ask.md"
  _qvr_q2 l-ask 2 "$other (P1)" l-ask "$both" | awk -v id="$idl" '{ print } /^\*\*Question:\*\*/ { print "**Parks card:** " id " (P1)" }' > "$SB_WORK/$q/l-ask.md"
  _qvr_q2 m-ask 2 "$idm (P1);$idm (P2)" m-ask "$both" > "$SB_WORK/$q/m-ask.md"
  _qvr_q2 n-ask 2 "$idn ( )" n-ask "$p1only" > "$SB_WORK/$q/n-ask.md"
  _qvr_q2 o-ask 2 "$ido ("$'\t'")" o-ask "$p1only" > "$SB_WORK/$q/o-ask.md"
  _qvr_q2 p-ask 2 "$idp ( )" p-ask "$p1only" | awk '/^\*\*Parks card:\*\*/ { printf "%s\r\n", $0; next } { print }' > "$SB_WORK/$q/p-ask.md"
  _qvr_q2 q-ask 2 "$idq (P?)" q-ask "$p1only" > "$SB_WORK/$q/q-ask.md"
  _qvr_q2 r-ask 2 "$idr (Px)" r-ask "$p1only" > "$SB_WORK/$q/r-ask.md"
  _qvr_q2 s-ask 0 "$ids" s-ask 'P1: yes' > "$SB_WORK/$q/s-ask.md"
  printf 'a file whose name the gate must not glob a point into\n' > "$SB_WORK/P1"
  grep -q $'\r$' "$SB_WORK/$q/p-ask.md" && grep -q $'\t' "$SB_WORK/$q/o-ask.md" || _fixture_die "${FUNCNAME[0]}: (o) or (p) was not planted with its TAB or CR"
  grep -q "^\*\*Parks card:\*\* $idl (P1)" "$SB_WORK/$q/l-ask.md" || _fixture_die "${FUNCNAME[0]}: (l)'s forged Parks line was not planted"
  for f in a b c d e f g h i j k l m n o p q r s; do
    eval "id=\$id$f"
    _qva_add_ac2 "$SB_WORK/progress/dev_complete/$id-card.md" ruling "$q/$f-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/$f-ask.md")"
  done
  publish_sandbox
  for id in "$ida" "$idb" "$idc" "$idd" "$ide" "$idf" "$idg" "$idh" "$idi" "$idj" "$idk" "$idl" "$idm" "$idn" "$ido" "$idp" "$idq" "$idr" "$ids"; do seed_branch "$id" work "CHANGE$id.txt"; done
  local -a rows=("b|$idb|P2 is open"
                 "c|$idc|answer per point"
                 "d|$idd|answers another question"
                 "e|$ide|P2 is open"
                 "g|$idg|P3, which the question does not list"
                 "h|$idh|P2 is open"
                 "k|$idk|an appended block without the id is not read"
                 "l|$idl|parks $other"
                 "n|$idn|malformed"
                 "o|$ido|malformed"
                 "p|$idp|malformed"
                 "q|$idq|(P?) is malformed"
                 "r|$idr|(Px) is malformed")
  for row in "${rows[@]}"; do
    IFS='|' read -r label rid need <<< "$row"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$rid" 2>&1 )"; rc=$?
    _qva_refused "$label" "$rid" qa-verdict-pointer-unresolved "$out" "$rc" "$SB_TMP/rec-$label"
    case "$out" in *"$need"*) : ;; *) cf "($label) the refusal does not say '$need': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  done
  for row in "a|$ida" "f|$idf" "i|$idi" "j|$idj" "m|$idm"; do
    IFS='|' read -r label rid <<< "$row"
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$rid" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "($label) a ruling row whose card's points are answered — finish-pr.sh exited $rc: $(printf '%s' "$out" | grep -E 'Error|Next|\(AC2' | tr '\n' '|' | cut -c1-500)"
    origin_has_path "progress/qa_complete/$rid-card.md" || cf "($label) the card did not advance to qa_complete/"
  done
  # (s) a pm-field.sh older than qa-gate.sh (no kit_question_is_v2) with a ruling row that would land: refused qa-verdict-library-mixed, by name, with the fix; not read as v1 behind a "command not found"
  sed -i.bak 's/^kit_question_is_v2()/kit_question_is_v2_removed()/' "$SB_WORK/scripts/lib/pm-field.sh" && rm -f "$SB_WORK/scripts/lib/pm-field.sh.bak"
  ! grep -q '^kit_question_is_v2()' "$SB_WORK/scripts/lib/pm-field.sh" || _fixture_die "${FUNCNAME[0]}: (s) kit_question_is_v2 was not removed from the sandbox's pm-field.sh"
  publish_sandbox   # the landing tool must be the trunk's committed copy, or it refuses on that first
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-s" "$SB_WORK/scripts/finish-pr.sh" "$ids" 2>&1 )"; rc=$?
  _qva_refused s "$ids" qa-verdict-library-mixed "$out" "$rc" "$SB_TMP/rec-s"
  case "$out" in *"kit_question_is_v2"*"re-run ./scripts/kit-upgrade.sh"*) : ;; *) cf "(s) the refusal does not name kit_question_is_v2 and the fix: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"command not found"*) cf "(s) the refusal carries a shell 'command not found': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "a ruling row on a v2 question reads the points its card parks: it lands when they are answered (a, f, i, j, m), and a ruling row read with a pm-field.sh that lacks kit_question_is_v2 is refused qa-verdict-library-mixed (s) and is refused with a Next of its own for an open point (b, e, h, the union), an ambiguous answer (c), another question's id (d), a point the question does not list (g), an id-less block appended below the skeleton (k) and a Parks line forged below the question (l), and a Parks line whose point is not P<n> (n-r: empty, a TAB, CRLF, a glob, garbage)"
  teardown
}

# =============================================================================
# CASE — A SLICE'S MOVE READS A `ruling` ROW THE WAY A LANDING DOES.
# subtask.sh move <slice> qa_complete runs the same verdict check as the landing, so a slice's own ruling row is judged by the same reader, against the SLICE's id:
#   (a) a slice whose ruling row cites an answered question that parks the slice: moves;
#   (b) a slice whose row cites an answered question that parks another card: refused (qa-verdict-pointer-unresolved), the slice left in dev_complete/.
# =============================================================================
case_a_slice_move_reads_a_ruling_row_against_the_slices_own_id() {
  cf_reset
  local L="subtask.sh move <slice> qa_complete reads a ruling row against the slice's own id: a question that parks the slice lets it move, and one that parks another card refuses the move with the card named"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local p="$SB_PREFIX-851" q="dev/questions" out rc f1 f2
  _seed_parent "$p"
  f1="$(_seed_subtask "$p" s1 dev_complete work "A slice with a ruling row")"
  f2="$(_seed_subtask "$p" s2 dev_complete work "A slice whose ruling row cites another card's question")"
  mkdir -p "$SB_WORK/$q"
  _qvr_project "$q/"
  _qvr_q "${p}-s1" text > "$SB_WORK/$q/s1-ask.md"
  _qvr_q "$SB_PREFIX-999" text > "$SB_WORK/$q/s2-ask.md"
  _qva_add_ac2 "$f1" ruling "$q/s1-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/s1-ask.md")"
  _qva_add_ac2 "$f2" ruling "$q/s2-ask.md $(git -C "$SB_WORK" hash-object "$SB_WORK/$q/s2-ask.md")"
  publish_sandbox
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/subtask.sh" move "${p}-s1" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a slice whose ruling row cites its own answered question — subtask.sh move exited $rc: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/subtasks/${p}/qa_complete/${p}-s1-work.md" || cf "(a) the slice did not reach qa_complete/"
  out="$( cd "$SB_WORK" && env KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/subtask.sh" move "${p}-s2" qa_complete 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a slice whose ruling row cites another card's answered question moved to qa_complete/ (exit 0)"
  grep -q 'refusal=qa-verdict-pointer-unresolved' "$SB_TMP/rec-b"/*.tsv 2>/dev/null || cf "(b) no progress record carries refusal=qa-verdict-pointer-unresolved: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)"
  case "$out" in *"parks $SB_PREFIX-999"*) : ;; *) cf "(b) the refusal does not name the card the question parks: $(printf '%s' "$out" | tail -n 8 | tr '\n' '|' | cut -c1-400)" ;; esac
  origin_has_path "progress/subtasks/${p}/dev_complete/${p}-s2-work.md" || cf "(b) the slice left dev_complete/ on a refused move"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE QA EVIDENCE-KIND SENTENCES CITE THE DECLARATION, AND THE DISPATCHED-LEG RULING IS
# STATED WHERE QA AND THE WORKERS READ IT. Expectations are written out, not derived: the README
# sentence cites kit_qa_evidence_kinds and the built-in declaration it reads lists `artifact` and `ruling`; qa.md no longer says 'one file
# per row' (a row lists every `<path> sha` pair) and says a dispatched leg never reads the image; the
# QA worker may cite an artifact row; dev.md no longer points at 'the evidence directory'.
# =============================================================================
case_qa_evidence_kind_sentences_cite_the_declaration() {
  cf_reset
  local r="$REAL_REPO_ROOT" f lived
  lived="$(_tree_has_lived)"
  if [ -n "$lived" ]; then
    skp_lived "QA evidence-kind sentences cite the declaration" "README.md and the role files are this project's own once $lived"; return
  fi
  for f in README.md scripts/lib/qa-gate.sh .claude/roles/qa.md .claude/roles/dev.md .claude/agents/qa-worker.md; do
    [ -f "$r/$f" ] || _fixture_die "case_qa_evidence_kind_sentences_cite_the_declaration: no $f in the published kit at $r"
  done
  grep -q 'kit_qa_evidence_kinds' "$r/README.md" \
    || cf "README.md's QA-verdict sentence does not cite kit_qa_evidence_kinds, the one reader of the evidence kinds"
  grep -q "^KIT_QAV_KINDS_BUILTIN='test file:line gate-diff fixture-diff artifact ruling'$" "$r/scripts/lib/qa-gate.sh" \
    || cf "scripts/lib/qa-gate.sh's KIT_QAV_KINDS_BUILTIN is not the declared built-in evidence-kind line the cites point to"
  ! grep -qE '^KIT_QAV_KINDS=' "$r/scripts/lib/qa-gate.sh" \
    || cf "scripts/lib/qa-gate.sh still declares KIT_QAV_KINDS, a second home beside kit_qa_evidence_kinds"
  for f in .claude/templates/ISSUE.template.md .claude/templates/BUG.template.md .claude/templates/REFACTOR.template.md .claude/templates/SUBTASK.template.md; do
    [ -f "$r/$f" ] || _fixture_die "case_qa_evidence_kind_sentences_cite_the_declaration: no $f in the published kit at $r"
    ! grep -q 'KIT_QAV_KINDS' "$r/$f" || cf "$f still cites the variable KIT_QAV_KINDS, which the evidence kinds no longer live in"
    grep -q 'kit_qa_evidence_kinds' "$r/$f" || cf "$f's QA-verdict note does not cite kit_qa_evidence_kinds"
  done
  ! grep -q 'KIT_QAV_KINDS' "$r/process/contracts/landing-gate.md" \
    || cf "process/contracts/landing-gate.md still cites the variable KIT_QAV_KINDS"
  ! grep -q 'one file per row' "$r/.claude/roles/qa.md" \
    || cf "qa.md still says 'one file per row', which reads as a limit the gate does not have"
  grep -q 'lists every `<path> sha` pair it cites' "$r/.claude/roles/qa.md" \
    || cf "qa.md does not say a row lists every <path> sha pair it cites"
  grep -q 'never reads the image' "$r/.claude/roles/qa.md" \
    || cf "qa.md does not state that a dispatched leg never reads the image"
  grep -q 'cite an `artifact` row by path plus full blob sha' "$r/.claude/agents/qa-worker.md" \
    || cf "qa-worker.md does not allow citing an artifact row"
  ! grep -q "evidence directory" "$r/.claude/roles/dev.md" \
    || cf "dev.md still says 'the evidence directory', whose referent is now dev/evidence/"
  [ -f "$r/dev/evidence/README.md" ] || _fixture_die "case_qa_evidence_kind_sentences_cite_the_declaration: no dev/evidence/README.md in the published kit at $r"
  grep -q 'from a checkout at the trunk tip, such as the primary checkout' "$r/.claude/roles/qa.md" \
    || cf "qa.md step 4 does not say the verdict table is committed from a checkout at the trunk tip"
  ! grep -q 'register-commit.sh --role QA --message "<message>" dev/evidence' "$r/.claude/roles/qa.md" \
    || cf "qa.md still has QA commit the image it cites; dev/evidence/README.md says who commits"
  grep -q 'QA cites an image by its blob sha and never takes one, and reads one only where the card or the brief opts in' "$r/dev/evidence/README.md" \
    || cf "dev/evidence/README.md does not state who commits and who compares an image"
  # a passing qa-cell check is judged, not the observed row: the rule lives in landing-gate.md § 3, and no other surface says the opposite
  grep -q 'does not stand in for one' "$r/process/contracts/landing-gate.md" \
    || cf "process/contracts/landing-gate.md does not say a passing cell check does not stand in for a test or file:line row"
  for f in .claude/roles/qa.md process/MANUAL.md process/MODULES.md dev/evidence/README.md; do
    [ -f "$r/$f" ] || _fixture_die "case_qa_evidence_kind_sentences_cite_the_declaration: no $f in the published kit at $r"
    ! grep -qE "ran and passed|whose .?qa-cell|check that passes makes|counts as the .test./.file:line. row" "$r/$f" \
      || cf "$f still says a row whose qa-cell check passed counts as the test or file:line row, which the landing no longer reads"
  done
  # the observed row is stated once, in landing-gate.md § 3, and the sentences that cite it do not say only a test or file:line row counts
  for f in process/contracts/landing-gate.md process/MODULES.md scripts/lib/qa-gate.sh; do
    ! grep -qE 'still needs (one|a) .test. or .file:line. row|must be a .test./.file:line. row' "$r/$f" \
      || cf "$f still says the landing needs a test or file:line row, where a row of another kind with a quoted resolving path:line is observed too"
  done
  finish "README and the four card templates cite kit_qa_evidence_kinds and its built-in declaration lists the artifact and ruling kinds, qa.md lets a row list every <path> sha pair and states the dispatched-leg ruling, qa-worker.md allows citing an artifact row, and dev.md no longer says 'the evidence directory'"
}

# =============================================================================
# CASE — AN `artifact` ROW THAT CANNOT BE PARSED NAMES THE ROW, THE CELL AND THE TOKEN.
#   (a) a note after a good pair                 -> refused naming AC2, its pointer cell and the token `error`;
#   (b) a path with no sha after it              -> refused naming AC2 and the path that has none;
#   (c) a note in double quotes after a good pair -> LANDS (the Next: says a note goes in quotes, so it must be true).
# =============================================================================
case_finish_pr_qa_verdict_artifact_cell_refusal_names_the_token() {
  cf_reset
  make_sandbox

  local ok="c13971e4a02e4dd28792b6a4756b144ebaf30bca" ev="dev/evidence" out rc
  local ida="$SB_PREFIX-960" idb="$SB_PREFIX-961" idc="$SB_PREFIX-962" id
  for id in "$ida" "$idb" "$idc"; do seed_issue dev_complete "$id" card chore "artifact cell $id" "feature/$id-work"; done
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ida-card.md" artifact "$ev/$ida/render.png $ok (the error state)"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idb-card.md" artifact "$ev/$idb/render.png"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idc-card.md" artifact "$ev/$idc/render.png $ok \"the error state\""
  publish_sandbox
  for id in "$ida" "$idb" "$idc"; do seed_branch "$id" work "CHANGE$id.txt"; done
  for id in "$ida" "$idb" "$idc"; do mkdir -p "$SB_WORK/$ev/$id"; printf 'render one\n' > "$SB_WORK/$ev/$id/render.png"; done
  git -C "$SB_WORK" add "$ev" >/dev/null 2>&1
  sbcommit -m "[QA] commit the evidence artefacts" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_finish_pr_qa_verdict_artifact_cell_refusal_names_the_token: the artefacts could not be published"

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-a" "$SB_WORK/scripts/finish-pr.sh" "$ida" 2>&1 )"; rc=$?
  _qva_refused a "$ida" qa-verdict-evidence-missing "$out" "$rc" "$SB_TMP/rec-a"
  case "$out" in *"AC2 ("*"'error'"*) : ;; *) cf "(a) the refusal does not name AC2 and the token 'error': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"$ev/$ida/render.png"*"(the error state)"*) : ;; *) cf "(a) the refusal does not show the pointer cell: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$out" in *"double quotes"*) : ;; *) cf "(a) the Next: does not say a note goes in double quotes: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-b" "$SB_WORK/scripts/finish-pr.sh" "$idb" 2>&1 )"; rc=$?
  _qva_refused b "$idb" qa-verdict-evidence-missing "$out" "$rc" "$SB_TMP/rec-b"
  case "$out" in *"AC2 ("*"'$ev/$idb/render.png'"*) : ;; *) cf "(b) the refusal does not name AC2 and the path that has no sha: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-c" "$SB_WORK/scripts/finish-pr.sh" "$idc" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a pair with its note in double quotes — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$idc-card.md" || cf "(c) the card did not advance to qa_complete/"

  finish "an artifact cell the gate cannot parse is refused naming the row, the pointer cell and the token it could not read, with a Next: that puts a note in double quotes (a, b); the same pair with its note quoted lands (c)"
  teardown
}

# =============================================================================
# CASE — A NOTE IN AN `artifact` OR `ruling` CELL MAY CARRY `\"`, AS A POINTER'S QUOTE MAY.
# The pair reader stripped notes with a pattern that knew no `\"`: the first one ended the note, its tail was read as a
# token, and the cell was refused as "not a hex blob sha", with a Next that says to put the note in double quotes, which
# it already was. Each cell below must land:
#   (a) an artifact pair whose quoted note holds `\"`;
#   (b) a ruling pair whose quoted note holds `\"`;
#   (c) an artifact cell with such a note, then a path:line pointer whose quote holds `\"` (the quotes after the first
#       note keep their pairing, so neither leaks a token).
# And one must not:
#   (d) a `\"` outside any note, in a path, `a\"b.png` where `ab.png` is the file: refused, never read as the path without it.
# =============================================================================
case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote() {
  cf_reset
  make_sandbox

  local ok="c13971e4a02e4dd28792b6a4756b144ebaf30bca" ev="dev/evidence" q="dev/questions" out rc sha_b label id
  local ida="$SB_PREFIX-963" idb="$SB_PREFIX-964" idc="$SB_PREFIX-965" idd="$SB_PREFIX-966"
  for id in "$ida" "$idb" "$idc" "$idd"; do seed_issue dev_complete "$id" card chore "escaped quote $id" "feature/$id-work"; done
  mkdir -p "$SB_WORK/$q"
  _qvr_project "$q/"
  _qvr_q "$idb" text > "$SB_WORK/$q/b-ask.md"
  sha_b="$(git -C "$SB_WORK" hash-object "$SB_WORK/$q/b-ask.md")"
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ida-card.md" artifact "$ev/$ida/render.png $ok \"the \\\"forward\\\" leg\""
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idb-card.md" ruling "$q/b-ask.md $sha_b \"the \\\"drop it\\\" answer\""
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idc-card.md" artifact "$ev/$idc/render.png $ok \"a \\\"b\\\" c\"; $ev/$idc/say.txt:1 \"say \\\"hi\\\" now\""
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idd-card.md" artifact "$ev/$idd/a\\\"b.png $ok"
  for id in "$ida" "$idc"; do mkdir -p "$SB_WORK/$ev/$id"; printf 'render one\n' > "$SB_WORK/$ev/$id/render.png"; done
  printf 'say "hi" now\n' > "$SB_WORK/$ev/$idc/say.txt"; mkdir -p "$SB_WORK/$ev/$idd"; printf 'render one\n' > "$SB_WORK/$ev/$idd/ab.png"
  publish_sandbox
  for id in "$ida" "$idb" "$idc" "$idd"; do seed_branch "$id" work "CHANGE$id.txt"; done
  origin_has_path "$ev/$idd/ab.png" || _fixture_die "case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote: (d)'s file is not on the trunk"
  grep -qF -- 'a\"b.png' "$SB_WORK/progress/dev_complete/$idd-card.md" \
    || _fixture_die "case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote: (d)'s cell does not carry the escaped quote in its path"
  origin_has_path "$ev/$idc/say.txt" || _fixture_die "case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote: the evidence is not on the trunk"
  origin_has_path "$q/b-ask.md" || _fixture_die "case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote: the question is not on the trunk"
  grep -qF -- '\"forward\"' "$SB_WORK/progress/dev_complete/$ida-card.md" \
    || _fixture_die "case_finish_pr_qa_verdict_artifact_and_ruling_notes_may_carry_an_escaped_quote: (a)'s cell does not carry the escaped quote"

  for label in a b c; do
    case "$label" in a) id="$ida" ;; b) id="$idb" ;; c) id="$idc" ;; esac
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "($label) a note holding an escaped quote — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -8 | tr '\n' '|' | cut -c1-500)"
    origin_has_path "progress/qa_complete/$id-card.md" || cf "($label) the card did not advance to qa_complete/"
  done
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-d" "$SB_WORK/scripts/finish-pr.sh" "$idd" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) a path spelled with an escaped quote outside any note landed, read as the path without it"
  origin_has_path "progress/qa_complete/$idd-card.md" && cf "(d) the card advanced to qa_complete/ on a pointer to a path it does not spell"
  case "$out" in *'a\"b.png'*) : ;; *) cf "(d) the refusal does not name the path as spelled: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac

  finish "a quoted note holding an escaped quote is set aside whole in an artifact cell (a) and a ruling cell (b), and the quotes after it keep their pairing, so a path:line quote holding one is read too (c): each lands; one outside a note is read as typed, so a path spelled with it is refused, not read as the path without it (d)"
  teardown
}

# =============================================================================
# CASE — A TEST CAN BE POINTED AT BY NAME: `path:"name"`, in place of `path:line`.
# The gate resolves the quoted name to exactly one line of the file at the revision being landed (the
# name, whitespace-normalised and backticks ignored, occurs once), and the row stands though lines
# above it move. A planted line holds the test's name.
#   (a) a name that occurs once                         -> LANDS;
#   (b) the same row beside a path:line pointer         -> LANDS;
#   (c) a name that is nowhere in the file              -> qa-verdict-pointer-unresolved, says so;
#   (d) a name that occurs twice                        -> qa-verdict-pointer-unresolved, says how many and how to fix;
#   (e) a file that does not exist                      -> qa-verdict-pointer-unresolved;
#   (f) a quote that moved to another line is found     -> qa-verdict-quote-not-found, naming the line it is at now;
#   (g) a quote that occurs twice and is on neither     -> qa-verdict-quote-not-found, naming no line.
# =============================================================================
case_finish_pr_qa_verdict_test_named_in_the_pointer() {
  cf_reset
  make_sandbox

  local name='AC3 (D-NN): shows the error state'
  local ida="$SB_PREFIX-950" idb="$SB_PREFIX-951" idc="$SB_PREFIX-952" idd="$SB_PREFIX-953" ide="$SB_PREFIX-954" idf="$SB_PREFIX-955" idg="$SB_PREFIX-956" x

  _qvp_land "$ida" named "| AC1 | PASS | test | @EV@:\"$name\" |" "it(\"$name\", () => {})"
  [ "$_QVP_RC" -eq 0 ] || cf "(a) a test named once — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -5 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$ida-named.md" || cf "(a) the card did not advance to qa_complete/"

  _qvp_land "$idb" beside "| AC1 | PASS | test | @CHG@:1 \"a real change\"; @EV@:\"$name\" |" "it(\"$name\", () => {})"
  [ "$_QVP_RC" -eq 0 ] || cf "(b) a named test beside a path:line pointer — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -5 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$idb-beside.md" || cf "(b) the card did not advance to qa_complete/"

  _qvp_land "$idc" absent "| AC1 | PASS | test | @EV@:\"$name\" |" "it(\"a different test name\", () => {})"
  _qvp_refused "(c) a name that is not in the file" "$idc" absent qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"not in"*) : ;; *) cf "(c) the refusal does not say the name is not in the file: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$idd" twice "| AC1 | PASS | test | @EV@:\"$name\" |" "it(\"$name\", () => {}); it(\"$name\", () => {})"
  _qvp_refused "(d) a name that occurs twice" "$idd" twice qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"2 times"*) : ;; *) cf "(d) the refusal does not say how many times the name occurs: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$_QVP_OUT" in *"once"*) : ;; *) cf "(d) the Next: does not say the name must occur once: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$ide" nofile "| AC1 | PASS | test | nosuch.test.js:\"$name\" |"
  _qvp_refused "(e) a file that is not there" "$ide" nofile qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"nosuch.test.js"*) : ;; *) cf "(e) the refusal does not name the file: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$idf" moved '| AC1 | PASS | file:line | @EV@:1 "the shifted assertion is here" |' 'the shifted assertion is here, and only here'
  _qvp_refused "(f) a quote that moved" "$idf" moved qa-verdict-quote-not-found
  x="$(wc -l < "$SB_WORK/EVIDENCE${idf##*-}.md" | tr -d ' ')"
  case "$_QVP_OUT" in *"it is at EVIDENCE${idf##*-}.md:$x now"*) : ;; *) cf "(f) the refusal does not name the line the quote is at now (EVIDENCE${idf##*-}.md:$x): $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$idg" twicemoved '| AC1 | PASS | file:line | @EV@:1 "the shifted assertion is here" |' 'the shifted assertion is here, and the shifted assertion is here'
  _qvp_refused "(g) a quote on two lines of the file" "$idg" twicemoved qa-verdict-quote-not-found
  case "$_QVP_OUT" in *"it is at"*) cf "(g) the refusal names a line for a quote that occurs twice: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  finish "a test named in the pointer, path:\"name\", resolves to the one line holding the name and lands (a), beside a path:line pointer too (b); a name not in the file (c), in it twice (d) or in a file that is not there (e) is refused saying which; a quote that moved is refused naming the line it is at now (f), and no line when it is in several (g)"
  teardown
}

# =============================================================================
# CASE — `word:"…"` IN PROSE READS AS IT ALWAYS DID; ONLY A TEST ROW'S POINTER CAN BE A NAME.
# A test name is `path:"name"` opening a `test` row's cell or following a `;`. Anywhere else it is the
# prose it was before the kind existed, so a row that landed before still lands:
#   (a) a gate-diff row with `note:"…"` in its text   -> LANDS;
#   (b) a gate-diff row with `host:"8080"`            -> LANDS;
#   (c) a fixture-diff row with `out.txt:"x"`         -> LANDS;
#   (d) a file:line row with `note:"x y z"` after its quote -> LANDS;
#   (e) a test row with `AC3:"…"` after its quoted line     -> LANDS.
# =============================================================================
case_finish_pr_qa_verdict_prose_colon_quote_is_not_a_test_name() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-940" idb="$SB_PREFIX-941" idc="$SB_PREFIX-942" idd="$SB_PREFIX-943" ide="$SB_PREFIX-944" id out rc
  for id in "$ida" "$idb" "$idc" "$idd"; do seed_issue dev_complete "$id" card chore "prose row $id" "feature/$id-work"; done
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$ida-card.md" gate-diff 'verify.sh green note:"the error state"'
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idb-card.md" gate-diff 'ran at host:"8080" fine'
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idc-card.md" fixture-diff 'out.txt:"x" matched'
  _qva_add_ac2 "$SB_WORK/progress/dev_complete/$idd-card.md" file:line 'ARCHIVE.md:1 "condensed index of completed issues" (also see note:"x y z")'
  publish_sandbox
  for id in "$ida" "$idb" "$idc" "$idd"; do seed_branch "$id" work "CHANGE$id.txt"; done
  local label
  for label in a b c d; do
    case "$label" in a) id="$ida" ;; b) id="$idb" ;; c) id="$idc" ;; d) id="$idd" ;; esac
    out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" KIT_PROGRESS_DIR="$SB_TMP/rec-$label" "$SB_WORK/scripts/finish-pr.sh" "$id" 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "($label) a row with word:\"...\" in its prose — finish-pr.sh exited $rc: $(printf '%s' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
    origin_has_path "progress/qa_complete/$id-card.md" || cf "($label) the card did not advance to qa_complete/"
  done

  _qvp_land "$ide" testprose '| AC1 | PASS | test | @EV@:@L@ "seeded behaviour holds" — see AC3:"shows the error" in the PRD |'
  [ "$_QVP_RC" -eq 0 ] || cf "(e) a test row with AC3:\"...\" after its quoted line — finish-pr.sh exited $_QVP_RC: $(printf '%s' "$_QVP_OUT" | tail -5 | tr '\n' '|' | cut -c1-400)"
  origin_has_path "progress/qa_complete/$ide-testprose.md" || cf "(e) the card did not advance to qa_complete/"

  finish "word:\"...\" in the prose of a gate-diff (a, b), fixture-diff (c) or file:line (d) row, or after a test row's quoted line (e), is not a test name: each row lands as it did before the name pointer existed"
  teardown
}

# =============================================================================
# CASE — A DIRECTORY IS NOT A POINTER. `git cat-file -e` and `git show` accept a tree, so a pointer to a
# directory with a quote from its listing once resolved. (a) `progress:1 "dev_complete"`, the quote a line
# of the directory's listing; (b) the name pointer `progress:"dev_complete"`. Both are refused, naming the
# directory, with a Next: that says to cite the file inside it.
# =============================================================================
case_finish_pr_qa_verdict_directory_is_not_a_pointer() {
  cf_reset
  make_sandbox

  local ida="$SB_PREFIX-930" idb="$SB_PREFIX-931"
  _qvp_land "$ida" dirline '| AC1 | PASS | test | progress:1 "dev_complete" |'
  _qvp_refused "(a) a directory cited by line" "$ida" dirline qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"progress is a directory"*) : ;; *) cf "(a) the refusal does not name the directory: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac
  case "$_QVP_OUT" in *"not a directory"*) : ;; *) cf "(a) the Next: does not say to cite a file: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  _qvp_land "$idb" dirname '| AC1 | PASS | test | progress:"dev_complete" |'
  _qvp_refused "(b) a directory cited by name" "$idb" dirname qa-verdict-pointer-unresolved
  case "$_QVP_OUT" in *"is a directory"*) : ;; *) cf "(b) the refusal does not say the path is a directory: $(printf '%s' "$_QVP_OUT" | tr '\n' '|' | cut -c1-500)" ;; esac

  finish "a directory cited by line (a) or by name (b) is refused as not a file, naming it, with a Next: that says to cite the file inside it"
  teardown
}

# =============================================================================
# CASE — ONE COMMENT RULE FOR THE POPULATION, THE FREEZE AND THE ACTIVITY READER. A checklist bullet inside an HTML
# comment is no AC, a fence opened inside a comment opens nothing, and a '<!--' that nothing closes, written
# after other text on its line, is literal text that hides no line below it. A '<!--' that opens its line and is
# never closed is an HTML block to the end of the card when no list item holds it, and to the end of its item when
# one does (in-item, nested-item, in-item-activity, and nested-item-hides, whose hidden id is the bound's measure); a
# '<!--' inside a fenced block is code and opens no comment. A line on which a comment closes ends any HTML block
# there, so a '<!--' after a '-->' on its line opens nothing, at its start or after other text
# (inline-closed-then-open, para-closed-then-open, line-closed-then-open, block-closes-then-open).
# Opening its line is at most three columns past the container's text: three spaces open a block (indent-3-opens),
# four spaces or a tab are indented code or a paragraph's continuation and hide nothing (indent-4-literal,
# tab-literal), as CommonMark reads them. '<!-->' and '<!--->' are whole, empty
# comments that open nothing, on a line of their own, in an item, before a '-->' or before an opener (empty-block,
# empty-dash-block, empty-in-item, empty-then-close, empty-then-open; empty-inline, four-dashes-block and spaced-block
# are controls). A comment closes at '--!>' as at '-->', as a browser reads raw HTML (bang-block, bang-closes-block,
# bang-then-close, bang-empty-block); '<!---!>' and '<!--!>' close one that is open and open nothing (bang-token-closes,
# and bang-token-block, where a browser hides AC2: the cut reads more, never less); a '--!>' after other text with no
# '-->' is literal (bang-inline) and '-!>' closes nothing (bang-short-no-close), both controls. A line four columns past
# its container where no paragraph is open and no HTML block runs is indented code, shown literally, comment and all:
# after a blank line, a heading, a comment, a '<!DOCTYPE>', an HTML block a '-->' line ends, a '<div>' a blank ends, a
# bare '-' (a setext underline, six columns in or four), in an item, a lazy line that a '<!--' makes end its item,
# after a lazy bare '*' that ends an item's or a quote's paragraph, on an item's own line past five spaces and below
# it, below an item whose own line holds a whole comment or '<pre></pre>' or a '<!--' a later line of the item closes
# (in a bullet, a numbered item and a quoted one: code-after-*-open-comment), below a '> <div>' the quote ends, and past
# an empty item a blank line ends (the code-* shapes that show AC2); a fence's lines no reader here reads, so the
# fence shapes are rows of the oracle's block case (comment-cut-oracle.sh). The fences every reader skips, and the one
# the unclosed-fence refusal names, are the cut's own: a '```' inside a '<div>' block that a comment below would
# otherwise close, and one a cut comment leaves at the head of its line, open none, and nothing is reported unclosed
# (fence-in-div-then-comment, comment-leaves-fence). A comment opened in a '<div>' runs on past the blank line that ends the
# '<div>', and a '```' below that blank opens a fence there: closed, it hides nothing below it and is not reported
# (div-comment-fence); inside a second '<div>' it opens none (div-comment-second-div); closed nowhere, it is reported
# and hides what follows, as a reader hides it (div-comment-open-fence). The lines past that blank are read as a reader reads
# them there: indented code is no paragraph, so a '<br>' below it opens an HTML block and a '```' in that is text
# (div-comment-code-tag); below a paragraph the '<br>' opens none, so the '```' is a fence (div-comment-para-tag); a '-->' on
# a line of a fence there closes the comment and leaves that line in the fence (div-comment-fence-holds-close); code there
# stays hidden (div-comment-code-hidden); and a paragraph there is still open below the item that ends the comment, so a
# '</pre>' continues it and opens no block (item-comment-lazy-para). A '>' line inside an HTML block no quote holds is text of the block, not a blank
# line (div-comment-quote-line, table-quote-line), unless it is indented less than the item that holds the block, which it
# ends (item-table-quote). A lazy '===' or '--' is text of the item's paragraph, not its underline, so the item goes on and a tab
# line below it opens a fence there (item-lazy-setext, item-lazy-dashes; left open, item-lazy-setext-open; in a quote,
# quote-item-lazy-setext); one in the item is an underline (code-under-item-setext, a control), and one outside the paragraph's quote is text of it
# (code-quote-lazy-setext). A '>' line that ends an item, and
# with it the item's fence or HTML block, is read again as the quote it is, so a fence it holds opens there
# (item-fence-quote-fence, item-div-quote-fence, item-pre-quote-fence). The controls hide AC9: a paragraph's
# continuation, one past a bare '*' (an empty item cannot interrupt a paragraph), a lazy quote line, a line in a
# '<div>' block, a paragraph in an item, a '<!DOCTYPE>' inside a '<div>', which ends nothing, a '<div>' in a quote and
# one in an item, and an item a lazy line keeps (its comment is an HTML block). Each fixture is read three ways, the id
# population (_qav_ac_ids), the freeze's ids (_qav_ac_ids_then) and the '## Activity' lines (_qav_section_lines), and
# the three must give one answer.
# RED FIRST: the population reads an id out of a comment and a fence out of one, and the cut reads a mid-line
# '<!--' with no '-->' as a comment to the end of the card; a '<!--' in a fence hides every row below it; a '<!--'
# after a '-->' on its line hid every line below it; '<!-->' and '<!--->' opened a comment, hiding what follows them;
# a comment ran past a '--!>' to the next '-->'; a comment in indented code was cut (every code-* shape that shows AC2);
# a bare '*' ended a paragraph, so the line it continues was read as code (code-star-continues); a setext '-', an
# empty item and a lazy line moved the container column, an item's own line was read with its marker, and a block
# outlived its quote (code-under-setext-dash through code-lazy-keeps-item); a '<!--' on an item's own line that the
# item's next line closes opened no block, so the code below it was cut as the item's paragraph (the three
# code-after-*-open-comment shapes); the readers after the cut read their fences again from its output, so a '```' in
# a '<div>' that a comment below swallowed the closer of, and one a cut comment left at a line's head, opened a fence
# that hid every bullet below it and was reported unclosed (fence-in-div-then-comment; comment-leaves-fence, red before
# the HTML-block rules were written too); a comment's lines past its '<div>' were read for its close alone, so the closer
# of a fence there opened one (div-comment-fence) and a fence nothing closes was missed (div-comment-open-fence);
# a '>' line ended an HTML block no quote holds, so a '```' below it opened a fence (table-quote-line); a lazy '===' ended its
# item (the item-lazy-* and quote-item-lazy-setext shapes) or its quote's paragraph (code-quote-lazy-setext); a '>' line that ends an item's fence was not read as a quote
# (item-fence-quote-fence), nor one that ends an item's HTML block (the two item-*-quote-fence shapes).
# =============================================================================
_comment_shape() {
  case "$1" in
    commented-ac) printf '%s\n' '## Acceptance Criteria' '<!--' '- [ ] AC9 — commented out' '-->' '- [ ] AC1 — x' '## Activity' '- AC1 noted' ;;
    fence-in-comment) printf '%s\n' '## Acceptance Criteria' '<!--' '```' '-->' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    midline-unclosed) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x <!-- ```' '- [ ] AC2 — y' '## Activity' '- AC1 noted <!-- open' '- AC2 noted' ;;
    block-unclosed) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- never closed' '- [ ] AC2 — y' '## Activity' '- AC1 noted' ;;
    inline-closed) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x <!-- note --> more' '- [ ] AC2 — y' '## Activity' '- AC1 noted <!-- n -->' '- AC2 noted' ;;
    fence-holds-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '```html' '<!-- TODO' '```' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    fence-holds-open-close-after) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '```html' '<!-- TODO' '```' '-->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    two-opens) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x <!-- a' '- [ ] AC2 — y <!-- b -->' '- [ ] AC3 — z' ;;
    indent-3-opens) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '' 'Notes.' '' '   <!-- never closed' '- [ ] AC2 — y' '## Activity' '- AC1 noted' ;;
    indent-4-literal) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '' 'Notes.' '' '    <!-- never closed' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    tab-literal) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '' 'Notes.' '' $'\t<!-- never closed' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    in-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '  <!-- never closed' '  hidden' '' '  still hidden' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    nested-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '  - step' '    <!-- never closed' '  - another step' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    in-item-activity) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '  <!-- never closed' '' '  - AC9 hidden in the item' '- AC2 noted' ;;
    nested-item-hides) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '  - step' '    <!-- never closed' '    - AC9 hidden in the nested item' '  - another step' '- AC2 noted' ;;
    inline-closed-then-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x <!-- a --> <!-- b' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    para-closed-then-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '' 'Notes <!-- a --> <!-- b' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    line-closed-then-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- a --> <!-- b' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    block-closes-then-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--' '- [ ] AC9 — commented out' '--> <!-- b' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    empty-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    empty-dash-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    empty-in-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '  <!-->' '  - AC2 noted in the item' ;;
    empty-then-close) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted <!--> AC2 shown -->' ;;
    empty-inline) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' 'text <!--> AC2 — shown' ;;
    empty-then-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--> <!-- b' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    four-dashes-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!---->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    spaced-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- -->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- a --!>' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-closes-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--' '- [ ] AC9 — commented out' '--!>' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-then-close) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted <!-- x --!> AC2 shown -->' ;;
    bang-empty-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!----!>' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-token-closes) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--' '- [ ] AC9 — commented out' '<!---!>' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-token-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!--!>' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    bang-inline) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' 'text <!-- a --!> AC2 — shown' ;;
    bang-short-no-close) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- a -!>' '- [ ] AC9 — still in the comment' '-->' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    code-after-blank) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '' '    <!-- AC2 noted -->' ;;
    code-tab) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '' $'\t<!-- AC2 noted -->' ;;
    code-after-heading) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '    <!-- AC2 noted -->' '- AC1 noted' ;;
    code-in-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '      <!-- AC2 noted -->' ;;
    code-after-comment) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<!-- a -->' '    <!-- AC2 noted -->' ;;
    code-after-doctype) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<!DOCTYPE html>' '    <!-- AC2 noted -->' ;;
    code-after-html-block) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<!----!> a' 'b -->' '    <!-- AC2 noted -->' ;;
    code-lazy-ends-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '   - AC1 noted' $'\t<!-- AC2 noted -->' ;;
    code-after-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<div>' '<!-- a --!>' '' '    <!-- AC2 noted -->' ;;
    code-para-continuation) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '    <!-- AC9 hidden -->' '- AC2 noted' ;;
    code-lazy-quote) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> Notes.' '    <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-in-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<div>' '    <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-item-paragraph) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '    <!-- AC9 hidden -->' '- AC2 noted' ;;
    code-doctype-in-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '<div>' '<!DOCTYPE html>' '    <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-after-setext-dash) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '-' '      <!-- AC2 noted -->' ;;
    code-star-continues) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '*' '      <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-lazy-star-ends-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '*' '      <!-- AC2 noted -->' ;;
    code-lazy-star-ends-quote) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> Notes.' '*' '      <!-- AC2 noted -->' ;;
    code-under-setext-dash) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' 'Notes.' '-' '    <!-- AC2 noted -->' ;;
    code-opens-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '-     <!-- AC2 noted -->' ;;
    code-opens-item-cont) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '-     x' '      <!-- AC2 noted -->' ;;
    code-after-item-comment) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- <!-- a -->' '      <!-- AC2 noted -->' ;;
    code-after-item-pre) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- <pre></pre>' '      <!-- AC2 noted -->' ;;
    code-after-quote-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> <div>' '    <!-- AC2 noted -->' ;;
    code-after-empty-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '*' '' '    <!-- AC2 noted -->' ;;
    code-in-quote-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> <div>' '>     <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-in-item-div) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- <div>' '      <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    code-lazy-keeps-item) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' 'more' '' '    <!-- AC9 hidden -->' '- AC2 noted' ;;
    code-after-item-open-comment) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- <!-- open' '  -->' '      <!-- AC2 noted -->' ;;
    code-after-ordered-open-comment) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '1. <!-- open' '   still -->' '       <!-- AC2 noted -->' ;;
    code-after-quoted-open-comment) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> - <!-- open' '>   -->' '>       <!-- AC2 noted -->' ;;
    fence-in-div-then-comment) printf '%s\n' '## Acceptance Criteria' '<div>' '```' '</div>' '' '<!-- note' '```' '-->' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-fence) printf '%s\n' '## Acceptance Criteria' '<div>' '<!-- note' '' '```' 'b -->' '```' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-second-div) printf '%s\n' '## Acceptance Criteria' '<div>' '<!-- note' '' '<div>' '```' '-->' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-open-fence) printf '%s\n' '## Acceptance Criteria' '<div>' '<!-- note' '' '```' '-->' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-code-tag) printf '%s\n' '## Acceptance Criteria' '<details>' '<!-- old steps' '' '    npm test' '<br>' '```' '-->' '</details>' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-quote-line) printf '%s\n' '## Acceptance Criteria' '<details>' '<!-- old' '' '<table>' '> x' '>' '```' '-->' '</details>' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    table-quote-line) printf '%s\n' '## Acceptance Criteria' '<table>' '> x' '>' '```' '</table>' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    item-table-quote) printf '%s\n' '## Acceptance Criteria' '- x' '' '  <table>' '> y' '  ```' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-fence-holds-close) printf '%s\n' '## Acceptance Criteria' '<div>' '<!-- note' '' '```' '-->- [ ] AC9 — in the fence' '```' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-para-tag) printf '%s\n' '## Acceptance Criteria' '<div>' '<!-- note' '' 'text' '<br>' '```' '-->' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    div-comment-code-hidden) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' '' '<div>' '<!-- note' '' '    AC9 hidden' '-->' ;;
    item-comment-lazy-para) printf '%s\n' '## Acceptance Criteria' '- x' '' '  <table>' '  <!-- open' '' '  - nested' '</pre>' '<!-- b' '' '  ```' '-->' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    item-lazy-setext) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '===' $'\t```' $'\tAC9 in the fence' $'\t```' '- AC2 noted' ;;
    item-lazy-dashes) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '--' $'\t```' $'\tAC9 in the fence' $'\t```' '- AC2 noted' ;;
    item-lazy-setext-open) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '===' $'\t```' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    quote-item-lazy-setext) printf '%s\n' '## Acceptance Criteria' '> - [ ] AC1 — x' '> ===' $'>\t```' '> - [ ] AC2 — y' '' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    code-under-item-setext) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '  ===' '      <!-- AC2 noted -->' ;;
    code-quote-lazy-setext) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '' '> x' '===' '>     <!-- AC9 hidden -->' '' '- AC2 noted' ;;
    item-fence-quote-fence) printf '%s\n' '## Acceptance Criteria' '- ```' '> ```' '> - [ ] AC9 — in the fence' '> ```' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    item-div-quote-fence) printf '%s\n' '## Acceptance Criteria' '- <div>' '> ```' '> - [ ] AC9 — in the fence' '> ```' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    item-pre-quote-fence) printf '%s\n' '## Acceptance Criteria' '- <pre>' '> ```' '> - [ ] AC9 — in the fence' '> ```' '' '- [ ] AC1 — x' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
    comment-leaves-fence) printf '%s\n' '## Acceptance Criteria' '- [ ] AC1 — x' '<!-- c --> ```' '- [ ] AC2 — y' '## Activity' '- AC1 noted' '- AC2 noted' ;;
  esac
}
_comment_shape_ids() {
  case "$1" in
    commented-ac|block-unclosed|indent-3-opens) echo "AC1" ;;
    fence-in-comment|midline-unclosed|inline-closed|fence-holds-open|fence-holds-open-close-after) echo "AC1 AC2" ;;
    indent-4-literal|tab-literal|in-item|nested-item|in-item-activity) echo "AC1 AC2" ;;
    nested-item-hides|inline-closed-then-open|para-closed-then-open|line-closed-then-open|block-closes-then-open) echo "AC1 AC2" ;;
    empty-block|empty-dash-block|empty-in-item|empty-then-close|empty-then-open|empty-inline|four-dashes-block|spaced-block) echo "AC1 AC2" ;;
    bang-block|bang-closes-block|bang-then-close|bang-empty-block|bang-token-closes|bang-token-block|bang-inline|bang-short-no-close) echo "AC1 AC2" ;;
    code-after-blank|code-tab|code-after-heading|code-in-item|code-after-comment|code-after-doctype|code-after-html-block) echo "AC1 AC2" ;;
    code-lazy-ends-item|code-after-div|code-para-continuation|code-lazy-quote|code-in-div|code-item-paragraph|code-doctype-in-div) echo "AC1 AC2" ;;
    code-after-setext-dash|code-star-continues|code-lazy-star-ends-item|code-lazy-star-ends-quote) echo "AC1 AC2" ;;
    code-under-setext-dash|code-opens-item|code-opens-item-cont|code-after-item-comment|code-after-item-pre|code-after-quote-div|code-after-empty-item) echo "AC1 AC2" ;;
    code-in-quote-div|code-in-item-div|code-lazy-keeps-item) echo "AC1 AC2" ;;
    code-after-item-open-comment|code-after-ordered-open-comment|code-after-quoted-open-comment) echo "AC1 AC2" ;;
    fence-in-div-then-comment|comment-leaves-fence|div-comment-fence|div-comment-second-div) echo "AC1 AC2" ;;
    div-comment-code-tag|div-comment-quote-line|table-quote-line|div-comment-fence-holds-close|div-comment-code-hidden|item-comment-lazy-para) echo "AC1 AC2" ;;
    div-comment-open-fence|div-comment-para-tag|item-table-quote) echo "" ;;
    item-lazy-setext|item-lazy-dashes|item-lazy-setext-open|quote-item-lazy-setext|code-under-item-setext|code-quote-lazy-setext|item-fence-quote-fence|item-div-quote-fence|item-pre-quote-fence) echo "AC1 AC2" ;;
    two-opens) echo "AC1 AC2 AC3" ;;
  esac
}
case_qa_gate_one_comment_rule_for_population_freeze_and_activity() {
  cf_reset
  local shape want got then act want_act body ul ul_want
  for shape in commented-ac fence-in-comment fence-holds-open fence-holds-open-close-after midline-unclosed block-unclosed inline-closed two-opens \
               indent-3-opens indent-4-literal tab-literal in-item nested-item in-item-activity nested-item-hides \
               inline-closed-then-open para-closed-then-open line-closed-then-open block-closes-then-open \
               empty-block empty-dash-block empty-in-item empty-then-close empty-then-open empty-inline four-dashes-block spaced-block \
               bang-block bang-closes-block bang-then-close bang-empty-block bang-token-closes bang-token-block bang-inline bang-short-no-close \
               code-after-blank code-tab code-after-heading code-in-item code-after-comment code-after-doctype code-after-html-block \
               code-lazy-ends-item code-after-div code-para-continuation code-lazy-quote code-in-div code-item-paragraph code-doctype-in-div \
               code-after-setext-dash code-star-continues code-lazy-star-ends-item code-lazy-star-ends-quote \
               code-under-setext-dash code-opens-item code-opens-item-cont code-after-item-comment code-after-item-pre code-after-quote-div code-after-empty-item \
               code-in-quote-div code-in-item-div code-lazy-keeps-item \
               code-after-item-open-comment code-after-ordered-open-comment code-after-quoted-open-comment \
               fence-in-div-then-comment comment-leaves-fence div-comment-fence div-comment-second-div div-comment-open-fence \
               div-comment-code-tag div-comment-quote-line table-quote-line item-table-quote \
               div-comment-fence-holds-close div-comment-para-tag div-comment-code-hidden item-comment-lazy-para \
               item-lazy-setext item-lazy-dashes item-lazy-setext-open quote-item-lazy-setext code-under-item-setext code-quote-lazy-setext \
               item-fence-quote-fence item-div-quote-fence item-pre-quote-fence; do
    want="$(_comment_shape_ids "$shape")"
    body="$(_comment_shape "$shape")"
    got="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_ids "$2"' _ "$REAL_SCRIPTS" "$body" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
    [ "$got" = "$want" ] || cf "($shape) the population reads '$got': want '$want'"
    then="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ac_ids_then "$2"' _ "$REAL_SCRIPTS" "$body" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
    [ "$then" = "$got" ] || cf "($shape) the freeze reads '$then' and the population '$got': they must agree"
    ul=""; case "$shape" in div-comment-open-fence) ul_want=5 ;; div-comment-para-tag) ul_want=7 ;; item-table-quote) ul_want=6 ;;
      item-lazy-setext-open|quote-item-lazy-setext) ul_want="4 5" ;; item-fence-quote-fence) ul_want="2 3" ;; *) ul_want="" ;; esac
    case "$ul_want" in ?*)
      ul="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_unclosed_fence "$2"' _ "$REAL_SCRIPTS" "$body" 2>&1)"
      [ "$ul" = "$ul_want" ] || cf "($shape) the fence nothing closes is reported at '$ul': want '$ul_want'" ;;
    esac
    case "$shape" in fence-in-comment|fence-in-div-then-comment|comment-leaves-fence|div-comment-fence|div-comment-second-div|div-comment-code-tag|div-comment-quote-line|table-quote-line|div-comment-fence-holds-close|div-comment-code-hidden|item-comment-lazy-para|item-lazy-setext|item-lazy-dashes|item-div-quote-fence|item-pre-quote-fence)
      ul="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_unclosed_fence "$2"' _ "$REAL_SCRIPTS" "$body" 2>&1)"
      [ -z "$ul" ] || cf "($shape) a fence-shaped line no reader opens a fence at is reported unclosed at '$ul'" ;;
    esac
    case "$shape" in two-opens) continue ;; esac
    act="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; printf "%s\n" "$2" | _qav_section_lines activity' _ "$REAL_SCRIPTS" "$body" 2>&1 | grep -o 'AC[0-9]' | sort -u | tr '\n' ' ' | sed 's/ $//')"
    want_act="$want"; case "$shape" in block-unclosed|indent-3-opens) want_act="" ;; esac   # the block comment above '## Activity' hides it whole
    [ "$act" = "$want_act" ] || cf "($shape) the Activity reader sees '$act': the population has '$want_act'"
  done
  finish "a bullet or a fence inside an HTML comment is read by none of the three readers, a mid-line '<!--' nothing closes hides nothing below it, one indented four columns past its container hides nothing, one a list item holds ends with the item, one after a '-->' on its line hides nothing below it, an empty comment ('<!-->', '<!--->') opens nothing, a comment closes at '--!>' too, a comment in indented code is kept as code while one a paragraph or an HTML block holds is still cut, an item's own line, an empty item, a setext '-', a lazy line, a '<!--' on an item's own line and an HTML block's quote and item are read as CommonMark reads them, a lazy '===' ends no item and a '>' line that ends an item's fence or HTML block opens its own, the fences skipped and reported unclosed are the cut's own, and the population, the freeze and the Activity reader give one answer"
}

# =============================================================================
# CASE — THE QUESTION-FILE READER AND THE RETIRED-ID READER READ AN EMPTY COMMENT AS CLOSED. Each strips HTML comment
# spans before it reads: _qav_ruling_events (a `ruling` row's question file, split at its `# Question from` heading)
# and kit_decision_register_retired (the register's `## Retired ids`). '<!-->' and '<!--->' are whole, empty comments:
#   (q1) a question whose text holds '<!-->': its Answer below is read, so the row raises nothing;
#   (q2) a '<!--->' line above the heading: the heading is read, so the row raises nothing;
#   (q3) CONTROL: a closed '<!-- a note -->' in the text raises nothing;
#   (q4) CONTROL: a '<!--' never closed above the heading is still read as a comment, not as text: the file is refused by name as an
#        unclosed comment, before any line of it is read (it would hide the heading and the Answer below it);
#   (q5) a comment closed by '--!>', as a browser closes one: the file is not refused as unclosed, and its Answer is read;
#   (q6) a comment above the heading that a '--!>' closes on its second line: the file is read, not refused as unclosed;
#   (r)  `D-07` below a '<!-->' line, `D-08` after a '<!--->' on its line and `D-09` before a closed comment are all retired,
#        and so are `D-10` after a comment closed by '--!>' and `D-11` below it;
#   (r2) CONTROL: a '--!' with no '>' closes nothing, so `D-12` below it stays in the comment and `D-13` after its '-->' is retired.
#   (r2) a '<!--' with no close opens a comment only at its line start; (r3) or inline, closed later in its paragraph;
#   (r4) the shared inline test read from stdin makes no re-read and reads every line, the opener as text.
# RED FIRST: the question file lost everything after '<!-->' (q1: its Answer) or '<!--->' (q2: its heading), and the
# retired list lost `D-07`; a comment ran past a '--!>' (q5: its Answer; q6: refused as unclosed; `D-10`, `D-11`).
# =============================================================================
case_the_question_and_retired_id_readers_read_an_empty_comment_as_closed() {
  cf_reset
  local r out sha f want got
  r="$(_tmp_make d kit-empty-comment-readers)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$r"
  git init -q -b main "$r/repo" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: git init failed"
  mkdir -p "$r/repo/dev/questions"
  printf '# PROJECT.md\n\n## Who answers when nobody is watching\n\n- **`principal:`** `owner`\n- **Their channel:** `dev/questions/`\n' > "$r/repo/PROJECT.md"
  _ecr_q() {  # <line above the heading, or -> <question text>
    [ "$1" = - ] || printf '%s\n' "$1"
    printf '# Question from QA, 2026-12-14T09:00:00Z\n\n**Asker:** QA\n**Time:** 2026-12-14T09:00:00Z\n**Parks card:** XYZ-1\n'
    printf '**Question:** %s\n\n**Working default (provisional):** keep it.\n\n' "$2"
    printf '**To answer:** add one block at the very end of this file, `**Answer (<YYYY-MM-DD>, <who>):** <the answer>`.\n'
    printf '\n**Answer (2026-12-14, owner):** Yes, drop it.\n'
  }
  _ecr_q - 'may the export drop the legacy column? <!--> is a whole comment' > "$r/repo/dev/questions/q1-ask.md"
  _ecr_q '<!--->' 'may the export drop the legacy column?' > "$r/repo/dev/questions/q2-ask.md"
  _ecr_q - 'may the export drop the legacy column? <!-- a note -->' > "$r/repo/dev/questions/q3-ask.md"
  _ecr_q '<!-- never closed' 'may the export drop the legacy column?' > "$r/repo/dev/questions/q4-ask.md"
  _ecr_q - 'may the export drop the legacy column? <!-- a note --!>' > "$r/repo/dev/questions/q5-ask.md"
  _ecr_q $'<!-- a note\nstill the note --!>' 'may the export drop the legacy column?' > "$r/repo/dev/questions/q6-ask.md"
  { git -C "$r/repo" add -A && git -C "$r/repo" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null commit -q --no-verify -m init; } >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: the question files were not committed"
  for f in q1 q2 q3 q4 q5 q6; do
    sha="$(git -C "$r/repo" hash-object "$r/repo/dev/questions/$f-ask.md")" || _fixture_die "${FUNCNAME[0]}: no blob for $f"
    out="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/qa-gate.sh"; _qav_ruling_events "$2" main XYZ-1 "$3"' _ "$REAL_SCRIPTS" "$r/repo" "dev/questions/$f-ask.md $sha" 2>&1)"
    case "$f" in
      q4) case "$out" in *"has a \`<!--\` with no \`-->\` or \`--!>\` after it"*) : ;; *) cf "($f) a '<!--' never closed above the heading was not refused as an unclosed comment: [$out]" ;; esac ;;
      *) [ -z "$out" ] || cf "($f) the ruling reader raised [$(printf '%s' "$out" | cut -c1-200)] over an answered question for this card" ;;
    esac
  done
  printf '# DECISIONS\n\n## Retired ids\n\n<!-->\n`D-07`\n<!--->`D-08`\n`D-09` <!-- a note -->\n<!-- a note --!>`D-10`\n`D-11`\n<!-- a note --!\n`D-12`\n-->\n`D-13`\n' > "$r/reg.md"
  want="D-07 D-08 D-09 D-10 D-11 D-13"
  got="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/decision-register.sh"; kit_decision_register_retired "$2" "D-[0-9]+"' _ "$REAL_SCRIPTS" "$r/reg.md" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
  [ "$got" = "$want" ] || cf "(r) the retired ids read '$got': want '$want'"
  # (r2) a '<!--' with no close opens a comment only at its line's start (CommonMark's HTML block); mid-line it is text
  printf '# DECISIONS\n\n## Retired ids\n\n`D-14` <!-- never closed\n`D-15`\n<!-- a --> <!-- never closed\n`D-16`\n   <!-- opens its line\n`D-17`\n' > "$r/reg.md"
  want="D-14 D-15 D-16"
  got="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/decision-register.sh"; kit_decision_register_retired "$2" "D-[0-9]+"' _ "$REAL_SCRIPTS" "$r/reg.md" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
  [ "$got" = "$want" ] || cf "(r2) the retired ids read '$got': want '$want'"
  # (r3) a mid-line '<!--' closed on a later line of its paragraph is an inline comment, so the live D-07 inside it is no
  # retired row; a '<!--' with no close on the line that ends an HTML-block comment is text, so D-09 below it is read
  printf '# DECISIONS\n\n## Retired ids\n\n`D-05` retired; moved into D-07 <!-- note that\n`D-07` stays live -->\n`D-08` gone\n\n<!-- a\nb --> <!-- c\n`D-09` gone\n' > "$r/reg.md"
  want="D-05 D-08 D-09"
  got="$(bash -c '. "$1/lib/refuse.sh"; . "$1/lib/decision-register.sh"; kit_decision_register_retired "$2" "D-[0-9]+"' _ "$REAL_SCRIPTS" "$r/reg.md" 2>&1 | tr '\n' ' ' | sed 's/ $//')"
  [ "$got" = "$want" ] || cf "(r3) the retired ids read '$got': want '$want'"
  # (r4) the shared inline test fed on stdin, with no file argument or with '-', makes no re-read: each line is read and
  # an opener is text (a getline from "" is fatal in BSD awk, and one from "-" eats the lines still to come)
  local a prog='{ printf "%s:%s ", FNR, kit_md_inline_closes($0) }'
  for a in '' -; do
    got="$(printf 'a <!-- b\nc --> d\n' | bash -c '. "$1/lib/decision-register.sh"; awk "$KIT_MD_INLINE_COMMENT_AWK$2" ${3:+"$3"}' _ "$REAL_SCRIPTS" "$prog" "$a" 2>&1 | sed 's/ $//')"
    [ "$got" = "1:0 2:0" ] || cf "(r4${a:+ $a}) the inline test read from stdin gave '$got': want '1:0 2:0'"
  done
  rm -rf "${r:?}"
  finish "a question file and the register's retired ids are read past an empty comment ('<!-->', '<!--->') and past a comment closed by '--!>' (one '--!' with no '>' closes nothing), and a comment never closed is still a comment: the file is refused by name; the register reads a '<!--' with no close on its line as opening a comment at its line's start, or inline when a close follows within its paragraph, and read from stdin it reads every line"
}
