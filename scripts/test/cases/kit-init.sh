# KIT-CLASS: MIXED — self-test harness, kit-init and creation cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/kit-init.sh — sourced by scripts/test/run.sh, never run on its own.
# kit-init.sh, the creation scripts and the role set: first mile, option parsing, minted
# cards, role enforcement. kit_init_sandbox and has_issue_template, which other families call, are in smoke.sh.
# =============================================================================

# =============================================================================
# POST-INIT, EVERY KIT-DISPOSITION: DECLARATION THE SHIPPED TREE CARRIES SURVIVES UNCHANGED
# =============================================================================
# The defect guarded: kit-init.sh's prefix substitution rewrites `KIT-` before a non-digit in
# .claude/roles, and until this case existed only KIT-CLASS: was sentinel-protected against it —
# KIT-DISPOSITION: (process/EXTRACTION.md § The KIT-DISPOSITION: marker) was not, so it became
# <PREFIX>-DISPOSITION: in every initialized project and check-board.sh's [g] silently dropped
# that member. THE EXPECTED SET IS DERIVED FROM THE SHIPPED TREE BEFORE kit-init.sh RUNS: deriving
# it from the post-init sandbox is exactly the blind spot that hid the defect (a rewritten key
# would simply not be found, and the case would report nothing to check).
case_kit_init_disposition_markers_intact() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: KIT-DISPOSITION markers survive the stamp" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: KIT-DISPOSITION markers survive the stamp" "$ISSUE_TEMPLATE_ABSENT"; return; fi

  # THE EXPECTED SET — from the SHIPPED tree's .claude/roles + .claude/templates, before anything
  # runs. One line per declaring file: its path relative to .claude/, and the exact declaration
  # text (so a rewritten KEY, not just a rewritten file list, is caught).
  local expected="" d f rel line
  for d in "$REAL_REPO_ROOT/.claude/roles" "$REAL_REPO_ROOT/.claude/templates"; do
    [ -d "$d" ] || continue
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      while IFS= read -r line; do
        [ -n "$line" ] || continue
        rel="${f#"$REAL_REPO_ROOT"/}"
        expected="${expected}${rel}|${line}
"
      done < <(grep -oE 'KIT-DISPOSITION:.*' "$f" 2>/dev/null)
    done < <(find "$d" -type f -name '*.md' | sort)
  done
  if [ -z "$expected" ] && _delete_if_unused_members_all_removed .claude/roles/ .claude/templates/; then
    # Every declaring member under .claude/roles and .claude/templates is a DELETE-IF-UNUSED one, and a project removed them.
    skp_lived "kit-init: KIT-DISPOSITION markers survive the stamp" "$(_first_delete_if_unused_member) and every other DELETE-IF-UNUSED role and template was removed from this project, so no declaration under .claude/roles or .claude/templates is left to survive the stamp"; return
  fi
  [ -n "$expected" ] \
    || { cf "the shipped tree carries NO KIT-DISPOSITION: declaration under .claude/roles or .claude/templates — the assertion below would have no operand and pass on an empty set"; finish "kit-init: KIT-DISPOSITION markers survive the stamp"; return; }

  kit_init_sandbox
  publish_sandbox

  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "kit-init exited $rc: $out"; finish "kit-init: KIT-DISPOSITION markers survive the stamp"; teardown; return; }

  # EVERY expected declaration — unchanged, at the same relative path, in the sandbox.
  local got
  while IFS='|' read -r rel line; do
    [ -n "$rel" ] || continue
    got="$(grep -F "$line" "$SB_WORK/$rel" 2>/dev/null || true)"
    [ -n "$got" ] \
      || cf "$rel: the shipped declaration '$line' did NOT survive kit-init.sh unchanged (file missing, line missing, or the key/value was rewritten — e.g. to 'SBX-DISPOSITION:')"
  done <<EOF
$expected
EOF

  # DIRECTION 2, same shape as the KIT-CLASS case above: no <PREFIX>-DISPOSITION variant anywhere.
  local rewritten; rewritten="$(grep -rn 'SBX-DISPOSITION' "$SB_WORK/.claude" 2>/dev/null || true)"
  [ -z "$rewritten" ] \
    || cf "the prefix substitution rewrote the KIT-DISPOSITION: marker's KEY:
$(printf '%s' "$rewritten" | sed 's/^/      /')"

  finish "kit-init: every shipped KIT-DISPOSITION: declaration survives unchanged (expected set derived from the shipped tree BEFORE init, not after)"
  teardown
}

# =============================================================================
# POST-INIT, THE PRD TEMPLATE'S KIT-MODULES SLOT LINE SURVIVES THE PREFIX STAMP
# =============================================================================
# The slot line is a marker key the mint and the marker-block library match by its shipped
# spelling. `KIT-` before a non-digit is rewritten to the prefix in .claude/templates, so an
# unprotected key becomes <PREFIX>-MODULES: in every initialized project: the mint then leaves the
# line in every PRD and a slot fragment has nowhere to go. The harness's own sandboxes neutralize
# the prefix back to KIT, so only a case that runs kit-init and reads the template afterwards sees it.
# THE EXPECTED COUNT IS HARD-CODED: one slot line, in and out.
case_kit_init_prefix_stamp_keeps_the_prd_template_slot_line() {
  cf_reset
  local L="kit-init: PRD.template.md's KIT-MODULES slot line survives the prefix stamp — exactly one before and after, no <PREFIX>-MODULES variant"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local real="$REAL_REPO_ROOT/.claude/templates/PRD.template.md"
  if [ ! -f "$real" ]; then skp "$L" ".claude/templates/PRD.template.md absent"; return; fi
  local before; before="$(grep -c '^<!-- KIT-MODULES:story-fields' "$real" 2>/dev/null || true)"
  if [ "$before" != 1 ]; then
    local why; why="$(_tree_has_lived)"
    if [ -n "$why" ]; then
      skp_lived "$L" "PRD.template.md carries $before story-fields slot line(s) in this tree ($why), not the one it ships with"; return
    fi
    cf "(control) the shipped PRD.template.md carries $before story-fields slot line(s), not one — the premise of the comparison below"; finish "$L"; return
  fi
  kit_init_sandbox
  publish_sandbox
  local tpl="$SB_WORK/.claude/templates/PRD.template.md" after
  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "kit-init exited $rc: $out"; finish "$L"; teardown; return; }
  after="$(grep -c '^<!-- KIT-MODULES:story-fields' "$tpl" 2>/dev/null || true)"
  [ "$after" = 1 ] || cf "PRD.template.md carries $after '<!-- KIT-MODULES:story-fields' line(s) after kit-init, not one: $(grep -n 'MODULES' "$tpl" | cut -c1-120 | tr '\n' '|')"
  grep -rn 'SBX-MODULES' "$SB_WORK/.claude" >/dev/null 2>&1 \
    && cf "the prefix substitution rewrote the KIT-MODULES: marker's KEY to SBX-MODULES: $(grep -rn 'SBX-MODULES' "$SB_WORK/.claude" | head -2 | cut -c1-140 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# POST-INIT, EVERY SHIPPED FILE NAME OF THE SHAPE KIT-<WORD>.md SURVIVES THE PREFIX STAMP
# =============================================================================
# A role doc names process/KIT-FEEDBACK.md; the prefix substitution matches `KIT-` before any
# non-digit, so unprotected it names a file <PREFIX>-FEEDBACK.md that does not exist, and the
# census (which excludes the same protected list) reads zero. THE EXPECTED SET IS DERIVED FROM
# THE SHIPPED TREE BEFORE kit-init.sh RUNS: derived afterwards, a rewritten name is simply not
# found and the case has nothing to check.
case_kit_init_prefix_stamp_keeps_shipped_file_names() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: shipped KIT-<WORD>.md file names survive the stamp" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: shipped KIT-<WORD>.md file names survive the stamp" "$ISSUE_TEMPLATE_ABSENT"; return; fi

  local expected="" d f rel tok
  for d in "$REAL_REPO_ROOT/.claude/roles" "$REAL_REPO_ROOT/.claude/templates"; do
    [ -d "$d" ] || continue
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      rel="${f#"$REAL_REPO_ROOT"/}"
      while IFS= read -r tok; do
        [ -n "$tok" ] || continue
        expected="${expected}${rel}|${tok}
"
      done < <(grep -oE 'KIT-[A-Z]+\.md' "$f" 2>/dev/null | sort -u)
    done < <(find "$d" -type f -name '*.md' | sort)
  done
  [ -n "$expected" ] \
    || { cf "the shipped tree names NO KIT-<WORD>.md file under .claude/roles or .claude/templates — the assertion below would have no operand and pass on an empty set"; finish "kit-init: shipped KIT-<WORD>.md file names survive the stamp"; return; }

  kit_init_sandbox
  publish_sandbox

  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "kit-init exited $rc: $out"; finish "kit-init: shipped KIT-<WORD>.md file names survive the stamp"; teardown; return; }

  while IFS='|' read -r rel tok; do
    [ -n "$rel" ] || continue
    grep -qF -- "$tok" "$SB_WORK/$rel" 2>/dev/null \
      || cf "$rel: the shipped file name '$tok' did NOT survive kit-init.sh (it now reads '$(grep -oE "SBX-${tok#KIT-}" "$SB_WORK/$rel" 2>/dev/null | head -1)')"
  done <<EOF
$expected
EOF

  finish "kit-init: every shipped KIT-<WORD>.md file name under .claude/{roles,templates} survives the prefix stamp (expected set derived from the shipped tree BEFORE init)"
  teardown
}

# =============================================================================
# A MINTED CARD IS UNMARKED, AND ITS FILL INSTRUCTION SURVIVES THE STRIP
# =============================================================================
# A minted card's class is PROJECT, so it loses the template's KIT-CLASS marker
# (process/EXTRACTION.md § The marker and graduation). The second direction matters more: the
# marker block also carries the FILL instruction (never leave an angle bracket in a live card),
# stated nowhere else, so a strip that deleted it would pass a marker-only check.
# Anchored at line start (`^<!-- KIT-CLASS:`): the replacement head talks about classification.
case_minted_card_is_unmarked() {
  cf_reset
  # kit_init_sandbox, not make_sandbox: a bare sandbox has no .claude/templates/, so every
  # creation script exits 1 and the case fails on setup while looking like a finding.
  if ! has_kit_init; then
    skp "minted card: no travel marker, fill instruction kept" "scripts/kit-init.sh absent"; return
  fi
  if ! has_issue_template; then skp "minted card: no travel marker, fill instruction kept" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox

  local out rc card id="$SB_PREFIX-701"
  out="$(cd "$SB_WORK" && ./scripts/new-issue.sh unmarked-probe --id "$id" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "new-issue.sh exited $rc minting $id: $out"; finish "minted card: no travel marker, fill instruction kept"; teardown; return; }
  card="$SB_WORK/progress/todo/$id-unmarked-probe.md"
  [ -f "$card" ] || { cf "new-issue.sh did not create progress/todo/$id-unmarked-probe.md: $out"; finish "minted card: no travel marker, fill instruction kept"; teardown; return; }

  # (1) THE CLASSIFICATION IS GONE.
  ! grep -qE '^<!-- KIT-CLASS:' "$card" \
    || cf "the minted card still opens with a KIT-CLASS: marker — it is a live card, not a template, and its class became PROJECT at mint"

  # (2) THE STILL-IN-FORCE INSTRUCTION SURVIVED. This is the half a blind strip breaks.
  grep -qi 'never leave one in a live card' "$card" \
    || cf "the minted card lost the fill instruction that came with the marker block — a blind strip took the guidance with the classification, and no other file in the kit states it"

  # (3) THE CARD DECLARES ITS OWN UNMARKED-NESS, so a bare absence is not mistaken for an oversight.
  grep -qi 'no travel-classification marker' "$card" \
    || cf "the minted card does not say its lack of a marker is deliberate — an absence nobody declared reads as a file somebody forgot"

  # (4) THE TEMPLATE IS UNTOUCHED. The strip must not reach back into the thing that travels.
  grep -qE '^<!-- KIT-CLASS:' "$SB_WORK/.claude/templates/ISSUE.template.md" \
    || cf "the template LOST its own marker — a template travels and must keep it; the strip reached the wrong file"

  # (5) EVERY MINTING SCRIPT CALLS AND SOURCES THE RE-HEAD. Zero found must not read as clean.
  local mfound=0 msh
  for msh in new-issue.sh new-bug.sh new-prd.sh new-refactor.sh subtask.sh; do
    [ -f "$SB_WORK/scripts/$msh" ] || continue
    mfound=$(( mfound + 1 ))
    grep -q 'kit_rehead_card' "$SB_WORK/scripts/$msh" \
      || cf "scripts/$msh does not re-head the card it mints — its cards will open by calling themselves templates"
    # NON-COMMENT LINES ONLY: every one of these scripts mentions the library in a comment, so a
    # bare grep passes on a script whose sourcing was deleted.
    awk '!/^[[:space:]]*#/ && /card-head\.sh/ { found=1 } END { exit !found }' "$SB_WORK/scripts/$msh" \
      || cf "scripts/$msh calls kit_rehead_card and never SOURCES scripts/lib/card-head.sh (a comment mentioning it does not count) — it would fail at mint time with 'command not found', after the card is already written"
  done
  [ "$mfound" -ge 5 ] || { _member_removed scripts/new-refactor.sh && [ "$mfound" -ge 4 ]; } \
    || cf "the extractor found only $mfound minting script(s) — expected at least 5 (4 where new-refactor.sh was removed). A count this low means the list stopped matching the tree, NOT that the tree is clean."

  finish "minted card: no travel marker, fill instruction kept, template untouched ($mfound minting script(s) checked)"
  teardown
}

# =============================================================================
# CASE — a day-one first commit made by hand, untagged
#
# Every other sandbox commit carries a role prefix, so arm (e) never fires and kit-init always
# takes its clean branch. A first commit made by hand with hooks unwired may carry no role tag
# (`git commit -m 'init'`); this case reproduces that. Do not use publish_sandbox here: its prefixed
# subject is what masks this path everywhere else.
# =============================================================================
case_kit_init_survives_an_untagged_first_commit_made_by_hand() {
  cf_reset
  if ! has_kit_init; then
    skp "kit-init: an untagged first commit made by hand" "scripts/kit-init.sh absent"; return
  fi
  if ! has_issue_template; then skp "kit-init: an untagged first commit made by hand" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox

  # SEED THE ROOT DOCUMENTS, as a real day-one tree has them: arm [g] reports only when it finds
  # them, and without its advisory lines this case cannot fail.
  seed_scaffolding_tree

  # An untagged first commit made by hand: unprefixed subject, hooks unwired. The remote is added here
  # because kit-init refuses outright without an origin, a refusal about the fixture.
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m 'init' >/dev/null 2>&1
  git -C "$SB_WORK" remote add origin "$SB_ORIGIN" >/dev/null 2>&1
  git -C "$SB_WORK" push -q -u origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
  # ASSERT THE FIXTURE REACHED THE STATE THE CASE IS ABOUT, or a preflight refusal
  # about a missing remote reads exactly like the regression this case exists for.
  git -C "$SB_WORK" remote get-url origin >/dev/null 2>&1 \
    || _fixture_die "case_kit_init_survives_an_untagged_first_commit_made_by_hand: no origin remote in the sandbox — kit-init would refuse at preflight and the case would blame the commit subject."
  # Arm [g] reporting cannot be asserted yet: it reports only once the stamp receipt exists,
  # and this run writes it. It is checked after the run, in (c).
  # ASSERT THE PREMISE. If the subject were prefixed after all, arm (e) never fires,
  # the verdict stays clean and this case passes while exercising nothing.
  git -C "$SB_WORK" log -1 --format='%s' | grep -E '^\[' >/dev/null \
    && _fixture_die "case_kit_init_survives_an_untagged_first_commit_made_by_hand: the first commit's subject IS role-prefixed, so arm (e) cannot fire and this case has no premise."

  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?

  # (a) THE REGRESSION: an unprefixed first commit must not fail the install.
  [ "$rc" -eq 0 ] \
    || cf "kit-init FAILED (rc=$rc) on an untagged first commit: $out"
  printf '%s\n' "$out" | grep 'kit-init COMPLETE and PROVEN' >/dev/null \
    || cf "no COMPLETE-and-PROVEN line on an untagged first commit made by hand: $out"

  # (b) Key on the FAILURE marker, not on [g]'s advisories: a healthy run prints those under a
  #     "for context" heading, so matching them would fire on correct output.
  printf '%s\n' "$out" | grep '✗ check-board.sh reported drift' >/dev/null \
    && cf "kit-init's self-check failed its board arm on a correct day-one tree: $out"
  printf '%s\n' "$out" | grep '✓ check-board.sh' >/dev/null \
    || cf "the self-check's board arm did not report a result at all — it was skipped or renamed: $out"

  # (c) THE PREMISE, CHECKED WHERE IT CAN BE TRUE: [g] reports on the post-init tree, read from
  #     check-board directly rather than kit-init's rendering. Without it, a tree producing no
  #     advisories passes (a) and (b) while exercising nothing.
  CB_OUT="$(cb_run)"   # capture, then test — cb_run grows with the board
  printf '%s\n' "$CB_OUT" | _cb_g_section | grep -i 'still scaffolding' >/dev/null \
    || cf "arm [g] reports no advisory on the post-init tree, so the failure mode this case exists for was never reachable and its green means nothing"

  finish "kit-init: an untagged first commit does not fail the install, the board arm is not what fails, and arm [g] WAS reporting while it ran"
  teardown
}

# =============================================================================
# CASE — kit-init REFUSES while shipped kit paths are on disk but untracked
#
# After an `--allow-empty` first commit from an unzip, kit-init would commit only its own
# allow-list and report COMPLETE with the rest of the kit untracked. The preflight refuses that
# state, reading process/KIT-MANIFEST. Refused and allowed states both, because a refusal tested
# only where it fires is half a test:
#   (a) an empty first commit, the kit on disk      ⇒ refused, NOTHING written
#   (b) the kit committed as unzipped               ⇒ no such refusal; COMPLETE
#   (c) a shipped file deleted before that commit   ⇒ no such refusal; COMPLETE
#       (deletion is the adopter's decision: the check is "on disk and not tracked")
#   (d) the kit committed, but a shipped file IGNORED ⇒ refused, naming it as IGNORED
#       (a global core.excludesFile is the usual real cause; .git/info/exclude stands in)
#   (e) the kit committed, .claude/ IGNORED        ⇒ refused BEFORE stamping, naming .claude
#       (its files are tracked with -f, so (d) passes, but `git add -A -- .claude` still fails;
#        stamping first leaves a half-initialized tree with no resume path)
# make_sandbox copies no process/, so the manifest is copied in and asserted: without it the
# check SKIPS and (a) fails for the wrong reason.
# =============================================================================
case_kit_init_refuses_an_uncommitted_kit() {
  cf_reset
  local T="kit-init: refuses, writing nothing, while shipped kit paths are on disk but not committed"
  if ! has_kit_init; then skp "$T" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$T" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/process/KIT-MANIFEST" ]; then skp "$T" "process/KIT-MANIFEST absent from this tree"; return; fi
  local state out rc head0 hp0
  for state in empty committed deleted ignored claude-ignored; do
    kit_init_sandbox
    mkdir -p "$SB_WORK/process"
    # The real manifest, less the role-document and template rows whose sandbox copy is not byte for byte as shipped: kit-init's
    # census holds those rows to the file, and an adopted tree's role documents are the project's own filled ones, so a row for
    # them would make a correct kit-init report a change it did not make.
    : > "$SB_WORK/process/KIT-MANIFEST"
    while IFS= read -r _ln; do
      _cp="$(printf '%s\n' "$_ln" | awk -F'  ' 'NF>=2 && $1 !~ /^#/ {print $2}')"
      case "$_cp" in
        .claude/roles/*.md|.claude/templates/*.md)
          [ -f "$SB_WORK/$_cp" ] && [ "$(_old_sha "$SB_WORK/$_cp")" = "${_ln%%  *}" ] || continue ;;
      esac
      printf '%s\n' "$_ln" >> "$SB_WORK/process/KIT-MANIFEST"
    done < "$REAL_REPO_ROOT/process/KIT-MANIFEST"
    # PREMISE: the manifest names setup.sh and the sandbox holds it, else (a) and (c) have no
    # subject. Drained, not read by an early-exiting reader (run.sh's PIPEFAIL RULE).
    awk -F'  ' '!/^#/ && NF>=2 {print $2}' "$SB_WORK/process/KIT-MANIFEST" | grep -x 'setup.sh' >/dev/null \
      && [ -f "$SB_WORK/setup.sh" ] \
      || _fixture_die "case_kit_init_refuses_an_uncommitted_kit: the manifest does not name setup.sh, or the sandbox does not hold it — states (a) and (c) would have no subject."
    case "$state" in
      empty)     sbcommit -q --allow-empty -m 'init' >/dev/null 2>&1 ;;
      committed) git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m 'init' >/dev/null 2>&1 ;;
      deleted)   rm -f "$SB_WORK/setup.sh"
                 git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m 'init' >/dev/null 2>&1 ;;
      ignored)   printf 'setup.sh\n' >> "$SB_WORK/.git/info/exclude"
                 git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -q -m 'init' >/dev/null 2>&1
                 git -C "$SB_WORK" ls-files --error-unmatch setup.sh >/dev/null 2>&1 \
                   && _fixture_die "case_kit_init_refuses_an_uncommitted_kit (ignored): setup.sh was committed although excluded — state (d) has no subject." ;;
      claude-ignored)
                 printf '.claude/\n' >> "$SB_WORK/.git/info/exclude"
                 git -C "$SB_WORK" add -A >/dev/null 2>&1; git -C "$SB_WORK" add -f .claude >/dev/null 2>&1
                 sbcommit -q -m 'init' >/dev/null 2>&1
                 { git -C "$SB_WORK" check-ignore --no-index -q .claude \
                   && [ -n "$(git -C "$SB_WORK" ls-files .claude)" ]; } \
                   || _fixture_die "case_kit_init_refuses_an_uncommitted_kit (claude-ignored): .claude is not both ignored and committed — state (e) has no subject." ;;
    esac
    git -C "$SB_WORK" remote add origin "$SB_ORIGIN" >/dev/null 2>&1
    git -C "$SB_WORK" push -q -u origin "$SB_TRUNK" >/dev/null 2>&1
    git -C "$SB_WORK" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
    git -C "$SB_WORK" rev-parse --verify --quiet "refs/remotes/origin/$SB_TRUNK" >/dev/null \
      || _fixture_die "case_kit_init_refuses_an_uncommitted_kit ($state): the trunk was not published — kit-init would refuse on the remote, and the case would blame the kit check."
    head0="$(git -C "$SB_WORK" rev-parse HEAD)"
    hp0="$(git -C "$SB_WORK" config core.hooksPath || true)"   # make_sandbox sets its own; compare, do not assume empty
    out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
    case "$state" in
      claude-ignored)
        [ "$rc" -ne 0 ] \
          || cf "(e) kit-init did not refuse with .claude/ ignored (rc=0): $out"
        printf '%s\n' "$out" | grep 'kit-init commits are IGNORED: .claude' >/dev/null \
          || cf "(e) the refusal did not name .claude as an ignored path kit-init commits: $out"
        grep -q 'Stamped by scripts/kit-init.sh' "$SB_WORK/scripts/config.sh" 2>/dev/null \
          && cf "(e) config.sh was STAMPED — kit-init wrote before it refused (the half-initialized state)"
        [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] \
          || cf "(e) HEAD moved — the refusal wrote a commit" ;;
      ignored)
        [ "$rc" -ne 0 ] \
          || cf "(d) kit-init did not refuse a committed kit with a shipped file IGNORED and uncommitted (rc=0): $out"
        printf '%s\n' "$out" | grep 'IGNORED (setup.sh' >/dev/null \
          || cf "(d) the refusal did not name setup.sh as IGNORED: $out"
        [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] \
          || cf "(d) HEAD moved — the refusal wrote a commit" ;;
      empty)
        [ "$rc" -ne 0 ] \
          || cf "(a) kit-init did not refuse an empty first commit with the kit on disk and untracked (rc=0): $out"
        printf '%s\n' "$out" | grep 'shipped kit path(s) are on disk but NOT COMMITTED' >/dev/null \
          || cf "(a) the refusal did not name the uncommitted kit — it refused for some other reason, or not at all: $out"
        printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null \
          || cf "(a) the refusal did not say NOTHING WAS WRITTEN: $out"
        [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head0" ] \
          || cf "(a) HEAD moved — the refusal wrote a commit"
        [ "$(git -C "$SB_WORK" config core.hooksPath || true)" = "$hp0" ] \
          || cf "(a) core.hooksPath changed — the refusal wired the hooks" ;;
      committed|deleted)
        printf '%s\n' "$out" | grep 'NOT COMMITTED' >/dev/null \
          && cf "($state) the untracked-kit refusal fired on a tree whose kit IS committed: $out"
        printf '%s\n' "$out" | grep 'kit-init COMPLETE and PROVEN' >/dev/null \
          || cf "($state) no COMPLETE-and-PROVEN line: $out" ;;
    esac
    teardown
  done
  finish "$T — (a) an empty first commit is refused and nothing is written; (b) the kit committed as unzipped and (c) a shipped file deleted before that commit both proceed to COMPLETE; (d) a shipped file IGNORED and so never committed is refused, named as ignored; (e) .claude/ ignored though committed is refused before anything is stamped"
}

# =============================================================================
# CASE — a REAL board finding must still fail the self-check, naming itself
#
# The control for the widened day-one filter: without it, "tolerate more" is indistinguishable
# from "check nothing".
#
# The duplicate is planted under filenames the lived-probe glob (progress/*/*-[0-9]*.md) does
# not match: ordinary cards make kit-init refuse as ALREADY-LIVED before the self-check runs,
# which would pass the non-zero assertion for the wrong reason. The finding prints below its
# section header, which is what the arm's contract promises to report.
# =============================================================================
case_kit_init_still_fails_on_a_real_finding() {
  cf_reset
  if ! has_kit_init; then
    skp "kit-init: a real board finding still fails the self-check" "scripts/kit-init.sh absent"; return
  fi
  if ! has_issue_template; then skp "kit-init: a real board finding still fails the self-check" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox

  local dup="$SB_PREFIX-100" f
  for f in "progress/todo/dupe-one.md" "progress/done/dupe-two.md"; do
    printf -- '---\nid: %s\ntype: chore\nstatus: %s\ntitle: "duplicate plant"\npr: null\n---\n\n## Activity\n' \
      "$dup" "$(basename "$(dirname "$f")")" > "$SB_WORK/$f"
  done
  # Both halves of the premise: the collision is real, and the plant does not trip the
  # already-lived refusal, which would test the refusal and not the self-check.
  [ "$(find "$SB_WORK/progress" -type f -name '*-[0-9]*.md' 2>/dev/null | wc -l | tr -d ' ')" -eq 0 ] \
    || _fixture_die "case_kit_init_still_fails_on_a_real_finding: the planted files match kit-init's ALREADY-LIVED glob, so it would refuse before the self-check and this case would pass for the wrong reason."
  publish_sandbox

  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  printf '%s\n' "$out" | grep 'already lived' >/dev/null \
    && _fixture_die "case_kit_init_still_fails_on_a_real_finding: kit-init took the ALREADY-LIVED refusal, so nothing here exercised the self-check."
  [ "$rc" -ne 0 ] \
    || cf "kit-init PASSED with a duplicate id on the board — the self-check tolerates a real finding: $out"
  printf '%s\n' "$out" | grep -i 'duplicate' >/dev/null \
    || cf "kit-init failed but did not NAME the finding that caused it: $out"

  finish "kit-init: a real board finding still fails the self-check, and the failure names that finding"
  teardown
}

# THE ISSUE-TEMPLATE CAPABILITY PROBE — one authoring site for the path and the skip reason.
# `.claude/` ONLY; do not widen it to the dual spelling. kit_init_sandbox copies
# `.claude/templates` from a BUILT kit, so an unbuilt `_claude/` tree is not these cases'
# operand. Sites that read whichever spelling exists read the shipped tree in place (run.sh's
# header says why that is only a convenience).

# THE HAT-FILE PATH, derived from the one lib that defines it. An empty derivation is refused by
# every caller, because an empty path would make a grep match every line and pass on nothing.
_role_rel() {   # -> KIT_HAT_FILE_REL as lib/hat-file.sh declares it, or empty if it cannot be read
  sed -n 's/^KIT_HAT_FILE_REL="\(.*\)"$/\1/p' "$REAL_SCRIPTS/lib/hat-file.sh" 2>/dev/null
}

# THE OLD-LITERAL SCAN, over the kit's own files only. Operand: the shipped sha256 in process/KIT-MANIFEST.
# A path whose bytes still equal it is the kit's copy and is judged; a path that differs is the project's,
# whether it appended to a seeded document or kit-init stamped a template, and is not. The class column
# cannot decide this: the seeded progress log is marked KIT. Sets _OLD_HITS to the paths that carry the
# literal, space-led, and _OLD_N_MAN (rows read) and _OLD_N_JUDGED (rows judged); called without a subshell. With no sha256 tool every
# path is judged, because nothing can tell edited from shipped.
_OLD_N_MAN=0; _OLD_N_JUDGED=0; _OLD_HITS=""
_old_literal_hits() {   # <tree root> <literal>
  local root="$1" lit="$2" h mrel f got out=""
  _OLD_N_MAN=0; _OLD_N_JUDGED=0
  while IFS=' ' read -r h mrel; do
    [ -n "$mrel" ] || continue
    _OLD_N_MAN=$((_OLD_N_MAN+1))
    f="$root/$mrel"
    [ -f "$f" ] || continue
    case "$f" in */KIT-RELEASE-NOTES.md|*/KIT-RELEASE-HISTORY.md) continue ;; esac
    got="$(_old_sha "$f")"
    [ -z "$got" ] || [ "$got" = "$h" ] || continue
    _OLD_N_JUDGED=$((_OLD_N_JUDGED+1))
    grep -F -- "$lit" "$f" >/dev/null 2>&1 && out="$out $mrel"
  done <<EOF_MAN
$(awk '!/^#/ && NF >= 2 { print $1 " " $2 }' "$root/process/KIT-MANIFEST")
EOF_MAN
  _OLD_HITS="$out"
}
# Known-correct rows on a fabricated tree, so the narrowed scan is shown to still fail on a real finding and
# to pass on a project's own words. Skipped where there is no sha256 tool (the scan then judges everything).
_old_literal_ablation() {   # <literal>
  local lit="$1" t f r1 r2 r3
  [ -n "$(_old_sha /dev/null)" ] || return 0
  t="$(mktemp -d "${TMPDIR:-/tmp}/oldlit.XXXXXX")" || _fixture_die "_old_literal_ablation: no scratch directory"
  mkdir -p "$t/process" "$t/scripts"
  printf 'clean\n' > "$t/scripts/clean.sh"
  printf 'write %s\n' "$lit" > "$t/scripts/planted.sh"
  printf '## Log\nfirst\n' > "$t/progress.md"
  _old_write_manifest "$t"
  _old_literal_hits "$t" "$lit"; r1="$_OLD_HITS"                  # a kit file as shipped, carrying the literal
  printf 'the retired path was %s\n' "$lit" >> "$t/progress.md"
  _old_literal_hits "$t" "$lit"; r2="$_OLD_HITS"                  # the project appended it to its own log
  _old_write_manifest "$t"
  _old_literal_hits "$t" "$lit"; r3="$_OLD_HITS"                  # the same document, still as shipped
  rm -rf "$t"
  case " $r1 " in *" scripts/planted.sh "*) : ;; *) cf "(ablation) the literal planted in a file still as shipped was not found: '$r1'" ;; esac
  case " $r1 " in *" scripts/clean.sh "*) cf "(ablation) a clean shipped file was flagged: '$r1'" ;; esac
  case " $r2 " in *" progress.md "*) cf "(ablation) a project's own log quoting the literal was flagged: '$r2'" ;; esac
  case " $r2 " in *" scripts/planted.sh "*) : ;; *) cf "(ablation) with the log edited the planted shipped file was no longer found: '$r2'" ;; esac
  case " $r3 " in *" progress.md "*) : ;; *) cf "(ablation) a shipped document carrying the literal was not found: '$r3'" ;; esac
}
_old_write_manifest() {   # <fabricated root> — one row per file in it, as the build writes them
  local t="$1" f
  : > "$t/process/KIT-MANIFEST"
  for f in scripts/clean.sh scripts/planted.sh progress.md; do
    printf '%s  %s  KIT\n' "$(_old_sha "$t/$f")" "$f" >> "$t/process/KIT-MANIFEST"
  done
}

# =============================================================================
# CASE — THE HAT FILE LIVES OUTSIDE `.claude/`, IN ONE PLACE.
# The harness refuses a session's write under `.claude/` in every mode but bypass, so a hat file
# there can never be declared by an unattended session. The path is defined once
# (lib/hat-file.sh); the gate reads it, the SessionStart hook clears it, the shipped ignore file
# carries it, and the old harness-directory literal appears in no shipped file.
# =============================================================================
case_hat_file_lives_outside_the_harness_directory() {
  cf_reset
  local rel; rel="$(_role_rel)"
  [ -n "$rel" ] || cf "(control) scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL on its own line"
  # The old literal is assembled so this file does not itself contain it.
  local old=".claude""/session-role" f hits="" lits=""
  case "$rel" in .claude/*) cf "the hat file's path '$rel' is inside the harness directory the harness protects" ;; esac
  # The old literal's population is the kit's own files among those the shipped manifest lists, less the
  # release notes and their history (which say what moved): the role docs, skills, templates and the stub
  # are where an instruction to write the hat file lives. A project's own words about the move are not.
  _old_literal_hits "$REAL_REPO_ROOT" "$old"; hits="$_OLD_HITS"
  local ours; ours="$(_kit_text_paths)"
  [ "$_OLD_N_MAN" -gt 0 ] || cf "(control) no path was read from process/KIT-MANIFEST, so the old-literal scan covered nothing"
  [ "$_OLD_N_JUDGED" -gt 0 ] || cf "(control) every manifest path was set aside as the project's own, so the old-literal scan judged nothing"
  # The new literal: in the lib (the definition) and the shipped ignore file, and in no other code. The
  # population is the scripts and the ignore file.
  for f in "$REAL_SCRIPTS"/*.sh "$REAL_SCRIPTS"/lib/*.sh "$REAL_SCRIPTS"/hooks/* "$REAL_SCRIPTS"/githooks/* \
           "$REAL_REPO_ROOT/.gitignore" "$REAL_REPO_ROOT"/process/*.md "$REAL_REPO_ROOT"/process/contracts/*.md; do
    [ -f "$f" ] || continue
    case "$f" in */scripts/*.sh) grep -Fx "${f#"$REAL_REPO_ROOT"/}" <<< "$ours" >/dev/null || continue ;; esac
    case "$f" in */KIT-RELEASE-NOTES.md|*/KIT-RELEASE-HISTORY.md) continue ;; esac
    [ -z "$rel" ] || ! grep -F -- "$rel" "$f" >/dev/null 2>&1 || case "$f" in *.md) : ;; *) lits="$lits ${f#"$REAL_REPO_ROOT"/}" ;; esac
  done
  [ -z "$hits" ] || cf "the old harness-directory hat-file literal survives in:$hits"
  _old_literal_ablation "$old"
  [ -z "$rel" ] || case " $lits " in *" scripts/lib/hat-file.sh "*) : ;; *) cf "(control) the lib that defines the path does not contain it: $lits" ;; esac
  [ -z "$rel" ] || case " $lits " in *" .gitignore "*) : ;; *) cf "the shipped .gitignore does not ignore $rel" ;; esac
  local extra="${lits# }"; extra="${extra//scripts\/lib\/hat-file.sh/}"; extra="${extra//.gitignore/}"; extra="${extra// /}"
  [ -z "$extra" ] || cf "a second literal of the hat file's path is in shipped code: $lits"

  make_sandbox
  sandbox_hat_clear
  local hook="$SB_WORK/scripts/hooks/require-role.sh" ss="$SB_WORK/scripts/hooks/session-start.sh" out rc payload
  payload="{\"tool_input\":{\"file_path\":\"$SB_WORK/notes.txt\"},\"cwd\":\"$SB_WORK\"}"
  # No declaration: refused, and the refusal names the new path.
  out="$(printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$hook" 2>&1)"; rc=$?
  [ "$rc" -eq 2 ] || cf "with no hat declared the gate exited $rc, want 2: $out"
  case "$out" in *"write $rel with"*) : ;; *) cf "the refusal does not tell the session to write $rel: $out" ;; esac
  # A declaration at the old location does not satisfy the gate.
  mkdir -p "$SB_WORK/.claude"; printf 'Dev\n' > "$SB_WORK/$old"
  printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$hook" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] || cf "a declaration at the old harness-directory path satisfied the gate (exit $rc)"
  # The bootstrap: writing the hat file itself is allowed with no hat, and then the declaration unlocks the gate.
  printf '%s' "{\"tool_input\":{\"file_path\":\"$SB_WORK/$rel\"},\"cwd\":\"$SB_WORK\"}" \
    | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$hook" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || cf "writing the hat file with no hat declared exited $rc, want 0 (bootstrap)"
  mkdir -p "$SB_WORK/$(dirname "$rel")"; printf 'Dev T-001\n' > "$SB_WORK/$rel"
  printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$hook" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || cf "with $rel present the gate exited $rc, want 0"
  # The SessionStart hook clears it.
  CLAUDE_PROJECT_DIR="$SB_WORK" bash "$ss" >/dev/null 2>&1
  [ ! -e "$SB_WORK/$rel" ] || cf "the SessionStart hook left $rel in place"
  # Without the lib the gate cannot know the path: it blocks, naming the restore.
  rm -f "$SB_WORK/scripts/lib/hat-file.sh"
  out="$(printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$hook" 2>&1)"; rc=$?
  [ "$rc" -eq 2 ] || cf "with scripts/lib/hat-file.sh gone the gate exited $rc, want 2 (a gate that allows on doubt reads as armed)"
  case "$out" in *"git checkout "*"-- scripts/lib/hat-file.sh"*) : ;; *) cf "the lib-missing refusal names no restore: $out" ;; esac

  finish "the hat file lives outside .claude/ ($rel), is defined once in lib/hat-file.sh, is read by the gate and cleared by SessionStart, and the old literal is in no file the kit owns (a path edited since it shipped is the project's and is not judged; the scan is shown on a fabricated tree to flag a shipped file and spare an edited log)"
  teardown
}

# =============================================================================
# CASE — kit-init.sh end to end, against a NON-shipped prefix.
# The script's own self-check is its primary proof; this keeps it from ROTTING.
# =============================================================================
case_kit_init_happy() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: end-to-end init + self-check" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: end-to-end init + self-check" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  # THE CENSUS'S OPERAND: a manifest holding the rows of the role documents and templates this sandbox carries byte for byte
  # as shipped (a sandbox copy the neutralizer changed has no row to be held to). Without it the self-check says "not counted"
  # and a stamp that crept back into a role document would pass.
  local cm="$SB_WORK/process/KIT-MANIFEST" cn=0 ch cpath crest
  if [ -f "$REAL_REPO_ROOT/process/KIT-MANIFEST" ]; then
    mkdir -p "$SB_WORK/process"; : > "$cm"
    while IFS='  ' read -r ch cpath crest; do
      case "$cpath" in .claude/roles/*.md|.claude/templates/*.md) ;; *) continue ;; esac
      [ -f "$SB_WORK/$cpath" ] && [ "$(_old_sha "$SB_WORK/$cpath")" = "$ch" ] || continue
      printf '%s  %s  %s\n' "$ch" "$cpath" "$crest" >> "$cm"; cn=$((cn + 1))
    done < <(grep -v '^#' "$REAL_REPO_ROOT/process/KIT-MANIFEST" 2>/dev/null)
  fi
  publish_sandbox

  local out rc
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc: $out"
  printf '%s\n' "$out" | grep 'kit-init COMPLETE and PROVEN' >/dev/null || cf "no COMPLETE-and-PROVEN line: $out"
  [ "$cn" -eq 0 ] || printf '%s\n' "$out" | grep -F "census — nothing stamped: $cn of $cn file(s)" >/dev/null \
    || cf "the census did not count the $cn role document(s) and template(s) the sandbox carries as shipped: $(printf '%s\n' "$out" | grep -m3 'census' | tr '\n' '|')"
  printf '%s\n' "$out" | grep '✗' >/dev/null && cf "a self-check assertion failed: $out"
  # The prefix reached the project's own files and the MINTED card, and NO kit file: the scratch card carries the
  # real prefix, the templates keep their notation.
  printf '%s\n' "$out" | grep "id: SBX-000" >/dev/null \
    || cf "the self-check did not report the minted frontmatter id: $out"
  grep -q 'ISSUE_PREFIX:-SBX' "$SB_WORK/scripts/config.sh" || cf "scripts/config.sh did not get the project's prefix"
  grep -q '<PREFIX>' "$SB_WORK/.claude/templates/ISSUE.template.md" \
    || cf "the angle-bracket prefix placeholder is GONE from the template: kit-init stamped a kit file"
  grep -q 'SBX-' "$SB_WORK/.claude/templates/ISSUE.template.md" \
    && cf "the ISSUE template carries the project's prefix: kit-init stamped a kit file"
  # The CENSUS is asserted, not promised: nothing stamped.
  printf '%s\n' "$out" | grep -E "census — nothing stamped" >/dev/null \
    || cf "the census did not report on what was stamped: $out"
  printf '%s\n' "$out" | grep -E "census — .*was changed on day one" >/dev/null \
    && cf "the census says a kit file was changed on day one: $out"
  # A hat declaration is session state.
  printf '%s\n' "$out" | grep 'hat declaration is invisible to git status' >/dev/null \
    || cf "the self-check did not prove the session-role ignore entry: $out"
  # DERIVED, not re-typed — and the derivation is asserted, because an empty result would make the
  # grep below look for an empty string, match every line, and pass while checking nothing.
  local role_rel; role_rel="$(_role_rel)"
  [ -n "$role_rel" ] \
    || cf "(control) could not derive KIT_HAT_FILE_REL from scripts/lib/hat-file.sh — the .gitignore assertion below would otherwise search for an empty string and pass"
  [ -z "$role_rel" ] || grep -xF "$role_rel" "$SB_WORK/.gitignore" >/dev/null \
    || cf "$role_rel (derived from lib/hat-file.sh) was not written into the new repo's .gitignore"
  # The board is COMPLETE and left PRISTINE.
  local keeps leftovers
  keeps="$(find "$SB_WORK/progress" -name .gitkeep | wc -l | tr -d ' ')"
  # Expected count derived from lib/status-folders.sh's KIT_STATUS_FOLDERS (+ history), never a typed
  # digit: adding a status column must not redden this case. Asserted non-empty first.
  local kg_cols kg_expected
  kg_cols="$(sed -n "s/^KIT_STATUS_FOLDERS='\(.*\)'/\1/p" "$SB_WORK/scripts/lib/status-folders.sh" | head -1)"
  [ -n "$kg_cols" ] \
    || cf "(control) could not derive KIT_STATUS_FOLDERS from lib/status-folders.sh — the declaration moved, and the .gitkeep count below would otherwise compare against an empty expectation"
  # + 1 for history/, which the board's directories add and which is NOT a status.
  kg_expected="$(( $(printf '%s\n' "$kg_cols" | tr '|' '\n' | grep -c .) + 1 ))"
  [ "$keeps" = "$kg_expected" ] \
    || cf "expected $kg_expected .gitkeep files (status folders + history, derived from lib/status-folders.sh), found $keeps"
  leftovers="$(find "$SB_WORK/progress" -type f -name '*.md' | wc -l | tr -d ' ')"
  [ "$leftovers" = "0" ] || cf "the board is not pristine — $leftovers issue file(s) left behind"
  grep -qE '^##[[:space:]]+Log([[:space:]]|$)' "$SB_WORK/progress.md" || cf "progress.md has no '## Log' heading"
  origin_has_path "progress/todo/.gitkeep" || cf "the board was not pushed to the trunk"
  # A second run must refuse rather than half-stamp.
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "the second run did NOT refuse"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "the second-run refusal did not name what is stamped: $out"

  finish "kit-init: end-to-end init + self-check, census green, board pristine, re-run refuses"
  teardown
}

# CASE — kit-init repairs a non-executable commit-msg hook.
#
# git runs a hooksPath hook only if it is executable; with the bit off it prints a hint and the
# commit SUCCEEDS, so a wired repository is unguarded. git records one execute bit per path, so
# a tree committed with it off hands every clone an inert hook, and kit-init runs before the
# trunk's first commit, the one moment a repair reaches every clone. The pre-state assertion is
# the instrument check: without it a chmod that did nothing passes.
case_kit_init_repairs_hook_mode() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: repairs a non-executable commit-msg hook" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: repairs a non-executable commit-msg hook" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox

  local hook="$SB_WORK/scripts/githooks/commit-msg"
  if [ ! -f "$hook" ]; then
    cf "no commit-msg hook shipped at scripts/githooks/"
    finish "kit-init: repairs a non-executable commit-msg hook"; teardown; return
  fi
  # THE DAMAGE GOES IN BEFORE THE COMMIT: clearing the bit after publish_sandbox dirties the
  # worktree, which kit-init's preflight refuses. The real defect is a bit off IN THE COMMIT.
  chmod 0644 "$hook"
  publish_sandbox

  # INSTRUMENT CHECK: the INDEX mode, which is what travels. 100755 here means the damage never
  # landed and everything below passes vacuously.
  local pre
  pre="$(git -C "$SB_WORK" ls-files -s scripts/githooks/commit-msg 2>/dev/null | awk '{print $1}')"
  [ "$pre" = "100644" ] || cf "the sandbox did not record a non-executable hook (mode $pre) — this case would pass vacuously"

  local out rc flat
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  # cf renders one line, and kit-init speaks in paragraphs: flatten, or the diagnosis is lost.
  flat="$(printf '%s' "$out" | tr '\n' ' ')"
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc against a non-executable hook: $flat"
  [ -x "$hook" ] || cf "kit-init did NOT restore the hook's execute bit in the worktree"

  # THE ASSERTION THAT CARRIES THE CHANGE: the mode on the REMOTE's trunk, which is what every
  # future clone gets. setup.sh runs after the clone and cannot do this.
  local shipped
  shipped="$(git -C "$SB_ORIGIN" ls-tree "$SB_TRUNK" scripts/githooks/commit-msg 2>/dev/null | awk '{print $1}')"
  [ "$shipped" = "100755" ] \
    || cf "the repaired bit did not reach the trunk (origin records mode ${shipped:-<absent>}) — a fresh clone would still get an inert hook"

  # The bit is only worth anything if the guard is then LIVE, so assert the effect too.
  printf '%s\n' "$out" | grep 'commit-msg hook REJECTED a prefix-less subject' >/dev/null \
    || cf "the hook was not proven live after the repair: $flat"
  # And the wrong diagnosis must not be what an adopter hears.
  printf '%s\n' "$out" | grep 'core.hooksPath is not in effect' >/dev/null \
    && cf "kit-init blamed core.hooksPath for a mode problem: $flat"

  finish "kit-init: repairs a non-executable commit-msg hook, the repair reaches the trunk, and hooksPath is not blamed"
  teardown
}

# =============================================================================
# CASE — kit-init --roles refuses a set it cannot write down, and writes nothing
#
# The set goes into process/ROLES as one line per role. '&', '@' and a quote are not role names, an empty member
# is not a member and a name that opens with a digit is not a tag a commit subject can carry. Each is refused by
# value before anything is written. The control writes the file.
# =============================================================================
case_kit_init_roles_refuses_what_it_cannot_write_down() {
  cf_reset
  if ! has_kit_init; then skp "kit-init --roles: refuses what it cannot write" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init --roles: refuses what it cannot write" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local head set out rc
  # A fresh sandbox per value: an accepted one publishes, and would make the next look lived.
  for set in 'PM|A&B' 'PM|Dev@X' "PM|O'Brien" 'PM||Dev' 'PM|Dev QA' 'PM|9ers'; do
    kit_init_sandbox
    publish_sandbox
    head="$(git -C "$SB_WORK" rev-parse HEAD)"
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles "$set" 2>&1)" || rc=$?
    [ "$rc" -ne 0 ] || cf "'$set' was accepted: $(cat "$SB_WORK/process/ROLES" 2>/dev/null | tr '\n' '|' | cut -c1-200)"
    printf '%s' "$out" | grep -F -- "--roles '$set'" >/dev/null || cf "'$set': the refusal does not name the value: $(printf '%s' "$out" | grep -m2 -E 'sed:|•' | tr '\n' '|' | cut -c1-160)"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] && [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$head" ] \
      || cf "'$set': the refused run wrote to the tree"
    teardown
  done
  kit_init_sandbox
  publish_sandbox
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles 'PM|Dev|QA' 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) --roles 'PM|Dev|QA' was refused (rc=$rc): $(printf '%s' "$out" | grep -m2 '•' | tr '\n' '|')"
  [ "$(cd "$SB_WORK" && bash -c '. scripts/lib/role-set.sh && kit_role_set .' 2>/dev/null)" = 'PM|Dev|QA' ] \
    || cf "(control) the effective role set is not PM|Dev|QA: $(cd "$SB_WORK" && bash -c '. scripts/lib/role-set.sh && kit_role_set .' 2>&1 | cut -c1-200)"
  finish "kit-init --roles: a set with a character or a name shape it cannot write down is refused by value before anything is written, and a plain set is written to process/ROLES"
  teardown
}

# =============================================================================
# CASE — kit-init records any legal trunk name where the project's values live, verbatim, and the trunk scripts read it back
#
# git accepts '&', '|', '@', '/' and '.' in a branch name, and the first three are sed metacharacters: unescaped, 'a&b' would write a`main`b into
# PROJECT.md's blank and '|' or '@' would kill the sed half-way. The name is legal, so it is escaped, never refused. Since kit-init writes no kit file,
# the trunk is recorded in the two places it writes: PROJECT.md's <trunk> blank and the receipt line of scripts/config.sh; the trunk scripts take it from
# the remote's HEAD, which is the same name (kit_trunk_ref prints <remote>/<trunk>). No part of this case may skip on a tree that has kit-init.sh.
# =============================================================================
case_kit_init_records_any_legal_trunk_and_the_scripts_read_it_back() {
  cf_reset
  local L="kit-init --trunk: a legal branch name (with '&', '|', '@', '/', '.', '-', and develop and trunk) is recorded verbatim in PROJECT.md's blank and in config.sh's receipt line, the self-check passes, and kit_trunk_ref reads the same name back"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local t out rc got
  for t in 'a&b' 'a|b' 'a@b' 'rel/1.0' 'my-trunk' 'develop' 'trunk'; do
    git check-ref-format --branch "$t" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: git rejects '$t' as a branch name here."
    kit_init_sandbox
    # PROJECT.md's <trunk> blank is filled too (case_kit_init_stamps_project_md); the kit's own sheet is the operand.
    [ -f "$REAL_REPO_ROOT/PROJECT.md" ] && cp "$REAL_REPO_ROOT/PROJECT.md" "$SB_WORK/PROJECT.md"
    publish_sandbox
    git -C "$SB_WORK" push -q origin "$SB_TRUNK:refs/heads/$t" >/dev/null 2>&1 \
      && git -C "$SB_ORIGIN" symbolic-ref HEAD "refs/heads/$t" \
      && git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1 \
      && git -C "$SB_WORK" checkout -q -b "$t" "origin/$t" \
      && git -C "$SB_WORK" remote set-head origin "$t" >/dev/null \
      || _fixture_die "${FUNCNAME[0]}: could not make '$t' the remote's trunk."
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$t" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "'$t': kit-init exited $rc: $(printf '%s' "$out" | grep -m2 -E 'sed:|✗' | tr '\n' '|' | cut -c1-200)"
    grep -F "prefix SBX, trunk $t" "$SB_WORK/scripts/config.sh" >/dev/null 2>&1 || cf "'$t': scripts/config.sh's receipt line does not read 'prefix SBX, trunk $t': $(grep -F 'prefix SBX' "$SB_WORK/scripts/config.sh" | cut -c1-160)"
    if grep -qF '<trunk>' "$REAL_REPO_ROOT/PROJECT.md" 2>/dev/null; then
      grep -qF -- "\`$t\`" "$SB_WORK/PROJECT.md" 2>/dev/null || cf "'$t': PROJECT.md's trunk blank does not read \`$t\`"
    fi
    got="$( cd "$SB_WORK" && bash -c '. scripts/lib/refuse.sh 2>/dev/null; . scripts/config.sh; kit_trunk_ref "$PWD"' 2>/dev/null )"
    [ "$got" = "origin/$t" ] || cf "'$t': the trunk scripts read the trunk back as '$got', want 'origin/$t'"
    teardown
  done
  finish "$L"
}

# =============================================================================
# CASE — a trunk other than main changes no kit file, and a place a document names stays that place
#
# kit-init used to rewrite every whole-word `main` in the role docs and templates when the trunk was not `main`, so a sentence that used the word for
# the checkout, the session or the board came out as "the develop checkout". It writes no kit file now: after `--trunk develop`, no role document, template
# or script differs from the tree before the run (config.sh, verify.sh and the hook file .claude/settings.json are the project's own), the trunk's name appears in the documents as often as it
# did, and no place reads as the trunk. The expected strings are typed here, not read from the tree judged. No part of this case may skip on a tree that has kit-init.sh.
# =============================================================================
case_kit_init_trunk_develop_leaves_the_word_main_alone() {
  cf_reset
  local L="kit-init --trunk develop: no role document, template or script is changed, the trunk's name is written into no document, and no place reads as the trunk"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local t='develop' out rc pre changed f bad="" r flat n_main
  kit_init_sandbox
  publish_sandbox
  git -C "$SB_WORK" push -q origin "$SB_TRUNK:refs/heads/$t" >/dev/null 2>&1 \
    && git -C "$SB_ORIGIN" symbolic-ref HEAD "refs/heads/$t" \
    && git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1 \
    && git -C "$SB_WORK" checkout -q -b "$t" "origin/$t" \
    && git -C "$SB_WORK" remote set-head origin "$t" >/dev/null \
    || _fixture_die "${FUNCNAME[0]}: could not make '$t' the remote's trunk."
  pre="$(git -C "$SB_WORK" rev-parse HEAD)"
  # the trunk's name in the documents before the run: the old stamp wrote it into them, so a run that does must change this count
  n_main="$(grep -rhoE "(^|[^A-Za-z])${t}([^A-Za-z]|\$)" "$SB_WORK/.claude/roles" "$SB_WORK/.claude/templates" 2>/dev/null | wc -l | tr -d ' ')"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$t" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init --trunk $t exited $rc: $(printf '%s' "$out" | grep -m2 -E 'sed:|✗' | tr '\n' '|' | cut -c1-200)"
  changed="$(git -C "$SB_WORK" diff --name-only "$pre" HEAD)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in .claude/*|scripts/*) case "$f" in scripts/config.sh|scripts/verify.sh|.claude/settings.json) ;; *) bad="$bad $f" ;; esac ;; esac
  done <<CHG_EOF
$changed
CHG_EOF
  [ -z "$bad" ] || cf "kit-init --trunk $t changed kit file(s):$bad"
  [ "$(grep -rhoE "(^|[^A-Za-z])${t}([^A-Za-z]|\$)" "$SB_WORK/.claude/roles" "$SB_WORK/.claude/templates" 2>/dev/null | wc -l | tr -d ' ')" = "$n_main" ] \
    || cf "the number of whole-word '$t' in the role documents and templates changed across the run (was $n_main): the trunk's name was written into a kit file"
  for r in .claude/roles/dev.md .claude/roles/orchestrator.md .claude/roles/qa.md .claude/roles/architect.md .claude/templates/SUBTASK.template.md; do
    f="$SB_WORK/$r"
    [ -f "$f" ] || { cf "$r is absent from the tree"; continue; }
    flat="$(tr '\n' ' ' < "$f")"
    if grep -qE "$t (checkout|board|session)|below the $t" <<<"$flat"; then cf "$r: a place reads as the trunk ('$t checkout', '$t board', '$t session', 'below the $t')"; fi
  done
  grep -qF 'primary checkout' "$SB_WORK/.claude/roles/dev.md" || cf "dev.md no longer says 'primary checkout' for the checkout"
  grep -qF 'primary checkout' "$SB_WORK/.claude/roles/orchestrator.md" || cf "orchestrator.md no longer says 'primary checkout' for the checkout"
  grep -qF 'primary checkout' "$SB_WORK/.claude/roles/qa.md" || cf "qa.md no longer says 'primary checkout' for the checkout"
  grep -qE 'below the top-level( >)? session' <<<"$(tr '\n' ' ' < "$SB_WORK/.claude/roles/architect.md")" || cf "architect.md no longer says 'top-level session' for the session"
  grep -qF 'on the board' "$SB_WORK/.claude/templates/SUBTASK.template.md" || cf "SUBTASK.template.md no longer says 'on the board'"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init fills PROJECT.md's name, prefix and trunk blanks, and nothing else
#
# kit-init holds all three; left blank, the adopter types them again and the copies can
# diverge. THE EXPECTATION IS BUILT HERE, token by token, from the shipped sheet: a byte
# comparison proves the three are filled AND that every other line — every other blank — is
# untouched. The name carries '/', '.' and '*', which a sed pattern or delimiter would mangle.
# =============================================================================
case_kit_init_stamps_project_md() {
  cf_reset
  local L="kit-init: PROJECT.md's project-name, prefix and trunk blanks carry the given values, every other line is untouched, and the stamp is committed"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local pm="$REAL_REPO_ROOT/PROJECT.md" lived tok
  if [ ! -f "$pm" ]; then skp "$L" "PROJECT.md absent"; return; fi
  lived="$(_tree_has_lived)"
  if [ -n "$lived" ]; then
    skp_lived "$L" "PROJECT.md is this project's own once $lived"; return
  fi
  # The name blank is config.sh's shipped default, so the sheet and the seam share one spelling.
  for tok in "$KIT_NEUTRAL_PROJECT_NAME" '<PREFIX>' '<trunk>'; do
    grep -qF -- "$tok" "$pm" \
      || _fixture_die "case_kit_init_stamps_project_md: the shipped PROJECT.md carries no '$tok' — the blank was respelled, and this case would compare against a sheet with nothing to stamp."
  done
  local name='Wid/get.*' want out rc
  want="$(B="$KIT_NEUTRAL_PROJECT_NAME" N="$name" T="$SB_TRUNK" perl -pe 's/\Q$ENV{B}\E/$ENV{N}/g; s/\Q<PREFIX>\E/SBX/g; s/\Q<trunk>\E/$ENV{T}/g' "$pm")"
  kit_init_sandbox
  cp "$pm" "$SB_WORK/PROJECT.md"
  publish_sandbox
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "$name" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc: $(printf '%s' "$out" | grep -m2 -E 'sed:|✗' | tr '\n' '|' | cut -c1-200)"
  [ "$want" = "$(cat "$SB_WORK/PROJECT.md")" ] \
    || cf "PROJECT.md is not the shipped sheet with exactly those three blanks filled: $(diff <(printf '%s\n' "$want") "$SB_WORK/PROJECT.md" | grep '^[<>]' | head -4 | tr '\n' '|' | cut -c1-300)"
  [ -z "$(git -C "$SB_WORK" status --porcelain -- PROJECT.md)" ] || cf "the stamped PROJECT.md was left uncommitted"
  origin_file_contains PROJECT.md '/SBX-NNN-' || cf "the stamped PROJECT.md did not reach the trunk"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init PUTS THE PROJECT'S README IN PLACE OF THE KIT'S PAGE, AND TOUCHES NO OTHER README.
# The kit's page here is synthetic (the scaffolding line and a body), so the case has its subject in a project whose README is its own.
#   (a) the kit's page: README.md is the template without its first comment, the name in, in the initialization commit, and nothing else;
#       the undo a second run prints, run line by line, puts the kit's page back; (filled) with the page's blanks filled and committed, the revert
#       stops on it, and the undo pasted whole keeps that page and ends committed, after which kit-init runs again;
#   (b) any other README, byte for byte as it was, with the line that says so: one of the project's; one that quotes the scaffolding line
#       inside a longer line; the kit's page with changes in it (it no longer hashes to its manifest row), and that page where it cannot
#       be compared, with no manifest or no sha256 tool, each run saying so and its Next: naming README.md; a symbolic link; and one in a
#       project reached through a symbolic link; the kit's page checked out with CR line endings is still the kit's (a);
#   (c) no README: the template lands; one of another name (README.rst): nothing is written;
#   (d) no template: refused before anything is written, naming it;
#   (f) a README.md git tracks as readme.md, on a disk that ignores case: refused, and the command it prints clears the refusal;
#   (e) every `##` heading of the template stands in the kit's own README, in the same order (only while that page is still here).
# =============================================================================
case_kit_init_puts_the_projects_readme_in_place_of_the_kits_and_touches_no_other() {
  cf_reset
  local L="kit-init puts the project's README in place of the kit's page and commits it, the printed undo brings the page back, any other README stays byte for byte, and a missing template is refused before anything is written"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local rel=process/templates/README.template.md name='My App 2.0' row out rc want h0 step run skip
  local tpl="$REAL_REPO_ROOT/$rel"
  [ -f "$tpl" ] || { skp "$L" "$rel absent"; return; }
  _kr_page() { printf '<!-- the kit page -->\n%s\n# The kit\n\nThis page is about the kit.\n' "$KIT_SCAFFOLD_MARK"; }
  _kr_run() { rc=0; out="$("$run/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "$name" --no-hooks $skip 2>&1 </dev/null)" || rc=$?; }
  want="$(N="$name" perl -0777 -pe 's/\A<!-- KIT-CLASS.*?-->\n//s; s/<project name>/$ENV{N}/g' "$tpl")"
  case "$want" in "# $name"*) ;; *) _fixture_die "${FUNCNAME[0]}: the template does not open with its name heading behind one KIT-CLASS comment, so the expected page cannot be built" ;; esac

  for row in kits filled crlf own quoted edited no-manifest no-tool link linked-root none rst no-template; do
    kit_init_sandbox
    run="$SB_WORK"
    # only a run with its self-check prints the closing Next:, so one row of each outcome keeps it
    case "$row" in crlf|edited) skip="" ;; *) skip=--skip-self-check ;; esac
    mkdir -p "$SB_WORK/process/templates"; cp "$tpl" "$SB_WORK/$rel"
    _kr_page > "$SB_WORK/README.md"
    printf '%s  README.md  KIT  REPLACE\n' "$(_old_sha "$SB_WORK/README.md")" > "$SB_WORK/process/KIT-MANIFEST"
    case "$row" in
      crlf) sed "s/\$/$(printf '\r')/" "$SB_WORK/README.md" > "$SB_TMP/crlf"; cp "$SB_TMP/crlf" "$SB_WORK/README.md" ;;
      no-manifest) rm "$SB_WORK/process/KIT-MANIFEST"; printf 'my words\n' >> "$SB_WORK/README.md" ;;
      no-tool) printf 'my words\n' >> "$SB_WORK/README.md"
               printf '%s\n' '_kit_manifest_sha256() { printf no-sha256-tool-on-this-host; }' >> "$SB_WORK/scripts/lib/kit-manifest.sh" ;;
      own|linked-root) printf '# mine\n\nmy words\n' > "$SB_WORK/README.md" ;;
      quoted) printf '# mine\n\nThe line reads %s in the kit.\n' "$KIT_SCAFFOLD_MARK" > "$SB_WORK/README.md" ;;
      edited) printf 'my words\n' >> "$SB_WORK/README.md" ;;
      link) mv "$SB_WORK/README.md" "$SB_WORK/page.md"; ln -s page.md "$SB_WORK/README.md" ;;
      none) rm "$SB_WORK/README.md" ;;
      rst)  rm "$SB_WORK/README.md"; printf 'mine\n' > "$SB_WORK/README.rst" ;;
      no-template) rm "$SB_WORK/$rel" ;;
    esac
    publish_sandbox
    # The manifest check asks whether shipped paths are committed; publish_sandbox commits the tree, so the row above cannot refuse for that.
    [ "$row" != linked-root ] || { ln -s "$SB_WORK" "$SB_TMP/linked"; run="$SB_TMP/linked"; }
    h0="$(cat "$SB_WORK/README.md" 2>/dev/null)"
    _kr_run
    case "$row" in
      kits|filled|crlf|none)
        [ "$rc" -eq 0 ] || cf "($row) kit-init exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•|rror' | head -3 | tr '\n' '|' | cut -c1-300)"
        [ "$(cat "$SB_WORK/README.md" 2>/dev/null)" = "$want" ] || cf "($row) README.md is not the template with the name in: $(diff <(printf '%s\n' "$want") "$SB_WORK/README.md" 2>&1 | head -4 | tr '\n' '|' | cut -c1-300)"
        [ -z "$(git -C "$SB_WORK" status --porcelain -- README.md)" ] && git -C "$SB_WORK" log -1 --format=%s -- README.md | grep 'initialize the kit' >/dev/null || cf "($row) README.md is not in the initialization commit"
        printf '%s\n' "$out" | grep -E '^  README.md: .*[1-9][0-9]* blank\(s\) to fill$' >/dev/null || cf "($row) the run does not say what it did with README.md"
        printf '%s\n' "$out" | grep "^  Next: .*README.md's blanks" >/dev/null || [ -n "$skip" ] || cf "($row) the closing Next: does not name README.md's blanks" ;;
      no-template)
        [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -F "$rel is missing" >/dev/null || cf "($row) exit $rc, want a refusal that names $rel: $(printf '%s\n' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
        [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "($row) the refusal wrote: $(git -C "$SB_WORK" status --porcelain | head -3 | tr '\n' '|')" ;;
      *)
        [ "$rc" -eq 0 ] || cf "($row) kit-init exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•|rror' | head -3 | tr '\n' '|' | cut -c1-300)"
        [ "$(cat "$SB_WORK/README.md" 2>/dev/null)" = "$h0" ] || cf "($row) a README that is not the kit's own page was changed"
        [ "$row" != link ] || [ -L "$SB_WORK/README.md" ] || cf "($row) the link was replaced"
        [ "$row" != rst ] || [ ! -e "$SB_WORK/README.md" ] || cf "($row) a README.md was written beside the project's README.rst"
        printf '%s\n' "$out" | grep '^  README.md: .*left as it is' >/dev/null || cf "($row) the run does not say that README.md was left as it is"
        case "$row" in edited|no-manifest|no-tool)
          printf '%s\n' "$out" | grep "^  README.md: the kit's page.*$rel\$" >/dev/null || cf "($row) the run does not say that it is the kit's page and name $rel"
          printf '%s\n' "$out" | grep '^  Next: .* + README.md, ' >/dev/null || [ -n "$skip" ] || cf "($row) the closing Next: does not name README.md" ;;
        esac
        case "$row" in no-*) printf '%s\n' "$out" | grep '^  README.md: .*could not be compared' >/dev/null || cf "($row) the run does not say that the page could not be compared" ;; esac ;;
    esac
    if [ "$row" = kits ] && [ "$rc" -eq 0 ]; then
      _kr_run
      while IFS= read -r step; do
        [ -n "$step" ] || continue
        ( cd "$SB_WORK" && bash -c "$step" ) >"$SB_TMP/kr.out" 2>&1 </dev/null || cf "(undo) the printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/kr.out" | cut -c1-200)"
      done <<KR_STEPS_EOF
$(printf '%s\n' "$out" | grep -E '^        (cd|git|[A-Z_]+=[^ ]+ git) ' | sed 's/^ *//')
KR_STEPS_EOF
      [ "$(cat "$SB_WORK/README.md")" = "$h0" ] || cf "(undo) after the printed undo README.md is not the kit's page: $(head -3 "$SB_WORK/README.md" | tr '\n' '|')"
    fi
    if [ "$row" = filled ] && [ "$rc" -eq 0 ]; then
      perl -pi -e 's/<[^>!-][^>]*>/my words/g' "$SB_WORK/README.md"; h0="$(cat "$SB_WORK/README.md")"
      [ "$h0" != "$want" ] || _fixture_die "${FUNCNAME[0]}: the template has no blank to fill, so nothing can conflict"
      git -C "$SB_WORK" -c core.hooksPath=/dev/null commit -q -m "fill the page" -- README.md >/dev/null 2>&1; git -C "$SB_WORK" -c core.hooksPath=/dev/null push -q origin "$SB_TRUNK" >/dev/null 2>&1
      _kr_run
      ( cd "$SB_WORK" && bash -c "$(printf '%s\n' "$out" | grep -E '^        (cd|git|[A-Z_]+=[^ ]+ git) ' | sed 's/^ *//')" ) >"$SB_TMP/kr.out" 2>&1 </dev/null
      grep 'CONFLICT.*README.md' "$SB_TMP/kr.out" >/dev/null || cf "(filled) (premise) the revert did not stop on README.md: $(tr '\n' '|' < "$SB_TMP/kr.out" | cut -c1-200)"
      [ -z "$(git -C "$SB_WORK" status --porcelain)" ] && [ "$(cat "$SB_WORK/README.md")" = "$h0" ] && [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")" ] \
        || cf "(filled) the printed undo, pasted whole, did not end committed and pushed with the page as it was: $(tr '\n' '|' < "$SB_TMP/kr.out" | cut -c1-300)"
      _kr_run
      [ "$rc" -eq 0 ] || cf "(filled) after the undo kit-init exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•|rror' | head -3 | tr '\n' '|' | cut -c1-300)"
    fi
    teardown
  done

  # (f) only a disk that ignores case has the subject
  skip=--skip-self-check
  kit_init_sandbox; run="$SB_WORK"
  mkdir -p "$SB_WORK/process/templates"; cp "$tpl" "$SB_WORK/$rel"
  if [ -e "$SB_WORK/PROCESS" ]; then
    printf '0  README.md  KIT  REPLACE\n' > "$SB_WORK/process/KIT-MANIFEST"
    rm -f "$SB_WORK/README.md"; printf '# mine\n' > "$SB_WORK/readme.md"
    publish_sandbox
    _kr_run
    step="$(printf '%s\n' "$out" | grep '^ *cd .* && git mv ' | sed 's/^ *//')"
    [ "$rc" -eq 1 ] && [ -n "$step" ] || cf "(f) exit $rc, want a refusal that prints a git mv: $(printf '%s\n' "$out" | grep -F '•' | cut -c1-300)"
    printf '%s\n' "$out" | grep 'NOT COMMITTED' >/dev/null && cf "(f) the refusal also calls README.md not committed, whose command changes nothing here"
    ( cd "$SB_WORK" && bash -c "$step" ) >"$SB_TMP/kr.out" 2>&1 </dev/null || cf "(f) the printed command failed: $step — $(tr '\n' '|' < "$SB_TMP/kr.out" | cut -c1-200)"
    _kr_run
    [ "$rc" -eq 0 ] && [ "$(cat "$SB_WORK/README.md")" = '# mine' ] || cf "(f) after the printed command kit-init exited $rc, or changed the README: $(printf '%s\n' "$out" | grep -E '✗|•' | cut -c1-300)"
  else echo "  note: this filesystem does not fold case, so row (f), a README.md tracked as readme.md, was skipped; the others ran"; fi
  teardown
  unset -f _kr_page _kr_run

  if grep -qxF "$KIT_SCAFFOLD_MARK" "$REAL_REPO_ROOT/README.md" 2>/dev/null; then
    [ "$(grep '^## ' "$REAL_REPO_ROOT/README.md" | grep -Fxf <(grep '^## ' "$tpl"))" = "$(grep '^## ' "$tpl")" ] \
      || cf "(e) the template's headings do not all stand in the kit's README, in the same order"
  fi
  finish "$L"
}

# =============================================================================
# CASE — kit-init.sh PRINTS NO UNDO WHERE FOLLOWING IT WOULD LOSE WORK OR UNDO THE WRONG BRANCH.
# Day one is done over the kit's page. Rows with edits not committed in a file the undo writes: the refusal names the file and prints no
# revert, no checkout and no merge; every line it did print is run, and the edits are still there. Then the person does one of the two
# things it asks, runs kit-init again, pastes the steps whole, and runs kit-init once more:
#   (unstaged) README.md filled in and committed, then edited again: committed; (both) the same, a staged edit and an unstaged one, beside
#   other staged work: committed; (staged) the same with a staged edit: stashed; (never) README.md edited and not committed since day one:
#   stashed; (gone) README.md deleted: stashed; (other) an edit of progress.md in a checkout behind its trunk: stashed.
# Rows off the trunk, (branch) and (detached): no step at all, and the `git switch` it names leads to an undo that runs, on the trunk.
# Rows where the printed revert stops on a conflict, (stamped) a committed edit beside a line kit-init stamped and (readme) README.md deleted in a
# commit: the line under the revert says what takes it back, and that command does, with the commit and the person's staged new files kept.
# (undone) The undo is on the trunk and a card stands on the board: no step is printed, and with the card taken out day one runs.
# =============================================================================
case_kit_init_prints_no_undo_over_uncommitted_edits_or_off_the_trunk() {
  cf_reset
  local L="kit-init.sh, over a lived repository with uncommitted edits in a file the undo writes, names the file and prints no revert, checkout or merge, and once they are committed or stashed prints steps that run whole and keep them; off the trunk it prints no step and names the trunk to go to; it says what takes back a revert that stops, and prints no undo that is already made"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local rel=process/templates/README.template.md row out rc steps file line go re='^        (cd|git|rm|[A-Z_]+=[^ ]+ git) '
  local tpl="$REAL_REPO_ROOT/$rel"
  [ -f "$tpl" ] || { skp "$L" "$rel absent"; return; }
  _kun_run() { rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --no-hooks --skip-self-check 2>&1 </dev/null)" || rc=$?; steps="$(printf '%s\n' "$out" | grep -E "$re" | sed 's/^ *//')"; }
  _kun_paste() { ( cd "$SB_WORK" && bash -c "$steps" ) >"$SB_TMP/ku.out" 2>&1 </dev/null; }
  _kun_git() { git -C "$SB_WORK" -c core.hooksPath=/dev/null "$@" >/dev/null 2>&1; }
  _kun_holds() { [ "$row" = gone ] && [ ! -e "$SB_WORK/README.md" ] || grep -F "$line" "$SB_WORK/$file" >/dev/null 2>&1; }
  for row in unstaged both staged never gone other branch detached; do
    kit_init_sandbox "my work"
    mkdir -p "$SB_WORK/process/templates"; cp "$tpl" "$SB_WORK/$rel"
    printf '%s\n# The kit\n\nThis page is about the kit.\n' "$KIT_SCAFFOLD_MARK" > "$SB_WORK/README.md"
    printf '%s  README.md  KIT  REPLACE\n' "$(_old_sha "$SB_WORK/README.md")" > "$SB_WORK/process/KIT-MANIFEST"
    publish_sandbox
    _kun_run
    [ "$rc" -eq 0 ] || { cf "($row, premise) day one exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•' | head -3 | tr '\n' '|' | cut -c1-300)"; teardown; continue; }
    file=README.md; line="an edit of mine"; go=stash
    case "$row" in unstaged|both|staged|other)
      printf '# My page\n\nmy first words\n' > "$SB_WORK/README.md"; _kun_git commit -m "[PM] the page" -- README.md && _kun_git push origin "HEAD:$SB_TRUNK" ;;
    esac
    case "$row" in
      unstaged) printf '%s\n' "$line" >> "$SB_WORK/README.md"; go=commit ;;
      staged) printf '%s\n' "$line" >> "$SB_WORK/README.md"; _kun_git add README.md ;;
      both) printf 'a staged edit\n' >> "$SB_WORK/README.md"; printf 'x\n' > "$SB_WORK/mine.txt"; _kun_git add README.md mine.txt; printf '%s\n' "$line" >> "$SB_WORK/README.md"; go=commit ;;
      never) printf '%s\n' "$line" >> "$SB_WORK/README.md" ;;
      gone) rm "$SB_WORK/README.md" ;;
      other) file=progress.md; _kun_git reset --hard HEAD~1; printf '%s\n' "$line" >> "$SB_WORK/progress.md" ;;
      branch) _kun_git checkout -b side; printf 'f\n' > "$SB_WORK/f.txt"; _kun_git add f.txt; _kun_git commit -m "[Dev] f" ;;
      detached) _kun_git checkout --detach ;;
    esac
    _kun_run
    [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "($row, premise) the re-run did not refuse as lived (exit $rc)"
    printf '%s\n' "$out" | grep -E 'git (revert|merge|push|pull|commit)|git checkout HEAD' >/dev/null && cf "($row) the refusal prints a step of the undo: $(printf '%s\n' "$steps" | tr '\n' '|' | cut -c1-300)"
    [ -z "$steps" ] || _kun_paste
    case "$row" in
      branch|detached)
        [ "$(git -C "$SB_WORK" log --format=%s | grep -c 'undo kit-init')" -eq 0 ] || cf "($row) what was printed put the undo on the person's own branch"
        go="$(printf '%s\n' "$out" | sed -n "s/.*'\(git switch [^']*\)'.*/\1/p")"
        [ -n "$go" ] && ( cd "$SB_WORK" && bash -c "$go" ) >/dev/null 2>&1 || cf "($row) the refusal names no git switch that runs: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-300)"
        [ "$(git -C "$SB_WORK" symbolic-ref --short HEAD 2>/dev/null)" = "$SB_TRUNK" ] || { cf "($row) what it names does not lead to the trunk"; teardown; continue; } ;;
      *)
        printf '%s\n' "$out" | grep "not committed.*: $file\\. " >/dev/null || cf "($row) the refusal does not name $file as edited and not committed: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-400)"
        _kun_holds || cf "($row) the edit of $file is gone after the printed lines were run"
        if [ "$go" = commit ]; then _kun_git commit -a -m "[PM] my words"; else _kun_git stash push; fi || cf "($row, premise) the $go failed" ;;
    esac
    _kun_run
    printf '%s\n' "$steps" | grep '^git revert ' >/dev/null || cf "($row) the next run prints no undo: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-300)"
    _kun_paste
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] && git -C "$SB_ORIGIN" log -1 --format=%s "$SB_TRUNK" | grep 'undo kit-init' >/dev/null \
      || cf "($row) the steps, pasted whole, did not end with the undo on the trunk and a clean checkout: $(tr '\n' '|' < "$SB_TMP/ku.out" | cut -c1-300)"
    [ "$go" != commit ] || _kun_holds || cf "($row) the undo dropped the committed edit of $file"
    _kun_run
    [ "$rc" -eq 0 ] || cf "($row) after the undo day one exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•|rror' | head -3 | tr '\n' '|' | cut -c1-300)"
    if [ "$go" = stash ]; then
      _kun_git stash pop && _kun_holds || cf "($row) git stash pop after day one did not bring the edit of $file back"
    fi
    teardown
  done
  for row in stamped readme undone; do
    kit_init_sandbox "my work"
    printf '# mine\n' > "$SB_WORK/README.md"
    if [ "$row" = readme ]; then
      mkdir -p "$SB_WORK/process/templates"; cp "$tpl" "$SB_WORK/$rel"
      printf '%s\n# The kit\n' "$KIT_SCAFFOLD_MARK" > "$SB_WORK/README.md"
      printf '%s  README.md  KIT  REPLACE\n' "$(_old_sha "$SB_WORK/README.md")" > "$SB_WORK/process/KIT-MANIFEST"
    fi
    publish_sandbox
    _kun_run
    [ "$rc" -eq 0 ] || { cf "($row, premise) day one exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•' | head -3 | tr '\n' '|' | cut -c1-300)"; teardown; continue; }
    case "$row" in
      stamped) perl -pi -e 's/:-10\}/:-20}/ if /^QA_COMPLETE_THRESHOLD=/' "$SB_WORK/scripts/config.sh"; _kun_git commit -a -m "[PM] my settings" ;;
      readme) _kun_git rm -q README.md; _kun_git commit -m "[PM] no page" ;;
      undone) _kun_run; _kun_paste; mkdir -p "$SB_WORK/progress/todo"; printf 'mine\n' > "$SB_WORK/progress/todo/SBX-001-mine.md"; _kun_git add progress; _kun_git commit -m "[PM] a card" ;;
    esac
    _kun_git push origin "HEAD:$SB_TRUNK" || cf "($row, premise) the commit was not pushed"
    line="$(git -C "$SB_WORK" rev-parse HEAD)"
    _kun_run
    [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "($row, premise) the re-run did not refuse as lived (exit $rc)"
    if [ "$row" = undone ]; then
      git -C "$SB_WORK" log --format=%s | grep '\] undo kit-init$' >/dev/null || cf "(undone, premise) the undo is not on the trunk"
      [ -z "$steps" ] || cf "(undone) the undo is printed again after it was made: $(printf '%s\n' "$steps" | tr '\n' '|' | cut -c1-300)"
      printf '%s\n' "$out" | grep -F 'an undo was committed' >/dev/null || cf "(undone) nothing says that the undo is made: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-300)"
      _kun_git rm -q progress/todo/SBX-001-mine.md; _kun_git commit -m "[PM] no card"
      _kun_run
      [ "$rc" -eq 0 ] || cf "(undone) with what the refusal lists taken out, day one exited $rc: $(printf '%s\n' "$out" | grep -E '✗|•|rror' | head -3 | tr '\n' '|' | cut -c1-300)"
    else
      printf 'n\n' > "$SB_WORK/notes.md"; mkdir -p "$SB_WORK/mine"; printf 'a\n' > "$SB_WORK/mine/a"; _kun_git add notes.md mine/a
      _kun_paste
      grep 'CONFLICT' "$SB_TMP/ku.out" >/dev/null || cf "($row, premise) the revert did not stop on a conflict: $(tr '\n' '|' < "$SB_TMP/ku.out" | cut -c1-300)"
      go="$(printf '%s\n' "$out" | sed -n 's/^  If the revert stops on a conflict.* run \(git revert --abort\) and .*/\1/p')"
      # Done as the line says, in its order: the abort deletes what is staged.
      ! printf '%s\n' "$out" | grep 'stops on a conflict.* unstage .*git revert --abort' >/dev/null || _kun_git rm -q --cached -- notes.md mine/a
      [ -n "$go" ] || go="$(printf '%s\n' "$out" | sed -n 's/^  If the revert stops .*\(git revert --abort\).*/\1/p')"
      [ -n "$go" ] && _kun_git ${go#git } || cf "($row) nothing under the revert says what takes it back, or it failed: ${go:-none}"
      [ -f "$SB_WORK/notes.md" ] && [ -f "$SB_WORK/mine/a" ] || cf "($row) the abort, done as the line says, deleted the person's new files"
      [ -z "$(git -C "$SB_WORK" status --porcelain | grep -v -e '^?? notes.md$' -e '^?? mine/$')" ] && [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$line" ] || cf "($row) the checkout is not back at the person's commit: $(git -C "$SB_WORK" status --porcelain | head -3 | tr '\n' '|')"
    fi
    teardown
  done
  unset -f _kun_run _kun_paste _kun_git _kun_holds
  finish "$L"
}

# =============================================================================
# CASE — kit-init --roles WRITES THE SET ONCE, AND EVERY READER FOLLOWS IT.
#
# The set lives in process/ROLES. kit-init edits no script and no hook, so there is no seam to leave out; what is
# measured is the consequence: subtask.sh validates --role before kwt_resolve, so its whitelist is reachable without
# a real card, and it must accept a role the project declared and refuse one it withdrew. The effect probe is
# paired with a control that must fire, so a whitelist that was never reached cannot read as a pass.
# =============================================================================
case_kit_init_roles_write_the_set_once_and_every_reader_follows_it() {
  cf_reset
  if ! has_kit_init; then skp "kit-init --roles: one file holds the set" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init --roles: one file holds the set" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  local old="$KIT_NEUTRAL_ROLE_PREFIXES" new='Alpha|Beta|Gamma' before after out rc=0 f
  before="$( cd "$SB_WORK" && git ls-files -- scripts .claude | grep -vx 'scripts/config.sh' | sort | while IFS= read -r f; do printf '%s %s\n' "$(git hash-object -- "$f")" "$f"; done )"
  [ -n "$before" ] || _fixture_die "case_kit_init_roles_write_the_set_once_and_every_reader_follows_it: the sandbox lists no script, so nothing below measures an untouched one."

  # THE HAT IS NAMED, because this set does not contain the pre-role hat and kit-init refuses to
  # sign its own commits with a hat the set would reject (it names KIT_INIT_ROLE when it does).
  out="$(KIT_INIT_ROLE="$(printf '%s' "$new" | cut -d'|' -f1)" "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles "$new" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init --roles exited $rc: $(printf '%s' "$out" | tr '\n' '|')"

  # THE EFFECT: the declared set is what the library reads, process/ROLES is the file that holds it, the receipt names it.
  [ "$(cd "$SB_WORK" && bash -c '. scripts/lib/role-set.sh && kit_role_set .' 2>/dev/null)" = "$new" ] \
    || cf "the effective role set after kit-init --roles is not '$new': $(cd "$SB_WORK" && bash -c '. scripts/lib/role-set.sh && kit_role_set .' 2>&1 | cut -c1-200)"
  [ -f "$SB_WORK/process/ROLES" ] || cf "process/ROLES was not written"
  printf '%s\n' "$out" | grep -F 'process/ROLES' >/dev/null || cf "the run's receipt does not name process/ROLES"

  # NOTHING ELSE CARRIES IT: every script and every kit document is the bytes it was before.
  after="$( cd "$SB_WORK" && printf '%s\n' "$before" | while IFS=' ' read -r _ f; do [ -f "$f" ] && printf '%s %s\n' "$(git hash-object -- "$f")" "$f"; done )"
  [ "$after" = "$before" ] || cf "kit-init --roles changed a tracked script or kit document: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | grep '^[<>]' | head -3 | tr '\n' '|' | cut -c1-200)"

  # THE CONSEQUENCE, as behaviour. The names are BUILT, never typed:
  # case_role_literals_are_declared scans the harness for `--role <Name>` literals.
  local mine outsider accepted refused
  mine="$(printf '%s' "$new" | cut -d'|' -f1)"
  outsider="$(printf '%s' "$old" | cut -d'|' -f1)"
  accepted="$( cd "$SB_WORK" && ./scripts/subtask.sh move SBX-001-s1 in_progress --role "$mine" --note n 2>&1 || true )"
  printf '%s' "$accepted" | grep -- '--role must be' >/dev/null \
    && cf "subtask.sh refused '$mine', a member of the set kit-init just declared — its whitelist does not follow process/ROLES"
  # INSTRUMENT: the probe above is a NEGATIVE and is satisfied by any unreachable code
  # path. The same probe must FIRE on a role the project no longer declares.
  refused="$( cd "$SB_WORK" && ./scripts/subtask.sh move SBX-001-s1 in_progress --role "$outsider" --note n 2>&1 || true )"
  printf '%s' "$refused" | grep -- '--role must be' >/dev/null \
    || cf "(control) subtask.sh did NOT refuse '$outsider', which the project's declared set no longer contains — the probe above cannot tell an accepted role from a whitelist it never reached"

  finish "kit-init --roles: writes the set to process/ROLES and edits no script, the library reads it back, and subtask.sh's whitelist follows (accepts a declared role, refuses a withdrawn one)"
  teardown
}

# =============================================================================
# CASE — kit-init SIGNS ITS OWN COMMITS WITH THE PRE-ROLE HAT, never with whichever role
#        sorts first.
#
# Deriving the tag as `${ROLES%%|*}` writes a false seat into git history
# (scripts/lib/role-set.sh). On the shipped set the first member happens to be the hat, so only
# a reordered set shows the defect.
#
#   (a) a set whose FIRST member is not the hat — every kit-init commit carries the hat;
#   (b) KIT_INIT_ROLE names another member — every commit carries that one (the knob);
#   (c) a set WITHOUT the hat and no knob — REFUSED before anything is written, naming the
#       knob, as role-set.sh refuses;
#   (d) the default in kit-init.sh equals role-gate.md § 2a's declared default — the seam
#       has one value, and this is what holds its two copies together.
# THE NAMES ARE BUILT, NEVER TYPED: case_role_literals_are_declared scans the harness for role
# literals, and the hat is read from the contract.
# =============================================================================
_ki_hat_doc() {
  sed -n 's/^- \*\*The default pre-role hat:\*\* `\([^`]*\)`.*/\1/p' \
    "$REAL_REPO_ROOT/process/contracts/role-gate.md" 2>/dev/null | head -1
}
_ki_run_subjects() {  # <roles> [KEY=VAL…] — fresh sandbox, run kit-init, set _ki_out _ki_rc _ki_subj
  local roles="$1"; shift
  kit_init_sandbox
  publish_sandbox
  local pre; pre="$(git -C "$SB_WORK" rev-parse HEAD)"
  _ki_rc=0
  _ki_out="$( cd "$SB_WORK" && env "$@" ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --roles "$roles" 2>&1 )" || _ki_rc=$?
  git -C "$SB_WORK" fetch -q origin >/dev/null 2>&1
  _ki_subj="$(git -C "$SB_WORK" log --format=%s "$pre..origin/$SB_TRUNK" 2>/dev/null)"
}
case_kit_init_signs_with_the_pre_role_hat() {
  cf_reset
  if ! has_kit_init; then skp "kit-init signs with the pre-role hat" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init signs with the pre-role hat" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local hat other third set_ n bad
  hat="$(_ki_hat_doc)"
  [ -n "$hat" ] || { cf "could not read the default pre-role hat out of process/contracts/role-gate.md § 2a — nothing below has an operand"; finish "kit-init signs with the pre-role hat"; return; }
  # Two other members of the kit's neutral set, neither of them the hat.
  other="$(printf '%s' "$KIT_NEUTRAL_ROLE_PREFIXES" | tr '|' '\n' | grep -vx "$hat" | sed -n 1p)"
  third="$(printf '%s' "$KIT_NEUTRAL_ROLE_PREFIXES" | tr '|' '\n' | grep -vx "$hat" | sed -n 2p)"
  set_="$other|$hat|$third"

  # (a) first member is not the hat
  _ki_run_subjects "$set_"
  if [ "$_ki_rc" -ne 0 ]; then
    cf "(a) kit-init exited $_ki_rc with the hat in the set: $(printf '%s' "$_ki_out" | tail -8 | tr '\n' '|')"
  else
    n="$(printf '%s\n' "$_ki_subj" | grep -c 'kit-init\|SBX-000' || true)"
    [ "$n" -gt 0 ] || cf "(a) no kit-init commit reached the trunk — nothing was measured: $_ki_subj"
    bad="$(printf '%s\n' "$_ki_subj" | grep 'kit-init\|SBX-000' | grep -vF "[$hat]" || true)"
    [ -z "$bad" ] || cf "(a) with '$other' listed first, kit-init signed commits with another hat than the pre-role hat [$hat]: $(printf '%s' "$bad" | tr '\n' '|')"
  fi
  teardown

  # (b) the knob names another member
  _ki_run_subjects "$set_" KIT_INIT_ROLE="$third"
  if [ "$_ki_rc" -ne 0 ]; then
    cf "(b) kit-init exited $_ki_rc with KIT_INIT_ROLE=$third, a member of the set: $(printf '%s' "$_ki_out" | tail -8 | tr '\n' '|')"
  else
    bad="$(printf '%s\n' "$_ki_subj" | grep 'kit-init\|SBX-000' | grep -vF "[$third]" || true)"
    [ -n "$(printf '%s\n' "$_ki_subj" | grep 'kit-init')" ] && [ -z "$bad" ] \
      || cf "(b) KIT_INIT_ROLE=$third was not the hat on every kit-init commit: $(printf '%s' "${bad:-$_ki_subj}" | tr '\n' '|')"
  fi
  teardown

  # (c) a set without the hat, no knob -> refused before anything is written
  _ki_run_subjects "$other|$third"
  [ "$_ki_rc" -ne 0 ] || cf "(c) kit-init ran with a role set that does not contain its hat [$hat] — its own commits would carry a hat the hook rejects"
  printf '%s\n' "$_ki_out" | grep 'NOTHING WAS WRITTEN' >/dev/null \
    || cf "(c) the refusal did not say nothing was written: $(printf '%s' "$_ki_out" | tail -8 | tr '\n' '|')"
  printf '%s\n' "$_ki_out" | grep 'KIT_INIT_ROLE' >/dev/null \
    || cf "(c) the refusal does not name the knob that fixes it"
  grep -q 'Stamped by scripts/kit-init.sh' "$SB_WORK/scripts/config.sh" \
    && cf "(c) the refused run stamped scripts/config.sh"
  teardown

  # (d) one value, two copies, held together
  local lit; lit="$(sed -n "s/^KIT_INIT_ROLE_DEFAULT='\([^']*\)'.*/\1/p" "$REAL_SCRIPTS/kit-init.sh" | head -1)"
  [ "$lit" = "$hat" ] \
    || cf "(d) kit-init.sh's KIT_INIT_ROLE_DEFAULT is '${lit:-<absent>}' and role-gate.md § 2a declares '$hat' — the pre-role hat has two values"

  finish "kit-init signs its own commits with the pre-role hat [$hat] even when another role is listed first (a), honours KIT_INIT_ROLE (b), refuses before writing when the hat is not in the set (c), and its default is role-gate.md § 2a's (d)"
}

# =============================================================================
# CASE — THE RUNNER kit-init GENERATES SPEAKS THE FRAME'S STATUS VOCABULARY, not its gate's.
#
# `kit-init --gate-command <C>` on a tree with no scripts/verify.sh writes a one-gate runner.
# Its status must be the frame's (1 failed, 3 could not run), never the gate's own code passed
# through, and it must print the frame's count line.
#
# Driven through kit-init, never a copy, so an edit to the heredoc is seen. One generation, many
# runs: the gate's exit code comes from the environment. The count-line shape is derived from
# the frame, run with one green gate and its digits replaced.
# =============================================================================
case_kit_init_generated_runner_speaks_the_frame() {
  cf_reset
  if ! has_kit_init; then skp "kit-init's generated runner speaks the frame's vocabulary" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init's generated runner speaks the frame's vocabulary" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local frame_shape out rc v line want_rc want_word row

  # The frame's count-line shape, from the frame itself.
  make_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  _declare_gate 'g|core|/bin/echo ok'
  frame_shape="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 | grep '^gates declared:' | sed 's/[0-9][0-9]*/N/g' )"
  teardown
  [ -n "$frame_shape" ] || { cf "(control) the frame printed no 'gates declared:' line — there is no shape to hold the generated runner to"; finish "kit-init's generated runner speaks the frame's vocabulary"; return; }

  # Generate the runner through kit-init, on a tree with no verify.sh.
  kit_init_sandbox
  rm -f "$SB_WORK/scripts/verify.sh"
  printf '#!/usr/bin/env bash\n# sandbox gate: its exit code comes from SBG_RC; 127 is a command that cannot start\nif [ "${SBG_RC:-0}" = 127 ]; then /nonexistent-dir-for-the-harness/interpreter; exit $?; fi\nexit "${SBG_RC:-0}"\n' > "$SB_WORK/sandbox-gate"
  chmod +x "$SB_WORK/sandbox-gate"
  publish_sandbox
  rc=0; out="$( cd "$SB_WORK" && ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --gate-command ./sandbox-gate --skip-self-check 2>&1 )" || rc=$?
  v="$SB_WORK/scripts/verify.sh"
  if [ "$rc" -ne 0 ] || ! grep -q 'GENERATED by kit-init.sh' "$v" 2>/dev/null; then
    cf "(control) kit-init did not generate a runner (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|')"
    finish "kit-init's generated runner speaks the frame's vocabulary"; teardown; return
  fi

  # gate rc -> runner status, per-gate word, count line
  # 127 is REAL (a command that is not there); 126 is the gate reporting it, the same to the runner.
  for row in "0 0 PASS" "1 1 FAIL" "2 1 FAIL" "3 1 FAIL" "126 3 UNRUNNABLE" "127 3 UNRUNNABLE"; do
    set -- $row; local g="$1"; want_rc="$2"; want_word="$3"
    rc=0; out="$( cd "$SB_WORK" && SBG_RC="$g" ./scripts/verify.sh 2>&1 )" || rc=$?
    [ "$rc" -eq "$want_rc" ] || cf "(gate exits $g) the runner exited $rc, expected $want_rc — the gate's own code passed through as the runner's"
    line="$(printf '%s\n' "$out" | grep -E '^(PASS|FAIL|UNRUNNABLE)  ' | head -1)"
    printf '%s\n' "$line" | grep "^$want_word  " >/dev/null \
      || cf "(gate exits $g) the per-gate line is not $want_word: ${line:-none}"
    [ "$g" = 0 ] || printf '%s\n' "$line" | grep "rc=$g" >/dev/null \
      || cf "(gate exits $g) the per-gate line does not keep the gate's own code (rc=$g): $line"
    printf '%s\n' "$out" | grep '^gates declared:' >/dev/null \
      || cf "(gate exits $g) no 'gates declared:' count line"
  done
  # the count line has the frame's shape, and its counts agree with the word
  rc=0; out="$( cd "$SB_WORK" && SBG_RC=0 ./scripts/verify.sh 2>&1 )" || rc=$?
  [ "$(printf '%s\n' "$out" | grep '^gates declared:' | sed 's/[0-9][0-9]*/N/g')" = "$frame_shape" ] \
    || cf "the generated count line does not have the frame's shape — frame: '$frame_shape'; generated: '$(printf '%s\n' "$out" | grep '^gates declared:')'"
  rc=0; out="$( cd "$SB_WORK" && SBG_RC=127 ./scripts/verify.sh 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep '^gates declared:' | grep -F 'failed: 0 · could not run: 1' >/dev/null \
    || cf "(127) the count line does not say failed: 0 · could not run: 1: $(printf '%s\n' "$out" | grep '^gates declared:')"
  rc=0; out="$( cd "$SB_WORK" && SBG_RC=3 ./scripts/verify.sh 2>&1 )" || rc=$?
  printf '%s\n' "$out" | grep '^gates declared:' | grep -F 'failed: 1 · could not run: 0' >/dev/null \
    || cf "(3) the count line does not say failed: 1 · could not run: 0: $(printf '%s\n' "$out" | grep '^gates declared:')"

  finish "kit-init's generated runner maps its gate to the frame's statuses (0→0, 127→3 UNRUNNABLE, 1/2/3→1 FAIL, the gate's own code kept in the line) and prints the frame's count line, its shape derived from the frame"
  teardown
}

# =============================================================================
# CASE — every tool that PROMISES to render the role set has a --help that AGREES with its
#        --role enforcement. Population DERIVED from the promise, not listed.
#
# The defect: a help window carried the set in a shape `kit-init --roles`'s `grep -lF` cannot
# see, so a narrowed project's --help advertised roles the same tool refuses.
# case_kit_init_roles_write_the_set_once_and_every_reader_follows_it cannot catch it: it derives the seams with the initializer's
# own matcher, so the two share a blind spot. Both operands here are read from outside both:
#   * the DECLARED set is kit-init's command-line argument;
#   * the ADVERTISED set is parsed from what `--help` PRINTS.
# Population 2 asserts no help window carries a role-set literal in ANY shape: enumerating the
# shapes the matcher misses is a losing game.
#
# NOT COVERED: role sets outside a help window. The literal census reads only the block
# lib/usage.sh renders, so a role set in a body, template or document is invisible to it. That
# is deliberate: the authority's own declaration lives in a body.
# =============================================================================
case_help_advertises_exactly_what_the_role_arm_accepts() {
  cf_reset
  if ! has_kit_init; then skp "--help advertises exactly what the --role arm accepts" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "--help advertises exactly what the --role arm accepts" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  # A NARROWING THAT REMOVES MEMBERS. A set equal to the shipped one would be satisfied by
  # both sides carrying the shipped list, which is the state the defect lived in.
  local shipped="$KIT_NEUTRAL_ROLE_PREFIXES" declared='PM|Dev|Architect' out rc=0
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles "$declared" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] \
    || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: kit-init --roles exited $rc, so nothing below is about a narrowed tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # ── THE WITHDRAWN MEMBERS ARE DERIVED, never typed: case_role_literals_are_declared scans
  #    the harness for `--role <Name>` literals.
  local withdrawn
  withdrawn="$(printf '%s\n' "$shipped" | tr '|' '\n' \
               | grep -vxF -f <(printf '%s\n' "$declared" | tr '|' '\n') || true)"
  [ -n "$withdrawn" ] \
    || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: the narrowing removed no member, so 'advertised == declared' would be satisfied by either side carrying the shipped set."

  # ── POPULATION 1: every shipped tool carrying the @ROLE_SET@ token, which is its promise to
  #    render the set from the seam. A tool joins by adopting the token.
  local tools
  tools="$(cd "$SB_WORK/scripts" && grep -lF '@ROLE_SET@' ./*.sh 2>/dev/null | _less_own_scripts | sed 's@^\./@@' | sort)"
  [ -n "$tools" ] \
    || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: no shipped tool carries the @ROLE_SET@ token, so every arm below would pass over an empty population."

  # ── POPULATION 2, which must be EMPTY: a help window carrying an alternation of role names
  #    holds a second copy of the set. No exemption list: the window is the block lib/usage.sh
  #    renders, so the authority's declaration (ROLE_PREFIXES in commit-msg, code) is out of
  #    scope by construction.
  #    The selector runs first against a window built to be found: an empty result from a
  #    selector that stopped matching is indistinguishable from a clean corpus.
  local kb="$SB_TMP/known-bad-window.sh"
  { echo '#!/usr/bin/env bash'
    echo '# KIT-CLASS: KIT — a fixture. See process/EXTRACTION.md.'
    echo '#   roles: PM | Dev | QA'
    echo 'set -eu'; } > "$kb"
  local kb_start kb_hit
  kb_start="$(awk 'NR<=12 && /EXTRACTION\.md/{print NR+1; exit}' "$kb")"
  kb_hit="$(awk -v s="${kb_start:-0}" 'NR>=s { if ($0 ~ /^#/) print; else exit }' "$kb" \
            | grep -oE '[A-Z][A-Za-z]+([[:space:]]*\|[[:space:]]*[A-Z][A-Za-z]+){1,}' \
            | awk -v ok="$shipped" 'BEGIN{n=split(ok,M,"|"); for(i=1;i<=n;i++) mem[M[i]]=1}
                 { a=$0; gsub(/[[:space:]]*\|[[:space:]]*/,"|",a)
                   k=split(a,T,"|"); for(i=1;i<=k;i++) if (T[i] in mem) { print a; next } }')"
  [ -n "$kb_hit" ] \
    || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: the literal-census selector does not match a SPACE-PADDED role alternation in a known-bad help window, so it would report a clean corpus whatever the shipped tree carries. Every census result below is vacuous until this passes."
  rm -f "$kb"

  local f start hit literal_carriers=''
  # The harness is read from the real tree: make_sandbox removes scripts/test/, and only run.sh renders --help.
  for f in "$SB_WORK"/scripts/*.sh "$REAL_SCRIPTS"/test/run.sh "$SB_WORK"/scripts/lib/*.sh "$SB_WORK"/scripts/githooks/*; do
    [ -f "$f" ] && [ -n "$(_less_own_scripts <<< "$f")" ] || continue
    start="$(awk 'NR<=12 && /EXTRACTION\.md/{print NR+1; exit}' "$f")"
    [ -n "${start:-}" ] || continue
    hit="$(awk -v s="$start" 'NR>=s { if ($0 ~ /^#/) print; else exit }' "$f" \
           | grep -oE '[A-Z][A-Za-z]+([[:space:]]*\|[[:space:]]*[A-Z][A-Za-z]+){1,}' \
           | awk -v ok="$shipped" 'BEGIN{n=split(ok,M,"|"); for(i=1;i<=n;i++) mem[M[i]]=1}
                { a=$0; gsub(/[[:space:]]*\|[[:space:]]*/,"|",a)
                  k=split(a,T,"|"); for(i=1;i<=k;i++) if (T[i] in mem) { print a; next } }' \
           | sort -u | tr '\n' ' ')"
    [ -n "$hit" ] && literal_carriers="$literal_carriers$(basename "$f")[$hit] "
  done
  [ -z "$literal_carriers" ] \
    || cf "a help window still carries a role-set LITERAL, which is a second copy of the set in a shape the initializer's matcher may not be able to rewrite: ${literal_carriers}— render it from the seam with the @ROLE_SET@ token instead"

  # ── PER MEMBER. Every arm below runs for every member of population 1, so a tool that adopts
  #    the token inherits the whole case rather than only the parts somebody remembered.
  local t tool_path help_out advertised adv_n dec_n
  dec_n="$(printf '%s\n' "$declared" | tr '|' '\n' | sed 's/[[:space:]]//g' | grep -c . || true)"
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    tool_path="$SB_WORK/scripts/$t"
    [ -f "$tool_path" ] \
      || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: $t is in the derived population but absent from the sandbox — the subject is gone."

    # ── ARM (a) THE ADVERTISED SET IS THE DECLARED SET, both directions.
    help_out="$( cd "$SB_WORK" && "./scripts/$t" --help 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] \
      || cf "($t a) --help exited $rc — a usage request must ALWAYS succeed (issue-creation.md § 3), and this one renders derived content, which is the path that can fail"
    printf '%s' "$help_out" | grep -F '@ROLE_SET@' >/dev/null \
      && cf "($t a) --help printed the @ROLE_SET@ token itself — the placeholder reached the operator unexpanded, so the tool advertises nothing at all"
    advertised="$(printf '%s\n' "$help_out" | sed -n 's/^[[:space:]]*<R> = //p' | head -1)"
    [ -n "$advertised" ] \
      || _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: $t carries the token but --help prints no '<R> = ' line, so there is no advertised set to compare and every arm below would pass over nothing."

    # Compared as SETS, on normalized whitespace: the presentation may legitimately pad with
    # spaces, and the defect was never about presentation — it was about MEMBERSHIP.
    adv_n="$(printf '%s\n' "$advertised" | tr '|' '\n' | sed 's/[[:space:]]//g' | grep -c . || true)"
    diff <(printf '%s\n' "$advertised" | tr '|' '\n' | sed 's/[[:space:]]//g' | grep . | sort) \
         <(printf '%s\n' "$declared"   | tr '|' '\n' | sed 's/[[:space:]]//g' | grep . | sort) >/dev/null 2>&1 \
      || cf "($t a) --help advertises a role set that is not the one this project declares. advertised ($adv_n): '$advertised' — declared ($dec_n): '$declared'. The usage text is where an operator learns what is legal, so this is a tool lying about itself"

    # ── ARM (b) THE CONSEQUENCE, not the text: a withdrawn role is REFUSED, a declared one is not.
    #    The invocation is DECLARED per tool, never guessed: a guessed one fails on arity and
    #    every "it refused" passes vacuously. The dispatch sits outside any command substitution
    #    because `_fixture_die` inside `$( … )` exits only the subshell. `--role` is last so the
    #    role is appended.
    local r probe_out kept
    local -a probe_cmd
    kept="$(printf '%s' "$declared" | cut -d'|' -f1)"
    case "$t" in
      move-issue.sh) probe_cmd=(./scripts/move-issue.sh SBX-001 in_progress --note n --role) ;;
      # subtask.sh validates --role before resolving the subtask tree, so a nonexistent tree
      # still reaches the whitelist.
      subtask.sh)    probe_cmd=(./scripts/subtask.sh move SBX-001-s1 in_progress --note n --role) ;;
      # register-commit.sh validates --role BEFORE kwt_resolve/the worktree, so a placeholder
      # path still reaches the whitelist untouched.
      register-commit.sh) probe_cmd=(./scripts/register-commit.sh --message n a-placeholder-path.md --role) ;;
      # drift-ack.sh validates --reason, then --role, before it reads the sha or the trunk.
      drift-ack.sh)  probe_cmd=(./scripts/drift-ack.sh 0000000 --reason n --role) ;;
      *) _fixture_die "case_help_advertises_exactly_what_the_role_arm_accepts: '$t' joined the derived population and no invocation is declared for it. Add its arm — a case that cannot exercise a member knows nothing about it." ;;
    esac
    probe_out="$( cd "$SB_WORK" && "${probe_cmd[@]}" "$kept" 2>&1 || true )"
    printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
      && cf "($t b) it refused '$kept', a member of the set this project just declared — its whitelist was not stamped, and --help now advertises a role the tool rejects"
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      # The ADVERTISED set, not the whole help text: the header's examples name a concrete role
      # (labelled as an example value) and would redden here.
      printf '%s\n' "$advertised" | tr '|' '\n' | sed 's/[[:space:]]//g' | grep -x "$r" >/dev/null \
        && cf "($t b) the advertised set still names '$r', which this project's declared set does not contain — a second copy of the set, in a shape the stamper's matcher cannot produce and therefore cannot rewrite"
      probe_out="$( cd "$SB_WORK" && "${probe_cmd[@]}" "$r" 2>&1 || true )"
      printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
        || cf "($t b) it did NOT refuse '$r', a role this project no longer declares — the whitelist was not stamped, or the arm was never reached: $(printf '%s' "$probe_out" | tr '\n' '|' | cut -c1-160)"
    done <<WITHDRAWN_EOF
$withdrawn
WITHDRAWN_EOF

    # ── ARM (c) THE DEGRADATION IS HONEST: with the library or the hook absent, --help still
    #    succeeds (issue-creation.md § 3) and NAMES the seam, never guessing the shipped set.
    #    The pass count is derived from the loop's own list.
    local d keep c_i=0 c_n
    local -a c_seams=(scripts/lib/role-set.sh scripts/githooks/commit-msg)
    c_n=${#c_seams[@]}
    for d in "${c_seams[@]}"; do
      c_i=$(( c_i + 1 ))
      keep="$SB_TMP/$(basename "$d").keep"
      cp "$SB_WORK/$d" "$keep" 2>/dev/null || { _control_did_not_run "stash $d to remove it"; continue; }
      rm -f "$SB_WORK/$d"
      out="$( cd "$SB_WORK" && "./scripts/$t" --help 2>&1 )"; rc=$?
      [ "$rc" -eq 0 ] \
        || cf "($t c, pass $c_i of $c_n, $d absent) --help exited $rc — a usage request must always succeed, and this is the path arm (a) put a dependency on"
      # The message reports the operand the assertion read, with its byte length: with the seam
      # removed there may be no `<R> = ` line to extract.
      printf '%s\n' "$out" | grep 'ROLE_PREFIXES' >/dev/null \
        || cf "($t c, pass $c_i of $c_n, $d absent) --help does not NAME the seam the role set comes from — it degraded to something that tells the operator nothing about where to look. It printed ${#out} byte(s): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
      printf '%s\n' "$out" | grep -F -- "$shipped" >/dev/null \
        && cf "($t c, pass $c_i of $c_n, $d absent) --help printed the KIT'S SHIPPED set — it guessed, and a guess that is right about the kit and wrong about this project is the exact defect this case is named for"
      cp "$keep" "$SB_WORK/$d"; chmod +x "$SB_WORK/$d" 2>/dev/null || true
    done

    # ── THE REDDENING CONTROL, PER MEMBER: re-plant the original defect, the padded shipped-set
    #    literal in the header. Arm (a)'s comparison must fire (instruments.md § A.2).
    local padded n_leg ctl_adv
    padded="$(printf '%s' "$shipped" | sed 's/|/ | /g')"
    n_leg="$(grep -c '<R> = ' "$tool_path" || true)"
    if [ "$n_leg" != "1" ]; then
      _control_did_not_run "locate exactly one '<R> = ' line in $t to overwrite (found $n_leg)"
    else
      # Written by position (index/substr interprets nothing, so `|` survives) and back through
      # `cat >`, which keeps the executable bit; `mv` would not.
      awk -v p="$padded" '
        { i = index($0, "<R> = ")
          if (i) print substr($0, 1, i + 5) p
          else   print }' "$tool_path" > "$SB_TMP/ctl.$t" \
        && cat "$SB_TMP/ctl.$t" > "$tool_path"
      if ! grep -qF -- "$padded" "$tool_path"; then
        _control_did_not_run "plant the padded shipped set into $t's header (the substitution matched nothing)"
      else
        [ -x "$tool_path" ] \
          || _control_did_not_run "keep $t executable across the plant (the control broke its own subject)"
        ctl_adv="$( cd "$SB_WORK" && "./scripts/$t" --help 2>&1 | sed -n 's/^[[:space:]]*<R> = //p' | head -1 )"
        diff <(printf '%s\n' "$ctl_adv"  | tr '|' '\n' | sed 's/[[:space:]]//g' | grep . | sort) \
             <(printf '%s\n' "$declared" | tr '|' '\n' | sed 's/[[:space:]]//g' | grep . | sort) >/dev/null 2>&1 \
          && cf "($t control) the padded shipped-set literal was planted back into the header and arm (a) still saw the declared set — the comparison is reading something other than what --help prints, and it cannot see the defect it is named for"
      fi
    fi
  done <<TOOLS_EOF
$tools
TOOLS_EOF

  finish "every shipped tool that PROMISES to render the role set from the seam advertises EXACTLY the set this project declares ($dec_n member(s)) and refuses every member it does not — population DERIVED from the @ROLE_SET@ token rather than listed ($(printf '%s' "$tools" | tr '\n' ' ')), with both operands derived independently (the declared set from kit-init's own argument, the advertised set from what --help prints) so no shared expression can hide a disagreement; each member's --role probe is DECLARED per tool and an undeclared member halts the case rather than being run with guessed arguments; the usage path degrades to NAMING the seam (never guessing the shipped set) with either the library or the hook absent; NO help window anywhere under scripts/ still carries a role-set literal, full, space-padded or a partial subset out of order, with the selector first proven on a space-padded known-bad window; and re-planting the padded shipped-set literal reddens arm (a) for every member. NOT COVERED here: whether the ENFORCEMENT list is derived (case_role_enforcement_derives_and_names_its_fallback asserts that); the header EXAMPLES, which name a concrete role in the argument position and are labelled as example values rather than removed; and role sets in files with no help window at all, which this arm cannot see by construction"
  teardown
}

# =============================================================================
# CASE — the --role enforcement DERIVES the set, and when it cannot, it says so.
#
# --help and the enforcement share one authority, lib/role-set.sh. A stale literal fails in the
# PERMISSIVE direction: a withdrawn role passes the whitelist, the board moves, and the hook then
# refuses the commit, leaving uncommitted state in the shared kanban worktree.
#   (a) DERIVED — a declared role is accepted and a withdrawn one refused, on a tree narrowed
#       WITHOUT re-stamping anything.
#   (b) ANNOUNCED — with the seam unreadable the tool still enforces, and SAYS its set is a
#       fallback (process/contracts/issue-creation.md § 3).
#   (c) THE ANNOUNCEMENT IS ABSENT WHEN DERIVED, or (b) is satisfied by a tool that always
#       announces.
#   (d) THE FALLBACK IS THE PROJECT'S SET, NOT THE KIT'S — this catches the default moving
#       somewhere `kit-init --roles` cannot stamp.
# The population is derived from the announcement string, the declaration site.
#
# NOT COVERED: scripts/check-board.sh carries the same announcement (role set and trailer
# markers) but reads the hook from the ref it scans, so removing the working-tree hook does not
# reach its fallback. That needs the hook absent from the scanned ref, a fixture no case builds.
# =============================================================================
case_role_enforcement_derives_and_names_its_fallback() {
  cf_reset
  if ! has_kit_init; then skp "--role derives the declared set, and names its fallback" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "--role derives the declared set, and names its fallback" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  # ── POPULATION, DERIVED FROM THE DECLARATION SITE. `scripts/*.sh` only: a library has no output
  #    of its own, and scripts/lib/role-set.sh is where two of these tools get the wording from.
  local ann='THE KIT'"'"'S FALLBACK SET'
  local tools
  tools="$(cd "$SB_WORK/scripts" && grep -lF -- "$ann" ./*.sh 2>/dev/null | _less_own_scripts | sed 's@^\./@@' | sort)"
  [ -n "$tools" ] \
    || _fixture_die "case_role_enforcement_derives_and_names_its_fallback: no shipped tool declares a named fallback for the role set, so every arm below would pass over an empty population."

  # A NARROWING THAT REMOVES MEMBERS, so "derived" and "the kit's set" are distinguishable at all.
  local shipped="$KIT_NEUTRAL_ROLE_PREFIXES" declared='PM|Dev|Architect' out rc=0
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles "$declared" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] \
    || _fixture_die "case_role_enforcement_derives_and_names_its_fallback: kit-init --roles exited $rc, so nothing below is about a narrowed tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # THE WITHDRAWN MEMBERS ARE DERIVED, never typed — case_role_literals_are_declared scans this
  # file for `--role <Name>` literals, so a typed name would redden that case on this case's text.
  local withdrawn kept
  withdrawn="$(printf '%s\n' "$shipped" | tr '|' '\n' \
               | grep -vxF -f <(printf '%s\n' "$declared" | tr '|' '\n') || true)"
  [ -n "$withdrawn" ] \
    || _fixture_die "case_role_enforcement_derives_and_names_its_fallback: the narrowing removed no member, so 'refuses what the project withdrew' would be satisfied by either set."
  kept="$(printf '%s' "$declared" | cut -d'|' -f1)"

  local t hook="$SB_WORK/scripts/githooks/commit-msg" held="$SB_TMP/commit-msg.held274"
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    [ -f "$SB_WORK/scripts/$t" ] \
      || _fixture_die "case_role_enforcement_derives_and_names_its_fallback: $t is in the derived population but absent from the sandbox."

    # Invocation declared per tool; the die is outside any command substitution, because
    # `_fixture_die` inside `$( … )` exits only the subshell. `--role` last so the role is appended.
    local -a probe
    case "$t" in
      move-issue.sh)  probe=(./scripts/move-issue.sh SBX-001 in_progress --note n --role) ;;
      subtask.sh)     probe=(./scripts/subtask.sh move SBX-001-s1 in_progress --note n --role) ;;
      check-board.sh) probe=() ;;   # declared UNREACHABLE, not forgotten — see the span above.
      # register-commit.sh validates --role BEFORE kwt_resolve/the worktree, so a placeholder
      # path still reaches the whitelist untouched.
      register-commit.sh) probe=(./scripts/register-commit.sh --message n a-placeholder-path.md --role) ;;
      *) _fixture_die "case_role_enforcement_derives_and_names_its_fallback: '$t' declares a named fallback and no invocation is declared for it. Add its arm — a case that cannot exercise a member knows nothing about it." ;;
    esac
    [ "${#probe[@]}" -gt 0 ] || continue

    local r probe_out
    # ── ARM (a) DERIVED, both directions, with NOTHING re-stamped since kit-init ran.
    probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$kept" 2>&1 || true )"
    printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
      && cf "($t a) refused '$kept', a member of the set this project declares — the enforcement is not reading the declared set"
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$r" 2>&1 || true )"
      printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
        || cf "($t a) did NOT refuse '$r', a role this project withdrew — this is the PERMISSIVE staleness the whitelist exists to prevent: the board moves, the hook refuses the commit afterwards, and the shared kanban worktree loses it: $(printf '%s' "$probe_out" | tr '\n' '|' | cut -c1-140)"
    done <<W274_EOF
$withdrawn
W274_EOF

    # ── ARM (c) THE ANNOUNCEMENT IS ABSENT WHILE THE SEAM IS READABLE. Ordered before (b) on
    #    purpose: it is the control that gives (b) its meaning, and it runs on the untouched tree.
    probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$kept" 2>&1 || true )"
    printf '%s' "$probe_out" | grep -F -- "$ann" >/dev/null \
      && cf "($t c) announced a fallback while the seam was READABLE — an announcement that always fires says nothing, and arm (b) below would be satisfied by it"

    # ── ARM (b) WITH THE SEAM UNREADABLE: still enforces, and NAMES the fallback IN THE OUTPUT.
    cp "$hook" "$held" 2>/dev/null || { _control_did_not_run "stash the commit-msg hook for $t"; continue; }
    rm -f "$hook"
    if [ -e "$hook" ]; then
      _control_did_not_run "remove the commit-msg hook for $t (it is still there, so nothing below is about an unreadable seam)"
    else
      probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$kept" 2>&1 || true )"
      printf '%s' "$probe_out" | grep -F -- "$ann" >/dev/null \
        || cf "($t b) with the seam unreadable it did not SAY the set was a fallback — the announcement is in the file and not in the output, so an operator is told a set that is not their project's as though it were: $(printf '%s' "$probe_out" | tr '\n' '|' | cut -c1-140)"
      # STILL ENFORCES: a fallback that stopped checking would widen --role to anything once the
      # hook is gone.
      probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$(printf 'Nonexistent%s' "$$")" 2>&1 || true )"
      printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
        || cf "($t b) with the seam unreadable it accepted a role no set contains — the fallback stopped enforcing rather than enforcing a named default"

      # ── ARM (d) THE FALLBACK IS THIS PROJECT'S SET, NOT THE KIT'S: a withdrawn role is still
      #    refused, which holds only if the default is stamped where `kit-init --roles` reaches.
      while IFS= read -r r; do
        [ -n "$r" ] || continue
        probe_out="$( cd "$SB_WORK" && "${probe[@]}" "$r" 2>&1 || true )"
        printf '%s' "$probe_out" | grep -- '--role must be' >/dev/null \
          || cf "($t d) on the fallback path it accepted '$r', which this project withdrew — the default is the KIT'S set rather than this project's, so it was never stamped, and the fallback is more permissive than the literal it replaced"
      done <<W274D_EOF
$withdrawn
W274D_EOF
    fi
    cp "$held" "$hook"; chmod +x "$hook" 2>/dev/null || true; rm -f "$held"
  done <<T274_EOF
$tools
T274_EOF

  finish "the --role enforcement DERIVES this project's declared set — accepting what it declares and refusing what it withdrew on a tree narrowed with nothing re-stamped since — and when the seam is unreadable it enforces a STAMPED DEFAULT and NAMES it as a fallback in its OUTPUT, refusing both a role no set contains and a role this project withdrew, so the default is this project's rather than the kit's; the announcement is asserted ABSENT while the seam is readable, without which an unconditional announcement would satisfy the arm above it; population DERIVED from the announcement string ($(printf '%s' "$tools" | tr '\n' ' ')) with each tool's invocation DECLARED and an undeclared member halting the case. NOT COVERED, and each is a HOLE rather than an exemption: scripts/check-board.sh carries this same announcement TWICE and this case reaches NEITHER, because it reads the hook from the ref it scans rather than from the working tree, so its fallbacks remain real but unverified and want a ref-level fixture nothing here builds; and whether the hook's own list is derived, which it cannot be, being the authority"
  teardown
}

# =============================================================================
# CASE — THE ALREADY-LIVED PROBE HAS ONE AUTHORING SITE, ASSERTED AS AN EFFECT.
#
# "Sources lib/lived-probe.sh" is a label a script can satisfy while using an inline copy. So a
# fifth signal is added to the LIBRARY and BOTH consumers must see it: the initializer refuses
# naming it, and arm [g] runs naming it as its enabling condition.
#
# `_lived_signals`, the harness's own implementation, is deliberately NOT collapsed into the
# library: a fixture that asked the subject what to check would agree with it by construction.
# It establishes the pre-state only.
# =============================================================================
case_lived_probe_has_one_authoring_site() {
  cf_reset
  if ! has_kit_init; then skp "lived probe: one authoring site, both consumers" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "lived probe: one authoring site, both consumers" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox

  local lib="$SB_WORK/scripts/lib/lived-probe.sh"
  [ -f "$lib" ] \
    || _fixture_die "case_lived_probe_has_one_authoring_site: the sandbox has no scripts/lib/lived-probe.sh — there is no shared library to mutate, so nothing here can distinguish one authoring site from two."

  # A token occurring nowhere in the shipped scripts. No trailing -<digits>: build-kit.sh's
  # citation gate would read it as a change id and refuse the zip.
  local tok='LIVEDPROBE-FIFTH-SIGNAL-SENTINEL'
  # Swept over the SANDBOX's scripts minus test/, never $REAL_SCRIPTS: that holds the harness,
  # which holds the token, and a uniqueness probe over its own source always finds itself.
  [ -z "$( { find "$SB_WORK/scripts" -type f ! -path '*/test/*' -exec grep -lF "$tok" {} + 2>/dev/null || true; } )" ] \
    || _fixture_die "case_lived_probe_has_one_authoring_site: '$tok' already occurs in a sandbox script — every assertion below would be satisfiable without the plant."

  # PRE-STATE, BOTH DIRECTIONS. Without these the case passes on a signal the sandbox
  # already carried and proves nothing about the library.
  publish_sandbox
  local sig pre
  sig="$(_lived_signals)" || _fixture_die "_lived_signals died; its message is above"
  [ -z "$sig" ] \
    || _fixture_die "case_lived_probe_has_one_authoring_site: the sandbox already carries lived signal(s) — $(printf '%s' "$sig" | tr '\n' ';') — so kit-init would refuse and arm [g] would run whatever the plant did."
  pre="$(cb_run)"
  printf '%s\n' "$pre" | _cb_g_section | grep 'THIS CHECK DID NOT RUN' >/dev/null \
    || _fixture_die "case_lived_probe_has_one_authoring_site: arm [g] ALREADY runs on the unplanted sandbox, so the 'it ran' assertion below would pass without the fifth signal."

  # THE PLANT — one probe, in the LIBRARY only, in a record shape both consumers render. Each
  # step self-asserts: a perl -i whose anchor misses exits 0 and changes nothing.
  _plant_in_function "$lib" kit_lived_signals "  printf 'folder|$tok|1\n'" \
    "case_lived_probe_has_one_authoring_site"
  bash -n "$lib" \
    || _fixture_die "case_lived_probe_has_one_authoring_site: the mutated lived-probe.sh no longer parses — both consumers would fail to LOAD it, and this case would be measuring a load failure while reporting on a shared probe."
  # Publish after the mutation: kit-init refuses uncommitted changes to tracked files, which
  # would replace the refusal this case reads.
  publish_sandbox

  local out rc=0 before after out2
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix ZZZ --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -ne 0 ] \
    || cf "(initializer) kit-init did not refuse on a signal the shared probe emits — it is not deriving already-lived from the library: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null \
    || cf "(initializer) kit-init refused without naming the already-lived class: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F "$tok" >/dev/null \
    || cf "(initializer) the refusal did not name the library's fifth signal — kit-init still carries its own inline copy of the probe: $(printf '%s' "$out" | tr '\n' '|')"
  after="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$before" = "$after" ] || cf "HEAD moved during a refusal"

  out2="$(cb_run)"
  printf '%s\n' "$out2" | grep '^\[g\]' >/dev/null \
    || cf "no [g] section — the arm is absent, which no other assertion here can detect"
  printf '%s\n' "$out2" | _cb_g_section | grep 'THIS CHECK DID NOT RUN' >/dev/null \
    && cf "(arm) arm [g] did not run on a signal the shared probe emits — it still re-derives the set itself: $out2"
  printf '%s\n' "$out2" | _cb_g_section | grep -F "$tok" >/dev/null \
    || cf "(arm) arm [g] ran but did not name the library's fifth signal as its enabling condition — the two consumers are not reading one probe: $out2"

  finish "lived probe: a fifth signal added to scripts/lib/lived-probe.sh reaches BOTH consumers — kit-init refuses naming it, arm [g] is enabled by it (one authoring site, asserted as an effect)"
  teardown
}

case_kit_init_with_no_origin_names_the_remotes_there_are_and_kwt_remote() {
  cf_reset
  local L="kit-init.sh, in a repository whose remote is not called origin, names the remotes there are and KWT_REMOTE, and the printed export completes day one over that remote"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc cmd
  git -C "$SB_WORK" remote rename origin upstream >/dev/null 2>&1 && git -C "$SB_WORK" remote set-head upstream "$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "${FUNCNAME[0]}: the remote was not renamed"
  rc=0; out="$(env -u KWT_REMOTE "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "a repository with no origin exited $rc, want the refusal's 1"
  printf '%s\n' "$out" | grep -F "no 'origin' remote" | grep -F 'upstream' >/dev/null || cf "the refusal does not name the remote there is: $(printf '%s\n' "$out" | grep -F "remote" | head -2 | tr '\n' '|' | cut -c1-300)"
  cmd="$(printf '%s\n' "$out" | sed -n 's/^ *\(export KWT_REMOTE=.*\)$/\1/p' | sed -n '1p')"
  if [ -z "$cmd" ]; then cf "the refusal prints no export of KWT_REMOTE on a line of its own"; finish "$L"; teardown; return; fi
  rc=0; out="$(eval "$cmd" && "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "after '$cmd' day one did not complete (rc=$rc): $(printf '%s' "$out" | grep -E '✗|•' | head -4 | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$(git -C "$SB_WORK" ls-remote upstream "refs/heads/$SB_TRUNK" | cut -f1)" ] || cf "day one's commits are not on upstream's trunk"
  finish "$L"
  teardown
}

case_kit_init_refuses_lived_board() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: refuses a repo that has already lived" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: refuses a repo that has already lived" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  seed_issue todo SBX-500 lived chore "A card already on the board"
  publish_sandbox

  local before out rc after
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix ZZZ --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "kit-init ran against a board carrying an issue file (it must refuse)"
  printf '%s\n' "$out" | grep 'already lived' >/dev/null || cf "the refusal did not name the class: $out"
  printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null || cf "the refusal did not state that nothing was written"
  # THE REFUSAL MUST BE FOR THE RIGHT REASON: 'already lived' matches any of kit-init's lived
  # signals. This case plants only an issue file, so it asserts THAT bullet and the ABSENCE of
  # the stamp-receipt bullet (a sandbox that was not neutralized carries the adopter's stamp).
  printf '%s\n' "$out" | grep 'progress/todo/ carries 1 issue file' >/dev/null \
    || cf "the refusal did not name the planted issue file as the lived signal — it may have refused for a different reason: $out"
  printf '%s\n' "$out" | grep "$KIT_STAMP_MARK" >/dev/null \
    && cf "the refusal cited kit-init's own stamp receipt as a lived signal — the sandbox was not neutralized, so this case is measuring the wrong signal: $out"
  after="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$before" = "$after" ] || cf "HEAD moved during a refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "the tree was modified during a refusal"
  grep -q 'ISSUE_PREFIX:-ZZZ' "$SB_WORK/scripts/config.sh" && cf "config.sh was stamped during a refusal"

  finish "kit-init: refuses a repo that has already lived, and writes nothing"
  teardown
}

# =============================================================================
# CASE — kit-init.sh --project-name refuses what it cannot stamp, and ONLY that.
#
# bash processes quoting inside the `word` of `${VAR:-word}` even when double-quoted, so an
# apostrophe in the stamped PROJECT_NAME opens a string that runs to end of file, and every
# script that sources config.sh dies.
#
# The negative control matters most: an ordinary two-word name must stamp, mint and self-check
# green, or a blanket refusal would pass. The refused set is re-derived by EXECUTION: each
# candidate character goes through the real substitution expression, read out of kit-init.sh,
# and is hostile if config.sh then fails to parse or the value read back differs. The validator
# must refuse exactly the hostile set.
# =============================================================================
case_kit_init_project_name_refusal() {
  cf_reset
  if ! has_kit_init; then skp "kit-init --project-name: refuses what it cannot stamp" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init --project-name: refuses what it cannot stamp" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  local out rc before after

  # --- (a) THE DERIVATION. Re-measure which characters are hostile, using the real
  # stamping expression lifted out of kit-init.sh so a change to that line is felt here.
  local stamp_sed probe hostile safe got line
  stamp_sed="$(grep -m1 -F 's|^PROJECT_NAME=.*|PROJECT_NAME=' "$SB_WORK/scripts/kit-init.sh")"
  [ -n "$stamp_sed" ] \
    || _fixture_die "case_kit_init_project_name_refusal: could not find the PROJECT_NAME stamping line in kit-init.sh — the derivation below would measure nothing and the case would pass vacuously."
  probe="$SB_TMP/pn-probe"; mkdir -p "$probe"
  hostile=""; safe=""
  local code c nn
  for code in 32 34 36 38 39 92 96 124 125 45 46 97 65 48 44 40; do
    c="$(printf "\\$(printf '%03o' "$code")")"
    nn="A${c}B"
    printf 'PROJECT_NAME="${PROJECT_NAME:-<project name>}"\nX=1\n' > "$probe/config.sh"
    if ! sed -i.bak -e "s|^PROJECT_NAME=.*|PROJECT_NAME=\"\${PROJECT_NAME:-${nn}}\"|" "$probe/config.sh" 2>/dev/null; then
      hostile="$hostile$c"; continue          # the substitution itself aborted
    fi
    if ! bash -n "$probe/config.sh" 2>/dev/null; then
      hostile="$hostile$c"; continue          # config.sh is no longer sourceable
    fi
    got="$( ( unset PROJECT_NAME; . "$probe/config.sh" >/dev/null 2>&1; printf '%s' "${PROJECT_NAME:-}" ) )"
    if [ "$got" = "$nn" ]; then safe="$safe$c"; else hostile="$hostile$c"; fi
  done
  [ -n "$hostile" ] \
    || _fixture_die "case_kit_init_project_name_refusal: the derivation found NO hostile character among its candidates — the probe is broken, and every assertion below would be vacuous."
  [ -n "$safe" ] \
    || _fixture_die "case_kit_init_project_name_refusal: the derivation found NO safe character — the probe is broken, and the narrowness assertion below would be vacuous."

  # --- (b) the validator agrees with the derivation, character for character.
  # Run OUT OF THE SHIPPED SCRIPT, never a copy: a paraphrase stays green through any edit.
  local vfn
  vfn="$(sed -n '/^validate_project_name() {$/,/^}$/p' "$SB_WORK/scripts/kit-init.sh")"
  [ -n "$vfn" ] \
    || cf "kit-init.sh declares no validate_project_name() — --project-name is unvalidated again"
  if [ -n "$vfn" ]; then
    local i n
    n="${#hostile}"; i=1
    while [ "$i" -le "$n" ]; do
      c="${hostile:$((i-1)):1}"
      if ( eval "$vfn"; validate_project_name "A${c}B" ) >/dev/null 2>&1; then
        cf "validate_project_name ACCEPTS '$c', which the derivation just measured as hostile (it breaks or corrupts the stamped config.sh)"
      fi
      i=$(( i + 1 ))
    done
    n="${#safe}"; i=1
    while [ "$i" -le "$n" ]; do
      c="${safe:$((i-1)):1}"
      if ! ( eval "$vfn"; validate_project_name "A${c}B" ) >/dev/null 2>&1; then
        cf "validate_project_name REFUSES '$c', which the derivation just measured as safe — the refusal is wider than the defect"
      fi
      i=$(( i + 1 ))
    done
    ( eval "$vfn"; validate_project_name "A
B" ) >/dev/null 2>&1 \
      && cf "validate_project_name accepts an embedded newline, which aborts the substitution"
  fi

  # --- (c) THE POSITIVE. The real invocation, with the real name that found this.
  local hostile_name hn_pre expect_pos _sq
  _sq="'"                       # one apostrophe, held in a variable so no line below has to
                                # escape it inside a double-quoted string.
  hostile_name="The Old Bell${_sq}s Rota"
  # DERIVED, not typed, then checked against the name: a wrong column would fail for a reason
  # nobody could read.
  hn_pre="${hostile_name%%${_sq}*}"
  expect_pos=$(( ${#hn_pre} + 1 ))
  [ "${hostile_name:$((expect_pos-1)):1}" = "$_sq" ] \
    || _fixture_die "case_kit_init_project_name_refusal: the derived apostrophe position ($expect_pos) does not point at an apostrophe in '$hostile_name' — the POSITION assertion below would compare against the wrong column."
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "$hostile_name" 2>&1)"; rc=$?
  [ "$rc" -eq 2 ] || cf "--project-name with an apostrophe exited $rc; an illegal invocation is exit 2 (process/contracts/issue-creation.md § 3): $out"
  printf '%s\n' "$out" | grep -F 'apostrophe' >/dev/null \
    || cf "the refusal did not NAME the offending character: $out"
  printf '%s\n' "$out" | grep -F "position $expect_pos" >/dev/null \
    || cf "the refusal did not name the offending character's POSITION (expected position $expect_pos): $out"
  # It refused BEFORE writing, which is the whole point of doing it at parse time.
  after="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$before" = "$after" ] || cf "HEAD moved during a --project-name refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "the tree was modified during a --project-name refusal"
  grep -q 'ISSUE_PREFIX:-SBX' "$SB_WORK/scripts/config.sh" \
    && cf "config.sh was stamped during a --project-name refusal — it refused too late"

  # --- (d) THE NEGATIVE, and it is the one that proves the refusal is narrow.
  # An ordinary name must initialize, stamp and mint as the unflagged happy path does.
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "The Old Bell Rota" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "a --project-name with no hostile character was REFUSED (exit $rc) — the refusal is a blanket one: $out"
  printf '%s\n' "$out" | grep 'kit-init COMPLETE and PROVEN' >/dev/null \
    || cf "the clean --project-name run did not reach COMPLETE and PROVEN: $out"
  printf '%s\n' "$out" | grep '✗' >/dev/null && cf "a self-check assertion failed on the clean --project-name run: $out"
  printf '%s\n' "$out" | grep "id: SBX-000" >/dev/null \
    || cf "the clean --project-name run did not mint the scratch card: $out"
  # The name actually landed, and config.sh still sources.
  grep -qF 'PROJECT_NAME:-The Old Bell Rota' "$SB_WORK/scripts/config.sh" \
    || cf "the clean --project-name was not stamped into scripts/config.sh"
  bash -n "$SB_WORK/scripts/config.sh" \
    || cf "scripts/config.sh does not parse after a clean --project-name run"
  got="$( ( unset PROJECT_NAME; . "$SB_WORK/scripts/config.sh" >/dev/null 2>&1; printf '%s' "${PROJECT_NAME:-}" ) )"
  [ "$got" = "The Old Bell Rota" ] \
    || cf "sourcing the stamped config.sh yields PROJECT_NAME='$got', not the name that was asked for"

  finish "kit-init --project-name: refuses every character measured hostile, accepts every one measured safe, and a clean name still initializes and mints"
  teardown
}

# =============================================================================
# CASE — THE PREFLIGHT'S `Next:` RE-RUN LINE REPEATS THE ARGUMENTS IT WAS GIVEN, AND NO ARGUMENT
# IT WAS NOT. A run with no arguments prints the bare command; a run with some prints them quoted,
# so the line can be pasted. The control is the same refusal reached WITH an argument.
# =============================================================================
case_kit_init_next_line_repeats_only_the_arguments_given() {
  cf_reset
  local L="kit-init: the preflight's Next: re-run line is the bare command after a no-argument run, and carries the arguments after a run that had some"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  local out rc line
  rc=0; out="$( cd "$SB_WORK" && ./scripts/kit-init.sh 2>&1 </dev/null )" || rc=$?
  [ "$rc" -eq 2 ] || cf "kit-init with no arguments exited $rc; a missing required option exits 2: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|')"
  line="$(printf '%s\n' "$out" | grep -A1 'Next: fix the above' | tail -n 1 | sed -E 's/^[[:space:]]+//')"
  [ -n "$line" ] || cf "(control) no 'Next: fix the above' line was printed, so the re-run line could not be judged: $(printf '%s\n' "$out" | tail -5 | tr '\n' '|')"
  [ "$line" = "./scripts/kit-init.sh" ] \
    || cf "after a no-argument run the re-run line is '$line', want the bare ./scripts/kit-init.sh — an empty quoted argument is one the person never gave"

  rc=0; out="$( cd "$SB_WORK" && ./scripts/kit-init.sh --prefix SBX 2>&1 </dev/null )" || rc=$?
  line="$(printf '%s\n' "$out" | grep -A1 'Next: fix the above' | tail -n 1 | sed -E 's/^[[:space:]]+//')"
  [ "$line" = "./scripts/kit-init.sh --prefix SBX" ] \
    || cf "(control) after a run given --prefix SBX the re-run line is '$line', want ./scripts/kit-init.sh --prefix SBX"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE CLOSING `Next:` NAMES THE PRD BEFORE THE FIRST ISSUE. SEED step 6 mints PRD-001 from a
# real PM session and step 7 mints the first issue from its stories; a closing line that goes
# straight to new-issue.sh skips step 6. The literal first id stays: next-id.sh refuses on an empty
# board, so the first mint still needs it.
# =============================================================================
case_kit_init_next_line_names_the_prd_before_the_first_issue() {
  cf_reset
  local L="kit-init: the closing Next: names PRD-001 and new-prd.sh before new-issue.sh, and still prints the literal first id"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  local out rc block prd_line issue_line
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) kit-init exited $rc, so the closing block was not reached: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|')"
  # The closing block alone: the self-check above it mints a scratch card with new-issue.sh.
  block="$(printf '%s\n' "$out" | sed -n '/^  Next: /,$p')"
  [ -n "$block" ] || cf "(control) no closing '  Next: ' block was printed: $(printf '%s\n' "$out" | tail -8 | tr '\n' '|')"
  prd_line="$(printf '%s\n' "$block" | grep -n -E 'PRD-001|new-prd\.sh' | head -1 | cut -d: -f1)"
  issue_line="$(printf '%s\n' "$block" | grep -n 'new-issue\.sh' | head -1 | cut -d: -f1)"
  [ -n "$prd_line" ] || cf "the closing block never names PRD-001 or new-prd.sh: $(printf '%s\n' "$block" | tr '\n' '|')"
  [ -n "$issue_line" ] || cf "(control) the closing block no longer names new-issue.sh: $(printf '%s\n' "$block" | tr '\n' '|')"
  if [ -n "$prd_line" ] && [ -n "$issue_line" ]; then
    [ "$prd_line" -lt "$issue_line" ] \
      || cf "the closing block names new-issue.sh (line $issue_line) before the PRD (line $prd_line), so SEED step 6 reads as skippable"
  fi
  printf '%s\n' "$block" | grep -F -- '--id SBX-001' >/dev/null \
    || cf "the literal first id (--id SBX-001) is gone from the closing block: $(printf '%s\n' "$block" | tr '\n' '|')"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — a progress.md without § Log's heading is refused in preflight, before anything is written.
# The check once ran in the create step, after config.sh and the role docs were stamped: kit-init
# exited 1 with the tree half-stamped, and a re-run refused it as already lived. The control is the
# same tree with the heading added, which must initialize.
# =============================================================================
case_kit_init_refuses_progress_md_without_log_heading() {
  cf_reset
  local L="kit-init: a progress.md without a '## Log' heading is refused before anything is written, and the same tree with one initializes"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  printf '# progress.md\n\n## Notes\n' > "$SB_WORK/progress.md"
  publish_sandbox

  local out rc before
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "kit-init over a progress.md with no '## Log' heading exited $rc; a preflight refusal exits 1: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|')"
  printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null \
    || cf "the refusal was not a preflight refusal: $(printf '%s\n' "$out" | grep -m2 -E 'Error|✗' | tr '\n' '|')"
  printf '%s\n' "$out" | grep "progress.md has no '## Log' heading" >/dev/null \
    || cf "the refusal did not name the missing heading: $(printf '%s\n' "$out" | grep -m2 -E 'Error|✗|•' | tr '\n' '|')"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "HEAD moved during the refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] \
    || cf "the tree was modified during the refusal (half-stamped): $(git -C "$SB_WORK" status --porcelain | head -3 | tr '\n' '|')"

  printf '# progress.md\n\n## Log\n' > "$SB_WORK/progress.md"
  git -C "$SB_WORK" add progress.md >/dev/null 2>&1
  sbcommit -q -m "[PM] give progress.md its Log heading" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the same tree with a '## Log' heading exited $rc: $(printf '%s\n' "$out" | grep -m3 -E '✗|Error|•' | tr '\n' '|')"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — the progress.md skeleton the initializer writes where none exists is the shape process/templates/progress.skeleton.md declares.
# The shape had three homes that read differently (the shipped progress.md, the skeleton, and this initializer's own text, which named
# check-board.sh and archive-progress.sh where the others say the drift report and the log rotation). The skeleton is the declared
# shape, with two blanks (the drift-report command and the log-rotation command) that this initializer fills; the expected text is
# derived from it here, so a rewording of either side reds this case rather than drifting.
# =============================================================================
_ki_skeleton_text() {   # <skeleton file> <prefix> — the text the initializer must write: no comment blocks, the blanks filled, blank runs squeezed
  awk '
    /^<!--/ { if ($0 !~ /-->/) inc = 1; next }
    inc { if ($0 ~ /-->/) inc = 0; next }
    { print }' "$1" \
    | sed -e 's|<your drift-report command>|./scripts/check-board.sh|' -e 's|<your log-rotation command>|./scripts/archive-progress.sh|' -e "s|<PREFIX>|$2|g" \
    | awk 'NF { started = 1 } started && (NF || !blank) { print } { blank = !NF }'
}

case_kit_init_writes_the_progress_md_shape_the_skeleton_declares() {
  cf_reset
  local L="kit-init: with no progress.md it writes the shape process/templates/progress.skeleton.md declares (its two command blanks filled), not a second wording of it"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local skel="$REAL_REPO_ROOT/process/templates/progress.skeleton.md"
  [ -f "$skel" ] || { skp "$L" "process/templates/progress.skeleton.md absent"; return; }
  kit_init_sandbox
  rm -f "$SB_WORK/progress.md"
  publish_sandbox

  local out rc want got
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || _control_did_not_run "initialize a tree with no progress.md (exit $rc: $(printf '%s\n' "$out" | grep -m3 -E '✗|Error|•' | tr '\n' '|'))"
  printf '%s\n' "$out" | grep 'progress.md: skeleton written' >/dev/null || _control_did_not_run "reach the heredoc that writes progress.md (the run did not say it wrote the skeleton)"
  want="$(_ki_skeleton_text "$skel" SBX)"
  got="$(awk 'NF { started = 1 } started && (NF || !blank) { print } { blank = !NF }' "$SB_WORK/progress.md")"
  [ -n "$want" ] || _control_did_not_run "derive the expected text from the skeleton"
  [ "$got" = "$want" ] || cf "the written progress.md differs from the skeleton's shape; first differing lines: $(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") | grep -E '^[<>]' | head -4 | cut -c1-110 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — an ARCHIVE.md without the exact `## Archived` heading is refused in preflight, before
# anything is written. archive.sh inserts each line beneath that heading; the check sat in the
# create step, after config.sh and the role docs were stamped, and ended the run with the tree
# half-stamped and no route. The control is the same tree with the heading, which must initialize.
# =============================================================================
case_kit_init_refuses_archive_md_without_archived_heading() {
  cf_reset
  local L="kit-init: an ARCHIVE.md without an exact '## Archived' heading is refused before anything is written, with a Next: line, and the same tree with one initializes"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  printf '# ARCHIVE.md\n\n## Archive\n' > "$SB_WORK/ARCHIVE.md"
  publish_sandbox

  local out rc before
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "kit-init over an ARCHIVE.md with no '## Archived' heading exited $rc; a preflight refusal exits 1: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|')"
  printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null \
    || cf "the refusal was not a preflight refusal: $(printf '%s\n' "$out" | grep -m2 -E 'Error|✗' | tr '\n' '|')"
  printf '%s\n' "$out" | grep "ARCHIVE.md exists but has no exact '## Archived' heading" >/dev/null \
    || cf "the refusal did not name the missing heading: $(printf '%s\n' "$out" | grep -m2 -E 'Error|✗|•' | tr '\n' '|')"
  printf '%s\n' "$out" | grep '^Next: ' >/dev/null \
    || cf "the refusal carried no Next: line: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|')"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "HEAD moved during the refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] \
    || cf "the tree was modified during the refusal (half-stamped): $(git -C "$SB_WORK" status --porcelain | head -3 | tr '\n' '|')"

  printf '# ARCHIVE.md\n\n## Archived\n' > "$SB_WORK/ARCHIVE.md"
  git -C "$SB_WORK" add ARCHIVE.md >/dev/null 2>&1
  sbcommit -q -m "[PM] give ARCHIVE.md its Archived heading" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the same tree with a '## Archived' heading exited $rc: $(printf '%s\n' "$out" | grep -m3 -E '✗|Error|•' | tr '\n' '|')"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — with no --project-name, the directory's name is validated as the flag's value is.
# The fallback once skipped validate_project_name: a directory named `The Bell & Rota` stamped
# config.sh with its own PROJECT_NAME line spliced in at the `&`, and kit-init committed and
# pushed it. The control is the same directory with --project-name, which must initialize.
# =============================================================================
case_kit_init_directory_name_is_validated() {
  cf_reset
  local L="kit-init: with no --project-name, a directory name it cannot stamp is refused before anything is written, and --project-name gets past it"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox "The Bell & Rota"
  publish_sandbox

  local out rc before
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)" || rc=$?
  [ "$rc" -eq 1 ] || cf "kit-init in a directory named 'The Bell & Rota', with no --project-name, exited $rc; a preflight refusal exits 1: $out"
  printf '%s\n' "$out" | grep -F 'ampersand at position 10' >/dev/null \
    || cf "the refusal did not name the character and its position: $out"
  printf '%s\n' "$out" | grep -F 'pass --project-name' >/dev/null \
    || cf "the refusal did not name the flag that gets past it: $out"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "HEAD moved during the refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "the tree was modified during the refusal"
  # Nobody typed the directory's name, and the remote is correct: no typed-name wording, no
  # remote recipe, and the re-run line carries the arguments as given.
  printf '%s\n' "$out" | grep -F 'the name you type' >/dev/null \
    && cf "the directory-name refusal says 'the name you type is the name you get' about a name nobody typed"
  printf '%s\n' "$out" | grep -F 'remote + trunk recipe' >/dev/null \
    && cf "the remote recipe was printed with the remote and trunk in order: $(printf '%s' "$out" | tail -4 | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F -- "kit-init.sh --prefix SBX --trunk $SB_TRUNK" >/dev/null \
    || cf "the re-run line does not carry the arguments given: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  # (control) a missing <remote>/HEAD does bring the recipe, with the directory's name quoted.
  git -C "$SB_WORK" remote set-head origin -d >/dev/null 2>&1
  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "The Bell and Rota" 2>&1)" || rc=$?
  printf '%s\n' "$out" | grep -F 'remote + trunk recipe' >/dev/null \
    || cf "(control) origin/HEAD unset, and the remote recipe was not printed: $(printf '%s' "$out" | tail -4 | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F 'git init --bare -q /path/to/The\ Bell\ \&\ Rota.git' >/dev/null \
    || cf "(control) the recipe does not shell-quote the directory's name: $(printf '%s\n' "$out" | grep -F 'init --bare')"
  git -C "$SB_WORK" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1

  rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --project-name "The Bell and Rota" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the same directory with --project-name exited $rc: $out"
  grep -qF 'PROJECT_NAME:-The Bell and Rota}' "$SB_WORK/scripts/config.sh" \
    || cf "(control) --project-name was not stamped into scripts/config.sh"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh --gate-command against the SHIPPED FRAME.
# The frame ships verify.sh with an EMPTY table that refuses to run, and the day-one command is
# --gate-command, so the flag must FILL the empty table rather than refuse because verify.sh
# exists.
# =============================================================================
case_kit_init_gate_fill() {
  cf_reset
  if ! has_kit_init; then skp "kit-init --gate-command: fills the shipped frame's empty table" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init --gate-command: fills the shipped frame's empty table" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  # Ship-state: empty the GATES table again (make_sandbox declared the sandbox's gate), through
  # the self-asserting helper, so a moved anchor cannot silently leave it filled.
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  local v="$SB_WORK/scripts/verify.sh" out rc
  # The shipped frame's comment that the table is empty on purpose, planted where a tree that has lived dropped it.
  grep -q 'EMPTY ON PURPOSE' "$v" \
    || { awk '{ print } /^GATES=\($/ { print "  # ── EMPTY ON PURPOSE. See the refusal note in the header. ──" }' "$v" > "$v.n" && cat "$v.n" > "$v" && rm -f "$v.n"; }
  grep -q 'EMPTY ON PURPOSE' "$v" || _fixture_die "case_kit_init_gate_fill: the frame's EMPTY ON PURPOSE comment could not be planted"
  publish_sandbox

  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo kit-init-gate-green' 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc with --gate-command against the empty frame: $out"
  printf '%s\n' "$out" | grep 'kit-init COMPLETE and PROVEN' >/dev/null || cf "no COMPLETE-and-PROVEN line: $out"
  printf '%s\n' "$out" | grep 'GATES table was empty — filled' >/dev/null || cf "kit-init did not report filling the table: $out"
  grep -qF '"gate|core|/bin/echo kit-init-gate-green"' "$v" || cf "the record did not land in verify.sh"
  grep -q '^GATES=($' "$v" || cf "the frame's GATES=( line is gone — the fill rewrote more than one line"
  grep -q 'EMPTY ON PURPOSE' "$v" && cf "the filled table still says it is EMPTY ON PURPOSE"
  [ -x "$v" ] || cf "verify.sh lost its executable bit"
  # The filled runner RUNS, and is green — the first landing has a gate to pass.
  out="$( cd "$SB_WORK" && "$v" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "the filled verify.sh exited $rc: $out"
  printf '%s' "$out" | grep 'kit-init-gate-green' >/dev/null || cf "the filled verify.sh did not run the declared command: $out"
  printf '%s' "$out" | grep 'PASS  gate' >/dev/null || cf "the summary does not name the filled gate: $out"
  out="$( cd "$SB_WORK" && "$v" --list 2>&1 )"; rc=$?
  printf '%s' "$out" | grep '1 declared gate' >/dev/null || cf "--list does not report one declared gate: $out"
  # ...and the filled file reached the trunk with the initialization commit.
  origin_file_contains "scripts/verify.sh" 'gate|core|/bin/echo kit-init-gate-green' \
    || cf "the filled verify.sh was not pushed to the trunk"

  finish "kit-init --gate-command: fills the shipped frame's empty GATES table, the runner runs green, --list counts it, and it reaches the trunk"
  teardown
}

case_kit_init_gate_and_remote_refusals() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: refuses a declared table, a '|' in the gate command, and a relative remote URL" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: refuses a declared table, a pipe in the gate command, and a relative remote" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox            # make_sandbox already DECLARED one gate in verify.sh
  publish_sandbox
  local before out rc
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  refused_clean() {  # <label> <rc> <out> <needle>
    [ "$2" -ne 0 ] || cf "$1: did not refuse"
    printf '%s\n' "$3" | grep 'NOTHING WAS WRITTEN' >/dev/null || cf "$1: the refusal did not state that nothing was written"
    printf '%s\n' "$3" | grep "$4" >/dev/null || cf "$1: the refusal did not name the cause ($4): $3"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "$1: HEAD moved during a refusal"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "$1: the tree was modified during a refusal"
  }
  # (a) a DECLARED table is never overwritten or appended to.
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo x' 2>&1)"; rc=$?
  refused_clean "(a) declared table" "$rc" "$out" 'already DECLARES a gate'
  grep -qF '/bin/echo x' "$SB_WORK/scripts/verify.sh" && cf "(a) the record was appended to a declared table"
  # (b) a '|' cannot be carried by the record format.
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command 'a | b' 2>&1)"; rc=$?
  refused_clean "(b) '|' in the command" "$rc" "$out" "contains '|'"
  # (c) a RELATIVE remote URL resolves differently from .kanban-wt/ — refuse at preflight.
  git -C "$SB_WORK" remote set-url origin "../$(basename "$SB_ORIGIN")" >/dev/null 2>&1
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  refused_clean "(c) relative remote URL" "$rc" "$out" 'RELATIVE path'
  printf '%s\n' "$out" | grep 'remote set-url' >/dev/null || cf "(c) the refusal did not print the set-url fix: $out"
  # (d) the printed fix, typed in a shell that exports CDPATH (where cd prints the folder it lands in, or lands in a like-named one), stores one
  # absolute path git can read, and the project's own.
  local rel cmd url cdp
  printf 'remotes/\n' >> "$SB_WORK/.git/info/exclude"
  for rel in remotes/o.git "remotes/a blank.git"; do
    git init -q --bare "$SB_WORK/$rel" && mkdir -p "$SB_TMP/decoy/$rel" && git -C "$SB_WORK" remote set-url origin "$rel" || _fixture_die "${FUNCNAME[0]}: no remote at $rel"
    out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"
    cmd="$(printf '%s\n' "$out" | sed -n 's/^.*Make it absolute:  //p')"
    [ -n "$cmd" ] || cf "(d) no command is printed for the remote '$rel': $out"
    for cdp in ".:$HOME" "$SB_TMP/decoy"; do
      git -C "$SB_WORK" remote set-url origin "$rel"
      ( cd "$SB_WORK" && CDPATH="$cdp" bash -c "$cmd" ) >/dev/null 2>&1 || cf "(d) the printed command failed for '$rel': $cmd"
      url="$(git -C "$SB_WORK" remote get-url origin)"
      [ "$url" = "$(cd "$SB_WORK/$rel" && pwd -P)" ] || cf "(d) under CDPATH=$cdp the printed command stored '$(printf '%s' "$url" | tr '\n' '|')' for '$rel'"
      git -C "$SB_WORK" ls-remote origin >/dev/null 2>&1 || cf "(d) git cannot read the remote '$rel' after the printed command"
    done
  done

  finish "kit-init: refuses --gate-command against a declared table (never appends), a '|' in the command, and a relative remote URL — writing nothing each time — and the command it prints for the last works under CDPATH"
  teardown
}

# =============================================================================
# CASE — kit-init.sh --prep-command DECLARES POST_MERGE_PREP ON THE SAME FOOTING AS --gate-command.
# The landing gate runs in a fresh tree of tracked files, so a project whose tests need an install step names that step on day one.
#   (a) the flag writes POST_MERGE_PREP='<C>' over the shipped empty line, once, in the working tree and on the trunk; a value with
#       shell syntax is carried byte for byte (the command is run by `sh -c`, not split into words);
#   (b) a value with a single quote or a newline, and an empty value, are refused writing nothing; so is a config.sh that already declares POST_MERGE_PREP;
#   (c) without the flag the shipped empty declaration stays, and --help names the flag and the knob.
# =============================================================================
case_kit_init_prep_command_declares_post_merge_prep() {
  cf_reset
  local L="kit-init.sh --prep-command writes POST_MERGE_PREP into scripts/config.sh (shell syntax kept byte for byte), refuses a single quote, a newline and an empty value writing nothing, leaves the empty declaration without the flag, and --help names it"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc before p='npm ci && make deps | tee deps.log; echo a\b & echo "&" $HOME'
  # The shipped empty line in place of a command this project may have declared: the flag fills an empty one, and (b) must be refused for its value.
  _kpc_no_prep() {
    { grep -v '^POST_MERGE_PREP=' "$SB_WORK/scripts/config.sh"; printf '%s\n' "POST_MERGE_PREP=''"; } > "$SB_TMP/config.sh" && cat "$SB_TMP/config.sh" > "$SB_WORK/scripts/config.sh"
  }
  # (a) the declaration
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES   # ship-state: the frame's empty table, which --gate-command fills
  _kpc_no_prep
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command /bin/echo --prep-command "$p" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) kit-init exited $rc with --prep-command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(grep -c '^POST_MERGE_PREP=' "$SB_WORK/scripts/config.sh")" = 1 ] || cf "(a) config.sh does not hold exactly one POST_MERGE_PREP line"
  grep -qxF "POST_MERGE_PREP='${p}'" "$SB_WORK/scripts/config.sh" || cf "(a) config.sh does not hold the declaration byte for byte: $(grep '^POST_MERGE_PREP=' "$SB_WORK/scripts/config.sh")"
  ( . "$SB_WORK/scripts/lib/decision-register.sh" && [ "$(kit_declared_value "$SB_WORK/scripts/config.sh" POST_MERGE_PREP)" = "$p" ] ) \
    || cf "(a) the reader the landing gate uses does not return the declared command"
  origin_fetch_or_die
  [ "$(git -C "$SB_WORK" show "origin/$SB_TRUNK:scripts/config.sh" | grep -cxF "POST_MERGE_PREP='${p}'")" = 1 ] || cf "(a) the declaration did not reach the trunk"
  printf '%s\n' "$out" | grep 'POST_MERGE_PREP' >/dev/null || cf "(a) the run's output does not say it declared POST_MERGE_PREP"
  teardown
  # (b) refusals write nothing
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES   # ship-state: the frame's empty table, which --gate-command fills
  _kpc_no_prep
  publish_sandbox
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  local bad
  for bad in "npm ci && echo 'x'" $'npm ci\nmake' ""; do
    out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command /bin/echo --prep-command "$bad" 2>&1)"; rc=$?
    [ "$rc" -ne 0 ] || cf "(b) '$(printf '%s' "$bad" | tr '\n' '|')' did not refuse"
    printf '%s\n' "$out" | grep -- '--prep-command' >/dev/null || cf "(b) '$(printf '%s' "$bad" | tr '\n' '|')': the refusal does not name --prep-command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(b) HEAD moved during a refusal"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(b) the tree was modified during a refusal"
  done
  # (d) a config.sh that already declares POST_MERGE_PREP is refused, not overwritten
  sed "s|^POST_MERGE_PREP=.*|POST_MERGE_PREP='make deps'|" "$SB_WORK/scripts/config.sh" > "$SB_TMP/config.sh" && cat "$SB_TMP/config.sh" > "$SB_WORK/scripts/config.sh"
  git -C "$SB_WORK" add scripts/config.sh >/dev/null 2>&1; sbcommit -q -m "declare a prep already" >/dev/null 2>&1
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command /bin/echo --prep-command 'npm ci' 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) --prep-command over a config.sh that already declares POST_MERGE_PREP did not refuse"
  printf '%s\n' "$out" | grep -- '--prep-command' | grep 'POST_MERGE_PREP' >/dev/null || cf "(d) the refusal does not name --prep-command and POST_MERGE_PREP: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qx "POST_MERGE_PREP='make deps'" "$SB_WORK/scripts/config.sh" || cf "(d) the existing declaration was overwritten"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(d) HEAD moved during a refusal"
  out="$("$SB_WORK/scripts/kit-init.sh" --help 2>&1)"
  printf '%s\n' "$out" | grep -- '--prep-command' >/dev/null || cf "(c) --help does not name --prep-command"
  printf '%s\n' "$out" | grep 'POST_MERGE_PREP' >/dev/null || cf "(c) --help does not name POST_MERGE_PREP"
  teardown
  # (c) control: no flag, the shipped empty declaration stays
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES   # ship-state: the frame's empty table, which --gate-command fills
  _kpc_no_prep
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command /bin/echo 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || _control_did_not_run "(c) kit-init without --prep-command exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  grep -qx "POST_MERGE_PREP=''" "$SB_WORK/scripts/config.sh" || cf "(c) without the flag, config.sh does not keep POST_MERGE_PREP=''"
  finish "$L"
  teardown
}

# =============================================================================
# kit-init's PREFLIGHT REFUSES A GATE COMMAND THAT CARRIES SHELL SYNTAX, AND --help SAYS SO
# =============================================================================
# verify.sh word-splits a declared command and runs the words: `cd . && false` is not a
# command but `cd` with four arguments, so on a shell where `cd` accepts them the gate is green
# while the command fails. The rule ("put it in a script") has to be enforced where the command
# enters, and said where an operator looks first. Each shape is one a project actually writes.
case_kit_init_refuses_a_gate_command_with_shell_syntax() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: refuses a --gate-command with shell syntax" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: refuses a --gate-command with shell syntax" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local before out rc g
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  for g in 'cd . && false' 'make; make test' 'npm test > out.txt' 'echo $HOME' '(cd app)' 'a & b' 'echo `date`' 'run\ it'; do
    out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command "$g" 2>&1)"; rc=$?
    [ "$rc" -ne 0 ] || cf "'$g': did not refuse"
    printf '%s\n' "$out" | grep 'shell syntax' >/dev/null || cf "'$g': the refusal did not name shell syntax: $out"
    printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null || cf "'$g': the refusal did not state that nothing was written"
    [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "'$g': HEAD moved during a refusal"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "'$g': the tree was modified during a refusal"
  done
  # A plain command with flags is not shell syntax: whatever else refuses it, this does not.
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command './scripts/run-tests.sh --fast' 2>&1)"; rc=$?
  printf '%s\n' "$out" | grep 'shell syntax' >/dev/null && cf "a plain command with a flag was refused as shell syntax: $out"
  out="$("$SB_WORK/scripts/kit-init.sh" --help 2>&1)"
  printf '%s\n' "$out" | grep 'shell syntax' >/dev/null || cf "--help is silent about shell syntax in --gate-command"

  finish "kit-init: refuses a --gate-command carrying shell syntax (&&, ;, redirection, \$, parentheses, &, backtick, backslash) writing nothing, accepts a plain command with flags, and --help says so"
  teardown
}

# =============================================================================
# kit-init REFUSES, BEFORE WRITING OR PUSHING ANYTHING, A KIT THAT IS NOT AT ITS REPOSITORY'S ROOT
# =============================================================================
# The kit in mono/tools/kit of a larger repository used to run its steps against the enclosing
# repository: commits pushed, the hooks path rewritten, then a self-check failure. The operand is a
# second repository enclosing the kit, with its own hooks path and its own bare remote; what must not
# change is that repository's history, its remote and its configuration.
case_kit_init_refuses_a_kit_inside_a_repo_subdirectory() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: refuses a kit that is not at the repository root" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: refuses a kit that is not at the repository root" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local outer="$SB_TMP/mono" bare="$SB_TMP/mono-origin.git" out rc heads_before
  git init --bare "$bare" >/dev/null 2>&1
  git -C "$bare" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1
  git init "$outer" >/dev/null 2>&1
  git -C "$outer" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1
  git -C "$outer" config user.email "test@sandbox.invalid"
  git -C "$outer" config user.name "Sandbox Test"
  git -C "$outer" config commit.gpgsign false
  : > "$outer/README"
  git -C "$outer" add README >/dev/null 2>&1
  git -C "$outer" commit -q -m "seed the enclosing repository" >/dev/null 2>&1
  git -C "$outer" remote add origin "$bare" >/dev/null 2>&1
  git -C "$outer" push -q -u origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$outer" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$outer" config core.hooksPath .myhooks
  mkdir -p "$outer/tools"
  cp -R "$SB_WORK" "$outer/tools/kit"
  rm -rf "$outer/tools/kit/.git"
  heads_before="$(git -C "$bare" rev-list --all | wc -l | tr -d ' ')"

  out="$("$outer/tools/kit/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "kit-init did not refuse a kit that sits in a subdirectory of its repository"
  printf '%s\n' "$out" | grep 'is not the repository root' >/dev/null || cf "the refusal did not say the kit is not at the repository root: $out"
  printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null || cf "the refusal did not state that nothing was written: $out"
  [ "$(git -C "$outer" rev-list --count HEAD)" = 1 ] || cf "the enclosing repository gained commits during a refusal"
  [ "$(git -C "$bare" rev-list --all | wc -l | tr -d ' ')" = "$heads_before" ] || cf "something was pushed to the enclosing repository's remote during a refusal"
  [ "$(git -C "$outer" config core.hooksPath)" = ".myhooks" ] || cf "the enclosing repository's core.hooksPath was rewritten: $(git -C "$outer" config core.hooksPath)"

  finish "kit-init: a kit in a repository subdirectory is refused before anything is written or pushed — no commits, no push, hooks path untouched"
  teardown
}

# =============================================================================
# kit-init TAKES A host:path ssh ALIAS AS A REMOTE URL AND NEVER PRINTS A FIX THAT EVALUATES TO NOTHING
# =============================================================================
# `ghalias:foo/bar.git` resolves through ~/.ssh/config and has no `@`; it was called RELATIVE and the
# printed recipe `cd 'ghalias:foo/bar.git' && pwd -P` evaluates to an empty URL. The alias cannot be
# resolved here (ssh is replaced by `false`), so what the preflight does next is not the subject:
# only that it stops calling the URL a relative path and writes nothing.
case_kit_init_accepts_a_host_path_remote() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: a host:path remote is not a relative path" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: a host:path remote is not a relative path" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local before out rc
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  git -C "$SB_WORK" remote set-url origin 'ghalias:foo/bar.git' >/dev/null 2>&1
  out="$(GIT_SSH_COMMAND=/usr/bin/false "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  printf '%s\n' "$out" | grep 'RELATIVE path' >/dev/null && cf "a host:path remote was called a relative path: $out"
  printf '%s\n' "$out" | grep "pwd -P" >/dev/null && cf "the refusal printed a fix that evaluates to an empty URL: $out"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "HEAD moved"
  [ "$(git -C "$SB_WORK" remote get-url origin)" = 'ghalias:foo/bar.git' ] || cf "the remote URL was changed"

  finish "kit-init: a host:path ssh alias is not called a relative path and no printed fix evaluates to an empty URL"
  teardown
}

# =============================================================================
# kit-init CONFIRMS THE TRUNK AGAINST THE REMOTE'S OWN HEAD, NOT THE LOCAL REF set-head WRITES
# =============================================================================
# `git remote set-head origin develop` writes refs/remotes/origin/HEAD locally and changes nothing on
# the remote; the check read that ref, so a trunk the forge does not default to passed as agreeing.
# The operand: a remote whose HEAD is the sandbox trunk, a pushed `develop`, and a local set-head to it.
case_kit_init_confirms_the_trunk_against_the_remote_head() {
  cf_reset
  if ! has_kit_init; then skp "kit-init: the trunk is confirmed against the remote's own HEAD" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "kit-init: the trunk is confirmed against the remote's own HEAD" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local before out rc
  git -C "$SB_WORK" switch -q -c develop >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin develop >/dev/null 2>&1
  git -C "$SB_WORK" remote set-head origin develop >/dev/null 2>&1
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk develop 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "kit-init accepted a trunk the remote's own HEAD does not name"
  printf '%s\n' "$out" | grep "the remote's own HEAD" >/dev/null || cf "the refusal did not name the remote's own HEAD: $out"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "HEAD moved during a refusal"
  [ "$(git -C "$SB_ORIGIN" symbolic-ref HEAD)" = "refs/heads/$SB_TRUNK" ] || cf "the remote's HEAD was changed"

  finish "kit-init: --trunk that the remote's own HEAD does not name is refused, though a local set-head says otherwise"
  teardown
}

# =============================================================================
# kit-init IGNORES THE SECRETS ENTRIES IN AN EXISTING .gitignore; setup.sh WILL NOT SEED A .env GIT WOULD TRACK
# =============================================================================
# An adopter's own .gitignore is kept on unpack, so the kit's entries are not in it. setup.sh then
# seeded .env and printed "gitignored and never committed" while `git status` showed `?? .env`.
# (a) the entries are added by kit-init; (b) setup.sh asks git, and refuses to seed when git would
# track the file; (c) with the entry present it seeds, so (b) is not a refusal that always fires.
case_setup_refuses_to_seed_an_env_git_would_track() {
  cf_reset
  if ! has_kit_init; then skp "setup.sh: no .env is seeded where git would track it" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "setup.sh: no .env is seeded where git would track it" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  if [ ! -f "$SB_WORK/setup.sh" ]; then skp "setup.sh: no .env is seeded where git would track it" "the sandbox carries no setup.sh"; teardown; return; fi
  local out rc
  # (a) an existing .gitignore that knows nothing of the kit
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  printf 'node_modules/\n' > "$SB_WORK/.gitignore"
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) kit-init exited $rc against an existing .gitignore: $out"
  ( cd "$SB_WORK" && git check-ignore -q .env ) || cf "(a) after kit-init, git does not ignore .env"
  ( cd "$SB_WORK" && git check-ignore -q .env.local ) || cf "(a) after kit-init, git does not ignore .env.local"
  ( cd "$SB_WORK" && git check-ignore -q .env.example ) && cf "(a) after kit-init, .env.example is ignored — it is the one tracked file"
  # (b) setup.sh refuses to seed where git would track the result
  printf 'API_KEY=\n' > "$SB_WORK/.env.example"
  printf 'node_modules/\n' > "$SB_WORK/.gitignore"
  rm -f "$SB_WORK/.env"
  out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )"; rc=$?
  [ ! -e "$SB_WORK/.env" ] || cf "(b) .env was seeded although git would not ignore it"
  [ "$rc" -ne 0 ] || cf "(b) setup.sh exited 0 although it could not seed .env safely: $out"
  printf '%s\n' "$out" | grep 'never committed' >/dev/null && cf "(b) setup.sh still claims .env is never committed: $out"
  # (c) with the entry in place it seeds
  printf '.env\n' >> "$SB_WORK/.gitignore"
  out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )"
  [ -f "$SB_WORK/.env" ] || cf "(c) .env was not seeded though git ignores it: $out"

  finish "kit-init adds the secrets entries to an existing .gitignore; setup.sh refuses to seed a .env git would track, and seeds it once ignored"
  teardown
}

# =============================================================================
# kit-init's IGNORE ENTRIES ARE EACH ON THEIR OWN LINE AFTER A .gitignore WITH NO FINAL NEWLINE, AND THE
# SELF-CHECK PROVES EACH WITH git check-ignore
# =============================================================================
# An adopter's .gitignore whose last line had no newline took the first entry onto that line
# (`node_modules/.kanban-wt/`): both rules broken, and the self-check, which never asked git, passed.
# (a) such a file: every entry is in force, the adopter's own line is intact, the self-check says so;
# (b) the entries all present and still no final newline: nothing is added and the file is unchanged;
# (c) an entry present but overridden by a later line of the adopter's: the self-check fails naming it (its red);
# (d) the printed un-ignore recipe, run against such a file, writes its negation on a line of its own.
_k78_run() {   # <.gitignore bytes, printf-escaped> — a fresh day-one tree, published, then kit-init; sets the caller's out and rc
  kit_init_sandbox
  : > "$SB_WORK/.git/info/exclude"   # the sandbox's own excludes name the kanban paths and the hat file, and would hide the entries under test
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  printf "$1" > "$SB_WORK/.gitignore"
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1 </dev/null)" && rc=0 || rc=$?
}
case_kit_init_ignore_entries_hold_after_a_gitignore_with_no_final_newline() {
  cf_reset
  local T="kit-init: its ignore entries hold after a .gitignore with no final newline, and the self-check proves each"
  if ! has_kit_init; then skp "$T" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$T" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc role_rel before line
  role_rel="$(_role_rel)"
  [ -n "$role_rel" ] || { cf "(control) could not derive KIT_HAT_FILE_REL from scripts/lib/hat-file.sh"; finish "$T"; return; }

  # (a)
  _k78_run 'node_modules/'
  [ -n "$(tail -c1 "$SB_WORK/.gitignore")" ] && cf "(a) the .gitignore kit-init left still has no final newline"
  [ "$rc" -eq 0 ] || cf "(a) kit-init exited $rc after a .gitignore with no final newline: $(printf '%s\n' "$out" | grep -E '✗|refus|REFUS' | tr '\n' '|' | cut -c1-600)"
  grep -xF 'node_modules/' "$SB_WORK/.gitignore" >/dev/null || cf "(a) the adopter's own line 'node_modules/' is not intact: $(cat "$SB_WORK/.gitignore" | tr '\n' '|')"
  ( cd "$SB_WORK" && git check-ignore --no-index -q node_modules/x ) || cf "(a) node_modules/ no longer ignores node_modules/x"
  for line in .kanban-wt/x .kanban-wt.lock/x .kanban-wt.lock.reap/x "$role_rel" .progress-records/x .env .env.local; do
    ( cd "$SB_WORK" && git check-ignore --no-index -q "$line" ) || cf "(a) after kit-init, git does not ignore $line: $(cat "$SB_WORK/.gitignore" | tr '\n' '|')"
  done
  printf '%s\n' "$out" | grep -F '.gitignore — each of the kit' | grep -F 'is in force' >/dev/null \
    || cf "(a) the self-check printed no line proving the ignore entries: $(printf '%s\n' "$out" | grep -F '.gitignore' | tr '\n' '|')"
  teardown

  # (b)
  _k78_run ".kanban-wt/\n.kanban-wt.lock/\n.kanban-wt.lock.reap/\n${role_rel}\n.progress-records/\n.env\n.env.*\n!.env.example"
  [ "$rc" -eq 0 ] || cf "(b) kit-init exited $rc: $(printf '%s\n' "$out" | grep -E '✗|refus|REFUS' | tr '\n' '|' | cut -c1-600)"
  printf '%s\n' "$out" | grep -F '.gitignore: 0 entries added' >/dev/null || cf "(b) entries were added to a .gitignore that held them all: $(printf '%s\n' "$out" | grep -F '.gitignore:')"
  [ "$(tail -c1 "$SB_WORK/.gitignore")" = 'e' ] || cf "(b) a run that added nothing changed the file's last byte (a newline was written for no entry)"
  teardown

  # (c) the red of the self-check row: every line is there, and the adopter's last line overrides one
  _k78_run ".kanban-wt/\n.kanban-wt.lock/\n.kanban-wt.lock.reap/\n${role_rel}\n.progress-records/\n.env\n.env.*\n!.env.example\n!.kanban-wt/\n"
  [ "$rc" -ne 0 ] || cf "(c) kit-init exited 0 with '.kanban-wt/' overridden by a later '!.kanban-wt/'"
  printf '%s\n' "$out" | grep -F 'entries not in force' | grep -F "'.kanban-wt/'" >/dev/null \
    || cf "(c) the self-check did not name '.kanban-wt/' as not in force: $(printf '%s\n' "$out" | grep -F '.gitignore' | tr '\n' '|')"
  teardown

  # (d) the printed recipe. Its commit and push are the operator's and are not judged here: only what it writes.
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  printf 'node_modules/\n.claude/' > "$SB_WORK/.gitignore"
  git -C "$SB_WORK" add -f .claude >/dev/null 2>&1
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1 </dev/null)" && rc=0 || rc=$?
  line="$(printf '%s\n' "$out" | grep -F 'git rev-parse --show-toplevel' | grep -F '>> .gitignore' | sed 's/^ *//')"
  if [ "$rc" -eq 0 ] || [ -z "$line" ]; then
    cf "(d) kit-init did not refuse a .claude/ ignored by .gitignore with its un-ignore recipe (rc=$rc): $(printf '%s\n' "$out" | tail -8 | tr '\n' '|')"
  else
    before="$(cat "$SB_WORK/.gitignore")"
    ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || true
    grep -xF '.claude/' "$SB_WORK/.gitignore" >/dev/null || cf "(d) the recipe broke the adopter's last line '.claude/': $(cat "$SB_WORK/.gitignore" | tr '\n' '|')"
    grep -xF '!/.claude/' "$SB_WORK/.gitignore" >/dev/null || cf "(d) the recipe's negation is not a line of its own: $(cat "$SB_WORK/.gitignore" | tr '\n' '|')"
    [ "$before" != "$(cat "$SB_WORK/.gitignore")" ] || cf "(d) (control) the recipe wrote nothing, so the rows above prove nothing"
  fi
  teardown
  finish "$T"
}

# =============================================================================
# verify.sh REFUSES A DECLARED GATE THAT CARRIES SHELL SYNTAX, WHEREVER THE RECORD CAME FROM
# =============================================================================
# Gates are edited by hand after day one, so the kit-init refusal alone leaves the table open: the
# word-split `cmd=( $g_cmd )` runs `cd . && false` as `cd` with arguments and the run reports PASS.
case_verify_refuses_a_gate_with_shell_syntax() {
  cf_reset
  if [ ! -f "$REAL_SCRIPTS/verify.sh" ]; then skp "verify.sh: refuses a declared gate with shell syntax" "scripts/verify.sh absent"; return; fi
  make_sandbox
  _declare_gate 'shell|core|cd . && false'
  local out rc
  out="$( cd "$SB_WORK" && ./scripts/verify.sh --quick 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] || cf "a gate with shell syntax: verify.sh exited $rc, not 2: $out"
  printf '%s\n' "$out" | grep 'shell syntax' >/dev/null || cf "the refusal did not name shell syntax: $out"
  printf '%s\n' "$out" | grep '^Next:' >/dev/null || cf "the refusal printed no Next: route: $out"
  printf '%s\n' "$out" | grep 'PASS  shell' >/dev/null && cf "the gate with shell syntax reported PASS: $out"
  # a pipe: the word-split run echoes `ok | false` and passes
  teardown; make_sandbox; _declare_gate 'pipe|core|echo ok | false'
  out="$( cd "$SB_WORK" && ./scripts/verify.sh --quick 2>&1 )"; rc=$?
  { [ "$rc" -eq 2 ] && printf '%s\n' "$out" | grep -F 'shell syntax' >/dev/null; } || cf "(pipe) a gate 'echo ok | false' was not refused as shell syntax (rc $rc): $out"
  # control: the same table without that record is not refused for this reason
  teardown
  make_sandbox
  _declare_gate 'plain|core|/bin/echo plain-gate'
  out="$( cd "$SB_WORK" && ./scripts/verify.sh --quick 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) a plain declared gate exited $rc: $out"
  printf '%s\n' "$out" | grep 'shell syntax' >/dev/null && cf "(control) a plain command was refused as shell syntax: $out"

  finish "verify.sh: a declared gate carrying shell syntax (a pipe included) is refused with a Next: route, and a plain command still runs"
  teardown
}

# =============================================================================
# CASE — OPTION-PARSING HYGIENE across the argument-taking scripts.
# A script that takes `--help` as a slug mints a nonsense card, burns an id and prints
# "Created:", so each behaviour's exit code is asserted, not only its output:
#   • a leading '-' is NEVER a name           → refuse, rc=2
#   • -h/--help                                → usage, rc=0
#   • an unknown option                        → refuse, rc=2
# =============================================================================
case_option_parsing_hygiene() {
  cf_reset
  if ! has_issue_template; then skp "option parsing across the creation and board scripts" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  # The capability probe guards the WHOLE case: every creation script exits 1 at its template
  # check, before its argument loop, so without templates this case reports a false red (rc=1,
  # want 2) naming correct scripts. A SKIP is about the environment; a FAIL is about the subject.
  if [ ! -d "$REAL_REPO_ROOT/.claude/templates" ]; then
    skp "option parsing across the creation and board scripts" ".claude/templates absent — the creation scripts would exit 1 at their template check, before the argument loop this case is about"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  # Every site that copies .claude/ in calls the neutralizer, whether or not it reads the
  # template body.
  _kit_neutral_claude
  publish_sandbox

  local out rc
  _opt() {  # <expected-rc> <label> <script> <args…>
    local want="$1" label="$2"; shift 2
    local s="$1"; shift
    _member_removed "scripts/$s" && return 0
    out="$(cd "$SB_WORK" && "$SB_WORK/scripts/$s" "$@" 2>&1)"; rc=$?
    [ "$rc" = "$want" ] || cf "$s: $label → rc=$rc (want $want)"
  }

  local s
  for s in new-issue.sh new-bug.sh new-refactor.sh new-prd.sh; do
    _opt 0 "--help prints usage and SUCCEEDS"      "$s" --help
    _opt 2 "a leading '-' is never a <slug>"       "$s" --id
    _opt 2 "an unknown option refuses"             "$s" someslug --bogus x
  done
  # THE VALUE-TAKING OPTIONS, which the loop above never reaches: a value outside its enum, and
  # an option given LAST with no value, which must refuse naming the flag, not die on `set -u`.
  _opt 1 "--severity refuses a value outside its enum"  new-bug.sh sl --id "$SB_PREFIX-901" --severity nonsense
  _opt 2 "a value-taking option with NO value refuses, naming it" new-bug.sh sl --id "$SB_PREFIX-902" --severity
  _opt 2 "the same, on a sibling's flag"                new-refactor.sh sl --id "$SB_PREFIX-903" --target
  _member_removed scripts/new-refactor.sh || printf '%s' "$out" | grep -- '--target requires a value' >/dev/null \
    || cf "the no-value refusal did not name the option: $out"

  _opt 0 "--help prints usage and SUCCEEDS"        next-id.sh --help
  _opt 2 "an unknown option refuses"               next-id.sh --bogus
  _opt 1 "a surplus positional refuses with the creators' status" next-id.sh surplus
  printf '%s' "$out" | grep -F 'Unknown arg: surplus' >/dev/null \
    || cf "next-id.sh: the surplus-positional refusal did not name the argument: $out"
  # Every help states its exit statuses, the usage one (2) among them: seven helps once stated none, or only 0.
  for s in move-issue.sh subtask.sh archive.sh kit-init.sh release.sh next-id.sh check-board.sh; do
    [ -f "$SB_WORK/scripts/$s" ] && ! _member_removed "scripts/$s" || continue
    out="$(cd "$SB_WORK" && "$SB_WORK/scripts/$s" --help 2>/dev/null)" || true
    printf '%s\n' "$out" | grep -E '[Ee]xit(s| status| [0-9])' | grep -E '(^|[^0-9])2 (a |an |only)' >/dev/null \
      || cf "$s --help does not state its exit statuses with the usage one (2): $(printf '%s' "$out" | grep -i 'exit' | tr '\n' '|' | cut -c1-200)"
  done
  _opt 0 "--help prints usage and SUCCEEDS"        subtask.sh --help
  _opt 2 "a leading '-' is never a positional"     subtask.sh new --bogus s1 slug
  _opt 2 "an unknown option refuses"               subtask.sh new "$SB_PREFIX-999" s1 slug --bogus x
  _opt 2 "a leading '-' is never a --project-name" kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --project-name -x
  printf '%s' "$out" | grep -F -- "'-x' is not a --project-name value" >/dev/null \
    || cf "kit-init.sh: the refusal did not name the dash-leading value: $out"
  # A surplus positional exits 1 (the creators' status). The help line that says every exit 1 names its Next: must say so
  # while this refusal prints none, and it may drop the exception once the refusal gains a Next:.
  _opt 1 "a surplus positional refuses with the creators' status" kit-init.sh --prefix SBX --trunk "$SB_TRUNK" surplus
  if [ -f "$SB_WORK/scripts/kit-init.sh" ] && ! _member_removed scripts/kit-init.sh && ! printf '%s\n' "$out" | grep -F 'Next:' >/dev/null; then
    out="$(cd "$SB_WORK" && ./scripts/kit-init.sh --help 2>/dev/null | grep -i 'exit status')" || true
    printf '%s\n' "$out" | grep -F 'surplus positional' >/dev/null \
      || cf "kit-init.sh: a surplus positional prints no Next:, and its --help exit-status line does not name that exception: $(printf '%s' "$out" | cut -c1-200)"
  fi
  _opt 0 "--help prints usage and SUCCEEDS"        finish-pr.sh --help
  _opt 2 "a leading '-' is never an issue id"      finish-pr.sh --note x
  _opt 2 "a leading '-' is never an issue id"      finish-pr.sh --worktree x
  _member_removed scripts/finish-pr.sh || case "$out" in *"'--worktree' is not an issue id"*"the issue id comes first"*) : ;;
    *) cf "finish-pr.sh: the leading-'-' refusal does not say the issue id comes first: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  _opt 2 "an unknown option refuses"               finish-pr.sh "$SB_PREFIX-999" --bogus x

  # The real damage: the refusals must have created NOTHING. A refusal that
  # already wrote the file is the bug, not the fix.
  local minted
  minted="$(find "$SB_WORK/progress" "$SB_WORK/requirements" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
  [ "$minted" = "0" ] || cf "$minted item(s) were created by refused invocations"

  finish "option parsing across the creation and board scripts: a leading '-' is never a name, --help rc=0, an unknown option rc=2, a value outside a declared enum refuses, a value-taking option with no value refuses NAMING ITSELF rather than dying on an unbound positional, and no refusal creates anything"
  teardown
}

# =============================================================================
# CASE — A USAGE REQUEST SUCCEEDS WHEREVER IT STANDS (process/contracts/issue-creation.md § 3)
#
# "Answered before any argument is interpreted": a `--help` in a positional slot, after a
# subcommand or a message, in an option's VALUE slot, or with a library the operation needs
# missing, still exits 0 with the usage text, and does nothing. In a value slot the failure is
# an acceptance: a card, a stamp or a published move carrying "--help".
# =============================================================================
case_usage_request_succeeds_in_any_position() {
  cf_reset
  local L="a usage request exits 0 with its usage text in any position, in a value slot, and with card-head.sh absent"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue todo "$SB_PREFIX-804" vslot chore "Value-slot move probe"
  seed_issue dev_complete "$SB_PREFIX-805" vslot chore "Value-slot landing probe" "feature/$SB_PREFIX-805-vslot"
  publish_sandbox
  seed_branch "$SB_PREFIX-805" vslot VSLOT805.txt

  local out rc before_made head0
  before_made="$(find "$SB_WORK/progress" "$SB_WORK/requirements" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
  head0="$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK" 2>/dev/null)"
  _help_ok() {  # <label> <script> <args…>
    local label="$1"; shift
    _member_removed "scripts/$1" && return 0
    out="$(cd "$SB_WORK" && "$SB_WORK/scripts/$@" 2>/dev/null)"; rc=$?
    [ "$rc" = 0 ] || cf "$1 $label → rc=$rc (want 0)"
    printf '%s' "$out" | grep -i 'usage' >/dev/null || cf "$1 $label printed no usage text on stdout"
  }
  _help_ok "after the subcommand"          subtask.sh new --help
  _help_ok "after the subcommand"          subtask.sh move --help
  _help_ok "after the id"                  subtask.sh move "$SB_PREFIX-001-s1" --help
  _help_ok "after the slug"                new-prd.sh someslug --help
  _help_ok "after a surplus argument"      next-id.sh x --help
  _help_ok "in --project-name's value slot"  kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --project-name --help
  _help_ok "in --target's value slot"        new-refactor.sh vslot --id "$SB_PREFIX-801" --target --help
  _help_ok "in --pass's value slot"          new-refactor.sh vslot --id "$SB_PREFIX-801" --pass --help
  _help_ok "in --prd's value slot"           new-issue.sh vslot --id "$SB_PREFIX-802" --prd --help
  _help_ok "in --stories' value slot"        new-issue.sh vslot --id "$SB_PREFIX-802" --stories --help
  _help_ok "in --discovered-in's value slot" new-bug.sh vslot --id "$SB_PREFIX-803" --discovered-in --help
  _help_ok "in --note's value slot"          move-issue.sh "$SB_PREFIX-804" in_progress --role Dev --note --help
  _help_ok "in --milestone's value slot"     archive-progress.sh --milestone --help --keep-last 2
  _help_ok "in --note's value slot"          finish-pr.sh "$SB_PREFIX-805" --note --help
  _help_ok "in --branch's value slot"        finish-pr.sh "$SB_PREFIX-805" --branch --help
  mv "$SB_WORK/scripts/lib/card-head.sh" "$SB_TMP/card-head.sh"
  _help_ok "with scripts/lib/card-head.sh absent" new-prd.sh --help
  _help_ok "with scripts/lib/card-head.sh absent" subtask.sh --help
  mv "$SB_TMP/card-head.sh" "$SB_WORK/scripts/lib/card-head.sh"
  unset -f _help_ok
  git -C "$SB_WORK" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  [ "$(git -C "$SB_WORK" rev-parse "origin/$SB_TRUNK" 2>/dev/null)" = "$head0" ] \
    || cf "a usage request published to the trunk: $(git -C "$SB_WORK" log --format=%s "$head0..origin/$SB_TRUNK" 2>/dev/null | tr '\n' '|')"
  grep -q -- '--help' "$SB_WORK/scripts/config.sh" && cf "kit-init stamped '--help' into scripts/config.sh"

  local made
  made="$(find "$SB_WORK/progress" "$SB_WORK/requirements" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
  [ "$made" = "$before_made" ] || cf "$(( made - before_made )) item(s) were created by usage requests"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE SHORT NAME'S SHAPE BINDS EVERY CREATOR (process/contracts/issue-creation.md § 5).
#
# For subtask.sh a bad short name is a functional break: its create arm PUBLISHES
# `branch: feature/<ID>-<SLUG>`, and a slug with a space is not a legal ref, so the trunk carries
# a card naming a branch nobody can check out. The SUFFIX is checked too: it reaches the same
# filename and ref, and the `move` arm recovers the parent with ${ID%-s*}, so a bad suffix
# resolves to the WRONG PARENT rather than failing.
# =============================================================================
case_creation_slug_shape_is_one_rule() {
  cf_reset
  if ! has_issue_template; then skp "the short name's shape binds every creator" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -d "$REAL_REPO_ROOT/.claude/templates" ] || [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp "the short name's shape binds every creator" ".claude/templates (or SUBTASK.template.md) absent — the creators exit before the short name is read"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue todo "$SB_PREFIX-014" parent chore "Decomposition parent"
  publish_sandbox

  local bad='Bad_Slug Name' out rc=0

  # (1) new-prd.sh — the EFFECT: requirements/ untouched, so PRD-001 is not burned.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-prd.sh "$bad" 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "new-prd.sh: a short name with a space and an underscore → rc=$rc (want 2): $(printf '%s' "$out" | tr '\n' '|')"
  [ -z "$(find "$SB_WORK/requirements" -name '*.md' 2>/dev/null)" ] \
    || cf "new-prd.sh WROTE a file for a refused short name — the id is burned: $(ls -1 "$SB_WORK/requirements")"
  printf '%s' "$out" | grep 'position' >/dev/null \
    || cf "new-prd.sh's refusal does not name the offending position: $(printf '%s' "$out" | tr '\n' '|')"

  # (2) subtask.sh — the EFFECT on the TRUNK, which is where its create arm publishes.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" s1 "$bad" --title ok 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "subtask.sh new: exited 0 on a short name git itself refuses as a ref"
  origin_has_path "progress/subtasks/$SB_PREFIX-014/todo/$SB_PREFIX-014-s1-$bad.md" \
    && cf "subtask.sh PUBLISHED a card whose filename carries a space and whose branch: is not a legal git ref"
  # THE REFUSAL MUST PRECEDE THE LOCK, not merely the commit — a refusal that reached
  # kwt_bootstrap leaves the shared worktree behind for the next lane.
  [ -e "$SB_WORK/.kanban-wt" ] \
    && cf "subtask.sh reached kwt_bootstrap before refusing the short name — the refusal is not pre-mutation"

  # (3) THE SUFFIX: the other half of the same concatenation.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" 'a b' legal-name --title ok 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "subtask.sh new: exited 0 on a SUFFIX that is not s<digits> — it reaches the filename and the branch name the same way the slug does"

  # (4) THE VALUE IS ECHOED, NOT REWRITTEN INTO LEGALITY (§ 5, and config.sh's reason).
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-prd.sh "$bad" 2>&1 )" || rc=$?
  printf '%s' "$out" | grep -F -- "$bad" >/dev/null \
    || cf "the refusal does not echo the name that was typed: $(printf '%s' "$out" | tr '\n' '|')"

  # ── INSTRUMENT CHECK. Everything above is "non-zero and nothing landed", which a
  #    creator broken for ANY reason satisfies. The SAME invocations with a LEGAL short
  #    name must both succeed and both land.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-prd.sh legal-name 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) new-prd.sh rejected a LEGAL short name (rc=$rc) — this case cannot tell a slug refusal from a broken script: $(printf '%s' "$out" | tr '\n' '|')"
  [ -n "$(find "$SB_WORK/requirements" -name '*legal-name*' 2>/dev/null)" ] \
    || cf "(control) new-prd.sh minted nothing for a legal name — the refusals above prove nothing"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" s1 legal-name --title ok 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) subtask.sh new rejected a LEGAL short name and suffix (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  origin_has_path "progress/subtasks/$SB_PREFIX-014/todo/$SB_PREFIX-014-s1-legal-name.md" \
    || cf "(control) subtask.sh published nothing for a legal name — the 'did not publish' probe above is vacuous"

  finish "the short name's shape binds every creator: new-prd.sh and subtask.sh refuse a name (or a suffix) outside § 5 BEFORE minting or locking, echo what was typed rather than rewriting it, burn no id and publish nothing — and both still mint normally on legal input"
  teardown
}

# =============================================================================
# CASE — every creator builds its file beside the destination (so publishing is a rename) and
# publishes it with the umask's mode; neither a success nor a failure leaves a temp file there.
# =============================================================================
case_creators_build_beside_and_publish_with_the_umask() {
  cf_reset
  if ! has_issue_template; then skp "creators build beside the destination, umask mode" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/PRD.template.md" ]; then
    skp "creators build beside the destination, umask mode" ".claude/templates/PRD.template.md absent — new-prd.sh exits at its template check"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  publish_sandbox

  local lib="$SB_WORK/scripts/lib/card-head.sh" seen="$SB_TMP/rehead-dir" s dir args out rc mode n=920
  cp "$lib" "$SB_TMP/card-head.real"
  # 027, not 022: a hard-coded 644 fails it as surely as mktemp's 0600 does.
  for s in new-issue.sh new-bug.sh new-refactor.sh new-prd.sh; do
    _member_removed "scripts/$s" && continue
    n=$((n + 1))
    case "$s" in
      new-prd.sh) dir="$SB_WORK/requirements"; args="mode$n" ;;
      *)          dir="$SB_WORK/progress/todo"; args="mode$n --id $SB_PREFIX-$n" ;;
    esac

    # FAILURE: a re-head stub records where the file is being built, leaves its scratch file as a
    # re-head that died mid-way would, and fails.
    { cat "$SB_TMP/card-head.real"; printf 'kit_rehead_card() { dirname "$1" > %q; : > "$1.rehead"; return 1; }\n' "$seen"; } > "$lib"
    : > "$seen"
    rc=0; out="$( cd "$SB_WORK" && umask 027 && ./scripts/$s $args 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] || cf "$s: exited 0 with a failing re-head"
    [ "$(cat "$seen")" = "$dir" ] \
      || cf "$s: builds its file in '$(cat "$seen")', not beside its destination '$dir' — the publishing move is not a rename"
    [ -z "$(find "$dir" -name '.*' -type f ! -name .gitkeep 2>/dev/null)" ] \
      || cf "$s: a failed mint left a temp file in $dir: $(ls -1A "$dir" | tr '\n' ' ')"
    [ -z "$(find "$dir" -name "*mode$n*" 2>/dev/null)" ] || cf "$s: a failed mint published a file"

    # SUCCESS: the real re-head; the published file carries the umask's mode.
    cp "$SB_TMP/card-head.real" "$lib"
    rc=0; out="$( cd "$SB_WORK" && umask 027 && ./scripts/$s $args 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || { cf "$s: failed with the real re-head (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"; continue; }
    mode="$(ls -l "$dir"/*"mode$n".md 2>/dev/null | cut -c1-10)"
    [ "$mode" = "-rw-r-----" ] || cf "$s: minted '$mode' under umask 027 (want -rw-r-----)"
    [ -z "$(find "$dir" -name '.*' -type f ! -name .gitkeep 2>/dev/null)" ] \
      || cf "$s: a successful mint left a temp file in $dir: $(ls -1A "$dir" | tr '\n' ' ')"
  done

  finish "the four creators build beside the destination, publish with the umask's mode, and leave no temp file after a success or a failure"
  teardown
}

# =============================================================================
# CASE — subtask.sh new builds its card beside the destination in the kanban worktree and
# publishes it before the commit: a failed create leaves that worktree clean and publishes
# nothing; a successful one carries the umask's mode.
# =============================================================================
case_subtask_builds_beside_and_publishes_whole() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh new: built aside, published whole" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp "subtask.sh new: built aside, published whole" ".claude/templates/SUBTASK.template.md absent — subtask.sh exits at its template check"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue todo "$SB_PREFIX-014" parent chore "Decomposition parent"
  publish_sandbox

  local lib="$SB_WORK/scripts/lib/card-head.sh" seen="$SB_TMP/rehead-dir" out rc kwt dir mode dirty
  local st="progress/subtasks/$SB_PREFIX-014/todo"
  cp "$lib" "$SB_TMP/card-head.real"

  # FAILURE after the first write: the re-head stub records where the card is being built,
  # leaves its scratch file, and fails.
  { cat "$SB_TMP/card-head.real"; printf 'kit_rehead_card() { dirname "$1" > %q; : > "$1.rehead"; return 1; }\n' "$seen"; } > "$lib"
  # The stub is committed and published: subtask.sh runs only the trunk's copy of its libraries.
  _sb_publish_lib() { git -C "$SB_WORK" add scripts/lib/card-head.sh >/dev/null 2>&1 && sbcommit -q -m "[PM] stub card-head" >/dev/null 2>&1 && git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; }
  _sb_publish_lib || _fixture_die "case_subtask_builds_beside_and_publishes_whole: could not publish the stubbed card-head.sh"
  : > "$seen"
  rc=0; out="$( cd "$SB_WORK" && umask 027 && ./scripts/subtask.sh new "$SB_PREFIX-014" s1 failed --title t 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "subtask.sh new exited 0 with a failing re-head"
  kwt="$(cd "$SB_WORK/.kanban-wt" 2>/dev/null && pwd -P)"
  dir="$kwt/$st"
  [ -n "$kwt" ] || cf "(control) no kanban worktree at $SB_WORK/.kanban-wt — the failure half never reached the create"
  [ "$(cd "$(cat "$seen")" 2>/dev/null && pwd -P)" = "$dir" ] \
    || cf "subtask.sh builds its card in '$(cat "$seen")', not beside its destination '$dir'"
  dirty="$(git -C "$kwt" status --porcelain --untracked-files=all 2>&1)"
  [ -z "$dirty" ] || cf "a failed create left the kanban worktree dirty: $(printf '%s' "$dirty" | tr '\n' '|')"
  origin_has_path "$st/$SB_PREFIX-014-s1-failed.md" && cf "a failed create published its card"
  [ ! -e "$SB_WORK/.kanban-wt.lock" ] || cf "a failed create left the kanban lock held — its cleanup replaced kwt_lock's unlock"

  # SUCCESS, with --plan so every rewrite runs.
  cp "$SB_TMP/card-head.real" "$lib"
  _sb_publish_lib || _fixture_die "case_subtask_builds_beside_and_publishes_whole: could not publish the restored card-head.sh"
  rc=0; out="$( cd "$SB_WORK" && umask 027 && ./scripts/subtask.sh new "$SB_PREFIX-014" s2 made --title t --plan dev/p.md 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "subtask.sh new failed with the real re-head (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  mode="$(ls -l "$dir/$SB_PREFIX-014-s2-made.md" 2>/dev/null | cut -c1-10)"
  [ "$mode" = "-rw-r-----" ] || cf "subtask.sh minted '$mode' under umask 027 (want -rw-r-----)"
  dirty="$(git -C "$kwt" status --porcelain --untracked-files=all 2>&1)"
  [ -z "$dirty" ] || cf "a successful create left the kanban worktree dirty: $(printf '%s' "$dirty" | tr '\n' '|')"
  origin_file_contains "$st/$SB_PREFIX-014-s2-made.md" 'dev/p\.md' \
    || cf "the published card does not carry --plan — the last rewrite did not reach the commit"

  finish "subtask.sh new: built beside its destination in the kanban worktree, published before the commit, a failed create leaves the worktree clean and publishes nothing, and the card carries the umask's mode"
  teardown
}

# =============================================================================
# CASE — subtask.sh new takes an open ISSUE as its parent, nothing else
#
#   (a) a subtask id is refused, even when a parent's own slug makes <id>-*.md match a card;
#   (b) a parent in done/ is refused: the next sweep retires its tree with the new card in it;
#   (c) a subtask tree whose parent card is gone is not a parent.
# The control mints under a real parent, so the refusals are not a broken create.
# =============================================================================
case_subtask_parent_is_an_open_issue() {
  cf_reset
  if ! has_issue_template; then skp "subtask.sh new: the parent is an open issue" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp "subtask.sh new: the parent is an open issue" ".claude/templates/SUBTASK.template.md absent — subtask.sh exits at its template check"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/progress/subtasks/$SB_PREFIX-018/todo"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue in_progress "$SB_PREFIX-015" s1-rollout chore "Parent whose slug opens with s1"
  seed_issue done "$SB_PREFIX-016" landed chore "Landed parent"
  seed_issue "subtasks/$SB_PREFIX-018/todo" "$SB_PREFIX-018-s1" orphan chore "Orphaned slice"
  publish_sandbox

  local out rc st="progress/subtasks"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-015" s2 slice --title t 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) subtask.sh new under an open parent failed (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-015-s1" s1 nested --title t 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a subtask id was accepted as a parent"
  origin_has_path "$st/$SB_PREFIX-015-s1/todo/$SB_PREFIX-015-s1-s1-nested.md" && cf "(a) a tree was published under subtask id $SB_PREFIX-015-s1"

  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-016" s1 late --title t 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a parent in done/ took a new subtask"
  origin_has_path "$st/$SB_PREFIX-016/todo/$SB_PREFIX-016-s1-late.md" && cf "(b) a subtask was published under a done/ parent"

  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-018" s2 more --title t 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(c) a subtask tree with no parent card was accepted as a parent"

  finish "subtask.sh new: an open issue is a parent, and a subtask id, a done/ parent and an orphaned tree are refused"
  teardown
}

# =============================================================================
# CASE — the creation scripts check the shape of the link options they take. A malformed --prd,
# --stories or --discovered-in is a usage error (exit 2) naming the option, and writes no card;
# a well-formed value still lands.
# =============================================================================
case_creation_link_options_are_shape_checked() {
  cf_reset
  local L="new-issue.sh, new-bug.sh and subtask.sh new refuse a malformed --prd, --stories or --discovered-in with exit 2, naming the option and writing no card, and accept the shapes their usage text states"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/BUG.template.md" ]; then skp_lived "$L" ".claude/templates/BUG.template.md is absent from this tree"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  publish_sandbox
  local out rc n=0 row script slug opt val pid
  pid="$(sed -n 's/^PRD_PREFIX="${PRD_PREFIX:-\(.*\)}"/\1/p' "$SB_WORK/scripts/config.sh" | head -1)"
  [ -n "$pid" ] || pid=PRD
  # name|script|option|value|word the refusal must carry
  for row in "badprd|new-issue.sh|--prd|FOO-1|--prd" \
             "badstory|new-issue.sh|--stories|x y|--stories" \
             "badstory2|new-issue.sh|--stories|$pid-001-F1-S1,nope|--stories" \
             "badbug|new-bug.sh|--discovered-in|bad|--discovered-in" \
             "badbugprd|new-bug.sh|--prd|nope|--prd"; do
    n=$((n+1))
    slug="${row%%|*}"; row="${row#*|}"; script="${row%%|*}"; row="${row#*|}"; opt="${row%%|*}"; row="${row#*|}"; val="${row%%|*}"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/"$script" "$slug" --id "$SB_PREFIX-92$n" "$opt" "$val" 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "$script $opt '$val' exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    printf '%s' "$out" | grep -F -- "$opt" >/dev/null || cf "$script $opt '$val': the refusal does not name the option: $out"
    [ ! -e "$SB_WORK/progress/todo/$SB_PREFIX-92$n-$slug.md" ] || cf "$script $opt '$val': a card was written despite the refusal"
  done
  # new-refactor.sh takes the same options and runs the same reader; a value holding a newline is
  # refused before any substitution runs, by each script.
  if [ -f "$SB_WORK/.claude/templates/REFACTOR.template.md" ]; then
    rc=0; out="$( cd "$SB_WORK" && ./scripts/new-refactor.sh badref --id "$SB_PREFIX-614" --target t --prd FOO --stories 'x y' 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "new-refactor.sh with a malformed --prd exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ ! -e "$SB_WORK/progress/todo/$SB_PREFIX-614-badref.md" ] || cf "new-refactor.sh: a card was written despite the refusal"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/new-refactor.sh nlref --id "$SB_PREFIX-615" --target t --stories "$pid-001-F1-S1"$'\n'x 2>&1 )" || rc=$?
    [ "$rc" -eq 2 ] || cf "new-refactor.sh --stories holding a newline exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    rc=0; out="$( cd "$SB_WORK" && ./scripts/new-refactor.sh okref --id "$SB_PREFIX-616" --target t --prd n/a 2>&1 )" || rc=$?
    [ "$rc" -eq 0 ] || cf "(control) new-refactor.sh with --prd n/a exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  fi
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-issue.sh nlissue --id "$SB_PREFIX-617" --prd "$pid-001"$'\n'x 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "new-issue.sh --prd holding a newline exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-bug.sh nlbug --id "$SB_PREFIX-618" --discovered-in "$SB_PREFIX-001"$'\n'x 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "new-bug.sh --discovered-in holding a newline exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  # subtask.sh new runs the same reader on --prd and --stories, before it touches the board.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-001" s1 badsub --title t --prd FOO 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "subtask.sh new with a malformed --prd exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s' "$out" | grep -F -- "--prd" >/dev/null || cf "subtask.sh new --prd FOO: the refusal does not name the option: $out"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-001" s1 nlsub --title t --stories "$pid-001-F1-S1"$'\n'x 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "subtask.sh new --stories holding a newline exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  # The shapes the usage text states are accepted.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-issue.sh okissue --id "$SB_PREFIX-931" --prd "$pid-001" --stories "$pid-001-F1-S1,$pid-001-F2-S3" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) new-issue.sh with well-formed --prd and --stories exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-bug.sh okbug --id "$SB_PREFIX-932" --prd n/a --discovered-in "$SB_PREFIX-931" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(control) new-bug.sh with --prd n/a and a well-formed --discovered-in exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-bug.sh slicebug --id "$SB_PREFIX-977" --prd n/a --discovered-in "$SB_PREFIX-931-s1" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "new-bug.sh --discovered-in a slice id exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -F "discovered_in: $SB_PREFIX-931-s1 " "$SB_WORK/progress/todo/$SB_PREFIX-977-slicebug.md" >/dev/null 2>&1 \
    || cf "new-bug.sh --discovered-in a slice id did not write it to discovered_in:"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/new-bug.sh badslice --id "$SB_PREFIX-978" --prd n/a --discovered-in "$SB_PREFIX-931-sx" 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] || cf "(control) new-bug.sh --discovered-in a malformed slice id exited $rc, want 2"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-init.sh --help's --roles entry names BOTH routes to a role: the flag, and a line in
# process/ROLES or a file under process/roles.d/ after init. A reader of --help otherwise learns one.
# The expectation is typed here, not derived from the help it judges.
# =============================================================================
case_kit_init_roles_help_names_the_layer_files_as_the_other_route() {
  cf_reset
  local L="kit-init.sh --help's --roles entry names process/ROLES and process/roles.d/ as the way to add a role after init"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  make_sandbox
  local out entry
  out="$( cd "$SB_WORK" && ./scripts/kit-init.sh --help 2>&1 )" || true
  entry="$(printf '%s\n' "$out" | awk '/^ *--roles /{f=1; print; next} f && /^ *--[a-z]/{exit} f{print}')"
  [ -n "$entry" ] || _fixture_die "case_kit_init_roles_help_names_the_layer_files_as_the_other_route: the --roles entry was not found in --help"
  printf '%s\n' "$entry" | grep -F 'process/ROLES' >/dev/null || cf "the --roles entry does not name process/ROLES: $(printf '%s' "$entry" | tr '\n' '|')"
  printf '%s\n' "$entry" | grep -F 'process/roles.d/' >/dev/null || cf "the --roles entry does not name process/roles.d/: $(printf '%s' "$entry" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — the Next: lines and help texts name commands that run as printed, and what they check.
#   (a) verify.sh's empty-table refusal prints a kit-init.sh line with --prefix and --trunk, which
#       kit-init.sh requires; no script prints it without them; finish-pr.sh names process/contracts/verify-gate.md § 7
#       where no gate runner exists, and that section carries the line;
#   (b) finish-pr.sh's help explains --dry-run, including that it runs before the pre-merge gate;
#   (c) the manual names the first card's --id route beside next-id.sh;
#   (d) qa-gate's no-merge note does not point at a squash that subtask.sh does not make.
# =============================================================================
case_next_steps_and_help_name_what_runs() {
  cf_reset
  local L="the kit-init.sh lines of verify.sh and verify-gate.md § 7 carry --prefix and --trunk, qa-gate.sh and finish-pr.sh print none without them, finish-pr.sh names that section for a missing runner, its help explains --dry-run, the manual names the first card's --id route, and the board-property note names no squash"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  publish_sandbox
  local out rc line f

  # (a) verify.sh with an empty gate table: the sandbox copy with its gate records stripped.
  awk '/^GATES=\(/ { ing = 1 } ing && /^[[:space:]]*"/ { next } /^\)/ { ing = 0 } { print }' "$SB_WORK/scripts/verify.sh" > "$SB_TMP/verify-empty.sh" \
    && cp "$SB_TMP/verify-empty.sh" "$SB_WORK/scripts/verify.sh" && chmod +x "$SB_WORK/scripts/verify.sh"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/verify.sh 2>&1 )" || rc=$?
  case "$out" in
    *"gate table is EMPTY"*)
      line="$(printf '%s\n' "$out" | grep 'kit-init.sh' | head -1)"
      case "$line" in *--prefix*--trunk*--gate-command*) : ;; *) cf "(a) verify.sh's kit-init.sh line is not runnable as printed (kit-init.sh requires --prefix and --trunk): $line" ;; esac ;;
    *) cf "(fixture) verify.sh with its gate records stripped did not refuse on an empty table: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;;
  esac
  for f in verify.sh finish-pr.sh lib/qa-gate.sh; do
    grep -F 'kit-init.sh --gate-command' "$SB_WORK/scripts/$f" >/dev/null && cf "(a) scripts/$f still prints 'kit-init.sh --gate-command' with no --prefix or --trunk"
  done
  [ ! -f "$REAL_REPO_ROOT/setup.sh" ] || ! grep -F 'kit-init.sh --gate-command' "$REAL_REPO_ROOT/setup.sh" >/dev/null \
    || cf "(a) setup.sh still prints 'kit-init.sh --gate-command' with no --prefix or --trunk"
  grep -E '^ *"Next: .*process/contracts/verify-gate\.md § 7' "$SB_WORK/scripts/finish-pr.sh" >/dev/null || cf "(a) no Next: of finish-pr.sh names process/contracts/verify-gate.md § 7 for a missing runner"
  # the section wraps, so it is read as one line
  line="$(awk '/^## /{ s = ($0 ~ /^## 7\. /) } s' "$REAL_REPO_ROOT/process/contracts/verify-gate.md" | tr -s '\n ' ' ' | grep -o 'kit-init\.sh [^`]*' || true)"
  case "$line" in *--prefix*--trunk*--gate-command*) : ;; *) cf "(a) verify-gate.md § 7's kit-init.sh line is not runnable as printed (kit-init.sh requires --prefix and --trunk): ${line:-none}" ;; esac

  # (b) finish-pr.sh --help explains --dry-run.
  out="$( cd "$SB_WORK" && ./scripts/finish-pr.sh --help 2>&1 )" || true
  printf '%s\n' "$out" | grep -E '^#? *--dry-run:' >/dev/null || cf "(b) finish-pr.sh --help has no '--dry-run:' explanation"
  printf '%s\n' "$out" | grep -i 'pre-merge gate' | grep -i 'dry' >/dev/null || printf '%s\n' "$out" | grep -A3 -E -- '--dry-run:' | grep -i 'gate' >/dev/null || cf "(b) the --dry-run text does not say it exits before the pre-merge gate"

  # (c) the manual: next-id.sh as the id source, with the first card's route beside it.
  if [ -z "$(_tree_has_lived)" ]; then
    grep -F 'refuses on an empty board' "$REAL_REPO_ROOT/process/MANUAL.md" >/dev/null || cf "(c) process/MANUAL.md names next-id.sh as the id source with no first-card --id route"
  fi

  # (d) the board-property note.
  grep -F 'the squash below' "$SB_WORK/scripts/lib/qa-gate.sh" >/dev/null && cf "(d) lib/qa-gate.sh still points at 'the squash below', which subtask.sh does not make"

  finish "$L"
  teardown
}

case_creation_scripts_substitute_hostile_values() {
  cf_reset
  if ! has_issue_template; then skp "creation scripts substitute hostile values without executing them" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  # The SUCCESS path's substitution, which the option-parsing case (refusals only) never
  # reaches. Each value goes into a `s|…|REPL|` expression where `|` ends it, `&` is the whole
  # match and `\` escapes. An aborted substitution must leave no half-filled card on the board.
  if [ ! -d "$REAL_REPO_ROOT/.claude/templates" ] || [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ]; then
    skp "creation scripts substitute hostile values" ".claude/templates (or SUBTASK.template.md) absent — the creation scripts exit before their substitution block"
    return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue todo "$SB_PREFIX-014" parent chore "Decomposition parent"
  publish_sandbox

  local out rc card
  # A pipe: the delimiter itself, through a free-text option (the link options are shape-checked).
  if ! _member_removed scripts/new-refactor.sh; then
    out="$( cd "$SB_WORK" && ./scripts/new-refactor.sh piped --id "$SB_PREFIX-910" --target 'a|b' 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "a --target containing the sed delimiter did not succeed: rc=$rc $out"
    card="$SB_WORK/progress/todo/$SB_PREFIX-910-piped.md"
    [ -f "$card" ] || cf "the card was not created for a piped --target"
    grep -q '^target_module: a|b$' "$card" 2>/dev/null \
      || cf "the piped value did not land verbatim: $(grep '^target_module:' "$card" 2>/dev/null)"
  fi

  # An ampersand: sed's "whole match" metacharacter.
  if ! _member_removed scripts/new-refactor.sh; then
    out="$( cd "$SB_WORK" && ./scripts/new-refactor.sh amped --id "$SB_PREFIX-911" --target 'a & b' 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "a --target containing '&' did not succeed: rc=$rc $out"
    card="$SB_WORK/progress/todo/$SB_PREFIX-911-amped.md"
    grep -q '^target_module: a & b$' "$card" 2>/dev/null \
      || cf "the '&' value was corrupted rather than written: $(grep '^target_module:' "$card" 2>/dev/null)"
  fi

  # NOTHING PARTIAL IS EVER LEFT. The .bak is the tell: it only exists between the
  # first substitution and the cleanup, so one on the board means a card was being
  # edited in place where the operator can see it.
  local strays
  strays="$(find "$SB_WORK/progress" -name '*.bak' 2>/dev/null | wc -l | tr -d ' ')"
  [ "$strays" = "0" ] || cf "$strays .bak file(s) left on the board — the card is being built in place"

  # And a refusal AFTER the id validates still writes nothing.
  local before after
  before="$(find "$SB_WORK/progress" -name '*.md' | wc -l | tr -d ' ')"
  ( cd "$SB_WORK" && ./scripts/new-bug.sh refused --id "$SB_PREFIX-912" --severity nonsense ) >/dev/null 2>&1
  after="$(find "$SB_WORK/progress" -name '*.md' | wc -l | tr -d ' ')"
  [ "$before" = "$after" ] \
    || cf "a refused invocation changed the board: $before → $after item(s)"

  # ── subtask.sh: its create arm PUBLISHES, so these read the TRUNK, not the checkout.
  local st="progress/subtasks/$SB_PREFIX-014/todo"

  # (a) '&' — sed's whole-match metacharacter. The tell is not "the title is wrong": it
  #     is that the frontmatter and the H1 DISAGREE, because only one path was broken.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" s1 amped --title 'Fix A & B' 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "subtask.sh new: a --title containing '&' did not succeed: rc=$rc $(printf '%s' "$out" | tr '\n' '|')"
  origin_file_contains "$st/$SB_PREFIX-014-s1-amped.md" '^title: "Fix A & B"$' \
    || cf "subtask.sh: the '&' title was corrupted rather than written into the published card"
  origin_file_contains "$st/$SB_PREFIX-014-s1-amped.md" "^# $SB_PREFIX-014-s1 — Fix A & B\$" \
    || cf "subtask.sh: the H1 does not carry the '&' title verbatim"

  # (b) A BACKSLASH: `awk -v` performs escape processing (\t became a tab, \n split the
  #     heading), and sed_repl does not cover it, so a sed-only fix passes (a) and fails here.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" s4 backsl --title 'path C:\tmp\new' 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "subtask.sh new: a --title containing a backslash did not succeed: rc=$rc"
  origin_file_contains "$st/$SB_PREFIX-014-s4-backsl.md" '^title: "path C:\\\\tmp\\\\new"$' \
    || cf "subtask.sh: a backslash in --title was interpreted rather than kept — the frontmatter value is not literal"
  origin_file_contains "$st/$SB_PREFIX-014-s4-backsl.md" '^# .*path C:\\tmp\\new$' \
    || cf "subtask.sh: the H1 mangled the backslash — 'awk -v' processes escapes; the heading must go through ENVIRON"

  # (c) '|' — THE DELIMITER. Its durable damage is the husk, asserted below.
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-014" s2 piped --title 'a|b' 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "subtask.sh new: a --title containing the sed delimiter aborted: rc=$rc $(printf '%s' "$out" | tr '\n' '|')"
  origin_file_contains "$st/$SB_PREFIX-014-s2-piped.md" '^title: "a|b"$' \
    || cf "subtask.sh: the piped value did not land verbatim in the published card"

  # NO HUSK IN THE SHARED WORKTREE: sed's `> "$DEST"` creates the file before sed fails and
  # `reset --hard` leaves untracked files, so a zero-byte card would block that id. Look for the
  # husk itself: re-minting the id after a working run correctly refuses with "already exists".
  local husk
  husk="$( { find "$SB_WORK/.kanban-wt/progress/subtasks" -type f -name '*.md' -size 0 2>/dev/null || true; } )"
  [ -z "$husk" ] \
    || cf "a ZERO-BYTE card was left in the SHARED kanban worktree ($husk) — reset --hard does not remove it, so it blocks that subtask id until someone deletes a file by hand inside .kanban-wt/"

  finish "creation scripts (subtask.sh included): a value carrying sed's delimiter or its whole-match metacharacter lands VERBATIM in the card, no .bak is ever left on the board, and a refusal after id validation creates nothing"
  teardown
}

# =============================================================================
# CASE — THE FIRST MILE, pinned end to end.
#
#   • kit-init's printed recipe names the literal first id, AND next-id.sh still refuses on
#     that empty board. If the second half goes green by next-id.sh answering, the fix went
#     into the wrong file;
#   • creation PRINTS the push step, and the mover's not-found error NAMES the cause, proven by
#     running them in that order;
#   • a FRESHLY MINTED card reads drift-[a] clean, with an ablation control that re-creates an
#     Activity bullet declaring another column.
# =============================================================================
case_first_mile() {
  cf_reset
  if ! has_kit_init; then skp "first mile: kit-init → mint → push → move → drift-clean" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "first mile: kit-init → mint → push → move → drift-clean" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox

  local out rc f
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc: $out"

  # The printed steps open with the hat: a commit is refused without one.
  printf '%s\n' "$out" | grep -F 'Declare your hat' >/dev/null \
    || cf "kit-init's closing steps do not say to declare a hat before the first commit: $out"
  # The hat file lives in a directory a fresh tree does not have: the steps create it first.
  printf '%s\n' "$out" | grep -F 'mkdir -p .kit' >/dev/null \
    || cf "kit-init's closing steps do not say to create .kit/ before the hat file is written: $out"

  # The COMPOSITION: the printed recipe names the literal first id…
  printf '%s\n' "$out" | grep -- '--id SBX-001' >/dev/null \
    || cf "the printed next-step recipe does not name the literal first id 'SBX-001': $out"
  # …and it no longer offers next-id.sh for the FIRST mint.
  printf '%s\n' "$out" | grep 'next-id.sh' | grep -i 'after the first\|refuses' >/dev/null \
    || cf "next-id.sh is still offered without the after-the-first qualification: $out"

  # The CONTRACT is untouched: next-id.sh still refuses on the empty board.
  local nid_err nid_rc
  nid_err="$(cd "$SB_WORK" && "$SB_WORK/scripts/next-id.sh" 2>&1 1>/dev/null)"; nid_rc=$?
  [ "$nid_rc" -ne 0 ] || cf "next-id.sh answered on an EMPTY board — the id-minting refusal was weakened"
  printf '%s' "$nid_err" | grep -i 'no existing' >/dev/null || cf "next-id.sh's refusal lost its explanation: $nid_err"
  printf '%s' "$nid_err" | grep -F 'SBX-000' >/dev/null || cf "next-id.sh's refusal does not name the id kit-init's scratch card spent (SBX-000): $nid_err"

  # Follow the printed recipe VERBATIM: the first issue mints.
  out="$(cd "$SB_WORK" && "$SB_WORK/scripts/new-issue.sh" first-mile --id SBX-001 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the printed first-mint recipe failed (rc=$rc): $out"
  f="$SB_WORK/progress/todo/SBX-001-first-mile.md"
  [ -f "$f" ] || cf "the printed recipe did not create progress/todo/SBX-001-first-mile.md"
  printf '%s\n' "$out" | grep 'PUSH IT BEFORE YOU MOVE IT' >/dev/null \
    || cf "new-issue.sh does not print the push-before-you-move step: $out"
  printf '%s\n' "$out" | grep -F './scripts/register-commit.sh --role' | grep -F 'SBX-001: mint' >/dev/null \
    || cf "the push-before-you-move step does not name register-commit.sh as the route: $out"
  printf '%s\n' "$out" | grep -F 'git commit -m' >/dev/null \
    && cf "the push-before-you-move step still names a plain git commit: $out"

  # The mover's not-found error NAMES the cause.
  out="$(cd "$SB_WORK" && "$SB_WORK/scripts/move-issue.sh" SBX-001 in_progress --role PM --note x 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "the mover moved a card that was never pushed"
  printf '%s\n' "$out" | grep 'no file matching' >/dev/null || cf "the mover's error changed shape: $out"
  printf '%s\n' "$out" | grep -i 'not yet pushed' >/dev/null \
    || cf "the not-found error does not name 'minted but not yet pushed?': $out"
  printf '%s\n' "$out" | grep -F './scripts/register-commit.sh --role' >/dev/null \
    || cf "the not-found error does not name register-commit.sh as the way to publish the card: $out"
  # No "the refusal created no worktree" assertion here: kit-init's self-check has already
  # bootstrapped .kanban-wt, so it would be a false red. case_move_issue_probe asserts it.

  # The commit below is refused without a declared hat, as the printed steps (checked above) say.
  sandbox_hat_declare

  # Push, then the move composes.
  git -C "$SB_WORK" add "progress/todo/SBX-001-first-mile.md" >/dev/null 2>&1
  git -C "$SB_WORK" commit -qm "[PM] SBX-001: mint" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1

  # A freshly minted card produces NO drift-[a] finding.
  cb_a() { CLAUDE_PROJECT_DIR="$SB_WORK" "$SB_WORK/scripts/check-board.sh" --full 2>&1 \
             | awk '/^\[a\]/{a=1} a&&/^\[b\]/{exit} a{print}'; }
  out="$(cb_a)"
  printf '%s\n' "$out" | grep '⚠' >/dev/null && cf "a FRESHLY MINTED card produced a drift-[a] finding: $out"
  # ABLATION CONTROL — plant an Activity bullet DECLARING another column and the
  # comparator must fire. Without this, the assertion above is unfalsifiable.
  cp "$f" "$SB_WORK/progress/todo/SBX-002-old-shape.md"
  sed -i.bak 's/^id: SBX-001/id: SBX-002/' "$SB_WORK/progress/todo/SBX-002-old-shape.md"
  rm -f "$SB_WORK/progress/todo/SBX-002-old-shape.md.bak"
  printf -- '- 2026-01-03 [QA] Review — PASS; moved to `qa_complete/`.\n' \
    >> "$SB_WORK/progress/todo/SBX-002-old-shape.md"
  # THE PLANT MUST BE PUBLISHED: arm [a] reads the TRUNK's board, not the checkout.
  git -C "$SB_WORK" add "progress/todo/SBX-002-old-shape.md" >/dev/null 2>&1
  git -C "$SB_WORK" commit -qm "[PM] SBX-002: ablation plant" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$(cb_a)"
  printf '%s\n' "$out" | grep 'SBX-002-old-shape.md' >/dev/null \
    || cf "(control) the [a] comparator did NOT fire on a bullet declaring qa_complete — the clean result above proves nothing: $out"
  # Withdraw the plant from the trunk too, so the move below runs against the board
  # the rest of this case describes.
  git -C "$SB_WORK" rm -q "progress/todo/SBX-002-old-shape.md" >/dev/null 2>&1
  git -C "$SB_WORK" commit -qm "[PM] SBX-002: withdraw the ablation plant" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1

  # And the move itself now composes.
  out="$(cd "$SB_WORK" && "$SB_WORK/scripts/move-issue.sh" SBX-001 in_progress --role PM --note "picked up" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the move failed after the printed push step (rc=$rc): $out"
  [ -f "$SB_WORK/progress/in_progress/SBX-001-first-mile.md" ] \
    || cf "the card did not land in progress/in_progress/"

  finish "first mile: kit-init prints the literal first id (next-id.sh still refuses), the push step is unmissable, the mover names the cause, a fresh mint is drift-[a] clean (ablation-proven)"
  teardown
}

# =============================================================================
# CASE — A FRESHLY MINTED CARD IS DRIFT-CLEAN ON THE FIRST BOARD CHECK.
#
# A card nobody has moved yet must not be reported as drift. Asserted on the board report, not
# on the templates' prose, which could pin a false mechanism as easily as a true one.
# =============================================================================
case_minted_card_is_drift_clean() {
  cf_reset
  if ! has_issue_template; then skp "a freshly minted card is drift-clean" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -d "$REAL_REPO_ROOT/.claude/templates" ]; then
    skp "a freshly minted card is drift-clean" ".claude/templates absent"; return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude

  local creator base card n=0 i=800 victim=""
  for creator in "$SB_WORK"/scripts/new-*.sh; do
    [ -e "$creator" ] && [ -n "$(_less_own_scripts <<< "$creator")" ] || continue
    base="$(basename "$creator")"; i=$((i+1))
    ( cd "$SB_WORK" && "./scripts/$base" "clean$i" --id "$SB_PREFIX-$i" >/dev/null 2>&1 ) || true
    card="$SB_WORK/progress/todo/$SB_PREFIX-$i-clean$i.md"
    [ -f "$card" ] || continue
    n=$((n+1)); [ -z "$victim" ] && victim="$card"
  done
  [ "$n" -ge 3 ] || { _member_removed scripts/new-refactor.sh && [ "$n" -ge 2 ]; } \
    || _fixture_die "case_minted_card_is_drift_clean: only $n card(s) minted — the board would be checked over nothing."
  publish_sandbox

  local out rc=0
  out="$(cb_run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "check-board.sh exited $rc (exit 0 ALWAYS)"
  # INSTRUMENT: arm [a] must have walked a column. "nothing found" over an absent board
  # is the vacuous pass this arm's own header warns about.
  printf '%s\n' "$out" | grep 'no active column exists' >/dev/null \
    && cf "(instrument) arm [a] found no active column — the assertion below is vacuous"
  printf '%s\n' "$out" | grep 'last Activity declares' >/dev/null \
    && cf "a FRESHLY MINTED card reports folder-vs-Activity drift — the templates promise the adopter's first board check is clean: $out"

  # ── ABLATION: the arm must be able to SEE these cards, or the green above is empty.
  #    Rewrite one card's seed bullet to declare a folder it is not in.
  grep -q '^- .*`todo/`' "$victim" \
    || _fixture_die "case_minted_card_is_drift_clean: the seed bullet's shape moved — the plant cannot take and the ablation would prove nothing."
  perl -i -pe 's/`todo\/`/`dev_complete`/ if /^- /' "$victim"
  grep -q '`dev_complete`' "$victim" || _fixture_die "case_minted_card_is_drift_clean: the plant did not take."
  publish_sandbox
  out="$(cb_run)"
  printf '%s\n' "$out" | grep 'last Activity declares' >/dev/null \
    || cf "(ablation) arm [a] did NOT report a card whose last Activity declares a folder it is not in — the clean result above establishes nothing"

  finish "a freshly minted card is drift-clean on the first board check across $n creator(s), and the arm demonstrably sees these cards (ablation-proven)"
  teardown
}

# =============================================================================
# CASE — EVERY MINTED BOARD CARD PROMPTS FOR ITS NOTES DELIVERABLE.
#
# The rule's standard is "named, or explicitly dismissed, never absent", and it names the
# test-only refactor as a case. Asserted on the MINTED card, not the template: a creator that
# strips the section passes a template check.
# =============================================================================
case_minted_card_prompts_for_notes() {
  cf_reset
  if ! has_issue_template; then skp "every minted board card prompts for its notes deliverable" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -d "$REAL_REPO_ROOT/.claude/templates" ]; then
    skp "every minted board card prompts for its notes deliverable" ".claude/templates absent"; return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  publish_sandbox

  local creator base out card n=0 i=700
  for creator in "$SB_WORK"/scripts/new-*.sh; do
    [ -e "$creator" ] && [ -n "$(_less_own_scripts <<< "$creator")" ] || continue
    base="$(basename "$creator")"
    i=$((i+1))
    # SLUG AND --id ONLY: an unknown flag exits 2 (the CLI shape contract), and the loop would
    # measure nothing.
    out="$( cd "$SB_WORK" && "./scripts/$base" "probe$i" --id "$SB_PREFIX-$i" 2>&1 )" || true
    # The path is CONSTRUCTED, not parsed from the output: the creators' "Created:" lines differ.
    card="$SB_WORK/progress/todo/$SB_PREFIX-$i-probe$i.md"
    # BOARD CARDS ONLY: new-prd.sh writes a requirements document, not a board card, so
    # it mints nothing here and drops out by shape rather than by a name in a list.
    [ -f "$card" ] || continue
    n=$((n+1))
    grep -qi 'notes deliverable' "$card" \
      || cf "$base mints a board card with no notes-deliverable prompt — the rule's standard is 'named, or explicitly dismissed, never absent', and this card cannot meet it"
  done

  [ "$n" -ge 3 ] || { _member_removed scripts/new-refactor.sh && [ "$n" -ge 2 ]; } \
    || _fixture_die "case_minted_card_prompts_for_notes: only $n board card(s) were minted — the loop lost its subject and would report PASS over nothing."

  finish "every minted board card prompts for its notes deliverable ($n creator(s) exercised; new-prd.sh is correctly excluded — it writes a requirements document, not a board card)"
  teardown
}

# =============================================================================
# CASE — A MINTED CARD CARRIES WHAT ITS MINT KNEW, AND NONE OF THE TEMPLATE'S OWN NOTES.
#
# Every creator was handed the id, the date and its flags; the body must not ask the author for
# them again. Each card also LANDS where its template's LINKS line declares — the declaration the
# link-resolution case trusts, compared here with where the creator actually wrote.
# =============================================================================
case_minted_card_carries_what_the_mint_knew() {
  cf_reset
  if ! has_issue_template; then skp "a minted card carries what its mint knew" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ] || [ ! -f "$REAL_REPO_ROOT/.claude/templates/PRD.template.md" ]; then
    skp "a minted card carries what its mint knew" ".claude/templates (SUBTASK or PRD) absent"; return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  seed_issue todo "$SB_PREFIX-730" parent chore "Decomposition parent"
  publish_sandbox

  local today prd prdid pass="dev/refactor/2026-01-01-probe-pass.md" out rc=0
  today="$(date +%Y-%m-%d)"
  out="$( cd "$SB_WORK" && ./scripts/new-prd.sh stamp-probe 2>&1 )" || rc=$?
  prd="$(probe_pick "$SB_WORK/requirements" -name '*-stamp-probe.md')" || true
  [ "$rc" -eq 0 ] && [ -n "$prd" ] || _fixture_die "case_minted_card_carries_what_the_mint_knew: new-prd.sh minted nothing (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  prdid="$(basename "$prd" | sed 's/-stamp-probe\.md$//')"
  ( cd "$SB_WORK" \
    && ./scripts/new-issue.sh stamp-issue --id "$SB_PREFIX-731" --prd "$prdid" \
    && ./scripts/new-bug.sh stamp-bug --id "$SB_PREFIX-732" --discovered-in "$SB_PREFIX-731" \
    && { _member_removed scripts/new-refactor.sh || ./scripts/new-refactor.sh stamp-ref --id "$SB_PREFIX-733" --pass "$pass"; } \
    && ./scripts/subtask.sh new "$SB_PREFIX-730" s1 slice --title "Slice" ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_carries_what_the_mint_knew: a creator refused a legal mint — nothing below would be measured."
  origin_fetch_or_die
  local st="$SB_TMP/subtask.md"
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/subtasks/$SB_PREFIX-730/todo/$SB_PREFIX-730-s1-slice.md" > "$st" 2>/dev/null \
    || _fixture_die "case_minted_card_carries_what_the_mint_knew: the subtask is not on the trunk."

  # <template> <id> <card> <landed dir> — one row per creator.
  local rows="PRD.template.md|$prdid|$prd|requirements
ISSUE.template.md|$SB_PREFIX-731|$SB_WORK/progress/todo/$SB_PREFIX-731-stamp-issue.md|progress/todo
BUG.template.md|$SB_PREFIX-732|$SB_WORK/progress/todo/$SB_PREFIX-732-stamp-bug.md|progress/todo
SUBTASK.template.md|$SB_PREFIX-730-s1|$st|progress/subtasks/$SB_PREFIX-730/todo"
  _member_removed scripts/new-refactor.sh || rows="$rows
REFACTOR.template.md|$SB_PREFIX-733|$SB_WORK/progress/todo/$SB_PREFIX-733-stamp-ref.md|progress/todo"
  local tpl id card dir decl n=0
  while IFS='|' read -r tpl id card dir; do
    [ -f "$card" ] || { cf "$tpl: no minted card at $card"; continue; }
    n=$(( n + 1 ))
    # CONTROL: the template carries the block, so its absence below is the strip, not a template edit.
    grep -q '^<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS' "$SB_WORK/.claude/templates/$tpl" \
      || _fixture_die "case_minted_card_carries_what_the_mint_knew: $tpl has no LINKS block — the strip assertion would be vacuous."
    grep -q '^<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS' "$card" \
      && cf "$tpl: the minted card still carries the template's LINKS block — it is addressed to the template's maintainer"
    grep -qF "# $id — " "$card" || cf "$tpl: the minted card's H1 does not carry its id $id: $(grep -m1 '^# ' "$card")"
    if [ "$tpl" != PRD.template.md ]; then
      grep -q "^- $today " "$card" || cf "$tpl: the seed Activity entry is not dated $today"
      grep -q '^- YYYY-MM-DD ' "$card" && cf "$tpl: an undated seed Activity entry survived the mint"
    fi
    decl="$(sed -n 's|.*RELATIVE TO WHERE IT LANDS — \([^ ]*\) .*|\1|p' "$SB_WORK/.claude/templates/$tpl" | head -1 \
      | sed -E 's/[A-Za-z0-9_]*<[^>]*>-NNN|[A-Za-z0-9_]+-NNN/*/g; s/<[^>]*>/*/g; s|/$||')"
    # shellcheck disable=SC2254  # the declaration IS the pattern
    case "$dir" in $decl) ;; *) cf "$tpl declares it lands in '$decl' and its creator wrote to '$dir' — the link check resolves from the declaration" ;; esac
  done <<ROWS_EOF
$rows
ROWS_EOF
  [ "$n" -ge 5 ] || { _member_removed scripts/new-refactor.sh && [ "$n" -ge 4 ]; } \
    || _fixture_die "case_minted_card_carries_what_the_mint_knew: only $n card(s) read."

  grep -qF "requirements/$(basename "$prd")" "$SB_WORK/progress/todo/$SB_PREFIX-731-stamp-issue.md" \
    || cf "new-issue.sh: --prd $prdid did not reach the card's PRD link"
  grep -qF "during review of $SB_PREFIX-731" "$SB_WORK/progress/todo/$SB_PREFIX-732-stamp-bug.md" \
    || cf "new-bug.sh: --discovered-in did not reach the seed entry"
  _member_removed scripts/new-refactor.sh || { grep -qF "$pass" "$SB_WORK/progress/todo/$SB_PREFIX-733-stamp-ref.md" \
    && ! grep -qF 'dev/refactor/<file>.md' "$SB_WORK/progress/todo/$SB_PREFIX-733-stamp-ref.md"; } \
    || cf "new-refactor.sh: --pass did not replace the body's pass path"
  grep -qF "Created under $SB_PREFIX-730 " "$st" || cf "subtask.sh: the seed entry does not name its parent"

  finish "a minted card carries its id in the H1, a dated seed entry and its flags' values, sheds the LINKS block, and lands where its template declares ($n creators)"
  teardown
}

# =============================================================================
# CASE — A MINTED CARD CLAIMS ONLY WHAT ITS MINT WAS GIVEN.
#
# A template example that survives the mint is not a blank: it reads as filled, and the card's
# head cannot flag it. So what a flag supplies is rendered (the stories, the plan's id, the
# parent's card and PRD), and what no flag supplies stays an <angle-bracket> (a bug's severity,
# the stories when none were named). Bug and refactor cards name the decision register their
# Activity entries cite.
# =============================================================================
case_minted_card_claims_only_what_it_was_given() {
  cf_reset
  local L="a minted card renders its stories, plan id, parent card and inherited PRD, leaves a real blank where no flag spoke, and names the decision register"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/.claude/templates/SUBTASK.template.md" ] || [ ! -f "$REAL_REPO_ROOT/.claude/templates/PRD.template.md" ]; then
    skp "$L" ".claude/templates (SUBTASK or PRD) absent"; return
  fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates" "$SB_WORK/requirements"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude
  publish_sandbox

  local out rc=0 prd prdid td="$SB_WORK/progress/todo" c
  out="$( cd "$SB_WORK" && ./scripts/new-prd.sh claim-probe 2>&1 )" || rc=$?
  prd="$(probe_pick "$SB_WORK/requirements" -name '*-claim-probe.md')" || true
  [ "$rc" -eq 0 ] && [ -n "$prd" ] || _fixture_die "case_minted_card_claims_only_what_it_was_given: new-prd.sh minted nothing (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  prdid="$(basename "$prd" | sed 's/-claim-probe\.md$//')"
  ( cd "$SB_WORK" \
    && ./scripts/new-issue.sh told --id "$SB_PREFIX-741" --prd "$prdid" --stories "$prdid-F2-S3,$prdid-F2-S4" \
    && ./scripts/new-issue.sh untold --id "$SB_PREFIX-742" \
    && ./scripts/new-bug.sh bugged --id "$SB_PREFIX-743" --prd "$prdid" --stories "$prdid-F2-S3" \
    && ./scripts/new-bug.sh bugless --id "$SB_PREFIX-746" --prd "$prdid" \
    && { _member_removed scripts/new-refactor.sh || ./scripts/new-refactor.sh tidied --id "$SB_PREFIX-744"; } ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: a creator refused a legal mint."

  c="$td/$SB_PREFIX-741-told.md"
  grep -qF "stories $prdid-F2-S3, $prdid-F2-S4." "$c" || cf "new-issue.sh: --stories did not reach the seed entry: $(grep -m1 'Created in' "$c")"
  grep -qF -- "— stories $prdid-F2-S3, $prdid-F2-S4" "$c" || cf "new-issue.sh: --stories did not reach the References line: $(grep -m1 'PRD:\*\*' "$c")"
  grep -qE '§ F1 § S|F1-S1' "$c" && cf "new-issue.sh: the card names the template's example stories: $(grep -nE '§ F1 § S|F1-S1' "$c" | tr '\n' '|')"
  grep -qF "dev/plans/YYYY-MM-DD-$SB_PREFIX-741-<slug>.md" "$c" || cf "new-issue.sh: the Plan line does not carry the card's id: $(grep -m1 'dev/plans/' "$c")"
  grep -q 'dev/plans/.*-NNN-' "$c" && cf "new-issue.sh: the Plan line still carries an -NNN id"
  c="$td/$SB_PREFIX-742-untold.md"
  grep -q '^stories: \[\]' "$c" || cf "new-issue.sh: with no --stories the frontmatter does not say stories: []: $(grep -m1 '^stories:' "$c")"
  grep -qE 'F1-S1|<story ids>|stories <' "$c" \
    && cf "new-issue.sh: with no --stories the card keeps a story placeholder: $(grep -nE 'F1-S1|<story ids>|stories <' "$c" | tr '\n' '|')"
  grep -qF -- ' — stories' "$c" && cf "new-issue.sh: with no --stories the References line still names stories: $(grep -m1 'PRD:\*\*' "$c")"
  c="$td/$SB_PREFIX-746-bugless.md"
  grep -q '^stories: \[\]' "$c" || cf "new-bug.sh: with no --stories the frontmatter does not say stories: []: $(grep -m1 '^stories:' "$c")"
  grep -qE 'F1-S1|<story ids>|stories? <' "$c" \
    && cf "new-bug.sh: with no --stories the card keeps a story placeholder: $(grep -nE 'F1-S1|<story ids>|stories? <' "$c" | tr '\n' '|')"
  # ABLATION: the no-stories rewrite taken out of the sandbox's copy of the creator, the placeholder is back.
  grep -q '^kit_drop_story_blank ' "$SB_WORK/scripts/new-bug.sh" \
    || _control_did_not_run "find the kit_drop_story_blank call in scripts/new-bug.sh"
  sed -i.bak 's/^kit_drop_story_blank .*$/:/' "$SB_WORK/scripts/new-bug.sh"; rm -f "$SB_WORK/scripts/new-bug.sh.bak"
  ( cd "$SB_WORK" && ./scripts/new-bug.sh bugabl --id "$SB_PREFIX-747" --prd "$prdid" ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: the ablated bug creator refused a legal mint."
  grep -qE 'F1-S1|<story ids>' "$td/$SB_PREFIX-747-bugabl.md" \
    || cf "ABLATION FAILED — with the no-stories rewrite removed new-bug.sh still writes no story placeholder, so the absence above is not attributable to it"
  grep -q '^kit_drop_story_blank ' "$SB_WORK/scripts/new-issue.sh" \
    || _control_did_not_run "find the kit_drop_story_blank call in scripts/new-issue.sh"
  sed -i.bak 's/^kit_drop_story_blank .*$/:/' "$SB_WORK/scripts/new-issue.sh"; rm -f "$SB_WORK/scripts/new-issue.sh.bak"
  ( cd "$SB_WORK" && ./scripts/new-issue.sh ablated --id "$SB_PREFIX-745" ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: the ablated creator refused a legal mint."
  grep -qE 'F1-S1|<story ids>' "$td/$SB_PREFIX-745-ablated.md" \
    || cf "ABLATION FAILED — with the no-stories rewrite removed the card still carries no story placeholder, so the absence above is not attributable to it"

  c="$td/$SB_PREFIX-743-bugged.md"
  grep -q '^severity: <' "$c" || cf "new-bug.sh: with no --severity the card claims one: $(grep -m1 '^severity:' "$c")"
  grep -q '^- \*\*Severity:\*\*' "$c" && cf "new-bug.sh: the body restates severity beside the frontmatter"
  grep -qF "story $prdid-F2-S3" "$c" || cf "new-bug.sh: --stories did not reach the body"
  grep -qE '§ F1 § S' "$c" && cf "new-bug.sh: the card names the template's example story"
  grep -qF 'during review of <issue id, or none>' "$c" \
    || cf "new-bug.sh: with no --discovered-in the card names an issue it was not given: $(grep -m1 'during review of' "$c")"
  grep -qE 'during review of [A-Z][A-Z0-9]*-NNN' "$c" && cf "new-bug.sh: the card keeps a filled-looking -NNN reviewer id"
  grep -q '^discovered_in: <issue id, or none>' "$c" || cf "new-bug.sh: with no --discovered-in the frontmatter claims an issue: $(grep -m1 '^discovered_in:' "$c")"
  for c in "$td/$SB_PREFIX-743-bugged.md" "$td/$SB_PREFIX-744-tidied.md"; do
    [ -f "$c" ] || { _member_removed scripts/new-refactor.sh && continue; }
    grep -qF '(../../requirements/DECISIONS.md)' "$c" || cf "$(basename "$c"): the Activity section does not name the decision register"
  done

  # The subtask: its parent carries a PRD, and the slice is minted without --prd.
  git -C "$SB_WORK" add -A >/dev/null 2>&1 && sbcommit -q -m "[PM] publish the mints" >/dev/null 2>&1 \
    && git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: could not publish the parent."
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-741" s1 slice --title "Slice" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_minted_card_claims_only_what_it_was_given: subtask.sh refused a legal mint (rc=$rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  origin_fetch_or_die
  local st="$SB_TMP/subtask.md"
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/subtasks/$SB_PREFIX-741/todo/$SB_PREFIX-741-s1-slice.md" > "$st" 2>/dev/null \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: the subtask is not on the trunk."
  grep -q "^prd: $prdid\$" "$st" || cf "subtask.sh: the slice did not inherit its parent's PRD: $(grep -m1 '^prd:' "$st")"
  grep -qF "\`$SB_PREFIX-741-told.md\`" "$st" || cf "subtask.sh: the body does not name its parent's card"
  grep -qF '<status>' "$st" && cf "subtask.sh: the body keeps a <status> blank no mint-time value can fill"
  grep -qE '§ F1 § S' "$st" && cf "subtask.sh: the card names the template's example story"
  grep -q '^stories: \[\]' "$st" || cf "subtask.sh: with no --stories the slice does not say stories: []: $(grep -m1 '^stories:' "$st")"
  grep -qE 'F1-S1|<the parent' "$st" && cf "subtask.sh: with no --stories the slice keeps a story placeholder: $(grep -nE 'F1-S1|<the parent' "$st" | tr '\n' '|')"
  # ABLATION: the empty default put back as a placeholder in a COMMITTED copy of subtask.sh (the movers run only the
  # trunk's committed copy), a second slice carries the placeholder again.
  if ! grep -q 'STORIES_GIVEN=""; STORIES="\[\]"' "$SB_WORK/scripts/subtask.sh"; then
    _control_did_not_run "find the empty stories default in scripts/subtask.sh"
  else
  sed -i.bak 's/STORIES_GIVEN=""; STORIES="\[\]"/STORIES_GIVEN=""; STORIES="[<story ids>]"/' "$SB_WORK/scripts/subtask.sh"; rm -f "$SB_WORK/scripts/subtask.sh.bak"
  git -C "$SB_WORK" add -A >/dev/null 2>&1 && sbcommit -q -m "[PM] ablated subtask.sh" >/dev/null 2>&1 \
    && git -C "$SB_WORK" pull --rebase -q >/dev/null 2>&1 \
    && git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 \
    || _fixture_die "case_minted_card_claims_only_what_it_was_given: could not publish the ablated subtask.sh."
  rc=0; out="$( cd "$SB_WORK" && ./scripts/subtask.sh new "$SB_PREFIX-741" s2 slice2 --title "Slice 2" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_minted_card_claims_only_what_it_was_given: the ablated subtask.sh refused a legal mint (rc=$rc): $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  origin_fetch_or_die
  git -C "$SB_WORK" show "origin/$SB_TRUNK:progress/subtasks/$SB_PREFIX-741/todo/$SB_PREFIX-741-s2-slice2.md" > "$SB_TMP/subtask-abl.md" 2>/dev/null
  grep -q '^stories: \[<story ids>\]' "$SB_TMP/subtask-abl.md" \
    || cf "ABLATION FAILED — with the empty default put back as a placeholder the slice still writes none, so the absence above is not attributable to it"
  fi

  finish "$L"
  teardown
}

# =============================================================================
# CASE — A CARD MINTED WITH --prd n/a CARRIES NO PRD-SHAPED PLACEHOLDER.
#
# `--prd n/a` declares the lite path. The card it mints says so: `stories: []`, no PRD link, no
# story blank in the References line or the seed entry. A PRD-shaped example left behind reads as
# a PRD the card cites. The card must still be drift-clean on the first board check.
# =============================================================================
case_minted_prd_free_card_names_no_prd() {
  cf_reset
  local L="a card minted with --prd n/a carries stories: [], no PRD link and no story blank, and is drift-clean"
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/.claude/templates"
  cp -R "$REAL_REPO_ROOT/.claude/templates/." "$SB_WORK/.claude/templates/"
  _kit_neutral_claude

  local td="$SB_WORK/progress/todo" c n=0
  ( cd "$SB_WORK" \
    && ./scripts/new-issue.sh lite --id "$SB_PREFIX-781" --prd n/a \
    && ./scripts/new-bug.sh litebug --id "$SB_PREFIX-782" --prd n/a ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_prd_free_card_names_no_prd: a creator refused a legal --prd n/a mint."
  for c in "$td/$SB_PREFIX-781-lite.md" "$td/$SB_PREFIX-782-litebug.md"; do
    [ -f "$c" ] || _fixture_die "case_minted_prd_free_card_names_no_prd: no minted card at $c."
    n=$((n+1))
    grep -q '^prd: n/a' "$c" || cf "$(basename "$c"): --prd n/a did not reach the frontmatter: $(grep -m1 '^prd:' "$c")"
    grep -q '^stories: \[\]' "$c" || cf "$(basename "$c"): a PRD-free card does not say stories: []: $(grep -m1 '^stories:' "$c")"
    grep -qE 'PRD-NNN|F1-S1|<story ids>' "$c" \
      && cf "$(basename "$c"): a PRD-free card keeps a PRD-shaped placeholder: $(grep -nE 'PRD-NNN|F1-S1|<story ids>' "$c" | tr '\n' '|')"
  done
  # CONTROL: a card minted without the flag keeps its blank, so the absence above is the lite path's doing.
  ( cd "$SB_WORK" && ./scripts/new-issue.sh plain --id "$SB_PREFIX-783" ) >/dev/null 2>&1 \
    || _fixture_die "case_minted_prd_free_card_names_no_prd: the control mint refused."
  grep -qF 'PRD-NNN' "$td/$SB_PREFIX-783-plain.md" \
    || cf "(control) a card minted without --prd lost its PRD blank — the assertion above would not distinguish the lite path"
  publish_sandbox

  local out rc=0
  out="$(cb_run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "check-board.sh exited $rc (exit 0 ALWAYS)"
  printf '%s\n' "$out" | grep 'no active column exists' >/dev/null \
    && cf "(instrument) arm [a] found no active column — the assertion below is vacuous"
  printf '%s\n' "$out" | grep 'last Activity declares' >/dev/null \
    && cf "a freshly minted PRD-free card reports folder-vs-Activity drift: $out"
  [ "$n" -ge 2 ] || _fixture_die "case_minted_prd_free_card_names_no_prd: only $n card(s) read."

  finish "$L"
  teardown
}

# =============================================================================
# CASE — ONE READ EXPRESSION FOR THE ROLE SET, AND EVERY SITE DECLARES ITS FALLBACK POLICY.
#
# Reading the declared role set out of scripts/githooks/commit-msg is one act written at several
# sites. It cannot be written once: check-board.sh and kit-init.sh source nothing from
# scripts/lib/. Copies that disagree do so invisibly, so this case pins the EXPRESSION, which
# must be identical. The fallback policies differ on purpose (check-board falls back and says so;
# kit-init treats an unreadable hook as fatal; the library returns empty; the harness dies), so
# each site must DECLARE its policy.
# =============================================================================
case_role_set_read_is_one_expression() {
  cf_reset
  make_sandbox
  local expr_ rows n

  # DERIVE the canonical expression from the library, never retype it. Read the REAL tree: the
  # sandbox omits scripts/test/, which holds some of the sites.
  expr_="$(sed -n 's/.*sed -n "\(s\/\^ROLE_PREFIXES[^"]*\)".*/\1/p' "$REAL_SCRIPTS/lib/role-set.sh" | head -1)"
  [ -n "$expr_" ] \
    || _fixture_die "case_role_set_read_is_one_expression: could not derive the canonical read out of lib/role-set.sh — a census with no expression to compare against passes forever."

  # Every site that reads ROLE_PREFIXES through sed uses THAT expression.
  local f miss="" sites
  sites="$( { grep -rl "sed -n \"s/\^ROLE_PREFIXES" "$REAL_SCRIPTS" 2>/dev/null || true; } | _only_kit_text | sort )"
  rows="$(while IFS= read -r f; do [ -z "$f" ] || grep -Hn "sed -n \"s/\^ROLE_PREFIXES" "$f"; done <<< "$sites" \
          | grep -vF "$expr_" || true)"
  [ -z "$rows" ] \
    || cf "a ROLE_PREFIXES read uses an expression other than the canonical one ('$expr_') — the copies then disagree about the same file with nothing in either to show it: $(printf '%s' "$rows" | tr '\n' ' ' | cut -c1-220)"

  # ── INSTRUMENT CHECK: the census still finds the population. A search that stopped
  #    matching reports "no divergence" about nothing.
  n="$(while IFS= read -r f; do [ -z "$f" ] || grep -c "sed -n \"s/\^ROLE_PREFIXES" "$f"; done <<< "$sites" | awk '{t+=$1} END{print t+0}')"
  [ "$n" -ge 4 ] \
    || cf "the census found only $n ROLE_PREFIXES read(s) — expected at least 4. A low count means the idiom changed shape, NOT that the sites agree"

  # EVERY SITE DECLARES ITS FALLBACK POLICY, over the derived site set and never a typed list: a
  # new site that copies the canonical expression and declares nothing passes arm 1.
  [ -n "$sites" ] \
    || _fixture_die "case_role_set_read_is_one_expression: the site derivation found no file reading ROLE_PREFIXES, so the fallback-policy arm would pass over an empty population. Arm 1's own instrument check above should have caught this first."
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    grep -qiE 'FALLBACK POLICY|Callers MUST treat empty' "$f" \
      || miss="$miss ${f#"$REAL_SCRIPTS/"}"
  done <<SITES_EOF
$sites
SITES_EOF
  [ -z "$miss" ] \
    || cf "these sites read ROLE_PREFIXES and declare no fallback policy —$miss. The policies differ on purpose; an undeclared one cannot be told from a copied one, and the next reader has to guess which"

  finish "the ROLE_PREFIXES read is ONE expression at all $n sites (derived from lib/role-set.sh, not retyped) and every shipped site declares its own fallback policy — the expression is shared by assertion because two of the readers source nothing from scripts/lib/, and the policies differ on purpose"
  teardown
}

# =============================================================================
# CASE — THE COPY-LIST MINIMUM IS A REAL MINIMUM, AND IT IS DERIVED, NOT RETYPED.
#
# The preflight checks presence against a hand-listed minimum (COPY_LIST), not the whole
# manifest: process/contracts/initializer.md § 1 forbids the initializer a second copy of it.
# This proves the minimum is real: removing any one member must make the preflight refuse and
# name it. The list is derived from the shipped script, so a member added to COPY_LIST is
# checked.
# =============================================================================
case_kit_init_copy_list_minimum_is_real() {
  cf_reset
  if ! has_issue_template; then skp "kit-init's copy-list minimum is a REAL minimum" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc f n=0
  local ki="$SB_WORK/scripts/kit-init.sh"

  # DERIVE the list out of the shipped array — never retype it.
  local list; list="$(awk '/^COPY_LIST=\($/{f=1;next} f&&/^\)$/{exit} f{gsub(/^[[:space:]]+|[[:space:]]+$/,"");print}' "$ki")"
  [ -n "$list" ] \
    || _fixture_die "case_kit_init_copy_list_minimum_is_real: could not derive COPY_LIST out of kit-init.sh — the array was renamed or reshaped, and a case that derives nothing passes forever."

  # ── INSTRUMENT CHECK: kit-init SUCCEEDS on the untouched fixture. Every "it refused"
  #    below is otherwise satisfied by a fixture that never worked in the first place.
  local pristine="$SB_TMP/cl-pristine"
  rm -rf "$pristine"; cp -R "$SB_WORK" "$pristine"
  rc=0; out="$( "$pristine/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] \
    || _fixture_die "case_kit_init_copy_list_minimum_is_real: kit-init exits $rc on the UNMUTATED fixture: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # EVERY member is load-bearing: remove exactly one at a time, and the preflight must NAME it.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    n=$((n + 1))
    local probe="$SB_TMP/cl-probe"
    rm -rf "$probe"; cp -R "$SB_WORK" "$probe"
    [ -e "$probe/$f" ] \
      || { cf "COPY_LIST names '$f' but the shipped kit does not contain it — the list has rotted away from the tree"; continue; }
    rm -rf "${probe:?}/$f"
    rc=0; out="$( "$probe/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
    [ "$rc" -ne 0 ] \
      || cf "kit-init exited 0 with '$f' missing — that entry is in COPY_LIST but nothing depends on it being there"
    printf '%s' "$out" | grep -F "$f" >/dev/null \
      || cf "kit-init refused with '$f' missing but did NOT name it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
    rm -rf "$probe"
  done <<EOF
$list
EOF

  # A LIST THAT SHRANK TO NOTHING would satisfy the loop above vacuously.
  [ "$n" -ge 5 ] \
    || cf "COPY_LIST derived only $n entries — the minimum has shrunk or the derivation is reading the wrong array"

  finish "kit-init's copy-list minimum is a REAL minimum: every one of its $n entries, derived out of the shipped array rather than retyped, makes the preflight refuse AND name that path when it is absent"
  teardown
}

# =============================================================================
# CASE — kit-init WIRES THE CLAUDE CODE HOOKS UNLESS TOLD NOT TO, AND A SETTINGS FILE THAT DIFFERS NO LONGER REFUSES THE RUN.
# The hooks are what let the landing tell two agents apart, and they shipped off: no default install saw the Dev → QA boundary hold. The default flips: .claude/settings.json is written, as
# agent-setup.sh writes it, and committed with the rest. `--no-hooks` leaves it off and the closing output names the human's own act; `--enable-hooks` stays accepted and changes nothing; a
# settings file that differs is the project's own: the run FINISHES, the file is untouched, and the closing output says what to merge instead of refusing the whole run.
# Each scenario is its own sandbox, built in the order the adopter's day one runs: copy-list, publish, kit-init. What lib/agent-form.sh prints is the operand: the file must be byte-equal to it.
#   (a) no flag: the file exists, equals the kit's text, reaches the trunk, and the closing output does not say the hooks are off;
#   (b) --no-hooks: no copy, and the closing output names the act (the command, where it is taken, the restart);
#   (c) --enable-hooks: accepted, the same as (a);
#   (d) a differing settings file: exit 0, the file untouched, the run finished (config stamped), and the closing output names agent-setup.sh and says to merge;
#   (e) an identical file: left alone, exit 0.
# =============================================================================
_hk_sandbox() {   # [pre-placed settings.json content]
  kit_init_sandbox
  publish_sandbox
  [ "$#" -eq 0 ] || printf '%s\n' "$1" > "$SB_WORK/.claude/settings.json"
}
_hk_text() { ( . "$SB_WORK/scripts/lib/agent-form.sh" && kit_aform_text "$SB_WORK" claude .claude/settings.json ); }   # what the kit writes for Claude Code
_hk_run() { _hk_rc=0; _hk_out="$( cd "$SB_WORK" && ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" "$@" 2>&1 </dev/null )" || _hk_rc=$?; }

case_kit_init_wires_the_hooks_unless_told_not_to_and_a_differing_settings_file_does_not_refuse() {
  cf_reset
  local L="kit-init wires the Claude Code hooks by default (.claude/settings.json as agent-setup.sh writes it, committed), --no-hooks leaves them off and names the human's act, --enable-hooks is accepted as before, and a settings file that differs finishes the run untouched with the merge named instead of a refusal"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local act='./scripts/agent-setup.sh claude' flag

  # (a) no flag, and (c) --enable-hooks: the file exists, equals the kit's text, reaches the trunk; the act is not repeated as pending.
  for flag in "" --enable-hooks; do
    _hk_sandbox; _hk_run ${flag:+"$flag"}
    [ "$_hk_rc" -eq 0 ] || cf "(a${flag:+/c}) the run${flag:+ with $flag} exited $_hk_rc: $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
    if [ -f "$SB_WORK/.claude/settings.json" ]; then
      _hk_text | cmp -s - "$SB_WORK/.claude/settings.json" || cf "(a${flag:+/c}) .claude/settings.json is not what agent-setup.sh writes"
      origin_has_path ".claude/settings.json" || cf "(a${flag:+/c}) the file was not committed and pushed to the trunk"
    else
      cf "(a${flag:+/c}) the run${flag:+ with $flag} did not create .claude/settings.json"
    fi
    printf '%s\n' "$_hk_out" | grep 'hooks are OFF' >/dev/null && cf "(a${flag:+/c}) the closing output says the hooks are off"
    teardown
  done

  # (b) --no-hooks: no copy, and the closing output carries the named act.
  _hk_sandbox; _hk_run --no-hooks
  [ "$_hk_rc" -eq 0 ] || cf "(b) --no-hooks exited $_hk_rc: $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  [ ! -e "$SB_WORK/.claude/settings.json" ] || cf "(b) --no-hooks created .claude/settings.json"
  printf '%s\n' "$_hk_out" | grep -F "$act" >/dev/null || cf "(b) the closing output does not name the act '$act'"
  printf '%s\n' "$_hk_out" | grep 'in your own terminal, at the project root' >/dev/null || cf "(b) the closing output does not say where the act is taken"
  printf '%s\n' "$_hk_out" | grep 'restart the session' >/dev/null || cf "(b) the closing output does not say to restart the session"
  teardown

  # (d) a differing file is the project's: the run finishes, the file is untouched, the merge is named.
  _hk_sandbox '{ "mine": true }'
  git -C "$SB_WORK" add .claude/settings.json >/dev/null 2>&1; sbcommit -m "[PM] the project's own settings" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_kit_init_wires_the_hooks: the project's own settings file could not be published"
  _hk_run
  [ "$_hk_rc" -eq 0 ] || cf "(d) a differing .claude/settings.json refused the run (exit $_hk_rc): $(printf '%s\n' "$_hk_out" | tail -5 | tr '\n' '|')"
  grep -F '"mine"' "$SB_WORK/.claude/settings.json" >/dev/null || cf "(d) the project's own file was changed"
  grep -q 'Stamped by scripts/kit-init.sh' "$SB_WORK/scripts/config.sh" || cf "(d) the run did not finish: scripts/config.sh was not stamped"
  printf '%s\n' "$_hk_out" | grep -F "$act" >/dev/null || cf "(d) the closing output does not name the command that shows what to merge"
  printf '%s\n' "$_hk_out" | grep -i 'merge' >/dev/null || cf "(d) the closing output does not say to merge"
  teardown

  # (e) an identical file: idempotent, no refusal.
  _hk_sandbox; _hk_text > "$SB_WORK/.claude/settings.json"; _hk_run
  [ "$_hk_rc" -eq 0 ] || cf "(e) a settings.json identical to what it writes was refused (exit $_hk_rc)"
  _hk_text | cmp -s - "$SB_WORK/.claude/settings.json" || cf "(e) the identical file changed"
  teardown

  finish "$L"
}

# CASE — kit-init's own text is true: the header lists the hook file under HOOKS, and the .gitignore count
# prints a real singular or plural.
case_kit_init_text_matches_what_it_does() {
  cf_reset
  local L="kit-init's header lists the settings file; a differing settings.json no longer refuses a run that names --enable-hooks; the .gitignore line reads '1 entry' or 'N entries', never the pattern"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local ki="$REAL_REPO_ROOT/scripts/kit-init.sh"

  # (a) the header's HOOKS step names the settings copy.
  sed -n '1,40p' "$ki" | grep -E '^#.*HOOKS.*' >/dev/null || cf "(a) the header has no HOOKS step"
  sed -n '1,40p' "$ki" | grep -F 'settings.json' >/dev/null || cf "(a) the header's HOOKS step does not mention .claude/settings.json"

  # (b) a differing settings.json is no refusal under an explicit --enable-hooks either (its case is above).
  _hk_sandbox '{ "mine": true }'
  git -C "$SB_WORK" add .claude/settings.json >/dev/null 2>&1; sbcommit -m "[PM] the project's own settings" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "case_kit_init_text_matches_what_it_does: the project's own settings file could not be published"
  _hk_run --enable-hooks
  [ "$_hk_rc" -eq 0 ] || cf "(b) a differing settings.json with --enable-hooks refused the run (exit $_hk_rc)"
  printf '%s\n' "$_hk_out" | grep -F 're-run without --enable-hooks' >/dev/null && cf "(b) the run still tells the human to re-run without --enable-hooks"
  teardown

  # (d) the .gitignore count: one entry missing prints '1 entry', all missing prints 'N entries'.
  _hk_sandbox; printf '%s\n' '.kanban-wt/' '.kanban-wt.lock/' '.kanban-wt.lock.reap/' '.progress-records/' '.env' '.env.*' '!.env.example' > "$SB_WORK/.gitignore"; _hk_run
  [ "$_hk_rc" -eq 0 ] || cf "(d) the run exited $_hk_rc: $(printf '%s\n' "$_hk_out" | tail -3 | tr '\n' '|')"
  printf '%s\n' "$_hk_out" | grep -F '.gitignore: 1 entry added' >/dev/null || cf "(d) one missing entry did not print '1 entry added': $(printf '%s\n' "$_hk_out" | grep -F '.gitignore:')"
  teardown
  _hk_sandbox; _hk_run
  printf '%s\n' "$_hk_out" | grep -E '\.gitignore: [2-9][0-9]* entries added' >/dev/null || cf "(d) several missing entries did not print 'N entries added': $(printf '%s\n' "$_hk_out" | grep -F '.gitignore:')"
  printf '%s\n' "$_hk_out" | grep -F 'entr(y|ies)' >/dev/null && cf "(d) the pattern 'entr(y|ies)' is printed as text"
  teardown

  finish "$L"
}

# CASE — the human's act is worded the same in every place the kit names it.
case_the_hooks_act_is_worded_the_same_wherever_the_kit_names_it() {
  cf_reset
  local L="the act that turns the agent's hooks on (the command, where it is taken, the restart) is worded the same in kit-init's closing output, the /start skill, SEED.md, MANUAL.md and EXTRACTION.md"
  if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "process/SEED.md and process/MANUAL.md are the project's own on an adopted tree"; return; fi
  local f missing=""
  for f in scripts/kit-init.sh .claude/skills/start/SKILL.md process/SEED.md process/MANUAL.md process/EXTRACTION.md; do
    if [ ! -f "$REAL_REPO_ROOT/$f" ]; then cf "(control) $f is absent, so its wording was not read"; continue; fi
    grep -E '\./scripts/agent-setup\.sh (<agent>|\$AGENT)' "$REAL_REPO_ROOT/$f" >/dev/null || cf "$f does not name the command"
    grep -i 'in your own terminal, at the project root' "$REAL_REPO_ROOT/$f" >/dev/null || cf "$f does not say the act is taken in the human's own terminal at the project root"
    grep 'restart the session' "$REAL_REPO_ROOT/$f" >/dev/null || cf "$f does not say to restart the session"
  done
  for f in README.md .claude/skills/start/SKILL.md process/SEED.md process/MANUAL.md; do
    [ -f "$REAL_REPO_ROOT/$f" ] || continue
    grep -F -- '--no-hooks' "$REAL_REPO_ROOT/$f" >/dev/null || cf "$f does not name --no-hooks, the flag that leaves the hooks off"
    grep -i 'hooks' "$REAL_REPO_ROOT/$f" | grep -i 'by default' >/dev/null || cf "$f does not say the hooks are wired by default"
  done
  grep -F -- '--no-hooks' "$REAL_REPO_ROOT/scripts/kit-init.sh" >/dev/null || cf "scripts/kit-init.sh does not name --no-hooks in its usage"
  grep -F 'Pass it only' "$REAL_REPO_ROOT/scripts/kit-init.sh" >/dev/null && cf "scripts/kit-init.sh still tells the human to pass --enable-hooks only when they have said yes"
  finish "$L"
}

# =============================================================================
# CASE — A RULE THAT IGNORES THE CARDS IS REFUSED BEFORE ANYTHING IS WRITTEN, AND A REPLACED HOOKS DIRECTORY IS NAMED.
# `*.md` in the project's .gitignore stops no `git add` of a directory, so the preflight passed, and the run stamped, committed and
# pushed before `git add` refused its scratch card, with git's words and no Next:. Rows: (cards) refused with no commit made and the
# rule's un-ignore command printed; (recipe) that command run as printed, kit-init completes; (hooks) the core.hooksPath and the hook
# the project had are named in the output, with how to keep them; (setup) setup.sh names them too, a second run says nothing, and a hooksPath that held no hook is only said to be replaced; (no hooks) a project with none sees no such line.
# =============================================================================
case_kit_init_refuses_ignored_cards_before_it_writes_and_names_the_hooks_it_replaces() {
  cf_reset
  local T="kit-init refuses a .gitignore that hides the cards before it commits, its printed command clears it, and it names the project's own git hooks when it replaces core.hooksPath"
  if ! has_kit_init; then skp "$T" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$T" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc n0 n1 line
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  printf '*.md\n!/progress.md\n!/ARCHIVE.md\n!/PROJECT.md\n' > "$SB_WORK/.gitignore"
  mkdir -p "$SB_WORK/.husky"; printf '#!/bin/sh\nexit 0\n' > "$SB_WORK/.husky/pre-commit"; chmod +x "$SB_WORK/.husky/pre-commit"
  git -C "$SB_WORK" add -A -f >/dev/null 2>&1
  publish_sandbox
  git -C "$SB_WORK" config core.hooksPath .husky
  n0="$(git -C "$SB_WORK" rev-list --count HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1 </dev/null)" && rc=0 || rc=$?
  n1="$(git -C "$SB_WORK" rev-list --count HEAD)"
  [ "$rc" -eq 1 ] || cf "(cards) kit-init exited $rc with the cards ignored, want the refusal's 1: $(printf '%s\n' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  [ "$n0" = "$n1" ] || cf "(cards) kit-init made $((n1 - n0)) commit(s) before it found the cards ignored"
  printf '%s\n' "$out" | grep -F 'IGNORED' | grep -F 'progress/todo/' >/dev/null || cf "(cards) the refusal does not name progress/todo/ as ignored: $(printf '%s\n' "$out" | tail -6 | tr '\n' '|' | cut -c1-400)"
  printf '%s\n' "$out" | grep '^Next: ' >/dev/null || cf "(cards) the refusal prints no Next: line"
  line="$(printf '%s\n' "$out" | grep -F '>> .gitignore' | sed 's/^ *//')"
  if [ -n "$line" ] && [ "$n0" = "$n1" ]; then
    git -C "$SB_WORK" config core.hooksPath /dev/null   # the recipe's commit is the operator's; the hooks are not this row's subject
    ( cd "$SB_WORK" && bash -c "$line" ) >/dev/null 2>&1 || cf "(recipe) the printed un-ignore command failed: $line"
    git -C "$SB_WORK" config core.hooksPath .husky
    out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1 </dev/null)" && rc=0 || rc=$?
    [ "$rc" -eq 0 ] || cf "(recipe) kit-init after the printed command exited $rc: $(printf '%s\n' "$out" | grep -E '✗|Error|IGNORED' | tr '\n' '|' | cut -c1-400)"
    printf '%s\n' "$out" | grep -F "core.hooksPath was '.husky' (pre-commit)" >/dev/null || cf "(hooks) the output does not name the replaced core.hooksPath and its hook: $(printf '%s\n' "$out" | grep -i 'hook' | head -4 | tr '\n' '|' | cut -c1-400)"
    printf '%s\n' "$out" | grep -F 'To keep a check, call it from' >/dev/null || cf "(hooks) the output does not say how to keep the project's own checks"
    [ -x "$SB_WORK/.husky/pre-commit" ] || cf "(hooks) the project's own hook file was changed"
    if [ -f "$SB_WORK/setup.sh" ]; then
      git -C "$SB_WORK" config core.hooksPath .husky
      out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )" || true
      printf '%s\n' "$out" | grep -F "core.hooksPath was '.husky' (pre-commit)" >/dev/null || cf "(setup) setup.sh does not name the core.hooksPath it replaces: $(printf '%s\n' "$out" | grep -i 'hook' | head -4 | tr '\n' '|' | cut -c1-400)"
      out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )" || true
      printf '%s\n' "$out" | grep -F 'git hooks wired' >/dev/null || cf "(setup) (control) a second setup.sh does not say the hooks are wired"
      printf '%s\n' "$out" | grep -F 'YOUR OWN GIT HOOKS' >/dev/null && cf "(setup) a second setup.sh takes the kit's own hooks for the project's"
      git -C "$SB_WORK" config core.hooksPath gone-hooks
      out="$( cd "$SB_WORK" && ./setup.sh --kit-only 2>&1 )" || true
      printf '%s\n' "$out" | grep -F "core.hooksPath was 'gone-hooks', where no hook that runs was found" >/dev/null || cf "(setup) a core.hooksPath that held no hook is not named as one: $(printf '%s\n' "$out" | grep -i 'hook' | head -4 | tr '\n' '|' | cut -c1-400)"
      printf '%s\n' "$out" | grep -E 'YOUR OWN GIT HOOKS|files are still there' >/dev/null && cf "(setup) a folder with no hook is said to hold hooks that no longer run"
    fi
  else cf "(recipe) no un-ignore command to run"; fi
  teardown
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  publish_sandbox
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' 2>&1 </dev/null)" && rc=0 || rc=$?
  [ "$rc" -eq 0 ] || cf "(no hooks) (control) kit-init exited $rc: $(printf '%s\n' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'YOUR OWN GIT HOOKS' >/dev/null && cf "(no hooks) a project with no hooks of its own is told they no longer run"
  teardown
  finish "$T"
}

# =============================================================================
# CASE — THE RECIPE A kit-init REFUSAL PRINTS, WALKED AS PRINTED, ENDS IN AN ADOPTED PROJECT.
# A refusal writes its own record under .progress-records/ and then prints a recipe that holds `git add -A`. In a project that keeps
# its own .gitignore nothing ignored that folder, so the recipe committed it, and the next run stopped at its push over a tree its
# own record had changed. Rows: (walk) the printed steps, run as printed over a project with its own .gitignore and no commit yet,
# after a refusal inside git and one before `git init`: no record is committed and kit-init exits 0; (tracked) a project whose
# trunk already holds the folder is refused before anything is written, and the printed command clears it; (lived) one a run has
# stamped since is refused as already lived, whose own steps git refuses over that change, so the command stands before them; (behind) the same in
# a checkout behind its trunk whose later commit changed the same record, every printed step run as printed: the merge is a fast-forward only
# while no new commit stands before it, and git refuses it over a changed record; where that commit untracked the folder, no untrack command. These
# three run with a role set that has no PM and the hooks on, so a command that names a role of its own is refused; (staged) one that has
# it in the index alone, with no commit, is given the command for that.
# =============================================================================
# _rk_prose_bad — of the recipe on stdin, the prose lines a whole paste trips over. A command is a line indented by eight spaces, whatever its
# first word; any other line is prose, and is named when it holds a character a shell acts on or opens with a word that opens a construct (`if`
# swallows every line below it), ends the shell or reads the next line.
_rk_prose_bad() {
  grep -v '^        [^ ]' | grep -E "[]['\"\`\$\\;&|<>(){}*?!~]|^ *(if|then|elif|else|fi|for|foreach|while|until|repeat|select|case|esac|do|done|end|function|time|coproc|nocorrect|noglob|exec|exit|logout|read)( |\$)" || true
}
case_the_recipe_a_kit_init_refusal_prints_commits_no_progress_record() {
  cf_reset
  local T="the recipe a kit-init refusal prints, walked as printed in a project with its own .gitignore, commits no .progress-records/ and ends in an adopted project; a project that already tracks the folder is refused with the command that untracks it"
  if ! has_kit_init; then skp "$T" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$T" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local out rc row bare bad rec step text n0 hat="" set_=""
  # The reading itself, on planted lines: a git in prose is prose, an `if` that opens a line is found, a command and plain prose are not.
  bad="$(printf '%s\n' "  git keeps the bare side's HEAD" '  if the trunk is absent, make it' '  Step 2, the trunk if it is absent:' "        git commit -m '[PM] init'" '  iffy words, done' | _rk_prose_bad | tr '\n' '|')"
  [ "$bad" = "  git keeps the bare side's HEAD|  if the trunk is absent, make it|" ] || cf "(instrument) the prose reading gave [$bad] on the planted lines"
  _rk_run() { out="$( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR ${hat:+"KIT_INIT_ROLE=$hat"} ./scripts/kit-init.sh --prefix SBX --trunk "$SB_TRUNK" --gate-command '/bin/echo green' ${set_:+--roles "$set_"} 2>&1 </dev/null)" && rc=0 || rc=$?; }
  for row in "inside git" "before git"; do
    kit_init_sandbox
    _neu_array "$SB_WORK/scripts/verify.sh" GATES
    printf 'node_modules/\n' > "$SB_WORK/.gitignore"
    rm -rf "$SB_WORK/.git" "$SB_WORK/.progress-records"
    [ "$row" != "before git" ] || { _rk_run; [ "$rc" -ne 0 ] || cf "($row) (premise) kit-init ran outside git"; }
    git -C "$SB_WORK" init -q && git -C "$SB_WORK" config user.name t && git -C "$SB_WORK" config user.email t@example.invalid
    _rk_run
    [ "$rc" -eq 1 ] || cf "($row) (premise) kit-init with no remote exited $rc, want the refusal's 1: $(printf '%s\n' "$out" | tail -3 | tr '\n' '|' | cut -c1-240)"
    ls "$SB_WORK/.progress-records/"*.tsv >/dev/null 2>&1 || cf "($row) (premise) the refusal left no record, so there is nothing to commit"
    # The printed steps, in order, with the one path a reader fills in.
    bare="$SB_TMP/rk-$(printf '%s' "$row" | tr ' ' '-').git"
    rec="$(printf '%s\n' "$out" | awk '/^  The remote \+ trunk recipe/ { on = 1 } /^  Step 4 names/ { on = 0 } on && /^        [^ ]/ { sub(/^ */, ""); print }' | sed "s|/path/to/[^ ]*|$bare|")"
    [ "$(printf '%s\n' "$rec" | grep -c .)" -eq 7 ] || cf "($row) (instrument) read $(printf '%s\n' "$rec" | grep -c .) step(s) of the printed recipe, want 7: $(printf '%s' "$rec" | tr '\n' '|' | cut -c1-300)"
    # A person drags over the whole recipe, prose included, into an interactive zsh, which reads no # as a comment: outside a command no quote,
    # bracket, `;` or other character a shell acts on, and behind a command no remark.
    text="$(printf '%s\n' "$out" | awk '/^  The remote \+ trunk recipe/ { on = 1 } on')"
    [ -n "$text" ] || cf "($row) (instrument) no recipe in the refusal"
    ! printf '%s\n' "$text" | grep '#' >/dev/null || cf "($row) the recipe holds a #: $(printf '%s\n' "$text" | grep '#' | head -2 | tr '\n' '|' | cut -c1-240)"
    bad="$(printf '%s\n' "$text" | _rk_prose_bad)"
    [ -z "$bad" ] || cf "($row) the recipe's prose holds a character a shell acts on, or opens a line with a word the shell reserves: $(printf '%s\n' "$bad" | head -2 | tr '\n' '|' | cut -c1-240)"
    while IFS= read -r step; do
      [ -n "$step" ] || continue
      case "$step" in "git switch -c"*) [ "$(git -C "$SB_WORK" symbolic-ref --short HEAD 2>/dev/null)" != "$SB_TRUNK" ] || continue ;; esac   # "if the trunk does not exist yet"
      ( cd "$SB_WORK" && bash -c "$step" ) >"$SB_TMP/rk.out" 2>&1 </dev/null || cf "($row) the printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/rk.out" | cut -c1-200)"
    done <<RK_STEPS_EOF
$rec
RK_STEPS_EOF
    [ -z "$(git -C "$SB_WORK" ls-files -- .progress-records)" ] || cf "($row) the recipe's git add -A committed the refusal's own record: $(git -C "$SB_WORK" ls-files -- .progress-records | tr '\n' ' ')"
    _rk_run
    [ "$rc" -eq 0 ] || cf "($row) kit-init after its own recipe exited $rc: $(printf '%s\n' "$out" | grep -E '✗|[Ee]rror|cannot' | head -4 | tr '\n' '|' | cut -c1-300)"
    teardown
  done

  # (tracked) the folder is on the trunk already, as the recipe used to leave it.
  set_="$(printf '%s' "$KIT_NEUTRAL_ROLE_PREFIXES" | tr '|' '\n' | grep -vx "$(_ki_hat_doc)" | sed -n 1,2p | tr '\n' '|')"; set_="${set_%|}"; hat="${set_%%|*}"
  kit_init_sandbox
  _neu_array "$SB_WORK/scripts/verify.sh" GATES
  printf 'node_modules/\n' > "$SB_WORK/.gitignore"
  mkdir -p "$SB_WORK/.progress-records"; printf 'an old record\n' > "$SB_WORK/.progress-records/2026-01-01.tsv"
  git -C "$SB_WORK" add -A -f >/dev/null 2>&1
  publish_sandbox
  n0="$(git -C "$SB_WORK" rev-list --count HEAD)"
  _rk_run
  [ "$rc" -eq 1 ] && [ "$(git -C "$SB_WORK" rev-list --count HEAD)" = "$n0" ] || cf "(tracked) kit-init exited $rc after $(( $(git -C "$SB_WORK" rev-list --count HEAD) - n0 )) commit(s), want a refusal before the first"
  [ -z "$(git -C "$SB_WORK" status --porcelain -- scripts)" ] || cf "(tracked) kit-init stamped the tree before it stopped"
  step="$(printf '%s\n' "$out" | grep -F 'git rm -r' | sed 's/^ *//')"
  if [ -n "$step" ]; then
    ( cd "$SB_WORK" && bash -c "$step" ) >"$SB_TMP/rk.out" 2>&1 </dev/null || cf "(tracked) the printed command failed: $step — $(tr '\n' '|' < "$SB_TMP/rk.out" | cut -c1-200)"
    [ -f "$SB_WORK/.progress-records/2026-01-01.tsv" ] || cf "(tracked) the printed command deleted the records from disk"
    _rk_run
    [ "$rc" -eq 0 ] || cf "(tracked) kit-init after the printed command exited $rc: $(printf '%s\n' "$out" | grep -E '✗|[Ee]rror|cannot|•' | head -4 | tr '\n' '|' | cut -c1-300)"
    git -C "$SB_WORK" add -f .progress-records >/dev/null 2>&1; git -C "$SB_WORK" -c core.hooksPath=/dev/null commit -qm "as an older kit left it" >/dev/null 2>&1
    _rk_run
    printf '%s\n' "$out" | grep -F 'already lived' >/dev/null || cf "(lived) (premise) a second kit-init was not refused as already lived: $(printf '%s\n' "$out" | grep '✗' | cut -c1-200)"
    printf '%s\n' "$out" | awk '/git rm -r .*\.progress-records/ && !/git push/ { rm = NR } /git revert --no-commit/ { rv = NR } END { exit !(rm && rv && rm < rv) }' \
      || cf "(lived) the refusal does not print the untrack command, without a push, before its git revert: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-400)"
    # (behind, untracked there) the trunk's later commit untracked the folder, so after the merge an untrack command would only fail.
    git -C "$SB_WORK" rm -rq --cached -- .progress-records >/dev/null 2>&1; git -C "$SB_WORK" -c core.hooksPath=/dev/null commit -qm "untrack the records" >/dev/null 2>&1
    git -C "$SB_WORK" -c core.hooksPath=/dev/null push -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" reset -q --hard HEAD~1
    _rk_run
    printf '%s\n' "$out" | grep -F 'git merge --ff-only' >/dev/null || cf "(behind, untracked there) (premise) the refusal prints no fast-forward: $(printf '%s\n' "$out" | sed -n '/^Next/,$p' | tr '\n' '|' | cut -c1-400)"
    ! printf '%s\n' "$out" | grep -F 'git rm -r' >/dev/null || cf "(behind, untracked there) the refusal prints an untrack command that the merge leaves nothing for"
    git -C "$SB_WORK" -c core.hooksPath=/dev/null push -qf origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" reset -q --hard
    # (behind) the trunk holds one commit more than this checkout, and that commit changed the record this refusal appends to.
    rec="$(basename "$(ls "$SB_WORK/.progress-records/"*.tsv | tail -1)")"
    git -C "$SB_WORK" ls-files --error-unmatch ".progress-records/$rec" >/dev/null 2>&1 || cf "(behind) (premise) today's record $rec is not tracked"
    printf 'a record of another clone\n' >> "$SB_WORK/.progress-records/$rec"
    git -C "$SB_WORK" -c core.hooksPath=/dev/null commit -q -m "a later commit" -- .progress-records >/dev/null 2>&1
    git -C "$SB_WORK" -c core.hooksPath=/dev/null push -q origin "$SB_TRUNK" >/dev/null 2>&1; git -C "$SB_WORK" reset -q --hard HEAD~1
    _rk_run
    rec="$(printf '%s\n' "$out" | grep -E '^        (cd|git|[A-Z_]+=[^ ]+ git|rm) ' | sed 's/^ *//')"
    printf '%s\n' "$rec" | grep -F 'git merge --ff-only' >/dev/null && printf '%s\n' "$rec" | grep -F 'git rm -r' >/dev/null \
      || cf "(behind) (premise) the refusal does not print both a fast-forward and the untrack command: $(printf '%s' "$rec" | tr '\n' '|' | cut -c1-400)"
    while IFS= read -r step; do
      [ -n "$step" ] || continue
      ( cd "$SB_WORK" && bash -c "$step" ) >"$SB_TMP/rk.out" 2>&1 </dev/null || cf "(behind) the printed step failed: $step — $(tr '\n' '|' < "$SB_TMP/rk.out" | cut -c1-300)"
    done <<RK_BEHIND_EOF
$rec
RK_BEHIND_EOF
    _rk_run
    [ "$rc" -eq 0 ] || cf "(behind) kit-init after the printed steps exited $rc: $(printf '%s\n' "$out" | grep -E '✗|[Ee]rror|cannot|•' | head -4 | tr '\n' '|' | cut -c1-300)"
  else cf "(tracked) the refusal prints no git rm command: $(printf '%s\n' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"; fi
  teardown

  hat=""; set_=""
  # (staged) in the index, in no commit: a commit command would have nothing to commit, or would commit the kit under the wrong subject.
  kit_init_sandbox
  printf 'node_modules/\n' > "$SB_WORK/.gitignore"
  rm -rf "$SB_WORK/.git"; git -C "$SB_WORK" init -q
  mkdir -p "$SB_WORK/.progress-records"; printf 'an old record\n' > "$SB_WORK/.progress-records/2026-01-01.tsv"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  _rk_run
  step="$(printf '%s\n' "$out" | grep -F 'git rm -r' | sed 's/^ *//')"
  case "$step" in ''|*commit*) cf "(staged) the refusal's command for a folder no commit holds is '${step:-missing}', want a git rm alone" ;; esac
  ( cd "$SB_WORK" && bash -c "${step:-false}" ) >/dev/null 2>&1 && [ -z "$(git -C "$SB_WORK" ls-files -- .progress-records)" ] || cf "(staged) after the printed command the folder is still in the index"
  teardown

  # (link) a folder that is a symbolic link leads to a directory of somebody's own, which must not start ignoring its files.
  kit_init_sandbox
  rm -rf "$SB_WORK/.progress-records"; mkdir -p "$SB_TMP/rk-own"; ln -s "$SB_TMP/rk-own" "$SB_WORK/.progress-records"
  ( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR bash -c '. ./scripts/lib/progress-record.sh; kit_progress kit-init.sh info "a record"' ) >/dev/null 2>&1
  ls "$SB_TMP/rk-own/"*.tsv >/dev/null 2>&1 || cf "(link) (premise) no record was written through the link"
  [ ! -e "$SB_TMP/rk-own/.gitignore" ] || cf "(link) an ignore file was written through the link, into a directory that is not the kit's"
  teardown
  unset -f _rk_run
  finish "$T"
}

# =============================================================================
# CASE — A READER THAT STOPS EARLY DOES NOT STOP DAY ONE HALF WAY.
# `kit-init.sh … | head -20` ended the run at its next line of output: files stamped and nothing committed, or the scratch card left on the board, and the
# caller read a ✓ line and `head`'s own status 0. Judged by what is on disk and on the remote, because what the reader never read is not shown.
#   (one)     stdout and stderr are one pipe, the reader takes one line;
#   (out)     stdout alone is the pipe, stderr a file: also no write error there;
#   (ignored) one pipe, SIGPIPE ignored, as an agent's shell may have it: each write then fails and `set -e` ended the run;
#   (refused) CONTROL: a refusal through a pipe that is read to its end is, word for word and by its status, the refusal written to a file;
#   (gone)    a tree without scripts/lib/hold-output.sh is refused in the preflight, by name, with nothing written.
# =============================================================================
case_kit_init_finishes_when_its_reader_stops_early() {
  cf_reset
  local L="kit-init.sh piped into a reader that takes one line and leaves still commits, pushes and proves day one, with stdout and stderr as one pipe or stdout alone, SIGPIPE ignored or not"
  local row rc rf ef n a b
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  for row in one out ignored; do
    kit_init_sandbox; publish_sandbox
    rf="$SB_TMP/ki-rc"; ef="$SB_TMP/ki-err"; : > "$ef"
    (
      [ "$row" != ignored ] || trap '' PIPE
      if [ "$row" = out ]; then
        { "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>"$ef"; echo $? > "$rf"; } | sed 1q >/dev/null
      else
        { "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1; echo $? > "$rf"; } | sed 1q >/dev/null
      fi
    )
    rc="$(cat "$rf" 2>/dev/null)"
    [ "$rc" = 0 ] || cf "($row) kit-init ended with status ${rc:-none} once its reader had gone"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "($row) the tree is not clean: $(git -C "$SB_WORK" status --porcelain | tr '\n' '|' | cut -c1-200)"
    git -C "$SB_ORIGIN" log --format=%s "$SB_TRUNK" 2>/dev/null | grep -F 'kit-init: initialize the kit' >/dev/null || cf "($row) the initialization is not on the remote's trunk"
    git -C "$SB_ORIGIN" log --format=%s -1 "$SB_TRUNK" 2>/dev/null | grep -F 'remove the scratch card' >/dev/null || cf "($row) the last commit on the remote's trunk is not the scratch card's removal: $(git -C "$SB_ORIGIN" log --format=%s -1 "$SB_TRUNK" 2>/dev/null)"
    n="$(find "$SB_WORK/progress" -name 'SBX-000*' | grep -c .)"
    [ "$n" -eq 0 ] || cf "($row) the scratch card is still in a column of the board"
    git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK" -- progress 2>/dev/null | grep -F 'SBX-000' >/dev/null && cf "($row) the scratch card is still on the remote's trunk"
    grep -i 'broken pipe\|write error' "$ef" >/dev/null && cf "($row) stderr holds a write error: $(head -c 200 "$ef")"
    teardown
  done
  kit_init_sandbox; publish_sandbox
  a=0; "$SB_WORK/scripts/kit-init.sh" --trunk "$SB_TRUNK" > "$SB_TMP/ki-file" 2>&1 || a=$?
  { b=0; "$SB_WORK/scripts/kit-init.sh" --trunk "$SB_TRUNK" 2>&1 || b=$?; echo "$b" > "$SB_TMP/ki-rc"; } | cat > "$SB_TMP/ki-pipe"
  b="$(cat "$SB_TMP/ki-rc")"
  { [ "$a" -eq 2 ] && [ "$b" = "$a" ]; } || cf "(refused) a missing --prefix exits $a into a file and $b into a pipe, want 2 for both"
  cmp -s "$SB_TMP/ki-file" "$SB_TMP/ki-pipe" || cf "(refused) the refusal through a pipe is not the refusal written to a file"
  grep -F -- '--prefix is required' "$SB_TMP/ki-pipe" >/dev/null || cf "(refused) the refusal through a pipe lost its words"
  rm -f "$SB_WORK/scripts/lib/hold-output.sh"
  a=0; "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" > "$SB_TMP/ki-file" 2>&1 || a=$?
  [ "$a" -eq 1 ] || cf "(gone) a tree without scripts/lib/hold-output.sh exits $a, want 1"
  grep -F 'scripts/lib/hold-output.sh is missing' "$SB_TMP/ki-file" >/dev/null || cf "(gone) the missing library is not named"
  grep -F 'NOTHING WAS WRITTEN' "$SB_TMP/ki-file" >/dev/null || cf "(gone) the refusal does not say that nothing was written"
  finish "$L"
  teardown
}
