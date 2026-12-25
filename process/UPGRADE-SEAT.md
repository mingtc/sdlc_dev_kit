<!-- KIT-CLASS: KIT — the upgrade-only seat: the brief a project's owner hands to one agent session that applies a newer kit. -->
# UPGRADE-SEAT — the brief for the seat that applies a kit upgrade

**Adopter: hand this file to one dispatched session, with the path to the new release's zip** (it
stands for `<path to the new release's zip>` in the first section; the seat fills `<your role>` and
`<version>` itself). It is written in the owner's voice because the upgrade changes files that govern
the agent that applies it, and an agent will not edit its own instructions on a relayed message. Read from here on as the owner speaking to the seat.

## Your job, and its authority

I own this project. Bring its process folder up to the release at `<path to the new release's zip>`.
**This is your only job:** start, continue or pick up nothing else until it is done or you are blocked
on something only a person can answer.

**An upgrade is my act, as the operator.** It runs attended, or under the project's normal
`.claude/settings.json`, and never under the unattended profile
(`.claude/settings.unattended.json.example`, or a copy of it): that profile denies calls the steps below
make (`kit-upgrade.sh`, `scripts/test/run.sh`, `pack.sh`), so the upgrade would stall on them.

The upgrade is authorised in full, including replacing the instructions file that governs you
(`AGENTS.md`, or `CLAUDE.md` when the project's adapter still has that name) if the checklist calls for
it. Do not stop to confirm that part.

**Record the authority once, before you stage anything.**
- I handed you this file in this session: that is the authority. Write one line in your handoff naming
  who gave it and when.
- It reached you any other way (another agent, a queue, a note): ask the human, or the project's
  `principal:` in [`PROJECT.md`](../PROJECT.md) § Who answers when nobody is watching. Attended, ask in
  the session. Unattended:
  `./scripts/ask.sh --role <your role> "Authorise the upgrade to <version>, including the instructions file?" --default "stage and verify only: do not land and do not touch the instructions file"`.
  Under that default, land only the handoff: stage in the worktree (step 1 creates it, step 2 stages), work the
  checklist except moving the instructions file, run the self-test, then write the handoff, land it so
  the next session reads it, and stop. Do not land the upgrade on the default.

## The steps

**Landing, in steps 2, 3, 6 and 7.** Commit nothing in the worktree: its branch is not the trunk, and
once the project declares `CODE_GLOBS` the commit guard refuses a metadata-only commit there. Land each
batch on the trunk by the guard's own route, from the worktree, then bring the worktree back to the
trunk tip:

```sh
./scripts/register-commit.sh --role <your role> --message "<what this landing is>" --delete \
  $(git status --porcelain --untracked-files=all --no-renames | cut -c4-) &&
  git add -A && git merge -q --ff-only <remote>/<trunk> && git reset -q
```

`<remote>` is the project's publication remote: `KWT_REMOTE`, default `origin`.

The merge brings the worktree to the trunk tip and takes another seat's additions, deletions and edits with it; the reset
then leaves what you have not landed (code you land by the project's code route) pending as it was. A refused landing
stops the chain: fix what it names and run the chain again. A refused merge means another seat changed a path you still
hold: the landing is done, so bring that path's trunk copy in (`git checkout <remote>/<trunk> -- <path>`), re-apply your
change, and run the merge and the reset again.

The first command lands exactly the paths `git status` lists, with git's own quoting (name a path
with a space or an odd byte yourself; `--delete` lands each file the upgrade removed, which the command refuses without it), and never `.kit/`: a hat file is never committed, and at the
first landing the project's own commit hook may be the old copy, which does not refuse it. The `--message` follows the project's commit conventions. The command does not filter `CODE_GLOBS`: a path it matches is code, so replace the `$(…)` with the
paths that are not, and land the code by the project's code route. Make few landings: the staged
tree and checklist (step 2), the marked checklist (step 3), the archive (step 6), the handoff (step 7).

1. **Declare your hat in the main checkout this session started in** (`.kit/session-role`, one line
   `<Role> <scope>`: `Dev`, unless the project says otherwise; [`contracts/role-gate.md`](contracts/role-gate.md)). The editor gate reads only that
   checkout: a hat written only in the worktree refuses your first edit there. Then **stage in a
   worktree inside the project**, off the trunk, under `.claude/worktrees/` (a path outside the project
   is gated by the harness):
   `git worktree add -b chore/kit-upgrade-<version> .claude/worktrees/kit-upgrade <trunk>`.
   Do all of the work there; first run the project's `POST_MERGE_PREP` (`scripts/config.sh`) in it, if it declares one, or its tests lack their packages.
2. **Run the new release's copy, from outside the project:**
   `unzip -q <zip> -d <scratch outside the project> && <scratch>/scripts/kit-upgrade.sh --into <the worktree>`.
   It takes what the project never changed, stages the rest, writes `process/UPGRADE-CHECKLIST.md` and
   commits nothing. Land its output. (A run whose only work is a module's record stops after writing it: no checklist, so skip steps 3 and 4's `--finish`, and step 6's archive; [`contracts/kit-upgrade.md`](contracts/kit-upgrade.md) § 2.)
3. **Work the checklist item by item**, mark each `- [x]` as it is done (`- [k]`: a merge file you keep unchanged), and land the marks once every
   item is marked, or when you stop short, so the next session reads them. An item that tells you to
   rename or replace a file that governs you is covered by the authority above.
   Git can do a merge item as a three-way merge: [`KIT-RELEASE-NOTES.md`](KIT-RELEASE-NOTES.md) § Or let git do step 3, "One merge item".
   Mark an **Action required** item only when its work is done, never to get past its `Verify:` line
   (`--finish` runs it against the tree: [`contracts/kit-upgrade.md`](contracts/kit-upgrade.md) § 7). An item you cannot apply as written is a `K-NN` in
   `process/KIT-FEEDBACK.md` (kit feedback is off if `PROJECT.md` says so); an item blocked on the
   project's own decision is a card on its board.
   **One kind is different: an act only a person can do,** which is turning the agent's hooks on, or changing a file your
   harness refused to let you write (you tried and were refused; never a guess). What you can do yourself is never one. Try no
   other route, and do the rest first. If the act is still open then, put it on a card in `blocked/` that says what the person
   does and what the next session does after, name the card in the handoff, mark the item, and finish. An owner's recorded no
   to the hooks needs no card. The item's `Verify:` line still runs: one that fails until the person has acted keeps the
   upgrade open (§ If you are stopped).
4. **Verify the kit's side, in the worktree:** `./scripts/test/run.sh`, which runs the install smoke alone unless
   `./scripts/pack.sh unpack --all` ran first (then `./scripts/pack.sh remove <name>` before the landing for each pack you do not keep, so what that
   unpack wrote is not committed; `remove` keeps a member the project already committed). The full run is longer than one tool call,
   and on a busy machine so is the short one: run it in the background and wait for it to finish inside the same turn.
   Run nothing else in this worktree meanwhile, step 5's `verify.sh` included: a file or record written there fails the
   run (`case_isolation`). Never end the turn on a
   statement while it runs, since a headless session's exit stops its background work. Put its tally in
   the handoff; a run started in the background skips the signalled-cut case's HUP leg, because HUP is
   ignored there, and that is expected. Then
   `<worktree>/scripts/kit-upgrade.sh --finish --into <worktree>` once every item is marked and the marked
   checklist is landed. Finishing refuses on an unmarked item, a failing `Verify:` command, or an open
   card the new kit's landing checks would refuse; fix what it names, never route around it. It writes
   the archive and stamps the version in the worktree; they land at step 6. A run with no checklist has no `--finish`.
5. **Verify the project's side, in the worktree:** `./scripts/verify.sh`, and every other gate
   [`PROJECT.md`](../PROJECT.md) § Quality gates declares for the project. All green before you land the
   archive. A red you did not cause is a card, not a reason to skip the gate.
6. **Land the archive and the stamped version** (a record-only run has none: land `process/MODULES`), by the route above. Never force-push, never
   fast-forward the trunk around that route, and never decline to land on a rule you cannot name: if a
   refusal stops you, quote it.
7. **Write the handoff** as `dev/handoffs/<today's date>-upgrade.md` (the convention is in
   [`dev/handoffs/README.md`](../dev/handoffs/README.md)): what changed, what you decided and why, the
   authority line, and what is still open. If `dev/handoffs/` holds a LIVING standing handoff, re-date it
   in the same landing to the day after today, so it still sorts newest (today's `-standing-handoff.md`
   would sort before today's `-upgrade.md`), and add one line to it
   saying that an upgrade handoff landed during the arc and why it was re-dated
   ([`dev/handoffs/README.md`](../dev/handoffs/README.md) § The standing-handoff pattern). Land it.
   **If the hooks are still off, send the owner this,** blanks filled. `<project folder>` is the project's own folder, not the
   worktree; if the landing did not bring `scripts/agent-setup.sh` there, run `git pull --ff-only` in it first. (Where
   `./scripts/agent-setup.sh --print <agent>` says NOT WIRED, the line is not enough: a person merges what it prints.)
   > The upgrade is done. One switch is still off, and only a person can turn it on. Open the Terminal app, paste this line and press Return:
   >
   > `cd '<project folder>' && ./scripts/agent-setup.sh <agent>`
   >
   > It shows two pages of text and asks one question: type y and press Return. What it prints after that is for your agent.
   > Then close this session and start a new one. Whoever helps with your computer can do it for you. Until then the kit cannot
   > tell two helpers of one session apart, so each piece of work has to be checked from a separate session.

   Then stop, and start nothing else.

## If you are stopped

A question only a person can answer, a conflict you cannot settle on this authority, a gate that will
not go green: do not wait in silence and do not guess past it. Write what it is and why you stopped as a
card on the project's board (or a `K-NN` if it is about the release itself), say so in the handoff, and
stop. If you stop short of `--finish` and mint a card for whoever finishes (blocked on the review it
waits for, say), that card carries the closing steps: run `--finish`, land the archive by the route
above, and write a newer handoff, since yours says the upgrade is not finished.
