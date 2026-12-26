#!/usr/bin/env bash
# KIT-CLASS: MIXED — kit SHAPE (preflight → bump seam → annotated tag → push → optional publish); PROJECT version files, build command and policy (the config block below, shipped EMPTY but for the RELEASE_NOTES.md record). See process/EXTRACTION.md.
# scripts/release.sh — cut a release: preflight gates → version bump → annotated tag → push.
#
# A release is cut DELIBERATELY, LOCALLY, and with pure git — forge-agnostic, no
# forge CLI, no CI auto-tagging. Each tag `vX.Y.Z` is what a consumer pins.
#
# Exit status: 0 cut, or a dry run whose gates passed; 1 a gate or precondition refused; 2 a usage error.
#
# What a project declares (version files, build command, release policy) is the CONFIG BLOCK in this file. A real
# cut may also need KWT_REMOTE or RELEASE_REMOTE (where it pushes; default origin) and RELEASE_ROLE (the release
# commit's role tag): the file's header says each under PRODUCTION KNOBS.
#
#   ./scripts/release.sh 1.1.0             # bump to 1.1.0, tag v1.1.0
#   ./scripts/release.sh v1.1.0            # a leading "v" is accepted (same result)
#   ./scripts/release.sh 1.1.0 --dry-run   # run every preflight gate, then STOP (mutate nothing)
#   ./scripts/release.sh 1.1.0 --publish-only            # re-publish the dist branch for an ALREADY-CUT tag
#   ./scripts/release.sh 1.1.0 --publish-only --dry-run  # report that republish, push NOTHING
#   ./scripts/release.sh 1.1.0 --no-fetch  # DECLARE an offline cut: the remote is NOT consulted
#   ./scripts/release.sh --approve-shipped # re-record SHIP_MANIFEST (cuts nothing; with none declared and no file there, it WRITES a draft: release/shipped.sha256)
#
# WHAT IT DOES, in order (it ABORTS NONZERO on the first failure, BEFORE mutating
# anything — a red preflight changes no tracked file, ref or tag):
#
#   PREFLIGHT (read-only)
#     0. the target parses as X.Y.Z semver                     (else refuse)
#     1. the tag vX.Y.Z does not already exist                 (idempotency guard)
#     2. on the trunk, CLEAN, and AT $REMOTE/<trunk>'s TIP     (gate a)
#     3. ./scripts/verify.sh is green                          (gate b)
#     4. every gate declared in PREFLIGHT_GATES passes         (gate c; project-declared)
#     5. ./scripts/check-board.sh reports a clean board        (gate d)
#     6. EVERY document in RELEASE_DOCS has a "## [X.Y.Z]" section with more in it than headings  (gate e)
#        — one INDEPENDENT arm per document, each with its OWN refusal naming its
#          own file and what to write. A shared message leaves the author guessing
#          which file is missing a section; fail-fast, first-declared first.
#     7. no declared document's section HEADER DATE is older than the newest date
#        up to today written inside that section               (gate f)
#     8. SHIP_MANIFEST's paths hash as approved                (gate g)
#
#   THE SECTION DATE IS THE CUTTER'S — set it, here, at the cut. An un-cut section
#   carries a PLACEHOLDER date with no authority, and no issue landing into one may
#   edit it; the cutter writes the day the tag is actually taken. Gate f is what
#   enforces that: it refuses a header date earlier than something the section says
#   happened, naming both dates and the file. If it refuses, correct the HEADER —
#   never the measurement inside the body.
#
#   MUTATE (only once every gate above is green)
#     9. bump the version in every file declared in VERSION_FILES
#    10. one role-prefixed release commit, then an ANNOTATED tag vX.Y.Z — and then,
#        as NORMAL output while the run is healthy, the LOCAL-ONLY state and the
#        exact commands that finish the job, so a run killed before step 11 is not
#        read as released (`process/doctrine/fix-execution.md` § A.7).
#    11. push the commit + the tag to the remote
#    12. optionally PUBLISH the distribution branch (RELEASE_PUBLISH=true) — only
#        after BOTH pushes above succeed, so a publish failure can never make a
#        completed release look failed. A failure there prints that the RELEASE
#        SUCCEEDED, never rolls back the tag, and names `--publish-only` as the retry.
#    13. PRINT the release page's title and text, ready to paste; --dry-run prints them too. No forge
#        tool is called: where the project has a releases page, a person or an agent puts them there.
#
# TEST SEAMS (the self-test's, scripts/test/cases/release.sh; leave unset in real use):
#   RELEASE_TEST_ALLOW_STUB=1  THE MARKER THE TWO GATE-STUBBING SEAMS BELOW REQUIRE.
#                        Set by the self-test and by nothing else. Without it,
#                        supplying either command below is REFUSED before any gate runs.
#   RELEASE_VERIFY_CMD   overrides gate b's command (default: scripts/verify.sh)
#                        — requires RELEASE_TEST_ALLOW_STUB=1
#   RELEASE_BOARD_CMD    overrides gate d's command (default: scripts/check-board.sh)
#                        — requires RELEASE_TEST_ALLOW_STUB=1
#   RELEASE_BUILD_CMD    overrides the publish build command (see BUILD_COMMAND)
#   RELEASE_DIST_BRANCH  overrides the distribution branch name
#
# PRODUCTION KNOBS (NOT test seams — SET THESE IN REAL USE WHERE THEY APPLY):
#   KWT_REMOTE           the SHARED publication remote for every kit operation,
#                        this one included      (default: origin; a remote NAME)
#                        Set it if you work on a FORK: without it the board follows
#                        KWT_REMOTE and the release would publish somewhere else.
#   RELEASE_REMOTE       overrides KWT_REMOTE for the release push ONLY
#                        (default: whatever KWT_REMOTE is; may be a URL)
#   RELEASE_ROLE         commit role tag            (default: Architect)
#                        Set it if you NARROWED your role set and it does not contain
#                        Architect, or the cut's own commit is refused by your hook.
set -euo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"
# shellcheck source=lib/exit-trap.sh
. "$SCRIPT_DIR/lib/exit-trap.sh"
# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# The release commit declares its hat ($ROLE) for that commit alone: the commit guard refuses a
# commit with no declared hat.
# shellcheck source=lib/hat-file.sh
. "$SCRIPT_DIR/lib/hat-file.sh"
# A reader that closes our output (`| head -1`) must not stop a cut between its commit, its tag and its
# pushes: kwt_hold_output keeps every write below succeeding.
# shellcheck source=lib/hold-output.sh
. "$SCRIPT_DIR/lib/hold-output.sh"

# ═════════════════════════════════════════════════════════════════════════════
# CONFIG BLOCK — everything a project declares lives between here and the END
# marker. Nothing below the marker needs editing to adopt this script.
# ═════════════════════════════════════════════════════════════════════════════

# ── THE VERSION-BUMP SEAM ────────────────────────────────────────────────────
# One record per file that carries the version: "<path>|<line-prefix>|<quote>".
#   <path>        repo-relative.
#   <line-prefix> the literal text that begins the line, up to the version itself.
#                 It is used inside a sed `s|^…|` expression, so a prefix
#                 containing `|` or regex metacharacters must be escaped by you.
#   <quote>       the character the version is wrapped in — `"`, `'`, or EMPTY for
#                 a bare value (a plain VERSION file).
#
# EVERY declared file is bumped, and EVERY bump is VERIFIED by reading the file
# back before anything is committed. A format drift in one file would otherwise
# ship a HALF-BUMPED release; on a failed read-back the script restores every file
# it touched and aborts with no commit.
#
# SHIPPED EMPTY. With no records the script REFUSES: a release that tags a commit
# whose declared version nobody moved is a silent lie, and this frame will not
# pretend otherwise. If your project genuinely carries its version only in the tag,
# say so explicitly with VERSION_IN_TAG_ONLY=true below.
VERSION_FILES=(
  # A WORKED EXAMPLE (a library whose build config and package entry point each
  # state the version):
  #   "<build-config-file>|version = |\""
  #   "<src>/<package>/<entrypoint>|__version__ = |\""
)
# Set true ONLY if the tag is genuinely the single source of version truth.
VERSION_IN_TAG_ONLY=false

# ── EXTRA PREFLIGHT GATES (gate c) ───────────────────────────────────────────
# One record per project-specific gate: "<name>|<command…>". They run after
# verify.sh and before the board check, in declared order, read-only, and each
# aborts the cut on a non-zero exit.
#
# A WORKED EXAMPLE: a LIVE read-canary, for a project whose product is a client of a
# remote API, so a green offline suite cannot prove the API still answers. It SKIPS
# LOUDLY when its credentials are unset: a gate that can silently no-op must SAY so.
#
# THE EXAMPLE IS A WRAPPER SCRIPT, AND IT HAS TO BE. Gate (c) below runs your record
# with a DELIBERATE WORD-SPLIT and no `eval`, so a record is a command and its
# arguments — no shell quoting, and no `|`, which is the field separator. **A gate
# whose logic is more than "run this and read the status" is a script in your
# repository.** Its real job is the third state, COULD NOT RUN: it says "the
# credential is unset, so this proved nothing" and exits 0, instead of a false green
# or a hard failure that blocks a legitimate offline cut.
PREFLIGHT_GATES=(
  #   "live read-canary|./scripts/canary-live.sh"
  #
  #   …where that script is, in full:
  #       if [ -z "${CANARY_TOKEN:-}" ]; then
  #         echo "SKIP: live read-canary — CANARY_TOKEN unset; the canary did not run."
  #         exit 0
  #       fi
  #       exec <your live check>
)

# ── THE RELEASE DOCUMENTS (gates e + f) ──────────────────────────────────────
# One record per document that must carry a "## [X.Y.Z]" section for this cut:
# "<path>|<what to write when it is missing>". The second field becomes part of
# that document's OWN refusal message, so make it an instruction, not a label.
#
# SHIPPED WITH ONE: the notes the project's users read, whose shape and rules are the template's. The
# CHANGELOG.md record is optional, for a project that keeps a technical log for its builders: remove its "#".
# One arm each: a document without a gate arm of its own stops being maintained.
#
# THE RELEASE PAGE printed at the end is copied from the first document here whose name does not begin with
# CHANGELOG, or from the first when all do.
RELEASE_DOCS=(
  "RELEASE_NOTES.md|say in plain words what a user will notice in this version and what they must do; process/templates/RELEASE-NOTES.template.md is the file to start from and says how"
  # "CHANGELOG.md|list every technical change, with its ids"
)

# ── THE DISTRIBUTION BRANCH (step 12) — OFF by default. ──────────────────────
# A consumer-only endpoint: the forge-agnostic equivalent of a releases page. It
# carries ONLY the current release's artifact, whatever documents you list, and a
# generated README, so getting the project is
#
#     git clone --branch <dist> --depth 1 <url>
#
# instead of cloning the dev repo and building it. No source, no tests, no process
# docs, no scripts — the allowlist is the point.
#
# HISTORY POLICY: REPLACE. The orphan is rebuilt from nothing and force-pushed, so
# the branch is always ONE commit; the archive is the annotated tags (the source, no artifact) plus your
# changelog on the trunk. Anyone who made a FULL clone of the dist branch needs
# --force on their next pull; the documented consumer command is a fresh shallow clone.
RELEASE_PUBLISH=false
# The build command. It is handed an OUTPUT DIRECTORY as its LAST argument and is
# run with the TAG's tree as its working directory — never the working copy, so
# the distributed artifact is the one the tag reproduces. It is split on spaces and
# run, not read by a shell: a quote is a literal character, and ** in a glob is one
# directory level. Put anything but plain words in a script and name the script.
BUILD_COMMAND="${RELEASE_BUILD_CMD:-}"
# A glob, relative to the output directory, selecting the artifact to publish.
DIST_ARTIFACT_GLOB=""
# Documents copied out of the TAG's own tree, so they describe the artifact beside
# them: "<path-in-tag>|<name-on-the-dist-branch>". A tag predating one simply
# ships without it.
DIST_DOCS=(
)
# With no BUILD_COMMAND the manifest is the build, and its tarball is <stem>-vX.Y.Z.tar.gz (the tag): set the
# stem to the VENDORED_NAME the consumer updater (consumers/update_vendored.sh) is configured with;
# empty, it is this checkout's directory name. A document's name on the branch is that updater's
# `<VENDORED_NAME>-<LABEL>.md`.
DIST_ARTIFACT_NAME=""
DIST_BRANCH="${RELEASE_DIST_BRANCH:-dist}"

# ── WHAT LEAVES THE BUILDING (gate g) ────────────────────────────────────────
# A repo-relative path to a file of `<sha256>  <path>` lines — the paths this
# project INTENDS to ship, listed positively.
#
# WHY: with no BUILD_COMMAND, the only thing a project can hand anyone is THE
# REPOSITORY — and a repository built by this process holds the board: work cards,
# review notes, the running log, written to be candid. This seam says what may leave.
#
# SET IT AND THE MANIFEST IS THE BUILD. With BUILD_COMMAND empty and this set,
# the publish step tars exactly the manifest's paths out of the TAG's tree. With
# a BUILD_COMMAND, your artifact glob is already a positive allowlist and this
# seam is optional — but if you declare it, gate (g) checks it.
#
# THE HASHES ARE NORMALISED AGAINST YOUR OWN VERSION BUMP: gate (g) replaces the
# version value with a placeholder before hashing, using the SAME expression that
# performs the bump, and re-checks against a SIMULATED post-bump copy.
#
# TO REVIEW AND RE-RECORD: run this script with --approve-shipped (no version). Written
# without the `./scripts/` prefix on purpose: a comment line shaped like a usage example
# is read as one — the --help window and the self-test both anchor on the last such line.
SHIP_MANIFEST=""

# ═════════════════════════════════════════════════════════════════════════════
# END CONFIG BLOCK — the frame follows. Take it as-is.
# ═════════════════════════════════════════════════════════════════════════════

# --help renders the header's SYNOPSIS: the description plus every usage example, ending at
# the LAST usage example inside the header block — derived, never a literal range.
# THIS SCRIPT DOES NOT USE scripts/lib/usage.sh, ON PURPOSE: (1) that library prints to the
# last COMMENT line, and this header carries operator notes that are not help text; (2) this
# script sources only the few libraries named by the `. "$SCRIPT_DIR/lib/…"` lines at its top
# (derive them with grep). A sweep that unifies the header renderers must skip this one.
# THE SOURCE PATH IS RESOLVED ABSOLUTELY: this script `cd`s to the repo root first.
RELEASE_SRC="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
usage() {
  local src="$RELEASE_SRC" header_end window_end
  header_end=$(( $(grep -n -m1 -v '^#' "$src" | cut -d: -f1) - 1 ))
  window_end="$(sed -n "1,${header_end}p" "$src" \
    | grep -n '^#[[:space:]]\{1,\}\./scripts/release\.sh[[:space:]]' \
    | tail -1 | cut -d: -f1)"
  # START DERIVED — scripts/lib/usage.sh's rule, repeated here because this script does not
  # source it; the self-test holds the two identical in behaviour.
  local start
  start="$(awk 'NR<=12 && /EXTRACTION\.md/{print NR+1; exit}' "$src")"
  [ -n "$start" ] || start="$(awk 'NR<=12 && /KIT-CLASS:/{print NR+1; exit}' "$src")"
  [ -n "$start" ] || start=3
  # A KIT-DISPOSITION line is skipped; one that does not end in a full stop continues onto the comment
  # lines below it, up to and including the first that does.
  start="$(awk -v s="$start" 'NR<s{next} skip && !/^#/{skip=0} skip{if (/\.[[:space:]]*$/) skip=0; next} /^#[[:space:]]*KIT-DISPOSITION:/{if (!/\.[[:space:]]*$/) skip=1; next} {f=1; print NR; exit} END{if (!f) print s}' "$src")"
  sed -n "${start},${window_end:-9}p" "$src" | sed 's|^# \{0,1\}||'
}

# ── Arg parse ────────────────────────────────────────────────────────────────
# A usage request always succeeds, in any position, before any argument is interpreted
# (process/contracts/issue-creation.md § 3).
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
RAW_VERSION=""; DRY_RUN=false; PUBLISH_ONLY=false; NO_FETCH=false; APPROVE_SHIPPED=false
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --publish-only) PUBLISH_ONLY=true; shift ;;
    --no-fetch) NO_FETCH=true; shift ;;
    --approve-shipped) APPROVE_SHIPPED=true; shift ;;
    --apply) { echo "release.sh: there is no --apply — this script MUTATES by default, which is the"
               echo "            opposite of the archive sweeps. Use --dry-run to run every gate and STOP."
               echo "            NOTHING WAS WRITTEN."; } >&2
             exit 2 ;;   # exit-class: usage
    -*) echo "release.sh: unknown option '$1'" >&2; usage >&2; exit 2 ;;
    *) if [ -z "$RAW_VERSION" ]; then RAW_VERSION="$1"; shift
       else echo "release.sh: unexpected extra arg '$1'" >&2; exit 2; fi ;;   # exit-class: usage
  esac
done

if [ -z "$RAW_VERSION" ]; then
  # --approve-shipped CUTS NOTHING, so it takes no version.
  if [ "$APPROVE_SHIPPED" != true ]; then
    echo "release.sh: a target version is required (e.g. '1.1.0' or 'v1.1.0')." >&2
    usage >&2; exit 2
  fi
fi

# Every write from here on, the cut's and the publish's alike, goes through the drain: what the reader has
# not read is not shown, and the cut still completes.
kwt_hold_output

# THE PUBLICATION REMOTE: RELEASE_REMOTE (narrow, this push only) beats KWT_REMOTE (shared by
# every kit operation, and the fork recipe) beats origin.
# ONLY THE OVERRIDE MAY BE A URL: KWT_REMOTE is used as a remote NAME by the worktree
# machinery (refs/remotes/$KWT_REMOTE/HEAD), where a URL silently breaks trunk resolution.
REMOTE="${RELEASE_REMOTE:-${KWT_REMOTE:-origin}}"
ROLE="${RELEASE_ROLE:-Architect}"
# WHAT THE PERSON'S OWN GIT NEEDS on every push of the trunk or the tag this script makes or prints. Under push.recurseSubmodules=only a plain push
# publishes nothing and exits 0; `check` pushes, once the submodules' commits are on their remotes. Under push.followTags=true a push of the trunk that is
# refused still publishes the tag. The kit's one git turns that setting off, so what the person set is the last value but this one.
_rel_opts=""; [ "$(git config push.recurseSubmodules || true)" != only ] || _rel_opts="--recurse-submodules=check "
case "$(git config --get-all --type=bool push.followTags 2>/dev/null | sed '$d' | tail -n 1)" in true) _rel_opts="--no-follow-tags $_rel_opts" ;; esac

# ── SHIP-MANIFEST MACHINERY. Defined above every preflight: gate (g) needs it, and
#    --approve-shipped runs BEFORE the gates, on a dirty tree, because re-approving follows a
#    change to a shipped file.
#
# THE BUMP EXPRESSION HAS ONE AUTHORING SITE: gate (g) normalises the version out of a
# shipped file with the bump's own substitution, and two parsers of one config drift.
_bump_expr() {  # <line-prefix> <quote> <replacement>  → prints the sed expression
  local prefix="$1" q="$2" rep="$3"
  if [ -n "$q" ]; then
    printf 's|^%s%s[^%s]*%s|%s%s%s%s|' "$prefix" "$q" "$q" "$q" "$prefix" "$q" "$rep" "$q"
  elif [ -n "$prefix" ]; then
    # THIS ARM REWRITES THE REST OF THE LINE rather than a quoted value, and a normaliser
    # mirroring it must do the same or the two disagree about every file that uses it.
    printf 's|^%s.*|%s%s|' "$prefix" "$prefix" "$rep"
  else
    # No prefix AND no quote means "the line IS the version" (a plain VERSION file). The
    # pattern is deliberately narrow — a bare `s|^.*|…|` would rewrite EVERY line, which is a
    # destructive way to bump a one-line file and a catastrophic one to bump anything else.
    printf 's|^[0-9][^[:space:]]*[[:space:]]*$|%s|' "$rep"
  fi
}
_sha256_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  else return 1; fi
}
# A host with neither tool would hash every file to nothing, and a manifest checked there would match.
if { [ "$APPROVE_SHIPPED" = true ] || [ -n "$SHIP_MANIFEST" ]; } \
   && ! command -v shasum >/dev/null 2>&1 && ! command -v sha256sum >/dev/null 2>&1; then
  kit_refuse 1 sha256-tool-missing \
    "release.sh: neither shasum nor sha256sum is on this host, so the ship manifest cannot be hashed. Nothing was written." \
    "Next: install one of them (shasum comes with perl; sha256sum with coreutils), then re-run."
fi
_ship_manifest_paths() {
  grep -v '^[[:space:]]*#' "$REPO_ROOT/$SHIP_MANIFEST" 2>/dev/null \
    | awk 'NF{ sub(/^[[:space:]]*[^[:space:]]+[[:space:]]+/,""); print }'
}
_ship_recorded_hash() {  # <path> → the hash the manifest records for it
  grep -v '^[[:space:]]*#' "$REPO_ROOT/$SHIP_MANIFEST" 2>/dev/null \
    | KIT_SHIP_PATH="$1" awk '{ h=$1; l=$0; sub(/^[[:space:]]*[^[:space:]]+[[:space:]]+/,"",l); if (l==ENVIRON["KIT_SHIP_PATH"]) print h }' | head -1   # ENVIRON, never -v: -v reads a backslash in the path as an escape
}
_ship_hash() {  # <file-on-disk> <its-repo-relative-path> → sha256, version normalised out
  local f="$1" rel="$2" rec v_path v_rest prefix q tmp out
  tmp="$(mktemp)"; cp "$f" "$tmp"
  for rec in ${VERSION_FILES[@]+"${VERSION_FILES[@]}"}; do
    v_path="${rec%%|*}"; v_rest="${rec#*|}"
    [ "$v_rest" = "$rec" ] && continue
    # Only normalise the file the record is ABOUT. Applying every record to every file would
    # rewrite lines no bump would ever touch, and the hash would stop meaning anything.
    [ "$rel" = "$v_path" ] || continue
    prefix="${v_rest%%|*}"; q="${v_rest#*|}"; [ "$q" = "$v_rest" ] && q=""
    sed "$(_bump_expr "$prefix" "$q" '@@KIT-VERSION@@')" "$tmp" > "$tmp.n" && mv "$tmp.n" "$tmp"
  done
  out="$(_sha256_of "$tmp")"; rm -f "$tmp" "$tmp.n" 2>/dev/null || true; printf '%s' "$out"
}

# ── --approve-shipped: re-record what may leave, after a person has looked. ───
#
# The hash proves somebody re-approved AFTER the change, not that they read the diff; so the
# diffs are PRINTED rather than summarised: against the commit the last record names in its
# `# approved-at:` line, because a change that is committed or staged is no diff of the working tree.
_approved_at_line() {  # → the manifest's header line naming the commit this record was made at
  local sha; sha="$(git -C "$REPO_ROOT" rev-parse --verify -q HEAD 2>/dev/null || true)"
  [ -z "$sha" ] || printf '# approved-at: %s\n' "$sha"
}
if [ "$APPROVE_SHIPPED" = true ]; then
  if [ -z "$SHIP_MANIFEST" ]; then
    _as_out="release/shipped.sha256"
    # A list that is there may be somebody's, cut down and noted: a draft over it would put every tracked file back.
    if [ -e "$REPO_ROOT/$_as_out" ] || [ -L "$REPO_ROOT/$_as_out" ]; then
      kit_refuse 1 ship-manifest-draft-exists \
        "release.sh: SHIP_MANIFEST is empty and $_as_out is already there. A draft lists every tracked file, so writing one over it would lose what was deleted from it and noted in it. Nothing was written." \
        "Next: if that file is your list, set SHIP_MANIFEST=\"$_as_out\" in the config block and run  ./scripts/release.sh --approve-shipped  again: it re-records the files listed in it and adds none. For a fresh draft instead, delete the file and run the same command again."
    fi
    mkdir -p "$REPO_ROOT/$(dirname "$_as_out")"
    {
      echo "# What this project ships. One '<sha256>  <path>' line per file."
      echo "# GENERATED FROM EVERY TRACKED FILE AS A STARTING POINT — a draft, not an answer."
      echo "# DELETE EVERY LINE THAT MUST NOT LEAVE before setting SHIP_MANIFEST to this path."
      echo "# progress/ is listed below and is the thing to think hardest about: this process"
      echo "# fills it with candid review notes, by design."
      _approved_at_line
    } > "$REPO_ROOT/$_as_out"
    _as_n=0; _as_nl=0
    # `ls-files -z`: git C-quotes a name with a double quote, a backslash or a tab (and any non-ASCII one under the default setting), and a quoted
    # name fails the [ -f ] test below, so a draft that says it lists EVERYTHING would omit it. A name with a newline cannot be one manifest line.
    while IFS= read -r -d '' _as_f; do
      [ -n "$_as_f" ] || continue
      case "$_as_f" in *$'\n'*) _as_nl=$(( _as_nl + 1 )); continue ;; esac
      [ -f "$REPO_ROOT/$_as_f" ] || continue
      [ "$_as_f" = "$_as_out" ] && continue
      printf '%s  %s\n' "$(_ship_hash "$REPO_ROOT/$_as_f" "$_as_f")" "$_as_f" >> "$REPO_ROOT/$_as_out"
      _as_n=$(( _as_n + 1 ))
    done < <(git -C "$REPO_ROOT" ls-files -z)
    echo "release.sh: wrote a DRAFT manifest of $_as_n tracked file(s) to $_as_out."
    [ "$_as_nl" -eq 0 ] || echo "            $_as_nl tracked file(s) with a newline in the name are NOT listed: one manifest line cannot carry a newline."
    echo "            It lists EVERYTHING. Read it, delete what must not leave, then set"
    echo "            SHIP_MANIFEST=\"$_as_out\" in the config block. Nothing else was written."
    exit 0
  fi
  [ -f "$REPO_ROOT/$SHIP_MANIFEST" ] \
    || kit_refuse 1 ship-manifest-missing \
         "release.sh: SHIP_MANIFEST names '$SHIP_MANIFEST', which does not exist." \
         "Next: correct SHIP_MANIFEST in the config block, or clear it and run  ./scripts/release.sh --approve-shipped  to draft a manifest."
  _as_changed=0; _as_nodiff=0
  _as_show() { git -C "$REPO_ROOT" --no-pager diff --no-color --no-ext-diff --no-textconv "$1" ${_as_base:+"$_as_base"} -- "$_as_f"; }
  _as_base="$(sed -n 's/^# approved-at: \([0-9a-f]\{7,64\}\)$/\1/p' "$REPO_ROOT/$SHIP_MANIFEST" | head -1)"
  [ -z "$_as_base" ] || git -C "$REPO_ROOT" rev-parse --verify -q "$_as_base^{commit}" >/dev/null 2>&1 || _as_base=""
  while IFS= read -r _as_f; do
    [ -n "$_as_f" ] || continue
    if [ ! -f "$REPO_ROOT/$_as_f" ]; then echo "── GONE     $_as_f"; _as_changed=$(( _as_changed + 1 )); continue; fi
    if [ "$(_ship_recorded_hash "$_as_f")" != "$(_ship_hash "$REPO_ROOT/$_as_f" "$_as_f")" ]; then
      _as_changed=$(( _as_changed + 1 ))
      echo "── CHANGED  $_as_f"
      # As text whatever an attribute says of the file, but where the change holds a NUL: a binary file's bytes are not for a terminal.
      _as_how=--text; [ "$(_as_show --text | LC_ALL=C tr -dc '\000' | wc -c)" -eq 0 ] || _as_how=-p
      _as_diff="$(_as_show "$_as_how" || true)"
      [ -z "$_as_diff" ] || printf '%s\n' "$_as_diff" | sed 's/^/    /'
      if [ -z "$_as_diff" ] || grep '^Binary files .* differ$' <<< "$_as_diff" >/dev/null; then
        _as_nodiff=$(( _as_nodiff + 1 ))
        echo "    (no diff to show${_as_base:+ against $_as_base}: read it with  git log -p -- $_as_f , or open it if it is binary)"
      fi
    fi
  done <<EOF
$(_ship_manifest_paths)
EOF
  if [ "$_as_changed" -eq 0 ]; then
    echo "release.sh: no shipped file has changed since the manifest was approved. Nothing rewritten."
    exit 0
  fi
  _as_tmp="$(mktemp)"
  grep '^[[:space:]]*#' "$REPO_ROOT/$SHIP_MANIFEST" 2>/dev/null | grep -v '^# approved-at: ' > "$_as_tmp" || true
  _approved_at_line >> "$_as_tmp"
  while IFS= read -r _as_f; do
    [ -n "$_as_f" ] || continue
    [ -f "$REPO_ROOT/$_as_f" ] || continue
    printf '%s  %s\n' "$(_ship_hash "$REPO_ROOT/$_as_f" "$_as_f")" "$_as_f" >> "$_as_tmp"
  done <<EOF
$(_ship_manifest_paths)
EOF
  mv "$_as_tmp" "$REPO_ROOT/$SHIP_MANIFEST"
  echo
  echo "release.sh: re-recorded $_as_changed changed path(s) in $SHIP_MANIFEST."
  if [ "$_as_nodiff" -eq 0 ]; then
    echo "            THIS RECORDS THAT YOU RE-APPROVED, NOT THAT YOU READ. The diffs are above."
  else
    echo "            THIS RECORDS THAT YOU RE-APPROVED, NOT THAT YOU READ. No diff could be shown for $_as_nodiff"
    echo "            path(s) above: read each with  git log -p -- <path>, or open it if it is binary."
  fi
  exit 0
fi

# ── Preflight -1: A TEST-ONLY RELAXATION NEEDS ITS TEST-ONLY MARKER. ───────────
# (`self-test-harness.md` § 2.) The two seams below override gate b (verify.sh green) and
# gate d (the board is truthful), so unmarked they remove a gate rather than weaken it.
# finish-pr.sh carries the same refusal. Checked first, before anything is read or resolved.
if [ "${RELEASE_TEST_ALLOW_STUB:-}" != "1" ] \
   && { [ -n "${RELEASE_VERIFY_CMD:-}" ] || [ -n "${RELEASE_BOARD_CMD:-}" ]; }; then
  kit_refuse 1 gate-command-caller-supplied \
    "release.sh: refusing a caller-supplied gate command on the production release path." \
    "       RELEASE_VERIFY_CMD / RELEASE_BOARD_CMD override the two gates that decide" \
    "       whether this cut may happen — the verify gate and the board-truth gate — so" \
    "       an unmarked override does not weaken a gate, it removes one." \
    "       A gate command is not a setting: it is not read from the environment on this path." \
    "       NOTHING WAS WRITTEN." \
    "Next: unset RELEASE_VERIFY_CMD and RELEASE_BOARD_CMD and re-run. If a gate is genuinely wrong for this project," \
    "       change what it RUNS (verify.sh's GATES table, PREFLIGHT_GATES) rather than replacing the runner."
fi

# ── Preflight 0: the target parses as X.Y.Z semver ───────────────────────────
NUM="${RAW_VERSION#v}"                     # strip an optional leading "v"
TAG="v$NUM"
# Tested whole: `grep` reads lines, so `1.2.3<newline>x` would pass on its first line.
if { case "$NUM" in *$'\n'*) true ;; *) false ;; esac; } || ! printf '%s' "$NUM" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
  kit_refuse 1 version-not-semver \
    "release.sh: '$RAW_VERSION' is not an X.Y.Z semver version — refusing." \
    "Next: re-run with a version of the form X.Y.Z (a leading 'v' is accepted)."
fi
NUM_RE="${NUM//./\\.}"                      # dot-escaped for grep -E

# ── Resolve the trunk. Same three-step chain as the kanban worktree, and the last
#    link is READ FROM that library rather than re-typed here.
# A URL has no refs/remotes/<URL>/HEAD and nothing to set one on: it names its trunk by what it answers.
# A value that is no remote of this repository is a URL or a path only if it is shaped like one; anything else is a mistyped remote name, and reading it as
# a URL would go on to guess a trunk against a place that was never asked.
_REMOTE_IS_URL=false
if ! git remote get-url "$REMOTE" >/dev/null 2>&1; then
  case "$REMOTE" in
    *:*|/*|./*|../*|~*) _REMOTE_IS_URL=true ;;   # a name has no colon, so any value with one is a URL (scp-style `host:path`, with or without a user)
    *) _remotes="$(git remote | tr '\n' ' ')"
       _fix="correct RELEASE_REMOTE (or KWT_REMOTE) to one of those names, or add the remote:"
       [ -n "$_remotes" ] || { _remotes="none: this repository has no remote at all"; _fix="add the remote the release pushes to:"; }
       kit_refuse 1 release-remote-unknown \
         "release.sh: '$REMOTE' is not a remote of this repository, and it is not shaped like a URL or a path. Remotes here: $_remotes" \
         "Next: $_fix  git remote add $REMOTE <url>" ;;
  esac
fi
DEFAULT_BRANCH="$(git symbolic-ref --short "refs/remotes/$REMOTE/HEAD" 2>/dev/null | sed "s|^$REMOTE/||" || true)"
if [ -z "$DEFAULT_BRANCH" ] && [ "$_REMOTE_IS_URL" = true ] && [ "$NO_FETCH" != true ]; then
  DEFAULT_BRANCH="$(git ls-remote --symref "$REMOTE" HEAD 2>/dev/null | sed -n 's|^ref: refs/heads/\([^[:space:]]*\)[[:space:]]*HEAD$|\1|p' | head -1 || true)"
fi
if [ -z "$DEFAULT_BRANCH" ]; then
  DEFAULT_BRANCH="$(git config --get init.defaultBranch 2>/dev/null || true)"
  # STEP 2 IS A FALLBACK AND IT WARNS, like every link below the first: init.defaultBranch is
  # this machine's preference for new repositories, not what the remote calls its trunk.
  if [ -n "$DEFAULT_BRANCH" ]; then
    {
      echo "release.sh: the trunk came from STEP 2 of the chain — git config init.defaultBranch"
      echo "            ('$DEFAULT_BRANCH'), because $REMOTE/HEAD is not set. That is this MACHINE's"
      echo "            preference for new repositories, not what $REMOTE calls its trunk, and the"
      echo "            two are not required to agree. Settle it:"
      if [ "$_REMOTE_IS_URL" = true ]; then
        echo "              $REMOTE is a URL, so it has no HEAD to set: name it as a remote"
        echo "              (git remote add <name> $REMOTE; RELEASE_REMOTE=<name>), then:"
        echo "              git remote set-head <name> <your-trunk>"
        echo "            Where you control the bare side, set it there instead:"
      else
        echo "              git remote set-head $REMOTE <your-trunk>"
        echo "            NOT --auto: it asks the REMOTE for its HEAD, and in this state the remote"
        echo "            does not have a usable one — measured, it exits 1 with \"Cannot determine"
        echo "            remote HEAD\" against a bare repo whose HEAD names a branch nothing pushed."
        echo "            Where you control the bare side, set it there instead:"
      fi
      echo "              git -C <repo>.git symbolic-ref HEAD refs/heads/<your-trunk>"
    } >&2
  fi
fi
if [ -z "$DEFAULT_BRANCH" ]; then
  DEFAULT_BRANCH="$(sed -n 's/^KWT_TRUNK_LAST_RESORT="\${KWT_TRUNK_LAST_RESORT:-\([^}]*\)}"/\1/p' \
                      "$SCRIPT_DIR/lib/kanban-worktree.sh" 2>/dev/null | head -1)"
  {
    echo "release.sh: the trunk is a GUESS ('$DEFAULT_BRANCH') — neither $REMOTE/HEAD nor"
    echo "            init.defaultBranch is set. Cutting a release against a guessed trunk is"
    echo "            not something this script will do quietly. Settle it first:"
    if [ "$_REMOTE_IS_URL" = true ]; then
      echo "              git remote add <name> $REMOTE; git remote set-head <name> <your-trunk>; RELEASE_REMOTE=<name>"
    else
      echo "              git remote set-head $REMOTE <your-trunk>"
    fi
  } >&2
fi
[ -n "$DEFAULT_BRANCH" ] || kit_refuse 1 trunk-unresolvable \
  "release.sh: could not resolve a trunk name at all — refusing." \
  "Next: settle the trunk once:  git remote set-head $REMOTE <your-trunk>"

# Push by URL rather than by remote NAME: the throwaway repo the publish step
# builds has no remotes of its own.
DIST_REMOTE_URL="$(git -C "$REPO_ROOT" remote get-url "$REMOTE" 2>/dev/null || echo "$REMOTE")"

# ── The publish step, as a function so both the normal path and --publish-only
#    call exactly the same code.
# The config the publish step needs, checked on its own so a --dry-run refuses as the run would.
publish_configured() {
  if [ "$RELEASE_PUBLISH" != "true" ]; then
    echo "release.sh: publishing is not enabled for this project (RELEASE_PUBLISH=false in the config block)." >&2
    return 1
  fi
  # WITH NO BUILD, THE MANIFEST IS THE BUILD: the publish step tars exactly its paths out of
  # the TAG's tree.
  if [ -z "$BUILD_COMMAND" ] && [ -n "$SHIP_MANIFEST" ]; then
    :
  elif [ -z "$BUILD_COMMAND" ] || [ -z "$DIST_ARTIFACT_GLOB" ]; then
    echo "release.sh: RELEASE_PUBLISH is true but neither a build (BUILD_COMMAND + DIST_ARTIFACT_GLOB) nor a SHIP_MANIFEST is declared, so there is nothing this ritual can honestly publish." >&2
    return 1
  fi
  return 0
}

# A DIST_DOCS destination named README.md would be overwritten by the generated README.
_dist_docs_readme_clash() {  # → prints each source whose destination is README.md, any case
  local rec dst
  for rec in ${DIST_DOCS[@]+"${DIST_DOCS[@]}"}; do
    dst="$(printf '%s' "${rec#*|}" | tr '[:upper:]' '[:lower:]')"; dst="${dst#./}"
    [ "$dst" = "readme.md" ] && printf ' %s' "${rec%%|*}"
  done
  return 0
}
check_dist_docs_names() {
  local clash; clash="$(_dist_docs_readme_clash)"
  [ -z "$clash" ] || kit_refuse 1 dist-docs-readme-clash \
    "release.sh: DIST_DOCS sends$clash to README.md, the name of the distribution branch's generated README, which would silently replace it. Nothing was written." \
    "Next: give each a destination other than README.md (the second field of its DIST_DOCS record), then re-run."
}

# _publish_cleanup — remove the publish step's worktree and scratch. Never a bare prune: --publish-only runs before every
# gate, and in a renamed project the prune would drop the board worktree's registration with a commit only it holds.
_publish_cleanup() {
  [ -n "${_PUBLISH_WORK:-}" ] || return 0
  git -C "$REPO_ROOT" worktree remove --force "$_PUBLISH_WORK/tag" >/dev/null 2>&1 || true
  rm -rf "$_PUBLISH_WORK"; _PUBLISH_WORK=""
}

publish_dist() {
  local work tagtree distdir artifact rec src dst _pd_list _pd_beside
  publish_configured || return 1
  work="$(mktemp -d)" || { echo "release.sh: could not create a temp dir for the publish step." >&2; return 1; }
  _PUBLISH_WORK="$work"
  trap _publish_cleanup RETURN

  # Build AT THE TAG, never from the working tree. A detached worktree gets the
  # tag's tree without moving the operator's checkout.
  tagtree="$work/tag"
  git -C "$REPO_ROOT" worktree add --detach --quiet "$tagtree" "refs/tags/$TAG" \
    || { echo "release.sh: could not check out $TAG to build the distribution artifact." >&2; return 1; }

  # Braces are load-bearing: an unbraced `$TAG…` is read as a variable named `TAG…`,
  # which aborts under `set -u`.
  if [ -z "$BUILD_COMMAND" ]; then
    # THE PATHS AND THE MANIFEST ITSELF COME FROM THE TAG'S TREE, so a later edit cannot
    # change what gate (g) checked.
    mkdir -p "$work/out"
    artifact="$work/out/${DIST_ARTIFACT_NAME:-$(basename "$REPO_ROOT")}-${TAG}.tar.gz"
    [ -f "$tagtree/$SHIP_MANIFEST" ] \
      || { echo "release.sh: $TAG does not carry '$SHIP_MANIFEST', so what it may ship cannot be read from the tag." >&2; return 1; }
    _pd_list="$work/paths.txt"
    grep -v '^[[:space:]]*#' "$tagtree/$SHIP_MANIFEST" \
      | awk 'NF{ sub(/^[[:space:]]*[^[:space:]]+[[:space:]]+/,""); print }' > "$_pd_list"
    [ -s "$_pd_list" ] \
      || { echo "release.sh: the ship manifest at $TAG names no paths, so the tarball would be empty." >&2; return 1; }
    echo "── publish: taring $(wc -l < "$_pd_list" | tr -d ' ') declared path(s) out of ${TAG}…"
    ( cd "$tagtree" && tar -czf "$artifact" -T "$_pd_list" ) \
      || { echo "release.sh: could not build the tarball from the ship manifest at $TAG." >&2; return 1; }
  else
    echo "── publish: building at ${TAG}…"
    # shellcheck disable=SC2086  # deliberate word-split of the declared build command
    ( cd "$tagtree" && $BUILD_COMMAND "$work/out" ) >&2 \
      || { echo "release.sh: the build at $TAG failed." >&2; return 1; }
    # shellcheck disable=SC2086,SC2012
    artifact="$(ls "$work"/out/$DIST_ARTIFACT_GLOB 2>/dev/null | head -1 || true)"
    [ -n "$artifact" ] || { echo "release.sh: the build at $TAG produced nothing matching '$DIST_ARTIFACT_GLOB'." >&2; return 1; }
  fi

  distdir="$work/pub"
  mkdir -p "$distdir"
  cp "$artifact" "$distdir/"
  _pd_beside="    $(basename "$artifact")"
  for rec in ${DIST_DOCS[@]+"${DIST_DOCS[@]}"}; do
    src="${rec%%|*}"; dst="${rec#*|}"
    [ -f "$tagtree/$src" ] || continue
    case "$dst" in ''|*/) dst="$dst$(basename "$src")" ;; esac
    mkdir -p "$distdir/$(dirname "$dst")" && cp "$tagtree/$src" "$distdir/$dst" || continue
    _pd_beside="$_pd_beside"$'\n'"    $dst"
  done

  cat > "$distdir/README.md" <<EOF
# $TAG — distribution branch

The current release's artifact and its documents. Nothing else lives here.

$_pd_beside

This branch is REPLACED on every release (one commit, force-pushed) — clone it
with \`--depth 1\`. No older artifact is kept: a release's annotated tag holds the source
to build it from.
EOF

  # A FRESH repo rather than `git checkout --orphan` in this one: it starts with no
  # history at all, which IS the orphan property, and it cannot touch the operator's
  # branches or reflog if any step here fails.
  git -C "$distdir" init --quiet
  git -C "$distdir" symbolic-ref HEAD "refs/heads/$DIST_BRANCH"
  git -C "$distdir" add -A
  git -C "$distdir" \
      -c user.name="$(git -C "$REPO_ROOT" config user.name 2>/dev/null || echo release)" \
      -c user.email="$(git -C "$REPO_ROOT" config user.email 2>/dev/null || echo release@localhost)" \
      -c core.hooksPath=/dev/null \
      commit --quiet -m "[$ROLE] dist: $TAG"

  echo "── publish: force-pushing $DIST_BRANCH (single commit, replaces the previous)…"
  git -C "$distdir" push --quiet --recurse-submodules=no --force "$DIST_REMOTE_URL" "HEAD:refs/heads/$DIST_BRANCH" \
    || return 1
  return 0
}

# ── --publish-only: re-run JUST the publish for an ALREADY-CUT tag. ──────────
# The recovery path the publish-failure message names. It runs no preflight and mutates no
# version file, and it REQUIRES the tag to already exist (the inverse of preflight 1 below).
if [ "$PUBLISH_ONLY" = "true" ]; then
  if ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null 2>&1; then
    kit_refuse 1 publish-only-tag-missing \
      "release.sh: --publish-only needs tag $TAG to exist already; it does not." \
      "Next: cut the release first (./scripts/release.sh $NUM), or name a version whose tag exists."
  fi
  check_dist_docs_names
  # Above the gates means above the dry-run stop point, so this path honours --dry-run
  # itself; otherwise a rehearsal would force-push, possibly rolling the branch back. The
  # config is checked first, so the rehearsal refuses where the run would.
  if [ "$DRY_RUN" = "true" ]; then
    publish_configured || kit_refuse 1 publish-not-configured \
      "release.sh: --publish-only cannot run: the publish configuration is incomplete (see above)." \
      "Next: declare it in the config block as the message above names (RELEASE_PUBLISH=true, plus BUILD_COMMAND and DIST_ARTIFACT_GLOB or a SHIP_MANIFEST), then re-run."
    echo "(dry run) would: rebuild at $TAG and force-push $DIST_BRANCH to"
    echo "          $DIST_REMOTE_URL (one commit, REPLACING the current one)."
    echo "(dry run — nothing was pushed.)"
    exit 0
  fi
  if publish_dist; then
    echo "✓ Republished $DIST_BRANCH from $TAG."
    exit 0
  fi
  echo "release.sh: re-publishing $DIST_BRANCH from $TAG FAILED. The release itself is unaffected." >&2
  exit 1   # exit-class: internal
fi

# ── Preflight 1: the tag must not already exist (idempotency guard). ─────────
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null 2>&1; then
  kit_refuse 1 tag-exists \
    "release.sh: tag $TAG already exists — refusing (a version is cut once)." \
    "Next: cut the next version instead (re-run with a higher X.Y.Z); to republish this one, use --publish-only."
fi

# ── The version-bump seam must be DECLARED before anything else runs. ────────
if [ "${#VERSION_FILES[@]}" -eq 0 ] && [ "$VERSION_IN_TAG_ONLY" != "true" ]; then
  kit_refuse 1 version-files-undeclared \
    "release.sh: REFUSING — VERSION_FILES is empty and VERSION_IN_TAG_ONLY is not true." \
    "  Tagging a commit whose declared version nobody moved is a silent lie, and this frame" \
    "  will not pretend otherwise." \
    "Next: declare the file(s) that carry your version in the config block at the top of" \
    "  this script, or set VERSION_IN_TAG_ONLY=true if the tag is genuinely the only" \
    "  place the version lives."
fi

# ── Preflight 2 (gate a): on the trunk with a clean working tree. ────────────
CURRENT_BRANCH="$(git symbolic-ref --short HEAD 2>/dev/null || true)"
if [ "$CURRENT_BRANCH" != "$DEFAULT_BRANCH" ]; then
  kit_refuse 1 not-on-trunk \
    "release.sh: must run on the trunk ('$DEFAULT_BRANCH'); you are on '${CURRENT_BRANCH:-<detached>}'." \
    "Next: git switch $DEFAULT_BRANCH, then re-run."
fi
# Asked twice: as the project's .gitmodules has it, and for any submodule at another commit than the one recorded, which a setting can hide.
_rel_dirty="$( { git -c core.quotePath=off status --porcelain; git -c core.quotePath=off status --porcelain --ignore-submodules=dirty; } 2>/dev/null | sort -u )"
if [ -n "$_rel_dirty" ]; then
  kit_refuse 1 working-tree-dirty \
    "release.sh: working tree is not clean (a cut must be reproducible)." \
    "$_rel_dirty" \
    "Next: commit or stash the changes above, then re-run."
fi

echo "── release.sh preflight for $TAG (trunk: $DEFAULT_BRANCH, remote: $REMOTE)"
echo "   Not checked here: after a round of findings the PM owes the pre-cut sweep first (process/hygiene-checklist.md § Before a cut)."

# ── Preflight 2 (gate a), third check: HEAD IS THE PUBLISHED TRUNK'S TIP. ────
# (`contracts/release-ritual.md` § 2: the PUBLISHED trunk.) A clean checkout on the trunk can
# still be BEHIND the remote. The branch push would then be rejected, and the obvious recovery
# (`git pull --rebase`, then the printed tag push) would publish a tag on the pre-rebase
# commit, which is on no branch.
#
# THE OPERAND IS FETCH_HEAD, NOT refs/remotes/$REMOTE/$DEFAULT_BRANCH: a fetch BY URL
# (RELEASE_REMOTE may be one) returns 0 and leaves the tracking ref untouched, while every
# fetch writes FETCH_HEAD. `@{upstream}` may name a remote other than the one pushed to.
# THE EXIT STATUS DECIDES; the captured text is shown to the human and never parsed.
if [ "$NO_FETCH" = "true" ]; then
  {
    echo "[a] --no-fetch: THE REMOTE WAS NOT CONSULTED. $TAG may name a tree missing whatever has"
    echo "    landed on $REMOTE/$DEFAULT_BRANCH since this checkout last fetched. This is a DECLARED"
    echo "    offline cut, and it is in this transcript so it is not deniable afterwards."
  } >&2
else
  echo "[a] HEAD is $REMOTE/$DEFAULT_BRANCH's tip (fetching)..."
  # No timeout: POSIX has none, and inventing one would be a second policy nobody asked
  # for. A hung remote hangs HERE, which is safe — release-ritual.md § 2 guarantees a red
  # preflight changes no tracked file, ref or tag, so Ctrl-C costs nothing.
  if ! FETCH_ERR="$(git fetch "$REMOTE" "$DEFAULT_BRANCH" 2>&1 >/dev/null)"; then
    kit_refuse 1 remote-fetch-failed \
      "release.sh: could not fetch '$DEFAULT_BRANCH' from '$REMOTE' — refusing to cut $TAG." \
      "            THIS IS A FACT ABOUT THIS MACHINE'S ACCESS TO THE REMOTE, NOT ABOUT YOUR TREE." \
      "            It refuses rather than warns because a tag is the one act this ritual never" \
      "            rolls back, and an arm that degrades quietly is worth nothing when it matters." \
      "            git said:" \
      "$(printf '%s\n' "$FETCH_ERR" | sed 's/^/              /')" \
      "            NOTHING WAS WRITTEN." \
      "Next: either fix the remote, or DECLARE the offline cut:" \
      "              ./scripts/release.sh $NUM --no-fetch"
  fi
  REMOTE_TIP="$(git rev-parse --verify --quiet FETCH_HEAD || true)"
  LOCAL_TIP="$(git rev-parse HEAD)"
  if [ -z "$REMOTE_TIP" ]; then
    kit_refuse 1 remote-fetch-empty \
      "release.sh: the fetch of '$DEFAULT_BRANCH' from '$REMOTE' succeeded but named no commit —" \
      "            refusing to cut $TAG. Nothing was compared, so nothing is known." \
      "            NOTHING WAS WRITTEN." \
      "Next: check that '$REMOTE' has a '$DEFAULT_BRANCH' branch (git ls-remote $REMOTE $DEFAULT_BRANCH), then re-run."
  fi
  if [ "$LOCAL_TIP" != "$REMOTE_TIP" ]; then
    # THE REMEDY BRANCHES: `git pull --ff-only` is a no-op when you are ahead.
    if git merge-base --is-ancestor "$LOCAL_TIP" "$REMOTE_TIP" 2>/dev/null; then
      _tip_next="Next: BEHIND — the tag would name a tree missing what has already landed. Catch up:
              git pull --ff-only"
    elif git merge-base --is-ancestor "$REMOTE_TIP" "$LOCAL_TIP" 2>/dev/null; then
      _tip_next="Next: AHEAD — the tag would name commits nobody else has (the same state
            check-board.sh's [f1] arm reports). Publish them first:
              git push $_rel_opts$REMOTE HEAD:$DEFAULT_BRANCH
            'git pull --ff-only' will NOT clear this; it is a no-op here."
    else
      _tip_next="Next: DIVERGED — neither tip contains the other. Reconcile by hand (this script
            will not choose a history for you), then re-run."
    fi
    kit_refuse 1 head-not-remote-tip \
      "release.sh: HEAD is not $REMOTE/$DEFAULT_BRANCH's tip — refusing to cut $TAG." \
      "              HEAD                     $LOCAL_TIP" \
      "              $REMOTE/$DEFAULT_BRANCH  $REMOTE_TIP" \
      "            NOTHING WAS WRITTEN." \
      "$_tip_next"
  fi
fi

# ── Preflight 3 (gate b): verify.sh green. ───────────────────────────────────
# NOTE the invocation form ${VAR:-"quoted default"}: the default stays one word when the
# repo path contains a space, and a SET seam still word-splits a multi-word stub.
echo "[b] verify.sh (the project's gate runner)..."
if ${RELEASE_VERIFY_CMD:-"$SCRIPT_DIR/verify.sh"}; then :; else
  _rel_vrc=$?
  # Both reds refuse; exit 3 is the one whose cause is the environment, not the tree.
  if [ "$_rel_vrc" -eq 3 ]; then
    kit_refuse 1 verify-could-not-run \
      "release.sh: verify.sh COULD NOT RUN a gate (exit 3; none failed) — refusing to cut $TAG on an unmeasured gate." \
      "Next: fix what the gate needs to start (verify.sh's summary names it), then re-run."
  else
    kit_refuse 1 verify-failed \
      "release.sh: verify.sh FAILED — refusing to cut $TAG on a red gate." \
      "Next: fix what ./scripts/verify.sh reports (its summary names the failing gate), then re-run."
  fi
fi
[ -z "${RELEASE_VERIFY_CMD:-}" ] || echo "[b] verify.sh: STUB — a test-only command ran in its place; nothing was measured."

# ── Preflight 4 (gate c): the project's own extra gates, in declared order. ──
for rec in ${PREFLIGHT_GATES[@]+"${PREFLIGHT_GATES[@]}"}; do
  g_name="${rec%%|*}"; g_cmd="${rec#*|}"
  if [ "$g_name" = "$rec" ] || [ -z "$g_cmd" ]; then
    kit_refuse 1 preflight-gate-record-malformed \
      "release.sh: malformed PREFLIGHT_GATES record: '$rec' (expected \"<name>|<command…>\")." \
      "Next: rewrite the record in the config block as \"<name>|<command…>\"."
  fi
  echo "[c] $g_name..."
  # shellcheck disable=SC2086  # deliberate word-split of the declared command
  if ! $g_cmd; then
    kit_refuse 1 preflight-gate-failed \
      "release.sh: preflight gate '$g_name' FAILED — refusing to cut $TAG." \
      "Next: fix what '$g_name' reports (its command: $g_cmd), then re-run."
  fi
done

# ── Preflight 5 (gate d): the board is clean. check-board.sh exits 0 whatever it finds (2 only on a usage error), so
#    judge by its 'board-drift: clean' MARKER, not its exit code. Same quoted-
#    default invocation form as gate b, for the same spaced-path reason.
echo "[d] board-drift (check-board.sh)..."
board_out="$(${RELEASE_BOARD_CMD:-"$SCRIPT_DIR/check-board.sh"} 2>&1)" || true
if ! grep -q -- 'board-drift: clean' <<< "$board_out"; then
  kit_refuse 1 board-drift \
    "release.sh: check-board.sh reports drift — resolve it before cutting $TAG." \
    "$(printf '%s\n' "$board_out" | grep -E 'board-drift|⚠' || true)" \
    "Next: resolve the drift check-board.sh reports (./scripts/check-board.sh names each finding); a published commit that cannot be rewritten (an unprefixed subject, a generated trailer, a commit the rule never reached) is acknowledged with ./scripts/drift-ack.sh <sha> --role <Role> --reason \"<why>\", then re-run."
fi
# A clean verdict holds while commits are acknowledged: print each one, so a release never passes over them unseen.
board_acks="$(grep -F -- 'drift-acknowledged:' <<< "$board_out" || true)"
if [ -n "$board_acks" ]; then
  echo "[d] board-drift: clean, with drift acknowledged in progress/drift-acknowledged.tsv:"
  printf '%s\n' "$board_acks"
fi
[ -z "${RELEASE_BOARD_CMD:-}" ] || echo "[d] board-drift: STUB — a test-only command ran in its place; nothing was measured."

# ── Preflight 6 (gate e): every declared release document covers this version. ─
# The section's lines under its heading, HTML comments left out: what gate (e) counts and the release page copies.
# A comment is one that OPENS its line, as Markdown reads it, so a `<!--` quoted inside a sentence hides nothing.
# The section ends at the next `## [` heading, or at one that opens with X.Y.Z or vX.Y.Z, the older versions of a
# file that does not bracket them. Inside a code block nothing is a comment or a heading, but for `## [` and a digit:
# that ends the section there too (a page that quotes one is cut short), so a block never closed cannot run on.
_doc_section() {  # <document>
  # FOUR BACKSLASHES, as in gate (f): with two, awk receives `^## [1.1.0]`, a CHARACTER
  # CLASS, the heading never matches, and this gate refuses every release.
  # LC_ALL=C: a byte that is no UTF-8 stops some awks.
  LC_ALL=C awk -v num_re="^## \\\\[$NUM_RE\\\\]" '
    { sub(/\r$/, "") }
    inside && fence != "" && !/^## \[[0-9]/ {
      print; t = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", t)
      if (index(t, fence) == 1 && (t ~ /^`+$/ || t ~ /^~+$/)) fence = ""
      next
    }
    !hidden && /^## \[/ { if (inside) exit; if ($0 ~ num_re) { inside = 1; next } }
    !inside { next }
    !hidden && /^##[[:space:]]+[Vv]?[0-9]+\.[0-9]+\.[0-9]+/ { exit }
    !hidden && /^[[:space:]]*(([-*+]|[0-9]+[.)])[[:space:]]+)*(```+[^`]*|~~~+.*)$/ { match($0, /```+|~~~+/); fence = substr($0, RSTART, RLENGTH) }
    !hidden && /^[[:space:]]*<!--/ { hidden = 1 }
    hidden {
      if (!(i = index($0, "-->"))) next
      hidden = 0; $0 = substr($0, i + 3)
      if ($0 ~ /^[[:space:]]*$/) next
    }
    { print }
  ' "$REPO_ROOT/$1" 2>/dev/null
}
if [ "${#RELEASE_DOCS[@]}" -eq 0 ]; then
  echo "[e] RELEASE_DOCS is empty — no release document is gated. (Declare them in the"
  echo "    config block; a consumer-facing notes file that nothing enforces stops being"
  echo "    maintained by the second release.)"
fi
for rec in ${RELEASE_DOCS[@]+"${RELEASE_DOCS[@]}"}; do
  doc="${rec%%|*}"; what="${rec#*|}"
  if [ "$doc" = "$rec" ]; then
    kit_refuse 1 release-docs-record-malformed \
      "release.sh: malformed RELEASE_DOCS record: '$rec' (expected \"<path>|<what to write>\")." \
      "Next: rewrite the record in the config block as \"<path>|<what to write>\"."
  fi
  echo "[e] $doc has a ## [$NUM] section..."
  if ! LC_ALL=C grep -qE "^## \[$NUM_RE\]" "$REPO_ROOT/$doc" 2>/dev/null; then
    _doc_why="has no '## [$NUM]' section"; _doc_do="add"; _doc_else=""
    [ -f "$REPO_ROOT/$doc" ] || { _doc_why="does not exist, so it has no '## [$NUM]' section"
                                  _doc_do="create the file and add"
                                  _doc_else=" If you keep these notes in another file, name that file in RELEASE_DOCS, in this script's config block; if this project wants no such notes, delete that row there."; }
    kit_refuse 1 release-doc-section-missing \
      "release.sh: $doc $_doc_why — refusing to tag an undocumented version." \
      "Next: $_doc_do the heading '## [$NUM] — $(date +%Y-%m-%d)' (the day you cut) above any older version's. Under it, ${what}. Commit and push it, then re-run.$_doc_else"
  fi
  # AND THE SECTION HAS CONTENT: a heading over a placeholder, a TODO, other headings or nothing is refused.
  # Placeholders are recognised by shape (<angle brackets>, EXTRACTION.md's blanks convention).
  # Whether the notes are TRUE is not gateable; that is a human pass before the cut.
  doc_body="$(_doc_section "$doc" | LC_ALL=C awk '
    {
      line = $0
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
      if (line == "") next
      if (line ~ /^#+([[:space:]]|$)/) next   # a heading: what stands under it is the content
      if (line ~ /^(---+|\*\*\*+|___+)$/) next   # a rule between two versions
      if (line ~ /^<.*>$/) next              # an angle-bracket placeholder
      if (line ~ /^[-*+][[:space:]]*$/) next # an empty bullet
      if (line ~ /^[-*+][[:space:]]*<.*>$/) next
      if (toupper(line) ~ /^(TODO|TBD|N\/A|NONE|WIP)[[:punct:]]*$/) next
      n++
    }
    END { print n+0 }
  ')"
  if [ "${doc_body:-0}" -eq 0 ]; then
    kit_refuse 1 release-doc-section-empty \
      "release.sh: ${doc}'s '## [$NUM]' section is EMPTY — nothing stands under it but headings or placeholders. The heading being there is not the notes being there." \
      "Next: under that heading, ${what}. For a tiny release one sentence, with no other heading, is enough. Commit and push it, then re-run."
  fi
done

# ── Preflight 7 (gate f): the section HEADER DATE is not older than its own body.
# One-directional on purpose: an OLDER date in the body is ordinary (a measurement
# taken weeks ago, a superseded ruling), and only a date the header cannot yet have
# known about is a defect. A date AFTER today (this host's, as the header the gate (e)
# refusal prints is) is a deadline the notes give their reader, not a change, and is not
# compared. Only the TARGET section is read, as gate (e) reads it: an HTML comment that opens
# its line is left out, one that starts mid-line is read. History is not swept, and a later
# section's dates are not this cut's business.
for rec in ${RELEASE_DOCS[@]+"${RELEASE_DOCS[@]}"}; do
  doc="${rec%%|*}"
  echo "[f] ${doc}'s [$NUM] header date is not older than its own content..."
  # The heading line first, then the lines under it.
  verdict="$({ LC_ALL=C grep -m1 -E "^## \[$NUM_RE\]" "$REPO_ROOT/$doc"; _doc_section "$doc"; } 2>/dev/null | LC_ALL=C awk -v today="$(date +%Y-%m-%d)" '
    NR == 1 {
      if (match($0, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) { header = substr($0, RSTART, RLENGTH) }
      next
    }
    {
      line = $0
      while (match(line, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
        found = substr(line, RSTART, RLENGTH)
        if (found <= today && found > newest) { newest = found }
        line = substr(line, RSTART + RLENGTH)
      }
    }
    END { print header "\t" newest }
  ')"
  header_date="${verdict%%$'\t'*}"
  newest_date="${verdict##*$'\t'}"
  # A MISSING HEADER DATE IS A REFUSAL, NOT A SKIP: nothing in the kit stamps that date, so
  # a dateless heading is the state a real cut reaches.
  if [ -z "$header_date" ]; then
    kit_refuse 1 release-doc-date-missing \
      "release.sh: ${doc}'s '## [$NUM]' heading carries NO DATE, so this gate cannot order it against its own content — and nothing in the kit writes that date for you." \
      "Next: add it to the heading as '## [$NUM] — YYYY-MM-DD' (the day you cut), then re-run."
  fi
  if [ -n "$newest_date" ] && [ "$header_date" \< "$newest_date" ]; then
    kit_refuse 1 release-doc-date-before-content \
      "release.sh: ${doc}'s '## [$NUM]' header date is $header_date, but the section itself carries $newest_date — a release dated before the changes it contains." \
      "Next: the section DATE is the CUTTER'S: set the header to the day you cut (at least $newest_date), then re-run."
  fi
done

# ── THE RELEASE PAGE, read here so that nothing after the push can fail on it. ──
PAGE_DOC=""; PAGE_TITLE=""; PAGE_TEXT=""
for rec in ${RELEASE_DOCS[@]+"${RELEASE_DOCS[@]}"}; do
  doc="${rec%%|*}"
  [ -n "$PAGE_DOC" ] || PAGE_DOC="$doc"
  case "${doc##*/}" in [Cc][Hh][Aa][Nn][Gg][Ee][Ll][Oo][Gg]*) : ;; *) PAGE_DOC="$doc"; break ;; esac
done
if [ -n "$PAGE_DOC" ]; then
  _pg_date="$(LC_ALL=C grep -m1 -E "^## \[$NUM_RE\]" "$REPO_ROOT/$PAGE_DOC" | LC_ALL=C grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | awk -F- '
    { split("January February March April May June July August September October November December", m, " ")
      if (NR == 1) { if (($2 + 0) in m) print $3 + 0, m[$2 + 0], $1; else print $0 } }')"
  PAGE_TITLE="$TAG ($_pg_date)"
  PAGE_TEXT="$(_doc_section "$PAGE_DOC" | LC_ALL=C awk 'NF { on = 1 } on')"   # $( ) drops the blank lines after it
  # A line that is one <blank of several words>, outside a code block: a link or an HTML tag has no such shape.
  _pg_blank="$(printf '%s\n' "$PAGE_TEXT" | LC_ALL=C awk '
    /^[[:space:]]*(([-*+]|[0-9]+[.)])[[:space:]]+)*(```|~~~)/ { code = !code }
    code || found { next }
    { gsub(/^[[:space:]]+|[[:space:]]+$/, "") }
    /^([-*+] +)?<[A-Za-z][^<>=\/]* [^<>=]*[^<>=\/]>$/ && !/<details / { print; found = 1 }')"
  [ -z "$_pg_blank" ] || echo "⚠ $PAGE_DOC still has a blank to fill in: $_pg_blank. This does not stop the release."
fi
print_release_page() {
  [ -n "$PAGE_DOC" ] || return 0
  echo
  echo "── the release page: where the project has a releases page, paste this there (copied from $PAGE_DOC)"
  printf 'Title: %s\n\n%s\n' "$PAGE_TITLE" "$PAGE_TEXT"
  echo "── end of the release page"
}
# README.md's "What's new" names the newest version. A README is the project's own, so this warns and never refuses.
if [ -f "$REPO_ROOT/README.md" ]; then
  _rm_old="$(LC_ALL=C awk -v num="$NUM" '
    /^#+[[:space:]]/ {
      match($0, /^#+/); if (on && RLENGTH <= on) exit
      if (!on && tolower($0) ~ /what[^a-z]+s new/) on = RLENGTH
    }
    on { while (match($0, /[0-9]+\.[0-9]+\.[0-9]+/)) { v = substr($0, RSTART, RLENGTH); $0 = substr($0, RSTART + RLENGTH)
           if (v == num) same = 1; else if (first == "") first = v } }
    END { if (!same) print first }
  ' "$REPO_ROOT/README.md")"
  [ -z "$_rm_old" ] || echo "⚠ README.md's \"What's new\" names $_rm_old, not $NUM. This does not stop the release: correct it in a commit, before the cut or after it."
fi

# ── Preflight 8 (gate g): WHAT LEAVES THE BUILDING. ──────────────────────────
# Runs BEFORE any mutation, against the state the ritual WILL produce (the bump is simulated):
# a check at the tag could only report an irreversible step already taken.
[ "$RELEASE_PUBLISH" != "true" ] || check_dist_docs_names
if [ -z "$SHIP_MANIFEST" ]; then
  # THE ONE CONFIGURATION THIS REFUSES: publishing ON with no build, so the repository itself
  # would ship and nothing says what of it may leave. A build's DIST_ARTIFACT_GLOB is already
  # a positive allowlist.
  if [ "$RELEASE_PUBLISH" = "true" ] && [ -z "$BUILD_COMMAND" ]; then
    kit_refuse 1 ship-manifest-undeclared \
      "release.sh: REFUSING — RELEASE_PUBLISH is true, there is no BUILD_COMMAND, and" \
      "            SHIP_MANIFEST is empty. In that configuration the only thing this" \
      "            ritual can publish is your repository, and nothing declares what of" \
      "            it may leave — including progress/, which this process fills with" \
      "            candid review notes by design." \
      "            Nothing was written." \
      "" \
      "Next: declare what ships, in three steps:" \
      "              1. draft the list:   ./scripts/release.sh --approve-shipped" \
      "              2. read it, and delete every path that must not leave" \
      "              3. set SHIP_MANIFEST to that file's path in the config block"
  fi
  echo "  gate (g): no SHIP_MANIFEST declared — NOTHING was checked about what leaves. Publishing is $RELEASE_PUBLISH; the build is ${BUILD_COMMAND:-(none)}."
else
  [ -f "$REPO_ROOT/$SHIP_MANIFEST" ] \
    || kit_refuse 1 ship-manifest-missing \
         "release.sh: SHIP_MANIFEST names '$SHIP_MANIFEST', which does not exist. Nothing was written." \
         "Next: correct SHIP_MANIFEST in the config block, or clear it and run  ./scripts/release.sh --approve-shipped  to draft a manifest."
  _g_n=0; _g_missing=""; _g_changed=""; _g_self=""; _g_docs=""
  while IFS= read -r _g_path; do
    [ -n "$_g_path" ] || continue
    _g_n=$(( _g_n + 1 ))
    [ "$_g_path" = "$SHIP_MANIFEST" ] && _g_self="$_g_path"
    if [ ! -f "$REPO_ROOT/$_g_path" ]; then _g_missing="$_g_missing $_g_path"; continue; fi
    [ "$(_ship_recorded_hash "$_g_path")" = "$(_ship_hash "$REPO_ROOT/$_g_path" "$_g_path")" ] \
      || _g_changed="$_g_changed $_g_path"
  done <<EOF
$(_ship_manifest_paths)
EOF

  # ── INSTRUMENT CHECK: a manifest that named nothing would satisfy every arm below.
  [ "$_g_n" -gt 0 ] \
    || kit_refuse 1 ship-manifest-empty \
         "release.sh: SHIP_MANIFEST '$SHIP_MANIFEST' lists no paths, so gate (g) would certify an empty set. Nothing was written." \
         "Next: list the paths that ship (draft them with  ./scripts/release.sh --approve-shipped)."
  [ -z "$_g_self" ] \
    || kit_refuse 1 ship-manifest-lists-itself \
         "release.sh: the ship manifest lists ITSELF ('$_g_self'). Its own hash cannot be known while it is being written, so the entry is either wrong or a loop. Nothing was written." \
         "Next: delete that line from the manifest."
  [ -z "$_g_missing" ] \
    || kit_refuse 1 ship-manifest-path-missing \
         "release.sh: the ship manifest names path(s) that do not exist:$_g_missing. A manifest describing a tree you do not have describes nothing. Nothing was written." \
         "Next: delete those lines from the manifest, or restore the files they name."

  # DIST_DOCS MUST BE INSIDE THE MANIFEST, or "what ships" has two definitions and they will
  # diverge — the same defect as a second parser, one directory over.
  for _g_rec in ${DIST_DOCS[@]+"${DIST_DOCS[@]}"}; do
    _g_src="${_g_rec%%|*}"
    _ship_manifest_paths | grep -xF "$_g_src" >/dev/null || _g_docs="$_g_docs $_g_src"
  done
  [ -z "$_g_docs" ] \
    || kit_refuse 1 dist-docs-outside-manifest \
         "release.sh: DIST_DOCS names path(s) the ship manifest does not:$_g_docs. Two declarations of what ships is one too many. Nothing was written." \
         "Next: add those paths to the ship manifest (./scripts/release.sh --approve-shipped records them), or remove them from DIST_DOCS."

  [ -z "$_g_changed" ] \
    || kit_refuse 1 shipped-files-changed \
         "release.sh: shipped file(s) have changed since the manifest was approved:$_g_changed" \
         "            The version bump is NOT the cause — it is normalised out before hashing." \
         "            Nothing was written." \
         "Next: review the diffs and re-record:  ./scripts/release.sh --approve-shipped"

  # ── AND AGAINST THE STATE THE TAG WILL CARRY, not only the one on disk. The bump is applied
  #    to a COPY of each shipped version file and the hash re-taken; if normalisation and the
  #    bump disagree by so much as a character, that surfaces HERE, in preflight, rather than
  #    at the tag where the only remedy is a force-push.
  for _g_rec in ${VERSION_FILES[@]+"${VERSION_FILES[@]}"}; do
    _g_path="${_g_rec%%|*}"; _g_rest="${_g_rec#*|}"
    [ "$_g_rest" = "$_g_rec" ] && continue
    _ship_manifest_paths | grep -xF "$_g_path" >/dev/null || continue
    _g_pre="${_g_rest%%|*}"; _g_q="${_g_rest#*|}"; [ "$_g_q" = "$_g_rest" ] && _g_q=""
    _g_tmp="$(mktemp)"
    sed "$(_bump_expr "$_g_pre" "$_g_q" "$NUM")" "$REPO_ROOT/$_g_path" > "$_g_tmp"
    if [ "$(_ship_hash "$_g_tmp" "$_g_path")" != "$(_ship_hash "$REPO_ROOT/$_g_path" "$_g_path")" ]; then
      rm -f "$_g_tmp"
      kit_refuse 1 simulated-bump-mismatch \
        "release.sh: SIMULATED BUMP MISMATCH on '$_g_path' — normalising the version out of the post-bump file does not reproduce the pre-bump hash, so gate (g) and the bump disagree about what the version IS in that file. This would have wedged the cut at the tag. Nothing was written." \
        "Next: correct the VERSION_FILES record for '$_g_path' so its line-prefix and quote match the line that carries the version, then re-run."
    fi
    rm -f "$_g_tmp"
  done
  echo "  gate (g): $_g_n shipped path(s) match the manifest — normalised against VERSION_FILES with the bump's own expression, and re-checked against a simulated post-bump tree"
fi

echo "── preflight: all gates green ✓"

# ── Dry run stops here — mutate NOTHING. ─────────────────────────────────────
if [ "$DRY_RUN" = "true" ]; then
  echo
  echo "(dry run) would: bump ${#VERSION_FILES[@]} version file(s) → $NUM, commit as"
  echo "          '[$ROLE] release: $TAG …', tag $TAG (annotated), push to $REMOTE."
  [ "$RELEASE_PUBLISH" = "true" ] && echo "          …then publish the $DIST_BRANCH branch."
  print_release_page
  echo "(dry run — nothing was changed.)"
  exit 0
fi

# ── MUTATE. Every gate is green; from here we bump, commit, tag, push. ───────
# THE WHOLE WINDOW FROM `git add` TO THE COMMIT IS GUARDED. The commit runs the project's
# commit-msg hook (likeliest rejection: `kit-init --roles` narrowed the set and RELEASE_ROLE is
# outside it), and a rejection, a signal or any other nonzero there would leave the version
# files rewritten, staged and uncommitted. The trap below restores them.
BUMPED=()
_MUTATE_ARMED=false

# RESTORE ORDER IS reset-THEN-checkout: once `git add` has staged the bump, `git checkout --
# <path>` restores FROM THE INDEX, which is the bumped content.
_release_restore_bumped() {
  local p
  [ "${#BUMPED[@]}" -gt 0 ] || return 0
  git -C "$REPO_ROOT" reset -q -- ${BUMPED[@]+"${BUMPED[@]}"} >/dev/null 2>&1 || true
  for p in ${BUMPED[@]+"${BUMPED[@]}"}; do
    git -C "$REPO_ROOT" checkout -- "$p" >/dev/null 2>&1 || true
  done
}

# Fires on ANY exit while armed — a failed commit, a signal, a caller's timeout. Disarmed
# the moment the release commit exists, because from then on the recovery block below is
# the correct account and undoing the commit is the operator's call, not this trap's.
_release_mutate_abort() {
  [ "$_MUTATE_ARMED" = true ] || return 0
  _MUTATE_ARMED=false
  # A signal is acted on only when the command it interrupted returns, so the commit may exist.
  if [ "$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null)" != "$_PRE_RELEASE_HEAD" ]; then
    _release_commit_exists_note
    return 0
  fi
  {
    echo ""
    echo "release.sh: ABORTED between the version bump and the release commit."
    echo "            Restoring every file this run rewrote; NOTHING was committed,"
    echo "            tagged or pushed."
    echo "            The commit-msg hook is the likeliest cause: this script commits as"
    echo "            '[$ROLE]', and a project that narrowed its role set (kit-init --roles)"
    echo "            leaves that tag outside the hook's alternation. Set RELEASE_ROLE to a"
    echo "            role your hook accepts, or widen the set."
  } >&2
  _release_restore_bumped
}
_release_commit_exists_note() {
  {
    echo ""
    echo "release.sh: STOPPED by a signal; the release commit exists in THIS clone and is not undone."
    echo "            Nothing past it is certain: check 'git status', 'git tag -l $TAG' and"
    echo "            'git ls-remote $REMOTE'. Next: to finish the cut run, as needed,"
    echo "              git tag -a $TAG -m $TAG"
    echo "              git push $_rel_opts$REMOTE HEAD:$DEFAULT_BRANCH"
    echo "              git push $_rel_opts$REMOTE $TAG"
    if [ "$RELEASE_PUBLISH" = "true" ]; then
      echo "              ./scripts/release.sh $NUM --publish-only     (the $DIST_BRANCH copy, once both are pushed)"
    fi
    echo "            To abandon it while nothing is pushed: git tag -d $TAG; git reset --keep HEAD~1"
  } >&2
}
# A handler that RETURNS lets bash resume the next command, so a signalled cut would go on to commit,
# tag and push. This one exits: the abort, then the status the shell would have reported.
_release_signalled() {  # <exit status>
  if [ "$_MUTATE_ARMED" != true ]; then
    if [ "$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null)" != "$_PRE_RELEASE_HEAD" ]; then
      _release_commit_exists_note
    elif [ "${#BUMPED[@]}" -gt 0 ] || [ -n "${v_path:-}" ]; then
      # Still in the bump loop: the file in flight is not in BUMPED yet.
      _release_restore_bumped
      [ -z "${v_path:-}" ] || git -C "$REPO_ROOT" checkout -- "$v_path" >/dev/null 2>&1 || true
      echo "release.sh: STOPPED by a signal during the version bump; every file this run rewrote was restored and nothing was committed, tagged or pushed. Next: re-run ./scripts/release.sh $NUM." >&2
    fi
  fi
  # An exit inside publish_dist skips its RETURN trap, so its temp worktree is removed here.
  _publish_cleanup
  _release_mutate_abort
  exit "$1"   # exit-class: internal
}
_PRE_RELEASE_HEAD="$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null)"
kit_on_exit '_release_mutate_abort'
trap '_release_signalled 129' HUP
trap '_release_signalled 130' INT
trap '_release_signalled 143' TERM
bump_one() {  # <path> <line-prefix> <quote>
  local f="$REPO_ROOT/$1" prefix="$2" q="$3" tmp expr
  [ -f "$f" ] || { echo "release.sh: VERSION_FILES names '$1', which does not exist." >&2; return 1; }
  # ONE AUTHORING SITE, shared with gate (g)'s normaliser — see _bump_expr's own note.
  expr="$(_bump_expr "$prefix" "$q" "$NUM")"
  tmp="$(mktemp)"
  # `cp -p` FIRST: mktemp makes the file 0600, so a bare `mv` over the target reset its mode and dropped the exec bit git
  # records for a version file that is a script. The copy carries the target's mode; `sed >` then rewrites its content and
  # leaves the mode alone, and the `mv` stays one atomic rename.
  cp -p "$f" "$tmp" && sed "$expr" "$f" > "$tmp" && mv "$tmp" "$f" || { rm -f "$tmp"; return 1; }
  # READ IT BACK: the only way to tell "sed matched" from "sed silently matched nothing".
  grep -qF "${prefix}${q}${NUM}${q}" "$f"
}

if [ "$VERSION_IN_TAG_ONLY" != "true" ]; then
  echo "── bumping version → $NUM in ${#VERSION_FILES[@]} file(s)"
  for rec in "${VERSION_FILES[@]}"; do
    v_path="${rec%%|*}"; v_rest="${rec#*|}"; v_prefix="${v_rest%%|*}"; v_quote="${v_rest#*|}"
    [ "$v_rest" != "$rec" ] || kit_refuse 1 version-files-record-malformed \
      "release.sh: malformed VERSION_FILES record: '$rec' (expected \"<path>|<line-prefix>|<quote>\")." \
      "Next: rewrite the record in the config block as \"<path>|<line-prefix>|<quote>\"."
    [ "$v_quote" = "$v_rest" ] && v_quote=""
    if bump_one "$v_path" "$v_prefix" "$v_quote"; then
      BUMPED+=("$v_path")
      echo "   ✓ $v_path"
    else
      _release_restore_bumped
      git -C "$REPO_ROOT" checkout -- "$v_path" >/dev/null 2>&1 || true
      _MUTATE_ARMED=false   # this path prints its own account; do not print the trap's too
      kit_refuse 1 version-bump-failed \
        "release.sh: the bump did not apply cleanly to '$v_path' — every file touched was restored, no commit made." \
        "Next: correct the VERSION_FILES record for '$v_path' so its line-prefix and quote match the line that carries the version, then re-run."
    fi
  done
  # ARM IT HERE, not earlier: before this point nothing is staged and the loop's own
  # restore is sufficient. From here to the commit is the unprotected window.
  _MUTATE_ARMED=true
  git add -- "${BUMPED[@]}"
fi

COMMIT_MSG="[$ROLE] release: $TAG — bump version to $NUM + annotated tag"
if [ "$VERSION_IN_TAG_ONLY" = "true" ]; then
  COMMIT_MSG="[$ROLE] release: $TAG — annotated tag (the version lives in the tag)"
  env "$KIT_HAT_ENV=$ROLE" git commit --allow-empty -m "$COMMIT_MSG" --quiet
else
  env "$KIT_HAT_ENV=$ROLE" git commit -m "$COMMIT_MSG" --quiet
fi
# THE COMMIT EXISTS: disarm. From here the recovery block below is the correct account,
# and undoing a real commit is the operator's decision rather than a trap's.
_MUTATE_ARMED=false
RELEASE_SHA="$(git rev-parse --short HEAD)"
echo "── release commit: $RELEASE_SHA — \"$COMMIT_MSG\""

git tag -a "$TAG" -m "$TAG"
echo "── annotated tag $TAG created."

# ── THE RECOVERY IS PRINTED AS NORMAL OUTPUT, HERE, WHILE THE RUN IS HEALTHY
#    (`process/doctrine/fix-execution.md` § A.7): a run killed after this point runs no failure
#    branch, and the two lines above do not say LOCAL. Every command it names is safe to
#    re-run; re-running THIS SCRIPT is not (preflight 1 refuses the existing tag), so it says so.
{
  echo
  echo "── LOCAL ONLY. NOTHING IS PUSHED YET, so $TAG IS NOT RELEASED."
  echo "   The bump, release commit $RELEASE_SHA and annotated tag $TAG exist in THIS"
  echo "   clone and nowhere else; $REMOTE has none of them. If this run stops here —"
  echo "   killed, timed out, disconnected — finish it with exactly these commands:"
  echo "     git push $_rel_opts$REMOTE HEAD:$DEFAULT_BRANCH"
  echo "     git push $_rel_opts$REMOTE $TAG"
  if [ "$RELEASE_PUBLISH" = "true" ]; then
    echo "     ./scripts/release.sh $NUM --publish-only     (step 12, the $DIST_BRANCH copy)"
  fi
  echo "   Each is safe to re-run. RE-RUNNING THIS SCRIPT IS NOT — it refuses now that"
  echo "   $TAG exists. To abandon the cut instead, undo the two local acts:"
  echo "     git tag -d $TAG && git reset --keep HEAD~1"
  echo
}

echo "── pushing commit + tag to $REMOTE/$DEFAULT_BRANCH..."
# The tag has its own push, after the trunk took the commit.
if ! git push $_rel_opts"$REMOTE" "HEAD:$DEFAULT_BRANCH"; then
  echo "release.sh: pushing the release commit FAILED. The commit + tag exist LOCALLY but are NOT on $REMOTE." >&2
  echo "            Recover: git push $_rel_opts$REMOTE HEAD:$DEFAULT_BRANCH && git push $_rel_opts$REMOTE $TAG" >&2
  echo "            If git says the trunk moved (rejected, fetch first), take the cut back and make it again: git tag -d $TAG && git reset --keep HEAD~1 && git pull --ff-only" >&2
  exit 1   # exit-class: internal
fi
if ! git push $_rel_opts"$REMOTE" "refs/tags/$TAG"; then
  echo "release.sh: pushing tag $TAG FAILED. The commit is on $REMOTE but the tag is only LOCAL." >&2
  echo "            Recover: git push $_rel_opts$REMOTE $TAG" >&2
  exit 1   # exit-class: internal
fi

# ── PUBLISH the distribution copy. Both pushes are on the remote, so the release
#    is AUTHORITATIVE from here on and nothing below can un-cut it.
if [ "$RELEASE_PUBLISH" = "true" ]; then
  if publish_dist; then
    echo "── published $DIST_BRANCH: consumers can now run"
    echo "     git clone --branch $DIST_BRANCH --depth 1 $DIST_REMOTE_URL"
  else
    echo >&2
    echo "release.sh: PUBLISHING THE $DIST_BRANCH BRANCH FAILED — but THE RELEASE ITSELF SUCCEEDED." >&2
    echo "            Version $NUM is committed on $DEFAULT_BRANCH and tag $TAG is pushed to $REMOTE;" >&2
    echo "            both are authoritative. Only the consumer distribution copy is missing." >&2
    echo "            The tag is NOT rolled back. Recover: re-run just the publish with" >&2
    echo "            ./scripts/release.sh $NUM --publish-only" >&2
  fi
fi

echo
echo "✓ Cut $TAG: version $NUM committed on $DEFAULT_BRANCH, annotated tag pushed to $REMOTE."
print_release_page
exit 0
