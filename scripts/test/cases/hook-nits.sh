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
# was refused on its first agent commit with nowhere to look. The file agent-setup.sh writes carries the key, and the refusal names it.
#   (a) the settings agent-setup.sh writes for Claude Code set `attribution.commit` and `attribution.pr` to empty strings;
#   (b) the refusal's Next: line names `attribution` and the settings file it goes in.
# =============================================================================
case_the_attribution_refusal_names_the_setting_that_stops_the_trailer() {
  cf_reset
  local L="the settings agent-setup.sh writes turn the harness's commit and PR attribution off, and the trailer refusal names that setting in its Next: line"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" ex="" out rc="" hn_out="" role
  if [ ! -x "$hook" ]; then skp "$L" "scripts/githooks/commit-msg absent"; teardown; return; fi
  # THE CANONICAL EXPRESSION, byte-identical to lib/role-set.sh's _kit_role_base. FALLBACK POLICY HERE: _fixture_die (the role is
  # derived to build the message under test, so an unreadable hook leaves nothing to assert).
  role="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$hook" | head -1)"; role="${role%%|*}"
  [ -n "$role" ] || _fixture_die "hook-nits.sh: could not derive a role from the hook's ROLE_PREFIXES"
  ex="$SB_TMP/settings.json"
  ( . "$REAL_REPO_ROOT/scripts/lib/agent-form.sh" && kit_aform_text "$REAL_REPO_ROOT" claude .claude/settings.json ) > "$ex" 2>/dev/null
  if [ ! -s "$ex" ]; then
    cf "(a) scripts/lib/agent-form.sh prints no settings file for Claude Code"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); a=d.get("attribution"); assert isinstance(a,dict) and a.get("commit")=="" and a.get("pr")==""' "$ex" >/dev/null 2>&1 \
      || cf "(a) the settings do not set attribution.commit and attribution.pr to empty strings"
  else
    grep -F '"attribution"' "$ex" >/dev/null || cf "(a) the settings have no \"attribution\" key"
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
# with jq when jq is present and otherwise cuts the field out with sed and decodes it, so the case
# holds on a host with jq and on one without.
# =============================================================================
case_agent_record_reads_a_cwd_written_with_json_escapes() {
  cf_reset
  local L="agent-record.sh snapshots the tips for a cwd written with \\/ and \\u escapes, and still reads a plain one"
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
#   (a) kit-init.sh prints no `MSG_OK=1 git commit -m`; kit-upgrade.sh and kit-manifest.sh print no `MSG_OK=1 git` at all;
#   (b) every refusal line in commit-msg and pre-commit that offers `MSG_OK=1 git commit …` carries "a commit you did not write";
#   (c) every such offer, and push-retry.sh's printed replay recipe, cites the manual's paragraph;
#   (d) process/MANUAL.md carries that paragraph: what MSG_OK waives, and that it is for a commit you did not write;
#   (e) kit-init.sh's day-one recipe commits a role-tagged `init`, never a bare one that a wired hook refuses;
#   (f) the day-one recipes in README.md (the kit's own), process/GIT-HOSTING.md and process/SEED.md teach no `MSG_OK=1 git`.
# =============================================================================
case_the_printed_recipes_declare_a_hat_and_every_msg_ok_offer_states_one_condition() {
  cf_reset
  local L="kit-init, kit-upgrade, kit-manifest and the day-one documents give no MSG_OK commit recipe, kit-init's day-one recipe commits a role-tagged init, and every MSG_OK offer in the two refusing hooks says it is for a commit the actor did not write"
  local ki="$REAL_SCRIPTS/kit-init.sh" f n bad
  if [ ! -f "$ki" ]; then skp "$L" "kit-init.sh absent"; return; fi
  n="$(grep -c 'MSG_OK=1 git commit -m' "$ki" || true)"
  [ "${n:-0}" -eq 0 ] || cf "(a) kit-init.sh still prints $n recipe line(s) with MSG_OK=1 git commit -m"
  for f in kit-upgrade.sh kit-manifest.sh; do
    [ -f "$REAL_SCRIPTS/$f" ] || { cf "(a) scripts/$f is absent"; continue; }
    bad="$(grep -v '^[[:space:]]*#' "$REAL_SCRIPTS/$f" | grep 'MSG_OK=1 git' || true)"
    [ -z "$bad" ] || cf "(a) $f still prints a recipe with MSG_OK: $(printf '%s' "$bad" | tr '\n' '|' | cut -c1-200)"
  done
  for f in README.md process/GIT-HOSTING.md process/SEED.md; do
    [ -f "$REAL_REPO_ROOT/$f" ] || continue
    # a project's own README.md is not the kit's: only the one that still holds the kit's day-one recipe is read
    [ "$f" != README.md ] || grep -F '## Day one, the mechanical version' "$REAL_REPO_ROOT/$f" >/dev/null || continue
    bad="$(grep -F 'MSG_OK=1 git' "$REAL_REPO_ROOT/$f" || true)"
    [ -z "$bad" ] || cf "(f) $f teaches a recipe with MSG_OK: $(printf '%s' "$bad" | tr '\n' '|' | cut -c1-200)"
  done
  for f in commit-msg pre-commit; do
    [ -f "$REAL_SCRIPTS/githooks/$f" ] || { cf "(b) githooks/$f is absent"; continue; }
    bad="$(grep -v '^[[:space:]]*#' "$REAL_SCRIPTS/githooks/$f" | grep 'MSG_OK=1 git commit …' | grep -vF 'a commit you did not write' || true)"
    [ -z "$bad" ] || cf "(b) githooks/$f offers MSG_OK without the one condition: $(printf '%s' "$bad" | tr '\n' '|' | cut -c1-200)"
    bad="$(grep -v '^[[:space:]]*#' "$REAL_SCRIPTS/githooks/$f" | grep 'MSG_OK=1 git commit …' | grep -vF 'process/MANUAL.md' || true)"
    [ -z "$bad" ] || cf "(c) githooks/$f offers MSG_OK without citing the manual's paragraph: $(printf '%s' "$bad" | tr '\n' '|' | cut -c1-200)"
  done
  grep -F "commit -m 'init'" "$ki" >/dev/null && cf "(e) kit-init.sh's day-one recipe commits 'init' with no role tag or hat, which a wired hook refuses"
  grep -E "commit -m '\[[^]]*\] init'" "$ki" >/dev/null || cf "(e) kit-init.sh's day-one recipe does not commit a role-tagged init"
  grep -F 'process/MANUAL.md' "$REAL_SCRIPTS/lib/push-retry.sh" >/dev/null || cf "(c) push-retry.sh's printed MSG_OK recipe does not cite the manual's paragraph"
  grep -F 'MSG_OK=1' "$REAL_REPO_ROOT/process/MANUAL.md" >/dev/null || cf "(d) process/MANUAL.md has no paragraph on MSG_OK: the offers cite a home that does not exist"
  grep -F 'you did not write' "$REAL_REPO_ROOT/process/MANUAL.md" >/dev/null || cf "(d) the manual's MSG_OK paragraph does not say it is for a commit you did not write"
  finish "$L"
}

# =============================================================================
# CASE — THE DAY-ONE COMMAND BLOCKS HOLD NO REMARK.
# A person pastes them into an interactive zsh, which reads no `#` as a comment: `git init -b main   # name it` made no
# repository. Every sh, bash or unmarked block of the sections a person sets up from holds no word that starts with `#`.
# A section is read from its heading to the next heading of its level or above; a section with no block is a failure of the
# reader, except in a README.md that is no longer the kit's.
# =============================================================================
_day_one_blocks() {   # <file> <heading prefix> — "N<TAB>blocks" last, "R<TAB>line<TAB>text" for each remark
  awk -v h="$2" '
    /^ *```/ { if (!fence) { fence = 1; info = $0; sub(/^ *```/, "", info); if (on) { shell = (info ~ /^(sh|bash)?[ \t]*$/); n += shell } } else { fence = 0; shell = 0 } next }
    !fence && /^#+ / { match($0, /^#+/); if (on && RLENGTH <= lvl) on = 0; if (index($0, h) == 1) { on = 1; lvl = RLENGTH } }
    on && shell && /(^|[ \t])#/ { printf "R\t%d\t%s\n", FNR, $0 }
    END { printf "N\t%d\n", n }' "$1"
}
case_the_day_one_command_blocks_hold_no_remark() {
  cf_reset
  local L="no command block a person sets a project up from (README.md, GIT-HOSTING § 3 and § 4.3, SEED step 2, MODULES § Using a module, EXTRACTION § 1.3) holds a remark, which an interactive zsh reads as arguments"
  local f h got t='```'
  while IFS='|' read -r f h; do
    [ -f "$REAL_REPO_ROOT/$f" ] || { cf "$f is absent"; continue; }
    [ "$f" != README.md ] || grep -F '## Day one, the mechanical version' "$REAL_REPO_ROOT/$f" >/dev/null || continue
    got="$(_day_one_blocks "$REAL_REPO_ROOT/$f" "$h")"
    case "$got" in *"N"$'\t'"0") cf "$f: no command block read under \"$h\": the heading or the block moved, so nothing here is checked" ;; esac
    ! grep '^R' <<< "$got" >/dev/null || cf "$f holds a remark in a command block: $(grep '^R' <<< "$got" | cut -f2- | head -3 | tr '\t\n' ' |' | cut -c1-240). Put it in the prose above the block"
  done <<'DAY_ONE_EOF'
README.md|## Install
README.md|## Day one, the mechanical version
process/GIT-HOSTING.md|## 3.
process/GIT-HOSTING.md|### 4.3
process/SEED.md|## Step 2, in full
process/MODULES.md|## Using a module
process/EXTRACTION.md|### 1.3
DAY_ONE_EOF
  # The reader itself: it finds a remark, and passes a `#` inside a word, another kind of block, and the next section.
  got="$(printf '%s\n' '## A' "${t}sh" 'git init   # name it' 'echo a#b' "$t" "${t}markdown" '# a title' "$t" '## B' "$t" '# later' "$t" | _day_one_blocks - '## A' | tr '\t\n' ' |')"
  [ "$got" = "R 3 git init   # name it|N 1|" ] || cf "(instrument) the reader gave [$got] on the control page"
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
  for s in "Merge branch 'feature/x' into main" "Merge remote-tracking branch 'origin/main'" "Merge tag 'v1.2.0'" "Merge pull request #12 from a/b" "Merge commit '1f00d13cc8b29fe812a87eb45eb35c34a5ca0ee2'" "Reapply \"Revert \"x\"\""; do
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
  mkdir -p "$SB_WORK/$(dirname "$rel")"; printf 'PM X\n' > "$SB_WORK/$rel"
  main="$(cd "$SB_WORK" && pwd -P)"
  git -C "$SB_WORK" worktree add -q -b hn-leg "$leg" "$SB_TRUNK" >/dev/null 2>&1 || { _control_did_not_run "add a linked worktree to the sandbox"; finish "$L"; teardown; return; }
  printf '[Dev] a leg commit\n' > "$SB_TMP/hn-msg2.txt"
  err="$( cd "$leg" && env -u MSG_OK -u "$env_name" "$hook" "$SB_TMP/hn-msg2.txt" 2>&1 >/dev/null )"
  printf '%s\n' "$err" | grep -F 'Warning' >/dev/null || cf "(prereq) no warning for a [Dev] commit under a PM hat"
  printf '%s\n' "$err" | grep -F "rewrite $main/$rel" >/dev/null && cf "(a) the Next: tells the worktree to rewrite the main checkout's hat file: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$err" | grep -F "$env_name=" >/dev/null || cf "(a) the Next: does not offer the per-commit declaration $env_name=<Role>"
  mkdir -p "$leg/$(dirname "$rel")"; printf 'PM Y\n' > "$leg/$rel"
  err="$( cd "$leg" && env -u MSG_OK -u "$env_name" "$hook" "$SB_TMP/hn-msg2.txt" 2>&1 >/dev/null )"
  out="$(cd "$leg" && pwd -P)"
  printf '%s\n' "$err" | grep -F "rewrite $out/$rel" >/dev/null || cf "(b) against the checkout's own hat file the Next: does not say to rewrite it: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — UNDER AN ORCHESTRATOR HAT, A DISPATCHED LEG'S OWN TAG DRAWS NO WARNING.
# A dispatched leg declares no hat and inherits the seat's, then tags its work for its own role, so every leg's commit of an
# orchestrated run took the tag-versus-hat warning, and the only cheap silencer was the per-commit declaration the role gate
# reserves for scripts. The hook now stays silent under an Orchestrator hat for exactly the tags such a seat dispatches (its
# runners and leaf workers), and exits 0 on each:
#   (a) [Dev], (b) [QA], (c) [PM], (e) [Refactorer] under `Orchestrator`, and (d) [Dev] under `orchestrator` (case folded), draw
#   no warning; (e2) [Architect] and (e3) [UIDesigner] under `Orchestrator`, tags no seat dispatches, still warn; (f) [Orchestrator]
#   under it is silent, as a match always was; (g) [Dev] under a PM hat and (h) [Orchestrator] under a Dev hat still warn; (i) the
#   replay and the waiver stay silent on a tag that would warn.
# =============================================================================
case_the_hat_mismatch_warning_is_silent_for_a_dispatched_legs_tag_under_an_orchestrator_hat() {
  cf_reset
  local L="under an Orchestrator hat the hook is silent, exit 0, for [Dev], [QA], [PM] and [Refactorer] and warns for a tag no seat dispatches; under any other hat a differing tag warns"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" rel env_name err row hat tag want rc
  if [ ! -x "$hook" ]; then skp "$L" "scripts/githooks/commit-msg absent"; teardown; return; fi
  rel="$(_sandbox_hat_file)"
  env_name="$(sed -n 's/^KIT_HAT_ENV="\(.*\)"$/\1/p' "$SB_WORK/scripts/lib/hat-file.sh")"
  [ -n "$rel" ] && [ -n "$env_name" ] || _fixture_die "hook-nits.sh: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL or KIT_HAT_ENV"
  publish_sandbox
  mkdir -p "$SB_WORK/$(dirname "$rel")"
  # <row>|<hat line>|<tag>|<warn or quiet>
  for row in "a|Orchestrator seat|Dev|quiet" "b|Orchestrator seat|QA|quiet" "c|Orchestrator seat|PM|quiet" "d|orchestrator seat|Dev|quiet" \
             "e|Orchestrator seat|Refactorer|quiet" "e2|Orchestrator seat|Architect|warn" \
             "e3|Orchestrator seat|UIDesigner|warn" "f|Orchestrator seat|Orchestrator|quiet" "g|PM seat|Dev|warn" "h|Dev seat|Orchestrator|warn"; do
    IFS='|' read -r row hat tag want <<< "$row"
    printf '%s\n' "$hat" > "$SB_WORK/$rel"
    printf '[%s] a commit\n' "$tag" > "$SB_TMP/hn-dl.txt"
    err="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_REPLAY -u "$env_name" "$hook" "$SB_TMP/hn-dl.txt" 2>&1 >/dev/null )" && rc=0 || rc=$?
    [ "$rc" -eq 0 ] || cf "($row) [$tag] under the hat '$hat' exited $rc: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-200)"
    case "$want:$err" in
      quiet:*Warning*) cf "($row) [$tag] under the hat '$hat' warned: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-200)" ;;
      warn:*Warning*"[$tag]"*) : ;;
      warn:*) cf "($row) [$tag] under the hat '$hat' drew no warning" ;;
    esac
  done
  printf 'Orchestrator seat\n' > "$SB_WORK/$rel"
  printf '[Architect] a replayed commit\n' > "$SB_TMP/hn-dl.txt"
  err="$( cd "$SB_WORK" && env -u MSG_OK -u "$env_name" KIT_REPLAY=1 "$hook" "$SB_TMP/hn-dl.txt" 2>&1 >/dev/null )"
  case "$err" in *Warning*) cf "(i) a replayed commit warned: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-200)" ;; esac
  printf 'none — an operator waiver\n' > "$SB_WORK/$rel"
  err="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_REPLAY -u "$env_name" "$hook" "$SB_TMP/hn-dl.txt" 2>&1 >/dev/null )"
  case "$err" in *Warning*) cf "(i) the operator waiver warned: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-200)" ;; esac
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE DRIFT SCAN EXEMPTS THE SUBJECTS THE COMMIT HOOK EXEMPTS, FROM ONE FUNCTION, AND NO OTHERS.
# check-board.sh arm [e] kept its own list of git's subjects "mirroring commit-msg's", and the two had drifted: the scan still
# exempted the unquoted `Merge branch x` shapes and git's squash template that the hook refuses, so a hand-typed subject passed the
# hook's neighbour and was never reported. Both now ask lib/attrib-trailer.sh's kit_subject_exemption, which holds the only list.
#   (a) a quoted merge subject is not reported; an unquoted look-alike and the squash template are;
#   (b) neither script carries a second copy of the merge shapes, and both call the function.
# =============================================================================
case_the_drift_scan_reads_the_commit_hooks_exemptions_from_one_function() {
  cf_reset
  local L="check-board arm [e] reports an unquoted merge subject and git's squash template, passes the quoted merge, and neither script carries a second list"
  make_sandbox
  local hook="$SB_WORK/scripts/githooks/commit-msg" cbs="$SB_WORK/scripts/check-board.sh" out f
  [ -f "$hook" ] && [ -f "$cbs" ] || _fixture_die "case_the_drift_scan_reads_the_commit_hooks_exemptions_from_one_function: the sandbox ships no commit-msg hook or no check-board.sh"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -q -m "init" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "[PM] a properly prefixed landing" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "Merge branch 'feature/x' into main" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "Merge branch cleanup of the board" >/dev/null 2>&1
  sbcommit -q --allow-empty -m "Squashed commit of the following:" >/dev/null 2>&1
  publish_sandbox
  out="$(cb_run)"
  printf '%s\n' "$out" | grep -F 'subject lacks a [Role] prefix: Merge branch cleanup of the board' >/dev/null \
    || cf "(a) an unquoted 'Merge branch cleanup …' subject was not reported: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'subject lacks a [Role] prefix: Squashed commit of the following:' >/dev/null \
    || cf "(a) git's squash template was not reported"
  printf '%s\n' "$out" | grep -F "subject lacks a [Role] prefix: Merge branch 'feature/x'" >/dev/null \
    && cf "(a) a quoted merge subject was reported: the scan is narrower than the hook"
  for f in "$hook" "$cbs"; do
    grep -F '"Merge remote-tracking branch' "$f" >/dev/null && cf "(b) $(basename "$f") still carries its own list of merge shapes"
    grep -F 'kit_subject_exemption' "$f" >/dev/null || cf "(b) $(basename "$f") does not call kit_subject_exemption"
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — AN EMPTY HAT FILE DECLARES NO HAT.
# Both gates tested only that the hat file exists, so `: > .kit/session-role` opened the editor gate and the commit gate with no
# role behind them. A file with no non-blank character is now the same as no file, and the refusal says the file is empty, with the
# Next: that already says how to declare one. A declaration that has text, the operator's waiver included, still passes.
#   (a) require-role.sh blocks (exit 2) on a zero-byte and a blank-lines-only file, naming it empty; passes a role line and the waiver;
#   (b) pre-commit refuses the same two, naming it empty, and does not call a role line or the waiver undeclared.
# =============================================================================
case_an_empty_hat_file_declares_no_hat() {
  cf_reset
  local L="require-role.sh and pre-commit refuse an empty or whitespace-only hat file, naming it empty, and pass a declared role and the operator waiver"
  make_sandbox
  local rr="$SB_WORK/scripts/hooks/require-role.sh" pc="$SB_WORK/scripts/githooks/pre-commit" rel row want body out rc payload
  if [ ! -x "$rr" ] || [ ! -x "$pc" ]; then skp "$L" "require-role.sh or pre-commit absent"; teardown; return; fi
  rel="$(_sandbox_hat_file)"
  [ -n "$rel" ] || _fixture_die "hook-nits.sh: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL"
  publish_sandbox
  payload="$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/x.txt"},"cwd":"%s"}' "$SB_WORK" "$SB_WORK")"
  echo x >> "$SB_WORK/ARCHIVE.md"; git -C "$SB_WORK" add ARCHIVE.md
  for row in 'zero-byte:block' 'blank-lines:block' 'role:allow' 'waiver:allow'; do
    want="${row##*:}"
    mkdir -p "$SB_WORK/$(dirname "$rel")"
    case "${row%%:*}" in
      zero-byte)   : > "$SB_WORK/$rel" ;;
      blank-lines) printf ' \n\t\n\n' > "$SB_WORK/$rel" ;;
      role)        printf 'Dev SBX-001\n' > "$SB_WORK/$rel" ;;
      waiver)      printf 'none — operator override: a test\n' > "$SB_WORK/$rel" ;;
    esac
    rc=0; out="$(printf '%s' "$payload" | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)" || rc=$?
    if [ "$want" = block ]; then
      [ "$rc" -eq 2 ] || cf "(a) ${row%%:*}: require-role.sh exited $rc, want 2"
      printf '%s\n' "$out" | grep -F 'empty' >/dev/null || cf "(a) ${row%%:*}: the refusal does not say the hat file is empty: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    else
      [ "$rc" -eq 0 ] || cf "(a) ${row%%:*}: require-role.sh refused a declared hat (exit $rc): $out"
    fi
    rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT "$pc" 2>&1 )" || rc=$?
    if [ "$want" = block ]; then
      [ "$rc" -ne 0 ] || cf "(b) ${row%%:*}: pre-commit accepted a commit under an empty hat file"
      printf '%s\n' "$out" | grep -F 'empty' >/dev/null || cf "(b) ${row%%:*}: the refusal does not say the hat file is empty: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    else
      printf '%s\n' "$out" | grep -F 'no hat is declared' >/dev/null && cf "(b) ${row%%:*}: pre-commit called a declared hat undeclared: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    fi
  done
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A SECOND SESSION'S START SAYS WHICH HAT IT CLEARED, AND THE NO-HAT REFUSALS NAME THAT CAUSE.
# The hat file is one per checkout, and session-start.sh cannot tell a session started beside a live one from a successor:
# the second session's start deleted the first one's declaration in silence, and the first session's next commit or edit was
# refused with a Next that said only to declare a hat (which then took the second one's). The start still clears the file
# (a declaration does not outlive its session); it now says what it cleared, and the two refusals name the cause and the route.
#   (a) a start over `PM board` prints the cleared hat and the worktree route, and the file is gone; (b) over a blank file and
#   (c) over no file it prints no such line; (d) a resume keeps the file and prints nothing;
#   (e) pre-commit with no hat file names another session's start and `git worktree add`; (f) with an empty one it does not;
#   (g) require-role.sh with no hat file names them; (h) with an empty one it does not.
#   (l) a dispatched leg (agent_id in the payload) with an empty hat file and (m) with none is sent to its seat, which declares
#   the hat, and is never told to write the file (role-gate.md § 2: a leg declares no hat); (n) an agent_id nested in
#   tool_input is not the payload's, so no leg (the first parser that reads the payload answers; needs jq or python3).
# =============================================================================
case_a_second_sessions_start_says_which_hat_it_cleared_and_the_no_hat_refusals_name_that_cause() {
  cf_reset
  local L="session-start.sh prints the hat it clears and the worktree route, and still deletes the file (a CR or a future mtime printing neither a CR nor an age); pre-commit's and require-role.sh's no-hat refusals name another session's start and a worktree each when the file is absent, and not when it is empty; a dispatched leg's refusal sends it to its seat instead; and the sequence itself: a second start in a declared checkout, then the first session's commit"
  make_sandbox
  local hook="$SB_WORK/scripts/hooks/session-start.sh" rr="$SB_WORK/scripts/hooks/require-role.sh" pc="$SB_WORK/scripts/githooks/pre-commit"
  local rel root="$SB_TMP/hn-2s" out rc payload leg row cause='another session started in this checkout'
  if [ ! -f "$hook" ] || [ ! -x "$rr" ] || [ ! -x "$pc" ]; then skp "$L" "session-start.sh, require-role.sh or pre-commit absent"; teardown; return; fi
  rel="$(_sandbox_hat_file)"
  [ -n "$rel" ] || _fixture_die "hook-nits.sh: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL"
  mkdir -p "$root/scripts/lib" "$root/$(dirname "$rel")"; cp "$SB_WORK/scripts/lib/hat-file.sh" "$root/scripts/lib/hat-file.sh"
  _hn_start() { printf '{"session_id":"%s","source":"%s"}\n' "$1" "$2" | CLAUDE_PROJECT_DIR="$root" bash "$hook" 2>&1; }
  printf 'PM board\n' > "$root/$rel"
  out="$(_hn_start bbbb startup)"
  case "$out" in *'cleared the hat `PM board`'*'git worktree add'*'role-gate.md § 2'*) : ;; *) cf "(a) a start over a declared hat did not say which it cleared and the worktree route: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  [ ! -e "$root/$rel" ] || cf "(a) the hat file survived a fresh start (a declaration must not outlive its session)"
  printf ' \n\n' > "$root/$rel"
  out="$(_hn_start cccc startup)"
  case "$out" in *cleared*) cf "(b) a start over a blank hat file said it cleared a hat: $out" ;; esac
  [ ! -e "$root/$rel" ] || cf "(b) a blank hat file survived a fresh start"
  out="$(_hn_start dddd startup)"
  case "$out" in *cleared*) cf "(c) a start with no hat file said it cleared a hat: $out" ;; esac
  printf 'Dev X\n' > "$root/$rel"
  out="$(_hn_start dddd resume)"
  case "$out" in *cleared*) cf "(d) a resume said it cleared a hat: $out" ;; esac
  [ -e "$root/$rel" ] || cf "(d) a resume cleared the hat file"
  printf 'Dev Y\r\n' > "$root/$rel"
  out="$(_hn_start eeee startup)"
  case "$out" in *'cleared the hat `Dev Y` declared'*) : ;; *) cf "(i) a CRLF hat file's Note does not name the hat without its CR: $(printf '%s' "$out" | tr '\r\n' '^|' | cut -c1-300)" ;; esac
  printf 'Dev Z\n' > "$root/$rel"; touch -t 203001010000 "$root/$rel"
  out="$(_hn_start ffff startup)"
  case "$out" in *'cleared the hat `Dev Z`'*) : ;; *) cf "(j) a start over a future-dated hat file did not say which it cleared: $out" ;; esac
  case "$out" in *' ago'*) cf "(j) a future-dated hat file's Note printed an age: $out" ;; esac
  publish_sandbox
  payload="$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/x.txt"},"cwd":"%s"}' "$SB_WORK" "$SB_WORK")"
  echo x >> "$SB_WORK/ARCHIVE.md"; git -C "$SB_WORK" add ARCHIVE.md
  rm -f "$SB_WORK/$rel"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT "$pc" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(e) pre-commit accepted a commit with no hat file"
  case "$out" in *"$cause"*'git worktree add'*) : ;; *) cf "(e) pre-commit's no-hat refusal does not name another session's start and a worktree each: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  rc=0; out="$(printf '%s' "$payload" | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)" || rc=$?
  [ "$rc" -eq 2 ] || cf "(g) require-role.sh exited $rc with no hat file, want 2"
  case "$out" in *"$cause"*'git worktree add'*) : ;; *) cf "(g) require-role.sh's no-hat refusal does not name another session's start and a worktree each: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  case "$out" in *"write $rel with a single line"*) : ;; *) cf "(g) control: a payload with no agent_id was not told to write $rel" ;; esac
  case "$out" in *'dispatched leg'*) cf "(g) control: a payload with no agent_id was called a dispatched leg" ;; esac
  mkdir -p "$SB_WORK/$(dirname "$rel")"; : > "$SB_WORK/$rel"
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT "$pc" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(f) pre-commit accepted a commit under an empty hat file"
  case "$out" in *"$cause"*) cf "(f) pre-commit named another session's start for an empty hat file, which no start leaves" ;; esac
  rc=0; out="$(printf '%s' "$payload" | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)" || rc=$?
  [ "$rc" -eq 2 ] || cf "(h) require-role.sh exited $rc with an empty hat file, want 2"
  case "$out" in *"$cause"*) cf "(h) require-role.sh named another session's start for an empty hat file, which no start leaves" ;; esac
  leg="$(printf '{"agent_id":"leg-1","tool_name":"Write","tool_input":{"file_path":"%s/x.txt"},"cwd":"%s"}' "$SB_WORK" "$SB_WORK")"
  for row in l:empty m:absent; do
    [ "${row#*:}" = empty ] || rm -f "$SB_WORK/$rel"
    rc=0; out="$(printf '%s' "$leg" | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)" || rc=$?
    [ "$rc" -eq 2 ] || cf "(${row%%:*}) require-role.sh exited $rc for a leg with an ${row#*:} hat file, want 2"
    case "$out" in *'dispatched leg'*'the seat declares the hat'*) : ;; *) cf "(${row%%:*}) a leg's no-hat refusal (${row#*:} hat file) does not send it to its seat: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    case "$out" in *"write $rel with a single line"*|*"$cause"*) cf "(${row%%:*}) a leg's no-hat refusal (${row#*:} hat file) tells it to write the hat file or names another session's start" ;; esac
  done
  if command -v jq >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then   # (n) reads with a parser; with none, the grep finds any key
    rc=0; out="$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/x.txt","agent_id":"leg-1"},"cwd":"%s"}' "$SB_WORK" "$SB_WORK" \
      | env CLAUDE_PROJECT_DIR="$SB_WORK" "$rr" 2>&1)" || rc=$?
    [ "$rc" -eq 2 ] || cf "(n) require-role.sh exited $rc for a payload with a nested agent_id, want 2"
    case "$out" in *'dispatched leg'*) cf "(n) an agent_id nested in tool_input, not the payload's own, was read as a dispatched leg" ;; esac
  fi
  # (k) the sequence itself, in one checkout: A starts and declares, B starts (clearing it), A commits
  rm -f "$SB_WORK/$rel"
  printf '{"session_id":"aaaa","source":"startup"}\n' | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$SB_WORK/scripts/hooks/session-start.sh" >/dev/null 2>&1
  printf 'Dev A\n' > "$SB_WORK/$rel"
  out="$(printf '{"session_id":"bbbb","source":"startup"}\n' | CLAUDE_PROJECT_DIR="$SB_WORK" bash "$SB_WORK/scripts/hooks/session-start.sh" 2>&1)"
  case "$out" in *'cleared the hat `Dev A`'*'git worktree add'*) : ;; *) cf "(k) B's start in A's checkout did not say it cleared A's hat: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  rc=0; out="$( cd "$SB_WORK" && env -u MSG_OK -u KIT_COMMIT_HAT "$pc" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(k) A's commit passed after B's start cleared its hat"
  case "$out" in *"$cause"*'git worktree add'*) : ;; *) cf "(k) A's refusal after B's start does not name another session's start and a worktree each: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
  finish "$L"
  teardown
}
