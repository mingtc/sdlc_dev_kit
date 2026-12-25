# KIT-CLASS: MIXED — self-test harness, the dispatched leg: its brief, its report, its vocabularies. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/legs.sh — sourced by scripts/test/run.sh, never run on its own.
# The kit ships no batch runner: the Orchestrator sends process/templates/leg-brief.template.md and
# reads the reply. These cases read the texts that a leg and its dispatcher read.
# =============================================================================
_LG_BRIEF='process/templates/leg-brief.template.md'

# One token per line, sorted. Scoped to the ratifying TABLE, not to the section.
_verdict_tokens_manual() {  # <path to MANUAL.md>
  awk '
    /^[[:space:]]*\|[[:space:]]*Verdict[[:space:]]*\|[[:space:]]*Token[[:space:]]*\|/ { intab=1; next }
    intab && /^[[:space:]]*\|[[:space:]]*-+/ { next }
    intab && /^[[:space:]]*\|/ { if (match($0, /`[A-Z_]+`/)) print substr($0, RSTART+1, RLENGTH-2); next }
    intab { intab=0 }
  ' "$1" | sort
}

# _lg_outcomes_manual <MANUAL.md> — the outcome tokens of the ratifying table, one per line, sorted.
_lg_outcomes_manual() {
  awk '
    /^\|[[:space:]]*Outcome[[:space:]]*\|[[:space:]]*Composed from/ { intab = 1; next }
    intab && /^\|[[:space:]]*-+/ { next }
    intab && /^\|/ { if (match($0, /`[A-Z_]+`/)) print substr($0, RSTART + 1, RLENGTH - 2); next }
    intab { exit }' "$1" | sort
}

# _lg_section <file> <heading text> — the lines of one `## ` section, its heading left out; fenced lines are read as text.
_lg_section() { LG_H="## $2" awk '$0 == ENVIRON["LG_H"] { on = 1; next } on && /^## / { exit } on' "$1"; }

# _lg_verdicts_brief <brief> — the tokens the QA leg is given for `verdict`: the backticked capitals of the sentence that opens Fields: `verdict`.
_lg_verdicts_brief() {
  _lg_section "$1" 'QA leg' | sed -n 's/^Fields: `verdict`\([^;]*\);.*/\1/p' | grep -oE '`[A-Z_]+`' | tr -d '`' | sort
}

# _lg_tokens <file>... — every word of a text shaped like a verdict or an outcome.
_lg_tokens() {
  cat "$@" | grep -oE '(^|[^A-Za-z_])(PASS_[A-Z_]+|FAIL_[A-Z_]+|FAILED_[A-Z_]+|PARK_[A-Z_]+|PARKED_[A-Z_]+|LANDED|LAND_[A-Z_]+|LEG_[A-Z_]+|BLOCKED_[A-Z_]+|NO_VERDICT|HUMAN_NEEDED)' \
    | sed 's/^[^A-Z]*//' | sort -u
}

# =============================================================================
# CASE — THE VERDICT AND OUTCOME VOCABULARIES HAVE ONE AUTHORING SITE, AND THE LEG'S TEXTS PROJECT IT.
#
# MANUAL § The Dev → QA handoff, step 6, ratifies the verdicts and § The RUN-OUTCOME vocabulary the outcomes.
#   (a) the brief's `verdict` field gives QA exactly the ratified verdicts: a bare FAIL is not one;
#   (b) no brief, skill, role doc or report template uses a verdict or an outcome that neither table holds.
# Both sides are read from the files. CONTROLS: a verdict struck from a copy of the brief is named as missing; an
# invented outcome in a copy of the skill is named; a corrupted table header changes the extraction.
# =============================================================================
case_verdict_enum_projection() {
  cf_reset
  local L="the verdict and outcome vocabularies: one authoring site, projected by the leg's texts"
  local r="$REAL_REPO_ROOT" manual="$REAL_REPO_ROOT/process/MANUAL.md" brief="$REAL_REPO_ROOT/$_LG_BRIEF" ratified outcomes got f t d texts=()
  [ -f "$manual" ] || { skp "$L" "process/MANUAL.md absent"; return; }
  [ -f "$brief" ] || { cf "$_LG_BRIEF is absent: a leg has no brief"; finish "$L"; return; }
  ratified="$(_verdict_tokens_manual "$manual")"; outcomes="$(_lg_outcomes_manual "$manual")"
  printf '%s\n' "$ratified" | grep -x 'PASS_AC_CORRECTED' >/dev/null || cf "(instrument) the ratified verdicts do not hold PASS_AC_CORRECTED: [$ratified]"
  printf '%s\n' "$outcomes" | grep -x 'PARK_UNVERIFIED' >/dev/null || cf "(instrument) the ratified outcomes do not hold PARK_UNVERIFIED: [$outcomes]"

  got="$(_lg_verdicts_brief "$brief")"
  [ "$got" = "$ratified" ] || cf "(a) the QA leg's verdict field gives [$(printf '%s' "$got" | tr '\n' ' ')], and MANUAL ratifies [$(printf '%s' "$ratified" | tr '\n' ' ')]"

  for f in "$_LG_BRIEF" .claude/skills/orchestrate/SKILL.md .claude/roles/orchestrator.md .claude/roles/qa.md process/templates/run-report.template.md process/doctrine/orchestration.md; do
    [ -f "$r/$f" ] && texts+=("$r/$f")
  done
  [ "${#texts[@]}" -ge 5 ] || cf "(instrument) only ${#texts[@]} text(s) were read for (b)"
  _lg_strays() { _lg_tokens "$@" | while IFS= read -r t; do printf '%s\n%s\n' "$ratified" "$outcomes" | grep -xF "$t" >/dev/null || printf '%s ' "$t"; done; }
  got="$(_lg_strays "${texts[@]}")"
  [ -z "$got" ] || cf "(b) a text uses a verdict or an outcome MANUAL does not ratify: $got"

  d="$(mktemp -d)"; _scratch_register "$d"
  sed 's/`FAIL_REGRESSION`//' "$brief" > "$d/b.md"
  [ "$(_lg_verdicts_brief "$d/b.md")" != "$ratified" ] || cf "(control) a verdict struck from the brief's field was not noticed"
  { cat "$r/.claude/skills/orchestrate/SKILL.md"; echo 'record `PARKED_MAYBE`'; } > "$d/s.md"
  _lg_strays "$d/s.md" | grep -F 'PARKED_MAYBE' >/dev/null || cf "(control) an invented outcome was not named"
  sed 's/|[[:space:]]*Verdict[[:space:]]*|[[:space:]]*Token[[:space:]]*|/| Xerdict | Xoken |/' "$manual" > "$d/m.md"
  [ "$(_verdict_tokens_manual "$d/m.md")" != "$ratified" ] || cf "(control) a corrupted table header did not change the extraction"
  rm -rf "$d"; unset -f _lg_strays
  finish "MANUAL ratifies the verdicts and the outcomes; the QA leg's brief gives exactly those verdicts, and ${#texts[@]} texts use no other token (each extractor ablation-proven)"
}

# _lg_parts — the parts a dispatch must carry, one per line: <file>;<section, empty for the whole file>;<text it must hold>;<what is lost without it>.
_lg_parts() {
  cat <<'LG_PARTS_EOF'
B;The message;Card: <PREFIX>-NNN, <title>;the card's id and title
B;The message;on branch <branch>;the branch
B;The message;Trunk: <remote>/<trunk>;the remote and the trunk
B;The message;fix: <each unmet AC and QA's notes, as written>;the findings of a fix round
B;The message;Tier: <1 | 2 | 3>;the tier
B;The message;Waits for:;the cards it depends on
B;The message;Binding gates:;the binding gates
B;The message;Pinned output:;the pinned paths
B;The message;Landing: <land on PASS: <why> | hold;the sign-off, with its reason
B;The message;live-resource rules;the live-resource rules
B;The message;is not dispatched;the refusal of a card with no id, title or branch
B;Every leg;start no subagent;the leaf rule
B;Every leg;Read AGENTS.md first, then your role doc and the card;the read order
B;Every leg;a sub-agent declares none;the inherited hat
B;Every leg;a separate session declares its own, in its own worktree;the hat of a leg that is no sub-agent
B;Every leg;`git switch --detach`;the branch freed for the next leg
B;Every leg;`git worktree remove <path>`;the branch a worktree holds
B;Every leg;no AI co-author trailer;the commit rule
B;Every leg;The project's pinned output;the zero-drift rule
B;Every leg;§ The leg-report contract;the report contract
B;Every leg;`observed`;the observed claims
B;Every leg;`inferred`;the inferred claims
B;Every leg;`not_checked`;the unchecked claims
B;Every leg;`children: none`;the settled reply
B;Dev leg;`→ qa_complete` commit is on the trunk;the dependency check
B;Dev leg;`git switch --no-track -c <branch> <remote>/<trunk>`;the branch from the remote trunk
B;Dev leg;`git switch <branch>`, never recreated;the branch an earlier round left
B;Dev leg;the same branch;the fix round's branch
B;Dev leg;say in `## Blocker` why it stays;the branch a park leaves
B;Dev leg;`./scripts/verify.sh` green;the gate before the handoff
B;Dev leg;push the branch, move the card to `dev_complete`;the push and the board move, which are the leg's
B;Dev leg;`status`;the status field
B;Dev leg;`branch`;the branch field
B;Dev leg;`summary`;the summary field
B;Dev leg;`test_evidence`;the test evidence field
B;Dev leg;`deviations`;the deviations field
B;QA leg;fix no code;the reviewer's bound
B;QA leg;a diff that matched none did NOT RUN;the empty zero-drift match
B;QA leg;`./scripts/finish-pr.sh <PREFIX>-NNN`;the landing route
B;QA leg;Otherwise no `finish-pr.sh` and no merge by hand;the held landing, also with no Landing line
B;QA leg;`landing` (`landed`, `deferred` or `not_applicable`);the landing field
B;QA leg;`ac_walk`;the AC walk field
B;QA leg;`gate_evidence`;the gate evidence field
B;QA leg;`unmet_ac`;the unmet AC field
B;QA leg;`post_merge_gate`;the landing's own gate reading
B;QA leg;`premise_refuted`;the refuted premise
B;QA leg;`precondition_failure`;the reply when no verdict can be formed
B;QA leg;a PASS with nothing `observed` is no verdict;the promotion rule
B;Park review;Placement:;the park walk's placement check
B;Park review;Findings:;the park walk's findings check
B;Park review;Residue:;the park walk's residue check
B;Park review;Contradiction:;the park walk's contradiction check
B;Park review;Gates:;the park walk's gates check
B;Park review;do not fix it or park it again;the park reviewer's bound
B;Park review;`landing: not_applicable`;the park's landing
B;Park review;`park_walk`;the park walk field
B;Park review;`unmet`;what makes the park untrue
S;;as your agent;how a leg is started, with no tool named
S;;process/templates/leg-brief.template.md;the brief itself
S;;one fix round;the fix round and its bound
S;;a second FAIL → `PARK_UNVERIFIED`;the review of a park
S;;is skipped, and the report names it;the skip behind a parked card
S;;Nothing but you enforces this step;what no script checks any more
S;;whether a PASS lands;the sign-off no script asks for
S;;in a worktree of its own;the checkout of a leg that is a separate session
S;;or a fix Dev that answers `blocked`, is `FAILED_AFTER_FIX_ROUND`;the fix round Dev could not finish
S;;Name the model and effort of a leg;a leg with no worker type
LG_PARTS_EOF
}
# _lg_missing <root> — the parts that <root>'s brief and orchestrate skill do not hold.
_lg_missing() {
  local w sec txt what f body
  while IFS=';' read -r w sec txt what; do
    [ -n "$w" ] || continue
    case "$w" in B) f="$1/$_LG_BRIEF" ;; *) f="$1/.claude/skills/orchestrate/SKILL.md" ;; esac
    if [ -n "$sec" ]; then body="$(_lg_section "$f" "$sec" 2>/dev/null)"; else body="$(cat "$f" 2>/dev/null)"; fi
    printf '%s\n' "$body" | tr '\n' ' ' | tr -s ' ' | grep -F -- "$txt" >/dev/null || echo "${sec:-the orchestrate skill} lost $what ('$txt')"
  done <<LG_MISS_EOF
$(_lg_parts)
LG_MISS_EOF
}

# =============================================================================
# CASE — THE LEG BRIEF AND THE ORCHESTRATE SKILL HOLD EVERY PART THE BATCH RUNNERS HELD.
#
# The list (_lg_parts) was taken from the two runners before they went: their prompts, the fields their reply schemas
# required, and the outcomes they decided. PRESENCE ONLY: a part that is there and wrong is not noticed.
# CONTROL: with each line of the brief's Fields paragraphs struck in turn, and the skill's park step struck, a part is named.
# =============================================================================
case_the_leg_brief_holds_every_part_a_leg_is_owed() {
  cf_reset
  local L="the leg brief and the orchestrate skill hold every part a leg is owed" r="$REAL_REPO_ROOT" miss n d k
  [ -f "$r/.claude/skills/orchestrate/SKILL.md" ] || { skp "$L" "the orchestrate skill is absent from this tree"; return; }
  [ -f "$r/$_LG_BRIEF" ] || { cf "$_LG_BRIEF is absent"; finish "$L"; return; }
  n="$(_lg_parts | grep -c .)"
  [ "$n" -ge 50 ] || cf "(instrument) the list holds $n part(s)"
  miss="$(_lg_missing "$r")"
  [ -z "$miss" ] || cf "$(printf '%s' "$miss" | tr '\n' '|')"
  d="$(mktemp -d)"; _scratch_register "$d"
  mkdir -p "$d/process/templates" "$d/.claude/skills/orchestrate"
  for k in 'Dev leg' 'QA leg' 'Park review'; do
    cp "$r/.claude/skills/orchestrate/SKILL.md" "$d/.claude/skills/orchestrate/SKILL.md"
    LG_K="## $k" awk '/^## / { on = ($0 == ENVIRON["LG_K"]) } on && /^Fields: / { next } { print }' "$r/$_LG_BRIEF" > "$d/$_LG_BRIEF"
    _lg_missing "$d" | grep -F "$k lost" >/dev/null || cf "(control) $k's Fields paragraph was struck and no part was named"
  done
  cp "$r/$_LG_BRIEF" "$d/$_LG_BRIEF"
  awk '/§ Park review: a park is a close/ { skip = 4 } skip > 0 { skip--; next } { print }' "$r/.claude/skills/orchestrate/SKILL.md" > "$d/.claude/skills/orchestrate/SKILL.md"
  _lg_missing "$d" | grep -F 'the review of a park' >/dev/null || cf "(control) the skill's park step was struck and no part was named"
  rm -rf "$d"
  finish "the leg brief and the orchestrate skill hold every part a leg is owed ($n parts, each struck Fields paragraph and the struck park step named)"
}

# =============================================================================
# CASE — THE LEG-REPORT CONTRACT HAS ONE AUTHORING SITE, AND EVERY TEXT THAT DISPATCHES OR CONSUMES A LEG CITES IT.
# No script reads a leg's report, and the contract says so.
# =============================================================================
case_leg_report_contract_is_cited_by_every_consumer() {
  cf_reset
  local r="$REAL_REPO_ROOT" man="$REAL_REPO_ROOT/process/MANUAL.md" sec fld f nd=0 g
  sec="$(awk '/^### The leg-report contract/ { on = 1; next } on && /^### / { exit } on' "$man" 2>/dev/null)"
  [ -n "$sec" ] || cf "process/MANUAL.md has no '### The leg-report contract' section — the authoring site every projection cites"
  for fld in observed inferred not_checked children all_returned NO_VERDICT LEG_ABORTED 'No script reads'; do
    printf '%s\n' "$sec" | grep -F "$fld" >/dev/null || cf "MANUAL's leg-report contract section does not mention $fld"
  done
  for f in "$r/.claude/agents"/*.md; do
    [ -f "$f" ] || continue
    nd=$(( nd + 1 ))
    grep -qF 'leg-report contract' "$f" || cf "$(basename "$f") does not point at the leg-report contract — a worker dispatched on this definition is never told how to type its report"
  done
  if [ -d "$r/.claude/agents" ]; then [ "$nd" -ge 5 ] || cf "only $nd leaf-worker definition(s) were read — expected at least 5; the glob stopped matching"; fi
  for g in "$_LG_BRIEF" .claude/skills/orchestrate/SKILL.md .claude/roles/orchestrator.md process/doctrine/orchestration.md; do
    [ -f "$r/$g" ] || continue
    grep -qF 'leg-report contract' "$r/$g" || cf "$g does not cite the leg-report contract"
  done
  finish "the leg-report contract has one authoring site (MANUAL), which says that no script reads a report; $nd leaf-worker definitions, the leg brief, the orchestrate skill, the role doc and the doctrine cite it"
}

# =============================================================================
# CASE — A SHIPPED STEP THAT REMOVES A WORKTREE SAYS TO LOOK FIRST. `git worktree remove` exits 0 and takes what git ignores in the folder, another
# worktree under its .worktrees/ and that one's uncommitted work included. Read: each role doc, skill and template line that gives the command has
# `look first` on it or above it in its section.
# =============================================================================
case_a_shipped_step_that_removes_a_worktree_says_to_look_first() {
  cf_reset
  local L="every shipped text that gives git worktree remove says to look first" r="$REAL_REPO_ROOT" f out n=0 bad=""
  [ -f "$r/.claude/skills/finishing-a-development-branch/SKILL.md" ] || { skp "$L" "the finishing-a-development-branch skill is absent"; return; }
  for f in "$r"/.claude/skills/*/SKILL.md "$r"/.claude/roles/*.md "$r"/.claude/roles/on-demand/*.md "$r"/process/templates/*.md; do
    [ -f "$f" ] || continue
    out="$(LC_ALL=C awk '/^```/ { fence = !fence } /^#/ && !fence { seen = 0 } /[Ll]ook first/ { seen = 1 } /git worktree remove/ { print (seen ? "ok " : "no ") FILENAME ":" FNR }' "$f")"
    n=$((n + $(printf '%s\n' "$out" | grep -c . || true)))
    bad="$bad$(printf '%s\n' "$out" | sed -n 's/^no / /p' | tr -d '\n')"
  done
  [ "$n" -ge 3 ] || cf "the texts hold $n such line(s), want the skill's two and the leg brief's at least"
  [ -z "$bad" ] || cf "no look-first stands at:$bad"
  finish "$L"
}

# _lg_named <root> — each shipped file (its manifest's rows) that names a batch runner's file or the Workflow tool, with the line.
# Not read: the release notes and history; the stop hook, its sheet and the self-test, which read or plant the transcripts of a
# project's own Workflow legs.
_lg_named() {
  local p
  awk '!/^#/ && NF { print $2 }' "$1/process/KIT-MANIFEST" 2>/dev/null | while IFS= read -r p; do
    case "$p" in process/KIT-RELEASE-*|scripts/hooks/stop-ask.sh|process/contracts/stop-ask.md|scripts/test/*|packs/*) continue ;; esac
    [ -f "$1/$p" ] || continue
    LC_ALL=C grep -nE '(tranche|wave)-runner|`Workflow`|"Workflow"|Workflow (tool|call|script|leg|run)|(a|A) Workflow|defaultModel:' "$1/$p" /dev/null | sed "s|^$1/||" | cut -c1-160
  done
}

# =============================================================================
# CASE — NO SHIPPED FILE NAMES A BATCH RUNNER OR THE WORKFLOW TOOL, AND THE KIT SHIPS NEITHER RUNNER.
# The orchestrate skill is one loop any agent can follow; a text that sends a reader to a file the kit no longer ships, or to
# one harness's tool, breaks it. N/A once day one has begun: a project may name its own runner in a file it edits.
# CONTROL: a runner named in a copy of the skill, and a Workflow rule in a copy of the unattended profile, are each reported.
# =============================================================================
case_no_shipped_file_names_a_batch_runner() {
  cf_reset
  local L="no shipped file names a batch runner or the Workflow tool" r="$REAL_REPO_ROOT" hits d lived
  lived="$(_tree_has_lived)"
  [ -z "$lived" ] || { skp_lived "$L" "day one has begun here ($lived), so a file of the kit may name this project's own runner"; return; }
  [ -f "$r/process/KIT-MANIFEST" ] || { skp "$L" "process/KIT-MANIFEST absent (a tree the build did not make)"; return; }
  [ ! -e "$r/.claude/workflows" ] || cf "the kit ships .claude/workflows/: $(ls "$r/.claude/workflows" | tr '\n' ' ')"
  hits="$(_lg_named "$r")"
  [ -z "$hits" ] || cf "$(printf '%s' "$hits" | head -20 | tr '\n' '|')"
  d="$(mktemp -d)"; _scratch_register "$d"
  mkdir -p "$d/process" "$d/.claude/skills/orchestrate"
  printf 'x  .claude/skills/orchestrate/SKILL.md  -  -\nx  .claude/settings.unattended.json.example  -  -\n' > "$d/process/KIT-MANIFEST"
  { cat "$r/.claude/skills/orchestrate/SKILL.md"; echo 'run .claude/workflows/tranche-runner.js'; } > "$d/.claude/skills/orchestrate/SKILL.md"
  printf '"allow": [\n  "Workflow",\n]\n' > "$d/.claude/settings.unattended.json.example"
  hits="$(_lg_named "$d")"
  printf '%s\n' "$hits" | grep -F 'SKILL.md' >/dev/null || cf "(control) a runner named again in the skill was not reported"
  printf '%s\n' "$hits" | grep -F 'settings.unattended' >/dev/null || cf "(control) a Workflow rule in the profile was not reported"
  rm -rf "$d"
  finish "$L (release history and the stop hook's reading of a project's own Workflow legs excepted; both controls bite)"
}
