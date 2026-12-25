<!-- KIT-CLASS: KIT — the PRD reading, read on demand: what the product does that no requirement says, and who settles each line. See process/EXTRACTION.md. -->
# The PRD reading

It asks what the product does that no requirement says, since a rebuild from the requirements would lose it. It is a report, never a gate: no script reads it and nothing waits for it.

**When.** The PM offers it to the owner when a PRD's last card has landed, before a release, and before a rebuild. "No" is a good answer. With nobody watching, the offer is a line in the run report.

## 1. Read

One fresh reader per PRD, or one for all of them on a small product: an agent or a session that built and reviewed none of it, told of no suspicion. Fill the brief's two blanks, the second with the files the PRD's cards changed and what those call, and hand it over as it stands:

> You are a reader. Change nothing and commit nothing in this repository. Run the program only in a copy outside it, never against a live system, and delete the copy when you are done.
>
> Requirements: `<the PRD, or all of them>`, `requirements/DECISIONS.md`, and the other documents `requirements/CORPUS.md` admits; an example or expected output it admits says what it shows and no more. Product: `<its code, data files and help texts>`. What only the code, a comment, a test or a help text says is not said, even where `CORPUS.md` admits the file.
>
> Someone will throw the product away and build it again from the requirements alone. List each thing a user, or a program that calls this one, could notice and the rebuild could do differently because no requirement says it: an output and its exact shape where someone depends on it, a limit, a default, an order, rounding, dates, what counts as the same, what is refused and when, what empty or bad input does, data held only in the code. Then, shortly, the reverse: each requirement the product does not meet, or meets differently, its words beside the `path:line`.
>
> Put each line of the list in a class: GAP (a rebuild could be wrong in a way someone would mind), FREE (it may differ and nobody would mind) or UNSURE (say who could tell). FREE lines take one sentence each, those of a kind together. For each GAP and UNSURE line give:
>
> 1. what the product does: `path:line`, and an input that shows it, run where that is cheap;
> 2. the search you made in the requirements, and the nearest sentence it found;
> 3. the one sentence that would close it, and its PRD.
>
> Open no card, plan, question file, log or git history until the list is fixed, even where a requirement cites one. Then look there once for each GAP and UNSURE line, and add how it got in; remove no line for what you find.
>
> A point a ruling calls free is said: leave it out. Do not pad: a short list is a good result, and so is "none". Answer with the count of each class, the lines, and what you did not read.

## 2. Settle

1. Open the code at each GAP, UNSURE and reverse line; strike what does not hold.
2. Land the report as `dev/<YYYY-MM-DD>-prd-reading-<slug>.md`, with its row in [`dev/README.md`](../../../dev/README.md): the rulings below cite it.
3. The PM proposes an answer for each GAP, UNSURE and FREE line that stands, and the owner rules on the list. With nobody watching, file it as one `./scripts/ask.sh --role PM` question, a `--point` per line (the FREE lines together), each with its `--default`; nothing enters the requirements before its answer.
4. Write each answer where it is looked up, and the report gets the id beside its line:

| Answer | Where |
|---|---|
| A rebuild must do the same | A `D-NN` whose Ruling is the sentence, Provenance the report and `no work item`; the PRD cites it in § Decision Log. No story is edited and no card is made. |
| Free: a rebuild may differ | One `D-NN` for all such lines of a PRD, the reader's FREE lines included, cited the same way: the next reader finds them ruled. |
| The product should do something else | A change ticket ([pm.md](../pm.md) § Workflow); a new story builds it. |
| A requirement is not met | A bug card ([qa.md](../qa.md) § Bug filing format). Where the product is right, a ruling instead, and the PRD is stamped ([pm.md](../pm.md) § Rulings). |

## What it cannot see

It finds what one reader noticed in what it read: another reader finds other lines, and an empty list proves nothing. The report names what was not read, and never calls the requirements complete. What a rebuild really gets wrong only a rebuild shows (`process/doctrine/calibration.md` § A.1, in the `rituals` pack).
