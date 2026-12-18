<!-- KIT-CLASS: KIT — contract sheet: id minting. See process/EXTRACTION.md. -->
# CONTRACT — id minting

## 1. PURPOSE

To guarantee that an identifier this process issues means **one thing forever**, so that every
reference to it — in a commit, a note, a decision record, another item — resolves to exactly one
thing.

**Two identifier spaces, not one.** A **work item's** id is the obvious case and the one with a
tool. A **register entry's** id — a decision record, a requirements register, anything whose
entries carry handles that later text resolves through — is the second, and it is hand-minted, so
the invariants below reach it while the tooling does not.

## 2. HARD INVARIANTS

- **An identifier is permanent and is never reused.** Not after the item is finished, not after
  it is cancelled, not after it is deleted.
  *Why:* every reference ever written to that identifier would silently change meaning, including
  references in history that nobody can edit.
- **Identifiers are monotonic within a prefix.** The next one is greater than every one issued so
  far; numbering never restarts.
  *Why:* monotonicity is what lets a reader order two references without a database.
- **"Every one issued so far" is read ORDER-INDEPENDENTLY, never by position.** The maximum is a
  numeric maximum over all identifiers in the space, not the last one in file order and not the
  last one a byte comparison sorts to.
  *Why:* measured, twice, in one landing set. A register grouped by section holds a later id
  *above* an earlier one, so the last heading in file order is not the maximum — read as one, it
  proposes an id that already exists. And a numeric sort that is silently not numeric (a
  non-portable extraction, a string compare) is correct on two-digit ids and wrong the first time
  the space holds both a one-digit and a two-digit id — which is the harder failure, because it
  passes every test written against the ids that already exist. **Where a tool can report the
  maximum, it reports it, so no reader has to derive it**: a recipe copied into a file header is a
  derivation waiting to be got wrong.
- **The search for "used" spans the LIVE board AND the ARCHIVE.** Retired items keep their
  numbers, so an identifier that no longer appears on the board is still taken.
  *Why:* a minting rule that only reads the live board reissues the number of the first item that
  ever completed — the collision arrives late and is nearly invisible.
  **Both are the trunk's as well as this checkout's.** *Why:* a branch cut before a mint on the
  trunk cannot see it, and reissues that number.
- **Minting is a SUGGESTION; assignment is the caller's, and is validated.** The tool proposes
  the next free identifier; the creating step takes the identifier as an input and re-checks it.
  *Why:* the caller has context the tool does not (a reserved range, a batch being minted), and a
  tool that silently assigns while the caller also assigns produces two items with one number.
- **The prefix is configuration, not content.** The identifier's shape is prefix plus number, and
  the prefix comes from one declared setting.
  *Why:* an adopter who cannot change the prefix inherits somebody else's project name in every
  identifier forever.
- **The number starts at three digits and widens; `NNN` means "the number", not three digits.** It
  starts at three digits (zero-padded to three), is never padded further and never renumbered, and
  gets a digit when its space outgrows the width (999, then 1000). `NNN` in prose, usage text and
  templates names the number. A register already at two digits continues at two until its space
  outgrows it (99, then 100): it never pads a new id wider than the ids it already holds, and three
  digits is for a new register. A comparison is numeric, so `ABC-1`, `ABC-001` and `ABC-0001` are
  one number (as `config.sh` already says).
  *Why:* a width assumed in a regex or a sort is correct on every id that exists the day it is
  written and wrong on the first id past it.
- **Minting reads; it never writes.** Asking for the next identifier changes nothing, so asking
  twice is safe and asking is never a commitment.
  *Why:* a reserving mint leaks numbers on every abandoned session, and gaps then look like lost
  work.
- **Concurrent minting is the caller's hazard, and the caller is told.** Two lanes that both read
  "the next free number" get the same answer. Where concurrency is possible, the second landing
  re-reads at landing time, or cites the work-item id alongside the number in the same commit so a
  same-day collision stays disambiguable.
  *Why:* measured — two same-day landings in one project both minted the same register id, each
  correctly reading the file as it stood.
  **CITE THE WORK-ITEM ID ALONGSIDE THE NUMBER AS A STANDING MINT-TIME FORM, not as a remedy the
  second filer reaches for once they know they collided.** A number carrying its work-item id is
  *survivable at read time* — two entries numbered alike are still told apart by anyone reading
  them — where a bare number needs a renumber, and a renumber needs someone to notice first.
  The cost is a few characters at mint; the cost of the alternative is a rewrite plus every
  reference already written to the losing number.
- **A CONCURRENCY HAZARD IS NEVER A REASON NOT TO FILE.** Not "wait until the other lane lands",
  not "hold it until you can confirm the number", not "let one of us do the minting". File it,
  with the disambiguating form above.
  *Why this has to be said outright:* the invariant above tells the caller they own the hazard, and
  a careful caller reads that as **an argument for filing less** — which is the one outcome the
  contract must not produce. **An unfiled finding costs the whole finding; a collided number costs
  a disambiguation.** Those are not comparable, and leaving the second filer to carry the entire
  cost of the collision is what makes them feel comparable.
  *(The caller-supplies-and-validates invariant in [`issue-creation.md`](issue-creation.md) is the
  other half of this: the creator refuses an identifier that is already live, so a collision that
  reaches the tool is caught rather than absorbed. Between the two, the filer's job is to file and
  to carry the work-item id — not to arbitrate the number.)*

### Spaces and streams — two different questions, and the one carve-out

**This section exists because a creation tool cites it, and because two words in this sheet were
being read as one.** They are separate axes and a sentence has to say which it means.

- A **space** is *what the identifier names*: § 1's work-item ids and register-entry ids. Different
  spaces, same invariants — that is what § 1 widened.
- A **stream** is *who puts the number there*: the caller supplies it, or the creating tool derives
  it. This is a question about authorship at creation time, and § 1 does not answer it.

**The rule, and its one exception.** Work-item creation is bound by
[issue-creation.md](issue-creation.md): the identifier is **supplied by the caller** and validated
before anything is written; creation never mints its own. **The specification creator is the
declared exception** — it derives the next number itself, read-only, and every invariant in § 2
still binds it: permanent, never reused, monotonic within its prefix, maximum read
order-independently.

*Why the exception is safe where the general rule is not, and this is the part that travels:* work
items are created by several roles in parallel lanes, so a tool that mints at creation time hands
two lanes the same number — the concurrency hazard § 2 names.
Specifications are few and authored by one role, so nobody else's landing falls between the read and
the write. **The carve-out is about who else is minting at that moment — not about specifications
being special.** If a project puts a second author on that stream, the exception stops being safe
with it, and this paragraph is what they should find.

## 3. REFUSAL CONDITIONS

- No identifier has ever been issued and none can be inferred ⇒ refuse with a suggested starting
  point, rather than inventing one. Choosing where a project's numbering starts is a decision.
- The caller supplies an identifier that is already live ⇒ **hard refusal**; a collision on the
  board is unrecoverable by reading.
- The caller supplies an identifier that appears only in the archive ⇒ **warn loudly and
  continue** only if the process says so; the identifier is taken, and the operator must know.
- The supplied identifier does not match the declared shape ⇒ refuse, showing the shape.

## 4. WHAT GREEN MEANS

1. The proposal is **one identifier**, printed, in the declared shape.
2. It is **strictly greater** than every identifier found in the live set *and* the retired set —
   both were searched, and a reader can repeat the search.
3. Nothing was written: running it twice yields the same answer.

## 5. MINIMAL INTERFACE

**This interface is the WORK-ITEM minter's.** Register ids have **no minting tool by design** —
the author re-reads the space at write time, and the fence is the drift report's identifier-integrity
check (`drift-report.md` invariant 4), which reports the space's true maximum and any duplicate.
Saying so here stops the next reader concluding a register minter is missing.

**In:** the configured prefix; the live set of items; the retired index.
**Out:** one proposed identifier, or a refusal that names the starting decision the operator must
make. Validation is a separate call: identifier in, accept / hard refusal / loud warning out.
**Not in:** creating anything. Minting and creating are deliberately two steps.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/next-id.sh` — KIT-CLASS: KIT. The read-only proposal, over both the live board and
  the retired index, in this checkout and on `<remote>/<trunk>` as last fetched.
- `scripts/config.sh` — KIT-CLASS: MIXED. The project's prefix values, which every creating step reads;
  the shared validation is `scripts/lib/config-lib.sh`'s. Contracted in [config-seam.md](config-seam.md).
- The creating steps that consume a validated identifier are contracted in
  [issue-creation.md](issue-creation.md).
