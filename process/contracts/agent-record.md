<!-- KIT-CLASS: KIT — contract sheet: the agent record and the same-agent landing refusal. See process/EXTRACTION.md. -->
# CONTRACT — the agent record

## 1. PURPOSE

To make "the checker is not the author" something the landing can check rather than something a
role is trusted to have done. Every commit an agent creates is recorded against the identity that
created it — the harness session and the agent within it; the landing refuses a QA verdict
committed by an identity that also committed to the branch it judges. A role name is a label anyone can
type; the harness's identity is not, so the bar rises from switching hats to forging a record.

## 2. HARD INVARIANTS

- **The identity is the harness's, never the role's.** It is the pair (session, agent): the hook
  payload's session id, and its per-agent id for a dispatched agent or `main` for the session's own
  thread, which has none. The commit message, the role prefix and the card are never read for it.
  *Why:* a role tag is typed by the author; checking it would refuse nothing a liar cannot retype.
- **Two sessions are two identities, and so are two agents of one session.** `main` in a fresh
  top-level session is not the `main` that wrote the code; an orchestrated run's Dev and QA legs
  share a session and are still two.
  *Why:* the separation that matters is a reviewer that did not write the change — a second
  session gives it, and so does a dispatched leg; the session alone cannot tell legs apart.
- **Only a commit the call CREATED is recorded.** A commit is recorded when it became reachable
  during the call and some worktree's HEAD reflog shows this repository making it (a commit,
  cherry-pick, revert, `am`, a rebase's pick, or a merge or pull that made a merge commit, that commit
  only). A fetched, pulled or fast-forwarded commit is not.
  *Why:* without that filter, the agent that pulls another's work is recorded as its author. A merge
  commit is recorded, never exempted: one that resolves a conflict carries code its maker wrote.
- **A claim is added, never overwritten.** Two calls that both see one commit both leave a claim
  on its record, and such a commit is ambiguous: the landing reads a code commit so claimed as its set
  of claimants and refuses it only under a verdict by one of them, and a verdict commit so claimed as
  UNRUNNABLE (ambiguous), since it has no one identity to compare; neither is read as unrecorded. One exception,
  where the commit's git record (below) says whose it is: a call whose own lineage key is stable does
  not claim a commit whose git record holds a stable key when its own key is none of that record's keys; where the record holds an id under the calling agent's own name, that id decides instead, and Claude claims none that names another agent and not Claude.
  The record holds, beneath its identity, every stable ancestor's key, so a commit a session made through
  a long-lived program (a `make` older than ten minutes, whose key is the identity) is still that session's
  and is claimed by its calls. Two agents of one session
  share a key, so their overlapping calls still both claim, and the landing reads that commit as both.
  *Why:* overlapping calls cannot tell whose the commit is; a guess could refuse a correct landing. The
  author is one of the claimants, so a verdict by anyone outside the set is not the author's, and the set
  is no guess.
  The git record is no guess: it is written inside the committing call, before any call's claim, by the
  committer's lineage, so the exception reads only what the commit itself recorded.
- **The hook rewrites nothing, blocks nothing and prints nothing.** It always exits 0 and discards
  its own output; a payload it cannot read records nothing. Codex's and Antigravity's reach it through `scripts/hooks/agent-message.sh`.
  *Why:* it runs around every Bash call, so a defect in it must never be able to stop one, and a
  rewritten command would change what an adopter's permission rules see.
- **The landing reads the record before the squash.** The squash replaces the branch's commits
  with one the lander makes, so the code commits are read on the branch before it.
- **No record is UNRUNNABLE, printed, and the landing REFUSES it, never a pass.** A verdict commit
  with no single recorded identity, or a landing the comparison below cannot judge, prints
  `AGENT_CHECK: UNRUNNABLE — <why>` and refuses (`agent-check-unrunnable`); the one named route past it is
  `--unchecked "<reason>"`, which writes the reason into the squash body and the card's Activity line
  (`AGENT_CHECK: UNCHECKED — <reason>`), so the ledger separates checked landings from unchecked ones. That reason passes
  the landing's code check ([`landing-gate.md`](landing-gate.md) § 3) too only where it names `VERDICT_CODE_CHECK`.
  *Why:* the front door says the Dev → QA boundary is hard, and a check that prints and lands is a boundary
  that holds only where the hooks happened to be on. A project without the hooks wired (a harness that
  records nothing, a card whose commits predate them) still lands, by naming the reason once, not by default.
  The override applies to UNRUNNABLE only; it never waives `qa-verdict-same-agent`.
- **Each commit has one name, and only names of one kind are compared.** The name is the harness hooks' record where the commit has
  one, else the git record's (below); where the hooks recorded one of the two commits, both are read by git's. Git's kinds are `KIT_SESSION_ID`,
  an agent's own variable and the process. Two names of one kind that differ: two agents, and the landing goes on. One name: refused. Two
  kinds, or no name: the check cannot tell, which is UNRUNNABLE. One pair of kinds is told apart: an agent's variable against a process that has not that commit's
  nearest process in its chain is two sessions (an agent, and a person in another terminal), since the variable is in every command the agent runs.
  Three states of one kind cannot be told: one agent's name inside the other's (`claude:x` in `claude:x+codex:y`), one agent's name from two
  processes, and one name of git's while the hooks recorded a code commit or the verdict, or a code commit has no name.
  Nor can a branch where git has no one name for a commit the hooks recorded, while the hooks recorded none for another.
  *Why:* one session can carry a name of each kind, so two kinds that differ show nothing. A name of git's is a session's, and where the hooks
  show agents at work a match in it may be two of them, Dev and QA: neither a refusal nothing waives nor a pass. A match in the hooks' record names the agent, and is refused whatever the other commits lack.
- **A commit with no hook record falls back to a record git writes, not the harness.** `scripts/githooks/post-commit`
  (and `post-merge` for a merge commit, which git makes without running `post-commit`) writes `refs/kit-agent-git/<sha>` (`agent=<id> session=<id>`) from `KIT_SESSION_ID` and `KIT_AGENT_ID` where a
  harness exports them, else from the agent's own session variable (`KIT_AGENT_TABLE` in `scripts/lib/agent-record.sh`: every one that is set, each with its agent's name, since an agent started from another's shell inherits that one's; one with no variable of its own is recorded under the outer one's name alone), and otherwise from the commit's PROCESS LINEAGE: the nearest ancestor of the committing process that is not a shell, git or a transparent wrapper (`env timeout gtimeout nohup xargs nice stdbuf sudo`), as `<pid>@<start
  time in UTC>@<machine id>`. The machine id is the machine-id file (`/etc/machine-id`, then `/var/lib/dbus/machine-id`) or the platform UUID (`/usr/sbin/ioreg` on macOS), never a hostname, which moves with the network; with none the key is `unstable`. The walk calls `ps` and `ioreg` by absolute path and no other external tool, so a commit made under `env -i` or `PATH=/usr/bin:/bin` keys the same session as a plain one, and a tool that is missing leaves no key, never a weaker one. Beneath a stable identity the git record
  also holds a `lineage=<key>` line for every ancestor old enough to have a key, and beneath the variables' the nearest one's as `key=<key>`.
  The exception above reads them, and the landing reads them where a variable is compared with a process, or one agent's own name stands on both commits: a tool with no variable of its own is recorded under the agent that started it. An ancestor younger than 600 s is not a
  session (every intermediate that holds one git command for one tool call lives no longer than the harness's own foreground
  limit of ten minutes), so its key is `unstable`: UNRUNNABLE, never a second agent. *Why not skip it and take the next
  ancestor:* a session's own process is younger than that for its first ten minutes, so its early commits would key to the shared
  host and its later ones to itself, and one session would read as two. A freshly started session with no variable therefore reads UNRUNNABLE
  for its first ten minutes.
  *What this claims:* the verdict commit and the code commits did not come from ONE SESSION as its variable names it, or, with none, from one process lineage; one process whose agent took a new id (a cleared conversation) is two. It catches the accident (one
  session made both) and not the adversary: `setsid`, a fresh `claude -p` or another OS user each change a lineage (`nohup` does not: it is skipped, and the key is the same); a variable removed for one commit (`env -u`) leaves the process, which in the session's own chain is UNRUNNABLE and outside it is a second session; and a
  `python3` driver that outlives ten minutes, or a backgrounded one, is not caught; nor, on Linux, one session across a step of the system clock (a virtual machine waking), since the key holds a start time that follows it: `KIT_SESSION_ID` and the hooks do not depend on it. A different OS user or a container separates two
  agents with no mechanism at all, and is the strong tier. `KIT_SESSION_ID`, `KIT_AGENT_ID`, and the self-test's three seams (`KIT_AGENT_PS`, `KIT_AGENT_IOREG`, `KIT_AGENT_MACHINE_ID_FILES`) can each be set by an author to give a different key: deliberate evasion, out of scope.
  *Where it fails closed:* a long-lived shared ancestor (a tmux server, an editor's pty host) gives two terminals one key; a harness hosted on Windows with WSL as its shell has a fresh Relay and
  SessionLeader for every call and no stable ancestor, so it reads UNRUNNABLE and its route is the hook record or the two variables.

## 3. REFUSAL CONDITIONS

`finish-pr.sh`, and `subtask.sh move <slice> qa_complete` for a slice's own card, refuse before
anything moves, through `kit_refuse` with rule id `qa-verdict-same-agent`, when the identity recorded
for the QA-verdict commit is one of the identities recorded for the commits the branch has beyond the
trunk, one that changes only evidence included. The
QA-verdict commit is the newest trunk commit that changed the card's `## QA Verdict` section.
`main` in one session on both sides is a refusal: one undispatched seat wore both hats. A match in
the git record (`agent=git session=<lineage key>`, or the harness's own variables) refuses only as § 2 says.
The refusal's `Next:` line names the way out: a different agent or session re-walks the AC and
commits a changed table on the trunk, and that session lands it under the role's hat (a dispatched agent's, or a slice's: the command is re-run).

They refuse with rule id `agent-check-unrunnable` when the check cannot tell (§ 2). A verdict committed and landed in one command has no record yet: run
the landing again by itself. Otherwise, where an agent or session that wrote none of the code made the review, land it with `--unchecked "<reason>"`; where none did, have one make it first. For the next card, what gives every commit one kind of name:

- the hooks wired for the agent in use (`./scripts/agent-setup.sh <agent>`, run by a person) and a session started after that, in the project's folder.
  They record no commit of a session started elsewhere or before, of a terminal, of a `run_in_background` call, or of `git commit-tree`;
- the githooks on (`git config core.hooksPath scripts/githooks`), for the commits the agent's hooks do not see;
- without the agent's hooks, `KIT_SESSION_ID` set by whoever starts the session, from its start and never partway through a card, and `KIT_AGENT_ID` for each dispatched agent.
  A session with no variable has no name in its first ten minutes, nor where its sandbox refuses `ps`.

`finish-pr.sh` also refuses, with rule id `qa-verdict-seat-hat`, a verdict whose commit is recorded
`agent=main` (a session's own thread: this session's or another's, which the record cannot tell apart)
when the hat the session declared is not the role the landing signs as (first word, without regard to
case; the landing checkout's own hat file is read before the main checkout's): the seat that
transcribed a review and landed it as the reviewer. A verdict a separate QA session wrote is landed
by that session, as the landing gate says. A
sub-agent declares no hat and inherits the seat's ([`role-gate.md`](role-gate.md) § 2), so the hat alone
proves nothing; a verdict a leg committed is recorded to the leg and lands under the seat's hat, with
the hat warning. No hat file, or no record, is not compared. `subtask.sh move` does not apply it: its
lander is the Orchestrator by design, so the same verdict that `finish-pr.sh` refuses lands on a slice.

## 4. WHAT GREEN MEANS

1. A commit made by the session's own thread is recorded `main`; one made by a dispatched agent is
   recorded with that agent's id; a commit pulled in by a call is not recorded.
2. Two overlapping calls that both see one commit both leave a claim on its record.
3. A landing whose verdict and code were committed by one identity — one agent, or `main`, in one
   session — is refused with nothing moved; one where they differ (two agents of one session, or
   `main` in two sessions) lands. A code commit two legs of one session both claimed lands under a
   third leg's verdict and is refused under either's. A merge commit is compared like any other. A
   slice's move is refused the same way.
4. A landing the comparison (§ 2) cannot judge prints `AGENT_CHECK: UNRUNNABLE` and is refused (`agent-check-unrunnable`); `--unchecked "<reason>"` lands it and records the reason.
5. A slice whose branch has no commit of its own has no code to compare: its move prints `AGENT_CHECK: not applicable` and goes on.

The self-test's agent-record cases demonstrate each line with the payloads the harness sends.

**What green does not show:**

- **A record is forgeable by anyone who can write refs** (`git update-ref`). The aim is to make
  skipping the review cost a forgery, not to make forgery impossible.
- **A commit no hook saw** (`git commit-tree` with `update-ref`, which leaves no reflog entry; or one made outside the
  harness where `core.hooksPath` is not `scripts/githooks`) has no record, so the check is UNRUNNABLE for it. One made in a
  terminal with the githooks on has the git record, unless `git am` or `git rebase --apply` made it: git runs no `post-commit` for either.
- **A forge that squashes or rebases on merge** changes the shas the records name.
- **A human committing while an agent's Bash call is open** is recorded as that agent unless the
  agent also commits it — the same limit overlapping calls have, without the second claim.
- **Records reach the remote on the next trunk push after the call that made them**, not at once, and
  only where the remote takes a ref at a blob: a host that accepts only commits at refs outside `refs/tags` (GitHub) refuses them,
  the push says so in a Note that leaves the leg nothing to do, and they stay local. The landing reads the local records, which the same machine always has;
  one from another clone or CI finds none, reads UNRUNNABLE, and is landed with `--unchecked`. A record the remote has is never
  overwritten there, so a claim added after it stays local with nothing printed, and a landing from another clone reads the first claim only.

## 5. MINIMAL INTERFACE

**In:** the harness's Bash-call payloads (`tool_use_id`, `cwd`, `session_id`, and `agent_id` for a
dispatched agent), before and after each call.
**Out:** one ref per created commit, `refs/kit-agent/<sha>`, pointing at a blob of lines
`agent=<id> session=<id>`. A reader also takes the **commit form**, a parentless commit whose tree
holds that blob as `record` (read as `<ref>:record`), the form a host that takes only commits outside
`refs/tags` accepts, so a kit that reads it can share a remote with one that writes it; a ref at any
other object is no record.
Carried to the remote by every trunk push (where the remote accepts them, § 4) and fetched by the landing
into `refs/kit-agent-remote/`, which is read together with the local record. The git record is the same shape under `refs/kit-agent-git/<sha>` (fetched into `refs/kit-agent-git-remote/`).
**Not in:** whether the review was any good — that is the `## QA Verdict` table's job.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/hooks/agent-record.sh` — KIT-CLASS: KIT. Wired by
  `scripts/agent-setup.sh` ([agent-setup.md](agent-setup.md)); for Claude Code as PreToolUse(Bash)
  `agent-record.sh pre` and as PostToolUse(Bash) and PostToolUseFailure(Bash)
  `agent-record.sh post`. `pre` snapshots every branch and remote-tracking tip and every worktree's
  HEAD under the git directory, keyed by the call's id; `post` diffs against it.
- `scripts/lib/agent-record.sh` — KIT-CLASS: KIT. The record's one reader and writer, its push and
  fetch, and `kit_agent_landing_check`, which `scripts/finish-pr.sh` and `scripts/subtask.sh` call.
  `scripts/lib/push-retry.sh` pushes the records after every trunk push it makes.
- `scripts/githooks/post-commit` — KIT-CLASS: KIT. Writes the git record for a commit (above) and never fails a commit.
- `scripts/githooks/post-merge` — KIT-CLASS: KIT. Hands a merge commit this repository made to `post-commit`, and
  records nothing after a fast-forward or a squash; never fails a merge.
