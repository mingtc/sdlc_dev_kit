<!-- KIT-CLASS: KIT — contract sheet: the module lifecycle (enable, disable, resume). See process/EXTRACTION.md. -->
# CONTRACT — the module lifecycle

## 1. PURPOSE

An optional part of the kit must cost nothing while it is off, arrive and leave without a hand edit
of a shared file, and never be mistaken for the project's own work when it leaves. This contract is
what "enabled" and "disabled" must mean.

## 2. HARD INVARIANTS

- **A module that is not enabled is read by nothing.** It is stored under `modules/<name>/` with every
  name a harness reads written disarmed (`_claude/`, never `.claude/`), so a session in the project
  loads none of it.
  *Why:* a module that is off but loaded costs the tokens it exists to save.
- **A module the kit ships as a pack is read where it lies, and enable and disable leave no copy of it in the project.**
  `module.sh` reads each module from `modules/<name>/` or, when the kit ships none there, from the module's pack, unpacked
  to a scratch directory removed at exit. A loose copy of a packed module is read in place of the pack. `disable` after `enable`
  leaves the tree as it was before `enable`.
  *Why:* a module unpacked into the project on enable is a second copy of its source that `disable` would have to
  tell from one the project ejected on purpose, and a recursive search would find the source twice.
- **Enable writes only what the module's manifest names, and records each file by its sha256.**
  The record, `process/MODULES`, is the one statement of what is enabled and of what enable wrote or, after an upgrade, of
  the module's copy. A file's sha256 is over its bytes; a block's is over its lines with CR taken off, so a checkout's line endings are no edit.
  *Why:* disable can tell a file the module wrote from one the project then edited only by comparing
  against what was written; nothing else is a reliable witness.
- **Enable refuses before it writes, and takes only what it wrote itself.** A path that already exists
  (whatever it holds), a file the kit itself ships, a block whose host has no slot, no final newline or a
  stray marker, a path that is not in its one canonical form: every one is found first, all are named,
  and nothing is changed. The exception is a path the record already holds for this module, `pending` or `kept`: it is taken again where it
  carries the recorded bytes or the module's copy, and one edited since refuses. A write that still fails refuses (`module-write-failed`): of a file or a
  block, what this run placed is taken back and the `kept` section put back; of the record, what was placed stays, recorded as `pending`. The questions are
  asked in this order, each class refusing alone and naming all of its own (the manifest, only its first fault): the
  manifest; already enabled (says so and exits 0, asking nothing more); the sha256 tool; the requirements; the stamp; the readers; the
  fragments; the paths.
  *Why:* a half-placed module is not enabled and not disabled, and nothing can undo it by the record; and a
  file that merely equals the module's copy may be the project's, or another module's, so recording it as
  the module's would make disable delete it.
- **Enable refuses a point whose reader this project's copy of the kit lacks.** For each extension point the
  module uses, the file that reads it is checked first; one that does not read it is named, with the file to
  merge, and nothing is changed. An absent one that `process/KIT-MANIFEST` marks `DELETE-IF-UNUSED` is not lacking.
  *Why:* a check that is placed and never run reads as armed. A project on an older kit gets that silently
  unless the lifecycle asks.
- **A module's requirements are checked before the kit writes anything, by commands the manifest declares.** Each
  `requires:` line of the manifest ([`MODULES.md`](../MODULES.md) § Writing a module has the grammar) is a shell command,
  run by enable, by the day-one preflight and by status. A required one that fails, or does not finish, refuses with the way
  to get it; an optional one warns; `requires-agent:` is printed and never judged by a script. **The safety rule, stated
  here once.** The kit runs a check **with the person's own rights**, in the project's top directory, under `sh -c`, with no
  input and its output discarded, and stops waiting for it after `KIT_MOD_CHECK_SECONDS` seconds (10 when unset; a check
  that does not finish counts as failing). **It cannot stop the check writing:** that a check only reads is its
  author's duty, and a person enabling a module from a source they do not trust reads its `requires:` lines first. The limit
  ends the kit's wait, not necessarily the check's descendants: a child it started may outlive it. **A check never installs
  or writes, and no command of the kit runs a module's `setup.sh`:** a person does, or an agent on the person's yes.
  **What "NOTHING WAS CHANGED" and "NOTHING WAS WRITTEN" mean** anywhere in the module commands: the kit wrote nothing;
  a check the module declared is outside that promise.
  *Why:* the command comes from a manifest the project has not yet chosen to trust and runs on the day-one path, and POSIX
  sh has no way to confine it, so the rule is written for the author and the reader rather than claimed as a guard; an
  unbounded wait would hang day one; and a module needing something the machine lacks should say so before it places a
  file that cannot work.
- **An enable that is killed is finished or taken back, never left for hand repair.** The record is written
  ahead of the files, as `pending`, one row before each path, and each file is written beside its target
  and moved in. Running enable again finishes it, trusting only the paths that record names and only while
  they hold the planned bytes or the bytes the record names (so a module source that changed in between is
  placed afresh); disable takes back what the record names. A file the project changed in between is refused
  by name and kept, never adopted. The next enable or disable, whichever module it names, removes the record's side file a killed run left, before any refusal of a named run; the side files beside a module's paths go only when an enable or disable reaches those paths, so a refused run, or an enable of a module already enabled, leaves them. Status names only the record's side file and changes no byte. A kill leaves no empty file the run created.
  *Why:* a kill leaves no cleanup to run, so the proof of ownership has to be on disk before the first write.
- **Disable asks before it removes.** A shared file it must rewrite and cannot (no final newline) is found
  first and named, and nothing has been removed when it refuses (`module-disable-blocked`). A removal that fails in the middle is the
  exception (`module-disable-incomplete`): it names what is left and counts what is gone, every row stays recorded, and running disable again finishes it.
  *Why:* a refusal after the first removal leaves a module half-disabled while its record says enabled.
- **Disable removes only what is still byte-equal to what enable wrote, and reports every other
  file; it never deletes one.** What it leaves is the project's now and says so.
  *Why:* an edited file is work. The same rule the kit upgrade applies to every shipped file.
- **Enable and disable are idempotent.** A second run changes nothing, says so and exits 0; so does a disable of a module that was never
  enabled, or whose files were only kept: a kept file stays until a person deletes it.
  *Why:* a retry after an interrupted run, or a second seat running the same command, must be safe.
- **A role that history uses is not withdrawn.** The module's role layer stays, kept and named, while a
  commit on this branch or the trunk carries the role, with the way to retire it on purpose.
  *Why:* the drift report judges every trunk commit against today's role set, so withdrawing the role turns
  history that was valid into findings that fail the release gate.
- **Enable fills the module's blanks, so it needs a stamped project.** A file carrying the prefix, trunk or
  name blanks is refused before kit-init has filled them in the project. The name is `PROJECT_NAME` as
  `scripts/config.sh` gives it, however the line is spelled; one that reads empty leaves `<project name>` open, with a
  note, and the next kit upgrade fills it in once it is set.
  *Why:* kit-init's later stamp would otherwise read as an edit of the module's file, and disable would keep it. An
  empty name is a note, not a refusal: it is an accident to catch, and a blank left open can be filled later, where
  one erased cannot.
- **Day one enables inside the initialization commit, or not at all.** The initializer asks, before it writes
  anything, every question enable asks (and whether git would add what enable places), and refuses on any of
  them, and whether two modules named together place one path; it then stamps, enables through the one program that
  enables, and commits, so the module's files and the record are in that commit. A path is the same path in another
  case where the filesystem reads case as one.
  *Why:* an enable that refused after the stamp would leave a half-initialized repository, and the initializer
  has no resume path.
- **An upgrade carries an enabled module by the record, never past an edit.** For each placed file or block it
  compares the record's sha256, the tree's and the new copy's: one as enable wrote it is replaced; one the
  project edited that the module changed is kept and the module's copy staged for a merge; one the project
  edited that the module did not change, or deleted that the module did not change, is left; one the module no
  longer places stays recorded, and is listed by each upgrade that changes the module's version while the file or block is there; a path the record does not name is never taken, whatever it holds;
  a block whose host cannot take it, or a path under a symbolic link, is a merge item and nothing is written
  through the link; a role layer that would drop a role history carries is kept. A file the module changed that
  the upgrade does not write is never left stale unseen: it is an item on the checklist.
  *Why:* the record is the only witness of whose a placed file is; the same rule the upgrade applies to every
  shipped file, extended to the files a module placed.
- **An upgrade that is killed is finished by running it again, and the record always names every sha256 a path
  may hold.** Before any file is written the record gains a `pending` section beside the module's own, naming
  each path about to be written at the sha256 it will hold; status and disable take a path as the module's when
  it holds either. The module's rows and version move once, after the checklist is on disk, from a work order
  staged with it, which a rerun carries out whether or not the checklist already exists. A block of a shared file
  that the killed run wrote and the `pending` section names is the run's, not the project's uncommitted edit.
  *Why:* a file written before any row names it is an orphan no disable will take; a row that names only the old
  sha256 of a replaced file makes disable keep it as "edited"; a version moved before the checklist would drop the
  module's release-notes items on the rerun; and a record write that is the last thing the run does has no rerun
  to finish it unless the work order outlives the run.
- **Disable then leaves the tree as it was before enable, apart from files the project edited and a role
  layer that history uses.** What it
  keeps stays recorded under `kept <name>` in `process/MODULES`, so `status` and a re-enable can say whose
  leftovers they are.
  *Why:* a module that cannot be taken back cleanly is one nobody tries, and a record that says "disabled"
  while the module's arm still runs is a record that is false.
- **A module adds to the kit and edits none of it.** It reaches the kit only through the extension points
  [`MODULES.md`](../MODULES.md) lists, and no core script, hook, template or role doc names a module.
  *Why:* a core that names its module is a hardcode with extra directories.

## 3. REFUSAL CONDITIONS

- An unknown module (one the kit ships none of and the record does not name), or a name that is not a module name ⇒ refuse, pointing at the list.
- An enable or a disable, or an upgrade that is about to write a module's files or its record, while another one's lock in this project's git directory is held by a live process ⇒ refuse (`module-busy`), writing nothing (a lock directory that cannot be made, or a pid that cannot be written into it, is `module-no-lock`): two at once shared the record's side file and undid each other. A process is live when `kill -0` or `ps -p` finds it, so another user's run counts; a run in another pid namespace (a container sharing the checkout) is not seen, and where `ps` is absent or takes no `-p` (busybox's) `kill -0` alone decides. A pid `ps -o stat=` names with a Z is gone, and so is one that began after the lock, claim or takeover directory whose start time is recorded beside it (by `ps -o etime=`; where `ps` reckons that from boot, procps's, a forward step of the wall clock of more than five seconds during a run reads a live holder as reused and lets a second run in, a stated limit); a pid with no start time recorded (an older kit's) or none readable that was handed to another process still reads as live, so the refusal's `Next:` names the pid to check before the lock is removed. Clearing a dead takeover directory can race an older kit's run clearing the same one, in a project run by two kits at once: a stated limit. The upgrade takes the same lock as an enable and a disable, before it reads the module record, and holds it to its end (a project that records no module is locked too, so a first enable cannot race an upgrade); a dry run takes none.
- A manifest that does not read (a missing name, version or purpose, a name that is not its directory's, a version not `X.Y.Z`, an
  unknown key, a source that is not a file of the module, a source carrying an armed name, a path not in canonical form, a slot named
  `gitignore`, two entries on one path or two blocks in one slot of one file, or a target, in any case of its letters, that is
  `process/MODULES`, `process/KIT-MANIFEST` or `process/KIT-VERSION` or lies under `modules/` or `.git/`) ⇒ refuse, naming the line.
- A target that is not the module's to take (see § 2) ⇒ refuse, naming every such path. A path under a
  symbolic link, a symbolic-link host, a file inside a pack the kit ships, a block host or a directory above a new
  file spelt in another case than the project's, and a `role:` tag the project's role set already carries are among them.
- A module whose files carry the blanks, in a project not yet stamped ⇒ refuse, pointing at kit-init.
- A disable that cannot rewrite a shared file ⇒ refuse before removing anything (`module-disable-blocked`); one whose removal then
  fails ⇒ refuse after the paths already gone (`module-disable-incomplete`).
- An extension point whose reader is missing from the project's copy of the kit ⇒ refuse, naming each file.
- A fragment source carrying a `KIT-MODULES` slot line or a control byte (octal 035 to 037), which every mint of its
  template would refuse ⇒ refuse, naming each source and where it would go, before anything is written.
- A required requirement whose check fails or does not finish ⇒ refuse, naming each one and how to get it, before anything
  is written (an optional one warns). A requirement line that does not read ⇒ the manifest refusal above.
- A record row whose path leaves the project ⇒ refuse: nothing may act on it.
- No sha256 tool on the machine ⇒ refuse: without one the record cannot be written or checked. An upgrade
  over enabled modules refuses the same way, before it writes.
- A day-one `--with` naming a module that does not exist, an empty name, one enable would refuse for, or two that
  place one path, one a file below the other's file, or one under a path the other's `.gitignore` block ignores ⇒ refuse in the
  preflight, writing nothing, naming the module and each cause.
- Every refusal carries a `Next:` line, and leaves a progress record.

## 4. WHAT GREEN MEANS

1. After enable, every file the manifest names is in place, the role and evidence layers exist, each arm
   runs in `check-board.sh`, each block is between its markers, and `process/MODULES` records every one
   with the sha256 of what was written.
2. A role the module adds is accepted by the commit-msg hook and by the board mover; an evidence kind it
   adds is accepted by the QA verdict gate; a fragment it adds is in the next PRD or card minted; a move
   check it adds refuses its transition with a `Next:` line.
3. After disable, no file or block byte-equal to the record remains (a role layer that history uses
   excepted), an edited one is reported and kept,
   and with nothing edited the tree is byte-equal to what it was before enable (a `.gitignore` that enable
   created is removed with its block).
4. The second enable, and the second disable, change no byte.
5. An enable killed at any write is finished by running it again to the tree a clean enable leaves, or
   taken back by disable to the tree from before.
6. The builder refuses a module that stores an armed name, so the zip ships every module disarmed.
7. A day-one `--with` leaves the module's files, its blocks and the record in the initialization commit, stamped
   with the project's values, and the initializer's self-check passes with the module live.
8. After an upgrade, a file the project never touched is the new version's, every other changed file is the
   project's with the module's copy staged, a file the project deleted is still deleted, and `process/MODULES`
   records the module at the new version. The row of a merge item holds the sha256 of the copy staged, not of the bytes in the tree, so
   the next upgrade asks again only when the module changes the file again. The row keeps the old sha256 only where the tree still equals it and the
   new copy could not replace it, or would drop a role that history carries; a path the record never named gets no row, so each upgrade asks again. Running the upgrade again after a kill
   reaches the same tree and record as an uninterrupted run.
9. A module that is off is listed with what it needs, and status names a requirement that has stopped holding, by id.
   Enable prints the module's setup steps, and no command of the kit runs its `setup.sh`.
10. Not covered: a manifest key a future kit adds; a module's own correctness.

## 5. MINIMAL INTERFACE

**In:** a module name; the module's directory (manifest and overlay); the project's tree.
**Out:** the placed files and registrations and the record of them, or the files removed and the
record dropped; every refusal as above. Nothing is committed: the caller is told which paths to commit.
**Exit status:** 0 done, or nothing to do; 2 no command, an unknown one, no name or an unknown option; 1 every other refusal, a surplus
word included. `status` is a report: it exits 1 only for a name it refuses, a record that does not read (`module-record-bad`) or a scratch copy
it cannot make (`module-no-scratch`, `module-no-source`), marks each path `intact`, `edited`, `missing` or `unjudged`
(no sha256 tool), runs the requirement checks of enabled modules only, and says that a manifest does not read and goes on to the next module.
**Not in:** what a module does once enabled; whether the project should enable it.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/module.sh` — KIT-CLASS: KIT. `list`, `status`, `enable`, `disable`.
- `scripts/lib/modules.sh` — KIT-CLASS: KIT. The manifest reader, the plan, the reader check, the record
  `process/MODULES` and the resume.
- `scripts/lib/marker-block.sh` — the block a module puts in a shared table.
- `scripts/kit-init.sh` — KIT-CLASS: KIT. `--with`: the preflight, the enable after the stamp, the commit.
- `scripts/kit-upgrade.sh` with `lib/modules.sh`'s `kit_mod_upgrade_*` — the upgrade over enabled modules.
- `process/MODULES.md` — what a module is, each extension point, and how to write one.
- `scripts/test/cases/modules.sh`, `modules-adoption.sh` and `modules-requirements.sh` (the `selftest` pack) — the self-test cases for each of § 4's
  lines (the second for day one and the upgrade, the third for requirements, setup and the catalogue); the module's own cases ride with them under `modules/<name>/test/`.
