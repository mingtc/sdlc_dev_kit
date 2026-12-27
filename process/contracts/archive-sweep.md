<!-- KIT-CLASS: KIT — contract sheet: the archive sweep. See process/EXTRACTION.md. -->
# CONTRACT — the archive sweep

## 1. PURPOSE

To keep the working board **readable** as the project ages, by retiring completed work into an
indexed store — **without ever losing the record it is retiring**.

Two tools carry it: the **board sweep** retires work items, the **rotation** retires the running log's older entries. A bullet that names
neither binds both.

## 2. HARD INVARIANTS

- **The sweep PRESERVES; it never summarises away.** The retired item is moved whole, with its
  full activity log intact, into the retired store.
  *Why:* the log is the card's history and part of the evidence the process produced; an archive
  that keeps a one-line summary has destroyed the thing worth keeping.
- **A CALENDAR DAY is the operator's LOCAL day. An INSTANT is UTC, and says so with a `Z`.**
  These are two different things and the board writes both. A day stamped into a durable record —
  a retirement day, a creation day, an activity line, a rotation day — is the day the operator
  performing the act would name if you asked them, which is their local one. A timestamp that has
  to be *ordered* or *compared across machines* — a tag-name discriminator, a provenance field —
  is UTC and carries an explicit `Z` so a reader can see which clock produced it.
  *Why:* the two rules look interchangeable and are not, and the cost of mixing them is invisible.
  The day rule is not a preference for local time; it is the requirement that **every day in one
  generated record comes from one clock**. A row whose span columns are grepped out of locally
  stamped content and whose rotation column is `date -u` is eight hours self-inconsistent for a
  third of every day, and nothing about it looks wrong. The instant rule is not a preference for
  UTC either; it is the requirement that a value used for *ordering* be monotonic, which a local
  clock crossing a DST boundary is not. **The reader's test is not "which clock" but "what is this
  value for":** if a human will read it as a date, it is their date; if a machine will sort or
  match on it, it is UTC.
  *And a corollary that matters more than it looks:* **a stamp already written is never
  reinterpreted or corrected against a later rule.** History keeps the clock it was born with, the
  same way it keeps the identifiers it was born with (`config-seam.md` § 2). Correcting old stamps
  by pattern-match to match a new rule reintroduces the same drift in the opposite direction.
- **Retirement is by state, never by age.** Only items in the terminal reviewed state are
  eligible, whatever their date.
  *Why:* an age rule eventually retires something that is still open, and the board silently
  loses work.
- **Every retired item gains an INDEX entry, and the index is append-only at a fixed insertion
  point.** One entry per item, carrying at least its identifier, its title and its retirement
  date. A work item's is one line, `- <ID> [<type>] <title>`, then ` (PR <n>)` and ` — references <PRD> <stories>` where the card has them,
  then ` — retired <YYYY-MM-DD>`; the id stays the first token, because the id minter reads it there.
  *Why:* an archive without an index is a folder, and a folder is where records go to become
  unfindable.
- **The threshold triggers, it does not decide** — **and the trigger and the knife must be
  COMMENSURABLE.** Crossing the depth threshold is a signal that a sweep is due; the sweep itself is
  an explicit act. **And the selector the act is performed with must be able to cut at the
  granularity the trigger measures in.** A signal nobody can act on is not a trigger.
  *Why:* the first half is because a sweep that fires on its own moves records while nobody is
  watching, and the first time it is wrong nobody sees it. **The second half is because a trigger
  measured in one unit and a knife that cuts in another produce a due sweep with no expressible
  cut.** Measured: a running log whose threshold is counted in **bytes**, and a rotation whose only
  selector was a **date**. Bytes cross the threshold two or three times in a working day; a date can
  only cut on a day boundary — so the second rotation of the day had everything-before-today already
  gone, matched nothing, and said so. **The tool's success is what made it inert.** The cure is a
  selector in the trigger's own terms — for an entry log, "keep the newest N entries" — not a bigger
  threshold and not a warning.
- **Preview by default; change only when explicitly asked.** The default run states exactly what
  it would move and what it would write, and changes nothing, once its own preconditions hold (the
  commit role below is checked only on `--apply`: a preview commits nothing, so a role the project does
  not declare does not refuse it).
  *Why:* the operation is bulk and irreversible-by-hand; a wrong sweep costs more than every
  preview it ever printed.
- **The board sweep is one transaction and is published as one commit.** Items, index and any dependent
  trees move together or not at all.
  *Why:* a half-swept board has items whose index entry exists and whose record does not.
- **The rotation puts three files in place (chunk, log, index, in that order) and leaves the commit to the person:** it stages, commits and pushes nothing.
  Each is written beside its target first, so a run cut off between the three loses no log text, and the next run, preview
  included, refuses by name with the act that repairs it (§ 3).
  *Why:* a rotation rewrites a file a person reads; the review comes before the commit.
- **Dependent trees follow their parent, and only once the parent is retired.** A decomposition's
  children retire with the parent, never ahead of it.
  *Why:* children retired early become unreachable from a parent that is still open.
- **The same discipline governs the running log.** The narrative log is rotated into a dated
  store on the same preserve-and-index rules, never truncated in place. **Explicitly, because "the
  same rules" was read as covering only the preserve half: every rotated chunk gains its own INDEX
  ROW**, carrying at minimum the chunk's identifier, **the span of dates it covers**, and the
  rotation date. The span is the load-bearing field — it is what lets a reader choose a chunk without
  opening any of them.
  *Why:* truncating a log in place is the one archive operation with no recovery — and **a rotation
  that preserves without indexing has not solved the problem, it has exported it.** Measured: a
  rotation whose chunks were "discoverable by listing the directory", which is filenames with no
  spans, so finding a date meant opening chunks until one matched. That is the folder this sheet's
  index invariant exists to prevent, reached by the other half of the same operation.
  [`../doctrine/lookup-tables.md`](../doctrine/lookup-tables.md) § A.6 states the general form, and
  adds the consequence: **a chunk that itself crosses the index trigger owes its own index**, and the
  parent row becomes a pointer to it.
- **A rotation breaks every line-anchored citation into the rotated span, at once.** That is a
  property of the operation, not a bug in it — so the citations into a rotatable document are
  addressed by a stable identifier before the rotation, never by line number
  ([`../doctrine/lookup-tables.md`](../doctrine/lookup-tables.md) § A.4, § A.6).
  *Why:* the breakage is silent and simultaneous; nothing fails, every pointer simply now means
  something else.

## 3. REFUSAL CONDITIONS

- The retired store or the index is missing ⇒ refuse; do not create an index on the fly, because
  a new empty index reads as *"nothing was ever archived"*.
  **Narrowed, and the reason above is exactly what narrows it:** an empty index is a *false* claim
  only when the store already holds retired material. Where the index is missing and **nothing has
  been retired yet**, an empty index is TRUE, and refusing teaches a first-time adopter that the
  tool is broken. So: **index missing and the store already holds retired material ⇒ refuse, listing
  what it holds as the proof** — that listing is what makes the refusal checkable rather than
  asserted, and a backfill recipe is owed with it. **Index missing and the store empty ⇒ the tool may
  create it, carrying a note saying the emptiness was true when written** (the rotation does under `--apply`, even when it then rotates nothing). The reference board
  sweep (`archive.sh`) chooses to refuse here and names the file to create by hand; only the
  progress-log rotation (`archive-progress.sh`) creates the index.
  *The conclusion moved; the reason did not. Both halves are still "never write a claim the tree
  contradicts".*
- The index has no recognisable insertion point ⇒ refuse, saying exactly what heading is expected.
  Appending at a guess corrupts the one document that must stay ordered. The rotation's index needs its table header, and a separator line
  under it (`rotation-index-no-insertion-point`, `rotation-index-malformed`); the tool repairs neither.
- The retired store already holds a name about to be moved there: a card (`archive-name-taken`), its slices' tree
  (`archive-subtask-tree-exists`), or the chunk the rotation was asked to write (`chunk-exists`) ⇒ refuse before any write.
- A chunk the index does not name ⇒ the rotation refuses, whatever it was asked: the log still holds all of the chunk's entries, the whole
  text compared and not a heading alone (`rotation-chunk-orphan`: delete the chunk), or it does not, or the chunk's head is not as the rotation writes it
  (`rotation-chunk-unindexed`: the log was rewritten, or a copy was edited since; the refusal says what to compare and prints the act for each, the row to add among them).
- The rotation is given no cut (`no-cut`), two cuts (`two-cuts`), a date that is not in the calendar (`before-malformed`), or a chunk name
  that is a path (`milestone-not-a-name`) ⇒ refuse. One cut a run: a date, or how many of the newest entries to keep.
- A dependent tree due to retire with its parent holds a child that is neither in the terminal
  reviewed state nor declined with its reason ⇒ refuse, naming each such child. Retiring it would file unreviewed work as
  completed, and nothing after the sweep reads the difference.
- Nothing is eligible ⇒ say so plainly and exit successfully. Nothing to do is not an error.
  **But "nothing matched THE SELECTOR I WAS GIVEN" is a different fact from "nothing is due", and
  reporting the first as the second is a false all-clear.** So when nothing is eligible **while the
  trigger is still crossed**, the tool says that — naming the measurement and the threshold it is
  against — and does **not** exit as success: the rotation ends 3 (`rotation-due-nothing-matched`). Where it cannot read the threshold it says that
  nothing-is-due is UNVERIFIED, and ends 0.
  *Why:* a clean exit saying *nothing to archive* reads as *the artefact is fine*, and the operator
  stops looking. Two instruments then disagree — the board reports a rotation due, the rotation tool
  reports nothing to do — **and the one that reports success is the one whose job was to act.** This
  is the read-time half of [`../doctrine/instruments.md`](../doctrine/instruments.md) § A.9: the tool
  answered its own question correctly, and the reader heard an answer to a different one.
- The sweep commits as one seat (`ARCHIVE_ROLE`, default `Orchestrator`) and the declared role set
  does not hold that tag ⇒ refuse **before anything moves**, naming `ARCHIVE_ROLE` as the knob to set.
  The set is the one the trunk's copy of the hook reads, so a tag declared only in the operator's
  unpushed checkout is refused too, with landing the declaration on the trunk as the next act ([`board-mover.md`](board-mover.md) § 3).
  *Why:* a tag the commit hook rejects would leave the moved files uncommitted.
- A card to be retired is refused by an add-on's move check for `done/` ⇒ refuse **before anything moves**
  ([`board-mover.md`](board-mover.md) § 3 states those checks once).
- The publication of the board sweep fails ⇒ end 1, report that the sweep is committed locally and did **not**
  reach the trunk, and name the recovery. This one comes after the write; so does the rotation's `archive-rename-failed`, which says
  that the files renamed before it are done.

## 4. WHAT GREEN MEANS

1. **N items moved**, and N is printed — the same N in the preview and in the applied run.
2. The board sweep: **N index entries written**, at the declared insertion point. The rotation: one row for the chunk, whose N counts
   the chunk's entries, and each `### <date>` under a dated `##` as one more.
3. Every moved item is **byte-identical** to what it was before the move. A chunk adds a header of its own above its entries, and
   undated text above the log's first entry stays in the log.
4. The board sweep is **one published commit**, whose identifier is printed.

## 5. MINIMAL INTERFACE

**In:** the board; the retired store; the index; an explicit apply request.
**Out:** the eligible set, the planned index entries, the moved count, the published commit
identifier — and in preview mode, all of that with nothing changed.
**Exit status:** 0 done, or nothing due; 1 a refusal, or a surplus word; 2 a usage error: an unknown option, an option with no value, `--apply` with
`--dry-run`, the sweep's `--discard-dirty` without `--apply`, the rotation with no chunk name; 3 the rotation's cut matched nothing while one is due.
**What an entry of the log is:** a `### <date>` heading with its section; a `## <date>` heading with everything up to the next `## `, dated `### ` headings
under it included; or a line opening with a date, bulleted or not, outside both. Under a `### <date>` entry, a line
with a later date ends that section and is an entry. The log ends at the next `## ` heading with no date.
**Not in:** any judgement about the work itself.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/archive.sh` — KIT-CLASS: KIT. The board sweep and the index write.
  It indexes only what it moves: for a card moved to `done/` by hand, `move-issue.sh` prints the entry and the command that lands it.
- `scripts/archive-progress.sh` — KIT-CLASS: KIT. The running log's rotation into its dated
  store, on the same preserve-and-index rules.
- The depth threshold that signals a due sweep is reported by `scripts/check-board.sh`, contracted
  in [drift-report.md](drift-report.md); its value is `QA_COMPLETE_THRESHOLD` in `scripts/config.sh` —
  a seam, not a contract term.
- **This sweep is NOT the retirement mechanism** of
  [`../doctrine/retention.md`](../doctrine/retention.md): it moves a record into a directory that
  still exists, over the corpus of closed work items, and removes no bytes. The two are separate on
  purpose, and neither one's rules reach the other.
