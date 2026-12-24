<!-- KIT-CLASS: KIT — subtask template (the Orchestrator's decomposition slice). `<PREFIX>` and `<trunk>` below are NOTATION: the
     initializer does not rewrite this file, so a project's copy stays byte-identical to the kit's and an
     upgrade replaces it. The creating script writes the card's own id and dates; the prefix is
     `ISSUE_PREFIX` in scripts/config.sh and the trunk is the project's single trunk branch.
     Everything else in angle brackets is for the author to fill in — never leave one in a live
     issue; the move to dev_complete refuses the template's own title and acceptance lines; nothing warns for a
     slice, and the only other blanks refused, at the move to qa_complete, are an acceptance
     criterion still numbered `AC<n>`, and the Ablation's and QA Verdict's where those sections require them.
     NO `blocks:` / `blocked_by:` in this frontmatter, by decision: a dependency outside the parent
     belongs on the PARENT, the unit the board dispatches; a slice that needs one is its own issue. -->

<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — progress/subtasks/<PREFIX>-NNN/<status>/ —
     four segments deep (scripts/subtask.sh's DEST_DIR), NOT the directory it sits in: a link written
     for where the template sits is dead in every card. The self-test reads this line to know where
     to resolve from, so keep its shape; the mint strips this block. -->
---
id: <PREFIX>-NNN-sM      # parent <PREFIX>-NNN + subtask index; does NOT consume the id stream
type: subtask
parent: <PREFIX>-NNN     # the PM-owned issue this decomposes
#title note: write a " or \ inside the quotes as \" or \\
title: "<one-line summary of this slice>"
size: S                  # subtasks should be S (≤1 session); if M+, re-slice
prd: PRD-NNN             # the parent's, unless --prd names another
prd_at:                  # the PRD commit the parent is checked against; `subtask.sh new` fills it
stories: [PRD-NNN-F1-S1] # the subset of the parent's stories this slice covers
branch: feature/<PREFIX>-NNN-sM-<slug>
pr: null   # forge PR/MR reference; stays null on the forge-agnostic path
created_at: YYYY-MM-DD
created_by: Orchestrator
forks: none              # or a bracketed list [D-NN, ...], one id per fork resolved while working this slice
---

# <PREFIX>-NNN-sM — <one-line summary>

> A **subtask** of `<parent card>`, on the board. It lives under
> `progress/subtasks/<PREFIX>-NNN/`, in the folder that is its status. The parent advances to
> `qa_complete/` only when every subtask has reached `qa_complete/` or been declined with its reason;
> the mover, the lander and the sweep refuse it otherwise. Move this card with `scripts/subtask.sh`, not `move-issue.sh`;
> land any other edit to it with `./scripts/register-commit.sh`, never on a work branch.

## Why this slice exists

One or two sentences: why the parent was decomposed and what boundary this slice owns.
PM does not curate subtasks — this is an implementation-level split, not a scope change.

## Acceptance Criteria (sliced from the parent)

The subset of the parent's AC this slice satisfies. Each independently QA-testable. The
parent's AC set is the **union** of all its subtasks' AC; no AC is dropped or invented here.

- [ ] AC<n> — from <story id> (parent AC<n>): <statement>

## Ablation

Dev fills this only if this slice's own diff (against its `branch:`) touches a `TEST_GLOBS` path (`scripts/config.sh`): what was broken, with any build step between it and the red, then the red line it gave. Otherwise leave it as it is.

Broken: <placeholder>
Red line: <placeholder>

## QA Verdict

QA fills this by [qa.md § Workflow: review pass / fail](../../../../.claude/roles/qa.md#workflow-review-pass--fail), step 4: one row per AC id above, plus `shadow-check`. The evidence kinds are the ones `kit_qa_evidence_kinds` reads (`scripts/lib/qa-gate.sh`).

| AC id | verdict | evidence kind | evidence pointer |
|---|---|---|---|
| AC<n> | `<PASS \| PASS_AC_CORRECTED \| FAIL_AC \| FAIL_REGRESSION \| HUMAN_NEEDED>` | `<placeholder>` | `<placeholder>` |
| shadow-check | — | — | `<assertions removed: none — or each removed or weakened assertion, with its replacement>` |

## Out of Scope

- What this slice defers to a sibling subtask (name it, e.g. "the mirror path → <PREFIX>-NNN-s2").

## Spec / Plan

- Plan: `dev/plans/YYYY-MM-DD-<PREFIX>-NNN-<slug>.md` § <slice>

## Activity

- YYYY-MM-DD [Orchestrator] Created under <PREFIX>-NNN — decomposition slice M.
