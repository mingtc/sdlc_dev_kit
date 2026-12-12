---
name: start
description: Use when a session opens in a project built on this kit — a human wants an entry point, or an unattended launch seated a successor with no prompt beyond /start — checks the environment, looks for prior work, and either walks a fresh unpack through day one or shows what is already running and what can be done next.
---

# Start

The front door, not a replacement for the kit's own authorities. This skill drives them; it does
not restate them. If anything here disagrees with `process/SEED.md`, `process/MANUAL.md`, or
`./scripts/check-board.sh`'s own output, **they win** — update this skill rather than trusting
your memory of it.

## 1. Check the environment

- **Who is watching:** `printenv KIT_UNATTENDED` prints `1` on an unattended launch (§ 4) and nothing otherwise. An
  unattended profile allows each probe as written: make each its own call, read a file with the Read tool; a call
  joined by `;`, `&&`, `|`, a redirect, a loop may be denied whole. A branch, no `cd`: `git log <branch>`,
  `git diff <trunk>...<branch>`, `git show <branch>:<path>`.
- **Git and bash** are the kit core's only hard requirement (`PROJECT.md` and an enabled module may name more).
  Confirm both are on `PATH` (`git --version`, `bash --version`). If either is missing, stop
  and tell the human what to install — nothing else here can run without them.
- **Claude Code v2.1.277 or later**, if that is the harness (`claude --version`): an older version does not read a lone
  `AGENTS.md`, so every session starts with no instructions and nothing says so; if older, stop and tell the human to update first.
  A `CLAUDE.md` or `CLAUDE.local.md` in the working directory or above it also stops it reading `AGENTS.md`: if one exists
  without the line `@AGENTS.md`, have the human add it.
- **The Claude Code hooks are opt-in.** Until `.claude/settings.json` exists, the editor-tool hat gate and the
  agent record are off. The git commit guard still refuses a commit without a hat, but only where `core.hooksPath` is `scripts/githooks`:
  `./scripts/check-board.sh` reads it back (its "git hooks:" line, which a default run prints only as a warning), so do not probe it; in a clone `./setup.sh --kit-only` sets it (`process/MANUAL.md` § The default path is lite says what it wires).
  Activating them is the human's decision, not yours, and the harness will refuse your own write of
  that file. Hand the human this act: in your own terminal, at the project root, run
  `cp .claude/settings.json.example .claude/settings.json`, then restart the session — or approve
  the prompt, if an interactive session shows one. Do not try another route. Before `kit-init.sh` has
  run, in an attended session, suggest `kit-init.sh --enable-hooks` when hooks would help and pass it
  only on the human's yes. Once it has run the flag is refused, so offer only the `cp` above;
  unattended, ask through `scripts/ask.sh` once `PROJECT.md` names the principal (SEED step 3),
  and on a yes the human runs that `cp`. Record the consent as a register entry. An unattended
  launch uses the line in `.claude/settings.unattended.json.example` (its `_LAUNCH_LINE` key), which also holds the allow list and the caps.
- **The optional extras, only if the project uses them:** `brainstorming`'s visual companion
  needs Node (`node --version`); `scripts/hygiene/` needs Python 3, standard library only
  (`python3 --version`). Check for these only if the adapter (section 3) says
  the project uses them; an absence is not a problem.
- **Declare your hat before the first change or commit:** write `.kit/session-role`, one line
  `<Role> <scope>` (`process/MANUAL.md` § Session start; the rule is
  `process/contracts/role-gate.md`), with `Edit` (an empty `old_string` creates it) or `Write`; an
  unattended profile allows this one path. Run `mkdir -p .kit` first if it is absent. With the Claude Code hooks on
  (`.claude/settings.json` present) the SessionStart hook clears it each session; with them off
  nothing does, so `Read` it for whose a standing one is and replace its line with yours using `Write` (`Edit` refuses an empty `old_string` on a file that exists, and `Write` an unread one). Where `core.hooksPath`
  is wired (above), the git commit guard refuses a commit without it either way.
- **Run `./scripts/check-board.sh`** if it exists at the repo root. It is the kit's drift
  report and graduation check — read its output rather than re-deriving it.
  If it is missing, the kit has not been copied in yet; say so and stop.

## 2. Check for prior work

Before deciding which path to take, look for what already exists:

- Does `PROJECT.md` still read as the shipped blank (`<project name>`, `<one or two sentences>`,
  other `<angle-bracket>` placeholders), or has it been filled in?
- Does `AGENTS.md` still carry the `BOOTSTRAP-SCAFFOLDING` line (`check-board.sh` arm `[g]` already
  checks this — read its verdict rather than grepping for it yourself)?
- Is there a board at all (`progress/todo/`, `progress/in_progress/`, etc.) with anything in it?
- Does `process/LOCAL-PROCEDURES.md` exist? Its presence is SEED step 8's closing act, and its
  absence on an otherwise-running project is itself a finding worth surfacing.

`check-board.sh`'s arm `[g]` verdict is the authority on **has day one finished** — use it to
decide which of the two paths below to take, rather than inferring it from the signals above
yourself.

## 3. Day one has not finished — walk `process/SEED.md`

Tell the human plainly: this is a fresh unpack, nothing has been configured yet, and the session's
job is day one, not features. Then:

1. Read `process/SEED.md` in full before doing anything — it is the order of operations and names
   its own authorities per step. Do not improvise the order.
2. Walk SEED's steps **with** the human, conversationally, in the order SEED gives — this means
   actually having SEED's step 3 interview (what is this project?) and its step 6 PM session (mint
   `PRD-001`) as real conversations, not placeholders you fill from a guess.
3. Do not skip ahead to "what can this project do" territory (section 4 below) until
   `check-board.sh` arm `[g]` reports graduation complete, or SEED's own "Day one is done when"
   checklist is satisfied.
4. **Unattended (`KIT_UNATTENDED=1`) before day one:** there is no `principal:` yet, so
   `scripts/ask.sh` refuses, and day one has no working-default fallback (`process/SEED.md`, the
   note under the steps). Put the SEED step 3 interview and any open question in a file for the human, say
   in a statement (not a question) where it is and what is waiting, write the handoff, and stop. Do
   not proceed on a guess.

## 4. Day one is done — show status, then act

Give whoever (or whatever) is reading a short, concrete status, derived live rather than recalled:

- `./scripts/check-board.sh`'s summary — what it flags, if anything.
- What is on the board right now and in which column (`ls progress/*/`).
- The project's one-line identity, read from `PROJECT.md` § What `<project name>` is.
- Anything `check-board.sh` marks advisory-but-worth-mentioning (an open upgrade checklist, a newest
  session entry that does not end with its `kit-feedback:` line, the count of declined work).

**Check whether anyone is watching before deciding how to end this.** `KIT_UNATTENDED=1` (read in § 1; only
`.claude/settings.unattended.json.example` sets it) is the signal; without it, a human just typed `/start` and is waiting for an answer.

- **Attended (the default — `KIT_UNATTENDED` unset):** offer a menu, built from what is actually
  present in **this** project rather than a fixed list — not every project ships every skill or
  every role:
  - **Roles available** — derive from `.claude/roles/*.md` (the shipped set, plus any this
    project added or archived). Offer: "start a session as `<role>`."
  - **Skills available** — derive from `.claude/skills/*/SKILL.md` frontmatter (`name` +
    `description`), as the harness's own skill menu does; the set moves as skills are added,
    archived, or (for the Dev set) departed from (`.claude/skills/README.md`: derive, don't recall).
  - **Common next actions**, if evident from the board: resume an `in_progress` item, pick up the
    next `todo`, or review something sitting in `dev_complete`.
  - **Optional modules** (attended only: the unattended profile denies `module.sh`) — `./scripts/module.sh list` shows what the kit ships, what each needs and what is
    enabled (`process/MODULES.md` § The catalogue). Offer one only when the person's request is something it provides;
    enable it on their yes, never on your own.

  Ask what they want to do, then hand off to the relevant role doc or skill — this skill's job
  ends at the handoff; it does not perform the work itself.

- **Unattended (`KIT_UNATTENDED=1`):** nobody typed `/start` to wait for a menu — a menu question
  here ends the turn addressed to no one. Instead:
  1. Read `PROJECT.md`'s declared principal: the `principal:` line of § Who answers when nobody is
     watching, with the Read tool. It is who your questions go to, and `scripts/ask.sh` refuses a
     `--role` equal to it, which checks your reading: file under the role you are acting as, never
     the principal's.
  2. Pick the single most useful next action from the status above — **an answered, unreconciled
     question first** (`check-board.sh` lists them; take it under
     `.claude/roles/orchestrator.md` § An answered question is ready work), else the oldest
     `in_progress` item, else the oldest `dev_complete` card, else the first `todo` in board
     order — and **take it**, under that role's own doc, rather than asking which one to take. A fresh
     session wrote none of a `dev_complete` card's code, so it may wear QA on it
     (`.claude/roles/qa.md`); a `qa-verdict-same-agent` refusal means a different session must
     review.
  3. If no next action is evident, or a real decision is needed first (which role, which item,
     a fork the status can't settle), **file it through `./scripts/ask.sh`** with a working
     default and proceed under that default — never end the turn on the open question itself.

## What this skill deliberately does not do

- It does not replace `process/MANUAL.md`, `process/SEED.md`, or any role doc — it routes to them.
- It does not hardcode the role/skill inventory: both are derived each run.
- It does not run `check-board.sh`'s mutating or write-side tooling (`kit-init.sh`,
  `archive-progress.sh`, etc.) on its own initiative — those are role actions, not front-door ones.
