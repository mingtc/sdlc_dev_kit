# KIT-CLASS: MIXED — self-test harness, release cases. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/release.sh — sourced by scripts/test/run.sh, never run on its own.
# release.sh and the consumer updater, with the rel_* / run_release fixtures and has_release,
# which other families call.
# =============================================================================

# =============================================================================
# THE RELEASE FAMILY — driven through release.sh's DECLARED SEAMS.
#
# The frame ships with a config block to fill, so each case fills it in inside the sandbox
# (two version files, quoted and bare; two release documents; optionally the publish
# config) and walks the real entry point. The cases are end to end because gates proven
# one at a time can still leave the full cut path unsatisfiable.
# =============================================================================
has_release() { [ -f "$REAL_SCRIPTS/release.sh" ]; }

# Insert a record after a config-array's opening line in the sandbox's release.sh. Both
# helpers assert (fixtures.sh's EVERY MUTATION ASSERTS): an anchor that misses would leave
# a case declaring nothing and passing.
rel_insert() {  # <array-name> <record-line>
  local rel="$SB_WORK/scripts/release.sh"
  grep -qE "^$1=\($" "$rel" \
    || _fixture_die "rel_insert: no '^$1=(' line in the sandbox's release.sh — the record '$2' was NOT inserted, so this case declares no $1."
  perl -i -pe 'BEGIN{$a=shift; $r=shift} $_ .= "  $r\n" if /^\Q$a\E=\($/' \
    "$1" "$2" "$rel"
  grep -qxF "  $2" "$rel" \
    || _fixture_die "rel_insert: '$2' is not in the sandbox's release.sh after the insert into $1."
}
rel_set() {     # <line-regex> <replacement-line>
  local rel="$SB_WORK/scripts/release.sh"
  grep -qE "^$(printf '%s' "$1" | sed 's/[][\.*^$(){}?+|/]/\\&/g')" "$rel" \
    || _fixture_die "rel_set: no line beginning '$1' in the sandbox's release.sh — it was NOT set to '$2', so this case runs against the shipped value."
  perl -i -pe 'BEGIN{$m=shift; $r=shift} s/^\Q$m\E.*$/$r/' "$1" "$2" "$rel"
  grep -qxF "$2" "$rel" \
    || _fixture_die "rel_set: the sandbox's release.sh does not carry '$2' after the set."
}

# Plant a mid-run kill immediately BEFORE the pushes, so what dies is a LEGITIMATE
# cut that has already made its local acts. ASSERTS, like rel_insert/rel_set above:
# an un-planted kill leaves the case testing a healthy run and reporting PASS.
rel_plant_midrun_kill() {
  local rel="$SB_WORK/scripts/release.sh"
  grep -qE '^echo ".*pushing commit \+ tag' "$rel" \
    || _fixture_die "rel_plant_midrun_kill: no push-announcement line in the sandbox's release.sh — the kill was NOT planted, so this case would test a healthy run."
  perl -i -pe 's|^(echo ".*pushing commit \+ tag)|exit 143  # planted mid-run kill\n$1|' "$rel"
  grep -q 'planted mid-run kill' "$rel" \
    || _fixture_die "rel_plant_midrun_kill: the sandbox's release.sh does not carry the planted kill after the edit."
}

# Seed the version-bearing files + both release documents. <doc1_target|none> [doc2_target|none]
# The pre-release version, read by the seeder and by the assertions, so both have one source.
SB_REL_PRE_VERSION="1.0.0"

seed_release_files() {
  local target="$1" notes_target="${2:-$1}"
  printf '%s\n' "$SB_REL_PRE_VERSION" > "$SB_WORK/VERSION"
  cat > "$SB_WORK/pkg.conf" <<'EOF'
[package]
name = "sandbox"
version = "PRE"
EOF
  perl -i -pe 'BEGIN{$v=shift} s/^version = "PRE"$/version = "$v"/' "$SB_REL_PRE_VERSION" "$SB_WORK/pkg.conf"
  grep -qF "version = \"$SB_REL_PRE_VERSION\"" "$SB_WORK/pkg.conf" \
    || _fixture_die "seed_release_files: pkg.conf does not carry the pre-release version — every 'was not mutated' assertion downstream would be about the wrong string."
  rel_insert VERSION_FILES '"VERSION||"'
  rel_insert VERSION_FILES '"pkg.conf|version = |\""'
  rel_insert RELEASE_DOCS  '"CHANGELOG.md|the internal engineering log"'
  rel_insert RELEASE_DOCS  '"NOTES.md|the consumer-facing filtered notes"'
  seed_release_doc "$SB_WORK/CHANGELOG.md" "Changelog" "$target"
  seed_release_doc "$SB_WORK/NOTES.md"     "Release notes" "$notes_target"
}
seed_release_doc() {  # <path> <title> <target|none> [body-date]
  local path="$1" title="$2" target="$3" body_date="${4:-2026-07-24}"
  {
    echo "# $title"
    echo
    if [ "$target" != "none" ]; then
      echo "## [$target] — 2026-07-24"
      echo "seeded section, measured $body_date"
      echo
    fi
    echo "## [1.0.0] — 2026-07-23"
    echo "seed"
  } > "$path"
}
# The LAST "release.sh: …" refusal line from a captured run — the message whose
# wording the two document arms must NOT share.
release_refusal_line() { printf '%s\n' "$1" | grep '^release\.sh:' | tail -1; }

# THE STUB'S VERDICT LINE IS DERIVED FROM THE REAL PRODUCER, NOT RE-TYPED. check-board.sh is
# what the stub stands in for, not the subject (release.sh's gate (d) is), so reading its
# wording keeps the stand-in faithful without making an assertion circular. The needle is
# the substring release.sh greps, so a rewording that drops it kills the fixture at
# construction, naming the file.
_board_verdict() {   # <clean|drift> — the real producer's verdict line, verbatim
  local needle
  case "$1" in
    clean) needle='board-drift: clean' ;;
    *)     needle='board-drift: findings above' ;;
  esac
  # awk, not `sed | head`: a reader that exits early reports the producer's death under
  # pipefail (run.sh's PIPEFAIL RULE).
  awk -v n="$needle" '
    !seen && index($0, "echo \"── " n) {
      line = $0
      sub(/^[[:space:]]*echo "/, "", line)
      sub(/"[[:space:]]*$/, "", line)
      print line; seen = 1
    }
  ' "$REAL_REPO_ROOT/scripts/check-board.sh"
}

write_board_stub() {  # <path> clean|drift
  local verdict; verdict="$(_board_verdict "$2")"
  # ASSERT THE EXTRACTOR: an empty derivation writes a stub that prints nothing, and every
  # release case would then redden for the wrong reason.
  if [ -z "$verdict" ]; then
    echo "FIXTURE BROKEN: could not derive the '$2' verdict line from $REAL_REPO_ROOT/scripts/check-board.sh." >&2
    echo "                The stub would print nothing and every release case would redden for the wrong reason." >&2
    exit 1
  fi
  { printf '#!/usr/bin/env bash\n'; printf 'echo "%s"\n' "$verdict"; } > "$1"
  chmod +x "$1"
}

# Assert release.sh mutated NOTHING: the version files still hold the pre-release version
# locally and on the remote, and there is no tag at the cut version. The cut version is an
# argument, so the tag arm looks for the tag this cut would create.
# assert_release_unmutated <cut-version>
assert_release_unmutated() {  # <cut-version>
  local cut="${1:?assert_release_unmutated: the cut version is required — without it the tag arm looks for a tag nobody would have created and passes}"
  grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "VERSION was mutated despite an aborted preflight"
  grep -qF "version = \"$SB_REL_PRE_VERSION\"" "$SB_WORK/pkg.conf" || cf "pkg.conf was mutated despite an aborted preflight"
  git -C "$SB_WORK" rev-parse -q --verify "refs/tags/v$cut" >/dev/null 2>&1 \
    && cf "tag v$cut was created despite an aborted preflight"
  origin_file_contains "VERSION" "$SB_REL_PRE_VERSION" || cf "a version bump reached the remote despite an aborted preflight"
}
run_release() {  # <version> [extra args…]
  ( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
      RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
      "$SB_WORK/scripts/release.sh" "$@" 2>&1 )
}

# =============================================================================
# CASE — THE PUBLICATION REMOTE HAS ONE SHARED NAME AND ONE NARROW OVERRIDE.
#
# release.sh reads ${RELEASE_REMOTE:-${KWT_REMOTE:-origin}}: narrow beats shared, shared
# beats the default, and neither name stops being read. Every assertion reads where the
# annotated tag landed, never a printed remote name.
# =============================================================================
case_release_honours_the_one_remote_name() {
  cf_reset
  if ! has_release; then skp "release.sh honours the shared publication remote" "scripts/release.sh absent"; return; fi
  local out rc fork

  _fork_sandbox() {
    make_sandbox; seed_release_files 1.1.0; publish_sandbox
    write_board_stub "$SB_TMP/board-clean.sh" clean
    fork="$SB_TMP/fork.git"
    git init --bare -q "$fork"
    git -C "$fork" symbolic-ref HEAD "refs/heads/$SB_TRUNK"
    git -C "$SB_WORK" remote add upstream "$fork" >/dev/null 2>&1
    git -C "$SB_WORK" push -q upstream "$SB_TRUNK" >/dev/null 2>&1
    git -C "$SB_WORK" remote set-head upstream "$SB_TRUNK" >/dev/null 2>&1
    # THE TWO REMOTES MUST BE DIFFERENT REPOSITORIES, or every leg below passes without
    # measuring anything at all.
    [ "$fork" != "$SB_ORIGIN" ] \
      || _fixture_die "case_release_honours_the_one_remote_name: the fork and origin are the same path."
    [ -n "$(git -C "$SB_WORK" ls-remote --heads "$fork" "$SB_TRUNK" 2>/dev/null)" ] \
      || _fixture_die "case_release_honours_the_one_remote_name: the fork carries no trunk, so a push there cannot be distinguished from a push nowhere."
    [ -z "$(git -C "$SB_WORK" ls-remote --tags "$fork" v1.1.0 2>/dev/null)" ] \
      || _fixture_die "case_release_honours_the_one_remote_name: the fork already carries v1.1.0 before any cut."
  }

  # --- (a) KWT_REMOTE alone retargets the release --------------------------
  _fork_sandbox
  rc=0
  out="$( cd "$SB_WORK" && KWT_REMOTE=upstream RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the cut failed with KWT_REMOTE=upstream (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags "$fork" v1.1.0 2>/dev/null)" ] \
    || cf "(a) the tag did NOT reach the fork — release.sh ignored KWT_REMOTE, so a fork's board and its releases go to different places"
  [ -z "$(git -C "$SB_WORK" ls-remote --tags "$SB_ORIGIN" v1.1.0 2>/dev/null)" ] \
    && : || cf "(a) the tag ALSO reached origin — the release was published to a remote the project did not name"
  teardown

  # --- (b) RELEASE_REMOTE still overrides, narrow beats shared -------------
  _fork_sandbox
  rc=0
  out="$( cd "$SB_WORK" && KWT_REMOTE=upstream RELEASE_REMOTE=origin RELEASE_TEST_ALLOW_STUB=1 \
            RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the cut failed with RELEASE_REMOTE=origin overriding KWT_REMOTE (rc=$rc): $(printf '%s' "$out" | tr '\n' '|')"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags "$SB_ORIGIN" v1.1.0 2>/dev/null)" ] \
    || cf "(b) RELEASE_REMOTE did not win over KWT_REMOTE — the narrow override stopped being read, which silently ignores an adopter's existing setting"
  [ -z "$(git -C "$SB_WORK" ls-remote --tags "$fork" v1.1.0 2>/dev/null)" ] \
    && : || cf "(b) the tag also reached the fork — the override did not scope the push"
  teardown

  unset -f _fork_sandbox
  finish "release.sh honours the shared publication remote: KWT_REMOTE alone retargets the release push and tag to a fork (and not to origin), and RELEASE_REMOTE still overrides it for the release only — asserted on where the annotated tag physically landed"
}

# =============================================================================
# CASE — GATE (c) TEACHES THE SHAPE THAT ACTUALLY RUNS.
#
# Gate (c) word-splits a record and does not `eval` it, so an inline `sh -c '…'` is torn
# apart: only a command and its arguments work, which means a wrapper script. A gate has
# three outcomes (passed, failed, could not run), and the wrapper is where the third is
# said. Both legs assert an effect: the skip reaches the operator, and the untaught shape
# fails.
# =============================================================================
case_release_gate_c_skip_shape() {
  cf_reset
  if ! has_release; then skp "release.sh gate (c): the taught wrapper shape" "scripts/release.sh absent"; return; fi
  local out rc=0

  # --- (i) THE TAUGHT SHAPE: a wrapper script that self-skips loudly and exits 0. ---
  make_sandbox; seed_release_files 1.1.0
  printf '#!/usr/bin/env bash\nif [ -z "${CANARY_TOKEN:-}" ]; then\n  echo "SKIP: live read-canary — CANARY_TOKEN unset; the canary did not run."\n  exit 0\nfi\nexit 0\n' \
    > "$SB_WORK/canary"; chmod +x "$SB_WORK/canary"
  rel_insert PREFLIGHT_GATES '"live read-canary|./canary"'
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean

  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(skip) a self-skipping gate ABORTED the cut (rc=$rc) — the third state must not read as a failure: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep 'SKIP: live read-canary' >/dev/null \
    || cf "(skip) the gate's third state never reached the operator — a canary that could not run passed SILENTLY, which is the false green this example exists to teach against: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"

  printf '%s\n' "$out" | grep -F 'Not checked here' | grep -F 'process/hygiene-checklist.md' >/dev/null \
    || cf "(sweep) the preflight does not say that the pre-cut sweep is unchecked and where it is described"

  # INSTRUMENT: the needle must DISCRIMINATE. If it also matches a run where the canary
  # DID run, leg (i) proves nothing.
  rc=0
  out="$( cd "$SB_WORK" && CANARY_TOKEN=x RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(ran) the canary with its credential PRESENT aborted the cut (rc=$rc)"
  printf '%s\n' "$out" | grep 'SKIP: live read-canary' >/dev/null \
    && cf "(instrument) the SKIP needle matched a run where the canary DID run — leg (i) is not measuring the skip"
  teardown

  # --- (ii) WHY THE EXAMPLE MUST BE A SCRIPT: gate (c) word-splits, it does not eval. --
  make_sandbox; seed_release_files 1.1.0
  # THE RECORD'S QUOTING IS WHAT IS BEING TESTED: `sh -c 'exit 1'` word-splits into [sh]
  # [-c] ['exit] [1'], so the gate fails because the quotes did not survive. It references
  # no variable: release.sh runs `set -u`, and an unset one would abort before gate (c).
  rel_insert PREFLIGHT_GATES "\"inline canary|sh -c 'exit 1'\""
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  [ "$rc" -ne 0 ] \
    || cf "(inline) an inline-shell gate record RAN — gate (c) is eval-ing its records, so the worked example may no longer need to teach the script shape, and this case's premise is gone"
  printf '%s\n' "$out" | grep 'inline canary' >/dev/null \
    || cf "(inline) the refusal does not name the gate that failed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  assert_release_unmutated 1.1.0
  teardown

  finish "release.sh gate (c): a wrapper-script gate self-skips LOUDLY without aborting the cut (needle proven discriminating), and an inline-shell record does NOT run — which is why the worked example teaches a script"
}

# =============================================================================
# CASE — GATES (e) AND (f) SEE THE STATE THE DOCUMENTED WORKFLOW ACTUALLY PRODUCES.
#
# Gate (e): a `## [X.Y.Z]` heading over a placeholder is an empty section, and refuses.
# Gate (f): a heading with no date refuses, because nothing in the kit writes that date,
# so a dateless heading is the state the workflow produces. Both legs assert the cut is
# unmutated.
# =============================================================================
case_release_notes_section_is_more_than_a_heading() {
  cf_reset
  if ! has_release; then skp "release.sh gates (e)/(f): the section, not just its heading" "scripts/release.sh absent"; return; fi
  local out rc

  # --- (i) A HEADING OVER A PLACEHOLDER — gate (e). --------------------------
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  # The kit's own blanks convention is <angle brackets>, so the placeholder is
  # recognised BY SHAPE rather than by a word list somebody has to keep current.
  printf '# Release notes\n\n## [1.1.0] — 2026-07-24\n\n<what changed, for the consumer>\n\n## [1.0.0] — 2026-07-23\nseed\n' > "$SB_WORK/NOTES.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] a heading with nothing under it" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(e) a release cut with a notes section holding only a placeholder"
  printf '%s\n' "$out" | grep 'EMPTY' >/dev/null \
    || cf "(e) the refusal does not say the section is empty: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep 'NOTES.md' >/dev/null \
    || cf "(e) the refusal does not name WHICH document is empty: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  assert_release_unmutated 1.1.0

  # INSTRUMENT / ABLATION: the same cut with real content must SUCCEED, or the refusal
  # above is satisfiable by a release.sh broken for any unrelated reason.
  printf '# Release notes\n\n## [1.1.0] — 2026-07-24\nsomething a consumer can read\n\n## [1.0.0] — 2026-07-23\nseed\n' > "$SB_WORK/NOTES.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] write the notes" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(e) ABLATION FAILED — the cut still refused once the section had real content, so the refusal above was not about emptiness: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  teardown

  # --- (ii) A HEADING WITH NO DATE — gate (f), the state the workflow produces.
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  printf '# Release notes\n\n## [1.1.0]\nreal content, measured 2026-07-24\n\n## [1.0.0] — 2026-07-23\nseed\n' > "$SB_WORK/NOTES.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] a dateless heading" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -ne 0 ] || cf "(f) a release cut from a section whose heading carries NO DATE — the state the documented workflow produces, since nothing in the kit writes that date"
  printf '%s\n' "$out" | grep 'NO DATE' >/dev/null \
    || cf "(f) the refusal does not say the date is missing: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep 'nothing in the kit writes that date for you' >/dev/null \
    || cf "(f) the refusal does not tell the cutter that no tool will write it — without that they look for the tool that failed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  assert_release_unmutated 1.1.0

  # INSTRUMENT: add the date and the SAME cut must succeed.
  printf '# Release notes\n\n## [1.1.0] — 2026-07-25\nreal content, measured 2026-07-24\n\n## [1.0.0] — 2026-07-23\nseed\n' > "$SB_WORK/NOTES.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] date it" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(f) ABLATION FAILED — the cut still refused once the heading carried a date: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  teardown

  finish "release.sh gates (e)/(f): a heading over a placeholder is refused naming the document, a heading with NO DATE is refused and says no tool will write it, and both cuts succeed once the section is real (ablation-proven both ways)"
}

# =============================================================================
# CASE — GATE (a) SEES A STALE CHECKOUT.
#
# A clean trunk BEHIND the remote must refuse, and its local checks alone cannot see that.
#
# THE TRACKING REF IS DELIBERATELY REWOUND before the behind leg. `git fetch <URL> <branch>`
# returns 0 without updating refs/remotes/<remote>/<branch>, so a comparison against the
# tracking ref passes a behind checkout whenever the remote is a URL. The rewind makes the
# fetch load-bearing.
#
# THE OFFLINE HALF: the sandbox origin is a local bare path, offline in the network sense
# and fetchable. Leg (v) proves the refusal does not fire there; leg (iv) proves the
# declared escape works when the remote cannot be reached. Leg (iv) is --dry-run because a
# full cut against a dead remote fails at the push regardless of this gate.
# =============================================================================
case_release_behind_the_remote() {
  cf_reset
  if ! has_release; then skp "release.sh gate (a): HEAD vs the remote tip" "scripts/release.sh absent"; return; fi
  local out rc

  # --- (control) the premise exists, AND a non-fetching reader cannot see it ---
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  echo "landed after this checkout" > "$SB_WORK/LATER.txt"
  git -C "$SB_WORK" add LATER.txt >/dev/null 2>&1
  sbcommit -qm "[Dev] a commit that lands after the cutter's last pull" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" reset -q --hard HEAD~1
  git -C "$SB_WORK" update-ref "refs/remotes/origin/$SB_TRUNK" "$(git -C "$SB_WORK" rev-parse HEAD)"

  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] \
    || cf "(control) the tree is dirty — gate (a)'s SECOND check would refuse and this case would prove nothing"
  [ "$(git -C "$SB_WORK" symbolic-ref --short HEAD)" = "$SB_TRUNK" ] \
    || cf "(control) not on the trunk — gate (a)'s FIRST check would refuse first"
  [ "$(git -C "$SB_WORK" rev-list --count "HEAD..refs/remotes/origin/$SB_TRUNK" 2>/dev/null)" = "0" ] \
    || cf "(control) the tracking ref was NOT rewound — a non-fetching implementation would already see the gap, so this case cannot tell a real fetch from a stale read"
  [ "$(git -C "$SB_WORK" ls-remote origin "refs/heads/$SB_TRUNK" | awk '{print $1}')" \
      != "$(git -C "$SB_WORK" rev-parse HEAD)" ] \
    || cf "(control) the remote is NOT actually ahead — the premise does not exist"

  # --- (i) it refuses, names the DIRECTION and the way past, mutates nothing ---
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(i) a cut from a BEHIND checkout was allowed (rc=0)"
  printf '%s\n' "$out" | grep 'BEHIND' >/dev/null \
    || cf "(i) the refusal does not name the direction: $out"
  printf '%s\n' "$out" | grep -- 'git pull --ff-only' >/dev/null \
    || cf "(i) the refusal does not name the way past: $out"
  assert_release_unmutated 1.1.0

  # --- (ii) ABLATION: catch up and the SAME cut succeeds, naming the FULL tree -
  git -C "$SB_WORK" fetch -q origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" merge -q --ff-only FETCH_HEAD >/dev/null 2>&1
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(ii) ABLATION FAILED — still refused after catching up, so half (i) proves nothing: $out"
  git -C "$SB_WORK" cat-file -e "v1.1.0:LATER.txt" 2>/dev/null \
    || cf "(ii) the tag does not contain the commit that landed after the checkout — the gate refused for the wrong reason"
  teardown

  # --- (iii) A FAILED FETCH REFUSES, as a fact about the remote ----------------
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  git -C "$SB_WORK" remote set-url origin "$SB_TMP/gone.git" >/dev/null 2>&1
  git -C "$SB_WORK" fetch origin "$SB_TRUNK" >/dev/null 2>&1 \
    && cf "(control/iii) the broken remote is still fetchable — the failed-fetch leg measures nothing"
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(iii) a failed fetch did not refuse — the arm degrades silently, which is the class it exists to close"
  printf '%s\n' "$out" | grep -- '--no-fetch' >/dev/null \
    || cf "(iii) the refusal does not name the declared-offline escape: $out"
  printf '%s\n' "$out" | grep 'NOT ABOUT YOUR TREE' >/dev/null \
    || cf "(iii) the refusal does not attribute itself to the remote rather than the tree: $out"
  assert_release_unmutated 1.1.0

  # --- (iv) --no-fetch DECLARES the skip: gates green, and it SAYS SO ----------
  out="$(run_release 1.1.0 --no-fetch --dry-run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(iv) --no-fetch did not survive an unreachable remote (rc=$rc): $out"
  printf '%s\n' "$out" | grep 'NOT CONSULTED' >/dev/null \
    || cf "(iv) --no-fetch is SILENT — an undeclared skip is indistinguishable from a gate that ran: $out"
  assert_release_unmutated 1.1.0
  teardown

  # --- (v) THE LEGITIMATE OFFLINE CUT: a LOCAL BARE origin, NO flag ------------
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  case "$(git -C "$SB_WORK" remote get-url origin)" in
    http*|git@*|ssh:*|git:*) cf "(control/v) the sandbox origin is not a local path — this leg does not prove the offline case" ;;
  esac
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(v) an IN-SYNC cut against a LOCAL BARE origin was refused (rc=$rc) — the arm turned the kit's own day-one topology into a refusal: $out"
  teardown

  finish "release.sh gate (a): a clean trunk BEHIND the remote refuses naming the direction and the way past — tracking ref rewound, so only a REAL fetch can see it — and cuts once caught up (ablation: the tag contains the later commit); a FAILED fetch refuses naming --no-fetch and blames the remote not the tree; --no-fetch declares the skip loudly; an in-sync cut against a local bare origin is untouched"
}

case_release_happy() {
  cf_reset
  if ! has_release; then skp "release.sh happy path" "scripts/release.sh absent"; return; fi
  local out rc v
  for v in 1.1.0 v1.1.0; do
    make_sandbox
    seed_release_files 1.1.0
    publish_sandbox
    write_board_stub "$SB_TMP/board-clean.sh" clean
    out="$(run_release "$v")"; rc=$?
    [ "$rc" -eq 0 ] || cf "release.sh $v exited $rc (expected 0): $out"
    grep -qx '1.1.0' "$SB_WORK/VERSION" || cf "$v: the bare-form version file was not bumped"
    grep -q 'version = "1.1.0"' "$SB_WORK/pkg.conf" || cf "$v: the quoted-form version file was not bumped"
    [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] \
      || cf "$v: v1.1.0 is not an ANNOTATED tag (expected a 'tag' object)"
    [ -n "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] \
      || cf "$v: the tag was not pushed to the remote"
    origin_file_contains "VERSION" '1.1.0' || cf "$v: the bump did not reach the trunk"
    origin_log_has_subject '^\[' || cf "$v: the release commit carries no [Role] prefix"
    teardown
  done
  finish "release.sh happy path: preflight → bump every declared version file (bare + quoted) → annotated tag pushed (X.Y.Z and vX.Y.Z)"
}

# =============================================================================
# CASE — THE RELEASE COMMIT DECLARES ITS OWN HAT. The commit guard refuses a commit with no
# declared hat, and a cut is made by a script that names its role (RELEASE_ROLE) in the subject.
# Driven with NO hat file declared: the cut commits, tags and pushes. RED FIRST: with the
# declaration removed from release.sh, the release commit is refused and the bump is restored.
# =============================================================================
case_release_commits_under_its_own_hat() {
  cf_reset
  if ! has_release; then skp "release.sh commits under its own hat" "scripts/release.sh absent"; return; fi
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  sandbox_hat_clear
  local out rc
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "release.sh 1.1.0 with no hat file declared exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] || cf "v1.1.0 is not an annotated tag after the cut"
  origin_log_has_subject '^\[[A-Za-z]*\] release: v1.1.0' || cf "the release commit is not on the trunk"
  [ ! -e "$SB_WORK/$(_sandbox_hat_file)" ] || cf "release.sh left a hat file behind"
  finish "release.sh commits the release under its own hat: a cut with no hat file declared bumps, commits, tags and pushes"
  teardown
}

case_release_guards() {
  cf_reset
  if ! has_release; then skp "release.sh guards" "scripts/release.sh absent"; return; fi
  local out rc

  # (a) malformed target
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(malformed) expected nonzero for '1.1', got 0"
  assert_release_unmutated 1.1.0   # (malformed) — all four arms, not just VERSION
  teardown

  # (b) the tag already exists
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  git -C "$SB_WORK" tag -a v1.1.0 -m "pre-existing" >/dev/null 2>&1
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(tag-exists) expected nonzero when v1.1.0 already exists, got 0"
  # (tag-exists) This leg pre-creates v1.1.0, so the tag arm cannot tell its fixture from
  # a created tag. The other three arms apply.
  grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "(tag-exists) VERSION was mutated"
  grep -qF "version = \"$SB_REL_PRE_VERSION\"" "$SB_WORK/pkg.conf" || cf "(tag-exists) pkg.conf was mutated"
  origin_file_contains "VERSION" "$SB_REL_PRE_VERSION" || cf "(tag-exists) a bump reached the remote"
  teardown

  # (c) off-trunk
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  git -C "$SB_WORK" checkout -b feature/off-trunk "$SB_TRUNK" --quiet >/dev/null 2>&1
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(off-trunk) expected nonzero on a feature branch, got 0"
  assert_release_unmutated 1.1.0
  teardown

  # (d) dirty working tree
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  echo "dirty" > "$SB_WORK/$GQ_E.txt"   # a name git would quote
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(dirty) expected nonzero on a dirty tree, got 0"
  case "$out" in *"?? $GQ_E.txt"*) ;; *) cf "(dirty) the refusal does not list the file by its name: $out" ;; esac
  assert_release_unmutated 1.1.0   # (dirty) — all four arms, not just VERSION
  teardown

  # (e) NO version files declared and VERSION_IN_TAG_ONLY unset → refuse. Tagging
  #     a commit whose declared version nobody moved is a silent lie.
  make_sandbox
  printf '1.0.0\n' > "$SB_WORK/VERSION"
  rel_insert RELEASE_DOCS '"CHANGELOG.md|the log"'
  seed_release_doc "$SB_WORK/CHANGELOG.md" "Changelog" 1.1.0
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(no-version-files) an undeclared version seam did not refuse"
  printf '%s' "$out" | grep 'VERSION_FILES' >/dev/null || cf "(no-version-files) the refusal does not name the seam: $out"
  teardown

  finish "release.sh guards: malformed / tag-exists / off-trunk / dirty / undeclared-version-seam all abort nonzero without mutating"
}

case_release_preflight_gates() {
  cf_reset
  if ! has_release; then skp "release.sh preflight gates" "scripts/release.sh absent"; return; fi
  local out rc

  # (b) verify.sh red
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=false RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(verify-red) expected nonzero, got 0"
  assert_release_unmutated 1.1.0
  teardown

  # (c) a DECLARED extra preflight gate, red
  make_sandbox; seed_release_files 1.1.0
  # Sandbox-local, for the portability reason the gate fixtures state: an absolute
  # system path that is absent returns 127, and 127 is UNRUNNABLE here, not FAIL.
  printf '#!/usr/bin/env bash\nexit 1\n' > "$SB_WORK/red-gate"; chmod +x "$SB_WORK/red-gate"
  rel_insert PREFLIGHT_GATES '"declared extra gate|./red-gate"'
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(extra-gate-red) a red declared gate did not abort the cut"
  printf '%s' "$out" | grep 'declared extra gate' >/dev/null \
    || cf "(extra-gate-red) the refusal does not name the gate that failed: $out"
  assert_release_unmutated 1.1.0
  teardown

  # (d) board drift
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-drift.sh" drift
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-drift.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(board-drift) expected nonzero, got 0"
  assert_release_unmutated 1.1.0
  teardown

  finish "release.sh preflight gates: verify red / a declared extra gate red / board drift each abort nonzero before mutation"
}

# =============================================================================
# CASE — GATE (d) READS THE BOARD'S WHOLE REPORT, NOT UNTIL THE VERDICT LINE.
#
# The gate judges by the 'board-drift: clean' marker. A reader that leaves at the first match while
# the report is still being written makes the pipeline fail under pipefail, and a clean board then
# refuses the cut as drifted. The stub prints the verdict FIRST and then a report several times the
# pipe buffer, so the writer is always still writing when the reader leaves. A second stub prints
# the same long report with no verdict, so the gate is shown to still decide.
# =============================================================================
case_release_board_gate_reads_the_whole_report() {
  cf_reset
  if ! has_release; then skp "release.sh gate (d): a long report" "scripts/release.sh absent"; return; fi
  local out rc=0
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-long-clean.sh" clean
  printf 'awk '"'"'BEGIN { for (i = 1; i <= 30000; i++) print "advisory line " i }'"'"'\n' >> "$SB_TMP/board-long-clean.sh"
  printf '#!/usr/bin/env bash\nawk '"'"'BEGIN { for (i = 1; i <= 30000; i++) print "advisory line " i }'"'"'\n' > "$SB_TMP/board-long-silent.sh"
  chmod +x "$SB_TMP/board-long-silent.sh"

  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-long-clean.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] \
    || cf "(clean) a board that printed its verdict line first, then a long report, refused the cut (rc=$rc): $(printf '%s' "$out" | grep 'board-drift' | head -2 | tr '\n' '|' | cut -c1-200)"

  rc=0
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-long-silent.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] \
    || cf "(instrument) a long report with NO verdict line was let through — the gate no longer decides, so the leg above proves nothing"
  teardown

  finish "release.sh gate (d): a clean verdict followed by a long report does not refuse the cut, and the same report without the verdict still does"
}

# =============================================================================
# CASE — GATE (d) RELAYS THE ACKNOWLEDGED DRIFT, and its refusal names the way out.
#
# A clean verdict holds while commits are acknowledged in progress/drift-acknowledged.tsv; the cut
# prints each one the report lists, so a release never passes over them unseen. The refusal for a
# board that is not clean names scripts/drift-ack.sh.
# =============================================================================
case_release_gate_d_relays_acknowledged_drift() {
  cf_reset
  if ! has_release; then skp "release.sh gate (d): acknowledged drift" "scripts/release.sh absent"; return; fi
  local out rc=0 clean
  clean="$(_board_verdict clean)"
  [ -n "$clean" ] || _fixture_die "case_release_gate_d_relays_acknowledged_drift: could not derive the clean verdict line from check-board.sh."
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  printf '#!/usr/bin/env bash\necho "[e] a header"\necho "    drift-acknowledged: 0123abcd4 [e] by PM on 2026-01-02 — a branch begun before adoption"\necho "%s"\n' "$clean" > "$SB_TMP/board-acked.sh"
  chmod +x "$SB_TMP/board-acked.sh"
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-acked.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(1) a clean verdict with an acknowledged commit refused the cut (rc=$rc): $(printf '%s' "$out" | grep 'board-drift' | head -2 | tr '\n' '|' | cut -c1-200)"
  printf '%s\n' "$out" | grep -F 'drift-acknowledged: 0123abcd4 [e] by PM on 2026-01-02 — a branch begun before adoption' >/dev/null \
    || cf "(2) the cut does not print the acknowledged commit: $(printf '%s' "$out" | grep -F '[d]' | tr '\n' '|' | cut -c1-300)"
  write_board_stub "$SB_TMP/board-drift.sh" drift
  rc=0
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-drift.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] || cf "(3) (control) a board that is not clean did not refuse"
  printf '%s\n' "$out" | grep '^Next: ' | grep -F './scripts/drift-ack.sh' >/dev/null \
    || cf "(4) the refusal's Next: does not name scripts/drift-ack.sh: $(printf '%s' "$out" | grep -F 'Next:' | tr '\n' '|' | cut -c1-300)"
  finish "release.sh gate (d): a clean verdict prints each acknowledged commit the report lists, and the drift refusal's Next: names scripts/drift-ack.sh"
  teardown
}

# =============================================================================
# CASE — the release-document arms are INDEPENDENT, with DISTINCT refusals, and the
# header-date gate bites: a section dated before the newest date in its own body refuses.
# =============================================================================
case_release_doc_arms() {
  cf_reset
  if ! has_release; then skp "release.sh document arms" "scripts/release.sh absent"; return; fi
  local out rc first_line second_line

  # (1) doc2 documented, doc1 NOT → doc1's arm bites alone, naming only doc1.
  make_sandbox; seed_release_files none 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(doc1-missing) expected nonzero with only doc2 documented, got 0"
  first_line="$(release_refusal_line "$out")"
  printf '%s' "$first_line" | grep 'CHANGELOG\.md' >/dev/null \
    || cf "(doc1-missing) the refusal does not name CHANGELOG.md: $first_line"
  printf '%s' "$first_line" | grep 'NOTES\.md' >/dev/null \
    && cf "(doc1-missing) the refusal names the OTHER document — the arms are conflated: $first_line"
  assert_release_unmutated 1.1.0
  # BOTH missing → exactly ONE refusal, from the first-declared arm (fail-fast).
  seed_release_doc "$SB_WORK/NOTES.md" "Release notes" none
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] drop the second doc section" >/dev/null 2>&1
  out="$(run_release 1.1.0)"; rc=$?
  local count; count="$(printf '%s\n' "$out" | grep -c '^release\.sh:')"
  [ "$count" -eq 1 ] || cf "(both-missing) expected 1 refusal line, got $count"
  teardown

  # (2) doc1 documented, doc2 NOT → RED, naming doc2 and the version; then GREEN
  #     when only doc2's section is restored (nothing else changes).
  make_sandbox; seed_release_files 1.1.0 none; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(doc2-missing) expected nonzero — the second arm does not bite"
  second_line="$(release_refusal_line "$out")"
  printf '%s' "$second_line" | grep 'NOTES\.md' >/dev/null || cf "(doc2-missing) the refusal does not name NOTES.md: $second_line"
  printf '%s' "$second_line" | grep '1\.1\.0' >/dev/null || cf "(doc2-missing) the refusal does not name the version wanted: $second_line"
  [ "$first_line" != "$second_line" ] \
    || cf "(distinctness) both arms emit the SAME refusal: $second_line"
  assert_release_unmutated 1.1.0
  seed_release_doc "$SB_WORK/NOTES.md" "Release notes" 1.1.0
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] add the consumer-facing section" >/dev/null 2>&1
  # PUSHED: gate (a) requires HEAD to be the published trunk's tip, so the section commit
  # must reach the remote before the cut.
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(doc2-restored) the cut still aborted after restoring the section: $out"
  grep -qx '1.1.0' "$SB_WORK/VERSION" || cf "(doc2-restored) restoring the section did not unblock the cut"
  teardown

  # (3) the HEADER-DATE gate: a section dated BEFORE the newest date in its own
  #     body is refused, naming both dates and the file.
  make_sandbox; seed_release_files 1.1.0 1.1.0
  seed_release_doc "$SB_WORK/NOTES.md" "Release notes" 1.1.0 2026-09-30   # body date AFTER the header
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(header-date) a section dated before its own content was accepted"
  printf '%s' "$out" | grep '2026-09-30' >/dev/null || cf "(header-date) the refusal does not name the newest body date: $out"
  printf '%s' "$out" | grep 'NOTES\.md' >/dev/null || cf "(header-date) the refusal does not name the file: $out"
  printf '%s' "$out" | grep -i "CUTTER" >/dev/null || cf "(header-date) the refusal does not state whose date it is: $out"
  assert_release_unmutated 1.1.0
  # …and correcting the HEADER (never the measurement) unblocks it.
  perl -i -pe 's/^## \[1\.1\.0\] — 2026-07-24$/## [1.1.0] — 2026-09-30/' "$SB_WORK/NOTES.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] date the section at the cut" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1   # gate (a) wants the published tip; see the note above
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(header-date) correcting the header did not unblock the cut: $out"
  teardown

  finish "release.sh document arms: independent, distinctly worded, one refusal on both-missing, and the header-date gate bites and clears"
}

# =============================================================================
# CASE — the header-date gate counts the dates a section can already hold. A date after today is a deadline
# the notes give their reader, not a change the release holds, and a date in an HTML comment is in no notes.
# A header older than a change dated up to today is still refused.
# =============================================================================
case_release_header_date_ignores_a_date_still_to_come() {
  cf_reset
  local L="release.sh gate (f): a date after today, or one inside an HTML comment, does not make a section's header stale; a date up to today that is newer than the header still refuses, and the refusal names that date and not the later one"
  if ! has_release; then skp "$L" "scripts/release.sh absent"; return; fi
  local out rc row want body today
  today="$(date +%Y-%m-%d)"
  make_sandbox; seed_release_files 1.1.0; publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  while IFS='~' read -r row want body; do
    [ -n "$row" ] || continue
    printf "# Release notes\n\n## [1.1.0] — 2026-07-24\n\n${body//TODAY/$today}\n\n## [1.0.0] — 2026-07-23\nseed\n" > "$SB_WORK/NOTES.md"
    git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] notes: $row" >/dev/null 2>&1
    git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
    rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
    if [ "$want" = passes ]; then
      [ "$rc" -eq 0 ] || cf "($row) refused (rc=$rc): $(release_refusal_line "$out" | cut -c1-240)"
    else
      want="${want//TODAY/$today}"
      case "$(release_refusal_line "$out")" in *"carries $want "*) ;; *) cf "($row) not refused naming $want (rc=$rc): $(release_refusal_line "$out" | cut -c1-240)" ;; esac
    fi
  done <<'ROWS'
deadline~passes~- Make a new key before 2999-01-01.
stale~2026-07-25~- Fixed a crash seen on 2026-07-25.\n- Make a new key before 2999-01-01.
changed today~TODAY~- Measured on TODAY.
comment~passes~<!-- reviewed 2026-07-25 -->\nOpens faster.\n<!-- two lines,\n     the second dated 2026-07-26 -->
after a comment~2026-07-26~<!-- hint -->\n- Fixed on 2026-07-26.
ROWS
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE NOTES FOR USERS: the refusals' own routes lead to a cut, and the release page's text is printed.
#   (a) the notes file does not exist: refused naming the file, the heading and the template; the shipped template copied over
#       it with only the heading filled is EMPTY (blanks, hints and bare headings are no content); one sentence cuts.
#   (b) a section of headings and a rule line is EMPTY.
#   (c) a dry run prints the page, title and text, from the notes and not from the changelog declared before them, with the
#       comments left out and the older section not in it, and changes nothing; the cut prints the same page after the push.
#   (d) with no document declared nothing is printed and the cut goes on; a changelog alone gives the page.
#   (e) README.md's "What's new" naming another version alone is warned of and the run goes on; naming this one, or no such
#       section, says nothing.
#   (f) notes and a README.md holding a byte that is no UTF-8, read under a UTF-8 locale, stop nothing.
#   (g) an older version headed without brackets, `## 1.0.0` or `## v1.0.0`, ends the section: it is not in the page, and it does not
#       fill an empty section above it. A heading such as `## 2.5 times faster` ends nothing.
#   (h) inside a code block a comment and a `## [x]` line are text, one opened behind a list marker included; `## [` and a digit at a
#       line's start ends the section there too, so a code block never closed brings no older version onto the page.
#   (i) a blank of the template left in the section is a warning, given once; a link, an HTML tag and a tag in backticks are no blanks.
# =============================================================================
case_release_prints_the_page_from_the_notes_for_users() {
  cf_reset
  local L="release.sh and the notes for users: a missing file is refused with the template to start from, the template unfilled and a section of bare headings are EMPTY, one sentence is enough; a dry run and a cut print the release page's title and text from the notes, not the changelog, without comments; README.md's What's new naming another version is a warning"
  if ! has_release; then skp "$L" "scripts/release.sh absent"; return; fi
  local tpl="$REAL_REPO_ROOT/process/templates/RELEASE-NOTES.template.md" out rc page cutpage
  [ -f "$tpl" ] || [ -z "$(_tree_has_lived)" ] || { skp "$L" "process/templates/RELEASE-NOTES.template.md absent"; return; }
  [ -f "$tpl" ] || { cf "scripts/release.sh is here and process/templates/RELEASE-NOTES.template.md, which its refusal names, is not"; finish "$L"; return; }
  _rp_commit() { git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] $1" >/dev/null 2>&1; git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1; }
  _rp_page() { printf '%s\n' "$1" | awk '/^── the release page/ { on = 1 } on; /^── end of the release page/ { exit }'; }
  _rp_flat() { printf '%s' "$1" | tr '\n' '|' | cut -c1-400; }

  # --- (a) no file, then the shipped template, then one sentence -------------
  make_sandbox
  printf '%s\n' "$SB_REL_PRE_VERSION" > "$SB_WORK/VERSION"; printf 'version = "%s"\n' "$SB_REL_PRE_VERSION" > "$SB_WORK/pkg.conf"
  rel_insert VERSION_FILES '"VERSION||"'
  rel_insert RELEASE_DOCS "$(sed -n 's/^  \("RELEASE_NOTES\.md|.*"\)$/\1/p' "$REAL_SCRIPTS/release.sh" | grep . || echo '"RELEASE_NOTES.md|what a user will notice, from process/templates/RELEASE-NOTES.template.md"')"
  publish_sandbox; write_board_stub "$SB_TMP/board-clean.sh" clean
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a cut with no RELEASE_NOTES.md exited $rc, not 1"
  case "$out" in *"RELEASE_NOTES.md does not exist"*) : ;; *) cf "(a) the refusal does not say the file does not exist: $(_rp_flat "$out")" ;; esac
  case "$out" in *"## [1.1.0] — "2[0-9][0-9][0-9]-*) : ;; *) cf "(a) the refusal does not print the heading to write, with a date" ;; esac
  case "$out" in *process/templates/RELEASE-NOTES.template.md*) : ;; *) cf "(a) the refusal does not name the template" ;; esac
  assert_release_unmutated 1.1.0
  sed 's/^## \[X\.Y\.Z\].*/## [1.1.0] — 2026-07-24/' "$tpl" > "$SB_WORK/RELEASE_NOTES.md"
  grep -qx '## \[1\.1\.0\] — 2026-07-24' "$SB_WORK/RELEASE_NOTES.md" || _fixture_die "${FUNCNAME[0]}: the template has no '## [X.Y.Z]' heading to fill"
  _rp_commit "the template, unfilled"
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) the template with only its heading filled was cut (rc=$rc)"
  case "$out" in *EMPTY*"one sentence"*) : ;; *) cf "(a) the unfilled template is not refused as EMPTY with what is enough: $(_rp_flat "$out")" ;; esac
  assert_release_unmutated 1.1.0
  printf '# Release notes\n\n## [1.1.0] — 2026-07-24\n\nFixes a crash when a photo has no date.\n' > "$SB_WORK/RELEASE_NOTES.md"
  _rp_commit "one sentence"
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(a) one sentence under the heading did not cut (rc=$rc): $(_rp_flat "$out")"
  case "$(_rp_page "$out")" in *"Title: v1.1.0 (24 July 2026)"*"Fixes a crash when a photo has no date."*) : ;; *) cf "(a) the cut of a first release did not print its page: $(_rp_flat "$(_rp_page "$out")")" ;; esac
  teardown

  # --- (b) bare headings, then (c) the page, dry and cut ---------------------
  make_sandbox; seed_release_files 1.1.0; write_board_stub "$SB_TMP/board-clean.sh" clean
  # seed_release_files inserts each record on top, so NOTES.md stands first: put the changelog before it.
  perl -0pi -e 's/(  "NOTES\.md\|[^\n]*\n)(  "CHANGELOG\.md\|[^\n]*\n)/$2$1/' "$SB_WORK/scripts/release.sh"
  [ "$(grep -nE '^  "(CHANGELOG|NOTES)\.md\|' "$SB_WORK/scripts/release.sh" | sed 's/^[0-9]*:  "//; s/\.md.*//' | tr '\n' ' ')" = "CHANGELOG NOTES " ] || _fixture_die "${FUNCNAME[0]}: the changelog is not the first record"
  printf '# Release notes\n\n## [1.1.0] — 2026-07-24\n\n### New\n\n#### Better\n\n---\n\n## [1.0.0] — 2026-07-23\nseed\n' > "$SB_WORK/NOTES.md"
  publish_sandbox
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  [ "$rc" -eq 1 ] || cf "(b) a section of headings with nothing under them passed (rc=$rc)"
  case "$out" in *"NOTES.md's '## [1.1.0]' section is EMPTY"*) : ;; *) cf "(b) the bare headings are not refused as EMPTY: $(_rp_flat "$out")" ;; esac
  cat > "$SB_WORK/NOTES.md" <<'NOTES'
# Release notes

## [1.1.0] — 2026-07-24

<!-- hint: one line -->
Photos open twice as fast.

### New

<!-- a hint
     over two lines -->
- Sort by `<!-- date -->`.

## [1.0.0] — 2026-07-23
seed
NOTES
  _rp_commit "real notes"
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  page="$(_rp_page "$out")"
  [ "$rc" -eq 0 ] || cf "(c) the dry run refused real notes (rc=$rc): $(_rp_flat "$out")"
  [ "$(printf '%s\n' "$page" | sed '1d;$d')" = "$(printf 'Title: v1.1.0 (24 July 2026)\n\nPhotos open twice as fast.\n\n### New\n\n- Sort by `<!-- date -->`.')" ] \
    || cf "(c) the page a dry run prints is not the title and the notes' section without its comments: $(_rp_flat "$page")"
  case "$page" in *"copied from NOTES.md"*) : ;; *) cf "(c) the page does not say which document it is copied from: $(_rp_flat "$page")" ;; esac
  assert_release_unmutated 1.1.0
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(c) the cut failed (rc=$rc): $(_rp_flat "$out")"
  cutpage="$(_rp_page "$out")"
  [ -n "$page" ] && [ "$cutpage" = "$page" ] || cf "(c) the page of the cut is not the page of its dry run: $(_rp_flat "$cutpage")"
  [ "$(printf '%s\n' "$out" | awk '/^✓ Cut v1\.1\.0/ { c = NR } /^── the release page/ { p = NR } END { print (c && p > c) ? "after" : "no" }')" = after ] || cf "(c) the page is not printed after the line that says the version is cut and pushed"
  teardown

  # --- (d) nothing declared; a changelog alone --------------------------------
  make_sandbox; seed_release_files 1.1.0; write_board_stub "$SB_TMP/board-clean.sh" clean
  perl -ni -e 'print unless /^  "NOTES\.md\|/' "$SB_WORK/scripts/release.sh"; publish_sandbox
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  { [ "$rc" -eq 0 ] && case "$(_rp_page "$out")" in *"copied from CHANGELOG.md"*"seeded section"*) true ;; *) false ;; esac; } || cf "(d) with a changelog alone the page is not its section (rc=$rc): $(_rp_flat "$(_rp_page "$out")")"
  perl -ni -e 'print unless /^  "CHANGELOG\.md\|/' "$SB_WORK/scripts/release.sh"; _rp_commit "no documents"
  rc=0; out="$(run_release 1.1.0)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(d) an empty RELEASE_DOCS did not cut (rc=$rc): $(_rp_flat "$out")"
  [ -z "$(_rp_page "$out")" ] || cf "(d) a page was printed with no document declared"
  teardown

  # --- (e) README.md's What's new ---------------------------------------------
  make_sandbox; seed_release_files 1.1.0; write_board_stub "$SB_TMP/board-clean.sh" clean; publish_sandbox
  local row want body
  while IFS='~' read -r row want body; do
    [ -n "$row" ] || continue
    printf "$body" > "$SB_WORK/README.md"; _rp_commit "README: $row"
    rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
    [ "$rc" -eq 0 ] || cf "(e $row) README.md stopped the run (rc=$rc): $(_rp_flat "$out")"
    if [ "$want" = warn ]; then case "$out" in *"README.md"*"What's new"*"1.0.0, not 1.1.0"*) : ;; *) cf "(e $row) no warning that README.md names 1.0.0" ;; esac
    else case "$out" in *"What's new"*) cf "(e $row) a warning where README.md is right: $(printf '%s\n' "$out" | grep "What's new" | tr '\n' '|')" ;; esac; fi
  done <<'ROWS'
old~warn~# App\n\n## What's new\n\n**v1.0.0** (23 July 2026): first.\n\n## License\n1.1.0\n
subheading~warn~# App\n\n## What’s new\n\n### 1.0.0\nfirst\n\n## License\nMIT\n
right~quiet~# App\n\n## What's new\n\n**v1.1.0** (24 July 2026): faster. Before: 1.0.0.\n
none~quiet~# App\n\nNeeds 1.0.0 of the tool.\n
unversioned~quiet~# App\n\n## What's new\n\nSee the release notes.\n
ROWS
  # --- (f) a byte that is no UTF-8 ---------------------------------------------
  printf '# App \351\n\n## What\222s new\n\n1.1.0 \351\n' > "$SB_WORK/README.md"
  printf '# Notes\n\n## [1.1.0] \227 2026-07-24\n\nCaf\351 opens.\n' > "$SB_WORK/NOTES.md"; _rp_commit "odd bytes"
  rc=0; out="$(export LC_ALL=en_US.UTF-8; run_release 1.1.0 --dry-run)" || rc=$?
  if [ "$rc" -ne 0 ]; then cf "(f) a byte that is no UTF-8 stopped the run (rc=$rc): $(printf '%s\n' "$out" | tail -2 | tr '\n' '|')"
  else case "$(_rp_page "$out")" in *"Title: v1.1.0 (24 July 2026)"*) : ;; *) cf "(f) the run passed and printed no page with its title: $(_rp_flat "$(_rp_page "$out")")" ;; esac; fi

  # --- (g) unbracketed older headings, (h) a code block, (i) a blank ------------
  _rp_text() { _rp_page "$1" | sed '1,3d;$d'; }   # the page without its frame and title
  rm -f "$SB_WORK/README.md"
  local old
  for old in '## 1.0.0 (2026-07-23)' '## v1.0.0'; do
    printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\nFaster.\n\n## 2.5 times faster\n\nMeasured.\n\n%s\n\nold text\n' "$old" > "$SB_WORK/NOTES.md"; _rp_commit "older: $old"
    rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
    { [ "$rc" -eq 0 ] && [ "$(_rp_text "$out")" = "$(printf 'Faster.\n\n## 2.5 times faster\n\nMeasured.')" ]; } || cf "(g) above '$old' the page is not this version's section alone (rc=$rc): $(_rp_flat "$(_rp_page "$out")")"
    printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\n%s\n\nold text\n' "$old" > "$SB_WORK/NOTES.md"; _rp_commit "empty above: $old"
    rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
    case "$rc $out" in 1\ *"NOTES.md's '## [1.1.0]' section is EMPTY"*) : ;; *) cf "(g) an empty section above '$old' is not refused as EMPTY (rc=$rc)" ;; esac
  done
  body="$(printf 'Notes take code.\n\n```md\n<!-- kept -->\n<!-- open\n## [x]\n<your own words here>\n```\n\n<!-- left out -->\n- <br />\n- [a link](x)\n<details open>\n`<a b c>`\nEnd.')"
  printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\n%s\n\n## [1.0.0] — 2026-07-23\nold text\n' "$body" > "$SB_WORK/NOTES.md"; _rp_commit "a code block"
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  { [ "$rc" -eq 0 ] && [ "$(_rp_text "$out")" = "$(printf '%s\n' "$body" | grep -v 'left out')" ]; } || cf "(h) a code block is not copied as it stands (rc=$rc): $(_rp_flat "$(_rp_page "$out")")"
  case "$out" in *"a blank to fill in"*) cf "(i) a warning of a blank where there is none: $(printf '%s\n' "$out" | grep 'a blank to fill in' | tr '\n' '|')" ;; esac
  # A list marker before the code block, above both forms of older heading (the bracketed one ends the section by itself), and a blank after it.
  local mark
  for mark in '- ' '1. '; do for old in '## [1.0.0] — 2026-07-23' '## 1.0.0'; do
    body="$(printf '%s```sh\n   <!-- kept -->\n   ```\n%sb\n- <one more thing here>' "$mark" "$mark")"
    printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\n%s\n\n%s\n\nold text\n' "$body" "$old" > "$SB_WORK/NOTES.md"; _rp_commit "a code block behind '$mark', $old"
    rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
    { [ "$rc" -eq 0 ] && [ "$(_rp_text "$out")" = "$body" ]; } || cf "(h) a code block behind '$mark' above '$old' is not read as one (rc=$rc): $(_rp_flat "$(_rp_page "$out")")"
    case "$out" in *"a blank to fill in: - <one more thing here>."*) : ;; *) cf "(i) a blank after a code block behind '$mark' above '$old' is not warned of" ;; esac
  done; done
  printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\n```sh\nx\n\n## [1.0.0] — 2026-07-23\n\nold text\n' > "$SB_WORK/NOTES.md"; _rp_commit "a code block never closed"
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  { [ "$rc" -eq 0 ] && [ "$(_rp_text "$out")" = "$(printf '```sh\nx')" ]; } || cf "(h) a code block never closed brings the older version onto the page (rc=$rc): $(_rp_flat "$(_rp_page "$out")")"
  printf '# Notes\n\n## [1.1.0] — 2026-07-24\n\nFaster.\n\n### New\n\n%s\n%s\n' "$(grep -m1 '^- <' "$tpl")" '<one more thing here>' > "$SB_WORK/NOTES.md"; _rp_commit "blanks left"
  rc=0; out="$(run_release 1.1.0 --dry-run)" || rc=$?
  [ "$rc" -eq 0 ] || cf "(i) a blank left in the section stopped the run (rc=$rc)"
  [ "$(printf '%s\n' "$out" | grep -cF "⚠ NOTES.md still has a blank to fill in: $(grep -m1 '^- <' "$tpl"). This does not stop the release.")" = 1 ] && [ "$(printf '%s\n' "$out" | grep -c 'a blank to fill in')" = 1 ] \
    || cf "(i) the template's blank left in the section is not warned of once, by its line"
  unset -f _rp_text
  teardown
  unset -f _rp_commit _rp_page _rp_flat
  finish "$L"
}

# =============================================================================
# CASE — THE DISTRIBUTION BRANCH: the allowlist, ONE orphan commit, built AT THE
# TAG, a second publish REPLACES it, a dry run publishes NOTHING, and a publish
# failure leaves the release AUTHORITATIVE with a retry that exists.
# =============================================================================
write_build_stub() {  # <path>
  cat > "$1" <<'STUB'
#!/usr/bin/env bash
# A stand-in for a real build: the last arg is the output directory, and the
# artifact's CONTENT is derived from the tree being built — so a build at a
# different commit produces different bytes, which is what makes the
# byte-identity comparison meaningful rather than a tautology.
set -eu
outdir="${!#}"
mkdir -p "$outdir"
ver="$(head -1 ./VERSION)"
[ -n "$ver" ] || { echo "build stub: no VERSION in $(pwd)" >&2; exit 1; }
{
  echo "ARTIFACT sandbox $ver"
  echo "notes-marker: $(sed -n '3p' ./NOTES.md 2>/dev/null || echo none)"
} > "$outdir/sandbox-${ver}.pkg"
STUB
  chmod +x "$1"
}
enable_publish() {
  rel_set 'RELEASE_PUBLISH=false' 'RELEASE_PUBLISH=true'
  rel_set 'DIST_ARTIFACT_GLOB=' 'DIST_ARTIFACT_GLOB="sandbox-*.pkg"'
  rel_insert DIST_DOCS '"NOTES.md|sandbox-NOTES.md"'
}
run_release_publish() {  # <version> [extra args…]
  ( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
      RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
      RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
      "$SB_WORK/scripts/release.sh" "$@" 2>&1 )
}
dist_files()        { git -C "$SB_ORIGIN" ls-tree -r --name-only refs/heads/dist 2>/dev/null | sort; }
dist_commit_count() { git -C "$SB_ORIGIN" rev-list --count refs/heads/dist 2>/dev/null || echo 0; }

# =============================================================================
# CASE — THE SHIP MANIFEST IS DRIVEN AGAINST THE BUMP, NOT RETYPED BESIDE IT.
#
# Gate (g) hashes the files a project ships. A release rewrites the version inside them,
# so the gate normalises that value out with the bump's own substitution, which replaces
# the VALUE, not the line. One fixture drives both directions:
#   (a) bump a shipped version file — the cut PROCEEDS, because normalisation cancels it;
#   (b) append a comment after the closing quote on that same line — the cut REFUSES, with
#       nothing mutated, because that edit is not the version.
# A normaliser that cancelled the whole line would let (b) proceed.
# =============================================================================
case_release_ship_manifest_is_driven_against_the_bump() {
  cf_reset
  if ! has_release; then skp "the ship manifest is driven against the bump" "scripts/release.sh absent"; return; fi
  local out rc man

  # ── (a) A SHIPPED VERSION FILE IS BUMPED AND THE CUT PROCEEDS.
  make_sandbox
  seed_release_files 1.1.0
  man="release/shipped.sha256"
  mkdir -p "$SB_WORK/release"
  # The manifest comes from the shipped command: a hand-written hash would be a second
  # parser. Its draft is built from `git ls-files`, so the seeded files are staged first.
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  [ -f "$SB_WORK/$man" ] \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: --approve-shipped wrote no draft manifest, so there is nothing to drive."
  # Keep only the two version files: a manifest of the whole sandbox would churn on
  # anything else the run touches, and this case is about the version normalisation.
  grep -E '^[0-9a-f]+  (VERSION|pkg\.conf)$' "$SB_WORK/$man" > "$SB_WORK/$man.keep" 2>/dev/null || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  [ "$(wc -l < "$SB_WORK/$man" | tr -d ' ')" -eq 2 ] \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: the trimmed manifest does not hold exactly the two version files, so neither arm below would be about the version."
  perl -i -pe 's/^SHIP_MANIFEST=""$/SHIP_MANIFEST="release\/shipped.sha256"/' "$SB_WORK/scripts/release.sh"
  grep -q 'SHIP_MANIFEST="release/shipped.sha256"' "$SB_WORK/scripts/release.sh" \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: the SHIP_MANIFEST seam was not set in the sandbox, so gate (g) would not run and both arms would pass vacuously."
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] \
    || cf "(a) the cut REFUSED with a shipped version file declared, exit $rc — the bump is normalised out of the hash, so bumping a shipped file must not wedge the release: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  printf '%s' "$out" | grep 'gate (g)' >/dev/null \
    || cf "(a) gate (g) did not report at all, so the green above says nothing about the manifest: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  teardown

  # ── (b) A NON-VERSION EDIT ON THE SAME LINE AND THE CUT REFUSES, MUTATING NOTHING.
  make_sandbox
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/release"
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  grep -E '^[0-9a-f]+  (VERSION|pkg\.conf)$' "$SB_WORK/$man" > "$SB_WORK/$man.keep" 2>/dev/null || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  perl -i -pe 's/^SHIP_MANIFEST=""$/SHIP_MANIFEST="release\/shipped.sha256"/' "$SB_WORK/scripts/release.sh"
  # THE PLANT: after the closing quote, on the very line the bump rewrites. Not the version.
  perl -i -pe 's{^(version = "[^"]*")$}{$1 // a sentence}' "$SB_WORK/pkg.conf"
  grep -q '// a sentence' "$SB_WORK/pkg.conf" \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: the plant did not apply to pkg.conf, so arm (b) would be measuring an unmodified tree."
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] \
    || cf "(b) the cut PROCEEDED with a shipped file edited after the manifest was approved — a normaliser that cancels the whole line rather than the version value passes this: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  printf '%s' "$out" | grep 'changed since the manifest was approved' >/dev/null \
    || cf "(b) the refusal does not say the shipped set changed, so an operator cannot tell gate (g) from any other refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-220)"
  printf '%s' "$out" | grep 'approve-shipped' >/dev/null \
    || cf "(b) the refusal does not name the command that re-records the manifest, leaving the operator with a stop and no next step"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" != "tag" ] \
    || cf "(b) gate (g) refused AFTER tagging — the whole point of running it in preflight is that nothing is mutated when it fires"
  teardown

  # ── (c) Publishing ON, no build, no manifest: the one configuration in which the ritual
  #        could hand anyone only the repository. It must refuse in preflight.
  make_sandbox
  seed_release_files 1.1.0
  perl -i -pe 's/^RELEASE_PUBLISH=false$/RELEASE_PUBLISH=true/' "$SB_WORK/scripts/release.sh"
  grep -q '^RELEASE_PUBLISH=true' "$SB_WORK/scripts/release.sh" \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: RELEASE_PUBLISH was not switched on, so arm (c) would measure the default and prove nothing."
  grep -q '^BUILD_COMMAND="\${RELEASE_BUILD_CMD:-}"' "$SB_WORK/scripts/release.sh" \
    || _fixture_die "case_release_ship_manifest_is_driven_against_the_bump: the sandbox declares a BUILD_COMMAND, so arm (c) is not the no-build configuration it is about."
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] \
    || cf "(c) the cut PROCEEDED with publishing ON, no build and no ship manifest — the only thing it could publish is the repository, including progress/, and nothing declared what may leave: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s' "$out" | grep 'SHIP_MANIFEST is empty' >/dev/null \
    || cf "(c) the refusal does not name the empty seam, so an operator cannot tell which of the three conditions to change: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  printf '%s' "$out" | grep 'approve-shipped' >/dev/null \
    || cf "(c) the refusal does not name the command that drafts the manifest — a stop with no next step"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" != "tag" ] \
    || cf "(c) the refusal came AFTER tagging"
  teardown

  finish "gate (g)'s hash normalisation is DRIVEN against bump_one's own expression through one fixture in both directions: bumping a declared shipped version file proceeds (the version is normalised out), while a non-version edit after the closing quote on that same line refuses in preflight with nothing tagged and names --approve-shipped. A normaliser that cancelled the whole line instead of the value would let the second arm proceed. And arm (c): publishing on, no build and no manifest is refused in preflight, naming the empty seam and the command that drafts one, with nothing tagged"
}

case_release_publish() {
  cf_reset
  if ! has_release; then skp "release.sh distribution branch" "scripts/release.sh absent"; return; fi
  local out rc files page

  make_sandbox
  seed_release_files 1.1.0
  enable_publish
  # a document the tag lacks, one for a folder of its own, one with no destination, and a record with no `|`
  rel_insert DIST_DOCS '"NO-SUCH-GUIDE.md|sandbox-GUIDE.md" "NOTES.md|docs/GUIDE.md" "NOTES.md|" "docs/HOW.md"'
  mkdir -p "$SB_WORK/docs"; echo how > "$SB_WORK/docs/HOW.md"
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  write_build_stub "$SB_TMP/build-stub.sh"

  # A DRY RUN publishes NOTHING…
  out="$(run_release_publish 1.1.0 --dry-run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the dry run exited $rc (expected 0): $out"
  [ -z "$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)" ] \
    || cf "a DRY RUN created the dist branch on the remote"
  printf '%s' "$out" | grep 'publish: building' >/dev/null && cf "a DRY RUN ran the build step: $out"
  assert_release_unmutated 1.1.0

  # …then a real run publishes everything ("nothing, then everything", so the dry-run
  # assertion cannot pass by the publish being broken outright).
  out="$(run_release_publish 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the cut exited $rc (expected 0): $out"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] \
    || cf "the tag was not pushed — the publish must come AFTER the tag push"
  printf '%s' "$out" | grep 'clone --branch dist --depth 1' >/dev/null \
    || cf "the run never printed the consumer clone line: $out"
  # THE ALLOWLIST, exactly.
  files="$(dist_files)"
  [ "$files" = "$(printf '%s\n' NOTES.md README.md docs/GUIDE.md docs/HOW.md sandbox-1.1.0.pkg sandbox-NOTES.md | sort)" ] \
    || cf "dist carries the wrong file set: $(printf '%s' "$files" | tr '\n' ' ')"
  printf '%s\n' "$files" | grep -E '^(scripts/|progress/|pkg\.conf|VERSION)$' >/dev/null \
    && cf "dist carries repo material it must never carry: $files"
  # THE PAGE NAMES WHAT LIES BESIDE IT, and sends nobody to a tag for an artifact: a tag holds the source.
  page="$(git -C "$SB_ORIGIN" show refs/heads/dist:README.md 2>/dev/null)"
  [ "$(printf '%s\n' "$page" | sed -n 's/^    //p' | sort)" = "$(printf '%s\n' "$files" | grep -vx README.md)" ] \
    || cf "the page does not list exactly what lies beside it: $(printf '%s' "$page" | tr '\n' '|')"
  case "$page" in *"artifacts come from the annotated tags"*) cf "the page says an older artifact comes from its tag, which holds only the source" ;; esac
  case "$page" in *"annotated tag holds the source"*) : ;; *) cf "the page does not say what an older release's tag holds: $(printf '%s' "$page" | tr '\n' '|')" ;; esac
  # BUILT AT THE TAG: the artifact's name carries the TAGGED version, which exists
  # only in the tag's tree, and it is byte-identical to a fresh build there.
  local a b
  a="$SB_TMP/from-dist.pkg"
  git -C "$SB_ORIGIN" show "refs/heads/dist:sandbox-1.1.0.pkg" > "$a" 2>/dev/null \
    || cf "could not read the published artifact off dist"
  grep -q 'ARTIFACT sandbox 1.1.0' "$a" || cf "the published artifact was not built at the tagged version"
  mkdir -p "$SB_TMP/tagbuild"
  git -C "$SB_WORK" worktree add --detach --quiet "$SB_TMP/tagtree" refs/tags/v1.1.0 2>/dev/null
  ( cd "$SB_TMP/tagtree" && "$SB_TMP/build-stub.sh" "$SB_TMP/tagbuild" ) >/dev/null 2>&1
  b="$SB_TMP/tagbuild/sandbox-1.1.0.pkg"
  if [ -f "$b" ]; then
    cmp -s "$a" "$b" || cf "the artifact on dist is NOT byte-identical to a build at the same tag"
  else
    cf "the control build at the tag produced nothing"
  fi
  git -C "$SB_WORK" worktree remove --force "$SB_TMP/tagtree" >/dev/null 2>&1 || true
  # REPLACE: exactly one commit, and no shared history with the trunk.
  [ "$(dist_commit_count)" = "1" ] || cf "dist has $(dist_commit_count) commits — the policy is ONE (replace)"
  git -C "$SB_ORIGIN" merge-base refs/heads/dist "refs/heads/$SB_TRUNK" >/dev/null 2>&1 \
    && cf "dist shares history with the trunk — it must be an ORPHAN"

  # A SECOND publish replaces it: still one commit, new artifact, OLD ONE GONE.
  seed_release_doc "$SB_WORK/CHANGELOG.md" "Changelog" 1.2.0
  seed_release_doc "$SB_WORK/NOTES.md"     "Release notes" 1.2.0
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] document 1.2.0" >/dev/null 2>&1
  # PUSHED: gate (a) requires HEAD to be the published trunk's tip (as above).
  git -C "$SB_WORK" push -q origin "$SB_TRUNK" >/dev/null 2>&1
  out="$(run_release_publish 1.2.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the second cut exited $rc: $out"
  [ "$(dist_commit_count)" = "1" ] || cf "after a second publish dist has $(dist_commit_count) commits — replace means ONE"
  files="$(dist_files)"
  printf '%s\n' "$files" | grep 'sandbox-1.2.0.pkg' >/dev/null || cf "the second publish did not put the new artifact on dist"
  printf '%s\n' "$files" | grep 'sandbox-1.1.0.pkg' >/dev/null && cf "the OLD artifact is still on dist — replace must not accumulate"
  teardown

  finish "release.sh dist branch: dry run publishes nothing, the real run publishes the allowlist exactly as ONE orphan commit built AT the tag (byte-identical), and a second publish REPLACES it"
}

case_release_publish_recovery() {
  cf_reset
  if ! has_release; then skp "release.sh publish failure + recovery" "scripts/release.sh absent"; return; fi
  local out rc before after

  make_sandbox
  seed_release_files 1.1.0
  enable_publish
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  # A build stub that FAILS: the publish cannot produce an artifact, so it must
  # fail AFTER the tag push has already succeeded.
  printf '#!/usr/bin/env bash\nexit 1\n' > "$SB_TMP/build-stub.sh"; chmod +x "$SB_TMP/build-stub.sh"

  out="$(run_release_publish 1.1.0)"; rc=$?
  # The release is AUTHORITATIVE and intact.
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] \
    || cf "the annotated tag was rolled back by a publish failure — it must never be"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] \
    || cf "the tag is not on the remote after a publish failure"
  origin_file_contains "VERSION" '1.1.0' || cf "the version bump is missing from the trunk after a publish failure"
  [ -z "$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)" ] \
    || cf "a failed publish left a dist branch behind"
  printf '%s' "$out" | grep -i 'RELEASE ITSELF SUCCEEDED' >/dev/null \
    || cf "the failure message does not say the release succeeded: $out"
  printf '%s' "$out" | grep -- '--publish-only' >/dev/null || cf "the failure message names no retry command: $out"

  # The retry it names must exist: a pointer to a missing flag is a dangling pointer.
  out="$( cd "$SB_WORK" && RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --publish-only 2>&1 )"; rc=$?
  printf '%s' "$out" | grep -i "unknown option" >/dev/null && cf "--publish-only is advertised but not implemented: $out"
  [ "$rc" -ne 0 ] || cf "--publish-only reported success with a failing build stub: $out"

  # Make the build work; the retry republishes. It runs before every gate, so a registration whose folder is gone (a renamed
  # project's board worktree) must outlive it: that may be the only reference to a commit.
  git -C "$SB_WORK" worktree add -q --detach "$SB_TMP/moved-wt" "$SB_TRUNK" >/dev/null 2>&1 && rm -rf "$SB_TMP/moved-wt" \
    || _fixture_die "${FUNCNAME[0]}: could not plant a registration whose folder is gone"
  before="$(git -C "$SB_WORK" worktree list --porcelain)"
  write_build_stub "$SB_TMP/build-stub.sh"
  out="$( cd "$SB_WORK" && RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --publish-only 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "--publish-only failed on an already-cut tag: $out"
  [ -n "$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)" ] \
    || cf "--publish-only did not publish the dist branch"
  [ "$(dist_commit_count)" = "1" ] || cf "--publish-only produced $(dist_commit_count) commits"
  after="$(git -C "$SB_WORK" worktree list --porcelain)"
  [ "$before" = "$after" ] || cf "--publish-only changed the worktree list (it dropped a registration not its own, or left its own): $(printf '%s' "$after" | tr '\n' '|')"

  # --publish-only --dry-run PUSHES NOTHING. The --publish-only handler runs before the
  # dry-run stop point, so it must honour --dry-run itself; a rehearsal that pushed could
  # roll dist back to an older artifact. The assertion is the dist commit hash: the branch
  # already exists here, so an existence check would pass vacuously.
  before="$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)"
  printf 'echo "build-marker: ROUND2" >> "$outdir/sandbox-${ver}.pkg"\n' >> "$SB_TMP/build-stub.sh"
  out="$( cd "$SB_WORK" && RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --publish-only --dry-run 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(publish-only dry run) exited $rc: $out"
  after="$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)"
  [ "$before" = "$after" ] || cf "(publish-only dry run) the dist ref MOVED during a rehearsal"
  git -C "$SB_ORIGIN" show "refs/heads/dist:sandbox-1.1.0.pkg" 2>/dev/null | grep 'ROUND2' >/dev/null \
    && cf "(publish-only dry run) the rehearsal republished the artifact"
  # The anti-vacuity control: a REAL --publish-only on the same sandbox moves it.
  out="$( cd "$SB_WORK" && RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 --publish-only 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(control) the real --publish-only exited $rc: $out"
  git -C "$SB_ORIGIN" show "refs/heads/dist:sandbox-1.1.0.pkg" 2>/dev/null | grep 'ROUND2' >/dev/null \
    || cf "(control) a real --publish-only did NOT republish — the rehearsal assertion proves nothing"
  teardown

  finish "release.sh publish failure: tag intact + on the remote, no half-published branch, the named --publish-only retry exists and works, and --publish-only --dry-run pushes NOTHING (ref hash unchanged, control-proven)"
}

# =============================================================================
# CASE — A --publish-only REHEARSAL REFUSES WHERE THE RUN WOULD.
#
# With publishing off (the shipped default) the real --publish-only refuses; a dry run that
# reports the force-push it would make is a green that does not predict the run.
# =============================================================================
case_release_publish_only_dry_run_predicts_the_run() {
  cf_reset
  local L="release.sh --publish-only --dry-run refuses, as the run does, when publishing is not enabled"
  if ! has_release; then skp "$L" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || _fixture_die "case_release_publish_only_dry_run_predicts_the_run: the cut exited $rc, so there is no tag to republish: $(printf '%s' "$out" | tail -3 | tr '\n' '|')"
  out="$(run_release 1.1.0 --publish-only)"; rc=$?
  [ "$rc" -ne 0 ] || _fixture_die "case_release_publish_only_dry_run_predicts_the_run: the real --publish-only succeeded with publishing off, so the rehearsal has nothing to predict."
  out="$(run_release 1.1.0 --publish-only --dry-run)"; rc=$?
  [ "$rc" -ne 0 ] || cf "the rehearsal exited 0 where the run refuses: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F 'publishing is not enabled' >/dev/null \
    || cf "the rehearsal did not name why the run refuses: $(printf '%s' "$out" | tr '\n' '|')"
  printf '%s\n' "$out" | grep -F 'would: rebuild' >/dev/null \
    && cf "the rehearsal reported a force-push the run will not make"
  teardown
  finish "$L"
}

# =============================================================================
# CASE — the LOCAL-ONLY state is printed as NORMAL output BEFORE the pushes, and every
# command it prints WORKS (doctrine/fix-execution.md § A.7, contracts/release-ritual.md
# § 2). A run killed between the tag and the pushes never reaches the failure branches,
# so the state must print on the healthy path. Arm (2) extracts the printed commands from
# the transcript and runs them, so recovery text that drifts fails here.
# =============================================================================
case_release_local_only_recovery() {
  cf_reset
  if ! has_release; then skp "release.sh local-only recovery" "scripts/release.sh absent"; return; fi
  local out rc pos_block pos_push c undo

  # (1) The healthy path prints it, and prints it BEFORE the pushes — and the DRY
  #     RUN does not, because a dry run makes nothing local to recover.
  make_sandbox; seed_release_files 1.1.0; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0 --dry-run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(dry-run) exited $rc (expected 0): $out"
  printf '%s\n' "$out" | grep 'LOCAL ONLY' >/dev/null \
    && cf "(dry-run) printed the local-only recovery, but a dry run makes nothing local: $out"
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(healthy) exited $rc (expected 0): $out"
  printf '%s\n' "$out" | grep 'LOCAL ONLY' >/dev/null \
    || cf "(healthy) no local-only state printed between the tag and the pushes: $out"
  pos_block="$(printf '%s\n' "$out" | grep -n 'LOCAL ONLY' | head -1 | cut -d: -f1)"
  pos_push="$(printf '%s\n' "$out" | grep -n 'pushing commit + tag' | head -1 | cut -d: -f1)"
  { [ -n "$pos_block" ] && [ -n "$pos_push" ] && [ "$pos_block" -lt "$pos_push" ]; } \
    || cf "(healthy) the state is not printed BEFORE the push (state=$pos_block push=$pos_push): $out"
  teardown

  # (2) KILL the run between the local acts and the pushes — planted COMMITTED, so
  #     the clean-tree preflight still passes and a legitimate cut is what dies —
  #     then run the commands the transcript printed, VERBATIM.
  make_sandbox; seed_release_files 1.1.0; rel_plant_midrun_kill; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 143 ] || cf "(killed) the planted mid-run kill did not fire (exit $rc): $out"
  # The state the transcript CLAIMS must be the state on disk, or the text is a lie
  # that happens to be reassuring.
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] \
    || cf "(killed) no local annotated tag — the recovery text's premise is false"
  [ -z "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] \
    || cf "(killed) the tag reached the remote before the pushes"
  origin_file_contains "VERSION" '1.1.0' \
    && cf "(killed) the bump reached the remote before the pushes"
  pos_block=0
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    pos_block=$(( pos_block + 1 ))
    ( cd "$SB_WORK" && sh -c "$c" ) >/dev/null 2>&1 \
      || cf "(killed) a printed recovery command failed: $c"
  done < <(printf '%s\n' "$out" | sed -n 's|^ *\(git push .*\)$|\1|p')
  [ "$pos_block" -ge 2 ] \
    || cf "(killed) the printed recovery names $pos_block push command(s), expected the commit's and the tag's: $out"
  origin_file_contains "VERSION" '1.1.0' \
    || cf "(recovered) the printed commands did not put the bump on the trunk"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] \
    || cf "(recovered) the printed commands did not push the tag"
  # The block's own warning: re-running the script is NOT one of the safe moves.
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(re-run) the script did not refuse once the tag existed"
  teardown

  # (3) The other half of the printed text — the undo. It is only valid because
  #     nothing has published, which is the fact the block exists to state.
  make_sandbox; seed_release_files 1.1.0; rel_plant_midrun_kill; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 143 ] || cf "(undo) the planted mid-run kill did not fire (exit $rc): $out"
  undo="$(printf '%s\n' "$out" | sed -n 's|^ *\(git tag -d .*\)$|\1|p' | head -1)"
  [ -n "$undo" ] || cf "(undo) no undo command was printed: $out"
  if [ -n "$undo" ]; then
    ( cd "$SB_WORK" && sh -c "$undo" ) >/dev/null 2>&1 \
      || cf "(undo) the printed undo command failed: $undo"
    # (undo) ONE ARM ON PURPOSE: this leg made a real local cut, so assert_release_unmutated
    # does not apply. The printed undo's effect is asserted directly.
    grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "(undo) the bump survived the printed undo"
    git -C "$SB_WORK" rev-parse -q --verify refs/tags/v1.1.0 >/dev/null 2>&1 \
      && cf "(undo) the tag survived the printed undo"
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] \
      || cf "(undo) the printed undo left the tree dirty"
  fi
  teardown

  finish "release.sh local-only recovery: the state + the finishing commands print as normal output BEFORE the pushes (and never on --dry-run), and every command printed — both pushes, the re-run refusal, the undo — does what the text says"
}

# =============================================================================
# CASE — A CLOSED OUTPUT PIPE DOES NOT STOP A CUT BETWEEN ITS RELEASE COMMIT AND ITS TAG.
#
# `./scripts/release.sh X.Y.Z 2>&1 | head -1` closes the pipe after one line. The script's next
# write used to kill it of SIGPIPE, with the release commit made and no tag, and the recovery text
# it prints for exactly that state was never read. It now keeps reading its own output after the
# reader has gone, so the cut completes. Rows: (merged, split, shut) stdout and stderr one pipe
# read for one line, stdout alone read with stderr in a file, both streams closed outright;
# (publish) the same with the distribution publish on; (publish-only) --publish-only; (killed) a
# cut stopped by a planted kill after its local acts ends by that status, not a broken pipe, with
# the tag local and nothing pushed. Each row asserts where the tag and the bump landed, never
# what was printed.
# =============================================================================
_rel_sb_release() {  # <release.sh args…> — in the sandbox, with the gate seams
  cd "$SB_WORK" || return 99
  RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
    RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" "$SB_WORK/scripts/release.sh" "$@"
}
_rel_closed_run() {  # <merged|split|shut> <sed script the reader runs> <release.sh args…> → prints the status
  local style="$1" reader="$2" rcf="$SB_TMP/closed.rc"; shift 2
  rm -f "$rcf"
  case "$style" in
    merged) ( rc=0; _rel_sb_release "$@" 2>&1 || rc=$?; echo "$rc" > "$rcf" ) | sed "$reader" >/dev/null ;;
    split)  ( rc=0; _rel_sb_release "$@" 2>"$SB_TMP/closed.err" || rc=$?; echo "$rc" > "$rcf" ) | sed "$reader" >/dev/null ;;
    shut)   ( rc=0; _rel_sb_release "$@" >&- 2>&- || rc=$?; echo "$rc" > "$rcf" ) ;;
  esac
  cat "$rcf" 2>/dev/null || echo none
}
_rel_cut_complete() {  # <label> <status> <version>
  [ "$2" = 0 ] || cf "($1) release.sh ended with status $2, not 0"
  [ -n "$(git -C "$SB_WORK" ls-remote --tags origin "v$3" 2>/dev/null)" ] || cf "($1) the tag v$3 is not on the remote"
  origin_file_contains "VERSION" "$3" || cf "($1) the bump is not on the remote's trunk"
}
case_release_a_closed_output_pipe_does_not_stop_the_cut() {
  cf_reset
  if ! has_release; then skp "a closed output pipe does not stop release.sh" "scripts/release.sh absent"; return; fi
  local rc leg

  for leg in merged split shut; do
    make_sandbox; seed_release_files 1.1.0; publish_sandbox
    write_board_stub "$SB_TMP/board-clean.sh" clean; write_build_stub "$SB_TMP/build-stub.sh"
    rc="$(_rel_closed_run "$leg" 1q 1.1.0)"
    _rel_cut_complete "$leg" "$rc" 1.1.0
    [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "($leg) the tree is not clean after the cut"
    teardown
  done

  make_sandbox; seed_release_files 1.1.0; enable_publish; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean; write_build_stub "$SB_TMP/build-stub.sh"
  rc="$(_rel_closed_run merged 1q 1.1.0)"
  _rel_cut_complete publish "$rc" 1.1.0
  [ -n "$(dist_files)" ] || cf "(publish) the distribution branch was not published"
  rc="$(_rel_closed_run merged 1q 1.1.0 --publish-only)"
  [ "$rc" = 0 ] || cf "(publish-only) release.sh ended with status $rc, not 0"
  [ "$(dist_commit_count)" = 1 ] || cf "(publish-only) the distribution branch holds $(dist_commit_count) commits, not 1"
  teardown

  make_sandbox; seed_release_files 1.1.0; rel_plant_midrun_kill; publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean; write_build_stub "$SB_TMP/build-stub.sh"
  rc="$(_rel_closed_run merged '/^── release commit/q' 1.1.0)"
  [ "$rc" = 143 ] || cf "(killed) release.sh ended with status $rc, not 143 (141 is a broken pipe)"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] || cf "(killed) no local annotated tag"
  [ -z "$(git -C "$SB_WORK" ls-remote --tags origin v1.1.0 2>/dev/null)" ] || cf "(killed) the tag reached the remote"
  teardown

  finish "a reader that closes release.sh's output after one line (stdout and stderr one pipe, stdout alone, the publish on, --publish-only), and both streams closed outright, leave a complete cut; a cut killed after its local acts ends by that status, not a broken pipe"
}

# =============================================================================
# CASE — A TEST-ONLY RELAXATION NEEDS ITS TEST-ONLY MARKER.
#
# self-test-harness.md § 2: "a test-only relaxation of a production rule is reachable
# ONLY behind an explicit marker that no production caller sets." RELEASE_VERIFY_CMD and
# RELEASE_BOARD_CMD override the two gates that decide whether a cut may happen, so
# without the marker they refuse, as finish-pr.sh's seams do.
#
# BOTH DIRECTIONS:
#   (i)  unmarked → refuse, before anything is written (no tag, no bump, HEAD still);
#   (ii) marked   → honored. Every other release case depends on it, and an
#        unconditional refusal would still pass (i).
# =============================================================================
case_release_stub_marker() {
  cf_reset
  if ! has_release; then skp "release.sh: gate-stubbing seams require the test-only marker" "scripts/release.sh absent"; return; fi
  make_sandbox
  seed_release_files 1.1.0
  write_board_stub "$SB_TMP/board-clean.sh" clean
  publish_sandbox

  local out rc before
  before="$(git -C "$SB_WORK" rev-parse HEAD)"

  # --- (i) UNMARKED: each seam alone must be refused, and write nothing -------
  out="$( cd "$SB_WORK" && RELEASE_VERIFY_CMD=true "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(i) RELEASE_VERIFY_CMD was honored with NO marker — an unmarked caller can skip the verify gate on a production cut: $out"
  printf '%s\n' "$out" | grep 'ALLOW_STUB' >/dev/null \
    && cf "(i) the refusal names the switch that would let the command through: $out"
  printf '%s\n' "$out" | grep 'NOTHING WAS WRITTEN' >/dev/null \
    || cf "(i) the refusal does not state that nothing was written: $out"

  out="$( cd "$SB_WORK" && RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(i) RELEASE_BOARD_CMD was honored with NO marker — the board-truth gate is stubbable on a production cut: $out"

  # Refused means refused: no tag, no version bump, HEAD unmoved, tree clean.
  [ -z "$(git -C "$SB_WORK" tag -l v1.1.0)" ] || cf "(i) a tag was created during a refusal"
  assert_release_unmutated 1.1.0   # (i) — all four arms, not just VERSION
  grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "(i) VERSION reads $(cat "$SB_WORK/VERSION")"
  [ "$(git -C "$SB_WORK" rev-parse HEAD)" = "$before" ] || cf "(i) HEAD moved during a refusal"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(i) the tree was modified during a refusal"

  # --- (ii) MARKED: honored, so the refusal has not become unconditional ------
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" \
            "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(ii) the MARKED invocation was refused too — the refusal is unconditional and every release case in this file depends on the seam: $out"
  grep -qx '1.1.0' "$SB_WORK/VERSION" || cf "(ii) the marked cut did not bump VERSION: $out"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] \
    || cf "(ii) the marked cut produced no annotated tag: $out"
  printf '%s\n' "$out" | grep -E '^\[b\] .*STUB' >/dev/null || cf "(ii) a stubbed verify gate does not say STUB on its line: $(printf '%s' "$out" | grep -E '^\[b\]' | tr '\n' '|')"
  printf '%s\n' "$out" | grep -E '^\[d\] .*STUB' >/dev/null || cf "(ii) a stubbed board gate does not say STUB on its line: $(printf '%s' "$out" | grep -E '^\[d\]' | tr '\n' '|')"

  finish "release.sh: RELEASE_VERIFY_CMD / RELEASE_BOARD_CMD are REFUSED without RELEASE_TEST_ALLOW_STUB=1 (no tag, no bump, HEAD still, tree clean) and honored with it"
  teardown
}

case_release_bash_n() {
  cf_reset
  if ! has_release; then skp "release.sh bash -n" "scripts/release.sh absent"; return; fi
  bash -n "$REAL_SCRIPTS/release.sh" 2>/dev/null || cf "bash -n reported a syntax error in scripts/release.sh"
  finish "release.sh: bash -n clean (syntax valid)"
}

# =============================================================================
# CASE — release.sh completes a cut from a repo path CONTAINING A SPACE.
#
# The board gate runs "$SCRIPT_DIR/check-board.sh" by default. Expanded unquoted, a spaced
# repo path word-splits and the cut aborts on a false drift. Every other release case sets
# the seam to a space-free stub, so only this case drives the default gate from a spaced
# path.
# =============================================================================
case_release_spaced_path() {
  cf_reset
  if ! has_release; then skp "release.sh spaced repo path" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox "work dir"
  seed_release_files 1.1.0
  # Pin the DEFAULT board gate deterministically: overwrite the copied
  # check-board.sh (which "$SCRIPT_DIR/check-board.sh" resolves to) with a clean
  # stub, committed via publish so the pre-cut tree stays clean.
  write_board_stub "$SB_WORK/scripts/check-board.sh" clean
  publish_sandbox

  # RELEASE_BOARD_CMD deliberately UNSET → the default path, from a spaced dir.
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] \
    || cf "release.sh aborted from a spaced repo path (the board gate word-split on the space?): rc=$rc: $out"
  grep -qx '1.1.0' "$SB_WORK/VERSION" || cf "the spaced-path cut did not complete"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = "tag" ] \
    || cf "no annotated tag from a spaced repo path"

  finish "release.sh completes the cut from a repo path containing a space (the board gate is quoted)"
  teardown
}

# =============================================================================
# CASE — install-skills.sh writes nothing into a consumer when there is no pack
#
# setup-consumer.sh promises that a project with no pack "skips this step and nothing else
# changes". The control plants one router file: it is copied, so the empty-pack refusal is not
# the script failing at everything.
# =============================================================================
case_install_skills_writes_nothing_without_a_pack() {
  cf_reset
  local L="install-skills.sh leaves a consumer untouched when the pack holds no router, and copies one when it does"
  make_sandbox
  local inst="$SB_WORK/consumers/install-skills.sh" pack="$SB_WORK/consumers/skills" cons="$SB_TMP/consumer" rc
  if [ ! -f "$inst" ]; then teardown; skp "$L" "consumers/install-skills.sh absent"; return; fi
  # The pack reduced to what the script skips by shape: its README and any EXAMPLE-* skeleton.
  find "$pack" -mindepth 1 -maxdepth 1 ! -name README.md ! -name 'EXAMPLE-*' -exec rm -rf {} +
  mkdir -p "$cons"
  rc=0; bash "$inst" "$cons" >/dev/null 2>&1 || rc=$?
  [ "$rc" -ne 0 ] || cf "an empty pack did not refuse (rc=0)"
  [ ! -e "$cons/.claude" ] || cf "an empty pack still created $(cd "$cons" && find .claude | tr '\n' ' ')in the consumer"
  mkdir -p "$pack/router-a" && printf 'x\n' > "$pack/router-a/SKILL.md"
  rc=0; bash "$inst" "$cons" >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 0 ] && [ -f "$cons/.claude/skills/router-a/SKILL.md" ] \
    || cf "(control) a one-router pack was not installed (rc=$rc)"
  finish "$L"
  teardown
}

# _consumer_fill <updater> <seam…> — fill the named seams of a COPY of the shipped update_vendored.sh the
# way a maintainer would: pin, first, refresh, config, docs. Each substitution is asserted to have
# matched, so a renamed seam in the shipped file fails the fixture instead of passing it empty.
_consumer_fill() {
  local f="$1" seam
  shift
  for seam in "$@"; do
    case "$seam" in
      pin)     perl -i -pe 's/^(\s*printf .%s\\n. )"<your dependency pinning mechanism>: \$\{VENDORED_NAME\} <- \$1"/$1"thing \@ file:\$1"/' "$f" ;;
      first)   perl -i -pe 's/<install command for \$1 — RESOLVE dependencies>/pip install --with-deps \$1/' "$f" ;;
      refresh) perl -i -pe 's/<install command for \$1 — artifact only, skip dependency re-resolution>/pip install --no-deps \$1/' "$f" ;;
      config)  perl -i -pe 's/^\s*"<ENV_VAR_NAME>\|<what it is, and which surface needs it>"$/    "THING_TOKEN|API token for the write surface"/' "$f" ;;
      docs)    perl -i -ne 'print unless /^\s*"<path\/to\/GUIDE\.md>\|GUIDE"$/' "$f" ;;
    esac
  done
  for seam in "$@"; do
    case "$seam" in
      pin)     grep -qF 'thing @ file:' "$f" ;;
      first)   grep -qF 'pip install --with-deps' "$f" ;;
      refresh) grep -qF 'pip install --no-deps' "$f" ;;
      config)  # a tree without the seam has nothing to verify: the case says so
               { ! grep -qF 'CONSUMER_CONFIG=(' "$f"; } || grep -qF 'THING_TOKEN|' "$f" ;;
      docs)    ! grep -qF '<path/to/GUIDE.md>' "$f" ;;
    esac || _fixture_die "_consumer_fill: the '$seam' seam of the shipped update_vendored.sh was not filled"
  done
}

# _has_text <text> <fixed string> — a `case` test, not `printf | grep -q` (run.sh's PIPEFAIL RULE).
_has_text() {
  case "$1" in *"$2"*) return 0 ;; esac
  return 1   # return-class: predicate
}

# _consumer_setup <dir> [option…] — run the project's setup-consumer.sh against its consumer repository; sets the
# caller's `out` and `rc`.
_consumer_setup() {
  out="$( cd "$1/consumer" && env VENDORED_NAME=thing ARTIFACT_GLOB='thing-*.tgz' VENDORED_REPO_URL="file://$1/upstream" \
            bash "$1/consumers/setup-consumer.sh" "${@:2}" 2>&1 )"; rc=$?
}

# _consumer_project <dir> — a throwaway upstream (a dist branch carrying one artifact, tagged v1.0.0) and a
# copy of the shipped consumers/ with the values the script reads from the environment filled.
_consumer_project() {
  local d="$1" up="$1/upstream"
  mkdir -p "$up" "$d/consumer"
  git -C "$up" init -q -b dist
  printf 'artifact\n' > "$up/thing-1.0.0.tgz"
  git -C "$up" add thing-1.0.0.tgz
  git -C "$up" -c user.email=t@t.invalid -c user.name=t commit -q -m "release 1.0.0"
  git -C "$up" tag v1.0.0
  cp -R "$SB_WORK/consumers" "$d/consumers"
  git -C "$d/consumer" init -q -b main
}

# _consumer_reset <dir> — the shipped updater back as shipped, and the consumer repository empty again.
_consumer_reset() {
  cp "$SB_WORK/consumers/update_vendored.sh" "$1/consumers/update_vendored.sh"
  rm -rf "$1/consumer/scripts" "$1/consumer/vendor" "$1/consumer/.claude"
}

# =============================================================================
# CASE — THE UPDATER'S --help STATES ITS OWN CHECK'S TRUE COST ONCE (one `git ls-remote`, two when an
# update is available) AND POINTS AT consumers/README.md FOR THE NAG HOOK'S CALLS; THAT PAGE STATES THEM.
# The wording is the expectation, hard-coded; the shipped files are what is read.
# =============================================================================
case_updater_help_states_the_check_cost_and_points_to_the_hook_page() {
  cf_reset
  local L="update_vendored.sh --help states its own check's cost once and points to consumers/README.md for the nag hook's calls, and that page states them"
  make_sandbox
  if [ ! -f "$SB_WORK/consumers/update_vendored.sh" ] || [ ! -f "$SB_WORK/consumers/README.md" ]; then
    teardown; skp_lived "$L" "consumers/update_vendored.sh or consumers/README.md was removed from this project"; return
  fi
  local out rc
  out="$(bash "$SB_WORK/consumers/update_vendored.sh" --help 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "--help exited $rc"
  [ "$(printf '%s\n' "$out" | grep -c "two when an update is available")" -eq 1 ] \
    || cf "--help does not state its check's cost exactly once (the VENDORED_CHECK_NOTES paragraph): one git ls-remote, two when an update is available"
  [ "$(printf '%s\n' "$out" | grep -c "consumers/README.md")" -ge 1 ] \
    || cf "--help does not point at consumers/README.md for the nag hook's calls"
  grep -qF "two when an update is available" "$SB_WORK/consumers/README.md" \
    || cf "consumers/README.md does not state the nag hook's calls (one git ls-remote, two when an update is available)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE CONSUMER'S TO-DO LIST CARRIES NO <BLANK>. setup-consumer.sh prints the first-install
# hint and the configuration names it is given by update_vendored.sh, and refuses before it copies a
# thing while any seam, the pin line, either install hint or the configuration list still holds a
# blank. The control is the fully filled project, whose output is read for blanks with the same
# pattern the refusal uses: it prints the maintainer's hint and name, and no blank.
# =============================================================================
case_setup_consumer_prints_no_unfilled_blank() {
  cf_reset
  local L="setup-consumer.sh refuses while a seam still holds a blank, and prints the maintainer's own first-install hint and configuration names once none does"
  make_sandbox
  if [ ! -f "$SB_WORK/consumers/setup-consumer.sh" ] || [ ! -f "$SB_WORK/consumers/update_vendored.sh" ]; then
    teardown; skp "$L" "consumers/ absent"; return
  fi
  local P="$SB_TMP/cp" out rc seam
  mkdir -p "$P"
  _consumer_project "$P"
  local upd="$P/consumers/update_vendored.sh"
  grep -qF 'CONSUMER_CONFIG=(' "$upd" \
    || cf "the shipped update_vendored.sh has no CONSUMER_CONFIG seam — the configuration names setup-consumer.sh prints have no home a maintainer fills"

  # (a) the template as shipped: nothing filled but the three environment values — refused, nothing copied.
  _consumer_setup "$P"
  [ "$rc" -ne 0 ] || cf "(a) the unfilled template onboarded a consumer (rc=0): $(printf '%s' "$out" | tail -5 | tr '\n' '|')"
  [ ! -e "$P/consumer/scripts" ] || cf "(a) the refused onboarding still copied $(ls "$P/consumer/scripts" | tr '\n' ' ')into the consumer"
  for seam in 'pin_line()' 'install_hint() first-install' 'install_hint() refresh' 'CONSUMER_CONFIG' 'RELEASE_DOCS'; do
    _has_text "$out" "$seam" || cf "(a) the refusal does not name '$seam': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  done

  # (b) one seam still blank at a time — each refuses, naming it, and copies nothing.
  local want others all="pin first refresh config docs"
  for seam in $all; do
    others=""; for want in $all; do [ "$want" = "$seam" ] || others="$others $want"; done
    _consumer_reset "$P"
    # shellcheck disable=SC2086
    _consumer_fill "$upd" $others
    case "$seam" in
      pin)     want='pin_line()' ;;
      first)   want='install_hint() first-install' ;;
      refresh) want='install_hint() refresh' ;;
      config)  want='CONSUMER_CONFIG' ;;
      docs)    want='RELEASE_DOCS' ;;
    esac
    _consumer_setup "$P"
    [ "$rc" -ne 0 ] || cf "(b) with only '$seam' blank, setup-consumer.sh onboarded (rc=0)"
    _has_text "$out" "$want" || cf "(b) with only '$seam' blank the refusal does not name '$want': $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
    [ ! -e "$P/consumer/scripts" ] || cf "(b) with only '$seam' blank, a refused onboarding still copied files into the consumer"
  done

  # (c) the control: everything filled — onboarded, and the to-do list is the maintainer's own.
  _consumer_reset "$P"
  _consumer_fill "$upd" pin first refresh config docs
  _consumer_setup "$P"
  [ "$rc" -eq 0 ] || cf "(c) (control) a fully filled project did not onboard (rc=$rc): $(printf '%s' "$out" | tail -8 | tr '\n' '|')"
  _has_text "$out" 'pip install --with-deps ./vendor/thing-1.0.0.tgz' \
    || cf "(c) the printed first-install command is not the maintainer's install_hint(): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-500)"
  _has_text "$out" 'THING_TOKEN=...' || cf "(c) the printed configuration list is not the maintainer's CONSUMER_CONFIG"
  # The pattern the refusal uses, read out of the updater; it is the kit's placeholder token (lib/qa-gate.sh's KIT_TEMPLATE_TOKEN), byte for byte, so a blank in any
  # script, `<état>`, `<_name_>`, `<...>`, is a blank to both, and `<-`, `<=` and `< 200ms` to neither.
  local blank_re tok x
  blank_re="$(sed -n "s/^UNFILLED_RE='\(.*\)'\$/\1/p" "$upd" | head -1)"
  tok="$(sed -n "s/^KIT_TEMPLATE_TOKEN='\(.*\)'\$/\1/p" "$SB_WORK/scripts/lib/qa-gate.sh" | head -1)"
  [ -n "$tok" ] && [ "$blank_re" = "$tok" ] \
    || cf "(c) update_vendored.sh's UNFILLED_RE ('$blank_re') is not lib/qa-gate.sh's KIT_TEMPLATE_TOKEN ('$tok')"
  for x in '<état>' '<_name_>' '<...>' '<install command>'; do [[ "$x" =~ $blank_re ]] || cf "(c) UNFILLED_RE does not read '$x' as a blank"; done
  for x in '<- pin' 'a <= b' 'p95 < 200ms'; do [[ "$x" =~ $blank_re ]] && cf "(c) UNFILLED_RE reads the prose '$x' as a blank"; done
  [[ "$out" =~ $blank_re ]] && cf "(c) the onboarding output still carries a <blank>: ${BASH_REMATCH[0]}"

  # (d) the updater refuses on its own while its refresh hint is blank (the consumer's copy is what runs later).
  _consumer_reset "$P"
  _consumer_fill "$upd" pin first config docs
  out="$( cd "$P/consumer" && env VENDORED_NAME=thing ARTIFACT_GLOB='thing-*.tgz' VENDORED_REPO_URL="file://$P/upstream" bash "$upd" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(d) update_vendored.sh ran with a blank refresh hint (rc=0)"
  _has_text "$out" 'install_hint() refresh' || cf "(d) the updater's refusal does not name the blank refresh hint: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"

  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE CONSUMER-UPDATER FAMILY. It runs only when CONSUMER_SCRIPT names an
# executable: a vendoring/updater script is a DISTRIBUTION MODEL, not a kit
# feature. What the kit asserts is the SHAPE every such script owes
# (process/doctrine/distribution.md): --help exits 0 and says what it does, and a
# --check/dry-run mode reports without mutating. The project's own tests own its
# contents; this only keeps the seam honest.
# =============================================================================
case_consumer_updater() {
  cf_reset
  if [ -z "$CONSUMER_SCRIPT" ]; then
    skp "the consumer-updater family" "CONSUMER_SCRIPT is unset — this project declares no updater script"
    return
  fi
  if [ ! -x "$CONSUMER_SCRIPT" ]; then
    skp "the consumer-updater family" "CONSUMER_SCRIPT='$CONSUMER_SCRIPT' is not an executable"
    return
  fi
  local out rc
  bash -n "$CONSUMER_SCRIPT" 2>/dev/null || cf "bash -n reported a syntax error in $CONSUMER_SCRIPT"
  out="$("$CONSUMER_SCRIPT" --help 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] || cf "--help exited $rc (a help flag must succeed)"
  [ -n "$out" ] || cf "--help printed nothing"
  make_sandbox
  publish_sandbox
  local before after
  before="$(git -C "$SB_WORK" rev-parse HEAD)"
  out="$( cd "$SB_WORK" && "$CONSUMER_SCRIPT" --check 2>&1 )" || true
  after="$(git -C "$SB_WORK" rev-parse HEAD)"
  [ "$before" = "$after" ] || cf "--check moved HEAD — a report mode must not mutate"
  [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "--check dirtied the tree — a report mode must not mutate"

  finish "the consumer-updater seam: syntax clean, --help exits 0 with output, --check reports without mutating"
  teardown
}

# =============================================================================
# CASE — A HOOK REJECTION BETWEEN THE BUMP AND THE COMMIT LEAVES NOTHING BEHIND.
#
# A commit-msg hook that rejects release.sh's commit must leave the version files restored,
# nothing staged and no tag. The trigger is the kit's own flow: narrowing the role set
# leaves release.sh's tag outside the hook's set, and kit-init does not stamp release.sh.
# The assertion is the state of the tree, not the message.
# =============================================================================
case_release_hook_rejection_leaves_no_bump() {
  cf_reset
  if ! has_release; then skp "a hook rejection between bump and commit leaves nothing behind" "scripts/release.sh absent"; return; fi
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  local out rc

  # BREAK THE COMMIT the way the kit's own flow does: a hook that rejects release.sh's role
  # tag only, since a hook refusing everything would fail earlier. Install it where git
  # looks: the kit points core.hooksPath at scripts/githooks, so .git/hooks is not consulted.
  local hookdir hook
  hookdir="$(git -C "$SB_WORK" config --get core.hooksPath 2>/dev/null || true)"
  [ -n "$hookdir" ] || hookdir=".git/hooks"
  case "$hookdir" in /*) hook="$hookdir/commit-msg" ;; *) hook="$SB_WORK/$hookdir/commit-msg" ;; esac
  mkdir -p "$(dirname "$hook")"
  printf '#!/usr/bin/env bash\ngrep -q "^\\[Architect\\]" "$1" && { echo "hook: [Architect] is not in this project'"'"'s role set" >&2; exit 1; }\nexit 0\n' > "$hook"
  chmod +x "$hook"
  # COMMIT THE HOOK: it lives inside the repository, and a dirty tree would refuse at the
  # cleanliness gate before the bump. --no-verify keeps the hook out of this fixture commit.
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  git -C "$SB_WORK" -c user.email=t@t -c user.name=t commit --no-verify -q -m "[PM] install a narrow role hook" >/dev/null 2>&1
  git -C "$SB_WORK" push -q origin HEAD >/dev/null 2>&1 || true

  rc=0; out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
      RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )" || rc=$?
  [ "$rc" -ne 0 ] \
    || cf "release.sh exited 0 with a commit-msg hook that rejects its own role tag — the commit cannot have happened"

  # ── THE STATE OF THE TREE. This is the case.
  grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" \
    || cf "VERSION was left BUMPED on disk after the commit failed — it reads '$(cat "$SB_WORK/VERSION" 2>/dev/null)', and the next thing anyone does in this tree carries a version nobody released"
  grep -qF "version = \"$SB_REL_PRE_VERSION\"" "$SB_WORK/pkg.conf" \
    || cf "pkg.conf was left bumped on disk after the commit failed"
  [ -z "$(git -C "$SB_WORK" diff --cached --name-only 2>/dev/null)" ] \
    || cf "the bump is still STAGED after the commit failed — a later 'git commit' in this tree would carry it silently: $(git -C "$SB_WORK" diff --cached --name-only | tr '\n' ' ')"
  git -C "$SB_WORK" rev-parse -q --verify refs/tags/v1.1.0 >/dev/null 2>&1 \
    && cf "a tag was created even though the release commit failed"

  # …AND IT SAYS SO. Second, because a silent correct cleanup still leaves the operator
  # believing a release happened.
  printf '%s' "$out" | grep -i 'ABORTED between the version bump and the release commit' >/dev/null \
    || cf "the abort is not announced — the operator is left with a failed command and no account of what was undone: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s' "$out" | grep -i 'RELEASE_ROLE' >/dev/null \
    || cf "the abort does not name the knob that fixes the likeliest cause"

  teardown

  # ── INSTRUMENT CHECK, IN ITS OWN SANDBOX: the assertions above are satisfied by a release
  #    that never ran. A successful cut pushes, and a shared origin would leave the leg
  #    above behind its remote, so gate (a) would refuse first.
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  rc=0; out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
      RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] \
    || cf "(instrument) the UNBROKEN fixture cannot cut (rc=$rc) — every 'nothing was left behind' assertion above is then free: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -qx '1.1.0' "$SB_WORK/VERSION" \
    || cf "(instrument) a successful cut did not bump VERSION — the assertions above cannot tell a restore from a bump that never happened"

  finish "a commit-msg hook that rejects release.sh's role tag — the state the kit's own 'kit-init --roles' produces — aborts the cut with the version files restored on disk, nothing left staged, no tag, and an announcement naming both what was undone and the knob that fixes it"
  teardown
}

# =============================================================================
# CASE — assert_release_unmutated NAMES THE CUT IT IS GUARDING.
#
# The tag arm must look for the tag at the version it is handed, never a fixed literal, or
# a leg cutting another version passes by looking in the wrong place. The mutation is a
# tag and nothing else, so a green can come only from the arm under test.
# =============================================================================
case_release_unmutated_names_the_cut() {
  cf_reset
  if ! has_release; then skp "assert_release_unmutated names the cut it guards" "scripts/release.sh absent"; return; fi
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox

  # Run an assertion helper with this case's own findings set aside, and echo what IT
  # reported. cf appends to a global, so without this the helper's findings would be
  # indistinguishable from the case's.
  _cf_probe() { local saved="$_cf"; _cf=""; "$@"; local got="$_cf"; _cf="$saved"; printf '%s' "$got"; }

  # ── INSTRUMENT CHECK: on an untouched sandbox the helper reports NOTHING. Without
  #    this, "it fired" below is satisfied by a helper that fires on everything.
  local quiet; quiet="$(_cf_probe assert_release_unmutated 2.0.0)"
  [ -z "$quiet" ] \
    || cf "(instrument) assert_release_unmutated already reports on an UNTOUCHED sandbox, so every 'it fired' below would be free: $quiet"

  # THE MUTATION: a tag at the cut version, and only that.
  git -C "$SB_WORK" tag -a v2.0.0 -m 'planted' >/dev/null 2>&1
  git -C "$SB_WORK" rev-parse -q --verify refs/tags/v2.0.0 >/dev/null \
    || _fixture_die "case_release_unmutated_names_the_cut: the planted tag was not created — this sandbox has no committer identity, and the assertion below would pass by there being nothing to find."

  local got; got="$(_cf_probe assert_release_unmutated 2.0.0)"
  printf '%s' "$got" | grep -F 'v2.0.0' >/dev/null \
    || cf "a tag at the cut version sits in the sandbox and assert_release_unmutated 2.0.0 did not name it — the tag arm is looking somewhere other than the cut it was handed: '$got'"

  # …and it does NOT fire for a cut it was not handed. Otherwise the arm above could be
  # satisfied by a helper that reports every tag it finds.
  local other; other="$(_cf_probe assert_release_unmutated 3.0.0)"
  printf '%s' "$other" | grep -F 'v2.0.0' >/dev/null \
    && cf "assert_release_unmutated 3.0.0 reported the v2.0.0 tag — the arm is not scoped to the cut it was handed"

  # THE OTHER THREE ARMS still see their own subjects: mutate pkg.conf alone.
  perl -i -pe 's/^version = .*/version = "9.9.9"/' "$SB_WORK/pkg.conf"
  local pk; pk="$(_cf_probe assert_release_unmutated 3.0.0)"
  printf '%s' "$pk" | grep -F 'pkg.conf' >/dev/null \
    || cf "pkg.conf was mutated and the helper did not name it: '$pk'"

  unset -f _cf_probe
  finish "assert_release_unmutated checks the tag at the cut version it is HANDED — naming it when present, staying silent for a cut it was not handed — and its other arms still name their own subjects; the pre-release version comes from the seeder rather than a second literal"
  teardown
}

# =============================================================================
# CASE — "ALL GATES GREEN" IS PRINTED AFTER THE LAST GATE, NOT BEFORE IT.
# Rows, in the real order (seed, point SHIP_MANIFEST at a path, publish, run):
#   (a) SHIP_MANIFEST names a file that does not exist -> the cut refuses, and the transcript
#       never says all gates are green;
#   (b) SHIP_MANIFEST names a real manifest, --dry-run -> exit 0, and the green line comes AFTER
#       the `gate (g)` line.
# =============================================================================
case_release_all_gates_green_follows_the_last_gate() {
  cf_reset
  if ! has_release; then skp "release.sh prints all gates green after the last gate" "scripts/release.sh absent"; return; fi
  local out rc man="release/shipped.sha256" g_line green_line

  make_sandbox
  seed_release_files 1.1.0
  perl -i -pe 's/^SHIP_MANIFEST=""$/SHIP_MANIFEST="release\/missing.sha256"/' "$SB_WORK/scripts/release.sh"
  grep -q 'SHIP_MANIFEST="release/missing.sha256"' "$SB_WORK/scripts/release.sh" \
    || _fixture_die "case_release_all_gates_green_follows_the_last_gate: the SHIP_MANIFEST seam was not set, so gate (g) would not run and arm (a) would pass vacuously."
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a SHIP_MANIFEST naming a missing file did not refuse (rc=0), so the arm does not reach gate (g): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s' "$out" | grep 'does not exist' >/dev/null \
    || cf "(a) the refusal is not gate (g)'s missing-manifest refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf '%s' "$out" | grep 'all gates green' >/dev/null \
    && cf "(a) the transcript says all gates green above gate (g)'s refusal: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  teardown

  make_sandbox
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/release"
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  [ -f "$SB_WORK/$man" ] \
    || _fixture_die "case_release_all_gates_green_follows_the_last_gate: --approve-shipped wrote no draft manifest."
  grep -E '^[0-9a-f]+  (VERSION|pkg\.conf)$' "$SB_WORK/$man" > "$SB_WORK/$man.keep" 2>/dev/null || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  perl -i -pe 's/^SHIP_MANIFEST=""$/SHIP_MANIFEST="release\/shipped.sha256"/' "$SB_WORK/scripts/release.sh"
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0 --dry-run)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the dry run with a real manifest did not exit 0 (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  g_line="$(printf '%s\n' "$out" | awk '/gate \(g\)/ { print NR; exit }')"
  green_line="$(printf '%s\n' "$out" | awk '/all gates green/ { print NR; exit }')"
  { [ -n "$g_line" ] && [ -n "$green_line" ]; } || cf "(b) the transcript lacks the gate (g) line ('${g_line}') or the all-gates-green line ('${green_line}')"
  { [ -z "$g_line" ] || [ -z "$green_line" ] || [ "$green_line" -gt "$g_line" ]; } \
    || cf "(b) 'all gates green' (line $green_line) is printed before gate (g) reports (line $g_line)"
  teardown

  finish "release.sh prints 'all gates green' only after gate (g) has run: a missing SHIP_MANIFEST refuses with no such line in the transcript, and a clean dry run prints it after the gate (g) line"
}

# =============================================================================
# CASE — A SIGNALLED CUT STOPS.
#
# A signal to release.sh's own pid, past the point where it installs its handlers, must end the
# run non-zero with no tag on the remote: bash defers a trap until the foreground command it
# is waiting on returns, so the handler has to EXIT, or the cut resumes and pushes. The delay
# is a PATH shim around git or mv (no hook, no tree edit); the signal goes to the EXACT pid,
# never by pattern, and every push goes to the sandbox's bare repository.
#   (commit)  TERM during the release commit: the commit lands, the tag and both pushes do
#             not, and the account says the commit exists, not "nothing was committed";
#   (hup)     the same with HUP, which exits 129 and, untrapped, left the commit to land after
#             an account that said nothing was committed;
#   (restore) TERM during a commit that then fails: the bump is restored, nothing staged;
#   (bump)    TERM while the second version file (VERSION) is being rewritten: both files are restored;
#   (push)    TERM during the first push: the tag never reaches the remote;
#   (publish) TERM during the distribution push (RELEASE_PUBLISH=true): the account carries the
#             --publish-only command and no temp worktree is left registered.
# INT is not run: a background job ignores it, so its status is read, not run.
# =============================================================================
# _hup_ignored — true when a HUP sent to a shell of this harness does nothing: it was started with HUP ignored (nohup, some CI wrappers), and a signal
# ignored on entry is inherited and cannot be trapped. A child that kills itself with HUP survives to print only then. (`trap -p HUP` shows nothing
# in bash 3.2 even when HUP is ignored, so the signal is sent.)
_hup_ignored() { [ "$( { bash -c 'kill -HUP $$; echo alive' 2>/dev/null; } 2>/dev/null )" = alive ]; }
case_release_a_signalled_cut_stops() {
  cf_reset
  if ! has_release; then skp "a signalled release.sh stops" "scripts/release.sh absent"; return; fi
  local leg out rc pid i shimdir mark real_git real_mv tool match after sig hup_skip=0
  if _hup_ignored; then hup_skip=1; fi
  real_git="$(command -v git)"; real_mv="$(command -v mv)"
  for leg in commit hup restore bump push publish; do
    [ "$leg" = hup ] && [ "$hup_skip" = 1 ] && continue
    make_sandbox; seed_release_files 1.1.0
    [ "$leg" = publish ] && enable_publish
    publish_sandbox
    write_board_stub "$SB_TMP/board-clean.sh" clean
    write_build_stub "$SB_TMP/build-stub.sh"
    shimdir="$SB_TMP/shim"; mark="$SB_TMP/shim.mark"; mkdir -p "$shimdir"
    tool=git; match='"$sub" = commit'; after=":"; sig=TERM
    case "$leg" in
      hup)     sig=HUP ;;
      restore) after="exit 1" ;;
      bump)    tool=mv; match='"${2##*/}" = VERSION' ;;
      push)    match='"$dir$sub" = push' ;;
      publish) match='-n "$dir" ] && [ "$sub" = push' ;;   # git -C <dir> push …: the first push through `-C` is the dist one
    esac
    # The shim delays the FIRST matching call, then runs it (or, for `restore`, fails it).
    # git's subcommand and its -C directory are read past the `-c <key>=<value>` pairs a script puts first.
    printf '%s\n' '#!/bin/sh' \
      'sub=""; dir=""; k=""; for a in "$@"; do case "$k$a" in -C|-c) k="$a" ;; -C*) dir="$a"; k="" ;; -c*) k="" ;; *) sub="$a"; break ;; esac; done' \
      "if [ $match ] && [ ! -e \"$mark\" ]; then : > \"$mark\"; sleep 3; $after; fi" \
      "exec \"$([ "$tool" = git ] && echo "$real_git" || echo "$real_mv")\" \"\$@\"" > "$shimdir/$tool"
    chmod +x "$shimdir/$tool"
    ( cd "$SB_WORK" && exec env PATH="$shimdir:$PATH" RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
        RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" RELEASE_BUILD_CMD="$SB_TMP/build-stub.sh" \
        "$SB_WORK/scripts/release.sh" 1.1.0 ) > "$SB_TMP/out.txt" 2>&1 &
    pid=$!
    for i in $(seq 1 150); do [ -e "$mark" ] && break; sleep 0.2; done
    [ -e "$mark" ] || cf "($leg) the shim never saw $tool $match, so the run did not reach the signal point: $(tr '\n' '|' < "$SB_TMP/out.txt" | cut -c1-200)"
    kill -"$sig" "$pid" 2>/dev/null
    rc=0; wait "$pid" || rc=$?
    out="$(cat "$SB_TMP/out.txt")"
    [ "$rc" -ne 0 ] || cf "($leg) release.sh exited 0 after a $sig to its pid, so the cut went on: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
    [ "$leg" != hup ] || [ "$rc" -eq 129 ] || cf "(hup) release.sh exited $rc, not 129"
    [ "$leg" = publish ] || [ -z "$(git -C "$SB_ORIGIN" tag -l v1.1.0)" ] \
      || cf "($leg) the tag v1.1.0 is on the remote after the signal"
    case "$leg" in
      commit|hup)
        printf '%s' "$out" | grep 'NOTHING was committed' >/dev/null \
          && cf "($leg) the account says nothing was committed, but the release commit exists"
        printf '%s' "$out" | grep 'release commit exists' >/dev/null \
          || cf "($leg) the account does not say the release commit exists: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
        [ -z "$(git -C "$SB_WORK" tag -l v1.1.0)" ] || cf "($leg) a local tag was made after the signal"
        ;;
      restore)
        grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "(restore) VERSION was left bumped"
        [ -z "$(git -C "$SB_WORK" diff --cached --name-only)" ] || cf "(restore) the bump is still staged"
        printf '%s' "$out" | grep 'ABORTED between the version bump' >/dev/null \
          || cf "(restore) the abort is not announced"
        ;;
      bump)
        grep -qx "$SB_REL_PRE_VERSION" "$SB_WORK/VERSION" || cf "(bump) VERSION, the file in flight, was left bumped"
        grep -qF "version = \"$SB_REL_PRE_VERSION\"" "$SB_WORK/pkg.conf" || cf "(bump) pkg.conf, bumped before the signal, was left bumped"
        [ -z "$(git -C "$SB_WORK" status --porcelain)" ] || cf "(bump) the tree is not clean after the signal: $(git -C "$SB_WORK" status --porcelain | tr '\n' ' ')"
        printf '%s' "$out" | grep 'STOPPED by a signal during the version bump' >/dev/null \
          || cf "(bump) the stop is not announced: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
        ;;
      push)
        printf '%s' "$out" | grep 'release commit exists' >/dev/null \
          || cf "(push) the account does not say the release commit exists: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
        ;;
      publish)
        printf '%s' "$out" | grep -e '--publish-only' | grep 'once both are pushed' >/dev/null \
          || cf "(publish) the account does not carry the --publish-only command: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
        [ "$(git -C "$SB_WORK" worktree list | awk 'END { print NR }')" -eq 1 ] \
          || cf "(publish) a temp worktree is still registered: $(git -C "$SB_WORK" worktree list | tr '\n' '|')"
        ;;
    esac
    teardown
  done
  # One outcome per case: a case that ran every leg but one, and saw nothing fail, is a SKIP naming the leg it could not run; a failure is a FAIL either way.
  if [ "$hup_skip" = 1 ] && [ -z "$_cf" ]; then
    skp "a signal to release.sh's own pid (TERM) ends the cut non-zero with no tag on the remote, in five legs; the HUP leg was not run" "HUP is ignored in this harness (it was started under nohup or a wrapper that ignores HUP), and a signal ignored on entry is inherited and cannot be trapped, so release.sh cannot see it; the other five legs ran and passed"
  else
    finish "a signal to release.sh's own pid (TERM, and HUP unless it is ignored here) ends the cut non-zero with no tag on the remote: during the release commit (and the account says the commit exists), during a commit that fails (the bump is restored), while a version file is rewritten (every file is restored), during the first push, and during the distribution push (the account carries the publish command and no worktree is left)"
  fi
}

# =============================================================================
# CASE — THE SHIP MANIFEST KEEPS A PATH AS WRITTEN: a run of spaces, a non-ASCII name, and the characters git
# C-quotes (a double quote, a backslash, a tab). A name with a newline in it cannot be one manifest line: the draft
# leaves it out and says so.
# The draft lists every tracked file, a re-record keeps a path with two spaces in it, and a
# change to that file is reported as CHANGED, never GONE.
# =============================================================================
case_release_ship_manifest_keeps_a_path_with_a_run_of_spaces_and_a_non_ascii_name() {
  cf_reset
  if ! has_release; then skp "ship manifest paths" "scripts/release.sh absent"; return; fi
  local out man="release/shipped.sha256" sp="odd/a  b.md" na="odd/é.md" cq=$'odd/q"t\\u\tb.md' nl=$'odd/n\nl.md' before draft
  make_sandbox
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/odd"
  printf 'one\n' > "$SB_WORK/$sp"; printf 'two\n' > "$SB_WORK/$na"; printf 'four\n' > "$SB_WORK/$cq"; printf 'five\n' > "$SB_WORK/$nl"
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  draft="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  [ -f "$SB_WORK/$man" ] || _fixture_die "case_release_ship_manifest_keeps_a_path_with_a_run_of_spaces_and_a_non_ascii_name: --approve-shipped wrote no draft."
  grep -qF "  $sp" "$SB_WORK/$man" || cf "(a) the draft lost the run of spaces in '$sp': $(grep 'odd/' "$SB_WORK/$man" | tr '\n' '|')"
  grep -qF "  $na" "$SB_WORK/$man" || cf "(a) the draft omits the non-ASCII name '$na', though it says it lists everything: $(grep 'odd' "$SB_WORK/$man" | tr '\n' '|')"
  grep -qF "  $cq" "$SB_WORK/$man" || cf "(a) the draft omits the name with a double quote, a backslash and a tab, which git C-quotes: $(grep 'odd' "$SB_WORK/$man" | tr '\n' '|')"
  grep -F 'odd/n' "$SB_WORK/$man" >/dev/null && cf "(a) the draft wrote a line for the name with a newline in it, which one manifest line cannot carry"
  _has_text "$draft" 'newline' || cf "(a) the draft does not say it left out a name with a newline: $(printf '%s' "$draft" | tr '\n' '|' | cut -c1-240)"
  grep -E '^[0-9a-f]+  odd/' "$SB_WORK/$man" | grep -vF 'odd/n' > "$SB_WORK/$man.keep" || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  rel_set 'SHIP_MANIFEST=""' "SHIP_MANIFEST=\"$man\""
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  _has_text "$out" 'no shipped file has changed' \
    || cf "(b) a manifest just drafted reads as changed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  printf 'three\n' > "$SB_WORK/$sp"
  before="$(wc -l < "$SB_WORK/$man" | tr -d ' ')"
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  _has_text "$out" "CHANGED  $sp" || cf "(c) the changed file with a run of spaces is not reported CHANGED: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  _has_text "$out" "GONE" && cf "(c) a file that is there is reported GONE: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ "$(wc -l < "$SB_WORK/$man" | tr -d ' ')" = "$before" ] \
    || cf "(c) the re-record dropped a path: $before lines before, $(wc -l < "$SB_WORK/$man" | tr -d ' ') after"
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  _has_text "$out" 'no shipped file has changed' \
    || cf "(d) the re-recorded manifest still reads as changed: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  finish "the ship manifest keeps a path as written: the draft lists a name with a run of spaces, a non-ASCII name and the names git C-quotes (a double quote, a backslash, a tab), says it left out a name with a newline, a change to the spaced path is CHANGED and not GONE, and the re-record keeps every path"
  teardown
}

# =============================================================================
# CASE — A CUT FROM A CHECKOUT WHOSE PATH HOLDS AN APOSTROPHE: the publish step's cleanup runs.
# =============================================================================
case_release_publish_from_a_path_with_an_apostrophe() {
  cf_reset
  if ! has_release; then skp "release.sh publish cleanup" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox "it's here"
  seed_release_files 1.1.0
  enable_publish
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  write_build_stub "$SB_TMP/build-stub.sh"
  out="$(run_release_publish 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "the cut from an apostrophe path exited $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'syntax error' && cf "the publish cleanup trap is malformed for an apostrophe path: $(printf '%s' "$out" | grep -i 'syntax\|unexpected' | head -2 | tr '\n' '|')"
  _has_text "$out" 'unexpected EOF' && cf "the publish cleanup trap is malformed for an apostrophe path: $(printf '%s' "$out" | grep -i 'unexpected' | head -2 | tr '\n' '|')"
  [ -n "$(git -C "$SB_ORIGIN" rev-parse -q --verify refs/heads/dist 2>/dev/null)" ] || cf "the dist branch was not published from an apostrophe path"
  [ "$(git -C "$SB_WORK" worktree list | wc -l | tr -d ' ')" = 1 ] \
    || cf "the publish step left a worktree registered: $(git -C "$SB_WORK" worktree list | tr '\n' '|')"
  finish "a cut that publishes from a checkout path with an apostrophe completes with no malformed cleanup trap and leaves no worktree"
  teardown
}

# =============================================================================
# CASE — A HOST WITH NO SHA-256 TOOL REFUSES THE SHIP MANIFEST, rather than hashing every file alike.
# The tools are hidden by naming them out of the sandbox's copy of the script.
# =============================================================================
case_release_refuses_the_ship_manifest_on_a_host_with_no_sha256_tool() {
  cf_reset
  if ! has_release; then skp "release.sh no sha256 tool" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox
  seed_release_files 1.1.0
  perl -i -pe 's/command -v (shasum|sha256sum) /command -v $1-absent-by-the-case /g' "$SB_WORK/scripts/release.sh"
  [ "$(grep -c 'absent-by-the-case' "$SB_WORK/scripts/release.sh")" -ge 2 ] \
    || _fixture_die "case_release_refuses_the_ship_manifest_on_a_host_with_no_sha256_tool: the two tool probes were not hidden."
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) --approve-shipped wrote a draft on a host with no hash tool (rc=0)"
  _has_text "$out" 'Next:' && _has_text "$out" 'sha256sum' || cf "(a) the refusal does not name the tools: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ ! -e "$SB_WORK/release/shipped.sha256" ] || cf "(a) a draft manifest was written with no hash tool"
  # A cut that declares a manifest needs a hash too, and is refused.
  rel_set 'SHIP_MANIFEST=""' 'SHIP_MANIFEST="release/shipped.sha256"'
  mkdir -p "$SB_WORK/release"; printf 'x  VERSION\n' > "$SB_WORK/release/shipped.sha256"
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] && _has_text "$out" 'sha256sum' || cf "(b) a declared manifest on a host with no hash tool was not refused for it: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  assert_release_unmutated 1.1.0
  teardown

  # (c) The control: with no manifest declared and no draft asked for, nothing needs a hash, and the cut goes through.
  make_sandbox
  seed_release_files 1.1.0
  perl -i -pe 's/command -v (shasum|sha256sum) /command -v $1-absent-by-the-case /g' "$SB_WORK/scripts/release.sh"
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(c) a cut with no manifest was refused on a host with no hash tool (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  [ "$(git -C "$SB_WORK" cat-file -t v1.1.0 2>/dev/null)" = tag ] || cf "(c) the cut made no tag"
  finish "a host with neither shasum nor sha256sum refuses --approve-shipped and a cut that declares a ship manifest, names both tools, and writes nothing; a cut with no manifest still goes through"
  teardown
}

# =============================================================================
# CASE — A DIST_DOCS DESTINATION CALLED README.md IS REFUSED, not silently replaced by the generated README.
# =============================================================================
case_release_refuses_a_dist_docs_destination_named_readme() {
  cf_reset
  if ! has_release; then skp "release.sh DIST_DOCS README" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox
  seed_release_files 1.1.0
  rel_set 'RELEASE_PUBLISH=false' 'RELEASE_PUBLISH=true'
  rel_set 'DIST_ARTIFACT_GLOB=' 'DIST_ARTIFACT_GLOB="sandbox-*.pkg"'
  rel_insert DIST_DOCS '"NOTES.md|readme.MD"'
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  write_build_stub "$SB_TMP/build-stub.sh"
  out="$(run_release_publish 1.1.0 --dry-run)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(a) a dry run accepted a DIST_DOCS destination of README.md"
  _has_text "$out" 'README.md' && _has_text "$out" 'Next:' || cf "(a) the refusal does not name README.md and a next step: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-240)"
  out="$(run_release_publish 1.1.0)"; rc=$?
  [ "$rc" -ne 0 ] || cf "(b) the cut accepted a DIST_DOCS destination of README.md"
  assert_release_unmutated 1.1.0
  finish "a DIST_DOCS record whose destination is README.md, in any case, is refused in preflight naming README.md and a next step, with nothing written"
  teardown
}

# =============================================================================
# CASE — A URL IN RELEASE_REMOTE NAMES ITS TRUNK BY WHAT IT ANSWERS, and no set-head command is printed for it.
# A value that is neither a remote of this repository nor shaped like a URL or a path (a mistyped remote name) is refused, naming the remotes there are:
# it used to be read as a URL, so the cut went on to guess a trunk against a place that was never asked.
# =============================================================================
case_release_reads_the_trunk_of_a_url_remote_from_what_it_answers() {
  cf_reset
  if ! has_release; then skp "release.sh URL remote trunk" "scripts/release.sh absent"; return; fi
  local out rc
  make_sandbox
  seed_release_files 1.1.0
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  # The machine's own preference is a branch the remote does not have: only the remote's answer can be the trunk.
  git -C "$SB_WORK" config init.defaultBranch not-this-one
  out="$( cd "$SB_WORK" && RELEASE_REMOTE="$SB_ORIGIN" RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) a URL remote did not resolve the trunk the remote answers (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'set-head' && cf "(a) a set-head command is printed for a URL: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # Offline, nothing is asked of it: the fallback warns, and its route is not a set-head on the URL.
  out="$( cd "$SB_WORK" && RELEASE_REMOTE="$SB_ORIGIN" RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run --no-fetch 2>&1 )"; rc=$?
  _has_text "$out" "set-head $SB_ORIGIN" && cf "(b) the fallback prints a set-head command for the URL, which cannot work: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'git remote add <name>' || cf "(b) the fallback names no route that works for a URL: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # (c) a mistyped remote name is no URL: refused at once, with the remotes there are, and nothing is guessed.
  out="$( cd "$SB_WORK" && RELEASE_REMOTE="orgin" RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(c) a mistyped RELEASE_REMOTE exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" "'orgin' is not a remote of this repository" || cf "(c) the refusal does not say 'orgin' is no remote: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'Next:' || cf "(c) the refusal gives no Next:"
  _has_text "$out" 'Remotes here: origin' || cf "(c) the refusal does not list the remotes there are (Remotes here: origin): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'GUESS' && cf "(c) a mistyped remote name went on to guess a trunk: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # (d) an scp-style value with no user part (`host:path`, `alias:path`) is a URL git accepts, not a mistyped name.
  out="$( cd "$SB_WORK" && RELEASE_REMOTE="myalias:org/repo.git" RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run --no-fetch 2>&1 )"; rc=$?
  _has_text "$out" 'is not a remote of this repository' && cf "(d) a user-less scp-style remote was refused as a mistyped name: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  # (e) no remote at all: the refusal says so, gives the command that adds one, and sends nobody to a list of names that is empty.
  git -C "$SB_WORK" remote remove origin
  out="$( cd "$SB_WORK" && RELEASE_TEST_ALLOW_STUB=1 RELEASE_VERIFY_CMD=true \
            RELEASE_BOARD_CMD="$SB_TMP/board-clean.sh" "$SB_WORK/scripts/release.sh" 1.1.0 --dry-run 2>&1 )"; rc=$?
  [ "$rc" -eq 1 ] || cf "(e) with no remote at all the cut exited $rc, not the refusal's 1: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'no remote at all' || cf "(e) the refusal does not say the repository has no remote at all: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'git remote add origin <url>' || cf "(e) the refusal does not give the command that adds the remote: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'one of those names' && cf "(e) the refusal points at remote names where there are none: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  finish "a RELEASE_REMOTE that is a URL has its trunk read from the remote's own HEAD (no set-head printed), offline the fallback names a named remote instead of a set-head on the URL, a mistyped remote name is refused (release-remote-unknown) with the remotes there are, a repository with no remote is told so, and a user-less scp-style URL is not taken for one"
  teardown
}

# =============================================================================
# CASE — --approve-shipped WRITES NO DRAFT OVER A LIST. With SHIP_MANIFEST empty and release/shipped.sha256
# there (the state the ship-manifest-missing refusal's "clear it" route leaves after a slip in the path), a
# draft would list every tracked file over the list somebody cut down. It refuses, and both ways it names work.
# =============================================================================
case_release_approve_shipped_drafts_over_no_list() {
  cf_reset
  local L="release.sh --approve-shipped with SHIP_MANIFEST empty refuses to write a draft over release/shipped.sha256, leaving it as it was; setting SHIP_MANIFEST to it re-records with the cut and the note kept, and deleting it drafts afresh"
  if ! has_release; then skp "$L" "scripts/release.sh absent"; return; fi
  local out rc man="release/shipped.sha256"
  make_sandbox
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/odd"; printf 'first line\n' > "$SB_WORK/odd/f.md"
  publish_sandbox
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  [ -f "$SB_WORK/$man" ] || _fixture_die "case_release_approve_shipped_drafts_over_no_list: no draft was written."
  { grep -E '^#|^[0-9a-f]+  odd/f\.md$' "$SB_WORK/$man"; echo '# only the one file leaves'; } > "$SB_WORK/$man.keep"
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  cp "$SB_WORK/$man" "$SB_TMP/list.kept"

  rc=0; out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || rc=$?
  [ "$rc" -eq 1 ] || cf "(a) a draft was run over a list that was there (rc=$rc): $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  cmp -s "$SB_TMP/list.kept" "$SB_WORK/$man" || cf "(a) the list was rewritten: $(wc -l < "$SB_WORK/$man" | tr -d ' ') lines now"
  grep -F "$man" <<< "$out" >/dev/null || cf "(a) the refusal does not name $man"
  out="$(grep '^Next: ' <<< "$out" || true)"
  case "$out" in *"SHIP_MANIFEST=\"$man\""*delete*) ;; *) cf "(a) Next: does not say to set SHIP_MANIFEST to the file, or delete it: $(printf '%s' "$out" | cut -c1-260)" ;; esac
  cp "$SB_TMP/list.kept" "$SB_WORK/$man"

  # The first way: the path set, a shipped file changed. The re-record keeps the cut and the note.
  rel_set 'SHIP_MANIFEST=""' "SHIP_MANIFEST=\"$man\""
  printf 'second line\n' >> "$SB_WORK/odd/f.md"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || rc=$?
  [ "$rc" -eq 0 ] || cf "(b) with SHIP_MANIFEST set to the file the re-record exits $rc: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-200)"
  grep -qx '# only the one file leaves' "$SB_WORK/$man" || cf "(b) the re-record lost the note"
  [ "$(grep -v '^#' "$SB_WORK/$man" | sed 's/^[^ ]*  //')" = odd/f.md ] || cf "(b) the re-record changed which files are listed: $(grep -v '^#' "$SB_WORK/$man" | tr '\n' '|' | cut -c1-200)"

  # The second way: the file deleted and SHIP_MANIFEST empty again drafts afresh.
  rel_set "SHIP_MANIFEST=\"$man\"" 'SHIP_MANIFEST=""'
  rm -f "$SB_WORK/$man"
  rc=0; out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || rc=$?
  { [ "$rc" -eq 0 ] && grep -q '  VERSION$' "$SB_WORK/$man"; } || cf "(c) with the file deleted no fresh draft was written (rc=$rc)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — --approve-shipped SHOWS A CHANGE THAT IS ALREADY COMMITTED, and does not say it showed what it could not.
# A re-record names the commit it was made at; the next review diffs against it. A manifest with no such line
# says no diff could be shown, and names the command that can.
# =============================================================================
case_release_approve_shipped_diffs_against_the_commit_it_was_recorded_at() {
  cf_reset
  if ! has_release; then skp "release.sh --approve-shipped diff" "scripts/release.sh absent"; return; fi
  local out man="release/shipped.sha256"
  make_sandbox
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/odd"; printf 'first line\n' > "$SB_WORK/odd/f.md"
  publish_sandbox
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  [ -f "$SB_WORK/$man" ] || _fixture_die "case_release_approve_shipped_diffs_against_the_commit_it_was_recorded_at: no draft manifest was written."
  grep -E '^#|^[0-9a-f]+  odd/f\.md$' "$SB_WORK/$man" > "$SB_WORK/$man.keep" || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  grep -q '^# approved-at: [0-9a-f]' "$SB_WORK/$man" || cf "(a) the draft does not name the commit it was made at"
  rel_set 'SHIP_MANIFEST=""' "SHIP_MANIFEST=\"$man\""
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] the manifest" >/dev/null 2>&1
  printf 'second line\n' >> "$SB_WORK/odd/f.md"
  git -C "$SB_WORK" add -A >/dev/null 2>&1; sbcommit -qm "[Dev] change a shipped file" >/dev/null 2>&1
  cp "$SB_WORK/$man" "$SB_TMP/manifest.before"
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  _has_text "$out" '+second line' || cf "(b) a committed change to a shipped file is shown no diff: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  _has_text "$out" 'The diffs are above' || cf "(b) the re-record does not say the diffs are above: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  grep -q "^# approved-at: $(git -C "$SB_WORK" rev-parse HEAD)$" "$SB_WORK/$man" || cf "(c) the re-record did not name the commit it was made at"
  [ "$(grep -c '^# approved-at: ' "$SB_WORK/$man")" = 1 ] || cf "(c) the re-record left more than one approved-at line"
  # A manifest recorded before the line existed: nothing to diff against, and the account says so.
  cp "$SB_TMP/manifest.before" "$SB_WORK/$man"
  grep -v '^# approved-at: ' "$SB_WORK/$man" > "$SB_WORK/$man.new"; mv "$SB_WORK/$man.new" "$SB_WORK/$man"
  out="$( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped 2>&1 )" || true
  _has_text "$out" 'The diffs are above' && cf "(d) with no diff to show, the re-record still says the diffs are above: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  _has_text "$out" 'git log -p -- odd/f.md' || cf "(d) the account does not name the command that shows the change: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-260)"
  finish "--approve-shipped diffs a changed shipped file against the commit the last record names, so a committed change is shown; a manifest with no such line is told it can show nothing, with the command that can, and the re-record never says the diffs are above when none were"
  teardown
}

# =============================================================================
# CASE — setup-consumer.sh NAMES THE DOCUMENTS THE UPDATER DROPS (from the updater, not from a fixed list), and
# NEVER REPLACES A CONSUMER'S DIFFERENT updater copy. An updater that predates --print-docs still onboards.
# =============================================================================
case_setup_consumer_names_the_dropped_documents_and_keeps_a_different_updater() {
  cf_reset
  local L="setup-consumer.sh names the release documents update_vendored.sh drops, refuses to replace a consumer's differing updater copy, and onboards with an updater that cannot name its documents"
  make_sandbox
  if [ ! -f "$SB_WORK/consumers/setup-consumer.sh" ] || [ ! -f "$SB_WORK/consumers/update_vendored.sh" ]; then
    teardown; skp "$L" "consumers/ absent"; return
  fi
  local P="$SB_TMP/cp" out rc upd
  mkdir -p "$P"
  _consumer_project "$P"
  upd="$P/consumers/update_vendored.sh"
  _consumer_fill "$upd" pin first refresh config docs

  # (a) the documents are the updater's own RELEASE_DOCS rows: no GUIDE row here, so no GUIDE named.
  _consumer_setup "$P"
  [ "$rc" -eq 0 ] || cf "(a) onboarding failed (rc=$rc): $(printf '%s' "$out" | tail -6 | tr '\n' '|')"
  _has_text "$out" 'vendor/thing-CHANGELOG.md' || cf "(a) the to-do list does not name a document the updater drops: $(printf '%s' "$out" | grep -i 'carry' -A6 | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'thing-GUIDE.md' && cf "(a) the to-do list names a GUIDE the updater does not drop"

  # (b) the same onboarding again: the copy is identical, so nothing refuses.
  _consumer_setup "$P"
  [ "$rc" -eq 0 ] || cf "(b) a second onboarding with an identical updater copy failed (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|')"

  # (c) the consumer's own copy differs: refused, named, left as it was.
  printf '# kept by the consumer\n' >> "$P/consumer/scripts/update_vendored.sh"
  _consumer_setup "$P"
  [ "$rc" -ne 0 ] || cf "(c) onboarding replaced a consumer's differing updater copy (rc=0)"
  _has_text "$out" 'diff ' && _has_text "$out" 'Next:' || cf "(c) the refusal names no way forward: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  grep -qF '# kept by the consumer' "$P/consumer/scripts/update_vendored.sh" || cf "(c) the consumer's copy was overwritten"
  # (c2) the refusal names the route that keeps the consumer's own updater, and that route works and leaves it as it is.
  _has_text "$out" '--keep-updater' || cf "(c2) the refusal names no route that keeps the consumer's own updater: $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  _consumer_setup "$P" "$P/consumer" --keep-updater   # after the path as well as before it
  [ "$rc" -eq 0 ] || cf "(c2) onboarding with --keep-updater over a differing updater failed (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  grep -qF '# kept by the consumer' "$P/consumer/scripts/update_vendored.sh" || cf "(c2) --keep-updater replaced the consumer's copy"
  _has_text "$out" 'Copied scripts/update_vendored.sh' && cf "(c2) --keep-updater says it copied the updater"
  # (c3) with nothing to keep it is the ordinary onboarding: the updater is copied.
  _consumer_reset "$P"
  _consumer_fill "$upd" pin first refresh config docs
  _consumer_setup "$P" --keep-updater
  [ "$rc" -eq 0 ] && [ -f "$P/consumer/scripts/update_vendored.sh" ] || cf "(c3) --keep-updater with no updater there did not onboard as usual (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"

  # (d) an updater that does not know --print-docs: onboarding still completes.
  _consumer_reset "$P"
  _consumer_fill "$upd" pin first refresh config docs
  perl -i -pe 's/\|--print-docs\)/)/' "$upd"
  grep -qF -- '--print-docs)' "$upd" && _fixture_die "case_setup_consumer_names_the_dropped_documents_and_keeps_a_different_updater: the updater still accepts --print-docs"
  _consumer_setup "$P"
  [ "$rc" -eq 0 ] || cf "(d) an updater without --print-docs blocked onboarding (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — THE UPDATER'S BUILD-FROM-TAG PATH DROPS THE RELEASE DOCUMENTS ONLY AFTER THE BUILD, and its what-changed
# report names the documents by the RELEASE_DOCS rows its notes paths match.
# =============================================================================
case_update_vendored_drops_documents_after_the_build_and_names_them_from_its_rows() {
  cf_reset
  local L="update_vendored.sh leaves the vendored documents alone when the build fails and refreshes them when it succeeds, and --check names the changelog and notes files by their RELEASE_DOCS labels"
  make_sandbox
  if [ ! -f "$SB_WORK/consumers/update_vendored.sh" ]; then teardown; skp "$L" "consumers/ absent"; return; fi
  local P="$SB_TMP/cp" out rc upd up G
  mkdir -p "$P"
  _consumer_project "$P"
  upd="$P/consumers/update_vendored.sh"; up="$P/upstream"
  G=(git -C "$up" -c user.email=t@t.invalid -c user.name=t)
  printf '## [1.0.0] — 2026-01-01\n### Added\n- one\n' > "$up/RELEASE_NOTES.md"
  printf '## [1.0.0] — 2026-01-01\n- one\n' > "$up/CHANGELOG.md"
  "${G[@]}" add RELEASE_NOTES.md CHANGELOG.md; "${G[@]}" commit -q -m "docs 1.0.0"; "${G[@]}" tag -f v1.0.0 >/dev/null
  printf '## [1.1.0] — 2026-02-01\n- two\n\n' | cat - "$up/CHANGELOG.md" > "$up/CHANGELOG.new"; mv "$up/CHANGELOG.new" "$up/CHANGELOG.md"
  "${G[@]}" add CHANGELOG.md; "${G[@]}" commit -q -m "changelog 1.1.0"; "${G[@]}" tag v1.1.0
  _consumer_fill "$upd" pin first refresh config docs
  mkdir -p "$P/consumer/vendor"; : > "$P/consumer/vendor/thing-1.0.0.tgz"; printf 'OLD\n' > "$P/consumer/vendor/thing-CHANGELOG.md"
  local run="env VENDORED_NAME=thing ARTIFACT_GLOB=thing-*.tgz VENDORED_REPO_URL=file://$P/upstream VENDORED_NO_DIST=1"

  # (a) the build is the template's unfilled one: it fails, and the documents are still the older release's.
  out="$( cd "$P/consumer" && $run bash "$upd" 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] || _fixture_die "case_update_vendored_drops_documents_after_the_build_and_names_them_from_its_rows: the unfilled build did not fail, so the build-failure arm measures nothing."
  [ "$(cat "$P/consumer/vendor/thing-CHANGELOG.md")" = OLD ] \
    || cf "(a) a failed build left newer release documents beside the older artifact: $(head -2 "$P/consumer/vendor/thing-CHANGELOG.md" | tr '\n' '|')"

  # (b) a build that succeeds: the documents are the tag's.
  perl -0pi -e 's/    die "build_artifact\(\) is unfilled.*?\$outdir\)\."\n/    mkdir -p "\$outdir"; printf built > "\$outdir\/thing-1.1.0.tgz"\n/s' "$upd"
  grep -qF 'thing-1.1.0.tgz' "$upd" || _fixture_die "case_update_vendored_drops_documents_after_the_build_and_names_them_from_its_rows: the build was not filled."
  out="$( cd "$P/consumer" && $run bash "$upd" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the build-from-tag path failed (rc=$rc): $(printf '%s' "$out" | tail -4 | tr '\n' '|' | cut -c1-300)"
  grep -qF '## [1.1.0]' "$P/consumer/vendor/thing-CHANGELOG.md" 2>/dev/null || cf "(b) a successful build did not refresh the changelog beside the artifact"
  [ -f "$P/consumer/vendor/thing-1.1.0.tgz" ] || cf "(b) the artifact was not vendored"

  # (c) --check: the labels are the rows', not fixed names.
  rm -f "$P/consumer/vendor/thing-1.1.0.tgz"; : > "$P/consumer/vendor/thing-1.0.0.tgz"
  perl -i -pe 's/^(\s*"CHANGELOG\.md\|)CHANGELOG"/${1}LOG"/; s/^(\s*"RELEASE_NOTES\.md\|)RELEASE_NOTES"/${1}NOTES"/' "$upd"
  grep -qF 'CHANGELOG.md|LOG"' "$upd" || _fixture_die "case_update_vendored_drops_documents_after_the_build_and_names_them_from_its_rows: the rows were not relabelled."
  out="$( cd "$P/consumer" && $run bash "$upd" --check 2>&1 )" || true
  _has_text "$out" 'thing-LOG.md' || cf "(c) the un-noted release does not point at the changelog's own label: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  _has_text "$out" 'thing-CHANGELOG.md' && cf "(c) the report names a changelog file the updater does not drop"
  _has_text "$out" 'thing-NOTES.md' || cf "(c) the full-text pointer does not name the notes file by its label: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  finish "$L"
  teardown
}

# =============================================================================
# CASE — A RELEASE PUBLISHED FROM THE SHIP MANIFEST IS VENDORED BY THE UPDATER'S FAST PATH.
# The tarball is named <stem>-vX.Y.Z.tar.gz, with the stem DIST_ARTIFACT_NAME names; the updater reads its version past the tag prefix.
# =============================================================================
case_release_manifest_tarball_is_vendored_by_the_updaters_fast_path() {
  cf_reset
  local L="a cut published from the ship manifest puts <stem>-vX.Y.Z.tar.gz on the dist branch, and update_vendored.sh vendors it by its fast path"
  if ! has_release; then skp "$L" "scripts/release.sh absent"; return; fi
  make_sandbox
  if [ ! -f "$SB_WORK/consumers/update_vendored.sh" ]; then teardown; skp "$L" "consumers/ absent"; return; fi
  local out rc man="release/shipped.sha256" P="$SB_TMP/cp" upd
  seed_release_files 1.1.0
  mkdir -p "$SB_WORK/release"
  git -C "$SB_WORK" add -A >/dev/null 2>&1 || true
  ( cd "$SB_WORK" && ./scripts/release.sh --approve-shipped >/dev/null 2>&1 ) || true
  grep -E '^#|^[0-9a-f]+  (VERSION|pkg\.conf)$' "$SB_WORK/$man" > "$SB_WORK/$man.keep" 2>/dev/null || true
  mv "$SB_WORK/$man.keep" "$SB_WORK/$man"
  rel_set 'SHIP_MANIFEST=""' "SHIP_MANIFEST=\"$man\""
  rel_set 'RELEASE_PUBLISH=false' 'RELEASE_PUBLISH=true'
  # The seam may be absent (a release.sh that predates it): then the tarball name below fails, which is the finding.
  ! grep -q '^DIST_ARTIFACT_NAME=""$' "$SB_WORK/scripts/release.sh" || rel_set 'DIST_ARTIFACT_NAME=""' 'DIST_ARTIFACT_NAME="thing"'
  publish_sandbox
  write_board_stub "$SB_TMP/board-clean.sh" clean
  out="$(run_release 1.1.0)"; rc=$?
  [ "$rc" -eq 0 ] || cf "(a) the manifest-mode cut failed (rc=$rc): $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  [ "$(dist_files | grep -c 'tar.gz')" = 1 ] || cf "(a) the dist branch does not carry exactly one tarball: $(dist_files | tr '\n' ' ')"
  dist_files | grep -x 'thing-v1.1.0.tar.gz' >/dev/null || cf "(a) the tarball is not named thing-v1.1.0.tar.gz: $(dist_files | tr '\n' ' ')"

  # (b) a consumer vendors it, by the dist branch and not by a build.
  mkdir -p "$P"
  _consumer_project "$P"
  upd="$P/consumers/update_vendored.sh"
  _consumer_fill "$upd" pin first refresh config docs
  out="$( cd "$P/consumer" && env VENDORED_NAME=thing ARTIFACT_GLOB='thing-*.tar.gz' VENDORED_REPO_URL="file://$SB_ORIGIN" bash "$upd" 2>&1 )"; rc=$?
  [ "$rc" -eq 0 ] || cf "(b) the updater failed (rc=$rc): $(printf '%s' "$out" | tail -5 | tr '\n' '|' | cut -c1-300)"
  _has_text "$out" 'fast path — no build' || cf "(b) the updater did not take the dist fast path: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"
  [ -f "$P/consumer/vendor/thing-v1.1.0.tar.gz" ] || cf "(b) the tarball was not vendored: $(ls "$P/consumer/vendor" 2>/dev/null | tr '\n' ' ')"
  finish "$L"
  teardown
}
