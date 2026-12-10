<!-- KIT-CLASS: KIT — transferable doctrine. § A is the pattern; § B is the fill-in for YOUR measured documents. -->
# The lookup-table doctrine — a large consulted document is ADDRESSED, not read

**KIT-CLASS: KIT.** § A is the transferable pattern; § B is where **your** project records which of
its documents owe an index, measured.

**Neighbour sheets.** [`supersession.md`](supersession.md) governs amending any ruling this sheet
touches. [`negative-claims.md`](negative-claims.md) is the authoring-time neighbour for the opposite
failure mode — a shipped claim that overreaches its evidence; this sheet is about a claim (an index)
that must not overreach its own budget. [`staleness.md`](staleness.md) § C is the rule every number
in an index obeys.

**Why this is written at all.** A document nobody can afford to open answers no question. Every
worker that lands there pays the same tax twice: once reading a file whole to find one fact, and
once more when it gives up and searches blind, which returns a match with no way to tell which
section it sits in. Most repositories solve this two or three times, ad hoc, per file — a derived
section index here, a guard-kept link index there, stable ids in a third place — and never write the
pattern down, so the fourth and fifth large document get built without it. This sheet is the
pattern.

---

## § A — The pattern

### A.1 — Where an index is mandatory (the trigger, as two checkable numbers)

A file owes an index when **both** hold:

1. **It is in the consulted corpus** — named by path or by accessor from the adapter, the project
   doc, `process/MANUAL.md`, `process/doctrine/**`, or any role doc. This is **derived by a walk,
   never hand-listed**: a hand-listed corpus cannot notice a file it was never told about. A dated
   record cited once for one fact is **not** in the corpus and owes nothing.
2. **It is ≥ 32,768 bytes.** Reuse the constant your drift report already carries for log rotation
   (the log-size threshold named at the top of the drift-report implementation — a seam, per
   [`../contracts/drift-report.md`](../contracts/drift-report.md) § 6 — calibrated there as *"32 KiB ≈ 8k
   tokens of session-start budget"*). **Do not mint a second threshold** — a project that
   carries two numbers for one idea will drift them.

**Plus a role trigger, at any size:** a file a role doc names as a **mandatory read** owes an
index whatever its size, because that cost is paid every session rather than per lookup.

*(**A doctrine sheet is exempt by how it is READ, not by failing a condition.** It is **addressed on
demand** — reached when a reader already has the question — never loaded at session start, so the
per-lookup cost the byte trigger bounds is one a reader has already chosen to pay. A doctrine sheet
therefore triggers nothing **on the size axis**, however large it grows — **unless a role doc makes
it a mandatory read**, which does not beat the exemption so much as remove its premise: a sheet read
at every session start is no longer addressed on demand, so the role trigger above applies to it
like any other file.*

*Stated this way deliberately, because the obvious shorter version is false: it is **not** that
condition 1 is unmet. Condition 1 names `process/MANUAL.md`, and MANUAL's doctrine table names every
doctrine sheet by path — **that table IS the naming**, so condition 1 is **met** for every sheet in
the corpus. A reader who noticed that and "corrected" the rule from the text alone would remove the
exemption rather than re-base it, and put an index obligation on sheets that do not need one.)*

**That exemption has a shipped dependent, and nothing in this section shows it to you.** At least one
sheet in the doctrine corpus already sits above the byte trigger and owes no index solely because of
it. *Which* sheet is a measurement, not a fact to keep here —
`wc -c process/doctrine/*.md | sort -n`, read against the trigger, answers it in one command, and
§ A.5's first rank is the reason the answer is derived rather than written down. **Run it before
narrowing or removing the exemption**, because the narrowing that looks harmless in the abstract
lands an index obligation on a real sheet. **A sheet that crosses the trigger owes one line in its
own header naming this exemption**, so whichever end an editor is holding, the other one is visible.

### A.2 — The index budget, and why the entry cap and the split point derive from it

**The index itself gets one budget: 32,768 bytes** — the same number, because the index is the
thing that must fit in one read. Everything else falls out of it:

- **Entry cap = 32,768 ÷ n**, where *n* is the number of addressable units. An entry over cap is
  a defect in the *index*, not a virtue of the entry.
- **Entry floor = 80 bytes** — below that an entry cannot carry a hook (id + what it is + why you
  would open it).
- **Therefore an index may hold at most 409 entries** (32,768 ÷ 80). Past that, shrinking entries
  cannot save it: **the index SPLITS into child indexes rather than growing.** A row whose
  subject outgrows the cap becomes a one-line hook pointing at a child index in the subject's own
  directory.

An index fails one of two ways, never one style: by **entry size** (few members, essays for
rows) or by **entry count** (too many members for any useful row). One division diagnoses both
and prescribes opposite fixes: **shorten, versus split.**

### A.3 — What an entry contains (the hook), and the ban on superlatives

Exactly enough to decide **whether to open the target, without opening it** — and nothing that
would be a second copy of the target:

`<stable address> · <what it is, one clause> · <the question it answers or the failure it cures>`

**Name the row after the failure it cures, not the subject it covers.** A row that says what breaks is scanned by symptom; a row that says
what a document is about is scanned by hope.

**A superlative may never be prose in an index.** "The newest", "the current", "today" are the
claims that rot, and no guard can catch them — a prose claim is not a broken link, and **a link guard
stays green over it** because it checks existence, not prose truth. **State a DATE and a COUNT
instead:** a size with its date survives being read a year later; "the biggest file" does not.

### A.4 — The stable-address requirement

**An index row addresses its target by an identifier that survives an edit above it. A bare
`file:line` is not an address.** Four precedents, three ruled and one measured:

- **Ruled, docs side** — prefer a **section/rule anchor** over a bare `file:line` range into any
  target that still evolves; a line anchor drifts silently on the next edit above it.
- **Ruled, id side** — a stable id is a **permanent handle**: when a ruling is removed the id is
  **retired, never reused**, so a citation elsewhere can never silently come to mean something
  else ([`../../requirements/DECISIONS.md`](../../requirements/DECISIONS.md) states this as
  format law).
- **Ruled, code side** — a write engine whose anchors were quote-only was changed to address by
  object id, because round-tripping a verbatim quote copied out of a fresh read is *"needless
  indirection **and** a staleness risk"*. Positional and textual addressing lost to id addressing
  inside real code before this sheet existed; a line number in prose is the same mistake.
- **Measured** — HTML-comment markers survived repeated LLM edit trials with none dropped. It is the
  one address form whose survival has been measured.

**Derived slug or declared marker — pick by measurement, not taste.** Derive the address from the
document's own headings where they are already unique (the shape that needs no authoring
discipline). Where they are not, the document carries **declared markers** and the index projects
them. Either way, **the collision rule holds**: two units deriving the same address **REFUSE at
index-build time** rather than serving one of them silently. The reasoning to write beside that
refusal: *a document edit that creates two identical section names is a defect — every later call
naming that address would silently receive one of two sections, with nothing to tell it which.*

### A.5 — Generated over hand-kept, in a five-rank preference order

Strongest first:

1. **Derived at call time from the target itself.** No stored index at all. *"There is no list of
   section names in this package … because **a list is a second copy and a second copy rots**."*
   Editing the document is the only way to change the index; no code change is needed.
2. **Generated into a region held byte-identical by a guard.** The value is authored in exactly one
   place and every document view of it is a projection — *"so a value cannot be typed into a
   document and quietly disagree with the code."*
3. **Hand-kept but held complete in both directions by a guard** — index rows ↔ real members, both
   ways.
4. **Hand-kept, one direction guarded** — tolerated only with a named reason in-file, because it
   is blind to exactly the shape a retirement sweep produces
   ([`staleness.md`](staleness.md) § A.3). **The reason must name the unguarded direction**, not
   merely justify the table's existence; a note explaining why the list is hand-kept is not the
   toleration this rank asks for. *What "both directions" means, and how to build it, is
   [`instruments.md`](instruments.md) § A.6 — this rank says when one is survivable, that sheet
   says what the other one costs you.*
5. **Hand-kept, unguarded** — permitted only for a table under 10 rows that a single seat rewrites
   in one sitting, carrying a dated `LAST-VERIFIED` line. It will rot; the line is what makes the
   rot visible.

**Rows grow, so the rank matters:** whoever writes a row has just finished the work and knows the most
about it, so rot is structural, not a discipline failure.

**A guard over an index is scoped, never blanket** — the same scoping law as
[`staleness.md`](staleness.md) § A.4: a blanket one drowns the true findings in false ones. An index guard names its corpus and carries reasoned exemptions, or it is not
built.

### A.6 — An index is not a diet

Rotation, archiving and retirement bound **what a session must hold**. An index bounds **what a
lookup must read.** They are orthogonal in what they measure, and neither substitutes for the
other — but in steady state they are **mutually reinforcing**: rotation keeps an index's
membership under the 409-entry ceiling, and a stable-address index is what makes rotation *safe*,
because a unit addressed by a marker still resolves after being moved to another file, while
every line anchor into it breaks at once. An index row whose words a guard pins is named in § B, so a
diet pass cannot move them and redden it. **A file created by rotation inherits the trigger**: the
overflow target owes its own index by A.1, or the problem has been exported rather than solved.

**This clause is load-bearing and must be unambiguous: nobody may be told the index means rotation
can wait, nor the reverse.**

---

## § B — Your project's instance — **fill this in**

> **PROJECT INSTANCE.** Nothing here is inherited. The kit ships files already over § A.1's trigger
> (the process manual and any other consulted file over the trigger, by § A.1's `wc -c`) with no
> index of their own: they are your first rows.

**What goes here:**

1. **A measured table** — one row per document, with its **byte size**, its **read cost**, and
   whether it **has an index**. Take it with a command and **quote the command and the date**
   (§ A.3, [`staleness.md`](staleness.md) § C). A convenient read-cost rate is 4 bytes/token; if
   your drift report already calibrates one, reuse that rather than inventing a second.
2. **Per document that owes an index: the arithmetic.** *n* (addressable units), the derived entry
   cap (32,768 ÷ *n*), how many rows are over it, and therefore whether the fix is **shorten** or
   **split** (§ A.2).
3. **The addressing decision per document** — derived slug or declared marker, and *why* (§ A.4).
   Where derivation collides or leaves units unaddressable, say what fraction and pick markers.
4. **The rank you achieved** on § A.5's ladder, per index, and — where you are at rank 4 or 5 —
   **the named reason in the file itself**.
5. **The citation debt.** Count the **bare `file:line` citations** into every document you plan to
   rotate or split, with the command. Those are the pointers that break simultaneously at the next
   rotation, and counting them is what turns a silent breakage into a one-time re-point.
6. **What you did NOT build, and why** — deferred index work belongs in your deferred-work queue
   with an origin, a size, a deferral reason and a wake condition. A guard that would be **red on
   arrival by design** (because the diet it demands has not happened) is *queued*, not landed.
7. **Every index row whose words a guard pins, by name** — so a diet pass leaves those words in the
   parent index: moved a hop away into a child index, they redden a guard the worker shortening rows
   never knew existed.
8. **That each section you cite as the source of a number** (as § A.1 cites
   [`../contracts/drift-report.md`](../contracts/drift-report.md) § 6 for its log-size threshold) **was
   opened and holds it** — a cited section that does not is the same defect as a bare `file:line`.
