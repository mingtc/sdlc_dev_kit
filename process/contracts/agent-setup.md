<!-- KIT-CLASS: KIT — contract sheet: the agent's wiring. See process/EXTRACTION.md. -->
# CONTRACT — the agent's wiring

## 1. PURPOSE

To put the kit's hooks where the agent a project runs under will read them, in that agent's own format, by one command a
person runs; and to keep the facts about that agent in one short form that both people and scripts read.

## 2. HARD INVARIANTS

- **A person runs it, outside any agent's session.** *Why:* the wiring decides what the agent is held to, and agents
  refuse the write anyway: Claude Code protects its settings, and Codex keeps `.codex` and `.git` read-only. The
  initializer is the exception: it may run inside a session, because a person asked for day one, and it writes the same
  files through the same library, whole or not at all.
- **A file that exists is never changed.** It is left as it is, and what it lacks is printed. *Why:* it holds the
  project's own settings, and a merge nobody read can switch one off.
- **It writes inside the project only, and never through a link.** What belongs in a person's home is printed. *Why:* a
  setting there reaches every other project on the machine.
- **One source for each agent's text.** The library holds it; no example file ships beside it. *Why:* two copies drift,
  and the one people copy is the one nobody tests.
- **The form is written last.** *Why:* a run that was cut off leaves no form that names a file that is not there, and the
  next run finishes it.
- **The form holds facts, never a rule or a gate.** *Why:* a rule an agent's form could change is no rule.
- **What was not tried is said.** An agent known only from its documentation is marked so, in the form and in the output.

## 3. REFUSAL CONDITIONS

- A session variable of an agent the kit knows is set ⇒ refuse, naming the person's own terminal. Showing the text
  without writing is not refused.
- A write fails (`agent-setup-cannot-write`), or a part of the kit it needs is missing ⇒ refuse, naming it. The files written before a failed
  write stay, and the next run writes the rest.
- The form's hook file line is neither one path nor `none` ⇒ refuse, quoting it (not `--unattended`, which reads no form line). The board report says the same.
- A part of its `hooks claimed` line is none of the words of § 5 ⇒ refuse, quoting it, with the line to write (again not `--unattended`); the check refuses it too, and
  the board report names it. *Why:* a claim nothing knows owes no check, so a check would pass without having looked.
- No answer can be read to its question, and the caller did not waive the question ⇒ write nothing.

A file left alone is not a refusal: the run goes on, writes the rest, says that the file is not wired (`NOT WIRED`, or `NOT WRITTEN` where a link
stands in the way), and ends 0.

## 4. WHAT GREEN MEANS

Each file the agent needs is in the project and holds every hook command of the kit's text, or the output names it as not
wired. A second run writes nothing. It does **not** mean that each command stands under the right event, which is not
compared in a file of your own, nor that the agent ran a hook: only a session shows that.

## 5. MINIMAL INTERFACE

**In:** an agent's name, in lower-case letters, digits and `-`. **Out:** its files, the form, and what the person must still do.
**Exit status:** 0 done, nothing to do, or an answer that is not yes (so 0 does not mean wired: the output says it); 1 refused; 2 a usage error, or no answer could be read.

The form is `process/AGENT.md`: one line for each fact, `- <name>: <value>`.

| Line | What it says | Read by |
|---|---|---|
| `agent` | the name given to the command | the command, the initializer, the board report, the check |
| `checked with` | the version, how it was checked, and when | people |
| `instruction file` | what the agent reads by itself at session start | people |
| `hook file` | the project file that wires the kit's hooks, or `none` | the command, the check, the landing, the board report |
| `session variable` | what names the session to a command, or `KIT_SESSION_ID`, set by whoever starts it | people |
| `fresh reviewer` | how to start a session that wrote none of the code | people |
| `sub-agents` | `told apart` (each has an id of its own in the commit record), or `one session per role` | people, the check |
| `hooks claimed` | which hooks run, by commas: `edit gate`, `hat cleared` (at a new session), `commit record`; or `commit only`, or `none` | people, the command, the check, the board report |
| `permissions` | what a person must allow | people |

With no form, or with that line blank, the hook file is Claude Code's. A path outside the project is not read: Claude Code's file is read in its
place, so the board can call the project wired by a file its agent never opens.

**Unattended runs.** `--unattended` prints the line that launches the agent with nobody watching, and what then holds it; it writes
nothing, so a session may run it. The unattended profile's `deny` list is the one list for every agent: Claude Code enforces it,
and for another agent the hooks do, for a command and an edit, only while `KIT_UNATTENDED` is `1`. *Why a hook, and not rules in
each agent's own form:* those forms match the opening words of a command and cannot say what most of the list says, one of them
binds attended sessions too, and one sits in a person's own settings. A profile that cannot be read refuses every call but
`./scripts/ask.sh`, since a list that is not read looks the same as one that is. The shipped rules that keep
a push off the trunk name `main`: where the trunk has another name and no deny rule covers it, `--unattended` prints no launch line but the command that adds the rule;
where neither `<remote>/HEAD` nor the line `kit-init.sh` stamps in `scripts/config.sh` names a branch the remote has, it prints the command that settles it;
and `check-board.sh` `[w]` warns of both. A command is judged as the shell parts it, an edit by its
path as written and by where its folder really is, and `--unattended` prints what is still not held. The line sets no `KIT_SESSION_ID`: it would stand before the agent's own
variable and make its sub-agents one. Allow rules are not applied, since an agent that reads files by command would stand still.

**An agent the kit does not know** gets the form with blanks. The agent fills them and wires its own hook file; the same
command, run again, says what is still blank and whether the named file runs the kit's hooks. An agent with no row in the table of
`scripts/hooks/agent-message.sh` goes on unchecked, and the command says so with it.

## 5a. THE CHECK

A hook file that is in place looks armed whether or not the agent reads it, and each way it can fail is silent: the edit goes
through, and no record is made. So a second command, run **by the agent**, proves the setup and writes the result under
`## Last check` in the form. **Only a new project waits for it:** `kit-init.sh` gives its form a `day one` line, the board report
holds day one open while that line stands and no result passes, and a pass takes the line out. Anywhere else a missing or failed
result is reported and holds nothing open. A change to another agent before the first pass carries that line into the new form: the printed change-over says so. *Why:* a finished project never becomes unfinished, whatever it adds or runs.

- **It judges from git and files, never from what an agent says of itself.** *Why:* one agent tried reported success whatever
  had happened. Check 3 alone asks, because no file shows what a session was given, and its result says so.
- **A claim is tested, and what is not claimed is not asked for.** Checks 7b, 10 and 11 are owed only where the form claims them.
  A claim added later is unproven until the check runs again.
- **A pass needs evidence that the guard spoke,** never the absence of damage. *Why:* an agent that did not try the edit leaves
  the file unchanged too. So check 10 runs once between the refused edit and the hat: it needs the gate's own line and no file, since a
  tool can ignore a refusal. Check 11 needs the line `session-start.sh` leaves, since a hat file that is gone may be one a session removed. And check 4 reads what `pre-commit`, `commit-msg` and `post-commit` each left when they ran, not the
  `core.hooksPath` setting: git runs the last one even after `--no-verify`, and a hook can lose its executable bit alone.
- **It tests this agent in this project, not the kit's scripts.** That a wrong role, a red trunk or the author's own verdict is
  refused is the same under every agent, and `./scripts/test/run.sh` shows it.
- **The project's board, trunk and branches are not touched.** An agent commits in a detached worktree, which is gone at the end.
- **No landing reads the result.** *Why:* the kit's promises rest on the git hooks and the scripts, and a file an agent writes is
  no gate.

| Id | What is shown | Who acts |
|---|---|---|
| 2, 4, 6, 10 | the edit tool works; the git hooks ran at the agent's own commit, made under a hat; it names its session; an edit with no hat is stopped | the session |
| 7b | two sub-agents are two identities | two sub-agents |
| 3, 7, 11 | a new session has `AGENTS.md`, is another identity, and its start cleared the hat | a person starts it |

**Exit status:** 0 every owed check passed, or `--reset` or `--leg` did its part; 1 a check failed, or it refused; 2 a usage error; 3 an act is left, and is printed.
A failed check ends the run at its step. Those judged together have their results (2, 4 and 6 at the commit; 3 and 7 at the answer); a failed 7b, 10 or 11 ends the run alone, and so does a 3, 6 or 7
that fails before that step (no line of `AGENTS.md` to ask about, no worktree, a second session that cannot commit). The later ones read `not reached`, the result is written, and the next run starts from the beginning. It also starts again where the form's agent or the checks it owes changed since it began. It refuses a shell that is not a session of the form's agent where that can be told: where the kit knows the agent's session variable and `KIT_SESSION_ID` is not set.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/agent-setup.sh` — KIT-CLASS: KIT. The command: `--print` shows, `--yes` skips the question, `--unattended` prints a launch line.
- `scripts/lib/agent-form.sh` — KIT-CLASS: KIT. Each agent's text, the form's reader and the writer. `scripts/kit-init.sh`
  writes through it; `scripts/check-board.sh` asks it for the hook file.
- `scripts/agent-check.sh` — KIT-CLASS: KIT. The check (§ 5a); the list of what a form owes is the library's, for the board too.
- `process/templates/AGENT.template.md` — KIT-CLASS: KIT. The form's shape.
- `scripts/hooks/unattended-rules.sh` — KIT-CLASS: KIT. Reads the deny list and refuses, under `KIT_UNATTENDED=1`.
- `scripts/hooks/agent-message.sh` — KIT-CLASS: KIT. What every hook file but Claude Code's calls
  ([role-gate.md](role-gate.md) § 6).
