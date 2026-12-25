<!-- KIT-CLASS: KIT — PRD template. `<PREFIX>` and `<trunk>` below are NOTATION: the
     initializer does not rewrite this file, so a project's copy stays byte-identical to the kit's and an
     upgrade replaces it. The creating script writes the card's own id and dates; the prefix is
     `ISSUE_PREFIX` in scripts/config.sh and the trunk is the project's single trunk branch.
     Everything else in angle brackets is for the author to fill in — never leave one in a live
     issue; no script checks that you filled them. -->

<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — requirements/ — NOT to the directory it
     sits in: a link written for where the template sits is dead in every card. The self-test
     reads this line to know where to resolve from, so keep its shape; the mint strips this block. -->
---
id: PRD-NNN
#title note: write a " or \ inside the quotes as \" or \\
title: "<feature area name>"
status: draft           # draft | approved | completed | superseded
                        #   approved = the human said yes to this text, what you added to it included
                        #   completed = every story delivered (each reached
                        #   progress/qa_complete/) and its PRD reading taken; the PM
                        #   sets it (role doc § Session end checklist).
                        #   NOT progress/done/ — that shelf is reached only by a later
                        #   archive.sh sweep, so waiting for it would leave a fully
                        #   delivered PRD reading `approved` for as long as nobody archives.
owner: PM
created_at: YYYY-MM-DD
supersedes: []          # PRD IDs this replaces, if any
references: []          # other PRDs this depends on or relates to
pending_changes: []     # change tickets filed against this PRD and not yet landed (`new-issue.sh --changes-prd` adds
                        #   one; the ticket's own commit removes it by hand and adds its line under ## Changes)
superseded_in_part: []  # parts of THIS PRD a later ruling overturned — entries read
                        #   [<issue-id> → <section>], e.g. [<PREFIX>-356 → F2 § S3]
                        #   annotate IN THE SAME CHANGE as the ruling; orthogonal to status
                        #   (superseded in part is NOT status: superseded)
                        #   one pointer line at the section may echo an entry, restating nothing
                        #   the rule, and that line's shape: process/doctrine/supersession.md § A.2
---

# PRD-NNN — <feature area name>

## Context

One paragraph: the user, the situation, why now. Ground it in `PROJECT.md` where it applies — cite the section.

## Goals

Measurable. Early in a project most goals are binary ("users can X", "Y is visible in the demo"). Strategic items get a metric.

- <goal 1>
- <goal 2>

## Non-Goals

Explicit list of things this PRD does **not** cover. This is what protects Dev from scope creep and tells QA what NOT to flag.

- <non-goal 1>
- <non-goal 2>

## Features

A PRD groups one or more features. Each feature has a number (`F1`, `F2`, …) and one or more stories. Issues in `progress/` reference a story by its full id, `PRD-NNN-F1-S1`, the form their `stories:` frontmatter carries; every feature a card cites needs at least one story, a cross-cutting one included.

### F1 — <feature name>

One paragraph: what this feature does, at the level a stakeholder understands. No implementation detail.

#### Stories

Index of stories in F1. What a story requires stands in its Acceptance Criteria and nowhere else.

| ID | Story | Priority |
| --- | --- | --- |
| F1-S1 | As a <role>, I want to <action>, so that <outcome>. | P0 |
| F1-S2 | As a <role>, I want to … | P1 |

##### F1-S1 — <story title>

<!-- KIT-MODULES:story-fields — an add-on's per-story fields are placed here when the PRD is minted, and the mint removes this line either way. Leave it. -->
**Acceptance Criteria** — written so QA can verify each one independently. Given/When/Then, or a numbered checklist.

- [ ] AC1: <statement>
- [ ] AC2: <statement>

**Every example inside an AC cites its source, or is marked *illustrative and unverified*:** it is read as the
contract, not as decoration.

**Notes / open questions:** <anything Dev or QA needs to know that isn't in the AC>

##### F1-S2 — <story title>

(repeat the same shape)

### F2 — <next feature>

(repeat the feature block; PRDs commonly hold 1–5 features)

## Success Metrics

Early on, most items are binary (works / doesn't). Strategic items get a metric.

- <metric 1>
- <metric 2>

## Open Questions

Tagged with who needs to answer, and marked blocking vs informational.

- [ ] (PM) <question>
- [ ] (Dev) <question>
- [ ] (stakeholder) <question>

## Decision Log

**A CITATION LIST, not an authoring site.** Every fork that constrains this PRD is ruled **once**, in
the decision register ([`DECISIONS.md`](DECISIONS.md)), under a stable `D-NN` id. This section lists
the ones that govern this PRD, so a reader rebuilding the feature sees every governing fork without
hunting — and each row resolves into the register rather than restating it.

**Cite by id; never inline the ruling's text** — a copy here is a second authoring site. Whether a
ruling is a fork (rule it in the register, cite it here) or a fact (amend the PRD above), and the
citation marker's format, are in [`DECISIONS.md`](DECISIONS.md) § *Which decisions live HERE*.

- `[decision: D-NN]` — <the ruling's short title, as the register's heading spells it>

## Changes

One line per change ticket that landed on this PRD, newest last: `- YYYY-MM-DD <ticket-id> <sections>: <what changed>`.
The commit is derived, never typed (`process/MANUAL.md` § A PRD stays current); a ticket's `prd_at:` pins the commit it was checked against.

## References

- [PROJECT.md](../PROJECT.md) § <section>
- <linked PRDs, design docs, prior art>
