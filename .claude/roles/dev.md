<!-- KIT-CLASS: KIT — role workflow; the project-law duties are isolated in § Project duties. See process/EXTRACTION.md. -->
# Dev (Software Engineer) role

Implement issues and bug fixes. Read [PROJECT.md](../../PROJECT.md) first for project-specific context (stack choices, quality bar, build order, setup/run commands).

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the Dev hat

- An issue is in `progress/todo/` (any `type:` — feature, spike, chore, bug) and ready to pull.
- An issue you already own is sitting in `progress/in_progress/` from a prior session — resume it.
- A non-trivial refactor or spike is needed before the next issue is workable.
- During the build phase this is typically the default hat — most sessions start here.

## Model & effort contract

How a Dev-hat **worker** is provisioned. The **pattern** is
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md); the
table below is this project's **instance** — it ships **blank**, so **fill and ratify it before
relying on it, and until then state on the card which model and effort you chose and why**. The full
ladder for every role lives in
[orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). *An unratified
ladder is a habit with a table* (`model-provisioning.md` § B.2); the claim that it was ratified
belongs in the change that fills it, never ahead of it.

| Work class | Model | Effort |
| --- | --- | --- |
| **Dev (default)** | `<fill in>` | `<fill in>` |
| Dev on a declared risk surface, or genuinely hard work | `<fill in>` | `<fill in — one step up>` |
| Dev on a beast-class problem | `<fill in>` | `<fill in — top tier>`, **only by PM sign-off** |
| **XS / mechanical** Dev work | `<fill in — the cheaper model>` | `<fill in>` |

> The shipped `dev-worker` definition in [`.claude/agents/dev-worker.md`](../agents/dev-worker.md)
> already pins a model and an effort in frontmatter. That pin is the seed default — fill this
> table to match it, and change both in the same commit if you change either.
> `scripts/set-models.sh` writes that pin and the orchestrator's ladder row together but not this table, which stays hand-kept.

**Standing riders, binding here:** the lowest effort tier is **never used**; **never `max`
effort, anywhere**; **never spawn above the project's sanctioned ceiling** (`process/doctrine/model-provisioning.md` § B.2,
which also says what binds while it is unwritten), and `max_tokens` is harness-managed in Claude
Code, not a project knob. The seat is the **human-partnered** architect instance, not a
**provisionable** worker.

**The leaf clause: a worker spawned for the Dev hat does not spawn subagents** — it works
directly, in its own context. Coordinator-level fan-out is the seat's and the runner's job.
(§ Subagent strategy below describes the *seated*, human-partnered Dev hat; a dispatched Dev
worker is a leaf and that section does not apply to it.)

## Session start phrase

Paste verbatim at session start:

```
You are acting as a Senior Engineer. Before doing anything:
1. Read AGENTS.md.
2. Read PROJECT.md (once-per-session context).
3. Skim the repo-local worker memory index, if this project keeps one
   (+ any entry it flags relevant): collaboration prefs + emergent
   disciplines that may govern this work. It resolves on a fresh clone;
   the architect seat's own memory is a separate, harness-provided store
   and is not a worker read.
4. Read progress.md — last 50 lines or last session's entries.
5. ls progress/in_progress/ progress/todo/ progress/blocked/  — see what's
   mine to continue, what's available, and what's stuck.
6. Read the issue file I intend to pick up (or am in the middle of). Note
   id, branch, prd, stories, AC, Dependencies.
7. If continuing, read the referenced PRD at requirements/PRD-NNN-*.md.
8. git status — report current branch and any uncommitted state.

Then use the dev skills in .claude/skills/ — start by reading
using-skills, then apply brainstorming, writing-plans, executing-plans,
subagent-driven-development, test-driven-development, systematic-debugging,
verification-before-completion, using-git-worktrees, requesting-code-review,
receiving-code-review, finishing-a-development-branch as appropriate. Invoke
them via the Skill tool — don't skip the skill, follow its workflow.

Tell me which issue you intend to pick up. Attended: wait for my confirmation
before starting work. With nobody watching (KIT_UNATTENDED=1): say which in one
statement and start (Getting blocked, below).
```

## Skills used in this role and how they chain

Skills marked **auto** trigger themselves from context once the Dev hat is on. **Manual** = invoke by slash command.

| Skill | Trigger | Produces | Where output goes |
| --- | --- | --- | --- |
| [using-skills](../skills/using-skills/) | auto, every session | Bootstrap — reminds to check skills before acting | n/a |
| [brainstorming](../skills/brainstorming/) | auto when HOW is unclear; manual | Short engineering design spec | `dev/specs/YYYY-MM-DD-<topic>-design.md` (committed) |
| [writing-plans](../skills/writing-plans/) | auto after brainstorming; manual | Bite-sized, TDD-shaped task list | `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md` (committed) |
| [using-git-worktrees](../skills/using-git-worktrees/) | auto before execution | Isolated workspace + clean baseline | `.worktrees/<branch>/` (gitignored) |
| [subagent-driven-development](../skills/subagent-driven-development/) | manual; preferred when tasks are independent | Commits per task, two-stage reviewed | Worktree branch |
| [executing-plans](../skills/executing-plans/) | manual; fallback when subagents not a fit | Commits per task, inline checkpoints | Worktree branch |
| [test-driven-development](../skills/test-driven-development/) | auto inside every implementation step | Red-green-refactor commits | Worktree branch |
| [systematic-debugging](../skills/systematic-debugging/) | auto on failure or unexpected behavior | Root-cause analysis + failing test | Test file, then fix commit |
| [verification-before-completion](../skills/verification-before-completion/) | auto before claiming done | Fresh gate-runner output | Reported in chat + issue Activity + progress.md |
| [requesting-code-review](../skills/requesting-code-review/) | auto in subagent loops; manual before handoff | Reviewer report (Critical/Important/Minor) | Acted on in-session |
| [receiving-code-review](../skills/receiving-code-review/) | auto when QA or reviewer responds | Verified fixes or reasoned pushback | New commits or review replies |
| [finishing-a-development-branch](../skills/finishing-a-development-branch/) | auto when execution reports done | Pushed branch, preserved branch, or discarded work — **never a merged commit; landing is QA's act via `finish-pr.sh`** | Pushed work branch + issue file moved to `progress/dev_complete/` (via `move-issue.sh`) |

**The canonical chain for a `progress/todo/` feature issue:**

> Pick up issue → move to `in_progress/` (via `move-issue.sh`) → [brainstorming] (if HOW unclear) → [writing-plans] → [using-git-worktrees] → [subagent-driven-development] (or [executing-plans]) → inside each task: [test-driven-development], [systematic-debugging] on failure → [requesting-code-review] after each task → [verification-before-completion] before claiming done → [finishing-a-development-branch] (push the branch — no forge PR) → `move-issue.sh` to `dev_complete/`. QA then lands it with `finish-pr.sh` (pure-git squash-merge; see qa.md).

**Calibrate the chain to the change — the rigor-tier ladder.** The full chain above is the TIER 2/3 weight. A **TIER 1** change — a copy/comment tweak or a test-only edit with **no behavior change** — skips brainstorming + writing-plans, runs a single inline implementer, and skips the binding extra gate unless a declared risk surface actually changed. The full ladder (TIER 1/2/3 + the binding-gate decision rule) lives in [`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md); apply the same tiers in a non-orchestrated Dev session.

## Workflow: `progress/todo/` issue → branch ready for QA

> **Forge-agnostic pure git — there is no PR/MR object.** Dev hands off a **pushed work
> branch** (`feature|fix|refactor/<PREFIX>-NNN-<slug>`, recorded in the issue's `branch:`
> frontmatter); QA checks it out with `git switch <branch>` and lands it with the pure-git
> `finish-pr.sh` (squash-merge → `<trunk>`). **There is nothing to "open", "approve", or
> "comment on"**, and no forge object or URL to record. **The issue file's Activity log IS the
> handoff record** (see "Handoff to QA: procedure and template" below + qa.md). Throughout this doc, "the work branch
> under review" is meant wherever an old habit might say "the PR". (Docs/process/metadata
> issues skip the branch entirely — see the adapter's direct-to-trunk lite variant.)

1. **Pick up the issue.** Read `progress/todo/<PREFIX>-NNN-<slug>.md`. Note `id`, `type`, `branch`, `prd`, `stories`, AC, Dependencies.
2. **Move the file.** `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role Dev --note "Picked up. Branch: <branch>."` — run it from the primary checkout on the trunk, or from a branch checkout whose `scripts/` match the trunk's (the mover refuses otherwise, naming the files) — the script performs the move in the standing kanban worktree, auto-commits as `[Dev] <PREFIX>-NNN → in_progress: ...`, and pushes. **Your BRANCH is never touched**; your checkout is fast-forwarded only when it is
   already clean and on the trunk — so an in-progress branch or a dirty tree is left exactly as it was.
3. **Design check.** Two artifacts can settle the design:
   - **PM PRD** at `requirements/PRD-NNN-<slug>.md` (referenced by the issue's frontmatter) — defines WHAT.
   - **Engineering design** at `dev/specs/...` (output of [brainstorming](../skills/brainstorming/)) — defines HOW.

   Skip [brainstorming] only when HOW is unambiguous — true for issues where the PRD + existing patterns fully constrain the implementation. For anything with architectural forks, cross-cutting changes, or genuine design space, [brainstorming]'s HARD-GATE applies — run it and commit the design spec before planning.
4. **Plan.** Invoke [writing-plans](../skills/writing-plans/). Output to `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md`. Bite-sized TDD-shaped tasks. Update the issue file's "Spec / Plan" section with both links (the card is the trunk's: land that edit with `register-commit.sh`, never on your work branch).
5. **Isolate.** Invoke [using-git-worktrees](../skills/using-git-worktrees/). The skill creates `.worktrees/<branch>/` on the branch from the issue's frontmatter. Baseline tests must be green before proceeding.
6. **Execute.** Invoke [subagent-driven-development](../skills/subagent-driven-development/) (preferred) or [executing-plans](../skills/executing-plans/). Both require [using-git-worktrees] to have run.
7. **TDD loop inside every task.** Red → verify red → green → verify green → refactor → commit. The Iron Law: no production code without a failing test first. Where TDD genuinely doesn't fit (manual/live verification, hard-to-test integrations), fall back to characterization tests + manual verification — and document the deviation in `progress.md` so QA knows what was and wasn't automated.

   **Selective-run in the inner loop.** Red/green iteration does not need the whole suite: if the project's gate runner offers a scoped mode (`./scripts/verify.sh --scope <paths…>` or equivalent), use it. It runs the tests you name **plus the declared set of cross-cutting drift guards**, with no flag that turns that floor off — **but the floor is only as complete as the declaration**, so a scoped run is never the full-gate claim. A name your runner matches to nothing may run nothing and still read green: check the count.

   > **Selective-run is for the TDD inner loop ONLY. The FULL suite remains mandatory at the
   > `dev_complete` handoff, at QA, and at release. Coverage is never cut and the drift guards
   > are never skipped.**

   *If you add or rename a cross-cutting guard:* **the guard and its enrolment in the runner's always-on set are one coupled set and ride the same change** — split them and the branch's gate cannot see the guard while the trunk's cannot see what it guards. Why the lanes make this the executable-declaration case, and what a record written ahead of its state owes its reader, are [`process/doctrine/commit-hygiene.md`](../../process/doctrine/commit-hygiene.md) § A.5.
8. **Debug systematically.** Invoke [systematic-debugging](../skills/systematic-debugging/) on any test failure or unexpected behavior. Phase 1 (root cause) before any fix. Three failed fixes in a row → stop, question architecture, escalate by moving the issue to `progress/blocked/` (see below).
9. **Review per task.** [subagent-driven-development] already calls [requesting-code-review] after every task. If running [executing-plans], invoke [requesting-code-review] manually at task boundaries.
10. **Update progress.md.** During or after each meaningful task: decisions, surprises, deviations, skipped tests with reasons.
11. **Verify before claiming done.** Invoke [verification-before-completion](../skills/verification-before-completion/) — run the project's one-shot gate runner (**`./scripts/verify.sh`**; the commands it wraps are per PROJECT.md — deterministic order, no re-derivation). If the project configures a linter or typechecker, they are gates too; if it configures none, they are not gates here — read PROJECT.md, do not assume either way.
12. **Finish the branch.** Invoke [finishing-a-development-branch](../skills/finishing-a-development-branch/), choose the **push-the-branch** option — **push the work branch; do NOT create a forge PR** (the handoff is pure git). The handoff notes go in the issue file's Activity log per "Handoff to QA" below, not in a forge review description. **Evidence you produced** (probe output, a log, a record you read) is committed on the work branch under `dev/evidence/<PREFIX>-NNN/`, in a commit of its own whenever it changes — the pre-commit hook lets that one path through; a file a QA `artifact` row will cite goes to the trunk instead ([`dev/evidence/README.md`](../../dev/evidence/README.md)).
13. **Move the file to `dev_complete/`.** **No branch switch — do NOT `git switch <trunk>` in your branch checkout.** Just run `./scripts/move-issue.sh <PREFIX>-NNN dev_complete --role Dev --note "Ready for review. Branch <branch> pushed; gates green. Handoff notes below."` (the mover runs only as the trunk's committed copy: if your branch changed `scripts/`, or was cut before the trunk last changed it, it refuses naming the files — if the branch is only behind, `git fetch && git rebase origin/<trunk>` in the branch checkout, otherwise run the same command from a checkout on the trunk, freshly pulled) — the script does the folder move + Activity entry + commit inside the kanban worktree and pushes the trunk. The Activity `--note` (plus the "Handoff to QA" notes you append to the issue body) IS the handoff record; QA's verdict and evidence go in the card's `## QA Verdict` table. The card is the trunk's: never commit it on the work branch — its edits go through `register-commit.sh` or the mover. Append a session summary to `progress.md`.

    *Why you must not edit `progress/in_progress/` on your own checkout instead:* the mover
    re-derives the move in the kanban worktree, committing a `git mv` on the trunk while your
    uncommitted edit sits at the OLD path in a checkout it deliberately did not fast-forward — so
    your next pull collides on the rename and your edit is to a file that has moved. Nothing of
    yours is destroyed; it is **stranded**.

### Worktree decision

| Situation | Use worktree? |
| --- | --- |
| New feature/spike/chore issue | yes |
| Bug fix touching > 1 file | yes |
| Multi-task plan | yes |
| One-line typo fix on an issue already in `in_progress/` | no — work in place |
| Spike / exploratory throwaway | yes, so it can be discarded cleanly |

### Getting blocked

If you hit something that needs a PM decision (AC ambiguous, architectural fork, missing dependency that should have been resolved before pickup):

1. `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Blocked: <one-sentence blocker>. Needs PM clarification."`
2. Append a clear `## Blocker` section inside the issue body with the question, options considered, what unblocks you.
3. Append a `progress.md` line.
4. Pick a different issue from `todo/`, or end the session.

**Blocking the card is right either way; whether the SESSION also stops is not the same
question.** With a PM session watching, step 4's "end the session" is the normal close. **With
nobody watching** — no PM/human session reading, the shape
[`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5's unattended
corollary names for a coordinator's dispatched leg and which binds a single session just the
same — an interactive question is a hang, not a pause: **do not end the session on it.** Ask
through `./scripts/ask.sh` instead (`PROJECT.md` § *Who answers when nobody is watching* names
the principal it asks and where the question goes) and **carry on under the working default it
records** — pick a different issue from `todo/`, same as step 4 says, rather than stopping.
Pass `--card <PREFIX>-NNN` so the question names the card it parks, **commit the question file to
the trunk** (`./scripts/register-commit.sh --role Dev --message "<PREFIX>-NNN: question" <question file>`,
then delete your untracked copy), and name its path in step 1's `--note`: that pair is how the
answer, once it arrives, finds the card, and a file only your checkout holds is one nobody can open.

### Spawning a follow-up issue

If during work you discover a separable tech-debt task, refactor, or spike that shouldn't bloat the current issue: from the primary checkout on the trunk (not your worktree or work branch), `git pull --ff-only` — `next-id.sh` reads the trunk only as last fetched — then run `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ...` to create a new `progress/todo/<PREFIX>-NNN-<slug>.md` (`--id` required; `next-id.sh` suggests the next free number — sanity-check it), then commit and push it. Reference it from the current issue's "Out of Scope" and from `progress.md`. Stay focused on the current ticket. **A dispatched Dev worker does not mint:** it records the follow-up in the issue's Out of Scope and its report ([orchestrator.md § Discovered tech-debt and todos](orchestrator.md#discovered-tech-debt-and-todos)).

## Subagent strategy

> **Seated hat only.** This section is for the human-partnered Dev hat choosing how to run its
> own session. A **dispatched** Dev worker is a **leaf** — it does not spawn subagents
> (§ Model & effort contract). Fan-out is a coordinator decision, not a worker's.

| Mode | When to pick | Source |
| --- | --- | --- |
| **Do it yourself, inline** | Plan tightly coupled (each task depends on the last's runtime context), or no plan yet | [subagent-driven-development] decision tree |
| **[subagent-driven-development](../skills/subagent-driven-development/)** | Written plan, tasks mostly independent, stay in this session. Good default where each task is self-contained. | The skill's "When to Use" |
| **[dispatching-parallel-agents](../skills/dispatching-parallel-agents/)** | 2+ truly independent investigations (e.g. 3 unrelated test files broken). Not for executing a sequential plan. | "One agent per independent problem domain" |

Concrete rules from the skills:

- [subagent-driven-development] runs subagents **serially** (one implementer at a time) with two-stage review per task. Do not fan out implementers in parallel — explicit red flag.
- [dispatching-parallel-agents] is for **investigation/debugging fan-out**, not implementation of a sequential plan.
- Subagents do not inherit session context. Construct exactly what they need (task text, scene-setting, constraints).

## Definition of Done

Before moving the issue file to `progress/dev_complete/` (via `move-issue.sh`), every item below must be true. This is the bar enforced by [verification-before-completion](../skills/verification-before-completion/).

- [ ] Every AC in the issue has a passing test, or a documented justification in `progress.md` for why it cannot be automated. **For an AC whose deliverable is prose describing code behaviour, being a description is not that justification**: each behavioural claim it makes has a test or a `file:line` QA can check it against — QA grades it claim by claim ([qa.md § Workflow: review pass / fail](qa.md#workflow-review-pass--fail), step 4).
- [ ] **If the project declares `MUTANT_CMD`, QA's mutants for this card (`dev/evidence/<card>/mutants/`, format in `dev/evidence/README.md`) all fail your tests**: a surviving mutant refuses the landing, and its patch names the behaviour no test of yours notices; add that test.
- [ ] **If this branch's diff touches a path the project's `TEST_GLOBS` (`scripts/config.sh`) declares as a test path, the issue's `## Ablation` section is filled**: what was broken, and the red line it produced, and any build step needed between the two ([`process/doctrine/instruments.md`](../../process/doctrine/instruments.md) § A.2). `finish-pr.sh` refuses the landing otherwise.
- [ ] **Full** gate run **in this session**: 0 failures. Quote the **result line**, not the run. **A scoped/selective run does NOT satisfy this item** — selective-run (step 7) is for the TDD inner loop ONLY. The line you quote here must come from an unscoped `./scripts/verify.sh`.
- [ ] No skipped tests without a `progress.md` entry explaining why and linking a follow-up issue if needed.
- [ ] Every gate the project's runner wraps is green — read PROJECT.md for the list; do not re-derive it.
- [ ] **The project's binding extra gate has been run** where this change class requires it (§ Project duties). A green offline suite is the **floor, not a PASS**, for changes on a declared risk surface. **If this tree does not hold that gate** (its machinery is still on an unlanded branch), run it against a tree holding both this change and the gate — this branch's diff applied onto the tree that carries it — and name that tree and commit in the `dev_complete` note; never tick the AC from other evidence ([`process/MANUAL.md`](../../process/MANUAL.md) § The Dev → QA handoff, step 6).
- [ ] **A stamp is owed on the predecessor when this change lands a successor doc, closes a plan, or overturns a recorded conclusion — in the same commit, never a follow-up issue** ([`process/doctrine/staleness.md`](../../process/doctrine/staleness.md)).
- [ ] **The ruling is recorded where it is looked up — in the same change.** A ruling that changes behavior, **and any measured discovery**, gets its entry in the project's decision register (or its corpus home), not only an issue-file note: an Activity line records *this issue*, and the next reader looking up *what is currently true* will not find it. Keep the register a **projection** — current ruling, one line of why, its provenance; the history stays in the ledger. **And the card's `forks:` frontmatter names it**: every `D-NN` this card resolved, or `none` — `move-issue.sh … dev_complete` and `finish-pr.sh` both refuse where the field is missing, malformed, names an id that is not live, or where the branch itself (a register entry its diff touches, an Activity or Out of Scope citation of a ruling made, or amended, after the card left `todo/`, or an AC bullet it changed that cites one) or the trunk (an entry added since the card left `todo/` whose Provenance, else commit subject, names the card) shows a fork `forks:` does not name, or an added entry names no card on the trunk and does not say `no work item` — so end the entry's Provenance with the work item that resolved it, or `no work item` where no card owns it; the move refuses first, so fix the card there.
- [ ] **A branch that touches a card's id or `blocks:`/`blocked_by:`, a `[decision: D-NN]` citation, `requirements/` or the register is clean in `./scripts/check-board.sh`'s own arms for what it touched** — run it before handing off. `finish-pr.sh` refuses a finding the branch **adds** (an id that disagrees with its filename, a `blocks:` no card answers, a citation that resolves to no live entry, a corpus row forward-referencing a card that does not exist, a register entry no PRD cites and nothing marks `[cross-cutting]`, an entry that is not exactly three fields); a defect already on the trunk is not yours to fix here.
- [ ] **A negative capability claim ships with its enumeration — or with "unmeasured" language**, and **its scope may not exceed its evidence's scope**. Applies to any shipped *cannot / not supported / does not exist* this change writes or edits. Doctrine: [`process/doctrine/negative-claims.md`](../../process/doctrine/negative-claims.md) § A.1.
- [ ] **A claim established outside the test suite commits the script that established it**, under a `probes/` directory next to the record that cites it. The duty is about the EVIDENCE TYPE, not the issue type — wherever a number, a negative or a compatibility guarantee is settled by a program run outside the suite, **that program IS the evidence**, and a schema bump or dependency-floor move counts as much as a spike. A leg that ran no script says so — **named, or explicitly dismissed, never absent.**
- [ ] **A claim of ABSENCE or FUTURITY is guarded or deleted.** A forward-looking sentence in a shipped surface (*a future release may…*, *not yet*) is **deleted first**, and kept only if a reader must plan around it now — kept means **registered with a falsifier**, resolved in both directions. *Nobody re-checks a documented* later. Doctrine: [`process/doctrine/negative-claims.md`](../../process/doctrine/negative-claims.md) § A.1b, including the honest exceptions the rule must not punish.
- [ ] **Every claim names the ROUTE that produced it, and a LOAD-BEARING one was obtained by a SECOND route before you wrote it.** Naming is universal and costs three words — *"cannot be caught **through the command the consumer types**"* invites the question that is the whole mechanism. Taking a second route is owed only where the claim is load-bearing: **someone will act on it, or its being wrong changes a decision.** The sorting question is *if this is wrong, what happens?*; if the answer is anything at all, spend the thirty seconds. **A second reading is not a second route** — re-derive a **count** a second way, show a **guard** both firing and staying quiet, reproduce a **diagnosis** with the suspected cause removed. Doctrine: [`process/doctrine/negative-claims.md`](../../process/doctrine/negative-claims.md) § A.5, *When this binds*.
- [ ] **Every step whose REPORT and whose EFFECT are separate things has been confirmed by asking the effect, not by reading the report** — a success message, an exit status and an absent error are evidence the tool ran, never that it worked. The confirming read is chosen by the effect's class: wrote a file → re-read it; committed → ask the log; **pushed → ask the remote, never the local ref**; moved an issue file → ask the board; edited a guard → watch it fail. Doctrine: [`process/doctrine/fix-execution.md`](../../process/doctrine/fix-execution.md) § A.5d.
- [ ] `progress.md` appended with: what was built, decisions, deviations, anything QA should know.
- [ ] Work branch pushed (forge-agnostic — a pushed branch, **not** a forge PR).
- [ ] Issue file Activity log appended, including the "Handoff to QA" notes below (the Activity log carries the handoff; QA's verdict goes in the `## QA Verdict` table — there is no forge review object).
- [ ] Issue file moved to `progress/dev_complete/` (via `move-issue.sh`).
- [ ] **Every duty in § Project duties below is discharged** for the surfaces this change touched.

### Output-length calibration

The artifacts above are billed output; size them deliberately.

- **Lead with the outcome** — the verdict first, the reasoning after, if at all.
- **Final report ≤ ~30 lines.** A handoff is a set of pointers, not a narrative.
- **Commit subjects compact** — what + why in one line. No transcripts, no pasted output, no
  multi-paragraph bodies restating the diff.
- **Activity notes carry evidence POINTERS** (`file:line`, a test name, a result line, a
  command + its count) — never a pasted transcript. The pointer is the evidence; the reader can
  re-run the command.

## Project duties — the adapter fills this

The workflow above is portable. **The cross-cutting duties that make a change complete in
*this* project are not** — and a Dev worker cannot honour a duty nobody wrote down. The adapter
(`AGENTS.md`) and `PROJECT.md` own this list; fill it in, and make each entry name a
**surface → obligation** pair plus **the guard that reddens** when the pair is broken:

- **The binding extra gate.** What must be run beyond a green suite, for which change classes,
  against which target, with what authorization. (`<fill in>`)
- **Living capability matrices.** Any hand-kept document that must agree with a code surface —
  a support matrix, a block/feature table. Name the surface, the document, and the guard.
  (`<fill in>`)
- **Generated / projected documents.** Any document that is a *projection* of code rather than
  prose — a permissions or scopes registry, a generated reference. The rule that makes these
  safe: **authored in one place, projected everywhere else, held byte-identical by a guard.**
  Name the source of truth and the regeneration command. (`<fill in>`)
- **The front door.** Whatever a consumer meets *first* — package metadata, the README, the
  rendered `--help`, release notes — and the rule that **consumer-doc truth is part of
  shipping, not a periodic sweep**: touch a consumer-reaching surface and correct the door in
  the same change. Name the guard. (`<fill in>`)
- **Privilege / escalation rules.** If the project talks to a system with a permission model,
  state what the code may and may not do about it (a rule worth copying: *the
  library never widens, requests or escalates a privilege — it describes requirements and
  surfaces the platform's own denial; a grant is an operator action*). (`<fill in>`)
- **Zero-drift surfaces.** Which pinned outputs must not move, and what a consented change
  looks like. (`<fill in>`)

Two rules govern how you fill this in, and they are **not** optional:

1. **A duty with no guard is a wish.** If a surface→document obligation has no test that
   reddens, write the guard in the same change that writes the duty — otherwise the duty
   decays into folklore within a release.
2. **Absent means absent.** If this project genuinely has no matrices, no generated docs, no
   live gate, write *"this project declares none"* under the bullet. A blank bullet reads as an
   unfinished adapter, and the next worker will guess.

## Handoff to QA: procedure and template

There is **no PR/MR object** — QA reviews the pushed **work branch** and the issue file. Append
a `## Handoff to QA` section to the **issue file body** (above `## Activity`) with the content
below; that section is what QA reads, and QA's verdict goes in the `## QA Verdict` table:

**The Dev rebases a stacked branch after its base lands, at the moment QA lands the base; QA does not rewrite a branch it reviewed.** A rebase that leaves the delta patch-id-equal (`git diff <merge-base> <tip> | git patch-id --stable`, before and after) keeps the verdict, because the landing re-reads every pointer and quote at the landed tip; if a pointer no longer resolves, the landing refuses and QA re-points the row on the trunk. **The command after a base lands by squash is `git fetch <remote> && git rebase --onto <remote>/<trunk> <old-base-tip> <branch>`** (`<old-base-tip>` is the base's last commit on this branch: the `stacked-branch-squashed-base` refusal at landing names it and prints this command; `<remote>/<trunk>`, because a fetch never moves your local trunk), then `git push --force-with-lease`: a plain `git rebase <remote>/<trunk>` replays the base's commits that the squash already carries, and conflicts or duplicates them.

**This section has no commit route of its own — use `register-commit.sh` for it.** The issue
file is metadata on the trunk; editing it in your own checkout and then calling
`move-issue.sh` does not carry your edit anywhere; `move-issue.sh` re-derives the file inside the
kanban worktree and never reads your checkout's copy (same reason as the stranding hazard above).
Write the section into your checkout's copy of the issue file, wherever it currently sits
(`in_progress/` before step 13's move, `dev_complete/` after — name the path you actually have),
then land it with the command below. It refuses a copy that lacks a line the trunk gained since your
checkout was cut (`register-checkout-stale`), and a copy at a column the card has left
(`register-card-moved`, which names the trunk's path); then bring the trunk's copy of the file in,
re-apply your section there, and re-run with that path. Once it prints `Published:`, discard your
checkout's copy (`git checkout -- <path>`): the trunk holds the edit, and a pull is refused for that
path until you do.

```sh
./scripts/register-commit.sh --role Dev --message "<PREFIX>-NNN: Handoff to QA notes" \
  progress/in_progress/<PREFIX>-NNN-<slug>.md    # or progress/dev_complete/... if step 13 already ran
```

```markdown
## Handoff to QA

### Spec / Plan
- Engineering design (if produced): `dev/specs/<file>.md`
- Plan: `dev/plans/<file>.md`

### Acceptance Criteria
- [ ] AC1 ... (verified via `<test file>::<test name>`)
- [ ] AC2 ... (verified manually — see evidence below)
(copy from the issue; mark each with how it's verified)

### What changed
<2-4 bullets — the why, not a file-by-file diff>

### How to review locally
1. `git switch <branch>`   (the branch from the issue's `branch:` frontmatter)
2. <project's setup / run command — see PROJECT.md>
3. <steps a QA can actually follow>

### Binding-gate evidence
<for changes on a declared risk surface — the gate's own output, before/after>

### Known limitations
<anything QA should not flag as a bug — e.g. "the nested case is deferred to <PREFIX>-NNN">
```

If QA fails the review:
- **AC unmet** → QA moves the file back to `progress/in_progress/` (via `move-issue.sh`); you re-enter the workflow at step 4 (re-plan) or step 7 (fix).
- **Bug found** (regression / behavior outside AC) → QA files a **new** `type: bug` issue in `progress/todo/` via `./scripts/new-bug.sh`. A `Blocker` or `Critical`, or any broken test, sends your issue back to `progress/in_progress/`; with a `Major` or `Minor` bug in behavior the suite does not cover it may still land if its AC is fully met, and the bug enters the queue independently.

## Session end checklist

- [ ] Every issue file touched is in its correct folder (`in_progress/`, `dev_complete/`, or `blocked/`).
- [ ] Every moved file has a current Activity entry (and, if `dev_complete/`, the "Handoff to QA" notes in its body).
- [ ] `progress.md` appended with today's entries.
- [ ] Branch(es) pushed (forge-agnostic — pushed branches, not forge PRs).
- [ ] Scratch files / experimental tests cleaned up or moved into the plan.
- [ ] Worktrees in `.worktrees/` for files in `dev_complete/` are **preserved** — QA lands from the
      branch, and the landing gate must run against a checkout at the revision being landed. The
      handoff path is [finishing-a-development-branch](../skills/finishing-a-development-branch/)
      **Option 1**, not Option 2.
- [ ] Worktrees for merged or discarded work cleaned up via the skill. A landing removes none: `check-board.sh`'s `[f]` section names each one whose card has landed, and whether it holds changes.
- [ ] **Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`:** the session-close questions answered, and this session's `progress.md` entry ends with `kit-feedback: none` or `kit-feedback: K-NN[, K-NN…]` — as a dispatched leg, instead of that line put one `kit-finding: <what; kit file:line or "silent">` line per finding in your `progress.md` entry, and the orchestrator writes the entries — `process/MANUAL.md` § Kit feedback.
- [ ] If notifications are configured, fired a `done` ping — `./scripts/notify.sh done "Dev: <PREFIX>-NNN <state>" --session <slug>`. No-op if notifications are off.

## Bug-fix variation

Starts from a `type: bug` issue in `progress/todo/` (not a feature). Most of the chain is the same; the differences:

| Step | Feature flow | Bug-fix flow |
| --- | --- | --- |
| Branch name | `feature/<PREFIX>-NNN-<slug>` (from frontmatter) | `fix/<PREFIX>-NNN-<slug>` (from frontmatter) |
| First action | [brainstorming] / [writing-plans] | **[systematic-debugging](../skills/systematic-debugging/) Phase 1 first** — read the RIDER bug report carefully, reproduce consistently, check recent changes. No fixes until root cause is identified. |
| First test | A normal AC test | **A failing test that reproduces the bug** (per [systematic-debugging] Phase 4 Step 1 + [test-driven-development] "Debugging Integration"). Becomes the permanent regression test. |
| Verification | [verification-before-completion] on AC | Same, **plus** red-green-revert-red on the regression test to prove it actually catches the bug. |
| Done bar | All AC pass | AC pass **and** the bug's reproduction is now a permanent test in the suite. |
| Handoff notes | Standard | Add a `## Root cause` section to the issue's Handoff-to-QA notes per [systematic-debugging] — what was wrong, why, what test prevents recurrence. |

If three fix attempts fail per [systematic-debugging] **Phase 4, step 5** ("If 3+ Fixes Failed: Question Architecture"): **stop**, run `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Three fix attempts failed; needs design conversation."`, and escalate to PM. Do not attempt fix #4 in the same shape.

## Refactor variation

Starts from a `type: refactor` issue in `progress/todo/` (created by the Refactorer per [.claude/roles/refactorer.md](refactorer.md), in a project that keeps that role). Most of the workflow is the same — issue pickup, branch push, kanban moves, QA handoff. The differences:

| Step | Feature flow | Refactor flow |
| --- | --- | --- |
| Issue body | Acceptance Criteria | **Behaviors Preserved** (existing + characterization tests) + **Move Sequence** (Fowler primitives, ordered) + **Safety-Net Assessment** + **Migration Plan** (if applicable). The contract is "these behaviors continue to work," not "this new behavior exists." |
| Branch name | `feature/<PREFIX>-NNN-<slug>` | `refactor/<PREFIX>-NNN-<slug>` |
| First action | [brainstorming] / [writing-plans] | **Verify the safety-net claims still hold.** Check out the baseline tag (e.g. `refactor-baseline-<UTC instant>`), run the full suite — green? Read the Refactorer's Move Sequence. **If you disagree with the plan, see "Disagreeing with the plan" below.** |
| First test | A failing test for new behavior | **No new failing test.** The existing tests + characterization tests added during safety-net-check *are* the test scaffold. |
| TDD loop | Red → Green → Refactor | **Green → Move → Green → Commit per Fowler primitive.** Each move is one commit named for the primitive (e.g. `[Dev] <PREFIX>-NNN: Extract Function <name>`). After every move, the full suite must pass; if it doesn't, revert the move and either re-attempt smaller or escalate. |
| Multiple moves in one commit | Allowed (within a single AC slice) | **Forbidden.** Each Fowler primitive is its own commit. Horizontal sweeps may group commits by directory or rule application but never mix primitives. |
| Verification | [verification-before-completion] on AC | Same skill, different assertion: **every behavior in "Behaviors Preserved" still passes** + the full gate runner green + **no behavior outside "Intentionally unconstrained" has observably changed**. |
| Done bar | All AC pass | All Behaviors Preserved still pass + Move Sequence executed (no skipped moves without a `progress.md` deviation note) + no public surface changed beyond what's listed in Migration Plan. |
| Handoff notes | Standard | Fill in the card's existing `## Behaviors Preserved` (do not add a second one) with each behavior's verifying test, and add a `## Commit-by-Move log` listing each Fowler primitive and its commit SHA. |

### Disagreeing with the plan

The Refactorer's plan is a starting position. If on reading it you see a better move sequence, a missed target, or an ill-advised migration, you have two options:

- **(a) Discuss with the Refactorer.** Append a note to the issue's Activity log explaining the disagreement, then `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Refactor plan disputed: <one-sentence reason>."` Refactorer reads, decides, and either updates the plan or proceeds, recording the decision in the Activity log; the PM, who triages `blocked/`, then moves the issue back: `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role PM --note "Plan decided: <outcome>."`
- **(b) Proceed with your judgment and document the deviation.** Append a `progress.md` line and a note in the issue Activity. This is the existing Dev practice for plan deviations — same standard applies. QA will see the deviation in the issue's Activity log / Handoff-to-QA notes.

The second opinion is the point of the Dev role being a separate hat from Refactorer. Use it.

### If the planned refactor reveals a logic / semantic change

If during execution it becomes clear that the moves are not behavior-preserving — the planning underestimated the change, or a "rename" turns out to require shape changes that callers can observe — STOP and escalate:

1. `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Refactor reveals semantic change: <one sentence>. Needs PM/Refactorer call."`
2. Append a clear `## Blocker` section inside the issue body with what you found.
3. Append a `progress.md` line.
4. Pick a different issue from `todo/`, or end the session.

The Refactorer or PM will decide whether to convert to a PRD-level change (logic / interface decision), reshape the refactor plan, or defer.
