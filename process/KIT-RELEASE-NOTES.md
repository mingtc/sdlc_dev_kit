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

### Changed

- **The unattended profile now says a project adds its own toolchain allow rules.** The profile allows the kit's own commands and none of a project's test runner, build, formatter or live-probe commands, so under `dontAsk` a direct call to one is denied by the harness, with nothing that names the rule to add, and a leg that needs it parks; a gate declared for `./scripts/verify.sh` already runs through that script. Its `_README` now says to add exact `Bash(...)` rules for them to your copy of the profile (the copy and `--settings` route is in `_NOT_ALLOWED_UNATTENDED`). No allow rule changed. No action unless your unattended legs park on such a call; your own copy (`.claude/settings.unattended.json`) is not changed by an upgrade.
- **The start skill now tells an unattended session how to read what it names, and that a call joining its probes is denied whole.** Each version or environment probe is its own call (a call joined with `;`, `&&`, `|`, redirection or a loop is denied whole under the unattended profile), a file is read with the Read tool, `core.hooksPath` is read from `./scripts/check-board.sh`'s "git hooks:" line rather than probed, and the module offer says it is attended only before it names `module.sh`. The profile is unchanged. No action.
- **A `[decision: D-NN]` citation of a ruling the register already held when the card left `todo/` no longer counts as a fork the card resolved wherever it stands outside the acceptance criteria.** Writing a PM's `Rulings:` line in References, as the register's format law says, no longer refuses `dev_complete` under `forks: none`; before, only the Activity and Out of Scope were exempt. A citation on an acceptance-criteria bullet changed or added since `todo/`, under whatever heading, or of a ruling added or changed since, still counts. No action; a project that wrote bare ids to get past the old refusal may restore the brackets.

## [0.14.1] — 2026-12-03

Linux: tested — the kit's self-test ran on Linux 5.15.153.1-microsoft-standard-WSL2 x86_64 at 101fcca8, the commit this release was cut from: 1039 PASS, 0 FAIL, 5 SKIP.

### Action required

- **The unattended profile now allows the commands the start skill gives and `Edit(.kit/session-role)` for the hat file, narrows its `Edit` allow to the project directory, and denies the git forms that skip the gates: merge the new `allow` and `deny` entries into a copy of `.claude/settings.unattended.json.example` that you edited or launch with.** Under the shipped profile an unattended session's first calls were refused with no message: the skill's version probes, the read of `KIT_UNATTENDED` (the skill named no command for it) and a `Write` of `.kit/session-role` (a bare `Edit` rule did not cover it; the skill named no tool). The skill now names `printenv KIT_UNATTENDED`, says to declare the hat with `Edit` or `Write`, and has the principal read with the Read tool, and the profile allows each command as written, with no prefix rule: `Edit(.kit/session-role)`, `Bash(git --version)`, `Bash(claude --version)`, `Bash(python3 --version)`, `Bash(node --version)`, `Bash(bash --version)`, `Bash(printenv KIT_UNATTENDED)` and `Bash(mkdir -p .kit)`. A project that launches the shipped file in place receives them with the upgrade; the check below fails on a copy that lacks one. The file's `_NOT_ALLOWED_UNATTENDED` now also names `archive.sh`, `archive-progress.sh`, `drift-ack.sh`, `kit-manifest.sh` and `kit-upgrade.sh`, which the board report names and the profile already denied, and the module offer in the start skill is now stated as attended only. The allow `Edit` is now `Edit(./**)`: a bare `Edit` reached any path the session could write, outside the project included. The deny list now holds a commit that skips the hooks (`--no-verify`, `-n`), a push that deletes (`:ref`, `--delete`, `-d`), forces (`+ref`), mirrors or moves `main` (`HEAD:main`; write your trunk's name in the two `main` rules if it differs), a rebase that runs a command (`--exec`, `-x`), and an edit of `scripts/hooks/**`, `scripts/config.sh` and `scripts/lib/hat-file.sh`. It is a list of spellings, not a boundary: another spelling of the same act matches no rule, and the file's `_WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT` key says what, if anything, stops those: nothing the kit ships refuses a push by an unnamed spelling; the landing refuses a changed landing tool (the files `finish-pr.sh` lists) and not a changed `scripts/hooks/`, `scripts/githooks/` or `scripts/config.sh`, which QA's review of the diff has to catch; and path rules are relative to the session's directory, so a linked worktree's copy matches none of them. A commit message holding ` -n` or `--no-verify` is denied too (reword it, or commit with `-F <file>`), and so is a session's own edit of `scripts/config.sh`: work in your own copy and delete the rule.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; for e in 'Edit(./**)' 'Edit(.kit/session-role)' 'Bash(git --version)' 'Bash(claude --version)' 'Bash(python3 --version)' 'Bash(node --version)' 'Bash(bash --version)' 'Bash(printenv KIT_UNATTENDED)' 'Bash(mkdir -p .kit)' 'Bash(git commit *--no-verify*)' 'Bash(git commit -n*)' 'Bash(git commit * -n*)' 'Bash(git push * :**)' 'Bash(git push :**)' 'Bash(git push *--delete*)' 'Bash(git push * -d*)' 'Bash(git push * +*)' 'Bash(git push *--mirror*)' 'Bash(git push -f*)' 'Bash(git rebase *--exec*)' 'Bash(git rebase -x*)' 'Bash(git rebase * -x*)' 'Edit(scripts/lib/hat-file.sh)' 'Edit(scripts/hooks/**)'; do grep -qF -- "\"$e\"" "$f" || { echo "$f lacks $e"; exit 1; }; done; ! grep -qE '^[[:space:]]*"Edit",?[[:space:]]*$' "$f" || { echo "$f still allows a bare Edit"; exit 1; }; done )
- **The kit no longer ships outbound notification, and the stall watchdog is `scripts/stall.sh`: if a schedule of yours runs `scripts/notify/stall.sh`, point it at `scripts/stall.sh` and drop `--notify` and `--session`.** Gone from the kit: `scripts/notify.sh`, `scripts/notify-hook.sh`, `scripts/notify/telegram.sh`, `process/contracts/notification.md`, the `NOTIFY_*` and `TELEGRAM_*` names in `.env.example`, the `Notification` hook in `.claude/settings.json.example`, the `Bash(./scripts/notify.sh:*)` allow rule in `.claude/settings.unattended.json.example`, and the manual's and the orchestrator's notification sections. The upgrade does not delete a file your project has: delete `scripts/notify.sh`, `scripts/notify-hook.sh` and `scripts/notify/` when you no longer use them, and remove a `Notification` hook from your `.claude/settings.json`. The watchdog's report and its exit codes (0 moving, 3 stalled, 1 unknown, 2 usage) are unchanged; it sends nothing now, so the schedule that runs it is what carries exit 3 to a person. The unattended profile now allows `Bash(./scripts/stall.sh:*)`; add it to a copy of the profile you edited if an unattended session should run the watchdog. A project that never wired the watchdog or a notification has nothing to do.
  Verify: ( [ -x scripts/stall.sh ] || { echo "scripts/stall.sh is missing or not executable"; exit 1; }; ./scripts/stall.sh --help | grep -F -e '--quiet-minutes' >/dev/null || { echo "scripts/stall.sh --help does not name --quiet-minutes"; exit 1; } )

### Changed

- **`process/UPGRADE-SEAT.md`'s landing recipe no longer lands another seat's work back as the upgrade's.** The recipe reset the worktree to the trunk and then landed everything `git status` listed with `--delete`, so a file another seat added meanwhile was deleted from the trunk, one it deleted was added back, and a line it removed was restored. The recipe is now one `&&` chain: the landing, then `git add -A && git merge -q --ff-only <remote>/<trunk> && git reset -q`, which moves the worktree to the trunk tip and leaves the code you did not land pending. A refused landing stops the chain; the text says what to do when the merge refuses. No action for a project that has finished its upgrade. An upgrade in flight that landed with the old recipe: before its next landing, run `git status` and restore every ` D`, ` M` or `??` path the upgrade did not make (`git checkout <remote>/<trunk> -- <path>`; delete an untracked one), because the old reset left another seat's work in that state and the next landing would take it for the upgrade's.
- **`scripts/kit-manifest.sh` now refuses in a tree that has started (`tree-has-started`), and when it cannot tell (`lived-probe-unavailable`).** It asks the probe `kit-init.sh` refuses on (a stamped `scripts/config.sh`, issue files on the board, a `progress.md` § Log with entries, an `ARCHIVE.md` index). A project made from the kit has its own files in its history, so the manifest the script wrote there listed them, edited kit files among them, as shipped, and an upgrade would then replace an edited file that matched its row. A tree that has started is refused whether or not its manifest is present, and a manifest already present is never offered for removal (`manifest-present` no longer says `rm`): a clone that needs one is cloned afresh. The script is for an unmodified clone of the kit; a project upgrades with `kit-upgrade.sh --into <project>` from the release zip. No action.
- **A tranche or wave run no longer stops at the first issue that fails twice, asks a human or cannot proceed: it parks that issue and runs the next one that can move.** This is the pause law as written (`.claude/roles/orchestrator.md` § The pause law); both runners halted the whole run on `FAILED_AFTER_FIX_ROUND`, `BLOCKED_DEV` and `HUMAN_NEEDED`, and the manual said so for the last. Now those three park the issue, an issue whose `depends_on` names a parked one is skipped (the record says `depends on <id>, which is parked`), and the run halts only when no later issue can move, so a failing last issue still halts it. `NO_VERDICT`, `LEG_ABORTED` and `PARK_UNVERIFIED` still halt the run at once (the issue is unreviewed or its state unknown), and the pause law now names them. A `HUMAN_NEEDED` question goes in the run report's decisions list rather than ending the run.
- **A landing whose gate needs installed dependencies now says what to declare, and `kit-init.sh --prep-command` declares it on day one.** The pre-merge gate runs in a fresh worktree of tracked files, so a project whose tests need an install step passes in its checkout and was refused at the first landing with a `Next:` that blamed the branch. `finish-pr.sh`'s `premerge-gate-failed` and `premerge-gate-could-not-run` refusals, the mover's `qa-complete-gate-failed` and a failed post-merge reading in a fresh tree now name `POST_MERGE_PREP` in `scripts/config.sh` and the `register-commit.sh` line that lands it on the trunk. `kit-init.sh --prep-command '<install command>'` writes the declaration beside `--gate-command` (one line, no single quote; shell syntax is allowed). The landing also no longer refuses a gate checkout that is not at the branch tip (`NOT AT THE REVISION BEING LANDED`): land from the trunk checkout; the checkout must still hold a committed, unmodified `scripts/verify.sh`. `kit/PROJECT.md` gains an `Install dependencies` row in § Stack & run commands; your `PROJECT.md` is yours, so add the row only if you want it. No action.
- **`register-commit.sh` no longer takes a path your checkout lacks as a deletion: it refuses it (`register-path-absent`) unless the call passes `--delete`.** A checkout cut before the trunk gained a file lacks it, and the call used to land the file's removal and print `Published:` as for any edit. With `--delete` the call lands the removal and prints a `Deleted:` line beside `Paths:`. A card moved between `progress/` folders in one call (the old path absent, the same card present in another folder) is refused with or without `--delete` (`register-card-column-move`): move it with `move-issue.sh`. A rename inside one folder names both paths and passes `--delete`. A script or recipe of yours that lands a deletion through `register-commit.sh` needs `--delete`; `process/UPGRADE-SEAT.md`'s landing command has it. No other action.
- **Three `Next:` texts that sent a reader nowhere now name a route that leads out.** (1) `finish-pr.sh` re-run for a card whose squash commit is on the trunk while its branch is gone here and on the remote (a landing cut short after the branch delete) names `move-issue.sh <ID> qa_complete --role <R> --landed-at <that commit>` and no longer sends the card back to `in_progress`; with no such commit on the trunk it keeps the send-back. (2) `squash-conflict` no longer has QA merge by hand in the board worktree and push to the trunk: the branch goes back to its Dev to rebase on the trunk and push, then QA re-runs `finish-pr.sh`. (3) The board worktree's `kanban-sync-unpushed` refusal, when every commit it holds is a board move by what it changed (one card's rename or note plus the one Activity line the mover appends), also prints the discard and the `move-issue.sh` replay of each, oldest first, which a session that saw no failed op can take where `git reset --hard` is allowed; the shipped unattended profile withholds that call, so an unattended session still ends at the ask, as before; any other commit keeps today's text. No action.

