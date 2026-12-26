# KIT-CLASS: MIXED — self-test harness, harness-load cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/harness-load.sh — sourced by scripts/test/run.sh, never run on its own.
# What the harness holds about its own files at load time.
# =============================================================================

# =============================================================================
# CASE — THE HARNESS REFUSES A FUNCTION NAME THAT TWO OF ITS FILES DEFINE.
# Every file of the harness is sourced into one shell, and a helper a case defines inside its own body is defined at run time into the same
# namespace. A helper of the same name in a second file therefore replaces the first's without a word, and the cause sits two files away from
# the symptom. `run.sh` reads the
# definitions of every file it loads, before it loads any, and refuses a name defined at the top level (column 0, so at load) in one file and in
# another file at any indentation. A name two cases each define inside their own bodies is not refused: each defines it before it uses it.
# _harness_duplicate_functions reads the definitions without running them and skips here-document text, so a script a fixture plants is not read.
#   (a) a planted top-level definition in one file and an indented one in another (the incident's shape): named, with both files;
#   (b) two top-level definitions: named; a name defined at top level once and indented in the SAME file: not named;
#   (c) the same name indented in two files, and a definition inside a here-document: not named;
#   (g) the other spellings of a definition, `function name {` and `name ( )`: read like `name()`. One made by `eval` is not read.
#   (d) the loader of run.sh calls the check, refuses with exit 2 and a Next:, and does so before it sources a file;
#   (e) this harness today: nothing is named.
# =============================================================================
case_the_harness_refuses_a_function_name_two_of_its_files_define() {
  cf_reset
  local L="run.sh names a function defined at the top level of one harness file and again in another (or at the top level of two), and refuses before it loads a file; a case-local helper two cases each define, and text in a here-document, are not named"
  local d out f
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  # The planted text holds no here-document opener itself: a quoted `cat <<EOF` in this file would read as a real one to the scanner it tests.
  local hd='<''<'
  printf '%s\n' '_shared_helper() { echo top; }' '_twice() { :; }' '_same_file() { :; }' 'case_a() {' '  _same_file() { :; }' '  _local_both() { :; }' '}' > "$d/a.sh"
  printf '%s\n' 'case_b() {' '  _shared_helper() { echo shadow; }' '  _local_both() { :; }' '}' '_twice() { :; }' "cat ${hd}EOF" '_shared_helper() { echo heredoc; }' '_only_in_a_heredoc() { :; }' 'EOF' > "$d/b.sh"
  printf '%s\n' "cat ${hd}'EOT'" '_only_in_a_heredoc() { :; }' 'EOT' > "$d/c.sh"
  printf '%s\n' 'echo start' "cat ${hd}UNCLOSED" 'text that never ends the here-document' '_hidden_after_it() { :; }' > "$d/e.sh"
  printf '%s\n' '_top_then_later() { :; }' 'case_f() {' '  _top_then_later() { :; }' '}' > "$d/f.sh"
  printf '%s\n' '_spaced_parens ( ) { :; }' 'function _keyword_only {' '  :' '}' 'function _keyword_both() { :; }' > "$d/g.sh"
  printf '%s\n' 'case_h() {' '  function _spaced_parens { :; }' '  _keyword_only() { :; }' '  _keyword_both ( ) { :; }' '}' > "$d/h.sh"
  out="$(_harness_duplicate_functions "$d/g.sh" "$d/h.sh")"
  local n
  for n in _spaced_parens _keyword_only _keyword_both; do
    printf '%s\n' "$out" | grep -E "^$n: .*g\.sh.*h\.sh" >/dev/null || cf "(g) $n, defined in two files in another spelling, was not named: $(printf '%s' "$out" | tr '\n' '|')"
  done
  out="$(_harness_duplicate_functions "$d/a.sh" "$d/b.sh" "$d/c.sh" "$d/e.sh" "$d/f.sh")"
  printf '%s\n' "$out" | grep -E '^_shared_helper: .*a\.sh.*b\.sh' >/dev/null || cf "(a) the top-level helper a second file redefines in a case body was not named with both files: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_twice: .*a\.sh.*b\.sh' >/dev/null || cf "(b) two top-level definitions of one name were not named: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_same_file: .*a\.sh' >/dev/null || cf "(b) a name defined at the top level and again inside a case body of the SAME file was not named (it replaces the helper for every later case): $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_top_then_later: .*f\.sh' >/dev/null || cf "(b) a second same-file redefinition was not named: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_local_both:' >/dev/null && cf "(c) a case-local helper two cases each define, with no top-level twin, was named"
  printf '%s\n' "$out" | grep -E '^_only_in_a_heredoc:' >/dev/null && cf "(c) a definition inside a here-document was read as the harness's"
  printf '%s\n' "$out" | grep -F 'e.sh' | grep -i 'here-document' >/dev/null || cf "(f) a file that ends inside an unclosed here-document was not refused (the rest of it would go unscanned): $(printf '%s' "$out" | tr '\n' '|')"
  rm -rf "$d"
  # (d) the loader: the check, the refusal, its exit class and its Next:, all before the loop that sources
  local entry="$HARNESS_ENTRY" call src
  call="$(grep -n '"\$(_harness_duplicate_functions)"' "$entry" | head -1 | cut -d: -f1)"
  src="$(grep -n '^for _hs in ' "$entry" | head -1 | cut -d: -f1)"
  { [ -n "$call" ] && [ -n "$src" ] && [ "$call" -lt "$src" ]; } || cf "(d) the loader does not call _harness_duplicate_functions before it sources the first file (call at ${call:-none}, loop at ${src:-none})"
  sed -n "${call:-1},$(( ${src:-1} ))p" "$entry" | grep -F 'exit 2' >/dev/null || cf "(d) the loader's refusal does not exit 2"
  sed -n "${call:-1},$(( ${src:-1} ))p" "$entry" | grep -F 'Next:' >/dev/null || cf "(d) the loader's refusal has no Next:"
  # (e) this harness, as loaded
  out="$(_harness_duplicate_functions)"
  [ -z "$out" ] || cf "(e) this harness defines a function in more than one file: $(printf '%s' "$out" | tr '\n' '|')"
  finish "$L"
}

# =============================================================================
# CASE — NO SHIPPED SCRIPT OR CASE CHECKS SYNTAX BY READING THE TEXT FROM STDIN.
# On macOS's bash 3.2, `printf '%s\n' "$text" | bash -n` prints the syntax error and EXITS 0, so a check written that way passes there on text that does not
# parse (a release gate's Verify line did, and a full run on that host was red for it). THE RULE: a syntax check of TEXT is `bash -n -c "$text"`; on
# bash 3.2 a file form (`bash -n file`, `< file`, /dev/stdin, `<(…)`, `<<<`) misses this error class too, so it does not stand in for `-c`.
# This reads the harness and the scripts process/KIT-MANIFEST lists (the kit's own files, never an adopter's scripts) for the stdin shapes: a pipe that ends
# in `bash -n` or `sh -n` with no operand, `-n -`, and `-n <<`. A comment line is skipped, and `|| bash -n "$f"` (a file operand) is not a pipe.
#   (a) the planted text names the four shapes and none of the controls;
#   (b) today's harness and manifest scripts name none.
# =============================================================================
case_no_script_checks_syntax_by_reading_the_text_on_stdin() {
  cf_reset
  local L="no harness file or shipped script runs bash -n or sh -n on text from stdin (a pipe, -, or a here-document), the form macOS's bash 3.2 answers 0 for"
  local d f hits n
  _stdin_syntax_uses() {  # <file…> — `file:line:text` for each stdin-shaped syntax check, comment lines skipped
    local g
    for g in "$@"; do
      [ -f "$g" ] || continue
      awk -v F="$g" '
        /^[[:space:]]*#/ { next }
        /(^|[^|])\|[[:space:]]*(bash|sh)[[:space:]]+-n[[:space:]]*($|[;&|)<>]|2>)/ || /(bash|sh)[[:space:]]+-n[[:space:]]+-([[:space:]]|$)/ || /(bash|sh)[[:space:]]+-n[[:space:]]*<<</ || /(bash|sh)[[:space:]]+-n[[:space:]]*<</ { print F ":" FNR ":" $0 }' "$g"
    done
  }
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  printf '%s\n' 'printf "%s\n" "$t" | bash -n 2>/dev/null' 'echo "$t" | sh -n' 'bash -n - < "$f"' 'bash -n <<< "$t"' \
    'bash -n -c "$t" 2>/dev/null' 'bash -n "$file"' '[ -f "$s" ] || bash -n "$s" || exit 1' '# printf "%s\n" "$t" | bash -n   (a comment)' > "$d/planted.sh"
  hits="$(_stdin_syntax_uses "$d/planted.sh")"
  n="$(printf '%s\n' "$hits" | grep -c 'planted.sh' || true)"
  [ "$n" -eq 4 ] || cf "(a) the four stdin shapes were not all named, or a control was: $n line(s): $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$hits" | grep -E 'bash -n -c|bash -n "\$file"|bash -n "\$s"|a comment' >/dev/null && cf "(a) a control was named: $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  rm -rf "$d"
  local files=()
  while IFS= read -r f; do [ -n "$f" ] && [ "$f" != "$HARNESS_DIR/cases/harness-load.sh" ] && files+=("$f"); done <<HARNESS_BASHN_EOF
$(_harness_kit_sources)
HARNESS_BASHN_EOF
  # the kit's own scripts, as process/KIT-MANIFEST lists them (an adopter's own scripts are not ours to judge)
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" rel n_man=0
  [ -f "$man" ] || _fixture_die "case_no_script_checks_syntax_by_reading_the_text_on_stdin: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  while IFS= read -r rel; do
    [ -n "$rel" ] && [ -f "$REAL_REPO_ROOT/$rel" ] || continue
    case "$rel" in scripts/*) files+=("$REAL_REPO_ROOT/$rel"); n_man=$((n_man + 1)) ;; esac
  done <<HARNESS_MANIFEST_EOF
$(awk '!/^#/ && NF >= 2 { print $2 }' "$man" | _only_kit_text)
HARNESS_MANIFEST_EOF
  [ "$n_man" -gt 0 ] || cf "(control) no script was read from process/KIT-MANIFEST, so the scan covered only the harness"
  hits="$(_stdin_syntax_uses ${files[@]+"${files[@]}"})"
  [ -z "$hits" ] || cf "(b) a script or case checks syntax from stdin: $(printf '%s' "$hits" | cut -c1-200 | tr '\n' '|')"
  finish "$L"
}

# =============================================================================
# CASE — NO SHIPPED SCRIPT OR CASE WRITES AN UNBRACED NAME AGAINST A NON-ASCII BYTE.
# macOS's bash 3.2, under a UTF-8 locale with a collation, reads the first byte of a multibyte character as part of the name before it: `"$n— x"` expands a
# variable named n plus that byte, and under `set -u` the script stops with "unbound variable" instead of printing its line. Bash 5
# and the C locale read the name alone, so no other host shows it. THE RULE: a name directly followed by a
# non-ASCII byte is braced, `${name}`. This reads the harness and the shell programs process/KIT-MANIFEST lists (the kit's own files, never an adopter's
# scripts), byte by byte (LC_ALL=C). A comment line is skipped; an escaped `\$name` expands nothing and is not named; `$1`, `$?` and `$#` are one character
# long to bash and are not named.
#   (a) the planted text names each unbraced shape and none of the controls;
#   (b) today's harness and manifest scripts name none.
# =============================================================================
case_no_script_writes_an_unbraced_name_against_a_non_ascii_byte() {
  cf_reset
  local L="no harness file or shipped script writes an unbraced \$name directly against a non-ASCII byte, which macOS's bash 3.2 reads as part of the name"
  local d f hits n
  _unbraced_name_uses() {  # <file…> — `file:line:text` for each unbraced name against a high byte, comment lines skipped
    local g
    for g in "$@"; do
      [ -f "$g" ] || continue
      LC_ALL=C awk -v F="$g" '
        /^[[:space:]]*#/ { next }
        /(^|[^\\])\$[A-Za-z_][A-Za-z0-9_]*[\200-\377]/ { print F ":" FNR ":" $0 }' "$g"
    done
  }
  d="$(mktemp -d "${TMPDIR:-/tmp}/kit-unbraced.XXXXXX")" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  # The planted lines are written with the dash and the accent as octal bytes, so this file holds none of the shapes it refuses.
  printf 'echo "a $n\342\200\224 b"\necho "$long_name_2\303\251"\n$v\342\206\222\n  cf "left: $left\342\200\246"\n' > "$d/planted.sh"
  printf 'echo "${n}\342\200\224"\necho "$n \342\200\224"\necho "\\$n\342\200\224"\necho "$1\342\200\224 $?\342\200\224"\n# echo "$n\342\200\224"   (a comment)\necho "$(n)\342\200\224"\n' > "$d/controls.sh"
  hits="$(_unbraced_name_uses "$d/planted.sh")"
  n="$(printf '%s\n' "$hits" | grep -c 'planted.sh' || true)"
  [ "$n" -eq 4 ] || cf "(a) the four unbraced shapes were not all named: $n of 4"
  hits="$(_unbraced_name_uses "$d/controls.sh")"
  [ -z "$hits" ] || cf "(a) a control was named: $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  rm -rf "$d"
  local files=()
  while IFS= read -r f; do [ -n "$f" ] && files+=("$f"); done <<HARNESS_NAME_EOF
$(_harness_kit_sources)
HARNESS_NAME_EOF
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" rel first n_man=0
  [ -f "$man" ] || _fixture_die "case_no_script_writes_an_unbraced_name_against_a_non_ascii_byte: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  while IFS= read -r rel; do
    [ -n "$rel" ] && [ -f "$REAL_REPO_ROOT/$rel" ] || continue
    case "$rel" in
      *.sh) ;;
      *) first=""; IFS= read -r first < "$REAL_REPO_ROOT/$rel" 2>/dev/null || true
         case "$first" in '#!'*[/\ ]bash|'#!'*[/\ ]bash\ *|'#!'*/sh|'#!'*/sh\ *) ;; *) continue ;; esac ;;
    esac
    files+=("$REAL_REPO_ROOT/$rel"); n_man=$((n_man + 1))
  done <<HARNESS_NAMEMAN_EOF
$(awk '!/^#/ && NF >= 2 { print $2 }' "$man" | _only_kit_text)
HARNESS_NAMEMAN_EOF
  [ "$n_man" -gt 0 ] || cf "(control) no shell program was read from process/KIT-MANIFEST, so the scan covered only the harness"
  hits="$(_unbraced_name_uses ${files[@]+"${files[@]}"} | LC_ALL=C sort -u)"
  [ -z "$hits" ] || cf "(b) unbraced name(s) against a non-ASCII byte. Next: brace it: \${name} — at $(printf '%s\n' "$hits" | LC_ALL=C awk -F: '{ sub("^.*/scripts/", "scripts/", $1); printf "%s:%s ", $1, $2 }')"
  finish "$L"
}

# =============================================================================
# CASE — THE HARNESS LIBRARY AND ITS ENTRY POINT MAKE THEIR TEMP PATHS UNDER TMPDIR, AND NO BARE `mktemp` IS LEFT IN THEM.
# macOS's `mktemp` given no template ignores TMPDIR (measured on macOS 15: even under `env -i`), so every sandbox landed in /var/folders whatever the caller exported.
# THE RULE: scripts/test/lib/ and run.sh make temp paths through `_tmp_make` (a template under ${TMPDIR:-/tmp}); a `mktemp` with no template is refused there.
# The rule does not reach the case files: each makes its own scratch directory with a bare `mktemp -d`, which macOS puts in /var/folders whatever TMPDIR holds, and holding
# them to it is a ruling about every case file, not a row here.
#   (a) with TMPDIR exported to a scratch directory, make_sandbox's SB_TMP is under it;
#   (b) the scan names the planted bare forms and none of the controls;
#   (c) today's library and run.sh name none.
# =============================================================================
case_the_harness_library_makes_its_temp_paths_under_tmpdir() {
  cf_reset
  local L="make_sandbox honours an exported TMPDIR, and no file under scripts/test/lib/, nor run.sh, calls mktemp without a template"
  local d t got want f hits n
  d="$(mktemp -d "${TMPDIR:-/tmp}/kit-tmpdir-case.XXXXXX")" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  want="$(cd "$d" && pwd -P)"
  got="$( export TMPDIR="$d"; make_sandbox; t="$(cd "$SB_TMP" && pwd -P)"; teardown; printf '%s' "$t" )"
  case "$got" in "$want"/*) ;; *) cf "(a) with TMPDIR=$want the sandbox was made at ${got:-nowhere}" ;; esac
  _bare_mktemp_uses() {  # <file…> — `file:line:text` for each mktemp with no template, comment lines skipped
    for f in "$@"; do
      [ -f "$f" ] || continue
      awk -v F="$f" '/^[[:space:]]*#/ { next } /mktemp( +-[a-zA-Z]+)*[[:space:]]*($|[);`|&]|2>)/ { print F ":" FNR ":" $0 }' "$f"
    done
  }
  printf '%s\n' 'x="$(mktemp -d)"' 'y="$(mktemp)"' 'z=`mktemp -d`' 'w="$(mktemp -d 2>/dev/null)"' \
    'a="$(mktemp -d "${TMPDIR:-/tmp}/n.XXXXXX")"' 'b="$(mktemp -d /var/tmp/k.XXXXXX 2>/dev/null)"' 'for c in cp mktemp chmod; do' '# x="$(mktemp -d)"   (a comment)' > "$d/planted.sh"
  hits="$(_bare_mktemp_uses "$d/planted.sh")"
  n="$(printf '%s\n' "$hits" | grep -c 'planted.sh' || true)"
  [ "$n" -eq 4 ] || cf "(b) the four bare forms were not all named, or a control was: $n line(s): $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  rm -rf "$d"
  hits="$(_bare_mktemp_uses "$HARNESS_DIR"/lib/*.sh "$HARNESS_ENTRY")"
  [ -z "$hits" ] || cf "(c) a library file or run.sh calls mktemp with no template: $(printf '%s' "$hits" | cut -c1-200 | tr '\n' '|')"
  finish "$L"
}

# =============================================================================
# CASE — case_isolation DOES NOT PASS WHERE THE TREE IT GUARDS IS NOT A GIT WORK TREE.
# In a plain unpacked directory `git rev-parse HEAD` and `git status` print nothing both before and after the run, so the case compared two empty
# answers, passed, and said the real tree's HEAD and working tree were unchanged: it had measured nothing. It SKIPs there and says so.
# The case runs case_isolation against a directory that is no work tree, with the before-values a run there would hold, and reads what it prints.
# =============================================================================
case_isolation_does_not_pass_where_the_tree_is_not_a_git_work_tree() {
  cf_reset
  local L="case_isolation skips, saying nothing was measured, where the tree it guards is not a git work tree, and does not print PASS there"
  local d out
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  out="$( REAL_REPO_ROOT="$d" REAL_HEAD_BEFORE="(no HEAD yet)" REAL_STATUS_BEFORE="" REAL_RECORDS_BEFORE="" case_isolation 2>&1 )" || true
  rm -rf "$d"
  case "$out" in *PASS*) cf "case_isolation passed on a directory that is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *SKIP*) : ;; *) cf "case_isolation did not SKIP on a directory that is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"not a git work tree"*) : ;; *) cf "its SKIP does not say the tree is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  finish "$L"
}

# =============================================================================
# CASE — THE 0.13.0 VERIFY LINE THAT NAMES A REMOTE TAKES `origin` BEFORE THE FIRST REMOTE.
# It read `refs/remotes/origin/HEAD`, so a project whose remote has another name got exit 128. A first draft took the alphabetically first remote, which
# is `backup` beside `origin` and has no HEAD. The line takes KWT_REMOTE, else `origin` when there is one, else the first remote, as every kit script does.
#   (a) a repository whose only remote is `upstream`, with its HEAD set: exit 0;
#   (b) a repository with `backup` (no HEAD) and `origin` (HEAD set): exit 0.
# =============================================================================
case_the_history_verify_line_that_names_a_remote_takes_origin_before_the_first_remote() {
  cf_reset
  local L="the release history's Verify line that reads a remote's HEAD exits 0 for a repository whose only remote is upstream, and for one with backup (no HEAD) beside origin"
  local hist="$REAL_REPO_ROOT/process/KIT-RELEASE-HISTORY.md" line d rc
  [ -f "$hist" ] || { skp_lived "$L" "process/KIT-RELEASE-HISTORY.md is absent from this tree"; return; }
  line="$(grep -m1 'symbolic-ref --short "refs/remotes/\$r/HEAD"' "$hist" | sed 's/^[[:space:]]*Verify: //')"
  [ -n "$line" ] || { cf "(instrument) no Verify line reading a remote's HEAD was found in the history, so this case holds nothing"; finish "$L"; return; }
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  _scratch_register "$d"
  local g="git -c user.email=t@t.invalid -c user.name=t"
  mkdir -p "$d/a/scripts" "$d/up.git" "$d/or.git" "$d/bk.git"
  git init -q --bare "$d/up.git"; git init -q --bare "$d/or.git"; git init -q --bare "$d/bk.git"
  ( cd "$d/a" && git init -q -b main && printf 'x\n' > scripts/finish-pr.sh && git add -A && $g commit -q -m i \
      && git remote add upstream "$d/up.git" && git push -q upstream main 2>/dev/null && git remote set-head upstream main )
  rc=0; ( cd "$d/a" && env -u KWT_REMOTE bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the line exited $rc in a repository whose only remote is upstream"
  mkdir -p "$d/b/scripts"
  ( cd "$d/b" && git init -q -b main && printf 'x\n' > scripts/finish-pr.sh && git add -A && $g commit -q -m i \
      && git remote add backup "$d/bk.git" && git remote add origin "$d/or.git" && git push -q origin main 2>/dev/null && git remote set-head origin main )
  rc=0; ( cd "$d/b" && env -u KWT_REMOTE bash -c "$line" ) >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the line exited $rc beside a first remote (backup) that has no HEAD, though origin has one"
  rm -rf "$d"
  finish "$L"
}
