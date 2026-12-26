# KIT-CLASS: MIXED — self-test harness, the PRD change trail. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/prd-trail.sh — sourced by scripts/test/run.sh, never run on its own.
# A PRD stays current (process/MANUAL.md § A PRD stays current): the creating scripts pin a ticket to the PRD
# version it is checked against (`prd_at:`), `new-issue.sh --changes-prd` files a change ticket and lists it in
# the PRD's `pending_changes:`, and check-board.sh arm [m] warns where a PRD's trail and the open tickets disagree.
# Each case holds one property of the trail; the legacy case holds the promise that a PRD and a ticket made before
# the trail existed are not warned about.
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

# _pt_setting <setting> [off] — sets, or takes back, one way a person's git shows a diff in the sandbox: a config key set to always, or an
# attribute that leaves `*.md` without a text diff (nodiff) or through a converter (textconv).
_pt_setting() {
  local at; at="$(git -C "$SB_WORK" rev-parse --git-common-dir)"; case "$at" in /*) ;; *) at="$SB_WORK/$at" ;; esac
  mkdir -p "$at/info"; at="$at/info/attributes"
  case "$1:${2:-on}" in
    nodiff:on) printf '*.md -diff\n' > "$at" ;;
    textconv:on) printf '*.md diff=ptconv\n' > "$at"; git -C "$SB_WORK" config diff.ptconv.textconv "sed 's/.*/converted/'" ;;
    textconv:off) rm -f "$at"; git -C "$SB_WORK" config --unset diff.ptconv.textconv ;;
    nodiff:off) rm -f "$at" ;;
    *:on) git -C "$SB_WORK" config "$1" always ;;
    *) git -C "$SB_WORK" config --unset "$1" ;;
  esac
}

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
  local v1 v2 c n out rc p="$SB_PREFIX"
  [ -x "$SB_WORK/scripts/new-bug.sh" ] && [ -x "$SB_WORK/scripts/new-refactor.sh" ] || { _skp_absent "$L" "new-bug.sh or new-refactor.sh is absent from this tree" scripts/new-refactor.sh; teardown; return; }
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
  # (d) the pin does not hang on how the person's git shows a diff
  n=940
  for c in color.ui color.diff nodiff textconv; do
    n=$((n+1)); _pt_setting "$c"
    ( cd "$SB_WORK" && ./scripts/new-issue.sh "pin-set-$n" --id "$p-$n" --prd PRD-001 >/dev/null 2>&1 ) || _fixture_die "new-issue.sh could not mint $p-$n"
    _pt_setting "$c" off
    grep -E "^prd_at: *$v2( |\$)" "$SB_WORK/progress/todo/$p-$n-pin-set-$n.md" >/dev/null || cf "(d) a card minted under git's $c does not pin $v2 ($(grep -E '^prd_at:' "$SB_WORK/progress/todo/$p-$n-pin-set-$n.md" | head -1 | cut -c1-40))"
  done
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
  local L="check-board arm [m] warns when an open changes_prd: ticket is missing from its PRD's pending_changes:, and not when the PRD lists it or holds its ## Changes line; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2 i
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
  # (b) one lookup: a PRD whose file name and id: disagree is found by its file name, as the creating scripts find it
  # (lib/card-head.sh kit_prd_file reads <id>-*.md), so the board names the same PRD a mint would.
  _pt_prd PRD-002 split
  perl -i -pe 's/^id: PRD-002$/id: PRD-009/' "$SB_WORK/requirements/PRD-002-split.md"
  grep -x 'id: PRD-009' "$SB_WORK/requirements/PRD-002-split.md" >/dev/null || _fixture_die "prd-trail.sh: could not plant a PRD whose id: disagrees with its file name"
  _pt_card todo "$p-964" splitunlisted "changes_prd: PRD-002" "prd: n/a"
  _pt_publish "a PRD whose file name and id: disagree, and a change ticket against its file's id"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-964 is an open change ticket against PRD-002" >/dev/null \
    || cf "(b) the board did not find PRD-002 by its file name, the lookup the creating scripts use: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-300)"
  # (c) the landing moved the id from the list to a `## Changes` line, and the card is open through QA: nothing to add back. An id that only begins
  # the same, either way round, is another ticket.
  PT_BODY="## Changes

- 2026-01-02 $p-965 Goals: a landed change
- 2026-01-02 $p-9660: Goals: another"
  _pt_prd PRD-003 moved "pending_changes: []"; unset PT_BODY
  _pt_card dev_complete "$p-965" landed "changes_prd: PRD-003" "prd: n/a"
  _pt_card dev_complete "$p-9660" landedtoo "changes_prd: PRD-003" "prd: n/a"
  _pt_card todo "$p-9651" longer "changes_prd: PRD-003" "prd: n/a"
  _pt_card todo "$p-966" shorter "changes_prd: PRD-003" "prd: n/a"
  _pt_publish "two change tickets landed on the PRD, their cards still open, and two of a near id"
  m="$(_pt_m "$(cb_run)")"
  for i in 965 9660; do
    printf '%s\n' "$m" | grep -F "$p-$i is an open change ticket" >/dev/null && cf "(c) $p-$i, which the PRD holds a ## Changes line for, is asked back into pending_changes:"
  done
  for i in 9651 966; do
    printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-$i is an open change ticket against PRD-003" >/dev/null || cf "(c) $p-$i, in neither the list nor a ## Changes line, is not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"
  done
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
  local L="check-board arm [m] reports, without a warning, each landed change of a PRD that no landed ticket's prd_at: reaches, and stops once one is pinned at or after the commit that added its line under ## Changes, whatever the PRD's later commits change"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m ver i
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
  # (later) a later commit to the PRD that lands no change (the last card's `status: completed`) does not make the change unbuilt
  sed -i.bak 's/^status: approved/status: completed/' "$SB_WORK/requirements/PRD-001-probe.md" && rm -f "$SB_WORK/requirements/PRD-001-probe.md.bak"
  _pt_publish "the PRD is completed"
  [ "$(_pt_version PRD-001-probe.md)" != "$ver" ] || _fixture_die "prd-trail.sh: the status edit made no new PRD commit"
  m="$(_pt_m "$(cb_run)")"
  printf '%s\n' "$m" | grep -F 'not yet built' >/dev/null && cf "(later) a built change reads not yet built once the PRD's status changed: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  # (moved) the file renamed and the line reworded since: the change keeps the commit that first added it
  git -C "$SB_WORK" mv requirements/PRD-001-probe.md requirements/PRD-001-renamed.md; _pt_publish "the PRD file is renamed"
  sed -i.bak "s/^- 2026-01-02 $p-960 .*/- 2026-01-02 $p-960 Goals: the landed change, reworded/" "$SB_WORK/requirements/PRD-001-renamed.md" && rm -f "$SB_WORK/requirements/PRD-001-renamed.md.bak"
  _pt_publish "its line is reworded"
  m="$(_pt_m "$(cb_run)")"
  printf '%s\n' "$m" | grep -F 'not yet built' >/dev/null && cf "(moved) a built change reads not yet built once its line was reworded in a renamed file: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  # (each) every change is judged by its own commit: one in the first, two in the second
  PT_BODY="## Changes

- 2026-01-02 $p-91 Goals: the first"
  _pt_prd PRD-002 each; _pt_publish "the first change"; ver="$(_pt_version PRD-002-each.md)"
  PT_BODY="$PT_BODY
- 2026-01-03 $p-910 Goals: the second
- 2026-01-03 $p-911 Goals: the third"
  _pt_prd PRD-002 each; unset PT_BODY; _pt_publish "two more changes in one commit"
  m="$(_pt_m "$(cb_run)")"
  for i in 91 910 911; do printf '%s\n' "$m" | grep -F "PRD-002: change $p-$i landed" >/dev/null || cf "(each) $p-$i, which no landed ticket is checked against, is not named: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"; done
  printf '%s\n' "$m" | grep -F "PRD-002: change $p-91 landed (PRD at $ver)" >/dev/null || cf "(each) $p-91 is not reported at $ver, the commit that added its line: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"
  # (shown) nor does the report hang on how the person's git shows a diff
  for i in color.ui color.diff nodiff textconv; do
    _pt_setting "$i"; out="$(_pt_m "$(cb_run)")"; _pt_setting "$i" off
    [ "$out" = "$m" ] || cf "(shown) under git's $i the trail reads otherwise: '$(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)'"
  done
  _pt_card done "$p-967" first "prd: PRD-002" "prd_at: $ver"; _pt_publish "a landed ticket checked against the first change"
  m="$(_pt_m "$(cb_run)")"
  printf '%s\n' "$m" | grep -F "change $p-91 landed" >/dev/null && cf "(each) $p-91 reads not yet built beside a landed ticket pinned at its commit"
  for i in 910 911; do printf '%s\n' "$m" | grep -F "PRD-002: change $p-$i landed" >/dev/null || cf "(each) $p-$i, landed after the only pin, is not named: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"; done
  # a pin after them all, at a commit that changed something else, covers them all
  _pt_card done "$p-969" last "prd: PRD-002" "prd_at: $(git -C "$SB_WORK" log -1 --format=%h)"; _pt_publish "a landed ticket checked after every change"
  m="$(_pt_m "$(cb_run)")"
  printf '%s\n' "$m" | grep -F 'not yet built' >/dev/null && cf "(each) a change reads not yet built beside a landed ticket pinned after it: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"
  # (elsewhere) a dated bullet of another section that named the ticket before the change landed is not the change
  PT_BODY="## Open questions

- 2026-01-02 $p-920 will settle this

## Changes"
  _pt_prd PRD-003 elsewhere; _pt_publish "a question names the ticket"
  _pt_card done "$p-966" between "prd: PRD-003" "prd_at: $(_pt_version PRD-003-elsewhere.md)"
  PT_BODY="$PT_BODY

- 2026-01-09 $p-920 Goals: landed"
  _pt_prd PRD-003 elsewhere; _pt_publish "the change lands"
  m="$(_pt_m "$(cb_run)")"
  printf '%s\n' "$m" | grep -F "PRD-003: change $p-920 landed (PRD at $(_pt_version PRD-003-elsewhere.md))" >/dev/null || cf "(elsewhere) a change is dated by another section's bullet that named its ticket: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-400)"
  # (section) kit_prd_commits alone: a change in the file's first commit; a heading that moves up over another dated bullet; CRLF
  # endings with a third change; a rename. Each change keeps the commit that first held it under ## Changes.
  _pt_first() { bash -c '. "$1/scripts/lib/refuse.sh"; . "$1/scripts/lib/card-field.sh"; kit_prd_commits "$1" HEAD "$2"' _ "$SB_WORK" "$1" | awk -v t="$2" '$1 == t { print $3 }'; }
  local v1 v2 v3 f=requirements/PRD-004-section.md
  PT_BODY="## Notes

- 2026-01-02 $p-931 a note

## Changes

- 2026-01-02 $p-930 Goals: from the first commit"
  _pt_prd PRD-004 section; _pt_publish "the first commit"; v1="$(_pt_version PRD-004-section.md)"
  [ -z "$(_pt_first "$f" "$p-931")" ] || cf "(section) a dated bullet under ## Notes is read as a change"
  PT_BODY="## Changes

- 2026-01-02 $p-931 a note

- 2026-01-02 $p-930 Goals: from the first commit"
  _pt_prd PRD-004 section; _pt_publish "the heading moves"; v2="$(_pt_version PRD-004-section.md)"
  PT_BODY="$PT_BODY
- 2026-01-05 $p-932 Goals: the third"
  _pt_prd PRD-004 section; awk '{ printf "%s\r\n", $0 }' "$SB_WORK/$f" > "$SB_TMP/crlf"; cp "$SB_TMP/crlf" "$SB_WORK/$f"
  _pt_publish "CRLF endings and a third change"; v3="$(_pt_version PRD-004-section.md)"
  git -C "$SB_WORK" mv "$f" requirements/PRD-004-later.md; _pt_publish "the file is renamed"
  out="$(for i in 930 931 932; do _pt_first requirements/PRD-004-later.md "$p-$i"; done | tr '\n' ' ')"
  [ "$out" = "$v1 $v2 $v3 " ] || cf "(section) the three changes are dated '$out', not '$v1 $v2 $v3 ' (first commit, heading moved, CRLF)"
  out="$(for i in 930 931 932; do GIT_DIFF_OPTS=-u0 _pt_first requirements/PRD-004-later.md "$p-$i"; done | tr '\n' ' ')"
  [ "$out" = "$v1 $v2 $v3 " ] || cf "(section) with GIT_DIFF_OPTS=-u0 exported the three changes are dated '$out', not '$v1 $v2 $v3 '"
  unset -f _pt_first; unset PT_BODY
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TRAIL IS SILENT ON A PRD AND A TICKET MADE BEFORE IT EXISTED.
# A PRD with no `pending_changes:` entry and no `## Changes` line is on no trail, and a ticket with no `prd_at:` has no pin: neither is warned
# about, however the PRD was edited since, and a `## Changes` heading with no line under it is still no trail. It holds the promise.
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

# =============================================================================
# CASE — THE TRAIL WARNS A PIN THAT NAMES A COMMIT WHICH NEVER CHANGED THE PRD'S FILE, AND A pending_changes: ID THAT NAMES NO CARD.
# A `prd_at:` that resolves to a commit is not thereby a version of the PRD: a hash copied from the wrong place reads as fine unless the commit is in the
# file's own history. And a listed id that is in no column of the board (a ticket never minted, or deleted) would otherwise sit in `pending_changes:` for good.
# Both are advisory. Controls: a pin at the PRD's own commit, and a listed id whose card is open, draw nothing.
# =============================================================================
case_the_board_warns_an_orphan_prd_at_and_a_pending_id_naming_no_card() {
  cf_reset
  local L="check-board arm [m] warns when an open ticket's prd_at: names a commit that never changed its PRD's file, and when a pending_changes: id names no card in any column, and not for a pin at the PRD's own commit or an id with an open card; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v1 v2 ver other
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: a landed change"
  _pt_prd PRD-001 probe "pending_changes: [$p-962, $p-998]"; unset PT_BODY
  _pt_card todo "$p-962" chg "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "a PRD that lists an open change ticket and an id with no card"
  ver="$(_pt_version PRD-001-probe.md)"
  printf 'a commit that does not touch the PRD\n' > "$SB_WORK/unrelated.txt"
  _pt_publish "a commit after the PRD's last change that does not touch it"
  other="$(git -C "$SB_WORK" log -1 --format=%h)"
  _pt_card in_progress "$p-961" good "prd: PRD-001" "prd_at: $ver"
  _pt_publish "an open ticket pinned at the PRD's own commit"
  out="$(cb_run)"; v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  [ "$v1" = "── board-drift: clean ✓" ] || _control_did_not_run "build a board whose verdict is clean before the shape is added (it was: ${v1:-none})"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-961" >/dev/null && cf "(control) a ticket pinned at the PRD's own commit was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "lists $p-962 " >/dev/null && cf "(control) a listed id whose card is open was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "lists $p-998 in pending_changes:, but no card of that id is in any column" >/dev/null \
    || cf "a pending_changes: id naming no card in any column was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-260)"
  _pt_card in_progress "$p-963" orphan "prd: PRD-001" "prd_at: $other"
  _pt_publish "an open ticket pinned at a commit that never touched the PRD"
  out="$(cb_run)"; v2="$(printf '%s\n' "$out" | grep '^── board-drift:')"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-963's prd_at: $other is not in the trunk's history of PRD-001-probe.md" >/dev/null \
    || cf "a prd_at: naming a commit that never changed the PRD's file was not warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-260)"
  [ "$v1" = "$v2" ] || cf "the verdict moved with the warnings: '$v1' then '$v2'"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TRAIL READS ITS COLUMNS FROM THE ONE DECLARATION OF THE STATUS FOLDERS.
# The trail splits the board into the columns a ticket has landed in (qa_complete, done, declined) and the rest, which are open. A list of the open ones
# written by hand would never read a column added to lib/status-folders.sh. Here the sandbox's declaration gains a column and an open change ticket sits in it.
# =============================================================================
case_the_prd_trail_reads_its_columns_from_the_one_status_declaration() {
  cf_reset
  local L="check-board arm [m] reads an open change ticket in a status folder added to lib/status-folders.sh as open, so its unlisted ticket is warned about"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m decl="$SB_WORK/scripts/lib/status-folders.sh"
  [ -f "$decl" ] || { skp "$L" "scripts/lib/status-folders.sh absent from this tree"; teardown; return; }
  sed -i.bak "s/^KIT_STATUS_FOLDERS='\(.*\)'/KIT_STATUS_FOLDERS='\1|review'/" "$decl" && rm -f "$decl.bak"
  grep -F "|review'" "$decl" >/dev/null || _control_did_not_run "add a column to the sandbox's status declaration"
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: a landed change"
  _pt_prd PRD-001 probe "pending_changes: []"; unset PT_BODY
  _pt_card review "$p-969" inreview "changes_prd: PRD-001" "prd: n/a"
  _pt_publish "an open change ticket in an added column that its PRD does not list"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-969 is an open change ticket against PRD-001" >/dev/null \
    || cf "an open change ticket in a column added to the declaration was not read: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SHALLOW CLONE'S CUT IS NOT A PRD VERSION, AND THE BOARD SAYS WHEN THE CLONE IS SHALLOW.
# git shows a commit named in the shallow file as adding every file it holds, so the newest-commit-that-changed-the-file reader named the cut as the PRD's
# version; and a pin older than the clone's history read "not a commit this repository has", the line an invented hash gets.
#   (a) kit_prd_version, with the newest commit a cut, prints nothing rather than the cut;  (b) a pin that is not a commit draws the shallow wording when the clone is shallow and
#   the old wording when it is not.
# =============================================================================
case_a_shallow_cut_is_not_a_prd_version_and_the_board_says_the_clone_is_shallow() {
  cf_reset
  local L="kit_prd_version skips a commit the shallow file names (it prints nothing, not the cut), and check-board arm [m] says the clone is shallow for a prd_at: that is not a commit there and not otherwise"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m v2 first sf got tip
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "a PRD with a landed change"
  first="$(git -C "$SB_WORK" rev-parse HEAD)"
  printf 'a commit that does not touch the PRD\n' > "$SB_WORK/unrelated.txt"
  _pt_publish "an unrelated commit"
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change
- 2026-01-03 $p-965 Goals: second change"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "the PRD changes again"
  v2="$(_pt_version PRD-001-probe.md)"
  _pt_card in_progress "$p-970" invented "prd: PRD-001" "prd_at: deadbee"
  _pt_publish "an open ticket whose pin is not a commit"
  sf="$(git -C "$SB_WORK" rev-parse --git-path shallow)"; case "$sf" in /*) ;; *) sf="$SB_WORK/$sf" ;; esac
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-970's prd_at: deadbee is not a commit this repository has" >/dev/null \
    || _control_did_not_run "see the plain not-a-commit line on a clone that is not shallow (arm [m] said: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-200))"
  printf '%s\n' "$m" | grep -F 'shallow' >/dev/null && cf "(control) a clone that is not shallow was said to be shallow: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  # the first PRD commit becomes the cut: the newest version is still the second one
  printf '%s\n' "$first" > "$sf"
  got="$( . "$REAL_SCRIPTS/lib/card-field.sh"; kit_prd_version "$SB_WORK" "" requirements/PRD-001-probe.md )"
  [ "$got" = "$v2" ] || cf "(control) with the first commit as the cut, kit_prd_version named '$got', not the newest version $v2"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-970's prd_at: deadbee is not a commit this clone has" | grep -F 'shallow' >/dev/null \
    || cf "a prd_at: that is not a commit in a shallow clone did not say the clone is shallow: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-260)"
  # the newest commit becomes the cut: git shows it as adding the PRD, and it is not a version
  tip="$(git -C "$SB_WORK" rev-parse HEAD)"
  printf '%s\n' "$tip" > "$sf"
  got="$( . "$REAL_SCRIPTS/lib/card-field.sh"; kit_prd_version "$SB_WORK" "" requirements/PRD-001-probe.md )"
  [ -z "$got" ] || cf "kit_prd_version named '$got', the shallow cut, as the PRD's version"
  rm -f "$sf"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A RENAMED PRD KEEPS ITS HISTORY: THE VERSION IS FOUND ACROSS THE RENAME, AND QA IS TOLD HOW TO READ A PIN THAT PRECEDES IT.
# A version reader that follows the path, not the file, starts a new history at a rename: the rename commit becomes the newest "version" (a pure rename
# changes no line), and every earlier pin reads as behind it. Followed across the rename the version is the last commit that changed the text, which sits under the
# old name, so qa.md's `git show <prd_at>:requirements/<file>` needs the old name for it; qa.md names the route.
#   (a) kit_prd_version after a pure rename is the commit before it;  (b) a ticket pinned there draws no warning (not behind, not an orphan);  (c) qa.md names the route.
# =============================================================================
case_a_renamed_prd_keeps_its_version_and_qa_names_the_route_to_an_older_pin() {
  cf_reset
  local L="kit_prd_version follows a PRD across a rename (a pure rename is not a version), a ticket pinned before the rename is not warned about, and qa.md cites where MANUAL says how to read a pin that precedes a rename"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out m got ver qa="$REAL_REPO_ROOT/.claude/roles/qa.md"
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "a PRD with a landed change"
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: first change
- a line added later"
  _pt_prd PRD-001 probe; unset PT_BODY
  _pt_publish "the PRD changes"
  ver="$(_pt_version PRD-001-probe.md)"
  _pt_card in_progress "$p-971" pinned "prd: PRD-001" "prd_at: $ver"
  git -C "$SB_WORK" mv requirements/PRD-001-probe.md requirements/PRD-001-renamed.md >/dev/null 2>&1 || _fixture_die "prd-trail.sh: could not rename the PRD"
  _pt_publish "the PRD is renamed"
  got="$( . "$REAL_SCRIPTS/lib/card-field.sh"; kit_prd_version "$SB_WORK" "" requirements/PRD-001-renamed.md )"
  [ "$got" = "$ver" ] || cf "(a) after a pure rename kit_prd_version named '$got', not the last commit that changed the text ($ver)"
  out="$(cb_run)"; m="$(_pt_m "$out")"
  printf '%s\n' "$m" | grep -F '⚠' | grep -F "$p-971" >/dev/null && cf "(b) a ticket pinned before the PRD was renamed was warned about: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-260)"
  printf '%s\n' "$m" | grep -F 'PRD-001' >/dev/null || _control_did_not_run "see arm [m] read the renamed PRD (it printed no PRD-001 line)"
  if [ -f "$qa" ]; then
    grep -F 'A PRD stays current' "$qa" >/dev/null || cf "(c) qa.md does not cite MANUAL § A PRD stays current, where the route to a PRD read under its old name is"
    man="$REAL_REPO_ROOT/process/MANUAL.md"
    [ ! -f "$man" ] || awk '/^### A PRD stays current/ { f = 1; next } f && /^#/ { exit } f' "$man" | grep -F -- '--follow' >/dev/null \
      || cf "(c) MANUAL § A PRD stays current does not name the route to a PRD read under its old name (git log --follow)"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — ARM [m] ASKS GIT ONCE FOR EACH COMMIT, NOT ONCE A CARD, AND ANSWERS FROM THE COMMIT THE REPORT NAMES.
# Most cards of a board pin the same few versions. (starts) git is asked as often about 3 pinned cards, open and landed, as about 12.
# (moved) the trunk ref moves on to a commit that changes the PRD right after the cards were read: the pins are still judged against the version in the commit the report
# names, not called behind. (tab) two pins that differ after a tab are two pins. (unread) a history git cannot read accuses no pin of naming a commit that never changed the PRD.
# =============================================================================
case_the_prd_trail_asks_git_once_a_commit_and_answers_from_the_commit_the_report_names() {
  cf_reset
  local L="check-board arm [m] asks git as often about 12 pinned cards as about 3, judges every pin against the trunk commit the report names though the trunk moves meanwhile, and accuses no pin over a history git could not read"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" m v1 new i n3 n12 real
  real="$(command -v git)"
  # _pg_shim <name> <body> — a git that runs <body> first, and in place of itself where that exits
  _pg_shim() { mkdir -p "$SB_TMP/$1"; printf '#!/bin/bash\n%s\nexec "$PG_GIT" "$@"\n' "$2" > "$SB_TMP/$1/git"; chmod +x "$SB_TMP/$1/git"; }
  PT_BODY="## Changes

- 2026-01-02 $p-960 Goals: a landed change"
  _pt_prd PRD-001 probe; _pt_publish "a PRD on the trail"; v1="$(_pt_version PRD-001-probe.md)"
  for i in 1 2 3; do _pt_card todo "$p-97$i" open "prd: PRD-001" "prd_at: $v1"; _pt_card done "$p-98$i" landed "prd: PRD-001" "prd_at: $v1"; done
  _pt_publish "three open and three landed tickets"
  m="$(_pt_m "$(cb_run)")"
  [ -z "$m" ] || cf "(control) tickets pinned at the PRD's version draw a line: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  _pt_card todo "$p-979" orphan "prd: PRD-001" "prd_at: $(git -C "$SB_WORK" log -1 --format=%h)"; _pt_publish "a pin at a commit that never changed the PRD"
  _pt_m "$(cb_run)" | grep -F "$p-979" | grep -F "not in the trunk's history of" >/dev/null || cf "(unread, control) a pin at another commit is not named"
  _pg_shim unread 'case " $* " in *" --follow --format=%H "*) exit 128 ;; esac'
  m="$(_pt_m "$( PATH="$SB_TMP/unread:$PATH" PG_GIT="$real" cb_run )")"
  printf '%s\n' "$m" | grep -F "not in the trunk's history of" >/dev/null && cf "(unread) a history git could not read accused a pin: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  # the trunk's next commit changes the PRD; the ref moves to it once the report has read the cards
  git -C "$SB_WORK" rm -q "progress/todo/$p-979-orphan.md"; _pt_publish "the orphan is gone"
  PT_BODY="$PT_BODY
- 2026-01-03 $p-961 Goals: another"; _pt_prd PRD-001 probe; unset PT_BODY
  git -C "$SB_WORK" add -A; sbcommit -q -m "[PM] the PRD moves on" >/dev/null 2>&1 || _fixture_die "case_the_prd_trail_asks_git_once…: could not commit the PRD's next version."
  new="$(git -C "$SB_WORK" rev-parse HEAD)"; git -C "$SB_WORK" reset -q --hard HEAD~1
  _pg_shim moving 'case " $* " in *" read-tree "*) "$PG_GIT" "$@"; r=$?; "$PG_GIT" -C "$PG_REPO" update-ref "$PG_REF" "$PG_NEW"; exit $r ;; esac'
  m="$(_pt_m "$( PATH="$SB_TMP/moving:$PATH" PG_GIT="$real" PG_REPO="$SB_WORK" PG_REF="refs/remotes/origin/$SB_TRUNK" PG_NEW="$new" cb_run )")"
  [ "$(git -C "$SB_WORK" rev-parse "refs/remotes/origin/$SB_TRUNK")" = "$new" ] || cf "(moved, control) the trunk ref never moved"
  [ -z "$m" ] || cf "(moved) pins at the PRD's version in the commit the report names draw a line: $(printf '%s' "$m" | tr '\n' '|' | cut -c1-240)"
  _pt_m "$(cb_run)" | grep -F 'behind the PRD' >/dev/null || cf "(moved, control) read afresh, the same pins are not behind the PRD"
  git -C "$SB_WORK" update-ref "refs/remotes/origin/$SB_TRUNK" HEAD
  # only what git is asked about pins is counted: other sections of the report still start programs a card
  _pg_shim pins 'case " $* " in *" --follow "*|*"^{commit} "*|*" merge-base "*|*" rev-list "*) echo pin >> "$PG_LOG" ;; esac'
  PATH="$SB_TMP/pins:$PATH" PG_GIT="$real" PG_LOG="$SB_TMP/n3" cb_run >/dev/null; n3="$(grep -c . "$SB_TMP/n3")"
  for i in 1 2 3 4 5 6 7 8 9; do _pt_card todo "$p-95$i" open "prd: PRD-001" "prd_at: $v1"; _pt_card done "$p-94$i" landed "prd: PRD-001" "prd_at: $v1"; done
  _pt_publish "nine more of each"
  PATH="$SB_TMP/pins:$PATH" PG_GIT="$real" PG_LOG="$SB_TMP/n12" cb_run >/dev/null; n12="$(grep -c . "$SB_TMP/n12")"
  { [ "$n3" -ge 3 ] && [ "$n3" = "$n12" ]; } || cf "(starts) git was asked $n3 times about pins for 3 open and 3 landed cards, and $n12 times for 12 and 12"
  # a pin with a tab in it is another pin, and answers for none that is only its beginning
  _pt_card todo "$p-930" tab "prd: PRD-001" "prd_at: $v1	x"; _pt_card todo "$p-931" plain "prd: PRD-001" "prd_at: $v1"
  PT_BODY="## Changes

- 2026-01-04 $p-960 Goals: a third"; _pt_prd PRD-001 probe; unset PT_BODY; _pt_publish "the PRD moves on, and a pin holds a tab"
  m="$(_pt_m "$(cb_run)" | grep -F "$p-931 ")"
  case "$m" in *'behind the PRD'*) ;; *) cf "(tab) a pin behind the PRD is not called so after a pin that begins with it and a tab: ${m:-no line}" ;; esac
  unset -f _pg_shim
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE DEFAULT REPORT NAMES A PRD THAT IS READY TO CLOSE, AND NO OTHER.
# A PRD every story of which a landed card covers is set `completed` by a session that has to know it can be: pm.md's checklist
# reaches only a session that opens it. Arm [m] names each on one `↳` line, which the folded report keeps. Silent: a PRD already
# completed or superseded, one with a change ticket listed, a change not yet built, an open card (by prd:, changes_prd: or a
# story), a story no landed card covers (in a heading or the index table; a declined card covers none), or no story at all.
# A PRD with no front matter is named on a line of its own, on which the verdict does not turn either.
# =============================================================================
# _pt_stories <F-S id>… — story headings, the body _pt_prd writes.
_pt_stories() { local s; for s in "$@"; do printf '##### %s — a story\n\n- [ ] AC1: a thing\n\n' "$s"; done; }

case_the_board_names_a_prd_that_is_ready_to_close() {
  cf_reset
  local L="check-board's default report names on one line each PRD every story of which has landed and that is not completed, and none with an open card, an uncovered story, a filed or unbuilt change, or a closed status; the verdict does not move"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local p="$SB_PREFIX" out line v i n c
  # PRD-001 and PRD-002 are ready: stories in headings and the table; a draft with CRLF line ends and a quoted, block-list card
  PT_BODY="| F1-S1 | a | P0 | x |
| F1-S2 | b | P1 | y |

$(_pt_stories F1-S1 F1-S2)"; _pt_prd PRD-001 ready; unset PT_BODY
  _pt_card qa_complete "$p-801" r1 "prd: PRD-001" "stories: [PRD-001-F1-S1]"
  _pt_card done "$p-802" r2 "prd: PRD-001" "stories:" "  - \"PRD-001-F1-S2\"   # a comment"
  printf -- '---\r\nid: PRD-002\r\nstatus: draft   # a comment\r\n---\r\n# PRD-002\r\n\r\n#### PRD-002-F1-S1 — a story\r\n' > "$SB_WORK/requirements/PRD-002-crlf.md"
  _pt_card done "$p-803" r3 "prd: PRD-002" "stories: [PRD-002-F1-S1]"
  _pt_publish "two PRDs, every story landed"
  # alone: arm [m] holds no warning, so only the line's own mark keeps the folded report from hiding it
  out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/check-board.sh 2>&1 )"
  printf '%s\n' "$(_pt_m "$out")" | grep -F '⚠' >/dev/null && cf "(control) arm [m] warns on the two ready PRDs alone"
  printf '%s\n' "$out" | grep -F 'ready to close: PRD-001 PRD-002 ' >/dev/null || cf "(folded) the default report does not show the line when nothing else in [m] warns"
  v="$(printf '%s\n' "$out" | grep '^── board-drift:')"
  [ "$v" = "── board-drift: clean ✓" ] || cf "the line moved the verdict, or the board is not clean without it: ${v:-none}"
  # the silent ones: every story but one rule's is landed
  for i in 003 004 005 006 007 008 009 010 011; do
    PT_BODY="$(_pt_stories F1-S1)"
    case "$i" in
      003) _pt_prd PRD-$i closed; sed -i.bak 's/^status: approved/status: completed  # done/' "$SB_WORK/requirements/PRD-$i-closed.md" ;;
      004) _pt_prd PRD-$i gone; sed -i.bak 's/^status: approved/status: superseded/' "$SB_WORK/requirements/PRD-$i-gone.md" ;;
      005) _pt_prd PRD-$i pending "pending_changes: [$p-899]" ;;
      006) _pt_prd PRD-$i open ;;
      007) _pt_prd PRD-$i openchange ;;
      008) _pt_prd PRD-$i openstory ;;
      009) _pt_prd PRD-$i declined ;;
      010) PT_BODY="$(_pt_stories F1-S1 F1-S2)"; _pt_prd PRD-$i headed ;;
      011) PT_BODY="| F1-S1 | a | P0 | x |
| F1-S2 | b | P1 | y |

$(_pt_stories F1-S1)"; _pt_prd PRD-$i tabled ;;
    esac
    unset PT_BODY
    [ "$i" = 009 ] || _pt_card done "$p-8$i" s$i "prd: PRD-$i" "stories: [PRD-$i-F1-S1]"
  done
  rm -f "$SB_WORK"/requirements/*.bak
  _pt_card todo "$p-861" more "prd: PRD-006"
  _pt_card dev_complete "$p-871" chg "changes_prd: PRD-007" "prd: n/a"
  _pt_card blocked "$p-881" lite "prd: n/a" "stories: [PRD-008-F1-S1]"
  _pt_card declined "$p-891" no "prd: PRD-009" "stories: [PRD-009-F1-S1]"
  _pt_prd PRD-012 none; _pt_card done "$p-812" s012 "prd: PRD-012"
  PT_BODY="$(_pt_stories F1-S1)

## Changes

- 2026-01-02 $p-860 Goals: a landed change"; _pt_prd PRD-013 unbuilt; unset PT_BODY
  _pt_card done "$p-813" s013 "prd: PRD-013" "stories: [PRD-013-F1-S1]"
  _pt_publish "thirteen PRDs"
  out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/check-board.sh 2>&1 )"
  line="$(printf '%s\n' "$out" | grep -F 'ready to close:')"
  n="$(printf '%s\n' "$line" | grep -c .)"
  [ "$n" = 1 ] || cf "the default report holds $n ready-to-close lines, not one: $(printf '%s' "$line" | tr '\n' '|' | cut -c1-240)"
  case "$line" in *"↳ ready to close: PRD-001 PRD-002 "*) ;; *) cf "the line does not name PRD-001 and PRD-002: ${line:-no line}" ;; esac
  for i in 003 004 005 006 007 008 009 010 011 012 013; do
    case "$line" in *"PRD-$i"*) cf "PRD-$i is called ready to close" ;; esac
  done
  case "$line" in *'prd-reading.md'*'status: completed'*) ;; *) cf "the line does not say what to do: $line" ;; esac
  # a read that fails while the trail is built drops the line, and never adds a name
  if declare -F _nr_shim_awk_for >/dev/null 2>&1; then
    _nr_shim_awk_for "$SB_TMP/shim-ready" 'pending_changes'
    out="$( PATH="$SB_TMP/shim-ready:$PATH" cb_run )"
    printf '%s\n' "$out" | grep -F 'ready to close:' >/dev/null && cf "(unread) a PRD is called ready although its pending_changes: could not be read"
  fi
  # with no front matter there is no status to read: each such PRD is named on one line and never as ready, and another document of requirements/ is not
  printf '%s\n' "$out" | grep -F 'no front matter' >/dev/null && cf "(whole) PRDs with front matter are called without"
  printf '# PRD-014\n\n#### PRD-014-F1-S1 — a story\n' > "$SB_WORK/requirements/PRD-014-bare.md"
  printf -- '<!-- a comment -->\n\n---\n\n# PRD-015\n\nOwner: the PM.\n\n## Context\n\nNote: a word.\n\n---\n' > "$SB_WORK/requirements/PRD-015-half.md"
  printf '# ADR-001\n' > "$SB_WORK/requirements/ADR-001-other.md"
  _pt_card done "$p-814" s014 "prd: PRD-014" "stories: [PRD-014-F1-S1]"
  _pt_publish "two PRDs without front matter"
  out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/check-board.sh 2>&1 )"
  case "$out" in *"⚠ no front matter: PRD-014 PRD-015 — "*) ;; *) cf "(bare) the default report does not name the two PRDs with no front matter, and them alone: $(printf '%s\n' "$out" | grep -F 'no front matter' | cut -c1-200)" ;; esac
  printf '%s\n' "$out" | grep -F 'ready to close:' | grep -F 'PRD-014' >/dev/null && cf "(bare) a PRD whose status nobody can read is called ready to close"
  [ "$(printf '%s\n' "$out" | grep '^── board-drift:')" = "$(printf '%s\n' "$v")" ] || cf "(bare) the line moved the verdict"
  # the PRDs set completed: the line is gone, so it can always be cleared
  for c in PRD-001-ready PRD-002-crlf; do sed -i.bak 's/^status: [a-z]*/status: completed/' "$SB_WORK/requirements/$c.md"; done
  rm -f "$SB_WORK"/requirements/*.bak
  _pt_publish "both completed"
  cb_run | grep -F 'ready to close:' | grep -E 'PRD-00[12] ' >/dev/null && cf "a completed PRD is still called ready"
  finish "$L"
  teardown
}
