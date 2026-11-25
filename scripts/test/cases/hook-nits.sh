# KIT-CLASS: MIXED — self-test harness, hook-family cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/hook-nits.sh — sourced by scripts/test/run.sh, never run on its own.
# Small defects in the hook family: the commit-message guard (githooks/commit-msg), the pre-commit
# gate, the hat file's library, the SessionStart, Stop and agent-record hooks, and the recipes the kit
# prints for a commit the actor makes itself.
# =============================================================================

# _hn_commit_msg <hook> <subject-and-body> — runs the hook on one message the way git does. Called WITHOUT a
# subshell: it leaves the exit status in $rc and the hook's stderr in $hn_out.
_hn_commit_msg() {
  local hook="$1" msgfile="$SB_TMP/hn-msg.txt"
  printf '%s\n' "$2" > "$msgfile"
  hn_out="$( env -u MSG_OK "$hook" "$msgfile" 2>&1 >/dev/null )"; rc=$?
}

# =============================================================================
# CASE — THE ATTRIBUTION REFUSAL NAMES THE SETTING THAT STOPS THE HARNESS ADDING THE TRAILER.
# The harness's default commit trailer is what rule (2) refuses, and the refusal said "configure your harness not to
# add it" without naming how: the shipped settings example carried no such key, so a project that adopted the kit
# was refused on its first agent commit with nowhere to look. The example now carries the key, and the refusal names it.
#   (a) the shipped settings example sets `attribution.commit` and `attribution.pr` to empty strings;
#   (b) the refusal's Next: line names `attribution` and the settings file it goes in.
# =============================================================================
case_the_attribution_refusal_names_the_setting_that_stops_the_trailer() {
  cf_reset
  local L="the shipped settings example turns the harness's commit and PR attribution off, and the trailer refusal names that setting in its Next: line"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" ex="$REAL_REPO_ROOT/.claude/settings.json.example" out rc="" hn_out="" role
  if [ ! -x "$hook" ]; then skp "$L" "scripts/githooks/commit-msg absent"; teardown; return; fi
  # THE CANONICAL EXPRESSION, byte-identical to lib/role-set.sh's _kit_role_base. FALLBACK POLICY HERE: _fixture_die (the role is
  # derived to build the message under test, so an unreadable hook leaves nothing to assert).
  role="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$hook" | head -1)"; role="${role%%|*}"
  [ -n "$role" ] || _fixture_die "hook-nits.sh: could not derive a role from the hook's ROLE_PREFIXES"
  if [ ! -f "$ex" ]; then
    cf "(a) .claude/settings.json.example is not in the shipped tree"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); a=d.get("attribution"); assert isinstance(a,dict) and a.get("commit")=="" and a.get("pr")==""' "$ex" >/dev/null 2>&1 \
      || cf "(a) the settings example does not set attribution.commit and attribution.pr to empty strings"
  else
    grep -F '"attribution"' "$ex" >/dev/null || cf "(a) the settings example has no \"attribution\" key"
  fi
  _hn_commit_msg "$hook" "$(printf '[%s] a subject\n\nCo-Authored-By: Claude <noreply@anthropic.com>' "$role")"
  out="$hn_out"
  [ "$rc" -ne 0 ] || cf "(prereq) the trailer was accepted"
  printf '%s\n' "$out" | grep -E '^Next:.*attribution' >/dev/null \
    || cf "(b) the Next: line does not name the attribution setting: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -E '^Next:.*settings\.json' >/dev/null \
    || cf "(b) the Next: line does not name the settings file the key goes in: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — SessionStart CLEARS THE HAT ON A FRESH SESSION AND KEEPS IT ON A RESUME OR A COMPACTION.
# The hook cleared the hat file on every start, and the harness fires SessionStart again when a session resumes and
# after it compacts: the same session lost its declaration mid-work and was blocked at its next edit. The payload's
# `source` says which start it is. startup, clear, fork, an unknown value and no payload at all clear (the old
# behaviour); resume and compact keep.
# =============================================================================
case_session_start_keeps_the_hat_on_resume_and_compaction_and_clears_it_otherwise() {
  cf_reset
  local L="session-start.sh clears the hat on startup, clear, fork, an unknown source and no payload, and keeps it on resume and compact"
  make_sandbox
  local hook="$SB_WORK/scripts/hooks/session-start.sh" rel root="$SB_TMP/hn-root" row src want n=0
  if [ ! -f "$hook" ]; then skp "$L" "scripts/hooks/session-start.sh absent"; teardown; return; fi
  rel="$(_sandbox_hat_file)"
  [ -n "$rel" ] || _fixture_die "hook-nits.sh: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL"
  mkdir -p "$root/scripts/lib"; cp "$SB_WORK/scripts/lib/hat-file.sh" "$root/scripts/lib/hat-file.sh"
  for row in 'startup:cleared' 'clear:cleared' 'fork:cleared' 'resume:kept' 'compact:kept' 'never-heard-of-it:cleared' 'NONE:cleared' 'SPACED:kept'; do
    src="${row%%:*}"; want="${row##*:}"; n=$((n+1))
    mkdir -p "$root/$(dirname "$rel")"; printf 'Dev X\n' > "$root/$rel"
    case "$src" in
      NONE)   : | CLAUDE_PROJECT_DIR="$root" bash "$hook" >/dev/null 2>&1 ;;
      SPACED) printf '{ "session_id" : "s", "source" : "resume" }\n' | CLAUDE_PROJECT_DIR="$root" bash "$hook" >/dev/null 2>&1 ;;
      *)      printf '{"session_id":"s","hook_event_name":"SessionStart","source":"%s"}\n' "$src" | CLAUDE_PROJECT_DIR="$root" bash "$hook" >/dev/null 2>&1 ;;
    esac
    if [ -e "$root/$rel" ]; then
      [ "$want" = kept ] || cf "($src) the hat file survived a start that should clear it"
    else
      [ "$want" = cleared ] || cf "($src) the hat file was cleared on a start that should keep it"
    fi
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — agent-record.sh READS A cwd THE HARNESS WROTE WITH JSON ESCAPES.
# The hook read its four fields with sed from the raw payload, which does not unescape: a cwd written with `\/` or a
# `\uXXXX` escape named no directory, so nothing was snapshotted and nothing recorded, and nothing said so. It reads
# with jq when jq is present (as notify-hook.sh does) and otherwise cuts the field out with sed and decodes it, so the case
# holds on a host with jq and on one without.
# =============================================================================
case_agent_record_reads_a_cwd_written_with_json_escapes() {
  cf_reset
  local L="agent-record.sh snapshots the tips for a cwd written with \\/ and \\u escapes , and still reads a plain one"
  make_sandbox
  local hook="$SB_WORK/scripts/hooks/agent-record.sh" d="$SB_TMP/hn proj é" esc pl
  if [ ! -x "$hook" ]; then skp "$L" "scripts/hooks/agent-record.sh absent"; teardown; return; fi
  git init -q "$d" >/dev/null 2>&1 || _fixture_die "hook-nits.sh: could not init the repository"
  git -C "$d" -c user.email=t@sandbox.invalid -c user.name=t commit -q --allow-empty -m init >/dev/null 2>&1 || _fixture_die "hook-nits.sh: could not commit"
  esc="$(printf '%s' "$d" | sed 's|/|\\/|g; s|é|\\u00e9|g')"
  pl="$(printf '{"session_id":"s1","tool_use_id":"tu-esc","cwd":"%s","tool_name":"Bash"}' "$esc")"
  printf '%s' "$pl" | "$hook" pre >/dev/null 2>&1
  [ -s "$d/.git/kit-agent-pending/tu-esc" ] || cf "(a) a cwd written with \\/ and \\u00e9 left no snapshot: the payload's escapes were not decoded"
  pl="$(printf '{"session_id":"s1","tool_use_id":"tu-plain","cwd":"%s","tool_name":"Bash"}' "$d")"
  printf '%s' "$pl" | "$hook" pre >/dev/null 2>&1
  [ -s "$d/.git/kit-agent-pending/tu-plain" ] || cf "(b) a plainly written cwd left no snapshot"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE HAT FILE'S PATH IS NAMED FROM THE ONE LIBRARY, AND THE LIBRARY SAYS WHAT IT DOES CLAIM.
# hat-file.sh said "Nothing else names the path" while several surfaces type it, and pre-commit's refusal
# typed the directory (`.kit/`) beside the derived path. The header now claims what is true (no other script DEFINES the
# path) and lists its sourcers by a command that cannot go stale; the refusal derives the directory from the library.
#   (a) the header does not claim the path is named nowhere else, and gives the command that lists its sourcers;
#   (b) with the path moved in the library, a hatless commit's refusal names the new directory, and not `.kit/`.
# =============================================================================
case_the_hat_files_library_claims_only_what_is_true_and_the_refusal_derives_its_directory() {
  cf_reset
  local L="hat-file.sh does not claim nothing else names the path and lists its sourcers by a command, and pre-commit's refusal derives the directory from the library"
  make_sandbox
  local lib="$SB_WORK/scripts/lib/hat-file.sh" hook="$SB_WORK/scripts/githooks/pre-commit" out rc
  if [ ! -x "$hook" ] || [ ! -f "$lib" ]; then skp "$L" "pre-commit or hat-file.sh absent"; teardown; return; fi
  grep -F 'Nothing else names the path' "$lib" >/dev/null && cf "(a) the header still claims nothing else names the path"
  grep -F 'grep -rl hat-file.sh scripts' "$lib" >/dev/null || cf "(a) the header does not give the command that lists the sourcers"
  publish_sandbox
  sed 's|^KIT_HAT_FILE_REL=.*|KIT_HAT_FILE_REL=".seat-state/role"|' "$lib" > "$lib.new" && mv "$lib.new" "$lib"
  rm -f "$SB_WORK/.kit/session-role" "$SB_WORK/.seat-state/role"
  echo x >> "$SB_WORK/ARCHIVE.md"; git -C "$SB_WORK" add ARCHIVE.md
  out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT "$hook" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(prereq) a hatless commit was accepted"
  printf '%s\n' "$out" | grep -F 'create .seat-state/ if absent' >/dev/null || cf "(b) the refusal does not name the library's directory: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F '.kit/' >/dev/null && cf "(b) the refusal still types .kit/"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE STOP HOOK'S REASON LETS A TURN THAT FILED ITS QUESTION SAY SO, AND ITS CONTRACT NO LONGER CLAIMS WHAT IT DOES NOT DO.
# A turn whose last paragraph REPORTS a question it already filed (or answered) is blocked once, and the reason told it
# to file again. The reason now says: if you already filed it or answered it, say so and continue. The contract claimed the
# final-paragraph rule never blocks a question the model answered in the same breath; it does, once, so the claim is replaced.
#   (a) the block reason carries that sentence and still names ask.sh;  (b) the contract no longer carries the false claim.
# =============================================================================
case_the_stop_hook_reason_lets_a_filed_question_be_reported() {
  cf_reset
  local L="stop-ask.sh's block reason says to say so and continue when the question was already filed, and stop-ask.md no longer claims the design never blocks it"
  local hook="$REAL_REPO_ROOT/scripts/hooks/stop-ask.sh" doc="$REAL_REPO_ROOT/process/contracts/stop-ask.md" out
  if [ ! -x "$hook" ]; then skp "$L" "scripts/hooks/stop-ask.sh absent"; return; fi
  out="$(printf '%s\n' '{"stop_hook_active":false,"last_assistant_message":"Filed with ask.sh. Which colour should the logo be?"}' | "$hook" 2>&1)"
  printf '%s' "$out" | grep -F 'ask.sh' >/dev/null || cf "(a) the block reason does not name ask.sh: $(printf '%s' "$out" | cut -c1-200)"
  printf '%s' "$out" | grep -F 'already filed' >/dev/null || cf "(a) the block reason does not tell a turn that already filed the question to say so and continue"
  if [ -f "$doc" ]; then
    grep -F 'already answered itself in the same breath' "$doc" >/dev/null && cf "(b) the contract still claims the design avoids blocking a question the model answered itself"
  else
    cf "(b) process/contracts/stop-ask.md is not in the shipped tree"
  fi
  finish "$L"
}

# =============================================================================
# CASE — THE KIT'S PRINTED RECIPES DO NOT HAND THE ACTOR THE BLANKET ESCAPE, AND EVERY OFFER OF IT STATES ONE CONDITION.
# The hooks say MSG_OK is "not for your own commits", and kit-init printed `MSG_OK=1 git commit -m '[PM] …'` for the
# actor's own, tagged commits. The recipes now declare the hat for that one commit through the variable the hat-file library
# names; MSG_OK stays for a commit the actor did not write (an import, a replay). Each offer of it in the two hooks that
# refuse says that, in one sentence, instead of five.
#   (a) kit-init.sh prints no `MSG_OK=1 git commit -m`;
#   (b) every refusal line in commit-msg and pre-commit that offers `MSG_OK=1 git commit …` carries "a commit you did not write".
# =============================================================================
case_the_printed_recipes_declare_a_hat_and_every_msg_ok_offer_states_one_condition() {
  cf_reset
  local L="kit-init prints no MSG_OK commit recipe, and every MSG_OK offer in the two refusing hooks says it is for a commit the actor did not write"
  local ki="$REAL_SCRIPTS/kit-init.sh" f n bad
  if [ ! -f "$ki" ]; then skp "$L" "kit-init.sh absent"; return; fi
  n="$(grep -c 'MSG_OK=1 git commit -m' "$ki" || true)"
  [ "${n:-0}" -eq 0 ] || cf "(a) kit-init.sh still prints $n recipe line(s) with MSG_OK=1 git commit -m"
  for f in commit-msg pre-commit; do
    [ -f "$REAL_SCRIPTS/githooks/$f" ] || { cf "(b) githooks/$f is absent"; continue; }
    bad="$(grep -v '^[[:space:]]*#' "$REAL_SCRIPTS/githooks/$f" | grep 'MSG_OK=1 git commit …' | grep -vF 'a commit you did not write' || true)"
    [ -z "$bad" ] || cf "(b) githooks/$f offers MSG_OK without the one condition: $(printf '%s' "$bad" | tr '\n' '|' | cut -c1-200)"
  done
  finish "$L"
}

# =============================================================================
# CASE — THE COMMIT-MESSAGE GUARD EXEMPTS ONLY THE SHAPES GIT AND THE HOST WRITE.
# `Merge branch x` (no quote), `Merge tag x`, an unnumbered `Merge pull request` and git's squash template all passed rule (1)
# unprefixed, because the exemption globs stopped at the second word. git quotes the branch, the tag and the ref, and a
# hosted merge names `#<number>`; a squash template is not a commit subject anyone should leave as it is.
#   (a) the shapes git writes pass;  (b) a hand-typed look-alike is refused, and so is the squash template.
# =============================================================================
case_the_exempt_subjects_are_the_shapes_git_and_the_host_write() {
  cf_reset
  local L="commit-msg exempts git's quoted merge subjects and a numbered pull-request merge, and refuses their unquoted look-alikes and the squash template"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" s rc="" hn_out=""
  if [ ! -x "$hook" ]; then skp "$L" "scripts/githooks/commit-msg absent"; teardown; return; fi
  for s in "Merge branch 'feature/x' into main" "Merge remote-tracking branch 'origin/main'" "Merge tag 'v1.2.0'" "Merge pull request #12 from a/b" "Merge commit '1f00d13cc8b29fe812a87eb45eb35c34a5ca0ee2'"; do
    _hn_commit_msg "$hook" "$s"
    [ "$rc" -eq 0 ] || cf "(a) git's own shape was refused: '$s'"
  done
  for s in "Merge branch cleanup of the board" "Merge remote-tracking branch notes" "Merge tag notes into the doc" "Merge pull request fixes" "Squashed commit of the following:"; do
    _hn_commit_msg "$hook" "$s"
    [ "$rc" -ne 0 ] || cf "(b) a look-alike subject passed the role rule: '$s'"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE PRE-COMMIT HEADER STATES THAT A CLEAN MERGE RUNS NO PRE-COMMIT HOOK.
# A merge that git completes by itself makes its commit without running pre-commit, so the hat gate and every other
# guard in the file are skipped for it; the header listed only an uncommitted change and a commit made under MSG_OK.
# Running the guard for a clean merge would refuse a trunk merged into a branch (it carries the trunk's metadata
# changes), so the limit is stated instead.
# =============================================================================
case_the_pre_commit_header_states_that_a_clean_merge_skips_it() {
  cf_reset
  local L="pre-commit's header lists a clean merge commit among the commits it does not see"
  local f="$REAL_SCRIPTS/githooks/pre-commit"
  if [ ! -f "$f" ]; then skp "$L" "githooks/pre-commit absent"; return; fi
  sed -n '1,75p' "$f" | grep -i 'clean merge' >/dev/null || cf "the header does not say a clean merge commit runs no pre-commit"
  finish "$L"
}

# =============================================================================
# CASE — THE HAT-MISMATCH WARNING NAMES THE NEXT STEP THAT APPLIES.
# The warning always told the reader to rewrite the hat file it compared against; in a linked worktree with no hat
# file of its own that file is the MAIN checkout's, belonging to another seat, and rewriting it overwrites that seat's
# declaration. When the comparison used the main checkout's file the Next: now says to declare this checkout's own, or to
# name the role for this one commit through the hat variable; when it used the checkout's own, it says rewrite it.
# =============================================================================
case_the_hat_mismatch_warning_names_the_next_step_that_applies() {
  cf_reset
  local L="a mismatch against the main checkout's hat does not tell the reader to rewrite it, and a mismatch against the checkout's own hat does"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" rel env_name leg="$SB_TMP/hn-leg" err out main
  if [ ! -x "$hook" ]; then skp "$L" "scripts/githooks/commit-msg absent"; teardown; return; fi
  rel="$(_sandbox_hat_file)"
  env_name="$(sed -n 's/^KIT_HAT_ENV="\(.*\)"$/\1/p' "$SB_WORK/scripts/lib/hat-file.sh")"
  [ -n "$rel" ] && [ -n "$env_name" ] || _fixture_die "hook-nits.sh: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL or KIT_HAT_ENV"
  publish_sandbox
  mkdir -p "$SB_WORK/$(dirname "$rel")"; printf 'Orchestrator X\n' > "$SB_WORK/$rel"
  main="$(cd "$SB_WORK" && pwd -P)"
  git -C "$SB_WORK" worktree add -q -b hn-leg "$leg" "$SB_TRUNK" >/dev/null 2>&1 || { _control_did_not_run "add a linked worktree to the sandbox"; finish "$L"; teardown; return; }
  printf '[Dev] a leg commit\n' > "$SB_TMP/hn-msg2.txt"
  err="$( cd "$leg" && env -u MSG_OK -u "$env_name" "$hook" "$SB_TMP/hn-msg2.txt" 2>&1 >/dev/null )"
  printf '%s\n' "$err" | grep -F 'Warning' >/dev/null || cf "(prereq) no warning for a [Dev] commit under an Orchestrator hat"
  printf '%s\n' "$err" | grep -F "rewrite $main/$rel" >/dev/null && cf "(a) the Next: tells the worktree to rewrite the main checkout's hat file: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$err" | grep -F "$env_name=" >/dev/null || cf "(a) the Next: does not offer the per-commit declaration $env_name=<Role>"
  mkdir -p "$leg/$(dirname "$rel")"; printf 'Orchestrator Y\n' > "$leg/$rel"
  err="$( cd "$leg" && env -u MSG_OK -u "$env_name" "$hook" "$SB_TMP/hn-msg2.txt" 2>&1 >/dev/null )"
  out="$(cd "$leg" && pwd -P)"
  printf '%s\n' "$err" | grep -F "rewrite $out/$rel" >/dev/null || cf "(b) against the checkout's own hat file the Next: does not say to rewrite it: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}
