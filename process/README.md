<!-- KIT-CLASS: KIT — what the kit is and which files are its own, for the reader of a project built with it. Travels unedited. -->
# The SDLC dev kit, in this project

This project is built with the SDLC dev kit: written instructions and small scripts that an AI agent follows, so that
it builds software in small pieces and has each piece checked. This page says which files are the kit's, where to look
things up, and how a newer version arrives. What the project itself does is in its own [README](../README.md).

## Whose file is it?

| Where | Whose |
|---|---|
| `process/`, `.claude/`, `scripts/`, `modules/`, the packs ([`MODULES.md`](MODULES.md) § Packs), `consumers/`, `install-kit.sh`, `.gitattributes` | **The kit's.** Leave them unedited and an upgrade replaces them for you; one you changed is handed to you to merge. |
| Inside those: `scripts/config.sh`, `scripts/verify.sh`, `process/ROLES`, `process/MODELS.md`, `process/LOCAL-PROCEDURES.md`, `process/KIT-FEEDBACK.md`, `process/AGENT.md`, `.claude/settings.json` | **Yours to fill:** this project's settings, checks, roles, models, local rules, notes about the kit, and your agent's wiring. |
| `README.md`, `AGENTS.md`, `PROJECT.md`, `progress.md`, `ARCHIVE.md`, and everything the kit did not bring | **Yours.** |
| `setup.sh`, `.gitignore`, `.env.example` | The kit's, each with a part for you to fill. |
| [`requirements/`](../requirements/README.md), [`dev/`](../dev/README.md), [`docs/`](../docs/README.md), `progress/` | The folders are the kit's idea; what is in them is yours: what the product must do and what was decided, working notes, documents others wrote, and the board. |
| [`process/licences/`](licences/) | The kit's licences. They cover the kit's files, not your project; its own `LICENSE` at the root is yours to write. |

In `process/`, `.claude/` and `scripts/` a kit file says so near its top: `KIT-CLASS: KIT` is the kit's, `MIXED` is a kit file
with a part for you to fill, `PROJECT` is yours. Most skills carry no marker: [their README](../.claude/skills/README.md)
has their class. [`EXTRACTION.md`](EXTRACTION.md) says what each file is for, and what must be done with it on day one.

## Where to look

| To | Read |
|---|---|
| Set a project up from nothing | [`SEED.md`](SEED.md) |
| Look up how something works: the board, the roles, review, a session's start and end | [`MANUAL.md`](MANUAL.md), the section you need |
| See what each check guarantees, or do the same without these scripts | [`contracts/`](contracts/README.md) |
| Learn why a rule exists | [`doctrine/`](doctrine/) |
| Copy the blank form of a document | [`templates/`](templates/), and `.claude/templates/` for work items and specs |
| Set up a remote, on your own disk or hosted | [`GIT-HOSTING.md`](GIT-HOSTING.md) |
| Add an optional part | [`MODULES.md`](MODULES.md) |

In all of them `<angle brackets>` are a blank to fill, `<PREFIX>` is the prefix of your work items, and `<trunk>` is your
main branch.

## Version and upgrades

[`KIT-VERSION`](KIT-VERSION) is the kit's version, not your product's.
[`KIT-RELEASE-NOTES.md`](KIT-RELEASE-NOTES.md) says what changed, what a project must do about it, and how to upgrade.
New versions are on the Releases page of <https://github.com/mingtc/sdlc_dev_kit>.

## Credits

The kit's own parts are MIT and CC0; some skills and one module are adapted from others' work.
[`.claude/skills/README.md`](../.claude/skills/README.md) § Provenance & licensing and
[`licences/LICENSE-THIRD-PARTY`](licences/LICENSE-THIRD-PARTY) say whose.
