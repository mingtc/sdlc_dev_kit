<!-- KIT-CLASS: KIT — contract sheet: the release ritual. See process/EXTRACTION.md. -->
# CONTRACT — the release ritual

## 1. PURPOSE

To make a release **an assertion the project can stand behind** — a named, immutable point that
was proven green *before* it was named, and whose published artifact is built from that exact
point.

**If your project ships nothing, this sheet is inert** — say so in your project doc's gates table
rather than deleting the row, so the decision is visible.

## 2. HARD INVARIANTS

- **EVERY gate runs BEFORE the version is written.** The version bump is the first mutation of
  the ritual, and it happens only after the last read-only check has passed.
  *Why:* a red gate discovered after the bump leaves a repository that claims a version it never
  earned, and the cleanup is a rewrite of published history.
- **A red preflight changes no tracked file, ref or tag.** Not rolled back; never
  touched. (A fetch writes `FETCH_HEAD`, and the progress records are untracked.)
  *Why:* rollback is a second thing that can fail, at the worst moment.
- **The release documents are REQUIRED, and each missing one refuses in its own words.** Every
  released version has its section in each required document before the version exists. (An empty list
  of them gates nothing, and the run says so.)
  *Why:* an undocumented release is indistinguishable from an accidental one to the consumer who
  finds it; and a single merged refusal makes the author fix one document and be refused again.
- **The name is unique and immutable.** A name that already exists in this clone refuses; a released name is
  never moved to another point.
  *Why:* consumers pin the name; moving it changes what shipped without changing what they pinned.
- **Naming happens on a clean trunk.** The point being named is the published trunk with no local
  modification — **and it misses nothing that has already been published there.**
  *Why:* otherwise the named point contains something that exists only on one machine. *And in the
  other direction:* a checkout can
  be on the trunk and perfectly clean and still be BEHIND, and a name cut there omits work that
  already landed. Both directions are the same invariant — the named point IS the published trunk —
  so the ritual reads the remote before it names anything, and an operator who cannot reach the
  remote **declares** that rather than being allowed to assume it.
- **Between the local acts and the push, the ritual PRINTS what exists only locally and the exact
  commands that finish the job** — as ordinary output, while the run is healthy, never only on a
  failure branch.
  *Why:* the commit and the name are asserted in the transcript before either is published, and a
  run killed in that window — a caller's timeout, a closed window, the host — never reaches the
  failure branch that would have said so. The transcript then reads as a released version no
  consumer can fetch, nothing else reports it, and the obvious recovery is the wrong one: the name
  now exists, so the uniqueness invariant above refuses a re-run. The recovery has to be printed
  because the operator cannot reconstruct it from an instinct
  ([`../doctrine/fix-execution.md`](../doctrine/fix-execution.md) § A.7).
- **Publication of any built artifact happens ONLY AFTER the push of the commit and the name has
  succeeded.** The artifact is built from the named point, not from the working tree.
  *Why:* building before the push has shipped a stale artifact that matched no released point, and
  consumers then vendored it; and a publication attempted first can fail and make a completed
  release look failed.
- **A failure after the name is published is reported as a SUCCEEDED release with a failed
  follow-up step, and the follow-up is separately retryable.** It never rolls back the name.
  *Why:* rolling back a published name is worse than a missing artifact, and the retry path is
  what keeps the operator from improvising one.
- **A bump that does not take, or a commit that is rejected or interrupted, restores every version file;
  nothing is committed, named or pushed.** Three cases are not held to it: a malformed version-file record (§ 3); a signal
  that lands once the commit exists, which keeps it and prints the commands that finish or undo; and `kill -9`, which restores nothing.
  *Why:* the tree would otherwise claim a version nobody cut.

- **Where a slate was minted from findings, the pre-cut sweep is a REQUIRED STEP of this ritual,
  with a NAMED OWNER, and it runs before the version is written.** The sweep reads the project's
  declared consumer-facing surfaces; it is not the hygiene pass of
  [`../hygiene-checklist.md`](../hygiene-checklist.md), which is advisory and is run earlier, while
  there is still time to fix what it finds.
  **Required step, not an automated check — and the distinction is deliberate, not a hedge.** This
  sheet requires that the sweep HAVE RUN and that its owner be named; it does **not** require a
  script arm that decides it. [`../hygiene-checklist.md`](../hygiene-checklist.md) says why
  mechanizing it is held back: an automated check could only inspect an **artifact** the sweep
  produces, not the sweep, and an artifact that is trivially satisfiable makes the check
  self-certifying — the defect [`../doctrine/instruments.md`](../doctrine/instruments.md) is about,
  wired into the release path. **So "required" binds the ritual and "not automated" binds the
  implementation, and a reimplementer owes the first without owing the second.**
  *Why:* a fully-green, individually-reviewed program still ships stale sibling statements — a
  change is reviewed against its own operands, and nothing in that review reads the files no diff
  touched. The sweep is the only instrument that finds a false claim in a file nobody edited, and a
  ritual that does not name it leaves the one check that catches that class to whoever remembers.
  **Naming an owner is part of the invariant:** an unowned checklist item is the thing that is
  skipped when the cut is late. *(The sweep's own definition is in
  [`../hygiene-checklist.md`](../hygiene-checklist.md); this sheet only requires that the ritual
  run it and say who owns it.)*

## 3. REFUSAL CONDITIONS

Every refusal here comes before the first write, but for the two of the version bump.

- The proposed name does not parse in the declared shape (`version-not-semver`) ⇒ refuse.
- The name already exists in this clone (`tag-exists`) ⇒ refuse (this is also what makes a re-run safe). The
  remote's names are not asked: one that is only there passes every gate, the release commit is pushed, and the push of the name fails.
- No version file is declared and the project has not said that its version lives in the name alone
  (`version-files-undeclared`) ⇒ refuse.
- The remote is neither one of this clone's nor shaped like a URL or a path (`release-remote-unknown`), or no trunk name can be found (`trunk-unresolvable`) ⇒ refuse.
- Not on the trunk (`not-on-trunk`), the workspace is not clean (`working-tree-dirty`), or HEAD is not the published trunk's tip (`head-not-remote-tip`) ⇒ refuse.
  The last of the three requires reading the remote; if that read FAILS, or names no commit, refuse too (`remote-fetch-failed`, `remote-fetch-empty`), and say that
  the refusal is about reaching the remote rather than about the tree. An offline cut is legitimate
  and is taken by declaring it (`--no-fetch`), never by the ritual quietly skipping the check.
- Any gate is red (`verify-failed`, `preflight-gate-failed`), or could not run (`verify-could-not-run`) ⇒ refuse, naming the gate.
- A gate or release-document record is malformed (`preflight-gate-record-malformed`, `release-docs-record-malformed`) ⇒ refuse, naming it.
- A gate's command comes from the environment without the test-only marker (`gate-command-caller-supplied`) ⇒ refuse.
- Any required release document is missing or lacks the version's section (`release-doc-section-missing`), or holds nothing in it but
  headings and blanks (`release-doc-section-empty`: `<…>` lines, empty bullets, a lone TODO, TBD, N/A, NONE or WIP) ⇒ refuse, naming **that** document and what to write in it.
- That section's heading carries no date (`release-doc-date-missing`), or one older than a date, up to today, written inside the
  section (`release-doc-date-before-content`) ⇒ refuse. *Why:* the release would be dated before the changes it holds.
- The board is not clean (`board-drift`) ⇒ refuse. A release cut over a drifting board mislabels what shipped. Acknowledged
  drift passes, and each acknowledged commit is printed.
- **What leaves the building is a declared, approved list.** Where the project publishes from its
  own repository (no build step), it declares a ship manifest: the paths that may leave, each
  hashed when a person approved it. A manifest that is missing, lists no paths, lists itself or names a path that is
  not there; a publish with no build and no manifest; a document copied beside the artifact that the manifest does not
  list, or that would replace the README generated there (`dist-docs-readme-clash`); or a listed path whose content changed
  since it was approved (`shipped-files-changed`) ⇒ refuse, before anything is written, naming the paths. The version bump
  is normalised out of the hash, so it is never the cause; a version-file record for which that does not work refuses
  (`simulated-bump-mismatch`), and so does a host with no sha256 tool (`sha256-tool-missing`). The way out is a person reviewing the
  diffs and re-recording the approval, which cuts nothing.
  A project with a build declares its artifact glob instead, which is already an allowlist.
- The bump of a version file does not read back (`version-bump-failed`) ⇒ refuse, every version file restored.
- A version-file record is malformed (`version-files-record-malformed`) ⇒ refuse when its turn comes: the files of the records
  before it stay bumped, not committed. A dry run does not see it.
- A re-publication is asked for a name that is not in this clone (`publish-only-tag-missing`) ⇒ refuse. With publishing not declared its dry run
  refuses (`publish-not-configured`); the real run says that re-publishing failed and ends 1, with no id. It runs no gate, no check of the tree and none
  of the release documents; what the script asks before those still refuses (the version's shape, a caller's gate command, the sha256 tool, the
  remote, the trunk's name), and so does `dist-docs-readme-clash`.
- The slate came from a round and the pre-cut sweep **has not run**, or has run with **no named
  owner** ⇒ refuse, naming which of the two is missing.
  *Whose refusal this is:* the ritual's, not necessarily the script's. Every other condition here is
  mechanically checkable from the repository; this one is a fact about **work that happened outside
  it**, so in an implementation that has not automated the sweep the refusal is the operator's to
  honour — and it is written here rather than left to memory precisely because an unautomated
  refusal is the one that gets skipped when the cut is late. *An implementation that DOES automate
  it owes the self-certification caution above.*

## 4. WHAT GREEN MEANS

1. Every preflight gate **ran and passed**, each named with its verdict.
2. The version literal was written to **every declared place** and the new value is printed —
   e.g. a project whose next point is `42.x` shows that value in each place it was written.
3. **One** attributed commit and **one** annotated name exist at the trunk's tip, both printed —
   and printed as **local only**, with the commands that finish the job, before item 4 is attempted.
4. Both were **pushed**, and only then was the artifact built at the named point and published, and the
   **release page** printed: its title, with the version and its date, and the text of the version's
   section in the notes for users. The dry mode prints it too, so a person can read it before the cut.
5. A dry mode exists that performs item 1 and reports 2–4 while changing **nothing**.
6. Where the slate came from a round, the **pre-cut sweep ran, and the report names its owner** —
   an unnamed owner is a finding about the ritual, not a pass.

## 5. MINIMAL INTERFACE

**In:** the proposed version; the trunk; the gate set; the required release documents.
**Out:** each gate's verdict, the files bumped, the commit and name identifiers, the push result,
the publication result — and a dry mode that prints all of it and mutates nothing.
**Exit status:** 0 cut (a failed publication after it included), or a dry run whose gates passed; 1 a refusal, a push that failed
(the commit and the name stay in this clone, with the commands that finish), or a re-publication that failed; 2 a usage error, no
version included.
**Not in:** creating the page on a forge, whose releases page holds a copy, never the master; and what the version *means*. Ordering is the contract; semantics are the project's.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/release.sh`, in the `release` pack until `./scripts/pack.sh unpack release` writes it — KIT-CLASS **MIXED**: this sheet describes the **kit half** (preflight →
  bump → attributed commit → annotated tag → push → publish, and the refusals). Which files carry
  the version, which documents are required, what the number means, and whether anything is
  published at all are the project's law.
- `release.sh --approve-shipped` is the re-record route for the ship manifest that `SHIP_MANIFEST` in its
  config block names; with none declared and no file at the draft's path, it writes a draft to review.
- The required-documents refusal wants a regression test of its own in the project's suite; it is
  the refusal most likely to be softened by whoever is mid-release at the time.
- Version literals in these contract sheets use the deliberately fictional `42.x`, so no example
  can be mistaken for a real release or rot when the real one moves.
