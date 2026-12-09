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
   name, `_claude/` for `.claude/`, so no harness or git reads it as live. Nothing is deleted.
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

**What it needs is the release you are running, exactly as shipped** — and if you followed the kit's
`README.md` § Day one, you probably have it: the `init` commit is made *before* `kit-init.sh` runs,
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
shipped file edited *before* the first commit would pass it; README § Day one commits straight after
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
git switch -c <your-branch> &&
git cherry-pick --no-commit kit
```

It prints `kit was <sha>` first: that is the release you were running, and BACK OUT reads it back
from `$kit_before` (if you lose the shell, set `kit_before=<that sha>` before using BACK OUT).

**If it stopped part-way** — a refused check inside `../kit-upgrade`, or a branch name already
taken — your trunk and your commits were never touched. Run `git worktree remove --force
../kit-upgrade` if that directory is still there, and BACK OUT (below), which undoes only what this
attempt did; then fix the cause and run it again. If it stopped at *nothing to commit*, `kit`
already carries that release from an earlier attempt: run only
`git switch -c <your-branch> && git cherry-pick --no-commit kit`.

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
squashed your history (README § Day one's variant for a first published commit of your own), or the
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

**Before you commit — what this does not do for you:**

- **The Action required items still apply.** This moves text. An **Action required** item is
  something to *do*, and applying its release does not do it. `KIT-VERSION` needs no action unless you
  edited it yourself: the new release's copy arrives with everything else.
- **A clean hunk arrives without a question.** That is what makes this cheap, and it is why nothing
  is committed for you: `git diff --cached` is everything you are about to adopt, and it gets the
  review any change gets.
- **A tree an older `kit-init.sh` stamped conflicts on every stamped line.** From the release that stopped
  stamping, `kit-init.sh` writes no kit file, so there is nothing to stamp by hand after this route; but a
  tree that was stamped before holds the project's prefix, trunk and role set inside its role documents, card
  templates and `scripts/config.sh`, and a three-way merge turns each of those lines into a conflict. Use
  `kit-upgrade.sh` for that tree: it puts the kit's copy back wherever it can show, from your own manifest,
  that the only difference is the stamp, and names the files it cannot (the first Action required item says
  what to do next).
- **A file you replaced or deleted conflicts whenever the kit changes it.** A `README.md` or
  `AGENTS.md` you made your own is left as a content conflict (`git checkout --ours <file>` keeps
  yours); a shipped file you deleted is left as modify/delete (`git rm <file>` keeps it gone). Read
  the version entries below first — the kit's change may be one to carry across by hand.

Then commit it, and land it the way you land anything:

```sh
git commit -m '[<Role>] Upgrade the kit to <X.Y.Z>'
```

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

      ./scripts/new-issue.sh --help | grep -o -- '--id [A-Z]*-NNN'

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

### Action required

- **The unattended profile now allows the `Workflow` tool, and `/orchestrate`'s unattended route names only spellings it allows: merge `"Workflow"` into the `allow` list of a copy of `.claude/settings.unattended.json.example` that you edited or launch with, and set the run id at launch.** Under the shipped profile the orchestrate skill's two phases called a tool with no rule, so `dontAsk` refused it, and the skill told the session to list the board with an `ls $(…)` substitution and to prefix commands with `KIT_PROGRESS_RUN=<id>`, both refused because a rule matches neither a substitution nor a leading assignment. The profile now holds the bare rule `"Workflow"`; the board is listed with `ls progress/*/`; a refused `Workflow` call (a copy without the rule) dispatches the same legs with the Agent tool; and each leg's brief says one command per call, no `cd <dir>;` and no `git -C <dir>`. **The run id is no longer chosen inside the session:** whoever launches an unattended `/orchestrate` sets `KIT_PROGRESS_RUN` in the launch environment, or in the `env` block of `.claude/settings.local.json` (check it is ignored first, and clear it when the run ends); the session reads it back from the day file, and a launch that sets none leaves the records ungrouped and the run report says so. A project that launches the shipped file in place receives the rule with the upgrade; the check below fails on a copy that lacks it.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -qF -- '"Workflow"' "$f" || { echo "$f lacks the Workflow allow rule"; exit 1; }; done )

### Changed

- **`kit-init`'s already-lived refusal now names the remote's own trunk tip, so the undo it prints can be pushed.** The refusal's list of commits to revert was read from your remote-tracking trunk. A run killed after the remote accepted a push but before your client recorded it left that ref behind, so the list omitted the newest commits and the printed `git push` was rejected, after which a re-run no longer refused. On the trunk checkout the refusal now asks the remote for its tip (`git ls-remote`, nothing written, no prompt: `GIT_TERMINAL_PROMPT=0`, and for ssh `BatchMode=yes` and `ConnectTimeout=10` unless `GIT_SSH_COMMAND`, `GIT_SSH` or `core.sshCommand` already names your ssh command). When the tip's commit is in your repository it lists from it and prints `git fetch <remote> +refs/heads/<trunk>:refs/remotes/<remote>/<trunk>` before the `git merge --ff-only`; when it is not (another clone pushed it) it prints that fetch and says to run `kit-init` again for the full list, with no revert or push line. Offline, or on any other branch, it reads as before. Nothing to do.
- **A refusal that sends a Dev to push a rebased branch now says the force push is the operator's act, and parks the card until it has landed.** `finish-pr.sh`'s squash-conflict `Next:` used to tell the Dev to push with `--force-with-lease` and then move the card to `dev_complete`; the unattended profile denies that push, so a session that moved the card anyway handed QA the old tip and the same conflict. The Dev step now says the push is the operator's act: file it through `./scripts/ask.sh --card <ID>`, park the card in `blocked/` with a `--note` naming the question (the move `dev.md` § Getting blocked gives) and carry on with other work, then move it to `dev_complete` once the push has landed. The by-hand pushes `push-retry.sh` prints, the board report's `[f1]` push and the `ps -p` lines of a held board lock carry the same words. Printed text only; no action required.
- **An unattended Dev now parks a card whose question has no workable default.** `roles/dev.md` § Getting blocked: when the working default the Dev filed through `ask.sh` is to wait or pause, or nothing left on the card can be done under it, the Dev moves the card to `blocked/` in the same session, naming the question file in `--note`, and only then picks another card or ends the session. A default the work can go on under leaves the card in `in_progress/`. A card left in `in_progress/` read to a loop's idle rule as ready work, so a loop of such cards ended with nothing any session could move. Prose only; no action required.
- **The self-test's line-ending case no longer aborts the run on a git that tidies its objects in the background after a commit.** On git 2.54 a commit starts an automatic `git repack -d` that deletes the loose objects a local clone is copying, so `case_a_checkout_through_autocrlf_runs_every_shipped_shell_program` could stop the whole self-test with "FIXTURE FAILURE … the clone without .gitattributes failed", at random and with no reason given. Its fixture now commits with `maintenance.auto=false` and `gc.auto=0`. A clone that still fails prints git's own reason in that abort and removes the case's scratch directory. Self-test only; no action required.

## [0.14.3] — 2026-12-07

Linux: not tested — this release was cut without a run of the kit's self-test on Linux at its commit.

### Changed

- **A landing now clears the copies of what it landed from the main checkout, and its Notes print a route the unattended profile allows.** `register-commit.sh` and the other landers used to leave the checkout holding an untracked, staged or edited copy of each path they had just landed, and told you to `rm` it or `git restore` it, which the unattended profile denies, so a session that answered a question stayed refused at its next `git pull --ff-only`. The main checkout's copy is now put back to HEAD, or removed where HEAD lacks the path, only when it holds exactly the bytes that were landed and the fast-forward will follow (the checkout holds no local commit and nothing else is modified), and the checkout is fast-forwarded; otherwise nothing is cleared, and a copy that differs is never touched. What the Notes still print for such a copy (or for a copy in another checkout) is `git checkout <remote>/<trunk> -- '<path>'`, after saying a differing copy holds work the trunk lacks. No action.

- **`register-commit.sh` now refuses an edit of a path whose copy was put back to an older state after you landed it, where it used to land and delete the trunk's lines.** A landing of a path you landed before checks your file against the copy it differs from least (the one last landed, the merge-base's or this checkout's HEAD copy), not always the last landed. A copy discarded back to HEAD (`git checkout -- <path>`) and then edited, without a pull, lacks what that landing added and is refused as `register-checkout-stale` with its route: `git fetch <remote>` and `git checkout <remote>/<trunk> -- '<path>'`, then re-apply your edit and run it again (the checkout replaces your copy, so keep your edit's text). Where two copies fit equally, the landing goes ahead only if every line your file lacks is one the last landing of the path added (the landed log is shared by every session working in the main checkout, so an earlier row may hold another session's line); a landing whose log row was written by an earlier release counts none, so such a tie is refused. A rewrite that removes more of your own landed lines than it adds, or rewords a line an earlier landing added, is refused the same way. A second edit made on the copy the landing left still lands. No action.

- **The commands a refusal or a Note prints are now ones the unattended profile allows, or are named as the operator's act.** A `Next:` that told a session to `mkdir`, `chmod`, `rm`, `mv`, `git -C <dir> …`, `git branch -D`, `git remote set-head` or `git restore` would be denied under `dontAsk` with no message, and the session stalled or forged a way round. Each such route is now an allowed spelling (`git fetch <remote>`, `git worktree list`, `git push <remote> <trunk>`, `git checkout <ref> -- <path>`, `git log <remote>/<trunk>..<sha>`, an empty `.gitkeep` written with the editor tool), or says it is the operator's act and to file it through `./scripts/ask.sh` and carry on, with the command kept for the person who acts (a push of the trunk is only ever printed that way, and the refusal for local trunk commits the remote lacks prints the set-aside first, as two `git switch` commands); advice to discard a file now prints `git checkout HEAD -- <path>` (a bare `git checkout -- <path>` restores the index copy, not HEAD's). No action.

