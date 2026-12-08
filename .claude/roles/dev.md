<!-- KIT-CLASS: KIT — role workflow; the project-law duties are isolated in § Project duties. See process/EXTRACTION.md. -->
# Dev (Software Engineer) role

Implement issues and bug fixes. Read [PROJECT.md](../../PROJECT.md) § Stack & run commands (setup and the commands the gates wrap) and § Quality bar, and the section a step cites; not the whole file.

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the Dev hat

An issue is in `progress/todo/` (any `type:`) and ready to pull; an issue you own is in `progress/in_progress/` from a prior session (resume it); or a refactor or spike must come before the next issue is workable. In the build phase this is the default hat.

## Model & effort contract

The ladder and its standing riders are [orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). The seat is human-partnered, not a provisionable worker. A worker spawned for the Dev hat does not spawn subagents: it works directly, in its own context.

## Session start

After the adapter's `## Session start` in `AGENTS.md`, the reads this hat adds and a phrase to paste are in [on-demand/session-start.md](on-demand/session-start.md) § Dev.

## Workflow: `progress/todo/` issue → branch ready for QA

Pure git, no forge object: Dev hands off a pushed work branch (`feature|fix|refactor/<PREFIX>-NNN-<slug>`, the issue's `branch:`); QA checks it out and lands it with `finish-pr.sh` (squash-merge → `<trunk>`). The issue's Activity log is the handoff record, so "the work branch under review" is meant wherever an old habit says "the PR". Docs/process/metadata issues skip the branch: [`process/MANUAL.md`](../../process/MANUAL.md) § The direct-to-trunk lite variant (what counts as code is the adapter's § The trunk, the branches, and what counts as code here). A TIER 1 change (a copy/comment tweak, a test-only edit) skips brainstorming and writing-plans and runs one inline implementer; the ladder is [`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md).

1. Pick up the issue: read `progress/todo/<PREFIX>-NNN-<slug>.md` and note `id`, `type`, `branch`, `prd`, `stories`, AC, Dependencies.
2. Move the file: `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role Dev --note "Picked up. Branch: <branch>."` from the primary checkout on the trunk; from any checkout whose `scripts/` differ from the trunk's it refuses and names the way out. Your branch and a dirty tree are left as they were.
3. Design check. The PRD defines WHAT; an engineering design (`dev/specs/YYYY-MM-DD-<topic>-design.md`, from [brainstorming](../skills/brainstorming/)) defines HOW. Skip brainstorming only when the PRD and existing patterns fully constrain the HOW; with architectural forks or cross-cutting changes its HARD-GATE applies: commit the spec before planning.
4. Plan (TIER 2/3): `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md`, with [writing-plans](../skills/writing-plans/) when there are several tasks. Link spec and plan in the issue's "Spec / Plan" section, landing that edit with `register-commit.sh`.
5. Isolate. As the brief says; seated: `git worktree add --no-track -b <branch> .worktrees/<branch> <remote>/<trunk>` (an existing branch: `git worktree add .worktrees/<branch> <branch>`), the branch from the issue's frontmatter ([using-git-worktrees](../skills/using-git-worktrees/)). Baseline tests must be green before proceeding.
6. Execute the plan task by task. Seated: [subagent-driven-development](../skills/subagent-driven-development/) (preferred) or [executing-plans](../skills/executing-plans/). A dispatched worker is a leaf and does the tasks itself.
7. TDD for code; none for a docs-only diff. A diff touching a path CODE_GLOBS or TEST_GLOBS declares is code: failing test first. Red → verify red → green → verify green → refactor → commit, per [test-driven-development](../skills/test-driven-development/): no production code without a failing test first. Where TDD genuinely doesn't fit (manual/live verification, hard-to-test integrations), fall back to characterization tests + manual verification and document the deviation in `progress.md` so QA knows what was and wasn't automated. A docs-only diff has no TDD cycle, and each AC still needs its own evidence pointer.

   Red/green iteration does not need the whole suite: if the runner offers a scoped mode (`./scripts/verify.sh --scope <paths…>` or equivalent), use it. It runs the tests you name plus the declared drift-guard floor, which is only as complete as its declaration, so a scoped run is never the full-gate claim; a name your runner matches to nothing may run nothing and still read green, so check the count. **Selective-run is for the TDD inner loop only: the full suite stays mandatory at `dev_complete`, at QA and at release.** A cross-cutting guard you add or rename rides the same change as its enrolment in the runner's always-on set: split them and the branch's gate cannot see the guard while the trunk's cannot see what it guards ([`commit-hygiene.md`](../../process/doctrine/commit-hygiene.md) § A.5).
8. Debug with [systematic-debugging](../skills/systematic-debugging/) on any failure: root cause before any fix. Three failed fixes in a row: stop, question the architecture, and block the card (§ Getting blocked).
9. Review per task with [requesting-code-review](../skills/requesting-code-review/) (the subagent skill calls it; under [executing-plans] invoke it at task boundaries). When QA responds, use [receiving-code-review](../skills/receiving-code-review/).
10. Update `progress.md` after each meaningful task: decisions, surprises, deviations, skipped tests with reasons.
11. Verify ([verification-before-completion](../skills/verification-before-completion/)): run `./scripts/verify.sh`, which wraps the gates PROJECT.md lists. A linter or typechecker is a gate only if the project configures one.
12. Finish the branch ([finishing-a-development-branch](../skills/finishing-a-development-branch/)): push the work branch and create no forge PR. Evidence you produced (probe output, a log) is committed on the work branch under `dev/evidence/<PREFIX>-NNN/`, in a commit of its own whenever it changes (the pre-commit hook lets that path through); a file a QA `artifact` row will cite goes to the trunk ([`dev/evidence/README.md`](../../dev/evidence/README.md)).
13. Move the file to `dev_complete/` without a branch switch (do not `git switch <trunk>` in your branch checkout): `./scripts/move-issue.sh <PREFIX>-NNN dev_complete --role Dev --note "Ready for review. Branch <branch> pushed; gates green. Handoff notes below."` The mover runs only as the trunk's committed copy and refuses a branch that changed `scripts/` or was cut before the trunk last changed it, naming the files: if it is only behind, `git fetch && git rebase origin/<trunk>`, otherwise run the command from a freshly pulled trunk checkout. Append a session summary to `progress.md`.

**The card is the trunk's: never commit it on the work branch, and change it only through the mover or `register-commit.sh`, never by editing `progress/` in your checkout.** The mover re-derives the move in the kanban worktree, so an edit in your checkout sits at the old path and your next pull collides on the rename; nothing of yours is destroyed, only stranded.

### Worktree decision

Use a worktree for a new feature, spike or chore issue, a bug fix touching more than one file, a multi-task plan, and a throwaway spike (it can be discarded cleanly). Work in place for a one-line typo fix on an issue already in `in_progress/`.

### Getting blocked

If you hit something that needs a PM decision (AC ambiguous, architectural fork, missing dependency that should have been resolved before pickup):

1. `./scripts/move-issue.sh <PREFIX>-NNN blocked --role Dev --note "Blocked: <one-sentence blocker>. Needs PM clarification."`
2. Append a `## Blocker` section inside the issue body with the question, options considered, what unblocks you.
3. Append a `progress.md` line.
4. Pick a different issue from `todo/`, or end the session.

With a PM session watching, step 4's "end the session" is the normal close. With nobody watching (the shape [`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5's unattended corollary names, which binds a single session just the same) an interactive question is a hang, not a pause: do not end the session on the question alone. Ask through `./scripts/ask.sh` (`PROJECT.md` § *Who answers when nobody is watching* names the principal and where the question goes) and carry on under the working default it records (what carrying on means is the next paragraph). Pass `--card <PREFIX>-NNN` so the question names the card it concerns, commit the question file to the trunk (`./scripts/register-commit.sh --role Dev --message "<PREFIX>-NNN: question" <question file>`, then delete your untracked copy), and, where step 1 applies, put its path in step 1's `--note` in place of the template's sentence (`Blocked: <the question file's path>`): that pair is how the answer, once it arrives, finds the card, and a file only your checkout holds is one nobody can open.

What "carry on" means depends on the default you filed. If the card's work can go on under it (you build on a stated assumption), the card stays in `in_progress/` and you continue it; if the work reaches a point the default does not cover, treat the card as the next case from there. If the default is to wait or pause, or nothing left on the card can be done under it, the question blocks the card: commit the question file as above (the note needs its path), then run step 1's move **in the same session**, before you pick other work. Ending the session is right only after that move, and only when nothing in `todo/` can be picked; ending on the question with the card still in `in_progress/` is the failure [`process/doctrine/orchestration.md`](../../process/doctrine/orchestration.md) § A.5 names. A card left in `in_progress/` reads to the loop's idle rule as ready work, so a loop whose only cards are those ends with nothing any session can move.
A denied tool call in an unattended session is a blocking decision: file it through ask.sh as above; if no allowed spelling does what the card's work needs (a rewritten form of the denied call is not one), the card is parked the same way, in the same session.

### Spawning a follow-up issue

A separable tech-debt task, refactor or spike found during work does not go in the current issue. From the primary checkout on the trunk (not your worktree or work branch), `git pull --ff-only` (`next-id.sh` reads the trunk only as last fetched), then `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ...` (`--id` is required; sanity-check the suggested number), and commit and push the new `progress/todo/` card. Reference it from the current issue's "Out of Scope" and from `progress.md`, and stay on the current ticket. A dispatched Dev worker does not mint: it records the follow-up in Out of Scope and its report ([orchestrator.md § Discovered tech-debt and todos](orchestrator.md#discovered-tech-debt-and-todos)).

## Variations

A `type: bug` or `type: refactor` card, and a seated session choosing how to fan out, read [on-demand/dev-variations.md](on-demand/dev-variations.md).

## Definition of Done

Before moving the issue to `progress/dev_complete/`, every item is true ([verification-before-completion](../skills/verification-before-completion/) is the bar):

- [ ] Every AC has a passing test, or a documented justification in `progress.md` for why it cannot be automated. An AC that describes code behaviour is not excused by being a description: each behavioural claim has a test or a `file:line` QA can check it against ([qa.md](qa.md#workflow-review-pass--fail) step 4).
- [ ] You ran `./scripts/verify.sh` with no arguments in this session (0 failures; no test skipped without a `progress.md` entry) and quote its result line in the handoff, not the run. A scoped run skips gates, so QA would be reviewing a tree the full gate never saw.
- [ ] If the project declares `MUTANT_CMD`, QA's mutants for this card (`dev/evidence/<card>/mutants/`) all fail your tests: a surviving mutant refuses the landing, and its patch names the behaviour no test of yours notices; add that test.
- [ ] If the diff touches a `TEST_GLOBS` path, the issue's `## Ablation` names what was broken, the red line it produced and any build step between the two ([`instruments.md`](../../process/doctrine/instruments.md) § A.2); `finish-pr.sh` refuses the landing otherwise.
- [ ] The binding extra gate has run where this change class requires it (§ Project duties); a green offline suite is the floor, not a PASS, on a declared risk surface. If this tree lacks the gate's machinery (it is on an unlanded branch), run it against a tree holding both this change and the gate and name that tree and commit in the `dev_complete` note; never tick the AC from other evidence ([qa.md § Definition of Pass vs Fail](qa.md#definition-of-pass-vs-fail)).
- [ ] A successor doc, a closed plan or an overturned conclusion stamps its predecessor in the same commit, never in a follow-up issue ([`staleness.md`](../../process/doctrine/staleness.md)).
- [ ] A ruling that changes behavior, and any measured discovery, is recorded in the decision register (or its corpus home) in the same change, because an Activity line records this issue and the next reader asking what is currently true will not find it. The card's `forks:` names every `D-NN` it resolved, or `none`, and the entry's Provenance ends with the work item that resolved it, or `no work item`; the move to `dev_complete` and `finish-pr.sh` refuse a mismatch.
- [ ] A branch touching a card's id or `blocks:`/`blocked_by:`, a `[decision: D-NN]` citation, `requirements/` or the register is clean in `./scripts/check-board.sh`'s arms for what it touched; a defect already on the trunk is not yours to fix here.
- [ ] Every step whose report and effect differ is confirmed by asking the effect, not the report (a file: re-read it; a commit: the log; a push: the remote; a card move: the board), and every claim names the route that produced it.
- [ ] A claim in the change or the handoff meets [on-demand/dev-variations.md](on-demand/dev-variations.md) § Claims when it is a negative (*cannot / not supported / does not exist*), a forward-looking sentence in a shipped surface, a claim established by a program run outside the suite (a number, a compatibility guarantee, a spike's finding), or load-bearing (someone will act on it).
- [ ] `progress.md` is appended: what was built, decisions, deviations, anything QA should know. A change to a surface a consumer reads (package metadata, the README, the rendered `--help`, release notes) corrects that door in the same change.
- [ ] Every duty in § Project duties is discharged for the surfaces this change touched.

### Output-length calibration

Lead with the outcome; the final report is at most about 30 lines, a set of pointers and not a narrative. Commit subjects are one line, what and why. Activity notes carry evidence pointers (`file:line`, a test name, a result line, a command and its count), never a transcript: the reader can re-run the command.

## Project duties

This project's duties for this hat are the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties.

## Handoff to QA: procedure and template

QA reads the pushed work branch and a `## Handoff to QA` section in the issue body (above `## Activity`) with the content below.

A stacked branch is rebased by its Dev after its base lands, when QA lands the base; QA does not rewrite a branch it reviewed. After a squash landing: `git fetch <remote> && git rebase --onto <remote>/<trunk> <old-base-tip> <branch>` (`<old-base-tip>` is the base's last commit on this branch, which the `stacked-branch-squashed-base` refusal names and prints this command for; `<remote>/<trunk>`, because a fetch never moves your local trunk), then `git push --force-with-lease`. A plain `git rebase <remote>/<trunk>` replays the base's commits that the squash already carries, and conflicts or duplicates them.

The section has no commit route of its own: land it with `register-commit.sh`, because `move-issue.sh` re-derives the card in the kanban worktree and never reads your checkout's copy. Write the section into your checkout's copy of the card wherever it sits (`in_progress/` before step 13's move, `dev_complete/` after; name the path you have), then:

```sh
./scripts/register-commit.sh --role Dev --message "<PREFIX>-NNN: Handoff to QA notes" \
  progress/in_progress/<PREFIX>-NNN-<slug>.md    # or progress/dev_complete/... if step 13 already ran
```

A stale copy (`register-checkout-stale`) or a card that left its column (`register-card-moved`) is refused with its way out; after `Published:` the landing clears an exact copy in the main checkout when nothing else there is dirty, else its Note says how.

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

If QA fails the review the card returns to `progress/in_progress/`: re-enter at step 4 (re-plan) or step 7 (fix).

## Session end checklist

- [ ] Scratch files and experimental tests are cleaned up or moved into the plan.
- [ ] Worktrees in `.worktrees/` for files in `dev_complete/` are preserved, because QA lands from the branch ([finishing-a-development-branch] Option 1, not Option 2). Worktrees for merged or discarded work are cleaned up via the skill: a landing removes none, and `check-board.sh`'s `[f]` section names each one whose card has landed.
- [ ] The common close, once: [`process/MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
