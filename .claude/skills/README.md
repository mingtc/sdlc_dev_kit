<!-- KIT-CLASS: KIT — the shipped skill inventory. Project-specific notes go in the adapter. -->
# Project Skills

This directory contains the **Claude Code skills the kit ships**, version-controlled with the
repo and organized into role-based skill sets — **PM**, **Dev**, **Refactorer** (QA ships none:
see below) — plus the standalone skills (`orchestrate`, `start`). Anyone who clones the repo gets them automatically:
Claude Code discovers skills in `.claude/skills/` and exposes them to the session.

How many? The directory listing is the count — `find .claude/skills -name SKILL.md | wc -l` —
and no digit is typed here on purpose: a count written in prose is right until the next skill is
added and silently wrong from then on (`process/doctrine/staleness.md` § C: *derive, date, or do
not state*).

The skill set is **stack-agnostic**. Nothing here assumes a language, a test runner, a build
tool or a forge. Where a skill needs a concrete command it says
`<the project's test command>` and expects the **project adapter** (`AGENTS.md`) and the
**project facts** (`PROJECT.md`) to supply the real one. The floor the kit's core **requires** is
**git + bash**; a module you enable (`process/MODULES.md`) places its own skills and may need more,
which its manifest states.

> **Optional extras sit above that floor, and each is deletable without loss.** They are
> named here, beside the floor, so that neither the claim nor its exceptions can travel alone.
>
> - `brainstorming`'s optional **visual companion** ships a small local server
>   (`brainstorming/scripts/server.cjs`) that needs **Node** to run. It is **opt-in per
>   question** — the skill works fully without it, and declining the companion costs you nothing.
> - The hygiene instruments under `scripts/hygiene/` are **Python 3, standard library only**, and
>   are **advisory, never a gate**: they run only by hand, no gate calls them, and
>   `process/hygiene-checklist.md` states every shape they look for in prose, so deleting the
>   directory costs only the measurements.
>
> If your project forbids either, say so in the adapter; the companion stays unused and the
> instruments are deleted.

## How skills work

Each subdirectory is one skill containing a `SKILL.md` (the entry point Claude loads). Skills
are surfaced to Claude by their `description:` frontmatter; Claude invokes them via the
`Skill` tool when a request matches. You can also invoke any skill explicitly by typing its
name as a slash command (e.g. `/test-driven-development`).

Some skills carry sibling files — prompt templates, reference tables, helper scripts. Those
are loaded on demand by the `SKILL.md` that owns them; they are not entry points.

### What a description costs, and the one rule it must meet

**A skill's BODY is lazy — its `description` is not.** The harness reads every skill's frontmatter to
build its menu and loads a body only when the skill is invoked, so the always-loaded price of this
whole directory is the descriptions; a body costs only from its first use (then it stays in context, so
keep it lean). That inverts the intuition, and it is why the rule below is about precision, not deletion.

**The rule: a description names a condition the reader can TEST, and names it first.** Read a
capability sentence first and the condition becomes optional; an instruction to load
*always* defeats the mechanism outright, because the body then arrives in every session whether the
work needs it or not.

**There is no exception.** Every description names a condition, including one for a skill about skill use itself: the
harness lists every description to a session already, so a bootstrap skill adds nothing a session could not read without
it, and what to do with a skill step that waits on a reply when nobody is watching is in the adapter's § Session start.
A skill that claims a carve-out has to show that a session could not apply it *without* having read it first.

**What the rule tests is not mechanically decidable, so it is a convention with a reader and not a
gate.** *Does this condition discriminate* has no pattern that decides it, and the tempting proxy —
matching the opening words — is measurably the wrong instrument. Derive it on this tree rather than
trusting the claim:

```
for f in .claude/skills/*/SKILL.md; do
  d=$(grep -m1 '^description:' "$f")
  case "$d" in *"Use when"*) ;; *) echo "opens otherwise: $f";; esac
done
```

The descriptions that fail that match name a **sharper** condition than the form asks for — a
specific prior step, a specific unit of work.
**A form check would flag the precise ones, and clear one that opens right and excludes nothing.** So the check is a
human reading each description and asking what it excludes; nothing in this kit gates it, and no
count of conforming descriptions is written here, because the set moves whenever a skill is added.

## Roles & skill inventory

### Dev — Engineering

| Skill | Purpose |
| --- | --- |
| [brainstorming](brainstorming/) | Use when HOW to build something is not yet settled — explore intent before implementing, and gate implementation until a design is approved |
| [writing-plans](writing-plans/) | Turn a spec into a written, TDD-shaped implementation plan |
| [executing-plans](executing-plans/) | Execute a plan INLINE — you run the tasks yourself, with review checkpoints |
| [subagent-driven-development](subagent-driven-development/) | Execute plans with independent tasks via subagents, two-stage review per task |
| [dispatching-parallel-agents](dispatching-parallel-agents/) | Fan out 2+ genuinely independent investigations to parallel agents |
| [test-driven-development](test-driven-development/) | The red-green-refactor loop for any feature or bugfix |
| [systematic-debugging](systematic-debugging/) | Root-cause-first debugging for bugs, test failures, unexpected behavior |
| [verification-before-completion](verification-before-completion/) | Prove work is done before claiming it is |
| [requesting-code-review](requesting-code-review/) | Request review at the right moment, with the right context |
| [receiving-code-review](receiving-code-review/) | Process review feedback rigorously, not performatively |
| [finishing-a-development-branch](finishing-a-development-branch/) | End completed work: push and hand off for review, preserve, or discard — it never lands the work itself |
| [using-git-worktrees](using-git-worktrees/) | Isolated workspaces for feature work and plan execution |

### PM — Product Management

| Skill | Purpose |
| --- | --- |
| [write-spec](write-spec/) | Draft a spec/PRD from a problem statement or feature idea |
| [product-brainstorming](product-brainstorming/) | Explore problem spaces and stress-test product ideas |

### QA — Quality Engineering (none shipped, by design)

QA's discipline in this kit is **not** packaged as a skill, and that is deliberate:

- **The verdict procedure** is the role doc — [`.claude/roles/qa.md`](../roles/qa.md): read the
  AC, run the project's declared gates, walk the AC line by line with evidence, PASS or FAIL.
- **Bug filing** is a script plus a template —
  [`.claude/templates/BUG.template.md`](../templates/BUG.template.md) and the board's
  `new-bug.sh`, not a skill.
- **The binding extra gate** — whatever the project declares beyond a green suite (a live
  round-trip, a smoke run against a real surface, a packaging check) — is named in the
  **adapter**, because only the project knows what it is.

A project that grows a rendered surface will want web-QA skills (accessibility audit, visual
regression). **The kit ships none** — source or author them, then give QA a table under § Roles & skill
inventory and add them to the QA role doc's skill list, in the same change.

### Refactorer — Code Health

The Refactorer role uses these post-milestone (or on refactor-baseline drift) to identify,
plan and safely schedule behavior-preserving improvements.

| Skill | Purpose |
| --- | --- |
| [refactor-audit](refactor-audit/) | Holistic codebase scan → prioritized refactor targets (HIGH / MED / LOW) |
| [refactor-planning](refactor-planning/) | Per target, design the Fowler-style move sequence (vertical or horizontal) |
| [safety-net-check](safety-net-check/) | Per target, verify coverage before any moves; add characterization tests; tag a baseline |
| [migration-planning](migration-planning/) | When a refactor touches public surface — coexistence → deprecation → sunset |

### Standalone

| Skill | Used by | Purpose |
| --- | --- | --- |
| [orchestrate](orchestrate/) | Orchestrator | Drive a set of issues through Dev → QA hands-off, dispatching legs that wear the Dev/QA hats. Implements [`.claude/roles/orchestrator.md`](../roles/orchestrator.md). |
| [start](start/) | Anyone, session open | The front door: checks the environment, looks for prior work, then either walks day one (`process/SEED.md`) or shows status and a menu of what this project's roles and skills can do next (an unattended launch, `KIT_UNATTENDED=1`, takes the next action or files the question through `scripts/ask.sh` instead of showing a menu). Routes to the kit's own authorities; duplicates none of them. |

## Not shipped: UI skills

The core ships no UI skill set: one with no UI to look at is dead weight that still shows up in every session's
skill menu. A module may bring its own ([`process/MODULES.md`](../../process/MODULES.md)).

## How to invoke a skill

- **Slash command (any session):** type the skill name, e.g. `/write-spec`,
  `/test-driven-development`, `/refactor-audit`. Claude loads that skill's `SKILL.md` and
  follows it. Works regardless of which role hat you are wearing.
- **From inside a role session:** the role docs in [`../roles/`](../roles/) name the skills
  each role uses. Start there for an end-to-end workflow in any role; the adapter (`AGENTS.md`) explains how
  to pick a hat.

## Provenance & licensing

**The table below is the record; this paragraph does not restate it.** **Record the real provenance of
every skill directory you keep, adopt or replace** — origin and license — in this section, and update it
in the same change as the skill. A skill whose origin nobody can name is a skill nobody can safely update,
and a license is settled by reading the upstream, never by assuming it is permissive.

**Why this is the thing that constrains the top-level LICENSE.** The kit's own content (the Refactorer
set and everything authored here) is free to carry whatever license this repository chooses; the PM set
carries its upstream's Apache-2.0 terms. The Dev set is upstream MIT code, carried under MIT's own terms, and that is the reason
the kit's top-level `LICENSE` is MIT rather than something else. **If the Dev set is ever removed
or replaced with kit-authored skills, this constraint goes with it** — the license choice should be
reconsidered at that point, not left standing on a reason that no longer applies.

**This table is also where a skill directory's CLASSIFICATION lives**, and that is a derivation, not
a filing convenience: updating a skill from upstream is a re-fetch that copies the folder over,
which **erases an in-file marker**, so a marker inside a vendored skill would be a classification
that disappears on the one operation the set is designed for. This table survives the copy because
it lives outside the directory being replaced.
([`../../process/EXTRACTION.md`](../../process/EXTRACTION.md) § The one file classification
convention states the rule; this is where the answer is.)

**How to read the `Class` column:** it applies to **every directory in the set**. A single skill that
departs from its set — one that has acquired your project's law, say — gets its own row saying so,
and that row is what a reader trusts. **The default is `KIT`**: a skill travels unedited.

**An authored-here skill's class is recorded HERE TOO, and NOT for the reason the vendored ones
have.** The carve-out in
[`../../process/EXTRACTION.md`](../../process/EXTRACTION.md) § The one file classification
convention is scoped to **vendored** directories, and its reason is the re-fetch: a marker inside a
folder that gets copied over from upstream is a classification that disappears on the one operation
the set is designed for. **Nobody re-fetches a skill authored here, so that reason does not reach
it** — and a reason that does not hold is worse than no reason, because the next reader extends it
further. The reason that *does* hold is this column's own scope: it is read **set-wide**, so a
directory it does not name is a directory whose class this table silently does not answer. A
`Class` column with holes in it cannot be read the way its first sentence says to read it.

**So an authored-here skill may ALSO carry an in-file `KIT-CLASS:` marker, and the carve-out does
not exempt it from one** — nothing erases it. Where a sheet does carry one the `Class` column says
so, the two must agree, and **the in-file marker is the one that was easier to forget**. Derive
which of them carry one rather than trusting this paragraph: `grep -rl 'KIT-CLASS' .claude/skills/`.

| Set | Origin | License | Class |
| --- | --- | --- | --- |
| Dev | **Adopted from a public collection — the upstream "superpowers" collection, `https://github.com/obra/superpowers`.** Its link also survives in `brainstorming/scripts/frame-template.html`, kept there deliberately as provenance | **MIT, Copyright (c) 2025 Jesse Vincent** — confirmed 2026-10-02 by reading the upstream `LICENSE` file directly | `KIT` |
| PM | **Adapted from Anthropic's `knowledge-work-plugins`, `https://github.com/anthropics/knowledge-work-plugins`** (its product-management plugin's `write-spec` and `product-brainstorming`). Each directory's `NOTICE` names the upstream file and says what this kit changed | **Apache-2.0** — confirmed 2026-11-24 by reading the upstream `LICENSE` file directly; a copy is in each directory | `MIXED` — carries this kit's PRD template wiring, story ids and `AC<n>` ids (`write-spec`) and its capture route (`product-brainstorming`), `write-spec` groups stories by feature and ranks by P0/P1/P2 alone, and has no connected-tools step (its `argument-hint` key is Claude Code's own and is kept); a blind re-copy erases them |
| Refactorer | Authored for this kit | Same as this repo | `KIT` |
| `orchestrate` | Authored for this kit | Same as this repo | `KIT` — and marked in-file |
| `start` | Authored for this kit | Same as this repo | `KIT` |
| `finishing-a-development-branch` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — carries THIS kit's landing law (the landing script, the Dev role doc); on a card it takes Option 1 without asking, and its closing lists of mistakes and red flags are cut because its steps say the same; a blind re-copy erases it |
| `requesting-code-review` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — its mandatory-review trigger and the reviewer's verdict field say "hand off", not "merge", because the Dev does not land (`process/MANUAL.md` § The Dev → QA handoff); and a leaf worker self-reviews and reports an independent review owed; and its worked example shows the kit's plan filename; a blind re-copy erases it |
| `subagent-driven-development` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — its worked example says "ready to hand off", not "ready to merge", for the same reason, and its Advantages line says implementers are isolated, not parallel-safe, because they run one at a time; its worked example shows the kit's plan filename; its model rule cites this kit's ladder and ceiling, and its implementer prompt gives the commit's role tag; a blind re-copy erases them |
| `using-git-worktrees` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — setup commands demoted to named examples, an external-directory note, the branch taken from the card's `branch:` and cut from the trunk, and the Dev role's worktree rule as the declared preference, and its steps numbered consecutively (setup is Step 2), and its closing lists of mistakes and red flags cut because its steps say the same; a blind re-copy erases it |
| `brainstorming` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — saves the approved design under `dev/specs/`, and its description is the kit's "how to build it is not yet settled" wording, and its gate cites the Dev role doc for when to skip it, with no "too simple" section; its closing instruction names no skill this kit does not ship; its visual companion keeps sessions under `.brainstorm/` and its `stop-server.sh` takes a defined `$SESSION_DIR`, removes `server-info`, writes `server-stopped` and deletes a session directory only when its path starts `/tmp/`, holds no `..` and resolves under `/tmp`, or it is a `brainstorm.*` directory under `$TMPDIR` by the same tests; its server admits a WebSocket only with the per-session token and, from a browser, its own origin; an unnamed session gets an owner-only `mktemp -d` directory; and it reads a zombie server (state `Z` in `ps -o stat=`) as gone in `stop-server.sh`'s `alive` and a zombie owner as exited in `server.cjs`'s `ownerAlive`, and `start-server.sh --foreground` runs the server by `exec` so the pid it records is the server's; a blind re-copy erases it |
| `executing-plans` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — its description draws the INLINE-versus-delegated line against `subagent-driven-development`; a blind re-copy erases it |
| `writing-plans` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — saves plans under this kit's id-keyed name, and states that its code blocks are neutral pseudocode to be written in the project's language; a blind re-copy erases both |
| `systematic-debugging` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — its `find-polluter.sh` takes its runner from `TEST_CMD`, refuses a clean result over zero matched files, a pre-existing path or a `TEST_CMD` that is not a runnable command, and runs each matched path whole; its body carries a paragraph making an environment-behaviour finding a hypothesis until an off-environment control has run; a blind re-copy erases it |
| `test-driven-development` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — carries a language-agnostic note over its Good/Bad snippets and `<the project's single-file test command>` in place of one runner's command, and names the Dev role doc as the home of this kit's TDD exception rule, in place of the upstream's list and its "Refactoring" line; a blind re-copy erases them |
| `receiving-code-review` | Dev set, upstream | MIT (as the Dev set) | `MIXED` — the review-thread reply command is demoted to a named example; a blind re-copy erases it |
| `<a skill that departs from its set>` | `<fill in>` | `<fill in>` | `<MIXED\|PROJECT, and why>` |

**THE ORIGIN COLUMN IS THE KIT'S OWN RECORD, NOT A BLANK FOR YOU. The only row here you fill is the
last one**, the shape row for a skill of yours that departs from its set.

**A `<fill in>` that survives into a shipped table is worth suspecting generally:** it means either
nobody knew, or nobody moved the answer to where it is looked up, and those want opposite fixes.

**A vendored body keeps its upstream incident narratives, dates and counts unedited**, and is exempt from the rules that strip situational histories and census numbers from kit text: the same re-copy would erase an edit, and the upstream text is not this kit's to rewrite. That covers the example script `condition-based-waiting-example.ts` and its import of a module no adopter has.

When updating a skill from upstream, re-fetch the source and copy the folder over the
existing skill, then **diff before committing** — local hardening lives in these files and a
blind overwrite silently discards it.

**One class of hardening the diff will show, and it is not drift.** Where an upstream skill states
an instruction in one tool's or one forge's command, this kit keeps the instruction and demotes the
command to a named example — the setup commands in `using-git-worktrees`, the review-thread reply
in `receiving-code-review`. **Every other local change is in its row of the table above, and the diff will
show those too. Read every diff hunk on its own** — the demoted command is the one easiest to mistake for
drift, not the only one you will meet. A re-copy that restores the single-command form has not updated the
skill, it has re-narrowed it, and it breaks the claim this file opens with: *nothing here assumes a
language, a test runner, a build tool or a forge.* Carry the upstream's substance into the local
wording, never the reverse.
