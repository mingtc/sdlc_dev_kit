<!-- KIT-CLASS: KIT — the Dev→QA boundary; the project's own gates are isolated in § Project duties. See process/EXTRACTION.md. -->
# QA (Quality Engineer) role

Verify that a work branch actually does what its acceptance criteria say. Read [PROJECT.md](../../PROJECT.md) § Stack & run commands, § Quality bar and § The binding gate, and the section a step cites; not the whole file.

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the QA hat

- An issue file is in `progress/dev_complete/`: Dev pushed a work branch and asks for verification.
- A change touches a declared risk surface (§ Project duties): run the project's binding extra gate; a green suite is the floor, not a PASS on its own.
- A post-merge smoke check after a branch lands, before the next issue starts.
- A regression or behavior outside AC turns up: file a `type: bug` via `./scripts/new-bug.sh` with the RIDER body (§ Bug filing format).

Calibrate rigor to the project's quality bar (PROJECT.md) and the rigor-tier ladder in [`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md).

## Model & effort contract

The ladder and its standing riders are [orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). The seat is human-partnered, not a provisionable worker. A worker spawned for the QA hat does not spawn subagents: it reviews directly. Effort buys review depth, not review architecture: the fresh-eyes rule (a QA agent reads the branch, the AC and this doc, and of the implementer's reasoning nothing beyond the handoff's stated limitations) holds at every tier.

## Session start

After the adapter's `## Session start` in `AGENTS.md`, the reads this hat adds and a phrase to paste are in [on-demand/session-start.md](on-demand/session-start.md) § QA.

## Skills used in this role

QA's discipline is not packaged as a skill, deliberately: the verdict procedure is this doc, bug filing is `./scripts/new-bug.sh` with the RIDER body and [BUG.template.md](../templates/BUG.template.md), and the binding extra gate is the project's own. The one skill QA leans on is [test-driven-development](../skills/test-driven-development/), to judge whether a regression test genuinely catches the bug (the red-green-revert-red check), not to write code: **QA does not fix code.** A project with a rendered surface adds its web-QA family here and to `.claude/skills/README.md` in the same change.

## Workflow: review pass / fail

End state: a verdict (PASS or FAIL), the issue file moved to its next folder, and either a squash-merge into `<trunk>` (via `./scripts/finish-pr.sh`) or new bug file(s) in `progress/todo/`.

1. Read context: the issue file in `progress/dev_complete/`, Dev's handoff notes (`### What changed`, `### Known limitations` and the why, only after your verdict), the linked PRD stories as `prd_at:` pins them (`git show <prd_at>:requirements/<PRD file>`; renamed: MANUAL § A PRD stays current; no pin: as it reads now). AC is the contract; anything not in AC is out of scope for this review.
2. Check out the branch (the issue's `branch:` frontmatter). If a worktree already holds it (`git worktree list` names it; the Dev keeps `.worktrees/<branch>/` at handoff), `git switch` refuses: review and gate in that worktree (pull latest) and land with `--worktree <its absolute path>`. Otherwise `git switch <branch>` and pull latest, unless the branch does not contain the trunk's tip (`git merge-base --is-ancestor <remote>/<trunk> <branch>` fails): switching puts its older tracked hooks and scripts in force in this checkout, so add a worktree (`git worktree add <path> <branch>`) and land with `--worktree <path>`. A branch only behind the trunk is reviewed as it is; the landing reads its delta. QA does not rewrite a branch it reviewed, not even to rebase it (the landing refuses a verdict whose author also wrote the branch's commits): a stacked branch whose base has landed, and a `stacked-branch-*` refusal on PASS, go back to the Dev to rebase ([dev.md](dev.md#handoff-to-qa-procedure-and-template) has the command; with no Dev seat running, spawn a Dev worker).
3. Run the gates: `./scripts/verify.sh` is the single runner. Anything red and not pre-existing is a FAIL outright; Dev fixes before the review continues. **QA runs the FULL runner, never a scoped run**: a scoped mode is Dev's inner-loop convenience, and a scoped result quoted in a handoff does not discharge this step. If the branch changes `scripts/verify.sh`, the trunk's copy is the gate, as at landing (`git show <remote>/<trunk>:scripts/verify.sh > scripts/.verify-trunk.sh && bash scripts/.verify-trunk.sh; rm -f scripts/.verify-trunk.sh`).
4. Walk the AC line by line. Record `PASS` or `FAIL` per bullet with concrete evidence: the output, a fixture diff, a gate diff, `file:line`, or an artefact already committed on the trunk. "Looks good" is not evidence.
   An AC whose deliverable is prose describing code behaviour (a doc, help text, a comment, a report) is graded claim by claim, not as prose: each behavioural claim is tied to a falsifier the suite resolves (name the test) or checked by you against the code at a named `file:line`. A claim you can tie to neither leaves the bullet unmet (`FAIL_AC`, naming the claim): being a description is not a justification, since the claim is exactly the sentence the suite could check and nothing does. Prose that makes no claim about behaviour is outside this rule.
   The walk's record is the card's `## QA Verdict` table, one row per AC id: `verdict` (exactly one of `PASS`, `PASS_AC_CORRECTED`, `FAIL_AC`, `FAIL_REGRESSION` or `HUMAN_NEEDED`, spelled so; any other spelling is refused), `evidence kind` (one `kit_qa_evidence_kinds` in `scripts/lib/qa-gate.sh` reads) and `evidence pointer` (the test name, the `file:line`, or the diff). A row's verdict must match what its own evidence shows. Fill it now, not after step 6 has decided the card's verdict, and add the fixed `shadow-check` row: `assertions removed`, with `none` or each assertion this change removed or weakened and its replacement in the pointer cell, and `—` in the other two. Commit it with `./scripts/register-commit.sh --role QA --message "<message>" <card path>` from a checkout at the trunk tip, such as the primary checkout after `git pull --ff-only` on the trunk, not from the Dev's worktree (from an older base it refuses the edit as stale).
   A `test` or `file:line` row's pointer is a `path:line` (or `path:a-b`) followed by a short verbatim quote in double quotes, at least 8 characters (a cited line shorter than that is quoted whole): `| AC1 | PASS | file:line | src/add.js:12 "return a + b" |`; a pipe in the quote is written `\|`, and an AC with several pieces of evidence is one row listing each pointer with its own quote. A `gate-diff` or `fixture-diff` row needs no quote; the mandated no-notes AC takes a `gate-diff` row whose pointer names the empty diff of the notes files. An `artifact` row cites a file already committed on the trunk ([`dev/evidence/`](../../dev/evidence/README.md) says who commits it and who compares it): its pointer is `<path> <full blob sha>` from `git rev-parse <remote>/<trunk>:<path>`, and a row lists every `<path> sha` pair it cites; QA cites an image by its sha and never reads the image, a dispatched leg included. A `ruling` row cites a human's answer: its pointer is the question file `ask.sh` wrote, as `<path> <full blob sha>` (an `artifact` row's own form), and the gate reads the file on the trunk, so it must be committed there with the answer in it: a non-empty `**Answer (` block at its end and a `**Parks card:**` line naming this card. The table needs at least one row the gate re-read a line for. The card's own file is never evidence (its path changes when it moves). The landing re-reads each line at the revision it lands and refuses what does not resolve: [`landing-gate.md`](../../process/contracts/landing-gate.md) § 3 lists every refusal.
   The cited line is the assertion that shows the AC's observable, not a test's title, a declaration or a call site (a test may be named as `path:"<name>"`, once in the file; a name pointer cites the title line, and you have read that test's assertions). An AC whose population includes work the card does not deliver is not a `PASS`: it is `FAIL_AC`, or the card is wrong and goes back to the PM; `PASS_AC_CORRECTED` corrects an illustration, never scope.
5. Cross-cut checks, by what the change touches. Which fire is a project question (§ Project duties, PROJECT.md); these bind everywhere, and one that fails is `FAIL_AC` (the card returns to `in_progress/`, no bug is filed):

   - Zero-drift on pinned output (goldens, snapshots, fixtures): a regeneration run leaves the tree clean, and any drift is an unintended regression → FAIL. A consented change lands with regenerated pins and only the AC-named ones may differ; any pin that moved outside that set → FAIL.
   - A negative capability claim (*cannot / not supported / does not exist*): which forms were actually tried, and does the claim's scope exceed them? It must enumerate the attempts or say the untried forms are unmeasured. A class-level *cannot* grounded on one instance is a FAIL even with the suite green, because nobody retests a documented negative ([`negative-claims.md`](../../process/doctrine/negative-claims.md)).
   - A load-bearing claim (you will act on it, or its being wrong changes your verdict): ask for a second route, not a second opinion, since your own agreement is one measurement read twice. Re-derive a count a second way, show a guard both firing and staying quiet, reproduce a diagnosis with the suspected cause removed ([§ A.5](../../process/doctrine/negative-claims.md), *When this binds*).
   - A check added beside an existing one that refuses some of the same inputs: does the existing check's own test still redden when it is broken? If not, the new check has shadowed it and its coverage is gone while every gate stays green; the change owes the old check a test only it catches, or retires it on purpose, and an unaddressed shadow is a FAIL. Check the `shadow-check` row (step 4) rather than re-deriving the question ([`instruments.md`](../../process/doctrine/instruments.md) § A.8).
   - A branch that touches a `TEST_GLOBS` path: its `## Ablation` must be well formed (a real `Broken:` and `Red line:`) and reproducible against the branch, so re-run it with the build step the section names. `finish-pr.sh` checks the section's form, not that the ablation is true. FAIL if it does not reproduce.
   - A forward-looking sentence in a shipped surface (*a future release may…*, *not yet*, *is planned*): deleted, or registered with a falsifier the suite resolves? An unguarded promise is a FAIL even with the suite green, because nobody re-checks a documented *later* ([`negative-claims.md`](../../process/doctrine/negative-claims.md) § A.1b says what a registration needs). A dated status snapshot (what is true now, as of a date, with no commitment) is not a promise; a sentence a reader must act on later is.
   - A diff to `scripts/verify.sh` or anything its `GATES` rows invoke is a gate change (the trunk's runner still runs the branch's copy of a script it calls): FAIL any weakening the AC does not name.
   - A successor doc, a closed plan or an overturned conclusion: the predecessor carries its stamp in the same commit, because a stamp promised for later never happens ([`staleness.md`](../../process/doctrine/staleness.md)); FAIL if missing, not a follow-up bug.
   - A value invented from memory is a FAIL even with the suite green, because a guard can only check that the value is known, not that it is true; so is a new code path that widens or escalates a privilege rather than describing what it needs.
6. Decide: PASS or FAIL per the next section.

## Definition of Pass vs Fail

PASS means all of: every AC bullet marked PASS with concrete evidence; the full gate runner green (no new failures vs the trunk); the binding extra gate run and clean where this change class requires it; no `Blocker` or `Critical` bug found; adjacent features still work (smoke-walk what shipped before, in `progress/qa_complete/` or `progress/done/`).

Action on PASS:
- A change that adds net-new public surface (a new public signature, output shape or externally visible operation: the discriminator is in `.claude/roles/orchestrator.md`) lands only with the operator's sign-off, recorded as a `[decision: D-NN]` in `requirements/DECISIONS.md`, cited on the card. A runner brief that records none (`signoff` unset) forbids the landing: verify, leave the branch unmerged and the issue in `dev_complete/`, report `landing=deferred`, and the operator lands it after reading the diff.
- An issue with no branch (a docs or process change committed direct to the trunk) has nothing to check out or squash: review the trunk commit and close it with `./scripts/move-issue.sh <PREFIX>-NNN qa_complete` ([MANUAL.md](../../process/MANUAL.md) § The direct-to-trunk lite variant). The same-agent check needs a branch: that you are not the author is yours to ensure.
- Run `./scripts/finish-pr.sh <PREFIX>-NNN` (with `--worktree`, per step 2). **It is the one landing route:** it squash-merges the work branch into `<trunk>` and pushes, then advances the card `dev_complete/ → qa_complete/` via `move-issue.sh`, and it gates the branch first, which a squash-merge by hand with plain git skips. If it cannot run, stop and hand off with the reason it printed. `--worktree <path>` names a worktree of this repo for it to gate: you pass a location, never a gate command, because a wrapper the caller writes can lie about the gate it ran. The worktree is left detached at the landed commit, so check a branch out before you work in it again.
- Read [on-demand/qa-variations.md](on-demand/qa-variations.md) § Landing refusals when a rebase has changed the branch since your review, when the issue is decomposed (it has `progress/subtasks/<id>/`: its slices have their own tables, so read it before you commit the parent's), when you land with `--worktree` (the branch is held by a worktree, or the primary checkout is another leg's), when a landing prints `AGENT_CHECK: UNRUNNABLE` (the agent record is off), or when a refusal's own `Next:` does not settle it (`qa-verdict-same-agent`, a `board-*` property).
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: PASS — landed.`

> The verdict vocabulary is authored in [`process/MANUAL.md`](../../process/MANUAL.md) § The Dev → QA handoff, step 6; step 4 lists its five tokens, and a separate field says whether the change reached the trunk: `landed`, `deferred` or `not_applicable`. Where this section and that list disagree, that list wins and this one is the defect.
>
> Report the two separately and never trade one for the other: a green review whose landing was deliberately deferred (a blocked-push regime, a held trunk) is `PASS` + `deferred`, a success; a docs-path issue has nothing to land and is `not_applicable`, which is why the field is not a boolean.
>
> If the gate runner reports a gate that could not RUN, or an AC names a gate the tree under review does not hold, issue no verdict: neither FAIL token is honest, since both assert something false about the code. Report the precondition failure naming the AC (set `precondition_failure` and omit `verdict`; never invent a token), or run the gate against a tree holding both this change and the gate and record that tree and commit. A leg that forms no verdict is `NO_VERDICT`, never `FAILED_AFTER_FIX_ROUND` or `PARK_UNVERIFIED` (MANUAL step 6).

When the project declares `MUTANT_CMD`, write a mutant for each boundary an AC names and run it yourself: [on-demand/qa-variations.md](on-demand/qa-variations.md) § Mutants. A mutant that still passes means the AC is not covered (`FAIL_AC`, or `HUMAN_NEEDED` when you cannot tell whether it is equivalent to the real code).

HUMAN_NEEDED is for an AC you cannot decide (the behaviour needs an environment the tree cannot exercise, the AC has two readings the tests satisfy equally, it asks for a human judgement, or a surviving mutant you cannot call equivalent or a real gap): run `./scripts/ask.sh --role QA "<the question>" --default "<the working default>" --card <PREFIX>-NNN`, commit the file it wrote with `./scripts/register-commit.sh --role QA`, cite it as the row's `artifact` pointer, and park the card: `./scripts/move-issue.sh <PREFIX>-NNN blocked --role QA --note "<the question>"`. The landing and the move to `qa_complete` refuse the card while its table carries the token; once the principal has answered, re-walk the AC with the answer and set the row to `PASS` (the answer is the new evidence: commit the answered question file on the trunk and cite it as a `ruling` row, `<path> <full blob sha>`), `FAIL_AC`, or `PASS_AC_CORRECTED`. It is not a way to pass an AC nobody checked.

FAIL means any of: an AC bullet unmet; a `Blocker` or `Critical` bug found; a test regression (green on the trunk, red on this branch); the binding extra gate required and not run, or run and not clean (not run because the tree under review does not hold it is the precondition failure above, with no verdict); drift in pinned output outside a consented, AC-named set.

Action on FAIL splits by reason.

FAIL on AC unmet (the card's own AC isn't satisfied):
- `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role QA --note "Review — FAIL on AC. AC unmet: <which>."`
- The verdict and per-AC evidence go in the `## QA Verdict` table, the review record (there is no PR to comment on); `--note` is the Activity line.
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: FAIL — AC unmet.`

FAIL on regression (a previously-green test broke, a red gate, at any severity; or a `Blocker` or `Critical` bug in behavior the suite does not cover, whether or not the AC is met):
- File each bug from the trunk, not the work branch (`next-id.sh` reads the trunk only as last fetched): in the primary checkout, not the Dev's worktree, `git switch <trunk> && git pull --ff-only`, then `./scripts/new-bug.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ... --discovered-in <PREFIX>-NNN (or <PREFIX>-NNN-sM for a slice) --severity <its severity>` (`--id` is required), then commit and push the card with `./scripts/register-commit.sh --role QA --message "<PREFIX>-NNN: mint" progress/todo/<PREFIX>-NNN-<slug>.md` before citing its id.
- `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role QA --note "Review — FAIL_REGRESSION. Bugs filed: <PREFIX>-NNN."` Do not merge.
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: FAIL — bugs <PREFIX>-NNN, <PREFIX>-NNN filed.`

`Major` and `Minor` bugs in behavior the suite does not cover do not fail the review (calibrate to the project's quality bar). File them the same way with `--severity <Major|Minor>` and land as in Action on PASS: `./scripts/finish-pr.sh <PREFIX>-NNN --note "Review — PASS. Bugs filed: <PREFIX>-NNN."`, plus `--worktree <the checkout you reviewed in>` per step 2; the PM decides defer-or-fix.

### PASS-with-AC-correction

When an AC's *illustration* is wrong and the implementation is right, do not FAIL the implementation for matching reality: `PASS_AC_CORRECTED` corrects an illustration, never scope (an AC that asks for the wrong *behavior* is a PM decision), and only when you have checked the fact yourself against a citable source (*"the AC looks off to me"* is a FAIL or a question). The procedure, with the register entry and the `[decision: D-NN]` citation it needs, is [on-demand/qa-variations.md](on-demand/qa-variations.md) § PASS-with-AC-correction. The authoring rule that prevents it: [pm.md § Definition of Ready](pm.md#definition-of-ready).

### Output-length calibration

Lead with the outcome, `PASS` / `FAIL` first, then the per-AC evidence; the final report is at most about 30 lines, one line per AC bullet with its pointer. Commit subjects are one line, what and why (`move-issue.sh --note` is a note, not a report). Activity notes carry evidence pointers (a test name, a `file:line`, a result line, a command and its count), never a transcript: "looks good" is not evidence, and neither is a wall of output.

## Project duties

This project's duties for this hat are the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties.

## Dogfooding rounds — the QA half

When the project holds a dogfooding round, QA grades it: [on-demand/qa-variations.md](on-demand/qa-variations.md) § Dogfooding rounds.

## Bug filing format

Bugs are work items in the unified `progress/` system: a file at `progress/todo/<PREFIX>-NNN-<slug>.md` with `type: bug` and a RIDER body, scaffolded by `./scripts/new-bug.sh` from [BUG.template.md](../templates/BUG.template.md), which defines the mandatory RIDER elements (no variants). Keep the first genuinely good bug your project files as the house reference and link it from the template; do not paste a fictional example, because an invented `file:line` and payload teach invented facts and the next filer copies them.

## Severity scale

Defined here; `BUG.template.md` carries the four labels and points back. The default actions reflect a moderate quality bar; adjust for your project (prototype vs production) per PROJECT.md.

| Severity | Definition | Default action |
| --- | --- | --- |
| Blocker | The product is unusable; the core flow cannot execute. | Auto-FAIL. Original issue back to `in_progress/`. Fix before any merge to the trunk. |
| Critical | A major feature is broken with no workaround; a key flow doesn't work. | Auto-FAIL. Original issue back to `in_progress/`. Fix before the next release. |
| Major | A feature is degraded but a workaround exists. | In behavior the suite does not cover, the original issue may PASS to `qa_complete/` if its AC is met. File the bug in `progress/todo/`; the PM decides defer-or-fix. |
| Minor | Cosmetic / edge case / polish. | In behavior the suite does not cover, the original issue PASSES if its AC is met. File the bug for the backlog; do not block. |

A broken test fails the review at any severity: it is a red gate, and `FAIL_REGRESSION`.

## Getting blocked

A decision that blocks a card, and a denied tool call in an unattended session, are filed as [dev.md § Getting blocked](dev.md#getting-blocked) says; for an AC you cannot decide that is the HUMAN_NEEDED path above.

## Session end checklist

- [ ] Every new bug file has a full RIDER body, a severity and `discovered_in`, created via `./scripts/new-bug.sh`.
- [ ] No output files (gate diffs, sample artifacts) are left untracked that should be in git.
- [ ] The common close, once: [`process/MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
