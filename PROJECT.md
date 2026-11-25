<!-- KIT-CLASS: KIT — the project-facts sheet, blank. Fill every <angle-bracket>; delete a section
     only when you can say why this project does not have it. -->
<!-- KIT-DISPOSITION: FILL — not done until no <angle-bracket> blank remains (usage placeholders in a code sample are not blanks). -->
# PROJECT.md — <project name>

**One paragraph, in the present tense: what this project IS.** Not the roadmap, not the pitch —
the sentence a stranger needs before reading anything else. This file is the **project-specific
half** of the process: [`process/MANUAL.md`](process/MANUAL.md) holds the transferable half, and
[`AGENTS.md`](AGENTS.md) is the adapter that points at both — *on day one it is still the bootstrap
stub, and you replace it with your adapter at [`process/SEED.md`](process/SEED.md) step 5.* **Read
this file at the start of every session.**

## What <project name> is

- **The problem it solves:** <one or two sentences>
- **What it is NOT:** <the adjacent thing people will mistake it for — this line prevents scope creep>
- **Who consumes it:** <human users / a downstream service / a library consumer>
- **Public surface:** <the CLI, the API, the endpoints — what a consumer actually touches>

## Stack & run commands

| What | Command |
|---|---|
| First-time setup | `./setup.sh` |
| Run the tests | `<test command>` |
| Build / package | `<build command>` |
| Run it | `<run command>` |
| The whole gate, in order | `./scripts/verify.sh` |

- **Language / runtime:** `<name and version policy>`
- **Dependency policy:** `<e.g. no new runtime dependency without its own decision; state the
  narrow class, if any, that is exempt and why>`
- **What the tooling floor is:** `<the kit's core requires git + a POSIX shell; its optional
  extras — the Python hygiene instruments and the Node visual companion — are deletable and never
  gates, and a module you enable may need more (process/MODULES.md). Name anything else a contributor
  must have installed>`

> `./setup.sh`'s **kit half is real and working** in a fresh seed (git hooks, the board sanity
> check, the `.env` seed). Its **runtime half is a marked fill-in** — wire your language
> bootstrap there before the first issue, and put your test gate in `./scripts/verify.sh`, which
> `./scripts/finish-pr.sh` refuses to land without (an executable, committed runner); `setup.sh`
> only invokes it, so the gate has one definition.

## Build order — what is being built now, and what is deliberately not yet

> Role docs (`pm.md`, `dev.md`, `orchestrator.md`) read this section. Not a dated plan — what is
> in scope now.

**The current layer — what a new issue may be about:**

- <the surface or capability being built now>
- <the second, if there is one — keep this list short enough to be a filter>

**Deliberately NOT yet, and why:**

| Not yet | Why not, and what would change it |
|---|---|
| <thing> | <the condition that would pull it in — not a date> |

**Pulling something in means pushing something out.** Record the swap here when it happens; a layer
that only grows is not a filter and stops answering the question `pm.md` asks it.

*If your project genuinely has no ordering yet — day one, one surface, nothing deferred — write
that sentence here rather than leaving the section blank. A blank reads as unanswered; a sentence
reads as answered.*

## Quality bar

**What "good" means here, stated so a reviewer can apply it without asking.** Keep each line
checkable:

- <e.g. every public function has a test that pins its contract, not its implementation>
- <e.g. an error is loud: no silent fallback, no swallowed exception>
- <e.g. consumer-facing documentation is corrected in the SAME change as the surface it describes>
- <the drift guards you keep, if any — a document that must move when a surface moves>
- <how many times an item may come back from review before that is a splitting signal; the default is twice — [`process/doctrine/rigor-tiers.md`](process/doctrine/rigor-tiers.md)>

## Quality gates — and the contract each one implements

**Every row names its contract sheet.** The sheet states what must be TRUE; the command is *your*
implementation of it. Fill the command column; do not edit the sheet column — if a row has no
command yet, write `TODO` rather than deleting the row, so the gap stays visible.

**SOME ROWS ARE NOT BLANKS, AND THEY ARE MARKED SO.** If you run the shipped scripts, the verify
gate, the board mover, the configuration seam and the landing gate itself are reached by FIXED paths:
`finish-pr.sh` checks itself against the trunk's copy at its own path, preflights and invokes `scripts/verify.sh` by literal name — its own refusal says the executable
*"is never caller-chosen"* — and calls `move-issue.sh` the same way, and the minting scripts and
`archive.sh` source `scripts/config.sh`. A rename breaks every script that calls the old name, so these
rows record what the kit does rather than inviting a substitution. (The shipped scripts call one another
by name elsewhere too, so renaming any of them means editing its callers; the marked rows are the ones
the landing path or the minting scripts cannot run without.) What is still yours is what goes INSIDE them: the
gates `verify.sh` runs, the statuses your board carries, and the values `config.sh` holds.
Reimplementing the kit's scripts in another toolchain is the case where the names are yours again —
and then the contract sheet, not this row, is what you must satisfy.

| Gate | Your command | The contract it implements |
|---|---|---|
| The verify gate — one runner, all gates, deterministic order | `./scripts/verify.sh` — the NAME is fixed, the GATES inside it are yours | [`process/contracts/verify-gate.md`](process/contracts/verify-gate.md) |
| The landing gate — gate, squash, advance the board | `./scripts/finish-pr.sh ID` — the NAME is fixed (it checks itself against the trunk's `scripts/finish-pr.sh`) | [`process/contracts/landing-gate.md`](process/contracts/landing-gate.md) |
| The board mover — the ONE way status changes | `./scripts/move-issue.sh ID STATUS` — the NAME is fixed | [`process/contracts/board-mover.md`](process/contracts/board-mover.md) |
| Commit attribution — the write-time role guard | `<e.g. the commit-msg hook>` | [`process/contracts/commit-attribution.md`](process/contracts/commit-attribution.md) |
| Id minting — monotonic, collision-free | `<e.g. ./scripts/next-id.sh>` | [`process/contracts/id-minting.md`](process/contracts/id-minting.md) |
| Issue / requirement creation | `<e.g. ./scripts/new-issue.sh>` | [`process/contracts/issue-creation.md`](process/contracts/issue-creation.md) |
| The drift report | `<e.g. ./scripts/check-board.sh>` | [`process/contracts/drift-report.md`](process/contracts/drift-report.md) |
| The archive sweep | `<e.g. ./scripts/archive.sh --apply>` | [`process/contracts/archive-sweep.md`](process/contracts/archive-sweep.md) |
| The auxiliary trunk checkout | `<e.g. the kanban worktree>` | [`process/contracts/kanban-worktree.md`](process/contracts/kanban-worktree.md) |
| The release ritual | `<e.g. ./scripts/release.sh — or N/A with the reason if the project ships nothing>` | [`process/contracts/release-ritual.md`](process/contracts/release-ritual.md) |
| The configuration seam | `scripts/config.sh` — the NAME is fixed, the VALUES are yours | [`process/contracts/config-seam.md`](process/contracts/config-seam.md) |
| The initializer | `<e.g. ./scripts/kit-init.sh>` | [`process/contracts/initializer.md`](process/contracts/initializer.md) |
| The role gate | `<e.g. write .kit/session-role — one line, the role then its scope>` | [`process/contracts/role-gate.md`](process/contracts/role-gate.md) |
| Outbound notification (optional — silent when unconfigured) | `<e.g. ./scripts/notify.sh>` | [`process/contracts/notification.md`](process/contracts/notification.md) |
| The process self-test harness | `<e.g. ./scripts/test/run.sh>` | [`process/contracts/self-test-harness.md`](process/contracts/self-test-harness.md) |
| Liveness (i) — DURATION: is a long run still alive? | `<how a long run is watched, or N/A with the reason>` | [`process/contracts/liveness-watchdog.md`](process/contracts/liveness-watchdog.md) § 1a |
| Liveness (ii) — ABSENCE: has work stopped moving? **N/A is not a legal answer here** | `<what reads the remote's freshest ref, at what threshold, and who it reaches>` | [`process/contracts/liveness-watchdog.md`](process/contracts/liveness-watchdog.md) § 2a |
| The acceptance tier (a lens, never a gate — **no shipped implementation**) | `<how membership is marked in your runner — or "not adopted">` | [`process/contracts/acceptance-tier.md`](process/contracts/acceptance-tier.md) |
| Retention completeness (only if you retire documents under a ledger) | `<e.g. a pre-commit hook you write (the kit ships none) — or "N/A: park only">` | [`process/contracts/retention-completeness.md`](process/contracts/retention-completeness.md) |
| The progress record (optional — a no-op when its writer is absent, never a gate) | `<where transient progress records go — e.g. .progress-records/, or "not adopted">` | [`process/contracts/progress-record.md`](process/contracts/progress-record.md) |
| The kit upgrade — take a newer kit without overwriting local law | `<e.g. the new kit's scripts/kit-upgrade.sh --into .>` | [`process/contracts/kit-upgrade.md`](process/contracts/kit-upgrade.md) |
| The non-blocking ask — a question that returns | `<e.g. ./scripts/ask.sh>` | [`process/contracts/ask.md`](process/contracts/ask.md) |
| The model-provisioning seam — one pair per work class, everywhere it is written | `<e.g. ./scripts/set-models.sh>` | [`process/contracts/model-provisioning-seam.md`](process/contracts/model-provisioning-seam.md) |
| The unattended Stop hook (optional — launched only with the unattended profile) | `<e.g. the Stop hook in .claude/settings.unattended.json.example>` | [`process/contracts/stop-ask.md`](process/contracts/stop-ask.md) |
| The agent record — the QA verdict's (session, agent) is not the code's | `<e.g. the Bash hooks in .claude/settings.json.example; finish-pr.sh and subtask.sh read it>` | [`process/contracts/agent-record.md`](process/contracts/agent-record.md) |
| The module lifecycle — enable and disable an optional module without a hand edit | `./scripts/module.sh` | [`process/contracts/module-lifecycle.md`](process/contracts/module-lifecycle.md) |
| Packs — shipped files that leave the default unpack, put on disk and taken off again without a hand edit | `./scripts/pack.sh` | [`process/contracts/pack.md`](process/contracts/pack.md) |

<!-- KIT-MODULES:gates — an add-on's own gate table goes above this line, between its KIT-MODULE BEGIN and END marker lines; scripts/lib/marker-block.sh writes and removes it. Leave this line. -->

**One row per contract sheet — the whole of
[`process/contracts/`](process/contracts/README.md).** **The directory is the authority for the row
set, not this table:** if the kit you are running carries a sheet with no row here, add the row; if
a row here names a sheet your kit does not carry, delete that row and say so. A row you delete
because you have decided not to keep the *gate* is different — say why *in the row* rather than
removing it silently.

To prove every **contract-sheet** reference in this file resolves, and that no sheet is missing a
row, from the repository root. *It checks that class and no other:* command 1 greps only
`process/contracts/[a-z-]*\.md`, so this file's other references — the manual, the adapter, the
role docs — are outside it. Say what a check covers, or its green is read as covering everything:

```sh
# 1. every link points at a real sheet
grep -o 'process/contracts/[a-z-]*\.md' PROJECT.md | sort -u |
  while read -r p; do [ -f "$p" ] || echo "MISSING $p"; done
# 2. every sheet has a row in the gates table (a mention elsewhere in this file is not a row)
rows=$(awk '/^\| Gate \|/ { t=1 } t && !/^\|/ { t=0 } t' PROJECT.md)
for p in process/contracts/*.md; do
  case "$p" in */README.md) continue ;; esac
  printf '%s\n' "$rows" | grep -qF "$p)" || echo "UNROWED $p"
done
```

### The binding gate

<!-- The one check that CANNOT be skipped, and the one whose absence has burned you.
     A unit suite is blind to whatever it stubs; name the check that is not blind, and the
     conditions under which it is mandatory. -->

- **Always binding:** `<the gate command>` green.
- **Binding for <the risky class of change>:** `<the check that is not blind — e.g. a live
  round-trip against a disposable target, restored to baseline afterwards>`. The doctrine is
  [`process/doctrine/live-resources.md`](process/doctrine/live-resources.md).
- **Never:** <the thing that must never be the test target — e.g. a real customer record>.

## The pre-cut sweep's surface list

**`process/doctrine/fix-execution.md` § A.4b requires a pre-cut sweep** before a release: one
fresh-context checker per **consumer-facing surface**, verifying that surface's claims against the tree
as it stands. **The sheet deliberately does not supply the list — it is yours, and this is its home**,
because a list kept in a one-off planning document dies with that document.

**A COMMAND'S USAGE TEXT IS A SURFACE.** `--help` output, refusal messages and the remedies they
print are consumer-facing claims, they are the cheapest of all to falsify (run them), and they are
the ones a documentation-shaped surface list forgets — because they are not documents.

**Derive it from what a CONSUMER lands on, not from what you happen to edit.** That distinction is the
whole rule: scoping a sweep to *"the surfaces no diff touched"* sounds precise and inverts the risk,
because the edited set fills up with your highest-traffic documents and only ever grows.

| # | Surface | What a checker reads |
|---|---|---|
| 1 | `<your front door>` | `<fill: a path or glob for the files a newcomer opens first>` |
| 2 | `<your auto-loaded files>` | `<fill: a path or glob for whatever the harness reads at session start>` |
| 3 | `<add one row per surface>` | `<fill: a path or glob>` |

**Give each row a path expression, not a description.** A verdict is carried forward only while no file
its surface claims has changed; a row that names no paths cannot say which files those are, and its
surface is re-read in full on every sweep.

**Say, per row, whether it is one surface or one-per-file.** A directory of many small documents may be
one checker's job or many; the count changes the leg count, so **record which you chose rather than
leaving it to whoever dispatches.**

**§ A.4a is the other half and this list is not its job.** A.4a is per-change and one hop, searched by
**name** never by path. This list is only what the pre-cut sweep reads.

## Credential doctrine

<!-- Delete only if this project genuinely touches no secret. -->

- **Where credentials live:** `.env` at the repository root — **gitignored, never committed**.
  `.env.example` is the tracked template; copy it, fill it, never commit the copy.
- **Read vs write separation:** <which credential may mutate anything, and which may not — or, where your provider binds privilege to the account rather than to the token, that they cannot be separated, and where that open decision is recorded (`requirements/DECISIONS.md`, as a `D-NN`; ask it with `./scripts/ask.sh --decision D-NN`)>.
- **What a test may touch:** <the disposable target>; **never** <the real one>.
- **What the code may never do:** <e.g. request, widen or escalate a permission —
  a grant is a console action by a human>.

## Retained evidence

<!-- Delete only if you keep no evidence documents at all. Doctrine: process/doctrine/retention.md
     (park beats delete) and process/doctrine/staleness.md (the causing change pays the stamp). -->

- **Where evidence lives:** `<e.g. dev/, indexed by dev/README.md>`.
- **The rule:** **park beats delete** — when torn, park.
- **Retirement under a ledger:** `<the ledger path, or "not adopted — park only">`.

## Branching, trunk, and the board

- **Trunk:** `<trunk>` — kit-init stamps the trunk you name (the kit's default is `main`); a single trunk, **resolved and confirmed, never
  inferred**; it must equal `<remote>/HEAD`.
- **Work branches:** `<feature|fix|refactor>/<PREFIX>-NNN-<slug>` — **one branch per work item,
  never per role.**
- **What counts as CODE** (and therefore needs a branch): `<the globs — the same list as
  scripts/config.sh's CODE_GLOBS, which the pre-commit hook reads and which is the authority
  (process/EXTRACTION.md § 2.6)>`.
  Everything else — the board, the docs, this file — commits **direct to the trunk**.
  *(The rule: [`process/MANUAL.md` § The code-vs-metadata rule](process/MANUAL.md).)*
- **The remote may be local-only.** A bare repository on disk is a fully supported `origin`; see
  [`process/GIT-HOSTING.md`](process/GIT-HOSTING.md).

## Roles — active vs parked

| Role | Doc | Active here? | Why not (if parked) |
|---|---|---|---|
| PM | `.claude/roles/pm.md` | <yes/no> | <reason> |
| Dev | `.claude/roles/dev.md` | <yes/no> | <reason> |
| QA | `.claude/roles/qa.md` | <yes/no> | <reason> |
| Orchestrator | `.claude/roles/orchestrator.md` | <yes/no> | <reason> |
| Refactorer | `.claude/roles/refactorer.md` | <yes/no> | <reason> |
| Architect | `.claude/roles/architect.md` | <yes/no> | <reason> |
| UI-Designer | `.claude/roles/archive/ui-designer.md` | no (parked) | <reason — waking it is every step in the doc's § What this role needs before it can be woken, not a move> |
| <your own role> | `<doc>` | <yes/no> | — |

**The Refactorer and the files that serve it are optional** (`process/EXTRACTION.md` § The second axis): a project that removes them writes `no` and the reason on that row, and removes the Refactorer row from the ladder in `.claude/roles/orchestrator.md` (how `scripts/set-models.sh` reads the ladder: [`process/contracts/model-provisioning-seam.md`](process/contracts/model-provisioning-seam.md)).

**The role set is a configuration seam**, not prose (a role added after day one is a line in `process/ROLES`): whatever you decide here must match
the adapter's roles table ([`AGENTS.md`](AGENTS.md), from SEED step 5) and the role alternation your commit-attribution guard
enforces. *(Authority:
[`process/contracts/config-seam.md`](process/contracts/config-seam.md) and
[`process/contracts/commit-attribution.md`](process/contracts/commit-attribution.md).)*

## The active / dormant table

<!-- What is being worked on, and what is deliberately asleep. One line each; this is the table a
     returning reader checks before the board. Keep it to surfaces / feature areas, not issues —
     issues live on the board. -->

| Surface / area | State | Note |
|---|---|---|
| `<area>` | <active / dormant / parked> | <one line> |

## The kit, upstream

<!-- This project's relation to the kit it runs. "nobody" is a legal answer to a blank below, and
     a better one than a guess: a recipient nobody named is a recipient nobody will find. -->

- `kit-feedback: auto` — the kit's default, pre-filled: `auto` records kit findings in `process/KIT-FEEDBACK.md` at the capture moments without being asked; `manual` and `off` fire no capture moment, and `off` also says this project's findings are not meant for the kit; a missing line reads as `auto`, and nothing is ever sent automatically — `process/MANUAL.md` § Kit feedback.
- **Feedback is sent to:** `<who receives this project's process/KIT-FEEDBACK.md, and by what route — or "nobody: it stays here">`
- **Kit updates reach this project by:** `<who sends a newer kit version, and how — or "nobody: we check, on a named trigger">`
- **Taking one:** run it when you hold the release, unless a leg is mid-card; then record the deferral as a work item, or `./scripts/ask.sh` when unattended — never a question in your reply ([`process/contracts/kit-upgrade.md`](process/contracts/kit-upgrade.md) § 2). How: [`process/KIT-RELEASE-NOTES.md`](process/KIT-RELEASE-NOTES.md) § How to upgrade an adopted project — the new kit's `scripts/kit-upgrade.sh`, whose checklist carries whatever is deferred.

## Who answers when nobody is watching

<!-- The unattended principal. A session that hits a blocking question with no PM/human session
     reading works from this, not from a guess — `.claude/roles/dev.md` § Getting blocked and
     `process/doctrine/orchestration.md` § A.5's corollary both point here. Filling it is what
     makes `scripts/ask.sh` usable; leaving it blank is what `scripts/ask.sh` refuses on. -->

- **`principal:`** `<who answers when no PM/human session is watching — a name or role, not a script, or "nobody">`
- **Their channel:** `<the directory or file this project's questions go to, e.g. "dev/questions/">`

  *(A name or role, not a script, for `principal:` — or `nobody: an unattended session works
  from the recorded default and waits for the next human session`. A role names the SEAT that
  wakes to answer, distinct from whichever seat is asking — `scripts/ask.sh` refuses when the
  two are the same (`PM`, `the PM role` and `The PM seat` all name the PM seat). The channel is where
  `scripts/ask.sh` writes and nowhere else, a path inside the repository — e.g. `dev/questions/`,
  one dated file per question, or a file, which each question is appended to; a file channel is
  not reconciled by `./scripts/check-board.sh`, which cannot tie an answer in it to one question,
  so prefer the directory. Fill either line inside backticks or not — both
  are read the same way. The principal answers by adding an `**Answer` block at the end of the question file; the
  first seat that reads it lands the file, and the Orchestrator reconciles it — [`process/contracts/ask.md`](process/contracts/ask.md) § 5.)*
