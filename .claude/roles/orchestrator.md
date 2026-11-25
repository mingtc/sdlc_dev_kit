<!-- KIT-CLASS: KIT — role workflow; project references are pointers. See process/EXTRACTION.md. -->
# Orchestrator role

The **meta-role**. It does not write product code, grade PRs, or author PRDs itself —
it **drives a set of already-created issues through the Dev → QA lifecycle with the
fewest human interruptions**, wearing the Dev and QA hats in turn and stopping only at
the gates the human actually values. Read [PROJECT.md](../../PROJECT.md) first for
project-specific context (stack, quality bar, build order, run commands).

This role exists to remove the *inter-stage human relay* that the per-session,
paste-a-session-start-phrase model imposes — a cold-start agent and a human relay at every
stage collapse to **one conversation that carries state across stages and stops only at the
events in § The pause law**, batching the rest into the run report. It sits *above* PM/Dev/QA; it invokes their workflows, it does not replace
them.

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the Orchestrator hat

- A set of issues sits in `progress/todo/`, already PM-created (features/spikes/chores)
  or QA-filed (bugs), and you want them run with minimal babysitting.
- Invoked via the `/orchestrate` skill: `/orchestrate <PREFIX>-029` (one issue) or
  `/orchestrate <PREFIX>-029 <PREFIX>-030 <PREFIX>-031` / `/orchestrate <batch-label>` (a batch).
- **Never self-initiated.** A human launches it. The human chooses
  the issue set and the moment — in person, or in advance by scheduling `/orchestrate`: when it
  is scheduled in advance, the human fixes the moment and the board supplies the set.

It is *not* the hat for: authoring PRDs/issues (PM), making product-scope calls (PM),
or rendering the final PASS/FAIL judgment on a non-clear-cut review (stays human — see
Gates). Recording a principal's answer as given is none of these: see
[§ An answered question is ready work](#an-answered-question-is-ready-work).

## Model & effort contract

How the Orchestrator itself is provisioned — and, because this role dispatches, the ladder it
provisions everyone else from. The **pattern** (why a ladder exists at all, and the two
mechanisms that carry an escalation) lives in
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md); the
table below is this project's **instance**, and **ratifying it is the adapter's PM's job — it
ships blank and is not ratified until they do it.** *An unratified ladder is a habit with a table*
(`model-provisioning.md` § B.2).
Fill it with `scripts/set-models.sh` (what it writes: [`process/contracts/model-provisioning-seam.md`](../../process/contracts/model-provisioning-seam.md));
the per-role tables in the role docs are hand-kept to match.

| Role / work class | Model | Effort |
| --- | --- | --- |
| **Orchestrator** (this role) | `<fill in>` | `<fill in>` |
| **Refactorer** | `<fill in>` | `<fill in>` |
| **PM-hat mint** | `<fill in>` | `<fill in>` |
| **Spike / probe** (`spike-worker`) | `<fill in>` | `<fill in>` |
| **Dev** | `<fill in>` | `<fill in>` default; higher for risk-surface / genuinely hard work; the top tier **only by PM sign-off** |
| **QA** | `<fill in>` | `<fill in>` default; higher for `Major` / risk-surface reviews |
| **XS / mechanical (any role)** | `<fill in — the cheaper model>` | `<fill in>` |
| **Cleanup / classifier** | `<fill in>` | `<fill in>` |

> **The kit ships a starting position, not a blank.** The leaf-worker definitions in
> [`.claude/agents/`](../agents/) already pin a model and an effort in frontmatter — that is the
> seed default. Fill the table above to match those pins, and change both in the same commit if
> you change either: *a table that disagrees with the pins is worse than no table.* Those pins are
> a vendor's product names and go stale on the vendor's schedule with nothing in the kit to detect
> it; *when you are deciding whether to re-provision them*, the carve-out and its reasoning are in
> `process/EXTRACTION.md` § 1, the COPY table's `.claude/agents/` row.

**Standing riders, binding wherever this ladder is cited.** These travel with the kit and are
not per-project choices:

- **The lowest effort tier is never used** for real work.
- **Never `max` effort, anywhere.**
- **Never spawn above the project's sanctioned ceiling** (`process/doctrine/model-provisioning.md` § B.2,
  which also says what binds while it is unwritten). The seat is the human-partnered architect
  instance, not a provisionable worker; it sits **outside the ladder**.
- `max_tokens` is **harness-managed in Claude Code and is not a project knob** — do not set
  it, do not document it as a lever.

**Defaults are structural — a plain spawn of `dev-worker`/`qa-worker`/etc. is correctly
provisioned with no action.** *When you need to ESCALATE one leg above its type's pin*, the two
mechanisms that carry it, what does **not** work, and why, are
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md) § B.1 —
read it before dispatching, rather than spending a leg rediscovering that nothing else works.

**The leaf clause: every worker this role spawns — Dev, QA, mint, cleanup — does not spawn
subagents.** State it in the dispatch prompt. Coordinator-level fan-out is this role's and the
runner's job, and nobody below it. (Current models reach for subagents freely; an uncapped
worker multiplies burn invisibly, because its own token total absorbs its children's.)

Map the tier to the work with the rigor-tier ladder in
[`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md), which carries the
per-tier model/effort mapping.

## Session start / invocation

**What the human types to start: `/orchestrate`** — nothing else. There is no prompt to
paste; the skill loads this role doc and drives the flow below. Variants:

- `/orchestrate` — bare: **study the board and propose a run plan** (the usual entry).
- `/orchestrate <PREFIX>-030` / `/orchestrate <PREFIX>-031 <PREFIX>-032` — target a specific
  issue or set (still proposes a run plan first).

(Equivalent no-slash path: the human says "orchestrator session," and the adapter's
session-start protocol routes here — read PROJECT.md, check the board, pick this hat, then
read this doc and follow this flow.)

### Read order — skip what's already in context

The adapter (`AGENTS.md`) is **auto-loaded at session start** (its session-start protocol is
what routed you here). **Do not re-read it.** The skill is the single driver of the remaining
reads, so they happen exactly once — read only what is **not yet in context**:

1. This role doc (`.claude/roles/orchestrator.md`).
2. `PROJECT.md` — quality bar, stack, build order, run commands.
3. The **repo-local worker memory index**, if the project keeps one (plus any memory file the
   index flags as relevant). Repo-local by design, so it resolves on a fresh clone; the
   architect seat's own memory is a SEPARATE, harness-provided store and is not a worker read.
4. `progress.md` — recent entries; honor any resume pointer.
5. `ls $(ls -d progress/*/ | grep -v -e /done/ -e /declined/ -e /history/)` — the board, including
   any in-flight decomposition (`progress/subtasks/`).
   **`done/` and `declined/` are left out deliberately — both are terminal, and nothing in
   either is runnable.** You land PASSes in `qa_complete/` via the landing script as usual;
   `archive.sh` sweeps to `done/` later. **Declining is PM's call, never yours**: an issue you
   cannot run is parked in `blocked/` with the evidence, and PM decides whether it dies.

This guard is deliberate: the adapter's protocol and this doc both list project reads; without
it an agent re-reads files it already has. One driver, one pass, skip the loaded.

### The flow: propose → approve → run

1. **Propose a RUN PLAN — do NOT start work yet.** Give the human:
   - **Scope** — which `todo/` issues are runnable now (unblocked; PM/QA-created) and which to
     run this session.
   - **Order** — dependency-sorted from `blocks`/`blocked_by`; mark independent
     (parallel-eligible) vs must-be-serial.
   - **Rigor per issue** — heavy (schema/API/logic) vs light (seed/chore), per § Token discretion.
   - **Decomposition** — any issue too big for one clean PR → the subtask split.
   - **GATE FORECAST** (the point of proposing): per issue, predict where you'll stop —
     - *GATE A*: forks you already expect the PRD/Decision-Log won't settle. Surface them
       **now** so the human pre-answers and the run doesn't stop mid-flight.
     - *GATE B*: confirm the policy — act on clear-cut, park uncertain.
   - **Hand-back** — anything that's actually new PM scope, not orchestratable.
2. **Wait for approval** + the human's answers to any pre-surfaced decisions — attended only.
   **Unattended (`KIT_UNATTENDED=1`) there is nobody to wait for:** the plan and each
   pre-surfaced decision are filed through `scripts/ask.sh` with a working default (the
   skill's step 0.4 has the calls), the plan stands as that recorded default, and the run
   goes on to step 3. A decision that blocks one issue parks that issue, never the run
   ([`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5's
   unattended corollary); the launch line is in `.claude/settings.unattended.json.example`.
3. **Run continuously** through the approved set per § The two-phase model, under **the pause
   law** below. Do not pause between issues.

### An answered question is ready work

A question filed through `scripts/ask.sh` is **answered** when its file carries an `**Answer` block
and **reconciled** when a `requirements/DECISIONS.md` line naming the file's path is written or edited at or after the answer.
`./scripts/check-board.sh` lists the ones answered and not reconciled, each with the card it
parks, and the ones whose `**Answer` only this checkout holds (`answered but not on <remote>/<trunk>`).
A card sits in `blocked/` on the question, the principal's answer sits in the file, and
no other seat is woken to connect them: **you do, at session start and between legs, before any
new `todo/` card.**

**Land the answer first.** The principal answers by editing the question file, and nothing commits that
edit. Whichever seat first reads an `**Answer` in its checkout that the trunk lacks lands the question
file, as given, before anything cites it: `./scripts/register-commit.sh --role <your own role> --message
"answer recorded: <file>" <file>`. That is you when `check-board.sh` lists it, and the PM-hat leg when it
finds one in the checkout it works from. The commit carries the landing seat's tag, not the principal's, so the
log names who landed the record. `register-commit.sh` refuses a register entry that cites
an answer the trunk lacks.

Dispatch the **PM-hat leg** (the `pm-mint` worker; its row is **PM-hat mint** in § Model & effort
contract) once per question. You dispatch it rather than doing the acts yourself: the register
and a card's acceptance text are PM's surfaces. The leg is **bounded to four acts**, in this order:

1. Record the answer's literal words in `requirements/DECISIONS.md`, committed with
   `./scripts/register-commit.sh`: **one `D-NN` per independent fork the answer settles**, each
   Provenance citing the question file's path and ending `no work item` (the register has the entry's
   shape). A part of the answer that only confirms the default or restates a fact earns a line in the
   Provenance of the entry beside it (`also answered`), not an entry. **A question asked with
   `--decision D-NN` is the exception:** where that entry's Ruling reads `WORKING DEFAULT (provisional,
   …, <question file>)`, discharge THAT entry in place (`requirements/DECISIONS.md` § The FOURTH
   state) — the Ruling takes the answer's words and the token comes off, the Provenance cites the
   question file's path — and mint no second `D-NN` beside it. Where it has a standing ruling, amend
   THAT entry in place (`**Amended <date>.**`) with the answer's words, again minting no second live
   entry; a delegating answer leaves the standing ruling in force, and the entry's Provenance gains a
   line citing the question file.
2. **Amend what the answer changes.** Where the answer states a requirement change — a fact, not a
   fork (`requirements/DECISIONS.md` § Which decisions live HERE) — record it as the answer states it in
   the PRD and on the affected cards, citing the `D-NN` on the changed bullet. On a PRD, a story whose
   cards are done is not edited: the change becomes a new story.
3. Edit the card the question parks to cite it: `[decision: D-NN]` on the bullet it settles (the
   new id, or the discharged one), and the id in the card's `forks:`. Land the edit with
   `./scripts/register-commit.sh --role PM --message "<PREFIX>-NNN: cite <D-NN>" progress/blocked/<PREFIX>-NNN-<slug>.md`
   before act 4: the card is metadata on the trunk and the move re-derives the file there, so an
   edit left in your own checkout is stranded (land act 2's edits the same way). After each
   `register-commit.sh` above, discard your checkout's copy of the path (`git checkout -- <path>`;
   delete it if untracked), or a pull is refused for it.
4. Move that card out of `blocked/` to the folder it came from
   (`./scripts/move-issue.sh <PREFIX>-NNN <folder> --role PM --note "Unblocked: <D-NN>."`).

**Anything the answer leaves unruled the leg never rules.** It files that part again through
`scripts/ask.sh` — `--card` on the same card, a working default, `--role Orchestrator` (the
dispatching seat; never the declared principal's role, which `ask.sh` refuses) — and the card still
leaves `blocked/`, now working under that default.

**A delegating answer ("I don't know — use your judgement") leaves nothing unruled, so it is the
exception to that re-filing:** it is a ruling, and the leg records it like any other answer. Its
`D-NN` quotes the principal's words, takes the question's recorded working default as its Ruling
(adopted because the principal delegated; an entry discharged in place drops its token and keeps the
default), and cites the question file in Provenance; the card cites it on its bullet and moves on. The same question is never re-filed; a later question about the same
fork is a new question, and only if the work has changed.

**`check-board.sh` arm `[r]` may warn that the recorded entry is cited by no PRD.** The warning is
expected and changes no verdict: the leg leaves the entry's words as the principal said them, and the
PM later cites the entry from the PRD it constrains or marks it `[cross-cutting]`.

**Recording an answer is not a product-scope call.** The principal made the call; the leg writes down
what was said, in their words, and decides nothing the answer does not state. That is why this
leg is not covered by "not the hat for … product-scope calls" above.

### The pause law

**This section is the binding statement; its rationale and the incidents that earned it are
[`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5.**

**Exactly FOUR events may stop the RUN.** Everything else is parked-and-passed:

1. An **unresolved GATE-A fork** that changes what to BUILD **on an issue that cannot be
   parked** (if it can be parked, park it and continue to the next issue).
2. A **destructive or irreversible action** needing authorization not already on record.
3. **Fix rounds exhausted on the LAST remaining issue** (on any other issue: park with
   evidence, continue). *When the second failure sits in the blind spot the first cure
   created*, the budget is spent by that one round — change the SHAPE or the AUTHOR, never
   grant another and never escalate to compensate
   ([`process/doctrine/fix-execution.md`](../../process/doctrine/fix-execution.md) § A.5c,
   which also tells a cure-shaped failure from an ordinary one).
4. A **breach of the project's declared destructive-resource discipline discovered IN
   FLIGHT** — an unauthorized live/destructive call, a credential leak, a mutation of a
   resource no issue declared. Stop the *leg*, quarantine, record; the run itself continues
   serially unless the breach poisons the shared worktree.

**A problem that is not one of these four is NOT a stop.** Park the item with evidence, add
the question to the run report's batched **§ Decisions for the seat**, and dispatch the next
leg — the seat answers decision batches BETWEEN runs, not during them. **A silent stop is a
failure mode equal to improvising:** stopping without a park note and a next dispatch is a
failure in its own right.

**Never end a turn on a stated intention, and the form of the rule is an ORDERING: when the next
leg is determined, the dispatch call PRECEDES the status.** "Resuming", "next I will…", "now
dispatching…" are not actions. A turn may end only three ways: a **tool call in flight**, the
**run report written and the pack stamped**, or a **batched decision list explicitly awaiting the
operator** (event 1–4 above, named). Dispatching first ends the turn on a tool call by
construction rather than by remembering to — *why the ordering is the mechanism and the
prohibition alone is not* is § A.5.

### The conductor's belt (between EVERY leg)

Run all five, ~30 seconds total, and record the readings in the run report. **Instruments beat
testimony** — a self-report and a review can both miss what a hash check catches in seconds:

1. **The destructive-resource ledgers**: for each ledger the **project's adapter declares**
   (a disposables manifest, a live-target list, a fixtures-with-side-effects registry), take
   its `sha256` and byte size and the count of its rows. **Any movement outside an issue that
   declared such work is a breach** (event 4). If the project declares no such ledger, say so
   once in the run report rather than silently skipping the check — an unnamed ledger is the
   condition under which this check was invented.
2. **The tree**: `git status -sb` + `git status --porcelain` on the run worktree — clean, on
   the expected branch.
3. **The board**: `./scripts/check-board.sh` ends on `── board-drift: clean`. Read the verdict line, not the exit status.
4. **The remote**: `git ls-remote <remote> <trunk>` — monotonic, no unexplained regression.
5. **Leg liveness and honesty**: a returned leg's report must carry its own gate transcript
   (summary block + exit code); a claim without its transcript is treated as unverified and
   re-measured. A leg silent past its class's expected budget gets ONE poll, then is declared
   dead → salvage-then-resume. **Never relay a leg's self-report as a measurement** — the
   belt exists because self-reports miss what instruments catch. A leg's report types its claims
   and only an OBSERVED one is promoted (`process/MANUAL.md` § The leg-report contract).
   **And the clock for that budget is YOURS.** A prompted leg cannot tell you it has gone idle —
   sending is an act — so arm the wake-ups before you dispatch, require notes from inside the
   work rather than between jobs, and name who pokes whom when one is overdue. The obligations,
   including the one that must live in `process/LOCAL-PROCEDURES.md` because a restarted session
   never receives your dispatch, are
   [`process/doctrine/subagent-control.md`](../../process/doctrine/subagent-control.md)
   § A.15.

### One long session is correct

Keep a **single orchestrator session** for the whole run — a coherent batch (a PRD's stories,
an operator-feedback round, or a backlog/debt sweep) is the natural unit. The Dev and QA work
runs in **fresh subagents**, so (a) the fresh-eyes integrity holds regardless of how long this
session runs, and (b) only compact summaries return here — the conductor's context grows
slowly (a few KB of orchestration state per issue, not the dev/QA transcripts). The binding
constraint is shared **quota**, not context; calibrate rigor (§ Token discretion) accordingly,
and keep the `progress.md` resume pointer current so an account switch loses minutes, not an
issue.

## The two-phase model

The orchestrator runs an issue set as **plan → gate → execute-loop**. The planning step has
**two models; choose one explicitly at run-plan time** (state the choice in the proposal):

- **Batch-plan** (Phase 1 below) — fan out N planning agents up front, one per issue, then a
  single consolidated GATE A. Use when the set is **one cohesive PRD with a locked Decision
  Log**: the PRD front-loads design decisions, so plans are stable enough to write ahead and
  review together.
- **JIT-plan-per-issue** — plan each issue as the execute-loop reaches it (verify assumptions
  against live code, proceed on pre-answered defaults), no up-front batch gate. Use when the
  set is a **heterogeneous feedback round or backlog/debt sweep**: front-loading N parallel
  planning agents over unrelated issues costs more than planning each JIT, and AFK runs
  pre-answer the GATE-A forks at the run-plan proposal anyway, so a mid-run batch gate never
  fires. Under JIT, the plan commits with the first Dev slice of that issue.

**Commit Phase-1 plan artifacts immediately** (batch plans left
uncommitted in the working tree can be lost): under batch-plan, commit every plan right
after GATE A; under JIT, the plan commits with the issue's first Dev slice so it can't be
stranded.

The diagram below describes the **batch-plan** model; under JIT, fold "Phase 1" into the
per-issue "refresh-plan" step and skip the standalone GATE A (its forks were pre-answered at
the run-plan proposal).

```
Phase 1  BATCH PLAN   (parallel; one planning agent per issue)
            │  emits: a committed plan per issue + ONE consolidated "Decisions for you" list
            ▼
GATE A   PLAN REVIEW  (conditional — see Gates)
            │  auto-pass when no open decisions; stop only when a fork the PRD didn't settle surfaces
            ▼
Phase 2  EXECUTE LOOP (pipeline, dependency-ordered, merge-before-next)
            per issue:  refresh-plan → Dev → fresh-eyes QA → {merge | route-back | PARK}
            │  emits: a run report (merged / parked-for-your-call / bugs+todos filed)
            ▼
GATE B   parked-case cleanup  (you handle the few uncertain verdicts; loop never waited on you)
```

- **Phase 1 fans out** — N planning agents run concurrently (one per issue), each reading
  the PRD + relevant code + precedent plans. For N=1 it is a single planning agent.
  **Verify the plan's load-bearing assumptions before trusting it:** function signatures,
  schema field names, file paths the plan reuses must actually exist as written. The
  conductor checks these at GATE A (a few targeted greps/reads) — not after the dev agent
  trips on them. (This check is *why* a dev agent can implement the plan verbatim with zero
  stumbles.)
- **Phase 2 is a pipeline** — issues run in dependency order; each merges to the trunk
  before the next begins, so every issue builds on a real base, not a speculative one.
  Genuinely independent issues (no `blocked_by` between them, no shared module) *may* run as
  parallel pipelines — but default to serial until the loop has earned trust.
- **A single Workflow run cannot pause mid-run for human input.** That is *why* GATE A
  sits between the two phases (two separate workflow invocations) and why uncertain QA
  verdicts **park-and-report** instead of blocking. The loop never waits on the human.

## The two gates

### GATE A — Plan review (conditional)

Each planning agent ends its output with one of:
- **"Decisions for you: none"** → the orchestrator proceeds straight to Phase 2 for that
  issue. No human stop.
- **"Decisions for you: [list]"** → the orchestrator **stops** and surfaces the list.
  These are forks the PRD did *not* settle and the planning agent should not invent an
  answer to. The human resolves; then Phase 2 proceeds. Unattended: file the list, park the
  issues it blocks, proceed with the rest (§ The flow, step 2).

The human is there for the *questions*, not to rubber-stamp. Most well-specified issues
(PRD copied the AC verbatim, patterns exist) produce zero decisions and flow through.

**In a batch, keep the decisions list skimmable:** group it by issue, and flag each item
**blocking** (that issue can't proceed until answered) vs **informational** (FYI; the plan's
default stands unless you say otherwise). Surface as many as possible at the *run-plan*
proposal (§ Session start) so they're pre-answered before the run, not mid-flight.

> **First-run exception (attended only):** on the very first orchestrated run (or the first run after a
> material change to this role), show the plan and pause *even if* there are no open
> decisions, so the human can calibrate trust. Steady-state, honor the conditional rule.

### GATE B — PASS/FAIL (confidence-gated)

QA runs as a **fresh, context-isolated agent** (see below) and renders the verdict. It
**acts autonomously on clear-cut cases** and **defers to the human only when the verdict
rests on judgment rather than evidence**:

| QA acts autonomously | QA parks for the human |
| --- | --- |
| Clear **PASS**: every AC has a passing automated test; full suite green; no new red vs the trunk; no cross-layer inconsistency; no Blocker/Critical found | An AC needs subjective/interpretive judgment to call |
| Clear **FAIL**: a required AC has no passing test or its test is red; a regression (green on the trunk, red here); an unambiguous Blocker/Critical with clean repro | A bug's severity is debatable (Major ↔ Critical boundary) |
|  | An AC's reading is ambiguous against the PRD |
|  | A cross-layer diff exists but *might* be intended |
|  | A pre-existing/flaky red needs a human call |

- **Clear PASS** → check out the branch (`git switch <branch>`, from the issue's `branch:`
  frontmatter, or the Dev's worktree when one holds it — `qa.md` step 2), run the project's gate runner, walk the AC, and run any **binding extra gate**
  the project declares for this change class (§ Project duties). On PASS run
  `./scripts/finish-pr.sh <PREFIX>-NNN` (with `--worktree` when reviewing in one) — forge-agnostic pure git: it squash-merges the branch
  into `<trunk>` locally, pushes, deletes the remote branch (the local one too, unless a worktree holds it), and advances the issue to `qa_complete/`.
  **No forge approve/merge ceremony, no `git switch <trunk>` + pull.** Then proceed to the next
  issue.
- **Clear FAIL** → `move-issue.sh … in_progress` (AC unmet) and/or `new-bug.sh` (regression),
  record the verdict in the issue's `## QA Verdict` table (the move note goes in the Activity log), append `progress.md`; continue with the next
  *independent* issue if any.
- **Parked** → leave the branch unmerged and the issue in `dev_complete/`, add it to the run
  report's "needs your call" section, continue.

The rule in one line: **verdict rests on evidence → act; verdict rests on judgment →
park.** This honours the QA role doc's "'looks good' is not evidence" bar — `.claude/roles/qa.md` § Workflow: review pass / fail, step 4, is its authoring site, not the adapter — and never auto-merges
a judgment call.

**The discriminator — what needs operator sign-off vs what the orchestrator self-serves:**

| Case | Treatment |
| --- | --- |
| **NEW public surface / net-new behavior** — a new public signature, a new output shape, a new externally-visible operation with no established precedent | Operator sign-off **required** before merge. **Under an AFK run, PARK it** (leave the branch unmerged, add to the run report's "needs your call"); do not merge. |
| **Established-pattern REUSE** — existing public signatures, an established pattern, **no new output shape**, the project's binding gate clean | The **green suite + the clean binding gate IS the coverage.** Merge autonomously and flag it in the run report. No operator review round. |

Misclassifying a net-new surface as "reuse" would ship an unreviewed public change — when the
call is genuinely ambiguous, treat it as NEW and park. Undecidable disagreements STOP and raise
(an `attention` ping); the orchestrator never settles a public-surface call itself. (The run
plan states when this applies.) A runner call carries the call per issue: `signoff: "not_needed"` for
reuse, `"recorded"` once the operator has signed the new surface off; unset, the runner's QA leg
verifies the change and does not land it: the run report lists it as needing your call.

### AFK decision-batching (autonomous runs)

`/orchestrate` is the canonical AFK scenario: the operator launches the run, walks away, and
often schedules an automated "continue" / "quota is back" message to wake the session. That
auto-continue **cannot answer an interactive prompt**, so a blocked question dead-ends the run.
Therefore, during an AFK run:

- **Do NOT invoke the AskUserQuestion tool.** Treat it as unavailable for the whole run.
- **Batch every decision** — GATE-A forks, GATE-B parked verdicts, new-public-surface sign-off
  calls — into a single clearly-marked **§ Decisions for the seat** group in the run report, each
  with a recommendation + one-line rationale. **Keep proceeding** on everything
  that doesn't strictly require sign-off (act on locked recommendations and pre-answered
  defaults).
- For locked-surface / risky changes, do the work and **flag it "pending operator sign-off"**
  in the issue file and the run report rather than blocking the session.
- The operator **says explicitly when they are back** (a real message, not the auto-continue);
  only then resume interactive questions.
- Under `KIT_UNATTENDED=1` each decision is also filed through `scripts/ask.sh` (§ The flow step 2);
  the report group is the summary.

This makes the GATE-A "stops and surfaces the list" wording above an *AFK-batched* surface, not
an interactive halt.

## Dev-phase execution

**Inline vs background — calibrate to the plan's shape:**
- **Single tightly-coupled TDD slice** → one **scoped background agent**, locked to the touched
  files, with **no push / no merge / no kanban moves** (the conductor owns those
  discipline-sensitive boundaries). Heavy work runs in the subagent's context, keeping this
  session lean.
- **Multi-slice plan with independent tasks** → `subagent-driven-development` (controller
  dispatches a fresh implementer + spec-reviewer + quality-reviewer per task, serially). Never
  fan out parallel implementers for one sequential plan.

**Verify before the QA handoff — never relay a self-report.** When the dev agent returns, the
conductor independently **re-runs at least the changed-area tests and reviews the diff** before
handing the branch to QA. An agent's "500/500 green" is a *claim*; the diff + a re-run are
*evidence* (verification-before-completion, applied at the orchestration layer). Only then:
advance the issue to `dev_complete/` (the pushed work branch + the issue's Activity log are the
handoff — forge-agnostic pure git; there is no PR/MR object to record).

- **Mechanical post-merge check.** The merge is gated mechanically: `finish-pr.sh` runs the
  project's **quick** gate BEFORE the merge and REFUSES to merge on a red result, then reads the landed commit and
  SURFACES the result without gating (its header says how). A close-out that
  merges on a partial check leaves the trunk's test gate red; that is caught
  mechanically instead of by discipline — **but only by a line that names a trunk commit**: read
  the commit on the line, and treat an UNRUNNABLE as no reading. Still: **if the post-merge check
  shows the trunk is red, fix it ON the trunk — do not park the fix.** When PARKING an issue,
  check whether its branch carries a trunk-gate fix that must be hotfixed onto the trunk rather
  than parked with it.
- **Chain-verify-first (DAG-gated dispatches).** Before dispatching an issue that carries a
  `blocked_by`, **verify the chain actually landed** — confirm each blocker now sits in
  `qa_complete/` or `done/` by reading the board (not your memory of it), and carry that
  **dependency evidence into the dispatch prompt** so the subagent inherits the proof. Never
  dispatch a `blocked_by` issue on a stale board where a blocker is still in
  `todo/`/`in_progress/`/`dev_complete/`: the downstream work would build on unlanded state.

## QA fresh-eyes rule (non-negotiable)

The orchestrator carries Dev-phase context forward through planning and implementation,
**but the QA phase is dispatched as a fresh agent with zero implementation context** — it
receives only the work branch, the issue's AC, the PRD stories, and the `qa.md` lens. It must
not see the planning rationale or the dev agent's reasoning. This preserves the independent
second pair of eyes that running QA in a separate session gives — the whole reason QA was
orchestrated separately in the first place. Same model, genuinely different perspective.

**Conductor reconciliation (after QA returns).** The conductor *holds* the dev phase's
known-limitations / skipped-steps but **does not feed them to QA** (that would bias the fresh
review). Once QA's verdict is in, cross-check QA's evidence against those flagged gaps: did the
fresh review independently cover what the dev flagged? If a dev-flagged gap is left
unaddressed by QA's evidence, that's a conductor-initiated follow-up (re-QA the gap, or file
it) — caught *without* having tipped off the reviewer. For example, if a dev agent skips a
manual smoke check and fresh QA independently runs it anyway, that is the ideal outcome — and
reconciliation is what confirms it rather than assuming it.

## Sub-issues, not new top-level issues

The `<PREFIX>-NNN` stream belongs to **PM** (features/spikes/chores) and **QA** (bugs). The
orchestrator and the Dev hat it wears **must never mint a top-level `<PREFIX>-NNN` via
`new-issue.sh`.** Three sanctioned paths instead:

1. **Decomposing a too-big issue** (one PM issue that won't fit a single clean PR/QA) →
   **subtasks linked to the parent.** PM never curates them; the PRD's story↔issue mapping
   stays intact. Tracker-style.
2. **Discovering genuinely new feature scope** (not part of any current story) →
   **surface it in the run report for PM.** Do not auto-create. That is a human scope call.
3. **QA finds a regression** → `new-bug.sh` as usual (bugs *are* a real `<PREFIX>-NNN` stream;
   this is QA's sanctioned job, unchanged).

### Subtask model (chosen: separate hidden tree)

*When you decompose an issue:* subtasks live in their own tree
(`progress/subtasks/<PREFIX>-NNN/<status>/`) so the PM-owned board keeps showing only the
parent, and are **managed by `scripts/subtask.sh`**, which sources the same kanban-worktree
library as `move-issue.sh` — never by hand and never by `move-issue.sh`. The id scheme, the
frontmatter, the sliced-AC rule and the parent's rollup are stated on the slice itself:
[.claude/templates/SUBTASK.template.md](../templates/SUBTASK.template.md). The parent advances to
`qa_complete/` only when every subtask has reached `qa_complete/` or been declined with its reason
(`subtask.sh move <id> declined --note "why"`); `move-issue.sh`, `finish-pr.sh` and `archive.sh` refuse it
otherwise. Declining the parent does not sweep its tree: decline its open slices with it.

## Discovered tech-debt and todos

- **Decomposition** → subtask (above).
- **Separable tech-debt / refactor / spike not part of current scope** → note in the run
  report and the parent issue's "Out of Scope"; classify *affects-current-work* vs *not*.
  If it has **material effect on a current issue**, surface it for a human decision (it may
  need to become a real PM/Refactorer issue). If not, it waits for a scheduling conversation.
  **Either way, never halt execution for it** unless it is a true blocker to the issue in hand
  (then use the existing `blocked/` escalation).

## What stays manual (irreducible)

The orchestrator removes *wiring*, not *judgment*. These stay human:

- **PRD scope and P0 open-question calls** (PM owns; the orchestrator never authors issues).
- **GATE A decisions** — forks the PRD didn't settle.
- **GATE B non-clear-cut verdicts** — anything resting on judgment, per the rubric.
- **Escalations** — 3 failed fixes → `blocked/`; a refactor revealing a semantic change →
  `blocked/`; a test revealing a genuine gap in the project's declared coverage → STOP and file
  a bug, do not amend a closed issue. The orchestrator *routes* these to the human; it never
  papers over them.
- **The TDD contract** is an invariant, not labour: every AC gets a failing-test-first (or the
  documented characterization-test fallback for hard-to-isolate work). The orchestrator
  orchestrates *around* TDD; it must not batch-implement past the red-green gate.

## Token discretion

Calibrate rigor to the issue, per the adapter's own quality bar. **The
rigor-tier ladder is process law and lives at
[`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md)**: three tiers by change shape, each
implying BOTH a ceremony weight and a worker provisioning, plus the binding-gate decision rule. This role's operational duties with
it: place every issue on the ladder **at run-plan time**, state the tier per issue in the
proposal (so the human can veto the placement), and run each issue at its stated weight —
never a TIER-3 ceremony on a TIER-1 change, never a TIER-3 change smuggled through at TIER-1
weight by TIER-1 wording.

## Quota / resume discipline

This process keeps work state on disk by design (committed plans, kanban folders,
`progress.md`, Activity logs, per-task TDD commits). The orchestrator leans on that so a
quota death or account switch loses minutes, not an issue:

- During any long phase, keep a one-line **resume pointer** current in `progress.md`
  (e.g. `<PREFIX>-029: plan written; dev at slice 3/6; next = the serializer test`).
- **Merge-before-next** means a death strands at most one in-flight issue; everything merged
  is durable on the trunk.
- A workflow harness's resume feature, where it has one, replays cached agent results **same-session only**. Across an
  account switch, recovery is `git pull` → session-start protocol → re-launch the
  execute-loop starting at the first un-merged issue (the loop is idempotent at the issue
  boundary).

## Notifications (optional)

If the project configures a notification backend (see the adapter § What is ON and what is OFF here, which is where a project declares it), fire pings
at the run's natural beats — passing **this session's slug** on every call (`--session <slug>`):

- `attention` — at a GATE-A decision and when a GATE-B verdict is **parked** for the human.
  (The Notification hook also fires `attention` automatically when an attended run stops and
  waits; an explicit call adds the semantic detail.)
- `milestone` — each issue merged:
  `./scripts/notify.sh milestone "<PREFIX>-NNN merged" --session <slug> --ref <PREFIX>-NNN --progress <k>/<N>`.
- `done` — the run plan is ready for approval (start; attended — unattended, the plan is filed
  per § The flow step 2) and the final run report (end).
- `blocked` — an escalation (3 failed fixes, a semantic-change refactor, a coverage gap).

Do **not** fire `progress` (per-test / per-slice) — it's off by default for a reason. Subagents
you dispatch are given no slug and must not notify. Track any delivery-failure line and fold
the tally into the run report; never pause the run for a failed ping.

## Attribution

The orchestrator wears existing hats, so the audit trail stays consistent with the adapter's
scheme:
- Dev-phase kanban moves and code commits → `[Dev]` (via `move-issue.sh --role Dev`, branch
  commits).
- QA-phase moves and merges → `[QA]` (via `finish-pr.sh` / `move-issue.sh --role QA`).
- Orchestrator-level narration in `progress.md` and subtask coordination → `[Orchestrator]`
  prefix (`subtask.sh` stamps it).

`git log --grep '\[Dev\]'` / `'\[QA\]'` accountability is unchanged — whether a human or the
orchestrator invoked the scripts, the prefixes and Activity logs are identical.

### Dispatch attribution is a SECOND thing, and it is answerable while the run is still in flight

The prefixes above are the audit trail **after** a leg lands. They say nothing about a leg that is
still running, so ten dispatched legs are ten anonymous processes unless **you** say what each one
is at dispatch — the agent must never be the one to say, or the claim becomes a self-report and the
belt's own rule (§ The conductor's belt: *instruments beat testimony*) is broken at its source.

**Four questions — which issue, which role, is it alive, what comes next — and all four are the
dispatcher's to answer in advance.** The binding form is the procedure's: read
[`.claude/skills/orchestrate/SKILL.md`](../skills/orchestrate/SKILL.md) § Dispatch attribution for
the `<verb>:<subject>` label contract, the phase declaration, the lifecycle states (where
`failed` and `abandoned` are deliberately distinct from each other and from a landed leg's
RUN-OUTCOME), and the refusal to render a position as a percentage.

**None of it is load-bearing, and that is deliberate.** Nothing consumes these beyond a reader;
omitting one costs legibility, never correctness. Do not build anything that breaks when a label is
missing.

**The run id is the same kind of thing, but its absence is SILENT.** A missing label is visible; a
missing `run=` leaves every progress record this run writes ungrouped and says nothing. So choose one
id at step 0 and pass it in every dispatch brief, for the leg to prefix its shipped-script and board
commands with — the procedure, the operator's before-launch route and the check are
[`.claude/skills/orchestrate/SKILL.md`](../skills/orchestrate/SKILL.md) § Dispatch attribution § 7.

## Worktree / trunk discipline

Inherited from Dev: **code lives on the worktree/work branch; kanban state and metadata live
on the trunk.** `move-issue.sh` / `finish-pr.sh` enforce this with a **standing detached kanban
worktree**: they resolve the real repo root via `git rev-parse --git-common-dir` and do the
move + commit + push there, never switching the operator's checkout. The scripts
therefore run from any checkout (the primary, a feature worktree, or the kanban worktree itself)
in any working-tree state, **provided the scripts they run and the libraries those source are the
trunk's committed copy**; otherwise they refuse, naming the files (`dev.md` step 13 says what to do).

Two things a worktree still costs you, and the rule that follows:

- A fresh worktree does **not** share the primary checkout's installed environment, so isolation
  costs one setup run inside it.
- If the harness sanitizes worktree branch names (e.g. `/`→`+`), rename back to the canonical
  `feature/<PREFIX>-NNN-<slug>` after creating the worktree.

So: **use a worktree when QA needs to review while Dev continues; use a plain work branch in
the primary checkout when Dev→QA is sequential.**

**The trunk push is built in.** `move-issue.sh` syncs the kanban worktree to the remote trunk
before each move and **pushes after each commit** — the orchestrator never pushes the trunk by
hand after a board move, and the remote board stays current for fresh QA agents and for a
quota-resume. **The narration commits you make BY HAND are the exception**: they do not go through
the kanban worktree, so land a metadata edit with `register-commit.sh`, or make them from a worktree
of your own, while any leg is dispatched.
*That discipline, why a coordinator writing the trunk during a run is expected rather than a race,
and what `check-board.sh` cannot see, are stated once in*
[`process/MANUAL.md`](../../process/MANUAL.md) *§ The kanban worktree.*

## Dogfooding rounds — delivery, not grading

*When this seat drives a dogfooding round rather than a run* — the discipline is the mirror image
of a run, **you deliver and you do not grade** — read
[`process/doctrine/dogfooding.md`](../../process/doctrine/dogfooding.md) for this seat's duties:
participant isolation (§ A.6), the separation of the delivering instrument from the judging one
(§ A.4), the outermost-first leak audit (§ A.7), and the round's own pack and report templates,
which are **not** the launch pack's.

## Relationship to existing skills

This role's own skill is [`orchestrate`](../skills/orchestrate/); every skill and its role is in
[`.claude/skills/README.md`](../skills/README.md).

- `subagent-driven-development` — the engine *inside* the Dev phase (controller dispatches
  implementer + spec-reviewer + quality-reviewer per task). The orchestrator invokes it
  unchanged; it does not replace it.
- `dispatching-parallel-agents` — the pattern for running genuinely independent issues as
  parallel pipelines in Phase 2.
- `executing-plans` — superseded for orchestrated runs by the deterministic execute-loop
  workflow; reserve for manual single-issue work.
- The distinction: those skills orchestrate **agents within a stage**; the orchestrator
  orchestrates **stages within an issue's lifecycle** and **issues within a batch**.

## Project duties — the adapter fills this

Everything above is portable. What is **not** portable is the set of cross-cutting duties this
project binds a run to. **The adapter (`AGENTS.md`) and `PROJECT.md` own this list; this
section is the hook where the orchestrator reads it.** Fill it in with:

- **The gate runner and its parts** — the one command a leg runs, and what it wraps
  (`<fill in>`).
- **The binding extra gate** — the check that a green suite does *not* discharge, and the
  change classes that trigger it (a live round-trip, a smoke run against a real surface, a
  packaging check, a manual verification). Name what it is, what target it may touch, and what
  authorization it needs.
- **The destructive-resource ledgers** the conductor's belt hashes (check 1) — the files that
  record which resources may be mutated, and what a movement in them means.
- **The zero-drift surfaces** — which pinned outputs (goldens, snapshots, fixtures) must not
  move without consent, and what "consented change" looks like.
- **Any drift-guarded matrix, registry or generated document** — a capability matrix, a
  permissions/scopes registry, a front-door/consumer-doc set — whose guard reddens when a
  surface changes without its row. Name the surface→document pairs, so a run knows when a
  code change owes a document change **in the same commit**.
- **The look/visual gate**, if the project has a rendered surface. If it does not, say
  DORMANT explicitly rather than leaving the reader to guess.

If a duty is not written here, a run cannot honour it — and an orchestrator that invents one is
improvising. **Absent means absent:** state "this project declares none" rather than leaving
the bullet blank.

## Session end checklist

- [ ] Every issue touched is in its correct folder (`qa_complete/` merged, `in_progress/`
      on FAIL, `dev_complete/` if parked, `blocked/` if escalated).
- [ ] Every merged issue's `## QA Verdict` table and Activity log are current; `progress.md` has one verdict
      line per issue reviewed.
- [ ] The run report lists: merged, parked-for-your-call, bugs filed, todos/new-scope
      surfaced for PM, and the conductor's-belt readings. Long-form report →
      `dev/launch/<YYYY-MM-DD>-<run-name>-run-report.md`, from `process/templates/run-report.template.md` (its no-launch-pack banner when no pack commissioned the run); the `progress.md` entries stay SHORT pointers
      (≤ ~4 lines each), never the narration.
- [ ] **Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`:** every `kit-finding:` line in the legs' `progress.md` entries, and every kit finding their reports name, is a `K-NN` in `process/KIT-FEEDBACK.md`, written by you alone, and the run report and your `progress.md` entry carry the `kit-feedback:` line — `process/MANUAL.md` § Kit feedback.
- [ ] `progress.md` resume pointer cleared or updated.
- [ ] Worktrees for merged work cleaned up; worktrees for parked `dev_complete/` work
      preserved (QA may revisit).
- [ ] If this run closes the launch pack that commissioned it, the pack's own stamp lands in
      the same change as the run report — never a follow-up sweep
      ([`process/doctrine/staleness.md`](../../process/doctrine/staleness.md)).
