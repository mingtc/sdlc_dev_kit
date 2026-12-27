<!-- KIT-CLASS: KIT — refactor-issue template.
     KIT-DISPOSITION: DELETE-IF-UNUSED — an unused option reads as a promise; remove it with the Refactorer role,
     or record keeping it on purpose in process/LOCAL-PROCEDURES.md.
     `<PREFIX>` and `<trunk>` below are NOTATION: the
     initializer does not rewrite this file, so a project's copy stays byte-identical to the kit's and an
     upgrade replaces it. The creating script writes the card's own id and dates; the prefix is
     `ISSUE_PREFIX` in scripts/config.sh and the trunk is the project's single trunk branch.
     Everything else in angle brackets is for the author to fill in — never leave one in a live
     issue: the move to dev_complete and the landing refuse the template's own title and acceptance lines, and the
     Ablation's and QA Verdict's blanks are refused where those sections require them; any other blank only warns. -->

<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — progress/todo/ — NOT to the directory it
     sits in: a link written for where the template sits is dead in every card. The self-test
     reads this line to know where to resolve from, so keep its shape; the mint strips this block. -->
---
id: <PREFIX>-NNN
type: refactor
#title note: write a " or \ inside the quotes as \" or \\
title: "<one-line summary>"
target_module: <short identifier for the area being refactored>
refactor_pass: dev/refactor/<YYYY-MM-DD>-<scope>-pass.md
size: M                  # S (≤1 session) | M (2–4 sessions) | L (mint several cards)
prd: n/a                 # usually n/a for refactor; set if scope ties to a specific PRD
prd_at:                  # with a PRD: its commit, filled by the creating script
prd_reason:              # with prd: n/a — ONE line: why no PRD covers this (expected even when obvious; `scripts/check-board.sh` arm [m])
stories: []              # usually empty; populate if scope ties to specific stories
branch: refactor/<PREFIX>-NNN-<slug>
pr: null   # forge PR/MR reference; stays null on the forge-agnostic path
created_at: YYYY-MM-DD
created_by: Refactorer
blocks: []               # other <PREFIX>-NNN this issue blocks; each names this one in its blocked_by
blocked_by: []           # other <PREFIX>-NNN blocking this issue
forks: none              # or a bracketed list [D-NN, ...], one id per fork resolved while working this card
---

# <PREFIX>-NNN — <one-line summary>

> **Status** is the folder this file is in (a folder under `progress/`; `./scripts/move-issue.sh --help` prints them). Move the file with **`./scripts/move-issue.sh`** — never by hand (`process/contracts/board-mover.md`: *"Only the mover moves it"*). Do not duplicate status into frontmatter. The card is the trunk's: land an edit to it with `./scripts/register-commit.sh`, never on a work branch.

## References

- **Refactor pass:** [dev/refactor/<file>.md](../../dev/refactor/<file>.md) § Target T<n>
- **PROJECT.md:** § <section that gives stack / quality-bar context>

## Target & Goal

One paragraph: what is being refactored and what "better" looks like for this target. This is the *desired shape* from refactor-planning Phase 1, restated here so Dev can read the issue without opening the pass doc.

## Behaviors Preserved

Refactor's equivalent of Acceptance Criteria. The contract Dev must hold: these behaviors continue to work after the refactor lands. Each bullet references the test that exercises it.

- [ ] B1 — <behavior>: verified by `<test file>::<test name>` (existing) or `<test file>::<characterization test name>` (added during safety-net-check)
- [ ] B2 — <behavior>: verified by `<test>`
- [ ] B3 — <behavior>: verified by `<test>`

**Notes deliverable.** If a consumer can see this refactor (a moved path an adopter imports, a changed command or
default), name its notes as a `- [ ] B<n> — …` item of its own, because that list is what QA grades; if not, as with most
refactors, add an item saying it has no notes deliverable. **Named, or explicitly dismissed — never absent.**

If any behavior is intentionally unconstrained (safety-net-check Phase 3 decided the behavior is incidental and refactor is free to change it), list it separately so Dev and QA know not to defend it:

**Intentionally unconstrained (refactor may change):**

- <e.g. log line format>
- <e.g. internal field ordering in private types>

## Ablation

Dev fills this only if the branch's diff touches a `TEST_GLOBS` path (`scripts/config.sh`): what was broken, with any build step between it and the red, then the red line it gave. Otherwise leave it as it is.

Broken: <placeholder>
Red line: <placeholder>

## QA Verdict

QA fills this by [qa.md § Workflow: review pass / fail](../../.claude/roles/qa.md#workflow-review-pass--fail), step 4: one row per Behaviors-Preserved id above, plus `shadow-check`. The evidence kinds are the ones `kit_qa_evidence_kinds` reads (`scripts/lib/qa-gate.sh`).

| AC id | verdict | evidence kind | evidence pointer |
|---|---|---|---|
| B1 | `<PASS \| PASS_AC_CORRECTED \| FAIL_AC \| FAIL_REGRESSION \| HUMAN_NEEDED>` | `<placeholder>` | `<placeholder>` |
| B2 | `<placeholder>` | `<placeholder>` | `<placeholder>` |
| B3 | `<placeholder>` | `<placeholder>` | `<placeholder>` |
| shadow-check | — | — | `<assertions removed: none — or each removed or weakened assertion, with its replacement>` |

## Move Sequence

The ordered Fowler-style moves from refactor-planning Phase 3. Each move is one commit (or one tight cluster for horizontal sweeps), named for its Fowler primitive.

**Scope:** vertical | horizontal

1. **<Move primitive>** — <one-line description: what it touches>
2. **<Move primitive>** — <one-line description>
3. **<Move primitive>** — <one-line description>

If Dev disagrees with the order or the set, see the Refactor variation guidance in [.claude/roles/on-demand/dev-variations.md](../../.claude/roles/on-demand/dev-variations.md#refactor-variation).

## Safety-Net Assessment

The result of safety-net-check for this target. Restated here for Dev's convenience; full detail in the refactor pass doc.

- **Baseline tag:** `refactor-baseline-<UTC instant>` — `git reset --hard <tag>`, on the work branch, drops every move and every uncommitted edit: save them first (safety-net-check, Phase 4)
- **Tests covering this target:** see refactor pass doc § Target T<n>
- **Characterization tests added:** `<test name(s)>` — on `<trunk>` as of the baseline tag
- **Verdict:** SAFE TO PROCEED | PROCEED WITH CARVEOUT (see below)

If the verdict was PROCEED WITH CARVEOUT, the carveout scope is described in the refactor pass doc.

## Migration Plan (if applicable)

Only present if the planned moves touch public surface. Restate the migration sequence from migration-planning Phase 3 here, or link to the refactor pass doc if it is substantial.

- <Surface item> — <classification> — <plan summary>

If no public surface changes, delete this section.

## Out of Scope

What this issue does **not** touch. Often easier to list for refactors than for features — "everything outside the target module's blast radius" is the default.

- <out-of-scope item>
- <out-of-scope item>

## Dependencies

- **Code:** <e.g. "blocked by <PREFIX>-NNN (must land first)", "blocks <PREFIX>-NNN (the next target depends on this shape)">
- **Resource:** <e.g. "needs `<tool>` installed for verification — see PROJECT.md">

## Activity

`./scripts/move-issue.sh` appends a line for you on every move; append one by hand only when a
significant decision is logged elsewhere. Elsewhere is the decision register,
[`requirements/DECISIONS.md`](../../requirements/DECISIONS.md); cite its id as `[decision: D-NN]`.

The entry shape is the indented line below, an example and so not a bullet: copy it out.

    YYYY-MM-DD [<Role>] <the decision> [decision: D-NN]

- YYYY-MM-DD [Refactorer] Created in `todo/`. Refactor pass: `dev/refactor/<file>.md` § Target T<n>.
