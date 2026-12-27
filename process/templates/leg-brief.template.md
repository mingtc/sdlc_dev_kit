<!-- KIT-CLASS: KIT — the brief of a dispatched leg. The Orchestrator sends § The message; the leg reads the sections it names. -->
# Leg brief

## The message

Send this, every blank filled, and nothing else: QA is told nothing of Dev's reasons. A card with no id or title, or with no branch on a code path, is not dispatched.

```
Hat: <Dev | Refactorer | QA>, per <.claude/roles/dev.md | refactorer.md | qa.md>. Card: <PREFIX>-NNN, <title>. Trunk: <remote>/<trunk>.
Read process/templates/leg-brief.template.md § Every leg and § <Dev leg | QA leg | Park review>: they are your brief, with these values.
Path: <code, on branch <branch> | docs: straight to the trunk, no branch>
Round: <first | first again: a stopped attempt left <what> | fix: <each unmet AC and QA's notes, as written> | park fix: <what makes the park untrue, as written>>
Tier: <1 | 2 | 3>
Waits for: <none | each card it depends on>
Binding gates: <none, the suite is the bar | the gates>
Pinned output: <none | its paths | the rule in words>
Landing: <land on PASS: <why> | hold: <no sign-off recorded | the Orchestrator's look>>
Also: <none | live-resource rules, the spellings an unattended profile allows>
```

## Every leg

- You are a leaf worker: start no subagent and no session.
- Read AGENTS.md first, then your role doc and the card; of PROJECT.md the sections your role doc says.
- Targeted reads. Read no image and no binary, and take no screenshot: verify an artifact by hash, size or listing. Run no suite or build beyond the named gates.
- Hat: a sub-agent declares none, the seat's covers it; a separate session declares its own, in its own worktree.
- Every commit subject carries your role's prefix; no AI co-author trailer, no secrets file. The board moves only by `./scripts/move-issue.sh`; a slice (`<PREFIX>-NNN-sM`), by `./scripts/subtask.sh move`, with `--role`.
- The project's pinned output (goldens, snapshots, fixtures) does not move unless the card consents: a diff there is a bug in your change.
- Report: the outcome first, about 30 lines, pointers and not pasted output. Type each claim `observed`, `inferred` or `not_checked` (`process/MANUAL.md` § The leg-report contract) and say `children: none`. Then your section's fields by name; leave out one that does not apply.
- Last, unless you landed it, free the work branch, or the next leg cannot take it: `git switch --detach` in the checkout you were started in; a worktree you added, a Dev leaves on the branch for QA to review in, any other leg removes (`git worktree remove <path>`: it deletes what git ignores there, another worktree under its `.worktrees/` included, so look first).

## Dev leg

1. Each card in *Waits for*: its `→ qa_complete` commit is on the trunk and its file is in `progress/qa_complete/` or `progress/done/`. If not, stop as `blocked`, with the evidence.
2. First round: `./scripts/move-issue.sh <PREFIX>-NNN in_progress --role <hat> --note "Picked up."`, unless the card is already there. Code path, in your own working copy: `git switch --no-track -c <branch> <remote>/<trunk>` (the checkout you were started in); where an earlier round left the branch, `git switch <branch>`, never recreated; if a worktree holds it, work there. Docs path: commit on a fresh-pulled trunk and push; if the work needs a code path, stop as `blocked`: mis-scoped.
3. Fix round: the card in `in_progress/` (move it there from `dev_complete/`), the same branch, and exactly what the message quotes. Park fix: correct what it names and park again, or finish the work and hand off.
4. Your role doc's workflow, at the message's tier.
5. `./scripts/verify.sh` green, then `dev.md` steps 12 and 13: push the branch, move the card to `dev_complete`, land its Handoff to QA and the `progress.md` entry. Merge nothing.
6. A park (`dev.md` § Getting blocked) that leaves a branch: push it, and say in `## Blocker` why it stays.

Fields: `status` (`dev_complete` or `blocked`), `branch`, `summary` (what was built, the choices), `test_evidence` (the gate's result line as printed), `deviations`.

## QA leg

Judge the AC and the gates by `qa.md`; fix no code. Read an image only if the card or the message names it. The message's values bind:

1. Docs path: no branch; pull the trunk and review the commits the card cites. `./scripts/verify.sh` runs on either path.
2. A named binding gate is run: a green suite alone is no PASS.
3. Pinned output: `git diff <remote>/<trunk>...<branch> -- <its paths>` shows no change, or the rule in words holds on both sides of the change. Say which paths matched: a diff that matched none did NOT RUN, and reads like a clean one.
4. PASS: with `land on PASS`, `./scripts/finish-pr.sh <PREFIX>-NNN`; it is `landed` only if the script completed. Otherwise no `finish-pr.sh` and no merge by hand: the branch stays, the card stays in `dev_complete/`, `progress.md` says "verified, not landed: <the message's reason>", and `deferred` is a success. Docs path: `./scripts/move-issue.sh <PREFIX>-NNN qa_complete --role QA --note "<verdict>"`, `not_applicable`.
5. FAIL: the move back to `in_progress`, its note the unmet AC.

Fields: `verdict`, spelled as the card's table spells it: `PASS`, `PASS_AC_CORRECTED`, `FAIL_AC`, `FAIL_REGRESSION` or `HUMAN_NEEDED`; a PASS with nothing `observed` is no verdict. `landing` (`landed`, `deferred` or `not_applicable`), `ac_walk`, `gate_evidence`, `unmet_ac`, `post_merge_gate` (the word of the landing's `POST_MERGE_GATE:` line), `premise_refuted` (what the card assumed, what was measured, where), `notes`. A gate that could not run, or that this tree does not hold: `precondition_failure` names it, there is no `verdict`, and `landing` is `not_applicable`.

## Park review

Dev parked this card. Your one question: is the park TRUE? Whether to park was right is the PM's call, not yours. Each check with its evidence:

1. Placement: the card is in `progress/blocked/`, its Activity records the move, `./scripts/check-board.sh` is clean.
2. Findings: every claim the park rests on is backed by evidence, the cheap ones run again by you, and what is unmet is stated as unmet. A park that overclaims fails.
3. Residue: nothing half landed. A clean tree, no branch left unless the write-up says why, no partial edit to code the park does not own.
4. Contradiction: nothing the park claims is contradicted by the tree.
5. Gates: `./scripts/verify.sh` is green, and so are the card's binding gates.

PASS: leave the card in `blocked/`, land nothing, and record the review in `progress.md`. FAIL: move it to `in_progress` with what makes the park untrue; do not fix it or park it again.

Fields: `verdict` and `precondition_failure` as in § QA leg, `landing: not_applicable`, `park_walk` (each check), `gate_evidence`, `unmet`, `notes`.
