<!-- KIT-CLASS: KIT — role workflow; the project-law duties are isolated in § Project duties. See process/EXTRACTION.md. -->
# Dev (Software Engineer) role

Implement issues and bug fixes. Read [PROJECT.md](../../PROJECT.md) § Stack & run commands (setup and the gates' commands), § Quality bar and the section a step cites, not the whole file.

Throughout, `<PREFIX>-NNN` is an issue id (prefix: `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the single trunk branch.

## When to put on the Dev hat

An issue is in `progress/todo/` (any `type:`) and ready to pull; an issue you own is in `progress/in_progress/` from a prior session (resume it); or a refactor or spike (a prototype the owner asks to see is one: MANUAL § The default path is lite) must precede the next workable issue. In build phase this is the default hat.

## Model & effort contract

The ladder and its riders are [orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). The seat is human-partnered, not a provisionable worker. A Dev-hat worker spawns no subagents: it works in its own context.

## Session start

After the adapter's `## Session start` in `AGENTS.md`, the reads this hat adds and a phrase to paste are in [on-demand/session-start.md](on-demand/session-start.md) § Dev.

## Workflow: `progress/todo/` issue → branch ready for QA

Pure git, no forge object: Dev hands off a pushed branch (`feature|fix|refactor/<PREFIX>-NNN-<slug>`, the issue's `branch:`); QA checks it out and lands it with `finish-pr.sh` (squash → `<trunk>`). The issue's § Handoff to QA is the record. Docs/process/metadata issues skip the branch: [`process/MANUAL.md`](../../process/MANUAL.md) § The direct-to-trunk lite variant (what counts as code: the adapter's § The trunk, the branches, and what counts as code here). A TIER 1 change (a copy/comment tweak, a test-only edit) skips brainstorming and writing-plans and runs one inline implementer; the ladder is [`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md).

1. Pick up the issue: read `progress/todo/<PREFIX>-NNN-<slug>.md` and note `id`, `type`, `branch`, `prd`, `stories`, AC, Dependencies.
2. Move the file: `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role Dev --note "Picked up. Branch: <branch>."` from the primary checkout on the trunk; a checkout whose `scripts/` differ from the trunk's is refused. Your branch and tree are left as they were.
3. Design check. The PRD defines WHAT; an engineering design (`dev/specs/YYYY-MM-DD-<topic>-design.md`, from [brainstorming](../skills/brainstorming/)) defines HOW. Skip brainstorming only when the PRD and existing patterns constrain the HOW fully; with architectural forks or cross-cutting changes its HARD-GATE applies: commit the spec first.
4. Plan (TIER 2/3): `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md`, with [writing-plans](../skills/writing-plans/) when there are several tasks. Link both in the issue's "Spec / Plan" section, landing that edit per § Where a file lands.
5. Isolate. As the brief says; seated: `git worktree add --no-track -b <branch> .worktrees/<branch> <remote>/<trunk>` (an existing branch: `git worktree add .worktrees/<branch> <branch>`), the branch from the issue's frontmatter ([using-git-worktrees](../skills/using-git-worktrees/)); in it run the declared `POST_MERGE_PREP`; never symlink the main checkout's dependencies. Unattended, a leg branches in its own copy: `git switch --no-track -c <branch> <remote>/<trunk>`. Baseline tests must be green first, bar the first card (`process/SEED.md` § Day one is done when).
6. Execute the plan task by task. Seated: [subagent-driven-development](../skills/subagent-driven-development/) (preferred) or [executing-plans](../skills/executing-plans/). A dispatched worker is a leaf: it does the tasks itself.
7. TDD for code. A diff touching a path CODE_GLOBS or TEST_GLOBS declares is code. Red → verify red → green → verify green → refactor → commit, per [test-driven-development](../skills/test-driven-development/): no production code without a failing test first. Where TDD does not fit (manual/live verification, hard-to-test integrations), use characterization tests and manual verification, and record the deviation in `progress.md` for QA. A docs-only diff has no TDD cycle, and each AC still needs its own evidence pointer.

   Red/green iteration needs no whole suite: use `./scripts/verify.sh --scope <item…>`, given a `select` gate. It runs what you name plus the declared drift-guard floor (only as complete as its declaration), so it is never the full-gate claim; a name matched to nothing may run nothing and read green, so check the count. **Selective-run is for the TDD inner loop only: the full suite stays mandatory at `dev_complete`, at QA and at release.** A cross-cutting guard you add or rename rides the same change as its enrolment in the runner's always-on set: split, the branch's gate misses the guard and the trunk's what it guards ([`commit-hygiene.md`](../../process/doctrine/commit-hygiene.md) § A.5).
8. Debug with [systematic-debugging](../skills/systematic-debugging/) on any failure: root cause before any fix. Three failed fixes in a row: stop, question the architecture, and block the card (§ Getting blocked).
9. Review per task with [requesting-code-review](../skills/requesting-code-review/) (the subagent skill calls it; under [executing-plans], at task boundaries). On QA's response use [receiving-code-review](../skills/receiving-code-review/).
10. Update `progress.md` after each meaningful task: decisions, surprises, deviations, skipped tests and why.
11. Verify ([verification-before-completion](../skills/verification-before-completion/)): run `./scripts/verify.sh`, which wraps the gates PROJECT.md lists. A linter or typechecker is a gate only if the project configures one.
12. Finish the branch ([finishing-a-development-branch](../skills/finishing-a-development-branch/)): push the work branch and create no forge PR. Evidence lands per § Where a file lands ([`dev/evidence/README.md`](../../dev/evidence/README.md)).
13. Move the file to `dev_complete/` without switching your branch checkout to `<trunk>`: `./scripts/move-issue.sh <PREFIX>-NNN dev_complete --role Dev --note "Ready for review. Branch <branch> pushed; gates green. Handoff notes below."` Name no sha in the note: the card's `branch:` is the pointer, and a copied tip goes stale. The mover runs only as the trunk's committed copy and refuses a branch that changed `scripts/` or was cut before the trunk last changed it, naming the files: if it is only behind, `git fetch && git rebase origin/<trunk>`, otherwise run the command from a freshly pulled trunk checkout.

**Where a file lands.** The card is the trunk's: never commit it on the work branch or edit `progress/` in your checkout. The mover re-derives the move in the kanban worktree, so it sits at the old path and your next pull collides on the rename (stranded, not destroyed).

| File | Lands | Via |
|---|---|---|
| Code and tests | the work branch | QA's landing (`finish-pr.sh`) |
| Your evidence | the work branch, `dev/evidence/<PREFIX>-NNN/`, its own commit | `git commit` |
| Docs the code makes true, written after it commits | unpushed: the code commit; pushed: the trunk | unpushed: `git commit --amend` or `--fixup` + autosquash (MANUAL § The code-vs-metadata rule); pushed: `register-commit.sh`, the card noting its docs lead the code |
| A file a QA `artifact` row will cite | the trunk first, one path per file | `register-commit.sh` |
| Plan, spec, PRD, decision, the card's Handoff to QA and Ablation | the trunk (what the code makes true rides its commit) | `register-commit.sh` |
| The card's move and Activity | the trunk | `move-issue.sh` |
| Spike findings, captures | the trunk, `dev/<slug>/` | `register-commit.sh` |

### Worktree decision

Use a worktree for a new feature or chore, a multi-file bug fix, a multi-task plan and a spike. Work in place for a one-line typo fix on an issue already in `in_progress/`.

### Getting blocked

If you hit something that needs a PM decision (AC ambiguous, architectural fork, missing dependency that should have been resolved before pickup):

1. `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Blocked: <one-sentence blocker>. Needs PM clarification."`
2. Append a `## Blocker` section to the issue body with the question, options considered, what unblocks you.
3. Append a `progress.md` line.
4. Pick another issue from `todo/`, or end the session.

With a PM session watching, step 4's "end the session" is the normal close. With nobody watching, an interactive question is a hang, not a pause; ending the session on it alone is the failure [`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5's unattended corollary names, even in a single session. Ask through `./scripts/ask.sh` (`PROJECT.md` § *Who answers when nobody is watching*) with `--card <PREFIX>-NNN`, land the question file on the trunk, as a file only your checkout holds is one nobody can open (`./scripts/register-commit.sh --role Dev --message "<PREFIX>-NNN: question" <question file>`; clear any copy its Note names), and carry on under the default it records.

A default the card's work can go on under leaves it in `in_progress/`; continue it. If the default is to wait or pause, or nothing left on the card can be done under it (now, or once the work goes past it), park the card **in the same session**, before other work: step 1's move with `--note "Blocked: <the question file's path>"`, the pair by which the answer finds the card. End the session only after that move, and only when nothing in `todo/` can be picked: a card left in `in_progress/` reads to an unattended `/start` as ready work, so a loop of such cards ends with nothing any session can move.
A denied tool call is such a question too: file it as above, and if no allowed spelling does the card's work (a rewritten form of the denied call is not one; the project's own allowed spelling of the same operation is: try it first), park the card the same way. A live run's one allowed spelling is `./scripts/run-it.sh`; when it cannot do this card's run, the question names the command needed, for the profile's owner. A keyed probe `scripts/run-it.probes` lacks is that question: print the line to add (format: `live-resources.md` § A.12), ask one yes or no; never edit the list.

### Spawning a follow-up issue

A separable tech-debt task, refactor or spike found during work stays out of the current issue. From the primary checkout on the trunk (not your worktree or work branch), `git pull --ff-only` (`next-id.sh` reads the trunk only as last fetched), then `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ...`, and land the new `progress/todo/` card with `./scripts/register-commit.sh`. Reference it from the current issue's "Out of Scope" and `progress.md`; stay on the current ticket. A dispatched Dev worker does not mint: it records the follow-up in Out of Scope and its report ([orchestrator.md § Discovered tech-debt and todos](orchestrator.md#discovered-tech-debt-and-todos)).

## Variations

A `type: bug` or `type: refactor` card, and a seated session choosing how to fan out, read [on-demand/dev-variations.md](on-demand/dev-variations.md).

## Definition of Done

Before moving the issue to `dev_complete/`, every item is true ([verification-before-completion](../skills/verification-before-completion/) is the bar):

- [ ] Every AC has a passing test, or a documented justification in `progress.md` for why it cannot be automated. An AC that describes code behaviour still needs, for each behavioural claim, a test or a `file:line` QA can check it against ([qa.md](qa.md#workflow-review-pass--fail) step 4).
- [ ] You ran `./scripts/verify.sh` with no arguments in this session (0 failures; no test skipped without a `progress.md` entry) and quote its result line in the handoff, not the run. A scoped run skips gates, so QA would be reviewing a tree the full gate never saw.
- [ ] If the project declares `MUTANT_CMD`, QA's mutants for this card (`dev/evidence/<card>/mutants/`) all fail your tests: a surviving mutant refuses the landing, and its patch names the behaviour no test of yours notices; add that test.
- [ ] If the diff touches a `TEST_GLOBS` path, the issue's `## Ablation` names what was broken, the red line it produced and any build step between the two ([`instruments.md`](../../process/doctrine/instruments.md) § A.2); `finish-pr.sh` refuses the landing otherwise.
- [ ] The binding extra gate has run where this change class requires it (§ Project duties); a green offline suite is the floor, not a PASS, on a declared risk surface. If this tree lacks the gate's machinery (it is on an unlanded branch), run it on a tree holding this change and the gate, and name that tree and commit in the `dev_complete` note; never tick the AC from other evidence ([qa.md § Definition of Pass vs Fail](qa.md#definition-of-pass-vs-fail)).
- [ ] A successor doc, a closed plan or an overturned conclusion stamps its predecessor in the same commit, never in a follow-up issue ([`staleness.md`](../../process/doctrine/staleness.md)).
- [ ] A ruling that changes behavior, and any measured discovery, is recorded in the decision register (or its corpus home) in the same change: an Activity line records only this issue, so a reader asking what is currently true will not find it. The card's `forks:` names every `D-NN` it resolved, or `none`, and the entry's Provenance ends with the work item that resolved it, or `no work item`; the move to `dev_complete` and `finish-pr.sh` refuse a mismatch.
- [ ] A branch touching a card's id or `blocks:`/`blocked_by:`, a `[decision: D-NN]` citation, `requirements/` or the register is clean in `./scripts/check-board.sh`'s arms for what it touched; a defect already on the trunk is not yours to fix here.
- [ ] Every step whose report and effect differ is confirmed by asking the effect, not the report (a file: re-read it; a commit: the log; a push: the remote; a card move: the board), and every claim names the route that produced it.
- [ ] A claim in the change or the handoff meets [on-demand/dev-variations.md](on-demand/dev-variations.md) § Claims when it is a negative (*cannot / not supported / does not exist*), a forward-looking sentence in a shipped surface, a claim established by a program run outside the suite (a number, a compatibility guarantee, a spike's finding), or load-bearing (someone will act on it).
- [ ] `progress.md` is appended: what was built, decisions, deviations, anything QA should know. A change to a surface a consumer reads (package metadata, the README, the rendered `--help`, release notes) corrects that door in the same change.
- [ ] Every § Project duties entry is discharged for the surfaces this change touched.

### Output-length calibration

Lead with the outcome; the final report is at most ~30 lines of pointers. Commit subjects: one line, what and why. Activity notes carry evidence pointers (`file:line`, a test name, a result line, a command and its count), never a transcript: the reader can re-run it.

## Project duties

This project's duties for this hat are the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties.

## Handoff to QA: procedure and template

QA reads the pushed branch and the issue's `## Handoff to QA` section (above `## Activity`), with the content below.

A stacked branch is rebased by its Dev once QA lands its base; QA never rewrites a reviewed branch. After a squash landing: `git fetch <remote> && git rebase --onto <remote>/<trunk> <old-base-tip> <branch>` (the `stacked-branch-squashed-base` refusal names `<old-base-tip>` and prints this command; use `<remote>/<trunk>`, as a fetch never moves your local trunk), then `git push --force-with-lease`. A plain `git rebase <remote>/<trunk>` replays the base's commits the squash already carries, conflicting or duplicating them.

Land this section and `## Ablation` per that table (the mover never reads your checkout's copy). A worktree holds the card as the branch was cut, so first copy in the trunk's, from its current column (`in_progress/`, or `dev_complete/` after step 13): `git fetch <remote>`, `git show <remote>/<trunk>:<card> > <card>`. Then:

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
(from the issue; each with how it's verified)

### What changed
<2-4 bullets — the why, not a file-by-file diff>

### How to review locally
1. `git switch <branch>`   (the issue's `branch:`)
2. <project's setup / run command — see PROJECT.md>
3. <steps QA can follow>

### Binding-gate evidence
<on a declared risk surface: the gate's own output, before/after; the before from a state the change never ran in, its making stated (`instruments.md` § A.9)>

### Known limitations
<what QA should not flag as a bug, e.g. a case deferred to <PREFIX>-NNN>
```

If QA fails the review the card returns to `progress/in_progress/`: re-enter at step 4 (re-plan) or step 7 (fix).

## Session end checklist

- [ ] Scratch files and experimental tests are cleaned up or moved into the plan.
- [ ] The `.worktrees/` worktree of a card in `dev_complete/` is kept: QA lands from the branch ([finishing-a-development-branch] Option 1, not Option 2). One for merged or discarded work is cleaned up via the skill: a landing removes none, and `check-board.sh`'s `[f]` names each one whose card has landed.
- [ ] The common close, once: [`process/MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
