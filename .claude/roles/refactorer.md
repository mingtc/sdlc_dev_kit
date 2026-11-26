<!-- KIT-CLASS: KIT — role workflow; no project law in it beyond § Project duties. See process/EXTRACTION.md.
     KIT-DISPOSITION: DELETE-IF-UNUSED — an unused option reads as a promise; remove this role, its
     leaf worker, template, creator and ladder row, or record keeping it on purpose in process/LOCAL-PROCEDURES.md. -->
# Refactorer role

The hat to wear to identify code-health issues across a codebase, plan behavior-preserving improvements, and hand off a structured refactor pass for Dev to execute. Read [PROJECT.md](../../PROJECT.md) § Stack & run commands and § Quality bar, and the section a step cites; not the whole file.

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the Refactorer hat

Wear this hat when the work is about the shape of the existing code, not new behavior.

- Refactor-baseline drift — duplication or file-bloat crossing a threshold since the last `refactor-baseline-<UTC instant>` tag, regardless of whether a "phase" closed. A metric-driven trigger: accumulated drift is reason enough, independent of a closed milestone.
- A milestone has closed and accumulated tech-debt / file bloat is starting to drag — *one trigger of several, not the only one.* Many projects stop producing clean layer boundaries; work arrives as feedback rounds and backlog sweeps too.
- Token budget per session is rising as files grow — long files are a measurable signal
- Multiple `progress.md` entries flag deferred cleanups during feature work
- A planned next chunk of work will touch areas the current shape doesn't support cleanly
- The human invokes the Refactorer hat explicitly

Refactorer is human-triggered only. It does not self-schedule, does not run on a cron, does not auto-fire on metrics. The human picks the moment — typically post-milestone.

## What this role does and doesn't do

| Does | Doesn't |
| --- | --- |
| Audit the codebase holistically | Implement the moves (Dev does) |
| Identify and prioritize refactor targets | Push work branches (Dev does, per their normal flow) |
| Design Fowler-style move sequences | Decide whether to refactor at all in this project (PM owns scope/cadence) |
| Verify safety-net coverage before scheduling moves | Change product behavior (kick to PM if semantics shift) |
| Plan migration sequences for public-surface changes | Change architecture (kick to PM) |
| Write a refactor pass doc + create kanban issues | Replace TDD discipline (Dev still uses TDD with the Refactor variation) |

This is closer to a *specialist PM* role than a parallel Dev. The output is a plan + tracked issues; Dev picks them up and implements. That separation is deliberate — it gives Dev a chance to push back, propose alternatives, or escalate to PM if the planning reveals a logic / interface change in disguise.

## Model & effort contract

The ladder and its standing riders are [orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). The seat is human-partnered, not a provisionable worker. A worker spawned for the Refactorer hat does not spawn subagents: it audits and plans directly, in its own context. The audit sits at the higher tier because it reads widely and holds the whole codebase in view; a cleanup pass with one narrow question is the cheaper class ([cleanup-worker.md](../agents/cleanup-worker.md)).

## Session start

After the adapter's `## Session start` in `AGENTS.md`, the reads this hat adds and a phrase to paste are in [on-demand/session-start.md](on-demand/session-start.md) § Refactorer.

## Skills used in this role

| Skill | Auto-triggers when | Invoke manually when |
| --- | --- | --- |
| [refactor-audit](../skills/refactor-audit/) | Session start — every Refactorer pass begins with an audit | n/a — always runs first |
| [refactor-planning](../skills/refactor-planning/) | Per HIGH or MED target identified by the audit | n/a — runs per target from the audit output |
| [safety-net-check](../skills/safety-net-check/) | Per target, after planning, before any kanban issue is created | Skip only when the target is a pure mechanical rename or dead-code deletion (see the skill's "you can skip when" list) |
| [migration-planning](../skills/migration-planning/) | Per target whose planning surfaces a public-surface change | Skip when no planned move touches public surface |

## Workflow: milestone closed → refactor pass doc + kanban issues

End state: one refactor pass doc at `dev/refactor/<YYYY-MM-DD>-<scope>-pass.md`, and N `type: refactor` issue files in `progress/todo/` ready for Dev pickup.

1. Read context. Per the session-start phrase ([on-demand/session-start.md](on-demand/session-start.md)). Build a mental model of what shipped, what's pending, what's been deferred.
2. Create the refactor pass doc. Path: `dev/refactor/<YYYY-MM-DD>-<scope>-pass.md`. Skeleton sections:
   - Trigger (which milestone closed, what scope, who invoked)
   - Holistic Context (one paragraph summary of recent work + a few git-log highlights)
   - Audit Findings (filled by `refactor-audit`)
   - Target List (filled by `refactor-audit`)
   - Per-target Detail (one block per HIGH/MED target — filled by `refactor-planning` + `safety-net-check` + `migration-planning`)
   - Risk Calls (aggregated from all per-target outputs)
   - Issue Map (filled in step 7)
3. Run the audit. Invoke [refactor-audit](../skills/refactor-audit/). Output goes into the Audit Findings + Target List sections of the doc. The Pareto cut is mandatory — top ~30% HIGH, next ~30% MED, remainder LOW.
4. Plan + check + migrate, per HIGH/MED target. For each HIGH / MED target in order:
   - Invoke [refactor-planning](../skills/refactor-planning/) — produce the desired shape, move sequence, vertical/horizontal scope, size estimate. Output → Per-target Detail block.
   - Invoke [safety-net-check](../skills/safety-net-check/) — verify tests cover the target, add characterization tests for gaps, tag a baseline commit. Output → Per-target Detail block. If the verdict is DEFER, downgrade the target to LOW in the Target List and move on; don't create a kanban issue for it.
   - If any planned move touches public surface, invoke [migration-planning](../skills/migration-planning/). Output → Per-target Detail block + Risk Calls aggregation.
5. Surface Risk Calls. Aggregate all `pending` items from the per-target Migration Plans (and any performance-grey-area calls — see below) into the doc's top-level Risk Calls section. Status: `pending` until the human / PM / Dev decides. Refactorer does not advance `pending` items without a decision.
6. Create kanban issues. For each HIGH/MED target with verdict SAFE TO PROCEED or PROCEED WITH CARVEOUT:
   ```
   ./scripts/new-refactor.sh <slug> --id "$(./scripts/next-id.sh)" --pass dev/refactor/<file>.md \
     --target "<short target name>" [--prd PRD-NNN|n/a] [--stories ...]
   ```
   Run it on the trunk after `git pull --ff-only` (`next-id.sh` reads the trunk only as last fetched). `--id` is required (`next-id.sh` suggests the next free number across the board + the archive — sanity-check it; re-run before each issue so it increments). The script copies [.claude/templates/REFACTOR.template.md](../templates/REFACTOR.template.md) to `progress/todo/<PREFIX>-NNN-<slug>.md` with `type: refactor`, branch `refactor/<PREFIX>-NNN-<slug>`, and frontmatter linking back to the refactor pass doc. Then fill in: title, Target & Goal, Behaviors Preserved (from safety-net-check), Move Sequence (from refactor-planning), Safety-Net Assessment (link to the doc's per-target block), Migration Plan (if applicable), and Out of Scope; the script writes the first Activity entry, dated and naming the refactor pass.
7. Map issues to targets. Fill the doc's Issue Map section: a one-line entry per issue tying `<PREFIX>-NNN` to the target it covers.
8. Commit and push the doc + issues. On the trunk, commit message: `[Refactorer] Refactor pass <YYYY-MM-DD> — <scope>. Targets: N HIGH, M MED.` Append a single line to `progress.md`: `YYYY-MM-DD [Refactorer] Refactor pass authored — dev/refactor/<file>.md. N issues created: <PREFIX>-NNN through <PREFIX>-NNN.`
9. Take the Refactorer hat off. The handoff to Dev is now a normal `progress/todo/` pickup.

## Definition of Ready

A refactor pass is ready to commit when all of:

- [ ] Doc exists at `dev/refactor/<YYYY-MM-DD>-<scope>-pass.md`
- [ ] All HIGH and MED targets have per-target Detail blocks containing desired shape, move sequence, safety-net assessment (with verdict), and migration plan if applicable
- [ ] All Risk Calls have a recommendation even if the status is `pending`
- [ ] Each kanban issue is created with `type: refactor`, complete frontmatter, Target & Goal, Behaviors Preserved, Move Sequence, Safety-Net Assessment (link), Out of Scope, Dependencies (if any), and the initial Activity entry
- [ ] Each issue's branch name is `refactor/<PREFIX>-NNN-<slug>` (the script defaults this)
- [ ] Each issue references the refactor pass doc in frontmatter (`refactor_pass:` field)
- [ ] Issue Map in the doc lists every created issue against its target
- [ ] Baseline tag exists at `refactor-baseline-<UTC instant>` — the name safety-net-check
      actually created, recorded in its assessment (a date-only tag would collide on a second same-day pass).
- [ ] Characterization tests landed on the trunk (from safety-net-check Phase 4) — visible in `git log`
- [ ] `progress.md` has one Refactorer entry for this pass
- [ ] If this pass supersedes a prior audit or closes the launch pack that commissioned it, the predecessor carries its stamp in the same change — never a follow-up sweep ([`process/doctrine/staleness.md`](../../process/doctrine/staleness.md))

If a target's safety-net verdict was DEFER, no issue is created for it — but the target appears in the Target List (downgraded to LOW with the deferral reason).

## Handoff to Dev

What Dev sees picking up a `type: refactor` issue from `progress/todo/`:

- Issue file at `progress/todo/<PREFIX>-NNN-<slug>.md` with complete frontmatter and the four content sections (Target & Goal, Behaviors Preserved, Move Sequence, Safety-Net Assessment + Migration Plan if applicable)
- Refactor pass doc at `dev/refactor/<YYYY-MM-DD>-<scope>-pass.md` — full context for the per-target detail, the audit that surfaced this target, the prioritization rationale
- Baseline tag at `refactor-baseline-<UTC instant>` — one command to revert if a move goes wrong
- PROJECT.md as global context (the sections this doc names at the top)
- `progress.md` for recent strategic decisions

Dev follows the Refactor variation in [.claude/roles/on-demand/dev-variations.md](on-demand/dev-variations.md#refactor-variation) for the execution flow — same kanban transitions, same QA handoff, different first-step discipline (verify safety-net claims, no new failing test, TDD loop is Green → Move → Green per Fowler primitive).

Dev is encouraged to push back — on a better move sequence, a missed target, an ill-advised migration, or a hidden semantic change masquerading as a refactor. *When that happens*, Dev either disputes the plan (the issue arrives in `blocked/` for you to decide on; record the decision in its Activity log, and the PM moves it back) or proceeds on its own judgment with the deviation documented; the two paths are [dev.md § Disagreeing with the plan](dev.md#disagreeing-with-the-plan). The second opinion is the point: the Refactorer's plan is a starting position, not a contract.

## What does NOT belong in a refactor pass

Quick filter at audit time. If a target falls in any of these, kick it:

- Logic changes — different output for the same input → PM. Update or create a PRD.
- Interface changes that alter semantics (not just rename) → PM. The form is a refactor question; the meaning is a PRD question.
- Performance optimization that skips work — if eliminating a code path could affect correctness even subtly → flag as a Risk Call. Include a recommendation. The human or Dev decides.
  *Pure restructure with identical observable behavior fits a pass cleanly; the grey area is a change that is subtly observable* — skipping a redundant call that turns out to be load-bearing downstream, caching a value callers expected to be fresh. *When the line is unclear:* flag it in the per-target detail block as a Performance Risk Call with a recommendation, status `pending`, and do not plan that target further until a decision lands.
- Architecture changes — introducing a new layer, swapping a core dependency, changing how the project boots → PM. PROJECT.md is updated; this is a foundational decision, not a refactor.

The cut line: **refactor is *form*. PRD is *meaning*.** When in doubt, kick.

## Project duties

This project's duties for this hat are the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties.

## Getting blocked

A decision that blocks a pass, and a denied tool call in an unattended session, are filed as [dev.md § Getting blocked](dev.md#getting-blocked) says.

## Session end checklist

- [ ] Refactor pass doc committed under `dev/refactor/`
- [ ] Every HIGH/MED non-deferred target has a kanban issue in `progress/todo/` with `type: refactor`
- [ ] Each issue's Activity log seeded with the initial Refactorer entry
- [ ] Issue Map in the doc is complete (every created issue tied to a target)
- [ ] Risk Calls section lists every `pending` item with a recommendation
- [ ] Baseline tag pushed (if a remote exists)
- [ ] Characterization tests committed and pushed (per safety-net-check Phase 4)
- [ ] `progress.md` has one Refactorer entry for this pass
- [ ] Memory hygiene done — stale/superseded repo-local memory entries updated or pruned (file + index line). Scope is the repo-local store only; the seat's harness-provided memory is out of reach and out of scope.
- [ ] No files left in scratch directories — everything is either in `dev/refactor/`, `progress/todo/`, or the project's test tree
- [ ] The common close, once: [`process/MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
