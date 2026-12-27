<!-- KIT-CLASS: KIT — contract sheet: the drift report. See process/EXTRACTION.md. -->
# CONTRACT — the drift report

## 1. PURPOSE

To answer *"is the board telling the truth?"* on demand, by checking the small set of
disagreements this process can actually produce — before a human plans a day around one of them.

**And one question that is not about the board**, carried here because it must be asked at the same
cadence and then never again: *has day one finished — has the scaffolding been replaced, and has the first PRD and a card past QA landed?* It rides
in this instrument rather than in its own, and **it is kept out of the report's verdict**, for the
reasons invariant 7 gives.

## 2. HARD INVARIANTS

**One check per invariant below. Each is an invariant of the process, not a feature of a report; a
reimplementation owes every one of them, in any presentation it likes. The list below is the
count** ([`../doctrine/staleness.md`](../doctrine/staleness.md) § C).

- **1 — Location agrees with the record.** For every item outside `done/`, slices included, the state declared by its last
  activity entry that carries a move (`→ <folder>`) is the state it is actually in; a later entry with no move hides
  nothing. With no such entry, a backticked folder name in the last entry counts, except for a slice; an item that
  declares nothing is counted, not reported.
  *Why:* these two disagree only when someone moved an item by hand, and that is exactly the
  event no other check can see.
- **2 — The reviewed-and-done column is within its depth threshold.** Over it, a sweep is due and
  the report names the sweep.
  *Why:* an unbounded terminal column turns the board back into a list, which is the state the
  board was introduced to fix.
- **3 — The running narrative log is within its size threshold.** Over it, a rotation is due and
  the report names it.
  *Why:* a log nobody can open is a log nobody reads, and the process's memory is in it.
  *Where the log is bounded in more than one way, EACH READING DECLARES ITS OWN POSTURE, and they
  need not be the same.* § 4 already requires a line per reading; this adds that a reading which
  cannot move the verdict says so where it is read. In the shipped implementation the **current
  section** being over threshold decides and the **whole file** being over threshold reports only —
  a deliberate asymmetry, because the section is the bound a rotation is judged against, and the
  whole file is a second, wider question.
  A reader of this sheet would otherwise take a hard invariant to be hard in both of its readings.
- **4 — Identifier integrity across EVERY state and EVERY identifier space the process
  maintains — each space named separately, and each skipped one skipped with its own reason.**
  Every item declares an identifier; identifiers are unique across the whole lifecycle; each
  item's declared identifier matches its own name. **The board is one identifier space. A
  REGISTER is another** — a decision register, a requirements register, any file whose entries
  carry handles that later text resolves through. Where a space is ordered by anything other than
  its identifiers, **the highest identifier is read order-independently**, and the check reports
  it, so nobody has to derive the maximum by position.
  *Why:* a duplicate identifier makes every reference ambiguous. On the board it is created by a
  rename or a copy — both of which look innocent at the time. **In a register it is created by
  concurrency, and it arrives with no witness at all:** two authors minting the same id under
  *different section headings* of an append-only file produce **no textual conflict**, so the
  merge is clean and the duplicate lands unremarked. An instruction in the register's own header
  asking the author to re-read first is an instruction where the rest of this process uses a
  fence. The order-independence half matters too: a section-grouped
  register can put a later id *above* an earlier one, so reading the last heading in file order
  returned a number that was not the maximum, and a checklist keyed on it would have proposed an
  id that already existed — **and would have halted on a healthy register**, which is a guard
  nobody re-arms.
  *Deliberately not enumerated here:* which spaces a project has. The kit's own implementation
  names the board and one register because it ships those two; a project that keeps a third owes
  it a reading, and this sheet would be wrong rather than general if it fixed the number.
- **5 — Recent history is attributed.** Every commit subject in the window carries a
  declared role, and the check understands collapsed commits so a landing is judged by its own
  subject. **The window is every commit that descends from the one that added the commit hook** (the rule's
  epoch), else (no such commit, or a shallow clone) the last `ROLE_SCAN_N`; `scripts/lib/drift-window.sh` derives it once, for this check and for
  `scripts/drift-ack.sh`. A merge is judged once, by its second parent's subject, so the commits inside a branch begun before the
  epoch are not read; a subject [`commit-attribution.md`](commit-attribution.md) § 3 exempts is counted, not judged.
  *Why:* attribution erodes one unnoticed commit at a time; a periodic count is what makes the
  erosion visible while it is still small.
  **A commit the check reports stays reported until it is ACKNOWLEDGED, and an acknowledged commit
  is listed, never counted.** A later commit does not forgive an earlier one: it is nobody's decision
  about it. A row names who decided, when and why.
  *Why a route out exists:* published history is not rewritten, so a finding that only a rewrite
  clears holds the release gate shut for good, and a report that is red for good is the one that
  stops being read. This is the recorded route; it is not silence.
  - **The record** is `progress/drift-acknowledged.tsv`: a header row, then one row per commit with
    the columns `sha`, `role`, `date` and `reason`. It is written only by `scripts/drift-ack.sh
    <sha> --role <Role> --reason "<why>"`, which lands the row through `scripts/register-commit.sh`
    as `[<Role>] drift-ack: <12 hex>`. It refuses a sha outside the window, a reason that is missing
    or empty, a role the project does not declare, and a sha already acknowledged, and each refusal
    names its `Next:`.
  - **One record covers two cases**, and the reason says which: a commit that bypassed the rule, and
    a commit the rule never reached (a branch begun before the kit was adopted and merged after, or
    a clone whose commit hook was not wired). In neither does the record say the commit is right.
  - **The arms that read history print each acknowledged commit** as `drift-acknowledged: <sha>
    [<arm>] by <role> on <date> — <reason>` and do not count it, so the verdict `board-drift: clean`
    holds while the acknowledgements stay on show; the release gate prints them as it passes. A
    report that folds clean arms never folds one that holds such a line.
- **6 — NO HOME the process writes to is holding unpublished work — EVERY such home, each named
  separately — and the check states which kind of stranding it looked for.** A project has more
  than one surface from which work reaches the trunk: whatever mechanism publishes board changes,
  **and the primary checkout itself**, which is where anything the process classifies as metadata
  is written and committed. The check enumerates them, reports each with its own reading, and skips
  any one of them with its own reason.
  Work can be stranded in a home two ways — **reachable from a ref there but not from the trunk**,
  and **reachable from nothing at all** (a commit orphaned when a position moved). A check that
  measures only the first says so, in its own output, rather than reporting an unqualified pass.
  *Why:* **the enumeration is the invariant, because a check that watches one home reads as a
  statement about all of them.** Measured: an implementation watched only the auxiliary publication
  mechanism and never asked the primary checkout the same question — so the one home carrying the
  process's own memory, its rulings and its requirements, was the one home nothing watched, and the
  report said *clean* with a day of unpublished rulings beside it. The span matters for the same reason
  one level down: the two kinds of stranding need different instruments — the first is a count
  against a ref, the second needs the local history of positions — and a pass naming neither
  invites the reader to conclude nothing is stranded anywhere. Measured there too: an orphaned
  sibling reported as *in sync* by a check whose count was correct and whose subject was the other
  kind. **This invariant does not require the second kind be checked; it requires that a pass not
  imply it.**
  *Deliberately not enumerated here:* which homes a project has. The kit's own implementation names
  two because it ships two; a project that publishes from a third owes it a reading, and the sheet
  would be wrong rather than general if it fixed the number.
- **7 — Day-one completeness is reported once the project has STARTED, and it does NOT decide the
  report's verdict.** **Started is a property of the repository, not of one tool having run:** any
  signal that work has begun — a board carrying work items, a running log with history, an archive
  with entries, an initializer's own receipt — enables the check. **Where no such signal is present
  the report says the check DID NOT RUN**, and says it in those terms. *Why the enabling condition
  is wider than one tool:* a project may implement this process in its own toolchain and never run
  the reference initializer at all — a supported route — and gating on that tool's receipt asks
  nothing of exactly the projects most likely to still be carrying the scaffolding, because they
  also skipped the tool that would have stamped it. *Why there is an enabling condition at all — the
  original reason, unchanged:* **a repository that has not started must not be nagged to finish.** A
  fresh unpack has no signal and is asked nothing. *And why the skip must say "did not run":*
  *"nothing to graduate from"* reads as a clean bill, and a reader has to be able to tell an unrun
  check from a passing one — the same distinction every other check in this sheet owes. While the
  project still carries the kit's scaffolding — a `REPLACE`-class file that has not been replaced, a
  blank in one of the `FILL` places the report reads by name (`PROJECT.md` and its `principal:`, the `FILL ME.` line of `.gitignore` and
  `.env.example`, `CODE_GLOBS` and `TEST_GLOBS` in `scripts/config.sh` unless declared empty, or an entry there marked `# DECLARED NONE` that matches a file) or one of these it could not read, a project README that still holds a blank its template ships, a `DELETE-IF-UNUSED` option kept with no recorded
  decision — or no PRD exists, or no card has passed QA (`qa_complete` or `done`) — the report says so and names what is missing.
  Blanks left in `setup.sh` and the corpus manifest, and an absent `process/KIT-FEEDBACK.md` or `process/LOCAL-PROCEDURES.md`, are printed and
  hold nothing open; no other `FILL` file is read here. So does a new project's agent form whose check has not passed ([`agent-setup.md`](agent-setup.md) § 5a). **The verdict
  line stays a statement about the board.**
  *Why the separation is an invariant and not a preference:* the verdict is what other tools consume.
  The release ritual's board gate ([`release-ritual.md`](release-ritual.md) § 3) matches the verdict line's text, and the
  initializer's post-install self-check ([`initializer.md`](initializer.md)) fails on a drifting board. **A repository one minute
  after initialization has not graduated — by definition — and its board is nonetheless perfectly
  truthful.** Wire the two together and the initializer fails its own self-check on every fresh
  install, and no project can cut a release until day one is finished. Whether graduation should ever *block* a release is a decision a
  project may take, in the release ritual's own gate list where a reader can see it — never as a
  side effect of a counter inside a report.
  *And the arm does not fall silent once satisfied.* It goes on printing one line naming what it
  read, because an arm that vanishes when clean is indistinguishable from an arm that broke — the
  false-confidence asymmetry [`../doctrine/instruments.md`](../doctrine/instruments.md) § A.4
  forbids. *Self-retiring* means it stops asking for action, not that it stops reporting.
  *Deliberately not enumerated here:* which files carry which disposition. That is the project's
  axis, in [`../EXTRACTION.md`](../EXTRACTION.md) § The second axis: DISPOSITION; this sheet would be
  wrong rather than general if it fixed the membership.
- **The report READS ONLY.** It never fixes, moves, rotates or publishes anything.
  *Why:* a reporter that repairs is a reporter nobody can trust to describe.
- **A check that cannot run says SKIPPED, and says why.** It never reports a pass it did not
  establish.
  *Why:* "no findings" must mean "checked and clean", or the report's only sentence is worthless.
- **EVERY check names the SOURCE it read, beside its own verdict — and a check whose subject is a
  shared-state property reads a source it NAMED, never whichever working copy happens to be
  current.** A check about the published state of the board, the log, or recent history answers
  about the published trunk by name; a check whose subject is genuinely local — "is any home this
  project publishes from holding work that never reached the trunk?" — inspects local refs and
  working copies on purpose and names each one it read. Either way the operand appears in the
  output, once per reading.
  *Why:* measured, and it is the invariant the other two above are special cases of. In one
  implementation **every check but the local-state one** resolved its paths through the current
  checkout. A dispatched leg
  legitimately moves that checkout to its own branch, so each check returned a stale answer that
  looked authoritative — **nobody chose the operand, and nothing in the output revealed it had
  changed.** Worst of the costs measured:
  **an identifier-uniqueness check reporting "N distinct, clean" while the trunk held N+1.** That
  last one is not a degraded check: duplicate identifiers can only *arise* on the published trunk,
  and a branch contains at most one of the colliding pair, so read from a branch the check is
  **structurally incapable of the thing it exists for** — and says clean while being so. The
  general form: *a tool reporting on shared state must name the source it measured, because
  "clean" without a source is a claim nothing can falsify.*
- **A threshold check states WHAT IT MEASURED, not only its verdict.** A check reporting a size or
  a depth names the span it read.
  *Why:* measured — one implementation's log-size check read only the running log's own section
  while the file around it grew far past that span, and reported a comfortable pass the
  whole time. *The measuring device reported OK while blind*, and the verdict alone could not
  reveal it. **The span and the source are the same lesson twice:** this invariant asks *how much
  of the thing* was read, the one above asks *which copy of the thing* — and a verdict missing
  either is unfalsifiable.
- **No location may be the only correct one.** Where a check must inspect a working copy, it locates
  that copy explicitly rather than assuming the report is being run from it.
  *Why:* measured, and it is the trap in the obvious workaround. When the stale checks above were
  worked around by "run the report from a clean checkout of the trunk", the one legitimately-local
  check then reported *"no publication path (skipped)"* — because that path is registered against
  the primary copy, not the one the report was run from. So there was **no location from which the
  whole report was correct**. A fix that only relocates the caller trades one blind
  check for another.
- **Where the project enforces the no-generated-trailer rule mechanically, the report states what a
  recent window of trunk history holds, over a named window, scoped to a named epoch, and a commit that carries one, unacknowledged,
  sets the verdict.**
  *Why:* the hook that enforces that rule is a **write-time wall** — it stops the next commit and
  says nothing whatever about history already written, and `contracts/commit-attribution.md` § 4
  states the count of unattributed commits in a recent window as **zero**. A rule with no reader is
  a rule nobody can show is holding.
  *Conditional on purpose, and the condition is load-bearing:* `commit-attribution.md` says of this
  rule that *"whether you enforce it here, in a separate hook, or by review is your call; that it is
  a rule is not."* An unconditional invariant would quietly upgrade an explicitly optional
  enforcement site into a mandatory check for every reimplementation, which is the opposite of what
  that sheet decided. A project that enforces by review owes this reading nothing.
  *And the epoch is part of the invariant, not an implementation detail:* a rule cannot be violated
  before it existed, so a reading that does not say where it started reports pre-adoption history as
  drift and becomes a finding nobody can act on — which is how a report stops being read at all.
  *A commit that carries the trailer and cannot be rewritten is acknowledged as invariant 5 says; the
  reading lists it and does not count it.*
  **The span is commit MESSAGES**, and the reading says so: § A.1 of `doctrine/commit-hygiene.md`
  covers specs, issue activity entries and review notes too, and a clean reading here is not a
  statement about any of them.
- **Where the item format declares dependencies between cards, the report reads them in BOTH
  directions and says how many it read.**
  *Why:* a dependency is written on two cards and neither card can see the other. `blocks: [B]` on A
  with no answering `blocked_by: [A]` on B is correct-looking on each card alone, and the seat that
  sequences work reads the board rather than both files — so the pair that lost half its declaration
  is dispatched onto unlanded work. Reading only one of the two keys is worse than not reading them:
  it is **structurally blind** to every pair whose surviving declaration is the other one, which is
  the half a concurrent mint produces, and it reports a clean result while being so.
  *Advisory, and the reason is a property of the FIELD:* every deciding check in this contract reads
  something a shipped mechanism produces **and clears**. These fields have no producer and no
  clearing operation, so a deciding finding would be the first whose remedy is *"hand-edit a card"* —
  and it would hold the release gate shut on it, with the only escape disabling the whole board
  reading. **Revisit when a mechanism writes and clears them**, at which point the finding will name
  an operation that fixes it, which is the bar the deciding checks meet.
  *And the count is part of the invariant:* a board where nobody declared a dependency and a board
  whose declarations all agree must not print the same thing, or the reading is unfalsifiable — the
  same rule as every other absent subject here.
  *A dangling reference is a DIFFERENT finding from an asymmetry* and prints as one: *"B is not on
  this board"* asks the reader to check an id; *"B does not declare blocks: [A]"* asks them to fix a declaration.
  *AND AN ADVISORY FINDING HAS A DESTINATION, which is an obligation on the READER and not on the
  check.* A finding this arm prints and the session does not fix goes to the project's deferred-work
  queue, where the next reader meets it as a queued item rather than as a line that scrolled past.
  **The check is unchanged by this: it still only reports, and it still never moves the verdict.**
  *Why the destination is part of the contract and not a matter of habit:* ruling a finding advisory
  settles what the check does to the **verdict** and settles nothing about what the reader does with
  the **finding**, and a reading nobody is obliged to act on is a reading that stops being read. The
  measured case is this arm's own: real declaration defects sat under a headline reading `clean`
  until a reader happened to be in the file. **What is NOT claimed here is that advisory findings are
  ignored** — the defect is that whether they are read is unmanaged. *A project that keeps no deferred-work
  queue owes nothing here* — the destination is the queue it already has, not a queue this sheet mints.
- **Where the project keeps a DEFERRED-WORK QUEUE whose rows name items, the report states which
  rows claim to be open against items that have already landed. It reports only.**
  *Why:* a deferral queue is the destination the bullet above sends an advisory finding to, and a
  queue is only a destination while its rows are true. A row naming work that has since landed is
  not merely stale — it is the queue asserting there is something left to do, which is the one claim
  the queue exists to make, made falsely. Nothing else on the board can see it: the item's own card
  is correct, the queue's own file is internally consistent, and only the JOIN between them is wrong.
  *Conditional on purpose, and the condition is load-bearing:* § 2's entries are what a
  reimplementation owes, so an unconditional invariant here would oblige every reimplementer to keep
  a deferral queue and read it. **A project with no such queue owes this reading nothing** — the same
  shape, and for the same reason, as the trailer-scan bullet above, whose enforcement site
  [`commit-attribution.md`](commit-attribution.md) leaves to the project.
  *Why it reports and never decides:* the remedy is to edit a queue row, which is the "hand-edit"
  shape the dependency bullet above rules advisory — and the queue holds work deliberately not being
  done, so a deciding finding would hold the release gate shut on a decision to defer.
  *Retirement was considered and refused.* An arm that ships and is documented nowhere is the defect;
  deleting a working reading to save one bullet trades a real check for a documentation saving, and
  the conditional clause is what makes documenting it bearable.
- **DECLARED REFERENCE INTEGRITY — every citation of a register identifier resolves to a live entry,
  and a RETIRED identifier is never cited as live. It DECIDES the verdict.** Where the process lets
  documents outside a register cite that register's identifiers, the report reads **every tracked or
  listed text file less a declared exclusion list** of shipped machinery, joins each citation to the
  register's live identifier set, and reports two findings separately: a citation resolving to **no
  entry**, and a citation resolving to a **retired** one. It prints that population and states how many
  citations it read.
  *Why this is a separate invariant and not a widening of 4:* invariant 4 is integrity **inside** an
  identifier space — uniqueness, and a maximum read order-independently. **A reference resolving from
  outside the space is a different property with a different remedy**, and this sheet already draws
  that distinction one bullet above for the board's dependency fields. Folding it into 4 would make
  one check carry two properties and print one verdict, which § 4's own *"a check with more than one
  READING prints each reading, labelled"* forbids.
  *Why it DECIDES, stated as the ruling's own reason rather than derived:* **an advisory finding is a
  thing a seat must decide whether to chase, and a decision-to-chase on every run is a cost paid
  forever; a deciding check is answered once and then it is quiet.** Precedence that costs a reader
  hops is the thing being avoided, and an unresolvable citation is exactly such a hop. *The
  dependency precedent above does NOT transfer, and the difference is the remedy's shape:* those
  fields have no producer and no clearing operation, so the remedy is *"hand-edit a card"* and a
  second party must answer. A dangling citation is **single-ended** — the id you cited does not
  exist, which is a typo or a deleted entry, one correct fix, no second party — and that is the bar
  the deciding checks meet. **The consequence is chosen, not inherited: a dangling citation holds the
  release gate shut wherever the release ritual matches the verdict line.**
  *Why a DECLARED EXCLUSION and a POSITIVE MARKER:* a bare token grep over the
  tree cannot tell a **citation** from a **mention**, and the per-syntax comment strips needed to
  rescue it are a second parser that can be wrong silently: an HTML-comment strip applied to a
  **shell** file can pair a `<!--` inside a shell string with a `-->` far below it and delete
  everything between them — the file then reads as containing no identifiers at all, and a checker built on it would have reported clean **for the
  wrong reason, with nothing in its output revealing it**. So the arm strips nothing and reads, in the
  whole population, only text carrying an **anchored** citation marker; prose *about* an identifier is invisible by
  construction rather than by being stripped. That is the same argument the register's own withdrawn
  state makes about its token, applied to citations.
  *And the counts are part of the invariant:* a corpus where nobody has cited anything and a corpus
  whose citations all resolve must not print the same thing, or the reading is unfalsifiable — the
  same rule as every other absent subject here.
  *Deliberately not enumerated here:* which paths are excluded. The implementation declares them, each
  a directory of shipped machinery and never prose that is merely unlikely to cite, and this sheet would
  be wrong rather than general if it fixed the list.
- **Where the corpus manifest marks a forward reference, the marker resolves. It DECIDES the
  verdict.** A `forward-referenced (<ISSUE-ID>)` marker names an id that exists on the board; a row
  whose named id has reached a landed column is flipped to `present`, not left marked; and a
  day-one `SEED step <N>` marker does not survive day one closing. A marker of neither form is a finding too. Each is single-ended — the
  marker or the row is wrong, with one correct fix and no second party — the same bar the declared
  reference integrity bullet above meets, and for the same reason it decides rather than advises.
  *"Day one has closed" is read from the SAME check that already answers it (invariant 7) — never
  re-derived a second way, or the two could disagree about what closes day one.*
  *Cannot see:* a row that carries no marker at all where one belongs; that is a different property
  (an omission, not an unresolved reference) and is not this invariant's to catch.
  *Deliberately not enumerated here:* the manifest's path, which a project can move.

## 3. REFUSAL CONDITIONS

- An item carries no identifier at all, or carries one that duplicates another's ⇒ report it by
  name, in both cases, as a finding that needs a human.
- A check's input is unavailable (no history, a publication home that does not exist, offline) ⇒ report
  **skipped with the reason**; never silently omit the line.
- Findings exist ⇒ the report says so in its final line. Whether findings *fail* a build is the
  project's call; **hiding** them is not on the menu.

## 4. WHAT GREEN MEANS

1. **Every invariant in § 2 is represented in the output, and no check is silent.** A missing check
   is itself a finding. **Test it per check, never by comparing two totals:** walk § 2's list and
   confirm each invariant has a line; do not count the report's lines and expect that number to
   match. **They are different quantities on purpose**, and a reader who compares them files a
   defect that is not there.
   - **A check with more than one READING prints each reading, labelled.** One invariant, several
     measurements: a size bound that reads a section *and* the whole file emits a line per reading,
     and a check over several homes emits a named sub-reading per home.
   - **A reading whose subject is ABSENT still prints, naming what was absent.** It does not fall
     silent and it does not pass by default. *This is the property that makes line-counting useless
     and the report trustworthy at the same time: output shape does not tell you which topology you
     are in, because the report says so in words instead.*
   § 4 needs something to detect a missing check against: the list in § 2. Walk it.
2. Each line states a **count against its bound** where it has one, not an adjective, and names
   the span the count covers.
3. Each line names **the source it read** — the published ref, or the working copy it inspected on
   purpose. A line whose source is absent is a finding about the report, not a pass.
4. The last line is a **single verdict**: clean, or findings-above. One sentence a human can act
   on without reading the rest. It is one of three lines, and other tools match them:
   `── board-drift: clean ✓`; `── board-drift: clean (<N> advisory)`, where an advisory extension arm found something (§ 5);
   `── board-drift: findings above ⚠ (informational; exit 0 by convention)`.
5. **An ADVISORY arm — one that reports without deciding the verdict (invariant 7) — carries the
   literal token `reports only` in its own header line, and consumers MAY key on it.** This is a
   machine contract, not a turn of phrase: reword it and every consumer keying on it changes
   behaviour silently.
   *Why:* measured. A consumer that keyed on the verdict line and then re-scanned the rendered
   findings had no way to tell an advisory line from a deciding one, so an arm whose advisories
   appear on **every** run failed that consumer the moment any unrelated finding flipped the
   verdict — and the failure named the advisory arm. The alternative to a declared token is each
   consumer memorising which section letters are advisory, which goes stale the next time an arm is
   added. **A consumer reading rendered output is second-best either way** (the verdict line is the
   contract-backed key, item 4); this token bounds the damage where a second read is unavoidable.
   *And it binds the arm too:* an advisory arm that omits the token is a defect in the arm, because
   its advisories will be read as decisions.
6. **Presentation may reorder and fold; it may not drop.** The report's reader may be cut at a byte
   budget, so a presentation can print every arm that holds a finding first, then every other arm in
   full, then ONE line naming each arm it folded, then the verdict. *Why:* a cut report keeps its head,
   and a head made of clean headings keeps nothing a reader must act on. *What may be folded:* an arm whose wording the kit controls, one that prints a finding with a `⚠` and says so when it skips, when it holds neither; and an arm it does not control (an extension arm) only when it is **positively** clean, that is, one with no finding or skip wording, at least one ✓, nothing under its heading but ✓ lines, and no status-3 line naming it. A status-3 arm, a skipped check, a line without ✓ and an extension arm that signals a finding in its own words are not folded, because a rule that folds everything it cannot recognise as a finding drops the findings it cannot recognise. *What may not change:* the
   verdict line and every line of every unfolded arm print exactly as the full report prints them; a
   folded arm is **named** (by heading where its letter heads more than one section), never
   silently absent (item 1); and the full report, with each reading's count and source (items 2 and 3),
   stays one option away and the folded line names that option. The shipped report folds by default and
   prints the full one under `--full`, which alone walks a register's history (the one reading the two differ in; the folded line says so).
   A section holding a `↳` line (something still to do) is not folded. A verdict that is not clean while no arm printed a finding line is said to be set by an arm that printed none, and the deciding arms print in full. The graduation arm keeps its verdict and `hooks:` lines when the
   rest of it folds, because the day-one checklist and the manual send a session to them.
7. **No answer is not a pass.** A check that selected nothing, could not read its input, or whose library is
   absent or half loaded says *did not run*, with a `⚠` line, and does not let the verdict read `clean`, `PASS`
   or `✓`. **Where that holds today, and no further:** the board-property arms ([d] [i] [l] [p] [q] [r]) and the
   landing's check of the same properties (a function the arms call that is not defined, or a reader that
   exited non-zero, marks the arm not run; so does a card read whose awk exited 2 or more, since 1 means the
   key is absent, and so does a register or citation read whose grep exited 2 or more or whose sed or awk
   exited non-zero; the landing refuses `board-property-unreadable`, naming the reader's own last words and which
   side it failed on, or, where grep refused the id shape declared in `REGISTERS`, that declaration; the `forks:`
   checks, wherever they run, read the same registers and citations, and the registers they fetch from git, and refuse `forks-register-unreadable` the same way), the arms that read a card, `progress.md`, `PROJECT.md`
   or the downtime queue with an awk of their own ([a] [c] [j] [m] [n] [t] [w]: a reader that exited non-zero
   withholds the arm's `✓` and "nothing found" lines, prints `⚠ … DID NOT RUN` and sets `drift`, because an
   unknown is not a clean answer, reports-only arms included; their findings still never set it; for [c]'s § Log slice,
   [n] and [t] so does a shared library that did not load; of [m] the count's reader is the one checked: a read that
   fails under the PRD trail drops its lines, and the ready-to-close line with them, and the verdict stays; of [c] the
   § Log slice reader is the one checked, the other two read a byte count and git), arm [g]'s blank reader of
   `PROJECT.md` (its FILL line says `NOT COUNTED` and `COMPLETE` is withheld), and
   `verify.sh --quick` (it refuses when no gate is one it runs). **The remaining arms**
   ([b] [e] [f] [h] [k] [o] [s], and [g]'s other reads) read byte-wise (`LC_ALL=C`), which removes the one
   trigger observed, a byte the locale cannot decode, but do not check a reader's exit status: that is a known
   gap, not a property. Nor does it hold where the thing missing is a library or a declaration: [c]'s last-entry reading, [f3], [f4], [g], [m], [o]'s checklist part, [r] with no
   readable `PRD_PREFIX`, and [s] then say that they did not run, with no `⚠`, and leave the verdict. Without
   `lib/card-field.sh` the verdict is not clean all the same: [f7] and the board-property arms ([d] first) print their `⚠` and set it. ([f] names branches and worktrees from their names and git's own output; it opens no
   card.) An arm in
   `scripts/check-board.d/` keeps the caller's locale. *Why:* "found nothing" and "could not read" otherwise
   print the same words, and the verdict becomes a claim about files nobody opened.

## 5. MINIMAL INTERFACE

**In:** the board; the running log; recent history; **the state of every home the process publishes
from**; the declared thresholds — **each read from a source the report names, not from an ambient one.**
**Out:** one line per check with its count or its skip reason **and its source** (§ 4 item 6 lets a
presentation fold the checks that found nothing into one named line), then one overall
verdict line. **Exit status:** 0 whatever it finds, 2 for a usage error.
**The source.** The published trunk's name is the remote's `HEAD` as last recorded, else `init.defaultBranch`, else a last-resort constant; the last two print
as `GUESSED` on every source line. With no such ref the report reads the working tree, says `NOT A TRUNK REPORT` above its first check, and may still end clean. The role
set and the reviewed-and-done threshold are the ones of the tree it reports on; an acknowledgement counts only as committed at the published ref, or at `HEAD` where there is none.
**One other question:** `--branch [<ref>]` prints, in place of the report, which findings a landing of that ref would refuse (the properties the landing
checks, § 6), and exits 0.
**Not in:** any repair. Every finding names the operation that fixes it and stops there. **Not in
either:** a fetch. Refreshing the published state is a network act with no bound; the report reads
the published ref as it stands, **names the revision it read**, and says how to refresh — a stale
answer that says so beats a hang at session start. *"Names the revision" is the exact obligation:
what makes the answer checkable is that a reader can tell WHICH published state was read, which an
identifier gives and a timestamp does not.*

**Extension: arms in `scripts/check-board.d/` — THE ONE STATEMENT OF THEIR CONTRACT**
([`scripts/check-board.d/README.md`](../../scripts/check-board.d/README.md) and `check-board.sh` point
here). After its lettered arms the report runs each `scripts/check-board.d/<NN>-<name>.sh`, in
file-name order, as a `[+<name>]` arm, reading the files from beside the script, never from the tree
it reports on. An absent or empty directory runs nothing. A `<name>` is letters, digits, `.`, `_` and
`-`. Nothing else in the directory is run, and the report names every other file there, its `README.md` and dot files aside, saying why. *A file that cannot run must not read as a clean board:* where it declares `deciding` or a misspelled kind, or cannot be read, or is named `<NN>-<name>.sh` with a bad `<name>` and declares no kind, the report prints a `⚠` line naming the file, whose `Next:` renames it for a bad name and adds or corrects the declaration otherwise, and the verdict is not `clean`; one declared `advisory`, or one outside `<NN>-….sh` that declares nothing (a helper beside the arms), only reports.

- **The arm declares itself**, on a line of its own in the file: `# check-board-arm: advisory` or
  `# check-board-arm: deciding`. *Why in the file:* an arm placed by hand has no manifest, and the
  declaration travels with the code it describes. An arm with neither line (or a misspelled one) is not run, and its kind is unknown, so it cannot be called
  advisory: the report prints a `⚠` line and a `Next:` naming the line to add or correct, and the verdict is not
  `clean` until it does. *Why:* a typo in the one word that makes an arm decide would otherwise remove its effect
  while the board read clean. An `advisory` arm's header carries the token `reports only`
  (§ 4 item 5), so `kit-init.sh`'s self-check drops its `⚠` lines as it does a lettered advisory
  arm's; a `deciding` arm's header does not, so its `⚠` lines count. Both header shapes are
  `[+<name>]`, which `kit-init.sh` and the SessionStart hook read as an arm heading like `[x]`.
- **It is sourced in a subshell**, stdin closed, under `set -uo pipefail` and no `-e`: an `exit` or
  `return` ends the arm, and the arm cannot set the report's state. It reads `REPO_ROOT`, `CB_TREE`,
  `CB_REF`, `CB_SRC_LABEL` and `CB_LIB_DIR`, may call `cb_src`, prints its own lines indented as the
  lettered arms' are and naming its source, and writes nothing.
- **Its status:** `0` it ran and found nothing; **`3` it ran and found something** — for a `deciding`
  arm that sets the verdict line, for an `advisory` arm it only reports, and the verdict reads `clean (N advisory)` for the N advisory arms that did, never a bare `clean ✓` (either way the report prints
  a "status 3" line naming the arm after the arm's own lines, which keeps the arm out of the folded report; a `deciding` arm's carries a `⚠`, so a refusal that prints only `⚠` lines names the arm); **any other status, `1`
  included, is a failure of the arm**, printed as "did not run" and never as something the arm found.
  *Why `3`, not `1`:* `1` is what `grep` returns on no match and what a false `[ … ]` leaves as the last
  command, so a stray `1` must never be read as something found. *What a failure of the arm does to the
  verdict:* for an `advisory` arm nothing, because it only reports and a stray exit must not hold
  `release.sh` gate (d). For a `deciding` arm the verdict line is not `clean`, though the arm found
  nothing: its job is to answer whether the board is clean, and a gate that cannot answer must not read
  as armed. The report prints a `⚠` line naming the arm and its status, with a `Next:` line, and gate (d)
  refuses until the arm runs to a verdict of `0` (and the board is otherwise clean), or is declared
  `advisory`.
- **No status changes the report's exit, which stays 0.**

## 6. REFERENCE IMPLEMENTATION

> One implementation, not the definition.

- `scripts/check-board.sh` — KIT-CLASS: KIT. The checks are its lettered sections, **[a]** onward,
  in the order above — invariant 7 is its **[g]**. Check 6 carries one reading per publication
  home — in the shipped implementation **[f1]** the primary checkout's trunk ref and **[f2]** the
  board mover's auxiliary worktree — because invariant 6 requires the enumeration, not a fixed
  count of them. **[f0]** is a reading of neither home: it reports the primary checkout's uncommitted
  and untracked paths, which no other arm reads, and carries a `⚠` only for a path in a place an arm
  would read. It reports only, under its own `[f]` header. So do **[f3]**, a remote branch left behind by a landed card, and
  **[f4]**, a linked worktree left behind; both print under another. [f3] counts a closed `type: spike` card's branch apart, never as a leftover, and
  [f4] names a worktree whose branch holds commits past the one its landing read on a line of its own, with no command that deletes it. **[f5]**, the board worktree's uncommitted tracked changes (a board op killed
  mid-write), and **[f6]**, a linked worktree's uncommitted work, print under a fourth and report only: [f6] carries a `⚠` only for a path in a place an arm
  would read, leaves a landed card's worktree to [f4], and names one whose folder is not where git lists it as not read. A change outside `progress/` in the board worktree while no running op holds the board lock is what a killed landing or
  `register-commit.sh` left, and every board op refuses until it is cleared: [f5] then prints under a header of its own without the token and sets the verdict. While an op runs, the change is that op's and
  [f5] says so without a `⚠`. Running is what the board lock's own rule says: an op on another host past the lock's age limit, or one `ps` is refused for, can read as cut short. A board worktree git does not know (a renamed project folder), or one whose folder is gone over a commit no ref holds, was not read: [f2] says so with a `⚠`, naming the commit, and sets the verdict. Arm (o) names, as one `⚠` line, an upgrade staged in the checkout that the trunk does not
  hold. **[f7]** always decides: a card in `dev_complete/` whose squash commit is on the trunk, later than the card's last move there, is a landing a killed `finish-pr.sh` left unfinished or a squash made by hand. Only a commit whose subject ends `(squash-merge <branch>)` is found: a hand squash under another subject reads clean. The line prints the move with `--squash` (it reads the QA Verdict, AC drift, the trunk gate and the project's move checks; the landing's other checks, such as who gave the verdict and on which code, are `finish-pr.sh`'s alone) and carries no `reports only` token. It reads `<remote>/<trunk>` as last fetched, never fetches, and says when it was last read (a failed fetch is no reading). In a shallow clone it names a card whose move there is past the cut, which it cannot look up, and sets the verdict. Invariant 5's scan is
  **[e]** in `check-board.sh`, and **[h]** reads the same record, over the window
  `scripts/lib/drift-window.sh` derives and the record only `scripts/drift-ack.sh` writes.
- **THE LETTERING RUNS PAST THE NUMBERED INVARIANTS.** § 2's unnumbered invariants are contracted
  too, and their arms follow **[g]**; the implementation also carries lettered sections that
  implement no § 2 invariant — reports it finds worth printing. *"In the order above" binds the arms
  that implement invariants 1-7; it says nothing about where a later letter prints.* **Derive both the letters and their order
  from the file**, never from this sheet:
  `grep -oE '^[[:space:]]*echo "\[[a-z][0-9]*\]' scripts/check-board.sh | grep -oE '\[[a-z][0-9]*\]' | uniq`.
  Whatever it prints must be in letter order, once each, and must match the enumeration in that
  file's own header — that is the implementation's obligation to itself, not this sheet's to it.
- **`[a]` and `[d]` read the slice cards too** (`progress/subtasks/`; `[a]` judges a slice by the movers' arrow entry only). `[a]` also
  holds a source with no declared column not clean (item 7) and names each file under `progress/` no arm reads (reports
  only). With no trunk ref, `[l]` reads what git lists, never an ignored file or the kanban worktree.
- **An arm that implements no § 2 invariant MUST NOT change the verdict by what it finds** (one that could not read its input still does, where § 4
  item 7 says so). That is the one thing this sheet
  does bind about the extras, and it follows from § 2: the verdict answers *is the board drifting*,
  so a reading that is not a drift invariant may report and may never redden. A column of recorded
  refusals is the shipped example — its depth is not work left undone, so counting it has no
  threshold and sets nothing. **The "reports only" token in such an arm's header is what carries
  that declaration to its machine consumers** (§ 4).
- **THE PROJECT FILES AN ARM READS THROUGH A REPOINTABLE SEAM ARE NAMED HERE, because a seam an
  adopter can move is a seam a reimplementation must know exists.** In the shipped implementation
  the deferred-work queue bullet's arm reads `dev/downtime-queue.md`, overridable by `DQ_FILE`, and
  that file's own entry in `dev/README.md` names this report back; the corpus forward-reference
  bullet's arm reads `requirements/CORPUS.md`, overridable by `CORPUS_FILE`. **Derive the current set from the
  file rather than trusting this list to be complete** —
  `grep -oE '^[A-Z][A-Z0-9_]*_FILE="\$\{[A-Z][A-Z0-9_]*:-[^}"]+\}"' scripts/check-board.sh` — and
  the self-test asserts that every seam it yields is mentioned in this sheet, in that direction. *A
  seam with no mention here is the failure this bullet exists to prevent: § 4.1 walks § 2's list and
  confirms each invariant has a line, so an arm carrying no invariant is structurally invisible to
  it — the arm ships, runs and prints findings, and a report rebuilt from this sheet does not contain
  it.*
- **What the other extras read; each reports only.** `[k]`: the depth of `declined/`. `[m]`: landed cards that name no PRD, change tickets that disagree with their PRD's
  change trail, and each PRD ready to close ([`../MANUAL.md`](../MANUAL.md) § A PRD stays current). `[n]`: whether the newest session entry of the log holds a
  `kit-feedback:` line, or a leg's `kit-finding:`, anywhere in it (same file, § Kit feedback; not read under `kit-feedback: manual` or `off`). `[o]`: the form of the kit version, and the upgrade checklist's unmarked items
  ([`kit-upgrade.md`](kit-upgrade.md)). `[q]`: the shape of a register's entries and, under `--full`, a Ruling changed with no stamp; `[r]`: a live entry that
  constrains a PRD which never cites it (`requirements/DECISIONS.md` has both rules). `[s]`: each model pin against its class's row of the ladder, or against the
  record of the last write where the row is blank ([`model-provisioning-seam.md`](model-provisioning-seam.md)).
- **An arm that reads the project's question channel is `[t]`:** question files that carry an
  answer ([`ask.md`](ask.md) § 5a) and that no register file cites, each with the card it parks. It reads the
  channel `PROJECT.md` declares (the reader `scripts/ask.sh` writes through) and the register
  paths the implementation declares as `REGISTERS`; the operand is a register line naming the question
  file's path, written or edited at or after the answer (by ancestry from the commit that added the
  `**Answer` block; where no history is readable, any line naming it, and the arm says so), or none. A
  question of several points is read per point ([`ask.md`](ask.md) § 5): `<path>#P<n>` per answered
  point, from the commit that answered it, and one `⚠` line for an ambiguous answer, one read as a placeholder, a header naming
  another id, or a block appended with no id. It reports only. It prints one line naming what it read
  when there is nothing to list, and one `⚠` line per finding so a truncated copy keeps them. It also
  lists a question file whose `**Answer` the checkout holds and the trunk does not, as uncommitted or
  committed-but-unpushed.
- **An arm that reads `PROJECT.md`'s Run it row against the unattended profile is `[w]`:** read only where
  the project runs unattended (its own `.claude/settings.unattended.json` exists, or `KIT_UNATTENDED` is `1`),
  against that copy, else the shipped example. A `⚠` line when `scripts/run-it.sh` exists and is not executable
  or not allowed, or when the row's command is one no allow rule covers: beside the script, a session that types
  the row is refused; without it, where the row or § The binding gate says a gate starts it, its card parks.
  Another `⚠` where the trunk is not known, or is not `main` and no deny rule of that profile stops a push to it, whatever the agent.
  It reports only; under another agent than Claude Code it says that no allow list is read. *Why:* the binding gate
  and the profile are written apart, and nothing else reads one against the other before the night.
- **The checks behind arms `[d]` `[i]` `[l]` `[p]` `[q]` `[r]` live in `scripts/lib/board-properties.sh`,
  and the landing calls the same functions** (`scripts/lib/qa-gate.sh`'s `kit_board_property_check`,
  from `finish-pr.sh` and `subtask.sh`). The landing refuses a finding its branch introduces in a
  property the branch touches; an arm that only reports here still only reports — the refusal rests
  on the landing's own operand, the diff, and never on this report's verdict. One implementation per
  property is the obligation: a second reader of any of them is the one that disagrees.
- Its thresholds each have one home — the reviewed-and-done depth in `scripts/config.sh`, the rest, the report's time
  budget among them, named constants at the top of that file — **a seam, not a contract term.** **Read them from the
  file** rather than from any document, and **read how many there are from the file too**. The log's **section**-size one
  is also the constant [`../doctrine/lookup-tables.md`](../doctrine/lookup-tables.md) § A.1 reuses for its index
  trigger, deliberately, so that one idea does not carry two numbers.
- Check 5 derives the legal role set from the enforcing rule rather than restating it; see
  [commit-attribution.md](commit-attribution.md).
