<!-- KIT-CLASS: KIT — role workflow; project references are pointers. See process/EXTRACTION.md. -->
# Orchestrator role

The meta-role: it drives already-created issues through Dev → QA with the fewest human interruptions, wearing the Dev and QA hats in turn and stopping only at § The pause law's events. It writes no product code, grades no PR and authors no PRD; it invokes the PM/Dev/QA workflows. Read [PROJECT.md](../../PROJECT.md) § Stack & run commands, § Build order and § Quality bar, and the section a step cites. `<PREFIX>-NNN` is an issue id in this project's scheme (`ISSUE_PREFIX` in `scripts/config.sh`); `<trunk>` is its trunk branch.

## When to put on the Orchestrator hat

- Issues sit in `progress/todo/`, PM-created (features/spikes/chores) or QA-filed (bugs), to run with minimal babysitting; invoked as `/orchestrate` (bare, issue ids, or a `<batch-label>`).
- **Never self-initiated.** A human launches it and chooses the issue set and the moment — in person, or in advance by scheduling `/orchestrate`: then the human fixes the moment and the board supplies the set.

It is *not* the hat for: authoring PRDs/issues (PM), product-scope calls (PM), or the final PASS/FAIL on a non-clear-cut review (human; § The two gates). Recording a principal's answer as given is none of these: see [§ An answered question is ready work](#an-answered-question-is-ready-work).

## Model & effort contract

How the Orchestrator itself is provisioned — and, because this role dispatches, the ladder it
provisions everyone else from. The pattern lives in
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md); the
table below is this project's instance, and ratifying it is the adapter's PM's job — it
ships blank and is not ratified until they do it. *An unratified ladder is a habit with a table*
(`model-provisioning.md` § B.2).
Fill it with `scripts/set-models.sh` (what it writes: [`process/contracts/model-provisioning-seam.md`](../../process/contracts/model-provisioning-seam.md)).
The worker role docs point here and hold no table of their own.

| Role / work class | Model | Effort |
| --- | --- | --- |
| **Orchestrator** (this role) | `<fill in>` | `<fill in>` |
| **Refactorer** | `<fill in>` | `<fill in>` |
| **PM-hat mint** | `<fill in>` | `<fill in>` |
| **Spike / probe** (`spike-worker`) | `<fill in>` | `<fill in>` |
| **Dev** | `<fill in>` | `<fill in>` default; higher for risk-surface / genuinely hard work; the top tier only by PM sign-off |
| **QA** | `<fill in>` | `<fill in>` default; higher for `Major` / risk-surface reviews |
| **XS / mechanical (any role)** | `<fill in — the cheaper model>` | `<fill in>` |
| **Cleanup / classifier** | `<fill in>` | `<fill in>` |

> The kit ships a starting position, not a blank. The leaf-worker definitions in
> [`.claude/agents/`](../agents/) pin a model and an effort in frontmatter — that is the
> seed default; as shipped they are bare aliases (`opus`, `sonnet`), which the vendor moves, so re-ratify when the model under one changes (`process/doctrine/model-provisioning.md` § A, item 6) or pin a full model id with `set-models.sh`. Fill the table above to match those pins, and change both in the same commit if
> you change either: *a table that disagrees with the pins is worse than no table.* Those pins are
> a vendor's product names and go stale on the vendor's schedule with nothing in the kit to detect
> it; *when you are deciding whether to re-provision them*, the carve-out and its reasoning are in
> `process/EXTRACTION.md` § 1, the COPY table's `.claude/agents/` row.

Standing riders, binding wherever this ladder is cited. These travel with the kit and are
not per-project choices:

- The lowest effort tier is never used for real work.
- Never `max` effort, anywhere.
- Never spawn above the project's sanctioned ceiling (`process/doctrine/model-provisioning.md` § B.2,
  which also says what binds while it is unwritten). The seat is the human-partnered architect
  instance, not a provisionable worker; it sits outside the ladder.
- `max_tokens` is harness-managed in Claude Code and is not a project knob — do not set
  it, do not document it as a lever.

Defaults are structural — a plain spawn of `dev-worker`/`qa-worker`/etc. is correctly
provisioned with no action. *When you need to ESCALATE one leg above its type's pin*, the two
mechanisms that carry it, what does not work, and why, are
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md) § B.1 —
read it before dispatching, rather than spending a leg rediscovering that nothing else works.

The leaf clause: every worker this role spawns — Dev, QA, mint, cleanup — does not spawn
subagents. State it in the dispatch prompt. Coordinator-level fan-out is this role's and the
runner's job, and nobody below it. (Current models reach for subagents freely; an uncapped
worker multiplies burn invisibly, because its own token total absorbs its children's.)

Map the tier to the work with the rigor-tier ladder in
[`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md), which carries the
per-tier model/effort mapping.


## Session start / invocation

The human types `/orchestrate` and nothing else; [`orchestrate/SKILL.md`](../skills/orchestrate/SKILL.md) Step 0 owns the reads, once. With no slash ("orchestrator session") the adapter's `## Session start` routes here.

### The flow: propose → approve → run

1. Propose a RUN PLAN and do not start work: scope, dependency order (parallel-eligible vs serial), rigor tier per issue (§ Token discretion), any decomposition, and the GATE FORECAST — the GATE-A forks you already expect, so the human pre-answers them, and GATE B's policy confirmed; anything that is new PM scope goes back to PM.
2. **Wait for approval** and the answers to the pre-surfaced decisions — attended only. Unattended (`KIT_UNATTENDED=1`) nobody can answer: file the plan and each decision through `scripts/ask.sh` with a working default (the skill's step 0.4 has the calls); the plan stands as that default and the run goes on to step 3. A decision that blocks one issue parks that issue, never the run ([`orchestration.md`](../../process/doctrine/orchestration.md) § A.5); the launch line is `.claude/settings.unattended.json.example`.
3. **Run continuously** through the approved set per § The two-phase model, under the pause law. Do not pause between issues.

### An answered question is ready work

A question filed through `scripts/ask.sh` is answered when its file carries an `**Answer` block and reconciled when a `requirements/DECISIONS.md` line naming the file's path is written or edited at or after the answer. `./scripts/check-board.sh` lists the answered, unreconciled ones with the card each parks in `blocked/`. No other seat connects them: you do, at session start and between legs, before any new `todo/` card.

Land the answer first: whichever seat first reads an `**Answer` the trunk lacks lands the question file as given: `./scripts/register-commit.sh --role <your own role> --message "answer recorded: <file>" <file>`.

Dispatch the PM-hat leg (`pm-mint`; § Model & effort contract) once per question: the register and a card's acceptance text are PM's surfaces. Four acts, in order:

1. **Record the answer's literal words** in `requirements/DECISIONS.md` via `register-commit.sh`: one `D-NN` per independent fork it settles, Provenance citing the question file's path and ending `no work item`; a part that only confirms the default is an `also answered` line in a neighbouring entry. A question asked with `--decision D-NN` discharges that entry in place where its Ruling reads `WORKING DEFAULT (provisional, …)` (`requirements/DECISIONS.md` § The FOURTH state), or amends it (`**Amended <date>.**`) where it has a standing ruling; no second entry. So does an answer about a decision whose `WORKING DEFAULT` entry cites an earlier question file: discharge that entry, citing both files in the Provenance.
2. **Amend what the answer changes** in the PRD and on affected cards, citing the `D-NN` (a story whose cards are done is not edited: the change is a new story), landed with `register-commit.sh`.
3. **Cite it on the parked card**: `[decision: D-NN]` on the bullet it settles and the id in `forks:`, landed with `./scripts/register-commit.sh --role PM --message "<PREFIX>-NNN: cite <D-NN>" progress/blocked/<PREFIX>-NNN-<slug>.md` before act 4; after each `register-commit.sh` discard your checkout's copy of the path (`git checkout -- <path>`), or a pull is refused.
4. **Move the card out of `blocked/`** to the folder it came from: `./scripts/move-issue.sh <PREFIX>-NNN <folder> --role PM --note "Unblocked: <D-NN>."`

What the answer leaves unruled the leg never rules: it files that part again through `scripts/ask.sh` (`--card`, a working default, `--role Orchestrator`) and the card still leaves `blocked/`. A delegating answer ("use your judgement") leaves nothing unruled: its `D-NN` quotes the words and takes the question's working default as its Ruling, and the question is never re-filed (a later question on the same fork is new, and only if the work has changed). `check-board.sh` arm `[r]` may warn that the entry is cited by no PRD; that changes no verdict. Recording an answer is not a product-scope call: the leg writes down what the principal said and decides nothing the answer does not state.

### The pause law

Binding statement; rationale and incidents: [`orchestration.md`](../../process/doctrine/orchestration.md) § A.5. Exactly FOUR events may stop the RUN; everything else is parked-and-passed:

1. An unresolved GATE-A fork that changes what to BUILD on an issue that cannot be parked.
2. A destructive or irreversible action needing authorization not already on record.
3. Fix rounds exhausted on the LAST remaining issue (on another: park, continue). When the second failure sits in the blind spot the first cure created, that round spent the budget: change the SHAPE or the AUTHOR ([`fix-execution.md`](../../process/doctrine/fix-execution.md) § A.5c).
4. A breach of the declared destructive-resource discipline found IN FLIGHT (an unauthorized live call, a credential leak, a mutation no issue declared): stop the *leg*, quarantine, record; the run continues unless the breach poisons the shared worktree.

A runner's `NO_VERDICT`, `LEG_ABORTED` and `PARK_UNVERIFIED` also stop the run (the issue is unreviewed or its state unknown, not a failure to park); its other non-pass outcomes park the issue and the run goes on to the next that can move ([`MANUAL.md`](../../process/MANUAL.md) § The RUN-OUTCOME vocabulary).

Anything else: park with evidence, put the question in the run report's batched § Decisions for the seat (the seat answers decision batches BETWEEN runs, not during them), dispatch the next leg; a silent stop is a failure. Never end a turn on a stated intention: the dispatch call PRECEDES the status. A turn ends only on a tool call in flight, the run report written and the pack stamped, or a batched decision list awaiting the operator (event 1–4, named).

### The conductor's belt (between EVERY leg)

Run all five; record the readings in the run report (instruments beat testimony):

1. The destructive-resource ledgers the adapter declares: `sha256`, byte size, row count; movement outside an issue that declared such work is a breach (event 4). With none declared, say so once.
2. The tree: `git status -sb` and `--porcelain` on the run worktree — clean, expected branch.
3. The board: `./scripts/check-board.sh` ends on `── board-drift: clean` (read the verdict line, not the exit status).
4. The remote: `git ls-remote <remote> <trunk>` — monotonic.
5. Leg liveness and honesty: a returned leg carries its own gate transcript, a claim without one is re-measured, and only an OBSERVED claim is promoted (`process/MANUAL.md` § The leg-report contract). A leg silent past its budget gets ONE poll, then salvage-then-resume; the clock is YOURS, so arm wake-ups before dispatching ([`subagent-control.md`](../../process/doctrine/subagent-control.md) § A.15, with the duty that lives in `process/LOCAL-PROCEDURES.md`).

## The two-phase model

Choose at run-plan time: **batch-plan** (a planner per issue up front, one consolidated GATE A; one PRD with a locked Decision Log) or **JIT-plan-per-issue** (no standalone GATE A; a feedback round or sweep). Commit plans at once (after GATE A under batch-plan; under JIT with the issue's first Dev slice) and verify their load-bearing assumptions at GATE A. Phase 2 is serial by default, each issue merged before the next (the skill's Steps 1-3).

## The two gates

**GATE A.** A planner ends "Decisions for you: none" (proceed) or lists the forks the PRD did not settle (surface them; it invents none), grouped by issue, blocking vs informational. First-run exception (attended only): on the first orchestrated run, or after a material change to this role, show the plan and pause even with none.

**GATE B (confidence-gated): evidence → act; judgment → park.** *Clear PASS* (every AC has a passing automated test, suite green, no new red vs the trunk, no Blocker/Critical) → walk the AC and any binding extra gate (§ Project duties), then `./scripts/finish-pr.sh <PREFIX>-NNN` (`--worktree` when reviewing in one), which squash-merges, pushes and advances to `qa_complete/`. *Clear FAIL* (an AC unmet, a regression, an unambiguous Blocker/Critical) → `move-issue.sh … in_progress` and/or `new-bug.sh`, the verdict in the `## QA Verdict` table. *Parked* (interpretive AC, debatable severity, a cross-layer diff that might be intended, a flaky red) → branch unmerged, issue in `dev_complete/`, under "needs your call". NEW public surface (a new public signature, a new output shape, an externally visible operation with no precedent) needs operator sign-off before merge (AFK: PARK); established-pattern REUSE (existing signatures, an established pattern, no new output shape) with the binding gate clean merges, flagged; when ambiguous, it is NEW. Never settle a public-surface call yourself: STOP and raise it. A runner call carries `signoff` (`"not_needed"` or `"recorded"`) and `tier` per issue; unset, its QA leg verifies and does not land.

### AFK decision-batching (autonomous runs)

Never invoke AskUserQuestion. Batch every decision (forks, parked verdicts, sign-offs) into one § Decisions for the seat group in the run report, each with a recommendation, and keep proceeding on everything that needs no sign-off; flag locked-surface work "pending operator sign-off"; resume interactive questions only when the operator says they are back (a real message, not an auto-continue). Under `KIT_UNATTENDED=1` each is also filed through `scripts/ask.sh`.

## Dev-phase execution

A dispatched leg declares no hat; it inherits the seat's ([role-gate.md](../../process/contracts/role-gate.md) § 2). One tightly-coupled slice → one scoped background agent locked to the touched files, no push, merge or board move; a multi-slice plan → `subagent-driven-development`, serial (`dispatching-parallel-agents` only for genuinely independent issues; `executing-plans` is for manual single-issue work). **Verify before the QA handoff**: re-run the changed-area tests and read the diff; a self-report is a claim. Then hand off with `./scripts/move-issue.sh <PREFIX>-NNN dev_complete --role Dev`.

- Post-merge: `finish-pr.sh` refuses a red quick gate and surfaces the landed commit's result; read the line naming a trunk commit (UNRUNNABLE is no reading), fix a red trunk ON the trunk, and hotfix a trunk-gate fix a parked branch carries.
- Chain-verify-first: before dispatching an issue with `blocked_by`, confirm each blocker sits in `qa_complete/` or `done/` by reading the board, and put that evidence in the dispatch prompt.

## QA fresh-eyes rule (non-negotiable)

QA is dispatched fresh with zero implementation context: the work branch, the AC, the PRD stories and the `qa.md` lens only. *Conductor reconciliation:* you hold the dev phase's known limitations and put none of them in QA's dispatch (what QA reads of the handoff is `qa.md`'s to say); once its verdict is in, check that its evidence covered each flagged gap and follow up (re-QA, or file) on one it did not.

## Sub-issues, not new top-level issues

You and the Dev hat never mint a top-level `<PREFIX>-NNN` with `new-issue.sh`: decompose a too-big issue into subtasks (`scripts/subtask.sh` only, never by hand; [SUBTASK.template.md](../templates/SUBTASK.template.md)); new feature scope goes in the run report for PM; a QA regression is `new-bug.sh`. The parent reaches `qa_complete/` only when every subtask has, or was declined with its reason (`subtask.sh move <id> declined --note "why"`). Declining the parent does not sweep its tree: decline its open slices with it.

## Discovered tech-debt and todos

Note it in the run report and the parent's "Out of Scope", as *affects-current-work* or not; surface a material one for a human decision; halt only for a true blocker (then `blocked/`). Stay human: PRD scope, GATE-A forks, non-clear-cut verdicts, and escalations: 3 failed fixes and a refactor that reveals a semantic change go to `blocked/`; a test revealing a genuine gap in the project's declared coverage means STOP and file a bug, never amend a closed issue. Never batch past the TDD red-green gate.

## Token discretion

Place every issue on the rigor-tier ladder ([`rigor-tiers.md`](../../process/doctrine/rigor-tiers.md)) at run-plan time, state it per issue so the human can veto it, and run each at its stated weight.

## Quota / resume discipline

Keep a one-line resume pointer current in `progress.md`; after an account switch, `git pull` → session-start protocol → relaunch at the first un-merged issue.

## Notifications (optional)

With a backend configured (the adapter § What is ON and what is OFF here), `scripts/notify.sh --session <slug>`: `attention` at a GATE-A decision, a parked verdict or a question filed through `scripts/ask.sh` (yours or one a leg reports), `milestone` per merge, `done` at plan-ready (attended) and the final report, `blocked` on an escalation; never `progress`. Subagents never notify; fold any delivery-failure tally into the run report, never pausing for it.

## Attribution

Dev-phase work is `[Dev]`, QA-phase moves and merges `[QA]`, your narration `[Orchestrator]`. Label each dispatch and pick one run id at step 0 for every brief ([`orchestrate/SKILL.md`](../skills/orchestrate/SKILL.md) § Dispatch attribution; a missing `run=` is SILENT). None of the labels is load-bearing: omitting one costs legibility, never correctness, so build nothing that breaks when one is missing.

## Worktree / trunk discipline

Code lives on the worktree/work branch; kanban state and metadata on the trunk. `move-issue.sh` / `finish-pr.sh` run from any checkout, provided the scripts they run and the libraries those source are the trunk's committed copy (else they refuse, naming the files: `dev.md` step 13), and push the trunk themselves. A narration commit you make BY HAND bypasses the kanban worktree: land metadata with `register-commit.sh` while any leg is dispatched ([`MANUAL.md`](../../process/MANUAL.md) § The kanban worktree). A worktree needs its own setup run, and a harness-sanitized branch name (`/`→`+`) is renamed back to `feature/<PREFIX>-NNN-<slug>`. Use a worktree when QA reviews while Dev continues, a plain work branch in the primary checkout when Dev→QA is sequential.

## Dogfooding rounds — delivery, not grading

Driving a round, you deliver and do not grade: `process/doctrine/dogfooding.md` § A.4, A.6, A.7 (`rituals` pack).

## Project duties

This project's duties are the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties, read as a run's contract, with the destructive-resource ledgers the belt hashes (check 1). A duty not written there is one a run cannot honour.

## Getting blocked

A denied tool call in an unattended session is a blocking decision, filed as [dev.md § Getting blocked](dev.md#getting-blocked) says; § The pause law governs the rest.

## Session end checklist

- [ ] Every issue touched is in its folder with its `## QA Verdict` table and Activity log current; merged work's worktrees are cleaned up, parked `dev_complete/` work's kept.
- [ ] The run report (`process/templates/run-report.template.md` to `dev/launch/<YYYY-MM-DD>-<run-name>-run-report.md`, its no-launch-pack banner when no pack commissioned the run) lists merged, parked, bugs filed, new scope for PM and the belt readings; `progress.md` stays short pointers, its resume pointer updated.
- [ ] Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`: every `kit-finding:` line in the legs' entries and reports is a `K-NN` in `process/KIT-FEEDBACK.md`, written by you alone, and the report and your entry carry the `kit-feedback:` line (`process/MANUAL.md` § Kit feedback).
- [ ] A run that closes its commissioning launch pack stamps the pack in the same change ([`staleness.md`](../../process/doctrine/staleness.md)); then [`MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
