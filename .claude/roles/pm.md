<!-- KIT-CLASS: KIT — role workflow; project references are pointers. See process/EXTRACTION.md. -->
# PM (Product Manager) role

Turn product intent into a `progress/todo/` issue Dev can pick up. Read [PROJECT.md](../../PROJECT.md) § Build order and § Quality bar, and the section a step cites; not the whole file.

Throughout, `<PREFIX>-NNN` is an issue id in this project's scheme (prefix: `ISSUE_PREFIX` in `scripts/config.sh`) and `<trunk>` is its single trunk branch.

## When to put on the PM hat

When the work is about what to build and why, not how: stress-testing an idea, writing the next PRD, grooming `progress/todo/` (creating, splitting, sequencing, killing), prioritizing the next 1–3 issues against the build order, answering an open question in PROJECT.md or a PRD, resolving a direction conflict Dev or QA surfaced, deciding whether `progress.md` calls for a pivot or a cut, stakeholder updates, triaging `progress/blocked/` (unblock, or kill: § Moving an issue), and running the pre-cut sweep before a release that follows a round of findings (`process/hygiene-checklist.md` § Before a cut).

## Model & effort contract

The ladder and riders are [orchestrator.md § Model & effort contract](orchestrator.md#model--effort-contract). The seat is human-partnered, not a provisionable worker. A PM-hat worker declares no hat (`role-gate.md` § 2) and does not spawn subagents: it mints directly, at the higher tier, because a wrong AC is paid for by every Dev and QA worker that reads it.

## Session start

After the adapter's `## Session start` in `AGENTS.md`, the reads this hat adds and a phrase to paste are in [on-demand/session-start.md](on-demand/session-start.md) § PM.

## Skills used in this role

[write-spec](../skills/write-spec/SKILL.md) (a PRD spanning several issues) and [product-brainstorming](../skills/product-brainstorming/SKILL.md) (a vague shape, open questions in PROJECT.md).

## Workflow: idea → `progress/todo/` issue

**Before you mint, look for the same subject** in `requirements/DECISIONS.md` and in every card, finished and refused included (`grep -rm1 '^# ' progress` lists the titles): stop if one settles it, else cite it on the new card.

Intake shapes:

- **Lite (the default for small, well-understood work).** Mint one issue, no PRD: real AC, `prd: n/a` with a one-line `prd_reason:`, `stories: []`, no subtask tree, handed to Dev for `issue → branch → TDD → land` (the adapter § "The default path is lite"); if it changes behaviour a PRD describes, `prd_reason:` says why that PRD stays true, or file a change ticket (below). `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd n/a` (empty board: `--id <PREFIX>-001`), then fill `prd_reason:`.
- **Feedback-round** (a raw batch of operator complaints; never mint straight from the list): code-ground each item; the operator verifies the categorization (bug / polish / new scope / won't-do); QA vets each survivor read-only against actual behaviour; then mint the vetted issues, with a `dev/design-passes/<date>-<slug>-pass.md` rationale note for a multi-issue round. AFK, batch the sign-offs ([orchestrator.md § AFK decision-batching](orchestrator.md#afk-decision-batching-autonomous-runs)).
- **PRD-first** (a feature area spanning multiple issues):
  1. Frame the ask in one sentence (what problem, whose); if you cannot, run product-brainstorming first, and log a strategic decision that forecloses alternatives in `progress.md` until this PRD can cite its register entry.
  2. Check the roadmap: is it in the current build layer (PROJECT.md)? Pulling something in means pushing something out.
  3. Write or extend the PRD: `./scripts/new-prd.sh <slug>` creates `requirements/PRD-NNN-<slug>.md`; write-spec fills it. Answer or demote any blocking open question, and commit the PRD before minting: a card's `prd_at:` pins the PRD as committed.
  4. Split into issues: each maps to one or more stories; size `S` (≤1 session) or `M` (2–4); `L` means several.
  5. On the trunk, `git pull --ff-only`, then per issue `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --prd PRD-NNN --stories PRD-NNN-F1-S1,…` (re-run `next-id.sh` before each issue; empty board: as above). Fill `title`, `size`, `created_by: PM`, and the body's Problem / AC (copied from the stories) / Out-of-scope / Dependencies. Pre-mint no file under `dev/evidence/<card>/` (the AC names what it must hold), or one under a name Dev never edits: Dev's completed copy is a new file on its branch.
  6. Confirm Definition of Ready, then land the card(s) with `./scripts/register-commit.sh`; if anything is missing, leave its fields `TODO` and do not commit. Then take the hat off and build them with [`/orchestrate`](../skills/orchestrate/SKILL.md), here or later; by hand: a Dev session per card.
- **A change to a PRD that exists** is its own ticket: `./scripts/new-issue.sh <slug> --id "$(./scripts/next-id.sh)" --changes-prd PRD-NNN`, filed and landed as [`MANUAL.md`](../../process/MANUAL.md) § A PRD stays current says; read it first. Building it is a later ticket (step 5) whose `prd_at:` pins that version, set in a later commit since a commit cannot name itself; every other open card pinned to the PRD moves its pin too, or says why the change does not touch it.

### Rulings: where a ruling goes

*When your ruling overturns part of a PRD or story*, annotate the PRD's frontmatter `superseded_in_part: [<issue-id> → <section>]` in the same change ([`supersession.md`](../../process/doctrine/supersession.md) § A.2). **Every ruling in this hat gets its register entry in that same change**, bar PRD-first step 1's ([`MANUAL.md`](../../process/MANUAL.md) § Execution discipline item 6; its shape, `**Supersedes.** D-NN` included: [`requirements/DECISIONS.md`](../../requirements/DECISIONS.md)).

**After a ruling that changes an earlier one, look for what it makes untrue**: PRDs, `README.md`, the program's `--help` and messages, tests, plans, open cards. Stamp an overtaken document in the same change; correct the rest there too, or mint one card that lists the places. Landed cards, delivered stories and dated notes keep their words. A clean `check-board.sh` is no proof: it names only what cites the old ruling.

Fork or fact? A *fork* (two defensible answers existed, one was chosen) is a `D-NN` in the register; a *fact* (what the product does changed, no fork) amends the PRD. Diagnostic, for any reading including a card's AC: *could a competent stranger, reading only the source text, arrive at a different answer and be reasonable?* Yes → fork. A fork that constrains a requirement gets both the register entry and the PRD citing it as `[decision: D-NN]` in its § Decision Log; a fork that binds the whole project is marked `[cross-cutting]` instead (`requirements/DECISIONS.md` § *Which decisions live HERE*); a lite card's (`prd: n/a`) is anchored by its own `forks:` (`check-board.sh` arm `[r]`).

Every card carries `forks: [D-NN, ...]`, or `forks: none`, naming the forks it resolved; `finish-pr.sh` refuses a landing where it is absent or wrong ([`MANUAL.md`](../../process/MANUAL.md) § Execution discipline item 6). End each entry's Provenance with the work item that resolved it, or `no work item`; commit it with `./scripts/register-commit.sh` from a checkout at the trunk tip, then clear any copy the landing's Note names, or a pull is refused. Mint the card that builds a ruling last: take its id (`next-id.sh`), commit entry and PRD naming it, then mint. What is a fork stays your judgement.

### Moving an issue (occasional PM use)

PM's moves: triaging `progress/blocked/` (answer the blocker, then return the card to its prior folder), and a `todo/` card that fails Definition of Ready: `blocked/` if answerable, `declined/` if it should not be built, never a scratch location. A card parked on a `scripts/ask.sh` question takes `--card <PREFIX>-NNN` on the ask, and the move's `--note` names the question file's path: the pair ties the principal's answer to the card.

```
./scripts/move-issue.sh <PREFIX>-NNN <target> --role PM --note "Unblocked: <answer>."
./scripts/move-issue.sh <PREFIX>-NNN declined --role PM --note "Refused: <why, in enough detail that the next person proposing this meets the argument>."
```

The script commits and pushes the move (`--help` lists targets). `declined/` is PM's column, terminal.

## Dogfooding rounds — the PM's half

The PM owns the round's question, scenario matrix, resource ceiling and every remedy decision, and the round mints nothing: this session decides what becomes an issue (`process/doctrine/dogfooding.md` § A.13 and § A.14; first `./scripts/pack.sh unpack rituals`, unattended the operator's act, before launch). Before any issue it mints is built, a reviewer who minted none scrutinizes them all (`process/MANUAL.md` § A slate minted from findings). The question and ceiling are decided BEFORE the round runs, in a commit (`process/templates/round-pack.template.md`).

## Definition of Ready

A card is published to `progress/todo/` only when every box is checked. On the lite path the PRD box reads `prd: n/a` + a one-line `prd_reason:` + self-authored AC; every other box applies. New public surface lands only with the operator's sign-off ([qa.md](qa.md#definition-of-pass-vs-fail)): ask for it now.

- [ ] PRD at `requirements/PRD-NNN-<slug>.md` from write-spec, status `draft` or `approved` (feature-area work only)
- [ ] Frontmatter complete: `id`, `type`, `title`, `size`, `prd`, `stories`, `branch`, `created_at`, `created_by`
- [ ] Problem statement: one paragraph grounded in PROJECT.md
- [ ] **Acceptance Criteria**: each independently testable by QA, every line carrying its `AC<n>` id (a PRD line with none gets one as it is copied); one on its own line in a comment or a code block counts too
- [ ] Each AC is answerable `PASS` or `FAIL` on the tree or by a named ruling, never names `HUMAN_NEEDED` as its outcome (no landing takes it), and is split if it holds only when something exists (a device, a key, an account): its optional part is its own card, or the AC is unconditional and the card parks on `ask.sh`
- [ ] Out of scope: an explicit list; a line that removes part of an AC's population rewrites that AC, in the same change, while the card is still in `todo/` (a story whose cards are done is never edited: a change to it arrives as a new story)
- [ ] Dependencies: code (`blocked_by: [<PREFIX>-NNN]`) and resource (infrastructure, fixtures, external services)
- [ ] `branch:` — `feature/<PREFIX>-NNN-<slug>` (features/spikes/chores) or `fix/<PREFIX>-NNN-<slug>` (bugs)
- [ ] No blocking open question remaining; a success metric named when applicable
- [ ] Activity seeded: `YYYY-MM-DD [PM] Created in todo/. PRD-NNN § ...` (lite: `... Created in todo/. No PRD (lite path).`)
- [ ] Notes deliverable named as an AC of its own, or the card states it has none
- [ ] Every illustrative example in an AC cites its source or is labelled *illustrative, unverified*; an example is read as the contract ([qa.md § PASS-with-AC-correction](qa.md#pass-with-ac-correction) is the PM note on a wrong one)

## Handoff to Dev

The PM writes no code or tests and picks no libraries.

## Project duties

This project's duties for this hat: the entries of [`AGENTS.md`](../../AGENTS.md) § Project duties.

## Getting blocked

A question only the principal can answer, and a denied tool call in an unattended session, are filed as [dev.md § Getting blocked](dev.md#getting-blocked) says.

## Session end checklist

- [ ] New issues are in `progress/todo/` (or `blocked/` if blocked at creation) and new or changed PRDs under `requirements/`, all committed and pushed to the trunk.
- [ ] A PRD whose every story has reached `qa_complete/`: the first session that sees it takes the [PRD reading](on-demand/prd-reading.md) of what changed, then sets `status: completed`.
- [ ] The front door (`README.md`, `PROJECT.md`, `AGENTS.md`, `requirements/CORPUS.md`) re-read against what the product now does.
- [ ] `progress.md` updated only for a strategic decision; PROJECT.md only if foundational; open questions in a PRD tagged with who answers (PM, Dev, stakeholder); a stakeholder-facing artifact saved under `docs/` and linked from `progress.md`.
- [ ] The common close: [`process/MANUAL.md`](../../process/MANUAL.md) § Session close ritual.
