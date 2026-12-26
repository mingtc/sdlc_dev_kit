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
and every file of your own (`A`) — your values in `scripts/config.sh` among them. That is the enumeration
§ Known gaps says the kit does not ship; here your own history makes it.

## Known gaps

The kit ships an honest debt list rather than a clean claim: [`EXTRACTION.md` § 4](EXTRACTION.md)
names what is still entangled, what it costs you, and how to check each one in your own copy.

### UPGRADING CAN UN-CONFIGURE YOUR PROJECT — what to re-check, and why

**The upgrade above never overwrites a file you changed, because an automated overwrite *"would
discard exactly the local hardening the kit tells you to do."* The hardening is ENUMERABLE, and
`kit-upgrade.sh` enumerates it from `process/KIT-MANIFEST`: a file that differs from what your release
shipped is staged for you to merge, never replaced. What follows is for the file you adopt by hand —
a merge item, or the read.**

**Several shipped files carry values the initializer wrote for YOUR project** — your issue prefix,
your role set, your gate commands, your project name. **Adopting a newer copy of one of those files
file-by-file replaces your value with the shipped placeholder**, and where you have no
`process/KIT-MANIFEST` to enumerate them, nothing in the kit marks which files those are. **Derive the list against your own version rather than trusting a number here:**

```sh
# unzip the SAME kit version you are running into a scratch directory, then:
diff -rq <that-scratch-tree> . -x .git -x .kanban-wt
```

Every file that differs and that you did not edit yourself is a file `kit-init.sh` filled in
(`scripts/config.sh`, `PROJECT.md`, the gate in `scripts/verify.sh`) or, in a project an older `kit-init.sh`
stamped, one the upgrade's migration has not put back. **Do that before adopting, and re-check those files after.**

**Two behaviours to know, because they fail differently:**

- **`scripts/verify.sh` fails LOUDLY** — an emptied `GATES` table refuses rather than reporting a
  green summary with nothing behind it. You will not miss it.
- **`scripts/config.sh` fails SILENTLY.** It carries `ISSUE_PREFIX`, `PRD_PREFIX` and `PROJECT_NAME`;
  replace it and the tools begin looking for the shipped placeholder prefix, so `next-id.sh` reports
  finding **no existing issues** on a board full of them. **This is the one to check first.**

  **The one-command check, because a silent failure needs a positive test rather than a warning:**

      ./scripts/new-issue.sh --help | grep -o -- '--id [A-Za-z][A-Za-z0-9]*-NNN'

  **That line renders YOUR prefix.** On a correctly configured tree it shows your own — `--id
  ABC-NNN`. If it shows **`--id KIT-NNN`**, the shipped placeholder is back and `scripts/config.sh`
  is the file to restore. Everything still runs and exits 0, which is exactly why the check is worth
  running rather than waiting for a symptom.

**And `kit-init.sh` will not re-stamp for you.** It refuses on a repository that has already lived —
correctly, because an initializer that can overwrite a working board is worse than none. **The repair
is version control: restore the file and re-apply the upgrade's changes by hand**, which is what
"file by file" was always asking for.

*The guard that stops `kit-init` re-running on a live board reads part of its evidence from
`scripts/config.sh`, so replacing that file weakens it. It does not defeat it — the board's own
contents are a separate signal that no shipped file can overwrite, because the kit ships the empty
columns and never the cards.*

---

## [Unreleased]

**In plain words**

Shortens the self-test of a new project from hours to minutes, and mends faults that a first-time user and an outside review found in 0.17.0.

- Setting up a new project now asks for a short self-test, about seven minutes on a fast Mac. It also passes after you remove the optional parts that setup offers to remove, and in a folder whose name holds a space; before, it failed in both.
- A check command that holds a wildcard such as `*` is refused, with the reason. It could skip some of your tests and still pass.
- When the kit saves or deletes a file whose name holds a character such as `[`, it touches that file and no other.
- An agent that works with nobody watching is held back from your main branch whatever that branch is called, not only when it is `main`.
- A mistake that a review finds in a document can be mended on the branch it belongs to. A document changed after its approval must be read again.
- The kit's licence files no longer sit at the top of your project, where they could pass for your own licence.
- The `consumers` folder of helper scripts no longer comes with the kit. A copy you have stays yours.

**What you need to do:** Nothing for most projects. Three things apply to some: move a check command that holds a wildcard into a small script; add one safety rule if your main branch is not called `main` and agents work there unwatched; and commit one small file if you keep the `consumers` folder. The "Action required" list below has all three.

### Action required

- **Only if your trunk is not called `main` and you launch sessions that nobody watches: add one deny rule.** The unattended profile's deny rules name `main`, so with a trunk called, say, `master` such a session could push straight to it (`git push origin feature/x:master`). Run `./scripts/agent-setup.sh --unattended <agent>` once: where no rule names your trunk it now prints no launch line, but one command that adds the rule to your own copy, `.claude/settings.unattended.json`; run it, commit the file, and launch with the line the script then prints. A launch line you wrote down earlier may still pass the shipped example: replace it. In a clone made with `git init` and `git remote add`, where git was never told the remote's default branch, the script reads the trunk from the line `kit-init.sh` wrote in `scripts/config.sh`; with neither, or where they name a branch that your last `git fetch --prune` no longer found, it prints the command that settles it. `check-board.sh` `[w]` warns only where that copy of yours exists, and in an unattended run: if you launch with the shipped example and have no copy, neither it nor, unless your `AGENTS.md` says `on` for unattended launches, the check below will tell you, so run the command. With a trunk called `main` there is no rule to add; if your remote is not called `origin`, `--unattended claude` says that the push allow rules of your copy need its name.
  Verify: ( p=.claude/settings.unattended.json; [ -f "$p" ] || { grep -iE '^\| *Unattended launches[^|]*\|[ *`]*on([^a-z]|$)' AGENTS.md >/dev/null 2>&1 || exit 0; p="$p.example"; }; . scripts/lib/hook-json.sh; . scripts/lib/agent-form.sh; r=0; t="$(kit_aform_trunk_open . "$p")" || r=$?; [ "$r" -ne 3 ] || { echo "your trunk is not known here: git fetch ${KWT_REMOTE:-origin} +<your-trunk>:refs/remotes/${KWT_REMOTE:-origin}/<your-trunk> && git remote set-head ${KWT_REMOTE:-origin} <your-trunk>"; exit 1; }; [ -z "$t" ] || { echo "no deny rule of $p names your trunk, $t: ./scripts/agent-setup.sh --unattended claude prints the command that adds one"; exit 1; } )
- **Move a gate command that holds a glob (`*`, `?` or `[`) into a script.** `verify.sh` let its shell expand the glob in a `GATES` record, and that shell reads `**` as `*`: `node --test src/**/*.test.js` ran the tests one directory down, passed over the others, and the gate was green. `verify.sh` now refuses such a record (`gate-command-shell-syntax`, exit 2), and `kit-init.sh --gate-command` does too. A gate that was right, such as `shellcheck scripts/*.sh`, is refused with the rest, so nothing lands until it is moved. For each gate the check below names, write the command into a script under `scripts/`, make it executable, and point the record at it: `"<name>|<class>|./scripts/<your-script>.sh"`. In the script, quote a pattern the tool expands itself (`node --test 'src/**/*.test.js'`); a pattern left to the shell needs `find` or `git ls-files` to reach every depth. The script of a `select` gate passes `"$@"` on to the tool, or `--scope` selects nothing. Then compare the count of tests with the one you expect: tests that were never run may be red. Land the script and `scripts/verify.sh` together, with the upgrade or before it.
  Verify: [ ! -f scripts/verify.sh ] || ( t="$(awk 'BEGIN { g = "^[[:space:]]*((declare|typeset|readonly)[[:space:]]+(-[[:alpha:]]+[[:space:]]+)*)?GATES[+]?=[(]" } $0 ~ g { f = 1 } f { print } f && ($0 ~ (g ".*[)][[:space:]]*(#.*)?$") || /^[[:space:]]*\)/) { f = 0 }' scripts/verify.sh)"; bash -n -c "$t" 2>/dev/null || { echo "verify.sh's GATES table could not be read; nothing to check" >&2; exit 0; }; eval "$t"; bad=0; for rec in "${GATES[@]}"; do c="${rec#*|}"; c="${c#*|}"; case "$c" in *[*?[]*) echo "a glob in the gate: $rec"; bad=1 ;; esac; done; exit $bad )
- **Only if you keep the `consumers/` folder: commit a file `consumers/.gitattributes` with the line `hooks/* text eol=lf`.** The kit's own `.gitattributes` no longer names that folder, and in a clone made with `core.autocrlf=true`, as Git for Windows makes it, `consumers/hooks/post-merge` would not start. A project that never unpacked the pack, or deletes the folder, has nothing to do.
  Verify: [ ! -f consumers/hooks/post-merge ] || case "$(git check-attr eol -- consumers/hooks/post-merge)" in *": eol: lf") ;; *) echo "consumers/hooks/post-merge has no eol=lf: commit consumers/.gitattributes with the line  hooks/* text eol=lf"; exit 1 ;; esac

### Changed

- **Day one asks for the short self-test, `./scripts/test/run.sh --core`, not the full one.** It takes minutes (about seven on a fast Mac, December 2026) where the full one takes hours. With no failure its last line now says GREEN, and says why its exit status is 3; while some of its cases are still in a pack, it says NOT GREEN YET. The exit statuses are the same. A project past day one has nothing to do.
- **The kit's licence files are in `process/licences/`, no longer at your project's root.** npm packs a root `LICENSE` whatever `package.json` lists, so a library went out under the kit's name, and a forge showed the project as licensed so. The upgrade moves `LICENSE`, `LICENSE-CONTENT` and `LICENSE-THIRD-PARTY` where you never changed them and says so; one you wrote or edited, or that git does not track, stays and is listed. If you upgrade with git instead, use the command in this file (§ Or let git do step 3): the older one carried your own `LICENSE` away without a conflict. Your project's root then has no `LICENSE` until you write one. If your project has no `process/KIT-MANIFEST`, nothing at the root is touched: delete by hand any that still names the kit's maintainer. In a clone of the kit adopted in place, the command `kit-manifest.sh` prints removes them. Otherwise nothing to do.
- **The PRD reading of the whole product takes two readers.** Each gets the same brief and neither is told of the other; their lists are joined before anything is settled, and the report says there were two. It costs one more reader. A scope too large for one reader is still divided, one reader a part, and the reading of what changed keeps one. The brief, in both, now also looks for the layout of stored data, for what a person is told, and for what of a person's data is in sight; and it calls a line free only where no other answer could show a person's data, send somebody to the wrong place or leave them stuck. Nothing to do.
- **A new PRD's story table has no `AC summary` column.** It said each story's rule a second time, and a ruling that changed the rule could leave the old one standing there. PRDs you have keep theirs, and nothing reads or refuses it; when a ruling changes a rule, empty the story's cell in the same change ([`doctrine/supersession.md`](doctrine/supersession.md) § A.2). Nothing else to do.
- **The kit no longer ships the `consumers` pack** (`consumers/`: an updater script, a setup script, a hook, CI examples and a skill pack for the projects that use yours). The one library built with the kit so far found it far too big and wrote one page instead: how to pin the artifact, take a newer version and read what changed. If you never unpacked it, delete the pack when the checklist says so. If you use it, everything keeps working: the upgrade deletes none of it and gives you one item (one a file where you hold it loose, from before 0.16.0 or from a clone); the files are your own from now on, and later releases bring no changes to them. Its hook then needs one line of yours (Action required). Only if you upgrade with git and hold it loose: git takes away the files you never changed, and `git checkout HEAD -- consumers` before you commit brings them back. The self-test no longer reads `CONSUMER_SCRIPT`: run your updater's own test yourself. `scripts/release.sh`, its `dist` branch and [`doctrine/distribution.md`](doctrine/distribution.md) stay.
- **A document your work branch already changed beside its code commits on that branch by itself,** and the landing then asks for a re-read of it as it does of code. A README sentence that QA failed on a pushed branch had no route: the hook refused the commit, and the same edit on the trunk ended in a conflict. A card, `progress.md`, a register, `dev/evidence/` and a document the branch never touched are refused as before. In turn `finish-pr.sh` refuses (`qa-verdict-code-changed`) any document the branch changed after QA's verdict, until QA has read it, on a branch with no code too; evidence, `progress.md`, registers and cards ask for none. A card in review when you upgrade meets this only if its branch gained such a change after the PASS; the refusal prints the way. Nothing to do.

### Fixed

- **The self-test runs in a project whose folder's path holds a space.** In `my projects/app` it stopped at one of its own checks with a FIXTURE FAILURE, the short `--core` too, so day one could not reach its green; 0.17.0 does this as well. Nothing to do.
- **The full self-test runs on a machine whose hostname has no domain.** It stopped with a FIXTURE FAILURE and "Author identity unknown", and its later cases never ran. Nothing to do.
- **`kit-init.sh` finishes when its output is cut short.** `./scripts/kit-init.sh … | head -20` stopped day one half way, with files stamped and nothing committed, or with the scratch card left on the board, and nothing said so. It now runs to its end; only what you see is shorter. Nothing to do.
- **An interrupted `check-board.sh --branch` says so.** Stopped with Ctrl-C it could run on and exit 0, as a finished read does, or leave its scratch directory in the temporary folder. It now ends with 130 (143 or 129 where another signal stops it) and leaves no scratch directory. Nothing to do.
- **Landing the same file again after a push race no longer deletes the other session's line.** Two clones that ran `register-commit.sh` on one file at the same moment both landed. The one that lost the race was told to land its copy first, and doing so took the other's line off the trunk with exit 0. That second landing is now refused, with the commands that keep both. Nothing to do.
- **`register-commit.sh` takes a path as that path, never as a pattern.** Git reads `docs/[a].md` or `docs/why?.md` as a pattern, so under a newer git `--delete 'docs/[a].md'` deleted `docs/a.md` too, and the printed command that clears your copy also threw away unlanded edits of `docs/a.md`. The calls are literal now, and a printed git command writes such a name as `':(literal)docs/[a].md'`; other names are printed as before. The listing command it prints for a folder works for one named `_drafts` too, where git stopped with an error. The same holds for the clears a board move or a landing prints for the main checkout, for the diff `release.sh --approve-shipped` shows, and for the design module's two commands. If you deleted such a file with this script, look at what else that commit took (`git show --stat <commit>`). Otherwise nothing to do.
- **The self-test passes in a project that did what day one offers.** It stopped at `PROJECT.md` once § Credential doctrine was deleted, and failed where the Refactorer or a module was removed, or where `requirements/CORPUS.md` or another document of yours named `packs/` or some other word the kit keeps out of its own files. It also stopped where you had removed the Refactorer but kept `modules/`, as a project that uses the design module does. A case whose subject you removed now says N/A and why; the checks of the kit's wording no longer read a file you wrote or changed. A self-test case of your own, added as `scripts/test/run.sh` says, is run and not judged: before, one such case could make several of the kit's fail. Nothing to do.
- **An issue prefix may hold a digit, everywhere.** `kit-init.sh` took `V2` or `K8S`, and `check-board.sh` then called every card of it malformed: day one could not close, and two cards of one id went unseen. The board now reads every prefix `kit-init.sh` takes. A project that has such a prefix may see a duplicate id reported that was there before. Nothing to do.
- **A landing no longer leaves its own row of `requirements/CORPUS.md` stale.** Where a row on the trunk is marked `forward-referenced (<ID>)` and `<ID>` is the card being landed, the landing is refused (`board-corpus-coverage`) until the row says `present`, also when the branch touches nothing under `requirements/`; the `Next:` prints the one edit and the command that lands it, or, where the branch itself edits that file, sends the row back to the branch. A row that was stale already, or that names another card, stops nothing. `check-board.sh --branch` now applies the card's move, so it says this before the landing does. A card in flight that such a row names meets it at its landing; nothing to do before.
- **`kit-init.sh` puts the executable bit back** on the kit's own programs where a copy or an unpack dropped it, and says how many. `scripts/verify.sh` is yours, so a lost bit there is still refused, now with the one line that sets it and commits it. In such a copy `--with <module>` works too, and the line it prints to run it again runs as it stands. Nothing to do.
- **`kit-init.sh` no longer calls a project proven when its board check never ran.** Where `check-board.sh` could not start, or ended before its verdict, the self-check said ✓; it is a failed check now, with what the script printed. In a fresh tree without `scripts/lib/hat-file.sh` the refusals print, where the run ended on an unbound variable. Nothing to do.
- **A project whose `CODE_GLOBS` names `scripts/verify.sh` gets a way out of an empty gate table.** `finish-pr.sh` and `move-issue.sh` sent you to `register-commit.sh`, which refuses that file and sent you back. They now print the commit on the trunk, the operator's act. A landing stopped by a gate table the trunk's runner refuses says that the fix goes on the trunk, since a fix on the branch changes nothing. A gate record of two fields (`"unit|core"`) is refused as malformed; it was reported as a missing program. Nothing to do.
- **`agent-setup.sh` and `agent-check.sh` refuse a part of the `hooks claimed` line in `process/AGENT.md` that is none of the kit's words,** such as `edit gate; hat cleared` with a `;` for the comma. No check looked at it before, and the agent check could pass. The refusal prints the line to write, and the board report names such a part too. The board report also names a `.claude/CLAUDE.md` of the project that stops Claude Code reading `AGENTS.md`, and a binding gate that runs a `scripts/run-it.sh` which is not there; `agent-setup.sh` names the blanks of a form it leaves alone. Nothing to do unless you see one of these.
- **A landing keeps your local branch where a commit reached it while the landing ran.** `finish-pr.sh` deleted it, and the commit was left on no branch. It is now kept and named, with the command that shows what it holds, and a checkout on it is not moved; `check-board.sh`'s `[f4]` no longer prints a delete for such a branch. Nothing to do.
- **`kit-init.sh` prints the undo of day one only where it applies.** Once an undo is committed it says so, on a checkout that has diverged from the trunk it prints only the pull, and it says how to take back a revert that stops on a conflict without losing files you had staged. Nothing to do.
- **The landing says where a verdict table or an Ablation is wrong.** A heading that has `verdict` in its second column and something other than `AC id` in its first is refused by its line (`qa-verdict-heading-unread`), no longer as a bad row; any other row for no criterion gives its line; `ablation-malformed` names the field, and the line of one spelled another way, such as `Red lines:`. One thing more is refused: an Ablation field that still holds the template's `<placeholder>` in a card with CRLF line ends.
- **The page `release.sh` writes on the distribution branch lists the documents beside the artifact,** and says that a release's tag holds the source to build an older one from; it sent readers to the tags for an artifact. A `DIST_DOCS` destination in a folder is now published there; it was left out without a word. A copy of the script whose text you changed for this can take the kit's again.
- **`agent-check.sh` names the session where the session is at fault.** Run in a session that was started before the hook file was there, or in another folder, it blamed a hook file that was right. It now says so and asks for a new session, under Codex and Antigravity too. Nothing to do.
- **`check-board.sh` `[m]` names a PRD that has no front matter.** Its status and change list cannot be read, and the report said nothing. It is a report line only: the verdict does not move, and cards are still minted from such a PRD. Put the front matter back.
- **Small contradictions of day one are gone.** The README template no longer asks for "what comes next", which the review fails as an unguarded promise; `pm.md` says at the Definition of Ready that new public surface needs the operator's sign-off; two documents no longer link to the Refactorer's role document, which a project may delete; `pack.sh unpack` says to take out the packs you do not keep before you commit; the printed `git init --bare` is quiet. If your README says what comes next, cut it. Nothing else to do.

## [0.17.0] — 2026-12-26

Linux: tested — the kit's self-test ran on Linux 5.15.153.1-microsoft-standard-WSL2 x86_64 at e9662047, the commit this release was cut from: 1265 PASS, 0 FAIL, 5 SKIP.

**In plain words**

Can be set up for other AI agents besides Claude Code, tests whether its safety checks really hold your agent, and compares finished work with what you asked for.

- Codex and Antigravity can now run the kit's hooks (small checks that run by themselves). One command turns them on, for them or for Claude Code. So far only Claude Code has been tried in a live session.
- A new test shows whether those checks really stop your agent. A new project is not finished setting up until it has passed.
- When the work for a set of requirements is done, a fresh AI reader compares the product with them. Mismatches become bugs, and you are asked only what is yours to decide.
- If the code changes after it was checked, the kit now refuses to add it until it has been checked again.
- A new project gets a README of its own on its first day. When you make a release, the kit asks for notes your users can read and prints them for your releases page.
- With a long list of work, adding finished code and asking for a status report are both faster.

**What you need to do:** Several things. Say which AI model each kind of work runs on, since the kit no longer names one. Fill in any blanks that the status report finds in `PROJECT.md`. If you work in Git Bash on Windows, move to WSL 2. The "Action required" list below has the rest, most of it only for some projects.

### Action required

- **Say which model each class of work runs on: the kit's worker files no longer name one.** The six files under `.claude/agents/` said `model: opus`; they now say `model: inherit`, the session's own model. A file still as shipped is replaced with no word; one you changed, a model `set-models.sh` wrote included, is a merge: take the new copy and put back any other edit of yours. Then, for each class whose row in `process/MODELS.md` names a model, run `./scripts/set-models.sh --class <class> --model <name> --effort <effort>` with the pair of that row. If you never filled the table, your workers change from `opus` to whatever the session runs: fill it with the same command, or leave it if that is what you want. `process/doctrine/model-provisioning.md` § B.2 now says which tier each class needs, Advanced, Normal or Light, and that QA is never given a lower one than Dev.
  Verify: ( [ -r scripts/lib/model-pins.sh ] && [ -f process/MODELS.md ] || exit 0; . scripts/lib/model-pins.sh; h="$(kit_model_drift . | grep -F "', the ladder's ")"; [ -z "$h" ] || { printf '%s\n' "$h"; echo "set each class named here again: ./scripts/set-models.sh --class <class> --model <its row's model> --effort <its row's effort>"; exit 1; } )
- **Fill the blanks `[g]` finds in `PROJECT.md`: a project that read `graduation COMPLETE` before 0.16.0 may read "day one is not finished".** Since 0.16.0 `check-board.sh`'s `[g]` counts a blank wrapped over several lines, and the shipped sheet always held five: the dependency policy, the tooling floor, the check that is not blind (§ The binding gate), what the code may never do, and what counts as code. If you never filled them, `[g]` says `PROJECT.md still holds 5 <angle-bracket> blank(s)`. Write your project's answer over each, or delete the line where your project has no such thing, then commit and push: `[g]` reads the trunk. It has no `Verify:` line, because `--finish` does not wait for it.
- **The two batch runners are gone: start a batch with `/orchestrate`, and drop `set-models.sh --runners`.** `.claude/workflows/tranche-runner.js` and `wave-runner.js` no longer ship. The upgrade deletes nothing, so your copies go on working, frozen: `set-models.sh --all` no longer sets their default model, and `--runners` is refused `runners-target-removed`. If you call one, use `/orchestrate`: it runs one leg at a time, in dependency order, and two lanes are two sessions, each in its own worktree. If a script calls `set-models.sh --runners`, drop the call. Then delete `.claude/workflows/` if nothing of yours is in it. If you unpacked the self-test, delete `scripts/test/cases/runners.sh`: the harness refuses a case its list does not name.
  Delete: scripts/test/cases/runners.sh
  Verify: ( { [ ! -e scripts/test/cases/runners.sh ] || { echo "scripts/test/cases/runners.sh is no longer the kit's: delete it"; exit 1; }; } && { h="$(git grep -lz 'set-models\.sh' -- . ':!.claude/workflows' ':!.kit-upgrade' ':!process' ':!scripts/set-models.sh' ':!scripts/test' ':!*.md' | xargs -0 awk 'sub(/\\$/, "") { b = b $0; next } { b = b $0; if (b ~ /set-models\.sh.*--runners/) print FILENAME ":" FNR ":" b; b = "" }' /dev/null)"; [ -z "$h" ] || { printf '%s\n' "$h"; echo "set-models.sh refuses --runners: drop it from these calls"; exit 1; }; } )
- **If `PROJECT.md`'s question channel line does not open with its directory, rewrite it so that it does.** Its owner writes one directory first, any remark after it: `` - **Their channel:** `dev/questions/` ``. `ask.sh`, `check-board.sh` and the ruling reader now refuse a line they used to guess from: a first folder with a space in its name (`my notes/questions/` was read as `notes/questions/`, so look there for questions already asked), other words before a bare path unless the last is one such as `in` or `the`, two paths of which only the last ends in `/` (`Dev/QA questions: dev/questions/` was read as `Dev/QA/`), a dash joined to a word (`dev/questions—one`), and a path with no closing `/` whose first folder is not there (`Slack/Teams`), which `ask.sh` made. The Verify line passes a line that names no path ending in `/`.
  Verify: ( [ -f PROJECT.md ] && [ -r scripts/lib/pm-field.sh ] || exit 0; . scripts/lib/pm-field.sh; v="$(kit_pm_field '\\*\\*Their channel:\\*\\*' PROJECT.md)"; ! kit_pm_blank "$v" || exit 0; t="$(kit_pm_channel_token "$v")"; kit_pm_channel_dir . "$t" >/dev/null; [ "$?" -eq 1 ] || exit 0; ! printf '%s\n' "$t" | tr ' ' '\n' | grep -v '://' | grep '[A-Za-z0-9_]/[^A-Za-z0-9]*$' >/dev/null || { echo "ask.sh reads no one directory from the question channel line ($t): its owner writes one, ending in /, in PROJECT.md"; exit 1; } )
- **To turn the hooks on, run `./scripts/agent-setup.sh <agent>`, or put that act on a card for a person; `.claude/settings.json.example` no longer ships.** A Claude Code project whose `.claude/settings.json` holds the kit's hooks has nothing to do. If yours never turned them on and you want them, or if it runs under Codex or Antigravity, a person runs the command in their own terminal, at the project root: it shows what it will write, asks once, writes inside the project only, and prints what is left to do. A file of yours that differs is left alone, and the part it lacks is printed. It also writes `process/AGENT.md`, a short form that names the hook file, which the board report reads; for an agent the kit does not know, the form has blanks for that agent to fill. Commit what was written. This replaces the copy step of any older entry, "On Claude Code, turn the hooks on" among them. An agent cannot run the command, so where the hooks are still off it marks this item, and that older one, once the act is on a card ([`UPGRADE-SEAT.md`](UPGRADE-SEAT.md) step 3): the mark does not say that they are on. The upgrade lists the example as no longer shipped: delete your copy when you like.
  Verify: ( [ -f process/AGENT.md ] || exit 0; for k in agent 'hook file'; do v="$(sed -n "s/^- $k: *//p" process/AGENT.md | head -n 1)"; case "$v" in ''|'<'*) echo "process/AGENT.md does not say its $k: fill that line, or run ./scripts/agent-setup.sh <agent>"; exit 1 ;; esac; done )
- **`process/doctrine/conformance-tier.md` is merged into `process/contracts/acceptance-tier.md`,** which now holds the marking rules and the rules for UI tests. The upgrade lists the old file as removed: if you filled its § B, move that into a document of your own that `PROJECT.md` § Quality gates names, then delete it.
  Verify: ( [ ! -f process/doctrine/conformance-tier.md ] || { echo "process/doctrine/conformance-tier.md is still here: move a filled § B into a document that PROJECT.md § Quality gates names, then delete the file"; exit 1; } )
  Delete: process/doctrine/conformance-tier.md
- **Delete `scripts/hygiene/`: the kit no longer ships its five Python search tools.** They were optional, no gate ran them, and no run is known in which one found a real fault. `process/hygiene-checklist.md` keeps the pass of four readers and still names what the tools looked for. If you use one, move the directory out of `scripts/` first and take the `KIT-CLASS` line out of each file: it is yours then. If you unpacked the self-test, delete `scripts/test/cases/hygiene.sh` too, and `scripts/test/cases/comment-cut-oracle.sh`, whose cases went with what they tested: the harness refuses a case its list does not name.
  Delete: scripts/hygiene/ scripts/test/cases/hygiene.sh scripts/test/cases/comment-cut-oracle.sh
  Verify: ( for p in scripts/hygiene scripts/test/cases/hygiene.sh scripts/test/cases/comment-cut-oracle.sh; do [ ! -e "$p" ] || { echo "$p is no longer the kit's: delete it, or move the tools you use out of scripts/"; exit 1; }; done )
- **Look for criteria parked in a comment or a code block of an open card: the landing counts them now.** It reads a card as it stands, line by line, so a criterion on its own line in an HTML comment or a code block is counted, also one parked in `todo/` before the upgrade. One inside a comment on the line that opens it (`<!-- - [ ] AC2 … -->`) is neither counted nor named. The command below lists the cards, slices among them, and the lines, and prints nothing where there is none. A listed criterion that is work of the card stays where it is and gets its verdict row from QA. One that is not: in `todo/`, delete it; in a later column, strike it where it stands, `- [ ] ~~AC3 — …~~ [decision: D-NN]`, and leave the comment round it, with that ruling in `requirements/DECISIONS.md` (its Provenance names the card; unless the card has `prd: n/a`, `[r]` reports it until a PRD cites it or its Ruling opens with `[cross-cutting]`) and its id in the card's `forks:`, in one commit. A comment or block it says is still open: close it where it should end, or write a `<!--` that is only quoted as `&lt;!--`. A landing refuses each by name and prints this way out: `qa-verdict-ac-mismatch`, `forks-ac-ungraded` (a criterion behind a comment on its line, or a checklist line with no id), `forks-ac-heading-hidden`. In the QA Verdict section, too, a line that opens with `|` is a row wherever it stands: indent pasted output by four spaces, below a blank line, and drop an earlier review's table. A `[decision: D-NN]` inside a comment counts as cited. No `Verify:` line: a script cannot tell which criteria are work of the card.
  List them: find progress -name '*.md' ! -path '*/qa_complete/*' ! -path '*/done/*' ! -path '*/declined/*' ! -path '*/history/*' -exec awk 'FNR == 1 { s = c = m = v = 0 } /^## QA Verdict/ { v = 1 } v { next } /^##[ \t]/ { if (s && c + m) print FILENAME ":" o ": a comment or code block opened here is still open at line " FNR; s = tolower($0) ~ /^##[ \t]+(acceptance criteria|behaviors preserved)/; c = m = 0 } { p = s ? "[^~ ]" : "[A-Za-z][A-Za-z0-9]*[ \t]*(—|-|:)"; if ($0 ~ ("^" (c + m ? "" : ".*-->") "[ \t>]*([-*+]|[0-9]+[.)]) +\\[[ xX]\\] +" p)) print FILENAME ":" FNR ": " $0; if ($0 ~ /^[ \t>]*(([-*+]|[0-9]+[.)])[ \t>]+)*(```|~~~)[^`]*$/) { c = 1 - c; if (c) o = FNR } l = $0; if (sub(/.*<!--/, "", l)) { m = 1; o = FNR } if (l ~ /-->/) m = 0 }' {} +
- **If a refactoring pass is open, set a new undo tag once its safety tests are on the trunk.** The `safety-net-check` skill set the tag first, so `git reset --hard <tag>` deleted the tests with the bad moves; it now sets it last. The `Verify:` line checks the skill only; the tag is yours to set.
  Verify: ( [ ! -f .claude/skills/safety-net-check/SKILL.md ] || grep -q 'Then tag the baseline' .claude/skills/safety-net-check/SKILL.md || { echo ".claude/skills/safety-net-check/SKILL.md still sets the tag before the tests: merge the new copy"; exit 1; } )
- **If you keep a copy of the unattended profile, add to its `deny` list `Bash(git push -d*)` and the files that wire an agent.** The deny list let that spelling of a branch delete through. It also left open the files that wire an agent's hooks, `.claude/settings.local.json`, the profile itself and two libraries the hooks load, so a session with nobody watching could take its own hooks off with its edit tool or a `git mv` of a file or its folder. Add to the `deny` list of your copy `"Bash(git push -d*)"`, and `"Edit(.claude/settings.local.json)"`, `"Edit(.claude/settings.unattended.json)"`, `"Edit(.claude/settings.unattended.json.example)"`, `"Edit(.codex/hooks.json)"`, `"Edit(.codex/config.toml)"`, `"Edit(.agents/hooks.json)"`, `"Bash(git mv *.claude/settings.local.json*)"`, `"Bash(git mv *.claude/settings.unattended.json*)"`, `"Bash(git mv *.codex/hooks.json*)"`, `"Bash(git mv *.codex/config.toml*)"`, `"Bash(git mv *.agents/hooks.json*)"`; for the folders `"Bash(git mv *.claude *)"`, `"Bash(git mv *.claude/ *)"`, `"Bash(git mv *.codex *)"`, `"Bash(git mv *.codex/ *)"`, `"Bash(git mv *.agents *)"`, `"Bash(git mv *.agents/ *)"`; and for the libraries `"Edit(scripts/lib/hook-json.sh)"`, `"Edit(scripts/lib/refuse.sh)"`, `"Bash(git mv *scripts/lib/hook-json.sh*)"`, `"Bash(git mv *scripts/lib/refuse.sh*)"`. Then add each `Edit` rule named here, and `"Edit(.claude/settings.json)"`, a second time with `**/` before the path, as in `"Edit(**/.codex/hooks.json)"`: that form covers a worktree's copy. The shipped profile also no longer allows `Workflow`, which only the batch runners needed: if you run workflows of your own unattended, keep `"Workflow"` in the `allow` list of your copy, and if you have no copy yet, make one (`.claude/settings.unattended.json`) and pass it at launch. If you have no copy and run no workflows unattended, there is nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; d="$(sed -n '/"deny"/,/]/p' "$f")"; for r in '"Bash(git push -d*)"' '"Edit(.claude/settings.local.json)"' '"Edit(.claude/settings.unattended.json)"' '"Edit(.claude/settings.unattended.json.example)"' '"Edit(.codex/hooks.json)"' '"Edit(.codex/config.toml)"' '"Edit(.agents/hooks.json)"' '"Edit(scripts/lib/hook-json.sh)"' '"Edit(scripts/lib/refuse.sh)"' '"Edit(**/.claude/settings.json)"' '"Edit(**/.claude/settings.local.json)"' '"Edit(**/.claude/settings.unattended.json)"' '"Edit(**/.claude/settings.unattended.json.example)"' '"Edit(**/.codex/hooks.json)"' '"Edit(**/.codex/config.toml)"' '"Edit(**/.agents/hooks.json)"' '"Edit(**/scripts/lib/hook-json.sh)"' '"Edit(**/scripts/lib/refuse.sh)"' '"Bash(git mv *.claude *)"' '"Bash(git mv *.claude/ *)"' '"Bash(git mv *.codex *)"' '"Bash(git mv *.codex/ *)"' '"Bash(git mv *.agents *)"' '"Bash(git mv *.agents/ *)"' '"Bash(git mv *scripts/lib/hook-json.sh*)"' '"Bash(git mv *scripts/lib/refuse.sh*)"' '"Bash(git mv *.claude/settings.local.json*)"' '"Bash(git mv *.claude/settings.unattended.json*)"' '"Bash(git mv *.codex/hooks.json*)"' '"Bash(git mv *.codex/config.toml*)"' '"Bash(git mv *.agents/hooks.json*)"'; do printf '%s\n' "$d" | grep -F -- "$r" >/dev/null || { echo "$f does not deny $r"; exit 1; }; done; done )
- **If you work on the project from Git Bash, MSYS2 or Cygwin, move to WSL 2,** in a clone under your home folder there. The kit never supported those shells, and day one stopped half way there with commits made. `install-kit.sh`, `setup.sh`, `kit-init.sh` and `kit-upgrade.sh` now refuse there, `platform-windows-shell`, before they change anything. On macOS, Linux and WSL there is nothing to do.
  Verify: ( case "${OSTYPE:-}/$(uname -s 2>/dev/null)" in msys*|cygwin*|*/MINGW*|*/MSYS*|*/CYGWIN*) echo "this is a Windows shell, which the kit does not support: work from WSL 2, in a clone under your home folder there"; exit 1 ;; esac )

### Changed

- **`check-board.sh` loses five checks no project is known to have needed.** Gone: the blanks `AGENTS.md` still holds from its template (`[g]`'s ADAPTER BLANKS line), a card title that is not valid YAML (`[u]`), a script missing from `scripts/` or not in the manifest (`[v]`), a commit that edited `progress/drift-acknowledged.tsv` by hand (`[e2]`), and `[e]`'s look at the diff of a commit titled `Revert "…"` or `fixup! …`, whose subject is now believed, as the commit hook believes it. Only the last two counted as drift. The other checks keep their letters. `drift-ack.sh` and its record work as before. Nothing to do.
- **The same-agent check compares one name against one name, and says "cannot tell" more often.** A commit's name is the agent hooks' record where it has one, else git's (`KIT_SESSION_ID`, the agent's own variable, or the process), and only names of one kind are compared. An agent that approves its own code is refused `qa-verdict-same-agent` as before wherever its two commits carry one kind of name, and a commit from your own terminal on an agent's branch still lands. Three kinds of landing that were judged are now refused `agent-check-unrunnable`: one session named two ways, as when `KIT_SESSION_ID` is set partway through a card; `KIT_SESSION_ID` on one side only; one agent started from the other. That refusal has one Next now, save for a verdict landed in the command that committed it (below): land a review somebody else made with `--unchecked "<reason>"`, or have one made. `process/contracts/agent-record.md` § 3 lists what gives every commit one kind of name. Nothing to do; a script that reads the refusal's old wording by cause needs its new one.
- **Three texts name the way out they left out; no script accepts or refuses anything new.** With the agent hooks on, a verdict committed and landed in one command is refused `agent-check-unrunnable`, since its record is written when the command ends: the `Next:` now opens with running the landing again by itself. `forks-ac-ungraded` says that an id on two lines is counted anywhere above `## QA Verdict`, and `dev.md` puts the hand-off note below that heading. `qa.md` says to put a comma or a word between a pointer's quote and a quoted note. Nothing to do.
- **A landing refuses code that changed after QA's verdict.** `finish-pr.sh`, in `--dry-run` too, compares the code change the branch makes with the one it made when the verdict was committed, and refuses another one (`qa-verdict-code-changed`) until QA has read it and says so on the card; the refusal prints how. A table row QA only re-points (its path, line or quotation) is no new verdict. Notes, evidence and card commits, and a rebase, a squash or a merge of the trunk that leave the change equal, owe nothing. Where the landing clone's local branch is older than the one it last fetched, it prints the command that updates it. Where git cannot tell, `--unchecked "<reason>"` lands it and records the reason, which must name `VERDICT_CODE_CHECK` where the same-agent check could not run either. `read-verdict.sh --branch` asks the same question. With no `CODE_GLOBS` declared the landing says that the check did not run. A card already in `dev_complete/` needs nothing unless its code changed since its verdict.
- **A landing that would leave the trunk without its gate runner is refused, and a runner that is missing or edited gets one next step.** The trunk's `scripts/verify.sh` judges a branch that changes it, so a branch that deleted the runner passed the gate. `finish-pr.sh` now refuses `premerge-gate-runner-absent` when the tree that lands has no `scripts/verify.sh`, an empty one, or one without its executable bit. That refusal, and `landing-gate-unusable` for a checkout whose runner is missing, not executable, untracked or edited, now say which it is and name `process/contracts/verify-gate.md` § 7, which holds the commands that bring the runner back; they no longer print a route for each state. The same reading makes `move-issue.sh` refuse an empty runner on the trunk, and its refusal names § 7 too, not a new runner to write. To move or replace your runner, keep `scripts/verify.sh` as an executable file that runs the new one. Otherwise nothing to do.
- **After a landing turns the trunk red, the Orchestrator reports it and a Dev repairs it on a fix branch that QA lands.** Two texts told the Orchestrator to fix the trunk itself; `finish-pr.sh` and the refused move to `qa_complete/` now print this route. Nothing to do.
- **A fault that only a failed branch has gets no bug card.** `qa.md` filed one on the trunk for code the trunk never had, and no text said who fixes or closes it. QA now writes the reproduction in the card under review, its Dev fixes it on the same branch, and it closes with that card. A fault the trunk has too, and a Major or Minor one that passes review, is filed as before. A bug card you already hold for such a fault: close it with the card whose branch has it.
- **`/orchestrate` works with any agent, and what the runners enforced now rests on the Orchestrator.** It names no agent's tool, and a leg reads its brief from `process/templates/leg-brief.template.md`. One fix round, a review of every park, the halt on a leg with no verdict and no landing without a sign-off are the Orchestrator's to keep, and the skill says so. QA is told to land on PASS only with a reason (no new public surface, or the decision that signs it off); with none given, it holds the landing. A dispatched Dev leg pushes its branch, moves its card to `dev_complete` and reads its own diff in place of a reviewer; the Orchestrator reads the diff before it dispatches QA. A flaky red, a debatable severity and a cross-layer diff no longer go to `HUMAN_NEEDED`: `qa.md` decides. Nothing to do.
- **An entry of the decision register that supersedes another says so on a line of its own, and no sentence is read for it any more.** `check-board.sh` `[q]` and the landing used to guess the old entry from the words near an id, and could ask the wrong entry for a stamp. Now an entry may end with `**Supersedes.** D-21`, and a landing refuses that line while D-21 has neither a bold stamp in its entry nor a row under § Retired ids (`requirements/DECISIONS.md`); it prints both to paste. What the stamp says is not read, so an earlier one satisfies it. Without the line nothing is asked, so an old entry you forgot to stamp is no longer found from prose. Nothing to do.
- **If you make releases with `scripts/release.sh`: it now asks for notes your users can read, and prints them for your releases page.** `RELEASE_DOCS` ships with `RELEASE_NOTES.md` in it, a section that holds only headings is refused as empty, and a dry run and a cut print the page's title and text; a "What's new" in `README.md` that names another version is a warning. The shape and an example are in `process/templates/RELEASE-NOTES.template.md`, in the `release` pack. A `release.sh` you filled in is handed to you to merge: keep your own `RELEASE_DOCS` rows. If your list was empty, the merge adds the new row without asking: write the file before the next release, or delete the row.
- **The board report and the landing are faster on a large board.** The report on 220 cards went from 20 s to 7 s, and a landing no longer slows with each card. They find and refuse what they did, except: `[m]` judges every `prd_at:` against the trunk commit the report names, so a fetch meanwhile no longer calls tickets behind, and it accuses none when git cannot read the PRD's history; where your register's id shape allows a `.`, `[l]` and `[r]` now report a dangling id that only looked like another, and a live entry that only looked cited (`ADR-1.2` where your PRDs cite `ADR-112`), and a landing refuses either where its branch adds it; and when a landing or a mover compares its own files with the trunk's, it no longer follows a local `git replace`, and passes a file equal to the trunk's where your clone lacks the trunk's object. Nothing to do.
- **The kit's hooks work under Codex and Antigravity too.** `scripts/hooks/agent-message.sh` hands their messages to the edit gate, the commit record and the session start; called directly, those hooks allowed every edit and recorded nothing there. On day one `kit-init.sh --agent <name>` wires `claude`, `codex` or `antigravity`; without the flag it takes the agent `process/AGENT.md` names, else the one whose session it runs in, else Claude Code, and prints which and why. `./scripts/agent-setup.sh --unattended <agent>` prints the line that launches a run nobody watches and what does and does not hold it: while `KIT_UNATTENDED` is `1`, the hooks refuse a command or edit the unattended profile denies, Antigravity's call to leave its sandbox, and a Codex reply that ends on a question. Neither agent has run these hooks in a live session: Antigravity's are tested with messages it sent, Codex's with messages typed from its documentation, and no live unattended run of either has been tried. Claude Code's hooks are called as before, and a project with no `process/AGENT.md` is read as before. Nothing to do beyond the Action required entry on `agent-setup.sh`.
- **`./scripts/agent-check.sh` shows whether the kit's guards hold your agent, and a new project's day one is not finished until it has passed.** A session of the agent `process/AGENT.md` names runs it and does what it prints; one act is a person's, starting a second session. It commits in a detached worktree, tests each hook the form claims, and writes the result in that form. Only a form `kit-init.sh` writes holds day one open: in a project past day one `[g]` prints a line and its verdict is as before, also after `agent-setup.sh`. No landing reads the result. Nothing to do.
- **The documents no longer assume Claude Code.** [`MANUAL.md`](MANUAL.md) § What the kit needs of an agent says what an agent and its model must be able to do, and gives a test of it. Where a text named a slash command, a skill or a Claude file, it now gives the path any agent can read, or says the thing is Claude Code's. For an agent that does not read `AGENTS.md` by itself, put one line in the file it does read: "Read `AGENTS.md` first and follow it." (in a `CLAUDE.md` at the project root: `@AGENTS.md`). Otherwise nothing to do.
- **What the product does and no PRD says is now looked for, in two places.** Dev's handoff has a section `### Choices left open`: each choice the criteria left open that a user or a caller could notice, with its entry in the decision register, or `free` (a rebuild may differ), or `none`. QA reads it once its verdict is formed, and a gap in it is a metadata defect, never a FAIL. And [`prd-reading.md`](../.claude/roles/on-demand/prd-reading.md) holds the brief for a fresh reader who lists what the requirements do not say, and says who settles each line and where. It is taken in two scopes; both search every PRD and ruling and read whole only the PRDs the code was written for, so the cost follows the change more than the project. **What changed** since the last reading is now part of finishing a PRD, without asking: the reader takes each acceptance criterion of the PRDs it read whole in turn and says how many it compared; a requirement the product does not meet becomes a bug card; the owner is asked only what is theirs to decide and is told the rest as decided by default, to overturn if they wish; and the PRD is set `completed` without waiting for the answers. So that the reading gets started, `check-board.sh` names on one line each PRD that is ready to close: every story on a landed card, no card open on it, no change filed or unbuilt. In an orchestrated run the Orchestrator dispatches the reader and then a PM leg, so a run that finishes a PRD costs two more legs, the reader's a matter of minutes. **The whole product** is offered: as a baseline, before a release and before a rebuild. It is a report: no script reads it and no landing waits for it. A PRD already `completed` and a card in flight need nothing; one delivered long ago and still `approved` is named until it is set `completed`. Nothing to do.
- **What the role docs tell a seat has changed in these places.** PM, QA and Dev look for an earlier card or ruling on the subject before they file one, and after a ruling that changes an earlier one the PM looks for what it makes untrue, which a clean `check-board.sh` does not show. A seated session reads the newest handoff at its start. On a card, Dev pushes and hands off without asking which ending you want, and leaves its worktree for QA. QA's report names the install command when a landing changed the dependencies, since a landing installs nothing in the main checkout. Whoever owns the budget ratifies the model ladder, not the PM. The Refactorer plans the moves and leaves them to Dev. A worker started by the subagent skill takes its model from `process/MODELS.md`. A leg run as a session of its own declares its hat; a sub-agent declares none. At a session's end the PM re-reads `PROJECT.md` and `AGENTS.md` too, with `README.md` and `requirements/CORPUS.md`. Other passages that disagreed now agree, and no script accepts or refuses anything new for it. Nothing to do.
- **A new card is about 2 KB shorter:** its Ablation and QA Verdict sections point at the role docs in place of repeating them, and a comment says that a card in `blocks:` names the blocking card in its own `blocked_by:`. The blanks and tables are the same, and cards you already have are read as before. Nothing to do.
- **A new project has its own README from day one, and [`process/README.md`](README.md) says what the kit is.** `kit-init.sh` puts `process/templates/README.template.md`, with your project's name in, in place of the kit's page; any other README is left as it is, and so is a kit's page it cannot compare with the shipped one. `[g]` holds day one open while `README.md` holds a blank that template ships, and reports, without a verdict, a README that is absent or empty, the blanks left in `requirements/CORPUS.md`, and `setup.sh`'s `FILL ME` box. The page `process/README.md` says whose each file is (`ARCHIVE.md` is yours; `setup.sh`, `.gitignore` and `.env.example` are the kit's, each with a part for you; the `KIT-CLASS` marker decides only inside `process/`, `.claude/` and `scripts/`), where to look things up and where the next version comes from. If `[g]` says `README.md` is still scaffolding, as it did before, copy the template over it and fill its blanks; otherwise nothing to do.
- **`PROJECT.md`, `requirements/CORPUS.md`, `requirements/README.md` and `requirements/DECISIONS.md` changed their wording,** so the upgrade hands you each one you filled to merge once. The first three no longer say what was true only on day one; an example in `CORPUS.md` that reads as blanks is gone, so take that hunk too.
- **The hygiene checklist is half its size and opens with a pass you can start with one sentence.** Four readers each walk your documents as one kind of user and ask at every step whether they could do it as told; someone else judges each claim before anything is edited (`process/hygiene-checklist.md`). Run it by hand and once before a release; it is a report, never a gate. It replaces the shape rows with their evidence columns, the two ratchet rules and the free-reading lane; keep any row you filled when you merge. The pre-cut sweep is unchanged, is named as the PM's, and `release.sh` prints that it does not check it. Otherwise nothing to do.
- **Day one asks two more things of the human** (`process/SEED.md`). Step 1 asks where the project should live online; "nowhere yet" is a good answer, and then the remote is a folder on the same disk, which used to be chosen without asking. Step 6 has the agent say what it added to the spec before it is marked `approved`, which the PRD template now defines: the human said yes to this text. `PROJECT.md` no longer calls `setup.sh`'s runtime half unfilled; if your copy still does and yours is filled, take the sentence out. If your project's only remote is a folder on the same disk, that is your only copy: `process/GIT-HOSTING.md` § 4 is about a hosted one.
- **`process/MANUAL.md` opens with the words the kit uses in its own sense** (leg, seat, belt, slate, ring and others). Nothing to do.
- **`--help` of `move-issue.sh`, `register-commit.sh`, `finish-pr.sh` and `kit-upgrade.sh` is about half as long, or less.** It keeps the usage, every flag, the exit statuses, what the script never does and each warning about losing work; the reasons and the full list of refusals are in the contract it names. Nothing a script does has changed.
- **A card of size `L` becomes several issues when it is minted;** `./scripts/subtask.sh` splits only a card already dispatched. The card templates, `pm.md` and `process/doctrine/rigor-tiers.md` said both. Nothing to do.

### Fixed

- **The commit check no longer takes the trunk's own evidence files for your change.** Where a work branch finished a merge of the trunk that had stopped on a conflict, it refused every file the merge brought under `dev/evidence/`, and its printed command changed nothing. It now refuses only a file that differs from the trunk's, or is removed, and it does so also where the merge keeps nothing of what the trunk brought. Nothing to do.
- **`PROJECT.md`'s Run it row can name your run command when no gate starts the service.** The row now asks for `./scripts/run-it.sh` only where a gate does, and `check-board.sh`'s `[w]` no longer warns on a plain run command unless § The binding gate runs it or `scripts/run-it.sh` is there. If your row names `./scripts/run-it.sh` and no gate starts the service, drop that half.
- **`check-board.sh --full` reports a PRD's change tickets as they are.** `[m]` no longer asks for a ticket back in `pending_changes:` once the PRD holds its `## Changes` line, and *not yet built* is judged for each change by the commit that added its line, so a later edit such as `status: completed` does not bring it back and an earlier unbuilt change is named too. A new card's `prd_at:` is no longer left blank, without a word, where your git always colours its output (`color.ui always`) or an attribute gives `*.md` no text diff.
- **A landing keeps a remote branch that holds work it did not merge.** `finish-pr.sh` deleted it without comparing tips, so a commit pushed from another clone was left on no branch, and the run exited 0. Such a branch is now kept and named, with the commands that show what it holds. The exception: in the clone that pushed it, a tip you have since rewritten locally (a rebase, an amend, a dropped commit) counts as superseded and is deleted, so an ordinary landing after a rebase still deletes the branch. The delete commands the script prints name the tip, so git refuses them once the branch has moved. Nothing to do.
- **`git worktree remove` comes with its warning in two more places.** The `finishing-a-development-branch` skill and the leg brief gave it bare: it deletes another worktree made under the named one's `.worktrees/`, uncommitted work included, without a word. Both now say to look first. Nothing to do.
- **A `## Blocker` section goes above `## Activity`.** Appended below it, it took the lines the mover adds afterwards, and a removed criterion cited on one of them was not seen. If an open card has a section below `## Activity`, move it up.
- **A criterion parked in a comment that closes on the criterion's line can be struck as the refusal says.** `- [ ] ~~AC2 — …~~ [decision: D-NN] -->` was refused `forks-ac-ungraded`. A struck line is a removal only where its first checkbox is the struck one.
- **A changed blob in an `artifact` or `ruling` row is no new verdict.** Changed alone, after code changed past QA's verdict, it let the code land unread.
- **The hooks and the project's other scripts ignore an exported `CDPATH`.** With `export CDPATH=.:~`, as many shell setups have it, every hand commit was refused, day one stopped at its first commit, a cherry-pick of an untagged commit went through, and other steps failed or wrote into folders of odd names. A script of the kit's that you edited or filled, `scripts/verify.sh` and `commit-msg` among them, comes as a merge item: take its `unset CDPATH` line.
- **`register-commit.sh` no longer leads a second card over the first.** Where two people had minted one card id, its refusal said to make your edit in the trunk's copy, and doing that replaced the other person's card. It now prints first how your card takes a free id with its text kept, under the same short name too. Nothing to do; if a card went missing this way, `git log -p -- progress` on your trunk still holds it.
- **A date still to come in your release notes no longer stops `release.sh`.** A line such as "Make a new key before <a later date>" was refused as a release dated before its own changes, with advice to move the header to that date; a date inside an HTML comment was too. Only dates up to today are compared, and a comment that opens its line is not read. If you filled in `scripts/release.sh`, the upgrade lists it to merge: take its new gate (f).
- **`release.sh --approve-shipped` no longer writes a draft over your ship list.** With `SHIP_MANIFEST` empty it wrote `release/shipped.sha256` from every tracked file whether or not one was there, so following the missing-manifest refusal after a slip in the path lost the lines you had deleted and your notes, without a word. It now refuses (`ship-manifest-draft-exists`) and says to set the path or delete the file. If you filled in `scripts/release.sh`, take this from the new copy when you merge it. `git log -p -- release/shipped.sha256` shows an earlier list.
- **A model ladder row that says `DECLARED NONE` is compared with nothing,** in backticks or not. `check-board.sh` `[s]` reported that class's pins as disagreeing, and the `Verify:` line of the model item under Action required failed `--finish` on them with no step that helped.
- **The three-way upgrade route commits on the trunk.** Its last command ran on your branch, where the commit guard refuses it once `CODE_GLOBS` is declared.
- **An exported `CDPATH` no longer misleads `install-kit.sh` or `setup.sh`,** which were refused or wrote into a folder they were not given. The `git remote set-url` line `kit-init.sh` prints for a relative remote no longer stores the path twice, or another folder's, there.
- **The undo `kit-init.sh` prints also clears a board move left in `.kanban-wt/`, staged or committed and not pushed,** after which a later run got no further. With uncommitted edits in a file the undo writes, it names the file and prints no undo until you commit or stash them; following it threw away such edits of `README.md`. Off the trunk it sends you to the trunk first. A work file left by a run cut off while it wrote a card is named as that, with the command that deletes it.
- **Where your remote is not called `origin`, `kit-init.sh` names it and `KWT_REMOTE`,** and no longer only tells you to add `origin`.
- **Run the kit's self-test as an ordinary user.** As root, two of its cases still FAIL; two others, which FAILed there, now SKIP.
- **Your own git settings no longer mislead the kit.** The scripts read what git prints, and some settings change it. If you show signatures on signed commits (`log.showSignature`), a landing reached the trunk and then stopped as "LANDED, NOT FINISHED". With colour always on, or an external diff program, a card could land a change to a ruling it did not name. With untracked files hidden, a stray file passed the release check, and `kit-upgrade.sh --finish` removed a checklist you had not committed. The scripts now ask git for its plain output; your settings and your signing stay as they are. A git hook of your own that runs under a kit command sees that plain output too.
  Settings that change what git does are covered as well: with `merge.ff` or `merge.verifySignatures` set, a landing reported a conflict that was not there; with `push.followTags`, a board move published your own tags. `finish-pr.sh` calls a branch
  already landed only where the trunk holds exactly its change; two changes that differed only in blanks could pass for one. `release.sh` now refuses a submodule that is not at the commit you recorded, also where a setting or `.gitmodules` hides it:
  commit the submodule's move before the cut. With `push.recurseSubmodules=only` its pushes published nothing and said so nowhere, and with `push.followTags` a refused one could publish the tag alone; those it makes and those it prints
  hold under both now. A submodule under `TEST_GLOBS` that a setting hides needs its card's `## Ablation` like any test. Otherwise nothing to do.
- **The board report asks for the line `@AGENTS.md` where it works.** For a `CLAUDE.md` in a folder above the project it told you to add the line there; Claude Code reads an import from the folder of the file that holds it, so the project's `AGENTS.md` stayed unread and the report was satisfied. It now asks for the line in the project's own `CLAUDE.md`, whatever stands above. If you added it above, the warning comes back after the upgrade: do as it says.
- **The log rotation names a dated `## ` heading that holds several sessions.** `archive-progress.sh` counts such a heading and every `### YYYY-MM-DD` under it as one entry, so `--keep-last` could keep nearly the whole log without saying why. It now prints the heading's line in `progress.md`; change that `## ` to `### ` to have the sessions rotate one by one. The count and what moves are unchanged.
- **The command a script prints to bring back a deleted kit file works once the deletion is committed too.** It read `git checkout -- <file>`, which then fails. The edit gate and the commit guard print one that works too. Where any library of `scripts/lib` may be the missing one, it brings back those that are gone and leaves your edits of the others. The upgrade's checklist also prints, for each open card the new gate would refuse, what that refusal says to do next. Nothing to do.
- **The kit's self-test takes nothing from its caller's input, and `run.sh --list` prints only case names on standard output.** One case read lines of whatever the run was started with, so a loop over a list of cases lost some without a word. What else `--list` says, the count of cases still in a pack included, is on standard error now. Nothing to do.
- **A commit is recorded by the agent's own session variable, with nothing to set.** `scripts/githooks/post-commit` reads Claude Code's, Codex's, Antigravity's, OpenCode's and Qwen's after `KIT_SESSION_ID` and before the process lineage, so in a sandbox that refuses `ps`, or in a session's first ten minutes, a landing whose two sessions each carry their own variable is no longer refused `agent-check-unrunnable`. It still is where one agent started the other (a Codex started by Claude), or where the inner one has no variable of its own (Goose, Aider) and so is recorded under the outer one's name; where `ps` is refused too, that one reads as the outer agent itself: `qa-verdict-same-agent`, whose Next lands. Only the Claude Code and Antigravity variables were seen working; the others are read from their source. One process whose agent takes a new session id, as Claude Code is expected to after `/clear`, is now two sessions here, as it already was to the Claude hooks. A card in flight at the upgrade may read as "cannot tell" once; its Next works for it. Otherwise nothing to do.
- **A push no longer notes "(needs force)" for an agent record the remote already has.** When two agents' calls claimed one commit, the first claim was on the remote and the second could not replace it, so nearly every later push printed a note that asked nothing of anyone. The remote still keeps the first claim, and a record refused for any other reason is still named. Nothing to do.
- **A worktree on a branch with no commit yet no longer stops the commit record.** While one stood (`git checkout --orphan`), and in a repository before its first commit, `scripts/hooks/agent-record.sh` recorded no commit at all, so the landing's same-agent check had nothing to read. Nothing to do.
- **`register-commit.sh` lands a blank you filled, refuses a path through a symbolic link, and takes a bit you staged off.** A handoff written as `dev.md` says was refused `register-checkout-stale` where the card moved to its column after your branch was cut, because a filled `Broken: <placeholder>` read as deleting the trunk's work; a copy that lacks a sentence the trunk gained is refused as before. A path like `linked-dir/x.md` landed the bytes from wherever the link leads, a folder outside the repository included; it is refused `register-path-is-link` now: name the file by its own path. A staged `git add --chmod=-x` on a file still executable on disk was dropped; it lands. Otherwise nothing to do.
- **The kit's self-test no longer judges what your project wrote in `setup.sh`.** With the runtime half filled in as the file asks, two cases failed on a sound project: one ran your installer where your lockfile is not, one read your check for `node` as the kit's. What stands between the two `FILL` markers is left out now, so keep the markers; without them those two cases say they did not read the file.
- **The stale-copy refusal of `register-commit.sh` leads out the first time, and costs nobody a line.** For an edit that changes or removes a line the trunk gained after your checkout was cut, the first route `register-checkout-stale` printed ended in the same refusal, and the last had you copy your whole file over a fresh one, which could delete a line another session had landed. It now asks which edit yours is: one that only adds lines is made again on the trunk's copy in your checkout, and one that changes or removes a line is made in a new worktree cut from `<remote>/<trunk>`. `finish-pr.sh`'s squash-conflict refusal says the same of a card edit it hands back, and `register-path-absent` prints a way to fetch the trunk's copy that no longer ends in this refusal. What it refuses is unchanged. Nothing to do.
- **Two printed texts no longer cost you a line or an edit.** `git worktree remove` deletes another worktree made under the named one's `.worktrees/`, unlanded edits included, without a word: `finish-pr.sh`'s note on a branch a worktree holds and `check-board.sh`'s `[f4]` say so now. `move-issue.sh <ID> done` prints the card's `ARCHIVE.md` line and the command that lands it; no sweep ever wrote it, so a card you moved that way before has none. Nothing to do.
- **Renaming a project folder costs your other worktrees nothing at the next board command.** It dropped git's registration of every other linked worktree inside the folder; they stay now. After a rename, run `git worktree repair <path>` for each before the next landing, which still prunes once it has landed (its `--dry-run`, and a refused one, no longer do); the board command says so and `check-board.sh` `[f6]` names them. Never run it in a copy whose original is still there: it takes the original's worktrees. A worktree inside the project that you delete by hand still frees its branch at the next board command, unless it alone holds a commit or an empty folder stands in its place (remove that first). A copied project whose original was renamed, and a renamed project with a link left at its old path, are no longer refused `kanban-wt-unregistered`. No text or refusal sends you to a bare `git worktree prune` any more, which could drop the only reference to an unpublished board change. Otherwise nothing to do.
- **An upgrade moves every row of the model ladder, whatever bytes it holds.** On macOS a row of `.claude/roles/orchestrator.md` with a byte that is not UTF-8 text was dropped with every row below it, while the checklist said to delete the rows there. If your upgrade into 0.16.0 dropped a row, `set-models.sh` refuses its class (`class-not-in-ladder`), and `--all` passes it over: put the row back in `process/MODELS.md` from what `git log -p -- .claude/roles/orchestrator.md` shows. `check-board.sh` `[s]` and `set-models.sh` also read a row whose opening `| **` a table formatter spaced otherwise, and `set-models.sh` leaves a row that says `DECLARED NONE`, and its pin, as they are, and says so. Otherwise nothing to do.
- **An upgrade tells you what the template behind your own `AGENTS.md` or `README.md` changed, and how git can do a merge.** Those files are yours and are never written, so a change to their template went by in silence: 0.16.0 moved the model ladder to `process/MODELS.md` and no item named the adapter's line. The checklist now prints the `git diff` command that shows the change, before the upgrade is committed and after. If you are on 0.16.0 already and your `AGENTS.md` still names `model-provisioning.md` § B.2 or `orchestrator.md` as the ladder's home, point it at `process/MODELS.md`. For the merge items, § Or let git do step 3 has two commands for one file ("One merge item"). `UPGRADE-SEAT.md` says that the short self-test too can outlast one tool call, and that nothing may run beside it. `--finish` accepts a `core.hooksPath` written as a full path to `scripts/githooks` (0.16.0's first item refused it).
- **`progress.md` says what ends its Log.** It said that a `## YYYY-MM-DD` entry does, which stopped being true in 0.16.0. Such an entry is read, but a rotation moves every session under it as one; any other `## ` heading ends the Log. The file is a merge item for you: take the new text above `## Log`.
- **An upgrade ends when all that is left is an act only a person can do.** [`UPGRADE-SEAT.md`](UPGRADE-SEAT.md) step 3 puts such an act (turning the agent's hooks on, or a file the harness refused to let the agent write) on a card in `blocked/`, so the agent can mark the item and finish; `--finish`'s refusal names that step, and an item's `Verify:` line still has to pass. Step 7 has the message for the owner, with one line to paste, and `./scripts/agent-setup.sh <agent>`, refused in a session, prints that line whole. Step 1 names the hat and the project's `POST_MERGE_PREP`. "Or approve the prompt" is gone wherever the kit says how to turn the hooks on: no prompt shows. Nothing to do.
- **What `kit-upgrade.sh` tells you is right in more places.** The checklist says to take the new `scripts/githooks/commit-msg` whole only where its role set is all that differs; it told you to replace a hook you had edited. It says how to run a `Verify:` line by hand: in `bash +H`, since zsh refuses some of them and one that fails can close your terminal. The undo printed after two failed runs undoes both, and lists each changed kit or module file it leaves. `--dry-run` says that `install-kit.sh` is not added, and `--finish` says a killed run's writes are put back only once they are. Nothing to do.
- **A command that fails in `scripts/config.sh` no longer ends a script without a word.** On bash 3.2 (macOS) the scripts that make a card, `subtask.sh` and `archive.sh` stopped there in silence, `--help` included. They say now that the file does not load, and `--help` answers over any `config.sh`; `read-verdict.sh` refuses such a file too (`config-seam-unloadable`). Nothing to do.
- **Commands no longer go wrong at random on a busy machine.** `move-issue.sh … --squash <sha>`, and a consumer's `update_vendored.sh` where the build leaves several artifacts, could end with exit 141 and no word; a landing's note could call a path the trunk has moved a deleted one. `set-models.sh` could refuse a class that exists, and `kit-init.sh --with` could stop after the stamp and before its commit. `read-verdict.sh`, `check-board.sh` and `pack.sh list`, piped into `head`, no longer print a `Broken pipe` error for each line it did not take. If you ship an artifact to other repositories, hand them the new `update_vendored.sh`, which is in the 0.17.0 zip (later ones no longer ship it); otherwise nothing to do.
- **A command a script prints can be pasted into zsh as it is.** Many held a remark after a `#`, which an interactive zsh, macOS's default shell, reads as arguments or, at an apostrophe, as an open quote. The remark stands above the command now, and beside the commands you paste from the manual, the role docs, the skills and the contracts. No command a script prints needs `setopt interactive_comments` any more. Nothing to do.
- **`ask.sh` reads three more ways of writing the channel line, and more ways of naming the principal.** A second directory in parentheses or after `then` (``in `dev/questions/` (not `docs/here/`)``) is a remark. Curly quotes, and a dash joined to the closing slash, are dropped. `PM, Sam`, `PM and Sam`, `Sam or PM`, `PM & Sam`, `Sam + PM`, `PM - Sam`, `Sam (PM)` and `Sam/PM` name the PM seat, so `ask.sh --role PM` is refused there as it was for `the PM (Sam)`; a line that opens with `nobody`, `no one` or `none` names no seat, nor does what follows a `not`. A remark on that line that names a seat (`Sam (PM, QA)`) now counts as naming it: cut the remark.
- **The board report's `[f7]` says which squash it finds:** one whose subject ends `(squash-merge <branch>)`. A card you squashed by hand under another subject always read clean, and still does. Nothing to do.
- **A record whose file only changed mode on the branch is read at the trunk alone, and `read-verdict.sh` knows a card that landed.** The landing took such a branch's older copy as proof of a line the trunk had since rewritten. `read-verdict.sh` no longer calls a `REFUSE` "expected until the landing merges" for a card that landed by squash and kept its branch. Nothing to do.
- **A comment joined to the closing quote of a `CODE_GLOBS` or `TEST_GLOBS` entry is named.** `"src/*"# the app` was read as more entries, without a word, and `src/*` was not enforced; the line is now named as unread, on stderr and in `[g]`: put a space before the `#`. The landing's `ABLATION_CHECK` line no longer calls a `TEST_GLOBS` undeclared whose only line it cannot read. Otherwise nothing to do.
- **Smaller corrections.** `move-issue.sh` and `subtask.sh` offer the rebase of a branch behind the trunk's scripts only where it is not pushed. `kit-init.sh` and `setup.sh` no longer say your own git hooks stopped where the old `core.hooksPath` held none. Two `pack.sh unpack` of one pack at once lose no line of its record. `module.sh enable` works in a project that deleted `scripts/new-refactor.sh` as unused, and says what to do if the script comes back. `agent-setup.sh --unattended claude` launches with your own copy of the unattended profile where there is one. The commands `release.sh` prints to abandon a cut leave an uncommitted edit of yours alone, where they threw it away. The self-test's cases of a killed upgrade take less than half the time. Nothing to do.
- **Day one can be undone and resumed in more states.** The undo `kit-init.sh` prints for a run cut off at its scratch card runs to the end, where the card or its removal was staged; in a checkout behind its trunk it no longer stops over a tracked `.progress-records/`, and says when its merge deletes those records. On a disk that ignores case, a kit file tracked under another case of its name (a `readme.md`) gets the `git mv` that clears it. Nothing to do.
- **`set-models.sh` writes each value into its own cell.** A name typed without backticks in a row's Model cell sent the model into the Effort cell, and one in the Effort cell left the pin and the ladder disagreeing, or, where the cell names something else in backticks as the QA row does `Major`, overwrote that. A row whose Model or Effort cell does not begin with a name in backticks is now refused before anything is written (`ladder-cell-bare`), with the line, the cell and what to write there; `check-board.sh`'s `[s]` reads a cell the same way. Only the class's row in the ladder's own table is read and written: a second table in `process/MODELS.md`, or a class of your own that begins with one of the kit's names (`DevOps`), is left as it is, where a name in backticks there was overwritten. So a row you relabelled `Developer` no longer reads as Dev's: open it with `**Dev**`, a remark after it if you like; `--all` names a class it finds no row for and whose pin it leaves. Keep the ladder above any other table headed Model and Effort.
- **The self-test's module cases pass in a project that deleted the refactor route.** They failed there, and a failed set-up stopped the run.
- **The board report no longer says "clean" over a landing that was killed while its gate ran, or a killed `register-commit.sh`.** The branch's change stays staged in `.kanban-wt`, and every later board command refuses. `check-board.sh`'s `[f5]` named it, but the verdict did not change; now it does, for a change outside `progress/` that no running command holds. `release.sh`'s board gate stops on it too. While a landing runs, as the board lock tells it, `[f5]` says so and the verdict is not touched. The report no longer takes git's index lock, which could refuse a commit running beside it.
- **The kit no longer hands you a command that moves a card to `qa_complete/` with its QA Verdict unread.** For a card whose squash commit is on the trunk, `finish-pr.sh`'s refusals of a branch that had landed (since 0.13.1) and `check-board.sh`'s `[f7]` (0.16.0) printed the move with `--landed-at`, which skips the checks; a squash made by hand, or a commit whose subject only looked like one, went through unread. They print `--squash` now: the move reads the QA Verdict, AC drift, the trunk gate and your `move-check.d` checks, and a refusal says what to fix before you run it again. It does not read who gave the verdict or on which code, as `finish-pr.sh` does, so land with that and not by hand. `finish-pr.sh`'s own move, and the recovery it prints after its checks, are as before. To find a card moved unread since you took 0.13.1 or later, run `grep -rE '→ qa_complete: ' progress | grep -vE 'verdict read at|^progress/(done/)?subtasks/'` and read the QA Verdict table of each card listed; a landing finished by hand from that recovery is listed too.
- **In a clone of the public mirror, `kit-manifest.sh` leaves `.github/` out**, so `install-kit.sh` no longer copies the mirror's front page into your project. Nothing to do.
- **The worktree skill's set-up block runs the installers it guesses at only where `./setup.sh` is missing or its runtime half is not written yet.** Small slips in the documents are mended too. Nothing to do.
- **Day one's closing output says to run `./scripts/agent-check.sh`,** as `process/SEED.md` step 7 does now. `setup.sh`'s command for a missing board column runs in a folder with an apostrophe in its name, and a merge item no longer says that a cut-short run may have left your file part-written: none does. Nothing to do.
- **The design module is at 0.9.1: `slice-asset.py` no longer deletes what you put in an asset's iOS image set.** It replaces its own two files and names every other as `KEPT`; the module's own notes have the rest. A project without the design module enabled has nothing to do.
- **Discarding a branch with uncommitted changes shows them and finishes.** The `finishing-a-development-branch` skill lists them in the confirmation you answer; its removal used to refuse over them without having named them.

