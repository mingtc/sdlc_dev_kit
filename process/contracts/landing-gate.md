<!-- KIT-CLASS: KIT — contract sheet: the landing gate. See process/EXTRACTION.md. -->
# CONTRACT — the landing gate

## 1. PURPOSE

To ensure that **nothing enters the trunk that has not just been proven green**, and that the
proof was produced by the gate itself rather than by whoever wanted the change landed.

## 2. HARD INVARIANTS

- **The gate is TWO LAYERS, and this sheet governs both.** The **REVIEW gate** is the **full**
  run, performed by the reviewer on the branch before the landing is requested — **not a narrowed
  run, and not a remembered result** (that phrase scopes to *this* layer). The **LANDING
  re-check** then runs **immediately before the merge, on the tree that is about to land**: the
  branch squashed onto the trunk tip the landing synced to, in a fresh checkout, never the branch tip
  alone. A branch only behind the trunk is not refused for it: the gate reads what the two make
  together. Its floor is the project's **fast, unskippable** subset — a subset the project **declares**, so
  it can be neither chosen by the caller nor quietly reduced to nothing.
  **Which checkout each layer uses is not this sheet's to define** — the review gate runs against the
  **work branch** in the reviewer's own checkout, while the board move recording the verdict happens
  in the auxiliary trunk checkout. That split is
  [kanban-worktree.md](kanban-worktree.md) § 1, cited rather than restated so the two sheets cannot
  drift into disagreeing about one moment.
  *Why:* a branch that was green yesterday and a trunk that moved since are two different trees,
  and only one of them is the one you are shipping — so *something* must run at merge time, on
  that one. For the same reason a push that finds the trunk moved again is refused, not rebased: the tree a
  rebase makes was never gated, and the re-run gates the one that lands. But
  requiring the full run **twice** buys a second copy of a verdict the review just produced, at a
  cost that gets the re-check deleted. **A sheet that demands the full run at both layers is a
  sheet no adopter can satisfy.**
- **The landing re-check may be a subset, but never NOTHING and never the caller's choice.** A
  project may name a bigger floor; it may not name an empty one.
  *Why:* "we already ran it on the branch" is the sentence that precedes every merged red trunk.
- **The gate executable is chosen by the gate, never by the caller: no caller-supplied gate
  command reaches the production path.** If a test harness needs a stub, it may exist only behind
  an explicit test-only marker that no production caller sets.
  *Why:* a landing gate that accepts an arbitrary command from its caller can be handed a
  command that always succeeds, which turns the strongest control in the process into a
  formality.
  A refusal does not name the switch, and a run that used a stub says so: its gate lines read
  STUB (the machine line `POST_MERGE_GATE: STUB`), never PASS, and the squash subject and the
  Activity note carry the mark.
- **The gate that runs is the COMMITTED one.** The gate definition in the gate checkout must be
  tracked and free of uncommitted modification, or landing refuses. The checkout need not be on
  the branch: the pre-merge run reads a fresh tree of the squash being landed.
  *Why:* the pre-merge run reads a fresh tree, and the post-merge reading runs in the gate checkout
  only when that checkout is clean (`scripts/finish-pr.sh`'s post-merge block), so neither reads an edited gate; one there is refused
  before anything moves, as a possibly tampered gate a caller may believe judged the landing.
- **The trunk's gate definition judges the branch.** Where the branch changes the definition, the
  trunk's runs against the branch's tree; the branch's own governs from the next landing.
  *Why:* a branch that can rewrite its judge is not judged.
- **One work item, one landed commit.** The branch's history is collapsed into a single
  trunk commit that names the item.
  *Why:* the trunk's log is the project's ledger; a ledger where one decision spans forty commits
  cannot be read, reverted or bisected.
- **Landing is only legal from the handoff state.** An item that has not been handed off cannot
  be landed, however green it is.
  *Why:* the gate is the last step of a review, not a substitute for one.
- **Landing advances the item's state and records the landing, in the same operation.** A landed
  change whose board state still says "in review" is a half-landed change.
  *Why:* the two halves diverging is exactly the drift the board exists to prevent.
- **A red gate leaves the repository untouched.** Every check runs before the first mutation.
  *Why:* a partial landing is harder to diagnose than no landing.
- **A landing whose publication fails is reported as failed, in the run's own output and the progress record, saying the item was not advanced, and the item is left where it was.** The
  merge existing locally is not the landing; the trunk commit reaching the publication target is. The item's own log is not written: a card that said
  "publication failed" would itself be a board change that has not been published.
  *Why:* the board is the artifact everyone else reads, and a board claiming a landing that sits
  in one checkout is worse than an obviously unfinished one. See
  [`../doctrine/commit-hygiene.md`](../doctrine/commit-hygiene.md) § A.4.
- **The landing actor is the reviewing seat, not the authoring one.** The squash is signed with the reviewing role (QA, by default); the checker
  recorded for the item's review must not be the author of its code (§ 3, [`agent-record.md`](agent-record.md)). The script reads the hat the session
  declared and **warns, before anything moves,** when it is not the role the landing signs as. The warning alone cannot become a refusal, because the declaration is session
  state a hookless or unattended run does not have ([`role-gate.md`](role-gate.md) § 5: the gate checks that a hat was declared, never that it was the right one).
  A sub-agent declares no hat ([`role-gate.md`](role-gate.md) § 2), so the hat the script reads is the dispatching session's: the warning is then expected of a QA sub-agent and is no reason to stop.
  **It refuses when both halves agree**: the hat is not the role *and* the verdict commit is recorded to a session's own thread (`agent=main`: this session's or another's), the seat landing a transcription ([`agent-record.md`](agent-record.md) § 3).
  *Why:* "QA lands, Dev never does" was held by a default role tag alone, and nothing said so in one place.

## 3. REFUSAL CONDITIONS

- The item is not in the handoff state ⇒ refuse, naming the state it is actually in.
- The work branch named by the item does not exist ⇒ refuse rather than guessing a branch.
- The gate definition is missing, not executable, not tracked, or
  locally modified ⇒ refuse **before** any destructive step, saying which of the four it was.
- The tree that would land leaves the trunk with no gate runner it can run (deleted, moved, emptied, or without its executable
  bit) while the trunk holds one ⇒ refuse, from whatever checkout the landing was started, naming the way back. The trunk's
  definition judges the branch (§ 2), so the gate itself passes such a branch, and every later landing would have none. A
  project that moves its runner keeps an executable file at the old path that runs the new one.
- A gate command was supplied by the caller without the test-only marker ⇒ refuse, and say that
  the gate chooses its own executable.
- The landing tool itself differs from the trunk's committed copy — a branch's, or a local edit ⇒
  refuse before any destructive step, naming the files that differ and the trunk's copy to run. A change
  to the tool lands when the trunk's copy lands it; there is no override, because a tool that may rewrite
  its own checks judges nothing. **"The tool" is the closed list of what it runs:** the landing script,
  every file it sources, directly or through another library, the mover it hands the card to, the
  script it reads its declarations from, and every guard hook under `scripts/githooks/` (git runs them) and
  `scripts/hooks/` (the harness runs them), which nothing sources and which judge what a landing may rest on. A checks library the tool sources is the tool: a branch that
  rewrites it passes its own landing. The trunk's own copy, run with `--worktree`, judges a branch
  completely; a branch's own copy is compared too, but cannot be trusted to compare itself. The
  hold covers the files the tool runs, not the caller's environment (`PATH`, `BASH_ENV`, exported
  functions, `GIT_DIR`, `GIT_WORK_TREE`): `git` and `cmp` run as the shell finds them, and git sets the
  last two itself inside a hook. With no trunk ref to compare with, the tool
  refuses before its board worktree is written. In the
  reference implementation the comparison is plain shell that sources nothing, run before any of those
  files is sourced; the list is `_held_files` in `scripts/finish-pr.sh`, derived from what that script
  and the mover source, plus the guard hooks, and the self-test fails when a sourced file, or a file under either hook
  directory, is not on it. The card mover and
  the slice mover hold the same rule over their own lists.
- The gate is red ⇒ refuse; report the failure, mutate nothing.
- The trunk moved between the squash the gate read and its publication ⇒ refuse (`landing-push-raced`), and drop
  the squash rather than rebase it or leave it for a later operation to publish; the re-run gates what lands then.
- The commit holds a tree other than the one the gate read (a hook staged or changed a file while it was made) ⇒
  refuse (`landing-commit-tree-changed`) and drop the commit, before anything is published.
- The push could not run (an unreachable remote, a run ended first) ⇒ the commit stays, marked as a landing; the next
  board operation publishes it only if the trunk has not moved, and otherwise drops it and names the re-run. Where the
  branch no longer holds what the landing read, that operation refuses (`kanban-sync-landing-stale`) and drops nothing.
- The branch **introduces** a finding in a board property it touches — a card id, a dependency
  declaration, a register citation, a corpus or register change (`check-board.sh`'s arms `[d]` `[i]`
  `[l]` `[p]` `[r]` `[q]`) ⇒ refuse before any destructive step, naming the finding. The tree read is
  the one the landing would produce, by the same code the board report runs (`[p]` also when the trunk's
  corpus marks a row as forward-referenced to the landing item, touched or not), with the report's
  operands read from the trunk. A finding the trunk already carries is the report's, not the
  branch's: refusing it would hold every landing shut on a defect nobody in the branch made.
- The item's `## QA Verdict` table is missing, has a row whose verdict is not one of the
  ratified tokens, a FAIL row, a `HUMAN_NEEDED` row (a question to a human, not a PASS), evidence of the wrong kind, a `path:line` that does not resolve where it is read (a URL is not one: a token that is exactly `<scheme>://<host>:<port>`, after any `<`, `[`, quote or `*`; anything glued to a URL, `x.js:9;http://h:1` or `http://h;x.js:9`, is read as a path; a path the trunk's `CODE_GLOBS` names is code, read at the branch tip being landed; any other path is a record, read at the trunk, where QA commits it after Dev's push, and at the tip only where it does not hold at the trunk (path, line or quote; in a row of another kind than `test` and `file:line`, a quote that shows at neither is a note) and the branch's own commits changed that path; with `CODE_GLOBS` undeclared every one is read at the tip), a `test` row's `path:"name"` whose name does not occur exactly once in the file, a pointer
  to the card's own file (in any board column, `progress/<status>/`: the card records the review, it is not the content reviewed),
  a pointer with no quote of its own, a quote shorter than eight characters (unless it is the cited range's
  whole text) or not on the line its own pointer cites (backticks ignored on both sides; a pointer's
  quotes are the first after it and each that follows the previous with only whitespace or `;`
  between; `\"` inside a quote reads as a double quote), no observed row (no `test` or `file:line` row, and no row of another kind whose cell has a `path:line` that resolves and, after it, a quote that clears the length floor above and is found on the cited range; a cell check that passed a row of another kind does not stand in for one. A quote in a row of another kind is read for this count only: one that fails counts for nothing and is not itself refused, and the refusal lists it), an `artifact` row (a file committed on the trunk, cited as `<path> <full blob sha>`) whose path is not that blob on the trunk — it is read there, never on the branch — a `ruling` row whose question file is not that blob on the trunk, holds no answer, or parks another card, no
  filled `shadow-check` row, two rows for one AC id, a row with no AC id (empty, `-` or `—`), or AC ids
  that do not match the AC checklist one for one ⇒ refuse before any destructive step, naming each
  row and, for a quote, its pointer. Every one of these the table breaks is named in **one** refusal, so the
  table is fixed in one commit: a head line lists their rule ids, each prints its own message and `Next:`, and the
  one record carries the first's rule id. A missing table, a second QA Verdict heading (any
  line of one or more `#` in column 1, blanks, then `QA Verdict`: `qa-verdict-heading-duplicate`), and a cell check that could not answer, are refused at once and alone.
  The card is read as it stands, line by line: a line in a code fence or an HTML comment is read like any other, so a criterion quoted or commented out needs its row (retire one by striking it through, with its `[decision: D-NN]`), except one inside a comment on the line that opens it (`<!-- - [ ] AC2 … -->`): that line does not begin with its `- [ ]`, so it is neither counted nor named. A `|` line indented by up to three spaces is a row, in a fence too: indent tool output by four, below a blank line. A `## ` line inside a code fence or a comment in the acceptance criteria would end them early and is refused (`forks-ac-heading-hidden`). The board move into the reviewed state runs the same check on an
  item that did not land through this gate (direct to the trunk, or squash-merged by hand), and then the
  trunk's `scripts/verify.sh --quick` on the trunk tip, refusing on a red or a gate that did not run.
  That route loses the check that writer and reviewer were different agents, the pre-merge gate on the tree that lands and the post-merge reading; the move's
  gate, after the change is on the trunk, is the one measurement left.
  The verdict tokens are `PASS`, `PASS_AC_CORRECTED`, `FAIL_AC`, `FAIL_REGRESSION` and `HUMAN_NEEDED`. A pointer cell is
  unfilled when, less its backticks and outer blanks and in any case, it is empty, `n/a`, `na`, `none`, `tbd`, `see above`, `see below`,
  `-`, `—`, `x`, `...`, `?` or one `<…>`.
  The kinds are the built-in ones (`test`, `file:line`, `gate-diff`, `fixture-diff`, `artifact`, `ruling`) plus the first word of each line of each file under `process/evidence-kinds.d/`
  **on the trunk** (lowercase letters, digits, `:`, `_` and `-`, opening with a letter; any other line, a `#` one included, is skipped), so a branch cannot add one for its own landing; an added kind is read like
  `gate-diff`: no quote, and each `word:number` in its pointer must resolve. `ruling` is built in: its pointer is an `artifact` row's `<path> <full blob sha>` for a question file, and the file, read on the trunk, must be a question `scripts/ask.sh` wrote in the channel `PROJECT.md` declares (a directory: a channel that is one file holds no ruling, because every answer is added at the end of the file whichever question it is for), hold one question, whose `**Parks card:**` line is the card (a file of several questions is refused: an answer added at the end of a file is read as the last question's), and carry below that question's own `**To answer:**` line a closed `**Answer (<date>, <who>):**` block with text in it that is not a placeholder. A question with an id ([`ask.md`](ask.md) § 5a) is read for the points the card parks: each must read answered, and an open point, an ambiguous answer, a block naming another question's id, a point the question does not list and a block appended without the id are each refused with a `Next:` of its own.
- **The board's move checks run here too.** Before the squash the landing runs the trunk's
  `scripts/move-check.d/qa_complete/` checks for the move it ends with, with the item's current state as
  `<from>` ([`board-mover.md`](board-mover.md) § 3 is their one statement); a refusal stops the landing
  with nothing merged, under `move-check-refused` or `move-check-broken`.
- **Extension: cell checks in `scripts/qa-cell.d/<evidence kind>/` — THE ONE STATEMENT OF THEIR
  CONTRACT** (`lib/qa-gate.sh` and `scripts/lib/addon-check.sh` point here). For each `PASS` or
  `PASS_AC_CORRECTED` row of that kind whose pointer is not a placeholder, the gate runs each
  `<NN>-<name>.sh` in that folder, in file-name order, and stops at the first that does not pass.
  The files are read **on the trunk**, as the kinds are, so a branch cannot add, weaken or delete
  the check it is judged by. What a check examines is the revision being landed: it is given that
  commit and reads the repository at it (`git show`), never the working tree. It is called with
  `<id> <ac id> <pointer cell> <repo> <landed-commit> <trunk-commit>`, may read and must not write.
  *Its status:* `0` passes; `3` refuses (`qa-verdict-cell-refused`, quoting what it printed);
  **any other status refuses too** (`qa-verdict-cell-check-broken`), because a gate that cannot
  answer must not read as armed. *What it prints:* the reason, and one opening `Next: <step>` line
  saying what clears it, as a move check does ([`board-mover.md`](board-mover.md) § 3). The refusal
  quotes up to twenty of the other lines, each whole, and leads its own `Next:` with that step; a
  check that prints none gets the gate's generic step. A check only adds refusals: every check above has run, and
  a failing row is refused whole without being handed to one. A pass adds nothing: the table still needs an observed row (above).
- The item's `forks:` field (which reads `D-NN` registers only; a register declared with another id shape is
  not read here) is missing, is neither `none` nor a bracketed list of register ids,
  names an id that is no live register entry (on the branch or on the trunk, where a ruling can land after the branch is cut), omits a fork the branch's own diff shows or that a
  register entry added to the trunk since the item left `todo/` attributes to it (its Provenance
  paragraph, else the subject of the commit that added it, names the item), leaves such an added entry attributed to no
  work item (its Provenance names no card on the trunk and does not say `no work item`), or the
  item's AC text changed after it left `todo/` and the changed bullet carries no `[decision: D-NN]` of its own (a citation elsewhere
  on the item does not cover it), or an AC it had then is no longer on it (removed or renamed) and no `[decision: D-NN]`
  on an Activity line written since it left `todo/` and naming it, or on the bullet kept struck through completely
  (`- [ ] ~~AC3 — …~~`), covers the removal ⇒ refuse, naming the AC id. An AC first written after it left
  `todo/` is held to no frozen text: an item is judged by what was frozen then. The freeze is the first
  departure: a card moved back to `todo/` and out again is still held to it. The item's acceptance criteria are read first,
  whatever its history (the heading is matched as a lower-case prefix, so a slice's `Acceptance Criteria (…)` counts, and so does a
  refactor item's `## Behaviors Preserved`, which is its acceptance criteria): a checklist
  line of that section that is not `- [ ] <id> — <text>` (another marker, an indent, an id with a dot, no id; the
  box may be ticked, the separator may be `-` or `:`, and a numbered or quoted line is graded if it carries an id), an id directly followed by `-` and a letter or digit, or an id
  two lines share ⇒ refuse, naming each; the struck bullet above is the one exception; an item
  with no acceptance criterion ⇒ refuse.
- The branch touches a declared test path (`TEST_GLOBS`, the trunk's and the branch's together; a rename out of
  one counts) and the item has no `## Ablation` section (`ablation-missing`), or one whose `Broken:` or `Red line:`
  is absent, empty or the literal `<placeholder>` (`ablation-malformed`) ⇒ refuse, naming what the section lacks. With
  no `TEST_GLOBS` on either side the landing prints `ABLATION_CHECK: did not run` and why, and goes on.
- The project declares `MUTANT_CMD` on the trunk and the branch changes a declared code path, and a mutant QA committed on the trunk (`dev/evidence/README.md`, the one home of the
  format) is not killed by it, dies for another reason than the one it names, cannot be used, or could not be run, or a PASS row has neither a mutant nor a waiver ⇒ refuse, naming each
  file and what to do (`mutant-survived`, `mutant-wrong-red`, `mutant-unusable`, `mutant-check-could-not-run`). The runs come before the lock and their inputs are compared under it
  (`mutant-inputs-changed`). With `MUTANT_CMD` undeclared the landing prints one line and refuses nothing.
- The card's own `title:` line, or an acceptance bullet, is a line of the trunk's card templates (an exact-string compare) ⇒ refuse as `card-template-placeholder`. Only a template line holding a placeholder token is compared: `<`, then a character that is not a space, a digit, `=`, `!`, `-`, `<` or `>`, then text with no `<` or `>`, then `>` (`<statement>`, `<état>`, `<…>`, `<_name_>`). So a project's own fixed line whose `<` is prose (`latency < 200ms`, `<200ms`, `a < b > c`, `<=`, `<-`, `<!--`) is not compared. The limits: a fixed line holding a token of that shape that is not a blank (`List<String>`, `<br>`, a link written `<https://…>`) is still compared, and a card carrying it is refused; a blank that opens with a digit (`<1-line summary>`) or a space (`< statement >`), or one split over two lines, is not seen, and a card carrying it is not refused. The move to
  `dev_complete/`, a card's or a slice's, refuses the same, and QA's mutant files are read for their format, nothing run, at the move to `qa_complete/` (`mutant-unusable`). A slice's move with a branch of its own runs the mutants as a landing does, before the kanban lock and with the inputs' key compared under it.
- The branch is stacked on a base that has not landed, or has already squash-landed, or it moved while
  the gate ran (the landing resolves the branch once, as `refs/heads/<name>`, so a same-named tag decides nothing; every check reads that revision and the squash merges it), or the squash
  hits conflicts, or leaves no net change against the trunk ⇒ refuse before any destructive step.
  Each condition's rule id is named where the reference implementation raises it (§ 6).
- The identity (session, agent) recorded for the commit that wrote the item's review verdict is
  one recorded for the branch's own commits ⇒ refuse before any destructive step: the checker must
  not be the author; or that verdict commit is the session's own thread's and the session's declared hat is not the role the landing signs as (`qa-verdict-seat-hat`).
  When a side has no record, or the two records cannot be compared, say the
  check did not run and refuse, unless the lander names a reason to land unchecked ([`agent-record.md`](agent-record.md)).
- The code, or a document the branch changes, is not what the review verdict saw ⇒ refuse (`qa-verdict-code-changed`) until the reviewing seat has read it and stated its verdict again. *Why:* a PASS is
  of what was read. The comparison is one, and of content: the change the branch makes now (its diff from where it left the trunk, lines and their places) against the one it made
  when the item's verdict section last changed what it states: a row that only points elsewhere now (its path, line, quotation or blob) is no new verdict, since the code that moved it may be code nobody read. So a rebase, a squash or a merge of the trunk that leaves that change equal keeps the verdict, and a decomposed item's own verdict
  answers for every slice on its branch. Compared is every path the branch changes, bar the board's records unless `CODE_GLOBS` or `TEST_GLOBS` names them: `progress/`, `progress.md`,
  `dev/evidence/` and the declared registers, which rightly move after a verdict. With no `CODE_GLOBS` declared the landing says the check did not run. What the branch held then
  is the newest entry in the landing clone's logs of it, local and last fetched, else its newest commit no younger than the verdict; where neither answers, or those logs end before other commits dated before the verdict (a clone that fetched
  late), the check is UNRUNNABLE and refuses unless the lander names a reason to land unchecked, which names this check where the same reason passes the one above. A local branch older than the one last fetched is brought to it
  before anything is read again, and no commit is lost. *What it does not see:* a line moved within a file that the trunk changed too, once the branch has taken
  that trunk, because the places shift by themselves; a record the branch changed; a change committed before the verdict, or before any later word added to its section, which counts as read, whether it was or not; a commit dropped by a force push after the verdict, in a clone whose logs of the branch all begin after it; and it trusts the committers' clocks.
- The item is decomposed and a child is neither reviewed nor declined ⇒ refuse before any destructive
  step, naming each such child: the advance after the landing would refuse and leave it landed.
- The publication of the landed commit fails ⇒ report that the merge exists locally and did not
  reach the trunk, name the recovery, and name the commits that did not land.

## 4. WHAT GREEN MEANS

1. The **pre-merge re-check ran and passed**, and its verdict is shown — not summarised as "ok";
   the **full review gate** has its own evidence, in the item's `## QA Verdict` table, from the review.
2. The branch is **collapsed into exactly one trunk commit**, whose identifier is printed and whose subject is
   `[<role>] <ID>: <title> (squash-merge <branch>)`.
3. The trunk commit is **published**, and the branch is retired everywhere it existed — or, where a
   delete was refused, did not stick or was withheld because a worktree holds the branch or it has moved, the survivor
   is **named** in the output, and in the activity log unless the caller gave the note, as residue, which does not move the status. A remote
   branch that may hold commits the landing did not merge is such a survivor, and the delete names the tip
   it judged, so that a push made meanwhile refuses it. One exception: a tip this clone pushed and has since
   rewritten locally (a rebase, an amend, a dropped commit) counts as superseded and is deleted.
   *Why:* a worktree still on the branch is an ordinary landing, and a status that reddens ordinary
   landings is one a caller learns to ignore.
4. The item's **state advanced** and the landing is written into its activity log.

All four, printed. Three of four is a defect, not a partial success.

**And a caller must be able to tell WHICH defect it is, because the two demand opposite actions.**
A landing can fail with **nothing landed** — safe to fix the cause and re-run — or it can fail
**after the trunk commit is published**, with a follow-up step incomplete, where re-running is the
one thing that must not happen. **Those are different failures and they may not share a report.** The
distinguishing question is not *did it land* but **is it safe to run this again**, and the answer is
owed to a machine, not only to a reader: name it in the exit status, and print the remaining steps
([`../doctrine/fix-execution.md`](../doctrine/fix-execution.md) § A.7).
*Why:* an automation that reads any failure as "did not land" **retries a merge that already
happened.** The transcript says LANDED, loudly and correctly; the exit status says failure; the two
never meet, and nothing reports the divergence.

**A red gate run AFTER the landing is not a landing failure.** All four facts above can be true while
the trunk it landed into has a problem — that is a fact about the **trunk**, not about this
operation, and reporting it in this operation's own status is the instrument describing its subject
and itself in one vocabulary ([`../doctrine/instruments.md`](../doctrine/instruments.md) § A.9).
Report it on its own line, in a form a machine can key on: `POST_MERGE_GATE: ` and one word, `PASS`, `FAIL`,
`UNRUNNABLE` (nothing was measured, an empty gate table included) or `STUB` (a test-only command ran in the gate's place), on stdout, with nothing after it. The pre-merge re-check read the tree that
landed, so such a red is the checkout's it was read in (installed dependencies, a tree the trunk's prep did not
prepare), or a gate that does not give the same answer twice.

**That run is a DETECTOR, never a gate — and for a coupled change it is the only reading that can
finish the proof, provided it reads the trunk.** It cannot abort a merge that has already happened,
so a tool that *reads* as a gate while being advisory is the false-assurance shape; that is why its
result gets its own line and does not move this operation's status. The obligations follow, and the
last is why the run is worth having at all:

- **It reads the landed commit** — not whichever checkout ran the landing re-check. That checkout
  may hold the branch or the trunk as the caller left it: a post-merge run that reads it where it
  stands may read the branch, and its green is about a tree that did not ship
  (`scripts/finish-pr.sh`'s post-merge block says how it chooses the tree).
  *"The landed commit"* means its **tracked** content: a reading taken in a prepared checkout
  carries that checkout's untracked and ignored files — its installed dependencies — and they are
  part of what was read. A fresh worktree has none, so it may be prepared by the command the landed
  commit declares as `POST_MERGE_PREP` in `scripts/config.sh`; the line says when it was, and a
  prep that fails is UNRUNNABLE, not a red trunk. Where the landed commit declares one, the reading is always
  taken in such a prepared fresh worktree, never in the gate checkout, which may lack what it installs: a red
  read there would be the checkout's, not the trunk's. A fresh checkout the gate runs in before the merge is prepared the same way, by the trunk's declaration, never the branch's (a prep that fails there refuses the landing). **If it cannot read the landed commit, it says so in its own word** —
  neither green nor red, because neither was measured ([verify-gate.md](verify-gate.md) § 3's
  UNRUNNABLE, applied to the reading as a whole, and to a run whose own summary counts only gates
  that could not run).
- **It names the ref and the commit it read** — on the clearing branch as much as on the complaining
  one. A post-landing *green* that does not say which trunk it read is read as covering whichever
  trunk the reader had in mind ([`../doctrine/instruments.md`](../doctrine/instruments.md) § A.4).
  *The ref alone was not enough:* a line naming the trunk while having read the branch looks exactly
  like a line that read the trunk. A commit identifier is what makes the wrong unit visible on the
  line that claims it.
- **Where the landed change's operands straddled the two commit lanes, this run IS the proof.** The
  branch could only ever demonstrate ALL-NEW on one lane, and the trunk was **expected** to be
  ALL-OLD until the merge — so nothing before this moment could show that all of it landed together.
  A MIXED trunk here is **escalated**, not quietly re-run.
  *(The rule: [`../doctrine/commit-hygiene.md`](../doctrine/commit-hygiene.md) § A.5.)*

## 5. MINIMAL INTERFACE

**In:** the work item's identity; optionally the branch, when the item does not name one.
**Out:** the gate verdict, the landed commit identifier, the retired branch, the item's new
state, and a plan-then-apply mode that prints the plan and changes nothing, stopping before the gate runs
so that it predicts neither the gate nor the landing — **plus a
process exit status that distinguishes at least three outcomes: green, failed-with-nothing-landed,
and landed-but-not-finished**, so a human and a machine read the same result.

| Status | Means | Run it again? |
|---|---|---|
| 0 | landed and the item advanced; residue or a red gate after the merge does not change it | – |
| 1 | refused or failed, nothing landed; also a missing identity or a surplus argument | once the cause is fixed |
| 2 | an identity of the wrong shape, an unknown option, one without its value, an `--unchecked` with a blank reason, or two options that contradict; nothing was changed | with the arguments right |
| 3 | landed, and a later step is incomplete | **no**: run the recovery it printed |
| 129, 130, 143 | ended by a HUP, INT or TERM signal, before the landing or after it | only when the trunk does not hold the squash |

The trunk-copy comparison (§ 3) comes before the options are read, so a tool that differs answers 1 to any call but `--help`.
*(The sibling requirement on the gate runner is [verify-gate.md](verify-gate.md) § 5. It asks for
non-zero on red; this one asks for more, because a landing has a state the gate runner does not: it
can fail at a point where the damage is already done and re-running would compound it.)*
**Not in:** the gate's own check list (see [verify-gate.md](verify-gate.md)) and any notion of a
code-review object — the item's `## QA Verdict` table **is** the review record.

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/finish-pr.sh` — KIT-CLASS: KIT. Pure version control, no forge API: the squash, the
  push, the branch deletion and the state advance. Forge-native flavours are an optional extra —
  [`../GIT-HOSTING.md`](../GIT-HOSTING.md).
- The caller-supplied-gate-command invariant in § 2 is written as a refusal near the top of that
  file, before any mutation (the trunk-copy comparison, the role-set read and the board worktree's resolution come first and change nothing).
- `scripts/lib/qa-gate.sh` — the QA-verdict, `forks:`, ablation and board-property checks of § 3, each a
  `kit_refuse` call with its own rule id (`kit_qa_evidence_kinds` reads the kinds); the stacking, moved-branch, squash and no-net-change
  refusals are `scripts/finish-pr.sh`'s own.
- `scripts/read-verdict.sh` — read-only: a card's column on the trunk, its QA-verdict rows through the same
  reader, and the § 3 check's own accept-or-refuse on that table at the trunk tip, or, with `--branch`, the landing's own and its code check's; it writes nothing.
- `scripts/verify.sh` — the gate this kit hands it; contracted in
  [verify-gate.md](verify-gate.md), whose sheet describes the **kit half** of that MIXED file.
- **The two layers, named concretely in the shipped implementation (§ 2's first invariant):** the
  **review** gate is [`../MANUAL.md`](../MANUAL.md) § The Dev → QA handoff, step 3 — the reviewer
  runs the gate runner **unnarrowed** on the branch. The **landing** re-check is the landing script
  running that same tracked gate in its quick mode: the fast floor, chosen by the script and not by
  the caller.
