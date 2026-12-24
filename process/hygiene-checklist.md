<!-- KIT-CLASS: KIT — the hygiene pass, the pre-cut sweep and the shapes no reader is asked to look for. Travels unedited. See process/EXTRACTION.md. -->
# The hygiene checklist — two readings of your documents, and the shapes a tool can look for

| Section | When | Binding? |
|---|---|---|
| [The hygiene pass](#the-hygiene-pass--four-readers-walk-your-documents) | when you ask for it, and once before a release | advisory: nothing waits for it |
| [The pre-cut sweep](#before-a-cut--the-pre-cut-sweep-mandatory-when-the-slate-came-from-a-round) | before a cut whose slate came from a round | **required** |
| [Shapes and instruments](#shapes-and-instruments) | when you suspect one of them | advisory |

## The hygiene pass — four readers walk your documents

Documents drift apart while every check stays green. This pass finds where they now mislead someone.
Run it by hand, and once before a release while there is still time to fix what it finds. To start it, tell your agent:

> Put on the PM hat, run the hygiene pass in `process/hygiene-checklist.md`, and show me its report.

**1. Four readers, one walk each.** Use a separate agent for each where your agent can start them; else one
after the other in fresh sessions, keeping each answer outside the repository. No reader is told of an earlier
finding or of a suspicion. Give each one walk and the reader's rules.

| Walk | You are |
|---|---|
| Newcomer | a person who has never seen this project, then the agent that sets it up on a new machine and starts work: `README.md`, `AGENTS.md`, `PROJECT.md`, and the setup and run commands they send you to |
| Dev and QA | a Dev, then a QA, on an ordinary working day: `.claude/roles/dev.md` and `qa.md` with what they send you to, `PROJECT.md`'s gates and a card's PRD included, from the session's start through a card to its landing, a bounced card, a bug card, a stacked branch, the session's close |
| PM and Orchestrator | a PM, then an Orchestrator running a batch of cards with nobody watching: `.claude/roles/pm.md` and `orchestrator.md` with what they send you to (skills, templates, doctrine), and `requirements/`: its PRDs, `CORPUS.md`, `DECISIONS.md` |
| Caretaker | the person who looks after this project: archiving, upgrading the kit, turning a module or a pack on and off, setting the models, cutting a release. Start from `PROJECT.md`, `process/LOCAL-PROCEDURES.md`, `process/MANUAL.md`, `MODULES.md` and `UPGRADE-SEAT.md` |

The reader's rules, to hand over as they stand:

> Follow every step in order, opening only what a page tells you to open, and ask at each: could I do this as told, and does the script it names say the same?
>
> Report faults of what a reader is told: two passages that disagree; a passage that is no longer true of the scripts or of the rest; a link, file, section, command or flag that does not exist; a step in the wrong order; one fact told twice in different words so that a reader must guess. Documents, templates, role texts, script headers, comments and printed messages all count. How a script behaves does not, only what is said about it. Style does not count. Release notes, landed cards and dated entries record the past: use them, but never report them.
>
> Check each one before you report it: open both passages, or the script. A fault you did not check is not reported. Edit nothing, write no files, start no agents. Stop when you have used about 60 commands.
>
> Answer with one line per fault, the surest first, at most 40: `<path>:<first line>-<last line> | <the other passage or script line, or -> | <what is wrong, in one sentence>`. Then a last line: `not covered: <what of your walk you did not get to>`.

**2. Someone who was not a reader judges every claim before anyone edits.** They open both places, look first for the sentence
that makes the claim false, and call it one of three:

- **It misleads:** someone acting on the text goes wrong, is stopped or must guess. Fix it: in place where it is a pure
  correction, the rest on one card for the batch.
- **Right but harmless:** nobody would act wrongly. Fix it only where the cure adds no words.
- **Wrong:** drop it.

**The subject is your own text.** A fault in a file that is the kit's ([`README.md`](README.md) § Whose file is it?) is not
edited here: an edited copy is one you merge by hand at every upgrade. Write it in `process/KIT-FEEDBACK.md`
([`MANUAL.md`](MANUAL.md) § Kit feedback).

**3. The report** goes in the session's `progress.md` entry: how many claims were made, fixed and left, and what was NOT
read. **It never says that the documents are clean or consistent.** A second pass finds more; and wrong words in printed
messages, or text that turns false only in use, come out by using the project, not by reading it.

It is a report, never a gate: no script reads it and no release waits for it. Nor does it replace the look before a card is filed
and after a ruling ([`pm.md`](../.claude/roles/pm.md) § Workflow and § Rulings), which finds what one change makes untrue
while it is cheap to mend.

*Why walks and not a list of suspects:* a list finds last time's problems again, while the next fault grows where nobody
thought to look. A walk names no suspect.

## Before a cut — the pre-cut sweep (MANDATORY when the slate came from a round)

A required step of the release ritual ([`contracts/release-ritual.md`](contracts/release-ritual.md) § 2), and
not the hygiene pass above, which never stands in for it.

**Owner: the PM. When: after the last landing, before the version is written.** The rule is
[`doctrine/fix-execution.md`](doctrine/fix-execution.md) § A.4b: one fresh-context checker per
consumer-facing surface, reading it as a consumer who has never seen the repository and running
whatever can be run, and **another round after every fix round, until a round finds nothing**; a
surface whose files did not change keeps its verdict on that section's terms. **Your surface list
lives in the project doc** (`PROJECT.md` § The pre-cut sweep's surface list): while it is blank the
sweep has no leg count and cannot be dispatched.

**This is a checklist item and not a gate, deliberately:** a gate could only check an **artifact** the
sweep produces, and one that is trivially satisfiable makes the gate certify itself
(`doctrine/instruments.md`). Once the surface list is machine-readable a gate is the better answer.
**If you skip this twice, build the gate.**

## Shapes and instruments

What the walks are not asked to look for. The instruments under [`../scripts/hygiene/`](../scripts/hygiene/) are Python 3,
standard library only: run by hand, never a gate, and every line they print is a suspicion to check. A project that forbids
Python deletes the directory and loses only the measurements.

| Shape | What it looks like in the tree | Found by |
|---|---|---|
| Duplicated text | the same passage in two files | `duplication_scan.py` |
| Orphans | a file nothing links to, though it is live | `reachability_walk.py` |
| Cold evidence | raw output committed once and never read again | `cold_signal.py` |
| Stale claims | "not yet measured", or a conclusion a later change overturned | `staleness_greps.py` |
| Spent-plan decay | a closed plan whose banner still says it is live ([`doctrine/staleness.md`](doctrine/staleness.md) § B) | by hand |
| Banner over-claiming | a stamp that says a question is settled when work on it only stopped ([`doctrine/supersession.md`](doctrine/supersession.md) § A.1) | by hand |
| Giant files | a document too large to consult, with no index ([`doctrine/lookup-tables.md`](doctrine/lookup-tables.md)) | `wc -c` |
| A blind instrument | it reports OK because it cannot see: plant one fault of its shape, watch it found, take it out ([`doctrine/instruments.md`](doctrine/instruments.md)) | by hand |
