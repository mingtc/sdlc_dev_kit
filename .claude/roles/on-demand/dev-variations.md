<!-- KIT-CLASS: KIT — Dev workflow variations read on demand: a bug or refactor card, a claim the change makes, and a seated session choosing a worktree, minting a follow-up or fanning out. See process/EXTRACTION.md. -->
# Dev variations

Read the section the card, the change or the session needs; the workflow, the Definition of Done and the handoff are in [dev.md](../dev.md).

## Bug-fix variation

Starts from a `type: bug` issue in `progress/todo/` (not a feature). Most of the chain is the same; the differences:

| Step | Feature flow | Bug-fix flow |
| --- | --- | --- |
| Branch name | `feature/<PREFIX>-NNN-<slug>` (from frontmatter) | `fix/<PREFIX>-NNN-<slug>` (from frontmatter) |
| First action | [brainstorming](../../skills/brainstorming/SKILL.md) / [writing-plans](../../skills/writing-plans/SKILL.md) | **[systematic-debugging](../../skills/systematic-debugging/SKILL.md) Phase 1 first** — read the RIDER bug report carefully, reproduce consistently, check recent changes. No fixes until root cause is identified. |
| First test | A normal AC test | **A failing test that reproduces the bug** (per [systematic-debugging] Phase 4 Step 1 + [test-driven-development](../../skills/test-driven-development/SKILL.md) "Debugging Integration"). Becomes the permanent regression test. |
| Verification | [verification-before-completion](../../skills/verification-before-completion/SKILL.md) on AC | Same, **plus** red-green-revert-red on the regression test to prove it actually catches the bug. |
| Done bar | All AC pass | AC pass **and** the bug's reproduction is now a permanent test in the suite. |
| Handoff notes | Standard | Add a `## Root cause` section to the issue's Handoff-to-QA notes per [systematic-debugging] — what was wrong, why, what test prevents recurrence. |

If three fix attempts fail per [systematic-debugging] **Phase 4, step 5** ("If 3+ Fixes Failed: Question Architecture"): **stop**, run `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Three fix attempts failed; needs design conversation."`, and escalate to PM. Do not attempt fix #4 in the same shape.

## Refactor variation

Starts from a `type: refactor` issue in `progress/todo/` (created by the Refactorer, in a project that keeps that role). Most of the workflow is the same — issue pickup, branch push, kanban moves, QA handoff. The differences:

| Step | Feature flow | Refactor flow |
| --- | --- | --- |
| Issue body | Acceptance Criteria | **Behaviors Preserved** (existing + characterization tests) + **Move Sequence** (Fowler primitives, ordered) + **Safety-Net Assessment** + **Migration Plan** (if applicable). The contract is "these behaviors continue to work," not "this new behavior exists." |
| Branch name | `feature/<PREFIX>-NNN-<slug>` | `refactor/<PREFIX>-NNN-<slug>` |
| First action | [brainstorming] / [writing-plans] | **Verify the safety-net claims still hold.** Check out the baseline tag (e.g. `refactor-baseline-<UTC instant>`), run the full suite — green? Read the Refactorer's Move Sequence. **If you disagree with the plan, see "Disagreeing with the plan" below.** |
| First test | A failing test for new behavior | **No new failing test.** The existing tests + characterization tests added during [safety-net-check](../../skills/safety-net-check/SKILL.md) *are* the test scaffold. |
| TDD loop | Red → Green → Refactor | **Green → Move → Green → Commit per Fowler primitive.** Each move is one commit named for the primitive (e.g. `[Dev] <PREFIX>-NNN: Extract Function <name>`). After every move, the full suite must pass; if it doesn't, revert the move and either re-attempt smaller or escalate. |
| Multiple moves in one commit | Allowed (within a single AC slice) | **Forbidden.** Each Fowler primitive is its own commit. Horizontal sweeps may group commits by directory or rule application but never mix primitives. |
| Verification | [verification-before-completion] on AC | Same skill, different assertion: **every behavior in "Behaviors Preserved" still passes** + the full gate runner green + **no behavior outside "Intentionally unconstrained" has observably changed**. |
| Done bar | All AC pass | All Behaviors Preserved still pass + Move Sequence executed (no skipped moves without a `progress.md` deviation note) + no public surface changed beyond what's listed in Migration Plan. |
| Handoff notes | Standard | Leave `## Behaviors Preserved` as written (its text is frozen once the card leaves `todo/`). Add a `## Commit-by-Move log` above `## Activity`: each Fowler primitive and its commit SHA, then each B id and its verifying test. |

### Disagreeing with the plan

The Refactorer's plan is a starting position. If on reading it you see a better move sequence, a missed target, or an ill-advised migration, you have two options:

- **(a) Discuss with the Refactorer.** Append a note to the issue's Activity log explaining the disagreement, then `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Refactor plan disputed: <one-sentence reason>."` Refactorer reads, decides, and either updates the plan or proceeds, recording the decision in the Activity log; the PM, who triages `blocked/`, then moves the issue back: `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role PM --note "Plan decided: <outcome>."`
- **(b) Proceed with your judgment and document the deviation.** Append a `progress.md` line and a note in the issue Activity. This is the existing Dev practice for plan deviations — same standard applies. QA will see the deviation in the issue's Activity log / Handoff-to-QA notes.

The second opinion is the point of the Dev role being a separate hat from Refactorer. Use it.

### If the planned refactor reveals a logic / semantic change

If during execution it becomes clear that the moves are not behavior-preserving — the planning underestimated the change, or a "rename" turns out to require shape changes that callers can observe — STOP and escalate:

1. `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Refactor reveals semantic change: <one sentence>. Needs PM/Refactorer call."`
2. Add a clear `## Blocker` section to the issue body, above `## Activity`, with what you found.
3. Append a `progress.md` line.
4. Pick a different issue from `todo/`, or end the session.

The Refactorer or PM will decide whether to convert to a PRD-level change (logic / interface decision), reshape the refactor plan, or defer.

## Claims

Read when the change or its handoff makes a claim of one of these kinds; the Definition of Done item points here.

- **A negative capability claim** (*cannot / not supported / does not exist*) ships with its enumeration of the forms tried, or with "unmeasured" language, and its scope may not exceed its evidence's scope ([`process/doctrine/negative-claims.md`](../../../process/doctrine/negative-claims.md) § A.1).
- **A claim of absence or futurity** is guarded or deleted. A forward-looking sentence in a shipped surface (*a future release may…*, *not yet*) is deleted first, and kept only if a reader must plan around it now; kept means registered with a falsifier, resolved in both directions. Nobody re-checks a documented *later* (§ A.1b, which has the honest exceptions the rule must not punish).
- **A claim established outside the test suite** commits the script that established it, under a `probes/` directory next to the record that cites it. The duty is about the evidence type, not the issue type: a number, a negative or a compatibility guarantee settled by a program run outside the suite counts, a schema bump or dependency-floor move as much as a spike. A leg that ran no script says so, named or explicitly dismissed, never absent.
- **Every claim names the route that produced it**, which costs three words ("cannot be caught through the command the consumer types" invites the question that is the whole mechanism). A load-bearing claim (someone will act on it, or its being wrong changes a decision) was also obtained by a second route before you wrote it: re-derive a count a second way, show a guard both firing and staying quiet, reproduce a diagnosis with the suspected cause removed. A second reading is not a second route (§ A.5, *When this binds*).
- **A step whose report and effect are separate things** is confirmed by asking the effect, because a success message, an exit status and an absent error show the tool ran, not that it worked: wrote a file, re-read it; committed, ask the log; pushed, ask the remote and never the local ref; moved an issue file, ask the board; edited a guard, watch it fail ([`process/doctrine/fix-execution.md`](../../../process/doctrine/fix-execution.md) § A.5d).
- **A report or a tool whose output somebody reads without being able to re-measure it** follows [`process/doctrine/consumer-output.md`](../../../process/doctrine/consumer-output.md) § A.

## Worktree decision

Seated: use a worktree for a new feature or chore, a multi-file bug fix, a multi-task plan and a spike. Work in place for a one-line typo fix on an issue already in `in_progress/`.

## Minting a follow-up

Seated: look for an earlier card or ruling first ([pm.md](../pm.md) § Workflow). Then, from the primary checkout on the trunk (not your worktree or work branch), `git pull --ff-only` (`next-id.sh` reads the trunk only as last fetched), then `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ...`, and land the new `progress/todo/` card with `./scripts/register-commit.sh`. Reference it from the current issue's "Out of Scope" and `progress.md`; stay on the current ticket.

## Subagent strategy

> **Seated hat only.** This section is for the human-partnered Dev hat choosing how to run its
> own session. A dispatched worker spawns nothing ([orchestrator.md § Model & effort contract](../orchestrator.md#model--effort-contract)).

| Mode | When to pick | Source |
| --- | --- | --- |
| **Do it yourself, inline** | Plan tightly coupled (each task depends on the last's runtime context), or no plan yet | [subagent-driven-development] decision tree |
| **[subagent-driven-development](../../skills/subagent-driven-development/SKILL.md)** | Written plan, tasks mostly independent, stay in this session. Good default where each task is self-contained. | The skill's "When to Use" |
| **[dispatching-parallel-agents](../../skills/dispatching-parallel-agents/SKILL.md)** | 2+ truly independent investigations (e.g. 3 unrelated test files broken). Not for executing a sequential plan. | "One agent per independent problem domain" |

Concrete rules from the skills:

- [subagent-driven-development] runs subagents **serially** (one implementer at a time) with two-stage review per task. Do not fan out implementers in parallel — explicit red flag.
- Subagents do not inherit session context. Construct exactly what they need (task text, scene-setting, constraints).
