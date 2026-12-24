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
- A file cannot be written, or a part of the kit it needs is missing ⇒ refuse, naming it.
- The form's hook file line is neither one path nor `none` ⇒ refuse, quoting it. The board report says the same.
- No answer can be read to its question, and the caller did not waive the question ⇒ write nothing.

A file left alone is not a refusal: the run goes on, writes the rest, and says that the file is not wired.

## 4. WHAT GREEN MEANS

Each file the agent needs is in the project and holds every hook command of the kit's text, or the output names it as not
wired. A second run writes nothing. It does **not** mean that each command stands under the right event, which is not
compared in a file of your own, nor that the agent ran a hook: only a session shows that.

## 5. MINIMAL INTERFACE

**In:** an agent's name. **Out:** its files, the form, and what the person must still do.

The form is `process/AGENT.md`: one line for each fact, `- <name>: <value>`.

| Line | What it says | Read by |
|---|---|---|
| `agent` | the name given to the command | the command, the initializer |
| `checked with` | the version, how it was checked, and when | people |
| `instruction file` | what the agent reads by itself at session start | people |
| `hook file` | the project file that wires the kit's hooks, or `none` | the board report, the landing's advice |
| `session variable` | what names the session to a command, or `KIT_SESSION_ID`, set by whoever starts it | people |
| `fresh reviewer` | how to start a session that wrote none of the code | people |
| `sub-agents` | `told apart` (each has an id of its own in the commit record), or `one session per role` | people, the check |
| `hooks claimed` | which hooks run, by commas: `edit gate`, `hat cleared` (at a new session), `commit record`; or `commit only` | people, the check |
| `permissions` | what a person must allow | people |

With no form, or with that line blank, the hook file is Claude Code's. A path outside the project is not read.

**An agent the kit does not know** gets the form with blanks. The agent fills them and wires its own hook file; the same
command, run again, says what is still blank and whether the named file runs the kit's hooks.

## 5a. THE CHECK

A hook file that is in place looks armed whether or not the agent reads it, and each way it can fail is silent: the edit goes
through, and no record is made. So a second command, run **by the agent**, proves the setup and writes the result under
`## Last check` in the form. The board report holds day one open until it passes. With no form it says one line and holds nothing
open, so a project that finished day one before there was a form stays finished.

- **It judges from git and files, never from what an agent says of itself.** *Why:* one agent tried reported success whatever
  had happened. Check 3 alone asks, because no file shows what a session was given, and its result says so.
- **A claim is tested, and what is not claimed is not asked for.** Checks 7b, 10 and 11 are owed only where the form claims them.
  A claim added later is unproven until the check runs again.
- **A pass needs evidence that the guard spoke,** never the absence of damage. *Why:* an agent that did not try the edit leaves
  the file unchanged too.
- **The project's board, trunk and branches are not touched.** Cards move and land in a throwaway clone with its own remote and a
  gate of its own; an agent commits in a detached worktree, since the record hook reads the repository of the session's folder.
- **No landing reads the result.** *Why:* the kit's promises rest on the git hooks and the scripts, and a file an agent writes is
  no gate.

| Id | What is shown | Who acts |
|---|---|---|
| 1, 4, 13 | the tools run; `core.hooksPath` is the kit's; the kit's scripts, skills and process files are as they shipped, or a change is named in `process/LOCAL-PROCEDURES.md` | the script |
| 5a, 5b, 5c | a commit with no hat, and one under an undeclared role, are refused; a right one is taken | the script, then the agent's own commit |
| 8, 9 | the landing refuses a verdict by the code's author; a red trunk stops a card | the script |
| 2, 6, 10 | the edit tool works; a commit names its session; an edit with no hat is refused | the session |
| 7b | two sub-agents are two identities | two sub-agents |
| 3, 7, 11 | a new session has `AGENTS.md`, is another identity, and began with no hat | a person starts it |
| 12, 14 | whether a push would be taken; 14, whether the context is as large as claimed, is not tried, for it would cost a session its context | reported only |

It exits 3 while an act is left, and prints that act. It refuses in a shell that is not a session of the form's agent.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/agent-setup.sh` — KIT-CLASS: KIT. The command: `--print` shows, `--yes` skips the question.
- `scripts/lib/agent-form.sh` — KIT-CLASS: KIT. Each agent's text, the form's reader and the writer. `scripts/kit-init.sh`
  writes through it; `scripts/check-board.sh` and `scripts/lib/agent-record.sh` ask it for the hook file.
- `scripts/agent-check.sh` — KIT-CLASS: KIT. The check (§ 5a); the list of what a form owes is the library's, for the board too.
- `process/templates/AGENT.template.md` — KIT-CLASS: KIT. The form's shape.
- `scripts/hooks/agent-message.sh` — KIT-CLASS: KIT. What every hook file but Claude Code's calls
  ([role-gate.md](role-gate.md) § 6).
