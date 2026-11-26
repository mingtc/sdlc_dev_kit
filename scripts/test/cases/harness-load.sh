# KIT-CLASS: MIXED — self-test harness, harness-load cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/harness-load.sh — sourced by scripts/test/run.sh, never run on its own.
# What the harness holds about its own files at load time.
# =============================================================================

# =============================================================================
# CASE — THE HARNESS REFUSES A FUNCTION NAME THAT TWO OF ITS FILES DEFINE.
# Every file of the harness is sourced into one shell, and a helper a case defines inside its own body is defined at run time into the same
# namespace. A helper of the same name in a second file therefore replaces the first's without a word: a case's `_hk_run` replaced
# `cases/kit-init.sh`'s own, and a full run died under `set -u` two hours in, with the cause two files away from the symptom. `run.sh` now reads the
# definitions of every file it loads, before it loads any, and refuses a name defined at the top level (column 0, so at load) in one file and in
# another file at any indentation. A name two cases each define inside their own bodies is not refused: each defines it before it uses it.
# _harness_duplicate_functions reads the definitions without running them and skips here-document text, so a script a fixture plants is not read.
#   (a) a planted top-level definition in one file and an indented one in another (the incident's shape): named, with both files;
#   (b) two top-level definitions: named; a name defined at top level once and indented in the SAME file: not named;
#   (c) the same name indented in two files, and a definition inside a here-document: not named;
#   (d) the loader of run.sh calls the check, refuses with exit 2 and a Next:, and does so before it sources a file;
#   (e) this harness today: nothing is named.
# =============================================================================
case_the_harness_refuses_a_function_name_two_of_its_files_define() {
  cf_reset
  local L="run.sh names a function defined at the top level of one harness file and again in another (or at the top level of two), and refuses before it loads a file; a case-local helper two cases each define, and text in a here-document, are not named"
  local d out f
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  printf '%s\n' '_shared_helper() { echo top; }' '_twice() { :; }' '_same_file() { :; }' 'case_a() {' '  _same_file() { :; }' '  _local_both() { :; }' '}' > "$d/a.sh"
  printf '%s\n' 'case_b() {' '  _shared_helper() { echo shadow; }' '  _local_both() { :; }' '}' '_twice() { :; }' 'cat <<EOF' '_shared_helper() { echo heredoc; }' '_only_in_a_heredoc() { :; }' 'EOF' > "$d/b.sh"
  printf '%s\n' 'cat <<'"'"'EOT'"'"'' '_only_in_a_heredoc() { :; }' 'EOT' > "$d/c.sh"
  out="$(_harness_duplicate_functions "$d/a.sh" "$d/b.sh" "$d/c.sh")"
  printf '%s\n' "$out" | grep -E '^_shared_helper: .*a\.sh.*b\.sh' >/dev/null || cf "(a) the top-level helper a second file redefines in a case body was not named with both files: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_twice: .*a\.sh.*b\.sh' >/dev/null || cf "(b) two top-level definitions of one name were not named: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^_same_file:' >/dev/null && cf "(b) a name defined at the top level and indented in the SAME file was named"
  printf '%s\n' "$out" | grep -E '^_local_both:' >/dev/null && cf "(c) a case-local helper two cases each define was named"
  printf '%s\n' "$out" | grep -E '^_only_in_a_heredoc:' >/dev/null && cf "(c) a definition inside a here-document was read as the harness's"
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
# parse (a release gate's Verify line did, and a full run on that host was red for it). A syntax check is `bash -n -c "$text"`, or `bash -n <file>`.
# This reads every shell file of the harness and the shipped scripts for the three stdin shapes: a pipe into `bash -n` or `sh -n`, `-n -`, and
# `-n <<`. A comment line is skipped; the planted line below holds each shape and the controls hold none.
#   (a) the planted text names all three shapes and none of the three controls;
#   (b) today's harness and scripts name none.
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
        /\|[[:space:]]*(bash|sh)[[:space:]]+-n([[:space:]]|$)/ || /(bash|sh)[[:space:]]+-n[[:space:]]+-([[:space:]]|$)/ || /(bash|sh)[[:space:]]+-n[[:space:]]*<<</ || /(bash|sh)[[:space:]]+-n[[:space:]]*<</ { print F ":" FNR ":" $0 }' "$g"
    done
  }
  d="$(mktemp -d)" || { cf "(instrument) no scratch directory"; finish "$L"; return; }
  printf '%s\n' 'printf "%s\n" "$t" | bash -n 2>/dev/null' 'echo "$t" | sh -n' 'bash -n - < "$f"' 'bash -n <<< "$t"' \
    'bash -n -c "$t" 2>/dev/null' 'bash -n "$file"' '# printf "%s\n" "$t" | bash -n   (a comment)' > "$d/planted.sh"
  hits="$(_stdin_syntax_uses "$d/planted.sh")"
  n="$(printf '%s\n' "$hits" | grep -c 'planted.sh' || true)"
  [ "$n" -eq 4 ] || cf "(a) the four stdin shapes were not all named, or a control was: $n line(s): $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$hits" | grep -E 'bash -n -c|bash -n "\$file"|a comment' >/dev/null && cf "(a) a control was named: $(printf '%s' "$hits" | tr '\n' '|' | cut -c1-300)"
  rm -rf "$d"
  local files=()
  while IFS= read -r f; do [ -n "$f" ] && [ "$f" != "$HARNESS_DIR/cases/harness-load.sh" ] && files+=("$f"); done <<HARNESS_BASHN_EOF
$(_harness_sources)
HARNESS_BASHN_EOF
  for f in "$REAL_SCRIPTS"/*.sh "$REAL_SCRIPTS"/lib/*.sh "$REAL_SCRIPTS"/hooks/*.sh "$REAL_SCRIPTS"/githooks/*; do files+=("$f"); done
  hits="$(_stdin_syntax_uses ${files[@]+"${files[@]}"})"
  [ -z "$hits" ] || cf "(b) a script or case checks syntax from stdin: $(printf '%s' "$hits" | cut -c1-200 | tr '\n' '|')"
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
  out="$( REAL_REPO_ROOT="$d" REAL_HEAD_BEFORE="(no HEAD yet)" REAL_STATUS_BEFORE="" REAL_RECORDS_BEFORE="" case_isolation 2>&1 )" || true
  rm -rf "$d"
  case "$out" in *PASS*) cf "case_isolation passed on a directory that is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *SKIP*) : ;; *) cf "case_isolation did not SKIP on a directory that is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"not a git work tree"*) : ;; *) cf "its SKIP does not say the tree is not a git work tree: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  finish "$L"
}
