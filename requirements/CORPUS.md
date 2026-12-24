<!-- KIT-CLASS: KIT — the corpus manifest. Fill each blank when you reach what it describes; the format is law. -->
# CORPUS.md — what the requirements corpus IS

> **Pattern vs instance.** This file is **two things at once**, and a stranger cannot tell them
> apart unless you say which is which. The **pattern** — a north-star statement, a manifest that
> can be **enumerated** (a location may be one entry), a bucket classification covering **every**
> root document and top-level directory, a precedence clause, and one guard that reddens when a
> newcomer is unclassified — is **format law and travels**. The **instance** — every path, every
> bucket assignment, the north star's wording, the guard's filename — is **your project's content**
> and travels to nobody. Keep this note in your copy: it is what makes the file imitable.
> *(The same split is stated in [`process/EXTRACTION.md`](../process/EXTRACTION.md) § 1.2.)*

**This file starts on day one, nearly empty, and is filled as the project grows.** A corpus manifest written after the fact is written
from memory, which is the exact failure it exists to prevent.

## The north star

> **<one sentence: what this corpus is FOR>**

<!-- One example of the shape — not law for you:
     "the requirements corpus should be able to regenerate the product — not deterministically,
      but each artifact class narrows the variance."
     Whatever you write, everything below must be downstream of it. -->

## The manifest — what a reader is allowed to read

A manifest entry **may be a location**: *"everything under `<dir>/`"* is legal where the directory
is the unit. Enumerate only where the set is small and stable.

<!-- FOUR COLUMNS, and each earns its place: `Kind` is `file` or `location`; `Status` is `present`
     or `forward-referenced (<ISSUE-ID>)` — or, on day one, `forward-referenced (SEED step <N>)`
     (see below). `Kind` and `Status` each answer a question the guard asks, so dropping either
     would put the guard ahead of the shape it checks. -->

| Entry | Kind | Status | Why it is corpus |
|---|---|---|---|
| `<path or location>` | `<file\|location>` | `present` | <why this is an input to rebuilding the product> |
| `<path or location>` | `<file\|location>` | `forward-referenced (<PREFIX>-NNN)` | <why, and what will land it> |
| `DECISIONS.md` | `file` | `present` | <the standing rulings — the register that answers "what is true now"> |

<!-- KIT-MODULES:corpus-manifest — an add-on's own manifest rows go above this line, in a table of their own between its KIT-MODULE BEGIN and END marker lines; scripts/lib/marker-block.sh writes and removes them. Leave this line. -->

**Forward references are allowed and must be MARKED** — the marker is the literal
**`forward-referenced (<ISSUE-ID>)`** in the `Status` column, naming the work item that will land
the entry (e.g. `forward-referenced (XYZ-042)`). An unmarked entry pointing at nothing is
indistinguishable from rot, and the guard below is entitled to fail on it. When the entry lands,
flip `Status` to `present` **in the same change**.

**On day one, name the seed step instead of an id that does not exist yet:**
**`forward-referenced (SEED step <N>)`**, for a row that a later step of
[`process/SEED.md`](../process/SEED.md) lands, such as the first spec. Minting issues only to have
ids for these rows would invent work the seed already sequences. When the step lands the entry, flip
it to `present` in the same change. If a work item takes the entry over first, re-point the marker
at that item's id. **A `SEED step` marker does not outlive day one.** An issue id has state a reader
can check, and a step number does not. So any step marker still standing when day one closes is
re-pointed at an id, or its row is removed. **A guard that parses the marker must accept both
forms, and may reject the step form once day one is done.**

**A row that nothing on day one lands stays out until the item that lands it is minted** — the
`SEED step <N>` form's scope is exactly *"a row a later step lands"*; a row no step lands is not
yet a row. [`process/SEED.md`](../process/SEED.md) § Day one is done when says what closes day one.

**A `location` row buys cheapness at a price: nothing inside it is individually reachable.** That is
usually the right call for a directory that grows with every feature area — but if a reader needs to
find one member by name, the directory gets its own small index (`<dir>/README.md`) rather than a
second copy of the manifest here.

## The bucket classification — every root document, every top-level directory

Every newcomer gets exactly one bucket. **An unclassified newcomer is a hole in the manifest**, and
the only reliable way to notice is a guard that fails.

| Bucket | Meaning |
|---|---|
| `corpus` | An input to rebuilding the product. |
| `ledger` | History. Read to learn *how* it got here, never to learn *what is true now*. |
| `generated` | A projection of something else; never edited by hand. |
| `product` | The product's own source and toolchain files: what `CODE_GLOBS` and the project's build configuration name. It is the output of rebuilding, not an input to it. |
| `<your bucket>` | <meaning> |

| Path | Bucket |
|---|---|
| `requirements/` | `corpus` |
| `progress.md` | `ledger` |
| `ARCHIVE.md` | `ledger` |
| `progress/` | `<bucket — the live board is not history and not corpus; decide and say why>` |
| `dev/` | `ledger` |
| `docs/` | `<bucket — reference material this project did not write. A vendor's API guide may genuinely be an input to rebuilding and belong in `corpus`; a stakeholder artifact produced to leave the project is neither. Decide per what you actually keep there, and say why>` |
| `process/` | `<bucket>` |
| `README.md`, `PROJECT.md`, `AGENTS.md` | `<bucket>` each |
| `.claude/`, `scripts/`, `consumers/`, `modules/`, the pack directory (`process/MODULES.md` § Packs), `setup.sh`, `.env.example`, `.gitattributes`, `.gitignore`, `LICENSE`, `LICENSE-CONTENT`, `LICENSE-THIRD-PARTY` | `<bucket>` each |
| the product's source and toolchain files | `product` |
| `<your file or dir>` | `<bucket>` |

<!-- KIT-MODULES:corpus-buckets — an add-on's own path-to-bucket rows go above this line, in a table of their own between its KIT-MODULE BEGIN and END marker lines. Leave this line. -->

## Precedence — when two corpus members disagree

<!-- State it once, here. Without it, a contradiction is resolved by whoever noticed it last. -->

The register of standing rulings wins over prose; prose wins over an example; an example never
wins. This is the default: change it here, once, if the project decides otherwise.

## The guard

The kit ships a partial guard: `check-board.sh` arm `[p]` reads this file's Status column (the
`CORPUS_FILE` seam) and flags a dangling forward-reference id, a landed id not yet flipped to
present, and a SEED-step marker left after day one. It does not resolve manifest paths or classify
root documents.

`<your guard's path>` holds the rest true **in both directions**: (1) every manifest entry
resolves to a real path unless it is a marked forward reference; (2) every root document and
top-level directory is classified. **A guard in only one direction rots in the other.**

Until that guard exists, say so here in one line rather than leaving the heading to imply one does.

---

## What belongs in a corpus entry

Regenerating a module from its corpus alone and classifying every divergence is the test of a corpus. The format
rules, in the order they cost the most:

1. **A corpus gap is a MISSING SENTENCE with a HOME.** Record each gap as the exact sentence that
   was absent *and* the document that should have carried it. *"The corpus is thin here"* is not
   actionable; *"`load_rows(path, limit)`: the parameter names are part of the contract — belongs
   in `API.md` § Loading"* is.
2. **Three classes, not two.** A divergence is (a) **the product is wrong** — the corpus was right
   and nothing caught it; (b) **a corpus gap** — the product is defensible, the corpus never said;
   (c) **merely different** — genuinely undefined, and the corpus should say *that*. Collapsing (b)
   into (c) is how a corpus quietly stops being one.
3. **The things a regenerator gets wrong are boringly specific**, and each is a sentence somebody
   could have written: exact public signatures and parameter *names*; the **verbatim** text of a
   refusal or error a consumer can see; boundary rules stated as counts and character sets (*"an
   exact segment count"*, *"the run ends at the first non-alphanumeric character"*); totality
   (*"this function never raises; a non-string passes through"*); and whether a type is a union
   alias or a base class. Prose invariants that live **only** as test assertions are invisible to
   a reader.
4. **Undefined behaviour must be written down as undefined**, or the next reader pins it by
   accident and a regression test starts asserting a coin-flip.
5. **Anchor by section, not by line**, for any target that still changes; reserve line anchors for
   append-only ledgers. *(Doctrine:
   [`process/doctrine/lookup-tables.md`](../process/doctrine/lookup-tables.md) § A.4.)*
6. **A guard that pins source *formatting* rather than *value* will redden on a correct
   regeneration.** Know which of yours do; that is a property of the guard, not of the product.
   *(The tier that answers this question per test:
   [`process/contracts/acceptance-tier.md`](../process/contracts/acceptance-tier.md) § 2.)*
