<!-- KIT-CLASS: KIT — contract sheet: the kit upgrade. See process/EXTRACTION.md. -->
# CONTRACT — the kit upgrade

## 1. PURPOSE

To take a newer kit into a project that runs an older one **without overwriting what the project
made its own**, and without the upgrade's unfinished part living only in somebody's memory.

## 2. HARD INVARIANTS

- **The upgrade runs when the release is held; a deferral is recorded, never asked in the reply.**
  With no leg mid-card, run it when you hold the release and apply its Action required items before
  starting new work. With a leg mid-card, do not change the scripts under it: record the deferral
  now as a one-line work item naming what it waits on, and run the upgrade when the board is next
  quiet; where no session is reading, file it through `scripts/ask.sh` with that as the working
  default. A principal's "eventually" does not override this; it permits a deferral only by those
  routes. A question put in the session's reply never stands in for the record.
  *Why:* a deferral nobody can find is a deferral nobody ends. A recorded item or a filed question
  is read by the next session; a reply, when nobody is watching, is read by no one.
- **A file the project changed is never overwritten.** The merge base is the project's own record of
  every kit file as its release shipped it; a file whose bytes differ from that record is left alone
  and its new version staged beside the tree for a person to merge.
  *Why:* the kit is copied and becomes the project's. An automated overwrite would discard exactly the
  local hardening the kit tells a project to do.
- **A file an older initializer stamped is put back only where it can be SHOWN to hold nothing but the stamps.** `kit-init.sh` no longer writes into
  kit files, but a project it stamped before still holds stamped role documents, card templates, `scripts/config.sh` and (with `--roles`) role-set
  scripts. For each, the upgrade reverses the stamps (the values read as text from the receipt in `scripts/config.sh`) and compares the result with
  the project's own old manifest row; equal means the file is the old shipped copy plus the stamps, so the new copy replaces it (`scripts/config.sh` becomes the
  values stub, its values copied byte for byte beside the library; the role set moves to `process/ROLES`); anything else is left exactly as it is and
  is a merge item that says the kit cannot tell the project's own edits from the stamps, and how to merge. A wrong reverse can only refuse, never replace: the row is the judge. Not a run
  refusal. `scripts/lib/unstamp.sh` carries it.
  *Why:* every later upgrade of a stamped file was a hand merge with no base.
- **The model ladder's rows move once, to the file the project owns.** Where the project's `.claude/roles/orchestrator.md` still holds
  ladder rows and the new kit's holds none, the rows are written, each opened `| **` and otherwise byte for byte, into the new kit's `process/MODELS.md` (added; current where
  an earlier run wrote exactly that), and the role doc is replaced only where putting the blank rows back makes it hash to its old
  manifest row; anything else is a merge item that says to delete the rows. `process/MODELS.md` is written first, so a run killed between
  the two leaves the rows in both files, never in neither; a first upgrade keeps a `process/MODELS.md` that differs from the new copy in
  its rows alone. *Why:* day one filled a kit-owned file, so every upgrade of the role doc was a hand merge.
- **A file the kit did not change is left as the project has it**, edited, not, or deleted, and nothing is said of it; a file the project
  never touched is replaced; one the project deleted and the kit changed is a merge item, its new copy staged; a file new upstream is
  added, unless the project removed its directory (then a merge item). `install-kit.sh` is never
  added: it only puts a kit into a folder that has none. Where another rule here decides a file (scaffolding, a pack's members, the ladder's
  `process/MODELS.md`), that rule holds.
  *Why:* only the three-way comparison tells "the kit moved" from "the project moved"; comparing two
  sides reads every local edit as drift.
- **The files are written in one order**: `scripts/lib/`, then the rest, then `.claude/roles/orchestrator.md`, then
  `scripts/githooks/commit-msg`; the licence files leave the root after the last of these; then come the enabled modules' files, the
  staging directory, the checklist, and after it the modules' records.
  *Why:* a kill anywhere leaves scripts that can read what they were given, and the hook's role line is what a rerun reads the old role set from.
- **Nothing is written through a symbolic link.** A kit path that is a symbolic link in the project, or
  lies under a directory that is one, is a merge item: its new copy is staged and the link is left as it is.
  *Why:* a write through a link lands wherever the link points, which the merge base says nothing about and
  which may be outside the project.
- **An enabled module's placed files are carried by the record, never past an edit.** A module's placed files are
  not in the shipped manifest, so the three-way comparison above cannot see them; `process/MODULES` is their merge
  base, and [`module-lifecycle.md`](module-lifecycle.md) § 2 states the rules for a file. This upgrade's own duties,
  stated here once: stage the module's copy of a file it keeps under `.kit-upgrade/modules/<name>/`; put on the
  checklist the module's own release-notes entries newer than its recorded version, a module whose enable never finished,
  one the new kit no longer ships, and a point whose reader the project's copy of the kit lacks; take the module lock ([`module-lifecycle.md`](module-lifecycle.md) § 3) before it reads the module record, and refuse, before
  writing, when enabled modules are recorded and the machine has no sha256 tool; and write the checklist last, after
  the work order for each module's record, so that a run killed anywhere is finished by running it again.
  *Why:* left alone, a placed file goes stale beside a module whose disarmed copy was refreshed, and no tool but this
  one is placed to say so.
- **A run whose only work is an enabled module's record writes the record and says so.** When the kit's version is
  the one the project records and nothing else is to write, merge, remove or check, but a module's record names another
  version than the kit holds or carries a `pending` section, the run moves the record, names the module, writes no
  checklist and no staging, and tells the adopter to commit `process/MODULES`; there is no `--finish` and no archive.
  A module whose placed files or hosts have uncommitted changes (for example, a killed run's writes) is not that run: it takes the
  full path, whose output says to review the whole diff.
  *Why:* a checklist with no items, a second commit and an archive of nothing cost the adopter three steps for one
  write, and a second such run under the same version was once refused for the archive's name.
- **A file a killed run had already placed reads as current on the run that finishes it, and the summary counts it so.**
  Nothing is written down beforehand: no item asks the adopter to do anything to the files an upgrade placed, since
  nothing arrives stamped, so the count they once carried is not needed. *Why this replaced a record of what arrived:* the
  record existed to size the "stamp what arrived" item after a kill; with that item gone it had no reader.
- **Nothing staged carries a live name.** A staged copy sits inside the project's repository, so it
  is disarmed: no path component a harness loads configuration from, and no file name a harness or
  git reads as configuration or instructions.
  *Why:* under its own name a staged skill or instruction file is loaded as live, and a staged ignore
  file governs the staging tree — a staged `*` would silently drop every staged copy from the commit.
- **A pack is a file with one manifest row; its members are judged by the same three-way rule, and files that moved into one are one item.** The new kit's manifest holds a row for a pack and none for its members, so the old kit's per-file rows would read as "removed upstream". For a pack the new kit ships, the run reads its members from a scratch unpack and derives a row for each: the new hash from the new pack, the old hash from the project's own copy of the old pack when it is what the old manifest says the old kit shipped (every release after the move; the project's last commit when a killed run had replaced it), else from the old manifest's row for the member (the release that moved it). Only a project that holds at least one member has rows: a member it deleted stays deleted; a project holding none gets none. A member new in the pack is added only where the tree can stay whole: in the release that moves the files into the pack it is written beside the loose copies and put on the list the slim command reads, so the tree is whole whether it is slimmed or not; later, it is written when the project holds every member of the old pack, and not when it holds only some (a slimmed tree that kept an edited file is such a tree), where the present members are still judged and one item names the unpack, and the command that slims it again. A member only the old pack held is listed as removed upstream and kept. One checklist item per pack, in place of an item per file, says how many files moved and gives the command that removes the ones byte-equal to the pack's (`xargs git rm -qf -- < .kit-upgrade/moved/<name>.paths`, a list the run wrote: the upgrade itself deletes nothing, and `pack.sh remove` is no route for files git tracks), names the edited ones it keeps, and for a module pack says a loose copy shadows the pack until it is removed. When the old side cannot be told (the project's own old pack was edited, or deleted and committed), no member is added and one item names what was left out. A module the new kit ships in a pack is read where it lies (unpacked into the run's scratch beside the loose ones), so an enabled module is a module the kit ships. An edited pack is a merge item that says never to edit one.
  *Why:* a pack's members have no manifest rows, so without derived rows the rule that keeps an edited file would not reach them, and the old kit's per-file rows would read as a removal of every one. A new member written into a tree that keeps only part of a pack leaves it half loose: the self-test then holds a case list its files do not match.
- **Nothing is deleted.** A file the new kit no longer ships is listed; where the hashes show the
  project changed it, the item says it is the project's own now, never a plain "delete it". A pack it no longer ships is one item, which counts the
  pack's files on disk, says they are the project's own from then on, and prints how to take unused ones out before the pack goes.
  *Why:* the project may depend on it, and a deletion is the one change a reader of the diff can miss.
- **The kit's licence files are the one exception: they move.** `LICENSE`, `LICENSE-CONTENT` and `LICENSE-THIRD-PARTY`, which the
  kit used to put at the project's root, are in `process/licences/`. The run takes each off the root where it is as the old kit
  shipped it, tracked by git, no link, and its new copy stands or is written by this run, and says so, in the checklist too; it writes every new copy first, so a run
  killed between leaves both, and the undo a failed run prints brings them back. One the project wrote or edited is listed as its own.
  The git route's command (`KIT-RELEASE-NOTES.md`) does the same.
  *Why:* npm packs a root `LICENSE` whatever `package.json` lists, and a forge shows it as the project's licence, so leaving the
  move to a checklist item would leave projects published under the kit's name.
- **A new kit file carrying the scaffolding sentinel is never written over a project's own copy of
  that path that has graduated past it** (no sentinel there): neither replace nor add. The checklist
  gets one item instead: `git mv -f CLAUDE.md AGENTS.md` when the path is `AGENTS.md` and the
  project's adapter is still `CLAUDE.md`, otherwise "kept, not replaced". Where the template the project made its
  `AGENTS.md` or `README.md` from changed, the item, or one of its own, prints the command that shows the change.
  *Why:* scaffolding re-arriving in a finished project tells the next agent to start over, and the
  sentinel, not the filename, is what marks scaffolding. The upgrade replaces the template in silence, so without
  the command the project's own file keeps what the template dropped.
- **Everything left to do is written down before the run ends**: one checklist item per Action
  required entry newer than the tree's version, one per merge, removal or kept scaffolding path (the files an add-on's deleted directory leaves, and the files that moved into a pack, are one item each, not one per file), one
  per open card the new kit's checks would refuse or could not read, or whose branch lacks the trunk, one per thing an
  enabled module's new version leaves to a person (one whose enable never finished included), one per pack partly unpacked or whose old
  side cannot be told, one for the merge items whose old shipped copy could not be rebuilt, and each naming where its
  instruction lives. Two equal versions select no Action required entry; the notes' Unreleased section is read only when the new kit is
  a build between releases.
  *Why:* a deferred upgrade carried in a session's working memory is lost at the next handover.
- **A merge item marked done was merged.** The first run records each merge target's sha256 beside the staged copies
  (`.kit-upgrade/merge-shas`, `-` for a file that was absent); finishing refuses (`upgrade-merge-unchanged`) an item
  marked done (any mark but a space or `[k]`: the finish counts every such mark as done) whose file still holds that sha256, since stamping would record the kit's change as taken and never offer
  it again. An item the project means to leave as it is is marked `- [k]` (kept): finishing accepts it and the archive
  lists it. The item for a deleted add-on's directory names no single file and is not judged.
  *Why:* a mark says someone merged; the file is the only witness, and the one case it can refute (nothing changed) is
  the case that loses the change for good.
- **The tree's version is stamped only when every item is marked done**, never by the first run.
  *Why:* a version that moves before the work does tells the next reader the work is done.
- **The marked checklist outlives the upgrade, in the tree.** Finishing moves it to
  `process/upgrades/<from>-to-<to>.md`, and refuses rather than overwrite an archive of that name. When the two versions
  are equal (a second upgrade at the same kit version), it takes the next free name, `<v>-to-<v>-2.md`, then `-3`, and
  refuses none; the line `--finish` prints names the file it wrote.
  *Why:* the branch an upgrade is staged on may be squash-merged, which erases the commits that marked
  each item; the file is then the only record of what was done.
- **The new kit's landing checks judge the project's open cards, and are read from the new kit.** The
  card checks of [`landing-gate.md`](landing-gate.md) § 3 (`forks:`, QA Verdict, Ablation, the mutant files' format) run over every `.md` file in `in_progress/`, `dev_complete/` and
  `blocked/` that has a branch, headed by a comment or not (the QA Verdict where QA has filled a verdict
  cell, the Ablation only at `dev_complete/`), from a copy of the new kit's `scripts/lib/`
  staged in `.kit-upgrade/lib/`. A QA Verdict table with no verdict cell filled (the template's, or none) has nothing to judge: the
  check skips it, the staging summary counts the cards it skipped, and each is judged at its own landing.
  A table with any verdict cell filled is judged whole. The check for a card template's own text (`card-template-placeholder`) reads
  every card in those three columns, with a branch or not, and every slice in `progress/subtasks/<parent>/in_progress/` and
  `blocked/`, which gets no other check here. `todo/` is not read (no branch, no work),
  and the staging summary counts the cards it left unread. A card they would refuse is one checklist item naming the rule id, and finishing refuses while any
  still would. A card whose branch resolves to no branch, a file with no frontmatter, or a project with no
  trunk branch, gets an item saying the checks did not run; it is never counted as passing. A card whose branch
  does not contain the trunk gets an item saying so: its owner brings the trunk into it before it is switched to
  where the hooks run, or it is reviewed from a worktree; the seat does neither.
  *Why:* a landing check never reads its own rule from the tree it judges, and an upgrade's own landing
  runs the gates the project had before it, so nothing else ever tests an in-flight card against the
  rules the project has just adopted. An unreviewed table has no verdict to judge, and the landing
  that reviews it runs the same checks, so skipping it loses no rule and an upgrade need not wait on a
  review by another hat. A column left out would be a place to move a card to avoid the checks; `todo/` can stay
  out because a card skipped there is judged by the same checks at its landing, so moving one gains nothing. A branch that predates the upgrade runs its own older hooks wherever it is
  switched to.
- **A marked Action required item is checked where the new kit can check it, and is recorded as declared
  where it cannot.** Finishing runs the `Verify:` command (§ 7) of every Action required item and
  refuses while one fails; the archived checklist names each item as verified, or as declared and
  unverified. An item never counts as verified without a command that ran. The items run are the ones
  the first run staged, not the ones the checklist still holds: a checklist that lost one is refused.
  *Why:* a mark says someone said the work is done; only a command reads the tree. Without the check,
  an item marked and not done stamps the version over the undone work.
- **The first run is the new kit's, against a tree it is not inside.** The tree being upgraded is named
  explicitly; the code that runs is the new release's. `--finish` runs from either copy: the project's own scripts are the new ones by then.
  *Why:* a tree older than the upgrade tool has none of its own, and the copy inside a tree is the
  release being left.
- **It never commits, and never runs when the paths it writes hold uncommitted work.** A change that is only a block of
  an enabled module, written by an earlier run of this upgrade that was killed (the record's `pending` section names the
  block and the sha256 it holds), is that run's work and not the project's: running the upgrade again finishes it.
  The refusal names the paths that are the project's, so that committing or stashing those alone leaves the killed
  run's work for the rerun.
  *Why:* the upgrade is ordinary work that goes through the project's own board and gates; and
  backing it out must never discard work of the project's. A rerun that refused the killed run's own blocks in a file
  two modules share would leave the upgrade unfinishable short of committing half of it, and a stash of the whole tree
  would take the killed run's tracked changes and leave the files it wrote, so the scan would read those as the project's.
- **A version is read in both forms** — a release, and a build between releases
  (`KIT-RELEASE-NOTES.md` § How versions work) — so entries a build may already hold are flagged,
  not re-applied blind.

## 3. REFUSAL CONDITIONS

Each refusal exits non-zero **and leaves one progress record naming its rule**, so a refusal can be
counted after the terminal is gone ([`progress-record.md`](progress-record.md) § 5b). The status is 2 for the two usage errors below, an
unknown option and an option with no value (that one names no rule and leaves no record), and 1 for every other, a surplus word included.

| Rule id | When |
|---|---|
| `upgrade-no-target` | no tree to upgrade was named (a usage error) |
| `upgrade-dry-run-finish` | `--dry-run` was given with `--finish`, which has no preview (a usage error) |
| `upgrade-target-not-a-repo` | the named tree is not the top level of a git work tree |
| `upgrade-source-not-a-kit` | the running copy is not inside an unpacked kit (the message names which of `process/KIT-MANIFEST` and `process/KIT-VERSION` is missing; a clone of the kit's repository has no manifest until `scripts/kit-manifest.sh` writes it), or its manifest names a file it lacks or an unsafe path |
| `upgrade-source-is-target` | the running copy is the tree's own, so it would upgrade the tree to itself |
| `upgrade-version-unreadable` | either version is not `X.Y.Z` or `X.Y.Z+<tree>` |
| `upgrade-target-older` | the new kit is older than the tree |
| `upgrade-checklist-other-version` | an upgrade to another version is already in progress |
| `upgrade-target-dirty` | a path it would write holds uncommitted changes of the project's; the message names those paths. A `--finish` finishing a killed one's last writes (§ 4 item 3) reads the version and the manifest as that run's work when they hold what its record holds |
| `upgrade-write-failed` | a write failed (a kit file, a module file, the record, the checklist, a scratch directory); the message says how many kit files were written, how to finish, and the command that undoes them and what an earlier failed run of the same upgrade wrote, the files added and an enabled module's included; it names each path, so no other uncommitted edit goes with it, a module enabled or disabled and not committed yet included, whether or not git holds `process/MODULES` (where such a record also holds this upgrade's `pending` rows they stay, and `module.sh status` says an upgrade did not finish: run it again), and it leaves an untracked file the old kit shipped (a project that ignores `.claude/`), since git holds no copy, and `scripts/lib/config-lib.sh` where it leaves a `scripts/config.sh` edited since. Under the command it lists each changed tracked file of the kit's or an enabled module's it does not put back and each untracked one it leaves with this upgrade's bytes |
| `upgrade-staging-link` | the staging directory `.kit-upgrade/`, or a path inside it, is a symbolic link, so a staged copy would land, or one `--finish` reads would come from, wherever it points; nothing is written |
| `upgrade-modules-no-sha` | the tree has enabled modules and the machine has no sha256 tool, so their files cannot be told from the project's edits; nothing is written |
| `module-fragment-bad` | an enabled module's new copy in the kit would write, or stage for a merge, a fragment that every mint of its template refuses (a `KIT-MODULES` slot line of its own, or a byte 035 to 037), as `module enable` refuses it; the message names the module's source in the new kit; nothing is written |
| `upgrade-nothing-to-finish` | finishing was asked for and no upgrade is in progress, or the checklist is gone while the staging is still there (the message then gives the command that restores the checklist from git, and the one that discards the staging) |
| `upgrade-staging-missing` | no killed `--finish` left a record of its last writes, the checklist exists, but the staged version and manifest, the staged notes (and history, when the manifest lists one) or the staged item list do not |
| `upgrade-staging-edited` | finishing was asked for while a staged file it reads has uncommitted edits, a staged copy of the new kit's notes no longer hashes to the staged manifest's row for it, the item list differs from the one the staged notes give, or a module item has no entry in its staged notes |
| `upgrade-checklist-item-missing` | finishing was asked for and the checklist no longer holds an Action required item the first run wrote to it (deleted, renumbered, or re-worded past its key) |
| `upgrade-checklist-unmarked` | finishing was asked for with an item still unmarked |
| `upgrade-merge-unchanged` | finishing was asked for while a merge item marked done (any mark but `[k]`) names a file that still holds what it held when the upgrade was staged (mark it `[k]` to keep it) |
| `upgrade-open-card-refused` | finishing was asked for while an open card would still be refused by the new kit's landing checks |
| `upgrade-verify-failed` | finishing was asked for while a marked Action required item's `Verify:` command exits non-zero |
| `upgrade-archive-exists` | finishing was asked for, the two versions differ, and `process/upgrades/<from>-to-<to>.md` already exists; after a killed `--finish`, an archive under the name its record holds that is not the record's text |
| `upgrade-checklist-uncommitted` | finishing was asked for while the marked checklist is uncommitted: finishing removes it, and the marks are the record |
| `unknown-option`, `unexpected-argument` | a mis-invocation |

**Refused by `lib/platform.sh`, before anything is read:** a run in a Windows shell (Git Bash, MSYS2 or Cygwin), `platform-windows-shell`; the message gives the way to WSL 2.

**Refused by the modules library:** an enabled module's record, or the new kit's manifest for it, that does not read is refused
with that library's own rule id ([`module-lifecycle.md`](module-lifecycle.md) § 3), while the run is still reading and before it writes;
so is a module lock held by a live process (`module-busy`) or one that cannot be made (`module-no-lock`), before the run reads the record;
`--finish` takes that lock first of all, with a module enabled or not.
A write that fails after the first file is written is always `upgrade-write-failed`.

**Not a refusal:**
- No sha256 tool (with a module enabled it is `upgrade-modules-no-sha`): every file the kit changed that differs here is a merge item, and
  the files inside a pack are not compared, which only standard error says. `--finish` then judges no item for `upgrade-merge-unchanged` (with the tool gone only at `--finish`, none whose file is present), nor the hashes of the
  staged copies, and stamps; the archive says the staged notes were not compared.
- No manifest in the tree: every shipped file that differs here or is absent is a merge item, since nothing tells what the kit changed,
  unless another rule of § 2 decides it (`install-kit.sh`, scaffolding, a pack's members, `process/MODELS.md`).
- An uncommitted `process/MODULES`, which the run writes: only this kit's tools write it.
- A card in flight: the run writes the scripts under it and says so. § 2's first rule binds the person.

In the first two the run says why. Never a guess.

## 4. WHAT GREEN MEANS

1. After the first run: every file the project never changed is the new kit's; every other changed
   file is untouched with its new version staged; the checklist lists each item; the version is
   unchanged; nothing is committed.
2. Re-running against the same new kit changes nothing but what a killed run left (a module's record; a staging directory with no
   checklist and not committed, which is removed and the upgrade started over); against another version it refuses.
3. After finishing: the version and the manifest are the new kit's, the staging is gone, and the
   marked checklist is at `process/upgrades/<from>-to-<to>.md` (`-2`, `-3`, … added when the versions are equal and the name is taken), ending in a section that lists each
   Action required item as verified or as declared and unverified. A `--finish` killed after its checks is finished
   by running it again: before its first write it records in the git directory the archive's name and text, the two
   files as they were and as they will be, and the staging, then writes the archive, the manifest and the version last.
   A re-run while the checklist is still there puts those writes back from the record and runs every check again, so
   what changed since the kill is judged like anything else; once the checklist is gone the writes are known done, so
   the record is dropped and the re-run refuses as it would without one. A first run killed inside a copy leaves the file old or
   new, never part of one: each file is written beside itself (`<path>.kit-up-part`) and renamed over it. So a
   replaced file is a new file: it takes the kit copy's mode as the umask allows and belongs to whoever runs the
   upgrade (its old mode, ownership, ACLs and extended attributes are not kept), a hard link to the old file keeps
   the old bytes, and a file this user cannot write, or one in a directory this user cannot write, is refused
   `upgrade-write-failed`. A part file a killed run left is removed when the re-run writes that path again, and stays
   when it no longer does. *Why:* a kill runs no trap, so only an order a re-run can read makes the last writes safe,
   the version goes last because every reader takes it as the kit the project runs, and a check that passed before the
   kill says nothing about a tree changed after it.
4. Against a tree made from the same kit: nothing is written at all.
5. With a module enabled: the files it placed are the new version's where the project had not edited them,
   `process/MODULES` is true of them, and each file the project edited that the module changed is a checklist
   item with the module's copy staged.

## 5. MINIMAL INTERFACE

**In:** the new kit; the tree to upgrade; whether to start, to finish, or only to preview the start (`--dry-run`).
**Out:** a tree with the unconflicted files taken, the rest staged, and a checklist — or, on finish, a
stamped version; a summary of what was done and what to commit.
**Not in:** committing, resolving a merge, or applying an Action required item. Those are the
project's work.

**The preview.** `--dry-run` runs the start exactly as far as the point where it would first write, and prints the plan there:
the files it would replace, add, stage for a merge, or list as no longer shipped, the Action required items, and the counts
a real run prints. It writes nothing in the tree: no file, no staging directory, no checklist, no module record, and no
progress record for a refusal (a refusal the start would make is made, with its message and exit status, and its record goes
to a scratch directory). It takes no module lock. It does not run the landing checks over the open cards, which read the staged copy of the new kit's
libraries, and says so. *Why:* an adopter must be able to ask what an upgrade will do without being left a half-staged tree.
It does not combine with `--finish`.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/kit-upgrade.sh` — KIT-CLASS: KIT. Run as `<new kit>/scripts/kit-upgrade.sh --into <tree>`,
  then `--finish --into <tree>`. The checklist is `process/UPGRADE-CHECKLIST.md`, the staging
  directory `.kit-upgrade/`, the merge base `process/KIT-MANIFEST`. A merge item's copy is
  `.kit-upgrade/files/<path>.kit-new`, with each `.claude` component written `_claude`.
- `scripts/check-board.sh` arm `[o]` — KIT-CLASS: KIT. Reports the tree's version form and an open
  checklist's unmarked items; it never changes the verdict.

## 7. THE `Verify:` LINE AND THE `Delete:` LINE

An Action required entry in `KIT-RELEASE-NOTES.md` (or `KIT-RELEASE-HISTORY.md`, which holds older
releases' entries; both are read by the one reader) may carry one line, indented under its bullet, that
starts `Verify:` and holds one shell command to the end of the line. The command exits 0 when the
action is done in an adopted tree, and also exits 0 in a tree the entry does not apply to; it reads the
tree and changes nothing. The notes' first `Verify:` line of an entry is the one read; the single reader
is `notes_items` in `scripts/kit-upgrade.sh`. A `Verify:` line proves what the tree can show, for example that the kit delivered a
file; it cannot prove an adopter's act of prose, such as adding a step to their own gate, so an entry that asks for one says so in its text.

The same entry may carry one indented `Delete: <path> …` line, which lists, separated by spaces, the paths it requires
deleted (a directory path stands for everything under it; `notes_deletes` in `scripts/kit-upgrade.sh` reads it, leaving `notes_items`' rows as the release gate reads them). The checklist item for a file the new kit no longer ships,
when the list names it, says the release notes require it deleted and names the entry, and does not offer to keep it; a
removed file no entry names keeps the keep-or-delete item. *Why:* an entry's `Verify:` line refuses the file's presence,
so an item that offered to keep it contradicted the entry and could only end in a refusal at the finish.

- **First run:** the item for that entry ends `Verify: <command>` (a command longer than `scripts/kit-upgrade.sh`'s `VERIFY_SHOWN_MAX` characters is named by its length and the entry it is in instead, since the checklist is read by a person; the finish reads the command from the staged notes either way), and the new kit's notes and history are staged as
  `.kit-upgrade/KIT-RELEASE-NOTES.md.kit-new` and `.kit-upgrade/KIT-RELEASE-HISTORY.md.kit-new`, with the
  key of each Action required item written (`.kit-upgrade/action-items`, one line per item: `Action required,
  [<section>] item <n>`, led by `module <name>, ` for a module's).
- **Finishing:** each command runs with `bash -c`, in the project's top level, with no input. It is read
  from the staged copies of the new kit's notes and history, never from the checklist's text, which whoever marks the
  item can edit; and which items run is read from the staged key list, never from the checklist, so removing,
  renumbering or re-wording an item there changes nothing it runs and is refused (`upgrade-checklist-item-missing`).
  The kit's own keys are derived again from the staged notes and the version the tree still records (it is stamped
  last), and a list that differs is refused (`upgrade-staging-edited`); a module's key must have an entry in its
  module's staged notes. **What this does not do:** a staged copy lives in the tree of the party being checked, so it
  is trusted as committed, not as tamper-proof. It is refused when a file `--finish` reads has uncommitted edits, or
  when its sha256 differs from the row the staged `KIT-MANIFEST` holds for it; someone who edits the staged notes and
  the staged manifest together, and commits, passes, and so does someone who removes a module's key together with its
  checklist line (the module's earlier version is not kept). The archived checklist therefore records the sha256 of
  each staged copy that has a counterpart in the kit, so a reviewer can compare it with the kit. It runs with the authority of whoever runs the upgrade, so a kit not trusted that far
  is not upgraded to. A failing command is `upgrade-verify-failed`, naming the item, the command and its
  exit status; there is no override, because a command that fails where the entry does not apply is a
  defect in the entry.
- **An enabled module's notes:** an Action required entry of a module's own release notes (`module <name>, Action
  required, …` on the checklist) is read by the same reader, from a copy of those notes staged beside the kit's
  (`.kit-upgrade/module-notes/<name>.kit-new`), and its `Verify:` command is run and refused on in the same way. A module
  that is shipped and not enabled has no item, so contributes none. An item of a module disabled after the upgrade was staged is skipped at `--finish` and archived as declared, not run. The item's checklist line ends with its `Verify:` command, as the kit's own lines do.
- **No `Verify:` line:** the item is whatever its marker says. The archived checklist's last section
  lists it as declared and unverified; every item that is not an Action required entry is declared the
  same way.
