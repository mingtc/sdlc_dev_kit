<!-- KIT-CLASS: KIT — the seed's front door. Scaffolding: REPLACE-class, like AGENTS.md.
     See process/EXTRACTION.md § The second axis: DISPOSITION. -->
<!-- KIT-DISPOSITION: REPLACE — the replace-me notice is the body; the BOOTSTRAP-SCAFFOLDING line
     below is the sentinel a tool reads (EXTRACTION.md § The marker and graduation). -->
<!-- BOOTSTRAP-SCAFFOLDING — a tool reads this line. It goes when this file goes. -->
# The SDLC dev kit

A development-process kit for software projects: a kanban board that lives in your filesystem, AI
agent roles (see `.claude/roles/`) that follow a disciplined Dev → QA handoff, and the doctrine
behind why each rule exists. Drop it into a new or empty repository (into an existing one, merge
the kit's root files and directories by hand: `process/KIT-MANIFEST` lists every file), point your agent at it, and it runs the process for you — you run `/start` and
answer its questions.

**Language- and stack-agnostic in its core.** Works with any codebase, any test framework, any forge. The core
requires only **git** and **bash** (the version: [`process/EXTRACTION.md`](process/EXTRACTION.md) § The one file classification convention); an optional module you enable (`process/MODULES.md`) may need more. It runs on
**macOS, Linux, or Windows through WSL 2** (each release's notes say whether its self-test ran on Linux) — on WSL keep the project inside WSL's own filesystem (`~/…`), not under `/mnt/c`, where, by default,
every file reads as executable, a new script is committed without its exec bit, and two names that differ only in letter case
are one file. Native Windows (Git Bash, PowerShell) is not supported.
Run the self-test (`./scripts/test/run.sh`, which needs perl) in a project made from a release zip, as an ordinary user, not
root: the cases that make a file unreadable cannot prove anything as root and say so. It runs the install smoke. The whole list
and `--core` need `./scripts/pack.sh unpack --all` first ([`process/MODULES.md`](process/MODULES.md) § Packs); the whole list takes
hours, `--core` takes minutes and is partial. In a container, start it with an init (`docker run --init`). Built with
[Claude Code](https://claude.com/claude-code) in
mind — that's where the skills, agent definitions and hooks under `.claude/` actually run (the hooks are wired by default:
`kit-init.sh` copies `.claude/settings.json.example` to `.claude/settings.json` unless you pass
`--no-hooks`; `process/MANUAL.md` § The default path is lite says what it wires) — with a
bridge for other agents: day one bootstraps from a single `AGENTS.md`, which Claude Code (**v2.1.277
or later**; an older version silently reads no instructions at all, and `/start` checks this; an existing
`CLAUDE.md` or `CLAUDE.local.md` stops it reading `AGENTS.md` unless it holds the line `@AGENTS.md`) and several other coding agents read by themselves (give one that does not a line in the
file it does read: "Read `AGENTS.md` first and follow it."), and the process itself (the roles, the board, the Dev → QA
boundary) is documented as plain rules any agent can follow even without `.claude/`'s automation.

## Why

Most "AI coding process" advice lives in someone's head or a wiki page an agent never reads. This
kit makes the process itself a filesystem an agent can act on: an issue's *folder* is its status, a
role doc is a worker's actual job description, and a landing gate stands between "Dev says it's
done" and "it's on the trunk." You get a working Dev → QA discipline on day one, in whatever
language or stack you're already using.

**What this is not.** Not a template for an application — it holds no product code. It is the
process a project runs *on*.

## What's in it

**PRDs as code, not prose nobody re-reads.** A PRD isn't a doc you write once and forget — it's a
structured record with a status (`draft` → `approved` → `completed` → `superseded`) and explicit
`supersedes` / `superseded_in_part` links, so when a later decision overturns part of an earlier
spec, that's a recorded edge, not a doc quietly going stale in a drive somewhere. Every feature
inside a PRD gets an id (`F1`, `F2`, …), and every user story under it gets its own
(`F1-S1`, `F1-S2`, …) — **issues cite story ids directly**, so "what does this code change satisfy?"
is a lookup, not an argument. Acceptance criteria are authored on the story and copied onto each issue; the issue's copy is what
the board and the QA verdict check.

**A standing-rulings register, so decisions don't get re-litigated.** `requirements/DECISIONS.md`
answers "what is currently true?" for every ruling that governs the project — one line each: the
decision, one line of why, and its provenance. A ruling is retired, never silently deleted, so the
history of *why things changed* survives even once the thing itself hasn't been true for months.
`requirements/CORPUS.md` is the manifest that keeps every requirements document accounted for, so
nothing just lives in someone's head.

**TDD as the default, not a suggestion.** Write the test, watch it fail, write the minimal code to
pass. The rule is blunt on purpose: *if you didn't watch the test fail, you don't know if it tests
the right thing.* It binds for new features, bug fixes, and refactors alike, with narrow, named
exceptions (throwaway prototypes, generated code) rather than a vague "use your judgment."

**QA verdicts are evidence, not a vibe.** Every issue's QA pass produces a `## QA Verdict` table,
one row per acceptance criterion, each row naming its own verdict, the *kind* of evidence behind it
(one of the kinds `kit_qa_evidence_kinds` reads in `scripts/lib/qa-gate.sh`), and a pointer to that
evidence — so a reviewer checks the row's claim against its own proof, not against a paragraph summarizing it. Verdicts are
one of the stable tokens of [`process/MANUAL.md`](process/MANUAL.md) step 6, and the table
carries a dedicated check for the easy-to-miss failure mode: a new check silently shadowing an older
one's coverage, so the suite stays green while a real gap opens underneath it.

**The kanban board lives in your filesystem — the folder IS the status.** Each status is a
folder under `progress/` (`scripts/lib/status-folders.sh` declares them; `./scripts/move-issue.sh --help`
prints them) — moving an issue between them is the status change, done through one script (never
a bare `mv`) so the move, the issue's own frontmatter, and the commit that recorded it can never
drift apart. A drift report
(`check-board.sh`) catches it, quickly, if they ever do.

**Roles worn as hats, not separate people.** One agent (or one human) can wear any role in
`.claude/roles/` — each a real doc describing that role's actual workflow, not a persona. The **Dev → QA
boundary is hard**: Dev's own "it's done" is never the landing signal, QA's verdict is, and nothing
lands through `finish-pr.sh` without it, hooks on or off. A commit made on the trunk by hand goes
round the landing: there the kit guards against doing it by accident, not on purpose
([`process/contracts/agent-record.md`](process/contracts/agent-record.md) § 2).

## Get it

**The repository you downloaded this zip from is the kit's source; the release zip is what you install.**
Unzip it, then install it into your project with the installer it carries:

```sh
unzip -q project-kit-vX.Y.Z.zip -d /path/to/scratch
bash /path/to/scratch/install-kit.sh /path/to/your-project
cd /path/to/your-project
```

`install-kit.sh` copies every file `process/KIT-MANIFEST` lists, dotfiles included, never overwrites (a file already there with the kit's
bytes is skipped; any other in the way is named and nothing is copied), and checks the copy. Into a new, empty folder, `unzip … -d` straight into it does the same. **Do not
copy the kit with Finder, a drag, or `cp *`:** each drops every path that starts with a dot, `.claude/` and `/start` with it.

(A clone of the repository you downloaded this zip from is the source, not the tested shape: it holds loose the files the zip ships packed, [`process/MODULES.md`](process/MODULES.md) § Packs. To copy one, run `./scripts/kit-manifest.sh` in the clone first; it writes the `process/KIT-MANIFEST` the zip carries.)

## Run it

Open the project in Claude Code (or your agent of choice) and run:

```
/start
```

`/start` checks your environment, looks for any prior work, and either walks you through day one
(a fresh unpack — see [`process/SEED.md`](process/SEED.md)) or shows you what's already running and
what you can do next. That's the whole on-ramp; everything past this point is reference material
for once you're in motion.

## License

Two files, because this kit is two different things at once: [`LICENSE`](LICENSE) (MIT) covers its
mechanism — the scripts, the process doctrine, the skills; [`LICENSE-CONTENT`](LICENSE-CONTENT)
(CC0-1.0, public domain) covers the scaffold content you copy, edit and delete as your own project
replaces it — templates, the bootstrap files. **Your project's own license is
yours to choose; nothing here reaches into it.**

Two PM skills are adapted from Apache-2.0 upstream skills: `.claude/skills/write-spec/` and `.claude/skills/product-brainstorming/` (each directory's `LICENSE` and `NOTICE` say from where and what was changed). The design module carries third-party code under Apache-2.0: its licence and notice are in [`LICENSE-THIRD-PARTY`](LICENSE-THIRD-PARTY).

---

# Reference

Everything below is detail: what `/start` and `process/SEED.md` actually do, file by file, for when
you want to understand the mechanism rather than just run it.

> **This file is a placeholder for yours.** Once you're running, replace it with **your project's**
> README; to keep these instructions, move them to `docs/KIT-README.md` (`docs/README.md` is
> taken) — its links are written for the root and need `../` once moved — and delete this file's
> first five lines: `check-board.sh` reads the REPLACE and BOOTSTRAP-SCAFFOLDING markers anywhere in
> the tree and would report the kept copy as unreplaced scaffolding.

**What this is, in full.** A generic, language-agnostic **development-process kit**: a
filesystem-as-kanban board (the folder a file sits in *is* its status), **roles as hats** (one
worker wears one role at a time, from a doc that is its workflow), a hard **Dev → QA boundary**
with a landing gate, a set of **contract sheets** that say what each gate must guarantee, a set of
**doctrine sheets** that carry the reasoning behind the rules, and **launch-pack orchestration**
for running a batch of work with minimal human relay. Its core assumes **git and bash** ([that floor](process/EXTRACTION.md)) — no
language, no test framework, no hosted forge. *(Optional modules, which ship off, state their own needs
([`process/MODULES.md`](process/MODULES.md)). The hygiene instruments under `scripts/hygiene/` are Python 3,
standard-library only and never a gate, and `brainstorming`'s visual companion wants Node and is opt-in
per question; both are carved out where they live and deletable without loss.)* The primary agent harness is
**Claude Code**, and the `.claude/` machinery here is Claude-specific on purpose; the *contracts*
those files encode (the roles, the commit prefixes, the board rules) bind every agent regardless of
harness — see [`AGENTS.md`](AGENTS.md).

## Day one, the mechanical version

**The copy is already done** — you are looking at the kit, in place. What is left is to give it
your project's values (they go in `scripts/config.sh`, `PROJECT.md` and your gate, never into a kit file) and to prove it works. `/start` walks this with you conversationally;
here is the same sequence as raw commands, for reference or for scripting it yourself:

```sh
# 1. Prerequisites the initializer will not do for you (it guides, it never bootstraps):
git init -b main                                 # -b NAMES the trunk — see the note below
git add -A && KIT_COMMIT_HAT=PM git commit -m '[PM] init'   # the first commit, its hat declared for it
# (a LOCAL bare remote? create it first, per process/GIT-HOSTING.md § 3:
#    git init --bare /abs/path/to/<project>.git
#    git -C /abs/path/to/<project>.git symbolic-ref HEAD refs/heads/main   # the bare side's HEAD names the trunk )
git remote add origin <url-or-ABSOLUTE-path-to-a-bare-repo>
git push -u origin main
git remote set-head origin main                  # ← the step whose absence is SILENT

# 2. Stamp the kit: the issue prefix, the trunk, and your gate runner.
./scripts/kit-init.sh --prefix XYZ --trunk main --gate-command '<your test command>'
./scripts/kit-init.sh --help                     # every option, and the preconditions
```

**Why `-b`.** A bare `git init` puts HEAD on `init.defaultBranch`, still `master` on many machines,
so the first commit lands on `master` and a later `git switch -c main` leaves a `master` nobody asked
for. *(`-b` needs git 2.28 or newer. On older git, `git symbolic-ref HEAD refs/heads/main` right after
`git init` does the same.)*

`--prefix XYZ` makes your issue files `XYZ-001-<slug>.md`; until you run it, `scripts/config.sh`
carries a neutral placeholder; the generic documents say `<PREFIX>` before and after, and `<PREFIX>` is the prefix in `scripts/config.sh`. `--trunk`
is **required and confirmed, never inferred** — if it disagrees with the remote's own HEAD, the initializer
refuses rather than letting the scripts pick. `--prep-command` declares the install step the landing gate's fresh tree needs
(`POST_MERGE_PREP`), when the gate needs one. `--gate-command` declares your first gate (one command, run as
plain words: put shell syntax such as `&&` in a script and name the script): the seed ships
`scripts/verify.sh` as a frame whose gate table is **empty and refuses to run**, and the flag
writes your command into that table as its first record. Drop the flag only if you will
declare your gates in that table by hand before the first landing — never skip both: **the landing gate refuses to land a
branch without an executable, committed gate runner, and an empty frame refuses to run.**

### If your first *published* commit must be your project's own

**A supported variant.** The initializer will not bootstrap: it requires a commit to exist before
it runs, and it then makes and **pushes** its own initialization commit, plus several more while
self-checking. `--skip-self-check` suppresses only the self-check's commits, not the initialization
commit or its push. So on a hosted remote, the earliest history an onlooker sees necessarily begins
with kit scaffolding — which is a reasonable thing to mind for a repository other people will
browse.

The way through is the **local bare repository** the kit already treats as a first-class remote
(§ Git hosting — local-only is a first-class case):

1. Create a throwaway bare repo outside your project by [`process/GIT-HOSTING.md`](process/GIT-HOSTING.md)
   § 3's recipe, and point `origin` at it.
2. Run day one against it exactly as above — `kit-init.sh` gets its full commit-and-push cycle **with
   the self-check intact**, which is the part worth protecting: the self-check is what proves day one
   worked.
3. Author your project's content and drive your first issue.
4. Squash the whole history to a single commit, re-point `origin` at the host, and push that one
   commit; then discard the board worktree's pre-squash history —
   `git -C .kanban-wt reset --hard origin/<trunk>` — or the next board command refuses, and set
   `prd_at:` on every open card to the squash commit, since a clone lacks the commit it names.

**The kit does not do any of step 4 for you, and there is no flag that will.** The squash and the
re-point are the operator's, deliberately: rewriting history is safe *here* only because nothing has
been published yet, and a tool that performed it could not know that. **Write the recipe you used into
`process/LOCAL-PROCEDURES.md`** — it is a local law, not a kit behaviour, and the next person in your
repository will need it.

The initializer **refuses, and writes nothing, on any repository that has already lived** — a board
carrying issue files, a `progress.md` § Log with entries, an `ARCHIVE.md` with an index, or a
`scripts/config.sh` a previous run already stamped. There is no resume path: a half-stamped
repository is worse than an unstamped one.

Then follow [`process/SEED.md`](process/SEED.md) from step 3, in order: it is the order of
operations, and every step there names the authority that holds the law. Wire the runtime half of
[`setup.sh`](setup.sh) whenever your stack is decided.

## Reading order

| # | Read | Why |
|---|---|---|
| 1 | **This file** | What the kit is, and how to stamp it. |
| 2 | [`process/SEED.md`](process/SEED.md) **or** [`process/EXTRACTION.md`](process/EXTRACTION.md) | **SEED** is the *you-have-nothing* path: an empty directory and a sentence. **EXTRACTION** is the *extract-from-a-working-project* path: you have a working repository in front of you and want to know what to copy. Both end in the same place. |
| 3 | [`process/MANUAL.md`](process/MANUAL.md) | **The operating manual** — roles, the board, the Dev → QA boundary, the rituals, the execution discipline. Read the section a step cites. Adopt unedited. |
| 4 | [`AGENTS.md`](AGENTS.md) | **On day one, the bootstrap stub** — it says the project is not set up yet and sends you to [`process/SEED.md`](process/SEED.md). **You replace it** at SEED step 5 with **the adapter** — this project's own law, and the values the manual deliberately does not know — built from [`process/templates/AGENTS-adapter.template.md`](process/templates/AGENTS-adapter.template.md). From then on, read it every session alongside [`PROJECT.md`](PROJECT.md). |

Then, as needed: [`process/contracts/README.md`](process/contracts/README.md) (one sheet per gate —
what must be TRUE, independent of how you implement it), [`process/doctrine/`](process/doctrine/)
(the reasoning behind the standing rules), [`process/templates/`](process/templates/) (the blank
shapes), and [`process/hygiene-checklist.md`](process/hygiene-checklist.md) (the shapes a hygiene
pass looks for, and the instruments that look).

## The board, in one screen

```
progress/todo/          # minted, not started
progress/in_progress/   # someone is wearing a hat over it right now
progress/dev_complete/  # Dev is done; QA has not looked
progress/qa_complete/   # QA passed and landed it
progress/blocked/       # parked, with the blocker written down
progress/done/          # the archive shelf — full bodies, swept off the active board
progress/declined/      # considered and refused, WITH THE REASON WRITTEN DOWN
progress/history/       # rotated slices of progress.md
```

The **folder is the status**; there is no status field to disagree with it. Status changes go
through the board mover (`./scripts/move-issue.sh`), never through `mv` —
[`process/contracts/board-mover.md`](process/contracts/board-mover.md) says why.
`./scripts/check-board.sh` reports drift. [`progress.md`](progress.md) is the running history;
[`ARCHIVE.md`](ARCHIVE.md) is the one-line index of everything swept.

## Git hosting — local-only is a first-class case

**You do not need a hosted forge.** The kit needs an `origin` it can fetch, reset and push through,
and **a bare repository on your own disk is a perfectly good one**: the recipe is
[`process/GIT-HOSTING.md`](process/GIT-HOSTING.md) § 3, and `./scripts/kit-init.sh` prints it when it
refuses.

**GitHub (or any forge) is an OPTIONAL extra**, and everything specific to one lives in the same
file. The landing gate is pure git: it does not call a forge CLI, so nothing in the core path breaks
without one.

## Where the working records go

- [`dev/`](dev/) — dated working notes, assessments, and **handoffs**; every file and split-out
  directory reachable from exactly one row in
  [`dev/README.md`](dev/README.md). No file in `dev/` is a living plan except the newest handoff, the standing queue and a LIVING
  standing handoff (see [`dev/README.md`](dev/README.md)).
  It also holds the directories the process writes into by name — `specs/`, `plans/`, `refactor/`,
  `design-passes/`, `launch/` — so a role doc's stated output path lands somewhere that exists.
- [`docs/`](docs/) — reference material **this project did not write**: a vendor's API guide, a spec
  somebody else owns, an artifact produced to leave the project. Not the working records of building
  — those are `dev/`'s, and [`docs/README.md`](docs/README.md) states the test that tells them apart.
- [`requirements/`](requirements/) — PRDs plus the two registers: the corpus manifest and the
  standing-rulings register.
- [`.claude/`](.claude/) — the Claude Code harness: role docs, issue/PRD templates, agent
  definitions.
- [`scripts/`](scripts/) — the board mover, the id minter, the drift report, the landing gate, the
  initializer, the kit upgrade, the archive sweeps, and the process self-test.
- `consumers/` — ships packed, as an option (the `consumers` pack): `./scripts/pack.sh unpack consumers` only if this
  project ships something someone else installs;
  the doctrine is [`process/doctrine/distribution.md`](process/doctrine/distribution.md).

## Which version of the kit is this, and what changed

- **[`process/KIT-VERSION`](process/KIT-VERSION)** — one line, the version of the process kit this
  tree was cut from: `X.Y.Z` for a release, `X.Y.Z+<tree>` for a build between releases
  ([`process/KIT-RELEASE-NOTES.md`](process/KIT-RELEASE-NOTES.md) § How versions work). It is
  **not** your product's version: yours is whatever the `VERSION_FILES` seam of `scripts/release.sh`
  (the `release` pack) declares, and the two must never be the same file.
- **[`process/KIT-RELEASE-NOTES.md`](process/KIT-RELEASE-NOTES.md)** — what changed in the kit,
  release by release, and **what an adopted project has to do about it**. Upgrading runs the newer
  kit's `scripts/kit-upgrade.sh`, which replaces a file only when you have not changed it (the files
  `kit-init.sh` fills in on day one are yours; every other file it leaves byte-identical to the kit).
- **[`process/KIT-RELEASE-HISTORY.md`](process/KIT-RELEASE-HISTORY.md)** — the Action required entries
  of older releases. `kit-upgrade.sh` reads it with those notes.

## Conventions used throughout

- **`<angle brackets>` are blanks you fill.** `<PREFIX>` is your issue prefix, `<trunk>` your trunk
  branch (default `main`), `<project name>` your project's name.
- **`KIT-CLASS:` markers** at the top of a file say whether it travels to another project:
  **KIT** (travels as-is or as a blank shape), **PROJECT** (yours alone), **MIXED** (a kit
  mechanism with a project-shaped section inside it). Re-mark a file honestly when you change what
  it is. When a file becomes wholly yours its class becomes `PROJECT` and the marker comes off with
  it — that is graduation, and the rule for it is in
  [`process/EXTRACTION.md`](process/EXTRACTION.md) § The second axis: DISPOSITION.
- **Disposition — what state a file must be in before day one is done.** A second axis, answering
  the question the class does not: **KEEP** · **STAMP** · **FILL** · **REPLACE** · **SEED** ·
  **DELETE-IF-UNUSED**. It matters most for **REPLACE**: this `README.md` and the shipped
  `AGENTS.md` are **scaffolding to be thrown away and rewritten**, not files to be edited into
  shape. The axis, its members and what discharges each one are in
  [`process/EXTRACTION.md`](process/EXTRACTION.md) § The second axis: DISPOSITION.
- **Pattern vs instance.** A doctrine sheet's *pattern* section is law and travels verbatim; its
  *instance* section is one project's evidence and travels only as an illustration. When you drop
  an instance, **keep the pattern and keep the why** — that is the supersession law
  ([`process/doctrine/supersession.md`](process/doctrine/supersession.md)), and it applies to this
  kit's own documents as much as to your project's.

## Acknowledgments

The Dev skill set under [`.claude/skills/`](.claude/skills/) — `brainstorming`, `writing-plans`,
`executing-plans`, `subagent-driven-development`, `dispatching-parallel-agents`,
`test-driven-development`, `systematic-debugging`, `verification-before-completion`,
`requesting-code-review`, `receiving-code-review`, `finishing-a-development-branch`
and `using-git-worktrees` — is adapted from the
[**superpowers**](https://github.com/obra/superpowers) collection by Jesse Vincent, MIT-licensed.
Which of them carry local modifications is the `Class` column of the provenance table in
[`.claude/skills/README.md`](.claude/skills/README.md) § Provenance & licensing, which also gives
each skill's provenance; do not re-copy a MIXED skill from upstream blind, because that erases the
local edits.
