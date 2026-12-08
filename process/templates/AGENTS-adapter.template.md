<!-- KIT-CLASS: KIT — a blank shape. Travels unedited; every angle-bracket blank is yours to fill. -->
<!--
  HOW TO USE THIS FILE: copy it to the repository root as AGENTS.md, replacing the bootstrap stub (a harness that reads
  another instructions file: point that file at this one, never copy it). Fill every <angle-bracket> blank; delete every
  HTML comment and the KIT-CLASS line (your adapter is PROJECT-class). No script checks any of it, so read what is left
  as a stranger would. Keep it SHORT: it routes, it never restates process/MANUAL.md, and every line is paid by every
  session. Links are written for the repository root, where this file lands.
-->

<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — ./ — NOT to the directory it
     sits in. A link written for where the template SITS resolves while you read it here and
     is dead in every copy an adopter makes: it passes a link check run in the kit and fails
     the only reader who matters. The self-test reads this line to know where to resolve from,
     so keep its shape. -->
# AGENTS.md — <project name> operating manual

**How this project is developed.** <project name> runs a **filesystem-as-kanban** process with **roles as hats**. The
process is [`process/MANUAL.md`](process/MANUAL.md): **a reference: read the section a step cites; this file does not
repeat it.** The project's facts (stack, commands, quality bar, gates, credentials, the active-roles table) are in [`PROJECT.md`](PROJECT.md),
which your role doc cites by section. **This file** is the adapter: which parts of the manual are on here, and this
project's own law.

**Optional modules ship off.** [`process/MODULES.md`](process/MODULES.md) § The catalogue lists them and what each needs
(`./scripts/module.sh list` prints it): read the section a step cites. When the person asks for something a disabled module provides, say which one, what
it needs, and offer to enable it; enable one only on their yes.

## Session start

1. Read the sections of [`PROJECT.md`](PROJECT.md) your role doc names (read the section a step cites, never the whole file).
2. Check the board: `<the command that lists the status folders>` — the folder IS the status.
3. Run the drift report: `<your check-board command>`, unless the session-start hook printed it whole (the hook cuts a long
   report; `./scripts/check-board.sh --full` prints all of it).
4. **Pick a hat, declare it, then say which one — before you change anything, by any tool** (an editor, a shell command, a
   commit): write `.kit/session-role`, one line `<Role> <scope>` (create `.kit/` if absent). A commit is refused without it,
   and a dispatched leg wears its seat's hat. The role doc in `.claude/roles/` is your workflow. *(Form and the operator
   waiver: [`process/MANUAL.md`](process/MANUAL.md) § Session start. Rule: [`process/contracts/role-gate.md`](process/contracts/role-gate.md).)*
5. Read `process/LOCAL-PROCEDURES.md`: **this project's resolved kit contradictions, as law**; when you resolve a new one,
   **append to it in the same session**. **Kit feedback**, unless `PROJECT.md` sets `kit-feedback: manual` or `off`: an append that
   resolves a kit contradiction or silence (not a recorded departure from a setting's default), and a kit refusal, `⚠` or hook denial you
   did not clear by doing what it printed (M5), are findings. Write the entry in the same commit as the append, or before your next action
   for a refusal (`process/MANUAL.md` § Kit feedback); a dispatched leg puts a `kit-finding:` line in its `progress.md` entry instead, and the orchestrator writes the entry.
6. **`KIT_UNATTENDED=1`:** a skill step that waits on a reply (brainstorming's design approval, writing-plans' choice) has no one to answer it: ask `./scripts/ask.sh`, take the working default, record it in `progress.md`, carry on (a question that blocks a card parks it first: `.claude/roles/dev.md` § Getting blocked).

## Roles

**This table is this project's cast**, the source of truth for which hats exist here. It must match `.claude/roles/` and the role set the hooks enforce; adding a role is the
ordered list in [`process/EXTRACTION.md`](process/EXTRACTION.md) § 2.4, and a role registered in only some of its places
**cannot move a card**. The pattern: [`process/MANUAL.md`](process/MANUAL.md) § Roles as hats.

| Role | Doc | Owns |
|------|-----|------|
| **<Role>** | [<role>.md](.claude/roles/<role>.md) | <what this hat owns, in one line> |
| **<Role>** | [<role>.md](.claude/roles/archive/<role>.md) | **PARKED** — <why, and what would un-park it> |

**Parked is a decision, not an absence:** the role stays in the table with its reason, and its prefix stays accepted.

## The trunk, the branches, and what counts as code here

- **Trunk: `<trunk>`** — one trunk, **resolved and confirmed, never inferred**: the value the initializer stamped, equal to `<remote>/HEAD`.
- **Work lives on per-work-item branches:** `feature/<PREFIX>-NNN-<slug>`, `fix/…`, `refactor/…`; **one branch per work item, never per role.**
- **CODE is `scripts/config.sh`'s `CODE_GLOBS`, and a TEST PATH is its `TEST_GLOBS`** (left empty, the check does not run: fill it, or
  declare it deliberately empty as `scripts/config.sh` documents). Only a code path goes through a branch (and the card's own Dev evidence, `process/MANUAL.md` § The code-vs-metadata rule); the rest is metadata and
  commits direct to `<trunk>`, and metadata may ride the code branch of the change that makes it true
  ([`process/MANUAL.md`](process/MANUAL.md) § The code-vs-metadata rule). **A card is the trunk's, never committed on a work
  branch:** its edits go through `register-commit.sh` and the board movers.

<!-- GLOBS: real globs, one per entry, rooted at the repository root (`src/*`, `tests/*`, the ONE manifest or build file your
     language uses, and the lockfile). Entries are shell `case` patterns: `*` already matches across `/`, `**` is not special.
     The list is a WHITELIST of what needs a branch, so an omission is a licence, not a gap. Do not list generated or vendored
     trees (`.gitignore` names them). Keep it short, or every worker re-derives the boundary differently. -->

## Role-attribution commit prefixes

Every commit subject starts with a role tag, and `scripts/githooks/commit-msg` rejects a prefix-less one. **This table is this
project's prefix set and must match the hook's** (`ROLE_PREFIXES`, extended by `process/ROLES`).

| Prefix | Used by |
|--------|---------|
| `[<Role>]` | <who commits under this tag, and for what> |
| `[<Role>]` | (parked here — <keep the prefix accepted so an un-park costs no hook change, or say why not>) |

Examples: `[<Role>] <PREFIX>-001: <what changed>` · `[<Role>] <PREFIX>-001 → qa_complete: <verdict>. Squash-merged into <trunk>.`

## What is ON and what is OFF here

| Kit feature | State here, and why |
|---|---|
| Specs / subtask trees | <on / on for feature-area work only / off> — <why> |
| Orchestrated runs (Dev/QA subagents) | <on/off> — <why> |
| The role gate hook | <on/off> — <why> |
| The archive sweep threshold | `QA_COMPLETE_THRESHOLD` in `scripts/config.sh` — <why that value> |
| The acceptance tier (a lens, never a gate) | <on/off> — <why> |
| Retirement under a ledger (else: park only) | <on/off> — <why> |
| Unattended launches (`.claude/settings.unattended.json.example`, an opt-in profile passed at launch) | <on/off> — <the launch route, or "not used"> |
| <your own> | <…> |

## The binding gates here

<!-- The two rules below are the kit's, not yours: keep them. --> Never optional ([`process/MANUAL.md`](process/MANUAL.md) § The default path is lite). The gate **definitions** are
**[`PROJECT.md`](PROJECT.md) § Quality gates**, one row per sheet in [`process/contracts/`](process/contracts/README.md).

- **`<your gate command — e.g. ./scripts/verify.sh>` green** on every change.
- **For `<the risky class of change — e.g. anything touching an external system>`: `<the check that is not blind>`.** A green
  offline suite is the floor, not a PASS: [`PROJECT.md`](PROJECT.md) § The binding gate.

Calibrate rigor by [`process/doctrine/rigor-tiers.md`](process/doctrine/rigor-tiers.md).

## House rules — THIS project's law

<!-- Only rules that are genuinely yours: a rule `process/MANUAL.md` or `process/doctrine/` already states is a pointer, not a copy,
     and one that CONTRADICTS the manual says so in a sentence. -->

- **<Rule>.** <One line of why. A rule without its why gets re-litigated every quarter.>
- **<Rule about secrets>** — e.g. *the credential file is never committed*.
- **<Rule about dependencies>** — e.g. *no new runtime dependency without its own decision*.
- **<Rule about the documents that must move together>** — e.g. *touch the surface, update the matrix and the consumer docs in the SAME change*.
- **<Rule about attribution>** — e.g. *every commit subject declares the role that wrote it, and no commit claims a co-author it
  did not have*. **Name the mechanism in the same line**, here `scripts/githooks/commit-msg`, which refuses a prefix-less subject
  **and** the generated-attribution wording family. A rule with no mechanism is a preference: write which yours is. If your
  harness adds its own co-author trailer, say so and what you did: the hook refuses it; delete the line or set the harness not
  to add it.
- **Doctrine is not yours to soften:** [`commit-hygiene.md`](process/doctrine/commit-hygiene.md) (your additions are **subject style only**);
  [`model-provisioning.md`](process/doctrine/model-provisioning.md), whose § B.2 is **your** ratified ladder (summarise it here in one line);
  [`supersession.md`](process/doctrine/supersession.md) (preserve the reason; a document that replaces another stamps it in the same commit and keeps it).

## Where a ruling is recorded

A ruling that changes behaviour goes in [`requirements/DECISIONS.md`](requirements/DECISIONS.md) **in the same change**, not only in
an issue's Activity log: the next reader asks what is currently true, and only the register answers that. Its Provenance paragraph
names the work item that resolved it (or says `no work item`), and that card names the id in `forks:` (`.claude/roles/dev.md` Definition of Done).

## The default path is lite

**Default (lite):** issue → branch → tests → land; one issue, no spec, no subtask tree. **Full ceremony** (a spec, decomposition,
subtasks) is for **<your threshold — e.g. work spanning multiple issues in one feature area>**, and the current example of it is
**<name one>**. The rule is [`process/MANUAL.md`](process/MANUAL.md) § The default path is lite; state YOUR threshold here.

## Project duties — filled by the adapter

<!-- A PLACEHOLDER WITH A JOB. The worker role docs carry generic checklists; any duty TRUE HERE AND NOWHERE ELSE goes in this
     section and the role docs point at it. Kinds: documents that move with a surface (a capability matrix, a changelog), a surface a
     drift guard checks (name the guard), project-specific evidence, the binding extra gate (what runs beyond a green suite, for which
     change class, against which target, authorised by whom), a privilege rule, structure a refactor must not tidy away, anything a
     reviewer here checks that one elsewhere would not. Each entry: the duty, who owes it (implementer / reviewer / both), and the
     guard that catches a miss, or "no guard, reviewer checks it". A kind with none says "this project declares none". -->

- **<Duty>** — owed by <implementer/reviewer/both>; caught by `<guard>` / *no guard, reviewer checks it*.

## Where the rest of the process lives

Closing a session, execution discipline, board moves and the Dev → QA handoff are, in
[`process/MANUAL.md`](process/MANUAL.md), § Session close ritual, § Execution discipline, § Kanban rules and § The Dev → QA handoff; every gate's contract is [`process/contracts/README.md`](process/contracts/README.md);
the doctrine is [`process/doctrine/`](process/doctrine/); hosting, starting from nothing and extraction are
[`process/GIT-HOSTING.md`](process/GIT-HOSTING.md), [`process/SEED.md`](process/SEED.md) and [`process/EXTRACTION.md`](process/EXTRACTION.md).
**Taking a newer kit:** run it when you hold the release, unless a leg is mid-card; then record the deferral as a work item, or
`./scripts/ask.sh` when unattended — never a question in your reply ([`process/contracts/kit-upgrade.md`](process/contracts/kit-upgrade.md) § 2;
how: [`process/KIT-RELEASE-NOTES.md`](process/KIT-RELEASE-NOTES.md) § How to upgrade an adopted project).
