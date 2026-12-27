<!-- KIT-CLASS: KIT — the kit's OWN release notes, written for the project that adopted it.
     It travels unedited and is never a project's own release notes: yours are whatever
     scripts/release.sh's RELEASE_DOCS seam declares. -->
# The process kit — release notes

**What changed in the KIT, release by release, and what an adopted project must do about it.**
This file describes the development-process kit you are running — not your product. Your own
release notes are whatever your `scripts/release.sh` declares in its `RELEASE_DOCS` seam.

- **Which version am I on?** [`KIT-VERSION`](KIT-VERSION), one line, beside this file.
- **Older releases' Action required entries** are in [`KIT-RELEASE-HISTORY.md`](KIT-RELEASE-HISTORY.md); `kit-upgrade.sh` reads both files.
- **The full engineering log** — every change with its reasoning, and the change file behind it —
  lives with whoever maintains the kit (`PROJECT.md` § The kit, upstream names them), not in this copy. A copy of it here would go stale the day
  you started editing your kit, and it links to files that exist only where the kit is maintained.

## How versions work

| Bump | Means |
|---|---|
| **MAJOR** | A project already running on the kit has to change how it works: a role renamed, a status folder added or removed, a contract's invariant changed. Every such change is listed under **Action required**. |
| **MINOR** | New material or changed guidance you can adopt when you like. Nothing breaks if you ignore it. |
| **PATCH** | Corrections: wrong paths, broken links, wording, a refusal that should have fired and did not. |

**Before `1.0`, a MAJOR change bumps the middle number** (`0.7.0` → `0.8.0`); MINOR and PATCH
changes bump the last.

**`X.Y.Z+<tree>` is a build between releases:** the kit after release `X.Y.Z` and before the next,
`<tree>` (eight hex characters) naming the exact kit tree it was built from. Its newest notes section
is **Unreleased**, whose entries the next release's section will carry. `X.Y.Z` alone is a release.

**A release's section opens with a `Linux:` line** saying whether the kit's self-test ran on Linux at the commit
the release was cut from, with the host and the tally when it did. A release can be cut without that run;
*not tested* then says so, and means only that.

## How to upgrade an adopted project

**The upgrade never overwrites a file you changed, and that is deliberate.** The kit is *copied* into
your repository on day one and becomes yours — your adapter, your role set, your gates. An automated
overwrite would discard exactly the local hardening the kit tells you to do. So `scripts/kit-upgrade.sh`
takes only what you never changed, and turns the rest into a checklist
([`contracts/kit-upgrade.md`](contracts/kit-upgrade.md)).

**A project that dispatches agent seats: hand [`UPGRADE-SEAT.md`](UPGRADE-SEAT.md) to one seat.** It states
the owner's authority (including for the agent's own instructions file), and carries the upgrade in a
staged worktree, landing each batch on the trunk through `register-commit.sh`, through the self-test,
your own gates, `--finish` and a handoff. The steps below are
what it runs; a person upgrading by hand follows them directly.

**First, how does a newer version reach you, and whose job is that?** The party who gave you the
kit sends you the next zip; if nobody gave it to you, nobody will, and checking for one is yours to
schedule. Write down which — and, if it is yours, on what trigger — in
[`PROJECT.md`](../PROJECT.md) § The kit, upstream.

**When.** [`contracts/kit-upgrade.md`](contracts/kit-upgrade.md) § 2 rules it: run it when you hold
the release unless a leg is mid-card, and record a deferral as a work item
([`doctrine/subagent-control.md`](doctrine/subagent-control.md) § A.10) or file it through
`scripts/ask.sh`. From its first run, the committed checklist carries whatever is still undone,
and `check-board.sh` reports it until the upgrade is finished.

Once you hold a newer release, **run the NEW release's copy, from outside your tree.** A tree older
than the script has none of its own, and a copy inside your tree is the release you are leaving:

```sh
unzip -q <path-to>/project-kit-v<X.Y.Z>.zip -d <scratch> && <scratch>/scripts/kit-upgrade.sh --into <your project>
```

1. **It stages the upgrade and commits nothing.** (A run whose only work is a module's record writes it and stops, with no checklist and no `--finish`: [`contracts/kit-upgrade.md`](contracts/kit-upgrade.md) § 2.) Every file you never changed is replaced by the new
   copy, and new files are added. A file you changed that the kit changed
   too is left as it is, with the new copy under `.kit-upgrade/files/`, disarmed: `.kit-new` on every
   name, `_claude/` for `.claude/`, so no harness or git reads it as live. Nothing is deleted; the kit's own licence files, untouched, move to `process/licences/`.
   `process/UPGRADE-CHECKLIST.md` lists what is left: every **Action required** entry newer than your
   [`KIT-VERSION`](KIT-VERSION) (from a `+` version, § How versions work, the entries your tree may
   already hold are flagged: diff each before applying it), every file to merge, every file dropped
   upstream, every day-one scaffolding file it did not write because your project is past day one,
   every open card (`in_progress/`, `dev_complete/`, `blocked/`) the new kit's landing checks would
   refuse, and every open card whose branch does not contain the trunk.
2. **Commit it through your own board and gates**, the checklist and `.kit-upgrade/` included, and move no card until it is pushed ([`UPGRADE-SEAT.md`](UPGRADE-SEAT.md) has the route that lands it from a worktree). The
   upgrade is ordinary work: declare your hat first (`.kit/session-role`, one line `<Role> <scope>`;
   [`contracts/role-gate.md`](contracts/role-gate.md)), or the commit guard refuses the commit.
3. **Work the checklist, marking each item `- [x]`, and commit it as marked.** A merge item whose file you keep as it is takes `- [k]`.
   Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`: an **Action required** item you could not apply as written is a `K-NN` in `process/KIT-FEEDBACK.md`, with the item named in its *The moment.* block — `process/MANUAL.md` § Kit feedback.
4. **`./scripts/kit-upgrade.sh --finish --into .`** writes `KIT-VERSION` (the new copy's line exactly,
   any `+<tree>` included) and `process/KIT-MANIFEST`, moves the marked checklist to
   `process/upgrades/<from>-to-<to>.md` (`-2`, `-3`, … added when the versions are equal and the name is taken; the record of what was done, whatever merge strategy landed the
   upgrade) and removes `.kit-upgrade/`. It refuses while an item is unmarked, while a staged file it reads was edited or an item the first run listed is gone, while the new
   kit's landing checks would refuse an open card (a QA Verdict table with no verdict filled is skipped), and while an **Action required** item that ends
   `Verify: <command>` fails it: the command, from the new kit's notes, runs in your tree and exits 0 when
   the action is done ([`contracts/kit-upgrade.md`](contracts/kit-upgrade.md) § 7). The archive lists every
   other item as declared, unverified. Commit that too.

Every refusal names its reason and leaves a progress record; the contract's § 3 lists them.

### Or let git do step 3 — a three-way merge against the release you are running

**An option, not the procedure.** `kit-upgrade.sh`, above, stays the default, and the notes are still how you decide every conflict this produces. Nothing here ships: it is plain git over your own history.

**What it needs is the release you are running, exactly as shipped** — and if you followed
[`SEED.md`](SEED.md) step 1, you probably have it: the `init` commit is made *before* `kit-init.sh` runs,
so your first commit **is** that release. With it as the base, git applies the new release
three ways: a line the kit changed and you did not arrives by itself; a line you changed and the kit
did not stays yours — **including every value you put in `scripts/config.sh`**, which is exactly what adopting
a newer copy of the whole file loses (§ Known gaps, below); and a line you *both* changed is left as
a conflict for you to decide.

The blocks below carry no comments on purpose: an interactive shell that does not treat `#` as a
comment (zsh's default) would run them. Paste each one whole.

**ONCE per repository — not per clone.** It checks your first commit's *contents*, not its name,
because a first commit called `init` is not always the release: an empty `init` made so the
initializer had something to run on, or a kit unzipped into a directory that already held files,
both produce one. Branching from either would make the upgrade delete your files. It prints the
version your first commit carries; that must be the version you adopted.

```sh
root=$(git rev-list --max-parents=0 HEAD)
extra=$({ git ls-tree --full-tree -r --name-only "$root"
          git show "$root:process/KIT-MANIFEST" 2>/dev/null | awk '!/^#/ && NF { print $2 }'
          echo process/KIT-MANIFEST; } | sort | uniq -u)
if [ "$(echo "$root" | wc -l)" -eq 1 ] && [ -z "$extra" ]; then
  git show "$root:process/KIT-VERSION"
  git branch kit "$root"
else
  printf 'Your first commit is NOT the release as shipped. It differs in:\n%s\n' "$extra"
fi
```

The check compares **paths** against the release's own `process/KIT-MANIFEST`, not bytes, so a
shipped file edited *before* the first commit would pass it; `SEED.md` step 1 commits straight after
the unzip, so following it does not produce that case. **Releases before 0.4.0 shipped no
`KIT-MANIFEST`, so ONCE refuses them** — use the zip route below. **If the `kit` branch already
exists on your remote** (`git branch -r` lists `origin/kit`), **skip ONCE** and run
`git branch kit origin/kit` instead: re-running ONCE in a second clone moves the base back to your
first commit and brings back conflicts you have already resolved.

**EVERY UPGRADE** — one chained command, so a failed step stops everything after it. It refuses to
start unless your working tree is clean (so backing out, below, can never discard work of yours); it
unpacks the release in a checkout of its own, `../kit-upgrade`, and **refuses to commit it unless the
zip unpacked at the root and its `process/KIT-VERSION` is the version you named**; then it applies
the release, **uncommitted**, on a branch of your own. `git add -A -f` is deliberate: the zip is
exactly the release, and a personal ignore rule must not drop a shipped file from it.

```sh
{ [ -z "$(git status --porcelain)" ] || { echo 'Refusing: commit or stash your work first.'; false; }; } &&
kit_before=$(git rev-parse kit) && echo "kit was $kit_before" &&
git worktree add ../kit-upgrade kit &&
( cd ../kit-upgrade &&
  git rm -rq . && unzip -q <path-to>/project-kit-v<X.Y.Z>.zip -d . &&
  test -f process/KIT-MANIFEST && grep -qx '<X.Y.Z>' process/KIT-VERSION &&
  git add -A -f && MSG_OK=1 git commit -m 'kit <X.Y.Z>, as shipped' ) &&
git worktree remove ../kit-upgrade &&
git switch -c <your-branch> && {
  git cherry-pick --no-commit kit
  for f in LICENSE LICENSE-CONTENT LICENSE-THIRD-PARTY; do
    was=$(git rev-parse -q --verify "kit~1:$f") && git checkout -q kit -- "process/licences/$f" || continue
    ours=$(git rev-parse -q --verify "HEAD:$f")
    if [ -n "$ours" ] && [ "$ours" != "$was" ]; then git checkout -q HEAD -- "$f"
    else git rm -q --cached --ignore-unmatch -- "$f"; fi
  done; }
```

The loop is for the release that moves the kit's licence files to `process/licences/`: git takes the move for a rename
and would carry a `LICENSE` of your own there, with no conflict. It puts yours back at the root and the kit's text in
its place; in any other release it does nothing.

It prints `kit was <sha>` first: that is the release you were running, and BACK OUT reads it back
from `$kit_before` (if you lose the shell, set `kit_before=<that sha>` before using BACK OUT).

**If it stopped part-way** — a refused check inside `../kit-upgrade`, or a branch name already
taken — your trunk and your commits were never touched. Run `git worktree remove --force
../kit-upgrade` if that directory is still there, and BACK OUT (below), which undoes only what this
attempt did; then fix the cause and run it again. If it stopped at *nothing to commit*, `kit`
already carries that release from an earlier attempt: run only the last part of the command, from
`git switch -c <your-branch>` on.

The cherry-pick applies the whole release in one go and leaves **every** conflict in place at once.
Resolve each one, `git add` it (or `git rm` it, for a file you had deleted), and then — before
anything is committed — work through the list further down.

**BACK OUT**, at any point before you commit. Each line checks its own condition, so running it
twice, or after a stop before your branch existed, does nothing. The first acts only while you are on
`<your-branch>`: it **discards every uncommitted change made since the chain ran, including anything
you edited meanwhile**, returns to the trunk and deletes the branch — with `-d`, which refuses a
branch carrying commits, so a branch of your own that happens to share the name survives. The second
moves `kit` back to `$kit_before` only if this attempt added exactly one commit on top of it.

```sh
[ "$(git branch --show-current)" = '<your-branch>' ] && git reset --hard && git switch <trunk> && git branch -d <your-branch>
[ -n "$kit_before" ] && [ "$(git rev-parse -q --verify 'kit^' 2>/dev/null)" = "$kit_before" ] && git branch -f kit "$kit_before"
```

**Why `cherry-pick` and not `merge`.** A cherry-pick's base is the `kit` commit's parent — the
release you were running, as shipped — whatever your trunk's history looks like. A `git merge` finds
its base through the trunk's ancestry instead, and a squash landing (which is how
`scripts/finish-pr.sh` lands) drops the `kit` branch from that ancestry: the *next* upgrade would
then merge against your first commit, and most of the conflicts you had already resolved would come
back, with new ones on every line the kit changed in both releases. **Keep the `kit` branch** — its
tip is the next upgrade's base — and push it (`git push origin kit`) if the next upgrade may run from
another clone.

**No first commit that passes ONCE?** — ONCE said so, your release predates the manifest, you
squashed your history ([`GIT-HOSTING.md`](GIT-HOSTING.md) § 3.1), or the
kit went into a repository that already had one. The same route works from **the zip of the version
you are running**, if you still have it: build the `kit` branch from that instead of ONCE, then
follow EVERY UPGRADE.

```sh
git worktree add --detach ../kit-upgrade &&
( cd ../kit-upgrade &&
  git switch --orphan kit && unzip -q <path-to>/project-kit-v<your-version>.zip -d . &&
  test -f process/KIT-VERSION && grep -qx '<your-version>' process/KIT-VERSION &&
  git add -A -f && MSG_OK=1 git commit -m 'kit <your-version>, as shipped' ) &&
git worktree remove ../kit-upgrade
```

Without either — no first commit that passes ONCE and no zip of your version — `kit-upgrade.sh` is
the route.

**One merge item** of a checklist `kit-upgrade.sh` wrote can be merged the same way, once `kit` holds the
release you are upgrading from (`git show kit:process/KIT-VERSION` prints it). `<new copy>` is the path the
item names. A line only one side changed arrives or stays by itself; one both changed is left in your file
between conflict markers, and the command's exit status is how many there are.

```sh
git show kit:<file> > <scratch>/base && git merge-file <file> <scratch>/base <new copy>
```

A file you unpacked from a pack is on `kit` only inside that pack, so its base comes from there:
`git show kit:packs/<name>.kitpack > <scratch>/old.kitpack && sh scripts/lib/kitpack.sh cat <scratch>/old.kitpack <file> > <scratch>/base`,
then the `git merge-file` above.

**Before you commit — what this does not do for you:**

- **The Action required items still apply.** This moves text. An **Action required** item is
  something to *do*, and applying its release does not do it. `KIT-VERSION` needs no action unless you
  edited it yourself: the new release's copy arrives with everything else.
- **A clean hunk arrives without a question.** That is what makes this cheap, and it is why nothing
  is committed for you: `git diff --cached` is everything you are about to adopt, and it gets the
  review any change gets.
- **Enabled modules and unpacked packs stay at the old version.** Once this upgrade is committed, the new
  release's `kit-upgrade.sh --into <your project>`, run as above, brings the modules up. It leaves an unpacked
  pack's files as they are. For each such pack, with a clean tree (`git status --short` prints nothing) and any of
  its files that git does not track copied aside, run
  `[ -f packs/<name>.kitpack ] && xargs rm -f -- < packs/<name>.wrote && ./scripts/pack.sh unpack <name>`; `git diff` then shows
  any edit of yours to put back. Where the new release ships no such pack, that command does nothing: the files are your own.
- **A tree an older `kit-init.sh` stamped conflicts on every stamped line.** From the release that stopped
  stamping, `kit-init.sh` writes no kit file, so there is nothing to stamp by hand after this route; but a
  tree that was stamped before holds the project's prefix, trunk and role set inside its role documents, card
  templates and `scripts/config.sh`, and a three-way merge turns each of those lines into a conflict. Use
  `kit-upgrade.sh` for that tree: it puts the kit's copy back wherever it can show, from your own manifest,
  that the only difference is the stamp, and names the files it cannot (in
  [`KIT-RELEASE-HISTORY.md`](KIT-RELEASE-HISTORY.md), the [0.14.0] item "Commit what the upgrade did to your stamped
  files" says what to do next).
- **A file you replaced or deleted conflicts whenever the kit changes it.** A `README.md` or
  `AGENTS.md` you made your own is left as a content conflict (`git checkout --ours <file>` keeps
  yours); a shipped file you deleted is left as modify/delete (`git rm <file>` keeps it gone). One the
  kit moved may not conflict: git carries your change to the new place. Read
  the version entries below first — the kit's change may be one to carry across by hand.

Then run your project's gate (`./scripts/verify.sh`), since no landing will run it for you, commit it on the
trunk, with your hat declared (`.kit/session-role`, one line `<Role> <scope>`), and push it the way you push
anything. Not on `<your-branch>`: once `CODE_GLOBS` is declared, the commit guard refuses
there a commit that holds no code, or that changes a file the trunk holds under `dev/evidence/`, and the kit's
own files do both. A refused commit leaves you on the trunk with the upgrade staged: clear what it names and
commit again, or `git switch <your-branch>` and BACK OUT.

```sh
git switch <trunk> && git commit -m '[<Role>] Upgrade the kit to <X.Y.Z>' && git branch -d <your-branch>
```

If `git switch <trunk>` itself refuses, the trunk has moved on a file the upgrade changes: run
`git stash && git switch <trunk> && git stash pop`, settle any conflict it marks, `git add -A`, run the gate
again, then commit and delete the branch as above (after a conflict, `git stash drop` too).

**And one thing it gives you that the read does not.** Once an upgrade has landed,
`git diff --name-status kit` lists every shipped file your project has changed (`M`) or removed (`D`)
and every file of your own (`A`) — your values in `scripts/config.sh` among them. `kit-upgrade.sh`
names only those the new release also changes or drops.

## Known gaps

The kit ships an honest debt list rather than a clean claim: [`EXTRACTION.md` § 4](EXTRACTION.md)
names what is still entangled, what it costs you, and how to check each one in your own copy.

### If you copy a kit file over yours by hand

`kit-upgrade.sh` never overwrites a file you changed. A copy made by hand does: it puts the shipped placeholder
where your value was. `scripts/verify.sh` then refuses; `scripts/config.sh` fails silently. Test it:
`./scripts/new-issue.sh --help | grep -o -- '--id [A-Za-z][A-Za-z0-9]*-NNN'` prints your prefix, and `KIT` where the
placeholder is back. Restore the file from git and apply the upgrade's change by hand; `kit-init.sh` refuses to run a
second time.

---

## [Unreleased]

_Nothing yet._

## [0.17.2] — 2026-12-28

Linux: tested — the kit's self-test ran on Linux 5.15.153.1-microsoft-standard-WSL2 x86_64 at 7d9446cb, the commit this release was cut from: 1288 PASS, 0 FAIL, 4 SKIP.

**In plain words**

Corrects the kit's own instructions, which had fallen behind what its tools do, and mends four small faults.

- The documents that describe each tool were read against the tool, twice, and corrected. Repeated and outdated parts are gone, so an agent has less to read.
- If tidying up an old log was interrupted, the kit no longer tells you to delete the only copy of an entry.
- A command the kit prints for you now signs the step with the right role, and another keeps your main branch up to date where you had copied only one branch.
- The page that shows you design choices shows each label as it was written.
- This is planned as the last version whose tools are shell scripts. The next one, 0.18.0, is to move them to Python. You can stay on this one for as long as you like.

**What you need to do:** Nothing.

### Changed

- **The process texts were read against the scripts, and corrected.** The contract sheets give exit statuses, refusal ids, what a refusal leaves behind, the activity and commit lines, and what happens offline. MANUAL and EXTRACTION lost sections another document says better. QA's commands for a slice carry `--role QA`; a refactor's undo runs on its work branch only and drops every move; QA reads a wrong quote before the landing with `read-verdict.sh --branch`; a failed cross-cut check goes on the row of its criterion, else on `shadow-check`. The licence page says that everything under `scripts/` is MIT, the two files you fill in included, except third-party code a module places there. Nothing to do.
- **A diff the Orchestrator sends back before QA has judged it does not spend the one fix round;** the run report names each such return. Nothing to do.
- **The commands that seven scripts print for a missing trunk now work in a clone of one branch too.** There the fetch adds `git remote set-branches --add …`, which keeps the trunk current; a full clone's settings are left alone. Where the trunk's name is a guess, the fetch of `<your-trunk>` stands before `git remote set-head`. With no remote, `move-issue.sh` and `subtask.sh` say so. They are the operator's acts. Nothing to do.

### Fixed

- **A log rotation that was cut off no longer tells you to delete the only copy of an entry.** `archive-progress.sh` prints the delete command only where § Log of `progress.md` holds every entry of the chunk whole, and with the file's full path, quoted; otherwise it says what to compare and what to do in each case. Nothing to do.
- **The slice move that four messages print carries `--role QA`,** so the move is signed by QA and not by the Orchestrator. Nothing to do.
- **The brainstorming visual companion shows a choice's label as text,** so a label such as `List<T>` appears whole. Nothing to do.
- **The design module's `/design-pull` quotes the paths in its commands,** so a canvas file whose name holds a space is copied, compared and removed as one file. Nothing to do.

