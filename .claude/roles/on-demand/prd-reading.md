<!-- KIT-CLASS: KIT — the PRD reading, read on demand: what the product does that no requirement says or that breaks one, and who settles each line. See process/EXTRACTION.md. -->
# The PRD reading

A fresh reader asks what the product does that no requirement says, since a rebuild from the requirements would lose it, and what it does against one. It is a report, never a gate: no script reads it.

| Reading | When | Scope |
|---|---|---|
| **What changed** | Part of finishing a PRD, done without asking, before it is set `completed` | The product's difference from the start commit to the trunk now, whichever card brought it |
| **The whole product** | Offered to the owner: once as a baseline, before a release, before a rebuild. "No" is a good answer | All of it |

Only the code is ever narrowed: both are read against every PRD and ruling.

**The start commit** is the one the newest `dev/*-prd-reading-*.md` says it read. With no such report, take the commit that added the PRD (`git log --diff-filter=A --format=%H -- requirements/<PRD file>`); if the product is older than that, tell the owner that the older part is unread and offer the whole reading. If no product file changed since the start, there is nothing to read.

**PRDs that finish together take one reading.** A change filed against a finished PRD makes it `approved` again, and it is read again when it is finished again. A card that finishes no PRD waits for the next one.

## 1. Read

The reader is an agent or a session that built and reviewed none of it, told of no suspicion. In an orchestrated run the Orchestrator dispatches it once, at the end, and hands its answer to a PM-hat leg for § 2; else the session that would set `completed` starts it. An agent that can start no other does the reading itself, by the brief, and the report says so. If the scope is too large for one reader, split it by area among several, each with every PRD's titles and criteria and the register to search; what a reader left unread of it goes to another.

Fill the blank and hand the brief over as it stands:

> You are a reader. Change nothing and commit nothing in this repository. Run the program only in a copy outside it, never against a live system, and delete the copy when you are done.
>
> Requirements: every PRD, `requirements/DECISIONS.md`, and the other documents `requirements/CORPUS.md` admits; an example or expected output it admits says what it shows and no more. Product: its code, data files and help texts. What only the code, a comment, a test or a help text says is not said, even where `CORPUS.md` admits the file.
>
> Scope: `<the whole product, or: what "git diff <start commit> <trunk commit>" changed in the product; read as much of the rest as you need to understand it, and list only behaviour the change made or altered>`.
>
> Someone will throw the product away and build it again from the requirements alone. List each thing in the scope that a user, or a program that calls this one, could notice and the rebuild could do differently because no requirement says it: an output and its exact shape where someone depends on it, a limit, a default, an order, rounding, dates, what counts as the same, what is refused and when, what empty or bad input does, data held only in the code.
>
> Then list each requirement or ruling the scope breaks, leaves out or meets differently, in any PRD and not only the one the code was written for.
>
> Put each line of the first list in a class: GAP (a rebuild could be wrong in a way someone would mind), FREE (it may differ and nobody would mind) or UNSURE (say who could tell). Every line of the second is UNMET; where two requirements disagree, quote both. FREE lines take one sentence each, those of a kind together. For each other line give:
>
> 1. what the product does: `path:line`, and an input that shows it, run where that is cheap and allowed;
> 2. the search you made in the requirements, and the nearest sentence it found;
> 3. the one sentence that would close it, and its PRD.
>
> Open no card, plan, question file, log or git history but that difference until both lists are fixed, even where a requirement cites one. Then look there once for each line but the FREE ones, and add how it got in; remove no line for what you find.
>
> A point a ruling calls free is said: leave it out. Do not pad: a short list is a good result, and so is "none". Answer with the count of each class, the lines, and what of the scope you did not read.

## 2. Settle

1. Open the code at each GAP, UNSURE and UNMET line; strike what does not hold, and what is still to be built.
2. Land the report as `dev/<YYYY-MM-DD>-prd-reading-<slug>.md`, with its row in [`dev/README.md`](../../../dev/README.md). Its first line is `Read: <trunk commit>, <the whole product | since <start commit>>`: the next reading starts there, so an empty result lands too.
3. File a bug card for each UNMET line ([qa.md](../qa.md) § Bug filing format), without asking. Where the requirement looks wrong, or two disagree, it is a line of the question instead.
4. Ask the owner one question: a line with a proposed answer for each GAP and UNSURE, and one line for all the FREE ones. From a dispatched leg, or with nobody watching, it is one `./scripts/ask.sh --role PM`, a `--point` per line, each with its `--default`; nothing enters the requirements before its answer. An empty result is one sentence to the owner.
5. Set the PRD `completed`. It does not wait for the answers.
6. Write each answer where it is looked up, and its id beside the line in the report:

| Answer | Where |
|---|---|
| A rebuild must do the same | A `D-NN` whose Ruling is the sentence, Provenance the report and `no work item`; the PRD cites it in § Decision Log. No story is edited and no card is made. |
| Free: a rebuild may differ | One `D-NN` for all such lines of a PRD, cited the same way: the next reader finds them ruled. |
| The product should do something else | A change ticket ([pm.md](../pm.md) § Workflow); a new story builds it. |
| The requirement was wrong | A ruling, and the PRD is stamped ([pm.md](../pm.md) § Rulings). |

## What it cannot see

It finds what one reader noticed in what it read: another reader finds other lines, and an empty list proves nothing. Never call the requirements complete on it. What a rebuild really gets wrong only a rebuild shows (`process/doctrine/calibration.md` § A.1, in the `rituals` pack).
