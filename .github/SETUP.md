# Set it up

For an AI agent that is setting the kit up for a person, and for a person who would rather do it by hand. For whether to use it at
all, see [About the kit](ABOUT.md). If you cannot edit files and run commands on the person's computer, stop here and say so.

**Where this page and the kit you downloaded differ, the kit is right.**

## 1. Which case is this?

| In the project's folder | Do |
|---|---|
| `process/KIT-VERSION` exists | **The kit is here already.** If setup was never finished (`AGENTS.md` still says so in its first lines), go to step 6 or 8. If the person wants a newer version, that is an upgrade: follow [How to upgrade](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/KIT-RELEASE-NOTES.md#how-to-upgrade-an-adopted-project), or have one session follow [the upgrade brief](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/UPGRADE-SEAT.md). Never copy a new version over the old one |
| Nothing, or an empty folder | A new project: go on |
| Code, without the kit | An existing project: go on, and read [An existing project](#an-existing-project) before step 4 |

## 2. Check the machine

```sh
uname -s
git --version
bash --version
command -v unzip perl
git config user.name
git config user.email
```

- **System:** macOS, Linux, or Windows through WSL 2 with the project under WSL's own `~/`, not `/mnt/c`. Git Bash, MSYS2 and Cygwin are refused.
- **Git**, and **bash 3.2 or later** (what macOS ships is enough). The two `git config` lines must print a name and an email; if not, ask the person for them.
- **`unzip`**, or another tool that keeps names starting with a dot and the executable bits. **`perl`**, for the kit's own self-test at the end of setup; macOS has it.
- **Claude Code:** v2.1.277 or later (`claude --version`). An older one does not read `AGENTS.md`, and does not say so.
- **A `CLAUDE.md`** in the folder or in one above it stops Claude Code reading `AGENTS.md` by itself. Then the project's own `CLAUDE.md`, beside `AGENTS.md`, must hold the line `@AGENTS.md`; make the file if it is not there. For another agent that does not read `AGENTS.md` by itself, put
  this line in the file it does read: "Read `AGENTS.md` first and follow it."

If something is missing, tell the person what to install and wait. Install nothing they have not agreed to.

## 3. Ask the person

Ask in one message, in plain words, and give the default. Setup writes these values once and refuses to run a second time.

| Ask | Default, or how to choose |
|---|---|
| What is the project called? | The folder's name |
| A short prefix for work items, such as `SHOP`, giving `SHOP-001`. Letters and digits, starting with a letter | Suggest one from the name |
| Where should the project live online, for example on GitHub? If somewhere: please make an **empty** repository there and send me its address | "Nowhere yet" is fine: it is kept in a second folder on this computer, and can move later |
| What command runs the tests? | None yet is fine for a new project: no code lands until one is declared |
| The kit switches on small checks around my edits and commands. Is that all right? | Yes. Use `--no-hooks` only if the person says no |

For the main branch's name, take `main` unless the person or the repository has another. What the project is, and what it must do, comes later (step 8).

**Say before you start** that the setup commits and pushes to that repository. To keep setup out of the published history, first read
[Hosting § 3.1](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/GIT-HOSTING.md#31-if-your-first-published-commit-must-be-your-projects-own).

## 4. Get the newest release and put it in place

Take the zip from the [Releases page](https://github.com/mingtc/sdlc_dev_kit/releases), not a clone: a clone is the kit's source. Run as one
block, with your own path on the last line:

```sh
work=$(mktemp -d) &&
url=$(curl -fsSL https://api.github.com/repos/mingtc/sdlc_dev_kit/releases/latest |
  sed -n 's/.*"browser_download_url": *"\([^"]*project-kit-v[^"]*\.zip\)".*/\1/p') &&
curl -fsSL -o "$work/kit.zip" "$url" &&
unzip -q "$work/kit.zip" -d "$work/kit" &&
bash "$work/kit/install-kit.sh" /path/to/your-project
```

No network access? Ask the person to download the newest `project-kit-v….zip` in a browser, and unzip that into an empty folder outside the project.

The installer copies the kit and checks the copy. It overwrites nothing: if another file is in the way, it copies nothing and names the file.
**Do not copy the files yourself** by dragging or with `cp *`: that drops every name that starts with a dot, and those are needed.

## 5. Make the repository

May you write to `.git`? By default Codex and Antigravity may not. Then give the person the commands of steps 5 and 6 to paste, in the project's folder.

A new project (`-b` needs git 2.28 or later; before that, run `git init` and then `git symbolic-ref HEAD refs/heads/main`):

```sh
cd /path/to/your-project
git init -b main
git add -A && KIT_COMMIT_HAT=PM git commit -m '[PM] init'
```

"Nowhere yet": make the second folder outside the project, and use its full path as the address.

```sh
git init --bare -q /full/path/to/your-project.git
git -C /full/path/to/your-project.git symbolic-ref HEAD refs/heads/main
```

Then, in both cases:

```sh
git remote add origin <address-or-full-path>
git push -u origin main
git remote set-head origin main
```

The last line matters: without it the next step refuses. Never force a push to get past a repository that is not empty; ask.

## 6. Run the setup script

In the project's folder, with the values from step 3:

```sh
./scripts/kit-init.sh --prefix SHOP --trunk main --project-name 'My shop' --gate-command 'npm test'
```

- **No test command yet?** Leave `--gate-command` out, and list the checks in `scripts/verify.sh` before the first code lands. A command
  with shell signs such as `&&` or `|` is refused: put it in a script and name the script.
- **The checks need installed packages?** Add `--prep-command '<install command>'`. The checks run in a fresh copy that has none.
- **Which agent?** It takes the one whose session it runs in, else Claude Code. A person running it in their own terminal for
  another agent adds `--agent codex`, `--agent antigravity` or `--agent <its name>`.
- `./scripts/kit-init.sh --help` has every option, such as a different set of roles or an optional module.

It commits and pushes, tries itself out with a throwaway card, and ends by printing what is left to do. **If it refuses,** read the
reason and do what follows `Next:`. If it wrote nothing, fix the cause and run it again. If it stopped half way, follow what it printed; do not just run it again.

## 7. What differs by agent

| Agent | After the setup script |
|---|---|
| Claude Code | Restart the session: hooks are read when it starts |
| Codex | The person trusts the project, then trusts each hook in `/hooks`. The network is closed until they open it, so a push to a server fails before that. Not tested with a live session |
| Antigravity | The person trusts the folder, and allows the listed commands and writing to the project's `.git` in their own settings |
| Any other | Setup writes `process/AGENT.md`. Fill its blanks, wire your own hook file as it says, and have the person run `./scripts/agent-setup.sh <your agent's name>` again |

`./scripts/agent-setup.sh --print <agent>` only shows what would be written. Without `--print` it is for the person's own terminal and
refuses inside an agent's session: do not look for another way in.

### What only the person can do

| Act | How to ask |
|---|---|
| Decide what is built, and approve the first PRD | One message in plain words with everything the PRD says that they did not say, and "is each of these right?" Only their yes approves it |
| Make an online repository, and give you access to it | "Please make an empty repository and send me its address. Do not add a README there" |
| Run a command you are refused | Give the exact command, where to paste it, and what it does. One command at a time |
| Trust the folder and the hooks, or allow a setting | Say which screen or file, what to allow, and why |
| Restart the session, or start a second one | "Please close this conversation, open a new one in the same folder, and say: Read AGENTS.md and go on with the setup" |
| Say yes to an optional module, or to `--no-hooks` | Say what it needs, or what is lost |
| Choose which models do which work | Offer a default: one strong model for everything to begin with. Then `./scripts/set-models.sh`, whose `--help` says how |

Never answer one of these for them. If nobody is there to answer, write the questions in a file, say where it is, and stop.

## 8. Go on with the kit's own guide

Read `AGENTS.md` in the project, and then **`process/SEED.md`: go on from the rest of its step 2.** From here it is the authority, not this page. It covers:

- filling in the settings the script left open, and the project's own page (`PROJECT.md`), from a talk with the person;
- replacing `AGENTS.md` with the project's own, and filling the project's `README.md`;
- the first PRD, and one small card taken from start to finish, with its review in another session or by a sub-agent.

If the session was restarted, `/start` in Claude Code, or "Read AGENTS.md and set this project up" in any agent, picks it up again.

## 9. How to tell that it worked

**After step 6:** the script ended with exit status 0 and said that its self-check passed; `git status` is clean; and
`git ls-remote origin` lists the main branch.

**At the end of setup:**

- `./scripts/agent-check.sh`, run in a session of the agent, has passed. It tests whether the hooks really hold this agent, and asks
  the person to start a second session along the way. With `--no-hooks` nothing waits for it.
- `./scripts/check-board.sh` reports the board clean and the first day finished. It reads shape, not sense, so read the documents once too.
- One card has gone through review and landed.
- The core of the kit's self-test has passed once: `./scripts/pack.sh unpack --all`, then `./scripts/test/run.sh --core`. It takes minutes (about seven
  on a fast Mac, December 2026); let nothing else write in that folder meanwhile. A good run has 0 FAIL in its `summary:` line and **ends with exit status 3**,
  which only says that a part of the list ran. Before you commit, `./scripts/pack.sh remove <name>` for each pack you do not keep.
  Without the unpacking, most of it does not run. Without `--core`, every test runs, which takes hours; setup does not ask for that.

Section "Day one is done when" of `process/SEED.md` is the full list. Tell the person in plain words what is done and what is not.
**Do not call the setup finished on the script's word alone.**

## An existing project

- **It is less tried than a new one** ([About the kit](ABOUT.md#limits-and-known-gaps)). Work on a branch or a copy first if the person is unsure.
- **Look first:** `git status` (start from a clean tree), `git config core.hooksPath` and `.git/hooks`, rules on the main branch, and files the kit
  also brings, such as `README.md`, `.gitignore`, `AGENTS.md`, `setup.sh`, `scripts/` or `docs/`.
- **The main branch must take direct pushes.** If the host demands a pull request, the kit cannot land work there. Tell the person before you go on.
- **Files in the way:** the installer names them and copies nothing. Move those files out of the folder, run it again, and merge them back by hand. Keep the
  project's README. Keep its `.gitignore` too, and add the kit's lines to it.
- **Existing git hooks stop running.** The setup script points git at `scripts/githooks/`. Show the person which hooks there were, and agree how to keep them.
- **In step 5,** skip `git init`, and `git remote add` if there is a remote. Commit with `git add -A && KIT_COMMIT_HAT=PM git commit -m '[PM] add the kit'`, push,
  and run the `set-head` line. Use the project's own main branch throughout.
- **History and code stay as they are.** The board starts empty; do not make cards for old work.

## If the person changes their mind

There is no removal script. `process/KIT-MANIFEST` lists the files the kit brought; in an existing project some of those names, such as
`README.md`, are the project's own files, so do not delete by that list blindly. Once setup has pushed, undo it with new commits, not by rewriting what was pushed.
Running `./scripts/kit-init.sh` again writes nothing and prints the commands that undo what it committed.
The setup script also set git's `core.hooksPath`; put back what was there before. Ask before you delete anything.
