<!-- KIT-CLASS: KIT — contract sheet: the configuration seam. See process/EXTRACTION.md. -->
# CONTRACT — the configuration seam

## 1. PURPOSE

To keep everything an adopter must change **in one small, declared place**, so that adopting the
process is an edit rather than an excavation.

## 2. HARD INVARIANTS

- **Every adopter-specific value has exactly ONE authoritative definition.** Identifier prefix,
  publication remote, trunk identity, role set, lifecycle states: each is authored once, and
  every consumer reads it from there.
  *Why:* a value defined twice is a value that will disagree with itself, and the disagreement
  surfaces as a bug in something unrelated.
- **Where a copy is unavoidable, the copy is DERIVED or CHECKED, never retyped.** A second
  statement of a shared value must either be computed from the first or held against it by a
  guard.
  *Why:* retyped values drift silently; a derived one cannot, and a checked one announces itself.
- **A value that anything DERIVES TEXTUALLY is declared in ONE EXACT SHAPE, AND THE SHAPE IS
  FIXED PER DECLARATION SITE**, at column 1, whole, on one line (a glob array is the multi-line
  shape below). No leading whitespace, no line continuation, no alternative spelling of the same
  expansion. **Which shape depends on whether the value is RUNTIME-OVERRIDABLE:**
  - **overridable — `NAME="${NAME:-value}"`.** The seam file's own values are these, except the
    declared single-quoted ones and the glob arrays below: an adopter or a test can supply them from the environment.
  - **not overridable — `NAME='value'`.** A value that must be the same for every run of the tool
    that declares it takes the plain single-quoted form, and its readers anchor on THAT shape.
    Shipped examples: the commit hook's `ROLE_PREFIXES` and `TOOL_TRAILER_MARKERS`, the
    initializer's `STAMP_MARK`, and the config seam's own `POST_MERGE_PREP`
    ([`landing-gate.md`](landing-gate.md) § 4 says why it is read from the landed commit). Making these `${NAME:-…}` would let the environment weaken a
    guard, which is a worse defect than the one this bullet exists to prevent.
  - **glob array — `NAME=(` … `)`.** `CODE_GLOBS` and `TEST_GLOBS` open at column 1 and close on a
    line of their own; they are read as text, never by sourcing the file, and
    the environment cannot change them. An entry takes the shell's quoting (single, double or none); a line
    the reader cannot read (an expansion, a brace list) is named as unread, never guessed.

  **What binds every file
  is the INVARIANT, not one spelling: a declaration's shape is fixed, matched exactly by its
  readers, and never changed without changing them in the same commit.**
  *Why:* the bullet above says a copy must be derived or checked, and it does not say what the
  derivation is allowed to assume. So each consumer wrote its own anchored expression, and the
  shape became an undeclared contract between files that never mention each other. **Dropping the
  outer quotes is identical to the shell and invisible to every one of those expressions** — the
  value would keep working perfectly while every derivation of it silently returned nothing. That
  is the whole hazard in one sentence: a change that is *semantically* a no-op is *textually* a
  break, and nothing about the edit looks dangerous.
- **A derivation that comes back EMPTY, or a script running with the seam unavailable, REFUSES —
  naming the file it could not parse, or the seam. It never supplies its own second default.**
  *Why:* a fallback on the degraded path is the most expensive kind of silence — it converts
  "I could not read the declaration" into "the value is `main`", and everything downstream then
  runs correctly against something nobody declared. The refusal is what makes the shape rule
  enforceable at all: a shape that can only be violated *loudly* is a shape a reformat cannot
  quietly break. If a fallback truly must exist, it is **one** shared fallback, in one place, and
  it announces itself.
- **A configured value is overridable for one invocation without editing anything.** The
  environment may supply it; the declared default applies otherwise. The exceptions are the
  single-quoted and glob-array shapes above, which no environment can change.
  *Why:* trying a change should not require a commit, and a sandbox must be able to run the real
  tooling with different values.
- **NO project-specific value is baked into anything that travels.** A file that travels unedited
  contains no adopter's name, prefix, trunk or paths. The initializer fills the project's own files (`scripts/config.sh`, `PROJECT.md`, `scripts/verify.sh`'s gate, `process/ROLES`) and writes none that travels.
  *Why:* every such literal is a trap the next adopter finds by failure rather than by reading.
- **Changing a configured value takes effect at the next invocation and NEVER rewrites existing
  records.** History keeps the identifiers it was born with.
  *Why:* rewriting existing records to match a new setting invalidates every reference already
  written to them.
- **Validation lives with the definition.** The rule for what a legal value looks like sits beside
  the value, and every consumer uses that one rule.
  *Why:* a shape enforced in four places is enforced in three places within a year.
- **A configured value that cannot be resolved is announced, never silently defaulted.** If a
  fallback chain exists, its last step still says what it chose.
  *Why:* a silent fallback to somebody else's default is the failure mode with the longest delay
  between cause and symptom.

## 3. REFUSAL CONDITIONS

- A required value is unset and has no declared default ⇒ refuse, naming the value and where to
  set it.
- A supplied value fails the declared shape ⇒ refuse, showing the shape.
- A consumer needs a value the seam does not define ⇒ that is a gap in the seam, and it is fixed
  by adding it there rather than by hard-coding it at the call site.

## 4. WHAT GREEN MEANS

1. Every adopter-specific value used anywhere is **listed in the seam**, with its default.
2. A single override applied at invocation time is **observably honoured** by every consumer of an overridable value,
   save where a tree is judged by its own declaration, read from it as text: the board report's `QA_COMPLETE_THRESHOLD`,
   `PRD_PREFIX` and `ISSUE_PREFIX`, and `PRD_PREFIX` in the landing's board-property check.
3. A search of the travelling files for another project's values returns **nothing** — a count,
   run by the adopter, not a promise made by the kit. **The initializer runs that count itself and
   FAILS LOUDLY on a non-zero result**, so this line is an assertion rather than a sentence (§ 6
   names where). *The verb is not "refuses": a refusal means **nothing was written**, and this
   census runs **after** the initializing commit — it reports a bad result, it cannot un-write one.*
   **And it is a floor, not the whole travelling set:** the census spans the role docs and
   templates — the directories the initializer once wrote into — and holds each to its manifest row, which is
   where a surviving foreign value would be its own doing. A value that travelled into a file outside them is **the adopter's
   own search to run** — this contract does not run it for you, and § 6 names where the census is
   implemented if you want to model yours on it.
   Two things make the count honest: every token searched for is **derived from the seam**, never
   retyped; and the count **excludes provenance citations** — an identifier of the form
   *prefix-number* attributing a hard-won lesson is a citation, and rewriting it would manufacture
   a reference the adopter's own history never had. Those are reported and left, not counted.
   **The count likewise excludes the KEY of any convention spelled with the placeholder literal** —
   a classification marker's key is not a surviving placeholder, and a census that counts it refuses
   on the very fix that protects it, so the substitution's exemption and this one are a single
   change or neither holds. *(Authoring site:
   [`../EXTRACTION.md`](../EXTRACTION.md) § The one file classification convention; the obligation
   on the tool is [`initializer.md`](initializer.md) § 2.)*
   *Why this line earned an implementation:* a promise that files are clean, checked by nobody, is
   believed by every reader.

## 5. MINIMAL INTERFACE

**In:** declared names with declared defaults; an environment that may override them, except the shapes § 2 fixes against it.
**Out:** resolved values, plus a shared validation entry point for caller-supplied identifiers.
**Not in:** any action. The seam answers questions; it never changes the repository.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/config.sh` — KIT-CLASS: MIXED, KIT-DISPOSITION: FILL. The project's values: the prefix knobs, the
  project-name knob, the optional `POST_MERGE_PREP` command (single-quoted; [`landing-gate.md`](landing-gate.md) § 4),
  `CODE_GLOBS`, `TEST_GLOBS` and the optional `MUTANT_CMD` (not in the shipped file; undeclared leaves the mutant lever off, `dev/evidence/README.md`). It ships frozen, and an upgrade never replaces a copy in this values-only shape (one an older initializer stamped is moved to it once: [`kit-upgrade.md`](kit-upgrade.md) § 2); it sources
  `scripts/lib/config-lib.sh` (KIT-CLASS: KIT), which holds what each knob means, the environment overrides and the shared identifier validation, and
  is where a knob added later takes its default; `scripts/lib/glob-array.sh` reads the glob arrays. It is sourced by the scripts and never run directly (it ships with the exec bit like its neighbours, so `config.sh --help` prints nothing).
- `scripts/kit-init.sh` — KIT-CLASS: KIT. Fills the project's values into the seams (not the role docs or
  the harness templates, which it leaves byte-identical) and then runs § 4.3's **census**: it holds each
  role doc and template to its manifest row and fails when one differs. That is the promise turned into
  a measurement.
- [`../EXTRACTION.md`](../EXTRACTION.md) § 2 — the full knob table, including the
  publication-remote knob and the trunk-resolution chain that motivates the
  announce-never-default invariant.
- Any known violation of the no-foreign-literal invariant is **declared in that manifest's debt
  list rather than concealed**, which is the posture this contract asks for.
