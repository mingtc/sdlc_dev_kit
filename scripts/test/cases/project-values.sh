# KIT-CLASS: MIXED — self-test harness, where a project's values live. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/project-values.sh — sourced by scripts/test/run.sh, never run on its own.
# One class: a project's own values (its issue prefix, PRD prefix, name, role set and gate) live in the files that
# are THE PROJECT'S, and every kit file stays byte-identical to what the zip shipped, so an upgrade replaces it.
# =============================================================================

# =============================================================================
# CASE — kit-init.sh WRITES NO KIT FILE. The role documents, the card templates and every script are the bytes the zip
# carried after day one; only the project's own files changed: the values in scripts/config.sh (with kit-init's receipt),
# the blanks of PROJECT.md and a gate command in the GATES table of scripts/verify.sh. The stamping this replaced put the prefix,
# trunk and role set into kit files, and every later upgrade of them was a hand merge with no base.
# Rows (after one run with a prefix, a PRD prefix and a project name): no file under .claude/ and no script but
# config.sh and verify.sh differs from the commit before the run; the positive controls: config.sh carries the three
# values and the receipt and PROJECT.md the name, so "nothing else changed" cannot hold because
# kit-init did nothing.
# =============================================================================
case_kit_init_leaves_kit_files_byte_identical() {
  cf_reset
  local L="kit-init.sh changes no kit file: after a run with a prefix, a PRD prefix and a project name, no file under .claude/ and no script but scripts/config.sh and scripts/verify.sh differs from the tree before it, and scripts/config.sh and PROJECT.md carry the project's values"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local pre out rc changed f bad=""
  pre="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --prd-prefix SPC --project-name "Acme Co" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "kit-init exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-1500)"; finish "$L"; teardown; return; }
  changed="$(git -C "$SB_WORK" diff --name-only "$pre" HEAD)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in
      .claude/*|scripts/*) case "$f" in scripts/config.sh|scripts/verify.sh) ;; *) bad="$bad $f" ;; esac ;;
    esac
  done <<CHG_EOF
$changed
CHG_EOF
  [ -z "$bad" ] || cf "kit-init changed kit file(s):$bad — each is now a hand merge at the next upgrade"
  # The positive controls.
  grep -q 'ISSUE_PREFIX:-SBX' "$SB_WORK/scripts/config.sh" && grep -q 'PRD_PREFIX:-SPC' "$SB_WORK/scripts/config.sh" \
    && grep -q 'PROJECT_NAME:-Acme Co' "$SB_WORK/scripts/config.sh" && grep -q '^# Stamped by scripts/kit-init.sh' "$SB_WORK/scripts/config.sh" \
    || cf "(control) scripts/config.sh does not carry the prefix, PRD prefix, project name and receipt"
  [ ! -f "$SB_WORK/PROJECT.md" ] || grep -q 'Acme Co' "$SB_WORK/PROJECT.md" || cf "(control) PROJECT.md does not carry the project name"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A CARD MINTS FROM THE UNSTAMPED TEMPLATES. The role documents and templates keep <PREFIX> and <trunk> as notation;
# the creating scripts write the card's own id, so a card carries the project's prefix in its file name and its id line and
# every creator exits 0 on a tree kit-init initialised.
# Rows: new-issue.sh, new-bug.sh, new-refactor.sh and new-prd.sh each exit 0; the card's file name and its `id:` line carry the
# project's prefix (the PRD's, the PRD prefix).
# =============================================================================
case_cards_mint_from_unstamped_templates() {
  cf_reset
  local L="a tree kit-init initialised mints a card from each unstamped template (new-issue.sh, new-bug.sh, new-refactor.sh, new-prd.sh) with exit 0, and the card's file name and id line carry the project's prefix"
  if ! has_kit_init; then skp "$L" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "$L" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  publish_sandbox
  local out rc s card n=1
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --prd-prefix SPC 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || { cf "kit-init exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; finish "$L"; teardown; return; }
  grep -q '<PREFIX>' "$SB_WORK/.claude/templates/ISSUE.template.md" \
    || { cf "(instrument) the template carries no <PREFIX> notation, so this case does not mint from an unstamped one"; finish "$L"; teardown; return; }
  mkdir -p "$SB_WORK/requirements" && : > "$SB_WORK/requirements/.gitkeep"
  for s in new-issue.sh new-bug.sh new-refactor.sh new-prd.sh; do
    _member_removed "scripts/$s" && continue
    if [ "$s" = new-prd.sh ]; then rc=0; out="$(cd "$SB_WORK" && "./scripts/$s" "probe-${s%.sh}" 2>&1)" || rc=$?
    else rc=0; out="$(cd "$SB_WORK" && "./scripts/$s" "probe-${s%.sh}" --id "SBX-$((600 + n))" 2>&1)" || rc=$?; fi
    n=$((n + 1))
    [ "$rc" -eq 0 ] || { cf "$s exited $rc on the unstamped template: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"; continue; }
    card="$(find "$SB_WORK/progress" "$SB_WORK/requirements" -type f -name "*probe-${s%.sh}*.md" 2>/dev/null)"; card="$(printf '%s\n' "$card" | sed -n 1p)"
    [ -n "$card" ] || { cf "$s printed success and made no card named probe-${s%.sh}"; continue; }
    case "$s" in
      new-prd.sh) case "${card##*/}" in SPC-[0-9]*) ;; *) cf "$s: the PRD's file name does not start with the PRD prefix: ${card##*/}" ;; esac ;;
      *)          case "${card##*/}" in SBX-[0-9]*) ;; *) cf "$s: the card's file name does not start with the project's prefix: ${card##*/}" ;; esac ;;
    esac
    grep -qE '^id: (SBX|SPC)-[0-9]+' "$card" || cf "$s: the card's id line does not carry the project's prefix: $(grep -m1 '^id:' "$card")"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE VALUES STUB OF scripts/config.sh IS FROZEN. The kit ships scripts/config.sh byte-identical in every release,
# so a project's filled copy equals "unchanged upstream" and an upgrade keeps it, never a merge item. A knob added later
# takes its default in scripts/lib/config-lib.sh, which an upgrade replaces. Changing the stub is a deliberate act that
# must come with an Action required item for every project that already filled it, so its hash is pinned here.
# Rows: the manifest's row for scripts/config.sh is the pinned hash; the file has exactly the seven declarations and
# the one line that sources the library, each once, and no other code; the library declares none of the seven.
# =============================================================================
case_config_stub_is_frozen() {
  cf_reset
  local L="scripts/config.sh is the frozen values stub: its manifest row is the pinned hash, it declares exactly ISSUE_PREFIX, PRD_PREFIX, PROJECT_NAME, QA_COMPLETE_THRESHOLD, CODE_GLOBS, TEST_GLOBS and POST_MERGE_PREP once each and sources lib/config-lib.sh, and the library declares none of them"
  local pinned="ab32a5cdb0ce96790d20be6ce3e57a61b266a79e1d5cbd130ee9b8afbca17fd9" man="$REAL_REPO_ROOT/process/KIT-MANIFEST" row k n
  local stub="$REAL_SCRIPTS/config.sh" lib="$REAL_SCRIPTS/lib/config-lib.sh"
  if [ ! -f "$lib" ]; then cf "scripts/lib/config-lib.sh is absent: the library the stub sources"; finish "$L"; return; fi
  if [ -f "$man" ]; then
    row="$(awk -F'  ' '!/^#/ && $2 == "scripts/config.sh" { print $1 }' "$man")"
    [ "$row" = "$pinned" ] || cf "(a) the manifest's row for scripts/config.sh is ${row:-<absent>}, not the pinned $pinned: the stub changed, which needs an Action required item for every project that filled it, and a new pin here"
  else
    skp "$L" "no process/KIT-MANIFEST in this tree, so the stub's shipped hash cannot be read"; return
  fi
  for k in ISSUE_PREFIX PRD_PREFIX PROJECT_NAME QA_COMPLETE_THRESHOLD CODE_GLOBS TEST_GLOBS POST_MERGE_PREP; do
    n="$(grep -c "^$k=" "$stub")"
    [ "$n" -eq 1 ] || cf "(b) $k is declared $n times in scripts/config.sh, want once"
    [ "$(grep -c "^$k=" "$lib")" -eq 0 ] || cf "(c) scripts/lib/config-lib.sh declares $k: a value belongs to the project's stub, a default to the library only for a knob added after this one"
  done
  [ "$(grep -c 'lib/config-lib.sh' "$stub")" -ge 1 ] || cf "(b) scripts/config.sh does not source lib/config-lib.sh"
  finish "$L"
}

# =============================================================================
# CASE — THE SPLIT CONFIG SOURCES LIKE THE SINGLE FILE IT REPLACED. Every consumer still sources scripts/config.sh; it
# must define the same variables and functions, take an environment override, read the same through the text readers,
# source from anywhere it is sourced from today, and say so (and stop) when the library is gone, instead of carrying on
# with a value that is not the project's.
# Rows: the seven variables and the library's functions exist after sourcing; ISSUE_PREFIX from the environment wins;
# a copy sources by absolute path, as ./config.sh from its directory and by a bare name; a filled array reads back through
# kit_glob_array; with the library removed the source prints the restore message and fails.
# =============================================================================
case_config_split_sources_like_the_single_file() {
  cf_reset
  local L="scripts/config.sh sources lib/config-lib.sh like the single file it replaced: the seven variables and the library's functions are defined, an environment override wins, it sources by absolute path, as ./config.sh and by bare name, a filled glob array reads back, and with the library gone it prints the restore message and fails"
  local lib="$REAL_SCRIPTS/lib/config-lib.sh" d fns f out rc
  [ -f "$lib" ] || { cf "scripts/lib/config-lib.sh is absent"; finish "$L"; return; }
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  mkdir -p "$d/scripts/lib"; cp "$REAL_SCRIPTS/config.sh" "$d/scripts/config.sh"; cp "$lib" "$d/scripts/lib/config-lib.sh"; cp "$REAL_SCRIPTS/lib/glob-array.sh" "$d/scripts/lib/"
  fns="$(sed -n 's/^\([a-z_][a-z_0-9]*\)() {.*/\1/p' "$lib")"
  [ -n "$fns" ] || _fixture_die "${FUNCNAME[0]}: no function derived from lib/config-lib.sh — the row below would pass over nothing."
  # A function the library lost cannot be found by deriving the list from the library itself, so the ones the board scripts call are named.
  for f in sed_repl validate_slug validate_issue_id kit_trunk_ref kit_first_card_numbered print_push_before_move; do
    case " $(printf '%s' "$fns" | tr '\n' ' ') " in *" $f "*) ;; *) cf "(a) scripts/lib/config-lib.sh no longer defines $f, which the board scripts call" ;; esac
  done
  out="$(bash -c '
    . "$1/scripts/config.sh" || exit 3
    for v in ISSUE_PREFIX PRD_PREFIX PROJECT_NAME QA_COMPLETE_THRESHOLD POST_MERGE_PREP; do eval "[ \"\${$v+set}\" = set ]" || echo "unset $v"; done
    for f in $2; do type -t "$f" >/dev/null 2>&1 || echo "no function $f"; done' _ "$d" "$fns" 2>&1)" || cf "(a) sourcing scripts/config.sh failed: $out"
  [ -z "$out" ] || cf "(a) after sourcing: $(printf '%s' "$out" | tr '\n' '|')"
  out="$(ISSUE_PREFIX=ZZZ bash -c '. "$1/scripts/config.sh" && printf %s "$ISSUE_PREFIX"' _ "$d" 2>&1)"
  [ "$out" = ZZZ ] || cf "(b) an ISSUE_PREFIX from the environment did not win: '$out'"
  out="$(cd / && bash -c '. "$1/scripts/config.sh" && printf ok' _ "$d" 2>&1)"; [ "$out" = ok ] || cf "(c) sourcing by absolute path from / failed: $out"
  out="$(cd "$d/scripts" && bash -c '. ./config.sh && printf ok' 2>&1)"; [ "$out" = ok ] || cf "(c) sourcing as ./config.sh failed: $out"
  out="$(cd "$d/scripts" && PATH=".:$PATH" bash -c '. config.sh && printf ok' 2>&1)"; [ "$out" = ok ] || cf "(c) sourcing by bare name failed: $out"
  # a filled array reads back through the one reader
  perl -0pi -e 's/CODE_GLOBS=\(\n.*?\n\)/CODE_GLOBS=(\n  "src\/*"\n)/s' "$d/scripts/config.sh"
  out="$(bash -c '. "$1/scripts/lib/glob-array.sh"; kit_glob_array CODE_GLOBS "$1/scripts/config.sh"' _ "$d" 2>&1)"
  [ "$out" = "E|src/*" ] || cf "(d) a filled CODE_GLOBS did not read back as E|src/*: '$out'"
  # the library gone: the message, and a failure, never a silent carry-on
  rm -f "$d/scripts/lib/config-lib.sh"; rc=0
  out="$(bash -c '. "$1/scripts/config.sh"; echo "after-source rc=$?"' _ "$d" 2>&1)" || rc=$?
  [[ "$out" == *"scripts/lib/config-lib.sh is missing or broken"* ]] || cf "(e) with the library gone the source printed no restore message: $out"
  [[ "$out" != *"after-source rc=0"* ]] || cf "(e) with the library gone the source still returned 0: $out"
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — process/ROLES REMOVES A ROLE WITH A `-Tag` LINE, AND kit-init --roles WRITES THERE, NOT INTO SCRIPTS. The kit's role set
# is the hook's own ROLE_PREFIXES line, which no project edits any more; a project that wants fewer roles, or more, says so in
# process/ROLES. `kit-init --roles "<set>"` writes the difference between that set and the kit's.
# Rows: a `-Tag` line takes a tag out of the effective set and a plain line adds one; a removal never empties the set and a tag
# that is not in it is a quiet no-op; after kit-init --roles the hook's ROLE_PREFIXES line and every script are the kit's bytes,
# process/ROLES holds the difference, and the effective set is exactly the one asked for.
# =============================================================================
case_roles_file_removes_with_a_minus_line() {
  cf_reset
  local L="process/ROLES: a -Tag line removes a role from the effective set and a plain line adds one, a removal never empties the set and a tag not in it is a no-op, and kit-init --roles writes that difference to process/ROLES and edits no script or hook line while the effective set is the one asked for"
  local lib="$REAL_SCRIPTS/lib/role-set.sh" d out
  [ -f "$lib" ] || { skp "$L" "scripts/lib/role-set.sh is absent"; return; }
  d="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: mktemp failed"
  _scratch_register "$d"
  mkdir -p "$d/process" "$d/scripts/githooks"
  printf "ROLE_PREFIXES='PM|Dev|QA|Architect'\n" > "$d/scripts/githooks/commit-msg"
  _rs() { bash -c '. "$1"; kit_role_set "$2"' _ "$lib" "$d" 2>&1; }
  printf -- '-QA\nWriter\n' > "$d/process/ROLES"
  out="$(_rs)"; [ "$out" = "PM|Dev|Architect|Writer" ] || cf "(a) '-QA' then 'Writer' gave '$out', want PM|Dev|Architect|Writer"
  printf -- '-PM\n-Dev\n-QA\n-Architect\n' > "$d/process/ROLES"
  out="$(_rs)"; [ -n "$out" ] && [ "$out" != "|" ] || cf "(b) removing every tag emptied the set: '$out'"
  printf -- '-Nobody\n# -Comment\nDev\n' > "$d/process/ROLES"
  out="$(_rs)"; [ "$out" = "PM|Dev|QA|Architect" ] || cf "(c) a removal of a tag not in the set, a comment and a duplicate changed the set: '$out'"
  rm -rf "${d:?}"
  # (d) through kit-init: the difference is written, nothing is rewritten.
  if has_kit_init && has_issue_template; then
    kit_init_sandbox
    publish_sandbox
    local base hook_before rc set_asked="PM|Dev|Writer" role_files pre
    # FALLBACK POLICY HERE: _fixture_die. An empty read leaves nothing to keep, so the two checks below stop the case.
    base="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$SB_WORK/scripts/githooks/commit-msg" | head -1)"
    hook_before="$(cat "$SB_WORK/scripts/githooks/commit-msg")"; pre="$(git -C "$SB_WORK" rev-parse HEAD)"
    case "|$base|" in *"|PM|"*) ;; *) _fixture_die "${FUNCNAME[0]}: the shipped role set '$base' holds no PM, which the request below keeps." ;; esac
    case "|$base|" in *"|Dev|"*) ;; *) _fixture_die "${FUNCNAME[0]}: the shipped role set '$base' holds no Dev, which the request below keeps." ;; esac
    rc=0; out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" --roles "$set_asked" 2>&1)" || rc=$?
    [ "$rc" -eq 0 ] || cf "(d) kit-init --roles exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
    [ "$(cat "$SB_WORK/scripts/githooks/commit-msg")" = "$hook_before" ] || cf "(d) kit-init --roles edited the hook"
    role_files="$(git -C "$SB_WORK" diff --name-only "$pre" HEAD 2>/dev/null | grep -E '^scripts/(githooks/|[a-z-]+\.sh$)' | grep -vE '^scripts/(config|verify)\.sh$' || true)"
    [ -z "$role_files" ] || cf "(d) kit-init --roles changed scripts: $(printf '%s' "$role_files" | tr '\n' ' ')"
    grep -qx -- '-QA' "$SB_WORK/process/ROLES" || [ "$(printf '%s' "$base" | tr '|' '\n' | grep -vxE 'PM|Dev' | head -1)" = "" ] \
      || cf "(d) process/ROLES holds no -line for a role the kit has and the request left out: $(grep -v '^#' "$SB_WORK/process/ROLES" | tr '\n' '|')"
    grep -qx 'Writer' "$SB_WORK/process/ROLES" || cf "(d) process/ROLES does not add Writer"
    out="$(bash -c '. "$1"; kit_role_set "$2"' _ "$lib" "$SB_WORK" 2>&1)"
    [ "$out" = "$set_asked" ] || cf "(d) the effective set is '$out', want '$set_asked'"
    teardown
  fi
  finish "$L"
}
