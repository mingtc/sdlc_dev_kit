# KIT-CLASS: KIT — the one definition of where a session declares its hat. See process/contracts/role-gate.md.
#   Sourced by the scripts that read, clear or write the hat file or declare a hat for one commit:
#   `grep -rl hat-file.sh scripts` lists them. No other script DEFINES the path; the project's documents and
#   its .gitignore type it as prose and as an ignore entry.
#
# The file is outside `.claude/`: the agent harness treats that directory as sensitive and refuses a
# session's write to it under every permission mode but bypass, so a hat file there can never be
# declared by an unattended session. `.claude/worktrees/` (the harness's own worktree home) is carved out;
# a write to a `.claude/` path inside such a worktree is unmeasured. `.kit/` is the kit's own session-state directory; it is
# gitignored (kit-init.sh writes the entry from this value; `.gitignore` ships the same line).
KIT_HAT_FILE_REL=".kit/session-role"

# A script that commits on its own account declares its hat for that one commit through this
# variable, set on the commit command and nowhere else (`env "$KIT_HAT_ENV=<Role>" git commit …`).
# scripts/githooks/pre-commit reads it beside the file; it holds a role, never a path.
KIT_HAT_ENV="KIT_COMMIT_HAT"
