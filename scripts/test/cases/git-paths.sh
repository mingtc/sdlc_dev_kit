# KIT-CLASS: KIT — self-test cases: a path git would quote. See process/EXTRACTION.md.
# Git prints a name with a non-ASCII byte quoted and in octal ("src/\303\251.js") unless it is asked with -z or core.quotePath=off. A quoted name matches no declared
# glob, ends in no `.md` and opens no file, so a reader of git's listing took such a code file for metadata, or missed the card. GQ_E is an e with an acute accent, composed.
GQ_E="$(printf '\303\251')"
_gq_edit() { perl -pi -e "$2" "$1"; }   # <file> <perl expression>

# =============================================================================
# CASE — A CODE FILE WITH A NON-ASCII NAME IS CODE TO THE PRE-COMMIT HOOK.
#   (a) a commit of src/é.js alone on a work branch passes, where it was refused as metadata (and register-commit.sh refused the same path as code);
#   (b) an amend that adds a README to it passes: HEAD's own paths are read the same way;
#   (c) CONTROL: register-commit.sh refuses src/é.js as code, so the two readers agree;
#   (d) CONTROL: a metadata file with such a name is still refused on the branch.
# =============================================================================
case_the_pre_commit_hook_reads_a_code_file_with_a_non_ascii_name_as_code() {
  cf_reset
  local L="pre-commit: a commit, and an amend, of a code file with a non-ASCII name on a work branch passes, as register-commit.sh calls it code; a metadata file so named is still refused" out rc
  make_sandbox
  [ -x "$SB_WORK/scripts/githooks/pre-commit" ] || { skp "$L" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  publish_sandbox
  git -C "$SB_WORK" checkout -q -b feature/accent
  mkdir -p "$SB_WORK/src"; echo code > "$SB_WORK/src/$GQ_E.js"; git -C "$SB_WORK" add src
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] add the file" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a code file with a non-ASCII name was refused: $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-300)"
  [ "$rc" -eq 0 ] || ( cd "$SB_WORK" && MSG_OK=1 git commit -q -m "[$SB_ROLE] add the file" ) >/dev/null 2>&1
  echo docs > "$SB_WORK/README.md"; git -C "$SB_WORK" add README.md
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q --amend --no-edit 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) an amend adding a README to that commit was refused: $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" reset -q --hard
  echo more >> "$SB_WORK/src/$GQ_E.js"
  out="$( cd "$SB_WORK" && ./scripts/register-commit.sh --role "$SB_ROLE" --message "code" "src/$GQ_E.js" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(c) register-commit.sh landed a code file as metadata"
  case "$out" in *"matches CODE_GLOBS"*) : ;; *) cf "(c) register-commit.sh's refusal does not say the path is code: $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-300)" ;; esac
  git -C "$SB_WORK" checkout -q -- src
  echo note > "$SB_WORK/note-$GQ_E.md"; git -C "$SB_WORK" add "note-$GQ_E.md"
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] a note" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) a metadata file with a non-ASCII name was committed on a work branch"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE LANDING READS A CHANGED FILE WITH A NON-ASCII NAME.
#   (a) the branch's one code file is src/é-2.sh: the mutants of src/é.sh run (it printed "no code change"), one of them in a patch file with such a name, and both are killed; the static check a move makes reads both;
#   (b) a mutant that changes tests/é.sh is refused as touching a test path;
#   (c) a branch that changes tests/é.txt with no '## Ablation' section is refused ablation-missing;
#   (d) a branch whose docs/é.md cites a register id that is no entry is refused board-citation-unresolved.
# =============================================================================
_gq_patch() {   # <id> <patch name> <file> <perl expression> — a mutant of <file> under dev/evidence/<id>/mutants/, not committed
  local d="$SB_WORK/dev/evidence/$1/mutants"
  mkdir -p "$d"; _gq_edit "$SB_WORK/$3" "$4"
  { printf 'AC: AC1\nBoundary: input exactly 10 is accepted\nExpect: RED: ten should be ok\n\n'; git -C "$SB_WORK" diff -- "$3"; } > "$d/$2"
  git -C "$SB_WORK" checkout -q -- "$3"
  grep -q '^@@' "$d/$2" || _fixture_die "_gq_patch: '$4' changed nothing in $3"
}
_gq_mutant_world() {   # <id> — the trunk's code is src/é.sh and its test tests/é.sh
  _mz_world "$1"
  printf 'ok() { [ "$1" -le 10 ]; }\n' > "$SB_WORK/src/$GQ_E.sh"
  printf 'ok 10 || { echo "RED: ten should be ok"; exit 1; }\n' > "$SB_WORK/tests/$GQ_E.sh"
  printf '. "src/%s.sh"\n. "tests/%s.sh"\n' "$GQ_E" "$GQ_E" > "$SB_WORK/tests/run.sh"
  _mz_commit_trunk "$1"
}
_gq_mutant_branch() {   # <id> — the branch, adding src/é-2.sh alone
  git -C "$SB_WORK" checkout -q -b "feature/$1-work" "$SB_TRUNK"
  echo 'other() { echo other; }' > "$SB_WORK/src/$GQ_E-2.sh"; git -C "$SB_WORK" add src
  before_the_verdict sbcommit -m "[Dev] $1: change the code" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/$1-work" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK"
}
case_the_landing_reads_a_changed_file_with_a_non_ascii_name() {
  cf_reset
  local id="$SB_PREFIX-794" got
  make_sandbox
  _gq_mutant_world "$id"
  _gq_patch "$id" AC1-01.patch "src/$GQ_E.sh" 's/-le 10/-lt 10/'
  _gq_patch "$id" "AC1-$GQ_E.patch" "src/$GQ_E.sh" 's/-le 10/-le 9/'
  _mz_commit_trunk "$id"
  got="$(_gq_lib kit_mutant_static "$(ls "$SB_WORK/progress/dev_complete/$id-"*.md)" "$id" "$SB_WORK" "$SB_TRUNK")"
  case "$got" in *"MUTANT_CHECK (static): 2 mutant file(s) read"*) : ;; *) cf "(a) the move's static check does not read both mutant files: $(printf '%s' "$got" | tr '\n' '|' | cut -c1-300)" ;; esac
  _gq_mutant_branch "$id"; _mz_land "$id" a
  [ "$MZ_RC" -eq 0 ] || cf "(a) finish-pr.sh exited $MZ_RC: $(printf '%s' "$MZ_OUT" | tail -6 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"MUTANT_CHECK: PASS — 2 killed (AC1 2)"*) : ;; *) cf "(a) no 'MUTANT_CHECK: PASS — 2 killed (AC1 2)' line: $(printf '%s' "$MZ_OUT" | grep -F MUTANT_CHECK | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown

  make_sandbox; id="$SB_PREFIX-795"
  _gq_mutant_world "$id"
  _gq_patch "$id" AC1-01.patch "tests/$GQ_E.sh" 's/ok 10/ok 11/'
  _mz_commit_trunk "$id"; _gq_mutant_branch "$id"; _mz_land "$id" b
  [ "$MZ_RC" -ne 0 ] && _mz_refused_with b mutant-unusable || cf "(b) a mutant of a test file was not refused mutant-unusable (exit $MZ_RC): $(printf '%s' "$MZ_OUT" | tail -4 | tr '\n' '|' | cut -c1-300)"
  case "$MZ_OUT" in *"touches tests/$GQ_E.sh, a test or gate path"*) : ;; *) cf "(b) the refusal does not name the test path: $(printf '%s' "$MZ_OUT" | grep -F 'AC1-01' | tr '\n' '|' | cut -c1-300)" ;; esac
  teardown

  make_sandbox; id="$SB_PREFIX-796"
  _declare_test_globs 'tests/*'
  _bpf_begin "$id" accent
  mkdir -p "$SB_WORK/tests"; echo x > "$SB_WORK/tests/$GQ_E.txt"
  _bpf_end "$id" accent
  _bpf_expect_refused "(c) a changed test path with no Ablation section" "$id" accent ablation-missing "tests/$GQ_E.txt"
  teardown

  make_sandbox; id="$SB_PREFIX-797"
  _bpf_seed_requirements; publish_sandbox
  _bpf_begin "$id" accent
  printf 'See [decision: D-77].\n' > "$SB_WORK/docs/$GQ_E.md"
  _bpf_end "$id" accent
  _bpf_expect_refused "(d) a branch file citing a register id that is no entry" "$id" accent board-citation-unresolved "docs/$GQ_E.md cites D-77"
  teardown
  finish "the landing reads a changed file with a non-ASCII name as the file it is: its mutants run and are killed, a mutant of a test file so named is refused, and such a test path owes its Ablation section and such a doc its citations"
}

# =============================================================================
# CASE — A CARD OR A BOARD FILE WITH A NON-ASCII NAME IS FOUND WHERE GIT LISTS IT.
# The kit's own tools mint ASCII names; a file named by hand need not be. Each row is one reader of the trunk's listing:
#   (a) the mover finds the card on the trunk and moves it; (b) its refusals over an uncommitted card, the board worktree detached or attached to a branch, name it and an untracked file as they are on disk;
#   (c) the creators' id check sees an id only the trunk holds; (d) new-prd.sh counts such a PRD on the trunk; (e) an evidence-kinds file is read, and a move-check folder is named;
#   (f) the verdict section, the leave-todo commit, the register window's card list, the mutant lookups of a card and of a slice's card;
#   (g) check-board does not call a TEST_GLOBS entry dead that only such a file matches; (h) a hand move into qa_complete/ is refused with a git mv that puts the card back.
# =============================================================================
_gq_lib() { ( cd "$SB_WORK" && . scripts/config.sh >/dev/null 2>&1; . scripts/lib/refuse.sh; for _l in config-lib card-field glob-array decision-register qa-gate mutants agent-record addon-check; do [ ! -f "scripts/lib/$_l.sh" ] || . "scripts/lib/$_l.sh"; done; "$@" ) 2>&1; }
case_a_board_file_with_a_non_ascii_name_is_found_in_gits_listing() {
  cf_reset
  local id="$SB_PREFIX-798" two="$SB_PREFIX-799" thr="$SB_PREFIX-801" par="$SB_PREFIX-800" sl out rc got lo tpl
  make_sandbox
  sl="$par-s1"
  _declare_test_globs "tests/*"
  _bpf_seed_requirements
  mkdir -p "$SB_WORK/tests" "$SB_WORK/process/evidence-kinds.d" "$SB_WORK/scripts/move-check.d/$GQ_E" "$SB_WORK/progress/subtasks/$par/in_progress"
  echo x > "$SB_WORK/tests/$GQ_E.txt"; echo x > "$SB_WORK/scripts/move-check.d/$GQ_E/README.md"; printf 'bench\n' > "$SB_WORK/process/evidence-kinds.d/$GQ_E"
  printf '# prd\n' > "$SB_WORK/requirements/PRD-007-$GQ_E.md"
  seed_issue todo "$id" "$GQ_E" chore "An accented card" "feature/$id-x"
  seed_issue dev_complete "$two" "$GQ_E" chore "Another" "feature/$two-x"
  printf -- '---\nid: %s\n---\n' "$sl" > "$SB_WORK/progress/subtasks/$par/in_progress/$sl-$GQ_E.md"
  publish_sandbox

  out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$id" in_progress --role "$SB_ROLE" --note "start" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) move-issue.sh exited $rc on a card with a non-ASCII name: $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-300)"
  git -C "$SB_WORK" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1
  if [ -d "$SB_WORK/.kanban-wt" ]; then
    echo edit >> "$SB_WORK/.kanban-wt/progress/dev_complete/$two-$GQ_E.md"; echo x > "$SB_WORK/.kanban-wt/left-$GQ_E.txt"
    out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$id" blocked --role "$SB_ROLE" --note "stop" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "(b) a board op ran over an uncommitted card"
    case "$out" in *"progress/dev_complete/$two-$GQ_E.md"*) : ;; *) cf "(b) the refusal does not name the uncommitted card as it is on disk: $(printf '%s' "$out" | grep -F "$two" | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
    case "$out" in *"left-$GQ_E.txt"*) : ;; *) cf "(b) the refusal does not name the untracked file as it is on disk" ;; esac
    git -C "$SB_WORK/.kanban-wt" switch -q -c side
    out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$id" blocked --role "$SB_ROLE" --note "stop" 2>&1 )"
    case "$out" in *"ATTACHED to 'side'"*"progress/dev_complete/$two-$GQ_E.md"*"left-$GQ_E.txt"*) : ;; *) cf "(b) the refusal over an attached board worktree does not name both files as they are on disk: $(printf '%s' "$out" | head -9 | tr '\n' '|' | cut -c1-500)" ;; esac
    git -C "$SB_WORK/.kanban-wt" switch -q --detach; git -C "$SB_WORK/.kanban-wt" branch -q -D side
    git -C "$SB_WORK/.kanban-wt" checkout -q -- progress; rm -f "$SB_WORK/.kanban-wt/left-$GQ_E.txt"
  else cf "(b) the move made no kanban worktree to dirty"; fi

  mv "$SB_WORK/progress/dev_complete/$two-$GQ_E.md" "$SB_TMP/away.md"
  got="$(_gq_lib validate_issue_id "$two" "$SB_WORK")"; rc=$?
  mv "$SB_TMP/away.md" "$SB_WORK/progress/dev_complete/$two-$GQ_E.md"
  [ "$rc" -ne 0 ] || cf "(c) an id only the trunk holds, on a card with a non-ASCII name, was not refused as taken"
  case "$got" in *"already exists on"*"$two-$GQ_E.md"*) : ;; *) cf "(c) the refusal does not name the trunk's card: $(printf '%s' "$got" | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac

  tpl="$REAL_REPO_ROOT/.claude/templates/PRD.template.md"; [ -f "$tpl" ] || tpl="$REAL_REPO_ROOT/_claude/templates/PRD.template.md"
  if has_issue_template && [ -f "$tpl" ] && [ -f "$SB_WORK/scripts/new-prd.sh" ]; then
    mkdir -p "$SB_WORK/.claude/templates"; cp "$tpl" "$SB_WORK/.claude/templates/PRD.template.md"
    mv "$SB_WORK/requirements/PRD-007-$GQ_E.md" "$SB_TMP/prd.md"
    out="$( cd "$SB_WORK" && ./scripts/new-prd.sh next-one 2>&1 )"
    [ -f "$SB_WORK/requirements/PRD-008-next-one.md" ] || cf "(d) new-prd.sh did not count the trunk's PRD-007: $(ls "$SB_WORK/requirements" | tr '\n' ' ') $(printf '%s' "$out" | head -2 | tr '\n' '|' | cut -c1-200)"
    mv "$SB_WORK"/requirements/PRD-*-next-one.md "$SB_TMP/"; mv "$SB_TMP/prd.md" "$SB_WORK/requirements/PRD-007-$GQ_E.md"
  fi

  got="$(_gq_lib kit_qa_evidence_kinds "$SB_WORK" "$SB_TRUNK")"
  case " $got " in *" bench "*) : ;; *) cf "(e) the kinds of process/evidence-kinds.d/$GQ_E were not read: [$got]" ;; esac
  got="$(_gq_lib kit_addon_check_keys "$SB_WORK" "$SB_TRUNK" scripts/move-check.d | grep -xF "$GQ_E")"
  [ "$got" = "$GQ_E" ] || cf "(e) the folder scripts/move-check.d/$GQ_E was not listed under its name"
  got="$(_gq_lib _kit_agent_verdict_section "$SB_WORK" "$SB_TRUNK" "$two" progress)"
  case "$got" in "## QA Verdict"*) : ;; *) cf "(f) the card's ## QA Verdict section was not found at the trunk: [$got]" ;; esac
  got="$(_gq_lib kit_card_leave_todo "$id" "$SB_WORK" "$SB_TRUNK")"; lo="${got%%$'\t'*}"
  case "$got" in *"progress/todo/$id-$GQ_E.md") : ;; *) cf "(f) the commit that took the card out of todo/ was not found: [$got]" ;; esac
  got="$(_gq_lib kit_mutant_slice_card "$SB_WORK" "$SB_TRUNK" "$sl" "$par")"
  case "$got" in *"/$sl-$GQ_E.md") : ;; *) cf "(f) the slice's card was not found: [$got]" ;; esac
  got="$(_gq_lib kit_mutant_gate "$SB_WORK" "$SB_TRUNK" "$two" "$SB_TRUNK")"
  case "$got" in *"MUTANT_CMD is not set"*) : ;; *) cf "(f) the mutant check did not find the card in dev_complete/: [$got]" ;; esac
  git -C "$SB_WORK" branch -q "feature/$two-x" "$SB_TRUNK"
  got="$(_gq_lib kit_mutant_branch "$SB_WORK" "$SB_TRUNK" "$two")"
  [ "$got" = "$(git -C "$SB_WORK" rev-parse "$SB_TRUNK")" ] || cf "(f) the branch the card names was not resolved: [$got]"
  lo="$(git -C "$SB_WORK" log --format=%H --diff-filter=AD --no-renames "$SB_TRUNK" -- "progress/in_progress/$id-$GQ_E.md" | tail -1)"
  if [ -n "$lo" ]; then
    printf '\n### D-05\n\n**Ruling.** Five.\n**Why.** Because.\n**Provenance.** %s asked.\n' "$two" >> "$SB_WORK/requirements/DECISIONS.md"
    git -C "$SB_WORK" add requirements; sbcommit -q -m "[PM] D-05" >/dev/null 2>&1
    got="$(_gq_lib _forks_window_entries "$SB_WORK" "$id" requirements/DECISIONS.md '### ' 'D-[0-9]+' "$lo" "$SB_TRUNK" "$SB_TRUNK")"
    [ -z "$got" ] || cf "(f) a register entry another card's Provenance names, whose file has a non-ASCII name, is not read as that card's: [$got]"
  else cf "(f) no commit put $id in in_progress/, so the register window could not be read"; fi

  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F 'scripts/config.sh TEST_GLOBS' >/dev/null || cf "(g) check-board printed no TEST_GLOBS line"
  printf '%s\n' "$out" | grep -F 'scripts/config.sh TEST_GLOBS' | grep -F 'match no file' >/dev/null && cf "(g) check-board calls tests/* dead though tests/$GQ_E.txt matches it"

  if [ -x "$SB_WORK/scripts/githooks/pre-commit" ]; then
    seed_issue dev_complete "$thr" "$GQ_E" chore "A third" "feature/$thr-x"
    _gq_edit "$SB_WORK/progress/dev_complete/$thr-$GQ_E.md" 's/\| AC1 \| PASS \|/| AC1 | FAIL_AC |/'
    git -C "$SB_WORK" add progress; sbcommit -q -m "[QA] a failing table" >/dev/null 2>&1
    git -C "$SB_WORK" mv "progress/dev_complete/$thr-$GQ_E.md" "progress/qa_complete/$thr-$GQ_E.md"
    out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] by hand" 2>&1 )"; rc=$?
    [ "$rc" -ne 0 ] || cf "(h) a hand move of a failing card into qa_complete/ was committed"
    got="$(printf '%s\n' "$out" | sed -n 's/^ *\(git mv .*\)$/\1/p' | head -1)"
    ( cd "$SB_WORK" && bash -c "$got" ) >/dev/null 2>&1
    [ -f "$SB_WORK/progress/dev_complete/$thr-$GQ_E.md" ] || cf "(h) the printed git mv does not put the card back: [$got] $(printf '%s' "$out" | head -2 | cut -c1-200)"
  fi
  finish "a card, slice, PRD, evidence-kinds or test file with a non-ASCII name is found in git's listing by the mover, the id checks, the landing's card readers, check-board and the hook's printed git mv, and is named as it is on disk"
  teardown
}

# =============================================================================
# CASE — THE LANDING NAMES A CONFLICTED CARD WITH A NON-ASCII NAME AS IT IS ON DISK, AND GIVES ITS ROUTE.
#   (a) --dry-run names it in its conflict warning (not asked of a git that cannot probe a merge); (b) the real run's refusal names the card on the trunk and prints the route that puts it back.
# =============================================================================
case_the_landing_names_a_conflicted_card_with_a_non_ascii_name() {
  cf_reset
  local id="$SB_PREFIX-802" rel out rc
  make_sandbox
  rel="progress/dev_complete/$id-$GQ_E.md"
  seed_issue dev_complete "$id" "$GQ_E" chore "An accented card" "feature/$id-x"
  publish_sandbox
  git -C "$SB_WORK" branch "feature/$id-x" && git -C "$SB_WORK" checkout -q "feature/$id-x"
  _gq_edit "$SB_WORK/$rel" 's/^title: .*/title: the branch/'; echo x > "$SB_WORK/x.txt"
  git -C "$SB_WORK" add progress x.txt; sbcommit -q -m "[Dev] $id: work" >/dev/null 2>&1; git -C "$SB_WORK" push -q -u origin "feature/$id-x" >/dev/null 2>&1
  git -C "$SB_WORK" checkout -q "$SB_TRUNK"
  _gq_edit "$SB_WORK/$rel" 's/^title: .*/title: the trunk/'
  git -C "$SB_WORK" add progress; sbcommit -q -m "[PM] $id: retitle" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" --dry-run 2>&1 )"
  case "$out" in
    *"Conflict check: not run"*) : ;;
    *"(conflicting: $rel "*) : ;;
    *) cf "(a) the dry run does not name the conflicted file as it is on disk: $(printf '%s' "$out" | grep -F 'Conflict check' | cut -c1-300)" ;;
  esac
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$id" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a conflicting branch landed"
  case "$out" in *"The trunk holds it at '$rel'"*) : ;; *) cf "(b) the refusal does not name the card on the trunk: $(printf '%s' "$out" | head -5 | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"git checkout "*" -- '$rel'"*) : ;; *) cf "(b) the refusal does not print the route that puts the card back: $(printf '%s' "$out" | grep -F 'git checkout' | head -2 | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "the landing's conflict warning and squash-conflict refusal name a conflicted card with a non-ASCII name as it is on disk, with the route that puts it back"
  teardown
}
