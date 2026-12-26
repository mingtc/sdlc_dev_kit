<!-- KIT-CLASS: KIT — contract sheet: the verify gate. See process/EXTRACTION.md. -->
# CONTRACT — the verify gate

## 1. PURPOSE

To make *"is this repository healthy right now?"* a **single question with a single answer**, so
that no role ever re-derives the check set from prose and no two roles run a different one.

## 2. HARD INVARIANTS

- **One canonical entrypoint.** Every role, agent and automated caller asks the same runner the
  same way; there is no second, kinder path to the same claim.
  *Why:* two entrypoints become two definitions of green, and the weaker one wins the moment
  someone is in a hurry.
- **A fixed, declared check set, run in a fixed order.** The set is readable without running
  anything, and the order is deterministic so two runs of the same tree agree.
  *Why:* a check set that depends on invocation order or on the caller's environment cannot be
  cited as evidence by anyone but the person who ran it.
- **The check set is DECLARED SEPARATELY from the frame that runs it.** The preflight, the fixed
  ordering, the summary block and the narrowed mode are the kit's shape; *which* checks exist is the
  project's law. They are two different things and want to be readable as two different things —
  a table of gates near the top of the runner, and the frame below it.
  *Why:* interleaving them means an adopter cannot replace their half without reading yours, which
  is how a gate runner gets rewritten from scratch instead of configured.
- **The gate reports the suite it ran.** The count of checks executed is part of the output, not
  an inference from the absence of complaints.
  *Why:* a project once stacked a quietness setting on itself and lost the count line — runs
  looked clean while hiding failures, because silence was being read as success.
- **A narrowed run is a DIFFERENT, WEAKER claim, and says so.** An inner-loop mode that runs a
  caller-named subset must state that it is narrowed, and must never be reportable as the full
  answer.
  *Why:* the whole value of a gate is that its name means one thing.
- **A narrowed run still runs the cross-cutting floor, and NO option disables that floor —
  INCLUDING BY OMISSION.** The always-on set is the checks that redden because of a change made
  *somewhere else*. **The floor's declared membership is reconciled against the guards that
  actually exist, and the difference is reported IN BOTH DIRECTIONS**: a declared guard the
  enumeration does not see — whether it vanished or the enumeration's scope never covered it —
  and **a guard the enumeration lists that was never declared**. *Both differences are computed;
  a run may refuse on the first non-empty one and name the other only once that is fixed —
  what the invariant forbids is a direction that is never computed at all.*
  *Why:* those are precisely the failures a caller-chosen subset is guaranteed to miss, so making
  them optional makes the narrowed mode actively misleading rather than merely weaker. **And this
  invariant was about *options* while the likelier defect is omission:** a floor short by one
  unenrolled guard is disabled in effect, satisfies the letter of *no option disables it*, and
  defeats the entire *why*. Nothing changes the count, nothing goes red, and every narrowed run
  afterwards reports a floor exactly as complete as somebody's memory. **A one-directional
  reconciliation is the half that already ships everywhere and is not the property.**
  *And the enumeration's own failure is not an empty answer:* a missing or unrunnable enumerator
  returns nothing, and nothing is indistinguishable from *this project has no guards* — so the
  runner says **which of the two happened**: the command failed to run, or it ran and found
  nothing. Reporting the first in the vocabulary reserved for the second is the instrument
  describing itself in its subject's words. **A project that declares no enumerator gets that
  stated too**, because *not checked* and *checked and clean* are different sentences and only
  one of them is a claim the run has earned.
  **And the green claim requires an operand on BOTH sides:** a declared enumeration that returns
  nothing, over a declared floor that is empty, has reconciled nothing — there is no difference to
  report in either direction because there is nothing on either side — and it is reported as such,
  **never as a clean floor**. That state is not a refusal; declaring the enumerator before writing a
  first guard is a legitimate place to be. It is simply not a measurement.
  *Why:* with nothing on either side both differences are **vacuously** empty, so an implementation
  that reports NO DIFFERENCE without first checking that a difference was possible prints its
  strongest claim exactly where it measured least — over a tree that may hold unenrolled guards it
  never saw.
- **A CHECK ABOUT DEPLOYED BEHAVIOUR PROBES THE DEPLOYED ARTIFACT, never the working copy.** Where
  a check's claim is about something *running* or *installed* — a service is up, a command is
  usable, the published copy carries the fix — reading the file in the tree does not establish it.
  The shape that does: resolve the artifact out of the tree (`git archive <ref>` into a scratch
  directory, an unzip of the built package, the installed path) and **execute the thing there**.
  *Why:* measured twice, on two different subjects. A readiness probe answered *"the command is
  usable"* by testing the FILE while the running loop held code hours old. And a liveness check
  answered *"the server is alive"* by asserting a state file existed — immediately after the
  documented stop step, which never unlinked it. **Both checks were correct about what they read
  and wrong about what they claimed**, and neither could have gone red, because the working copy is
  where the author's belief lives rather than where the behaviour does.
  *The narrower form to keep even when the full probe is too expensive:* say in the output which of
  the two was read — the artifact or the tree — so the reader is not left inferring it.
  *(`process/doctrine/instruments.md` § A.9 is the general case: the instrument is correct and its
  reader cannot tell which question it answered.)*
- **Green is a state of the tree, never of a session** — and *session* includes **where the caller
  was standing.** The gate reads the working tree it is pointed at, holds no memory of a previous
  run, and **its verdict does not depend on the caller's working directory**: the same tree answers
  the same way from the repository root, from a subdirectory, and from a linked worktree.
  *Why:* a cached pass survives the change that broke it — and a verdict that depends on the
  caller's location is the same defect with a shorter memory. The measured form is a declared gate
  command carrying a **relative interpreter path**, which resolves against whichever root the runner
  is standing in: it works in the main checkout, and the identical tree is unrunnable from a linked
  worktree, **which is exactly where a trunk gate has to run.** A runner that cannot answer from
  there does not have one canonical entrypoint; it has one per location.
- **A RED IS A STATE OF THE TREE TOO — so a check that fails for a reason INSIDE THE RUNNER
  reports UNRUNNABLE, names the environmental cause, and MUST NOT SPEND A FAIL.** A missing
  interpreter, an absent dependency, a credential the runner needs and does not have, an exit 127:
  none of these is evidence about the change under review, and reporting one as a failure asserts
  something false about the code.
  *Why the invariant above needs its other direction stated:* *"green is a state of the tree"* is
  read as a rule about **caching a pass**, and every reader agrees with it. The same sentence
  running the other way — **a red must also be about the tree** — is the one nobody applies,
  because a red already feels like bad news and bad news feels like a finding. So the gate that
  correctly refuses to cache a pass will happily hand out a FAIL that belongs to its own
  environment.
  **What it costs when it happens: a FAIL is acted on.** Someone reads the change, cannot find the
  defect, and either concludes the report is unreliable or edits working code until the runner
  stops complaining. **UNRUNNABLE sends them to the environment, where the problem is.**
  *And a reviewer holding an UNRUNNABLE has no verdict to issue at all* — not a pass, and not
  either failure token, both of which assert something false about the implementation.

## 3. REFUSAL CONDITIONS

- Any check in the set fails ⇒ the whole gate is **red**, with the failing check named.
- A check in the declared set **cannot be run at all** (its runner is missing, its inputs are
  absent) ⇒ **red**, never skipped-and-passed. An unrunnable check is an unknown, and an unknown
  is not a pass — **and it is reported as UNRUNNABLE, in its own word, distinctly from a
  check that ran and failed.** Both are red; they are not the same fact, and the summary's
  counts separate them — **and so does the exit status, for a caller that reads only that**: a
  measured failure and an unrunnable-only red get different non-zero values, the failure
  dominating when both happen.
  *Why the status too:* a caller that reads the status and not the summary — a landing script, a
  release gate — otherwise has two choices, both bad: call every red a failure, or parse the
  summary's prose and trust a line any check could have printed.
  *Why:* the pass direction is only half of this. A runner that spells "could not start" with the
  same word it uses for "your tree is broken" is reporting on **itself** in the vocabulary reserved
  for its **subject** — so the reader goes to debug a tree that may be perfectly healthy, and the
  real cause (a missing interpreter, an unresolvable path) is the one thing the output does not say.
  Red-but-indistinguishable satisfies the letter of this refusal and destroys its value.
  *(The general rule is `process/doctrine/instruments.md` § A.9 — read-time: the instrument is
  correct and its reader cannot tell which question it answered.)*
- A runner that lets one call ask for a narrowed run **and** the full claim refuses that call; the two
  cannot be the same output (the kit's runner has no such call).
- `--quick` over a table whose every gate is class `full` runs no check ⇒ refuse (exit 2), naming the
  class column. A pass over zero checks run is the empty-but-green gate.
- A named subset resolves to nothing ⇒ refuse, naming what did not match. Silently running zero
  checks and reporting success is the worst available outcome.

## 4. WHAT GREEN MEANS

**Countable, and printed:**

1. Every check in the declared set **ran** — the number that ran is stated.
2. Every one of them **passed** — the number that failed is stated and is zero.
3. The run's verdict appears as **one summary block**, per-check and overall, in a form a reader
   can quote into a review without re-running anything.

*"It passed"* with no count is not green; it is an assertion. A narrowed run's summary
additionally states that it is narrowed and how many items it was given, so its output can never be mistaken for the full set.

## 5. MINIMAL INTERFACE

**In:** the repository tree; optionally a caller-named subset (inner loop only).
**Out:** a per-check verdict, the count of checks run, one overall verdict, and a process exit
status that is non-zero for red — so a human and a machine read the same result — and that differs
between a red with a measured failure and a red where nothing failed but a check could not run (§ 3).
**Not in:** the check definitions themselves. Which checks exist is the project's law; *that
there is one runner, one order and one summary* is the contract.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/verify.sh` — KIT-CLASS **MIXED**: this sheet describes the **kit half** only (one
  runner, fixed order, one summary block, the narrowed mode with its unskippable floor). The
  concrete checks it runs, and the membership of the always-on floor, are the project's law and
  travel with nothing.
- **It never resolves a subset's items.** It hands them to the `select` gate's runner, so § 3's refusal
  of a subset that resolves to nothing is that runner's: declare one that exits non-zero on no match.
  *Why:* an item is whatever the runner takes — a path, a node id, a name filter — and only it can read one.
- **Its exit status:** `0` green; `1` at least one check failed (whatever else happened); `2` the
  runner refused to run (its table is empty or malformed, an argument is unknown, a narrowed run's
  own preconditions failed, a command holds shell syntax or a glob, or `--quick` over a table whose every gate is class `full`); `3` nothing failed
  and at least one check could not run. Anything non-zero is red, so a caller asking only "zero or
  not" is unaffected.
- The kit's copy keeps the two halves apart: the gate set is a **declared table** near the top of
  the runner, and the floor's membership is a commented, readable list beside it — **with a
  second, also-empty seam next to it naming how this project ENUMERATES its guards as that command
  sees
  them**, which is what the list is reconciled against. Replace the table; keep the frame.
  **The list stays readable on purpose**: it is checkable without running anything, which is why the
  enumerator is a second knob rather than a replacement for it. *The kit owns where the frame looks;
  the project owns what is in the list.*
- **The reconciliation runs on the NARROWED path only, and that is a decision with a reason.** A
  full run executes every guard whether or not it is enrolled, so a short floor misleads nobody
  there; the
  floor exists for the narrowed run, which is where an unenrolled guard silently goes unrun. *A
  reimplementation may reconcile on every run — nothing forbids it — but it owes the narrowed
  one.*
- The count-line invariant in § 2 wants a regression test of its own in the project's suite — the
  one guard whose absence is invisible, because its failure mode is a run that *looks* clean.

## 7. BRINGING THE RUNNER BACK

`finish-pr.sh` refuses a landing whose gate checkout holds no committed, unmodified, executable `scripts/verify.sh`: it prints "the
landing gate is `MISSING`", `NOT EXECUTABLE`, `NOT TRACKED` or `LOCALLY MODIFIED`, or says the same of the `--worktree` you named. It
refuses one that would leave the trunk without a runner: "pre-merge gate COULD NOT RUN". `move-issue.sh` refuses a move to `qa_complete/`
where "the trunk … has no executable scripts/verify.sh". Never write a new runner over one that is there, or in place of one that was: its
gates go with it. The gate checkout is the one the refusal names, the main one or `--worktree`'s. What its commit holds decides the row;
run there (after "pre-merge gate COULD NOT RUN", in a checkout of the card's branch). It prints the mode, the type, the id and the size:

```sh
git ls-tree -l HEAD -- scripts/verify.sh
```

| It prints | Do this |
|---|---|
| `100755`, and the refusal says "the landing gate is …": the file is missing, edited, or lost its bit in this checkout only | **(a)** in that checkout; an edit of the file is dropped, so land one you want on a branch first |
| `100755`, and it says "pre-merge gate COULD NOT RUN": `<trunk>`'s runner changed after the branch was cut (`git fetch origin`, then the same command with `origin/<trunk>` for `HEAD`) | **(f)** if it prints `100644` there; **(g)**, then **(f)**, if it prints nothing or size `0` there |
| anything, and `move-issue.sh` says "the trunk … has no executable scripts/verify.sh": only `<trunk>`'s copy counts (`git fetch origin`, then the same command with `origin/<trunk>` for `HEAD`) | **(f)** if it prints `100644` there; **(g)**, then **(f)**, if it prints nothing or size `0`; **(e)**, then **(f)**, in a checkout at `<trunk>`'s tip, if `<trunk>` never held one (last row) |
| size `0`: an empty file | **(c)** if the branch emptied it; if it is empty on `<trunk>` too, **(g)**, then **(f)** |
| `100644`: committed without its executable bit | **(b)** on the card's branch; **(f)** where the branch's commit holds the bit and `<trunk>`'s does not |
| `120000`: a link | (a) if the link itself is missing or edited; otherwise the row that fits the file it names, with that file's path in the commands |
| nothing, and `<trunk>` holds the runner | **(c)** if the card's branch deleted or moved it; otherwise **(d)** |
| nothing, and `<trunk>` holds none | **(g)**, then **(f)**, if `git log -1 origin/<trunk> -- scripts/verify.sh` prints a commit: it held one; otherwise **(e)** |

A change of the branch is its Dev's: QA hands the card back first
(`./scripts/move-issue.sh <id> in_progress --role QA --note "<what the runner lacks>"`). Dev commits, pushes and hands off. The runner
judges the branch, so after a PASS its change owes a re-read: QA reads the new tip and states the verdict again, as the landing's
`qa-verdict-code-changed` refusal prints it. Then the landing is re-run, with **(d)** where the main checkout is not on that branch.

```sh
# (a) the committed copy, its bit included
git checkout HEAD -- scripts/verify.sh
# (b) record the bit; after the commit, (a) sets it on the file. `git commit -a` or `git add -A` before the commit takes it off again
git add --chmod=+x scripts/verify.sh
# (c) the trunk's copy (and the file it names, where it is a link)
git fetch origin
git checkout origin/<trunk> -- scripts/verify.sh
# (d) gate from a checkout whose commit holds the runner: `git worktree list` names them
./scripts/finish-pr.sh <id> --worktree <path>
# (g) the runner as <trunk> held it before the last commit that touched it, from a checkout at its tip; (f) lands it
git checkout "$(git log -1 --format=%H origin/<trunk> -- scripts/verify.sh)^" -- scripts/verify.sh
# (f) the runner and its bit on the trunk, from a checkout at its tip
git add --chmod=+x scripts/verify.sh
./scripts/register-commit.sh --role Dev --message "restore the gate runner" scripts/verify.sh
git pull --ff-only
git checkout HEAD -- scripts/verify.sh
```

- **(e)** A file that is there and untracked: (b), then commit it. No file: write one on the branch (the kit ships it as a frame with an
  empty gate table) and declare your gates, or, in a repository that holds no card yet, generate it with `./scripts/kit-init.sh --prefix <P> --trunk
  <trunk> --gate-command '<your test command>'`, the operator's act.
- **The commit.** Where `CODE_GLOBS` is declared and does not name `scripts/verify.sh`, the pre-commit hook refuses the runner committed
  alone on a branch: stage it by name with the branch's next code change. With no code left to change, committing it alone under
  `MSG_OK=1` is the operator's act (file it through `./scripts/ask.sh` and carry on). Where it does name the file, `register-commit.sh`
  refuses (f), and a commit made on `<trunk>` and pushed is the operator's act too. A script a gate row newly names lands in the same call or commit, made executable first (`chmod +x`).
- **`core.fileMode=false`.** Git does not see the bit on the file, so (a) may leave it off: `chmod +x scripts/verify.sh`, the operator's act.
- **A runner that moves** leaves an executable `scripts/verify.sh` that runs the new one, because the landing, the mover and
  `release.sh` run that path: `exec "$(dirname "$0")/../<path of the new runner>" "$@"`.
