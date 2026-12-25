<!-- KIT-CLASS: KIT — the PRD reading, read on demand. See process/EXTRACTION.md. -->
# The PRD reading

A fresh reader lists what the product does that no requirement says, which a rebuild would lose, and what it does against one. A report, never a gate.

| Reading | When | Scope |
|---|---|---|
| **What changed** | Before a PRD is set `completed`, without asking | The product's difference from the start commit to the trunk |
| **The whole product** | Offered to the owner: as a baseline, before a release or a rebuild | All of it |

Both search every PRD and ruling and read whole only the PRDs the code was written for: the cost follows the change more than the project.

**The start commit** is the one the newest `dev/*-prd-reading-*.md` says it read. With none, take the commit that added the PRD (`git log --diff-filter=A --format=%H -- requirements/<PRD file>`); if the product is older, tell the owner that part is unread and offer the whole reading. No product file changed: nothing to read.

**The PRDs to read whole** are those finishing and the `prd:` of every card that landed since; for the whole product, every one. PRDs that finish together take one reading; one made `approved` again takes another.

## 1. Read

The reader built and reviewed none of it and is told of no suspicion. The session that would set `completed` starts it (in an orchestrated run the Orchestrator, once, at the end, then a PM-hat leg for § 2) or, able to start none, reads by the brief itself and says so in the report.

If one reader cannot hold the scope, divide it by PRD, the code no PRD asked for being one part more: each reader reads its own PRDs whole, and searches all the requirements for what its code does and all the code for what its PRDs rule, so a crossing is met from both sides.

Fill the two blanks and hand it over as it stands:

> You are a reader. Change nothing in this repository. Run the program only in a copy outside it, never against a live system; delete the copy after.
>
> Requirements: every PRD, `requirements/DECISIONS.md`, and what else `requirements/CORPUS.md` admits; an example or expected output says what it shows and no more. Product: its code, data files and help texts. What only the code, a comment, a test or a help text says is not said, even where `CORPUS.md` admits the file.
>
> Scope: `<the whole product | the code written for <PRDs>, and wherever other code touches what they rule | what "git diff <start commit> <trunk commit>" changed in the product; read as much of the rest as you need to understand it, and list only behaviour the change made or altered>`.
>
> Read whole `<the PRDs the scope was written for>`, each ruling they cite and each marked `[cross-cutting]`. Search all the rest. Print every title (`grep -hE '^(# |###+ )' requirements/*.md`); search for rules on everything ("every", "no", "any" command, list or file); then, for each behaviour in the scope, for the commands, files, fields and functions it touches, the everyday words a requirement would use for the same, and each shared check or format it calls, or that code like it calls and it does not. Where your tool cuts an answer short, take it in parts. Open the whole story or ruling at each title or hit that could bear on it.
>
> List each thing in the scope that a user or a calling program could notice, and that a rebuild from the requirements alone could do differently because none says it: an output and its exact shape where someone depends on it, a limit, a default, an order, rounding, dates, what counts as the same, what is refused and when, what empty or bad input does, data held only in the code.
>
> Then list each requirement or ruling, in any PRD, the scope breaks, leaves out or meets differently.
>
> Class each line of the first list: GAP (a rebuild could be wrong in a way someone would mind), FREE (nobody would mind) or UNSURE (say who could tell). Every line of the second is UNMET; where two requirements disagree, quote both. FREE lines take one sentence each, those of a kind together. For each other line give:
>
> 1. what the product does: `path:line`, and an input that shows it, run where cheap and allowed;
> 2. the search you made, and the nearest sentence it found;
> 3. the one sentence that would close it, and its PRD.
>
> Open no card, plan, unadmitted question file, log or other git history until both lists are fixed, even where a requirement cites one. Then add from cards and history how each line not FREE got in, removing none.
>
> Leave out a point a ruling calls free. Do not pad: "none" is a good result. Answer with the count of each class, the lines, and what of the scope you did not read.

## 2. Settle

1. Open the code at each line but the FREE; strike what does not hold or is unbuilt.
2. Land the report as `dev/<YYYY-MM-DD>-prd-reading-<slug>.md`, with its row in [`dev/README.md`](../../../dev/README.md). First line: `Read: <trunk commit>, <the whole product | since <start commit>>`. An empty result lands too: the next reading starts there.
3. File a bug card for each UNMET line ([qa.md](../qa.md) § Bug filing format), without asking; where the requirement looks wrong, or two disagree, ask it below instead.
4. Ask the owner one question: a line with a proposed answer for each GAP and UNSURE, and one for all the FREE. Dispatched, or with nobody watching, it is one `./scripts/ask.sh --role PM`, a `--point` per line, each with its `--default`; nothing enters the requirements before its answer. An empty result is one sentence.
5. Set the PRD `completed`, without waiting for the answers.
6. Write each answer where it belongs, and its id beside its line. One given through `ask.sh` is always a `D-NN`, its Provenance citing `<path>#P<n>` too:

| Answer | Where |
|---|---|
| A rebuild must do the same | A `D-NN`: Ruling the sentence, Provenance the report and `no work item`; the PRD's § Decision Log cites it. No card. |
| Free: a rebuild may differ | One `D-NN` for all such lines of a PRD, cited the same way. |
| The product should do something else | A change ticket ([pm.md](../pm.md) § Workflow) and a new story. |
| The requirement was wrong | A ruling, and the PRD is stamped ([pm.md](../pm.md) § Rulings). |

## What it cannot see

Another reader finds other lines: an empty list proves nothing. A requirement sharing no word with the code it rules is missed unless its PRD was read whole. What a rebuild gets wrong, only a rebuild shows (`process/doctrine/calibration.md` § A.1, `rituals` pack).
