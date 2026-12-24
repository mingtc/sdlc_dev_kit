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
| `sub-agents` | `told apart` (each has an id of its own in the commit record), or `one session per role` | people |
| `hooks claimed` | which hooks run, by commas: `edit gate`, `hat cleared` (at a new session), `commit record`; or `commit only` | people |
| `permissions` | what a person must allow | people |

With no form, or with that line blank, the hook file is Claude Code's. A path outside the project is not read.

**Unattended runs.** `--unattended` prints the line that launches the agent with nobody watching, and what then holds it; it writes
nothing, so a session may run it. The unattended profile's `deny` list is the one list for every agent: Claude Code enforces it,
and for another agent the hooks do, for a command and an edit, only while `KIT_UNATTENDED` is `1`. *Why a hook, and not rules in
each agent's own form:* those forms match the opening words of a command and cannot say what most of the list says, one of them
binds attended sessions too, and one sits in a person's own settings. A profile that cannot be read refuses every call but
`./scripts/ask.sh`, since a list that is not read looks the same as one that is. A command is judged as the shell parts it, and what
is still not held the command prints. The line sets no `KIT_SESSION_ID`: it would stand before the agent's own
variable and make its sub-agents one. Allow rules are not applied, since an agent that reads files by command would stand still.

**An agent the kit does not know** gets the form with blanks. The agent fills them and wires its own hook file; the same
command, run again, says what is still blank and whether the named file runs the kit's hooks. An agent with no row in the table of
`scripts/hooks/agent-message.sh` goes on unchecked, and the command says so with it.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/agent-setup.sh` — KIT-CLASS: KIT. The command: `--print` shows, `--yes` skips the question, `--unattended` prints a launch line.
- `scripts/lib/agent-form.sh` — KIT-CLASS: KIT. Each agent's text, the form's reader and the writer. `scripts/kit-init.sh`
  writes through it; `scripts/check-board.sh` and `scripts/lib/agent-record.sh` ask it for the hook file.
- `process/templates/AGENT.template.md` — KIT-CLASS: KIT. The form's shape.
- `scripts/hooks/unattended-rules.sh` — KIT-CLASS: KIT. Reads the deny list and refuses, under `KIT_UNATTENDED=1`.
- `scripts/hooks/agent-message.sh` — KIT-CLASS: KIT. What every hook file but Claude Code's calls
  ([role-gate.md](role-gate.md) § 6).
