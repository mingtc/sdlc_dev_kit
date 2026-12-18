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

- **Move the model ladder's rows out of `.claude/roles/orchestrator.md` into `process/MODELS.md`; the upgrade does it where it can.** The ladder (one model and effort per work class) now lives in `process/MODELS.md`, a file your project owns, so day one fills no kit file and later upgrades of the role doc are clean replaces; the role doc keeps the contract and its riders. `kit-upgrade.sh` writes your rows into `process/MODELS.md` byte for byte, and replaces the role doc where filling the ladder was your only edit there. Otherwise the role doc is a merge item: delete the ladder rows and their table from it, then merge the rest. Until the rows have moved, `set-models.sh` refuses (`ladder-unmoved`; `ladder-home-missing` with no `process/MODELS.md`, or one with no ladder row) and `check-board.sh` `[s]` says where they stand.
  Verify: test -f process/MODELS.md && grep -q '^| \*\*' process/MODELS.md && ! grep -q '^| \*\*' .claude/roles/orchestrator.md
- **If you keep a copy of the unattended profile, add a `git mv` deny beside each `Edit` deny in it.** The profile allows `git mv:*`, so `git mv -f <an editable file> <a path the profile denies an Edit of>` overwrote that path past the editor deny. The shipped profile now denies the move onto each of those paths: `"Bash(git mv *.env)"`, `"Bash(git mv *.env.local)"`, `"Bash(git mv *.env.*.local)"`, `"Bash(git mv *scripts/githooks/*)"`, `"Bash(git mv *.claude/settings.json*)"`, `"Bash(git mv *scripts/lib/hat-file.sh*)"`, `"Bash(git mv *scripts/hooks/*)"`, `"Bash(git mv *scripts/config.sh*)"`, `"Bash(git mv *scripts/run-it.sh*)"`, `"Bash(git mv *scripts/run-it.probes*)"`. Add the ones for the paths your copy denies an `Edit` of, to its `deny` list; `git checkout <ref> -- <path>` still restores a committed version, and QA's review of the diff is what stands for that. A project with no copy of the profile has nothing to do.
  Verify: ( ex=.claude/settings.unattended.json.example; [ -f "$ex" ] || { echo "no $ex"; exit 1; }; n=$(grep -c '"Bash(git mv ' "$ex" || true); [ "$n" -gt 0 ] || { echo "$ex holds no git mv deny"; exit 1; }; for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -o '"Bash(git mv [^"]*)"' "$ex" | while IFS= read -r r; do grep -qF -- "$r" "$f" || { echo "$f lacks $r"; exit 1; }; done || exit 1; done )
- **Write the title and the acceptance criteria of every card that is in flight with a template's own text on it, before the new kit moves or lands it.** `move-issue.sh <id> dev_complete` and `finish-pr.sh` now refuse (`card-template-placeholder`) a card whose `title:` line, or whose `- [ ]` acceptance bullet, is a line of your `.claude/templates/ISSUE`, `BUG`, `REFACTOR` or `SUBTASK` word for word (a template line counts when it holds a placeholder such as `<statement>`: `<`, then a character that is not a space, a digit, `=`, `!`, `-`, `<` or `>`, then text with no `<` or `>`, then `>`; a fixed line of yours whose `<` is prose, `latency < 200ms`, does not), and `kit-upgrade.sh` lists such a card among those it would refuse, so the finding comes before the move does. The cards that count are those in `progress/in_progress/`, `progress/dev_complete/` and `progress/blocked/`, the three columns the upgrade's check reads: a card already in `progress/qa_complete/` has landed and is not refused again. `subtask.sh move <slice> dev_complete` refuses a slice the same way, and the upgrade lists a slice in `progress/subtasks/*/in_progress/` or `progress/subtasks/*/blocked/` too, and its `--finish` refuses until each one it lists is written; the Verify line below reads those five places. Open each card the Verify line below names, replace the `title:` line and each placeholder criterion with the card's own text (delete the placeholder criteria it does not use: replacing or deleting a criterion that was only the template's text is writing the card, not a changed criterion, and needs no decision citation), and land the card with `./scripts/register-commit.sh`; then run the move again.
  Verify: ( [ -f .claude/templates/ISSUE.template.md ] || exit 0; ph="$(mktemp)" || exit 1; for t in ISSUE BUG REFACTOR SUBTASK; do cat ".claude/templates/$t.template.md" 2>/dev/null; done | tr -d '\r' | LC_ALL=C awk '/^title:/ && /<[^<>[:space:][:digit:]=!-][^<>]*>/ { print } /^- \[ \] / && /<[^<>[:space:][:digit:]=!-][^<>]*>/ { print }' | sed 's/[[:space:]]*$//' > "$ph"; bad=""; for c in progress/in_progress/*.md progress/dev_complete/*.md progress/blocked/*.md progress/subtasks/*/in_progress/*.md progress/subtasks/*/blocked/*.md; do [ -f "$c" ] || continue; [ -z "$(tr -d '\r' < "$c" | sed 's/[[:space:]]*$//' | grep -xFf "$ph")" ] || bad="$bad $c"; done; rm -f "$ph"; [ -z "$bad" ] || { echo "cards still carrying a template's own text:$bad"; exit 1; } )
- **If your `scripts/config.sh` declares `MUTANT_CMD`, give every in-flight slice that has a branch of its own a mutant or a waiver for each AC its QA Verdict marks `PASS`, before the new kit moves it.** `subtask.sh move <id> qa_complete` on such a slice now runs the gate in full, and refuses `mutant-unusable` a `PASS` (or `PASS_AC_CORRECTED`) row that has neither a mutant file under `dev/evidence/<slice id>/mutants/` (`AC: <AC id>` in its header) nor a line `<AC id>: <a reason of at least two words>` in that directory's `waivers.txt`; before this release the move read only the format of the files that were there. The Verify line below names each slice in `progress/subtasks/*/dev_complete/` whose `branch:` resolves here (locally or on `origin`) and that has such a row. It reads your working tree, so run it with the trunk pulled; it cannot see whether the branch changes a `CODE_GLOBS` path, and a branch that changes none is not run, so a slice it names may still move. QA lands the mutant or the waiver (`./scripts/register-commit.sh --role QA`); the format is in `dev/evidence/README.md`, and a waiver is for an AC no code of this slice can break. A project that declares no `MUTANT_CMD` has nothing to do. Separately, if `PROJECT.md`'s "Their channel" line names a single file rather than a directory, a `ruling` row cannot be cited from it (the refusal says so and names the route): declare a directory such as `dev/questions/`, one file per question, before QA cites one, and if you move an old one-file channel into that directory, split it first, one question per file; the Verify line below does not read this.
  Verify: ( [ -f scripts/config.sh ] || exit 0; grep -q "^MUTANT_CMD='[^']" scripts/config.sh || exit 0; bad=""; for c in progress/subtasks/*/dev_complete/*.md; do [ -f "$c" ] || continue; id="$(sed -n 's/^id:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; b="$(sed -n 's/^branch:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; [ -n "$id" ] && [ -n "$b" ] || continue; git rev-parse --verify -q "refs/heads/$b" > /dev/null || git rev-parse --verify -q "refs/remotes/origin/$b" > /dev/null || continue; d="dev/evidence/$id/mutants"; for ac in $(awk -F'|' 'NF > 3 { a = $2; v = $3; gsub(/[ `*\r]/, "", a); gsub(/[ `*\r]/, "", v); if (a != "" && a != "shadow-check" && a != "ACid" && (v == "PASS" || v == "PASS_AC_CORRECTED")) print a }' "$c"); do grep -qx "AC: *$ac *" "$d"/*.patch 2> /dev/null && continue; [ "$(sed -n "s/^$ac:[[:space:]]*//p" "$d/waivers.txt" 2> /dev/null | sed -n '1p' | wc -w | tr -d ' ')" -ge 2 ] && continue; bad="$bad $id:$ac"; done; done; [ -z "$bad" ] || { echo "slices with a PASS row and no mutant or waiver:$bad"; exit 1; } )

- **Turn the Claude Code hooks on, or every landing will refuse the same-agent check.** A project already running the kit has no `.claude/settings.json` (the file ships as `settings.json.example`), so the check that keeps the Dev → QA boundary hard never ran and printed `AGENT_CHECK: UNRUNNABLE` while the landing went on. `finish-pr.sh` (and `subtask.sh move <slice> qa_complete` for a slice with a branch of its own) now REFUSES it, `agent-check-unrunnable`, with a Next that names the cause. The one act, in your own terminal at the project root: `cp .claude/settings.json.example .claude/settings.json`, then restart the session; the commits made after that carry an identity record. Where the harness cannot run those hooks (another harness, a project that chose `--no-hooks`), `scripts/githooks/post-commit` now records each commit's session in `refs/kit-agent-git/` from `KIT_SESSION_ID` and `KIT_AGENT_ID` where a harness exports them, else from the commit's process lineage; a commit made in a session younger than ten minutes, from a `python3 -c` child or through a per-call launcher reads as UNRUNNABLE, never as a second agent, so a freshly started session cannot land its own review for ten minutes. A card whose commits predate the hooks lands with `./scripts/finish-pr.sh <ID> --unchecked "<reason>"`: the reason goes into the squash body and the card's Activity line, and it never waives a same-agent refusal. A project with a `.claude/settings.json` of its own that differs from the example merges the example's `hooks` entries into it by hand. The Verify line below checks only the git half every project has (the post-commit hook and `core.hooksPath`); whether `.claude/settings.json` wires `scripts/hooks/agent-record.sh` stays your decision, since a project on `--no-hooks`, or on another harness, runs on the git record. `kit-upgrade.sh` installs `scripts/githooks/post-commit` with the rest of the kit (it is the kit's own file, executable, and runs from `core.hooksPath`, which `kit-init.sh` and `setup.sh --kit-only` set to `scripts/githooks`); a clone that never ran either records nothing until it does.
  Verify: ( [ -x scripts/githooks/post-commit ] && [ "$(git config core.hooksPath)" = scripts/githooks ] ) || { echo "the git half of the Dev -> QA boundary is not on here: scripts/githooks/post-commit is missing or not executable, or core.hooksPath is not scripts/githooks (run ./setup.sh --kit-only)"; exit 1; }
- **If you keep a copy of the unattended profile, narrow its push rule and write its guard-file denies `**/scripts/...`.** The shipped profile allowed `Bash(git push:*)`, every push, so a spelling no deny rule names (`--del`, `-uf`, `HEAD:refs/heads/main`) reached the remote; under `dontAsk` a call no allow rule covers is refused, so it now allows the branch push only: `"Bash(git push -u origin <kind>/*)"` and `"Bash(git push origin <kind>/*)"` for each branch kind the Dev role doc names (`feature`, `fix`, `refactor`), with the force, delete, mirror and trunk-move denies kept. Each of its `Edit(scripts/hooks/**)`-style denies (`scripts/githooks/**`, `scripts/config.sh`, `scripts/lib/hat-file.sh`, `scripts/run-it.sh`, `scripts/run-it.probes`) now has a second, `Edit(**/scripts/...)`, beside it (the bare one stays, because earlier notes' Verify lines name it), which the documented gitignore-style patterns match at any depth under the session's directory (a linked worktree's copy included; the documentation says nothing of a dot-directory, so a review run of claude 2.1.346 under `dontAsk` checked it: the `.worktrees/<branch>/` copy was denied like the root one), and `scripts/lib/qa-gate.sh` gains an Edit deny and a `git mv` deny. A project with no copy of the profile has nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; ! grep -qF -- '"Bash(git push:*)"' "$f" || { echo "$f still allows every push (Bash(git push:*))"; exit 1; }; done )
- **If you keep a copy of the unattended profile, allow `/start`'s two git identity reads in it.** `/start` now checks that `git config user.name` and `git config user.email` print values; the shipped profile allows exactly those two commands (not `git config:*`, which writes), and a copy without them refuses both under `dontAsk`.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; for k in name email; do grep -qF -- "\"Bash(git config user.$k)\"" "$f" || { echo "$f lacks the git config user.$k allow rule"; exit 1; }; done; done )
- **If `PROJECT.md`'s question channel names one file, or a file in it holds several questions, split it with `./scripts/ask.sh --split <file>`, attach its answers, and declare a directory channel.** No answer in such a file can be tied to one question: `check-board.sh`'s `[t]` skips it, a `ruling` row citing it is refused, and a question asked there cannot take points or the answer block. `--split` writes one file per question into the declared directory channel (else `<file without .md>/`), places no answer and leaves the file as it is; it prints each answer block verbatim with the file of the question it follows, which is not always the one it answers. Append each answer to the file it answers and land it with `scripts/register-commit.sh`, re-cite the new file in `requirements/DECISIONS.md` wherever an entry cited the old one, `git rm` the old file, and set "Their channel" to the directory (`process/contracts/ask.md` § 5a).
  Verify: ( [ -f PROJECT.md ] && [ -r scripts/lib/pm-field.sh ] || exit 0; . scripts/lib/pm-field.sh; v="$(kit_pm_field '\\*\\*Their channel:\\*\\*' PROJECT.md)"; ! kit_pm_blank "$v" || exit 0; t="$(kit_pm_channel_token "$v")"; d="$(kit_pm_channel_dir . "$t")"; rc=$?; [ "$rc" -ne 2 ] || { echo "the question channel $t is one file: ./scripts/ask.sh --split $t (if it exists), then declare a directory channel in PROJECT.md"; exit 1; }; [ "$rc" -eq 0 ] || exit 0; for f in "$d"/*.md; do [ -f "$f" ] || continue; [ "$(grep -c '^# Question from' "$f")" -le 1 ] || { echo "$f holds several questions: ./scripts/ask.sh --split $f"; exit 1; }; done )

### Changed

- **A card may opt in to QA reading an image; the default stays the ban.** A card, or the brief that dispatches QA, can name an image (an owner's screenshot, say) as read by the reviewer, and the row's pointer then carries a quoted note of what it saw; no brief carries the seat's description of an image to a fresh-eyes leg. `.claude/agents/qa-worker.md`, `dev/evidence/README.md` and the runners' leg brief say so; nothing to do unless your cards cite screenshots.
- **The PM's Definition of Ready and session-end checklist each gain a box, and `qa.md` one sentence.** An AC is answerable `PASS` or `FAIL` and never names `HUMAN_NEEDED` as its outcome (no landing takes that row), and an AC that holds only if something exists is split; a PM re-reads the front door (`README.md`, `requirements/CORPUS.md`) against the product at session end. `qa.md`: an answered "no" to a `HUMAN_NEEDED` question is a ruling that amends the AC with `[decision: D-NN]`, not a `PASS`.
- **A decision register already at two digits continues at two.** `process/contracts/id-minting.md` § 2 and the register's own header say it continues at two until it outgrows two (99, then 100) and never pads a new id wider than its own; three digits is for a new register; the examples in `ask.sh`'s usage and refusal and in `contracts/ask.md` are written with three.
- **A push that a remote refuses for the agent records says so.** `kit_agent_records_push` discarded the push's words and blamed a different record or a failed push. When the remote rejects the `refs/kit-agent/*` or `refs/kit-agent-git/*` refs (GitHub takes only commits at refs outside `refs/tags`, and a record is a blob), the Note now says the records stay local and that a landing from another clone reads `AGENT_CHECK: UNRUNNABLE` and needs `--unchecked "<reason>"`. `process/contracts/agent-record.md` § 4 and `process/GIT-HOSTING.md` § 5.1 no longer say the records reach every remote. The trunk push is unaffected.
- **A QA Verdict table with several kinds of defect is refused once, naming them all.** `finish-pr.sh`, `move-issue.sh <id> qa_complete`, `subtask.sh move <id> qa_complete` and the pre-commit hook refused one kind at a time (no usable evidence, then a self-pointer, then a quote missing…), so each took its own trunk commit to discover. The refusal now opens `Error: <id>'s QA Verdict table has <n> problems: <rule ids>.` and prints each kind's own message and `Next:` (the pre-commit hook prints each kind's message and, as before, its own `Next:`); its one progress record carries the first kind's rule id. A table with one kind of defect is refused exactly as before, and a missing table or a cell check that could not answer is still refused at once. Nothing to do.
- **A printed step that runs `kit-init.sh` or `set-models.sh`, or edits `scripts/config.sh`, says it is the operator's act.** The scripts printed these steps unlabelled, though the unattended profile allows neither script nor an edit of `scripts/config.sh`: the `Next:` of a missing or empty `scripts/config.sh`, of an empty gate table, of a missing gate runner, of a failed `POST_MERGE_PREP`, the hint printed beside a gate that failed only in its fresh tree, of a module enabled before `kit-init.sh`, of an unreadable board-property declaration, the remote-HEAD message and the model-ladder report. Each now carries "the operator's act: file it through ./scripts/ask.sh and carry on", so an unattended session files it and goes on. Nothing to do.
- **`register-commit.sh` no longer calls a copy it just landed work the trunk lacks.** Run from a branch worktree, its Note said such a copy "differs from what was landed" and "holds work the trunk lacks", though it was byte for byte what landed and differed only from that worktree's older HEAD. A copy that is exactly what landed, with an index entry of the landed blob or HEAD's, is now named so, with the same clear route; any other copy keeps the warning. Nothing to do.
- **The post-merge reading goes to a fresh worktree prepared by `POST_MERGE_PREP` whenever the landed commit declares one.** It read a clean gate checkout in place, which a primary checkout whose work is all in worktrees has never installed into, so a first landing that needs an install printed `post-merge verify --quick: FAIL … may be red; fix it ON <trunk>` about a green trunk. The gate checkout is now neither moved nor prepared when a prep is declared; with none declared the reading is as before. When no temporary file can be made to read the declaration, the reading is `COULD NOT RUN` and names `POST_MERGE_PREP`, never a reading in place. Nothing to do.
- **A malformed mutant file is refused when the card moves to `qa_complete/`, when a slice does, and when it is staged; a card still carrying a template's own title or acceptance line is refused at `dev_complete/` and at the landing.** If your `scripts/config.sh` declares `MUTANT_CMD`, `move-issue.sh <id> qa_complete` and `subtask.sh move <id> qa_complete` now read QA's files under `dev/evidence/<card>/mutants/` and refuse `mutant-unusable` (the file and its reason named, and the route that lands a corrected file) instead of leaving the fault for `finish-pr.sh`; `scripts/githooks/pre-commit` refuses a commit that stages a malformed `*.patch` there (`pre-commit-mutant-unusable`), and `kit-upgrade.sh` reads them on open cards. None of these runs `MUTANT_CMD`, and a project that declares none sees nothing new. `move-issue.sh <id> dev_complete`, `subtask.sh move <id> dev_complete` and `finish-pr.sh` refuse `card-template-placeholder` when the card's title or an acceptance bullet is a line of `.claude/templates/ISSUE`, `BUG`, `REFACTOR` or `SUBTASK` word for word; fill the line in, or delete it. A project with no templates is not checked. The `MUTANT_CHECK: did not run` line of a dry run says `MUTANT_CMD` is armed when it is declared and no card sits in `dev_complete/`.
- **A slice with a branch of its own runs the project's mutants when it moves to `qa_complete/`, and a QA row can cite a human's answer as `ruling` evidence.** If `scripts/config.sh` declares `MUTANT_CMD`, `subtask.sh move <id> qa_complete` on a slice whose `branch:` resolves now runs it on that branch: the runs a landing makes, made before the kanban lock and re-checked under it (`mutant-inputs-changed` if a mutant, the command or the card moved meanwhile). It refuses a surviving mutant (`mutant-survived`, the file named) and, because the gate runs in full, a PASS row with no mutant and no waiver (`mutant-unusable`; the Action required entry above finds them). A slice with no branch of its own and a declared `MUTANT_CMD` prints `MUTANT_CHECK: did not run — the slice has no branch of its own` and moves; with none declared it says nothing, and a scratch directory that cannot be made refuses nothing where none is declared. A `HUMAN_NEEDED` row becomes a `PASS` row of the new evidence kind `ruling`: its pointer is `<question file> <full blob sha>`, and the landing and the move read the file on the trunk. It must be a file in the directory channel `PROJECT.md` declares (a channel that is a single file holds no ruling: every answer is added at the end of the file, whichever question it is for), written by `scripts/ask.sh` (a `# Question from` heading), holding a question whose `**Parks card:**` line is the card, answered below that question's own `**To answer:**` line by a closed `**Answer (<date>, <who>):**` with text in it that is not the template's placeholder (refusal `qa-verdict-pointer-unresolved`, its Next stating the trunk-only rule); a file holding more than one question is refused in any channel (an answer added at the end of a file is read as the last question's whichever it is for): split it, one question per file. The process-tree walk that reaps a hung `MUTANT_CMD` also reads a `ps` without `-ax` (busybox).
- **The QA gate hides fewer lines behind an HTML comment nothing closes, `[g]` reports two missing day-one files, and three refusals read differently.** A `<!--` that opens its line and is never closed now hides only to the end of the list item that holds it, and one indented four or more columns past that item's text (or past column 0 outside any item) hides nothing: it is indented code or a paragraph's continuation, which a reader sees. So does a `<!--` that follows a `-->` on its own line. A card that hid an AC bullet or a verdict row either way now shows it to the gate: if a landing now refuses over a line it did not read before, close the comment with `-->`. `check-board.sh`'s `[g]` adds a `DAY-ONE FILES` line naming `process/KIT-FEEDBACK.md` or `process/LOCAL-PROCEDURES.md` when either is absent; it reports only and moves no verdict. `role-not-on-trunk` and `role-trunk-unread` now say to land the role's declaration on the trunk, as adding a role does; the `kanban-sync-unpushed` refusal and `[f2]` state the failed-op condition as the operator's criterion for publishing, and a discard route says the discard is the operator's act and the re-run of the op's command yours.

- **`[g]` names the blanks `AGENTS.md` still holds from the adapter template.** A new ADAPTER BLANKS line reads `AGENTS.md` against `process/templates/AGENTS-adapter.template.md` as your tree holds it, so a customised template is honoured, and names by line each blank the template ships that is still there, including one with a capital initial or wrapped over two lines. It warns only: `[g]`'s verdict and the board's do not change, though a `[g]` that reads COMPLETE is shown in full while it warns. It cannot see a blank inside a longer code span, one shaped like an HTML tag (`<a …>`), or one the template never shipped.
- **The fix-round budget is stated in `process/doctrine/fix-execution.md` § A.5c, the watchdog's example scheduler line sends only a finding, and the progress-rotation command carries `--apply`.** `process/doctrine/orchestration.md` § B item 5, the part your adapter fills, now asks only who may authorize another fix round and cites § A.5c for the budget itself (one bounded fix round on a QA FAIL, then the issue parks; unchanged). The crontab example in `process/contracts/liveness-watchdog.md` keeps `stall.sh`'s output and prints it only on a non-zero exit, where the old line let a mailing scheduler send a "moving" message every run. `process/MANUAL.md`'s `archive-progress.sh` line now rotates; without `--apply` it only previews. Nothing to do, unless you scheduled the old example line: replace it with the new one.
- **A landing's clear of a copy no longer leaves a half-state, the Stop hook reads a full-width question mark in Chinese or Japanese text, and a few refusals read differently.** When the clear of an exact copy of a landed path cannot remove the file, the staged entry it dropped goes back and a line says the copy was left; a staged entry of exactly the landed blob whose file is already gone is cleared with a line; the Note for a dirty main checkout says the clear of an exact copy is the landing checkout's. The Stop hook now counts a full-width `？` that is followed by CJK text, or closed by a CJK bracket and followed by text, as a question; before an ASCII letter (a URL) it still does not. The mutant gate's wrong-red refusal says "the first new line naming a failure word", cuts it on a character and reads the unmutated run whatever the temporary directory is called; the set-aside line says "a step refused over an edit of yours"; the seat-hat refusal names `scripts/lib/hat-file.sh` and its restore route if that library did not load.
- **The refusal for a missing `scripts/verify.sh` names the command that records its executable bit when `core.fileMode=false`.** `finish-pr.sh`'s `premerge-gate-runner-absent` and `move-issue.sh`'s `qa-complete-gate-runner-absent` said to commit the runner executable (mode 100755), but under `core.fileMode=false` a `git add` of a new executable file records 100644; their Next now adds `git update-index --chmod=+x scripts/verify.sh`, then commit. Nothing to do; the refusals themselves are unchanged.
- **The design module is at 0.9.0: a stretchable asset (one SVG and its slice insets) has a tool that writes its web `border-image`, its iOS image set and its Android `.9.png` files, and the rule it follows is written down.** `scripts/design/slice-asset.py`, and `requirements/design/README.md` § 9; the module's own notes have the detail, and one Action required item for a project with a canvas directory named `assets`, which is now a reserved name. A project without the design module enabled has nothing to do.

- **`kit-init.sh` wires the Claude Code hooks unless told not to, and `register-commit.sh` refuses a code path.** A new project gets `.claude/settings.json` copied from the example and committed with the rest; `--no-hooks` leaves them off and the closing output names the act, `--enable-hooks` is accepted and changes nothing, and a `.claude/settings.json` that differs from the example no longer refuses the run: it is left untouched and the closing output says to merge. `register-commit.sh` refuses a path under the trunk's `CODE_GLOBS` (`register-code-path`; code lands through a branch and `finish-pr.sh`); where `CODE_GLOBS` is not declared the call lands with one `NOTE:` line, and `# DECLARED EMPTY` says nothing.

- **The landing holds the guard hooks.** `finish-pr.sh`'s list of files the landing must run as the trunk's committed copy now names every file under `scripts/githooks/` and `scripts/hooks/`, so a branch that edits a commit hook or a harness hook is refused (`lander-not-trunk-copy`, the files named) when it is landed from its own checkout; the trunk's copy, from the main checkout, lands it. `scripts/config.sh` stays off the list: a Dev edits it legitimately.
- **The board report names a card that landed and was never moved out of `dev_complete/`, and the verdict no longer reads clean over it.** A `finish-pr.sh` killed after its squash commit reached the trunk and before the move to `qa_complete/` left the card in `dev_complete/` while every check read consistent; the route was printed only to a re-run of the script, which no later session made. `check-board.sh` has a new line, `[f7]`, under its own `[f]` header: for each card in `dev_complete/` it searches `<remote>/<trunk>`, as last fetched (it never fetches), for the card's squash commit (`[<Role>] <ID>: … (squash-merge <branch>)`) later than the card's last move into `dev_complete/`, and on a hit prints a `⚠` line, the move that finishes the landing (`./scripts/move-issue.sh <ID> qa_complete --role <Role> --landed-at <sha> --note '<what the review found>'`, which checks the sha) and, where the card's branch is still on the remote, the delete the landing never reached (the operator's act). The verdict line then reads that findings are above, where it read clean; a card landed once and re-cut, and a card with only a QA-verdict commit, are not named. Every `[f7]` line says when the remote ref was last read, so a report from a checkout that has not fetched says so. Nothing to do; if the line names a card, run the printed move.
- **A move to `qa_complete/` reads the card's squash commits on the trunk since it entered the column it leaves, and takes a new `--squash <sha>`.** With no `--landed-at`, one such squash is recorded (`landed_at=derived:<sha>`) and named in a Note, and every check a bare move runs still runs; two or more refuse (`landed-at-ambiguous`), printing a `--squash <sha>` route for each, which records the one named (`landed_at=chosen:<sha>`) and also runs every check. `--landed-at` stays `finish-pr.sh`'s route: it must be one of those squashes and is recorded (`landed_at=given:<sha>`), so a re-cut card's older squash, or another card's squash that quotes the id, is now refused (`landed-at-unverified`), and `finish-pr.sh` no longer offers it for a gone branch. In a shallow clone the move says a squash past its history is not read and names `git fetch --deepen`. Nothing to do.
- **A question `ask.sh` writes into a directory channel carries its id and the answer block the principal fills, and a `ruling` row is read for the points its card parks.** The file now ends with `**Answer (<YYYY-MM-DD>, <who>) to <id>:**` and one `P<n>: <yes | no | your words>` line per point: the principal fills that block in place, and an `**Answer` block appended below it without the id is not read (the file's `**To answer:**` line and the landing's `Next:` say so). `--point "<text>" --default "<default>"` splits a question into points; `--card <ID>[:P<n>]` is repeatable and parks a card on one point. New refusals: `ask-format-line-in-question`, `ask-default-not-per-point`, `ask-point-no-default`, `ask-point-multiline`, `ask-decision-with-points`, `ask-card-point-unknown`, `ask-card-repeated`, `ask-points-need-directory` (`process/contracts/ask.md` § 3). A `ruling` row citing such a file is refused, each with its own `Next:`, for an open point, an answer on no point's line, another question's id, or a point the question does not list. Files written before, and every question in a one-file channel, read as they did. Nothing to do.
- **`check-board.sh`'s `[t]` reads a question of several points per point.** Each answered point is listed as `<path>#P<n>` with the card parked on it, and is reconciled by a `requirements/DECISIONS.md` line citing `<path>#P<n>` at or after that point's answer; the bare path reconciles none of them (the PM-hat leg's act 1 in `.claude/roles/orchestrator.md` now cites it so). An ambiguous answer, a header naming another question's id and an `**Answer` block appended without the id are each named on one `⚠` line, with what the principal does about it. A question of one point, and every file written before, reads as it did. Nothing to do.
- **`kit-init.sh --gate-command` tidies what it fills and warns about a gate that checks nothing; `/start` checks git's identity; the commit-attribution sheet states what `MSG_OK` skips.** Filling `scripts/verify.sh`'s empty `GATES` table now drops the frame's `EMPTY ON PURPOSE` comment, and a gate of `true` or `:` draws one `⚠` line saying it passes every landing. `/start` § 1 checks `git config user.name` and `user.email` (which `kit-init.sh` refuses without) and, where the hooks stay off, names the `attribution` key that stops the commit guard refusing Claude Code's co-author trailer. `process/contracts/commit-attribution.md` now says the `MSG_OK` escape exempts the whole message, role set and trailer rule included, as the hook always did. Nothing to do.
- **A fresh unpack has an installer, and the bootstrap `AGENTS.md` says what a missing `.claude/` means.** A Finder, drag or `cp *` copy of the kit drops every path that starts with a dot, `.claude/` and `/start` with it. `bash install-kit.sh <target>`, at the zip's root, copies every row of `process/KIT-MANIFEST` into `<target>`, never overwrites (a file already there with the kit's bytes is skipped, so a folder a lossy copy left is completed; any other file in the way refuses the run, named, with nothing copied), and checks the copy (its sha256 too, where `shasum` or `sha256sum` is on PATH). `README.md` § Get it gives it as the route, and the stub's first lines say that no `.claude/skills/start/SKILL.md` means a lossy copy. Nothing to do: `kit-upgrade.sh` places `install-kit.sh` like any kit file, and you may delete it (`DELETE-IF-UNUSED`).
- **`PROJECT.md`'s role-gate row ships filled.** It named the kit's own declaration file and still read as a blank; it now names the hooks that enforce the gate, `scripts/hooks/require-role.sh` and `scripts/githooks/commit-msg`, and the declaration file `.kit/session-role`, so it is a fixed row the board report reads as filled. Nothing to do: a row you filled stays yours, and a row still holding the old blank can take the shipped text.

### Fixed

- **Two runs of `module.sh` or `kit-upgrade.sh` that take over a killed run's module lock at once no longer both go on, with each other or with a run of an older kit.** Each run leaves a claim named by its own pid beside the module lock, removes only a claim whose process is gone, goes on only when no other run's claim is live, and then takes the takeover directory an older kit's run also takes, so the two take turns. Otherwise it waits and is refused `module-busy` as before, now naming the run that holds the claim. The refusal's `Next:` names both forms of the claim.
- **A module lock held by another user's run is no longer taken over as a killed run's.** `module.sh` and `kit-upgrade.sh` read a lock, a claim or a takeover directory as a stopped run's when `kill -0` failed on its pid, and `kill -0` also fails for a live process of another user, so a run could take over a lock another user's run still held, and the two wrote the module record together. A pid now reads as gone only when `ps -p` cannot find it either, so that run is refused `module-busy`, naming the pid. The refusal's `Next:` now says to remove the lock only if that pid is not a `module.sh` or `kit-upgrade.sh` run, since a pid handed to another process still reads as live. A run in another pid namespace (a container sharing the checkout) is still not seen, and where `ps` is absent or takes no `-p` (busybox's) `kill -0` alone decides, as before. Nothing to do.
- **A commit is no longer claimed by another session's Bash call that happened to overlap it.** With the hooks wired, every call running when a commit appeared added its own identity to the commit's record, so two sessions working one repository at once left the commit with two identities, and its landing was refused `agent-check-unrunnable` (ambiguous). A call now skips a commit whose git record (`refs/kit-agent-git/`, written by the `post-commit` hook as the commit is made) holds another session's process lineage. That record now also lists every long-lived ancestor of the commit (`lineage=` lines, which the landing's comparison does not read), so a commit your session made through a program older than ten minutes, such as a `make`, is still claimed by your own calls. Where the record cannot tell, both calls claim the commit as before. Two dispatched agents of one session share a lineage, so their overlapping calls still both claim, and the landing still refuses that commit with its `Next:`. Nothing to do.
- **A landing with a `TMPDIR` that holds a backslash no longer fails the mutant check's export on GNU `tar`.** With `MUTANT_CMD` declared, `finish-pr.sh` exported the branch with `tar -x -C <dir>`, and GNU `tar` (Linux) unquotes that name, so a `\t` in the temporary directory's path became a TAB and the landing was refused `mutant-check-could-not-run` ("could not export the branch"). The export now enters the directory first and passes `tar` no name; the same change is made in the design module's move check. macOS `tar` was never affected. Nothing to do.
- **The drift report names uncommitted work in the board worktree and in the linked worktrees, and an upgrade staged in the checkout that the trunk does not hold.** Two new lines under their own `[f]` header: `[f5]`, tracked changes in `.kanban-wt` (a board op killed mid-write, which the next op refuses as `kanban-sync-dirty`), and `[f6]`, a linked worktree's uncommitted work, with a `⚠` only for a path an arm would read (a question file, a register, `requirements/`, `progress/`) and none for a landed card's worktree, which `[f4]` names. `[o]` adds one `⚠` line when `.kit-upgrade/` or an upgrade checklist sits in your checkout and not on the trunk. All three report only; the verdict does not move. Nothing to do.
- **A board operation's sync now publishes the commit an earlier operation left unpushed, when it recorded that commit itself.** Every operation that commits in the board worktree (`move-issue.sh`, `finish-pr.sh`, `register-commit.sh`, `subtask.sh`, `archive.sh`) writes one line to `kit-pending` in that worktree's own git directory; the next operation's sync, finding commits past the trunk that are *all* named there, publishes them as they were made and goes on, where it used to refuse with `kanban-sync-unpushed`. A commit made by hand, one hand commit among recorded ones, a push the remote refuses and a rebase that conflicts still refuse, with the text unchanged and the commits kept; nothing is ever discarded. So a landing whose push failed, a `--set-pr` move and a `register-commit.sh` landing no longer strand the board until someone publishes by hand, and `finish-pr.sh`'s `landing-push-failed` text now says the next board command publishes the squash commit. No action required.
- **A landing that moves a card already carrying a frontmatter-id finding is no longer refused as introducing it.** The landing check compared `check-board.sh` `[d]`'s findings by the card's path, so moving a card whose id was already missing, malformed, empty or disagreeing with its file name (by a branch, or a slice by its own `subtask.sh move`), or one card of a duplicate pair, was refused `board-id-integrity` though the trunk already reported it. A finding is now compared by the file's name (a slice's with its parent's id before it, and by its path when two files share the name), and a duplicate by its id and the names of the files that carry it, so a partner swapped for a new file of the same id is still refused. The printed text is unchanged. Nothing to do.

## [0.15.0] — 2026-12-14

Linux: not tested — this release was cut without a run of the kit's self-test on Linux at its commit.

### Action required

- **If you launch unattended sessions with a copy of the unattended profile, add `"Bash(git ls-tree:*)"` to its `allow` list.** `process/contracts/board-mover.md` names `git ls-tree` as the board's pre-flight tree read, and unattended sessions compose it from that sentence; the profile did not allow it, so every such read was refused and many sessions ended on the refusal. `git ls-tree` only reads. The shipped `.claude/settings.unattended.json.example` now holds the rule; a copy you edited or launch with does not until you add it.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -qF -- '"Bash(git ls-tree:*)"' "$f" || { echo "$f lacks Bash(git ls-tree:*)"; exit 1; }; done )
- **If you keep a copy of the unattended profile, add `"Edit(scripts/run-it.probes)"` to its deny list.** The shipped profile now denies an edit of the probe list beside `scripts/run-it.sh`, so a session cannot widen the probes it runs; a copy made earlier lacks the rule, and a project that keeps keyed probes in that file would let its sessions edit them. Add the one line next to `"Edit(scripts/run-it.sh)"`. A project with no copy of the profile has nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -qF -- '"Edit(scripts/run-it.probes)"' "$f" || { echo "$f lacks Edit(scripts/run-it.probes)"; exit 1; }; done )


### Changed

- **The Stop hook's denial arm now blocks for a refused Edit, Write or Read of a file the profile denies.** Such a refusal is written without the field the arm keyed on, so the arm never saw one, in the session or in a leg; it now keys on the refusal's own decision record, which also catches a refusal by auto mode's classifier. Its reason adds that such a refusal covers the file: the session does not reach it with another tool, and a card that needs the file files that with `scripts/ask.sh` and parks. Nothing to do: an upgrade replaces the hook.
- **The self-test stops when one of its fixtures breaks, where some cases used to skip, and it removes its temporary directories when it stops.** A setup step that failed inside a command substitution left its cases reading "nothing to test". Nothing to do, unless you added a case of your own that makes a temporary directory: name it with `_scratch_register "$dir"` so a stopped run removes it.
- **`check-board.sh` reports a `CLAUDE.md` or `CLAUDE.local.md` that stops Claude Code reading `AGENTS.md`.** In arm `[g]`, once day one has started, a `⚠` line names each such file at the project root or in any directory above it that holds no `@AGENTS.md` line, and the line to add. It changes no verdict.
- **An answered question can keep its card parked, and a refused landing's hand-back is printed as `./scripts/move-issue.sh`.** `.claude/roles/orchestrator.md` § An answered question is ready work, act 4, leaves the card in `blocked/` where the answer (or the working default it takes) says it waits; the squash-conflict refusal no longer prints an absolute path the unattended profile denies.
- **A change to a PRD is its own ticket, and a ticket records the PRD version it is checked against.** `new-issue.sh <slug> --id <ID> --changes-prd PRD-NNN` mints a change ticket (`changes_prd:` in its card) and lists it in the PRD's new `pending_changes:` front-matter key, so a reader who opens the PRD sees that a change is filed; the ticket's landing adds one line to the PRD's new `## Changes` section. The creating scripts (`new-issue.sh`, `new-bug.sh`, `new-refactor.sh`, `subtask.sh new`) fill a new `prd_at:` card field with the PRD's version, the newest commit that changed its file other than its `pending_changes:` line (a mint prints a Note and writes no pin while the PRD is new or edited and not yet committed: commit it, then set `prd_at:`), QA reads the ACs at that commit (`git show <prd_at>:requirements/<PRD file>`), and `check-board.sh` arm [m] warns, never refuses, where the trail and the open tickets disagree. Nothing to do: a PRD with neither `pending_changes:` nor a `## Changes` line keeps working and draws no warning, nor does a card with no `prd_at:` that names such a PRD; a card with no `prd_at:` is warned about only once its PRD has a change filed or landed. `process/MANUAL.md` § A PRD stays current says how.
- **`check-board.sh`'s `[w]` names the other route when a Run it row names a `scripts/run-it.sh` that is not there.** Its Next now says to write the script, or, when your binding gate is no live run, to set the Run it row to `none`, which is what quiets it. Nothing to do.
- **`finish-pr.sh` prints the board mover as `./scripts/move-issue.sh` in every route it names it.** Five printed routes (a branch already landed on the trunk, in two places, the push-failed route, the LANDED banner, the failed-move route) gave an absolute path to the script that the unattended profile's allow rules do not match, so a seat that copied the route as printed was denied. Nothing to do; copy the printed route as before.
- **`setup.sh`'s not-a-git-repository message points at `process/SEED.md` step 1** instead of a README section that day one replaces. `process/SEED.md` now has you ask the human for the initializer's values before the stamp, names what to fill before the first landing, and says the root `LICENSE` files stay. Nothing to do.
- **Role-doc and skill wording, no new rule.** `qa.md` reads `### Known limitations` only after the verdict, grades the no-notes AC with a `gate-diff` row on the empty diff of the notes files and says how to close an issue that has no branch; `dev.md` says to try the project's own allowed spelling of an operation before filing a denied call as the blocker; the orchestrator's pause law says what a park is; `/start` says to `Read` the hat file before overwriting it with `Write`; `liveness-watchdog.md` shows one scheduler line for `stall.sh`; `kit-upgrade.md` says a `Verify:` line cannot prove an adopter's act of prose. Nothing to do.
- **`kit-init.sh --help` says which refusal prints no `Next:`.** Its exit-status line said every exit 1 names its `Next:`; a surplus positional argument is refused with `Unknown arg` and no `Next:`, and the line now says so. No behaviour changed.
- **The PRD trail in `check-board.sh`'s `[m]` says more, and follows a renamed or shallow-cloned PRD.** It warns, advisory and with no change to the verdict, an open ticket whose `prd_at:` names a commit that never changed its PRD's file, and a PRD's `pending_changes:` id that names no card in any column. A PRD renamed after a ticket was pinned keeps its version (the pin is no longer read as behind it), and `qa.md` step 1 says how to read a pin that precedes the rename. On a shallow clone a PRD whose newest commit is the cut has no version, and a pin older than the clone's history says the clone is shallow. `kit-init.sh` writes the `progress.md` shape `process/templates/progress.skeleton.md` declares where there is none. Nothing to do.
- **`finish-pr.sh --dry-run` says when the squash would conflict, and the missing-branch refusal says when the card has already landed.** The Plan now ends with a `Conflict check:` line: a branch that does not merge cleanly onto the trunk is named there with its conflicting paths (a dry run still exits 0 and changes nothing; on a git older than 2.38 the line says the check did not run). When the trunk holds the card's squash and the branch is gone, the refusal's first line says the card has already landed, where it used to say the branch was not found and to check it out; its `Next:` is unchanged. The Status quick reference in `progress.md` (and the template and `kit-init.sh` that write it) now gives `ls progress/*/`, the spelling the unattended profile allows. Nothing to do.
- **The two workflow runners refuse an issue that lacks what their briefs name, and `wave-runner.js` refuses a wave that shares one checkout.** Each runner refuses, before any agent starts and naming the issue, one with no `id`, no `title` or (unless it is a `docsPath` issue) no `branch`, and a bare string where an issue object belongs; they used to brief a leg with the word `undefined`. `wave-runner.js` refuses a wave with more than one issue in the main checkout (set `worktreeMode`, attended only, on every code issue but one; a `docsPath` issue cannot take `worktreeMode`, so a wave holds at most one `docsPath` issue, beside `worktreeMode` code issues; or run the issues serially with `tranche-runner.js`) and a `docsPath` issue that carries `worktreeMode` (it has no branch to review in a worktree). The runners' read line now starts at `AGENTS.md`, as the leaf workers' Read order does, and a park fix round's brief says it answers a park. Re-copy both runners to take this; a runner you edited needs a hand merge.
- **A few printed messages say a little more.** `finish-pr.sh`'s declared-hat warning says that a dispatched leg declares no hat, so the hat it names is the dispatching session's and a QA leg may carry on; the `qa-verdict-quote-missing` refusal says a pipe inside a quote is written `\|` (the ISSUE template says so too); the two main-checkout Notes say the clearing command is run from the main checkout; the trunk-guess warnings call `git remote set-head` the operator's act. No route changed.
- **`wave-runner.js` files an issue's legs under its own wave's phase, and the brainstorming companion honours `TMPDIR`.** An issue's `phase` is its wave's own title (`Wave1` or `Wave2`) or omitted: either way its legs are provisioned under the wave the issue sits in, and any other value (the other wave's title, a typo, `null`, `""`) is refused by name before any agent runs. A call that passed its wave's own title, or none, is unchanged. `start-server.sh` makes its session directory under `$TMPDIR` (else `/tmp`), and `stop-server.sh` deletes a `brainstorm.*` session directory there as it already did under `/tmp`. The design module no longer places the vendored `test_utils.js`, a test helper that imports `jasmine` and could not load. Nothing to do, unless a call passed an issue the other wave's `phase`, which it drops.
- **Three small additions, none required.** `finish-pr.sh` prints a `Warning:` line, and carries on, when the local branch it is about to land and its remote-tracking tip as last fetched are different commits (behind, ahead or diverged), the shape a QA in a separate clone meets after the Dev's force-push; it fetches nothing and refuses nothing new. The unattended Stop hook reads the full-width question mark `？` (U+FF1F) as a question mark, so a reply that ends on one is blocked once like one that ends on `?`; its documented limits are unchanged. `read-verdict.sh --check` prints what a plain run prints and then exits 3 when the landing gate would refuse the table (a script can tell REFUSE from ACCEPT by status); without the flag every exit status is as before.
- **Orchestrator, QA and catalogue wording, no new rule.** The orchestrator role doc says it dispatches Dev and QA legs that wear their hats and wears neither (`architect.md`'s Pattern A is the labelled exception, and its run report says it ran inline); `qa.md` says a failed cross-cut check is `FAIL_AC`, that an operator's sign-off is a `[decision: D-NN]` entry cited on the card, and that a branchless close cannot be checked for a same-agent reviewer by the mover; the orchestrate skill opens Step 3 with a table of the three vehicles (the Agent tool, `tranche-runner.js`, `wave-runner.js`) and says agent types are opt-in; the worker-memory-index step is gone from the session-start phrases; `MANUAL.md` § Session close says who rotates `progress.md`; `requirements/CORPUS.md` starts nearly empty with a default Precedence sentence you keep or change; the zip README names no address for the public repository; `MODULES.md`'s design row says a UI card waits on a person for the render when no runtime is present. Nothing to do.
- **Some refusal texts name a route they lacked.** The board worktree's `kanban-sync-unpushed` refusal and the lock-reap warning before it say that a push from a killed op may still be in flight: re-run once first. `check-board.sh`'s `[f2]`, that refusal and the push-retry failures say the same thing: publishing such commits is the operator's act, filed through `./scripts/ask.sh` (no more "by hand"). `register-commit.sh`'s stale-checkout refusal names `git show '<remote>/<trunk>:<path>'` as the route that keeps your edit; the set-aside line of the `trunk-ahead` and `trunk-diverged` refusals says what a second run needs; the unknown-role refusals name `process/ROLES` as the way to add a role; the pre-commit metadata guard names the way out for a merge commit (abort it and rebase). A nonzero exit can now be marked `# exit-class: predicate`, a status the caller asked for by a flag (`lib/refuse.sh`); `read-verdict.sh --check` uses it. Nothing to do.
- **A trunk with no executable `scripts/verify.sh` is refused as a missing runner, a slice's landing now runs the id and blocks checks, the upgrade checklist no longer pastes a long `Verify:` program, and an upgrade takes the module lock.** A move to `qa_complete/` (or a landing's pre-merge gate) over a trunk whose `scripts/verify.sh` is absent or not executable used to be refused as an empty or malformed GATES table; it now says the runner is missing, as a refusal of its own. A branch that changes only slice cards, and a slice's own move, run the frontmatter-id and `blocks:` checks a top-level card's landing runs. A checklist item whose `Verify:` command is longer than 100 characters names its length and the notes entry instead of the program (`--finish` runs the whole program from the staged notes, as before). `kit-upgrade.sh` takes the lock `module.sh enable` and `disable` take before it reads the module record (a project with no module recorded too), so it refuses (`module-busy`) while one of them runs, and the reverse; a lock a killed run left is cleared at once instead of waited out. Nothing to do.
- **The empty-table route restores your gate copy, the board finds a PRD by its file name, and the fix-round budget has one home.** When `finish-pr.sh` refuses because the trunk's `GATES` table is empty, its route now says to restore the gate checkout's committed `scripts/verify.sh` (`git checkout -- scripts/verify.sh`) after landing the table with `register-commit.sh`, so the re-run is not refused as LOCALLY MODIFIED. `check-board.sh` arm `[m]` finds a PRD by its file name (`<id>-<slug>.md`), as the creating scripts do, not by its `id:` line. The start skill says how to read a work branch with no `cd` (`git log <branch>`, `git diff <trunk>...<branch>`, `git show <branch>:<path>`); the unattended profile is unchanged. `process/doctrine/orchestration.md` § B item 5 now states the budget (one bounded fix round on a QA FAIL, then the issue parks) and leaves only who may authorize another round to fill in. Nothing to do.
- **The mutant gate's `mutant-wrong-red` refusal shows the line that is red, and a quoted `Expect:` matches.** For each mutant it shows the first line of the run's output that the unmutated run did not print and that names a failure (fail, error, panic, assert, expected, not ok or red), or says no new line does and gives the last one; it used to print line 1, which could be a passing line. An `Expect:` value loses one surrounding pair of double quotes before it is matched, so a line written as `dev/evidence/README.md` shows it (quoted) is killed where it used to be refused. Nothing to do; an `Expect:` you unquoted to get past the old match still matches.
- **An unattended orchestrator waits for the legs it dispatched before its last turn, and records each one while it runs.** The orchestrate skill's resume pointer now names each leg in flight, and its turn-ending rule says an unattended session waits for every leg before its last turn and names any leg it stops in the run report: a session that ended with a leg still running had that leg stopped mid-step, a landing cut where it stood, and the leg's later refusals reached no Stop hook. `scripts/hooks/stop-ask.sh`'s header now says what the hook cannot see: a leg's refusal after the session's last Stop, and a call the harness records as `user-rejected`. Nothing to do.
- **A QA verdict the seat transcribed and landed under another hat is refused, and a QA leg working in its own isolated copy can land its own verdict.** `finish-pr.sh` now refuses (`qa-verdict-seat-hat`, nothing changed) when the commit that wrote the card's `## QA Verdict` was made by a session's own thread (this one's or another's: the record cannot tell them apart) and the hat that session declared in `.kit/session-role` is not the role the landing signs as (QA by default); its `Next:` says to dispatch a QA leg that commits its own verdict, or, if this session is the reviewing one, to declare the QA hat and run it again; a verdict a separate QA session wrote is landed by that session. The hat read is the landing checkout's own `.kit/session-role` first, then the main checkout's, and a file ending in CRLF reads as before. A verdict a dispatched leg committed lands under the dispatching seat's hat as before, with the hat warning. With no hat file, or with the agent hooks off so no commit has a record, nothing is compared and the landing proceeds (`AGENT_CHECK: UNRUNNABLE` for the second); the hat file is still not checked for being the right one. `register-commit.sh`'s stale-copy refusal no longer fires again after you follow its route in a worktree cut before the card reached its column: `git fetch`, `git checkout <remote>/<trunk> -- <path>`, re-apply the edit, run it again, and its `Next:` now leads with that route. `subtask.sh move` is unchanged. Nothing to do.
- **`register-commit.sh` removes its own copy of a new path it just landed, instead of printing a route that staged it.** When your checkout's HEAD lacks a path (a card `new-bug.sh` just minted, in a checkout behind the trunk or on a branch) and the copy holds exactly what the landing pushed, the landing removes it and prints one `Cleared '<path>'` line for it; on the trunk branch it adds that `git pull --ff-only` brings it back once nothing else is dirty. It used to print `git checkout <remote>/<trunk> -- <path>`, which in such a checkout stages the copy, and a staged copy outlives the trunk moving the card; the one allowed command that unstages it, `git checkout --no-overlay HEAD -- <path>`, deletes the file too. A copy that differs from what landed, or is staged as another version, is left and named as the operator's act, and the main checkout's local-changes Note now also names, as the operator's act, a staged add of a path the landing did not write, which would keep that checkout from ever fast-forwarding. When the main checkout's fast-forward is refused for a differing untracked copy, its Note now prints the level step as `git pull --ff-only . <remote>/<trunk>`, which merges the ref the clearing checkout read and fetches nothing. A session on a branch that lands a new card no longer has the card in its checkout afterwards: it reads it with `git show <remote>/<trunk>:<path>`. Nothing to do.
- **A card whose acceptance needs a keyed live probe has a route to land: a probe list a person approves.** `process/doctrine/live-resources.md` § A.12 now says a keyed probe is a line of `scripts/run-it.probes`, a file only a person edits, that names the environment variable holding the key and never the key; your own `scripts/run-it.sh` reads it and runs the probes (the kit ships no runner and needs no new tool). The shipped unattended profile denies an edit of the file, as it does of `scripts/run-it.sh`, and `.claude/roles/dev.md` says a probe the list lacks becomes a question that prints the line to add and asks the operator one yes or no, where it used to name only a command nobody could answer. The one thing to carry into your own copy of the unattended profile is listed under Action required.

