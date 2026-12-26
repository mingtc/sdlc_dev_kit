#!/usr/bin/env bash
# KIT-CLASS: KIT — the executable bootstrap: stamp the seams, create the board, wire the git hooks path, self-check. See process/EXTRACTION.md.
# =============================================================================
# scripts/kit-init.sh — initialize THE KIT in a repository that has already
# received the copy-list (process/EXTRACTION.md § 1, or process/SEED.md step 1).
#
# WHAT IT DOES (in this order — nothing is written until every check passes)
#   1. PREFLIGHT   — every precondition, all reported at once, then refuse.
#   2. STAMP       — the prefix / trunk / project name / role set / gate command,
#                    into the files that are THE PROJECT'S: the values in scripts/config.sh,
#                    the blanks of PROJECT.md, README.md (your project's page in place of
#                    the kit's; a README of yours is left alone), the gate in scripts/verify.sh and the role
#                    set in process/ROLES. It writes NO kit file: the role documents, the
#                    card templates and the scripts stay byte-identical to the zip, so an
#                    upgrade replaces them, and it COUNTS that (see "The census" in --help).
#   3. BOARD       — the status folders with their .gitkeep files, the
#                    progress.md skeleton, the ARCHIVE.md stub, the .gitignore
#                    entries the kanban worktree needs.
#   4. HOOKS       — git config core.hooksPath scripts/githooks; unless --no-hooks, also write
#                    the agent's hook file (Claude Code: .claude/settings.json) and process/AGENT.md.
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
#   • Not a copier. There is no --from mode: install-kit.sh copies, and a second
#     copier would drift from it. The preflight checks only a hand-listed MINIMUM
#     of the kit's files (COPY_LIST below).
#   • Not a remote bootstrapper. See --help § "The remote precondition".
#
# USAGE
#   ./scripts/kit-init.sh --prefix XYZ --trunk main [options]
#
# Run --help for the full option list and the refusal recipes.
# =============================================================================
set -euo pipefail
unset CDPATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Refusals go through the one helper: a `refusal=` record and a Next: line.
# shellcheck source=lib/refuse.sh
. "$SCRIPT_DIR/lib/refuse.sh"
# shellcheck source=lib/platform.sh
. "$SCRIPT_DIR/lib/platform.sh"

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

# The angle-bracket placeholder PROJECT.md uses for the issue prefix (house style: placeholders are
# <angle-bracketed>). PROJECT.md is a fill the project owns; the role documents and the card templates
# carry the same notation and are never rewritten.
PREFIX_PLACEHOLDER='<PREFIX>'

# THE HAT THIS SCRIPT'S OWN COMMITS CARRY — the PRE-ROLE HAT, process/contracts/role-gate.md
# § 2a's default; KIT_INIT_ROLE overrides it. Never derived by position: seat identity is not a
# position (scripts/lib/role-set.sh). The self-test holds this literal equal to § 2a's token.
KIT_INIT_ROLE_DEFAULT='PM'
SELF_ROLE="${KIT_INIT_ROLE:-$KIT_INIT_ROLE_DEFAULT}"

PREFIX=""; TRUNK=""; PRD_PREFIX_NEW=""; ROLES_NEW=""; GATE_CMD=""; GATE_GIVEN=0; PREP_CMD=""; PREP_GIVEN=0; RUN_SELFCHECK=true; ENABLE_HOOKS=true; WITH_NEW=""
PROJECT_NAME_NEW=""; AGENT=""; AGENT_WHY=""

usage() {
  cat <<'EOF'
kit-init.sh — initialize the process kit in a repository that has already
received the copy-list.

  SCOPE: CONFIGURE-ONLY. This script stamps, creates, wires and verifies. It
  does NOT copy the kit — there is no --from mode. Copy the kit's files in first
  with install-kit.sh (process/EXTRACTION.md § 1.3); this script's preflight then checks
  a hand-listed minimum of them and refuses, naming what is missing. It is not
  a manifest check: a file that travels but is not in the minimum is not caught.
  It reads the shipped process/KIT-MANIFEST for two other questions: it refuses
  while any shipped path is on disk but not committed, and it replaces README.md
  only while that still hashes to its row. Nothing is written unless every
  precondition passes.

Usage:
  ./scripts/kit-init.sh --prefix XYZ --trunk main [options]

  Exit status: 0 initialized and the self-check green; 1 refused (the refusal names its Next:; a surplus positional argument is refused with "Unknown arg" and no Next:) or the self-check found a failure; 2 an unknown option, an option with no value, a missing --prefix or --trunk, or a malformed --project-name; any other bad value is refused with 1.

Required:
  --prefix <P>        The issue-id prefix (e.g. XYZ → XYZ-001-<slug>.md). The
                      run prints each of your files it writes it into.
  --trunk <B>         Your trunk / default branch. REQUIRED and CONFIRMED: it is
                      cross-checked against <remote>/HEAD and against the
                      remote's own HEAD (`git ls-remote --symref`, so the remote
                      must be reachable); the run refuses on disagreement or when
                      the remote cannot be read. It is never inferred — see below.

Options:
  --project-name <N>  Your project's name (default: this repository's directory
                      name). The run prints each of your files it writes it into;
                      the name it replaces is read from config.sh's PROJECT_NAME
                      default, never typed here.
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
  --roles "A|B|C"     Your role set, written as an ERE alternation: names of letters
                      and digits, each starting with a letter. No script is edited:
                      the difference from the kit's set is written to process/ROLES
                      (a role added as a line, one removed as -<Tag>), which the
                      commit-msg hook and every --role check read. After init a role
                      is also added by a line in process/ROLES or a file under
                      process/roles.d/ (process/EXTRACTION.md § 2.4).
                      Default: the kit's set, unchanged.
  --gate-command <C>  Declare <C> as the gate. If scripts/verify.sh is the shipped
                      frame with an EMPTY GATES table, <C> is written into that
                      table as its first record (name "gate", class core). If no
                      scripts/verify.sh exists at all, a minimal single-gate
                      runner is written around <C>. Refuses if verify.sh already
                      declares a gate, or is not the frame — that file is yours.
                      <C> is run as plain words, never interpreted by a shell:
                      shell syntax (&& ; > < ( ) $ ` \ ' ") or a glob (* ? [) is
                      refused — put it in a script and name the script.
                      Omit it and an existing, executable scripts/verify.sh is a
                      REQUIRED precondition instead: finish-pr.sh REFUSES to land
                      without one — and the shipped frame REFUSES TO RUN while its
                      table is empty, so omit the flag only if you will declare
                      your gates in that table by hand before the first landing.
  --prep-command <C>  Declare <C> as POST_MERGE_PREP in scripts/config.sh: the command
                      that prepares each fresh worktree the landing gate runs in (an
                      install-from-lockfile step; on a tree with no lockfile or manifest
                      yet, leave the flag out and declare it once the stack's first
                      manifest exists). That tree holds tracked files only,
                      so a gate whose tests need installed dependencies passes in your
                      checkout and fails there until this is declared. <C> is run by
                      `sh -c`, so shell syntax is allowed; it must be one line without
                      a single quote. Omit it if the gate needs nothing installed (the
                      shipped empty declaration stays), or edit config.sh's line later.
  KWT_REMOTE=<name>   (environment) The remote the whole run uses. Default: origin.
  KIT_INIT_ROLE=<R>   (environment) The hat this script's own commits carry. Default:
                      the pre-role hat, process/contracts/role-gate.md § 2a. Must be a
                      member of the role set in force, or the run is refused before
                      anything is written. Set it when your project wears another hat
                      before any role is declared, or declares a set without that one.
  --agent <name>      The coding agent this project runs under: claude, codex or antigravity (the last
                      two not tested with a live session), whose hook file is written, or any other name, which
                      gets process/AGENT.md with blanks for that agent to fill. Default: the agent
                      an existing process/AGENT.md names; else the one whose session this run is
                      in; else claude. The run prints which, and why.
  --no-hooks          Leave the agent's hooks off: neither its files nor process/AGENT.md is written,
                      and the closing output names the human's own command. By default the hooks are WIRED:
                      the agent's hook files and process/AGENT.md (./scripts/agent-setup.sh --print <name>
                      shows those not there yet) are written and committed with the rest, because
                      the landing's same-agent check, which holds the Dev -> QA boundary for a
                      branch landed through finish-pr.sh, needs them. One that exists and differs is the project's own: it is
                      never overwritten, the run finishes, and the closing output says how to merge.
  --enable-hooks      Accepted, and what the default already does (a README or a persona that
                      names it keeps working).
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
  .claude/roles/ and .claude/templates/: each file must still hash to its row in
  process/KIT-MANIFEST, because this script writes no kit file. It prints the count,
  and the self-check FAILS when a file differs. The prefix, trunk and project name
  are not written into those files: they say <PREFIX>-NNN and <trunk>, and the
  prefix is ISSUE_PREFIX in scripts/config.sh.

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
kit_platform_check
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
    --gate-command)   need_val "$@"; GATE_CMD="$2"; GATE_GIVEN=1; shift 2 ;;
    --prep-command)   need_val "$@"; PREP_CMD="$2"; PREP_GIVEN=1; shift 2 ;;
    --skip-self-check) RUN_SELFCHECK=false; shift ;;
    --enable-hooks)   ENABLE_HOOKS=true; shift ;;
    --no-hooks)       ENABLE_HOOKS=false; shift ;;
    --agent)          need_val "$@"; AGENT="$2"; shift 2 ;;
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

# A reader that stops early (`| head -20`) must not stop day one between its writes, its commits and its pushes: called before the first line of output.
# shellcheck source=lib/hold-output.sh
if [ ! -f "$SCRIPT_DIR/lib/hold-output.sh" ] || ! . "$SCRIPT_DIR/lib/hold-output.sh" || ! command -v kwt_hold_output >/dev/null 2>&1; then
  pf "scripts/lib/hold-output.sh is missing or defines no kwt_hold_output — without it a reader that stops early (\`| head -20\`) would stop kit-init half way. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/hold-output.sh) -- scripts/lib/hold-output.sh"
else
  kwt_hold_output
fi

# =============================================================================
# 1. PREFLIGHT — refuse before writing anything.
# =============================================================================
step "kit-init preflight"

# A required option not given is a usage error (status 2, as everywhere); every other unmet
# precondition is a state refusal (status 1). The refusal lists them all and exits 2 if any is a
# missing required option, else 1.
# _kit_whole <value> <ERE> — true when the WHOLE value matches. `grep` reads line by line, so a value with ONE matching
# line (`SBX<newline>x`) passed `printf '%s' "$v" | grep -qE '^…$'` and broke the stamp later; a newline is refused first.
_kit_whole() { case "$1" in *$'\n'*) return 1 ;; esac; printf '%s' "$1" | grep -qE "$2"; }   # return-class: predicate
PF_STATUS=1
[ -n "$PREFIX" ] || { pf "--prefix is required (e.g. --prefix XYZ)."; PF_STATUS=2; }
[ -n "$TRUNK"  ] || { pf "--trunk is required (e.g. --trunk main) — the trunk is confirmed, never inferred."; PF_STATUS=2; }
[ "$GATE_GIVEN" -eq 0 ] || [ -n "$GATE_CMD" ] || { pf "--gate-command was given an empty value — name the command, or leave the flag out."; PF_STATUS=2; }
[ "$PREP_GIVEN" -eq 0 ] || [ -n "$PREP_CMD" ] || { pf "--prep-command was given an empty value — name the command, or leave the flag out."; PF_STATUS=2; }
# POST_MERGE_PREP is read as text from one single-quoted line in column 1 (scripts/lib/config-lib.sh), so the value carries no single quote and no newline.
case "$PREP_CMD" in
  *\'*|*$'\n'*) pf "--prep-command $(printf '%q' "$PREP_CMD") contains a single quote or a newline — scripts/config.sh declares POST_MERGE_PREP as one single-quoted line; put the command in a script and name the script." ;;
esac
if [ -n "$PREP_CMD" ] && [ "$(grep -cx "POST_MERGE_PREP=''" "$ROOT/scripts/config.sh" 2>/dev/null || true)" != 1 ]; then
  pf "--prep-command given but scripts/config.sh does not hold the shipped empty declaration (one line, exactly POST_MERGE_PREP='') — it will not be overwritten; edit the line there."
fi
if [ -n "$PREFIX" ] && ! _kit_whole "$PREFIX" '^[A-Za-z][A-Za-z0-9]*$'; then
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
# THE SAME RULE FOR --prd-prefix.
if [ -n "$PRD_PREFIX_NEW" ] && ! _kit_whole "$PRD_PREFIX_NEW" '^[A-Za-z][A-Za-z0-9]*$'; then
  pf "--prd-prefix '$PRD_PREFIX_NEW' must be alphanumeric and start with a letter (it becomes ${PRD_PREFIX_NEW}-001-<slug>.md)."
fi
# AND FOR --roles, which is split on '|' into lines of process/ROLES and matched against the hook's set:
# '&', '@' and a quote each mis-stamp or break a seam.
if [ -n "$ROLES_NEW" ] && ! _kit_whole "$ROLES_NEW" '^[A-Za-z][A-Za-z0-9]*(\|[A-Za-z][A-Za-z0-9]*)*$'; then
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

# The agent, and the state of each file its wiring needs. The hooks are on by default; a file that differs is the project's own and is never overwritten.
# This runs inside an agent's session as often as not, so it does not refuse one, as scripts/agent-setup.sh does: a person asked for day one.
# shellcheck source=lib/agent-record.sh
if [ ! -f "$SCRIPT_DIR/lib/agent-record.sh" ] || ! . "$SCRIPT_DIR/lib/agent-record.sh" || ! command -v kit_aform_put >/dev/null 2>&1; then
  pf "scripts/lib/agent-record.sh or scripts/lib/agent-form.sh is missing — kit-init wires the agent's hooks through them. Restore them:  for f in scripts/lib/agent-record.sh scripts/lib/agent-form.sh; do git checkout \$(git log -1 --format=%h --diff-filter=AM -- \$f) -- \$f; done"
  ENABLE_HOOKS=false; AGENT="${AGENT:-claude}"
  kit_aform_files() { :; }
elif [ -z "$AGENT" ]; then
  AGENT="$(kit_aform_get "$ROOT/$KIT_AFORM_REL" agent)"
  if [ -n "$AGENT" ]; then AGENT_WHY="$KIT_AFORM_REL names it"
  else
    _ag_in="$(kit_aform_sessions)"; _ag_one="${_ag_in%%$'\n'*}"
    if [ -n "$_ag_in" ]; then
      AGENT="${_ag_one%% *}"; AGENT_WHY="${_ag_one#* } is set, so this is one of its sessions"
      [ "$_ag_in" = "$_ag_one" ] || AGENT_WHY="$AGENT_WHY; so are $(printf '%s\n' "$_ag_in" | sed 1d | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $2 }'): --agent <name> chooses"
    else AGENT=claude; AGENT_WHY="the default: no agent's session was found"; fi
  fi
else
  AGENT_WHY="--agent"
fi
AGENT_FILES=(); HOOKS_LEFT=""
case "$AGENT" in
  *[!a-z0-9-]*|-*) pf "--agent '$AGENT' is not a name: lower-case letters, digits and '-' (claude, codex, antigravity, or your agent's own)." ;;
  *) while IFS= read -r _af; do AGENT_FILES+=("$_af"); done <<< "$(kit_aform_files "$AGENT")" ;;
esac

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
  pf "scripts/lib/push-retry.sh is missing — kit-init publishes its initialization commits through that file's git_push_with_retry, and will not fall back to a single unretried push. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/push-retry.sh) -- scripts/lib/push-retry.sh (This check sees ABSENCE only — an unsourceable file aborts before this message.)"
elif ! command -v git_push_with_retry >/dev/null 2>&1; then
  pf "scripts/lib/push-retry.sh sourced, but git_push_with_retry is NOT DEFINED — the file is present and loadable and no longer provides what kit-init calls."
fi

# shellcheck source=lib/lived-probe.sh
if [ ! -f "$SCRIPT_DIR/lib/lived-probe.sh" ] || ! . "$SCRIPT_DIR/lib/lived-probe.sh"; then
  pf "scripts/lib/lived-probe.sh is missing — kit-init decides whether this repository has ALREADY LIVED through that file, and will not initialize a tree it cannot prove is unlived. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/lived-probe.sh) -- scripts/lib/lived-probe.sh (This check sees ABSENCE only — an unsourceable file aborts before this message.)"
elif ! command -v kit_lived_signals >/dev/null 2>&1; then
  pf "scripts/lib/lived-probe.sh sourced, but kit_lived_signals is NOT DEFINED — the file is present and loadable and no longer provides what kit-init calls."
fi

# shellcheck source=lib/card-field.sh
if [ ! -f "$SCRIPT_DIR/lib/card-field.sh" ] || ! . "$SCRIPT_DIR/lib/card-field.sh"; then
  pf "scripts/lib/card-field.sh is missing or did not load — kit-init reads the scratch card's id through it and will not read it another way. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/card-field.sh) -- scripts/lib/card-field.sh"
fi

# shellcheck source=lib/hat-file.sh
if [ ! -f "$SCRIPT_DIR/lib/hat-file.sh" ] || ! . "$SCRIPT_DIR/lib/hat-file.sh" || [ -z "${KIT_HAT_FILE_REL:-}" ] || [ -z "${KIT_HAT_ENV:-}" ]; then
  pf "scripts/lib/hat-file.sh is missing or declares no KIT_HAT_FILE_REL or KIT_HAT_ENV — kit-init gitignores the hat file and declares its commits' hat from the names in that file and will not guess either. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/hat-file.sh) -- scripts/lib/hat-file.sh  (with no commit yet, take it from the archive you unpacked)"
  KIT_HAT_ENV="${KIT_HAT_ENV:-KIT_COMMIT_HAT}"   # the refusals below print it, and unset it would end the run before they do; nothing is written after a pf
fi

# The lifecycle: the status folders and the board's directories (the set plus history/) are
# declared once, in lib/status-folders.sh. One .gitkeep per board folder; the count is ASSERTED after
# creation, against an expectation DERIVED from the array below.
# shellcheck source=lib/status-folders.sh
if [ ! -f "$SCRIPT_DIR/lib/status-folders.sh" ] || ! . "$SCRIPT_DIR/lib/status-folders.sh" || [ -z "${KIT_STATUS_FOLDERS:-}" ] || [ -z "${KIT_BOARD_DIRS:-}" ]; then
  pf "scripts/lib/status-folders.sh is missing or declares no KIT_STATUS_FOLDERS or KIT_BOARD_DIRS — kit-init creates the board from the names in that file and will not guess them. Restore it:  git checkout \$(git log -1 --format=%h --diff-filter=AM -- scripts/lib/status-folders.sh) -- scripts/lib/status-folders.sh"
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
  pft "$ROOT is not a git repository — run 'git init -b ${TRUNK:-<your-trunk>}' first."
elif ! git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  pft "this repository has no commits yet — make the first commit on '${TRUNK:-<your-trunk>}' and push it (see the recipe below)."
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
  _have="$(git -C "$ROOT" remote 2>/dev/null | tr '\n' ' ' || true)"; _have="${_have% }"; _other=""
  if [ -n "$_have" ]; then
    _one='<name>'
    case "$_have" in *' '*) ;; *) _one="$(kit_shq "$_have")" ;; esac
    _other=" This repository has: ${_have}. If the project's remote is one of them, do not add another: run
          export KWT_REMOTE=${_one}
        and run this again. Keep it exported in every shell and session that runs a kit script, since none reads it from .env."
  fi
  pft "no '$REMOTE' remote — the kanban worktree fetches, resets and pushes through it.${_other}"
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
      pf "the '$REMOTE' remote URL '$REMOTE_URL' is a RELATIVE path — the kanban worktree runs git from .kanban-wt/, where it resolves somewhere else. Make it absolute:  git remote set-url $REMOTE \"\$(unset CDPATH; cd $(kit_sq "$REMOTE_URL") && pwd -P)\""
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
      pft "cannot read the remote's own HEAD from '$REMOTE' ('git ls-remote --symref $REMOTE HEAD' printed none) — the trunk cannot be confirmed against the remote. Check the URL and your access, or whether its HEAD names a branch that does not exist yet (the symbolic-ref recipe below sets it), then re-run."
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
if [ -n "$TRUNK" ] && [ "$CUR_BRANCH" != "$TRUNK" ] && git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  pft "this checkout is on '${CUR_BRANCH:-a detached HEAD}', not the trunk '$TRUNK' — initialize from the trunk (the board lives there)."
fi
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no 2>/dev/null || true)" ]; then
  if [ -e "$ROOT/scripts/config.sh.bak" ]; then
    pf "this checkout holds a kit-init run that was cut off before it finished (scripts/config.sh.bak is its leftover). Do not commit it — set it aside, then run kit-init again:
        git stash push --include-untracked -m 'kit-init half-run'
      It also sets aside your other untracked files; git stash pop brings them back once the run is done."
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
    # A shipped path tracked under another case of its name, on a disk that ignores case, is one file: adding it changes nothing, so git mv it.
    _uk_mv=""; _uk_mv_eg=""
    while IFS= read -r _t && IFS= read -r _p; do
      { [ "$ROOT/$_t" -ef "$ROOT/$_p" ] && [ ! -L "$ROOT/$_p" ]; } || continue
      _uk_mv="$_uk_mv && git mv $(kit_sq "$_t") $(kit_sq "$_p")"; _uk_mv_eg="${_uk_mv_eg:-$_t for $_p}"
      UNCOMMITTED_KIT="$(printf '%s\n' "$UNCOMMITTED_KIT" | grep -vxF -- "$_p" || true)"
    done < <(awk 'NR == FNR { t[tolower($0)] = $0; next } tolower($0) in t { print t[tolower($0)]; print }' \
      <(git -C "$ROOT" ls-files -c -z 2>/dev/null | tr '\0' '\n') <(printf '%s\n' "$UNCOMMITTED_KIT"))
    [ -z "$_uk_mv" ] || pf "shipped kit path(s) are tracked under another case of the name (e.g. ${_uk_mv_eg}), and on this disk the two names are one file, so 'git add' changes nothing. Rename them in git, then push:
          cd \"\$(git rev-parse --show-toplevel)\"$_uk_mv && ${KIT_HAT_ENV}=PM git commit -m '[PM] spell the kit paths as the kit does' && git push"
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
          ${KIT_HAT_ENV}=PM git commit -m '[PM] commit the kit files' && git push"
    fi
  fi
elif [ ! -f "$KIT_MANIFEST_FILE" ]; then
  say "  ℹ no process/KIT-MANIFEST — the uncommitted-kit check is skipped (it reads that file). A clone of the kit has none: ./scripts/kit-manifest.sh writes it in an unmodified clone; copy it here and run this again."
fi

# --- the progress records must not be tracked ---
# Every refusal, this script's included, appends to .progress-records/ (lib/progress-record.sh). Tracked, each append is an unstaged
# change, and this script's own push stops on it AFTER stamping. An ignore rule does not reach a tracked file, so it is asked of the index.
# The already-lived refusal below prints the same command before its rebase and its revert, which git refuses over that change, and after
# its fast-forward, which a new commit would make impossible; so before that merge it puts the folder back as committed.
_pr_rm=""; _pr_only=""
if [ -n "$(git -C "$ROOT" ls-files -- .progress-records 2>/dev/null)" ]; then
  _pr_rm='cd "$(git rev-parse --show-toplevel)" && git rm -r -q -f --cached -- .progress-records'
  if [ -n "$(git -C "$ROOT" ls-tree -r --name-only HEAD -- .progress-records 2>/dev/null)" ]; then
    _pr_rm="$_pr_rm && ${KIT_HAT_ENV}=${SELF_ROLE} git commit -m '[${SELF_ROLE}] untrack the progress records'"; _pr_push=" && git push"
    _pr_only=" (it commits what is staged, so commit or unstage anything else first)"
  else _pr_push=""; fi
  pf ".progress-records/ is TRACKED — the kit's scripts append to it as they run, so git would refuse this script's push over the change AFTER stamping, leaving a half-initialized repository with no resume path. Untrack it (the files stay on disk, and git ignores them from then on)${_pr_only}:
          $_pr_rm$_pr_push"
fi

# --- every path § 5 will commit must be ADDABLE: none of them ignored ---
# git refuses an EXPLICIT pathspec that an ignore rule matches, even over tracked content, and
# § 5 runs AFTER stamping — a failure there leaves a half-initialized repository with no resume
# path. THE TEST IS § 5's OWN COMMAND, dry-run (it stages nothing), not a re-derivation of git's
# ignore rules. The remedy UN-ignores: skipping an ignored directory would silently drop
# whatever kit-init later creates inside it.
# THE LIST IS DECLARED ONCE, here, and § 5 reads it.
KIT_COMMIT_PATHS=(scripts .claude progress progress.md ARCHIVE.md .gitignore process requirements dev PROJECT.md)
# README.md joins it only where this run writes it: over the kit's own page, or where the project has none. The kit's page holds the
# scaffolding line, whole, and still hashes to its process/KIT-MANIFEST row, a checkout's CR line endings aside: a page somebody wrote into,
# or one that cannot be compared, is left, and check-board.sh [g] holds day one open over it.
README_DO="yours, left as it is"; README_TPL=process/templates/README.template.md
if [ -f "$ROOT/README.md" ] && [ ! -L "$ROOT/README.md" ] \
   && LC_ALL=C tr -d '\r' < "$ROOT/README.md" | grep -xF '<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->' >/dev/null; then
  _rd_row="$(awk '$2 == "README.md" { print $1 }' "$KIT_MANIFEST_FILE" 2>/dev/null || true)"
  _rd_sum="$( . "$SCRIPT_DIR/lib/kit-manifest.sh" && _kit_manifest_sha256 <(LC_ALL=C tr -d '\r' < "$ROOT/README.md") || true )"
  case "$_rd_row:$_rd_sum" in
    :*|*:|*no-sha256-tool-on-this-host*)
      README_DO="the kit's page, left as it is: it may hold words of yours, and it could not be compared with the page the kit shipped (process/KIT-MANIFEST has no hash for it, or there is no shasum or sha256sum here); write your own over it from $README_TPL" ;;
    "$_rd_sum:$_rd_row") README_DO=replace ;;
    *) README_DO="the kit's page with changes in it, left as it is; write your own over it from $README_TPL" ;;
  esac
elif [ ! -e "$ROOT/README.md" ] && [ ! -L "$ROOT/README.md" ] && [ -z "$(find "$ROOT/." -maxdepth 1 \( -iname readme -o -iname 'readme.*' \))" ]; then
  if [ ! -s "$ROOT/$README_TPL" ] || git -C "$ROOT" check-ignore -q -- README.md 2>/dev/null; then README_DO="none here, and none written: git ignores the name, or $README_TPL is missing"
  else README_DO=new; fi
fi
[ "$README_DO" != replace ] || [ -s "$ROOT/$README_TPL" ] \
  || pf "$README_TPL is missing or empty — your project's README.md is written from it, over the kit's page. Copy that file from the kit's zip, commit it and push."
case "$README_DO" in replace|new) KIT_COMMIT_PATHS+=(README.md) ;; esac
# An agent's file outside those (.codex, .agents) is committed by its own name, unless the project ignores it.
if [ "$ENABLE_HOOKS" = "true" ]; then
  for _af in ${AGENT_FILES[@]+"${AGENT_FILES[@]}"}; do
    case "$_af" in .claude/*|process/*) continue ;; esac
    git -C "$ROOT" check-ignore -q -- "$_af" 2>/dev/null || KIT_COMMIT_PATHS+=("$_af")
  done
fi
if git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
  _kc_present=()
  for _p in "${KIT_COMMIT_PATHS[@]}"; do [ -e "$ROOT/$_p" ] && _kc_present+=("$_p"); done
  # A rule such as `*.md` stops no `git add` of a directory: git skips the ignored files in it and says nothing. The cards are
  # such files, and every script that writes one adds it by name, so a card's path is asked about in each folder of the board.
  _kc_cards=""
  for _p in ${STATUS_FOLDERS[@]+"${STATUS_FOLDERS[@]}"}; do
    ! git -C "$ROOT" check-ignore --no-index -q -- "progress/$_p/KIT-${SCRATCH_NUM}-${SCRATCH_SLUG}.md" 2>/dev/null || _kc_cards="${_kc_cards:+$_kc_cards, }progress/$_p/"
  done
  _kc_out=""; _kc_bad=""
  [ ${#_kc_present[@]} -eq 0 ] || _kc_out="$(git -C "$ROOT" add -A --dry-run -- "${_kc_present[@]}" 2>&1)" || _kc_bad=1
  if [ -n "$_kc_bad" ] || [ -n "$_kc_cards" ]; then
    _kc_ign=()
    for _p in "${_kc_present[@]}"; do
      git -C "$ROOT" check-ignore --no-index -q -- "$_p" 2>/dev/null && _kc_ign+=("$_p")
    done
    if [ ${#_kc_ign[@]} -gt 0 ] || [ -n "$_kc_cards" ]; then
      _kc_neg=""
      for _p in ${_kc_ign[@]+"${_kc_ign[@]}"}; do
        if [ -d "$ROOT/$_p" ]; then _kc_neg="$_kc_neg'!/$_p/' "; else _kc_neg="$_kc_neg'!/$_p' "; fi
      done
      _kc_say="${_kc_ign[*]+${_kc_ign[*]}}"
      if [ -n "$_kc_cards" ]; then _kc_neg="$_kc_neg'!/progress/**' "; _kc_say="${_kc_say:+$_kc_say, and }every card (*.md) under $_kc_cards"; fi
      pf "path(s) kit-init commits are IGNORED: ${_kc_say} — its commit step would fail on them AFTER stamping, leaving a half-initialized repository with no resume path. 'git check-ignore -v --no-index <path>' names the rule. Un-ignore them in this repository (a line in .gitignore overrides .git/info/exclude and a global excludes file), commit that, then push:
          cd \"\$(git rev-parse --show-toplevel)\" && { [ -z \"\$(tail -c1 .gitignore 2>/dev/null)\" ] || echo; printf '%s\\n' ${_kc_neg}; } >> .gitignore && git add .gitignore && ${KIT_HAT_ENV}=PM git commit -m '[PM] un-ignore the paths the kit commits' && git push"
    else
      pf "git cannot stage the paths kit-init commits (a dry run of its own 'git add' failed) — it would fail AFTER stamping. git said: $(printf '%s' "$_kc_out" | tr '\n' ' ' | cut -c1-300)"
    fi
  fi
fi

# --- the adopter's OWN untracked files under the paths § 5 commits ---
# The filter is a function, never a `case` inside `$( … )`: macOS's bash 3.2 reads the first `)` of a pattern as the end of the command substitution
# and the run dies in preflight with a syntax error and no refusal.
_untracked_not_ours() {  # names on stdin → the names that are not a file the initializer itself edits or writes
  local _f _g _ours
  while IFS= read -r _f; do
    _ours=""; [ "$_f" != .gitignore ] || _ours=1
    for _g in ${AGENT_FILES[@]+"${AGENT_FILES[@]}"}; do [ "$_f" != "$_g" ] || [ "$(kit_aform_state "$ROOT" "$AGENT" "$_f")" != same ] || _ours=1; done
    [ -n "$_ours" ] || printf '%s\n' "$_f"
  done
}
# § 5 stages those paths with `git add -A`, so an untracked, non-ignored file the adopter left there would be committed and pushed with
# the init commit: the script and its contract say it commits only what it writes. Refused here, before anything is written, naming the
# files; ignored files are not the commit's and are not asked about. (A shipped kit path left uncommitted is the check above's.)
if [ -z "${UNCOMMITTED_KIT:-}" ] && git -C "$ROOT" rev-parse --verify --quiet HEAD >/dev/null 2>&1 && [ ${#_kc_present[@]} -gt 0 ]; then
  _own_untracked="$(git -C "$ROOT" -c core.quotePath=off ls-files --others --exclude-standard -- "${_kc_present[@]}" 2>/dev/null || true)"
  # Some files are the initializer's own to commit and are not asked about: `.gitignore` (it adds the entries the kit needs and commits the file),
  # and an agent file that is byte-equal to what this run would write (scripts/agent-setup.sh run first; a differing one is the project's own).
  _own_untracked="$(printf '%s\n' "$_own_untracked" | _untracked_not_ours)"
  # A card script killed while it wrote (this one's self-check among them) leaves its work file (lib/card-head.sh kit_card_work), or the scratch
  # card's rewrite. A work file does not say whose card it was, so they are named here and no step of the undo below deletes them.
  _mint_ere="(^|/)\.mint\.[^/]*\$|-${SCRATCH_NUM}-${SCRATCH_SLUG}\.md\.new\$"
  _mint_left="$(printf '%s\n' "$_own_untracked" | grep -E "$_mint_ere" || true)"
  _own_untracked="$(printf '%s\n' "$_own_untracked" | grep -vE "$_mint_ere" || true)"
  if [ -n "$_mint_left" ]; then
    _ml_rm=""; while IFS= read -r _p; do _ml_rm="$_ml_rm $(kit_shq "$_p")"; done <<<"$_mint_left"
    pf "a run that was cut off while it wrote a card left its work file(s) here; they hold nothing of yours. Unless a card is being made in this folder right now, delete them:
          cd \"\$(git rev-parse --show-toplevel)\" && rm -f --$_ml_rm"
  fi
  if [ -n "$_own_untracked" ]; then
    _ou_n="$(printf '%s\n' "$_own_untracked" | wc -l | tr -d ' ')"
    _ou_eg="$(printf '%s\n' "$_own_untracked" | sed -n '1,5p' | sed "s/.*/'&'/" | tr '\n' ' ')"
    pf "${_ou_n} untracked file(s) of yours under the paths kit-init commits (e.g. ${_ou_eg}) — its commit stages those paths whole, so they would be committed and pushed with the init commit. Commit them, add them to .gitignore and commit that file, or move them out of the paths first, then run kit-init again."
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
    "        git stash push --include-untracked -m 'kit-init half-run'" \
    "      It also sets aside your other untracked files; git stash pop brings them back once the run is done."
fi

if [ ${#LIVED[@]} -gt 0 ]; then
  _lv_list=""
  for l in "${LIVED[@]}"; do _lv_list="${_lv_list}    • $l"$'\n'; done
  # Off the trunk the steps would undo day one on another branch, so none is printed.
  if [ -n "$TRUNK" ] && [ "$CUR_BRANCH" != "$TRUNK" ]; then
    kit_refuse 1 repository-already-lived \
      "✗ kit-init REFUSES: this repository has already lived." \
      "" \
      "${_lv_list%$'\n'}" \
      "" \
      "  NOTHING WAS WRITTEN. An initializer that can overwrite a working board is" \
      "  worse than no initializer — and a half-stamped repository is worse still, so" \
      "  there is no resume path." \
      "Next: do not initialize this repository. If this is a re-run you meant to make, or an earlier run was cut off, go to the" \
      "  trunk first ('git switch ${TRUNK}', or the folder that has it checked out) and run kit-init again there for the steps." \
      "  On a repository that has lived, make the changes by hand."
  fi
  # Every commit the NEWEST kit-init run made, newest first: a run cut off after them leaves them all, and reverting
  # only the first is refused over the scratch card the others made. Each is matched on its WHOLE subject, as this
  # script writes it below (the initialization; the scratch card's mint, its two moves, the hook proof and its
  # removal), with the role tag any `[...]`: a user commit that merely mentions kit-init, a revert that quotes one,
  # and an earlier run already undone are not taken: the reading stops at the undo.
  # A run cut off after a self-check move was pushed and before this checkout caught up leaves the newest commits on the
  # trunk only: read the trunk's log when this checkout is at or behind it, and make the checkout reach it first.
  # The remote-tracking ref is NOT proof of the remote's tip: a push the remote accepted and this client was killed before
  # recording leaves the ref itself behind, and a list read from it omits the newest commits, so the printed push is
  # rejected. So, on the trunk checkout only (the one path that uses the answer), ask the remote for its own tip. THIS IS A
  # NETWORK READ, non-interactive, and bounded for ssh ONLY: GIT_TERMINAL_PROMPT=0 stops an https prompt but does not bound a
  # blackholed https host or a GUI credential helper, which can still wait; for ssh `BatchMode=yes`
  # stops a host-key or passphrase prompt on the terminal and `ConnectTimeout=10` bounds a host that never answers — set only
  # when nothing already names the ssh command (GIT_SSH_COMMAND, GIT_SSH, core.sshCommand), because a person's own command may
  # not take ssh's -o and is theirs to have configured. Offline, or refused, it prints nothing and the tracking ref's tip is
  # read, as before. When the tip differs and its commit is in this repository's store (a killed push's objects are), read the
  # log from that commit and print a fetch ahead of the merge so the ref catches up; when the commit is NOT here (another
  # clone pushed it), the list would be short and its push rejected, so the Next is the fetch and a re-run for the full list.
  _lv_ref="HEAD"; _lv_ff=""; _lv_div=""; _lv_fetch=""; _lv_unf=""
  _lv_tr="refs/remotes/$REMOTE/$TRUNK"
  _lv_tip="$(git -C "$ROOT" rev-parse --verify --quiet "$_lv_tr" 2>/dev/null || true)"  # card-read-exempt: the trunk, not a card branch
  # An explicit refspec: a remote with no fetch refspec for the trunk would write FETCH_HEAD only, and the merge would fail.
  _lv_fetchcmd="git fetch ${REMOTE} +refs/heads/${TRUNK}:${_lv_tr}"
  _lv_rtip=""
  if [ "$CUR_BRANCH" = "$TRUNK" ]; then
    _lv_ssh=""
    if [ -z "${GIT_SSH_COMMAND:-}" ] && [ -z "${GIT_SSH:-}" ] && [ -z "$(git -C "$ROOT" config --get core.sshCommand 2>/dev/null || true)" ]; then
      _lv_ssh="ssh -o BatchMode=yes -o ConnectTimeout=10"
    fi
    _lv_rtip="$(env GIT_TERMINAL_PROMPT=0 ${_lv_ssh:+"GIT_SSH_COMMAND=$_lv_ssh"} git -C "$ROOT" ls-remote "$REMOTE" "refs/heads/$TRUNK" 2>/dev/null </dev/null | awk '!d && $2 == "refs/heads/" t { print $1; d = 1 }' t="$TRUNK" || true)"
  fi
  if [ -n "$_lv_rtip" ] && [ "$_lv_rtip" != "$_lv_tip" ]; then
    if git -C "$ROOT" cat-file -e "${_lv_rtip}^{commit}" 2>/dev/null; then
      _lv_tip="$_lv_rtip"; _lv_fetch="$REMOTE"
    else
      _lv_unf="$REMOTE/$TRUNK"
    fi
  fi
  if [ -n "$_lv_unf" ]; then
    kit_refuse 1 repository-already-lived \
      "✗ kit-init REFUSES: this repository has already lived." \
      "" \
      "${_lv_list%$'\n'}" \
      "" \
      "  NOTHING WAS WRITTEN. An initializer that can overwrite a working board is" \
      "  worse than no initializer — and a half-stamped repository is worse still, so" \
      "  there is no resume path." \
      "Next: do not initialize this repository. ${_lv_unf} holds commits this repository has not fetched (another clone's push, or" \
      "  one this client never recorded). If kit-init ran in this repository, a list read now would be short and its push rejected." \
      "  Fetch them, then run kit-init again for the list:" \
      "        ${_lv_fetchcmd}" \
      "  On a repository that has lived, make the changes by hand."
  fi
  if [ -n "$_lv_tip" ] && [ "$CUR_BRANCH" = "$TRUNK" ] && git -C "$ROOT" merge-base --is-ancestor HEAD "$_lv_tip" 2>/dev/null; then
    _lv_ref="$_lv_tip"
    [ "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)" = "$_lv_tip" ] || _lv_ff="$REMOTE/$TRUNK"
  elif [ -n "$_lv_tip" ] && [ "$CUR_BRANCH" = "$TRUNK" ] && ! git -C "$ROOT" merge-base --is-ancestor "$_lv_tip" HEAD 2>/dev/null; then
    _lv_div="$REMOTE/$TRUNK"   # neither is an ancestor of the other: the trunk holds commits this checkout lacks
  fi
  _lv_shas="$(git -C "$ROOT" log --format='%h%x09%s' "$_lv_ref" 2>/dev/null | awk -F '\t' '
    $2 ~ /^\[[^]]*\] undo kit-init$/ { print "undone"; exit }
    $2 ~ /^\[[^]]*\] kit-init: initialize the kit — prefix [^ ]+, trunk [^ ]+$/ { print $1; exit }
    $2 ~ /^\[[^]]*\] kit-init self-check: (mint scratch card [^ ]+|commit-msg hook accepts a role-tagged subject|remove the scratch card — the board is yours, empty)$/ { print $1 }
    $2 ~ /^\[[^]]*\] [^ ]+ → [a-z_]+: kit-init self-check → [a-z_]+$/ { print $1 }' | tr '\n' ' ' || true)"
  _lv_shas="${_lv_shas% }"; _lv_shas="${_lv_shas% undone}"
  _lv_how="revert the initialization commit first; on"
  [ "$_lv_shas" != undone ] || { _lv_shas=""; _lv_how="an undo was committed already: bring this checkout level with the trunk, take out by hand what is still listed above, commit that, and run kit-init again. On"; }
  # A scratch card this checkout's HEAD does not hold (a run cut off between writing it and committing it) is out of the
  # revert's reach, and one in the index would join the undo's commit. One a run took out of the index, cut off before
  # that commit, makes the revert conflict. So the steps for both come before every other step, the owner's own commit
  # included: it would take the card, or its removal, with it. No remark behind a command, and no apostrophe in the prose
  # between two: an interactive zsh reads no # as a comment, and a quote it opens swallows the lines pasted after it.
  _lv_card=""; _lv_top='cd "$(git rev-parse --show-toplevel)" && '
  for _p in ${STATUS_FOLDERS[@]+"${STATUS_FOLDERS[@]}"}; do
    for _f in "$ROOT/progress/$_p/"*"-${SCRATCH_NUM}-${SCRATCH_SLUG}.md"; do
      [ -f "$_f" ] && ! git -C "$ROOT" cat-file -e "HEAD:${_f#"$ROOT/"}" 2>/dev/null || continue
      _lv_card="$_lv_card $(kit_shq "${_f#"$ROOT/"}")"
    done
  done
  _lv_gone="$(git -C "$ROOT" diff --cached --no-renames --name-only --diff-filter=D HEAD -- "progress/*-${SCRATCH_NUM}-${SCRATCH_SLUG}.md" 2>/dev/null || true)"
  # A run cut off inside a board move of the self-check leaves it in .kanban-wt/, staged, or committed and not pushed, which
  # no step below reaches, and a later run refuses over it. It is cleared only where the scratch card is all that stands
  # there: every tracked change, and for a reset of the folder every commit the trunk lacks.
  _lv_scratch_only() {   # succeeds when $1 has a line and every line is a path of the scratch card
    local p; [ -n "$1" ] || return 1
    while IFS= read -r p; do case "$p" in progress/*/*-"${SCRATCH_NUM}-${SCRATCH_SLUG}".md) ;; *) return 1 ;; esac; done <<<"$1"
  }
  _lv_wt=""; _lv_wtah=""; _lv_wtco=""; _lv_wtrm=""; _lv_wtreset=""
  if [ -e "$ROOT/.kanban-wt/.git" ]; then
    _lv_wt="$( { git -C "$ROOT/.kanban-wt" -c core.quotePath=off diff --no-renames --name-only HEAD
      git -C "$ROOT/.kanban-wt" -c core.quotePath=off diff --cached --no-renames --name-only HEAD; } 2>/dev/null | sort -u || true)"
    _lv_wtah="$(git -C "$ROOT/.kanban-wt" rev-list "$REMOTE/$TRUNK..HEAD" 2>/dev/null || true)"
  fi
  if [ -z "$_lv_wt" ] || _lv_scratch_only "$_lv_wt"; then
    [ -z "$_lv_wtah" ] || _lv_wtreset="$(kit_shq "$REMOTE/$TRUNK")"
    for _p in $_lv_wtah; do   # a merge lists no path here, so it is another commit
      _lv_scratch_only "$(git -C "$ROOT/.kanban-wt" -c core.quotePath=off diff-tree --no-commit-id --name-only -r --no-renames "$_p" 2>/dev/null || true)" || _lv_wtreset=""
    done
    if [ -z "$_lv_wtah" ] && [ -n "$_lv_wt" ]; then
      while IFS= read -r _p; do
        if git -C "$ROOT/.kanban-wt" cat-file -e "HEAD:$_p" 2>/dev/null; then _lv_wtco="$_lv_wtco $(kit_shq "$_p")"
        else _lv_wtrm="$_lv_wtrm $(kit_shq "$_p")"; fi
      done <<<"$_lv_wt"
    fi
  fi
  _lv_wtany="$_lv_wtco$_lv_wtrm"
  # The merge comes before the untrack command: git refuses it over a changed record the trunk's commits change too. After it the
  # folder is what the trunk's tip holds, so where that tip has untracked it the command has nothing to do.
  _lv_prco=""
  if [ -n "$_lv_ff" ] && [ -n "$_pr_rm" ]; then
    [ -z "$(git -C "$ROOT" ls-tree --name-only HEAD -- .progress-records 2>/dev/null)" ] || _lv_prco=1
    [ -n "$(git -C "$ROOT" ls-tree --name-only "$_lv_tip" -- .progress-records 2>/dev/null)" ] || [ -z "$_lv_prco" ] || _pr_rm=""
  fi
  # The page the initialization put in README.md, filled in since: the revert cannot take it back, and stops on it.
  _lv_page=""; _lv_init="${_lv_shas##* }"
  if [ -n "$_lv_init" ] && [ -n "$(git -C "$ROOT" show --format= --name-only "$_lv_init" -- README.md 2>/dev/null)" ] \
     && git -C "$ROOT" cat-file -e "$_lv_ref:README.md" 2>/dev/null && ! git -C "$ROOT" diff --quiet "$_lv_init" "$_lv_ref" -- README.md 2>/dev/null; then _lv_page=1; fi
  # A file the revert writes that holds uncommitted edits stops it, and a later step would write over them: then no step but the
  # scratch card's own is printed. The scratch card is not the person's edit.
  _lv_dirty=""; _lv_go=1
  if [ -n "$_lv_shas" ]; then
    _lv_dirty="$(awk 'NR == FNR { t[$0]; next } $0 != "" && ($0 in t) && index($0, card) == 0 { print }' card="-${SCRATCH_NUM}-${SCRATCH_SLUG}.md" \
      <(git -C "$ROOT" -c core.quotePath=off show --format= --name-only --no-renames $_lv_shas -- 2>/dev/null) \
      <({ git -C "$ROOT" -c core.quotePath=off diff --no-renames --name-only HEAD
          git -C "$ROOT" -c core.quotePath=off diff --cached --no-renames --name-only HEAD; } 2>/dev/null | sort -u) | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }')"
    [ -z "$_lv_dirty" ] || { _lv_go=""; _lv_ff=""; _lv_prco=""; _pr_rm=""; _lv_div=""; _lv_page=""; }
  fi
  [ -z "$_lv_div" ] || { _lv_go=""; _lv_page=""; }   # its list is short until it is up to date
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
      ${_lv_card:+"  The scratch card of the self-check is here and not committed. Delete it before any other step:"} \
      ${_lv_card:+"        ${_lv_top}git rm -q -f --cached --ignore-unmatch --$_lv_card && rm -f --$_lv_card"} \
      ${_lv_gone:+"  The scratch card of the self-check is removed and its removal not committed. Put it back before any other step:"} \
      ${_lv_gone:+"        ${_lv_top}git checkout HEAD -- $(kit_shq "$_lv_gone")"} \
      ${_lv_wtany:+"  A move of the scratch card is staged in .kanban-wt/ and not committed, and the next run would refuse over it. Clear it first:"} \
      ${_lv_wtrm:+"        ${_lv_top}git -C .kanban-wt rm -q -f --$_lv_wtrm"} \
      ${_lv_wtco:+"        ${_lv_top}git -C .kanban-wt checkout -q HEAD --$_lv_wtco"} \
      ${_lv_wtreset:+"  A move of the scratch card is committed in .kanban-wt/ and not pushed, and a later run would refuse over it. Clear it first:"} \
      ${_lv_wtreset:+"        ${_lv_top}git -C .kanban-wt reset -q --hard $_lv_wtreset"} \
      ${_lv_ff:+${_lv_fetch:+"        ${_lv_fetchcmd}"}} \
      ${_lv_prco:+"  .progress-records/ is tracked, and a change in it can stop the merge below, so put it back as committed first. That drops the records added since, and the merge deletes the rest where the trunk has untracked the folder:"} \
      ${_lv_prco:+"        ${_lv_top}git checkout -q HEAD -- .progress-records"} \
      ${_lv_ff:+"        git merge --ff-only ${_lv_ff}"} \
      ${_lv_dirty:+"  You have edits that are not committed in files the undo writes: ${_lv_dirty}. Commit or stash them, then run kit-init again for the steps."} \
      ${_lv_dirty:+"  Bring a stash back with git stash pop after day one has run again, not before."} \
      ${_lv_go:+"  The steps below commit what is staged and push every commit of this branch, so commit or unstage work of yours now:"} \
      ${_pr_rm:+"  .progress-records/ is tracked, and git refuses the steps below over a change in it, so untrack it first${_pr_only}:"} \
      ${_pr_rm:+"        $_pr_rm"} \
      ${_lv_div:+"  This checkout has diverged from ${_lv_div}: bring it up to date first, then run kit-init again for the full list:"} \
      ${_lv_div:+"        git pull --rebase ${REMOTE} ${TRUNK}"} \
      ${_lv_go:+"        git revert --no-commit ${_lv_shas}"} \
      ${_lv_page:+"  README.md has changed since kit-init wrote it, so the revert may stop on it. This step keeps your page:"} \
      ${_lv_page:+"        ${_lv_top}git checkout HEAD -- README.md"} \
      ${_lv_go:+"  If the revert stops on a conflict${_lv_page:+ in any other file}, unstage your own work first, because git revert --abort deletes what is staged. Then run git revert --abort and make the changes by hand."} \
      ${_lv_go:+"        ${KIT_HAT_ENV}=${SELF_ROLE} git commit -m '[${SELF_ROLE}] undo kit-init'"} \
      ${_lv_go:+"        git push"} \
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
    "Next: do not initialize this repository. If this is a re-run you meant to make, ${_lv_how}" \
    "  a repository that has lived, make the changes by hand."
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
    *'|'*|*'"'*) pf "--gate-command $(printf '%q' "$GATE_CMD") contains '|' or '\"' — the GATES table's record format cannot carry either; put the command in a script and name the script." ;;
  esac
  # verify.sh word-splits the command and runs the words, so shell syntax is not interpreted: `cd . && false`
  # runs `cd` with arguments, and the gate can pass while the command fails.
  case "$GATE_CMD" in
    *[\&\;\<\>\(\)\$\`\\\']*|*$'\n'*) pf "--gate-command $(printf '%q' "$GATE_CMD") contains shell syntax (one of & ; < > ( ) \$ \` \\ ' or a newline) — verify.sh runs the words of the command, it does not interpret them; put the command in a script and name the script." ;;
    *[*?[]*) pf "--gate-command $(printf '%q' "$GATE_CMD") holds a glob (one of * ? [) — verify.sh refuses one: its shell reads ** as *, one directory level, so the gate could pass over tests it never ran; put the command in a script, the pattern quoted if the tool expands it itself, and name the script." ;;
  esac
  # Nor is an assignment: verify.sh runs the first word as the command, so `FOO=1 true` never runs `true`.
  _gate_w1="$(printf '%s\n' "$GATE_CMD" | awk '{ print $1; exit }')"
  case "$_gate_w1" in
    [A-Za-z_]*=*) pf "--gate-command $(printf '%q' "$GATE_CMD") opens with an assignment ('$_gate_w1') — verify.sh runs the first word as the command, so the gate would never run; put the assignment in a script and name the script." ;;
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
  elif [ ! -x "$VERIFY" ] || case "$(git -C "$ROOT" ls-files -s -- scripts/verify.sh 2>/dev/null || true)" in "100644 "*) true ;; *) false ;; esac; then
    pf "scripts/verify.sh is not executable — finish-pr.sh's preflight refuses on exactly that. Set the bit and commit it:  chmod +x scripts/verify.sh && git add --chmod=+x scripts/verify.sh && ${KIT_HAT_ENV}=${SELF_ROLE} git commit -m '[${SELF_ROLE}] make the gate runner executable'"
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
  if [ "$ENABLE_HOOKS" = "true" ]; then
    for _af in ${AGENT_FILES[@]+"${AGENT_FILES[@]}"}; do [ -e "$ROOT/$_af" ] || _with_own="$_with_own $_af"; done
  fi
  [ "$GATE_MODE" != "write" ] || _with_own="$_with_own scripts/verify.sh"
  _with_tmp="$(mktemp -d "${TMPDIR:-/tmp}/kit-init-with.XXXXXX")" || { echo "Error: could not make a scratch directory." >&2; exit 1; }   # exit-class: internal
  # A lost executable bit is not asked for here: § 4 puts it back before anything runs.
  if [ ! -f "$SCRIPT_DIR/module.sh" ] || [ ! -f "$SCRIPT_DIR/lib/modules.sh" ] || [ ! -f "$SCRIPT_DIR/lib/marker-block.sh" ] || [ ! -f "$SCRIPT_DIR/lib/card-head.sh" ] || [ ! -f "$SCRIPT_DIR/lib/pack-overlay.sh" ]; then
    pf "--with: scripts/module.sh, scripts/lib/modules.sh, scripts/lib/marker-block.sh, scripts/lib/card-head.sh or scripts/lib/pack-overlay.sh is missing, so no module can be enabled. Restore them:  for f in scripts/module.sh scripts/lib/modules.sh scripts/lib/marker-block.sh scripts/lib/card-head.sh scripts/lib/pack-overlay.sh; do git checkout \$(git log -1 --format=%h --diff-filter=AM -- \$f) -- \$f; done"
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
  for _a in ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}; do
    _pf_args="${_pf_args}$(printf ' %q' "$_a")"
  done
  _pf_run=./scripts/kit-init.sh; [ -x "$SCRIPT_DIR/kit-init.sh" ] || _pf_run="bash scripts/kit-init.sh"   # its own bit comes back in § 4
  _pf_next="Next: fix the above (change any value it refuses), then re-run (adding any option a line above names):
    $_pf_run${_pf_args}"
  if [ "$PF_TOPOLOGY" -eq 1 ]; then
    # Dragged over whole and pasted, the prose must not stop the commands: no quote, bracket or # in it (an interactive zsh reads no # as a comment).
    # Quoted for the shell: the directory's name may carry a space or an apostrophe.
    _bare="$(printf '%q' "$(basename "$ROOT").git")"
    _pf_next="$_pf_next

  The remote + trunk recipe. Skip a step already done. Step 1 is the OFFLINE case: a local
  bare repo is a perfectly good $REMOTE, and needs no forge account.

  Step 1, after which the HEAD of the bare side names the trunk:
        git init --bare -q /path/to/${_bare}
        git -C /path/to/${_bare} symbolic-ref HEAD refs/heads/${TRUNK:-<your-trunk>}
        git remote add $REMOTE /path/to/${_bare}
  Step 2, the trunk if it does not exist yet, then, if there are no commits yet, the kit AS UNZIPPED:
        git switch -c ${TRUNK:-<your-trunk>}
        git add -A && ${KIT_HAT_ENV}=${SELF_ROLE} git commit -m '[${SELF_ROLE}] init'
  Step 3, the first push:
        git push -u $REMOTE ${TRUNK:-<your-trunk>}
  Step 4, the step whose absence is SILENT:
        git remote set-head $REMOTE ${TRUNK:-<your-trunk>}

  Step 4 names the branch EXPLICITLY on purpose: with -a in its place git asks the
  remote what its own HEAD is, and a freshly created bare repo has none, so it fails
  with Cannot determine remote HEAD. The symbolic-ref line of step 1 writes the same
  fact on the bare side, at creation. Without it the HEAD of the bare repo keeps the
  default branch name of git, and a clone of it checks out nothing. Do both."
  fi
  _pf_head="✗ kit-init REFUSES — $( [ ${#PF[@]} -eq 1 ] && echo "1 precondition" || echo "${#PF[@]} preconditions" ) unmet. NOTHING WAS WRITTEN (a refusal makes one thing, its own record under .progress-records/, which is never committed)."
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
_kit_whole "$OLD_PREFIX" '^[A-Za-z][A-Za-z0-9]*$' || kit_refuse 1 config-prefix-default-malformed \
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
if [ -n "$PREP_CMD" ]; then
  # awk reads the value from the environment, so no character of it is a replacement metacharacter.
  KI_PREP="$PREP_CMD" awk '/^POST_MERGE_PREP=\047\047$/ && !d { print "POST_MERGE_PREP=\047" ENVIRON["KI_PREP"] "\047"; d = 1; next } { print }' "$CONFIG" > "$CONFIG.prep" \
    && cat "$CONFIG.prep" > "$CONFIG"
  rm -f "$CONFIG.prep"
  grep -qxF "POST_MERGE_PREP='${PREP_CMD}'" "$CONFIG" \
    || { echo "Error: could not write POST_MERGE_PREP into scripts/config.sh." >&2; exit 1; }   # exit-class: internal
  say "  scripts/config.sh: POST_MERGE_PREP → ${PREP_CMD}"
fi
rm -f "$CONFIG.bak"
printf '\n%s on %s — prefix %s, trunk %s (kit-init.sh --help explains the re-run refusal).\n' \
  "$STAMP_MARK" "$(date +%Y-%m-%d)" "$PREFIX" "$TRUNK" >> "$CONFIG"

# repl_esc <value> <delimiter> — <value>, literal in the replacement half of s<d>…<d>…<d>.
# A legal branch name may carry '&', '|' or '@', so the trunk is escaped, never refused.
repl_esc() { printf '%s' "$1" | sed -e "s/[\\\\&$2]/\\\\&/g"; }
TRUNK_R_PIPE="$(repl_esc "$TRUNK" '|')"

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

# --- README.md: the project's own page in place of the kit's (README_DO, decided in the preflight) ---
_rd_next=""; _rd_own=""
case "$README_DO" in
  replace|new)
    _rd_next="README.md's blanks and "
    awk 'NR == 1 && /^<!-- KIT-CLASS/ { c = 1 } c { if (/-->/) c = 0; next } { print }' "$ROOT/$README_TPL" \
      | sed "s|<project name>|${NEW_NAME}|g" > "$ROOT/README.md"
    _rd_n="$( { grep -oE '<[a-z][^<>]*>' "$ROOT/README.md" || true; } | wc -l | tr -d ' ')"
    if [ "$README_DO" = new ]; then say "  README.md: there was none, so your project's is written, ${_rd_n} blank(s) to fill"
    else say "  README.md: replaced the kit's page with your project's, ${_rd_n} blank(s) to fill"; fi ;;
  *) say "  README.md: $README_DO"; case "$README_DO" in "the kit's page"*) _rd_own=" + README.md" ;; esac ;;
esac

# --- the role set: the project's own file, process/ROLES -------------------
# THE CANONICAL READ — byte-identical to scripts/lib/role-set.sh's _kit_role_base (this script
# does not source lib/role-set.sh; the self-test holds the sites identical). FALLBACK POLICY
# HERE: fatal — an initializer that cannot read the set it is about to change must not guess.
OLD_ROLES="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$COMMITMSG" | head -1)"
[ -n "$OLD_ROLES" ] || { echo "Error: could not read ROLE_PREFIXES out of scripts/githooks/commit-msg." >&2; exit 1; }   # exit-class: internal
if [ -n "$ROLES_NEW" ]; then
  # NO SCRIPT IS EDITED. The hook's line and the board scripts' fallbacks stay the kit's bytes, and the project's set is
  # the difference from them, written where scripts/lib/role-set.sh already reads the project's roles: a role the kit has
  # and the project does not want becomes `-Role`, a role the project adds becomes a plain line. Every enforcing script
  # reads the set through that one library, so the hook, the --role checks and check-board.sh all see it.
  ROLES_FILE="$ROOT/process/ROLES"
  ROLES_LINES=""
  # The additions come first: the library never lets a removal empty the set, so a removal that came while the set held
  # only the member it removes would be skipped.
  for r in $(printf '%s' "$ROLES_NEW" | tr '|' ' '); do
    case "|$OLD_ROLES|" in *"|$r|"*) ;; *) ROLES_LINES="${ROLES_LINES}${r}"$'\n' ;; esac
  done
  for r in $(printf '%s' "$OLD_ROLES" | tr '|' ' '); do
    case "|$ROLES_NEW|" in *"|$r|"*) ;; *) ROLES_LINES="${ROLES_LINES}-${r}"$'\n' ;; esac
  done
  if [ -n "$ROLES_LINES" ]; then
    if [ ! -f "$ROLES_FILE" ]; then
      mkdir -p "$ROOT/process"
      printf '# KIT-CLASS: MIXED — the roles this project adds to or removes from its role set, one per line. See process/EXTRACTION.md.\n' > "$ROLES_FILE"
    fi
    [ -z "$(tail -c1 "$ROLES_FILE" 2>/dev/null)" ] || printf '\n' >> "$ROLES_FILE"
    printf '# Written by scripts/kit-init.sh --roles: the difference between the role set you asked for and the kit'"'"'s.\n%s' "$ROLES_LINES" >> "$ROLES_FILE"
  fi
  ROLES="$ROLES_NEW"
  say "  role set → '${ROLES}': process/ROLES now says$( [ -n "$ROLES_LINES" ] && printf ' %s' $ROLES_LINES || printf ' nothing new' ) — no script was edited"
else
  ROLES="$OLD_ROLES"
  say "  role set left as copied: '${ROLES}' (change it with --roles)"
fi
# This script's own commits use SELF_ROLE (the pre-role hat), not a member picked from ROLES.

# --- the gate command ---
case "$GATE_MODE" in
fill)
  # Insert the record directly under `GATES=(`, and drop the frame's line saying the table is empty on purpose. The
  # command travels through ENVIRON, not `awk -v`: -v interprets backslash escapes, and a gate command is
  # not ours to rewrite. `cat >` rather than `mv` keeps the file's mode bits.
  KIT_INIT_GATE_RECORD="  \"gate|core|${GATE_CMD}\"" \
    awk '/^[[:space:]]*# ── EMPTY ON PURPOSE\./ { next } { print } /^GATES=\($/ && !done { print ENVIRON["KIT_INIT_GATE_RECORD"]; done=1 }' \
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
unset CDPATH
REPO_ROOT="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")/.." && pwd)"
cd "\$REPO_ROOT"

# --quick and --scope are ACCEPTED and IGNORED here: finish-pr.sh calls
# \`verify.sh --quick\`, and a generated single-gate runner has nothing to skip.
# They are accepted rather than rejected so the landing path works on day one.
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
case "$GATE_CMD" in
  true|:|/bin/true|/usr/bin/true) say "     ⚠ the gate '${GATE_CMD}' checks nothing: every landing passes it. Declare real gates in scripts/verify.sh's GATES table." ;;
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

Run \`ls progress/*/\`
to see the board (every column; \`done/\` and \`history/\` are the long ones, so name one to list it alone). \`declined/\` is terminal — a card considered and refused, kept for the reason it carries. Each filename is \`${PREFIX}-NNN-<slug>.md\`; the folder is the status.
\`./scripts/check-board.sh\` reports board drift. Older entries rotate into
\`progress/history/\` via \`./scripts/archive-progress.sh\`.

## How to write an entry

Two shapes below are REQUIRED, not stylistic — a script reads each one:

- the \`## Log\` heading itself: the drift report probes for it
  (\`## Log\` alone, or followed by a space and more text — \`## Log:\` and \`## Logistics\` do not count) before it can report this section's size;
- a dated \`###\` boundary per session: the log rotation splits this file on
  \`### YYYY-MM-DD\` when it rotates, so each session's entries sit under ONE heading.
  **\`###\`, not \`##\`, and that is load-bearing rather than stylistic.** The rotation reads a
  \`## YYYY-MM-DD\` heading as one entry that runs to the next \`## \`, so every dated \`###\` under it is
  kept or rotated with it. Any other \`## \` heading ends the Log: the drift report's \`[c]\` log arm and
  \`[n]\` kit-feedback-line arm, the initializer's already-lived probe and the rotation read no entry below it.

One more line is read, as a warning only, when \`PROJECT.md\`'s \`kit-feedback:\` is \`auto\` (the
default): the drift report's \`[n]\` kit-feedback-line arm looks in the newest entry for a closing \`kit-feedback: none\` or
\`kit-feedback: K-NN[, K-NN…]\` line (a dispatched leg's \`kit-finding:\` line answers it too; \`process/MANUAL.md\`
§ Kit feedback) and warns when it is absent.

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
# THE LIST IS DECLARED ONCE, here, and the self-check (§ 6) proves each entry with git's own matcher.
# An adopter's .gitignore whose last line has no newline would take the first entry onto that line
# (`node_modules/.kanban-wt/`), breaking both rules with no error: a newline goes first, and only when an
# entry is about to be added, so a run that adds nothing leaves the file as it was.
KIT_IGNORE_ENTRIES=('.kanban-wt/' '.kanban-wt.lock/' '.kanban-wt.lock.reap/' "$KIT_HAT_FILE_REL" '.progress-records/' '.env' '.env.*' '!.env.example')
touch "$ROOT/.gitignore"
IGN_ADDED=0
for entry in "${KIT_IGNORE_ENTRIES[@]}"; do
  grep -qxF "$entry" "$ROOT/.gitignore" && continue
  [ -z "$(tail -c1 "$ROOT/.gitignore" 2>/dev/null)" ] || printf '\n' >> "$ROOT/.gitignore"
  printf '%s\n' "$entry" >> "$ROOT/.gitignore"; IGN_ADDED=$((IGN_ADDED+1))
done
if [ "$IGN_ADDED" -eq 1 ]; then _ign_word=entry; else _ign_word=entries; fi
say "  .gitignore: ${IGN_ADDED} ${_ign_word} added (kanban worktree, $KIT_HAT_FILE_REL, .progress-records/, .env secrets)"

# =============================================================================
# 4. HOOKS
# =============================================================================
step "Wiring the git hooks"
# THE MODE BIT IS REPAIRED HERE, before § 5's commit, so it reaches the trunk and every clone
# (setup.sh repairs only its own checkout). A hand copy can drop it, and git then IGNORES a
# non-executable hook and the commit succeeds.
# So are the kit's other programs, before anything below runs one of them: a tool that drops one bit drops them all. Only a file the manifest
# names, that opens with #!, outside scripts/lib/ (read, not run); a link and a file of the project's own are never touched. Where
# core.fileMode is false git does not see the bit on the file, so it is set in the index too. scripts/verify.sh is the project's: the preflight names it.
_xb=0
while IFS=$'\t' read -r _xm _xp; do
  [ -f "$ROOT/$_xp" ] && [ ! -L "$ROOT/$_xp" ] && { [ "$_xm" = 100644 ] || [ ! -x "$ROOT/$_xp" ]; } || continue
  _xl=""; IFS= read -r _xl < "$ROOT/$_xp" || true
  case "$_xl" in '#!'*) ;; *) continue ;; esac
  chmod +x "$ROOT/$_xp" 2>/dev/null || true
  git -C "$ROOT" --literal-pathspecs add --chmod=+x -- "$_xp" && [ -x "$ROOT/$_xp" ] && _xb=$((_xb + 1)) || true
done < <(git -C "$ROOT" -c core.quotePath=off ls-files -s |
  awk -F'\t' 'NR == FNR { if ($0 !~ /^#/ && split($0, f, "  ") >= 2 && f[2] !~ /^scripts\/(lib\/|verify\.sh$)/) k[f[2]] = 1; next } $2 in k { print substr($1, 1, 6) "\t" $2 }' \
    <(cat "$KIT_MANIFEST_FILE" 2>/dev/null; echo '#') -)
[ "$_xb" -eq 0 ] || say "  executable bit put back on $_xb of the kit's programs, which the copy or the unpack had dropped"
chmod +x "$ROOT"/scripts/githooks/* 2>/dev/null || true
_hp="$(kit_hooks_replaced "$ROOT")"
git -C "$ROOT" config core.hooksPath scripts/githooks
say "  core.hooksPath = scripts/githooks  (proven below by a real rejected commit)"
[ -z "$_hp" ] || say "$_hp"

# The agent's hooks are separate from the git hooks above. They are written unless --no-hooks said otherwise, by the library scripts/agent-setup.sh writes them with.
if [ "$ENABLE_HOOKS" = "true" ]; then
  say "  agent: $AGENT ($AGENT_WHY)"
  for _af in "${AGENT_FILES[@]}"; do
    case "$(kit_aform_state "$ROOT" "$AGENT" "$_af")" in
      absent)
        if kit_aform_put "$ROOT" "$AGENT" "$_af"; then say "  $_af: written"
        else say "  $_af: could not be written"; HOOKS_LEFT="$HOOKS_LEFT $_af"; fi ;;
      same)  say "  $_af: already what the kit writes, left alone" ;;
      wired) say "  $_af: yours, and it names every hook command of the kit; left alone" ;;
      *)     _as="$(kit_aform_other "$ROOT" "$AGENT" waits)"
             if [ "$_af" = "$KIT_AFORM_REL" ] && [ -n "$_as" ]; then say "  $_as"
             else say "  $_af: yours or a link, and left alone"; fi
             [ "$_af" = "$KIT_AFORM_REL" ] || HOOKS_LEFT="$HOOKS_LEFT $_af" ;;
    esac
  done
  # A new project's day one waits for the check of its agent. Without this line none does.
  [ ! -f "$ROOT/$KIT_AFORM_REL" ] || [ -L "$ROOT/$KIT_AFORM_REL" ] || grep '^- day one: ' "$ROOT/$KIT_AFORM_REL" >/dev/null || echo "$KIT_AFORM_DAY_ONE" >> "$ROOT/$KIT_AFORM_REL"
fi

# The modules named by --with, enabled through the one program that enables them. The seams are stamped by now,
# so a module's files arrive carrying this project's prefix, trunk and name.
if [ ${#WITH_NAMES[@]} -gt 0 ]; then
  step "Enabling modules (--with)"
  for _wn in "${WITH_NAMES[@]}"; do
    _wrc=0; _wo="$(bash "$ROOT/scripts/module.sh" enable "$_wn" 2>&1)" || _wrc=$?
    # module.sh ends by telling the caller to commit; this script commits next.
    # ...and its "NOTHING WAS CHANGED" speaks for the module alone, which is no longer the whole tree's state.
    awk '/^Nothing is committed\./ { exit } /NOTHING WAS CHANGED/ { next } { l[++n] = $0 } END { while (n && l[n] == "") n--; for (i = 1; i <= n; i++) print "  " l[i] }' <<< "$_wo"
    [ "$_wrc" -eq 0 ] || kit_refuse 1 module-enable-after-stamp \
      "Error: module $_wn did not enable (exit $_wrc; scripts/module.sh said why above, and placed nothing of it); the tree is stamped and not committed." \
      "Next: fix what is named above, then finish by hand: ./scripts/module.sh enable $_wn (and each --with module after it), then git add -A and commit the initialization. kit-init does not run twice, so do not re-run it."
  done
  say "  modules enabled: ${WITH_NAMES[*]} (recorded in process/MODULES; committed with the rest below)"
fi

# The closing words about the agent's hooks, printed on every successful exit.
hooks_note() {
  local _hn_check="Then have a session of $AGENT run ./scripts/agent-check.sh until it passes: day one waits for it."
  say ""
  if [ "$ENABLE_HOOKS" != "true" ]; then
    say "  The agent's hooks are OFF. To turn them on, in your own terminal, at the project root:"
    say "      ./scripts/agent-setup.sh $AGENT"
    say "  then restart the session."
  elif [ -n "$HOOKS_LEFT" ]; then
    say "  Not all of $AGENT's hooks are wired by this run:$HOOKS_LEFT"
    say "  In your own terminal, at the project root, run ./scripts/agent-setup.sh $AGENT: it writes what is missing, and shows what to merge into a file of yours. Then restart the session."
    say "  $_hn_check"
  else
    say "  For $AGENT's hooks you must still do this:"
    kit_aform_after "$ROOT" "$AGENT" | sed 's/^/      /'
    say "      $_hn_check"
  fi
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
[ -z "$GATE_MODE" ] || git -C "$ROOT" add --chmod=+x -- scripts/verify.sh   # this run wrote it; with core.fileMode false git saw no bit
# (The stamp always changes scripts/config.sh, so something is always staged here: a second run is refused before this point.)
git -C "$ROOT" -c core.quotePath=off diff --cached --name-only | sed 's/^/    /'
ki_commit -q -m "[$SELF_ROLE] kit-init: initialize the kit — prefix $PREFIX, trunk $TRUNK"
# THROUGH THE RETRY HELPER, here and at the self-check pushes below: a bare push that loses
# a race leaves the commit local. Its rebase-on-rejection is safe because the preflight
# guarantees this checkout is ON the trunk.
# A REFUSED FIRST PUSH (a protected branch, a pre-receive rule, a credential) leaves the initialization
# committed here and not on the trunk, and the self-check unrun; a re-run refuses as "already lived". So the
# route is printed here. It supersedes the helper's last line: on day one PROJECT.md names no principal
# yet, so ./scripts/ask.sh has nobody to ask. No preflight can see this coming: a `git push --dry-run`
# does not run the remote's hooks.
if ! git_push_with_retry "$ROOT" "$REMOTE" "$TRUNK"; then
  # kit-route: git -C $(kit_sq "$ROOT") push $REMOTE $TRUNK => the operator's act, named so in this Next:
  kit_refuse 1 first-push-refused \
    "✗ kit-init STOPPED: the initialization is committed in this checkout and is NOT on $REMOTE/$TRUNK, and the self-check has not run." \
    "Next: do not re-run kit-init.sh (it refuses a repository that has lived). Answer what refused the push (git's words above), then push it, the operator's act:  git -C $(kit_sq "$ROOT") push $REMOTE $TRUNK" \
    "      Then run ./scripts/check-board.sh and ./scripts/test/run.sh --core in place of the self-check." \
    "      If $REMOTE refuses every push to $TRUNK (a protected branch, a pre-receive rule), the project is in process/GIT-HOSTING.md § 6's blocked-push regime; a trunk another authority owns is outside the kit's scope (process/GIT-HOSTING.md § 2)."
fi
say "  committed + pushed → $REMOTE/$TRUNK"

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
# hook FIRES — plus invariants: a hat declaration is session state, the ignore entries are in
# force, and the census.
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
  # The card is minted from the template, whose own title and acceptance lines the move to dev_complete/ refuses (card-template-placeholder: a card nobody wrote
  # is not ready for review). The scratch card is written here, so the move below tests the board and not that refusal: the title line, and the first
  # acceptance bullet in place of the template's three. The lines it rewrites are the lines that refusal compares: a `title:` line or a `- [ ] ` bullet holding a
  # placeholder token. The token is byte for byte lib/qa-gate.sh's KIT_TEMPLATE_TOKEN (this script does not source that library; the self-test holds the two identical),
  # so a customised template's own fixed line whose `<` is prose stays on the card, and a blank in any script is written over.
  ki_tok='<[^<>[:space:][:digit:]=!-][^<>]*>'
  LC_ALL=C awk -v tok="$ki_tok" '
    # card-read-exempt: this writes the scratch card its own title line and reads no key of a card
    /^title:/ && $0 ~ tok { print "title: \"kit-init self-check scratch card\""; next }
    /^- \[ \] / && $0 ~ tok { if (!ac++) print "- [ ] AC1 — the scratch card moves through the board and is removed again"; next }
    { print }' "$ROOT/progress/todo/$SCRATCH_FILE" > "$ROOT/progress/todo/$SCRATCH_FILE.new" \
    && mv "$ROOT/progress/todo/$SCRATCH_FILE.new" "$ROOT/progress/todo/$SCRATCH_FILE" \
    || sc_bad "could not write the scratch card's title and acceptance line"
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
# CLAUDE_PROJECT_DIR is set to this root so that no inherited value from another repo's session
# can name another board: check-board.sh follows it only where its own directory is in no
# repository.
BOARD_RC=0
BOARD_OUT="$(CLAUDE_PROJECT_DIR="$ROOT" "$ROOT/scripts/check-board.sh" 2>&1)" || BOARD_RC=$?
# THE VERDICT LINE DECIDES. Nothing else does: re-scanning the rendered ⚠ lines would make this
# a second parser of a human-readable format, and advisory lines would fail installs.
# (scripts/release.sh gate (d) keys on the verdict line the same way.)
if grep -q -- 'board-drift: clean' <<< "$BOARD_OUT"; then
  sc_ok "check-board.sh: clean"
elif ! grep -q -- '^── board-drift: ' <<< "$BOARD_OUT"; then
  # NO VERDICT IS NO CHECK: the report did not run, or ended before its last line, and it has no finding to attribute either.
  sc_bad "check-board.sh printed no verdict (exit $BOARD_RC), so the board was NOT checked. What it printed last:"
  printf '%s\n' "${BOARD_OUT:-(nothing)}" | tail -n 5 | sed 's/^/      /' >&2
  [ -x "$ROOT/scripts/check-board.sh" ] || echo "      scripts/check-board.sh has no executable bit, and this run could not set it: the disk keeps no modes, or there is no process/KIT-MANIFEST to name the kit's files." >&2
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
# A tracked file that is unchanged prints nothing in git status, so the index is asked first.
if git -C "$ROOT" ls-files --error-unmatch -- "$KIT_HAT_FILE_REL" >/dev/null 2>&1; then
  sc_bad "a hat declaration is tracked — $KIT_HAT_FILE_REL is committed, so every clone shares one hat (role-gate.md § 2): remove it from the index and keep the file"
elif git -C "$ROOT" status --porcelain --untracked-files=all | grep -F -- "$KIT_HAT_FILE_REL" >/dev/null; then
  sc_bad "a hat declaration shows up in git status — $KIT_HAT_FILE_REL is not ignored (role-gate.md § 2)"
else
  sc_ok "a hat declaration is invisible to git status — session state, not repository content"
fi
[ "$SR_PRE_EXISTING" = true ] || { rm -f "$SR_FILE"; rmdir "$SR_DIR" 2>/dev/null || true; }

# --- (5b) every ignore entry § 3 declares is IN FORCE: git's own matcher, never a grep for the line ---
# A line can be present and do nothing: glued onto an adopter's last line, or overridden by a later line of
# theirs. Each entry is proven on a path it must match: a path inside a directory entry (git matches `dir/`
# only on a directory), `*` replaced, and a `!` entry's path must NOT be ignored. --no-index reads the rules
# whether or not the path is tracked; a tracked hat file is (5)'s finding.
IGN_BAD=""
for entry in "${KIT_IGNORE_ENTRIES[@]}"; do
  case "$entry" in
    '!'*) ign_probe="${entry#!}"; ign_want=1 ;;
    */)   ign_probe="${entry}kit-init-probe"; ign_want=0 ;;
    *)    ign_probe="$entry"; ign_want=0 ;;
  esac
  ign_probe="${ign_probe//\*/kit-init-probe}"
  git -C "$ROOT" check-ignore --no-index -q -- "$ign_probe" >/dev/null 2>&1 && ign_rc=0 || ign_rc=$?
  [ "$ign_rc" -eq "$ign_want" ] || IGN_BAD="${IGN_BAD} '${entry}'"
done
if [ -z "$IGN_BAD" ]; then
  sc_ok ".gitignore — each of the kit's ${#KIT_IGNORE_ENTRIES[@]} entries is in force (git check-ignore on a path it must match)"
else
  sc_bad ".gitignore — entries not in force:${IGN_BAD}. A line of your .gitignore overrides them, or one was written onto your last line; 'git check-ignore -v --no-index <path>' names the rule that wins"
fi

# --- (6) THE CENSUS — nothing was stamped, asserted rather than promised ---------------------
# process/contracts/config-seam.md: a kit file is never rewritten for a project. The role documents and the
# card templates are counted against the manifest the zip carries: each must still hash to its own row, so a
# stamp that crept back (a prefix, a trunk, a name written into one of them) fails here, on day one, and not at
# the first upgrade. No manifest (a clone of the kit) or no sha256 tool: said, not counted.
CENSUS_SEEN=0; CENSUS_SAME=0; CENSUS_MAN="$ROOT/process/KIT-MANIFEST"; CENSUS_SHA=""
if command -v shasum >/dev/null 2>&1; then CENSUS_SHA="shasum -a 256"
elif command -v sha256sum >/dev/null 2>&1; then CENSUS_SHA="sha256sum"; fi
if [ -f "$CENSUS_MAN" ] && [ -n "$CENSUS_SHA" ]; then
  while IFS='  ' read -r c_hash c_path c_rest; do
    case "$c_path" in
      .claude/roles/*.md|.claude/templates/*.md) ;;
      *) continue ;;
    esac
    [ -f "$ROOT/$c_path" ] || continue
    CENSUS_SEEN=$((CENSUS_SEEN + 1))
    if [ "$($CENSUS_SHA "$ROOT/$c_path" | awk '{print $1}')" = "$c_hash" ]; then CENSUS_SAME=$((CENSUS_SAME + 1))
    else sc_bad "census — $c_path was changed on day one: it no longer hashes to its process/KIT-MANIFEST row, so every upgrade of it would be a hand merge"; fi
  done < <(grep -v '^#' "$CENSUS_MAN" 2>/dev/null || true)
  [ "$CENSUS_SEEN" -eq "$CENSUS_SAME" ] && sc_ok "census — nothing stamped: ${CENSUS_SAME} of ${CENSUS_SEEN} file(s) in .claude/roles + .claude/templates hash to their manifest row"
else
  sc_ok "census — nothing stamped: not counted (this tree has no process/KIT-MANIFEST or no sha256 tool, so there is no row to compare)"
fi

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
  say "  Next: write your project doc + adapter${_rd_own}, fill ${_rd_next}scripts/config.sh's CODE_GLOBS and TEST_GLOBS$( [ -n "$PREP_CMD" ] || printf ' (and POST_MERGE_PREP if your gate needs installed dependencies)' ),"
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
  _prd="${PRD_PREFIX_NEW:-PRD}"
  say "    the FIRST id, a literal because this board is empty and next-id.sh correctly refuses:"
  say "      ./scripts/new-issue.sh <slug> --id ${PREFIX}-001 --prd ${_prd}-001 --stories ${_prd}-001-F1-S1,…"
  say "    every mint AFTER the first:"
  say "      ./scripts/new-issue.sh <slug> --id \"\$(./scripts/next-id.sh)\" --prd ${_prd}-001 --stories …"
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
  say "    To undo this run, re-run kit-init to see the exact undo (it prints the revert recipe)."
  exit 1   # exit-class: internal
fi
