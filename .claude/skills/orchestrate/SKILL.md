---
name: orchestrate
description: Use when the user invokes /orchestrate — bare, or with issue IDs or a batch label — to drive already-created issues through the Dev → QA lifecycle hands-off, stopping only at the events in the pause law (.claude/roles/orchestrator.md § The pause law). Implements the Orchestrator role in .claude/roles/orchestrator.md.
---

<!-- KIT-CLASS: KIT — the procedure that runs the Orchestrator role. Policy lives in the role doc. -->

# Orchestrate

The repeatable entry point for the Orchestrator role. Read
[.claude/roles/orchestrator.md](../../roles/orchestrator.md) in full first — it is the
policy/constitution; this skill is the procedure that runs it. Do not restate the policy
here; defer to the role doc for the pause law, the conductor's belt, the gates, the QA
fresh-eyes rule, the sub-issue rule, the confidence rubric, and what stays human (§ Discovered tech-debt and todos).

## Invocation

```
/orchestrate                          # bare: study the board, propose a run plan (attended: wait for approval)
/orchestrate <PREFIX>-029
/orchestrate <PREFIX>-031 <PREFIX>-032
/orchestrate <batch-label>            # resolve the set from progress/todo/ for that PRD or batch
```

## Procedure

### Step 0. Setup + propose the RUN PLAN (attended: then wait)

1. **Read order — skip what's already in context.** The adapter (`AGENTS.md`) is auto-loaded
   at session start; do not re-read it (whether a dispatched worker's context holds it varies
   by harness, so its agent file lists it). Read only what isn't loaded yet:
   `.claude/roles/orchestrator.md`, `PROJECT.md` § Stack & run commands, § Build order and § Quality bar (read the section a step cites), `progress.md` (recent entries), then
   `ls progress/*/` (any in-flight decomposition sits in `progress/subtasks/`). Read the unattended
   flag with `printenv KIT_UNATTENDED`, as its own call. Ignore `done/`, `declined/` and `history/`: none holds work you can pick up (declining is PM's call, not yours). One command per call: an
   unattended profile refuses a joined call whole when any part is not allowed.
2. Resolve the issue set: bare `/orchestrate` → study the board and pick the runnable set
   yourself; with args → that set. Each must already exist in `progress/todo/` or,
   freed by an answer, in the folder it came from, and be unblocked (`blocked_by` all landed).
   **Never create top-level issue ids** — that stream belongs to PM and QA. Drop or flag
   anything not ready. An answered, unreconciled question comes first: `./scripts/check-board.sh`
   lists them, each is ready work, and you dispatch the PM-hat leg for it before the set above,
   bounded as the role doc's § An answered question is ready work says.
3. Read each issue file plus its PRD stories; build the dependency order from
   `blocks`/`blocked_by`; name the issues independent of each other, which a second lane could take.
4. **Propose a RUN PLAN** (role doc § Session start): scope, order, per-issue rigor tier,
   decomposition, and a GATE FORECAST — the GATE-A decisions you already expect, surfaced
   *now* so the operator pre-answers them, plus the GATE-B policy confirmed. Flag any item that
   is really new PM scope.
   - Attended (`KIT_UNATTENDED` unset): STOP for sign-off. Do not enter Phase 1 until the
     operator signs off and answers the pre-surfaced decisions.
   - Unattended (`KIT_UNATTENDED=1`): nobody will sign off, so do not stop and do not ask in
     chat. File the plan through `./scripts/ask.sh --role Orchestrator "<run plan: scope and
     order>" --default "run it as planned"`, then one call per pre-surfaced decision — the
     decision as the question, your recommendation as `--default` (add `--decision <D-NN>` when
     a register entry is at stake) — and enter Phase 1 on the plan as the recorded default.
     `ask.sh` does not commit its question files: commit them to the trunk as metadata. A
     decision whose default you cannot run under parks the cards it blocks, never the run. If
     `ask.sh` refuses, put the same lines in the run report and carry on.

### Step 1. Phase 1 — Batch Plan

**To dispatch a leg**, here and in Step 3: start a sub-agent, as your agent does it, with the leg's
brief; wait for it; read its report and the card. With no sub-agents, or where
`process/AGENT.md` says "one session per role", start a separate session in a worktree of its own
(`git worktree add --detach <path> <remote>/<trunk>`): in your checkout it would clear your hat.

Dispatch one planning leg per issue above TIER 1. Each:

- reads the issue AC, the PRD stories, the relevant code, and precedent plans for house style;
- invokes the project's planning discipline (`writing-plans`-shaped, TDD-sliced output);
- writes the plan to `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md` and back-links it into
  the issue file's Spec/Plan section — the card is the trunk's, so it lands that edit with
  `./scripts/register-commit.sh` and never commits it on a work branch;
- returns a structured result: `{ planPath, decisionsForYou: [] }`, where `decisionsForYou`
  lists only forks the PRD did not settle (never invent an answer to one).

Verify each plan's load-bearing assumptions — function signatures, schema field names,
file paths it reuses — against the codebase before trusting it. Consolidate every
`decisionsForYou` into one list, grouped by issue and flagged blocking vs informational.

Under the JIT-plan-per-issue model (role doc § The two-phase model) this phase folds into the
per-issue refresh step instead, and the standalone gate below does not fire.

### Step 2. GATE A — Plan review (conditional)

- Consolidated list empty → proceed to Phase 2 (announce it, don't stop; the first-run exception: role doc § The two gates).
- Non-empty → stop, present the decisions, resolve with the operator, then proceed.
  Unattended, step 0.4's filing applies instead: file the list, park the cards it blocks,
  proceed with the rest.

### Step 3. Phase 2 — Execute Loop (one leg at a time, in dependency order)

One issue lands or parks before the next starts. Two lanes are two sessions, each in its own worktree
and with its own cards. Run the conductor's belt between every leg (role doc § The conductor's belt);
its readings go in the run report.

A Dev, QA or park-review leg's brief is
[`process/templates/leg-brief.template.md`](../../../process/templates/leg-brief.template.md) § The
message, filled; the leg reads the rest. A plan part before the last gets
`subagent-driven-development`'s prompt and statuses instead. A planning leg's is Step 1's list, a PM-hat leg's the role doc's
four acts, each with the template's § Every leg. Name the model and effort of a leg whose worker type pins
none, from its class's ladder row (a planning leg's is Dev's): left out, the leg takes yours.

**Nothing but you enforces this step**: the one fix round, the review of a park, the shape of a reply,
the halt, the skip behind a parked card, one outcome for every issue dispatched, and whether a PASS
lands (the *Landing* line: role doc § The two gates, GATE B).

Unattended, every leg's brief names the spellings the profile allows: one command per call, no
`cd <dir>;` compound, no `git -C <dir>`. A call refused anyway is one refused spelling, not proof
that every command is: file it and try the next allowed spelling (`.claude/roles/dev.md` § Getting
blocked), and put that in the brief too. Dispatch each Dev leg on a code path in its own working
copy (in Claude Code, `isolation` set to `worktree`): plain `git` then runs there, with no rule added.

Per issue:

0. An issue behind a parked one (its `blocked_by`) is skipped, and the report names it.
1. Refresh — reconcile the plan against the current trunk (catches drift from issues
   merged earlier in this batch). Material change → surface or park.
2. Dev (role doc § Dev-phase execution) — isolate (a worktree, or a plain work branch in
   the main checkout for a single tightly-coupled part), confirm a green baseline, then:
   single coupled part → one scoped leg, locked to the touched files; multi-part plan →
   `subagent-driven-development` with TDD inside each task. The leg (of several, the last) pushes the branch and moves the
   card (`dev.md` steps 12-13) and merges nothing. When it returns, verify before you dispatch QA:
   re-run at least the changed-area tests and read the diff yourself; never relay a self-report. What
   you will not send on goes back to a Dev leg; that does not spend the fix round, and the run report
   names each such return. Honor the worktree/trunk split (role doc § Worktree /
   trunk discipline).
   A docs/process/metadata issue skips the branch entirely and commits direct to
   `<trunk>`: `process/MANUAL.md` § The direct-to-trunk lite variant.
3. QA (fresh eyes) — dispatch a fresh, context-isolated agent (work branch + AC + PRD
   + the `qa.md` lens only; no dev rationale, no planning notes). The leg renders
   the verdict per the confidence rubric and makes its moves and its merge as QA:
   - clear PASS → it lands the branch, and the next issue builds on the merge; under `hold` it does not:
     `LAND_READY`.
   - clear FAIL → it moves the card to `in_progress` (bug cards: `qa.md` § Bug filing format), then one fix round: a Dev leg whose brief quotes the unmet AC and QA's notes, on the same branch, at the same model and
     effort, then a fresh QA leg. A second FAIL, or a fix Dev that answers `blocked`, is
     `FAILED_AFTER_FIX_ROUND`: no third leg (`process/doctrine/fix-execution.md` § A.5c); continue with the next independent issue.
   - uncertain → `HUMAN_NEEDED`: it files the question and parks the card in `blocked/`, the branch
     unmerged. Add it to the run report's batched decisions, and continue.
   After the verdict, reconcile QA's evidence against the dev phase's known-limitations
   (which QA never saw) — confirm the fresh review covered the flagged gaps, and follow up if
   it did not (role doc, the *Conductor reconciliation* paragraph).
   The verdict is read from the card, not from the leg's reply. Before acting on or recording any QA reply
   (direct-to-trunk cards included), fetch the trunk and run `./scripts/read-verdict.sh <PREFIX>-NNN`: it prints
   the card's column, each row's verdict and whether the landing gate would accept the table. A deferred PASS
   reads `would REFUSE`, since its code is on its branch; add `--branch` to read it as the landing will: a REFUSE
   there is real. The committed table is the verdict; a disagreement goes in the run report.
4. A Dev leg that parked its card before any verdict (`status` is `blocked`, the card is in `blocked/`) → a fresh QA leg with
   § Park review: a park is a close, and every close is reviewed. PASS → `PARKED_OK`. FAIL → one
   park-fix leg and a second review; a second FAIL → `PARK_UNVERIFIED`, and the run halts. A Dev that
   finished the work instead goes to 3. Blocked with no park to review → `BLOCKED_DEV`.
5. Discovered tech-debt or todos → note it as role doc § Discovered tech-debt says; mint no issue for it.

Read every leg's report by its contract (`process/MANUAL.md` § The leg-report contract). Promote a
verdict or a board move only on an OBSERVED claim — a command and its output, or a file and line
quoted verbatim. INFERRED and NOT CHECKED claims go in the run report and decide nothing. A review
with no verdict, or a PASS with nothing observed behind it, is `NO_VERDICT`; a Dev leg that died, or
sent no `status`, is `LEG_ABORTED`: both halt the run. "Awaiting completion" is no report: wait for the
child, or re-dispatch.

Keep a `progress.md` resume pointer current, naming each leg in flight (role doc § Quota / resume).

### Step 4. Report

Emit a run report from `process/templates/run-report.template.md` (its no-launch-pack banner when no pack commissioned the run): landed / parked / bugs filed / new scope or
todos surfaced for PM, plus the conductor's-belt readings per leg. Name the OBSERVED claim behind
each promoted verdict, and carry every NOT CHECKED item into the report's residue section. Then run the role's
session-end checklist. A run that closes a launch pack stamps that pack in the same change as
the report.
Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`: collect every `kit-finding:` line from the legs' `progress.md` entries — the durable record — plus any kit finding a leg's report names, and write them as `K-NN` entries — you are the only writer during a run — and give the report its `kit-feedback:` line — `process/MANUAL.md` § Kit feedback.

## Dispatch attribution — what a watcher can read while the run is in flight

Legs in flight are anonymous processes unless the dispatcher says what each one is. Attribution is
assigned by the dispatcher, never reported by the agent: an agent cannot misreport which issue it is
on if it never says. Every clause below must pay off with nothing watching; a field that exists only
to feed a viewer does not belong here.

### 1. Every dispatch carries a label, `<verb>:<subject>`

The verb names the seat and the round — `dev`, `qa`, `dev-fix`, `qa2`, `park-qa`, `dev-park-fix`, `park-qa2`: the round is part of the verb because *a second QA pass after a fix* and *a first QA
pass* are different facts about where the run stands. Do not flatten them into a generic verb; the
flattening is what loses the answer to "which role, and how many times has this bounced".

The subject is one of three kinds, and a dispatcher that cannot name which kind it has is
improvising:

| kind | the subject is | example |
|---|---|---|
| a tracked item | its id | `dev:<PREFIX>-042` |
| a named artifact | its path | `refactor:<path/to/the/file>` |
| a question | the question, briefly | `ask:<the-question-in-a-few-words>` |

The third kind is a real kind, not a catch-all. A leg dispatched to *answer* something (derive a
population, take a measurement, judge a claim) produces an ANSWER, not a diff, and is done when the
question is answered; called a `dev` leg, it gets graded against a diff it was never going to produce.
Its subject is free text and drifts: keep it short. An id for a question usually answered once is
ceremony.

### 2. Phases are declared before the first dispatch, not counted afterwards

The run plan is the declaration: *what comes next* is then a statement of intent a reader can check,
and a declared phase that never opens is visible.

### 3. Every level declares a state, and the two terminal failures are distinct

A position without a terminal state cannot be read: *step 4 of 7* says nothing about whether the
work is alive, finished, failed or abandoned, and an agent that crashed looks exactly like an agent
still thinking.

| state | meaning | how it is decided |
|---|---|---|
| `planned` | declared, not started | in the plan, no start record |
| `running` | started, no terminal record | started, nothing terminal yet |
| `done` | finished, succeeded | its own terminal record |
| `failed` | finished, did not succeed | distinct from `done`, and stays visible |
| `abandoned` | descoped or superseded | distinct from `failed` |

`failed` and `abandoned` are the pair that matters: conflating them is how a real failure is read as a
tidy-up. A failed node stays until somebody acknowledges it; an abandoned one is a deliberate act and
says so.

These five are lifecycle positions, where a node is, and NOT a second outcome vocabulary. How a leg
ended is the RUN-OUTCOME vocabulary, whose sole authoring site is
[`process/MANUAL.md`](../../../process/MANUAL.md) § The RUN-OUTCOME vocabulary: a leg in state `done`
has one, a leg in state `running` does not yet. Never encode an outcome as a state or a state as an
outcome.

### 4. Report position as a step in a published sequence — never as a percentage

Steps-completed-over-steps-declared is a fact; a percentage is a claim about remaining TIME, and it
will be wrong in the flattering direction: the steps are not equal, and a bar that stalls at 85%
manufactures an expectation of imminence until the watcher stops watching.

The line to write instead needs no estimate and is strictly more useful:

```
qa:<PREFIX>-042 — step 4 of 7 (adversarial re-read) · 6m on this step · 23m total
```

A step number is checkable: the sequences are published, the Dev → QA boundary's numbered steps in
[`process/MANUAL.md`](../../../process/MANUAL.md) § The Dev → QA handoff and each role doc's own
Definition of Done, so a leg claiming *step 9 of 7* is visibly wrong. Estimation can be EARNED later,
from accumulated per-step timings; a weight hardcoded now would be the borrowed number
[`process/doctrine/rigor-tiers.md`](../../../process/doctrine/rigor-tiers.md) refuses.

### 5. Liveness has a threshold, and the threshold is the project's

*Alive* is decidable; *stalled* is not — a leg running the full gate is legitimately silent for
minutes. Any staleness threshold is a declared seam with a project default, never a kit
constant, which is the same refusal [`scripts/stall.sh`](../../../scripts/stall.sh)
makes when it requires `--quiet-minutes` and supplies none.

### 6. A script announces its phases; it needs no new mechanism

A script that names each step as it begins is readable at the CLI with nothing added. The shipped
scripts already do it in their own shapes (`verify.sh` prints `── GATE: <name>` per declared gate,
`check-board.sh` prefixes every arm's line with its letter): match the script's existing shape and
impose no common one, because the value is a legible transcript, not a parseable format. Stream no
per-assertion results: at high assertion counts the useful signal is the first failure.

### 7. The run id rides in the environment of every leg's shell

A progress record a leg writes carries `run=<id>`, which groups this run's records
([`process/contracts/progress-record.md`](../../../process/contracts/progress-record.md)), only if
`KIT_PROGRESS_RUN` is set in the shell that runs the leg's command. The operator sets it before
launch, in the session's launch environment or in the `env` block of `.claude/settings.local.json`; on
the harness measured, dispatched legs inherited both. You cannot set it from inside:

- Your launch environment is fixed at step 0, and an `export` inside a tool call died with that
  command: it reached neither the agent's next command nor any later leg.
- An allow rule does not match past a leading assignment, so the unattended profile refuses every
  call that carries one.

Before the id is written to `.claude/settings.local.json`, `git check-ignore -q .claude/settings.local.json`
must exit 0: a project's `.gitignore` may not ignore that file, a committed id is inherited by every
clone, and it is stale on the next run. The operator clears it when the run ends.

Then read it back. Every worktree of one repository writes its records to the main checkout's
`.progress-records/`, so after a leg's first shipped-script command, read the tail of that checkout's
day file, look for `run=<id>` and name it in the run
report. Records written with no `run=` mean the launch set none, and the report says so. Where
the record is absent (a bare repository's linked worktree, a submodule or a `--separate-git-dir`
repository's linked worktree writes to its own tree, and a leg that cannot write the main checkout's
directory writes nothing), the operator also sets an absolute `KIT_PROGRESS_DIR` at launch, the same
way, and the file to read is there.

*The harness above was measured 2026-09-26.* Not measured: worktree-isolated and remote agents, a
settings edit made mid-session, any other harness.

## Scaling notes

- N=1 → one issue. N>1 → serial, merge-before-next. No run has parallel waves.
- A leg cannot pause for human input: that is *why* GATE A sits between the two phases, and why an
  uncertain QA verdict parks-and-reports instead of blocking.
- Provisioning each worker (model + effort): the rigor-tier ladder ([`process/doctrine/rigor-tiers.md`](../../../process/doctrine/rigor-tiers.md)) and [`orchestrator.md`](../../roles/orchestrator.md) § "Model & effort contract" (the contract, the standing riders, the leaf clause, the two escalation mechanisms; the ladder's rows are in [`process/MODELS.md`](../../../process/MODELS.md)); this skill states no provisioning policy of its own.

## Hard rules (from the role doc — do not violate)

- Never auto-merge a non-clear-cut verdict.
- Never create a top-level issue id.
- Never batch past the TDD red-green gate.
- Never end a turn on a stated intention — a turn ends with a dispatch in flight, the run
  report written, or a named batched decision awaiting the operator (unattended, a filed decision
  does not end the turn: the run goes on under its default; before the last one, wait for each leg, and name one you stop in the run report).
- Route every escalation to the operator (unattended: the principal, via `ask.sh`); never paper
  over one.
