# KIT-CLASS: MIXED — self-test harness, the read-only verdict reader. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/read-verdict.sh — sourced by scripts/test/run.sh, never run on its own.
# read-verdict.sh prints a card's column on the trunk and each QA Verdict row's verdict, read
# through lib/qa-gate.sh, and says whether the landing gate would accept the table.
# =============================================================================

# =============================================================================
# CASE — read-verdict.sh READS THE TRUNK'S COPY, AND WRITES NOTHING.
# A landed card with PASS rows, a direct-to-trunk card in qa_complete/ with a FAIL row, and a card
# only in a local commit. Cards are on the trunk before they are read, the third one after.
# RED FIRST: fails on a tree with no scripts/read-verdict.sh.
# =============================================================================
case_read_verdict_reads_the_trunk_and_writes_nothing() {
  cf_reset
  make_sandbox

  local ok="$SB_PREFIX-661" bad="$SB_PREFIX-662" off="$SB_PREFIX-663"
  seed_issue qa_complete "$ok" landed chore "Landed, PASS rows" "feature/$ok-work"
  seed_issue qa_complete "$bad" direct chore "Direct to the trunk, FAIL row" "n/a"
  perl -i -pe 's/^(\| AC1 \| )PASS( \| test \|.*\|)$/${1}FAIL_AC${2}/' "$SB_WORK/progress/qa_complete/$bad-direct.md"
  grep -qF '| AC1 | FAIL_AC |' "$SB_WORK/progress/qa_complete/$bad-direct.md" \
    || _fixture_die "case_read_verdict_reads_the_trunk_and_writes_nothing: the FAIL_AC row was not planted"
  seed_issue qa_complete "$SB_PREFIX-709" "é-slug" chore "A slug git quotes in a listing" "n/a"
  publish_sandbox
  seed_issue dev_complete "$off" local chore "In a local commit only" "n/a"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] local-only card" --quiet >/dev/null 2>&1

  [ -x "$SB_WORK/scripts/read-verdict.sh" ] \
    || { cf "scripts/read-verdict.sh does not exist or is not executable"; finish "read-verdict.sh reads the trunk's copy of a card and writes nothing"; teardown; return; }

  local before after out rc
  before="$(git -C "$SB_WORK" status --porcelain 2>&1)|$(find "$SB_WORK/progress" "$SB_WORK/.progress-records" -type f 2>/dev/null | sort | tr '\n' ' ')|$(git -C "$SB_WORK" rev-parse HEAD)"

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$ok" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the landed card: exit $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"column: qa_complete"*) : ;; *) cf "(a) no 'column: qa_complete': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  printf '%s\n' "$out" | grep -E '^ +AC1 +PASS$' >/dev/null || cf "(a) no AC1 PASS row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"would ACCEPT"*) : ;; *) cf "(a) the gate's verdict is not ACCEPT: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$SB_PREFIX-709" 2>&1 )"; rc=$?
  case "$rc:$out" in 0:*"column: qa_complete"*) : ;; *) cf "(a) a card whose slug is not ASCII is not found (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$bad" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the FAIL card: exit $rc, want 0 — a FAIL row is printed, not refused"
  case "$out" in *"column: qa_complete"*) : ;; *) cf "(b) no 'column: qa_complete': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  printf '%s\n' "$out" | grep -E '^ +AC1 +FAIL_AC$' >/dev/null || cf "(b) no AC1 FAIL_AC row: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"would REFUSE"*"qa-verdict-fail"*) : ;; *) cf "(b) no would-REFUSE line naming qa-verdict-fail: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac

  after="$(git -C "$SB_WORK" status --porcelain 2>&1)|$(find "$SB_WORK/progress" "$SB_WORK/.progress-records" -type f 2>/dev/null | sort | tr '\n' ' ')|$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$before" = "$after" ] || cf "reading changed the tree, the board, .progress-records/ or HEAD: before [$before] after [$after]"

  out="$( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR ./scripts/read-verdict.sh "$off" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a card only in a local commit: exit 0, want non-zero — it has no verdict on the trunk"
  case "$out" in *"Next:"*) : ;; *) cf "(c) the refusal names no next step: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  grep -q 'refusal=card-not-on-trunk' "$SB_WORK/.progress-records"/*.tsv 2>/dev/null \
    || cf "(c) no refusal=card-not-on-trunk record for the unreadable card"

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --help 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) --help exited $rc, want 0"
  case "$out" in *"READ-ONLY"*) : ;; *) cf "(d) --help does not say it is read-only" ;; esac

  # --check: the same output, a distinct status for a would-REFUSE; without it every status above stands. (e) an ACCEPT table exits 0 under --check;
  # (f) a would-REFUSE table exits 3 and prints, on stdout, exactly what the plain run prints (and the plain run still exits 0); (g) the flag
  # stands in either position; (h) a card the script cannot read still exits 1 and a missing id still exits 2, with the flag.
  local plain chk
  rc=0; chk="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --check "$ok" 2>/dev/null )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(e) --check on a table the gate would ACCEPT: exit $rc, want 0"
  plain="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$ok" 2>/dev/null )"
  [ "$chk" = "$plain" ] || cf "(e) --check printed something other than the plain run on an ACCEPT table: [$(printf '%s' "$chk" | tr '\n' '|' | cut -c1-200)] vs [$(printf '%s' "$plain" | tr '\n' '|' | cut -c1-200)]"
  local nrec0 nrec1
  nrec0="$(cat "$SB_WORK/.progress-records"/*.tsv 2>/dev/null | grep -c 'refusal=' || true)"
  rc=0; chk="$( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR ./scripts/read-verdict.sh --check "$bad" 2>"$SB_TMP/check-err" )" || rc=$?
  nrec1="$(cat "$SB_WORK/.progress-records"/*.tsv 2>/dev/null | grep -c 'refusal=' || true)"
  [ "$rc" -eq 3 ] || cf "(f) --check on a table the gate would REFUSE: exit $rc, want 3"
  plain="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$bad" 2>/dev/null )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(f) the plain run on the same table: exit $rc, want 0 (without --check no status changes)"
  [ "$chk" = "$plain" ] || cf "(f) --check printed something other than the plain run on a REFUSE table: [$(printf '%s' "$chk" | tr '\n' '|' | cut -c1-200)] vs [$(printf '%s' "$plain" | tr '\n' '|' | cut -c1-200)]"
  case "$(cat "$SB_TMP/check-err")" in *"qa-verdict-fail"*) : ;; *) cf "(f) --check's stderr line does not name the gate's rule: $(tr '\n' '|' < "$SB_TMP/check-err" | cut -c1-240)" ;; esac
  # under --check a would-REFUSE writes no refusal record: it is the answer the caller asked for, not a refusal the kit took
  [ "$nrec1" = "$nrec0" ] || cf "(f) under --check a would-REFUSE wrote a refusal record ($nrec0 refusal row(s) before, $nrec1 after)"
  rc=0; ( cd "$SB_WORK" && ./scripts/read-verdict.sh "$bad" --check >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 3 ] || cf "(g) the id before --check: exit $rc, want 3"
  rc=0; ( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR ./scripts/read-verdict.sh --check "$off" >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 1 ] || cf "(h) --check on a card that is not on the trunk: exit $rc, want 1"
  rc=0; ( cd "$SB_WORK" && ./scripts/read-verdict.sh --check >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 2 ] || cf "(h) --check with no id: exit $rc, want 2"

  finish "read-verdict.sh prints a landed card's column and PASS rows, a direct-to-trunk FAIL card's column, row and the gate's would-REFUSE line, exits 0 for both and non-zero for a card not on the trunk, exits 3 under --check for the table the gate would refuse (the same output, every other status unchanged), and leaves the tree, the board and .progress-records/ unchanged"
  teardown
}

# =============================================================================
# CASE — read-verdict.sh SAYS WHY A DEFERRED PASS READS REFUSE.
# A card in dev_complete/ whose evidence is a file that exists only on its (unlanded) branch is
# refused by the gate, which reads the trunk; the output names that as expected. The same table in
# qa_complete/ is a plain REFUSE with no such note, and so is a dev_complete/ table with a defect
# the branch cannot explain (an empty evidence cell): the note is not printed for every refusal.
# RED FIRST: fails on a read-verdict.sh that prints no note, or one that keys it on the column alone.
# =============================================================================
case_read_verdict_names_the_deferred_landing() {
  cf_reset
  make_sandbox

  local def="$SB_PREFIX-684" landed="$SB_PREFIX-702" ph="$SB_PREFIX-703" park="$SB_PREFIX-704" merged="$SB_PREFIX-705" f
  seed_issue dev_complete "$def" deferred chore "Deferred landing, evidence on its branch" "feature/$def-work"
  seed_issue qa_complete "$landed" bad chore "Landed, evidence missing" "n/a"
  seed_issue dev_complete "$ph" placeholder chore "Handed off with an empty evidence cell" "feature/$ph-work"
  seed_issue blocked "$park" parked chore "Parked, its branch not merged" "feature/$park-work"
  seed_issue blocked "$merged" mergedbranch chore "Parked, its branch already on the trunk" "feature/$merged-work"
  for f in "$SB_WORK/progress/dev_complete/$def-deferred.md" "$SB_WORK/progress/qa_complete/$landed-bad.md" \
           "$SB_WORK/progress/blocked/$park-parked.md" "$SB_WORK/progress/blocked/$merged-mergedbranch.md"; do
    perl -i -pe 's/^(\| AC1 \| PASS \| test \| ).*$/${1}src\/feature.js:3 "return value + 1" |/' "$f"
    grep -qF 'src/feature.js:3 "return value + 1"' "$f" \
      || _fixture_die "case_read_verdict_names_the_deferred_landing: the branch-only pointer was not planted in $f"
  done
  f="$SB_WORK/progress/dev_complete/$ph-placeholder.md"
  perl -i -pe 's/^(\| AC1 \| PASS \| test \| ).*$/${1}|/' "$f"
  grep -qF '| AC1 | PASS | test | |' "$f" \
    || _fixture_die "case_read_verdict_names_the_deferred_landing: the empty evidence cell was not planted in $f"
  publish_sandbox
  # (a)'s and (d)'s branches hold the cited line, are pushed and not merged; (e)'s branch is the trunk's own tip, so it is merged.
  for f in "$def" "$park"; do
    git -C "$SB_WORK" checkout -q -b "feature/$f-work" "$SB_TRUNK" >/dev/null 2>&1
    mkdir -p "$SB_WORK/src"; printf 'function f(value) {\n  // the change\n  return value + 1\n}\n' > "$SB_WORK/src/feature.js"
    git -C "$SB_WORK" add src/feature.js >/dev/null 2>&1; sbcommit -m "[Dev] $f: the change" --quiet >/dev/null 2>&1
    git -C "$SB_WORK" push -q origin "feature/$f-work" >/dev/null 2>&1
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  done
  git -C "$SB_WORK" push -q origin "$SB_TRUNK:refs/heads/feature/$merged-work" >/dev/null 2>&1
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" rev-parse -q --verify "refs/remotes/origin/feature/$merged-work" >/dev/null \
    || _fixture_die "case_read_verdict_names_the_deferred_landing: (e)'s merged branch was not pushed"

  [ -x "$SB_WORK/scripts/read-verdict.sh" ] \
    || { cf "scripts/read-verdict.sh does not exist or is not executable"; finish "read-verdict.sh names a deferred landing"; teardown; return; }

  local out rc
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$def" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the deferred card: exit $rc, want 0"
  case "$out" in *"column: dev_complete"*"would REFUSE"*) : ;; *) cf "(a) no dev_complete column with a would-REFUSE line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  case "$out" in *"note: "*"dev_complete/"*"on its branch"*"expected"*) : ;; *) cf "(a) a dev_complete REFUSE carries no note that a deferred landing's evidence is on its branch: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$landed" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the landed card: exit $rc, want 0"
  case "$out" in *"would REFUSE"*) : ;; *) cf "(b) no would-REFUSE line for the unresolved pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  case "$out" in *"note: "*) cf "(b) a qa_complete REFUSE carries the deferred-landing note: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; *) : ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$ph" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) the placeholder-table card: exit $rc, want 0"
  case "$out" in *"column: dev_complete"*"would REFUSE"*) : ;; *) cf "(c) no dev_complete column with a would-REFUSE line: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  case "$out" in *"note: "*) cf "(c) a dev_complete table defect carries the deferred-landing note: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; *) : ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$park" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) the parked card: exit $rc, want 0"
  case "$out" in *"would REFUSE"*"note: "*"blocked/"*"not merged"*"expected"*) : ;; *) cf "(d) a parked card whose branch is not merged carries no note that its REFUSE is expected: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$merged" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(e) the parked card with a merged branch: exit $rc, want 0"
  case "$out" in *"would REFUSE"*) : ;; *) cf "(e) no would-REFUSE line for the unresolved pointer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; esac
  case "$out" in *"note: "*) cf "(e) a card whose branch is already merged carries the expected-REFUSE note: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;; *) : ;; esac

  finish "read-verdict.sh notes, on a would-REFUSE for a card in dev_complete/ whose evidence pointer does not resolve on the trunk, that a deferred landing's evidence is on its branch, and prints no such note for a card in qa_complete/ or for a dev_complete/ table defect; a card in another column gets the note when its branch is not merged (d) and not when it is (e)"
  teardown
}

# =============================================================================
# CASE — read-verdict.sh --branch READS THE TABLE AS THE LANDING WILL: CODE AT THE BRANCH TIP, RECORDS AT THE TRUNK.
# Without it a deferred landing's table reads REFUSE (its code is on the branch), and nothing gave QA the landing's read
# before the landing. A card in dev_complete/ whose AC1 cites a line that exists only on its pushed branch:
#   (a) no flag: would REFUSE, with the deferred-landing note (the default is unchanged);
#   (b) --branch: the card's branch: line, read as the landing resolves it: would ACCEPT, `read at <branch>@<sha>`, no note,
#       and with --check it exits 0;
#   (c) --branch=<ref> after the id, a remote-tracking ref: would ACCEPT, read at that ref;
#   (d) --branch <ref> naming no commit: refused read-verdict-branch-unresolved (exit 1), with a Next;
#   (e) --branch on a card whose branch: is n/a: refused the same;
#   (g) an empty <ref> (`--branch=`, `--branch ''`): a usage error (exit 2) naming it, never a silent read of the branch: line;
#   (h) `--branch <id> <id>`: a usage error that says an id-shaped <ref> needs --branch=<ref>;
#   (f) the local branch deleted, the pushed one kept: refused read-verdict-branch-unresolved, as the landing refuses branch-not-found
#       (it reads the local branch only), with a Next naming both routes: create it from the remote, or --branch origin/<b>.
# =============================================================================
case_read_verdict_branch_reads_the_table_as_the_landing_does() {
  cf_reset
  make_sandbox
  local id="$SB_PREFIX-706" nob="$SB_PREFIX-707" f out rc br
  br="feature/$id-work"
  seed_issue dev_complete "$id" branchread chore "Deferred landing, read at its branch" "$br"
  seed_issue dev_complete "$nob" nobranch chore "A card with no branch" "n/a"
  for f in "$SB_WORK/progress/dev_complete/$id-branchread.md" "$SB_WORK/progress/dev_complete/$nob-nobranch.md"; do
    perl -i -pe 's/^(\| AC1 \| PASS \| test \| ).*$/${1}src\/feature.js:3 "return value + 1" |/' "$f"
    grep -qF 'src/feature.js:3 "return value + 1"' "$f" \
      || _fixture_die "case_read_verdict_branch_reads_the_table_as_the_landing_does: the branch-only pointer was not planted in $f"
  done
  publish_sandbox
  git -C "$SB_WORK" checkout -q -b "$br" "$SB_TRUNK" >/dev/null 2>&1
  mkdir -p "$SB_WORK/src"; printf 'function f(value) {\n  // the change\n  return value + 1\n}\n' > "$SB_WORK/src/feature.js"
  git -C "$SB_WORK" add src/feature.js >/dev/null 2>&1
  sbcommit -m "[Dev] $id: the change" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "$br" >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  git -C "$SB_WORK" rev-parse -q --verify "refs/remotes/origin/$br" >/dev/null \
    || _fixture_die "case_read_verdict_branch_reads_the_table_as_the_landing_does: the branch was not pushed"
  [ -f "$SB_WORK/src/feature.js" ] && _fixture_die "case_read_verdict_branch_reads_the_table_as_the_landing_does: the code is on the trunk's checkout, so (a) reads nothing branch-only"

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) no flag: exit $rc, want 0"
  case "$out" in *"would REFUSE"*"note: "*"on its branch"*) : ;; *) cf "(a) without --branch the table no longer reads REFUSE with the deferred note: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"read at "*" for code, "*) cf "(a) without --branch the output says it read a branch: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --branch "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --branch: exit $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"read at $br@"*"would ACCEPT"*) : ;; *) cf "(b) --branch does not read at the card's branch and ACCEPT: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"note: "*) cf "(b) --branch still prints the deferred-landing note: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --check --branch "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) --check --branch on a table the landing would accept: exit $rc, want 0"

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$id" --branch="origin/$br" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) --branch=<ref> after the id: exit $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"read at origin/$br@"*"would ACCEPT"*) : ;; *) cf "(c) --branch=<ref> does not read at that ref and ACCEPT: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac

  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-d" ./scripts/read-verdict.sh --branch no-such-ref "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(d) --branch naming no commit: exit $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=read-verdict-branch-unresolved' "$SB_TMP"/rec-d/*.tsv 2>/dev/null || cf "(d) no refusal=read-verdict-branch-unresolved record: $(cat "$SB_TMP"/rec-d/*.tsv 2>/dev/null | cut -c1-200)"
  case "$out" in *"no-such-ref"*"Next:"*) : ;; *) cf "(d) the refusal does not name the ref and a Next: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-e" ./scripts/read-verdict.sh --branch "$nob" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(e) --branch on a card with no branch: exit $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=read-verdict-branch-unresolved' "$SB_TMP"/rec-e/*.tsv 2>/dev/null || cf "(e) no refusal=read-verdict-branch-unresolved record"

  local ea
  for ea in "--branch=" "--branch|"; do
    if [ "$ea" = "--branch=" ]; then out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --branch= "$id" 2>&1 )"; rc=$?
    else out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --branch '' "$id" 2>&1 )"; rc=$?; fi
    [ "$rc" -eq 2 ] || cf "(g) an empty <ref> ($ea): exit $rc, want the usage error's 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    case "$out" in *"empty <ref>"*) : ;; *) cf "(g) an empty <ref> ($ea) is not named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  done

  out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh --branch "$id" "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] || cf "(h) --branch <id> <id>: exit $rc, want 2"
  case "$out" in *"read as the id, not the <ref>. Pass an id-shaped <ref> as --branch=<ref>"*) : ;; *) cf "(h) the usage error does not say an id-shaped <ref> needs --branch=<ref>: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac

  git -C "$SB_WORK" branch -q -D "$br" >/dev/null 2>&1
  git -C "$SB_WORK" rev-parse -q --verify "refs/heads/$br" >/dev/null 2>&1 && _fixture_die "case_read_verdict_branch_reads_the_table_as_the_landing_does: (f) the local branch was not deleted"
  git -C "$SB_WORK" rev-parse -q --verify "refs/remotes/origin/$br" >/dev/null 2>&1 || _fixture_die "case_read_verdict_branch_reads_the_table_as_the_landing_does: (f) the pushed branch is gone"
  out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec-f" ./scripts/read-verdict.sh --branch "$id" 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(f) --branch with only the pushed branch: exit $rc, want 1 (the landing reads the local branch only): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -q 'refusal=read-verdict-branch-unresolved' "$SB_TMP"/rec-f/*.tsv 2>/dev/null || cf "(f) no refusal=read-verdict-branch-unresolved record"
  case "$out" in *"git fetch origin '$br:$br'"*"--branch origin/$br $id"*) : ;; *) cf "(f) the Next does not name both routes (create the local branch, or --branch origin/<b>): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac

  finish "read-verdict.sh --branch reads code at the branch tip and records at the trunk, as the landing does: a deferred table it would REFUSE without the flag (a) reads ACCEPT at the card's branch with 'read at <branch>@<sha>' and no deferred note (b), or at a <ref> given after the id (c); a ref naming no commit (d), a card with no branch (e) and a branch only the remote has (f) are refused read-verdict-branch-unresolved, and an empty <ref> (g) or an id-shaped one (h) is a usage error that says so"
  teardown
}

# =============================================================================
# CASE — read-verdict.sh CALLS A REFUSE EXPECTED ONLY WHEN THE LANDING WOULD ACCEPT THE TABLE.
# The note went by the rule id and the column, so a row citing a record nobody committed, which the landing refuses, was told "this REFUSE is expected until the landing merges". CODE_GLOBS names src/*; every card is in dev_complete/:
#   (a) AC1 cites code on the pushed branch: expected (the control);
#   (b) AC1 cites dev/evidence/…, committed nowhere: not called expected; the note says the landing would refuse it too, and the
#       --branch command it prints, run as printed, reads REFUSE;
#   (c) the same row once the record is on the branch: expected, since the landing reads a record the branch changed there; and once it
#       is on the trunk: ACCEPT, no note;
#   (d) AC1 cites code the branch does not hold, or the branch's code is newer than the verdict: the same as (b);
#   (e) the branch is in no local or fetched ref: the note says it was not read, never "expected";
#   (f) (a)'s card once its squash is on the trunk, the branch kept, and (g) a card in qa_complete/ whose branch was kept: no note;
#       (s) a slice in its parent's qa_complete/, which lands with the parent: expected, as (a);
#   (h) a scripts/config.sh that does not parse: refused config-seam-unloadable, with a Next.
# =============================================================================
case_read_verdict_calls_a_refuse_expected_only_when_the_landing_would_accept() {
  cf_reset
  local L="read-verdict.sh notes a REFUSE as expected only when the landing's own read of the table accepts it: a record nobody committed, and code the branch lacks, are said to be refused at the landing too, with a --branch command that shows why, and a branch that resolves nowhere is said to be unread"
  make_sandbox
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  local code="$SB_PREFIX-711" rec="$SB_PREFIX-712" gone="$SB_PREFIX-713" none="$SB_PREFIX-714" kept="$SB_PREFIX-710" late="$SB_PREFIX-716" slice="$SB_PREFIX-715-s1" id f out cmd ptr col rc
  for id in "$code" "$rec" "$gone" "$none" "$kept" "$late" "$slice"; do
    col=dev_complete; [ "$id" != "$kept" ] || col=qa_complete
    seed_issue "$col" "$id" note chore "A deferred table" "feature/$id-work"
    f="$SB_WORK/progress/$col/$id-note.md"
    case "$id" in
      "$rec") ptr="dev/evidence/$rec/run.txt:1 \"twelve checks ran and passed\"" ;;
      "$gone") ptr='src/other.js:3 "return value + 1"' ;;
      *) ptr='src/feature.js:3 "return value + 1"' ;;
    esac
    PTR="$ptr" perl -i -pe 's/^(\| AC1 \| PASS \| test \| ).*$/$1$ENV{PTR} |/' "$f"
    grep -qF "$ptr" "$f" || _fixture_die "${FUNCNAME[0]}: the pointer was not planted in $f"
  done
  mkdir -p "$SB_WORK/progress/subtasks/${slice%-s1}/qa_complete"; mv "$f" "$SB_WORK/progress/subtasks/${slice%-s1}/qa_complete/"
  publish_sandbox
  for id in "$code" "$rec" "$gone" "$kept" "$late" "$slice"; do
    git -C "$SB_WORK" checkout -q -b "feature/$id-work" "$SB_TRUNK" >/dev/null 2>&1
    mkdir -p "$SB_WORK/src"
    printf 'function f(value) {\n  // the change\n  return value + 1\n}\n' > "$SB_WORK/src/feature.js"
    git -C "$SB_WORK" add src >/dev/null 2>&1
    if [ "$id" = "$late" ]; then GIT_COMMITTER_DATE="$(( $(date +%s) + 60 )) +0000" sbcommit -m "[Dev] $id: the change" --quiet >/dev/null 2>&1
    else before_the_verdict sbcommit -m "[Dev] $id: the change" --quiet >/dev/null 2>&1; fi
    git -C "$SB_WORK" push -q origin "feature/$id-work" >/dev/null 2>&1
    git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  done
  _rvn() { out="$( cd "$SB_WORK" && ./scripts/read-verdict.sh "$1" 2>&1 )" || cf "($1) exit $?, want 0"; }
  _rvn_one() { printf '%s' "$out" | tr '\n' '|' | cut -c1-600; }
  for id in "$code" "$slice"; do
    _rvn "$id"
    case "$out" in *"would REFUSE"*"note: "*"expected until the landing merges"*) : ;; *) cf "(a/s: $id) code on the pushed branch: the REFUSE is not called expected: $(_rvn_one)" ;; esac
  done
  for id in "$rec" "$gone" "$late"; do
    _rvn "$id"
    case "$out" in *"would REFUSE"*) : ;; *) cf "($id) no would-REFUSE line: $(_rvn_one)" ;; esac
    case "$out" in *"expected until"*) cf "($id) a table the landing refuses too is called expected: $(_rvn_one)" ;; esac
    case "$out" in *"note: "*"the landing would refuse this table too"*) : ;; *) cf "($id) no note that the landing would refuse it too: $(_rvn_one)" ;; esac
    cmd="$(printf '%s\n' "$out" | sed -n 's/^note: .*See why with  \(.*\)$/\1/p')"
    out="$( cd "$SB_WORK" && eval "${cmd:-false}" 2>&1 )" || cf "($id) the printed command failed: ${cmd:-none printed}"
    case "$out" in *"read at feature/$id-work@"*"would REFUSE"*) : ;; *) cf "($id) the printed command does not read the branch and REFUSE: $(_rvn_one)" ;; esac
  done
  _rvn "$none"
  case "$out" in *"expected until"*) cf "(e) a branch that resolves nowhere: the REFUSE is called expected: $(_rvn_one)" ;; esac
  case "$out" in *"note: "*"was not read: git fetch origin"*) : ;; *) cf "(e) a branch that resolves nowhere is not said to be unread: $(_rvn_one)" ;; esac
  git -C "$SB_WORK" checkout -q "feature/$rec-work" >/dev/null 2>&1; mkdir -p "$SB_WORK/dev/evidence/$rec"; printf 'twelve checks ran and passed\n' > "$SB_WORK/dev/evidence/$rec/run.txt"
  git -C "$SB_WORK" add "dev/evidence/$rec/run.txt" >/dev/null 2>&1; sbcommit -m "[Dev] $rec: the record" --quiet >/dev/null 2>&1; git -C "$SB_WORK" checkout -q "$SB_TRUNK" >/dev/null 2>&1
  _rvn "$rec"
  case "$out" in *"would REFUSE"*"expected until the landing merges"*) : ;; *) cf "(c) a record on the card's branch: the REFUSE is not called expected: $(_rvn_one)" ;; esac
  mkdir -p "$SB_WORK/dev/evidence/$rec"; printf 'twelve checks ran and passed\n' > "$SB_WORK/dev/evidence/$rec/run.txt"
  git -C "$SB_WORK" add "dev/evidence/$rec/run.txt" >/dev/null 2>&1; sbcommit -m "[QA] $rec: the record" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  _rvn "$rec"
  case "$out" in *"would ACCEPT"*) : ;; *) cf "(c) the record on the trunk: not ACCEPT: $(_rvn_one)" ;; esac
  case "$out" in *"note: "*) cf "(c) an accepted table carries a note: $(_rvn_one)" ;; esac
  printf 'landed, and moved on since\n' > "$SB_WORK/note.txt"; git -C "$SB_WORK" add note.txt >/dev/null 2>&1
  sbcommit -m "$(bash -c '. "$1/scripts/lib/branch-rev.sh"; kit_squash_subject QA "$2" "A deferred table" "" "feature/$2-work"' _ "$SB_WORK" "$code")" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  for id in "$code" "$kept"; do
    _rvn "$id"
    case "$out" in *"would REFUSE"*) : ;; *) cf "(f/g: $id) no would-REFUSE line: $(_rvn_one)" ;; esac
    case "$out" in *"note: "*) cf "(f/g: $id) a landed card whose branch was kept is told a merge is awaited: $(_rvn_one)" ;; esac
  done
  printf 'if then\n' >> "$SB_WORK/scripts/config.sh"
  rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rvn-rec" ./scripts/read-verdict.sh "$code" 2>&1 )" || rc=$?
  { [ "$rc" -eq 1 ] && grep -q 'refusal=config-seam-unloadable' "$SB_TMP"/rvn-rec/*.tsv 2>/dev/null; } || cf "(h) a config.sh that does not parse is not refused config-seam-unloadable (exit $rc): $(_rvn_one)"
  case "$out" in *"Next: "*) : ;; *) cf "(h) the refusal names no next step: $(_rvn_one)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REFUSAL THAT NAMES THE REMOTE NAMES THE PROJECT'S (KWT_REMOTE), NOT `origin`.
#   (a) read-verdict.sh with the remote named upstream and its trunk never fetched: refused trunk-unreadable, and the two commands in its
#       Next, run in the order printed, make the re-run read the card;
#   (b) the verdict gate's two refusals that print `git rev-parse <remote>/<trunk>:<path>` (a malformed artifact cell, and a sha the
#       trunk does not hold) print upstream/<trunk>;
#   (c) CONTROL: with KWT_REMOTE unset both print origin.
# =============================================================================
case_a_refusal_that_names_the_remote_names_the_projects_own() {
  cf_reset
  local L="read-verdict.sh's trunk-unreadable refusal and the verdict gate's artifact refusals print the remote KWT_REMOTE names, and the printed fetch and set-head make the card readable"
  make_sandbox
  local id="$SB_PREFIX-715" f c="$SB_TMP/rm.md" out rc r cell fe sh
  seed_issue dev_complete "$id" remote chore "A remote of another name" "n/a"
  f="$SB_WORK/progress/dev_complete/$id-remote.md"
  publish_sandbox
  git -C "$SB_WORK" remote rename origin upstream >/dev/null 2>&1
  git -C "$SB_WORK" remote set-head upstream -d >/dev/null 2>&1; git -C "$SB_WORK" update-ref -d "refs/remotes/upstream/$SB_TRUNK"
  git -C "$SB_WORK" for-each-ref refs/remotes | grep . >/dev/null && _fixture_die "${FUNCNAME[0]}: a remote-tracking ref is left"
  rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rm-rec" KWT_REMOTE=upstream ./scripts/read-verdict.sh "$id" 2>&1 )" || rc=$?
  grep -q 'refusal=trunk-unreadable' "$SB_TMP"/rm-rec/*.tsv 2>/dev/null || cf "(a premise) not refused trunk-unreadable (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  fe="$(printf '%s\n' "$out" | sed -n 's/^Next: .*\(git remote set-branches --add [^ ]* <your-trunk> && git fetch [^ ]* +<your-trunk>:[^ ]*\).*/\1/p')"; sh="$(printf '%s\n' "$out" | sed -n 's/^Next: .*(\(git remote set-head [^ ]* <your-trunk>\)).*/\1/p')"
  [ "$fe" = "git remote set-branches --add upstream <your-trunk> && git fetch upstream +<your-trunk>:refs/remotes/upstream/<your-trunk>" ] && [ "$sh" = "git remote set-head upstream <your-trunk>" ] || cf "(a) the Next does not print the two commands with the project's remote: $(printf '%s' "$out" | grep '^Next:' | cut -c1-400)"
  ( cd "$SB_WORK" && eval "${fe//<your-trunk>/$SB_TRUNK}" && eval "${sh/<your-trunk>/$SB_TRUNK}" ) >/dev/null 2>&1 || cf "(a) the printed commands fail: $fe; $sh"
  out="$( cd "$SB_WORK" && KWT_REMOTE=upstream ./scripts/read-verdict.sh "$id" 2>&1 )" || cf "(a) after the printed commands the card is still not read: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  for r in upstream origin; do
    for cell in 'ARCHIVE.md' "ARCHIVE.md 0123456789012345678901234567890123456789"; do
      CELL="$cell" perl -pe 's/^\| AC1 \| PASS \| test \|.*$/| AC1 | PASS | artifact | $ENV{CELL} |/' "$f" > "$c"
      out="$( cd "$SB_WORK" && if [ "$r" = origin ]; then unset KWT_REMOTE; else export KWT_REMOTE="$r"; fi; KIT_PROGRESS_DIR="$SB_TMP/rm-rec2" bash -c '. scripts/lib/refuse.sh; . scripts/config.sh; . scripts/lib/qa-gate.sh; kit_qa_verdict_check "$@"' _ "$c" "$id" "$SB_WORK" HEAD 2>&1 )"
      case "$out" in *"git rev-parse $r/<trunk>:<path>"*) : ;; *) cf "(b/c) with the remote $r the artifact refusal for [$cell] does not print git rev-parse $r/<trunk>:<path>: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)" ;; esac
    done
  done
  finish "$L"
  teardown
}
