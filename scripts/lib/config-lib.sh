#!/usr/bin/env bash
# KIT-CLASS: KIT — the configuration seam's frame: what each knob means and the functions that read them. The VALUES are the project's, in scripts/config.sh, which sources this file. See process/EXTRACTION.md.
# THE CONFIGURATION SEAM: every value a script needs but cannot derive is declared here, once.
# A consumer needing a value this seam lacks is a GAP IN THE SEAM, fixed by adding it here,
# never by hard-coding it at the call site (process/contracts/config-seam.md § 3).
#
# EVERY SHIPPED PROGRAM UNSETS CDPATH BEFORE ITS FIRST `cd`: with `CDPATH=.:~` exported, `cd <relative path>` prints the folder it lands in, so
# `$(cd … && pwd)` holds it twice, and a relative name can land in a folder of that name elsewhere. A new program does the same. A library
# leaves it to the program that sources it, unless it is itself run as one (lib/kitpack.sh).
#
# THE VALUES LIVE IN scripts/config.sh, the project's own file, which sources this one: ISSUE_PREFIX,
# PRD_PREFIX, PROJECT_NAME, QA_COMPLETE_THRESHOLD, CODE_GLOBS, TEST_GLOBS and POST_MERGE_PREP, and the optional MUTANT_CMD
# (not in that file as shipped: undeclared leaves the mutant lever off; dev/evidence/README.md is its home). The kit
# ships that file unchanged and an upgrade never replaces it; this file is the kit's and an upgrade does.
# `scripts/kit-init.sh` fills ISSUE_PREFIX and PROJECT_NAME there on day one, PRD_PREFIX when
# given --prd-prefix and POST_MERGE_PREP when given --prep-command; after that, edit them there. A change takes effect on the next invocation;
# existing files are NOT renamed. A knob added later gets its default HERE (`: "${KNOB:=default}"`),
# so the project's file never changes shape.
#
# Override a scalar knob at runtime via env var (not POST_MERGE_PREP, not the glob arrays), e.g.:
#   ISSUE_PREFIX=TEST ./scripts/new-issue.sh foo --id TEST-001
# QA_COMPLETE_THRESHOLD and PRD_PREFIX are also read by check-board.sh from scripts/config.sh's text, never from the environment, so an override of those two
# reaches the scripts that source this file and not the board report's archive-sweep arm or its PRD surface.
#
# The TRUNK is deliberately NOT a knob here: it resolves from <remote>/HEAD
# (scripts/lib/kanban-worktree.sh kwt_resolve), and the project adapter states it
# (the adapter's "The trunk, the branches, and what counts as code here" section).

# Issue / bug prefix. Generated filenames look like ${ISSUE_PREFIX}-001-<slug>.md.
# Who reads it:  grep -rlF ISSUE_PREFIX scripts --include='*.sh'
#
# `KIT` is the SHIPPED PLACEHOLDER, not a recommendation. kit-init.sh reads the shipped value from the
# declaration in scripts/config.sh, so it must stay alphanumeric and start with a letter. Replace it on day one:
#   ./scripts/kit-init.sh --prefix XYZ --trunk main

# PRD prefix. Generated filenames look like ${PRD_PREFIX}-001-<slug>.md; the default is fine
# for most projects. Some readers branch on its value, so a change touches all of them:
#   grep -rlF PRD_PREFIX scripts --include='*.sh'
# check-board.sh finds a project's PRDs at requirements/${PRD_PREFIX}-*.md from this line alone.
# THE ONE FALLBACK LITERAL FOR THIS NAME: consumers source this file and write "${PRD_PREFIX}"
# bare. A second ":-PRD" in a consumer is a second authority.

# Project name, as PROJECT.md spells it. kit-init.sh writes the project's name into the declaration in
# scripts/config.sh on day one; no kit file carries it.

# Archive sweep threshold: how many issues progress/qa_complete/ may hold before
# check-board.sh's arm (b) flags it as due for a sweep (./scripts/archive.sh --apply).
# THE ONE AUTHORITY for this number — the adapter's "archive sweep threshold" row
# (process/templates/AGENTS-adapter.template.md) points here rather than asking for <N>.

# ── CODE_GLOBS — the one project-supplied definition the code-vs-metadata rule needs
#    (process/MANUAL.md § The code-vs-metadata rule): "which paths are code." Everything NOT
#    matched here is metadata and commits direct to the trunk. Read by
#    scripts/githooks/pre-commit, which refuses a metadata-only commit made off the trunk
#    (its header names the ones that pass).
#
# SHIPPED EMPTY ON PURPOSE: empty means UNDECLARED, and the pre-commit hook that reads this
# treats undeclared as unenforced — it will not refuse anything until you fill this in (the
# same convention verify.sh's GUARD_ENUM="" and GATES=() use). check-board.sh's [g] arm reports
# this array as an unfilled day-one obligation until you do. Fill it with your source tree,
# test tree and build/packaging manifest — e.g.:
#
#   CODE_GLOBS=(
#     "src/*"
#     "tests/*"
#     "package.json"
#   )
#
# Matched with `case` against a path RELATIVE TO THE REPOSITORY ROOT, so a trailing `/*` is a
# directory prefix and an exact string is one file. A path matching no glob here is metadata.
#
# A PATH ANY TEST READS IS CODE: add a test that reads a board file, a spec or a design canvas, and
# add that path here in the same change, or a metadata commit to it reddens the trunk with no gate run.
#
# LEAVING IT EMPTY ON PURPOSE (not "not yet filled"): add one whole comment line inside the
# parens, `# DECLARED EMPTY — <why>`, e.g. because this project has no branch-gated code path.
# [g] then reports it as declared rather than unfilled; the hook's own behaviour does not change
# — empty is still unenforced.
#
# ONE ENTRY THAT MATCHES NOTHING ON PURPOSE (a path the project dropped): end that entry's own line
# with `# DECLARED NONE — <why>`. The entry is then not enforced and [g] stops warning that it
# matches no file; an entry without the comment still warns, and a marked entry that does match a
# file is a finding. The same words answer a ladder row (process/SEED.md § day one's checklist).

# ── TEST_GLOBS — the one project-supplied definition the ablation rule needs
#    (process/contracts/landing-gate.md § 3): "which paths are tests."
#    Read by scripts/finish-pr.sh, which refuses a landing whose branch diff touches a declared
#    test path with no well-formed `## Ablation` section in the issue file.
#
# SHIPPED EMPTY ON PURPOSE: empty means UNDECLARED, and finish-pr.sh treats undeclared as
# unenforced — it reports that the check did not run rather than silently passing (same
# convention CODE_GLOBS above and verify.sh's GATES=() use). check-board.sh's [g] arm reports
# this array as an unfilled day-one obligation until you do. Fill it with your test tree:
#
#   TEST_GLOBS=(
#     "tests/*"
#     "src/*.test.js"
#   )
#
# Matched with `case` against a path RELATIVE TO THE REPOSITORY ROOT, same shape as CODE_GLOBS.
# In a `case` pattern `*` already matches across `/`, so "src/*.test.js" covers a test directly
# under src/ and any depth below it; `**` is not special, and "src/**/*.test.js" would miss
# src/a.test.js. The kit's own self-test lives under scripts/test/; name "scripts/test/*" to have
# edits to it ablation-checked too.
#
# LEAVING IT EMPTY ON PURPOSE: the same `# DECLARED EMPTY — <why>` comment line, inside the
# parens, that CODE_GLOBS documents above; and one entry left matching nothing on purpose takes
# the same `# DECLARED NONE — <why>` comment on its line.

# ── POST_MERGE_PREP — an optional command that prepares each fresh tree a gate runs in: before the
#    merge and after it (process/contracts/landing-gate.md § 4), at a move to qa_complete/
#    without a landing (lib/qa-gate.sh), and the export the mutants run in (lib/mutants.sh).
#
# OPTIONAL: empty means undeclared and nothing runs — a normal answer, which check-board.sh's [g]
# arm does not report. The declaration is the plain single-quoted form (one line, column 1), read
# as text and never sourced, so the command cannot contain a single quote; it is not overridable
# from the environment. Fill it with your project's install-from-lockfile step, e.g.
# POST_MERGE_PREP='<your install command>'. Edit the shipped line in place: the reader takes the
# first declaration, so a second POST_MERGE_PREP line is never read.

# sed_repl <value> — escape a free-text value for the replacement half of `s|…|REPL|`, where
# `|`, `\` and `&` are not literal. The one definition; every minting script uses it.
# NOT COVERED: an embedded newline, which sed rejects in a replacement.
sed_repl() { printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'; }

# validate_slug <slug> — implements process/contracts/issue-creation.md § 5 (the shape, and why
# it is this narrow); it does not define it. The refusal's gloss is the one prose restatement,
# kept beside the pattern. It REFUSES rather than sanitising: the name you type is the name you
# get.
validate_slug() {
  local slug="$1" pos ch
  if [ -z "$slug" ]; then
    echo "Error: <slug> is required — see process/contracts/issue-creation.md § 5." >&2
    return 1   # return-class: usage
  fi
  # A VALUE IS NOT A LINE. `grep` reads line by line, so a value with ONE matching line passed (`ab<newline>cd` made a two-line file name); a newline is refused
  # first, by name, and the shape is tested on the whole string. A slug also becomes a file name and a branch name, so it is capped (no file name over 255 bytes, with
  # the id, the prefix and the extension in front of and behind it, and a path no one can type).
  case "$slug" in
    *$'\n'*)
      echo "Error: <slug> holds a newline — one line only, lower-case letters, digits and single hyphens (process/contracts/issue-creation.md § 5)." >&2
      echo "       It is not rewritten for you: the name you type is the name you get." >&2
      return 1 ;;   # return-class: usage
  esac
  if [ "${#slug}" -gt 60 ]; then
    echo "Error: <slug> is ${#slug} characters; the limit is 60 — it becomes a file name and a branch name. Shorten it." >&2
    return 1   # return-class: usage
  fi
  local _re='^[a-z0-9]+(-[a-z0-9]+)*$'
  [[ "$slug" =~ $_re ]] && return 0

  # NAME THE POSITION AND THE CHARACTER (§ 3): the commonest offender, a trailing space, is
  # invisible.
  pos=1
  while [ "$pos" -le "${#slug}" ]; do
    ch="$(printf '%s' "$slug" | cut -c"$pos")"
    if ! printf '%s' "$ch" | grep -qE '^[a-z0-9-]$'; then
      case "$ch" in
        " ") ch="a space" ;;
        "")  ch="a non-printing character" ;;
        *)   ch="'$ch'" ;;
      esac
      echo "Error: <slug> '$slug' — $ch at position $pos is not allowed." >&2
      break
    fi
    pos=$(( pos + 1 ))
  done
  if [ "$pos" -gt "${#slug}" ]; then
    # Every character is individually legal, so the fault is where the hyphens sit.
    case "$slug" in
      -*)   echo "Error: <slug> '$slug' — a leading hyphen at position 1 is not allowed." >&2 ;;
      *-)   echo "Error: <slug> '$slug' — a trailing hyphen at position ${#slug} is not allowed." >&2 ;;
      *--*) echo "Error: <slug> '$slug' — two hyphens in a row are not allowed." >&2 ;;
      *)    echo "Error: <slug> '$slug' does not match the declared shape." >&2 ;;
    esac
  fi
  echo "       A short name is lower-case letters, digits and single hyphens between" >&2
  echo "       them — the shape is declared in process/contracts/issue-creation.md § 5." >&2
  echo "       It is not rewritten for you: the name you type is the name you get." >&2
  return 1   # return-class: usage
}

# kit_trunk_ref <root> — print <remote>/<trunk>, resolved by kwt_resolve, and return 0 when that
# ref exists, 3 when it does not (day one, local-only), 1 when it cannot be resolved. Read as last
# fetched, never fetched: the id readers (next-id.sh, validate_issue_id) share this one resolution.
kit_trunk_ref() {
  ( . "$1/scripts/lib/kanban-worktree.sh" >/dev/null && cd "$1" && kwt_resolve >/dev/null || exit 1   # exit-class: internal
    printf '%s' "$KWT_REMOTE/$DEFAULT_BRANCH"
    git rev-parse --verify --quiet "refs/remotes/$KWT_REMOTE/$DEFAULT_BRANCH" >/dev/null || exit 3 )   # exit-class: internal  # card-read-exempt: the trunk, not a card branch
}

# kit_first_card_numbered <number> — reads paths on stdin and prints the first whose file name is
# <ISSUE_PREFIX>-<digits>-….md with those digits equal to <number> as an integer (<number> carries no
# leading zero). The one place an id's width is ignored; validate_issue_id reads it.
kit_first_card_numbered() {
  awk -v p="$ISSUE_PREFIX" -v n="$1" '
    { b = $0; sub(".*/", "", b)
      if (index(b, p "-") != 1) next
      r = substr(b, length(p) + 2)
      if (!match(r, /^[0-9]+-.*\.md$/)) next
      d = r; sub(/-.*$/, "", d); sub(/^0+/, "", d); if (d == "") d = "0"
      if (d == n && !done) { print; done = 1 } }'
}

# validate_issue_id "$ID" "$ROOT" — validate a caller-supplied id and check collisions
# (read-only). The creation scripts are STATELESS: the caller picks the number (typically via
# ./scripts/next-id.sh) and passes --id. Uses ISSUE_PREFIX. A malformed id returns non-0 (a usage
# error); an id already taken refuses through kit_refuse, so the caller must have sourced
# lib/refuse.sh.
validate_issue_id() {
  local id="$1" root="$2" existing
  if [ -z "$id" ]; then
    echo "Error: --id is required (e.g. --id ${ISSUE_PREFIX}-034)." >&2
    echo "       Get the next id with:  ./scripts/next-id.sh   (then sanity-check it)." >&2
    echo "       The first card of an empty board has none to get: pass --id ${ISSUE_PREFIX}-001." >&2
    echo "       These scripts are stateless — the caller passes the number in." >&2
    return 1   # return-class: usage
  fi
  # The whole string is tested, not its lines: an id with a newline after a good one is not an id (see validate_slug).
  local _idre="^${ISSUE_PREFIX}-[0-9]+\$"
  if ! [[ "$id" =~ $_idre ]]; then
    echo "Error: --id '$id' must look like ${ISSUE_PREFIX}-NNN, on one line." >&2
    return 1   # return-class: usage
  fi
  # AN ID IS ITS INTEGER: ABC-1, ABC-001 and ABC-0001 are one number (next-id.sh compares integers), so
  # the collision checks below compare the number, never the spelling.
  local num="${id#"${ISSUE_PREFIX}"-}" spelled=""
  num="${num#"${num%%[!0]*}"}"; num="${num:-0}"
  # Hard collision: this number is already a live card file anywhere under progress/ — here, or on the
  # trunk, which a branch cut before a mint there cannot see.
  existing="$(find "$root/progress" -type f -name "${ISSUE_PREFIX}-*.md" 2>/dev/null | kit_first_card_numbered "$num")"
  if [ -n "$existing" ]; then
    case "${existing##*/}" in "${id}-"*) ;; *) spelled=" (the same number, spelled differently)" ;; esac
    kit_refuse 1 issue-id-taken \
      "Error: ${id} already exists at ${existing#"$root"/}${spelled}." \
      "Next: take a free id:  ./scripts/next-id.sh  (then sanity-check it), and re-run with --id <that id>."
  fi
  local ref rc=0 idre="(^|[^A-Za-z0-9])${ISSUE_PREFIX}-0*${num}([^0-9]|\$)"
  ref="$(kit_trunk_ref "$root")" || rc=$?
  if [ "$rc" -eq 0 ]; then
    existing="$(git -C "$root" -c core.quotePath=off ls-tree -r --name-only "refs/remotes/$ref" -- progress 2>/dev/null | kit_first_card_numbered "$num")"
    if [ -n "$existing" ]; then
      case "${existing##*/}" in "${id}-"*) ;; *) spelled=" (the same number, spelled differently)" ;; esac
      kit_refuse 1 issue-id-taken \
        "Error: ${id} already exists on $ref (as last fetched) at ${existing%%$'\n'*}${spelled} — not yet in this checkout." \
        "Next: take a free id:  ./scripts/next-id.sh  (then sanity-check it), and re-run with --id <that id>."
    fi
  fi
  # Soft collision: this id appears in ARCHIVE.md (an archived issue used it), here or on the trunk.
  local where=""
  if [ -f "$root/ARCHIVE.md" ] && grep -qE "$idre" "$root/ARCHIVE.md" 2>/dev/null; then
    where="ARCHIVE.md"
  elif [ "$rc" -eq 0 ] && git -C "$root" show "refs/remotes/$ref:ARCHIVE.md" 2>/dev/null | grep -E "$idre" >/dev/null; then
    where="$ref's ARCHIVE.md (as last fetched)"
  fi
  if [ -n "$where" ]; then
    echo "Warning: ${id} appears in $where — it may already belong to an archived issue." >&2
    echo "         Proceeding; ensure this is intentional (./scripts/next-id.sh suggests the next free id)." >&2
  fi
  return 0
}

# THE PUSH-BEFORE-YOU-MOVE TRAP: a creation script writes into the OPERATOR'S checkout, and
# move-issue.sh reads the board only from the trunk (.kanban-wt/ and the fetched remote ref),
# so an unpushed card is invisible to it ("no file matching <ID>-*.md").
#
# PRINT, NOT PERFORM, for every creation script: creation is INERT
# (process/contracts/issue-creation.md § 2), so the step is made unmissable, not automatic.
#
# The commit line it prints must pass the commit-msg hook as printed: the card's own id, and a role
# tag from the declared set (the creator's seat when the set holds it, else the set's first tag).
#
#   Usage:  print_push_before_move "<path/to/created/file.md>" [<creator's role tag> [<more paths for the same commit>...]]
print_push_before_move() {
  local path="${1:-}" hint="${2:-}" rel root base id role set_ extra="" x
  # Further arguments are more paths for the same commit (a change ticket also edits its PRD).
  if [ "$#" -ge 2 ]; then shift 2; else shift "$#"; fi
  # `${BASH_SOURCE[0]:-$0}`, never the bare form: this file is sourced, and under `set -u` an
  # unset BASH_SOURCE would abort before the warning prints.
  root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd)"   # this file is scripts/lib/config-lib.sh: the project root is two levels up
  rel="${path#"$root/"}"
  for x in "$@"; do extra="$extra \"${x#"$root/"}\""; done
  base="${rel##*/}"
  id="$(printf '%s' "$base" | sed -n "s/^\(${ISSUE_PREFIX}-[0-9][0-9]*\)-.*/\1/p")"
  [ -n "$id" ] || id='<ID>'
  role="${hint:-<Role>}"
  if [ -r "$root/scripts/lib/role-set.sh" ]; then
    # shellcheck source=lib/role-set.sh
    . "$root/scripts/lib/role-set.sh"
    set_="$(kit_role_set "$root" 2>/dev/null || true)"
    if [ -n "$set_" ]; then
      if [ -n "$hint" ] && kit_role_member "$set_" "$hint"; then role="$hint"; else role="${set_%%|*}"; fi
    fi
  fi
  echo ""
  echo "  ⚠ PUSH IT BEFORE YOU MOVE IT. ./scripts/move-issue.sh reads the board from the"
  echo "    trunk — the .kanban-wt worktree for the move itself, and the freshly-fetched"
  echo "    remote ref when it reports a miss — so a file that exists only in this"
  echo "    checkout is invisible to it — the move fails with 'no file matching'."
  echo ""
  echo "      ./scripts/register-commit.sh --role ${role} --message \"${id}: mint\" \"${rel}\"${extra}"
  echo ""
  echo "    Then, and only then:  ./scripts/move-issue.sh ${id} in_progress --role <Role> --note \"…\""
}
