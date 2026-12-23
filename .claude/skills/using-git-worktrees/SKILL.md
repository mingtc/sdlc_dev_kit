---
name: using-git-worktrees
description: Use when starting feature work that needs isolation from current workspace or before executing implementation plans - ensures an isolated workspace exists via native tools or git worktree fallback
---

# Using Git Worktrees

## Overview

Ensure work happens in an isolated workspace. Prefer your platform's native worktree tools. Fall back to manual git worktrees only when no native tool is available.

**Core principle:** Detect existing isolation first. Then use native tools. Then fall back to git. Never fight the harness.

**Announce at start:** "I'm using the using-git-worktrees skill to set up an isolated workspace."

## Step 0: Detect Existing Isolation

**Before creating anything, check if you are already in an isolated workspace.**

```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
BRANCH=$(git branch --show-current)
```

**Submodule guard:** `GIT_DIR != GIT_COMMON` is also true inside git submodules. Before concluding "already in a worktree," verify you are not in a submodule:

```bash
# If this returns a path, you're in a submodule, not a worktree — treat as normal repo
git rev-parse --show-superproject-working-tree 2>/dev/null
```

**If `GIT_DIR != GIT_COMMON` (and not a submodule):** You are already in a linked worktree. Skip to Step 2 (Project Setup). Do NOT create another worktree.

Report with branch state:
- On a branch: "Already in isolated workspace at `<path>` on branch `<name>`."
- Detached HEAD: "Already in isolated workspace at `<path>` (detached HEAD, externally managed). Branch creation needed at finish time."

**If `GIT_DIR == GIT_COMMON` (or in a submodule):** You are in a normal repo checkout.

Has the user already indicated their worktree preference in your instructions? **In this kit the Dev role's worktree rule (`.claude/roles/dev.md` § Worktree decision) is that declared preference**: where it says yes, create the worktree without asking, and where it says no, work in place. A leg nobody is watching (an orchestrated or unattended one) has nobody to ask, so it follows that rule. Only when the rule does not cover the situation and a person is present, ask for consent before creating a worktree:

> "Would you like me to set up an isolated worktree? It protects your current branch from changes."

Honor any existing declared preference without asking. If the user declines consent, work in place and skip to Step 2.

## Step 1: Create Isolated Workspace

**You have two mechanisms. Try them in this order.**

### 1a. Native Worktree Tools (preferred)

The isolated workspace is wanted (Step 0). Do you already have a way to create a worktree? It might be a tool with a name like `EnterWorktree`, `WorktreeCreate`, a `/worktree` command, or a `--worktree` flag. If you do, use it and skip to Step 2.

Native tools handle directory placement, branch creation, and cleanup automatically. **Give the tool the branch the card's `branch:` frontmatter names** (see Create the Worktree) rather than letting it invent one. Using `git worktree add` when you have a native tool creates phantom state your harness can't see or manage.

Only proceed to Step 1b if you have no native worktree tool available.

### 1b. Git Worktree Fallback

**Only use this if Step 1a does not apply** — you have no native worktree tool available. Create a worktree manually using git.

#### Directory Selection

Follow this priority order. Explicit user preference always beats observed filesystem state.

1. **Check your instructions for a declared worktree directory preference.** If the user has already specified one, use it without asking.

2. **Check for an existing project-local worktree directory:**
   ```bash
   ls -d .worktrees 2>/dev/null     # Preferred (hidden)
   ls -d worktrees 2>/dev/null      # Alternative
   ```
   If found, use it. If both exist, `.worktrees` wins.

3. **Check for an existing global directory:**
   ```bash
   project=$(basename "$(git rev-parse --show-toplevel)")
   ls -d ~/.config/superpowers/worktrees/$project 2>/dev/null
   ```
   If found, use it (backward compatibility with legacy global path).

4. **If there is no other guidance available**, default to `.worktrees/` at the project root.

Record the choice for the steps below: `WORKTREE_DIR=<the directory chosen>` (for the default,
`WORKTREE_DIR=.worktrees`).

> One spelling worth knowing about: **`~/.config/superpowers/worktrees/` is an external tool's
> directory, not one these skills chose.** Directory Selection's third option *adopts* that
> directory only where it already exists — the external tool or the user created it, never these
> skills. Adopting it means the new worktree is created *inside* it, exactly as one is created
> inside `.worktrees/`; what these skills never create is the external directory itself, and their
> own default stays `.worktrees/` at the project root. The path is written exactly as whatever
> created the directory writes it, because renaming it here would send that third option looking
> for a directory nothing makes. Where no such directory exists, the third option finds nothing and
> the default applies.

#### Safety Verification (project-local directories only)

**MUST verify directory is ignored before creating worktree:**

```bash
# Test the directory § Directory Selection actually CHOSE — not a guess at its name. The trailing
# slash lets a `dir/` ignore pattern match before the directory exists.
git check-ignore -q "$WORKTREE_DIR/"
```

**If NOT ignored:** Add to .gitignore, commit the change, then proceed.

**Why critical:** Prevents accidentally committing worktree contents to repository.

Global directories (`~/.config/superpowers/worktrees/`) need no verification.

#### Create the Worktree

```bash
project=$(basename "$(git rev-parse --show-toplevel)")

# Determine path based on chosen location
# For project-local: path="$WORKTREE_DIR/$BRANCH_NAME"
# For global: path="$HOME/.config/superpowers/worktrees/$project/$BRANCH_NAME"
# BRANCH_NAME is the value of the card's `branch:` frontmatter (`.claude/roles/dev.md` § Workflow, step 5):
# the landing script looks for that branch, so no other name will do.

# Cut from the trunk, never from this checkout's HEAD, which may be another card's branch or behind.
git fetch <remote>
git worktree add --no-track -b "$BRANCH_NAME" "$path" <remote>/<trunk>
cd "$path"
```

**Sandbox fallback:** If `git worktree add` fails with a permission error (sandbox denial), tell the user the sandbox blocked worktree creation and you're working in the current directory instead. Then run setup and baseline tests in place.

## Step 2: Project Setup

Prefer the project's own declared setup command (the adapter names it — commonly a
`setup.sh` at the repo root). If there is none, auto-detect from the dependency manifest
present. Examples across ecosystems — use whichever matches:

```bash
# Project-declared setup wins when it exists
if [ -x ./setup.sh ]; then ./setup.sh; fi

# Otherwise auto-detect by manifest (illustrative, not exhaustive)
if [ -f package.json ];      then npm ci || npm install; fi
if [ -f Cargo.toml ];        then cargo build; fi
if [ -f go.mod ];            then go mod download; fi
if [ -f Gemfile ];           then bundle install; fi
if [ -f requirements.txt ];  then pip install -r requirements.txt; fi
```

## Step 3: Verify Clean Baseline

Run tests to ensure workspace starts clean:

```bash
# Use the project's declared test/gate command — the adapter names it
<the project's test command>
```

**If tests fail:** Report failures, ask whether to proceed or investigate.

**If tests pass:** Report ready.

### Report

```
Worktree ready at <full-path>
Tests passing (<N> tests, 0 failures)
Ready to implement <feature-name>
```

## Quick Reference

| Situation | Action |
|-----------|--------|
| Already in linked worktree | Skip creation (Step 0) |
| In a submodule | Treat as normal repo (Step 0 guard) |
| Native worktree tool available | Use it (Step 1a) |
| No native tool | Git worktree fallback (Step 1b) |
| Instructions declare a directory | Use it — **preference beats filesystem state** (Step 1) |
| No preference, `.worktrees/` exists | Use it (verify ignored) |
| No preference, `worktrees/` exists | Use it (verify ignored) |
| No preference, both exist | Use `.worktrees/` |
| No preference, global path exists | Use it (backward compat) |
| No preference, none of the above | Default `.worktrees/` at the project root |
| Directory not ignored | Add to .gitignore + commit |
| Permission error on create | Sandbox fallback, work in place |
| Tests fail during baseline | Report failures + ask |
| No declared setup and no recognized manifest | Skip dependency install |

## Common Mistakes

### Fighting the harness

- **Problem:** Using `git worktree add` when the platform already provides isolation
- **Fix:** Step 0 detects existing isolation. Step 1a defers to native tools.

### Skipping detection

- **Problem:** Creating a nested worktree inside an existing one
- **Fix:** Always run Step 0 before creating anything

### Skipping ignore verification

- **Problem:** Worktree contents get tracked, pollute git status
- **Fix:** Always use `git check-ignore` before creating project-local worktree

### Assuming directory location

- **Problem:** Creates inconsistency, violates project conventions
- **Fix:** Follow the priority order in § Directory Selection — **instruction-file preference > existing project-local > existing global > default**.

### Proceeding with failing tests

- **Problem:** Can't distinguish new bugs from pre-existing issues
- **Fix:** Report failures, get explicit permission to proceed

## Red Flags

**Never:**
- Create a worktree when Step 0 detects existing isolation
- Use `git worktree add` when you have a native worktree tool (e.g., `EnterWorktree`). This is the #1 mistake — if you have it, use it.
- Skip Step 1a by jumping straight to Step 1b's git commands
- Create worktree without verifying it's ignored (project-local)
- Skip baseline test verification
- Proceed with failing tests without asking

**Always:**
- Run Step 0 detection first
- Prefer native tools over git fallback
- Follow directory priority: **instruction-file preference > existing project-local > existing global > default** (§ Directory Selection: *explicit user preference always beats observed filesystem state*)
- Verify directory is ignored for project-local
- Auto-detect and run project setup
- Verify clean test baseline
