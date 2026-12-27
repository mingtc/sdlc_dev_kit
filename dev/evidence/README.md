<!-- KIT-CLASS: KIT — the verdict-evidence convention. Travels unedited; it names no project. -->
# `dev/evidence/` — the evidence a card produces: what a QA Verdict row cites, and what Dev leaves

`dev/evidence/<card-id>/` holds the files that show an AC met or a claim established when the proof is not a line of
code: a screenshot, a render, a diff image, probe output. A `## QA Verdict` row cites one with the `artifact` evidence
kind (`.claude/roles/qa.md` step 4) as `<path> <full blob sha>`. The card's directory also holds QA's mutants (§ Mutants, below).

**Who commits what, and when — stated here once.** QA cites an image by its blob sha and never takes one, and reads one only where the card or the brief opts in (below)
(`.claude/agents/qa-worker.md`). A human or the orchestrator compares the images, and QA records their result on the row, unless the cell check that reads the row states otherwise.
**A card may opt in to QA reading an image**, by naming it as read by the reviewer (in the card, or in the brief that dispatches QA); the row's pointer then carries a quoted note of what the reviewer saw. The ban is the default because a read costs quota; an owner's screenshot is binding evidence, and a row resting on a description of it reviewed nothing. **No brief carries the seat's description of an image to a fresh-eyes leg**: the leg reads the image itself, or its row says it did not.
A file is committed in one place, by Dev, QA or the project's tooling, and which place depends on whether a QA row will cite it:

- **A file an `artifact` row will cite** (a build screenshot included) goes to the trunk, below.
- **Any other evidence Dev produces for its card** (probe output, a log, a record a manual check read) is committed on the
  card's work branch, under `dev/evidence/<card-id>/`, by Dev, in a commit of its own whenever it changes, before or after
  the code commit; it reaches the trunk when the branch lands. `scripts/githooks/pre-commit` lets that commit through when
  every staged path is under the directory of the card the branch's own name carries (`<kind>/<card-id>-<slug>`). Another
  card's directory, or any other metadata path in the same commit (the card file included, however it got there), keeps
  the refusal. **Never edit, delete or re-add, on the branch, a file the trunk already holds**: a QA row may cite its sha,
  and the hook refuses it in any commit, code or not; add a new file instead. The trunk's own copy, which a merge of the trunk stages, is no change and passes. The PM pre-mints nothing here (the AC names what the evidence must hold), or mints it under a name Dev never edits: Dev's completed copy is a new file on the branch.
- **A path a test reads is code, not evidence**: list it in `CODE_GLOBS` and it commits with the code.
- **QA's own evidence, cited or not** (a probe QA ran, a log it read), goes on the trunk with `./scripts/register-commit.sh
  --role QA`, never on the work branch: a QA commit there makes QA an author of the branch, and the landing refuses its
  verdict (`qa-verdict-same-agent`).

- **The file is on the trunk before the row cites it**, committed with `./scripts/register-commit.sh --role
  <role> --message "<message>" dev/evidence/<card-id>/<file>`, one path per file (a directory is refused). The
  landing resolves the pair on the trunk, never on the work branch, so a file only on the branch is refused.
- **The sha is the whole blob sha**, copied from `git rev-parse <remote>/<trunk>:<path>` (all of it;
  a prefix is refused). It ties the row to the bytes it cites.
- **Name each file for the AC it shows** (`AC2-login-error.png`); a row citing several files lists
  each `<path> <sha>` pair. **A file a cell check names itself is the exception:** Dev makes it at handoff under the name
  the check's `Next:` gives, not the AC's, and commits it to the trunk as above. A copy of a render a commit holds is
  `git show <commit>:<path to the render> > dev/evidence/<card-id>/<the check's name for it>`.
- **A file is never edited after a verdict cites it.** A changed render is a new file, cited from that AC's row.
- The table still needs one row the gate re-reads a line for: a `test` or `file:line` row with a quote, or an `artifact` row whose pointer cell ends `; <path>:<line> "<quote>"` (the gate re-reads that line; a `"` in a quote is written `\"`, a `|` `\|`); a passing `qa-cell` check does not stand in for it.
- **Where a cited line is read.** A `path:line` into this directory, a doc or any other record (a path the trunk's
  `CODE_GLOBS` does not name) is read at the trunk, where QA commits the file before the row cites it; one that does not hold
  there is read at the branch tip if the branch's own commits changed the file. A `path:line` into code is read at that tip. With `CODE_GLOBS` undeclared every one is read at the tip
  (`process/contracts/landing-gate.md` § 3). A note in an `artifact` row is written in double quotes, which the gate does
  not read: an unquoted word is read as a `<path> <sha>` pair and refused.

## A phone-width screenshot

A headless browser's window size is not the width the page is laid out at: one Chrome's `--headless=new --window-size=390,844
--screenshot` wrote a 390x844 PNG of a page laid out wider and cut off at the right edge. A PNG's dimensions prove nothing about
that width. To shoot a page at a phone width, put it in a frame of that size and screenshot the frame's page at the same window size:

```html
<!doctype html><meta charset="utf-8"><style>html,body{margin:0}iframe{border:0;width:390px;height:844px}</style>
<iframe src="<the page's path or URL>"></iframe>
```

**The PNG is opened once before its verdict counts:** nothing else would show a crop. A dispatched leg takes no screenshot and reads
no image: a PNG the project's tooling makes for its card gets the Orchestrator's look (`.claude/roles/orchestrator.md` § QA fresh-eyes rule); otherwise open it yourself before committing.

## Mutants — what QA writes so the landing can run the boundary

A **mutant** is a small change to the code that the project's tests should notice. QA writes one for each boundary a PASS row's AC names, commits it **on the trunk**
(`./scripts/register-commit.sh --role QA --message "<message>" <paths>`), and `finish-pr.sh` runs it; a mutant the tests do not notice refuses the landing. **This is the one home
of the format.** The gate reads every mutant, the declaration and the card from the trunk's tip, never from the branch, so a branch can neither delete a mutant nor soften what it is judged by.

```
dev/evidence/<card-id>/mutants/<AC id>-<nn>.patch     one mutant (nn = 01, 02, …)
dev/evidence/<card-id>/mutants/waivers.txt            one line per AC with nothing to mutate: <AC id>: <a reason of at least two words>
```

A `.patch` is three header lines, a blank line, then the output of `git diff` against the branch's code:

```
AC: AC2
Boundary: input exactly 10 is accepted
Expect: "RED: ten should be ok"

diff --git a/src/limit.sh b/src/limit.sh
…
```

- **`Expect:`** is text the declared command prints when it goes red because of THIS change. QA applies the patch, runs the command by hand, sees the red line and copies the part
  that names the assertion. The quotes are optional: one surrounding pair of double quotes is dropped, and the rest is matched literally, as a part of one output line. A red run without that
  text is `mutant-wrong-red`, never a kill; its refusal shows the first new line that names a failure, or says no new line does. While QA has not run it, the line is `Expect: ?`, and the landing refuses `?`.
- **What a patch may change:** lines of code only. No new, deleted or renamed file; no path under `TEST_GLOBS`; not `scripts/verify.sh` or `scripts/config.sh`; at most 10 changed lines;
  at most 4 mutants for one AC and 12 for a card.
- **Coverage:** every `PASS` or `PASS_AC_CORRECTED` row needs at least one mutant for its AC or a line in `waivers.txt`. A waiver is a committed, countable line with a reason; it is not a
  `HUMAN_NEEDED` row (that says QA cannot decide whether the AC is met).
- **Armed when** the trunk's `scripts/config.sh` declares `MUTANT_CMD='<command>'` (the project's own: typically `scripts/verify.sh --quick`; it runs in a plain export of the branch with no
  `.git`, after `POST_MERGE_PREP`; no git repository is found from it, so a command whose gates call git there fails on the unmutated export and is refused `mutant-check-could-not-run`), `CODE_GLOBS` and `TEST_GLOBS` are both declared and not empty, and the branch changes a `CODE_GLOBS` path. Otherwise the landing prints one
  `MUTANT_CHECK: did not run — <why>` line and refuses nothing: the lever is off, and the line says so.
- **What the gate does:** the command once on the unmutated export (not green: nothing measured, `mutant-check-could-not-run`), then once per mutant. `mutant-survived` (exits 0),
  `mutant-wrong-red`, `mutant-unusable` (a header, an AC, a path, a size, a coverage or an `Expect:` fault, or a patch that no longer applies: QA re-cuts it at the branch tip),
  `mutant-check-could-not-run` (a red baseline, a prep that failed, a hang past three times the baseline), `mutant-inputs-changed` (a mutant, the command or the card moved while it ran: run it again).
  The runs come before the lock; every refusal says what to do next.
- **Where the format is read without running anything:** the move to `qa_complete/`, the pre-commit hook for a file staged by hand, and the upgrade's open-card probe read the
  format of QA's files (not the coverage, which a landing that changes code asks) and refuse a fault as `mutant-unusable` or `pre-commit-mutant-unusable`; none of them runs `MUTANT_CMD`.
- **A slice's move:** a slice that has its own branch (its card's `branch:` resolves) runs the mutants at `subtask.sh move <id> qa_complete --role QA`: the runs a landing makes, on that branch, made before the
  kanban lock with the key of every input they read taken again under it (`mutant-inputs-changed` when one moved), and in full, so a `PASS` row with no mutant and no waiver is refused there
  (`mutant-unusable`). A slice with no branch of its own has no code to mutate: its move reads the format only, and says `did not run` where the lever is armed.
- **A limit, said plainly:** the lever is only as good as QA's mutants. A bogus kill is no worse than no mutant, so the check can only add refusals; it cannot prove the tests complete.

