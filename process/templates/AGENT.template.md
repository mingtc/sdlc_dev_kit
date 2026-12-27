<!-- KIT-CLASS: KIT — a blank shape. Travels unedited; ./scripts/agent-setup.sh <agent> copies it to process/AGENT.md and fills it for the agents it knows. -->
<!-- LINKS IN THIS FILE ARE RELATIVE TO WHERE IT LANDS — process/ — NOT to the directory it
     sits in. A link written for where the template SITS resolves while you read it here and
     is dead in every copy an adopter makes: it passes a link check run in the kit and fails
     the only reader who matters. The self-test reads this line to know where to resolve from,
     so keep its shape. -->
# The agent this project runs under

Facts about one agent, for a person and for the kit's scripts. No rule and no gate is here, and no model: those are in
[`MODELS.md`](MODELS.md). A line is `- <name>: <value>` on one line; the scripts read `agent`, `hook file`,
`sub-agents` and `hooks claimed`, and `./scripts/agent-check.sh` writes its result below. What each line means: [`contracts/agent-setup.md`](contracts/agent-setup.md) § 5.

- agent: <the name you give ./scripts/agent-setup.sh>
- checked with: <the version, how it was checked, and when>
- instruction file: <the file it reads by itself at session start>
- hook file: <the project file that wires scripts/hooks/, or none>
- session variable: <the variable its commands see that names the session, or KIT_SESSION_ID, which whoever starts the session sets>
- fresh reviewer: <the command or act that starts a session which wrote none of the code>
- sub-agents: <told apart, or: one session per role>
- hooks claimed: <edit gate, hat cleared, commit record: those that run; or: commit only, or: none>
- permissions: <what a person must allow before it can commit, land and push>
