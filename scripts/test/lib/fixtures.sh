# KIT-CLASS: MIXED — self-test harness, the shared fixtures. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/lib/fixtures.sh — sourced by scripts/test/run.sh, never run on its own.
# The fixtures every case family builds on: the neutral config, the outcome recorders
# (PASS, FAIL, SKIP and N/A-on-lived-tree), make_sandbox and the seeders, the seam neutralizers (_neu_*, _kit_neutral_*), the
# origin_* readers, and the anchored plant helpers.
# =============================================================================

# ── THE NEUTRAL CONFIG — the kit's SHIPPED value for every seam the sandbox copies in,
#    declared here and DERIVED FROM NOTHING IN THE ADOPTER'S TREE. make_sandbox copies the
#    real scripts/ in, config blocks and all; _kit_neutral_config resets them to these, so a
#    case asserts the kit's frame rather than this repository's configuration.
#
#    THESE MUST EQUAL WHAT THE KIT SHIPS, and case_ship_state asserts the real files still
#    carry them. If it reddens, correct the SHIPPED file or this constant — never only this
#    constant, or the harness certifies its own assumption.
KIT_NEUTRAL_PREFIX="KIT"
KIT_NEUTRAL_PRD_PREFIX="PRD"
KIT_NEUTRAL_PROJECT_NAME="<project name>"

# THE ROLE SET THE KIT SHIPS. DECLARED, not derived: `kit-init --roles` rewrites every copy
# of the alternation under scripts/, so an adopted tree has no unstamped source left to read.
# case_ship_state keeps it honest.
KIT_NEUTRAL_ROLE_PREFIXES='PM|Dev|QA|Refactorer|UIDesigner|Orchestrator|Architect'

# THE SCAFFOLDING SENTINEL, DECLARED — the whole line the two shipped root documents carry.
# Not derived from those documents: both are REPLACE-class, so on an adopted tree they are
# gone and a derivation would stop the harness from starting. check-board.sh's probe for this
# literal is asserted by case_scaffolding_fixture_matches_the_tree arm (b), and the shipped
# documents by arm (a) wherever a shipped copy survives. It is the WHOLE LINE, matched with
# `grep -qxF`, so a backticked mention of the token in prose cannot satisfy it.
KIT_SCAFFOLD_MARK='<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->'

# THE REPLACE DISPOSITION DECLARATION, which arm (g1) uses to SELECT its population while
# KIT_SCAFFOLD_MARK is the TEST it applies. A fixture must write both, or the arm correctly
# skips it.
KIT_REPLACE_DISPOSITION='KIT-DISPOSITION: REPLACE'

# THE FILL DISPOSITION: arm (g2) counts blanks only in a PROJECT.md that declares FILL, so a
# fixture that wants the FILL finding must write the declaration the shipped sheet carries.
KIT_FILL_DISPOSITION='KIT-DISPOSITION: FILL'

# ── The seam values this harness runs against. ───────────────────────────────
# SB_PREFIX is the NEUTRAL prefix, not the adopter's: the sandbox's scripts resolve
# KIT_NEUTRAL_PREFIX, and cards seeded with any other prefix would disagree with them.
SB_PREFIX="$KIT_NEUTRAL_PREFIX"
SB_TRUNK="$(git -C "$REAL_REPO_ROOT" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||' || true)"
if [ -z "$SB_TRUNK" ]; then
  SB_TRUNK="$(sed -n 's/^KWT_TRUNK_LAST_RESORT="\${KWT_TRUNK_LAST_RESORT:-\([^}]*\)}"/\1/p' \
                "$REAL_SCRIPTS/lib/kanban-worktree.sh" 2>/dev/null | head -1)"
fi
# NO SECOND DEFAULT HERE (`config-seam.md` § 2): if the declaration's shape moved, a fallback
# would build every sandbox on a trunk name read from nowhere. Die instead.
if [ -z "$SB_TRUNK" ]; then
  echo "FIXTURE: could not read the trunk from origin/HEAD, and the KWT_TRUNK_LAST_RESORT" >&2
  echo "         declaration in scripts/lib/kanban-worktree.sh did not parse either." >&2
  echo "         The declaration shape is contracted (process/contracts/config-seam.md § 2)." >&2
  echo "         Refusing to invent a trunk name: every sandbox below would be built on it." >&2
  exit 1
fi
# The first role of the set the SANDBOX runs — the kit's shipped set, which _neu_roles
# resets it to.
SB_ROLE="${KIT_NEUTRAL_ROLE_PREFIXES%%|*}"

# --- Result accounting -------------------------------------------------------
PASS=0; FAIL=0; SKIP=0; LIVED=0
declare -a RESULTS
# _paint <colour code> <word> sets _P to the word, coloured only when stdout is a terminal and NO_COLOR is unset.
# A function that prints through a command substitution would see a pipe, so the caller reads _P.
_paint() { if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then _P=$'\033['"$1"'m'"$2"$'\033[0m'; else _P="$2"; fi; }
ok()   { PASS=$((PASS+1)); RESULTS+=("PASS  $1"); _paint 32 PASS; printf '  %s  %s\n' "$_P" "$1"; }
bad()  { FAIL=$((FAIL+1)); RESULTS+=("FAIL  $1${2:+ — $2}"); _paint 31 FAIL; printf '  %s  %s%s\n' "$_P" "$1" "${2:+ — $2}"; }
skp()  { SKIP=$((SKIP+1)); RESULTS+=("SKIP  $1${2:+ — $2}"); _paint 33 SKIP; printf '  %s  %s%s\n' "$_P" "$1" "${2:+ — $2}"; }

# ── N/A ON A LIVED TREE — a FOURTH outcome kind, and a CLOSED one. ────────────
#
# Some cases assert a file's shape AS THE KIT SHIPS IT. On a tree past day one that shape is
# legitimately gone (filled, replaced or stamped), so the case has no subject: not a PASS,
# not a FAIL, and not a SKIP, which the adopted-tree comparison S(adopted) = S(pristine)
# would absorb. Do not widen such a case to accept the shipped shape OR the adopted one: it
# then passes on every tree and measures neither.
#
# THE REASON MUST NAME THE FILE whose shipped shape is absent, or skp_lived refuses it as a
# FAIL. It is a SHAPE test (a token with a known extension); it does not check the file
# exists, because a DELETE-IF-UNUSED member removed on day one is exactly this case.
_lived_names_a_file() {  # <reason>
  printf '%s' "${1:-}" | grep -E '[A-Za-z0-9_-]\.(md|sh|json|js|py|txt|yml|yaml|example|skeleton|template|manifest)([^A-Za-z0-9]|$)' >/dev/null
}
skp_lived() {  # <case finish line> <why the subject is absent on a tree that has lived>
  if ! _lived_names_a_file "${2:-}"; then
    bad "$1" "REFUSED by skp_lived: the reason must NAME THE FILE whose shipped shape is absent, and this one names none — '${2:-}'. A reason that names no file cannot be checked by anyone, which is how a case goes N/A forever. (The check is a SHAPE test: a token with a known file extension. It does not verify the file exists.)"
    return
  fi
  LIVED=$((LIVED+1)); RESULTS+=("N/A   $1 — $2"); _paint 36 N/A; printf '  %s   %s — %s\n' "$_P" "$1" "$2"
}

# Per-case failure accumulator. A case notes each unmet check, then finalizes
# with ok/bad based on whether anything was noted.
_cf=""
cf() { _cf="${_cf}${_cf:+; }$1"; }
cf_reset() { _cf=""; }
finish() { if [ -z "$_cf" ]; then ok "$1"; else bad "$1" "$_cf"; fi; }

# script_libs <script>… — the file names of the libraries the scripts source, and those the libraries
# source in turn, once each: every dot-source line, whether it starts with the dot or follows `&&`, `||`
# or `!`, spelled `. "$SCRIPT_DIR/lib/<f>"`, `. "$SCRIPT_DIR/../lib/<f>"`, `. "$ROOT/scripts/lib/<f>"`,
# `. "$<NAME>_LIB_DIR/<f>"` (`${…}` braces allowed) or `. "$(dirname "${BASH_SOURCE[0]}")/<f>"`. A fixture
# that copies a script's libraries, or checks they ship, takes the list from here, so a library a script
# gains is in it. A library the tree lacks is still named. Any other dot-source line that names `/lib/`,
# a `LIB_DIR` or BASH_SOURCE comes out as `UNPARSED: <line>`, a name no tree holds, so a new spelling
# turns the fixture red and is never skipped.
_script_libs_seen=" "
script_libs() { _script_libs_seen=" "; local f; for f in "$@"; do _script_libs_of "$f"; done; }
_script_libs_of() {
  local dir l found kind name
  [ -f "$1" ] || return 0
  # Each hit is `<kind> <name>`: L sits beside the script's lib/ (or is it), U in ../lib, R in the tree's scripts/lib.
  # A line is split at `;`, `&&` and `||` first, so a line sourcing two libraries names both.
  found="$(sed '/^[[:space:]]*#/d' "$1" | tr ';&|' '\n\n\n' | sed -n -E \
      -e 's/^(.*[[:space:];&|!(])?\. "\$\{?SCRIPT_DIR\}?\/\.\.\/lib\/([^"]*)".*/U \2/p;t' \
      -e 's/^(.*[[:space:];&|!(])?\. "\$\{?SCRIPT_DIR\}?\/lib\/([^"]*)".*/L \2/p;t' \
      -e 's/^(.*[[:space:];&|!(])?\. "\$\{?ROOT\}?\/scripts\/lib\/([^"]*)".*/R \2/p;t' \
      -e 's/^(.*[[:space:];&|!(])?\. "\$\{?[A-Z_]*LIB_DIR\}?\/([^"]*)".*/L \2/p;t' \
      -e 's/^(.*[[:space:];&|!(])?\. "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/([^"]*)".*/L \2/p;t' \
      -e '/(^|[[:space:];&|!(])(\.|source)[[:space:]]+".*(\/lib\/|LIB_DIR|BASH_SOURCE)/s/^[[:space:]]*/X UNPARSED: /p')"
  [ -n "$found" ] || return 0
  while IFS= read -r l; do
    kind="${l%% *}"; name="${l#* }"
    case "$_script_libs_seen" in *" $name "*) continue ;; esac
    _script_libs_seen="$_script_libs_seen$name "
    printf '%s\n' "$name"
    case "$kind" in
      X) continue ;;
      U) dir="${1%/*}/../lib" ;;
      R) case "$1" in */scripts/*) dir="${1%%/scripts/*}/scripts/lib" ;; *) dir="${1%/*}/lib" ;; esac ;;
      *) case "${1%/*}" in */lib) dir="${1%/*}" ;; *) dir="${1%/*}/lib" ;; esac ;;
    esac
    _script_libs_of "$dir/$name"
  done <<EOF_LIBS
$found
EOF_LIBS
}

# --- Sandbox construction ----------------------------------------------------
# Sets globals: SB_TMP (temp root), SB_WORK (work repo), SB_ORIGIN (bare remote).
SB_TMP=""; SB_WORK=""; SB_ORIGIN=""; SB_OUT=""; SB_OUT_MADE=""
teardown() {
  [ -n "$SB_TMP" ] && rm -rf "$SB_TMP" 2>/dev/null; SB_TMP=""
  [ -n "$SB_OUT_MADE" ] && rm -rf "$SB_OUT_MADE" 2>/dev/null; SB_OUT_MADE=""; SB_OUT=""
}

# sandbox_outside_tmp — sets SB_OUT to a directory whose physical path is not under /tmp, for a case whose
# subject treats /tmp specially (brainstorming's stop-server.sh deletes a session directory under /tmp whole).
# The sandbox when it is already outside (a TMPDIR that is not under /tmp); else a directory made under
# /var/tmp, because Linux and WSL put every `mktemp -d` under /tmp. teardown removes it with the sandbox.
# Status 1 when there is none to be had (no writable /var/tmp, or one that leads back into /tmp): the
# case SKIPs and says so.
sandbox_outside_tmp() {
  local p
  SB_OUT=""
  p="$(cd "$SB_TMP" 2>/dev/null && pwd -P)" || return 1
  case "$p" in /tmp/*|/private/tmp/*) ;; *) SB_OUT="$SB_TMP"; return 0 ;; esac
  SB_OUT_MADE="$(mktemp -d /var/tmp/kit-test.XXXXXX 2>/dev/null)" || { SB_OUT_MADE=""; return 1; }
  p="$(cd "$SB_OUT_MADE" 2>/dev/null && pwd -P)" || return 1
  case "$p" in /tmp/*|/private/tmp/*) return 1 ;; esac
  SB_OUT="$SB_OUT_MADE"
  return 0
}
trap teardown EXIT

# Commit in the work repo BYPASSING the role-prefix hook (setup commits are
# infrastructure, not role work). Board-script commits still go through the hook
# naturally and carry [Role] prefixes.
sbcommit() { MSG_OK=1 git -C "$SB_WORK" commit "$@"; }

# seed_issue <folder> <id> <slug> <type> <title> [branch]
# The frontmatter must match the shipped templates' key set, `pr:` included, because
# `--set-pr` writes back only into an existing `pr:` line. This hand-written seed is not
# evidence the templates produce it: case_move_issue_set_pr_on_a_minted_card mints from the
# real template for that.
# ONE AC bullet + a matching, well-formed '## QA Verdict' table (a PASS row with real-looking
# evidence, plus the required 'shadow-check' row): finish-pr.sh's QA-Verdict landing precondition
# reads both, so every existing landing case keeps working without being touched individually.
# The AC1 row's pointer names the sandbox's ARCHIVE.md at line 1, quoting it verbatim — a real
# path:line the gate's pointer-resolution and quote checks both pass. It is NEVER the card's own
# file: the gate refuses that (qa-verdict-self-pointer), and a card moves, so its own path would
# not resolve after the move either. make_sandbox writes ARCHIVE.md; the line is held there.
seed_issue() {
  local folder="$1" id="$2" slug="$3" type="$4" title="$5" branch="${6:-n/a}"
  local f="$SB_WORK/progress/$folder/${id}-${slug}.md"
  local ac1_text="- [ ] AC1 — the sandbox's seeded behaviour holds."
  cat > "$f" <<EOF
---
id: ${id}
type: ${type}
title: ${title}
branch: ${branch}
pr: null
created_at: 2026-01-01
created_by: PM
forks: none
---

# ${id} — ${title}

## Acceptance Criteria

${ac1_text}

## QA Verdict

| AC id | verdict | evidence kind | evidence pointer |
|---|---|---|---|
| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |
| shadow-check | — | — | assertions removed: none |

## Activity

- 2026-01-01 [PM] Seeded for the sandbox self-test.
EOF
}

# machine_git_config_off <empty-dir> — in THIS shell, leave no global or system git config in reach:
# HOME and XDG_CONFIG_HOME name the empty directory, GIT_CONFIG_NOSYSTEM=1 drops the system file, and
# the GIT_CONFIG_GLOBAL, _SYSTEM, _COUNT and _PARAMETERS variables are unset. run.sh calls it once for
# the whole run, so a key the machine sets (init.defaultBranch, commit.gpgsign, core.hooksPath) cannot
# answer in the project's place in any case. GIT_CONFIG_GLOBAL would read better, and needs git 2.32,
# newer than the 2.28 README.md's day one names. The sandbox's identity is repo-local, so commits still work.
machine_git_config_off() {
  unset GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
  export HOME="$1" XDG_CONFIG_HOME="$1" GIT_CONFIG_NOSYSTEM=1
}

# _tmp_make <d|f> <name> — a temp directory (d) or file (f) under ${TMPDIR:-/tmp}, printed. The one place the harness library
# makes one: macOS `mktemp` given no template ignores TMPDIR (GNU honours it), and a template works on both.
_tmp_make() {  # macOS gives TMPDIR a trailing slash: strip it, so the path has no "//" for a case that compares paths
  local r="${TMPDIR:-/tmp}"; r="${r%/}"
  if [ "$1" = d ]; then mktemp -d "$r/$2.XXXXXX"; else mktemp "$r/$2.XXXXXX"; fi
}

# no_machine_git_config <command> [args…] — run a command (a shell function too) with
# machine_git_config_off applied in a subshell, for a row that must hold whatever the run's own
# environment carries (a case that plants a key in HOME or GIT_CONFIG_GLOBAL and asserts it is shut out).
no_machine_git_config() {
  local h rc=0
  h="$(_tmp_make d kit-nogitcfg)" || return 1
  ( machine_git_config_off "$h"; "$@" ) || rc=$?
  rm -rf "$h"
  return "$rc"
}

# ps_stat <pid> — the process's state as `ps -o stat=` prints it (a Z first for a zombie), blanks
# removed; nothing when there is no such process or ps cannot say.
ps_stat() { ps -o stat= -p "$1" 2>/dev/null | tr -d ' \t'; }

# zombie_start — leave a zombie for a liveness case: a parent that never waits (it execs sleep) and its
# child, which exits after a second. Sets ZOMBIE_PID (the child) and ZOMBIE_PARENT; status 0 once ps
# names the child with a Z, 1 when that has not happened within five seconds. zombie_stop kills the
# parent, so the zombie is handed to init and reaped.
zombie_start() {
  local f i=0
  ZOMBIE_PID=""; ZOMBIE_PARENT=""
  f="$(_tmp_make f kit-zombie)" || return 1
  bash -c 'sleep 1 & echo "$!" > "$1"; exec sleep 300' _ "$f" &
  ZOMBIE_PARENT=$!
  while [ "$i" -lt 50 ]; do
    [ -n "$ZOMBIE_PID" ] || ZOMBIE_PID="$(cat "$f" 2>/dev/null)"
    case "$(ps_stat "${ZOMBIE_PID:-x}")" in Z*) rm -f "$f"; return 0 ;; esac
    sleep 0.1; i=$((i + 1))
  done
  rm -f "$f"
  return 1
}
zombie_stop() {
  [ -n "${ZOMBIE_PARENT:-}" ] || return 0
  kill "$ZOMBIE_PARENT" 2>/dev/null; wait "$ZOMBIE_PARENT" 2>/dev/null
  ZOMBIE_PARENT=""
  return 0
}

# _own_scripts_read — OWN_SCRIPTS: the files under this tree's scripts/ that the kit does not ship, relative to scripts/, one per line; empty on a
# tree not adopted. Read once per source tree, by _sandbox_scripts, in the shell the case runs in.
_own_scripts_read() {
  [ "${OWN_SCRIPTS_OF:-}" != "$REAL_SCRIPTS" ] || return 0
  OWN_SCRIPTS_OF="$REAL_SCRIPTS"; OWN_SCRIPTS=""
  [ -z "$(_tree_has_lived)" ] || OWN_SCRIPTS="$(_shipped_paths "$REAL_REPO_ROOT" | sed -n 's|^scripts/|./|p' |
    awk 'NR == FNR { k[$0] = 1; next } !($0 in k)' - <(cd "$REAL_SCRIPTS" && find . -path ./test -prune -o -type f -print) | sed 's|^\./||')"
}
# _less_own_scripts — a filter for a census of the sandbox's scripts/: the lines on standard input, each a path (absolute, or from
# scripts/) or a grep hit that opens with one, less those of the project's own scripts. A file a case planted passes.
_less_own_scripts() {
  if [ -z "${OWN_SCRIPTS:-}" ]; then cat; return; fi
  OWN="$OWN_SCRIPTS" R="$SB_WORK/scripts/" awk 'BEGIN { n = split(ENVIRON["OWN"], o, "\n"); r = ENVIRON["R"] }
    { p = $0; if (index(p, r) == 1) p = substr(p, length(r) + 1); sub(/^\.\//, "", p)
      for (i = 1; i <= n; i++) if (p == o[i] || index(p, o[i] ":") == 1) next
      print }'
}

# _sandbox_scripts — $SB_WORK/scripts: a copy of the scripts-under-test (never a symlink — the sandbox must own them so they resolve the sandbox as
# their root), without the harness and the add-ons' files, every config seam reset.
# THE TREE IS MADE ONCE PER RUN AND COPIED: the reset takes some twenty processes and gives the same tree each time, and nearly every case calls this. The copy
# is kept in $KIT_SANDBOX_TPL_DIR (run.sh; empty or unset = always built here) under a fingerprint of everything the reset reads: the source tree's bytes,
# modes and names, and the neutral values. A case that changes one of them therefore gets a tree of its own. case_the_copied_sandbox_scripts_are_the_built_ones holds it.
_sandbox_scripts() {
  local key="" tpl="" new
  _own_scripts_read
  if [ -n "${KIT_SANDBOX_TPL_DIR:-}" ]; then
    # nothing is kept where the fingerprint could not be read: an empty archive has a checksum too
    key="$( set -o pipefail; { printf '%s\n' "$REAL_SCRIPTS" "$KIT_NEUTRAL_PREFIX" "$KIT_NEUTRAL_PRD_PREFIX" "$KIT_NEUTRAL_PROJECT_NAME" "$KIT_NEUTRAL_ROLE_PREFIXES" "$KIT_STAMP_MARK"
             tar -C "$REAL_SCRIPTS" --exclude ./test -cf - . 2>/dev/null; } | cksum | tr ' ' '-' )" || key=""
    [ -z "$key" ] || tpl="$KIT_SANDBOX_TPL_DIR/$key"
    if [ -n "$tpl" ] && [ -d "$tpl" ]; then cp -R "$tpl" "$SB_WORK/scripts"; return; fi
  fi
  cp -R "$REAL_SCRIPTS" "$SB_WORK/scripts"
  # scripts/test/ is REMOVED, deliberately: a nested harness run would build and tear down
  # sandboxes inside this one while its case_isolation measured a tree the outer run is
  # rewriting. So nothing here executes run.sh, and case_cli_shape_across_the_shipped_set
  # lists it as unreached on every run.
  rm -rf "$SB_WORK/scripts/test"
  # ...and so is whatever an enabled module placed where add-ons extend the board scripts (the real tree
  # carries it because a module is enabled there): a sandbox is the neutral baseline, and a case that wants
  # an arm or a check plants it. Only the files go; the directory's README stays.
  rm -f "$SB_WORK"/scripts/check-board.d/[0-9][0-9]-*.sh
  rm -rf "$SB_WORK/scripts/move-check.d" "$SB_WORK/scripts/qa-cell.d"
  # A script the project wrote beside the kit's STAYS: a case of the project's own may run it. A census of the sandbox's scripts/
  # judges the kit's programs, so it reads its list through _less_own_scripts.
  # ...and reset every config-block seam `cp` just carried in (see _kit_neutral_config).
  # PLACEMENT IS LOAD-BEARING: it must run BEFORE _declare_sandbox_gate, which declares the
  # sandbox's gate into the emptied GATES table. case_kit_init_gate_and_remote_refusals(a)
  # needs that declared table, and would pass without its premise if this ran last.
  _kit_neutral_config
  # Kept whole or not at all: a copy made beside it and renamed.
  if [ -n "$tpl" ] && [ ! -e "$tpl" ] && mkdir -p "$KIT_SANDBOX_TPL_DIR" && new="$(mktemp -d "$KIT_SANDBOX_TPL_DIR/new.XXXXXX")" \
     && cp -R "$SB_WORK/scripts" "$new/scripts"; then mv "$new/scripts" "$tpl"; rmdir "$new"; fi
}

# make_sandbox [work_subdir]
# The optional arg names the work-repo subdirectory under the temp root (default
# "work"). Pass a name CONTAINING A SPACE (e.g. "work dir") to reproduce a repo
# path with a space — an unquoted command expansion word-splits on it, which is a
# real defect class this harness carries a dedicated case for.
make_sandbox() {
  local d   # the loop below names it; a caller's own `d` must survive the call
  SB_TMP="$(_tmp_make d kit-sandbox)"
  SB_ORIGIN="$SB_TMP/origin.git"
  SB_WORK="$SB_TMP/${1:-work}"

  git init --bare "$SB_ORIGIN" >/dev/null 2>&1
  git -C "$SB_ORIGIN" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1

  git init "$SB_WORK" >/dev/null 2>&1
  git -C "$SB_WORK" symbolic-ref HEAD "refs/heads/$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" config user.email "test@sandbox.invalid" >/dev/null 2>&1
  git -C "$SB_WORK" config user.name  "Sandbox Test"         >/dev/null 2>&1
  git -C "$SB_WORK" config init.defaultBranch "$SB_TRUNK"    >/dev/null 2>&1
  git -C "$SB_WORK" config commit.gpgsign false              >/dev/null 2>&1
  # The board mover's worktree and its lock directories are never tracked: a later publish_sandbox
  # (`git add -A`) would otherwise commit them as a gitlink. A shipped project ignores them the
  # same way; info/exclude keeps the sandbox's tree free of a tracked ignore file. So are the
  # progress records a refusal writes: the shipped .gitignore lists their directory.
  printf '%s\n' '.kanban-wt/' '.kanban-wt.lock/' '.kanban-wt.lock.reap/' '.progress-records/' >> "$SB_WORK/.git/info/exclude"

  # The scripts-under-test, neutral (below).
  _sandbox_scripts

  # The rest of the shipped executable surface, so a case can execute setup.sh.
  # Guarded: an adopter may have deleted it, and the population accounting in
  # case_cli_shape_across_the_shipped_set reports a shipped program gone missing.
  # NOT COPIED: .claude/, process/, docs/ and the root documents. Cases needing .claude/ build
  # it (kit_init_sandbox), and cases reading process/ read the REAL tree on purpose.
  [ -f "$REAL_REPO_ROOT/setup.sh" ]  && cp "$REAL_REPO_ROOT/setup.sh" "$SB_WORK/setup.sh"

  mkdir -p "$SB_WORK/progress/todo" "$SB_WORK/progress/in_progress" \
           "$SB_WORK/progress/dev_complete" "$SB_WORK/progress/qa_complete" \
           "$SB_WORK/progress/blocked" "$SB_WORK/progress/done" \
           "$SB_WORK/progress/declined" "$SB_WORK/progress/history"
  # THIS LITERAL LIST STAYS. A builder's list that drifts leaves a fixture incomplete and fails
  # loudly; a guard's list that drifts goes blind, which is why _lived_signals
  # (cases/check-board.sh) derives its columns and this does not. STATUS_FOLDERS is not the
  # answer: `history` is deliberately not a status folder, and a list derived from it alone
  # would silently stop creating progress/history/.
  for d in todo in_progress dev_complete qa_complete blocked done declined history; do
    : > "$SB_WORK/progress/$d/.gitkeep"
  done

  cat > "$SB_WORK/ARCHIVE.md" <<'EOF'
# ARCHIVE.md — condensed index of completed issues

## Archived
EOF

  # A gate runner the landing path can actually pass. The shipped frame ships with
  # an EMPTY table and refuses on purpose, so every sandbox that lands a branch
  # declares one echo gate — the harness is testing finish-pr.sh here, not the
  # project's real suite.
  _declare_sandbox_gate

  # Activate the role-prefix hook in the sandbox (this also applies to .kanban-wt,
  # which shares this repo's config).
  git -C "$SB_WORK" config core.hooksPath "$SB_WORK/scripts/githooks" >/dev/null 2>&1

  # A session that has declared its hat: the commit guard refuses a commit with none, and the
  # sandbox models a working session. Ignored as the shipped .gitignore ignores it, so
  # publish_sandbox's `git add -A` cannot commit it. A case about the missing hat, or about a
  # fresh day-one tree (kit_init_sandbox), calls sandbox_hat_clear.
  local hat_rel; hat_rel="$(_sandbox_hat_file)"
  printf '%s\n' "$hat_rel" >> "$SB_WORK/.git/info/exclude"
  sandbox_hat_declare
}

# sandbox_hat_declare / sandbox_hat_clear — the session's hat file in the sandbox, at the path the
# sandbox's own scripts/lib/hat-file.sh declares. A path it cannot read is a fixture failure: every
# commit below would be refused for a reason that is not the subject's.
sandbox_hat_declare() {
  local rel; rel="$(_sandbox_hat_file)"
  [ -n "$rel" ] || _fixture_die "sandbox_hat_declare: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL on its own line."
  mkdir -p "$SB_WORK/$(dirname "$rel")"
  printf 'Dev sandbox\n' > "$SB_WORK/$rel"
}
sandbox_hat_clear() {
  local rel; rel="$(_sandbox_hat_file)"
  [ -n "$rel" ] || _fixture_die "sandbox_hat_clear: scripts/lib/hat-file.sh declares no KIT_HAT_FILE_REL on its own line."
  rm -f "$SB_WORK/$rel"
}

# _sandbox_hat_file — the hat file's path (relative to the sandbox root) as the sandbox's own
# scripts/lib/hat-file.sh declares it, or empty if that line cannot be read.
_sandbox_hat_file() {
  sed -n 's/^KIT_HAT_FILE_REL="\(.*\)"$/\1/p' "$SB_WORK/scripts/lib/hat-file.sh" 2>/dev/null
}

# =============================================================================
# FIXTURE MUTATION, AND THE ONE RULE ALL OF IT OBEYS
#
# EVERY MUTATION ASSERTS. A `perl -i -pe` whose anchor does not match EXITS 0 AND LEAVES THE
# FILE UNCHANGED, so a moved anchor silently yields a sandbox that was never set up, and the
# case built on it reports PASS. A mutation that cannot find its anchor is therefore FATAL
# to the run (_fixture_die), not a case failure: `cf` is for the subject misbehaving.
#
#   • A mutation that ADDS or CHANGES content asserts THE CONTENT ARRIVED
#     (_declare_sandbox_gate, rel_insert, rel_set).
#   • The NEUTRALIZER asserts ITS ANCHOR WAS FOUND and ITS POSTCONDITION HOLDS, never "the
#     file changed": on the kit's own tree the config arrays already ship empty and nothing
#     should change.
#
# ASK OF EVERY CASE AND GUARD: where does each operand come from, and is it the same tree,
# the same moment and the same authority as the others?

# _scratch_register <dir> — a case that can reach _fixture_die after making a temp directory names it here.
# The abort skips the case's own cleanup; run.sh's EXIT trap calls _scratch_remove, which takes what was named.
_SCRATCH_DIRS=()
_scratch_register() { [ -z "${1:-}" ] || _SCRATCH_DIRS[${#_SCRATCH_DIRS[@]}]="$1"; }
_scratch_remove() {
  local d
  for d in ${_SCRATCH_DIRS[@]+"${_SCRATCH_DIRS[@]}"}; do rm -rf -- "$d"; done
  _SCRATCH_DIRS=()
}

# A fixture that did not take aborts the run. Loudly, naming what it could not do.
_fixture_die() {
  {
    echo
    echo "════════ FIXTURE FAILURE — the sandbox was not set up ════════"
    echo "  $1"
    echo
    echo "  This is NOT a case failure. Every case after this point would assert a"
    echo "  premise that does not exist, and would report PASS while doing it."
    echo "  Aborting rather than printing a green about the wrong subject."
  } >&2
  exit 1
}

# Declare ONE gate record in the sandbox's copy of verify.sh. Self-asserting, and
# the single place the GATES anchor is written — _declare_sandbox_gate and every case
# that needs a bespoke gate go through here rather than repeating the perl.
# <record> is the bare `name|class|command…` text; the quoting and indent are added.
_declare_gate() {
  local rec_body="$1" v="$SB_WORK/scripts/verify.sh" rec
  rec="  \"$rec_body\""
  grep -qE '^GATES=\($' "$v" \
    || _fixture_die "_declare_gate: no '^GATES=(' line in the sandbox's verify.sh — the anchor moved, so gate '$rec_body' was NOT declared and anything downstream would run against an empty, REFUSING gate runner."
  # BEGIN{shift}, not $ENV{}: one convention across every parameterised mutator, and the
  # record stays out of a child's environment.
  perl -i -pe 'BEGIN{$r=shift} $_ .= "  \"$r\"\n" if /^GATES=\($/' "$rec_body" "$v"
  grep -qxF "$rec" "$v" \
    || _fixture_die "_declare_gate: '$rec_body' is not in verify.sh after the insert."
}

# Insert one always-green `select` gate into the sandbox's copy of verify.sh.
_declare_sandbox_gate() {
  _declare_gate 'sandbox gate|select|/bin/echo sandbox-gate-green'
}

# =============================================================================
# THE NEUTRALIZER. Reset every CONFIG-BLOCK seam the sandbox inherited from this
# repository back to the kit's shipped state, so a case measures the FRAME.
#
# RESET VALUES, NEVER DELETE LINES: kit-init.sh reads the current ISSUE_PREFIX and
# PROJECT_NAME defaults out of config.sh and hard-exits without them. The one deletion is
# kit-init's appended stamp receipt, one of its ALREADY-LIVED signals, which would make
# every kit-init case refuse before reaching its subject.

# The stamp receipt kit-init appends to config.sh. DERIVED from kit-init.sh rather
# than re-typed, per this harness's own contract for every other seam it reads.
KIT_STAMP_MARK="$(sed -n "s/^STAMP_MARK='\(.*\)'/\1/p" "$REAL_SCRIPTS/kit-init.sh" 2>/dev/null | head -1)"
[ -n "$KIT_STAMP_MARK" ] || KIT_STAMP_MARK='# Stamped by scripts/kit-init.sh'

# The prefix placeholder the shipped templates and role docs carry (`<PREFIX>-NNN`), and the
# classification marker's key, which only LOOKS like the prefix. Both derived from
# kit-init.sh like KIT_STAMP_MARK; the fallbacks serve a tree with no kit-init.sh, where the
# kit-init family SKIPs anyway.
KIT_PREFIX_PLACEHOLDER="$(sed -n "s/^PREFIX_PLACEHOLDER='\(.*\)'/\1/p" "$REAL_SCRIPTS/kit-init.sh" 2>/dev/null | head -1)"
[ -n "$KIT_PREFIX_PLACEHOLDER" ] || KIT_PREFIX_PLACEHOLDER='<PREFIX>'
# kit-init.sh holds every marker key (not just this one) in its one MARKER_KEYS list,
# space-separated; this reads that list and takes the first word, which is KIT-CLASS:'s own —
# the one this fixture library's helpers (below) are written against.
KIT_CLASS_MARKER_KEY="$(sed -n "s/^MARKER_KEYS='\([^ ']*\).*/\1/p" "$REAL_SCRIPTS/kit-init.sh" 2>/dev/null | head -1)"
[ -n "$KIT_CLASS_MARKER_KEY" ] || KIT_CLASS_MARKER_KEY='KIT-CLASS:'

# This tree's CURRENT issue prefix, read with kit-init.sh's own anchored sed — the
# same expression, so a change to the config line's shape breaks both together
# rather than leaving this one quietly matching nothing. On the shipped frame this
# reads the neutral prefix; in an adopted project it reads what kit-init stamped,
# and THAT is the token the sandbox's copied templates and role docs carry.
KIT_TREE_PREFIX="$(sed -n 's/^ISSUE_PREFIX="\${ISSUE_PREFIX:-\([^}]*\)}"/\1/p' "$REAL_SCRIPTS/config.sh" 2>/dev/null | head -1)"
# Empty here is NOT a benign miss. The `[ -n "$KIT_TREE_PREFIX" ]` branch downstream simply
# SKIPS when this is empty, so a shape change would silently switch off a whole neutralizer
# rather than reporting one — the exact class this seam's contract exists to prevent.
if [ -z "$KIT_TREE_PREFIX" ]; then
  echo "FIXTURE: the ISSUE_PREFIX declaration in scripts/config.sh did not parse." >&2
  echo "         Its shape is contracted (process/contracts/config-seam.md § 2)." >&2
  echo "         Refusing to continue: the tree-prefix neutralizer would silently do nothing." >&2
  exit 1
fi

# _neu_scalar <file> <VAR> <exact replacement line>
_neu_scalar() {
  local f="$1" var="$2" line="$3"
  [ -f "$f" ] || _fixture_die "_neu_scalar: $f does not exist in the sandbox."
  grep -qE "^${var}=" "$f" \
    || _fixture_die "_neu_scalar: no '^${var}=' line in ${f##*/} — the key was renamed or moved out of the config block, so it was NOT neutralized and the case would assert this repository's value."
  perl -i -pe 'BEGIN{$v=shift; $r=shift} s/^\Q$v\E=.*$/$r/' "$var" "$line" "$f"
  grep -qxF "$line" "$f" \
    || _fixture_die "_neu_scalar: ${var} in ${f##*/} does not read '${line}' after the reset."
}

# _neu_array_records <file> <ARRAY> → count of non-comment, non-blank lines inside
# the array's ( … ) fence. This is the neutralizer's postcondition instrument, so
# it is deliberately separate and readable.
_neu_array_records() {
  awk -v a="$2" '
    $0 == a "=(" { inb = 1; next }
    inb && /^\)/ { inb = 0 }
    inb && !/^[[:space:]]*#/ && NF { n++ }
    END { print n + 0 }
  ' "$1"
}

# THE ADOPTION SIGNAL, ONE AUTHORING SITE, shared by case_ship_state and
# case_scaffolding_fixture_matches_the_tree arm (e) so the two cannot disagree about one
# tree. Returns the signal that fired, so a case that declines to measure can say why
# (process/doctrine/instruments.md § A.4).
_tree_has_lived() {   # -> the signal that fired, or empty for a tree that has not been adopted
  local rv="$REAL_SCRIPTS/verify.sh" rc_cfg="$REAL_SCRIPTS/config.sh" n
  if [ -f "$rc_cfg" ] && grep -q "^$KIT_STAMP_MARK" "$rc_cfg" 2>/dev/null; then
    printf '%s' "scripts/config.sh carries kit-init's stamp receipt — this tree has been adopted"
    return 0
  fi
  if [ -f "$rv" ]; then
    n="$(_neu_array_records "$rv" GATES)"
    if [ "$n" -ne 0 ]; then
      printf '%s' "scripts/verify.sh declares $n gate(s) — this project has filled its own table"
      return 0
    fi
  fi
  return 0
}

# _manifest_row_is_optional <manifest> <path> — does the manifest name <path> with the disposition
# DELETE-IF-UNUSED (its fourth column)? A row with no fourth column is not.
_manifest_row_is_optional() {
  awk -F'  ' -v p="$2" '!/^#/ && NF >= 4 && $2 == p && $4 == "DELETE-IF-UNUSED" { f = 1 } END { exit !f }' "$1"
}

# _manifest_names_row <manifest> <path> — does the manifest hold a row for <path>, whatever its disposition?
_manifest_names_row() {
  awk -F'  ' -v p="$2" '!/^#/ && $2 == p { f = 1 } END { exit !f }' "$1"
}

# _member_removed_in <root> <path from the tree root> — is <path> absent from <root> because an
# optional member was removed? Yes when the manifest names <path> itself as DELETE-IF-UNUSED; when a
# directory above it is gone and that directory's README.md is one (a directory is removed whole, and
# only its README.md carries the declaration); or when a directory above it is gone and the manifest
# names a module.manifest row inside it, which is an add-on's directory (process/MODULES.md lets a
# project delete one and keep its row). The manifest is the record that survives the removal:
# the declaration in the file's own header goes with the file. Lifted out so a FABRICATED root can
# control it.
_member_removed_in() {
  local man="$1/process/KIT-MANIFEST" d="$2"
  [ ! -e "$1/$2" ] && [ -f "$man" ] || return 1
  _manifest_row_is_optional "$man" "$2" && return 0
  # Two options no row marks, both in process/EXTRACTION.md's DELETE-IF-UNUSED row: the pack of a module the catalogue lists, and what serves the Refactorer alone.
  case "$2" in
    packs/*.kitpack) d="${2#packs/}"; _manifest_names_row "$man" "$2" && grep -F "| \`${d%.kitpack}\` |" "$1/process/MODULES.md" >/dev/null 2>&1; return ;;
    .claude/skills/refactor-audit/*|.claude/skills/refactor-planning/*|.claude/skills/safety-net-check/*|.claude/skills/migration-planning/*|dev/refactor/*)
      [ ! -e "$1/.claude/roles/refactorer.md" ] && _manifest_row_is_optional "$man" .claude/roles/refactorer.md && [ ! -e "$1/${2%/*}" ] && return 0 ;;
  esac
  while [ "${d%/*}" != "$d" ]; do
    d="${d%/*}"
    [ -e "$1/$d" ] && return 1
    _manifest_row_is_optional "$man" "$d/README.md" && return 0
    _manifest_names_row "$man" "$d/module.manifest" && return 0
  done
  return 1
}

# _removed_addon_core_names <root> — the names in <root>'s scripts/test/run.sh CORE_CASES list that are an add-on's, one per
# line, when the manifest names at least one add-on (a module.manifest row) whose directory is gone from <root>; nothing
# otherwise. The core list names add-on cases too, and the harness leaves out and names one the tree does not define
# (run.sh says so beside the list), so a census of what prose cites must not read that name as a dangling pointer. A name
# the harness's own lists hold (run.sh's CASES array, scripts/test/CASE-LIST) is a core case and is never printed: the
# manifest holds no case names, and those two lists are what tells a core case from an add-on's.
# The caller decides whether the tree has been adopted; this reads only <root>.
_removed_addon_core_names() {
  local root="$1" man="$1/process/KIT-MANIFEST" rel gone=""
  [ -f "$man" ] && [ -f "$root/scripts/test/run.sh" ] || return 0
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    [ -e "$root/${rel%/*}" ] || gone=1
  done <<RAC_EOF
$(awk -F'  ' '!/^#/ && $2 ~ /\/module\.manifest$/ { print $2 }' "$man")
RAC_EOF
  [ -n "$gone" ] || return 0
  awk -v cl="$root/scripts/test/CASE-LIST" '
    BEGIN { while ((getline l < cl) > 0) if (l !~ /^#/ && l ~ /[^[:space:]]/) { gsub(/[[:space:]]/, "", l); core[l] = 1 } }
    /^CASES=\(/ { c = 1; next } /^CORE_CASES=\(/ { f = 1; next } (c || f) && /^\)/ { c = 0; f = 0; next }
    c || f { n = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", n); if (n == "") next; if (c) core[n] = 1; else list[++k] = n }
    END { for (i = 1; i <= k; i++) if (!(list[i] in core)) print list[i] }' "$root/scripts/test/run.sh"
}

# _shipped_paths <root> — every path the shipped tree holds, one per line: process/KIT-MANIFEST's rows, and each file a
# listed pack holds that is on disk (a pack's members are no rows, so a census over the rows alone shrinks by every file a
# pack holds once it is unpacked). A member the pack still holds alone is not on disk and is not printed.
_shipped_paths() {
  local root="$1" kp="$1/scripts/lib/kitpack.sh" dir ext pk m
  grep -v '^#' "$root/process/KIT-MANIFEST" | awk '{print $2}'
  [ -f "$kp" ] || return 0
  read -r dir ext <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 0
  for pk in "$root/$dir"/*."$ext"; do
    [ -f "$pk" ] || continue
    while IFS= read -r m; do
      [ -n "$m" ] && [ -f "$root/$m" ] && printf '%s\n' "$m"
    done <<SHIPPED_PACK_EOF
$(sh "$kp" ls "$pk" 2>/dev/null </dev/null | sed 's/^[0-7]* //')
SHIPPED_PACK_EOF
  done
  return 0
}

# THE KIT'S TEXT AND THE PROJECT'S. A case that polices the words the kit ships (a name spelled once, a program on the floor, no
# batch runner named) reads the kit's files, never the project's: an owner may write any word in a README, a register or a script
# of their own. On a tree not adopted every shipped path is the kit's. On one past day one a file is the kit's while its bytes are
# what process/KIT-MANIFEST, or the pack that holds it, records. Without a sha256 tool nothing tells the two apart, so all are read.
# case_manifest_walking_checks_see_pack_members holds the reader on a fabricated root.
#
# _project_text_in <root> — the shipped paths of <root> on disk with other bytes than the kit gave them, one per line.
_project_text_in() {
  local root="$1" kp="$1/scripts/lib/kitpack.sh" dir ext pk t m sums=""
  if command -v shasum >/dev/null 2>&1; then sums="shasum -a 256 -c -"
  elif command -v sha256sum >/dev/null 2>&1; then sums="sha256sum -c -"; else return 0; fi
  awk '!/^#/ && NF >= 2 { print $1 "  " $2 }' "$root/process/KIT-MANIFEST" | ( cd "$root" && LC_ALL=C $sums 2>/dev/null ) | sed -n 's/: FAILED$//p'
  [ -f "$kp" ] || return 0
  read -r dir ext <<< "$( . "$kp" >/dev/null 2>&1; printf '%s %s' "${KIT_PACK_DIR:-}" "${KIT_PACK_EXT:-}" )"
  [ -n "$dir" ] && [ -n "$ext" ] || return 0
  t="$(_tmp_make d kit-text)" || return 0
  for pk in "$root/$dir"/*."$ext"; do
    [ -f "$pk" ] && mkdir "$t/m" && sh "$kp" unpack "$pk" "$t/m" >/dev/null 2>&1 </dev/null || { rm -rf "$t/m"; continue; }
    ( cd "$t/m" && find . -type f ) | while IFS= read -r m; do
      m="${m#./}"; [ ! -f "$root/$m" ] || cmp -s "$t/m/$m" "$root/$m" || printf '%s\n' "$m"
    done
    rm -rf "$t/m"
  done
  rm -rf "$t"
}
# _kit_text_paths — the shipped paths whose text is the kit's in this tree, one per line.
_kit_text_paths() {
  if [ -z "$(_tree_has_lived)" ]; then _shipped_paths "$REAL_REPO_ROOT"; return; fi
  awk 'NR == FNR { p[$0] = 1; next } !($0 in p)' <(_project_text_in "$REAL_REPO_ROOT"; echo) <(_shipped_paths "$REAL_REPO_ROOT")
}
# _only_kit_text — a filter for a census that walks this tree: the paths on standard input, absolute or from the root, less those
# whose text is the project's: a file of its own and a kit file it wrote in. On a tree not adopted every path passes.
_only_kit_text() {
  if [ -z "$(_tree_has_lived)" ]; then cat; return; fi
  R="$REAL_REPO_ROOT/" awk 'NR == FNR { k[$0] = 1; next } { p = $0; if (index(p, ENVIRON["R"]) == 1) p = substr(p, length(ENVIRON["R"]) + 1); if (p in k) print }' <(_kit_text_paths; echo) -
}

# _setup_kit_half <root> — <root>/setup.sh as the self-test reads and runs it, on standard output. A copy the manifest records is
# all the kit's and comes whole. In any other, what stands between the FILL markers is the project's: it comes out as blank
# lines (line numbers hold), with the GATE the closing report prints set. Status 1 without one pair of markers.
_setup_kit_half() {
  local h; h="$(_ku_sha "$1/setup.sh")"
  if [ -n "$h" ] && grep -qF "$h  setup.sh  " "$1/process/KIT-MANIFEST"; then cat "$1/setup.sh"; return 0; fi
  awk '
    /^#.*FILL: END/   { e++; skip = 0 }
    skip              { print ""; next }
    /^#.*FILL: BEGIN/ { b++; skip = 1; print "GATE=\"not run by the self-test\"   " $0; next }
    { print }
    END { exit !(b == 1 && e == 1 && !skip) }' "$1/setup.sh"
}

# _member_removed <path from the tree root> — is this OPTIONAL member (a DELETE-IF-UNUSED member the
# shipped manifest names) absent from a tree that has been adopted? Only then may a case skip what
# it would do with the member; on a tree that has not been adopted its absence is a defect and the
# case must fail on it.
_member_removed() {
  [ -n "$(_tree_has_lived)" ] && _member_removed_in "$REAL_REPO_ROOT" "$1"
}

# _skp_absent <case finish line> <why, naming the file> <kit-root-relative path> — the outcome of a case whose subject is not in
# this tree: N/A where the project removed it as the kit invites, SKIP otherwise.
_skp_absent() {
  if _member_removed "$3"; then skp_lived "$1" "$2"; else skp "$1" "$2"; fi
}

# _delete_if_unused_members_all_removed [<path prefix>…] — true when process/KIT-MANIFEST names at
# least one DELETE-IF-UNUSED member (under any of the prefixes, when given) and this tree, which has
# lived, holds none of them. That is the only state in which "no file declares the marker" is
# expected rather than a moved marker.
_delete_if_unused_members_all_removed() {
  local rel n=0 p ok
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    ok=1
    if [ "$#" -gt 0 ]; then
      ok=""
      for p in "$@"; do case "$rel" in "$p"*) ok=1 ;; esac; done
    fi
    [ -n "$ok" ] || continue
    n=$((n+1))
    _member_removed "$rel" || return 1
  done <<DIU_ALL_EOF
$(awk -F'  ' '!/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED" { print $2 }' "$REAL_REPO_ROOT/process/KIT-MANIFEST" 2>/dev/null)
DIU_ALL_EOF
  [ "$n" -gt 0 ]
}

# _first_delete_if_unused_member — the first path the manifest names as DELETE-IF-UNUSED, for a
# skip reason that must name the file whose shipped shape is gone.
_first_delete_if_unused_member() {
  awk -F'  ' '!/^#/ && NF >= 4 && $4 == "DELETE-IF-UNUSED" { print $2; exit }' "$REAL_REPO_ROOT/process/KIT-MANIFEST" 2>/dev/null
}

# Does <root>'s <doc> declare the kit class on line 1? The discriminator arm (a) narrows itself
# by, lifted out so it can be run against a FABRICATED root in the control below — the real
# root documents are never mutated, because this harness must not write outside its sandbox.
_root_doc_is_shipped_copy() {   # <root> <doc>
  local l1
  [ -f "$1/$2" ] || return 1
  l1="$(sed -n '1p' "$1/$2")"
  case "$l1" in
    *"$KIT_CLASS_MARKER_KEY KIT"*) return 0 ;;
    *) return 1 ;;
  esac
}

# _neu_array <file> <ARRAY> — empty a config array's RECORDS, keeping its
# `NAME=(` / `)` fence and every explanatory comment inside it. The fence must
# survive: _declare_sandbox_gate, rel_insert and kit-init's --gate-command fill
# all anchor on `^NAME=($`, and the comments are the config block's documentation.
_neu_array() {
  local f="$1" name="$2" before after
  [ -f "$f" ] || _fixture_die "_neu_array: $f does not exist in the sandbox."
  grep -qE "^${name}=\($" "$f" \
    || _fixture_die "_neu_array: no '^${name}=(' line in ${f##*/} — the array was renamed or reshaped, so emptying it did NOTHING and every case downstream would run against this repository's declared ${name}."
  before="$(_neu_array_records "$f" "$name")"
  perl -i -ne 'BEGIN{$a=shift}
    if (/^\Q$a\E=\($/) { $in = 1; print; next }
    if ($in && /^\)/)  { $in = 0; print; next }
    next if ($in && !/^\s*#/ && /\S/);
    print' "$name" "$f"
  after="$(_neu_array_records "$f" "$name")"
  [ "$after" -eq 0 ] \
    || _fixture_die "_neu_array: ${name} in ${f##*/} still holds ${after} record(s) after neutralizing (it held ${before} before)."
  grep -qE "^${name}=\($" "$f" \
    || _fixture_die "_neu_array: emptying ${name} in ${f##*/} destroyed its own '${name}=(' fence."
}

# _array_set_body <file> <ARRAY> <line>...
#
# Replace a declared array's ENTIRE body — from `NAME=(` to the matching `)`, whatever it
# currently holds: empty, a real entry, or a `# DECLARED EMPTY —` comment — with exactly the
# given lines. STATE-INDEPENDENT ON PURPOSE (card: self-test cases assume a pristine tree): a
# plant anchored on the array being LITERALLY EMPTY (`s/NAME=\(\n\)/…/`) silently does nothing
# once a tree past day one leaves a comment inside the parens, and the "plant took" assertion
# that follows it must then be read against the PARSED array (never a bare string the shipped
# comments above the array also contain — grepping for `"tests/*"` or `"src/*"` passes on the
# shipped EXAMPLE line regardless of whether the plant landed).
#
# One caller, not one perl expression per case: a moved anchor is caught here once.
_array_set_body() {
  local f="$1" name="$2"; shift 2
  [ -f "$f" ] || _fixture_die "_array_set_body: $f does not exist in the sandbox."
  grep -qE "^${name}=\($" "$f" \
    || _fixture_die "_array_set_body: no '^${name}=(' line in ${f##*/} — the array was renamed or reshaped, so nothing was planted and every assertion downstream would be about the unplanted array."
  local body="" line
  for line in "$@"; do body="${body}${line}"$'\n'; done
  BODY="$body" perl -i -0pe 'BEGIN{$a=shift} s/^\Q$a\E=\(\n.*?^\)/$a."=(\n".$ENV{BODY}.")"/mse' "$name" "$f"
  local got want
  got="$(awk -v a="$name" '
    $0 == a "=(" { inb = 1; next }
    inb && /^\)/ { inb = 0; next }
    inb { print }
  ' "$f")"
  want="${body%$'\n'}"
  [ "$got" = "$want" ] \
    || _fixture_die "_array_set_body: ${name} in ${f##*/} does not hold exactly the planted body after the replace — got: $(printf '%s' "$got" | tr '\n' '|')"
}

# =============================================================================
# THE SECOND NEUTRALIZER — the .claude/ tree the kit-init cases copy in.
#
# Separate from _kit_neutral_config because .claude/ does not exist yet when make_sandbox
# runs. EVERY SITE THAT COPIES THE REAL .claude/ TREE INTO A SANDBOX CALLS THIS, immediately
# after the copy.
#
# kit-init stamps the issue prefix into .claude/templates/ and scripts/config.sh together,
# and _kit_neutral_config resets only config.sh. Without this, an adopted project's sandbox
# holds templates saying `XYZ-NNN` beside a config saying `KIT`, kit-init substitutes
# nothing, and case_kit_init_happy reds.
#
# WHAT IT RESTORES: only the prefix in its ID SHAPE (`<PREFIX>-`), the one stamp whose reverse
# is decidable. NOT a bare prefix token in prose, `<trunk>` or `<project name>`: each was
# stamped blanket, and reversing it would rewrite ordinary words. No kit-init assertion reads
# them; one that grows such an assertion needs its own invertible reverse, not a wider sed.
# =============================================================================
_kit_neutral_claude() {
  local root="$SB_WORK/.claude" f tpl mk_before mk_after
  # A scratch token, not a shared vocabulary: it only has to be absent from the
  # corpus for the length of one sed, so it is spelled here rather than derived.
  local sentinel='@@KITTESTCLASSKEY@@'
  [ -d "$root" ] || return 0

  # Reverse kit-init's prefix stamp, and ONLY on a tree that carries one: on the shipped
  # frame KIT_TREE_PREFIX is the neutral prefix and nothing should change. A project that
  # stamped the shipped prefix leaves `KIT-NNN`, which kit-init's OLD_PREFIX branch handles.
  if [ -n "$KIT_TREE_PREFIX" ] && [ "$KIT_TREE_PREFIX" != "$KIT_NEUTRAL_PREFIX" ]; then
    mk_before="$(grep -roF "$KIT_CLASS_MARKER_KEY" "$root" 2>/dev/null | wc -l | tr -d ' ')"
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      # kit-init.sh's protect/restore idiom run backwards, in one sed per file: hide the
      # marker key, restore the prefix, put the key back. `KIT-CLASS:` matches a bare `KIT-`
      # rewrite, and a split protect/restore could leave the sentinel behind on failure.
      sed -i.bak -E -e "s|${KIT_CLASS_MARKER_KEY}|${sentinel}|g" \
                    -e "s|${KIT_TREE_PREFIX}-|${KIT_PREFIX_PLACEHOLDER}-|g" \
                    -e "s|${sentinel}|${KIT_CLASS_MARKER_KEY}|g" "$f"
      rm -f "$f.bak"
    done < <(find "$root" -type f -name '*.md' | sort)
    mk_after="$(grep -roF "$KIT_CLASS_MARKER_KEY" "$root" 2>/dev/null | wc -l | tr -d ' ')"
    # BOTH DIRECTIONS. The restoration must happen AND must not be paid for out of
    # the classification markers; asserting only the first would let the sed that
    # defaces every marker report success.
    [ "$mk_before" = "$mk_after" ] \
      || _fixture_die "_kit_neutral_claude: restoring the prefix placeholder changed the number of '$KIT_CLASS_MARKER_KEY' markers under the sandbox's .claude/ (${mk_before} → ${mk_after}) — the marker's KEY was collateral damage, which is precisely what kit-init.sh's sentinel exists to prevent."
    grep -rqF "$sentinel" "$root" 2>/dev/null \
      && _fixture_die "_kit_neutral_claude: the protect/restore sentinel '$sentinel' survived in the sandbox's .claude/ tree — the restore expression did not run."
  fi

  # THE POSTCONDITION, asserted whether or not anything was restored: the fixture reached
  # ship state on the shipped frame and on an adopted one alike.
  tpl="$root/templates/ISSUE.template.md"
  if [ -f "$tpl" ]; then
    grep -qF "$KIT_PREFIX_PLACEHOLDER" "$tpl" \
      || _fixture_die "_kit_neutral_claude: the sandbox's .claude/templates/ISSUE.template.md does not carry the shipped prefix placeholder '$KIT_PREFIX_PLACEHOLDER' after neutralizing (this tree's ISSUE_PREFIX reads '${KIT_TREE_PREFIX:-<unreadable>}'). The fixture did NOT reach ship state: kit-init inside the sandbox would find nothing to substitute, and every case asserting the stamped id would redden as though kit-init were broken."
  fi
}

# _neu_roles — reset the sandbox's ROLE SET to the kit's shipped alternation, across the
# same seams kit-init stamps and by the same substitution run backwards. The seam list is
# DERIVED, as kit-init derives it.
#
# The sandbox must own its role vocabulary: every --role argument and role-tagged subject in
# the harness is a literal judged against the sandbox's set, and a derived literal cannot
# work, because the hand-off cases need two distinct roles and an adopter's set may have one.
_neu_roles() {
  local cm="$SB_WORK/scripts/githooks/commit-msg" cur f
  [ -f "$cm" ] || return 0
  # FALLBACK POLICY HERE: _fixture_die. See lib/role-set.sh for the canonical read; the
  # EXPRESSION is shared by declaration, the POLICY is each caller's and they differ.
  cur="$(sed -n "s/^ROLE_PREFIXES='\(.*\)'/\1/p" "$cm" | head -1)"
  [ -n "$cur" ] \
    || _fixture_die "_neu_roles: no ROLE_PREFIXES line in the sandbox's commit-msg — the seam was renamed or moved, so the role vocabulary was NOT neutralized and every --role literal in this harness would be judged against whatever the adopter declared."
  local seams=""
  if [ "$cur" != "$KIT_NEUTRAL_ROLE_PREFIXES" ]; then
    # NON-RECURSIVE, for kit-init's reason: a recursive sweep would also rewrite the
    # harness's own assertions. QUOTED, unlike kit-init's: an adopted set may be a substring
    # of the shipped one ('PM|Dev|QA'), and every seam holds it as '<set>'.
    seams="$( { grep -lF -- "'$cur'" "$SB_WORK"/scripts/*.sh "$SB_WORK"/scripts/githooks/* 2>/dev/null || true; } )"
    [ -n "$seams" ] \
      || _fixture_die "_neu_roles: the sandbox's commit-msg declares '$cur' but NO file under scripts/ carries it — the derivation found nothing to reset, so the role vocabulary is not neutralized and every --role literal in this harness would be judged against whatever the adopter declared."
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      # The '@' delimiter is kit-init's, for kit-init's reason: the value is a
      # '|'-separated ERE alternation and would cut an s|…|…| in half with its own data.
      NEU_CUR="$cur" NEU_NEW="$KIT_NEUTRAL_ROLE_PREFIXES" \
        perl -i -pe 's@\x27\Q$ENV{NEU_CUR}\E\x27@\x27$ENV{NEU_NEW}\x27@g' "$f"
    done <<NEU_SEAM_EOF
$seams
NEU_SEAM_EOF
  fi
  # POSTCONDITION, asserted whether or not anything was rewritten — the anchor-and-property
  # shape, not "something changed": on the kit's own tree the set already IS the shipped
  # one and the correct behaviour is to change nothing.
  grep -qF "ROLE_PREFIXES='$KIT_NEUTRAL_ROLE_PREFIXES'" "$cm" \
    || _fixture_die "_neu_roles: the sandbox's commit-msg does not carry the shipped role set after the reset (it reads '$cur')."
  # AND EVERY OTHER SEAM, not just the one the set is read from: a --role whitelist elsewhere
  # could still enforce the adopter's set.
  if [ -n "$seams" ]; then
    local still
    still="$( { grep -lF -- "'$cur'" "$SB_WORK"/scripts/*.sh "$SB_WORK"/scripts/githooks/* 2>/dev/null || true; } )"
    [ -z "$still" ] \
      || _fixture_die "_neu_roles: $(printf '%s' "$still" | tr '\n' ' ')still carr(y|ies) the adopter's role set '$cur' after the reset — the neutralization reached some seams and not others, and the cases judging --role literals against the shipped set would redden as though the tools were broken."
  fi
  # ── AND A SECOND DERIVATION THAT SHARES NO MATCHER WITH THE REWRITE. The check above uses
  #    the same `grep -lF` that chose what to rewrite, so it cannot see a copy of the set in
  #    another shape, such as a space-padded alternation. This one is shape-insensitive and
  #    keyed on the property: any alternation of capitalized words that shares a member with
  #    the shipped set and is not the shipped set. The rewrite stays literal on purpose:
  #    narrow to CHANGE, wide to CHECK.
  local shaped
  shaped="$(
    { grep -rnoE '[A-Z][A-Za-z]+([[:space:]]*\|[[:space:]]*[A-Z][A-Za-z]+){1,}' \
           "$SB_WORK"/scripts/*.sh "$SB_WORK"/scripts/githooks/* 2>/dev/null || true; } | _less_own_scripts \
    | awk -v ok="$KIT_NEUTRAL_ROLE_PREFIXES" '
        BEGIN { n = split(ok, M, "|"); for (i = 1; i <= n; i++) mem[M[i]] = 1 }
        { a = $0; sub(/^[^:]*:[^:]*:/, "", a)
          gsub(/[[:space:]]*\|[[:space:]]*/, "|", a)
          if (a == ok) next
          k = split(a, T, "|")
          for (i = 1; i <= k; i++) if (T[i] in mem) { print; next } }' \
    | sort -u )"
  [ -z "$shaped" ] \
    || _fixture_die "_neu_roles: a role-set alternation survives the reset in a shape the literal matcher cannot see, so the rewrite missed it AND the check above passed: $(printf '%s' "$shaped" | sed "s@$SB_WORK/@@g" | tr '\n' ' ' | cut -c1-300) — the cases judging --role literals against the shipped set would redden as though the tools were broken."
}

_kit_neutral_config() {
  local c="$SB_WORK/scripts/config.sh"
  local v="$SB_WORK/scripts/verify.sh"
  local r="$SB_WORK/scripts/release.sh"

  # ── config.sh: the three values kit-init.sh stamps on day one. The exact line
  #    SHAPE matters, not just the value — kit-init parses these with anchored
  #    seds (`^ISSUE_PREFIX="\${ISSUE_PREFIX:-\([^}]*\)}"`), so the
  #    `${VAR:-default}` form has to survive verbatim.
  _neu_scalar "$c" ISSUE_PREFIX "ISSUE_PREFIX=\"\${ISSUE_PREFIX:-${KIT_NEUTRAL_PREFIX}}\""
  _neu_scalar "$c" PRD_PREFIX   "PRD_PREFIX=\"\${PRD_PREFIX:-${KIT_NEUTRAL_PRD_PREFIX}}\""
  _neu_scalar "$c" PROJECT_NAME "PROJECT_NAME=\"\${PROJECT_NAME:-${KIT_NEUTRAL_PROJECT_NAME}}\""
  # CODE_GLOBS: this repository's own declared code paths must never leak into a sandbox —
  # every case that wants one declares it itself (case_pre_commit_allows_code_on_a_branch).
  _neu_array "$c" CODE_GLOBS
  # TEST_GLOBS: same convention — every case that wants one declares it itself
  # (ablation.sh's _declare_test_globs).
  _neu_array "$c" TEST_GLOBS

  # kit-init's appended stamp receipt: remove it, or every kit-init case meets the
  # ALREADY-LIVED refusal on a sandbox that has not lived. No assertion that a line
  # was removed — an unstamped config.sh (this repository's) has none to remove, and
  # that is the healthy state. The POSTCONDITION is what is asserted: absent.
  perl -i -ne 'BEGIN{$m=shift} print unless /^\Q$m\E/' "$KIT_STAMP_MARK" "$c"
  grep -q "^$KIT_STAMP_MARK" "$c" \
    && _fixture_die "_kit_neutral_config: config.sh still carries kit-init's stamp receipt ('$KIT_STAMP_MARK') — every kit-init case would hit the already-lived refusal."

  # ── the role set, across the seams that carry it (derived, as kit-init derives them).
  _neu_roles

  # ── verify.sh: the gate table and the guard floor.
  _neu_array "$v" GATES
  _neu_array "$v" GUARD_SET
  # GUARD_ENUM is a SCALAR, so _neu_array cannot see it — and without this reset a
  # stamped adopter's enumerator command would be carried into every sandbox and every
  # reconciliation case would run against their tree instead of the frame.
  _neu_scalar "$v" GUARD_ENUM 'GUARD_ENUM=""'

  # ── release.sh: four declared arrays and the publish/version scalars. Optional —
  #    release.sh is a capability this harness probes for (has_release), so a kit
  #    without it neutralizes what is there and says nothing about what is not.
  if [ -f "$r" ]; then
    _neu_array "$r" VERSION_FILES
    _neu_array "$r" PREFLIGHT_GATES
    _neu_array "$r" RELEASE_DOCS
    _neu_array "$r" DIST_DOCS
    _neu_scalar "$r" RELEASE_PUBLISH     'RELEASE_PUBLISH=false'
    _neu_scalar "$r" VERSION_IN_TAG_ONLY 'VERSION_IN_TAG_ONLY=false'
    _neu_scalar "$r" DIST_ARTIFACT_GLOB  'DIST_ARTIFACT_GLOB=""'
    _neu_scalar "$r" BUILD_COMMAND       'BUILD_COMMAND="${RELEASE_BUILD_CMD:-}"'
    _neu_scalar "$r" DIST_BRANCH         'DIST_BRANCH="${RELEASE_DIST_BRANCH:-dist}"'
    # An adopter's SHIP_MANIFEST names files that exist only in their tree, so every release
    # case would refuse at gate (g).
    _neu_scalar "$r" SHIP_MANIFEST       'SHIP_MANIFEST=""'
  fi
}

# seed_scaffolding_tree [--no-project]
#
# THE DAY-ONE TREE, stated once. `--no-project` omits PROJECT.md, for a case that needs
# check-board's REPLACE finding without the FILL one. The sentinel is the harness's declared
# KIT_SCAFFOLD_MARK, never derived from check-board.sh's probe (the consumer): a fixture
# derived from the tool agrees with it by construction. It writes the WHOLE shipped line.
seed_scaffolding_tree() {
  local want_project=true _sf
  while [ $# -gt 0 ]; do
    case "$1" in
      --no-project) want_project=false; shift ;;
      *) _fixture_die "seed_scaffolding_tree: unknown argument '$1'" ;;
    esac
  done
  # BOTH HALVES, because arm (g1) needs both: the declaration puts the file in the REPLACE
  # population and the sentinel is the test applied to it (process/EXTRACTION.md § The
  # KIT-DISPOSITION: marker).
  for _sf in AGENTS.md README.md; do
    {
      printf '<!-- KIT-CLASS: KIT — synthetic scaffolding for the harness.\n'
      printf '     %s — the notice itself is the line below, in the body. -->\n' "$KIT_REPLACE_DISPOSITION"
      printf '%s\n# scaffolding\n' "$KIT_SCAFFOLD_MARK"
    } > "$SB_WORK/$_sf"
  done
  if [ "$want_project" = true ]; then
    # THE DECLARATION FIRST, then the blank: (g2) measures only a sheet that declares FILL.
    printf '<!-- %s — synthetic fill sheet. -->\n# PROJECT.md\n\nTrunk: <trunk>\n' \
      "$KIT_FILL_DISPOSITION" > "$SB_WORK/PROJECT.md"
  fi
}

# Publish the seeded board to the trunk + the remote. Call after seed_issue(s).
publish_sandbox() {
  git -C "$SB_WORK" add -A >/dev/null 2>&1
  sbcommit -m "[PM] seed sandbox board" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" remote add origin "$SB_ORIGIN" >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "$SB_TRUNK" >/dev/null 2>&1
  git -C "$SB_WORK" remote set-head origin "$SB_TRUNK" >/dev/null 2>&1
}

# trunk_cmds — the commands on stdin that fetch a trunk or settle its name (git fetch <remote> <refspec>, git remote set-branches --add, git remote set-head), as printed, one line for each run of
# them joined by &&. Such a command takes two words after its verb, so prose that goes on behind it is not read into it.
trunk_cmds() {
  local c='git (fetch|remote set-branches --add|remote set-head) [^ );,`]+ [^ );,`]+'
  grep -oE "$c( && $c)*" | sed 's/\.$//'
}

# probe_pick <find-args…> — the FIRST match, WITHOUT a pipe. `find … | head -1` breaks
# run.sh's PIPEFAIL RULE: the value is right and the status is find's SIGPIPE. Callers
# still owe the empty test: a find that fails returns empty and nonzero.
probe_pick() { local all; all="$(find "$@")" || return 1; printf '%s' "${all%%$'\n'*}"; }

# _control_did_not_run <what> — ONE spelling of the refusal that says a control was skipped,
# ending "so the green above is unproven". The noun phrase is the caller's.
_control_did_not_run() {
  cf "(control) could not $1 — the control did not run, so the green above is unproven"
}

# THE ONE FETCH THE THREE origin_* READERS SHARE, AND ITS FAILURE IS A FIXTURE FAILURE.
#
# A STALE remote-tracking ref AND a FAILED fetch together make a reader report a file absent
# from the trunk while the push that put it there landed — a false red about the subject. So
# an unexpected fetch failure dies (_fixture_die) instead of reading as a finding.
#
# A remote the case CHOSE to break is not unexpected: some cases point origin at a local path
# that does not exist, then read the trunk through the cached ref, which is correct. So a
# local URL whose path is absent skips the fetch; a URL that exists and still will not fetch
# dies. A relative URL resolves against the WORKTREE (`../origin.git` exists and is fetched).
origin_fetch_or_die() {
  local url path err
  url="$(git -C "$SB_WORK" remote get-url origin 2>/dev/null || true)"
  case "$url" in
    ''|http*|git@*|ssh:*|git:*) : ;;   # nothing local to stat — let the fetch itself answer
    *)
      path="${url#file://}"
      case "$path" in /*) : ;; *) path="$SB_WORK/$path" ;; esac
      [ -e "$path" ] || return 0       # deliberately unreachable: skip the fetch, read the cache
      ;;
  esac
  err="$(git -C "$SB_WORK" fetch origin "$SB_TRUNK" --quiet 2>&1)" && return 0
  _fixture_die "origin_fetch_or_die: origin resolves to '$path' and the fetch of $SB_TRUNK still failed, so every read of the trunk below would report ABSENT whether or not the content is there — a fixture failure reported as a finding about the subject. git said: $(printf '%s' "$err" | tr '\n' '|' | cut -c1-200)"
}

# On the remote's trunk: does path exist in the tree?
origin_has_path() {
  origin_fetch_or_die
  local paths  # ls-tree grows with the board; the reader below must DRAIN it (header: THE PIPEFAIL RULE)
  paths="$(git -C "$SB_WORK" -c core.quotePath=off ls-tree -r --name-only "origin/$SB_TRUNK" 2>/dev/null)"
  printf '%s\n' "$paths" | grep -xF "$1" >/dev/null
}
origin_file_contains() {  # <path> <pattern>
  origin_fetch_or_die
  local body  # the file may be a log that grows; the reader below must DRAIN it (header: THE PIPEFAIL RULE)
  body="$(git -C "$SB_WORK" show "origin/$SB_TRUNK:$1" 2>/dev/null)"
  printf '%s\n' "$body" | grep "$2" >/dev/null
}
origin_log_has_subject() {  # <pattern>
  # THE READER MUST DRAIN ITS INPUT — never `grep -q` behind a pipe (run.sh's PIPEFAIL RULE):
  # `git log` grows with the trunk, and capturing it into `$subjects` does not fix that.
  local subjects
  origin_fetch_or_die
  subjects="$(git -C "$SB_WORK" log "origin/$SB_TRUNK" --format='%s' 2>/dev/null)"
  printf '%s\n' "$subjects" | grep "$1" >/dev/null
}
# before_the_verdict <command…> — run it with git's dates at the sandbox board's first commit, the one that holds the cards seeded with a PASS: a branch cut after it then
# reads as work the PASS covers, as it is in a project. finish-pr.sh refuses code newer than the verdict wherever CODE_GLOBS is declared.
before_the_verdict() {
  local d; d="$(git -C "$SB_WORK" log --format=%at --grep='seed sandbox board' "$SB_TRUNK" 2>/dev/null | sed -n '$p') +0000"
  GIT_AUTHOR_DATE="$d" GIT_COMMITTER_DATE="$d" "$@"
}
# A real branch with a real net change, pushed. <id> <slug> <marker-file>
seed_branch() {
  local id="$1" slug="$2" marker="$3"
  git -C "$SB_WORK" checkout -b "feature/${id}-${slug}" "$SB_TRUNK" --quiet >/dev/null 2>&1
  echo "a real change" > "$SB_WORK/$marker"
  git -C "$SB_WORK" add "$marker" >/dev/null 2>&1
  sbcommit -m "[Dev] ${id}: add a real change" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" push -u origin "feature/${id}-${slug}" --quiet >/dev/null 2>&1
  git -C "$SB_WORK" checkout "$SB_TRUNK" --quiet >/dev/null 2>&1
}
# sign_commits_in <repo> — its commits are signed from here on, with a throwaway ssh key under $SB_TMP; status 1, and no setting made,
# where this machine cannot sign (no ssh-keygen, or a git older than ssh signing).
sign_commits_in() {
  local k="$SB_TMP/signing" kv g
  mkdir -p "$k" && { [ -f "$k/key" ] || ssh-keygen -q -t ed25519 -N '' -C sandbox -f "$k/key" >/dev/null 2>&1; } || return 1
  printf 'test@sandbox.invalid %s\n' "$(cat "$k/key.pub")" > "$k/allowed"
  g=(-c gpg.format=ssh -c user.signingkey="$k/key.pub" -c gpg.ssh.allowedSignersFile="$k/allowed" -c user.name=t -c user.email=test@sandbox.invalid)
  rm -rf "$k/try"; git init -q "$k/try" && git -C "$k/try" "${g[@]}" commit -q -S --allow-empty -m try >/dev/null 2>&1 \
    && [ "$(git -C "$k/try" "${g[@]}" log -1 --format='%G?' 2>/dev/null)" = G ] || return 1
  for kv in gpg.format=ssh user.signingkey="$k/key.pub" gpg.ssh.allowedSignersFile="$k/allowed" commit.gpgsign=true; do
    git -C "$1" config "${kv%%=*}" "${kv#*=}"
  done
}
# The stub-marker environment finish-pr.sh honours ONLY for this harness.
FPR_STUB=(FINISH_PR_TEST_ALLOW_STUB=1 FINISH_PR_VERIFY_CMD=true FINISH_PR_PREMERGE_CMD=true)

# _plant_in_function <file> <function-name> <line> <case-name>
#
# THE OTHER ANCHOR FAMILY: plant after `name() {` in a sourced library, then `bash -n` it,
# which tells "the plant changed the behaviour" from "the library no longer loads". The case
# name is an argument so a fixture failure names its own subject.
_plant_in_function() {
  local f="$1" fn="$2" line="$3" who="$4"
  grep -qxF "$fn() {" "$f" \
    || _fixture_die "$who: no '$fn() {' line in ${f##*/} — the anchor moved, so NOTHING was planted and every assertion downstream would be about the unplanted library."
  # Exact-line comparison, not a regex: a function name is matched as a STRING here, so
  # no quoting question arises and no metacharacter can silently match nothing.
  perl -i -pe 'BEGIN{$a=shift; $r=shift} $_ .= "$r\n" if $_ eq "$a() {\n"' "$fn" "$line" "$f"
  grep -qxF "$line" "$f" \
    || _fixture_die "$who: the plant into $fn did not take."
  bash -n "$f" \
    || _fixture_die "$who: the mutated ${f##*/} no longer parses — every consumer would fail to LOAD it, and this case would measure a load error instead of the behaviour under test."
}

# =============================================================================
# THE RELEASE NOTES, READ WHERE THEY ARE. `release-kit.sh`'s roll moves every released section but the newest out of
# process/KIT-RELEASE-NOTES.md and keeps only its Action required entries, in process/KIT-RELEASE-HISTORY.md, so a case that reads a RELEASED item
# out of the notes alone is green on every tree before the cut and red on every released one, from the cut after its item's release; an item under
# another heading leaves the kit then. A case that reads a released Action required item reads both, in this order,
# through these: one reader here, not a copy per case. A case that reads § Unreleased on purpose (the release gates' own fixtures) does not use them.
# =============================================================================
notes_files() {   # -> the notes, then the history, each only if this tree carries it
  local f
  for f in "$REAL_REPO_ROOT/process/KIT-RELEASE-NOTES.md" "$REAL_REPO_ROOT/process/KIT-RELEASE-HISTORY.md"; do
    if [ -f "$f" ]; then printf '%s\n' "$f"; fi
  done
}
notes_item_head() {   # <literal start of an item's first line> -> that line, from the first file that holds it; empty and status 1 if neither does
  local f line
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    line="$(awk -v p="$1" 'index($0, p) == 1 { print; exit }' "$f")"
    if [ -n "$line" ]; then printf '%s\n' "$line"; return 0; fi
  done <<NOTES_FILES
$(notes_files)
NOTES_FILES
  return 1
}
notes_verify_line() {   # <literal start of an item's first line> -> the text of the first `  Verify:` line under that item, from the first file that holds one
  local f v
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    v="$(awk -v p="$1" 'index($0, p) == 1 { f = 1 } f && /^  Verify:/ { sub(/^  Verify: /, ""); print; exit }' "$f")"
    if [ -n "$v" ]; then printf '%s\n' "$v"; return 0; fi
  done <<NOTES_FILES
$(notes_files)
NOTES_FILES
  return 1
}


# =============================================================================
# Helpers the loose add-on cases (modules/<name>/test/cases/) share with cases that ship in a pack. They are here,
# in a loose library, because a tree that is not unpacked runs the add-on's cases without the pack's case files.
# =============================================================================

# _seed_subtask <parent> <suffix> <status> <slug> <title> [<branch>] — a slice card shaped like
# SUBTASK.template.md's live fields: AC1, a well-formed QA Verdict table, forks: none, and an
# EMPTY '## Ablation' section header with no placeholder body (the shipped default section has
# placeholder Broken:/Red line: lines; most cases here want "no section at all" or "a well-formed
# one" and plant precisely, so this seeds withOUT an Ablation section — matching what a slice
# whose diff never touched a test path leaves it, since the template's own instruction says it
# is filled "only if" the diff touches one).
# The AC1 row's pointer names the sandbox's ARCHIVE.md at line 1, as seed_issue does — a real
# path:line the gate's pointer-resolution and quote checks both pass, and never the slice's own file.
_seed_subtask() {
  local parent="$1" suffix="$2" status="$3" slug="$4" title="$5" branch="${6:-n/a}"
  local id="${parent}-${suffix}"
  local dir="$SB_WORK/progress/subtasks/${parent}/${status}"
  mkdir -p "$dir"
  local f="$dir/${id}-${slug}.md"
  local ac1_text="- [ ] AC1 — the sandbox's seeded behaviour holds."
  cat > "$f" <<EOF
---
id: ${id}
type: subtask
parent: ${parent}
title: ${title}
size: S
prd: n/a
stories: []
branch: ${branch}
pr: null
created_at: 2026-01-01
created_by: Orchestrator
forks: none
---

# ${id} — ${title}

## Why this slice exists

Seeded for the sandbox self-test.

## Acceptance Criteria (sliced from the parent)

${ac1_text}

## QA Verdict

| AC id | verdict | evidence kind | evidence pointer |
|---|---|---|---|
| AC1 | PASS | test | ARCHIVE.md:1 "condensed index of completed issues" |
| shadow-check | — | — | assertions removed: none |

## Out of Scope

- n/a

## Spec / Plan

- Plan: n/a

## Activity

- 2026-01-01 [Orchestrator] Created under ${parent} — decomposition slice ${suffix}.
EOF
  printf '%s' "$f"
}

# _seed_parent <id> [<status>] — the minimal parent card a subtask tree needs to exist under
# (subtask.sh move never reads the parent card itself, but a realistic tree has one).
_seed_parent() {
  local id="$1" status="${2:-in_progress}"
  seed_issue "$status" "$id" parent chore "Decomposed parent"
}

# _fence_shape <name> — a card body holding the fence shape <name>, every AC tagged (UI) so a reader that grades
# only the tagged ones reads the same set. One definition for the rows that read a fence shape, wherever they live.
_fence_shape() {
  local head tail='' f='```'
  head="$(printf '%s\n' '---' 'id: X-1' '---' '' '## Acceptance Criteria' '' '- [ ] AC1 — (UI) a.' '')"
  case "$1" in
    nested-tilde)  tail="$(printf '%s\n' '~~~' "$f" '~~~' '' '- [ ] AC2 — (UI) b.')" ;;
    longer-outer)  tail="$(printf '%s\n' '````' "$f" '- [ ] AC9 — (UI) ex.' "$f" '````' '' '- [ ] AC2 — (UI) b.')" ;;
    unclosed)      tail="$(printf '%s\n' "$f" '- [ ] AC9 — (UI) ex.')" ;;
    four-indented) tail="$(printf '%s\n' "    $f" '- [ ] AC2 — (UI) b.' "    $f" '- [ ] AC3 — (UI) c.')" ;;
    tab-indented)  tail="$(printf '%s\n' "$(printf '\t')$f" '- [ ] AC2 — (UI) b.' "$(printf '\t')$f")" ;;
    inline-span)   tail="$(printf '%s\n' "${f}js${f} is inline code at the start of a line." '' '- [ ] AC2 — (UI) b.')" ;;
    trailing-text) tail="$(printf '%s\n' "$f" 'code' "$f trailing" '- [ ] AC9 — (UI) ex.' "$f" '' '- [ ] AC2 — (UI) b.')" ;;
    in-item)       tail="$(printf '%s\n' "  $f" '  - [ ] AC9 — (UI) in item.' "  $f" '- [ ] AC2 — (UI) b.')" ;;
    item-four)     tail="$(printf '%s\n' '  The page shows:' "    $f" '    - [ ] step one' "    $f" '- [ ] AC2 — (UI) b.')" ;;
    item-five)     tail="$(printf '%s\n' '  The page shows:' '' "     $f" '     - [ ] step one' "     $f" '- [ ] AC2 — (UI) b.')" ;;
    top-tab)       tail="$(printf '%s\n' 'Some prose.' "$(printf '\t')$f" '- [ ] AC2 — (UI) b.')" ;;   # 'Some prose.' is lazy: the tab line is in AC1's item
    top-tab-code)  tail="$(printf '%s\n' '' 'Some prose.' '' "$(printf '\t')$f" '- [ ] AC2 — (UI) b.')" ;;   # the item ends: a top-level tab is code
    item-tab)      tail="$(printf '%s\n' '  The page shows:' "$(printf '\t')$f" "$(printf '\t')- [ ] step one" "$(printf '\t')$f" '- [ ] AC2 — (UI) b.')" ;;
    item-unclosed) tail="$(printf '%s\n' "  $f" '  make test' '- [ ] AC3 — (UI) c.')" ;;
    doctest)       tail="$(printf '%s\n' '  The REPL prints four:' "  ${f}python" '  >>> f(2)' '  4' "  $f" '- [ ] AC2 — (UI) b.')" ;;
    shell-continue) tail="$(printf '%s\n' "  ${f}sh" '  make \' '  > out.txt' "  $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-item-open) tail="$(printf '%s\n' '  > a banner the page shows' '  The page then shows:' '' "     $f" '     make test' '- [ ] AC2 — (UI) b.')" ;;
    quote-bare-end) tail="$(printf '%s\n' '' '>' '' "     $f" '     make test' '- [ ] AC2 — (UI) b.')" ;;
    item-fence)    tail="$(printf '%s\n' "- $f" '  code' "  $f" '- [ ] AC2 — (UI) b.')" ;;
    item-tilde-open) tail="$(printf '%s\n' '- ~~~' '  code' '- [ ] AC2 — (UI) b.')" ;;
    numbered-fence) tail="$(printf '%s\n' "1. $f" '   code' "   $f" '- [ ] AC2 — (UI) b.')" ;;
    item-quote-fence) tail="$(printf '%s\n' "- > $f" '  > code' "  > $f" '- [ ] AC2 — (UI) b.')" ;;
    ten-quote-fence) tail="$(printf '%s\n' "10. >  $f" '    > code' "    > $f" '- [ ] AC2 — (UI) b.')" ;;
    two-markers)   tail="$(printf '%s\n' "- - ${f}sh" '    code' "    $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-item-fence) tail="$(printf '%s\n' "> - $f" '>   code' ">   $f" '- [ ] AC2 — (UI) b.')" ;;
    item-task-box) tail="$(printf '%s\n' "- [ ] $f" '  code' '- [ ] AC2 — (UI) b.')" ;;
    item-code-five) tail="$(printf '%s\n' "-     $f" '  y' '- [ ] AC2 — (UI) b.')" ;;
    item-ends-quote-fence) tail="$(printf '%s\n' "- $f" "> $f" '> - [ ] AC9 — (UI) ex.' "> $f" '- [ ] AC2 — (UI) b.')" ;;   # the '>' line ends the item and its fence, and is read again as a quote
    item-info-tick) tail="$(printf '%s\n' "- $f a\`b" '- [ ] AC2 — (UI) b.')" ;;
    hr-dashes)     tail="$(printf '%s\n' '- - -' "    $f" '- [ ] AC2 — (UI) b.')" ;;
    hr-stars)      tail="$(printf '%s\n' '* * *' "    $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-tab-card) tail="$(printf '%s\n' "$(printf '>\t')$f" '> - [ ] AC9 — (UI) ex.' "$(printf '>\t')$f" '- [ ] AC2 — (UI) b.')" ;;
    quote-tab-body) tail="$(printf '%s\n' "$(printf '>\t')$f" "$(printf '>\t')code" "$(printf '>\t')$f" '- [ ] AC2 — (UI) b.')" ;;
    quote-space-tab) tail="$(printf '%s\n' "$(printf '> \t')$f" '> code' "$(printf '> \t')$f" '- [ ] AC2 — (UI) b.')" ;;
    quote-tab-two) tail="$(printf '%s\n' "$(printf '>\t\t')$f" "$(printf '>\t\t')x" '- [ ] AC2 — (UI) b.')" ;;
    marker-tab)    tail="$(printf '%s\n' "$(printf -- '-\t')$f" "$(printf '\t')code" "$(printf '\t')$f" '- [ ] AC2 — (UI) b.')" ;;
    quote-bare-gt) tail="$(printf '%s\n' "> > $f" '> > - [ ] AC9 — (UI) ex.' '>' "> > $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-blank-hole) tail="$(printf '%s\n' "> $f" '' '> - [ ] AC9 — (UI) quoted.' "> $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-blank-deep) tail="$(printf '%s\n' "> > $f" '> > x' '' "> > $f" '- [ ] AC2 — (UI) b.')" ;;
    quote-bare-same) tail="$(printf '%s\n' "> $f" '> x' '>' "> $f" '- [ ] AC2 — (UI) b.')" ;;
    gt-in-fence)   tail="$(printf '%s\n' "${f}text" '>>> f(2)' "> $f" 'still code' "$f" '' '- [ ] AC2 — (UI) b.')" ;;
    quote-fence)   tail="$(printf '%s\n' '' "> $f" '> - [ ] AC9 — (UI) ex.' "> $f" '' '- [ ] AC2 — (UI) b.')" ;;
    quote-open)    tail="$(printf '%s\n' '' "> $f" '> make test' '' '- [ ] AC2 — (UI) b.')" ;;
    deep-nested)   tail="$(printf '%s\n' '  - one' '    - two' '      - three' "        $f" '        - [ ] AC9 — (UI) deep' "        $f" '- [ ] AC2 — (UI) b.')" ;;
    deep-unclosed) tail="$(printf '%s\n' '  - one' '    - two' '      - three' "        $f" '        make test' '- [ ] AC2 — (UI) b.')" ;;
    ten-item)      tail="$(printf '%s\n' '' '10. [ ] AC3 — (UI) c.' "       $f" '       - [ ] AC9 — (UI) deep' "       $f" '- [ ] AC4 — (UI) d.')" ;;
    frontmatter)   head="$(printf '%s\n' '---' 'id: X-1' 'note: |' "  $f" '---' '' '## Acceptance Criteria' '' '- [ ] AC1 — (UI) a.' '')"
                   tail="$(printf '%s\n' '- [ ] AC2 — (UI) b.')" ;;
    context-open)  head="$(printf '%s\n' '---' 'id: X-1' '---' '' '## Context' '' "${f}sh" 'make test' '' '## Acceptance Criteria' '')"
                   tail="$(printf '%s\n' '- [ ] AC1 — (UI) a.' '- [ ] AC2 — (UI) b.')" ;;
  esac
  printf '%s\n%s\n' "$head" "$tail"
}
_fence_shapes="nested-tilde longer-outer unclosed four-indented tab-indented inline-span trailing-text in-item context-open item-four item-five item-tab top-tab top-tab-code quote-fence quote-open deep-nested deep-unclosed ten-item frontmatter doctest shell-continue gt-in-fence quote-item-open quote-bare-end item-fence item-tilde-open numbered-fence item-quote-fence ten-quote-fence two-markers quote-item-fence item-task-box item-code-five item-info-tick hr-dashes hr-stars quote-tab-card quote-tab-body quote-space-tab quote-tab-two marker-tab quote-bare-gt quote-blank-hole quote-blank-deep quote-bare-same item-ends-quote-fence"
# _fence_shape_cm <name> — what a CommonMark parser makes of that shape, for the shapes whose answer shows in the
# fence lines and not in the ids: one flag per line of the body (1 for a fence delimiter or a line inside a fence),
# then, after a space, the line the first fence nothing closes opened on. Read off markdown-it's commonmark preset
# and checked against the spec, not off either reader.
_fence_shape_cm() {
  case "$1" in
    item-fence|numbered-fence|item-quote-fence|ten-quote-fence|two-markers|quote-item-fence|quote-tab-card|quote-tab-body|quote-space-tab|marker-tab) echo "00000001110" ;;
    item-tilde-open) echo "0000000110 8" ;;
    item-task-box|item-code-five|hr-dashes|hr-stars|quote-tab-two) echo "0000000000" ;;
    item-info-tick) echo "000000000" ;;
    quote-bare-gt|quote-blank-deep) echo "000000011010 8" ;;
    quote-blank-hole) echo "000000010010 8" ;;
    quote-bare-same) echo "000000011110" ;;
    item-ends-quote-fence) echo "000000011110 8" ;;
    top-tab-code) echo "000000000000" ;;
  esac
}

# answer_question <question file> <text> [<date>] [<who>] — the principal's answer, given the way the file asks for it. A v2 file (process/contracts/ask.md § 5a: scripts/ask.sh
# writes one into a directory channel) carries the answer block itself, so the header's `<YYYY-MM-DD>, <who>` and every point's placeholder are filled in place: an `**Answer` block
# appended below it names no id and is no answer, so a fixture that appended one now answers nothing. A v1 file (no `**Question id:**`) gets the block appended, as it always did.
answer_question() {
  local f="$1" t="$2" d="${3:-2026-12-15}" w="${4:-<owner>}"
  if grep -q '^\*\*Question id:\*\*' "$f"; then
    KIT_AQ_T="$t" KIT_AQ_D="$d" KIT_AQ_W="$w" awk '
      BEGIN { t = ENVIRON["KIT_AQ_T"]; hd = ENVIRON["KIT_AQ_D"] ", " ENVIRON["KIT_AQ_W"] }
      /^\*\*Answer \(<YYYY-MM-DD>, <who>\)/ { i = index($0, "<YYYY-MM-DD>, <who>"); $0 = substr($0, 1, i - 1) hd substr($0, i + 19); hit = 1 }
      /^P[0-9]+: <yes \| no \| your words>$/ { sub(/<yes \| no \| your words>$/, t) }
      { print }
      END { if (!hit) exit 1 }' "$f" > "$f.aq" && mv "$f.aq" "$f" || _fixture_die "answer_question: $f carries no answer block to fill"
  else
    printf '\n**Answer (%s, %s):** %s\n' "$d" "$w" "$t" >> "$f"
  fi
}
