<!-- KIT-CLASS: KIT — the Dev→QA boundary; the project's own gates are isolated in § Project duties. See process/EXTRACTION.md. -->
# QA (Quality Engineer) role

Verify that a work branch actually does what its acceptance criteria say. Read [PROJECT.md](../../PROJECT.md) first for project-specific context — the quality bar, the stack, and which gates apply.

Throughout, `<PREFIX>-NNN` is an issue id in this project's own scheme (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is the project's single trunk branch.

## When to put on the QA hat

- An issue file is in `progress/dev_complete/` — Dev pushed a work branch and is asking for verification.
- A change touches a **declared risk surface** (§ Project duties) → run the project's **binding extra gate**; a green suite is the floor but not a PASS on its own for those changes (see § Definition of Pass vs Fail).
- Post-merge smoke check after a branch lands on the trunk — verify nothing obvious broke before the next issue starts.
- A regression or behavior outside AC turns up — file a `type: bug` via `./scripts/new-bug.sh` with the RIDER body (see § Bug filing format).

Not every review needs every check. Calibrate rigor to the project's quality bar (see PROJECT.md) and to the rigor-tier ladder in [`process/doctrine/rigor-tiers.md`](../../process/doctrine/rigor-tiers.md).

## Model & effort contract

How a QA-hat **worker** is provisioned. The **pattern** is
[`process/doctrine/model-provisioning.md`](../../process/doctrine/model-provisioning.md); the
table below is this project's **instance** — it ships **blank**, so **fill and ratify it before
relying on it, and until then state on the card which model and effort you chose and why**. The full
ladder lives in
[orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). *An unratified
ladder is a habit with a table* (`model-provisioning.md` § B.2); the claim that it was ratified
belongs in the change that fills it, never ahead of it.

| Work class | Model | Effort |
| --- | --- | --- |
| **QA (default)** | `<fill in>` | `<fill in>` |
| QA of a `Major` change, or one on a declared risk surface | `<fill in>` | `<fill in — one step up>` |
| **XS / mechanical** review | `<fill in — the cheaper model>` | `<fill in>` |

> The shipped `qa-worker` definition in [`.claude/agents/qa-worker.md`](../agents/qa-worker.md)
> already pins a model and an effort in frontmatter. That pin is the seed default — fill this
> table to match it, and change both in the same commit if you change either.
> `scripts/set-models.sh` writes that pin and the orchestrator's ladder row together but not this table, which stays hand-kept.

**Standing riders, binding here:** the lowest effort tier is **never used**; **never `max`
effort, anywhere**; **never spawn above the project's sanctioned ceiling** (`process/doctrine/model-provisioning.md` § B.2,
which also says what binds while it is unwritten), and `max_tokens` is harness-managed in Claude
Code, not a project knob. The seat is the **human-partnered** architect instance, not a
**provisionable** worker.

**The leaf clause: a worker spawned for the QA hat does not spawn subagents** — it reviews
directly, in its own context. Coordinator-level fan-out is the seat's and the runner's job.

Effort buys review *depth*, not review *architecture*: **the fresh-eyes rule** (a QA agent sees
only the branch, the AC and this doc — never the implementer's reasoning) holds at every tier.

## Session start phrase

Paste at the top of a QA session:

```
You are acting as the QA Engineer. Before doing anything:
1. Read PROJECT.md (once-per-session context, especially the supported
   platforms and the quality bar).
2. Skim the repo-local worker memory index, if this project keeps one
   (+ any entry it flags relevant); it resolves on a fresh clone, and the
   architect seat's own memory is a separate, harness-provided store that
   is not a worker read. Emergent QA/working disciplines live there.
3. Read progress.md — what landed recently.
4. ls progress/dev_complete/ progress/qa_complete/ progress/todo/  — see
   what's awaiting review, what's recently done, and what bugs are already
   filed. (Older shipped work lives in progress/done/.)
5. Read each issue file in progress/dev_complete/ I plan to review — note
   id, prd, stories, AC.
6. Read the referenced PRD at requirements/PRD-NNN-*.md.
7. Check out the work branch locally — git switch <branch> per the
   issue's branch: frontmatter, or review in the Dev's worktree when one
   already holds it (the review workflow's step 2). The handoff is forge-agnostic pure git:
   there is no PR/MR object to fetch, view, or approve.
8. Read Dev's handoff notes in the issue file (the flow keeps no PR/MR
   description — the issue file IS the handoff record).

Bug filing is NOT a skill: it goes through ./scripts/new-bug.sh + the RIDER
body (see § Bug filing format). The project's binding extra gate is named in
PROJECT.md and in this doc's § Project duties — it is not a skill either.

Today's QA task: <describe>
```

### The Dev → QA handoff is forge-agnostic pure git

The handoff produces a **work branch** (`feature|fix|refactor/<PREFIX>-NNN-<slug>`, from the
issue's `branch:` frontmatter) — **not** a forge PR/MR object. There is no PR to view, comment on
or approve, and no forge CLI: **QA's verdict and per-AC evidence live in the issue file's `## QA Verdict` table**,
which IS the review record (the Activity log carries the move note). Throughout this doc, "PR" is shorthand for "the work branch under
review". The boundary's own steps are
[`process/MANUAL.md`](../../process/MANUAL.md) § The Dev → QA handoff.

**You read and gate on the branch; you WRITE on the trunk.** The issue file is metadata, and the
board mover has already edited that card on the trunk, so appending evidence from the branch you
checked out — cut before that move, which is the ordinary case — collides at the squash-merge and
`finish-pr.sh` refuses to land the work. A file a row cites (a screenshot, a render) is on the trunk
too before it is cited (step 4, `artifact`).

## Skills used in this role

**QA's discipline in this kit is not packaged as a skill, and that is deliberate.** Three
activities carry it:

- **The verdict procedure** is this doc: read the AC, run the gates, walk the AC line by line
  with evidence, PASS or FAIL.
- **Bug filing** goes through `./scripts/new-bug.sh` + the RIDER body +
  [.claude/templates/BUG.template.md](../templates/BUG.template.md) (see § Bug filing format) —
  the documented real flow, not a skill.
- **The binding extra gate** is the project's own (§ Project duties): a green suite is the
  floor; for changes on a declared risk surface it is **not sufficient on its own**.

The one skill QA does lean on is [test-driven-development](../skills/test-driven-development/) —
for judging whether a regression test genuinely catches the bug (the red-green-revert-red
check), not for writing code. **QA does not fix code.**

If the project grows a rendered surface, the web-QA family (accessibility audit, visual
regression) belongs here. **The kit ships none** — source or author them, then add them to this
section and to `.claude/skills/README.md` in the same change.

## Workflow: review pass / fail

End state: a verdict (PASS or FAIL), the issue file moved to its next folder, and either a squash-merge into `<trunk>` (via `./scripts/finish-pr.sh`) or new bug file(s) in `progress/todo/`.

1. **Read context.** Read the issue file in `progress/dev_complete/`. Read Dev's handoff notes. Read the linked PRD stories. **AC is the contract** — anything not in AC is out of scope for this review.
2. **Check out the branch** (the issue's `branch:` frontmatter). **If a worktree already holds it** — `git worktree list` names it; the Dev keeps `.worktrees/<branch>/` at handoff — `git switch` refuses there: review and gate **in that worktree** (pull latest in it) and land with `--worktree <its absolute path>` (below). Otherwise `git switch <branch>` and pull latest — unless the branch does not contain the trunk's tip (`git merge-base --is-ancestor <remote>/<trunk> <branch>` fails): switching to it puts its older tracked hooks and scripts in force in this checkout, so review it from a worktree you add (`git worktree add <path> <branch>`) and land with `--worktree <path>`. A branch that is only behind the trunk is reviewed as it is: the landing reads its delta, and every verdict, evidence or bug commit moves the trunk past it. Pure git — no forge checkout helper. **QA does not rewrite a branch it reviewed, not even to rebase it** (the landing refuses a verdict whose author also wrote the branch's commits): a stacked branch whose base has landed waits for a rebase, which the Dev makes ([`dev.md`](dev.md) § Handoff to QA: procedure and template has the command); with no Dev seat running, a Dev worker is spawned for it. A rebase that leaves the delta patch-id-equal keeps the verdict ([`dev.md`](dev.md) § Handoff to QA has the test and the reason); if a pointer no longer resolves, the landing refuses and you re-point the row on the trunk. A `stacked-branch-*` refusal on PASS is the same hand-back: return the branch to its Dev to rebase, then land again.
3. **Run the gates.** `./scripts/verify.sh` is the single runner (its parts are per PROJECT.md § Quality gates). **If anything is red and not pre-existing, FAIL outright — Dev needs to fix before review continues.** No exceptions. **QA runs the FULL runner, never a scoped run.** A scoped mode, where the runner offers one, is a Dev **inner-loop** convenience only: it runs a named selection plus an always-on drift-guard floor, and it is *not* the gate. **A scoped result quoted in a handoff does not discharge this step — re-run the full runner yourself.** **If the branch changes `scripts/verify.sh`, the trunk's copy is the gate**, as it is at landing: `git show <remote>/<trunk>:scripts/verify.sh > scripts/.verify-trunk.sh && bash scripts/.verify-trunk.sh; rm -f scripts/.verify-trunk.sh`. The branch's copy governs from the next landing.
4. **Walk the AC line by line.** For each AC bullet, record `PASS` or `FAIL` with concrete evidence (the output, a fixture diff, a gate diff, `file:line`, or an artefact already committed on the trunk). **"Looks good" is not evidence.**
   **An AC whose deliverable is prose describing code behaviour** — a doc, help text, a comment or a report that says what the code *does* — is graded **claim by claim**, not as prose: each behavioural claim is either tied to **a falsifier the suite resolves** (name the test) or checked by you against the code at a named `file:line`. A claim you cannot tie to a test or locate at a `file:line` leaves the bullet unmet — `FAIL_AC`, naming the claim. **"It is a description" is not a justification for having neither** — the claim is exactly the sentence the suite could check and nothing does, the same shape as the forward-looking sentence in step 5. Prose that makes no claim about behaviour is outside this rule.
   **This walk's own record is the card's `## QA Verdict` table, one row per AC id**: `verdict` (exactly one of the tokens in [`process/MANUAL.md`](../../process/MANUAL.md) § The Dev → QA handoff, step 6, spelled so; any other spelling is refused), `evidence kind` (one of the kinds `kit_qa_evidence_kinds` in `scripts/lib/qa-gate.sh` reads; the built-in ones are the forms this step names), `evidence pointer` (the test name, the `file:line`, or the diff). A row's own verdict must match what its own evidence shows — the walk found the mismatch once and a free-text sentence swallowed it; the table exists so that cannot happen silently again. Fill it now, at this step, not after step 6 has already decided the card's verdict. **Commit the table with `./scripts/register-commit.sh --role QA --message "<message>" <card path>` from a checkout at the trunk tip, such as the primary checkout after `git pull --ff-only` on the trunk, not from the Dev's worktree**: from a checkout whose base is older than the card it refuses the edit as stale. **Plus the shadow-check row (a fixed id, `shadow-check`): `assertions removed` — `none`, or each assertion this change removed or weakened, with its replacement.** Its text goes in the pointer cell; the verdict and evidence-kind cells are `—`.
   **A `test`/`file:line` row's pointer carries a `path:line` (or `path:a-b`) and a short verbatim quote in double quotes after it**, e.g. `| AC1 | PASS | file:line | src/add.js:12 "return a + b" |` — the landing gate re-reads that line at the revision being landed and refuses if the quote is not there (whitespace normalised) or the `path:line` does not resolve. **An AC with several pieces of evidence is one row listing every pointer, each followed by its own quote** — `README.md:2 "first quote"; src/a.js:8 "second quote"` — and the gate reads each quote against the pointer it follows, so a pointer with no quote is refused, and so is a second row for the same AC id. A quote is at least 8 characters, because a shorter fragment is on almost any line (a cited line shorter than that is quoted whole). A quoted line that contains a pipe is written with the pipe escaped, `\|`; the gate reads it as `|`. A line that contains a double quote is quoted whole with each `"` written `\"`, or by any quote-free substring of the line, 8 characters or more. Backticks are ignored in the cell and on the cited line, so a line that contains them is quoted verbatim. A pointer's quote is the first double-quoted string after it, and each next one only when it follows the previous quote with nothing but whitespace or `;` between; any other double-quoted phrase in the cell is prose and is not checked. `gate-diff`/`fixture-diff` rows need no quote (there is no single line to quote); one that has a `path:line` followed by a quote is held to the same floor for the observed count below, and a quote that fails counts for nothing and is not refused. **In every kind of row, each `word:number` outside double quotes in the pointer cell is read as a `path:line` and must resolve**, so write a time, a ratio or a host and port without the colon-number form (`6.02:1` is read as the file `6.02`, line 1); a refusal names the row and the token. **In a `test` row, a test may be named instead of a line: `path:"<test name>"`** (a colon, then the name in double quotes, spelled as the file spells it), opening the cell or following a `;`. The gate finds the one line that holds the name, so the row survives edits that move lines; the name is its own quote (8 characters or more) and must occur exactly once in the file at the landed revision. In any other row, or anywhere else in a `test` row, `word:"…"` is prose, as before. When a plain quote has moved and occurs once elsewhere in the file, the refusal names the line it is at now. **An `artifact` row cites a file already committed on the trunk, such as a screenshot or a render; [`dev/evidence/`](../../dev/evidence/README.md) says who commits it and who compares it.** Write its pointer as `<path> <full blob sha>`, the sha copied from `git rev-parse <remote>/<trunk>:<path>` (all of it; a prefix is refused), and put any note in double quotes. A row lists every `<path> sha` pair it cites. The landing resolves each pair on the trunk, never on the branch, and no quote is read. QA cites an image by its sha and never reads the image, a dispatched leg included. The table needs at least one row the gate re-read a line for: a `test`/`file:line` row, or a row of another kind whose pointer cell ends `; <path>:<line> "<quote>"`, found on that line (a passing `qa-cell` check does not stand in for either), since a table of only the other kinds, with no such pointer, gives the gate no line to re-read and is refused. That is still one row for the AC, with the pointer in the same cell. A pointer cell that is empty, `<placeholder>`, or one of the other stock non-answers (`n/a`, `tbd`, `see above`, `-`, `x`, `...`, …) is refused the same way regardless of kind.
   **The card's own file is not evidence:** a pointer to it, in any board column (`progress/<status>/`), is refused (`qa-verdict-self-pointer`). The card records the review, it is not the content the AC is about, and its path changes when it moves — cite the code, test, document or fixture line that shows the AC met.
   **The cited line is the assertion that shows the AC's observable** — not a test's title, a declaration or a call site. The one exception is a name pointer in a `test` row: it cites the test's title line, and you have read that test's assertions. **An AC whose population includes work the card does not deliver is not a `PASS`**: it is `FAIL_AC`, or the card is wrong and goes back to the PM — `PASS_AC_CORRECTED` corrects an illustration, never scope.
5. **Cross-cut checks based on what the change touches.** Which checks fire is a **project** question — the list lives in § Project duties below and in PROJECT.md. The ones below this line are portable and bind everywhere — count them where they are written rather than trusting a digit here:

   - **Zero-drift on pinned output.** Where the project pins output (goldens, snapshots, fixtures), the default gate is that **the pins must not move**: a regeneration run leaves the working tree **clean**, and any drift is an unintended regression → FAIL. The single exception is a **consented change**: the change lands with regenerated pins, **only the AC-named ones may differ**, and that diff **IS** the spec record of the intended change. Any pin that moved outside the AC-named set → FAIL.
   - **A negative capability claim.** If the change ships or edits a *cannot / impossible / not supported / does not exist*, ask **which forms were actually tried, and does the claim's scope exceed them?** The claim must either enumerate the attempts or say the untried forms are **unmeasured**. A class-level *cannot* grounded on evidence about one instance is a **FAIL even with the suite green** — nobody retests a documented negative. Doctrine: [`process/doctrine/negative-claims.md`](../../process/doctrine/negative-claims.md).
   - **A LOAD-BEARING claim, of any shape — ask for a second ROUTE, not a second opinion.** A claim is load-bearing if you will act on it, or if its being wrong changes your verdict; the sorting question is *if this is wrong, what happens?* **Your own agreement is not a second route** — two readers re-deriving one mechanism along one route is one measurement read twice, and that is the way a reviewer fails while doing everything else right. So: a **count** is re-derived a second way, a **guard** is shown both firing AND staying quiet (a guard only ever seen refusing has not been shown to permit), a **diagnosis** is reproduced with the suspected cause removed. Doctrine: [`process/doctrine/negative-claims.md`](../../process/doctrine/negative-claims.md) § A.5, *When this binds*.
   - **A check added beside an existing one**, both refusing some of the same inputs: ask **does the existing check's own test still redden when the existing check is broken, with the new one in place?** If it stays green, the new check has shadowed the old one: the old check's tests cannot tell it from its neighbour, and its coverage is gone while every gate stays green. The change owes the old check a test only it catches, or retires it on purpose. **An unaddressed shadow is a FAIL even with the suite green** — the change removed coverage and nothing reports it. **This is the same question the `## QA Verdict` table's `shadow-check` row already answers (step 4)** — check that row, do not re-derive the question here. Doctrine: [`process/doctrine/instruments.md`](../../process/doctrine/instruments.md) § A.8, *a guard shadowed by a newer one*.
   - **A branch that touches a declared test path (`TEST_GLOBS`, `scripts/config.sh`).** Its `## Ablation` section must be well formed — a real `Broken:` and `Red line:`, not `<placeholder>` — and the ablation described must actually be reproducible against the branch: re-run it, with the build step the section names if it names one. `finish-pr.sh` checks the section is present and well formed; it does not check the ablation is true. FAIL if it does not reproduce.
   - **A forward-looking sentence** in a shipped surface (*a future release may…*, *not yet*, *is planned*, *does not ship today*) → ask **is it deleted, or registered with a falsifier the suite resolves?** Roadmap prose in a shipped document is **deletion-first**; a sentence kept because a reader must plan around it now belongs in a guard registry with the import path, parameter or key whose *existence* would make it false — and the half that matters is the guard reddening when the falsifier **now exists**. **An unguarded promise is a FAIL even with the suite green**: nobody re-checks a documented *later*. A dated status snapshot — what is true now, as of a date, with no commitment — is not a promise; a sentence a reader must act on later is.
   - **A change to the gate.** A diff to `scripts/verify.sh` **or to anything its `GATES` rows invoke** is a gate change — the trunk's runner still runs the branch's copy of a script it calls. FAIL any weakening the AC does not name.
   - **A successor doc, a closed plan, or an overturned conclusion** → **the predecessor must carry its stamp in the same commit** — a stamp promised for later never happens ([`process/doctrine/staleness.md`](../../process/doctrine/staleness.md)). FAIL if the stamp is missing; **not** a follow-up bug.

6. **Decide.** PASS or FAIL per the next section.

## Definition of Pass vs Fail

**PASS — all of:**
- Every AC bullet marked PASS with concrete evidence.
- The full gate runner green (no new failures vs the trunk).
- The project's binding extra gate run and clean, where this change class requires it.
- No `Blocker` or `Critical` bug found.
- Adjacent features still work (smoke-walk anything previously shipped — in `progress/qa_complete/` or, once swept by `archive.sh`, `progress/done/`).

Action on PASS:
- **A decomposed issue** (one with `progress/subtasks/<PREFIX>-NNN/`) passes only when every subtask is in `qa_complete/` or declined with its reason: `finish-pr.sh` and `move-issue.sh` refuse the parent otherwise, naming the open slices. A slice reaches `qa_complete/` through `./scripts/subtask.sh move <id> qa_complete`, which applies the same `## QA Verdict`, `forks:`, `## Ablation` and board-property checks to the slice's own card: fill its table as you would the parent's.
- **Sign-off before landing.** A change that adds net-new public surface (a new public signature, output shape or externally visible operation: `.claude/roles/orchestrator.md`, the discriminator) lands only with the operator's sign-off. A runner brief that records none (`signoff` unset) forbids the landing: verify, leave the branch unmerged and the issue in `dev_complete/`, and report `landing=deferred`; the operator lands it after reading the diff.
- Run `./scripts/finish-pr.sh <PREFIX>-NNN` (with `--worktree`, per step 2) — **the copy that runs, and every library and script it runs, must be byte-identical to the trunk's committed copy**: a branch's changed copy of any of them, or a local edit, refuses with no override, naming the files, so land such a branch — or one forked before the trunk's copy last changed — from the primary checkout on the trunk with `--worktree <its checkout>` — one forge-agnostic pure-git command (no forge CLI, no approve step) that:
  1. Squash-merges the work branch into `<trunk>` locally and pushes, then deletes the remote branch, and the local one unless a worktree holds it (it then names the command to run once that worktree is done).
  2. Advances the issue file `dev_complete/ → qa_complete/` via `move-issue.sh`, inside the standing kanban worktree: commits as `[QA] <PREFIX>-NNN → qa_complete: ...` and pushes. **No commit is made in your checkout** — if it is sitting clean on the trunk it gets fast-forwarded so the board view stays live. It **can be moved**, and the run says so when it is: a clean checkout on the landed branch is switched to the trunk, and the checkout the gate ran in is **detached at the landed commit** for the post-merge reading (left alone if it has uncommitted changes).
- **Gating another checkout (`--worktree`).** When the branch is held by a worktree (step 2) or the primary checkout belongs to a concurrent leg, point the blocking pre-merge gate at your own worktree with `./scripts/finish-pr.sh <PREFIX>-NNN --worktree <path>`. The script runs the gate itself, in that worktree — *the trunk's committed* runner — **you pass a location, not a command.** A caller-supplied gate *command* is refused on the production path, deliberately: a wrapper the caller writes can lie about the gate it ran. `--worktree` must name a genuine git worktree of this repo whose gate runner is committed and unmodified, or it is refused. After the landing, that worktree is **left detached at the landed commit** so the post-merge check reads the trunk there, not your branch tip; check a branch out before you work in it again.
- **A `qa-verdict-same-agent` refusal** means the agent that committed this card's `## QA Verdict` on the trunk also committed code on the branch, in the same session (recorded by the Bash hooks, which are off until the human copies `.claude/settings.json.example` to `.claude/settings.json` — [`process/contracts/agent-record.md`](../../process/contracts/agent-record.md); a session's own thread is one agent). Nothing was changed: the review must come from a different agent or session — dispatch QA as its own agent, or review in a fresh session — and that reviewer re-walks the AC and commits a changed table (the check reads the newest commit that changed the section), then the landing is re-run. `subtask.sh move <slice> qa_complete` refuses a slice the same way. `AGENT_CHECK: UNRUNNABLE` means no record was found on one side — the state of every landing while those hooks are off — and the landing proceeds, so no refusal there is not evidence the review was independent.
- **A refusal that names a board property** (`board-id-integrity`, `board-blocks-asymmetric`, `board-citation-unresolved`, `board-corpus-coverage`, `board-register-shape`) means the branch itself introduced a finding `./scripts/check-board.sh` reports for that property (a card id, a `blocks:` pair, a `[decision: D-NN]` citation, a `requirements/` or register change). Nothing was changed: the refusal prints the finding; hand the branch back to Dev to fix it, then re-run. **`board-property-unreadable` is the exception:** the check could not read, so it judged nothing, and what it names decides the owner. A trunk-side cause (the trunk's declarations or libraries, a scratch directory it could not make, or a reader that failed on the trunk's own tree) is fixed there: fix it, or stop and hand off, then re-run, and do not hand the branch back to Dev. A reader that failed on the landed tree prints its own last words naming the file; the branch adds or changes that file, so hand the branch back to Dev to correct it.
- `finish-pr.sh` is the one landing route: it gates the branch before the merge. If it cannot run, stop and hand off with the reason it printed; a squash-merge made by hand with plain git skips that gate, and the later move to `qa_complete/` can only run `./scripts/verify.sh --quick` on the trunk, refusing on a red.
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: PASS — landed.`

> **THE VERDICT VOCABULARY IS AUTHORED IN ONE PLACE, and this section is its operating detail.**
> [`../../process/MANUAL.md`](../../process/MANUAL.md) § The Dev → QA handoff, step 6 ratifies the
> verdicts, each with a stable token — **`PASS` · `PASS_AC_CORRECTED` · `FAIL_AC` · `FAIL_REGRESSION` · `HUMAN_NEEDED`** —
> and a **separate** field for whether the change reached the trunk: **`landed` · `deferred` ·
> `not_applicable`**. What follows is *how to act on each*, not a second enumeration. If this
> section and that list ever disagree, **that list wins and this one is the defect.**
>
> **Report the two separately, and never trade one for the other.** A green review whose landing was
> deliberately deferred — a blocked-push regime, a held trunk — is `PASS` + `deferred`, and it is a
> **success**. A docs-path issue has nothing to land at all: that is
> `not_applicable`, which is why the field is not a boolean.
>
> **If the gate runner reports a gate that could not RUN, you have no verdict to issue.** There is no
> evidence about the implementation, so neither FAIL token is honest — both assert something false
> about the code. Stop and report the precondition failure.
> **The same holds for an AC that names a gate the tree under review does not hold** — not in its gate runner, or its machinery absent, so the runner cannot report it. Run it against a tree holding both this change and the gate, and record that tree and commit in your review evidence; or stop and report the precondition failure, naming the AC (MANUAL § The Dev → QA handoff, step 6).
>
> **A review that forms no verdict is reported as none.** In an orchestrated run, a review leg that returns nothing, or a value outside the tokens, is filed as `NO_VERDICT` — unreviewed, not failed — and never as `FAILED_AFTER_FIX_ROUND` (MANUAL § The Dev → QA handoff, step 6). **In a runner's structured review result, stopping on a precondition failure has its own field:** set `precondition_failure` to name it and omit `verdict` — the run files that as `NO_VERDICT` and reads no verdict beside it, so never invent a token to fill the slot. A park's review is covered the same way: one that returns nothing is `NO_VERDICT`, never `PARK_UNVERIFIED`.

**Mutants — the boundary, made executable.** For each boundary an AC names, write a mutant: a change of a few lines to the code that the project's tests should notice, as a patch under `dev/evidence/<card>/mutants/` (the format is in `dev/evidence/README.md`). Apply it, run the project's `MUTANT_CMD` yourself, and copy the red line it produces into `Expect:`; a mutant that still passes means the AC is not covered, so the AC is FAIL_AC, or HUMAN_NEEDED if you cannot tell whether the mutant is equivalent to the real code. An AC with nothing to mutate gets a line in `waivers.txt` with its reason. Commit them on the trunk with `./scripts/register-commit.sh --role QA`. When the project declares `MUTANT_CMD`, the landing runs them.

**HUMAN_NEEDED — an AC you cannot decide** (the behaviour needs an environment the tree cannot exercise, the AC has two readings the tests satisfy equally, it asks for a human judgement, or a surviving mutant you cannot call equivalent or a real gap): run `./scripts/ask.sh --role QA "<the question>" --default "<the working default>" --card <PREFIX>-NNN`, commit the file it wrote with `./scripts/register-commit.sh --role QA`, cite it as the row's `artifact` pointer, and park the card: `./scripts/move-issue.sh <PREFIX>-NNN blocked --role QA --note "<the question>"`. The landing and the move to `qa_complete` refuse the card while its table carries the token; once the principal has answered, re-walk the AC with the answer and set the row to `PASS` (the answer is the new evidence), `FAIL_AC`, or `PASS_AC_CORRECTED`. It is not a way to pass an AC nobody checked.

**FAIL — any of:**
- One or more AC bullets unmet.
- Any `Blocker` or `Critical` bug found.
- Test regression (a test green on the trunk is red on this branch).
- The binding extra gate is required and was not run, or was run and is not clean. *(Not run because the tree under review does not hold it is not a FAIL: it is the precondition failure above, and no verdict is issued.)*
- Drift in pinned output outside a consented, AC-named set.

Action on FAIL splits by reason:

**FAIL on AC unmet** (the original issue's own AC isn't satisfied):
- `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role QA --note "Review — FAIL on AC. AC unmet: <which>."` (auto-commits as `[QA] <PREFIX>-NNN → in_progress: ...` inside the kanban worktree).
- Record the FAIL verdict and per-AC evidence in the issue file's `## QA Verdict` table — there is no PR to comment on; that table is the review record. `move-issue.sh`'s `--note` adds the FAIL line to the Activity log.
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: FAIL — AC unmet.`

**FAIL on regression** (a previously-green test broke — a red gate — at any severity, or a `Blocker` or `Critical` bug found in behavior the suite does not cover, whether or not the AC is met):
- File each bug **from the trunk, not the work branch** — the card is published there, and `next-id.sh` reads the trunk only as last fetched: in the primary checkout (not the Dev's worktree), `git switch <trunk> && git pull --ff-only`, then `./scripts/new-bug.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories ... --discovered-in <PREFIX>-NNN (or <PREFIX>-NNN-sM for a slice) --severity <its severity>`, then commit and push the card with `./scripts/register-commit.sh --role QA --message "<PREFIX>-NNN: mint" progress/todo/<PREFIX>-NNN-<slug>.md` before citing its id. `--id` is **required**. The script creates `progress/todo/<PREFIX>-NNN-<slug>.md` with `type: bug`, the RIDER body, and `discovered_in:` pointing back to the issue under review.
- `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role QA --note "Review — FAIL_REGRESSION. Bugs filed: <PREFIX>-NNN."` Do not merge. The verdict and evidence go in the `## QA Verdict` table (the review record); the note is the Activity log line.
- Append `progress.md`: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: FAIL — bugs <PREFIX>-NNN, <PREFIX>-NNN filed.`

`Major` and `Minor` bugs in behavior the suite does not cover do **not** fail the review (calibrate to the project's quality bar); a broken test is a red gate, which fails at any severity. File them the same way with `--severity <Major|Minor>`, and land as in Action on PASS: `./scripts/finish-pr.sh <PREFIX>-NNN --note "Review — PASS. Bugs filed: <PREFIX>-NNN."`, plus `--worktree <the checkout you reviewed in>` per step 2; PM decides defer-or-fix.

### The third verdict — PASS-with-AC-correction

Sometimes an AC's *illustration* is wrong and the implementation is right: the example baked
into the acceptance criterion asserts something the source does not support. **The scope is
the illustration, never the requirement** — if the AC asks for the wrong *behavior*, that is a PM
decision, not a reviewer's correction
([MANUAL § The Dev → QA handoff, step 6](../../process/MANUAL.md)). **Do not FAIL the
implementation for matching reality.** PASS it, **land the AC amendment with the issue** —
replacing the wrong illustration with the corrected one **and its source**. Record the register entry
for the correction first (yours in the same change, or the PM's already on trunk with this card's id in its Provenance, which `forks:` then names; one added on the branch
is named in `forks:` and cited by a PRD or marked `[cross-cutting]`) and cite it as
`[decision: D-NN]` on the amended AC bullet (an AC changed after the card left `todo/` is refused at landing without a citation on that bullet;
[MANUAL § Execution discipline, item 6](../../process/MANUAL.md)) — then send the note to PM, who keeps or
revises the ruling: an AC illustration that was wrong once is a signal about where this project's facts
are being guessed.

**Verify before you invoke it.** The verdict is only available when you have **checked the fact
yourself** against a citable source. *"The AC looks off to me"* is a FAIL or a question, never
this — without the source, the correction is a guess replacing the AC's claim, and the amendment
would carry it into the issue as settled.

The authoring rule that prevents a wrong illustration is
[pm.md § Definition of Ready](pm.md#definition-of-ready).

### Output-length calibration

The verdict, the Activity note and the bug file are billed output; size them deliberately.

- **Lead with the outcome** — `PASS` / `FAIL` first, then the per-AC evidence.
- **Final report ≤ ~30 lines.** One line per AC bullet with its pointer is the target shape.
- **Commit subjects compact** — what + why in one line (`move-issue.sh --note` is a note, not a
  report).
- **Activity notes carry evidence POINTERS** — a test name, a `file:line`, a result line, a
  command plus its count — **never a pasted transcript.** "Looks good" is not evidence, but
  neither is a wall of output: the pointer a reader can re-run is.

## Project duties — the adapter fills this

Steps 3 and 5 above deliberately do not enumerate this project's cross-cutting checks, because
those are **project law and do not travel**. The adapter (`AGENTS.md`) and `PROJECT.md` own the
list; fill it in here as **trigger → check → guard** triples, so a fresh QA agent can tell from
the diff alone which checks fire:

- **The binding extra gate.** What it is, which change classes trigger it, which target it may
  touch, what authorization it needs, and what its clean output looks like. State plainly the
  reason it exists: **an offline suite is blind to whatever it stubs**, and regressions have
  shipped past green suites on exactly that gap. (`<fill in>`)
- **Living capability matrices.** Surface → document → guard, for any hand-kept table that must
  agree with code. (`<fill in>`)
- **Generated / projected documents.** Surface → source of truth → guard, for anything held
  byte-identical to a projection of code. Two things to *read* rather than only run: **(1)**
  does any new row carry real evidence — a capture, a live observation, a cited document — and
  is anything neither observed nor confirmed labelled as **unverified** rather than asserted;
  **(2)** does any new code path try to widen or escalate a privilege. **A value invented from
  memory is a FAIL even with the suite green, because a guard can only check the value is
  *known*, not that it is *true*.** (`<fill in>`)
- **The front door.** The consumer-first surfaces and their guards. Green means the door tells
  the truth; red names the claim that drifted. **Front-door drift is an unmet gate, not a
  follow-up.** (`<fill in>`)
- **The zero-drift surfaces.** Which pins, and what a consented change looks like. (`<fill in>`)
- **The look / visual gate**, if the project has a rendered surface — or **DORMANT**, said
  explicitly. (`<fill in>`)

**Absent means absent.** If this project declares none of a given class, write *"this project
declares none"* rather than leaving a blank — a blank bullet reads as an unfinished adapter and
the next reviewer will guess.

## Dogfooding rounds — the QA half

*When the project holds a dogfooding round*, QA does the **grading** — the same
evidence-before-assertion discipline as a review, with two additions: **re-verify every reported
outcome independently against the artefact itself, never the participant's account of it** (§ A.3),
and **grade cold**, with the findings register unopened until the grading commit exists (§ A.5).
Two things QA does **not** do in a round: judge whether a provocation was handled well from the
delivering instrument's output (§ A.4), or attack its own consolidation (§ A.14). A **Blocker halts
its scenario, not the round** (§ A.17). All five are
[`process/doctrine/dogfooding.md`](../../process/doctrine/dogfooding.md).

## Bug filing format

Bugs are work items in the unified `progress/` system — same lifecycle as features, different body shape. Each bug is a file at `progress/todo/<PREFIX>-NNN-<slug>.md` with `type: bug` and a RIDER body. Use `./scripts/new-bug.sh` to scaffold; it copies [.claude/templates/BUG.template.md](../templates/BUG.template.md) and pre-fills the frontmatter. **Do not invent variants.**

**RIDER** = the five mandatory elements (defined in [.claude/templates/BUG.template.md](../templates/BUG.template.md)):

| Element | Content |
| --- | --- |
| **R**eproduction Steps | Preconditions + numbered steps (concrete, copy-pasteable actions) |
| **I**mpact | Severity (`Blocker` / `Critical` / `Major` / `Minor`) + scope of affected users/features |
| **D**evice/Environment | Runtime + version, OS, key dependency versions, live-vs-fixture state, repo SHA |
| **E**xpected vs Actual | What the AC / PRD / common sense said should happen, vs what did happen (with evidence) |
| **R**eferences | Output-artifact path, log/traceback snippet, related PRD § story, related issue ID, suspected `file:line`, root-cause hypothesis |

> **On worked examples.** A filled RIDER body is worth more than the table above — but it must
> be a **real** one. **Keep the first genuinely good bug your project files as the house
> reference** and link it from the template. Do not paste a fictional example: an invented
> `file:line` and an invented payload teach invented facts, and the next filer copies them.

## Severity scale

**Defined HERE, in the table below** — `BUG.template.md` carries the four labels and points back here for their meaning. The action column reflects a moderate quality bar; adjust for your project (prototype vs production) per PROJECT.md.

| Severity | Definition | Default action |
| --- | --- | --- |
| **Blocker** | The product is unusable; the core flow cannot execute. | Auto-FAIL. Original issue back to `in_progress/`. Fix before any merge to the trunk. |
| **Critical** | A major feature is broken with no workaround; a key flow doesn't work. | Auto-FAIL. Original issue back to `in_progress/`. Fix before the next release. |
| **Major** | A feature is degraded but a workaround exists. | In behavior the suite does not cover, the original issue may PASS to `qa_complete/` if its AC is met. File the bug in `progress/todo/`; PM decides defer-or-fix. |
| **Minor** | Cosmetic / edge case / polish. | In behavior the suite does not cover, the original issue PASSES if its AC is met. File the bug in `progress/todo/` for the backlog; do not block. |

**A broken test fails the review at any severity** — it is a red gate, and `FAIL_REGRESSION`.

## Session end checklist

- [ ] Every reviewed issue file is in its correct folder — `qa_complete/` (PASS) or `in_progress/` (FAIL).
- [ ] Every new bug file lives in `progress/todo/` with a full RIDER, a unique id, `type: bug`, a severity, `discovered_in`, and branch `fix/<PREFIX>-NNN-<slug>`. Created via `./scripts/new-bug.sh`.
- [ ] Each verdict + bug IDs recorded in the issue file's `## QA Verdict` table, with the move note in the Activity log (via `move-issue.sh --note`). Forge-agnostic pure git — no PR to comment on or approve.
- [ ] `progress.md` — one line per issue reviewed: `YYYY-MM-DD [QA] review of <PREFIX>-NNN: PASS/FAIL — <reason or bug refs>`.
- [ ] No output files (gate diffs, sample artifacts) left untracked that should be in git.
- [ ] **Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`:** the session-close questions answered, and this session's `progress.md` entry ends with `kit-feedback: none` or `kit-feedback: K-NN[, K-NN…]` — as a dispatched leg, instead of that line put one `kit-finding: <what; kit file:line or "silent">` line per finding in your `progress.md` entry, and the orchestrator writes the entries — `process/MANUAL.md` § Kit feedback.
- [ ] If notifications are configured, fired a `done` ping with the verdict — `./scripts/notify.sh done "QA: <PREFIX>-NNN PASS/FAIL" --session <slug>`. No-op if notifications are off.
