<!-- KIT-CLASS: KIT — the kit's front page. Scaffolding: REPLACE-class, like AGENTS.md.
     See process/EXTRACTION.md § The second axis: DISPOSITION. -->
<!-- KIT-DISPOSITION: REPLACE — the replace-me notice is the body; the BOOTSTRAP-SCAFFOLDING line
     below is the sentinel a tool reads (EXTRACTION.md § The marker and graduation). -->
<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->
# The SDLC dev kit

**Files you add to a project, so that the AI agent building your software works step by step and has its work checked.**
(SDLC: software development life cycle.)

> **This page is about the kit.** Do not edit it: when you set a project up, `scripts/kit-init.sh` puts the project's own
> README in its place, and you fill that in at step 5 of [`process/SEED.md`](process/SEED.md). What you still need from
> here afterwards is in [`process/README.md`](process/README.md).

## What it is

You can ask an AI agent for a piece of software and get something that works, often the same day. Keeping it
working is harder. A few weeks in, a new conversation doesn't know what you agreed in the last one. The agent
says something is finished, and it isn't. You no longer remember why a thing was built the way it was.

This kit is a folder of written instructions and small scripts that you add to your project. Your agent reads
them and follows them: find out what you want, build it in small pieces, have each piece checked, and write
down what was decided. Those notes stay in the project, where you and the next conversation can read them.

It does not make the agent cleverer, and it will not catch every mistake. You still decide what gets built.
Setting it up takes a few commands in a terminal, then a conversation.

- **For:** one person, or a small team, starting a project and leaving much of the building to agents.
- **Not:** a starter app. It holds no product code, and it does not choose a programming language for you.

## What it does

Say you want a booking page for a small yoga studio.

- **It asks before it builds.** Who can book? Can they cancel, and until when? Your answers become a short
  document that you can read and correct.
- **It works in small pieces.** One might be "a member can cancel up to two hours before class". Each has a page
  that says what must be true when it is done. The page moves through folders with names like `todo`,
  `in_progress` and `done`, so you can look and see where things stand.
- **Another agent checks the work.** It did not write the code. It goes through that page and records what it
  found for each point. The script that adds the code to your project refuses if a point has no record, or if
  the project's own tests fail.
- **It keeps the reasons.** You chose two hours, not a day, because members' plans change late. That goes in a
  list of decisions, where a later conversation can look it up.

In more technical terms:

- **Specs:** features and stories have ids, and work items cite them. A small change needs no spec.
- **Board:** a work item is a file, and its folder is its status. One script moves it; a report shows where the
  board and the work disagree.
- **Roles:** product, development, review, coordination and others. Each is a document, and an agent works in one
  role at a time.
- **Review:** tests come first, and every acceptance criterion needs recorded evidence. The checks guard against
  accidents, not against someone who commits to the main branch by hand to go round them.
- **Optional modules**, off until you ask: [`process/MODULES.md`](process/MODULES.md) lists them and what each needs.

## Requirements

| | |
|---|---|
| System | macOS, Linux, or Windows through WSL 2, with the project in WSL's own filesystem (`~/…`), not under `/mnt/c`, where file permissions are lost and `A.md` and `a.md` are one file. Native Windows (Git Bash, PowerShell) is not supported. |
| Tools | git, and bash 3.2 or later. `unzip` (or another zip tool) for the download, and `perl` for the kit's self-test, which day one runs. A module may need more. |
| Repository | A git remote whose main branch you may push to. An empty (bare) repository in another folder on your own disk is enough; no hosting service is needed. |
| Agent | One that can edit files and run commands. We recommend frontier models, such as Claude, Gemini and Codex, and aim to work with any agent ([`process/MANUAL.md`](process/MANUAL.md) § What the kit needs of an agent). If yours does not read `AGENTS.md` by itself, give it one line in the file it does read: "Read `AGENTS.md` first and follow it." |
| Claude Code | v2.1.277 or later: an older one does not read `AGENTS.md`, and does not say so. If you have a `CLAUDE.md` or `CLAUDE.local.md`, here, in `.claude/` or in a folder above, the `CLAUDE.md` here must hold the line `@AGENTS.md`: make one if there is none. |
| Another agent | The kit writes the hooks for Antigravity or Codex, neither tested with a live session. For any other it writes a short form, `process/AGENT.md`, for your agent to fill. Have work reviewed in a separate session. Where the kit cannot tell the reviewer from the author, it refuses and says what to do next. |

## Install

Take the newest `project-kit-v….zip` from the [Releases page](https://github.com/mingtc/sdlc_dev_kit/releases). (A
clone of that repository is the kit's source, not the form to install.) Then, with your own version and folders:

```sh
unzip -q project-kit-vX.Y.Z.zip -d /path/to/scratch
bash /path/to/scratch/install-kit.sh /path/to/your-project
cd /path/to/your-project
```

The installer never overwrites a file. If a different one is in the way it names it and copies nothing, and you
merge the two by hand. **Do not copy the kit by dragging it or with `cp *`:** that drops every file and folder whose
name starts with a dot.

## Use

Open the project folder in your agent and say **"Read AGENTS.md and set this project up."** In Claude Code, `/start`
does the same. The agent then:

1. asks for a name, a short prefix for work items and your test command, and sets the repository up;
2. asks what you are building and for whom, and writes it down;
3. writes down with you what the first version must do (a spec), and takes one small item from start to finish to
   prove it all works.

On a later day, open the folder and say **"Read AGENTS.md and tell me what is next"** (in Claude Code, `/start`): the
agent looks at where the work stands and offers what to do.

Setup also wires hooks: small checks that run by themselves when the agent commits, and around its edits and commands.
The agent's hooks are on by default, and setup ends by printing what you must still do for them; `--no-hooks` on
`./scripts/kit-init.sh` leaves them off.

## Day one, the mechanical version

The agent does this for you, unless it may not write to `.git`: by default Codex and Antigravity may not. Then run the
first two steps by hand, in the project folder; `./scripts/agent-setup.sh --print <agent>` says what to allow for the rest.

**1. The repository.** Name the main branch as you create it (the kit's documents call it the trunk), then commit the kit
as it came; `PM` is the role you commit in. (`-b` needs git 2.28 or newer; on an older one,
`git symbolic-ref HEAD refs/heads/main` right after a plain `git init` does the same.)

```sh
git init -b main
git add -A && KIT_COMMIT_HAT=PM git commit -m '[PM] init'
```

The push below and step 2 publish setup commits. To keep them out of what you publish, first read
[`process/GIT-HOSTING.md`](process/GIT-HOSTING.md) § 3.1.

If the remote is to be a folder on your own disk, create it now, so that the HEAD of the bare side names the trunk
([`process/GIT-HOSTING.md`](process/GIT-HOSTING.md) § 3 says why):

```sh
git init --bare -q /abs/path/to/<project>.git
git -C /abs/path/to/<project>.git symbolic-ref HEAD refs/heads/main
```

Connect the remote and push. Without the last line git says nothing, but step 2 refuses and prints the cure:

```sh
git remote add origin <url-or-ABSOLUTE-path-to-a-bare-repo>
git push -u origin main
git remote set-head origin main
```

**2. Your values:** a prefix for work items, the main branch, and the command that runs your tests (`--help` has every option).
It runs once; choose first:

- **Your agent.** Run in your own terminal, it wires Claude Code. For another agent add `--agent codex`,
  `--agent antigravity`, or `--agent` and your agent's own name.
- **No test command yet?** Leave that option out and list your checks in `scripts/verify.sh` later: until that file has
  one, no code lands.

```sh
./scripts/kit-init.sh --prefix XYZ --trunk main --gate-command '<your test command>'
```

Then go on from the rest of step 2 of [`process/SEED.md`](process/SEED.md).

## Status

Before version 1.0, and still changing. This copy's version is in [`process/KIT-VERSION`](process/KIT-VERSION).
[`process/KIT-RELEASE-NOTES.md`](process/KIT-RELEASE-NOTES.md) says what changed, whether a release was tested on
Linux, and how to upgrade.

## Documentation

To set a project up: [`process/SEED.md`](process/SEED.md). To look something up:
[`process/MANUAL.md`](process/MANUAL.md). [`process/README.md`](process/README.md) lists the rest, and says which files
are the kit's.

## Development

To test the kit on your machine, run `./scripts/test/run.sh` in a project made from the zip: a short smoke test,
which needs perl. After `./scripts/pack.sh unpack --all` the same command runs every test, which takes hours, and
`--core` runs a part of them in minutes (about seven on a fast Mac, December 2026). Run it as an ordinary user, not root; in a container, start with an init
(`docker run --init`).

## Release history

| Version | Date | What it brought |
|---|---|---|
| [0.17.1](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.17.1) | 27 Dec 2026 | Shortens the self-test of a new project from hours to minutes, and mends faults that a first-time user and an outside review found in 0.17.0. |
| [0.17.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.17.0) | 26 Dec 2026 | Can be set up for other AI agents besides Claude Code, tests whether its safety checks really hold your agent, and compares finished work with what you asked for. |
| [0.16.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.16.0) | 24 Dec 2026 | Refuses code when it cannot tell who checked it, adds an installer, and lets you answer an agent's question point by point. |
| [0.15.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.15.0) | 14 Dec 2026 | Changes to requirements become work items of their own, and checks that need a secret key can run from a list you approve. |
| [0.14.6](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.14.6) | 11 Dec 2026 | An agent working unsupervised can start your program to test it, through one script that you write and it may not edit. |

The newest five versions. [All releases](https://github.com/mingtc/sdlc_dev_kit/releases).

## License

The kit's scripts (the two you fill in included), rules and skills are [MIT](process/licences/LICENSE). The templates
and the starter documents you fill in are [CC0](process/licences/LICENSE-CONTENT). The kit's license files are in `process/licences/` and cover only the kit's part.
**Your project's license is yours to choose:** put it in a `LICENSE` of your own at the root and name it in your README.

The development skills are adapted from [superpowers](https://github.com/obra/superpowers) by Jesse Vincent (MIT).
Two product skills are adapted from Apache-2.0 work, and the design module carries Apache-2.0 code
([`LICENSE-THIRD-PARTY`](process/licences/LICENSE-THIRD-PARTY)). Where each skill came from, and what was changed:
[`.claude/skills/README.md`](.claude/skills/README.md) § Provenance & licensing.
