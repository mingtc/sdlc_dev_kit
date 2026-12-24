<!-- KIT-CLASS: KIT — issue template. `<PREFIX>` and `<trunk>` below are NOTATION: the
     initializer does not rewrite this file, so a project's copy stays byte-identical to the kit's and an
     upgrade replaces it. The creating script writes the card's own id and dates; the prefix is
     `ISSUE_PREFIX` in scripts/config.sh and the trunk is the project's single trunk branch.
     Everything else in angle brackets is for the author to fill in — never leave one in a live
     issue: the move to dev_complete and the landing refuse the template's own title and acceptance lines, and the
     Ablation's and QA Verdict's blanks are refused where those sections require them; any other blank only warns.
     RULE-COPIES:BEGIN — deliberate copies of the Acceptance Criteria's test-or-justify rule; the self-test holds them.
     key: has a passing test, or a documented justification in progress.md for why it cannot be automated
     copies: .claude/roles/dev.md .claude/workflows/wave-runner.js .claude/workflows/tranche-runner.js
     RULE-COPIES:END -->

<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — progress/todo/ — NOT to the directory it
     sits in: a link written for where the template sits is dead in every card. The self-test
     reads this line to know where to resolve from, so keep its shape; the mint strips this block. -->
---
id: <PREFIX>-NNN
type: feature            # feature | spike | chore
#title note: write a " or \ inside the quotes as \" or \\
title: "<one-line summary>"
size: M                  # S (≤1 session) | M (2–4 sessions) | L (split it — scripts/subtask.sh)
prd: PRD-NNN             # or n/a on the lite path (`process/MANUAL.md` § The default path is lite); then fill prd_reason
prd_at:                  # the PRD's commit these ACs are checked against; the creating script fills it, blank on the lite path
prd_reason:              # with prd: n/a only — ONE line: why no PRD covers this work
stories: [PRD-NNN-F1-S1] # one or more story IDs from the PRD; [] on the lite path
branch: feature/<PREFIX>-NNN-<slug>
pr: null   # forge PR/MR reference; stays null on the forge-agnostic path
created_at: YYYY-MM-DD
created_by: PM
blocks: []               # other <PREFIX>-NNN this issue blocks; each names this one in its blocked_by
blocked_by: []           # other <PREFIX>-NNN blocking this issue
forks: none              # or a bracketed list [D-NN, ...], one id per fork resolved while working this card
---

# <PREFIX>-NNN — <one-line summary>

> **Status** is the folder this file is in (a folder under `progress/`; `./scripts/move-issue.sh --help` prints them). Move the file with **`./scripts/move-issue.sh`** — never by hand (`process/contracts/board-mover.md`: *"Only the mover moves it"*, and every move is published to the trunk as its own commit). Do not duplicate status into frontmatter. The card is the trunk's: land an edit to it with `./scripts/register-commit.sh`, never on a work branch.

## References

- **PRD:** [PRD-NNN](../../requirements/PRD-NNN-<slug>.md) — stories <story ids>
- **PROJECT.md:** § <section that gives context>

## Problem

One paragraph: what this issue solves and why it exists. Distilled from the PRD stories above — not a copy-paste of the entire PRD.

## Acceptance Criteria

Copied from the PRD stories listed in frontmatter (or authored here on the lite path); a PRD line that has no id gets its `AC<n>` id as it is copied. Each must be independently verifiable by QA. **This text is frozen once the card leaves `todo/`:** a later change to an AC needs a decision citation on that bullet (`process/MANUAL.md` § Execution discipline, item 6), and so does a removal, on an Activity line naming the AC, or on the bullet kept struck through (`- [ ] ~~AC3 — …~~ [decision: D-NN]`). Every checklist line here is `- [ ] <id> — <text>` (a colon for the dash is accepted), one distinct id per line, the id not followed by `-` and a letter or digit; a line of another shape is never graded and is refused (a bullet struck through completely, recording a removal, excepted). Before `dev_complete` every AC has a passing test, or a documented justification in `progress.md` for why it cannot be automated; one whose deliverable is prose describing code behaviour needs, for each behavioural claim, a test or a `file:line` QA can check it against.

- [ ] AC1 — from <story id>: <statement>
- [ ] AC2 — from <story id>: <statement>
- [ ] AC3 — from <story id>: <statement>

**Every example inside an AC cites its source, or is marked *illustrative and unverified*:** it is read as the
contract, not as decoration.

**Notes deliverable.** If a consumer can see this change, name its release-notes or changelog entries as an AC of
its own, because an AC list is what QA grades; if not, add an AC saying it has no notes deliverable.
**Named, or explicitly dismissed — never absent.**

## Ablation

Dev fills this only if the branch's diff touches a `TEST_GLOBS` path (`scripts/config.sh`): what was broken, with any build step between it and the red, then the red line it gave. Otherwise leave it as it is.

Broken: <placeholder>
Red line: <placeholder>

## QA Verdict

QA fills this by [qa.md § Workflow: review pass / fail](../../.claude/roles/qa.md#workflow-review-pass--fail), step 4: one row per AC id above, plus `shadow-check`. The evidence kinds are the ones `kit_qa_evidence_kinds` reads (`scripts/lib/qa-gate.sh`).

| AC id | verdict | evidence kind | evidence pointer |
|---|---|---|---|
| AC1 | `<PASS \| PASS_AC_CORRECTED \| FAIL_AC \| FAIL_REGRESSION \| HUMAN_NEEDED>` | `<placeholder>` | `<placeholder>` |
| AC2 | `<placeholder>` | `<placeholder>` | `<placeholder>` |
| AC3 | `<placeholder>` | `<placeholder>` | `<placeholder>` |
| shadow-check | — | — | `<assertions removed: none — or each removed or weakened assertion, with its replacement>` |

## Out of Scope

What this issue does **not** touch — derived from the PRD's Non-Goals plus anything this issue defers to a follow-up. Telling QA what NOT to flag prevents false-FAIL reviews.

- <out-of-scope item>
- <out-of-scope item>

## Dependencies

- **Code:** <e.g. "blocks <PREFIX>-NNN (<the dependent work>)">
- **Resource:** <e.g. "needs credentials for the project's live gate", "needs a fixture that does not exist yet">

## Spec / Plan

Filled in by Dev. Empty when PM hands off.

- Engineering design (from [brainstorming](../../.claude/skills/brainstorming/SKILL.md)): `dev/specs/<date>-<topic>-design.md`
- Plan (from [writing-plans](../../.claude/skills/writing-plans/SKILL.md)): `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md`

## Activity

`./scripts/move-issue.sh` appends a line for you on every move; append one by hand only when a
significant decision is logged elsewhere. Elsewhere is the decision register,
[`requirements/DECISIONS.md`](../../requirements/DECISIONS.md); cite its id as `[decision: D-NN]`. Which
rulings earn an entry is its § *Which decisions live HERE*; *when* is
[`process/MANUAL.md`](../../process/MANUAL.md) § Execution discipline item 6.

The entry shape is the indented line below, an example and so not a bullet: copy it out.

    YYYY-MM-DD [<Role>] <the decision> [decision: D-NN]

- YYYY-MM-DD [PM] Created in `todo/`. PRD-NNN, stories <story ids>.
