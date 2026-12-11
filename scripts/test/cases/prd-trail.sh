# KIT-CLASS: MIXED — self-test harness, the PRD change trail. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/prd-trail.sh — sourced by scripts/test/run.sh, never run on its own.
# A PRD stays current (process/MANUAL.md § A PRD stays current): the creating scripts pin a ticket to the PRD
# version it is checked against (`prd_at:`), `new-issue.sh --changes-prd` files a change ticket and lists it in
# the PRD's `pending_changes:`, and check-board.sh arm [m] warns where a PRD's trail and the open tickets disagree.
# Each case is red on the scripts as they were before the change; the legacy case is green both before and after
# and holds the promise that a PRD and a ticket made earlier are not warned about.
# =============================================================================

# _pt_prd <PRD-id> <slug> [<extra front-matter line>…] — writes requirements/<id>-<slug>.md, body from $PT_BODY.
_pt_prd() {
  local id="$1" slug="$2" f
  shift 2
  mkdir -p "$SB_WORK/requirements"
  f="$SB_WORK/requirements/${id}-${slug}.md"
  { printf -- '---\nid: %s\ntitle: "%s"\nstatus: approved\nowner: PM\ncreated_at: 2026-01-01\n' "$id" "$slug"
    local l; for l in "$@"; do printf '%s\n' "$l"; done
    printf -- '---\n\n# %s — %s\n\n## Goals\n\n- the first goal\n' "$id" "$slug"
    [ -z "${PT_BODY:-}" ] || printf '\n%s\n' "$PT_BODY"
  } > "$f"
}

# _pt_card <column> <id> <slug> [<front-matter line>…] — a minimal card whose last Activity entry declares its column.
_pt_card() {
  local col="$1" id="$2" slug="$3" l
  shift 3
  mkdir -p "$SB_WORK/progress/$col"
  { printf -- '---\nid: %s\ntype: feature\ntitle: "%s"\nbranch: n/a\npr: null\ncreated_at: 2026-01-01\ncreated_by: PM\nforks: none\n' "$id" "$slug"
    for l in "$@"; do printf '%s\n' "$l"; done
    printf -- '---\n\n# %s — %s\n\n## Activity\n\n- 2026-01-01 [PM] → %s: fixture\n' "$id" "$slug" "$col"
  } > "$SB_WORK/progress/$col/${id}-${slug}.md"
}

# _pt_publish <subject> — commit everything and publish it to the trunk, which check-board reads.
_pt_publish() {
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m "[PM] $1" >/dev/null 2>&1 || _fixture_die "prd-trail.sh: could not commit '$1'"
  if git -C "$SB_WORK" remote get-url origin >/dev/null 2>&1; then
    git -C "$SB_WORK" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "prd-trail.sh: could not publish '$1'"
  else
    git -C "$SB_WORK" remote add origin "$SB_ORIGIN" >/dev/null 2>&1
    git -C "$SB_WORK" push -q -u origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "prd-trail.sh: could not publish '$1'"
    git -C "$SB_WORK" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
  fi
}

# _pt_version <PRD file name> — the short commit that last changed the PRD file, as the mint pins it.
_pt_version() { git -C "$SB_WORK" log -1 --format=%h -- "requirements/$1"; }

# _pt_m <output of cb_run> — the lines arm [m] printed under its count line, to the next blank line.
_pt_m() { printf '%s\n' "$1" | awk '/^\[m\] /{on=1; next} on && /^$/{exit} on{print}'; }

# _pt_templates — the templates the creating scripts read, into the sandbox.
_pt_templates() {
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
}

# =============================================================================
# CASE — THE CREATING SCRIPTS WRITE `prd_at:` WITH THE COMMIT THAT LAST CHANGED THE PRD.
# A ticket checks against a named version of its PRD, so a later edit cannot move the target under it. The scripts fill the pin
# (git log of the PRD file) so nobody types a hash; the lite path (`--prd n/a`) pins nothing and the line stays blank.
#   (a) new-issue.sh, new-bug.sh and new-refactor.sh with --prd PRD-NNN: `prd_at:` is that PRD's commit;  (b) --prd n/a: the line is there and blank;
#   (c) the PRD edited and committed again: the next mint pins the new commit, the card minted before keeps the old one.
# =============================================================================
case_the_creating_scripts_pin_a_ticket_to_the_prd_version() {
  cf_reset
  local L="new-issue.sh, new-bug.sh and new-refactor.sh write prd_at: with the commit that last changed the named PRD, leave it blank on --prd n/a, and a later mint pins the PRD's newer commit"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local v1 v2 c out rc p="$SB_PREFIX"
  [ -x "$SB_WORK/scripts/new-bug.sh" ] && [ -x "$SB_WORK/scripts/new-refactor.sh" ] || { skp "$L" "a creating script is absent from this tree"; teardown; return; }
  _pt_templates
  _pt_prd PRD-001 probe
  _pt_publish "a PRD"
  v1="$(_pt_version PRD-001-probe.md)"
  [ -n "$v1" ] || _fixture_die "case_the_creating_scripts_pin_a_ticket_to_the_prd_version: the PRD has no commit"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh pin-issue --id "$p-931" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-931"
  ( cd "$SB_WORK" && ./scripts/new-bug.sh pin-bug --id "$p-932" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-bug.sh could not mint $p-932"
  ( cd "$SB_WORK" && ./scripts/new-refactor.sh pin-ref --id "$p-933" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-refactor.sh could not mint $p-933"
  for c in "$p-931-pin-issue" "$p-932-pin-bug" "$p-933-pin-ref"; do
    grep -E "^prd_at: *$v1( |\$)" "$SB_WORK/progress/todo/$c.md" >/dev/null || cf "(a) $c does not carry prd_at: $v1 ($(grep -E '^prd_at:' "$SB_WORK/progress/todo/$c.md" 2>/dev/null | head -1 | cut -c1-80))"
  done
  ( cd "$SB_WORK" && ./scripts/new-issue.sh pin-lite --id "$p-934" --prd n/a >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-934"
  grep -E '^prd_at: *(#.*)?$' "$SB_WORK/progress/todo/$p-934-pin-lite.md" >/dev/null || cf "(b) a lite card has no blank prd_at: line"
  PT_BODY="- a second goal"; _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "a PRD change"
  v2="$(_pt_version PRD-001-probe.md)"
  [ "$v2" != "$v1" ] || _fixture_die "case_the_creating_scripts_pin_a_ticket_to_the_prd_version: the PRD edit made no new commit"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh pin-later --id "$p-935" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-935"
  grep -E "^prd_at: *$v2( |\$)" "$SB_WORK/progress/todo/$p-935-pin-later.md" >/dev/null || cf "(c) the card minted after the PRD changed does not pin $v2"
  grep -E "^prd_at: *$v1( |\$)" "$SB_WORK/progress/todo/$p-931-pin-issue.md" >/dev/null || cf "(c) the card minted before keeps $v1 no longer"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — `new-issue.sh --changes-prd` MINTS A CHANGE TICKET AND LISTS IT IN THE PRD'S `pending_changes:` IN THE SAME RUN.
# A change to a PRD is a ticket, and a reader who opens the PRD must see that one is filed without knowing to look. The ticket carries
# `changes_prd:`, no PRD of its own (it edits one) and no stories; the PRD's front matter gains the id, a second ticket is appended, and a PRD made
# before the key existed gets it. Filing records a ticket and is not a new version of the requirements, so a card minted after it still pins the older commit.
#   (a) the card: changes_prd, prd: n/a, a prd_reason naming the PRD, stories: [];  (b) the PRD: pending_changes: [A], then [A, B];  (c) a PRD with no key gets one;
#   (d) a PRD that does not exist, a PRD with no front matter and a key that is not a flow list each refuse (rc 1) and write no card;  (e) --prd, and --stories, beside it refuse (rc 2);
#   (f) a ticket minted with --prd after the filing pins the PRD's content commit, not the filing's;  (g) the printed commit line names the card and the PRD;  (h) a PRD with CRLF line ends keeps them.
# =============================================================================
case_a_change_ticket_is_minted_and_listed_in_the_prd_in_the_same_run() {
  cf_reset
  local L="new-issue.sh --changes-prd mints a card with changes_prd: and lists its id in the PRD's pending_changes: (appended, added when absent), refuses a missing PRD or a clash with --prd, and the filing is not a new PRD version"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out rc card prd v1 before
  _pt_templates
  _pt_prd PRD-001 probe "pending_changes: []     # change tickets filed against this PRD"
  _pt_prd PRD-002 legacy
  printf -- '---\r\nid: PRD-005\r\nstatus: approved\r\n---\r\n# PRD-005\r\n' > "$SB_WORK/requirements/PRD-005-crlf.md"
  printf '# a PRD with no front matter\n' > "$SB_WORK/requirements/PRD-006-bare.md"
  _pt_publish "four PRDs"
  prd="$SB_WORK/requirements/PRD-001-probe.md"; v1="$(_pt_version PRD-001-probe.md)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-issue.sh change-one --id "$p-941" --changes-prd PRD-001 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || { cf "(a) --changes-prd PRD-001 exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"; finish "$L"; teardown; return; }
  card="$SB_WORK/progress/todo/$p-941-change-one.md"
  printf '%s\n' "$out" | grep -F 'register-commit.sh' | grep -F "progress/todo/$p-941-change-one.md" | grep -F 'requirements/PRD-001-probe.md' >/dev/null \
    || cf "(g) the printed commit line does not name both the card and the PRD: $(printf '%s' "$out" | grep -F 'register-commit.sh' | cut -c1-200)"
  grep -qE '^changes_prd: PRD-001$' "$card" || cf "(a) the card has no 'changes_prd: PRD-001' line"
  grep -qE '^prd: n/a' "$card" || cf "(a) the change ticket does not carry prd: n/a"
  grep -E '^prd_reason: .*PRD-001' "$card" >/dev/null || cf "(a) the card's prd_reason does not name the PRD it edits"
  grep -qE '^stories: \[\]' "$card" || cf "(a) the change ticket names stories"
  grep -qE "^pending_changes: \[$p-941\]" "$prd" || cf "(b) the PRD does not list $p-941: $(grep '^pending_changes' "$prd" | head -1)"
  out="$( cd "$SB_WORK" && ./scripts/new-issue.sh change-two --id "$p-942" --changes-prd PRD-001 2>&1 )" || cf "(b) a second --changes-prd exited non-zero"
  grep -qE "^pending_changes: \[$p-941, $p-942\]" "$prd" || cf "(b) the second ticket was not appended: $(grep '^pending_changes' "$prd" | head -1)"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh change-three --id "$p-943" --changes-prd PRD-002 >/dev/null 2>&1 ) || cf "(c) --changes-prd on a PRD with no pending_changes: exited non-zero"
  grep -qE "^pending_changes: \[$p-943\]" "$SB_WORK/requirements/PRD-002-legacy.md" || cf "(c) a PRD with no key did not get one"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-issue.sh change-bare --id "$p-948" --changes-prd PRD-006 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(d) a PRD with no front matter exited $rc, not 1"
  printf '%s\n' "$out" | grep -F 'listed in' >/dev/null && cf "(d) a PRD with no front matter was reported as listing the ticket"
  [ ! -e "$SB_WORK/progress/todo/$p-948-change-bare.md" ] || cf "(d) the refusal for a PRD with no front matter left a card behind"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh change-crlf --id "$p-949" --changes-prd PRD-005 >/dev/null 2>&1 ) || cf "(h) --changes-prd on a PRD with CRLF line ends exited non-zero"
  [ "$(grep -c $'\r$' "$SB_WORK/requirements/PRD-005-crlf.md")" = "$(wc -l < "$SB_WORK/requirements/PRD-005-crlf.md" | tr -d ' ')" ] || cf "(h) the PRD lost its CRLF line ends"
  grep -E "^pending_changes: \[$p-949\]" "$SB_WORK/requirements/PRD-005-crlf.md" >/dev/null || cf "(h) the CRLF PRD does not list $p-949"
  before="$(cat "$prd")"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-issue.sh change-gone --id "$p-944" --changes-prd PRD-009 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(d) a PRD that does not exist exited $rc, not 1"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(d) the refusal gives no Next:"
  [ ! -e "$SB_WORK/progress/todo/$p-944-change-gone.md" ] || cf "(d) the refusal left a card behind"
  rc=0; ( cd "$SB_WORK" && ./scripts/new-issue.sh change-clash --id "$p-945" --changes-prd PRD-001 --prd PRD-001 >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 2 ] || cf "(e) --changes-prd with --prd exited $rc, not 2"
  rc=0; ( cd "$SB_WORK" && ./scripts/new-issue.sh change-clash2 --id "$p-950" --changes-prd PRD-001 --stories PRD-001-F1-S1 >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 2 ] || cf "(e) --changes-prd with --stories exited $rc, not 2"
  [ "$(cat "$prd")" = "$before" ] || cf "(e) a refused call changed the PRD"
  printf -- '---\nid: PRD-003\nstatus: approved\npending_changes:\n  - %s-1\n---\n# PRD-003\n' "$p" > "$SB_WORK/requirements/PRD-003-block.md"
  rc=0; ( cd "$SB_WORK" && ./scripts/new-issue.sh change-block --id "$p-946" --changes-prd PRD-003 >/dev/null 2>&1 ) || rc=$?
  [ "$rc" -eq 1 ] || cf "(e) a pending_changes: key that is not a flow list exited $rc, not 1"
  [ ! -e "$SB_WORK/progress/todo/$p-946-change-block.md" ] || cf "(e) the refused call left a card behind"
  _pt_publish "the filings"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh after-filing --id "$p-947" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-947"
  grep -E "^prd_at: *$v1( |\$)" "$SB_WORK/progress/todo/$p-947-after-filing.md" >/dev/null \
    || cf "(f) a card minted after the filing pins $(grep -E '^prd_at:' "$SB_WORK/progress/todo/$p-947-after-filing.md" | head -1 | cut -c1-60), not the content commit $v1"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SLICE CARRIES ITS PARENT'S PIN, AND A SLICE OF A LITE PARENT PINS NOTHING.
# The slices of a card are checked against the version the card was, not against whatever the PRD became since; --prd on the slice pins afresh.
# =============================================================================
case_a_slice_carries_its_parents_prd_pin() {
  cf_reset
  local L="subtask.sh new copies the parent's prd_at:, pins the PRD afresh when --prd is given, and writes none under a lite parent"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  if [ ! -x "$SB_WORK/scripts/subtask.sh" ] || [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp "$L" "subtask.sh or the SUBTASK template is absent from this tree"; teardown; return
  fi
  _pt_templates
  local p="$SB_PREFIX" v1 v2 out rc slice
  _pt_prd PRD-001 probe
  _pt_publish "a PRD"
  v1="$(_pt_version PRD-001-probe.md)"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh parent --id "$p-951" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-951"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh litep --id "$p-952" --prd n/a >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-952"
  PT_BODY="- a second goal"; _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "the parents, and a PRD change after them"
  v2="$(_pt_version PRD-001-probe.md)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$p-951" s1 first --title "First" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_a_slice_carries_its_parents_prd_pin: subtask.sh new exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  slice="$(probe_pick "$SB_WORK/progress/subtasks" -name "$p-951-s1-*.md")" || slice=""
  [ -n "$slice" ] || slice="$(probe_pick "$SB_WORK/.kanban-wt/progress/subtasks" -name "$p-951-s1-*.md")" || slice=""
  [ -f "$slice" ] || _fixture_die "case_a_slice_carries_its_parents_prd_pin: the slice is not on disk"
  grep -E "^prd_at: *$v1( |\$)" "$slice" >/dev/null || cf "(a) the slice does not carry its parent's pin $v1 ($(grep -E '^prd_at:' "$slice" | head -1 | cut -c1-60))"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$p-951" s2 second --title "Second" --prd PRD-001 2>&1 )" || rc=$?
  slice="$(probe_pick "$SB_WORK/.kanban-wt/progress/subtasks" -name "$p-951-s2-*.md")" || slice=""
  [ -f "$slice" ] && grep -E "^prd_at: *$v2( |\$)" "$slice" >/dev/null || cf "(b) a slice given --prd is not pinned afresh to $v2"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$p-952" s1 lite --title "Lite" 2>&1 )" || rc=$?
  slice="$(probe_pick "$SB_WORK/.kanban-wt/progress/subtasks" -name "$p-952-s1-*.md")" || slice=""
  [ -f "$slice" ] && grep -E '^prd_at: *(#.*)?$' "$slice" >/dev/null || cf "(c) a slice of a lite parent has no blank prd_at: line"
  finish "$L"
  teardown
}

# =============================================================================
# CASES — check-board.sh arm [m] WARNS, FOR A PRD THAT KEEPS A CHANGE TRAIL, WHERE THE TRAIL AND THE OPEN TICKETS DISAGREE.
# Four findings, each a ⚠ line under the arm's count and none of them part of the verdict (never [g]): a listed change ticket that has landed;
# an open `changes_prd:` ticket its PRD does not list; an open implementing ticket whose `prd_at:` is behind the PRD's latest version;
# one that names the PRD and no `prd_at:`. And one derived report, not a finding: a change that has landed with no landed ticket checked against it.
# Each case builds the board with the shape and with a control that is the same board without it, and requires the verdict line to be the
# same with the shape as without it.
# =============================================================================
case_the_board_warns_a_listed_change_ticket_that_has_landed() {
  cf_reset
  local L="check-board arm [m] warns when a PRD lists a change ticket in pending_changes: that sits in qa_complete/, and not while the ticket is open; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2
  _pt_prd PRD-001 probe "pending_changes: [$p-961]"
  _pt_card todo "$p-961" chg "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "an open change ticket, listed"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the shape is added (it was: ${v1:-none})"
  printf '%s\n' "$m" | grep -F "$p-961" | grep -F '⚠' >/dev/null && cf "(control) an OPEN listed change ticket was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  mkdir -p "$SB_WORK/progress/qa_complete"
  mv "$SB_WORK/progress/todo/$p-961-chg.md" "$SB_WORK/progress/qa_complete/$p-961-chg.md"
  printf -- '- 2026-01-02 [PM] → qa_complete: landed (fixture)\n' >> "$SB_WORK/progress/qa_complete/$p-961-chg.md"
  _pt_publish "the change ticket landed, still listed"
  out="$(cb_run)"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "PRD-001 lists $p-961 in pending_changes:" >/dev/null || cf "a landed listed ticket was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  [ "$v1" = "$v2" ] || cf "the verdict moved with the warning: '$v1' then '$v2'"
  finish "$L"
  teardown
}

case_the_board_warns_an_open_change_ticket_its_prd_does_not_list() {
  cf_reset
  local L="check-board arm [m] warns when an open changes_prd: ticket is missing from its PRD's pending_changes:, and not when the PRD lists it; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2
  _pt_prd PRD-001 probe "pending_changes: [$p-962]"
  _pt_card todo "$p-962" listed "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "an open change ticket, listed"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the shape is added (it was: ${v1:-none})"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-962" >/dev/null && cf "(control) a listed open change ticket was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  _pt_card todo "$p-963" unlisted "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "an open change ticket the PRD does not list"
  out="$(cb_run)"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-963 is an open change ticket against PRD-001" >/dev/null || cf "an unlisted open change ticket was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  [ "$v1" = "$v2" ] || cf "the verdict moved with the warning: '$v1' then '$v2'"
  finish "$L"
  teardown
}

case_the_board_warns_an_open_ticket_whose_prd_at_is_behind_the_prds_latest_version() {
  cf_reset
  local L="check-board arm [m] warns when an open ticket's prd_at: is behind its PRD's latest version, not when it is at it, and not for a pending_changes: edit alone; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2 old
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change"
  _pt_prd PRD-001 probe "pending_changes: []"; unset PT_BODY
  _pt_publish "a PRD with a landed change"
  old="$(_pt_version PRD-001-probe.md)"
  _pt_card in_progress "$p-964" behind "prd: PRD-001" "prd_at: $old"
  _pt_publish "an open ticket pinned at the PRD's version"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the shape is added (it was: ${v1:-none})"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-964" >/dev/null && cf "(control) a ticket pinned at the PRD's version was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  sed -i.bak 's/^pending_changes: \[\]/pending_changes: [OLD-1]/' "$SB_WORK/requirements/PRD-001-probe.md" && rm -f "$SB_WORK/requirements/PRD-001-probe.md.bak"
  _pt_publish "a filing, which changes only pending_changes:"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-964 is checked against" >/dev/null && cf "a pending_changes: edit alone moved the PRD's version: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change
- 2026-01-03 $p-965 Goals: second change"
  _pt_prd PRD-001 probe "pending_changes: []"; unset PT_BODY
  _pt_publish "the PRD changes again"
  out="$(cb_run)"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-964 is checked against PRD-001 at $old, behind the PRD's latest version" >/dev/null || cf "a ticket behind the PRD's latest version was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-260)"
  [ "$v1" = "$v2" ] || cf "the verdict moved with the warning: '$v1' then '$v2'"
  finish "$L"
  teardown
}

case_the_board_warns_an_open_ticket_that_names_a_prd_on_the_trail_and_no_prd_at() {
  cf_reset
  local L="check-board arm [m] warns when an open ticket names a PRD that keeps a change trail and carries no prd_at:, and does not warn for a PRD with no trail; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: a landed change"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_prd PRD-002 oldstyle
  _pt_card todo "$p-966" onoldprd "prd: PRD-002"
  _pt_publish "a PRD with a trail, and one without"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the shape is added (it was: ${v1:-none})"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-966" >/dev/null && cf "(control) a ticket on a PRD with no trail was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  _pt_card todo "$p-967" nopin "prd: PRD-001"
  _pt_publish "an open ticket on the trail PRD with no pin"
  out="$(cb_run)"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-967 names PRD-001 and no prd_at:" >/dev/null || cf "a ticket naming a trail PRD with no prd_at was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  [ "$v1" = "$v2" ] || cf "the verdict moved with the warning: '$v1' then '$v2'"
  finish "$L"
  teardown
}

case_the_board_reports_a_change_that_has_landed_and_is_not_yet_built() {
  cf_reset
  local L="check-board arm [m] reports, without a warning, a PRD whose last change has landed and that no landed ticket's prd_at: reaches, and stops once a landed ticket is pinned at or after it"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m ver
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: a landed change"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "a PRD with a landed change"
  ver="$(_pt_version PRD-001-probe.md)"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F "PRD-001: change $p-960 landed" | grep -F 'not yet built' >/dev/null || cf "a change with no landed ticket checked against it is not reported: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$m" | grep -F 'not yet built' | grep -F '⚠' >/dev/null && cf "the not-yet-built report is a warning"
  _pt_card qa_complete "$p-968" built "prd: PRD-001" "prd_at: $ver"
  _pt_publish "a landed ticket checked against the change"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F 'not yet built' >/dev/null && cf "a change a landed ticket was checked against still reads not yet built: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TRAIL IS SILENT ON A PRD AND A TICKET MADE BEFORE IT EXISTED.
# A PRD with no `pending_changes:` entry and no `## Changes` line is on no trail, and a ticket with no `prd_at:` has no pin: neither is warned
# about, however the PRD was edited since, and a `## Changes` heading with no line under it is still no trail. (Green before the change too: it holds the promise.)
# =============================================================================
case_the_prd_trail_is_silent_on_a_legacy_prd_and_a_legacy_ticket() {
  cf_reset
  local L="check-board arm [m] draws no PRD-trail line for a PRD with no change trail (edited since its tickets were minted, or with an empty ## Changes heading) and tickets with no prd_at:"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m
  _pt_prd PRD-001 legacy
  _pt_prd PRD-002 headed
  _pt_card todo "$p-971" old-one "prd: PRD-001"
  _pt_card in_progress "$p-972" old-two "prd: PRD-001" "stories: [PRD-001-F1-S1]"
  _pt_card dev_complete "$p-973" old-three "prd: PRD-002"
  _pt_card qa_complete "$p-974" old-four "prd: PRD-001"
  _pt_publish "legacy PRDs and tickets"
  PT_BODY="- a goal added later"; _pt_prd PRD-001 legacy; unset PT_BODY
  PT_BODY="## Changes

One line per change ticket that landed on this PRD."
  _pt_prd PRD-002 headed; unset PT_BODY
  _pt_publish "the PRDs edited after their tickets were minted"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -E 'prd_at|pending_changes|not yet built|behind|open change ticket' >/dev/null && cf "a legacy PRD or ticket drew a trail line: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -E '^\[m\] PRD coverage' >/dev/null || cf "(control) the PRD coverage arm printed no count line: the arm did not run"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A TICKET MINTED WHILE ITS PRD IS NOT COMMITTED AS IT STANDS IS NOT PINNED, AND THE MINT SAYS WHAT TO DO.
# pm.md's route writes or extends the PRD, mints, then commits: a pin read from git's history would be blank for a new PRD and the commit BEFORE the
# edit for an extended one (QA's `git show` would then lack the story). Neither is a pin, so the mint writes none and prints one line.
#   (a) a PRD never committed: prd_at: blank and the Note names the file and says to commit it;  (b) a committed PRD edited since: blank, not the older commit, and the Note;
#   (c) committed: the next mint pins the new commit and prints no Note.
# =============================================================================
case_a_ticket_minted_while_its_prd_is_not_committed_as_it_stands_is_not_pinned() {
  cf_reset
  local L="a mint writes no prd_at: and prints a Note naming the PRD and saying to commit it when the PRD is new or edited since its last commit, and pins the commit once it is committed"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out v1 v2 card
  _pt_templates
  _pt_prd PRD-001 fresh
  out="$( cd "$SB_WORK" && ./scripts/new-issue.sh fresh-prd --id "$p-981" --prd PRD-001 2>&1 )" || _fixture_die "new-issue.sh could not mint $p-981: $out"
  card="$SB_WORK/progress/todo/$p-981-fresh-prd.md"
  grep -E '^prd_at: *(#.*)?$' "$card" >/dev/null || cf "(a) a card minted against a PRD never committed carries a pin: $(grep -E '^prd_at:' "$card" | head -1 | cut -c1-60)"
  printf '%s\n' "$out" | grep -F 'requirements/PRD-001-fresh.md' | grep -iF 'commit it' >/dev/null || cf "(a) no Note naming the PRD and saying to commit it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _pt_publish "the PRD"
  v1="$(_pt_version PRD-001-fresh.md)"
  PT_BODY="- a story added and not yet committed"; _pt_prd PRD-001 fresh; unset PT_BODY
  out="$( cd "$SB_WORK" && ./scripts/new-issue.sh extended-prd --id "$p-982" --prd PRD-001 2>&1 )" || _fixture_die "new-issue.sh could not mint $p-982: $out"
  card="$SB_WORK/progress/todo/$p-982-extended-prd.md"
  grep -E "^prd_at: *$v1( |\$)" "$card" >/dev/null && cf "(b) a card minted against an edited, uncommitted PRD pins the commit before the edit ($v1)"
  grep -E '^prd_at: *(#.*)?$' "$card" >/dev/null || cf "(b) the pin is not blank: $(grep -E '^prd_at:' "$card" | head -1 | cut -c1-60)"
  printf '%s\n' "$out" | grep -F 'requirements/PRD-001-fresh.md' | grep -iF 'commit it' >/dev/null || cf "(b) no Note naming the PRD and saying to commit it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _pt_publish "the PRD, extended"
  v2="$(_pt_version PRD-001-fresh.md)"
  out="$( cd "$SB_WORK" && ./scripts/new-issue.sh committed-prd --id "$p-983" --prd PRD-001 2>&1 )" || _fixture_die "new-issue.sh could not mint $p-983: $out"
  grep -E "^prd_at: *$v2( |\$)" "$SB_WORK/progress/todo/$p-983-committed-prd.md" >/dev/null || cf "(c) once committed the next mint does not pin $v2"
  printf '%s\n' "$out" | grep -iF 'commit it' >/dev/null && cf "(c) a Note was printed for a committed PRD"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A READ THAT FAILS WHILE THE PRD TRAIL IS BUILT DOES NOT TURN ARM [m]'S COUNT INTO "DID NOT RUN".
# The trail is advisory. It runs outside the arm's reader window, so an awk that exits 2 reading a PRD's `pending_changes:` drops the line it would have
# printed and nothing more: the count is still printed, and the verdict (which release.sh reads) is the one the board had before. The shim awk is the
# harness's own (not-run.sh), which exits 2 on a program or argument naming the key.
# =============================================================================
case_a_failed_read_of_the_prd_trail_does_not_make_the_count_did_not_run() {
  cf_reset
  local L="check-board arm [m] still prints its count, and the verdict does not move, when the awk that reads a PRD's pending_changes: exits 2"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if ! declare -F _nr_shim_awk_for >/dev/null 2>&1; then skp "$L" "the harness's awk shim (not-run.sh) is not loaded"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2
  _pt_prd PRD-001 probe "pending_changes: [$p-991]"
  _pt_card todo "$p-991" chg "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "an open change ticket, listed"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the read is broken (it was: ${v1:-none})"
  _nr_shim_awk_for "$SB_TMP/shim-trail" 'pending_changes'
  out="$( PATH="$SB_TMP/shim-trail:$PATH" cb_run )"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"
  printf '%s\n' "$out" | grep -E '^\[m\] PRD coverage' | grep -F 'landed issue(s) carry prd: n/a' >/dev/null || cf "arm [m] printed no count line while a trail read failed: $(printf '%s\n' "$out" | grep -E '^\[m\]' | cut -c1-200)"
  printf '%s\n' "$out" | grep -E '^\[m\] PRD coverage' | grep -F 'DID NOT RUN' >/dev/null && cf "a failed read of the trail turned arm [m]'s count into DID NOT RUN"
  [ "$v1" = "$v2" ] || cf "the verdict moved when a trail read failed: '$v1' then '$v2'"
  finish "$L"
  teardown
}
