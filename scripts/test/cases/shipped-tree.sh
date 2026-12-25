# KIT-CLASS: MIXED — self-test harness, shipped-set conformance cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/shipped-tree.sh — sourced by scripts/test/run.sh, never run on its own.
# Conformance over the shipped set: skills, CLI shape, help windows, the floor, doctrine,
# template links, travelling sheets, hygiene, exit codes, seam shape, scaffolding, the manifest.
# =============================================================================

# =============================================================================
# NO SHIPPED SKILL REFERENCES A FOREIGN PLUGIN NAMESPACE
# =============================================================================
# A mechanism, not a sentence: plans written from a skill outlive any later fix to it, so a
# namespaced reference that ships keeps spreading. The pattern is `<ns>:<skill>` with no
# spaces, not the word, so the `using-skills/` directory does not fire it. Scoped to
# markdown, excluding URL schemes and inline CSS (`display:flex`, `.card:hover`).
_foreign_ns_hits() {  # <dir> — prints "file:line:reference" per hit
  grep -rnE '\b[a-z][a-z0-9-]*:[a-z][a-z0-9-]+\b' --include='*.md' "$1" 2>/dev/null \
    | grep -vE 'https?:|file:|mailto:|style="' || true
}

case_skills_carry_no_foreign_namespace() {
  cf_reset
  make_sandbox

  # DUAL-SPELLING: read whichever of `_claude/` (the maintainer repository's disarmed copy) or
  # `.claude/` (a built kit) exists. That does not make an in-place run a witness (run.sh header).
  local skills="" d
  for d in "$REAL_REPO_ROOT/_claude/skills" "$REAL_REPO_ROOT/.claude/skills"; do
    [ -d "$d" ] && skills="$d"
  done
  if [ -z "$skills" ]; then
    cf "no shipped skills directory found under either _claude/ or .claude/ — the check has no operand"
    finish "shipped skills: no foreign plugin namespace"; teardown; return
  fi

  # ASSERT THE OPERAND, not only the comparison: zero files scanned finds zero hits and
  # "passes". A skills tree with no markdown in it means the extractor lost its subject.
  local nfiles; nfiles="$(find "$skills" -name '*.md' -type f | wc -l | tr -d ' ')"
  [ "$nfiles" -ge 5 ] \
    || cf "only $nfiles markdown file(s) under $skills — too few to be the shipped skill set; the scan lost its operand rather than finding a clean tree"

  local hits; hits="$(_foreign_ns_hits "$skills")"
  [ -z "$hits" ] || cf "a shipped skill references a foreign plugin namespace (the kit ships no such namespace, so it cannot resolve):
$(printf '%s' "$hits" | sed 's/^/      /')"

  # ── THE REDDENING CONTROL, on a COPY — never the live tree (instruments.md § A.2).
  local probe="$SB_TMP/nsprobe"; mkdir -p "$probe"
  cp "$skills"/*/SKILL.md "$probe/" 2>/dev/null || true
  local victim; victim="$(probe_pick "$probe" -name '*.md' -type f)"
  if [ -z "$victim" ]; then
    _control_did_not_run "copy a SKILL.md to plant into"
  else
    printf '\n- Use superpowers:executing-plans skill if available\n' >> "$victim"
    local planted; planted="$(_foreign_ns_hits "$probe")"
    printf '%s' "$planted" | grep 'superpowers:executing-plans' >/dev/null \
      || cf "(control) the check did NOT find a planted foreign reference — it cannot see the defect it is named after"
    printf '%s' "$planted" | grep "$(basename "$victim")" >/dev/null \
      || cf "(control) the finding does not name the file it is in: $planted"
  fi

  finish "shipped skills: no foreign plugin namespace ($nfiles md files scanned), and a planted one is found and named"
  teardown
}

# =============================================================================
# no shipped skill states a FORGE COMMAND as an instruction
# =============================================================================
# A mechanism, not a sentence: the skills are vendored, and an upstream re-copy can restore a
# single forge's command without anyone reading the merge rule in skills/README.md.
#
# PARAGRAPHS, NOT LINES (instruments.md § A.7, item 1): an "example" marker that wraps onto another
# line than the command still marks its paragraph; control 2 below keeps that executable.
# The lexicon is an enumeration (§ A.7, item 4): gh|glab|hub|tea × subcommand, markers
# example|illustrative|not exhaustive. "adapter" and "your forge" are deliberately NOT
# markers: they would excuse a live forge instruction that merely gestures at the adapter.
# An adopter who writes a forge command into their own skill copy should mark it as an
# example, or drop this case.
_forge_cmd_paras() {   # <file> — "<file>:<first-line>:<paragraph>" per PARAGRAPH naming a forge CLI
  awk -v f="$1" '
    function flush() {
      if (p != "" && p ~ /(^|[^A-Za-z])(gh|glab|hub|tea) (pr|issue|repo|api|release|auth|workflow|mr|merge-request) /)
        print f ":" start ":" p
      p=""; start=0
    }
    /^[[:space:]]*$/ { flush(); next }
    { if (p == "") { start=NR; p=$0 } else { p = p " " $0 } }
    END { flush() }
  ' "$1"
}

_forge_paras_all() {   # <dir> — every forge-command paragraph under it, marked or not
  find "$1" -name '*.md' -type f -print0 2>/dev/null \
    | while IFS= read -r -d '' f; do _forge_cmd_paras "$f"; done
}

_forge_paras_unmarked() {   # <dir> — the ones that do NOT declare themselves an example
  _forge_paras_all "$1" | grep -viE 'example|illustrative|not exhaustive' || true
}

_forge_unmarked_n() {  # <dir> — how many
  _forge_paras_unmarked "$1" | grep -c . || true
}

case_skills_name_no_forge_unconditionally() {
  cf_reset
  make_sandbox

  # DUAL-SPELLING: read whichever of `_claude/` (the maintainer repository's disarmed copy) or
  # `.claude/` (a built kit) exists. That does not make an in-place run a witness (run.sh header).
  local skills="" d
  for d in "$REAL_REPO_ROOT/_claude/skills" "$REAL_REPO_ROOT/.claude/skills"; do
    [ -d "$d" ] && skills="$d"
  done
  if [ -z "$skills" ]; then
    cf "no shipped skills directory found under either _claude/ or .claude/ — the check has no operand"
    finish "shipped skills: no unconditional forge command"; teardown; return
  fi

  # ASSERT THE OPERAND, not only the comparison: zero files scanned finds zero hits and
  # "passes" (the sibling namespace case's rule, reused).
  local nfiles; nfiles="$(find "$skills" -name '*.md' -type f | wc -l | tr -d ' ')"
  [ "$nfiles" -ge 5 ] \
    || cf "only $nfiles markdown file(s) under $skills — too few to be the shipped skill set; the scan lost its operand rather than finding a clean tree"

  local total; total="$(_forge_paras_all "$skills" | grep -c . || true)"
  local unmarked; unmarked="$(_forge_paras_unmarked "$skills")"
  [ -z "$unmarked" ] || cf "a shipped skill gives a forge command as an instruction, not as an example (the kit is forge-agnostic: an adopter on another forge cannot run it):
$(printf '%s' "$unmarked" | sed "s|^$skills/||" | cut -c1-200 | sed 's/^/      /')"

  # ── THE REDDENING CONTROLS, on a COPY — never the live tree (instruments.md § A.2).
  # Both are DELTAS against a baseline taken on the copy, so neither depends on the live
  # tree being clean: a real defect above must not be able to satisfy a control below.
  local probe="$SB_TMP/forgeprobe"; rm -rf "$probe"; mkdir -p "$probe"
  local src; src="$(probe_pick "$skills" -name 'SKILL.md' -type f)"
  [ -n "$src" ] && cp "$src" "$probe/victim.md"
  if [ ! -f "$probe/victim.md" ]; then
    _control_did_not_run "copy a SKILL.md to plant into (NEITHER control ran)"
  else
    local base; base="$(_forge_unmarked_n "$probe")"

    # CONTROL 1 — an unmarked instruction is FOUND and NAMED.
    printf '\nRun `gh pr create --fill` to open the review.\n' >> "$probe/victim.md"
    local planted; planted="$(_forge_paras_unmarked "$probe")"
    printf '%s' "$planted" | grep 'gh pr create' >/dev/null \
      || cf "(control) the check did NOT find a planted unconditional forge command — the pattern set no longer matches the case it was built for"
    printf '%s' "$planted" | grep 'victim.md' >/dev/null \
      || cf "(control) the finding does not name the file it is in: $planted"
    local after; after="$(_forge_unmarked_n "$probe")"
    [ "$after" -eq $(( base + 1 )) ] \
      || cf "(control) planting one instruction moved the count from $base to $after, not to $(( base + 1 ))"

    # CONTROL 2 — a MARKED instruction whose marker wrapped onto another line is NOT a
    # finding (instruments.md § A.7, item 1); under a raw-line check this plant is a false positive.
    printf '\nGitHub the CLI, as one example, is\nnot the requirement: run `gh pr create --fill` here.\n' >> "$probe/victim.md"
    local wrapped; wrapped="$(_forge_unmarked_n "$probe")"
    [ "$wrapped" -eq "$after" ] \
      || cf "(control) a WRAPPED paragraph whose example marker sits on a line other than the command was counted as unmarked ($wrapped, expected $after) — the guard is reading raw lines, not normalised paragraphs"
  fi

  finish "shipped skills: every forge command is a named example ($total forge-command paragraph(s) across $nfiles md files under the skills tree; span = markdown under the skills tree, lexicon = gh/glab/hub/tea), and a planted instruction is found and named"
  teardown
}

# =============================================================================
# the UPSTREAM PRODUCT NAME survives only where a rename would make a true
# statement FALSE — and the allowance is a PATTERN, not a file list
# =============================================================================
# A mechanism, not a sentence: a prose list of residue sites goes stale on the next line
# added. The skill directory is `using-skills`; do not add an allowance for its old name.
# Allowed shapes:
#   1. `~/.config/superpowers/…` — an EXTERNAL tool's real directory, which the skills adopt
#      where it exists and never create; renaming it would send a correct instruction to a
#      directory nothing creates.
#   2. A line carrying the upstream repository URL — provenance, so the skill can be updated.
# Line granularity is the known limit: prose sharing a line with an allowed shape rides
# through, which is why the shapes are narrow. SCOPE: the shipped agent surface only, not the
# adopter's tree and not this harness, which plants the word in its controls.
_upstream_name_hits() {  # <dir> — prints "file:line:text" per DISALLOWED mention
  grep -rn -i 'superpowers' "$1" 2>/dev/null \
    | grep -vE '\.config/superpowers/' \
    | grep -vE 'github\.com/[^ ]*/superpowers' || true
}

case_upstream_name_only_where_kept() {
  cf_reset
  make_sandbox

  # DUAL-SPELLING: read whichever of `_claude/` (the maintainer repository's disarmed copy) or
  # `.claude/` (a built kit) exists. That does not make an in-place run a witness (run.sh header).
  local agent="" d
  for d in "$REAL_REPO_ROOT/_claude" "$REAL_REPO_ROOT/.claude"; do
    [ -d "$d" ] && agent="$d"
  done
  if [ -z "$agent" ]; then
    cf "no shipped agent directory found under either _claude/ or .claude/ — the check has no operand"
    finish "shipped skills: upstream name only where a rename would falsify"; teardown; return
  fi

  # ASSERT THE OPERAND, not only the comparison: zero files scanned finds zero mentions
  # and "passes".
  local nfiles
  nfiles="$(find "$agent" -type f \( -name '*.md' -o -name '*.sh' -o -name '*.html' \) | wc -l | tr -d ' ')"
  [ "$nfiles" -ge 20 ] \
    || cf "only $nfiles scannable file(s) under $agent — too few to be the shipped agent surface; the scan lost its subject rather than finding a clean tree"

  local hits; hits="$(_upstream_name_hits "$agent")"
  [ -z "$hits" ] || cf "the upstream product name is used where nothing depends on it — allowed only as the external \`~/.config/superpowers/\` path or a line carrying the upstream repository URL:
$(printf '%s' "$hits" | sed 's/^/      /')"

  # ── THE REDDENING CONTROL, on a COPY (instruments.md § A.2), BOTH DIRECTIONS: a bare mention
  #    must be FOUND and named, and the allowed external path planted beside it must NOT be.
  local probe="$SB_TMP/upstreamprobe"; mkdir -p "$probe"
  local victim="$probe/planted-SKILL.md"
  local src; src="$(probe_pick "$agent" -name 'SKILL.md' -type f)"
  [ -n "$src" ] && cp "$src" "$victim"
  if [ ! -f "$victim" ]; then
    _control_did_not_run "copy a SKILL.md to plant into"
  else
    printf '\n**Note:** Superpowers works much better with access to subagents.\n' >> "$victim"
    printf '\n   ls -d ~/.config/superpowers/worktrees/$project\n' >> "$victim"
    local planted; planted="$(_upstream_name_hits "$probe")"
    printf '%s' "$planted" | grep -i 'Superpowers works much better' >/dev/null \
      || cf "(control) the check did NOT find a planted product-name mention — it cannot see the defect it is named after"
    printf '%s' "$planted" | grep 'planted-SKILL.md' >/dev/null \
      || cf "(control) the finding does not name the file it is in: $planted"
    printf '%s' "$planted" | grep '\.config/superpowers/worktrees' >/dev/null \
      && cf "(control) the kept external path was reported as a finding — the allowance for it has stopped working, and this case would redden on correct content"
  fi

  finish "shipped skills: upstream name only where a rename would falsify ($nfiles files scanned), and a planted mention is found and named"
  teardown
}

# =============================================================================
# THE dev/ INDEX NAMES every subdirectory that carries its own README
# =============================================================================
# dev/README.md's index rule is bidirectional, and the direction that rots is the new
# subdirectory: its change is reviewed by reading the new README, not the old index. Scope is
# a subdirectory holding a README (the file's own "split it out" rule). Dated snapshots are
# NOT asserted: they arrive constantly, and a case red on each would be switched off.
_dev_unindexed_subdirs() {  # <dev-dir> — prints the basename of each subdirectory
  local dev="$1" idx="$1/README.md" d n   # that holds a README.md and is named nowhere in dev/README.md
  [ -f "$idx" ] || return 0
  while IFS= read -r d; do
    [ -f "$d/README.md" ] || continue
    n="$(basename "$d")"
    grep -qF -- "$n/" "$idx" || printf '%s\n' "$n"
  done < <(find "$dev" -mindepth 1 -maxdepth 1 -type d | sort)
}

case_dev_index_names_its_subdirs() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; this case reads the REAL shipped tree

  local dev="$REAL_REPO_ROOT/dev"
  if [ ! -f "$dev/README.md" ]; then
    skp "dev/ index names every subdirectory that carries its own README" "dev/README.md absent"
    teardown; return
  fi

  # ASSERT THE OPERAND, not only the comparison: zero subdirectories scanned finds zero
  # misses and "passes". A dev/ with no split-out directory means the scan lost its subject.
  local nsub; nsub="$(find "$dev" -mindepth 1 -maxdepth 1 -type d -exec test -f '{}/README.md' \; -print | wc -l | tr -d ' ')"
  [ "$nsub" -ge 1 ] \
    || cf "no subdirectory under dev/ carries a README.md — the scan lost its operand rather than finding a complete index"

  local missing; missing="$(_dev_unindexed_subdirs "$dev")"
  [ -z "$missing" ] || cf "a dev/ subdirectory with its own README is named nowhere in dev/README.md — unindexed, against that file's own first rule:
$(printf '%s' "$missing" | sed 's|^|      dev/|;s|$|/|')"

  # ── THE REDDENING CONTROL, on a COPY — never the live tree (instruments.md § A.2).
  local probe="$SB_TMP/devprobe"; rm -rf "$probe"; mkdir -p "$probe/zz-planted"
  cp "$dev/README.md" "$probe/README.md" 2>/dev/null || true
  printf '# a planted subdirectory nobody indexed\n' > "$probe/zz-planted/README.md"
  if [ ! -f "$probe/README.md" ]; then
    _control_did_not_run "copy dev/README.md to plant against"
  else
    _dev_unindexed_subdirs "$probe" | grep -x 'zz-planted' >/dev/null \
      || cf "(control) the check did NOT flag a planted unindexed subdirectory — it cannot see the defect it is named after"
  fi

  finish "dev/ index names every subdirectory that carries its own README ($nsub scanned), and a planted one is flagged"
  teardown
}

# _usage_consumers — the scripts that call kit_usage.
# Derived from the call, not from how a script sources the library: a script that locates it
# another way would otherwise fall outside every case below.
_usage_consumers() {
  { grep -lE '(^|[^_[:alnum:]])kit_usage "' \
      "$SB_WORK"/scripts/*.sh 2>/dev/null || true; }
}

# =============================================================================
# CASE — THE HEADER-BLOCK --help RENDERER HAS ONE AUTHORING SITE.
#
# "It sources lib/usage.sh" is a label, satisfied by a script that sources the library and
# renders with its own inline copy. So the LIBRARY is made to emit an extra line, and every
# consumer must show it (arm 1). ARM 2 catches the lift trap: inside a sourced function
# `${BASH_SOURCE[0]}` names the library, so every tool would print lib/usage.sh's header
# while arm 1 stays green; each consumer must still render the LAST line of ITS OWN header,
# which no marker above it can move.
# =============================================================================
case_usage_renderer_has_one_authoring_site() {
  cf_reset
  make_sandbox
  publish_sandbox

  local lib="$SB_WORK/scripts/lib/usage.sh" tok='USAGERENDER-ONE-HOST-SENTINEL'
  [ -f "$lib" ] \
    || _fixture_die "case_usage_renderer_has_one_authoring_site: no scripts/lib/usage.sh in the sandbox — there is no shared host to mutate."
  [ -z "$( { find "$SB_WORK/scripts" -type f ! -path '*/test/*' -exec grep -lF "$tok" {} + 2>/dev/null || true; } )" ] \
    || _fixture_die "case_usage_renderer_has_one_authoring_site: the sentinel already occurs under scripts/ — the plant would prove nothing."

  # THE CONSUMER SET IS DERIVED, never listed — a literal list in a guard goes blind the
  # first time a script joins or leaves.
  local consumers f base out own n=0
  consumers="$(_usage_consumers)"
  [ -n "$consumers" ] \
    || _fixture_die "case_usage_renderer_has_one_authoring_site: no script calls kit_usage — the per-consumer loop below would run zero times and report PASS."

  # PRE-PLANT: every consumer's --help must already work, or the post-plant grep fails
  # for a reason that has nothing to do with the library.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )" \
      || _fixture_die "case_usage_renderer_has_one_authoring_site: $base --help already fails BEFORE the plant."
    [ -n "$out" ] \
      || _fixture_die "case_usage_renderer_has_one_authoring_site: $base --help prints nothing before the plant."
  done <<PRE_EOF
$consumers
PRE_EOF

  # THE PLANT — one extra emitted line, in the LIBRARY only.
  _plant_in_function "$lib" kit_usage "  echo '$tok'" \
    "case_usage_renderer_has_one_authoring_site"

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"; n=$((n+1))
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )"
    # ARM 1 — the plant reaches this consumer.
    printf '%s\n' "$out" | grep -F "$tok" >/dev/null \
      || cf "(1) $base --help does not carry a line added to lib/usage.sh — it sources the library and then renders with its own inline copy"
    # ARM 2 — …and it still renders ITS OWN header, not the library's.
    own="$(awk 'NR>1 && !/^#/{exit} NR>1{l=$0; sub(/^# ?/, "", l); if (l != "") last=l} END{print last}' "$f")"
    [ -n "$own" ] || _fixture_die "case_usage_renderer_has_one_authoring_site: $base has no header line to look for."
    printf '%s\n' "$out" | grep -F -- "$own" >/dev/null \
      || cf "(2) $base --help no longer contains the last line of its OWN header — the renderer is reading \${BASH_SOURCE[0]}, which inside a sourced function names the LIBRARY, so every tool is printing lib/usage.sh's header"
  done <<POST_EOF
$consumers
POST_EOF

  # ARM 3 — no second authoring site survives under scripts/. The expression is DERIVED out
  # of the library, never retyped: a retyped literal stops matching when the library is
  # reworded, and an empty census reads as "one authoring site". Only the stable half of the
  # idiom (finding the first non-comment line) is derived.
  local ren_expr ren_all second
  ren_expr="$(grep -oF '!/^#/{print NR; exit}' "$lib" | head -1)"
  [ -n "$ren_expr" ] \
    || _fixture_die "case_usage_renderer_has_one_authoring_site: could not derive the renderer's line-finding expression out of scripts/lib/usage.sh, which authors it. A census with nothing to search for returns empty and reports ONE authoring site forever."
  # INSTRUMENT: the derived expression must find the library itself, or the search is blind.
  # (make_sandbox removes scripts/test/, so the harness's own copy cannot satisfy it.)
  ren_all="$( { grep -rlF -- "$ren_expr" "$SB_WORK/scripts" 2>/dev/null || true; } )"
  printf '%s\n' "$ren_all" | grep '/lib/usage\.sh' >/dev/null \
    || _fixture_die "case_usage_renderer_has_one_authoring_site: the derived renderer expression was not found even in scripts/lib/usage.sh, which authors it — so this census matches nothing and would report ONE authoring site whatever the tree contains."
  second="$(printf '%s\n' "$ren_all" | grep -v '/lib/usage\.sh' | grep -v '^$' || true)"
  [ -z "$second" ] \
    || cf "(3) the header-block renderer is still authored in: $(printf '%s' "$second" | tr '\n' ' ') — one rule, more than one place to change it, and the two will disagree"

  finish "the header-block --help renderer has ONE authoring site: a line added to scripts/lib/usage.sh reaches all $n consumer(s), each still renders its OWN header rather than the library's, and no second implementation survives under scripts/ — the search expression is derived from the library and asserted to find the library itself first. scripts/test/ is not looked at (make_sandbox removes it): the harness keeps its own independent derivation of where a header ends"
  teardown
}

# =============================================================================
# CASE — --help DOES NOT PRINT A KIT-DISPOSITION LINE
#
# The disposition marker sits under KIT-CLASS for a reader that is a tool, not a person, and it
# outlives the obligation it states. PLANTED in every consumer of lib/usage.sh, and in release.sh,
# which repeats the library's start rule rather than sourcing it, so the case has a subject
# whether or not a shipped script still carries one: the planted line must not print, and the
# header line it displaced must open the help.
# =============================================================================
case_help_does_not_print_the_disposition_marker() {
  cf_reset
  make_sandbox
  local consumers f base at want out n=0 tok='HELPDISPOSITION-SENTINEL'
  consumers="$(_usage_consumers)"
  [ -n "$consumers" ] \
    || _fixture_die "case_help_does_not_print_the_disposition_marker: no script calls kit_usage — nothing to plant into."
  [ -f "$SB_WORK/scripts/release.sh" ] && consumers="$consumers
$SB_WORK/scripts/release.sh"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"; n=$((n+1))
    # A marker is ONE line: the renderer skips lines that begin KIT-DISPOSITION:, so a wrapped
    # second line would print in --help. A complete marker line ends in a full stop.
    awk 'NR<=12 && /^#[[:space:]]*KIT-DISPOSITION:/ && !/\.[[:space:]]*$/{bad=1} END{exit bad?0:1}' "$f" \
      && cf "$base: its KIT-DISPOSITION marker does not end on its own line (wrapped onto a second comment line that --help would print)"
    # Under the marker's last line (the one citing EXTRACTION.md) and any disposition line already there.
    at="$(awk 'NR<=12 && /EXTRACTION\.md/ && !m {m=NR} m && NR>m && !/^#[[:space:]]*KIT-DISPOSITION:/{print NR; exit}' "$f")"
    [ -n "$at" ] || _fixture_die "case_help_does_not_print_the_disposition_marker: $base has no marker line to plant under."
    want="$(sed -n "${at}p" "$f" | sed 's|^# \{0,1\}||')"
    awk -v ln="$at" -v tok="$tok" 'NR==ln{print "# KIT-DISPOSITION: FILL — " tok "."} {print}' "$f" > "$f.new" && cat "$f.new" > "$f" && rm -f "$f.new"
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )"
    printf '%s\n' "$out" | grep -F "$tok" >/dev/null \
      && cf "$base --help prints its KIT-DISPOSITION line"
    [ "$(printf '%s\n' "$out" | sed -n '1p')" = "$want" ] \
      || cf "$base --help does not open with the header line under its markers ('$want'): $(printf '%s\n' "$out" | sed -n '1p')"
  done <<CONSUMERS_EOF
$consumers
CONSUMERS_EOF
  finish "--help does not print a KIT-DISPOSITION line: planted under the marker of each of $n header renderer(s) (the lib/usage.sh consumers and release.sh), it is skipped and the header line below it opens the help"
  teardown
}

# =============================================================================
# CASE — --help SKIPS A WRAPPED KIT-DISPOSITION MARKER WHOLE
#
# A marker that wraps onto a second comment line must not leak that line into --help: the
# renderer skips the marker up to the first of its lines that ends in a full stop. PLANTED, in
# every header renderer, as a two-line marker under the KIT-CLASS block; neither line may print and
# the header line it displaced must open the help.
# =============================================================================
case_help_skips_a_wrapped_disposition_marker() {
  cf_reset
  make_sandbox
  local consumers f base at want out n=0 tok1='WRAPPEDMARKER-FIRST-HALF' tok2='WRAPPEDMARKER-SECOND-HALF'
  consumers="$(_usage_consumers)"
  [ -n "$consumers" ] \
    || _fixture_die "case_help_skips_a_wrapped_disposition_marker: no script calls kit_usage — nothing to plant into."
  [ -f "$SB_WORK/scripts/release.sh" ] && consumers="$consumers
$SB_WORK/scripts/release.sh"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"; n=$((n+1))
    # Under the marker's last line (the one citing EXTRACTION.md) and any disposition line already there.
    at="$(awk 'NR<=12 && /EXTRACTION\.md/ && !m {m=NR} m && NR>m && !/^#[[:space:]]*KIT-DISPOSITION:/{print NR; exit}' "$f")"
    [ -n "$at" ] || _fixture_die "case_help_skips_a_wrapped_disposition_marker: $base has no marker line to plant under."
    want="$(sed -n "${at}p" "$f" | sed 's|^# \{0,1\}||')"
    awk -v ln="$at" -v t1="$tok1" -v t2="$tok2" 'NR==ln{print "# KIT-DISPOSITION: FILL — " t1; print "# " t2 "."} {print}' "$f" > "$f.new" && cat "$f.new" > "$f" && rm -f "$f.new"
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )"
    printf '%s\n' "$out" | grep -F -e "$tok1" -e "$tok2" >/dev/null \
      && cf "$base --help prints a line of its wrapped KIT-DISPOSITION marker"
    [ "$(printf '%s\n' "$out" | sed -n '1p')" = "$want" ] \
      || cf "$base --help does not open with the header line under its markers ('$want'): $(printf '%s\n' "$out" | sed -n '1p')"
  done <<CONSUMERS_EOF
$consumers
CONSUMERS_EOF
  finish "--help skips a wrapped KIT-DISPOSITION marker whole: planted as two lines under the marker of each of $n header renderer(s), neither prints and the header line below opens the help"
  teardown
}

# =============================================================================
# CASE — A CREATOR'S USAGE TEXT IS ONE TEXT. new-issue.sh, new-bug.sh and new-refactor.sh render the
# configured prefixes into their usage, on every path that prints it. The Usage line of a refused
# `--bogus-flag` equals the Usage line of `--help`, names the prefix the seam declares, and carries no
# `<ISSUE_PREFIX from scripts/config.sh>` placeholder. The prefix is read from the sandbox's own seam.
# =============================================================================
case_creator_usage_prints_one_form_on_every_path() {
  cf_reset
  if ! has_issue_template; then skp "a creator's usage text is one text on every path" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  make_sandbox
  local t help_out bad_out help_line bad_line rc
  for t in new-issue.sh new-bug.sh new-refactor.sh; do
    if [ ! -x "$SB_WORK/scripts/$t" ]; then
      # new-refactor.sh is DELETE-IF-UNUSED and may be gone from a finished project; the other two are not.
      [ "$t" = new-refactor.sh ] && continue
      _fixture_die "case_creator_usage_prints_one_form_on_every_path: scripts/$t is not in the sandbox"
    fi
    help_out="$( cd "$SB_WORK" && ./scripts/$t --help 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "$t --help exited $rc"
    bad_out="$( cd "$SB_WORK" && ./scripts/$t --bogus-flag 2>&1 )"; rc=$?
    [ "$rc" -eq 2 ] || cf "$t --bogus-flag exited $rc, want 2"
    help_line="$(printf '%s\n' "$help_out" | awk '/^Usage:/{print; exit}')"
    bad_line="$(printf '%s\n' "$bad_out" | awk '/^Usage:/{print; exit}')"
    [ -n "$help_line" ] || cf "$t --help prints no Usage line"
    [ "$bad_line" = "$help_line" ] || cf "$t prints two synopses: --help '$help_line' against a refused option '$bad_line'"
    case "$bad_line" in *"<ISSUE_PREFIX"*|*"<PRD_PREFIX"*) cf "$t's refused-option usage still carries a placeholder: $bad_line" ;; esac
    case "$bad_line" in *"$SB_PREFIX-NNN"*) : ;; *) cf "$t's refused-option usage does not name the seam's prefix $SB_PREFIX: $bad_line" ;; esac
  done
  finish "new-issue.sh, new-bug.sh and new-refactor.sh print the same Usage line, with the seam's own prefix, for --help and for a refused leading option"
  teardown
}

# =============================================================================
# CASE — A REQUIRED OPTION LEFT OUT EXITS 2, LIKE AN UNKNOWN OPTION (issue-creation.md § 3), so a caller can
# branch on "I called it wrongly" across the set. Each call below omits exactly one required option and
# nothing else, and must exit 2 and name the option. The list is the population known to check one; a tool that grows a
# required option joins it here. A tool a finished project may have deleted is skipped by name.
# =============================================================================
case_a_required_option_left_out_exits_2() {
  cf_reset
  if ! has_issue_template; then skp "a required option left out exits 2" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox   # the creators read their templates before they read --id
  local row t arg want out rc n=0
  # <script>|<args…>|<the option the refusal must name>
  for row in \
    "move-issue.sh|$SB_PREFIX-001 in_progress|--role" \
    "new-issue.sh|some-slug|--id" \
    "new-bug.sh|some-slug|--id" \
    "new-refactor.sh|some-slug|--id" \
    "archive-progress.sh|--keep-last 2|--milestone" \
    "subtask.sh|new $SB_PREFIX-001 s1 some-slug|--title" \
    "kit-init.sh||--prefix"; do
    t="${row%%|*}"; arg="${row#*|}"; want="${arg##*|}"; arg="${arg%|*}"
    if [ ! -x "$SB_WORK/scripts/$t" ]; then
      case "$t" in new-refactor.sh|kit-init.sh) continue ;; esac
      _fixture_die "case_a_required_option_left_out_exits_2: scripts/$t is not in the sandbox"
    fi
    n=$((n+1))
    # shellcheck disable=SC2086
    out="$( cd "$SB_WORK" && perl -e 'alarm 20; exec @ARGV' ./scripts/$t $arg </dev/null 2>&1 )"; rc=$?
    [ "$rc" -eq 2 ] || cf "$t with $want left out exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
    case "$out" in *"$want"*) : ;; *) cf "$t with $want left out does not name $want: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)" ;; esac
  done
  [ "$n" -ge 5 ] || cf "(control) only $n of the listed tools were in the sandbox, so the exit status was judged on too few"
  finish "a required option left out (--role, --id, --milestone, --title, --prefix) exits 2 and names the option, in every tool that checks one"
  teardown
}

# =============================================================================
# CASE — move-issue.sh WITH --role LEFT OUT PRINTS THE ERROR AND THE ONE SYNOPSIS LINE, NOT THE
# WHOLE HELP TEXT. The error is the answer; a screenful of header above it buries it. The synopsis
# line is read from the script's own --help, so the case holds no copy of it.
# =============================================================================
case_move_issue_without_role_prints_one_usage_line() {
  cf_reset
  if ! has_issue_template; then skp "move-issue.sh without --role prints one usage line" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  kit_init_sandbox
  local mv="$SB_WORK/scripts/move-issue.sh" help line out rc n
  [ -x "$mv" ] || _fixture_die "case_move_issue_without_role_prints_one_usage_line: scripts/move-issue.sh is not in the sandbox"
  help="$( cd "$SB_WORK" && ./scripts/move-issue.sh --help 2>&1 )"
  line="$(printf '%s\n' "$help" | awk '/^Usage:/ { f = 1; next } f && !d { sub(/^ +/, ""); print; d = 1 }')"
  [ -n "$line" ] || _fixture_die "case_move_issue_without_role_prints_one_usage_line: --help carries no 'Usage:' block to take the synopsis from"
  n="$(printf '%s\n' "$help" | grep -c .)"
  [ "$n" -gt 10 ] || _fixture_die "case_move_issue_without_role_prints_one_usage_line: --help is only $n lines — too short for 'not the whole help' to mean anything"

  out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-001" in_progress 2>&1 </dev/null )"; rc=$?
  [ "$rc" -eq 2 ] || cf "move-issue.sh without --role exited $rc, want 2: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  case "$out" in *"--role is required"*) : ;; *) cf "the refusal does not say --role is required: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  case "$out" in *"$line"*) : ;; *) cf "the output does not carry the synopsis line '$line': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)" ;; esac
  [ "$(printf '%s\n' "$out" | grep -c .)" -le 4 ] \
    || cf "move-issue.sh without --role printed $(printf '%s\n' "$out" | grep -c .) lines ($n in its whole help) — the error and one synopsis line are the answer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"

  finish "move-issue.sh without --role exits 2 printing the error and the one synopsis line its own --help carries, not the $n-line help text"
  teardown
}

# =============================================================================
# CASE — TWO USAGE TEXTS STATE WHAT A SYNOPSIS WOULD HIDE. `verify.sh --scope` refuses (exit 2) until a gate
# is classed `select`, and a freshly written gate record is `core`; `release.sh --approve-shipped` cuts
# nothing but writes a draft manifest and leaves the tree dirty. Each text says so.
# =============================================================================
case_usage_text_states_what_scope_and_approve_shipped_do() {
  cf_reset
  make_sandbox
  local out rc
  out="$( cd "$SB_WORK" && ./scripts/verify.sh --help 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "verify.sh --help exited $rc"
  case "$out" in *'class `select`'*) : ;; *) cf "verify.sh --help does not say --scope needs a gate of class select" ;; esac
  if [ -x "$SB_WORK/scripts/release.sh" ]; then
    out="$( cd "$SB_WORK" && ./scripts/release.sh --help 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] || cf "release.sh --help exited $rc"
    case "$out" in *"WRITES a draft"*"release/shipped.sha256"*) : ;; *) cf "release.sh --help does not say --approve-shipped writes a draft to release/shipped.sha256" ;; esac
    case "$out" in *"CONFIG BLOCK"*) : ;; *) cf "release.sh --help does not name the config block a project fills" ;; esac
    case "$out" in *KWT_REMOTE*RELEASE_REMOTE*RELEASE_ROLE*) : ;; *) cf "release.sh --help does not name the knobs a real cut may need (KWT_REMOTE, RELEASE_REMOTE, RELEASE_ROLE)" ;; esac
  fi
  finish "verify.sh --help says --scope needs a gate of class select, and release.sh --help says --approve-shipped writes a draft manifest and names the config block and the knobs of a real cut"
  teardown
}

# =============================================================================
# CASE — NO SHIPPED FILE NAMES A GREP BINARY BY ITS PATH. A script runs under a non-interactive shell,
# where `grep` is the file on PATH and never an interactive function, so a hard-coded path protects
# nothing and fails on a system that keeps grep elsewhere. The population is every path the shipped manifest lists and every pack member on disk, read from the tree; the pattern is
# assembled so this file does not match itself, and a control proves the scan sees a planted hit.
# =============================================================================
case_no_shipped_file_hard_codes_the_grep_path() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" needle="/usr/bin/""grep" rel f hits="" n=0 ctl
  [ -f "$man" ] || _fixture_die "case_no_shipped_file_hard_codes_the_grep_path: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  ctl="$(mktemp)"; printf 'x=$(%s -c y z)\n' "$needle" > "$ctl"
  grep -F -- "$needle" "$ctl" >/dev/null || _fixture_die "case_no_shipped_file_hard_codes_the_grep_path: the scan did not see a planted hit, so a clean result would prove nothing."
  rm -f "$ctl"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    n=$((n+1))
    case "$rel" in */KIT-RELEASE-NOTES.md|*/KIT-RELEASE-HISTORY.md|process/KIT-RELEASE-NOTES.md|process/KIT-RELEASE-HISTORY.md) continue ;; esac
    grep -F -- "$needle" "$f" >/dev/null 2>&1 && hits="$hits $rel"
  done <<EOF_MAN
$(_shipped_paths "$REAL_REPO_ROOT")
EOF_MAN
  [ "$n" -gt 0 ] || cf "(control) no shipped path was read, from process/KIT-MANIFEST or a pack, so the scan covered nothing"
  [ -z "$hits" ] || cf "a shipped file names a grep binary by its path — use plain grep (a non-interactive shell resolves it from PATH), or move the reason beside the one test that needs a specific binary:$hits"
  finish "no file the kit ships, in the manifest or in an unpacked pack, hard-codes a grep binary's path"
}

# =============================================================================
# CASE — THE KIT SHIPS NO OUTBOUND NOTIFICATION, AND ITS STALL WATCHDOG IS scripts/stall.sh. The population is every path the
# shipped manifest lists: none of them is a sender, an adapter or the notification contract, the watchdog is listed at its
# own path and is executable, and no listed file still names what was removed. History (the release notes) is not read. The
# patterns are assembled so this file does not match itself, and a control proves the scan sees a planted hit.
# =============================================================================
case_the_notification_feature_is_not_shipped_and_the_watchdog_is_at_scripts_stall() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" rel f hits="" paths="" n=0 ctl
  local names="no""tify\\.sh|no""tify-hook|scripts/no""tify/|NO""TIFY_|TELE""GRAM_|notifi""cation\\.md|Outbound notifi""cation"
  [ -f "$man" ] || _fixture_die "case_the_notification_feature_is_not_shipped_and_the_watchdog_is_at_scripts_stall: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  ctl="$(mktemp)"; printf 'x=scripts/%s.sh\n' "no""tify" > "$ctl"
  grep -E -- "$names" "$ctl" >/dev/null || _fixture_die "case_the_notification_feature_is_not_shipped_and_the_watchdog_is_at_scripts_stall: the scan did not see a planted hit, so a clean result would prove nothing."
  rm -f "$ctl"
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in scripts/no""tify*|*/notifi""cation.md|scripts/no""tify.sh) paths="$paths $rel" ;; esac
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    n=$((n+1))
    case "$rel" in process/KIT-RELEASE-NOTES.md|process/KIT-RELEASE-HISTORY.md) continue ;; esac
    grep -E -- "$names" "$f" >/dev/null 2>&1 && hits="$hits $rel"
  done <<EOF_MAN
$(awk '!/^#/ && NF >= 2 { print $2 }' "$man")
EOF_MAN
  [ "$n" -gt 0 ] || cf "(control) no path was read from process/KIT-MANIFEST, so the scan covered nothing"
  [ -z "$paths" ] || cf "the shipped manifest lists a notification file:$paths"
  [ -z "$hits" ] || cf "a shipped file still names the removed notification feature (its scripts, config names or contract):$hits"
  awk '!/^#/ && NF >= 2 { print $2 }' "$man" | grep -Fx 'scripts/stall.sh' >/dev/null || cf "the shipped manifest does not list scripts/stall.sh"
  [ -x "$REAL_REPO_ROOT/scripts/stall.sh" ] || cf "scripts/stall.sh is absent or not executable in this tree"
  finish "the shipped manifest lists no notification file, no listed file names the removed feature, and the stall watchdog is the executable scripts/stall.sh"
}

# =============================================================================
# CASE — EACH HELP WINDOW ENDS WHERE ITS OWN RULE SAYS, AND THERE ARE TWO RULES.
#
# Most tools render `--help` from their header comment block, ending at its LAST COMMENT
# LINE. `release.sh` ends at its LAST USAGE EXAMPLE instead, because its header carries
# operator notes below the examples. A hard-coded window is a census in disguise, so the tail
# is proven with a planted sentinel. THE CORPUS IS DERIVED BY BEHAVIOUR: a script is a header
# renderer iff its --help succeeds and its first output line is one of its own lines 2-12,
# de-hashed (the markers above the help are one line or several).
# =============================================================================
case_help_window_ends_where_its_rule_says() {
  cf_reset
  make_sandbox
  publish_sandbox

  local tokA='HELPWINDOW-TAIL-SENTINEL' tokIn='HELPWINDOW-EXAMPLE-SENTINEL' tokOut='HELPWINDOW-BELOW-SENTINEL'
  [ -z "$( { find "$SB_WORK/scripts" -type f ! -path '*/test/*' -exec grep -lF "$tokA" {} + 2>/dev/null || true; } )" ] \
    || _fixture_die "case_help_window_ends_where_its_rule_says: the sentinel already occurs under scripts/ — every assertion would be satisfiable without the plant."

  # ── derive the corpus by BEHAVIOUR.
  local f base first_out out corpus="" n=0
  for f in "$SB_WORK"/scripts/*.sh; do
    [ -e "$f" ] || continue
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )" || continue
    first_out="$(printf '%s\n' "$out" | sed -n '1p')"
    [ -n "$first_out" ] || continue
    sed -n '2,12p' "$f" | sed 's|^# \{0,1\}||' | grep -xF -- "$first_out" >/dev/null || continue
    corpus="${corpus}${f}\n"; n=$((n+1))
  done
  [ "$n" -gt 1 ] \
    || _fixture_die "case_help_window_ends_where_its_rule_says: the derived corpus holds $n script(s) — the probe lost its subject and every arm below would be vacuous."

  # ── (a) THE HEADER-BLOCK RULE: a comment on the LAST line of the header must appear.
  #    The insert point is computed HERE, never asked of the script — a harness that
  #    asked the subject where its header ends would agree with it by construction.
  local first ins seen_release=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    base="$(basename "$f")"
    if [ "$base" = "release.sh" ]; then seen_release=1; continue; fi
    first="$(awk 'NR>2 && !/^#/{print NR; exit}' "$f")"
    [ -n "$first" ] && [ "$first" -gt 3 ] \
      || _fixture_die "case_help_window_ends_where_its_rule_says: $base has no header block to plant into (first non-comment line: ${first:-none})."
    ins=$((first-1))
    TOK="$tokA" LN="$ins" awk -v tok="$tokA" -v ln="$ins" 'NR==ln{print; print "# " tok; next} {print}' "$f" > "$f.new" && mv "$f.new" "$f"
    chmod +x "$f"
    grep -qF "$tokA" "$f" || _fixture_die "case_help_window_ends_where_its_rule_says: the tail sentinel did not land in $base."
    bash -n "$f" || _fixture_die "case_help_window_ends_where_its_rule_says: $base no longer parses after the plant."
    out="$( cd "$SB_WORK" && "$f" --help </dev/null 2>&1 )"
    printf '%s\n' "$out" | grep -F "$tokA" >/dev/null \
      || cf "(a) $base --help does not print the LAST line of its own header — its window is truncated, which is the hard-coded-range defect this class has already been paid for twice"
  done <<CORPUS_EOF
$(printf '%b' "$corpus")
CORPUS_EOF

  # ── (b) THE SYNOPSIS RULE: release.sh ends at its last usage EXAMPLE, both directions.
  if [ "$seen_release" -eq 1 ]; then
    local r="$SB_WORK/scripts/release.sh" lastex
    lastex="$(grep -n '^#[[:space:]]\{1,\}\./scripts/release\.sh[[:space:]]' "$r" | tail -1 | cut -d: -f1)"
    [ -n "$lastex" ] \
      || _fixture_die "case_help_window_ends_where_its_rule_says: no usage-example line in release.sh's header — its window rule has no anchor and arm (b) measures nothing."
    awk -v ln="$lastex" -v tok="$tokIn" 'NR==ln{print; print "#   ./scripts/release.sh 9.9.9   " tok; next} {print}' "$r" > "$r.new" && mv "$r.new" "$r"
    first="$(awk 'NR>2 && !/^#/{print NR; exit}' "$r")"
    awk -v ln=$((first-1)) -v tok="$tokOut" 'NR==ln{print; print "# " tok; next} {print}' "$r" > "$r.new" && mv "$r.new" "$r"
    chmod +x "$r"
    grep -qF "$tokIn" "$r" && grep -qF "$tokOut" "$r" \
      || _fixture_die "case_help_window_ends_where_its_rule_says: one of release.sh's two sentinels did not land."
    bash -n "$r" || _fixture_die "case_help_window_ends_where_its_rule_says: release.sh no longer parses after the plant."
    out="$( cd "$SB_WORK" && "$r" --help </dev/null 2>&1 )"
    printf '%s\n' "$out" | grep -F "$tokIn" >/dev/null \
      || cf "(b) release.sh --help dropped a usage example added at the END of its examples — its window is not tracking the last example: $out"
    printf '%s\n' "$out" | grep -F "$tokOut" >/dev/null \
      && cf "(b) release.sh --help printed a header line BELOW its last usage example — it has been put on the header-block rule, which floods its help with operator notes that are not help text"
  fi

  finish "each --help window ends where its own rule says: the header-block renderers print to the LAST line of their header (a tail sentinel proves it), and release.sh prints to its LAST USAGE EXAMPLE and no further — both directions asserted, corpus derived by behaviour over $n tool(s)"
  teardown
}

# =============================================================================
# CASE — NO DOCTRINE SHEET WRITES A COUNT OF ITS OWN RULE SET.
#
# The § A headings are the list; a number written above them goes stale when the sheet grows.
# THIS ASSERTS THE SHAPE, NOT THE TRUTH: whether a count is correct cannot be parsed, its
# absence can. Scoped to class lines and adopt lines, because a wider pattern fires on
# legitimate prose: a single named rule, a ratio, a quoted old count.
# =============================================================================
case_doctrine_states_no_rule_count() {
  cf_reset
  make_sandbox
  local dd="$REAL_REPO_ROOT/process/doctrine"
  if [ ! -d "$dd" ]; then skp "no doctrine sheet writes a count of its own rule set" "process/doctrine/ absent"; teardown; return; fi

  local n; n="$(ls "$dd"/*.md 2>/dev/null | wc -l | tr -d ' ')"
  [ "${n:-0}" -ge 2 ] \
    || _fixture_die "case_doctrine_states_no_rule_count: only ${n:-0} doctrine sheet(s) scanned — the operand was lost, which is not the same as a clean corpus."

  local pat='^\*\*KIT-CLASS.*\b(one|two|three|four|five|six|seven|eight|nine|ten) (rules?|points?|checks?|invariants?)\b|^\*\*How to adopt:\*\*.*\b(one|two|three|four|five|six|seven|eight|nine|ten) (rules?|points?)\b'

  # INSTRUMENT: the pattern must MATCH a known-bad line, or every green below is vacuous.
  printf '%s\n' '**KIT-CLASS: KIT.** Seven rules for the case where your project is not the end of the line:' > "$SB_TMP/known-bad.md"
  grep -qiE "$pat" "$SB_TMP/known-bad.md" \
    || _fixture_die "case_doctrine_states_no_rule_count: the pattern does not match a known-bad line, so it would report a clean corpus whatever the sheets said."

  local bad
  bad="$( { grep -rniE "$pat" "$dd" 2>/dev/null || true; } )"
  [ -z "$bad" ] \
    || cf "a doctrine sheet writes a count of its own rule set — the § A headings ARE the list, and the sheets that already carry this repair say why: $(printf '%s' "$bad" | tr '\n' '|')"

  finish "no doctrine sheet's class line or adopt line writes a count of its own rule set ($n sheets scanned; MID-SECTION introducers like 'What keeps it honest:' are NOT covered by this pattern — a wider one fires on a named single rule and on a ratio, both legitimate and both present)"
  teardown
}

# ── THE CLI-SHAPE EXEMPT CLASSES, derived ONCE. ──────────────────────────────
# Several cases need the shipped programs the CLI shape does not bind. The classes are
# authored in process/contracts/issue-creation.md § 3, between markers. Prints one prefix
# per line; the caller must refuse empty output, since with none derived every hook reads
# as a violation.
_cli_exempt_prefixes() {
  local sheet="$REAL_REPO_ROOT/process/contracts/issue-creation.md"
  [ -f "$sheet" ] || return 0
  awk '/CLI-SHAPE-EXEMPT-CLASSES:BEGIN/,/CLI-SHAPE-EXEMPT-CLASSES:END/' "$sheet" \
    | grep -oE '`[.a-z][a-z._/-]*`' | tr -d '`' | sort -u
}

# ── WHAT COUNTS AS A SHIPPED PROGRAM, and HOW IT IS INVOKED. ─────────────────
# ONE derivation, used by every case that walks the shipped programs, so a widening lands at
# every site at once. Membership and invocation form both come from the shebang: a shell
# program is executed directly; the Python tools are deliberately NOT executable, so they run
# through their interpreter (executed directly they exit 126, a false red).
# Prints the argv prefix to invoke <file> with, or nothing if <file> is not a shipped program.
_cli_invocation() {  # <abs-path-in-real-tree> — echoes the command prefix, or nothing
  local sb; sb="$(head -1 "$1" 2>/dev/null)"
  case "$sb" in
    '#!'*sh)      echo "SHELL" ;;        # a POSIX-shell program — executed directly
    '#!'*python3*) echo "python3" ;;     # run through its interpreter; the mode bit stays off
    '#!'*python*)  echo "python" ;;
    *)            : ;;                   # not a program at all
  esac
}

# =============================================================================
# CASE — THE CLI SHAPE HOLDS ACROSS THE WHOLE SHIPPED SET, DERIVED NOT LISTED.
#
# contracts/issue-creation.md § 3 binds every command-line tool the kit ships: a usage
# request always succeeds, and an unrecognised option refuses with status 2, NAMING it. The
# population is the manifest; what the shape does NOT bind is derived from that sheet's
# CLI-SHAPE-EXEMPT-CLASSES block. `</dev/null` is load-bearing on every invocation: a
# stdin-reading tool reached without it hangs the suite.
# =============================================================================
case_cli_shape_across_the_shipped_set() {
  cf_reset
  make_sandbox
  publish_sandbox

  # ── THE POPULATION IS THE MANIFEST, AND THE EXEMPTIONS ARE THE CONTRACT'S OWN. A glob over
  #    scripts/*.sh would judge an adopter's own files and miss hooks/, consumers/ and
  #    setup.sh; a name list here would spell "not covered" and "not applicable" alike.
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  local sheet="$REAL_REPO_ROOT/process/contracts/issue-creation.md"
  [ -f "$man" ] \
    || _fixture_die "case_cli_shape_across_the_shipped_set: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  [ -f "$sheet" ] \
    || _fixture_die "case_cli_shape_across_the_shipped_set: process/contracts/issue-creation.md is absent — with no exempt classes derived, every hook and library would look like a contract violation."

  local exempt
  exempt="$(_cli_exempt_prefixes)"
  [ -n "$exempt" ] \
    || _fixture_die "case_cli_shape_across_the_shipped_set: could not derive the exempt classes out of issue-creation.md's CLI-SHAPE-EXEMPT-CLASSES block. With none derived every hook and library reads as a violation; with the derivation reading the wrong block every tool reads as exempt. Both are silent."

  # ── AN OVER-BROAD PREFIX EXEMPTS THE WHOLE TREE, and every other arm reads that as health.
  #    The derivation harvests backticked paths from the block's prose, so a backticked
  #    NON-path (a bare `.`) would become a prefix matching everything.
  local e
  for e in $exempt; do
    case "$e" in
      */) : ;;                       # a directory prefix is the normal shape
      *.sh|*.md|*/*) : ;;            # a specific file, or any path with a separator
      *) cf "issue-creation.md's CLI-SHAPE-EXEMPT-CLASSES block yields the exempt prefix '$e', which names no directory and no file — a prefix this broad matches most of the tree and silently exempts it from the CLI shape. Almost certainly a backticked NON-path in that block's prose (the sourcing operator, a flag, a bare extension) being harvested as a path: spell it as a word instead of in backticks. Nothing between those markers may put a non-path in backticks." ;;
    esac
  done

  # ── THE SECOND DIRECTION, and it is why an exemption cannot rot here: every prefix the contract
  #    declares must still match something the kit ships. A class that quietly matches nothing is
  #    coverage shrinking with nothing red to show it.
  local stale=""
  for e in $exempt; do
    grep -v '^#' "$man" | awk '{print $2}' | grep "^${e}" >/dev/null \
      || stale="$stale $e"
  done
  [ -z "$stale" ] \
    || cf "issue-creation.md exempts path prefix(es) the kit no longer ships —$stale. An exemption naming nothing is coverage shrinking silently; delete the class deliberately or restore the file"

  local rel f base out rc n=0 skipped=0 skiplist="" unreached=0 unreachedlist=""
  # ── THE DISCLOSURE OPERANDS: the finish line names the invocation shapes walked and, by
  #    name, every shebang-carrying entry this predicate cannot invoke, so a program in a new
  #    language is a NAMED outspan instead of a silent absence.
  local shapes="" outspan=""
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    # THE SHEBANG IS READ FROM THE REAL TREE, the execution happens in the SANDBOX: read from
    # the sandbox, a file it does not carry would look like a file that is not a program.
    # `_cli_invocation` decides both membership and invocation form.
    local interp; interp="$(_cli_invocation "$REAL_REPO_ROOT/$rel")"
    if [ -z "$interp" ]; then
      # NOT A PROGRAM, or one in a language this predicate cannot invoke: only the second is
      # disclosed.
      case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in
        '#!'*) outspan="$outspan ${rel}" ;;
      esac
      continue
    fi
    case " $shapes " in *" $interp "*) : ;; *) shapes="$shapes $interp" ;; esac

    local skip=0
    for e in $exempt; do case "$rel" in "$e"*) skip=1 ;; esac; done
    if [ "$skip" -eq 1 ]; then skipped=$(( skipped + 1 )); skiplist="$skiplist $rel"; continue; fi

    # BOUND, but is it REACHABLE? Tools run in the sandbox, never the real tree, because a
    # tool that violates the contract may do real work. A bound tool the sandbox does not
    # carry is COUNTED AND NAMED as a hole, never skipped.
    f="$SB_WORK/$rel"
    if [ ! -f "$f" ]; then
      unreached=$(( unreached + 1 )); unreachedlist="$unreachedlist $rel"; continue
    fi

    base="$(basename "$f")"
    n=$((n+1))

    # INVOKED BY THE FORM ITS OWN SHEBANG DECLARES (see _cli_invocation), held as two words
    # rather than an argv array.
    local iv_cmd iv_arg
    if [ "$interp" = "SHELL" ]; then iv_cmd="$f"; iv_arg=""; else iv_cmd="$interp"; iv_arg="$f"; fi
    if [ -n "$iv_arg" ]; then
      out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 "$iv_cmd" "$iv_arg" --help </dev/null 2>&1 )"; rc=$?
    else
      out="$( cd "$SB_WORK" && "$iv_cmd" --help </dev/null 2>&1 )"; rc=$?
    fi
    [ "$rc" -eq 0 ] || cf "$rel --help exited $rc — a usage request must ALWAYS succeed (§ 3)"
    # NAMING ITSELF IS THE EFFECT ASSERTION: an rc-only check passes a tool with no --help arm
    # that simply does its job and exits 0.
    printf '%s\n' "$out" | grep -F "$base" >/dev/null \
      || cf "$rel --help exited 0 but its output never names $base — this is satisfied by a tool with no usage handler that just ran: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"

    if [ -n "$iv_arg" ]; then
      out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 "$iv_cmd" "$iv_arg" --not-a-real-flag </dev/null 2>&1 )"; rc=$?
    else
      out="$( cd "$SB_WORK" && "$iv_cmd" --not-a-real-flag </dev/null 2>&1 )"; rc=$?
    fi
    [ "$rc" -eq 2 ] \
      || cf "$rel: an unrecognised option exited $rc, want 2 — § 3 names ONE status across the shipped set: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
    printf '%s\n' "$out" | grep -F -- '--not-a-real-flag' >/dev/null \
      || cf "$rel: the refusal does not NAME the option it refused (§ 3), so the caller cannot tell which flag was wrong: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
  done <<EOF
$(grep -v '^#' "$man" | awk '{print $2}')
EOF

  # ── INSTRUMENT CHECKS. Neither is a typed floor: both are comparisons over the derived set.
  [ "$n" -gt 0 ] \
    || _fixture_die "case_cli_shape_across_the_shipped_set: not one bound tool was found in the manifest — the case would report PASS over an empty set."
  [ "$skipped" -gt 0 ] \
    || cf "(instrument) not one manifest path matched an exempt class, though the contract declares several — the prefix match stopped working, and every tool is now being judged including the ones the contract says are not bound"
  # ── THE ACCOUNTING MUST BALANCE: every shipped program is exempt, exercised, or bound but
  #    unreachable. The recount uses the same `_cli_invocation` predicate as the walk.
  local shellprogs=0
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -n "$(_cli_invocation "$REAL_REPO_ROOT/$rel")" ] && shellprogs=$(( shellprogs + 1 ))
  done <<EOF
$(grep -v '^#' "$man" | awk '{print $2}')
EOF
  [ "$(( n + skipped + unreached ))" -eq "$shellprogs" ] \
    || cf "(instrument) the population does not balance: $shellprogs shipped shell program(s), but $n exercised + $skipped exempt + $unreached unreachable = $(( n + skipped + unreached )). A member left the walk without being counted"

  # ── A TARGETED PROBE the generic sweep cannot reach.
  #    move-issue.sh takes positionals, so a dash-leading token is caught BEFORE the
  #    option loop or it becomes the issue id and dies on the arity check instead —
  #    refused with the status a MISSING ARGUMENT gets, never naming the flag.
  out="$( cd "$SB_WORK" && "$SB_WORK/scripts/move-issue.sh" --not-a-real-flag in_progress --role Dev </dev/null 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] \
    || cf "move-issue.sh: a dash-leading FIRST token exited $rc, want 2 — it was taken as the issue id rather than refused as an option: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F -- '--not-a-real-flag' >/dev/null \
    || cf "move-issue.sh: the refusal does not name the dash-leading token it refused: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # ── INSTRUMENT CHECK. Both probes above must be capable of FAILING. A script with no
  #    argument handling whatsoever must fail both — written OUTSIDE scripts/ so the
  #    glob above cannot pick it up and turn the control into a subject.
  local probe="$SB_TMP/no-handlers.sh"
  printf '#!/usr/bin/env bash\necho ok\n' > "$probe"; chmod +x "$probe"
  out="$( "$probe" --help </dev/null 2>&1 )"
  printf '%s\n' "$out" | grep -F 'no-handlers.sh' >/dev/null \
    && cf "(control) the --help probe PASSED a script with no usage handler — it is measuring nothing"
  out="$( "$probe" --not-a-real-flag </dev/null 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] \
    && cf "(control) the refusal probe PASSED a script with no argument handling — it is measuring nothing"

  finish "the CLI shape across the shipped set: every tool's usage request exits 0 and names the tool, and every unrecognised option exits 2 and names the option — asserted over $n tool(s) DERIVED FROM process/KIT-MANIFEST, so a file the adopter was told to add is not judged against our contract. NOT BOUND, and derived from issue-creation.md's own CLI-SHAPE-EXEMPT-CLASSES block rather than typed here — $skipped shipped program(s) in the declared classes (protocol-invoked, sourced, vendored):$skiplist. Every declared prefix was asserted to still match something. NOT EXERCISED, and this is a HOLE rather than an exemption — $unreached bound tool(s) the sandbox does not carry, so nothing here judged them:${unreachedlist:- (none)}. THE POPULATION IS EVERY MANIFEST ENTRY WHOSE SHEBANG NAMES AN INVOCATION FORM THIS CASE KNOWS, invoked by that form — shape(s) walked:${shapes:- (none)}; a shell program is executed directly, an interpreted one that is deliberately non-executable is run through its interpreter. NOT REACHED BY THE PREDICATE AT ALL, named rather than dropped, because a population that under-reaches is silent in a way an exemption never is — shebang-carrying manifest entr(ies) in a language this case cannot invoke:${outspan:- (none)}"
  teardown
}

# =============================================================================
# CASE — A USAGE REQUEST IS ANSWERED BEFORE ANY ARGUMENT IS INTERPRETED, OVER scripts/.
#
# contracts/issue-creation.md § 3: the request "is answered before any argument is interpreted".
# A --help that follows an unknown option or a surplus positional must still exit 0 naming the
# tool; a tool that parses left to right refuses at the first bad argument instead. The
# population is the bound programs under scripts/ in the manifest, derived as the CLI-shape
# case derives it; bound programs elsewhere are named in the finish line, not judged here.
# =============================================================================
case_usage_request_is_answered_before_any_argument() {
  cf_reset
  make_sandbox
  publish_sandbox
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" exempt rel e skip interp f base out rc n=0 elsewhere="" lead
  [ -f "$man" ] || _fixture_die "case_usage_request_is_answered_before_any_argument: process/KIT-MANIFEST is absent."
  exempt="$(_cli_exempt_prefixes)"
  [ -n "$exempt" ] || _fixture_die "case_usage_request_is_answered_before_any_argument: no exempt class derived from issue-creation.md — every library would be judged."
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    interp="$(_cli_invocation "$REAL_REPO_ROOT/$rel")"
    [ -n "$interp" ] || continue
    skip=0; for e in $exempt; do case "$rel" in "$e"*) skip=1 ;; esac; done
    [ "$skip" -eq 0 ] || continue
    case "$rel" in scripts/test/*) continue ;; scripts/*|setup.sh|install-kit.sh|consumers/*) : ;; *) elsewhere="$elsewhere $rel"; continue ;; esac
    # install-kit.sh is not copied into the sandbox: it reads nothing before a usage request, so its own copy is driven.
    f="$SB_WORK/$rel"; [ "$rel" != install-kit.sh ] || f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || { cf "$rel is bound and shipped but the sandbox does not carry it"; continue; }
    base="$(basename "$f")"; n=$((n+1))
    for lead in --not-a-real-flag not-a-real-positional; do
      if [ "$interp" = "SHELL" ]; then
        out="$( cd "$SB_WORK" && "$f" "$lead" --help </dev/null 2>&1 )"; rc=$?
      else
        out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 "$interp" "$f" "$lead" --help </dev/null 2>&1 )"; rc=$?
      fi
      [ "$rc" -eq 0 ] || cf "$rel $lead --help exited $rc — the argument before it was interpreted first: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-140)"
      printf '%s\n' "$out" | grep -F "$base" >/dev/null \
        || cf "$rel $lead --help did not print usage naming $base: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-140)"
    done
  done <<MANIFEST_EOF
$(grep -v '^#' "$man" | awk '{print $2}')
MANIFEST_EOF
  [ "$n" -gt 0 ] || _fixture_die "case_usage_request_is_answered_before_any_argument: no bound program under scripts/, setup.sh, install-kit.sh or consumers/ — the case would pass over nothing."
  local made
  made="$(find "$SB_WORK/progress" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
  [ "$made" = "0" ] || cf "$made card(s) were created by usage requests"
  # The harness itself is not in the sandbox; its own copy is driven directly, which the pre-scan makes safe.
  for lead in --not-a-real-flag not-a-real-positional; do
    out="$( "$REAL_REPO_ROOT/scripts/test/run.sh" "$lead" --help </dev/null 2>&1 )"; rc=$?
    [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -F 'run.sh' >/dev/null \
      || cf "scripts/test/run.sh $lead --help exited $rc or printed no usage: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-140)"
  done
  finish "a usage request after an unknown option or a surplus positional exits 0 naming the tool, over $n bound program(s) under scripts/, setup.sh, install-kit.sh and consumers/ derived from process/KIT-MANIFEST, plus scripts/test/run.sh driven in place. Bound programs elsewhere, not judged here:${elsewhere:- (none)}"
  teardown
}

# =============================================================================
# CASE — find-polluter.sh RUNS EACH MATCHED PATH WHOLE, INVOKED BY PATH FROM THE PROJECT ROOT.
#
# A word-split loop breaks a path holding a space into fragments that never run, and then
# reports clean over a test that never executed. Invoked the way its docs show: from the project
# root, by its path under .claude/skills/.
# =============================================================================
case_find_polluter_runs_each_path_whole() {
  cf_reset
  local L="find-polluter.sh runs a test whose path holds a space as one test, invoked by path from the project root"
  local rel=".claude/skills/systematic-debugging/find-polluter.sh" out rc
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/$(dirname "$rel")" "$SB_WORK/src/with space"
  cp "$REAL_REPO_ROOT/$rel" "$SB_WORK/$rel"
  printf 'true\n' > "$SB_WORK/src/a.test.ts"
  printf 'mkdir -p polluted/.git\n' > "$SB_WORK/src/with space/p.test.ts"
  rc=0; out="$( cd "$SB_WORK" && TEST_CMD=sh "$SB_WORK/$rel" 'polluted/.git' './src/*.test.ts' 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "the run exited $rc, want 1 (a polluter found): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Testing: ./src/with space/p.test.ts' >/dev/null \
    || cf "the spaced path was not run as one test: $(printf '%s\n' "$out" | grep -F 'Testing:' | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F 'FOUND POLLUTER' >/dev/null || cf "the polluter was not found"
  [ -d "$SB_WORK/polluted/.git" ] || cf "(control) the polluting test never ran"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — find-polluter.sh REFUSES, before any verdict, when TEST_CMD is not a runnable command.
# A runner that does not exist runs nothing for every file; reporting "all tests clean" over that
# is a verdict over an unseen population.
#   (a) TEST_CMD=nonexistent-runner: nonzero, a message naming the runner, no "clean" line;
#   (b) a runner that exists but cannot run the file (exit 127) refuses the same way;
#   (c) CONTROL: a real runner over the same files reports clean.
# =============================================================================
case_find_polluter_refuses_an_unrunnable_test_command() {
  cf_reset
  local L="find-polluter.sh refuses a TEST_CMD that is not runnable instead of reporting clean"
  local rel=".claude/skills/systematic-debugging/find-polluter.sh" out rc
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  make_sandbox
  mkdir -p "$SB_WORK/$(dirname "$rel")" "$SB_WORK/src"
  cp "$REAL_REPO_ROOT/$rel" "$SB_WORK/$rel"
  printf 'true\n' > "$SB_WORK/src/a.test.ts"
  printf 'true\n' > "$SB_WORK/src/b.test.ts"

  rc=0; out="$( cd "$SB_WORK" && TEST_CMD=nonexistent-runner "$SB_WORK/$rel" 'polluted/.git' './src/*.test.ts' 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a nonexistent TEST_CMD exited 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F 'nonexistent-runner' >/dev/null || cf "(a) the refusal does not name the runner: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F 'all tests clean' >/dev/null && cf "(a) a clean verdict was printed over a runner that never ran"

  rc=0; out="$( cd "$SB_WORK" && TEST_CMD="sh -c exit127-no-such-command --" "$SB_WORK/$rel" 'polluted/.git' './src/*.test.ts' 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) a runner that exits 127 on every file exited 0"
  printf '%s' "$out" | grep -F 'all tests clean' >/dev/null && cf "(b) a clean verdict was printed over a runner that exited 127"

  rc=0; out="$( cd "$SB_WORK" && TEST_CMD=sh "$SB_WORK/$rel" 'polluted/.git' './src/*.test.ts' 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) control: a real runner over clean files exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F 'all tests clean' >/dev/null || cf "(c) control: no clean verdict from a real runner"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — the brainstorming companion's stop-server.sh leaves no `server-info` behind.
# The skill reads an existing `server-info` as "the server is alive", so a stopped server that
# keeps it reads as running. A background `sleep` stands in for the server: the stop command
# needs a pid, not Node. A session directory under /tmp is deleted whole by design, so there would be
# nothing to read there: the session is built outside /tmp (sandbox_outside_tmp, lib/fixtures.sh).
#   (a) stop: status stopped, process gone, no server-info, a server-stopped marker, the
#       persistent session directory kept;
#   (b) CONTROL: the process was alive before the stop, and server-info was present.
# =============================================================================
case_brainstorm_stop_server_leaves_no_server_info() {
  cf_reset
  local L="brainstorming's stop-server.sh removes server-info and writes server-stopped, so a stopped companion does not read as alive"
  local rel=".claude/skills/brainstorming/scripts/stop-server.sh" out rc pid sess
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  make_sandbox
  sandbox_outside_tmp || { teardown; skp "$L" "no directory outside /tmp to hold the session, where stop-server.sh would delete it whole: the sandbox is under /tmp and /var/tmp could not be used"; return; }
  sess="$SB_OUT/.brainstorm/s1"
  mkdir -p "$sess/state"
  # The stand-in is started by a command substitution, so its parent exits at once and this shell holds no job to
  # report: a job of this shell that the stop kills printed "Terminated" on a passing run's stderr.
  pid="$(sleep 60 </dev/null >/dev/null 2>&1 & printf '%s' "$!")"
  printf '%s\n' "$pid" > "$sess/state/server.pid"
  printf '{"type":"server-started"}\n' > "$sess/state/server-info"
  printf 'log\n' > "$sess/state/server.log"
  kill -0 "$pid" 2>/dev/null || cf "(b) control: the stand-in process was not alive before the stop"
  rc=0; out="$(bash "$REAL_REPO_ROOT/$rel" "$sess" 2>&1)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the stop exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F '"stopped"' >/dev/null || cf "(a) no stopped status: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  kill -0 "$pid" 2>/dev/null && { cf "(a) the process is still alive"; kill -9 "$pid" 2>/dev/null; }
  wait "$pid" 2>/dev/null || true
  [ ! -e "$sess/state/server-info" ] || cf "(a) server-info remains after the stop"
  [ -f "$sess/state/server-stopped" ] || cf "(a) no server-stopped marker after the stop"
  [ -d "$sess" ] || cf "(a) the persistent session directory was deleted"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — brainstorming's start-server.sh --foreground RECORDS THE SERVER'S OWN PID.
# stop-server.sh signals the recorded pid and says stopped once it is gone; a wrapper's pid left the server
# running. A stand-in `node` on PATH writes its own pid, and the pid the start recorded must be that one.
# =============================================================================
case_brainstorm_foreground_start_records_the_servers_pid() {
  cf_reset
  local L="brainstorming's start-server.sh --foreground records the pid of the server process itself, not of a wrapper around it"
  local rel=".claude/skills/brainstorming/scripts/start-server.sh" rec pf i wrap
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  make_sandbox
  mkdir -p "$SB_TMP/bin" "$SB_TMP/proj"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "$$" > "$STUB_PID_OUT"' 'trap '"'"'kill "$c" 2>/dev/null; exit 0'"'"' TERM' 'sleep 30 & c=$!' 'wait "$c"' > "$SB_TMP/bin/node"
  chmod +x "$SB_TMP/bin/node"
  STUB_PID_OUT="$SB_TMP/stub.pid" PATH="$SB_TMP/bin:$PATH" bash "$REAL_REPO_ROOT/$rel" --foreground --project-dir "$SB_TMP/proj" >/dev/null 2>&1 &
  wrap=$!
  i=0; while [ ! -s "$SB_TMP/stub.pid" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
  [ -s "$SB_TMP/stub.pid" ] || cf "(instrument) the stand-in server never started"
  pf=""; for rec in "$SB_TMP"/proj/.brainstorm/*/state/server.pid; do [ -f "$rec" ] && pf="$rec"; done
  [ -n "$pf" ] || cf "(record) no server.pid was written"
  [ -z "$pf" ] || [ "$(cat "$pf")" = "$(cat "$SB_TMP/stub.pid" 2>/dev/null)" ] || cf "(record) server.pid holds $(cat "$pf"), the server process is $(cat "$SB_TMP/stub.pid" 2>/dev/null)"
  kill "$(cat "$SB_TMP/stub.pid" 2>/dev/null)" 2>/dev/null || true
  kill "$wrap" 2>/dev/null || true
  wait "$wrap" 2>/dev/null || true
  finish "$L"
  teardown
}

# =============================================================================
# CASE — brainstorming's stop-server.sh READS A ZOMBIE SERVER AS STOPPED.
# A server that has exited and that its parent has not reaped (a container started without an init)
# still answers kill -0; read as alive, it would draw a SIGKILL, which a zombie does not answer, and the
# stop would report "process still running". ps -o stat= names it with a Z. The control: a live server
# that ignores TERM is still killed before the stop says stopped.
# =============================================================================
case_brainstorm_stop_server_reads_a_zombie_server_as_stopped() {
  cf_reset
  local L="brainstorming's stop-server.sh reports a server that has exited and is not yet reaped (a zombie) as stopped, and still kills a live server that ignores TERM before it says stopped"
  local rel=".claude/skills/brainstorming/scripts/stop-server.sh" out rc sess live i st
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  [ -n "$(ps_stat "$$")" ] || { skp "$L" "ps -o stat= names no state on this machine, so a zombie cannot be told"; return; }
  make_sandbox
  if ! zombie_start; then
    st="$(ps_stat "${ZOMBIE_PID:-x}")"; zombie_stop; teardown
    _fixture_die "case_brainstorm_stop_server_reads_a_zombie_server_as_stopped: no zombie within five seconds (pid '$ZOMBIE_PID', ps says '$st')."
  fi
  sess="$SB_TMP/zombie"; mkdir -p "$sess/state"
  printf '%s\n' "$ZOMBIE_PID" > "$sess/state/server.pid"
  printf '{"type":"server-started"}\n' > "$sess/state/server-info"
  rc=0; out="$(bash "$REAL_REPO_ROOT/$rel" "$sess" 2>&1)" || rc=$?
  st="$(ps_stat "$ZOMBIE_PID")"
  case "$st" in Z*) ;; *) cf "(instrument) the server was no longer a zombie when the stop ended (ps says '$st'), so the zombie rows prove nothing" ;; esac
  zombie_stop
  [ "$rc" -eq 0 ] || cf "(zombie) the stop exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F '"stopped"' >/dev/null || cf "(zombie) no stopped status: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  # The control: a live server that ignores TERM.
  sess="$SB_TMP/live"; mkdir -p "$sess/state"
  bash -c 'trap "" TERM; echo ready > "$1"; exec sleep 60' _ "$SB_TMP/ready" & live=$!
  i=0; while [ ! -s "$SB_TMP/ready" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
  [ -s "$SB_TMP/ready" ] || cf "(control) the stand-in server never said it was ready"
  printf '%s\n' "$live" > "$sess/state/server.pid"
  rc=0; out="$(bash "$REAL_REPO_ROOT/$rel" "$sess" 2>&1)" || rc=$?
  st="$(ps_stat "$live")"
  case "$st" in ''|Z*) ;; *) cf "(control) the stop returned while the server still runs (ps says '$st'): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"; kill -9 "$live" 2>/dev/null ;; esac
  wait "$live" 2>/dev/null
  [ "$rc" -eq 0 ] || cf "(control) the stop exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s' "$out" | grep -F '"stopped"' >/dev/null || cf "(control) no stopped status: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — brainstorming's server.cjs READS A ZOMBIE OWNER AS EXITED.
# The server shuts down once its owner process has exited; an owner that has exited and that its parent
# has not reaped still answers the signal. ownerAlive() is taken from the shipped server.cjs and asked
# about: a zombie (exited); the same zombie with no ps on PATH (alive: the signal's answer stands); a
# live process (alive); a reaped one (exited).
# =============================================================================
case_brainstorm_server_reads_a_zombie_owner_as_exited() {
  cf_reset
  local L="brainstorming's server.cjs reads an owner that has exited and is not yet reaped (a zombie) as exited, keeps the signal's answer when ps cannot run, and still reads a live owner as alive and a reaped one as exited"
  local rel=".claude/skills/brainstorming/scripts/server.cjs" fn nodebin nops out pid st
  if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then skp "$L" "$rel absent"; return; fi
  nodebin="$(command -v node 2>/dev/null)" || { skp "$L" "node absent: the brainstorming server runs on node"; return; }
  [ -n "$(ps_stat "$$")" ] || { skp "$L" "ps -o stat= names no state on this machine, so a zombie cannot be told"; return; }
  fn="$(sed -n '/^  function ownerAlive() {$/,/^  }$/p' "$REAL_REPO_ROOT/$rel")"
  [[ "$fn" == *'process.kill(ownerPid, 0)'* ]] \
    || _fixture_die "case_brainstorm_server_reads_a_zombie_owner_as_exited: no ownerAlive() with a process.kill probe in $rel."
  _bs_owner() {   # <pid> — what ownerAlive() says of it
    "$nodebin" -e "let ownerPid = Number(process.argv[1]);
$fn
console.log(ownerAlive() ? 'alive' : 'exited');" "$1" 2>&1
  }
  if ! zombie_start; then
    st="$(ps_stat "${ZOMBIE_PID:-x}")"; zombie_stop
    _fixture_die "case_brainstorm_server_reads_a_zombie_owner_as_exited: no zombie within five seconds (pid '$ZOMBIE_PID', ps says '$st')."
  fi
  out="$(_bs_owner "$ZOMBIE_PID")"
  [ "$out" = exited ] || cf "(zombie) ownerAlive() read a zombie owner as '$(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)', not exited"
  nops="$(mktemp -d)"; _scratch_register "$nops"
  out="$(PATH="$nops" _bs_owner "$ZOMBIE_PID")"
  [ "$out" = alive ] || cf "(no ps) with ps out of reach ownerAlive() read the zombie as '$(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)', not alive (the signal's answer)"
  rm -rf "$nops"
  st="$(ps_stat "$ZOMBIE_PID")"
  case "$st" in Z*) ;; *) cf "(instrument) the owner was no longer a zombie after the reads (ps says '$st'), so the zombie rows prove nothing" ;; esac
  zombie_stop
  sleep 60 & pid=$!
  out="$(_bs_owner "$pid")"
  [ "$out" = alive ] || cf "(control) ownerAlive() read a live owner as '$(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)', not alive"
  kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  out="$(_bs_owner "$pid")"
  [ "$out" = exited ] || cf "(control) ownerAlive() read a reaped owner as '$(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)', not exited"
  unset -f _bs_owner
  finish "$L"
}

# =============================================================================
# CASE — brainstorming's companion UPGRADES A WEBSOCKET ONLY FOR A CLIENT THAT HOLDS ITS TOKEN, AND NAMES ITS OWN ORIGIN.
# The socket carries a user's selection to the agent, which reads it as the user's choice, and a page open in
# the same browser can reach 127.0.0.1. The real server.cjs is started on a free port and a small client asks
# for the upgrade: the token in the URL it printed, with the server's own origin or none, upgrades; no token,
# a wrong one, a foreign origin or the origin `null` is refused with 403. The page still serves with the
# token's query string. start-server.sh's /tmp fallback is an owner-only directory named at random, not a pid
# and a clock. Each check is ablated in a copy: the token check, the origin check, and the directory's name.
# SKIPs without node. A forged value is never accepted; what the agent then does with an answer is not tested.
# =============================================================================
case_brainstorm_server_gates_its_websocket_on_a_token_and_an_origin() {
  cf_reset
  local L="brainstorming's server.cjs upgrades a WebSocket only for a client holding the session token that names no origin or the server's own, and start-server.sh makes an owner-only, randomly named session directory under /tmp"
  local dir=".claude/skills/brainstorming/scripts" nodebin abl sess perm tdir
  if [ ! -f "$REAL_REPO_ROOT/$dir/server.cjs" ]; then skp "$L" "$dir/server.cjs absent"; return; fi
  nodebin="$(command -v node 2>/dev/null)" || { skp "$L" "node absent: the brainstorming server runs on node"; return; }
  make_sandbox
  cat > "$SB_TMP/ws.js" <<'WSEOF'
const http = require('http')
const [port, p, origin] = process.argv.slice(2)
const headers = { Connection: 'Upgrade', Upgrade: 'websocket', 'Sec-WebSocket-Version': '13', 'Sec-WebSocket-Key': 'dGhlIHNhbXBsZSBub25jZQ==' }
if (origin) headers.Origin = origin
const req = http.request({ host: '127.0.0.1', port, path: p, headers })
req.on('upgrade', (res, sock) => { console.log('UPGRADED ' + res.statusCode); sock.destroy(); process.exit(0) })
req.on('response', (res) => { console.log('REFUSED ' + res.statusCode); process.exit(0) })
req.on('error', (e) => { console.log('REFUSED ' + e.code); process.exit(0) })
req.end(); setTimeout(() => { console.log('TIMEOUT'); process.exit(1) }, 5000)
WSEOF
  _bs_start() {   # <scripts dir>: starts its server.cjs on a free port; sets BS_PORT BS_PID BS_TOK; 1 when it never announced itself
    local sd="$1" i
    BS_PORT="$("$nodebin" -e 'const s=require("net").createServer().listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})')"
    rm -rf "$SB_TMP/sess"; mkdir -p "$SB_TMP/sess"
    BRAINSTORM_PORT="$BS_PORT" BRAINSTORM_DIR="$SB_TMP/sess" "$nodebin" "$sd/server.cjs" > "$SB_TMP/server.out" 2>&1 &
    BS_PID=$!
    i=0; while [ ! -s "$SB_TMP/sess/state/server-info" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
    [ -s "$SB_TMP/sess/state/server-info" ] || return 1
    BS_TOK="$(sed -n 's/.*token=\([0-9a-f]*\).*/\1/p' "$SB_TMP/sess/state/server-info")"
  }
  _bs_stop() { kill "$BS_PID" 2>/dev/null; wait "$BS_PID" 2>/dev/null; return 0; }
  _bs_expect() {   # <label> <UPGRADED|REFUSED> <path> [origin]
    local got; got="$("$nodebin" "$SB_TMP/ws.js" "$BS_PORT" "$3" ${4:+"$4"} 2>&1)"
    case "$got" in "$2"*) ;; *) cf "$1: wanted $2, the client saw '$got'" ;; esac
  }

  if ! _bs_start "$REAL_REPO_ROOT/$dir"; then
    _bs_stop; teardown
    _fixture_die "case_brainstorm_server_gates_its_websocket_on_a_token_and_an_origin: the real server never wrote its info file: $(head -c 300 "$SB_TMP/server.out" 2>/dev/null)"
  fi
  [ "${#BS_TOK}" -ge 32 ] || cf "(url) the URL the server prints carries no token of 32 hex characters: $(cut -c1-220 "$SB_TMP/sess/state/server-info")"
  _bs_expect "(token, the server's own origin)" UPGRADED "/?token=$BS_TOK" "http://localhost:$BS_PORT"
  _bs_expect "(token, the loopback origin)" UPGRADED "/?token=$BS_TOK" "http://127.0.0.1:$BS_PORT"
  _bs_expect "(token, no origin)" UPGRADED "/?token=$BS_TOK"
  _bs_expect "(no token)" REFUSED "/" "http://localhost:$BS_PORT"
  _bs_expect "(a wrong token)" REFUSED "/?token=00000000000000000000000000000000" "http://localhost:$BS_PORT"
  _bs_expect "(token, a foreign origin)" REFUSED "/?token=$BS_TOK" "http://evil.example"
  _bs_expect "(token, origin null)" REFUSED "/?token=$BS_TOK" "null"
  "$nodebin" -e "require('http').get({host:'127.0.0.1',port:$BS_PORT,path:'/?token=$BS_TOK'},r=>{console.log('HTTP '+r.statusCode);process.exit(0)}).on('error',e=>{console.log('ERR '+e.code);process.exit(0)})" > "$SB_TMP/page.out" 2>&1
  [ "$(cat "$SB_TMP/page.out")" = "HTTP 200" ] || cf "(page) GET /?token=… did not answer 200: '$(cat "$SB_TMP/page.out")' — the page the user opens would be gone"
  _bs_stop

  # ABLATION: each check must be able to go red, in a copy of the scripts.
  abl="$SB_TMP/abl"; cp -R "$REAL_REPO_ROOT/$dir" "$abl"
  sed 's/!tokenOk(req)/false/' "$REAL_REPO_ROOT/$dir/server.cjs" > "$abl/server.cjs"
  if cmp -s "$abl/server.cjs" "$REAL_REPO_ROOT/$dir/server.cjs"; then cf "(ablation) '!tokenOk(req)' is not in server.cjs — re-anchor this case"
  elif _bs_start "$abl"; then _bs_expect "(ablation: token check removed, no token)" UPGRADED "/" "http://localhost:$BS_PORT"; _bs_stop
  else _bs_stop; cf "(ablation) the copy with the token check removed never started"; fi
  sed 's/!originOk(req)/false/' "$REAL_REPO_ROOT/$dir/server.cjs" > "$abl/server.cjs"
  if cmp -s "$abl/server.cjs" "$REAL_REPO_ROOT/$dir/server.cjs"; then cf "(ablation) '!originOk(req)' is not in server.cjs — re-anchor this case"
  elif _bs_start "$abl"; then _bs_expect "(ablation: origin check removed, a foreign origin)" UPGRADED "/?token=$BS_TOK" "http://evil.example"; _bs_stop
  else _bs_stop; cf "(ablation) the copy with the origin check removed never started"; fi

  # THE SESSION DIRECTORY start-server.sh makes when there is no --project-dir. A stand-in node records its BRAINSTORM_DIR.
  mkdir -p "$SB_TMP/bin"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "$BRAINSTORM_DIR" > "$STUB_DIR_OUT"' 'exit 0' > "$SB_TMP/bin/node"
  chmod +x "$SB_TMP/bin/node"
  _bs_dir() {   # <start-server.sh> [<TMPDIR to run under; with no second argument TMPDIR is unset>] -> the session directory it chose
    rm -f "$SB_TMP/stub.dir"
    if [ "$#" -ge 2 ]; then
      TMPDIR="$2" STUB_DIR_OUT="$SB_TMP/stub.dir" PATH="$SB_TMP/bin:$PATH" bash "$1" --foreground > /dev/null 2>&1 < /dev/null
    else
      env -u TMPDIR STUB_DIR_OUT="$SB_TMP/stub.dir" PATH="$SB_TMP/bin:$PATH" bash "$1" --foreground > /dev/null 2>&1 < /dev/null
    fi
    cat "$SB_TMP/stub.dir" 2>/dev/null
  }
  sess="$(_bs_dir "$REAL_REPO_ROOT/$dir/start-server.sh")"
  case "$sess" in
    /tmp/brainstorm.??????????)
      perm="$(ls -ld "$sess" | cut -c1-10)"
      [ "$perm" = "drwx------" ] || cf "(dir) the session directory $sess is $perm, not owner-only"
      rm -rf "$sess" ;;
    *) cf "(dir) the /tmp fallback is '$sess', not a /tmp/brainstorm.<ten random characters> directory from mktemp -d" ;;
  esac
  # TMPDIR is honoured, with or without a trailing slash; an empty one is the same as none
  mkdir -p "$SB_TMP/troot"
  for tdir in "$SB_TMP/troot" "$SB_TMP/troot/"; do
    sess="$(_bs_dir "$REAL_REPO_ROOT/$dir/start-server.sh" "$tdir")"
    case "$sess" in
      "$SB_TMP/troot/brainstorm."??????????) rm -rf "$sess" ;;
      *) cf "(tmpdir) with TMPDIR=$tdir the session directory is '$sess', not a brainstorm.<ten random characters> directory under it" ;;
    esac
  done
  sess="$(_bs_dir "$REAL_REPO_ROOT/$dir/start-server.sh" "")"
  case "$sess" in
    /tmp/brainstorm.??????????) rm -rf "$sess" ;;
    *) cf "(tmpdir) with TMPDIR empty the session directory is '$sess', not a /tmp/brainstorm.<ten random characters> directory" ;;
  esac
  sed 's|\$(mktemp -d "\${TMP_ROOT}/brainstorm.XXXXXXXXXX")|${TMP_ROOT}/brainstorm-$$-1|' "$REAL_REPO_ROOT/$dir/start-server.sh" > "$abl/start-server.sh"
  if cmp -s "$abl/start-server.sh" "$REAL_REPO_ROOT/$dir/start-server.sh"; then cf "(ablation) the mktemp fallback is not in start-server.sh — re-anchor this case"
  else
    sess="$(_bs_dir "$abl/start-server.sh")"
    case "$sess" in /tmp/brainstorm.??????????) cf "(ablation) with the pid-and-clock name restored the directory still read as the mktemp form: $sess" ;; esac
    case "$sess" in /tmp/brainstorm-*) rm -rf "$sess" ;; esac
  fi
  unset -f _bs_start _bs_stop _bs_expect _bs_dir
  teardown
  finish "$L"
}

# =============================================================================
# CASE — EVERY HYGIENE INSTRUMENT DECLARES ITS BLIND SPOTS, AND THE LIST IS NOT EMPTY
#
# A consumer reads `"blind_spots": []` as "this walk has no blind spots", which is false: the
# walker skips symlinks and prunes a directory set. The notice has ONE authoring site
# (walk_blind_spots in citation_index.py). The ablation empties that site in a copy and requires
# every instrument's list to come out empty, which is what the check above reads as a failure; one that
# still reports lines takes its list from somewhere else. Python is these instruments' declared
# carve-out: no interpreter SKIPs.
# PYTHONDONTWRITEBYTECODE keeps __pycache__ out of the measured tree. --root is passed
# explicitly: the default is inferred from where the FILE sits, and for the ablation copy
# that would walk the whole scratch area.
# =============================================================================
case_hygiene_instruments_declare_blind_spots() {
  cf_reset
  if ! command -v python3 >/dev/null 2>&1; then
    skp "hygiene instruments declare their blind spots" "python3 absent — these are advisory instruments and Python is their declared carve-out"
    return
  fi
  make_sandbox
  seed_issue todo "$SB_PREFIX-310" hygiene chore "Hygiene blind-spot probe"
  publish_sandbox   # cold_signal reads git history, so the sandbox must have some

  local hy="$SB_WORK/scripts/hygiene" inst n_inst=0 empty="" missing="" broke=""
  if [ ! -d "$hy" ]; then
    skp "hygiene instruments declare their blind spots" "scripts/hygiene/ absent — this kit ships no advisory instruments"
    teardown; return
  fi

  # THE LIST IS DERIVED, never typed: a new instrument is covered the day it lands.
  local instruments; instruments="$(cd "$hy" && ls ./*.py 2>/dev/null | sed 's@^\./@@' | sort)"
  [ -n "$instruments" ] \
    || _fixture_die "case_hygiene_instruments_declare_blind_spots: scripts/hygiene/ contains no *.py — the scan lost its operand rather than finding a clean set."

  for inst in $instruments; do
    n_inst=$(( n_inst + 1 ))
    local out rc
    out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$hy/$inst" --root "$SB_WORK" --json 2>&1 )"; rc=$?
    if [ "$rc" -ne 0 ]; then broke="$broke $inst"; continue; fi
    # The payload is an object, and it CARRIES the key — a missing key is a different
    # defect from an empty one and must not be reported as the same thing.
    if ! printf '%s' "$out" | PYTHONDONTWRITEBYTECODE=1 python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if isinstance(d,dict) and "blind_spots" in d else 1)' 2>/dev/null; then
      missing="$missing $inst"; continue
    fi
    printf '%s' "$out" | PYTHONDONTWRITEBYTECODE=1 python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin)["blind_spots"] else 1)' 2>/dev/null \
      || empty="$empty $inst"
  done

  # A non-zero exit is its own finding: the payload may be readable, but a refusal is not a
  # blind-spot report.
  [ -z "$broke" ]   || cf "instrument(s) exited non-zero under --json:$broke — the payload may be perfectly readable; a non-zero exit makes it a REFUSAL rather than a blind-spot report, and a declaration cannot be read out of a refusal"
  [ -z "$missing" ] || cf "instrument(s) emitted a payload with no 'blind_spots' key:$missing — a missing key is not an empty list, and removing the key would turn a false claim into a missing one"
  [ -z "$empty" ]   || cf "instrument(s) reported \"blind_spots\": [] :$empty — that asserts THERE ARE NONE, and this walker skips symlinks and prunes a directory set in the very run that printed it"

  # THE ABLATION, on a COPY of the instruments, never the real ones.
  local probe="$SB_TMP/hygiene-probe" still="" a_out
  rm -rf "$probe"; mkdir -p "$probe"; cp -R "$hy" "$probe/hygiene" 2>/dev/null
  PYTHONDONTWRITEBYTECODE=1 python3 - "$probe/hygiene/citation_index.py" 2>/dev/null <<'HY_ABLATE'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
s = re.sub(r"(\ndef walk_blind_spots\(\) -> list:.*?)\n    return \[", r"\1\n    return []\n    _ablated_unused = [", s, count=1, flags=re.S)
open(p, "w", encoding="utf-8").write(s)
HY_ABLATE
  if ! grep -qF '_ablated_unused' "$probe/hygiene/citation_index.py" 2>/dev/null; then
    cf "(ablation) the edit did not take on the copy, so nothing shows the empty-list check can fire"
  else
    for inst in $instruments; do
      a_out="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$probe/hygiene/$inst" --root "$SB_WORK" --json 2>/dev/null )"
      printf '%s' "$a_out" | PYTHONDONTWRITEBYTECODE=1 python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("blind_spots") == [] else 1)' 2>/dev/null \
        || still="$still $inst"
    done
    [ -z "$still" ] || cf "(ablation) with the one derivation emptied in a copy, these did not report an empty list:$still"
  fi

  finish "every hygiene instrument declares its blind spots and the list is NON-EMPTY ($n_inst instrument(s): $(printf '%s' "$instruments" | tr '\n' ' ')) — an empty list asserts THERE ARE NONE, which is a false claim about the subject — and emptying the one derivation in a copy empties every instrument's list, so that check can fire"
  teardown
}

# =============================================================================
# CASE — A NON-ASCII FILENAME SURVIVES THE COLD-SIGNAL HISTORY WALK.
#
# Asserts BEHAVIOUR, not a measurement: the walk's key for a non-ASCII path must be the real
# name, as `citation_index.iter_files()` spells it. Under git's default core.quotePath=true,
# `git log --name-only` returns `"caf\303\251.md"`, quotes included; survey() misses it and
# drops the file before any threshold, so the instrument under-counts with no warning. The
# probe file is planted and committed here; the board's fixtures stay ASCII. The ablation
# strips the two `-c core.quotePath=false` arguments from a copy and requires the same probe
# to go red. Python is the declared carve-out: no interpreter SKIPs.
# =============================================================================
case_cold_signal_reads_non_ascii_paths() {
  cf_reset
  if ! command -v python3 >/dev/null 2>&1; then
    skp "the cold-signal walk keys a non-ASCII path by its real name" "python3 absent — these are advisory instruments and Python is their declared carve-out"
    return
  fi
  make_sandbox
  local hy="$SB_WORK/scripts/hygiene"
  if [ ! -f "$hy/cold_signal.py" ]; then
    skp "the cold-signal walk keys a non-ASCII path by its real name" "scripts/hygiene/cold_signal.py absent — this kit ships no cold-signal instrument"
    teardown; return
  fi

  # THE FIXTURE, and it is asserted rather than assumed. A filesystem that normalises or
  # rejects the name would otherwise make this case green by having no subject.
  local probe_name='café.md'
  printf 'seeded so the walk has a non-ASCII path to key\n' > "$SB_WORK/$probe_name"
  [ -f "$SB_WORK/$probe_name" ] \
    || _fixture_die "case_cold_signal_reads_non_ascii_paths: could not create '$probe_name' in the sandbox — this filesystem did not keep the name, so there is no subject to measure."
  publish_sandbox   # the walk reads git history, so the path must be COMMITTED, not just present
  git -C "$SB_WORK" log --name-only --format= -- "$probe_name" | grep . >/dev/null \
    || _fixture_die "case_cold_signal_reads_non_ascii_paths: '$probe_name' is not in the sandbox's history after publish_sandbox — the walk would correctly report nothing and this case would assert it."

  # THE PROBE, written once and run against two trees: the shipped instrument and the
  # ablated copy. It prints one word — the key's fate — and asserts nothing itself, so the
  # shell below owns both the green and the red.
  local probe_py="$SB_TMP/non-ascii-probe.py"
  cat > "$probe_py" <<'PY'
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
from cold_signal import git_history
stats = git_history(Path(sys.argv[2]))
print("HIT" if sys.argv[3] in stats else "MISS")
PY

  local seen
  seen="$( PYTHONDONTWRITEBYTECODE=1 python3 "$probe_py" "$hy" "$SB_WORK" "$probe_name" 2>&1 )" || seen="probe failed: $seen"
  [ "$seen" = "HIT" ] \
    || cf "the shipped cold_signal.py keyed '$probe_name' as something other than its real name (probe said: $seen) — under git's default core.quotePath=true the key is the C-quoted \"caf\\303\\251.md\", survey() misses it, and the file is dropped before any threshold, so the instrument UNDER-COUNTS while printing a confident answer"

  # ── THE ABLATION, on a COPY: strip the two `-c core.quotePath=false` arguments from the
  #    invocation only, leaving the docstring that explains them.
  local ab="$SB_TMP/cold-signal-ablated"; rm -rf "$ab"; mkdir -p "$ab"
  cp -R "$hy/." "$ab/" 2>/dev/null
  if [ ! -f "$ab/cold_signal.py" ]; then
    _control_did_not_run "copy scripts/hygiene/ for the ablation"
  else
    perl -0777 -i -pe 's/"-c", "core\.quotePath=false",\n\s*//' "$ab/cold_signal.py"
    if grep -q '"-c", "core.quotePath=false"' "$ab/cold_signal.py"; then
      cf "(control) the ablation did not take on the copy — the invocation's arguments did not match the anchor, so nothing above establishes that the assertion can fire"
    else
      local ab_seen
      ab_seen="$( PYTHONDONTWRITEBYTECODE=1 python3 "$probe_py" "$ab" "$SB_WORK" "$probe_name" 2>&1 )" || ab_seen="probe failed: $ab_seen"
      [ "$ab_seen" = "MISS" ] \
        || cf "(control) stripping -c core.quotePath=false from the copy did NOT lose '$probe_name' (probe said: $ab_seen) — the assertion above is a green that could not go red, so either git's default changed or the flag is no longer what carries the name"
    fi
  fi

  finish "the cold-signal history walk keys the non-ASCII path '$probe_name' by its real name, and stripping -c core.quotePath=false from a copy loses it"
  teardown
}

# =============================================================================
# CASE — EVERY TRAVELLING SCRIPT HAS A SHEET OR SITS IN A NAMED EXEMPT CLASS.
#
# contracts/README.md states the rule in both directions. This case guards one: every
# travelling script has a sheet. The mirror (every path a sheet cites exists) is UNGUARDED.
# The harness ships and runs in the project's tree, so it has the file set the guard needs.
# The exempt classes are derived from the rule's own text, never listed here.
# =============================================================================
case_travelling_scripts_have_a_sheet() {
  cf_reset
  make_sandbox
  # The REAL tree: make_sandbox does not copy process/, and a case that skips because its
  # own operand is absent from the fixture is a skip about the fixture, not the project.
  local readme="$REAL_REPO_ROOT/process/contracts/README.md"
  local cdir="$REAL_REPO_ROOT/process/contracts"
  [ -f "$readme" ] && [ -d "$cdir" ] \
    || { skp "every travelling script has a sheet or a named exemption" "process/contracts/ is absent — this project does not carry the contract set"; teardown; return; }

  # THE OPERAND IS EVERY TRAVELLING SCRIPT (scripts/, consumers/, setup.sh, install-kit.sh) IN BOTH COMMENT
  # SYNTAXES, as contracts/README.md's recipe says.
  local exempt n=0 judged=0 skipped=0 miss="" f rel items=0 placed=""
  [ ! -f "$REAL_REPO_ROOT/process/MODULES" ] || placed="$(awk '$1 == "file" { print $3 }' "$REAL_REPO_ROOT/process/MODULES")"
  # THE EXEMPT CLASSES ARE THE NUMBERED ITEMS between the markers, each carrying a backticked
  # path prefix — not every backtick there, or a sentence in the block's prose naming a prefix
  # like `scripts/` would exempt the whole population.
  exempt="$(awk '/EXEMPT-CLASSES:BEGIN/,/EXEMPT-CLASSES:END/' "$readme" \
            | grep -E '^[[:space:]]+[0-9]+\.[[:space:]]' \
            | grep -oE '`[a-z][a-z-]*/([a-z-]+/)?`' | tr -d '`' | sort -u)"
  items="$(awk '/EXEMPT-CLASSES:BEGIN/,/EXEMPT-CLASSES:END/' "$readme" \
            | grep -cE '^[[:space:]]+[0-9]+\.[[:space:]]' || true)"
  # ANY top-level prefix, not `scripts/…` alone: consumers/ is a class too.
  [ -n "$exempt" ] \
    || _fixture_die "case_travelling_scripts_have_a_sheet: could not derive the exempt classes out of contracts/README.md — with none derived every travelling script would look owed, and with the derivation reading the wrong block every one would look exempt."

  # ── THE NUMBERED ITEMS AND THE DERIVED CLASSES MUST RECONCILE. An item whose path lost its
  #    backticks is a class the reader believes is declared and the guard cannot see — coverage
  #    shrinking with nothing red to show it. Counted, not assumed.
  local nclass; nclass="$(printf '%s\n' $exempt | grep -c . || true)"
  [ "$items" -eq "$nclass" ] \
    || cf "contracts/README.md's EXEMPT-CLASSES block holds $items numbered item(s) but yields $nclass derived class(es). An item that names its path prefix in anything but backticks is invisible to this derivation while reading, to a person, exactly like a declared exemption"

  # ── AN OVER-BROAD PREFIX EXEMPTS THE WHOLE POPULATION: every declared prefix must name
  #    something this kit ships.
  local e
  for e in $exempt; do
    [ -e "$REAL_REPO_ROOT/$e" ] || _member_removed "${e%/}/README.md" \
      || cf "contracts/README.md declares the exempt class '$e', which names nothing this kit ships. Either the class is stale — coverage shrinking silently — or the prefix is mistyped, and a mistyped prefix that happens to be broad exempts files nobody decided to exempt"
  done

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    rel="${f#$REAL_REPO_ROOT/}"
    n=$(( n + 1 ))
    # Exempt by class? The two populations are counted separately, so the floor below guards
    # the JUDGED count, which a mass exemption does move.
    local e2 skip=0
    for e2 in $exempt; do case "$rel" in "$e2"*) skip=1 ;; esac; done
    # A file process/MODULES records is a module's, placed in this project on enable: it is the project's
    # own, not part of what the kit ships, so no sheet is owed for it. Counted with the skipped.
    case "
$placed
" in *"
$rel
"*) skip=1 ;; esac
    if [ "$skip" -eq 1 ]; then skipped=$(( skipped + 1 )); continue; fi
    judged=$(( judged + 1 ))
    # Cited by some sheet — literally, or in the placeholder form a sheet may legitimately
    # use for an adopter-instance path (self-test-harness.md's scripts/test/cases/<name>.sh).
    grep -rqF "$rel" "$cdir" 2>/dev/null && continue
    grep -rqE "$(printf '%s' "${rel%/*}" | sed 's/[.[\*^$]/\\&/g')/<[a-z-]+>\.(sh|py|message)" "$cdir" 2>/dev/null && continue
    miss="$miss $rel"
  done <<EOF
$(grep -rlE '^(#|<!--) KIT-CLASS: (KIT|MIXED)' "$REAL_REPO_ROOT/scripts" "$REAL_REPO_ROOT/consumers" "$REAL_REPO_ROOT/setup.sh" "$REAL_REPO_ROOT/install-kit.sh" 2>/dev/null | sort)
EOF

  [ -z "$miss" ] \
    || cf "these travelling scripts are cited by no contract sheet and sit in no named exempt class —$miss. Either the sheet is owed or the exemption is, and contracts/README.md is where the exemption goes so the next sweep finds a decision rather than a violation"

  # ── INSTRUMENT CHECK: a sweep that JUDGED no travelling scripts reports full coverage.
  #    Asserted against the JUDGED count, not the walked one. Against the walk it could not
  #    see a mass exemption at all — exempting every file leaves the walk the same size.
  [ "$judged" -ge 12 ] \
    || cf "only $judged travelling script(s) were JUDGED (of $n walked, $skipped skipped as exempt) — expected at least 12 judged. Either the KIT-CLASS marker or the glob changed, or an exempt class has grown wide enough to swallow the population, and in both cases 'every one is covered' is true of almost nothing"

  finish "every travelling (KIT/MIXED) script is either cited by a contract sheet — literally, or in the placeholder form a sheet may use for an adopter-instance path — or sits in one of the exempt classes contracts/README.md names. THE TWO POPULATIONS ARE REPORTED SEPARATELY, because a single 'all N' over a walk that includes the exempt reads as a judged population and is not one: $n walked, $judged JUDGED against the sheets, $skipped SKIPPED by ${nclass} declared exempt class(es) — the class list DERIVED from that rule's NUMBERED ITEMS rather than retyped, reconciled against the item count, and every declared prefix asserted to still name something this kit ships"
  teardown
}

# =============================================================================
# CASE — A VALUE-TAKING OPTION GIVEN NO VALUE REFUSES, WITH STATUS 2, AND SAYS SO.
#
# An arm written `--x) VAR="${2:-}"; shift 2 ;;` reads as safe, but `shift 2` with one
# argument left returns non-zero, and under `set -e` that is exit 1, no message, nothing
# done. So every value-taking arm must call need_val. The census is static (every arm calls
# the guard, every copy of the guard is identical) and two scripts are executed, because a
# static census cannot know the guard does anything.
# =============================================================================
case_missing_option_value_refuses() {
  cf_reset
  make_sandbox
  local f base arms=0 guarded=0 defs="" bad=""

  for f in "$REAL_SCRIPTS"/*.sh; do
    [ -f "$f" ] || continue
    base="$(basename "$f")"
    # A value-taking arm is a case arm that shifts TWO. Derived, never listed.
    while IFS= read -r ln; do
      [ -n "$ln" ] || continue
      arms=$(( arms + 1 ))
      case "$ln" in
        *'need_val "$@"'*) guarded=$(( guarded + 1 )) ;;
        *) bad="$bad
    $base: $ln" ;;
      esac
    done <<EOF
$(awk '/^[[:space:]]*(-[a-zA-Z]\|)*--[a-z][a-z-]*\)/ && /shift 2/ { gsub(/^[[:space:]]+/,""); print }' "$f")
EOF
    grep -q '^need_val()' "$f" && defs="$defs $base"
  done

  [ -z "$bad" ] \
    || cf "these value-taking option arms do not call need_val — each exits 1 in silence when its value is missing, because \`shift 2\` with one argument left fails under set -e:$bad"

  # ── INSTRUMENT CHECK: the derivation still finds arms. A census that matched nothing
  #    would report "all guarded" forever.
  [ "$arms" -ge 20 ] \
    || cf "the census found only $arms value-taking arm(s) — expected at least 20. The arm shape changed, so 'every one is guarded' is true of almost nothing"

  # ONE GUARD, ONE SHAPE. Each script carries its own copy (several source nothing from
  # scripts/lib/), so the copies are held identical here rather than shared.
  local first="" body
  for base in $defs; do
    body="$(awk '/^need_val\(\)/{f=1} f{print} f&&/^}/{exit}' "$REAL_SCRIPTS/$base" | tr -d ' \n')"
    if [ -z "$first" ]; then first="$body"
    elif [ "$body" != "$first" ]; then
      cf "$base's need_val differs from the first definition — the copies of this guard must be identical, and a divergence here means one script refuses differently from its siblings for the same illegal invocation"
    fi
  done

  # ── EXECUTED, because a static census cannot know the guard does anything.
  local out rc
  rc=0; out="$( cd "$SB_WORK" && ./scripts/move-issue.sh "$SB_PREFIX-1" todo --note 2>&1 )" || rc=$?
  [ "$rc" -eq 2 ] \
    || cf "(executed) move-issue.sh with a valueless --note exited $rc, want 2: $(printf '%s' "$out" | head -1)"
  printf '%s' "$out" | grep 'requires a value' >/dev/null \
    || cf "(executed) move-issue.sh's refusal does not say the option requires a value: $(printf '%s' "$out" | head -1)"

  finish "every one of the $arms value-taking option arms across the shipped scripts calls need_val (${guarded} guarded), the guard's ${defs:+copies} are byte-identical, and a script proves it EXECUTED: a valueless --note exits 2 naming the option"
  teardown
}

# =============================================================================
# CASE — THE FLOOR CHECK EXCLUDES A FILLED GATES RECORD, AND NOTHING ELSE.
#
# The floor check above reads scripts/verify.sh through _gates_blank_commands. This proves the
# transform itself, on a COPY (instruments.md § A.2), against the REAL shape a filled GATES
# table takes: MEMBERSHIP and INJECTABILITY both matter, so the plant is verify.sh's own
# real header with a real GATES block appended, not a fixture typed fresh here.
# =============================================================================
case_gates_command_field_is_excluded_from_the_floor() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown only; this case plants into a COPY, never the sandbox's own verify.sh
  local v="$REAL_SCRIPTS/verify.sh"
  [ -f "$v" ] \
    || _fixture_die "case_gates_command_field_is_excluded_from_the_floor: scripts/verify.sh is absent — there is no GATES table to plant into."
  grep -qF 'GATES=(' "$v" \
    || _fixture_die "case_gates_command_field_is_excluded_from_the_floor: scripts/verify.sh carries no GATES=( array — the case has no anchor to plant a record beside."

  local probe="$SB_TMP/gatesprobe"; mkdir -p "$probe"
  local planted="$probe/verify.sh"

  # THE THREE WORDS, BUILT FROM PARTS: written whole, "node"/"python3"/"ruby" would sit in THIS
  # file's own source at command position (a plant, and every call below that names one as a
  # bare argument), and the harness-population arm of the case above would read this test's own
  # fixture as the harness invoking them. Splitting each defeats that without changing what
  # is planted or asked for at runtime.
  local wnode="no""de" wpy="python""3" wrb="rub""y"

  # PLANT: replace the shipped (empty, commented-out) table body with three real adopter
  # records, bounded by the array's own open/close lines — never a hand-typed fixture GATES
  # block, so a change to the real array's syntax breaks this plant rather than being missed by
  # it. The third carries a trailing comment, ordinary bash in an array.
  local r1="  \"unit|core|$wnode --test\""
  local r2="  \"lint|core|$wpy -m flake8\""
  local r3="  \"style|core|$wrb -c\"   # fast"
  awk -v r1="$r1" -v r2="$r2" -v r3="$r3" '
    /^GATES=\($/ { print; print r1; print r2; print r3; skip=1; next }
    skip && /^\)[[:space:]]*$/ { print; skip=0; next }
    skip { next }
    { print }
  ' "$v" > "$planted"
  grep -qF "$r1" "$planted" \
    || _fixture_die "case_gates_command_field_is_excluded_from_the_floor: the plant did not land — the GATES=( anchor did not match verify.sh's real array open line."

  # CONTROL 1 — UNFILTERED, the plant is found (proves the pattern still matches this shape;
  # without this the exclusion below could be silently vacuous).
  local raw_node raw_py raw_rb
  raw_node="$(_floor_hits "$wnode" "$probe" "$planted")"
  raw_py="$(_floor_hits "$wpy" "$probe" "$planted")"
  raw_rb="$(_floor_hits "$wrb" "$probe" "$planted")"
  [ -n "$raw_node" ] \
    || cf "(control) _floor_hits does not find the planted node GATES record unfiltered — the reddening control did not run, so the exclusion below is unproven"
  [ -n "$raw_py" ] \
    || cf "(control) _floor_hits does not find the planted python3 GATES record unfiltered — the reddening control did not run, so the exclusion below is unproven"
  [ -n "$raw_rb" ] \
    || cf "(control) _floor_hits does not find the planted ruby GATES record (trailing comment) unfiltered — the reddening control did not run, so the exclusion below is unproven"

  # THE FIX — filtered through _gates_blank_commands, all three records are gone, including the
  # one with a trailing comment after its closing quote.
  local filtered="$probe/verify.filtered.sh"
  _gates_blank_commands "$planted" > "$filtered"
  local got_node got_py got_rb
  got_node="$(_floor_hits "$wnode" "$probe" "$filtered")"
  got_py="$(_floor_hits "$wpy" "$probe" "$filtered")"
  got_rb="$(_floor_hits "$wrb" "$probe" "$filtered")"
  [ -z "$got_node" ] \
    || cf "the GATES record '$r1' still reads as verify.sh invoking $wnode after _gates_blank_commands — an adopter's filled gate would still false-red: $got_node"
  [ -z "$got_py" ] \
    || cf "the GATES record '$r2' still reads as verify.sh invoking $wpy after _gates_blank_commands — an adopter's filled gate would still false-red: $got_py"
  [ -z "$got_rb" ] \
    || cf "the GATES record '$r3' (trailing comment) still reads as verify.sh invoking $wrb after _gates_blank_commands — a trailing comment after the closing quote defeats the blanker: $got_rb"

  # THE ABLATION — a genuine unguarded interpreter call OUTSIDE the GATES array, planted into
  # the SAME file beside the three excluded records, must still be caught: the exclusion is the
  # array's, not the file's.
  printf '\n%s -e '"'"'ablation-plant'"'"'\n' "$wnode" >> "$planted"
  _gates_blank_commands "$planted" > "$filtered"
  local out_hits; out_hits="$(_floor_hits "$wnode" "$probe" "$filtered")"
  printf '%s' "$out_hits" | grep -F 'ablation-plant' >/dev/null \
    || cf "(ablation) a genuine unguarded $wnode call planted OUTSIDE the GATES array is not caught after filtering — the exclusion has widened past the array it is bounded to: $out_hits"
  printf '%s' "$out_hits" | grep -F -- "--test" >/dev/null \
    && cf "(ablation) the GATES record reappeared once a second $wnode call was planted — the exclusion is unstable under a second hit"

  finish "the floor check's GATES exclusion is bounded to the array: three planted GATES records ('node', 'python3', and 'ruby' with a trailing comment) are all found unfiltered (control) and all gone after _gates_blank_commands (the fix), while a genuine unguarded 'node' call planted outside the array in the same file is still caught (ablation)"
  teardown
}

# =============================================================================
# CASE — A PROJECT'S HALF OF setup.sh IS NOT JUDGED; THE KIT'S HALF IS, AND SO IS THE FILL TEXT AS IT SHIPS.
#
# Runs the floor case and the banner case themselves, each over a small tree whose setup.sh is this tree's with another FILL span:
#   (a)-(c) three ways to fill it in, each with an install from a lockfile the sandbox lacks: both cases pass
#   (d) a call past the floor above the span, (e) one below it: the floor case still reports it
#   (f) the same kind of call inside the span of a setup.sh the manifest records, so the kit's own text: both cases report it
#   (g) a filled setup.sh without its markers: the floor case names it as not read, and the banner case is N/A
# =============================================================================
case_a_projects_half_of_setup_sh_is_not_judged_and_the_kits_half_is() {
  cf_reset
  local L="the self-test reads a project's setup.sh without the project's own half: three ways to fill it in pass the floor case and the banner case, a call past the floor in the kit's half is still reported, the FILL text is read whole where it is as shipped, and without its markers the file is named as not read"
  local real="$REAL_REPO_ROOT/setup.sh" t s want got floor banner w="no""de"   # split: written whole it reads as this file's own call
  if [ ! -f "$real" ] || ! _setup_kit_half "$REAL_REPO_ROOT" >/dev/null; then
    skp_lived "$L" "setup.sh is absent or has lost its FILL markers, so there is no span to fill"; return
  fi
  make_sandbox; t="$SB_TMP/half"; mkdir -p "$t/process"
  printf '#!/bin/sh\n:\n' > "$t/other.sh"
  _sph_run() (  # <case> — run it over $t; prints its outcome counts and its output
    REAL_REPO_ROOT="$t"; PASS=0; FAIL=0; LIVED=0
    "$1" > "$t/out" 2>&1; printf 'pass=%s fail=%s na=%s ' "$PASS" "$FAIL" "$LIVED"; tr '\n' ' ' < "$t/out"
  )
  while IFS='|' read -r s want; do
    case "$s" in
      a) printf 'command -v %s >/dev/null 2>&1 || die "%s not found"\n' "$w" "$w" ;;
      b) printf 'if ! command -v %s >/dev/null 2>&1 || ! %s -e 0; then die "%s not found"; fi\n' "$w" "$w" "$w" ;;
      f) printf '%s -e planted\nexit 7\n' "$w" ;;
      *) printf 'if command -v %s >/dev/null 2>&1; then :; fi\nif %s -e 0; then :; fi\n' "$w" "$w" ;;
    esac > "$t/fill"
    printf 'npm ci\nGATE="verify.sh: PASS"\n' >> "$t/fill"
    awk -v s="$s" -v fill="$t/fill" -v call="$w -e planted" '
      /^#.*FILL: BEGIN/ { if (s == "d") print call; if (s != "g") print; while ((getline l < fill) > 0) print l; skip = 1; next }
      /^#.*FILL: END/   { skip = 0; if (s != "g") print; if (s == "e") print call; next }
      !skip' "$real" > "$t/setup.sh"; chmod +x "$t/setup.sh"
    { printf '%s  other.sh  KIT  -\n' "$(_ku_sha "$t/other.sh")"
      if [ "$s" = f ]; then _ku_sha "$t/setup.sh"; else printf '%064d\n' 0; fi | sed 's/$/  setup.sh  MIXED  FILL/'; } > "$t/process/KIT-MANIFEST"
    floor="$(_sph_run case_shipped_scripts_stay_on_the_floor)"
    banner="$(_sph_run case_setup_does_not_say_complete_before_it_refuses)"
    case "$want:$floor" in
      pass:"pass=1 fail=0"*) ;;
      hit:"pass=0 fail=1"*"setup.sh invokes '$w'"*) ;;
      unread:"pass=1 fail=0"*"NOT READ: setup.sh"*) ;;
      *) cf "($s) the floor case, want $want: $(printf '%s' "$floor" | tail -c 600)" ;;
    esac
    case "$s:$banner" in
      [abc]:"pass=1 fail=0"*|f:"pass=0 fail=1"*|g:"pass=0 fail=0 na=1"*|[de]:*) ;;
      *) cf "($s) the banner case: $(printf '%s' "$banner" | tail -c 600)" ;;
    esac
  done <<'SPH_EOF'
a|pass
b|pass
c|pass
d|hit
e|hit
f|hit
g|unread
SPH_EOF
  finish "$L"
  teardown
}

# ── THE next-action CENSUS. ─────────────────────────────────────────────────────
# _refusal_next_census <root> <rel>… — one line per `kit_refuse` call, "<kind> <rel>:<line> <rule>":
#   lit         the call's own statement (its line plus every line continued by a trailing `\`)
#               carries a message argument opening `"Next: <text>`;
#   var         it does not, but a variable the call passes (`"$msg4"`) is assigned `="Next: …`
#               in the same file;
#   none        neither: the refusal states what is wrong and no way out;
#   unreadable  the call is a command-position `kit_refuse` whose status is not a literal
#               integer, so its message cannot be judged here.
# The population is the calls themselves — every non-comment command-position `kit_refuse`
# followed by an argument, enumerated BEFORE and apart from any judgement of its message, so a
# call whose message the rule cannot read still counts. `command -v kit_refuse >/dev/null`
# probes are not calls.
# BLIND SPOTS: a message assembled in a function the call reaches only by name; a `Next:` that is
# present but empty of guidance (the form is checked, the route is a reviewer's).
_refusal_next_census() {
  local root="$1" rel; shift
  for rel in "$@"; do
    [ -f "$root/$rel" ] || continue
    awk -v rel="$rel" '
      { L[NR] = $0 }
      END {
        for (i = 1; i <= NR; i++) {
          s = L[i]
          if (s ~ /^[[:space:]]*#/) continue
          if (s ~ /^[[:space:]]*(local[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*="Next: [^"]/) {
            v = s; sub(/^[[:space:]]*(local[[:space:]]+)?/, "", v); sub(/=.*/, "", v); NV[v] = 1
          }
        }
        for (i = 1; i <= NR; i++) {
          s = L[i]
          if (s ~ /^[[:space:]]*#/) continue
          if (s !~ /(^|[;&|({[:space:]])kit_refuse[[:space:]]+[^[:space:]>]/) continue
          if (!match(s, /kit_refuse[[:space:]]+[0-9]+[[:space:]]+[^[:space:]]+/)) {
            print "unreadable " rel ":" i " -"; continue
          }
          tok = substr(s, RSTART, RLENGTH); split(tok, P, /[[:space:]]+/); rule = P[3]; gsub(/"/, "", rule)
          stmt = s; j = i
          while (L[j] ~ /\\[[:space:]]*$/ && j < NR) { j++; stmt = stmt "\n" L[j] }
          if (stmt ~ /"Next: [^"]/) { print "lit " rel ":" i " " rule; continue }
          kind = "none"; rest = stmt
          while (match(rest, /\$\{?[A-Za-z_][A-Za-z0-9_]*/)) {
            v = substr(rest, RSTART, RLENGTH); gsub(/[${]/, "", v); rest = substr(rest, RSTART + RLENGTH)
            if (v in NV) { kind = "var"; break }
          }
          print kind " " rel ":" i " " rule
        }
      }' "$root/$rel"
  done
}

# =============================================================================
# CASE — EVERY REFUSAL A SHIPPED SCRIPT MAKES THROUGH kit_refuse NAMES ITS NEXT LEGITIMATE ACTION.
#
# A refusal that says only what is wrong leaves the agent that hit it to invent a way out, and an
# invented way out is a forged operand. The form is a message argument opening `Next: ` (see
# lib/refuse.sh); this case reads it mechanically. THE POPULATION is every command-position
# `kit_refuse` call in the shipped shell programs (the manifest's, minus scripts/test/), enumerated
# apart from the judgement of any message. PASS/FAIL, not a report: the operand is fixed, the
# answer for every row is known (a planted control), and an ablation of a real call must go red.
#
# It checks the FORM, not the route: whether the stated action is the honest one is a reviewer's
# question, and _refusal_next_census's header says so.
# =============================================================================
case_every_refusal_names_its_next_action() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_every_refusal_names_its_next_action: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE CONTROL: a planted file whose calls are known, one of every kind, plus the lines that
  #    must NOT be counted (a comment, a probe, the definition).
  local tmp; tmp="$(mktemp -d)"; _scratch_register "$tmp"
  cat > "$tmp/planted.sh" <<'PLANT'
#!/usr/bin/env bash
# kit_refuse 1 in-a-comment "Error: never counted"
if command -v kit_refuse >/dev/null 2>&1; then :; fi
kit_refuse() { :; }
notice="Next: a variable that is not passed to any call"
m1="Next: a variable carried into the call"
m2="a variable with no next action"
kit_refuse 1 planted-lit "Error: one" "Next: do the thing"
kit_refuse 2 planted-continued \
  "Error: two" \
  "Next: do the other thing"
kit_refuse 3 planted-var "Error: three" "$m1"
kit_refuse 4 planted-none "Error: four" "  Fix it."
kit_refuse 5 planted-var-none "Error: five" "$m2"
kit_refuse 6 planted-empty-next "Error: six" "Next:"
kit_refuse "$st" planted-unreadable "Error: seven" "Next: do it"
PLANT
  local got want
  got="$(_refusal_next_census "$tmp" planted.sh)"
  want="$(printf '%s\n' 'lit planted.sh:8 planted-lit' 'lit planted.sh:9 planted-continued' \
                        'var planted.sh:12 planted-var' 'none planted.sh:13 planted-none' \
                        'none planted.sh:14 planted-var-none' 'none planted.sh:15 planted-empty-next' \
                        'unreadable planted.sh:16 -')"
  rm -rf "$tmp"
  [ "$got" = "$want" ] \
    || cf "(instrument) the census misread its planted control — want [$(printf '%s' "$want" | tr '\n' '|')], got [$(printf '%s' "$got" | tr '\n' '|')]; every verdict below is untrustworthy"

  # ── THE POPULATION: every shipped shell program in the manifest, except the harness itself.
  local rel pop=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in scripts/test/*) continue ;; esac
    case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in '#!'*sh) pop+=("$rel") ;; esac
  done <<EOF2
$(grep -v '^#' "$man" | awk '{print $2}')
EOF2
  [ "${#pop[@]}" -gt 0 ] \
    || cf "(instrument) the manifest yielded no shipped shell program — the shebang test stopped matching"

  local sites nsites=0 bad
  sites="$(_refusal_next_census "$REAL_REPO_ROOT" ${pop[@]+"${pop[@]}"})"
  [ -n "$sites" ] && nsites="$(printf '%s\n' "$sites" | grep -c . || true)"
  [ "$nsites" -gt 0 ] \
    || cf "(instrument) not one kit_refuse call was found in the shipped programs — the enumeration stopped matching, so 'every refusal names its next action' is true of nothing"
  bad="$(printf '%s\n' "$sites" | grep -E '^(none|unreadable) ' || true)"
  if [ -n "$bad" ]; then
    printf '%s\n' "$bad" | sed 's/^none /        no-next-action: /; s/^unreadable /        unreadable-refusal: /'
    cf "$(printf '%s\n' "$bad" | grep -c . || true) kit_refuse call(s) carry no 'Next: <action>' message line (or are not judgeable) — a refusal must name the legitimate way out: $(printf '%s' "$bad" | sed 's/^[a-z]* //' | tr '\n' ' ' | cut -c1-600)"
  fi

  # ── THE ABLATION: break the form in a scratch copy of one real call of each kind and require the
  #    census to go red on exactly that call. Derived from the census itself, never typed.
  local kind pick prel pline abl ablated before after
  for kind in lit var; do
    pick="$(printf '%s\n' "$sites" | grep "^$kind " | sed -n '1p')"
    [ -n "$pick" ] || { cf "(instrument) no '$kind' call in the shipped tree to ablate — the ablation for that form did not run"; continue; }
    prel="$(printf '%s' "$pick" | awk '{print $2}')"; pline="${prel##*:}"; prel="${prel%:*}"
    abl="$(mktemp -d)"; _scratch_register "$abl"
    mkdir -p "$abl/$(dirname "$prel")"
    before="$(_refusal_next_census "$REAL_REPO_ROOT" "$prel" | grep -cE '^(none|unreadable) ' || true)"
    if [ "$kind" = lit ]; then
      # Spoil the Next: opening on the call's own statement lines (line .. end of its `\` chain).
      awk -v start="$pline" '
        { if (NR >= start && !done) { gsub(/"Next: /, "\"Nxt: "); if ($0 !~ /\\[[:space:]]*$/) done = 1 } print }' \
        "$REAL_REPO_ROOT/$prel" > "$abl/$prel"
    else
      # Spoil every variable assigned a Next: line in the file (a call may pass one of several).
      awk '{ if ($0 ~ /^[[:space:]]*(local[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*="Next: /) sub(/="Next: /, "=\"Nxt: "); print }' \
        "$REAL_REPO_ROOT/$prel" > "$abl/$prel"
    fi
    ablated="$(_refusal_next_census "$abl" "$prel" | grep -E '^(none|unreadable) ' || true)"
    after="$(printf '%s' "$ablated" | grep -c . || true)"
    rm -rf "$abl"
    # A literal call is spoiled alone (exactly one more); a variable's spoil reaches every call that passes it.
    want=$(( before + 1 ))
    if { [ "$kind" = lit ] && [ "$after" -ne "$want" ]; } || { [ "$kind" = var ] && [ "$after" -lt "$want" ]; }; then
      cf "(ablation) spoiling the Next: line of '$kind' call(s) in $prel left $after refusal(s) without a next action (was $before, want $( [ "$kind" = lit ] && echo "exactly $want" || echo "at least $want" )) — the census does not go red when the line is removed: [$(printf '%s' "$ablated" | tr '\n' '|')]"
    fi
  done

  finish "all $nsites kit_refuse call site(s) read across ${#pop[@]} shipped shell program(s) carry a 'Next: <action>' message line (directly or through a variable the call passes); the census read its planted control exactly, and spoiling the line in one real call of each form turned it red"
}

# ── THE nonzero-EXIT CENSUS. ────────────────────────────────────────────────────
# _exit_census <root> <rel>… — one line per command-position `exit` with a nonzero literal or a
# variable status, "<kind> <rel>:<line>"; a line counts once. The kinds are the ways an exit may
# be classified (lib/refuse.sh § THE KINDS OF NONZERO EXIT):
#   usage-shape   a command-position `usage` call stands before the exit on its own line;
#   usage-nv      the exit sits inside the `need_val` guard, whose bytes must not change;
#   usage-marker  the line carries `# exit-class: usage` (the usage call is on an earlier line);
#   internal      the line carries `# exit-class: internal`;
#   predicate     the line carries `# exit-class: predicate` AND the exit sits inside an `if` whose
#                 condition reads a variable that a `--<flag>)` case arm in the same file sets (the
#                 status the caller asked for by a flag); a marker without that `if` is bare;
#   fallback      the line carries `# exit-class: fallback` and a `kit_refuse` call stands within the
#                 12 lines above it (the exit a hook keeps for when the helper cannot load);
#   bare          none of these: a refusal that bypassed kit_refuse, or an exit nobody classified.
# A refusal is not a kind here: it is a `kit_refuse` call, which the next-action census reads.
# BLIND SPOTS: a bare `exit` (it relays `$?`), a library's `return N` (the return census below reads it), an `exit` inside a quoted
# string that follows `;` or `{`, and a marker that states the wrong class (a reviewer's question). For a predicate: an `elif`'s
# own condition (the `if` it continues is the one read), an `if` opened inside a quoted string, and the other half of
# PREDICATE (the run without the flag exits 0 on the same state), which no reading of the text can check.
_exit_census() {
  local root="$1" rel; shift
  for rel in "$@"; do
    [ -f "$root/$rel" ] || continue
    # Two passes over one file: the first collects the variables a `--<flag>)` case arm sets, the second classifies.
    awk -v rel="$rel" '
      FNR == NR {
        if ($0 !~ /^[[:space:]]*#/) {
          t = $0
          while (match(t, /--[A-Za-z0-9][A-Za-z0-9-]*\)[[:space:]]*[A-Za-z_][A-Za-z0-9_]*=/)) {
            v = substr(t, RSTART, RLENGTH); sub(/^.*\)[[:space:]]*/, "", v); sub(/=$/, "", v); flagvar[v] = 1
            t = substr(t, RSTART + RLENGTH)
          }
        }
        next
      }
      /^[[:space:]]*#/ { next }
      {
        s = $0
        if (s ~ /(^|[;&|({[:space:]])kit_refuse[[:space:]]/) lastk = FNR
        if (s ~ /^need_val\(\)/) innv = 1
        # The `if`s this line opens, each flagged when its condition (up to `then`) reads a flag variable.
        t = s
        while (match(t, /(^|[;&|{]|[[:space:]]then|[[:space:]]else|[[:space:]]do)[[:space:]]*if[[:space:]]/)) {
          t = substr(t, RSTART + RLENGTH); cond = t; ci = index(cond, "then"); if (ci) cond = substr(cond, 1, ci - 1)
          fl = 0; for (v in flagvar) if (cond ~ ("[$][{]?" v "([^A-Za-z0-9_]|$)")) fl = 1
          nif++; iff[nif] = fl
        }
        inflag = 0; for (i = 1; i <= nif; i++) if (iff[i]) inflag = 1
        rest = s; off = 0; found = 0
        while (match(rest, /(^|[;&|{]|[[:space:]]then|[[:space:]]else|[[:space:]]do)[[:space:]]*(builtin[[:space:]]+)?exit[[:space:]]+[^[:space:];&|)}]+/)) {
          m = substr(rest, RSTART, RLENGTH); at = off + RSTART
          tok = m; sub(/^.*exit[[:space:]]+/, "", tok)
          if (tok ~ /^"?\$/ || (tok ~ /^[0-9]+$/ && tok != "0")) { found = 1; pre = substr(s, 1, at); break }
          off += RSTART + RLENGTH - 1; rest = substr(rest, RSTART + RLENGTH)
        }
        if (found) {
          kind = "bare"
          if (innv) kind = "usage-nv"
          else if (pre ~ /(^|[^A-Za-z0-9_-])usage[[:space:]]*(>&2|2>&1)?[[:space:]]*(;|&&|[|][|]|\)|$)/) kind = "usage-shape"
          else if (s ~ /#[[:space:]]*exit-class:[[:space:]]*usage/) kind = "usage-marker"
          else if (s ~ /#[[:space:]]*exit-class:[[:space:]]*internal/) kind = "internal"
          else if (s ~ /#[[:space:]]*exit-class:[[:space:]]*predicate/ && inflag) kind = "predicate"
          else if (s ~ /#[[:space:]]*exit-class:[[:space:]]*fallback/ && lastk && FNR - lastk <= 12) kind = "fallback"
          print kind " " rel ":" FNR
        }
        t = s
        while (nif > 0 && match(t, /(^|[;&|])[[:space:]]*fi([;&|)[:space:]]|$)/)) { delete iff[nif]; nif--; t = substr(t, RSTART + RLENGTH) }
        if (innv && s ~ /\}[[:space:]]*$/) innv = 0
      }' "$root/$rel" "$root/$rel"
  done
}

# =============================================================================
# CASE — EVERY NONZERO EXIT A SHIPPED SCRIPT MAKES IS A REFUSAL THROUGH kit_refuse, A USAGE EXIT, A
# DECLARED INTERNAL FAILURE, A PREDICATE (A STATUS THE CALLER ASKED FOR BY A FLAG) OR A HOOK'S FALLBACK.
#
# A refusal that bypasses kit_refuse names no way out and leaves no record, and the next-action
# census above cannot see it. THE POPULATION is every command-position `exit` with a nonzero
# status in the shipped shell programs (the manifest's), less: the harness, lib/refuse.sh (the
# helper's own exit), the vendored skills' scripts (upstream's, re-copied whole) and consumers/
# (templates that leave for a repository with no scripts/lib/). Each must be classified by the
# rule in lib/refuse.sh; the case fails on any it cannot. PASS/FAIL: the operand is fixed, a
# planted control has a known answer for every row, and an ablation of one real site of each
# classification mechanism must turn it red. It checks that a classification is DECLARED, not
# that it is true: a state refusal marked `usage` is a reviewer's question.
# =============================================================================
case_every_nonzero_exit_is_classified() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_every_nonzero_exit_is_classified: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE CONTROL: a planted file whose sites are known, with the lines that must NOT count.
  local tmp; tmp="$(mktemp -d)"; _scratch_register "$tmp"
  cat > "$tmp/planted.sh" <<'PLANT'
#!/usr/bin/env bash
# exit 1 in a comment
echo "gate exit 2: said so"
exit 0
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}
rc=0
*) echo "Error: unknown option" >&2; usage >&2; exit 2 ;;
[ -n "${1:-}" ] || { usage; exit 1; }
exit 2 # exit-class: usage
exit 3 # exit-class: internal
exit 4
[ -z "$v" ] && { echo "Error: refused" >&2; exit 1; }
exit "$rc"
exit 5; usage
kit_refuse 1 planted-rule "Error: x" "Next: y"
if [ -n "$q" ]; then exit 6; fi
true || builtin exit 7 # exit-class: internal
need_valx() { exit 8; }
exit 12 # exit-class: fallback
# the next marker stands more than 12 lines below the last kit_refuse call
# .
# .
# .
# .
# .
# .
# .
# .
# .
# .
# .
exit 13 # exit-class: fallback
exit 9 # exit-class: predicate
case "$1" in --ask) ASK=1 ;; esac
if [ "$ASK" -eq 1 ]; then
  exit 10 # exit-class: predicate
fi
if [ -n "$q" ]; then exit 11; fi # exit-class: predicate
if [ "${ASK}" -eq 1 ]; then exit 14; fi # exit-class: predicate
if [ "$ASKED" -eq 1 ]; then exit 15; fi # exit-class: predicate
exit 16 # exit-class: predicate
PLANT
  local got want
  got="$(_exit_census "$tmp" planted.sh)"
  want="$(printf '%s\n' 'usage-nv planted.sh:6' 'usage-shape planted.sh:9' 'usage-shape planted.sh:10' \
                        'usage-marker planted.sh:11' 'internal planted.sh:12' 'bare planted.sh:13' \
                        'bare planted.sh:14' 'bare planted.sh:15' 'bare planted.sh:16' \
                        'bare planted.sh:18' 'internal planted.sh:19' 'bare planted.sh:20' \
                        'fallback planted.sh:21' 'bare planted.sh:34' 'bare planted.sh:35' \
                        'predicate planted.sh:38' 'bare planted.sh:40' 'predicate planted.sh:41' \
                        'bare planted.sh:42' 'bare planted.sh:43')"
  rm -rf "$tmp"
  [ "$got" = "$want" ] \
    || cf "(instrument) the exit census misread its planted control — want [$(printf '%s' "$want" | tr '\n' '|')], got [$(printf '%s' "$got" | tr '\n' '|')]; every verdict below is untrustworthy"

  # ── THE POPULATION.
  local rel pop=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in scripts/test/*|scripts/lib/refuse.sh|.claude/skills/*|consumers/*) continue ;; esac
    case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in '#!'*sh) pop+=("$rel") ;; esac
  done <<EOF3
$(grep -v '^#' "$man" | awk '{print $2}')
EOF3
  [ "${#pop[@]}" -gt 0 ] \
    || cf "(instrument) the manifest yielded no shipped shell program — the shebang test stopped matching"

  local sites nsites=0 bad nbad k
  sites="$(_exit_census "$REAL_REPO_ROOT" ${pop[@]+"${pop[@]}"})"
  [ -n "$sites" ] && nsites="$(printf '%s\n' "$sites" | grep -c . || true)"
  [ "$nsites" -gt 0 ] \
    || cf "(instrument) not one nonzero exit was found in the shipped programs — the enumeration stopped matching, so 'every exit is classified' is true of nothing"
  bad="$(printf '%s\n' "$sites" | grep '^bare ' || true)"
  if [ -n "$bad" ]; then
    nbad="$(printf '%s\n' "$bad" | grep -c . || true)"
    printf '%s\n' "$bad" | sed 's/^bare /        unclassified-exit: /'
    cf "$nbad nonzero exit(s) are neither a kit_refuse refusal, a usage exit, a declared internal failure, a predicate nor a hook's fallback — migrate a refusal to kit_refuse with a Next: line, or classify the exit by the rule in lib/refuse.sh: $(printf '%s' "$bad" | sed 's/^[a-z]* //' | tr '\n' ' ' | cut -c1-600)"
  fi

  # ── THE ABLATION: break each classification mechanism in a scratch copy of one real site and
  #    require the census to report exactly one more bare exit. Derived from the census, never typed.
  local pick prel pline abl before after nn
  for k in usage-shape usage-nv usage-marker internal predicate fallback; do
    pick="$(printf '%s\n' "$sites" | grep "^$k " | sed -n '1p')"
    [ -n "$pick" ] || { cf "(instrument) no '$k' exit in the shipped tree to ablate — the ablation for that mechanism did not run"; continue; }
    prel="$(printf '%s' "$pick" | awk '{print $2}')"; pline="${prel##*:}"; prel="${prel%:*}"
    abl="$(mktemp -d)"; _scratch_register "$abl"; mkdir -p "$abl/$(dirname "$prel")"
    before="$(_exit_census "$REAL_REPO_ROOT" "$prel" | grep -c '^bare ' || true)"
    case "$k" in
      usage-shape)  awk -v n="$pline" 'NR == n { gsub(/usage/, "usagx") } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
      usage-nv)     awk '!d && /^need_val\(\)/ { sub(/need_val/, "need_vax"); d = 1 } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
      usage-marker) awk -v n="$pline" 'NR == n { sub(/exit-class:/, "exit-clas:") } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
      internal|predicate|fallback) awk -v n="$pline" 'NR == n { sub(/exit-class:/, "exit-clas:") } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
    esac
    after="$(_exit_census "$abl" "$prel" | grep -c '^bare ' || true)"
    rm -rf "$abl"
    [ "$after" -eq $(( before + 1 )) ] \
      || cf "(ablation) breaking the '$k' classification of $prel:$pline left $after bare exit(s) in that file (was $before, want $(( before + 1 ))) — the census does not go red when a classification is removed"
  done
  # A predicate's marker is not enough: disarm every `--<flag>)` arm's assignment in a real predicate's file, marker
  # kept, and its exit must turn bare (at least one more: every predicate in that file loses its flag).
  pick="$(printf '%s\n' "$sites" | grep '^predicate ' | sed -n '1p')"
  if [ -n "$pick" ]; then
    prel="$(printf '%s' "$pick" | awk '{print $2}')"; prel="${prel%:*}"
    abl="$(mktemp -d)"; _scratch_register "$abl"; mkdir -p "$abl/$(dirname "$prel")"
    before="$(_exit_census "$REAL_REPO_ROOT" "$prel" | grep -c '^bare ' || true)"
    awk '{ t = $0; o = ""
           while (match(t, /--[A-Za-z0-9][A-Za-z0-9-]*\)[[:space:]]*[A-Za-z_][A-Za-z0-9_]*=/)) { o = o substr(t, 1, RSTART + RLENGTH - 2) "_unarmed="; t = substr(t, RSTART + RLENGTH) }
           print o t }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel"
    after="$(_exit_census "$abl" "$prel" | grep -c '^bare ' || true)"
    rm -rf "$abl"
    [ "$after" -gt "$before" ] \
      || cf "(ablation) disarming the --<flag>) arms of $prel, every predicate marker kept, left $after bare exit(s) (was $before) — the census takes a predicate on its comment alone"
  fi

  local nu ni nf np
  nu="$(printf '%s\n' "$sites" | grep -c '^usage-' || true)"; ni="$(printf '%s\n' "$sites" | grep -c '^internal ' || true)"
  nf="$(printf '%s\n' "$sites" | grep -c '^fallback ' || true)"; np="$(printf '%s\n' "$sites" | grep -c '^predicate ' || true)"
  finish "all $nsites nonzero exit(s) read across ${#pop[@]} shipped shell program(s) (the manifest's, less the harness, lib/refuse.sh, the vendored skills and consumers/) are classified: $nu usage, $ni declared internal, $np predicate, $nf kept as a hook's fallback beside a kit_refuse call, the rest of each program's refusals going through kit_refuse; the census read its planted control exactly, and breaking each classification mechanism in one real site turned it red"
}

# ── THE nonzero-RETURN CENSUS. ──────────────────────────────────────────────────
# _return_census <root> <rel>… — one line per command-position `return` with a nonzero literal or a
# variable status, "<kind> <rel>:<line>"; a line counts once. The kinds are the ways a return may be
# classified (lib/refuse.sh § THE KINDS OF NONZERO RETURN):
#   predicate / usage / internal / relay   the line carries `# return-class: <kind>`;
#   internal-exit  the line carries `# exit-class: internal` (a load failure that returns when
#                  sourced and exits when not);
#   refusal        the line carries `# return-class: refusal` and a line containing `Next: ` stands
#                  within the 25 lines above it in the same function;
#   bare           none of these: a refusal by return that names no route, or a return nobody classified.
# A refusal that ends the op is not a kind here: it is a `kit_refuse` call, which the next-action
# census reads. `(` is not a lead-in (a quoted `(return 1)` in a message is not a return); `)` is
# (a case arm).
# BLIND SPOTS: a bare `return` (it relays `$?`), a return inside a quoted string after `;` or `{`,
# and a marker that states the wrong class (a reviewer's question).
_return_census() {
  local root="$1" rel; shift
  for rel in "$@"; do
    [ -f "$root/$rel" ] || continue
    awk -v rel="$rel" '
      /^[[:space:]]*#/ { next }
      /^[A-Za-z_][A-Za-z0-9_]*\(\)/ { lastn = 0 }
      {
        s = $0
        rest = s; found = 0
        while (match(rest, /(^|[;&|{)]|[[:space:]]then|[[:space:]]else|[[:space:]]do)[[:space:]]*return[[:space:]]+[^[:space:];&|)}]+/)) {
          m = substr(rest, RSTART, RLENGTH); tok = m; sub(/^.*return[[:space:]]+/, "", tok)
          if (tok ~ /^"?\$/ || (tok ~ /^[0-9]+$/ && tok != "0")) { found = 1; break }
          rest = substr(rest, RSTART + RLENGTH)
        }
        if (found) {
          kind = "bare"
          if (match(s, /#[[:space:]]*return-class:[[:space:]]*[a-z]+/)) {
            k = substr(s, RSTART, RLENGTH); sub(/^.*:[[:space:]]*/, "", k)
            if (k == "predicate" || k == "usage" || k == "internal" || k == "relay") kind = k
            else if (k == "refusal" && lastn && NR - lastn <= 25) kind = "refusal"
          } else if (s ~ /#[[:space:]]*exit-class:[[:space:]]*internal/) kind = "internal-exit"
          print kind " " rel ":" NR
        }
        if (s ~ /Next: /) lastn = NR
      }' "$root/$rel"
  done
}

# =============================================================================
# CASE — EVERY NONZERO `return` A SHIPPED LIBRARY MAKES IS CLASSIFIED.
#
# `kit_refuse` and the exit census cover a refusal that ends the op; a library function that refuses
# by `return N` was outside both, and the board lock's refusals were of that kind. THE POPULATION is
# every command-position `return` with a nonzero status in the manifest's scripts/lib/ shell files.
# Each must be a predicate, a usage return, an internal failure, a relayed status, or a refusal by
# return that has a `Next:` line in its function (the rule is in lib/refuse.sh). PASS/FAIL: a planted
# control with a known answer for every kind and for the non-sites, and an ablation of one real site
# of each mechanism, which must add exactly one unclassified return. It checks that a classification
# is DECLARED, not that it is true.
# =============================================================================
case_every_library_return_is_classified() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_every_library_return_is_classified: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE CONTROL.
  local tmp; tmp="$(mktemp -d)"; _scratch_register "$tmp"
  {
    cat <<'PLANT'
#!/usr/bin/env bash
# return 1 in a comment
echo "x return 2 said"
return 0
f() {
  [ -n "$a" ] || return 1   # return-class: predicate
  return 2   # return-class: usage
  return 3   # return-class: internal
  return $rc   # return-class: relay
  return 4
  x || return 1 # exit-class: internal
  case "$a" in *x*) return 1 ;; esac
  case "$a" in *x*) return 1 ;; esac   # return-class: predicate
}
g() {
  echo "Next: do the thing" >&2
  return 1   # return-class: refusal
}
h() {
  return 1   # return-class: refusal
}
k() {
  echo "Next: x" >&2
PLANT
    local i=0; while [ "$i" -lt 25 ]; do echo "  # ."; i=$((i + 1)); done
    cat <<'PLANT'
  return 1   # return-class: refusal
  return 1   # return-class: nonsense
  if x; then return 5; fi   # return-class: predicate
  echo "(return 6)"
  return "$rc"
}
PLANT
  } > "$tmp/planted.sh"
  local got want
  got="$(_return_census "$tmp" planted.sh)"
  want="$(printf '%s\n' 'predicate planted.sh:6' 'usage planted.sh:7' 'internal planted.sh:8' 'relay planted.sh:9' \
                        'bare planted.sh:10' 'internal-exit planted.sh:11' 'bare planted.sh:12' 'predicate planted.sh:13' \
                        'refusal planted.sh:17' 'bare planted.sh:20' 'bare planted.sh:49' 'bare planted.sh:50' \
                        'predicate planted.sh:51' 'bare planted.sh:53')"
  rm -rf "$tmp"
  [ "$got" = "$want" ] \
    || cf "(instrument) the return census misread its planted control — want [$(printf '%s' "$want" | tr '\n' '|')], got [$(printf '%s' "$got" | tr '\n' '|')]; every verdict below is untrustworthy"

  # ── THE POPULATION.
  local rel pop=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in scripts/lib/*.sh) ;; *) continue ;; esac
    case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in '#!'*sh) pop+=("$rel") ;; esac
  done <<EOF4
$(grep -v '^#' "$man" | awk '{print $2}')
EOF4
  [ "${#pop[@]}" -gt 0 ] \
    || cf "(instrument) the manifest yielded no scripts/lib/ shell file — the path or shebang test stopped matching"

  local sites nsites=0 bad nbad k
  sites="$(_return_census "$REAL_REPO_ROOT" ${pop[@]+"${pop[@]}"})"
  [ -n "$sites" ] && nsites="$(printf '%s\n' "$sites" | grep -c . || true)"
  [ "$nsites" -gt 0 ] \
    || cf "(instrument) not one nonzero return was found in the shipped libraries — the enumeration stopped matching, so 'every return is classified' is true of nothing"
  bad="$(printf '%s\n' "$sites" | grep '^bare ' || true)"
  if [ -n "$bad" ]; then
    nbad="$(printf '%s\n' "$bad" | grep -c . || true)"
    printf '%s\n' "$bad" | sed 's/^bare /        unclassified-return: /'
    cf "$nbad nonzero return(s) in a shipped library are unclassified — refuse through kit_refuse with a Next: line, or classify the return by the rule in lib/refuse.sh: $(printf '%s' "$bad" | sed 's/^[a-z]* //' | tr '\n' ' ' | cut -c1-600)"
  fi

  # ── THE ABLATION: break each mechanism in a scratch copy of one real site; the census must report
  #    exactly one more bare return (the Next: spoil may add more, never fewer).
  local pick prel pline abl before after
  for k in predicate usage internal relay internal-exit refusal refusal-next; do
    case "$k" in refusal-next) pick="$(printf '%s\n' "$sites" | grep '^refusal ' | sed -n '1p')" ;; *) pick="$(printf '%s\n' "$sites" | grep "^$k " | sed -n '1p')" ;; esac
    [ -n "$pick" ] || { cf "(instrument) no '$k' return in the shipped libraries to ablate — the ablation for that mechanism did not run"; continue; }
    prel="$(printf '%s' "$pick" | awk '{print $2}')"; pline="${prel##*:}"; prel="${prel%:*}"
    abl="$(mktemp -d)"; _scratch_register "$abl"; mkdir -p "$abl/$(dirname "$prel")"
    before="$(_return_census "$REAL_REPO_ROOT" "$prel" | grep -c '^bare ' || true)"
    case "$k" in
      refusal-next)  awk '{ gsub(/Next: /, "Nxt: "); print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
      internal-exit) awk -v n="$pline" 'NR == n { sub(/exit-class:/, "exit-clas:") } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
      *)             awk -v n="$pline" 'NR == n { sub(/return-class:/, "return-clas:") } { print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel" ;;
    esac
    after="$(_return_census "$abl" "$prel" | grep -c '^bare ' || true)"
    rm -rf "$abl"
    if { [ "$k" = refusal-next ] && [ "$after" -lt $(( before + 1 )) ]; } || { [ "$k" != refusal-next ] && [ "$after" -ne $(( before + 1 )) ]; }; then
      cf "(ablation) breaking the '$k' classification of $prel left $after bare return(s) in that file (was $before, want $( [ "$k" = refusal-next ] && echo "at least" || echo "exactly" ) $(( before + 1 ))) — the census does not go red when a classification is removed"
    fi
  done

  local nr
  nr="$(printf '%s\n' "$sites" | grep -c '^refusal ' || true)"
  finish "all $nsites nonzero return(s) read across ${#pop[@]} shipped scripts/lib/ file(s) are classified, $nr of them refusals by return that carry a Next: line in their function; the census read its planted control exactly, and breaking each of its seven mechanisms in one real site turned it red"
}

# =============================================================================
# CASE — NO --help OPENS WITH ITS OWN KIT-CLASS MARKER.
#
# A header-derived --help that starts at a fixed line 3 assumes the KIT-CLASS marker is one
# line; where the marker wraps, help opens with marker text, so the window START must be
# derived from where the marker ends. This asserts the OUTPUT: a case pinning `start` to a
# computed value would pass a renderer that computed it and then ignored it.
# =============================================================================
case_help_never_opens_with_the_class_marker() {
  cf_reset
  make_sandbox
  local f rel base out n=0 marker_key skipped=0

  # Derive the marker's own key rather than typing it — the same constant kit-init protects.
  marker_key="$KIT_CLASS_MARKER_KEY"
  [ -n "$marker_key" ] \
    || _fixture_die "case_help_never_opens_with_the_class_marker: no KIT_CLASS_MARKER_KEY — the assertion below would search for an empty string and pass on every file."

  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_help_never_opens_with_the_class_marker: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE POPULATION SELECTS ON THE PROPERTY (is this a command-line tool?), NOT ON THE STRING.
  #    A file merely containing `--help` is not enough: kit-init's stamp receipt mentions it,
  #    and a sourced seam like config.sh has nothing to print. The property is answered by the
  #    CLI-shape exempt classes in the contract.
  local exempt; exempt="$(_cli_exempt_prefixes)"
  [ -n "$exempt" ] \
    || _fixture_die "case_help_never_opens_with_the_class_marker: could not derive the CLI-shape exempt classes out of issue-creation.md. With none derived, every sourced seam and hook re-enters this population and the case reports their absent usage handlers as defects — which is the very finding this case was rewritten to close."

  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    head -1 "$f" 2>/dev/null | grep '^#!.*sh$' >/dev/null || continue

    local e skip=0
    for e in $exempt; do case "$rel" in "$e"*) skip=1 ;; esac; done
    [ "$skip" -eq 1 ] && { skipped=$(( skipped + 1 )); continue; }

    # Only a file that CARRIES the marker can leak it. This filter is the subject of the
    # assertion, not a proxy for one.
    grep -q "$marker_key" "$f" 2>/dev/null || continue
    n=$(( n + 1 ))
    base="$(basename "$f")"

    # Run from a scratch cwd: a usage request is contracted to do no work, and this is one of the
    # places that claim is exercised rather than assumed.
    out="$( cd "$SB_TMP" && bash "$f" --help </dev/null 2>&1 )" || true
    [ -n "$out" ] \
      || { cf "$rel --help printed nothing — every tool the CLI contract binds answers a usage request, and this one is bound"; continue; }
    # THE FIRST FIVE LINES are the window's opening; a marker that wraps shows up there.
    head -5 <<< "$out" | grep "$marker_key" >/dev/null \
      && cf "$base --help opens with its own $marker_key marker — the window START is assuming the marker is one line, and this file's is not: $(printf '%s' "$out" | head -3 | tr '\n' '|' | cut -c1-140)"
  done <<EOF
$(grep -v '^#' "$man" | awk '{print $2}')
EOF

  # ── INSTRUMENT CHECKS, neither a typed floor: the manifest yielded a population, the exempt
  #    classes matched something, and marker-carrying tools were found among the rest.
  [ "$n" -gt 0 ] \
    || cf "(instrument) not one bound tool carrying a $marker_key marker was found — one of the two filters stopped matching, so 'no leakage' is true of nothing"
  [ "$skipped" -gt 0 ] \
    || cf "(instrument) not one manifest path matched an exempt class, though the contract declares several — the prefix match stopped working, and sourced seams are being asked for usage handlers again"

  finish "no --help among the $n shipped tools that the CLI contract BINDS and that carry a $marker_key marker opens with that marker's own text, and every one of them answers a usage request at all — the window START is derived from where the marker ENDS (every marker's last line cites the extraction manifest), not from the assumption that it is one line. The population is the manifest minus the classes issue-creation.md § 3 declares unbound ($skipped shipped program(s)), so a stamp receipt that merely CONTAINS the string '--help' can no longer drag a sourced seam into it"
  teardown
}

# _role_example_label_token — the label's machine token, DECLARED in process/EXTRACTION.md
# § 2.4's ROLE-EXAMPLE-LABEL-TOKEN block, never typed here and never read off the files the
# case checks (a token derived from its instances cannot see them drift together). It is the
# LAST backticked span in the block: the first is `--help`, a flag name found in every usage
# line. The caller asserts the span count.
_role_example_label_token() {  # echoes the token; prints nothing if the block is absent
  local sheet="$REAL_REPO_ROOT/process/EXTRACTION.md"
  [ -f "$sheet" ] || return 0
  awk '/ROLE-EXAMPLE-LABEL-TOKEN:BEGIN/,/ROLE-EXAMPLE-LABEL-TOKEN:END/' "$sheet" \
    | grep -oE '`[^`]+`' | tail -1 | tr -d '`'
}

_role_example_label_spans() {  # echoes how many backticked spans the block holds
  local sheet="$REAL_REPO_ROOT/process/EXTRACTION.md"
  [ -f "$sheet" ] || { echo 0; return 0; }
  awk '/ROLE-EXAMPLE-LABEL-TOKEN:BEGIN/,/ROLE-EXAMPLE-LABEL-TOKEN:END/' "$sheet" \
    | grep -coE '`[^`]+`'
}

# =============================================================================
# CASE — EVERY --help EXAMPLE NAMING A DECLARED ROLE CARRIES THE LABEL
#
# A --help example naming a role is PROGRAM OUTPUT and must say the role shown is an example
# value (process/EXTRACTION.md § 2.4). The population is DERIVED from the manifest and from
# each tool's rendered --help OUTPUT, never its source (§ 2.4). The word after --role must be
# a DECLARED role: a bare `--role \S+` also matches prose like `--role must`.
# =============================================================================
case_role_examples_carry_their_label() {
  cf_reset
  make_sandbox   # for SB_TMP + teardown; the population below reads the REAL tree, not the sandbox

  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_role_examples_carry_their_label: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  local exempt; exempt="$(_cli_exempt_prefixes)"
  [ -n "$exempt" ] \
    || _fixture_die "case_role_examples_carry_their_label: could not derive the CLI-shape exempt classes out of issue-creation.md — with none derived, every sourced seam and hook is judged as though an operator could type a --role flag at it."

  local spans; spans="$(_role_example_label_spans)"
  [ "$spans" -ge 1 ] \
    || _fixture_die "case_role_examples_carry_their_label: process/EXTRACTION.md's ROLE-EXAMPLE-LABEL-TOKEN block holds no backticked span, so there is no token to assert and every header would pass labelled or not."

  local token; token="$(_role_example_label_token)"
  [ -n "$token" ] \
    || _fixture_die "case_role_examples_carry_their_label: could not derive the label's machine token from process/EXTRACTION.md's ROLE-EXAMPLE-LABEL-TOKEN block — with none derived, every header naming a role in a --role position would silently pass, labelled or not."

  # THE TOKEN MUST NOT BE A FLAG NAME. The block's sentence names the flags it is about, so a
  # derivation that took the wrong span would land on `--help` or `--role` — which appears in
  # every usage line in the tree and would make this case pass on a wholly unlabelled tree.
  case "$token" in
    -*) _fixture_die "case_role_examples_carry_their_label: the token derived from the ROLE-EXAMPLE-LABEL-TOKEN block is '$token', which is a FLAG name, not a label. The block's declaring sentence must END on the literal; a token that is a flag appears in every usage line and would pass on a tree with no labels at all." ;;
  esac

  # FALLBACK POLICY HERE: _fixture_die. With no declared set there is nothing to judge a --role example against.
  local roles; roles="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$REAL_REPO_ROOT/scripts/githooks/commit-msg" | head -1)"
  [ -n "$roles" ] \
    || _fixture_die "case_role_examples_carry_their_label: could not derive the declared role set from scripts/githooks/commit-msg — with none derived, the --role-position scan below has no membership to require and would match any word after --role."

  # ── THE POPULATION: bound tools whose OWN --help OUTPUT puts a DECLARED role in a --role
  #    argument position. Membership and invocation form come from `_cli_invocation`.
  local rel f base out interp n=0 skipped=0
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    interp="$(_cli_invocation "$f")"
    [ -n "$interp" ] || continue

    local e skip=0
    for e in $exempt; do case "$rel" in "$e"*) skip=1 ;; esac; done
    if [ "$skip" -eq 1 ]; then skipped=$(( skipped + 1 )); continue; fi

    if [ "$interp" = SHELL ]; then
      out="$( cd "$SB_TMP" && bash "$f" --help </dev/null 2>&1 )" || true
    else
      out="$( cd "$SB_TMP" && "$interp" "$f" --help </dev/null 2>&1 )" || true
    fi
    # A silent bound tool is case_help_never_opens_with_the_class_marker's finding, not this
    # case's — skip rather than re-assert it, so one absent handler cannot report as two defects.
    [ -n "$out" ] || continue

    printf '%s\n' "$out" | grep -E -- "--role[[:space:]]+($roles)([^A-Za-z]|\$)" >/dev/null || continue
    n=$(( n + 1 ))
    base="$(basename "$f")"
    printf '%s\n' "$out" | grep -F -- "$token" >/dev/null \
      || cf "$base --help shows a declared role in a --role argument position and carries no '$token' — an operator reading this tree's --help sees a bare confident example with no notice that the role shown may not be one this project declares"
  done <<EOF
$(grep -v '^#' "$man" | awk '{print $2}')
EOF

  # ── INSTRUMENT CHECKS: a search that stopped matching would report "all labelled" forever.
  [ "$n" -gt 0 ] \
    || cf "(instrument) not one bound tool's --help showed a declared role in a --role argument position — the population this case exists to police is empty, so 'every one labelled' would be true of nothing"
  [ "$skipped" -gt 0 ] \
    || cf "(instrument) not one manifest path matched an exempt class, though the contract declares several — the prefix match stopped working, and sourced seams are being asked for usage handlers again"

  # ── THE REDDENING CONTROL, on a fabricated header: a declared role in a --role position and
  #    no label must trip the SAME predicate the population loop uses. It is rendered through
  #    the real lib/usage.sh, and ends with a non-comment line because kit_usage's window ends
  #    at the first one.
  local first_role; first_role="$(printf '%s' "$roles" | cut -d'|' -f1)"
  local probe="$SB_TMP/roleprobe.sh"
  {
    printf '#!/usr/bin/env bash\n'
    printf '# Usage:\n'
    printf '#   ./scripts/roleprobe.sh --role %s --note "..."\n' "$first_role"
    printf 'true\n'
  } > "$probe" 2>/dev/null
  if [ ! -s "$probe" ]; then
    _control_did_not_run "write the planted header to probe into"
  else
    out="$(bash -c '. "$1/scripts/lib/usage.sh"; kit_usage "$2"' _ "$REAL_REPO_ROOT" "$probe" 2>&1)" || true
    if ! printf '%s\n' "$out" | grep -E -- "--role[[:space:]]+($roles)([^A-Za-z]|\$)" >/dev/null; then
      _control_did_not_run "get the planted header to show a declared role in a --role argument position at all: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-160)"
    elif printf '%s\n' "$out" | grep -F -- "$token" >/dev/null; then
      _control_did_not_run "plant a header that OMITS the label — the probe's own text already carries '$token', so a red here would prove nothing"
    fi
    # The two guards above are exhaustive: if both pass, the probe IS an unlabelled role
    # example, the population loop's own predicate exercised on a copy.
  fi

  finish "of $n bound tool(s) whose --help shows a declared role in a --role argument position (population from process/KIT-MANIFEST through the same _cli_invocation predicate the CLI-shape case walks, roles from scripts/githooks/commit-msg, $skipped exempt by issue-creation.md's CLI-SHAPE-EXEMPT-CLASSES block, the label's token from EXTRACTION.md's ROLE-EXAMPLE-LABEL-TOKEN block and asserted not to be a flag name), every one carries the label — and a planted unlabelled example on a COPY trips the same predicate every run"
  teardown
}

# =============================================================================
# CASE — THE SCAFFOLDING SENTINEL HAS THREE AUTHORS AND THEY MUST AGREE.
#
# The mark is written by the two shipped root documents, looked for by check-board.sh's
# graduation arm, and seeded by this harness (KIT_SCAFFOLD_MARK). The fixture is never
# derived from the tool, which would make them agree by construction. Arm (a) asserts the
# documents where a shipped copy is still present, and names the ones it did not measure
# (instruments.md § A.4).
# =============================================================================
case_scaffolding_fixture_matches_the_tree() {
  cf_reset
  make_sandbox
  local doc probe_hits line1 a_shipped="" a_unshipped=""

  # (a) EVERY SHIPPED root document carries the mark. "Shipped" is decided by the file's OWN
  #     line-1 class declaration: AGENTS.md and README.md are REPLACE-class, so on an adopted
  #     tree they are the adopter's, and demanding the kit's mark there would be red on every
  #     correct tree. A file declaring the kit class and carrying no sentinel is a true red
  #     either way: an edited shipped stub, or an adapter still carrying the kit's marker.
  #     Read from the REAL tree (make_sandbox does not seed the root documents); line 1 goes
  #     through a variable, not a pipe (run.sh's PIPEFAIL RULE).
  for doc in AGENTS.md README.md; do
    if [ ! -f "$REAL_REPO_ROOT/$doc" ]; then
      a_unshipped="$a_unshipped $doc(absent)"
      continue
    fi
    line1="$(sed -n '1p' "$REAL_REPO_ROOT/$doc")"
    case "$line1" in
      *"$KIT_CLASS_MARKER_KEY KIT"*) ;;
      *) a_unshipped="$a_unshipped $doc(line 1 declares no $KIT_CLASS_MARKER_KEY KIT)"; continue ;;
    esac
    a_shipped="$a_shipped $doc"
    grep -qxF "$KIT_SCAFFOLD_MARK" "$REAL_REPO_ROOT/$doc" \
      || cf "(a) $doc declares itself $KIT_CLASS_MARKER_KEY KIT on line 1 but holds no line equal to '$KIT_SCAFFOLD_MARK' — and both readings of that are a defect: either it is the shipped stub with its sentinel removed, which is an EDIT of a REPLACE-class file, or it is an adapter built from the template that still carries the kit's marker the template tells you to drop"
  done

  # (b) check-board.sh LOOKS for exactly that line, with the same whole-line match. A constant
  #     the tool does not look for reddens here.
  grep -qF "grep -xF '$KIT_SCAFFOLD_MARK'" "$SB_WORK/scripts/check-board.sh" \
    || cf "(b) check-board.sh does not probe for '$KIT_SCAFFOLD_MARK' with a whole-line match — the tool and the harness disagree, so the graduation arm is looking for a mark nobody writes"

  # (c) THE ARM SELECTS ITS POPULATION FROM THE FILES' OWN DECLARATION: the tool must READ the
  #     declaration that seed_scaffolding_tree WRITES. Derived from the constant, never retyped.
  grep -qF "$KIT_REPLACE_DISPOSITION" "$SB_WORK/scripts/check-board.sh" \
    || cf "(c) check-board.sh's graduation arm does not mention '$KIT_REPLACE_DISPOSITION' — it no longer reads the disposition declaration that seed_scaffolding_tree writes, so the fixture seeds a population the tool cannot see"

  # (d) THE EFFECT, end to end: the seeded tree actually trips the arm. The stamp receipt makes
  #     the graduation arm report rather than stay unrun.
  seed_scaffolding_tree
  printf '\n%s on 2026-01-01 — prefix XYZ, trunk %s.\n' "$KIT_STAMP_MARK" "$SB_TRUNK" \
    >> "$SB_WORK/scripts/config.sh"
  publish_sandbox
  local out; out="$(cb_run)"
  printf '%s\n' "$out" | _cb_g_section | grep -i 'still scaffolding' >/dev/null \
    || cf "(d) a tree seeded by seed_scaffolding_tree does not read as still-scaffolding to check-board.sh: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  # (e) ARM (a)'s DISCRIMINATOR IS ITSELF ASSERTED. Arm (a) chooses its operands from each
  #     document's line 1 and prints an absent document as not measured, so a deleted marker
  #     or a deleted file would leave this case green about a document nothing looked at.
  #     EXISTENCE is asserted on every tree: arm (a) and check-board.sh both walk the pair, and
  #     SEED's day-one checklist requires both to have been replaced. THE CLASS MARKER is
  #     asserted only where the tree has NOT been adopted (_tree_has_lived), since an adopter
  #     drops it from their own copy.
  local lived_why e_marked=""
  lived_why="$(_tree_has_lived)"
  for doc in AGENTS.md README.md; do
    if [ ! -f "$REAL_REPO_ROOT/$doc" ]; then
      cf "(e) $doc is ABSENT — the kit ships both root documents, SEED's day-one checklist requires both to have been replaced, and check-board.sh's graduation arm iterates this same pair. Arm (a) prints an absent document as not-measured rather than reddening, so nothing else in this suite would say this"
      continue
    fi
    if [ -n "$lived_why" ]; then continue; fi
    if _root_doc_is_shipped_copy "$REAL_REPO_ROOT" "$doc"; then
      e_marked="$e_marked $doc"
    else
      cf "(e) $doc does not declare $KIT_CLASS_MARKER_KEY KIT on line 1, on a tree that has NOT been adopted ($REAL_REPO_ROOT) — arm (a) reads exactly that line to decide whether to measure this document, so its absence removes the document from arm (a)'s span SILENTLY: the sentinel inside it stops being checked and this case still reports success"
    fi
  done

  # ── THE REDDENING CONTROL, on a FABRICATED root — never the real documents, which this
  #    harness must not write to. The discriminator is a function so it can be pointed here.
  local ctl="$SB_TMP/rootdocs" ctl_l1
  mkdir -p "$ctl"
  printf '%s KIT — a fabricated shipped copy\n\n%s\n' "$KIT_CLASS_MARKER_KEY" "$KIT_SCAFFOLD_MARK" > "$ctl/AGENTS.md"
  if ! _root_doc_is_shipped_copy "$ctl" AGENTS.md; then
    # THE POSITIVE CONTROL FIRST. A discriminator that accepts nothing would make both negative
    # controls below pass for the wrong reason (instruments.md § A.2).
    _control_did_not_run "build a fabricated root document the discriminator ACCEPTS"
  else
    # STATE 1 — the marker line removed. THE MUTATION IS ASSERTED TO HAVE APPLIED before its
    # effect is believed: a sed that matched nothing leaves this control silent and green.
    sed -i.bak '1d' "$ctl/AGENTS.md"; rm -f "$ctl/AGENTS.md.bak"
    ctl_l1="$(sed -n '1p' "$ctl/AGENTS.md")"
    case "$ctl_l1" in
      *"$KIT_CLASS_MARKER_KEY"*)
        _control_did_not_run "remove the class marker from the fabricated document (line 1 still carries it)" ;;
      *)
        if _root_doc_is_shipped_copy "$ctl" AGENTS.md; then
          cf "(control) the discriminator still calls a document a shipped copy after its $KIT_CLASS_MARKER_KEY line was deleted — arm (e) cannot detect the state it is written for"
        fi ;;
    esac
    # STATE 2 — the document gone. Asserted as its own state because arm (a) treats absent and
    # unmarked identically, printing both as not-measured, while they are different defects.
    rm -f "$ctl/AGENTS.md"
    if [ -f "$ctl/AGENTS.md" ]; then
      _control_did_not_run "delete the fabricated document"
    elif _root_doc_is_shipped_copy "$ctl" AGENTS.md; then
      cf "(control) the discriminator calls an ABSENT document a shipped copy — arm (e)'s absent branch could never fire"
    fi
  fi
  finish "the scaffolding sentinel's three authors agree: the harness DECLARES the mark as the whole shipped line and derives it from nothing in the tree under test, check-board.sh's graduation arm matches that same line exactly on that same pair of root documents, and a tree seeded by seed_scaffolding_tree actually reads as still-scaffolding — the fixture is never derived from the probe, so a rename cannot make the two agree by construction. Arm (a)'s span is the root documents whose line 1 declares $KIT_CLASS_MARKER_KEY KIT: asserted to carry it =${a_shipped:- (none)}; not a shipped copy, adopter-owned, NOT MEASURED HERE =${a_unshipped:- (none)}. Arm (e) asserts arm (a)'s own discriminator rather than trusting it: both root documents EXIST on either kind of tree (the adoption question is whose the document is, not whether it is there — and SEED's day-one checklist requires both to have been replaced), and where the tree has NOT been adopted both DECLARE the class on line 1, asserted =${e_marked:- (none)}. WHICH HALF RAN ON THIS TREE: ${lived_why:+the marker half was NOT MEASURED — }${lived_why:-both halves ran; this tree carries no adoption signal}${lived_why:+, and that is the signal that decided it}. A fabricated root document — never the real ones, which this harness does not write to — proves the discriminator ACCEPTS a marked document and REJECTS both a deleted marker and an absent file, with each mutation asserted to have applied before its effect is believed."
  teardown
}

# =============================================================================
# CASE — A REFORMAT OF A DERIVED SEAM DECLARATION IS REFUSED LOUDLY, NEVER ABSORBED.
#
# The seam declarations are parsed out of their files by anchored expressions whose shape
# config-seam.md § 2 contracts. The mutation here is SEMANTICS-PRESERVING: dropping the outer
# double quotes from `NAME="${NAME:-v}"` changes nothing to the shell and defeats every
# anchored sed, so the value keeps working while every derivation of it returns nothing.
# case_ship_state holds the same shape by exact line but skips on an adopted tree; this case
# does not.
# =============================================================================
case_seam_shape_reformat_is_loud() {
  cf_reset
  if ! has_issue_template; then skp "a reformatted seam declaration is refused loudly" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  # kit-init needs a prepared .claude/ and a published trunk; a bare make_sandbox gives
  # neither and it refuses at PREFLIGHT with three unmet preconditions — a refusal that
  # would satisfy every "it refused" assertion below for entirely the wrong reason.
  kit_init_sandbox
  publish_sandbox
  local c="$SB_WORK/scripts/config.sh" k="$SB_WORK/scripts/lib/kanban-worktree.sh"
  local out rc eff

  # ── INSTRUMENT CHECK, first: kit-init SUCCEEDS on this fixture UNMUTATED. Without this
  #    the case cannot tell a shape refusal from a fixture that never worked. Run in a
  #    throwaway copy so the real sandbox stays unstamped for the mutations below.
  local pristine="$SB_TMP/seam-pristine"
  rm -rf "$pristine"; cp -R "$SB_WORK" "$pristine"
  rc=0; out="$( "$pristine/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] \
    || _fixture_die "case_seam_shape_reformat_is_loud: kit-init exits $rc on the UNMUTATED fixture — every refusal this case asserts would be free. Output: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  perl -i -pe 's/^ISSUE_PREFIX="\$\{ISSUE_PREFIX:-([^}]*)\}"$/ISSUE_PREFIX=\${ISSUE_PREFIX:-$1}/' "$c"
  grep -qxF "ISSUE_PREFIX=\${ISSUE_PREFIX:-$KIT_NEUTRAL_PREFIX}" "$c" \
    || _fixture_die "case_seam_shape_reformat_is_loud: the reformat did not apply — the declaration moved and this case is mutating nothing."
  # COMMIT IT. kit-init refuses a dirty checkout before it reads anything, and that
  # refusal would satisfy "(a) it refused" while proving nothing about the shape.
  git -C "$SB_WORK" add -A && sbcommit -q -m "reformat the ISSUE_PREFIX declaration" >/dev/null 2>&1

  # ── INSTRUMENT CHECK. Prove the mutation changed the SHAPE and not the VALUE. If
  #    sourcing yields something different, every refusal below is attributable to a
  #    changed value and this case proves nothing about the shape.
  eff="$( . "$c" >/dev/null 2>&1; printf '%s' "$ISSUE_PREFIX" )"
  if [ "$eff" != "$KIT_NEUTRAL_PREFIX" ]; then
    skp "a reformatted seam declaration is refused loudly" \
        "sourcing the reformatted config.sh yields '$eff', not '$KIT_NEUTRAL_PREFIX' — the mutation is not semantics-preserving here, so a refusal below would not be about the shape"
    teardown; return
  fi

  # EFFECT (a) — kit-init REFUSES and NAMES the file. Not "proceeds on an empty default".
  rc=0; out="$( "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(a) kit-init.sh exited 0 with an unparseable ISSUE_PREFIX declaration — it proceeded on an empty default"
  printf '%s' "$out" | grep 'config\.sh' >/dev/null || cf "(a) the refusal does not NAME scripts/config.sh: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-140)"
  grep -q 'ISSUE_PREFIX:-SBX' "$c" && cf "(a) config.sh was STAMPED during a refusal — the run mutated before it checked"

  # EFFECT (b) — the SAME for the other declaring file, which is not the seam file.
  perl -i -pe 's/^KWT_TRUNK_LAST_RESORT="\$\{KWT_TRUNK_LAST_RESORT:-([^}]*)\}"$/KWT_TRUNK_LAST_RESORT=\${KWT_TRUNK_LAST_RESORT:-$1}/' "$k"
  grep -q '^KWT_TRUNK_LAST_RESORT=\${' "$k" \
    || _fixture_die "case_seam_shape_reformat_is_loud: the lib reformat did not apply — that declaration moved too."
  git -C "$SB_WORK" add -A && sbcommit -q -m "reformat the trunk last-resort declaration" >/dev/null 2>&1
  rc=0; out="$( "$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(b) kit-init.sh exited 0 with an unparseable KWT_TRUNK_LAST_RESORT declaration"

  # EFFECT (c) — the READ-ONLY consumer degrades ANNOUNCED, never to a guessed branch.
  #    With both auto-detections removed, check-board has nothing but the declaration left.
  git -C "$SB_WORK" symbolic-ref -d refs/remotes/origin/HEAD >/dev/null 2>&1 || true
  git -C "$SB_WORK" config --unset init.defaultBranch >/dev/null 2>&1 || true
  out="$( cd "$SB_WORK" && no_machine_git_config "$SB_WORK/scripts/check-board.sh" --full 2>&1 )" || true
  printf '%s' "$out" | grep -F '<unresolved trunk>' >/dev/null \
    || cf "(c) check-board.sh did not announce the unresolved trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-140)"

  finish "a semantics-preserving reformat of either derived seam declaration — config.sh's or the lib's — is refused loudly by kit-init.sh naming the file, and announced rather than guessed by the read-only consumer; the value still sources correctly, which is what makes the shape the thing under test"
  teardown
}

# =============================================================================
# CASE — A PUBLISHED EXIT-CODE TABLE IS AN INSTRUCTION TO BRANCH, AND NOTHING DROVE ONE.
# =============================================================================
# ── THE PROGRAMS THAT DECLARE A CALLER-BRANCHABLE EXIT-CODE TABLE. ───────────────────────────
#
# A program that publishes a table of exit codes has told callers to BRANCH on them, and a
# code nothing drives is a branch nobody has taken. `-ne 0` is not a substitute: the table's
# whole content is that the nonzero codes mean different things.
#
# THE SHAPE: header comment lines `#   <code>  <word…>`, two or more, starting at 0, read from
# the leading comment block. Two narrowings keep other number tables out, and each excludes
# different text: the value must be a possible exit status (0-255), and the set must start at
# 0, because a program that tells callers to branch publishes its SUCCESS code. A table below
# the header block is not read, and the finish line says so.
#
# Prints `<rel-path> <code> <code>…` per declaring program, codes ascending and unique.
_exit_code_tables() {  # reads the manifest; one line per shipped program that declares a table
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" rel codes
  [ -f "$man" ] || return 0
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in '#!'*) ;; *) continue ;; esac
    # THE SPAN IS THE LEADING COMMENT BLOCK: every line up to the first that is neither a
    # comment nor blank. The value range, not this bound, excludes a measurement table.
    codes="$(awk '
        NR>1 && !/^#/ && !/^[[:space:]]*$/ { exit }
        /^#[[:space:]]+(0|[1-9][0-9]?|1[0-9][0-9]|2[0-4][0-9]|25[0-5])[[:space:]]+[A-Za-z]/ {
          gsub(/^#[[:space:]]+/,""); print $1 }
      ' "$REAL_REPO_ROOT/$rel" 2>/dev/null | sort -un | tr '\n' ' ')"
    # A TABLE IS TWO CODES OR MORE. One number in a header is a sentence, not a table, and
    # nothing branches on a single answer.
    [ "$(printf '%s' "$codes" | wc -w | tr -d ' ')" -ge 2 ] || continue
    # ...AND IT STARTS AT 0. A program that tells callers to branch publishes its SUCCESS code;
    # a run of small numbers that never mentions 0 is a list of something else.
    case "$codes" in '0 '*) ;; *) continue ;; esac
    printf '%s %s\n' "$rel" "${codes% }"
  done <<EOF
$(grep -v '^#' "$man" | awk '{print $2}')
EOF
}

case_declared_exit_codes_are_driven() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_declared_exit_codes_are_driven: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE POPULATION, derived once: who is in it, and which of their codes this case drives.
  local pop; pop="$(_exit_code_tables)"
  [ -n "$pop" ] \
    || _fixture_die "case_declared_exit_codes_are_driven: not one shipped program was found declaring an exit-code table. The header shape this derivation reads has moved, so the case would report PASS over an empty set — which is exactly the silence it exists to break."

  # ── THE DRIVEN ARMS. Two members of the population are driven end to end:
  #    `scripts/stall.sh` — 0/3/1 are moving / stalled / unknown, and unknown is a
  #    different answer from stalled, not a worse one: a watchdog that confuses them gets muted.
  #    `scripts/finish-pr.sh` — 1 is "nothing landed, safe to re-run" and 3 is "LANDED, do NOT
  #    re-run": opposite instructions. It is the landing path, so its 3 is reachable everywhere.
  local sub="scripts/stall.sh"
  local fpr="scripts/finish-pr.sh"
  local driven="" fpr_driven="" undriven=""
  # NO PIPED `grep -q` (run.sh's PIPEFAIL RULE): `$pop` grows with the population, so it is
  # tested as a string.
  local _s
  for _s in "$sub" "$fpr"; do
    case "
$pop" in *"
$_s "*) : ;; *)
      cf "(instrument) $_s is not in the derived population, so every arm below is about a program this case can no longer say declares a table — the header shape moved, or the manifest stopped naming it" ;;
    esac
  done

  local out rc

  # ── (a) SOMETHING ON THE REMOTE IS NEWER THAN THE THRESHOLD → 0, `moving`.
  make_sandbox
  publish_sandbox
  out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes 90 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] \
    || cf "(a) a remote whose newest head is minutes old exited $rc, want 0: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-220)"
  case "$out" in *moving*) driven="$driven 0" ;; *)
    cf "(a) the clearing line never says 'moving', so a caller reading the text cannot tell a clearance from a stall: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-220)" ;;
  esac
  # THE SPAN ON THE CLEARING BRANCH (doctrine/instruments.md § A.4): a clearance with no
  # subject is read as covering whatever the reader had in mind.
  case "$out" in *"$SB_TRUNK"*) : ;; *)
    cf "(a) the clearing line does not name the ref it measured, so 'moving' covers whatever the reader assumes it covers: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-220)" ;;
  esac
  case "$out" in *head*) : ;; *)
    cf "(a) the clearing line does not say how many heads it walked — a clearance over an unstated span" ;;
  esac

  # ── (d) HEAD IS NOT THE SIGNAL, on arm (a)'s sandbox: a branch that is NOT checked out is
  #        advanced on the remote and HEAD is left old; the answer must still be `moving`.
  #        This catches a "simplification" of `git ls-remote` into a local rev-parse.
  local sideref="liveness-side"
  git -C "$SB_WORK" push --quiet origin "HEAD:refs/heads/$sideref" >/dev/null 2>&1
  # THE PLANT IS A DATE, NOT A PUSH ORDER. Backdating the CHECKED-OUT tip is what makes HEAD
  # stale; the side branch keeps the fresh date. Without this the two are the same commit and
  # the arm passes on a tree where HEAD would have answered correctly too.
  GIT_COMMITTER_DATE="2020-01-01T00:00:00 +0000" GIT_AUTHOR_DATE="2020-01-01T00:00:00 +0000" \
    sbcommit --allow-empty -m "[$SB_ROLE] backdate the checked-out tip" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push --quiet --force origin "$SB_TRUNK" >/dev/null 2>&1
  local head_age; head_age="$(git -C "$SB_WORK" show -s --format=%ct HEAD 2>/dev/null || echo 0)"
  [ "$head_age" -lt "$(( $(date +%s) - 86400 ))" ] \
    || _fixture_die "case_declared_exit_codes_are_driven: the backdated HEAD is not actually old, so arm (d) would pass on a tree where HEAD is a perfectly good signal and would prove nothing."
  out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes 90 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] \
    || cf "(d) HEAD IS BEING READ AS THE SIGNAL: the checked-out tip is backdated to 2020 while '$sideref' on the remote is minutes old, and this exited $rc rather than 0. A program that walks every head cannot see the backdated one as the answer: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  case "$out" in *"$sideref"*) : ;; *)
    cf "(d) the report does not name '$sideref' as the newest ref, so even a green here does not say the non-checked-out branch was what it measured: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)" ;;
  esac
  teardown

  # ── (b) NOTHING NEWER THAN THE THRESHOLD → 3, `STALLED`, naming the age and the threshold.
  #        The fixture builds its own dated commit rather than giving a shared seeder a date.
  make_sandbox
  GIT_COMMITTER_DATE="2020-01-01T00:00:00 +0000" GIT_AUTHOR_DATE="2020-01-01T00:00:00 +0000" \
    publish_sandbox
  local newest; newest="$(git -C "$SB_ORIGIN" log -1 --format=%ct "refs/heads/$SB_TRUNK" 2>/dev/null || echo 0)"
  [ "$newest" -gt 0 ] && [ "$newest" -lt "$(( $(date +%s) - 86400 ))" ] \
    || _fixture_die "case_declared_exit_codes_are_driven: the remote's newest head is not older than a day (committer date '$newest'), so arm (b) would be asserting a stall over a tree that is not quiet."
  out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes 90 2>&1 )"; rc=$?
  if [ "$rc" -eq 3 ]; then driven="$driven 3"; else
    cf "(b) a remote whose newest head predates the threshold by years exited $rc, want 3. A watchdog that cannot report a stall is the original defect with a program in front of it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  case "$out" in *STALLED*) : ;; *)
    cf "(b) the finding never says STALLED, so an operator reading the line cannot tell it from a clearance: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;;
  esac
  case "$out" in *"threshold 90m"*) : ;; *)
    cf "(b) the finding does not restate the threshold it was judged against, so a reader cannot tell an alarm from a mis-set flag: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;;
  esac
  teardown

  # ── (c) THE ARM THAT MATTERS: A REMOTE THAT CANNOT BE READ → 1, `UNKNOWN`, NEVER 3. Three
  #        routes, because they fail in three different places in the program.
  make_sandbox
  publish_sandbox
  local label
  for label in undeclared vanished empty; do
    local remote_arg="origin"
    case "$label" in
      undeclared) remote_arg="no-such-remote-declared-anywhere" ;;
      vanished)   git -C "$SB_WORK" remote add vanished "$SB_TMP/never-created.git" >/dev/null 2>&1
                  remote_arg="vanished" ;;
      empty)      git init --bare "$SB_TMP/nothing.git" >/dev/null 2>&1
                  git -C "$SB_WORK" remote add emptyremote "$SB_TMP/nothing.git" >/dev/null 2>&1
                  remote_arg="emptyremote" ;;
    esac
    out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes 90 --remote "$remote_arg" 2>&1 )"; rc=$?
    if [ "$rc" -eq 3 ]; then
      cf "(c/$label) AN UNREADABLE REMOTE WAS REPORTED AS A STALL (exit 3). Unknown and alive are different answers and so are unknown and stalled: a watchdog that cannot tell 'nothing moved' from 'I could not look' raises an alarm every time the network hiccups, and the operator who mutes it has muted the real one too: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    elif [ "$rc" -eq 0 ]; then
      cf "(c/$label) an unreadable remote was CLEARED (exit 0) — the quieter half of the same defect, and the worse one: nobody is told anything at all: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    elif [ "$rc" -ne 1 ]; then
      cf "(c/$label) an unreadable remote exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
    else
      driven="$driven 1"
    fi
    case "$out" in *UNKNOWN*) : ;; *)
      cf "(c/$label) the exit code says unknown and the TEXT does not, so an operator watching the log rather than the status learns nothing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;;
    esac
  done
  teardown

  # ── (f) USAGE ERROR → 2, the fourth declared code. Cheap here and NOT redundant with the
  #        CLI-shape sweep: that case proves an unknown OPTION exits 2, while the table also
  #        declares 2 for a missing required value — and this program's threshold is required
  #        with no default on purpose, so the refusal is the behaviour.
  make_sandbox
  publish_sandbox
  out="$( cd "$SB_WORK" && ./scripts/stall.sh 2>&1 )"; rc=$?
  if [ "$rc" -eq 2 ]; then driven="$driven 2"; else
    cf "(f) omitting the required --quiet-minutes exited $rc, want 2. A threshold with a silent default is this program inventing a cadence for a project it knows nothing about, and an alarm on a borrowed number fires through every night until somebody mutes it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  case "$out" in *"--quiet-minutes"*) : ;; *)
    cf "(f) the refusal does not name the option it wanted, leaving the caller with a stop and no next step: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)" ;;
  esac
  out="$( cd "$SB_WORK" && ./scripts/stall.sh --quiet-minutes ninety 2>&1 )"; rc=$?
  [ "$rc" -eq 2 ] \
    || cf "(f) a non-numeric threshold exited $rc, want 2 — an unparsed threshold that runs anyway compares against an arithmetic accident: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  teardown

  # ═══ scripts/finish-pr.sh — THE SECOND SUBJECT. Four arms, one per declared code. ═══
  #
  # ALL FOUR, because the accounting below reds on any declared code not driven here. This
  # overlaps the case_finish_pr_* family by design: those assert BEHAVIOUR, these assert each
  # CODE as a published branch instruction, which is what the accounting reads (no state
  # survives between cases). A `-ne 0` there is not an `-eq 1` here.

  # ── (g) A COMPLETE LANDING → 0.
  make_sandbox
  seed_issue dev_complete "$SB_PREFIX-384" codes chore "Exit-code table: complete landing" "feature/$SB_PREFIX-384-codes"
  publish_sandbox
  seed_branch "$SB_PREFIX-384" codes CODES.txt
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$SB_PREFIX-384" 2>&1 )"; rc=$?
  if [ "$rc" -eq 0 ]; then fpr_driven="$fpr_driven 0"; else
    cf "(g) a landing that squashed, pushed, retired the branch and advanced the board exited $rc, want 0. A green run reported nonzero is the direction that gets the code ignored: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  teardown

  # ── (h) REFUSED WITH NOTHING LANDED → 1, AND THE TRUNK MUST BE UNTOUCHED. The premise of the
  #        1 row is "safe to fix the cause and re-run", and that is only true if nothing landed —
  #        so the arm asserts the trunk as well as the code. The route is an empty merge: a branch
  #        with no net change vs the trunk, which finish-pr aborts AFTER the squash attempt and
  #        BEFORE any push.
  make_sandbox
  seed_issue dev_complete "$SB_PREFIX-385" codes chore "Exit-code table: nothing to land" "feature/$SB_PREFIX-385-codes"
  publish_sandbox
  git -C "$SB_WORK" branch "feature/$SB_PREFIX-385-codes" "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/$SB_PREFIX-385-codes" --quiet >/dev/null 2>&1
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$SB_PREFIX-385" 2>&1 )"; rc=$?
  if [ "$rc" -eq 1 ]; then fpr_driven="$fpr_driven 1"; else
    cf "(h) a branch with no net change exited $rc, want 1. 1 is the code that PROMISES nothing landed; any other value here either denies a true refusal or claims a landing that did not happen: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  # THE PROMISE THE CODE MAKES, ASSERTED SEPARATELY FROM THE CODE.
  origin_has_path "progress/qa_complete/$SB_PREFIX-385-codes.md" \
    && cf "(h) exit 1 was returned and the card IS in qa_complete/ on the trunk — the code promises nothing landed and something did"
  [ -n "$(git -C "$SB_WORK" ls-remote --heads origin "feature/$SB_PREFIX-385-codes" 2>/dev/null)" ] \
    || cf "(h) exit 1 was returned and the feature branch was deleted from the remote anyway — a refusal that destroys state is not the refusal the 1 row describes"
  teardown

  # ── (i) USAGE ERROR → 2. A leading '-' where the issue id goes: the program's own header calls
  #        2 "nothing was read or touched", and this is the refusal that fires before any read.
  make_sandbox
  publish_sandbox
  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh --no-such-option 2>&1 )"; rc=$?
  if [ "$rc" -eq 2 ]; then fpr_driven="$fpr_driven 2"; else
    cf "(i) an unknown option exited $rc, want 2. 2 and 1 are the difference between 'you typed it wrong' and 'the landing was refused', and a caller that cannot tell them apart retries a typo: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  fi
  teardown

  # ── (j) THE ARM THIS SUBJECT IS HERE FOR: LANDED BUT NOT FINISHED → 3, NEVER 1.
  #
  #    NOT A STUB: the landing runs for real (the pre-merge gate, a real squash, a real push),
  #    because the meaning of 3 is that the squash IS on the trunk. What breaks is step 4, in
  #    the tree: `move-issue.sh <id> qa_complete` refuses when the destination column does not
  #    exist in the kanban worktree, so `progress/qa_complete/` is removed from the trunk before
  #    publishing. That is a real adopter state: git does not track an empty directory, which
  #    is why kit-init.sh writes a .gitkeep per column.
  make_sandbox
  seed_issue dev_complete "$SB_PREFIX-386" codes chore "Exit-code table: landed, not finished" "feature/$SB_PREFIX-386-codes"
  # THE PLANT. Remove the destination column from the tree BEFORE it is published, so the trunk
  # the kanban worktree checks out has never had one.
  rm -rf "$SB_WORK/progress/qa_complete"
  publish_sandbox
  seed_branch "$SB_PREFIX-386" codes LANDED.txt
  # THE PLANT IS CONFIRMED ON THE REMOTE, or the landing would succeed and this arm would
  # assert 3 over a run with no reason to return it.
  origin_has_path "progress/qa_complete/.gitkeep" \
    && _fixture_die "case_declared_exit_codes_are_driven: arm (j) planted a missing qa_complete/ column and the trunk still carries one, so the board advance would succeed and the arm would be asserting 3 over a healthy landing."

  out="$( cd "$SB_WORK" && env "${FPR_STUB[@]}" ./scripts/finish-pr.sh "$SB_PREFIX-386" 2>&1 )"; rc=$?
  if [ "$rc" -eq 3 ]; then fpr_driven="$fpr_driven 3"; else
    if [ "$rc" -eq 1 ]; then
      cf "(j) A LANDING THAT REACHED THE TRUNK WAS REPORTED AS 1 — the code whose own header row says 'nothing landed, safe to fix the cause and re-run'. The 3 row forbids that re-run in the same breath. An automation reading 1 here re-runs finish-pr against a branch that is already merged: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
    elif [ "$rc" -eq 0 ]; then
      cf "(j) a landing whose board advance FAILED exited 0 — the quieter half of the same defect and the worse one: the caller is told the run is complete and the card is still sitting in dev_complete/: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
    else
      cf "(j) a landing whose board advance failed exited $rc, want 3: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
    fi
  fi

  # ── THE MEANING, NOT THE CODE. Three assertions separate this arm from a stub.
  # (1) THE SQUASH IS ON THE TRUNK; otherwise 3 came from a run that landed nothing.
  origin_has_path "LANDED.txt" \
    || cf "(j) exit 3 says LANDED BUT NOT FINISHED and the branch's change is NOT on the trunk — either nothing landed (making 3 the wrong code) or this fixture reached 3 without a landing, which would assert the code and not the meaning"
  # (2) THE FOLLOW-UP GENUINELY DID NOT COMPLETE. The card must still be where it started.
  origin_has_path "progress/dev_complete/$SB_PREFIX-386-codes.md" \
    || cf "(j) the card is no longer in dev_complete/ on the trunk, so the follow-up step did not fail — 3 was returned over a run that finished"
  # (3) THE TEXT SAYS BOTH HALVES. A caller reading the log rather than the status must be told the
  #     trunk moved AND told not to re-run; the exit code alone is the half nobody reads first.
  case "$out" in *"LANDED, NOT FINISHED"*|*"IS LANDED"*) : ;; *)
    cf "(j) the run never says the landing happened, so an operator reading the output cannot tell this from an ordinary refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)" ;;
  esac
  case "$out" in *"DO NOT re-run"*|*"do NOT re-run"*) : ;; *)
    cf "(j) the run does not tell the operator NOT to re-run the script, which is the one instruction the 3 row exists to deliver: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)" ;;
  esac
  teardown

  # ── THE ACCOUNTING. Every code each subject DECLARES must have been driven above, derived on
  #    both sides: the declared set from the program's header, the driven set from the arms.
  #    PER SUBJECT, NOT POOLED: stall.sh's 3 is STALLED and finish-pr's 3 is LANDED BUT NOT
  #    FINISHED, so a pooled set would let one program's arm discharge the other's code.
  local declared c
  local _pair
  for _pair in "$sub|$driven" "$fpr|$fpr_driven"; do
    local _who="${_pair%%|*}" _got="${_pair#*|}" _missing=""
    declared="$(printf '%s\n' "$pop" | awk -v s="$_who" '$1==s{$1="";print}')"
    for c in $declared; do
      case " $_got " in *" $c "*) : ;; *) _missing="$_missing $c" ;; esac
    done
    [ -z "$_missing" ] \
      || { undriven="$undriven $_who:$_missing"
           cf "$_who declares exit code(s) no arm here drives —$_missing. A published code is an instruction to callers to branch on it; a code nothing drives is a branch nobody has ever taken"; }
  done

  # ── THE SECOND DIRECTION: every OTHER declaring program is named with its codes as not
  #    driven here — a disclosure, not a failure. The exclusion is derived from the driven
  #    subjects, so a forgotten one is announced as undriven, the safe direction.
  local others="" _skip
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    _skip=""
    for _s in "$sub" "$fpr"; do
      case "$line" in "$_s "*) _skip=yes ;; esac
    done
    [ -z "$_skip" ] || continue
    others="$others ${line%% *}(${line#* })"
  done <<EOF
$pop
EOF

  finish "TWO declaring programs are DRIVEN, one arm per declared code each, against sandboxes this case builds itself. scripts/stall.sh: newer-than-threshold clears with 0 and names the ref and the head count; nothing-newer reports 3 naming the age and the threshold; an unreadable remote reports 1 and UNKNOWN by THREE routes (a remote never declared, one whose repository is gone, one that advertises no heads at all) and NEVER 3 — unknown and stalled are different answers and a watchdog that confuses them gets muted; a missing or non-numeric threshold refuses with 2; plus a backdated checked-out tip beside a minutes-old branch nobody checked out still reading as moving, naming that branch, so HEAD cannot be the signal. scripts/finish-pr.sh: a complete landing exits 0; a branch with no net change exits 1 AND the trunk is asserted untouched, because 'safe to re-run' is only true if nothing landed; an unknown option exits 2; and a landing whose BOARD ADVANCE fails exits 3 and never 1 — the plant is a trunk published without a progress/qa_complete/ column, so the squash, the push and the branch retirement all happen FOR REAL and only step 4 breaks, and the arm then asserts the meaning rather than the code: the branch's change IS on the trunk, the card is still in dev_complete/, and the output says both that it landed and that the operator must not re-run. The codes asserted are compared PER SUBJECT against the table each program's own header declares — never pooled, because both tables read 0 1 2 3 and mean different things — so a code added there and nowhere here reds. THE POPULATION IS DERIVED from every shipped program whose header declares a table of two or more codes; the members this case does NOT drive are named rather than dropped, and their codes with them:${others:- (none — these are the only declaring programs the manifest names)}. NOT MEASURED: a table written below the header block, which this derivation does not read; and for finish-pr, the OTHER routes to each code — 1 has several refusal sites and only the empty merge is driven, and 3 has exactly one author (a failing move-issue.sh) which is the site driven here"
}

# =============================================================================
# CASE — A CLONE OF THE KIT GETS ITS MANIFEST FROM ONE COMMAND, AND IT IS THE ONE THE BUILD WRITES.
#
# A clone has no process/KIT-MANIFEST. scripts/kit-manifest.sh writes it from the COMMITTED tree with the
# function the release build calls (lib/kit-manifest.sh). The fixture follows the real order: the shipped
# files are committed as a clone's first commit, the command runs, and the file it writes is compared with
# this tree's own manifest, which the build wrote. Rows: (a) a clean clone writes a manifest byte-identical
# to the build's; (b) a second run refuses and names a way out; (c) a modified tracked file, staged or not,
# refuses naming the path, and nothing is written; (d) an untracked file changes nothing, because the
# working tree is not what is read, nor is an edit git does not see ((d2)); (e) outside a clone it refuses with a Next.
# =============================================================================
case_kit_manifest_script_writes_a_clones_manifest() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  local L="scripts/kit-manifest.sh writes a clone's process/KIT-MANIFEST byte-identical to the build's, refuses while a tracked file differs from the commit, and reads nothing else"
  [ -f "$man" ] \
    || _fixture_die "case_kit_manifest_script_writes_a_clones_manifest: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  [ -f "$REAL_SCRIPTS/kit-manifest.sh" ] && [ -f "$REAL_SCRIPTS/lib/kit-manifest.sh" ] \
    || { cf "scripts/kit-manifest.sh or scripts/lib/kit-manifest.sh is absent from the shipped tree"; finish "$L"; return; }
  if [ -n "$(_tree_has_lived)" ]; then skp_lived "$L" "scripts/config.sh carries kit-init's stamp receipt, so the files this tree holds are no longer the release's rows in process/KIT-MANIFEST"; return; fi
  make_sandbox
  local c="$SB_TMP/clone" rel row n=0 out rc want_sha got_sha
  mkdir -p "$c"
  # The clone is the manifest's own files, each checked against its row: a tree this run altered (an overlay, a
  # stamped file) is not the shipped one the manifest was written from, and the comparison needs the shipped bytes.
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    rel="$(printf '%s' "$row" | awk -F'  ' '{print $2}')"; want_sha="$(printf '%s' "$row" | awk -F'  ' '{print $1}')"
    [ "$rel" != "process/KIT-MANIFEST" ] || continue
    if [ ! -f "$REAL_REPO_ROOT/$rel" ]; then
      skp_lived "$L" "process/KIT-MANIFEST (written by scripts/kit-manifest.sh) lists $rel, which this tree no longer holds, so its rows are not the shipped tree's"; teardown; return
    fi
    if command -v shasum >/dev/null 2>&1; then got_sha="$(shasum -a 256 "$REAL_REPO_ROOT/$rel" | awk '{print $1}')"; else got_sha="$(sha256sum "$REAL_REPO_ROOT/$rel" | awk '{print $1}')"; fi
    if [ "$got_sha" != "$want_sha" ]; then
      skp_lived "$L" "$rel differs from its row in process/KIT-MANIFEST (written by scripts/kit-manifest.sh), so this tree is not the shipped one the manifest was written from"; teardown; return
    fi
    mkdir -p "$c/$(dirname "$rel")" && cp -p "$REAL_REPO_ROOT/$rel" "$c/$rel" || _fixture_die "could not copy $rel into the clone fixture"
    n=$((n + 1))
  done <<KM_ROWS
$(grep -v '^#' "$man")
KM_ROWS
  [ "$n" -gt 0 ] || _fixture_die "case_kit_manifest_script_writes_a_clones_manifest: the manifest yielded no rows to build the clone from."
  git -C "$c" init -q >/dev/null 2>&1 || _fixture_die "git init failed in the clone fixture"
  git -C "$c" add -A >/dev/null 2>&1
  git -C "$c" -c user.email=t@sandbox.invalid -c user.name=Sandbox -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m "the kit, as cloned" >/dev/null 2>&1 \
    || _fixture_die "the clone fixture's first commit failed"

  # (a) a clean clone: the manifest the command writes is the build's, byte for byte.
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the command exited $rc on a clean clone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -f "$c/process/KIT-MANIFEST" ] || cf "(a) the command wrote no process/KIT-MANIFEST"
  cmp -s "$c/process/KIT-MANIFEST" "$man" \
    || cf "(a) the clone's manifest is not byte-identical to the build's: $(diff "$man" "$c/process/KIT-MANIFEST" 2>&1 | sed -n '1,6p' | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(a) the command names no next act: $out"

  # (a2) the commit command it prints declares a hat, carries no escape, cites the manual, and runs as printed in a clone
  # whose hooks are wired and that holds no hat file.
  local c2="$SB_TMP/clone-recipe" recipe
  rm -rf "$c2"; cp -R "$c" "$c2" || _fixture_die "could not copy the clone fixture"
  git -C "$c2" config core.hooksPath scripts/githooks; git -C "$c2" config user.email t@sandbox.invalid
  git -C "$c2" config user.name Sandbox; git -C "$c2" config commit.gpgsign false
  recipe="$(printf '%s\n' "$out" | sed -n 's/^Next: .*: \(git add -f .*\)$/\1/p')"
  [ -n "$recipe" ] || cf "(a2) no commit command could be read from the Next line: $out"
  case "$recipe" in *MSG_OK*) cf "(a2) the printed command uses MSG_OK: $recipe" ;; esac
  case "$recipe" in *"KIT_COMMIT_HAT=PM git commit -m '[PM] "*) : ;; *) cf "(a2) the printed command does not declare a hat and wear its tag: $recipe" ;; esac
  printf '%s\n' "$out" | grep '^Next: ' | grep -F 'process/MANUAL.md' >/dev/null || cf "(a2) the Next that prints the command does not cite the manual: $out"
  if [ -n "$recipe" ]; then
    local ro rrc; ro="$( cd "$c2" && env -u CLAUDE_PROJECT_DIR -u MSG_OK -u KIT_COMMIT_HAT bash -c "$recipe" 2>&1 )"; rrc=$?
    [ "$rrc" -eq 0 ] || cf "(a2) the printed command failed under the commit hooks (exit $rrc): $(printf '%s' "$ro" | tr '\n' '|' | cut -c1-300)"
    git -C "$c2" cat-file -e HEAD:process/KIT-MANIFEST 2>/dev/null || cf "(a2) after the printed command the manifest is not committed"
  fi

  # (b) a second run: the manifest is there, so nothing is written, and the refusal names its way out.
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(b) a second run exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(b) the refusal names no Next: act: $out"

  # (c) a tracked file that differs from the commit: unstaged, then staged. Nothing is written either time.
  rm -f "$c/process/KIT-MANIFEST"
  printf '# a local edit\n' >> "$c/scripts/next-id.sh"
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(c) an unstaged edit: exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'scripts/next-id.sh' >/dev/null || cf "(c) the refusal does not name the edited path: $out"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(c) the refusal names no Next: act: $out"
  [ ! -e "$c/process/KIT-MANIFEST" ] || cf "(c) a manifest was written over a modified tracked file"
  git -C "$c" add scripts/next-id.sh >/dev/null 2>&1
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(c) a staged edit: exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$c/process/KIT-MANIFEST" ] || cf "(c) a manifest was written over a staged edit"
  git -C "$c" reset -q --hard HEAD >/dev/null 2>&1

  # (d) the working tree is not read: an untracked file leaves the manifest as the build's.
  printf 'local notes\n' > "$c/zz-local-notes.txt"
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d) an untracked file stopped the command (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$c/process/KIT-MANIFEST" "$man" || cf "(d) an untracked file changed the manifest"
  grep -F 'zz-local-notes.txt' "$c/process/KIT-MANIFEST" >/dev/null && cf "(d) the manifest lists an untracked file"

  # (d2) the COMMITTED bytes are read, not the working tree's: an edit git is told to ignore is not the shipped file.
  rm -f "$c/process/KIT-MANIFEST"
  git -C "$c" update-index --assume-unchanged scripts/next-id.sh >/dev/null 2>&1
  printf '# a local edit git does not see\n' >> "$c/scripts/next-id.sh"
  out="$( cd "$c" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(d2) an edit hidden from git stopped the command (exit $rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  cmp -s "$c/process/KIT-MANIFEST" "$man" || cf "(d2) the manifest records the working tree's bytes of scripts/next-id.sh, not the commit's"
  git -C "$c" update-index --no-assume-unchanged scripts/next-id.sh >/dev/null 2>&1
  git -C "$c" checkout -q -- scripts/next-id.sh >/dev/null 2>&1

  # (e) outside a clone of the kit: refuses with a Next:, writes nothing.
  mkdir -p "$SB_TMP/plain/scripts/lib"
  cp "$REAL_SCRIPTS/kit-manifest.sh" "$SB_TMP/plain/scripts/"; cp "$REAL_SCRIPTS"/lib/*.sh "$SB_TMP/plain/scripts/lib/"
  out="$( cd "$SB_TMP/plain" && env -u CLAUDE_PROJECT_DIR ./scripts/kit-manifest.sh 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(e) outside a clone it exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  printf '%s\n' "$out" | grep -F 'Next:' >/dev/null || cf "(e) the refusal names no Next: act: $out"
  printf '%s\n' "$out" | grep -F 'not the root of a git clone' >/dev/null || cf "(e) the refusal does not say this is no clone of the kit: $out"
  [ ! -e "$SB_TMP/plain/process/KIT-MANIFEST" ] || cf "(e) a manifest was written outside a clone"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — kit-manifest.sh WRITES NOTHING OVER A TREE THAT HAS STARTED, AND NAMES THE ROUTE THAT UPGRADES IT.
#
# A project made from a kit carries the kit's files in its own history, so "HEAD holds process/KIT-VERSION"
# is true of it and the script would list the project's own files, edited kit files among them, as shipped;
# the next upgrade then reads an edited kit file as the kit's own. The refusal is the probe kit-init.sh
# refuses on (lib/lived-probe.sh), asked of the tree. Writers of process/KIT-MANIFEST in a project, derived:
# this script (refuses here), kit-upgrade.sh --finish (copies the staged release's, behind its own gates),
# and lib/kit-manifest.sh, whose only other caller is the release build. Rows: (a) null control, an unmodified
# clone still writes; (b) each of the probe's signals, planted in a commit of the tree's own, refuses with
# the rule id, names the signal and names the zip route, and writes nothing; (c) the manifest removed from
# such a tree is still refused; (c') a tree that adopted the kit and has not started (no stamp, no board, no
# log) cannot be told from a clone, so the "manifest-present" refusal must not offer to remove the manifest:
# its Next names no rm and no delete, names the zip route, and nothing it prints writes a manifest over a
# committed edit to a kit file; (d) a probe that cannot run (a missing library, a missing or unreadable
# stamp mark) refuses, names the file and writes nothing.
# =============================================================================
case_kit_manifest_script_refuses_a_tree_that_has_started() {
  cf_reset
  local L="scripts/kit-manifest.sh refuses to write over a tree that has started (each of the lived probe's signals, with the manifest removed, or with the probe missing), does not offer to remove a manifest it finds, names the release-zip upgrade, and still writes in an unmodified clone"
  [ -f "$REAL_SCRIPTS/kit-manifest.sh" ] && [ -f "$REAL_SCRIPTS/lib/lived-probe.sh" ] && [ -f "$REAL_SCRIPTS/kit-init.sh" ] \
    || { cf "scripts/kit-manifest.sh, scripts/lib/lived-probe.sh or scripts/kit-init.sh is absent from the shipped tree"; finish "$L"; return; }
  make_sandbox
  local c="$SB_TMP/tree" out rc sig plant rec edited kept want
  # A clone-shaped tree: the script, the libraries it loads, the initializer it reads the stamp from, one
  # versioned file, all committed as the first commit.
  _km_tree() {
    rm -rf "$c"; mkdir -p "$c/scripts/lib" "$c/process" "$SB_TMP/rec"
    cp -p "$REAL_SCRIPTS/kit-manifest.sh" "$REAL_SCRIPTS/kit-init.sh" "$c/scripts/" || _fixture_die "could not copy the scripts into the tree fixture"
    cp -p "$REAL_SCRIPTS"/lib/*.sh "$c/scripts/lib/" || _fixture_die "could not copy the libraries into the tree fixture"
    printf '0.0.0\n' > "$c/process/KIT-VERSION"
    git -C "$c" init -q >/dev/null 2>&1 || _fixture_die "git init failed in the tree fixture"
    git -C "$c" add -A >/dev/null 2>&1
    git -C "$c" -c user.email=t@sandbox.invalid -c user.name=Sandbox -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m "the kit, as cloned" >/dev/null 2>&1 \
      || _fixture_die "the tree fixture's first commit failed"
  }
  _km_commit() { git -C "$c" add -A >/dev/null 2>&1; git -C "$c" -c user.email=t@sandbox.invalid -c user.name=Sandbox -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m "$1" >/dev/null 2>&1 || _fixture_die "the tree fixture's commit '$1' failed"; }
  _km_run() { out="$( cd "$c" && rm -f "$SB_TMP/rec"/*.tsv && env -u CLAUDE_PROJECT_DIR KIT_PROGRESS_DIR="$SB_TMP/rec" ./scripts/kit-manifest.sh 2>&1 )"; rc=$?; }

  # (a) the null control: nothing has started, so the manifest is written.
  _km_tree; _km_run
  [ "$rc" -eq 0 ] || cf "(a) an unmodified clone exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ -f "$c/process/KIT-MANIFEST" ] || cf "(a) an unmodified clone got no manifest"

  # (b) each signal, as a commit of the tree's own.
  for sig in stamp folder log archive; do
    _km_tree
    case "$sig" in
      stamp)   printf '%s on 2026-01-01 — prefix ABC, trunk main\n' "$KIT_STAMP_MARK" >> "$c/scripts/config.sh" ;;
      folder)  mkdir -p "$c/progress/todo"; printf '# ABC-001\n' > "$c/progress/todo/ABC-001-first.md" ;;
      log)     printf '# progress.md\n\n## Log\n\n2026-01-01 [PM] chose the first slice.\n' > "$c/progress.md" ;;
      archive) printf '# ARCHIVE.md\n\n## Archived\n\n- ABC-001: the first slice.\n' > "$c/ARCHIVE.md" ;;
    esac
    _km_commit "the project's own first commit ($sig)"
    _km_run
    [ "$rc" -eq 1 ] || cf "(b/$sig) exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ ! -e "$c/process/KIT-MANIFEST" ] || cf "(b/$sig) a manifest was written over a tree that has started"
    case "$out" in *"Next:"*"kit-upgrade.sh --into"*) : ;; *) cf "(b/$sig) the refusal does not name the zip route (kit-upgrade.sh --into): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    case "$out" in *"$sig|"*) : ;; *) cf "(b/$sig) the refusal does not name the signal that fired: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    grep -q 'refusal=tree-has-started' "$SB_TMP/rec"/*.tsv 2>/dev/null \
      || cf "(b/$sig) no progress record carries refusal=tree-has-started: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null | cut -c1-300)"
  done

  # (c) a project that has a manifest and removes it.
  _km_tree
  printf '%s on 2026-01-01 — prefix ABC, trunk main\n' "$KIT_STAMP_MARK" >> "$c/scripts/config.sh"
  printf 'x  process/KIT-VERSION  -  -\n' > "$c/process/KIT-MANIFEST"
  _km_commit "the project's own first commit (stamp, manifest)"
  _km_run
  [ "$rc" -eq 1 ] || cf "(c) the manifest present: exited $rc, want 1"
  case "$out" in *"Next:"*) : ;; *) cf "(c) the manifest-present refusal names no Next: $out" ;; esac
  git -C "$c" rm -q -f process/KIT-MANIFEST >/dev/null 2>&1; _km_commit "the manifest removed"
  _km_run
  [ "$rc" -eq 1 ] || cf "(c) the manifest removed: exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ ! -e "$c/process/KIT-MANIFEST" ] || cf "(c) a project that removed its manifest got a new one written over its files"
  grep -q 'refusal=tree-has-started' "$SB_TMP/rec"/*.tsv 2>/dev/null || cf "(c) the removed-manifest refusal is not refusal=tree-has-started"

  # (c') adopted, not started: the zip's tree committed with an edit to a kit file, no stamp, no board, no log.
  # Nothing tells it from a clone, and the manifest is present, so the refusal's Next is all it has.
  _km_tree
  mkdir -p "$c/process"; printf 'the kit\n' > "$c/process/MANUAL.md"
  printf 'x  process/KIT-VERSION  -  -\nx  process/MANUAL.md  -  -\n' > "$c/process/KIT-MANIFEST"
  _km_commit "the kit, adopted"
  printf 'the kit, as this project edited it\n' > "$c/process/MANUAL.md"; _km_commit "the project edits a kit file"
  edited="$(git -C "$c" rev-parse HEAD:process/MANUAL.md)"; kept="$(cat "$c/process/KIT-MANIFEST")"
  _km_run
  [ "$rc" -eq 1 ] || cf "(c') the manifest present, not started: exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  case "$out" in *"Next:"*) : ;; *) cf "(c') the refusal names no Next: $out" ;; esac
  case "$out" in *"rm process/KIT-MANIFEST"*|*"delete it"*|*"git rm"*) cf "(c') the refusal offers to remove the manifest, a route that writes one over the edited file: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  case "$out" in *"kit-upgrade.sh --into $(cd "$c" && pwd -P)"*) : ;; *) cf "(c') the refusal does not name the zip route with this project's path: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)" ;; esac
  [ "$(cat "$c/process/KIT-MANIFEST" 2>/dev/null)" = "$kept" ] || cf "(c') the manifest on disk changed"
  [ "$(git -C "$c" rev-parse HEAD:process/MANUAL.md)" = "$edited" ] || cf "(c') the edited kit file changed"

  # (d) the probe cannot run: not "not started", so nothing is written, and the file that failed is named.
  for sig in lived-probe.sh status-folders.sh kit-init.sh stamp-mark; do
    _km_tree
    case "$sig" in
      stamp-mark) grep -v "^STAMP_MARK=" "$c/scripts/kit-init.sh" > "$SB_TMP/ki" && cat "$SB_TMP/ki" > "$c/scripts/kit-init.sh"; want="scripts/kit-init.sh" ;;
      kit-init.sh) git -C "$c" rm -q -f scripts/kit-init.sh >/dev/null 2>&1; want="scripts/kit-init.sh" ;;
      *) git -C "$c" rm -q -f "scripts/lib/$sig" >/dev/null 2>&1; want="scripts/lib/$sig" ;;
    esac
    _km_commit "the probe's input removed ($sig)"
    _km_run
    [ "$rc" -eq 1 ] || cf "(d/$sig) exited $rc, want 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ ! -e "$c/process/KIT-MANIFEST" ] || cf "(d/$sig) a manifest was written with no probe to ask"
    case "$out" in *"Next:"*) : ;; *) cf "(d/$sig) the refusal names no Next: $out" ;; esac
    case "$out" in *"$want is missing"*) : ;; *) cf "(d/$sig) the refusal does not name $want: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    case "$out" in *"git checkout -- "*"unzip -q"*) : ;; *) cf "(d/$sig) the Next offers git checkout then the release zip: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)" ;; esac
    grep -q 'refusal=lived-probe-unavailable' "$SB_TMP/rec"/*.tsv 2>/dev/null \
      || cf "(d/$sig) no progress record carries refusal=lived-probe-unavailable: $(cat "$SB_TMP/rec"/*.tsv 2>/dev/null | cut -c1-300)"
  done

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE MANIFEST'S DISPOSITION COLUMN IS THE FILES' OWN DECLARATIONS, AND THE TABLE'S MEMBERS ARE IN IT.
#
# _member_removed trusts the fourth column of process/KIT-MANIFEST to know which absent files were
# optional. The column is derived at build from each file's header block; this reads the headers a
# second way and compares, both sides derived and neither typed: the manifest rows with disposition
# DELETE-IF-UNUSED, against the manifest-named files present whose first twelve lines (the window
# check-board arm (g) reads) declare it. And every member the DELETE-IF-UNUSED row of
# process/EXTRACTION.md's disposition table names - a directory, a file or a `<channel>` glob - must
# be covered by a manifest row, so the table cannot grow a member the column does not carry.
# =============================================================================
_diu_column_vs_headers() {  # <root> -> the paths on which the column and the headers disagree (empty = agree)
  local root="$1" rel col hdr decl='^[[:space:]]*(#|<!--|//|--)?[[:space:]]*KIT-DISPOSITION:[[:space:]]*DELETE-IF-UNUSED([^A-Za-z0-9_]|$)'
  col="$(awk -F'  ' '!/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED" { print $2 }' "$root/process/KIT-MANIFEST" | LC_ALL=C sort)"
  hdr=""
  while IFS= read -r rel; do
    [ -f "$root/$rel" ] || continue
    sed -n '1,12p' "$root/$rel" | grep -E "$decl" >/dev/null && hdr="$hdr$rel
"
  done <<DIU_ROWS_EOF
$(awk -F'  ' '!/^#/ && NF >= 2 { print $2 }' "$root/process/KIT-MANIFEST")
DIU_ROWS_EOF
  hdr="$(printf '%s' "$hdr" | LC_ALL=C sort)"
  # A column entry whose file is gone is the removal this column exists to remember; compare on present files.
  local colp=""
  while IFS= read -r rel; do
    [ -n "$rel" ] && [ -f "$root/$rel" ] && colp="$colp$rel
"
  done <<DIU_COL_EOF
$col
DIU_COL_EOF
  colp="$(printf '%s' "$colp" | LC_ALL=C sort)"
  diff <(printf '%s\n' "$colp") <(printf '%s\n' "$hdr") | sed -n 's/^[<>] //p' | tr '\n' ' '
}

case_manifest_disposition_column_matches_the_headers() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" ext="$REAL_REPO_ROOT/process/EXTRACTION.md"
  [ -f "$man" ] || _fixture_die "case_manifest_disposition_column_matches_the_headers: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  [ -f "$ext" ] || { skp_lived "the manifest's disposition column matches the headers" "process/EXTRACTION.md is absent from this tree, so the table's members cannot be read"; return; }
  make_sandbox
  local L="the manifest's DELETE-IF-UNUSED column is exactly the manifest-named files whose headers declare it, and every member the disposition table names has a row in it"
  local d; d="$(_diu_column_vs_headers "$REAL_REPO_ROOT")"
  [ -z "$d" ] || cf "the column and the headers disagree on: $d"
  local n; n="$(awk -F'  ' '!/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED"' "$man" | wc -l | tr -d ' ')"
  [ "$n" -gt 0 ] || cf "(instrument) the manifest has no DELETE-IF-UNUSED row, so the comparison above covered nothing"

  # Controls on a fabricated root: the comparison must see a disagreement in each direction, and agree when there is none.
  local r="$SB_TMP/fab" h; h="$(printf '%064d' 0)"
  mkdir -p "$r/process" "$r/scripts"
  printf '# KIT-DISPOSITION: DELETE-IF-UNUSED - declared\n' > "$r/scripts/declared.sh"
  printf '# a script that only mentions KIT-DISPOSITION: in prose\n\n\n\n\n\n\n\n\n\n\n\n# KIT-DISPOSITION: DELETE-IF-UNUSED - below the window\n' > "$r/scripts/quoted.sh"
  printf '%s  %s  KIT  DELETE-IF-UNUSED\n%s  %s  KIT  -\n' "$h" scripts/declared.sh "$h" scripts/quoted.sh > "$r/process/KIT-MANIFEST"
  [ -z "$(_diu_column_vs_headers "$r")" ] || cf "(control) a manifest that matches the headers was reported as disagreeing: $(_diu_column_vs_headers "$r")"
  printf '%s  %s  KIT  -\n%s  %s  KIT  DELETE-IF-UNUSED\n' "$h" scripts/declared.sh "$h" scripts/quoted.sh > "$r/process/KIT-MANIFEST"
  [ -n "$(_diu_column_vs_headers "$r")" ] || cf "(control) a column that contradicts the headers in both directions was reported as agreeing"

  # The table's members, read from the DELETE-IF-UNUSED row of EXTRACTION.md: each backticked path that is a member.
  local row tok seen=0 missing=""
  row="$(grep -F '| **DELETE-IF-UNUSED** |' "$ext" | head -1 | sed 's/\*\*not\*\* `[^`]*`//')"
  [ -n "$row" ] || cf "(instrument) process/EXTRACTION.md has no DELETE-IF-UNUSED row in its disposition table"
  while IFS= read -r tok; do
    case "$tok" in
      */*|*.sh|*.md) ;;
      *) continue ;;
    esac
    seen=$((seen+1))
    # A trailing slash is a directory, `<name>` is a one-segment glob, anything else is one path.
    awk -F'  ' -v t="$tok" '
      BEGIN { lt = index(t, "<"); if (lt) { pre = substr(t, 1, lt - 1); suf = substr(t, index(t, ">") + 1) } }
      !/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED" {
        if (lt) { if (index($2, pre) == 1 && substr($2, length($2) - length(suf) + 1) == suf && index(substr($2, length(pre) + 1), "/") == 0) f = 1 }
        else if (substr(t, length(t)) == "/") { if (index($2, t) == 1) f = 1 }
        else if ($2 == t) f = 1
      }
      END { exit !f }' "$man" || missing="$missing $tok"
  done <<DIU_TOK_EOF
$(printf '%s' "$row" | grep -oE '`[^`]+`' | tr -d '`')
DIU_TOK_EOF
  [ "$seen" -gt 0 ] || cf "(instrument) no path was read from the DELETE-IF-UNUSED row, so the table half covered nothing"
  [ -z "$missing" ] || cf "the disposition table names member(s) with no DELETE-IF-UNUSED row in the manifest:$missing"
  finish "$L ($n manifest row(s), $seen table path(s))"
  teardown
}

# =============================================================================
# A RESTATED RULE IS COPIED ONLY WHERE ITS CANONICAL SITE SAYS
# =============================================================================
# A RULE-COPIES block at a rule's canonical site names its key sentence and its deliberate copies.
# Each listed file must carry the key; no unlisted shipped file may. Matching is on folded text:
# lines joined, comment leaders, `*` and backticks dropped, whitespace collapsed, case ignored.
# Not scanned: process/KIT-RELEASE-NOTES.md and KIT-RELEASE-HISTORY.md (dated records) and scripts/test/ (it asserts rules).
_rule_copies_begin='^[[:space:]]*(<!--[[:space:]]*|#[[:space:]]*)?RULE-COPIES:BEGIN'

_rule_fold() {  # <root> <rel>... — "<rel><TAB><folded text>" per file, RULE-COPIES blocks dropped
  local root="$1"; shift
  ( cd "$root" && LC_ALL=C awk -v b="$_rule_copies_begin" '
      function emit() { gsub(/[[:space:]]+/, " ", buf); print f "\t" tolower(buf) }
      FNR == 1 { if (f != "") emit(); f = FILENAME; buf = ""; skip = 0 }
      $0 ~ b { skip = 1 }
      skip { if ($0 ~ /RULE-COPIES:END/) skip = 0; next }
      { sub(/^[[:space:]]*(#+|\/\/+|\*+|>+)?[[:space:]]*/, ""); gsub(/[*`]/, ""); buf = buf " " $0 }
      END { if (f != "") emit() }
    ' "$@" )
}

_rule_registers() {  # <root> <rel>... — "<canonical><TAB><key><TAB><copies>" per RULE-COPIES block
  local root="$1"; shift
  ( cd "$root" && LC_ALL=C awk -v b="$_rule_copies_begin" '
      $0 ~ b { inb = 1; k = ""; c = ""; next }
      inb && /RULE-COPIES:END/ { print FILENAME "\t" k "\t" c; inb = 0; next }
      inb { l = $0; sub(/^[[:space:]]*#?[[:space:]]*/, "", l); sub(/[[:space:]]+$/, "", l)
            if (l ~ /^key: /) k = substr(l, 6); else if (l ~ /^copies: /) c = substr(l, 9) }
    ' "$@" )
}

_rule_findings() {  # <root> <fold file> <registers> [<unmeasured copies>] — one finding per line; none means the tree holds
  local root="$1" fold="$2" skip=" ${4:-} " canon key copies lkey c hit
  while IFS="$(printf '\t')" read -r canon key copies; do
    [ -n "$canon" ] || continue
    if [ -z "$key" ] || [ -z "$copies" ]; then echo "$canon: a RULE-COPIES block without a 'key:' or 'copies:' line"; continue; fi
    lkey="$(printf '%s' "$key" | tr '[:upper:]' '[:lower:]')"
    for c in $canon $copies; do
      case "$skip" in *" $c "*) continue ;; esac
      [ -f "$root/$c" ] || { echo "$canon lists $c, which is not in the tree"; continue; }
      awk -F'\t' -v f="$c" -v k="$lkey" '$1 == f && index($2, k) { h = 1 } END { exit !h }' "$fold" \
        || echo "$c does not carry the key sentence of $canon's rule: '$key'"
    done
    while IFS= read -r hit; do
      [ -n "$hit" ] || continue
      case " $canon $copies " in *" $hit "*) ;; *) echo "$hit carries the key sentence of $canon's rule and is not listed there: '$key'" ;; esac
    done <<RULE_HITS_EOF
$(awk -F'\t' -v k="$lkey" 'index($2, k) { print $1 }' "$fold")
RULE_HITS_EOF
  done <<RULE_REGS_EOF
$3
RULE_REGS_EOF
}

case_restated_rules_are_registered() {
  cf_reset
  make_sandbox
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" rel files=()
  while IFS= read -r rel; do
    case "$rel" in ''|process/KIT-RELEASE-NOTES.md|process/KIT-RELEASE-HISTORY.md|scripts/test/*) continue ;; esac
    [ -f "$REAL_REPO_ROOT/$rel" ] && files+=("$rel")
  done <<RULE_MAN_EOF
$(grep -v '^#' "$man" | awk '{print $2}')
RULE_MAN_EOF
  local regs nregs
  regs="$(_rule_registers "$REAL_REPO_ROOT" "${files[@]}")"
  nregs="$(printf '%s\n' "$regs" | grep -c . || true)"
  [ "${nregs:-0}" -gt 0 ] \
    || _fixture_die "case_restated_rules_are_registered: no RULE-COPIES block in ${#files[@]} shipped file(s) — the case has no operand."

  _rule_fold "$REAL_REPO_ROOT" "${files[@]}" > "$SB_TMP/fold" \
    || _fixture_die "case_restated_rules_are_registered: could not fold the shipped tree."
  # AN ADOPTED ROOT DOCUMENT IS NOT MEASURED: day one replaces README.md and its kind (SEED), so a listed copy at the
  # root whose line 1 no longer declares the kit is the adopter's, not a lost copy.
  local lived adopted="" rc_copy
  lived="$(_tree_has_lived)"
  if [ -n "$lived" ]; then
    for rc_copy in $(printf '%s\n' "$regs" | awk -F'\t' '{ print $1; print $3 }' | tr ' ' '\n' | grep -v / | sort -u); do
      [ -f "$REAL_REPO_ROOT/$rc_copy" ] || continue
      awk -v m="$KIT_CLASS_MARKER_KEY KIT" 'NR == 1 { exit !index($0, m) }' "$REAL_REPO_ROOT/$rc_copy" \
        || adopted="$adopted $rc_copy"
    done
  fi
  local found; found="$(_rule_findings "$REAL_REPO_ROOT" "$SB_TMP/fold" "$regs" "$adopted")"
  [ -z "$found" ] || cf "$(printf '%s' "$found" | tr '\n' '|')"

  # ── THE REDDENING CONTROL, on a COPY of the first rule's files: empty one listed copy and plant
  #    the key in an unlisted file; both must be named.
  local ctl="$SB_TMP/ctl" canon key copies c victim=""
  IFS="$(printf '\t')" read -r canon key copies <<RULE_CTL_EOF
$regs
RULE_CTL_EOF
  for c in $canon $copies; do
    mkdir -p "$ctl/$(dirname "$c")" && cp "$REAL_REPO_ROOT/$c" "$ctl/$c" || true
    [ "$c" = "$canon" ] || [ -n "$victim" ] || case " $adopted " in *" $c "*) ;; *) victim="$c" ;; esac
  done
  if [ -z "$victim" ] || [ ! -f "$ctl/$victim" ]; then
    _control_did_not_run "copy a registered copy to empty"
  else
    : > "$ctl/$victim"
    printf '%s\n' "$key" > "$ctl/planted.md"
    # shellcheck disable=SC2086  # the lists are space-separated paths by declaration
    _rule_fold "$ctl" $canon $copies planted.md > "$SB_TMP/ctlfold"
    local planted; planted="$(_rule_findings "$ctl" "$SB_TMP/ctlfold" "$(_rule_registers "$ctl" "$canon")")"
    printf '%s\n' "$planted" | grep -F "$victim does not carry" >/dev/null \
      || cf "(control) emptying the registered copy $victim was not reported: ${planted:-(nothing)}"
    printf '%s\n' "$planted" | grep -F "planted.md carries" >/dev/null \
      || cf "(control) the key planted in an unlisted file was not reported: ${planted:-(nothing)}"
  fi

  finish "$nregs restated rule(s) declared in RULE-COPIES blocks: every listed copy carries its key sentence, no unlisted shipped file does, and an emptied copy and a planted echo are both named; adopted root documents not measured: ${adopted:- (none)}"
  teardown
}

# =============================================================================
# PROJECT.md's gates table has one row per contract sheet — run PROJECT.md's OWN check block
# =============================================================================
# PROJECT.md § Quality gates ships a two-command self-check (every contract-sheet link resolves;
# every sheet under process/contracts/ has a row in the gates table) and tells the reader to run
# it. THE BLOCK IS READ FROM PROJECT.md AT RUN TIME and run as printed, never typed here: a copy
# stays green through any edit to the real command. Run on the shipped tree it prints nothing.
# The control strikes one sheet's table row in a copy that still cites the sheet elsewhere in the
# file, which is the shape an unbounded search passes.
case_project_md_one_row_per_contract_sheet() {
  cf_reset
  make_sandbox
  local pm="$REAL_REPO_ROOT/PROJECT.md"
  [ -f "$pm" ] || { skp "PROJECT.md: one row per contract sheet" "PROJECT.md absent from this tree"; teardown; return; }
  [ -d "$REAL_REPO_ROOT/process/contracts" ] \
    || { skp "PROJECT.md: one row per contract sheet" "process/contracts/ absent from this tree"; teardown; return; }

  # ASSERT THE OPERAND: the directory must actually carry sheets, or a green run proves nothing.
  local nsheets
  nsheets="$(find "$REAL_REPO_ROOT/process/contracts" -maxdepth 1 -name '*.md' ! -name 'README.md' | wc -l | tr -d ' ')"
  [ "${nsheets:-0}" -ge 5 ] \
    || _fixture_die "case_project_md_one_row_per_contract_sheet: only $nsheets sheet(s) under process/contracts/ — too few to be the shipped set; the scan lost its operand."

  # THE OPERAND: the printed block, the first fenced sh block after the sentence that introduces it.
  local block
  block="$(awk '/^To prove every \*\*contract-sheet\*\* reference/ { seen=1; next }
                seen && /^```sh$/ { inblk=1; next }
                inblk && /^```$/ { exit }
                inblk { print }' "$pm")"
  case "$block" in *"process/contracts/"*"UNROWED"*) : ;; *) cf "PROJECT.md's printed contract-sheet check was not found — the extraction no longer reads its shape, so the assertions below have no operand"; finish "PROJECT.md: one row per contract sheet"; teardown; return ;; esac

  local got
  got="$( cd "$REAL_REPO_ROOT" && sh -c "$block" 2>&1 )"
  [ -z "$got" ] || cf "PROJECT.md's own check printed on the shipped tree: $(printf '%s' "$got" | tr '\n' '|')"

  # ── THE REDDENING CONTROL, on a COPY — never the live tree: strike ONE sheet's row from the
  #    gates table, keep the sheet cited elsewhere in the file, and run the same printed block.
  local ctl="$SB_TMP/ctl-project-md" p rel victim=""
  mkdir -p "$ctl/process/contracts"
  cp "$pm" "$ctl/PROJECT.md"
  cp "$REAL_REPO_ROOT"/process/contracts/*.md "$ctl/process/contracts/"
  for p in "$ctl"/process/contracts/*.md; do
    rel="process/contracts/$(basename "$p")"
    if [ -z "$victim" ] && [ "$rel" != "process/contracts/README.md" ] && grep -E "^\|.*[(]$rel[)]" "$ctl/PROJECT.md" >/dev/null; then
      victim="$rel"
    fi
  done
  if [ -z "$victim" ]; then
    _control_did_not_run "find a rowed sheet in the copy to strike"
  else
    grep -vE "^\|.*[(]$victim[)]" "$ctl/PROJECT.md" > "$ctl/PROJECT.md.stripped" && mv "$ctl/PROJECT.md.stripped" "$ctl/PROJECT.md"
    printf '\nSee [`%s`](%s) for the sheet itself.\n' "$victim" "$victim" >> "$ctl/PROJECT.md"
    grep -F "$victim" "$ctl/PROJECT.md" >/dev/null || _fixture_die "case_project_md_one_row_per_contract_sheet: the sheet is not cited outside the table, so the control is not the shape under test"
    grep -E "^\|.*[(]$victim[)]" "$ctl/PROJECT.md" >/dev/null && _fixture_die "case_project_md_one_row_per_contract_sheet: the table row was not struck"
    local planted
    planted="$( cd "$ctl" && sh -c "$block" 2>&1 )"
    [ "$planted" = "UNROWED $victim" ] \
      || cf "(control) striking $victim's table row, with the sheet still cited elsewhere in the file, was not reported as exactly 'UNROWED $victim': ${planted:-(nothing)}"
  fi

  finish "PROJECT.md: $nsheets contract sheet(s), the printed check (read at run time) is silent on the shipped tree, and a struck table row is reported although the sheet is cited elsewhere"
  teardown
}

# =============================================================================
# CASE — THE SHIPPED TREE IS check-board [l]-CLEAN AFTER kit-init.
#
# Arm [l] reads any scanned file's `[decision: D-NN]`-style form as a citation of a register entry,
# so a shipped document that illustrates the form with real digits reads as dangling in an adopter's
# day-one self-check. The kit-init sandboxes omit process/ and the root documents, so no other case
# runs check-board over the files such a form would live in. This one copies every shipped top-level
# entry the sandbox lacks, stamps it with kit-init, and refuses on any [l] finding. The scanned
# population is asserted (the release notes are in it), and the control plants a real-digit form in
# a copy of that file and requires the case to go red.
# =============================================================================
case_shipped_tree_is_citation_clean_after_kit_init() {
  cf_reset
  if ! has_kit_init; then skp "shipped tree is [l]-clean after kit-init" "scripts/kit-init.sh absent"; return; fi
  if ! has_issue_template; then skp "shipped tree is [l]-clean after kit-init" "$ISSUE_TEMPLATE_ABSENT"; return; fi
  # kit-init refuses a repository that has lived, so on an adopted tree the operand (an unstamped
  # shipped tree) is absent: N/A there, a real check on the pristine zip.
  local lived; lived="$(_tree_has_lived)"
  if [ -n "$lived" ]; then
    skp_lived "shipped tree is [l]-clean after kit-init" "the shipped tree is not an operand once $lived (kit-init refuses it)"; return
  fi
  kit_init_sandbox
  local e name notes="process/KIT-RELEASE-NOTES.md"
  # Every shipped top-level entry the sandbox does not already have, taken from the real tree
  # BEFORE the stamp (docs/, requirements/, dev/ and the root documents), and the whole of
  # process/, of which kit_init_sandbox holds only a part.
  for e in "$REAL_REPO_ROOT"/* "$REAL_REPO_ROOT"/.[!.]*; do
    [ -e "$e" ] || continue
    name="$(basename "$e")"
    case "$name" in .git|.claude) continue ;; esac
    if [ "$name" = process ]; then cp -R "$e/." "$SB_WORK/$name"
    else [ -e "$SB_WORK/$name" ] || cp -R "$e" "$SB_WORK/$name"; fi
  done
  [ -f "$SB_WORK/$notes" ] \
    || { cf "the sandbox carries no $notes — the scan has lost the file this case exists for"; finish "shipped tree is [l]-clean after kit-init"; teardown; return; }
  publish_sandbox

  local out rc sec
  out="$("$SB_WORK/scripts/kit-init.sh" --prefix SBX --trunk "$SB_TRUNK" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "kit-init exited $rc on the shipped tree: $(printf '%s' "$out" | tail -5 | tr '\n' '|')"
  [ -f "$SB_WORK/$notes" ] || cf "kit-init removed $notes from the tree"

  out="$(cb_run)"; sec="$(printf '%s\n' "$out" | _cb_l_section)"
  [ -n "$sec" ] || cf "no [l] section in the report: $(printf '%s' "$out" | head -5 | tr '\n' '|')"
  case "$sec" in *skipped*) cf "arm [l] was skipped on the stamped tree, so it read nothing: $sec" ;; esac
  printf '%s\n' "$sec" | grep '⚠' >/dev/null \
    && cf "arm [l] reports a finding on the shipped tree after kit-init: $(printf '%s\n' "$sec" | grep '⚠' | head -3 | tr '\n' '|')"

  # CONTROL: a real-digit citation form in the release notes must turn the same report red.
  printf '\nAn example form: `[decision: D-9999]`.\n' >> "$SB_WORK/$notes"
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "plant a real-digit citation form" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push origin "$SB_TRUNK" >/dev/null 2>&1
  out="$(cb_run)"; sec="$(printf '%s\n' "$out" | _cb_l_section)"
  printf '%s\n' "$sec" | grep '⚠' | grep 'D-9999' >/dev/null \
    || cf "(control) a real-digit [decision: D-9999] planted in $notes was not reported by arm [l]: $sec"

  finish "the shipped tree, stamped by kit-init with process/ and the root documents present, has no arm [l] finding, and a real-digit citation form planted in the release notes is reported"
  teardown
}

# ── THE CARD-READ CENSUS. ───────────────────────────────────────────────────────
# _card_read_census <root> <keys> <rel>… — one line per read of a card's frontmatter key or
# resolution of a card's branch, "<kind> <rel>:<line>"; a line counts once. <keys> is the
# `|`-joined key set of the shipped card templates. The kinds:
#   field     a line, not a comment, with `^<key>:` (alone, in a `^(k|k):` alternation, or after
#             `^[[:space:]]*`) or the dynamic `"^" key ":` — the shapes an awk/grep/sed READ takes;
#             a `s|^<key>:` substitution is a write and is not a read;
#   branch    a line with rev-parse, show-ref or for-each-ref and refs/heads or refs/remotes;
#   exempt    either of those carrying `# card-read-exempt: <reason>` on the line or the line above,
#             with a non-empty reason (the reads and resolutions that are not a card's).
# The two libraries that hold the readers are left out of the population by the caller.
# BLIND SPOTS: a read spread over two physical lines, a key spelled by a variable the line does
# not show, a branch resolved with another git command (`ls-remote`, `log`), and a reason that
# does not say why (a reviewer's question).
_card_read_census() {
  local root="$1" keys="$2" rel; shift 2
  for rel in "$@"; do
    [ -f "$root/$rel" ] || continue
    awk -v rel="$rel" -v keys="$keys" '
      BEGIN {
        fre = "\\^(\\[\\[:space:\\]\\]\\*)?\\(?(" keys ")(\\|[A-Za-z_]+)*\\)?:"
        dre = "\"\\^\" +[A-Za-z_]+ +\":"
        bre = "(rev-parse|show-ref|for-each-ref)"
        rre = "refs/(heads|remotes)"
        ere = "card-read-exempt:[[:space:]]*[^[:space:]]"
      }
      {
        s = $0; ex = (prev ~ ere) || (s ~ ere); p = prev; prev = s
        if (s ~ /^[[:space:]]*#/) next
        t = s; gsub(/s[|\/,#]\^/, "", t)
        kind = ""
        if (t ~ fre || t ~ dre) kind = "field"
        else if (t ~ bre && t ~ rre) kind = "branch"
        if (kind != "") print (ex ? "exempt" : kind) " " rel ":" NR
      }' "$root/$rel"
  done
}

# =============================================================================
# CASE — EVERY READ OF A CARD'S FRONTMATTER KEY OR BRANCH GOES THROUGH THE TWO LIBRARIES.
#
# lib/card-field.sh and lib/branch-rev.sh are the one reader of a card's key and the one
# resolution of a card's branch; a script that reads a key or resolves a branch itself is a second
# reader that agrees until a card shapes a value differently. THE POPULATION is every line, in the
# manifest's shell programs less the harness, the two libraries, the vendored skills and consumers/,
# that `_card_read_census` reads as a card's key or branch; THE KEYS are those of the shipped card
# templates, derived here, never typed. Each must carry `# card-read-exempt: <reason>` (a read that
# is not a card's, or a card read that is genuinely another shape). PASS/FAIL: the operand is
# fixed, a planted control has a known answer for every row, and an ablation of each mechanism must
# turn it red. It checks the exemption is DECLARED with a reason, not that the reason is true.
# =============================================================================
case_card_reads_go_through_the_two_libraries() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST"
  [ -f "$man" ] \
    || _fixture_die "case_card_reads_go_through_the_two_libraries: process/KIT-MANIFEST is absent, which the startup guard should already have refused."

  # ── THE KEYS: the frontmatter keys of the shipped card templates.
  local keys="" tf
  for tf in "$REAL_REPO_ROOT"/.claude/templates/*.template.md; do
    [ -f "$tf" ] || continue
    keys="$keys
$(awk '/^---[[:space:]]*$/ { n++; next } n == 1 && /^[A-Za-z_]+:/ { sub(/:.*/, ""); print }' "$tf")"
  done
  keys="$(printf '%s\n' "$keys" | sort -u | grep . | tr '\n' '|' | sed 's/|$//')"
  local kk
  for kk in branch prd id; do
    case "|$keys|" in *"|$kk|"*) ;; *) _fixture_die "case_card_reads_go_through_the_two_libraries: the templates' keys read [$keys], which lack '$kk' — the templates moved." ;; esac
  done

  # ── THE CONTROL: a planted file whose sites are known, with the lines that must NOT count.
  local tmp; tmp="$(mktemp -d)"; _scratch_register "$tmp"
  cat > "$tmp/planted.sh" <<'PLANT'
#!/usr/bin/env bash
# awk '/^branch:/{print}' in a comment
x=$(awk '/^prd:/{print $2; exit}' "$f")
echo "Next: set prd: in the card"
x=$(grep -m1 '^id:' "$f")
sed -e "s|^id: .*|id: $ID|" "$f"
x=$(sed -n '/^branch:/p' "$f")
x=$(awk '/^(forks|prd):/{print}' "$f")
x=$(awk '/^[[:space:]]*blocks:/{print}' "$f")
x=$(awk -v key=id '$0 ~ ("^" key ":") {print}' "$f")
x=$(awk '/^target:/{print}' "$f")
x=$(awk '/^prd:/{print}' "$f")   # card-read-exempt: a PRD file, not a card
# card-read-exempt: the line below is a template
x=$(awk '/^prd:/{print}' "$f")
x=$(awk '/^prd:/{print}' "$f")   # card-read-exempt:
x=$(awk '/^prd:/{print}' "$f")   # card-read-exempt:   
git rev-parse --verify "refs/heads/$b"
git for-each-ref refs/remotes/origin/
git rev-parse HEAD
git log refs/heads/$b
git rev-parse "refs/remotes/$r/$t"   # card-read-exempt: the trunk
PLANT
  local got want
  got="$(_card_read_census "$tmp" "$keys" planted.sh)"
  want="$(printf '%s\n' 'field planted.sh:3' 'field planted.sh:5' 'field planted.sh:7' 'field planted.sh:8' \
                        'field planted.sh:9' 'field planted.sh:10' 'exempt planted.sh:12' 'exempt planted.sh:14' \
                        'field planted.sh:15' 'field planted.sh:16' 'branch planted.sh:17' 'branch planted.sh:18' \
                        'exempt planted.sh:21')"
  rm -rf "$tmp"
  [ "$got" = "$want" ] \
    || cf "(instrument) the card-read census misread its planted control — want [$(printf '%s' "$want" | tr '\n' '|')], got [$(printf '%s' "$got" | tr '\n' '|')]; every verdict below is untrustworthy"

  # ── THE POPULATION.
  local rel pop=()
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in scripts/test/*|scripts/lib/card-field.sh|scripts/lib/branch-rev.sh|.claude/skills/*|consumers/*) continue ;; esac
    case "$(head -1 "$REAL_REPO_ROOT/$rel" 2>/dev/null)" in '#!'*sh) pop+=("$rel") ;; esac
  done <<EOF5
$(grep -v '^#' "$man" | awk '{print $2}')
EOF5
  [ "${#pop[@]}" -gt 0 ] \
    || cf "(instrument) the manifest yielded no shipped shell program — the shebang test stopped matching"

  local sites nex bad nbad
  sites="$(_card_read_census "$REAL_REPO_ROOT" "$keys" ${pop[@]+"${pop[@]}"})"
  nex="$(printf '%s\n' "$sites" | grep -c '^exempt ' || true)"
  [ "$nex" -gt 0 ] \
    || cf "(instrument) not one exempt read was found in the shipped programs — the census stopped matching, so 'every read is exempt or moved' is true of nothing"
  bad="$(printf '%s\n' "$sites" | grep -E '^(field|branch) ' || true)"
  if [ -n "$bad" ]; then
    nbad="$(printf '%s\n' "$bad" | grep -c . || true)"
    printf '%s\n' "$bad" | sed 's/^/        card-read-outside-the-libraries: /'
    cf "$nbad read(s) of a card's key or branch sit outside lib/card-field.sh and lib/branch-rev.sh — call kit_card_field / kit_card_has_field / kit_card_branch_rev, or mark a read that is not a card's with  # card-read-exempt: <reason>: $(printf '%s' "$bad" | sed 's/^[a-z]* //' | tr '\n' ' ' | cut -c1-600)"
  fi

  # ── THE ABLATION: in a scratch copy of a real file, (a) append a reader of each kind, (b) strip a
  #    real exemption; the census must report exactly one more read in each case.
  local pick prel pline abl before after k line
  for k in field-awk field-grep branch dynamic; do
    case "$k" in
      field-awk)  line="x=\$(awk '/^prd:/{print \$2; exit}' \"\$f\")" ;;
      field-grep) line="x=\$(grep -m1 '^branch:' \"\$f\")" ;;
      branch)     line="git rev-parse --verify \"refs/heads/\$b\"" ;;
      dynamic)    line="x=\$(awk -v key=id '\$0 ~ (\"^\" key \":\") {print}' \"\$f\")" ;;
    esac
    prel="${pop[0]}"
    abl="$(mktemp -d)"; _scratch_register "$abl"; mkdir -p "$abl/$(dirname "$prel")"
    { cat "$REAL_REPO_ROOT/$prel"; printf '%s\n' "$line"; } > "$abl/$prel"
    before="$(_card_read_census "$REAL_REPO_ROOT" "$keys" "$prel" | grep -cE '^(field|branch) ' || true)"
    after="$(_card_read_census "$abl" "$keys" "$prel" | grep -cE '^(field|branch) ' || true)"
    rm -rf "$abl"
    [ "$after" -eq $(( before + 1 )) ] \
      || cf "(ablation) appending a '$k' read to $prel left $after unexempt read(s) in that file (was $before, want $(( before + 1 ))) — the census does not go red on that shape"
  done
  pick="$(printf '%s\n' "$sites" | grep '^exempt ' | sed -n '1p')"
  prel="$(printf '%s' "$pick" | awk '{print $2}')"; pline="${prel##*:}"; prel="${prel%:*}"
  abl="$(mktemp -d)"; _scratch_register "$abl"; mkdir -p "$abl/$(dirname "$prel")"
  before="$(_card_read_census "$REAL_REPO_ROOT" "$keys" "$prel" | grep -cE '^(field|branch) ' || true)"
  awk '{ gsub(/card-read-exempt:/, "card-read-exemp:"); print }' "$REAL_REPO_ROOT/$prel" > "$abl/$prel"
  after="$(_card_read_census "$abl" "$keys" "$prel" | grep -cE '^(field|branch) ' || true)"
  rm -rf "$abl"
  [ "$after" -gt "$before" ] \
    || cf "(ablation) breaking every exemption tag in $prel left $after unexempt read(s) (was $before) — the census does not go red when an exemption is removed"

  finish "all reads of a card's frontmatter key and resolutions of a card's branch in ${#pop[@]} shipped shell program(s) go through lib/card-field.sh and lib/branch-rev.sh or carry a reasoned card-read-exempt marker ($nex exempt); the census read its planted control exactly, and appending each kind of reader, or removing the exemptions, turned it red"
}

# =============================================================================
# CASE — EVERY case_* NAME THE SHIPPED PROSE CITES IS A CASE THAT EXISTS.
# A comment or a doc that sends the reader to a case by name is a pointer; a pointer to a name
# nothing defines sends them nowhere. The population is every path process/KIT-MANIFEST lists
# (the release notes and their history cite cases by the names they had when they shipped, so
# they are not read); the defined set is every `case_<name>()` under scripts/test/cases/. A cited
# name ending in `*` is a prefix and must match at least one defined name. A control proves the
# resolver reports a planted name nothing defines.
# =============================================================================
_case_names_missing() {   # <defined-names, one per line> <cited token>... — the tokens nothing defines
  local defined="$1" tok pre; shift
  for tok in "$@"; do
    case "$tok" in
      *\*) pre="${tok%\*}"; [ "$(printf '%s\n' "$defined" | grep -c "^$pre")" -gt 0 ] || printf '%s\n' "$tok" ;;
      *)   [ "$(printf '%s\n' "$defined" | grep -cx -- "$tok")" -gt 0 ] || printf '%s\n' "$tok" ;;
    esac
  done
}

case_cited_case_names_exist() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" cdir="$REAL_SCRIPTS/test/cases" defined rel f n=0 ncited=0 miss="" got
  [ -f "$man" ] || _fixture_die "case_cited_case_names_exist: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  if [ ! -d "$cdir" ]; then
    skp "cited case names exist" "scripts/test/cases/ is absent from this tree"
    return
  fi
  # A case an add-on ships (modules/<name>/test/cases/) is defined too: its CASE-LIST cites it. So is a case a pack of this
  # tree holds in one of its case lists: it runs once the pack is unpacked, and a tree may unpack one pack and not another.
  defined="$( { for f in "$cdir"/*.sh "$REAL_REPO_ROOT"/modules/*/test/cases/*.sh; do [ -f "$f" ] && grep -h '^case_[A-Za-z0-9_]*()' "$f"; done | sed 's/().*$//'
                ( _harness_packed_note "$REAL_REPO_ROOT"; printf '%s\n' "$PACKED_CASES" | cut -f1 ); } | grep . | sort -u)"
  [ "$(printf '%s\n' "$defined" | grep -c .)" -gt 20 ] \
    || _fixture_die "case_cited_case_names_exist: only $(printf '%s\n' "$defined" | grep -c .) case definition(s) were read — the derivation stopped matching, and 'every cited case exists' would be true of nothing."

  # CONTROL: the resolver reports a name nothing defines, and accepts a defined one and a prefix.
  local ghost="case_""zz_defined_nowhere" ghostpre="case_""zz*"
  got="$(_case_names_missing "$defined" "$ghost" "$(printf '%s\n' "$defined" | sed -n '1p')" "$ghostpre")"
  [ "$got" = "$ghost
$ghostpre" ] || cf "(control) the resolver did not report exactly the two undefined tokens: $(printf '%s' "$got" | tr '\n' '|')"

  # CONTROL, the add-on arm: scripts/test/run.sh's CORE_CASES list names add-on cases, and a project that deleted an
  # add-on's directory (process/MODULES.md lets it keep the manifest row) no longer defines them. The harness leaves
  # such a name out of --core and names it, so the census excuses it in that list and nowhere else — and only in a tree
  # that has been adopted, and only while the add-on's directory is gone. Three fabricated roots: directory gone (the
  # names come back), directory present (none), no add-on row (none).
  local rac rname="case_""zz_addon_core" ctl_got
  rac="$(mktemp -d)"; _scratch_register "$rac"
  mkdir -p "$rac/process" "$rac/scripts/test"
  printf '%s\n' "CORE_CASES=(" "  $rname" ")" > "$rac/scripts/test/run.sh"
  printf '%s\n' "aaaa  scripts/test/run.sh  KIT  -" "bbbb  modules/zz/module.manifest  KIT  -" > "$rac/process/KIT-MANIFEST"
  ctl_got="$(_removed_addon_core_names "$rac")"
  [ "$ctl_got" = "$rname" ] || cf "(control) an add-on's directory is gone and its manifest row kept, but _removed_addon_core_names did not return the core list's name: '$ctl_got'"
  # A core case the core list names beside it (listed in the harness's own CASES array or CASE-LIST, so a core case,
  # not the add-on's) is never excused, though it is just as undefined: that is a dangling pointer the census must see.
  local rcore="case_""zz_core_listed" rsmoke="case_""zz_smoke_listed"
  printf '%s\n' "CASES=(" "  $rsmoke" ")" "CORE_CASES=(" "  $rname" "  $rcore" "  $rsmoke" ")" > "$rac/scripts/test/run.sh"
  printf '%s\n' "# the core cases" "$rcore" > "$rac/scripts/test/CASE-LIST"
  ctl_got="$(_removed_addon_core_names "$rac")"
  [ "$ctl_got" = "$rname" ] || cf "(control) beside a removed add-on's name, _removed_addon_core_names excused a core case the harness's own lists name: '$(printf '%s' "$ctl_got" | tr '\n' ' ')'"
  rm -f "$rac/scripts/test/CASE-LIST"
  printf '%s\n' "CORE_CASES=(" "  $rname" ")" > "$rac/scripts/test/run.sh"
  mkdir -p "$rac/modules/zz"
  ctl_got="$(_removed_addon_core_names "$rac")"
  [ -z "$ctl_got" ] || cf "(control) the add-on's directory is present, yet _removed_addon_core_names excused: '$ctl_got'"
  printf '%s\n' "aaaa  scripts/test/run.sh  KIT  -" > "$rac/process/KIT-MANIFEST"
  rmdir "$rac/modules/zz"
  ctl_got="$(_removed_addon_core_names "$rac")"
  [ -z "$ctl_got" ] || cf "(control) the manifest names no add-on, yet _removed_addon_core_names excused: '$ctl_got'"
  rm -rf "$rac"
  local excuse="" nexcused=0 excused_names="" tok
  [ -z "$(_tree_has_lived)" ] || excuse="$(_removed_addon_core_names "$REAL_REPO_ROOT")"

  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    case "$rel" in process/KIT-RELEASE-NOTES.md|process/KIT-RELEASE-HISTORY.md) continue ;; esac
    n=$((n+1))
    got="$(grep -IhoE '(^|[^A-Za-z0-9_])case_[A-Za-z0-9_]+\*?' "$f" 2>/dev/null | sed -E 's/^[^A-Za-z0-9_]//' | sort -u || true)"
    [ -n "$got" ] || continue
    ncited=$((ncited + $(printf '%s\n' "$got" | grep -c .)))
    # shellcheck disable=SC2046
    got="$(_case_names_missing "$defined" $(printf '%s\n' "$got" | tr '\n' ' '))"
    if [ -n "$got" ] && [ -n "$excuse" ] && [ "$rel" = "scripts/test/run.sh" ]; then
      for tok in $got; do
        if printf '%s\n' "$excuse" | grep -xF -- "$tok" >/dev/null; then
          nexcused=$((nexcused + 1)); excused_names="$excused_names $tok"
          got="$(printf '%s\n' "$got" | grep -vxF -- "$tok" || true)"
        fi
      done
    fi
    [ -z "$got" ] || miss="$miss $rel:$(printf '%s' "$got" | tr '\n' ',')"
  done <<EOF_MAN
$(awk '!/^#/ && NF >= 2 { print $2 }' "$man")
EOF_MAN
  [ "$n" -gt 0 ] || cf "(control) no path was read from process/KIT-MANIFEST, so the scan covered nothing"
  [ "$ncited" -gt 20 ] || cf "(control) only $ncited case name(s) were found cited across $n file(s) — the pattern stopped matching"
  [ -z "$miss" ] || cf "shipped prose cites a case that no file under scripts/test/cases/ or modules/*/test/cases/ defines:$miss"
  local xnote=""
  [ "$nexcused" -eq 0 ] || xnote="; $nexcused name(s) in scripts/test/run.sh's core list belong to an add-on whose directory this project removed and are not read as dangling:$excused_names"
  finish "every case_* name cited in the $n shipped file(s) the manifest lists is defined under scripts/test/cases/ (or, for a trailing-star prefix, matches a defined name) — $ncited citation(s) read; the resolver was shown to report a planted undefined name$xnote"
}

# =============================================================================
# CASE — A CONTRACT SHEET'S RULE-ID TABLE LISTS EXACTLY THE IDS ITS SCRIPT RAISES.
# A sheet that tabulates refusals under a `| Rule id |` header is the reimplementer's list of what
# the mechanism refuses; an id the script raises and the table lacks is a refusal the sheet does not
# know, and one the table names that the script never raises is a promise nothing keeps. The
# population is every contract sheet carrying that header, paired by name with scripts/<name>.sh.
# A sheet that lists its refusals another way is not judged here, and neither is a script whose
# sheet has no table.
# =============================================================================
_rule_id_table_diff() {   # <sheet> <script> — "SHEET-ONLY <id>" / "SCRIPT-ONLY <id>", one per difference
  local sheet="$1" script="$2" listed raised
  listed="$(awk '/^\| Rule id \|/ {t=1; next} t && /^\|/ {print; next} t {t=0}' "$sheet" \
              | awk -F'|' '{print $2}' | grep -oE '`[a-z][a-z0-9]*(-[a-z0-9]+)+`' | tr -d '`' | sort -u)"
  raised="$(grep -hoE 'kit_refuse +[0-9]+ +[a-z][a-z0-9]*(-[a-z0-9]+)+' "$script" | awk '{print $3}' | sort -u)"
  comm -23 <(printf '%s\n' "$listed") <(printf '%s\n' "$raised") | sed '/^$/d; s/^/SHEET-ONLY /'
  comm -13 <(printf '%s\n' "$listed") <(printf '%s\n' "$raised") | sed '/^$/d; s/^/SCRIPT-ONLY /'
}

case_contract_rule_id_tables_match_the_ids_raised() {
  cf_reset
  local cdir="$REAL_REPO_ROOT/process/contracts" sheet name script diff n=0 bad="" ctl
  if [ ! -d "$cdir" ]; then
    skp "contract rule-id tables match the ids raised" "process/contracts/ is absent from this tree"
    return
  fi
  for sheet in "$cdir"/*.md; do
    [ -f "$sheet" ] || continue
    [ "$(grep -c '^| Rule id |' "$sheet")" -gt 0 ] || continue
    name="$(basename "$sheet" .md)"; script="$REAL_SCRIPTS/$name.sh"
    [ -f "$script" ] || { bad="$bad $name(no scripts/$name.sh to pair with)"; continue; }
    n=$((n+1))
    diff="$(_rule_id_table_diff "$sheet" "$script")"
    [ -z "$diff" ] || bad="$bad $name:$(printf '%s' "$diff" | tr '\n' ',' | tr ' ' '=')"
  done
  [ "$n" -ge 2 ] || _fixture_die "case_contract_rule_id_tables_match_the_ids_raised: only $n contract sheet(s) carry a '| Rule id |' table — the derivation stopped matching, and 'the tables match' would be true of nothing."

  # CONTROL, both directions, on copies — never the shipped files: drop one row from a sheet, and
  # add a row for an id nothing raises; the diff must name exactly those two.
  ctl="$(mktemp -d)"; _scratch_register "$ctl"
  sheet="$(grep -l '^| Rule id |' "$cdir"/*.md | sed -n '1p')"; name="$(basename "$sheet" .md)"
  local base_n; base_n="$(_rule_id_table_diff "$sheet" "$REAL_SCRIPTS/$name.sh" | grep -c '^SCRIPT-ONLY ')"
  awk '/^\| Rule id \|/ {t=1} t && /^\| `/ && !d {d=1; next} {print} t && /^\|---/ && !p {p=1; print "| `zz-phantom-rule` | planted |"}' "$sheet" > "$ctl/sheet.md"
  diff="$(_rule_id_table_diff "$ctl/sheet.md" "$REAL_SCRIPTS/$name.sh")"
  rm -rf "$ctl"
  [ "$(printf '%s\n' "$diff" | grep -c '^SHEET-ONLY zz-phantom-rule$')" -eq 1 ] \
    || cf "(control) a planted row for an id nothing raises was not reported SHEET-ONLY: $(printf '%s' "$diff" | tr '\n' '|')"
  [ "$(printf '%s\n' "$diff" | grep -c '^SCRIPT-ONLY ')" -eq $((base_n + 1)) ] \
    || cf "(control) a row dropped from the table did not add exactly one SCRIPT-ONLY line to the $base_n already reported: $(printf '%s' "$diff" | tr '\n' '|')"

  [ -z "$bad" ] || cf "a contract sheet's '| Rule id |' table and the ids its script raises through kit_refuse differ (SHEET-ONLY: listed, never raised; SCRIPT-ONLY: raised, not listed):$bad"
  finish "the '| Rule id |' table of each of the $n contract sheet(s) that carries one lists exactly the rule ids its script raises through kit_refuse, in both directions — the diff was shown to report a planted phantom row and a dropped row"
}

# =============================================================================
# CASE — THE REACHABILITY WALK'S SELF-TEST FAILS WHEN EDGE (d) IS ABLATED.
# `--self-test` claims to re-prove the leading-`$VAR/` strip. The claim holds only if the
# self-test goes red when the strip is gone, so it is run twice over copies of the instruments:
# as shipped (the fixture must report edge (d) resolving) and with the strip loop replaced by
# `pass` (it must report edge (d) unresolved and end in SELF-TEST FAIL). The tree under --root is
# the sandbox, which has no kit starter roots, so the verdict line alone is not the signal: the
# `edge (d)` line is.
# Python is the declared carve-out: no interpreter SKIPs.
# =============================================================================
case_reachability_self_test_fails_when_edge_d_is_ablated() {
  cf_reset
  if ! command -v python3 >/dev/null 2>&1; then
    skp "the reachability self-test fails when edge (d) is ablated" "python3 absent — these are advisory instruments and Python is their declared carve-out"
    return
  fi
  make_sandbox
  local hy="$SB_WORK/scripts/hygiene"
  if [ ! -f "$hy/reachability_walk.py" ]; then
    skp "the reachability self-test fails when edge (d) is ablated" "scripts/hygiene/reachability_walk.py absent — this kit ships no advisory instruments"
    teardown; return
  fi
  local probe="$SB_TMP/edge-d-probe" out_ok out_ablated line_ok line_ablated
  rm -rf "$probe"; mkdir -p "$probe"
  cp -R "$hy" "$probe/hygiene" 2>/dev/null
  out_ok="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$probe/hygiene/reachability_walk.py" --self-test --root "$SB_WORK" 2>&1 )"
  line_ok="$(printf '%s\n' "$out_ok" | grep '^edge (d)')"
  case "$line_ok" in
    *resolves) ;;
    *) cf "(control) the shipped self-test does not report edge (d) resolving: ${line_ok:-no 'edge (d)' line at all in: $(printf '%s' "$out_ok" | tr '\n' '|' | cut -c1-200)}" ;;
  esac
  perl -0777 -i -pe 's{    while segments and _VAR_SEG\.match\(segments\[0\]\):\n        segments = segments\[1:\]\n}{    pass\n}' "$probe/hygiene/citation_index.py"
  if grep -q 'while segments and _VAR_SEG' "$probe/hygiene/citation_index.py"; then
    cf "(control) the ablation did not take on the copy — the anchor moved, so nothing below shows the self-test can go red"
  else
    out_ablated="$( cd "$SB_WORK" && PYTHONDONTWRITEBYTECODE=1 python3 "$probe/hygiene/reachability_walk.py" --self-test --root "$SB_WORK" 2>&1 )"
    line_ablated="$(printf '%s\n' "$out_ablated" | grep '^edge (d)')"
    case "$line_ablated" in
      *"DOES NOT RESOLVE") ;;
      *) cf "edge (d) ablated, the self-test still does not report it unresolved: ${line_ablated:-no 'edge (d)' line at all in: $(printf '%s' "$out_ablated" | tr '\n' '|' | cut -c1-200)}" ;;
    esac
    printf '%s\n' "$out_ablated" | grep '^SELF-TEST FAIL' >/dev/null \
      || cf "edge (d) ablated, the self-test did not end in SELF-TEST FAIL: $(printf '%s' "$out_ablated" | tail -3 | tr '\n' '|')"
  fi
  finish "the reachability walk's --self-test reports edge (d) resolving on a fixture only that edge can resolve, and with the leading-\$VAR/ strip ablated reports it unresolved and ends in SELF-TEST FAIL"
  teardown
}

# =============================================================================
# CASE — EVERY RELEASE-HISTORY SECTION'S ACTION REQUIRED BULLETS ARE READ BY THE UPGRADE READER.
# `kit-upgrade.sh`'s notes_items (extracted at run time) lists only entries under an
# `### Action required` heading. The bullets that carry an obligation (a lead `**Action required`,
# in any capitalisation, at the start of the bullet or of a paragraph in it) are DERIVED from the
# shipped history file before the reader runs: each section must yield at least that many rows, and
# no such bullet may sit outside the heading, which is the only place the reader looks. A section
# whose obligations sit under no such heading gives its reader an empty checklist and a clean --finish.
# =============================================================================
case_release_history_action_required_entries_are_read() {
  cf_reset
  make_sandbox
  local hist="$REAL_REPO_ROOT/process/KIT-RELEASE-HISTORY.md" notes="$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" ku="$SB_WORK/scripts/kit-upgrade.sh"
  if [ ! -f "$hist" ] || [ ! -f "$notes" ] || [ ! -f "$ku" ]; then
    skp "the history's Action required entries are read" "process/KIT-RELEASE-HISTORY.md, process/KIT-RELEASE-NOTES.md or scripts/kit-upgrade.sh is absent from this tree"
    teardown; return
  fi
  local fn="$SB_TMP/notes-items.sh" want rows sec n got bad=""
  sed -n '/^notes_items() {/,/^}/p' "$ku" > "$fn"
  [ -s "$fn" ] || _fixture_die "case_release_history_action_required_entries_are_read: scripts/kit-upgrade.sh has no notes_items reader to extract"
  # Derived from the file as shipped: <section> TAB <count of obligation bullets>, and the bullets that
  # sit outside every Action required heading (the reader's own rule: a heading, then bullets).
  local outside
  want="$(awk 'function flush() { if (inb && hit) { c[s]++; if (!inact) o[s]++ } inb = 0; hit = 0 }
               /^## / { flush(); s = ""; inact = 0; if ($0 ~ /^## \[/) { s = $0; sub(/^## \[/, "", s); sub(/\].*$/, "", s) } next }
               /^###+ / { flush(); inact = ($0 ~ /^###+ Action required/); next }
               /^- / { flush(); inb = (s != "") }
               inb && tolower($0) ~ /^[ \t-]*\*\*action required/ { hit = 1 }
               END { flush(); for (k in c) printf "%s\t%d\t%d\n", k, c[k], o[k] + 0 }' "$hist")"
  [ -n "$want" ] || _fixture_die "case_release_history_action_required_entries_are_read: no history section holds an Action required bullet — the derivation lost its operand"
  rows="$( . "$fn"; notes_items "$notes" "$hist" )"
  while IFS="$(printf '\t')" read -r sec n outside; do
    [ -n "$sec" ] || continue
    got="$(printf '%s\n' "$rows" | awk -F'\t' -v s="$sec" '$1 == s { c++ } END { print c + 0 }')"
    [ "$got" -ge "$n" ] || bad="$bad [$sec]: $n obligation bullet(s), reader lists $got;"
    [ "$outside" -eq 0 ] || bad="$bad [$sec]: $outside obligation bullet(s) outside the Action required heading;"
  done <<KITEOF
$want
KITEOF
  [ -z "$bad" ] || cf "sections whose Action required bullets the upgrade reader does not list:$bad"
  finish "every release-history section with Action required bullets yields at least that many rows, and none sits outside the heading, from kit-upgrade.sh's own notes_items reader"
  teardown
}

# =============================================================================
# CASE — THE KIT-FEEDBACK SHAPE: A PRINTED-EVENT CAPTURE MOMENT, AN EFFECT, A ROOT-CAUSE BLOCK.
# A WEAK TEST, SAID SO: it pins that prose and a skeleton carry fixed tokens, not that a seat
# behaves as they say (that is measured by a run). It earns its place on three points only: the
# closed list gained its printed-event moment WITHOUT losing the sentence that closes it or the
# rows that switch it off; the entry shape carries `Effect:` and a short form; and the root-cause
# block's heading is NOT one the intake recipe `^## K-[0-9]+ ` counts as an entry. Every expected
# string is written here, never read back from the files it judges.
# =============================================================================
_kf_in() { grep "$@" >/dev/null; }   # stdin -> status; drains its input, so a producer never takes SIGPIPE
_kf_shape_missing() {   # <MANUAL> <skeleton> <adapter template> — prints one line per missing token
  local man="$1" skel="$2" adp="$3" sect m5 b d shape
  sect="$(awk '/^## Kit feedback/ {s=1; next} s && /^## / {exit} s' "$man")"
  [ -n "$sect" ] || { echo "MANUAL has no '## Kit feedback' section"; return 0; }
  printf '%s\n' "$sect" | _kf_in 'open-ended' \
    || echo "MANUAL: the closed-list sentence (no open-ended trigger) is gone"
  printf '%s\n' "$sect" | _kf_in '^| `manual` | No capture moment fires' || echo "MANUAL: the manual row no longer says no capture moment fires"
  printf '%s\n' "$sect" | _kf_in '^| `off` | No capture moment fires' || echo "MANUAL: the off row no longer says no capture moment fires"
  m5="$(printf '%s\n' "$sect" | awk '/^5\. \*\*M5: / {s=1} s && /^\*\*What an entry carries/ {exit} s')"
  [ -n "$m5" ] || echo "MANUAL: no item '5. **M5: '" 
  if [ -n "$m5" ]; then
    printf '%s\n' "$m5" | _kf_in 'printed' || echo "MANUAL M5: does not name what the kit printed"
    printf '%s\n' "$m5" | _kf_in 'next action' || echo "MANUAL M5: does not say the entry is written before the next action"
    printf '%s\n' "$m5" | _kf_in 'kit-finding:' || echo "MANUAL M5: does not say what a dispatched leg writes"
    printf '%s\n' "$m5" | _kf_in 'not a feeling' || echo "MANUAL M5: does not say why the list stays closed"
  fi
  b="$(printf '%s\n' "$sect" | awk '/^   - \(b\)/ {s=1; print; next} s && /^   - \(c\)/ {exit} s')"
  printf '%s\n' "$b" | _kf_in '\.progress-records' || echo "MANUAL M2 (b): does not read the refusal records"
  printf '%s\n' "$b" | _kf_in 'refusal=' || echo "MANUAL M2 (b): does not name the refusal= key it reads"
  d="$(printf '%s\n' "$sect" | awk '/^   - \(d\)/ {s=1; print; next} s && /^   - \(/ {exit} s && NF==0 {exit} s')"
  printf '%s\n' "$d" | _kf_in 'kit had none' || echo "MANUAL M2 (d): does not cover a gap the seat filled because the kit had none"
  shape="$(awk '/^## The shape of an entry/ {s=1; next} s && /^## Sending it/ {exit} s' "$skel")"
  printf '%s\n' "$shape" | _kf_in -F -- '- Effect: <blocks | misleads | friction>' || echo "skeleton: the entry shape has no 'Effect: blocks | misleads | friction' line"
  printf '%s\n' "$shape" | _kf_in 'inferred' || echo "skeleton: the entry shape does not say to mark an unrun sentence inferred"
  printf '%s\n' "$shape" | _kf_in 'short form' || echo "skeleton: no short form"
  _kf_in '^## Root causes — through K-NN' < "$skel" || echo "skeleton: no '## Root causes — through K-NN' block"
  _kf_in 'R-NN' < "$skel" || echo "skeleton: the root-cause block does not number its causes"
  _kf_in 'M5' < "$adp" || echo "adapter template: the kit-feedback line does not name M5"
}

case_kit_feedback_shape_has_the_printed_event_moment_effect_and_root_causes() {
  cf_reset
  make_sandbox
  local man="$REAL_REPO_ROOT/process/MANUAL.md" skel="$REAL_REPO_ROOT/process/templates/KIT-FEEDBACK.skeleton.md" \
        adp="$REAL_REPO_ROOT/process/templates/AGENTS-adapter.template.md" f got
  for f in "$man" "$skel" "$adp"; do
    [ -f "$f" ] || _fixture_die "kit-feedback shape check: $f is absent, so the check has no operand."
  done
  got="$(_kf_shape_missing "$man" "$skel" "$adp")"
  [ -z "$got" ] || cf "the kit-feedback shape is incomplete:
$(printf '%s\n' "$got" | sed 's/^/      /')"

  # The intake recipe counts entries by heading. A root-cause block must not be counted as one;
  # a real entry heading must be (so the recipe is shown to read at all).
  local rc k
  rc="$(grep '^## Root causes — through K-NN' "$skel" | head -n 1)"
  k="$(printf '%s\n' "## K-""07 — a finding" | grep -cE '^## K-[0-9]+ ' || true)"
  [ "$k" = "1" ] || cf "(control) the intake recipe '^## K-[0-9]+ ' did not count a plain entry heading"
  if [ -n "$rc" ]; then
    printf '%s\n' "${rc/NN/07}" | _kf_in -E '^## K-[0-9]+ ' \
      && cf "the root-cause heading is counted as an entry by the intake recipe: $rc"
  fi

  # CONTROL: the check names what it should when each part is taken away, on copies — never the live tree.
  local ctl="$SB_TMP/kfctl"; mkdir -p "$ctl"
  sed '/M5/d' "$man" > "$ctl/MANUAL.md"
  sed '/Effect:/d; /^## Root causes/d' "$skel" > "$ctl/skel.md"
  got="$(_kf_shape_missing "$ctl/MANUAL.md" "$ctl/skel.md" "$adp")"
  printf '%s' "$got" | _kf_in 'no item .5\. \*\*M5: ' || cf "(control) removing M5 from a copy of MANUAL was not reported"
  printf '%s' "$got" | _kf_in "no 'Effect:" || cf "(control) removing the Effect line from a copy of the skeleton was not reported"
  printf '%s' "$got" | _kf_in "no '## Root causes" || cf "(control) removing the root-cause block from a copy of the skeleton was not reported"
  finish "the closed list gained M5 (a printed event) and kept its closing sentence and its off rows; M2 (b) reads the refusal records and (d) covers a filled gap; the entry shape carries Effect, a short form and inferred marking; the root-cause block is not counted as an entry; each part is reported when removed from a copy"
  teardown
}

# =============================================================================
# CASE — THE STATUS FOLDER SET IS DECLARED IN ONE SHIPPED SCRIPT FILE.
# The seven names in lifecycle order, as a literal (pipe-, space- or comma-separated), appear in
# exactly one file of the shipped script population, and that file is scripts/lib/status-folders.sh.
# THE EXPECTED FILE IS TYPED HERE, never derived from the tree: a derived expectation agrees with
# whichever file a regression re-adds the literal to. scripts/test/ is outside the population: the
# harness's own sandbox builder keeps an independent list on purpose (a builder's list that drifts
# fails loudly; a guard's that drifts goes blind).
# =============================================================================
case_status_folder_set_is_declared_in_one_shipped_script() {
  cf_reset
  local man="$REAL_REPO_ROOT/process/KIT-MANIFEST" expected="scripts/lib/status-folders.sh"
  local re='todo[|, ]+in_progress[|, ]+dev_complete[|, ]+qa_complete[|, ]+blocked[|, ]+done[|, ]+declined'
  local rel f n=0 hits=""
  [ -f "$man" ] \
    || _fixture_die "case_status_folder_set_is_declared_in_one_shipped_script: process/KIT-MANIFEST is absent, which the startup guard should already have refused."
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$rel" in
      scripts/test/*) continue ;;
      *.sh|scripts/githooks/*|consumers/hooks/*) ;;
      *) continue ;;
    esac
    f="$REAL_REPO_ROOT/$rel"
    [ -f "$f" ] || continue
    n=$((n+1))
    grep -E -- "$re" "$f" >/dev/null 2>&1 && hits="$hits $rel"
  done <<EOF_MAN
$(awk '!/^#/ && NF >= 2 { print $2 }' "$man")
EOF_MAN
  [ "$n" -ge 20 ] \
    || cf "(control) only $n shipped script file(s) were scanned, too few to be the shipped script population; the scan lost its operand"
  hits="${hits# }"
  [ "$hits" = "$expected" ] \
    || cf "the seven-name status folder literal must appear in exactly one shipped script file, $expected; found: ${hits:-none}. A script that needs the set derives it from the variable that file declares"

  # CONTROL, on a copy: the pattern sees each separator form a carrier has used.
  local ctl
  ctl="$(mktemp)"
  printf "A='todo|in_progress|dev_complete|qa_complete|blocked|done|declined'\n" > "$ctl"
  grep -E -- "$re" "$ctl" >/dev/null || cf "(control) the pattern did not see the pipe form"
  printf 'A=(todo in_progress dev_complete qa_complete blocked done declined)\n' > "$ctl"
  grep -E -- "$re" "$ctl" >/dev/null || cf "(control) the pattern did not see the space form"
  printf 'A="todo, in_progress, dev_complete, qa_complete, blocked, done, declined"\n' > "$ctl"
  grep -E -- "$re" "$ctl" >/dev/null || cf "(control) the pattern did not see the comma form"
  rm -f "$ctl"
  finish "the status folder set literal is in exactly one of $n shipped script files: $expected"
}

# =============================================================================
# THE DESIGN-PASS DIRECTORY IS dev/design-passes/, AND dev/README.md INDEXES IT
# =============================================================================
# The dated passes live in `dev/design-passes/` and `dev/design/` no longer exists. Hard-coded
# expectations: the answer is not derived from the tree.
case_the_design_pass_directory_is_design_passes_and_indexed() {
  cf_reset
  local L="the shipped tree has dev/design-passes/ and no dev/design/, and dev/README.md indexes design-passes/ and no design/"
  local root="$REAL_REPO_ROOT" readme
  [ -d "$root/dev" ] || { skp "$L" "no dev/ in this tree"; return; }
  [ -d "$root/dev/design-passes" ] || cf "dev/design-passes/ is not in the shipped tree"
  [ ! -e "$root/dev/design" ] || cf "dev/design/ is still in the shipped tree"
  readme="$root/dev/README.md"
  if [ ! -f "$readme" ]; then cf "dev/README.md is absent"; else
    grep -F '[`design-passes/`](design-passes/)' "$readme" >/dev/null || cf "dev/README.md has no row for design-passes/"
    grep -F '[`design/`](design/)' "$readme" >/dev/null && cf "dev/README.md still indexes design/"
    grep -F '`refactor/`, `design-passes/`)' "$readme" >/dev/null || cf "dev/README.md's role-outputs heading does not list design-passes/"
  fi
  finish "$L"
}

# =============================================================================
# CASE — NO SHIPPED FILE BUT THE CATALOGUE NAMES A MODULE THE KIT SHIPS PACKED.
# A path a core file spells (`modules/<name>`) leads nowhere in a tree that has not unpacked the pack, and a link in the
# modules index to the module's own directory dangles. The modules index, the catalogue, the manifest and the release
# notes and history are the places a module is named. The scan reads what the manifest lists; the module's own files are
# its pack's members, and are not read. The control plants a file that names a packed module and finds it.
# =============================================================================
_manifest_files_naming_a_module() {  # <root> <module name>… — "<file>" for each file the manifest lists, outside the allowed few, that names a module
  local root="$1" n en f rel list=() allow=" process/MODULES.md process/KIT-MANIFEST process/KIT-RELEASE-NOTES.md process/KIT-RELEASE-HISTORY.md "
  shift
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    case "$allow" in *" $rel "*) continue ;; esac
    case "$rel" in packs/*) continue ;; esac
    [ -f "$root/$rel" ] && list+=("$rel")
  done <<C1_ROWS_EOF
$(grep -v '^#' "$root/process/KIT-MANIFEST" | awk '{print $2}')
C1_ROWS_EOF
  for n in "$@"; do
    # The module's own path, not a longer name that starts with it or a directory that ends in `modules`.
    en="$(printf '%s' "$n" | sed 's/[][\.*^$/]/\\&/g')"
    ( cd "$root" && grep -l -I -E -e "(^|[^A-Za-z0-9_-])modules/$en([^A-Za-z0-9_-]|\$)" "${list[@]}" 2>/dev/null | while IFS= read -r f; do case "$f" in modules/"$n"/*) ;; *) printf '%s\n' "$f" ;; esac; done ) || true
    grep -F -e "]($n/" "$root/modules/README.md" >/dev/null 2>&1 && printf 'modules/README.md\n'
  done
  return 0
}
case_core_names_no_packed_module() {
  cf_reset
  local L="no file the manifest lists, but the catalogue, the manifest and the release notes and history, spells the path of a module the kit ships packed, and the modules index links to none of them"
  local kp="$REAL_SCRIPTS/lib/kitpack.sh" man="$REAL_REPO_ROOT/process/KIT-MANIFEST" pack n names=() t got members
  [ -f "$kp" ] && [ -f "$man" ] || { cf "scripts/lib/kitpack.sh or process/KIT-MANIFEST is absent: there is nothing to read the packs or the files from"; finish "$L"; return; }
  t="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$t"
  # THE CONTROL: a tree whose manifest lists a file that names the packed module, one that does not, and an index that links to it.
  mkdir -p "$t/c/process" "$t/c/docs" "$t/c/modules"
  printf 'aa  docs/names.md  KIT  -\naa  docs/clean.md  KIT  -\naa  docs/near.md  KIT  -\naa  modules/README.md  KIT  -\naa  process/MODULES.md  KIT  -\n' > "$t/c/process/KIT-MANIFEST"
  printf 'see modules/pk/README.md\n' > "$t/c/docs/names.md"; printf 'nothing\n' > "$t/c/docs/clean.md"
  printf 'see modules/pk-other/x and submodules/pk/y and modules/pkx\n' > "$t/c/docs/near.md"
  printf '| [`pk`](pk/README.md) | x |\n' > "$t/c/modules/README.md"; printf 'modules/pk is described here\n' > "$t/c/process/MODULES.md"
  got="$(_manifest_files_naming_a_module "$t/c" pk | sort | tr '\n' ' ')"
  [ "$got" = "docs/names.md modules/README.md " ] || cf "(instrument) the scan read its planted control as [$got], want [docs/names.md modules/README.md ] (a file naming only modules/pk-other, submodules/pk or modules/pkx is not one); the verdict below is untrustworthy"
  rm -rf "$t"
  for pack in "$REAL_REPO_ROOT"/packs/*.kitpack; do
    [ -f "$pack" ] || continue
    n="${pack##*/}"; n="${n%.*}"
    members="$(sh "$kp" ls "$pack" 2>/dev/null </dev/null)" || { cf "the pack $n cannot be read: ./scripts/pack.sh verify $n says why"; continue; }
    if grep -q "^[0-7]* modules/$n/module.manifest\$" <<< "$members"; then names+=("$n"); fi
  done
  if [ "${#names[@]}" -eq 0 ]; then skp_lived "$L" "no module pack is held in this tree: scripts/pack.sh list names none"; return; fi
  got="$(_manifest_files_naming_a_module "$REAL_REPO_ROOT" "${names[@]}" | sort -u | tr '\n' ' ')"
  [ -z "$got" ] || cf "a file outside the catalogue names a module the kit ships packed: $got"
  finish "$L"
}

# =============================================================================
# CASE — A CENSUS THAT WALKS THE SHIPPED PATHS SEES THE FILES A PACK HOLDS ONCE THEY ARE ON DISK.
# The manifest lists a pack, never its members, so a walk over its rows alone shrinks by every program a module pack holds. The
# shared reader (_shipped_paths) adds each member that is on disk; the interpreter-floor census reads it. The control is a
# module pack with a script that calls an interpreter the floor does not name, unpacked: the reader lists it, and the census's
# own detector finds the call there. With the pack read taken away, or the pack not unpacked, the script is not listed.
# check-board.sh arm [v] reads scripts/, and the builder refuses a module pack that holds a path outside modules/<name>/
# (scripts/test-build-packs.sh holds that refusal), so the arm has no module member to miss.
# =============================================================================
case_manifest_walking_checks_see_pack_members() {
  cf_reset
  local L="the shipped paths a census walks include a file a pack holds once it is on disk, so a planted call past the floor in a module pack's script is found as in a loose one, and none is listed while the pack is unpacked nowhere"
  local kp="$REAL_SCRIPTS/lib/kitpack.sh" t got w i1='py''thon3' pack n nm=0 want members
  [ -f "$kp" ] || { cf "scripts/lib/kitpack.sh is absent: there is no reader to drive"; finish "$L"; return; }
  t="$(mktemp -d)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$t"
  mkdir -p "$t/r/process" "$t/r/scripts/lib" "$t/r/packs" "$t/src/modules/pk/hooks"
  cp "$kp" "$t/r/scripts/lib/kitpack.sh"
  printf 'name: pk\n' > "$t/src/modules/pk/module.manifest"
  printf '#!/bin/sh\n%s -c "print(1)"\n' "$i1" > "$t/src/modules/pk/hooks/x.sh"
  sh "$kp" build "$t/src" "$t/r/packs/pk.kitpack" pk 1700000000 >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the control pack was not built"
  printf 'aa  packs/pk.kitpack  KIT  -\nbb  scripts/lib/kitpack.sh  KIT  -\n' > "$t/r/process/KIT-MANIFEST"
  got="$(_shipped_paths "$t/r" | sort | tr '\n' ' ')"
  [ "$got" = "packs/pk.kitpack scripts/lib/kitpack.sh " ] || cf "(a) with the pack unpacked nowhere the paths are [$got], want the manifest's two rows alone"
  sh "$kp" unpack "$t/src/../r/packs/pk.kitpack" "$t/r" >/dev/null 2>&1 || _fixture_die "${FUNCNAME[0]}: the control pack was not unpacked"
  got="$(_shipped_paths "$t/r" | sort | tr '\n' ' ')"
  want="modules/pk/hooks/x.sh modules/pk/module.manifest packs/pk.kitpack scripts/lib/kitpack.sh "
  [ "$got" = "$want" ] || cf "(b) with the pack unpacked the paths are [$got], want [$want]"
  [ -n "$(_floor_hits "$i1" "$t/r" "$t/r/modules/pk/hooks/x.sh")" ] || cf "(c) the census's detector does not find the planted call in the member"
  got="$(grep -v '^#' "$t/r/process/KIT-MANIFEST" | awk '{print $2}' | sort | tr '\n' ' ')"
  case "$got" in *modules/pk/hooks/x.sh*) cf "(d) the manifest alone lists the member, so the ablation below proves nothing" ;; esac
  # THE TREE: each shell program a module pack holds, on disk, is among the paths.
  for pack in "$REAL_REPO_ROOT"/packs/*.kitpack; do
    [ -f "$pack" ] || continue
    n="${pack##*/}"; n="${n%.*}"
    members="$(sh "$kp" ls "$pack" 2>/dev/null </dev/null)" || { cf "(e) the pack $n cannot be read: ./scripts/pack.sh verify $n says why"; continue; }
    grep -q "^[0-7]* modules/$n/module.manifest\$" <<< "$members" || continue
    nm=$(( nm + 1 ))
    want="$(sed 's/^[0-7]* //' <<< "$members" | while IFS= read -r w; do [ -f "$REAL_REPO_ROOT/$w" ] && printf '%s\n' "$w"; done | sort)"
    got="$(_shipped_paths "$REAL_REPO_ROOT" | sort | comm -12 - <(printf '%s\n' "$want"))"
    [ "$got" = "$want" ] || cf "(e) the shipped paths lack a file of the module pack $n that is on disk: $(comm -13 <(printf '%s\n' "$got") <(printf '%s\n' "$want") | head -3 | tr '\n' ' ')"
  done
  rm -rf "$t"
  finish "$L"
}

# =============================================================================
# CASE — EVERY SKILL A ROLE DOC NAMES IS REACHED BY A PLAIN PATH.
#
# An agent with no skill support can still follow a skill: it opens the file and does what it says. It can only
# do that when the role doc gives the file, so each role doc that names a skill holds a path to its SKILL.md at
# least once, and no path stops at the folder or leads nowhere.
#   S1  a skill is named in a file that holds no path to its SKILL.md
#   S2  a path into skills/<name>/ names no file: the folder alone, or a skill or file that is not there
# A NAME counts when it stands in backticks or brackets or behind a slash (`x`, [x], /x), and for a name with a
# hyphen also as a bare word. `start`, `orchestrate` and `brainstorming` are ordinary words too, so they are not read bare.
# A module's role docs are read where the module stores them, against the core's skills and its own. Of a card template the paths are read (S2).
# N/A once day one has begun: the project's role docs are its own from then on.
# =============================================================================
# _skp_check <root> — findings, one line each; then `READ <files> <mentions>`.
_skp_check() {
  local root="$1" f d m names n files=0 seen=0 p t
  for f in "$root"/.claude/roles/*.md "$root"/.claude/roles/*/*.md "$root"/modules/*/_claude/roles/*.md "$root"/.claude/templates/*.md; do
    [ -f "$f" ] || continue
    files=$((files + 1)); m=""
    case "$f" in "$root"/modules/*) m="${f%/_claude/roles/*}/_claude" ;; esac
    names="$(for d in "$root"/.claude/skills/*/SKILL.md ${m:+"$m"/skills/*/SKILL.md}; do
      [ -f "$d" ] || continue; d="${d%/SKILL.md}"; printf '%s\n' "${d##*/}"; done)"
    case "$f" in "$root"/.claude/templates/*) names="" ;; esac   # a template also names a skill as the source of a section: its paths alone are read
    while IFS= read -r n; do
      [ -n "$n" ] || continue
      SKN="$n" awk '
        BEGIN { n = ENVIRON["SKN"]; hy = index(n, "-") }
        { t = " " $0 " "
          while ((i = index(t, n)) > 0) {
            a = substr(t, i - 1, 1); b = substr(t, i + length(n), 1)
            if (b !~ /[A-Za-z0-9_-]/ && a !~ /[A-Za-z0-9_-]/ && (hy || (a ~ /[`\[]/ && b ~ /[`\]]/) || (a == "/" && b != "/" && b != "."))) hit = 1
            t = " " substr(t, i + length(n)) } }
        END { exit !hit }' "$f" || continue
      seen=$((seen + 1))
      grep -qF "skills/$n/SKILL.md" "$f" || printf 'S1 %s names the skill %s and gives no path to its SKILL.md\n' "${f#"$root"/}" "$n"
    done <<SKP_NAMES_EOF
$names
SKP_NAMES_EOF
    while IFS= read -r t; do
      [ -n "$t" ] || continue
      p="${t#*skills/}"
      { [ -f "$root/.claude/skills/$p" ] || { [ -n "$m" ] && [ -f "$m/skills/$p" ]; }; } \
        || { printf 'S2 %s holds the path %s, which names no file\n' "${f#"$root"/}" "$t"; continue; }
      # A climbing path is a link: from the folder the file sits in, it has to arrive at .claude/skills/; from progress/<state>/ for a
      # template, whose links are the card's.
      case "$t" in
        ../*) d=.claude/roles; case "$f" in "$root"/.claude/roles/*/*) d="$d/x" ;; "$root"/.claude/templates/*) d=card ;; esac
              case "$d:${t%%skills/*}" in .claude/roles:../|.claude/roles/x:../../|card:../../.claude/) ;;
                *) printf 'S2 %s holds the link %s, which climbs to the wrong folder\n' "${f#"$root"/}" "$t" ;; esac ;;
      esac
    done <<SKP_PATHS_EOF
$(awk '{ t = $0; while (match(t, /[A-Za-z0-9_.\/-]*skills\/[a-z0-9-]+\/[A-Za-z0-9_.\/-]*/)) { print substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH) } }' "$f" | awk '!seen[$0]++')
SKP_PATHS_EOF
  done
  printf 'READ %s %s\n' "$files" "$seen"
}

case_every_skill_a_role_doc_names_has_a_path_to_its_file() {
  cf_reset
  local L="every skill a role doc names is given by a path to its SKILL.md, and every such path in a role doc or a card template resolves" out fx f want
  if _rd_started "$REAL_REPO_ROOT"; then
    skp_lived "$L" "day one has begun here (kit-init stamped scripts/config.sh, or AGENTS.md is no longer the stub), so the role docs are this project's own"
    return
  fi
  out="$(_skp_check "$REAL_REPO_ROOT")"
  printf '%s\n' "$out" | awk '$1 == "READ" && $2 > 0 && $3 > 0 { ok = 1 } END { exit !ok }' \
    || cf "(instrument) the check read no role doc, or found no skill named in one"
  printf '%s\n' "$out" | grep '^S' >/dev/null && cf "$(printf '%s\n' "$out" | awk '/^S/ { printf "%s%s", sep, $0; sep = "; " }')"

  # Each fixture plants one fault in a copy of the role docs and must draw its own finding, and only the first none.
  fx="$(mktemp -d)"; _scratch_register "$fx"
  while IFS='|' read -r f want; do
    rm -rf "$fx/t"; mkdir -p "$fx/t/.claude/templates" "$fx/t/.claude/roles/on-demand" "$fx/t/.claude/skills/write-spec" "$fx/t/.claude/skills/start"
    printf 'x\n' > "$fx/t/.claude/skills/write-spec/SKILL.md"; printf 'x\n' > "$fx/t/.claude/skills/start/SKILL.md"
    printf 'To start, use [write-spec](../skills/write-spec/SKILL.md).\n' > "$fx/t/.claude/roles/a.md"
    case "$f" in
      clean)  : ;;
      name)   printf 'Use `write-spec`.\n' > "$fx/t/.claude/roles/a.md" ;;
      bare)   printf 'Use the skills (write-spec) here.\n' > "$fx/t/.claude/roles/a.md" ;;
      slash)  printf 'Type `/start`.\n' >> "$fx/t/.claude/roles/a.md" ;;
      folder) printf 'Use [write-spec](../skills/write-spec/).\n' >> "$fx/t/.claude/roles/a.md" ;;
      gone)   printf 'Use [x](../skills/no-such-skill/SKILL.md).\n' >> "$fx/t/.claude/roles/a.md" ;;
      climb)  printf 'Use [write-spec](../skills/write-spec/SKILL.md).\n' > "$fx/t/.claude/roles/on-demand/b.md" ;;
      card)   printf -- '- Plan (from [write-spec](../../.claude/skills/write-spec/SKILL.md))\n' > "$fx/t/.claude/templates/c.md" ;;
      cardfolder) printf -- '- Plan (from [write-spec](../../.claude/skills/write-spec/))\n' > "$fx/t/.claude/templates/c.md" ;;
      cardclimb) printf -- '- Plan (from [write-spec](../skills/write-spec/SKILL.md))\n' > "$fx/t/.claude/templates/c.md" ;;
    esac
    out="$(_skp_check "$fx/t" | awk '/^S/')"
    if [ -z "$want" ]; then [ -z "$out" ] || cf "fixture $f: a sound file drew: $out"
    else case "$out" in *"$want"*) ;; *) cf "fixture $f: wanted a finding holding '$want', got: ${out:-nothing}" ;; esac; fi
  done <<'SKP_FIXTURES_EOF'
clean|
name|S1 .claude/roles/a.md names the skill write-spec
bare|S1 .claude/roles/a.md names the skill write-spec
slash|S1 .claude/roles/a.md names the skill start
folder|S2 .claude/roles/a.md holds the path ../skills/write-spec/,
gone|S2 .claude/roles/a.md holds the path ../skills/no-such-skill/SKILL.md
climb|S2 .claude/roles/on-demand/b.md holds the link ../skills/write-spec/SKILL.md, which climbs
card|
cardfolder|S2 .claude/templates/c.md holds the path ../../.claude/skills/write-spec/,
cardclimb|S2 .claude/templates/c.md holds the link ../skills/write-spec/SKILL.md, which climbs
SKP_FIXTURES_EOF
  finish "$L"
}
