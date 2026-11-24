#!/usr/bin/env bash
# KIT-CLASS: MIXED — self-test harness for the kanban scripts. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/run.sh — the kit's self-test harness for the board scripts.
#
# HOW TO RUN
#   ./scripts/test/run.sh          # run every case; exit 0 iff none FAILed
#   ./scripts/test/run.sh --cases <name>[,<name>...]   # run only the named cases (or KIT_TEST_CASES=<names>)
#   ./scripts/test/run.sh --core   # the fast core: a partial run of the CORE_CASES list below (a measured, dated list);
#                                  # a listed case this tree does not define (a removed add-on's) is left out and named
#   ./scripts/test/run.sh --list   # print the case names, one a line, and run nothing
#   A SELECTED RUN IS A PARTIAL RUN, AND IS NEVER A GREEN FULL RUN: it prints a `partial:` line, exits 1 when a
#   selected case FAILs and exits 3 (never 0) when every selected case passed. Exit 0 is the full list's alone.
#   A name that is not a defined case refuses the run (exit 2) before anything runs. The selection is applied
#   after the case-list check, so the full run is the same run it always was. Every run prints each case's
#   seconds in `case-seconds:` lines after its outcome table, and the whole run's in `run-seconds:`.
#   A FULL RUN TAKES HOURS (measured 2026-11-23): the cases run one after another, and the ones that kill a program
#   before each of its writes, and the module-adoption ones, are about half of it. `--core` is the list a change is
#   first checked against: minutes, and a PARTIAL run. The `case-seconds:` lines give the figures to re-measure from.
#   KIT_TEST_KILL_ALL=1 ./scripts/test/run.sh
#                                  # the cases that kill a program before each of its writes use every write
#                                  # and every order of enabling, not the bounded set (lib/modules.sh)
#
# It exits 0 when no case FAILs, and NONZERO when any does, printing a summary at the end of four
# outcomes: PASS, FAIL, SKIP, and N/A-on-lived-tree — a case whose subject (a shipped file) is
# gone from a tree that finished day one. N/A is expected only on an adopted tree, and the
# four add up to the number of cases defined.
#
# WHAT IT IS — and IS NOT
#   • Pure bash + git, plus `perl`, which rewrites sandbox fixtures and is PROBED AT
#     STARTUP: its absence is a refusal with the reason. `node` and `python3` are
#     OPTIONAL — cases needing them SKIP loudly. The KIT's floor is git and a POSIX
#     shell; perl is the HARNESS's dependency. It tests the SCRIPTS, not the project.
#   • It is DELIBERATELY NOT wired into scripts/verify.sh — it is an ON-DEMAND
#     developer/QA tool for proving a change to the board scripts is correct
#     without risking the real board or the real remote. RUN IT BY HAND AFTER
#     TOUCHING ANY SCRIPT IT COVERS — including the hooks, the githooks and lib/.
#     The covering set is the CASES list and the sandbox copies each case makes.
#
# ISOLATION (the whole point)
#   Every case builds a THROWAWAY sandbox in a fresh `mktemp -d`: a work repo
#   (`git init`) whose remote is a local BARE repo (`git init --bare`), seeds a
#   minimal progress/** board + ARCHIVE.md, and COPIES the scripts-under-test
#   into the sandbox so they resolve the SANDBOX as their repo root — never this
#   real repo, never the real `.kanban-wt/`, never the real remote. The sandbox
#   is torn down after each case. A failing case cannot mutate the real repo, and
#   case_isolation proves that rather than asserting it.
#
# CONCURRENT RUNS. Instances may run side by side on one machine, each in its own tree. Nothing a run
#   writes has a fixed name: every sandbox, bare remote and progress-record directory comes from its own
#   `mktemp -d`, a render server takes an ephemeral port, and none writes user-level git configuration. Measured: two full
#   runs of one build, started together in separate scratch projects, ended with the same outcomes as
#   one run alone. What two runs cannot share is ONE TREE: case_isolation compares the real repository
#   before and after, so a second session writing into the tree under test can fail it. If a run fails
#   while another was running, and the failure names a sandbox file that does not exist, re-run alone
#   before debugging; that symptom has not been reproduced. (case_isolation is a different property:
#   the real repository is unchanged.)
#
# THE TRUNK IS DERIVED; THE PREFIX AND THE ROLE SET ARE THE KIT'S SHIPPED VALUES
#   The trunk comes from this repo's own <remote>/HEAD, else kanban-worktree.sh's
#   KWT_TRUNK_LAST_RESORT. The prefix and the role set are the neutral values lib/fixtures.sh
#   declares, which every sandbox is reset to, so a project that changed any of the three still
#   gets a green harness. A harness that asserts one project's literals is a harness that
#   reddens on adoption and teaches the adopter to ignore it.
#
# PROJECT-SPECIFIC FAMILIES ARE PROBED, NEVER ASSUMED
#   Two families exist only if this project has the surface they test:
#     • the CONSUMER-UPDATER family runs only when CONSUMER_SCRIPT
#       (scripts/test/lib/fixtures.sh) names an executable — a vendoring/updater script
#       is a DISTRIBUTION MODEL, not a kit feature (see process/doctrine/distribution.md);
#     • the RELEASE family runs against release.sh's declared SEAMS
#       (VERSION_FILES / RELEASE_DOCS / the publish config), which the harness
#       fills in inside the sandbox. It never asserts one project's version files.
#   Anything absent SKIPs loudly. A SKIP is a statement about the environment; it
#   is never used to hide a missing behaviour (`grep -rni 'no capability probe'
#   scripts/test/cases` finds the cases that deliberately have none).
#
# AN ADD-ON'S CASES ride with the add-on: modules/<name>/test/cases/*.sh define them, loaded with the
#   harness's own files, and modules/<name>/test/CASE-LIST lists them. They run after the core cases and
#   before case_isolation; a case an add-on defines and does not list refuses the run, as a core
#   case missing from CASES below does (lib/addon-cases.sh). A tree without that directory has none.
#
# RUN IT FROM A BUILT KIT. It is a witness only when run from an unzipped release given
# day-one git topology. The repository that maintains the kit stores it DISARMED
# (`_claude/`, not `.claude/`), so in place the day-one cases skip and false reds occur;
# the harness refuses there, because that tree has no process/KIT-MANIFEST.
#
# A few sites read whichever of `_claude/` or `.claude/` exists, so they still find the
# shipped tree in place. That is a convenience at those sites, not a mode this harness
# offers: do not widen it into one. To list them (the comment skip keeps this recipe
# from matching itself):
#
#   awk '!/^[[:space:]]*#/ && /_claude/ && /REAL_REPO_ROOT/ {print FILENAME":"FNR": "fn}
#        /^[A-Za-z_][A-Za-z0-9_]*\(\)/{fn=$1}' scripts/test/run.sh scripts/test/lib/*.sh scripts/test/cases/*.sh
#
# THE PIPEFAIL RULE. Under `set -o pipefail`, a reader that exits before draining its
# input — `grep -q`, `grep -m`, `head`, `sed …q`, `read` — closes the pipe; once the
# producer's output exceeds the 64KB pipe buffer the producer dies of SIGPIPE, and
# pipefail makes that the pipeline's status, so a match reads as "not found". Capturing
# the output into a variable first does not help: it only moves which process dies.
#   • IN THIS HARNESS write no `find … | head -1` and no piped `grep -q`: every producer is a
#     fixture a future case can enlarge. Other early readers (`head` after grep or sed,
#     `grep -m`, `sed …q`, `read`) are not censused; prefer a here-string or a variable for them.
#   • IN THE SHIPPED SCRIPTS the rule binds producers that can grow (a repository, a
#     board, a history, the network, a function's output). A pipe validating a single flag
#     value is left.
#   case_probe_victim_selection_survives_pipefail enforces the harness half and the shipped
#   `git`/`find`/`ls`/`cat` producers piped into `grep -q`; case_shipped_membership_tests_do_not_pipe_a_list
#   enforces a variable list or a function's output piped into a quiet grep. The fix: drop the `-q`
#   and redirect (`| grep -F pat >/dev/null` drains the input and returns the same
#   status), or test the string with `[[ "$out" == *pat* ]]`. A bare `grep -q FILE`
#   has no pipe and is unaffected. A variable that holds a list is read through a
#   here-string (`grep -qx -- "$id" <<< "$list"`), never piped from `printf`.
set -uo pipefail

# A USAGE REQUEST IS ALWAYS LEGAL AND ALWAYS SUCCEEDS, IN ANY POSITION (process/contracts/issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) set -- --help; break ;; esac; done
case "${1:-}" in
  -h|--help)
    # The window ends at the header's last comment line, derived rather than typed.
    _rs_end="$(awk 'NR>2 && !/^#/{print NR-1; exit}' "${BASH_SOURCE[0]:-$0}")"
    sed -n "3,${_rs_end:-34}p" "${BASH_SOURCE[0]:-$0}" | sed 's|^# \{0,1\}||'
    exit 0 ;;
esac
# THE SELECTOR (the header says what a selected run is). A flag beats the environment variable.
SEL_VIA=""; SEL_LIST="${KIT_TEST_CASES:-}"; SEL_LISTONLY=""; SEL_CORE=""
[ -z "$SEL_LIST" ] || SEL_VIA="KIT_TEST_CASES"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --cases) [ "$#" -ge 2 ] || { echo "run.sh: --cases takes a list of case names, comma or space separated." >&2; echo "        Next: ./scripts/test/run.sh --list prints the names." >&2; exit 2; }
             SEL_VIA="--cases"; SEL_LIST="$2"; shift 2 ;;
    --cases=*) SEL_VIA="--cases"; SEL_LIST="${1#--cases=}"; shift ;;
    --core) SEL_CORE=1; shift ;;
    --list) SEL_LISTONLY=1; shift ;;
    *) echo "run.sh: unknown option '$1' — this harness takes --cases <names>, --core and --list, or no arguments." >&2
       echo "        Run  run.sh --help  for what it does." >&2
       exit 2 ;;
  esac
done

# perl is required: nearly every sandbox is built with it, so there is no skip path.
command -v perl >/dev/null 2>&1 || {
  echo "run.sh: perl is required by this harness and is not on PATH." >&2
  echo "        It rewrites sandbox fixtures; there is no skip path, because nearly every case" >&2
  echo "        builds its sandbox with it. The KIT itself needs only git and a POSIX shell —" >&2
  echo "        this dependency is the TEST HARNESS's, and it is stated in the header above." >&2
  exit 1
}

REAL_REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REAL_SCRIPTS="$REAL_REPO_ROOT/scripts"

# ── THE MANIFEST IS REQUIRED, AND ITS ABSENCE IS A REFUSAL RATHER THAN A SKIP. ───────────────
#
# `process/KIT-MANIFEST` is generated by the build and never tracked, so its presence answers
# "am I a built kit?". The cases about the shipped population derive it from this manifest;
# with a skip they would run against nothing and print a green.
if [ ! -f "$REAL_REPO_ROOT/process/KIT-MANIFEST" ]; then
  {
    echo "run.sh: REFUSING — there is no process/KIT-MANIFEST in this tree."
    echo
    echo "  This harness is a witness only when it runs from a BUILT KIT: an unzipped release"
    echo "  given day-one git topology. The manifest is written by the build and is never"
    echo "  tracked, so its absence means one of four things, and none of them is runnable:"
    echo
    echo "    * this is a clone of the kit's repository. A clone has no manifest. In an unmodified"
    echo "      clone, ./scripts/kit-manifest.sh writes it from the commit, and this runs again;"
    echo "      or run the harness from an unzipped release instead."
    echo
    echo "    * this is the kit's own source repository. Running here is unsupported — the kit"
    echo "      is stored disarmed, so the day-one cases skip on paths that exist under another"
    echo "      spelling and at least one case reports a red with no defect behind it. Build a"
    echo "      zip and run it there instead."
    echo
    echo "    * this is a project that adopted the kit BEFORE the manifest shipped, and has"
    echo "      re-copied scripts/test/ without it. Copy process/KIT-MANIFEST across from the"
    echo "      same zip you took scripts/test/ from; they are one unit."
    echo
    echo "    * the manifest was deleted. Re-unzip it; it is generated, not authored."
    echo
    echo "  Refusing rather than running: the cases that ask about the shipped population derive"
    echo "  that population from this file, and without it they would assert nothing and print"
    echo "  a green while doing it."
  } >&2
  exit 2
fi

# ── THE HARNESS'S OWN TEXT IS A POPULATION, AUTHORED ONCE. ───────────────────────────────────
#
# Several cases census this harness's source: its role literals, minting cases, piped readers,
# landing prologues and fixture appends. Inside a function `${BASH_SOURCE[0]}` names the file
# the function was DEFINED in, not the harness, so a census must read the population derived
# here from the one list the loader sources: the entry point, then _harness_sourced (lib/*.sh,
# then cases/*.sh, in C-locale order). A file placed there is harness: loaded, and censused.
#
# _harness_probe_copy concatenates the population for the cases that plant into a copy or
# excise their own body; a census reporting a line of it passes it through _harness_where,
# which names the file and the line in it. Every case that reads the population asserts it is
# whole (_harness_population_is_whole), so a population that lost a file reddens.
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARNESS_ENTRY="$HARNESS_DIR/$(basename "${BASH_SOURCE[0]}")"

_harness_sourced() {  # the files the entry point sources, in load order — THE ONE LIST
  local LC_ALL=C f
  for f in "$HARNESS_DIR"/lib/*.sh "$HARNESS_DIR"/cases/*.sh "$REAL_REPO_ROOT"/modules/*/test/cases/*.sh; do
    [ -f "$f" ] && printf '%s\n' "$f"
  done
  return 0
}

_harness_sources() {  # every file of the harness: the entry point, then what it sources
  printf '%s\n' "$HARNESS_ENTRY"
  _harness_sourced
}

_harness_probe_copy() {  # <dest> — the whole population, concatenated in load order
  local dest="$1" f
  : > "$dest" || return 1
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    cat "$f" >> "$dest" || return 1
  done <<HARNESS_SOURCES_EOF
$(_harness_sources)
HARNESS_SOURCES_EOF
}

# _harness_where — a filter: each stdin line that STARTS with a line number of the population copy
# has that number rewritten to scripts/test/<file>:<line>. Other lines pass through unchanged.
_harness_where() {
  local f len total=0 line n i prev names=() ends=()
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    len="$(wc -l < "$f" | tr -d ' ')"
    case "$f" in
      "$HARNESS_DIR"/*) names+=("scripts/test/${f#"$HARNESS_DIR"/}") ;;
      *) names+=("${f#"$REAL_REPO_ROOT"/}") ;;   # an add-on's case file
    esac
    total=$(( total + len )); ends+=("$total")
  done <<HARNESS_WHERE_EOF
$(_harness_sources)
HARNESS_WHERE_EOF
  while IFS= read -r line; do
    n="${line%%[!0-9]*}"
    [ -n "$n" ] || { printf '%s\n' "$line"; continue; }
    i=0; prev=0
    while [ "$i" -lt "${#ends[@]}" ] && [ "$n" -gt "${ends[$i]}" ]; do prev="${ends[$i]}"; i=$(( i + 1 )); done
    if [ "$i" -lt "${#ends[@]}" ]; then printf '%s:%s%s\n' "${names[$i]}" "$(( n - prev ))" "${line#"$n"}"
    else printf '%s\n' "$line"; fi
  done
}

# _harness_population_is_whole <probe copy> — the instrument check a census of this harness owes.
# Counted on the copy BEFORE any excision, so a case that cuts its own body out is still counted.
# Held to the case_* functions this shell defines, not to CASES: the case-list check holds the two
# equal before any case runs, and a run cut to fewer cases after that check still defines them all.
_harness_population_is_whole() {
  local n d
  n="$(grep -c '^case_[a-z_0-9]*() {' "$1" || true)"
  d="$(declare -F | grep -c '^declare -f case_' || true)"
  [ "${n:-0}" -eq "${d:-0}" ] \
    || cf "(population) the harness text this case read defines ${n:-0} case_*() function(s) and the shell running it defines ${d:-0}. Either _harness_sources no longer names every file the entry point loads (this census has shrunk to part of the harness and would stay green about the rest), or a case_*() is defined in a shape this count does not read — it reads 'name() {' at column 0 — or text that is not a definition matches it"
}

# THE LOADER, over the same list.
_harness_loaded=()
while IFS= read -r _hs; do
  [ -n "$_hs" ] && _harness_loaded+=("$_hs")
done <<HARNESS_SOURCED_EOF
$(_harness_sourced)
HARNESS_SOURCED_EOF
for _hs in ${_harness_loaded[@]+"${_harness_loaded[@]}"}; do
  # shellcheck source=/dev/null
  . "$_hs" || { echo "run.sh: REFUSING — could not load $_hs, which the harness sources; every case it defines would be missing from the run." >&2; exit 2; }
done
unset _hs _harness_loaded

# =============================================================================
# Runner
# =============================================================================
echo "kit self-test harness — sandboxed board-script cases"
echo "real repo: $REAL_REPO_ROOT"
echo "sandbox seams: prefix=$SB_PREFIX (kit neutral)  trunk=$SB_TRUNK (derived)  first role=$SB_ROLE (kit neutral)"
echo "consumer seam: ${CONSUMER_SCRIPT:-(unset — that family will SKIP)}"
echo
# Before the snapshot: it and case_isolation read `git status`, which must see the same ignore files both times.
# No global or system git config in reach for any case: a key the machine sets must not decide a result.
RUN_GIT_HOME="$(mktemp -d)" || { echo "run.sh: REFUSING — could not create an empty home for the run's git config." >&2; exit 2; }
machine_git_config_off "$RUN_GIT_HOME"
isolation_snapshot

# The run's own progress-record directory. Every refusal a fixture provokes is recorded
# here, so the project's real .progress-records/ is left as the run found it
# (case_isolation compares the two). A case that asserts where a script writes its
# record unsets or overrides it.
RUN_PROGRESS_SCRATCH="$(mktemp -d)" || { echo "run.sh: REFUSING — could not create a scratch directory for the run's progress records." >&2; exit 2; }
export KIT_PROGRESS_DIR="$RUN_PROGRESS_SCRATCH"
# The mover's test seam for the trunk gate it runs on a move to qa_complete/ that no finish-pr.sh landing vouches for
# (scripts/lib/qa-gate.sh kit_trunk_gate_check): ON by default, so the cases that need a card to move stay about their
# own subject. The cases that are about the gate unset both (landing.sh _mvg_run).
export MOVE_ISSUE_TEST_ALLOW_STUB=1 MOVE_ISSUE_GATE_CMD=true
trap 'teardown; rm -rf "$RUN_PROGRESS_SCRATCH" "$RUN_GIT_HOME"' EXIT

# ── THE CASE LIST. Explicit for ORDER, derived for COMPLETENESS. ─────────────
# The order cannot be generated: case_isolation must run last (it compares the real
# repo against the snapshot taken above), case_ship_state reads the real tree, and the
# check-board and release families build on cheaper cases having proven their
# primitives. Membership is compared below with the defined case_* functions, so a
# case missing from this list refuses the run rather than silently never running.
CASES=(
  case_move_issue
  case_move_issue_probe
  case_move_issue_warns_on_an_unlanded_blocker
  case_board_property_i_reads_lists_through_the_one_reader
  case_move_issue_declined_requires_a_reason
  case_move_issue_set_pr_on_a_minted_card
  case_move_issue_moves_a_decomposed_parent
  case_parent_advances_only_with_every_subtask
  case_move_to_done_needs_qa_complete_and_a_slice_is_named_by_its_full_id
  case_subtask_declined_closes_a_slice
  case_subtask_blocked_needs_a_note
  case_creator_prints_a_commit_line_the_hook_accepts
  case_main_checkout_fast_forward_note_names_its_cause
  case_register_commit_names_the_discard_of_the_checkouts_copy
  case_register_commit_refuses_a_register_line_citing_an_unlanded_answer
  case_register_commit_guard_reads_a_channel_without_its_slash_and_names_each_skip
  case_progress_record_alone_checks_the_declared_role_set
  case_subtask_qa_verdict_missing_table_refuses
  case_subtask_qa_verdict_fail_in_backticks_refuses
  case_subtask_qa_verdict_token_invalid_refuses
  case_subtask_refuses_a_gutted_qa_gate_library
  case_subtask_refuses_its_own_edited_call
  case_subtask_forks_missing_refuses
  case_subtask_ablation_missing_section_refuses
  case_subtask_qa_gate_well_formed_lands
  case_read_verdict_reads_the_trunk_and_writes_nothing
  case_read_verdict_names_the_deferred_landing
  case_subtask_no_branch_of_its_own_still_checks_table_and_forks
  case_subtask_qa_verdict_pointer_unresolved_refuses
  case_role_literals_are_declared
  case_a_role_added_by_a_layer_file_is_read_by_every_consumer_and_refused_again_when_it_goes
  case_the_movers_role_check_reads_the_trunks_layers_not_the_checkouts
  case_the_movers_role_refusal_says_the_trunk_was_not_read_when_the_sync_was_offline
  case_archive_refuses_a_role_only_the_checkout_declares_before_it_writes
  case_subtask_new_refuses_a_role_only_the_checkout_declares_before_it_writes
  case_subtask_move_refuses_a_role_only_the_checkout_declares_before_it_writes
  case_finish_pr_refuses_a_role_only_the_checkout_declares_before_it_merges
  case_register_commit_refuses_a_role_only_the_checkout_declares_before_it_commits
  case_register_commit_refusal_puts_back_a_modified_a_deleted_and_a_glob_named_path
  case_register_commit_that_carries_the_role_declaration_still_lands
  case_a_role_only_the_trunk_declares_is_refused_with_a_next_that_says_to_merge_the_trunk
  case_role_layer_files_with_crlf_lines_are_read
  case_an_unreadable_base_leaves_the_role_set_empty_whatever_the_layers_hold
  case_process_roles_ships_with_no_role_line
  case_check_board_runs_check_board_d_arms_and_cannot_be_ended_by_one
  case_a_deciding_check_board_d_arm_that_did_not_run_to_a_verdict_makes_the_verdict_dirty
  case_a_check_board_d_arm_with_a_bad_name_or_declaration_does_not_leave_the_verdict_clean
  case_session_start_keeps_a_check_board_d_arm_heading_past_the_budget
  case_qa_gate_reads_its_evidence_kinds_from_one_function_at_the_trunk
  case_marker_block_insert_is_idempotent_and_remove_restores_the_bytes
  case_marker_block_gitignore_block_goes_at_the_end_and_a_created_file_is_removed
  case_marker_block_remove_keeps_a_gitignore_that_existed_empty
  case_marker_block_a_refused_write_leaves_no_scratch_file
  case_marker_block_a_refused_write_takes_back_the_file_the_insert_created
  case_marker_block_insert_leaves_a_dangling_link_at_the_host_path_alone
  case_a_template_fragment_is_minted_only_when_enabled_and_is_byte_absent_when_not
  case_a_move_check_on_the_trunk_refuses_with_a_next_line_and_changes_nothing
  case_a_qa_cell_check_runs_from_the_trunk_and_reads_the_landed_revision
  case_a_pass_row_whose_cell_check_passed_is_not_the_observed_row
  case_a_row_of_another_kind_that_quotes_a_resolving_path_line_is_an_observed_row
  case_the_cell_check_rule_verify_line_fails_on_a_begun_table_with_no_observed_row_and_only_on_one
  case_a_cell_check_refusal_carries_the_reason_and_the_checks_next
  case_a_qa_complete_move_check_stops_finish_pr_before_the_squash
  case_a_done_move_check_stops_the_archive_sweep_before_it_writes
  case_module_enable_and_disable_are_inverse_and_idempotent
  case_module_disable_reports_and_keeps_an_edited_file
  case_module_enable_refuses_before_writing_and_names_the_next_step
  case_module_enable_refuses_a_point_whose_reader_is_missing_from_this_copy_of_the_kit
  case_module_enable_refuses_a_host_or_directory_in_another_case_and_a_role_the_base_set_carries
  case_the_kill_stand_ins_kill_only_the_marked_process_and_its_branch
  case_a_killed_enable_is_finished_by_enable_or_taken_back_by_disable
  case_module_enable_takes_back_what_it_placed_when_a_write_fails
  case_module_disable_checks_before_it_removes_and_keeps_a_role_layer_that_history_uses
  case_module_status_without_a_sha256_tool_says_it_cannot_judge
  case_module_status_with_no_name_ends_non_zero_on_a_refusal
  case_a_kill_leaves_no_stray_file_and_a_resume_records_the_bytes_it_writes
  case_module_enable_before_kit_init_refuses_a_module_whose_files_carry_blanks
  case_the_manifest_keys_for_fragments_move_checks_and_cell_checks_place_and_refuse
  case_module_enable_refuses_a_fragment_every_mint_would_refuse
  case_every_shipped_module_is_indexed_and_enables_and_disables_cleanly
  case_the_module_less_skip_reason_names_a_file_that_is_absent_and_the_shape_test_reads_a_manifest
  case_fixture_library_lists_follow_the_scripts_source_lines
  case_module_list_ends_with_a_refusal_made_inside_its_loop
  case_the_module_file_writer_refuses_a_linked_directory_above_its_destination
  case_module_enable_takes_only_what_it_wrote_and_blocks_are_per_slot
  case_module_gitignore_block_is_appended_to_gitignore_and_taken_back
  case_kit_init_with_enables_a_module_inside_the_initialization_commit
  case_kit_init_with_refuses_before_it_writes_and_names_what_stops_it
  case_kit_upgrade_carries_an_enabled_modules_new_version_and_keeps_the_record_true
  case_kit_upgrade_with_nothing_new_for_an_enabled_module_changes_nothing
  case_kit_upgrade_at_an_unchanged_kit_version_carries_an_enabled_modules_record
  case_a_record_only_kit_upgrade_moves_the_record_says_so_and_stages_nothing
  case_a_record_only_kit_upgrade_looks_at_a_blocks_own_lines_in_its_host
  case_a_failed_module_disable_keeps_every_row_until_the_disable_finishes
  case_module_enable_and_status_after_a_failed_disable_name_the_way_on
  case_the_missing_things_line_counts_only_a_removal_not_committed
  case_module_enable_does_not_say_nothing_to_do_over_a_module_with_a_missing_block
  case_module_disable_says_so_when_the_record_cannot_be_written
  case_module_enable_keeps_the_reason_a_placement_failed_and_ignores_an_exported_note
  case_the_commit_hint_of_a_disable_run_again_stages_what_the_first_run_removed
  case_a_disable_names_a_gone_blocks_host_only_when_the_block_changed
  case_an_upgrade_over_a_half_disabled_module_reads_removed_files_as_removed
  case_a_killed_module_write_is_rerun_as_the_full_path_and_a_record_only_failure_undoes_nothing
  case_kit_upgrade_records_each_of_two_enabled_modules_at_its_own_version
  case_the_upgrades_module_duties_are_listed_once
  case_a_killed_kit_upgrade_is_finished_by_running_it_again
  case_a_killed_kit_upgrade_over_modules_sharing_a_block_host_is_finished_by_running_it_again
  case_a_killed_kit_upgrade_in_a_crlf_checkout_is_finished_by_running_it_again
  case_kit_upgrade_refuses_before_it_writes_when_an_enabled_module_cannot_be_judged
  case_kit_upgrade_refuses_a_fragment_every_mint_would_refuse
  case_kit_upgrade_names_what_it_cannot_carry_for_an_enabled_module
  case_a_real_kit_upgrade_with_a_module_enabled_runs_to_finish
  case_module_enable_refuses_a_missing_required_command_and_warns_of_an_optional_one
  case_a_requirement_check_is_bounded_and_the_kit_never_runs_a_modules_setup_script
  case_status_reports_a_requirement_that_stopped_holding
  case_the_catalogue_lists_a_disabled_module_with_what_it_needs
  case_a_requires_line_that_does_not_read_refuses_the_manifest
  case_kit_init_with_refuses_a_module_whose_required_command_is_missing
  case_every_shipped_module_has_setup_steps_and_a_catalogue_row_that_agrees_with_its_manifest
  case_the_files_an_agent_reads_first_name_the_module_catalogue
  case_asking_runs_no_check_gives_a_check_no_input_and_changes_no_byte
  case_status_reports_every_enabled_module_and_exits_0_when_one_manifest_cannot_be_read
  case_progress_record_is_one_shape_and_optional
  case_progress_record_one_place_across_worktrees
  case_refusal_leaves_one_countable_record
  case_kit_upgrade_merges_by_the_shipped_manifest
  case_kit_upgrade_stamps_only_when_the_checklist_is_done
  case_kit_upgrade_refuses_with_a_record
  case_kit_upgrade_reads_a_between_release_version
  case_kit_upgrade_stages_nothing_live
  case_check_board_upgrade_line_names_the_duty_and_its_source
  case_kit_upgrade_from_the_built_kit_is_a_no_op
  case_member_removed_reads_the_manifest_disposition
  case_kit_upgrade_no_op_skips_only_a_removed_optional_member
  case_kit_upgrade_blocks_the_stub_over_a_graduated_agents_md
  case_kit_upgrade_still_replaces_an_ungraduated_stub
  case_kit_upgrade_writes_no_file_through_a_symbolic_link
  case_kit_upgrade_refuses_a_staging_directory_that_is_a_symbolic_link
  case_kit_upgrade_removed_upstream_reflects_a_local_edit
  case_kit_upgrade_checks_open_cards_against_the_new_kit
  case_kit_upgrade_judges_only_a_qa_verdict_that_is_begun
  case_kit_upgrade_names_a_branch_that_predates_the_upgrade
  case_kit_upgrade_finish_archives_the_marked_checklist
  case_two_same_version_upgrades_with_real_work_archive_under_different_names
  case_an_arrived_record_an_older_kit_left_is_discarded
  case_the_upgrade_fixture_carries_the_libraries_the_script_sources_unconditionally_at_start
  case_kit_upgrade_finish_runs_verify_commands
  case_kit_upgrade_finish_judges_with_the_new_kits_files
  case_kit_upgrade_finish_leaves_no_scratch_directory_after_a_refusal_or_a_signal
  case_kit_upgrade_reads_the_release_history_for_skipped_releases
  case_kit_upgrade_pointers_name_the_file_that_holds_the_entry
  case_a_killed_core_upgrade_rerun_writes_the_checklist_an_uninterrupted_run_writes
  case_finish_runs_the_verify_lines_of_an_enabled_modules_release_notes
  case_finish_skips_the_verify_lines_of_a_module_disabled_since_the_upgrade
  case_upgrade_seat_lands_on_the_trunk_with_code_globs_declared
  case_upgrade_seat_brief_names_the_trunk_route
  case_check_board_skips_the_committed_staging_directory
  case_ask_help_answers_first
  case_ask_refuses_with_no_principal
  case_ask_principal_field_reads_either_form
  case_ask_principal_placeholder_forms_read_as_blank
  case_ask_refuses_when_asker_is_principal
  case_ask_principal_phrase_is_normalised
  case_ask_channel_stays_inside_the_repository
  case_ask_same_second_asks_file_one_question_each
  case_ask_default_reaches_the_register_byte_for_byte
  case_ask_channel_through_a_symlink_out_of_the_repository_is_refused
  case_ask_writes_one_file_and_returns
  case_ask_never_overwrites_a_standing_ruling
  case_ask_standing_note_names_no_wrong_direction
  case_ask_reads_the_withdrawn_token_as_the_format_shows_it
  case_ask_without_decision_names_the_file_as_the_record
  case_ask_card_option_records_the_parked_card
  case_ask_question_file_names_who_lands_the_answer
  case_answered_question_reconcile_is_named_where_it_is_read
  case_unattended_profile_denies_the_tool
  case_orchestrate_has_an_unattended_branch_where_it_is_read
  case_run_report_template_has_a_no_pack_banner_and_runners_name_it
  case_stop_ask_hook_classifies_turn_endings
  case_agent_record_hook_attributes_created_commits
  case_finish_pr_refuses_a_verdict_by_the_code_agent
  case_subtask_move_refuses_a_verdict_by_the_code_agent
  case_finish_pr_happy
  case_finish_pr_crash_under_the_lock_is_not_success
  case_exit_trap_keeps_the_status_the_script_exits_with
  case_finish_pr_post_merge_names_its_ref
  case_finish_pr_post_merge_reads_the_landed_trunk
  case_finish_pr_post_merge_moves_the_gate_checkout
  case_finish_pr_post_merge_prepares_the_fresh_worktree
  case_finish_pr_post_merge_names_the_dirty_paths
  case_finish_pr_premerge_gate_reads_the_tree_that_lands
  case_finish_pr_refusals_name_a_route_out
  case_a_deleted_board_worktree_is_recreated_and_the_diverged_warning_names_the_merge
  case_a_live_pid_leftover_board_lock_is_reaped_or_names_the_way_out
  case_finish_pr_a_stubbed_gate_says_stub_not_pass
  case_finish_pr_second_worktree
  case_finish_pr_remote_delete_refused
  case_finish_pr_remote_delete_resurrected
  case_finish_pr_recovery_step_three_finishes_either_half
  case_finish_pr_premerge_red
  case_finish_pr_premerge_names_an_unrunnable_gate
  case_finish_pr_premerge_names_a_refused_gate
  case_finish_pr_refuses_a_branch_that_moved_during_the_gate
  case_finish_pr_lands_the_branch_not_a_tag_of_its_name
  case_finish_pr_checks_read_the_branch_not_a_tag_of_its_name
  case_finish_pr_forks_check_reads_the_branch_not_a_tag_of_its_name
  case_finish_pr_board_property_check_reads_the_branch_not_a_tag_of_its_name
  case_finish_pr_empty_merge
  case_finish_pr_gate_absent_says_write_one
  case_finish_pr_gate_hardening
  case_finish_pr_forks_missing_or_malformed_refuses
  case_finish_pr_forks_unresolved_id_refuses
  case_finish_pr_forks_contradicted_by_the_branch_refuses
  case_move_issue_dev_complete_runs_the_forks_check
  case_script_wordings_blocked_by_help_and_stacked_routing
  case_move_issue_forks_check_attributes_the_trunk_register
  case_forks_check_unattributed_exits_and_window
  case_finish_pr_forks_correct_field_lands
  case_card_branch_resolves_through_one_function
  case_a_provenance_that_spells_the_cards_id_with_other_zeros_attributes_the_entry
  case_card_field_is_read_by_one_function
  case_finish_pr_forks_derives_a_relocated_register
  case_finish_pr_forks_ac_changed_after_todo_uncited_refuses
  case_finish_pr_forks_ac_drift_citation_binds_to_the_bullet
  case_finish_pr_forks_ac_continuation_line_is_part_of_the_bullet
  case_finish_pr_forks_ac_block_follows_the_list_item_extent
  case_a_refactor_cards_behaviors_preserved_is_read_as_its_acceptance_criteria
  case_forks_check_exempts_a_citation_on_an_unchanged_ac_bullet
  case_forks_check_skips_a_citation_of_a_live_ruling_in_activity_and_out_of_scope
  case_forks_check_live_citation_exemption_has_edges
  case_forks_a_ruling_added_on_the_trunk_after_the_cut_is_live_a_changed_ac_citing_one_is_a_fork_with_its_exit_named
  case_finish_pr_forks_ac_drift_unrunnable_with_no_todo_history
  case_move_issue_qa_complete_runs_the_ac_drift_check
  case_the_ac_population_is_every_checklist_line_and_a_removed_ac_needs_a_ruling
  case_a_numbered_ac_list_is_compared_item_by_item
  case_the_acs_the_kit_teaches_are_lines_the_ac_reader_accepts
  case_stray_todo_file_is_not_the_cards_departure
  case_finish_pr_forks_ac_drift_ignores_a_similar_earlier_card
  case_finish_pr_refuses_a_branch_that_breaks_frontmatter_ids
  case_finish_pr_refuses_a_branch_that_breaks_blocks_symmetry
  case_finish_pr_refuses_a_branch_that_breaks_a_register_citation
  case_register_citations_read_each_registers_own_id_shape
  case_reverse_coverage_reads_each_registers_own_id_shape
  case_finish_pr_refuses_a_branch_that_breaks_corpus_coverage
  case_finish_pr_refuses_a_branch_that_breaks_register_shape
  case_register_shape_reads_a_blank_separated_why_as_one_paragraph
  case_finish_pr_board_property_check_refuses_without_the_trunks_declarations
  case_board_property_loader_reads_the_status_folder_set_from_the_trunks_declaration
  case_finish_pr_board_property_check_says_so_when_the_merge_conflicts
  case_board_property_check_refuses_an_arm_that_did_not_answer
  case_check_board_does_not_read_clean_over_a_check_that_did_not_run
  case_check_board_reads_a_card_that_export_ignore_hides
  case_verify_quick_with_no_gate_selected_refuses
  case_qa_verdict_shadow_check_fail_token_refuses
  case_a_half_loaded_dependency_library_is_not_a_clean_answer
  case_check_board_arm_keeps_the_callers_locale
  case_board_property_refusal_names_the_file_and_the_side
  case_landing_refuses_a_card_read_that_failed_in_the_board_property_check
  case_post_merge_verify_exit_two_reads_unrunnable
  case_verdict_section_and_lived_probe_read_a_byte_wise
  case_check_board_says_did_not_run_when_mktemp_fails
  case_check_board_other_arms_say_did_not_run_when_their_reader_failed
  case_a_register_read_that_failed_says_did_not_run
  case_check_board_scripts_against_the_manifest
  case_check_board_arm_v_edges
  case_a_reader_cut_off_by_its_consumer_is_not_recorded_as_failed
  case_a_bad_declared_id_shape_names_registers_not_the_file
  case_a_forks_register_read_that_failed_refuses_as_unreadable
  case_set_models_writes_an_id_as_given_or_refuses_it_and_pins_only_the_frontmatter
  case_archive_preview_does_not_demand_a_role_tag
  case_mover_template_warning_skips_the_qa_verdict_section_and_cuts_long_lines
  case_mover_template_warning_on_a_minted_card_skips_qa_verdict_and_ablation
  case_mover_template_warning_ignores_the_card_head_and_the_activity_example
  case_notify_refuses_the_watchdog_as_a_backend
  case_hygiene_instruments_refuse_a_missing_root_and_an_absurd_parameter
  case_staleness_greps_read_a_claim_only_where_it_is_said
  case_verify_refuses_a_gate_with_a_blank_command
  case_new_prd_ignores_a_file_that_carries_no_number
  case_brainstorm_stop_server_does_not_delete_through_a_dotdot_path
  case_check_board_reads_a_lower_case_id_and_a_quoted_path
  case_check_board_reads_a_table_row_with_an_escaped_pipe_in_a_cell
  case_a_grep_failure_is_blamed_on_the_shape_only_when_the_shape_is_bad
  case_a_forks_refusal_leaves_no_scratch_file_and_names_the_revision_path
  case_a_register_git_cannot_fetch_is_a_failed_read_not_an_empty_register
  case_a_failed_trunk_tip_register_read_refuses_the_landing
  case_a_failed_register_diff_refuses_the_landing_it_used_to_let_through
  case_make_sandbox_leaves_the_callers_loop_variable_and_working_directory_alone
  case_subtask_move_refuses_a_slice_branch_that_breaks_a_register_citation
  case_board_property_report_and_refusal_share_one_implementation
  case_finish_pr_qa_verdict_missing_table_refuses
  case_finish_pr_qa_verdict_evidence_missing_refuses
  case_finish_pr_qa_verdict_fail_row_on_pass_refuses
  case_finish_pr_qa_verdict_ac_mismatch_refuses
  case_finish_pr_qa_verdict_a_fenced_example_bullet_is_not_an_ac
  case_qa_gate_fence_rule_shapes
  case_qa_gate_ac_bullet_block_is_the_list_item
  case_finish_pr_qa_verdict_fence_in_an_ac_item
  case_pre_commit_refuses_a_hand_move_with_an_unclosed_fence
  case_finish_pr_qa_verdict_shadow_check_required
  case_finish_pr_qa_verdict_shipped_shadow_row_refuses_untouched
  case_finish_pr_qa_verdict_well_formed_lands
  case_pre_commit_judges_a_hand_move_into_qa_complete
  case_move_to_qa_complete_without_a_landing_runs_the_gate_on_the_trunk_tip
  case_finish_pr_qa_verdict_pointer_unresolved_refuses
  case_a_pointer_to_the_last_line_of_a_file_with_no_final_newline_resolves
  case_finish_pr_qa_verdict_quote_checks_refuse
  case_finish_pr_qa_verdict_unquoted_kinds_only_refuses
  case_finish_pr_qa_verdict_placeholder_forms_refuse
  case_finish_pr_qa_verdict_ac_separator_forms_refuse
  case_finish_pr_qa_verdict_fail_token_formatting_refuses
  case_finish_pr_qa_verdict_token_invalid_refuses
  case_finish_pr_qa_verdict_escaped_pipe_is_one_cell
  case_finish_pr_qa_verdict_pointers_are_checked_one_by_one
  case_finish_pr_qa_verdict_one_row_per_ac_and_quote_floor
  case_finish_pr_qa_verdict_quote_of_a_backticked_line
  case_finish_pr_qa_verdict_prose_quotes_are_not_read
  case_finish_pr_qa_verdict_quote_with_an_inner_double_quote
  case_move_issue_qa_complete_runs_the_verdict_check
  case_finish_pr_qa_verdict_artifact_kind_reads_the_trunk
  case_qa_evidence_kind_sentences_cite_the_declaration
  case_finish_pr_qa_verdict_artifact_cell_refusal_names_the_token
  case_finish_pr_qa_verdict_test_named_in_the_pointer
  case_finish_pr_qa_verdict_prose_colon_quote_is_not_a_test_name
  case_finish_pr_qa_verdict_directory_is_not_a_pointer
  case_finish_pr_qa_verdict_self_pointer_refuses
  case_qa_verdict_self_pointer_refuses_at_the_move_and_the_reader
  case_release_notes_self_pointer_verify_judges_what_the_gate_judges
  case_qa_gate_self_pointer_spellings
  case_qa_landing_activity_names_the_revision_read
  case_landing_note_always_carries_the_revision_clause
  case_qa_gate_verdict_set_is_the_ratified_set
  case_finish_pr_ablation_undeclared_test_globs_does_not_run
  case_finish_pr_ablation_declared_empty_test_globs_says_so
  case_finish_pr_ablation_missing_section_refuses
  case_finish_pr_ablation_branch_cannot_undeclare_test_globs
  case_finish_pr_ablation_malformed_section_refuses
  case_finish_pr_ablation_no_test_path_touched_lands_without_section
  case_finish_pr_ablation_well_formed_lands
  case_finish_pr_ablation_rename_out_of_globs_refuses
  case_finish_pr_worktree_through_a_symlink
  case_finish_pr_relative_worktree
  case_finish_pr_runs_only_the_trunks_copy
  case_lander_refusal_drop_route_clears_a_staged_edit
  case_finish_pr_control_fail_row_refuses_on_an_unchanged_tool
  case_finish_pr_refuses_a_library_gutted_on_the_branch
  case_finish_pr_refuses_a_library_gutted_uncommitted
  case_finish_pr_refuses_when_the_refusal_helper_is_gutted_too
  case_finish_pr_lands_a_library_change_through_the_trunks_copy
  case_move_issue_refuses_its_own_edited_call
  case_finish_pr_refuses_when_a_library_redefines_exit
  case_move_issue_refuses_when_a_library_redefines_exit
  case_the_tools_hold_a_copy_of_scripts_outside_the_repository
  case_the_tools_leave_the_board_worktree_alone_when_there_is_no_trunk_ref
  case_a_library_cannot_defeat_the_no_trunk_ref_refusal
  case_the_tools_refuse_when_the_local_trunk_is_deleted_too
  case_the_mover_refuses_a_deleted_progress_record_library
  case_finish_pr_recovery_line_works_from_a_dirty_main_checkout
  case_the_held_list_names_every_file_the_landing_and_slice_tools_source
  case_finish_pr_gate_revision
  case_finish_pr_trunk_gate_judges_the_branch
  case_finish_pr_empty_gate_table_names_the_route
  case_finish_pr_stacked_branch_unlanded_base_refuses
  case_finish_pr_stacked_branch_squashed_base_refuses
  case_finish_pr_stacked_branch_landed_base_ref_kept_refuses_as_squash_landed
  case_archive_apply
  case_archive_hedged_flags_never_mutate
  case_one_member_role_tag_refuses_before_mutating
  case_archive_index_carries_the_date
  case_archive_index_refuses_malformed
  case_runner_schema_required_defines
  case_runner_schemas_agree
  case_runner_outcome_vocabulary_agrees
  case_runner_twin_code_is_identical
  case_runner_goldenpaths_empty_skips
  case_minted_card_is_unmarked
  case_shipped_runners_parse
  case_skills_carry_no_foreign_namespace
  case_skills_name_no_forge_unconditionally
  case_project_md_one_row_per_contract_sheet
  case_upstream_name_only_where_kept
  case_dev_index_names_its_subdirs
  case_kit_init_markers_intact
  case_kit_init_commits_under_the_pre_role_hat
  case_kit_init_disposition_markers_intact
  case_kit_init_prefix_stamp_keeps_the_prd_template_slot_line
  case_kit_init_prefix_stamp_keeps_shipped_file_names
  case_archive_requires_the_retired_store
  case_archive_missing_index_lists_the_store
  case_archive_refuses_a_name_already_retired
  case_archive_feature_branch_clean
  case_config_seam_refusal
  case_next_id
  case_next_id_outside_a_repository_reports_once
  case_a_restored_slice_card_is_not_a_duplicate_of_its_parent
  case_next_id_reads_the_trunk
  case_creation_id_check_reads_the_trunk
  case_commit_msg
  case_commit_msg_attribution_family
  case_commit_msg_reads_trailers_through_the_one_reader
  case_prepare_commit_msg_holds_a_replay
  case_prepare_commit_msg_edges
  case_prepare_commit_msg_compares_raw_messages
  case_check_board_arm_e_reports_an_empty_subject
  case_pre_commit_undeclared_code_globs_is_a_noop
  case_pre_commit_refuses_metadata_off_trunk
  case_pre_commit_judges_an_amend_on_the_commit_being_made
  case_pre_commit_reads_code_globs_through_the_shared_reader
  case_pre_commit_allows_metadata_on_trunk
  case_pre_commit_allows_code_on_a_branch
  case_pre_commit_allows_a_branchs_own_dev_evidence
  case_commit_msg_warns_on_a_role_tag_that_differs_from_the_hat
  case_pre_commit_refuses_a_commit_with_no_hat
  case_pre_commit_refuses_a_staged_hat_file
  case_board_scripts_commit_with_no_hat_file
  case_register_commit_lands_from_a_linked_worktree
  case_register_commit_refuses_a_second_copy_of_a_card
  case_register_commit_refusal_leaves_the_kanban_worktree_clean
  case_register_commit_tags_the_subject_once
  case_register_commit_refuses_a_trunk_its_remote_lacks
  case_every_lander_refuses_a_trunk_its_remote_lacks_and_finalize_never_rewinds_it
  case_push_failure
  case_unpushed_commit_refusal_names_each_commit_and_does_not_call_them_an_ops
  case_attached_branch_refusal_names_each_commit_and_does_not_default_to_publishing
  case_board_worktree_built_from_local_trunk_work_names_how_to_recognise_it
  case_dirty_and_no_remote_refusals_ask_first_and_name_authors
  case_push_retry_unreachable_remote_names_the_unlanded_commits
  case_a_board_op_whose_output_pipe_closes_still_publishes_its_move
  case_trunk_fallback_warns
  case_bootstrap_failure_next_names_the_trunk_not_set_head_a
  case_archive_progress_sections
  case_rotation_day_uses_the_board_clock
  case_archive_progress_ordinal_knife
  case_archive_progress_honest_noop
  case_archive_progress_dry_run_writes_nothing
  case_archive_progress_apply_does_not_say_would_write
  case_settings_example_glosses_only_real_placeholders
  case_runner_key_guards_admit_every_field_they_read
  case_downtime_queue_claim_drift
  case_check_board_arm_j_reads_the_named_source
  case_check_board_arm_j_finding_is_not_folded
  case_workflow_briefs_compose_from_a_sparse_payload
  case_runner_refuses_a_prose_payload_by_name
  case_runner_no_verdict_is_not_a_failure
  case_runner_absent_reply_is_named_not_judged
  case_runner_throwing_leg_is_named_not_dropped
  case_runner_precondition_failure_has_a_reply
  case_runner_returns_leg_notes_on_every_outcome
  case_leg_report_contract_is_in_every_schema
  case_runner_promotes_only_observed_verdicts
  case_runner_qa_leg_lands_only_on_a_recorded_signoff
  case_runner_typed_leg_keeps_its_frontmatter_pin
  case_wave_brief_matches_the_legs_checkout
  case_archive_progress_before_must_be_a_calendar_date
  case_archive_progress_index
  case_verify_frame
  case_guard_floor_unenrolled_from_shipped_empty_set
  case_guard_floor_enumerator_mistyped
  case_guard_floor_enumerator_succeeds_empty
  case_guard_floor_unseen_declared_guard
  case_guard_floor_reconciles_and_says_so
  case_guard_floor_wholly_empty_shipped_state
  case_verify_all_core_guard_floor_is_reported_inert
  case_verdict_enum_projection
  case_verify_unrunnable_vs_fail
  case_verify_exit_status_separates_the_reds
  case_check_board_id_clean
  case_check_board_without_its_status_folder_library_names_the_control
  case_check_board_id_duplicate
  case_check_board_id_mismatch
  case_check_board_frontmatter_offset
  case_check_board_registers
  case_check_board_register_absent
  case_check_board_citations
  case_check_board_membership_survives_an_early_close
  case_check_board_concurrent_runs_report_no_false_dangling
  case_check_board_citation_population_widened
  case_check_board_citation_forms_and_population
  case_check_board_corpus_forward_reference
  case_check_board_corpus_seed_step_after_graduation
  case_check_board_register_shape
  case_check_board_reverse_coverage
  case_check_board_model_pins_arm
  case_check_board_model_pins_arm_names_blank_role_doc_tables
  case_check_board_declared_none_answers_one_member_one_glob_one_row
  case_check_board_report_prints_findings_first_and_folds_clean_arms
  case_check_board_fold_keeps_an_arm_that_signals_without_a_warning
  case_check_board_fold_keeps_the_graduation_verdict_and_the_hooks_line
  case_check_board_arm_a_judges_past_a_note_only_entry_and_counts_the_unjudgeable
  case_check_board_answered_question_arm
  case_a_line_in_a_questions_text_is_no_answer
  case_check_board_reports_what_only_this_checkout_holds
  case_check_board_answered_question_cited_before_the_answer
  case_check_board_answered_question_discharged_in_place
  case_set_models_second_call_moves_the_ladder_row
  case_check_board_arrow_beats_mention
  case_check_board_declined_is_judged_and_counted
  case_check_board_reads_the_configured_archive_threshold
  case_setup_warns_on_a_later_added_column
  case_setup_reads_the_archived_heading_exactly
  case_setup_does_not_say_complete_before_it_refuses
  case_log_heading_is_one_bounded_declaration
  case_check_board_reads_the_ref
  case_check_board_arm_e_scopes_to_the_rules_lifetime
  case_check_board_arm_e_merge_commit_quote_boundary
  case_check_board_arm_e_counts_exempt_apart
  case_check_board_arm_e_reads_every_commit_since_the_epoch
  case_drift_ack_clears_a_stray_commit_and_lists_it
  case_drift_ack_refuses_what_it_cannot_record
  case_drift_ack_clears_a_generated_trailer_commit
  case_drift_ack_record_hand_edit_is_a_finding
  case_check_board_arm_e_exempts_revert_and_fixup_only_when_the_diff_matches
  case_check_board_register_ruling_changes_need_a_stamp
  case_check_board_arm_q_ruling_history_says_did_not_run_when_git_cannot_read_a_copy
  case_check_board_cross_cutting_marker_edit_is_not_a_ruling_change
  case_check_board_ruling_warning_names_the_bold_stamp_and_the_route
  case_register_format_text_states_the_bold_stamp
  case_check_board_a_later_stamp_leaves_the_earlier_warning_in_place
  case_prd_coverage_names_a_card_with_neither
  case_check_board_fill_arm_flags_a_test_glob_that_matches_no_file
  case_check_board_progress_trails_the_last_code_commit
  case_check_board_reports_a_remote_branch_left_by_a_landed_card
  case_check_board_reports_a_worktree_left_by_a_landed_card
  case_check_board_fill_arm_reports_test_globs_missing_the_kits_own_tests
  case_check_board_shallow_clone_does_not_narrow
  case_check_board_trailer_scan_shares_the_epoch
  case_check_board_arm_h_reads_the_hook_family
  case_check_board_dependency_symmetry
  case_kwt_dirty_guard_reports_widely_refuses_narrowly
  case_kwt_file_mtime_is_one_epoch_number
  case_check_board_main_checkout_unpushed
  case_check_board_from_a_worktree
  case_check_board_graduation
  case_check_board_graduation_enabled_without_receipt
  case_check_board_graduation_not_run_direction
  case_check_board_graduation_reads_the_trunk
  case_check_board_graduation_requires_the_day_one_work
  case_check_board_prd_surface_follows_the_prd_prefix
  case_seed_done_list_names_the_prd_and_the_model_rows
  case_check_board_replace_population_is_derived
  case_check_board_graduation_delete_if_unused
  case_release_refactor_routes_are_delete_if_unused
  case_prd_coverage_counts_only
  case_kit_feedback_line_is_reported_not_refused
  case_check_board_arm_n_accepts_kit_finding
  case_check_board_reports_an_open_upgrade
  case_check_board_names_a_detached_head
  case_check_board_fill_arm_reads_blanks_not_usage
  case_check_board_graduation_verdict_is_not_wired
  case_check_board_graduation_refuses_complete_over_nothing_measured
  case_check_board_graduation_non_markdown_fill_members
  case_check_board_graduation_reports_hooks_off
  case_check_board_graduation_reads_the_hooks_path_back
  case_card_title_templates_quote_and_the_reader_strips
  case_archive_index_row_carries_the_bare_title
  case_check_board_unquoted_title_arm
  case_check_board_unquoted_title_arm_indicator_set
  case_subtask_new_quotes_a_colon_title
  case_day_one_homes_and_role_exception_wordings
  case_session_start_hook_output_stays_within_the_delivery_budget
  case_kit_init_survives_the_documented_first_commit
  case_kit_init_refuses_an_uncommitted_kit
  case_kit_init_still_fails_on_a_real_finding
  case_hat_file_lives_outside_the_harness_directory
  case_kit_init_happy
  case_kit_init_repairs_hook_mode
  case_kit_init_roles_leave_no_seam
  case_kit_init_roles_refuses_what_it_cannot_stamp
  case_kit_init_stamps_any_legal_trunk
  case_kit_init_trunk_stamp_spares_main_as_a_place
  case_kit_init_stamps_project_md
  case_kit_init_signs_with_the_pre_role_hat
  case_kit_init_generated_runner_speaks_the_frame
  case_help_advertises_exactly_what_the_role_arm_accepts
  case_role_enforcement_derives_and_names_its_fallback
  case_lived_probe_has_one_authoring_site
  case_kit_init_refuses_lived_board
  case_kit_init_project_name_refusal
  case_kit_init_directory_name_is_validated
  case_kit_init_refuses_progress_md_without_log_heading
  case_kit_init_next_line_repeats_only_the_arguments_given
  case_kit_init_next_line_names_the_prd_before_the_first_issue
  case_kit_init_refuses_archive_md_without_archived_heading
  case_kit_init_gate_fill
  case_kit_init_gate_and_remote_refusals
  case_kit_init_refuses_a_gate_command_with_shell_syntax
  case_kit_init_refuses_a_kit_inside_a_repo_subdirectory
  case_kit_init_accepts_a_host_path_remote
  case_kit_init_confirms_the_trunk_against_the_remote_head
  case_setup_refuses_to_seed_an_env_git_would_track
  case_verify_refuses_a_gate_with_shell_syntax
  case_kit_init_enable_hooks_makes_the_copy_and_the_default_does_not
  case_kit_init_text_matches_what_it_does
  case_the_hooks_act_is_worded_the_same_wherever_the_kit_names_it
  case_option_parsing_hygiene
  case_usage_request_succeeds_in_any_position
  case_creation_slug_shape_is_one_rule
  case_new_prd_failure_leaves_nothing
  case_creators_build_beside_and_publish_with_the_umask
  case_subtask_builds_beside_and_publishes_whole
  case_subtask_parent_is_an_open_issue
  case_creation_scripts_substitute_hostile_values
  case_creation_link_options_are_shape_checked
  case_kit_init_roles_help_names_the_layer_files_as_the_other_route
  case_next_steps_and_help_name_what_runs
  case_first_mile
  case_release_happy
  case_usage_renderer_has_one_authoring_site
  case_help_does_not_print_the_disposition_marker
  case_help_skips_a_wrapped_disposition_marker
  case_notify_lists_only_adapters
  case_notify_message_flag_carries_a_leading_dash
  case_notify_help_is_the_header_and_the_hook_answers_without_stdin
  case_telegram_chatid_names_a_missing_jq
  case_creator_usage_prints_one_form_on_every_path
  case_a_required_option_left_out_exits_2
  case_move_issue_without_role_prints_one_usage_line
  case_usage_text_states_what_scope_and_approve_shipped_do
  case_no_shipped_file_hard_codes_the_grep_path
  case_cited_case_names_exist
  case_contract_rule_id_tables_match_the_ids_raised
  case_help_window_ends_where_its_rule_says
  case_project_credential_blank_is_countable
  case_minted_card_is_drift_clean
  case_minted_card_prompts_for_notes
  case_minted_card_carries_what_the_mint_knew
  case_minted_card_claims_only_what_it_was_given
  case_minted_prd_free_card_names_no_prd
  case_leaf_workers_carry_the_common_sections
  case_provisioning_ceiling_keeps_the_seat_rule
  case_agent_model_pins_match_their_declaration
  case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused
  case_model_pins_vs_own_ladder
  case_model_ladder_cell_reads_an_escaped_pipe_inside_its_cell
  case_set_models_class_rewrites_pin_and_ladder_only
  case_set_models_all_rewrites_runners_too
  case_set_models_unknown_class_refuses
  case_set_models_all_skips_a_removed_role_and_writes_nothing_on_refusal
  case_set_models_removed_role_ladder_row_goes_only_while_blank
  case_set_models_and_kit_upgrade_help_name_the_surplus_argument_exit
  case_set_models_list_changes_nothing
  case_model_seam_fixtures_ignore_live_model_state
  case_move_issue_leaves_a_dirty_checkout_alone
  case_doctrine_states_no_rule_count
  case_cli_shape_across_the_shipped_set
  case_usage_request_is_answered_before_any_argument
  case_release_gate_c_skip_shape
  case_release_notes_section_is_more_than_a_heading
  case_release_behind_the_remote
  case_release_honours_the_one_remote_name
  case_release_commits_under_its_own_hat
  case_release_guards
  case_release_preflight_gates
  case_release_board_gate_reads_the_whole_report
  case_release_gate_d_relays_acknowledged_drift
  case_release_stub_marker
  case_release_doc_arms
  case_release_ship_manifest_is_driven_against_the_bump
  case_release_all_gates_green_follows_the_last_gate
  case_release_publish
  case_release_publish_recovery
  case_release_publish_only_dry_run_predicts_the_run
  case_release_local_only_recovery
  case_release_a_closed_output_pipe_does_not_stop_the_cut
  case_release_a_signalled_cut_stops
  case_release_bash_n
  case_release_spaced_path
  case_consumer_updater
  case_install_skills_writes_nothing_without_a_pack
  case_setup_consumer_prints_no_unfilled_blank
  case_updater_help_states_the_check_cost_and_points_to_the_hook_page
  case_find_polluter_runs_each_path_whole
  case_find_polluter_refuses_an_unrunnable_test_command
  case_brainstorm_stop_server_leaves_no_server_info
  case_brainstorm_foreground_start_records_the_servers_pid
  case_brainstorm_stop_server_reads_a_zombie_server_as_stopped
  case_brainstorm_server_reads_a_zombie_owner_as_exited
  case_brainstorm_server_gates_its_websocket_on_a_token_and_an_origin
  case_hygiene_instruments_declare_blind_spots
  case_reachability_self_test_fails_when_edge_d_is_ablated
  case_release_history_action_required_entries_are_read
  case_cold_signal_reads_non_ascii_paths
  case_agent_prose_carries_its_riders
  case_partial_prefix_derivation_says_so
  case_travelling_scripts_have_a_sheet
  case_release_hook_rejection_leaves_no_bump
  case_template_links_resolve_from_their_destination
  case_missing_option_value_refuses
  case_shipped_scripts_stay_on_the_floor
  case_gates_command_field_is_excluded_from_the_floor
  case_every_refusal_names_its_next_action
  case_every_nonzero_exit_is_classified
  case_every_library_return_is_classified
  case_card_reads_go_through_the_two_libraries
  case_help_never_opens_with_the_class_marker
  case_role_examples_carry_their_label
  case_role_set_read_is_one_expression
  case_every_arm_file_seam_is_declared_in_the_contract
  case_advisory_headers_carry_the_machine_token
  case_minting_cases_probe_for_the_template
  case_frontmatter_scan_cap_is_enforced
  case_trunk_chain_announces_every_fallback
  case_trunk_cases_reach_step_3_under_a_global_default_branch
  case_probe_victim_selection_survives_pipefail
  case_shipped_membership_tests_do_not_pipe_a_list
  case_release_unmutated_names_the_cut
  case_landing_prologue_is_complete
  case_finish_pr_card_edited_on_the_branch_names_the_route
  case_finish_pr_help_names_post_merge_prep
  case_publish_after_a_board_op_commits_no_gitlink
  case_shipped_tree_is_citation_clean_after_kit_init
  case_fixture_append_has_one_authoring_site
  case_population_row_counts_the_defined_cases_not_the_run_list
  case_role_reset_takes_a_narrowed_set
  case_scaffolding_fixture_matches_the_tree
  case_kit_init_copy_list_minimum_is_real
  case_seam_shape_reformat_is_loud
  case_declared_exit_codes_are_driven
  case_shipped_manifest_describes_the_tree
  case_kit_manifest_script_writes_a_clones_manifest
  case_status_folder_set_is_declared_in_one_shipped_script
  case_the_design_pass_directory_is_design_passes_and_indexed
  case_an_issue_fragment_reaches_a_minted_bug_refactor_and_slice_only_while_enabled
  case_a_fragment_refusals_next_names_where_the_fix_goes
  case_manifest_disposition_column_matches_the_headers
  case_restated_rules_are_registered
  case_kit_feedback_shape_has_the_printed_event_moment_effect_and_root_causes
  case_the_harness_runs_an_add_ons_cases_and_refuses_one_that_is_not_listed
  case_the_selector_runs_named_cases_marks_the_run_partial_and_gives_it_its_own_exit_status
  case_register_commit_leaves_the_kanban_worktree_as_found_when_a_later_write_fails
  case_register_commit_records_landed_only_after_the_push
  case_register_commit_refuses_a_path_through_a_link
  case_a_refused_board_commit_undoes_the_move_and_says_so
  case_a_refused_archive_commit_leaves_the_kanban_worktree_clean_and_says_so
  case_a_board_op_terminated_in_its_push_names_the_unpushed_commit_and_how_to_publish_it
  case_a_term_to_the_ops_pid_alone_does_not_report_a_landing_push_as_unpublished
  case_a_term_to_the_ops_pid_waits_for_its_push_and_its_rebase_before_the_lock_goes
  case_a_rebase_started_by_hand_in_the_board_worktree_survives_the_ops_exit
  case_a_signal_during_a_conflicting_rebase_leaves_no_rebase_in_progress
  case_a_board_op_over_a_rebase_in_progress_refuses_and_keeps_the_resolution
  case_a_kanban_lock_held_by_a_zombie_is_reaped
  case_kit_init_killed_after_its_commits_names_every_commit_to_revert
  case_kit_init_cut_off_before_the_checkout_caught_up_names_the_trunks_commits
  case_kit_init_lived_refusal_off_the_trunk_and_on_a_diverged_checkout_prints_no_merge
  case_set_models_refuses_a_write_it_cannot_make_and_prints_no_success_line
  case_update_vendored_does_not_print_a_pin_for_an_artifact_it_could_not_write
  case_module_disable_does_not_count_a_removal_that_failed
  case_kit_init_does_not_fail_after_stamping_on_what_the_preflight_could_see
  case_kit_init_names_the_recovery_from_a_run_cut_off_before_its_commit
  case_archive_progress_refuses_before_the_first_write
  case_archive_progress_finds_a_cut_off_rotation_and_prints_the_row_a_rotation_writes
  case_register_commit_refuses_a_path_spelled_non_canonically
  case_register_commit_refuses_a_path_whose_letter_case_differs_from_the_trunks
  case_register_commit_judges_a_trunk_that_tracks_two_spellings_by_the_exact_one
  case_the_movers_refuse_a_bare_prefix_for_an_issue_id
  case_an_issue_id_is_its_integer_not_its_spelling
  case_a_heading_id_ends_at_the_same_place_in_every_reader
  case_ids_widen_past_three_digits
  case_the_lowercase_name_validators_refuse_a_capital_under_a_utf_8_locale
  case_a_checkout_through_autocrlf_runs_every_shipped_shell_program
  case_no_awk_program_in_a_shipped_shell_program_uses_an_interval_expression
  case_ship_state
  case_isolation_is_read_with_the_machines_git_config_shut_out
  case_an_ac_bullet_reader_does_not_fail_when_the_body_runs_on_after_the_bullet
  case_every_core_case_is_defined_where_the_shipped_add_ons_are
  case_unstamp_accepts_only_what_the_old_manifest_row_proves
  case_unstamp_proves_the_shipped_documents_for_a_trunk_named_like_their_own_words
  case_unstamp_skips_do_not_hide_a_kit_change_made_after_the_first_run
  case_unstamp_role_script_item_names_a_route_a_rerun_is_not
  case_unstamp_names_what_it_cannot_tell_when_the_kit_rewrote_the_line
  case_upgrade_replaces_a_proven_stamped_file_without_a_merge_item
  case_upgrade_restores_a_proven_file_the_kit_did_not_change
  case_upgrade_names_an_unprovable_file_and_why
  case_verify_line_of_the_unstamp_action
  case_unstamp_survives_a_kill_at_every_write
  case_kit_init_leaves_kit_files_byte_identical
  case_cards_mint_from_unstamped_templates
  case_config_stub_is_frozen
  case_config_split_sources_like_the_single_file
  case_roles_file_removes_with_a_minus_line
  case_isolation
)

# THE CORE: the cases `--core` runs, a PARTIAL run like any other selection. A measured list (timed 2026-11-23): every
# case that took at most two seconds, the shortest case of each cases file that has none, and the whole-tree census
# cases (the exit and refusal classifications, the cited case names, the shipped tree's citation check), which catch
# what a change's own cases miss. It is a snapshot: a case added later is outside it until it is listed here, and a
# listed name this tree does not define (a removed add-on's case) is left out of `--core` and named, and the self-test
# holds the list to the shipped tree. The full run, which only the full list's
# exit 0 stands for, still gates a cut.
CORE_CASES=(
  case_move_issue
  case_board_property_i_reads_lists_through_the_one_reader
  case_creator_prints_a_commit_line_the_hook_accepts
  case_progress_record_alone_checks_the_declared_role_set
  case_subtask_qa_verdict_fail_in_backticks_refuses
  case_subtask_qa_verdict_token_invalid_refuses
  case_subtask_refuses_its_own_edited_call
  case_subtask_forks_missing_refuses
  case_read_verdict_reads_the_trunk_and_writes_nothing
  case_read_verdict_names_the_deferred_landing
  case_subtask_qa_verdict_pointer_unresolved_refuses
  case_role_literals_are_declared
  case_register_commit_that_carries_the_role_declaration_still_lands
  case_role_layer_files_with_crlf_lines_are_read
  case_an_unreadable_base_leaves_the_role_set_empty_whatever_the_layers_hold
  case_process_roles_ships_with_no_role_line
  case_session_start_keeps_a_check_board_d_arm_heading_past_the_budget
  case_marker_block_insert_is_idempotent_and_remove_restores_the_bytes
  case_marker_block_gitignore_block_goes_at_the_end_and_a_created_file_is_removed
  case_marker_block_remove_keeps_a_gitignore_that_existed_empty
  case_marker_block_a_refused_write_leaves_no_scratch_file
  case_marker_block_a_refused_write_takes_back_the_file_the_insert_created
  case_marker_block_insert_leaves_a_dangling_link_at_the_host_path_alone
  case_a_pass_row_whose_cell_check_passed_is_not_the_observed_row
  case_the_cell_check_rule_verify_line_fails_on_a_begun_table_with_no_observed_row_and_only_on_one
  case_the_kill_stand_ins_kill_only_the_marked_process_and_its_branch
  case_the_module_less_skip_reason_names_a_file_that_is_absent_and_the_shape_test_reads_a_manifest
  case_fixture_library_lists_follow_the_scripts_source_lines
  case_module_list_ends_with_a_refusal_made_inside_its_loop
  case_the_module_file_writer_refuses_a_linked_directory_above_its_destination
  case_the_upgrades_module_duties_are_listed_once
  case_the_catalogue_lists_a_disabled_module_with_what_it_needs
  case_every_shipped_module_has_setup_steps_and_a_catalogue_row_that_agrees_with_its_manifest
  case_the_files_an_agent_reads_first_name_the_module_catalogue
  case_progress_record_one_place_across_worktrees
  case_refusal_leaves_one_countable_record
  case_kit_upgrade_merges_by_the_shipped_manifest
  case_kit_upgrade_stamps_only_when_the_checklist_is_done
  case_kit_upgrade_refuses_with_a_record
  case_kit_upgrade_stages_nothing_live
  case_check_board_upgrade_line_names_the_duty_and_its_source
  case_member_removed_reads_the_manifest_disposition
  case_kit_upgrade_blocks_the_stub_over_a_graduated_agents_md
  case_kit_upgrade_still_replaces_an_ungraduated_stub
  case_kit_upgrade_removed_upstream_reflects_a_local_edit
  case_kit_upgrade_finish_archives_the_marked_checklist
  case_two_same_version_upgrades_with_real_work_archive_under_different_names
  case_an_arrived_record_an_older_kit_left_is_discarded
  case_the_upgrade_fixture_carries_the_libraries_the_script_sources_unconditionally_at_start
  case_kit_upgrade_finish_runs_verify_commands
  case_kit_upgrade_reads_the_release_history_for_skipped_releases
  case_kit_upgrade_pointers_name_the_file_that_holds_the_entry
  case_upgrade_seat_brief_names_the_trunk_route
  case_ask_help_answers_first
  case_ask_refuses_with_no_principal
  case_ask_refuses_when_asker_is_principal
  case_ask_principal_phrase_is_normalised
  case_ask_channel_stays_inside_the_repository
  case_ask_same_second_asks_file_one_question_each
  case_ask_default_reaches_the_register_byte_for_byte
  case_ask_channel_through_a_symlink_out_of_the_repository_is_refused
  case_ask_writes_one_file_and_returns
  case_ask_never_overwrites_a_standing_ruling
  case_ask_standing_note_names_no_wrong_direction
  case_ask_reads_the_withdrawn_token_as_the_format_shows_it
  case_ask_without_decision_names_the_file_as_the_record
  case_ask_card_option_records_the_parked_card
  case_ask_question_file_names_who_lands_the_answer
  case_answered_question_reconcile_is_named_where_it_is_read
  case_unattended_profile_denies_the_tool
  case_orchestrate_has_an_unattended_branch_where_it_is_read
  case_run_report_template_has_a_no_pack_banner_and_runners_name_it
  case_stop_ask_hook_classifies_turn_endings
  case_agent_record_hook_attributes_created_commits
  case_finish_pr_crash_under_the_lock_is_not_success
  case_exit_trap_keeps_the_status_the_script_exits_with
  case_finish_pr_board_property_check_reads_the_branch_not_a_tag_of_its_name
  case_script_wordings_blocked_by_help_and_stacked_routing
  case_card_branch_resolves_through_one_function
  case_the_acs_the_kit_teaches_are_lines_the_ac_reader_accepts
  case_board_property_loader_reads_the_status_folder_set_from_the_trunks_declaration
  case_check_board_reads_a_card_that_export_ignore_hides
  case_qa_verdict_shadow_check_fail_token_refuses
  case_check_board_arm_keeps_the_callers_locale
  case_verdict_section_and_lived_probe_read_a_byte_wise
  case_check_board_says_did_not_run_when_mktemp_fails
  case_a_reader_cut_off_by_its_consumer_is_not_recorded_as_failed
  case_set_models_writes_an_id_as_given_or_refuses_it_and_pins_only_the_frontmatter
  case_notify_refuses_the_watchdog_as_a_backend
  case_hygiene_instruments_refuse_a_missing_root_and_an_absurd_parameter
  case_staleness_greps_read_a_claim_only_where_it_is_said
  case_verify_refuses_a_gate_with_a_blank_command
  case_new_prd_ignores_a_file_that_carries_no_number
  case_brainstorm_stop_server_does_not_delete_through_a_dotdot_path
  case_check_board_reads_a_lower_case_id_and_a_quoted_path
  case_check_board_reads_a_table_row_with_an_escaped_pipe_in_a_cell
  case_a_grep_failure_is_blamed_on_the_shape_only_when_the_shape_is_bad
  case_make_sandbox_leaves_the_callers_loop_variable_and_working_directory_alone
  case_finish_pr_qa_verdict_missing_table_refuses
  case_finish_pr_qa_verdict_fail_row_on_pass_refuses
  case_pre_commit_refuses_a_hand_move_with_an_unclosed_fence
  case_a_pointer_to_the_last_line_of_a_file_with_no_final_newline_resolves
  case_qa_evidence_kind_sentences_cite_the_declaration
  case_finish_pr_qa_verdict_self_pointer_refuses
  case_qa_gate_verdict_set_is_the_ratified_set
  case_finish_pr_ablation_rename_out_of_globs_refuses
  case_finish_pr_refuses_a_library_gutted_on_the_branch
  case_finish_pr_refuses_when_the_refusal_helper_is_gutted_too
  case_finish_pr_refuses_when_a_library_redefines_exit
  case_move_issue_refuses_when_a_library_redefines_exit
  case_the_tools_leave_the_board_worktree_alone_when_there_is_no_trunk_ref
  case_the_mover_refuses_a_deleted_progress_record_library
  case_the_held_list_names_every_file_the_landing_and_slice_tools_source
  case_finish_pr_stacked_branch_unlanded_base_refuses
  case_archive_apply
  case_one_member_role_tag_refuses_before_mutating
  case_archive_index_refuses_malformed
  case_runner_schema_required_defines
  case_runner_schemas_agree
  case_runner_outcome_vocabulary_agrees
  case_runner_twin_code_is_identical
  case_runner_goldenpaths_empty_skips
  case_minted_card_is_unmarked
  case_shipped_runners_parse
  case_skills_carry_no_foreign_namespace
  case_skills_name_no_forge_unconditionally
  case_project_md_one_row_per_contract_sheet
  case_upstream_name_only_where_kept
  case_dev_index_names_its_subdirs
  case_archive_missing_index_lists_the_store
  case_archive_feature_branch_clean
  case_config_seam_refusal
  case_next_id_outside_a_repository_reports_once
  case_next_id_reads_the_trunk
  case_creation_id_check_reads_the_trunk
  case_commit_msg_attribution_family
  case_commit_msg_reads_trailers_through_the_one_reader
  case_check_board_arm_e_reports_an_empty_subject
  case_pre_commit_undeclared_code_globs_is_a_noop
  case_pre_commit_refuses_metadata_off_trunk
  case_pre_commit_judges_an_amend_on_the_commit_being_made
  case_pre_commit_reads_code_globs_through_the_shared_reader
  case_pre_commit_allows_metadata_on_trunk
  case_pre_commit_allows_code_on_a_branch
  case_pre_commit_refuses_a_commit_with_no_hat
  case_pre_commit_refuses_a_staged_hat_file
  case_push_failure
  case_push_retry_unreachable_remote_names_the_unlanded_commits
  case_bootstrap_failure_next_names_the_trunk_not_set_head_a
  case_archive_progress_sections
  case_rotation_day_uses_the_board_clock
  case_archive_progress_ordinal_knife
  case_archive_progress_honest_noop
  case_archive_progress_dry_run_writes_nothing
  case_archive_progress_apply_does_not_say_would_write
  case_settings_example_glosses_only_real_placeholders
  case_runner_key_guards_admit_every_field_they_read
  case_downtime_queue_claim_drift
  case_check_board_arm_j_reads_the_named_source
  case_check_board_arm_j_finding_is_not_folded
  case_workflow_briefs_compose_from_a_sparse_payload
  case_runner_refuses_a_prose_payload_by_name
  case_runner_no_verdict_is_not_a_failure
  case_runner_absent_reply_is_named_not_judged
  case_runner_throwing_leg_is_named_not_dropped
  case_runner_precondition_failure_has_a_reply
  case_runner_returns_leg_notes_on_every_outcome
  case_leg_report_contract_is_in_every_schema
  case_runner_promotes_only_observed_verdicts
  case_runner_typed_leg_keeps_its_frontmatter_pin
  case_wave_brief_matches_the_legs_checkout
  case_archive_progress_before_must_be_a_calendar_date
  case_archive_progress_index
  case_verify_frame
  case_guard_floor_unenrolled_from_shipped_empty_set
  case_guard_floor_enumerator_mistyped
  case_guard_floor_enumerator_succeeds_empty
  case_guard_floor_unseen_declared_guard
  case_guard_floor_reconciles_and_says_so
  case_guard_floor_wholly_empty_shipped_state
  case_verify_all_core_guard_floor_is_reported_inert
  case_verdict_enum_projection
  case_verify_unrunnable_vs_fail
  case_verify_exit_status_separates_the_reds
  case_check_board_id_clean
  case_check_board_without_its_status_folder_library_names_the_control
  case_check_board_id_duplicate
  case_check_board_id_mismatch
  case_check_board_frontmatter_offset
  case_check_board_register_absent
  case_check_board_citation_forms_and_population
  case_set_models_second_call_moves_the_ladder_row
  case_check_board_arrow_beats_mention
  case_check_board_declined_is_judged_and_counted
  case_check_board_reads_the_configured_archive_threshold
  case_setup_warns_on_a_later_added_column
  case_setup_reads_the_archived_heading_exactly
  case_setup_does_not_say_complete_before_it_refuses
  case_check_board_reads_the_ref
  case_check_board_arm_e_counts_exempt_apart
  case_register_format_text_states_the_bold_stamp
  case_check_board_shallow_clone_does_not_narrow
  case_kwt_file_mtime_is_one_epoch_number
  case_check_board_graduation_enabled_without_receipt
  case_check_board_graduation_not_run_direction
  case_check_board_graduation_reads_the_trunk
  case_seed_done_list_names_the_prd_and_the_model_rows
  case_check_board_replace_population_is_derived
  case_release_refactor_routes_are_delete_if_unused
  case_check_board_names_a_detached_head
  case_check_board_graduation_verdict_is_not_wired
  case_check_board_graduation_refuses_complete_over_nothing_measured
  case_card_title_templates_quote_and_the_reader_strips
  case_archive_index_row_carries_the_bare_title
  case_check_board_unquoted_title_arm
  case_subtask_new_quotes_a_colon_title
  case_day_one_homes_and_role_exception_wordings
  case_session_start_hook_output_stays_within_the_delivery_budget
  case_lived_probe_has_one_authoring_site
  case_kit_init_refuses_lived_board
  case_kit_init_next_line_repeats_only_the_arguments_given
  case_the_hooks_act_is_worded_the_same_wherever_the_kit_names_it
  case_new_prd_failure_leaves_nothing
  case_creators_build_beside_and_publish_with_the_umask
  case_kit_init_roles_help_names_the_layer_files_as_the_other_route
  case_notify_lists_only_adapters
  case_notify_message_flag_carries_a_leading_dash
  case_notify_help_is_the_header_and_the_hook_answers_without_stdin
  case_telegram_chatid_names_a_missing_jq
  case_creator_usage_prints_one_form_on_every_path
  case_move_issue_without_role_prints_one_usage_line
  case_usage_text_states_what_scope_and_approve_shipped_do
  case_no_shipped_file_hard_codes_the_grep_path
  case_cited_case_names_exist
  case_contract_rule_id_tables_match_the_ids_raised
  case_project_credential_blank_is_countable
  case_leaf_workers_carry_the_common_sections
  case_provisioning_ceiling_keeps_the_seat_rule
  case_agent_model_pins_match_their_declaration
  case_optional_model_classes_match_the_pin_files_declaring_delete_if_unused
  case_model_pins_vs_own_ladder
  case_set_models_class_rewrites_pin_and_ladder_only
  case_set_models_all_rewrites_runners_too
  case_set_models_unknown_class_refuses
  case_set_models_and_kit_upgrade_help_name_the_surplus_argument_exit
  case_set_models_list_changes_nothing
  case_doctrine_states_no_rule_count
  case_release_bash_n
  case_consumer_updater
  case_install_skills_writes_nothing_without_a_pack
  case_updater_help_states_the_check_cost_and_points_to_the_hook_page
  case_find_polluter_runs_each_path_whole
  case_find_polluter_refuses_an_unrunnable_test_command
  case_brainstorm_stop_server_leaves_no_server_info
  case_brainstorm_foreground_start_records_the_servers_pid
  case_brainstorm_server_reads_a_zombie_owner_as_exited
  case_reachability_self_test_fails_when_edge_d_is_ablated
  case_release_history_action_required_entries_are_read
  case_cold_signal_reads_non_ascii_paths
  case_agent_prose_carries_its_riders
  case_partial_prefix_derivation_says_so
  case_travelling_scripts_have_a_sheet
  case_gates_command_field_is_excluded_from_the_floor
  case_every_refusal_names_its_next_action
  case_every_nonzero_exit_is_classified
  case_every_library_return_is_classified
  case_role_set_read_is_one_expression
  case_every_arm_file_seam_is_declared_in_the_contract
  case_advisory_headers_carry_the_machine_token
  case_minting_cases_probe_for_the_template
  case_shipped_membership_tests_do_not_pipe_a_list
  case_release_unmutated_names_the_cut
  case_landing_prologue_is_complete
  case_finish_pr_help_names_post_merge_prep
  case_shipped_tree_is_citation_clean_after_kit_init
  case_fixture_append_has_one_authoring_site
  case_population_row_counts_the_defined_cases_not_the_run_list
  case_role_reset_takes_a_narrowed_set
  case_shipped_manifest_describes_the_tree
  case_status_folder_set_is_declared_in_one_shipped_script
  case_the_design_pass_directory_is_design_passes_and_indexed
  case_kit_feedback_shape_has_the_printed_event_moment_effect_and_root_causes
  case_the_harness_runs_an_add_ons_cases_and_refuses_one_that_is_not_listed
  case_the_selector_runs_named_cases_marks_the_run_partial_and_gives_it_its_own_exit_status
  case_update_vendored_does_not_print_a_pin_for_an_artifact_it_could_not_write
  case_archive_progress_finds_a_cut_off_rotation_and_prints_the_row_a_rotation_writes
  case_register_commit_judges_a_trunk_that_tracks_two_spellings_by_the_exact_one
  case_ship_state
  case_isolation_is_read_with_the_machines_git_config_shut_out
  case_the_ac_lines_the_design_guides_teach_are_read_by_the_qa_gates_own_reader
  case_the_designer_role_names_each_capability_this_version_lacks_and_drops_the_line_when_it_ships
  case_no_design_text_tells_a_role_to_render_the_pinned_side_while_the_renderer_is_absent
  case_the_design_module_cites_no_decision_id_the_project_cannot_hold
  case_the_wireframe_docs_name_the_mode_and_the_ignore_set_the_checker_holds
  case_the_token_tools_write_what_the_design_type_reads_and_the_audit_measures_it
  case_render_py_draws_the_pulled_boards_in_real_chrome_with_the_scheme_and_the_theme_that_were_asked_for
  case_normalise_canvas_gives_a_page_save_the_spelling_an_agent_writes_and_says_what_it_cannot_read
  case_the_design_docs_state_what_leaving_takes_what_the_gate_row_needs_and_what_disable_leaves
  case_the_audit_reads_a_targets_size_as_the_browser_does_a_pair_in_its_own_namespace_and_no_unpaired_overlay_as_unread
  case_the_example_modules_release_notes_hold_no_action_required_entry_to_copy_as_one
  case_isolation
)

# An add-on's cases (modules/<name>/test/, lib/addon-cases.sh) join the list here: each add-on's
# own test/CASE-LIST is held against what its files define, and a disagreement refuses the run.
_harness_add_addon_cases "$REAL_REPO_ROOT" || exit 2

# Every case_* function that exists must be in CASES, and vice versa. A mismatch is
# FATAL before any case runs.
_defined_cases="$(declare -F | sed 's/^declare -f //' | grep '^case_' | sort)"
_listed_cases="$(printf '%s\n' "${CASES[@]}" | sort)"
if [ -z "$_defined_cases" ]; then
  echo "harness: REFUSING — no case_* function is defined. A zero-case run cannot be green." >&2
  exit 2
fi
if [ "${#CASES[@]}" -eq 0 ]; then
  echo "harness: REFUSING — CASES is empty, so nothing would run." >&2
  exit 2
fi
if [ "$_defined_cases" != "$_listed_cases" ]; then
  {
    echo "harness: REFUSING — the case list and the defined cases disagree."
    echo "  defined but NOT listed (these would never run):"
    comm -23 <(printf '%s\n' "$_defined_cases") <(printf '%s\n' "$_listed_cases") | sed 's/^/    /'
    echo "  listed but NOT defined (these would error):"
    comm -13 <(printf '%s\n' "$_defined_cases") <(printf '%s\n' "$_listed_cases") | sed 's/^/    /'
    echo "  Fix the CASES array above, or the add-on's modules/<name>/test/CASE-LIST for one of its cases."
    echo "  Both sides of this comparison are derived, so the only way to satisfy it is to"
    echo "  actually list the case."
  } >&2
  exit 2
fi
echo "locale: LC_ALL=${LC_ALL:-<unset>} LANG=${LANG:-<unset>}  (a bash 3.2 pattern range reads capitals as lowercase under a UTF-8 locale that has a collation)"
echo "case list: ${#CASES[@]} case(s), and every defined case_* is listed."
echo

# ── THE SELECTOR. Applied after the check above, so the full run is untouched. ───────────────────────────
if [ -n "$SEL_LISTONLY" ]; then printf '%s\n' "${CASES[@]}"; exit 0; fi
PARTIAL=""
if [ -n "$SEL_CORE" ]; then
  if [ -n "$SEL_VIA" ]; then
    echo "run.sh: REFUSING — --core cannot be combined with $SEL_VIA: each selects its own list." >&2
    echo "        Next: run  run.sh --core  alone, or name the cases with --cases and leave --core out." >&2
    exit 2
  fi
  # The list names the cases of add-ons as well as core cases, and a project may delete an add-on's directory
  # (process/MODULES.md): a listed case this tree does not define is left out and named, never a refusal whose
  # route (copy a name from --list) cannot lead out. The list's freshness is held where the add-ons are, by
  # case_every_core_case_is_defined_where_the_shipped_add_ons_are. A name typed to --cases still refuses.
  _core_keep=""; _core_out=""; _core_n_out=0
  for _n in "${CORE_CASES[@]}"; do
    _found=""
    for _c in "${CASES[@]}"; do [ "$_c" = "$_n" ] && { _found=1; break; }; done
    if [ -n "$_found" ]; then _core_keep="$_core_keep $_n"; else _core_out="$_core_out $_n"; _core_n_out=$(( _core_n_out + 1 )); fi
  done
  SEL_VIA="--core"; SEL_LIST="${_core_keep# }"
  [ "$_core_n_out" -eq 0 ] || echo "core: left out $_core_n_out listed case(s) this tree does not define (an add-on whose directory was removed):$_core_out"
fi
if [ -n "$SEL_VIA" ]; then
  _sel_names="$SEL_LIST"
  _sel_names="$(printf '%s' "$_sel_names" | tr ',\n\t' '   ' | tr -s ' ')"; _sel_names="${_sel_names# }"; _sel_names="${_sel_names% }"
  if [ -z "$_sel_names" ]; then
    echo "run.sh: REFUSING — $SEL_VIA names no case, so nothing would run." >&2
    echo "        Next: ./scripts/test/run.sh --list prints the cases this harness defines." >&2
    exit 2
  fi
  _sel_unknown=""
  for _n in $_sel_names; do
    _found=""
    for _c in "${CASES[@]}"; do [ "$_c" = "$_n" ] && { _found=1; break; }; done
    [ -n "$_found" ] || _sel_unknown="$_sel_unknown $_n"
  done
  if [ -n "$_sel_unknown" ]; then
    echo "run.sh: REFUSING — $SEL_VIA names a case this harness does not define:$_sel_unknown" >&2
    echo "        Nothing ran. Next: ./scripts/test/run.sh --list prints the defined case names; copy one from there." >&2
    exit 2
  fi
  _total_cases=${#CASES[@]}
  _sel_cases=()
  for _c in "${CASES[@]}"; do
    for _n in $_sel_names; do [ "$_c" = "$_n" ] && { _sel_cases+=("$_c"); break; }; done
  done
  CASES=("${_sel_cases[@]}")
  PARTIAL="partial: ${#CASES[@]} of $_total_cases case(s) selected by $SEL_VIA — this is NOT a full run; exit 3 means every selected case passed, exit 0 is the full list's alone."
  echo "$PARTIAL"
  echo
fi

# ── THE RUN, AND A STABLE IDENTITY FOR EACH CASE'S OUTCOME. ──────────────────
#
# The outcome is keyed on the case's FUNCTION NAME, not its printed line: a finish line may
# embed a derived count, and an N/A case never reaches its finish line, so the printed text
# differs between two legitimate trees. Compare runs with the case-outcome: lines below.
declare -a CASE_OUTCOMES CASE_SECONDS
_multi=""
for _c in "${CASES[@]}"; do
  _p0=$PASS; _f0=$FAIL; _s0=$SKIP; _l0=$LIVED; _t0=$SECONDS
  "$_c"
  CASE_SECONDS+=("$_c $((SECONDS - _t0))")
  _n=$(( (PASS-_p0) + (FAIL-_f0) + (SKIP-_s0) + (LIVED-_l0) ))
  if   [ "$FAIL"  -gt "$_f0" ]; then _o=FAIL
  elif [ "$LIVED" -gt "$_l0" ]; then _o=LIVED
  elif [ "$SKIP"  -gt "$_s0" ]; then _o=SKIP
  elif [ "$PASS"  -gt "$_p0" ]; then _o=PASS
  else _o=NO-OUTCOME
  fi
  # ── INSTRUMENT CHECK: exactly one outcome per case. A case recording none is invisible in
  #    every count; one recording two makes the outcome table ambiguous.
  [ "$_n" -eq 1 ] || _multi="$_multi $_c($_n)"
  CASE_OUTCOMES+=("$_c $_o")
done

echo
echo "════════════════════════════════════════════════════════"
printf 'summary: %d PASS, %d FAIL, %d SKIP, %d N/A-on-lived-tree\n' "$PASS" "$FAIL" "$SKIP" "$LIVED"
[ -z "$PARTIAL" ] || echo "$PARTIAL"
# THE N/A LIST IS PRINTED, NOT JUST COUNTED: a case with no subject on this tree otherwise
# looks exactly like a case that passed.
if [ "$LIVED" -gt 0 ]; then
  echo
  echo "N/A on a lived tree — these cases had no subject on THIS tree, each naming the file whose"
  echo "shipped shape is absent. On the pristine tree this list is expected to be empty."
  for _r in "${RESULTS[@]}"; do case "$_r" in "N/A   "*) printf '  %s\n' "${_r#N/A   }" ;; esac; done
fi
echo "════════════════════════════════════════════════════════"

# The machine-readable outcome table: one line per case, keyed on its function name.
echo
for _r in "${CASE_OUTCOMES[@]}"; do printf 'case-outcome: %s\n' "$_r"; done
# Each case's seconds, in the run's order, then the run's own (the whole script, not the sum of the cases):
# the measured list a partition is chosen from. A report; no check reads it.
for _r in "${CASE_SECONDS[@]}"; do printf 'case-seconds: %s\n' "$_r"; done
printf 'run-seconds: %d\n' "$SECONDS"
if [ -n "$_multi" ]; then
  echo
  echo "harness: REFUSING — these case(s) did not record exactly one outcome:$_multi"
  echo "  A case recording NONE is invisible in every count above; a case recording TWO makes the"
  echo "  outcome table ambiguous. Both are defects in the case, not in the tree under test."
  exit 2
fi
[ "$FAIL" -eq 0 ] || exit 1
[ -z "$PARTIAL" ] || exit 3
exit 0
