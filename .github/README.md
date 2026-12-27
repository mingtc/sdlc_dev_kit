# The SDLC dev kit

**A way for you and your AI agents to build software together, from the first idea to finished, checked code.** You agree on what to build, and it is written down in PRDs (product requirements documents). One agent builds from them, another checks the work, and later changes start from them again.

> **Are you an AI, or sending one?** The full facts are here: [About the kit](ABOUT.md) · [Set it up](SETUP.md)

## Without the kit, and with it

The same person asks for the same three things, twice. Watch what happens to the car: in the top row each request goes straight to an AI, and in the bottom row what was agreed is kept on a list and checked each time.

<p align="center"><picture>
  <source media="(max-width: 480px)" srcset="images/car-narrow.svg">
  <img src="images/car.svg" width="1000" alt="Same three requests: a car, bigger tires, make it faster. Just prompting: a blue family car with a roof rack comes back red and without the rack, then as a one-seat racing car, and the family stands in the rain. With the kit: a robot first asks about color, seats and extras, and keeps a list that grows with each request. At the end it is still the blue car with four seats and a roof rack, with bigger tires and a stronger engine, and the family is at the beach.">
</picture></p>

The list is the PRD: what you agree is written there first, and each change is checked against it. The picture is a simplification: the kit writes down and checks, and it cannot promise that nothing else ever changes.

## What this is

Written instructions and small scripts, added to your project's own files, that your AI agents read and follow. It holds no product code and does not pick a programming language for you.

**The PRDs are at the center.** You and your AI write them together, and they count as agreed when you say yes. They are meant to stay current for as long as the project lives. Everything else, the code too, is built from them or supports them.

What is different from just prompting:

- **What you agreed is in files in your project**, with the reasons, so the next conversation can read it.
- **The work is cut into small pieces, called cards.** The agent that checks a card is not the one that built it.
- **Finished code goes into your main branch through a script.** It refuses until each point on the card is recorded as met and your project's own quick checks pass, and it refuses code changed after the check.

Changing the PRD before the code is a rule your agents are told to follow, not a lock. A small job that no PRD covers can go ahead without one.

## Inside one request

<p align="center"><picture>
  <source media="(max-width: 480px)" srcset="images/inside-narrow.svg">
  <img src="images/inside.svg" width="1000" alt="One request in four panels. One, Ask: a person says what she wants, and an agent asks what is missing. Two, Write it down: the answers go into the PRD. Three, Build, then check: one agent builds, and another checks the new and the old. Four, Next request: it goes back to the PRD first.">
</picture></p>

1. **Ask.** You say what you want in your own words. An agent asks about what is missing.
2. **Write it down.** The answers go into the PRD, with what must be true when it is done.
3. **Build, then check.** One agent builds a card, another goes through what it says must be true. What fails goes back.
4. **Next request.** Back to the PRD: a new one, or a change to one.

## Built again from the PRDs

If the PRDs say what matters, the product can be built again from them. In four small trials in 2026, fresh AI sessions got the PRDs and the decisions, but no code.

- **Three command-line programs.** The main results came out right each time. One session found that part of a list it needed had never been written down.
- **One small app, with a page and a data file.** Each rebuilt copy was compared with the original on 75 points. Two copies built from the PRD as it stood differed on 18 and 19 of them. Then a fresh agent compared the PRD with the app, and what was missing was written in. Two copies built after that differed on 5 and 6, and only those two could open the app's own data file.

Expect the same behavior, not the same code or look, and only what was written down. The app was one, and small, and the same family of AI models built it and rebuilt it. Nothing large has been tried, and it happens only when you ask for it. [How it was tried, and the limits](ABOUT.md#rebuilding-from-the-requirements).

To keep a PRD true, a fresh agent reads what changed when its last card is done, and lists what the product does that no PRD says, or that goes against one. Mismatches are filed as bugs. Of the rest, you are asked what is yours to decide and told the others.

## Who does what

- **You** bring the idea, answer the questions, and say yes or no to each PRD.
- **Product** asks, writes the PRDs, and cuts them into cards.
- **The coordinator**, if you start one, hands out the cards.
- **The developer** (Dev) builds a card, and **the reviewer** (QA) checks it.

Apart from you, these are jobs for AI agents. Developer and reviewer may be the same AI model in two separate sessions.

## Ask your AI about it

Copy this into the AI you already use, if it can open web pages.

```text
Read https://github.com/mingtc/sdlc_dev_kit/blob/main/.github/ABOUT.md and tell me whether this kit
suits my project. Ask me what you need to know first, and tell me if the answer is no.
```

## Set it up

Open an empty folder in an AI agent, one that can edit files and run commands on your computer (a chat window alone cannot), and paste this:

```text
Read https://github.com/mingtc/sdlc_dev_kit/blob/main/.github/SETUP.md and set the kit up in this
folder. Ask me about anything that is mine to decide, in plain words.
```

It downloads the kit, asks what you want to build and for whom, writes your first PRD for you to approve, and takes one card all the way through. The kit also tests itself once, which takes minutes. It may ask you to make an empty place online for the project, allow a setting, paste a command, or start a second conversation.

## Is it for you?

- **A good fit:** something new that you mean to keep, built by one person or a small team, with AI doing much of the building.
- **Not a fit:** a quick experiment, a project that someone else owns, or a team whose changes must go through pull requests, since the kit adds finished work straight to the main branch.
- **Less tried:** adding it to code you already have.
- **What it costs and needs:** it is free, but the extra steps take time and use more of your AI plan. It runs on macOS, Linux, or Windows through WSL. We recommend frontier models such as Claude, Gemini and Codex. Setup can switch on its checks in Claude Code, Antigravity or Codex. It is mostly used with Claude Code; Antigravity had one short trial, Codex none. [More on needs and limits](ABOUT.md#what-it-needs).

## Releases and license

| Version | Date | What it brought |
|---|---|---|
| [0.17.2](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.17.2) | 28 Dec 2026 | Corrects the kit's own instructions, which had fallen behind what its tools do, and mends four small faults. |
| [0.17.1](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.17.1) | 27 Dec 2026 | Shortens the self-test of a new project from hours to minutes, and mends faults that a first-time user and an outside review found in 0.17.0. |
| [0.17.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.17.0) | 26 Dec 2026 | Can be set up for other AI agents besides Claude Code, tests whether its safety checks really hold your agent, and compares finished work with what you asked for. |
| [0.16.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.16.0) | 24 Dec 2026 | Refuses code when it cannot tell who checked it, adds an installer, and lets you answer an agent's question point by point. |
| [0.15.0](https://github.com/mingtc/sdlc_dev_kit/releases/tag/v0.15.0) | 14 Dec 2026 | Changes to requirements become work items of their own, and checks that need a secret key can run from a list you approve. |

The newest five; [all releases](https://github.com/mingtc/sdlc_dev_kit/releases). Free to use: [MIT](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE) for the scripts, rules and skills, [CC0](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE-CONTENT) for the templates; some parts are [adapted from others' work](https://github.com/mingtc/sdlc_dev_kit/blob/main/LICENSE-THIRD-PARTY). Your project's license stays yours to choose.
