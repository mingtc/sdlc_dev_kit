<!-- KIT-CLASS: KIT — the you-have-nothing front door. Travels unedited; it names no project. -->
# SEED.md — starting a project from nothing

**You have an empty directory and a sentence** (*"I want to build a new thing that does X, please
follow the `process/` package"*). This file is the **order of operations** — the sequence in which
nothing depends on something that does not exist yet.

**The honest form of that sentence: the kit runs from `process/` PLUS the copy-list `process/` names**
— **everything [`EXTRACTION.md` § 1](EXTRACTION.md)'s COPY table lists**, which is far more than
`process/`: `docs/README.md`, the whole of `.claude/`, the kanban script set, `setup.sh`
and `consumers/` among them. **And `PROJECT.md`, which that table does NOT list** — it is CONFIGURE
class (§ 2.5), the shipped sheet is the blank, and step 3 below cannot be done without it. Read § 1's
table and § 2's list, not this sentence's examples — because every step below routes to something
outside this directory.

**This file is a ROUTER.** Every step names its **authority** — a `MANUAL.md` section, a contract
sheet, or a template — and the authority, not this page, is the law. If a step here ever disagrees
with its authority, the authority wins and this line is the bug report.

**The other door:** [`EXTRACTION.md`](EXTRACTION.md) is the **manifest** path — *"what travels, what
must be configured, and what is still in debt?"*. **SEED is the you-have-nothing path.** Both end
in the same place, and **[`scripts/kit-init.sh`](../scripts/kit-init.sh) serves both**: EXTRACTION
§ 1.3 runs it after the copy-list, step 2 below runs it after the same copy-list. You still need
the kit's files on disk first.

---

## The steps

**The hat for day one.** Most of these steps commit before any issue exists, and every commit
after the first still carries a role prefix. The hat for those commits is a declared seam with a default:
[`contracts/role-gate.md`](contracts/role-gate.md) § 2a names the default (`PM`), its span, and the
commits that fall outside it. The unpacked kit's first commit, made before the commit guard is
wired or under its escape, carries no hat. Code carries the hat that writes it, and the
initializer signs its own commits. If you wear a different hat, you owe step 8's file one line
saying which, and why. Once the commit guard is wired, a commit also needs the hat **declared**:
run `mkdir -p .kit`, then write `.kit/session-role` (one line, `<Role> <scope>`) before your first commit after the initializer.

| # | Do this | Authority — where the law actually lives |
|---|---|---|
| **1** | **Create the repo, the remote, and the remote's published default branch.** With the kit's files in place (`EXTRACTION.md` § 1), `git init -b <trunk>` — **`-b` names the trunk; a bare `git init` leaves you a branch nobody chose** — then commit them (`git add -A && KIT_COMMIT_HAT=PM git commit -m '[PM] init'`), add a remote (offline, a **local bare repo is fine**: step 1 of [`GIT-HOSTING.md`](GIT-HOSTING.md) § 3, its `symbolic-ref` line included), push the trunk (from then on the kit pushes it directly: § 2 there), then `git remote set-head origin <trunk>` **naming the branch**. `<trunk>` defaults to `main`. The kit runs a repository whose trunk the project owns. Contributing to a trunk another authority owns, such as an open-source upstream, is not supported; adapt the kit for that. | [`contracts/kanban-worktree.md`](contracts/kanban-worktree.md) (why the trunk must be *resolved*, not guessed) · [`contracts/initializer.md`](contracts/initializer.md) · [`GIT-HOSTING.md`](GIT-HOSTING.md) · `./scripts/kit-init.sh` prints [`GIT-HOSTING.md`](GIT-HOSTING.md) § 3's recipe **on refusal** when the remote precondition is unmet · [`EXTRACTION.md` § 1.3](EXTRACTION.md) row 1 |
| **2** | **Ask the human for the stamp's values first** (name, prefix, trunk, gate command, roles, modules, agent, hooks; `kit-init.sh --help` lists each flag), because the stamp is one-shot. **Then fork by stack — see below.** Before step 7 fill what the stamp leaves to you: `CODE_GLOBS`/`TEST_GLOBS` and `POST_MERGE_PREP` in `scripts/config.sh`, the `# FILL ME.` lines of `.gitignore` and `.env.example`, `setup.sh`'s runtime half (delete its `FILL ME` box when filled), the model-ladder rows (`set-models.sh`; ask the human for the models). | [`EXTRACTION.md` § 1](EXTRACTION.md) · [`contracts/initializer.md`](contracts/initializer.md) · [`contracts/config-seam.md`](contracts/config-seam.md) |
| **3** | **Fill in `PROJECT.md` IN PLACE**, from the conversation with the human about what this is. The shipped sheet is itself the blank — there is no template to copy from, because a template a stamper never touches drifts from the instance it claims to be. It is the first thing the process asks for and the one thing no project can copy. | [`PROJECT.md`](../PROJECT.md) · [`MANUAL.md` § The three documents](MANUAL.md) |
| **4** | **Start the shipped `requirements/CORPUS.md` + `requirements/DECISIONS.md` in place** — both nearly empty on day one. **And learn what ROUTES into the register before you need it:** every ruling, in the change that makes it ([`MANUAL.md` § Execution discipline](MANUAL.md) item 6). **And copy [`templates/KIT-FEEDBACK.skeleton.md`](templates/KIT-FEEDBACK.skeleton.md) to `process/KIT-FEEDBACK.md`**, its About block by hand. | [`../requirements/CORPUS.md`](../requirements/CORPUS.md) · [`../requirements/DECISIONS.md`](../requirements/DECISIONS.md) · [`MANUAL.md` § Execution discipline](MANUAL.md) (item 6 — what routes into the register) · [`EXTRACTION.md` § 1.2](EXTRACTION.md) (format travels, content never does) |
| **5** | **REPLACE the `AGENTS.md` bootstrap stub with your adapter.** The shipped `AGENTS.md` is scaffolding that says so in its own first lines; you **build the adapter from the template and overwrite the stub**. **`kit-init` has put your project's README in place of the kit's: fill its blanks**, What it is from step 3's conversation. No `kit-init`? Copy [its template](templates/README.template.md) over it. The `LICENSE` files stay: they cover the kit's files, not your project, so state your own licence in your README (a forge will show the kit's). Point at `process/MANUAL.md` early, then hold **your** project law. | [`templates/AGENTS-adapter.template.md`](templates/AGENTS-adapter.template.md) · [`MANUAL.md` § Seams](MANUAL.md) (what the manual deliberately does not know) · [`EXTRACTION.md` § The second axis: DISPOSITION](EXTRACTION.md) (why `REPLACE` is replaced and not edited) |
| **6** | **Hold a REAL PM session and mint `PRD-001`** — save the human's brief verbatim as a dated `dev/` record and index it in `dev/README.md` (`requirements/DECISIONS.md`: *A ruling sourced from a CONVERSATION may not be its own evidence*) before the PRD is minted from it. **One** spec, not a backlog. A pre-written backlog is a backlog nobody scoped. **This mandate is not in tension with the lite default:** `PRD-001` **scopes the PRODUCT** on day one; [`MANUAL.md` § The default path is lite](MANUAL.md) governs **subsequent small work**, which takes one issue and no spec. Both stand. | `.claude/roles/pm.md` · [`contracts/issue-creation.md`](contracts/issue-creation.md) · [`contracts/id-minting.md`](contracts/id-minting.md) · `.claude/templates/PRD.template.md` |
| **7** | **Drive the FIRST issue through the FULL Dev → QA boundary.** The boundary is the thing being installed; the first issue is where it is proven. If that issue sets up the toolchain, land its gate declaration on the trunk before cutting its branch: the mover refuses a branch that changed `scripts/` (`.claude/roles/dev.md` step 13). Restart the session first, so the hooks step 2 wired are on. Recommended: run `/orchestrate` on it; it dispatches the Dev and QA legs (`.claude/roles/orchestrator.md`); or wear Dev, then QA in another session (`contracts/agent-record.md`). | [`MANUAL.md` § The Dev → QA handoff](MANUAL.md) · [`contracts/verify-gate.md`](contracts/verify-gate.md) · [`contracts/board-mover.md`](contracts/board-mover.md) · [`contracts/landing-gate.md`](contracts/landing-gate.md) · `.claude/roles/qa.md` § Workflow step 4 (the `## QA Verdict` table QA fills) · [`contracts/commit-attribution.md`](contracts/commit-attribution.md) |
| **8** | **Run the session close ritual** — board matches reality, `progress.md` written, drift report clean, archive when it accumulates. **Then mint `process/LOCAL-PROCEDURES.md`**, recording each `DELETE-IF-UNUSED` member you removed or kept — see below; it is the closing step, not an optional extra. | [`MANUAL.md` § Session close ritual](MANUAL.md) · [`contracts/drift-report.md`](contracts/drift-report.md) · [`contracts/archive-sweep.md`](contracts/archive-sweep.md) |

**Steps 3 and 6 name who must supply the content, not that it arrive synchronously:** an interview
conducted by files, answered over hours or days, still produces `PROJECT.md`'s facts and `PRD-001`'s
scope from the human. What these steps do not have is a **working-default fallback**: day one has
no `principal:` yet for `scripts/ask.sh` to read, so an unanswered day-one question waits for the
human's file rather than proceeding on a guess (a deliberate difference from `.claude/roles/dev.md`
§ Getting blocked's post-day-one route). **Step 3 closes that gap:** fill `PROJECT.md`'s `principal:`
line (§ Who answers when nobody is watching), or `scripts/ask.sh` has nothing to read once day one ends.

---

## Step 2, in full — the stack fork

**A. Your stack can run the shipped shell scripts → run the initializer.** The mechanical path:

```bash
./scripts/kit-init.sh --prefix XYZ --trunk main
```

Add `--roles`, `--gate-command`, `--prep-command` or `--with <module>` as needed; `--help` has every option.

It writes your values into the files that are yours, creates the board, wires the git hooks path and then **proves the result with a
self-check**. (The agent's hooks are wired by default, unless you pass `--no-hooks`; `--agent` names another agent than Claude Code. To turn them on after such a run, in your own terminal, at the project root, run
`./scripts/agent-setup.sh <agent>`, then restart the session — or approve the prompt, if an
interactive session shows one. `process/MANUAL.md` § The default path is lite has the rule.) A second run **refuses**; so does a run against a repository that has already lived.

**`--gate-command` is for this run only, and that matters HERE because of the order of operations.**
There is no resume path (a re-run refuses, above), so a project extracting an existing tool — which may
not have settled its gate command by the time it stamps — cannot come back for the flag later. **Omit
it and declare your gates by hand in `scripts/verify.sh`'s `GATES` table instead.** That is a
supported route and not a fallback: what the landing gate requires is an **executable, committed gate
runner**, never that the initializer wrote it. What you must not do is skip both — the shipped frame
ships with an empty table that **refuses to run**, and the landing gate refuses to land without a
runner that does.
*(Authority: [`contracts/initializer.md`](contracts/initializer.md) — *configure, then prove*;
[`EXTRACTION.md` § 1.3](EXTRACTION.md).)*

**B. Any other stack → implement [`contracts/`](contracts/) in your own toolchain.**
**The contract sheets ARE the specification.** The shell in this kit is **one implementation, not
the requirement** — sections 1–5 of every sheet (and any binding section after 6) bind any implementation in any language; section 6
is the pointer to this repository's scripts and is marked as such. Take **no** script at all and
you still owe every invariant, every refusal condition, and every countable definition of green in
the sheets `find process/contracts -type f ! -name README.md` lists. Any language,
any task runner, any CI config: the spirit is what transfers.
*(Authority: [`contracts/README.md`](contracts/README.md) — the index and the six-section shape.)*

This fork is a **ruling**, not a courtesy: *"the project need not use any particular language or
shell if they don't want to — but the spirit needs to be there."* Branch B is not *"you could also
roll your own"*; it is the supported route for every other stack, and `contracts/` exists to make
it followable.

---

## Step 8's closing act — mint `process/LOCAL-PROCEDURES.md`

**A home for LOCAL LAW.** Day one *will* produce resolutions this kit does not contain, such as
whether day-one scaffolding is exempt from the code-vs-metadata rule. Every one of those is a
**decision**, and with no home a decision becomes **tribal knowledge** — rediscovered independently
by the next worker, at full price, every time.

**One day-one question is now a SETTING rather than an open one:** which hat signs the commits made
before any issue exists. [`contracts/role-gate.md`](contracts/role-gate.md) § 2a answers it with a
default. **If you took the default, write nothing. If you did not, this file is where you say which
hat, and why**: the hat, the span it covers, and the reason.

Create it at close of day one, even if it holds two lines:

```markdown
# LOCAL-PROCEDURES.md — resolved kit contradictions, as law for the next worker

Each entry: **the contradiction**, **the resolution**, **the date**, and **who ruled**.
Not a diary and not a backlog — an entry earns its place by being something the next
worker would otherwise have to decide again.
Kit feedback, unless `PROJECT.md` sets `kit-feedback: manual` or `off`: an entry here that resolves a kit contradiction or silence (not a recorded departure from a setting's default) is also a `K-NN` in `process/KIT-FEEDBACK.md`, written in the same commit — a dispatched leg puts a `kit-finding:` line in its `progress.md` entry instead, and the orchestrator writes the entry — `process/MANUAL.md` § Kit feedback.

- **YYYY-MM-DD — <the contradiction, in one line>.** Resolution: <what is now law>. Ruled by: <role>.
```

**The one line a `DELETE-IF-UNUSED` member needs, if you keep it.** [`EXTRACTION.md` § The second
axis](EXTRACTION.md) lists which files ship as an option rather than a requirement, and removing
one is a discharge like any other — write nothing for it. Keeping one on purpose needs a recorded
decision, in this exact form, one line per kept file, `<path>` being the declaring file's path as
`check-board.sh` arm `[g]` prints it, so `[g]` can read it rather than merely trust a mention:

```markdown
- **`<path>` (DELETE-IF-UNUSED) kept, on purpose.** <why you kept it rather than removed it.>
```

**Match it exactly** — the declaring path inside backticks, then the literal
`(DELETE-IF-UNUSED) kept, on purpose.` — because arm `[g]` matches that line, not the member's
basename and not a sentence that merely says you kept it.

**A member this project has no use for is deleted**, and removal is the whole answer: `DECLARED NONE`
is not one for a member, and `[g]` names such a line as not counting. The marker is the one answer for
two other decided absences, written the same way: a `TEST_GLOBS` entry that matches nothing on purpose
(a trailing `# DECLARED NONE — <why>` comment on its line in `scripts/config.sh`; `[g]` flags one that
does match a file) and a ladder row for a class the project does not use (the words anywhere in
the row). `[g]` and `[s]` stop warning about what carries it and warn as before about what does not.

**Why it is a closing step and not an opening one:** on day zero you have no contradictions yet,
and a file of invented rules is worse than none. By the end of day one you have several — and you
will not remember them on day two.

### The one line to seed it with, if you will ever run agents in parallel

**Copy this in on day one, under a second heading, even if the register above is empty.** It is
not a resolved contradiction — it is the one standing obligation that **cannot be carried by a
session's opening instructions**, because the session that needs it most is the one that was never
given any.

```markdown
## Standing obligations — these bind EVERY session, including one nobody briefed

- **If you are working a queue while anyone else waits on you, write a one-line progress note
  at every job boundary and at least every `<interval>` — into `<the shared log or channel>`.**
  A note is not a question and it does not pause your work. You cannot be asked for it: an idle
  session cannot send anything, so silence from you is indistinguishable from work.
```

**Why it lives here and not in the prompt that starts a session.** An obligation delivered only at
session start **is a conversation citing itself**: it binds the session that heard it and evaporates
at the next restart, and the successor inherits the queue, the board and the repository but **not the
prompt**. The doctrine (this line is the worker's half; the spawner's obligations sit beside it) is
[`doctrine/subagent-control.md`](doctrine/subagent-control.md) § A.15.

**Skip it honestly if it does not apply**: a project where no session ever waits on another does not
need it. **A project that runs agents in parallel and skips it will not find out until a restart.**

---

## Why the order is what it is

Each of these fails **later and in disguise** if taken out of sequence:

| The rule | The failure if you break it |
|---|---|
| **Remote + a published default branch before the FIRST board move** (step 1 before step 7) | The trunk is resolved from a fallback chain; the board publishes to a branch nobody chose. |
| **Prefix stamped before the FIRST issue is minted** (step 2 before step 6) | Ids are minted under the kit's placeholder prefix; renaming them afterwards breaks every citation already written. |
| **A gate runner exists before the FIRST merge** (step 2 before step 7) | The landing gate has nothing to run; the first landing sets the precedent that landings are ungated. |
| **Globs, prep command and the `# FILL ME.` lines before the FIRST landing** (step 2's fills before step 7) | The pre-commit guard and the ablation check stay silently off, and the gate runs in a bare worktree with nothing installed. |
| **A real PM session before the first issue** (step 6 before step 7) | The project starts with a backlog nobody scoped, and the first issue's AC is invented by whoever picks it up. |
| **`PROJECT.md` before the first spec and the first issue** (step 3 before steps 6–7) | Almost every role doc names the `PROJECT.md` sections to read first — `architect.md` is the exception, naming it fourth in its own read order; without it each session re-invents the quality bar. |

---

## The templates

[`templates/`](templates/) — **fill-in-the-blank shapes, nothing more.** Blanks are `<angle
brackets>`, the same convention `.claude/templates/` uses. **These are hand-filled: the
initializer rewrites neither these nor `.claude/templates/`**: nothing here carries a prefix literal for
it to rewrite, so write your own prefix into the blanks.

| Template | What it gives you |
|---|---|
| [`PROJECT.md`](../PROJECT.md) *(not a template: step 3)* | its sections are its `##` headings — read them there rather than from a list here |
| [`AGENTS-adapter.template.md`](templates/AGENTS-adapter.template.md) | the adapter shape: point at `process/MANUAL.md` early, then hold your own project law |
| [`KIT-FEEDBACK.skeleton.md`](templates/KIT-FEEDBACK.skeleton.md) | the OUTWARD channel: what this project learns that the kit should know, sent only when the project chooses. Step 4 creates it, because the entries worth sending are the ones you notice in week one and cannot reconstruct in week three |
| [`../requirements/CORPUS.md`](../requirements/CORPUS.md) · [`DECISIONS.md`](../requirements/DECISIONS.md) *(not templates: step 4)* | the corpus manifest + its bucket classification · the standing-rulings register: stable ids, three fields, a projection |
| [`progress.skeleton.md`](templates/progress.skeleton.md) | the exact `## Log` + dated-`###` shapes **the drift report's `[c]` log arm and `[n]` kit-feedback-line arm, and the initializer's already-lived probe, require** — each scans to the next `##` and stops, so a `##` dated entry terminates the section it should sit inside. |
| [`CAPTURE.template.md`](templates/CAPTURE.template.md) | the measured-truth capture: verdict · endpoints · budget/pacing · verbatim codes & bodies · teardown proof · **what this does NOT establish**. Evidence-ledger class — copy it next to the capture files, not into `requirements/` |

`requirements/CORPUS.md` and `DECISIONS.md` state a **pattern vs instance** split at the top: what is
**format law** (and travels) versus what is one project's **content** (and never does).
`progress.skeleton.md` draws the same line in its own vocabulary instead — *"TWO SHAPES BELOW ARE
REQUIRED, NOT STYLISTIC"*, and fill the blanks but keep everything else byte-for-byte.

**Not day-one concerns:** [`launch-pack.template.md`](templates/launch-pack.template.md) and
[`run-report.template.md`](templates/run-report.template.md) (a run spanning more issues than one session holds), and a dogfooding
round's pair, in the `rituals` pack ([`MANUAL.md` § The measurement rituals](MANUAL.md)).

---

## Day one is done when

- `./scripts/check-board.sh` (or your stack's drift report) is **clean**;
- `process/KIT-FEEDBACK.md` **exists, and is empty rather than fabricated**: it was copied from
  the skeleton at step 4, its About block written by hand. By the close it holds only what day one found, nothing written
  to fill it.
  Under the default, seats write to it at named moments without being asked, so each kit contradiction or silence day one resolves in `process/LOCAL-PROCEDURES.md` is an entry, unless `PROJECT.md` sets `kit-feedback: manual` or `off` — `process/MANUAL.md` § Kit feedback.
  It is the one document that can flow back to the kit, sent when this project chooses to the
  destination `PROJECT.md` § The kit, upstream names
  ([`doctrine/distribution.md`](doctrine/distribution.md) § A.8);
- your gate runner is green and **committed**, and the full self-test has been run once and is green (`./scripts/pack.sh unpack --all`, then `./scripts/test/run.sh`: needs perl, takes hours; before committing, `./scripts/pack.sh remove <name>` for each pack you do not keep);
- `PROJECT.md`, `AGENTS.md`, `CORPUS.md`, `DECISIONS.md`, `progress.md` all exist and are yours —
  and **`AGENTS.md` and `README.md` have been REPLACED**: neither carries the `BOOTSTRAP-SCAFFOLDING` line,
  and the README's blanks are filled ("Nothing yet" is an answer);
- **every file's disposition is discharged** — no `FILL` file still holds an `<angle bracket>` blank
  (a code sample's usage placeholders, like `tool <file>`, are not blanks), and every
  `DELETE-IF-UNUSED` member has been removed or kept **on purpose**, recorded in
  `process/LOCAL-PROCEDURES.md` in step 8's exact form above. The axis and its members are
  [`EXTRACTION.md` § The second axis: DISPOSITION](EXTRACTION.md);
- **`.gitignore`'s build section and `.env.example`'s credential block no longer carry their
  `# FILL ME.` line**: replace each with this project's own entries, or with one line saying there are
  none yet. That line, not an `<angle bracket>`, is what check-board `[g]` reads in those two files;
- **`scripts/config.sh`'s `CODE_GLOBS` and `TEST_GLOBS` are filled, or declared deliberately
  empty.** Both ship empty on purpose, which their entries in `scripts/lib/config-lib.sh` read as
  UNDECLARED — UNENFORCED, not "no code or tests exist" — so `scripts/githooks/pre-commit` and
  `scripts/finish-pr.sh`'s ablation check stay silently off until you act (declaring `TEST_GLOBS` arms the ablation rule for every issue that edits a path it names). Fill either with your
  globs, or, if a seam genuinely has none, declare it empty on purpose in the form `config-lib.sh`
  documents for each (one entry that matches nothing on purpose takes `# DECLARED NONE — <why>` on
  its line) —
  `./scripts/check-board.sh`'s `[g]` arm measures both and reports which. **Name `scripts/test/*`
  in `TEST_GLOBS` if you want the kit's own self-test ablation-checked** (`*` matches across `/`; `**` is not special;
  `"test/*"` does not match it, because globs match from the repository root); `[g]` reports a declared `TEST_GLOBS` that misses it;
- **`scripts/config.sh`'s `POST_MERGE_PREP` is declared if your gate needs anything installed.** The landing runs the gate in a
  fresh worktree of tracked files, with no installed dependencies or build output, so a gate that passes in your checkout is refused at the
  first landing until the command that installs them is declared (`kit-init.sh --prep-command`, or that line in `scripts/config.sh`). Empty
  is right for a gate that needs nothing;
- **`PROJECT.md`'s `principal:`** (§ Who answers when nobody is watching) **is filled** — a name,
  a role, or the literal `nobody` if no one should answer unattended. Leaving it blank is what
  `scripts/ask.sh` refuses on the first time a session hits a blocking question with nobody
  watching; `[g]` reports it unfilled until then;
- `process/LOCAL-PROCEDURES.md` exists and holds **every kit contradiction day one resolved**
  (step 8's closing act — two lines is a pass; zero means they went into someone's head) — **and,
  if sessions here will ever run in parallel, the standing-obligations line step 8 seeds** (its section says why);
- **`PRD-001` exists** (step 6) and the first issue cites it;
- **the model ladder's rows in `process/MODELS.md` are filled.** `./scripts/set-models.sh` fills
  them (what it writes: `process/contracts/model-provisioning-seam.md`; the tier each class
  needs: `process/doctrine/model-provisioning.md` § B.2);
  `check-board`'s `[s]` counts the rows still `<fill in>` (it reports, it does not gate). A row for a
  class this project does not use says `DECLARED NONE` anywhere in it and is not counted, as is a class whose
  worker file was removed;
- **one** issue has gone `todo → in_progress → dev_complete → qa_complete` with its evidence in its
  `## QA Verdict` table — a row per acceptance criterion, which the `qa_complete` move refuses to
  proceed without — and its handoff in its own Activity log.

Anything less and the process is installed but unproven — which is the state this kit is written
against.

**Until that issue lands, three things read red or short, and are expected:** `check-board`'s `[g]` is
not `COMPLETE` (it also needs a PRD and an issue in `qa_complete/` or `done/`, and names whichever is
missing); its `TEST_GLOBS … match no file ⚠` line stays (reported, not a finding); and a gate that
needs code fails until the first issue brings some. Let the gate run red until step 7, or declare one
that exits 0 until then. A green gate runner is the end state, not a precondition for the steps before it.
