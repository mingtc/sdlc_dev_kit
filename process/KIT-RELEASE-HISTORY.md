<!-- KIT-CLASS: KIT — the Action required entries of the releases older than the newest, written at each cut.
     `scripts/kit-upgrade.sh` reads it with the notes, to find every Action required entry between your version and
     the new kit's. It travels unedited. -->
# The process kit — release history

**Every Action required entry of the releases older than the newest one**, under its release's heading. The current
notes ([`KIT-RELEASE-NOTES.md`](KIT-RELEASE-NOTES.md)) hold § How to upgrade, § How versions work, § Unreleased and
the newest release. Upgrading by hand from an older tree: apply each entry here newer than your
[`KIT-VERSION`](KIT-VERSION), newest first. An entry that points at a Changed, Added or Fixed entry means that
release's own notes, which this file does not carry: `process/KIT-RELEASE-NOTES.md` inside that release's zip
(`project-kit-vX.Y.Z.zip`, from where you downloaded this one). Your project's git history also holds the notes of
every version it has had.

## [0.17.1] — 2026-12-27

### Action required

- **Only if your trunk is not called `main` and you launch sessions that nobody watches: add one deny rule.** The unattended profile's deny rules name `main`, so with a trunk called, say, `master` such a session could push straight to it (`git push origin feature/x:master`). Run `./scripts/agent-setup.sh --unattended <agent>` once: where no rule names your trunk it now prints no launch line, but one command that adds the rule to your own copy, `.claude/settings.unattended.json`; run it, commit the file, and launch with the line the script then prints. A launch line you wrote down earlier may still pass the shipped example: replace it. In a clone made with `git init` and `git remote add`, where git was never told the remote's default branch, the script reads the trunk from the line `kit-init.sh` wrote in `scripts/config.sh`; with neither, or where they name a branch that your last `git fetch --prune` no longer found, it prints the command that settles it. `check-board.sh` `[w]` warns only where that copy of yours exists, and in an unattended run: if you launch with the shipped example and have no copy, neither it nor, unless your `AGENTS.md` says `on` for unattended launches, the check below will tell you, so run the command. With a trunk called `main` there is no rule to add; if your remote is not called `origin`, `--unattended claude` says that the push allow rules of your copy need its name.
  Verify: ( p=.claude/settings.unattended.json; [ -f "$p" ] || { grep -iE '^\| *Unattended launches[^|]*\|[ *`]*on([^a-z]|$)' AGENTS.md >/dev/null 2>&1 || exit 0; p="$p.example"; }; . scripts/lib/hook-json.sh; . scripts/lib/agent-form.sh; r=0; t="$(kit_aform_trunk_open . "$p")" || r=$?; [ "$r" -ne 3 ] || { echo "your trunk is not known here: git fetch ${KWT_REMOTE:-origin} +<your-trunk>:refs/remotes/${KWT_REMOTE:-origin}/<your-trunk> && git remote set-head ${KWT_REMOTE:-origin} <your-trunk>"; exit 1; }; [ -z "$t" ] || { echo "no deny rule of $p names your trunk, $t: ./scripts/agent-setup.sh --unattended claude prints the command that adds one"; exit 1; } )
- **Move a gate command that holds a glob (`*`, `?` or `[`) into a script.** `verify.sh` let its shell expand the glob in a `GATES` record, and that shell reads `**` as `*`: `node --test src/**/*.test.js` ran the tests one directory down, passed over the others, and the gate was green. `verify.sh` now refuses such a record (`gate-command-shell-syntax`, exit 2), and `kit-init.sh --gate-command` does too. A gate that was right, such as `shellcheck scripts/*.sh`, is refused with the rest, so nothing lands until it is moved. For each gate the check below names, write the command into a script under `scripts/`, make it executable, and point the record at it: `"<name>|<class>|./scripts/<your-script>.sh"`. In the script, quote a pattern the tool expands itself (`node --test 'src/**/*.test.js'`); a pattern left to the shell needs `find` or `git ls-files` to reach every depth. The script of a `select` gate passes `"$@"` on to the tool, or `--scope` selects nothing. Then compare the count of tests with the one you expect: tests that were never run may be red. Land the script and `scripts/verify.sh` together, with the upgrade or before it.
  Verify: [ ! -f scripts/verify.sh ] || ( t="$(awk 'BEGIN { g = "^[[:space:]]*((declare|typeset|readonly)[[:space:]]+(-[[:alpha:]]+[[:space:]]+)*)?GATES[+]?=[(]" } $0 ~ g { f = 1 } f { print } f && ($0 ~ (g ".*[)][[:space:]]*(#.*)?$") || /^[[:space:]]*\)/) { f = 0 }' scripts/verify.sh)"; bash -n -c "$t" 2>/dev/null || { echo "verify.sh's GATES table could not be read; nothing to check" >&2; exit 0; }; eval "$t"; bad=0; for rec in "${GATES[@]}"; do c="${rec#*|}"; c="${c#*|}"; case "$c" in *[*?[]*) echo "a glob in the gate: $rec"; bad=1 ;; esac; done; exit $bad )
- **Only if you keep the `consumers/` folder: commit a file `consumers/.gitattributes` with the line `hooks/* text eol=lf`.** The kit's own `.gitattributes` no longer names that folder, and in a clone made with `core.autocrlf=true`, as Git for Windows makes it, `consumers/hooks/post-merge` would not start. A project that never unpacked the pack, or deletes the folder, has nothing to do.
  Verify: [ ! -f consumers/hooks/post-merge ] || case "$(git check-attr eol -- consumers/hooks/post-merge)" in *": eol: lf") ;; *) echo "consumers/hooks/post-merge has no eol=lf: commit consumers/.gitattributes with the line  hooks/* text eol=lf"; exit 1 ;; esac

## [0.17.0] — 2026-12-26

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

## [0.16.0] — 2026-12-24

### Action required

- **On Claude Code, turn the hooks on: a landing whose same-agent check cannot run is now refused.** `finish-pr.sh`, and `subtask.sh move <slice> qa_complete` for a slice with a branch of its own, refuse `agent-check-unrunnable` where 0.15.0 printed `AGENT_CHECK: UNRUNNABLE` and landed. In your own terminal at the project root: with no `.claude/settings.json` there, `cp .claude/settings.json.example .claude/settings.json`; with one there, do not copy over it, which would lose your settings: merge the example's `hooks` entries into it by hand (a project made with `kit-init.sh --enable-hooks` has them already). Then commit the file to the trunk and restart the session; the commits made after that carry an identity record. On another harness, or with the hooks left off on purpose, the git record answers instead: the new `scripts/githooks/post-commit` records each commit's session in `refs/kit-agent-git/`, from `KIT_SESSION_ID` and `KIT_AGENT_ID` where the harness exports them, else from the commit's process lineage. Export them from a session's start: a card's code committed without `KIT_SESSION_ID` and its verdict with it are compared by process, so one session that sets it partway is still one (a later release cannot tell there, and refuses `agent-check-unrunnable`), and so are two sessions that one editor or server process runs; there the verdict has to come from a session outside that process. The git record is written only where `core.hooksPath` is `scripts/githooks` (`./setup.sh --kit-only` sets it in a clone). By lineage it cannot place a commit made in a session younger than ten minutes, from a `python3 -c` child or through a per-call launcher: that reads as a check that cannot run, never as a second agent. Without `KIT_AGENT_ID` it names a session, not an agent. So where Dev and QA are two agents of one session: with the hooks off, the landing refuses `qa-verdict-same-agent`, which `--unchecked` never waives; turn the hooks on, or export `KIT_SESSION_ID` per session and `KIT_AGENT_ID` per agent, before the card starts, or have the review committed from a separate session. With the hooks on, where they missed a commit of that session, the check cannot run, and the refusal names the commits: have the review committed from a separate session or, if another agent did it, land with `--unchecked`. A card whose commits have no record lands with `./scripts/finish-pr.sh <ID> --unchecked "<reason>"`, a slice with `./scripts/subtask.sh move <ID> qa_complete --unchecked "<reason>"`; the reason goes into the squash body and the card's Activity line. GitHub refuses the records, so there they stay in the clone that made the commits: land from that clone, or each landing from another one needs `--unchecked`. The Verify line checks the git half only, since whether the Claude Code hooks are on is your decision.
  Verify: ( h="$(git config core.hooksPath)"; [ -x scripts/githooks/post-commit ] && case "$h" in scripts/githooks|*/scripts/githooks) [ -x "$h/post-commit" ] ;; *) false ;; esac ) || { echo "the git half of the Dev -> QA boundary is not on here (this line checks that half only; the Claude Code half is the hooks in .claude/settings.json, which it does not read): scripts/githooks/post-commit is missing or not executable, or core.hooksPath is neither scripts/githooks nor a full path to that folder (run ./setup.sh --kit-only)"; exit 1; }
- **Move any gate command in `scripts/verify.sh`'s `GATES` table that holds a `|` into a script.** `verify.sh` runs a gate's words and never interprets them, so `echo ok | false` echoed its words and passed; a `|` is now refused as shell syntax (`gate-command-shell-syntax`), as `&&` and `;` were. `kit-init.sh --gate-command` already refused it.
  Verify: [ ! -f scripts/verify.sh ] || ! grep -qE '^[[:space:]]*(declare -a )?GATES=[(]' scripts/verify.sh || ! bash scripts/verify.sh --list | sed '/^guard floor:/,$d' | grep -F '|'
- **Commit where the landing reads it every record an in-flight card's QA Verdict cites.** The landing read every `path:line` at the branch tip. It now reads one into code (a path your trunk's `scripts/config.sh` `CODE_GLOBS` names) at the tip, and one into any other path (evidence, a doc, a note) at the trunk first, then at the tip if it does not hold at the trunk (path, line, or the quote a `test` or `file:line` row owes) and the card's own branch changed that file; in a row of another kind, a quote found at neither is a note. So evidence QA committed to the trunk after Dev's push lands now, and a doc line that rides the code commit still counts, but a row citing a record neither holds, such as one never committed, or committed to the trunk and not pushed, is refused (`qa-verdict-pointer-unresolved`). For each card or slice the Verify line names, commit the record to the trunk with `./scripts/register-commit.sh`, or push the trunk, before the new kit lands the card; the refusal's `Next:` names the route too. With `CODE_GLOBS` undeclared or declared empty every pointer is still read at the tip: declare it to get the trunk read, or cite a record that is on the trunk as an `artifact` row's `<path> <full blob sha>`. The pre-commit hook's check of a hand move into `qa_complete/` reads a record at the remote's trunk, not your `HEAD`. After the squash, `finish-pr.sh` re-reads the table at the landed commit and prints a Note, never a refusal, when it would be refused there. `./scripts/read-verdict.sh --branch <id>` reads a card as the landing does.
  Verify: ( [ -x scripts/read-verdict.sh ] && [ -n "$(git remote)" ] || exit 0; r="${KWT_REMOTE:-origin}"; t="$(mktemp -d)" || exit 1; trap 'rm -rf "$t"' EXIT; bad=""; for c in progress/dev_complete/*.md progress/subtasks/*/dev_complete/*.md; do [ -f "$c" ] || continue; id="$(sed -n 's/^id:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; b="$(sed -n 's/^branch:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; for ref in "refs/heads/$b" "refs/remotes/$r/$b"; do git rev-parse -q --verify "$ref^{commit}" > /dev/null || continue; case "$(KIT_PROGRESS_DIR="$t" ./scripts/read-verdict.sh --branch="$ref" "$id" 2>&1)" in *qa-verdict-pointer-unresolved*) bad="$bad $id" ;; *"no remote-tracking trunk ref"*) echo "the trunk of the remote '$r' is not known here: export KWT_REMOTE=<your remote> if it has another name, else git fetch $r && git remote set-head $r <trunk>; then run this again"; exit 1 ;; esac; break; done; done; [ -z "$bad" ] || { echo "a QA Verdict pointer does not resolve where the landing now reads it, in:$bad (./scripts/read-verdict.sh --branch <id>; commit the record to the trunk and push it)"; exit 1; } )
- **Replace any template text left in the title or acceptance criteria of a card in flight.** `move-issue.sh <id> dev_complete`, `subtask.sh move <slice> dev_complete` and `finish-pr.sh` now refuse (`card-template-placeholder`) a card whose `title:` line or `- [ ]` acceptance bullet is, word for word, a line of your `.claude/templates/ISSUE`, `BUG`, `REFACTOR` or `SUBTASK` that holds a placeholder such as `<statement>`. A line of yours whose `<` is prose (`latency < 200ms`) does not count, and a card already in `progress/qa_complete/` is not read again. The Verify line names each card and slice still to be written, and `kit-upgrade.sh` lists them too. In each, write the card's own title and criteria over the placeholders and delete the criteria it does not use (neither needs a decision citation), land the card with `./scripts/register-commit.sh`, then run the move again.
  Verify: ( [ -f .claude/templates/ISSUE.template.md ] || exit 0; ph="$(mktemp)" || exit 1; for t in ISSUE BUG REFACTOR SUBTASK; do cat ".claude/templates/$t.template.md" 2>/dev/null; done | tr -d '\r' | LC_ALL=C awk '/^title:/ && /<[^<>[:space:][:digit:]=!-][^<>]*>/ { print } /^- \[ \] / && /<[^<>[:space:][:digit:]=!-][^<>]*>/ { print }' | sed 's/[[:space:]]*$//' > "$ph"; bad=""; for c in progress/in_progress/*.md progress/dev_complete/*.md progress/blocked/*.md progress/subtasks/*/in_progress/*.md progress/subtasks/*/blocked/*.md; do [ -f "$c" ] || continue; [ -z "$(tr -d '\r' < "$c" | sed 's/[[:space:]]*$//' | grep -xFf "$ph")" ] || bad="$bad $c"; done; rm -f "$ph"; [ -z "$bad" ] || { echo "cards still carrying a template's own text:$bad"; exit 1; } )
- **If you declare `MUTANT_CMD`, give each in-flight slice with its own branch a mutant or waiver per `PASS`.** `subtask.sh move <id> qa_complete` on such a slice now runs the gate in full, and refuses `mutant-unusable` a `PASS` (or `PASS_AC_CORRECTED`) row that has neither a mutant file under `dev/evidence/<slice id>/mutants/` (`AC: <AC id>` in its header) nor a line `<AC id>: <a reason of at least two words>` in that directory's `waivers.txt`. QA lands either one (`./scripts/register-commit.sh --role QA`; the format is in `dev/evidence/README.md`); a waiver is for an AC no code of the slice can break. The Verify line names the slices in `progress/subtasks/*/dev_complete/` that have such a row. It reads your working tree, so pull the trunk first, and it may name a slice whose branch changes no `CODE_GLOBS` path, which would move anyway. A project that declares no `MUTANT_CMD` in `scripts/config.sh` has nothing to do.
  Verify: ( [ -f scripts/config.sh ] || exit 0; grep -q "^MUTANT_CMD='[^']" scripts/config.sh || exit 0; bad=""; for c in progress/subtasks/*/dev_complete/*.md; do [ -f "$c" ] || continue; id="$(sed -n 's/^id:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; b="$(sed -n 's/^branch:[[:space:]]*//p' "$c" | sed -n '1p' | tr -d '\r')"; [ -n "$id" ] && [ -n "$b" ] || continue; git rev-parse --verify -q "refs/heads/$b" > /dev/null || git rev-parse --verify -q "refs/remotes/${KWT_REMOTE:-origin}/$b" > /dev/null || continue; d="dev/evidence/$id/mutants"; for ac in $(awk -F'|' '/^## / { q = /^## QA Verdict[[:space:]]*$/ } q && NF > 3 { a = $2; v = $3; gsub(/[ `*\r]/, "", a); gsub(/[ `*\r]/, "", v); if (a != "" && a != "shadow-check" && a != "ACid" && (v == "PASS" || v == "PASS_AC_CORRECTED")) print a }' "$c"); do grep -qx "AC: *$ac *" "$d"/*.patch 2> /dev/null && continue; [ "$(sed -n "s/^$ac:[[:space:]]*//p" "$d/waivers.txt" 2> /dev/null | sed -n '1p' | wc -w | tr -d ' ')" -ge 2 ] && continue; bad="$bad $id:$ac"; done; done; [ -z "$bad" ] || { echo "slices with a PASS row and no mutant or waiver:$bad"; exit 1; } )
- **If `PROJECT.md`'s question channel names one file, or no single directory, make it one directory.** There are two cases. (1) The line names one file, or a file in the directory holds several questions: no answer in it can be tied to one question, so `check-board.sh`'s `[t]` skips it and a `ruling` row citing it is refused. Run `./scripts/ask.sh --split <file>`. It writes one file per question into the declared directory (else `<file without .md>/`), leaves the old file as it is, and prints each answer beside the question it follows, which is not always the one it answers. Append each answer to the file it answers and land it with `./scripts/register-commit.sh`, cite the new file in `requirements/DECISIONS.md` wherever an entry cited the old one, `git rm` the old file, and name the directory on the line (`process/contracts/ask.md` § 5a). (2) The line offers two directories, one with a space in its name (`dev/my questions/`), or a pattern such as `dev/questions/*.md`: `ask.sh` now refuses it (`ask-channel-unusable`), where it used to pick one or write into a folder of that odd name. The owner of `PROJECT.md` writes one directory first and any remark after it: `` - **Their channel:** `dev/questions/` ``. A space in the first folder's name is not refused in this release: `my notes/questions/` is read as `notes/questions/`, so rename that folder. A later release refuses it. A line that names no path (`DECLARED NONE`, a chat room, a bare word) has nothing to split, but `ask.sh` refuses there: if any session files questions, declare a directory. The Verify line passes such a line, a pattern and, with this release's scripts, a space in the first folder's name.
  Verify: ( [ -f PROJECT.md ] && [ -r scripts/lib/pm-field.sh ] || exit 0; . scripts/lib/pm-field.sh; v="$(kit_pm_field '\\*\\*Their channel:\\*\\*' PROJECT.md)"; ! kit_pm_blank "$v" || exit 0; t="$(kit_pm_channel_token "$v")"; d="$(kit_pm_channel_dir . "$t")"; rc=$?; if [ "$rc" -eq 2 ]; then [ ! -f "$t" ] || { echo "the question channel $t is one file: ./scripts/ask.sh --split $t, then declare a directory, with a trailing /, in PROJECT.md"; exit 1; }; case "$t" in [Nn]/[Aa]|*[!A-Za-z0-9._/-]*) ;; */*|*.md) case "$t" in *.md) ;; *) [ -d "${t%%/*}" ] || exit 0 ;; esac; echo "the question channel $t is read as one file, since no directory of that name is here: declare it with a trailing / in PROJECT.md, or make the directory"; exit 1 ;; esac; fi; if [ "$rc" -eq 1 ] && printf '%s\n' "$t" | tr ' ' '\n' | grep -v '://' | grep '[A-Za-z0-9_]/[^A-Za-z0-9]*$' >/dev/null; then echo "ask.sh reads no one directory from the question channel line ($t): its owner writes one, ending in /, in PROJECT.md"; exit 1; fi; [ "$rc" -eq 0 ] || exit 0; for f in "$d"/*.md; do [ -f "$f" ] || continue; [ "$(grep -c '^# Question from' "$f")" -le 1 ] || { echo "$f holds several questions: ./scripts/ask.sh --split $f"; exit 1; }; done )
- **Move the model ladder's rows from `.claude/roles/orchestrator.md` to `process/MODELS.md`.** `kit-upgrade.sh` does it where it can: it writes your rows into `process/MODELS.md`, a file your project owns, with their cells unchanged, and replaces the role doc where filling the ladder was your only edit there. Otherwise the role doc is a merge item: delete the ladder rows and their table from it, then merge the rest. Until the rows have moved, `set-models.sh` refuses (`ladder-unmoved`; `ladder-home-missing` with no `process/MODELS.md`, or one with no ladder row) and `check-board.sh` `[s]` says where they stand. If you wrote a ceiling and its sign-off into `process/doctrine/model-provisioning.md` § B.2, that sheet is a merge item: write both below the table in `process/MODELS.md` before you take the new copy, which has no blank for them. Later upgrades of the role doc are then clean replaces. If your own `AGENTS.md` names `model-provisioning.md` § B.2 or `orchestrator.md` as the ladder's home, point it at `process/MODELS.md`: no upgrade writes that file.
  Verify: { test -f process/MODELS.md && grep -q '^| \*\*' process/MODELS.md && ! grep -q '^| \*\*' .claude/roles/orchestrator.md; } || { echo "the ladder's rows are not in process/MODELS.md, or are still in .claude/roles/orchestrator.md: move them"; exit 1; }
- **`consumers/` and `scripts/release.sh` ship as the `consumers` and `release` packs: unpack one only to use it.** Their files leave the default unpack, and `consumers/README.md` and `scripts/release.sh` no longer declare `KIT-DISPOSITION: DELETE-IF-UNUSED`, so `check-board.sh` `[g]` no longer asks a new project to remove them or record keeping them: a pack is read by nothing until it is unpacked, and unpacking it is the decision to use it. The upgrade gives one item per pack for the copies you hold, whose command removes those still as shipped: run it if nothing vendors your project or you cut no releases with the script, or keep them; `./scripts/pack.sh unpack consumers` or `unpack release` brings them back, and a copy you edited (a `scripts/release.sh` whose config block you filled) stays as it is. A kept-on-purpose line in `process/LOCAL-PROCEDURES.md` for a file that is gone names nothing: delete it. If you remove them, merge the new copies of your edited documents first (`process/doctrine/distribution.md`, `process/contracts/release-ritual.md`): the check below fails while a link in your `AGENTS.md`, `.claude/` or `process/` points into a `consumers/` or at a `scripts/release.sh` that is not on disk. A kit that no longer ships the `consumers` pack has none to unpack: the `consumers/` you hold is your own, and its files are listed one by one.
  Verify: { [ -d consumers ] || { h="$(git grep -nE '\]\((\.\./)*consumers/' -- AGENTS.md .claude process ':!process/KIT-RELEASE-*')"; [ -z "$h" ] || { printf '%s\n' "$h"; echo "these links point into consumers/, which is not on disk: merge the new copy of each document, or take the links out"; exit 1; }; }; } && { [ -f scripts/release.sh ] || { h="$(git grep -nE '\]\((\.\./)*scripts/release\.sh[)#]' -- AGENTS.md .claude process ':!process/KIT-RELEASE-*')"; [ -z "$h" ] || { printf '%s\n' "$h"; echo "these links point at scripts/release.sh, which is not on disk: merge the new copy of each document, or ./scripts/pack.sh unpack release"; exit 1; }; }; }
- **If you keep a copy of the unattended profile, add a `git mv` deny beside each `Edit` deny in it.** The profile allows `git mv:*`, so `git mv -f <an editable file> <a path the profile denies an Edit of>` overwrote that path past the editor deny. The shipped profile now denies the move onto each of those paths: `"Bash(git mv *.env)"`, `"Bash(git mv *.env.local)"`, `"Bash(git mv *.env.*.local)"`, `"Bash(git mv *scripts/githooks/*)"`, `"Bash(git mv *.claude/settings.json*)"`, `"Bash(git mv *scripts/lib/hat-file.sh*)"`, `"Bash(git mv *scripts/lib/qa-gate.sh*)"`, `"Bash(git mv *scripts/hooks/*)"`, `"Bash(git mv *scripts/config.sh*)"`, `"Bash(git mv *scripts/run-it.sh*)"`, `"Bash(git mv *scripts/run-it.probes*)"`. Add the ones for the paths your copy denies an `Edit` of, spelled as here, to its `deny` list (the Verify line below asks for those and no others); `git checkout <ref> -- <path>` still restores a committed version, and QA's review of the diff is what stands for that. A project with no copy of the profile has nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; d="$(sed -n '/"deny"/,/]/p' "$f")"; e="$(printf '%s\n' "$d" | grep -o '"Edit([^"]*)"' | sed 's/^"Edit(//; s/)"$//; s|^\./||; s|^\*\*/||; s|\*\*$||')"; for p in .env .env.local '.env.*.local' 'scripts/githooks/*' '.claude/settings.json*' 'scripts/lib/hat-file.sh*' 'scripts/lib/qa-gate.sh*' 'scripts/hooks/*' 'scripts/config.sh*' 'scripts/run-it.sh*' 'scripts/run-it.probes*'; do ! printf '%s\n' "$e" | grep -qxF -- "${p%\*}" || printf '%s\n' "$d" | grep -qF -- "\"Bash(git mv *$p)\"" || { echo "$f denies an Edit of ${p%\*} and lacks \"Bash(git mv *$p)\""; exit 1; }; done; done )
- **If you keep a copy of the unattended profile, narrow its push rule and deny its guard files at any depth.** Make three changes in your copy. (1) Replace the allow rule `Bash(git push:*)`, which let through every push no deny rule names (`--del`, `-uf`, `HEAD:refs/heads/main`), by `"Bash(git push -u origin <kind>/*)"` and `"Bash(git push origin <kind>/*)"` for each branch kind the Dev role doc names (`feature`, `fix`, `refactor`); keep the force, delete, mirror and trunk-move denies. (2) Beside each `Edit` deny of `scripts/githooks/**`, `scripts/hooks/**`, `scripts/config.sh`, `scripts/lib/hat-file.sh`, `scripts/run-it.sh` and `scripts/run-it.probes` add a second, `Edit(**/scripts/...)`, which matches at any depth, a linked worktree's copy included. Keep the first, since earlier releases' Verify lines name it; one you removed on purpose needs no second. (3) Add `"Edit(scripts/lib/qa-gate.sh)"`, `"Edit(**/scripts/lib/qa-gate.sh)"` and `"Bash(git mv *scripts/lib/qa-gate.sh*)"` to the denies. A project with no copy of the profile has nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; ! grep -qF -- '"Bash(git push:*)"' "$f" || { echo "$f still allows every push (Bash(git push:*))"; exit 1; }; d="$(sed -n '/"deny"/,/]/p' "$f")"; for p in 'githooks/**' 'hooks/**' config.sh lib/hat-file.sh run-it.sh run-it.probes; do ! printf '%s\n' "$d" | grep -qF -- "\"Edit(scripts/$p)\"" || printf '%s\n' "$d" | grep -qF -- "\"Edit(**/scripts/$p)\"" || { echo "$f lacks \"Edit(**/scripts/$p)\" beside its bare deny"; exit 1; }; done; for m in 'Edit(scripts/lib/qa-gate.sh)' 'Edit(**/scripts/lib/qa-gate.sh)' 'Bash(git mv *scripts/lib/qa-gate.sh*)'; do printf '%s\n' "$d" | grep -qF -- "\"$m\"" || { echo "$f does not deny \"$m\""; exit 1; }; done; done )
- **If you keep a copy of the unattended profile, allow `/start`'s two git identity reads in it.** `/start` now checks that `git config user.name` and `git config user.email` print values; the shipped profile allows exactly those two commands (not `git config:*`, which writes), and a copy without them refuses both under `dontAsk`.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; for k in name email; do grep -qF -- "\"Bash(git config user.$k)\"" "$f" || { echo "$f lacks the git config user.$k allow rule"; exit 1; }; done; done )
- **Untrack `.progress-records/` if your project commits it.** The kit's scripts append a record there as they run, so while git tracks the folder every run changes the working tree, and an ignore rule does not reach a tracked file. Where `git ls-files -- .progress-records` prints anything, run `git rm -r -q -f --cached -- .progress-records` at the repository root and commit that. The files stay on disk, and the folder ignores itself from the next record on.
  Verify: [ -z "$(git ls-files -- .progress-records)" ] || { echo ".progress-records/ is tracked: at the repository root, git rm -r -q -f --cached -- .progress-records, then commit"; exit 1; }

## [0.15.0] — 2026-12-14

### Action required

- **If you launch unattended sessions with a copy of the unattended profile, add `"Bash(git ls-tree:*)"` to its `allow` list.** `process/contracts/board-mover.md` names `git ls-tree` as the board's pre-flight tree read, and unattended sessions compose it from that sentence; the profile did not allow it, so every such read was refused and many sessions ended on the refusal. `git ls-tree` only reads. The shipped `.claude/settings.unattended.json.example` now holds the rule; a copy you edited or launch with does not until you add it.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -qF -- '"Bash(git ls-tree:*)"' "$f" || { echo "$f lacks Bash(git ls-tree:*)"; exit 1; }; done )
- **If you keep a copy of the unattended profile, add `"Edit(scripts/run-it.probes)"` to its deny list.** The shipped profile now denies an edit of the probe list beside `scripts/run-it.sh`, so a session cannot widen the probes it runs; a copy made earlier lacks the rule, and a project that keeps keyed probes in that file would let its sessions edit them. Add the one line next to `"Edit(scripts/run-it.sh)"`. A project with no copy of the profile has nothing to do.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; grep -qF -- '"Edit(scripts/run-it.probes)"' "$f" || { echo "$f lacks Edit(scripts/run-it.probes)"; exit 1; }; done )

## [0.14.6] — 2026-12-11

### Action required

- **If your project runs unattended and its binding gate is a live run of the service: write `scripts/run-it.sh`. Whatever your gate, carry the new rules into any copy of the unattended profile you keep.** Starting a service with its settings takes `env`, a `VAR=` prefix, `go run`, a background start, `sleep` or `kill`, and no exact allow rule can permit those without permitting every command, so an unattended Dev was refused every spelling of the run and parked its card. The run now has one spelling the profile allows, `./scripts/run-it.sh`: a script you write that starts the service with its settings, probes it, stops it and exits non-zero on a failed probe (`PROJECT.md` § The binding gate). Make it executable, and name it in your `PROJECT.md`'s Run it row. In a copy of `.claude/settings.unattended.json.example` that you edited or launch with, add `"Bash(./scripts/run-it.sh)"` to `allow` and `"Edit(scripts/run-it.sh)"` to `deny`. The deny keeps an unattended session or leg from rewriting its own proof where it works, since a path rule resolves against its own directory; a copy edited from outside it matches no rule, and QA's review of the diff is what stands there. A card that must change the script parks with a question. To let a Dev edit `.env.example`, also replace the two `.env.*` deny rules with the `.env.local` and `.env.*.local` pairs the shipped file holds. `./scripts/check-board.sh`'s new `[w]` arm reads the row against your copy.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; for e in '"Bash(./scripts/run-it.sh)"' '"Edit(scripts/run-it.sh)"'; do grep -qF -- "$e" "$f" || { echo "$f lacks $e"; exit 1; }; done; done; [ ! -e scripts/run-it.sh ] || [ -x scripts/run-it.sh ] || { echo "scripts/run-it.sh is not executable"; exit 1; } )

## [0.14.4] — 2026-12-09

### Action required

- **The unattended profile now allows the `Workflow` tool, and `/orchestrate`'s unattended route names only spellings it allows: merge `"Workflow"` into the `allow` list of a copy of `.claude/settings.unattended.json.example` that you edited or launch with, and set the run id at launch.** Under the shipped profile the orchestrate skill's two phases called a tool with no rule, so `dontAsk` refused it, and the skill told the session to list the board with an `ls $(…)` substitution and to prefix commands with `KIT_PROGRESS_RUN=<id>`, both refused because a rule matches neither a substitution nor a leading assignment. The profile now holds the bare rule `"Workflow"`; the board is listed with `ls progress/*/`; a refused `Workflow` call (a copy without the rule) dispatches the same legs with the Agent tool; and each leg's brief says one command per call, no `cd <dir>;` and no `git -C <dir>`. **The run id is no longer chosen inside the session:** whoever launches an unattended `/orchestrate` sets `KIT_PROGRESS_RUN` in the launch environment, or in the `env` block of `.claude/settings.local.json` (check it is ignored first, and clear it when the run ends); the session reads it back from the day file, and a launch that sets none leaves the records ungrouped and the run report says so. A project that launches the shipped file in place receives the rule with the upgrade. **A kit that no longer ships the two batch runners calls no `Workflow` tool: on one, add the rule only if you run workflows of your own.**

## [0.14.1] — 2026-12-03

### Action required

- **The unattended profile now allows the commands the start skill gives and `Edit(.kit/session-role)` for the hat file, narrows its `Edit` allow to the project directory, and denies the git forms that skip the gates: merge the new `allow` and `deny` entries into a copy of `.claude/settings.unattended.json.example` that you edited or launch with.** Under the shipped profile an unattended session's first calls were refused with no message: the skill's version probes, the read of `KIT_UNATTENDED` (the skill named no command for it) and a `Write` of `.kit/session-role` (a bare `Edit` rule did not cover it; the skill named no tool). The skill now names `printenv KIT_UNATTENDED`, says to declare the hat with `Edit` or `Write`, and has the principal read with the Read tool, and the profile allows each command as written, with no prefix rule: `Edit(.kit/session-role)`, `Bash(git --version)`, `Bash(claude --version)`, `Bash(python3 --version)`, `Bash(node --version)`, `Bash(bash --version)`, `Bash(printenv KIT_UNATTENDED)` and `Bash(mkdir -p .kit)`. A project that launches the shipped file in place receives them with the upgrade; the check below fails on a copy that lacks one. The file's `_NOT_ALLOWED_UNATTENDED` now also names `archive.sh`, `archive-progress.sh`, `drift-ack.sh`, `kit-manifest.sh` and `kit-upgrade.sh`, which the board report names and the profile already denied, and the module offer in the start skill is now stated as attended only. The allow `Edit` is now `Edit(./**)`: a bare `Edit` reached any path the session could write, outside the project included. The deny list now holds a commit that skips the hooks (`--no-verify`, `-n`), a push that deletes (`:ref`, `--delete`, `-d`), forces (`+ref`), mirrors or moves `main` (`HEAD:main`; write your trunk's name in the two `main` rules if it differs), a rebase that runs a command (`--exec`, `-x`), and an edit of `scripts/hooks/**`, `scripts/config.sh` and `scripts/lib/hat-file.sh`. It is a list of spellings, not a boundary: another spelling of the same act matches no rule, and the file's `_WHAT_THE_DENY_RULES_STOP_AND_WHAT_THEY_CANNOT` key says what, if anything, stops those: nothing the kit ships refuses a push by an unnamed spelling; the landing refuses a changed landing tool (the files `finish-pr.sh` lists) and not a changed `scripts/hooks/`, `scripts/githooks/` or `scripts/config.sh`, which QA's review of the diff has to catch; and path rules are relative to the session's directory, so a linked worktree's copy matches none of them. A commit message holding ` -n` or `--no-verify` is denied too (reword it, or commit with `-F <file>`), and so is a session's own edit of `scripts/config.sh`: work in your own copy and delete the rule.
  Verify: ( for f in .claude/settings.unattended.json.example .claude/settings.unattended.json; do [ -f "$f" ] || continue; for e in 'Edit(./**)' 'Edit(.kit/session-role)' 'Bash(git --version)' 'Bash(claude --version)' 'Bash(python3 --version)' 'Bash(node --version)' 'Bash(bash --version)' 'Bash(printenv KIT_UNATTENDED)' 'Bash(mkdir -p .kit)' 'Bash(git commit *--no-verify*)' 'Bash(git commit -n*)' 'Bash(git commit * -n*)' 'Bash(git push * :**)' 'Bash(git push :**)' 'Bash(git push *--delete*)' 'Bash(git push * -d*)' 'Bash(git push * +*)' 'Bash(git push *--mirror*)' 'Bash(git push -f*)' 'Bash(git rebase *--exec*)' 'Bash(git rebase -x*)' 'Bash(git rebase * -x*)' 'Edit(scripts/lib/hat-file.sh)' 'Edit(scripts/hooks/**)'; do grep -qF -- "\"$e\"" "$f" || { echo "$f lacks $e"; exit 1; }; done; ! grep -qE '^[[:space:]]*"Edit",?[[:space:]]*$' "$f" || { echo "$f still allows a bare Edit"; exit 1; }; done )
- **The kit no longer ships outbound notification, and the stall watchdog is `scripts/stall.sh`: if a schedule of yours runs `scripts/notify/stall.sh`, point it at `scripts/stall.sh` and drop `--notify` and `--session`.** Gone from the kit: `scripts/notify.sh`, `scripts/notify-hook.sh`, `scripts/notify/telegram.sh`, `process/contracts/notification.md`, the `NOTIFY_*` and `TELEGRAM_*` names in `.env.example`, the `Notification` hook in `.claude/settings.json.example`, the `Bash(./scripts/notify.sh:*)` allow rule in `.claude/settings.unattended.json.example`, and the manual's and the orchestrator's notification sections. The upgrade does not delete a file your project has: delete `scripts/notify.sh`, `scripts/notify-hook.sh` and `scripts/notify/` when you no longer use them, and remove a `Notification` hook from your `.claude/settings.json`. The watchdog's report and its exit codes (0 moving, 3 stalled, 1 unknown, 2 usage) are unchanged; it sends nothing now, so the schedule that runs it is what carries exit 3 to a person. The unattended profile now allows `Bash(./scripts/stall.sh:*)`; add it to a copy of the profile you edited if an unattended session should run the watchdog. A project that never wired the watchdog or a notification has nothing to do.
  Verify: ( [ -x scripts/stall.sh ] || { echo "scripts/stall.sh is missing or not executable"; exit 1; }; ./scripts/stall.sh --help | grep -F -e '--quiet-minutes' >/dev/null || { echo "scripts/stall.sh --help does not name --quiet-minutes"; exit 1; } )

## [0.14.0] — 2026-11-29

### Action required

- **The design module now ships as a pack, and `module.sh` reads it where it lies.** The default unpack holds the module as one pack file and no `modules/design/` directory: `./scripts/module.sh list` shows it, `enable` places the same files as before, and `disable` leaves the tree as it was before `enable`, with no copy of the module's source left in your project. A project that holds `modules/design/` (committed from an earlier kit, or written by `./scripts/pack.sh unpack design`) reads that copy in place of the pack, and `list` says so; the check below fails while it does. To read the pack instead, once `./scripts/pack.sh verify design` passes, run `d=$(mktemp -d) && sh scripts/lib/kitpack.sh unpack packs/design.kitpack "$d" >/dev/null && diff -r "$d/modules/design" modules/design; rm -rf "$d"`: if it prints nothing, `git rm -r modules/design`; if it prints edits of yours, keep them elsewhere first, then remove the directory (`./scripts/pack.sh remove design` takes back only what `unpack` wrote and you have not committed). The module's own self-test cases are in the pack, and a run of the self-test says how many.
  Verify: ./scripts/pack.sh verify design >/dev/null && ./scripts/module.sh list | grep '^  design ' | grep -v 'a loose copy' > /dev/null

- **`./scripts/test/run.sh` now runs the install smoke; the rest of the self-test ships as the `selftest` pack, and a gate that needs the full result unpacks it first.** The zip no longer carries the case files the smoke does not run, or `scripts/test/CASE-LIST`: they are `packs/selftest.kitpack`. A run says on the line after its case list, and after its summary, how many cases are in the pack. `./scripts/pack.sh unpack selftest` writes them (nothing is committed, and `./scripts/pack.sh remove selftest` takes back what it wrote), and the next run is the whole list. **After this upgrade, to run the whole self-test: `./scripts/pack.sh unpack selftest && ./scripts/test/run.sh`.** The check below fails while the pack is partly unpacked (you slimmed the tree and kept a case file you edited, say): the same unpack makes it whole and keeps your file. A run that left cases in the pack is the smoke's result and not the whole list's: add the unpack to a CI job, a release gate or an upgrade step that gates on the full tally. Cases you added to the `CASES` array in `scripts/test/run.sh` stay in it. A case of yours that calls a helper defined only in a packed case file ends the run before an unpack, so unpack first. An add-on whose case list names a case the pack holds is refused with the pack named: rename the add-on's case.
  Verify: [ -f packs/selftest.kitpack ] && ./scripts/pack.sh verify selftest >/dev/null

- **Commit what the upgrade did to your stamped files, and hand-merge any it named as not provable, before you run `kit-upgrade.sh --finish`.** `kit-init.sh` no longer edits kit files. For each of the files it used to stamp (your role documents and card templates, and `scripts/config.sh`), this upgrade put back the copy the kit ships, but only where it could show, from the hash in your own `process/KIT-MANIFEST`, that your file differed from the old shipped copy by nothing except `kit-init`'s stamps. Role documents and templates now say `<PREFIX>-NNN` and `<trunk>` where they used to say your prefix and trunk (the prefix is `ISSUE_PREFIX` in `scripts/config.sh`). `scripts/config.sh` is now your own short file of values: every value you had is kept as written, and the code that used to share the file is `scripts/lib/config-lib.sh`, which upgrades replace. A file it could not show this for is left exactly as you had it and is a merge item with the reason: open its new copy, re-apply only your own edits to it, and leave `<PREFIX>` and `<trunk>` as written. `PROJECT.md` and `scripts/verify.sh` are yours, as before. If you set a role set with `--roles`, it is now in `process/ROLES` (a `-Tag` line for each role you removed) and the scripts that carried it are the kit's.
  Verify: [ -f scripts/lib/config-lib.sh ] && grep -q "lib/config-lib.sh" scripts/config.sh && ( . scripts/config.sh && [ -n "${ISSUE_PREFIX:-}" ] && type validate_slug >/dev/null 2>&1 && { [ "$ISSUE_PREFIX" = PRD ] || ! grep -qF -- "${ISSUE_PREFIX}-NNN" .claude/roles/architect.md .claude/roles/dev.md .claude/roles/orchestrator.md .claude/roles/pm.md .claude/roles/qa.md .claude/roles/refactorer.md .claude/templates/BUG.template.md .claude/templates/ISSUE.template.md .claude/templates/PRD.template.md .claude/templates/REFACTOR.template.md .claude/templates/SUBTASK.template.md; } )
- **A QA Verdict row can now be `HUMAN_NEEDED`, and the landing, the move to `qa_complete/` and a slice's move refuse a card whose table holds one.** QA writes it for an AC it cannot decide (an environment the tree cannot exercise, two readings the tests satisfy equally, a judgement of copy or look, a surviving mutant it cannot call equivalent): it asks the question with `./scripts/ask.sh`, cites the file as the row's `artifact`, and parks the card in `blocked/`; the refusal is `qa-verdict-human-needed`, and the way out is the answer, after which QA sets the row to `PASS`, `FAIL_AC` or `PASS_AC_CORRECTED`. The token is in `process/MANUAL.md` step 6 (the verdict vocabulary's one authoring site), in `scripts/lib/qa-gate.sh`'s `KIT_QAV_VERDICTS`, in the card templates' first-row placeholder and in both runners, which halt on it with their own `HUMAN_NEEDED` outcome and do not spend the fix round. The upgrade merges those files; if your project keeps its own list of the tokens (a script, a report, a hand-written runner), add it there: a row with the token is otherwise read as an invalid verdict.
  Verify: grep -F HUMAN_NEEDED scripts/lib/qa-gate.sh >/dev/null && grep -F HUMAN_NEEDED process/MANUAL.md >/dev/null

- **Move a filled § Project duties to `AGENTS.md` § Project duties, and filled model rows to the orchestrator's ladder.** The `dev`, `qa`, `pm` and `refactorer` role docs no longer hold a model table, and every role doc's § Project duties (the architect's and the archived roles' excepted) is one pointer to the adapter's block, so `kit-upgrade.sh` replaces a doc you never filled and stages a merge item for one you did. Copy each filled duty into `AGENTS.md` § Project duties and each filled model row into its row of `.claude/roles/orchestrator.md` § Model & effort contract (`./scripts/set-models.sh` writes that ladder), then take the new section text. The same upgrade ships the session-start phrases and Dev's bug-fix and refactor variations as files under `.claude/roles/on-demand/`, which the role docs point at.
  Verify: st=0; for f in dev qa pm refactorer orchestrator; do p=.claude/roles/$f.md; [ -f "$p" ] || continue; awk -v orch="$([ "$f" = orchestrator ] && echo 1)" 'function cl() { if (o && !fl) bad = 1; o = 0; fl = 0 } /^## / { cl(); m = ($0 ~ /^## Model & effort contract/); d = ($0 ~ /^## Project duties/) } orch && d && /^- / { bad = 1 } !orch && d && /^- / { cl(); o = 1 } !orch && d && o && /<fill in/ { fl = 1 } !orch && d && /^[ \t]*$/ { cl() } !orch && m && /^\|/ { n = split($0, c, "|"); for (i = 3; i <= 4; i++) if (match(c[i], /`[^`]*`/) && substr(c[i], RSTART + 1, 8) != "<fill in") bad = 1 } END { cl(); exit bad }' "$p" || { echo "still filled: $p"; st=1; }; done; [ "$st" = 0 ]
- **`verify.sh` refuses a gate command that carries a quote: move such a command into a script.** `verify.sh` runs a gate's command as plain words, so a quote is a literal character (`printf %s "a b"` printed `"ab"`, not `a b`); it refused `& ; < > ( ) $`, the backtick and the backslash, but let a quote through. It now refuses `"` and `'` too, with the `gate-command-shell-syntax` refusal (exit 2), and `kit-init.sh --gate-command` refuses `'` as it already refused `"`. **Only a project whose `GATES` table holds a command with a quote is affected, and for it the run that passed before now exits 2.** For each such gate, put the command in a script under `scripts/` and point the gate at it: `"<name>|<class>|./scripts/<your-script>.sh"`; the refusal's `Next:` says the same. The check below reads the `GATES` table as `verify.sh` does (an array of one line or many, and any `GATES+=(` block) and exits 0 when no gate's command holds a quote, or when the file has no table it can read.
  Verify: [ ! -f scripts/verify.sh ] || ( t="$(awk '/^GATES\+?=\(/ { f = 1 } f { print } f && (/^GATES\+?=\(.*\)[[:space:]]*(#.*)?$/ || /^\)/) { f = 0 }' scripts/verify.sh)"; bash -n -c "$t" 2>/dev/null || { echo "verify.sh's GATES table could not be read; nothing to check" >&2; exit 0; }; eval "$t"; for rec in "${GATES[@]}"; do c="${rec#*|}"; c="${c#*|}"; case "$c" in *\"*|*\'*) exit 1 ;; esac; done )

- **Delete `.claude/skills/using-skills/`: the kit no longer ships it, and the role docs and the adapter template are rewritten to what each reader needs before its first edit.** The upgrade lists the skill's directory as removed upstream; delete it. Its one kit rule, the reply-wait note for a skill step under `KIT_UNATTENDED=1`, is now step 6 of the adapter's § Session start. The upgrade replaces a role doc you never edited and stages a merge item for one you did: `dev.md`, `qa.md`, `pm.md`, `orchestrator.md`, `refactorer.md` and `architect.md` are shorter, and what moved went to `.claude/roles/on-demand/` (`dev-variations.md`, `qa-variations.md`, `session-start.md`), each named where a step needs it. Take the new text. Your own `AGENTS.md` is yours and keeps its wording; the template's is optional to copy.
  Delete: .claude/skills/using-skills/
  Verify: [ ! -e .claude/skills/using-skills ] && [ -f .claude/skills/README.md ] && ! grep -qF using-skills .claude/skills/README.md

- **The dogfood-round doctrine and templates ship as the `rituals` pack.** `process/doctrine/dogfooding.md`, `process/doctrine/calibration.md` and the two `process/templates/round-*.template.md` files leave the default unpack. The upgrade gives one item for the copies you hold, whose command removes those still as shipped: run it or keep them. Without them, `./scripts/pack.sh unpack rituals` before a round. If you remove them, merge the new copies of your edited documents first: the check below fails while one of the kit's documents or your `AGENTS.md` links to a file that is gone.
  Verify: for f in doctrine/dogfooding doctrine/calibration templates/round-pack.template templates/round-report.template; do [ -f "process/$f.md" ] || ! git grep -qE "\]\([^)]*${f##*/}\.md[)#]" -- AGENTS.md .claude process ':!process/KIT-RELEASE-*' || { echo "a link points at process/$f.md, which is not on disk"; exit 1; }; done

## [0.13.1] — 2026-11-24

### Action required

- **Name every add-on, template fragment and rule id in lowercase letters, digits and `-`, starting with a letter: a capital is now refused on every platform.** The name checks read a pattern range, and under bash 3.2 (the macOS default) with a UTF-8 locale a range like `a-z` also matches capitals, so `Foo` was accepted there and refused elsewhere; the shipped self-test was red on a stock Mac for the same reason. The checks now list the letters, so a fragment file, an add-on name, a requirement id or a rule id spelled with a capital is refused with the same `Next:` it always carried. Rename any such file before you upgrade.
  Verify: find process/fragments.d -type f ! -name README.md 2>/dev/null | awk -F/ '{ n = $NF; sub(/\..*/, "", n); if (n ~ /[A-Z]/) bad = 1 } END { exit bad }'
- **A design row says which comparison made it `identical`, and Dev makes both design images at handoff (design module 0.6.2).** The design module's QA cell check refuses a bare `identical` and takes `identical (image)` (the pin PNG and the build PNG compared) or `identical (structure)` (the pinned `.dc.html` read against the source; refused unless the pin's canvas is a wireframe canvas in effect at the pin); a seat that can do neither writes `diffs: <element ids>` or asks. Dev commits `dev/evidence/<card-id>/UX-NNN-<state>-pin.png` (`git show <pin>:requirements/design/<canvas>/renders/<Screen>-<state>.png > …`) and `…-build.png` to the trunk at handoff; `dev/evidence/README.md` exempts these fixed names from naming a file for its AC. A card already holding a PASS design row with a bare `identical` is refused at landing: rewrite the row. The line below names each such card; it does nothing in a project without the module.
  Verify: bad=0; for c in progress/{in_progress,blocked,dev_complete,qa_complete}/*.md progress/subtasks/*/{in_progress,blocked,dev_complete,qa_complete}/*.md; do [ -f "$c" ] || continue; awk -F'|' '$3 ~ /PASS/ && $4 ~ /design/ { p = $5; gsub(/"[^"]*"/, "", p); gsub(/`/, "", p); if (p ~ /@[0-9a-fA-F]+: *identical *([;,]|dev\/|UX-|$)/) f = 1 } END { exit !f }' "$c" && { echo "$c: a design row says a bare identical"; bad=1; }; done; [ "$bad" = 0 ]
- **Give every checklist line of a refactor card in flight, under `## Behaviors Preserved`, a `B<n>` id, before you finish the upgrade.** The landing now reads `## Behaviors Preserved` as the refactor card's acceptance criteria, the way it reads `## Acceptance Criteria`: a `- [ ]` line there that is not `- [ ] B<n> — <text>` (a notes-deliverable item written without an id, a `* [ ]` or indented line, an id with a dot) is refused `forks-ac-ungraded`, and a B id dropped or renamed after the card left `todo/` needs a `[decision: D-NN]` as a removed AC does (`forks-ac-changed-uncited`). Rewrite each such line as `- [ ] B<n> — <text>` with a distinct id, or make it plain prose, then commit the card with `./scripts/register-commit.sh`; a behavior you dropped stays on the card struck through with its ruling (`- [ ] ~~B3 — …~~ [decision: D-NN]`). The command below prints each offending line and exits 0 when none is left (it reads a commented-out line as a line, so it may name one the landing would not, and it does not see a removed id, which needs the card's history).
  Verify: for d in progress/todo progress/in_progress progress/dev_complete progress/blocked progress/qa_complete; do [ -d "$d" ] || continue; find "$d" -name '*.md' -exec awk 'FNR==1{f="";s=0} {sub(/\r$/,"")} {y=$0;sub(/^ ? ? ?/,"",y);z=substr(y,1,1);k=0;while(z!=""&&substr(y,k+1,1)==z)k++;q=substr(y,k+1);if(f==""){if(k>=3&&(z=="`"||z=="~")&&!(z=="`"&&index(q,"`"))){f=z;m=k;next}}else{if(z==f&&k>=m&&q~/^[ \t]*$/)f="";next}} /^##[ \t]/{h=tolower($0);sub(/^##[ \t]+/,"",h);sub(/[ \t]+$/,"",h);s=(h=="behaviors preserved"||index(h,"behaviors preserved (")==1);next} s && /^[ \t]*(>[ \t]*)*([-*+]|[0-9]+[.)])[ \t]+\[[ xX]\]/ && !/\[[ xX]\][ \t]+~~([^~]|~[^~])*~~[ \t]*(\[decision:[^]]*\][ \t]*)?$/ && !(/^(>[ \t]*)?(-|[0-9]+[.)]) \[[ xX]\] [A-Za-z][A-Za-z0-9]*[ \t]*(—|-|:)/ && !/^(>[ \t]*)?(-|[0-9]+[.)]) \[[ xX]\] [A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]/) {print FILENAME ": " $0}' {} + || echo "awk failed in $d"; done | { ! grep .; }
- **Push the commits your local trunk holds before your next landing: `register-commit.sh`, `move-issue.sh`, `finish-pr.sh`, `subtask.sh` and `archive.sh` now refuse while the local trunk holds commits its remote lacks (`trunk-ahead`, `trunk-diverged`).** It used to land the commit on the remote's tip and warn afterwards, which left the local trunk diverged from the remote and grew the divergence with each landing. The refusal changes nothing, and its `Next:` gives two routes. First, for any commit that did not land through the gate (a branch merged into the local trunk by hand): set the commits aside on `<trunk>-unlanded-<sha>`, put the local trunk back on `<remote>/<trunk>`, and land that branch through `./scripts/finish-pr.sh <ID> --branch <name>`. Second, only for commits meant for the trunk as they are: `git push <remote> <trunk>` when the trunk is ahead; a merge of `<remote>/<trunk>`, then the push, when it is diverged. A trunk only behind its remote, or equal to it, lands as before. The remote is `origin` unless `KWT_REMOTE` names another. A landing no longer moves a local trunk ref that holds commits its remote lacks: the ref stays where it is and the landing says so (it used to reset that ref to the remote's trunk, silently, when the trunk was checked out in no worktree).
  Verify: r="${KWT_REMOTE:-origin}"; t="$(git symbolic-ref --short "refs/remotes/$r/HEAD" 2>/dev/null)"; t="${t#"$r"/}"; [ -n "$t" ] || t="$(git config init.defaultBranch)"; [ -n "$t" ] || t=main; ! git rev-parse -q --verify "refs/heads/$t" > /dev/null || ! git rev-parse -q --verify "refs/remotes/$r/$t" > /dev/null || [ "$(git rev-list --count "refs/remotes/$r/$t..refs/heads/$t")" = 0 ]
- **`kit-init.sh` and `verify.sh` refuse starts that used to pass: move any gate command in `scripts/verify.sh`'s `GATES` table that holds shell syntax into a script before you upgrade.** A gate command with shell syntax (`&&`, `;`, a redirection, `$`, parentheses, a backtick or a backslash) is refused where it is declared, in `kit-init --gate-command` and in the `GATES` table, because the runner executes its words and never interprets them: put the command in a script and name the script. `kit-init` also refuses, before it writes or pushes anything, a kit that is not at its repository's root, and a `--trunk` that the remote's own HEAD does not name (a local `git remote set-head` does not satisfy it; a remote it cannot ask refuses too); a `host:path` ssh alias is accepted as a remote URL. In a project that already has a `.gitignore`, `kit-init` adds the `.env` entries to it, and `setup.sh` no longer seeds a `.env` that git would not ignore.
  Verify: ! awk '/^GATES=\(/ { f = 1; next } f && /^\)/ { exit } f && !/^[[:space:]]*#/' scripts/verify.sh | cut -d'|' -f3- | grep -E '[&;<>()$`\\]'
- **Set `signoff` on every issue you pass a runner, or its QA leg will verify the change and not land it.** `tranche-runner.js` and `wave-runner.js` now hold the landing of an issue that carries no `signoff`: the QA leg reviews as before, leaves the branch unmerged and the card in `dev_complete/`, and the run logs `LAND_READY` with the route below (a success, not a failure). Set it per issue, in each issue object of the `issues` array (tranche) or the `wave1` and `wave2` arrays (wave), wherever your orchestrator or script builds that payload: `"signoff": "not_needed"` where the change reuses an established pattern and adds no new public surface, or `"recorded"` once the operator has signed the new surface off (the orchestrator's rule, unchanged); any other value is refused at 0 agents. To land a held branch, read its diff and run `./scripts/finish-pr.sh <issue id>` from the main repo directory, or set `signoff` and run again. A docs-path issue lands nothing and needs neither. If you edited your copies of the two runners, make the same change by hand. A kit that no longer ships the runners owes nothing here unless you kept yours.
  Verify: ( for f in .claude/workflows/tranche-runner.js .claude/workflows/wave-runner.js; do [ ! -f "$f" ] || grep -q "'signoff'" "$f" || { echo "$f does not read signoff: it is older than this release"; exit 1; }; done )
- **The pre-merge gate in `finish-pr.sh` runs in a fresh detached worktree at the branch tip, not in your gate checkout: if your gate needs installed dependencies or other ignored files, declare `POST_MERGE_PREP` before your next landing.** An uncommitted edit or an untracked file in the checkout could turn a red branch green; it no longer reaches the gate. The worktree has none of your installed dependencies: if the gate needs them, declare `POST_MERGE_PREP` in `scripts/config.sh` (the trunk's declaration; it already prepares the post-merge worktree). A prep that fails refuses the landing (`premerge-prep-failed`), and a worktree that cannot be made refuses it too (`premerge-tree-unavailable`), each with a `Next:`.
  Verify: . scripts/lib/decision-register.sh || exit 2; d="$(mktemp -d)" || exit 2; git show HEAD:scripts/config.sh > "$d/c" || exit 2; p="$(kit_declared_value "$d/c" POST_MERGE_PREP)"; rm -f "$d/c"; git worktree add --detach --quiet "$d/t" HEAD > /dev/null 2>&1 || { rmdir "$d"; exit 2; }; rc=0; (cd "$d/t" && { [ -z "$p" ] || sh -c "$p" < /dev/null; } && ./scripts/verify.sh --quick) || rc=$?; chmod -R u+w "$d/t" 2> /dev/null; git worktree remove --force "$d/t"; rmdir "$d"; exit "$rc"
- **Keep a gate that runs on your trunk, or the move to `qa_complete/` by hand will refuse.** `move-issue.sh <id> qa_complete` without a `finish-pr.sh` landing behind it (a change you squash-merged by hand, or a card closed after a direct commit to the trunk) now runs the trunk's `./scripts/verify.sh --quick` on the trunk tip, in a fresh worktree, and refuses on a red, on a runner that did not run (an empty `GATES` table, or `--quick` over gates that are all class `full`) and on a gate that could not run; nothing is changed when it refuses. Declare at least one `core` or `select` gate in `scripts/verify.sh` (`./scripts/verify.sh --list` prints the table), and fix a red trunk before you close the card. The `qa.md` fallback that told QA to squash-merge by hand is gone: when `finish-pr.sh` cannot run, stop and hand off. A project that lands only through `finish-pr.sh` meets nothing new.
  Verify: ! ./scripts/verify.sh --list | grep -q 'the table is empty'
- **Take a card through `qa_complete/` before `done/`, and name a subtask by its full id.** `move-issue.sh <id> done` now refuses a card that is not in `qa_complete/` (it used to retire a card from any column, by any role, unreviewed); the sweep, `./scripts/archive.sh`, is what writes `done/`. `subtask.sh move` now takes only the full slice id, `<PARENT>-s<N>`: a parent id used to match every slice and move the first, and one id filed in two columns is refused naming both cards. A script, role document or habit of yours that moves a card straight to `done`, or a slice by its parent's id, must change: move the card to `qa_complete/` and let the sweep retire it, and name the slice.
  Verify: ! grep -rEq 'move-issue\.sh[[:space:]]+[^[:space:]|;&]+[[:space:]]+done([[:space:]]|$)' scripts .claude --exclude-dir=test --exclude=move-issue.sh 2>/dev/null

## [0.13.0] — 2026-11-20

### Action required

- **Give each card in flight whose acceptance criteria were reworded below their checklist line after it left `todo/` its `[decision: D-NN]` or its earlier text, and close any code fence it leaves open, before you finish the upgrade.** The landing now compares an AC's whole item with its `todo/` copy, not its checklist line alone: the checklist line, the lines indented to its text (a nested `- [ ]` item or a `>` quote among them; a quoted AC keeps the lines under its `>` markers), a blank line followed by more such lines, a fenced block inside it, and a lazy line (a line not so indented, straight after a paragraph line, that would open nothing of its own: a list item, a heading, a quote, a comment block or a fence; only `1.` can interrupt a paragraph as an ordered item). A change in any of those needs the `[decision: D-NN]` on the checklist line (`forks-ac-changed-uncited`, naming the AC); a re-wrap, a blank line inserted inside the item or a trailing carriage return changes nothing, and an HTML comment added counts. A fence opened above `## QA Verdict` that does not close is refused naming its line (`forks-ac-unclosed-fence`), at the landing and at the hand move into `qa_complete/`. When the text ends first, add the closing line; when the list item holding it ends first (an unindented line inside the fence, a pasted traceback at column 0 under a bullet is the usual one), the refusal names the line the item ended on: indent every line of the fence to the item's text, or close it before that line. The upgrade's open-card check names the affected cards in `in_progress/`, `dev_complete/` and `blocked/`; the line below runs the same check on the cards in those three columns of the checkout, and of each slice, and exits 0 when none is left. It does not read `qa_complete/`, where a card has landed.
  Verify: . scripts/lib/refuse.sh; . scripts/lib/card-field.sh; . scripts/lib/decision-register.sh; . scripts/lib/qa-gate.sh || exit 1; d="$(mktemp -d)"; for c in progress/in_progress/*.md progress/dev_complete/*.md progress/blocked/*.md progress/subtasks/*/in_progress/*.md progress/subtasks/*/dev_complete/*.md progress/subtasks/*/blocked/*.md; do [ -f "$c" ] || continue; id="$(kit_card_field "$c" id)"; [ -n "$id" ] || continue; IFS=$'\t' read -r lc lp <<< "$(kit_card_leave_todo "$id" . HEAD)"; ( KIT_PROGRESS_DIR="$d" kit_ac_drift_check "$c" "$id" . "$lc" "$lp" ) > /dev/null 2>&1 || { echo "$c"; rm -rf "$d"; exit 1; }; done; rm -rf "$d"
- **Give each card in flight whose QA Verdict rows are all of a module's cell-checked kind a `test` or `file:line` row, a quoted `path:line` at the end of one of its rows, or an AC of another kind, before it lands.** A passing `qa-cell` check used to count as the observed row the landing needs; it no longer does, and a table with no `test` or `file:line` row is refused `qa-verdict-no-observed` whether or not the check passed (a `FAIL_AC` row there is now refused as `qa-verdict-fail` first). A card or slice whose every AC is judged by such a kind stops at `qa_complete/`: QA gives one AC a `test` or `file:line` row and quote, or ends that AC's row with a `path:line` and a quote of the line (the row stays one row for the AC). The line below fails on a card whose QA Verdict table has begun and holds neither.
  Verify: . scripts/lib/refuse.sh; . scripts/lib/qa-gate.sh || exit 1; for c in progress/in_progress/*.md progress/dev_complete/*.md progress/blocked/*.md progress/subtasks/*/in_progress/*.md progress/subtasks/*/dev_complete/*.md progress/subtasks/*/blocked/*.md; do [ -f "$c" ] || continue; kit_qa_verdict_begun "$c" || continue; kit_qa_verdict_rows "$c" | awk -F'|' '$2 !~ /shadow-check/ { k = $4; gsub(/[` \t]/, "", k); n++; if (k == "test" || k == "file:line") ok = 1; c = $5; gsub(/`/, "", c); gsub(/\\"/, "\001", c); m = split(c, p, "\""); t = 0; for (i = 1; i <= m; i++) { if (i % 2 == 1) { if (p[i] ~ /[^ ,()]+:[0-9]+/) t = 1 } else if (i < m && t) { q = p[i]; gsub(/^[ \t]+|[ \t]+$/, "", q); if (length(q) >= 8) ok = 1; t = 0 } } } END { exit !(n == 0 || ok) }' || exit 1; done
- **Move any checklist line in an open card's `## Acceptance Criteria` that is not `- [ ] <id> — <text>` out of the checklist, before you finish the upgrade.** The landing now grades every checklist line of that section, so a "definition of done" list, nested `- [ ]` sub-steps, a `* [ ]` or indented bullet, an id with a dot (`AC4.1`) or followed by a hyphen and a letter or digit (`AC-1`, `S1-AC1`) is refused at the upgrade, the hand-off, `qa_complete` and the landing (`forks-ac-ungraded`). Rewrite each such line as `- [ ] AC<n> — <text>` with a distinct id, or make it plain prose or move it to another section, then commit the card with `./scripts/register-commit.sh`. An AC you dropped after the card left `todo/` stays on the card struck through with its ruling (`- [ ] ~~AC3 — …~~ [decision: D-NN]`). The command below prints each offending line and exits 0 when none is left (it does not see two lines that share an id; the upgrade's open-card check does).
  Verify: for d in progress/todo progress/in_progress progress/dev_complete progress/blocked progress/qa_complete; do [ -d "$d" ] || continue; find "$d" -name '*.md' -exec awk 'FNR==1{f=0;c=0;s=0} {sub(/\r$/,"");l=$0;o="";while(l!=""){if(c){i=index(l,"-->");if(!i){l="";break};l=substr(l,i+3);c=0;continue};i=index(l,"<!--");if(!i){o=o l;l="";break};o=o substr(l,1,i-1);l=substr(l,i+4);c=1};$0=o} /^[ \t]*(```|~~~)/{f=!f;next} f{next} /^##[ \t]/{h=tolower($0);sub(/^##[ \t]+/,"",h);sub(/[ \t]+$/,"",h);s=(h=="acceptance criteria"||index(h,"acceptance criteria (")==1);next} s && /^[ \t]*(>[ \t]*)*([-*+]|[0-9]+[.)])[ \t]+\[[ xX]\]/ && !/\[[ xX]\][ \t]+~~([^~]|~[^~])*~~[ \t]*(\[decision:[^]]*\][ \t]*)?$/ && !(/^(>[ \t]*)?(-|[0-9]+[.)]) \[[ xX]\] [A-Za-z][A-Za-z0-9]*[ \t]*(—|-|:)/ && !/^(>[ \t]*)?(-|[0-9]+[.)]) \[[ xX]\] [A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]/) {print FILENAME ": " $0}' {} + || echo "awk failed in $d"; done | { ! grep .; }
- **Class at least one fast gate `core` in `scripts/verify.sh`, if every gate you declared is class `full`.** `verify.sh --quick` skips `full` gates and used to print a green summary over none run, so a landing's pre-merge and post-merge checks passed on nothing; it now refuses (exit 2) and says to class a gate `core`. A table with a `core` or `select` gate is unchanged, and so is the full run.
  Verify: ./scripts/verify.sh --list | grep -E '^  (core|select) ' > /dev/null
- **Pass `--full` to any script of yours that reads a `check-board.sh` arm's lines; an arm of your own in `check-board.d` needs no change.** The default report now folds an arm that found nothing into one named line, so a script that greps the default report for a quiet arm's `✓` line, or for its heading, no longer finds it. `./scripts/check-board.sh --full` prints the report as before. An arm of your own in `scripts/check-board.d/` is folded only if it printed nothing but `✓` lines, returned 0 and said nothing about a skip; one that signals a finding any other way (status 3, a line without `✓`, `skipped: …`) is printed in full, so it needs no change. No `Verify:` line: `check-board.sh` exits 0 whatever it finds, so no command can show your scripts were changed; the item is declared and unverified.
- **Land any edit of your own to the scripts the landing, card and slice tools run, before your next landing.** `finish-pr.sh`, `move-issue.sh` and `subtask.sh` now refuse to run unless those three, the libraries they source and `check-board.sh` are the trunk's committed copy; `subtask.sh` also holds `scripts/config.sh`, the file you fill in on day one, so an edit of it counts. An edit still uncommitted, left on a branch, or committed here and not pushed refuses them, naming the files. Commit it and land it through the trunk's copy: from a freshly pulled main checkout on the trunk, `./scripts/finish-pr.sh <ID> --worktree <branch checkout>`. A project that never edited those files has nothing to do.
  Verify: r="${KWT_REMOTE:-$(git remote get-url origin >/dev/null 2>&1 && echo origin || git remote | sed -n 1p)}"; git diff --quiet "$(git symbolic-ref --short "refs/remotes/$r/HEAD")" -- scripts/finish-pr.sh scripts/move-issue.sh scripts/subtask.sh scripts/check-board.sh scripts/lib scripts/config.sh
- **Give every arm of your own in `scripts/check-board.d/` a name of letters, digits, `.`, `_` and `-` and an exact `# check-board-arm: advisory` or `# check-board-arm: deciding` line.** An arm with a bad file name that declares `deciding`, an arm whose name is bad and whose kind cannot be read, and an arm whose declaration is missing or misspelled (`decidng`) were skipped and the verdict stayed `clean`. Each now prints a `⚠` line naming the file with a `Next:`, and the verdict is not `clean`, so `release.sh` gate (d) refuses until you rename the file or fix the line. A bad-named `advisory` arm stays report-only. A project with no arm of its own, or only well-formed ones, has nothing to do.
  Verify: for f in scripts/check-board.d/[0-9][0-9]-*.sh; do [ -f "$f" ] || continue; case "${f##*/}" in *[!A-Za-z0-9._-]*) exit 1;; esac; k="$(awk '/^# check-board-arm:/ { sub(/^# check-board-arm:[ \t]*/, ""); sub(/[ \t\r]+$/, ""); print; exit }' "$f")"; [ "$k" = advisory ] || [ "$k" = deciding ] || exit 1; done
- **Merge the new `scripts/githooks/commit-msg` into yours (its checklist item), keeping your `ROLE_PREFIXES` line.** The new `prepare-commit-msg` hook (below) arrives by itself, but it only calls your `commit-msg`: with the old one a refused cherry-pick prints "commit again with a subject…", which does not apply to a replay, and an empty subject is still accepted.
  Verify: grep -q 'commit-msg-empty-subject' scripts/githooks/commit-msg && grep -q 'KIT_REPLAY' scripts/githooks/commit-msg
- **If your trunk already holds a commit with no subject, rewrite that history, or expect `release.sh` to refuse every cut.** `./scripts/check-board.sh --full` now names such a commit in `[e]`, which makes its verdict `findings above` and so makes `release.sh` gate (d) refuse; nothing in the kit clears it. Rewriting the trunk is yours to decide. No `Verify:` line: it is a decision about your own history, declared and unverified.
- **Put a space after the id in every register heading, and give each card number one spelling, before your next release.** A register heading whose id runs into other text (`### D-08: title`) is no entry to any check now; `check-board.sh` `[d]` names it and `[l]` reports every citation of it as not an entry, so the verdict reads `findings above` and `release.sh` refuses until it is cleared. Rewrite it as `### D-08 — title` (a space or the end of the line after the id). Likewise `[d]` reports cards whose ids are one number in two spellings (`ABC-1` and `ABC-001`) as a duplicate, since an id is its integer: renumber the later one and rename its file, branch and Activity lines to match.
  Verify: ! ./scripts/check-board.sh --full 2>/dev/null | grep -E 'DUPLICATE id|followed by something other than a space' > /dev/null
- **Push every Designer commit your clone holds before a card moves, and push each new one as it is made (design module 0.6.1).** The pin gate, `move-issue.sh` and `check-board.sh` read `origin/<trunk>`, so a take-in, an approval or a `Last pull` that only your clone holds read as a false `STALE-APPROVAL` or `PIN-ORDER`, whose `Next:` sent you to approve a screen again. The new `scripts/design/trunk-sync.sh` is run first by `/design-pull` and `/design-publish`, which stop on a trunk that is ahead, behind or diverged; `bash scripts/design/trunk-sync.sh push` pushes as it is and reads the remote back. If it says diverged, `git merge origin/<trunk>` (a merge keeps every sha; a rebase or `register-commit.sh` would give a commit a new one that `CANVAS.md` and the gate cells do not name), then push.
  Verify: [ ! -f scripts/design/trunk-sync.sh ] || bash scripts/design/trunk-sync.sh check

## [0.12.2] — 2026-11-01

### Action required

- **`check-board.sh`'s graduation arm now reports `COMPLETE` only once a PRD exists and a card has passed QA (`qa_complete/` or `done/`), not on filled blanks alone.** A new `DAY-ONE WORK` line names whichever is missing, and `[p]` stops flagging the `forward-referenced (SEED step 6)` marker `CORPUS.md` tells you to write until day one has closed. `kit-init`'s closing `Next:` now names `PRD-001` (`./scripts/new-prd.sh <slug>`) before the first issue. SEED's done-list names the PRD and the role docs' `Model & effort contract` rows (`set-models.sh` does not write them), and says which lines are expected until the first card lands. If your project finished day one without a PRD (every card `prd: n/a`) or with no card in `qa_complete/` or `done/`, `/start` will walk SEED again until both exist: check those two.
  Verify: ./scripts/check-board.sh --full 2>&1 | grep -q 'DAY-ONE WORK:.*✓'

- **`check-board.sh` finds your PRDs by `PRD_PREFIX` in `scripts/config.sh`.** A project that ran `kit-init --prd-prefix <P>` now has `requirements/<P>-NNN-*.md` counted by the graduation arm's `DAY-ONE WORK` line (it could not read `COMPLETE` before) and read by arm `[r]` and the landing's coverage and `forks:` checks. `check-board.sh` no longer carries a `PRD_SURFACE` literal; it derives it from `PRD_PREFIX`; if you had repointed it, set `PRD_PREFIX` in `scripts/config.sh` to the prefix your PRDs carry instead, or they are no longer found.
  Verify: grep -q '^PRD_PREFIX="${PRD_PREFIX:-[A-Za-z0-9]*}"$' scripts/config.sh && grep -q '^PRD_SURFACE="$(kit_prd_surface' scripts/check-board.sh

- **The status folder set is declared once, in the new `scripts/lib/status-folders.sh`.** `check-board.sh`, `move-issue.sh`, `subtask.sh` (the set without `done`), `kit-init.sh` and `setup.sh` derive it from that file instead of each carrying the names, and a landing reads it from the trunk's copy of the file. If your project renamed, added or removed a status folder, make that edit once, in `KIT_STATUS_FOLDERS`, and keep `progress/<folder>/` in step with it; a script of yours that carried the names arrives as a merge item, and the names in your copy are dropped in favour of the file's. A project on the shipped folders does nothing.
  Verify: ( for d in progress/*/; do [ -d "$d" ] || continue; d="${d#progress/}"; d="${d%/}"; case "$d" in history|subtasks) continue ;; esac; case "|$(sed -n "s/^KIT_STATUS_FOLDERS='\(.*\)'/\1/p" scripts/lib/status-folders.sh)|" in *"|$d|"*) ;; *) echo "progress/$d is not in KIT_STATUS_FOLDERS"; exit 1 ;; esac; done )

- **A role is added by a line in the new `process/ROLES`; merge the new `scripts/githooks/commit-msg` block that reads it.** The hook, `move-issue.sh`, `subtask.sh`, `register-commit.sh`, `ask.sh` and `check-board.sh` read the hook's `ROLE_PREFIXES` line, then `process/ROLES` (shipped with no role line), then any `process/roles.d/<name>` file, through `scripts/lib/role-set.sh`. `kit-init.sh` stamps your `ROLE_PREFIXES` into the hook, so the upgrade stages the new hook as a merge item: take its `role-set.sh` block and keep your own `ROLE_PREFIXES` line. A hook without the block still enforces your set, but a `process/ROLES` line is then accepted by the board scripts and refused by the hook. To add a role: commit and push a line in `process/ROLES` (the board is committed from the trunk); `process/EXTRACTION.md` § 2.4 lists what else a new role touches.
  Verify: grep -q 'kit_role_extend' scripts/githooks/commit-msg

- **Add the module lifecycle row to your `PROJECT.md` gates table.** The kit gains a contract sheet, `process/contracts/module-lifecycle.md`, and `PROJECT.md` a row for it. A project whose `PROJECT.md` was filled does not receive the row by itself: the table check `PROJECT.md` prints reports `UNROWED process/contracts/module-lifecycle.md` until it is in the table, and the self-test runs that check. The row has nothing to fill; take it as shipped, from the merge item or from the release's `PROJECT.md`.
  Verify: awk '/^\| Gate \|/{t=1} t&&!/^\|/{t=0} t' PROJECT.md | grep -qF 'process/contracts/module-lifecycle.md)'

- **`modules/` is `DELETE-IF-UNUSED`: at graduation, remove it or record keeping it on purpose.** `modules/README.md` declares the marker, so `check-board.sh` `[g]` names it as an undecided member until you decide. A project that will enable no module deletes `modules/`. One that keeps it adds the line `- **`modules/README.md` (DELETE-IF-UNUSED) kept, on purpose.** <why>` to `process/LOCAL-PROCEDURES.md` (`process/SEED.md` step 8). The upgrade adds the marker only to a file you never changed.
  Verify: [ ! -f modules/README.md ] || grep -qF -- '- **`modules/README.md` (DELETE-IF-UNUSED) kept, on purpose.**' process/LOCAL-PROCEDURES.md

- **Dated design passes live in `dev/design-passes/`, not `dev/design/`.** The name `dev/design/` is retired. `kit-upgrade.sh` lists `dev/design/.gitkeep` as removed upstream and adds `dev/design-passes/.gitkeep`; `dev/README.md`, `pm.md` and the parked UI-Designer role name the new path. Nothing in the scripts reads the directory. A project whose `dev/design/` holds passes (only the UI-Designer writes them) moves them: `git mv dev/design/* dev/design-passes/`, then removes the empty `dev/design/`.
  Verify: [ ! -e dev/design ] && [ -d dev/design-passes ]

## [0.12.0] — 2026-10-22

### Action required

- **A QA Verdict row that points at its own card now refuses the landing.** The gate (`finish-pr.sh`, `move-issue.sh <ID> qa_complete`,
  `read-verdict.sh`) refuses an evidence pointer that names the card's own file in any board column (`progress/<status>/`; `qa-verdict-self-pointer`):
  the card records the review, and its path changes when it moves, so such a pointer stops resolving after the move. An in-flight card
  whose table does this is refused at its landing. Before it lands, re-point each such row at the content the AC is about (a source,
  test, document or fixture line, with its quote) and commit the card to the trunk (`./scripts/register-commit.sh`). The `Verify:` line reads each in-flight card's table as committed to the trunk, through `read-verdict.sh`; a card's prose is not read.

  Verify: d="$(mktemp -d)"; r=0; for f in progress/*/*.md progress/subtasks/*/*/*.md; do case "$f" in */qa_complete/*|*/done/*|*/declined/*|*/history/*) continue ;; esac; [ -f "$f" ] || continue; id="$(basename "$f" | grep -oE '^[A-Za-z0-9]+-[0-9]+(-s[0-9]+)?')"; [ -n "$id" ] || continue; if KIT_PROGRESS_DIR="$d" ./scripts/read-verdict.sh "$id" 2>/dev/null | grep -q 'would REFUSE this table (qa-verdict-self-pointer)'; then r=1; fi; done; rm -rf "$d"; exit $r

- **A project that declares a second register: arm `[r]` now reads its ids too, and a landing refuses one its branch introduces
  that no PRD cites.** Arm `[r]` reads every register in `REGISTERS` by its own id shape, as arm `[l]` does, and its line names the
  registers it read. A second register's live id that no PRD cites and is not marked `[cross-cutting]` is now listed, and a branch that
  introduces one is refused at landing, as for a `D-NN`. Before your next landing, run `./scripts/check-board.sh`: cite each listed id
  from the PRD it serves, or mark the entry `[cross-cutting]` if no PRD should cite it. A project with only `requirements/DECISIONS.md`
  has nothing to do.

## [0.11.0] — 2026-10-20

### Action required

- **`subtask.sh move <slice> blocked` now needs `--note`,** as `move-issue.sh` already did: a parked slice whose blocker is not written down is refused (`blocked-needs-note`). Add
  `--note "<blocker>"` to any runner brief or script of your own that parks a slice.
- **A direct-to-trunk `qa_complete/` move now checks a corrected AC for its citation.** `move-issue.sh <ID> qa_complete` (a card that did not land
  through `finish-pr.sh`) refuses an AC bullet whose text changed after the card left `todo/`, such as a `PASS_AC_CORRECTED` correction, unless that bullet
  carries `[decision: D-NN]` on its own checklist line. A project that moves cards this way records the register entry that decided the change, cites
  it on the bullet and commits that to the trunk (`./scripts/register-commit.sh`) before the move.
- **A changed AC bullet needs its own `[decision: D-NN]` citation.** The check that refuses a landing whose AC text changed after
  the card left `todo/` (`forks-ac-changed-uncited`) now reads the citation on the changed bullet's own checklist line; a
  citation in another AC or in the Activity does not cover it. An in-flight card whose changed AC bullet carries no citation of
  its own now refuses at landing, naming the bullet: put the `[decision: D-NN]` on the bullet that changed. (This supersedes
  "citation anywhere" in the 0.9.0 entry in `KIT-RELEASE-HISTORY.md`.)
- **A card moved to `qa_complete/` by `move-issue.sh` is checked for its `## QA Verdict` table.** That is every
  direct-to-trunk card and every landing done by hand; `finish-pr.sh` already checked its card. An in-flight card whose table
  is unfilled now refuses the move, naming the rule and the fix. Fill the table and commit it to the trunk first
  (`./scripts/register-commit.sh`): the move reads the trunk's copy, so a table in a local commit that was not pushed counts as
  unfilled.
- **An upgrade seat mid-flight follows the new steps in `UPGRADE-SEAT.md`.** It commits nothing in the staging worktree (a
  metadata-only commit on a branch of its own is refused once `CODE_GLOBS` is declared) and lands each batch on the trunk with
  `register-commit.sh` from the worktree, then `git reset -q origin/<trunk>`. The hat is declared in the main checkout the
  session started in: the editor gate reads only that checkout. A seat that has staged and not landed lands what is staged
  that way.

## [0.10.0] — 2026-10-17

### Action required

- **End each register entry's Provenance with the work item that resolved it, or `no work item`.** A register entry is committed to
  the trunk before the branch is cut, so the branch diff never showed it and a card could hand off `forks: none` over it. Both
  `move-issue.sh … dev_complete` and the landing now take each entry ADDED to a D- register since the card left `todo/` (an edit to an
  existing entry is not attributed) and attribute it from its Provenance paragraph, read at the trunk tip: a work-item id that names a
  card on the trunk (any column) attributes it (even where the paragraph also says `no work item`); else `no work item` attributes it to
  nobody; else the subject of the commit that added it does (a later commit that edits it does not). Only a heading that matches the
  register's id pattern counts as an entry, so a `### Notes` heading is none. An entry attributed to the card must be in `forks:` (`forks-contradicted`); an entry attributed to no card refuses with
  `forks-attribution-unclear`, whose `Next:` names three exits: add the id to `forks:`, name the owning card's id in the Provenance, or
  end the Provenance with `no work item` (for the last two, run `scripts/register-commit.sh` from a checkout at the trunk tip). At the
  landing the window ends at the commit that moved the card to `dev_complete/`, but Provenance is still read at the tip, so a fix
  committed after that move clears it. stdout prints a `FORKS_ATTRIBUTION_CHECK:` line saying which bound ended the window, or that the
  check did not run and why. A card already in flight when you upgrade is checked over the entries added since it left `todo/`, so an
  entry whose Provenance has neither an id nor `no work item` refuses it: fix that Provenance as the `Next:` says, or name the id in
  the card's `forks:`.

## [0.9.0] — 2026-10-12

### Action required

- **The hat file moved from `.claude/session-role` to `.kit/session-role`, defined once in `scripts/lib/hat-file.sh`.** The
  harness refuses a session's write under `.claude/` in every permission mode but bypass, so an unattended session could
  never declare a hat. The upgrade replaces the two hooks and adds the lib where you never changed them; do the rest: merge
  `.gitignore` so it ignores `.kit/session-role` (replace the `.claude/session-role` line), delete a leftover
  `.claude/session-role`, and change any instruction of yours that tells a session to write the old path. A hook you changed
  reads the path from the lib: `. scripts/lib/hat-file.sh`, then `$KIT_HAT_FILE_REL`. With the lib unreadable the gate blocks.

  Verify: git check-ignore -q .kit/session-role && [ -f scripts/lib/hat-file.sh ] && [ ! -e .claude/session-role ]

- **The release and refactor routes are now `DELETE-IF-UNUSED`: at graduation, remove each or record keeping it on purpose.**
  `scripts/release.sh`, `scripts/new-refactor.sh`, `.claude/roles/refactorer.md`, `.claude/agents/refactorer-worker.md` and
  `.claude/templates/REFACTOR.template.md` now declare the marker, so `check-board.sh` `[g]` names each until you decide. A project that
  ships nothing, or never restructures, deletes them (with the `Refactorer` row of the ladder in `.claude/roles/orchestrator.md`, and writes `no` and the reason on the Refactorer row of `PROJECT.md` § Roles,
  or `N/A` on the release-ritual row of the gates table). One that keeps them adds, per file, the line
  `- **`<path>` (DELETE-IF-UNUSED) kept, on purpose.** <why>` to `process/LOCAL-PROCEDURES.md` (`process/SEED.md` step 8). The upgrade
  adds the marker only to a file you never changed; add the decision for the others yourself.

- **`kit-upgrade.sh --finish` now moves the marked checklist to `process/upgrades/<from>-to-<to>.md` instead of
  deleting it, so the record survives a squash merge.** The directory is created on demand; a project's
  `KIT-MANIFEST` does not list it. **Commit the new file with the rest of what `--finish` writes.** `--finish`
  refuses if that path already exists.

- **An upgrade now checks your open cards against the new kit's landing checks.** At staging,
  `kit-upgrade.sh` runs `forks:` over every `.md` file in `in_progress/`, `dev_complete/` and `blocked/` (a card headed
  by the creators' comment included), the QA Verdict check over `dev_complete/` cards and any other open card that
  already has a `## QA Verdict`, and the Ablation check over `dev_complete/` cards, from the new kit's own
  `scripts/lib/` (staged under `.kit-upgrade/lib/`). Each card they would refuse is a checklist item naming the rule
  id; a card whose `branch:` resolves to no branch, or a file with no frontmatter, is an item saying it could not be
  checked. `--finish` runs them again and refuses
  (`upgrade-open-card-refused`) while any would still be refused. **Before `--finish`, fix each listed card as its
  own landing would require, or check by hand the ones that could not be run.**

- **`kit-upgrade.sh --finish` now runs a `Verify:` command for the Action required entries that carry one, and
  refuses (`upgrade-verify-failed`) while one fails.** The first run copies each command into its checklist item
  and stages the new notes; `--finish` reads the command from that staged copy, runs it in your tree, and the
  archive under `process/upgrades/` lists every other item as declared, unverified. Entries of `0.7.0` and
  `0.8.0` carry one where a command can read the tree (your `CLAUDE.md` gone, `core.hooksPath` set, `TEST_GLOBS`
  declared, `PROJECT.md`'s `principal:` filled). **When you upgrade from before those releases, do each such item
  for real before marking it: a mark over undone work no longer stamps the version.**

- **If you wrote your own script that calls `kwt_lock` or `kit_on_exit` (`scripts/lib/exit-trap.sh`), end it with
  `exit 0`, or a clean run now reports 1.** The cleanup trap cannot tell a crash from a clean end on bash 3.2 any
  other way.

- **`finish-pr.sh` and `subtask.sh move <slice> qa_complete` now refuse when the `## QA Verdict` was committed by
  the same agent, in the same session, as the branch's code** (rule id `qa-verdict-same-agent`). The record comes
  from new Bash hooks (`scripts/hooks/agent-record.sh`), which store which (session, agent) made each commit as
  `refs/kit-agent/<sha>` — the harness's per-agent id for a dispatched agent, `main` for a session's own thread. A
  dispatched QA agent, or a fresh session, is a different identity and lands; one session's own thread writing
  both is refused. When either side has no record (hooks not wired, a commit made outside the harness) it prints
  `AGENT_CHECK: UNRUNNABLE` and lands. **To adopt it: re-copy `.claude/settings.json.example`'s
  `PreToolUse`/`PostToolUse`/`PostToolUseFailure` Bash entries into your `.claude/settings.json`; review in a
  different agent or session — `/orchestrate`'s QA leg already is its own agent.** Every trunk push the kit
  makes now also pushes `refs/kit-agent/*`, and the landing fetches them into `refs/kit-agent-remote/*`
  ([`contracts/agent-record.md`](contracts/agent-record.md)).

- **`finish-pr.sh` and `subtask.sh move … qa_complete` now refuse a branch that introduces a finding in a
  board property it touches** — the same checks `check-board.sh` reports, read on the tree the landing would
  produce: a card id that disagrees with its filename or repeats (`[d]`), a `blocks:`/`blocked_by:` no card
  answers (`[i]`), a `[decision: D-NN]` citation that resolves to no live or to a retired entry (`[l]`), a
  `requirements/` change that leaves a CORPUS forward reference dangling or landed-but-unflipped, or a register
  entry no PRD cites and no `[cross-cutting]` marks (`[p]`, `[r]`), a register change that leaves an entry not
  exactly three fields or a reopened one unstamped (`[q]`). Only a finding the branch **adds** is refused; one
  the trunk already carries stays `check-board.sh`'s to report. The rule ids are `board-id-integrity`,
  `board-blocks-asymmetric`, `board-citation-unresolved`, `board-corpus-coverage`, `board-register-shape`.
  **Before your next landing, run `./scripts/check-board.sh` over any in-flight branch that adds a register
  entry (it needs a PRD citing it, or `[cross-cutting]` at the head of its Ruling) or touches a card, a
  citation or `requirements/`.** The landing reads its operands by shape from the trunk's `scripts/check-board.sh`
  (`STATUS_FOLDERS`, `ISSUE_ID_KEY`, `ISSUE_ID_PATTERN`, `FRONTMATTER_SCAN_LINES`, `REGISTERS`,
  `CITATION_EXCLUDE`, `PRD_SURFACE`, `CROSS_CUTTING_MARKER`, `CORPUS_FILE`): **if you edited one of those
  lines, keep its declared form**, or the landing refuses (`board-property-unreadable`) naming it.

- **A `## QA Verdict` table now needs at least one `test`/`file:line` row.** `finish-pr.sh` and
  `subtask.sh move … qa_complete` refuse a landing whose AC rows are all `gate-diff` or
  `fixture-diff`: those kinds carry no quote, so the gate had no line to re-read. **Before your next
  landing, give any in-flight card with such a table one `test`/`file:line` row** with a `path:line`
  and a verbatim quote.

- **An AC's text changed after a card left `todo/` now needs a `[decision: D-NN]` citation.**
  `finish-pr.sh` and `subtask.sh move … qa_complete` refuse a landing if an AC checklist bullet's
  text (separators and whitespace aside) differs from what it was when the card left `todo/`, and
  the card carries no `[decision: D-NN]` citation anywhere. **Before your next landing, check any
  in-flight card whose AC wording changed after pickup and add the citation for the ruling that
  changed it**, or move the citation onto the ruling in `requirements/DECISIONS.md`. A card whose
  history shows no move out of `todo/` (minted straight into another column) is unaffected — this
  half of the check reports UNRUNNABLE on stdout and the landing proceeds.

- **A `## QA Verdict` row now needs a resolving pointer and, for `test`/`file:line` rows, a quote.**
  `finish-pr.sh` and `subtask.sh move … qa_complete` refuse a landing if a `path:line`/`path:a-b`
  token does not resolve at the revision being landed, if a `test`/`file:line` row carries no
  verbatim quote in double quotes after the pointer (e.g. `src/add.js:12 "return a + b"`) or the
  quote is not on the cited line, or if the pointer cell is a stock non-answer (`n/a`, `tbd`, `see
  above`, `-`, `x`, `...`, `?`, any `<...>` span, case-insensitive). An AC bullet separated by `-`
  or `:` is also now read into the table's one-for-one check (previously only `—`). **Before your
  next landing, add a quote to every `test`/`file:line` row in any in-flight card's `## QA Verdict`
  table and fix any pointer that does not resolve.**

- **`scripts/ask.sh` now refuses when `--role` names the same seat as `PROJECT.md`'s declared `principal:`**
  (compared case-insensitively, after trimming) — an asker cannot be the one who answers. If a seat of yours
  asks under the role your `principal:` names, name a principal that seat does not wear, or have another seat
  ask.

- **The `[decision: D-NN]` citation a `forks:` landing check reads now recognises a capitalized
  label, a no-space colon, a comma list, and a `..` range** (`[Decision: D-NN]`,
  `[decision:D-NN]`, `[decision: D-NN, D-MM]`, `[decision: D-NN..D-MM]`, with real ids in place of the
  letters, all cite every id named).
  `finish-pr.sh`/`subtask.sh` previously missed these forms and could let a `forks: none` land
  uncontradicted; `check-board.sh` arm `[l]` previously read some of these forms as dangling and
  others not at all. **Before your next landing, check any in-flight card whose `forks:` relied on
  one of these forms being invisible** — it will now be read, and may now refuse.

- **A commit is now refused while no hat is declared.** `scripts/githooks/pre-commit` reads the hat file
  (`.kit/session-role`, one line `<Role> <scope>`) and refuses a commit when it is absent from the checkout and from
  the repository's main checkout, with a `Next:` line naming the file and its form. The editor-tool gate never saw a
  change made by `sed -i`, a redirect or a script; every such change must pass a commit. Write the file before your
  first change in a session (the operator waiver form works too). Commits made in `.kanban-wt/` (the board scripts) need
  no file, and `kit-init.sh` and `release.sh` declare their role for their own commits. **A script of yours that runs
  `git commit` in your checkout needs the same:** `. scripts/lib/hat-file.sh`, then `env "$KIT_HAT_ENV=<Role>" git commit …`
  (nothing is left behind). The upgrade replaces the hook, the lib, `kit-init.sh` and `release.sh` where you never changed
  them; merge the rest. `MSG_OK=1` still bypasses the hook, as for its other guards.

  Verify: [ -f scripts/lib/hat-file.sh ] && grep -q KIT_HAT_ENV scripts/lib/hat-file.sh && grep -q hat-file scripts/githooks/pre-commit

- **`move-issue.sh <id> dev_complete` now runs the `forks:` check the landing runs, and refuses with its `Next:` line.** A card
  whose `forks:` is missing, malformed, names an id that is not live, or contradicts what its branch tip shows (a register
  entry the diff touches, or a `[decision: D-NN]` citation on the card) stays in `in_progress/` until `forks:` is fixed; the
  landing keeps the same check. A card whose `branch:` resolves to no local or remote branch is read against the trunk twice
  and the move says so. **Before handing off an in-flight card, check its `forks:`.** A `move-issue.sh` you changed needs the
  call to `kit_forks_check` merged in (`scripts/lib/qa-gate.sh`).

  Verify: grep -q kit_forks_check scripts/move-issue.sh

- **A `## QA Verdict` row's verdict must now be exactly `PASS`, `PASS_AC_CORRECTED`, `FAIL_AC` or `FAIL_REGRESSION`.**
  `finish-pr.sh` and `subtask.sh move … qa_complete` refuse any other spelling (`FAIL`, `Fail_AC`, `FAILED`, a blank or an
  unfilled `<…>` cell) with `qa-verdict-token-invalid`; before, only the two exact FAIL tokens were read, so a mistyped
  FAIL landed. **Before your next landing, read the verdict column of any in-flight card's table** (backticks and bold are
  still stripped). An upgrade's open-card re-check lists a `dev_complete/` card that would now refuse.

- **`setup-consumer.sh` no longer prints blanks to a consumer, and `consumers/update_vendored.sh` gained a seam and three flags it
  needs.** The to-do list carried an unfilled first-install command and `<ENV_VAR_NAME>` lines no maintainer was told to
  fill. It now asks `update_vendored.sh` for them: the first-install form is `install_hint()`, the configuration names are
  the new `CONSUMER_CONFIG` seam, and `--print-unfilled` lists every seam, the pin line, either install hint and
  `CONSUMER_CONFIG` still holding a `<blank>` (both scripts refuse while it lists any). **A project that distributes
  through `consumers/`: merge `CONSUMER_CONFIG`, `--print-unfilled`, `--print-config` and `--print-install-hint` into your
  filled `update_vendored.sh` and list your configuration names in `CONSUMER_CONFIG`; the new `setup-consumer.sh` refuses
  against an updater that lacks the flag.** Nothing to do if you have no `consumers/`. A kit that no longer
  ships `consumers/` brings no new `setup-consumer.sh` either: your two scripts still match each other, so there is nothing to do.

- **`kit-init.sh --prefix` no longer rewrites `KIT-FEEDBACK.md` in `.claude/roles/orchestrator.md`.** The orchestrator
  checklist named `process/<PREFIX>-FEEDBACK.md`, a file nothing else reads. A project initialised with `--prefix` before
  this has the prefix in that name: change that one word back to `KIT-FEEDBACK` in the orchestrator's checklist.

  Verify: grep -q 'process/KIT-FEEDBACK.md' .claude/roles/orchestrator.md

## [0.8.0] — 2026-10-03

### Action required

- **`CLAUDE.md` is gone. `AGENTS.md` is now the one bootstrap file and the one adapter**, for
  Claude Code and every other harness alike (Claude Code reads a lone `AGENTS.md` directly when no
  `CLAUDE.md` exists on the path). **If you have already run day one: the upgrade keeps your
  `AGENTS.md`, and its checklist has you move your adapter onto it: `git mv -f CLAUDE.md AGENTS.md`.**
  If you are upgrading an unfinished day one, or your repository still has the shipped bootstrap
  stub: delete your `CLAUDE.md`, and finish day one against the shipped `AGENTS.md` instead.
  `process/templates/CLAUDE-adapter.template.md` is renamed to
  `process/templates/AGENTS-adapter.template.md` — update any of your own notes that pointed at the
  old name.

  Verify: [ ! -e CLAUDE.md ] && [ -f AGENTS.md ] && [ -f process/templates/AGENTS-adapter.template.md ]
- **Claude Code v2.1.277 or later**, the first version that reads a lone `AGENTS.md`. On an older
  one, once `CLAUDE.md` is gone, every session starts with no instructions and nothing says so.
  Update it before you upgrade; `/start` now checks it.
- **If your project already graduated:** `check-board.sh`'s `[g]` now measures `DELETE-IF-UNUSED`,
  and names each file declaring it (under `consumers/`, `.claude/roles/archive/`, `scripts/notify*`).
  For each one it names, remove it or record keeping it on purpose in `process/LOCAL-PROCEDURES.md`,
  one line per file in the exact form `process/SEED.md` step 8 states. `[g]` also withholds COMPLETE
  while any class could not be read at all (an absent `PROJECT.md`, `scripts/config.sh`,
  `.gitignore` or `.env.example`), and says which.

## [0.7.0] — 2026-10-01

### Action required

- **Add `PROJECT.md` § Quality gates rows for `process/contracts/ask.md` (`scripts/ask.sh`) and
  `process/contracts/model-provisioning-seam.md` (`scripts/set-models.sh`)**, beside the `kit-upgrade.md` row above.
  The self-test now runs `PROJECT.md`'s own one-row-per-contract-sheet check, and is red until every shipped sheet
  has its row.

  Verify: grep -q 'process/contracts/ask.md' PROJECT.md && grep -q 'process/contracts/model-provisioning-seam.md' PROJECT.md

- **A subtask slice now gets the same landing checks a top-level card does: `subtask.sh move <id>
  qa_complete` refuses on a missing or malformed `## QA Verdict` table, a missing or malformed
  `forks:` field, or (when its branch diff touches a declared `TEST_GLOBS` path) a missing or
  malformed `## Ablation` section — the same rules, same messages, one shared parser
  (`scripts/lib/qa-gate.sh`) `finish-pr.sh` now calls too.** Previously `subtask.sh` checked none of
  these: a slice could carry a fully-`<placeholder>` table and still reach `qa_complete/`.
  **A slice with no branch of its own** (its `branch:` frontmatter names a ref that does not exist
  locally or on your remote — common for work done directly on the parent's branch) still gets the
  content-only QA Verdict and `forks:` checks; the diff-derived half (a fork the branch shows but
  `forks:` does not name; a touched test path) has no diff to read and says so on stderr rather than
  silently passing or falsely refusing. **What to do:** any slice already sitting in `dev_complete/`
  needs a real `## QA Verdict` table and a correct `forks:` field before its next `move … qa_complete`
  — the same audit the QA Verdict / `forks:` release notes below already asked you to do for
  top-level cards now applies to every open subtask too.

- **Every card template gains an `## Ablation` section, and `finish-pr.sh` refuses a landing whose
  branch diff touches a declared test path with the section absent or not well formed.** Declare
  your test paths in the new `TEST_GLOBS` array (`scripts/config.sh`, right beside `CODE_GLOBS`,
  same shape and convention). **Shipped empty on purpose: undeclared means the check does not run**
  (reported as `ABLATION_CHECK: did not run` on stdout), not that every landing is unenforced — so
  nothing breaks until you fill it in, and nothing is silently skipped once you do. Once declared,
  a branch touching one of those paths needs the section filled: a `Broken:` line (what was broken)
  and a `Red line:` line (the red it produced), neither empty nor the template's `<placeholder>`.
  **What to do:** add `TEST_GLOBS` globs for your test tree; fill `## Ablation` on any card already
  in `dev_complete/` or later whose branch touches one of them, before its next landing. The shadow
  check for an edited test file is **not** a new field — it is the `shadow-check` row the
  `## QA Verdict` table already requires, filled at `.claude/roles/qa.md` step 4.

  Verify: awk '$0 == "TEST_GLOBS=(" { i = 1; next } i && /^\)/ { i = 0; next } i { l = $0; sub(/^[[:space:]]*/, "", l); if (l ~ /^#[[:space:]]*DECLARED EMPTY([^A-Za-z0-9_]|$)/) { ok = 1; next } sub(/[[:space:]]*#.*$/, "", l); if (l != "") ok = 1 } END { exit !ok }' scripts/config.sh

- **`check-board.sh`'s `[g]` (graduation) arm now measures `scripts/config.sh`'s `CODE_GLOBS` and
  `TEST_GLOBS`, and `PROJECT.md`'s `principal:`, as day-one FILL obligations** — previously an
  empty, unfilled `CODE_GLOBS`/`TEST_GLOBS` or a blank `principal:` read as graduated, because
  nothing checked them. `[g]` still only reports; it never changes the board verdict. **What to
  do:** run `./scripts/check-board.sh` — if it now reports any of the three unfilled, either fill
  it (your globs; a name, role, or `nobody` for `principal:`), or, if a glob array has none on
  purpose, add one `# DECLARED EMPTY — <why>` comment line inside its parens (documented beside
  each array in `scripts/config.sh`) — the mechanical "none, on purpose" form `[g]` accepts.

  Verify: for a in CODE_GLOBS TEST_GLOBS; do awk -v a="$a" '$0 == a "=(" { i = 1; next } i && /^\)/ { i = 0; next } i { l = $0; sub(/^[[:space:]]*/, "", l); if (l ~ /^#[[:space:]]*DECLARED EMPTY([^A-Za-z0-9_]|$)/) { ok = 1; next } sub(/[[:space:]]*#.*$/, "", l); if (l != "") ok = 1 } END { exit !ok }' scripts/config.sh || exit 1; done; . scripts/lib/pm-field.sh && ! kit_pm_blank "$(kit_pm_field '`principal:`' PROJECT.md)"

- **A new git hook, `scripts/githooks/pre-commit`, refuses a metadata-only commit made on a
  branch other than the trunk** — the shape a linked worktree on a branch of its own produces by
  default (`process/MANUAL.md` § The code-vs-metadata rule) — and names the new
  `scripts/register-commit.sh` as the route: it lands the same content on the trunk through the
  kanban worktree, the way `move-issue.sh` lands a board move, and never commits in your checkout.
  **What to do:** after upgrading, confirm `git config core.hooksPath` still points at
  `scripts/githooks` (`kit-init.sh`/`setup.sh` already set it and chmod the whole directory, so an
  upgraded tree needs no separate wiring step); **this refusal does nothing until you declare
  `CODE_GLOBS` in `scripts/config.sh`** (your source tree, test tree and build/packaging
  manifest) — shipped empty on purpose, and empty means unenforced, not "everything is
  metadata," so no existing workflow breaks before you fill it in. `.claude/roles/dev.md`'s
  *Handoff to QA* section now names `register-commit.sh` as its own commit route.

  Verify: case "$(git config core.hooksPath)" in scripts/githooks|*/scripts/githooks) true ;; *) false ;; esac

- **Every card template gains a `## QA Verdict` table, and `finish-pr.sh` refuses a PASS landing without a
  well-formed one.** QA fills it at step 4 (`.claude/roles/qa.md`): a row per AC id, with a verdict, an evidence kind
  from a closed list and a pointer, plus a `shadow-check` row. The landing refuses a missing table, a row without
  evidence, a FAIL row, AC ids that do not match the card's checklist, or no shadow check. **What to do:** add the
  table to every card already in `dev_complete/` or later before it lands; BUG cards' Expected bullets now carry
  `AC<n>` ids to key it on.

- **Every card template (ISSUE, BUG, REFACTOR, SUBTASK) gains a `forks:` frontmatter field, and
  `finish-pr.sh` refuses to land a card that lacks one.** State which `D-NN` (if any) this card
  resolved: `forks: [D-NN, ...]`, or `forks: none` if it resolved none. Every open card on your
  board predates this field and will be refused at its next landing until you add the line —
  add `forks: none` to each and check it against the card's own Activity log and commits before
  landing (a card that in fact resolved a fork, or whose branch adds or changes a `D-NN` register
  entry, or whose Activity cites `[decision: D-NN]`, needs that id in `forks:`, not `none`). The
  same landing also refuses `forks:` naming an id that is not a live register entry, or a
  `forks: none` the branch itself contradicts (a register entry the branch's diff adds or changes,
  or an Activity `[decision: D-NN]` citation, absent from `forks:`). **The register set is derived
  from `check-board.sh`'s own `REGISTERS=` declaration (the same one arm `[l]` reads), never
  hard-coded** — a project whose register lives somewhere other than `requirements/DECISIONS.md` is
  still caught; a tree whose `check-board.sh` cannot be read, or declares no `REGISTERS=`, refuses
  rather than guessing. **To add the default to every
  open card in one pass** (still check each against its own Activity and commits afterward — the
  command below cannot tell `none` from a fork it missed):
  ```sh
  grep -rL '^forks:' progress/todo progress/in_progress progress/dev_complete progress/qa_complete progress/blocked |
  while IFS= read -r f; do
    awk '{print} /^created_by:/ && !d {print "forks: none"; d=1}' "$f" > "$f.new" && mv "$f.new" "$f"
  done
  ```

- **`PROJECT.md` gains a new required section, § Who answers when nobody is watching, with two
  blanks: `principal:` (who answers a blocking question when no PM/human session is watching — a
  name or role, or "nobody") and Their channel (where those questions go, e.g. `dev/questions/`).
  Fill both — `scripts/ask.sh`, the new non-blocking route to that principal, refuses without
  them.** `ask.sh --role <role> "<question>" --default "<working default>" [--decision D-NN]`
  writes the question to the declared channel, records the default as provisional
  (`requirements/DECISIONS.md` § The FOURTH state) if `--decision` names a withdrawn entry — a
  standing ruling is never touched — writes one
  progress record, and returns 0 — the session keeps working under the default rather than
  stopping to wait. `.claude/roles/dev.md` § Getting blocked and
  `process/doctrine/orchestration.md` § A.5's corollary both now say the session does not stop on
  an unattended blocker, even though the card still does. **Optional, separate file:**
  `.claude/settings.unattended.json.example` denies the harness's interactive-question tool for a
  launch nobody is watching — copy it only when you launch that way; it is never the default
  every project copies, and `.claude/settings.json.example` is unaffected. Name which profile a
  launch uses in your adapter (§ What is ON and what is OFF here).

  Verify: . scripts/lib/pm-field.sh && ! kit_pm_blank "$(kit_pm_field '`principal:`' PROJECT.md)" && ! kit_pm_blank "$(kit_pm_field '\\*\\*Their channel:\\*\\*' PROJECT.md)"

- **Take this release with its own `scripts/kit-upgrade.sh`, run from the unzipped release against your
  tree.** A `0.6.0` tree has no copy of its own: `unzip -q project-kit-v<X.Y.Z>.zip -d <scratch> &&
  <scratch>/scripts/kit-upgrade.sh --into <your project>`, then § How to upgrade's steps. It never
  overwrites a file you changed, never commits, and stamps `KIT-VERSION` only when its checklist is done
  (if you are reading this in that checklist, you already did this: mark it). It brings a contract,
  `process/contracts/kit-upgrade.md`: add its row to `PROJECT.md` § Quality gates. `check-board.sh`'s new
  `[o] kit upgrade` reports your `KIT-VERSION`'s form and an open checklist, and never changes the verdict.

  Verify: grep -q 'process/contracts/kit-upgrade.md' PROJECT.md

- **A parent issue now reaches `qa_complete/` or `done/`, and lands, only when every subtask has reached
  `qa_complete/` or been declined with its reason.** `move-issue.sh`, `finish-pr.sh` and `archive.sh` refuse otherwise, naming the open
  slices; before, `archive.sh --apply` retired an open slice as completed. **What to do:** look for a slice
  outside `qa_complete/` and `declined/` in two places. **Under `progress/subtasks/<ID>/` of a parent already in
  `qa_complete/` or `done/`** — `archive.sh` now refuses the whole sweep over one: finish it, or close one that
  will not be done with `./scripts/subtask.sh move <id> declined --note "why"`. **Under
  `progress/done/subtasks/*/`** (retired open by the old sweep, beside its retired parent): leave it in that
  tree — moving it back splits the parent's tree and every later sweep refuses. Record it where it is, declined, in this order:
  (1) if its work is still wanted, `git pull --ff-only`, file that work as a new issue and publish its card
  first; (2) `mkdir -p progress/done/subtasks/<ID>/declined && git mv <card> progress/done/subtasks/<ID>/declined/`;
  (3) append a dated `[<Role>]` Activity line to the card giving the reason, citing the new issue if there is
  one; (4) `git add progress/done/subtasks/<ID>/declined/`, then commit with a role prefix and push.

- **If you carry an edited `.claude/roles/qa.md`, merge this release's changes into yours** — the three-way route in § How
  to upgrade does it for you; by hand, diff the copy your `KIT-VERSION` shipped against this release's (both from
  their zips) and apply every hunk of that difference to your file, then stamp what you added — the zips are unstamped, so
  replace each `<PREFIX>` with your prefix (the stamping check under the three-way route's *Before you commit*). It changed in many places — among them step 2's worktree review, step 5's gate
  cross-cut, the *FAIL on regression* block and the paragraph under it, the PASS actions, and § Severity scale — and
  the parts depend on each other (the Major/Minor paragraph lands per step 2), so take them together. One
  exception: if you carry edited runners, hold back the `precondition_failure` sentence until they are ported (the
  `precondition_failure` entry below says why). It is urgent if yours still ends a regression bullet with `…Bugs filed: <your prefix>-NNN. Merged."`
  (search for `NNN. Merged.`) and then squash-merges via `finish-pr.sh`: that order leaves the branch unmerged under a
  card that says it merged.

- **The self-test harness is split into files.** `scripts/test/run.sh` is still the one command. It
  keeps its header, startup guards, `CASES` and the run loop, and sources `scripts/test/lib/*.sh`,
  then `scripts/test/cases/*.sh`. The case list and every case's verdict are unchanged.

  **What to do:**
  1. **Before upgrading, compare your `scripts/test/run.sh` with the one your `KIT-VERSION` shipped**
     (`git diff kit -- scripts/test/run.sh` if you made the `kit` branch in § How to upgrade;
     otherwise against that release's zip). No difference: take the new `scripts/test/` whole. A
     difference: keep the new `run.sh`, and re-apply each edit in the file its region moved to, which
     the table after this list gives. To find a function:
     `grep -n '^<name>()' scripts/test/lib/*.sh scripts/test/cases/*.sh`.
  2. **Copy all of `scripts/test/`, and keep `process/KIT-MANIFEST`**, which `run.sh` refuses
     without: a new `run.sh` without `lib/` and `cases/` fails at startup.
  3. **Every `*.sh` under `scripts/test/lib/` or `scripts/test/cases/` is now harness**: loaded, and
     read by the cases that census the harness's own text. Keep nothing else there.

  | Was in `run.sh` | Now in `scripts/test/` |
  |---|---|
  | header, startup guards, `CASES`, registry guard, run loop, summary | `run.sh` |
  | neutral config (`KIT_NEUTRAL_*`), recorders, `make_sandbox` (the sandbox board's status set), `seed_*` (except the family-specific ones, in their case files), `_neu_*`, `_kit_neutral_*`, `origin_*`, `_plant_in_function` | `lib/fixtures.sh` |
  | `move-issue.sh`, `next-id.sh`, `commit-msg`, push failure, trunk chain, config seam, progress record, dirty guard | `cases/board.sh` |
  | `finish-pr.sh`; `verify.sh` and its guard floor | `cases/landing.sh` |
  | `archive.sh`, `archive-progress.sh`, rotation day | `cases/archive.sh` |
  | workflow runners, agent definitions, the settings example | `cases/runners.sh` |
  | `check-board.sh`'s arms, `cb_*`, `_lived_signals` | `cases/check-board.sh` |
  | `kit-init.sh`, creation scripts, minted cards, role enforcement, `kit_init_sandbox`, `has_issue_template` | `cases/kit-init.sh` |
  | `release.sh`, the consumer updater, `rel_*`, `has_release` | `cases/release.sh` |
  | conformance over the shipped set: skills, CLI shape, help windows, the floor, templates, exit codes, the manifest | `cases/shipped-tree.sh` |
  | cases that read the harness itself, ship state, isolation | `cases/harness.sh` |

  Verify: [ -d scripts/test/lib ] && [ -d scripts/test/cases ] && grep -q 'lib/\*\.sh' scripts/test/run.sh

- **`finish-pr.sh`'s post-merge check usually read the branch you had just landed, not the trunk —
  and printed `POST_MERGE_GATE: PASS` naming your trunk.** It ran the gate in the checkout that had
  passed the pre-merge gate, which is required to sit at the branch tip, and nothing moved it after
  the merge. It read the trunk only when the landing switched that checkout there.
  It now reads the **landed commit** in every posture, and its human line names the commit it read.

  **What to do:**
  1. **Re-check any PASS recorded before this version.** A pre-fix `POST_MERGE_GATE: PASS` was a
     reading of the trunk **only if the same run also printed `Switched the main checkout to
     <trunk>` and its `post-merge verify --quick: PASS` line names your main checkout's path.**
     For every other PASS — `--worktree`, a detached checkout, a checkout on another branch name,
     the trunk held by another worktree, a checkout with uncommitted changes — run
     `./scripts/verify.sh` on your trunk once.
  2. **An automation keyed on `POST_MERGE_GATE:` must handle a third word, `UNRUNNABLE`**: nothing
     about the trunk was measured (no tree could be read, its gate is not executable, or the gate
     ran and its summary counts only gates that could not run). Treat it as no reading — never as a
     pass, and not as a red trunk. The exit code is unchanged.
  3. **The human line changed** to `post-merge verify --quick: PASS|FAIL on <trunk> at <sha> (… in
     <tree> — <how it got there>)`. Anything parsing the old sentence must be updated; the machine
     line is still one bare word.
  4. **Your checkout may be moved, conditionally, and the run says so.** Already on the trunk and
     containing the landing: not moved. Clean: **detached at the landed commit and left there** —
     including the worktree you passed to `--worktree`; check a branch out before working in it.
     Uncommitted tracked changes: not moved; a temporary worktree is read and removed instead.
  5. **A red in any post-merge reading is now COULD NOT RUN** when the gate's own summary shows
     it was environmental (gates that could not run, none that failed) — previously it would have
     been a FAIL.
  6. If you carry an edited copy of `scripts/finish-pr.sh`, port its post-merge block by hand.

- **The runners have a new RUN-OUTCOME member, `NO_VERDICT`, and an out-of-set verdict no longer
  spends the fix round.** If anything you run reads the outcomes `.claude/workflows/wave-runner.js`
  or `.claude/workflows/tranche-runner.js` return — a report template, a dashboard, a script that
  tallies a run — teach it `NO_VERDICT`: the last review leg of an issue returned nothing, or a
  value outside the four verdict tokens. It HALTS the run and means **unreviewed, not failed**; do
  not count it as a failure. Behaviour change: a review verdict outside the four tokens used to be
  treated as a FAIL and sent the issue through the fix round; it now halts as `NO_VERDICT` with no
  fix round. If you carry edited copies of the runners, port two edits: the `isVerdict` guard on
  the fix-round trigger (`qa && isVerdict(qa.verdict) && !isPass(qa.verdict)`; shipped as
  `formedVerdict(qa) && !isPass(qa.verdict)` once you also take the `precondition_failure` entry
  below), and the `NO_VERDICT` branch ahead of the FAIL branch.
  `process/templates/run-report.template.md` § 1 has the matching verdict-path line.

- **If your remote is a local bare repository made from the old recipe, point its HEAD at your
  trunk:** `git -C /path/to/<project>.git symbolic-ref HEAD refs/heads/<trunk>`, then in each existing
  clone `git remote set-head origin <trunk>`. The old recipe left the bare repository's HEAD on git's
  own default branch, so a fresh `git clone` of it checks out nothing, and in such a clone
  `scripts/check-board.sh` reports `trunk: GUESSED …`. The recipe
  (`kit-init`'s refusal, README, `process/GIT-HOSTING.md` § 3) now sets it at creation.

  Verify: u="$(git remote get-url origin 2>/dev/null)" || exit 0; u="${u#file://}"; [ -d "$u" ] && [ "$(git -C "$u" rev-parse --is-bare-repository 2>/dev/null)" = true ] || exit 0; h="$(git -C "$u" symbolic-ref -q HEAD)" && git -C "$u" rev-parse -q --verify "$h^{commit}" >/dev/null

- **If `kit-init` completed on your repository but shipped kit files never reached your trunk,
  commit them.** It happened on the empty-first-commit path the old recipe offered, and when a
  shipped file was ignored (a global excludes file often ignores `AGENTS.md`). Run `git status` and
  `git status --ignored`: commit the **kit** paths they name — `README.md`, `PROJECT.md`,
  `AGENTS.md`, `setup.sh`, `.env.example`, `consumers/`, `docs/`, and any other path
  listed in `process/KIT-MANIFEST` — with `git add -f -- <those paths>` (not a blind `git add -A`,
  which would take your own files too), a role-prefixed subject, and a push. Delete a shipped file
  instead if you do not want it. `kit-init` now refuses, writing nothing, while a shipped path is on
  disk but not committed — ignored ones included — and prints the exact command; its recipe's first
  commit now commits the kit as unzipped.

  Verify: awk '!/^#/ && NF >= 2 { print $2 }' process/KIT-MANIFEST | while IFS= read -r p; do [ -e "$p" ] || continue; git ls-files --error-unmatch -- "$p" >/dev/null 2>&1 || { echo "not committed: $p"; exit 1; }; done

- **Kit feedback is now recorded by default — decide whether you want that.** `PROJECT.md` gains
  § The kit, upstream: copy it into yours and choose its `kit-feedback:` line. `auto` (the default,
  and how a `PROJECT.md` with no such line is read) has seats record kit findings in
  `process/KIT-FEEDBACK.md` at the moments `process/MANUAL.md` § Kit feedback names; `manual` is
  today's behaviour (written on request); `off` suits a project whose findings are not meant for the
  kit. Then fill *Feedback is sent to* and *Kit updates reach this project by*, where "nobody" is a
  legal answer. **Nothing is ever sent automatically.**

- **A wave run may have dropped issues — green or halted — so check your past run reports.** Until
  this release, when a leg's `agent()` call THREW inside `.claude/workflows/wave-runner.js` (the
  runtime does this once the turn's token budget ceiling is reached, and on a call it refuses), the
  issue vanished from the results and the wave was judged on the rest; a wave whose issues all
  vanished passed. **To check a past run:** compare the issue ids you dispatched with the ids in its
  returned `results` — an id missing from a wave that ran was dropped, and its work may be
  half-done: look for its branch, its board folder and any landing commit on the trunk before
  re-dispatching it. (Issues of a wave the run never started are unrun, not dropped.)
  `git log --oneline --grep '→ qa_complete'` lists what reached QA-complete; a dispatched id with no
  match is a question to check, not proof of a drop — `LAND_READY`, parked and failed issues are
  legitimately absent. For `.claude/workflows/tranche-runner.js`, a run that ENDED IN AN ERROR
  instead of a result lost every outcome it had recorded, landings included: reconcile it against
  the trunk rather than the report.
- **The runners have another RUN-OUTCOME member, `LEG_ABORTED`.** Anything that reads the runners'
  outcomes must accept it: a leg's call threw, or a Dev leg returned no valid status (see Changed),
  before the issue reached an outcome — **state unknown, not failed** — and the run halts. Each such
  record carries `error` naming the leg. If you carry edited copies of the runners, port: the `leg()`
  wrapper and `await leg(` at every `agent()` call; `devAnswered` / `devReturnedNothing` at every Dev
  call; in the wave runner, the per-thunk catch, the null-to-`LEG_ABORTED` mapping in
  place of `.filter(Boolean)`, the re-throw of an unmarked error, and `waveOk(rs, dispatched)`; in
  the tranche runner, the loop body's `try/catch`.

- **If you carry edited copies of the runners, port `precondition_failure` WITH its routing — or do
  not take the new review instruction** (the one exception to the `qa.md` merge above). `.claude/roles/qa.md` and `process/MANUAL.md` step 6 now tell
  a reviewer who cannot form a verdict to set `precondition_failure` and omit `verdict`. An edited
  runner without the change sets no `additionalProperties`, so a reviewer can send
  `precondition_failure` beside an invented PASS and the old runner LANDS it on a gate that never ran.
  Port all of it: the `precondition_failure` property in `QA_SCHEMA` and `PARK_SCHEMA`, `verdict` out of
  both `required` lists, `preconditionFailed` / `formedVerdict`, and every review decision routed
  through `formedVerdict`.

- **`scripts/verify.sh` exits `3` — not `1` — when nothing failed but a gate could not run.** A
  gate whose command never started (a missing interpreter, an uninstalled dependency — exit 126 or
  127) was counted `could not run` in the summary but made the runner exit `1`, the same as a real
  failure. Now: `0` green, `1` at least one gate **failed** (it still wins when both happen), `2`
  the runner refused its table, **`3` nothing failed and at least one gate could not run.**
  **Action required only if something of yours tests the status for exactly `1`** (for example
  `[ $? -eq 1 ]`, or a `case` with `1)` as its only red arm): add `3` as a red that means "fix the
  environment", or treat any non-zero as red. `if ./scripts/verify.sh`, `|| exit`, `set -e` and CI
  steps need nothing. **If you run your own gate runner instead of the kit's** (you implemented
  `contracts/verify-gate.md` yourself), § 5 now asks it to give the two reds different non-zero
  statuses; until it does, `finish-pr.sh` still reads its summary line for an exit `1`, as before.
  `finish-pr.sh` and `release.sh` now say **COULD NOT RUN** instead of FAILED when the gate exits `3`.

- **The one-gate `scripts/verify.sh` that `kit-init --gate-command` writes now exits with the
  frame's statuses, not its gate's.** It used to `exit "$GATE_RC"`: a gate that could not start
  printed `FAIL` and exited 126/127, and a gate that fails with its own `2` or `3` reached
  `finish-pr.sh` as "refused" or **"COULD NOT RUN — nothing was measured"** — still refused, but
  with a false diagnosis. **Do you have it?** Your `scripts/verify.sh` says `GENERATED by
  kit-init.sh` near the top (`grep -n 'GENERATED by kit-init.sh' scripts/verify.sh`). A project that
  kept the kit's full frame (a `GATES=(` table) is not affected. **Action required if you have it:**
  either adopt the full frame (the kit's `scripts/verify.sh`) and declare your gate in its `GATES`
  table, or replace the file's last two lines — the `if … PASS … else … FAIL … fi` line and
  `exit "$GATE_RC"` — with the mapping from a freshly generated one: `0` → exit 0 (`PASS`),
  `126`/`127` → exit 3 (`UNRUNNABLE`), anything else → exit 1 (`FAIL`, keeping `rc=<code>` in the
  line), followed by the count line `gates declared: 1 · ran: … · passed: … · failed: … · could not
  run: … · skipped: 0`. The quickest way to get the exact text is to run `kit-init.sh --gate-command`
  in a scratch unpack of this version with `scripts/verify.sh` deleted before its first commit, and
  copy its tail.

  Verify: [ ! -f scripts/verify.sh ] || ! grep -q 'exit "\$GATE_RC"' scripts/verify.sh

- **A branch no longer judges itself: the trunk's `scripts/verify.sh` gates any branch that changes it.** `finish-pr.sh` ran
  the branch's own runner, so a branch could weaken or delete the gate that judged it and land green. Now the trunk's copy
  runs against the branch's tree (QA's review gate likewise, `qa.md` step 3) and the run says so. **If a branch legitimately
  changes `verify.sh`:** it must pass the trunk's current gate; the change governs the NEXT landing. To tighten a gate the
  trunk cannot yet pass, land the gate change on its own first. A killed run may leave `scripts/.verify-trunk.*`; delete it.

- **`process/templates/CORPUS.skeleton.md` and `DECISIONS.skeleton.md` are removed**; the shipped `requirements/CORPUS.md` and
  `requirements/DECISIONS.md` are the shape of record, filled in place. Your registers are unaffected, but the rules only the
  skeletons carried now live in the shipped register (§ The THIRD state — WITHDRAWN; conversation-sourced provenance; the
  execution obligations; the anchor stamp): compare yours with it and take what you lack. In a register with no entries yet,
  write ids in prose as `D-NN` — the drift report reads a literal id in an entry-less register as a drifted shape.

- **If you set `KWT_REMOTE` or `RELEASE_REMOTE` in `.env`, it was never read.** Only the notification scripts read `.env`; the
  board and release scripts take these from the environment. Export them in your shell. `.env.example` now says so.

- **`finish-pr.sh` now runs only as the trunk's committed copy.** A copy that differs from
  `<remote>/<trunk>:scripts/finish-pr.sh` — a branch's own, or a local edit — refuses before anything
  moves, with no override. The ordinary landing is unchanged, except from a branch forked before the trunk's `finish-pr.sh` last changed,
  which is refused from its own checkout as well. **Such a branch, or one that changes `finish-pr.sh`,
  lands from the main checkout on the trunk**, gating the branch's checkout with `--worktree <path>`.
  **If you edited your `finish-pr.sh` without committing it to the trunk,** land that edit first (by hand, or through a reviewed branch that the trunk's copy lands);
  until then every landing refuses.

- **The archive sweep threshold has one seam.** `scripts/config.sh` now declares
  `QA_COMPLETE_THRESHOLD` (kit default 10), and `check-board.sh` arm (b) reads it from there
  instead of a hard-coded 10; the adapter's "archive sweep threshold" row now points at
  `config.sh` instead of asking for a number. **What to do:** if your adapter already states a
  number for this row, move it into `scripts/config.sh` (`QA_COMPLETE_THRESHOLD="${QA_COMPLETE_THRESHOLD:-<your number>}"`)
  and change the adapter row to say so — it was silently ignored before this release.

## [0.6.0] — 2026-09-18

### Action required

- **If you run more than one agent session at a time, add one line to
  `process/LOCAL-PROCEDURES.md` — and it is the one obligation that may NOT live in a prompt.**

  **The finding.** An agent session that is *prompted* — it advances one burst per message and then
  stops — **cannot send anything while idle**, because sending is an act. So it cannot report the
  one state you need from it: that it has stopped. Two such sessions that agree to keep each other
  informed go quiet together, and **the silence is indistinguishable from work.**

  **And the part that decides where the fix goes.** An obligation delivered only in a session's
  opening instructions **is a conversation citing itself.** It binds the session that heard it and
  **evaporates at the next restart** — the successor inherits your queue, your board and your whole
  repository, and does not inherit the prompt. Measured on one pair across one restart boundary:
  eight unprompted progress notes before, **none** after, from a successor that was landing work,
  bouncing reviews and closing board asymmetries the entire time. It simply never knew it owed
  anyone a note, and nothing in the repository told it.

  **What to do — it is one copy-paste, and `SEED.md` step 8 now carries it for new projects:**

  ```markdown
  ## Standing obligations — these bind EVERY session, including one nobody briefed

  - **If you are working a queue while anyone else waits on you, write a one-line progress note
    at every job boundary and at least every `<interval>` — into `<the shared log or channel>`.**
    A note is not a question and it does not pause your work. You cannot be asked for it: an idle
    session cannot send anything, so silence from you is indistinguishable from work.
  ```

  Fill the two blanks with your own interval and your own destination. **It belongs in
  `LOCAL-PROCEDURES.md` rather than anywhere else** because that file is already on your
  session-start read order, which is the only property that matters here.

  **Skip it honestly if it does not apply.** A project where no session ever waits on another does
  not need the line and adding it is ceremony. **A project that runs sessions in parallel and skips
  it will not find out until a restart**, which is the expensive way to learn it.

  **The spawner's side is doctrine, not an action** —
  [`doctrine/subagent-control.md`](doctrine/subagent-control.md) § A.15: only the spawner has a
  clock (and the act that ends the run **retires** what it armed); notes come from inside the work;
  age is read from artifacts and **never asked**; overdue has a named act and a named owner; pause
  and done are **files**, so a human who cannot see the sessions can still stop them. Scoped to
  **prompted** workers on purpose — a fleet of autonomous loops does not need the first item, so
  the intervals are a setting with a default and never doctrine. Pointers from
  [`contracts/liveness-watchdog.md`](contracts/liveness-watchdog.md) § 2 and
  `.claude/roles/orchestrator.md`'s conductor's belt.

- **Your PRDs' § Decision Log becomes a CITATION LIST, and a dangling `D-NN` citation now REDDENS
  `check-board.sh` — which your release gate reads.** Two things changed together.

  **1. Where a decision lives is now decidable — the fork/fact split.** A **fork** (two defensible
  answers existed and one was chosen) is a `D-NN` entry in `requirements/DECISIONS.md`. A **fact**
  (what the product does changed; there was no fork) amends the PRD. The one-question diagnostic:
  *could a competent stranger, reading only the PRD, arrive at a different answer and be reasonable?*
  Yes → fork. No → fact. Where a fork **constrains** a requirement it gets both — the ruling in the
  register, the PRD **citing the id** — and **never the text in both places**, because the second copy
  is the one that drifts. The rule is stated once, in
  [`templates/DECISIONS.skeleton.md`](../requirements/DECISIONS.md) § *Which decisions live HERE*;
  `MANUAL.md` § Execution discipline item 6, `.claude/roles/pm.md`, `.claude/templates/PRD.template.md`,
  `.claude/templates/ISSUE.template.md` and `requirements/README.md` point at it rather than restate it.

  **2. Citations are now checked.** `check-board.sh` gains arm **`[l]`** — `contracts/drift-report.md`
  § 2's declared-reference-integrity invariant. It reports two findings separately: a citation that
  resolves to **no entry**, and a citation of a **retired** id. **It DECIDES the verdict** (it is not
  advisory and carries no `reports only` token), so a dangling citation holds a release gate shut
  wherever your ritual matches the board verdict. That consequence was chosen deliberately: an advisory
  finding is something a seat must decide whether to chase on every run, and a decision-to-chase is a
  cost paid forever, where a deciding check is answered once and then quiet.

  **WHAT YOU MUST DO — and the good news is that nothing forces it on a timetable.**

  - **If your PRDs' Decision Logs are empty, you owe nothing.** Start citing when you next rule.
  - **If a Decision Log holds entries, migrate it — per entry, by hand.** Apply the diagnostic to each:
    promote a **fork** to a `D-NN` in `requirements/DECISIONS.md` and replace the entry with a
    citation; leave a **fact** as an amendment to the PRD body and delete the log line. **This cannot
    be scripted** — the diagnostic is the whole point, and no instrument can apply it.
  - **Migration is NOT gate-forced.** Arm `[l]` finds **dangling** citations, never un-promoted
    entries, so an unmigrated project is not reddened — it is simply not yet getting the benefit. The
    only way to go red is to *write* a citation whose id does not exist or has been retired.
  - **The citation marker is `[decision: D-NN]`, and it is format law.** It is **anchored** on purpose:
    a bare `D-NN` cannot be told apart from prose *about* a ruling, so a card discussing a retired id
    would be misread as citing it. Only text carrying the marker is read as a citation.
  - **If you cite the register from somewhere other than a PRD or an issue card, declare it.** Arm
    `[l]` reads `CITATION_SURFACES` at the top of `check-board.sh` — a declared list, not a tree walk.
    Each record is `<dir>|<filename pattern>|<what it is>`, resolved with `find` rather than a shell
    glob — without `globstar` a `progress/**/*.md` glob collapses to one level and silently misses
    every subtask card while still reporting the surface covered. It ships with two records:
    `requirements|PRD-*.md` and `progress|*.md`. A surface you do not declare is not
    checked; a declared one that is absent SKIPS with its reason rather than passing.
  - **`scripts/` is deliberately not a surface** and you should not add it: scripts carry ids in
    comments and test fixtures, which are mentions rather than citations.

- **If you run a DURATION watchdog, the run that armed it must now retire it — and if your close
  ritual is a list of handles, check whether it can.** `process/contracts/liveness-watchdog.md`
  § 2 armed a duration watchdog
  at launch and **said nothing anywhere about the end of that run**; the word *disarmed* appeared
  in the sheet only in § 1a's ABSENCE column, where it is correct by design. § 2 now carries the
  paired invariant, § 1a a `retired` row, § 3 a refusal, and § 5 the enumeration on both sides of
  the interface. `MANUAL.md` § Execution discipline item 4(i) gains the matching clause.

  **This binds the DURATION half only.** The ABSENCE watchdog is still *armed once, and never
  disarmed* — its subject is the project, which has no end, so it has no ending act to be retired
  by. Nothing about the absence half changed.

  **The failure this closes is not forgetfulness — it is shape.** A close ritual is normally a list
  of handles: pids, session directories, process names. **A scheduled wake-up has none of those**,
  so it was never eligible for a list of that shape — which is why care with the list is not the
  fix, and enumerating what was armed is.
  Measured here: a coordinated run's own recurring wake-up fired eleven and a half minutes after
  that run's own close. That one was harmless. The previous run's strays were not — two samplers
  still running **six days** after its close, both pointed at deleted paths, one appending rows to
  a tracked file every five minutes, and clearing them became the next run's blocking precondition.

  **What you must do,** once, in your own tree:

  1. **Write down what a run of yours arms** — every watcher, sampler, alarm and **scheduled
     wake-up or timer**, each beside the act that retires it. That list is the fix; the rest is
     bookkeeping.
  2. **Make your close ritual walk that enumeration**, rather than the handles it happens to hold.
  3. **Confirm by reading the scheduler back.** If your close check is a process listing, it
     **cannot see a wake-up** — *nothing in `ps`* is a reading about processes, not an answer about
     arms. The read-back is the same gesture arming it already made.
  4. **Check for strays from runs you have already closed.** This is the one that costs something
     today: anything armed before you adopt this was never retired by anybody.

  **Walking an empty enumeration is a normal close and must complete without error.** A retirement
  step that failed on a run that armed nothing would make every clean close look broken, which is
  how a step gets skipped.

  **We have not measured what this costs you.** The chore is listed here because the kit's own
  MAJOR rule places a changed contract invariant under Action required, not because anyone has sized
  it against a real adopter tree. If your runs arm nothing but processes you already kill by name,
  step 1 is the whole of it.

#### Action required

- **Wire § A.5 into your two role documents, one line each — 0.5.0 told you that you did not have to,
  and that was wrong.** The reasoning then was that your reviewers *inherit* § A.5 by reading the
  sheet their checklist already points at. **That is the exact defect § A.5 itself names in
  *Disclosure elsewhere is not scope*: a rule stated somewhere the reader does not open while acting
  is not wired.** The kit's own `.claude/roles/dev.md` (*Definition of Done*) and
  `.claude/roles/qa.md` (cross-cut checks) now carry that line; if you took those files on day one
  and have edited them since, copy the two bullets across by hand — they are additions, and they
  change no bullet you already have.

- **`process/doctrine/generality.md` § C — the sheet's own stated evidence base was wrong, and is
  corrected.** § C exists so a reader can weigh how well-supported the four questions in § A are, and
  it said the CONTENT half was **n=1**: *"The second consumer did not produce a request before its
  run ended."* **Both halves of that were false.** Both consumers produced exactly one request each,
  and the population is **two**. The two land on **different surfaces** — one a deterministic defect
  in an initializer, the other a contradiction between two steps of a role handoff — which is what
  makes them a genuine cross-consumer population rather than two instances of one complaint.

  **What the correction does NOT claim, and this matters more than the number.** n=2 does **not**
  make the four questions *measured*, and § C still says they are **reasoned**. Two requests on two
  different surfaces are a *population*, not a *reversal*: no question has yet had to separate two
  consumers who disagree, so A.2's flip-flop test remains untested — for that the two consumers must
  meet the **same** surface and resolve it differently, which these two do not. Replacing an
  overclaim with a different overclaim would be the same defect the correction is fixing.

  **To do: nothing** — no rule in § A changed, only the statement of how well-supported they are. If
  you have quoted § C's *n=1* anywhere in your own process notes as a reason to discount the sheet,
  that reason no longer holds; the sheet's evidence base is thin, which it still says, but it is not
  as thin as it said.

## [0.5.0] — 2026-09-15

### Action required

- **If a board move ever told you a commit was not on the trunk and advised a cherry-pick, check
  your trunk for a duplicate.** The kanban worktree's landing assertion read the sha it held
  *before* the push, and a push retry rebases — so on every won race the operation that SUCCEEDED
  was the same operation that orphaned the sha being asserted on. The result was **the push failure
  recovery text, which must name the commit that actually landed**, naming one that had been
  replaced: a landing that worked reported as a failure, with a remedy that produces a second copy
  of the same work. The assertion now reads the post-push HEAD, and tells a rebase apart from a
  genuine orphan. **What you must do:** if you followed that advice, `git log --oneline` your trunk
  around that date and drop the duplicate.

- **If you deleted `scripts/notify*` as unused, check whether `stall.sh` went with it.** The
  `DELETE-IF-UNUSED` glob was written as `scripts/notify*`, which matched the whole directory —
  including `notify/stall.sh`, which is **not** a notification channel but the liveness control that
  notices when a board has gone quiet. An adopter who ships no notifications was therefore told, by a
  glob, to **delete if unused — see that row below**, and would have taken the watchdog with the
  adapters. The glob now names the channel adapters only, and `stall.sh` has its own
  **Liveness (KIT)** category. **What you must do:** if `scripts/notify/` is gone from your tree,
  restore `stall.sh` from the zip.

- **The board gains a `progress/declined/` column, and your tree does not have it yet.**
  `declined/` is where a card that was **considered and refused** lives, with the reasoning
  that refused it. A refusal previously had nowhere to go: left in `todo/` it misrepresents
  itself as pending work, and deleted it takes its reasoning with it, so the next person to
  propose the same thing starts from zero and the refutation is paid for twice.

  **Do this once, in your own tree:**

  ```sh
  mkdir -p progress/declined
  touch progress/declined/.gitkeep
  git add progress/declined/.gitkeep
  git commit -m "[PM] Add the progress/declined/ board column"
  ```

  **Until you do, `./setup.sh` warns and names that command**, and a
  `./scripts/move-issue.sh <ID> declined` is the only thing that actually fails. Nothing else
  in your board changes, and no existing card moves.

  **What comes with it, once the directory exists:**

  - **`./scripts/move-issue.sh <ID> declined --role PM --note "…"` is a legal move, and the
    `--note` is REQUIRED there** — exactly as it already is for `blocked/`. *A decline with no
    recorded why is a deletion with extra steps.* The note should carry the **reasoning**, not
    the verdict, so the next person proposing the same thing meets the argument.
  - **`declined/` is terminal and is NOT swept.** `archive.sh` does not touch it. The sweep
    exists to keep the *active* board shallow; this column's whole value is being browsable.
  - **`check-board.sh` gains arm `[k]`, a COUNT of the column and only a count.** It has no
    threshold, it never sets `drift`, and accumulating declined cards can never turn a green
    board red — a recorded refusal is not work left undone. Arm `[a]` **does** read the column
    for folder-vs-Activity drift, because "is this card where its own last Activity entry says
    it is" stays answerable about a refusal, and a hand-move is the one event no other check
    sees.
  - **`STATUS_FOLDERS` gains `declined` in both `check-board.sh` and `kit-init.sh`.** If you
    have local code that re-lists the status folders instead of deriving them from those
    constants, it is now short by one — `EXTRACTION.md` § 2.2 is the table of every shipped
    carrier and what each costs when it is missed.
  - **A fresh `kit-init.sh` creates the column for you.** This item is only for a board that
    already exists.
  - **The PM role owns it.** Killing an issue is PM's call, and PM's session-start board
    listing now includes it.

- **Your commit-msg hook has been letting tool co-author trailers through, and one deleted space
  was all it took.** Rule 2 required a non-alphanumeric character immediately before the tool
  marker. That is a *required character*, not a boundary assertion — so with the marker butted
  straight against the colon there was nothing for it to consume, and the trailer passed.
  Measured on the hook as it shipped, with a valid role-tagged subject so rule 1 could not mask
  the result: `Co-Authored-By: Claude <x@y>` was refused, and **`Co-Authored-By:Claude <x@y>` was
  accepted.**

  **Action required — two things, and the first one takes a minute.**

  1. **Check whether anything already landed through the hole.** The guard only ever
     *under*-refused, so nothing legitimate was ever blocked and no history is corrupt — but a
     trailer may be sitting in your log:

     ```sh
     git log --format='%b' | grep -iE '^[[:space:]]*co-authored-by:[^[:space:]]'
     ```

     That looks for the defeating shape specifically: a `Co-Authored-By:` with no space after the
     colon. Judge the hits yourself — a human contributor can legitimately write one.

  2. **If you have edited rule 2's matcher locally, re-apply the fix there.** The pre-marker
     context must be an *optional group*, so the colon itself can serve as the left boundary:

     ```
     ^[[:space:]]*co-authored-by:(.*[^[:alnum:]])?(${TOOL_TRAILER_MARKERS})([^[:alnum:]]|$)
     ```

     **Keep the trailing `([^[:alnum:]]|$)` required.** It is the only thing stopping the rule
     from refusing a human whose name merely *begins* with a marker's stem — `Claudia Ng` is
     accepted, and there is now a test case that keeps it that way.

- **The `using-superpowers` skill directory is now `using-skills`, and this SUPERSEDES what 0.2.0's
  notes told you.** That release said *"The `using-superpowers` skill directory keeps its name for
  now — renaming it breaks every path that cites it."* **That sentence described what 0.2.0 shipped
  and is left standing there unedited** — a released note is a record of what was true at that
  version, so the repair is this entry rather than a rewrite of history. The *"for now"* has
  expired.

  **Why the name changed:** it was the last place the upstream plugin's product name survived where
  nothing depended on it. The skill's own frontmatter says it *"establishes how to find and use
  skills"* — it is not about skills that are external — and every sibling directory is kebab-case,
  so `using-skills` parallels `using-git-worktrees` and keeps the naming uniform. **The upstream is
  still acknowledged**, unchanged, in `.claude/skills/README.md` § Provenance & licensing and in the
  `brainstorming` companion's page header: a skill whose origin nobody can name is a skill nobody
  can safely update.

  **Do this only if something in YOUR tree names the old path.** The shipped tree is already
  consistent — `.claude/roles/dev.md` and `.claude/skills/README.md` were re-pointed in the same
  change. What is yours to re-point is anything you wrote:

  ```sh
  grep -rn 'using-superpowers' . --exclude-dir=.git
  ```

  Any hit is a path you own — a plan document, a role doc you adapted, a script, a note. Rewrite it
  to `using-skills`. **If that grep is silent, there is nothing to do.**

  **One thing that is NOT a stale path and must not be rewritten:** `~/.config/superpowers/worktrees/`
  in `using-git-worktrees` § Directory Selection is an **external tool's real directory**, which the
  skills *adopt* where it already exists rather than create. Renaming it would send a correct
  instruction looking for a directory nothing makes. The grep above will not show it as a
  `using-superpowers` hit, but a wider search for the word will, and that is the one to leave alone.

  **The self-test now gates this.** The case that refuses the upstream product name where nothing
  depends on it carried a literal carve-out for the old directory name; that carve-out is deleted,
  so the old name re-appearing anywhere in the shipped agent surface is now a FAIL rather than an
  allowance.

## [0.4.0] — 2026-09-08

### Action required

- **Action required if you have ever run `kit-init --roles`: your `move-issue.sh --help` has been
  lying to you, and the fix is a re-copy.** The usage header named the role set literally, written
  **space-padded** — `<R> = PM | Dev | QA | …` — while the `--role` arm that enforces it held the
  same list unpadded. `kit-init --roles` finds the places to rewrite by matching the unpadded
  spelling, so it stamped the enforcement and **could not see the header**. On every project that
  narrowed its role set, the board mover advertised roles it then refused:

  ```
  $ ./scripts/move-issue.sh --help
    <R> = PM | Dev | QA | Refactorer | UIDesigner | Orchestrator | Architect
  $ ./scripts/move-issue.sh XYZ-001 qa_complete --role UIDesigner --note x
  Error: --role must be PM|Dev|QA|Architect (got 'UIDesigner')
  ```

  **Nothing in your repository is broken and no board state is wrong** — the enforcement was always
  the correct list, so nothing illegal ever got through. What was wrong is the one place an operator
  looks to find out what is legal. **To fix it, re-copy `scripts/move-issue.sh` and
  `scripts/lib/role-set.sh` together** (the header now expands a token using a new `kit_role_display`
  in that library, so the two travel as a pair). You do **not** re-run `kit-init`, and you should
  not: the header no longer carries a copy to stamp, which is the point of the change. After the
  re-copy, `--help` reads your `ROLE_PREFIXES` at print time and cannot disagree with your hook
  again.

  **If you cannot re-copy right now:** your `--role` arm is authoritative, and
  `grep 'ROLE_PREFIXES=' scripts/githooks/commit-msg` is the honest answer to *which roles are
  legal here*.

- **Action required: your `PROJECT.md` liveness row becomes two, and `N/A` is no longer a legal
  answer to one of them.** The liveness ritual was one thing scoped by duration — *any run expected
  to outlast a human's attention* — so a project with no long runs could read that honestly and
  declare the whole thing not applicable. One did. **What then went wrong was not a run hanging; it
  was work stopping, three times, with nobody watching.** So the contract now names two rituals:
  **duration** (is this long run alive?), which you may legitimately mark N/A, and **absence** (has
  work stopped moving?), which no project can. Fill both rows. The absence signal is the **newest
  commit across every head on your remote** — not `HEAD`, which is one branch in one worktree and
  reported *697 minutes since anything moved* in a project where the true answer was one minute. And
  it needs **a reader that is not the party being watched**: `scripts/notify/stall.sh` ships as the
  smallest one, opt-in, with no default threshold — the threshold belongs to your run's declared
  cadence, and an alarm on a borrowed number gets muted, which is worse than none because it reads
  as armed.

- **Action required if you publish without a build: declare what ships.** `scripts/release.sh` has a
  new `SHIP_MANIFEST` seam — a file of `<sha256>  <path>` lines naming what your project intends to
  hand out — and a new preflight gate (g) that checks it before anything is written. **If
  `RELEASE_PUBLISH` is true and you have no `BUILD_COMMAND`, the cut now refuses until the seam is
  set.** That combination used to mean the only thing the ritual could publish was your repository,
  and a repository built by this process contains `progress/` — the board, the review notes, the
  running log, all written to be candid. Start with `./scripts/release.sh --approve-shipped`, which
  drafts a manifest from every tracked file and tells you to delete what must not leave; then set the
  seam. **With no build, the manifest becomes the build**: the publish step tars exactly those paths
  out of the tag. If you have a `BUILD_COMMAND`, your artifact glob is already an allowlist and
  nothing changes — but declare the seam and gate (g) will check it. The version bump is normalised
  out of the hashes using the bump's own expression, so bumping a file you ship does not wedge the
  cut; `--approve-shipped` re-records after you have read the diffs it prints.

- **Action required (maintainers of the kit itself, not adopters): a release cut now takes about
  twice as long — roughly 7 minutes instead of 3.5.** `scripts/release-kit.sh` gained a second
  acceptance arm that takes the built zip through day one with the kit's own tools and then runs the
  self-test on the result, comparing it case-for-case against the run on the unadopted tree. This is
  why the two entries above exist: until now every green the kit recorded was measured on a tree in
  a state the kit tells you not to remain in, so a defect that only appears after day one could not
  be seen from here. **Nothing changes for a project running the kit** — `release-kit.sh` does not
  ship, and your own `scripts/release.sh` is untouched.

- **Action required — `scripts/test/run.sh` and `process/KIT-MANIFEST` are now one unit.** The
  self-test REFUSES to start (exit 2) in a tree that has no `process/KIT-MANIFEST`, instead of
  running with a skip. If you re-copy `run.sh` from a new zip, copy the manifest across too; if you
  adopted before the manifest existed and take the new `run.sh` on its own, you will get a refusal
  that names all three ways this happens and what to do about each. The reason is not bookkeeping:
  the checks that ask about *the shipped population* derive that population from the manifest, so
  without it they would assert nothing and print a green while doing it.

- **The self-test would not START on a project that had finished day one. It does now.** SEED step 5
  tells you to REPLACE the `CLAUDE.md` bootstrap stub, and § *Day one is done when* requires that
  neither root document still carry the `BOOTSTRAP-SCAFFOLDING` line — while `scripts/test/run.sh`
  read that line out of your `CLAUDE.md` to build its own fixture, with no fallback. Doing day one
  correctly was therefore the thing that killed the harness: it exited before running a single case,
  with `FIXTURE: could not read the scaffolding sentinel out of CLAUDE.md.` The constant is now
  declared in the harness and derived from nothing in your tree. **Action required: re-copy
  `scripts/test/run.sh` — and `scripts/check-board.sh` with it, for the reason the next entry gives —
  then run it.** You have almost certainly never seen it run on your own tree,
  and it may be red there — the kit's own baseline was measured on an unadopted blank, which is a
  state you were told not to remain in. What it reports on your tree is worth sending back through
  `process/KIT-FEEDBACK.md`.

- **The graduation arm now matches the sentinel's WHOLE line, not the token inside it.**
  `check-board.sh`'s `[g] REPLACE` check asked whether `CLAUDE.md` or `README.md` *contained* the
  string `BOOTSTRAP-SCAFFOLDING`. A document that merely **described** the sentinel satisfied that —
  a backticked mention in your adapter, or a template that grew one — and the arm then reported
  *still scaffolding* against a correctly replaced file, with nothing you could delete to clear it
  except the sentence. It now requires a line equal to the whole shipped comment. Two consequences,
  both intended: writing about the sentinel no longer trips the arm, and a stub whose sentinel line
  was **edited** rather than replaced now clears — editing a REPLACE-class file was never legal, and
  the arm was punishing the wrong readers for it. **Action required: re-copy `scripts/check-board.sh`
  and `scripts/test/run.sh` TOGETHER.** The two are coupled by this change and the harness proves it:
  one of its cases asserts that `check-board.sh` probes for exactly the line the harness declares, so
  a tree that took the new harness and kept the old drift report goes red there — correctly, and
  bewilderingly if you did not know the two moved as one.

- **New: `process/KIT-FEEDBACK.md`, the one document that flows back to whoever gave you this kit.**
  Copy `process/templates/KIT-FEEDBACK.skeleton.md` to `process/KIT-FEEDBACK.md` and leave it empty —
  it is now part of "day one is done when". **Action required for existing adopters:** create it now.
  You have already had the findings worth sending; write down the ones you can still reconstruct, and
  catch the rest as they happen. What the kit most needs is what you can only learn by RUNNING it — a
  script that died, a rule that could not be obeyed on your stack, a tool that reported clean over
  something it could not see. Those are invisible to the kit's own audits, which read rather than run.
  When you send a snapshot, **record the channel by name** in the divider; the rule says why.

- **`scripts/check-board.sh` gains a new arm `[j]`: downtime-queue claim drift.** If you keep a
  `dev/downtime-queue.md`, mark a row `open (claimed by <PREFIX>-NNN)` when you mint the issue —
  the arm then tells you when such a row is still open after its issue has landed. **Informational;
  it never changes the verdict or the exit status.** Without the claim marker there is no join and a
  stale row is indistinguishable from a live one. **Action required only if you want the check:**
  re-copy `check-board.sh` and start writing the claim marker. No queue file means the arm skips and
  says so.

- **`.claude/skills/safety-net-check/` told you to commit characterization tests straight to the
  trunk.** Where your adapter declares the test tree as a code path — the normal case — that
  contradicts the code-vs-metadata rule and asks a Refactorer to bypass your landing gate. The step
  now says to LAND them before the refactor branch exists, by whatever route your code paths require.
  **Action required if you followed it:** nothing to undo, but check whether any characterization
  test reached your trunk without passing your gate.

- **The refactor baseline tag now carries a UTC instant, not a date.** `refactor-baseline-<YYYY-MM-DD>`
  collides on the second refactor of the same day: `git tag` refuses and the run continues **with no
  revert point** — so the case with no safety net was exactly the case where two refactors were in
  flight. **Action required if you have a `refactor-baseline-<date>` tag:** it is fine, but a second
  refactor today would not have created one. Re-copy the skill, the Refactorer role doc and
  `REFACTOR.template.md`, which all named the old form.

- **`.claude/skills/writing-plans/` — an earlier [Unreleased] build named the wrong execution skill.**
  Its "Inline Execution" option was changed to `subagent-driven-development`, which made it identical
  to option 1. Reverted: option 2 is `executing-plans`, as the same file states six lines below.
  **Action required if you took the earlier build:** re-copy the skill.

  **And the confusion behind it is fixed at its source.** The two skills' `description:` lines
  described DIFFERENT AXES and so read as contradicting each other: `executing-plans` said "in a
  separate session", meaning the plan was authored elsewhere — the tasks run INLINE, here; and
  `subagent-driven-development` said "in the current session", meaning you orchestrate from here
  while each task goes to a fresh subagent. Both now say which they mean and name the other as the
  alternative. **Re-copy both skills and `.claude/skills/README.md`**, which carried the same
  ambiguity. No behaviour changed — the routing was always right; only the summaries were unclear.

- **`.claude/workflows/wave-runner.js` would have thrown on every run.** The per-issue key guard added
  in this same [Unreleased] section was copied from `tranche-runner.js` and omitted the three
  wave-only fields — `worktreeMode`, `phase`, `restartNote` — that this runner reads and that its own
  description advertises. **Action required if you took the earlier [Unreleased] build:** re-copy
  `.claude/workflows/wave-runner.js`. Any wave dispatch passing those fields refused before starting.

- **Both workflow runners now refuse an unrecognised per-issue key.** `depends_on` was already
  defaulted, but a caller who wrote `depends_ons` would have got a **silent solo run** — a broken
  dependency chain being exactly what the field prevents. **Action required if you script these
  runners:** a misspelled per-issue key now throws by name before any agent starts. That is
  deliberate; correct the key rather than removing it. The arg contract also now marks per-issue
  keys with `?`, so you can see which are optional — previously only the top-level keys were marked.

- **`dev/downtime-queue.md` gains a claim marker.** The Status vocabulary now reads
  `open / open (claimed by <PREFIX>-NNN) / STRUCK — …`. Write the claim when the item is minted onto
  the board, not at landing — it is the only link between the queue and the board. **Action required
  if you keep a downtime queue:** your existing `open` rows carry no claim, so nothing can tell a
  stale row from a live one; one pass measuring each row's subject against the trunk is the only way
  to reconcile them once. The file now also states what the marker cannot see, and warns that
  counting with `grep -c "| open |"` under-reported one adopter's queue by 8 rows of 37.

- **`.claude/skills/using-git-worktrees/` — the ignore check tested the wrong directory.** It ran
  `git check-ignore -q .worktrees || git check-ignore -q worktrees`: two hard-coded names, ORed. Where
  `.worktrees/` is ignored and the directory actually chosen is `worktrees/`, it short-circuits on the
  first and reports the second safe. **Action required if you vendored this skill:** re-copy it. The
  check now tests the directory § Directory Selection chose. If you have been running with a
  `worktrees/` directory, confirm it is in your `.gitignore`.

- **`.claude/workflows/wave-runner.js` told a Refactorer to commit as `[Dev]`.** On the docs path the
  brief hard-coded a `[Dev]`-prefixed subject while the role was derived and used everywhere else in
  the same brief. **Action required if you run wave-runner with `issue.role: "Refactorer"`:** re-copy
  the file; commits from those runs carry the wrong attribution and your commit-msg hook accepted them.

- **`.claude/workflows/tranche-runner.js`'s park brief named a verdict its schema rejects.** The park-QA
  fail bullet was labelled bare `FAIL`; the enum is `PASS` / `PASS_AC_CORRECTED` / `FAIL_AC` /
  `FAIL_REGRESSION`. Same defect as the QA-prompt bullet in the same file, in the other
  prompt. **Re-copy the file if you run park legs.**

- **`process/templates/CORPUS.skeleton.md` and `DECISIONS.skeleton.md` rendered their instructions as
  body text.** Both embedded a literal `<!-- KIT-CLASS: … -->` inside an HTML comment; comments do not
  nest, so the inner `-->` closed the block early and roughly eighteen lines appeared above the heading.
  **Action required if you copied either skeleton:** open your `requirements/CORPUS.md` and
  `requirements/DECISIONS.md` and delete any stray instruction text above the `#` heading.

- **`.claude/templates/SUBTASK.template.md` declared the wrong landing directory.** It said its links
  are relative to `progress/todo/`; subtask cards land in `progress/subtasks/<PREFIX>-NNN/<status>/`.
  The links themselves were always right — only the declaration was wrong — so nothing you generated is
  broken. Re-copy the template if you have vendored it.

- **`archive-progress.sh`'s dry run no longer writes anything.** Its DEFAULT mode (no `--apply`)
  created `progress/history/INDEX.md` when that file was absent, then closed by printing
  *"(dry run — no changes made. Re-run with `--apply` to rewrite the files.)"*. **Action required if you have ever run it without `--apply`
  on a board with no rotation index:** you may have an empty `INDEX.md` you did not ask for. It is
  harmless — the header is what `--apply` would have written — but if you would rather it were not
  there, delete it. The dry run now names the file it would create instead of creating it.

- **`.claude/workflows/tranche-runner.js` told the QA agent to return a verdict its own schema
  rejects.** The fail branch said `return verdict=FAIL`; the enum is `PASS` / `PASS_AC_CORRECTED` /
  `FAIL_AC` / `FAIL_REGRESSION`. **Action required if you run this workflow:** a QA leg that failed
  an issue could error at the structured-output call rather than reporting the failure. Re-copy the
  file. The instruction is now derived from the enum, so the two cannot part again.

- **`PROJECT.md` gains a `Build order` section — and shipped role docs have been pointing at it all
  along.** `pm.md` prioritises *"against the build order in PROJECT.md"*, and `dev.md` and
  `orchestrator.md` name it as project context; the sheet had no such section. The opening line *"not the
  roadmap"* is true of that **paragraph** and was read as true of the **file**. **Action required:
  write one or two lines in the new section** — what is in scope now, and what is deliberately not
  yet. *If your project genuinely has no ordering yet, write that sentence rather than leaving it
  blank: a blank reads as unanswered, a sentence reads as answered.* Nothing breaks if you skip it,
  but the PM hat's prioritisation step has nothing to read.

- **An option you forgot to give a value to now refuses, instead of silently doing nothing.**
  `--note`, `--role`, `--trunk`, `--prefix` and every other value-taking option: given
  as the last word with no value, these used to **exit 1 with no output at all** — the script died
  on `shift 2` under `set -e` before it could say anything. They now exit **2** and name the option.
  **`notify.sh` was the sharp one:** `notify.sh attention --message` took `--message` as the message
  **body**, sent a notification reading `--message`, and reported success. It now refuses a
  positional beginning with `-`. **`consumers/update_vendored.sh` had no unknown-option arm at all**
  and now has one. **Action required if a wrapper, alias or CI step calls these scripts:** an
  invocation that used to fail quietly (or, for `notify.sh`, appear to succeed) now exits 2 and says
  why. If anything of yours depended on the old silence, it will start failing loudly — which is the
  point, but check it. Nothing changes for a correct invocation.

- **`--role` now checks against the role set your hook declares, read at the moment you run it.**
  Both `scripts/move-issue.sh` and `scripts/subtask.sh` validated `--role` against a list written
  into the script and rewritten once, by `kit-init.sh --roles`. Their `--help` already read your hook
  directly, so the two halves had different authorities: **on a tree where the hook changed without
  the initializer — which upgrading file by file produces, because that list lived in a file an
  upgrade replaces — the usage text and the refusal message disagreed with each other**, and the
  check was wrong in the direction that costs you something. It accepted a role you had **removed**,
  which is the case the check exists to prevent: the board move happens, the commit-msg hook then
  refuses the commit, and the work is left uncommitted in the shared `.kanban-wt/` worktree, where
  the next board operation discards it.

  **ACTION REQUIRED — one check, and only if your hook and your tooling can disagree.**

  1. **If anything you automate passes a fixed `--role` value, confirm your hook still declares it.**
     Run `./scripts/move-issue.sh --help` and read the `<R> = ` line — that is your set, read from
     your hook. A role that is **not** on that line is now refused, where before it may have been
     accepted. This is the fix doing its job, but it can turn a silently-wrong script into a loudly
     failing one, which is worth finding on your terms rather than mid-move.
  2. **Nothing to change if your hook and your role set were already in step** — which is every tree
     that has only ever used `kit-init.sh --roles`.

  **And when the hook cannot be read, it now tells you.** The check falls back to a default stamped
  into the script for your project, still refuses a role that default does not contain, and prints
  one line to stderr saying the set it used is a fallback and **not** your project's declared set. It
  will not silently accept anything, and it will not silently present the kit's own list as yours.
  **If you parse stderr**, that `Note:` line is new and appears only on a tree whose
  `scripts/githooks/commit-msg` is unreadable.

- **`scripts/subtask.sh --help` was telling you the wrong roles — and on an unmodified kit it was
  telling you too FEW.** Its `move` usage line named three roles by hand. The `move` arm has always
  validated `--role` against **the whole set your project declares** in
  `scripts/githooks/commit-msg`, so on a stock kit the tool accepted seven and advertised three:
  nothing ever told you `--role Architect` was legal on a subtask, and it always was. If you ran
  `kit-init.sh --roles` to narrow your set, it went wrong the other way — the hand-typed line was
  written in a shape the initializer cannot rewrite, so it kept advertising a role your tree now
  refuses. **It now renders your own declared set**, the same way `move-issue.sh` does, and the two
  tools cannot drift apart from each other again.

  **ACTION REQUIRED — two things, and the first one is worth a minute even if you touch nothing.**

  1. **Re-check what your team believes it can pass to `subtask.sh move --role`.** If anyone learned
     the legal values from that usage line, they learned a wrong list. Run
     `./scripts/subtask.sh --help` and read the `<R> = ` line; that is now your project's set,
     read from your hook at the moment you ask.
  2. **If you parse this help text, the shape changed.** The `move` line now reads
     `[--role <R>]`, and the set moved to its own legend line of the form `<R> = A | B | C`
     — identical in form to `move-issue.sh`'s, which has looked like this since the previous
     release. Nothing else in the header moved, the `move` arm's flags and exit codes are
     unchanged, and `--help` still exits 0.

  **And it stays honest when the seam is gone:** with `scripts/lib/role-set.sh` or
  `scripts/githooks/commit-msg` missing, `--help` still exits 0 and **names the file the set comes
  from** rather than printing the kit's shipped default — a list that is right about the kit and
  wrong about your project is the bug being removed, not a fallback from it.

## [0.3.0] — 2026-09-03

### Action required

- **`.claude/workflows/wave-runner.js` did not parse in v0.2.0 — the wave path was unusable.** A
  paragraph of maintainer narration inside the park-QA brief put backticks around a field name, which
  terminated the template literal and made the whole file unloadable; driving the wave path produced a
  syntax error at 0 agents. It was broken in the released zip, not only in the source. The narration
  has moved into a comment and the brief now matches its sibling's wording. **Action required if you
  adopted v0.2.0 and use the wave path:** take this file from a later kit, or delete the parenthetical
  beginning *"(This line used to say"* from `parkPrompt`'s returned string. `tranche-runner.js` was
  never affected.

- **Three role docs said the model-and-effort table was ratified while the kit shipped it blank.**
  `.claude/roles/dev.md` and `qa.md` said *"ratified by PM"*; `orchestrator.md` said *"the
  adapter's PM ratifies it"* in a present tense that reads as a standing fact. All three now say
  the table ships blank, that filling and ratifying it comes before relying on it, and that until
  then the seat states its chosen model and effort on the card with a reason. **Action required:**
  if you read one of those docs and never filled the ladder, fill and ratify it now — the doctrine
  sheet's own sentence is that an unratified ladder is a habit with a table, and it was coming true
  silently. `pm.md` and `refactorer.md` always said this correctly and are unchanged.
- **A `.gitignore` line whose comment trails the pattern matches nothing, and the kit's own FILL
  block taught that shape.** `#` only begins a comment at the START of a line in gitignore syntax,
  so `dist/  # produced by my build` makes the comment part of the pattern: the rule matches
  nothing, git goes on reporting the artifact, and nothing says why. All four worked examples in
  `.gitignore`'s `<your build artifacts>` block now put the comment on the line above, with the
  reason and `git check-ignore -q` beside them. **Action required if you filled that block by
  following the examples:** move each comment to its own line and verify every entry with
  `git check-ignore -q <path>` — reading them cannot tell you which are dead.

- **`architect.md`'s shared-checkout rule changed from a procedure to a structure.** It used to say:
  before any seat commit, confirm the current branch is the trunk and, if an active run holds the
  checkout, wait. It now says: **while any leg is dispatched, commit from a worktree of your own.**
  **Action required if your seat follows the old bullet:** stop relying on checking the branch
  first — there is no ordering of checks that makes a shared root's branch yours while something
  else can move it. Use the kanban-worktree pattern. The reason is recorded at the site and is
  worth reading once: the old instruction was violated repeatedly *by the seat that wrote it*.

- **One name now sets the remote for everything, releases included: `KWT_REMOTE`.** It already
  controlled the board mover, the archive sweep, the subtask mover, the PR landing, the drift report
  and the initializer — but `release.sh` read only its own `RELEASE_REMOTE`, so a fork that set
  `KWT_REMOTE=upstream` published its board to the fork and its **releases to `origin`**, silently.
  **Action required if you are on a fork:** your release push and tag now follow `KWT_REMOTE`. If you
  genuinely want releases somewhere else, set `RELEASE_REMOTE` — it still overrides, for the release
  push only, and it is the one place a URL is accepted. `KWT_REMOTE` must be a remote **name**: the
  worktree machinery resolves your trunk through `refs/remotes/<remote>/HEAD`, and a URL there fails
  that quietly. Both are now documented in `.env.example`, which listed neither.

- **Three scripts that commit under a fixed role tag now check it against your declared role set,
  and refuse before they touch anything.** `archive.sh`'s sweep, `subtask.sh`'s `create` arm and
  `finish-pr.sh`'s squash each hardcoded a seat — `[Orchestrator]`, `[Orchestrator]`, `[QA]`. If you
  ran `kit-init --roles` and dropped one of those roles, the tool would move the card **and then**
  have its commit rejected by your own hook, leaving uncommitted changes in the shared kanban
  worktree that the next board operation discards — and the operation after that would fail with an
  error naming neither the role nor the sweep. They now refuse up front, naming the knob.
  **Action required only if you have narrowed your role set:** export the seat you want each to act
  as — `ARCHIVE_ROLE`, `SUBTASK_ROLE`, `FINISH_PR_ROLE` — each documented in its script's header and
  each defaulting to what was previously hardcoded, so **projects that kept the shipped role set
  need do nothing.** Related, in the same change: `finish-pr.sh`'s recovery text used to tell you to
  re-run with the very `--role` that had just been rejected; it now names the knob.

- **`release.sh` now refuses to cut a tag from a checkout that is not the published trunk's tip.**
  Gate (a) read only your own machine: on the trunk, tree clean. A checkout that passes both can
  still be **behind**, and the tag then names a tree missing what already landed. The branch push
  would have rejected it — but the script's own printed recovery then walks you into publishing an
  annotated tag on a pre-rebase commit that is on no branch. Gate (a) now fetches and compares.
  **Action required, both directions.** *Behind:* `git pull --ff-only`, then cut. *Ahead:* push
  first — this was already refused by gate (d) via the board report's unpublished-trunk arm, and is
  now caught earlier with a clearer message, so **the pre-cut ritual now includes pushing your
  release-notes commit before you cut.** If the fetch itself fails, the cut **refuses** rather than
  warning, because a tag is the one act the ritual never rolls back; the message says plainly that
  this is about reaching the remote and not about your tree. For a genuinely offline cut, declare
  it: `./scripts/release.sh X.Y.Z --no-fetch`, which is recorded loudly in the run's output. A
  local bare repository as `origin` — the kit's own day-one topology — fetches fine and needs no
  flag.

## [0.2.0] — 2026-08-31

### Action required

- **If your commit subjects begin with the word "Squash" without a role prefix, they will now be
  refused.** The exemption is narrowed to git's own `Squashed commit of the following:`; prefix such
  subjects, or use the documented override for an imported commit.
- **Creation now refuses a short name outside the declared shape.** If your automation passes slugs
  containing spaces, upper case, underscores, dots or slashes — or a leading, trailing or doubled
  hyphen — those calls now refuse, naming the position and the character, and create nothing.
  Previously a space was accepted and produced a branch name that is not a legal git reference,
  discovered later by someone who did not type it. **The name is never rewritten for you.** *This is
  the script-side behaviour line; the rule itself, and its wording, are covered by the contract's
  own release line.*
- **If you ran the initializer with `--roles` before this release, check your subtask tool.** It was
  outside the set of files the role set was stamped into, so its `--role` whitelist may still name
  the shipped roles and refuse yours. Re-running `--roles` stamps it.
- **Action required:** if you adopted via `SEED.md` step 2 **branch B** (you implemented the
  contracts in your own toolchain and never ran `kit-init`), the graduation report now runs
  against your published trunk and will list any shipped scaffolding you still carry. **Its
  findings are advisory** — they do not change the drift verdict and cannot fail a build. On a tree
  with no sign of having started, it says so: **the check did not run**, rather than implying the
  tree is clean.
- **The hygiene instruments now refuse instead of reporting, when their own blind-spot derivation
  comes back empty.** Every instrument exits **2** and prints `could NOT RUN … NOTHING was
  measured`; on `--json` it emits `{"unrunnable": {…}}` with **no data keys** — no `rows`, no
  `blind_spots`. **Action required:** if anything of yours consumes these payloads, key on the
  **exit code** or on the presence of `unrunnable`, not on the shape of the output — a consumer
  that reads `blind_spots` off the JSON will now raise a lookup error on a refusal instead of
  silently reading a clean bill. That is deliberate: these instruments are advisory, and the one
  thing an advisory tool must never do is report *nothing found* when it found nothing out.
  **Changed with this release:** the same refusal now reaches `reachability_walk.py --self-test`,
  which previously reported `SELF-TEST PASS` regardless of whether the walker could derive
  anything. If you run that arm in CI, it can now exit **2** — and when it does, the instrument is
  broken, not your tree.
- **Action required:** if your `GUARD_SET` is non-empty, **set `GUARD_ENUM`**. Until you do, the
  scoped run prints a note saying the second direction was not checked — it does not fail. **When
  you set it, expect the FIRST run to refuse — and to name why.** The likeliest cause is a
  **path-shape mismatch**: your enumerator emits `./tests/x` where the list says `tests/x`, and
  every declared guard then reads as unseen. The one the seam exists for is a **guard the
  enumeration lists that nobody enrolled**. Others are possible and the run names whichever fired,
  one at a time, with the next only after that one is fixed — **read the message rather than
  working from a list of causes, including this one.** Every narrowed run before now ran a floor
  only as complete as the list, with nothing detecting the shortfall — an earlier release had
  already made the banner say so; what was missing was the detection. Enrol each such guard in
  `GUARD_SET`, or narrow `GUARD_ENUM` if it is deliberately not a floor guard — either way, say
  which in the file.
- **Action required only if you audit classifications by grep.** If you have a check that greps
  `KIT-CLASS:` across `.claude/skills/` and expects a hit per directory, it was reporting the
  vendored skills as unclassified and it will keep doing so. Point it at the provenance table's
  `Class` column instead, or scope it to the paths that do carry markers. **If you have no such
  check, there is nothing to do.**
- **If you implement the release ritual yourself, the pre-cut sweep is a required step of it and
  owes a named owner.** You do not owe a script arm that checks it.
- **Your process artifacts move out of `docs/`.** The kit used to send engineering design specs
  to `docs/specs/`, plans to `docs/plans/`, refactor passes to `docs/refactor/`, design passes to
  `docs/design/` and run records to `docs/runs/`. **They now go to `dev/` under the same names**,
  inheriting `dev/`'s dated-snapshot convention and its index. **`git mv` those five directories
  into `dev/`** and update the citations that point at them — a plan or spec cited from an issue
  file carries the old path. The kit ships the five directories, so they will exist in your tree
  whether or not you have anything to put in them yet.
- **`docs/` does not go away, and it is not empty.** It is now a stated home for **material your
  project did not write** — a vendor's API guide, a third-party spec, an artifact produced to
  leave the project — with `docs/README.md` carrying the test that tells it apart from `dev/`.
  **Anything left in your `docs/` after the move is either that, or it is a working record that
  belongs in `dev/`.** Sorting it is a one-time read.
- **If you carry your own copy of `reachability_walk.py`**, add `specs`, `design` and `runs` to
  its `DEV_PROSE_TREES`. Without them the walker still runs and still reports — it just collapses
  those three directories to one node each, so their members stop being individually visible.
  Nothing goes red; the report just gets quieter about the newest part of your tree.
- **If you implement the drift report yourself, an advisory arm must carry the `reports only`
  token in its header** (`contracts/drift-report.md` § 4 item 5). A consumer that re-reads your
  rendered findings has no other way to tell an advisory line from a deciding one, and an advisory
  arm that appears on every run will otherwise fail that consumer the first time any unrelated
  finding flips the verdict.
- **The scoped run stops overstating its floor.** `scripts/verify.sh`'s guard-floor header said
  a rename that forgot the list *fails loudly instead of quietly shrinking the floor* — true
  of a **listed** path that vanishes, and false of the direction that actually costs you: a
  guard that lands and is never enrolled is invisible to that check, because the list is the
  only thing it reads. The header now says both, and names the unguarded direction as the price
  of keeping membership readable without running anything. The run's own output says
  `DECLARED guard(s)` instead of `always-on guard(s)` and states that the floor is only as
  complete as the declaration, and the Dev role doc no longer calls a scoped run *safe* without
  saying what it is not. **Nothing about what runs has changed** — this is the same floor,
  described honestly. **If you have filled `GUARD_SET`, take the corrected header block into
  your own copy and keep your contents**; the sentence you are replacing is the one that would
  have told you the omission could not happen quietly.
  **Superseded 2026-08-29 by the guard-floor reconciliation (`verify.sh`'s `GUARD_ENUM` seam, above):** the unguarded direction is no longer the price — the enumerator supplies the space the list is reconciled against, and the scoped run reports both directions where it saw something. The readability reason above stands and is why the list remained hand-kept.
- **If you carry a hand-kept index or list guarded in only ONE direction, check what its in-file
  note actually says.** `lookup-tables.md` § A.5 rank 4 has always tolerated that shape *"only
  with a named reason in-file"*; it now requires the reason to **name the direction left
  unguarded** — not merely to explain why the list is hand-kept. A note saying *"this list is
  maintained by hand because the members are decided by a human"* does not meet it; *"nothing
  detects a member that exists in the tree and is missing from this list"* does. **One sentence
  per such list**, and the point of it is that the next reader learns the blind spot from the
  file rather than from an incident.
- **Two checks, if either applies to you.** If you derive your `MIXED` file set with
  `grep -rl 'KIT-CLASS: MIXED'`, it over-counts — a script that generates a classified file carries
  that file's marker; use the first-marker-per-file form now shown in `EXTRACTION.md` § 1.1. And if
  you added a role by following the adapter's old "editing three places" sentence, check
  `scripts/move-issue.sh` and `scripts/subtask.sh`: a role registered only in the hook and the adapter
  commits fine and cannot move a card — § 2.4's table is every carrier.
- **If you use the `brainstorming` skill's visual companion with `--project-dir`: its persistence
  directory is now `.brainstorm/`, not `.superpowers/brainstorm/`.** Add `.brainstorm/` to your
  `.gitignore`. If you had ignored only `.superpowers/`, the next session's mockups would be
  **tracked** — that is the single failure this rename can cause. Mockups already saved under
  `.superpowers/brainstorm/` are **not** moved and nothing reads them: keep the directory if you still
  want them, delete it when you do not. An old session still stops cleanly, because `stop-server.sh`
  takes the session directory as its argument.
- **The drift report gains a day-one completeness check.** `check-board.sh` now reports, at every
  session close, while `CLAUDE.md` or `README.md` still carry the shipped `BOOTSTRAP-SCAFFOLDING` line
  or `PROJECT.md` still holds `<angle-bracket>` blanks. It reads your published trunk, names what it
  read on both the reporting and the clearing branch, and **does not affect the `board-drift:`
  verdict line** — so it cannot block a release or fail `kit-init`'s self-check. **Action required:** a
  project already past day one will see the new `[g]` line report findings if it kept the kit's
  shipped `README.md`, or left `<angle-bracket>` blanks in `PROJECT.md`. That is the check working.
  Replace the files, or fill the blanks, and the arm goes quiet on its own. A reimplementation of the
  drift report in another stack now owes invariant 7. ~~One known limit, stated because it is
  measured: the arm is gated on the initializer's stamp receipt, so a project that implemented the
  contracts in its own toolchain and never ran `kit-init.sh` does not see the prompt — an open
  question, recorded.~~ **SUPERSEDED — the limit was closed; see the Changed entry above for the
  release that closed it.** The arm now enables on **any sign the repository has started**, the
  initializer's receipt being only one of them, so a project that never ran the initializer does see
  the prompt. *The struck text is kept because the limit was real and measured when written, and
  because it is the reason the enabling condition is what it is: what closed it was widening the
  signal, not removing the gate.*
- **The commit-message hook now refuses generated co-author trailers — if your tooling adds one, your
  next commit is rejected.** `scripts/githooks/commit-msg` used to judge only the subject's role tag;
  it now also reads the **whole message** and refuses a `Co-Authored-By:` line naming a **tool**, or
  a *"Generated with …"* line (`doctrine/commit-hygiene.md` § A.1 — a rule the kit has always stated
  and never enforced, which is why the sheet predicted that "the default the tool ships with" would
  win). `scripts/githooks/applypatch-msg` delegates to it, so `git am` and `git cherry-pick` are
  covered by the same rule. **What to do: turn the trailer off where it is generated** — your
  agent's or editor's setting — rather than working around the hook; that is the point of the rule.
  **A trailer naming a human is still accepted**: only tool markers are refused, and the markers are
  one named line in the hook (`TOOL_TRAILER_MARKERS`) that you extend in one place when you meet a
  new tool. **If you must import a third party's commit verbatim** — a cherry-pick or `git am` whose
  message already carries a tool trailer — the documented escape is `MSG_OK=1 git commit …` /
  `MSG_OK=1 git am …`; it exists for somebody else's message, not for your own. Two things
  deliberately unchanged: a **merge or revert subject** is exempt from the *prefix* rule and is
  **not** exempt from this one, because the body is where the trailer lives; and **`git commit -v`
  still works** — the diff below the scissors line is cut before the scan. If you initialized with
  `kit-init.sh`, `core.hooksPath` is already set and the refusal is live as soon as you take the new
  hook; if you copied the hook by hand, copy it again.
- **If you built your adapter from a template older than this release, it is missing two sections:
  § The binding gates here and § Where the rest of the process lives.** The latter is your adapter's
  only route into `process/MANUAL.md`, `contracts/`, `doctrine/`, `hygiene-checklist.md`,
  `GIT-HOSTING.md`, `EXTRACTION.md` and `SEED.md`. Adding them to the template does not add them to
  your copy. **Diff your `CLAUDE.md` against `process/templates/CLAUDE-adapter.template.md` and port
  anything missing.**
- **Only if `progress/history/` ALREADY holds rotated chunks: create `progress/history/INDEX.md`
  before your next rotation.** The rotation will not write one for you while chunks exist, because a
  row-less index would deny them — and the date spans are inside those chunks, so only you have them.
  Create the file with the header row **and its markdown separator**, then one row per existing
  chunk — **both lines, exactly:**

  ```
  | Chunk | Covers | Entries | Rotated | Cut |
  |---|---|---|---|---|
  ```

  **The separator is not cosmetic — and the rotation now refuses without it.** The insert goes directly
  below the header row and reprints the line after it, so an index whose header is not followed by a
  separator would have **your first chunk row consumed in the separator's place**: the new row lands
  *second* and your newest entry is no longer first. That is why the separator is load-bearing.
  Rather than mis-write the file, `archive-progress.sh` now validates that line and **exits 1**,
  printing the two lines your index must open with; it will not insert the separator for you, because
  that file is your record. So a malformed index costs you an **aborted rotation** rather than a
  silently mis-ordered one — and note the posture: **the chunk and the rewritten log are already on
  disk when it refuses.** Fix the two lines and append the printed row by hand; do not re-run.
  *(An earlier version of this item said the rotation "assumes" the next line is the separator. It
  did, and it mis-wrote. The reason above is unchanged; only the consequence is. Corrected
  2026-08-28.)*

  **If you have never rotated, there is nothing to do:** the file is created on first use, because an
  empty index is then simply true.
- **If you parse `verify.sh`'s output, update it for the fourth state and the count line.** Anything
  matching on exactly `PASS`/`FAIL`/`SKIP` will not recognise `UNRUNNABLE`, and a summary parser
  expecting the old shape will need the new one. **If you have been treating a red gate as "the tree
  is broken", check whether it was actually failing to start** — that is the distinction this buys.
- **Run `check-board.sh` once and read what it now reports about your MAIN checkout.** The new
  divergence reading covers the primary checkout as well as the board mover's worktree, and **if you
  have been writing rulings, PRDs or board edits directly on the trunk, it may report unpublished
  work that has been sitting there unnoticed** — that is the defect it was added to find, not a false
  positive. Push what it names. After that it goes quiet.
- **Expect new SKIPPED lines in the board report, and treat them as information rather than
  breakage.** Checks that used to print green over absent input now say SKIPPED with a reason. If a
  check you relied on now skips, its input is missing — the previous green was not evidence of
  anything.
- **The pause law's "never end a turn on a stated intention" is now an ORDERING, not a prohibition**
  ([`doctrine/orchestration.md`](doctrine/orchestration.md) § A.5). Reorder your coordinators' belt
  from belt → status → dispatch to **belt → dispatch → status**, so a turn ends on a tool call by
  construction rather than by remembering to. The original wording and its reason are preserved above
  the amendment; nothing you have written becomes wrong, but **a coordinator that follows only the
  prohibition will keep paying the failure it names** — it asks the actor to notice at exactly the
  moment the failure describes.

- **`finish-pr.sh` REFUSES a posture that used to land, and has a new exit code.** It now requires the
  gate it runs to be the **committed** one, **at the revision being landed**, and unmodified — naming
  which of five it was (missing / not executable / not at that revision / not tracked there / locally
  modified). **If you have been landing from a trunk checkout, that now refuses**: check the branch out,
  or pass `--worktree` a worktree that has it. This was already what `contracts/landing-gate.md` § 2
  required; the script did not enforce it, so a **red** branch could land green.
  **And `exit 3` is new**: it means **LANDED BUT NOT FINISHED — do not re-run**, run the printed
  recovery. Previously a failed board-advance after a successful merge exited `1`, the same code as
  *nothing landed*, so an automation reading `$?` would retry a merge that had already happened. **Any
  wrapper treating every non-zero as "did not land" must learn 3.**
- **If you copied `QA_SCHEMA` or `PARK_SCHEMA` into your own runner, the field shape changed.**
  `landed: boolean` → **`landing: enum { landed, deferred, not_applicable }`**, because a boolean
  could not represent a green review whose landing was correctly deferred — it read one as a failure
  and halted a run that had succeeded. `not_applicable` exists because a docs-path issue has no
  landing script, and a boolean forces that case to lie.
- **The board mover's Activity entry format changed — update anything that parses it.** A move now
  writes `- <date> [<role>] → <target>: <note>`; the **arrow is the status declaration**. There is also
  a new **note-only** form, `- <date> [<role>] NOTE: <note>`, which deliberately emits **no** arrow and
  changes no container. If your own tooling reads those bullets, it needs the arrow — and must not read
  a `NOTE:` line as a status.
- **`check-board.sh` gains an id-register check, and it needs one declaration from you.** It reports
  duplicate ids in a declared register — the case with **no textual conflict**, where two legs mint the
  same id in different sections and a rebase merges both cleanly. Declare yours in the `REGISTERS`
  table beside `ISSUE_ID_PATTERN` (`'<path>|<heading mark>|<id shape>'`); **an undeclared register is
  skipped with its reason, so the check is silent until you declare it.**
- **The board worktree now REFUSES where it used to reset.** `kwt_sync` refuses when the worktree
  carries a commit that is not on the trunk, instead of `reset --hard`ing over it, and the detach
  repair refuses rather than reporting *"nothing else changed"* about a state it could not read.
  **There is no opt-out flag** — discarding a commit is a deliberate act and costs a deliberate hand
  command. If a script of yours relied on sync always succeeding, it will now stop.
- **`subtask.sh` refuses two things it used to accept**, both before mutating: an **absent parent**,
  and an **unvalidated `--role`**. The second mattered more than it sounds — a typo'd role reached the
  commit subject, the hook rejected it *mid-operation*, and the `git mv` plus Activity append were left
  uncommitted in the shared worktree the next board op wipes. It also **checks `kwt_finalize`'s return
  at both sites**, so a failed push is no longer reported as success.
- **`release.sh` refuses an unmarked verify-skip override.** Setting the skip variable without the
  marker now exits non-zero having written nothing, and names the legitimate route instead — *an
  unmarked override does not weaken a gate, it removes one.*
- **The rotation now REFUSES a malformed `progress/history/INDEX.md` instead of mis-writing it.** If the
  header row is not followed by a markdown separator, `archive-progress.sh` **exits 1** and prints the
  two lines your file must open with. It will not insert the separator for you: that file is your
  record, and a tool that quietly rewrites it to suit itself is how an index comes to state things
  nobody put there. **Note the posture — the chunk and the rewritten log are already on disk when it
  refuses**, so fix the two lines and **append the printed row by hand rather than re-running.** The
  separator is matched by GFM **shape**, not by exact bytes, so `| --- | --- |` is accepted as readily
  as `|---|---|`. If your index is well-formed, nothing changes for you.
- **The `ISSUE`, `BUG`, `REFACTOR` and `SUBTASK` templates carry a new `pr:` frontmatter key** (`PRD`
  does not — a PRD has no PR), **and cards minted from them start at `pr: null`.**
  `move-issue.sh --set-pr <val>` writes the resolved PR/MR reference into that line on a
  card that has it, and **warns and skips the write-back on a card that does not** — so cards you
  minted from an older template are silently not updated, which is the case to know about. Nothing
  shipped calls the flag; it exists for a forge-aware wrapper of your own, and stays `null` on the
  forge-agnostic path. **If your own tooling parses card frontmatter, expect the new key**; if you want
  it on existing cards, add the line to them, as the templates now write it.
- **If you initialized with a non-default `--prefix`, your classification markers are already defaced —
  grep for them and repair them by hand.** The stamping bug in § Fixed above rewrote the marker's key
  on every shipped file it touched, and **the fix stops future defacement; it cannot go back**, because
  there is no updater (see *How to upgrade an adopted project*). Run
  `grep -rn --exclude-dir=.git -- '-CLASS:' .` and repair any marker whose **key** is not
  `KIT-CLASS:` — the value after the colon (`KIT` / `MIXED` /
  `PROJECT`) was never touched, so the repair is the key alone. Start with `.claude/templates/` and
  `.claude/roles/`, and then check your own cards: every card minted after day one inherited the
  corrupted key from the template it was copied from.
- **If you wrote your adapter from the older `CLAUDE-adapter.template.md`, add the three tables it was
  missing.** The template now carries the roles table, the role-attribution commit-prefix table and the
  code-vs-metadata glob declaration; adding them to the template does not add them to a file already
  written from it, and the rest of the kit cites your adapter for exactly that content.
  **The prefix table is the one that bites**: `AGENTS.md` anchors into your adapter's
  § "Role-attribution commit prefixes" by section name and the `commit-msg` hook **enforces** that
  set, so an adapter without it leaves a dangling anchor plus an enforced-but-unspecified seam, on your
  first commit rather than eventually. Copy the three shapes across and fill them — the values are
  yours, only the shapes come from the template.

**Checked against the board and the tree on 2026-08-28**, at the kit repository's own revision
`9de04c5` plus the reconciliation that reading produced: every adopter-visible change listed above
carries its entry, and every entry that needs something from you is in this section.
**That reading covers the tree AS OF THAT REVISION AND NO FURTHER — entries have landed since, and
they are not inside it.** *An all-clear inherits the date it was taken, never the date it is read.
Re-take it at the cut rather than trusting this paragraph; a stamp that outlives its revision is the
same false assurance the entries above keep being about.* Nothing else above requires an
action — the rest are refusals that fire only on a setup that was already broken, corrections to the
seed's own files, or new material that binds nothing until you reach for it. **A project that never
holds a dogfooding round pays nothing for the two new sheets** — they are one more file each in
directories you already carry.

**Read that as a measurement, not a guarantee — and here is why it is dated.** This paragraph used to
read *"Otherwise none."*: a standing all-clear that no later change re-derived. Adopter-visible work
then landed with no entry at all, twice in the same release cycle, and the all-clear went quietly false
both times while reading exactly as it always had. *Derive, date, or do not state* is the kit's own rule
and it binds this file too. **If the date above is older than the newest entry you are reading, trust
the entries and not the all-clear.**

Worth reading anyway if you maintain guards: `doctrine/instruments.md` § A.2 (*every green owes an
ablation*) is the rule the kit itself had been breaking, and the same shape is easy to
have shipped in your own drift checks.

---

## [0.1.0] — 2026-08-26

### Action required

Nothing — this is the first release. Start at [`../README.md`](../README.md) § Day one.
