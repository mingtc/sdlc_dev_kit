# About the kit

For an AI asked "does this suit my project?", and for anyone who wants the facts. It describes the kit and does not argue
for it: **"no, not for this project" is a good answer, and § Who it suits says when.** To install it, see [Set it up](SETUP.md).

**Before you answer.** Setting the kit up takes an agent that edits files and runs commands on the person's computer. In a chat
window, say so, and name the kind of tool they would need. If you could not open a page, say that too; do not guess what it says.

## In short

- **What:** a development process for AI coding agents and the person they work for. It comes as Markdown documents, templates
  and bash scripts, copied into a project's own git repository. It holds no product code, and picks no language or framework.
- **The idea:** the requirements (PRDs) are the lasting thing. The code is built from them, and may be built again.
- **What it adds:** agreed requirements in files, work as cards on a file-based board, a review by an agent that did
  not write the code, a script that refuses to land work whose review is missing or whose tests fail, and a register of decisions.
- **What it does not do:** it does not make the model more able, it is not a service or a hosted tool, and it does not
  promise that reviewed work is right.
- **Price:** free ([license](#license)), plus time and AI usage: see [What it costs](#what-it-costs).
- **Status:** before version 1.0 and still changing: see [Maturity](#maturity).

## What is in it

| Part | What it is |
|---|---|
| Role documents | Workflows for product (`PM`), coordination (`Orchestrator`), development (`Dev`), review (`QA`), architecture and refactoring. The kit calls a role a *hat*; a session wears one at a time. |
| The board | A work item is a Markdown file (a *card*), and the folder it lies in is its status, from `todo` to `done`. A script moves it, commits and pushes. |
| Requirements | Specs (PRDs) whose stories and acceptance criteria have ids that cards cite, and a register of decisions with their reasons. |
| Scripts | Bash: set up, create and move cards, land code, run the project's checks, report on the board, upgrade the kit. |
| Hooks | Git hooks on commits, and hooks in the agent itself (on by default) around edits and commands. |
| Skills | Written procedures, for example test-first development and debugging. Plain files: an agent with no skills feature opens and follows them. |
| Contracts | One sheet per gate, saying what must hold and when to refuse, so that a project may write its own implementation. |
| Optional modules | Off until the person says yes. [The catalog](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/MODULES.md) lists them and what each needs. |

It is copied in, not installed as a dependency, so the files are the project's to read and change. The kit sends nothing
anywhere: its scripts talk to the project's own git remote. The AI agent has its own data terms.

## How the work flows

**The PRDs are the center.** A PRD (product requirements document) holds stories, and for each story its acceptance criteria:
what must be true when it is done. Beside the PRDs lies the register of decisions, each with its reason, and a PRD cites the ones that
bind it. Work starts from the PRDs, and a change is meant to come back to them.

1. **Agree.** The product role interviews the person and writes the first PRD. It counts as approved only on the person's yes.
2. **Cut cards** from its stories, each with acceptance criteria and the version of the PRD it is checked against.
3. **Build.** One agent works on a branch, by the instructions with a failing test first, then hands over.
4. **Review.** Another session or sub-agent reads the branch, runs the full checks and fills a verdict table: a row for each
   criterion, with evidence such as a quoted line of a test. A failure sends the card back. A question a person must answer is not a pass.
5. **Land.** One script checks the verdict, joins the branch to the newest main branch in a scratch copy, runs the project's
   quick checks on the result, squashes it into one commit, pushes, and moves the card. No pull request is involved.
6. **Record.** Decisions go to the register, session notes to a log, finished cards to an archive.
7. **Change.** Something new gets a new PRD. A change to a PRD that exists is a card of its own, which edits the PRD and adds a dated line
   to its list of changes; building the change is a later card. A decision that is replaced leaves the register, its number is never used again,
   and git keeps the old text.
8. **Read back.** When a PRD's last card has landed, a fresh agent reads what changed in the product since the last such reading. It lists what a
   user could notice and no requirement says, and what goes against one. The second kind becomes bug cards. From the first, one message asks the person what is
   theirs to decide and tells them the rest as decided by default, to overturn if they wish. A reading of the whole product is offered, for example before a release or a rebuild.

**How far that holds.** Changing the PRD first is a written rule. A board report warns when a filed change, an open card and a PRD
disagree, and refuses nothing. Small, well-understood work that no PRD covers needs a card and no PRD, so its behavior stands in the card
and the code only. A small card that changes what a PRD describes must come with a change to that PRD, or say why the PRD stays true.

One session can coordinate steps 3 to 5 for a set of cards: it starts a fresh developer and a fresh reviewer, as sub-agents, for each card. That
procedure is serial: a card lands or is set aside before the next one starts. A person can also open the sessions by hand.

## Rebuilding from the requirements

The claim is that a competent agent can build the product again from its PRDs and its register of decisions. **It promises the same
behavior, not the same code**, and only for behavior that was written down. Nothing in the kit does it by itself.

**What was tried.** Four trials by the kit's makers, each on a small program that agents had built with the kit. In each, fresh AI
sessions got the requirements (PRDs and register), and no code and no tests. In the first three, on command-line programs, they also got the input files
and were told what to name the output, which was then compared with right answers fixed beforehand, the same ones the original was judged by.
In the fourth, on an app with a page, each copy was run and compared with the original on 75 points that a user could notice, fixed beforehand.

| When | Program | Rebuilt by | What was seen |
|---|---|---|---|
| Dec 2026 | A tool-lending list for two volunteers: one web page and a data file, about 500 lines, one PRD | Four sessions of a mid-size Claude model (Sonnet): two from the requirements as they stood, two after a [reading of the whole product](#how-the-work-flows) had filled gaps in them | Differed from the original on 19 and 18 of 75 points before the reading, on 5 and 6 after it. Of the 47 points that the first requirements already stated, 3 and 3 were wrong before and none after. The original's own data file opened in both later copies and in neither earlier one: its layout had not been written down |
| Oct 2026 | Plot offers and a yearly return for an allotment society | Three sessions of a mid-size Claude model (Sonnet 5.5), given one, two and three PRDs: the requirements at three stages | Every result their PRDs covered matched (two, three and four of them), as the original's had. The second needed an extra script of its own to repeat a season from before a rule changed |
| 29 Sep 2026 | A weekly rota for volunteers | One session of the same model | All rules met and every place filled that could be, in all three weeks tried, as in the original. Some of what it had to decide was already in the register, where the PRD did not point to it |
| 25 Sep 2026 | A monthly bulletin from a residents' association's notices | One session of a larger Claude model (Opus) | On the one month tried, all eight items present and the private name kept out. It found that a list of phrases it needed had additions written nowhere |

**What this does not show.**

- **Size.** These were small programs, and only one had a page and stored data. No large program was tried.
- **A rate.** The December trial is one app, one reading and two copies on each side; a difference of a point or two is chance. In each of the first
  two copies, 8 of the differences were on points that an agent had judged beforehand to matter to nobody.
- **Other models, other people.** Claude models built the app, read its requirements and built the copies, and an agent played the owner who answered the reading's questions.
- **That the reading finds everything.** Of the points still different after it, it had called two harmless that were not: members' names in open view on the page, and an address that led a phone to another program.
- **Everything else the original did.** In the first three trials only the output for those inputs was compared: not the code, its speed, its messages, or cases the inputs did not hold.
- **That nothing was open.** Each October session listed more than twenty points it had to settle itself, such as wording, file layout and tests.
- **A sealed room.** The sessions were told to work from that folder alone, and no code was in it.
- **Work with a card and no PRD.** A rebuild from the PRDs would miss it, unless a decision or a PRD also records it.

**To test it on a project.** The cheap first step is the reading of the whole product (step 8 [above](#how-the-work-flows)). Tried
on two practice projects, it found gaps in both; another reader finds other lines, so an empty list proves nothing. The kit also describes an optional exercise, the "regeneration spike": hide one part and its own tests, give a fresh agent
the requirements and the acceptance tests, let it build, and sort the differences. The result is a list of gaps in the requirements; the new code is thrown away. No check or release depends on it.
Its text is in [the calibration sheet](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/doctrine/calibration.md), § A.1 (in a project, inside the `rituals` pack).

## What is enforced, and what is advice

**A script or hook refuses these.** It says what was wrong and what to do next.

| When | Refused if |
|---|---|
| Committing (git hooks) | no role is declared, the subject has no role tag, or the message credits an AI tool as co-author |
| Landing code | the card was not handed over; the verdict table is missing, incomplete, has a failed or undecided row, or cites a line or quote that is not there |
| | the project's quick checks fail on the joined result, could not run, or were never declared |
| | the commit records name one agent as author of both the code and the verdict, or cannot tell who made them |
| | the code changed after the verdict; an acceptance criterion changed with no recorded decision |
| | the project declares its test files, the branch touches one, and the card has no record of breaking the code to see the test fail |
| Passing a card that has no branch | the same verdict table and quick checks |
| Moving a card | to `done` without passing review; to `blocked` or `declined` without a reason |
| Editing, where the agent's hooks are on | no role is declared |

**These are instructions only.** No script checks that they were done, or done well:

- asking the person good questions, writing criteria that matter, and choosing small pieces;
- writing the test before the code;
- the quality of a review. The script sees that a quoted line exists, not that it proves the point;
- the developer's list of choices the criteria left open, and the reading at the end of a PRD (step 8 above);
- the reviewer's full run of the checks. The landing repeats only the quick ones;
- reading the role document, and most of what the manual says about running a session.

**Ways round.** The checks guard against accidents and shortcuts, not against someone set on going round them.
Code committed straight to the main branch is not refused. Git's `--no-verify` skips the commit hooks, and the kit has an escape of
its own for importing others' commits. When the script cannot tell who reviewed, a stated reason lets the work land, and is
recorded. The checks on code changed after the verdict, and on tests, are off until the project says which paths are code and which are tests. A board report shows
some disagreements between the board and the work; it reports and stops nothing.

Sources: the [landing contract](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/contracts/landing-gate.md), the
[agent record](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/contracts/agent-record.md), the
[role gate](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/contracts/role-gate.md), and the script itself,
[`finish-pr.sh`](https://github.com/mingtc/sdlc_dev_kit/blob/main/scripts/finish-pr.sh).

## What it needs

**Of the machine.** macOS, Linux, or Windows through WSL 2 with the project in WSL's own file system. Native Windows, Git Bash
included, is refused. Git, bash 3.2 or later, and `unzip`. The kit's own self-test also needs perl. A module may need more.

**Of the repository.** A git remote whose main branch the project may push to directly. An empty (bare) repository in another
folder on the same disk is enough; no hosting service, token or CI is needed.

**Of the agent.** It must edit files, run shell commands and commit; read `AGENTS.md` at the start of a session, by itself or through one
line in the file it does read; let a second session or a sub-agent do the review; hold a long task, with about 200,000 tokens of
context actually served; and follow exact formats. Frontier models, such as Claude, Gemini and Codex, are recommended. The aim is to work with any agent; that is not a promise.

| Agent | State in December 2026 |
|---|---|
| Claude Code | The most used in the makers' own trials. Hooks are wired by setup. Needs v2.1.277 or later. |
| Antigravity | Hooks are wired by setup, and tested on messages recorded from it. One card landed in a live trial, on an earlier build. The person must allow several things first. |
| Codex | Hooks are written from its documentation and not tested with a live session. The person must allow several things first. |
| Any other | Setup writes a short form, and the agent fills it in and wires its own hooks. Without hooks, and unless each session is given an id, the landing may be unable to tell developer from reviewer, and then refuses. |

**Of the person.** Answers about the product, a yes or no to the PRD, and a few acts an agent cannot do ([the list](SETUP.md#what-only-the-person-can-do)).
They need not read code. Someone must be able to run a command in a terminal when asked.

## What it costs

**Extra steps.** Every code change has a card, a branch, a verdict table and a landing. Every commit has a role.

**Reading.** Agents read the kit's documents before they work. The kit's tests cap this: in December 2026 at about
43 KB for a dispatched developer, 49 KB for a reviewer, 66 KB for a coordinating session and 73 KB for the setup session.

**Files.** Some hundreds of files join the repository, under `process/`, `.claude/`, `scripts/` and a few other folders.

**Time and usage, as measured.** Each is one trial by the kit's makers, not an average. Their raw records are not in the public repository.

| When | What was tried | What was seen |
|---|---|---|
| Oct 2026 | A small Go web service from nothing: eight small cards, a larger Claude model coordinating smaller ones | About 460,000 output tokens, US$27.53 as the tool reported it. Checks, board moves and landings were 26% of those tokens and 15% of the clock time |
| Dec 2026 | One landing on a small board, on a busy Mac, with a trivial check | About 10 seconds. The project's own checks come on top |
| Dec 2026 | A new project, from an empty folder | The first small card landed after 25 minutes. After two hours the kit's own full self-test, which setup asked for then, had not finished. Setup now asks for a part of it, about seven minutes on a fast Mac |
| Dec 2026 | Upgrading a small project to the next release | 11 of 12 required steps in 29 minutes; the last needed an act by the person |

No comparison of one project built with and without the kit is on record, so whether it saves time or money overall is not known.

## Limits and known gaps

- **Reviews miss things.** In the October trial the makers planted faults in copies of the finished code. The project's tests caught 102 of 116.
  Every card had passed review, and 12 of its criteria had passed although a planted fault in them went unseen.
- **"Another agent" may be the same model** in a fresh session. It has not written the code; it can share the same blind spots.
- **It is heavy for small work**, as an agent that tried it on a small command-line tool reported.
  There is a lighter route for small changes, but still a card and a review.
- **New projects are the target.** An existing codebase can take it: the installer overwrites nothing. Some files must then be merged
  by hand, git is pointed at the kit's hooks in place of any the project had, and the board starts empty. This has been tried much less.
- **It lands without pull requests.** It pushes to the main branch, so a host rule that requires a pull request blocks every landing.
- **One machine is assumed for developer and reviewer.** The records of who committed what stay on the machine where a host such as GitHub
  does not accept them. Someone who reviews and lands from another clone must state a reason each time.
- **Card numbers are suggested, not reserved.** Two people creating cards at once can take the same number; the board report finds it.
- **One live session per checkout.** Parallel sessions each need a git worktree of their own.
- **Not supported:** contributing to a main branch someone else owns, such as an open-source project's.
- **Upgrades are work.** An upgrade replaces files the project never changed, and gives the rest as a checklist to merge and act on. An act
  only a person can do, such as turning the agent's hooks on, may go on a card, and the upgrade can end without it.

The makers keep [a list of known debts](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/EXTRACTION.md) in § 4 of the manifest.

## Who it suits, and who it does not

| Situation | What the facts say |
|---|---|
| One person starting something they mean to keep, with agents doing much of the building | What it is made for |
| A small team starting out, on one shared main branch, without required pull requests | Made for this too, with the limits on several machines above |
| A weekend script, a prototype to throw away, a one-off fix | Poor fit. Setup alone has a PRD, a first card taken through review, and a self-test that runs for minutes |
| An existing codebase, one person or a small team | Possible, less tried. Look first at existing hooks, branch rules, and files with the same names |
| A larger team, for example twenty people, on an existing codebase | Poor fit as it stands. Direct pushes, records kept on one machine, a role tag on every person's commits, and no trial at that size on record |
| A fork that sends its work to a project someone else owns | Not supported |
| A project that needs proof against a dishonest insider, or a certified process | Not what it does: its checks can be gone round |
| Someone who wants to approve every line themselves | It works, but its review step repeats what they do |
| A project whose agent cannot run commands, or on native Windows without WSL | Cannot run it |

A project can also take only documents, such as the decision register or the review table; the scripts' checks do not come with them.

## Ask the person first

1. What are you building, and do you mean to keep working on it for more than a few weeks?
2. Is it new, or does code exist? If it exists: does it have git hooks, CI, or rules on the main branch?
3. Who else commits, and from how many computers? Do you need pull requests?
4. How much of the building will an AI do, and which one? Can it run commands on your computer?
5. Which system: macOS, Linux, or Windows with WSL?
6. Has it gone wrong before in ways this addresses: lost agreements, work called done that was not, forgotten reasons?
7. Will you answer questions before anything is built, and accept slower small changes?
8. Is your AI plan's limit already tight?

Questions 2, 3 and 5 can rule it out by themselves. If question 6 is a no, the extra steps may buy little.

## Maturity

- **Before 1.0.** Releases come often, and some ask a project to change something. The
  [release notes](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/KIT-RELEASE-NOTES.md) list those acts under "Action required".
- **How it is tested.** The kit ships a self-test. A release is not made until it passes in a project built from the release file. Each
  release's notes say whether it was also run on Linux. The makers also run trials in which agents set up and build small projects.
- **Where it has been used.** Mostly in the makers' own trials: small, new projects over hours or days. Two other uses had sent feedback by
  December 2026: a one-page website over about three days, and a plugin inside a larger existing codebase over about a week. Both reported many small problems.
- **Not tested, or little:** the kit's hooks in a live session of Codex or Antigravity; the check that ends setup (`agent-check.sh`) with any agent but Claude Code, where it passed in one live trial; unattended runs with any agent but Claude Code; several people on several
  machines; large codebases; months of use; any agent not named above.

## Look further

- [The manual](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/MANUAL.md): how the process works, whole.
- [The setup order](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/SEED.md): what day one asks for, and how it ends.
- [The contracts](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/contracts/README.md): what each check guarantees.
- [Hosting](https://github.com/mingtc/sdlc_dev_kit/blob/main/process/GIT-HOSTING.md): what it asks of git, and what happens when pushes are refused.
- [Releases](https://github.com/mingtc/sdlc_dev_kit/releases): the versions, each with a summary in plain words.

To check a claim here, read the script or contract it is about; where a contract and any other text disagree, the contract is right.
Tell the person which parts you read and which you took from this page.

## License

The scripts, rules and skills are [MIT](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE). The templates and starter documents are
[CC0](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE-CONTENT). They cover the kit's files, not the project's. The development skills are
adapted from [superpowers](https://github.com/obra/superpowers) by Jesse Vincent (MIT); two product skills and the design module carry
Apache-2.0 work ([third-party list](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE-THIRD-PARTY)). Where each skill came from:
[the skills index](https://github.com/mingtc/sdlc_dev_kit/blob/main/.claude/skills/README.md).
