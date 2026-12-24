# KIT-CLASS: MIXED — self-test harness, the stamped-project migration's cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/unstamp.sh — sourced by scripts/test/run.sh, never run on its own.
# One class: a project that an older kit-init.sh STAMPED (its issue prefix, trunk and role set written into kit
# files) still holds those stamped copies, and the upgrade must put the kit's copy back only where it can SHOW the
# file differs from the old shipped copy by nothing but the stamps. The old stamping is gone from kit-init.sh, so
# the fixtures below reproduce it (_us_legacy_stamp) from the shapes it wrote.
# These cases go with scripts/lib/unstamp.sh and are deleted with it.
# =============================================================================

# _us_old_kit <dir> — a small OLD kit as it shipped, before any stamp: two role documents, two templates, the
# full scripts/config.sh (its seven value lines and one function), the trunk's last-resort name, the hook with
# its role set and a script that carries the same set, and the manifest that hashes every file.
_us_old_kit() {
  local d="$1"
  mkdir -p "$d/.claude/roles" "$d/.claude/templates" "$d/scripts/lib" "$d/scripts/githooks" "$d/process"
  cat > "$d/.claude/roles/dev.md" <<'US_EOF'
# Dev — implementation hat
<!-- KIT-CLASS: KIT — a role document. -->
`<trunk>` is the project's single trunk branch (default `main`).
Branch `feature/<PREFIX>-NNN-<slug>`; a commit subject names `<PREFIX>-123`. Rebase onto <trunk> and say main once more: main.
The marker `KIT-DISPOSITION: -` is never rewritten, and a citation KIT-001 (a digit follows) is left as it is.
US_EOF
  cat > "$d/.claude/roles/pm.md" <<'US_EOF'
# PM — product hat
<!-- KIT-CLASS: KIT — a role document. -->
`<trunk>` is the project's single trunk branch (default `main`).
A card is `<PREFIX>-001`, its parent `<PREFIX>-Y`.
The dev rhythm, the release train and the trunk line are the document's own words, whatever the project calls its trunk.
US_EOF
  cat > "$d/.claude/templates/ISSUE.template.md" <<'US_EOF'
<!-- KIT-CLASS: KIT — the card template. KIT-DISPOSITION: - -->
id: <PREFIX>-NNN
branch: feature/<PREFIX>-NNN-slug
base: <trunk>
US_EOF
  cat > "$d/.claude/templates/PRD.template.md" <<'US_EOF'
<!-- KIT-CLASS: KIT — the PRD template. -->
A PRD cites <PREFIX>-NNN and merges to <trunk>.
US_EOF
  cat > "$d/scripts/config.sh" <<'US_EOF'
#!/usr/bin/env bash
# KIT-CLASS: KIT — the shared knobs and the functions that read them.
ISSUE_PREFIX="${ISSUE_PREFIX:-KIT}"
PRD_PREFIX="${PRD_PREFIX:-PRD}"
PROJECT_NAME="${PROJECT_NAME:-Demo Project}"
QA_COMPLETE_THRESHOLD="${QA_COMPLETE_THRESHOLD:-10}"
CODE_GLOBS=(
)
TEST_GLOBS=(
)
POST_MERGE_PREP=''
validate_slug() { printf '%s' "$1" | grep -E '^[a-z0-9]+(-[a-z0-9]+)*$' >/dev/null; }
US_EOF
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: KIT — the trunk resolution.' 'KWT_TRUNK_LAST_RESORT="${KWT_TRUNK_LAST_RESORT:-main}"' > "$d/scripts/lib/kanban-worktree.sh"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: MIXED — the commit-message hook.' "ROLE_PREFIXES='PM|Dev|QA|Architect|Refactorer'" 'echo hook' > "$d/scripts/githooks/commit-msg"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: KIT — the mover.' "ROLE_SET_DEFAULT='PM|Dev|QA|Architect|Refactorer'" 'echo move' > "$d/scripts/move-issue.sh"
  [ "${2:-manifest}" = nomanifest ] || _ku_manifest "$d"
}

# _us_legacy_stamp <dir> <prefix> <trunk> [<roles>] — what an older kit-init.sh did to those files: the prefix
# (<PREFIX>, and KIT- before a non-digit) into the role documents and templates with the marker keys spared, the
# trunk word (in a role document only when it is not main, in a template always), the values and the receipt
# into scripts/config.sh, and the role set into the two scripts that carry it.
_us_legacy_stamp() {
  local d="$1" p="$2" t="$3" r="${4:-}" f keys='KIT-CLASS: KIT-DISPOSITION: KIT-MODULES: KIT-FEEDBACK' k hide=() back=()
  for k in $keys; do hide+=(-e "s|$k|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|g"); back+=(-e "s|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|$k|g"); done
  for f in "$d"/.claude/roles/*.md "$d"/.claude/roles/archive/*.md "$d"/.claude/templates/*.md; do
    [ -f "$f" ] || continue
    sed -i.bak -e "s|<PREFIX>|$p|g" "$f"
    sed -i.bak -E "${hide[@]}" "$f"
    sed -i.bak -E -e "s|KIT-([^0-9])|$p-\1|g" "$f"
    sed -i.bak -E "${back[@]}" "$f"
    case "$f" in
      */templates/*) sed -i.bak -e "s|<trunk>|$t|g" "$f" ;;
      *) if [ "$t" != main ]; then
           sed -i.bak -E "s@(^|[^A-Za-z])main([^A-Za-z]|\$)@\1$t\2@g" "$f"; sed -i.bak -E "s@(^|[^A-Za-z])main([^A-Za-z]|\$)@\1$t\2@g" "$f"
         fi ;;
    esac
    rm -f "$f.bak"
  done
  sed -i.bak -e "s|^ISSUE_PREFIX=.*|ISSUE_PREFIX=\"\${ISSUE_PREFIX:-$p}\"|" "$d/scripts/config.sh"; rm -f "$d/scripts/config.sh.bak"
  printf '\n# Stamped by scripts/kit-init.sh on 2026-01-01 — prefix %s, trunk %s (kit-init.sh --help explains the re-run refusal).\n' "$p" "$t" >> "$d/scripts/config.sh"
  if [ -n "$r" ]; then
    for f in "$d/scripts/githooks/commit-msg" "$d/scripts/move-issue.sh"; do
      sed -i.bak -e "s@PM|Dev|QA|Architect|Refactorer@$r@g" "$f"; rm -f "$f.bak"
    done
  fi
}

# _us_verdicts <project> <new-kit> — one line per file the stamp could have touched: <path> PROVEN or <path> REFUSED,
# or the library's state when it could not start. Reads the project's own manifest rows as the old rows.
_us_verdicts() {
  local proj="$1" src="$2" lib="$REAL_SCRIPTS/lib/unstamp.sh"
  bash -c '
    . "$1" || exit 9
    kit_us_init "$2" "$3" || { echo "STATE $KUS_STATE"; exit 0; }
    t="$(mktemp)"
    for p in $(cd "$3" && find . -type f | sed "s|^\./||" | LC_ALL=C sort); do
      kit_us_member "$p" || continue
      oh="$(awk -F"  " -v p="$p" "\$2 == p { print \$1 }" "$2/process/KIT-MANIFEST")"
      if kit_us_prove "$p" "$oh" "$t"; then echo "$p PROVEN"; else echo "$p REFUSED"; fi
    done
    rm -f "$t"' _ "$lib" "$proj" "$src" 2>&1
}

# =============================================================================
# CASE — THE MIGRATION ACCEPTS ONLY WHAT THE PROJECT'S OWN OLD MANIFEST ROW PROVES. A stamped file is reversed at the
# anchors the stamp wrote and hashed against the row the project holds for it; equal means the file is the old shipped
# copy plus the stamps and nothing else, so the kit's copy may replace it; anything else is refused and untouched.
# A proof that read "close enough" would replace an adopter's own edit in silence, so the refusals are the point.
# Rows: a pristine stamped tree proves every file it could have touched; a role document with a line appended, a
# config function line edited and a stamped id hand-changed are each refused; a filled config proves; a prefix changed
# in config.sh since the stamp proves (the receipt, not the current value, is what was stamped); a hook role set
# proves the two scripts; a tree with no manifest, and one with no receipt, say so and prove nothing.
# =============================================================================
case_unstamp_accepts_only_what_the_old_manifest_row_proves() {
  cf_reset
  local L="the stamp migration proves a file only when reversing the stamps reproduces the project's own old manifest row: a pristine stamped tree, a filled config, a changed ISSUE_PREFIX and a role set prove; an edited role document, an edited config function and a hand-changed stamped id are refused; no manifest and no receipt prove nothing"
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree (the migration is deleted two releases after the stamping stopped)"; return; }
  local d old v
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  old="$d/old"; _us_old_kit "$old"
  _us_tree() {  # <name> <prefix> <trunk> [<roles>] — a stamped copy of the old kit, at $d/<name>
    cp -R "$old" "$d/$1"; _us_legacy_stamp "$d/$1" "$2" "$3" "${4:-}"
  }
  # (a) r0: a pristine stamped tree proves every file it could have touched.
  _us_tree r0 XYZ main
  v="$(_us_verdicts "$d/r0" "$old")"
  [ "$(printf '%s\n' "$v" | grep -c ' PROVEN$')" -eq 5 ] || cf "(a) a pristine stamped tree did not prove all five files (two role documents, two templates, config.sh): $(printf '%s' "$v" | tr '\n' '|')"
  [[ "$v" != *REFUSED* ]] || cf "(a) a pristine stamped tree had a refusal: $(printf '%s' "$v" | tr '\n' '|')"
  # (b) r1: a line appended to dev.md is an edit beyond the stamps: refused, the others still prove.
  _us_tree r1 XYZ main; printf 'our own rule\n' >> "$d/r1/.claude/roles/dev.md"
  v="$(_us_verdicts "$d/r1" "$old")"
  [[ "$v" == *".claude/roles/dev.md REFUSED"* ]] || cf "(b) an edited dev.md was not refused: $(printf '%s' "$v" | tr '\n' '|')"
  [ "$(printf '%s\n' "$v" | grep -c ' PROVEN$')" -eq 4 ] || cf "(b) the four untouched files did not still prove: $(printf '%s' "$v" | tr '\n' '|')"
  # (c) r2: a config the adopter filled the way day one asks still proves; its values are put back before the hash.
  _us_tree r2 XYZ main
  perl -0pi -e 's/CODE_GLOBS=\(\n\)/CODE_GLOBS=(\n  "E|src\/*"\n)/; s/POST_MERGE_PREP=\x27\x27/POST_MERGE_PREP=\x27npm ci\x27/; s/QA_COMPLETE_THRESHOLD:-10/QA_COMPLETE_THRESHOLD:-25/' "$d/r2/scripts/config.sh"
  { grep -qF 'npm ci' "$d/r2/scripts/config.sh" && grep -qF 'QA_COMPLETE_THRESHOLD:-25' "$d/r2/scripts/config.sh" && grep -qF 'E|src' "$d/r2/scripts/config.sh"; } || _fixture_die "case_unstamp_accepts_only_what_the_old_manifest_row_proves: the perl edit did not fill config.sh, so row (c) would prove an unfilled one"
  v="$(_us_verdicts "$d/r2" "$old")"
  [[ "$v" == *"scripts/config.sh PROVEN"* ]] || cf "(c) a filled config did not prove: $(printf '%s' "$v" | tr '\n' '|')"
  # (d) r3: one function line of config.sh edited is an edit beyond the stamps: refused.
  _us_tree r3 XYZ main; sed -i.bak 's/a-z0-9\]+/a-z0-9_]+/' "$d/r3/scripts/config.sh"; rm -f "$d/r3/scripts/config.sh.bak"
  v="$(_us_verdicts "$d/r3" "$old")"
  [[ "$v" == *"scripts/config.sh REFUSED"* ]] || cf "(d) an edited config function was not refused: $(printf '%s' "$v" | tr '\n' '|')"
  # (e) r4: a stamped example id changed by hand (XYZ-001 -> ABC-001) cannot be reversed to the row: refused.
  _us_tree r4 XYZ main; sed -i.bak 's/XYZ-001/ABC-001/' "$d/r4/.claude/roles/pm.md"; rm -f "$d/r4/.claude/roles/pm.md.bak"
  v="$(_us_verdicts "$d/r4" "$old")"
  [[ "$v" == *".claude/roles/pm.md REFUSED"* ]] || cf "(e) a hand-changed stamped id was not refused: $(printf '%s' "$v" | tr '\n' '|')"
  # (f) r5: ISSUE_PREFIX changed in config.sh after the stamp: the receipt's prefix is what the documents carry, so all prove.
  _us_tree r5 XYZ main; sed -i.bak 's/ISSUE_PREFIX:-XYZ/ISSUE_PREFIX:-NEWP/' "$d/r5/scripts/config.sh"; rm -f "$d/r5/scripts/config.sh.bak"
  v="$(_us_verdicts "$d/r5" "$old")"
  [ "$(printf '%s\n' "$v" | grep -c ' PROVEN$')" -eq 5 ] || cf "(f) a prefix changed since the stamp did not leave all five proven: $(printf '%s' "$v" | tr '\n' '|')"
  # (g) b0: another prefix, a trunk that is not main, and a role set: the two role scripts join and all seven prove.
  _us_tree b0 ABC develop 'PM|Dev|QA|Architect'
  v="$(_us_verdicts "$d/b0" "$old")"
  [ "$(printf '%s\n' "$v" | grep -c ' PROVEN$')" -eq 7 ] && [[ "$v" != *REFUSED* ]] || cf "(g) a developed trunk and a role set did not prove all seven files: $(printf '%s' "$v" | tr '\n' '|')"
  # (h) n0: no manifest, and n1: no receipt, say so and prove nothing.
  _us_tree n0 XYZ main; rm -f "$d/n0/process/KIT-MANIFEST"
  v="$(_us_verdicts "$d/n0" "$old")"
  [ "$v" = "STATE no-manifest" ] || cf "(h) a tree with no manifest did not say so: $(printf '%s' "$v" | tr '\n' '|')"
  _us_tree n1 XYZ main; grep -v 'Stamped by scripts/kit-init.sh' "$d/n1/scripts/config.sh" > "$d/n1/c" && mv "$d/n1/c" "$d/n1/scripts/config.sh"
  v="$(_us_verdicts "$d/n1" "$old")"
  [ "$v" = "STATE no-receipt" ] || cf "(h) a tree with no receipt did not say so: $(printf '%s' "$v" | tr '\n' '|')"
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — A TRUNK NAMED LIKE ONE OF THE DOCUMENTS' OWN WORDS DOES NOT STOP THE PROOF. The old stamp rewrote the word `main` in a role
# document and the blank `<trunk>` in a template; a project whose trunk is `dev`, `trunk` or `release` has those very words all through
# the shipped text, and reversing every whole word equal to the trunk puts `main` where the kit never had it, so no document of such a
# project could be proven and every one became a merge item that asked an adopter who changed nothing to re-apply their edits.
# This case runs the role documents and templates this kit SHIPS through the old stamp and back, for the trunks that collide with them
# and for two that do not (main, develop): every one proves.
# =============================================================================
case_unstamp_proves_the_shipped_documents_for_a_trunk_named_like_their_own_words() {
  cf_reset
  local L="the stamp migration proves every shipped role document and template after the old stamp for the trunks main, develop, dev, trunk and release, the three that are words of the documents themselves included"
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree (the migration is deleted two releases after the stamping stopped)"; return; }
  [ -d "$REAL_REPO_ROOT/.claude/roles" ] && [ -d "$REAL_REPO_ROOT/.claude/templates" ] || { skp "$L" "this tree holds no .claude/roles or .claude/templates to run through the stamp"; return; }
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifest with"; return; }
  local d old t v want
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  old="$d/old"; _us_old_kit "$old" nomanifest
  rm -rf "$old/.claude/roles" "$old/.claude/templates"; mkdir -p "$old/.claude"
  cp -R "$REAL_REPO_ROOT/.claude/roles" "$old/.claude/roles"; cp -R "$REAL_REPO_ROOT/.claude/templates" "$old/.claude/templates"
  # What this tree ships may itself carry a project's stamp (an adopted tree whose documents were never reverted): only the notation is the operand.
  grep -rqF '<PREFIX>' "$old/.claude/roles" "$old/.claude/templates" 2>/dev/null \
    || { rm -rf "${d:?}"; skp "$L" "the role documents this tree holds carry no <PREFIX> notation, so there is no shipped text to stamp"; return; }
  # This kit's templates explain their own notation in a header ("`<PREFIX>` and `<trunk>` below are NOTATION"), a sentence no older kit shipped
  # and one the old stamp would have rewritten without a trailing dash: the lines are taken out so the operand is the shape the old stamp worked on.
  find "$old/.claude" -type f -name '*.md' -exec sed -i.bak '/<PREFIX>[^-]/d' {} + && find "$old/.claude" -name '*.bak' -delete
  _ku_manifest "$old"
  want="$(cd "$old" && find .claude/roles .claude/templates -type f -name '*.md' | wc -l | tr -d ' ')"
  [ "$want" -gt 0 ] || _fixture_die "${FUNCNAME[0]}: no shipped document found to stamp."
  for t in main develop dev trunk release; do
    cp -R "$old" "$d/p-$t"; _us_legacy_stamp "$d/p-$t" ABC "$t"
    v="$(_us_verdicts "$d/p-$t" "$old" | grep '^\.claude/')"
    [ "$(printf '%s\n' "$v" | grep -c ' PROVEN$')" -eq "$want" ] \
      || cf "(trunk $t) the stamped documents did not all prove: $(printf '%s\n' "$v" | grep REFUSED | tr '\n' '|' | cut -c1-300)"
  done
  rm -rf "${d:?}"
  finish "$L"
}

# _us_upgrade_pair <edit> [<roles> [<trunk>]] — KU_OLD, KU_NEW, KU_T, KU_ELSE for an upgrade 0.1.0 -> 0.2.0 of a stamped project. The old kit holds
# the small stampable files of _us_old_kit; the new kit changes one line of dev.md, leaves the two templates and pm.md as they were, turns
# scripts/config.sh into the values stub beside scripts/lib/config-lib.sh, and brings scripts/lib/role-set.sh, scripts/lib/unstamp.sh and
# process/ROLES. The target is the old kit, committed, stamped the way an older kit-init.sh did (prefix XYZ, trunk main, the role set
# <roles> when given), committed, then <edit>: `none`, `dev` (a line appended to dev.md), or `plain` (dev.md put back to the old kit's bytes, so it holds no stamp, with a line appended), and committed.
_us_upgrade_pair() {
  KU_OLD="$SB_TMP/kit-old"; KU_NEW="$SB_TMP/kit-new"; KU_T="$SB_TMP/project"; KU_ELSE="$SB_TMP/elsewhere"
  rm -rf "$KU_OLD" "$KU_NEW" "$KU_T" "$KU_ELSE"; mkdir -p "$KU_ELSE"
  _ku_kit "$KU_OLD" 0.1.0 old; _ku_kit "$KU_NEW" 0.2.0 new
  _us_old_kit "$KU_OLD" nomanifest
  _us_old_kit "$KU_NEW" nomanifest
  printf 'Kit rule added in the new release.\n' >> "$KU_NEW/.claude/roles/dev.md"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: MIXED — kit FRAME (scripts/lib/config-lib.sh, which this file sources); PROJECT VALUES (the declarations below). See process/EXTRACTION.md.' \
    '# KIT-DISPOSITION: FILL — yours.' 'ISSUE_PREFIX="${ISSUE_PREFIX:-KIT}"' 'PRD_PREFIX="${PRD_PREFIX:-PRD}"' 'PROJECT_NAME="${PROJECT_NAME:-Demo Project}"' \
    'QA_COMPLETE_THRESHOLD="${QA_COMPLETE_THRESHOLD:-10}"' 'CODE_GLOBS=(' ')' 'TEST_GLOBS=(' ')' "POST_MERGE_PREP=''" '' \
    '. "${BASH_SOURCE[0]%/*}/lib/config-lib.sh" || return 1' > "$KU_NEW/scripts/config.sh"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: KIT — the config frame.' "validate_slug() { printf '%s' \"\$1\" | grep -E '^[a-z0-9]+(-[a-z0-9]+)*\$' >/dev/null; }" > "$KU_NEW/scripts/lib/config-lib.sh"
  cp "$REAL_SCRIPTS/lib/role-set.sh" "$REAL_SCRIPTS/lib/unstamp.sh" "$KU_NEW/scripts/lib/"
  cp "$REAL_REPO_ROOT/process/ROLES" "$KU_NEW/process/ROLES"
  _ku_manifest "$KU_OLD"; _ku_manifest "$KU_NEW"
  mkdir -p "$KU_T"; cp -R "$KU_OLD/." "$KU_T/"
  git init -q "$KU_T"; git -C "$KU_T" config user.email "test@sandbox.invalid"; git -C "$KU_T" config user.name "Sandbox Test"; git -C "$KU_T" config commit.gpgsign false
  git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "kit, as shipped"
  _us_legacy_stamp "$KU_T" XYZ "${3:-main}" "${2:-}"
  git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "kit-init, as an older kit ran it"
  case "$1" in
    dev) printf 'our own rule\n' >> "$KU_T/.claude/roles/dev.md"; git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "local law" ;;
    plain) cp "$KU_OLD/.claude/roles/dev.md" "$KU_T/.claude/roles/dev.md"; printf 'our own rule\n' >> "$KU_T/.claude/roles/dev.md"; git -C "$KU_T" add -A && git -C "$KU_T" commit -qm "local law over an unstamped copy" ;;
  esac
}

# =============================================================================
# CASE — A STAMPED FILE THE MIGRATION CAN PROVE IS REPLACED WITHOUT A MERGE ITEM. The kit changes one line of
# a role document, the project's copy differs from the old shipped one only by the stamps; before, that was a merge item with 22 stamped
# lines on the project's side, now the file is the new kit's copy byte for byte and nothing is left to merge.
# Rows: dev.md equals the new kit's copy and is no merge item; the values reach scripts/config.sh (the stub, with the project's prefix and
# receipt, beside the library the upgrade placed); the checklist carries no "stamp what arrived" item.
# =============================================================================
case_upgrade_replaces_a_proven_stamped_file_without_a_merge_item() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh puts the new kit's copy over a stamped file it can prove holds only stamps (dev.md, one kit line changed): byte-identical, no merge item, scripts/config.sh becomes the values stub with the project's prefix and receipt beside the library, and no \"stamp what arrived\" item is written"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree (the migration is deleted two releases after the stamping stopped)"; teardown; return; }
  _us_upgrade_pair none
  local cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  cmp -s "$KU_T/.claude/roles/dev.md" "$KU_NEW/.claude/roles/dev.md" || cf "dev.md is not the new kit's copy: $(head -3 "$KU_T/.claude/roles/dev.md" | tr '\n' '|')"
  grep -F 'merge .claude/roles/dev.md' "$cl" >/dev/null && cf "dev.md is a merge item although the migration can prove it holds only stamps"
  grep -q 'lib/config-lib.sh' "$KU_T/scripts/config.sh" && grep -q 'ISSUE_PREFIX:-XYZ' "$KU_T/scripts/config.sh" && grep -q '^# Stamped by scripts/kit-init.sh' "$KU_T/scripts/config.sh" \
    || cf "scripts/config.sh is not the values stub with the project's prefix and receipt: $(cat "$KU_T/scripts/config.sh" | tr '\n' '|' | cut -c1-300)"
  [ -f "$KU_T/scripts/lib/config-lib.sh" ] || cf "scripts/lib/config-lib.sh did not arrive, so the stub has nothing to source"
  grep -F 'stamp what arrived' "$cl" >/dev/null && cf "the checklist still carries a 'stamp what arrived' item: nothing is stamped any more"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A PROVEN STAMPED FILE THE KIT DID NOT CHANGE IS PUT BACK TO ITS SHIPPED BYTES TOO. The ordinary pass leaves a file the kit did
# not change as the project has it, which for a stamped template means it stays stamped for ever; the migration restores it, so the
# next release that does change it replaces it like any other file.
# Rows: pm.md and both templates (unchanged by the kit) equal the new kit's copies after the run, and are counted as put back, not as merge items.
# =============================================================================
case_upgrade_restores_a_proven_file_the_kit_did_not_change() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh restores a proven stamped file the kit did not change (pm.md and the templates) to its shipped bytes, and reports them as put back"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  _us_upgrade_pair none
  local f
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  for f in .claude/roles/pm.md .claude/templates/ISSUE.template.md .claude/templates/PRD.template.md; do
    cmp -s "$KU_T/$f" "$KU_NEW/$f" || cf "$f, which the kit did not change, was left stamped: $(grep -m1 'XYZ' "$KU_T/$f")"
  done
  grep -F "put back to the kit's copy" "$SB_TMP/up.out" >/dev/null || cf "the summary does not say files were put back: $(_ku_out up)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A STAMPED FILE THE MIGRATION CANNOT PROVE IS NAMED, WITH THE REASON, AND LEFT EXACTLY AS IT IS. The adopter appended a line to dev.md:
# reversing the stamps does not give the old shipped bytes, so the file is the adopter's. It is not a run refusal (the contract keeps those for
# the run as a whole); it is a merge item that says the cause is the adopter's edit and not the kit's stamp, and one line says what to do.
# Rows: dev.md keeps the adopter's line and the stamps; its merge item carries the new reason and the new copy is staged; a Next line is in the
# checklist; the other files the migration could prove are still put back.
# =============================================================================
case_upgrade_names_an_unprovable_file_and_why() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh leaves a stamped file it cannot prove untouched and names it as a merge item with the reason that the kit cannot tell this project's edits from kit-init's stamps, with a next step, while the files it can prove are still put back"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  _us_upgrade_pair dev
  local cl="$KU_T/$KU_CHECKLIST_REL" item
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0 (an unprovable file is a merge item, not a refusal): $(_ku_out up)"
  grep -qx 'our own rule' "$KU_T/.claude/roles/dev.md" && grep -q 'XYZ-' "$KU_T/.claude/roles/dev.md" || cf "dev.md was touched although it could not be proven"
  item="$(grep -F 'merge .claude/roles/dev.md' "$cl" | head -1)"
  [ -n "$item" ] || cf "dev.md is not a merge item"
  [[ "$item" == *"cannot tell this project's own edits from kit-init's stamps"* ]] || cf "dev.md's merge item does not say why: $item"
  [[ "$item" == *".kit-upgrade/files/_claude/roles/dev.md.kit-new"* ]] || cf "dev.md's merge item does not name its staged new copy: $item"
  [ -f "$KU_T/.kit-upgrade/files/_claude/roles/dev.md.kit-new" ] || cf "dev.md's new copy is not staged"
  grep -F 'stamped files that could not be shown' "$SB_TMP/up.out" | grep -F '(.claude/roles/dev.md)' >/dev/null || cf "the summary counts the stamped files it could not prove and does not name dev.md: $(grep -F 'stamped files' "$SB_TMP/up.out")"
  grep -F 'could not be rebuilt: diff this project' "$cl" | grep -F 'leave <PREFIX> and <trunk> as written' >/dev/null || cf "the checklist carries no line saying what to do with such a merge item"
  cmp -s "$KU_T/.claude/roles/pm.md" "$KU_NEW/.claude/roles/pm.md" || cf "pm.md, which could be proven, was not put back"
  finish "$L"
  teardown
}

# _us_verify_line — the Verify: line of the Action required item that tells a project to commit what the upgrade did to its stamped files, read
# from the notes or, once a cut has rolled its release there, the history. Empty when neither has such an item.
_us_verify_line() {
  notes_verify_line '- **Commit what the upgrade did to your stamped files'
}

# _us_verify_tree <dir> <prefix> <docs: stamped|shipped> <config: old|stub|stub-nolib> — a project as that Verify: line reads it: the role documents
# and templates it names, scripts/config.sh as the old full file or the values stub, and the library (or not).
_us_verify_tree() {
  local d="$1" p="$2" f
  mkdir -p "$d/.claude/roles/archive" "$d/.claude/templates" "$d/scripts/lib"
  for f in architect dev orchestrator pm qa refactorer; do printf 'Throughout, `<PREFIX>-NNN` is an id.\n' > "$d/.claude/roles/$f.md"; done
  printf 'Throughout, `<PREFIX>-NNN` is an id.\n' > "$d/.claude/roles/archive/ui-designer.md"
  for f in BUG ISSUE PRD REFACTOR SUBTASK; do printf 'id: <PREFIX>-NNN\n' > "$d/.claude/templates/$f.template.md"; done
  if [ "$3" = stamped ]; then
    for f in "$d"/.claude/roles/*.md "$d"/.claude/roles/archive/*.md "$d"/.claude/templates/*.md; do sed -i.bak "s|<PREFIX>|$p|g" "$f"; rm -f "$f.bak"; done
  fi
  case "$4" in
    old|old-withlib) printf '%s\n' "ISSUE_PREFIX=\"\${ISSUE_PREFIX:-$p}\"" "validate_slug() { :; }" > "$d/scripts/config.sh"
      [ "$4" != old-withlib ] || printf '%s\n' 'validate_slug() { :; }' > "$d/scripts/lib/config-lib.sh" ;;   # the library placed, the config not yet converted
    stub|stub-nolib)
      printf '%s\n' "ISSUE_PREFIX=\"\${ISSUE_PREFIX:-$p}\"" '. "${BASH_SOURCE[0]%/*}/lib/config-lib.sh"' > "$d/scripts/config.sh"
      [ "$4" = stub-nolib ] || printf '%s\n' 'validate_slug() { :; }' > "$d/scripts/lib/config-lib.sh" ;;
  esac
}

# =============================================================================
# CASE — THE VERIFY LINE OF THE UNSTAMP ACTION IS RIGHT ON EVERY TREE IT MEETS. --finish runs it in the project and refuses while it
# fails, so it must fail where the action is not done (the old config still in place, or the library lost) and where a role document or
# template still carries the project's prefix, and pass where it is done: a project whose prefix is itself PRD (the shipped text says
# PRD-NNN for the PRD id, so the prefix check cannot apply there) included.
# Rows (run with bash -c in each tree): old config + stamped docs 1; old config beside the placed library + shipped docs 1; stub + stamped docs 1; stub + shipped docs 0; stub without the
# library 1; another prefix 0; prefix PRD 0; one leftover stamped id after a hand merge 1; a stamped parked-role file the upgrade no
# longer ships, kept as it was, 0.
# =============================================================================
case_verify_line_of_the_unstamp_action() {
  cf_reset
  local L="the Verify: line of the unstamp Action required item exits 1 for the old config with stamped documents, the old config beside the placed library with the shipped documents, a stub with stamped documents, a stub whose library is gone and a hand merge that left one stamped id, and 0 for a stub with the shipped documents, another prefix, a prefix that is PRD and a stamped parked-role file the upgrade no longer ships, kept as it was"
  local line d rc
  line="$(_us_verify_line)"
  [ -n "$line" ] || { skp "$L" "the notes carry no such Action required item in this tree (the migration is deleted two releases after the stamping stopped)"; return; }
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  _v() {  # <name> <want rc> <prefix> <docs> <config> [<hand-edit: leftover>]
    mkdir -p "$d/$1"; _us_verify_tree "$d/$1" "$3" "$4" "$5"
    [ "${6:-}" != leftover ] || printf 'a hand merge kept %s-NNN\n' "$3" >> "$d/$1/.claude/roles/dev.md"
    [ "${6:-}" != parked ] || printf 'Throughout, `%s-NNN` is an id.\n' "$3" > "$d/$1/.claude/roles/archive/ui-designer.md"
    rc=0; ( cd "$d/$1" && bash -c "$line" >/dev/null 2>&1 ) || rc=$?
    if [ "$2" = 0 ]; then [ "$rc" -eq 0 ] || cf "$1: the Verify line exited $rc, want 0"; else [ "$rc" -ne 0 ] || cf "$1: the Verify line exited 0, want non-zero"; fi
  }
  _v a-old 1 XYZ stamped old
  _v a-conv 1 XYZ stamped stub
  _v a-oldcfg 1 XYZ shipped old-withlib
  _v a-new 0 XYZ shipped stub
  _v a-nolib 1 XYZ shipped stub-nolib
  _v b-new 0 ABC shipped stub
  _v a-prd 0 PRD shipped stub
  _v a-hand 1 XYZ shipped stub leftover
  _v a-parked 0 XYZ shipped stub parked
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — THE TWO "ALREADY CONVERTED" SKIPS CANNOT HIDE A LATER KIT CHANGE. A run that put the values stub and process/ROLES in place and was
# killed before its checklist is run again; both files then already read as converted, and a skip that looked only for the mark or for the
# library's name would leave them as they are even when the kit's copy has changed in the meantime. The skip holds only when what is there is
# the NEW kit's copy plus the project's own lines; otherwise the ordinary rules list the file.
# =============================================================================
case_unstamp_skips_do_not_hide_a_kit_change_made_after_the_first_run() {
  cf_reset
  make_sandbox
  local L="a values stub and a process/ROLES that an earlier run of the migration put in place are skipped only while they match the new kit's copy: once the kit has changed either, the run lists it as a merge item"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  _us_upgrade_pair none 'PM|Dev|QA'
  local cl="$KU_T/$KU_CHECKLIST_REL"
  _ku_run up1 --into "$KU_T"
  [ "$(_ku_rc up1)" = 0 ] || { cf "(control) the first run exited $(_ku_rc up1): $(_ku_out up1)"; finish "$L"; teardown; return; }
  grep -qF 'lib/config-lib.sh' "$KU_T/scripts/config.sh" && grep -qF 'Written by scripts/kit-upgrade.sh' "$KU_T/process/ROLES" \
    || { cf "(control) the first run converted neither scripts/config.sh nor process/ROLES"; finish "$L"; teardown; return; }
  # killed after its writes and before its checklist: the checklist and the staging are gone, what it wrote is committed
  rm -rf "$KU_T/.kit-upgrade" "$cl"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "the converted files" >/dev/null 2>&1
  # (control) the same kit again: neither file is listed
  _ku_run up2 --into "$KU_T"
  [ "$(_ku_rc up2)" = 0 ] || cf "(control) the second run exited $(_ku_rc up2): $(_ku_out up2)"
  if [ "$(_ku_rc up2)" = 0 ] && [ -f "$cl" ]; then
    grep -F 'merge scripts/config.sh' "$cl" >/dev/null && cf "(control) the unchanged kit made scripts/config.sh a merge item"
    grep -F 'merge process/ROLES' "$cl" >/dev/null && cf "(control) the unchanged kit made process/ROLES a merge item"
  fi
  rm -rf "$KU_T/.kit-upgrade" "$cl"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "again" >/dev/null 2>&1
  # the kit changes both since
  printf '# a line the kit added to the stub after the first run\n' >> "$KU_NEW/scripts/config.sh"
  printf '# a line the kit added to its role file after the first run\n' >> "$KU_NEW/process/ROLES"
  _ku_manifest "$KU_NEW"
  _ku_run up3 --into "$KU_T"
  [ "$(_ku_rc up3)" = 0 ] || { cf "the run over the changed kit exited $(_ku_rc up3): $(_ku_out up3)"; finish "$L"; teardown; return; }
  grep -F 'merge scripts/config.sh' "$cl" >/dev/null || cf "the kit changed the values stub and the run did not list scripts/config.sh: $(grep '^- \[' "$cl" | cut -c1-100 | tr '\n' '|')"
  grep -F 'merge process/ROLES' "$cl" >/dev/null || cf "the kit changed process/ROLES and the run did not list it: $(grep '^- \[' "$cl" | cut -c1-100 | tr '\n' '|')"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A ROLE SCRIPT THE MIGRATION COULD NOT MOVE TO process/ROLES NAMES A ROUTE THAT WORKS. When process/ROLES or the new
# scripts/lib/role-set.sh is itself a merge item, the stamped role set cannot be moved in this run. The item must not say "run this again"
# (a run again over a staged upgrade changes nothing); it names the lines to add to process/ROLES and what to do with the file.
# =============================================================================
case_unstamp_role_script_item_names_a_route_a_rerun_is_not() {
  cf_reset
  make_sandbox
  local L="a stamped role script whose set could not move to process/ROLES (that file being a merge item) is a merge item that names the lines to add there and does not tell the adopter to run the upgrade again"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  _us_upgrade_pair none 'PM|Dev|QA'
  local cl="$KU_T/$KU_CHECKLIST_REL" item
  printf '# the project'"'"'s own role file\nSpecial\n' > "$KU_T/process/ROLES"; git -C "$KU_T" add -A >/dev/null 2>&1; git -C "$KU_T" commit -qm "own roles" >/dev/null 2>&1
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || { cf "the upgrade exited $(_ku_rc up): $(_ku_out up)"; finish "$L"; teardown; return; }
  grep -F 'merge process/ROLES' "$cl" >/dev/null || cf "(control) process/ROLES is not a merge item, so the role scripts had a place to move to"
  item="$(grep -F 'merge scripts/move-issue.sh' "$cl" | head -1)"
  [ -n "$item" ] || { cf "scripts/move-issue.sh, whose set could not move, is not a merge item: $(grep '^- \[' "$cl" | cut -c1-100 | tr '\n' '|')"; finish "$L"; teardown; return; }
  [[ "$item" != *"run this again"* ]] || cf "the item sends the adopter to run the upgrade again, which changes nothing: $item"
  [[ "$item" == *"-Architect"* && "$item" == *"-Refactorer"* ]] || cf "the item does not name the lines the project's set needs in process/ROLES: $item"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A LINE THE NEW KIT REWROTE CANNOT GUIDE THE REVERSAL, AND SAYS SO TRUTHFULLY. The reversal of the trunk is guided by the new kit's
# own lines (a line the kit still has proves the documents' native words are not stamps). Where the kit rewrote the one line that holds both the
# shipped trunk word and a word equal to the project's trunk, nothing guides it: with a trunk named `trunk` the file cannot be rebuilt, and is a merge
# item that says the kit cannot tell the project's edits from the stamps, with the route; every other file, and every other trunk, still proves.
# Rows, an old kit (0.1.0) stamped with each of main, dev, release and trunk and a new kit (0.2.0) that rewrote dev.md's line 3: pm.md (whose
# unrewritten line holds the words dev, release and trunk of its own) and both templates are replaced by the new copy for every trunk; dev.md is
# replaced for main, dev and release and is a merge item for trunk.
# =============================================================================
case_unstamp_names_what_it_cannot_tell_when_the_kit_rewrote_the_line() {
  cf_reset
  make_sandbox
  local L="over an old-to-new pair, a trunk named like the documents' own words still proves every file the kit left alone (main, dev, release, trunk), and the one file whose trunk line the kit rewrote is replaced for main, dev and release and is a merge item for trunk that says the kit cannot tell edits from stamps"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  local t cl item f
  for t in main dev release trunk; do
    _us_upgrade_pair none '' "$t"
    # the kit rewrote the line that holds its own trunk word, in the one document that says it
    sed -i.bak 's/^`<trunk>` is the project.s single trunk branch (default `main`)\.$/`<trunk>` names the single branch work lands on (the kit assumes `main` when nothing says otherwise)./' "$KU_NEW/.claude/roles/dev.md"; rm -f "$KU_NEW/.claude/roles/dev.md.bak"
    grep -qF 'names the single branch work lands on' "$KU_NEW/.claude/roles/dev.md" || _fixture_die "${FUNCNAME[0]}: the fixture did not rewrite dev.md's trunk line, so nothing below measures it."
    _ku_manifest "$KU_NEW"
    cl="$KU_T/$KU_CHECKLIST_REL"
    _ku_run "up-$t" --into "$KU_T"
    [ "$(_ku_rc "up-$t")" = 0 ] || { cf "(trunk $t) the upgrade exited $(_ku_rc "up-$t"): $(_ku_out "up-$t")"; continue; }
    for f in .claude/roles/pm.md .claude/templates/ISSUE.template.md .claude/templates/PRD.template.md; do
      cmp -s "$KU_T/$f" "$KU_NEW/$f" || cf "(trunk $t) $f, which the kit left alone, was not replaced by the new copy"
      ! grep -F "merge $f" "$cl" >/dev/null || cf "(trunk $t) $f became a merge item"
    done
    item="$(grep -F 'merge .claude/roles/dev.md' "$cl" | head -1)"
    if [ "$t" = trunk ]; then
      [ -n "$item" ] || cf "(trunk trunk) dev.md, which cannot be rebuilt, is not a merge item"
      [[ "$item" == *"cannot tell this project's own edits from kit-init's stamps"* ]] || cf "(trunk trunk) dev.md's merge item does not say what is true: $item"
      [[ "$item" != *"changed it beyond"* ]] || cf "(trunk trunk) dev.md's merge item still blames the project's edits: $item"
      grep -q 'XYZ-' "$KU_T/.claude/roles/dev.md" || cf "(trunk trunk) dev.md was touched although it could not be proven"
    else
      [ -z "$item" ] || cf "(trunk $t) dev.md became a merge item: $item"
      cmp -s "$KU_T/.claude/roles/dev.md" "$KU_NEW/.claude/roles/dev.md" || cf "(trunk $t) dev.md was not replaced by the new copy"
    fi
  done
  finish "$L"
  teardown
}

# _us_up <project> [VAR=value…] — the NEW kit's kit-upgrade.sh over <project>, from outside both trees, marked so the kill stand-ins can
# find it (the modules cases' way); status in _us_rc, output in _us_out. A run given KILL_NTH gets a TMPDIR of its own, which teardown removes.
_us_rc=0; _us_out=""
_us_up() {
  local proj="$1" kt=""; shift
  case " $* " in *" KILL_NTH="*) kt="$(_md_kill_tmp)" ;; esac
  rm -rf "$SB_TMP/up-records"; _us_rc=0
  _us_out="$( cd "$KU_ELSE" && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/up-records" KILL_PID_FILE="$SB_TMP/kill-pid" ${kt:+"TMPDIR=$kt"} "$@" bash -c 'echo $$ > "$KILL_PID_FILE"; exec "$@"' _ "$KU_NEW/scripts/kit-upgrade.sh" --into "$proj" 2>&1 </dev/null )" || _us_rc=$?
}

# =============================================================================
# CASE — THE MIGRATION SURVIVES A KILL BEFORE EACH OF ITS WRITES. It writes a library, the values stub, the role lines and the restored files, in an
# order chosen so that every kill point leaves a tree that still works, and running the upgrade again finishes it:
# the library comes before the stub that sources it, and `-Role` lines before the scripts whose stamped set they replace.
# Rows, after each kill: scripts/config.sh sources, gives the project's prefix and defines the library's functions; the effective role set is
# never wider than the project's own (its stamped set, and what process/ROLES adds to it: the case plants one added role, so a project's own
# role line never reads as a widening); running the upgrade again reaches the tree an uninterrupted run leaves, byte for byte.
# Kill points: the boundaries, the writes around config.sh, the library, process/ROLES and the checklist, and one in eight (_md_kill_points);
# KIT_TEST_KILL_ALL=1 runs every write.
# =============================================================================
case_unstamp_survives_a_kill_at_every_write() {
  cf_reset
  make_sandbox
  local L="a kit-upgrade that moves a stamped project's values, killed before each of a chosen set of its writes (every one with KIT_TEST_KILL_ALL=1), leaves scripts/config.sh sourcing with the project's prefix, an effective role set never wider than the project's, and a rerun that reaches the tree an uninterrupted run leaves"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  local stamped='PM|Dev|QA|Architect' own
  _us_upgrade_pair none "$stamped"
  # An added role, as a project that added one holds it: the migration carries process/ROLES, so the role is the project's own.
  printf 'Planted   a role the project added\n' >> "$KU_NEW/process/ROLES"; _ku_manifest "$KU_NEW"
  # The project's own set: the stamped one, and process/ROLES read by lib/role-set.sh's reader.
  own="$stamped|$(bash -c '. "$1"; kit_role_extend "$2" "$3"' _ "$KU_NEW/scripts/lib/role-set.sh" "$KU_NEW" "$stamped")"
  case "|$own|" in *"|Planted|"*) ;; *) cf "(control) the project's own set '$own' lacks the planted role: the rows below would not see an added one" ;; esac
  _md_make_count_shim
  local clean="$SB_TMP/clean" run="$SB_TMP/run" rootp pts n total set_ t
  cp -R "$KU_T" "$clean"
  _us_up "$clean"
  [ "$_us_rc" -eq 0 ] || { cf "(control) the uninterrupted upgrade exited $_us_rc: $(printf '%s' "$_us_out" | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  [ -f "$clean/scripts/lib/config-lib.sh" ] && grep -qx -- '-Refactorer' "$clean/process/ROLES" || cf "(control) the uninterrupted upgrade did not convert the stamped project (no library, or no -Refactorer line): the kill points below would measure nothing"
  _md_snap "$clean" > "$SB_TMP/clean.snap"
  rm -rf "$run"; cp -R "$KU_T" "$run"; rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"; rm -f "$SB_TMP/trace"; rm -rf "$SB_TMP/images"; mkdir "$SB_TMP/images"
  _us_up "$run" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" KILL_NTH=999999999 KILL_COUNT="$SB_TMP/count" KILL_TRACE="$SB_TMP/trace" KILL_IMAGES="$SB_TMP/images" KILL_CP="$(command -v cp)"
  total="$(cat "$SB_TMP/count")"
  [ "$total" -ge 10 ] || cf "(control) the kill stand-ins counted only $total write(s) in the upgrade"
  pts="$(_md_kill_points "$SB_TMP/trace" "$rootp" 'scripts/config\.sh|scripts/lib/|process/ROLES|githooks/commit-msg|UPGRADE-CHECKLIST')"
  for n in $(_md_real_kills $pts); do   # the kills themselves, at three of the points: the copies the loop below reads are what they leave
    rm -rf "$run"; cp -R "$KU_T" "$run"; rootp="$(cd "$run" && pwd -P)"; echo 0 > "$SB_TMP/count"
    _us_up "$run" PATH="$SB_TMP/cshim:$PATH" KILL_ROOT="$rootp" KILL_NTH="$n" KILL_COUNT="$SB_TMP/count"
    if [ "$_us_rc" -ne 137 ]; then cf "(write $n) exit $_us_rc, want the kill's 137"; continue; fi
    _md_same_state "write $n" "$run" "$SB_TMP/images/$n"
  done
  _MD_STATES=" "; _MD_SAME=0
  for n in $pts; do
    [ -d "$SB_TMP/images/$n" ] || { cf "(write $n) no state was copied before it"; continue; }
    if _md_seen_state "$SB_TMP/images/$n"; then continue; fi
    _md_take_state "$SB_TMP/images/$n" "$run"
    # (a) the project's values still source
    t="$(bash -c 'cd "$1" && . scripts/config.sh && printf "%s|%s" "$ISSUE_PREFIX" "$(type -t validate_slug)"' _ "$run" 2>&1)"
    [ "$t" = "XYZ|function" ] || cf "(write $n) after the kill scripts/config.sh gives '$t', want XYZ|function"
    # (b) the effective role set is never wider than the project's own (read with the new kit's library, as the project's scripts will be)
    set_="$(bash -c '. "$1"; kit_role_set "$2"' _ "$KU_NEW/scripts/lib/role-set.sh" "$run" 2>&1)"
    for t in $(printf '%s' "$set_" | tr '|' ' '); do
      case "|$own|" in *"|$t|"*) ;; *) cf "(write $n) after the kill the effective role set '$set_' holds $t, which the project does not" ;; esac
    done
    # (c) the rerun
    _us_up "$run"
    [ "$_us_rc" -eq 0 ] || { cf "(write $n) running the killed upgrade again exited $_us_rc: $(printf '%s' "$_us_out" | tr '\n' '|' | cut -c1-300)"; continue; }
    _md_snap "$run" > "$SB_TMP/run.snap"
    cmp -s "$SB_TMP/clean.snap" "$SB_TMP/run.snap" || cf "(write $n) the rerun did not reach the tree an uninterrupted run leaves: $(diff "$SB_TMP/clean.snap" "$SB_TMP/run.snap" | tr '\n' '|' | cut -c1-300)"
  done
  echo "      (the upgrade makes $total write(s) into the project; $(printf '%s\n' "$pts" | wc -l | tr -d ' ') of them were kill points, $_MD_SAME of those in a state equal to an earlier one's)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A FILE THE PROJECT EDITED THAT HOLDS NO STAMP IS A MERGE ITEM WITH THE PLAIN REASON, NOT THE STAMPS REASON. An upgrade snapshot's orchestrator.md
# had only the model-ladder fill, and its item said the kit cannot tell the project's edits from kit-init's stamps, though the file carried none.
# Rows: dev.md (unstamped, edited, and changed by the kit) is a merge item that says the project changed it and so did the kit, and does not say it
# cannot tell edits from stamps; the summary does not count it as a stamped file it could not prove; the new copy is staged.
# =============================================================================
case_upgrade_gives_the_plain_reason_for_an_edited_file_that_holds_no_stamp() {
  cf_reset
  make_sandbox
  local L="kit-upgrade.sh makes an edited file that holds no stamp (dev.md put back to the old kit's bytes plus a line, the kit changed it too) a merge item that says this project changed it and so did the kit, not that it cannot tell edits from stamps, and the summary does not count it as a stamped file it could not prove"
  _ku_subject_or_fail "$L" || return
  _ku_have_sha || { skp "$L" "no sha256 tool (shasum or sha256sum) to build the fixture manifests with"; teardown; return; }
  [ -f "$REAL_SCRIPTS/lib/unstamp.sh" ] || { skp "$L" "scripts/lib/unstamp.sh is not in this tree"; teardown; return; }
  _us_upgrade_pair plain
  local cl="$KU_T/$KU_CHECKLIST_REL" item
  _ku_run up --into "$KU_T"
  [ "$(_ku_rc up)" = 0 ] || cf "the upgrade exited $(_ku_rc up), want 0: $(_ku_out up)"
  item="$(grep -F 'merge .claude/roles/dev.md' "$cl" | head -1)"
  [ -n "$item" ] || cf "dev.md is not a merge item: $(grep -c . "$cl") line(s) in the checklist"
  [[ "$item" == *"this project changed it, and so did the kit"* ]] || cf "dev.md's merge item does not say the project changed it and so did the kit: $item"
  [[ "$item" != *"cannot tell this project's own edits from kit-init's stamps"* ]] || cf "dev.md holds no stamp, and its item still says the kit cannot tell edits from stamps: $item"
  grep -F 'could not be rebuilt: diff this project' "$cl" >/dev/null && cf "the checklist tells the reader to rebuild for \"each merge item above whose old shipped copy could not be rebuilt\", and no item says that"
  grep -F 'stamped files that could not be shown' "$SB_TMP/up.out" >/dev/null && cf "the summary counts a file that holds no stamp as a stamped file it could not prove: $(grep -F 'stamped files' "$SB_TMP/up.out")"
  [ -f "$KU_T/.kit-upgrade/files/_claude/roles/dev.md.kit-new" ] || cf "dev.md's new copy is not staged"
  finish "$L"
  teardown
}
