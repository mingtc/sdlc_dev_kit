<!-- KIT-CLASS: KIT — contract sheet: the role gate. See process/EXTRACTION.md. -->
# CONTRACT — the role gate

## 1. PURPOSE

To enforce the process's first rule — **confirm the hat before changing anything** — mechanically,
so that an actor cannot drift into modifying the repository without having declared which role it
is acting as.

## 2. HARD INVARIANTS

- **A declared role is a PRECONDITION of mutation, not of reading.** Investigating needs no hat;
  changing the repository does.
  *Why:* gating reads costs every session friction for no audit value, and a gate that is
  expensive gets switched off.
- **The declaration is made BEFORE the first change, by whatever tool makes it.** An editor tool, a
  shell command, a script and a commit are all changes; the actor writes the declaration first
  whether or not any hook is wired, and the hooks only enforce what the actor was already told.
  *Why:* a rule that names the declaration only to a reader who has found the optional hook is a
  rule most sessions do not meet until after they have changed something.
- **The declaration is EXPLICIT and inspectable.** It is a piece of state something else can read,
  not an intention held in the actor's context.
  *Why:* an undeclared role is unverifiable after the fact, which is the same as no role at all.
- **The declaration is per session and does NOT survive one.** A new session starts with no hat
  wherever the session-start hook is wired ([agent-setup.md](agent-setup.md)); where it is not
  nothing clears the declaration, so a new session reads whose it is and overwrites it with its own.
  *Why:* a role that outlives its session becomes a permanent global claim, and the next actor
  inherits an assertion nobody made.
- **One live session per checkout.** The declaration is one file per checkout, and the start hook
  cannot tell a second session started beside a live one from a successor, so it clears the live
  one's hat. A concurrent session works in its own worktree (`git worktree add`), whose file is its
  own; the hook says when it clears a declaration, and the no-hat refusals name this cause.
  *Why:* a file keyed by session needs an id that the declaring agent and the commit gate can both
  read on every host, and the kit has none.
- **A hat declaration is SESSION STATE, never repository content.** Whatever holds the
  declaration is excluded from version control by the initializer, not left for each actor to
  discover, and the commit gate refuses a commit that stages it (a staged deletion passes), whatever
  the route.
  *Why:* versioned session state forks per branch, blocks a branch switch with "local changes
  would be overwritten", and reaches a landing gate as a merge conflict over a fact nobody was
  collaborating on.
- **A dispatched leg DECLARES NO HAT; it inherits the seat's.** (A leg run as a separate session, not a sub-agent, is one more live
  session: the rule above gives it its own worktree, and it declares its hat there.) The gates ask only that the declaration
  exist: the commit gate in the leg's checkout or the repository's main one, the editor-tool hook in the session's
  project directory (`CLAUDE_PROJECT_DIR`, else its own repository root), so a leg's commit passes under the seat's file; a
  commit whose role tag differs from the file's first word prints a warning and still commits, except a commit under an `Orchestrator`
  seat whose tag is one the seat dispatches (its leaf workers), and a leg that wrote the file would overwrite the seat's
  declaration for every other leg.
  *Why:* one declaration serves the seat and every leg, and a second writer turns "which hat is on" into
  a race nobody can read afterwards.
- **The act of DECLARING is always permitted.** Writing the declaration can never itself require a
  declaration.
  *Why:* otherwise the gate is a deadlock on its first use, and the only escape is disabling it.
- **The check for an existing declaration runs FIRST and unconditionally.** Before any parsing of
  the attempted action.
  *Why:* a parsing defect must never be able to lock out a session that has already complied.
- **When the target of an action cannot be determined, the gate ALLOWS.** Ambiguity is resolved in
  favour of the actor, not of the guard.
  *Why:* a guard that hard-blocks on inputs it does not understand halts all work on its own
  bugs; this rule is deliberately weaker than the ideal and is chosen with eyes open.
- **Changes outside the repository are none of its business.** Scratch space is not gated.
  *Why:* a guard that reaches beyond the repository is a guard nobody keeps enabled.
- **A block EXPLAINS how to comply, in the refusal itself.** The message names the declaration and
  how to make it.
  *Why:* a blocked actor with no instruction retries, fails, and then works around the gate.
- **The COMMIT is gated as well as the editor tools.** A change made through a shell — a
  redirect, `sed -i`, a script — passes no editor tool, and every change must pass a commit to
  count, so the commit is refused while no hat is declared. An actor may be refused at the commit
  for a change it made hatless earlier; the refusal names the declaration, and the change is
  untouched.
  *Why:* a gate on three tools is a property of those tools, not of the repository.
  *Limits, stated rather than implied:* a change left uncommitted is not seen, and a commit made
  under the git hooks' documented escape (`MSG_OK=1`) or with `git commit --no-verify` is not refused; nor is a clean merge commit, which git completes without running pre-commit, so the hat gate and every other pre-commit guard skip it;
  nor is a commit a script makes through the kanban worktree (`register-commit.sh`, `move-issue.sh`), or one made under the one-commit
  declaration a script's own commit carries (`KIT_COMMIT_HAT`). **`--no-verify` and `MSG_OK=1` are not for a session's own commits**: each
  refusal prints a one-variable bypass for a script's commit, and nothing records its use. The commit gate bounds what lands; it
  does not record who changed what.
- **No gating matcher is added for shell commands.** (The shipped `Bash` matchers only record which
  agent made a commit — [`agent-record.md`](agent-record.md) — and block nothing.) A matcher cannot tell a command that
  changes the repository from one that reads it (`sed -i`, a redirect, `tee`, a script that
  writes, against `ls` and `git status`), so any rule it applied would cover some forms and read
  as covering all, or would refuse the reads the first invariant exempts.
  *Why:* a partial gate that reads as complete is worse than the exact one at the commit.
- **The editor-tool gate is on by default, and the process works without it.** `kit-init.sh` wires it unless
  run with `--no-hooks`. It hardens a rule the process already states in prose, and guarantees less than it reads: the hooks do nothing until installed, and the gate asks only that a declaration exist (the Limits above list the commits that pass without one).
  *Why:* a process that only works with a particular harness wired in is not transferable.

## 2a. THE PRE-ROLE HAT — a SETTING, declared here with its default

Day one commits before any issue exists, and every commit subject still names a role
([`commit-attribution.md`](commit-attribution.md) § 2). Projects that meet this choose different
hats, each for a reason it can name. So the hat for that window is a **declared seam**, not a rule:

- **The default pre-role hat:** `PM`
- **The span:** every commit a seat authors on day one, up to and including the first spec
  ([`../SEED.md`](../SEED.md) steps 1–6). Two kinds of day-one commit fall outside the span:
  - the unpacked kit's first commit, made before the commit guard is wired or under the guard's
    documented escape, which needs no hat file (the recipe's `KIT_COMMIT_HAT=PM` counts only where the guard is
    wired before it, by a `setup.sh` run first);
  - code and tests, which carry the hat that writes them.

  **The initializer's own commits are inside it**: it signs them with this hat (§ 6).
- **A departure — say which, and why.** A project that wears another hat records that hat, the span
  it covers, and the reason in `process/LOCAL-PROCEDURES.md` ([`../SEED.md`](../SEED.md) § Step 8's
  closing act). A project that takes the default records nothing.
- **Nothing checks that the right hat was worn** (§ 5).

**Why this default.** Day one is the PM's session before it is anyone else's. The bootstrap
`AGENTS.md` makes the interview about what the project *is* its first act. The project sheet's first
blanks are scope decisions: what the project is, what it is not, its public surface and its build
order. The first spec closes that session. Where day one also records the stack, the gates and the
house rules, the PM hat is **transcribing the human's answers from that interview**, not making its
own call. So the PM role doc's *"does not pick libraries"* (`.claude/roles/pm.md`) still governs
the PM's own judgement, not this record.

## 3. REFUSAL CONDITIONS

- A mutation is attempted inside the repository with no declaration present ⇒ **block**, and
  return an instructive message to the actor. A declaration file that is empty, or holds only
  whitespace, is no declaration.
  *Why:* a file created and never written names no role, and a gate that passed it would read as armed.
- A commit is attempted with no declaration present, and none made for that one commit by the
  script committing ⇒ **block**, naming the declaration and its form.
- The declaration exists ⇒ allow, silently and unconditionally.
- The action's target cannot be resolved ⇒ allow (the deliberate weakening above).

## 4. WHAT GREEN MEANS

1. With a declaration present, mutations proceed and the gate is **invisible** — it emits nothing.
2. With none, an attempted mutation **does not happen**, and the actor receives a message naming
   the declaration and how to make it. A commit with none **does not happen**, and the change stays
   as it was.
3. With the session-start hook wired, a fresh session begins with **no** declaration — verifiable by
   looking, not by remembering. Without it the file stays until a session overwrites it; the commit
   gate reads it either way.

## 5. MINIMAL INTERFACE

**In:** the attempted action and its target; the presence or absence of the session's declaration.
**Out:** allow or block; on block, an instructive message. On any input it cannot interpret:
allow.
**Not in:** deciding *which* role is appropriate for the change. The gate checks that a hat was
declared, never that it was the right one. (The one **warning** a mismatching subject draws is the commit-msg hook's, described in § 6.)

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/hooks/require-role.sh` — KIT-CLASS: KIT. The pre-mutation gate, with the
  allow-first, fail-open behaviour above. `agent-message.sh` beside it hands it Codex's and Antigravity's edits and answers in their form; one it cannot read is allowed with a line on stderr and a mark. It reads the declaration only in the checkout the session
  started in (`CLAUDE_PROJECT_DIR`): a session started in the main checkout declares there, even to
  edit a linked worktree.
- `scripts/githooks/pre-commit` — KIT-CLASS: KIT. The commit gate: it refuses a commit while the
  declaration is absent from this checkout and from the repository's main checkout (so a linked
  worktree of the same session is covered), with a `Next:` line naming the file and its form, and
  while the declaration file itself is staged for commit, with a `Next:` line that unstages it.
  **A committer that runs with no hat file is decided by a rule, never by a bypass.** A script that commits on its own account and names its role in the subject —
  the initializer, the release script — declares that role for the one commit through
  `KIT_HAT_ENV` (`scripts/lib/hat-file.sh`), which the hook reads beside the file and which
  leaves nothing behind. A commit made in the standing kanban worktree is exempt: that checkout is
  detached and linked, holds no session, and every board script that commits there names a role,
  checked against the declared role set, in the subject the commit-msg hook holds. Every other
  committer — a session's own checkout, detached or not — declares the file.
- `scripts/githooks/commit-msg` — KIT-CLASS: MIXED. Adds one **warning**, never a refusal: a subject whose role tag differs from the declaration's
  first word (compared without regard to case) prints a line on stderr and the commit proceeds. It stays silent with no declaration (the commit
  gate decides that), under the operator waiver, under a script's per-commit declaration, on a replayed commit (it carries another seat's tag on
  purpose), in the standing kanban worktree, and under an `Orchestrator` declaration for a tag the seat dispatches (its leaf workers): a seat's
  dispatched leg declares no hat and tags its own role (§ 2). A tag no seat dispatches still warns under that declaration.
- `scripts/hooks/session-start.sh` — KIT-CLASS: KIT. Clears the declaration when a new session starts (a resume or a
  compaction is the same session, and keeps it), and says so when it held a role, which is what makes it per-session; it runs only where the agent's hook file wires it.
- `scripts/lib/hat-file.sh` — KIT-CLASS: KIT. The declaration's location, `KIT_HAT_FILE_REL`, defined
  once and sourced by every script that reads, clears or writes the hat file or declares a hat for one commit
  (`grep -rl hat-file.sh scripts` lists them), so a test can derive it rather than restate it —
  the single-definition rule from [config-seam.md](config-seam.md). It lies outside `.claude/`
  because the harness refuses a session's write there in every permission mode but bypass, and an
  unattended session could then never declare a hat. `.claude/worktrees/`, the harness's own worktree home, is the one
  carve-out a probe has shown (a leg wrote files and ran git in one); whether an editor write to a `.claude/` path inside
  such a worktree is allowed is unmeasured. With the lib unreadable the gate blocks.
- `scripts/kit-init.sh` — KIT-CLASS: KIT. Writes the declaration's own path — `KIT_HAT_FILE_REL` — into the new repository's ignore list, which is how the
  session-state invariant in § 2 is *installed* rather than merely stated.
  **Its own commits wear § 2a's hat.** The initializer signs its initialization and self-check
  commits with the pre-role hat — § 2a's default, or the hat named by its `KIT_INIT_ROLE` knob —
  declares that hat to the commit gate for each of them, and
  refuses, before writing anything, when that hat is not in the role set it will leave in force,
  naming the knob. A project that departs from § 2a's default sets the knob to the same hat it
  records.
  *Why:* a tag chosen by position in the role set records a seat nobody sat in.
- What the declaration's **content** looks like, and why the gate asks only that one is made (a file
  with a non-blank character) and never judges what it says, is [`../MANUAL.md`](../MANUAL.md) § Session start.
