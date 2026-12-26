# KIT-CLASS: MIXED — self-test harness, kit-upgrade cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/upgrade.sh — sourced by scripts/test/run.sh, never run on its own.
# scripts/kit-upgrade.sh, driven over a fabricated old/new kit pair, and check-board.sh's
# upgrade arm. The pair is two tiny trees, each with its own process/KIT-MANIFEST,
# KIT-VERSION and KIT-RELEASE-NOTES.md; the script under test is the real one, copied into
# the NEW tree, because the NEW kit is where an adopter runs it from.
# =============================================================================

# _ku_scaffold_pair <old version> <new version> — like _ku_pair, but the old kit's AGENTS.md
# carries the harness's own KIT_SCAFFOLD_MARK (process/EXTRACTION.md's sentinel; fixtures.sh
# declares it, never derived from check-board.sh or kit-upgrade.sh, the two consumers) and the
# new kit's AGENTS.md carries it too — a day-one tree that has not graduated. The caller then
# chooses whether to simulate graduation (overwrite the target's AGENTS.md without the mark, add
# a CLAUDE.md adapter without it) before running the upgrade.
_ku_scaffold_pair() {
  _ku_pair "$1" "$2"
  # BOTH carry the sentinel (neither has graduated at the SOURCE side), but their bodies differ —
  # as real releases' stub wording has — so the new kit's copy is not byte-identical to the old
  # one's and the classification cannot take the "kit did not change it" shortcut before reaching
  # the scaffolding guard.
  { printf '%s\n' "$KIT_SCAFFOLD_MARK"; printf '# AGENTS.md — this project has not been set up yet (old)\n'; } \
    > "$KU_OLD/AGENTS.md"
  _ku_manifest "$KU_OLD"
  { printf '%s\n' "$KIT_SCAFFOLD_MARK"; printf '# AGENTS.md — this project has not been set up yet (new)\n'; } \
    > "$KU_NEW/AGENTS.md"
  _ku_manifest "$KU_NEW"
  rm -rf "$KU_T"
  _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
}
# _ku_recs <records dir> <rule> — how many records carry refusal=<rule>.
_ku_recs() { cat "$1"/*.tsv 2>/dev/null | grep -cE "refusal=$2([[:space:]]|\$)" || true; }

# =============================================================================
# CASE — --finish STAMPS ONLY A DONE CHECKLIST, AND ITS REFUSAL IS COUNTABLE.
#
# With an item unmarked, --finish exits non-zero, leaves KIT-VERSION alone and writes one progress
# record carrying refusal=upgrade-checklist-unmarked INTO THE TARGET's record directory — run from
# elsewhere, the record must still land where the project's records are. Marked but uncommitted,
# it refuses too: removing the checklist would lose the marks. Marked and committed, it stamps
# KIT-VERSION and the manifest from the new kit, and removes the checklist and staging.
# =============================================================================
case_kit_upgrade_stamps_only_when_the_checklist_is_done() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish refuses while a checklist item is unmarked, leaving one refusal record in the target, and stamps KIT-VERSION and the manifest only when every item is marked"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the first run exited $(_ku_rc up): $(_ku_out up)"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage the upgrade" >/dev/null 2>&1

  local recs="$KU_T/.progress-records" n
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish exited 0 with items unmarked"
  grep -F 'upgrade-checklist-unmarked' "$SB_TMP/fin1.out" >/dev/null || grep -Fi 'unmarked' "$SB_TMP/fin1.out" >/dev/null \
    || cf "--finish's refusal does not say an item is unmarked: $(_ku_out fin1)"
  n="$(_ku_recs "$recs" upgrade-checklist-unmarked)"
  [ "${n:-0}" -eq 1 ] || cf "$n record(s) carrying refusal=upgrade-checklist-unmarked in the target's .progress-records/, want 1: $(ls "$recs" 2>/dev/null | tr '\n' ' ')"
  grep -F 'only a person can do' "$SB_TMP/fin1.out" | grep -F 'process/UPGRADE-SEAT.md step 3' >/dev/null \
    || cf "the refusal names no way on for an act only a person can do: $(_ku_out fin1)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "--finish stamped with an item unmarked: $(cat "$KU_T/process/KIT-VERSION")"
  [ -f "$KU_T/$KU_CHECKLIST_REL" ] || cf "the refused --finish removed the checklist"

  # Every item marked, not yet committed: the marks are the record, so --finish refuses to remove them.
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$KU_T/$KU_CHECKLIST_REL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_T/$KU_CHECKLIST_REL"
  _ku_run finu --finish --into "$KU_T"
  [ "$(_ku_rc finu)" != 0 ] || cf "--finish removed a marked checklist that was never committed"
  [ "$(_ku_recs "$recs" upgrade-checklist-uncommitted)" -eq 1 ] || cf "no refusal=upgrade-checklist-uncommitted record: $(_ku_out finu)"
  git -C "$KU_T" commit -qam "mark the checklist" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish with every item marked exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "--finish did not stamp 0.2.0: $(cat "$KU_T/process/KIT-VERSION")"
  cmp -s "$KU_T/process/KIT-MANIFEST" "$KU_NEW/process/KIT-MANIFEST" || cf "--finish did not write the new kit's manifest"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "--finish left the checklist behind"
  [ ! -e "$KU_T/.kit-upgrade" ] || cf "--finish left .kit-upgrade/ behind"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY REFUSAL EXITS NON-ZERO AND LEAVES ONE RECORD NAMING ITS RULE.
#
# One arm per rule id the contract names: no --into; a target that is not a repository's top
# level; a source that is not an unpacked kit; a source that IS the target; a target dirty under a
# path the upgrade would write; an upgrade already in progress to another version; a target older
# than the tree; --finish with nothing in progress. Each asserts the tree was left as it was.
# =============================================================================
case_kit_upgrade_refuses_with_a_record() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh refuses, exiting non-zero with one refusal=<rule-id> record, on every condition its contract names"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local R="$SB_TMP/recs" tag rule want rc

  # _ku_refused <tag> <rule> <want status or 'nz'> — asserts status and exactly one record.
  _ku_refused() {
    rc="$(_ku_rc "$1")"
    if [ "$3" = nz ]; then [ "$rc" != 0 ] || cf "($1) exited 0, want a refusal: $(_ku_out "$1")"
    else [ "$rc" = "$3" ] || cf "($1) exited $rc, want $3: $(_ku_out "$1")"; fi
    [ "$(_ku_recs "$R" "$2")" -eq 1 ] || cf "($1) no single refusal=$2 record in $R: $(cat "$R"/*.tsv 2>/dev/null | tr '\n' '|' | cut -c1-200)"
    rm -rf "$R"
  }
  _ku_krun() { local t="$1"; shift; KU_RECDIR="$R" _ku_run "$t" "$@"; }

  _ku_krun a;                               _ku_refused a upgrade-no-target 2
  mkdir -p "$SB_TMP/plain";  _ku_krun b --into "$SB_TMP/plain";  _ku_refused b upgrade-target-not-a-repo nz
  _ku_krun b2 --into "$KU_T/process";                            _ku_refused b2 upgrade-target-not-a-repo nz

  # a source with no manifest beside it
  mkdir -p "$SB_TMP/nokit/scripts/lib"
  cp "$KU_NEW/scripts/kit-upgrade.sh" "$SB_TMP/nokit/scripts/"; cp "$KU_NEW/scripts/lib/"*.sh "$SB_TMP/nokit/scripts/lib/"
  rc=0; ( cd "$KU_ELSE" && KIT_PROGRESS_DIR="$R" "$SB_TMP/nokit/scripts/kit-upgrade.sh" --into "$KU_T" ) >"$SB_TMP/c.out" 2>&1 || rc=$?
  printf '%s' "$rc" > "$SB_TMP/c.rc";                             _ku_refused c upgrade-source-not-a-kit nz
  grep -F 'it has no process/KIT-MANIFEST and process/KIT-VERSION' "$SB_TMP/c.out" >/dev/null \
    || cf "(c) a source with neither file does not name both: $(_ku_out c)"

  # a clone of the kit's repository: process/KIT-VERSION is there, process/KIT-MANIFEST is not. The refusal names
  # the file actually missing, the clone case and the command that writes it.
  mkdir -p "$SB_TMP/nokit2/scripts/lib" "$SB_TMP/nokit2/process"
  cp "$KU_NEW/scripts/kit-upgrade.sh" "$SB_TMP/nokit2/scripts/"; cp "$KU_NEW/scripts/lib/"*.sh "$SB_TMP/nokit2/scripts/lib/"
  cp "$KU_NEW/process/KIT-VERSION" "$SB_TMP/nokit2/process/"
  rc=0; ( cd "$KU_ELSE" && KIT_PROGRESS_DIR="$R" "$SB_TMP/nokit2/scripts/kit-upgrade.sh" --into "$KU_T" ) >"$SB_TMP/c2.out" 2>&1 || rc=$?
  printf '%s' "$rc" > "$SB_TMP/c2.rc";                            _ku_refused c2 upgrade-source-not-a-kit nz
  grep -F 'it has no process/KIT-MANIFEST.' "$SB_TMP/c2.out" >/dev/null \
    || cf "(c2) a clone's refusal does not name only the file missing: $(_ku_out c2)"
  grep -F 'process/KIT-VERSION.' "$SB_TMP/c2.out" >/dev/null \
    && cf "(c2) a clone's refusal names process/KIT-VERSION, which the clone has: $(_ku_out c2)"
  grep -F './scripts/kit-manifest.sh' "$SB_TMP/c2.out" >/dev/null \
    || cf "(c2) a clone's refusal does not name the command that writes the manifest: $(_ku_out c2)"

  # the source is the target: the adopter's own copy, after a first upgrade, run at its own tree
  local self="$SB_TMP/selfkit"; cp -R "$KU_NEW" "$self"
  git init -q "$self" >/dev/null 2>&1
  rc=0; ( cd "$KU_ELSE" && KIT_PROGRESS_DIR="$R" "$self/scripts/kit-upgrade.sh" --into "$self" ) >"$SB_TMP/d.out" 2>&1 || rc=$?
  printf '%s' "$rc" > "$SB_TMP/d.rc";                             _ku_refused d upgrade-source-is-target nz

  # dirty under a path it would write: a.txt as shipped in the working tree, edited in HEAD
  printf 'a1 committed edit\n' > "$KU_T/a.txt"; git -C "$KU_T" commit -qam "edit a" >/dev/null 2>&1
  printf 'a1\n' > "$KU_T/a.txt"
  _ku_krun e --into "$KU_T";                                     _ku_refused e upgrade-target-dirty nz
  [ "$(cat "$KU_T/a.txt")" = a1 ] || cf "(e) the refused run changed a.txt"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "(e) the refused run wrote a checklist"
  git -C "$KU_T" checkout -q -- a.txt

  # an upgrade already in progress, to another version
  mkdir -p "$KU_T/.kit-upgrade"; printf '0.1.5\n' > "$KU_T/.kit-upgrade/KIT-VERSION"
  printf 'target: 0.1.5\n\n- [ ] something\n' > "$KU_T/$KU_CHECKLIST_REL"
  _ku_krun f --into "$KU_T";                                     _ku_refused f upgrade-checklist-other-version nz
  rm -rf "$KU_T/.kit-upgrade" "$KU_T/${KU_CHECKLIST_REL:?}"

  # --finish with nothing in progress
  _ku_krun g --finish --into "$KU_T";                            _ku_refused g upgrade-nothing-to-finish nz

  # a target older than the tree
  printf '0.3.0\n' > "$KU_T/process/KIT-VERSION"; git -C "$KU_T" commit -qam "pretend 0.3.0" >/dev/null 2>&1
  _ku_krun h --into "$KU_T";                                     _ku_refused h upgrade-target-older nz
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "(h) the refused run wrote a checklist"
  [ -z "$(git -C "$KU_T" status --porcelain)" ] || cf "a refused run left the tree changed: $(git -C "$KU_T" status --porcelain | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — NOTHING STAGED FOR MERGING CAN BE READ AS LIVE CONFIGURATION.
#
# A staged copy sits inside the adopter's repository. Under its live name, a staged skill, agent
# doc, or AGENTS.md is loaded by a harness session as instructions, and a staged
# .gitignore or .gitattributes governs the staging tree for git. So merge items are planted at
# .claude/skills/x/SKILL.md, AGENTS.md and .gitignore, and under .kit-upgrade/ no path may carry a
# `.claude` component or one of those basenames; each checklist item must name its staged copy,
# and that copy must exist and hold the new kit's bytes. The live-name check below also watches for
# the legacy CLAUDE.md basename — an adopter upgrading from a kit version that shipped CLAUDE.md
# may still have one, and staging a merge copy under it would be read as live exactly as AGENTS.md
# would be, so the protection stays even once nothing still *produces* that name.
# =============================================================================
case_kit_upgrade_stages_nothing_live() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh stages merge copies under names no harness or git reads as live: no .claude component, no AGENTS.md, CLAUDE.md, SKILL.md, .gitignore or .gitattributes basename under .kit-upgrade/, and each item names its staged copy exactly"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  mkdir -p "$KU_ELSE"
  local d r live="" cl="$SB_TMP/project/$KU_CHECKLIST_REL" staged
  _ku_kit "$KU_OLD" 0.1.0 old; _ku_kit "$KU_NEW" 0.2.0 new
  for d in "$KU_OLD" "$KU_NEW"; do
    mkdir -p "$d/.claude/skills/x"
    printf 'skill %s\n' "${d##*-}" > "$d/.claude/skills/x/SKILL.md"
    printf 'agents %s\n' "${d##*-}" > "$d/AGENTS.md"
    printf '# %s\n*\n' "${d##*-}" > "$d/.gitignore"   # live, it would hide every staged sibling
    _ku_manifest "$d"
  done
  _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  printf 'skill mine\n' > "$KU_T/.claude/skills/x/SKILL.md"; printf 'agents mine\n' > "$KU_T/AGENTS.md"
  printf 'ignored-mine\n' > "$KU_T/.gitignore"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "more local law" >/dev/null 2>&1

  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up): $(_ku_out up)"
  [ -d "$KU_T/.kit-upgrade" ] || _control_did_not_run "stage any merge copy (no .kit-upgrade/ was written)"
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    case "/$r" in */.claude/*|*/.claude) live="$live $r" ;; esac
    case "${r##*/}" in AGENTS.md|CLAUDE.md|SKILL.md|.gitignore|.gitattributes) live="$live $r" ;; esac
  done <<KU_LIVE_EOF
$(cd "$KU_T" && find .kit-upgrade | sed 's|^\./||')
KU_LIVE_EOF
  [ -z "$live" ] || cf "staged under a name a harness or git reads as live:$live"
  for r in .claude/skills/x/SKILL.md AGENTS.md .gitignore; do
    staged="$(grep -F "merge $r " "$cl" 2>/dev/null | sed -n 's/.*the new copy is \([^ ]*\)$/\1/p')"
    if [ -z "$staged" ]; then
      cf "no merge item for $r names its staged copy"
    elif ! cmp -s "$KU_T/$staged" "$KU_NEW/$r"; then
      cf "the item for $r names $staged, which is not the new kit's copy"
    fi
  done
  [ "$(cat "$KU_T/AGENTS.md")" = "agents mine" ] || cf "the adopter's AGENTS.md was overwritten"
  local hidden; hidden="$(cd "$KU_T" && find .kit-upgrade -type f | sed 's|^\./||' | git check-ignore --stdin 2>/dev/null)"
  [ -z "$hidden" ] || cf "git ignores staged file(s), so committing the staging would silently drop them: $(printf '%s' "$hidden" | tr '\n' ' ')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A BUILD BETWEEN RELEASES IS READ AS ONE, ON EITHER SIDE.
#
# process/KIT-RELEASE-NOTES.md § How versions work: X.Y.Z+<tree> is a build after X.Y.Z whose
# newest notes section is Unreleased. From such a tree the next release's items may already be
# held, so they are listed and flagged; a target that is such a build brings its Unreleased items;
# two builds after one release differ only by Unreleased; a release is older than a build after it.
# =============================================================================
case_kit_upgrade_reads_a_between_release_version() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh reads X.Y.Z+<tree> on either side: the next release's items flagged as possibly held from a build, Unreleased items listed for a build target, and a release refused as older than a build after it"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cl
  _ku_held() { grep -F -- "$1" "$cl" | grep '^- \[ \] ' | grep -Fi 'may already' >/dev/null; }
  _ku_item() { grep -F -- "$1" "$cl" | grep '^- \[ \] ' >/dev/null; }

  # (a) from a build after 0.1.0, to the 0.2.0 release
  _ku_pair 0.1.0+1234abcd 0.2.0; cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 0 ] || cf "(a) exited $(_ku_rc a): $(_ku_out a)"
  _ku_held 'Item two-one' || cf "(a) from 0.1.0+1234abcd, [0.2.0]'s item is not flagged as possibly held"
  _ku_item 'Unreleased item U1' && cf "(a) a 0.2.0 release target listed an Unreleased item"

  # (b) from the 0.1.0 release, to a build after 0.2.0
  _ku_pair 0.1.0 0.2.0+abcdef12; cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run b --into "$KU_T"
  [ "$(_ku_rc b)" = 0 ] || cf "(b) exited $(_ku_rc b): $(_ku_out b)"
  _ku_item 'Item two-one' || cf "(b) [0.2.0]'s item is missing"
  _ku_held 'Item two-one' && cf "(b) from a release, [0.2.0]'s item is flagged as possibly held"
  _ku_item 'Unreleased item U1' || cf "(b) a build target did not list its Unreleased item"
  grep -qx 'target: 0.2.0+abcdef12' "$cl" || cf "(b) the checklist does not name the build target exactly"

  # (c) two builds after one release
  _ku_pair 0.2.0+11111111 0.2.0+22222222; cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run c --into "$KU_T"
  [ "$(_ku_rc c)" = 0 ] || cf "(c) exited $(_ku_rc c): $(_ku_out c)"
  _ku_held 'Unreleased item U1' || cf "(c) between two builds after 0.2.0, the Unreleased item is not flagged as possibly held"
  _ku_item 'Item two-one' && cf "(c) a build after 0.2.0 was given [0.2.0]'s item again"

  # (d) a release is older than a build after it
  _ku_pair 0.2.0+11111111 0.2.0
  _ku_run d --into "$KU_T"
  [ "$(_ku_rc d)" != 0 ] || cf "(d) 0.2.0+11111111 → 0.2.0 was not refused as older"
  grep -F 'upgrade-target-older' "$SB_TMP/d.out" >/dev/null || grep -Fi 'older' "$SB_TMP/d.out" >/dev/null \
    || cf "(d) the refusal does not say the target is older: $(_ku_out d)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — check-board.sh REPORTS AN OPEN UPGRADE, AND NEVER DECIDES THE VERDICT WITH IT.
#
# Its upgrade arm names the tree's KIT-VERSION and its form, and, while the checklist exists,
# the file and how many items are unmarked, with ⚠ while any is. It is marked `reports only`, so
# the verdict is the same with the arm cut out of a copy, and kit-init's filter drops its ⚠.
# =============================================================================
case_check_board_reports_an_open_upgrade() {
  cf_reset
  make_sandbox
  local L="check-board.sh's upgrade arm reports KIT-VERSION's form and an open checklist's unmarked items, advisory only"
  mkdir -p "$SB_WORK/process"
  printf '0.1.0+abcd1234\n' > "$SB_WORK/process/KIT-VERSION"
  printf 'target: 0.2.0\n\n- [ ] one\n- [x] two\n- [ ] three\n' > "$SB_WORK/$KU_CHECKLIST_REL"
  publish_sandbox
  local out sec one v1 v2 abl rc
  out="$(cb_run)"
  sec="$(printf '%s\n' "$out" | awk '/^\[[a-z]\] kit upgrade/{f=1; print; next} f && /^(\[[a-z]\]|──)/{exit} f')"
  one="$(printf '%s' "$sec" | tr '\n' '|')"
  if [ -z "$sec" ]; then
    cf "check-board.sh prints no '[x] kit upgrade' section"
  else
    printf '%s\n' "$sec" | grep -E '^\[[a-z]\] kit upgrade .*reports only' >/dev/null || cf "the header does not carry 'reports only': $one"
    printf '%s\n' "$sec" | grep -F '0.1.0+abcd1234' | grep -Fi 'between releases' >/dev/null \
      || cf "KIT-VERSION and its form are not reported: $one"
    printf '%s\n' "$sec" | grep '⚠' | grep -F "$KU_CHECKLIST_REL" | grep -F '2 of 3' >/dev/null \
      || cf "the open checklist is not reported with ⚠, its file and '2 of 3' unmarked: $one"
    printf '%s\n' "$sec" | grep '⚠' | grep -F -- '- [k]' >/dev/null || cf "the open checklist's line does not name the [k] mark: $one"
    printf '%s\n' "$sec" | grep -F '0.2.0' >/dev/null || cf "the checklist's target is not named: $one"
    v1="$(printf '%s\n' "$out" | grep '^── board-drift:')"
    abl="$SB_WORK/scripts/check-board-ablated.sh"
    awk '/^# BEGIN kit-upgrade arm/{skip=1} !skip{print} /^# END kit-upgrade arm/{skip=0}' "$SB_WORK/scripts/check-board.sh" > "$abl"; chmod +x "$abl"
    grep -q '\] kit upgrade' "$abl" && _control_did_not_run "delete the arm's marked block from a copy of check-board.sh"
    rc=0; v2="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/check-board-ablated.sh 2>&1 )" || rc=$?
    rm -f "$abl"
    v2="$(printf '%s\n' "$v2" | grep '^── board-drift:')"
    [ "$v1" = "$v2" ] || cf "the verdict moved with the arm: with '$v1', without '$v2'"
    local filt kept
    filt="$(awk '/KI_FINDINGS="\$\(printf/{f=1; next} f && /^[[:space:]]*'"'"' \| grep/{exit} f' "$SB_WORK/scripts/kit-init.sh")"
    if [ -z "$filt" ]; then
      _control_did_not_run "extract kit-init's advisory filter from kit-init.sh"
    else
      kept="$(printf '%s\n' "$out" | awk "$filt" | grep '⚠' | grep -F "$KU_CHECKLIST_REL" || true)"
      [ -z "$kept" ] || cf "kit-init's board self-check would count the open checklist as a finding: $kept"
    fi
  fi

  # every item marked: reported, no ⚠
  printf 'target: 0.2.0\n\n- [x] one\n- [x] two\n' > "$SB_WORK/$KU_CHECKLIST_REL"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] mark" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  sec="$(cb_run | awk '/^\[[a-z]\] kit upgrade/{f=1; print; next} f && /^(\[[a-z]\]|──)/{exit} f')"
  printf '%s\n' "$sec" | grep '⚠' >/dev/null && cf "a checklist with every item marked still carries ⚠: $(printf '%s' "$sec" | tr '\n' '|')"
  printf '%s\n' "$sec" | grep -F -- '--finish' >/dev/null || cf "a done checklist does not say to run --finish: $(printf '%s' "$sec" | tr '\n' '|')"

  # an item kept on purpose ([k]) is marked: counted, no ⚠
  printf 'target: 0.2.0\n\n- [k] one\n- [x] two\n' > "$SB_WORK/$KU_CHECKLIST_REL"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] keep" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  sec="$(cb_run | awk '/^\[[a-z]\] kit upgrade/{f=1; print; next} f && /^(\[[a-z]\]|──)/{exit} f')"
  printf '%s\n' "$sec" | grep '⚠' >/dev/null && cf "a checklist whose items are marked [x] and [k] still carries ⚠: $(printf '%s' "$sec" | tr '\n' '|')"
  printf '%s\n' "$sec" | grep -F 'every item marked (2)' >/dev/null || cf "a kept [k] item is not counted as marked (want 'every item marked (2)'): $(printf '%s' "$sec" | tr '\n' '|')"

  # no checklist, a release: says so
  git -C "$SB_WORK" rm -q "$KU_CHECKLIST_REL" >/dev/null 2>&1; printf '0.2.0\n' > "$SB_WORK/process/KIT-VERSION"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] finish" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  sec="$(cb_run | awk '/^\[[a-z]\] kit upgrade/{f=1; print; next} f && /^(\[[a-z]\]|──)/{exit} f')"
  printf '%s\n' "$sec" | grep -F '0.2.0' | grep -Fi 'a release' >/dev/null || cf "a bare KIT-VERSION is not reported as a release: $(printf '%s' "$sec" | tr '\n' '|')"
  printf '%s\n' "$sec" | grep -F "$KU_CHECKLIST_REL: none" >/dev/null || cf "no checklist is not reported as none: $(printf '%s' "$sec" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — check-board.sh's upgrade arm, WITH NO CHECKLIST ON THE TRUNK, NAMES THE DUTY AND WHAT IT READS.
#
# An absent checklist is the state of a project that never ran the upgrade, and of one whose upgrade is
# staged and committed but not yet landed. The arm reads the trunk, so both print "none"; the line must
# not read as "no upgrade due", must cite the rule that says a held release is run now, and must say
# that it reads the trunk and where the unlanded work is listed.
# =============================================================================
case_check_board_upgrade_line_names_the_duty_and_its_source() {
  cf_reset
  make_sandbox
  local L="check-board.sh's upgrade arm, with no checklist on the trunk, cites the upgrade rule's section and says it reads the trunk and that [f1] lists unlanded work, also while a checklist is committed locally"
  mkdir -p "$SB_WORK/process"
  printf '0.1.0\n' > "$SB_WORK/process/KIT-VERSION"
  publish_sandbox
  local sec one
  _ku_sec() { cb_run | awk '/^\[[a-z]\] kit upgrade/{f=1; print; next} f && /^(\[[a-z]\]|──)/{exit} f'; }
  _ku_check() {   # <state>
    sec="$(_ku_sec)"; one="$(printf '%s' "$sec" | tr '\n' '|')"
    printf '%s\n' "$sec" | grep -F "$KU_CHECKLIST_REL: none" >/dev/null || cf "$1: the checklist is not reported as none: $one"
    printf '%s\n' "$sec" | grep -F 'process/contracts/kit-upgrade.md § 2' | grep -F 'newer than KIT-VERSION' >/dev/null \
      || cf "$1: the line does not cite the rule's section for a release newer than KIT-VERSION: $one"
    printf '%s\n' "$sec" | grep -F 'trunk' | grep -F '[f1]' >/dev/null || cf "$1: the line does not say it reads the trunk and point at [f1]: $one"
    printf '%s\n' "$sec" | grep -Fi 'no upgrade in progress' >/dev/null && cf "$1: the line still says no upgrade is in progress: $one"
  }
  _ku_check "no checklist anywhere"

  # Mid-upgrade: the checklist is committed locally and not on the trunk.
  printf 'target: 0.2.0\n\n- [ ] one\n' > "$SB_WORK/$KU_CHECKLIST_REL"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] stage the upgrade" >/dev/null 2>&1
  [ -n "$(git -C "$SB_WORK" log "origin/$SB_TRUNK..HEAD" --format=%h 2>/dev/null)" ] || _control_did_not_run "commit the checklist locally without pushing it"
  _ku_check "checklist committed locally, not on the trunk"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE SHIPPED kit-upgrade.sh, RUN AGAINST A TREE MADE FROM THIS SAME KIT, CHANGES NOTHING.
#
# The tree is every path process/KIT-MANIFEST names, copied from this kit with its manifest, and
# committed. Run from outside it, the upgrade must find every file current and the version equal:
# exit 0, no checklist, no staging, a clean status. It exercises the real manifest's shape.
# =============================================================================
case_kit_upgrade_from_the_built_kit_is_a_no_op() {
  cf_reset
  make_sandbox
  local L="the shipped kit-upgrade.sh, run from this kit against a tree made from it, is a no-op: exit 0, no checklist, no staging, a clean tree"
  _ku_subject_or_fail "$L" || return
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" t="$SB_TMP/same" e="$SB_TMP/elsewhere" rel n=0 rc out
  mkdir -p "$t/process" "$e"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    # An optional member a project removed is named by the manifest and absent from this tree, so
    # this tree is not a whole kit to upgrade from: the case has no subject there.
    if [ ! -f "$REAL_REPO_ROOT/$rel" ] && _member_removed "$rel"; then
      skp_lived "$L" "$rel is named by process/KIT-MANIFEST and was removed from this project, so it is not a whole kit to upgrade from"
      teardown; return
    fi
    [ -f "$REAL_REPO_ROOT/$rel" ] || continue
    mkdir -p "$t/$(dirname "$rel")" && cp -p "$REAL_REPO_ROOT/$rel" "$t/$rel" && n=$((n+1))
  done <<KU_SAME_EOF
$(grep -v '^#' "$man" | awk '{print $2}')
KU_SAME_EOF
  cp "$man" "$t/process/KIT-MANIFEST"
  [ "$n" -gt 0 ] || _fixture_die "case_kit_upgrade_from_the_built_kit_is_a_no_op: the manifest named no file present in this kit."
  git init -q "$t" && git -C "$t" config user.email t@sandbox.invalid && git -C "$t" config user.name T \
    && git -C "$t" config commit.gpgsign false && git -C "$t" config core.hooksPath /dev/null \
    && git -C "$t" add -A -f && git -C "$t" commit -qm same >/dev/null 2>&1 \
    || _fixture_die "case_kit_upgrade_from_the_built_kit_is_a_no_op: could not commit the copy."
  rc=0; out="$( cd "$e" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/recs" "$REAL_SCRIPTS/kit-upgrade.sh" --into "$t" 2>&1 )" || rc=$?
  [ "$rc" = 0 ] || cf "exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$t/$KU_CHECKLIST_REL" ] || cf "a checklist was written for an upgrade to the same kit: $(tr '\n' '|' < "$t/$KU_CHECKLIST_REL" | cut -c1-300)"
  [ ! -e "$t/.kit-upgrade" ] || cf "files were staged for an upgrade to the same kit: $(find "$t/.kit-upgrade" -type f | tr '\n' ' ' | cut -c1-300)"
  [ -z "$(git -C "$t" status --porcelain)" ] || cf "the tree changed: $(git -C "$t" status --porcelain | tr '\n' '|' | cut -c1-300)"
  finish "$L ($n file(s) from process/KIT-MANIFEST)"
  teardown
}

# =============================================================================
# CASE — WHICH ABSENT MEMBER IS "REMOVED ON PURPOSE" IS READ FROM THE MANIFEST'S DISPOSITION COLUMN.
#
# A project that finished day one may remove a DELETE-IF-UNUSED member; the declaration leaves with
# the file, and process/KIT-MANIFEST (<sha256>  <path>  <class>  <disposition>) is what survives.
# _member_removed_in <root> <path> is true only for a row whose fourth column is DELETE-IF-UNUSED
# while the path is absent from <root>. Rows are known-correct answers on a fabricated root; the
# expectation is typed here because deriving it from the manifest under test would agree with a
# broken reader. A three-column manifest (a tree last upgraded before the column) excuses nothing.
# =============================================================================
case_member_removed_reads_the_manifest_disposition() {
  cf_reset
  make_sandbox
  local L="_member_removed reads the manifest's disposition column: a DELETE-IF-UNUSED row whose file is gone is removed on purpose; a KEEP row, a present file, a row with no fourth column and an unlisted path are not; an unadopted tree excuses nothing; and a project that keeps modules/ and removed its optional scripts does not stop the run"
  local r="$SB_TMP/fab" h; h="$(printf '%064d' 0)"
  mkdir -p "$r/process" "$r/scripts"
  : > "$r/scripts/present-optional.sh"
  {
    printf '%s  %s  %s  %s\n' "$h" consumers/README.md KIT DELETE-IF-UNUSED
    printf '%s  %s  %s  %s\n' "$h" process/MANUAL.md KIT -
    printf '%s  %s  %s  %s\n' "$h" scripts/present-optional.sh KIT DELETE-IF-UNUSED
    printf '%s  %s  %s\n' "$h" scripts/old-shape.sh KIT
  } > "$r/process/KIT-MANIFEST"
  _member_removed_in "$r" consumers/README.md || cf "a DELETE-IF-UNUSED row whose file is absent was not read as removed"
  _member_removed_in "$r" process/MANUAL.md && cf "a KEEP row whose file is absent was excused: an accidental deletion would pass"
  _member_removed_in "$r" scripts/present-optional.sh && cf "a DELETE-IF-UNUSED member that is PRESENT was read as removed"
  _member_removed_in "$r" scripts/old-shape.sh && cf "a row with no fourth column was excused, though nothing says it was optional"
  _member_removed_in "$r" scripts/not-in-the-manifest.sh && cf "a path the manifest does not name was excused"
  _member_removed_in "$r" consumers/ci/workflow.yml || cf "a file under a removed directory whose README.md is a DELETE-IF-UNUSED row was not read as removed with it"
  _member_removed_in "$r" process/deeper/file.md && cf "a file under a removed directory whose README.md is NOT optional was excused"
  mkdir -p "$r/scripts/kept-dir"
  printf '%s  %s  KIT  DELETE-IF-UNUSED\n' "$h" scripts/kept-dir/README.md >> "$r/process/KIT-MANIFEST"
  _member_removed_in "$r" scripts/kept-dir/sibling.sh && cf "a file missing from a directory that is still PRESENT was excused though its README.md is optional"
  # The two options no row marks: a module's pack, by the catalogue, and what serves the Refactorer, by the role's own row.
  local s=.claude/skills/refactor-audit/SKILL.md
  printf '%s  %s  KIT  -\n' "$h" packs/amod.kitpack "$h" packs/selftest.kitpack "$h" "$s" "$h" .claude/skills/start/SKILL.md >> "$r/process/KIT-MANIFEST"
  printf '| `amod` | A module. | git |\n' > "$r/process/MODULES.md"
  _member_removed_in "$r" packs/amod.kitpack || cf "the deleted pack of a module the catalogue lists was not read as removed"
  _member_removed_in "$r" packs/selftest.kitpack && cf "a deleted pack that holds no module was excused"
  printf '%s  %s  KIT  DELETE-IF-UNUSED\n' "$h" .claude/roles/refactorer.md >> "$r/process/KIT-MANIFEST"
  _member_removed_in "$r" "$s" || cf "a skill that serves the Refactorer alone was not read as removed with the role"
  _member_removed_in "$r" .claude/skills/start/SKILL.md && cf "a missing skill that does not serve the Refactorer was excused"
  mkdir -p "$r/.claude/roles"; : > "$r/.claude/roles/refactorer.md"
  _member_removed_in "$r" "$s" && cf "a missing skill of the Refactorer was excused in a tree that keeps the role"
  # Whole-function control: the lived gate. The same rows, once with kit-init's stamp receipt and once without.
  local real_root="$REAL_REPO_ROOT" real_scripts="$REAL_SCRIPTS"
  REAL_REPO_ROOT="$r"; REAL_SCRIPTS="$r/scripts"
  _member_removed consumers/README.md && cf "an unadopted tree excused a missing DELETE-IF-UNUSED member: its absence is a defect there"
  printf '%s\n' "$KIT_STAMP_MARK" > "$r/scripts/config.sh"
  _member_removed consumers/README.md || cf "an adopted tree (kit-init's stamp receipt present) did not excuse a removed DELETE-IF-UNUSED member"
  _member_removed process/MANUAL.md && cf "an adopted tree excused a missing KEEP file"
  # A project that keeps modules/ and removed its optional scripts: a sandbox, which copies scripts/ alone, has nothing to discharge, and that is no
  # broken fixture. With an optional script still in the project, finding none in the sandbox is one.
  mkdir -p "$r/modules"; : > "$r/modules/README.md"; printf '%s  %s  KIT  DELETE-IF-UNUSED\n' "$h" modules/README.md >> "$r/process/KIT-MANIFEST"
  rm -rf "$SB_WORK/scripts"; ( _cb_g_discharge_delete_if_unused ) >/dev/null 2>&1 && cf "a sandbox that lost an optional script the project keeps passed for one with nothing to discharge"
  rm -f "$r/scripts/present-optional.sh"; rmdir "$r/scripts/kept-dir"
  ( _cb_g_discharge_delete_if_unused ) >/dev/null 2>&1 || cf "a project that keeps modules/ and removed its optional scripts stops the self-test as a broken fixture"
  REAL_REPO_ROOT="$real_root"; REAL_SCRIPTS="$real_scripts"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE NO-OP UPGRADE CASE SKIPS A REMOVED OPTIONAL MEMBER, AND ONLY THAT.
#
# case_kit_upgrade_from_the_built_kit_is_a_no_op copies every path the manifest names and upgrades
# from the copy, so a tree missing a manifest-named file is not a whole kit. For a project that
# removed a DELETE-IF-UNUSED member that is N/A, not a FAIL it cannot clear. Run here on copies of
# this tree, in a subshell so their verdicts reach no tally: (1) adopted, nothing removed: PASS;
# (2) adopted, an optional member removed: N/A naming it; (3) NOT adopted, that member removed: FAIL,
# because the absence is a defect there; (4) adopted, a KEEP file removed: FAIL. The optional member is
# derived from the manifest, because a member that moves into a pack loses its row: the directory of the first
# DELETE-IF-UNUSED README.md whose directory holds other rows (removing it removes rows that are not themselves
# optional, which the guard must excuse with it), else the first DELETE-IF-UNUSED file.
# =============================================================================
_noop_verdict_on_copy() {  # <label> <adopted: yes|no> [<path to remove>…] -> the nested case's output
  local c="$SB_TMP/copy-$1" adopted="$2" p; shift 2
  mkdir -p "$c"
  ( cd "$REAL_REPO_ROOT" && tar --exclude=.git -cf - . ) | ( cd "$c" && tar -xf - ) || _fixture_die "_noop_verdict_on_copy: could not copy the tree."
  for p in "$@"; do rm -rf "${c:?}/$p"; done
  if [ "$adopted" = yes ]; then
    # Stamp the receipt only where the tree does not already carry it, so a lived tree is not marked twice.
    grep -q "^$KIT_STAMP_MARK" "$c/scripts/config.sh" 2>/dev/null || printf '%s\n' "$KIT_STAMP_MARK" >> "$c/scripts/config.sh"
  else
    # Strip both signals _tree_has_lived reads (the stamp receipt, filled gates): a tree not adopted.
    # (grep -v, not sed: the receipt text holds a '/', which ends a sed address.)
    { grep -v "^$KIT_STAMP_MARK" "$c/scripts/config.sh" > "$c/scripts/config.sh.new" || true; } && mv "$c/scripts/config.sh.new" "$c/scripts/config.sh"
    _neu_array "$c/scripts/verify.sh" GATES
  fi
  ( REAL_REPO_ROOT="$c"; REAL_SCRIPTS="$c/scripts"; case_kit_upgrade_from_the_built_kit_is_a_no_op ) 2>&1
}

case_kit_upgrade_no_op_skips_only_a_removed_optional_member() {
  cf_reset
  make_sandbox
  local L="the no-op upgrade case is N/A on an adopted tree that removed a DELETE-IF-UNUSED member, PASSes with it present, and FAILs on an unadopted tree missing it or an adopted tree missing a KEEP file"
  _ku_subject_or_fail "$L" || return
  # The all-present control needs a tree that holds every optional member; one already removed is N/A.
  local rel
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -e "$REAL_REPO_ROOT/$rel" ] || { skp_lived "$L" "$rel is a DELETE-IF-UNUSED member this project removed, so the control with every member present has no subject"; teardown; return; }
  done <<MR_ROWS_EOF
$(awk -F'  ' '!/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED" { print $2 }' "$REAL_REPO_ROOT/process/KIT-MANIFEST")
MR_ROWS_EOF
  # An add-on whose directory this project deleted leaves its manifest rows behind, so the control is no more whole there.
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -e "$REAL_REPO_ROOT/${rel%/*}" ] || { skp_lived "$L" "$rel is the manifest of an add-on this project removed, so the control with every member present has no subject"; teardown; return; }
  done <<MR_MOD_EOF
$(awk -F'  ' '!/^#/ && $2 ~ /\/module\.manifest$/ { print $2 }' "$REAL_REPO_ROOT/process/KIT-MANIFEST")
MR_MOD_EOF
  local opt
  opt="$(awk -F'  ' '!/^#/ { n++; path[n] = $2; if (NF >= 4 && $4 == "DELETE-IF-UNUSED" && $2 ~ /\/README\.md$/) diu[n] = 1 }
    END { for (i = 1; i <= n; i++) if (diu[i]) { d = substr(path[i], 1, length(path[i]) - 10)
            for (j = 1; j <= n; j++) if (j != i && index(path[j], d "/") == 1) { print d; exit } } }' "$REAL_REPO_ROOT/process/KIT-MANIFEST")"
  [ -n "$opt" ] || opt="$(_first_delete_if_unused_member)"
  [ -n "$opt" ] || _fixture_die "case_kit_upgrade_no_op_skips_only_a_removed_optional_member: process/KIT-MANIFEST marks no file DELETE-IF-UNUSED, so this case has no member to remove."
  [ -e "$REAL_REPO_ROOT/$opt" ] || _fixture_die "case_kit_upgrade_no_op_skips_only_a_removed_optional_member: $opt, the member this case removes, is not in this tree."
  [ -f "$REAL_REPO_ROOT/process/MANUAL.md" ] || _fixture_die "case_kit_upgrade_no_op_skips_only_a_removed_optional_member: process/MANUAL.md is the KEEP file this case removes, and it is absent."
  local out
  out="$(_noop_verdict_on_copy present yes)"
  printf '%s' "$out" | grep 'PASS' >/dev/null || cf "(control) adopted, nothing removed: not a PASS: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  out="$(_noop_verdict_on_copy removed yes "$opt")"
  local named="$opt"; [ -d "$REAL_REPO_ROOT/$opt" ] && named="$opt/README.md"
  printf '%s' "$out" | grep 'N/A' | grep -F "$named" >/dev/null \
    || cf "adopted, $opt removed: not N/A naming $named: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep 'FAIL' >/dev/null && cf "adopted, $opt removed: FAILed, a red the adopter cannot clear: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  out="$(_noop_verdict_on_copy unadopted no "$opt")"
  printf '%s' "$out" | grep 'FAIL' >/dev/null || cf "(control) NOT adopted, $opt removed: not a FAIL: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  out="$(_noop_verdict_on_copy keep yes process/MANUAL.md)"
  printf '%s' "$out" | grep 'FAIL' >/dev/null || cf "(control) adopted, process/MANUAL.md (KEEP) removed: not a FAIL, so the guard excuses an accidental deletion: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A GRADUATED PROJECT'S AGENTS.md NEVER COMES BACK AS THE STUB, AND THE MOVE IS ONE ITEM.
#
# The pre-graduation-aware shape: AGENTS.md was the kit-owned pointer, held byte-for-byte, beside
# the project's own adapter at CLAUDE.md (no scaffolding mark — it is not scaffolding). The new
# kit's AGENTS.md carries the mark again (it is now the stub). The upgrade must never write that
# stub over the target's AGENTS.md, must leave CLAUDE.md untouched, must not install any stub
# content into either file, and the checklist must carry exactly one item that moves the adapter
# (`git mv -f CLAUDE.md AGENTS.md`) and never an item that says to "delete" CLAUDE.md.
# =============================================================================
case_kit_upgrade_blocks_the_stub_over_a_graduated_agents_md() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh never writes the new kit's AGENTS.md stub over a project that has graduated past scaffolding there, and its checklist carries one item moving the CLAUDE.md adapter onto AGENTS.md rather than an item to delete it"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_scaffold_pair 0.1.0 0.2.0
  local cl="$KU_T/$KU_CHECKLIST_REL"

  # Simulate graduation: the project's own AGENTS.md is the OLD kit-owned pointer (no mark — it
  # travelled unedited, but it is not scaffolding in this pre-migration shape), and its adapter
  # lives at CLAUDE.md, also with no mark. The BLOCKED test is the sentinel alone, so the manifest
  # hash is irrelevant to it; leave the old manifest as _ku_scaffold_pair built it.
  printf '# AGENTS.md\n\nFor any agent that is not Claude Code: read CLAUDE.md.\n' > "$KU_T/AGENTS.md"
  printf '# CLAUDE.md\n\nThis project'"'"'s own law. Trunk: main. Role set: PM, Dev, QA.\n' > "$KU_T/CLAUDE.md"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "pre-migration AGENTS.md + CLAUDE.md adapter" >/dev/null 2>&1

  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"

  grep -qxF "$KIT_SCAFFOLD_MARK" "$KU_T/AGENTS.md" 2>/dev/null \
    && cf "AGENTS.md was replaced with the new kit's stub (carries the scaffolding mark): $(cat "$KU_T/AGENTS.md" | tr '\n' '|')"
  [ "$(cat "$KU_T/AGENTS.md")" = "$(git -C "$KU_T" show HEAD:AGENTS.md)" ] \
    || cf "AGENTS.md was changed at all: $(cat "$KU_T/AGENTS.md" | tr '\n' '|')"
  grep -qxF 'This project'"'"'s own law. Trunk: main. Role set: PM, Dev, QA.' "$KU_T/CLAUDE.md" 2>/dev/null \
    || cf "CLAUDE.md, the adapter, was touched: $(cat "$KU_T/CLAUDE.md" 2>/dev/null | tr '\n' '|')"

  if [ ! -f "$cl" ]; then
    cf "no $KU_CHECKLIST_REL was written"
  else
    grep -F 'git mv -f CLAUDE.md AGENTS.md' "$cl" | grep '^- \[ \] ' >/dev/null \
      || cf "no unmarked checklist item carries the move instruction 'git mv -f CLAUDE.md AGENTS.md': $(tr '\n' '|' < "$cl" | cut -c1-500)"
    grep -F 'CLAUDE.md' "$cl" | grep -Fi 'delete' >/dev/null \
      && cf "a checklist item still tells the adopter to delete CLAUDE.md: $(grep -F 'CLAUDE.md' "$cl" | tr '\n' '|')"
    [ "$(grep -cF 'AGENTS.md' "$cl")" -le 2 ] \
      || cf "AGENTS.md is named in more than the one migration item (plus a possible stamping line): $(grep -F 'AGENTS.md' "$cl" | tr '\n' '|')"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE TEMPLATE BEHIND A PROJECT'S OWN AGENTS.md OR README.md CHANGED: THE CHECKLIST PRINTS THE COMMAND THAT SHOWS IT.
#
# The upgrade replaces the template and keeps the project's file, so nothing else says what changed. Each printed command is RUN, on
# the staged tree and again once the upgrade is committed, at the root and from a subfolder, and must print the old line and the new one.
#   (a) the stub changed too: the words stand on the "kept, not replaced: AGENTS.md" item, once;
#   (b) README.md, whose stub the new kit does not carry: an item of its own;
#   (c) a template this project edited is a merge item, so the command compares with the staged copy;
#   (d) controls: a template only this project changed, one new in this version, and a file that is still the stub get no command.
# =============================================================================
case_kit_upgrade_prints_the_command_that_shows_what_a_template_behind_a_projects_file_changed() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh's checklist prints, for a project's own AGENTS.md or README.md whose shipped template changed, a command that shows the change before the upgrade is committed and after, and prints none where there is no change to show"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local A=process/templates/AGENTS-adapter.template.md R=process/templates/README.template.md cl row when cmd out
  _kt_pair() {   # <the old and new AGENTS.md template line> <the README's: old, or - for none> <new> — KU_T graduated, with files of its own
    _ku_scaffold_pair 0.1.0 0.2.0
    mkdir -p "$KU_OLD/process/templates" "$KU_NEW/process/templates"
    printf 'ladder: %s\n' "$1" > "$KU_OLD/$A"; printf 'ladder: %s\n' "$2" > "$KU_NEW/$A"
    [ "$3" = - ] || printf 'front: %s\n' "$3" > "$KU_OLD/$R"
    printf 'front: %s\n' "$4" > "$KU_NEW/$R"
    _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
    rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
    printf '# AGENTS.md\n\nOur own law.\n' > "$KU_T/AGENTS.md"; printf '# Our app\n' > "$KU_T/README.md"
    [ -z "${5:-}" ] || printf '%s\n' "$5" >> "$KU_T/$A"
    [ -z "${6:-}" ] || cp "$KU_OLD/AGENTS.md" "$KU_T/AGENTS.md"
    git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "our own files" >/dev/null 2>&1
    cl="$KU_T/$KU_CHECKLIST_REL"
    _ku_run up --into "$KU_T"
    [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  }
  _kt_shows() {   # <row> <item pattern> <old line> <new line> — one unmarked item; its command prints both lines, staged and committed
    [ "$(grep -c "^- \[ \] .*$2" "$cl")" = 1 ] || { cf "$1 want one item matching '$2': $(grep -F "$2" "$cl" | tr '\n' '|' | cut -c1-500)"; return; }
    cmd="$(grep "^- \[ \] .*$2" "$cl" | sed -n 's/.*changed in this version: `\([^`]*\)`.*/\1/p')"
    [ -n "$cmd" ] || { cf "$1 the item prints no command: $(grep "$2" "$cl" | cut -c1-400)"; return; }
    for when in staged committed; do
      [ "$when" = staged ] || { git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the upgrade" >/dev/null 2>&1; }
      out="$( cd "$KU_T" && bash -c "$cmd" 2>&1 )"
      case "$out" in *"-$3"*"+$4"*) ;; *) cf "$1 $when: \`$cmd\` does not show '$3' becoming '$4': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
      # From a subfolder: the git form shows the same; the form that reads the staged copy cannot, so its item says where to run it.
      case "$cmd" in
        *'| diff '*) grep "^- \[ \] .*$2" "$cl" | grep -F 'at the project root, until --finish removes the staged copy' >/dev/null \
             || cf "$1 the item does not say where, and until when, \`$cmd\` works" ;;
        *) out="$( cd "$KU_T/process" && bash -c "$cmd" 2>&1 )"
           case "$out" in *"-$3"*"+$4"*) ;; *) cf "$1 $when, from a subfolder: \`$cmd\` does not show '$3' becoming '$4': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac ;;
      esac
    done
  }
  _kt_pair old-home new-home one two
  _kt_shows "(a)" 'kept, not replaced: AGENTS\.md ' 'ladder: old-home' 'ladder: new-home'
  [ "$(grep -c 'AGENTS-adapter' "$cl")" = 1 ] || cf "(a) the template is named in more than one line of the checklist"
  _kt_shows "(b)" 'your own README\.md, which no upgrade writes' 'front: one' 'front: two'
  [ "$(cat "$KU_T/AGENTS.md")" = "$(printf '# AGENTS.md\n\nOur own law.')" ] || cf "(a) the project's AGENTS.md was written"

  _kt_pair old-home new-home - two 'a line of ours'
  grep -F "merge $A" "$cl" >/dev/null || _control_did_not_run "make the edited template a merge item"
  _kt_shows "(c)" 'kept, not replaced: AGENTS\.md ' 'ladder: old-home' 'ladder: new-home'
  ! grep -F 'your own README.md' "$cl" >/dev/null || cf "(d) a template new in this version got an item, though there is nothing to compare: $(grep -F 'your own README.md' "$cl" | cut -c1-300)"

  _kt_pair same same one one 'a line of ours'
  grep -F 'kept, not replaced: AGENTS.md' "$cl" >/dev/null || _control_did_not_run "keep AGENTS.md"
  ! grep -F 'changed in this version' "$cl" >/dev/null || cf "(d) an unchanged template got a command: $(grep -F 'changed in this version' "$cl" | cut -c1-300)"
  _kt_pair old-home new-home one one '' stub
  ! grep -F 'changed in this version' "$cl" >/dev/null || cf "(d) a project whose AGENTS.md is still the stub got a command: $(grep -F 'changed in this version' "$cl" | cut -c1-300)"
  unset -f _kt_pair _kt_shows
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A DAY-ONE TREE THAT NEVER GRADUATED STILL GETS THE STUB REPLACED AS TODAY.
#
# The mechanism in the case above must not over-block: a target whose AGENTS.md still carries the
# scaffolding mark (day one is not finished) is replaced by the new kit's stub exactly as every
# REPLACE-class file the adopter never touched is, because the old and new copies are both
# scaffolding and the adopter made no law yet to protect.
# =============================================================================
case_kit_upgrade_still_replaces_an_ungraduated_stub() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh still replaces AGENTS.md when the project's own copy is still the unedited scaffolding stub (day one not finished) — the migration guard only blocks a GRADUATED copy"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_scaffold_pair 0.1.0 0.2.0
  # _ku_scaffold_pair already leaves KU_T's AGENTS.md as the OLD kit's stub, untouched by the
  # adopter (_ku_target's own edits are to b.txt/d.txt/sub, never AGENTS.md).

  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  grep -qxF "$KIT_SCAFFOLD_MARK" "$KU_T/AGENTS.md" 2>/dev/null \
    || cf "AGENTS.md was NOT replaced by the new kit's stub, though the project's own copy was still scaffolding: $(cat "$KU_T/AGENTS.md" 2>/dev/null | tr '\n' '|')"
  cmp -s "$KU_T/AGENTS.md" "$KU_NEW/AGENTS.md" \
    || cf "AGENTS.md does not match the new kit's copy byte for byte"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UPGRADE WRITES NO FILE THROUGH A SYMBOLIC LINK.
#
# In the project, a.txt (as the old kit shipped it) is a link to a file outside the tree, e.txt (new
# upstream) a link to a file that does not exist yet, and sub/ a link to a directory outside the tree
# holding f.txt as the old kit shipped it (g.txt is new upstream there). A write to any of them would land
# outside the project, so each is a merge item that names the link, with the new copy staged, and the
# files outside are untouched. (control) The same files, plain, are replaced and added.
# =============================================================================
case_kit_upgrade_writes_no_file_through_a_symbolic_link() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh writes no kit file through a symbolic link, at the path or at a directory above it: each such path is a merge item naming the link, its new copy staged, and what the link points at is untouched; the same paths, plain, are replaced and added as before"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local o="$SB_TMP/outside" cl="$KU_T/$KU_CHECKLIST_REL" p want link
  mkdir -p "$o/sub"; printf 'a1\n' > "$o/a.txt"; printf 'f1\n' > "$o/sub/f.txt"
  rm -f "$KU_T/a.txt"; ln -s "$o/a.txt" "$KU_T/a.txt"
  ln -s "$o/e.txt" "$KU_T/e.txt"
  ln -s "$o/sub" "$KU_T/sub"
  { git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "links"; } >/dev/null 2>&1 || _fixture_die "case_kit_upgrade_writes_no_file_through_a_symbolic_link: the links were not committed"

  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  [ "$(cat "$o/a.txt")" = a1 ] || cf "(a.txt) the file the link points at was written: $(cat "$o/a.txt")"
  [ ! -e "$o/e.txt" ] || cf "(e.txt) a file was made where the dangling link points: $(cat "$o/e.txt")"
  [ "$(cat "$o/sub/f.txt")" = f1 ] || cf "(sub/f.txt) the file under the linked directory was written: $(cat "$o/sub/f.txt")"
  [ ! -e "$o/sub/g.txt" ] || cf "(sub/g.txt) a new file was made in the linked directory"
  for p in a.txt e.txt sub; do [ -L "$KU_T/$p" ] || cf "($p) is no longer a symbolic link"; done
  # <path>@<what the item must say>@<the staged copy's text>
  while IFS='@' read -r p link want; do
    [ -n "$p" ] || continue
    grep -F -- "merge $p — " "$cl" 2>/dev/null | grep '^- \[ \] ' | grep -F -- "$link is a symbolic link here" >/dev/null \
      || cf "($p) no unmarked merge item names '$link' as a symbolic link: $(grep -F -- "$p" "$cl" 2>/dev/null | tr '\n' '|')"
    [ "$(cat "$KU_T/.kit-upgrade/files/$p.kit-new" 2>/dev/null)" = "$want" ] || cf "($p) the new copy is not staged at .kit-upgrade/files/$p.kit-new"
  done <<'LINK_ROWS'
a.txt@a.txt@a2
e.txt@e.txt@e1
sub/f.txt@sub/@f2
sub/g.txt@sub/@g1
LINK_ROWS

  # (control) the same paths, plain.
  _ku_pair 0.1.0 0.2.0
  mkdir -p "$KU_T/sub"; printf 'f1\n' > "$KU_T/sub/f.txt"
  { git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "sub back"; } >/dev/null 2>&1 || _fixture_die "case_kit_upgrade_writes_no_file_through_a_symbolic_link: (control) sub/ was not committed"
  _ku_run plain --into "$KU_T"
  [ "$(_ku_rc plain)" = 0 ] || cf "(control) the upgrade exited $(_ku_rc plain), want 0: $(_ku_out plain)"
  for p in a.txt:a2 e.txt:e1 sub/f.txt:f2 sub/g.txt:g1; do
    [ "$(cat "$KU_T/${p%%:*}" 2>/dev/null)" = "${p#*:}" ] || cf "(control) ${p%%:*}, plain, is not the new kit's: $(cat "$KU_T/${p%%:*}" 2>/dev/null)"
  done
  grep -F 'symbolic link' "$KU_T/$KU_CHECKLIST_REL" >/dev/null 2>&1 && cf "(control) the checklist names a symbolic link where there is none"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE STAGING DIRECTORY IS NEVER A LINK THE UPGRADE WRITES THROUGH.
#
# `.kit-upgrade` in the project is a committed symbolic link to a directory outside it. The run stages its copies of the new
# kit's version, manifest, notes and scripts/lib there, so each would land outside the project: it is refused before any file
# is written, naming the link and the way on, and the directory outside stays empty. The same for a link inside a real
# staging directory, and for --finish over one. An UNTRACKED link is what a first run looks at before it removes a killed
# run's leftover: the refusal comes first, the link stays and the file behind it survives; the same for an untracked link inside
# an untracked leftover. (control) The same project with a plain directory stages as before.
# =============================================================================
case_kit_upgrade_refuses_a_staging_directory_that_is_a_symbolic_link() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh refuses a .kit-upgrade that is a symbolic link before it writes any file, with the refusal's record and a Next, and nothing lands where the link points; the same project with a directory there stages"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local o="$SB_TMP/outside-stage"
  mkdir -p "$o"
  ln -s "$o" "$KU_T/.kit-upgrade" 2>/dev/null || { skp "$L" "this filesystem takes no symbolic link"; teardown; return; }
  { git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "staging link"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the link was not committed"
  KU_RECDIR="$KU_T/.progress-records"
  _ku_run link --into "$KU_T"
  [ "$(_ku_rc link)" != 0 ] || cf "the upgrade exited 0 over a linked staging directory: $(_ku_out link)"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-staging-link)" -eq 1 ] || cf "no single refusal=upgrade-staging-link record: $(_ku_out link)"
  grep -F 'Next:' "$SB_TMP/link.out" >/dev/null || cf "the refusal has no Next line: $(_ku_out link)"
  [ -z "$(ls -A "$o")" ] || cf "files landed where the link points: $(ls -A "$o" | tr '\n' ' ')"
  [ -L "$KU_T/.kit-upgrade" ] || cf "the link was removed"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "a checklist was written though the run refused"
  # (inside) a real staging directory holding a committed link: refused, nothing outside.
  _ku_pair 0.1.0 0.2.0
  rm -rf "${o:?}"; mkdir -p "$o" "$KU_T/.kit-upgrade"
  ln -s "$o" "$KU_T/.kit-upgrade/lib"
  { git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "link inside staging"; } >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the inner link was not committed"
  _ku_run inner --into "$KU_T"
  [ "$(_ku_rc inner)" != 0 ] || cf "(inside) the upgrade exited 0 over a link inside the staging directory: $(_ku_out inner)"
  [ -z "$(ls -A "$o")" ] || cf "(inside) files landed where the inner link points: $(ls -A "$o" | tr '\n' ' ')"
  # (finish) a staged upgrade whose staging directory then holds a link: --finish refuses and stamps nothing.
  _ku_judge_stage fl; printf 'x\n' > "$KU_T/DONE-MARKER"
  rm -rf "$KU_T/.kit-upgrade/lib"; ln -s "$o" "$KU_T/.kit-upgrade/lib"
  { git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "marker and a link in staging"; } >/dev/null 2>&1
  _ku_run fl-fin --finish --into "$KU_T"
  [ "$(_ku_rc fl-fin)" != 0 ] || cf "(finish) --finish exited 0 over a link inside the staging directory: $(_ku_out fl-fin)"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-staging-link)" -ge 1 ] || cf "(finish) no refusal=upgrade-staging-link record: $(_ku_out fl-fin)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "(finish) the refused --finish stamped the version"
  # (untracked) the same link, never committed, with a file behind it: refused before anything is removed.
  _ku_pair 0.1.0 0.2.0
  rm -rf "${o:?}"; mkdir -p "$o"; printf 'mine\n' > "$o/keep.txt"
  ln -s "$o" "$KU_T/.kit-upgrade"
  _ku_run untracked --into "$KU_T"
  [ "$(_ku_rc untracked)" != 0 ] || cf "(untracked) the upgrade exited 0 over an untracked linked staging directory: $(_ku_out untracked)"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-staging-link)" -eq 1 ] || cf "(untracked) no single refusal=upgrade-staging-link record: $(_ku_out untracked)"
  grep -F 'Next:' "$SB_TMP/untracked.out" >/dev/null || cf "(untracked) the refusal has no Next line: $(_ku_out untracked)"
  [ -L "$KU_T/.kit-upgrade" ] || cf "(untracked) the link was removed or replaced"
  { [ "$(ls -A "$o")" = keep.txt ] && [ "$(cat "$o/keep.txt")" = mine ]; } || cf "(untracked) what the link points to changed: $(ls -A "$o" | tr '\n' ' ')"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "(untracked) a checklist was written though the run refused"
  # (untracked-inner) an untracked leftover directory holding a link: refused, not removed.
  _ku_pair 0.1.0 0.2.0
  mkdir -p "$KU_T/.kit-upgrade"; ln -s "$o" "$KU_T/.kit-upgrade/lib"
  _ku_run untracked-in --into "$KU_T"
  [ "$(_ku_rc untracked-in)" != 0 ] || cf "(untracked-inner) the upgrade exited 0 over a link inside an untracked leftover: $(_ku_out untracked-in)"
  grep -F 'upgrade-staging-link' "$SB_TMP/untracked-in.out" >/dev/null || [ "$(_ku_recs "$KU_T/.progress-records" upgrade-staging-link)" -ge 1 ] || cf "(untracked-inner) not refused as upgrade-staging-link: $(_ku_out untracked-in)"
  [ -L "$KU_T/.kit-upgrade/lib" ] || cf "(untracked-inner) the link was removed"
  [ "$(cat "$o/keep.txt")" = mine ] || cf "(untracked-inner) the file behind the link changed"
  # (control) a directory there.
  _ku_pair 0.1.0 0.2.0
  _ku_run plain --into "$KU_T"
  [ "$(_ku_rc plain)" = 0 ] || cf "(control) the upgrade exited $(_ku_rc plain): $(_ku_out plain)"
  [ -f "$KU_T/.kit-upgrade/KIT-VERSION" ] || cf "(control) the run staged no KIT-VERSION"
  KU_RECDIR=""
  finish "$L"
  teardown
}

# =============================================================================
# CASE — "REMOVED UPSTREAM" NEVER SAYS "DELETE IT" ABOUT A FILE THE PROJECT ITSELF CHANGED.
#
# c.txt is dropped by the new kit. One target has it unchanged from the old release (today's
# wording: delete it, or keep it as this project's own, applies); another has edited it (the
# file is the project's own now — keep it, or delete it if nothing uses it — and "delete it" never
# appears unqualified).
# =============================================================================
case_kit_upgrade_removed_upstream_reflects_a_local_edit() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh's removed-upstream checklist item says a changed file is the project's own now, and reserves plain 'delete it' for a copy that was never edited"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }

  # (a) c.txt left exactly as the old release shipped it.
  _ku_pair 0.1.0 0.2.0
  local cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run a --into "$KU_T"
  [ "$(_ku_rc a)" = 0 ] || cf "(a) exited $(_ku_rc a): $(_ku_out a)"
  grep -F 'removed upstream: c.txt' "$cl" | grep -Fi 'delete it, or keep it as this project' >/dev/null \
    || cf "(a) an unedited removed file does not carry today's wording: $(grep -F c.txt "$cl" | tr '\n' '|')"

  # (b) c.txt edited by the adopter before the upgrade runs.
  _ku_pair 0.1.0 0.2.0
  cl="$KU_T/$KU_CHECKLIST_REL"
  printf 'c1 mine\n' > "$KU_T/c.txt"
  git -C "$KU_T" commit -qam "edit c.txt too" >/dev/null 2>&1
  _ku_run b --into "$KU_T"
  [ "$(_ku_rc b)" = 0 ] || cf "(b) exited $(_ku_rc b): $(_ku_out b)"
  local line; line="$(grep -F 'removed upstream: c.txt' "$cl")"
  if [ -z "$line" ]; then
    cf "(b) no removed-upstream item for c.txt: $(tr '\n' '|' < "$cl" | cut -c1-300)"
  else
    printf '%s' "$line" | grep -Fi 'this project'"'"'s own now' >/dev/null \
      || cf "(b) an EDITED removed file is not told it is the project's own now: $line"
    printf '%s' "$line" | grep -Eiq '^\- \[ \] removed upstream: c\.txt — [^—]*delete it, or keep it as this project' \
      && cf "(b) an edited removed file still carries today's unqualified wording: $line"
  fi
  finish "$L"
  teardown
}

# _ku_card <column> <id> <branch|n/a> <forks line, or empty> <qa|noqa|tmpl|tbd> [test] — one open card in the target,
# moved the way the roles move it: minted in todo/, its branch cut from the trunk with a code commit
# on it, then moved to in_progress/ and on to <column> on the trunk. The QA table's one test row
# names the branch's own code file, which the gate reads at the branch tip; a sixth argument also
# puts a file under tests/ on the branch. `tmpl` carries the shipped template's own unfilled QA Verdict
# section (KU_TMPL names the template); `tbd` a table whose one verdict is filled and whose pointer is not.
# _ku_slice <column> <slice id> <title line> <AC bullet> — a slice of ROTA-009 under progress/subtasks/ROTA-009/<column>/, with no branch.
_ku_slice() {
  local d="$KU_T/progress/subtasks/ROTA-009/$1"
  mkdir -p "$d"
  printf -- '---\nid: %s\nparent: ROTA-009\n%s\nbranch: n/a\n---\n\n# %s\n\n## Acceptance Criteria\n\n%s\n' "$2" "$3" "$2" "$4" > "$d/$2-slice.md"
}
_ku_card() {
  local col="$1" id="$2" br="$3" forks="$4" qa="$5" tst="${6:-}" f="$KU_T/progress" slug="$2-card"
  mkdir -p "$f/todo" "$f/in_progress" "$f/dev_complete" "$f/blocked"
  {
    printf -- '---\nid: %s\ntype: feature\ntitle: card %s\nbranch: %s\n' "$id" "$id" "$br"
    [ -z "$forks" ] || printf '%s\n' "$forks"
    printf -- '---\n\n# %s\n\n## Acceptance Criteria\n\n- [ ] AC1 — the card behaves.\n' "$id"
    if [ "$qa" = qa ]; then
      printf '\n## QA Verdict\n\n| AC id | verdict | evidence kind | evidence pointer |\n|---|---|---|---|\n'
      printf '| AC1 | PASS | test | src/%s.txt:1 "behaves %s" |\n| shadow-check | — | — | assertions removed: none |\n' "$id" "$id"
    fi
    if [ "$qa" = tbd ]; then
      printf '\n## QA Verdict\n\n| AC id | verdict | evidence kind | evidence pointer |\n|---|---|---|---|\n'
      printf '| AC1 | PASS | test | tbd |\n| shadow-check | — | — | assertions removed: none |\n'
    fi
    if [ "$qa" = tmpl ]; then
      printf '\n'; awk '/^## QA Verdict[[:space:]]*$/ { f = 1 } f && /^## / && !/^## QA Verdict/ { exit } f' "$KU_TMPL"
    fi
    printf '\n## Activity\n\n- 2026-01-01 [PM] Minted.\n'
  } > "$f/todo/$slug.md"
  # The creators head every minted card with a comment, so line 1 is never the frontmatter's `---`;
  # the fixture takes the head from the shipped function, not from a retyped copy.
  ( . "$REAL_SCRIPTS/lib/card-head.sh" && kit_rehead_card "$f/todo/$slug.md" ) >/dev/null 2>&1 \
    || _fixture_die "_ku_card: could not head $id as the creators do"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "mint $id" >/dev/null 2>&1
  if [ "$br" != n/a ]; then
    git -C "$KU_T" checkout -q -b "$br" main >/dev/null 2>&1
    mkdir -p "$KU_T/src"; printf 'behaves %s\n' "$id" > "$KU_T/src/$id.txt"
    [ -z "$tst" ] || { mkdir -p "$KU_T/tests"; printf 'test\n' > "$KU_T/tests/$id.t"; }
    git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "code for $id" >/dev/null 2>&1
    git -C "$KU_T" checkout -q main >/dev/null 2>&1
  fi
  git -C "$KU_T" mv "progress/todo/$slug.md" "progress/in_progress/$slug.md" >/dev/null 2>&1
  git -C "$KU_T" commit -qm "$id to in_progress" >/dev/null 2>&1
  if [ "$col" != in_progress ]; then
    git -C "$KU_T" mv "progress/in_progress/$slug.md" "progress/$col/$slug.md" >/dev/null 2>&1
    git -C "$KU_T" commit -qm "$id to $col" >/dev/null 2>&1
  fi
}

# _ku_cards_pair — an adopted 0.1.0 tree on `main` with four open cards, and a 0.2.0 kit that
# carries the real landing checks. The cards: ROTA-001 at dev_complete with a QA table and no
# forks: field; ROTA-002 blocked with no forks: field; ROTA-003 in_progress with forks: none;
# ROTA-004 in_progress with no branch; ROTA-005 at dev_complete with no QA Verdict table (no verdict
# to judge yet, so the re-check skips it); ROTA-006
# at dev_complete whose branch touches a declared test path and has no Ablation section. Every card
# is headed as the creators head it. A seventh file, in_progress/notes.md, has no frontmatter.
_ku_cards_base() {
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  rm -rf "$KU_OLD" "$KU_NEW" "$KU_T" "$KU_ELSE"
  mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old
  _ku_kit "$KU_NEW" 0.2.0 new
  mkdir -p "$KU_OLD/scripts" && cp "$REAL_SCRIPTS/check-board.sh" "$KU_OLD/scripts/" && _ku_manifest "$KU_OLD"
  cp "$REAL_SCRIPTS/check-board.sh" "$KU_NEW/scripts/"; cp "$REAL_SCRIPTS/lib/"*.sh "$KU_NEW/scripts/lib/"
  _ku_manifest "$KU_NEW"
  _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  git -C "$KU_T" branch -M main >/dev/null 2>&1
  mkdir -p "$KU_T/scripts" && printf 'TEST_GLOBS=(\n  "tests/*"\n)\n' > "$KU_T/scripts/config.sh"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "declare TEST_GLOBS" >/dev/null 2>&1
}
_ku_cards_pair() {
  _ku_cards_base
  _ku_card dev_complete ROTA-001 feat/one '' qa
  _ku_card blocked ROTA-002 feat/two '' noqa
  _ku_card in_progress ROTA-003 feat/three 'forks: none' noqa
  _ku_card in_progress ROTA-004 n/a 'forks: none' noqa
  _ku_card dev_complete ROTA-005 feat/five 'forks: none' noqa
  _ku_card dev_complete ROTA-006 feat/six 'forks: none' qa test
  printf 'scratch notes, no frontmatter\n' > "$KU_T/progress/in_progress/notes.md"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "a file with no frontmatter in in_progress" >/dev/null 2>&1
}

# =============================================================================
# CASE — THE NEW KIT'S LANDING CHECKS RUN OVER THE OPEN CARDS, AT STAGING AND AT --finish.
#
# An adopted tree on the old kit holds in-flight cards one of the new kit's landing checks would
# refuse (no forks: field), one of them blocked. Staging writes one checklist item per such card
# naming the rule and leaves no refusal record of its own; a card with no branch gets an item
# saying the checks did not run; a clean card gets none. --finish refuses, with a record, until
# the cards are fixed, then stamps.
# =============================================================================
case_kit_upgrade_checks_open_cards_against_the_new_kit() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh runs the new kit's landing checks over open cards: staging lists each refused card by rule (a blocked one too) and each unchecked one, and --finish refuses until none would be refused"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_cards_pair
  local cl="$KU_T/$KU_CHECKLIST_REL" recs="$KU_T/.progress-records" n
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'open card ROTA-001 (dev_complete)' "$cl" | grep -F 'forks-missing' >/dev/null \
    || cf "no item names ROTA-001 and forks-missing: $(grep -F ROTA "$cl" | tr '\n' '|')"
  grep -F 'open card ROTA-002 (blocked)' "$cl" | grep -F 'forks-missing' >/dev/null \
    || cf "a blocked card was not checked: $(grep -F ROTA "$cl" | tr '\n' '|')"
  grep -F 'open card ROTA-005 (dev_complete)' "$cl" | grep -F 'would refuse' >/dev/null \
    && cf "a dev_complete card with no QA Verdict table (no verdict to judge) got a refusal item: $(grep -F ROTA-005 "$cl")"
  grep -F 'open card ROTA-006 (dev_complete)' "$cl" | grep -F 'ablation-missing' >/dev/null \
    || cf "no item names ROTA-006 and ablation-missing: $(grep -F ROTA-006 "$cl")"
  grep -F 'ROTA-003' "$cl" | grep -F 'would refuse' >/dev/null && cf "a card whose forks: is declared got a refusal item: $(grep -F ROTA-003 "$cl")"
  grep -F 'open card ROTA-004' "$cl" | grep -F 'did not run' >/dev/null \
    || cf "a card with no branch is not listed as unchecked: $(grep -F ROTA-004 "$cl")"
  grep -F 'open card ROTA-004' "$cl" | grep -F 'its card names no branch' | grep -F 'nothing to check by hand: mark this' >/dev/null \
    || cf "a card with no branch does not say there is no branch and nothing to check: $(grep -F ROTA-004 "$cl")"
  ! grep -F 'open card ROTA-004' "$cl" | grep -F 'check it by hand before' >/dev/null || cf "a card with no branch is still told to check it by hand: $(grep -F ROTA-004 "$cl")"
  grep -F 'open cards and in-flight slices: 7 read, 3 ' "$SB_TMP/up.out" >/dev/null \
    || cf "the summary does not say seven cards were read and three refused (every card is headed by a comment): $(grep -F 'open cards' "$SB_TMP/up.out")"
  grep -F 'open card notes (in_progress)' "$cl" | grep -F 'did not run' >/dev/null \
    || cf "a file in an open column with no frontmatter was skipped silently instead of listed as unchecked: $(grep -F notes "$cl" | tr '\n' '|')"
  n="$(_ku_recs "$recs" forks-missing)"
  [ "${n:-0}" -eq 0 ] || cf "a probe left $n refusal=forks-missing record(s) in the target"
  [ -f "$KU_T/.kit-upgrade/lib/qa-gate.sh.kit-new" ] || cf "the new kit's qa-gate.sh is not staged under .kit-upgrade/lib/"

  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark the upgrade" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish stamped with cards the new checks refuse"
  [ "$(_ku_recs "$recs" upgrade-open-card-refused)" -eq 1 ] || cf "no refusal=upgrade-open-card-refused record: $(_ku_out fin1)"
  grep -F 'ROTA-001' "$SB_TMP/fin1.out" >/dev/null || cf "the refusal does not name ROTA-001: $(_ku_out fin1)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "a refused --finish stamped the version"
  [ -f "$cl" ] || cf "a refused --finish removed the checklist"

  # The cards are fixed as their owners would fix them: --finish then stamps.
  local c
  for c in "$KU_T"/progress/dev_complete/ROTA-001-card.md "$KU_T"/progress/blocked/ROTA-002-card.md; do
    sed -i.bak 's/^branch: \(.*\)$/branch: \1\nforks: none/' "$c" && rm -f "$c.bak"
  done
  printf '\n## QA Verdict\n\n| AC id | verdict | evidence kind | evidence pointer |\n|---|---|---|---|\n' >> "$KU_T/progress/dev_complete/ROTA-005-card.md"
  printf '| AC1 | PASS | test | src/ROTA-005.txt:1 "behaves ROTA-005" |\n| shadow-check | — | — | assertions removed: none |\n' >> "$KU_T/progress/dev_complete/ROTA-005-card.md"
  printf '\n## Ablation\n\nBroken: the test file\nRed line: it failed\n' >> "$KU_T/progress/dev_complete/ROTA-006-card.md"
  git -C "$KU_T" commit -qam "declare forks, fill the QA Verdict and the Ablation" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish with the cards fixed exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "--finish did not stamp 0.2.0"
  finish "$L"
  teardown
}

# =============================================================================
# CASE - THE UPGRADE'S OPEN-CARD PROBE READS A CARD'S MUTANT FILES FOR THEIR FORMAT AND NEVER EXECUTES MUTANT_CMD.
# The new kit's static mutant check is one of the landing checks the probe runs over each open card, so a mutant file the new kit would refuse is listed at staging, by its rule
# id. It is the static part only: a probe that ran the adopter's declared command while upgrading would run their whole test suite on every upgrade (DESIGN section 4.6).
#   (a) a dev_complete card whose mutant file says `Expect: ?` is listed with mutant-unusable, in a project that declares MUTANT_CMD (a command that leaves a marker when run);
#   (b) the marker is not there, so nothing executed it.
# =============================================================================
case_kit_upgrade_probe_reads_mutant_files_and_never_executes_mutant_cmd() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh lists an open card whose mutant file the new kit would refuse (mutant-unusable) and never runs the project's MUTANT_CMD"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_cards_base
  _ku_card dev_complete ROTA-007 feat/seven 'forks: none' qa
  local d="$KU_T/dev/evidence/ROTA-007/mutants" cl="$KU_T/$KU_CHECKLIST_REL"
  mkdir -p "$d"
  printf 'CODE_GLOBS=(\n  "src/*"\n)\nTEST_GLOBS=(\n  "tests/*"\n)\nMUTANT_CMD='"'"'touch "%s"'"'"'\n' "$SB_TMP/ku-ran" > "$KU_T/scripts/config.sh"
  printf 'AC: AC1\nBoundary: the boundary\nExpect: ?\n\ndiff --git a/src/ROTA-007.txt b/src/ROTA-007.txt\n--- a/src/ROTA-007.txt\n+++ b/src/ROTA-007.txt\n@@ -1 +1 @@\n-behaves ROTA-007\n+broken ROTA-007\n' > "$d/AC1-01.patch"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "declare the lever and add a malformed mutant" >/dev/null 2>&1
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'open card ROTA-007 (dev_complete)' "$cl" | grep -F 'mutant-unusable' >/dev/null \
    || cf "(a) no item names ROTA-007 and mutant-unusable: $(grep -F ROTA-007 "$cl" | tr '\n' '|' | cut -c1-400)"
  [ ! -e "$SB_TMP/ku-ran" ] || cf "(b) the upgrade ran MUTANT_CMD"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE OPEN-CARD CHECKS FIND THE TRUNK THROUGH THE REMOTE NAME EVERY KIT SCRIPT READS.
#
# .env.example says KWT_REMOTE is the one remote name the kit's scripts honour. The upgrade's open-card checks read the
# trunk from the project: with a project whose trunk is `develop` and whose publication remote is `upstream` (no `origin`,
# no main, no master), they find it only through KWT_REMOTE. Unset, the cards are listed as not checked and the note names
# the remote it looked for; set, the same cards are judged. Both runs are over the same fixture.
# =============================================================================
case_kit_upgrade_finds_the_trunk_through_the_remote_the_scripts_honour() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh finds the project's trunk through KWT_REMOTE: a project with only an 'upstream' remote has its open cards judged when it is set, and listed as not checked (the note naming the remote it looked for) when it is not"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local run cl
  for run in unset set; do
    _ku_cards_pair
    cl="$KU_T/$KU_CHECKLIST_REL"
    git -C "$KU_T" branch -m main develop >/dev/null 2>&1
    git -C "$KU_T" update-ref refs/remotes/upstream/develop develop
    git -C "$KU_T" symbolic-ref refs/remotes/upstream/HEAD refs/remotes/upstream/develop
    if [ "$run" = set ]; then
      ( export KWT_REMOTE=upstream; _ku_run "$run" --into "$KU_T" )
    else
      ( unset KWT_REMOTE; _ku_run "$run" --into "$KU_T" )
    fi
    [ "$(_ku_rc "$run")" = 0 ] || cf "($run) staging exited $(_ku_rc "$run"): $(_ku_out "$run")"
    if [ "$run" = set ]; then
      grep -F 'open card ROTA-001 (dev_complete)' "$cl" | grep -F 'forks-missing' >/dev/null \
        || cf "(set) KWT_REMOTE=upstream, yet ROTA-001 was not judged: $(grep -F ROTA-001 "$cl" | tr '\n' '|')"
    else
      grep -F 'open card ROTA-001' "$cl" | grep -F 'no trunk branch (origin/HEAD' >/dev/null \
        || cf "(unset) a project with no origin, main or master did not list ROTA-001 as not checked, naming origin/HEAD: $(grep -F ROTA-001 "$cl" | tr '\n' '|')"
      grep -F 'forks-missing' "$cl" >/dev/null && cf "(unset) a card was judged although no trunk resolved"
    fi
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN UPGRADE THAT WRITES SCRIPTS UNDER A CARD IN FLIGHT SAYS SO.
#
# The contract defers a script change under a leg that is mid-card. The run does not refuse (staging in a worktree makes
# the write harmless), so it says it where the person reads: one note when a card is in in_progress/ or dev_complete/
# and the run wrote files under scripts/, and none when the only cards are in todo/.
# =============================================================================
case_kit_upgrade_says_when_it_writes_scripts_under_a_card_in_flight() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh prints a note when a card is in in_progress/ or dev_complete/ and the run wrote files under scripts/, and prints none with only a todo/ card"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_cards_pair
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "(flight) staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'note:' "$SB_TMP/up.out" | grep -F 'in flight' | grep -F 'UPGRADE-SEAT.md' >/dev/null \
    || cf "(flight) no note says scripts were written under cards in flight: $(grep -F 'file(s) under scripts/' "$SB_TMP/up.out" | tr '\n' '|')"
  grep -E 'note: [0-9]+ card' "$SB_TMP/up.out" | grep -F 'wrote 0 file' >/dev/null && cf "(flight) the note counts no script written"
  _ku_cards_base
  _ku_todo_card ROTA-010
  _ku_run up2 --into "$KU_T"
  [ "$(_ku_rc up2)" = 0 ] || cf "(todo) staging exited $(_ku_rc up2): $(_ku_out up2)"
  grep -F 'in flight' "$SB_TMP/up2.out" >/dev/null && cf "(todo) a note about cards in flight was printed with only a todo/ card"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-upgrade.sh --dry-run PRINTS THE PLAN AND WRITES NOTHING, AND REFUSES WHAT THE FIRST RUN WOULD REFUSE.
#
# An adopter who wants to know what an upgrade will do could not ask. --dry-run classifies every path as the first run
# does and prints the plan; the project is byte-identical afterwards (no file, no staging directory, no checklist, no
# record of a refusal), and a first run after it does what the plan said. A tree with uncommitted changes where the
# first run would write is refused the same way, naming the same paths, and still writes nothing.
# =============================================================================
case_kit_upgrade_dry_run_prints_the_plan_and_writes_nothing() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --dry-run prints the plan (the files it would replace, add and ask a merge for) and leaves the project byte-identical, refuses an uncommitted tree as the first run does and writes no record of that refusal, and does not combine with --finish; the first run after it does what the plan said"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local before after rc
  _ku_snap() { _sha_tree "$1" -path ./.git -prune -o; ( cd "$1" && git status --porcelain --untracked-files=all; git rev-parse HEAD ); }
  before="$(_ku_snap "$KU_T")"
  _ku_run dry --dry-run --into "$KU_T"
  [ "$(_ku_rc dry)" = 0 ] || cf "(plan) --dry-run exited $(_ku_rc dry): $(_ku_out dry)"
  after="$(_ku_snap "$KU_T")"
  [ "$before" = "$after" ] || cf "(plan) the project changed under --dry-run: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | head -4 | tr '\n' '|')"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] && [ ! -e "$KU_T/.kit-upgrade" ] || cf "(plan) --dry-run left a checklist or a staging directory"
  grep -F 'NOTHING WAS WRITTEN' "$SB_TMP/dry.out" >/dev/null || cf "(plan) the plan does not say nothing was written: $(_ku_out dry)"
  grep -F 'a.txt' "$SB_TMP/dry.out" >/dev/null || cf "(plan) a file the first run replaces (a.txt) is not named: $(_ku_out dry)"
  grep -F 'b.txt — this project changed it' "$SB_TMP/dry.out" >/dev/null || cf "(plan) a file the first run asks a merge for (b.txt, which the project changed) is not named: $(_ku_out dry)"
  grep -F 'scripts/kit-upgrade.sh --into' "$SB_TMP/dry.out" >/dev/null || cf "(plan) the plan does not say how to run the upgrade for real"
  # (refuse) the first run's refusal, with no record in the project
  chmod +x "$KU_T/a.txt"   # same bytes as shipped, so the first run would write it, and git shows it modified
  before="$(_ku_snap "$KU_T")"
  _ku_run dryd --dry-run --into "$KU_T"; rc="$(_ku_rc dryd)"
  [ "$rc" = 1 ] || cf "(refuse) an uncommitted file the upgrade would write exited $rc, not 1: $(_ku_out dryd)"
  grep -F 'a.txt' "$SB_TMP/dryd.out" | grep -F 'uncommitted' >/dev/null || grep -F 'uncommitted changes under paths' "$SB_TMP/dryd.out" >/dev/null || cf "(refuse) the refusal does not name the uncommitted change: $(_ku_out dryd)"
  after="$(_ku_snap "$KU_T")"
  [ "$before" = "$after" ] || cf "(refuse) the refused --dry-run changed the project (a refusal record is the usual culprit): $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | head -4 | tr '\n' '|')"
  chmod -x "$KU_T/a.txt"
  # (finish) not combinable
  KU_RECDIR="$SB_TMP/dry-recs" _ku_run dryf --dry-run --finish --into "$KU_T"
  [ -z "$(cat "$SB_TMP/dry-recs"/*.tsv 2>/dev/null)" ] || cf "(finish) the refused --dry-run --finish wrote a progress record: $(cat "$SB_TMP/dry-recs"/*.tsv | cut -c1-200)"
  [ "$(_ku_rc dryf)" = 2 ] || cf "(finish) --dry-run with --finish exited $(_ku_rc dryf), not 2: $(_ku_out dryf)"
  # (after) the first run after the preview does what the plan said
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "(after) the first run after a dry run exited $(_ku_rc up): $(_ku_out up)"
  [ "$(cat "$KU_T/a.txt")" = a2 ] || cf "(after) a.txt, which the plan said would be replaced, reads '$(cat "$KU_T/a.txt")'"
  grep -F 'merge b.txt' "$KU_T/$KU_CHECKLIST_REL" >/dev/null || cf "(after) the checklist has no merge item for b.txt, which the plan named"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --finish REFUSES A MERGE ITEM MARKED DONE WHEN THE FILE STILL HOLDS WHAT IT HELD AT STAGING.
#
# A merge item marked `- [x]` says the merge was done. Marked with nothing merged, --finish stamped the version and the new
# merge base, the kit's change was never offered again, and a later run read "nothing changed since this version". The first
# run records each merge target's sha256 beside the staged copies; --finish refuses a `[x]` item whose target still holds it
# (or is still absent), naming the file and the way out: merge the staged copy, or mark the item `- [k]` (kept as it is, on
# purpose). A kept item is accepted and listed in the archive; a merged file is accepted; the deleted add-on's directory item
# (no single file) is not judged.
# =============================================================================
case_kit_upgrade_finish_refuses_a_merge_item_marked_done_with_the_file_unmerged() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish refuses (upgrade-merge-unchanged, naming the file and the [k] mark) a merge item marked [x] whose file is byte-identical to what it was when the upgrade was staged, accepts the same item once the file is merged or the item is marked [k], and lists the kept item in the archive"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the first run exited $(_ku_rc up): $(_ku_out up)"
  local cl="$KU_T/$KU_CHECKLIST_REL" recs="$KU_T/.progress-records" n arch
  [ -f "$KU_T/.kit-upgrade/merge-shas" ] || cf "(stage) no record of the merge targets' sha256 was staged"
  grep -E '^- \[ \] merge b.txt ' "$cl" >/dev/null || _fixture_die "${FUNCNAME[0]}: the premise failed: no merge item for b.txt"
  # (refuse) every item [x], b.txt untouched
  sed 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "mark everything done, merge nothing" >/dev/null 2>&1
  _ku_run f1 --finish --into "$KU_T"
  [ "$(_ku_rc f1)" = 1 ] || cf "(refuse) --finish with merge items marked done and nothing merged exited $(_ku_rc f1), not 1: $(_ku_out f1)"
  grep -F 'b.txt (new copy: .kit-upgrade/files/b.txt.kit-new)' "$SB_TMP/f1.out" >/dev/null || cf "(refuse) the refusal does not name b.txt and its staged copy's path: $(_ku_out f1)"
  grep -F -- '- [k]' "$cl" | grep -v '^- ' >/dev/null || cf "(header) the checklist's header does not name the [k] mark"
  grep -F '[k]' "$SB_TMP/f1.out" >/dev/null || cf "(refuse) the refusal does not name the [k] mark: $(_ku_out f1)"
  n="$(_ku_recs "$recs" upgrade-merge-unchanged)"
  [ "${n:-0}" -eq 1 ] || cf "(refuse) $n record(s) carrying refusal=upgrade-merge-unchanged, want 1"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "(refuse) a refused --finish stamped the version"
  # (mark) --finish counts any mark but a space as done, so each such mark is judged: [X], and one nobody documents
  local m
  for m in X y -; do
    sed -e "s/^- \[[^]]\] merge b.txt /- [$m] merge b.txt /" -e '/ merge b.txt /b' -e 's/^- \[x\] merge /- [k] merge /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
    grep -F -- "- [$m] merge b.txt " "$cl" >/dev/null || _fixture_die "${FUNCNAME[0]}: the premise failed: b.txt's item did not take the mark [$m]"
    git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "mark b.txt [$m], merge nothing" >/dev/null 2>&1
    _ku_run fm --finish --into "$KU_T"
    [ "$(_ku_rc fm)" = 1 ] && grep -F 'b.txt (new copy: ' "$SB_TMP/fm.out" >/dev/null || cf "(mark) --finish with b.txt marked [$m] and unmerged exited $(_ku_rc fm) without refusing it: $(_ku_out fm)"
    [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || { cf "(mark) the mark [$m] let --finish stamp the version"; break; }
  done
  sed -e 's/^- \[[^]]\] merge b.txt /- [x] merge b.txt /' -e 's/^- \[k\] merge /- [x] merge /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  # (merge) merge b.txt by hand; the other merge items are kept on purpose
  printf 'b1 mine\nb2 theirs\n' > "$KU_T/b.txt"
  sed -e '/^- \[x\] merge b.txt /b' -e 's/^- \[x\] merge /- [k] merge /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "merge b.txt, keep the rest" >/dev/null 2>&1
  _ku_run f2 --finish --into "$KU_T"
  [ "$(_ku_rc f2)" = 0 ] || cf "(merge) --finish with b.txt merged and the others kept exited $(_ku_rc f2): $(_ku_out f2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "(merge) --finish did not stamp 0.2.0"
  arch="$(ls "$KU_T"/process/upgrades/*.md 2>/dev/null | sed -n '1p')"
  grep -F 'marked [k]' "$arch" | grep -F 'sub/f.txt' >/dev/null || cf "(kept) the archive does not list the kept item sub/f.txt: $(grep -F 'kept as' "$arch" | tr '\n' '|' | cut -c1-200)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REMOVED-UPSTREAM ITEM THE NOTES REQUIRE DELETED DOES NOT OFFER TO KEEP THE FILE.
#
# An Action required entry may carry a `Delete: <path> …` line (process/contracts/kit-upgrade.md § 7). The checklist item for
# a file the new kit no longer ships, when the entry names it (or a directory above it), says the release notes require it
# deleted and names the entry; it does not offer "keep it as this project's own", which the entry's Verify: line would refuse.
# A removed file no entry names keeps the old wording.
# =============================================================================
case_a_removed_upstream_item_the_notes_require_deleted_does_not_offer_to_keep() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh's removed-upstream item for a file an Action required entry lists under Delete: says the notes require it deleted (naming the entry) and offers no keep, and a removed file the notes do not name keeps the keep-or-delete wording"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  # two more files the new kit no longer ships: v.txt, which an entry with a Verify: names, and h.txt, which none does
  printf 'h1\n' > "$KU_OLD/h.txt"; printf 'v1\n' > "$KU_OLD/v.txt"; _ku_manifest "$KU_OLD"
  rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  # the new kit's notes: item 1 of 0.2.0 requires c.txt deleted and has no Verify:; item 2 requires v.txt deleted and has one
  awk '{ print } /^- \*\*Item two-one\.\*\*/ { print "  Delete: c.txt" } /Do the second thing\./ { print "  Delete: v.txt"; print "  Verify: [ ! -e v.txt ]" }' "$KU_NEW/process/KIT-RELEASE-NOTES.md" > "$SB_TMP/notes" && cp "$SB_TMP/notes" "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  [ "$(grep -c '^  Delete: ' "$KU_NEW/process/KIT-RELEASE-NOTES.md")" -eq 2 ] || _fixture_die "${FUNCNAME[0]}: the notes did not take both Delete: lines"
  _ku_manifest "$KU_NEW"
  _ku_run dry --dry-run --into "$KU_T"
  [ "$(_ku_rc dry)" = 0 ] || cf "(plan) --dry-run exited $(_ku_rc dry): $(_ku_out dry)"
  grep -E '^ +c\.txt ' "$SB_TMP/dry.out" | grep -F 'require it deleted' | grep -F '[0.2.0] item 1' >/dev/null || cf "(plan) the dry run does not say the notes require c.txt deleted: $(_ku_out dry)"
  grep -E '^ +h\.txt$' "$SB_TMP/dry.out" >/dev/null || cf "(plan) the dry run does not list h.txt, which no entry names, bare: $(grep -F 'h.txt' "$SB_TMP/dry.out" | tr '\n' '|')"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the first run exited $(_ku_rc up): $(_ku_out up)"
  local cl="$KU_T/$KU_CHECKLIST_REL"
  grep -F 'removed upstream: c.txt' "$cl" | grep -F 'require it deleted' | grep -F '[0.2.0] item 1' >/dev/null || cf "the item for c.txt does not say the notes require it deleted, naming [0.2.0] item 1: $(grep -F 'c.txt' "$cl" | tr '\n' '|')"
  grep -F 'removed upstream: c.txt' "$cl" | grep -Fi 'keep' >/dev/null && cf "the item for c.txt, which the notes require deleted, still offers to keep it: $(grep -F 'c.txt' "$cl")"
  grep -F 'removed upstream: c.txt' "$cl" | grep -F 'Verify:' >/dev/null && cf "the item for c.txt speaks of a Verify: line its entry does not have: $(grep -F 'c.txt' "$cl")"
  grep -F 'removed upstream: v.txt' "$cl" | grep -F '[0.2.0] item 2' | grep -F 'its Verify: line fails while it stays' >/dev/null || cf "the item for v.txt, whose entry has a Verify:, does not say that line fails while it stays: $(grep -F 'v.txt' "$cl" | tr '\n' '|')"
  grep -F 'removed upstream: h.txt' "$cl" | grep -F "delete it, or keep it as this project's own" >/dev/null || cf "the item for h.txt, which no entry names, lost the keep-or-delete wording: $(grep -F 'h.txt' "$cl" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE FILES OF AN ADD-ON THE PROJECT DELETED COME UP AS ONE MERGE ITEM FOR ITS DIRECTORY.
#
# process/MODULES.md lets a project delete modules/<name>/ and keep its manifest rows. A kit that then changes (or adds) files
# there used to give one merge item for each. The project's manifest holds the directory's module.manifest row, so the files of
# a directory that is gone and has one are one item: how many files, and where their new copies are staged (each is still
# staged, so nothing is lost). A removed file that is no add-on's keeps its own item, and so does a file of an add-on whose
# directory is present.
# =============================================================================
case_kit_upgrade_gives_one_item_for_the_files_of_a_deleted_add_on_directory() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh gives one merge item for the directory of an add-on the project deleted, naming how many files and where the copies are staged, still stages each, and keeps one item each for a removed file that is no add-on's and a file of an add-on whose directory is present"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  rm -rf "$KU_OLD" "$KU_NEW" "$KU_T" "$KU_ELSE"; mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old; _ku_kit "$KU_NEW" 0.2.0 new
  local d v
  for d in "$KU_OLD" "$KU_NEW"; do
    mkdir -p "$d/modules/gone/sub" "$d/modules/kept"
    printf 'name: gone\n' > "$d/modules/gone/module.manifest"; printf 'name: kept\n' > "$d/modules/kept/module.manifest"
    v=1; [ "$d" = "$KU_NEW" ] && v=2
    printf 'a%s\n' "$v" > "$d/modules/gone/a.txt"; printf 'b%s\n' "$v" > "$d/modules/gone/sub/b.txt"; printf 'k%s\n' "$v" > "$d/modules/kept/k.txt"
    printf 'r%s\n' "$v" > "$d/lone.txt"
  done
  printf 'new\n' > "$KU_NEW/modules/gone/added.txt"
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  rm -rf "$KU_T/modules/gone" "$KU_T/lone.txt"; printf 'k1 mine\n' > "$KU_T/modules/kept/k.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the project deletes an add-on and a file" >/dev/null 2>&1
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  local cl="$KU_T/$KU_CHECKLIST_REL"
  [ "$(grep -c '^- \[ \] merge modules/gone/ ' "$cl")" -eq 1 ] || cf "no single item names modules/gone/: $(grep -F 'modules/gone' "$cl" | tr '\n' '|' | cut -c1-300)"
  grep -F 'merge modules/gone/ ' "$cl" | grep -F '3 file(s)' | grep -F '.kit-upgrade/files/modules/gone/' >/dev/null || cf "the directory's item does not say 3 files and where the copies are staged: $(grep -F 'merge modules/gone/ ' "$cl" | cut -c1-300)"
  grep -E '^- \[ \] merge modules/gone/[a-z]' "$cl" >/dev/null && cf "a file of the deleted add-on still has its own item: $(grep -E 'merge modules/gone/[a-z]' "$cl" | tr '\n' '|' | cut -c1-200)"
  [ -f "$KU_T/.kit-upgrade/files/modules/gone/a.txt.kit-new" ] && [ -f "$KU_T/.kit-upgrade/files/modules/gone/sub/b.txt.kit-new" ] && [ -f "$KU_T/.kit-upgrade/files/modules/gone/added.txt.kit-new" ] \
    || cf "a new copy of a file of the deleted add-on was not staged: $(find "$KU_T/.kit-upgrade/files" -type f | tr '\n' ' ' | cut -c1-300)"
  [ "$(sed -n 's/^  to merge \([0-9]*\) .*/\1/p' "$SB_TMP/up.out")" = "$(grep -c '^- \[ \] merge ' "$cl")" ] || cf "the summary's 'to merge' count is not the number of merge items on the checklist (the grouped directory counts once): $(grep -F 'to merge' "$SB_TMP/up.out") vs $(grep -c '^- \[ \] merge ' "$cl")"
  grep -F 'merge lone.txt' "$cl" | grep -F 'this project removed it' >/dev/null || cf "a removed file that is no add-on's lost its own item: $(grep -F lone "$cl" | tr '\n' '|')"
  grep -F 'merge modules/kept/k.txt' "$cl" >/dev/null || cf "a file of an add-on whose directory is present lost its own item: $(grep -F kept "$cl" | tr '\n' '|')"
  finish "$L"
  teardown
}

# _ku_todo_card <id> — a card minted and left in todo/: no branch, and no forks: line, which the new
# kit's landing would refuse if it were read.
_ku_todo_card() {
  mkdir -p "$KU_T/progress/todo"
  printf -- '---\nid: %s\ntype: feature\ntitle: card %s\nbranch: n/a\n---\n\n# %s\n\n## Acceptance Criteria\n\n- [ ] AC1 — the card behaves.\n' "$1" "$1" "$1" > "$KU_T/progress/todo/$1-card.md"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "mint $1" >/dev/null 2>&1
}

# =============================================================================
# CASE — THE RE-CHECK OF OPEN CARDS JUDGES ONLY A QA VERDICT TABLE THAT HAS BEGUN TO BE FILLED.
#
# Cards minted from the shipped template, one in each of in_progress/, blocked/ and dev_complete/,
# carry its unfilled QA Verdict table; another has no table; one dev_complete card's table has a verdict
# and no usable pointer; a card sits in todo/. Staging lists only the wrongly filled card as refused,
# counts the cards it did not judge and the todo/ card it did not read; --finish refuses for the wrongly
# filled card alone, and finishes once that table is fixed with the template cards untouched.
# =============================================================================
case_kit_upgrade_judges_only_a_qa_verdict_that_is_begun() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh skips an open card whose QA Verdict is still the template's, in any column, counts the skips and the todo/ cards it did not read, and still refuses a table with a verdict filled wrongly"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_TMPL="$REAL_REPO_ROOT/.claude/templates/ISSUE.template.md"
  [ -f "$KU_TMPL" ] || { skp "$L" "no .claude/templates/ISSUE.template.md to take the unfilled QA Verdict table from"; teardown; return; }
  _ku_cards_base
  _ku_card in_progress KUQ-001 feat/q1 'forks: none' tmpl
  _ku_card blocked KUQ-002 feat/q2 'forks: none' tmpl
  _ku_card dev_complete KUQ-003 feat/q3 'forks: none' tmpl
  _ku_card dev_complete KUQ-004 feat/q4 'forks: none' tbd
  _ku_card in_progress KUQ-005 feat/q5 'forks: none' noqa
  _ku_todo_card KUQ-006
  grep -F '<placeholder>' "$KU_T/progress/in_progress/KUQ-001-card.md" >/dev/null \
    || _fixture_die "case_kit_upgrade_judges_only_a_qa_verdict_that_is_begun: the card minted from the template carries no placeholder cell, so it is not the shipped unfilled table"
  local cl="$KU_T/$KU_CHECKLIST_REL" recs="$KU_T/.progress-records" id
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  for id in KUQ-001 KUQ-002 KUQ-003 KUQ-005; do
    grep -F "open card $id" "$cl" | grep -F 'would refuse' >/dev/null \
      && cf "$id has no verdict filled yet and got a refusal item: $(grep -F "$id" "$cl" | tr '\n' '|')"
  done
  grep -F 'open card KUQ-004 (dev_complete)' "$cl" | grep -F 'qa-verdict-evidence-missing' >/dev/null \
    || cf "the wrongly filled table was not refused: $(grep -F KUQ-004 "$cl" | tr '\n' '|')"
  grep -E "open card KUQ-004 .*would refuse.*\)\. Next: .*Then mark this$" "$cl" >/dev/null \
    || cf "the item does not carry the refusal's own Next: $(grep -F KUQ-004 "$cl" | tr '\n' '|')"
  grep -F 'open cards and in-flight slices: 5 read, 1 ' "$SB_TMP/up.out" >/dev/null \
    || cf "the summary does not say five cards were read and one refused: $(grep -F 'open cards' "$SB_TMP/up.out")"
  grep -F '4 open card(s) carry no verdict yet; each is judged at its own landing' "$SB_TMP/up.out" >/dev/null \
    || cf "the summary does not count the four cards with no verdict yet: $(tr '\n' '|' < "$SB_TMP/up.out" | cut -c1-600)"
  grep -F 'todo/ cards not read: 1' "$SB_TMP/up.out" >/dev/null \
    || cf "the summary does not count the todo/ card it left unread: $(tr '\n' '|' < "$SB_TMP/up.out" | cut -c1-600)"
  grep -F 'KUQ-006' "$cl" >/dev/null && cf "a todo/ card got a checklist item: $(grep -F KUQ-006 "$cl")"

  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark the upgrade" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish stamped with a wrongly filled QA Verdict table"
  [ "$(_ku_recs "$recs" upgrade-open-card-refused)" -eq 1 ] || cf "no refusal=upgrade-open-card-refused record: $(_ku_out fin1)"
  grep -F 'KUQ-004 (dev_complete)' "$SB_TMP/fin1.out" >/dev/null || cf "the refusal does not name KUQ-004: $(_ku_out fin1)"
  for id in KUQ-001 KUQ-002 KUQ-003 KUQ-005; do
    grep -F "$id" "$SB_TMP/fin1.out" >/dev/null && cf "--finish named $id, whose table has no verdict yet: $(_ku_out fin1)"
  done
  sed -i.bak 's/| tbd |/| src\/KUQ-004.txt:1 "behaves KUQ-004" |/' "$KU_T/progress/dev_complete/KUQ-004-card.md" && rm -f "$KU_T/progress/dev_complete/KUQ-004-card.md.bak"
  git -C "$KU_T" commit -qam "QA fills the pointer" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish with the one table fixed exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "--finish did not stamp 0.2.0"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN OPEN CARD WHOSE BRANCH DOES NOT CONTAIN THE TRUNK GETS AN ITEM SAYING SO.
#
# Two dev_complete cards, minted in order and moved the way the roles move them. The first card's branch
# was cut before the trunk moved on, so it carries the scripts and hooks the project had before the
# upgrade; its owner has brought the trunk into the second. Staging writes an item for the first alone,
# naming its branch and the two ways out (bring the trunk in, or review from a worktree); it does not
# touch the branch, and --finish stamps once the item is marked.
# =============================================================================
case_kit_upgrade_names_a_branch_that_predates_the_upgrade() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh writes an item naming an open card's branch that does not contain the trunk (bring the trunk in, or review from a worktree), writes none for a branch that does, and leaves the branch alone"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_TMPL="$REAL_REPO_ROOT/.claude/templates/ISSUE.template.md"
  [ -f "$KU_TMPL" ] || { skp "$L" "no .claude/templates/ISSUE.template.md to take the unfilled QA Verdict table from"; teardown; return; }
  _ku_cards_base
  _ku_card dev_complete KUQ-011 feat/q11 'forks: none' tmpl
  _ku_card dev_complete KUQ-012 feat/q12 'forks: none' tmpl
  git -C "$KU_T" checkout -q feat/q12 >/dev/null 2>&1 && git -C "$KU_T" merge -q --no-edit main >/dev/null 2>&1
  git -C "$KU_T" checkout -q main >/dev/null 2>&1
  local cl="$KU_T/$KU_CHECKLIST_REL" tip
  git -C "$KU_T" merge-base --is-ancestor main feat/q11 >/dev/null 2>&1 \
    && _fixture_die "case_kit_upgrade_names_a_branch_that_predates_the_upgrade: the first branch already contains the trunk, so it does not predate anything"
  tip="$(git -C "$KU_T" rev-parse feat/q11)"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'open card KUQ-011 (dev_complete)' "$cl" | grep -F 'feat/q11 does not contain the trunk' >/dev/null \
    || cf "no item names KUQ-011 and its branch as not containing the trunk: $(grep -F KUQ-011 "$cl" | tr '\n' '|')"
  grep -F 'open card KUQ-011' "$cl" | grep -F 'brings the trunk into it' | grep -F 'worktree' >/dev/null \
    || cf "KUQ-011's item does not name both ways out (bring the trunk in; review from a worktree): $(grep -F KUQ-011 "$cl" | tr '\n' '|')"
  grep -F 'KUQ-012' "$cl" >/dev/null && cf "a branch that contains the trunk got an item: $(grep -F KUQ-012 "$cl")"
  grep -F 'KUQ-011' "$cl" | grep -F 'would refuse' >/dev/null && cf "an unfilled-table card was refused beside its branch item: $(grep -F KUQ-011 "$cl")"
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark the upgrade" >/dev/null 2>&1
  _ku_run fin --finish --into "$KU_T"
  [ "$(_ku_rc fin)" = 0 ] || cf "--finish with the item marked exited $(_ku_rc fin): $(_ku_out fin)"
  [ "$(git -C "$KU_T" rev-parse feat/q11)" = "$tip" ] || cf "the upgrade moved the card's branch: it is the owner's act"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --finish KEEPS THE MARKED CHECKLIST, UNDER process/upgrades/.
#
# The record of what was done must survive any merge strategy, so --finish moves the committed,
# marked checklist to process/upgrades/<from>-to-<to>.md, byte for byte as the file's head, creating the directory;
# it refuses rather than overwrite an archive of the same name.
# =============================================================================
case_kit_upgrade_finish_archives_the_marked_checklist() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish moves the marked checklist to process/upgrades/<from>-to-<to>.md, byte for byte as its head, refuses to overwrite an archive of that name, and ends by naming that archive in the line asking for a newer handoff"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local cl="$KU_T/$KU_CHECKLIST_REL" arch="$KU_T/process/upgrades/0.1.0-to-0.2.0.md"
  _ku_run up --into "$KU_T"
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark" >/dev/null 2>&1
  cp "$cl" "$SB_TMP/marked"
  [ ! -d "$KU_T/process/upgrades" ] || cf "process/upgrades/ existed before --finish"
  mkdir -p "$KU_T/process/upgrades" && printf 'earlier\n' > "$arch"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "an archive in the way" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish overwrote an existing archive"
  [ "$(cat "$arch")" = earlier ] || cf "the existing archive was changed"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "a refused --finish stamped the version"
  git -C "$KU_T" rm -qf "process/upgrades/0.1.0-to-0.2.0.md" >/dev/null 2>&1; git -C "$KU_T" commit -qm "clear" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ -f "$arch" ] || cf "no archive at process/upgrades/0.1.0-to-0.2.0.md"
  grep -F -- 'newer one pointing at process/upgrades/0.1.0-to-0.2.0.md' "$SB_TMP/fin2.out" >/dev/null \
    && grep -F -- 'dev/handoffs/' "$SB_TMP/fin2.out" >/dev/null \
    || cf "--finish's output does not ask for a newer handoff pointing at the archive: $(_ku_out fin2)"
  head -c "$(wc -c < "$SB_TMP/marked")" "$arch" | cmp -s - "$SB_TMP/marked" || cf "the archive does not begin with the marked checklist, byte for byte"
  grep -F -- '- declared, unverified (no Verify: line): [0.2.0] item 1' "$arch" >/dev/null \
    || cf "an item with no Verify: is not recorded as declared, unverified: $(tail -8 "$arch" | tr '\n' '|')"
  [ ! -e "$cl" ] || cf "the checklist is still at its working location"
  [ ! -e "$KU_T/.kit-upgrade" ] || cf ".kit-upgrade/ is still there"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --finish RUNS EACH Action required VERIFY: COMMAND, FROM THE NEW KIT'S OWN NOTES.
#
# The new kit's notes give three entries: one whose Verify: command passes in the tree, one whose
# command fails until a file exists, one with no Verify: line. Staging copies the command into the
# entry's checklist item and stages the notes. The three items are marked, the checklist is
# committed, and the failing item's Verify: text in the checklist is edited to `true`: --finish
# still refuses (rule id upgrade-verify-failed, with a record), names the failing item only, and
# stamps nothing. Once the action is done, --finish stamps, and the archive says which items were
# verified and which were declared, unverified.
# =============================================================================
case_kit_upgrade_finish_runs_verify_commands() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish refuses a marked Action required item whose Verify: command fails (read from the staged new notes, not the checklist's text), and the archive records each item as verified or declared, unverified"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  {
    printf '# The process kit — release notes\n\n## [0.2.0] — 2026-01-02\n\n### Action required\n\n'
    printf -- '- **Passing item.** Keep marker.txt.\n  Verify: [ -f marker.txt ]\n\n'
    printf -- '- **Failing item.** Create done.txt.\n\n  Verify: [ -f done.txt ]\n\n'
    printf -- '- **Unverifiable item.** Judge it yourself.\n\n### Added\n\n- **Not an item.**\n'
  } > "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  _ku_manifest "$KU_NEW"
  printf 'here\n' > "$KU_T/marker.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local cl="$KU_T/$KU_CHECKLIST_REL" recs="$KU_T/.progress-records" arch="$KU_T/process/upgrades/0.1.0-to-0.2.0.md"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'item 1: Passing item' "$cl" | grep -F 'Verify: [ -f marker.txt ]' >/dev/null || cf "item 1 does not carry its Verify: command: $(grep -F 'item 1' "$cl")"
  grep -F 'item 2: Failing item' "$cl" | grep -F 'Verify: [ -f done.txt ]' >/dev/null || cf "item 2 does not carry its Verify: command: $(grep -F 'item 2' "$cl")"
  grep -F 'item 3: Unverifiable item' "$cl" | grep -F 'Verify:' >/dev/null && cf "an entry with no Verify: line got one: $(grep -F 'item 3' "$cl")"
  [ -f "$KU_T/.kit-upgrade/KIT-RELEASE-NOTES.md.kit-new" ] || cf "the new kit's notes are not staged"

  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  sed -i.bak 's/Verify: \[ -f done.txt \]/Verify: true/' "$cl" && rm -f "$cl.bak"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage, mark and tamper" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish stamped over a failing Verify: command (the checklist's own text was edited to true)"
  [ "$(_ku_recs "$recs" upgrade-verify-failed)" -eq 1 ] || cf "no refusal=upgrade-verify-failed record: $(_ku_out fin1)"
  grep -F 'item 2: Failing item' "$SB_TMP/fin1.out" >/dev/null || cf "the refusal does not name item 2: $(_ku_out fin1)"
  { grep -F 'bash +H' "$SB_TMP/fin1.out" && grep -F 'bash +H' "$cl"; } >/dev/null || cf "the refusal or the checklist does not say which shell a Verify: line is pasted into"
  grep -F 'Passing item' "$SB_TMP/fin1.out" >/dev/null && cf "the refusal names the passing item: $(_ku_out fin1)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "a refused --finish stamped the version"
  [ ! -e "$arch" ] || cf "a refused --finish wrote the archive"

  printf 'done\n' > "$KU_T/done.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "do the action" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish with the action done exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "--finish did not stamp 0.2.0"
  grep -F -- '- verified, exit 0: [0.2.0] item 1: Passing item' "$arch" >/dev/null || cf "the archive does not record item 1 as verified: $(tail -8 "$arch" | tr '\n' '|')"
  grep -F -- '- verified, exit 0: [0.2.0] item 2: Failing item' "$arch" >/dev/null || cf "the archive does not record item 2 as verified: $(tail -8 "$arch" | tr '\n' '|')"
  grep -F -- '- declared, unverified (no Verify: line): [0.2.0] item 3: Unverifiable item' "$arch" >/dev/null \
    || cf "the archive does not record item 3 as declared, unverified: $(tail -8 "$arch" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --finish JUDGES WITH THE NEW KIT'S FILES, NOT WITH FILES THE MARKER CAN EDIT.
#
# One new kit: item 1 carries `Verify: test -e DONE-MARKER`, item 2 carries none, and the marker is never
# made. Staged, marked and committed, --finish refuses (control). Each edit below must also be refused,
# stamping nothing: item 1 deleted from the checklist, renumbered, or its "Action required," words dropped;
# the staged notes given `Verify: true` (uncommitted, and committed), deleted, or stripped of the line.
# Untouched, a run that passes records the notes' sha256 in the archive. And a write that fails after the
# archive and KIT-VERSION are written leaves a tree the printed recovery, followed as told, finishes from.
# =============================================================================
_ku_judge_stage() {   # <tag> — a fresh pair, staged, marked, committed; sets KU_CL and KU_SN
  _ku_pair 0.1.0 0.2.0
  {
    printf '# The process kit — release notes\n\n## [0.2.0] — 2026-01-02\n\n### Action required\n\n'
    printf -- '- **Marked item.** Create DONE-MARKER.\n  Verify: test -e DONE-MARKER\n\n'
    printf -- '- **Plain item.** Judge it yourself.\n\n### Added\n\n- **Not an item.**\n'
  } > "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  _ku_manifest "$KU_NEW"
  KU_CL="$KU_T/$KU_CHECKLIST_REL"; KU_SN="$KU_T/.kit-upgrade/KIT-RELEASE-NOTES.md.kit-new"
  _ku_run "$1-up" --into "$KU_T"
  [ "$(_ku_rc "$1-up")" = 0 ] || cf "$1: staging exited $(_ku_rc "$1-up"): $(_ku_out "$1-up")"
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$KU_CL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_CL"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark" >/dev/null 2>&1
}
# _ku_judge_refused <tag> <rule> — --finish was refused with the rule, stamped nothing, wrote no archive.
_ku_judge_refused() {
  _ku_run "$1-fin" --finish --into "$KU_T"
  [ "$(_ku_rc "$1-fin")" != 0 ] || cf "$1: --finish exited 0 over the edit: $(_ku_out "$1-fin")"
  [ "$(_ku_recs "$KU_T/.progress-records" "$2")" -eq 1 ] || cf "$1: no single refusal=$2 record: $(_ku_out "$1-fin")"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "$1: a refused --finish stamped the version"
  [ ! -e "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" ] || cf "$1: a refused --finish wrote the archive"
}
# _ku_hook_live — the kit's own two commit hooks and their libraries, live in the target (their path outside the tree,
# with its own process/ROLES), and proven live by a refusal each: an untagged subject, and a tagged commit with no hat.
_ku_hook_live() {
  local hk="$SB_TMP/hooks"
  rm -rf "$hk"; mkdir -p "$hk/scripts/githooks" "$hk/process"
  cp "$REAL_SCRIPTS/githooks/commit-msg" "$REAL_SCRIPTS/githooks/pre-commit" "$hk/scripts/githooks/" 2>/dev/null
  cp -R "$REAL_SCRIPTS/lib" "$hk/scripts/lib"
  [ ! -f "$KU_T/process/ROLES" ] || cp "$KU_T/process/ROLES" "$hk/process/ROLES"
  chmod +x "$hk/scripts/githooks/commit-msg" "$hk/scripts/githooks/pre-commit"
  git -C "$KU_T" config core.hooksPath "$hk/scripts/githooks"
  env -u MSG_OK -u KIT_COMMIT_HAT git -C "$KU_T" commit -q --allow-empty -m "[PM] no hat declared" >/dev/null 2>&1 && cf "the commit guard is not live: a commit with no hat was made"
  env -u MSG_OK KIT_COMMIT_HAT=Dev git -C "$KU_T" commit -q --allow-empty -m "no role tag here" >/dev/null 2>&1 && cf "the hook is not live: an untagged subject was committed"
}
# _ku_printed_commit <tag> <role> <command> — the command a refusal printed declares <role> for its own commit and wears its
# tag, carries no escape, has the manual cited on the line above it, and runs as printed under both hooks with no hat file.
_ku_printed_commit() {
  case "$3" in *MSG_OK*) cf "$1: the printed command uses MSG_OK: $3" ;; esac
  case "$3" in *"KIT_COMMIT_HAT=$2 git -C "*"-m '[$2] "*) : ;; *) cf "$1: the printed command does not declare the hat $2 and wear its tag: $3" ;; esac
  PC_CMD="$3" awk '$0 == ENVIRON["PC_CMD"] && last ~ /process\/MANUAL\.md/ { f = 1 } { last = $0 } END { exit !f }' "$SB_TMP"/*.out || cf "$1: the line above the printed command does not cite the manual: $3"
  local pc; pc="$( env -u MSG_OK -u KIT_COMMIT_HAT bash -c "$3" 2>&1 )" || cf "$1: the printed command failed under the commit hooks: $(printf '%s' "$pc" | tr '\n' '|' | cut -c1-300)"
}
case_kit_upgrade_finish_judges_with_the_new_kits_files() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish refuses a checklist that lost, renumbered or re-worded an Action required item, and staged notes that were edited, deleted or stripped of their Verify: line, records the notes' sha256 in the archive, and leaves a failed write in a state the printed recovery finishes from"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_judge_stage u0
  _ku_run u0-fin --finish --into "$KU_T"
  [ "$(_ku_rc u0-fin)" != 0 ] || cf "u0: the control finished though DONE-MARKER is absent"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-verify-failed)" -eq 1 ] || cf "u0: the control is not refused as upgrade-verify-failed: $(_ku_out u0-fin)"

  _ku_judge_stage u1; sed '/item 1:/d' "$KU_CL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_CL"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused u1 upgrade-checklist-item-missing
  _ku_judge_stage u2; sed 's/item 1:/item 2:/' "$KU_CL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_CL"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused u2 upgrade-checklist-item-missing
  _ku_judge_stage u3; sed 's/Action required, \[0.2.0\] item 1:/[0.2.0] item 1:/' "$KU_CL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_CL"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused u3 upgrade-checklist-item-missing

  _ku_judge_stage u4; sed -i.bak 's/Verify: test -e DONE-MARKER/Verify: true/' "$KU_SN" && rm -f "$KU_SN.bak"
  _ku_judge_refused u4 upgrade-staging-edited
  _ku_judge_stage u5; sed -i.bak 's/Verify: test -e DONE-MARKER/Verify: true/' "$KU_SN" && rm -f "$KU_SN.bak"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused u5 upgrade-staging-edited
  _ku_judge_stage u6; rm -f "$KU_SN"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "edit" >/dev/null 2>&1
  _ku_judge_refused u6 upgrade-staging-missing
  _ku_judge_stage u7; grep -v 'Verify:' "$KU_SN" > "$SB_TMP/sn" && cp "$SB_TMP/sn" "$KU_SN"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused u7 upgrade-staging-edited

  # The notes and the staged manifest's row edited together, uncommitted: the sha256 agrees, the uncommitted edit is what refuses.
  local tsha
  _ku_judge_stage u9; sed -i.bak 's/Verify: test -e DONE-MARKER/Verify: true/' "$KU_SN" && rm -f "$KU_SN.bak"
  tsha="$(_ku_sha "$KU_SN")"
  sed -i.bak "s|^[0-9a-f]*  process/KIT-RELEASE-NOTES.md|$tsha  process/KIT-RELEASE-NOTES.md|" "$KU_T/.kit-upgrade/KIT-MANIFEST" && rm -f "$KU_T/.kit-upgrade/KIT-MANIFEST.bak"
  _ku_judge_refused u9 upgrade-staging-edited

  # Untouched: the marker made, the run stamps, and the archive carries the notes' sha256.
  _ku_judge_stage u8; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local want arch="$KU_T/process/upgrades/0.1.0-to-0.2.0.md"; want="$(_ku_sha "$KU_NEW/process/KIT-RELEASE-NOTES.md")"
  _ku_run u8-fin --finish --into "$KU_T"
  [ "$(_ku_rc u8-fin)" = 0 ] || cf "u8: the untouched upgrade exited $(_ku_rc u8-fin): $(_ku_out u8-fin)"
  grep -F "$want" "$arch" >/dev/null || cf "u8: the archive does not carry the staged notes' sha256: $(tail -6 "$arch" | tr '\n' '|')"

  # A write that fails after the archive and KIT-VERSION are written: the printed recovery, as told, finishes.
  if [ "$(id -u)" = 0 ]; then
    cf "the failed-write row cannot run as root, where a read-only file is still writable"
  else
    _ku_judge_stage w; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
    chmod a-w "$KU_T/process/KIT-MANIFEST"
    _ku_run w-fin --finish --into "$KU_T"
    [ "$(_ku_rc w-fin)" != 0 ] || cf "w: --finish exited 0 though KIT-MANIFEST is read-only"
    [ "$(_ku_recs "$KU_T/.progress-records" upgrade-write-failed)" -eq 1 ] || cf "w: no refusal=upgrade-write-failed record: $(_ku_out w-fin)"
    chmod u+w "$KU_T/process/KIT-MANIFEST"
    # The refused run put the tree back itself: no archive, the old version, a clean status but the records.
    [ ! -e "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" ] || cf "w: the failed write left the archive behind"
    [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "w: the failed write left KIT-VERSION stamped"
    [ -z "$(git -C "$KU_T" status --porcelain -- process 2>/dev/null)" ] || cf "w: the failed write left process/ changed: $(git -C "$KU_T" status --porcelain -- process | tr '\n' '|')"
    # The recovery the Next prints, as written: the permission fixed, then --finish again.
    _ku_run w-fin2 --finish --into "$KU_T"
    [ "$(_ku_rc w-fin2)" = 0 ] || cf "w: --finish after the printed recovery exited $(_ku_rc w-fin2): $(_ku_out w-fin2)"
    [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "w: the recovered --finish did not stamp 0.2.0"

    # A copy that fails before any write refuses with nothing changed, and deletes nothing: a cp that fails only
    # for the scratch copy of KIT-MANIFEST.
    _ku_judge_stage x; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
    mkdir -p "$SB_TMP/cpshim"
    printf '#!/bin/sh\nfor a in "$@"; do last="$a"; done\ncase "$last" in */kit-upgrade-undo.*/KIT-MANIFEST) exit 1 ;; esac\nexec /bin/cp "$@"\n' > "$SB_TMP/cpshim/cp"; chmod +x "$SB_TMP/cpshim/cp"
    local rc=0; ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$KU_T/.progress-records" PATH="$SB_TMP/cpshim:$PATH" "$KU_NEW/scripts/kit-upgrade.sh" --finish --into "$KU_T" ) >"$SB_TMP/x-fin.out" 2>&1 || rc=$?
    [ "$rc" != 0 ] || cf "x: --finish exited 0 though the scratch copy failed"
    [ "$(_ku_recs "$KU_T/.progress-records" upgrade-write-failed)" -eq 1 ] || cf "x: no refusal=upgrade-write-failed record: $(tr '\n' '|' < "$SB_TMP/x-fin.out" | cut -c1-300)"
    [ -f "$KU_T/process/KIT-MANIFEST" ] || cf "x: process/KIT-MANIFEST was deleted"
    [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] || cf "x: KIT-VERSION was stamped"
    [ ! -e "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" ] || cf "x: the archive was written before the copy failed"
    [ -z "$(git -C "$KU_T" status --porcelain -- process 2>/dev/null)" ] || cf "x: process/ changed: $(git -C "$KU_T" status --porcelain -- process | tr '\n' '|')"
  fi

  # The item list is derived again from the staged notes: a key deleted with its checklist line is refused.
  _ku_judge_stage f1; sed '/item 1$/d' "$KU_T/.kit-upgrade/action-items" > "$SB_TMP/ai" && cp "$SB_TMP/ai" "$KU_T/.kit-upgrade/action-items"
  sed '/item 1:/d' "$KU_CL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$KU_CL"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1; _ku_judge_refused f1 upgrade-staging-edited
  # A merge copy --finish never reads, removed and not committed, is not an edit it refuses.
  _ku_judge_stage f5; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local mc; mc="$(find "$KU_T/.kit-upgrade/files" -type f | sed -n 1p)"
  [ -n "$mc" ] || cf "f5: the first run staged no merge copy to remove"
  rm -f "$mc"
  _ku_run f5-fin --finish --into "$KU_T"
  [ "$(_ku_rc f5-fin)" = 0 ] || cf "f5: removing an unread merge copy, uncommitted, was refused: $(_ku_out f5-fin)"
  # The Next of a committed edit, run as printed, gets past the refusal; so does the Next of a missing item list.
  _ku_judge_stage f4; sed -i.bak 's/Verify: test -e DONE-MARKER/Verify: true/' "$KU_SN" && rm -f "$KU_SN.bak"
  git -C "$KU_T" commit -qam "edit" >/dev/null 2>&1
  _ku_hook_live
  _ku_run f4-fin --finish --into "$KU_T"
  local cmd; cmd="$(grep -E '^  git -C' "$SB_TMP/f4-fin.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "f4: the refusal prints no restore command: $(_ku_out f4-fin)"
  [ -z "$cmd" ] || _ku_printed_commit f4 PM "$cmd"
  _ku_run f4-fin2 --finish --into "$KU_T"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-verify-failed)" -eq 1 ] || cf "f4: after the printed restore, --finish did not reach the Verify: step: $(_ku_out f4-fin2)"
  _ku_judge_stage f6; st6="$(grep '^- \[' "$KU_CL" | sed 's/^- \[.\] //')"; [ -n "$st6" ] || cf "f6: the first run wrote no checklist, so the restart below measures nothing"
  rm -f "$KU_T/.kit-upgrade/action-items"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "edit" >/dev/null 2>&1
  _ku_hook_live
  _ku_run f6-fin --finish --into "$KU_T"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-staging-missing)" -eq 1 ] || cf "f6: no refusal=upgrade-staging-missing record: $(_ku_out f6-fin)"
  cmd="$(grep -E '^  rm -f' "$SB_TMP/f6-fin.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "f6: the refusal prints no discard command: $(_ku_out f6-fin)"
  [ -z "$cmd" ] || _ku_printed_commit f6 PM "$cmd"
  [ -z "$(git -C "$KU_T" status --porcelain -- . ':!.progress-records' 2>/dev/null)" ] || cf "f6: after the printed command the tree is not clean: $(git -C "$KU_T" status --porcelain | tr '\n' '|')"
  _ku_run f6-up --into "$KU_T"
  { [ "$(_ku_rc f6-up)" = 0 ] && [ -f "$KU_CL" ] && [ -f "$KU_T/.kit-upgrade/action-items" ]; } || cf "f6: the first run after the printed command did not stage again: $(_ku_out f6-up)"
  [ "$(grep '^- \[' "$KU_CL" | sed 's/^- \[.\] //')" = "$st6" ] || cf "f6: the restart after the printed discard wrote different items from the first run's: first run '$st6', restart '$(grep '^- \[' "$KU_CL" | sed 's/^- \[.\] //')'"
  # A project whose declared set holds no PM: both printed commands wear the set's first tag, which its own hooks accept.
  _ku_judge_stage p; mkdir -p "$KU_T/scripts/githooks"
  cp "$REAL_SCRIPTS/githooks/commit-msg" "$KU_T/scripts/githooks/commit-msg"; printf -- '-PM\n' > "$KU_T/process/ROLES"
  sed -i.bak 's/Verify: test -e DONE-MARKER/Verify: true/' "$KU_SN" && rm -f "$KU_SN.bak"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "a role set without PM, and an edit" >/dev/null 2>&1
  _ku_hook_live
  _ku_run p-fin --finish --into "$KU_T"
  cmd="$(grep -E '^  git -C' "$SB_TMP/p-fin.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "p: the refusal prints no restore command: $(_ku_out p-fin)"
  [ -z "$cmd" ] || _ku_printed_commit p-restore Dev "$cmd"
  rm -f "$KU_T/.kit-upgrade/action-items"; git -C "$KU_T" add -A >/dev/null 2>&1; KIT_COMMIT_HAT=Dev git -C "$KU_T" commit -qm "[Dev] edit" >/dev/null 2>&1
  _ku_run p-fin2 --finish --into "$KU_T"
  cmd="$(grep -E '^  rm -f' "$SB_TMP/p-fin2.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "p: the refusal prints no discard command: $(_ku_out p-fin2)"
  [ -z "$cmd" ] || _ku_printed_commit p-discard Dev "$cmd"
  git -C "$KU_T" config --unset core.hooksPath

  # With no sha256 tool the archive says what was not compared, and prints no list headed as equal to the kit's files.
  _ku_judge_stage n; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local nb="$SB_TMP/nosha" nf nn
  mkdir -p "$nb"
  for nf in /usr/bin/* /bin/*; do nn="${nf##*/}"; case "$nn" in shasum|sha256sum|sha*sum) continue ;; esac; ln -s "$nf" "$nb/$nn" 2>/dev/null; done
  local nrc=0; ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$KU_T/.progress-records" PATH="$nb" "$KU_NEW/scripts/kit-upgrade.sh" --finish --into "$KU_T" ) >"$SB_TMP/n-fin.out" 2>&1 || nrc=$?
  [ "$nrc" = 0 ] || cf "n: --finish with no sha256 tool exited $nrc: $(tr '\n' '|' < "$SB_TMP/n-fin.out" | cut -c1-300)"
  grep -F 'Not compared:' "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" >/dev/null || cf "n: the archive does not say what was not compared"
  grep -F 'each equals' "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" >/dev/null && cf "n: the archive heads an empty list as equal to the kit's files"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A CHECKLIST GONE WHILE ITS UPGRADE IS STAGED IS NAMED, WITH THE COMMANDS THAT RESTORE IT OR DISCARD THE STAGING.
#
# The staging committed and the checklist's removal committed after it: the first run said the upgrade was "already
# staged … 0 item(s) unmarked … When none is: --finish", and --finish said "no upgrade is in progress … start one", each
# sending the reader to the other. Rows: (a) the first run says the checklist is gone and prints a restore command and
# a discard command, and no unmarked count; (b) --finish refuses upgrade-nothing-to-finish saying the checklist is gone,
# not "start one", with the same commands; (e) --dry-run says the same; (c) the printed restore, run as printed under the
# commit hooks, puts the checklist back, committed, and --finish then reaches its Verify: step; (f) a removal only in the
# working tree is restored by the `checkout --` printed for it; (d) the printed discard, run as printed, leaves a clean
# tree and the first run stages the upgrade again. And (w): a merge item for a file this project and the kit both
# changed does not blame a run cut short: each file is renamed into place, so none is left part-written.
# =============================================================================
case_kit_upgrade_names_a_checklist_gone_while_its_upgrade_is_staged() {
  cf_reset
  make_sandbox
  local L="with the checklist removed and committed while the upgrade is staged, the first run and --dry-run say it is gone and print a restore and a discard command, --finish refuses upgrade-nothing-to-finish saying the same and not start one, each printed command run as printed gets past it, and a working-tree removal is restored by checkout --; a merge item for a file both changed does not call it part-written"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cmd
  _ku_judge_stage g
  cmd="$(grep -F 'merge b.txt' "$KU_CL")"
  case "$cmd" in *part-written*) false ;; *'this project changed it, and so did the kit'*) ;; *) false ;; esac || cf "(w) b.txt's merge item does not say both changed it, or calls it part-written: $(printf '%s' "$cmd" | cut -c1-300)"
  git -C "$KU_T" rm -q -- "$KU_CHECKLIST_REL" >/dev/null 2>&1 && git -C "$KU_T" commit -qm "drop the checklist" >/dev/null 2>&1 || cf "g: the checklist's removal was not committed"
  _ku_run g-up --into "$KU_T"
  [ "$(_ku_rc g-up)" = 0 ] || cf "(a) the first run exited $(_ku_rc g-up): $(_ku_out g-up)"
  grep -F "$KU_CHECKLIST_REL is gone" "$SB_TMP/g-up.out" >/dev/null || cf "(a) the first run does not say the checklist is gone: $(_ku_out g-up)"
  grep -F 'item(s) unmarked' "$SB_TMP/g-up.out" >/dev/null && cf "(a) the first run still counts unmarked items in a checklist that is gone: $(_ku_out g-up)"
  grep -E "^  git -C '[^']*' checkout '[0-9a-f]+\^' -- '$KU_CHECKLIST_REL'" "$SB_TMP/g-up.out" >/dev/null || cf "(a) the first run prints no restore command: $(_ku_out g-up)"
  grep -E '^  rm -rf ' "$SB_TMP/g-up.out" >/dev/null || cf "(a) the first run prints no discard command: $(_ku_out g-up)"
  _ku_run g-dry --dry-run --into "$KU_T"
  grep -F "$KU_CHECKLIST_REL is gone" "$SB_TMP/g-dry.out" >/dev/null && grep -E '^  rm -rf ' "$SB_TMP/g-dry.out" >/dev/null || cf "(e) --dry-run does not say the checklist is gone with the commands: $(_ku_out g-dry)"
  _ku_run g-fin --finish --into "$KU_T"
  [ "$(_ku_rc g-fin)" = 1 ] || cf "(b) --finish exited $(_ku_rc g-fin), not 1: $(_ku_out g-fin)"
  [ "$(_ku_recs "$KU_T/.progress-records" upgrade-nothing-to-finish)" -eq 1 ] || cf "(b) no single refusal=upgrade-nothing-to-finish record: $(_ku_out g-fin)"
  grep -F "$KU_CHECKLIST_REL is gone" "$SB_TMP/g-fin.out" >/dev/null || cf "(b) --finish does not say the checklist is gone: $(_ku_out g-fin)"
  grep -F 'start one' "$SB_TMP/g-fin.out" >/dev/null && cf "(b) --finish still says to start an upgrade: $(_ku_out g-fin)"
  cmd="$(grep -E '^  git -C' "$SB_TMP/g-fin.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "(b) --finish prints no restore command: $(_ku_out g-fin)"
  grep -E '^  rm -rf ' "$SB_TMP/g-fin.out" >/dev/null || cf "(b) --finish prints no discard command: $(_ku_out g-fin)"
  _ku_hook_live
  if [ -n "$cmd" ]; then
    _ku_printed_commit c PM "$cmd"
    [ -f "$KU_CL" ] && [ -z "$(git -C "$KU_T" status --porcelain -- "$KU_CHECKLIST_REL" 2>/dev/null)" ] || cf "(c) after the printed restore the checklist is not back and committed"
    _ku_run c-fin --finish --into "$KU_T"
    [ "$(_ku_recs "$KU_T/.progress-records" upgrade-verify-failed)" -eq 1 ] || cf "(c) after the printed restore, --finish did not reach its Verify: step: $(_ku_out c-fin)"
  fi

  _ku_judge_stage f
  rm -f "$KU_CL"
  _ku_run f-fin --finish --into "$KU_T"
  cmd="$(grep -E '^  git -C' "$SB_TMP/f-fin.out" | sed -n 1p)"
  case "$cmd" in "  git -C '"*"/project' checkout -- '$KU_CHECKLIST_REL'") ;; *) false ;; esac || cf "(f) --finish over a working-tree removal does not print checkout --: '$cmd' in $(_ku_out f-fin)"
  [ -z "$cmd" ] || bash -c "$cmd" >/dev/null 2>&1 || cf "(f) the printed checkout failed"
  [ -f "$KU_CL" ] || cf "(f) after the printed checkout the checklist is not back"

  _ku_judge_stage d
  git -C "$KU_T" rm -q -- "$KU_CHECKLIST_REL" >/dev/null 2>&1 && git -C "$KU_T" commit -qm "drop the checklist" >/dev/null 2>&1 || cf "d: the checklist's removal was not committed"
  _ku_hook_live
  _ku_run d-fin --finish --into "$KU_T"
  cmd="$(grep -E '^  rm -rf ' "$SB_TMP/d-fin.out" | sed -n 1p)"
  [ -n "$cmd" ] || cf "(d) --finish prints no discard command: $(_ku_out d-fin)"
  if [ -n "$cmd" ]; then
    _ku_printed_commit d PM "$cmd"
    [ -z "$(git -C "$KU_T" status --porcelain -- . ':!.progress-records' 2>/dev/null)" ] || cf "(d) after the printed discard the tree is not clean: $(git -C "$KU_T" status --porcelain | tr '\n' '|')"
    _ku_run d-up --into "$KU_T"
    { [ "$(_ku_rc d-up)" = 0 ] && [ -f "$KU_CL" ]; } || cf "(d) the first run after the printed discard did not stage again: $(_ku_out d-up)"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A REFUSED OR SIGNALLED --finish LEAVES NO SCRATCH DIRECTORY BEHIND.
#
# --finish keeps a copy of what the stamp writes in a directory under TMPDIR (kit-upgrade-undo.*). Every way the run
# can end removes it: (a) the refusal made while it carries out a module's staged record, which no earlier row reached,
# and (b) a TERM that arrives while the copy is being made. TMPDIR is private to the case, so "empty" is exact.
# =============================================================================
case_kit_upgrade_finish_leaves_no_scratch_directory_after_a_refusal_or_a_signal() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish removes its scratch copy of KIT-VERSION and KIT-MANIFEST when it ends in the refusal that finishing a module's staged record makes, and when it is terminated by a signal after the copy is made"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local tmp="$SB_TMP/undo-tmp" rc left
  mkdir -p "$tmp" "$SB_TMP/cpshim"

  # (b) a TERM, sent by the copy of KIT-MANIFEST into the scratch directory, to the script that runs it.
  _ku_judge_stage s; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  mkdir -p "$KU_NEW/scripts/lib"; cp "$REAL_SCRIPTS"/lib/*.sh "$KU_NEW/scripts/lib/"   # the fixture kit is minimal; the exit-trap and modules libraries a real kit carries
  printf '#!/bin/sh\nfor a in "$@"; do last="$a"; done\ncase "$last" in */kit-upgrade-undo.*/KIT-MANIFEST) : > "$SHIM_FIRED"; kill -TERM $PPID; sleep 2; exit 1 ;; esac\nexec /bin/cp "$@"\n' > "$SB_TMP/cpshim/cp"; chmod +x "$SB_TMP/cpshim/cp"
  rc=0; ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$KU_T/.progress-records" TMPDIR="$tmp" SHIM_FIRED="$SB_TMP/shim-fired" PATH="$SB_TMP/cpshim:$PATH" "$KU_NEW/scripts/kit-upgrade.sh" --finish --into "$KU_T" ) >"$SB_TMP/s-fin.out" 2>&1 || rc=$?
  [ -e "$SB_TMP/shim-fired" ] || cf "(b) (premise) --finish never copied KIT-MANIFEST into its scratch directory, so no signal was sent: $(tr '\n' '|' < "$SB_TMP/s-fin.out" | cut -c1-300)"
  [ "$rc" != 0 ] || cf "(b) --finish exited 0 though it was terminated: $(tr '\n' '|' < "$SB_TMP/s-fin.out" | cut -c1-300)"
  left="$(ls "$tmp" 2>/dev/null)"
  [ -z "$left" ] || cf "(b) a terminated --finish left in TMPDIR: $(printf '%s' "$left" | tr '\n' ' ')"
  [ ! -e "$KU_T/process/upgrades/0.1.0-to-0.2.0.md" ] || cf "(b) (premise) the terminated run had written the archive"

  # (a) the staged record of an enabled module cannot be carried out: process/ is read-only.
  if [ "$(id -u)" = 0 ]; then
    # row (b) has run: report its verdict rather than a SKIP that would drop a failure of it
    finish "$L — NOT COVERED on this host: row (a) cannot run as root, where a read-only directory is still writable"
    teardown; return
  fi
  _ku_judge_stage m; printf 'x\n' > "$KU_T/DONE-MARKER"
  mkdir -p "$KU_NEW/scripts/lib"; cp "$REAL_SCRIPTS"/lib/*.sh "$KU_NEW/scripts/lib/"
  { printf 'module example 0.1.0\nfile %064d x.txt\n' 0 > "$KU_T/process/MODULES"
    mkdir -p "$KU_T/.kit-upgrade/module-records"
    printf 'file %064d x.txt\n' 1 > "$KU_T/.kit-upgrade/module-records/example.rows"
    printf '0.1.0 0.2.0\n' > "$KU_T/.kit-upgrade/module-records/example.version"; }
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker and a staged module record" >/dev/null 2>&1
  chmod 555 "$KU_T/process"
  rc=0; ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$KU_T/.progress-records" TMPDIR="$tmp" "$KU_NEW/scripts/kit-upgrade.sh" --finish --into "$KU_T" ) >"$SB_TMP/m-fin.out" 2>&1 || rc=$?
  chmod 755 "$KU_T/process"
  [ "$rc" != 0 ] || cf "(a) (premise) --finish exited 0 though process/ was read-only: $(tr '\n' '|' < "$SB_TMP/m-fin.out" | cut -c1-300)"
  grep -F 'to finish the record of module example' "$SB_TMP/m-fin.out" >/dev/null || cf "(a) (premise) the refusal is not the module record's: $(tr '\n' '|' < "$SB_TMP/m-fin.out" | cut -c1-300)"
  left="$(ls "$tmp" 2>/dev/null)"
  [ -z "$left" ] || cf "(a) a refused --finish left in TMPDIR: $(printf '%s' "$left" | tr '\n' ' ')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE OLDER RELEASES' ACTION REQUIRED ENTRIES LIVE IN KIT-RELEASE-HISTORY.md, AND ARE STILL READ.
#
# A project on 0.1.0 upgrades to 0.3.0. The new kit's notes hold only 0.3.0; the entry of the release
# it skips, 0.2.0 (with a Verify: command), is in the history file. The checklist must carry both
# entries, the history's with its Verify:, and --finish must run that command from the STAGED history
# copy: refusing while the action is undone, stamping once it is done.
# =============================================================================
case_kit_upgrade_reads_the_release_history_for_skipped_releases() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh reads the Action required entries of skipped releases from KIT-RELEASE-HISTORY.md as well as the notes, and --finish runs their Verify: commands from the staged history"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.3.0
  {
    printf '# The process kit — release notes\n\n## [Unreleased]\n\n_Nothing yet._\n\n## [0.3.0] — 2026-01-03\n\n### Action required\n\n'
    printf -- '- **Newest item.** Keep marker.txt.\n  Verify: [ -f marker.txt ]\n'
  } > "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  {
    printf '# The process kit — release history\n\nA preamble.\n\n## [0.2.0] — 2026-01-02\n\n### Action required\n\n'
    printf -- '- **Skipped item.** Create done.txt.\n  Verify: [ -f done.txt ]\n\n'
    printf '## [0.1.0] — 2026-01-01\n\n### Action required\n\n- **Old item.** Already applied by any 0.1.0 tree.\n'
  } > "$KU_NEW/process/KIT-RELEASE-HISTORY.md"
  _ku_manifest "$KU_NEW"
  printf 'here\n' > "$KU_T/marker.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local cl="$KU_T/$KU_CHECKLIST_REL" arch="$KU_T/process/upgrades/0.1.0-to-0.3.0.md"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'Action required, [0.3.0] item 1: Newest item' "$cl" >/dev/null || cf "the notes' entry is not in the checklist: $(grep -F 'Action required' "$cl" | tr '\n' '|')"
  grep -F 'Action required, [0.2.0] item 1: Skipped item' "$cl" | grep -F 'Verify: [ -f done.txt ]' >/dev/null \
    || cf "the history's entry (or its Verify:) is not in the checklist: $(grep -F 'Action required' "$cl" | tr '\n' '|')"
  grep -F 'Old item' "$cl" >/dev/null && cf "an entry of the release the tree already runs is in the checklist"
  [ -f "$KU_T/.kit-upgrade/KIT-RELEASE-HISTORY.md.kit-new" ] || cf "the new kit's history is not staged"

  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "--finish stamped over a failing Verify: command read from the history"
  grep -F 'item 1: Skipped item' "$SB_TMP/fin1.out" >/dev/null || cf "the refusal does not name the history's item: $(_ku_out fin1)"
  printf 'done\n' > "$KU_T/done.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "do the action" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "--finish with the action done exited $(_ku_rc fin2): $(_ku_out fin2)"
  grep -F -- '- verified, exit 0: [0.2.0] item 1: Skipped item' "$arch" >/dev/null || cf "the archive does not record the history's item as verified: $(tail -8 "$arch" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY ACTION REQUIRED LINE POINTS AT THE FILE THAT HOLDS ITS ENTRY, AND THE TWO FILES THAT
# HOLD THE PROJECT'S OWN VALUES SAY WHAT TO KEEP.
#
# A tree two releases behind: the newest release is in the notes, the one before it only in the history.
# Every `§ [x]` pointer must resolve with grep in the file it names (a pointer that does not is a defect,
# counted), and the merge items for scripts/config.sh, scripts/verify.sh and scripts/githooks/commit-msg, which the project edited,
# carry their own wording while an ordinary merge item does not.
case_kit_upgrade_pointers_name_the_file_that_holds_the_entry() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh names, on each Action required line, the file the entry was read from (notes or history), and its merge items for scripts/config.sh, scripts/verify.sh and scripts/githooks/commit-msg say what the project keeps"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.3.0
  mkdir -p "$KU_OLD/scripts" "$KU_NEW/scripts"
  printf 'ISSUE_PREFIX=KIT\n' > "$KU_OLD/scripts/config.sh"; printf 'ISSUE_PREFIX=KIT\n# new\n' > "$KU_NEW/scripts/config.sh"
  printf 'GATES=()\n' > "$KU_OLD/scripts/verify.sh"; printf 'GATES=()\n# new\n' > "$KU_NEW/scripts/verify.sh"
  mkdir -p "$KU_OLD/scripts/githooks" "$KU_NEW/scripts/githooks"
  printf "ROLE_PREFIXES='PM|Dev'\n" > "$KU_OLD/scripts/githooks/commit-msg"; printf "ROLE_PREFIXES='PM|Dev'\n# new\n" > "$KU_NEW/scripts/githooks/commit-msg"
  {
    printf '# The process kit — release notes\n\n## [Unreleased]\n\n_Nothing yet._\n\n## [0.3.0] — 2026-01-03\n\n### Action required\n\n'
    printf -- '- **Newest item.** Keep marker.txt.\n'
  } > "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  {
    printf '# The process kit — release history\n\nA preamble.\n\n## [0.2.0] — 2026-01-02\n\n### Action required\n\n'
    printf -- '- **Skipped item.** Create done.txt.\n  Verify: [ -f done.txt ]\n\n- **Second skipped item.** No verify.\n\n'
    printf '## [0.1.0] — 2026-01-01\n\n### Action required\n\n- **Old item.** Already applied by any 0.1.0 tree.\n'
  } > "$KU_NEW/process/KIT-RELEASE-HISTORY.md"
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  printf 'ISSUE_PREFIX=ACME\n' > "$KU_T/scripts/config.sh"; printf 'GATES=(mine)\n' > "$KU_T/scripts/verify.sh"
  printf "ROLE_PREFIXES='ACME|Dev'\n" > "$KU_T/scripts/githooks/commit-msg"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "project values" >/dev/null 2>&1
  local cl="$KU_T/$KU_CHECKLIST_REL" line file sec bad=0 seen=0
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  while IFS= read -r line; do
    sec="$(printf '%s' "$line" | sed -n 's/^.*— \(process\/[A-Z-]*\.md\) § \[\([^]]*\)\].*$/\2/p')"
    file="$(printf '%s' "$line" | sed -n 's/^.*— \(process\/[A-Z-]*\.md\) § \[\([^]]*\)\].*$/\1/p')"
    seen=$((seen + 1))
    if [ -z "$file" ] || ! [ -f "$KU_NEW/$file" ] || ! grep -n "^## \[$sec\]" "$KU_NEW/$file" >/dev/null; then
      bad=$((bad + 1)); cf "a pointer does not resolve (file '$file', section '$sec'): $line"
    fi
  done <<KU_PTR_EOF
$(grep -F 'Action required, [' "$cl")
KU_PTR_EOF
  [ "$seen" -eq 3 ] || cf "expected three Action required lines, saw $seen: $(grep -F 'Action required' "$cl" | tr '\n' '|')"
  [ "$bad" -eq 0 ] || cf "$bad of $seen pointers do not resolve"
  grep -F 'Action required, [0.2.0] item 2:' "$cl" | grep -F 'process/KIT-RELEASE-HISTORY.md § [0.2.0]' >/dev/null \
    || cf "a skipped release's item does not name the history: $(grep -F 'Action required' "$cl" | tr '\n' '|')"
  grep -F 'merge scripts/config.sh' "$cl" | grep -F 'ISSUE_PREFIX' | grep -F 'PRD_PREFIX' | grep -F 'QA_COMPLETE_THRESHOLD' | grep -F 'stamp receipt' >/dev/null \
    || cf "the config.sh merge item does not say what to keep: $(grep -F 'merge scripts/' "$cl" | tr '\n' '|')"
  grep -F 'merge scripts/verify.sh' "$cl" | grep -F 'GATES' >/dev/null \
    || cf "the verify.sh merge item does not say what to keep: $(grep -F 'merge scripts/' "$cl" | tr '\n' '|')"
  grep -F 'merge scripts/githooks/commit-msg' "$cl" | grep -F 'ROLE_PREFIXES' | grep -F 'process/ROLES' >/dev/null \
    || cf "the commit-msg merge item does not say what to keep: $(grep -F 'merge scripts/' "$cl" | tr '\n' '|')"
  grep -F 'merge scripts/githooks/commit-msg' "$cl" | grep -F 'so take the new copy as it is' >/dev/null \
    || cf "a commit-msg that differs in its ROLE_PREFIXES line alone is not to be replaced: $(grep -F 'merge scripts/githooks' "$cl")"
  grep -F 'merge b.txt' "$cl" | grep -F 'GATES' >/dev/null && cf "an ordinary merge item carries the verify.sh wording"
  # A line of the project's own in the hook, with the shipped role set and beside another one: taking the new copy whole would drop it.
  local set
  for set in 'PM|Dev' 'ACME|Dev'; do
    rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
    printf "ROLE_PREFIXES='%s'\n# mine\n" "$set" > "$KU_T/scripts/githooks/commit-msg"
    git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "a line of our own" >/dev/null 2>&1
    _ku_run own --into "$KU_T"; [ "$(_ku_rc own)" = 0 ] || cf "($set) staging exited $(_ku_rc own): $(_ku_out own)"
    line="$(grep -F 'merge scripts/githooks/commit-msg' "$cl")"
    case "$line" in *'so take the new copy as it is'*) cf "($set) an edited hook is to be replaced whole: $line" ;; esac
    case "$line" in *"keep this project's own lines"*ROLE_PREFIXES*process/ROLES*) : ;; *) cf "($set) an edited hook's item does not say to merge: $line" ;; esac
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN UPGRADE KILLED AT ANY CORE WRITE, RUN AGAIN, LEAVES THE CHECKLIST AN UNINTERRUPTED RUN LEAVES.
#
# A file a killed run had already written reads as current on the re-run, so the checklist must not depend on how
# far the first run got. The project is copied before each write of one run (the counting stand-ins of lib/modules.sh);
# real SIGKILLs at the first, the middle and the last write must leave the copied state. Checklists are compared byte for byte.
# =============================================================================
case_a_killed_core_upgrade_rerun_writes_the_checklist_an_uninterrupted_run_writes() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh run again from the state a SIGKILL before each of its writes would leave writes a checklist byte-identical to an uninterrupted run's, wherever the kill falls"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  command -v ps >/dev/null 2>&1 || { skp "$L" "no ps: the kill stand-ins cannot walk the process tree"; teardown; return; }
  _ku_pair 0.1.0 0.3.0
  _md_make_count_shim
  local run="$SB_TMP/run" clean="$SB_TMP/clean" img="$SB_TMP/images" n=1 total=0 rootp rc cl_rel="process/UPGRADE-CHECKLIST.md"
  cp -R "$KU_T" "$clean"
  _ku_run clean --into "$clean"
  [ "$(_ku_rc clean)" = 0 ] || { cf "(control) the uninterrupted upgrade exited $(_ku_rc clean): $(_ku_out clean)"; finish "$L"; teardown; return; }
  [ -f "$clean/$cl_rel" ] || _fixture_die "${FUNCNAME[0]}: the uninterrupted run wrote no checklist, so nothing below measures it."
  _ccu_run() {   # <env for the stand-ins>… — the upgrade of a fresh copy of the project in $run, killed or copied by them; status in rc
    rm -rf "$run"; cp -R "$KU_T" "$run"
    rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"
    rc=0
    # TMPDIR in the sandbox (_md_kill_tmp): a SIGKILL runs no exit trap, so the killed run's scratch is teardown's to remove.
    ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR -u KIT_PROGRESS_DIR TMPDIR="$(_md_kill_tmp)" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" \
        KILL_COUNT="$SB_TMP/count" KILL_PID_FILE="$SB_TMP/kill-pid" "$@" \
        bash -c 'echo $$ > "$KILL_PID_FILE"; exec "$@"' _ "$KU_NEW/scripts/kit-upgrade.sh" --into "$run" ) >"$SB_TMP/killed.out" 2>&1 || rc=$?
  }
  # one run, the project copied before each of its writes; the kills themselves at the first, the middle and the last, which must leave the copied state
  mkdir "$img"
  _ccu_run KILL_NTH=999999999 KILL_IMAGES="$img" KILL_CP="$(command -v cp)"
  [ "$rc" -eq 0 ] || cf "(control) the copied upgrade exited $rc: $(tr '\n' '|' < "$SB_TMP/killed.out" | cut -c1-300)"
  total="$(cat "$SB_TMP/count")"
  [ "$total" -ge 5 ] || cf "(control) the kill stand-ins counted only $total write(s) in the upgrade, so the enumeration did not reach the core writes"
  for n in $(_md_real_kills $(seq 1 "$total")); do
    _ccu_run KILL_NTH="$n"
    if [ "$rc" -ne 137 ]; then cf "(write $n) exit $rc, want the kill's 137: $(tr '\n' '|' < "$SB_TMP/killed.out" | cut -c1-300)"; continue; fi
    _md_same_state "write $n" "$run" "$img/$n"
  done
  n=1; _MD_STATES=" "; _MD_SAME=0
  while [ "$n" -le "$total" ]; do
    [ -d "$img/$n" ] || { cf "(write $n) no state was copied before it"; n=$((n + 1)); continue; }
    if _md_seen_state "$img/$n"; then n=$((n + 1)); continue; fi
    _md_take_state "$img/$n" "$run"
    _ku_run again --into "$run"
    if [ "$(_ku_rc again)" != 0 ]; then cf "(write $n) running the killed upgrade again exited $(_ku_rc again): $(_ku_out again)"; n=$((n + 1)); continue; fi
    cmp -s "$clean/$cl_rel" "$run/$cl_rel" \
      || cf "(write $n) the checklist after the rerun differs from an uninterrupted run's: $(diff "$clean/$cl_rel" "$run/$cl_rel" 2>&1 | tr '\n' '|' | cut -c1-300)"
    n=$((n + 1))
  done
  unset -f _ccu_run
  echo "      (the upgrade makes $total write(s) into the project; each was a kill point, $_MD_SAME left a state equal to an earlier one's)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UPGRADE SEAT'S STEPS RUN, LAND AND FINISH IN A TREE THAT DECLARES CODE_GLOBS.
#
# process/UPGRADE-SEAT.md stages in a linked worktree on a branch of its own and lands each batch on
# the trunk with scripts/register-commit.sh. Built in the seat's order, against an adopted tree
# (hooks wired, hat in the main checkout, CODE_GLOBS declared, a bare remote): the worktree is cut,
# the NEW kit's kit-upgrade.sh stages into it, and
#   (a) a bare commit of that output in the worktree is REFUSED as a metadata-only commit off the
#       trunk (this is why the steps land by register-commit.sh);
#   (b) the staged tree and the checklist, the marks, and the --finish archive each land on the
#       trunk through register-commit.sh, naming the paths git status lists, with the worktree
#       reset to the trunk tip after each, and --finish accepts the marked checklist;
#   (c) the trunk holds the upgrade and no hat file, in three landings.
# =============================================================================
case_the_commit_the_notes_three_way_route_prints_is_accepted_with_code_globs_declared() {
  cf_reset
  make_sandbox
  local L="the last command of the notes' three-way upgrade route, run as printed on the route's own branch with CODE_GLOBS declared and a file the trunk holds under dev/evidence/ changed, commits on the trunk under the commit guards, with no MSG_OK"
  local notes="$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" block out rc=0 br=kit-up
  if [ ! -f "$notes" ]; then skp "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; teardown; return; fi
  [ -x "$SB_WORK/scripts/githooks/pre-commit" ] || { skp "$L" "scripts/githooks/pre-commit is absent from this tree"; teardown; return; }
  block="$(awk '/^```sh$/ { on = 1; b = ""; next } on && /^```$/ { on = 0; if (index(b, "Upgrade the kit to")) printf "%s", b; next } on { b = b $0 "\n" }' "$notes")"
  if [ -z "$block" ]; then skp_lived "$L" "process/KIT-RELEASE-NOTES.md prints no command that commits an upgrade"; teardown; return; fi
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  mkdir -p "$SB_WORK/dev/evidence"; printf 'as the old release shipped it\n' > "$SB_WORK/dev/evidence/README.md"
  publish_sandbox
  git -C "$SB_WORK" switch -q -c "$br" || _fixture_die "${FUNCNAME[0]}: no branch for the upgrade"
  printf 'as the new release ships it\n' > "$SB_WORK/dev/evidence/README.md"
  git -C "$SB_WORK" add dev/evidence/README.md
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] Upgrade the kit to 0.2.0" 2>&1 )" && cf "(premise) a bare commit on the upgrade's branch was accepted, so this fixture arms no guard"
  block="$(printf '%s' "$block" | sed -e "s#<trunk>#$SB_TRUNK#g" -e "s#<your-branch>#$br#g" -e "s#<Role>#$SB_ROLE#g" -e 's#<X\.Y\.Z>#0.2.0#g')"
  printf '%s' "$block" | grep -F 'MSG_OK' >/dev/null && cf "the printed command sets MSG_OK, which switches off the hat gate and the role tag too"
  out="$( cd "$SB_WORK" && env -u MSG_OK KIT_PROGRESS_DIR="$SB_TMP/recs" bash -c "$block" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "the printed command failed ($rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK" log -1 --format=%s "$SB_TRUNK")" = "[$SB_ROLE] Upgrade the kit to 0.2.0" ] || cf "the trunk's tip is not the upgrade's commit: $(git -C "$SB_WORK" log -1 --format=%s "$SB_TRUNK")"
  git -C "$SB_WORK" show "$SB_TRUNK:dev/evidence/README.md" 2>/dev/null | grep -F 'new release' >/dev/null || cf "the commit on the trunk does not hold the release's dev/evidence/README.md"
  git -C "$SB_WORK" rev-parse -q --verify "refs/heads/$br" >/dev/null && cf "the upgrade's branch is left behind"
  finish "$L"
  teardown
}

case_upgrade_seat_lands_on_the_trunk_with_code_globs_declared() {
  cf_reset
  make_sandbox
  local L="the upgrade seat's route in a tree that declares CODE_GLOBS: a bare commit in the staging worktree is refused as metadata off the trunk; the staged tree, the marks and the --finish archive land on the trunk through register-commit.sh in three landings, with no hat file, and --finish accepts the marked checklist"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -x "$SB_WORK/scripts/register-commit.sh" ] && [ -x "$SB_WORK/scripts/githooks/pre-commit" ] \
    || { skp "$L" "scripts/register-commit.sh or scripts/githooks/pre-commit is absent from this tree"; teardown; return; }

  # The adopted tree: the old kit's files and manifest, one file the project edited, CODE_GLOBS declared.
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_ELSE="$SB_TMP/elsewhere"
  mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old
  _ku_kit "$KU_NEW" 0.2.0 new
  cp -R "$KU_OLD/." "$SB_WORK/"
  printf 'b1 mine\n' > "$SB_WORK/b.txt"
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"' '  "bin/*"' '  "test/*"'
  publish_sandbox
  local base; base="$(git -C "$SB_ORIGIN" rev-parse "$SB_TRUNK")"

  # Step 1: the worktree, inside the project, on a branch of its own.
  local wt="$SB_WORK/.claude/worktrees/kit-upgrade" rec="$SB_TMP/recs" out rc cl
  git -C "$SB_WORK" worktree add -q -b chore/kit-upgrade-0.2.0 "$wt" "$SB_TRUNK" >/dev/null 2>&1 \
    || { _control_did_not_run "add the staging worktree"; finish "$L"; teardown; return; }
  cl="$wt/$KU_CHECKLIST_REL"

  # Step 2: stage into it from the new kit's copy.
  _ku_run up --into "$wt"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  [ -f "$cl" ] || { cf "no checklist was staged in the worktree"; finish "$L"; teardown; return; }

  # (a) the commit the old steps asked for.
  git -C "$wt" add -A >/dev/null 2>&1
  out="$( cd "$wt" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" git commit -q -m "[$SB_ROLE] Stage the kit 0.2.0 upgrade" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a bare commit of the staged upgrade in the worktree was ACCEPTED with CODE_GLOBS declared"
  case "$out" in *"only metadata paths"*) : ;; *) cf "(a) the refusal is not the metadata-off-trunk one: $out" ;; esac
  cat "$rec"/*.tsv 2>/dev/null | grep -E 'refusal=pre-commit-metadata-off-trunk([[:space:]]|$)' >/dev/null \
    || cf "(a) no progress record carries refusal=pre-commit-metadata-off-trunk"
  git -C "$wt" reset -q

  # The seat's landing, as the brief's recipe reads: exactly the paths git status lists, then the worktree moved to the trunk tip.
  _ku_land() {   # <message> — prints register-commit.sh's output; leaves the status in $_ku_land_left
    local m="$1" list
    list="$( cd "$wt" && git status --porcelain --untracked-files=all --no-renames | cut -c4- )"
    _ku_land_out="$( cd "$wt" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" ./scripts/register-commit.sh --role "$SB_ROLE" --message "$m" --delete $list 2>&1 )"; _ku_land_rc=$?
    [ "$_ku_land_rc" -ne 0 ] || ( cd "$wt" && git add -A && git merge -q --ff-only "origin/$SB_TRUNK" && git reset -q ) >/dev/null 2>&1
    _ku_land_left="$(git -C "$wt" status --porcelain --untracked-files=all)"
  }
  local tree
  _ku_land "Stage the kit 0.2.0 upgrade"
  [ "$_ku_land_rc" -eq 0 ] || cf "(b) the staging landing failed ($_ku_land_rc): $_ku_land_out"
  [ -z "$_ku_land_left" ] || cf "(b) the worktree is not clean after the staging landing: $(printf '%s' "$_ku_land_left" | tr '\n' '|' | cut -c1-300)"
  tree="$(git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK")"
  case "$tree" in *"$KU_CHECKLIST_REL"*) : ;; *) cf "(b) the trunk does not hold the checklist after the staging landing" ;; esac
  case "$tree" in *".kit-upgrade/KIT-VERSION"*) : ;; *) cf "(b) the trunk does not hold the staged .kit-upgrade/ after the staging landing" ;; esac
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:a.txt" 2>/dev/null)" = a2 ] || cf "(b) the trunk's a.txt is not the new kit's after the staging landing"

  # Step 3: mark every item, land the marks, then --finish accepts the checklist as committed.
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  _ku_land "Mark the kit 0.2.0 upgrade checklist"
  [ "$_ku_land_rc" -eq 0 ] || cf "(b) the marks landing failed ($_ku_land_rc): $_ku_land_out"
  [ -z "$_ku_land_left" ] || cf "(b) the worktree is not clean after the marks landing: $(printf '%s' "$_ku_land_left" | tr '\n' '|' | cut -c1-300)"
  _ku_run fin --finish --into "$wt"
  [ "$(_ku_rc fin)" = 0 ] || cf "(b) --finish refused the landed, marked checklist: $(_ku_out fin)"

  # Step 6: the archive and the stamped version land.
  _ku_land "Archive the kit 0.2.0 upgrade"
  [ "$_ku_land_rc" -eq 0 ] || cf "(b) the archive landing failed ($_ku_land_rc): $_ku_land_out"
  [ -z "$_ku_land_left" ] || cf "(b) the worktree is not clean after the archive landing: $(printf '%s' "$_ku_land_left" | tr '\n' '|' | cut -c1-300)"

  # (c) the trunk holds the upgrade, no hat file, and exactly three landings.
  tree="$(git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK")"
  case "$tree" in *"process/upgrades/0.1.0-to-0.2.0.md"*) : ;; *) cf "(c) the trunk holds no archive at process/upgrades/0.1.0-to-0.2.0.md" ;; esac
  case "$tree" in *".kit-upgrade/"*|*"$KU_CHECKLIST_REL"*) cf "(c) the trunk still holds the staging directory or the checklist" ;; esac
  case "$tree" in *"$(_sandbox_hat_file)"*) cf "(c) the hat file reached the trunk" ;; esac
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:process/KIT-VERSION" 2>/dev/null)" = 0.2.0 ] || cf "(c) the trunk's process/KIT-VERSION is not 0.2.0"
  [ "$(git -C "$SB_ORIGIN" rev-list --count "$base..$SB_TRUNK")" = 3 ] \
    || cf "(c) the upgrade did not land in three commits: $(git -C "$SB_ORIGIN" log --format=%s "$base..$SB_TRUNK" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UPGRADE SEAT'S LANDING RECIPE LEAVES WHAT ANOTHER SEAT LANDED ON THE TRUNK ALONE, AND WHAT THE SEAT HAS NOT LANDED PENDING.
#
# The recipe in process/UPGRADE-SEAT.md is run as written (its first sh block, with the blanks filled and its path list
# narrowed to what is not code), once per landing in the staging worktree. Between landings a second checkout lands a new
# file, deletes a tracked one, removes a line from another and lands a new file under a name with a space. The recipe's tail
# brings the worktree to the trunk tip; the next landing must take none of that for the upgrade's own work.
#   (a) the first landing prints the Deleted: line of the file the new kit drops, a file the trunk held; later landings print none;
#   (b) every arm of the other seat's work is still on the trunk afterwards: the added files, the deletion, the line removal;
#   (c) the code paths the seat did not land (an edit, a removal and a new file under src/) are still pending in the
#       worktree as they were, and the trunk holds none of that;
#   (d) CONTROL: the upgrade's own removal is gone from the trunk, the later landings' files are on it, and nothing else is pending.
# =============================================================================
case_upgrade_seat_landing_recipe_keeps_what_another_seat_landed_between_two_landings() {
  cf_reset
  make_sandbox
  local L="the upgrade seat's landing recipe, run as written: a file another checkout added, a file it deleted and a line it removed, landed between two landings, are not undone by the next landings, which print no Deleted: line; the code the seat did not land stays pending; the file the new kit drops is gone from the trunk"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -x "$SB_WORK/scripts/register-commit.sh" ] || { skp "$L" "scripts/register-commit.sh is absent from this tree"; teardown; return; }
  local doc="$REAL_REPO_ROOT/process/UPGRADE-SEAT.md" recipe
  [ -f "$doc" ] || { _control_did_not_run "read process/UPGRADE-SEAT.md"; finish "$L"; teardown; return; }
  recipe="$(awk '/^```sh$/{f=1; next} f && /^```$/{exit} f' "$doc")"
  case "$recipe" in *"register-commit.sh"*"cut -c4-)"*) : ;; *) _control_did_not_run "find the landing recipe's sh block in process/UPGRADE-SEAT.md"; finish "$L"; teardown; return ;; esac
  recipe="${recipe//cut -c4-)/cut -c4- | grep -v '^src/')}"   # the seat lands the paths that are not code by this route

  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_ELSE="$SB_TMP/elsewhere"
  mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old
  _ku_kit "$KU_NEW" 0.2.0 new
  cp -R "$KU_OLD/." "$SB_WORK/"
  mkdir -p "$SB_WORK/notes" "$SB_WORK/src"
  printf 'dropped\n' > "$SB_WORK/dropped.txt"; rm -f "$KU_NEW/dropped.txt"
  printf 'l1\nl2\n' > "$SB_WORK/notes/keep.md"; printf 'x\n' > "$SB_WORK/notes/gone.md"
  printf 'code\n' > "$SB_WORK/src/code-mod.txt"; printf 'code\n' > "$SB_WORK/src/code-del.txt"
  publish_sandbox
  git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK" | grep -Fx -e dropped.txt >/dev/null \
    || { _control_did_not_run "publish dropped.txt to the trunk before the first landing"; finish "$L"; teardown; return; }

  local wt="$SB_WORK/.claude/worktrees/kit-upgrade" rec="$SB_TMP/recs" other="$SB_TMP/other" out rc cl tree n want
  git -C "$SB_WORK" worktree add -q -b chore/kit-upgrade-0.2.0 "$wt" "$SB_TRUNK" >/dev/null 2>&1 \
    || { _control_did_not_run "add the staging worktree"; finish "$L"; teardown; return; }
  cl="$wt/$KU_CHECKLIST_REL"
  _ku_run up --into "$wt"
  [ "$(_ku_rc up)" = 0 ] && [ -f "$cl" ] || { cf "staging exited $(_ku_rc up) or wrote no checklist: $(_ku_out up)"; finish "$L"; teardown; return; }
  rm -f "$wt/dropped.txt"   # the upgrade's own removal, made in the worktree as the checklist asks
  printf 'code2\n' > "$wt/src/code-mod.txt"; rm -f "$wt/src/code-del.txt"; printf 'new\n' > "$wt/src/code-new.txt"   # code the seat lands by another route

  _ku_recipe() {   # <message> — the recipe's sh block with its blanks filled, run in the worktree; leaves rc in $rc and output in $out
    local r="$recipe"
    r="${r//<your role>/$SB_ROLE}"; r="${r//<what this landing is>/$1}"; r="${r//<remote>/origin}"; r="${r//<trunk>/$SB_TRUNK}"
    rc=0; out="$( cd "$wt" && env -u MSG_OK KIT_PROGRESS_DIR="$rec" bash -c "$r" 2>&1 )" || rc=$?
  }
  _ku_recipe "Stage the kit 0.2.0 upgrade"
  [ "$rc" -eq 0 ] || { cf "the first landing failed ($rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  printf '%s\n' "$out" | grep -F 'Deleted:' | grep -F 'dropped.txt' >/dev/null \
    || cf "(a) the first landing did not print a Deleted: line naming dropped.txt: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  _ku_other_lands() {   # <shell commands run in a checkout of the trunk> — another seat lands them as one commit
    [ -d "$other" ] || git clone --no-local -q "$SB_ORIGIN" "$other" >/dev/null 2>&1
    git -C "$other" pull -q --ff-only origin "$SB_TRUNK" >/dev/null 2>&1
    ( cd "$other" && eval "$1" ) >/dev/null 2>&1 \
      && git -C "$other" add -A >/dev/null 2>&1 \
      && git -C "$other" -c user.name=other -c user.email=other@example.invalid commit -qm "another seat's landing" >/dev/null 2>&1 \
      && git -C "$other" push -q origin "HEAD:$SB_TRUNK" >/dev/null 2>&1 \
      || { _control_did_not_run "land another seat's change on the trunk from a second checkout"; return 1; }
  }
  _ku_other_lands "printf 'theirs\n' > notes/landed-meanwhile.md; git rm -q notes/gone.md; printf 'l1\n' > notes/keep.md" || { finish "$L"; teardown; return; }
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  _ku_recipe "Mark the kit 0.2.0 upgrade checklist"
  [ "$rc" -eq 0 ] || cf "the second landing failed ($rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _ku_other_lands "printf 'theirs\n' > 'notes/landed meanwhile two.md'" || { finish "$L"; teardown; return; }
  printf 'handoff\n' > "$wt/upgrade-handoff.md"
  _ku_recipe "Hand off the kit 0.2.0 upgrade"
  [ "$rc" -eq 0 ] || cf "(a) the third landing failed ($rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Deleted:' >/dev/null && cf "(a) the third landing printed a Deleted: line: $(printf '%s' "$out" | grep -F 'Deleted:' | tr '\n' '|' | cut -c1-300)"
  printf 'handoff two\n' > "$wt/upgrade-handoff-two.md"
  _ku_recipe "Close the kit 0.2.0 upgrade"
  [ "$rc" -eq 0 ] || cf "(a) the fourth landing failed ($rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Deleted:' >/dev/null && cf "(a) the fourth landing printed a Deleted: line: $(printf '%s' "$out" | grep -F 'Deleted:' | tr '\n' '|' | cut -c1-300)"

  tree="$(git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK")"
  for n in "notes/landed-meanwhile.md" "notes/landed meanwhile two.md"; do
    printf '%s\n' "$tree" | grep -Fx -e "$n" >/dev/null || cf "(b) the trunk lost $n, which another checkout added between two landings"
  done
  printf '%s\n' "$tree" | grep -Fx -e "notes/gone.md" >/dev/null && cf "(b) notes/gone.md, which another checkout deleted between two landings, is back on the trunk"
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:notes/keep.md" 2>/dev/null)" = l1 ] || cf "(b) the trunk's notes/keep.md is not the other checkout's one-line copy: $(git -C "$SB_ORIGIN" show "$SB_TRUNK:notes/keep.md" 2>&1 | tr '\n' '|')"
  [ "$(git -C "$SB_ORIGIN" show "$SB_TRUNK:src/code-mod.txt" 2>/dev/null)" = code ] && printf '%s\n' "$tree" | grep -Fx -e "src/code-del.txt" >/dev/null \
    && ! printf '%s\n' "$tree" | grep -Fx -e "src/code-new.txt" >/dev/null || cf "(c) the trunk's src/ is not as it was: code-mod.txt was edited, code-del.txt removed or code-new.txt added"
  want="$( printf '%s\n' ' D src/code-del.txt' ' M src/code-mod.txt' '?? src/code-new.txt' )"
  [ "$(git -C "$wt" status --porcelain --untracked-files=all | LC_ALL=C sort)" = "$want" ] \
    || cf "(c)/(d) the worktree's pending set is not the three code changes the seat did not land: $(git -C "$wt" status --porcelain --untracked-files=all | tr '\n' '|' | cut -c1-300)"
  for n in upgrade-handoff.md upgrade-handoff-two.md; do
    printf '%s\n' "$tree" | grep -Fx -e "$n" >/dev/null || cf "(d) the trunk does not hold $n, which a landing carried"
  done
  printf '%s\n' "$tree" | grep -Fx -e "dropped.txt" >/dev/null && cf "(d) the file the new kit drops is still on the trunk"
  [ "$(cat "$wt/notes/keep.md" 2>/dev/null)" = l1 ] && [ ! -e "$wt/notes/gone.md" ] || cf "(d) the worktree does not hold the trunk's notes/keep.md and lack notes/gone.md"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — check-board.sh's [g] AND [l] SKIP THE COMMITTED STAGING DIRECTORY AND SAY HOW MANY FILES.
#
# Built in the seat's order: an adopted tree, the upgrade staged into it and its .kit-upgrade/
# committed on the trunk, then the board; then the checklist marked, --finish run, the removal
# committed, the board again. While the directory is committed its staged copies carry a citation
# with no entry in the register ([l]) and a DELETE-IF-UNUSED header ([g]); neither belongs to the
# project yet. Each arm names the staged files it skipped, only while there are some.
# =============================================================================
case_check_board_skips_the_committed_staging_directory() {
  cf_reset
  make_sandbox
  local L="check-board.sh arms [g] and [l] skip the committed staging directory, say how many staged files each skipped, and say nothing once --finish has removed it"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_ELSE="$SB_TMP/elsewhere"
  mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old
  _ku_kit "$KU_NEW" 0.2.0 new
  # The new kit's copies of the two files the project edited: one a DELETE-IF-UNUSED member citing
  # an id the register lacks, one a REPLACE member.
  printf '<!-- KIT-DISPOSITION: DELETE-IF-UNUSED -->\nb2 [decision: D-9999]\n' > "$KU_NEW/b.txt"
  printf '<!-- KIT-DISPOSITION: REPLACE -->\nd2\n' > "$KU_NEW/d.txt"
  cp "$REAL_SCRIPTS/lib/"*.sh "$KU_NEW/scripts/lib/"
  _ku_manifest "$KU_NEW"
  cp -R "$KU_OLD/." "$SB_WORK/"
  printf 'b1 mine\n' > "$SB_WORK/b.txt"; printf 'd1 mine\n' > "$SB_WORK/d.txt"
  # A lived project with a register: [g] runs only on a tree that has started, [l] needs an entry to resolve against.
  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" >> "$SB_WORK/scripts/config.sh"
  local reg regpath regmark
  reg="$(cb_default REGISTERS)"; regpath="${reg%%|*}"; regmark="$(printf '%s' "$reg" | awk -F'|' '{print $2}')"
  mkdir -p "$SB_WORK/$(dirname "$regpath")"
  printf '# DECISIONS\n## A. First bucket\n%sD-01 — first\n\n## Retired ids\n\n`<none yet>`\n\n## Findings\n' "$regmark" > "$SB_WORK/$regpath"
  publish_sandbox
  local out gsec lsec want members f
  _ku_arm() { printf '%s\n' "$out" | awk -v a="$1" 'index($0, "[" a "] ")==1{f=1; print; next} f && /^(\[[a-z0-9]+\]|──)/{exit} f'; }

  _ku_run up --into "$SB_WORK"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] stage the upgrade" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  want="$(git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK" | grep -c '^\.kit-upgrade/' || true)"
  members=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    git -C "$SB_ORIGIN" show "$SB_TRUNK:$f" | sed -n '1,12p' | grep -E 'KIT-DISPOSITION:[[:space:]]*(REPLACE|DELETE-IF-UNUSED)' >/dev/null && members=$((members + 1))
  done <<KU_STAGED_EOF
$(git -C "$SB_ORIGIN" ls-tree -r --name-only "$SB_TRUNK" | grep '^\.kit-upgrade/' || true)
KU_STAGED_EOF
  [ "${want:-0}" -gt "$members" ] && [ "$members" -gt 1 ] || _control_did_not_run "commit the staged .kit-upgrade/ to the trunk"
  out="$(cb_run)"
  gsec="$(_ku_arm g)"; lsec="$(_ku_arm l)"
  [ -n "$gsec" ] && [ -n "$lsec" ] || _control_did_not_run "find arms [g] and [l] in the board's output"
  printf '%s\n' "$gsec" | grep -F '.kit-upgrade/files' >/dev/null \
    && cf "[g] lists a staged copy: $(printf '%s\n' "$gsec" | grep -F '.kit-upgrade/files' | tr '\n' '|' | cut -c1-250)"
  printf '%s\n' "$lsec" | grep -F 'D-9999' >/dev/null \
    && cf "[l] reports the staged copy's citation: $(printf '%s\n' "$lsec" | grep -F 'D-9999' | tr '\n' '|' | cut -c1-250)"
  printf '%s\n' "$gsec" | grep -F "skipped $members staged file(s) in .kit-upgrade/" >/dev/null \
    || cf "[g] does not name its $members skipped staged members: $(printf '%s\n' "$gsec" | grep -E 'measured:|DID NOT RUN' | tr '\n' '|' | rev | cut -c1-250 | rev)"
  printf '%s\n' "$lsec" | grep -F "skipped $want staged file(s) in .kit-upgrade/" >/dev/null \
    || cf "[l] does not name its $want skipped staged files: $(printf '%s\n' "$lsec" | grep -E 'population:|no register' | tr '\n' '|' | rev | cut -c1-250 | rev)"

  # Marked, finished and the removal committed: no directory, no count.
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$SB_WORK/$KU_CHECKLIST_REL" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$SB_WORK/$KU_CHECKLIST_REL"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] mark the upgrade" >/dev/null 2>&1
  _ku_run fin --finish --into "$SB_WORK"
  [ "$(_ku_rc fin)" = 0 ] || cf "--finish refused the marked checklist: $(_ku_out fin)"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[PM] finish the upgrade" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F 'staged file(s)' >/dev/null && cf "a skip count survives --finish: $(printf '%s\n' "$out" | grep -F 'staged file(s)' | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — process/UPGRADE-SEAT.md NAMES THE ROUTE THE CASE ABOVE WALKS.
#
# A step the mechanism supports but the brief does not say is a step no seat takes: the brief names
# register-commit.sh as the landing, and puts the hat in the main checkout the session started in
# (the editor gate reads only that checkout). The old sentence offering either place is absent.
# =============================================================================
case_upgrade_seat_brief_names_the_trunk_route() {
  cf_reset
  local L="process/UPGRADE-SEAT.md lands by scripts/register-commit.sh, puts the hat in the main checkout the session started in, and gives a stopped seat's finish card the closing steps; step 4 waits for the self-test inside the turn and records its tally"
  local doc="$REAL_REPO_ROOT/process/UPGRADE-SEAT.md" flat
  if [ ! -f "$doc" ]; then
    if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "process/UPGRADE-SEAT.md is not in this project"
    else cf "process/UPGRADE-SEAT.md is not in this kit"; finish "$L"; fi
    return
  fi
  flat="$(tr '\n' ' ' < "$doc" | tr -s ' ')"
  case "$flat" in *"./scripts/register-commit.sh --role"*) : ;; *) cf "the brief does not give the register-commit.sh landing command" ;; esac
  case "$flat" in *"hat in the main checkout this session started in"*) : ;; *) cf "the brief does not put the hat in the main checkout the session started in" ;; esac
  case "$flat" in *"that card carries the closing steps"*"newer handoff"*) : ;; *) cf "the stopped section does not put the closing steps, newer handoff included, in the card it mints" ;; esac
  case "$flat" in *"longer than one tool call"*"wait for it to finish inside the same turn"*"ever end the turn on a statement"*) : ;; *) cf "step 4 does not say the self-test outlives one tool call, to wait for it inside the same turn, and not to end the turn on a statement" ;; esac
  case "$flat" in *"tally"*"handoff"*) : ;; *) cf "the brief does not put the self-test's tally in the handoff" ;; esac
  case "$flat" in *"3. **Work the checklist"*"only a person can do"*"mark the item"*"4. **Verify"*) : ;; *) cf "step 3, which --finish's refusal names, does not say what to do with an act only a person can do" ;; esac
  case "$flat" in *"worktree or the main checkout"*) cf "the brief still offers the hat in either the worktree or the main checkout" ;; esac
  finish "$L"
}

# =============================================================================
# CASE — TWO SAME-VERSION UPGRADES WITH REAL WORK EACH ARCHIVE AND FINISH, UNDER NAMES THAT DO NOT COLLIDE.
#
# At an unchanged kit version a run with work (a file the kit changed) is staged, marked, finished and archived as
# process/upgrades/<V>-to-<V>.md. A second such run is a different upgrade: it archives beside the first under the
# next free name <V>-to-<V>-2.md, and a third under -3. Nothing earlier is overwritten and no --finish is refused.
# =============================================================================
case_two_same_version_upgrades_with_real_work_archive_under_different_names() {
  cf_reset
  make_sandbox
  local L="at an unchanged kit version, --finish archives each real-work upgrade under its own name (<V>-to-<V>.md, then -2, then -3), overwrites no earlier archive and refuses none"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.1.0
  local n want a="$KU_T/process/upgrades" cl="$KU_T/$KU_CHECKLIST_REL"
  for n in 1 2 3; do
    printf 'a-round-%s\n' "$n" > "$KU_NEW/a.txt"; _ku_manifest "$KU_NEW"
    _ku_run "up$n" --into "$KU_T"
    [ "$(_ku_rc "up$n")" = 0 ] && [ -f "$cl" ] || { cf "(round $n) the run did not stage: rc $(_ku_rc "up$n"): $(_ku_out "up$n")"; break; }
    sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
    git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark $n" >/dev/null 2>&1
    _ku_run "fin$n" --finish --into "$KU_T"
    [ "$(_ku_rc "fin$n")" = 0 ] || { cf "(round $n) --finish exited $(_ku_rc "fin$n"): $(_ku_out "fin$n")"; break; }
    want="process/upgrades/0.1.0-to-0.1.0.md"; [ "$n" = 1 ] || want="process/upgrades/0.1.0-to-0.1.0-$n.md"
    [ -f "$KU_T/$want" ] || cf "(round $n) no archive at $want: $(ls "$a" 2>/dev/null | tr '\n' ' ')"
    grep -F -- "$want" "$SB_TMP/fin$n.out" >/dev/null || cf "(round $n) --finish's output does not name $want: $(_ku_out "fin$n")"
    git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "finish $n" >/dev/null 2>&1
  done
  [ "$(ls "$a" 2>/dev/null | wc -l | tr -d ' ')" = 3 ] || cf "expected three archives, found: $(ls "$a" 2>/dev/null | tr '\n' ' ')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN .kit-upgrade/arrived RECORD AN OLDER KIT'S KILLED RUN LEFT IS DISCARDED, NOT COUNTED.
#
# Older kits wrote .kit-upgrade/arrived before their first file and counted from it. This kit writes and reads none, so a
# tree a killed older run left must not be taken for work, and the record must not outlive the run that finds it.
# =============================================================================
case_an_arrived_record_an_older_kit_left_is_discarded() {
  cf_reset
  make_sandbox
  local L="a tree whose every file is current but for a .kit-upgrade/arrived record an older kit's killed run left is answered 'Nothing to do', and the record is removed"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.1.0
  cp "$KU_T/process/KIT-MANIFEST" "$SB_TMP/old-manifest"
  cp -R "$KU_NEW/." "$KU_T/"; rm -f "$KU_T/c.txt"; cp "$SB_TMP/old-manifest" "$KU_T/process/KIT-MANIFEST"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "every file current" >/dev/null 2>&1
  mkdir -p "$KU_T/.kit-upgrade"; printf 'V\t0.1.0\nR\ta.txt\nA\te.txt\n' > "$KU_T/.kit-upgrade/arrived"
  _ku_run stale --into "$KU_T"
  [ "$(_ku_rc stale)" = 0 ] || cf "the run exited $(_ku_rc stale): $(_ku_out stale)"
  grep -F -- 'Nothing to do' "$SB_TMP/stale.out" >/dev/null || cf "a record of files no longer in play was taken for work: $(_ku_out stale)"
  [ ! -e "$KU_T/.kit-upgrade/arrived" ] || cf "the stale arrived record was left in the tree"
  [ ! -e "$KU_T/$KU_CHECKLIST_REL" ] || cf "the run wrote a checklist for nothing"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE FABRICATED NEW KIT CARRIES EVERY LIBRARY kit-upgrade.sh SOURCES AT START.
#
# The list is read from the script's own unconditional `. "$SCRIPT_DIR/lib/…"` lines, so a library it
# gains is one the fixture must carry. With an open card in the tree, the run must read its id from the
# card (a missing card-field.sh falls back to the file's name) and print no shell error.
# =============================================================================
case_the_upgrade_fixture_carries_the_libraries_the_script_sources_unconditionally_at_start() {
  cf_reset
  make_sandbox
  local L="the fabricated new kit carries every library kit-upgrade.sh sources unconditionally, and a run over an open card reads its id from the card and prints no shell error"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local l n=0 cl
  _ku_pair 0.1.0 0.2.0
  while IFS= read -r l; do
    n=$((n + 1))
    [ -f "$KU_NEW/scripts/lib/$l" ] || cf "the fabricated new kit lacks scripts/lib/$l, which kit-upgrade.sh sources at start"
  done < <(sed -n 's/^\. "\$SCRIPT_DIR\/lib\/\([^"]*\)"$/\1/p' "$REAL_SCRIPTS/kit-upgrade.sh")
  [ "$n" -gt 0 ] || cf "read no sourced library from kit-upgrade.sh; the reader no longer matches its source lines"
  git -C "$KU_T" branch -M main >/dev/null 2>&1
  _ku_card in_progress ROTA-001 feat/one 'forks: none' noqa
  cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  grep -E 'No such file|not found' "$SB_TMP/up.out" >/dev/null && cf "the run printed a shell error: $(grep -E 'No such file|not found' "$SB_TMP/up.out" | head -2 | tr '\n' '|')"
  grep -F 'open card ROTA-001 (in_progress)' "$cl" >/dev/null \
    || cf "no item names the open card by its id: $(grep -F ROTA "$cl" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — EVERY SHIPPED `Verify:` LINE EXITS 0 ON A GRADUATED PROJECT (process/contracts/kit-upgrade.md § 7).
# `--finish` runs a released line against the kit the project has NOW, so a later change to what a script prints can
# break it, and an upgrade from before that release then never finishes. The lines are read from the notes and the
# shipped history by kit-upgrade.sh's own notes_items (extracted at run time), and each runs under bash in the top level
# of a project built from this tree as shipped: kit-init, the blanks filled, the adapter built, the DELETE-IF-UNUSED
# members recorded, a PRD and a card past QA. Controls: the report reads graduation COMPLETE, and every `  Verify:` line
# in the two files is one the reader read.
# =============================================================================
case_every_shipped_verify_line_passes_on_a_graduated_tree() {
  cf_reset
  local L="every Verify: line of the notes and the shipped history exits 0 on a graduated project built from this tree"
  local signal; signal="$(_tree_has_lived)"
  if [ -n "$signal" ]; then skp_lived "$L" "this project has lived ($signal), so no new graduated project can be built from its AGENTS.md and PROJECT.md"; return; fi
  if ! has_kit_init || ! has_issue_template; then skp "$L" "scripts/kit-init.sh or the issue template is absent, so no project can be taken through day one"; return; fi
  if [ ! -f "$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" ] || [ ! -f "$REAL_REPO_ROOT/process/KIT-RELEASE-HISTORY.md" ] \
    || [ ! -f "$REAL_REPO_ROOT/process/templates/AGENTS-adapter.template.md" ]; then
    skp "$L" "the release notes, the release history or the adapter template is absent from this tree"; return
  fi

  # The project is this tree as shipped, not the neutralized sandbox: the lines judge shipped files.
  SB_TMP="$(_tmp_make d kit-sandbox)"; _scratch_register "$SB_TMP"; SB_ORIGIN="$SB_TMP/origin.git"; SB_WORK="$SB_TMP/graduated"
  mkdir -p "$SB_WORK" && cp -R "$REAL_REPO_ROOT/." "$SB_WORK/" \
    || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: could not copy this tree"
  rm -rf "$SB_WORK/.git" "$SB_WORK/.kanban-wt" "$SB_WORK/.kanban-wt.lock" "$SB_WORK/.progress-records" "$SB_WORK/.kit"
  git init --bare "$SB_ORIGIN" >/dev/null 2>&1; git -C "$SB_ORIGIN" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1
  git init "$SB_WORK" >/dev/null 2>&1; git -C "$SB_WORK" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" config user.email "test@sandbox.invalid" >/dev/null 2>&1
  git -C "$SB_WORK" config user.name "Sandbox Test" >/dev/null 2>&1
  git -C "$SB_WORK" config commit.gpgsign false >/dev/null 2>&1
  printf '#!/bin/sh\nexit 0\n' > "$SB_WORK/scripts/gate.sh" && chmod +x "$SB_WORK/scripts/gate.sh"
  # The packs as shipped: the harness runs on a tree after `pack.sh unpack --all`, which a released line may refuse.
  local pk out rc
  for pk in "$SB_WORK"/packs/*.kitpack; do
    [ -f "$pk" ] || continue
    pk="${pk##*/}"
    out="$( cd "$SB_WORK" && ./scripts/pack.sh remove "${pk%.kitpack}" 2>&1 )" \
      || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: pack.sh remove ${pk%.kitpack} failed: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  done
  publish_sandbox

  local SB_PREFIX=XYZ   # a project's own prefix: kit-init refuses the shipped placeholder
  out="$( cd "$SB_WORK" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-init.sh --prefix "$SB_PREFIX" --trunk "$SB_TRUNK" --gate-command ./scripts/gate.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: kit-init exited $rc: $(printf '%s' "$out" | tail -5 | tr '\n' '|')"
  sandbox_hat_declare
  # SEED's day-one blanks, each in the shape arm [g] reads.
  # Read as one text: [g] counts a blank wrapped over lines too.
  perl -0777 -i -pe '@p = split /(<!--.*?-->)/s; for my $q (@p) { next if $q =~ /^<!--/; $q =~ s{<([a-z](?:[^<>\n]|\n(?![ \t]*\n))*)>}{ $1 =~ m{://} ? "<$1>" : "FIXTURE" }ge } $_ = join "", @p;' "$SB_WORK/PROJECT.md"
  # The question channel as a graduated project declares it: a directory. The generic fill makes it one file, which a
  # released line has an upgrader migrate off, so it would fail here on a fixture no correctly adopted tree matches.
  perl -i -pe 's{^(- \*\*Their channel:\*\* )`FIXTURE`}{$1`dev/questions/`}' "$SB_WORK/PROJECT.md"
  ( . "$SB_WORK/scripts/lib/pm-field.sh" \
    && kit_pm_channel_dir "$SB_WORK" "$(kit_pm_channel_token "$(kit_pm_field '\\*\\*Their channel:\\*\\*' "$SB_WORK/PROJECT.md")")" ) >/dev/null 2>&1 \
    || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: the question channel is not one the kit's reader takes for a directory"
  perl -0777 -pe 's/<!--.*?-->\n?//gs; s{<([^<>\s][^<>]*)>}{ $1 =~ m{://} ? "<$1>" : "FIXTURE" }ge' \
    "$SB_WORK/process/templates/AGENTS-adapter.template.md" > "$SB_WORK/AGENTS.md"
  printf '# fixture\n\nHow it is developed: [AGENTS.md](AGENTS.md).\n' > "$SB_WORK/README.md"
  _cb_g_declare_empty_seams
  perl -i -pe 's/^# FILL ME\..*$/# This project has none yet./' "$SB_WORK/.gitignore" "$SB_WORK/.env.example"
  _cb_g_discharge_delete_if_unused
  _cb_g_seed_prd
  _cb_g_seed_landed_card qa_complete
  _cb_g_plant_agent_pass
  publish_sandbox
  out="$(cb_run)"
  printf '%s\n' "$out" | _cb_g_section | grep 'graduation COMPLETE' >/dev/null \
    || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: the built project is not graduated: $(printf '%s\n' "$out" | _cb_g_section | grep -v '✓' | tr '\n' '|' | cut -c1-600)"

  local fn="$SB_TMP/notes-items.sh" notes="$SB_WORK/process/KIT-RELEASE-NOTES.md" hist="$SB_WORK/process/KIT-RELEASE-HISTORY.md" rows want got=0 who cmd v
  sed -n '/^notes_items() {/,/^}/p' "$SB_WORK/scripts/kit-upgrade.sh" > "$fn"
  [ -s "$fn" ] || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: scripts/kit-upgrade.sh has no notes_items reader to extract"
  rows="$( . "$fn"; notes_items "$notes" "$hist" | awk -F'\t' '$5 != "" { printf "[%s] item %s: %s\037%s\n", $1, $2, substr($3, 1, 90), $5 }' )"
  want="$(cat "$notes" "$hist" | grep -c '^  Verify:' || true)"
  while IFS=$'\037' read -r who cmd; do   # not \001: bash 3.2 uses it for its own quoting
    [ -n "$cmd" ] || continue
    got=$((got + 1))
    v="$( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR -u CLAUDE_PROJECT_DIR bash -c "$cmd" </dev/null 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "$who: its Verify: line exits $rc on a graduated project$([ -z "$v" ] || printf ' (%s)' "$(printf '%s' "$v" | tr '\n' '|' | cut -c1-200)")"
  done <<VERIFY_ROWS
$rows
VERIFY_ROWS
  [ "$got" -gt 0 ] || _fixture_die "case_every_shipped_verify_line_passes_on_a_graduated_tree: no Verify: line was read, so a pass would say nothing"
  [ "$got" -eq "$want" ] || cf "the notes and the history carry $want Verify: line(s) and notes_items read $got: a line it does not read is never run at --finish"
  finish "$L"
  teardown
}

# _vl_row <line> <want: 0 or 1> <row's name> [<text the output must hold>] — runs a Verify: line as `--finish` does (its own bash, the project's root, no stdin) and reports a wrong status or a missing text; VL_OUT is its output.
_vl_row() {
  local rc=0
  VL_OUT="$( cd "$SB_WORK" && env -u KIT_PROGRESS_DIR -u CLAUDE_PROJECT_DIR bash -c "$1" </dev/null 2>&1 )" || rc=$?
  [ "$rc" -eq "$2" ] || cf "$3: exit $rc, want $2: $(printf '%s' "$VL_OUT" | tr '\n' '|' | cut -c1-250)"
  [ -z "${4:-}" ] || case "$VL_OUT" in *"$4"*) ;; *) cf "$3: the output does not say '$4': $(printf '%s' "$VL_OUT" | tr '\n' '|' | cut -c1-250)" ;; esac
}

# =============================================================================
# CASE — THE Verify: LINE FOR A RECORD A QA VERDICT CITES READS THE PROJECT'S OWN REMOTE, AND AGREES WITH THE LANDING.
# `--finish` refuses while the line fails, so on a project whose publication remote is not named origin (KWT_REMOTE) a line that reads origin refuses a
# sound upgrade and prints a route that cannot work. Each state on origin and on upstream:
#   (a) a dev_complete/ card whose cited record is on the trunk, and one whose own branch commits it: 0;  (b) a card whose record is committed nowhere: 1, naming it and the command that reads as the landing does;
#   (c) the same card, its branch on the remote only: 1; and (h) the route it prints (never an artifact row, which is read at the trunk too), run: 0;
#   (i) a slice in progress/subtasks/<parent>/dev_complete/ whose record is committed nowhere: 1, naming the slice;
#   (d) upstream, KWT_REMOTE not exported: 1, naming KWT_REMOTE;  (e) upstream, its trunk never fetched: 1, and the printed route, run, clears it;  (f) no remote at all: 0;
#   (g) it leaves no progress record in the project.
# =============================================================================
case_the_cited_record_verify_line_reads_the_projects_own_remote() {
  cf_reset
  local L="the Verify: line for a record a QA Verdict cites exits 0 when the record is on the trunk or in the card's own branch commits and 1 when neither holds it, with the remote named origin or upstream, and its route for an unknown trunk works"
  [ -n "$(notes_files)" ] || { skp_lived "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  local line item="- **Commit where the landing reads it every record an in-flight card" ok="$SB_PREFIX-771" bad="$SB_PREFIX-772" own="$SB_PREFIX-773" id c r route slice
  line="$(notes_verify_line "$item")" || line=""
  if [ -z "$line" ]; then
    if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "neither process/KIT-RELEASE-NOTES.md nor process/KIT-RELEASE-HISTORY.md carries the item"; return; fi
    cf "(prereq) neither the notes nor the history carries a Verify: line under the item on cited records"; finish "$L"; return
  fi
  make_sandbox
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS '  "src/*"'
  for id in "$ok" "$bad" "$own"; do
    seed_issue dev_complete "$id" rec chore "A card that cites a record" "feature/$id"
    c="$SB_WORK/progress/dev_complete/$id-rec.md"
    KIT_ROW="| AC1 | PASS | file:line | dev/evidence/$id/run.txt:1 \"the run printed ten\" |" perl -i -pe 's/^\| AC1 \| PASS \|.*$/$ENV{KIT_ROW}/' "$c"
    grep -qF "dev/evidence/$id/run.txt:1" "$c" || _fixture_die "${FUNCNAME[0]}: the row of $id was not planted"
  done
  slice="$(_seed_subtask "$ok" s1 dev_complete rec "A slice that cites a record" "feature/$ok-s1")"; slice="${slice#"$SB_WORK/"}"
  KIT_ROW="| AC1 | PASS | file:line | dev/evidence/$ok-s1/run.txt:1 \"the run printed ten\" |" perl -i -pe 's/^\| AC1 \| PASS \|.*$/$ENV{KIT_ROW}/' "$SB_WORK/$slice"
  grep -qF "dev/evidence/$ok-s1/run.txt:1" "$SB_WORK/$slice" || _fixture_die "${FUNCNAME[0]}: the slice's row was not planted in $slice"
  mkdir -p "$SB_WORK/dev/evidence/$ok"; printf 'the run printed ten\n' > "$SB_WORK/dev/evidence/$ok/run.txt"
  publish_sandbox
  for id in "$ok" "$bad" "$own" "$ok-s1"; do
    git -C "$SB_WORK" checkout -q -b "feature/$id" "$SB_TRUNK" 2>/dev/null
    case "$id" in "$bad"|"$ok-s1") ;; *) mkdir -p "$SB_WORK/dev/evidence/$id"; printf 'the run printed ten\n' > "$SB_WORK/dev/evidence/$id/run.txt" ;; esac
    git -C "$SB_WORK" add -A; sbcommit -m "[Dev] $id: the run" --allow-empty --quiet >/dev/null 2>&1
    git -C "$SB_WORK" push -q origin "feature/$id" >/dev/null 2>&1; git -C "$SB_WORK" checkout -q "$SB_TRUNK" 2>/dev/null
  done
  mv "$SB_WORK/progress/dev_complete/$bad-rec.md" "$SB_TMP/bad.md"; mv "$SB_WORK/$slice" "$SB_TMP/slice.md"
  for r in origin upstream; do
    [ "$r" = origin ] || git -C "$SB_WORK" remote rename origin upstream >/dev/null 2>&1
    git -C "$SB_WORK" rev-parse -q --verify "refs/remotes/$r/$SB_TRUNK" >/dev/null || _fixture_die "${FUNCNAME[0]}: $r/$SB_TRUNK does not resolve"
    c="export KWT_REMOTE=$r; $line"
    _vl_row "$c" 0 "(a) $r, one record on the trunk and one on its card's branch"
    cp "$SB_TMP/bad.md" "$SB_WORK/progress/dev_complete/$bad-rec.md"
    _vl_row "$c" 1 "(b) $r, a record committed nowhere" "$bad"
    case "$VL_OUT" in *"$ok"*|*"$own"*) cf "(b) $r: the line names a card whose record the landing reads: $VL_OUT" ;; esac
    case "$VL_OUT" in *artifact*) cf "(h) $r: the line offers an artifact row, which is read at the trunk too: $VL_OUT" ;; esac
    case "$VL_OUT" in *"read-verdict.sh --branch"*) ;; *) cf "(b) $r: the line does not name the command that reads as the landing does: $VL_OUT" ;; esac
    git -C "$SB_WORK" branch -q -m "feature/$bad" "aside-$r"
    _vl_row "$c" 1 "(c) $r, the branch on the remote only" "$bad"
    git -C "$SB_WORK" branch -q -m "aside-$r" "feature/$bad"; rm -f "$SB_WORK/progress/dev_complete/$bad-rec.md"
  done
  # (i) the slice, then (h) the printed route for the card and the slice: each record committed to the trunk and pushed
  _vl_row "export KWT_REMOTE=upstream; $line" 0 "(i premise) neither the card nor the slice is there"
  cp "$SB_TMP/slice.md" "$SB_WORK/$slice"
  _vl_row "export KWT_REMOTE=upstream; $line" 1 "(i) a slice whose record is committed nowhere" "$ok-s1"
  cp "$SB_TMP/bad.md" "$SB_WORK/progress/dev_complete/$bad-rec.md"
  for id in "$bad" "$ok-s1"; do mkdir -p "$SB_WORK/dev/evidence/$id"; printf 'the run printed ten\n' > "$SB_WORK/dev/evidence/$id/run.txt"; git -C "$SB_WORK" add "dev/evidence/$id"; done
  sbcommit -m "[QA] the records" --quiet >/dev/null 2>&1; git -C "$SB_WORK" push -q upstream "$SB_TRUNK" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the records were not pushed"
  _vl_row "export KWT_REMOTE=upstream; $line" 0 "(h) after the printed route"
  _vl_row "unset KWT_REMOTE; $line" 1 "(d) the remote is upstream and KWT_REMOTE is not exported" "KWT_REMOTE"
  git -C "$SB_WORK" remote set-head upstream --delete >/dev/null 2>&1; git -C "$SB_WORK" update-ref -d "refs/remotes/upstream/$SB_TRUNK"
  _vl_row "export KWT_REMOTE=upstream; $line" 1 "(e) upstream's trunk was never fetched"
  route="$(printf '%s\n' "$VL_OUT" | sed -n 's/.*else \(git fetch .*\) <trunk>;.*/\1/p')"
  { [ -n "$route" ] && ( cd "$SB_WORK" && bash -c "$route $SB_TRUNK" ) >/dev/null 2>&1; } || cf "(e) the printed route does not run: '$route'"
  _vl_row "export KWT_REMOTE=upstream; $line" 0 "(e) after the printed route"
  git -C "$SB_WORK" remote remove upstream
  _vl_row "unset KWT_REMOTE; $line" 0 "(f) no remote at all"
  [ -z "$(ls "$SB_WORK/.progress-records" 2>/dev/null)" ] || cf "(g) the line left a progress record in the project"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE Verify: LINES FOR A COPIED UNATTENDED PROFILE ASK FOR WHAT THEIR ITEMS ASK FOR, NO MORE AND NO LESS.
# Each state is the shipped profile with lines taken out, as .claude/settings.unattended.json:
#   git mv item: (a) every rule: 0; (b) a listed rule missing beside its Edit deny: 1, naming it; (c) a path the copy denies no Edit of needs no rule: 0; (d) the item's own text lists every rule the line can ask for;
#   push item: (e) every change made: 0; (f) every push allowed: 1; (g) no `**/scripts/` deny: 1; (h) no qa-gate.sh Edit deny: 1; (i) a guard file whose bare deny was removed: 0;
#   both: (j) no copy at all: 0; (k) config.sh guarded under ask, not deny: 0;
#   push item: (l) the Edit rule of qa-gate.sh under allow, not deny: 1, naming it.
# =============================================================================
case_the_unattended_profile_verify_lines_ask_for_what_their_items_ask() {
  cf_reset
  local L="the Verify: lines for a copied unattended profile fail each change their items ask for that the copy lacks, and pass a copy that made them or denies no edit of the path"
  local ex="$REAL_REPO_ROOT/.claude/settings.unattended.json.example" mv push head f m wire
  local wire_item='- **If you keep a copy of the unattended profile, add to its `deny` list'
  [ -f "$ex" ] || { skp "$L" ".claude/settings.unattended.json.example is absent from this tree"; return; }
  [ -n "$(notes_files)" ] || { skp_lived "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  mv="$(notes_verify_line '- **If you keep a copy of the unattended profile, add a `git mv` deny')" || mv=""
  push="$(notes_verify_line '- **If you keep a copy of the unattended profile, narrow its push rule')" || push=""
  if [ -z "$mv" ] || [ -z "$push" ]; then
    if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "process/KIT-RELEASE-NOTES.md and process/KIT-RELEASE-HISTORY.md do not carry both items"; return; fi
    cf "(prereq) a profile item carries no Verify: line"; finish "$L"; return
  fi
  make_sandbox; mkdir -p "$SB_WORK/.claude"; f="$SB_WORK/.claude/settings.unattended.json"
  _vl_row "$mv" 0 "(j) git mv item, no copy"; _vl_row "$push" 0 "(j) push item, no copy"
  cp "$ex" "$f"
  _vl_row "$mv" 0 "(a) the shipped profile"; _vl_row "$push" 0 "(e) the shipped profile"
  grep -vF '"Bash(git mv *scripts/lib/qa-gate.sh*)"' "$ex" > "$f"
  _vl_row "$mv" 1 "(b) no git mv deny of qa-gate.sh" 'Bash(git mv *scripts/lib/qa-gate.sh*)'
  _vl_row "$push" 1 "(h) no git mv deny of qa-gate.sh" 'Bash(git mv *scripts/lib/qa-gate.sh*)'
  grep -vF '"Bash(git mv *scripts/hooks/*)"' "$ex" > "$f"; _vl_row "$mv" 1 "(b) no git mv deny of the hooks" 'Bash(git mv *scripts/hooks/*)'
  grep -vE '"(Edit\(\./|Bash\(git mv \*)\.env' "$ex" > "$f"; _vl_row "$mv" 0 "(c) neither an Edit deny nor a git mv deny of the .env files"
  head="$(notes_item_head '- **If you keep a copy of the unattended profile, add a `git mv` deny')$(notes_item_head "$wire_item")"
  while IFS= read -r m; do
    case "$head" in *"$m"*) ;; *) cf "(d) the item's text does not list $m, a rule the shipped profile holds" ;; esac
  done <<EOF
$(grep -o '"Bash(git mv \*[^"]*)"' "$ex")
EOF
  wire="$(notes_verify_line "$wire_item")" || wire=""
  if [ -n "$wire" ]; then
    cp "$ex" "$f"; _vl_row "$wire" 0 "(m) the shipped profile"
    grep -vF '"Edit(.agents/hooks.json)"' "$ex" > "$f"; _vl_row "$wire" 1 "(m) no Edit deny of Antigravity's hook file" 'Edit(.agents/hooks.json)'
    grep -vF '"Bash(git mv *.codex/config.toml*)"' "$ex" > "$f"; _vl_row "$wire" 1 "(m) no git mv deny of Codex's profile" 'Bash(git mv *.codex/config.toml*)'
    for m in 'Edit(**/.codex/hooks.json)' 'Edit(**/scripts/lib/refuse.sh)' 'Bash(git mv *.agents/ *)' 'Bash(git mv *scripts/lib/hook-json.sh*)'; do
      grep -vF "\"$m\"" "$ex" > "$f"; _vl_row "$wire" 1 "(m) no $m" "$m"
    done
  elif [ -z "$(_tree_has_lived)" ]; then cf "(m) the item of the files that wire an agent carries no Verify: line"
  fi
  sed 's|"Bash(git push origin feature/\*)"|"Bash(git push:*)"|' "$ex" > "$f"; grep -qF '"Bash(git push:*)"' "$f" || _fixture_die "${FUNCNAME[0]}: the wide push rule was not planted"
  _vl_row "$push" 1 "(f) every push allowed" "every push"
  grep -vF '"Edit(**/scripts/' "$ex" > "$f"; _vl_row "$push" 1 "(g) no guard file denied at any depth" 'Edit(**/scripts/'
  grep -vF '"Edit(scripts/lib/qa-gate.sh)"' "$ex" > "$f"; _vl_row "$push" 1 "(h) no Edit deny of qa-gate.sh" 'Edit(scripts/lib/qa-gate.sh)'
  grep -vE '"(Edit\((\*\*/)?|Bash\(git mv \*)scripts/config\.sh' "$ex" > "$f"
  _vl_row "$push" 0 "(i) config.sh left editable"; _vl_row "$mv" 0 "(i) config.sh left editable, git mv item"
  perl -i -pe 's|^(\s*)"allow": \[|$1"ask": [ "Edit(scripts/config.sh)", "Edit(scripts/hooks/**)" ],\n$1"allow": [|' "$f"; grep -qF '"ask": [ "Edit(scripts/config.sh)"' "$f" || _fixture_die "${FUNCNAME[0]}: the ask list was not planted"
  _vl_row "$push" 0 "(k) config.sh under ask, not deny"; _vl_row "$mv" 0 "(k) config.sh under ask, git mv item"
  perl -0pe 's|"Edit\(scripts/lib/qa-gate\.sh\)",\s*||; s|"allow": \[|"allow": [\n      "Edit(scripts/lib/qa-gate.sh)",|' "$ex" > "$f"
  _vl_row "$push" 1 "(l) the Edit rule of qa-gate.sh under allow, not deny" 'Edit(scripts/lib/qa-gate.sh)'
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE Verify: LINES FOR THE QUESTION CHANNEL AND THE GATES TABLE PASS A PROJECT WITH NOTHING TO DO.
#   channel: (a) a line that names no path (`DECLARED NONE`, `none`, `n/a`, a chat room, a URL): 0;  (b) a directory, here, with a trailing /, or a path not here that has no extension: 0;  (c) one file, there or not yet: 1, and --split is offered only for
#   a file that exists;  (d) a line offering two directories, and a directory with a space in its name: 1;  (e) a file in the directory holding two questions: 1, holding one: 0;
#   gates: (f) a one-line table, a `GATES+=` block and an ordinary row whose command holds a `|`: 1, each refused by verify.sh too;  (g) a sound row whose trailing comment holds one, a comment line holding one, and the
#   empty table: 0.
# =============================================================================
case_the_channel_and_gates_verify_lines_pass_a_project_with_nothing_to_do() {
  cf_reset
  local L="the Verify: lines for the question channel and the GATES table exit 1 on a one-file channel, a file of several questions and a gate command holding a |, however the table is laid out, and 0 on a channel that names no path and a | in a comment"
  local chan gates row c want out rc v
  [ -n "$(notes_files)" ] || { skp_lived "$L" "process/KIT-RELEASE-NOTES.md is absent from this tree"; return; }
  chan="$(notes_verify_line "- **If \`PROJECT.md\`'s question channel names one file")" || chan=""
  gates="$(notes_verify_line "- **Move any gate command in \`scripts/verify.sh\`'s \`GATES\` table")" || gates=""
  if [ -z "$chan" ] || [ -z "$gates" ]; then
    if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "process/KIT-RELEASE-NOTES.md and process/KIT-RELEASE-HISTORY.md do not carry both items"; return; fi
    cf "(prereq) the channel item or the GATES item carries no Verify: line"; finish "$L"; return
  fi
  make_sandbox; mkdir -p "$SB_WORK/dev/here" "$SB_WORK/dev/two"; printf '# Question from Dev\n' > "$SB_WORK/dev/here/q.md"; cp "$SB_WORK/dev/here/q.md" "$SB_WORK/dev/old.md"
  printf '# Question from Dev\n\n# Question from QA\n' > "$SB_WORK/dev/two/q.md"
  while IFS='~' read -r want c; do
    printf -- '- **Their channel:** %s\n' "$c" > "$SB_WORK/PROJECT.md"
    _vl_row "$chan" "$want" "(channel) '$c'"
    case "$VL_OUT" in *--split*) case "$c" in *old.md*|*two*) ;; *) cf "(channel) '$c': the line offers to split a file that does not exist: $VL_OUT" ;; esac ;; esac
  done <<'EOF'
0~DECLARED NONE
0~none
0~n/a
0~Slack #dev
0~https://chat.example.com/dev
0~Slack/Teams
0~github.com/acme/app/issues
0~
0~`dev/questions/`, one file per question
0~`dev/here`
0~[`dev/here/`](dev/here/), e-mail/Slack
1~`dev/here/` or `dev/two/`
1~`dev/my questions/`
1~`my notes/questions/`
1~Dev/QA questions go in `dev/here/`
0~The PM/owner reads `dev/here/`, checked daily/weekly
1~`dev/old.md`
1~`dev/new.md`
1~`QUESTIONS.md`
0~`dev/questions`
1~`dev/two/`
EOF
  v="$SB_WORK/scripts/verify.sh"; cp "$v" "$SB_TMP/verify.asis"
  _vl_row "$gates" 0 "(g) the empty table"
  while IFS='~' read -r want row; do
    TABLE="$(printf "$row")" awk '/^GATES=\($/ { print ENVIRON["TABLE"]; skip = 1; next } skip && /^\)/ { skip = 0; next } !skip' "$SB_TMP/verify.asis" > "$v"
    rc=0; out="$( cd "$SB_WORK" && KIT_PROGRESS_DIR="$SB_TMP/rec" bash scripts/verify.sh 2>&1 )" || rc=$?
    case "$want:$out" in 1:*"carries shell syntax"*|0:*) ;; *) cf "(premise) verify.sh does not refuse the table '$row': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
    [ "$want" = 1 ] || [ "$rc" -eq 0 ] || cf "(premise) verify.sh does not pass the table '$row' (exit $rc)"
    _vl_row "$gates" "$want" "(gates) $row"
  done <<'EOF'
1~GATES=("unit|core|echo ok | false")
1~GATES=(\n  "unit|core|echo ok | false"\n)
1~declare -a GATES=(\n  "unit|core|echo ok | false"\n)
1~  GATES=(\n  "unit|core|echo ok | false"\n)
1~GATES=(\n  "unit|core|true"\n)\nGATES+=(\n  "lint|core|echo ok | false"\n)
0~GATES=(\n  "unit|core|true"   # was: pytest | tee log\n)
0~GATES=(\n  # "old|core|echo ok | false"\n  "unit|core|true"\n)
0~GATES=("unit|core|true")
EOF
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A DANGLING SYMBOLIC LINK WHERE AN ADD-ON'S DIRECTORY WAS IS NOT READ AS A DIRECTORY THIS PROJECT REMOVED
#   `[ -d ]` is false for a dangling link, so its files were grouped as a removed add-on's. The link is something the project put there, not a removal.
# =============================================================================
case_kit_upgrade_does_not_group_files_under_a_dangling_link_as_a_removed_addon() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh makes no 'this project removed this add-on's directory' item for a module path that is a dangling symbolic link"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  rm -rf "$KU_OLD" "$KU_NEW" "$KU_T" "$KU_ELSE"; mkdir -p "$KU_ELSE"; _ku_kit "$KU_OLD" 0.1.0 old; _ku_kit "$KU_NEW" 0.2.0 new
  local d v
  for d in "$KU_OLD" "$KU_NEW"; do
    mkdir -p "$d/modules/gone/sub"
    printf 'name: gone\n' > "$d/modules/gone/module.manifest"
    v=1; [ "$d" = "$KU_NEW" ] && v=2
    printf 'a%s\n' "$v" > "$d/modules/gone/a.txt"; printf 'b%s\n' "$v" > "$d/modules/gone/sub/b.txt"
  done
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  rm -rf "$KU_T/modules/gone"; ln -s "$KU_T/nowhere-at-all" "$KU_T/modules/gone"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the project puts a dangling link where the add-on was" >/dev/null 2>&1
  _ku_run up --into "$KU_T"
  local cl="$KU_T/$KU_CHECKLIST_REL"
  [ -f "$cl" ] || cf "(prereq) the run wrote no checklist (exit $(_ku_rc up)): $(_ku_out up | cut -c1-300)"
  if [ -f "$cl" ]; then
    grep -F "this project removed this add-on's directory" "$cl" >/dev/null && cf "a dangling link was read as a removed add-on directory: $(grep -F 'modules/gone' "$cl" | tr '\n' '|' | cut -c1-300)"
  fi
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LONG Verify: COMMAND IS NAMED, NOT PASTED, IN THE CHECKLIST, AND --finish STILL RUNS THE WHOLE PROGRAM FROM THE NEW KIT'S NOTES.
# The checklist is read by a person; an item that pasted a Verify: program of several hundred characters (one entry ran to 939) buried the item. A command
# of up to a hundred characters is still shown as it is; a longer one is replaced by its length and the entry that holds it. The checklist's text is
# never what --finish runs, so the cut changes no check.
#   (a) the long item says "Verify: a command of N characters" and carries none of the command; the short item carries its command whole;
#   (b) the staged notes still hold the whole long command;  (c) --finish refuses while the long command fails, naming that item, and stamps once it passes;
#   ABLATION (named, not run here): VERIFY_SHOWN_MAX in kit-upgrade.sh raised past the long command puts the program back in the checklist, so (a) goes red.
# =============================================================================
case_a_long_verify_command_is_named_in_the_checklist_and_finish_still_runs_it() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh puts a Verify: command of up to a hundred characters in the checklist as it is and names a longer one by its length and the notes entry that holds it, while --finish runs the whole program from the staged notes (refusing while it fails)"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_pair 0.1.0 0.2.0
  local long="[ -f done.txt ]" i
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18; do long="$long && true"; done
  {
    printf '# The process kit — release notes\n\n## [0.2.0] — 2026-01-02\n\n### Action required\n\n'
    printf -- '- **Long item.** Create done.txt.\n  Verify: %s\n\n' "$long"
    printf -- '- **Short item.** Keep marker.txt.\n  Verify: [ -f marker.txt ]\n\n### Added\n\n- **Not an item.**\n'
  } > "$KU_NEW/process/KIT-RELEASE-NOTES.md"
  _ku_manifest "$KU_NEW"
  printf 'here\n' > "$KU_T/marker.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  local cl="$KU_T/$KU_CHECKLIST_REL"
  [ "${#long}" -gt 100 ] || _fixture_die "${FUNCNAME[0]}: the long command is only ${#long} characters"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'item 1: Long item' "$cl" | grep -F "Verify: a command of ${#long} characters" >/dev/null || cf "(a) the long item does not name its command's length: $(grep -F 'item 1' "$cl" | cut -c1-300)"
  grep -F 'item 1: Long item' "$cl" | grep -F '&& true' >/dev/null && cf "(a) the long item still pastes the program: $(grep -F 'item 1' "$cl" | cut -c1-300)"
  grep -F 'item 2: Short item' "$cl" | grep -F 'Verify: [ -f marker.txt ]' >/dev/null || cf "(a) the short item lost its command: $(grep -F 'item 2' "$cl" | cut -c1-300)"
  grep -F "Verify: $long" "$KU_T/.kit-upgrade/KIT-RELEASE-NOTES.md.kit-new" >/dev/null || cf "(b) the staged notes do not hold the whole long command"
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark" >/dev/null 2>&1
  _ku_run fin1 --finish --into "$KU_T"
  [ "$(_ku_rc fin1)" != 0 ] || cf "(c) --finish stamped over a failing long Verify: command"
  grep -F 'item 1: Long item' "$SB_TMP/fin1.out" >/dev/null || cf "(c) the refusal does not name the long item: $(_ku_out fin1)"
  printf 'done\n' > "$KU_T/done.txt"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "do the action" >/dev/null 2>&1
  _ku_run fin2 --finish --into "$KU_T"
  [ "$(_ku_rc fin2)" = 0 ] || cf "(c) --finish with the action done exited $(_ku_rc fin2): $(_ku_out fin2)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "(c) --finish did not stamp 0.2.0"
  finish "$L"
  teardown
}

case_kit_upgrade_probe_lists_an_open_card_that_still_carries_the_templates_text() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh lists an open card or in-flight slice that still carries a line of the project's card templates (card-template-placeholder), with a branch or without, and no card or slice that was written, nor a card whose template line is fixed prose, nor a slice past its move to dev_complete/"
  _ku_subject_or_fail "$L" || return
  has_issue_template || { skp "$L" "$ISSUE_TEMPLATE_ABSENT"; teardown; return; }
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_cards_base
  mkdir -p "$KU_T/.claude"; cp -R "$REAL_REPO_ROOT/.claude/templates" "$KU_T/.claude/templates"
  # (d)'s template line: a fixed criterion the project wrote into its ISSUE template, whose `<` is prose and no placeholder.
  local fac='- [ ] AC1 — p95 latency < 200ms on the search page' it="$KU_T/.claude/templates/ISSUE.template.md"
  printf '%s\n' "$fac" >> "$it"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the project's card templates" >/dev/null 2>&1
  _ku_card dev_complete ROTA-008 n/a 'forks: none' qa
  _ku_card in_progress ROTA-009 feat/nine 'forks: none' none
  _ku_card in_progress ROTA-010 feat/ten 'forks: none' none
  _ku_card in_progress ROTA-011 n/a 'forks: none' none
  local cl="$KU_T/$KU_CHECKLIST_REL" f
  f="$KU_T/progress/dev_complete/ROTA-008-card.md"; sed -i.bak 's/^title: .*/title: "<one-line summary>"/' "$f" && rm -f "$f.bak"
  f="$KU_T/progress/in_progress/ROTA-009-card.md"; sed -i.bak 's/^- \[ \] AC1 — .*/- [ ] AC1 — from <story id>: <statement>/' "$f" && rm -f "$f.bak"
  f="$KU_T/progress/in_progress/ROTA-011-card.md"; FAC="$fac" LC_ALL=C awk '/^- \[ \] AC1 / { print ENVIRON["FAC"]; next } { print }' "$f" > "$f.new" && mv "$f.new" "$f"
  grep -qxF -- "$fac" "$f" || _fixture_die "${FUNCNAME[0]}: ROTA-011 does not carry the template's fixed criterion"
  # Slices: one in progress/subtasks/<parent>/in_progress/ whose AC bullet is the SUBTASK template's own (read from the template the
  # trunk holds), one in blocked/ whose title is, one written, and one in dev_complete/ that is past the move that refuses it.
  local ac; ac="$(grep -m1 '^- \[ \] AC' "$KU_T/.claude/templates/SUBTASK.template.md")"
  [ -n "$ac" ] || cf "the fixture found no AC bullet in the SUBTASK template"
  _ku_slice in_progress ROTA-009-s1 'title: slice one' "$ac"
  _ku_slice blocked ROTA-009-s2 "$(grep -m1 '^title:' "$KU_T/.claude/templates/SUBTASK.template.md")" '- [ ] AC1 — the slice behaves.'
  _ku_slice in_progress ROTA-009-s3 'title: slice three' '- [ ] AC1 — the slice behaves.'
  _ku_slice dev_complete ROTA-009-s4 'title: slice four' "$ac"
  git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "three cards and two slices that carry the template text" >/dev/null 2>&1
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  grep -F 'open card ROTA-008 (dev_complete)' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    || cf "(a) no item names ROTA-008 (no branch) and card-template-placeholder: $(grep -F ROTA-008 "$cl" | tr '\n' '|' | cut -c1-400)"
  grep -F 'open card ROTA-008 (dev_complete)' "$cl" | grep -E 'never written: line [0-9]+: title: ' >/dev/null \
    || cf "(a) ROTA-008's item does not name the line to fix: $(grep -F ROTA-008 "$cl" | tr '\n' '|' | cut -c1-400)"
  grep -F 'open card ROTA-009 (in_progress)' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    || cf "(b) no item names ROTA-009 (an AC placeholder) and card-template-placeholder: $(grep -F ROTA-009 "$cl" | tr '\n' '|' | cut -c1-400)"
  grep -F 'ROTA-010' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    && cf "(c) a card with its own title and criterion was listed as a template-placeholder card"
  grep -F 'ROTA-011' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    && cf "(d) a card carrying the template's fixed criterion, whose < is prose, was listed as a template-placeholder card"
  grep -F 'open card ROTA-009-s1 (subtasks/ROTA-009/in_progress)' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    || cf "(e) no item names the slice ROTA-009-s1 (the SUBTASK template's AC bullet) and card-template-placeholder: $(grep -F ROTA-009-s "$cl" | tr '\n' '|' | cut -c1-400)"
  grep -F 'open card ROTA-009-s2 (subtasks/ROTA-009/blocked)' "$cl" | grep -F 'card-template-placeholder' >/dev/null \
    || cf "(f) no item names the blocked slice ROTA-009-s2 (the SUBTASK template's title) and card-template-placeholder: $(grep -F ROTA-009-s "$cl" | tr '\n' '|' | cut -c1-400)"
  grep -F 'ROTA-009-s3' "$cl" >/dev/null && cf "(g) a written slice was listed: $(grep -F ROTA-009-s3 "$cl" | cut -c1-300)"
  grep -F 'ROTA-009-s4' "$cl" >/dev/null && cf "(h) a slice already in dev_complete/, past the move that refuses it, was listed: $(grep -F ROTA-009-s4 "$cl" | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# THE LADDER'S MOVE — the model ladder leaves the kit-owned .claude/roles/orchestrator.md for process/MODELS.md, a file the
# project owns, so day one fills no kit file and the role doc's next upgrade is a clean replace. The pair is the fabricated
# kits of _ku_pair plus the two files of the move: the OLD kit's role doc carries the ladder's table in its § Model & effort
# contract; the NEW kit's role doc carries none and cites process/MODELS.md, which ships the same blank rows. The project
# filled the rows (one with its prose rider kept, one answered DECLARED NONE) and committed them.
# =============================================================================
_LM_ROWS='| **Orchestrator** (this role) | `<fill in>` | `<fill in>` |
| **Dev** | `<fill in>` | `<fill in>` default; higher for hard work |
| **QA** | `<fill in>` | `<fill in>` |'
_LM_FILLED='| **Orchestrator** (this role) | DECLARED NONE — this project dispatches by hand | `<fill in>` |
| **Dev** | `m-dev` | `e-dev` default; higher for hard work |
| **QA** | `m-qa` | `e-qa` |'
# _lm_role <old|new|newer> — the role doc each kit ships.
_lm_role() {
  printf '<!-- KIT-CLASS: KIT — role workflow (a test fixture). -->\n# Orchestrator role\n\n## Model & effort contract\n\n'
  case "$1" in
    old) printf 'The contract (old). The table below is this project'"'"'s ladder.\n\n| Role / work class | Model | Effort |\n| --- | --- | --- |\n%s\n' "$_LM_ROWS" ;;
    *)   printf 'The contract (%s). The ladder is process/MODELS.md.\n' "$1" ;;
  esac
  printf '\n- Never `max` effort, anywhere.\n\n## Session start\n\nThe %s body.\n' "$1"
}
_lm_models() {
  printf '<!-- KIT-CLASS: MIXED — the ladder (a test fixture). -->\n<!-- KIT-DISPOSITION: FILL — not done until no `<fill in>` cell remains. -->\n# MODELS.md\n\nThe contract is the role doc'"'"'s.\n\n| Role / work class | Model | Effort |\n| --- | --- | --- |\n%s\n' "$_LM_ROWS"
}
# _lm_rows <file> — the ladder rows a file holds (the lines that open a bold label cell).
_lm_rows() { grep -E '^\| \*\*' "$1" 2>/dev/null; }
# _lm_pair [extra] — the pair and an adopted target that filled the ladder in its role doc; `extra` adds an edit of the
# project's own elsewhere in the role doc. Sets KU_OLD, KU_NEW, KU_T, KU_ELSE as _ku_pair does.
_lm_pair() {
  _ku_pair 0.1.0 0.2.0
  mkdir -p "$KU_OLD/.claude/roles" "$KU_NEW/.claude/roles" "$KU_NEW/process"
  _lm_role old > "$KU_OLD/.claude/roles/orchestrator.md"
  _lm_role new > "$KU_NEW/.claude/roles/orchestrator.md"
  _lm_models > "$KU_NEW/process/MODELS.md"
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  local o="$KU_T/.claude/roles/orchestrator.md"
  F="$_LM_FILLED" awk 'BEGIN { n = split(ENVIRON["F"], r, "\n") } /^\| \*\*/ { if (!d) for (i = 1; i <= n; i++) print r[i]; d = 1; next } { print }' "$o" > "$o.new" && mv "$o.new" "$o"
  [ "$(_lm_rows "$o")" = "$_LM_FILLED" ] || _fixture_die "_lm_pair: the target's role doc did not take the filled rows"
  [ "${1:-}" != extra ] || printf '\nA house rule this project added.\n' >> "$o"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "fill the ladder" >/dev/null 2>&1
}

# =============================================================================
# CASE — AN UPGRADE INTO THE MOVE TAKES A FILLED LADDER TO process/MODELS.md AND REPLACES THE ROLE DOC (d), AND WHERE THE
# PROJECT ALSO EDITED THE ROLE DOC ELSEWHERE, STILL MOVES THE ROWS AND MAKES THE ROLE DOC A MERGE ITEM THAT SAYS WHAT TO DO (e).
# Rows: (dry) --dry-run prints the move as one plan line, writes nothing to stderr and nothing in the tree; (d) process/MODELS.md
# is added holding the project's rows byte for byte under the new kit's head, orchestrator.md is the new kit's copy and is no
# merge item; (e) process/MODELS.md the same, orchestrator.md left as it was, its new copy staged, and its item says to delete
# the ladder rows there because they are in process/MODELS.md; (renamed) a role doc whose section heading the project renamed
# is not moved, and its merge item says it holds ladder rows to copy into process/MODELS.md first.
# (not UTF-8) a row with a byte that is not UTF-8 moves with the rows after it, under a UTF-8 locale.
# The rows fail on a kit-upgrade.sh with no ladder move: the role doc, edited by the project and changed by the kit, is then a
# merge item with the plain reason, and process/MODELS.md is added blank.
# =============================================================================
case_kit_upgrade_moves_a_filled_ladder_to_the_projects_own_file() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh moves a filled ladder from orchestrator.md to process/MODELS.md verbatim, replaces the role doc when the fill was the project's only edit there, and otherwise makes it a merge item that says to delete the rows it moved; --dry-run names the move"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cl item head_new head_got
  head_new="$(grep -vE '^\| \*\*' <(_lm_models))"

  # (dry) and (d): the fill is the project's only edit of the role doc.
  _lm_pair
  local snap; snap="$(_md_snap "$KU_T")"
  # stdout and stderr apart: a line the shell cannot parse prints its error on stderr and its own source text on stdout (bash 3.2
  # read an unparenthesised case pattern inside $( ) as the substitution's end), and the plan's words would still be found there.
  local drc=0
  ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR -u KIT_PROGRESS_DIR "$KU_NEW/scripts/kit-upgrade.sh" --dry-run --into "$KU_T" ) \
    >"$SB_TMP/dry.out" 2>"$SB_TMP/dry.err" || drc=$?
  [ "$drc" = 0 ] || cf "(dry) --dry-run exited $drc: $(_ku_out dry)"
  [ ! -s "$SB_TMP/dry.err" ] || cf "(dry) --dry-run wrote to stderr: $(tr '\n' '|' < "$SB_TMP/dry.err" | cut -c1-300)"
  grep -qxF '  the model ladder: 3 row(s) move from .claude/roles/orchestrator.md to process/MODELS.md, which would be added holding them; the role doc would be replaced' "$SB_TMP/dry.out" \
    || cf "(dry) --dry-run does not print the ladder's move as a plan line: $(grep -i 'ladder' "$SB_TMP/dry.out" | tr '\n' '|' | cut -c1-300)"
  [ "$(_md_snap "$KU_T")" = "$snap" ] || cf "(dry) --dry-run changed the tree"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "(d) the upgrade exited $(_ku_rc up): $(_ku_out up)"
  cl="$KU_T/$KU_CHECKLIST_REL"
  [ "$(_lm_rows "$KU_T/process/MODELS.md")" = "$_LM_FILLED" ] \
    || cf "(d) process/MODELS.md does not hold the project's rows byte for byte: $(_lm_rows "$KU_T/process/MODELS.md" | tr '\n' '|' | cut -c1-300)"
  head_got="$(grep -vE '^\| \*\*' "$KU_T/process/MODELS.md" 2>/dev/null)"
  [ "$head_got" = "$head_new" ] || cf "(d) process/MODELS.md's other lines are not the new kit's: $(printf '%s' "$head_got" | tr '\n' '|' | cut -c1-200)"
  cmp -s "$KU_T/.claude/roles/orchestrator.md" "$KU_NEW/.claude/roles/orchestrator.md" \
    || cf "(d) orchestrator.md is not the new kit's copy: the fill was the project's only edit there, so it is replaced"
  grep -F '.claude/roles/orchestrator.md' "$cl" | grep -F 'merge' >/dev/null \
    && cf "(d) orchestrator.md is a merge item: $(grep -F 'orchestrator.md' "$cl" | cut -c1-240)"
  [ ! -e "$KU_T/.kit-upgrade/files/_claude/roles/orchestrator.md.kit-new" ] || cf "(d) orchestrator.md's new copy was staged although the role doc was replaced"

  # (e): the project also edited the role doc elsewhere.
  _lm_pair extra
  cp "$KU_T/.claude/roles/orchestrator.md" "$SB_TMP/orch.e-before"
  _ku_run upe --into "$KU_T"
  [ "$(_ku_rc upe)" = 0 ] || cf "(e) the upgrade exited $(_ku_rc upe): $(_ku_out upe)"
  [ "$(_lm_rows "$KU_T/process/MODELS.md")" = "$_LM_FILLED" ] \
    || cf "(e) process/MODELS.md does not hold the project's rows byte for byte: $(_lm_rows "$KU_T/process/MODELS.md" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$SB_TMP/orch.e-before" "$KU_T/.claude/roles/orchestrator.md" || cf "(e) the project's edited orchestrator.md was written over"
  item="$(grep -F 'merge .claude/roles/orchestrator.md' "$cl" | head -1)"
  [ -n "$item" ] || cf "(e) orchestrator.md is not a merge item: $(grep -c . "$cl") line(s) in the checklist"
  [[ "$item" == *"delete the ladder rows here; they are in process/MODELS.md"* ]] \
    || cf "(e) orchestrator.md's item does not say to delete the ladder rows there because they are in process/MODELS.md: $item"
  [ -f "$KU_T/.kit-upgrade/files/_claude/roles/orchestrator.md.kit-new" ] || cf "(e) orchestrator.md's new copy is not staged"

  # (spaced) a row whose spaces a table formatter set moves with the others: left behind, the item's "delete the ladder rows here"
  # would drop it. Moved, each opens `| **`, the spelling the item's own Verify: line reads.
  _lm_pair
  sed -e 's/^| \*\*Dev\*\*/|  **Dev**  /' -e 's/^| \*\*QA\*\*/|**QA**/' -e 's/^| \*\*Orch/|	**Orch/' "$KU_T/.claude/roles/orchestrator.md" > "$SB_TMP/orch.spaced" && cp "$SB_TMP/orch.spaced" "$KU_T/.claude/roles/orchestrator.md"
  grep -q '^|  \*\*Dev\*\*' "$KU_T/.claude/roles/orchestrator.md" || _fixture_die "case_kit_upgrade_moves_a_filled_ladder_to_the_projects_own_file: the Dev row was not re-spaced"
  git -C "$KU_T" commit -qam "format the table" >/dev/null 2>&1
  _ku_run ups --into "$KU_T"
  [ "$(_ku_rc ups)" = 0 ] || cf "(spaced) the upgrade exited $(_ku_rc ups): $(_ku_out ups)"
  grep '^| \*\*Dev\*\*   |.*`m-dev`' "$KU_T/process/MODELS.md" >/dev/null || cf "(spaced) the re-spaced Dev row is not in process/MODELS.md opening '| **': $(grep -F Dev "$KU_T/process/MODELS.md" | tr '\n' '|')"
  [ "$(_lm_rows "$KU_T/process/MODELS.md" | grep -c .)" -eq 3 ] || cf "(spaced) $(_lm_rows "$KU_T/process/MODELS.md" | grep -c .) of the 3 moved rows open '| **', the spelling their readers look for: $(grep '\*\*' "$KU_T/process/MODELS.md" | tr '\n' '|' | cut -c1-300)"
  if [ -f "$REAL_SCRIPTS/lib/model-pins.sh" ]; then
    [ "$( . "$REAL_SCRIPTS/lib/model-pins.sh" && kit_model_ladder_cell "$KU_T/process/MODELS.md" QA model )" = m-qa ] || cf "(spaced) the ladder's reader does not find the QA row that stood as '|**QA**'"
  fi
  [ "$(grep -cE '^\|[[:space:]]*\*\*' "$KU_T/process/MODELS.md")" -eq 3 ] || cf "(spaced) process/MODELS.md does not hold the three rows once each"

  # (not UTF-8) a row that holds a byte no UTF-8 text has moves whole, and so do the rows after it, whatever the locale the run is started in:
  # left behind, the item would tell the project to delete them.
  _lm_pair
  LC_ALL=C sed "s/^| \*\*Dev\*\* |/| **Dev** caf$(printf '\351') |/" "$KU_T/.claude/roles/orchestrator.md" > "$SB_TMP/orch.byte" \
    && cp "$SB_TMP/orch.byte" "$KU_T/.claude/roles/orchestrator.md"
  git -C "$KU_T" commit -qam "a byte that is not UTF-8" >/dev/null 2>&1
  local loc; loc="$(locale -a 2>/dev/null | grep -iE '^(en_US|C)\.utf-?8$' | sed -n 1p)"
  ( export LC_ALL="${loc:-C}"; _ku_run upb --into "$KU_T" )
  [ "$(_ku_rc upb)" = 0 ] || cf "(not UTF-8) the upgrade exited $(_ku_rc upb): $(_ku_out upb)"
  [ "$(LC_ALL=C grep -a '^| \*\*' "$KU_T/process/MODELS.md" 2>/dev/null | cksum)" = "$(LC_ALL=C grep -a '^| \*\*' "$SB_TMP/orch.byte" | cksum)" ] \
    || cf "(not UTF-8, ${loc:-no UTF-8 locale here}) process/MODELS.md does not hold the three rows byte for byte: $(LC_ALL=C grep -ac '^| \*\*' "$KU_T/process/MODELS.md") row(s)"
  cmp -s "$KU_T/.claude/roles/orchestrator.md" "$KU_NEW/.claude/roles/orchestrator.md" || cf "(not UTF-8) orchestrator.md is not the new kit's copy: the fill was the project's only edit there"

  # (renamed) the project renamed the § Model & effort contract heading, so the move cannot find the rows: the role doc's merge item
  # says it holds ladder rows to copy into process/MODELS.md, or taking the new copy would drop the fill.
  _lm_pair
  sed 's/^## Model & effort contract$/## Models and efforts/' "$KU_T/.claude/roles/orchestrator.md" > "$SB_TMP/orch.renamed" \
    && cp "$SB_TMP/orch.renamed" "$KU_T/.claude/roles/orchestrator.md"
  grep -q '^## Models and efforts$' "$KU_T/.claude/roles/orchestrator.md" || _fixture_die "case_kit_upgrade_moves_a_filled_ladder_to_the_projects_own_file: the heading was not renamed"
  git -C "$KU_T" commit -qam "rename the heading" >/dev/null 2>&1
  _ku_run upr --into "$KU_T"
  [ "$(_ku_rc upr)" = 0 ] || cf "(renamed) the upgrade exited $(_ku_rc upr): $(_ku_out upr)"
  item="$(grep -F 'merge .claude/roles/orchestrator.md' "$cl" | head -1)"
  [[ "$item" == *"this file holds model-ladder rows: copy them into process/MODELS.md before taking the new copy"* ]] \
    || cf "(renamed) the role doc's merge item does not say it holds ladder rows to copy into process/MODELS.md: $item"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AFTER THE MOVE, THE NEXT UPGRADE OF THE ROLE DOC IS A CLEAN REPLACE AND THE LADDER IS KEPT (f).
# The upgrade of (d) is finished; a later kit changes orchestrator.md again and ships process/MODELS.md unchanged. Rows: the
# role doc is the later kit's copy and no merge item; process/MODELS.md keeps the project's rows; neither is staged.
# It fails on a kit-upgrade.sh with no ladder move: the first upgrade leaves the filled rows in the role doc, so the later one is a hand merge again.
# =============================================================================
case_kit_upgrade_after_the_ladder_move_replaces_the_role_doc_cleanly() {
  cf_reset
  make_sandbox
  local L="after the ladder's move, the next upgrade that changes orchestrator.md replaces it as shipped, and process/MODELS.md keeps the project's rows"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cl new2="$SB_TMP/kit-newer"
  _lm_pair
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || _fixture_die "case_kit_upgrade_after_the_ladder_move_replaces_the_role_doc_cleanly: the first upgrade exited $(_ku_rc up): $(_ku_out up)"
  cl="$KU_T/$KU_CHECKLIST_REL"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage the upgrade" >/dev/null 2>&1
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" commit -qam "mark the checklist" >/dev/null 2>&1
  _ku_run fin --finish --into "$KU_T"
  [ "$(_ku_rc fin)" = 0 ] || _fixture_die "case_kit_upgrade_after_the_ladder_move_replaces_the_role_doc_cleanly: --finish exited $(_ku_rc fin): $(_ku_out fin)"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "finish the upgrade" >/dev/null 2>&1
  # The later kit: the role doc changed again, the ladder file as it shipped.
  rm -rf "$new2"; cp -R "$KU_NEW" "$new2"
  printf '0.3.0\n' > "$new2/process/KIT-VERSION"
  _lm_role newer > "$new2/.claude/roles/orchestrator.md"
  _ku_manifest "$new2"
  local keep_new="$KU_NEW"; KU_NEW="$new2"
  _ku_run up2 --into "$KU_T"
  KU_NEW="$keep_new"
  [ "$(_ku_rc up2)" = 0 ] || cf "the later upgrade exited $(_ku_rc up2): $(_ku_out up2)"
  cmp -s "$KU_T/.claude/roles/orchestrator.md" "$new2/.claude/roles/orchestrator.md" \
    || cf "the later upgrade did not replace orchestrator.md with its copy: $(diff "$new2/.claude/roles/orchestrator.md" "$KU_T/.claude/roles/orchestrator.md" | tr '\n' '|' | cut -c1-240)"
  grep -F 'orchestrator.md' "$cl" 2>/dev/null | grep -F 'merge' >/dev/null && cf "the later upgrade makes orchestrator.md a merge item: $(grep -F 'orchestrator.md' "$cl" | cut -c1-240)"
  grep -F 'process/MODELS.md' "$cl" 2>/dev/null | grep -F 'merge' >/dev/null && cf "the later upgrade makes process/MODELS.md a merge item: $(grep -F 'MODELS.md' "$cl" | cut -c1-240)"
  [ "$(_lm_rows "$KU_T/process/MODELS.md")" = "$_LM_FILLED" ] || cf "the later upgrade changed the project's ladder rows: $(_lm_rows "$KU_T/process/MODELS.md" | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MOVE SURVIVES A KILL BEFORE EACH OF ITS WRITES. process/MODELS.md is written before orchestrator.md is replaced,
# so a kill between them leaves the rows in both files (set-models.sh refuses that tree as ladder-unmoved), never in
# neither. Rows, after each kill: the project's rows stand in at least one of the two files; running the upgrade again
# reaches the tree an uninterrupted run leaves, byte for byte, where they stand in process/MODELS.md alone.
# Kill points: the boundaries, the writes around the two files and the checklist, and one in eight (_md_kill_points);
# KIT_TEST_KILL_ALL=1 runs every write.
# =============================================================================
case_kit_upgrade_ladder_move_survives_a_kill_at_every_write() {
  cf_reset
  make_sandbox
  local L="a kit-upgrade that moves the ladder, killed before each of a chosen set of its writes (every one with KIT_TEST_KILL_ALL=1), leaves the project's rows in orchestrator.md or process/MODELS.md, and a rerun reaches the tree an uninterrupted run leaves, with the rows in process/MODELS.md alone"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _lm_pair
  _md_make_count_shim
  local clean="$SB_TMP/clean" run="$SB_TMP/run" rootp pts n total o m
  cp -R "$KU_T" "$clean"
  _us_up "$clean"
  [ "$_us_rc" -eq 0 ] || { cf "(control) the uninterrupted upgrade exited $_us_rc: $(printf '%s' "$_us_out" | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  { [ "$(_lm_rows "$clean/process/MODELS.md")" = "$_LM_FILLED" ] && [ -z "$(_lm_rows "$clean/.claude/roles/orchestrator.md")" ]; } \
    || cf "(control) the uninterrupted upgrade did not move the rows: the kill points below would measure nothing"
  _md_snap "$clean" > "$SB_TMP/clean.snap"
  rm -rf "$run"; cp -R "$KU_T" "$run"; rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"; rm -f "$SB_TMP/trace"
  _us_up "$run" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" KILL_NTH=999999999 KILL_COUNT="$SB_TMP/count" KILL_TRACE="$SB_TMP/trace"
  total="$(cat "$SB_TMP/count")"
  [ "$total" -ge 4 ] || cf "(control) the kill stand-ins counted only $total write(s) in the upgrade"
  pts="$(_md_kill_points "$SB_TMP/trace" "$rootp" 'process/MODELS\.md|roles/orchestrator\.md|UPGRADE-CHECKLIST')"
  for n in $pts; do
    rm -rf "$run"; cp -R "$KU_T" "$run"; rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"
    _us_up "$run" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" KILL_NTH="$n" KILL_COUNT="$SB_TMP/count"
    if [ "$_us_rc" -ne 137 ]; then cf "(write $n) exit $_us_rc, want the kill's 137"; continue; fi
    o="$(_lm_rows "$run/.claude/roles/orchestrator.md")"; m="$(_lm_rows "$run/process/MODELS.md")"
    [ "$o" = "$_LM_FILLED" ] || [ "$m" = "$_LM_FILLED" ] \
      || cf "(write $n) after the kill the project's rows stand in neither file: orchestrator.md '$(printf '%s' "$o" | tr '\n' '|' | cut -c1-80)', process/MODELS.md '$(printf '%s' "$m" | tr '\n' '|' | cut -c1-80)'"
    _us_up "$run"
    [ "$_us_rc" -eq 0 ] || { cf "(write $n) running the killed upgrade again exited $_us_rc: $(printf '%s' "$_us_out" | tr '\n' '|' | cut -c1-300)"; continue; }
    _md_snap "$run" > "$SB_TMP/run.snap"
    cmp -s "$SB_TMP/clean.snap" "$SB_TMP/run.snap" || cf "(write $n) the rerun did not reach the tree an uninterrupted run leaves: $(diff "$SB_TMP/clean.snap" "$SB_TMP/run.snap" | tr '\n' '|' | cut -c1-300)"
  done
  echo "      (the upgrade makes $total write(s) into the project; $(printf '%s\n' "$pts" | wc -l | tr -d ' ') of them were kill points)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UNDO A PART-WRITTEN UPGRADE PRINTS PUTS THE TREE BACK AS IT WAS.
# A write that fails part-way refuses upgrade-write-failed and prints one command. Run as printed, in a folder whose name holds a
# space and an apostrophe, it leaves git status as it was before the run: the files the run replaced are back, the ones it added
# are gone (a checkout leaves those, a live git hook among them), and an uncommitted edit of the project's in a file the run does
# not write is kept. (record) the project's process/MODULES holds an enable nobody has committed: the run did not write the record, so
# the undo leaves it; (record written) an upgrade's own `pending` rows are in it, over the committed record: the undo puts it back.
# Rows: (undo) with no edit of the project's; (own edit) with one in a merge item and one in a file the kit
# dropped; (kit edit) with one in the merge item alone, a path the new kit ships; (late edit) one made after the command was printed.
# =============================================================================
case_the_undo_a_part_written_upgrade_prints_puts_the_tree_back() {
  cf_reset
  make_sandbox
  local L="the undo command a part-written kit-upgrade.sh prints, run as printed in a folder whose name holds a space and an apostrophe, removes the files the run added, puts back the ones it replaced and keeps an uncommitted edit of the project's own"
  _ku_subject_or_fail "$L" || return
  if [ "$(id -u)" = 0 ]; then skp "$L" "running as root: chmod cannot make a file read-only"; teardown; return; fi
  local row cmd before
  local modrec='# a test fixture
module aa 1.0.0
file 0000000000000000000000000000000000000000000000000000000000000000 dev/aa.md'
  for row in undo "own edit" "kit edit" "late edit" record "record written"; do
    _ku_pair 0.1.0 0.2.0
    mkdir -p "$KU_NEW/scripts/githooks"; printf '#!/bin/sh\nexit 0\n' > "$KU_NEW/scripts/githooks/post-merge"; chmod +x "$KU_NEW/scripts/githooks/post-merge"
    printf 'z1\n' > "$KU_OLD/z.txt"; printf 'z2\n' > "$KU_NEW/z.txt"
    _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
    rm -rf "$KU_T"; KU_T="$SB_TMP/the owner's project"; rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
    printf '.progress-records/\n' >> "$KU_T/.git/info/exclude"
    case "$row" in "own edit"|"kit edit") printf 'the project own line\n' >> "$KU_T/b.txt" ;; esac
    printf 'c1 mine\n' > "$KU_T/c.txt"; git -C "$KU_T" commit -qm "own c" -- c.txt >/dev/null 2>&1
    [ "$row" != "own edit" ] || printf 'uncommitted\n' >> "$KU_T/c.txt"
    case "$row" in record*) printf '%s\n' "$modrec" > "$KU_T/process/MODULES"; git -C "$KU_T" add process/MODULES >/dev/null 2>&1; git -C "$KU_T" commit -qm "a module" >/dev/null 2>&1 ;; esac
    [ "$row" != record ] || printf 'module bb 1.0.0\nfile 1111111111111111111111111111111111111111111111111111111111111111 dev/bb.md\n' >> "$KU_T/process/MODULES"
    # b.txt is a merge item (never written), c.txt is gone upstream (never written): both may carry an edit.
    before="$(git -C "$KU_T" status --porcelain; cat "$KU_T/a.txt" "$KU_T/b.txt" "$KU_T/c.txt" "$KU_T/z.txt"; cat "$KU_T/process/MODULES" 2>/dev/null)"
    # what _kit_mod_state_ahead writes before a module's files: a pending section beside the enabled module's own
    [ "$row" != "record written" ] || printf 'pending aa 2.0.0\nfile 2222222222222222222222222222222222222222222222222222222222222222 dev/aa.md\n' >> "$KU_T/process/MODULES"
    chmod a-w "$KU_T/z.txt"
    _ku_run up --into "$KU_T"
    chmod u+w "$KU_T/z.txt"
    [ "$(_ku_rc up)" = 1 ] && [ "$(_ku_recs "$KU_T/.progress-records" upgrade-write-failed)" -eq 1 ] || { cf "($row) (premise) the run was not refused upgrade-write-failed: $(_ku_out up)"; continue; }
    [ -f "$KU_T/scripts/githooks/post-merge" ] || cf "($row) (premise) the run added no file before it failed, so the undo has nothing to remove"
    [ "$(cat "$KU_T/a.txt")" = a2 ] || cf "($row) (premise) the run replaced no file before it failed"
    cmd="$(grep '^  cd ' "$SB_TMP/up.out")"
    [ -n "$cmd" ] || { cf "($row) the refusal prints no undo command: $(_ku_out up)"; continue; }
    [ "$row" != "late edit" ] || { printf 'after the command was printed\n' >> "$KU_T/b.txt"; before="$(cat "$KU_T/b.txt")"; }
    ( cd "$KU_ELSE" && bash -c "$cmd" ) > "$SB_TMP/undo.out" 2>&1 || cf "($row) the printed undo failed: $(tr '\n' '|' < "$SB_TMP/undo.out" | cut -c1-300) from: $cmd"
    [ "$row" != "late edit" ] || { [ "$(cat "$KU_T/b.txt")" = "$before" ] || cf "($row) the printed undo took an edit made after it was printed"; continue; }
    [ "$(git -C "$KU_T" status --porcelain; cat "$KU_T/a.txt" "$KU_T/b.txt" "$KU_T/c.txt" "$KU_T/z.txt"; cat "$KU_T/process/MODULES" 2>/dev/null)" = "$before" ] \
      || cf "($row) after the printed undo the tree is not as it was: $(git -C "$KU_T" status --porcelain | tr '\n' '|' | cut -c1-300)"
    [ ! -e "$KU_T/scripts/githooks/post-merge" ] || cf "($row) the printed undo left the git hook the run added"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE KIT'S LICENCE FILES LEAVE THE PROJECT'S ROOT; THE PROJECT'S OWN STAY.
# An untouched one goes once its new copy stands in process/licences/. One the project wrote or edited, one behind a link, one whose
# new copy is not written, and one no manifest speaks for stay. Rows: (moved) one untouched, one edited, one a link;
# (own) all three the project's; (linked) process/licences is a link to the root, so the root's file is the only copy; (taken) other files stand there; (untracked) git holds none of them, so nothing could bring one back; (no manifest); (no hash) its row holds none;
# (uncommitted) an edit no commit has; (killed first) stopped at the first removal; (killed) stopped with one gone and one not, run again; (undo) (undo twice) the undo printed after one failed run and after two.
# =============================================================================
_ku_licence_pair() {   # <row> — the pair, its three licence files at the old kit's root and in the new kit's process/licences/
  local f
  _ku_pair 0.1.0 0.2.0
  mkdir -p "$KU_NEW/process/licences"
  for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do printf 'kit %s\n' "$f" > "$KU_OLD/$f"; printf 'kit %s, new\n' "$f" > "$KU_NEW/process/licences/$f"; done
  cp "$KU_OLD/LICENSE" "$KU_NEW/process/licences/LICENSE"
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
  printf '.progress-records/\n' >> "$KU_T/.git/info/exclude"
  case "$1" in
    moved) printf 'ours\n' >> "$KU_T/LICENSE-CONTENT"; mv "$KU_T/LICENSE-THIRD-PARTY" "$KU_T/third.txt"; ln -s third.txt "$KU_T/LICENSE-THIRD-PARTY" ;;
    own) for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do printf 'Copyright the project\n' > "$KU_T/$f"; done ;;
    linked) ln -s .. "$KU_T/process/licences" ;;
    taken) mkdir -p "$KU_T/process/licences"; for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do printf 'ours\n' > "$KU_T/process/licences/$f"; done ;;
    "no manifest") rm "$KU_T/process/KIT-MANIFEST" ;;
    untracked) for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do git -C "$KU_T" rm -q --cached "$f"; printf '%s\n' "$f" >> "$KU_T/.gitignore"; done ;;
    "no hash") awk '$2 ~ /^LICENSE/ { sub(/^[0-9a-f]+/, "?") } { print }' "$KU_OLD/process/KIT-MANIFEST" > "$KU_T/process/KIT-MANIFEST" ;;
  esac
  git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "the row's own state" >/dev/null 2>&1
}
# _ku_git_route <project> — the last part of the notes' EVERY UPGRADE command, from `git switch` on, run as printed; its output in $SB_TMP/route.out
_ku_git_route() {
  local cmd
  cmd="$(awk '/^\*\*EVERY UPGRADE\*\*/ { s = 1 } s && /^```/ { if (p) exit; s = 2; next } s == 2 && /^git switch -c / { p = 1 } p' "$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" | sed 's/<your-branch>/upgrade/')"
  case "$cmd" in *"git cherry-pick --no-commit kit"*) ;; *) return 1 ;; esac
  ( cd "$1" && bash -c "$cmd" ) > "$SB_TMP/route.out" 2>&1 || true
}
# CASE — THE NOTES' GIT ROUTE KEEPS THE PROJECT'S OWN LICENSE. git reads the kit's move as a rename and would carry the project's text away.
case_the_notes_git_route_keeps_the_projects_own_licence_and_moves_the_kits() {
  cf_reset
  make_sandbox
  local L="the git route in the release notes, run as printed, leaves a LICENSE the project wrote, edited or deleted as it was, takes an untouched one off the root, puts the kit's own text in process/licences/, and does nothing to either at the next upgrade"
  [ -f "$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" ] || _fixture_die "no process/KIT-RELEASE-NOTES.md in this tree"
  local row t f before
  _ku_text() { seq 1 40 | sed "s/^/$1 line /"; }
  for row in untouched own edited deleted conflict; do
    t="$SB_TMP/route-$(printf '%s' "$row")"; mkdir "$t"; git init -q "$t"
    git -C "$t" config user.email t@sandbox.invalid; git -C "$t" config user.name Sandbox; git -C "$t" config commit.gpgsign false; git -C "$t" config core.hooksPath /dev/null
    for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do _ku_text "$f" > "$t/$f"; done; echo a1 > "$t/a.txt"
    git -C "$t" add -A; git -C "$t" commit -qm one; git -C "$t" branch -M trunk
    git -C "$t" checkout -q -b kit; mkdir -p "$t/process/licences"; git -C "$t" mv LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY process/licences/
    echo a2 > "$t/a.txt"; git -C "$t" commit -qam two; git -C "$t" checkout -q trunk
    case "$row" in
      own) printf 'Copyright the project\n' > "$t/LICENSE" ;;
      edited|conflict) sed '3s/.*/Copyright the project/' "$t/LICENSE" > "$t/x" && mv "$t/x" "$t/LICENSE"; [ "$row" = edited ] || echo ours > "$t/a.txt" ;;
      deleted) rm "$t/LICENSE" ;;
    esac
    echo ours > "$t/ours.txt"; git -C "$t" add -A; git -C "$t" commit -qm ours
    before="$(cat "$t/LICENSE" 2>/dev/null)"; [ "$row" != untouched ] || before=""
    _ku_git_route "$t" || { cf "the notes hold no EVERY UPGRADE command with a cherry-pick in it"; break; }
    [ "$(cat "$t/LICENSE" 2>/dev/null)" = "$before" ] || cf "($row) the root's LICENSE is not as it should be: $(tr '\n' '|' < "$SB_TMP/route.out" | cut -c1-200)"
    [ ! -e "$t/LICENSE-CONTENT" ] || cf "($row) the untouched LICENSE-CONTENT is still at the root"
    for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do [ "$(cat "$t/process/licences/$f" 2>/dev/null)" = "$(_ku_text "$f")" ] || cf "($row) process/licences/$f does not hold the kit's text"; done
    [ "$(git -C "$t" diff --name-only --diff-filter=U)" = "$([ "$row" != conflict ] || echo a.txt)" ] || cf "($row) unmerged after the route: $(git -C "$t" status --porcelain | tr '\n' '|' | cut -c1-200)"
    # the next upgrade, whose releases both keep the licences in process/licences/
    git -C "$t" add -A; git -C "$t" commit -qm upgraded; git -C "$t" checkout -q -B trunk; git -C "$t" branch -D upgrade >/dev/null 2>&1
    git -C "$t" checkout -q kit; echo b > "$t/b.txt"; git -C "$t" add -A; git -C "$t" commit -qm three; git -C "$t" checkout -q trunk
    _ku_git_route "$t"
    [ "$(git -C "$t" status --porcelain)" = 'A  b.txt' ] || cf "($row) the next upgrade changed more than the kit did: $(git -C "$t" status --porcelain | tr '\n' '|' | cut -c1-200)"
  done
  unset -f _ku_text
  finish "$L"
  teardown
}
case_the_upgrade_moves_untouched_licence_files_off_the_root_and_never_the_projects_own() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh takes an untouched licence file of the kit off the project's root once its copy in process/licences/ is written, leaves one the project wrote, edited or linked, and the undo it prints brings the files back"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cl="process/UPGRADE-CHECKLIST.md" f row cmd
  _ku_licence_pair moved
  _ku_run dry --dry-run --into "$KU_T"
  grep -F "process/licences/" "$SB_TMP/dry.out" | grep -F 'would move' >/dev/null || cf "(moved) the dry run does not say what it would move: $(_ku_out dry)"
  [ -f "$KU_T/LICENSE" ] || cf "(moved) the dry run took LICENSE away"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "(moved) the upgrade exited $(_ku_rc up): $(_ku_out up)"
  [ ! -e "$KU_T/LICENSE" ] || cf "(moved) the untouched LICENSE is still at the root"
  cmp -s "$KU_NEW/process/licences/LICENSE" "$KU_T/process/licences/LICENSE" || cf "(moved) the kit's licence is not in process/licences/"
  grep -F 'moved' "$SB_TMP/up.out" | grep -F ' LICENSE ' >/dev/null || cf "(moved) the run does not say that it moved LICENSE: $(_ku_out up)"
  grep -F 'process/licences/' "$KU_T/$cl" | grep -F ' LICENSE ' | grep -F 'cp process/licences/' >/dev/null || cf "(moved) the checklist does not say that LICENSE moved and how to have it back"
  ! grep -F 'removed upstream: LICENSE —' "$KU_T/$cl" >/dev/null || cf "(moved) the checklist asks for a file the run moved"
  [ "$(tail -n 1 "$KU_T/LICENSE-CONTENT" 2>/dev/null)" = ours ] || cf "(moved) the edited LICENSE-CONTENT was not kept"
  grep -F 'removed upstream: LICENSE-CONTENT —' "$KU_T/$cl" | grep -F "this project's own now" >/dev/null || cf "(moved) no item says that the edited LICENSE-CONTENT is the project's own"
  [ -L "$KU_T/LICENSE-THIRD-PARTY" ] && [ -f "$KU_T/third.txt" ] || cf "(moved) a link at the root was taken away"
  for row in own linked taken untracked "no manifest" "no hash"; do
    _ku_licence_pair "$row"
    _ku_run up --into "$KU_T"
    [ "$(_ku_rc up)" = 0 ] || cf "($row) the upgrade exited $(_ku_rc up): $(_ku_out up)"
    [ -z "$(git -C "$KU_T" status --porcelain -- LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY)" ] || cf "($row) the upgrade touched a licence file at the root: $(git -C "$KU_T" status --porcelain | tr '\n' '|' | cut -c1-200)"
    for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do [ -f "$KU_T/$f" ] || cf "($row) the upgrade took $f off the root"; done
  done
  # an edit nobody has committed, back to the kit's own bytes: refused as any other path the run writes
  _ku_licence_pair own; cp "$KU_OLD/LICENSE" "$KU_T/LICENSE"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 1 ] && [ "$(_ku_recs "$KU_T/.progress-records" upgrade-target-dirty)" -eq 1 ] && [ -f "$KU_T/LICENSE" ] || cf "(uncommitted) an uncommitted LICENSE was not refused upgrade-target-dirty and left: $(_ku_rc up) $(_ku_out up)"
  # a kill at the first removal: every new copy is written by then, and no file is gone
  _ku_licence_pair "killed first"
  mkdir -p "$SB_TMP/rmshim"
  printf '#!/bin/sh\nfor a in "$@"; do last="$a"; done\ncase "$last" in */project/LICENSE*) kill -9 "$PPID"; exit 1 ;; esac\nexec /bin/rm "$@"\n' > "$SB_TMP/rmshim/rm"; chmod +x "$SB_TMP/rmshim/rm"
  ( PATH="$SB_TMP/rmshim:$PATH"; _ku_run up --into "$KU_T" ) >/dev/null 2>&1
  [ "$(_ku_rc up)" = 137 ] || cf "(killed first) (premise) the run was not killed at a removal: $(_ku_rc up)"
  for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do
    [ -f "$KU_T/$f" ] && cmp -s "$KU_NEW/process/licences/$f" "$KU_T/process/licences/$f" || cf "(killed first) at the first removal $f does not stand in both places"
  done
  # what a kill between two removals leaves: every file written, one licence file gone, no checklist
  _ku_licence_pair killed
  _ku_run up --into "$KU_T"; cp "$KU_T/$cl" "$SB_TMP/whole"
  git -C "$KU_T" checkout -q -- LICENSE-CONTENT LICENSE-THIRD-PARTY; rm -rf "$KU_T/$cl" "$KU_T/.kit-upgrade"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "(killed) the second run exited $(_ku_rc up): $(_ku_out up)"
  for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do [ ! -e "$KU_T/$f" ] || cf "(killed) $f is still at the root after the second run"; done
  cmp -s "$SB_TMP/whole" "$KU_T/$cl" || cf "(killed) the checklist differs from an uninterrupted run's: $(diff "$SB_TMP/whole" "$KU_T/$cl" | tr '\n' '|' | cut -c1-300)"
  # a directory where the checklist is made fails the run after the files are written and moved
  for row in undo "undo twice"; do
    _ku_licence_pair "$row"
    mkdir "$KU_T/$cl.new"
    _ku_run up --into "$KU_T"; [ "$row" = undo ] || _ku_run up --into "$KU_T"
    [ "$(_ku_rc up)" = 1 ] && [ ! -e "$KU_T/LICENSE" ] || cf "($row) (premise) the run did not fail with LICENSE moved: $(_ku_out up)"
    cmd="$(grep '^  cd ' "$SB_TMP/up.out")"
    ( cd "$KU_ELSE" && bash -c "$cmd" ) > "$SB_TMP/undo.out" 2>&1 || cf "($row) the printed undo failed: $(tr '\n' '|' < "$SB_TMP/undo.out" | cut -c1-300)"
    [ -z "$(git -C "$KU_T" status --porcelain)" ] || cf "($row) after the printed undo the tree is not as it was: $(git -C "$KU_T" status --porcelain | tr '\n' '|' | cut -c1-300)"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE PRINTED UNDO KNOWS WHAT AN EARLIER FAILED RUN WROTE, AND LEAVES WHAT GIT HAS NO COPY OF.
# The run fails at its checklist, after every kit file is written: a directory stands where the checklist is made. Rows:
# (ignored) a project that ignores .claude/ keeps the role doc the old kit shipped, which holds the new kit's bytes too and has no
# copy in git; (no manifest) the same with no process/KIT-MANIFEST, where no row says what the old kit shipped; (ladder) and (config)
# two failed runs in a row over a project whose model ladder, or stamped values, the first run converted: the undo the SECOND prints
# puts back or removes the converted files too; (marker named) the same for a kit file whose committed copy names a module block's
# marker lines and holds no block; (config edited) a value the project changed in the converted scripts/config.sh
# between the two runs is kept, and so is the library that file reads, which the first run added: the file still sources.
# What an undo leaves at the new version it names: the ignored role doc the kit changed, and the two files of (config edited); in
# every other row nothing is left, and it says nothing.
# =============================================================================
case_the_undo_after_two_failed_upgrades_puts_the_converted_files_back_and_keeps_an_ignored_doc() {
  cf_reset
  make_sandbox
  local L="the undo a kit-upgrade.sh prints after a second failed run also puts back the files the first run converted (scripts/config.sh, process/ROLES, process/MODELS.md), keeps a value changed in one since, deletes no role doc of a project that ignores .claude/, and names each file it leaves at the new version"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local row n cmd st says want doc=.claude/roles/dev.md
  for row in ignored "no manifest" "marker named" ladder config "config edited"; do
    case "$row" in
      ignored|"no manifest")
        _ku_pair 0.1.0 0.2.0
        mkdir -p "$KU_OLD/.claude/roles" "$KU_NEW/.claude/roles"; printf 'the same in both kits\n' | tee "$KU_OLD/$doc" > "$KU_NEW/$doc"
        printf 'old\n' > "$KU_OLD/.claude/roles/changed.md"; printf 'new\n' > "$KU_NEW/.claude/roles/changed.md"
        _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
        rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1
        printf '.claude/\n' >> "$KU_T/.gitignore"; git -C "$KU_T" rm -rq --cached .claude >/dev/null 2>&1
        [ "$row" = ignored ] || rm -f "$KU_T/process/KIT-MANIFEST"
        git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "ignore .claude" >/dev/null 2>&1 ;;
      "marker named")
        _ku_pair 0.1.0 0.2.0
        printf '#   <!-- KIT-MODULE:<id> BEGIN -->\n#   <!-- KIT-MODULE:<id> END -->\ngrep "KIT-MODULE:.* BEGIN" "$1"\n' > "$KU_OLD/named.sh"
        { cat "$KU_OLD/named.sh"; echo '# the next version'; } > "$KU_NEW/named.sh"
        _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
        rm -rf "$KU_T"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1 ;;
      ladder) _lm_pair ;;
      config*) [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || continue; _us_upgrade_pair none 'PM|Dev|QA|Architect' ;;
    esac
    printf '.progress-records/\n' >> "$KU_T/.git/info/exclude"
    [ -z "$(git -C "$KU_T" status --porcelain)" ] || { cf "($row) (premise) the project is not clean before the upgrade"; continue; }
    mkdir -p "$KU_T/process/UPGRADE-CHECKLIST.md.new"
    for n in 1 2; do
      rm -rf "$KU_T/.progress-records"
      _ku_run up --into "$KU_T"
      [ "$(_ku_rc up)" = 1 ] && [ "$(_ku_recs "$KU_T/.progress-records" upgrade-write-failed)" -eq 1 ] || { cf "($row) (premise) run $n was not refused upgrade-write-failed: $(_ku_out up)"; continue 2; }
      [ "$row$n" != "config edited1" ] || { sed 's/^PROJECT_NAME=.*/PROJECT_NAME="Renamed Since"/' "$KU_T/scripts/config.sh" > "$SB_TMP/cfg" && cat "$SB_TMP/cfg" > "$KU_T/scripts/config.sh"; }
    done
    case "$row" in
      "marker named") cmp -s "$KU_NEW/named.sh" "$KU_T/named.sh" || cf "($row) (premise) the first run did not write named.sh" ;;
      ladder) grep -F '`m-dev`' "$KU_T/process/MODELS.md" >/dev/null 2>&1 || cf "($row) (premise) the first run did not convert process/MODELS.md" ;;
      config*) grep -F 'lib/config-lib.sh' "$KU_T/scripts/config.sh" >/dev/null || cf "($row) (premise) the first run did not convert scripts/config.sh"
               grep -qx -- '-Refactorer' "$KU_T/process/ROLES" 2>/dev/null || cf "($row) (premise) the first run did not write the role set to process/ROLES" ;;
    esac
    cmd="$(grep '^  cd ' "$SB_TMP/up.out")"
    [ -n "$cmd" ] || { cf "($row) the refusal prints no undo command: $(_ku_out up)"; continue; }
    ( cd "$KU_ELSE" && bash -c "$cmd" ) > "$SB_TMP/undo.out" 2>&1 || cf "($row) the printed undo failed: $(tr '\n' '|' < "$SB_TMP/undo.out" | cut -c1-300) from: $cmd"
    st="$(git -C "$KU_T" status --porcelain --untracked-files=all)"
    if [ "$row" = "config edited" ]; then
      grep -F 'Renamed Since' "$KU_T/scripts/config.sh" >/dev/null || cf "($row) the printed undo threw away a value changed since the first run"
      ( cd "$KU_T" && bash -c '. ./scripts/config.sh && [ "$PROJECT_NAME" = "Renamed Since" ]' ) > "$SB_TMP/cfg.out" 2>&1 \
        || cf "($row) scripts/config.sh, kept with its edit, does not source after the printed undo: $(tr '\n' '|' < "$SB_TMP/cfg.out" | cut -c1-200)"
      st="$(printf '%s\n' "$st" | grep -vxF -e ' M scripts/config.sh' -e '?? scripts/lib/config-lib.sh')"
    fi
    [ -z "$st" ] || cf "($row) after the printed undo the tree is not as it was: $(printf '%s' "$st" | tr '\n' '|' | cut -c1-300)"
    says="$(sed -n '/^  It leaves these/,$p' "$SB_TMP/up.out" | sed -n 's/^    //p' | tr '\n' ' ')"; want=""
    case "$row" in ignored) want=".claude/roles/changed.md " ;; "config edited") want="scripts/config.sh scripts/lib/config-lib.sh " ;; esac
    [ "$says" = "$want" ] || cf "($row) the undo names '$says' as left, want '$want'"
    case "$row" in ignored|"no manifest") [ -f "$KU_T/$doc" ] || cf "($row) the printed undo deleted $doc, which git holds no copy of" ;; esac
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE COMMANDS AN UPGRADE PRINTS RUN AS PRINTED IN A FOLDER WHOSE NAME HOLDS A SPACE, AND WHAT IT ADDS AND LISTS IS TRUE.
# Rows: (review) step 1's git commands; (finish) step 4's command; (gone) the discard command of a checklist that is gone, whose
# path also holds an apostrophe; (installer) install-kit.sh, new upstream, is not added to a project that has a kit, and the dry run
# and the summary say so.
# =============================================================================
case_the_commands_an_upgrade_prints_run_in_a_folder_whose_name_holds_a_space() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh's printed review, finish and discard commands run as printed in a folder whose name holds a space and an apostrophe; install-kit.sh is not added to a project that has a kit, and the dry run and the summary say so"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  local cmd cl t="$SB_TMP/the owner's project"
  _ku_pair 0.1.0 0.2.0
  printf '#!/bin/sh\n# KIT-DISPOSITION: DELETE-IF-UNUSED\n' > "$KU_NEW/install-kit.sh"; _ku_manifest "$KU_NEW"
  rm -rf "$KU_T"; KU_T="$t"; _ku_target "$KU_T" "$KU_OLD" >/dev/null 2>&1; cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run dry --dry-run --into "$KU_T"
  grep -F 'would not add: install-kit.sh' "$SB_TMP/dry.out" >/dev/null || cf "(installer) the dry run does not say install-kit.sh would not be added: $(_ku_out dry)"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "staging exited $(_ku_rc up): $(_ku_out up)"
  cmd="$(sed -n 's/^  1\. Review: //p' "$SB_TMP/up.out")"
  [ -n "$cmd" ] && ( cd "$KU_ELSE" && bash -ec "$cmd" ) > "$SB_TMP/review.out" 2>&1 || cf "(review) step 1 failed as printed: $cmd -> $(tr '\n' '|' < "$SB_TMP/review.out" | cut -c1-200)"
  [ ! -e "$KU_T/install-kit.sh" ] || cf "(installer) install-kit.sh was added to a project that has a kit"
  grep -F 'not added: install-kit.sh' "$SB_TMP/up.out" >/dev/null || cf "(installer) the summary does not say install-kit.sh was not added: $(_ku_out up)"
  [ -f "$KU_T/e.txt" ] || cf "(installer) (control) another new file, e.txt, was not added"
  sed -e '/^- \[ \] merge /s/^- \[ \] /- [k] /' -e 's/^- \[ \] /- [x] /' "$cl" > "$SB_TMP/cl" && cp "$SB_TMP/cl" "$cl"
  git -C "$KU_T" add -A >/dev/null 2>&1 && git -C "$KU_T" commit -qm "stage and mark" >/dev/null 2>&1
  # (gone) on a copy: the checklist removed and committed, --finish prints the discard among its routes
  local keep="$KU_T"; KU_T="$SB_TMP/a second owner's one"; rm -rf "$KU_T"; cp -R "$keep" "$KU_T"
  { git -C "$KU_T" rm -q "$KU_CHECKLIST_REL" && git -C "$KU_T" commit -qm "drop it"; } > "$SB_TMP/drop.out" 2>&1 \
    || cf "(gone) (premise) git did not take the checklist out: $(tr '\n' '|' < "$SB_TMP/drop.out" | cut -c1-300)"
  _ku_run gone --finish --into "$KU_T"
  cmd="$(grep -F 'Discard the staged kit upgrade' "$SB_TMP/gone.out" | tail -1)"
  [ -n "$cmd" ] || cf "(gone) (premise) no discard command is printed: $(_ku_out gone)"
  ( cd "$KU_ELSE" && bash -c "$cmd" ) > "$SB_TMP/discard.out" 2>&1 || cf "(gone) the discard failed as printed: $(tr '\n' '|' < "$SB_TMP/discard.out" | cut -c1-240)"
  [ ! -e "$KU_T/.kit-upgrade" ] || cf "(gone) the printed discard left the staging directory"
  KU_T="$keep"
  # (finish) step 4 names the project's own copy; the target of this fixture carries the new kit's after staging
  cmd="$(sed -n 's/^  4\. //p' "$SB_TMP/up.out")"
  [ -n "$cmd" ] && ( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR bash -c "$cmd" ) > "$SB_TMP/four.out" 2>&1 || cf "(finish) step 4 failed as printed: $cmd -> $(tr '\n' '|' < "$SB_TMP/four.out" | cut -c1-240)"
  [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.2.0 ] || cf "(finish) step 4 did not stamp the version"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --finish TAKES THE LOCK BEFORE IT READS ANYTHING.
# Two at once read files the other was writing and removing, and one or both said that nothing was written. A live holder of the
# project's module lock (this shell's pid) refuses --finish module-busy with nothing changed; the lock gone, it finishes.
# =============================================================================
case_kit_upgrade_finish_refuses_while_another_run_holds_the_lock() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh --finish refuses module-busy, with nothing changed, while another live run holds the project's lock, and finishes once it is gone"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  _ku_judge_stage lk; printf 'x\n' > "$KU_T/DONE-MARKER"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "marker" >/dev/null 2>&1
  mkdir "$KU_T/.git/kit-module.lock"; printf '%s\n' "$$" > "$KU_T/.git/kit-module.lock/pid"
  _ku_run lk-busy --finish --into "$KU_T"
  [ "$(_ku_rc lk-busy)" = 1 ] && [ "$(_ku_recs "$KU_T/.progress-records" module-busy)" -eq 1 ] || cf "--finish beside a live holder was not refused module-busy (exit $(_ku_rc lk-busy)): $(_ku_out lk-busy)"
  [ -f "$KU_CL" ] && [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ] && [ ! -e "$KU_T/process/upgrades" ] || cf "the refused --finish changed the tree: $(git -C "$KU_T" status --porcelain | tr '\n' '|' | cut -c1-240)"
  rm -rf "$KU_T/.git/kit-module.lock"
  if [ "$(cat "$KU_T/process/KIT-VERSION")" = 0.1.0 ]; then
    _ku_run lk-fin --finish --into "$KU_T"
    [ "$(_ku_rc lk-fin)" = 0 ] || cf "--finish with the lock gone exited $(_ku_rc lk-fin): $(_ku_out lk-fin)"
  fi
  [ ! -e "$KU_T/.git/kit-module.lock" ] || cf "--finish left its lock behind"
  finish "$L"
  teardown
}
