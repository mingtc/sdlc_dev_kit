<!-- KIT-CLASS: KIT — contract sheet: the model-provisioning seam. See process/EXTRACTION.md. -->
# CONTRACT — the model-provisioning seam

## 1. PURPOSE

A model tier is set in more than one place. A change made in only one of them is not a
re-provisioning; it is a new disagreement between a worker's pin and what the project's own
ladder and tooling still expect. This contract is what "changed" must mean.

## 2. HARD INVARIANTS

- **A work class has exactly one (model, effort) pair, and every place that pair is written
  agrees.** Where a leaf-worker definition exists for the class, its frontmatter pin; where the
  ladder documents the class, its row.
  *Why:* a class set in one place and read from another is how a re-provisioning silently
  half-happens.
- **The ladder's rows live in a file the project owns, never in a kit file.** One table, in
  `process/MODELS.md`; the orchestrator's § Model & effort contract states the contract and the riders.
  *Why:* rows filled inside a kit-owned role doc made every upgrade of that doc a hand merge for a file
  the project never meant to own, and the mechanism read the project's choice out of a file the kit replaces.
- **The ladder is the authority; the pins and the runner default follow it, never the reverse.**
  Setting a class writes the ladder's row and the pin(s) together, in the same act.
  *Why:* a pin edited without its row, or a row filled without its pin, is exactly the
  disagreement this contract exists to prevent.
- **No shipped pin names a vendor's model.** It says `inherit`, the session's own model, until the project
  sets one.
  *Why:* a model's name is a vendor's product fact, and one shipped here goes stale with nothing to detect it.
- **A definition the ladder has no row for is never overwritten.** Its pin is edited by hand.
  *Why:* the missing row records an intent ("this role is parked", or one the project added), not an oversight; a
  blanket rewrite would erase it.
- **A class the project's ladder does not name is refused, not guessed.** The mechanism reads the
  ladder to learn which classes exist; it does not invent one.
  *Why:* a work class is a project decision (`model-provisioning.md` § B.2, your project's ladder); a tool that accepts
  any string silently grows the ladder by typo.
- **The runner default is its own target, not a row.** `defaultModel`/`defaultEffort` provisions
  any UNTYPED leg regardless of which class it turns out to be, so it is set on its own, or
  together with every class in one pass — never inferred from a single class's value.
  *Why:* the runners hold one pair each, not one per class; reading it off whichever class was
  last touched would make the fallback depend on call order.

## 3. REFUSAL CONDITIONS

- The named class does not appear in the project's ladder ⇒ refuse, naming the classes the ladder
  does declare.
- The ladder's home is missing or holds no row, or the orchestrator's role doc still holds ladder rows
  (a tree a kit before the move left) ⇒ refuse before any write, naming the file and the move; two
  tables never both stand. Setting only the runner default reads no ladder.
- The model or effort value is empty, or the effort is the one the ladder's rider forbids ⇒ refuse; a blank pin is
  worse than the placeholder it replaces. The rider is the orchestrator ladder's; the script reads it, and no list of
  efforts ships.
- A target file the mechanism must edit is missing or unreadable ⇒ refuse naming the path, rather
  than silently touching only the files that do exist. Every target is checked before the first
  write, so a refusal leaves every file as it was. The one exception is a class whose pin file is an
  optional role's (`KIT-DISPOSITION: DELETE-IF-UNUSED`) and was removed: that class is skipped, with a
  line saying so; its ladder row is removed while blank and left once filled.

## 4. WHAT GREEN MEANS

1. For a set class: its agent pin file(s) and its ladder row carry the same (model, effort) pair.
2. A definition with no ladder row is unchanged.
3. For a runner-default set: both workflow runners carry the same pair.
4. Running the same set again is a no-op: nothing changes on the second call.
5. A pin edited by hand shows as a disagreement: `check-board.sh` arm `[s]` compares each pin with its
   ladder cell, and with `set-models.sh`'s record (`.claude/model-pins.record`, written only by that script)
   where the cell is unfilled. It reports and never refuses, and it cannot see a model set by a launch flag
   or a session toggle, nor a hand edit on a tree whose ladder is unfilled and where `set-models.sh` never ran.
   Arm `[s]` also counts, as a second reading, the ladder rows in `process/MODELS.md`
   that still read `<fill in>` (a row carrying `DECLARED NONE` anywhere in it is answered and not
   counted), and names `set-models.sh`, which fills them, and reports ladder rows still standing in
   the role doc's `## Model & effort contract`. It also reports an effort the rider forbids, wherever a pin or a
   ladder cell holds it. Its ✓ appears only over a compared field.

## 5. MINIMAL INTERFACE

**In:** a work class name (or "every class", or "the runner default"), a model tier, an effort
tier.
**Out:** the pin file(s), ladder row and/or runner defaults for that target, rewritten to agree;
or a refusal naming the class the ladder does not have.
**Not in:** ratifying the ladder — a human still owns that decision
(`model-provisioning.md` § B.2); this seam only keeps what is written from disagreeing with
itself.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/set-models.sh` — KIT-CLASS: KIT. Reads the ladder row labels from
  `process/MODELS.md` (and the effort rider from `.claude/roles/orchestrator.md`), writes the matching agent pin(s) under `.claude/agents/`, the
  ladder row, and — for `--all` or `--runners` — `defaultModel`/`defaultEffort` in
  `.claude/workflows/wave-runner.js` and `.claude/workflows/tranche-runner.js`.
- `scripts/lib/model-pins.sh` — KIT-CLASS: KIT. The class table, the ladder-cell and pin readers and the
  record, shared by `set-models.sh` and `check-board.sh` arm `[s]`.
- The self-test's `case_agent_model_pins_match_their_declaration`
  (`scripts/test/cases/runners.sh`, in the `selftest` pack) is the consistency check this contract's § 2 invariants are
  measured by, distinguishing the shipped tree (asserts that no pin names a vendor's model) from an
  adopted one (asserts agreement with the project's own ladder, or N/A while it is unfilled).
