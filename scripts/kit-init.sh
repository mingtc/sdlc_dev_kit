#!/usr/bin/env bash
# KIT-CLASS: KIT — the executable bootstrap: stamp the seams, create the board, wire the git hooks path, self-check. See process/EXTRACTION.md.
# =============================================================================
# scripts/kit-init.sh — initialize THE KIT in a repository that has already
# received the copy-list (process/EXTRACTION.md § 1, or process/SEED.md step 2).
#
# WHAT IT DOES (in this order — nothing is written until every check passes)
#   1. PREFLIGHT   — every precondition, all reported at once, then refuse.
#   2. STAMP       — the prefix / trunk / project name / role set / gate command,
#                    through the EXISTING seams only (scripts/config.sh,
#                    .claude/templates/, .claude/roles/, PROJECT.md, githooks/commit-msg +
#                    move-issue.sh + check-board.sh, scripts/verify.sh). It
#                    creates NO parallel config file, and it COUNTS what it left
#                    behind (see "The census" in --help).
#   3. BOARD       — the status folders with their .gitkeep files, the
#                    progress.md skeleton, the ARCHIVE.md stub, the .gitignore
#                    entries the kanban worktree needs.
#   4. HOOKS       — git config core.hooksPath scripts/githooks; with --enable-hooks,
#                    also copy .claude/settings.json.example to .claude/settings.json.
#                    Then, with --with, the modules named there are enabled
#                    (scripts/module.sh enable), so they arrive in the commit below.
#   5. COMMIT+PUSH — the initialized tree reaches the trunk, because the board
#                    scripts operate on the REMOTE's copy of the board.
#   6. SELF-CHECK  — a subset of scripts/test/run.sh's concerns, run against THIS
#                    repo: mint a scratch card, move it through two columns,
#                    check-board clean, and a real commit REJECTED by the
#                    commit-msg hook. Then the scratch card is removed.
#
# WHAT IT IS NOT
#   • Not a project scaffolder — no language runtime, no build system, no source
#     tree. It initializes the KIT, not an application.
#   • Not a copier. There is no --from mode: the copy-list is authored in
#     process/EXTRACTION.md § 1 and a second executable copy of it would drift.
#     The preflight checks only a hand-listed MINIMUM of it (COPY_LIST below).
#   • Not a remote bootstrapper. See --help § "The remote precondition".
#
# USAGE
#   ./scripts/kit-init.sh --prefix XYZ --trunk main [options]
#
# Run --help for the full option list and the refusal recipes.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"

# The kanban scripts resolve their repository from the CURRENT WORKING DIRECTORY
# (kwt_resolve has no -C), so kit-init works from the root of the repository it initializes.
cd "$ROOT"

# The remote name the kanban worktree uses (kanban-worktree.sh's KWT_REMOTE knob).
REMOTE="${KWT_REMOTE:-origin}"

# The one-line receipt this script writes INTO scripts/config.sh (an existing
# seam, not a new file). Its presence is what makes a second run refuse.
STAMP_MARK='# Stamped by scripts/kit-init.sh'

# The scratch card the self-check mints. `-000` is unmistakably not a real
# issue and leaves -001 free for the adopter's first mint.
SCRATCH_NUM='000'
SCRATCH_SLUG='kit-init-self-check'

# The angle-bracket placeholder the travelling docs and templates use for the
# issue prefix (house style: placeholders are <angle-bracketed>). It is stamped
# alongside the config default derived below, because the two forms coexist: the
# shipped templates say `<PREFIX>-NNN`, while config.sh's own default is a real
# token so its derivation regex can read it.
PREFIX_PLACEHOLDER='<PREFIX>'
# THE MARKER KEYS, and the file name the role docs cite (KIT-FEEDBACK), are the kit's own words, not
# the issue prefix; they only LOOK like the shipped placeholder prefix `KIT`. The prefix substitutions
# below match `<OLD_PREFIX>-`, so each is hidden behind its own sentinel first, or every stamped file
# would read `XYZ-CLASS:` / `XYZ-DISPOSITION:` / `XYZ-FEEDBACK.md`. ONE LIST: a later key or shipped
# name joins this line and nowhere else; the hiding, the census exclusion and the self-check all
# read it. Space-separated (bash 3.2 has no nameref). KIT-CLASS: stays first: the harness reads it.
MARKER_KEYS='KIT-CLASS: KIT-DISPOSITION: KIT-MODULES: KIT-FEEDBACK'
# marker_sentinel <key> → that key's own sentinel, derived from the key so no second list of
# sentinels can drift out of step with MARKER_KEYS.
marker_sentinel() { printf '@@KITMARKER-%s@@' "$(printf '%s' "$1" | tr -cd 'A-Za-z0-9')"; }
# MARKER_EXCL_RE — every marker key, alternated, for census's per-line exclusion (3rd argument).
MARKER_EXCL_RE="$(printf '%s' "$MARKER_KEYS" | sed -E 's/ +/|/g')"
# marker_hide <file> / marker_restore <file> — hide every marker key behind its own sentinel (or
# restore it), one `sed -i` per call, each key its own expression inside it so a file carrying
# more than one key keeps both. The caller runs hide, then its prefix rewrite, then restore, as
# three sequential calls on the same file — sequential, not one sed invocation, but still nothing
# else touches the file in between, which is the atomicity the marker protection needs.
marker_hide() {
  local f="$1" key args=()
  for key in $MARKER_KEYS; do args+=(-e "s|${key}|$(marker_sentinel "$key")|g"); done
  sed -i.bak -E "${args[@]}" "$f"; rm -f "$f.bak"
}
marker_restore() {
  local f="$1" key args=()
  for key in $MARKER_KEYS; do args+=(-e "s|$(marker_sentinel "$key")|${key}|g"); done
  sed -i.bak -E "${args[@]}" "$f"; rm -f "$f.bak"
}

# THE HAT THIS SCRIPT'S OWN COMMITS CARRY — the PRE-ROLE HAT, process/contracts/role-gate.md
# § 2a's default; KIT_INIT_ROLE overrides it. Never derived by position: seat identity is not a
# position (scripts/lib/role-set.sh). The self-test holds this literal equal to § 2a's token.
KIT_INIT_ROLE_DEFAULT='PM'
SELF_ROLE="${KIT_INIT_ROLE:-$KIT_INIT_ROLE_DEFAULT}"

PREFIX=""; TRUNK=""; PRD_PREFIX_NEW=""; ROLES_NEW=""; GATE_CMD=""; RUN_SELFCHECK=true; ENABLE_HOOKS=false; DROP_ENABLE_HOOKS=false; WITH_NEW=""
PROJECT_NAME_NEW=""

usage() {
  cat <<'EOF'
kit-init.sh — initialize the process kit in a repository that has already
received the copy-list.

  SCOPE: CONFIGURE-ONLY. This script stamps, creates, wires and verifies. It
  does NOT copy the kit — there is no --from mode. Copy the files named in
  process/EXTRACTION.md § 1 first (scripts/, .claude/templates/, the role docs,
  process/); this script's preflight then checks a hand-listed minimum of that
  list and refuses, naming what is missing. It is not a manifest check: a file
  that travels but is not in the minimum is not caught. It reads the shipped
  process/KIT-MANIFEST for one other question only, and refuses while any
  shipped path is on disk but not committed. Nothing is written unless every
  precondition passes.

Usage:
  ./scripts/kit-init.sh --prefix XYZ --trunk main [options]

Required:
  --prefix <P>        The issue-id prefix (e.g. XYZ → XYZ-001-<slug>.md). The
                      run prints each file it stamps with it.
  --trunk <B>         Your trunk / default branch. REQUIRED and CONFIRMED: it is
                      cross-checked against <remote>/HEAD and the run refuses on
                      disagreement. It is never inferred — see below.

Options:
  --project-name <N>  Your project's name (default: this repository's directory
                      name). The run prints each file it stamps with it. The
                      name the docs CURRENTLY carry is read out of config.sh's
                      PROJECT_NAME default, never typed here — see "The census".
                      REFUSED, naming the character and its position, if <N>
                      (or the directory name it defaults to) contains any of
                      '  "  `  $  \  &  }  |  or a newline: the name is
                      stamped into a shell assignment in scripts/config.sh,
                      and those either leave that file unsourceable (so every
                      script that reads it dies) or change the stamped value
                      without saying so. It is not rewritten for you. A <N>
                      starting with '-' is refused too: it is an option.
  --prd-prefix <P>    PRD id prefix (default: left as config.sh has it). The board
                      checks find PRDs by it; there is no second place to set it.
  --roles "A|B|C"     Your role set, as the ERE alternation the commit-msg hook
                      enforces: names of letters and digits, each starting with a
                      letter. Stamped into every script seam that ENFORCES it —
                      the seams are DERIVED at run time, not listed here, and the
                      run prints the ones it stamped. process/EXTRACTION.md § 2.4
                      is where the register lives. After init a role is also added
                      by a line in process/ROLES or a file under process/roles.d/
                      (§ 2.4). Default: left as copied.
  --gate-command <C>  Declare <C> as the gate. If scripts/verify.sh is the shipped
                      frame with an EMPTY GATES table, <C> is written into that
                      table as its first record (name "gate", class core). If no
                      scripts/verify.sh exists at all, a minimal single-gate
                      runner is written around <C>. Refuses if verify.sh already
                      declares a gate, or is not the frame — that file is yours.
                      <C> is run as plain words, never interpreted by a shell:
                      shell syntax (&& ; > < ( ) $ ` \) is refused — put it in
                      a script and name the script.
                      Omit it and an existing, executable scripts/verify.sh is a
                      REQUIRED precondition instead: finish-pr.sh REFUSES to land
                      without one — and the shipped frame REFUSES TO RUN while its
                      table is empty, so omit the flag only if you will declare
                      your gates in that table by hand before the first landing.
  KIT_INIT_ROLE=<R>   (environment) The hat this script's own commits carry. Default:
                      the pre-role hat, process/contracts/role-gate.md § 2a. Must be a
                      member of the role set in force, or the run is refused before
                      anything is written. Set it when your project wears another hat
                      before any role is declared, or declares a set without that one.
  --enable-hooks      Also turn the Claude Code hooks on: copy .claude/settings.json.example
                      to .claude/settings.json, committed with the rest. Pass it only
                      when the human has said yes. REFUSED (nothing written) if
                      .claude/settings.json exists and differs from the example; an
                      identical file is left alone. Without it nothing is copied, and
                      the closing output names the human's own command.
  --with <M>[,<M>]    Also enable the named optional modules (modules/<M>/), after the seams are
                      stamped and before the initialization commit, so they arrive in it. The flag
                      may be given more than once. Each name is checked in the preflight, by the
                      questions scripts/module.sh enable asks: the module exists, its manifest reads,
                      the commands its required requirements name are there (each check is run, as
                      process/contracts/module-lifecycle.md § 2 says), this copy of the kit reads every
                      point it uses, no fragment it places would be refused by a mint, and nothing it
                      would place exists already or is ignored by git. A refusal there writes nothing
                      of kit-init's.
                      ./scripts/module.sh list names the modules; process/MODULES.md says what
                      enabling does. Omit it and no module is enabled; enable one later with
                      ./scripts/module.sh enable <M>.
  --skip-self-check   Stamp and create, but do not run the self-check. Discouraged
                      — the self-check is the only part that PROVES the result.
  -h, --help          This text.

The remote precondition (the silent-corruption class this script exists for):
  kanban-worktree.sh resolves the trunk as <remote>/HEAD → init.defaultBranch →
  a last-resort literal. A fresh repo with no <remote>/HEAD therefore gets a
  trunk name nobody chose (the fallback WARNS loudly, but a warning read
  after the fact is not a decision made before it). This script GUIDES rather
  than bootstraps: it refuses when the remote or its HEAD is missing and prints
  the recipe — including the LOCAL BARE-REPO recipe for a project with no forge
  at all. Creating a remote is a repository-topology decision an initializer
  must not make on your behalf.

The census (a measurement, not a promise):
  process/contracts/config-seam.md says a search of the travelling files for another
  project's values (here, the shipped placeholders) must return NOTHING — "a count, run by
  the adopter, not a promise made by the kit". This script runs that count itself, over
  .claude/roles/ and .claude/templates/, for all three shipped tokens — prefix,
  trunk and project name, every one DERIVED from a seam rather than typed in
  here — prints it, and the self-check FAILS when it is non-zero. What the census
  deliberately does NOT count: an identifier of the shape <PREFIX>-<digits>,
  which is a PROVENANCE citation ("this rule is the lesson of issue 374"). Rewriting
  those would manufacture a reference to an issue your project never had; they
  are reported separately, as known residue you may delete by hand.

Idempotency:
  A second run REFUSES. It names what is already stamped and writes nothing —
  there is no resume path, because a half-stamped repository is the worst
  outcome available. To re-initialize, revert the initialization commit.
EOF
}

# --- arg parsing -------------------------------------------------------------
# need_val — refuse an option whose value is missing: exit 2, naming it (issue-creation.md § 3).
need_val() {
  [ "$#" -ge 2 ] || { echo "Error: $1 requires a value." >&2; exit 2; }
}

# validate_project_name <name> [<source>] — refuse a project name that cannot survive being
# stamped into config.sh. Returns non-zero and names the character AND its position. <source>
# says where the name came from (default --project-name).
#
# The value becomes the default in `PROJECT_NAME="${PROJECT_NAME:-<the value>}"`, through a
# sed replacement, and a hostile character breaks at one of three stages:
#   • UNSOURCEABLE — config.sh stops being valid shell and every script sourcing it dies:
#     '  "  `  and an embedded NEWLINE.
#   • SILENTLY WRONG — it sources, but PROJECT_NAME is not what was typed (the dangerous class):
#       $   expands at source time
#       \   is eaten by the sed replacement
#       &   is sed's "the whole match", splicing the config line into the value
#       }   closes the expansion early, truncating the name
#   • HALF-STAMPED — `|` is the sed DELIMITER: sed aborts AFTER the seams above it are
#     stamped, and a second run refuses with no resume path.
# The self-test re-derives the set by stamping every printable ASCII character and holds this
# function to it in both directions. It REFUSES rather than sanitising: a rewritten name is one
# the caller did not type and cannot search for.
validate_project_name() {
  local name="$1" src="${2:---project-name}" pos=1 ch what
  if [ -z "$name" ]; then
    echo "Error: $src requires a non-empty value." >&2
    return 1
  fi
  # A leading '-' is an option, never a name (issue-creation.md § 3). A directory's name is not
  # an argument, so it is not held to this.
  if [ "$src" = "--project-name" ]; then
    case "$name" in
      -*) echo "Error: '$name' is not a --project-name value — a leading '-' is never a name." >&2
          return 1 ;;
    esac
  fi
  case "$name" in
    *"
"*) echo "Error: $src — an embedded newline is not allowed." >&2
        echo "       It aborts the substitution that writes scripts/config.sh." >&2
        return 1 ;;
  esac
  while [ "$pos" -le "${#name}" ]; do
    ch="${name:$((pos-1)):1}"
    what=""
    case "$ch" in
      "'")  what="an apostrophe" ;;
      '"')  what="a double quote" ;;
      '`')  what="a backtick" ;;
      '$')  what="a dollar sign" ;;
      '\')  what="a backslash" ;;
      '&')  what="an ampersand" ;;
      '}')  what="a closing brace" ;;
      '|')  what="a pipe" ;;
    esac
    if [ -n "$what" ]; then
      echo "Error: $src '$name' — $what at position $pos is not allowed." >&2
      echo "       The name is stamped into scripts/config.sh as the default of" >&2
      echo "       PROJECT_NAME=\"\${PROJECT_NAME:-<name>}\", and that character would" >&2
      case "$ch" in
        "'"|'"'|'`') echo "       leave config.sh unparseable — every script that sources it dies." >&2 ;;
        *)           echo "       change the stamped value without saying so." >&2 ;;
      esac
      if [ "$src" = "--project-name" ]; then
        echo "       It is not rewritten for you: the name you type is the name you get." >&2
        echo "       Spell it without that character (a hyphen or a space reads fine)." >&2
      else
        echo "       It is not rewritten for you: pass --project-name <N> to name the project" >&2
        echo "       without that character (a hyphen or a space reads fine)." >&2
      fi
      return 1
    fi
    pos=$(( pos + 1 ))
  done
  return 0
}

# A usage request always succeeds, in any position, before any argument is interpreted
# (issue-creation.md § 3): in a value slot it would otherwise be stamped, committed and pushed.
for _a in "$@"; do case "$_a" in -h|--help) usage; exit 0 ;; esac; done
# The arguments as typed, for the refusal's re-run line.
ORIG_ARGS=("$@")

while [ $# -gt 0 ]; do
  case "$1" in
    --prefix)         need_val "$@"; PREFIX="$2"; shift 2 ;;
    # Refused at parse time, before anything is written (see validate_project_name).
    --project-name)   need_val "$@"; validate_project_name "$2" || exit 2   # exit-class: usage
                      PROJECT_NAME_NEW="$2"; shift 2 ;;
    --trunk)          need_val "$@"; TRUNK="$2"; shift 2 ;;
    --prd-prefix)     need_val "$@"; PRD_PREFIX_NEW="$2"; shift 2 ;;
    --roles)          need_val "$@"; ROLES_NEW="$2"; shift 2 ;;
    --gate-command)   need_val "$@"; GATE_CMD="$2"; shift 2 ;;
    --skip-self-check) RUN_SELFCHECK=false; shift ;;
    --enable-hooks)   ENABLE_HOOKS=true; shift ;;
    --with)           need_val "$@"; WITH_NEW="${WITH_NEW:+$WITH_NEW,}$2"; shift 2 ;;
    # An unrecognised option exits 2; a surplus positional exits 1 (issue-creation.md § 3).
    -*) echo "Error: unknown option: $1" >&2; echo "Try --help." >&2; exit 2 ;;   # exit-class: usage
    *) echo "Unknown arg: $1" >&2; echo "Try --help." >&2; exit 1 ;;   # exit-class: usage
  esac
done

say()  { printf '%s\n' "$*"; }
step() { printf '\n── %s\n' "$*"; }

# Preflight failures accumulate so ONE run reports every problem.
PF=()
pf() { PF+=("$1"); }
# A remote/trunk precondition: the refusal prints the topology recipe only when one is unmet.
PF_TOPOLOGY=0
pft() { PF+=("$1"); PF_TOPOLOGY=1; }

# =============================================================================
# 1. PREFLIGHT — refuse before writing anything.
# =============================================================================
step "kit-init preflight"

# A required option not given is a usage error (status 2, as everywhere); every other unmet
# precondition is a state refusal (status 1). The refusal lists them all and exits 2 if any is a
# missing required option, else 1.
PF_STATUS=1
[ -n "$PREFIX" ] || { pf "--prefix is required (e.g. --prefix XYZ)."; PF_STATUS=2; }
[ -n "$TRUNK"  ] || { pf "--trunk is required (e.g. --trunk main) — the trunk is confirmed, never inferred."; PF_STATUS=2; }
if [ -n "$PREFIX" ] && ! printf '%s' "$PREFIX" | grep -qE '^[A-Za-z][A-Za-z0-9]*$'; then
  pf "--prefix '$PREFIX' must be alphanumeric and start with a letter (it becomes ${PREFIX}-001-<slug>.md)."
fi
# THE SHIPPED PLACEHOLDER IS NOT A PREFIX: the census skips a value equal to it, so the stamp would change nothing
# and the self-check would fail after the commit. Read from the COMMITTED config.sh, never the working tree: a run
# cut off mid-stamp has already written the user's own prefix there. A committed copy that carries the stamp is a
# lived repository, which its own refusal below names.
_cfg_head="$(git -C "$ROOT" show HEAD:scripts/config.sh 2>/dev/null || true)"
_cfg_stamped="$(printf '%s\n' "$_cfg_head" | awk -v m="$STAMP_MARK" '!d && index($0, m) == 1 { print "yes"; d = 1 }')"   # at the start of a line, as the lived probe matches it
if [ -n "$PREFIX" ] && [ -n "$_cfg_head" ] && [ -z "$_cfg_stamped" ]; then
  _shipped_prefix="$(printf '%s\n' "$_cfg_head" | sed -n 's/^ISSUE_PREFIX="\${ISSUE_PREFIX:-\([^}]*\)}"/\1/p' | head -1)"
  if [ -n "$_shipped_prefix" ] && [ "$PREFIX" = "$_shipped_prefix" ]; then
    pf "--prefix '$PREFIX' is the placeholder the kit ships, so stamping it would change nothing and the self-check would fail after the commit. Choose your project's own prefix (e.g. --prefix XYZ)."
  fi
fi
# THE SAME RULE FOR --prd-prefix: the hygiene instruments derive their PRD id pattern
# (`[A-Za-z0-9]+`) from it, so a prefix outside that class makes them silently miss PRD ids.
if [ -n "$PRD_PREFIX_NEW" ] && ! printf '%s' "$PRD_PREFIX_NEW" | grep -qE '^[A-Za-z][A-Za-z0-9]*$'; then
  pf "--prd-prefix '$PRD_PREFIX_NEW' must be alphanumeric and start with a letter (it becomes ${PRD_PREFIX_NEW}-001-<slug>.md, and the hygiene instruments derive their id pattern from it)."
fi
# AND FOR --roles, which is stamped through a sed replacement into single-quoted shell lines:
# '&', '@' and a quote each mis-stamp or break a seam.
if [ -n "$ROLES_NEW" ] && ! printf '%s' "$ROLES_NEW" | grep -qE '^[A-Za-z][A-Za-z0-9]*(\|[A-Za-z][A-Za-z0-9]*)*$'; then
  _r_ok="${ROLES_NEW%%[!A-Za-z0-9|]*}"
  if [ "${#_r_ok}" -lt "${#ROLES_NEW}" ]; then
    _r_why="'${ROLES_NEW:${#_r_ok}:1}' at position $(( ${#_r_ok} + 1 )) is not allowed"
  else
    _r_why="a name is empty or starts with a digit"
  fi
  pf "--roles '$ROLES_NEW' — $_r_why: the set is role names joined by '|', each alphanumeric and starting with a letter."
fi

# With no --project-name the directory's name is stamped, so it passes the same validator.
if [ -z "$PROJECT_NAME_NEW" ] && ! validate_project_name "$(basename "$ROOT")" "this directory's name"; then
  pf "with no --project-name the project name is this directory's, which cannot be stamped (above) — pass --project-name <N>."
fi

# --enable-hooks copies the example over; it never overwrites a settings file that differs.
if [ "$ENABLE_HOOKS" = "true" ]; then
  if [ ! -f "$ROOT/.claude/settings.json.example" ]; then
    pf "--enable-hooks: .claude/settings.json.example is missing, so there is nothing to copy. Restore it:  git checkout -- .claude/settings.json.example"
  elif [ -e "$ROOT/.claude/settings.json" ] && ! cmp -s "$ROOT/.claude/settings.json.example" "$ROOT/.claude/settings.json"; then
    DROP_ENABLE_HOOKS=true
    pf "--enable-hooks: .claude/settings.json exists and differs from .claude/settings.json.example — it is yours and is not overwritten. Merge by hand, or re-run without --enable-hooks."
  fi
fi

# --- the copy-list minimum ---
COPY_LIST=(
  scripts/config.sh
  scripts/new-issue.sh
  scripts/move-issue.sh
  scripts/check-board.sh
  scripts/lib/kanban-worktree.sh
  scripts/githooks/commit-msg
  .claude/templates/ISSUE.template.md
)
MISSING=()
for f in "${COPY_LIST[@]}"; do [ -e "$ROOT/$f" ] || MISSING+=("$f"); done
if [ ${#MISSING[@]} -gt 0 ]; then
  pf "the copy-list is not in place — missing: ${MISSING[*]} (this script configures, it does not copy)."
fi

# --- the push helper: LOADED here, deliberately NOT enumerated in COPY_LIST ---
# kit-init's publishing pushes go through git_push_with_retry, so what is asserted is that the
# helper LOADS and DEFINES it — not one more COPY_LIST entry. It refuses rather than falling
# back to an unretried push (process/contracts/config-seam.md § 2: a degraded path may not
# carry its own second default), and as a `pf`, inside the NOTHING WAS WRITTEN refusal.
# shellcheck source=lib/push-retry.sh
if [ ! -f "$SCRIPT_DIR/lib/push-retry.sh" ] || ! . "$SCRIPT_DIR/lib/push-retry.sh"; then
  pf "scripts/lib/push-retry.sh is missing — kit-init publishes its initialization commits through that file's git_push_with_retry, and will not fall back to a single unretried push. Restore it:  git checkout -- scripts/lib/push-retry.sh (This check sees ABSENCE only — an unsourceable file aborts before this message.)"
elif ! command -v git_push_with_retry >/dev/null 2>&1; then
  pf "scripts/lib/push-retry.sh sourced, but git_push_with_retry is NOT DEFINED — the file is present and loadable and no longer provides what kit-init calls."
fi

# shellcheck source=lib/lived-probe.sh
if [ ! -f "$SCRIPT_DIR/lib/lived-probe.sh" ] || ! . "$SCRIPT_DIR/lib/lived-probe.sh"; then
  pf "scripts/lib/lived-probe.sh is missing — kit-init decides whether this repository has ALREADY LIVED through that file, and will not initialize a tree it cannot prove is unlived. Restore it:  git checkout -- scripts/lib/lived-probe.sh (This check sees ABSENCE only — an unsourceable file aborts before this message.)"
elif ! command -v kit_lived_signals >/dev/null 2>&1; then
  pf "scripts/lib/lived-probe.sh sourced, but kit_lived_signals is NOT DEFINED — the file is present and loadable and no longer provides what kit-init calls."
fi

# shellcheck source=lib/card-field.sh
if [ ! -f "$SCRIPT_DIR/lib/card-field.sh" ] || ! . "$SCRIPT_DIR/lib/card-field.sh"; then
  pf "scripts/lib/card-field.sh is missing or did not load — kit-init reads the scratch card's id through it and will not read it another way. Restore it:  git checkout -- scripts/lib/card-field.sh"
fi

# shellcheck source=lib/hat-file.sh
if [ ! -f "$SCRIPT_DIR/lib/hat-file.sh" ] || ! . "$SCRIPT_DIR/lib/hat-file.sh" || [ -z "${KIT_HAT_FILE_REL:-}" ] || [ -z "${KIT_HAT_ENV:-}" ]; then
  pf "scripts/lib/hat-file.sh is missing or declares no KIT_HAT_FILE_REL or KIT_HAT_ENV — kit-init gitignores the hat file and declares its commits' hat from the names in that file and will not guess either. Restore it:  git checkout -- scripts/lib/hat-file.sh"
fi

# The lifecycle: the status folders and the board's directories (the set plus history/) are
# declared once, in lib/status-folders.sh. One .gitkeep per board folder; the count is ASSERTED after
# creation, against an expectation DERIVED from the array below.
# shellcheck source=lib/status-folders.sh
if [ ! -f "$SCRIPT_DIR/lib/status-folders.sh" ] || ! . "$SCRIPT_DIR/lib/status-folders.sh" || [ -z "${KIT_STATUS_FOLDERS:-}" ] || [ -z "${KIT_BOARD_DIRS:-}" ]; then
  pf "scripts/lib/status-folders.sh is missing or declares no KIT_STATUS_FOLDERS or KIT_BOARD_DIRS — kit-init creates the board from the names in that file and will not guess them. Restore it:  git checkout -- scripts/lib/status-folders.sh"
else
  IFS='|' read -r -a STATUS_FOLDERS <<< "$KIT_STATUS_FOLDERS"
  IFS='|' read -r -a BOARD_FOLDERS <<< "$KIT_BOARD_DIRS"
  GITKEEP_EXPECTED=${#BOARD_FOLDERS[@]}
fi

# Every commit kit-init makes wears the pre-role hat (SELF_ROLE), declared for that commit alone:
# the commit guard refuses a commit with no declared hat, and no session has declared one yet.
ki_commit() { env "$KIT_HAT_ENV=$SELF_ROLE" git -C "$ROOT" commit "$@"; }

# An existing progress.md keeps its content, so it must already carry § Log's heading (declared in
# lib/lived-probe.sh). Checked here, not in step 3: by then the seams are stamped.
if [ -f "$ROOT/progress.md" ] && [ -n "${KIT_LOG_HEADING_ERE:-}" ] && ! grep -qE "$KIT_LOG_HEADING_ERE" "$ROOT/progress.md"; then
  pf "progress.md has no '## Log' heading — check-board.sh and archive-progress.sh read the log beneath it. Add a '## Log' line where your log starts, then commit and push."
fi

# --- git repo, born HEAD, identity ---
if ! git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  pft "$ROOT is not a git repository — run 'git init' first."
elif ! git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  pft "this repository has no commits yet — make the first commit on '$TRUNK' and push it (see the recipe below)."
else
  _top="$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -n "$_top" ] && [ "$(cd "$_top" && pwd -P)" != "$(cd "$ROOT" && pwd -P)" ]; then
    pft "the kit's root ($ROOT) is not the repository root ($_top) — kit-init commits, pushes and sets the hooks path for the whole repository, so it would act on files that are not the kit's. Move the kit's files to the repository root, or run kit-init from a repository whose root is the kit."
  fi
fi
git -C "$ROOT" config user.email >/dev/null 2>&1 || pf "git user.email is not set — the board scripts commit."
git -C "$ROOT" config user.name  >/dev/null 2>&1 || pf "git user.name is not set — the board scripts commit."

# --- the remote precondition (posture: GUIDE, never bootstrap) ---
REMOTE_HEAD=""
if ! git -C "$ROOT" remote get-url "$REMOTE" >/dev/null 2>&1; then
  pft "no '$REMOTE' remote — the kanban worktree fetches, resets and pushes through it."
else
  # A filesystem remote must be ABSOLUTE: the kanban worktree runs git from .kanban-wt/,
  # where a relative URL resolves somewhere else.
  REMOTE_URL="$(git -C "$ROOT" remote get-url "$REMOTE" 2>/dev/null || true)"
  _rel=0
  case "$REMOTE_URL" in
    ""|*://*|/*|'~'*) ;;   # a scheme, an absolute path — fine
    *:*) case "${REMOTE_URL%%:*}" in */*) _rel=1 ;; esac ;;   # host:path or user@host:path (scp-style ssh, or an ssh alias) — fine; a slash before the colon is a path
    *) _rel=1 ;;
  esac
  if [ "$_rel" = 1 ]; then
    if [ -d "$ROOT/$REMOTE_URL" ]; then
      pf "the '$REMOTE' remote URL '$REMOTE_URL' is a RELATIVE path — the kanban worktree runs git from .kanban-wt/, where it resolves somewhere else. Make it absolute:  git remote set-url $REMOTE \"\$(cd '$REMOTE_URL' && pwd -P)\""
    else
      pf "the '$REMOTE' remote URL '$REMOTE_URL' is a RELATIVE path that does not exist from $ROOT — the kanban worktree runs git from .kanban-wt/, where it resolves somewhere else. Set the remote to an absolute path or a URL:  git remote set-url $REMOTE <absolute-path-or-url>"
    fi
  fi
  REMOTE_HEAD="$(git -C "$ROOT" symbolic-ref --short "refs/remotes/$REMOTE/HEAD" 2>/dev/null | sed "s|^$REMOTE/||" || true)"
  if [ -z "$REMOTE_HEAD" ]; then
    pft "$REMOTE/HEAD is not set — WITHOUT IT the trunk is resolved by fallback in kanban-worktree.sh and your first board move may push to a branch nobody chose."
  elif [ -n "$TRUNK" ] && [ "$REMOTE_HEAD" != "$TRUNK" ]; then
    pft "--trunk '$TRUNK' disagrees with $REMOTE/HEAD → '$REMOTE_HEAD'. One of the two is wrong; fix it rather than let the scripts pick."
  fi
  # The local refs/remotes/$REMOTE/HEAD is written by 'git remote set-head' and says nothing about the remote:
  # ask the remote itself, so a trunk the forge does not default to is not read as agreeing.
  if [ -n "$TRUNK" ]; then
    _own_head="$(git -C "$ROOT" ls-remote --symref "$REMOTE" HEAD 2>/dev/null | awk '!d && $1 == "ref:" { sub("^refs/heads/", "", $2); print $2; d = 1 }' || true)"
    if [ -z "$_own_head" ]; then
      pft "cannot read the remote's own HEAD from '$REMOTE' ('git ls-remote --symref $REMOTE HEAD' printed none) — the trunk cannot be confirmed against the remote. Check the URL and your access, then re-run."
    elif [ "$_own_head" != "$TRUNK" ]; then
      pft "--trunk '$TRUNK' disagrees with the remote's own HEAD → '$_own_head' ('git ls-remote --symref $REMOTE HEAD'); 'git remote set-head' only changes your local copy. Set the forge's default branch to '$TRUNK', or run with --trunk '$_own_head'."
    fi
  fi
  if [ -n "$TRUNK" ] && ! git -C "$ROOT" rev-parse --verify --quiet "refs/remotes/$REMOTE/$TRUNK" >/dev/null 2>&1; then  # card-read-exempt: the trunk, not a card branch
    pft "$REMOTE/$TRUNK does not exist locally — push the trunk and fetch before initializing."
  fi
fi

# --- the operator's checkout: on the trunk, no uncommitted TRACKED changes ---
CUR_BRANCH="$(git -C "$ROOT" symbolic-ref --short HEAD 2>/dev/null || echo "")"
if [ -n "$TRUNK" ] && [ "$CUR_BRANCH" != "$TRUNK" ]; then
  pft "this checkout is on '${CUR_BRANCH:-a detached HEAD}', not the trunk '$TRUNK' — initialize from the trunk (the board lives there)."
fi
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no 2>/dev/null || true)" ]; then
  if [ -e "$ROOT/scripts/config.sh.bak" ]; then
    pf "this checkout holds a kit-init run that was cut off before it finished (scripts/config.sh.bak is its leftover). Do not commit it — set it aside, then run kit-init again:
        git stash push --include-untracked -m 'kit-init half-run'"
  else
    pf "this checkout has uncommitted changes to TRACKED files — commit or stash them; kit-init commits the tree it initializes."
  fi
fi

# --- the kit itself must be COMMITTED: no shipped path on disk and untracked ---
# kit-init's own commit (§ 5) adds only the paths it writes and trusts the adopter's first
# commit to hold the rest; a shipped path left uncommitted is on disk here and absent from the
# trunk and every clone.
# THE POPULATION is process/KIT-MANIFEST's path column plus the manifest itself (read, never
# copied). THE TEST is "ON DISK AND NOT TRACKED":
#   * NOT "absent from HEAD": deleting a shipped file before the first commit is the supported
#     way to decline it.
#   * IGNORED COUNTS: ignoring cannot be how a shipped file is declined, and a global excludes
#     file written for other repositories is the likeliest cause. `git add -f` overrides.
# No manifest, or one whose path column yields nothing, means no check, and it says so.
KIT_MANIFEST_FILE="$ROOT/process/KIT-MANIFEST"
if [ -f "$KIT_MANIFEST_FILE" ] && git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  _km_paths="$(grep -v '^#' "$KIT_MANIFEST_FILE" | awk -F'  ' 'NF>=2 {print $2}' || true)"
  if [ -z "$_km_paths" ]; then
    say "  ℹ process/KIT-MANIFEST yields no paths (empty, or not '<sha256>  <path>  <class>  <disposition>' with two-space separators) — the uncommitted-kit check is skipped."
  else
    # -z so a C-quoted name still compares equal. No reader exits early (`sed -n '1,5p'`,
    # not `head`), so pipefail cannot turn a SIGPIPE into a false refusal.
    UNCOMMITTED_KIT="$(comm -23 \
      <({ printf '%s\n' process/KIT-MANIFEST; printf '%s\n' "$_km_paths"; } | while IFS= read -r _p; do
          if [ -e "$ROOT/$_p" ]; then printf '%s\n' "$_p"; fi
        done | sort -u) \
      <(git -C "$ROOT" ls-files -c -z 2>/dev/null | tr '\0' '\n' | sort -u))"
    if [ -n "$UNCOMMITTED_KIT" ]; then
      _uk_n="$(printf '%s\n' "$UNCOMMITTED_KIT" | wc -l | tr -d ' ')"
      _uk_eg="$(printf '%s\n' "$UNCOMMITTED_KIT" | sed -n '1,5p' | tr '\n' ' ')"
      _uk_ign="$(printf '%s\n' "$UNCOMMITTED_KIT" | git -C "$ROOT" check-ignore --stdin 2>/dev/null || true)"
      _uk_ign_note=""
      if [ -n "$_uk_ign" ]; then
        _uk_ign_note="
        $(printf '%s\n' "$_uk_ign" | wc -l | tr -d ' ') of them are IGNORED ($(printf '%s\n' "$_uk_ign" | sed -n '1,5p' | tr '\n' ' ')) — 'git check-ignore -v <path>' names the rule; a global excludes file is the usual one. The command below adds them with -f; delete a file instead if you do not want it."
      fi
      pf "${_uk_n} shipped kit path(s) are on disk but NOT COMMITTED (e.g. ${_uk_eg}) — kit-init commits only the paths it writes, so the rest would never reach '$TRUNK'.${_uk_ign_note}
        Commit exactly the shipped paths still on disk (nothing else of yours), then push:
          cd \"\$(git rev-parse --show-toplevel)\" && { echo process/KIT-MANIFEST; awk -F'  ' '!/^#/ && NF>=2 {print \$2}' process/KIT-MANIFEST; } | while IFS= read -r p; do [ ! -e \"\$p\" ] || echo \"\$p\"; done | git --literal-pathspecs add -f --pathspec-from-file=-
          MSG_OK=1 git commit -m '[PM] commit the kit files' && git push"
    fi
  fi
elif [ ! -f "$KIT_MANIFEST_FILE" ]; then
  say "  ℹ no process/KIT-MANIFEST — the uncommitted-kit check is skipped (it reads that file). A clone of the kit has none: ./scripts/kit-manifest.sh writes it in an unmodified clone; copy it here and run this again."
fi

# --- every path § 5 will commit must be ADDABLE: none of them ignored ---
# git refuses an EXPLICIT pathspec that an ignore rule matches, even over tracked content, and
# § 5 runs AFTER stamping — a failure there leaves a half-initialized repository with no resume
# path. THE TEST IS § 5's OWN COMMAND, dry-run (it stages nothing), not a re-derivation of git's
# ignore rules. The remedy UN-ignores: skipping an ignored directory would silently drop
# whatever kit-init later creates inside it.
# THE LIST IS DECLARED ONCE, here, and § 5 reads it.
KIT_COMMIT_PATHS=(scripts .claude progress progress.md ARCHIVE.md .gitignore process requirements dev PROJECT.md)
if git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  _kc_present=()
  for _p in "${KIT_COMMIT_PATHS[@]}"; do [ -e "$ROOT/$_p" ] && _kc_present+=("$_p"); done
  if [ ${#_kc_present[@]} -gt 0 ] && ! _kc_out="$(git -C "$ROOT" add -A --dry-run -- "${_kc_present[@]}" 2>&1)"; then
    _kc_ign=()
    for _p in "${_kc_present[@]}"; do
      git -C "$ROOT" check-ignore --no-index -q -- "$_p" 2>/dev/null && _kc_ign+=("$_p")
    done
    if [ ${#_kc_ign[@]} -gt 0 ]; then
      _kc_neg=""
      for _p in "${_kc_ign[@]}"; do
        if [ -d "$ROOT/$_p" ]; then _kc_neg="$_kc_neg'!/$_p/' "; else _kc_neg="$_kc_neg'!/$_p' "; fi
      done
      pf "path(s) kit-init commits are IGNORED: ${_kc_ign[*]} — its commit step would fail on them AFTER stamping, leaving a half-initialized repository with no resume path. 'git check-ignore -v --no-index <path>' names the rule. Un-ignore them in this repository (a line in .gitignore overrides .git/info/exclude and a global excludes file), commit that, then push:
          cd \"\$(git rev-parse --show-toplevel)\" && printf '%s\\n' ${_kc_neg}>> .gitignore && git add .gitignore && MSG_OK=1 git commit -m '[PM] un-ignore the paths the kit commits' && git push"
    else
      pf "git cannot stage the paths kit-init commits (a dry run of its own 'git add' failed) — it would fail AFTER stamping. git said: $(printf '%s' "$_kc_out" | tr '\n' ' ' | cut -c1-300)"
    fi
  fi
fi

# =============================================================================
# THE ALREADY-LIVED REFUSAL.
#
# This script refuses any repository that has ALREADY LIVED — a board carrying issue
# files, a progress.md § Log with entries, an ARCHIVE.md with an index, or a config.sh
# already stamped by a previous run. Deliberately GENERIC: the class, never one repository
# named by path.
# =============================================================================
# The probes live in scripts/lib/lived-probe.sh, shared with check-board.sh arm [g]; this
# renders. GUARDED WITH `command -v`: under `set -e` an undefined function here would exit 127
# before the refusal flush below could name the missing library.
# FILLED THROUGH PROCESS SUBSTITUTION, NEVER A PIPE: a piped `while read` runs in a subshell,
# LIVED would be empty afterwards, and a lived repository would be initialized silently.
LIVED=()
if command -v kit_lived_signals >/dev/null 2>&1 && [ -n "${KIT_STATUS_FOLDERS:-}" ]; then
  while IFS= read -r rec; do
    [ -n "$rec" ] || continue
    case "$rec" in
      stamp\|*)   LIVED+=("scripts/config.sh: ${rec#stamp|}") ;;
      folder\|*)  _lv="${rec#folder|}"; LIVED+=("progress/${_lv%%|*}/ carries ${_lv##*|} issue file(s)") ;;
      log\|*)     LIVED+=("progress.md § Log holds ${rec#log|} line(s) of history") ;;
      archive\|*) LIVED+=("ARCHIVE.md indexes ${rec#archive|} archived line(s)") ;;
    esac
  done < <(kit_lived_signals "$ROOT" "$STAMP_MARK" "${STATUS_FOLDERS[@]}")
fi

# A STAMP THAT IS ONLY IN THE WORKING TREE is a run that was cut off before its commit: no initialization commit exists
# to revert, and the way out is to set the half-run aside.
if [ ${#LIVED[@]} -eq 1 ] && [ "${LIVED[0]#scripts/config.sh: }" != "${LIVED[0]}" ] \
   && [ -z "$(git -C "$ROOT" show HEAD:scripts/config.sh 2>/dev/null | awk -v m="$STAMP_MARK" '!d && index($0, m) == 1 { print "yes"; d = 1 }')" ]; then
  kit_refuse 1 repository-half-initialized \
    "✗ kit-init REFUSES: scripts/config.sh carries kit-init's stamp, but no commit does — an earlier run was cut off before it committed." \
    "" \
    "  NOTHING WAS WRITTEN. There is no resume path, and there is no initialization commit to revert; the half-stamped files are only in this working tree." \
    "Next: set them aside, then run kit-init again with the arguments you gave before:" \
    "        git stash push --include-untracked -m 'kit-init half-run'"
fi

if [ ${#LIVED[@]} -gt 0 ]; then
  _lv_list=""
  for l in "${LIVED[@]}"; do _lv_list="${_lv_list}    • $l"$'\n'; done
  # Every commit the NEWEST kit-init run made, newest first: a run cut off after them leaves them all, and reverting
  # only the first is refused over the scratch card the others made. Each is matched on its WHOLE subject, as this
  # script writes it below (the initialization; the scratch card's mint, its two moves, the hook proof and its
  # removal), with the role tag any `[...]`: a user commit that merely mentions kit-init, a revert that quotes one,
  # and an earlier run already undone are not taken.
  # A run cut off after a self-check move was pushed and before this checkout caught up leaves the newest commits on the
  # trunk only: read the trunk's log when this checkout is at or behind it, and make the checkout reach it first.
  _lv_ref="HEAD"; _lv_ff=""; _lv_div=""
  _lv_tr="refs/remotes/$REMOTE/$TRUNK"
  _lv_tip="$(git -C "$ROOT" rev-parse --verify --quiet "$_lv_tr" 2>/dev/null || true)"  # card-read-exempt: the trunk, not a card branch
  if [ -n "$_lv_tip" ] && [ "$CUR_BRANCH" = "$TRUNK" ] && git -C "$ROOT" merge-base --is-ancestor HEAD "$_lv_tip" 2>/dev/null; then
    _lv_ref="$_lv_tr"
    [ "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)" = "$_lv_tip" ] || _lv_ff="$REMOTE/$TRUNK"
  elif [ -n "$_lv_tip" ] && [ "$CUR_BRANCH" = "$TRUNK" ] && ! git -C "$ROOT" merge-base --is-ancestor "$_lv_tip" HEAD 2>/dev/null; then
    _lv_div="$REMOTE/$TRUNK"   # neither is an ancestor of the other: the trunk holds commits this checkout lacks
  fi
  _lv_shas="$(git -C "$ROOT" log --format='%h%x09%s' "$_lv_ref" 2>/dev/null | awk -F '\t' '
    $2 ~ /^\[[^]]*\] kit-init: initialize the kit — prefix [^ ]+, trunk [^ ]+$/ { print $1; exit }
    $2 ~ /^\[[^]]*\] kit-init self-check: (mint scratch card [^ ]+|commit-msg hook accepts a role-tagged subject|remove the scratch card — the board is yours, empty)$/ { print $1 }
    $2 ~ /^\[[^]]*\] [^ ]+ → [a-z_]+: kit-init self-check → [a-z_]+$/ { print $1 }' | tr '\n' ' ' || true)"
  _lv_shas="${_lv_shas% }"
  if [ -n "$_lv_shas" ]; then
    kit_refuse 1 repository-already-lived \
      "✗ kit-init REFUSES: this repository has already lived." \
      "" \
      "${_lv_list%$'\n'}" \
      "" \
      "  NOTHING WAS WRITTEN. An initializer that can overwrite a working board is" \
      "  worse than no initializer — and a half-stamped repository is worse still, so" \
      "  there is no resume path." \
      "Next: do not initialize this repository. If this is a re-run you meant to make, or an earlier run was cut off" \
      "  after its commits, undo every commit kit-init made, then run it again:" \
      ${_lv_div:+"  This checkout has diverged from ${_lv_div}: bring it up to date first, then run kit-init again for the full list:"} \
      ${_lv_div:+"        git pull --rebase ${REMOTE} ${TRUNK}"} \
      ${_lv_ff:+"        git merge --ff-only ${_lv_ff}"} \
      "        git revert --no-commit ${_lv_shas}" \
      "        MSG_OK=1 git commit -m '[${SELF_ROLE}] undo kit-init'" \
      "        git push" \
      "  On a repository that has lived, make the changes by hand."
  fi
  kit_refuse 1 repository-already-lived \
    "✗ kit-init REFUSES: this repository has already lived." \
    "" \
    "${_lv_list%$'\n'}" \
    "" \
    "  NOTHING WAS WRITTEN. An initializer that can overwrite a working board is" \
    "  worse than no initializer — and a half-stamped repository is worse still, so" \
    "  there is no resume path." \
    "Next: do not initialize this repository. If this is a re-run you meant to make, revert the" \
    "  initialization commit first; on a repository that has lived, make the changes by hand."
fi

# --- THE PRE-KIT BOUNDARY ------------------------------------------------------
# The last commit before this script wrote anything. Commits up to it predate the attribution
# rule this run wires (the commit-msg hook), so the self-check does not count their findings.
# Empty in a repository with no commits yet; every consumer handles that.
KI_BASE_SHA="$(git -C "$ROOT" rev-parse --verify --quiet HEAD 2>/dev/null || true)"

# --- the gate command / verify.sh precondition (finish-pr.sh's landing rule) ---
# Three shapes of scripts/verify.sh, and what --gate-command does with each:
#   • absent                        → WRITE a minimal single-gate runner around <C>
#   • the shipped frame, GATES=()   → FILL the table with <C> as its first record
#   • anything else (a declared table, a hand-written runner) → REFUSE; it is yours
# The fill arm exists because the seed SHIPS the frame.
VERIFY="$ROOT/scripts/verify.sh"
verify_is_empty_frame() {  # true iff verify.sh is the frame and its GATES table holds no record
  grep -q '^GATES=($' "$VERIFY" 2>/dev/null \
    && ! grep -qE '^[[:space:]]+"[^"]+\|(core|select|full)\|' "$VERIFY" 2>/dev/null
}
GATE_MODE=""   # write | fill | "" (no --gate-command)
if [ -n "$GATE_CMD" ]; then
  case "$GATE_CMD" in
    *'|'*|*'"'*) pf "--gate-command '$GATE_CMD' contains '|' or '\"' — the GATES table's record format cannot carry either; put the command in a script and name the script." ;;
  esac
  # verify.sh word-splits the command and runs the words, so shell syntax is not interpreted: `cd . && false`
  # runs `cd` with arguments, and the gate can pass while the command fails.
  case "$GATE_CMD" in
    *[\&\;\<\>\(\)\$\`\\]*|*$'\n'*) pf "--gate-command '$GATE_CMD' contains shell syntax (one of & ; < > ( ) \$ \` \\ or a newline) — verify.sh runs the words of the command, it does not interpret them; put the command in a script and name the script." ;;
  esac
  if [ ! -e "$VERIFY" ]; then
    GATE_MODE=write
  elif verify_is_empty_frame; then
    GATE_MODE=fill
  elif grep -q '^GATES=($' "$VERIFY" 2>/dev/null; then
    pf "--gate-command given but scripts/verify.sh already DECLARES a gate — it will not be overwritten or appended to (edit its GATES table instead)."
  else
    pf "--gate-command given but scripts/verify.sh exists and is not the kit's frame — it will not be overwritten (it is yours to edit)."
  fi
else
  if [ ! -f "$VERIFY" ]; then
    pf "no scripts/verify.sh and no --gate-command — finish-pr.sh REFUSES to land without an executable, committed gate runner."
  elif [ ! -x "$VERIFY" ]; then
    pf "scripts/verify.sh is not executable — finish-pr.sh's preflight refuses on exactly that (chmod +x it)."
  fi
fi

# --- the hat this run's own commits carry must be in the set it will enforce ---
# Checked before anything is written: the commit-msg hook would reject the first commit AFTER
# the stamping. The set is the one this run leaves in force (--roles, else the hook's).
# `|| true` IS LOAD-BEARING: with the hook absent, pipefail and `set -e` would end the
# preflight before it could NAME the missing file.
PF_ROLES="${ROLES_NEW:-$( { sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$ROOT/scripts/githooks/commit-msg" 2>/dev/null || true; } | head -1)}"
if [ -n "$PF_ROLES" ]; then
  case "|$PF_ROLES|" in
    *"|$SELF_ROLE|"*) : ;;
    *) pf "this script signs its own commits as [$SELF_ROLE] — the pre-role hat (process/contracts/role-gate.md § 2a's default${KIT_INIT_ROLE:+, here set by KIT_INIT_ROLE}) — and the role set '$PF_ROLES' does not contain it, so the commit-msg hook would reject them. Name the hat your project wears before any role is declared: KIT_INIT_ROLE=<one of the set> ./scripts/kit-init.sh …" ;;
  esac
fi

# --- an ARCHIVE.md that already exists must carry the heading archive.sh inserts beneath ---
# Checked before anything is written; the stamping leaves an existing file alone.
if [ -f "$ROOT/ARCHIVE.md" ] && ! grep -q '^## Archived$' "$ROOT/ARCHIVE.md"; then
  pf "ARCHIVE.md exists but has no exact '## Archived' heading (archive.sh refuses to sweep without it) — add a line reading exactly '## Archived' to it, or move the file aside so kit-init writes the stub."
fi

# --- --with: every module named must be one this kit ships, and enable must be able to place it ---
# Asked here, before anything is written, by the library enable itself uses: an enable that refused AFTER the
# stamp would leave a half-initialized repository, and this script has no resume path. The paths this script
# writes itself between here and the enable are named to it, because enable would find them occupied.
WITH_NAMES=()
if [ -n "$WITH_NEW" ]; then
  _with_own="progress.md ARCHIVE.md ${KIT_HAT_FILE_REL:-}"
  for _wd in ${BOARD_FOLDERS[@]+"${BOARD_FOLDERS[@]}"}; do _with_own="$_with_own progress/$_wd/.gitkeep"; done
  [ "$ENABLE_HOOKS" != "true" ] || _with_own="$_with_own .claude/settings.json"
  [ "$GATE_MODE" != "write" ] || _with_own="$_with_own scripts/verify.sh"
  _with_tmp="$(mktemp -d "${TMPDIR:-/tmp}/kit-init-with.XXXXXX")" || { echo "Error: could not make a scratch directory." >&2; exit 1; }   # exit-class: internal
  if [ ! -x "$SCRIPT_DIR/module.sh" ] || [ ! -f "$SCRIPT_DIR/lib/modules.sh" ] || [ ! -f "$SCRIPT_DIR/lib/marker-block.sh" ] || [ ! -f "$SCRIPT_DIR/lib/card-head.sh" ] || [ ! -f "$SCRIPT_DIR/lib/pack-overlay.sh" ]; then
    pf "--with: scripts/module.sh, scripts/lib/modules.sh, scripts/lib/marker-block.sh, scripts/lib/card-head.sh or scripts/lib/pack-overlay.sh is missing, so no module can be enabled. Restore them:  git checkout -- scripts/module.sh scripts/lib/modules.sh scripts/lib/marker-block.sh scripts/lib/card-head.sh scripts/lib/pack-overlay.sh"
  else
    # `read -a` drops a trailing empty element, so the stray comma is looked for in the string itself.
    case ",$WITH_NEW," in *,,*) pf "--with '$WITH_NEW' names an empty module (a stray comma)." ;; esac
    IFS=',' read -r -a _with_list <<< "$WITH_NEW"
    # The modules the kit ships, loose or packed, read where they lie (a scratch tree removed with the rest).
    . "$SCRIPT_DIR/lib/pack-overlay.sh"
    kit_mod_src_overlay "$ROOT" "$_with_tmp/src" || pf "--with: could not read the modules this kit ships. Check that the temp directory (TMPDIR) is writable, then re-run."
    for _wn in ${_with_list[@]+"${_with_list[@]}"}; do
      [ -n "$_wn" ] || continue
      case " ${WITH_NAMES[*]:-} " in *" $_wn "*) continue ;; esac
      WITH_NAMES+=("$_wn")
      # A subshell: a manifest that does not read refuses and exits, and the refusal's words are the answer.
      if _wo="$( ( set +e; KIT_MOD_ROOT="$ROOT"; KIT_MOD_SRC="$_with_tmp/src"; KIT_MOD_TMP="$_with_tmp"; KIT_PROGRESS_DIR="$_with_tmp/records"
                   . "$SCRIPT_DIR/lib/modules.sh" || exit 1   # exit-class: internal
                   _wp="$(kit_mod_would_place "$_wn" $_with_own)" || exit 1   # exit-class: internal
                   [ -z "$_wp" ] || { printf '%s\n' "$_wp"; exit 3; }   # exit-class: internal
                 ) 2>&1 )"; then
        :
      else
        pf "--with $_wn: the module cannot be enabled in this tree (scripts/module.sh enable would refuse it the same way). Fix each, or leave the module off:
$(printf '%s\n' "$_wo" | sed 's/^/        /')"
      fi
    done
    # Each module was asked alone; two that place one path are asked here.
    if _wo="$( ( set +e; KIT_MOD_ROOT="$ROOT"; KIT_MOD_SRC="$_with_tmp/src"; KIT_MOD_TMP="$_with_tmp"; KIT_PROGRESS_DIR="$_with_tmp/records"
                 . "$SCRIPT_DIR/lib/modules.sh" || exit 1   # exit-class: internal
                 kit_mod_plans_collide ${WITH_NAMES[@]+"${WITH_NAMES[@]}"}
               ) 2>&1 )" && [ -n "$_wo" ]; then
      pf "--with ${WITH_NEW}: two modules place one path, so enable would find the second one's occupied. Leave one of them off:
$(printf '%s\n' "$_wo" | sed 's/^/        /')"
    fi
  fi
  rm -rf "$_with_tmp"
fi

if [ ${#PF[@]} -gt 0 ]; then
  _pf_list=""
  for p in "${PF[@]}"; do _pf_list="${_pf_list}    • $p"$'\n'; done
  _pf_args=""
  # The re-run line omits --enable-hooks when the refusal above says to re-run without it.
  for _a in ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}; do
    [ "$DROP_ENABLE_HOOKS" = "true" ] && [ "$_a" = "--enable-hooks" ] && continue
    _pf_args="${_pf_args}$(printf ' %q' "$_a")"
  done
  _pf_next="Next: fix the above (change any value it refuses), then re-run (adding any option a line above names):
    ./scripts/kit-init.sh${_pf_args}"
  if [ "$PF_TOPOLOGY" -eq 1 ]; then
    # Quoted for the shell: the directory's name may carry a space or an apostrophe.
    _bare="$(printf '%q' "$(basename "$ROOT").git")"
    _pf_next="$_pf_next

  The remote + trunk recipe (skip a step already done; step 1 is the OFFLINE case — a local
  bare repo is a perfectly good '$REMOTE', and needs no forge account):

    1.  git init --bare /path/to/${_bare}
        git -C /path/to/${_bare} symbolic-ref HEAD refs/heads/${TRUNK:-<your-trunk>}   # the bare side's HEAD names the trunk
        git remote add $REMOTE /path/to/${_bare}
    2.  git switch -c ${TRUNK:-<your-trunk>}          # if the trunk does not exist yet
        git add -A && MSG_OK=1 git commit -m 'init'   # if there are no commits yet: commit the kit AS UNZIPPED
    3.  git push -u $REMOTE ${TRUNK:-<your-trunk>}
    4.  git remote set-head $REMOTE ${TRUNK:-<your-trunk>}   # ← the step whose absence is SILENT

  Step 4 names the branch EXPLICITLY on purpose: 'set-head $REMOTE -a' asks the
  remote what its own HEAD is, and a freshly created bare repo has none — it fails
  with 'Cannot determine remote HEAD'. Step 1's symbolic-ref line writes the same
  fact on the bare side, at creation — without it the bare repo's HEAD keeps git's
  own default branch name, and a clone of it checks out nothing. Do both."
  fi
  _pf_head="✗ kit-init REFUSES — $( [ ${#PF[@]} -eq 1 ] && echo "1 precondition" || echo "${#PF[@]} preconditions" ) unmet. NOTHING WAS WRITTEN."
  # A required option left out is a usage error (2); any other unmet precondition is a state refusal (1).
  if [ "$PF_STATUS" -eq 2 ]; then
    kit_refuse 2 preflight-unmet "$_pf_head" "" "${_pf_list%$'\n'}" "" "$_pf_next"
  fi
  kit_refuse 1 preflight-unmet "$_pf_head" "" "${_pf_list%$'\n'}" "" "$_pf_next"
fi

say "  repo:   $ROOT"
say "  prefix: $PREFIX"
say "  trunk:  $TRUNK  (confirmed against $REMOTE/HEAD → $REMOTE_HEAD)"
say "  remote: $REMOTE"
say "  commit hat: [$SELF_ROLE] (the pre-role hat — process/contracts/role-gate.md § 2a${KIT_INIT_ROLE:+; set by KIT_INIT_ROLE})"
say "  ✓ preflight clean — proceeding."

# =============================================================================
# 2. STAMP — through the existing seams only.
# =============================================================================
step "Stamping the seams"

CONFIG="$ROOT/scripts/config.sh"
COMMITMSG="$ROOT/scripts/githooks/commit-msg"
KWTLIB="$ROOT/scripts/lib/kanban-worktree.sh"

# EVERY OLD VALUE IS DERIVED FROM A SEAM, NEVER TYPED HERE: this script rewrites the
# travelling docs without carrying a literal of the shipped values, and the census below is a measurement.
OLD_PREFIX="$(sed -n 's/^ISSUE_PREFIX="\${ISSUE_PREFIX:-\([^}]*\)}"/\1/p' "$CONFIG" | head -1)"
[ -n "$OLD_PREFIX" ] || kit_refuse 1 config-prefix-default-unreadable \
  "Error: could not read the current ISSUE_PREFIX default out of scripts/config.sh." \
  "Next: restore scripts/config.sh from the kit's copy (git checkout -- scripts/config.sh) and re-run; nothing was written."
# It is matched below as a regex, so it keeps --prefix's shape (config.sh says so beside it).
printf '%s' "$OLD_PREFIX" | grep -qE '^[A-Za-z][A-Za-z0-9]*$' || kit_refuse 1 config-prefix-default-malformed \
  "Error: scripts/config.sh's ISSUE_PREFIX default '$OLD_PREFIX' must be alphanumeric and start with a letter. Nothing was written." \
  "Next: restore scripts/config.sh's ISSUE_PREFIX default to an alphanumeric word starting with a letter (git checkout -- scripts/config.sh), then re-run."
OLD_NAME="$(sed -n 's/^PROJECT_NAME="\${PROJECT_NAME:-\([^}]*\)}"/\1/p' "$CONFIG" | head -1)"
[ -n "$OLD_NAME" ] || kit_refuse 1 config-name-default-unreadable \
  "Error: could not read the current PROJECT_NAME default out of scripts/config.sh." \
  "Next: restore scripts/config.sh from the kit's copy (git checkout -- scripts/config.sh) and re-run; nothing was written."
# The old trunk is the LAST link of kanban-worktree.sh's own resolution chain —
# the named constant that fires when <remote>/HEAD and init.defaultBranch are both
# silent.
OLD_TRUNK="$(sed -n 's/^KWT_TRUNK_LAST_RESORT="\${KWT_TRUNK_LAST_RESORT:-\([^}]*\)}"/\1/p' "$KWTLIB" | head -1)"
[ -n "$OLD_TRUNK" ] || kit_refuse 1 trunk-last-resort-unreadable \
  "Error: could not read KWT_TRUNK_LAST_RESORT out of scripts/lib/kanban-worktree.sh." \
  "Next: restore scripts/lib/kanban-worktree.sh from the kit's copy (git checkout -- scripts/lib/kanban-worktree.sh) and re-run; nothing was written."
NEW_NAME="${PROJECT_NAME_NEW:-$(basename "$ROOT")}"

sed -i.bak -e "s|^ISSUE_PREFIX=.*|ISSUE_PREFIX=\"\${ISSUE_PREFIX:-${PREFIX}}\"|" "$CONFIG"
say "  scripts/config.sh: ISSUE_PREFIX ${OLD_PREFIX} → ${PREFIX}"
if [ -n "$PRD_PREFIX_NEW" ]; then
  sed -i.bak -e "s|^PRD_PREFIX=.*|PRD_PREFIX=\"\${PRD_PREFIX:-${PRD_PREFIX_NEW}}\"|" "$CONFIG"
  say "  scripts/config.sh: PRD_PREFIX → ${PRD_PREFIX_NEW}"
fi
sed -i.bak -e "s|^PROJECT_NAME=.*|PROJECT_NAME=\"\${PROJECT_NAME:-${NEW_NAME}}\"|" "$CONFIG"
say "  scripts/config.sh: PROJECT_NAME ${OLD_NAME} → ${NEW_NAME}"
rm -f "$CONFIG.bak"
printf '\n%s on %s — prefix %s, trunk %s (kit-init.sh --help explains the re-run refusal).\n' \
  "$STAMP_MARK" "$(date +%Y-%m-%d)" "$PREFIX" "$TRUNK" >> "$CONFIG"

# --- the templates ---------------------------------------------------------
# Their BODY prose spells the prefix out in examples. TWO forms are stamped: the
# angle-bracket placeholder (<PREFIX>-NNN) and the config default's own token. A
# substitution that matched neither would leave every minted card with a placeholder id.
TPL_HITS=0
if [ -d "$ROOT/.claude/templates" ]; then
  for t in "$ROOT"/.claude/templates/*.md; do
    [ -e "$t" ] || continue
    hit=0
    if grep -qF "${PREFIX_PLACEHOLDER}" "$t"; then
      sed -i.bak -e "s|${PREFIX_PLACEHOLDER}|${PREFIX}|g" "$t"; rm -f "$t.bak"; hit=1
    fi
    if [ "$PREFIX" != "$OLD_PREFIX" ] && grep -q "${OLD_PREFIX}-" "$t"; then
      # Hide every marker key, rewrite the prefix, put the keys back — nothing else touches
      # the file between the three, so a file carrying more than one marker key keeps both.
      marker_hide "$t"
      sed -i.bak -e "s|${OLD_PREFIX}-|${PREFIX}-|g" "$t"; rm -f "$t.bak"
      marker_restore "$t"
      hit=1
    fi
    [ "$hit" -eq 1 ] && TPL_HITS=$((TPL_HITS+1))
  done
fi
say "  .claude/templates/: prefix (${PREFIX_PLACEHOLDER} and ${OLD_PREFIX}-) → ${PREFIX}- in ${TPL_HITS} template(s)"

# repl_esc <value> <delimiter> — <value>, literal in the replacement half of s<d>…<d>…<d>.
# A legal branch name may carry '&', '|' or '@', so the trunk is escaped, never refused.
repl_esc() { printf '%s' "$1" | sed -e "s/[\\\\&$2]/\\\\&/g"; }
TRUNK_R_PIPE="$(repl_esc "$TRUNK" '|')"
TRUNK_R_AT="$(repl_esc "$TRUNK" '@')"

# The templates carry the explicit placeholder `<trunk>`, stamped here on its own: the
# role-doc substitution below runs only when .claude/roles/ exists.
TRUNK_TPL_HITS=0
if [ -d "$ROOT/.claude/templates" ]; then
  for t in "$ROOT"/.claude/templates/*.md; do
    [ -e "$t" ] || continue
    if grep -q '<trunk>' "$t"; then
      sed -i.bak -e "s|<trunk>|${TRUNK_R_PIPE}|g" "$t"; rm -f "$t.bak"
      TRUNK_TPL_HITS=$((TRUNK_TPL_HITS+1))
    fi
  done
fi
say "  .claude/templates/: <trunk> → ${TRUNK} in ${TRUNK_TPL_HITS} template(s)"

# --- PROJECT.md: the three blanks this run already holds -------------------
# Left blank, the adopter types them again and the two copies can diverge. Every other blank
# is the adopter's.
PM="$ROOT/PROJECT.md"
if [ -f "$PM" ]; then
  PM_HITS="$( { grep -oE "<project name>|${PREFIX_PLACEHOLDER}|<trunk>" "$PM" || true; } | wc -l | tr -d ' ')"
  sed -i.bak -e "s|<project name>|${NEW_NAME}|g" \
             -e "s|${PREFIX_PLACEHOLDER}|${PREFIX}|g" \
             -e "s|<trunk>|${TRUNK_R_PIPE}|g" "$PM"; rm -f "$PM.bak"
  say "  PROJECT.md: <project name>, ${PREFIX_PLACEHOLDER}, <trunk> → ${NEW_NAME}, ${PREFIX}, ${TRUNK} (${PM_HITS} blank(s))"
fi

# --- the ROLE DOCS ---------------------------------------------------------
# Substituted here, then COUNTED (the census below). The tokens:
#   • the prefix — the angle-bracket placeholder, plus the config default's token
#     ONLY in its PLACEHOLDER shape (<TOKEN> followed by a non-digit: -NNN, -XXX).
#     <TOKEN>-<digits> is a PROVENANCE citation and is deliberately left alone:
#     rewriting it would invent a citation to an issue the adopter never had.
#     (The templates above keep their blanket rewrite — a template carries examples.)
#   • the trunk — whole word only, via a delimiter-guarded pattern run TWICE so
#     two adjacent occurrences both land. Without the guard, `development`
#     becomes `<trunk>ment`.
#   • the project name — blanket; every occurrence is the shipped placeholder.
# RECURSIVE on purpose: a parked role doc is one the adopter will one day wake.
md_files() { [ -d "$1" ] && find "$1" -type f -name '*.md' | sort || true; }
census_count() {  # <dir> <ere> [exclude-line-ere] → occurrences across the dir's .md files
  # THE THIRD ARGUMENT mirrors the substitution's marker exemption: every key in $MARKER_KEYS
  # matches the residue pattern `KIT-[^0-9]`, so the two must move together. The exclusion is
  # per LINE, so a placeholder sharing a line with a marker would go uncounted.
  local dir="$1" re="$2" excl="${3:-}" n=0 f
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if [ -n "$excl" ]; then
      n=$(( n + $(grep -vE "$excl" "$f" 2>/dev/null | grep -oE "$re" 2>/dev/null | wc -l | tr -d ' ') ))
    else
      n=$(( n + $(grep -oE "$re" "$f" 2>/dev/null | wc -l | tr -d ' ') ))
    fi
  done < <(md_files "$dir")
  echo "$n"
}
PLACEHOLDER_RE="(${PREFIX_PLACEHOLDER}|${OLD_PREFIX}-[^0-9])"
# `(^|…)` IS AN ERE EXTENSION: on a `grep` stricter than the system one it matches nothing
# and the CENSUS under-reports. `sed -E` handles it, so the tree is rewritten right and only
# the printed count would be wrong. The floor stays git + a POSIX shell rather than naming a
# grep. When this file is open for another reason, replace it with a portable equivalent
# proven against a strict and a lenient matcher.
# ere_lit <value> — <value> as an ERE matching only itself, inside s|…| or s@…@. The old trunk
# and name are whatever the seams' defaults say, so they are matched literally.
ere_lit() { printf '%s' "$1" | sed -e 's/[]$.*(){}+?|[@]/[&]/g' -e 's/[\\^]/\\&/g'; }
TRUNK_LIT="$(ere_lit "$OLD_TRUNK")"
TRUNK_RE="(^|[^A-Za-z])${TRUNK_LIT}([^A-Za-z]|\$)"
NAME_RE="$(ere_lit "$OLD_NAME")"

ROLES_DIR="$ROOT/.claude/roles"
if [ -d "$ROLES_DIR" ]; then
  RD_BEFORE_P="$(census_count "$ROLES_DIR" "$PLACEHOLDER_RE" "$MARKER_EXCL_RE")"
  RD_BEFORE_T="$(census_count "$ROLES_DIR" "$TRUNK_RE")"
  RD_BEFORE_N="$(census_count "$ROLES_DIR" "$NAME_RE")"
  for d in "$ROLES_DIR" "$ROOT/.claude/templates"; do
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      sed -i.bak -e "s|${PREFIX_PLACEHOLDER}|${PREFIX}|g" "$f"; rm -f "$f.bak"
      if [ "$PREFIX" != "$OLD_PREFIX" ]; then
        marker_hide "$f"
        sed -i.bak -E -e "s|${OLD_PREFIX}-([^0-9])|${PREFIX}-\1|g" "$f"; rm -f "$f.bak"
        marker_restore "$f"
      fi
      if [ "$TRUNK" != "$OLD_TRUNK" ]; then
        sed -i.bak -E "s@(^|[^A-Za-z])${TRUNK_LIT}([^A-Za-z]|\$)@\1${TRUNK_R_AT}\2@g" "$f"
        sed -i.bak -E "s@(^|[^A-Za-z])${TRUNK_LIT}([^A-Za-z]|\$)@\1${TRUNK_R_AT}\2@g" "$f"
      fi
      [ "$NEW_NAME" = "$OLD_NAME" ] || sed -i.bak -E -e "s|${NAME_RE}|${NEW_NAME}|g" "$f"
      rm -f "$f.bak"
    done < <(md_files "$d")
  done
  say "  .claude/roles/: prefix placeholders ${RD_BEFORE_P} → $(census_count "$ROLES_DIR" "$PLACEHOLDER_RE" "$MARKER_EXCL_RE"), trunk '${OLD_TRUNK}' ${RD_BEFORE_T} → $(census_count "$ROLES_DIR" "$TRUNK_RE"), name '${OLD_NAME}' ${RD_BEFORE_N} → $(census_count "$ROLES_DIR" "$NAME_RE")"
else
  say "  .claude/roles/: absent — nothing to substitute (copy the role docs if you want them stamped)"
fi

# --- the role set: every ENFORCING script seam at once ---------------------
# THE CANONICAL READ — byte-identical to scripts/lib/role-set.sh's _kit_role_base (this script
# does not source lib/role-set.sh; the self-test holds the sites identical). FALLBACK POLICY
# HERE: fatal — an initializer that cannot read the set it is about to rewrite must not guess.
OLD_ROLES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$COMMITMSG" | head -1)"
[ -n "$OLD_ROLES" ] || { echo "Error: could not read ROLE_PREFIXES out of scripts/githooks/commit-msg." >&2; exit 1; }   # exit-class: internal
if [ -n "$ROLES_NEW" ]; then
  # NOTE the '@' delimiter: the role set is a '|'-separated ERE alternation, so
  # the usual s|…|…| would be cut in half by its own data.
  # EVERY SEAM THAT ENFORCES THE SET, DERIVED rather than listed: a seam left unstamped
  # refuses the project's own roles.
  # NON-RECURSIVE, AND THAT IS THE WHOLE SAFETY OF IT: a recursive sweep reaches the self-test
  # under scripts/test/, which asserts what the kit SHIPS, and would rewrite its assertions to
  # match what they measure. The glob excludes it by shape.
  # Substring safety rests on the already-lived refusal (OLD_ROLES is the shipped alternation,
  # not one short token); the glob bounds the blast radius. Keep it.
  STAMPED_SEAMS="$( { grep -lF -- "$OLD_ROLES" "$ROOT"/scripts/*.sh "$ROOT"/scripts/githooks/* 2>/dev/null || true; } )"
  # ASSERTED, NOT ASSUMED: an empty derivation means the tree moved under this run, and
  # stamping nothing while reporting success is the failure to avoid.
  [ -n "$STAMPED_SEAMS" ] || {
    echo "Error: no shipped script carries the role set that was just read out of scripts/githooks/commit-msg — refusing to report a stamping that did not happen." >&2; exit 1; }   # exit-class: internal
  STAMPED_REL=""
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    sed -i.bak -e "s@${OLD_ROLES}@${ROLES_NEW}@g" "$f"; rm -f "$f.bak"
    STAMPED_REL="${STAMPED_REL}${STAMPED_REL:+ }${f#"$ROOT"/}"
  done <<STAMP_EOF
$STAMPED_SEAMS
STAMP_EOF
  # Nothing rewrites the hook's help text: it derives the list from ROLE_PREFIXES at print time.
  ROLES="$ROLES_NEW"
  # The receipt names what was actually stamped.
  say "  role set → '${ROLES}' in ${STAMPED_REL}"
else
  ROLES="$OLD_ROLES"
  say "  role set left as copied: '${ROLES}' (change it with --roles)"
fi
# This script's own commits use SELF_ROLE (the pre-role hat), not a member picked from ROLES.

# --- the gate command ---
case "$GATE_MODE" in
fill)
  # Insert the record directly under `GATES=(`. The command travels through
  # ENVIRON, not `awk -v`: -v interprets backslash escapes, and a gate command is
  # not ours to rewrite. `cat >` rather than `mv` keeps the file's mode bits.
  KIT_INIT_GATE_RECORD="  \"gate|core|${GATE_CMD}\"" \
    awk '{ print } /^GATES=\($/ && !done { print ENVIRON["KIT_INIT_GATE_RECORD"]; done=1 }' \
    "$VERIFY" > "$VERIFY.tmp"
  cat "$VERIFY.tmp" > "$VERIFY"; rm -f "$VERIFY.tmp"
  chmod +x "$VERIFY"
  grep -qF "\"gate|core|${GATE_CMD}\"" "$VERIFY" \
    || { echo "Error: the gate record did not land in scripts/verify.sh's GATES table." >&2; exit 1; }   # exit-class: internal
  say "  scripts/verify.sh: GATES table was empty — filled with \"gate|core|${GATE_CMD}\" (extend the table as you grow)"
  ;;
write)
  cat > "$ROOT/scripts/verify.sh" <<EOF
#!/usr/bin/env bash
# KIT-CLASS: MIXED — kit pattern (one gate runner, uniform invocation), PROJECT gates. See process/EXTRACTION.md.
# scripts/verify.sh — the one-shot quality-gate runner. GENERATED by kit-init.sh
# around a single gate command. It is deliberately smaller than the kit's own
# frame: one gate, one summary. When you need a second gate, a --quick/--scope
# split or a guard floor, adopt the full frame (the version of this file in the
# kit's own scripts/ directory) and declare your gates in its GATES table.
#
# Every role runs THIS, in this order, instead of re-deriving commands from prose.
# finish-pr.sh refuses to land unless this file exists, is executable, is tracked
# at HEAD, and has no uncommitted modifications.
#
# EXIT STATUS — the frame's, never the gate's own: 0 green; 1 the gate FAILED; 3 the
# gate COULD NOT RUN (its command was not found or not executable: 127 or 126). The
# gate's own code is kept in the printed line. Callers read these values — the
# landing script names a 3 "COULD NOT RUN" — so a gate that fails with its own 2 or 3
# must not reach them as the runner's.
set -uo pipefail
REPO_ROOT="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")/.." && pwd)"
cd "\$REPO_ROOT"

# --quick and --scope are ACCEPTED and IGNORED here: finish-pr.sh calls
# \`verify.sh --quick\`, and a generated single-gate runner has nothing to skip.
# They are accepted rather than rejected so the landing path works on day one.
for a in "\$@"; do
  case "\$a" in
    --quick|--scope|-*) ;;
    *) ;;
  esac
done

echo "── gate: ${GATE_CMD}"
${GATE_CMD}
GATE_RC=\$?

# The gate's code, mapped onto the frame's: 126/127 is a gate that never ran (an
# UNKNOWN, not a failure); any other non-zero is a failure, whatever number it used.
P=0; F=0; U=0
if [ "\$GATE_RC" -eq 0 ]; then
  LINE="PASS  ${GATE_CMD}"; P=1; STATUS=0
elif [ "\$GATE_RC" -eq 126 ] || [ "\$GATE_RC" -eq 127 ]; then
  LINE="UNRUNNABLE  ${GATE_CMD} (rc=\$GATE_RC — the command never executed; NOTHING was measured)"; U=1; STATUS=3
else
  LINE="FAIL  ${GATE_CMD} (rc=\$GATE_RC)"; F=1; STATUS=1
fi

# The frame's summary block, in the frame's shape: marker, the gate's line, the counts.
echo ""
echo "═══ verify.sh summary ═══"
echo "\$LINE"
echo "───"
echo "gates declared: 1 · ran: \$(( P + F )) · passed: \$P · failed: \$F · could not run: \$U · skipped: 0"
if [ "\$U" -gt 0 ]; then echo "NOTE: 1 gate(s) could NOT RUN — that is an UNKNOWN, not a measured failure."; fi
exit "\$STATUS"
EOF
  chmod +x "$ROOT/scripts/verify.sh"
  # The generated runner speaks the FRAME's statuses, not its gate's; the self-test drives
  # this heredoc through kit-init and holds its count line to the frame's shape.
  say "  scripts/verify.sh: written around '${GATE_CMD}' (no runner existed)"
  ;;
*)
  say "  scripts/verify.sh: left as copied (present + executable — finish-pr.sh's landing precondition)"
  if verify_is_empty_frame; then
    say "     ⚠ its GATES table is EMPTY — the frame refuses to run, so finish-pr.sh cannot land anything yet."
    say "       Declare your gates in that table by hand (a re-run of kit-init refuses; --gate-command was for this run)."
  fi
  ;;
esac

# =============================================================================
# 3. BOARD — folders + .gitkeeps, progress.md, ARCHIVE.md, .gitignore.
# =============================================================================
step "Creating the board"

for d in "${BOARD_FOLDERS[@]}"; do
  mkdir -p "$ROOT/progress/$d"
  # .gitkeep, because git does not track an empty directory: a fresh CLONE would have no
  # board, and move-issue.sh ABORTS on a missing target folder.
  [ -e "$ROOT/progress/$d/.gitkeep" ] || : > "$ROOT/progress/$d/.gitkeep"
done
# THE BOARD'S OWN FILES ARE COUNTED, one per board folder: a .gitkeep the project keeps deeper under progress/
# is the project's, and counting it failed this run after it had stamped.
KEEPS=0
for d in "${BOARD_FOLDERS[@]}"; do
  [ ! -f "$ROOT/progress/$d/.gitkeep" ] || KEEPS=$((KEEPS + 1))
done
if [ "$KEEPS" -ne "$GITKEEP_EXPECTED" ]; then
  echo "Error: expected $GITKEEP_EXPECTED .gitkeep files, one in each board folder under progress/, found $KEEPS." >&2; exit 1   # exit-class: internal
fi
say "  progress/: ${#BOARD_FOLDERS[@]} folders, ${KEEPS}/${GITKEEP_EXPECTED} .gitkeep files ✓"

if [ ! -f "$ROOT/progress.md" ]; then
  cat > "$ROOT/progress.md" <<EOF
# progress.md

The running log of activity in this project. All roles append entries here. The
kanban folders under \`progress/\` are the source of truth for *current* status —
this file is the *history*.

## Status quick reference

Run \`ls \$(ls -d progress/*/ | grep -v -e /done/ -e /history/)\`
to see the board (all but the long \`done/\` and \`history/\`). \`declined/\` is terminal — a card considered and refused, kept for the reason it carries. Each filename is \`${PREFIX}-NNN-<slug>.md\`; the folder is the status.
\`./scripts/check-board.sh\` reports board drift. Older entries rotate into
\`progress/history/\` via \`./scripts/archive-progress.sh\`.

## How to write an entry

Two shapes below are REQUIRED, not stylistic — a script reads each one:

- the \`## Log\` heading itself: check-board.sh probes for it
  (\`## Log\` alone, or followed by a space and more text — \`## Log:\` and \`## Logistics\` do not count) before it can report this section's size;
- a dated \`###\` boundary per session: archive-progress.sh splits this file on
  \`### YYYY-MM-DD\` when it rotates, so each session's entries sit under ONE
  heading. **\`###\`, not \`##\`, and that is load-bearing rather than stylistic.**
  The tools that read the \`## Log\` *section* scan from its heading to the next
  \`##\`: check-board.sh's [c] log arm and its [n] kit-feedback-line arm, and
  this initializer's already-lived probe. An entry written as \`## YYYY-MM-DD\` therefore *terminates the section it
  is supposed to be inside* — the size arm measures only the preamble and reports
  healthy forever, and the lived probe counts zero log lines, so a repository with a
  full history reads as new.

One more line is read, as a warning only, when \`PROJECT.md\`'s \`kit-feedback:\` is
\`auto\` (the default): check-board.sh's [n] kit-feedback-line arm looks in the newest
entry for a closing \`kit-feedback: none\` or \`kit-feedback: K-NN[, K-NN…]\` line (a
dispatched leg's \`kit-finding:\` line answers it too; \`process/MANUAL.md\` § Kit
feedback) and warns when it is absent.

\`\`\`markdown
### YYYY-MM-DD [Role] <session title>

- what was decided, deviated from, skipped, or handed off.
\`\`\`

Everything below the next heading is history; nothing above it is.

## Log
EOF
  say "  progress.md: skeleton written (## Log + the dated-heading convention)"
else
  say "  progress.md: already present with a '## Log' heading — left alone"
fi

if [ ! -f "$ROOT/ARCHIVE.md" ]; then
  cat > "$ROOT/ARCHIVE.md" <<EOF
# ARCHIVE.md

One-line summaries of issues swept off the active board out of
\`progress/qa_complete/\`. The full bodies live in \`progress/done/\`.

The heading below must read exactly \`## Archived\`: archive.sh refuses to
sweep without it, and inserts each new line immediately beneath it.

## Archived
EOF
  say "  ARCHIVE.md: stub written (with the exact '## Archived' heading archive.sh requires)"
else
  say "  ARCHIVE.md: already present with '## Archived' — left alone"
fi

# The kanban worktree and its lock live at the repo root and are NEVER tracked.
# Without these entries every board move leaves the tree looking dirty.
#
# The hat file (lib/hat-file.sh) is SESSION STATE, never repository content (role-gate.md § 2):
# tracked, it forks per branch and reaches a landing as a merge conflict.
touch "$ROOT/.gitignore"
IGN_ADDED=0
for entry in '.kanban-wt/' '.kanban-wt.lock/' '.kanban-wt.lock.reap/' "$KIT_HAT_FILE_REL" '.env' '.env.*' '!.env.example'; do
  grep -qxF "$entry" "$ROOT/.gitignore" || { printf '%s\n' "$entry" >> "$ROOT/.gitignore"; IGN_ADDED=$((IGN_ADDED+1)); }
done
if [ "$IGN_ADDED" -eq 1 ]; then _ign_word=entry; else _ign_word=entries; fi
say "  .gitignore: ${IGN_ADDED} ${_ign_word} added (kanban worktree, $KIT_HAT_FILE_REL, .env secrets)"

# =============================================================================
# 4. HOOKS
# =============================================================================
step "Wiring the git hooks"
# THE MODE BIT IS REPAIRED HERE, before § 5's commit, so it reaches the trunk and every clone
# (setup.sh repairs only its own checkout). A hand copy can drop it, and git then IGNORES a
# non-executable hook and the commit succeeds.
chmod +x "$ROOT"/scripts/githooks/* 2>/dev/null || true
git -C "$ROOT" config core.hooksPath scripts/githooks
say "  core.hooksPath = scripts/githooks  (proven below by a real rejected commit)"

# The Claude Code hooks are separate from the git hooks above. The copy is made only when asked.
if [ "$ENABLE_HOOKS" = "true" ]; then
  if [ -e "$ROOT/.claude/settings.json" ]; then
    say "  .claude/settings.json: already identical to the example — left alone"
  else
    cp "$ROOT/.claude/settings.json.example" "$ROOT/.claude/settings.json"
    say "  .claude/settings.json: copied from the example (--enable-hooks) — the Claude Code hooks are on from the next session"
  fi
fi

# The modules named by --with, enabled through the one program that enables them. The seams are stamped by now,
# so a module's files arrive carrying this project's prefix, trunk and name.
if [ ${#WITH_NAMES[@]} -gt 0 ]; then
  step "Enabling modules (--with)"
  for _wn in "${WITH_NAMES[@]}"; do
    _wrc=0; _wo="$("$ROOT/scripts/module.sh" enable "$_wn" 2>&1)" || _wrc=$?
    # module.sh ends by telling the caller to commit; this script commits next.
    # ...and its "NOTHING WAS CHANGED" speaks for the module alone, which is no longer the whole tree's state.
    printf '%s\n' "$_wo" | awk '/^Nothing is committed\./ { exit } /NOTHING WAS CHANGED/ { next } { l[++n] = $0 } END { while (n && l[n] == "") n--; for (i = 1; i <= n; i++) print "  " l[i] }'
    [ "$_wrc" -eq 0 ] || kit_refuse 1 module-enable-after-stamp \
      "Error: module $_wn did not enable (exit $_wrc; scripts/module.sh said why above, and placed nothing of it); the tree is stamped and not committed." \
      "Next: fix what is named above, then finish by hand: ./scripts/module.sh enable $_wn (and each --with module after it), then git add -A and commit the initialization. kit-init does not run twice, so do not re-run it."
  done
  say "  modules enabled: ${WITH_NAMES[*]} (recorded in process/MODULES; committed with the rest below)"
fi

# The closing words about the Claude Code hooks, printed on every successful exit.
hooks_note() {
  [ ! -e "$ROOT/.claude/settings.json" ] || return 0
  [ -f "$ROOT/.claude/settings.json.example" ] || return 0
  say ""
  say "  The Claude Code hooks are OFF. To turn them on, in your own terminal, at the project root:"
  say "      cp .claude/settings.json.example .claude/settings.json"
  say "  then restart the session — or approve the prompt, if an interactive session shows one."
}

# =============================================================================
# 5. COMMIT + PUSH — the board must exist ON THE TRUNK.
#
# Not a nicety: move-issue.sh operates inside .kanban-wt/, which is reset --hard
# to <remote>/<trunk> on every op. A board that exists only in this checkout is
# invisible to every board script.
# =============================================================================
step "Committing the initialized tree to $TRUNK"
ADD_PATHS=()
for p in "${KIT_COMMIT_PATHS[@]}"; do
  [ -e "$ROOT/$p" ] && ADD_PATHS+=("$p")
done
# The paths an enabled module placed (the record's rows) join the commit, wherever they are.
if [ ${#WITH_NAMES[@]} -gt 0 ]; then
  for _wn in "${WITH_NAMES[@]}"; do
    while read -r _mk _ms _mp _mx; do
      case "$_mk" in file|block) if [ -e "$ROOT/$_mp" ]; then ADD_PATHS+=("$_mp"); fi ;; esac
    done <<WITH_ROWS_EOF
$( ( set +e; KIT_MOD_ROOT="$ROOT"; KIT_MOD_TMP="${TMPDIR:-/tmp}"; . "$SCRIPT_DIR/lib/modules.sh" && kit_mod_rows "$_wn" ) )
WITH_ROWS_EOF
  done
fi
git -C "$ROOT" add -A -- "${ADD_PATHS[@]}"
if git -C "$ROOT" diff --cached --quiet; then
  say "  nothing to commit (tree already matches)"
else
  git -C "$ROOT" diff --cached --name-only | sed 's/^/    /'
  ki_commit -q -m "[$SELF_ROLE] kit-init: initialize the kit — prefix $PREFIX, trunk $TRUNK"
  # THROUGH THE RETRY HELPER, here and at the self-check pushes below: a bare push that loses
  # a race leaves the commit local. Its rebase-on-rejection is safe because the preflight
  # guarantees this checkout is ON the trunk.
  git_push_with_retry "$ROOT" "$REMOTE" "$TRUNK"
  say "  committed + pushed → $REMOTE/$TRUNK"
fi

if [ "$RUN_SELFCHECK" != "true" ]; then
  step "Self-check SKIPPED (--skip-self-check)"
  say "  Nothing has been PROVEN. Run ./scripts/kit-init.sh --help and read the note on this flag."
  hooks_note
  exit 0
fi

# =============================================================================
# 6. THE SELF-CHECK.
#
# The four things that must work on day one or the board is fiction — a card can be MINTED
# with the right identity, MOVED between columns, the board REPORTS clean, and the commit-msg
# hook FIRES — plus two invariants: a hat declaration is session state, and the census.
# Out of day-one scope: the finish-pr merge cases and the archive sweep; scripts/test/run.sh
# covers those in a throwaway sandbox.
# =============================================================================
step "Self-check — prefix $PREFIX, trunk $TRUNK, role [$SELF_ROLE]"

SC_FAIL=0
sc_ok()   { printf '  ✓ %s\n' "$1"; }
sc_bad()  { printf '  ✗ %s\n' "$1" >&2; SC_FAIL=$((SC_FAIL+1)); }

SCRATCH_ID="${PREFIX}-${SCRATCH_NUM}"
SCRATCH_FILE="${SCRATCH_ID}-${SCRATCH_SLUG}.md"

# --- (1) mint a scratch card through the real creation path -----------------
# The output is captured and REPLAYED on failure, like (2)'s: a refusal that hides its cause
# trains the reader to re-run.
MINT_OUT="$("$ROOT/scripts/new-issue.sh" "$SCRATCH_SLUG" --id "$SCRATCH_ID" 2>&1)" && MINT_RC=0 || MINT_RC=$?
if [ "$MINT_RC" -eq 0 ] && [ -f "$ROOT/progress/todo/$SCRATCH_FILE" ]; then
  sc_ok "minted progress/todo/$SCRATCH_FILE"
  # The identity check a silent substitution no-op would fail: the frontmatter id
  # must carry the REAL prefix, not the template's placeholder.
  if [ "$(kit_card_field "$ROOT/progress/todo/$SCRATCH_FILE" id)" = "$SCRATCH_ID" ]; then
    sc_ok "frontmatter carries 'id: ${SCRATCH_ID}' — the prefix reached the template body"
  else
    sc_bad "frontmatter id is '$(kit_card_field "$ROOT/progress/todo/$SCRATCH_FILE" id)', expected '${SCRATCH_ID}'"
  fi
  git -C "$ROOT" add "progress/todo/$SCRATCH_FILE"
  ki_commit -q -m "[$SELF_ROLE] kit-init self-check: mint scratch card $SCRATCH_ID"
  git_push_with_retry "$ROOT" "$REMOTE" "$TRUNK"
else
  sc_bad "could not mint $SCRATCH_ID via scripts/new-issue.sh (exit $MINT_RC):"
  if [ -n "$MINT_OUT" ]; then
    printf '%s\n' "$MINT_OUT" | sed 's/^/      /' >&2
  else
    printf '      (the command printed nothing; the card simply did not appear at progress/todo/%s)\n' "$SCRATCH_FILE" >&2
  fi
fi

# --- (2) move it through TWO columns ----------------------------------------
if [ "$SC_FAIL" -eq 0 ]; then
  for col in in_progress dev_complete; do
    # The move's own output is captured and REPLAYED on failure — a self-check
    # that says only "it did not work" sends the reader back to reading.
    if MV_OUT="$("$ROOT/scripts/move-issue.sh" "$SCRATCH_ID" "$col" --role "$SELF_ROLE" \
         --note "kit-init self-check → $col" 2>&1)"; then
      sc_ok "moved $SCRATCH_ID → progress/$col/"
    else
      sc_bad "move-issue.sh could not move $SCRATCH_ID → $col:"
      printf '%s\n' "$MV_OUT" | sed 's/^/      /' >&2
      break
    fi
  done
fi

# --- (3) the board reports clean --------------------------------------------
# CLAUDE_PROJECT_DIR is passed explicitly: check-board.sh honours it over its own
# location, so an inherited value from another repo's session would have it report
# on THAT board instead of this one.
BOARD_OUT="$(CLAUDE_PROJECT_DIR="$ROOT" "$ROOT/scripts/check-board.sh" 2>&1 || true)"
# THE VERDICT LINE DECIDES. Nothing else does: re-scanning the rendered ⚠ lines would make this
# a second parser of a human-readable format, and advisory lines would fail installs.
# (scripts/release.sh gate (d) keys on the verdict line the same way.)
if grep -q -- 'board-drift: clean' <<< "$BOARD_OUT"; then
  sc_ok "check-board.sh: clean"
else
  # The verdict is not clean. EXACTLY ONE cause is tolerable: a commit that predates this
  # run predates the attribution rule this run installs.
  # NOT REDUNDANT WITH check-board.sh ARM (e)'s scoping. Arm (e) asks "was the rule in force
  # when this commit was made" (after the hook FILE arrived); this asks "did THIS RUN cause
  # the finding" (after KI_BASE_SHA). The boundaries differ on purpose; keep both.
  #
  # Advisory sections are dropped by their OWN DECLARATION: an arm that reports without
  # deciding says "reports only" in its header line, and everything under it is skipped until
  # the next "[x]" or "[+name]" section. "reports only" IS A MACHINE CONTRACT: specified in
  # process/contracts/drift-report.md § 4 item 5 (and § 5 for check-board.d arms), produced by
  # check-board.sh's advisory headers, consumed here. Change it in all three.
  # THE HEADER LINE IS NOT SKIPPED unless the arm declared itself advisory: arms [b] and [c]
  # print their finding ON the header line.
  KI_FINDINGS="$(printf '%s\n' "$BOARD_OUT" | awk '
      /^\[([a-z]|\+[A-Za-z0-9._-]+)\]/ { adv = (index($0, "reports only") > 0) }
      adv          { next }
                   { print }
    ' | grep '⚠' | grep -v '^──' || true)"

  KI_PREKIT=""; KI_REAL=""
  while IFS= read -r ki_line; do
    [ -n "$ki_line" ] || continue
    case "$ki_line" in
      *"lacks a [Role] prefix"*|*"carries a generated trailer"*)
        # BOTH HISTORY ARMS: arm [h] (a tool trailer) shares arm (e)'s rule epoch, the hook
        # FILE's arrival, so a trailer committed before THIS RUN wired core.hooksPath gets
        # the same tolerance and the same boundary as a missing prefix.
        ki_sha="$(printf '%s' "$ki_line" | sed -n 's/.*⚠[[:space:]]*\([0-9a-f]\{7,\}\)[[:space:]].*/\1/p')"
        if [ -n "$ki_sha" ] && [ -n "$KI_BASE_SHA" ] \
           && git -C "$ROOT" merge-base --is-ancestor "$ki_sha" "$KI_BASE_SHA" >/dev/null 2>&1; then
          KI_PREKIT="${KI_PREKIT}${ki_line}
"
        else
          KI_REAL="${KI_REAL}${ki_line}
"
        fi ;;
      *) KI_REAL="${KI_REAL}${ki_line}
" ;;
    esac
  done <<KI_EOF
$KI_FINDINGS
KI_EOF

  if [ -z "$KI_REAL" ] && [ -n "$KI_PREKIT" ]; then
    sc_ok "check-board.sh: the only findings are commits predating this run, which the attribution rules did not yet bind"
  elif [ -z "$KI_REAL" ]; then
    # The verdict is dirty and nothing this script can attribute explains it: say exactly
    # that. STATED LIMIT: a lettered arm that sets the verdict while printing NO ⚠ line is invisible here (a deciding extension arm prints one).
    sc_ok "check-board.sh: no finding this run can attribute to itself (the report's verdict is not clean; its lines are below)"
  else
    sc_bad "check-board.sh reported drift:"
    printf '%s\n' "$KI_REAL" | sed '/^$/d' >&2
  fi

  # CONTEXT, AFTER THE DECISION AND NEVER PART OF IT. Printed so the operator sees the
  # whole report, and separated so nobody mistakes it for the reason.
  KI_CONTEXT="$(printf '%s\n' "$BOARD_OUT" | grep '⚠' | grep -v '^──' || true)"
  if [ -n "$KI_CONTEXT" ]; then
    echo "    (the full report's advisory and informational lines, for context — not the basis of the result above:)" >&2
    printf '%s\n' "$KI_CONTEXT" | sed 's/^/      /' >&2
  fi
fi

# --- (4) the commit-msg hook FIRES (this is the core.hooksPath proof) -------
# git's own stderr is the diagnosis: a non-executable hook is IGNORED ("not set as
# executable") and the commit succeeds — a mode problem, not a core.hooksPath one.
# `|| _ki_hook_rc=$?`, NOT `; _ki_hook_rc=$?`: under `set -e` the rejection (rc=1, the
# healthy outcome) would kill the run at the assignment.
_ki_hook_rc=0
_ki_hook_out="$(ki_commit --allow-empty -q -m "kit-init self-check: this subject has no role tag" 2>&1)" || _ki_hook_rc=$?
if [ "$_ki_hook_rc" -eq 0 ]; then
  case "$_ki_hook_out" in
    *"not set as executable"*|*"hook was ignored"*)
      sc_bad "the commit-msg hook was IGNORED because it is not executable — core.hooksPath IS set; the file's mode is the problem. Fix: chmod +x scripts/githooks/*" ;;
    *)
      sc_bad "the commit-msg hook did NOT reject a prefix-less subject — core.hooksPath is not in effect" ;;
  esac
  git -C "$ROOT" reset -q --hard HEAD~1
else
  sc_ok "commit-msg hook REJECTED a prefix-less subject (core.hooksPath is live)"
  if ki_commit --allow-empty -q -m "[$SELF_ROLE] kit-init self-check: commit-msg hook accepts a role-tagged subject"; then
    sc_ok "…and ACCEPTED '[$SELF_ROLE] …'"
    git_push_with_retry "$ROOT" "$REMOTE" "$TRUNK"
  else
    sc_bad "the hook rejected a correctly tagged subject '[$SELF_ROLE] …' — check ROLE_PREFIXES"
  fi
fi

# --- (5) a hat declaration is SESSION STATE, not repository content ----------
# DECLARE a hat the way an actor would, then assert the repository does not see
# it. An ignore entry nobody exercised is a promise, not a guarantee.
SR_FILE="$ROOT/$KIT_HAT_FILE_REL"; SR_DIR="$(dirname "$SR_FILE")"; SR_PRE_EXISTING=false
[ -f "$SR_FILE" ] && SR_PRE_EXISTING=true
mkdir -p "$SR_DIR"
[ "$SR_PRE_EXISTING" = true ] || printf 'Dev\n' > "$SR_FILE"
if git -C "$ROOT" status --porcelain --untracked-files=all | grep -F -- "$KIT_HAT_FILE_REL" >/dev/null; then
  sc_bad "a hat declaration shows up in git status — $KIT_HAT_FILE_REL is not ignored (role-gate.md § 2)"
else
  sc_ok "a hat declaration is invisible to git status — session state, not repository content"
fi
[ "$SR_PRE_EXISTING" = true ] || { rm -f "$SR_FILE"; rmdir "$SR_DIR" 2>/dev/null || true; }

# --- (6) THE CENSUS — asserted rather than promised --------------------------
# process/contracts/config-seam.md: the shipped values in the travelling files are COUNTED,
# by the adopter. A token whose new value EQUALS the shipped one is skipped: counting it
# would fail the adopter for agreeing with the kit.
CENSUS_TOTAL=0
census_report() {  # <label> <ere> <changed?> [exclude-line-ere]
  local label="$1" re="$2" changed="$3" excl="${4:-}" n=0 d
  if [ "$changed" != "true" ]; then
    sc_ok "census — ${label}: not counted (your value is the shipped one)"
    return
  fi
  for d in "$ROOT/.claude/roles" "$ROOT/.claude/templates"; do
    n=$(( n + $(census_count "$d" "$re" "$excl") ))
  done
  CENSUS_TOTAL=$(( CENSUS_TOTAL + n ))
  if [ "$n" -eq 0 ]; then sc_ok "census — ${label}: 0 in .claude/roles + .claude/templates"
  else sc_bad "census — ${label}: ${n} occurrence(s) survive in .claude/roles + .claude/templates"; fi
}
# NO COLON IN THIS LABEL: the harness asserts on `census — prefix placeholders[^:]*: 0 in`.
# `$MARKER_EXCL_RE` lists every marker key's own word, with no trailing colon of its own.
census_report "prefix placeholders (${PREFIX_PLACEHOLDER} / ${OLD_PREFIX}-, excluding the marker keys)" "$PLACEHOLDER_RE" "true" "$MARKER_EXCL_RE"
census_report "trunk '${OLD_TRUNK}'"       "$TRUNK_RE" "$( [ "$TRUNK" != "$OLD_TRUNK" ] && echo true || echo false )"
census_report "project name '${OLD_NAME}'" "$NAME_RE"  "$( [ "$NEW_NAME" != "$OLD_NAME" ] && echo true || echo false )"

# THE MARKERS SURVIVED — one row PER KEY, so a stamped `<PREFIX>-DISPOSITION:` or `<PREFIX>-FEEDBACK`
# is caught exactly as a stamped `<PREFIX>-CLASS:` is. The defaced spelling must be ABSENT for every key; the key
# must be PRESENT only for KIT-CLASS: (contracts/initializer.md § 2: either alone passes on deleted
# markers), because every role doc carries a class while a disposition marker may legitimately be
# gone (its file removed on purpose).
for mkey in $MARKER_KEYS; do
  mk_ok=0; mk_bad=0
  for d in "$ROOT/.claude/roles" "$ROOT/.claude/templates"; do
    # `|| true` INSIDE the substitution is load-bearing: a no-match grep under pipefail would
    # abort `set -e` on a healthy tree.
    mk_ok=$((  mk_ok  + $( { grep -rl "$mkey" "$d" 2>/dev/null || true; } | wc -l | tr -d ' ') ))
    mk_bad=$(( mk_bad + $( { grep -rl "${PREFIX}-${mkey#KIT-}" "$d" 2>/dev/null || true; } | wc -l | tr -d ' ') ))
  done
  if [ "$mk_bad" -gt 0 ]; then
    sc_bad "protected names: ${mk_bad} file(s) now read '${PREFIX}-${mkey#KIT-}' — the stamper rewrote a convention's KEY or a shipped name, not a value"
  elif [ "$mk_ok" -eq 0 ] && [ "$mkey" = KIT-CLASS: ]; then
    sc_bad "protected names: NONE found carrying '${mkey}' in .claude/roles + .claude/templates — expected the shipped markers to be intact"
  else
    sc_ok "protected names intact — ${mk_ok} file(s) carry '${mkey}', 0 read '${PREFIX}-${mkey#KIT-}'"
  fi
done
# Reported, never asserted: <TOKEN>-<digits> is a provenance citation, and
# rewriting it would manufacture a reference the adopter's history never had.
PROV=0
for d in "$ROOT/.claude/roles" "$ROOT/.claude/templates"; do
  PROV=$(( PROV + $(census_count "$d" "${OLD_PREFIX}-[0-9]") ))
done
say "  ℹ ${PROV} provenance citation(s) of the shape ${OLD_PREFIX}-<digits> remain, on purpose — delete them by hand if they distract."

# --- (7) leave the board pristine -------------------------------------------
LEFTOVER="$(find "$ROOT/progress" -type f -name "${SCRATCH_ID}-*.md" 2>/dev/null | head -1)"
if [ -n "$LEFTOVER" ]; then
  git -C "$ROOT" rm -q "$LEFTOVER"
  ki_commit -q -m "[$SELF_ROLE] kit-init self-check: remove the scratch card — the board is yours, empty"
  git_push_with_retry "$ROOT" "$REMOTE" "$TRUNK"
  sc_ok "scratch card removed — the board is empty (its life stays in the trunk history)"
fi

step "Result"
if [ "$SC_FAIL" -eq 0 ]; then
  say "  ✓ kit-init COMPLETE and PROVEN — prefix $PREFIX, trunk $TRUNK, role tag [$SELF_ROLE] …"
  say ""
  say "  Next: write your project doc + adapter, fill scripts/config.sh's CODE_GLOBS and TEST_GLOBS,"
  if [ -n "$GATE_MODE" ]; then
    say "  extend scripts/verify.sh's gate table as the project grows, then write PRD-001"
  else
    say "  declare your gates in scripts/verify.sh, then write PRD-001"
  fi
  say "  (SEED step 6: ./scripts/new-prd.sh <slug>), then mint the first issue from its stories:"
  say ""
  # The FIRST id is printed as a literal: on this empty board next-id.sh correctly refuses
  # (process/contracts/id-minting.md: where numbering starts is a decision). next-id.sh takes
  # over from the second mint.
  say "      ./scripts/new-issue.sh <slug> --id ${PREFIX}-001      # the FIRST id: this board is empty,"
  say "                                                    # so next-id.sh correctly refuses"
  say "      ./scripts/new-issue.sh <slug> --id \"\$(./scripts/next-id.sh)\"   # every mint AFTER the first"
  say ""
  say "  Declare your hat before you commit anything: mkdir -p $(dirname "$KIT_HAT_FILE_REL"), then write"
  say "  $KIT_HAT_FILE_REL, one line  <Role> <scope>"
  say "  (a commit is refused without it — process/contracts/role-gate.md)."
  say "  Then commit and PUSH the new card before moving it — ./scripts/move-issue.sh"
  say "  reads the trunk's board, not your checkout (new-issue.sh prints the exact commands)."
  hooks_note
  exit 0
else
  say "  ✗ kit-init self-check FAILED — $SC_FAIL check(s) above. The tree IS initialized and"
  say "    committed; fix what the failures name and re-run the individual scripts by hand."
  exit 1   # exit-class: internal
fi
