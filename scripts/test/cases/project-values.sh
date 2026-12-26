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
# Rows (after one run with a prefix, a PRD prefix and a project name): no file under .claude/ but the hook file settings.json, which is the
# project's and which no zip carries, and no script but config.sh and verify.sh differs from the commit before the run; the positive controls: config.sh carries the three
# values and the receipt and PROJECT.md the name, so "nothing else changed" cannot hold because
# kit-init did nothing.
# =============================================================================
case_kit_init_leaves_kit_files_byte_identical() {
  cf_reset
  local L="kit-init.sh changes no kit file: after a run with a prefix, a PRD prefix and a project name, no file under .claude/ but the project's own settings.json, and no script but scripts/config.sh and scripts/verify.sh, differs from the tree before it, and scripts/config.sh and PROJECT.md carry the project's values"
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
      .claude/*|scripts/*) case "$f" in scripts/config.sh|scripts/verify.sh|.claude/settings.json) ;; *) bad="$bad $f" ;; esac ;;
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
# CASE — A GLOB ARRAY IS READ AS THE SHELL READS IT, OR SAID TO BE UNREAD. lib/glob-array.sh reads CODE_GLOBS and TEST_GLOBS as
# text for the commit guard, the landing and the board; an entry it reads otherwise than the shell does enforces nothing.
# Rows: (a) for each ordinary spelling, the reader's entries are the array the shell holds after sourcing the same text (globbing
# off: a glob here is a pattern, never a listing); (b) a spelling whose value it cannot give yields a `U|` line and no `E|` line,
# with a Next: on stderr; (c) the declared-empty comments still read; (d) with 'src/*' in single quotes the commit guard takes a
# code commit off the trunk, and still refuses a metadata-only one; (e) the board names an unread line as a finding.
# =============================================================================
case_glob_arrays_are_read_as_the_shell_reads_them() {
  cf_reset
  local L="CODE_GLOBS and TEST_GLOBS are read as the shell reads them (single, double or no quotes, several on a line, trailing comments), a line that cannot be read is named and never guessed, and a code commit passes the guard whichever quotes the glob is in"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/glob-array.sh" d="$SB_TMP/globs" row want got err out n=0
  mkdir -p "$d"
  _ga_read() { bash -c '. "$1"; kit_glob_array CODE_GLOBS "$2"' _ "$lib" "$1" 2>"$d/err"; }
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    n=$((n + 1)); printf 'CODE_GLOBS=(\n%b\n)\n' "$row" > "$d/c.sh"
    want="$(bash -f -c '. "$1"; for g in "${CODE_GLOBS[@]}"; do printf "E|%s\n" "$g"; done' _ "$d/c.sh" 2>&1)"
    got="$(_ga_read "$d/c.sh")"
    [ "$got" = "$want" ] || cf "(a) [$row] read as '$(printf '%s' "$got" | tr '\n' ' ')', the shell holds '$(printf '%s' "$want" | tr '\n' ' ')'"
    [ ! -s "$d/err" ] || cf "(a) [$row] printed on stderr: $(cat "$d/err")"
  done <<'ROWS'
  "src/*"
  'src/*'
  src/*
  'src/*'   # the code
  "src/*"\t# the code's own "tree"
  'src/*' "lib/*" bin/*
  'my src/*'\n  "c#/*"\n  'app/$id/*'
  src'/a b/'"*.js"
ROWS
  [ "$n" -eq 8 ] || _fixture_die "${FUNCNAME[0]}: $n of 8 spellings were read"
  printf "CODE_GLOBS=( 'src/*' \"lib/*\" ) # one line\n" > "$d/c.sh"; got="$(_ga_read "$d/c.sh" | tr '\n' ' ')"
  [ "$got" = "E|src/* E|lib/* " ] || cf "(a) an array on one line read as '$got'"

  # A name outside ASCII, unquoted, in a UTF-8 locale: BSD awk hands the reader half a character at a time.
  row="$(_pt_utf8_locale)"
  if [ -z "$row" ]; then echo "  NOT RUN: no UTF-8 locale installed (locale -a lists none) — the row of names outside ASCII did not execute"
  else
    printf 'CODE_GLOBS=(\n  源码/*\n  é/* "ü b/*"\n  src/*\n)\n' > "$d/c.sh"; got="$(LC_ALL="$row" _ga_read "$d/c.sh" | tr '\n' ' ')"
    [ "$got" = "E|源码/* E|é/* E|ü b/* E|src/* " ] && [ ! -s "$d/err" ] || cf "(a) names outside ASCII, unquoted, under $row read as '$got' ($(cat "$d/err"))"
  fi

  while IFS= read -r row; do
    [ -n "$row" ] || continue
    printf 'CODE_GLOBS=(\n  %s\n)\n' "$row" > "$d/c.sh"; got="$(_ga_read "$d/c.sh")"
    [ "$got" = "U|$row" ] || cf "(b) [$row] is not named as unread: '$got'"
    grep -F 'Next: ' "$d/err" >/dev/null || cf "(b) [$row] printed no Next: on stderr: $(cat "$d/err")"
  done <<'ROWS'
"$SRC/*"
{src,lib}/*
[0]='src/*'
'src/*
"src/*"# the app
'src/*'# DECLARED NONE
ROWS
  printf 'CODE_GLOBS="src/*"\n' > "$d/c.sh"; got="$(_ga_read "$d/c.sh")"
  [ "$got" = 'U|CODE_GLOBS="src/*"' ] || cf "(b) a plain string in place of the array is not named as unread: '$got'"
  while IFS= read -r row; do   # an assignment that does not open its line
    [ -n "$row" ] || continue
    printf '%s\n' "$row" > "$d/c.sh"; got="$(_ga_read "$d/c.sh" | grep '^U|')"
    [ "$got" = "U|$row" ] || cf "(b) [$row] is not named as unread: '$got'"
  done <<'ROWS'
[ -d lib ] && CODE_GLOBS+=('lib/*')
if true; then CODE_GLOBS=('src/*'); fi
CODE_GLOBS=('src/*'); CODE_GLOBS+=('lib/*')
for g in a b; do CODE_GLOBS+=("$g/*"); done
ROWS
  printf "MY_CODE_GLOBS=('x/*')\n# CODE_GLOBS=('x/*')\nX=1 # CODE_GLOBS=('x/*')\n: \"\${CODE_GLOBS[@]}\"\n" > "$d/c.sh"; got="$(_ga_read "$d/c.sh")"
  [ -z "$got" ] && [ ! -s "$d/err" ] || cf "(b) another name, a comment or a use of the array read as '$got' ($(cat "$d/err"))"

  printf "CODE_GLOBS=(\n  # DECLARED EMPTY — none\n)\n" > "$d/c.sh"; got="$(_ga_read "$d/c.sh")"
  [ "$got" = D ] || cf "(c) a declared-empty array read as '$got'"
  printf "CODE_GLOBS=(\n  'gone/*'  # DECLARED NONE — dropped\n)\n" > "$d/c.sh"; got="$(_ga_read "$d/c.sh" | tr '\n' ' ')"
  [ "$got" = "N|gone/* D " ] || cf "(c) an entry marked DECLARED NONE read as '$got'"

  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS "  'src/*'   # single quotes"
  publish_sandbox
  git -C "$SB_WORK" checkout -q -b feature/quotes; mkdir -p "$SB_WORK/src"
  echo x > "$SB_WORK/src/one.sh"; git -C "$SB_WORK" add src/one.sh
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] add one.sh" 2>&1 )" || cf "(d) a code commit under 'src/*' in single quotes was refused: $out"
  echo x > "$SB_WORK/a-metadata-file.md"; git -C "$SB_WORK" add a-metadata-file.md
  out="$( cd "$SB_WORK" && env -u MSG_OK git commit -q -m "[$SB_ROLE] add a note" 2>&1 )" && cf "(d) a metadata-only commit off the trunk was accepted"
  git -C "$SB_WORK" reset -q --hard; git -C "$SB_WORK" checkout -q "$SB_TRUNK"

  seed_issue todo "$SB_PREFIX-441" globs chore "Globs"
  _array_set_body "$SB_WORK/scripts/config.sh" CODE_GLOBS "  'src/*'" '  "$LIB/*"'
  publish_sandbox
  out="$(cb_run | _cb_g_section | grep 'config.sh CODE_GLOBS')"
  printf '%s\n' "$out" | grep -F 'cannot be read' | grep -F '"$LIB/*"' >/dev/null || cf "(e) the board does not name the unread line: ${out:-no CODE_GLOBS line}"
  unset -f _ga_read
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A scripts/config.sh THAT IS THERE AND DOES NOT LOAD IS SAID TO BE THAT, NEVER "missing". The two need opposite acts: a missing
# file is restored, and restoring one with a fault in it discards the edit that holds the fault.
# Rows, for every script that carries the guarded source: with a syntax error, and with lib/config-lib.sh gone, it refuses, shows the
# shell's own words, says neither "is missing." of config.sh nor a `git checkout … -- scripts/config.sh`, and leaves the file's bytes; with
# the file gone (the control) it still says missing and names that restore, and the command printed brings the file back whether its deletion was committed or not.
# So does the command lib/kanban-worktree.sh prints for each helper it loads, here with the deletion committed.
# And the edit gate's and the commit guard's five, two of them for the whole of scripts/lib, after a plain rm, a git rm and a committed one.
# No script that says a file is missing prints `git checkout -- <it>`, which fails once the deletion is staged or committed.
# =============================================================================
case_a_config_that_does_not_load_is_not_called_missing() {
  cf_reset
  local L="a scripts/config.sh with a syntax error, or whose library is gone, is refused by every script that sources it as a file that does not load, with the shell's own words and no command that discards the edit, while an absent one is still called missing; --help answers over such a file with the usage alone"
  make_sandbox
  local cfg="$SB_WORK/scripts/config.sh" lib="$SB_WORK/scripts/lib/config-lib.sh" s out rc sum consumers n=0 args good bad
  consumers="$(cd "$SB_WORK/scripts" && grep -lF 'if [ ! -f "$CONFIG" ] || ! . "$CONFIG"; then' ./*.sh 2>/dev/null | _less_own_scripts | sed 's@^\./@@' | sort)"
  [ -n "$consumers" ] || _fixture_die "${FUNCNAME[0]}: no script carries the guarded source, so this case would assert nothing"
  cp "$cfg" "$SB_TMP/config.good"; cp "$lib" "$SB_TMP/config-lib.good"
  for s in $consumers; do
    n=$((n + 1))
    case "$s" in new-*) args=someslug ;; archive.sh) args=--apply ;; *) args="" ;; esac
    # shellcheck disable=SC2086  # no argument, or one word
    _cl_run() { out="$( cd "$SB_WORK" && "./scripts/$s" $args </dev/null 2>&1 )"; rc=$?; }
    _cl_judge() {   # <row> <the shell's words>
      [ "$rc" -ne 0 ] || cf "($1) $s exited 0"
      printf '%s' "$out" | grep -F 'scripts/config.sh is there and does not load' >/dev/null || cf "($1) $s does not say the file does not load: $out"
      printf '%s' "$out" | grep -F "$2" >/dev/null || cf "($1) $s does not show the shell's own words ($2): $out"
      printf '%s' "$out" | grep -F 'Next: ' >/dev/null || cf "($1) $s names no Next: step: $out"
      printf '%s' "$out" | grep -F 'scripts/config.sh is missing.' >/dev/null && cf "($1) $s calls the file missing: $out"
      printf '%s' "$out" | grep -E 'git checkout .*-- scripts/config\.sh' >/dev/null && cf "($1) $s prints a command that discards the edit: $out"
    }
    { cat "$SB_TMP/config.good"; printf 'if then\n'; } > "$cfg"; sum="$(cksum < "$cfg")"
    _cl_run; _cl_judge "syntax error" 'syntax error near unexpected token'
    [ "$(cksum < "$cfg")" = "$sum" ] || cf "(syntax error) $s changed scripts/config.sh"
    { cat "$SB_TMP/config.good"; printf 'false\n'; } > "$cfg"
    _cl_run; _cl_judge "a last command that fails in silence" 'ended with status 1 and printed no error'
    # A command that fails in mid-file ends the caller's read on one bash (3.2, under `set -e`) and not on another. Either is sound; a stop
    # with no word is not.
    cp "$SB_TMP/config.good" "$cfg"; _cl_run; good="$out"
    { cat "$SB_TMP/config.good"; printf 'false\nKIT_CASE_LATER=1\n'; } > "$cfg"
    _cl_run; [ "$out" = "$good" ] || _cl_judge "a command that fails in mid-file" 'ended with status 1 and printed no error'
    # A usage request succeeds over a file that does not load, and prints the usage alone (issue-creation.md § 3).
    for bad in 'if then' 'false'; do
      { cat "$SB_TMP/config.good"; printf '%s\n' "$bad"; } > "$cfg"
      rc=0; out="$( cd "$SB_WORK" && "./scripts/$s" --help </dev/null 2>&1 )" || rc=$?
      [ "$rc" -eq 0 ] && [ -n "$out" ] || cf "(--help over '$bad') $s exited $rc: $(printf '%s' "$out" | cut -c1-200)"
      ! printf '%s' "$out" | grep -F 'syntax error' >/dev/null || cf "(--help over '$bad') $s prints the shell's error: $(printf '%s' "$out" | cut -c1-200)"
    done
    cp "$SB_TMP/config.good" "$cfg"; rm -f "$lib"
    _cl_run; _cl_judge "library gone" 'scripts/lib/config-lib.sh is missing or broken'
    cp "$SB_TMP/config-lib.good" "$lib"; rm -f "$cfg"
    _cl_run
    [ "$rc" -ne 0 ] && printf '%s' "$out" | grep -F 'scripts/config.sh is missing.' >/dev/null && printf '%s' "$out" | grep -F -- '-- scripts/config.sh)' >/dev/null \
      || cf "(control) $s, with the file gone, does not call it missing and name its restore (rc $rc): $out"
    cp "$SB_TMP/config.good" "$cfg"
  done
  local cmd state
  sbcommit -q -m "seed" --allow-empty >/dev/null 2>&1; git -C "$SB_WORK" add -f scripts/config.sh; sbcommit -q -m "the config" >/dev/null 2>&1
  for state in "deleted here" "deletion committed"; do
    rm -f "$cfg"; [ "$state" = "deleted here" ] || { git -C "$SB_WORK" add -u scripts; sbcommit -q -m "drop the config" >/dev/null 2>&1; }
    out="$( cd "$SB_WORK" && ./scripts/next-id.sh 2>&1 )"; cmd="$(printf '%s\n' "$out" | sed -n 's/^Next: restore it (\(.*\)) — the way back.*/\1/p')"
    [ -n "$cmd" ] || cf "($state) next-id.sh prints no restore command: $out"
    out="$( cd "$SB_WORK" && eval "$cmd" 2>&1 )" && cmp -s "$cfg" "$SB_TMP/config.good" || cf "($state) the printed restore did not bring scripts/config.sh back: $cmd: $out"
    [ -f "$cfg" ] || cp "$SB_TMP/config.good" "$cfg"
  done
  for s in push-retry exit-trap refuse hold-output; do
    s="scripts/lib/$s.sh"; cp "$SB_WORK/$s" "$SB_TMP/helper.good"
    git -C "$SB_WORK" add -f "$s"; sbcommit -q --allow-empty -m "the helper" >/dev/null 2>&1; git -C "$SB_WORK" rm -q -f "$s" >/dev/null 2>&1; sbcommit -q -m "drop the helper" >/dev/null 2>&1
    { [ ! -e "$SB_WORK/$s" ] && [ -z "$(git -C "$SB_WORK" ls-files -- "$s")" ]; } || _fixture_die "${FUNCNAME[0]}: the deletion of $s was not committed"
    out="$( cd "$SB_WORK" && bash -c '. scripts/lib/kanban-worktree.sh' 2>&1 )"; cmd="$(printf '%s\n' "$out" | sed -n "s|.*\(git checkout .*-- $s\).*|\1|p")"
    [ -n "$cmd" ] || cf "($s, deletion committed) the board library prints no restore command: $out"
    out="$( cd "$SB_WORK" && eval "$cmd" 2>&1 )" && cmp -s "$SB_WORK/$s" "$SB_TMP/helper.good" || cf "($s, deletion committed) the printed restore did not bring it back: $cmd: $out"
    cp "$SB_TMP/helper.good" "$SB_WORK/$s"
  done
  # The edit gate and the commit guard: five refusals, each printed restore run after a plain rm, after git rm, and after that is committed.
  # The two for the whole of scripts/lib run beside a library with a staged edit and one with an unstaged edit, which they keep, and once
  # where the lost file's new version is staged, which is what comes back. A library that is there and damaged they leave: the text says how.
  local rel payload pc="$SB_WORK/scripts/githooks/pre-commit" rr="$SB_WORK/scripts/hooks/require-role.sh" row want
  local es="scripts/lib/push-retry.sh" eu="scripts/lib/exit-trap.sh"
  payload="$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/x.txt"},"cwd":"%s"}' "$SB_WORK" "$SB_WORK")"
  mkdir -p "$SB_WORK/process" "$SB_WORK/dev"
  ( cd "$SB_WORK" && for rel in scripts/lib/*.sh; do printf '0  %s  KIT  -\n' "$rel"; done ) > "$SB_WORK/process/KIT-MANIFEST"
  git -C "$SB_WORK" add -f process/KIT-MANIFEST scripts; sbcommit -q --allow-empty -m "the kit" >/dev/null 2>&1
  cp "$SB_WORK/$es" "$SB_TMP/es.good"; cp "$SB_WORK/$eu" "$SB_TMP/eu.good"
  _pv_guard_run() {   # <row> — the refusal's text in out
    local br="$SB_TRUNK"
    case "$1" in
      edit:*)   out="$(printf '%s' "$payload" | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)"; return 0 ;;
      qa:*)     mkdir -p "$SB_WORK/progress/qa_complete"; cp "$SB_WORK/ARCHIVE.md" "$SB_WORK/progress/qa_complete/SBX-1-x.md"; git -C "$SB_WORK" add progress ;;
      mutant:*) mkdir -p "$SB_WORK/dev/evidence/SBX-1/mutants"; echo x > "$SB_WORK/dev/evidence/SBX-1/mutants/m.patch"; git -C "$SB_WORK" add -f dev/evidence/SBX-1 ;;
      glob:*)   br=late; mkdir -p "$SB_WORK/dev"; echo x > "$SB_WORK/dev/note.md"; git -C "$SB_WORK" add -f dev/note.md; git -C "$SB_WORK" update-ref refs/heads/late "$SB_TRUNK" ;;
    esac
    git -C "$SB_WORK" symbolic-ref HEAD "refs/heads/$br"
    out="$( cd "$SB_WORK" && env -u MSG_OK KIT_COMMIT_HAT=Dev "$pc" 2>&1 )"
  }
  _pv_guard_reset() {
    git -C "$SB_WORK" symbolic-ref HEAD "refs/heads/$SB_TRUNK"
    git -C "$SB_WORK" rm -q -f --ignore-unmatch -- progress/qa_complete/SBX-1-x.md dev/evidence/SBX-1/mutants/m.patch dev/note.md >/dev/null 2>&1
    cp "$SB_TMP/helper.good" "$SB_WORK/$rel"; cp "$SB_TMP/es.good" "$SB_WORK/$es"; cp "$SB_TMP/eu.good" "$SB_WORK/$eu"
    git -C "$SB_WORK" add -f scripts; sbcommit -q --allow-empty -m "the helpers are back" >/dev/null 2>&1
  }
  for row in edit:hat-file hat:hat-file qa:card-field mutant:mutants glob:glob-array; do
    rel="scripts/lib/${row#*:}.sh"; cp "$SB_WORK/$rel" "$SB_TMP/helper.good"
    for state in "deleted here" "deletion staged" "deletion committed" "new version staged, deleted here"; do
      want="$SB_TMP/helper.good"
      case "$state" in
        "deleted here") rm -f "$SB_WORK/$rel" ;;
        new*) case "$row" in qa:*|mutant:*) ;; *) continue ;; esac
              want="$SB_TMP/helper.new"; { cat "$SB_TMP/helper.good"; echo "# the new version"; } > "$want"
              cp "$want" "$SB_WORK/$rel"; git -C "$SB_WORK" add -f "$rel"; rm -f "$SB_WORK/$rel" ;;
        *) git -C "$SB_WORK" rm -q -f -- "$rel" >/dev/null 2>&1 ;;
      esac
      [ "$state" != "deletion committed" ] || sbcommit -q -m "drop the helper" >/dev/null 2>&1
      [ ! -e "$SB_WORK/$rel" ] || _fixture_die "${FUNCNAME[0]}: $rel is still there ($state)"
      echo "# a staged edit" >> "$SB_WORK/$es"; git -C "$SB_WORK" add -f "$es"; echo "# an unstaged edit" >> "$SB_WORK/$eu"
      _pv_guard_run "$row"
      cmd="$(printf '%s\n' "$out" | sed -n 's/^Next: restore .*  \(.*git checkout .*\)  (or .*release zip).*/\1/p')"
      [ -n "$cmd" ] || cf "(${row%%:*}, $state) no restore command is printed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
      out="$( cd "$SB_WORK" && eval "$cmd" 2>&1 )"; cmp -s "$SB_WORK/$rel" "$want" || cf "(${row%%:*}, $state) the printed restore did not bring $rel back: $cmd: $(printf '%s' "$out" | tail -n 1)"
      grep -x '# a staged edit' "$SB_WORK/$es" >/dev/null && git -C "$SB_WORK" show ":$es" | grep -x '# a staged edit' >/dev/null || cf "(${row%%:*}, $state) the printed restore threw away the staged edit of another library"
      grep -x '# an unstaged edit' "$SB_WORK/$eu" >/dev/null || cf "(${row%%:*}, $state) the printed restore threw away the unstaged edit of another library"
      _pv_guard_reset
    done
    case "$row" in qa:*|mutant:*) ;; *) continue ;; esac
    for state in "damaged" "damage staged"; do
      printf 'if then\n' >> "$SB_WORK/$rel"; [ "$state" = "damaged" ] || git -C "$SB_WORK" add -f "$rel"
      _pv_guard_run "$row"
      printf '%s\n' "$out" | sed '/^Next:/,$d' | grep -F "/${rel##*/}: line " >/dev/null || cf "(${row%%:*}, $state) no line above the Next: names the damaged $rel: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
      case "$state" in
        "damaged") cmd="$(printf '%s\n' "$out" | sed -n 's/.* that file alone: \(git checkout -- \)<file>.*/\1/p')" ;;
        *)         cmd="$(printf '%s\n' "$out" | sed -n 's/.* that file alone: .*, or \(git checkout HEAD -- \)<file>.*/\1/p')" ;;
      esac
      ( cd "$SB_WORK" && [ -n "$cmd" ] && eval "$cmd$rel" ) >/dev/null 2>&1; cmp -s "$SB_WORK/$rel" "$SB_TMP/helper.good" || cf "(${row%%:*}, $state) the text gives no command that mends the damaged $rel: $(printf '%s\n' "$out" | sed -n '/^Next:/p' | cut -c1-500)"
      _pv_guard_reset
    done
  done
  unset -f _pv_guard_run _pv_guard_reset
  out="$(cd "$REAL_SCRIPTS" && grep -rnE 'missing|unreadable|estore (it|them|the kit)' . --include='*.sh' --include=pre-commit --exclude-dir=test | grep -F 'git checkout -- scripts/' | grep -vE 'the kit.s copy|does not name')"
  [ -z "$out" ] || cf "a restore printed for a missing file fails once its deletion is committed: $(printf '%s' "$out" | cut -c1-200 | tr '\n' '|')"
  # some git versions print no commit for a lower-case filter where no diff is asked for, so that command becomes the plain checkout again
  out="$(cd "$REAL_REPO_ROOT" && grep -rnE 'log -1 [^)]*--diff-filter=[a-z]' $(find scripts setup.sh .claude process -type f -not -path '*/test/*' | _only_kit_text) 2>/dev/null)"
  [ -z "$out" ] || cf "a printed restore names its commit with a lower-case --diff-filter, which some git versions answer with nothing: $(printf '%s\n' "$out" | cut -c1-120 | head -3 | tr '\n' '|')"
  unset -f _cl_run _cl_judge
  finish "$L ($n script(s))"
  teardown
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
