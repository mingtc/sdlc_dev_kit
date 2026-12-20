#!/usr/bin/env bash
# KIT-CLASS: KIT — the hat gate; PreToolUse hook. See process/EXTRACTION.md.
# Role-declaration gate (PreToolUse: Edit|Write|NotebookEdit).
#
# The manual's § Execution discipline rule 1: "Confirm the hat before changing
# anything." This hook is the mechanical enforcement. Wired in .claude/settings.json.example
# under hooks.PreToolUse (matcher "Edit|Write|NotebookEdit"; active once copied to
# .claude/settings.json); the harness feeds the tool-call payload as JSON on stdin and
# interprets our exit code:
#   • exit 0 → allow the tool call
#   • exit 2 → BLOCK the tool call; our stderr is fed back to the agent
#   • any other non-zero → non-blocking error (the call still proceeds)
#
# Behaviour:
#   • the hat file EXISTS and is not blank   → allow (the hat is declared; an empty file declares nothing).
#   • target is the hat file itself          → allow (BOOTSTRAP: the agent must be
#                                              able to CREATE the role file, else the
#                                              gate is a permanent deadlock).
# The hat file's path is KIT_HAT_FILE_REL in scripts/lib/hat-file.sh, the one definition.
#   • target is OUTSIDE the repo (scratchpad)→ allow (not our concern).
#   • target is UNDER the repo, no role file → BLOCK (exit 2 + instructive stderr; a dispatched leg,
#                                              whose payload carries agent_id, is sent to its seat).
#
# A HAT DECLARATION IS SESSION STATE, NEVER REPOSITORY CONTENT (process/contracts/role-gate.md
# § 2): kit-init.sh gitignores the hat file, because a tracked one forks per branch,
# blocks a `git switch` and reaches the landing gate as a merge conflict.
#
# SAFETY: the "hat is declared → allow" check runs FIRST and unconditionally, before
# any payload parsing, so a parse bug can never lock out a session that HAS declared
# its hat. And if we cannot determine the target path at all, we FAIL-OPEN (allow) —
# never hard-block on a payload we don't understand.
set -uo pipefail

# Repo root: the harness exports CLAUDE_PROJECT_DIR for hook commands; prefer it.
# Fall back to this script's location (scripts/hooks/require-role.sh → repo root is
# two levels up). Canonicalize with `pwd -P` so the prefix test below compares
# physical paths consistently on both sides (symlink/FUSE mounts resolve the same).
REPO_ROOT="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$REPO_ROOT" ]; then
  REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd -P || true)"
fi
REPO_ROOT="$(cd "$REPO_ROOT" 2>/dev/null && pwd -P || printf '%s' "$REPO_ROOT")"

# The hat file's path comes from the one lib that defines it. Without that lib the gate cannot tell a
# declared hat from none, and a gate that allows on doubt reads as armed while it is not: it blocks.
ROLE_REL=""
# shellcheck source=../lib/hat-file.sh
[ -r "$REPO_ROOT/scripts/lib/hat-file.sh" ] && . "$REPO_ROOT/scripts/lib/hat-file.sh" && ROLE_REL="${KIT_HAT_FILE_REL:-}"
ROLE_FILE=""; [ -n "$ROLE_REL" ] && ROLE_FILE="$REPO_ROOT/$ROLE_REL"

# Drain the JSON payload the harness feeds on stdin (consume it whether or not we
# end up parsing, so the harness's write completes cleanly).
payload="$(cat 2>/dev/null || true)"

# ── ALLOW #1 — the hat is declared. FIRST + unconditional (bulletproof).
# A hat file with no non-blank character declares nothing, so it is the same as no file; one this user cannot read is
# not judged (a gate that cannot read the file must not lock out a session that wrote it).
if [ -n "$REPO_ROOT" ] && [ -n "$ROLE_FILE" ] && [ -e "$ROLE_FILE" ] \
   && { [ ! -r "$ROLE_FILE" ] || grep '[^[:space:]]' "$ROLE_FILE" >/dev/null 2>&1; }; then
  exit 0
fi

# Extract the mutation target: Edit/Write → .tool_input.file_path;
# NotebookEdit → .tool_input.notebook_path. jq preferred, python3 fallback, then a
# best-effort grep (only if both are absent). cwd (for a rare relative path) too.
target=""
cwd=""
if command -v jq >/dev/null 2>&1; then
  target="$(printf '%s' "$payload" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null || true)"
  cwd="$(printf '%s' "$payload" | jq -r '.cwd // empty' 2>/dev/null || true)"
fi
if [ -z "$target" ] && command -v python3 >/dev/null 2>&1; then
  target="$(printf '%s' "$payload" | python3 -c 'import sys, json
try:
    d = json.load(sys.stdin)
    ti = d.get("tool_input", {}) or {}
    sys.stdout.write(str(ti.get("file_path") or ti.get("notebook_path") or ""))
except Exception:
    pass' 2>/dev/null || true)"
fi
if [ -z "$target" ]; then
  target="$(printf '%s' "$payload" \
    | grep -oE '"(file_path|notebook_path)"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -1 | sed -E 's/.*:[[:space:]]*"([^"]*)"$/\1/' || true)"
fi

# ── ALLOW (fail-open) — no determinable target or no repo root → nothing to gate.
if [ -z "$target" ] || [ -z "$REPO_ROOT" ]; then
  exit 0
fi

# Resolve the target to an absolute, canonical path. It may not exist yet (a Write of
# a brand-new file, possibly in a brand-new subdir), so canonicalize the NEAREST
# EXISTING ANCESTOR physically (`pwd -P`) and re-attach the not-yet-existing tail —
# otherwise a literal /var vs canonical /private/var mismatch would break the
# under-repo prefix test against a `pwd -P` repo root.
abs="$target"
case "$abs" in
  /*) ;;
  *)  [ -z "$cwd" ] && cwd="$PWD"
      abs="$cwd/$abs" ;;
esac
probe="$abs"
tail=""
while [ ! -d "$probe" ] && [ "$probe" != "/" ] && [ -n "$probe" ]; do
  tail="$(basename "$probe")${tail:+/}$tail"
  probe="$(dirname "$probe")"
done
canon_base="$(cd "$probe" 2>/dev/null && pwd -P || true)"
[ -n "$canon_base" ] && abs="${canon_base%/}${tail:+/}$tail"

# ── ALLOW #2 — bootstrap exemption: writing the role file itself is always allowed
#    (otherwise the agent could never create it → permanent deadlock).
if [ -n "$ROLE_FILE" ] && [ "$abs" = "$ROLE_FILE" ]; then
  exit 0
fi

# ── ALLOW #3 — target is outside the repo (e.g. the scratchpad) → not gated.
case "$abs" in
  "$REPO_ROOT"/*) ;;   # under repo → fall through to BLOCK
  *) exit 0 ;;
esac

# ── BLOCK — a repo file mutation with no declared hat. exit 2 → stderr to the agent. The helper is
#    loaded only here, guarded: a tree without it still blocks, as the fallback below.
# shellcheck source=../lib/refuse.sh
[ -r "$REPO_ROOT/scripts/lib/refuse.sh" ] && . "$REPO_ROOT/scripts/lib/refuse.sh"
if [ -z "$ROLE_REL" ]; then
  msg1="✗ Role-declaration gate: scripts/lib/hat-file.sh is unreadable, so the hat file's path is unknown — refusing to mutate a repo file."
  msg3="Next: restore it with  git checkout -- scripts/lib/hat-file.sh  (or from the release zip), then retry the edit."
  msg4="  Read-only work needs no role; paths outside the repo are never gated."
else
  msg1="✗ Role-declaration gate: no $ROLE_REL — refusing to mutate a repo file."
  [ ! -e "$ROLE_FILE" ] || msg1="✗ Role-declaration gate: $ROLE_REL is empty, and a hat file with no role in it declares nothing — refusing to mutate a repo file."
  msg3="Next: confirm your hat BEFORE changing anything (the manual's § Execution discipline):
    write $ROLE_REL with a single line:  <Role> <scope>
      e.g.  Dev <PREFIX>-001
    (or — ONLY when the operator explicitly waived the hat —
     none — operator override: <reason>)"
  msg4="  Then retry the edit. Read-only work needs no role; paths outside the repo are never gated."
  # A declaration that was there and is gone: another session's start in this checkout clears it (session-start.sh).
  [ -e "$ROLE_FILE" ] || msg4="$msg4
  If this session had declared one, another session started in this checkout and its start cleared it: move one of the two to its
  own worktree (git worktree add <dir>), whose hat file is its own (process/contracts/role-gate.md § 2), then declare."
  # A dispatched leg (its payload carries agent_id) is never told to write the file: its write would overwrite the seat's.
  # The first parser that reads the payload answers, a payload with no agent_id included; the grep, which would also
  # find a nested key, runs only when no parser could read it.
  agent="" parsed=""
  if command -v jq >/dev/null 2>&1 && agent="$(printf '%s' "$payload" | jq -r '.agent_id // empty' 2>/dev/null)"; then parsed=1
  elif command -v python3 >/dev/null 2>&1 && agent="$(printf '%s' "$payload" | python3 -c 'import sys, json
sys.stdout.write(str(json.load(sys.stdin).get("agent_id") or ""))' 2>/dev/null)"; then parsed=1
  fi
  [ -n "$parsed" ] || agent="$(printf '%s' "$payload" | grep -oE '"agent_id"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 || true)"
  if [ -n "$agent" ]; then
    msg3="Next: you are a dispatched leg, and a leg declares no hat: it inherits its seat's (process/contracts/role-gate.md § 2),
  and a leg that wrote $ROLE_REL would overwrite the seat's declaration for every other leg.
  Report this refusal to the seat that dispatched you; the seat declares the hat."
    msg4="  Then retry the edit. Read-only work needs no role; paths outside the repo are never gated."
  fi
fi
msg2="  Target: $abs"
if command -v kit_refuse >/dev/null 2>&1; then
  kit_refuse 2 role-declaration-missing "$msg1" "" "$msg2" "" "$msg3" "" "$msg4"
fi
printf '%s\n' "$msg1" "" "$msg2" "" "$msg3" "" "$msg4" >&2
exit 2   # exit-class: fallback
