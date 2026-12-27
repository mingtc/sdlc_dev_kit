<!-- KIT-CLASS: KIT — contract sheet: the initializer. See process/EXTRACTION.md. -->
# CONTRACT — the initializer

## 1. PURPOSE

To turn *"the process is installed"* from a belief into a **proven state**, by performing every
precondition the process depends on and then demonstrating each one working.

## 2. HARD INVARIANTS

- **It CONFIGURES; it does not copy the process in, and it writes no kit file.** The list of what travels is authored in the
  manifest, and the initializer does not carry a second copy of it. What it writes is the project's own: the values in
  `scripts/config.sh`, the blanks of `PROJECT.md`, the project's `README.md`, the gate in `scripts/verify.sh`, the role set in `process/ROLES`, and the agent's form and hook files ([`agent-setup.md`](agent-setup.md)). Every
  other file stays the bytes the zip carried, so an upgrade replaces it; a file the initializer stamped was a hand merge at every release.
  *Why:* two copy-lists drift, and the executable one wins by accident.
  The build ships a machine-readable manifest, `process/KIT-MANIFEST`, generated from the tree;
  reading it is not carrying a second copy. The preflight asks it two questions, is any
  shipped path on disk and not committed (§ 3), and is the root README still the shipped page, and enforces presence only for a **hand-listed
  minimum**, for the reason § 3 gives.
- **It replaces the kit's own page and no other README.** Where the root `README.md` is the page the kit shipped, unchanged, or there is
  none, the project's is written from the template; any other is left byte for byte, a page it cannot compare with the shipped one
  included, and the run says which it did.
  *Why:* a page about the kit is the wrong front for a project, and a README somebody wrote is not the initializer's to lose.
- **It PROVES what it claims, by exercising it.** After configuring, it creates a throwaway work
  item, moves it, asks the drift report for a verdict, and forces a deliberately-invalid commit to
  be rejected.
  *Why:* a defect a reader can find by reading, running finds too, and running also finds what
  reading cannot.
- **The proof cleans up after itself.** The throwaway artifacts of the self-check do not survive
  it on the board. Its commits do, pushed: the item's creation, two moves, one empty commit for the guard, and the removal.
  *Why:* a first day that ends with a fake item on the board teaches that the board holds noise.
- **A SECOND run refuses, and writes nothing.** It names what is already configured and stops;
  there is no resume path.
  *Why:* a half-configured repository is the worst state available, and resuming into one requires
  knowing which half is real — which nothing can know.
  A stamp that stands in the working tree and in no commit is a run cut off before its commit: that refusal
  (`repository-half-initialized`) prints a stash, not an undo. The other (`repository-already-lived`) prints the undo of a run cut off after its commits, or, off the trunk or over uncommitted
  edits the undo would write, what to do first. A self-check item written or staged
  and not committed is unstaged and deleted first; one whose removal was staged and not committed is
  put back first. *Why:* the undo's commit takes what is staged, and a revert conflicts over the other.
  The undo names the newest run's commits, found by their whole subjects, so those subjects are part of the interface. On the
  trunk it asks the remote for its tip first, without a prompt; a tip this clone does not hold gets a fetch and a re-run in place of the list.
- **A repository that has already lived is protected by the same refusal.** Existing work items, an
  existing history, an existing index: each is evidence that this repository is not new.
  *Why:* the destructive case is running the initializer in a working repository, and it must be
  refused by a rule rather than by the operator's memory.
- **The trunk is REQUIRED and CONFIRMED, never inferred.** It is supplied explicitly and
  cross-checked against the publication remote's own answer; a disagreement refuses.
  *Why:* silently defaulting the trunk is how the first board change goes to a branch nobody
  meant.
- **A module named for day one is enabled inside the initialization commit, or the run refuses before it
  writes** (one exception: `module-enable-after-stamp`, § 3). The preflight asks every question [`module-lifecycle.md`](module-lifecycle.md) § 2 has enable ask; the
  enable follows the stamp, so the module's files carry the project's values, and the files and the record are
  committed with the rest.
  *Why:* a refusal after the stamp is a half-initialized repository, and there is no resume path.
- **It GUIDES toward topology decisions; it does not make them.** Creating a publication remote is
  refused with a complete recipe — including the offline, local-bare-repository path — rather than
  performed.
  *Why:* where a project's code lives is not an initializer's call.
- **Session state is EXCLUDED FROM VERSION CONTROL by the initializer, not by each actor.** The
  hat declaration's own path, the auxiliary checkout's and its two locks', the progress records' folder, and `.env` and
  `.env.*` but not `.env.example` are written into the ignore list as part of installation, each only where it is missing and on its own line, and the self-check proves each with version control's own matcher.
  *Why:* measured — versioned session state forks per branch, blocks a branch switch, and reaches
  a landing gate as a merge conflict over a fact nobody was collaborating on. An entry written onto an existing last line
  that had no newline matched nothing, and no check asked the matcher.
- **A substitution NAMES THE SPACE IT REWRITES, and a convention's KEY is not in it.** (It rewrote the role
  documents and templates once; it no longer touches them, and the rule stays for the files it does fill.) The stamper
  rewrites **values** — an identifier prefix, a trunk name, a project name. It never rewrites the
  **key** of a convention, even where that key is spelled with the same characters as the
  placeholder being replaced, **nor the name of a file the kit ships and cites** (a role doc's
  `KIT-FEEDBACK.md`) for the same reason. **And any census of surviving placeholder residue exempts
  those keys and names in the same change**, or protecting the key from the rewrite merely moves the
  failure into the census.
  *Why:* measured. The shipped classification marker's key begins with the same literal as the
  shipped placeholder prefix, so a prefix substitution rewrote the **key** and left the **value** —
  every stamped file carrying the marker came out with a line that refutes itself, and every work
  item minted afterwards inherited it. **The general form is worth more than the instance: a
  substitution whose pattern is a placeholder literal will match every convention that uses that
  literal as a key** — and the collision is found by grepping for a marker that is no longer there,
  which is to say it is found late. *(The two halves are one change or neither works: the shipped
  census matches the same residue pattern, so exempting the key from the rewrite without exempting
  it from the count trades a defaced marker for a failed self-check.)*
  *Authoring site:* the convention, and both halves of this rule stated for the **authors** of
  conventions rather than for the tool, are [`../EXTRACTION.md`](../EXTRACTION.md) § The one file
  classification convention. This sheet binds the initializer; that section binds whoever invents
  the next convention. **They are one rule with two audiences and must not drift into two.**
- **Every precondition it performs is ASSERTED afterwards, with a count where a count exists.**
  Reporting success on a partial result is the failure this whole step exists to prevent.
  *Why:* "created the board" is not the same claim as "created every declared container and
  counted them" — and the count is **derived from the declared set**, never a hand-typed digit.

**The hooks path has TWO owners and one lifecycle, and every site that names it cites this row.**
`core.hooksPath` is **per-clone git config** — it is not committed and does not travel. So
`kit-init.sh` wires it **once at adoption**, over a value the project had set, which it prints, and because it runs before the initialization commit it
is also the only one of the two that can commit the hooks' **executable bit** so a repaired mode
reaches every future clone. It puts the bit back in the same commit on the kit's other programs (the files
`process/KIT-MANIFEST` names that open with `#!`, outside `scripts/lib/`), because a tool that drops one bit
drops them all; `scripts/verify.sh` is the project's, so a lost bit there is refused with the line that sets it. `setup.sh` re-wires and repairs it on **every fresh clone**, which is
the only thing that can, because a clone starts with neither.

## 3. REFUSAL CONDITIONS

Every condition below refuses in one preflight, before anything is written, as one refusal (`preflight-unmet`) that lists them all,
except where a bullet says otherwise.

- It was started in a Windows shell (Git Bash, MSYS2 or Cygwin) ⇒ refuse before anything is written, naming WSL 2 as the way.
- Any file in the preflight's **hand-listed minimum** — the files without which nothing else can
  run — is missing ⇒ refuse, naming each one. **This is a minimum presence check, not a manifest
  check**, and the difference is not an oversight. *The live reason:* a shipped file the adopter
  deletes is theirs to delete, so presence is enforced only for the files without which nothing else
  can run — a manifest-wide presence check would refuse every legitimate deletion. The next bullet
  reads `process/KIT-MANIFEST` for commitment, never for presence. **A file
  that travels but is not in the minimum is not caught here** — say so rather than implying a
  coverage the tool does not have.
- A shipped path — per the shipped `process/KIT-MANIFEST` — is on disk but not committed ⇒ refuse,
  naming them and the command that commits the kit (for one tracked under another case of its name, the command that renames it). *Why:* the initializer commits only the paths it
  writes and trusts the first commit to hold the rest of the kit; an empty first commit made that
  false, and the run still reported success with the root documents, the adapter stub and the setup
  script untracked and absent from the trunk (measured). **On disk AND not tracked, never merely
  absent from HEAD:** a shipped file the adopter deleted before the first commit is theirs to delete.
  **An IGNORED shipped path counts:** ignoring is not how a shipped file is declined (deleting is),
  it leaves the file here and absent from every clone, and the usual cause is an ignore rule written
  for other repositories — measured: a globally ignored adapter file passed a version that asked
  only about untracked, non-ignored files. The refusal names the ignored ones and the explicit
  override. No manifest, or one with no readable paths ⇒ no check, and the run says so; no commits
  yet ⇒ the no-commits refusal already stands.
- The progress records are TRACKED ⇒ refuse, with the command that untracks them and keeps them on disk; the
  already-lived refusal prints it too, after its fast-forward and before its rebase or its revert, and before the
  fast-forward the command that puts the folder back as committed. *Why:* every
  refusal appends a record, so the tree is changed again by each run and the initializer's own push stops on it
  **after** stamping (measured).
- A path the initializer will COMMIT is ignored ⇒ refuse, naming it and the rule's finder, with a
  remedy that un-ignores it in the repository. *Why:* the commit step names these paths explicitly,
  and version control refuses an explicit path an ignore rule matches even when everything beneath it
  is tracked — so the run failed **after** stamping, and the next run refused as already-lived: a
  half-initialized repository with no resume path (measured: `.claude/` in a local or global excludes
  file). The test is the commit step's own staging command, dry-run, so the preflight and the commit
  cannot disagree; the list of paths is declared once and both read it. Un-ignore rather than work
  round: the initializer commits these paths on purpose, and a staging step that skipped an ignored
  directory would silently drop what it later creates there.
- No publication remote, or the remote publishes no default branch ⇒ refuse **with the recipe**,
  including the offline path. Two answers are read and each must be the supplied trunk: the remote's own, asked of the
  remote, and the local `<remote>/HEAD` that `set-head` writes, because the board scripts read the trunk from that one. Either one
  missing or different refuses; a remote that cannot be asked refuses too.
- The kit's root is not the repository's root ⇒ refuse before anything is written or pushed: the
  initializer commits, pushes and sets the hooks path for the whole repository.
- The remote is a filesystem path that is not absolute ⇒ refuse, with the one-line fix. *Why:* the
  auxiliary checkout runs version-control operations from a different working directory, where a
  relative path resolves to nothing — and the failure otherwise surfaces mid-proof, disguised as an
  access error (measured).
- A gate command carries shell syntax, a glob, a `|` or a `"`, or opens with an assignment ⇒ refuse: the runner executes the words of a command and does not
  interpret them, so a command with `&&`, `;` or a redirection would pass while doing something else, and a glob
  could pass over tests it never ran. The runner refuses the same in a gate edited by hand, but for the assignment: that gate
  reads `UNRUNNABLE` (exit 3).
- A gate command is supplied but the gate definition already declares its gates, or is not the
  shipped frame ⇒ refuse; a declared gate table is never overwritten or appended to. (A supplied
  command **fills** the shipped frame's empty table, or writes a minimal runner where none exists —
  see § 6.)
- The supplied trunk disagrees with the remote's own default ⇒ refuse; do not pick a winner.
- The operator's checkout is not on the trunk, or has uncommitted changes to tracked files ⇒ refuse.
  *Why:* the board lives on the trunk, and the initializer commits the tree it initializes, so a
  run from another branch or over a dirty tree would commit what is not its own. No committer
  identity configured ⇒ refuse for the same reason: the run commits.
- A supplied value fails its declared shape (a prefix, a role list, a project name, an agent's name, an empty
  gate or prep command, a prep command with a single quote or a newline) ⇒ refuse, naming the value and the shape ([config-seam.md](config-seam.md) § 3).
  So does a prefix equal to the placeholder the kit ships, and a prep command where `scripts/config.sh` no longer holds the shipped empty line.
- The role set in force lacks the hat the initializer's own commits carry ⇒ refuse.
- `progress.md` exists with no `## Log` heading, or `ARCHIVE.md` with no `## Archived` ⇒ refuse: the board tools write beneath them.
- An ignore rule covers the cards of a status folder, though the folder itself can be committed ⇒ refuse, naming the folders.
- A work file that a killed card command left lies under a path the initializer commits ⇒ refuse, naming it and the command that deletes it.
- A library the initializer reads is missing, or does not define what it is read for ⇒ refuse, naming it and how to restore it. Those of modules and packs
  are asked for only with `--with`; without `lib/refuse.sh` or `lib/platform.sh` the shell's own error ends the run, and `lib/usage.sh` and
  `lib/kit-manifest.sh` are not asked for.
- The adopter's own untracked, non-ignored files lie under a path the initializer commits ⇒
  refuse, naming them, before anything is written. *Why:* the commit step stages those paths
  whole, so the files would be committed and pushed with the init commit, and the contract says
  it commits only what it writes. An ignored file is not the commit's and is not asked about, and
  neither are the files the initializer itself edits or writes: `.gitignore`, and an agent's file
  that is byte-equal to what it would write (a differing one is the project's own, and is named).
- The repository shows signs of already being configured, or of already having lived ⇒ refuse,
  naming the evidence. This one refuses alone, and names none of the others.
- A required gate runner is absent (no `scripts/verify.sh`) and no gate command was supplied ⇒
  refuse. A frame whose gate table is still empty is not refused here: the runner refuses to run
  until a gate is declared. The landing gate depends on a declared gate existing before the first
  landing, not eventually.
- The post-stamp census finds a kit file (a role document or a template) that no longer hashes to its manifest row ⇒ **fail loudly** — not *refuse*
  ([config-seam.md](config-seam.md) § 4.3). *The verb is exact and the distinction is this sheet's
  own: every refusal but the three below means **nothing was written**, and this census runs **after** the initializing
  commit. The tree is initialized when it fires. It reports a bad result; it cannot un-write one.* With no manifest or no
  sha256 tool it says "not counted" and passes.
- Three refusals come after writing. A module the preflight accepted does not enable ⇒
  `module-enable-after-stamp`: stamped, not committed. The first push is refused ⇒ `first-push-refused`: committed in this checkout, not on the
  trunk, not proven; its `Next:` is the push, never a re-run. The hook's `ROLE_PREFIXES` line does not read back ⇒ a bare `Error:`
  with no id and no `Next:`, the first files stamped, nothing committed.
- Any assertion in the self-check fails ⇒ fail loudly. A self-check that reports success on a
  broken installation is worse than no self-check.

## 4. WHAT GREEN MEANS

1. Every precondition is **performed and then asserted**, each printing its own confirmation.
2. The trunk is **printed as confirmed**, alongside the source it was confirmed against.
3. The self-check's every step passed — including the **rejected** invalid commit, which is the
   only proof that the attribution guard is actually wired. The drift report counts as passed when its verdict is clean, when its only
   findings are commits made before this run (untagged subjects, tool trailers), or when it names no finding outside its
   reporting-only sections; a report with no verdict line fails.
4. A **single completion statement** and a zero exit status; anything less is a failure, not a
   partial install. With `--skip-self-check` the run ends 0 after the push, prints that nothing has been proven, and prints no completion statement.

## 5. MINIMAL INTERFACE

**In:** the identifier prefix and the trunk, both required; if wanted, the role set, the project's name (its directory's when not given), the
requirements prefix, the gate command, the command to run after a merge, the agent and whether to wire its hooks, and the modules to enable; from the environment, the
remote's name (`KWT_REMOTE`) and the hat of its commits (`KIT_INIT_ROLE`); a repository that already holds the files the manifest lists.
**Out:** a per-precondition confirmation, the confirmed trunk, the self-check's per-step verdicts,
one completion statement — or a refusal that names every unmet precondition at once; a bad argument, a Windows shell, a
repository that has already lived, and a shipped default the script cannot read back (asked after the preflight, before the first write; the hook's role set later, § 3) refuse alone.
**Exit status:** 0 done; 2 a required option missing, an empty gate or prep command, a bad `--project-name`, an unknown option or one with no value; 1 everything else, a
surplus word and a failed self-check included.
**Not in:** copying the process in (the shipped `install-kit.sh` does that, before the initializer runs, and a
reimplementation may leave it to `unzip`), creating a remote, or choosing the project's gates.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/kit-init.sh` — KIT-CLASS: KIT. Configure, create the board, wire the attribution
  guard, write the ignore entries, commit and publish, then the self-check.
- [`../EXTRACTION.md`](../EXTRACTION.md) § 1.3 — the precondition table it performs, which doubles
  as the manual fallback for an adopter reimplementing it.
- Note for a reimplementer: given a gate command, that script **fills** the shipped gate runner's
  empty table when that is what it finds, and *writes* a minimal runner only when none exists —
  the write arm is why it contains a second class marker, belonging to the file it emits rather
  than to itself. The fill arm exists because the kit ships the runner: an initializer that
  refused on "the runner already exists" made the front door's own first command refuse on every
  fresh copy.
