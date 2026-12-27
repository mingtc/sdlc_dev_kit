<!-- KIT-CLASS: KIT — contract sheet: the auxiliary trunk checkout. See process/EXTRACTION.md. -->
# CONTRACT — the auxiliary trunk checkout

## 1. PURPOSE

To let **board changes land on the trunk while the operator's own workspace sits anywhere** — on
a work branch, mid-edit, dirty — without ever touching that workspace.

**THE COMMONEST CASE OF "anywhere" IS A REVIEW, and this sheet owns saying so.** During a review the
two trees have different jobs at the same moment: **the reviewer reads the WORK BRANCH** — checked
out in their own workspace — **while the board move that records the verdict happens HERE**, in this
checkout, on the trunk. They are not alternatives and neither is the "real" one. **How the reviewing role does
that is authored where that role is described** — in the stock harness, `.claude/roles/qa.md`, named
rather than linked because these sheets are the route for an adopter who takes none of it. What
belongs *here* is the fact that **an operation spans two trees at all**, which is the split this
sheet exists for.

*Why it is stated here:* otherwise neither this sheet nor [landing-gate.md](landing-gate.md) says that one
operation spans two trees.

**IT IS FOR BOARD FILES, and it is not a spare checkout.** It is the only checkout sitting on the
trunk while the main one is on a work branch, which makes it look like a convenient clean tree.
**An operator may not use it as a workspace.** Do not build in it, do not materialise files in it, do not `git checkout <ref> -- .`
into it, and do not run a blanket `git add -A` there. It is detached at the trunk: a commit made in
it by hand is on no branch, and **every later board operation refuses until the operator has dealt
with it**, as it does over an uncommitted tracked change. `git checkout <ref> -- .` is the route to
know: it writes the **index** as well as the working tree, so a plain `git commit -m` carries the
whole payload.

## 2. HARD INVARIANTS

- **The operator's workspace is NEVER switched, reset, stashed or committed from.** Not
  temporarily, not "safely", not with a promise to switch back.
  *Why:* the interrupted case is the common case; a tool that borrows a workspace and dies
  half-way has destroyed work its user never offered it.
  A landing alone may move a clean checkout, off the branch it deletes or to the landed commit, and says so.
- **Board publication happens in a SEPARATE checkout of the same repository, pinned to the
  trunk.** It is machine state, excluded from the repository's own tracked content.
  *Why:* if the publication area were tracked, every board change would show up as a change to
  the project.
- **The auxiliary checkout is SYNCHRONISED TO THE PUBLISHED TRUNK before every operation.** It
  starts each operation from the published state, never from whatever it held last time (with no
  network: § 3).
  *Why:* a stale publication area silently re-publishes an old tree and reverts other people's
  board changes.
- **That synchronisation RESETS the auxiliary checkout to the published trunk, and REFUSES first
  over anything the reset would destroy** — uncommitted tracked changes (discarded only on an
  explicit instruction) and unpublished commits (no opt-out). So nothing durable may be left
  there: every operation publishes what it commits before it returns
  ([`board-mover.md`](board-mover.md) § 2).
  *Why:* that area is shared between lanes, so what is left there blocks the next operation and
  may be another run's work; the drift report checks this specifically.
- **Concurrent operations are serialized by a lock, and an abandoned lock is reclaimable.** The
  lock is acquired atomically; a stale one is detected by liveness, not by age alone. A lock that
  records no holder has no liveness to read and is reclaimed by age, because a holder records
  itself before it acts: such a lock has no living owner past the moment between its creation and
  that record. A holder that stalls in that moment past the age is reclaimed before it has acted,
  and no record overwrites another, so of it and the op that made the lock again only the first to
  record holds it; the other waits again.
  *Why:* a lock nobody can reclaim converts one crashed run into a permanently stuck board; a
  lock reclaimed by age alone corrupts a slow but living run.
- **The operator's workspace may be brought forward only when it is UNAMBIGUOUSLY SAFE** — on the
  trunk and clean. Otherwise it is left alone, and being stale is the normal, stated outcome.
  *Why:* stale-until-you-update is how everybody already works; surprise updates are not.
- **The trunk is CONFIRMED, never inferred silently.** The identity of the trunk comes from a
  declared source; a chain of fallbacks that ends in a hard-coded name must at least announce
  what it chose.
  *Why:* a silently defaulted trunk can send the first board change to a branch nobody meant, and it
  is discovered days later.
- **A publication that loses a race is RETRIED against the new tip, within a stated bound — and a
  conflict STOPS.** Fetch, rebase onto the remote tip, retry; a conflicted rebase restores the
  pre-attempt state and says what a human must do. The bound is stated in the implementation, and
  the final failure, and an unreachable remote, **name the commits that did not land**. The retry
  re-reads no precondition its command read (`subtask.sh`'s retired parent, say), so with two
  clones a retried publication can land on a tip that no longer meets it.
  *Why:* two lanes publishing board changes will collide, and a single bare push loses silently.
  Silent conflict resolution on the trunk is worse than the race; an orphaned commit that is
  *reported* costs a minute, and one discovered weeks later costs a day.
  **The landing is the one exception:** its commit is a tree the landing gate read, and a rebase makes
  another, so a landing that loses the race is refused and its commit dropped, never retried
  ([landing-gate.md](landing-gate.md) § 3). The same holds when a later operation publishes a landing's commit
  left behind (an unreachable remote, an operation ended before its push): it is published only as a fast-forward,
  and when the trunk has moved the later operation drops that commit alone, keeps every other one, and names the
  re-run of the landing. It refuses instead, dropping nothing, when the branch no longer holds what the landing read,
  because the commit is then the work's only copy.
- **A caller that stops reading the operation's output does not stop the operation.** Output goes
  through a drain that keeps reading after the caller's pipe or socket has closed, for stdout and
  stderr alike, and a stream closed outright is pointed at nowhere, so a later write cannot end
  the operation between its commit and its publication; a signal to the operation's whole process
  group does not take the drain down first.
  *Why:* an agent that reads `<op> | head -1` closes the pipe after one line; ignoring the broken-pipe
  signal is not enough, because the next write then fails and `set -e` ends the script at the same
  place, with the move committed in the board worktree and not published.

## 3. REFUSAL CONDITIONS

- The trunk is not confirmed (`<remote>/HEAD` is not set) ⇒ **warn, naming what to configure, and
  go on** with the next step of the chain in § 2; a read-only caller (the drift report at session
  start) must still run, so the chain ends in a named last resort and never refuses. The initializer
  is where the trunk is confirmed (§ 6), so an initialized repository stays on the first step.
  *Why this is written down:* a reader who expects a refusal otherwise finds out by running a move
  against a guessed trunk.
- The lock cannot be acquired within its bound (30 seconds), and the holder is alive ⇒ refuse
  (`kanban-lock-held`) with the holder named, and, once the lock is older than an op runs, the check of the holder and the command that
  removes the lock. Waiting forever and stealing the lock are both worse.
- The auxiliary checkout holds uncommitted tracked changes ⇒ refuse, naming them, unless the caller
  explicitly asked for them to be discarded. The `Next:` asks first: an op leaves such changes only
  when it failed mid-write, and keeping them (commit and push) is offered only for that, as a
  publication of unchecked work.
- The auxiliary checkout's registration names a folder that is gone (the project folder renamed, moved, or the
  checkout deleted) ⇒ link it again where it is on disk, and it alone (a copied project's registry still names the original's
  checkouts), and go on; where that cannot be done and its HEAD is a commit no ref holds, refuse, naming the commit, the
  branch that keeps it and the prune that drops it, and prune nothing: which of the two is the operator's act.
  *Why:* the registration is that commit's only reference.
- Another worktree of the repository was deleted by hand inside the project folder ⇒ drop its registration alone, so its
  branch is free, unless no ref holds its HEAD. No other registration goes while the auxiliary checkout is sound: a renamed
  project's can still be repaired. A landing, once it has landed, prunes every registration whose folder is gone, because a
  worktree deleted outside the project folder would keep the landed branch.
- The auxiliary checkout holds commits not on the published trunk ⇒ refuse, naming each with its
  author and subject. There is no opt-out: discarding a commit is a deliberate hand command. The
  `Next:` says that publishing puts every one of them on the trunk unchecked, that it is the operator's
  act, with the operator's criterion: only commits the reader saw a failed op name among those that did
  not land (an author is no test: a hand commit carries the same one), says local trunk work is not the tool's to publish (the person
  who made it publishes it from the main checkout when it is ready, never through this worktree, and
  anyone else asks), and otherwise asks. **One exception, for commits the tool itself made:** every operation that commits writes one line to a record in the
  worktree's own git directory (tab-separated: the commit, the commit it was made on, the pid, the script, the remote, the trunk, the subject; a landing's adds the word `landing`, the item, the branch and the commit the landing read), and when EVERY commit past the trunk is one a line names for this remote and trunk, the
  sync publishes them as they were made (a fetch, a rebase when a race was lost, a push through the retry wrapper), reads the ref back, says so, and goes on. A
  sha is a content address, so a commit made by hand under a move's own subject is none of them, and one hand commit among them keeps the refusal for all. A push the
  remote refuses, a rebase that conflicts, or a ref that does not hold the commit afterwards also keeps the refusal, with HEAD put back where it was found (a retry that
  rebased the commits does not leave them rebased). The tool never discards a commit. A sync that cannot reach the remote and was given the discard option discards the
  uncommitted changes first, as the online path does, so the op's commit never carries them into the record. A record line whose commit is no longer past the trunk is dropped. When every commit is a board move by what it changed (one
  card's rename, or one note, plus the one Activity line the mover appends; a subject typed by hand
  proves nothing), it also prints the operator's way for a reader who saw no failed op: discard them
  and replay each move through the mover, oldest first, so every check runs. On an attached branch no op
  commits, so that refusal asks.
  *Why:* the commits can be the reader's own hand-made work, which no op judged, and a refusal that
  called publishing the usual answer sent that work to the trunk.
- The auxiliary checkout cannot be created or synchronised ⇒ refuse; do **not** fall back to the
  operator's workspace. The fallback is the one behaviour this contract exists to forbid.
  **One case goes on:** when only the fetch fails (no network), the operation warns, works from the
  auxiliary checkout as it stands (the last synchronisation, and any commit not yet published) and commits; where its push fails too, the next bullet applies.
- The publication of a committed change fails, or the retry bound is exhausted, or a rebase
  conflicts ⇒ report loudly that the change is local-only, name the recovery and the unlanded
  commits, and exit non-zero. The commit stays, on the record above.
- An operation ends before its commit (a refusal, a signal other than KILL) ⇒ it releases the lock; where it had
  synchronised and changed tracked files of the auxiliary checkout, it puts them back as the sync left them and says so.
- A version-control error is swallowed ⇒ that is a defect in the implementation. No quiet pull, no
  discarded exit status: a diverged pull fails *silently* unless it is fast-forward-only and
  checked.
- **`scripts/register-commit.sh`'s refusals**, each through `kit_refuse` with a stable rule id, all
  before anything is written to the trunk: `role-not-declared` (`--role` is not in the declared
  role set), `role-not-on-trunk` and `role-trunk-unread` (the role is in the caller's checkout but not in the kanban worktree's copy of the trunk, which the commit hook reads; the second when the sync was offline and the trunk could not be read; checked after the paths are laid over the worktree, which is put back on a refusal), `register-message-tag-mismatch` (`--message` begins with another seat's `[Role]` tag),
  `not-a-git-repository` (the caller's checkout is not a repository), `path-not-found` (a named path
  exists in neither the caller's checkout nor the trunk), `register-card-moved` (the path would
  create a second copy of a card the trunk holds elsewhere), `register-checkout-stale` (the caller's
  copy lacks a line the trunk gained, so landing it would delete that work; a template blank the caller filled in a card that changed column since the cut is no such line), `register-path-absent` (a named path is
  absent from the caller's checkout and present on the trunk, and the call lacks `--delete`), `register-card-column-move` (a card absent
  from one `progress/` folder and present in another, in one call, with or without `--delete`), `register-code-path` (a named path matches an entry of `CODE_GLOBS` in the trunk's `scripts/config.sh`, that file itself excepted: code lands through a branch and `finish-pr.sh`; where `CODE_GLOBS` is not declared the call lands with one `NOTE:` line), `register-cites-unlanded-answer`
  (a register path's landing adds a line naming a question file whose `**Answer` is in the caller's
  checkout and not on the trunk, and the file is not among the paths), the path-shape family `register-path-*`
  (a named path that is outside the project, not canonical, has a control character, differs only in letter case from another or from the trunk's spelling, is a directory, is unreadable, is ignored, is a symbolic link, or passes through one),
  `register-stage-failed` (git could not stage a path in the kanban worktree), `register-trunk-unreadable` (the trunk's file list could not be read), `trunk-ahead` and `trunk-diverged` (the local trunk holds commits its remote lacks, the second when the remote also holds some the local trunk lacks; read from the two refs after a fetch, and checked before the lock, the worktree's creation and its sync; `move-issue.sh`, `finish-pr.sh`, `subtask.sh` and `archive.sh` raise the same two, at the same point), `register-lib-outdated` (`scripts/lib/push-retry.sh` lacks the function that check calls) and `nothing-to-commit`
  (every named path's bytes already match the trunk's tip, and any mode difference is the trunk's).
- **The code-vs-metadata rule**, raised by `scripts/githooks/pre-commit` as
  `pre-commit-metadata-off-trunk`: a commit made off the trunk that stages no path the project
  declares as code ⇒ refuse, naming `scripts/register-commit.sh` as the route
  that lands the same content on the trunk, and the code commit to amend when the branch's code is
  what makes the change true. `MSG_OK=1` is the declared bypass. The rule is off while `CODE_GLOBS` is empty, and judges neither a
  detached HEAD nor a commit that stages nothing; an amend is judged on `HEAD`'s paths and the staged ones, where `--amend` stands before any `-m`, `-F`, `-c` or `-C` (after one it is not seen, and the staged paths alone are judged). Three commits pass: every path under
  `dev/evidence/<card>/` for the card the branch's last name segment carries; and every path a card under
  `progress/<column>/` put back to the blob and mode the merge base of `HEAD` and `<remote>/<trunk>` holds at that
  path (the newer base, where the local trunk's is newer); and every path a document the branch's own commits, against that
  base, already changed beside code, with no merge being concluded: none of them under `progress/` or `dev/evidence/`, `progress.md`
  or a register `REGISTERS` declares (after a verdict it owes a re-read, [`landing-gate.md`](landing-gate.md) § 3).
  Any edit of such a document passes, also one that has nothing to do with the card; a new name for it does not, and goes with the branch's next code.
  *Why:* such a document is in the reviewer's diff already, and the same edit on the trunk conflicts with the branch. A staged `dev/evidence/` path
  the trunk holds, with other content or mode or removed, is refused in any commit on a branch other than the trunk, code or not, where `CODE_GLOBS` is declared, as
  `pre-commit-evidence-trunk-file` (`dev/evidence/README.md`); the trunk's own copy, as a merge stages it, is not.
- **A hand-made move into `qa_complete/`**, raised by the same hook as `pre-commit-qa-verdict`: a commit
  that stages a card newly in `progress/qa_complete/` runs the QA Verdict table check (`move-issue.sh` runs the
  same check first) on the staged copy, on any branch and on the trunk. Evidence pointers are read at `HEAD`,
  so evidence staged in the same commit does not resolve. The AC-drift check and the add-on move checks are
  not run, so a pass here is not the tool's whole answer. A card whose staged blob equals the blob at the
  same path in the head of a merge, cherry-pick or revert in progress (the same card, unchanged, is in the
  incoming commit), a card already in the column and the standing kanban worktree (whose commits follow the
  tool's own check) are not judged; a squash merge leaves no such head and is judged like any commit, so
  bring the trunk in with a plain merge. Any outcome but the library's own card-content refusal (a library
  that cannot load, a status it does not use) is refused as `pre-commit-qa-check-broken`, which keeps the
  library's own `Next:` when it printed one. `MSG_OK=1` is the declared bypass.
- **A mutant file staged by hand**, raised by the same hook as `pre-commit-mutant-unusable`: a commit that stages `dev/evidence/<card>/mutants/*.patch`, when `HEAD` declares
  `MUTANT_CMD` (a branch cut before that is read at the move and the landing), has each file's format read from the index (the header, `Expect:` not `?`, the patch's paths and size: `dev/evidence/README.md`); it runs nothing. A commit that stages
  none pays one `git diff --cached` with that pathspec. The standing kanban worktree is not judged; a library that cannot load is `pre-commit-mutant-check-broken`.

## 4. WHAT GREEN MEANS

1. The operation's commit exists **on the trunk of the publication remote** — its identifier is
   printed.
2. The operator's workspace is **byte-identical** to before, unless it was unambiguously safe to
   bring forward, in which case the report says it was brought forward, or a landing moved it (§ 2). The local trunk ref moves only
   when the remote's trunk descends from it, with its old value named: a local trunk holding commits the
   remote lacks stays where it is, and the report says so.
3. The lock is **released**, including on failure.
4. The auxiliary checkout holds **no unpublished commit** — the state the drift report's sixth
   check independently confirms.
5. The publishing operation **reports the main checkout's actual ahead/behind state on exit
   whenever the trunk is checked out there**, so a caller that also made a commit by hand learns
   that something is still local ([`../doctrine/commit-hygiene.md`](../doctrine/commit-hygiene.md)
   § A.3 — the *looks-pushed* trap). **The condition is part of the invariant, not a gap in it:**
   the report is about the MAIN checkout's trunk, so where the trunk is checked out somewhere else
   there is no such state to read from there, and the operation prints no reading there rather than
   one it did not take. *An implementation built from an unconditional wording emits
   a number from the wrong worktree, which is worse than the silence it was trying to avoid.*

## 5. MINIMAL INTERFACE

**In:** the repository; the publication remote; the trunk's identity; the change to publish.
**Out:** the published commit identifier, the trunk it landed on, whether the operator's
workspace was brought forward, the ahead/behind state on exit (when the trunk is checked out in the main checkout), and exit 1 for every
refusal above (2 is a usage error).
**Not in:** what the change is. The worktree library does not know a board from a document; the
`register-commit.sh` and pre-commit refusals in § 3 are those scripts' own, listed here because no
other sheet carries them.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/lib/kanban-worktree.sh` — KIT-CLASS: KIT. A standing detached worktree at the
  repository root, excluded from tracked content, lock-serialized, reset to the remote trunk on
  each operation. A lock with no holder on record, or another host's, is reclaimed after 120 seconds.
- Its consumers are the scripts that source it (derive them: `grep -l kanban-worktree.sh
  scripts/*.sh`). The four that move or land a card are contracted in
  [board-mover.md](board-mover.md), [landing-gate.md](landing-gate.md),
  [archive-sweep.md](archive-sweep.md) and [issue-creation.md](issue-creation.md).
- `scripts/register-commit.sh` — KIT-CLASS: KIT. The same machinery, generalized from a board
  move to ANY metadata path: it reads the caller's checkout (wherever it sits — a linked worktree
  on a branch of its own included) and writes that content into this worktree, already synced to
  the trunk, then commits and pushes here. The route `scripts/githooks/pre-commit` names when it
  refuses a metadata-only commit made off the trunk.
- `scripts/lib/push-retry.sh` — KIT-CLASS: KIT. The § 2 retry invariant: fetch plus a bounded
  rebase-onto-remote-tip retry (five attempts) instead of a single bare push. Sourced by the worktree library, and
  usable standalone by any other script that publishes a trunk commit outside the auxiliary
  checkout (a hand-made direct-to-trunk commit), under the same contract.
- `scripts/lib/hold-output.sh` — KIT-CLASS: KIT. `kwt_hold_output`: keeps a script's stdout and stderr
  writable after its reader has closed the pipe (`op | head -1`), so the op is not stopped between
  its commit and its push. Sourced by the worktree library; `scripts/release.sh` and `scripts/kit-init.sh` source it too, and so do
  the reports `check-board.sh`, `read-verdict.sh` and `pack.sh list`, which otherwise print a write error for
  each line after the reader has gone.
- The trunk-confirmation invariant in § 2 is a standing finding in
  [`../EXTRACTION.md`](../EXTRACTION.md) § 2: a resolution chain that ends in a hard-coded name
  can only guess (it warns, but cannot know it is right), so the **initializer** confirms the trunk up front.
