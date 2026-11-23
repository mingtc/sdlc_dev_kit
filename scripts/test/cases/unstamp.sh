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
validate_slug() { printf '%s' "$1" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$'; }
US_EOF
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: KIT — the trunk resolution.' 'KWT_TRUNK_LAST_RESORT="${KWT_TRUNK_LAST_RESORT:-main}"' > "$d/scripts/lib/kanban-worktree.sh"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: MIXED — the commit-message hook.' "ROLE_PREFIXES='PM|Dev|QA|Architect|Refactorer'" 'echo hook' > "$d/scripts/githooks/commit-msg"
  printf '%s\n' '#!/usr/bin/env bash' '# KIT-CLASS: KIT — the mover.' "ROLE_SET_DEFAULT='PM|Dev|QA|Architect|Refactorer'" 'echo move' > "$d/scripts/move-issue.sh"
  _ku_manifest "$d"
}

# _us_legacy_stamp <dir> <prefix> <trunk> [<roles>] — what an older kit-init.sh did to those files: the prefix
# (<PREFIX>, and KIT- before a non-digit) into the role documents and templates with the marker keys spared, the
# trunk word (in a role document only when it is not main, in a template always), the values and the receipt
# into scripts/config.sh, and the role set into the two scripts that carry it.
_us_legacy_stamp() {
  local d="$1" p="$2" t="$3" r="${4:-}" f keys='KIT-CLASS: KIT-DISPOSITION: KIT-MODULES: KIT-FEEDBACK' k hide=() back=()
  for k in $keys; do hide+=(-e "s|$k|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|g"); back+=(-e "s|@@KM$(printf '%s' "$k" | tr -cd 'A-Za-z0-9')@@|$k|g"); done
  for f in "$d"/.claude/roles/*.md "$d"/.claude/templates/*.md; do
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
