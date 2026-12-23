<!-- KIT-CLASS: KIT — transferable doctrine. § A is the pattern; § B.1 is Claude Code's own MECHANISM (travels); § B.2 is the ladder's fill-in riders. -->
# Model-provisioning doctrine — the ladder, not habit

**KIT-CLASS: KIT.** § A states the **PATTERN** a project adopts. § B.1 states the **MECHANISM** —
how the ladder is actually set in the Claude Code harness, which travels as written because it is a
fact about the harness rather than about any project. § B.2 is **your project's calibration**:
the ladder's rows, filled in `process/MODELS.md`, and its riders.

## A. The pattern (this is the transferable part)

1. **A dispatched worker is provisioned from a written ladder, never from habit.** "Whatever the
   last session used" is how a fleet's cost drifts; a table someone ratified is how it stops.
2. **The ladder's axes are (work class) → (model tier, effort).** Work class is about the
   *shape* of the task — coordination, mint, spike, implementation, review, mechanical — not
   about who is asking. Two axes are enough; a third invites negotiation.
3. **The ladder carries standing riders**: the settings that are never used at all (a tier/effort
   combination the project has decided is waste), the ceiling that needs sign-off to exceed, and
   the **leaf clause** — *a dispatched worker does not spawn subagents*, because fan-out is a
   coordinator decision and an unbounded tree is where a quota surprise comes from.
4. **The ladder is written in the project, not only in a write-up of the reasoning.** One table, in a file the
   project owns (`process/MODELS.md`), carries every class's row; the orchestrator's § "Model & effort contract" states
   the contract it fills, and a worker role doc points at it: a copy in each doc, or a table inside a kit-owned role
   doc, is a second place to change and a hand merge for every project that filled one. The write-up is the
   reasoning, the table is the contract.
5. **Harness-managed knobs are not project knobs.** Anything the harness owns (output-token
   ceilings, thinking defaults it decides for you) is documented as *not a lever*, so nobody
   spends a session tuning something they do not control.
6. **Re-ratify when the model tier under an alias moves.** An alias is a moving target: the same
   configuration silently lands on a new model, and prior-era effort defaults rarely transfer. A
   model-generation change is a **decision point for whoever owns the budget**, not a surprise to
   absorb. **Where the budget owner cannot be reached before the work must start, ratification has a
   provisional state too — the same one a blocking question anywhere else uses:**
   `./scripts/ask.sh` records the proposed ladder as a working default (`requirements/DECISIONS.md`
   § The FOURTH state, if the ladder is cited from a register entry there) and the run proceeds under
   it; an unratified ladder run this way is still unratified, and § B.2's rider below still applies
   once the owner answers.
7. **A ladder is only real where a harness knob exists.** Write the ladder's DEFAULTS into the
   harness's agent definitions — the knob it always honors — and name the escalation mechanism
   your harness actually has, in preference order, with what does **NOT** work stated just as
   plainly. An instruction that prescribes a nonexistent knob ("set effort on the spawn") is worse
   than none: every run believes it provisioned the worker while the worker silently ran on a
   default. *(Raised after repeated runs found coordinators unable to set a subagent's effort at
   spawn time — the instruction existed, the knob did not.)*

   **And the mirror image, which is worse because it looks like success: an unset knob is not a
   default, it is an INHERITANCE.** Dispatch machinery commonly inherits the *caller's*
   configuration for any value left unset — so the coordinator's expensive tier silently becomes
   every worker's, or a combination the ladder has ruled out entirely becomes the one they all get.
   Where the harness behaves that way, **naming the tier and the effort on every spawn is not
   belt-and-braces, it is the only way the ladder binds.** State it per work item *before* the run,
   so the report can grade against it: a tier decided at dispatch time is a tier decided under
   pressure. *(Stated with [`subagent-control.md`](subagent-control.md) § A.2, which is where the
   briefing side of this rule lives.)*

**How to adopt:** copy the points above, then fill `process/MODELS.md` — one table, work class by
work class, ratified by whoever owns the budget. Do **not** copy a table from another project; a
ladder is calibrated to one workload, one price sheet and one date.

---

## B.1 The MECHANISM — how a ladder is set in the Claude Code harness

> **This subsection travels.** It describes the harness, not a project. Re-verify it when the
> harness changes; the shape of the answer (defaults are structural, escalation is per-call, some
> knobs do not exist) is what is stable.

1. **Defaults are structural, and that is where the ladder lives.** Every worker type's
   `(model, effort)` pair is pinned in its agent definition's frontmatter — `.claude/agents/<worker>.md`,
   the `model:` and `effort:` keys. A plain spawn of that type is correctly provisioned with **no
   per-call action**. As shipped, `model:` says `inherit`: the worker runs on the session's own model until
   `set-models.sh` writes a name there, which is § A.7's inheritance chosen on purpose, so fill the ladder early. **Frontmatter effort OUTRANKS the session's**, which cuts both ways: defaults
   cannot drift with a window's setting, and no session toggle can reach a pinned worker.
2. **Check whether the spawn tool takes an effort parameter** (the paragraph below says how). Where it
   takes only `model`, "explicit model on every spawn" is a rule you can keep and effort never travels
   on the call.
3. **Escalating one work item above its type default** — in preference order:
   - **(a) The Workflow route.** Where the harness exposes a programmatic spawn
     (`agent(prompt, { agentType: '<worker>', effort: 'high' })`), the per-call `effort` is the
     documented override: per-call, parallel-safe, no shared state touched. If a run ever observes
     a frontmatter pin winning over it, that is a harness discrepancy — report it in the run report
     and fall back to (b).
   - **(b) The serial frontmatter toggle.** Edit the worker definition's `effort:` line → spawn →
     revert. **Binding constraints:** one lane only (never while another lane shares the
     repository), spawns strictly serial while toggled, the revert **verified** (a clean status on
     `.claude/agents/` before the next spawn and again at close), and the toggled state **never
     committed**.
4. **What does NOT work — do not spend a leg rediscovering it.** A session-level effort command
   (or an effort flag at launch) is inherited only by agent types **without** a frontmatter pin, so
   it silently does nothing for a project whose workers are all pinned. And a worker **cannot raise
   its own effort** — there is no self-knob, so never instruct one to.

Per-spawn effort on the spawn tool may or may not exist in the harness you are running.
**Do not take this sheet's word for it either way — check the spawn tool's own parameter list, and
write what you find into `process/MODELS.md` with the date you checked.**

5. **Every place a model is actually set, derived rather than counted:**
   ```sh
   grep -n '^model:\|^effort:' .claude/agents/*.md                           # the pins
   grep '^| \*\*' process/MODELS.md                                       # the ladder rows
   grep -n 'defaultModel\|defaultEffort' .claude/workflows/*.js              # the runners' fallback
   ```
   **`scripts/set-models.sh` is the one way to change them**: `--all` writes every class's `(model, effort)`
   pair to its pin(s) and its ladder row and to both runners' fallback together, so the three agree.
   `--class` writes one class's pin(s) and ladder row and leaves the untyped-leg fallback alone, on purpose.
   A parked role's pin is outside the ladder and the arm, and is edited by hand. Editing any other pin or the table by hand is how they drift. `check-board.sh` arm `[s]` reports a pin that
   disagrees with its ladder cell (or, where the cell is unfilled, with what `set-models.sh` last wrote). It also counts the
   ladder rows still unfilled, and ticks only over fields it compared. A running session keeps the pins it started with: a rewrite takes effect at the next session.

---

## B.2 Your project's ladder — **filled in `process/MODELS.md`**

**Choose each class's model by its tier.** The kit names no vendor's model; it says what the work needs. The classes are
spelled as the ladder's rows spell them.

| Tier | Means | Classes |
|---|---|---|
| **Advanced** | the strongest model you have for long tasks | Orchestrator, Refactorer, PM-hat mint, Spike / probe |
| **Normal** | your everyday coding model | Dev, QA |
| **Light** | a cheaper model that still lands a card through every gate with nothing waived; a Normal one will do | XS / mechanical, Cleanup / classifier |

- **QA is never given a lower tier than Dev.** No script checks the models you fill in for this.
- With one model, write it in every row. The table is a starting point and changes no other rule.
- An agent may propose the names from its own current list of models; the person who ratifies the ladder approves them.

> **PROJECT INSTANCE.** The rows are that file's (§ A.4), blank as shipped and no default. **Fill them with
> `scripts/set-models.sh --class <class> --model <id> --effort <tier>`** (or `--all` for one pair across every
> class), so the row you ratify and the pin it governs are written in the same act. Have the table ratified by
> whoever owns the budget and date the ratification: an unratified ladder is a habit with a table.

**Standing riders — write yours, and keep the third one verbatim:**

- **Never used at all:** what the orchestrator's § "Model & effort contract" fixes for every project, and
  `<any further tier/effort combination your project has decided is waste>`.
- **Needs sign-off to exceed:** the ceiling, and **whose** sign-off: write both below the table in
  `process/MODELS.md`, which ships no line for them.
  **THIS IS THE SANCTION GATE:** workers are capped by what the project has sanctioned, not by the
  model the seat happens to run, which would cap them by accident. **If that file names no ceiling, the
  ceiling is the tier the seat is running: never provision a worker above it.** Once written, the
  sanctioned ceiling governs and the seat's class is not a ceiling. A project that writes one is
  choosing something better; one that has not is not left ungoverned.
- **The leaf clause (§ A.3, binding, not optional):** *a worker spawned for a role does not spawn
  subagents.* Coordinator-level fan-out is the seat's and the runner's job.
- **The seat is outside the ladder** — the human-partnered instance is not a provisionable worker,
  so it gets no row. Say so explicitly; otherwise someone provisions it.

**Where to write it down:** `process/MODELS.md`'s table (the orchestrator's § "Model & effort contract" is its contract), and a one-paragraph
summary in the adapter's house rules. **The per-tier ladder itself lives in
[`rigor-tiers.md`](rigor-tiers.md) and is pointed at, never restated** — a second copy of a ladder
is the thing that goes stale while still reading as authoritative. The seat's own contract stays deliberately silent, per the rider above.
